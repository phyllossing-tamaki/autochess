# -*- coding: utf-8 -*-
"""A2-02 pure：只给 Rika 看的纯灰阶区域框（1920×1080）。

规则（后续灰盒统一）：
- 只用灰阶，不用绿/蓝/桃/棕等材质色；
- 只画区域块、路径、墙体、水面、树冠的平面轮廓；
- 不画草/泥/石纹理，不画碎石/苔藓/高光/投影/侧面；
- 棋盘是一个平面区域，不加网格线、不加描边厚度、不加平台感。
"""

from __future__ import annotations

import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "battle_map_1920_a2_02_pure_graybox.png")

W, H = 1920, 1080
BOARD = (328, 242, 1024, 512)

BG = (24, 24, 28)
GROUND = (74, 74, 80)
GROUND_D = (62, 62, 68)
BOARD_C = (94, 94, 100)
LINE = (132, 132, 140)
PATH = (112, 112, 118)
WALL = (124, 124, 132)
WALL_D = (96, 96, 104)
WATER = (46, 46, 52)
TREE = (54, 54, 60)


def rect(d: ImageDraw.ImageDraw, box: tuple[int, int, int, int], fill, outline=None, width: int = 1) -> None:
	x, y, w, h = box
	d.rectangle((x, y, x + w - 1, y + h - 1), fill=fill, outline=outline, width=width)


def main() -> None:
	im = Image.new("RGB", (W, H), BG)
	d = ImageDraw.Draw(im)

	# 可走地面：整块纯灰区域
	rect(d, (24, 24, 1872, 1032), GROUND)
	# 外围略暗一圈，交代“边界外”
	rect(d, (24, 24, 1872, 36), GROUND_D)
	rect(d, (24, H - 60, 1872, 36), GROUND_D)

	# 棋盘/清理区：平面矩形，只比地面亮一阶；不加网格/描边厚度
	rect(d, BOARD, BOARD_C, LINE, 2)

	# 棋盘外路径：顶部入口 + 左右/底部碎片，纯灰平面
	d.line((960, 214, 960, BOARD[1] + 2), fill=PATH, width=36)
	d.line((960, 214, 700, 206), fill=PATH, width=28)
	d.line((960, 214, 1220, 206), fill=PATH, width=28)
	d.line((300, 330, 286, 520), fill=PATH, width=26)
	d.line((1620, 330, 1634, 520), fill=PATH, width=26)
	d.line((380, 790, 320, 900), fill=PATH, width=26)
	d.line((1300, 790, 1360, 900), fill=PATH, width=26)

	# 顶部破拱：两个柱 + 断楣，纯灰块
	rect(d, (886, 96, 30, 120), WALL)
	rect(d, (1004, 96, 30, 120), WALL)
	rect(d, (916, 86, 74, 22), WALL)
	rect(d, (930, 126, 52, 16), WALL_D)
	# 顶部两侧断续矮墙
	for x, w in ((360, 120), (520, 90), (1310, 100), (1450, 110)):
		rect(d, (x, 154, w, 24), WALL)
	# 两侧短墙/柱基
	rect(d, (298, 250, 24, 92), WALL)
	rect(d, (1576, 250, 24, 92), WALL)
	# 底部倒墙碎片
	rect(d, (300, 800, 100, 24), WALL)
	rect(d, (1520, 800, 100, 24), WALL)
	rect(d, (270, 850, 24, 68), WALL)
	rect(d, (1630, 850, 24, 68), WALL)

	# 水池：纯灰平面椭圆
	d.ellipse((80, 820, 300, 996), fill=WATER, outline=LINE, width=2)
	# 树冠：纯灰圆斑，不做树干/纹理
	for cx, cy, r in ((160, 160, 92), (1760, 160, 92), (1740, 900, 104), (1180, 920, 74)):
		d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=TREE, outline=(78, 78, 84), width=2)

	im.save(OUT)
	print(OUT, im.size)


if __name__ == "__main__":
	main()
