# -*- coding: utf-8 -*-
"""A2-10n pure：墙=大块不规则石头体（2-3 块/侧），避免砖排。"""

from __future__ import annotations

import os
import random

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "battle_map_1920_a2_10n_pure_graybox.png")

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

rng = random.Random(20261206)


def rect(d, box, fill, outline=None, width=1):
    x, y, w, h = box
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=fill, outline=outline, width=width)


def block_h(d, x, y, w, h):
    """大块水平石头体：锯齿边 + 缺角。"""
    pts_top, pts_bottom = [], []
    for i in range(0, w + 26, 26):
        xx = min(x + i, x + w)
        pts_top.append((xx, y + rng.randint(-5, 5)))
        pts_bottom.append((xx, y + h + rng.randint(-5, 5)))
    d.polygon(pts_top + list(reversed(pts_bottom)), fill=WALL)
    for _ in range(3):
        gx = rng.randint(x + 10, max(x + 11, x + w - 26))
        gy = rng.choice([y - 3, y + h - 8])
        d.rectangle((gx, gy, gx + rng.randint(12, 26), gy + rng.randint(6, 10)), fill=GROUND)


def block_v(d, x, y, w, h):
    pts_l, pts_r = [], []
    for i in range(0, h + 26, 26):
        yy = min(y + i, y + h)
        pts_l.append((x + rng.randint(-5, 5), yy))
        pts_r.append((x + w + rng.randint(-5, 5), yy))
    d.polygon(pts_l + list(reversed(pts_r)), fill=WALL)
    for _ in range(3):
        gy = rng.randint(y + 10, max(y + 11, y + h - 26))
        gx = rng.choice([x - 3, x + w - 8])
        d.rectangle((gx, gy, gx + rng.randint(6, 10), gy + rng.randint(12, 26)), fill=GROUND)


def rubble(d, cx, cy, n=12):
    for _ in range(n):
        x = cx + rng.randint(-36, 36)
        y = cy + rng.randint(-22, 22)
        w = rng.randint(6, 18)
        h = rng.randint(4, 10)
        d.rectangle((x, y, x + w, y + h), fill=WALL_D if rng.random() < 0.5 else WALL)


def main() -> None:
    im = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(im)

    rect(d, (24, 24, 1872, 1032), GROUND)
    rect(d, BOARD, BOARD_C, LINE, 2)

    # 顶部：两块大石头体 + 中间破拱
    block_h(d, 480, 204, 260, 26)
    block_h(d, 1180, 204, 260, 26)
    block_v(d, 918, 170, 26, 62)
    block_v(d, 978, 170, 26, 62)
    block_h(d, 944, 166, 34, 20)

    # 左墙：两大块，中间缺口
    block_v(d, 416, 300, 28, 150)
    block_v(d, 416, 500, 26, 210)

    # 右墙：只有两段，中间塌掉，留碎石
    block_v(d, 1478, 300, 28, 120)
    block_v(d, 1478, 560, 26, 160)
    rubble(d, 1492, 470, 18)

    # 底部：两块大石头体，中间留缺口
    block_h(d, 480, 764, 260, 26)
    block_h(d, 1100, 764, 260, 26)

    # 入口路径
    d.line((960, 190, 960, BOARD[1] + 2), fill=PATH, width=36)
    d.line((960, 754, 960, 800), fill=PATH, width=36)

    # 断柱/倒石
    rubble(d, 430, 760, 12)
    rubble(d, 520, 792, 10)
    rubble(d, 1360, 792, 14)
    d.rectangle((500, 176, 528, 228), fill=WALL)
    d.rectangle((1350, 780, 1384, 808), fill=WALL)

    # 墙脚碎石
    for _ in range(30):
        x = rng.randint(400, 1520)
        y = rng.choice([rng.randint(190, 235), rng.randint(760, 815)])
        s = rng.randint(3, 9)
        d.rectangle((x, y, x + s, y + rng.randint(3, 7)), fill=WALL_D)

    # 棋盘内少量小石斑
    for _ in range(14):
        cx = rng.randint(480, 1440)
        cy = rng.randint(270, 720)
        s = rng.randint(8, 20)
        d.ellipse((cx - s, cy - s // 2, cx + s, cy + s // 2), fill=PATCH)

    # 2 棵树 + 1 个小水池
    for cx, cy, r in ((150, 140, 80), (1770, 940, 92)):
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=TREE, outline=(78, 78, 84), width=2)
    d.ellipse((90, 850, 250, 990), fill=WATER, outline=LINE, width=2)

    im.save(OUT)
    print(OUT, im.size)


if __name__ == "__main__":
    main()
