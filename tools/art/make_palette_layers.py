# -*- coding: utf-8 -*-
"""把 深层.txt（89 色）拆成 64 色母板 + 浅/中/深三层子集。

输出：
  assets/palette.gpl
  assets/palette_layers.json
  docs/palette_source_89_swatch.png
  docs/palette_layers.png
"""

from __future__ import annotations

import colorsys
import json
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "assets", "palette_source_89.txt")
OUT = os.path.join(ROOT, "docs")

SHALLOW = [
	"#e3f5f1", "#f2cbc7", "#eff29b", "#eee98a", "#e3d5af", "#e0c579",
	"#c7f28f", "#b7d974", "#95d46c", "#70b557", "#5bb362",
	"#97f7d7", "#86e0ce", "#60d1c2", "#49b3b1", "#3fa0a4",
	"#ccae91", "#e2b570", "#c9884b", "#b3633e", "#cf724a", "#b34947",
	"#c4c5ba", "#aea6a2", "#39755c", "#ae7d6b",
]
MID = [
	"#39755c", "#458a61", "#4ca180", "#5da75d", "#367a6e", "#285454",
	"#81afb5", "#87a3ad", "#7492a1", "#587387", "#4c647d", "#446374",
	"#b48e7e", "#8d8381", "#887284", "#645b75", "#744c8c", "#9967a3",
	"#cfa055", "#c9884b", "#b3633e", "#ba75a6", "#d490b2", "#493961",
]
DEEP = [
	"#070c1d", "#191b3f", "#291546", "#3d1430", "#452060", "#632240",
	"#512f47", "#913a52", "#192d50", "#182e41", "#1f394d", "#32495f",
	"#374152", "#38374e", "#493961", "#645b75", "#66556d",
	"#9f3c91", "#ba75a6", "#d490b2", "#bc5960",
	"#cfa055", "#e2b570", "#3fa0a4", "#86e0ce",
]


def hex_to_rgb(c: str):
	c = c.lstrip("#")
	return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))


def hsv(c: str):
	r, g, b = hex_to_rgb(c)
	return colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)


def font(size: int, bold: bool = False):
	p = r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc"
	return ImageFont.truetype(p, size)


def source_colors():
	cols = []
	for line in open(SRC, encoding="utf-8"):
		s = line.strip()
		if len(s) >= 8:
			v = int(s, 16)
			cols.append("#%02x%02x%02x" % ((v >> 16) & 255, (v >> 8) & 255, v & 255))
	return cols


def swatch_source(cols):
	cols = sorted(cols, key=lambda c: (hsv(c)[0], hsv(c)[2]))
	n = len(cols)
	cols_n = 10
	cell_w, cell_h = 176, 92
	rows = (n + cols_n - 1) // cols_n
	im = Image.new("RGB", (cols_n * cell_w, rows * cell_h + 50), (18, 20, 24))
	d = ImageDraw.Draw(im)
	d.text((16, 12), "源色板 89 色（按色相/明度排序）", font=font(22, True), fill=(236, 240, 245))
	for i, c in enumerate(cols):
		x = (i % cols_n) * cell_w
		y = 50 + (i // cols_n) * cell_h
		d.rectangle((x + 3, y + 3, x + cell_w - 3, y + cell_h - 4), fill=hex_to_rgb(c))
		d.text((x + 8, y + cell_h - 28), c, font=font(13), fill=(236, 240, 245))
	im.save(os.path.join(OUT, "palette_source_89_swatch.png"))
	print("source swatch", im.size)


def swatch_layers():
	rows = [("浅层 SHALLOW", SHALLOW), ("中层 MID", MID), ("深层 DEEP", DEEP)]
	cell = 60
	label_w = 170
	width = label_w + 26 * (cell + 6)
	height = len(rows) * (cell + 30) + 60
	im = Image.new("RGB", (width, height), (18, 20, 24))
	d = ImageDraw.Draw(im)
	d.text((16, 14), "分层色板（64 色母板拆成三层子集）", font=font(22, True), fill=(236, 240, 245))
	for r, (name, cols) in enumerate(rows):
		y = 60 + r * (cell + 30)
		d.text((16, y + 12), name, font=font(16, True), fill=(236, 240, 245))
		for i, c in enumerate(cols):
			x = label_w + i * (cell + 6)
			d.rectangle((x, y, x + cell - 1, y + cell - 1), fill=hex_to_rgb(c))
			d.text((x + 2, y + cell + 3), c, font=font(9), fill=(200, 208, 216))
	im.save(os.path.join(OUT, "palette_layers.png"))
	print("layers", im.size)


def write_gpl(master):
	path = os.path.join(ROOT, "assets", "palette.gpl")
	with open(path, "w", encoding="utf-8") as f:
		f.write("GIMP Palette\n")
		f.write("Name: Autochess Master 64 (from 深层.txt)\n")
		f.write("Columns: 8\n")
		f.write("#\n")
		f.write("# SHALLOW\n")
		for c in SHALLOW:
			r, g, b = hex_to_rgb(c)
			f.write(f"{r:3d} {g:3d} {b:3d}\tshallow {c}\n")
		f.write("# MID\n")
		for c in MID:
			r, g, b = hex_to_rgb(c)
			f.write(f"{r:3d} {g:3d} {b:3d}\tmid {c}\n")
		f.write("# DEEP\n")
		for c in DEEP:
			r, g, b = hex_to_rgb(c)
			f.write(f"{r:3d} {g:3d} {b:3d}\tdeep {c}\n")
	print(path)


def write_json():
	data = {
		"source": "assets/palette_source_89.txt",
		"master_count": len(set(SHALLOW + MID + DEEP)),
		"layers": {
			"shallow": {
				"ratio": "green/yellow 50% · warm stone 15% · teal 10% · light 10% · red 10% · outline 5%",
				"colors": SHALLOW,
			},
			"mid": {
				"ratio": "moss/teal 45% · stone/amber 20% · dark blue/purple 15% · gold 10% · magenta 5%",
				"colors": MID,
			},
			"deep": {
				"ratio": "deep purple/blue 50% · bronze/gold 20% · teal magic 10% · stone 10% · magenta 5%",
				"colors": DEEP,
			},
		},
		"rules": [
			"每层只取自己的子集；层与层之间靠明度/紫蓝比例区分，不整体换色。",
			"品红/紫红只做危险/稀有/Boss 强调，不超过 5–10%。",
			"全局中性色可跨层复用，但不要把深层紫蓝整块带到浅层。",
		],
	}
	path = os.path.join(ROOT, "assets", "palette_layers.json")
	with open(path, "w", encoding="utf-8") as f:
		json.dump(data, f, ensure_ascii=False, indent=2)
	print(path)


def main():
	src = source_colors()
	assert all(c in src for c in SHALLOW + MID + DEEP)
	master = []
	for c in SHALLOW + MID + DEEP:
		if c not in master:
			master.append(c)
	print("source", len(src), "master", len(master))
	swatch_source(src)
	swatch_layers()
	write_gpl(master)
	write_json()


if __name__ == "__main__":
	main()
