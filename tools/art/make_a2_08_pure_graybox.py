# -*- coding: utf-8 -*-
"""A2-08 pure：墙/遗迹贴着棋盘外缘，右侧留空给 RIGHT UI。

目标：让背景墙不再形成比棋盘更大的“院子”。
纯灰阶，无材质色/纹理。
"""

from __future__ import annotations

import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "battle_map_1920_a2_08_pure_graybox.png")

W, H = 1920, 1080
BOARD = (328, 242, 1024, 512)

BG = (24, 24, 28)
GROUND = (74, 74, 80)
BOARD_C = (94, 94, 100)
LINE = (132, 132, 140)
WALL = (124, 124, 132)
WALL_D = (96, 96, 104)
WATER = (46, 46, 52)
TREE = (54, 54, 60)


def rect(d, box, fill, outline=None, width=1):
	x, y, w, h = box
	d.rectangle((x, y, x + w - 1, y + h - 1), fill=fill, outline=outline, width=width)


def main() -> None:
	im = Image.new("RGB", (W, H), BG)
	d = ImageDraw.Draw(im)

	# 地面 / 棋盘
	rect(d, (24, 24, 1872, 1032), GROUND)
	rect(d, BOARD, BOARD_C, LINE, 2)

	# 顶部矮墙：贴着棋盘上缘（y=242）外侧，留出中间破拱
	for x, w in ((360, 210), (590, 170), (1120, 180), (1330, 190)):
		rect(d, (x, 202, w, 26), WALL)
	# 顶部破拱：柱 + 断楣
	rect(d, (896, 170, 26, 62), WALL)
	rect(d, (1000, 170, 26, 62), WALL)
	rect(d, (922, 166, 78, 20), WALL)
	rect(d, (936, 200, 50, 12), WALL_D)

	# 左墙：贴着棋盘左缘（x=328）外侧
	for y, h in ((300, 90), (420, 100), (550, 130)):
		rect(d, (292, y, 26, h), WALL)

	# 底部矮墙：贴着棋盘下缘（y=754）外侧
	for x, w in ((400, 220), (660, 160), (860, 150), (1050, 180)):
		rect(d, (x, 786, w, 24), WALL)

	# 右侧不画墙：RIGHT UI 从 1392 开始，保持开口

	# 远角树冠 / 水池（只在屏幕角落，不进入棋盘）
	for cx, cy, r in ((150, 140, 80), (1780, 140, 80), (150, 980, 86), (1780, 980, 86)):
		d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=TREE, outline=(78, 78, 84), width=2)
	d.ellipse((70, 850, 260, 1010), fill=WATER, outline=LINE, width=2)

	im.save(OUT)
	print(OUT, im.size)


if __name__ == "__main__":
	main()
