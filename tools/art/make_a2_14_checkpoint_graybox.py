# -*- coding: utf-8 -*-
"""A2-14 关卡前庭灰盒：棋盘 448 布局 + 40px 空地，边缘放检票口/售票亭/栏杆/货箱。

真实棋盘：448..1472 / 242..754；空地外扩 40px：408..1512 / 202..794。
灰盒只画纯灰阶区域/结构，不画材质色/纹理/小物件。
结构全部在空地之外，不围成连续墙。
"""

from __future__ import annotations

import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "battle_map_1920_a2_14_checkpoint_pure_graybox.png")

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
DARK = (44, 44, 50)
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

    # 地面
    rect(d, (24, 24, 1872, 1032), GROUND)
    rect(d, (24, 24, 1872, 26), GROUND_D)
    rect(d, (24, H - 46, 1872, 22), GROUND_D)

    # 空地（棋盘 + 40px）
    rect(d, CLEAR, CLEAR_C, LINE, 1)

    # 门到空地的短土路
    d.polygon([(938, 176), (982, 176), (1000, 204), (920, 204)], fill=PATH)

    # 顶部破拱（关卡大门）
    block(d, 864, 124, 38, 72, 10)
    block(d, 1018, 124, 38, 72, 10)
    block(d, 878, 92, 164, 36, 10)

    # 顶部两侧断墙
    block(d, 330, 140, 120, 26, 8)
    block(d, 520, 150, 80, 22, 8)
    block(d, 1320, 150, 80, 22, 8)
    block(d, 1470, 140, 120, 26, 8)

    # 售票亭（空地左上，主体在 y<202）
    block(d, 560, 112, 116, 18, 6)          # 屋顶
    block(d, 574, 130, 88, 62, 8)            # 亭身
    rect(d, (592, 142, 52, 24), DARK)        # 窗口
    d.rectangle((592, 142, 643, 165), outline=(150, 150, 158), width=1)

    # 检票栏杆：左右各一段，留大缺口，不围合
    for x in (296, 356):
        block(d, x, 330, 10, 34, 5)
    block(d, 306, 336, 50, 8, 3)
    for x in (1536, 1596):
        block(d, x, 330, 10, 34, 5)
    block(d, 1546, 336, 50, 8, 3)

    # 绿幡/告示牌立柱（细、短，不读作墙）
    block(d, 300, 250, 8, 72, 4)
    block(d, 310, 258, 26, 40, 3)
    block(d, 1612, 250, 8, 72, 4)
    block(d, 1582, 258, 26, 40, 3)

    # 货箱/封条堆（底部，空地之外）
    block(d, 340, 840, 42, 32, 6)
    block(d, 392, 852, 30, 24, 5)
    block(d, 1512, 840, 42, 32, 6)
    block(d, 1478, 856, 28, 22, 5)

    # 散落残块
    block(d, 300, 610, 34, 16, 5)
    block(d, 1580, 620, 30, 14, 5)
    block(d, 700, 850, 44, 18, 5)
    block(d, 1180, 860, 50, 18, 5)

    # 树冠
    for cx, cy, r in ((150, 190, 80), (1770, 190, 80), (1740, 950, 96), (1130, 980, 64)):
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=TREE, outline=(80, 80, 86), width=1)

    im.save(OUT)
    print(OUT, im.size)


if __name__ == "__main__":
    main()
