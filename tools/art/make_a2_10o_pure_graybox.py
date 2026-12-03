# -*- coding: utf-8 -*-
"""A2-10o pure：只保留顶部破拱和散落残块，无左右下墙框。"""

from __future__ import annotations

import os
import random

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "battle_map_1920_a2_10o_pure_graybox.png")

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
PATCH = (84, 84, 90)

rng = random.Random(20261207)


def rect(d, box, fill, outline=None, width=1):
    x, y, w, h = box
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=fill, outline=outline, width=width)


def block_h(d, x, y, w, h):
    pts_top, pts_bottom = [], []
    for i in range(0, w + 26, 26):
        xx = min(x + i, x + w)
        pts_top.append((xx, y + rng.randint(-4, 4)))
        pts_bottom.append((xx, y + h + rng.randint(-4, 4)))
    d.polygon(pts_top + list(reversed(pts_bottom)), fill=WALL)
    for _ in range(2):
        gx = rng.randint(x + 8, max(x + 9, x + w - 20))
        d.rectangle((gx, y - 2, gx + rng.randint(10, 20), y + rng.randint(6, 10)), fill=GROUND)


def rubble(d, cx, cy, n=12):
    for _ in range(n):
        x = cx + rng.randint(-34, 34)
        y = cy + rng.randint(-20, 20)
        w = rng.randint(6, 16)
        h = rng.randint(4, 10)
        d.rectangle((x, y, x + w, y + h), fill=WALL_D if rng.random() < 0.5 else WALL)


def main() -> None:
    im = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(im)

    rect(d, (24, 24, 1872, 1032), GROUND)
    rect(d, BOARD, BOARD_C, LINE, 2)

    # 顶部：破拱 + 两段短墙，只在上方
    block_h(d, 520, 204, 220, 24)
    block_h(d, 1180, 204, 220, 24)
    rect(d, (918, 170, 26, 60), WALL)
    rect(d, (978, 170, 26, 60), WALL)
    block_h(d, 944, 166, 34, 20)

    # 棋盘外散落残块（不成墙框）
    rubble(d, 420, 340, 12)
    rubble(d, 1500, 360, 12)
    rubble(d, 480, 800, 10)
    rubble(d, 1420, 800, 12)
    d.rectangle((560, 190, 588, 218), fill=WALL)
    d.rectangle((1330, 788, 1356, 812), fill=WALL)

    # 入口路径
    d.line((960, 190, 960, BOARD[1] + 2), fill=PATH, width=36)

    # 棋盘内少量小石斑
    for _ in range(10):
        cx = rng.randint(480, 1440)
        cy = rng.randint(270, 720)
        s = rng.randint(8, 18)
        d.ellipse((cx - s, cy - s // 2, cx + s, cy + s // 2), fill=PATCH)

    # 2 棵树 + 1 个小水池
    for cx, cy, r in ((150, 140, 80), (1770, 940, 92)):
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=TREE, outline=(78, 78, 84), width=2)
    d.ellipse((90, 850, 250, 990), fill=WATER, outline=LINE, width=2)

    im.save(OUT)
    print(OUT, im.size)


if __name__ == "__main__":
    main()
