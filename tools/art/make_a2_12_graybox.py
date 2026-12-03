# -*- coding: utf-8 -*-
"""A2-12 灰盒：空地比真实棋盘大 40px，顶部墙/拱上移，给棋盘上沿留净空。

真实棋盘：8×4×128 @ (448,242) → 448..1472, 242..754
灰盒空地：外扩 40px → (408,202,1104,592) → 408..1512, 202..794

目的：
1. 让 Rika 把“空地”画得比棋盘大，墙/柱自然落在真实棋盘之外；
2. 顶部墙与拱门整体上移到 y<200，不再压棋盘上沿。

仍然：纯灰阶、只画区域/墙体/树冠、无纹理/无小物件/无文字。
"""

from __future__ import annotations

import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "battle_map_1920_a2_12_pure_graybox.png")

W, H = 1920, 1080
CLEAR = (408, 202, 1104, 592)   # 比棋盘大 40px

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

    # 地面
    rect(d, (24, 24, 1872, 1032), GROUND)
    rect(d, (24, 24, 1872, 26), GROUND_D)
    rect(d, (24, H - 46, 1872, 22), GROUND_D)

    # 空地（比棋盘大 40px）
    rect(d, CLEAR, CLEAR_C, LINE, 1)

    # 门到空地的短土路
    d.polygon([(938, 176), (982, 176), (1000, 204), (920, 204)], fill=PATH)

    # 顶部破拱：整体在 y<200，留出净空
    block(d, 864, 124, 38, 72, 10)
    block(d, 1018, 124, 38, 72, 10)
    block(d, 878, 92, 164, 36, 10)

    # 顶部两侧断墙（都在空地上沿之外）
    block(d, 330, 140, 120, 26, 8)
    block(d, 520, 150, 80, 22, 8)
    block(d, 1320, 150, 80, 22, 8)
    block(d, 1470, 140, 120, 26, 8)

    # 左右矮墙 / 柱基（在空地之外）
    block(d, 300, 330, 28, 110, 9)
    block(d, 1592, 330, 28, 110, 9)
    block(d, 286, 470, 60, 20, 7)
    block(d, 1574, 470, 60, 20, 7)

    # 底部遗迹碎片（不围成框）
    block(d, 320, 860, 88, 24, 8)
    block(d, 1512, 860, 88, 24, 8)

    # 树冠
    for cx, cy, r in ((150, 190, 80), (1770, 190, 80), (1740, 950, 96), (1130, 980, 64)):
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=TREE, outline=(80, 80, 86), width=1)

    im.save(OUT)
    print(OUT, im.size)


if __name__ == "__main__":
    main()
