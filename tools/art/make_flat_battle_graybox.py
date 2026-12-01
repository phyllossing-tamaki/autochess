# -*- coding: utf-8 -*-
"""平地战斗区灰盒（128 separate @1600）。

输出：
  docs/battle_map_128_1600_flat_stone_graybox.png
  docs/battle_map_128_1600_flat_soft_graybox.png

规则：
  - 战斗区是平地，无凸起、无侧面、无投影。
  - 石制地面：8×4 块 128px 石板，1 块 = 1 格。
  - 草地/泥地：不烘焙网格。
  - 无 UI 块、无文字。
"""

from __future__ import annotations

import os
import random

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs")

W, H = 1600, 900
BOARD = (226, 158, 1024, 512)
CELL = 128
COLS, ROWS = 8, 4

rng = random.Random(20261202)

BASE = (150, 154, 146)
BASE_D = (138, 142, 134)
STONE = (198, 192, 178)
STONE_L = (210, 204, 190)
STONE_D = (168, 162, 150)
SEAM = (128, 124, 116)
MOSS = (86, 138, 92)
GRASS = (92, 152, 98)
GRASS_D = (70, 120, 80)
MUD = (128, 102, 70)
MUD_D = (104, 82, 58)


def fill_base(im: Image.Image) -> None:
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, W, H), fill=BASE)
    for i in range(W * H // 70):
        x = (i * 7919) % W
        y = (i * 104729) % H
        d.point((x, y), fill=BASE_D if i % 2 else (160, 164, 156))


def stone_floor(im: Image.Image) -> None:
    d = ImageDraw.Draw(im)
    x0, y0, bw, bh = BOARD
    for r in range(ROWS):
        for c in range(COLS):
            x, y = x0 + c * CELL, y0 + r * CELL
            base = rng.choice([STONE, STONE_L, (194, 188, 174), (202, 196, 182)])
            d.rectangle((x, y, x + CELL - 1, y + CELL - 1), fill=base)
            # 石板接缝：1 块 = 1 格
            d.line((x, y, x + CELL - 1, y), fill=SEAM, width=2)
            d.line((x, y, x, y + CELL - 1), fill=SEAM, width=2)
            # 轻微裂纹/苔藓，不破坏格子
            for _ in range(2):
                cx, cy = x + rng.randint(12, 100), y + rng.randint(12, 100)
                d.line((cx, cy, cx + rng.randint(8, 24), cy + rng.randint(4, 14)), fill=STONE_D, width=2)
            for _ in range(2):
                mx, my = x + rng.randint(2, 120), y + rng.randint(2, 120)
                d.rectangle((mx, my, mx + rng.randint(2, 6), my + rng.randint(2, 5)), fill=MOSS)
    # 外框接缝
    d.rectangle((x0, y0, x0 + bw - 1, y0 + bh - 1), outline=SEAM, width=2)


def soft_floor(im: Image.Image) -> None:
    d = ImageDraw.Draw(im)
    x0, y0, bw, bh = BOARD
    d.rectangle((x0, y0, x0 + bw - 1, y0 + bh - 1), fill=GRASS)
    # 大块泥/草斑，无网格
    for _ in range(18):
        px = x0 + rng.randint(0, bw - 80)
        py = y0 + rng.randint(0, bh - 60)
        w, h = rng.randint(30, 90), rng.randint(20, 60)
        d.rectangle((px, py, px + w, py + h), fill=rng.choice([GRASS_D, MUD, (110, 130, 82)]))
    for _ in range(90):
        gx = x0 + rng.randint(2, bw - 3)
        gy = y0 + rng.randint(2, bh - 3)
        d.line((gx, gy, gx + rng.choice([-2, 2]), gy - rng.randint(3, 8)), fill=GRASS_D, width=2)
    for _ in range(24):
        px = x0 + rng.randint(4, bw - 6)
        py = y0 + rng.randint(4, bh - 6)
        d.rectangle((px, py, px + rng.randint(3, 7), py + rng.randint(2, 5)), fill=rng.choice([MUD_D, STONE_D]))


def main() -> None:
    im = Image.new("RGB", (W, H), BASE)
    fill_base(im)
    stone_floor(im)
    stone_path = os.path.join(OUT, "battle_map_128_1600_flat_stone_graybox.png")
    im.save(stone_path)
    print(stone_path, im.size)

    im2 = Image.new("RGB", (W, H), BASE)
    fill_base(im2)
    soft_floor(im2)
    soft_path = os.path.join(OUT, "battle_map_128_1600_flat_soft_graybox.png")
    im2.save(soft_path)
    print(soft_path, im2.size)


if __name__ == "__main__":
    main()
