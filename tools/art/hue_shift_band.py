# -*- coding: utf-8 -*-
"""按色相带做定向偏移（用于补色相族，不重生成、不加噪点）。

用法：
    python tools/art/hue_shift_band.py in.png out.png \
        --hue-lo 145 --hue-hi 180 --shift 30

默认只影响饱和度/明度在合理范围内的像素，避免动到黑边/高光。
"""

from __future__ import annotations

import argparse

import numpy as np
from PIL import Image


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("dst")
    ap.add_argument("--hue-lo", type=float, default=145.0)
    ap.add_argument("--hue-hi", type=float, default=180.0)
    ap.add_argument("--shift", type=float, default=30.0, help="色相偏移（度，可负）")
    ap.add_argument("--sat-min", type=float, default=0.15)
    ap.add_argument("--val-min", type=float, default=0.12)
    ap.add_argument("--val-max", type=float, default=0.86)
    args = ap.parse_args()

    im = Image.open(args.src).convert("RGB")
    hsv = np.asarray(im.convert("HSV")).astype(np.int16)
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]

    lo = int(args.hue_lo / 360.0 * 255.0)
    hi = int(args.hue_hi / 360.0 * 255.0)
    mask = (
        (h >= lo)
        & (h <= hi)
        & (s > args.sat_min * 255.0)
        & (v > args.val_min * 255.0)
        & (v < args.val_max * 255.0)
    )

    shift = int(round(args.shift / 360.0 * 255.0))
    h2 = h.copy()
    h2[mask] = (h[mask] + shift) % 256
    out = np.stack([h2, s, v], axis=-1).astype(np.uint8)
    Image.fromarray(out, "HSV").convert("RGB").save(args.dst)
    print(
        f"{args.dst}  hue {args.hue_lo:.0f}-{args.hue_hi:.0f} shift {args.shift:+.0f}  "
        f"pixels {int(mask.sum())}"
    )


if __name__ == "__main__":
    main()
