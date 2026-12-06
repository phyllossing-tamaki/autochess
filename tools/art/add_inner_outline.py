# -*- coding: utf-8 -*-
"""给动画帧补 1px 内侧描边：和静帧 finish_units64 的规则一致。

不缩放、不改剪影：只把剪影第 1 圈改成指定颜色（静帧的最深色）。

用法：
  python tools/art/add_inner_outline.py --dir assets/sprites/units/anim/mage_cast/frames --color "#171514"
  python tools/art/add_inner_outline.py --dir assets/sprites/units/anim/knight_idle/frames --color "#030508"
"""

from __future__ import annotations

import argparse
import os

import numpy as np
from PIL import Image, ImageFilter


def hex_rgb(text: str) -> tuple[int, int, int]:
    t = text.strip().lstrip("#")
    return int(t[0:2], 16), int(t[2:4], 16), int(t[4:6], 16)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dir", required=True)
    ap.add_argument("--color", required=True)
    args = ap.parse_args()
    color = hex_rgb(args.color)

    files = sorted(f for f in os.listdir(args.dir) if f.endswith(".png"))
    for f in files:
        path = os.path.join(args.dir, f)
        im = Image.open(path).convert("RGBA")
        a = im.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
        er = a.filter(ImageFilter.MinFilter(3))
        ring = (np.array(a) > 0) & (np.array(er) == 0)
        arr = np.array(im)
        arr[ring, 0], arr[ring, 1], arr[ring, 2] = color
        arr[ring, 3] = 255
        Image.fromarray(arr, "RGBA").save(path)
    print(f"{len(files)} frames -> {args.color} ({args.dir})")


if __name__ == "__main__":
    main()
