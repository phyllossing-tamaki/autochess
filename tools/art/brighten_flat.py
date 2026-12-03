# -*- coding: utf-8 -*-
"""给无描边/平涂地图做轻微提亮/提饱和。

用法：
    python tools/art/brighten_flat.py in.png out.png
    python tools/art/brighten_flat.py in.png out.png --sat 1.06 --val 1.07 --add 3
"""

from __future__ import annotations

import argparse

import numpy as np
from PIL import Image


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("dst")
    ap.add_argument("--sat", type=float, default=1.06, help="饱和度倍率")
    ap.add_argument("--val", type=float, default=1.07, help="明度倍率")
    ap.add_argument("--add", type=float, default=3.0, help="明度加值（0-255）")
    args = ap.parse_args()

    im = Image.open(args.src).convert("RGB")
    hsv = np.asarray(im.convert("HSV")).astype(np.float32)
    hsv[..., 1] = np.clip(hsv[..., 1] * args.sat, 0, 255)
    hsv[..., 2] = np.clip(hsv[..., 2] * args.val + args.add, 0, 255)
    out = Image.fromarray(hsv.astype(np.uint8), "HSV").convert("RGB")
    out.save(args.dst)
    print(args.dst, out.size)


if __name__ == "__main__":
    main()
