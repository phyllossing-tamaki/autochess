# -*- coding: utf-8 -*-
"""A2 苔藓遗迹入口：3 张构图灰盒（1920×1080）。

输出：
  docs/battle_map_1920_a2_01_gate_graybox.png
  docs/battle_map_1920_a2_02_sidewall_graybox.png
  docs/battle_map_1920_a2_03_ring_graybox.png
  docs/battle_map_1920_a2_candidates.png
"""

from __future__ import annotations

import os
import random

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs")

W, H = 1920, 1080
BOARD = (328, 242, 1024, 512)
BUFFER = 128

BASE = (150, 154, 146)
BASE_D = (142, 146, 138)
BOARD_C = (174, 176, 164)
BOARD_LINE = (120, 124, 116)
PATH = (178, 168, 142)
PATH_D = (164, 154, 130)
RUIN = (102, 106, 98)
RUIN_L = (120, 124, 114)
RUIN_D = (86, 90, 84)
MOSS = (94, 120, 84)
TREE = (72, 100, 70)
TREE_D = (58, 82, 58)
ACCENT = (150, 74, 60)
ACCENT2 = (92, 132, 128)
TEXT = (236, 240, 245)


def F(size: int, bold: bool = False):
    p = r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc"
    return ImageFont.truetype(p, size)


def base(seed: int) -> Image.Image:
    rng = random.Random(seed)
    im = Image.new("RGB", (W, H), BASE)
    d = ImageDraw.Draw(im)
    for i in range(W * H // 100):
        x = (i * 7919) % W
        y = (i * 104729) % H
        d.point((x, y), fill=BASE_D if i % 2 else (158, 162, 152))
    return im


def board(im: Image.Image) -> None:
    x, y, w, h = BOARD
    d = ImageDraw.Draw(im)
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=BOARD_C)
    d.rectangle((x, y, x + w - 1, y + h - 1), outline=BOARD_LINE, width=2)


def blob_poly(d: ImageDraw.ImageDraw, cx: float, cy: float, rx: float, ry: float, color, n: int = 12, rng: random.Random | None = None):
    rng = rng or random
    pts = []
    for i in range(n):
        import math
        a = math.tau * i / n
        k = 0.75 + rng.random() * 0.4
        pts.append((cx + math.cos(a) * rx * k, cy + math.sin(a) * ry * k))
    d.polygon(pts, fill=color)


def path(im: Image.Image, points: list[tuple[int, int]], rng: random.Random) -> None:
    """沿 points 画一条不规则泥路，points 至少 2 个端点。"""
    d = ImageDraw.Draw(im)
    for i in range(len(points) - 1):
        x0, y0 = points[i]
        x1, y1 = points[i + 1]
        steps = max(2, int(max(abs(x1 - x0), abs(y1 - y0)) / 12))
        for s in range(steps):
            t = s / steps
            x = x0 + (x1 - x0) * t
            y = y0 + (y1 - y0) * t
            w = rng.randint(38, 62)
            h = rng.randint(30, 52)
            blob_poly(d, x, y, w, h, PATH if (s // 3) % 2 == 0 else PATH_D, 10, rng)
    # 小石子
    for _ in range(90):
        i = rng.randrange(len(points) - 1)
        t = rng.random()
        x = points[i][0] + (points[i + 1][0] - points[i][0]) * t
        y = points[i][1] + (points[i + 1][1] - points[i][1]) * t
        x += rng.randint(-45, 45)
        y += rng.randint(-40, 40)
        d.rectangle((x, y, x + rng.randint(2, 6), y + rng.randint(2, 5)), fill=(150, 146, 132))


def ruin_block(im: Image.Image, box, rng: random.Random, broken: bool = True) -> None:
    """俯视遗迹块：无侧面/投影，只做平面剪影 + 裂纹。"""
    x, y, w, h = box
    d = ImageDraw.Draw(im)
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=RUIN)
    d.rectangle((x, y, x + w - 1, y + 8), fill=RUIN_L)
    d.rectangle((x, y + h - 8, x + w - 1, y + h - 1), fill=RUIN_D)
    # 破碎缺口
    if broken:
        for _ in range(5):
            gx = rng.randint(x + 10, x + w - 30)
            gy = rng.choice([y, y + h - 12])
            d.rectangle((gx, gy, gx + rng.randint(8, 24), gy + rng.randint(6, 12)), fill=BASE)
    # 砖缝/裂纹
    for _ in range(8):
        cx = rng.randint(x + 8, x + w - 20)
        cy = rng.randint(y + 10, y + h - 20)
        d.line((cx, cy, cx + rng.randint(8, 30), cy + rng.choice([-3, 2, 5])), fill=RUIN_D, width=1)
    # 苔藓
    for _ in range(10):
        mx = rng.randint(x, x + w - 8)
        my = rng.randint(y, y + h - 8)
        blob_poly(d, mx, my, rng.randint(4, 12), rng.randint(3, 8), MOSS, 8, rng)


def tree_cluster(im: Image.Image, cx: int, cy: int, r: int, rng: random.Random) -> None:
    d = ImageDraw.Draw(im)
    for _ in range(5):
        blob_poly(d, cx + rng.randint(-r // 2, r // 2), cy + rng.randint(-r // 3, r // 3),
                  rng.randint(r // 2, r), rng.randint(r // 3, r // 2), TREE if rng.random() < 0.6 else TREE_D, 10, rng)
    d.rectangle((cx - 6, cy + r // 3, cx + 6, cy + r // 2 + 14), fill=(96, 78, 58))


def banner(im: Image.Image, x: int, y: int, h: int = 56, color=ACCENT) -> None:
    d = ImageDraw.Draw(im)
    d.line((x, y, x, y + h), fill=(70, 62, 52), width=3)
    d.rectangle((x + 3, y + 4, x + 22, y + h - 6), fill=color)
    d.rectangle((x + 7, y + 10, x + 18, y + h - 14), fill=(120, 50, 42))


def seal(im: Image.Image, x: int, y: int, r: int = 16) -> None:
    d = ImageDraw.Draw(im)
    d.ellipse((x - r, y - r, x + r, y + r), outline=ACCENT, width=4)
    d.ellipse((x - r + 6, y - r + 6, x + r - 6, y + r - 6), outline=ACCENT, width=2)


def variant_gate(rng: random.Random) -> Image.Image:
    im = base(11)
    path(im, [(960, 0), (960, 150), (900, 242)], rng)
    # 顶部断门：两侧墙体 + 门柱 + 断裂门楣（中间给路）
    ruin_block(im, (330, 70, 330, 100), rng)
    ruin_block(im, (1260, 70, 330, 100), rng)
    ruin_block(im, (790, 60, 42, 170), rng)
    ruin_block(im, (1088, 60, 42, 170), rng)
    ruin_block(im, (832, 42, 110, 36), rng)
    ruin_block(im, (978, 42, 110, 36), rng)
    ruin_block(im, (230, 250, 70, 360), rng)
    ruin_block(im, (1620, 250, 70, 360), rng)
    tree_cluster(im, 190, 500, 120, rng)
    tree_cluster(im, 1730, 500, 120, rng)
    tree_cluster(im, 300, 820, 100, rng)
    tree_cluster(im, 1620, 820, 100, rng)
    banner(im, 800, 66, 74)
    banner(im, 1128, 66, 74, ACCENT2)
    board(im)
    return im


def variant_sidewall(rng: random.Random) -> Image.Image:
    im = base(22)
    path(im, [(0, 430), (180, 420), (328, 430)], rng)
    ruin_block(im, (0, 80, 230, 300), rng)
    ruin_block(im, (0, 380, 180, 90), rng)
    ruin_block(im, (0, 560, 230, 260), rng)
    ruin_block(im, (150, 300, 60, 80), rng)
    ruin_block(im, (150, 470, 60, 90), rng)
    ruin_block(im, (150, 365, 80, 24), rng)  # 断裂门楣
    ruin_block(im, (240, 380, 18, 26), rng)
    ruin_block(im, (1240, 80, 300, 100), rng)
    ruin_block(im, (1600, 300, 80, 420), rng)
    tree_cluster(im, 1800, 160, 100, rng)
    tree_cluster(im, 1740, 760, 120, rng)
    tree_cluster(im, 500, 900, 100, rng)
    tree_cluster(im, 1200, 900, 100, rng)
    seal(im, 80, 360, 18)
    banner(im, 280, 330, 58)
    board(im)
    return im


def variant_ring(rng: random.Random) -> Image.Image:
    im = base(33)
    path(im, [(960, 1080), (960, 900), (960, 800)], rng)
    # 环形断墙：四边各留缺口
    ruin_block(im, (420, 100, 320, 80), rng)
    ruin_block(im, (1180, 100, 320, 80), rng)
    ruin_block(im, (130, 330, 80, 300), rng)
    ruin_block(im, (1710, 330, 80, 300), rng)
    ruin_block(im, (420, 900, 300, 70), rng)
    ruin_block(im, (1200, 900, 300, 70), rng)
    # 角落柱基
    for x, y in ((300, 220), (1560, 220), (300, 820), (1560, 820)):
        blob_poly(ImageDraw.Draw(im), x, y, 30, 30, RUIN_L, 10, rng)
    tree_cluster(im, 250, 80, 100, rng)
    tree_cluster(im, 1670, 80, 100, rng)
    tree_cluster(im, 220, 700, 90, rng)
    tree_cluster(im, 1700, 700, 90, rng)
    banner(im, 900, 150, 70)
    banner(im, 980, 150, 70, ACCENT2)
    seal(im, 1380, 170, 16)
    board(im)
    return im


def contact_sheet(paths: list[str], labels: list[str]) -> None:
    out = Image.new("RGB", (1920, 560), (18, 20, 24))
    d = ImageDraw.Draw(out)
    for i, (p, label) in enumerate(zip(paths, labels)):
        im = Image.open(p).convert("RGB").resize((640, 360), Image.Resampling.LANCZOS)
        x = i * 640
        out.paste(im, (x, 60))
        d.rectangle((x, 60, x + 639, 419), outline=(90, 100, 112), width=1)
        d.rectangle((x, 0, x + 640, 56), fill=(12, 14, 18))
        d.text((x + 12, 8), label, font=F(18, True), fill=TEXT)
    out.save(os.path.join(OUT, "battle_map_1920_a2_candidates.png"))
    print("candidates", out.size)


def main() -> None:
    variants = [
        (variant_gate, "battle_map_1920_a2_01_gate_graybox.png", "A2-01 正面遗迹门"),
        (variant_sidewall, "battle_map_1920_a2_02_sidewall_graybox.png", "A2-02 侧向遗迹墙"),
        (variant_ring, "battle_map_1920_a2_03_ring_graybox.png", "A2-03 环形遗迹庭院"),
    ]
    paths = []
    labels = []
    for fn, name, label in variants:
        im = fn(random.Random(name))
        p = os.path.join(OUT, name)
        im.save(p)
        paths.append(p)
        labels.append(label)
        print(p, im.size)
    contact_sheet(paths, labels)


if __name__ == "__main__":
    main()
