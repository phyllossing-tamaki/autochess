# -*- coding: utf-8 -*-
"""A2-02 苔藓遗迹入口：中性、软边、低墙、棋盘外地标的 1920×1080 灰盒。

与 A2-01 的区别：
- 不画高饱和桃色矩形，中央清理区用不规则泥/草过渡；
- 不画贴棋盘的高墙/侧面，只保留断续矮墙、破拱、倒石；
- 棋盘外增加路网碎片、水池、树丛、遗迹地标；
- 纯平面，不画墙侧/投影，方便 Rika 走 top-down orthographic。
"""

from __future__ import annotations

import argparse
import math
import os
import random

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "battle_map_1920_a2_02_color_graybox.png")

W, H = 1920, 1080
BOARD = (328, 242, 1024, 512)

# 中性、低饱和的 A2 色组：草 / 泥 / 石 / 水 / 苔 / 黄铜 / 青蓝
GRASS = (95, 122, 86)
GRASS_D = (78, 103, 76)
GRASS_L = (114, 140, 94)
GRASS_Y = (137, 151, 99)
MOSS = (91, 121, 88)
MOSS_D = (73, 99, 78)
DIRT = (143, 125, 104)
DIRT_D = (124, 108, 91)
DIRT_L = (164, 145, 121)
STONE = (111, 118, 120)
STONE_L = (133, 139, 138)
STONE_D = (84, 91, 95)
WATER = (70, 102, 104)
WATER_L = (94, 127, 124)
GOLD = (176, 138, 84)
GOLD_L = (201, 165, 105)
TEAL = (79, 147, 140)
TEAL_L = (117, 184, 173)
INK = (52, 66, 64)
TRUNK = (104, 86, 72)
TRUNK_D = (82, 70, 62)

rng = random.Random(20261203)


def blob(d: ImageDraw.ImageDraw, cx: float, cy: float, rx: float, ry: float, color, n: int = 12, jitter: float = 0.12) -> None:
	pts = []
	for i in range(n):
		a = math.tau * i / n
		k = 1.0 + (rng.random() * 2 - 1) * jitter
		pts.append((cx + math.cos(a) * rx * k, cy + math.sin(a) * ry * k))
	d.polygon(pts, fill=color)


def base() -> Image.Image:
	im = Image.new("RGB", (W, H), GRASS)
	d = ImageDraw.Draw(im)
	# 低对比草地明暗
	for _ in range(210):
		blob(d, rng.randint(0, W), rng.randint(0, H), rng.randint(16, 72), rng.randint(12, 48),
			 rng.choice([GRASS_D, GRASS_L, MOSS, MOSS_D]), 12, 0.16)
	# 草簇
	for _ in range(1500):
		x, y = rng.randint(0, W - 1), rng.randint(0, H - 1)
		c = rng.choice([GRASS_D, GRASS, GRASS_L, GRASS_Y])
		d.line((x, y, x + rng.choice([-2, 2]), y - rng.randint(3, 7)), fill=c, width=1)
	return im


def central_clearing(im: Image.Image) -> None:
	"""不规则中央空地：大块低对比泥/草，边界用草斑打碎，不画硬矩形。"""
	d = ImageDraw.Draw(im)
	x, y, w, h = BOARD
	# 先铺一层大块泥地，范围略大于棋盘；用大 blob 合并成连续面，减少碎斑
	for yy in range(y - 24, y + h + 24, 52):
		for xx in range(x - 24, x + w + 24, 52):
			if rng.random() < 0.10:
				continue
			blob(d, xx + rng.randint(-16, 16), yy + rng.randint(-16, 16),
				 rng.randint(56, 96), rng.randint(38, 68),
				 rng.choice([DIRT, DIRT, DIRT, DIRT_D]), 12, 0.14)
	# 草从边缘咬回来，打碎矩形边界
	for _ in range(70):
		side = rng.choice(["top", "bottom", "left", "right"])
		if side == "top":
			cx, cy = rng.randint(x - 40, x + w + 40), y - rng.randint(-18, 42)
		elif side == "bottom":
			cx, cy = rng.randint(x - 40, x + w + 40), y + h + rng.randint(-18, 42)
		elif side == "left":
			cx, cy = x - rng.randint(-18, 42), rng.randint(y - 20, y + h + 20)
		else:
			cx, cy = x + w + rng.randint(-18, 42), rng.randint(y - 20, y + h + 20)
		blob(d, cx, cy, rng.randint(22, 56), rng.randint(14, 36), rng.choice([GRASS, GRASS_D, MOSS]), 10, 0.2)
	# 中心只留少量低对比草/泥斑 + 小石头，不放大道具
	for _ in range(22):
		blob(d, rng.randint(x + 60, x + w - 60), rng.randint(y + 50, y + h - 50),
			 rng.randint(40, 90), rng.randint(20, 46), rng.choice([DIRT_D, GRASS_D, MOSS]), 10, 0.18)
	for _ in range(120):
		sx = rng.randint(x + 20, x + w - 20)
		sy = rng.randint(y + 20, y + h - 20)
		d.rectangle((sx, sy, sx + rng.randint(1, 4), sy + rng.randint(1, 3)),
					fill=rng.choice([STONE, STONE_D, DIRT_D]))
	# 裂缝
	for _ in range(14):
		sx = rng.randint(x + 30, x + w - 80)
		sy = rng.randint(y + 30, y + h - 40)
		d.line((sx, sy, sx + rng.randint(16, 54), sy + rng.choice([-4, 2, 6])), fill=DIRT_D, width=1)


def path_fragment(im: Image.Image, points: list[tuple[int, int]], width: int = 44,
				  colors: tuple = (DIRT_L, DIRT, STONE_L), stones: bool = True) -> None:
	"""路网碎片；不画连续环，避免被读成边框。"""
	d = ImageDraw.Draw(im)
	for i in range(len(points) - 1):
		x0, y0 = points[i]
		x1, y1 = points[i + 1]
		steps = max(2, int(max(abs(x1 - x0), abs(y1 - y0)) / 12))
		for s in range(steps):
			t = s / steps
			x = x0 + (x1 - x0) * t
			y = y0 + (y1 - y0) * t
			if rng.random() < 0.1:
				continue
			blob(d, x + rng.randint(-8, 8), y + rng.randint(-8, 8),
				 rng.randint(width // 2 - 8, width // 2 + 8), rng.randint(width // 3, width // 2),
				 rng.choice(colors), 10, 0.2)
	if not stones:
		return
	# 石子
	for _ in range(50):
		i = rng.randrange(len(points) - 1)
		t = rng.random()
		x = points[i][0] + (points[i + 1][0] - points[i][0]) * t + rng.randint(-34, 34)
		y = points[i][1] + (points[i + 1][1] - points[i][1]) * t + rng.randint(-28, 28)
		d.rectangle((x, y, x + rng.randint(2, 5), y + rng.randint(2, 4)), fill=rng.choice([STONE, STONE_D]))


def inner_path(im: Image.Image) -> None:
	"""棋盘内低对比旧路：从顶部破拱进入，中心分叉到下方两角，只做地面细节。

	这不是格子/边线，也不放道具；用接近泥地的色阶，避免抢棋盘可读性。
	"""
	path_fragment(im, [(960, 244), (960, 340), (930, 420)], 32, (DIRT, DIRT_D, DIRT), False)
	path_fragment(im, [(930, 420), (820, 520), (760, 650), (740, 740)], 26, (DIRT, DIRT_D, DIRT_D), False)
	path_fragment(im, [(930, 420), (1060, 520), (1130, 650), (1160, 740)], 26, (DIRT, DIRT_D, DIRT_D), False)
	# 路边少量苔藓/草，压掉路的直边
	d = ImageDraw.Draw(im)
	for _ in range(28):
		px = rng.randint(720, 1200)
		py = rng.randint(300, 740)
		if abs(px - 960) > 260 and abs(py - 420) > 220:
			continue
		blob(d, px, py, rng.randint(6, 16), rng.randint(4, 10), rng.choice([GRASS_D, MOSS]), 8, 0.2)


def ruin_block(im: Image.Image, box: tuple[int, int, int, int], broken: bool = True, moss: bool = True) -> None:
	"""俯视遗迹 footprint：只有平面，不画侧面/长投影。"""
	x, y, w, h = box
	d = ImageDraw.Draw(im)
	d.rectangle((x, y, x + w - 1, y + h - 1), fill=STONE)
	d.rectangle((x, y, x + w - 1, min(y + 5, y + h - 1)), fill=STONE_L)
	d.rectangle((x, max(y, y + h - 5), x + w - 1, y + h - 1), fill=STONE_D)
	if broken:
		for _ in range(max(2, w * h // 2600)):
			gx = rng.randint(x + 8, max(x + 9, x + w - 24))
			gy = rng.choice([y, y + h - 10])
			d.rectangle((gx, gy, gx + rng.randint(8, 22), gy + rng.randint(5, 10)),
						fill=rng.choice([GRASS, GRASS_D, DIRT_D]))
	for _ in range(max(2, w * h // 4000)):
		cx = rng.randint(x + 6, max(x + 7, x + w - 16))
		cy = rng.randint(y + 6, max(y + 7, y + h - 12))
		d.line((cx, cy, cx + rng.randint(8, 28), cy + rng.choice([-3, 2, 5])), fill=STONE_D, width=1)
	if moss:
		for _ in range(max(2, w * h // 2600)):
			mx = rng.randint(x, max(x, x + w - 8))
			my = rng.randint(y, max(y, y + h - 8))
			blob(d, mx, my, rng.randint(4, 11), rng.randint(3, 7), rng.choice([MOSS, MOSS_D]), 8, 0.15)


def low_wall(im: Image.Image, x: int, y: int, length: int, horizontal: bool = True, gap: int = 34) -> None:
	"""断续矮墙：多个短段 + 缺口，避免整面高墙。"""
	pos = 0
	while pos < length:
		seg = rng.randint(34, 74)
		seg = min(seg, length - pos)
		if horizontal:
			ruin_block(im, (x + pos, y, seg, rng.randint(18, 26)))
		else:
			ruin_block(im, (x, y + pos, rng.randint(18, 26), seg))
		pos += seg + rng.randint(gap // 2, gap)


def tree_cluster(im: Image.Image, cx: int, cy: int, r: int) -> None:
	d = ImageDraw.Draw(im)
	# 树干
	d.rectangle((cx - 5, cy + r // 5, cx + 5, cy + r // 2 + 12), fill=TRUNK)
	d.rectangle((cx - 3, cy + r // 5, cx + 1, cy + r // 2 + 10), fill=TRUNK_D)
	# 树冠：低饱和大块，不画长投影
	for _ in range(12):
		blob(d, cx + rng.randint(-r // 2, r // 2), cy + rng.randint(-r // 3, r // 3),
			 rng.randint(r // 6, int(r * 0.4)), rng.randint(r // 7, int(r * 0.3)),
			 rng.choice([GRASS_D, MOSS_D, GRASS, MOSS]), 10, 0.18)


def pond(im: Image.Image, cx: int, cy: int, rx: int, ry: int) -> None:
	d = ImageDraw.Draw(im)
	# 泥岸
	blob(d, cx, cy, rx + 18, ry + 14, DIRT_D, 14, 0.2)
	blob(d, cx, cy, rx + 8, ry + 6, DIRT, 14, 0.16)
	# 水面
	blob(d, cx, cy, rx, ry, WATER, 14, 0.12)
	blob(d, cx - rx // 4, cy - ry // 4, rx // 2, ry // 3, WATER_L, 12, 0.18)
	# 芦苇/水草
	for _ in range(18):
		x = cx + rng.randint(-rx, rx)
		y = cy + rng.randint(-ry, ry)
		if (x - cx) ** 2 / (rx * rx) + (y - cy) ** 2 / (ry * ry) > 0.8:
			continue
		d.line((x, y, x + rng.choice([-2, 2]), y - rng.randint(4, 10)), fill=rng.choice([GRASS_D, MOSS_D]), width=1)


def brass_detail(im: Image.Image, x: int, y: int) -> None:
	d = ImageDraw.Draw(im)
	d.rectangle((x, y, x + 5, y + 5), fill=GOLD)
	d.rectangle((x + 1, y + 1, x + 4, y + 2), fill=GOLD_L)
	d.rectangle((x + 1, y + 4, x + 4, y + 5), fill=STONE_D)


def main() -> None:
	ap = argparse.ArgumentParser()
	ap.add_argument("--inner-path", action="store_true", help="在棋盘内加一条低对比旧路")
	ap.add_argument("--out", default=OUT)
	args = ap.parse_args()

	im = base()

	# 中央空地：先铺软边泥/草，再画棋盘外的路网碎片，避免路径被盖住
	central_clearing(im)
	if args.inner_path:
		inner_path(im)

	# 棋盘外的路网碎片：从顶部破拱进入，向左右分叉；底部两角各有一段入口
	path_fragment(im, [(960, 210), (960, 246)], 54)
	path_fragment(im, [(960, 214), (760, 206), (620, 220)], 38)
	path_fragment(im, [(960, 214), (1160, 206), (1300, 220)], 38)
	path_fragment(im, [(320, 300), (286, 390), (292, 520)], 34)
	path_fragment(im, [(1600, 320), (1634, 430), (1628, 560)], 34)
	path_fragment(im, [(380, 790), (330, 840), (300, 900)], 34)
	path_fragment(im, [(1300, 790), (1360, 840), (1400, 900)], 34)

	# 顶部破拱：两柱 + 断楣 + 倒石，低矮、断续
	low_wall(im, 360, 156, 250, True, 40)
	low_wall(im, 1310, 156, 250, True, 40)
	ruin_block(im, (886, 100, 30, 118))
	ruin_block(im, (1004, 100, 30, 118))
	ruin_block(im, (916, 92, 74, 22))
	ruin_block(im, (930, 130, 52, 16))
	ruin_block(im, (864, 208, 42, 16))
	ruin_block(im, (1014, 210, 34, 14))
	# 顶部两侧的遗迹基座
	ruin_block(im, (300, 250, 46, 90))
	ruin_block(im, (1574, 250, 46, 90))
	# 底部角落的倒墙/柱基
	ruin_block(im, (300, 800, 100, 28))
	ruin_block(im, (1520, 800, 110, 28))
	ruin_block(im, (270, 850, 30, 70))
	ruin_block(im, (1630, 850, 30, 70))

	# 水池 / 树丛：放在远角，做画面地标，不进棋盘
	pond(im, 190, 900, 110, 74)
	tree_cluster(im, 160, 160, 96)
	tree_cluster(im, 1760, 160, 96)
	tree_cluster(im, 1740, 900, 110)
	tree_cluster(im, 1180, 910, 78)

	# 顶部破拱的黄铜/青蓝小点缀
	brass_detail(im, 916, 124)
	brass_detail(im, 1000, 124)
	for x, y in ((940, 190), (976, 196), (958, 205)):
		d = ImageDraw.Draw(im)
		d.rectangle((x, y, x + 3, y + 3), fill=TEAL)
		d.rectangle((x + 1, y + 1, x + 2, y + 2), fill=TEAL_L)

	# 最后再补一点草/苔藓，压掉过直的边
	d = ImageDraw.Draw(im)
	for _ in range(80):
		blob(d, rng.randint(0, W), rng.randint(0, H), rng.randint(10, 28), rng.randint(6, 16),
			 rng.choice([GRASS, GRASS_D, MOSS]), 8, 0.2)

	im.save(args.out)
	print(args.out, im.size)


if __name__ == "__main__":
	main()
