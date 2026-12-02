# -*- coding: utf-8 -*-
"""从品红道具总表提取 1px props。

依赖：tools/pixart/pixelize_pro.py、assets/palette_prop_*.gpl
输出：assets/sprites/props/1px/
"""

from __future__ import annotations

import os
import subprocess
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SHEET = os.path.join(ROOT, "docs", "_local", "props_sheet_0.png")
TMP = os.path.join(ROOT, "docs", "_local")
OUT = os.path.join(ROOT, "assets", "sprites", "props", "1px")
os.makedirs(OUT, exist_ok=True)

# 结构图 1920×1080 的 4×2 网格
SW, SH = 1920, 1080
M, G = 24, 24
CW, CH = 450, 504
CELLS = [
	("crate", 0, 0, 56, "palette_prop_wood.gpl"),
	("gear", 1, 0, 32, "palette_prop_metal.gpl"),
	("low_wall", 2, 0, 64, "palette_prop_stone.gpl"),
]


def crop_cell(name: str, col: int) -> str:
	im = Image.open(SHEET).convert("RGB")
	sx, sy = im.width / SW, im.height / SH
	x = int((M + col * (CW + G) + 10) * sx)
	y = int((M + 10) * sy)
	w = int((CW - 20) * sx)
	h = int((CH - 20) * sy)
	p = os.path.join(TMP, f"prop_{name}_cell.png")
	im.crop((x, y, x + w, y + h)).save(p)
	return p


def run_prop(src: str, dst: str, target_h: int, palette: str) -> None:
	subprocess.check_call([
		sys.executable,
		os.path.join(ROOT, "tools", "pixart", "pixelize_pro.py"),
		"prop", src, dst,
		"--target-h", str(target_h),
		"--palette", os.path.join(ROOT, "assets", palette),
		"--sample", "median",
	])


def main() -> None:
	for name, col, _row, target, palette in CELLS:
		cell = crop_cell(name, col)
		run_prop(cell, os.path.join(OUT, f"{name}.png"), target, palette)

	tree_src = os.path.join(ROOT, "assets", "sprites", "props", "tree.png")
	if os.path.exists(tree_src):
		run_prop(tree_src, os.path.join(OUT, "tree.png"), 258, "palette_prop_tree.gpl")


if __name__ == "__main__":
	main()
