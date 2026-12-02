# -*- coding: utf-8 -*-
"""把 Rika 高分辨率地图收成项目像素规格（去模糊）。

流程：
  1. 居中裁到目标宽高比（默认 1920×1080）；
  2. BOX 缩到逻辑分辨率（默认 block=2 → 960×540），避免 LANCZOS 振铃/中间色；
  3. 量化到有限色板（默认 32 色，无抖动）；
  4. 可选：对强边缘做 1px 压暗（默认阈值 40，压暗 28%），让石头/藤蔓/地形轮廓变硬；
  5. NEAREST 整数放大回 1920×1080，保证每个色块是 2×2。

用法：
  python tools/art/finalize_map.py in.png out.png
  python tools/art/finalize_map.py in.png out.png --colors 48 --outline 40
  python tools/art/finalize_map.py in.png out.png --block 3 --colors 32
"""

from __future__ import annotations

import argparse

from PIL import Image


def crop_to_aspect(im: Image.Image, ratio: float) -> Image.Image:
	w, h = im.size
	if abs(w / h - ratio) < 1e-4:
		return im
	if w / h > ratio:
		nw = int(round(h * ratio))
		x = (w - nw) // 2
		return im.crop((x, 0, x + nw, h))
	nh = int(round(w / ratio))
	y = (h - nh) // 2
	return im.crop((0, y, w, y + nh))


def darken_strong_edges(im: Image.Image, threshold: int, factor: float) -> Image.Image:
	"""比较右/下邻居；强边缘处把当前像素压暗，形成 1px 轮廓。

	只在逻辑分辨率上做（例如 960×540），放大后就是 2px 轮廓。
	阈值越高越只保留大轮廓；纹理噪声不会被全部描边。
	"""
	if threshold <= 0:
		return im
	src = im.load()
	out = im.copy()
	dst = out.load()
	w, h = im.size
	f = max(0.0, min(1.0, factor))
	for y in range(h - 1):
		for x in range(w - 1):
			r, g, b = src[x, y]
			r2, g2, b2 = src[x + 1, y]
			r3, g3, b3 = src[x, y + 1]
			d = max(
				abs(r - r2),
				abs(g - g2),
				abs(b - b2),
				abs(r - r3),
				abs(g - g3),
				abs(b - b3),
			)
			if d >= threshold:
				dst[x, y] = (int(r * f), int(g * f), int(b * f))
	return out


def finalize(
	src: str,
	dst: str,
	out_w: int = 1920,
	out_h: int = 1080,
	block: int = 2,
	colors: int = 32,
	outline: int = 40,
	outline_factor: float = 0.72,
) -> Image.Image:
	im = Image.open(src).convert("RGB")
	im = crop_to_aspect(im, out_w / out_h)

	lw, lh = max(1, out_w // block), max(1, out_h // block)
	small = im.resize((lw, lh), Image.Resampling.BOX)

	if colors > 0:
		small = (
			small.quantize(colors=colors, method=Image.MEDIANCUT, dither=Image.Dither.NONE)
			.convert("RGB")
		)

	small = darken_strong_edges(small, outline, outline_factor)

	out = small.resize((out_w, out_h), Image.Resampling.NEAREST)
	out.save(dst)
	print(f"输出: {dst}  {out_w}x{out_h}  block={block} colors={colors} outline={outline}")
	return out


def main() -> None:
	ap = argparse.ArgumentParser(description="Rika 地图后处理：BOX 缩放 + 限色 + 边缘压暗 + 整数放大")
	ap.add_argument("src")
	ap.add_argument("dst")
	ap.add_argument("--size", default="1920x1080", help="目标尺寸，如 1920x1080")
	ap.add_argument("--block", type=int, default=2, help="像素块大小（整数放大倍数）")
	ap.add_argument("--colors", type=int, default=32, help="量化色数，0=不限色")
	ap.add_argument("--outline", type=int, default=40, help="边缘压暗阈值，0=关闭")
	ap.add_argument("--outline-factor", type=float, default=0.72, help="边缘压暗系数，越小越黑")
	args = ap.parse_args()

	w, h = (int(v) for v in args.size.lower().split("x"))
	finalize(args.src, args.dst, w, h, args.block, args.colors, args.outline, args.outline_factor)


if __name__ == "__main__":
	main()
