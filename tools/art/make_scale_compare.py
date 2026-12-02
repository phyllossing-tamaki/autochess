# -*- coding: utf-8 -*-
"""尺度对比图：上一版 vs 当前版 + 目标尺度条。

用法：
  python tools/art/make_scale_compare.py
  python tools/art/make_scale_compare.py --before a.png --after b.png --out c.png
"""

from __future__ import annotations

import argparse
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
D = os.path.join(ROOT, "docs", "rika-test")

W, H = 1920, 1080
HEADER = 72
PANEL_W, PANEL_H = 960, 540
CHART_Y = HEADER + PANEL_H

BG = (18, 20, 24)
TEXT = (236, 240, 245)
MUTED = (178, 186, 194)
DARK = (10, 12, 16)
GREEN = (123, 216, 143)
YELLOW = (255, 230, 120)
RED = (228, 87, 76)
PURPLE = (155, 123, 255)
ORANGE = (232, 136, 76)
BROWN = (184, 134, 90)
GRAY = (138, 150, 160)
TREE = (62, 124, 86)


def F(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
	p = r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc"
	return ImageFont.truetype(p, size)


def panel(im: Image.Image, path: str, x: int, title: str, note: str, note_color) -> None:
	src = Image.open(path).convert("RGB").resize((PANEL_W, PANEL_H), Image.Resampling.LANCZOS)
	im.paste(src, (x, HEADER))
	d = ImageDraw.Draw(im)
	d.rectangle((x, HEADER, x + PANEL_W - 1, HEADER + PANEL_H - 1), outline=(90, 100, 112), width=2)
	# 标题条（只盖顶部 38px）
	d.rectangle((x, HEADER, x + PANEL_W, HEADER + 38), fill=(12, 14, 18, 235))
	d.text((x + 14, HEADER + 6), title, font=F(20, True), fill=TEXT)
	# 说明条放底部，避免压住关键景物
	d.rectangle((x, HEADER + PANEL_H - 38, x + PANEL_W, HEADER + PANEL_H), fill=(12, 14, 18, 235))
	d.text((x + 14, HEADER + PANEL_H - 32), note, font=F(16, True), fill=note_color)


def arrow(d: ImageDraw.ImageDraw, start, end, color, width=3) -> None:
	d.line((start, end), fill=color, width=width)
	# 简单箭头
	x, y = end
	dx = start[0] - x
	dy = start[1] - y
	l = max(1, (dx * dx + dy * dy) ** 0.5)
	ux, uy = dx / l, dy / l
	px, py = -uy, ux
	a = (x + ux * 14, y + uy * 14)
	b = (x + px * 7, y + py * 7)
	c = (x - px * 7, y - py * 7)
	d.polygon([a, b, c], fill=color)


def chart(im: Image.Image) -> None:
	d = ImageDraw.Draw(im)
	d.rectangle((24, CHART_Y + 14, W - 24, H - 24), fill=(24, 27, 32), outline=(70, 78, 88), width=1)
	d.text((44, CHART_Y + 28), "目标尺度：1 单位 = 112–120px 角色", font=F(24, True), fill=TEXT)
	d.text((44, CHART_Y + 62), "当前 paladin 内容约 93px（偏短）；目标普通单位 112–120，Boss 180–220；箱子/齿轮 ≤ 半个角色。",
	       font=F(16), fill=MUTED)

	rows = [
		("角色内容", 120, "112–120", GREEN),
		("Boss", 220, "180–220", PURPLE),
		("齿轮/机关", 48, "32–48（≤0.4）", ORANGE),
		("木箱/桶", 56, "48–56（≈0.5）", BROWN),
		("矮墙/断墙", 64, "48–64（≈0.5）", GRAY),
		("树", 384, "256–384（只在边缘）", TREE),
	]
	x_label = 60
	x_bar = 560
	y = CHART_Y + 112
	step = 52
	for name, value, rng, color in rows:
		d.text((x_label, y + 2), name, font=F(18, True), fill=TEXT)
		d.text((x_label + 150, y + 4), rng, font=F(14), fill=MUTED)
		d.rectangle((x_bar, y, x_bar + 512, y + 22), fill=(38, 42, 48))
		d.rectangle((x_bar, y, x_bar + value, y + 22), fill=color)
		d.text((x_bar + 520, y + 1), f"{value}px", font=F(15), fill=TEXT)
		y += step

	# 1 unit 参考线
	ux = x_bar + 120
	for yy in range(CHART_Y + 106, y - 6, 8):
		d.line((ux, yy, ux, yy + 4), fill=YELLOW, width=2)
	d.text((ux + 6, y - 18), "120 = 1 单位", font=F(14), fill=YELLOW)


def main() -> None:
	ap = argparse.ArgumentParser()
	ap.add_argument("--before", default=os.path.join(D, "battle_map_1920_try2_dirt_preview.png"))
	ap.add_argument("--after", default=os.path.join(D, "battle_map_1920_v3_preview.png"))
	ap.add_argument("--out", default=os.path.join(D, "scale_compare_try2_vs_v3.png"))
	args = ap.parse_args()

	im = Image.new("RGB", (W, H), BG)
	d = ImageDraw.Draw(im)
	d.rectangle((0, 0, W, HEADER), fill=(12, 14, 18))
	d.text((24, 10), "尺度对比：try2（之前） vs v3（当前）", font=F(26, True), fill=TEXT)
	d.text((24, 44), "1920×1080 · 8×4×128 · 角色 128 画布 / 内容约 93px · 预览叠棋盘/UI/单位",
	       font=F(15), fill=MUTED)
	d.text((W - 380, 16), "scale comparison", font=F(18, True), fill=(120, 132, 146))

	panel(im, args.before, 0, "之前 · try2 dirt",
	      "大齿轮 / 遗迹 / 大树明显大于角色", RED)
	panel(im, args.after, 960, "当前 · v3 dirt",
	      "齿轮 / 木箱 / 矮墙按人间尺度", GREEN)

	chart(im)
	im.save(args.out)
	print(args.out, im.size)


if __name__ == "__main__":
	main()
