# -*- coding: utf-8 -*-
"""对比 Rika 128 的两种接入：fill（画满 + 块级 2×）vs small（小体型 native）。

输入目录约定：<dir>/<key>_fill_0.png、<dir>/<key>_small_0.png
输出：
- <dir>/<key>_fill_64.png：块级 2× 降采样后的 64 单位（24 色，脚底 60）
- <dir>/<key>_small_native64.png：小体型放到 64 画布（不缩放，脚底 60）
- <dir>/compare_128_modes.png：对比图
- 控制台打印测量表
"""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
import block_downsample_64 as B

KEYS = ["warrior", "ranger", "rogue", "skeleton"]
LABEL = {"warrior": "战士", "ranger": "游侠", "rogue": "盗贼", "skeleton": "骷髅兵"}


def measure(path: Path) -> dict:
	im = Image.open(path).convert("RGB")
	a = np.asarray(im)
	bg = B._bg_color(a)
	alpha = B.block_alpha(a, bg, 20)
	ys, xs = np.where(alpha)
	content = (int(xs.max() - xs.min() + 1), int(ys.max() - ys.min() + 1))
	h, w, _ = a.shape
	b = a[: h // 2 * 2, : w // 2 * 2].reshape(h // 2, 2, w // 2, 2, 3)
	uniform = float((b == b[:, 0:1, :, 0:1, :]).all(axis=(1, 3, 4)).mean()) * 100
	return {"content": content, "uniform2x2": round(uniform, 1)}


def small_native64(path: Path) -> Image.Image:
	"""小体型 128 → 抠底 → 内容 1:1 放到 64 画布（不缩放）。"""
	im = Image.open(path).convert("RGB")
	a = np.asarray(im)
	bg = B._bg_color(a)
	alpha = B.block_alpha(a, bg, 20)
	rgba = Image.fromarray(np.dstack([a, alpha.astype(np.uint8) * 255]), "RGBA")
	ys, xs = np.where(alpha)
	crop = rgba.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
	# 小体型在 64 画布里按原始像素放（128 图的 1 像素 = 64 画布的 0.5 px，这里保留 2px art：直接 2× 缩到 64）
	crop = crop.resize((max(1, crop.width // 2), max(1, crop.height // 2)), Image.Resampling.NEAREST)
	w, h = crop.size
	if h > 60:
		s = 60 / h
		crop = crop.resize((max(1, round(w * s)), 60), Image.Resampling.NEAREST)
		w, h = crop.size
	out = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
	out.alpha_composite(crop, ((64 - w) // 2, 60 - h))
	return out


def cell(im: Image.Image, scale: int = 4) -> Image.Image:
	bg = Image.new("RGBA", (64, 64), (34, 38, 46, 255))
	bg.alpha_composite(im)
	return bg.resize((64 * scale, 64 * scale), Image.Resampling.NEAREST).convert("RGB")


def main() -> None:
	base = Path(sys.argv[1] if len(sys.argv) > 1 else "docs/_local/rika128_batch")
	rows = []
	cells = {}
	for key in KEYS:
		fill_src = base / f"{key}_fill_0.png"
		small_src = base / f"{key}_small_0.png"
		if not fill_src.exists() or not small_src.exists():
			print("skip", key, "missing")
			continue
		fill64 = base / f"{key}_fill_64.png"
		B.run(fill_src, fill64, 24, 60, 64, 20)
		small64 = base / f"{key}_small_native64.png"
		small_native64(small_src).save(small64)

		mf = measure(fill_src)
		ms = measure(small_src)
		f = np.asarray(Image.open(fill64).convert("RGBA"))
		fm = f[..., 3] > 0
		fys, fxs = np.where(fm)
		rows.append({
			"key": key,
			"fill_src": mf["content"],
			"fill64": (int(fxs.max() - fxs.min() + 1), int(fys.max() - fys.min() + 1)),
			"fill_colors": int(len(np.unique(f[..., :3][fm], axis=0))),
			"small_src": ms["content"],
			"small_uniform": ms["uniform2x2"],
			"fill_uniform": mf["uniform2x2"],
		})
		cells[key] = (cell(Image.open(fill64).convert("RGBA")), cell(Image.open(small64).convert("RGBA")))

	if not rows:
		print("no data")
		return

	print(f"{'char':10s} {'fill_src':>10s} {'fill64':>9s} {'colors':>7s} {'small_src':>10s} {'2x2 f/s':>12s}")
	for r in rows:
		print(f"{r['key']:10s} {str(r['fill_src']):>10s} {str(r['fill64']):>9s} "
			f"{r['fill_colors']:>7d} {str(r['small_src']):>10s} "
			f"{str(r['fill_uniform'])+'/'+str(r['small_uniform']):>12s}")

	scale = 4
	colw = 64 * scale
	pad = 18
	top = 92
	W = pad + len(rows) * (colw + pad) + 90
	H = top + 2 * (colw + 44) + 40
	out = Image.new("RGB", (W, H), (13, 15, 20))
	d = ImageDraw.Draw(out)
	font_path = r"C:\Windows\Fonts\msyhbd.ttc"
	title = ImageFont.truetype(font_path, 24)
	lab = ImageFont.truetype(font_path, 15)
	small = ImageFont.truetype(r"C:\Windows\Fonts\msyh.ttc", 12)
	d.text((pad, 16), "Rika 128 两种接入：画满+块级2× vs 小体型native（同一 64 画布 / 4×）", font=title, fill=(236, 240, 247))
	d.text((pad, 50), "上排：128 画满 → 块级精确 2× → 64；下排：128 小体型 → 1:1 放进 64（不放大）。", font=small, fill=(150, 160, 175))

	row_names = ["画满 + 块级2×", "小体型 native 1:1"]
	for ri, rname in enumerate(row_names):
		y = top + ri * (colw + 44)
		d.text((4, y + colw // 2), rname, font=small, fill=(190, 200, 210))
		for ci, r in enumerate(rows):
			x = 90 + ci * (colw + pad)
			if ci == 0 and ri == 0:
				pass
			img = cells[r["key"]][ri]
			out.paste(img, (x, y))
			d.rectangle((x, y, x + colw - 1, y + colw - 1), outline=(90, 105, 125), width=1)
			if ri == 0:
				d.text((x, y - 20), f"{LABEL.get(r['key'], r['key'])}", font=lab, fill=(236, 240, 247))
			if ri == 0:
				meta = f"内容 {r['fill64'][0]}×{r['fill64'][1]} / {r['fill_colors']}色"
			else:
				meta = f"内容 {r['small_src'][0]//2}×{r['small_src'][1]//2} / 2px art"
			d.text((x, y + colw + 3), meta, font=small, fill=(170, 180, 190))

	out.save(base / "compare_128_modes.png")
	print("saved", base / "compare_128_modes.png")


if __name__ == "__main__":
	main()
