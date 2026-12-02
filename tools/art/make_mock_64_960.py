# -*- coding: utf-8 -*-
"""64/960 示意图：960×540 原生 + 2× 到 1920 预览。"""

from __future__ import annotations

import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools", "art"))
import make_preview_1920 as P  # noqa: E402

W, H = 960, 540
CELL = 64
BOARD = (164, 121, 512, 256)
TOP = (12, 12, 936, 48)
LEFT = (12, 72, 120, 456)
BENCH = (164, 438, 512, 90)
RIGHT = (696, 72, 240, 456)

BG = os.path.join(ROOT, "docs", "rika-test", "mock_64_bg.png")
PALADIN = os.path.join(ROOT, "docs", "rika-test", "samples", "paladin_118_1px.png")
GOLEM = os.path.join(ROOT, "docs", "rika-test", "samples", "golem_118_1px.png")
SHADOW = os.path.join(ROOT, "assets", "sprites", "fx", "shadow_ellipse_72x24.png")
CRATE = os.path.join(ROOT, "assets", "sprites", "props", "64", "crate.png")
GEAR = os.path.join(ROOT, "assets", "sprites", "props", "64", "gear.png")
WALL = os.path.join(ROOT, "assets", "sprites", "props", "64", "low_wall.png")
TREE = os.path.join(ROOT, "assets", "sprites", "props", "64", "tree.png")


def half(path: str, size: tuple[int, int], colors: int = 0) -> Image.Image:
	im = Image.open(path).convert("RGBA")
	im = im.resize(size, Image.Resampling.BOX)
	if colors:
		a = im.getchannel("A")
		rgb = im.convert("RGB").quantize(colors=colors, method=Image.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
		im = rgb.convert("RGBA")
		im.putalpha(a)
	return im


def paste_bottom(im: Image.Image, sprite: Image.Image, cx: int, bottom: int, shadow: bool = False) -> None:
	if shadow:
		sh = half(SHADOW, (36, 12))
		im.alpha_composite(sh, (cx - 18, bottom - 6))
	im.alpha_composite(sprite, (cx - sprite.width // 2, bottom - sprite.height))


def panel(im: Image.Image, box, label: str) -> None:
	x, y, w, h = box
	ov = Image.new("RGBA", (w, h), (10, 14, 18, 80))
	im.paste(Image.alpha_composite(im.crop((x, y, x + w, y + h)).convert("RGBA"), ov).convert("RGB"), (x, y))
	d = ImageDraw.Draw(im)
	d.rectangle((x, y, x + w - 1, y + h - 1), outline=P.CYAN + (255,), width=1)
	P.pixel_text(im, (x + 4, y + 2), label, P.F(12, True), P.TEXT)


def main() -> None:
	im = Image.open(BG).convert("RGBA")

	panel(im, TOP, "TOP")
	panel(im, LEFT, "LEFT")
	panel(im, RIGHT, "RIGHT")
	panel(im, BENCH, "BENCH")

	bx, by, bw, bh = BOARD
	ov = Image.new("RGBA", (bw, bh), (10, 14, 18, 30))
	im.paste(Image.alpha_composite(im.crop((bx, by, bx + bw, by + bh)), ov), (bx, by))
	d = ImageDraw.Draw(im)
	d.rectangle((bx, by, bx + bw - 1, by + bh - 1), outline=P.YELLOW + (140,), width=1)
	for c in range(9):
		d.line((bx + c * CELL, by, bx + c * CELL, by + bh), fill=P.YELLOW + (55,), width=1)
	for r in range(5):
		d.line((bx, by + r * CELL, bx + bw, by + r * CELL), fill=P.YELLOW + (55,), width=1)

	paladin = half(PALADIN, (64, 64), 64)
	golem = half(GOLEM, (64, 64), 64)
	paste_bottom(im, paladin, bx + 1 * CELL + 32, by + 1 * CELL + 60, shadow=True)
	paste_bottom(im, golem, bx + 6 * CELL + 32, by + 2 * CELL + 60, shadow=True)

	paste_bottom(im, Image.open(GEAR).convert("RGBA"), 146, 235, shadow=True)
	paste_bottom(im, Image.open(CRATE).convert("RGBA"), 685, 310, shadow=True)
	paste_bottom(im, Image.open(WALL).convert("RGBA"), 350, 111)
	paste_bottom(im, Image.open(TREE).convert("RGBA"), 855, 270)

	d.rectangle((0, H - 18, W, H), fill=P.DARK + (220,))
	P.pixel_text(im, (6, H - 16), "64/960 mock | cell64 | unit64 | props half | 2x to 1920", P.F(10), P.TEXT)

	native = im.convert("RGB")
	native.save(os.path.join(ROOT, "docs", "rika-test", "mock_64_960_native.png"))
	native.resize((1920, 1080), Image.Resampling.NEAREST).save(
		os.path.join(ROOT, "docs", "rika-test", "mock_64_960_2x.png")
	)
	print("native 960x540 + 2x 1920x1080")


if __name__ == "__main__":
	main()
