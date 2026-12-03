# -*- coding: utf-8 -*-
"""A2-10i pure：居中棋盘 + 不对称遗迹/塌墙/碎石，打破花园感。"""

from __future__ import annotations

import os
import random

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "battle_map_1920_a2_10i_pure_graybox.png")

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

rng = random.Random(20261205)


def rect(d, box, fill, outline=None, width=1):
    x, y, w, h = box
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=fill, outline=outline, width=width)


def wall_h(d, x, y, w, h):
    pts_top, pts_bottom = [], []
    for i in range(0, w + 18, 18):
        xx = min(x + i, x + w)
        pts_top.append((xx, y + rng.randint(-4, 4)))
        pts_bottom.append((xx, y + h + rng.randint(-4, 4)))
    d.polygon(pts_top + list(reversed(pts_bottom)), fill=WALL)
    for _ in range(max(1, w // 80)):
        gx = rng.randint(x + 8, max(x + 9, x + w - 18))
        d.rectangle((gx, y - 2, gx + rng.randint(8, 18), y + rng.randint(6, 12)), fill=GROUND)


def wall_v(d, x, y, w, h):
    pts_l, pts_r = [], []
    for i in range(0, h + 18, 18):
        yy = min(y + i, y + h)
        pts_l.append((x + rng.randint(-4, 4), yy))
        pts_r.append((x + w + rng.randint(-4, 4), yy))
    d.polygon(pts_l + list(reversed(pts_r)), fill=WALL)
    for _ in range(max(1, h // 80)):
        gy = rng.randint(y + 8, max(y + 9, y + h - 18))
        d.rectangle((x - 2, gy, x + rng.randint(6, 12), gy + rng.randint(8, 18)), fill=GROUND)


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

    # 顶部：断墙，左侧一段塌得更多
    wall_h(d, 480, 204, 180, 24)
    wall_h(d, 700, 206, 100, 20)
    wall_v(d, 918, 170, 26, 60)
    wall_v(d, 978, 170, 26, 60)
    wall_h(d, 944, 166, 34, 20)
    wall_h(d, 1040, 204, 150, 24)
    wall_h(d, 1220, 206, 180, 22)

    # 左右墙：不对称，右侧 420–520 段塌掉
    for y, h, w in ((300, 90, 26), (420, 100, 24), (550, 150, 28)):
        wall_v(d, 416, y, w, h)
    wall_v(d, 1478, 300, 26, 90)
    wall_v(d, 1478, 550, 28, 150)
    rubble(d, 1492, 470, 18)

    # 底部断墙：中间缺口更大
    wall_h(d, 480, 764, 180, 24)
    wall_h(d, 700, 766, 100, 20)
    wall_h(d, 1120, 764, 160, 24)
    wall_h(d, 1320, 766, 80, 20)

    # 入口路径
    d.line((960, 190, 960, BOARD[1] + 2), fill=PATH, width=36)
    d.line((960, 754, 960, 800), fill=PATH, width=36)

    # 断柱/倒石：不对称
    rubble(d, 430, 760, 14)
    rubble(d, 520, 790, 10)
    rubble(d, 1360, 790, 16)
    rubble(d, 1480, 730, 12)
    d.rectangle((500, 176, 526, 226), fill=WALL)
    d.rectangle((1350, 780, 1382, 806), fill=WALL)
    d.rectangle((1410, 760, 1436, 792), fill=WALL)

    # 墙脚碎石
    for _ in range(34):
        x = rng.randint(400, 1520)
        y = rng.choice([rng.randint(190, 235), rng.randint(760, 815)])
        s = rng.randint(3, 9)
        d.rectangle((x, y, x + s, y + rng.randint(3, 7)), fill=WALL_D)

    # 棋盘内少量小石斑，随机分布
    for _ in range(14):
        cx = rng.randint(480, 1440)
        cy = rng.randint(270, 720)
        s = rng.randint(8, 20)
        d.ellipse((cx - s, cy - s // 2, cx + s, cy + s // 2), fill=PATCH)

    # 只保留 2 棵树 + 1 个小水池，打破四角对称
    for cx, cy, r in ((150, 140, 80), (1770, 940, 92)):
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=TREE, outline=(78, 78, 84), width=2)
    d.ellipse((90, 850, 250, 990), fill=WATER, outline=LINE, width=2)

    im.save(OUT)
    print(OUT, im.size)


if __name__ == "__main__":
    main()
