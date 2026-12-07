# -*- coding: utf-8 -*-
"""Rika 网页动画 → 项目管线。

输入：网页 V2 的 6×4 精灵表（768×512，128/帧），或网页「导出序列帧」的文件夹。
处理：抠底 → 清 8px 外圈 → 全帧保留（攻击/施法就是 one-shot）→ 960 放置预览。
可选 --qc-loop：再用 pick_anim_loop 剪一个干净循环（待机/走路用）。

输出：docs/_local/web_anim/<name>/
  frames/            128 画布、透明，可直接按 64 格内容尺寸使用
  sequence_strip.png 抽样 8 帧 ×4
  anim.gif           全帧 ×3
  preview_960.png    第 0 帧放进 960 棋盘
  manifest.json      帧数、内容包围盒、漂移

用法：
  python tools/art/ingest_rika_web.py --sheet docs/_local/rika_web/knight_web24.png --name knight_idle
  python tools/art/ingest_rika_web.py --frames <dir> --name knight_attack --qc-loop
"""

from __future__ import annotations

from pathlib import Path
import argparse
import json
import os
import subprocess
import sys
from collections import deque

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = str(Path(__file__).resolve().parents[2])
OUT = os.path.join(ROOT, "docs", "_local", "web_anim")
BG960 = os.path.join(ROOT, "assets", "sprites", "maps", "a2_14_checkpoint_960", "bg_sharp.png")
CELL = 64
ORIGIN = (224, 121)
TOL = 16


def key(im: Image.Image) -> Image.Image:
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()
    br = px[0, 0][:3]
    seen = np.zeros((h, w), bool)
    q = deque()
    for x in range(w):
        q.append((x, 0)); q.append((x, h - 1))
    for y in range(h):
        q.append((0, y)); q.append((w - 1, y))
    while q:
        x, y = q.popleft()
        if x < 0 or y < 0 or x >= w or y >= h or seen[y, x]:
            continue
        seen[y, x] = True
        p = px[x, y]
        if abs(p[0] - br[0]) <= TOL and abs(p[1] - br[1]) <= TOL and abs(p[2] - br[2]) <= TOL:
            px[x, y] = (0, 0, 0, 0)
            q.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    edge = 8
    for x in range(w):
        for y in list(range(edge)) + list(range(h - edge, h)):
            px[x, y] = (0, 0, 0, 0)
    for y in range(h):
        for x in list(range(edge)) + list(range(w - edge, w)):
            px[x, y] = (0, 0, 0, 0)
    return im


def prepare(im: Image.Image) -> Image.Image:
    """网页「导出序列帧」已经带 alpha；网页原始 out_0.png 是平底色，需要抠。"""
    im = im.convert("RGBA")
    alpha = np.array(im.getchannel("A"))
    if alpha.min() < 250:
        arr = np.array(im)
        arr[:, :, 3] = np.where(arr[:, :, 3] >= 128, 255, 0).astype("uint8")
        return Image.fromarray(arr, "RGBA")
    return key(im)


def split_sheet(path: str) -> list[Image.Image]:
    sheet = Image.open(path).convert("RGBA")
    cols, rows = sheet.width // 128, sheet.height // 128
    return [prepare(sheet.crop((c * 128, r * 128, (c + 1) * 128, (r + 1) * 128)))
            for r in range(rows) for c in range(cols)]


def load_frames(path: str) -> list[Image.Image]:
    files = sorted(f for f in os.listdir(path) if f.lower().endswith((".png", ".webp")))
    return [prepare(Image.open(os.path.join(path, f))) for f in files]


def preview_960(frame: Image.Image, out: str) -> None:
    bg = Image.open(BG960).convert("RGBA")
    b = frame.getbbox()
    used = frame.crop(b)
    cx = ORIGIN[0] + 3 * CELL + CELL // 2
    foot = ORIGIN[1] + 2 * CELL
    bg.alpha_composite(used, (round(cx - (b[0] + b[2]) / 2), round(foot - b[3])))
    bg.convert("RGB").save(out)


def strip(frames: list[Image.Image], out: str, name: str, fps: int) -> None:
    font = ImageFont.truetype(r"C:\Windows\Fonts\msyhbd.ttc", 18)
    pick = [frames[i] for i in np.linspace(0, len(frames) - 1, min(8, len(frames))).astype(int)]
    tile = 128 * 4
    sheet = Image.new("RGB", (tile * len(pick) + 20, tile + 44), (13, 15, 20))
    d = ImageDraw.Draw(sheet)
    d.text((10, 8), f"{name} · 网页 V2 · {len(frames)} 帧 · {fps}fps · 4×", font=font, fill=(236, 240, 247))
    for j, im in enumerate(pick):
        big = im.resize((tile, tile), Image.NEAREST)
        sheet.paste(big, (10 + j * tile, 40), big)
    sheet.save(out)

    gif = []
    for im in frames:
        bg = Image.new("RGB", im.size, (24, 28, 36))
        bg.paste(im, (0, 0), im)
        gif.append(bg.resize((im.width * 3, im.height * 3), Image.NEAREST))
    gif[0].save(out.replace("sequence_strip.png", "anim.gif"), save_all=True,
                append_images=gif[1:], duration=int(1000 / fps), loop=0, optimize=False)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--sheet")
    ap.add_argument("--frames")
    ap.add_argument("--name", required=True)
    ap.add_argument("--out", default=OUT)
    ap.add_argument("--fps", type=int, default=12)
    ap.add_argument("--qc-loop", action="store_true", help="再剪一个干净循环（待机/走路）")
    args = ap.parse_args()

    if bool(args.sheet) == bool(args.frames):
        raise SystemExit("需要 --sheet 或 --frames 二选一")

    frames = split_sheet(args.sheet) if args.sheet else load_frames(args.frames)
    base = os.path.join(args.out, args.name)
    fdir = os.path.join(base, "frames")
    os.makedirs(fdir, exist_ok=True)
    for old in os.listdir(fdir):
        if old.endswith(".png"):
            os.remove(os.path.join(fdir, old))
    for i, im in enumerate(frames):
        im.save(os.path.join(fdir, f"frame_{i:02d}.png"))

    boxes = [im.getbbox() for im in frames]
    cx = [(b[0] + b[2]) / 2 for b in boxes]
    meta = {
        "name": args.name,
        "frames": len(frames),
        "fps": args.fps,
        "canvas": [128, 128],
        "bbox_first": boxes[0],
        "bbox_cx_drift": round(max(cx) - min(cx), 1),
        "bbox_bottom_drift": round(max(b[3] for b in boxes) - min(b[3] for b in boxes), 1),
        "source": args.sheet or args.frames,
    }
    json.dump(meta, open(os.path.join(base, "manifest.json"), "w", encoding="utf-8"),
              ensure_ascii=False, indent=2)

    preview_960(frames[0], os.path.join(base, "preview_960.png"))
    strip(frames, os.path.join(base, "sequence_strip.png"), args.name, args.fps)

    if args.qc_loop:
        subprocess.run([sys.executable, os.path.join(ROOT, "tools", "art", "pick_anim_loop.py"),
                        "--base", args.out, "--names", args.name], check=True)

    print("done:", base, meta)


if __name__ == "__main__":
    main()
