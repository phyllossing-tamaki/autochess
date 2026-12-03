# -*- coding: utf-8 -*-
"""把 Rika 1920 背景 + 运行时棋盘 + UI 分区 + 128 单位叠成预览。

输出（docs/rika-test/）：
  battle_map_1920_try2_dirt_preview.png
  battle_map_1920_try2_grass_preview.png
"""

from __future__ import annotations

import argparse
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
D = os.path.join(ROOT, "docs", "rika-test")

W, H = 1920, 1080
TOP = (24, 24, 1872, 96)
LEFT = (24, 144, 240, 912)
BOARD = (328, 242, 1024, 512)
BENCH = (328, 876, 1024, 180)
RIGHT = (1392, 144, 480, 912)
CELL = 128

# 360 居中布局：LEFT/RIGHT 360，棋盘/备战席居中
LAYOUT_360 = {
    "left": (24, 144, 360, 912),
    "board": (448, 242, 1024, 512),
    "bench": (448, 876, 1024, 180),
    "right": (1536, 144, 360, 912),
}

CYAN = (84, 166, 195)
YELLOW = (255, 230, 120)
TEXT = (232, 240, 245)
DARK = (10, 14, 18)

PALADIN = os.path.join(ROOT, "assets", "sprites", "units", "paladin", "idle", "frame_00.png")
GOLEM = os.path.join(ROOT, "assets", "sprites", "units", "monster_golem.png")
HYDRA = os.path.join(ROOT, "assets", "sprites", "units", "monster_hydra.png")
SHADOW = os.path.join(ROOT, "assets", "sprites", "fx", "shadow_ellipse_72x24.png")


def F(size: int, bold: bool = False):
	p = r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc"
	return ImageFont.truetype(p, size)


def pixel_text(im: Image.Image, xy, text: str, font: ImageFont.FreeTypeFont, fill) -> None:
	"""把 TTF 文字阈值化后贴回去，模拟无抗锯齿的像素 UI。"""
	d = ImageDraw.Draw(im)
	bbox = d.textbbox((0, 0), text, font=font)
	w = max(1, bbox[2] - bbox[0] + 2)
	h = max(1, bbox[3] - bbox[1] + 2)
	mask = Image.new("L", (w, h), 0)
	md = ImageDraw.Draw(mask)
	md.text((1 - bbox[0], 1 - bbox[1]), text, font=font, fill=255)
	mask = mask.point(lambda a: 255 if a >= 128 else 0)
	im.paste(fill, (int(xy[0]), int(xy[1])), mask)


def panel(im: Image.Image, box, label: str) -> None:
	x, y, w, h = box
	ov = Image.new("RGBA", (w, h), DARK + (92,))
	im.paste(Image.alpha_composite(im.crop((x, y, x + w, y + h)).convert("RGBA"), ov).convert("RGB"), (x, y))
	d = ImageDraw.Draw(im)
	d.rectangle((x, y, x + w - 1, y + h - 1), outline=CYAN + (255,), width=2)
	d.rectangle((x + 2, y + 2, x + 8 + int(d.textlength(label, font=F(16, True))) + 6, y + 26), fill=DARK + (220,))
	pixel_text(im, (x + 8, y + 4), label, F(16, True), TEXT)


def paste_unit(im: Image.Image, path: str, cell_x: int, cell_y: int, flip: bool = False) -> Image.Image:
	u = Image.open(path).convert("RGBA")
	if flip:
		u = u.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
	x = BOARD[0] + cell_x * CELL
	y = BOARD[1] + cell_y * CELL
	bbox = u.getbbox() or (0, 0, u.width, u.height)
	foot_x = x + CELL // 2
	foot_y = y + bbox[3]

	# 与实机 UnitView 一致：1px 像素阴影 + 血条 + 星级
	shadow = Image.open(SHADOW).convert("RGBA")
	im.alpha_composite(shadow, (foot_x - 36, foot_y - 12))
	if bbox[3] - bbox[1] <= 128:
		ov = Image.new("RGBA", im.size, (0, 0, 0, 0))
		d = ImageDraw.Draw(ov)
		bar_y = foot_y - 126
		d.rectangle((foot_x - 33, bar_y - 1, foot_x + 33, bar_y + 7), fill=(8, 6, 10, 230))
		d.rectangle((foot_x - 32, bar_y, foot_x + 32, bar_y + 6), fill=(42, 30, 36, 240))
		d.rectangle((foot_x - 32, bar_y, foot_x + 18, bar_y + 6), fill=(116, 214, 112, 255))
		for i in range(3):
			sx = foot_x - 12 + i * 9
			d.rectangle((sx, bar_y - 10, sx + 6, bar_y - 4), fill=(38, 26, 16, 240))
			d.rectangle((sx + 1, bar_y - 9, sx + 5, bar_y - 5), fill=(255, 210, 76, 255))
		im = Image.alpha_composite(im, ov)
	layer = Image.new("RGBA", im.size, (0, 0, 0, 0))
	layer.paste(u, (x, y), u)
	return Image.alpha_composite(im, layer)


def apply_vertical_dof(im: Image.Image, radius: float, sharp_top: float, sharp_bottom: float, feather: float, mosaic: int = 0) -> Image.Image:
	"""上下背景模糊、中央棋盘区域保持清晰；mask 255=清晰。

	mosaic>0 时用“缩小→最近邻放大”的马赛克模糊，保持像素块感；
	否则用高斯模糊。
	"""
	if mosaic > 0:
		small = im.resize((max(1, im.width // mosaic), max(1, im.height // mosaic)), Image.Resampling.BOX)
		blurred = small.resize(im.size, Image.Resampling.NEAREST)
	else:
		blurred = im.filter(ImageFilter.GaussianBlur(radius=radius))
	mask = Image.new("L", im.size, 0)
	px = mask.load()
	h = im.height
	top = int(h * sharp_top)
	bottom = int(h * sharp_bottom)
	f = max(1, int(h * feather))
	for y in range(h):
		if y < top - f or y > bottom + f:
			v = 0
		elif y < top:
			v = int(255 * (y - (top - f)) / f)
		elif y <= bottom:
			v = 255
		else:
			v = int(255 * (1.0 - (y - bottom) / f))
		for x in range(im.width):
			px[x, y] = v
	return Image.composite(im, blurred, mask)


def make(src: str, out: str, label: str, dof: float = 0.0, sharp_top: float = 0.22, sharp_bottom: float = 0.70, feather: float = 0.06, mosaic: int = 0) -> None:
	im = Image.open(src).convert("RGBA")
	if dof > 0 or mosaic > 0:
		im = apply_vertical_dof(im, dof, sharp_top, sharp_bottom, feather, mosaic)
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
	im = paste_unit(im, PALADIN, 1, 1)
	im = paste_unit(im, GOLEM, 6, 2, flip=True)
	im = paste_unit(im, HYDRA, 5, 0, flip=True)

	# bench 8 槽
	bx, by, bw, bh = BENCH
	for i in range(8):
		x = bx + 4 + i * (bw // 8)
		d.rectangle((x, by + 18, x + (bw // 8) - 12, by + bh - 12), outline=YELLOW + (80,), width=2)

	d.rectangle((0, H - 34, W, H), fill=DARK + (220,))
	pixel_text(im, (24, H - 29), label + "  ·  cell128 · 8×4 · 单位 128 / Boss 256 · 棋盘格=运行时层（预览）",
	           F(16), TEXT)

	im.convert("RGB").save(out)
	print(out, im.size)


def main() -> None:
	ap = argparse.ArgumentParser(description="1920 战斗背景 + 棋盘/UI/单位预览")
	ap.add_argument("--src", help="背景图路径")
	ap.add_argument("--out", help="输出路径")
	ap.add_argument("--label", default="preview", help="底部标签")
	ap.add_argument("--dof", type=float, default=0.0, help="上下背景模糊半径，0=关闭")
	ap.add_argument("--dof-sharp-top", type=float, default=0.22, help="清晰带起点（0-1）")
	ap.add_argument("--dof-sharp-bottom", type=float, default=0.70, help="清晰带终点（0-1）")
	ap.add_argument("--dof-feather", type=float, default=0.06, help="清晰带过渡宽度（0-1）")
	ap.add_argument("--dof-mosaic", type=int, default=0, help="马赛克模糊块大小，0=用高斯")
	ap.add_argument("--layout", choices=["1920", "360"], default="1920", help="1920=旧布局；360=左右 360、棋盘居中")
	args = ap.parse_args()
	if args.layout == "360":
		global LEFT, BOARD, BENCH, RIGHT
		LEFT = LAYOUT_360["left"]
		BOARD = LAYOUT_360["board"]
		BENCH = LAYOUT_360["bench"]
		RIGHT = LAYOUT_360["right"]
	if args.src or args.out:
		if not args.src or not args.out:
			ap.error("--src 和 --out 必须同时提供")
		make(args.src, args.out, args.label, args.dof, args.dof_sharp_top, args.dof_sharp_bottom, args.dof_feather, args.dof_mosaic)
		return

	make(
		os.path.join(D, "battle_map_1920_try2_dirt_final.png"),
		os.path.join(D, "battle_map_1920_try2_dirt_preview.png"),
		"try2 dirt",
	)
	make(
		os.path.join(D, "battle_map_1920_try2_grass_final.png"),
		os.path.join(D, "battle_map_1920_try2_grass_preview.png"),
		"try2 grass",
	)


if __name__ == "__main__":
	main()
