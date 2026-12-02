# -*- coding: utf-8 -*-
"""1920×1080 / 8×4×128 战斗地图灰盒（C 方案）。

输出（docs/）：
  battle_map_1920_graybox.png             主灰盒：软地形平地 + 低对比 UI 分区
  battle_map_1920_stone_graybox.png       石地平地变体：无石板缝、无网格
  battle_map_1920_boardonly_graybox.png   纯背景灰盒：只保留棋盘平地，无 UI
  battle_map_1920_layout.png              给人看的布局标注图（带 8×4 网格/文字）

规则：
  - 唯一布局：1920×1080 / 8×4×128 / 商店 separate。
  - 棋盘区是平地：无凸起、无侧面、无投影、无石板缝、无网格线。
  - 棋盘外允许植被/遗迹，但灰盒不画大植物，留给独立 sprite。
  - UI 区低对比（冷灰蓝 + 淡斜线），不烘死黑色。
  - 灰盒无文字、无图标、无角色（layout 除外）。
"""

from __future__ import annotations

import math
import os
import random

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs")

W, H = 1920, 1080
M = 24
TOP = (24, 24, 1872, 96)
LEFT = (24, 144, 240, 912)
BOARD = (328, 242, 1024, 512)
BENCH = (328, 876, 1024, 180)
RIGHT = (1392, 144, 480, 912)

CELL = 128
COLS, ROWS = 8, 4

# 中性灰盒色
BASE = (166, 170, 160)
BASE_D = (160, 164, 154)
BASE_L = (172, 176, 166)
NOISE_D = (148, 152, 143)
NOISE_L = (184, 188, 178)

UI_TINT = (58, 70, 88)
UI_HATCH = (34, 44, 58)
UI_LINE = (92, 104, 120)
UI_ALPHA = 78
HATCH_ALPHA = 30

# 软地形平地（棋盘内）
GRASS = (124, 146, 104)
GRASS_L = (136, 158, 114)
GRASS_D = (104, 124, 86)
MUD = (132, 108, 78)
MUD_D = (110, 88, 64)
STONE_SMALL = (168, 162, 148)

# 石地平地（棋盘内，无接缝）
STONE = (178, 174, 162)
STONE_L = (190, 186, 174)
STONE_D = (154, 150, 138)
CRACK = (136, 132, 122)
MOSS = (96, 134, 92)
MOSS_D = (80, 112, 78)
DIRT = (138, 116, 84)
DIRT_L = (152, 130, 96)
DIRT_D = (116, 96, 70)
DIRT_STONE = (160, 150, 132)

COL = {
	"top": (59, 110, 165),
	"left": (122, 90, 166),
	"board": (201, 162, 39),
	"right": (62, 142, 90),
	"bench": (201, 123, 46),
}

TEXT = (238, 240, 245)
MUTED = (206, 212, 206)
DARK = (20, 20, 24)

rng = random.Random(20261202)


def F(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
	path = r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc"
	try:
		return ImageFont.truetype(path, size)
	except OSError:
		return ImageFont.load_default()


def base_image(checker: bool = True) -> Image.Image:
	im = Image.new("RGB", (W, H), BASE)
	d = ImageDraw.Draw(im)
	if checker:
		for y in range(0, H, 64):
			for x in range(0, W, 64):
				if ((x // 64) + (y // 64)) % 2 == 0:
					d.rectangle((x, y, x + 63, y + 63), fill=BASE_D)
	for i in range(W * H // 110):
		x = (i * 7919) % W
		y = (i * 104729) % H
		d.point((x, y), fill=NOISE_D if i % 2 else NOISE_L)
	return im


def hatch_layer(w: int, h: int, alpha: int = HATCH_ALPHA) -> Image.Image:
	ov = Image.new("RGBA", (w, h), (0, 0, 0, 0))
	d = ImageDraw.Draw(ov)
	for i in range(-h, w, 14):
		d.line((i, 0, i + h, h), fill=UI_HATCH + (alpha,), width=1)
	return ov


def tint_zone(im: Image.Image, box, color=UI_TINT, alpha: int = UI_ALPHA, hatch: bool = True) -> None:
	x, y, w, h = box
	crop = im.crop((x, y, x + w, y + h)).convert("RGBA")
	ov = Image.new("RGBA", (w, h), color + (alpha,))
	out = Image.alpha_composite(crop, ov)
	if hatch:
		out = Image.alpha_composite(out, hatch_layer(w, h))
	im.paste(out.convert("RGB"), (x, y))


def draw_ui(im: Image.Image) -> None:
	for box in (TOP, LEFT, RIGHT, BENCH):
		tint_zone(im, box)
		x, y, w, h = box
		ImageDraw.Draw(im).rectangle((x, y, x + w - 1, y + h - 1), outline=UI_LINE, width=2)

	d = ImageDraw.Draw(im)
	# TOP 三段
	tx, ty, tw, th = TOP
	for i in (1, 2):
		x = tx + tw * i // 3
		d.line((x, ty + 12, x, ty + th - 12), fill=UI_LINE, width=2)
	# LEFT 羁绊/装备分界
	lx, ly, lw, lh = LEFT
	d.line((lx + 10, ly + int(lh * 0.58), lx + lw - 10, ly + int(lh * 0.58)), fill=UI_LINE, width=2)
	# BENCH 8 槽
	bx, by, bw, bh = BENCH
	for i in range(8):
		x = bx + 4 + i * (bw // 8)
		d.rectangle((x, by + 18, x + (bw // 8) - 12, by + bh - 12), outline=UI_LINE, width=2)
	# RIGHT 三块信息区（不是商店卡）
	rx, ry, rw, rh = RIGHT
	for i, frac in enumerate((0.30, 0.58, 0.82)):
		y = ry + int(rh * frac)
		d.line((rx + 12, y, rx + rw - 12, y), fill=UI_LINE, width=2)


def blob(d: ImageDraw.ImageDraw, cx: float, cy: float, rx: float, ry: float, color, n: int = 12) -> None:
	"""不规则多边形色斑，避免长方形被读成石板/格子。"""
	pts = []
	for i in range(n):
		a = math.tau * i / n
		k = 0.76 + rng.random() * 0.38
		pts.append((cx + math.cos(a) * rx * k, cy + math.sin(a) * ry * k))
	d.polygon(pts, fill=color)


def feather_edge(d: ImageDraw.ImageDraw, colors) -> None:
	"""在棋盘四边撒一圈半进半出的斑块，打散硬矩形边界。"""
	x0, y0, bw, bh = BOARD
	for edge in range(4):
		for _ in range(14):
			if edge == 0:
				cx, cy = x0 + rng.randint(0, bw), y0 + rng.randint(-10, 12)
			elif edge == 1:
				cx, cy = x0 + rng.randint(0, bw), y0 + bh + rng.randint(-12, 10)
			elif edge == 2:
				cx, cy = x0 + rng.randint(-10, 12), y0 + rng.randint(0, bh)
			else:
				cx, cy = x0 + bw + rng.randint(-12, 10), y0 + rng.randint(0, bh)
			blob(d, cx, cy, rng.randint(14, 34), rng.randint(10, 24), rng.choice(colors))


def soft_floor(im: Image.Image) -> None:
	"""棋盘区：草地/泥地平地，无网格、无接缝、无侧边。"""
	x0, y0, bw, bh = BOARD
	d = ImageDraw.Draw(im)
	d.rectangle((x0, y0, x0 + bw - 1, y0 + bh - 1), fill=GRASS)
	# 有机草/泥斑：多边形，不形成格子
	for _ in range(20):
		blob(
			d,
			x0 + rng.randint(60, bw - 60),
			y0 + rng.randint(50, bh - 50),
			rng.randint(30, 90),
			rng.randint(20, 58),
			rng.choice([GRASS_L, GRASS_D, MUD]),
		)
	feather_edge(d, [GRASS, GRASS_D, GRASS_L])
	# 草簇：短竖线，不形成格子
	for _ in range(220):
		gx = x0 + rng.randint(2, bw - 3)
		gy = y0 + rng.randint(6, bh - 3)
		d.line((gx, gy, gx + rng.choice([-2, 2]), gy - rng.randint(3, 8)), fill=GRASS_D, width=2)
	# 小石块/泥点
	for _ in range(70):
		px = x0 + rng.randint(4, bw - 8)
		py = y0 + rng.randint(4, bh - 6)
		d.rectangle((px, py, px + rng.randint(3, 7), py + rng.randint(2, 5)), fill=rng.choice([MUD_D, STONE_SMALL]))


def stone_floor(im: Image.Image) -> None:
	"""棋盘区：连续石地平地，无石板缝、无网格、无侧边。"""
	x0, y0, bw, bh = BOARD
	d = ImageDraw.Draw(im)
	d.rectangle((x0, y0, x0 + bw - 1, y0 + bh - 1), fill=STONE)
	# 有机岩面色块，低对比，不切格
	for _ in range(26):
		blob(
			d,
			x0 + rng.randint(50, bw - 50),
			y0 + rng.randint(40, bh - 40),
			rng.randint(40, 110),
			rng.randint(24, 64),
			rng.choice([STONE_L, STONE_D, (184, 180, 168)]),
		)
	feather_edge(d, [STONE, STONE_D, MOSS])
	# 裂缝：不规则短折线，不沿格线
	for _ in range(30):
		cx = x0 + rng.randint(20, bw - 30)
		cy = y0 + rng.randint(20, bh - 30)
		for _ in range(rng.randint(4, 9)):
			nx = cx + rng.choice([-6, -3, 3, 6])
			ny = cy + rng.choice([-4, 2, 5])
			d.line((cx, cy, nx, ny), fill=CRACK, width=2)
			cx, cy = nx, ny
	# 苔藓/碎石
	for _ in range(90):
		mx = x0 + rng.randint(4, bw - 8)
		my = y0 + rng.randint(4, bh - 8)
		d.rectangle((mx, my, mx + rng.randint(2, 6), my + rng.randint(2, 5)), fill=rng.choice([MOSS, STONE_D]))


def board_marker(im: Image.Image) -> None:
	"""布局图专用：8×4 网格 + 外框，帮助人确认坐标；不用于 Rika 灰盒。"""
	x, y, w, h = BOARD
	d = ImageDraw.Draw(im)
	d.rectangle((x, y, x + w - 1, y + h - 1), outline=COL["board"], width=3)
	for c in range(COLS + 1):
		d.line((x + c * CELL, y, x + c * CELL, y + h), fill=COL["board"], width=1)
	for r in range(ROWS + 1):
		d.line((x, y + r * CELL, x + w, y + r * CELL), fill=COL["board"], width=1)


def label(im: Image.Image, xy, title: str, sub: str, size: int = 20) -> None:
	d = ImageDraw.Draw(im)
	f1, f2 = F(size, True), F(max(12, size - 6))
	tw = max(d.textlength(title, font=f1), d.textlength(sub, font=f2))
	th = size + 8 + f2.size + 10
	d.rectangle((xy[0] - 8, xy[1] - 6, xy[0] + tw + 8, xy[1] + th), fill=DARK)
	d.text(xy, title, font=f1, fill=TEXT)
	d.text((xy[0], xy[1] + size + 6), sub, font=f2, fill=MUTED)


def make_graybox(stone: bool) -> None:
	im = base_image()
	soft_floor(im) if not stone else stone_floor(im)
	draw_ui(im)
	name = "battle_map_1920_stone_graybox.png" if stone else "battle_map_1920_graybox.png"
	path = os.path.join(OUT, name)
	im.save(path)
	print(path, im.size)


def make_boardonly(stone: bool = False) -> None:
	im = base_image(checker=False)
	soft_floor(im) if not stone else stone_floor(im)
	path = os.path.join(OUT, "battle_map_1920_boardonly_graybox.png")
	im.save(path)
	print(path, im.size)


def make_layout() -> None:
	im = base_image()
	soft_floor(im)
	for box, key in ((TOP, "top"), (LEFT, "left"), (RIGHT, "right"), (BENCH, "bench"), (BOARD, "board")):
		tint_zone(im, box, COL[key], 110, False)
		x, y, w, h = box
		ImageDraw.Draw(im).rectangle((x, y, x + w - 1, y + h - 1), outline=COL[key], width=3)
	draw_ui_light(im)
	board_marker(im)

	label(im, (TOP[0] + 14, TOP[1] + 10), "TOP HUD", "回合 / 计时 / 血量  ·  24,24 1872×96")
	label(im, (LEFT[0] + 12, LEFT[1] + 12), "LEFT", "羁绊 + 装备  ·  24,144 240×912", 18)
	label(im, (RIGHT[0] + 12, RIGHT[1] + 12), "RIGHT", "信息面板 · 可开关  ·  1392,144 480×912", 18)
	label(im, (BOARD[0] + 14, BOARD[1] + 12), "BOARD  8×4×128", "328,242 1024×512 · 平地 · 无网格烘焙", 22)
	label(im, (BENCH[0] + 14, BENCH[1] + 8), "BENCH  8 槽", "328,876 1024×180", 18)

	path = os.path.join(OUT, "battle_map_1920_layout.png")
	im.save(path)
	print(path, im.size)


def seamless_base() -> Image.Image:
	"""连续林地底色：无棋盘格、无灰底，避免被读成石板/平台。"""
	im = Image.new("RGB", (W, H), (120, 136, 96))
	d = ImageDraw.Draw(im)
	for i in range(W * H // 90):
		x = (i * 7919) % W
		y = (i * 104729) % H
		d.point((x, y), fill=(112, 128, 90) if i % 2 else (128, 144, 102))
	return im


def ellipse_points(cx: float, cy: float, rx: float, ry: float, n: int = 48, jitter: float = 0.06):
	pts = []
	for i in range(n):
		a = math.tau * i / n
		k = 1.0 + (rng.random() * 2 - 1) * jitter
		pts.append((cx + math.cos(a) * rx * k, cy + math.sin(a) * ry * k))
	return pts


def seamless_outer(d: ImageDraw.ImageDraw, cx: float, cy: float, rx: float, ry: float, colors) -> None:
	"""在椭圆外撒贴地植被斑；椭圆内保持空地。"""
	for _ in range(320):
		px = rng.randint(0, W)
		py = rng.randint(0, H)
		if ((px - cx) / rx) ** 2 + ((py - cy) / ry) ** 2 < 1.0:
			continue
		blob(d, px, py, rng.randint(14, 52), rng.randint(10, 34), rng.choice(colors))


def make_seamless() -> None:
	"""草空地版：连续林地 + 中央椭圆草地，无棋盘矩形、无 UI 分区。"""
	im = seamless_base()
	d = ImageDraw.Draw(im)
	x0, y0, bw, bh = BOARD
	cx, cy = x0 + bw * 0.5, y0 + bh * 0.5
	# 植被从棋盘外 120px 左右开始，避免灌木贴到棋子
	rx, ry = bw * 0.80, bh * 0.90
	seamless_outer(d, cx, cy, rx, ry, [GRASS, GRASS_D, GRASS_L, MOSS_D])
	# 中央草地：低对比干草斑 + 小石子，避免死平
	for _ in range(14):
		blob(
			d,
			cx + rng.randint(-int(rx * 0.75), int(rx * 0.75)),
			cy + rng.randint(-int(ry * 0.70), int(ry * 0.70)),
			rng.randint(14, 38),
			rng.randint(10, 26),
			rng.choice([GRASS_D, GRASS_L, (132, 148, 104)]),
		)
	for _ in range(70):
		px = x0 + rng.randint(8, bw - 8)
		py = y0 + rng.randint(8, bh - 8)
		if rng.random() < 0.55:
			d.line((px, py, px + rng.choice([-2, 2]), py - rng.randint(3, 7)), fill=GRASS_D, width=2)
		else:
			d.rectangle(
				(px, py, px + rng.randint(2, 4), py + rng.randint(2, 3)),
				fill=rng.choice([STONE_SMALL, MUD_D]),
			)
	path = os.path.join(OUT, "battle_map_1920_seamless_graybox.png")
	im.save(path)
	print(path, im.size)


def make_seamless_dirt() -> None:
	"""泥空地版：连续林地 + 中央椭圆泥土地，无硬边、无平台。"""
	im = seamless_base()
	d = ImageDraw.Draw(im)
	x0, y0, bw, bh = BOARD
	cx, cy = x0 + bw * 0.5, y0 + bh * 0.5
	# 泥土空地略小于草地范围，给植被留缓冲
	rx, ry = bw * 0.62, bh * 0.68
	d.polygon(ellipse_points(cx, cy, rx, ry, 56, 0.08), fill=DIRT)
	# 泥土纹理：低对比色斑、裂缝、碎石；控制在 42px 内，避免被读成石头/坑
	for _ in range(28):
		blob(
			d,
			cx + rng.randint(-int(rx * 0.85), int(rx * 0.85)),
			cy + rng.randint(-int(ry * 0.80), int(ry * 0.80)),
			rng.randint(14, 42),
			rng.randint(10, 26),
			rng.choice([DIRT_L, DIRT_D, (144, 122, 88)]),
		)
	for _ in range(24):
		px = cx + rng.randint(-int(rx * 0.8), int(rx * 0.8))
		py = cy + rng.randint(-int(ry * 0.8), int(ry * 0.8))
		for _ in range(rng.randint(3, 7)):
			nx = px + rng.choice([-5, -2, 2, 5])
			ny = py + rng.choice([-3, 2, 4])
			d.line((px, py, nx, ny), fill=DIRT_D, width=2)
			px, py = nx, ny
	for _ in range(46):
		px = x0 + rng.randint(10, bw - 10)
		py = y0 + rng.randint(10, bh - 10)
		d.rectangle(
			(px, py, px + rng.randint(2, 5), py + rng.randint(2, 4)),
			fill=rng.choice([DIRT_STONE, STONE_SMALL]),
		)
	# 外圈植被，从泥土边界外开始；再用地/草混合斑羽化过渡
	seamless_outer(d, cx, cy, rx * 1.18, ry * 1.18, [GRASS, GRASS_D, GRASS_L, MOSS_D])
	for _ in range(58):
		a = math.tau * rng.random()
		k = 0.96 + rng.random() * 0.22
		px = cx + math.cos(a) * rx * k
		py = cy + math.sin(a) * ry * k
		blob(d, px, py, rng.randint(12, 32), rng.randint(8, 22), rng.choice([DIRT, GRASS_D, GRASS]))
	path = os.path.join(OUT, "battle_map_1920_seamless_dirt_graybox.png")
	im.save(path)
	print(path, im.size)


def draw_ui_light(im: Image.Image) -> None:
	d = ImageDraw.Draw(im)
	bx, by, bw, bh = BENCH
	for i in range(8):
		x = bx + 4 + i * (bw // 8)
		d.rectangle((x, by + 18, x + (bw // 8) - 12, by + bh - 12), outline=UI_LINE, width=2)
	tx, ty, tw, th = TOP
	for i in (1, 2):
		x = tx + tw * i // 3
		d.line((x, ty + 12, x, ty + th - 12), fill=UI_LINE, width=2)
	lx, ly, lw, lh = LEFT
	d.line((lx + 10, ly + int(lh * 0.58), lx + lw - 10, ly + int(lh * 0.58)), fill=UI_LINE, width=2)


def main() -> None:
	make_graybox(stone=False)
	make_graybox(stone=True)
	make_boardonly(stone=False)
	make_seamless()
	make_seamless_dirt()
	make_layout()


if __name__ == "__main__":
	main()
