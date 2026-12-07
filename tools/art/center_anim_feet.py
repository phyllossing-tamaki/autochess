# -*- coding: utf-8 -*-
"""把跑动动画按“脚底质心 + 底边”重新对齐到固定画布，去掉位移漂移。

用法：
  python tools/art/center_anim_feet.py --dir <frames> --out <out_dir> --canvas 128 --foot-y 91

每帧：
  - 取 alpha 底边以上 N 行的像素，算脚底质心 x
  - 平移，使脚底质心 = canvas/2，内容底边 = foot_y
  - 贴回固定画布（不缩放）
"""

from __future__ import annotations

import argparse
import os

import numpy as np
from PIL import Image


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dir", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--canvas", type=int, default=128)
    ap.add_argument("--foot-y", type=int, default=91)
    ap.add_argument("--foot-rows", type=int, default=6)
    ap.add_argument("--mode", choices=("feet", "upper"), default="feet",
                    help="feet=脚底质心；upper=上半身质心（跑动推荐）")
    args = ap.parse_args()

    os.makedirs(args.out, exist_ok=True)
    files = sorted(f for f in os.listdir(args.dir) if f.endswith(".png"))
    c = args.canvas
    anchor = c / 2.0
    for f in files:
        im = Image.open(os.path.join(args.dir, f)).convert("RGBA")
        a = np.array(im)
        mask = a[:, :, 3] > 0
        ys, xs = np.where(mask)
        if len(xs) == 0:
            im.save(os.path.join(args.out, f))
            continue
        bottom = int(ys.max())
        if args.mode == "upper":
            top = int(ys.min())
            upper = mask & (np.arange(a.shape[0])[:, None] <= top + (bottom - top) * 0.6)
            uys, uxs = np.where(upper)
            feet_cx = float(uxs.mean()) if len(uxs) else float(xs.mean())
        else:
            feet = mask & (np.arange(a.shape[0])[:, None] >= bottom - args.foot_rows + 1)
            fys, fxs = np.where(feet)
            feet_cx = float(fxs.mean()) if len(fxs) else float(xs.mean())
        dx = int(round(anchor - feet_cx))
        dy = int(round(args.foot_y - bottom))
        canvas = Image.new("RGBA", (c, c), (0, 0, 0, 0))
        canvas.alpha_composite(im, (dx, dy))
        canvas.save(os.path.join(args.out, f))
        print(f, "feet_cx=%.1f dx=%d dy=%d" % (feet_cx, dx, dy))


if __name__ == "__main__":
    main()
