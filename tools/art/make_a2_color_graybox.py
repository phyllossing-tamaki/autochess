# -*- coding: utf-8 -*-
"""A2-01 正面遗迹门：新 64 色母板的色彩灰盒（无秋色红橙）。"""

from __future__ import annotations

import math
import os
import random

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "battle_map_1920_a2_01_color_graybox.png")

W, H = 1920, 1080
BOARD = (328, 242, 1024, 512)

# 新母板：浅/中层子集，去掉紫红/秋橙
GRASS = "#5da75d"
GRASS_D = "#458a61"
GRASS_L = "#70b557"
GRASS_Y = "#b7d974"
MOSS = "#4ca180"
MOSS_D = "#39755c"
DIRT = "#ca9d81"
DIRT_D = "#b48e7e"
DIRT_L = "#e3d5af"
STONE = "#587387"
STONE_L = "#87a3ad"
STONE_D = "#374152"
STONE_M = "#7492a1"
GOLD = "#cfa055"
GOLD_L = "#e2b570"
TEAL = "#3fa0a4"
TEAL_L = "#86e0ce"
INK = "#285454"
TREE_D = "#285454"
TREE_M = "#39755c"
TREE_L = "#5da75d"
TRUNK = "#8d8381"
TRUNK_D = "#66556d"

rng = random.Random(20261202)


def rgb(c: str):
    c = c.lstrip("#")
    return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))


def blob(d, cx, cy, rx, ry, color, n=12, jitter=0.08):
    pts = []
    for i in range(n):
        a = math.tau * i / n
        k = 1.0 + (rng.random() * 2 - 1) * jitter
        pts.append((cx + math.cos(a) * rx * k, cy + math.sin(a) * ry * k))
    d.polygon(pts, fill=rgb(color))


def base() -> Image.Image:
    im = Image.new("RGB", (W, H), rgb(GRASS_D))
    d = ImageDraw.Draw(im)
    # 低对比草地明暗，块面小一点
    for _ in range(160):
        blob(d, rng.randint(0, W), rng.randint(0, H), rng.randint(14, 64), rng.randint(10, 42),
             rng.choice([MOSS_D, GRASS, GRASS_L, MOSS]), 12, 0.14)
    # 低对比草簇
    for _ in range(1100):
        x, y = rng.randint(0, W - 1), rng.randint(0, H - 1)
        c = rng.choice([GRASS_D, GRASS, GRASS_L, GRASS_Y])
        d.line((x, y, x + rng.choice([-2, 2]), y - rng.randint(3, 7)), fill=rgb(c), width=1)
    return im


def path(im):
    d = ImageDraw.Draw(im)
    pts = [(960, 0), (960, 120), (940, 180), (900, 242)]
    for i in range(len(pts) - 1):
        x0, y0 = pts[i]
        x1, y1 = pts[i + 1]
        steps = max(2, int(max(abs(x1 - x0), abs(y1 - y0)) / 10))
        for s in range(steps):
            t = s / steps
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            blob(d, x, y, rng.randint(40, 66), rng.randint(30, 54), rng.choice([DIRT_L, DIRT, DIRT_L]), 10, 0.12)
    for _ in range(80):
        x = rng.randint(850, 1070)
        y = rng.randint(20, 235)
        d.rectangle((x, y, x + rng.randint(2, 6), y + rng.randint(2, 4)), fill=rgb(rng.choice([STONE_M, STONE_D])))


def ruin_block(im, box, broken=True):
    x, y, w, h = box
    d = ImageDraw.Draw(im)
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=rgb(STONE_M))
    # 砖块分层：顶亮、底暗、缝深
    bh = 18
    for by in range(y, y + h, bh):
        row = (by - y) // bh
        base = STONE_M if row % 2 == 0 else STONE
        d.rectangle((x, by, x + w - 1, min(y + h - 1, by + bh - 1)), fill=rgb(base))
        d.line((x, by, x + w - 1, by), fill=rgb(STONE_L), width=1)
        d.line((x, by + bh - 1, x + w - 1, by + bh - 1), fill=rgb(STONE_D), width=1)
        off = 0 if row % 2 == 0 else 18
        for bx in range(x + off, x + w, 36):
            d.line((bx, by, bx, by + bh - 1), fill=rgb(STONE_D), width=1)
    d.rectangle((x, y, x + w - 1, y + 4), fill=rgb(STONE_L))
    d.rectangle((x, y + h - 4, x + w - 1, y + h - 1), fill=rgb(STONE_D))
    if broken:
        for _ in range(4):
            gx = rng.randint(x + 10, x + w - 30)
            gy = rng.choice([y, y + h - 14])
            d.rectangle((gx, gy, gx + rng.randint(8, 24), gy + rng.randint(6, 12)), fill=rgb(GRASS_D))
    for _ in range(8):
        cx = rng.randint(x + 8, x + w - 20)
        cy = rng.randint(y + 10, y + h - 20)
        d.line((cx, cy, cx + rng.randint(8, 30), cy + rng.choice([-3, 2, 5])), fill=rgb(STONE_D), width=1)
    for _ in range(12):
        mx = rng.randint(x, x + w - 8)
        my = rng.randint(y, y + h - 8)
        blob(d, mx, my, rng.randint(4, 12), rng.randint(3, 8), rng.choice([MOSS, MOSS_D]), 8, 0.12)


def tree_cluster(im, cx, cy, r):
    d = ImageDraw.Draw(im)
    d.rectangle((cx - 6, cy + r // 4, cx + 6, cy + r // 2 + 14), fill=rgb(TRUNK))
    d.rectangle((cx - 4, cy + r // 4, cx + 1, cy + r // 2 + 12), fill=rgb(TRUNK_D))
    for _ in range(16):
        blob(d, cx + rng.randint(-r // 2, r // 2), cy + rng.randint(-r // 3, r // 3),
             rng.randint(r // 5, int(r * 0.42)), rng.randint(r // 6, int(r * 0.28)),
             rng.choice([TREE_D, TREE_M, TREE_L]), 10, 0.16)
    # 左上受光边
    d.line((cx - r // 2, cy - r // 4, cx - r // 4, cy - r // 2), fill=rgb(GRASS_Y), width=2)
    d.line((cx - r // 3, cy - r // 3, cx - r // 5, cy - r // 2), fill=rgb(GRASS_L), width=1)


def banner(im, x, y, h=70):
    d = ImageDraw.Draw(im)
    d.line((x, y, x, y + h), fill=rgb(TRUNK), width=3)
    d.rectangle((x + 3, y + 4, x + 24, y + h - 6), fill=rgb(MOSS_D))
    d.rectangle((x + 8, y + 12, x + 19, y + 22), fill=rgb(GOLD))
    d.rectangle((x + 8, y + 30, x + 19, y + 38), fill=rgb(GOLD_L))


def seal(im, x, y, r=16):
    d = ImageDraw.Draw(im)
    d.ellipse((x - r, y - r, x + r, y + r), outline=rgb(GOLD), width=3)
    d.ellipse((x - r + 6, y - r + 6, x + r - 6, y + r - 6), outline=rgb(GOLD_L), width=2)


def board(im):
    x, y, w, h = BOARD
    d = ImageDraw.Draw(im)
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=rgb(DIRT))
    d.rectangle((x, y, x + w - 1, y + h - 1), outline=rgb(MOSS_D), width=1)
    # 中心低细节：低对比泥/草
    for _ in range(30):
        blob(d, x + rng.randint(40, w - 40), y + rng.randint(40, h - 40),
             rng.randint(18, 52), rng.randint(10, 28), rng.choice([DIRT_D, DIRT_L, GRASS_D]), 10, 0.15)


def main():
    im = base()
    path(im)
    # 顶部断门
    ruin_block(im, (330, 70, 330, 100))
    ruin_block(im, (1260, 70, 330, 100))
    ruin_block(im, (790, 60, 42, 170))
    ruin_block(im, (1088, 60, 42, 170))
    ruin_block(im, (832, 42, 110, 36))
    ruin_block(im, (978, 42, 110, 36))
    # 两侧矮墙
    ruin_block(im, (230, 250, 70, 360))
    ruin_block(im, (1620, 250, 70, 360))
    # 树丛（无红橙秋色）
    tree_cluster(im, 190, 500, 120)
    tree_cluster(im, 1730, 500, 120)
    tree_cluster(im, 300, 820, 100)
    tree_cluster(im, 1620, 820, 100)
    # 公司布幡/封条
    banner(im, 800, 66, 74)
    banner(im, 1128, 66, 74)
    seal(im, 1100, 150, 14)
    # 青蓝魔法小点（少量）
    for x, y in ((860, 210), (1040, 200), (930, 225)):
        d = ImageDraw.Draw(im)
        d.rectangle((x, y, x + 3, y + 3), fill=rgb(TEAL))
        d.rectangle((x + 1, y + 1, x + 2, y + 2), fill=rgb(TEAL_L))
    board(im)
    im.save(OUT)
    print(OUT, im.size)


if __name__ == "__main__":
    main()
