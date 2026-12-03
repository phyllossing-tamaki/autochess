# -*- coding: utf-8 -*-
"""A2-10d pure：对称但断续/不规则的墙，棋盘内加少量小石斑。

BOARD 448,242 1024×512；LEFT/RIGHT 360。
"""

from __future__ import annotations

import os
import random

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "battle_map_1920_a2_10d_pure_graybox.png")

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

rng = random.Random(20261204)


def rect(d, box, fill, outline=None, width=1):
    x, y, w, h = box
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=fill, outline=outline, width=width)


def wall_h(d, x: int, y: int, w: int, h: int) -> None:
    """水平墙：上下边缘做锯齿/缺口，避免完美矩形。"""
    pts_top = []
    pts_bottom = []
    step = 18
    for i in range(0, w + step, step):
        xx = min(x + i, x + w)
        pts_top.append((xx, y + rng.randint(-3, 3)))
        pts_bottom.append((xx, y + h + rng.randint(-3, 3)))
    d.polygon(pts_top + list(reversed(pts_bottom)), fill=WALL)
    # 随机缺块
    for _ in range(max(1, w // 90)):
        gx = rng.randint(x + 8, max(x + 9, x + w - 18))
        d.rectangle((gx, y - 2, gx + rng.randint(8, 18), y + rng.randint(6, 12)), fill=GROUND)


def wall_v(d, x: int, y: int, w: int, h: int) -> None:
    """垂直墙：左右边缘做锯齿/缺口。"""
    pts_l = []
    pts_r = []
    step = 18
    for i in range(0, h + step, step):
        yy = min(y + i, y + h)
        pts_l.append((x + rng.randint(-3, 3), yy))
        pts_r.append((x + w + rng.randint(-3, 3), yy))
    d.polygon(pts_l + list(reversed(pts_r)), fill=WALL)
    for _ in range(max(1, h // 90)):
        gy = rng.randint(y + 8, max(y + 9, y + h - 18))
        d.rectangle((x - 2, gy, x + rng.randint(6, 12), gy + rng.randint(8, 18)), fill=GROUND)


def main() -> None:
    im = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(im)

    rect(d, (24, 24, 1872, 1032), GROUND)
    rect(d, BOARD, BOARD_C, LINE, 2)

    # 顶部断墙：高度/位置略不规则
    for x, w, h in ((480, 220, 24), (720, 150, 22), (1040, 150, 24), (1210, 220, 22)):
        wall_h(d, x, 204, w, h)
    wall_v(d, 918, 170, 26, 60)
    wall_v(d, 978, 170, 26, 60)
    wall_h(d, 944, 166, 34, 20)

    # 左右墙：分段、厚度略变化
    for y, h, w in ((300, 90, 26), (420, 100, 24), (550, 150, 28)):
        wall_v(d, 416, y, w, h)
        wall_v(d, 1478, y, w, h)

    # 底部断墙
    for x, w, h in ((480, 220, 24), (720, 150, 22), (1040, 150, 24), (1210, 220, 22)):
        wall_h(d, x, 764, w, h)

    # 入口路径
    d.line((960, 190, 960, BOARD[1] + 2), fill=PATH, width=36)
    d.line((960, 754, 960, 800), fill=PATH, width=36)

    # 墙脚小碎石
    for _ in range(26):
        x = rng.choice([rng.randint(460, 1420), rng.randint(400, 440), rng.randint(1470, 1510)])
        y = rng.choice([rng.randint(190, 235), rng.randint(760, 810)])
        s = rng.randint(4, 10)
        d.rectangle((x, y, x + s, y + rng.randint(3, 7)), fill=WALL_D)

    # 棋盘内少量小石斑，打破大平面
    for _ in range(10):
        cx = rng.randint(480, 1440)
        cy = rng.randint(270, 720)
        s = rng.randint(10, 24)
        d.ellipse((cx - s, cy - s // 2, cx + s, cy + s // 2), fill=PATCH)

    # 远角树/水池
    for cx, cy, r in ((150, 140, 80), (1770, 140, 80), (150, 980, 86), (1770, 980, 86)):
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=TREE, outline=(78, 78, 84), width=2)
    d.ellipse((70, 850, 260, 1010), fill=WATER, outline=LINE, width=2)

    im.save(OUT)
    print(OUT, im.size)


if __name__ == "__main__":
    main()
