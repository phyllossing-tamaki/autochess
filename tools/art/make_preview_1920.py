# -*- coding: utf-8 -*-
"""把 Rika 1920 背景 + 运行时棋盘 + UI 分区 + 128 单位叠成预览。

输出（docs/rika-test/）：
  battle_map_1920_try2_dirt_preview.png
  battle_map_1920_try2_grass_preview.png
"""

from __future__ import annotations

import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
D = os.path.join(ROOT, "docs", "rika-test")

W, H = 1920, 1080
TOP = (24, 24, 1872, 96)
LEFT = (24, 144, 240, 912)
BOARD = (328, 242, 1024, 512)
BENCH = (328, 876, 1024, 180)
RIGHT = (1392, 144, 480, 912)
CELL = 128

CYAN = (84, 166, 195)
YELLOW = (255, 230, 120)
TEXT = (232, 240, 245)
DARK = (10, 14, 18)

PALADIN = os.path.join(ROOT, "assets", "sprites", "units", "paladin", "idle", "frame_00.png")
GOLEM = os.path.join(ROOT, "assets", "sprites", "units", "monster_golem.png")
HYDRA = os.path.join(ROOT, "assets", "sprites", "units", "monster_hydra.png")


def F(size: int, bold: bool = False):
	p = r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc"
	return ImageFont.truetype(p, size)


def panel(im: Image.Image, box, label: str) -> None:
	x, y, w, h = box
	ov = Image.new("RGBA", (w, h), DARK + (92,))
	im.paste(Image.alpha_composite(im.crop((x, y, x + w, y + h)).convert("RGBA"), ov).convert("RGB"), (x, y))
	d = ImageDraw.Draw(im)
	d.rectangle((x, y, x + w - 1, y + h - 1), outline=CYAN + (255,), width=2)
	d.rectangle((x + 2, y + 2, x + 8 + int(d.textlength(label, font=F(16, True))) + 6, y + 26), fill=DARK + (220,))
	d.text((x + 8, y + 4), label, font=F(16, True), fill=TEXT)


def paste_unit(im: Image.Image, path: str, cell_x: int, cell_y: int, flip: bool = False) -> None:
	u = Image.open(path).convert("RGBA")
	if flip:
		u = u.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
	# 128 画布 1:1 放进格子上，脚底按画布底边对齐
	x = BOARD[0] + cell_x * CELL
	y = BOARD[1] + cell_y * CELL
	im.alpha_composite(u, (x, y))


def make(src: str, out: str, label: str) -> None:
	im = Image.open(src).convert("RGBA")
	panel(im, TOP, "TOP HUD")
	panel(im, LEFT, "LEFT")
	panel(im, RIGHT, "RIGHT")
	panel(im, BENCH, "BENCH")

	# 运行时棋盘层模拟：轻微压暗 + 8×4 网格
	bx, by, bw, bh = BOARD
	ov = Image.new("RGBA", (bw, bh), (10, 14, 18, 34))
	im.paste(Image.alpha_composite(im.crop((bx, by, bx + bw, by + bh)), ov), (bx, by))
	d = ImageDraw.Draw(im)
	d.rectangle((bx, by, bx + bw - 1, by + bh - 1), outline=YELLOW + (150,), width=2)
	for c in range(9):
		d.line((bx + c * CELL, by, bx + c * CELL, by + bh), fill=YELLOW + (70,), width=1)
	for r in range(5):
		d.line((bx, by + r * CELL, bx + bw, by + r * CELL), fill=YELLOW + (70,), width=1)

	# 单位 1:1（paladin 128 / golem 128 / hydra 256 Boss）
	paste_unit(im, PALADIN, 1, 1)
	paste_unit(im, GOLEM, 6, 2, flip=True)
	paste_unit(im, HYDRA, 5, 0, flip=True)

	# bench 8 槽
	bx, by, bw, bh = BENCH
	for i in range(8):
		x = bx + 4 + i * (bw // 8)
		d.rectangle((x, by + 18, x + (bw // 8) - 12, by + bh - 12), outline=YELLOW + (80,), width=2)

	d.rectangle((0, H - 34, W, H), fill=DARK + (220,))
	d.text((24, H - 29), label + "  ·  cell128 · 8×4 · 单位 128 / Boss 256 · 棋盘格=运行时层（预览）",
	       font=F(16), fill=TEXT)

	im.convert("RGB").save(out)
	print(out, im.size)


def main() -> None:
	make(
		os.path.join(D, "battle_map_1920_try2_dirt_pixel_b2c0.png"),
		os.path.join(D, "battle_map_1920_try2_dirt_preview.png"),
		"try2 dirt",
	)
	make(
		os.path.join(D, "battle_map_1920_try2_grass_pixel_b2c0.png"),
		os.path.join(D, "battle_map_1920_try2_grass_preview.png"),
		"try2 grass",
	)


if __name__ == "__main__":
	main()
