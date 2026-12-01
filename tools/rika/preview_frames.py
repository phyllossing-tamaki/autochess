#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把 *_frames 目录压成带棋盘格的 GIF 预览。

    python tools/rika/preview_frames.py docs/rika-test/knight_idle_cut_0_frames \
        --out docs/rika-test/knight_idle_preview.gif --fps 12 --scale 2
"""

from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image


def checker(width: int, height: int, cell: int = 8) -> Image.Image:
    im = Image.new("RGBA", (width, height), (32, 36, 44, 255))
    px = im.load()
    for y in range(height):
        for x in range(width):
            if ((x // cell) + (y // cell)) % 2 == 0:
                px[x, y] = (24, 27, 34, 255)
    return im


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("frames", help="包含 frame_XX.png 的目录")
    ap.add_argument("--out", required=True)
    ap.add_argument("--fps", type=int, default=12)
    ap.add_argument("--scale", type=int, default=2)
    args = ap.parse_args()

    files = sorted(Path(args.frames).glob("frame_*.png"))
    if not files:
        raise SystemExit(f"没有找到 frame_*.png：{args.frames}")

    images = [Image.open(p).convert("RGBA") for p in files]
    w, h = images[0].size
    if args.scale != 1:
        w, h = w * args.scale, h * args.scale
        images = [im.resize((w, h), Image.Resampling.NEAREST) for im in images]
    bg = checker(w, h)
    composed = [Image.alpha_composite(bg, im) for im in images]
    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    composed[0].save(
        out,
        save_all=True,
        append_images=composed[1:],
        duration=int(1000 / args.fps),
        loop=0,
        disposal=2,
        optimize=False,
    )
    print(out, f"{len(composed)} frames", f"{w}x{h}", f"{args.fps}fps")


if __name__ == "__main__":
    main()
