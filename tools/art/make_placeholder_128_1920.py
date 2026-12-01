# -*- coding: utf-8 -*-
"""128 格占位地砖 + 1920x1080 占位战斗背景（1px 手绘风，无渐变/抗锯齿）。

输出：
  assets/sprites/maps/placeholder/board_tiles_128.png   512x128（4 变体）
  assets/sprites/maps/placeholder/bg_1920x1080.png      1920x1080，石台 1024x512 @ (328,242)

规则：
  - 只用矩形/像素点，不用平滑渐变；光用 4x4 Bayer 抖动。
  - 石台不烘焙格子（格子由运行时棋盘层绘制）。
  - 色板与 docs/art_decisions.md 一致。
"""

from __future__ import annotations

import os
import random

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "sprites", "maps", "placeholder")

CELL = 128
BOARD = (328, 242, 1024, 512)

# 色板
INK = (10, 12, 16)
WALL = (16, 20, 29)
WALL_L = (24, 29, 41)
MORTAR = (8, 10, 15)
FLOOR = (47, 57, 77)
FLOOR_L = (74, 89, 117)
FLOOR_D = (29, 36, 50)
EDGE = (86, 100, 128)
MOSS = (47, 93, 74)
BRASS = (192, 138, 74)
WARM = (255, 194, 122)
WARM_D = (232, 136, 76)

BAYER4 = [
    [0, 8, 2, 10],
    [12, 4, 14, 6],
    [3, 11, 1, 9],
    [15, 7, 13, 5],
]


def make_tiles() -> Image.Image:
    img = Image.new("RGBA", (CELL * 4, CELL), (0, 0, 0, 0))
    rnd = random.Random(20261202)
    for v in range(4):
        base = FLOOR if v != 1 else (41, 50, 68)
        light = FLOOR_L if v != 1 else (64, 78, 102)
        dark = FLOOR_D
        tile = Image.new("RGBA", (CELL, CELL), (*base, 255))
        d = ImageDraw.Draw(tile)
        # 内侧 1px 斜面：上/左亮，下/右暗
        d.line((0, 0, CELL - 1, 0), fill=(*light, 255))
        d.line((0, 0, 0, CELL - 1), fill=(*light, 255))
        d.line((0, CELL - 1, CELL - 1, CELL - 1), fill=(*dark, 255))
        d.line((CELL - 1, 0, CELL - 1, CELL - 1), fill=(*dark, 255))
        # 石板缝：四角刻痕
        for cx, cy, sx, sy in ((0, 0, 1, 1), (CELL - 1, 0, -1, 1),
                               (0, CELL - 1, 1, -1), (CELL - 1, CELL - 1, -1, -1)):
            d.line((cx, cy, cx + sx * 10, cy), fill=(*MORTAR, 255))
            d.line((cx, cy, cx, cy + sy * 10), fill=(*MORTAR, 255))
        # 噪点
        for _ in range(26):
            x = rnd.randrange(4, CELL - 4)
            y = rnd.randrange(4, CELL - 4)
            c = light if rnd.random() < 0.45 else dark
            d.point((x, y), fill=(*c, 255))
        if v == 2:
            # 裂缝
            x, y = rnd.randrange(30, 60), rnd.randrange(30, 50)
            for i in range(26):
                d.point((x, y), fill=(*MORTAR, 255))
                x += rnd.choice((1, 1, 0))
                y += rnd.choice((1, 1, 0))
        if v == 3:
            # 苔藓块
            for _ in range(60):
                x = rnd.randrange(10, 70)
                y = rnd.randrange(60, 118)
                d.point((x, y), fill=(*MOSS, 255))
        img.paste(tile, (v * CELL, 0))
    return img


def dithered_light(img: Image.Image, cx: int, cy: int, radius: int, color, strength: float) -> None:
    px = img.load()
    w, h = img.size
    for y in range(max(0, cy - radius), min(h, cy + radius)):
        for x in range(max(0, cx - radius), min(w, cx + radius)):
            dx, dy = x - cx, y - cy
            dist2 = dx * dx + dy * dy
            if dist2 > radius * radius:
                continue
            t = 1.0 - (dist2 ** 0.5) / radius
            a = t * t * strength
            if a <= 0.02:
                continue
            threshold = (BAYER4[y % 4][x % 4] + 0.5) / 16.0
            if a < threshold:
                continue
            r, g, b, _ = px[x, y]
            px[x, y] = (
                min(255, int(r + (color[0] - r) * a)),
                min(255, int(g + (color[1] - g) * a)),
                min(255, int(b + (color[2] - b) * a)),
                255,
            )


def make_bg() -> Image.Image:
    W, H = 1920, 1080
    img = Image.new("RGBA", (W, H), (*WALL, 255))
    d = ImageDraw.Draw(img)
    # 砖墙：48 高，砖长 96，隔行错缝
    bh, bw = 48, 96
    for row, y in enumerate(range(0, H, bh)):
        offset = (bw // 2) if row % 2 else 0
        for x in range(-offset, W, bw):
            d.rectangle((x + 1, y + 1, x + bw - 2, y + bh - 2), fill=(*WALL, 255))
            d.line((x, y, x + bw, y), fill=(*MORTAR, 255))
            d.line((x, y, x, y + bh), fill=(*MORTAR, 255))
            if row % 3 == 1 and (x // bw) % 4 == 1:
                d.line((x + 8, y + 6, x + 26, y + 6), fill=(*WALL_L, 255))
    # 石台（平地，不烘焙格子）
    x, y, w, h = BOARD
    d.rectangle((x, y, x + w, y + h), fill=(*FLOOR, 255))
    d.rectangle((x, y, x + w, y + h), outline=(*EDGE, 255), width=2)
    d.rectangle((x + 3, y + 3, x + w - 3, y + h - 3), outline=(*FLOOR_D, 255), width=1)
    # 平台噪声
    rnd = random.Random(77)
    for _ in range(2600):
        px = rnd.randrange(x + 4, x + w - 4)
        py = rnd.randrange(y + 4, y + h - 4)
        c = FLOOR_L if rnd.random() < 0.4 else FLOOR_D
        d.point((px, py), fill=(*c, 255))
    # 暖光（抖动，不画平滑渐变）
    for cx, cy in ((120, 180), (1800, 180), (120, 900), (1800, 900)):
        dithered_light(img, cx, cy, 160, WARM, 0.38)
        dithered_light(img, cx, cy, 80, WARM_D, 0.34)
    # 像素火把
    for tx, ty in ((104, 150), (1784, 150), (104, 870), (1784, 870)):
        d.rectangle((tx - 3, ty + 26, tx + 3, ty + 46), fill=(*BRASS, 255))
        d.rectangle((tx - 7, ty + 22, tx + 7, ty + 28), fill=(*WARM_D, 255))
        # 火焰：宽底 → 窄腰 → 尖，外橙内黄
        d.rectangle((tx - 6, ty + 14, tx + 6, ty + 22), fill=(*WARM_D, 255))
        d.rectangle((tx - 4, ty + 6, tx + 4, ty + 16), fill=(*WARM, 255))
        d.rectangle((tx - 2, ty + 0, tx + 2, ty + 8), fill=(*WARM, 255))
        d.rectangle((tx - 2, ty + 12, tx + 2, ty + 20), fill=(255, 242, 216, 255))
    return img


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    tiles = make_tiles()
    tiles.save(os.path.join(OUT, "board_tiles_128.png"))
    bg = make_bg()
    bg.convert("RGB").save(os.path.join(OUT, "bg_1920x1080.png"))
    print("tiles", tiles.size, "bg", bg.size)
