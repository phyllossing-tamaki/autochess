# -*- coding: utf-8 -*-
"""给动画锁一套共享调色板，减少逐帧颜色漂移/闪烁。

做法：把所有帧的不透明像素汇总做一次 median-cut（默认 48 色），
再把每一帧的每个像素映射到最近的调色板色（不做抖动）。

用法：
  python tools/art/lock_anim_palette.py --dir <frames> --out <out_dir> --colors 48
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
    ap.add_argument("--colors", type=int, default=48)
    ap.add_argument("--palette-from", help="用这张 PNG 的现有颜色作为目标调色板（推荐：静帧 finish 后的图）")
    args = ap.parse_args()

    files = sorted(f for f in os.listdir(args.dir) if f.startswith("frame_") and f.endswith(".png"))
    if not files:
        raise SystemExit("no frame_*.png")
    frames = [np.array(Image.open(os.path.join(args.dir, f)).convert("RGBA")) for f in files]

    if args.palette_from:
        src = Image.open(args.palette_from).convert("RGBA")
        sa = np.array(src)
        sm = sa[:, :, 3] > 0
        cols = np.unique(sa[sm][:, :3], axis=0)
        pal = cols.astype(np.int16)
        print("palette", len(pal), "from", args.palette_from)
    else:
        # 汇总所有不透明像素，打包成一张图做 median cut
        pixels = []
        for a in frames:
            m = a[:, :, 3] > 0
            pixels.append(a[m][:, :3])
        allpix = np.concatenate(pixels, axis=0)
        h = (len(allpix) + 4095) // 4096
        canvas = np.zeros((h, 4096, 3), dtype=np.uint8)
        canvas.reshape(-1, 3)[: len(allpix)] = allpix
        pal_img = Image.fromarray(canvas, "RGB").quantize(colors=args.colors, method=Image.MEDIANCUT)
        pal = np.array(pal_img.getpalette()[: args.colors * 3], dtype=np.uint8).reshape(-1, 3).astype(np.int16)
        print("palette", len(pal), "from", len(allpix), "px")

    os.makedirs(args.out, exist_ok=True)
    pal32 = pal.astype(np.int32)
    for f, a in zip(files, frames):
        m = a[:, :, 3] > 0
        px = a[m][:, :3].astype(np.int32)
        # 最近色（分块；平方和用 int32，避免 int16 溢出）
        out = np.empty_like(px)
        for i in range(0, len(px), 8192):
            chunk = px[i:i + 8192]
            d = ((chunk[:, None, :] - pal32[None, :, :]) ** 2).sum(axis=2)
            out[i:i + 8192] = pal32[d.argmin(axis=1)]
        out = out.astype(np.uint8)
        res = a.copy()
        res[m, :3] = out.astype(np.uint8)
        Image.fromarray(res, "RGBA").save(os.path.join(args.out, f))
    print("saved", args.out, len(files), "frames")


if __name__ == "__main__":
    main()
