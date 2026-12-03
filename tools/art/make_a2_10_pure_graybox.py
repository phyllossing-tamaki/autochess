# -*- coding: utf-8 -*-
"""A2-10 pure：新 360 居中布局，左右墙对称贴棋盘外缘。

BOARD 448,242 1024×512
LEFT 24,144 360×912 / RIGHT 1536,144 360×912
"""

from __future__ import annotations

import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "battle_map_1920_a2_10_pure_graybox.png")

W, H = 1920, 1080
BOARD = (448, 242, 1024, 512)

BG = (24, 24, 28)
GROUND = (74, 74, 80)
BOARD_C = (94, 94, 100)
LINE = (132, 132, 140)
PATH = (112, 112, 118)
WALL = (124, 124, 132)
WALL_D = (96, 96, 104)
WATER = (46, 46, 52)
TREE = (54, 54, 60)


def rect(d, box, fill, outline=None, width=1):
    x, y, w, h = box
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=fill, outline=outline, width=width)


def main() -> None:
    im = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(im)

    rect(d, (24, 24, 1872, 1032), GROUND)
    rect(d, BOARD, BOARD_C, LINE, 2)

    # 顶部：破拱 + 两侧断墙，贴着棋盘上缘外侧
    for x, w in ((480, 240), (740, 160), (1020, 160), (1200, 240)):
        rect(d, (x, 204, w, 24), WALL)
    rect(d, (918, 170, 26, 60), WALL)
    rect(d, (978, 170, 26, 60), WALL)
    rect(d, (944, 166, 34, 20), WALL)
    rect(d, (952, 198, 18, 12), WALL_D)

    # 左右墙：对称，贴着棋盘左右外缘
    for y, h in ((300, 90), (420, 100), (550, 150)):
        rect(d, (416, y, 26, h), WALL)
        rect(d, (1478, y, 26, h), WALL)

    # 底部断墙：贴着棋盘下缘外侧，中间留缺口
    for x, w in ((480, 240), (740, 160), (1020, 160), (1200, 240)):
        rect(d, (x, 764, w, 24), WALL)

    # 顶部/底部入口路径，不进入棋盘内部
    d.line((960, 190, 960, BOARD[1] + 2), fill=PATH, width=36)
    d.line((960, 754, 960, 800), fill=PATH, width=36)

    # 远角树冠/水池：只做边缘地标
    for cx, cy, r in ((150, 140, 80), (1770, 140, 80), (150, 980, 86), (1770, 980, 86)):
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=TREE, outline=(78, 78, 84), width=2)
    d.ellipse((70, 850, 260, 1010), fill=WATER, outline=LINE, width=2)

    im.save(OUT)
    print(OUT, im.size)


if __name__ == "__main__":
    main()
