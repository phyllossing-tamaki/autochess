# -*- coding: utf-8 -*-
"""处理 3 个 Rika→ASF 动画：抽帧 → 抠底 → 检查漂移 → 拼图/GIF。

输入：docs/_local/anim3/<name>/generated.mp4
输出：docs/_local/anim3/<name>/frames/*.png（128 画布、透明）
      strip.png / anim.gif / manifest.json
"""

from __future__ import annotations

from pathlib import Path
import argparse
import json
import os
import shutil
import subprocess
from collections import deque

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = str(Path(__file__).resolve().parents[2])
BASE = os.path.join(ROOT, "docs", "_local", "anim3")
NAMES = ["knight", "ranger", "mage"]
FPS = 12
FRAMES = 16
TOL = 16


def ffmpeg() -> str:
    exe = shutil.which("ffmpeg")
    if exe:
        return exe
    local = os.environ.get("LOCALAPPDATA", "")
    for p in __import__("pathlib").Path(local).joinpath("Microsoft", "WinGet", "Packages").rglob("ffmpeg.exe"):
        return str(p)
    raise SystemExit("ffmpeg not found")


def extract(name: str) -> str:
    src = os.path.join(BASE, name, "generated.mp4")
    raw = os.path.join(BASE, name, "raw")
    os.makedirs(raw, exist_ok=True)
    subprocess.run([ffmpeg(), "-y", "-loglevel", "error", "-i", src,
                    os.path.join(raw, "raw_%02d.png")], check=True)
    return raw


def key_frame(im: Image.Image) -> Image.Image:
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()
    corners = [px[0, 0], px[w - 1, 0], px[0, h - 1], px[w - 1, h - 1]]
    br = np.median([[c[0], c[1], c[2]] for c in corners], axis=0)

    seen = np.zeros((h, w), dtype=bool)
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
        r, g, b, _ = px[x, y]
        if abs(r - br[0]) <= TOL and abs(g - br[1]) <= TOL and abs(b - br[2]) <= TOL:
            px[x, y] = (0, 0, 0, 0)
            q.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))

    # 视频压缩会在外圈留杂边；角色内容从不贴边（128 画布、内容在 30px 内），清掉 8px 外圈
    edge = 8
    for x in range(w):
        for y in list(range(edge)) + list(range(h - edge, h)):
            px[x, y] = (0, 0, 0, 0)
    for y in range(h):
        for x in list(range(edge)) + list(range(w - edge, w)):
            px[x, y] = (0, 0, 0, 0)
    return im


def main() -> None:
    global BASE, NAMES
    ap = argparse.ArgumentParser()
    ap.add_argument("--base", default=BASE)
    ap.add_argument("--names", nargs="*", default=NAMES)
    args = ap.parse_args()
    BASE = args.base
    NAMES = args.names
    for name in NAMES:
        raw = extract(name)
        files = sorted(f for f in os.listdir(raw) if f.endswith(".png"))
        out = os.path.join(BASE, name, "frames")
        os.makedirs(out, exist_ok=True)
        boxes = []
        for i, f in enumerate(files):
            im = key_frame(Image.open(os.path.join(raw, f)))
            b = im.getbbox()
            boxes.append(b)
            im.save(os.path.join(out, f"frame_{i:02d}.png"))

        # 漂移：内容包围盒中心 x / 底边 y
        cx = [(b[0] + b[2]) / 2 for b in boxes if b]
        by = [b[3] for b in boxes if b]
        drift = {
            "cx": round(max(cx) - min(cx), 1),
            "bottom": round(max(by) - min(by), 1),
        }

        # 拼图：0/5/10/15 帧，4×
        pick = [0, 5, 10, 15]
        tile = 128 * 4
        strip = Image.new("RGB", (tile * len(pick) + 20, tile + 40), (13, 15, 20))
        d = ImageDraw.Draw(strip)
        font = ImageFont.truetype(r"C:\Windows\Fonts\msyhbd.ttc", 18)
        d.text((10, 8), f"{name} · Rika V2 16 帧 · ASF 路由 · 4×", font=font, fill=(236, 240, 247))
        for j, i in enumerate(pick):
            im = Image.open(os.path.join(out, f"frame_{i:02d}.png"))
            big = im.resize((tile, tile), Image.NEAREST)
            strip.paste(big, (10 + j * tile, 36), big)
        strip.save(os.path.join(BASE, name, "strip.png"))

        # GIF：白底 3×，12fps
        gif = []
        for i in range(len(files)):
            im = Image.open(os.path.join(out, f"frame_{i:02d}.png"))
            bg = Image.new("RGB", im.size, (24, 28, 36))
            bg.paste(im, (0, 0), im)
            gif.append(bg.resize((im.width * 3, im.height * 3), Image.NEAREST))
        gif[0].save(os.path.join(BASE, name, "anim.gif"), save_all=True, append_images=gif[1:],
                    duration=int(1000 / FPS), loop=0, optimize=False)

        meta = {"name": name, "frames": len(files), "fps": FPS, "canvas": [128, 128],
                "content_bbox_first": boxes[0], "drift_px": drift}
        json.dump(meta, open(os.path.join(BASE, name, "manifest.json"), "w", encoding="utf-8"),
                  ensure_ascii=False, indent=2)
        print(name, "frames", len(files), "drift", drift, "bbox0", boxes[0])


if __name__ == "__main__":
    main()
