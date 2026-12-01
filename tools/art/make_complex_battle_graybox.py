# -*- coding: utf-8 -*-
"""复杂战斗背景灰盒（128 separate @1600）。

战斗区：
  - 平地，无凸起/侧面/投影。
  - stone：8×4 块 128px 石板，1 块 1 格。
  - soft：草地/泥地，无网格。
战斗区外：
  - 遗迹墙、拱门、树冠、藤蔓、蕨类、碎石、红植；用于提高背景复杂度。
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
TOP = (24, 24, 1552, 88)
LEFT = (24, 136, 176, 740)
RIGHT = (1276, 136, 300, 740)
BENCH = (226, 716, 1024, 160)

rng = random.Random(20261203)

BASE = (146, 152, 140)
BASE_D = (132, 138, 128)
STONE = (198, 192, 178)
STONE_L = (210, 204, 190)
STONE_D = (168, 162, 150)
SEAM = (124, 120, 112)
MOSS = (82, 132, 88)
MOSS_L = (108, 158, 108)
GRASS = (96, 154, 100)
GRASS_D = (70, 122, 80)
MUD = (126, 100, 70)
MUD_D = (102, 80, 56)
RED = (170, 62, 54)
RED_D = (142, 46, 40)
RUIN = (150, 144, 132)
RUIN_D = (118, 112, 102)
TRUNK = (88, 66, 46)
UI_TINT = (54, 66, 82)
UI_HATCH = (34, 44, 58)
UI_LINE = (86, 98, 112)


def F(size: int, bold: bool = False):
    p = r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc"
    return ImageFont.truetype(p, size)


def base(im: Image.Image) -> None:
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, W, H), fill=BASE)
    for i in range(W * H // 60):
        x = (i * 7919) % W
        y = (i * 104729) % H
        d.point((x, y), fill=BASE_D if i % 2 else (158, 164, 152))


def slab_floor(im: Image.Image) -> None:
    d = ImageDraw.Draw(im)
    x0, y0, bw, bh = BOARD
    for r in range(ROWS):
        for c in range(COLS):
            x, y = x0 + c * CELL, y0 + r * CELL
            d.rectangle((x, y, x + CELL - 1, y + CELL - 1), fill=rng.choice([STONE, STONE_L, (194, 188, 174)]))
            d.line((x, y, x + CELL - 1, y), fill=SEAM, width=2)
            d.line((x, y, x, y + CELL - 1), fill=SEAM, width=2)
            for _ in range(3):
                cx, cy = x + rng.randint(14, 100), y + rng.randint(14, 100)
                d.line((cx, cy, cx + rng.randint(6, 22), cy + rng.randint(4, 12)), fill=STONE_D, width=2)
            for _ in range(3):
                mx, my = x + rng.randint(2, 120), y + rng.randint(2, 120)
                d.rectangle((mx, my, mx + rng.randint(2, 6), my + rng.randint(2, 5)), fill=rng.choice([MOSS, MOSS_L]))
    d.rectangle((x0, y0, x0 + bw - 1, y0 + bh - 1), outline=SEAM, width=2)


def soft_floor(im: Image.Image) -> None:
    d = ImageDraw.Draw(im)
    x0, y0, bw, bh = BOARD
    d.rectangle((x0, y0, x0 + bw - 1, y0 + bh - 1), fill=GRASS)
    for _ in range(24):
        px, py = x0 + rng.randint(0, bw - 90), y0 + rng.randint(0, bh - 60)
        d.rectangle((px, py, px + rng.randint(30, 100), py + rng.randint(20, 60)),
                    fill=rng.choice([GRASS_D, MUD, (108, 130, 82)]))
    for _ in range(130):
        gx, gy = x0 + rng.randint(2, bw - 3), y0 + rng.randint(2, bh - 3)
        d.line((gx, gy, gx + rng.choice([-2, 2]), gy - rng.randint(3, 8)), fill=GRASS_D, width=2)
    for _ in range(30):
        px, py = x0 + rng.randint(4, bw - 6), y0 + rng.randint(4, bh - 6)
        d.rectangle((px, py, px + rng.randint(3, 7), py + rng.randint(2, 5)),
                    fill=rng.choice([MUD_D, STONE_D]))


def tree(im: Image.Image, cx: int, cy: int, r: int, tone: tuple[int, int, int]) -> None:
    d = ImageDraw.Draw(im)
    d.rectangle((cx - 8, cy + r // 2, cx + 8, cy + r + 30), fill=TRUNK)
    for _ in range(18):
        px = cx + rng.randint(-r, r // 2)
        py = cy + rng.randint(-r, r // 3)
        rr = rng.randint(r // 3, r // 2)
        d.ellipse((px - rr, py - rr, px + rr, py + rr), fill=rng.choice([tone, (tone[0] + 12, tone[1] + 16, tone[2] + 10), (tone[0] - 14, tone[1] - 12, tone[2] - 10)]))


def ruin_wall(im: Image.Image, x: int, y: int, w: int, h: int) -> None:
    d = ImageDraw.Draw(im)
    d.rectangle((x, y, x + w, y + h), fill=RUIN)
    for bx in range(x, x + w, 42):
        for by in range(y, y + h, 28):
            d.rectangle((bx + 2, by + 2, min(bx + 40, x + w), min(by + 26, y + h)), fill=rng.choice([RUIN, RUIN_D, (138, 132, 120)]))
    # 破损边
    for _ in range(max(2, w // 50)):
        px = x + rng.randint(0, max(1, w - 20))
        d.rectangle((px, y - rng.randint(4, 18), px + rng.randint(8, 24), y + 2), fill=BASE)
    for _ in range(3):
        mx = x + rng.randint(0, max(1, w - 20))
        my = y + rng.randint(0, max(1, h - 10))
        d.rectangle((mx, my, mx + rng.randint(6, 20), my + rng.randint(3, 8)), fill=MOSS)


def arch(im: Image.Image, x: int, y: int, w: int, h: int) -> None:
    d = ImageDraw.Draw(im)
    # 两根柱 + 半圆
    d.rectangle((x, y + 40, x + 28, y + h), fill=RUIN)
    d.rectangle((x + w - 28, y + 40, x + w, y + h), fill=RUIN)
    d.pieslice((x, y, x + w, y + 90), 180, 360, fill=RUIN)
    for px in range(x, x + w, 24):
        d.line((px, y + 46, px, y + h), fill=RUIN_D, width=2)
    d.rectangle((x + 4, y + 44, x + 24, y + h - 6), fill=(138, 132, 120))
    d.rectangle((x + w - 24, y + 44, x + w - 4, y + h - 6), fill=(138, 132, 120))


def fern(im: Image.Image, x: int, y: int, size: int, tone: tuple[int, int, int]) -> None:
    d = ImageDraw.Draw(im)
    for i in range(5):
        ang = -60 + i * 30
        dx = int(size * 0.6 * (i - 2) / 2)
        d.line((x, y, x + dx, y - size), fill=tone, width=3)
        d.line((x + dx // 2, y - size // 2, x + dx // 2 + 10, y - size // 2 - 8), fill=tone, width=2)


def vine(im: Image.Image, x: int, y: int, length: int) -> None:
    d = ImageDraw.Draw(im)
    pts = [(x, y)]
    for i in range(1, 8):
        pts.append((x + rng.randint(-8, 8), y + i * length // 8))
    d.line(pts, fill=MOSS, width=3)


def tint_zone(im: Image.Image, box, alpha: int = 86) -> None:
    x, y, w, h = box
    ov = Image.new("RGBA", (w, h), UI_TINT + (alpha,))
    d = ImageDraw.Draw(ov)
    for i in range(-h, w, 14):
        d.line((i, 0, i + h, h), fill=UI_HATCH + (38,), width=1)
    im.paste(Image.alpha_composite(im.crop((x, y, x + w, y + h)).convert("RGBA"), ov).convert("RGB"), (x, y))
    ImageDraw.Draw(im).rectangle((x, y, x + w - 1, y + h - 1), outline=UI_LINE, width=3)


def surround(im: Image.Image) -> None:
    # 远景树冠（贴边）
    for cx, cy, r, tone in [
        (40, 120, 110, (74, 112, 84)), (120, 0, 90, (68, 104, 80)),
        (1520, 90, 120, (74, 112, 84)), (1420, 0, 90, (68, 104, 80)),
        (30, 760, 100, (74, 112, 84)), (1560, 780, 110, (74, 112, 84)),
    ]:
        tree(im, cx, cy, r, tone)
    # 顶部遗迹墙 + 拱门（在 HUD 后面，仍能露出边缘）
    ruin_wall(im, 320, 40, 420, 110)
    ruin_wall(im, 820, 40, 400, 110)
    arch(im, 700, 20, 130, 150)
    arch(im, 1180, 30, 120, 140)
    # 左右/底部遗迹
    ruin_wall(im, 0, 300, 110, 260)
    ruin_wall(im, 1490, 330, 110, 240)
    ruin_wall(im, 180, 780, 260, 100)
    ruin_wall(im, 1160, 780, 300, 100)
    # 藤蔓/蕨类/红植/碎石，全部在战斗区外
    for x, y, ln in [(300, 120, 80), (980, 120, 90), (1500, 300, 110), (80, 400, 90)]:
        vine(im, x, y, ln)
    for x, y, s in [(180, 690, 50), (1290, 690, 55), (330, 700, 45), (1180, 705, 50)]:
        fern(im, x, y, s, (66, 110, 76))
    for x, y in [(150, 640), (1320, 640), (420, 730), (1100, 735)]:
        for _ in range(10):
            px, py = x + rng.randint(-18, 18), y + rng.randint(-12, 12)
            d = ImageDraw.Draw(im)
            d.rectangle((px, py, px + rng.randint(6, 14), py + rng.randint(4, 9)), fill=rng.choice([RED, RED_D]))
    for _ in range(40):
        x = rng.choice([rng.randint(60, 210), rng.randint(1260, 1540), rng.randint(240, 1250)])
        y = rng.choice([rng.randint(120, 155), rng.randint(672, 715), rng.randint(780, 860)])
        d = ImageDraw.Draw(im)
        r = rng.randint(3, 9)
        d.ellipse((x - r, y - r, x + r, y + r), fill=RUIN_D)


def make(kind: str, ui: bool = True) -> None:
    im = Image.new("RGB", (W, H), BASE)
    base(im)
    surround(im)
    if kind == "stone":
        slab_floor(im)
    else:
        soft_floor(im)
    if ui:
        # UI 区压暗 + 纹理（但仍保留背景复杂度）
        for box in (TOP, LEFT, RIGHT, BENCH):
            tint_zone(im, box)
        path = os.path.join(OUT, "battle_map_128_1600_complex_%s_graybox.png" % kind)
    else:
        path = os.path.join(OUT, "battle_map_128_1600_complex_%s_pure_graybox.png" % kind)
    im.save(path)
    print(path, im.size)


if __name__ == "__main__":
    make("stone")
    make("soft")
    make("stone", ui=False)
    make("soft", ui=False)
