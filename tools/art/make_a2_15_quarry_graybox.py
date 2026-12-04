# -*- coding: utf-8 -*-
"""A2-15 采石场/矿道口灰盒：棋盘 448 布局 + 40px 空地，边缘放矿架/矿车/岩壁/吊臂。

真实棋盘：448..1472 / 242..754；空地外扩 40px：408..1512 / 202..794。
结构全部在空地之外，不围成连续墙。
"""

from __future__ import annotations

import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "battle_map_1920_a2_15_quarry_pure_graybox.png")

W, H = 1920, 1080
CLEAR = (408, 202, 1104, 592)

BG = (24, 24, 28)
GROUND = (74, 74, 80)
GROUND_D = (62, 62, 68)
CLEAR_C = (94, 94, 100)
LINE = (112, 112, 118)
PATH = (108, 108, 114)
WALL_TOP = (128, 128, 136)
WALL_FRONT = (88, 88, 95)
TREE = (54, 54, 60)


def rect(d, box, fill, outline=None, width=1):
    x, y, w, h = box
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=fill, outline=outline, width=width)


def block(d, x, y, w, h, depth=10):
    rect(d, (x, y, w, h - depth), WALL_TOP)
    rect(d, (x, y + h - depth, w, depth), WALL_FRONT)
    d.rectangle((x, y, x + w - 1, y + h - 1), outline=(150, 150, 158), width=1)


def main() -> None:
    im = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(im)

    rect(d, (24, 24, 1872, 1032), GROUND)
    rect(d, (24, 24, 1872, 26), GROUND_D)
    rect(d, (24, H - 46, 1872, 22), GROUND_D)

    rect(d, CLEAR, CLEAR_C, LINE, 1)

    # 矿道口到空地的短土路
    d.polygon([(930, 160), (990, 160), (1004, 204), (916, 204)], fill=PATH)

    # 顶部矿架（木制 headframe）
    block(d, 884, 96, 18, 104, 6)
    block(d, 1018, 96, 18, 104, 6)
    block(d, 884, 86, 152, 16, 6)
    d.line((902, 100, 840, 160), fill=WALL_TOP, width=10)
    d.line((1018, 100, 1080, 160), fill=WALL_TOP, width=10)

    # 矿架后方的岩壁/台阶（在空地之外）
    block(d, 700, 40, 220, 40, 8)
    block(d, 1000, 40, 220, 40, 8)

    # 左右岩壁（断开的块，不连成墙）
    block(d, 220, 220, 140, 58, 10)
    block(d, 230, 330, 96, 46, 8)
    block(d, 260, 470, 80, 40, 8)
    block(d, 1560, 230, 150, 58, 10)
    block(d, 1590, 350, 96, 46, 8)
    block(d, 1570, 500, 80, 40, 8)

    # 顶部右侧破吊臂
    block(d, 1440, 96, 14, 106, 6)
    block(d, 1370, 92, 84, 12, 5)
    block(d, 1350, 88, 26, 22, 4)

    # 铁轨：只到空地边缘，不进棋盘
    for x in (930, 962):
        d.line((x, 160, x, 202), fill=LINE, width=4)
    for y in (170, 184, 198):
        d.line((926, y, 966, y), fill=LINE, width=2)

    # 矿车/矿石堆（底部，空地之外）
    block(d, 500, 842, 48, 30, 6)
    block(d, 1510, 848, 48, 30, 6)
    block(d, 700, 862, 60, 20, 5)
    block(d, 1180, 868, 64, 22, 5)
    block(d, 360, 610, 50, 18, 5)
    block(d, 1560, 620, 48, 18, 5)

    # 树冠/灌木
    for cx, cy, r in ((150, 190, 78), (1770, 190, 78), (1720, 950, 88)):
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=TREE, outline=(80, 80, 86), width=1)

    im.save(OUT)
    print(OUT, im.size)


if __name__ == "__main__":
    main()
