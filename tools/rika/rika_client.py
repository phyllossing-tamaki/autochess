#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Rika AI 像素生成 API 的最小客户端。

用法（密钥放环境变量或仓库根 .env 的 RIKA_API_KEY）：
    python tools/rika/rika_client.py credits
    python tools/rika/rika_client.py character --prompt "chibi knight with a lantern spear" --out docs/rika-test
    python tools/rika/rika_client.py item --prompt "ornate brass compass" --out docs/rika-test
    python tools/rika/rika_client.py map --structure ref.png --prompt "misty forest ruin" --out docs/rika-test
    python tools/rika/rika_client.py animate --start idle.png --end idle.png --prompt "idle breathing loop" --frames 16 --out docs/rika-test
    python tools/rika/rika_client.py job <gen_id> --out docs/rika-test

文档：https://rika-ai.com/zh/api/
"""

from __future__ import annotations

import argparse
import base64
import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

try:
    from PIL import Image
except ImportError:  # pragma: no cover
    Image = None  # type: ignore

ROOT = Path(__file__).resolve().parents[2]
BASE_URL = os.environ.get("RIKA_BASE_URL", "https://api.rika-ai.com/v1/api").rstrip("/")


def load_key() -> str:
    key = os.environ.get("RIKA_API_KEY", "").strip()
    if key:
        return key
    env = ROOT / ".env"
    if env.exists():
        for line in env.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if line.startswith("RIKA_API_KEY="):
                return line.split("=", 1)[1].strip().strip('"').strip("'")
    raise SystemExit("未找到 RIKA_API_KEY：请设置环境变量，或写入仓库根 .env")


def api(method: str, path: str, payload: dict | None = None, timeout: int = 60,
        retries: int = 3) -> dict:
    data = json.dumps(payload).encode("utf-8") if payload is not None else None
    req = urllib.request.Request(
        BASE_URL + path,
        data=data,
        method=method,
        headers={
            "X-API-Key": load_key(),
            "Content-Type": "application/json",
            "Accept": "application/json",
        },
    )
    last_err: Exception | None = None
    for attempt in range(retries):
        try:
            with urllib.request.urlopen(req, timeout=timeout) as res:
                return json.loads(res.read().decode("utf-8"))
        except urllib.error.HTTPError as e:
            body = e.read().decode("utf-8", errors="replace")
            if e.code >= 500 and attempt + 1 < retries:
                last_err = e
                print(f"[api] HTTP {e.code}，重试 {attempt + 1}/{retries}", flush=True)
                time.sleep(2)
                continue
            raise SystemExit(f"HTTP {e.code}: {body}") from e
        except (urllib.error.URLError, TimeoutError, OSError) as e:
            last_err = e
            if attempt + 1 < retries:
                print(f"[api] 网络错误（{e}），重试 {attempt + 1}/{retries}", flush=True)
                time.sleep(2)
                continue
            raise SystemExit(f"网络错误：{e}") from e
    raise SystemExit(f"网络错误：{last_err}")


def encode_image(path: str) -> str:
    p = Path(path)
    if not p.exists():
        raise SystemExit(f"图片不存在：{p}")
    suffix = p.suffix.lower()
    mime = {
        ".png": "image/png",
        ".jpg": "image/jpeg",
        ".jpeg": "image/jpeg",
        ".webp": "image/webp",
    }.get(suffix, "image/png")
    return f"data:{mime};base64,{base64.b64encode(p.read_bytes()).decode('ascii')}"


def wait_job(gen_id: str, timeout: int = 900, interval: float = 5.0) -> dict:
    started = time.time()
    last = ""
    while True:
        job = api("GET", f"/jobs/{gen_id}")
        status = str(job.get("status", ""))
        stage = job.get("processing_stage") or ""
        line = f"{status} {stage}".strip()
        if line != last:
            print(f"[{int(time.time() - started):4d}s] {line}", flush=True)
            last = line
        if status == "succeeded":
            return job
        if status == "failed":
            print("失败：", job.get("error"), flush=True)
            return job
        if time.time() - started > timeout:
            raise SystemExit(f"等待超时（{timeout}s），gen_id={gen_id}")
        time.sleep(interval)


def download(job: dict, out_dir: str, prefix: str) -> list[Path]:
    out = Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    paths: list[Path] = []
    for i, item in enumerate(job.get("output_images") or []):
        url = item.get("url") if isinstance(item, dict) else str(item)
        if not url:
            continue
        ext = os.path.splitext(url.split("?")[0])[1].lower()
        if ext not in {".png", ".jpg", ".jpeg", ".webp", ".gif"}:
            ext = ".png"
        dst = out / f"{prefix}_{i}{ext}"
        tmp = out / f"{prefix}_{i}{ext}.part"
        # CDN 会拒绝 Python-urllib 的默认 UA，需要浏览器 UA + Referer
        req = urllib.request.Request(
            url,
            headers={
                "User-Agent": (
                    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
                    "AppleWebKit/537.36 (KHTML, like Gecko) "
                    "Chrome/131.0 Safari/537.36"
                ),
                "Referer": "https://rika-ai.com/",
            },
        )
        ok = False
        last_err: Exception | None = None
        for attempt in range(3):
            try:
                got = 0
                with urllib.request.urlopen(req, timeout=120) as res, tmp.open("wb") as f:
                    while chunk := res.read(1024 * 256):
                        f.write(chunk)
                        got += len(chunk)
                # PNG 完整性校验：截断在这里就会被抓住，而不是事后才发现
                if ext == ".png" and Image is not None:
                    Image.open(tmp).verify()
                tmp.replace(dst)
                print(f"saved {dst} ({got} bytes)", flush=True)
                ok = True
                break
            except Exception as e:  # noqa: BLE001
                last_err = e
                print(f"下载失败（第 {attempt + 1} 次）：{e}", flush=True)
                time.sleep(2)
        if not ok:
            tmp.unlink(missing_ok=True)
            raise SystemExit(f"下载失败：{url} ({last_err})")
        paths.append(dst)
    return paths


def _parse_grid(text: str) -> tuple[int, int]:
    parts = text.lower().replace("*", "x").split("x")
    if len(parts) != 2:
        raise SystemExit("--grid 需要 CxR，例如 4x2")
    cols, rows = int(parts[0]), int(parts[1])
    if cols < 1 or rows < 1:
        raise SystemExit("--grid 必须为正数")
    return cols, rows


def _flood_clear(px, ox: int, oy: int, fw: int, fh: int, tol: int) -> None:
    from collections import Counter

    samples = [
        px[ox, oy],
        px[ox + fw - 1, oy],
        px[ox, oy + fh - 1],
        px[ox + fw - 1, oy + fh - 1],
    ]
    br, bg, bb = Counter(samples).most_common(1)[0][0][:3]
    stack = [(x, oy) for x in range(ox, ox + fw)]
    stack += [(x, oy + fh - 1) for x in range(ox, ox + fw)]
    stack += [(ox, y) for y in range(oy, oy + fh)]
    stack += [(ox + fw - 1, y) for y in range(oy, oy + fh)]
    seen: set[tuple[int, int]] = set()
    while stack:
        x, y = stack.pop()
        if x < ox or y < oy or x >= ox + fw or y >= oy + fh or (x, y) in seen:
            continue
        seen.add((x, y))
        p = px[x, y]
        if abs(p[0] - br) <= tol and abs(p[1] - bg) <= tol and abs(p[2] - bb) <= tol:
            px[x, y] = (0, 0, 0, 0)
            stack.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))


def cutout_flat_bg(path: Path, grid: tuple[int, int] | None = None, tolerance: int = 12) -> None:
    """删除从每格边缘连通的纯色背景，原地保存 RGBA PNG。"""
    if Image is None:
        raise SystemExit("需要 Pillow：pip install pillow")
    im = Image.open(path).convert("RGBA")
    w, h = im.size
    cols, rows = grid or (1, 1)
    if w % cols or h % rows:
        raise SystemExit(f"图片 {w}x{h} 不能被 grid {cols}x{rows} 整除")
    fw, fh = w // cols, h // rows
    px = im.load()
    for r in range(rows):
        for c in range(cols):
            _flood_clear(px, c * fw, r * fh, fw, fh, tolerance)
    im.save(path)
    print("cutout", path, flush=True)


def split_frames(path: Path, grid: tuple[int, int], frame_count: int | None = None) -> list[Path]:
    if Image is None:
        raise SystemExit("需要 Pillow：pip install pillow")
    im = Image.open(path).convert("RGBA")
    w, h = im.size
    cols, rows = grid
    if w % cols or h % rows:
        raise SystemExit(f"图片 {w}x{h} 不能被 grid {cols}x{rows} 整除")
    fw, fh = w // cols, h // rows
    total = cols * rows if frame_count is None else min(frame_count, cols * rows)
    out = path.parent / f"{path.stem}_frames"
    out.mkdir(parents=True, exist_ok=True)
    paths: list[Path] = []
    for i in range(total):
        r, c = divmod(i, cols)
        frame = im.crop((c * fw, r * fh, (c + 1) * fw, (r + 1) * fh))
        dst = out / f"frame_{i:02d}.png"
        frame.save(dst)
        paths.append(dst)
    print(f"split {len(paths)} frames -> {out}", flush=True)
    return paths


def infer_grid(path: Path, frame_w: int, frame_h: int) -> tuple[int, int]:
    if Image is None:
        raise SystemExit("需要 Pillow：pip install pillow")
    w, h = Image.open(path).size
    if w % frame_w or h % frame_h:
        raise SystemExit(f"图片 {w}x{h} 不能被单帧 {frame_w}x{frame_h} 整除")
    return w // frame_w, h // frame_h


def postprocess(paths: list[Path], cutout: bool, grid_text: str | None,
                split: bool, tolerance: int, frame_size: tuple[int, int] | None = None,
                frame_count: int | None = None) -> None:
    for p in paths:
        grid = _parse_grid(grid_text) if grid_text else None
        if grid is None and frame_size is not None:
            grid = infer_grid(p, frame_size[0], frame_size[1])
        if cutout:
            cutout_flat_bg(p, grid=grid, tolerance=tolerance)
        if split and grid:
            split_frames(p, grid, frame_count)


def submit(path: str, payload: dict, out_dir: str, prefix: str) -> tuple[dict, list[Path]]:
    res = api("POST", path, payload)
    gen_id = res.get("gen_id")
    if not gen_id:
        raise SystemExit(f"未返回 gen_id：{res}")
    print("gen_id", gen_id, flush=True)
    # 记盘：轮询/下载被网络打断时，可以用 `job <gen_id>` 续跑，不必重新生成
    try:
        Path(out_dir).mkdir(parents=True, exist_ok=True)
        (Path(out_dir) / "last_gen_id.txt").write_text(gen_id, encoding="utf-8")
    except OSError:
        pass
    job = wait_job(gen_id)
    paths: list[Path] = []
    if job.get("status") == "succeeded":
        paths = download(job, out_dir, prefix)
    return job, paths


def cmd_credits(_: argparse.Namespace) -> None:
    print(json.dumps(api("GET", "/credits"), ensure_ascii=False))


def cmd_job(args: argparse.Namespace) -> None:
    job = wait_job(args.gen_id)
    print(json.dumps(job, ensure_ascii=False, indent=2))
    if job.get("status") == "succeeded":
        paths = download(job, args.out, args.prefix or args.gen_id[:8])
        postprocess(paths, args.cutout, args.grid, args.split, args.tolerance,
                    frame_count=args.frame_count)


def cmd_character(args: argparse.Namespace) -> None:
    params = {
        "prompt": args.prompt,
        "pixel_size": args.size,
        "style": args.style,
    }
    if args.color:
        params["domain_color"] = args.color
    payload = {"params": params}
    if args.image:
        payload["image_base64"] = [encode_image(args.image)]
    _, paths = submit("/generate-character", payload, args.out, args.prefix or "character")
    postprocess(paths, args.cutout, None, False, args.tolerance)


def cmd_item(args: argparse.Namespace) -> None:
    params = {
        "prompt": args.prompt,
        "pixel_size": args.size,
        "style": args.style,
    }
    if args.color:
        params["domain_color"] = args.color
    payload = {"params": params}
    if args.image:
        payload["image_base64"] = [encode_image(args.image)]
    _, paths = submit("/generate-item", payload, args.out, args.prefix or "item")
    postprocess(paths, args.cutout, None, False, args.tolerance)


def cmd_map(args: argparse.Namespace) -> None:
    payload = {
        "image_base64": [encode_image(args.structure)],
        "params": {
            "prompt": args.prompt,
            "style": args.style,
            "bg_style": args.bg,
        },
    }
    if args.style_ref:
        payload["image_base64"].append(encode_image(args.style_ref))
    if args.color:
        payload["params"]["domain_color"] = args.color
    submit("/generate-map", payload, args.out, args.prefix or "map")


def _parse_size(size: str) -> dict:
    parts = size.lower().replace("*", "x").split("x")
    if len(parts) != 2:
        raise SystemExit("--size 需要 WxH，例如 128x128")
    x, y = int(parts[0]), int(parts[1])
    if x % 32 or y % 32 or not (32 <= x <= 256 and 32 <= y <= 256):
        raise SystemExit("V2 的 pixel_size 必须是 32 的倍数，范围 32–256")
    return {"x": x, "y": y}


def cmd_animate(args: argparse.Namespace) -> None:
    images = [encode_image(args.start)]
    if args.mid:
        images.append(encode_image(args.mid))
    if args.end:
        images.append(encode_image(args.end))

    params = {
        "prompt": args.prompt,
        "pixel_size": _parse_size(args.size),
        "ai_expand": not args.no_expand,
        "output_frames": args.frames,
        "color_count": args.colors,
        "use_mid_image": bool(args.mid),
        "use_end_image": bool(args.end),
    }
    if args.seed is not None:
        params["seed"] = args.seed
    _, paths = submit("/generate-v2", {"image_base64": images, "params": params}, args.out, args.prefix or "anim_v2")
    size = _parse_size(args.size)
    postprocess(paths, args.cutout, args.grid, args.split, args.tolerance,
                frame_size=(size["x"], size["y"]), frame_count=args.frame_count or args.frames)


def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(description="Rika AI 像素生成 API 客户端")
    sub = p.add_subparsers(dest="cmd", required=True)

    sub.add_parser("credits", help="查询积分余额").set_defaults(func=cmd_credits)

    for name, func, label in (
        ("character", cmd_character, "生成像素角色（1 积分）"),
        ("item", cmd_item, "生成像素道具（1 积分）"),
    ):
        sp = sub.add_parser(name, help=label)
        sp.add_argument("--prompt", required=True)
        sp.add_argument("--image", help="可选参考图")
        sp.add_argument("--size", default="128", choices=["64", "128", "256"])
        sp.add_argument("--style", default="Anime", choices=["None", "Retro", "Anime"])
        sp.add_argument("--color", nargs="*", help="主导色，例如 #7FE3C4 #2B3A67")
        sp.add_argument("--cutout", action="store_true", help="删除纯色背景（原地 RGBA）")
        sp.add_argument("--tolerance", type=int, default=12)
        sp.add_argument("--out", default="docs/rika-test")
        sp.add_argument("--prefix")
        sp.set_defaults(func=func)

    mp = sub.add_parser("map", help="生成横板像素地图（2 积分）")
    mp.add_argument("--structure", required=True, help="必需的关卡结构图")
    mp.add_argument("--style-ref", help="可选画风参考图")
    mp.add_argument("--prompt", required=True)
    mp.add_argument("--style", default="Retro", choices=["Retro", "Anime"])
    mp.add_argument("--bg", default="Parallax", choices=["Parallax", "Flat", "None"])
    mp.add_argument("--color", nargs="*")
    mp.add_argument("--out", default="docs/rika-test")
    mp.add_argument("--prefix")
    mp.set_defaults(func=cmd_map)

    ap = sub.add_parser("animate", help="生成 V2 像素动画（6–8 积分，16–32 帧）")
    ap.add_argument("--start", required=True, help="起始帧 PNG")
    ap.add_argument("--mid", help="可选中间姿态")
    ap.add_argument("--end", help="可选结尾姿态（强烈建议给，减少伪影）")
    ap.add_argument("--prompt", required=True)
    ap.add_argument("--size", default="128x128")
    ap.add_argument("--frames", type=int, default=16, choices=[16, 20, 24, 32])
    ap.add_argument("--colors", type=int, default=64)
    ap.add_argument("--seed", type=int)
    ap.add_argument("--no-expand", action="store_true")
    ap.add_argument("--cutout", action="store_true", help="删除纯色背景（原地 RGBA）")
    ap.add_argument("--grid", help="spritesheet 网格，例如 6x3；省略时按像素尺寸自动推断")
    ap.add_argument("--frame-count", type=int, help="只拆前 N 帧（V2 输出可能带空格）")
    ap.add_argument("--split", action="store_true", help="按网格拆成单帧 PNG")
    ap.add_argument("--tolerance", type=int, default=12)
    ap.add_argument("--out", default="docs/rika-test")
    ap.add_argument("--prefix")
    ap.set_defaults(func=cmd_animate)

    jp = sub.add_parser("job", help="轮询已有任务并下载结果")
    jp.add_argument("gen_id")
    jp.add_argument("--out", default="docs/rika-test")
    jp.add_argument("--prefix")
    jp.add_argument("--cutout", action="store_true")
    jp.add_argument("--grid")
    jp.add_argument("--frame-count", type=int)
    jp.add_argument("--split", action="store_true")
    jp.add_argument("--tolerance", type=int, default=12)
    jp.set_defaults(func=cmd_job)

    return p


def main() -> None:
    args = build_parser().parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
