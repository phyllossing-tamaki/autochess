# -*- coding: utf-8 -*-
"""PerfectPixel 后处理 CLI：FFT/Sobel 估网格 + 网格采样，输出像素对齐图。

用法：
    python tools/art/perfect_pixel_tool.py in.png out.png
    python tools/art/perfect_pixel_tool.py in.png out.png --grid 960x540 --mode median
    python tools/art/perfect_pixel_tool.py in.png out.png --grid auto --upscale 1920x1080

说明：
- 自动检测通常给出 ~4px 网格（本项目的 1920 图约 480×270）；强制 960×540 得到 2px。
- 输出是网格数，不是 1920；需要回到 1920 时用 --upscale（NEAREST）。
- 它不能把 4px 边缘变成 1px；本项目正式 1px 管线仍用 finalize_map。
"""

from __future__ import annotations

import argparse

import numpy as np
from PIL import Image

try:
    from perfect_pixel import get_perfect_pixel
except ImportError as exc:  # pragma: no cover
    raise SystemExit("缺少 perfect-pixel：python -m pip install perfect-pixel") from exc


def parse_size(text: str) -> tuple[int, int] | None:
    if text.lower() == "auto":
        return None
    w, h = text.lower().split("x")
    return int(w), int(h)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("dst")
    ap.add_argument("--grid", default="auto", help="auto 或 WxH（输出网格数，如 960x540）")
    ap.add_argument("--mode", default="median", choices=["center", "median", "majority"])
    ap.add_argument("--min-size", type=float, default=4.0)
    ap.add_argument("--refine", type=float, default=0.25)
    ap.add_argument("--upscale", default="", help="可选：输出后 NEAREST 到 WxH，如 1920x1080")
    ap.add_argument("--pad-even", action="store_true", help="把奇数宽高复制边缘补到偶数（配合 2× 整数放大）")
    ap.add_argument("--pad-to", default="", help="把输出补/裁到指定网格尺寸，如 480x270")
    args = ap.parse_args()

    im = Image.open(args.src).convert("RGB")
    grid = parse_size(args.grid)
    print(f"input {args.src} {im.size}  grid={args.grid} mode={args.mode}")
    w, h, out = get_perfect_pixel(
        np.asarray(im),
        sample_method=args.mode,
        grid_size=grid,
        min_size=args.min_size,
        refine_intensity=args.refine,
        debug=False,
    )
    print(f"grid {w}x{h}  output {out.shape[1]}x{out.shape[0]}")

    res = Image.fromarray(out.astype(np.uint8))
    if args.pad_to:
        tw, th = parse_size(args.pad_to)
        arr = np.asarray(res)
        oh, ow = arr.shape[:2]
        if ow < tw:
            arr = np.concatenate([arr, np.repeat(arr[:, -1:, :], tw - ow, axis=1)], axis=1)
        if oh < th:
            arr = np.concatenate([arr, np.repeat(arr[-1:, :, :], th - oh, axis=0)], axis=0)
        arr = arr[:th, :tw, :]
        res = Image.fromarray(arr)
        print(f"pad-to {ow}x{oh} -> {res.size[0]}x{res.size[1]}")
    if args.pad_even:
        arr = np.asarray(res)
        ow, oh = res.size
        if ow % 2:
            arr = np.concatenate([arr, arr[:, -1:, :]], axis=1)
        if oh % 2:
            arr = np.concatenate([arr, arr[-1:, :, :]], axis=0)
        res = Image.fromarray(arr)
        print(f"pad-even {ow}x{oh} -> {res.size[0]}x{res.size[1]}")
    if args.upscale:
        tw, th = parse_size(args.upscale)
        res = res.resize((tw, th), Image.Resampling.NEAREST)
    res.save(args.dst)
    print(f"saved {args.dst} {res.size}")


if __name__ == "__main__":
    main()
