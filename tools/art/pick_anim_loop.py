# -*- coding: utf-8 -*-
"""从 16 帧里挑一个干净循环：按“近白瑕疵像素”找最长连续窗口。

用法：python tools/art/pick_anim_loop.py --base docs/_local/anim3b --names knight ranger mage
输出：<base>/<name>/loop/*.png、loop_strip.png、loop.gif、qc.json、contact.png
"""

from __future__ import annotations

import argparse
import json
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont


def white_count(im: Image.Image) -> int:
    a = np.array(im.convert("RGBA")).astype(float)
    m = a[:, :, 3] > 0
    lum = 0.299 * a[:, :, 0] + 0.587 * a[:, :, 1] + 0.114 * a[:, :, 2]
    return int(((lum > 215) & m).sum())


def area(im: Image.Image) -> int:
    return int((np.array(im.convert("RGBA"))[:, :, 3] > 0).sum())


def iou(a: Image.Image, b: Image.Image) -> float:
    ma = np.array(a.convert("RGBA"))[:, :, 3] > 0
    mb = np.array(b.convert("RGBA"))[:, :, 3] > 0
    u = (ma | mb).sum()
    return float((ma & mb).sum() / u) if u else 0.0


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--base", required=True)
    ap.add_argument("--names", nargs="+", required=True)
    args = ap.parse_args()

    font = ImageFont.truetype(r"C:\Windows\Fonts\msyhbd.ttc", 14)
    for name in args.names:
        d = os.path.join(args.base, name, "frames")
        files = sorted(f for f in os.listdir(d) if f.endswith(".png"))
        ims = [Image.open(os.path.join(d, f)).convert("RGBA") for f in files]
        whites = [white_count(i) for i in ims]
        areas = [area(i) for i in ims]
        ious = [iou(ims[0], i) for i in ims]
        ref_white = whites[0]
        th = max(60, ref_white + 60)
        clean = [w <= th for w in whites]

        n = len(ims)
        best_s, best_l = 0, 0
        for s in range(n):
            if not clean[s]:
                continue
            l = 0
            while l < n and clean[(s + l) % n]:
                l += 1
            if l > best_l:
                best_s, best_l = s, l
        if best_l < 6:
            best_s, best_l = 0, n

        picked = [(best_s + i) % n for i in range(best_l)]
        loop_dir = os.path.join(args.base, name, "loop")
        os.makedirs(loop_dir, exist_ok=True)
        loop = [ims[i] for i in picked]
        for i, im in enumerate(loop):
            im.save(os.path.join(loop_dir, f"frame_{i:02d}.png"))

        # 拼图 4×
        tile = 128 * 4
        strip = Image.new("RGB", (tile * len(loop) + 20, tile + 40), (13, 15, 20))
        dr = ImageDraw.Draw(strip)
        dr.text((10, 8), f"{name} · clean loop {len(loop)} 帧 · 4×", font=font, fill=(236, 240, 247))
        for j, im in enumerate(loop):
            big = im.resize((tile, tile), Image.NEAREST)
            strip.paste(big, (10 + j * tile, 36), big)
        strip.save(os.path.join(args.base, name, "loop_strip.png"))

        # GIF 3×
        gif = []
        for im in loop:
            bg = Image.new("RGB", im.size, (24, 28, 36))
            bg.paste(im, (0, 0), im)
            gif.append(bg.resize((im.width * 3, im.height * 3), Image.NEAREST))
        gif[0].save(os.path.join(args.base, name, "loop.gif"), save_all=True, append_images=gif[1:],
                    duration=83, loop=0, optimize=False)

        # 16 帧总览 2×，标索引 + white
        cols = 8
        rows = (n + cols - 1) // cols
        cell = 128 * 2
        contact = Image.new("RGB", (cols * cell, rows * (cell + 22) + 8), (13, 15, 20))
        dc = ImageDraw.Draw(contact)
        for i, im in enumerate(ims):
            bg = Image.new("RGB", im.size, (24, 28, 36))
            bg.paste(im, (0, 0), im)
            x, y = (i % cols) * cell, (i // cols) * (cell + 22) + 4
            contact.paste(bg.resize((cell, cell), Image.NEAREST), (x, y))
            dc.text((x + 4, y + cell + 2), f"#{i} w={whites[i]}", font=font,
                    fill=(143, 224, 168) if clean[i] else (255, 155, 138))
        contact.save(os.path.join(args.base, name, "contact.png"))

        qc = {"name": name, "frames": n, "threshold": th, "clean": clean,
              "picked": picked, "whites": whites, "areas": areas,
              "iou_vs_first": [round(v, 3) for v in ious]}
        json.dump(qc, open(os.path.join(args.base, name, "qc.json"), "w", encoding="utf-8"),
                  ensure_ascii=False, indent=2)
        print(f"{name}: {best_l} 帧 loop  start={best_s}  whites={whites}")


if __name__ == "__main__":
    main()
