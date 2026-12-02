# -*- coding: utf-8 -*-
"""从品红背景道具总表提取 sprite，并归一化到 64 网格。"""

from __future__ import annotations

import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "docs", "_local", "props_sheet_0.png")
OUT = os.path.join(ROOT, "assets", "sprites", "props", "64")
os.makedirs(OUT, exist_ok=True)

# structure 坐标（1920×1080）
SW, SH = 1920, 1080
M, G = 24, 24
CW, CH = 450, 504
CELLS = [
	("crate", 0, 0, 27),
	("gear", 1, 0, 18),
	("low_wall", 2, 0, 30),
]


def chroma_magenta(im: Image.Image) -> Image.Image:
	"""去掉品红背景；保留抗锯齿边缘的 alpha。"""
	im = im.convert("RGBA")
	px = im.load()
	for y in range(im.height):
		for x in range(im.width):
			r, g, b, a = px[x, y]
			if r > 190 and b > 190 and g < 110 and abs(r - b) < 80:
				px[x, y] = (r, g, b, 0)
			elif r > g + 70 and b > g + 70:
				# 品红溢色：压低红/蓝，减少紫边
				px[x, y] = (max(g, r - 70), g, max(g, b - 70), a)
	return im


def extract(name: str, col: int, row: int, target_h: int) -> None:
	im = Image.open(SRC).convert("RGBA")
	sx, sy = im.width / SW, im.height / SH
	x = int((M + col * (CW + G) + 10) * sx)
	y = int((M + row * (CH + G) + 10) * sy)
	w = int((CW - 20) * sx)
	h = int((CH - 20) * sy)
	cell = chroma_magenta(im.crop((x, y, x + w, y + h)))
	b = cell.getbbox()
	if not b:
		print("SKIP", name)
		return
	cell = cell.crop(b)
	scale = target_h / cell.height
	nw = max(1, round(cell.width * scale))
	cell = cell.resize((nw, target_h), Image.Resampling.BOX)
	# 保留 alpha，RGB 量化到 64 色
	a = cell.getchannel("A")
	rgb = cell.convert("RGB").quantize(colors=64, method=Image.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
	cell = rgb.convert("RGBA")
	cell.putalpha(a)
	dst = os.path.join(OUT, f"{name}.png")
	cell.save(dst)
	print(dst, cell.size)


def tree_from_existing() -> None:
	src = os.path.join(ROOT, "assets", "sprites", "props", "tree.png")
	if not os.path.exists(src):
		return
	im = Image.open(src).convert("RGBA")
	b = im.getbbox()
	im = im.crop(b)
	scale = 129 / im.height
	nw = max(1, round(im.width * scale))
	im = im.resize((nw, 129), Image.Resampling.BOX)
	a = im.getchannel("A")
	rgb = im.convert("RGB").quantize(colors=64, method=Image.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
	im = rgb.convert("RGBA")
	im.putalpha(a)
	dst = os.path.join(OUT, "tree.png")
	im.save(dst)
	print(dst, im.size)


def main() -> None:
	for name, col, row, target in CELLS:
		extract(name, col, row, target)
	tree_from_existing()


if __name__ == "__main__":
	main()
