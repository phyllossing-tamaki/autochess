# -*- coding: utf-8 -*-
"""把一张 1920×1080 背景导出为运行时 DOF 两层：sharp + blur。"""

from __future__ import annotations

import argparse
import os

from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("out_dir")
    ap.add_argument("--radius", type=float, default=6.0)
    args = ap.parse_args()

    im = Image.open(args.src).convert("RGB")
    if im.size != (1920, 1080):
        raise SystemExit(f"需要 1920x1080，实际 {im.size}")
    os.makedirs(args.out_dir, exist_ok=True)
    sharp = os.path.join(args.out_dir, "bg_sharp.png")
    blur = os.path.join(args.out_dir, "bg_blur.png")
    im.save(sharp)
    im.filter(ImageFilter.GaussianBlur(args.radius)).save(blur)
    print(sharp, im.size)
    print(blur, im.size, "radius", args.radius)


if __name__ == "__main__":
    main()
