# -*- coding: utf-8 -*-
"""浅层地砖/背景验证图（1600x900）。

不是最终美术，用于验证：
  - 96px 地砖 / 128px 角色在浅层色板下的比例与可读性
  - 草/土/石/苔/遗迹/红灌木 6 种地砖
  - 天空、阳光、植被、遗迹、异色红植被的配比
"""

from __future__ import annotations

import os
import random

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "shallow_layer_test.png")
PALADIN = os.path.join(ROOT, "docs", "rika-test", "paladin_0.png")

W, H = 1600, 900
CELL = 96
BOARD_X, BOARD_Y = 416, 258
COLS, ROWS = 8, 4

INK = (20, 33, 28)
SKY = (191, 239, 255)
SUN = (255, 224, 138)
GREEN_L = (123, 216, 143)
GREEN = (63, 174, 106)
GREEN_M = (79, 191, 122)
GREEN_D = (31, 107, 74)
MOSS = (138, 154, 143)
STONE = (217, 199, 163)
STONE_L = (232, 216, 195)
STONE_D = (184, 155, 114)
DIRT = (184, 134, 90)
DIRT_D = (138, 106, 74)
RED = (228, 87, 76)
RED_D = (200, 52, 43)
RED_L = (244, 120, 100)
WHITE = (255, 242, 216)

rng = random.Random(20261201)


def F(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    p = r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc"
    return ImageFont.truetype(p, size)


def draw_tile(d: ImageDraw.ImageDraw, x: int, y: int, kind: str) -> None:
    """96x96 地砖；用 2–6px 的块面，保证 1x 可读、4x 有细节。"""
    x1, y1 = x + CELL - 1, y + CELL - 1

    if kind in ("grass", "red"):
        d.rectangle((x, y, x1, y1), fill=GREEN_M)
        for _ in range(10):
            px, py = x + rng.randrange(0, 84), y + rng.randrange(0, 84)
            w, h = rng.choice([12, 24]), rng.choice([12, 24])
            d.rectangle((px, py, px + w, py + h), fill=rng.choice([GREEN, (90, 205, 135)]))
        for _ in range(34):
            gx, gy = x + rng.randrange(4, 88), y + rng.randrange(8, 88)
            c = rng.choice([GREEN_L, GREEN_D, (46, 139, 87)])
            d.line((gx, gy, gx + rng.choice([-2, 0, 2]), gy - rng.randrange(4, 10)), fill=c, width=2)
        for _ in range(3):
            fx, fy = x + rng.randrange(12, 80), y + rng.randrange(14, 76)
            fc = rng.choice([SUN, WHITE, RED_L])
            d.rectangle((fx, fy, fx + 6, fy + 6), fill=fc)
            d.rectangle((fx + 2, fy + 2, fx + 4, fy + 4), fill=(255, 255, 255))
        if kind == "red":
            bx, by = x + 24, y + 42
            d.rectangle((bx, by, bx + 50, by + 44), fill=GREEN_D)
            for _ in range(22):
                px, py = x + rng.randrange(22, 70), y + rng.randrange(28, 66)
                d.rectangle((px, py, px + rng.randrange(7, 16), py + rng.randrange(6, 13)),
                            fill=rng.choice([RED, RED_D, RED_L]))
            d.rectangle((x + 20, y + 82, x + 76, y + 90), fill=GREEN_D)
        d.line((x, y1, x1, y1), fill=(46, 139, 87), width=2)
        d.line((x1, y, x1, y1), fill=(46, 139, 87), width=2)
        return

    if kind == "dirt":
        d.rectangle((x, y, x1, y1), fill=DIRT)
        for _ in range(8):
            px, py = x + rng.randrange(0, 84), y + rng.randrange(0, 84)
            d.rectangle((px, py, px + rng.choice([12, 24]), py + rng.choice([8, 16])), fill=(196, 146, 100))
        for _ in range(2):
            ry = y + rng.randrange(18, 70)
            d.line((x + 6, ry, x + 90, ry + rng.choice([-4, 4])), fill=DIRT_D, width=3)
        for _ in range(12):
            px, py = x + rng.randrange(4, 88), y + rng.randrange(4, 88)
            d.rectangle((px, py, px + rng.randrange(3, 7), py + rng.randrange(2, 5)),
                        fill=rng.choice([STONE_D, (138, 106, 74), STONE]))
        for _ in range(3):
            gx = x + rng.randrange(4, 16) if rng.random() < 0.5 else x + rng.randrange(80, 90)
            gy = y + rng.randrange(4, 86)
            d.line((gx, gy, gx, gy - 8), fill=GREEN_D, width=2)
        d.line((x, y1, x1, y1), fill=(120, 86, 58), width=2)
        return

    if kind in ("stone", "moss", "ruin"):
        base = STONE if kind != "moss" else MOSS
        d.rectangle((x, y, x1, y1), fill=base)
        # 2x2 大石砖
        for by in range(2):
            for bx in range(2):
                px, py = x + bx * 48 + 2, y + by * 48 + 2
                d.rectangle((px, py, px + 43, py + 43), fill=STONE)
                d.line((px, py, px + 43, py), fill=STONE_L, width=2)
                d.line((px, py, px, py + 43), fill=STONE_L, width=2)
                d.line((px, py + 43, px + 43, py + 43), fill=STONE_D, width=2)
                d.line((px + 43, py, px + 43, py + 43), fill=STONE_D, width=2)
        # 裂缝
        for _ in range(2):
            cx, cy = x + rng.randrange(10, 74), y + rng.randrange(10, 70)
            d.line((cx, cy, cx + rng.randrange(10, 26), cy + rng.randrange(6, 18)), fill=STONE_D, width=2)
        if kind == "moss":
            for _ in range(9):
                px, py = x + rng.randrange(2, 80), y + rng.randrange(2, 80)
                w, h = rng.randrange(10, 28), rng.randrange(6, 16)
                d.rectangle((px, py, px + w, py + h), fill=rng.choice([GREEN, GREEN_D, (46, 139, 87)]))
        if kind == "ruin":
            d.rectangle((x + 10, y + 10, x1 - 10, y1 - 10), outline=STONE_D, width=2)
            d.line((x + 22, y + 30, x + 74, y + 30), fill=MOSS, width=3)
            d.line((x + 22, y + 44, x + 58, y + 44), fill=STONE_D, width=2)
            d.line((x + 22, y + 58, x + 74, y + 58), fill=STONE_D, width=2)
            for _ in range(4):
                px, py = x + rng.randrange(4, 80), y + rng.randrange(4, 80)
                d.rectangle((px, py, px + rng.randrange(6, 16), py + rng.randrange(4, 10)), fill=GREEN_D)
        return

    d.rectangle((x, y, x1, y1), fill=GREEN_M)


def main() -> None:
    im = Image.new("RGB", (W, H), GREEN)
    d = ImageDraw.Draw(im)

    # 天空：分段 + 抖动
    bands = [
        (0, 90, (191, 239, 255)),
        (90, 170, (168, 230, 245)),
        (170, 250, (200, 242, 232)),
        (250, 330, (216, 246, 224)),
        (330, 430, (232, 246, 216)),
    ]
    for y0, y1, c in bands:
        d.rectangle((0, y0, W, y1), fill=c)
    for y in range(80, 430, 8):
        for x in range(0, W, 8):
            if (x // 8 + y // 8) % 3 == 0:
                d.point((x, y), fill=(255, 255, 255))

    # 太阳
    cx, cy = 250, 120
    for r, c in [(92, (255, 242, 216)), (70, (255, 224, 138)), (48, (255, 246, 210))]:
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=c)
    rays = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rays)
    for a in range(-40, 41, 20):
        rd.polygon([(cx, cy), (W, cy + a * 10), (W, cy + a * 10 + 60)], fill=(255, 224, 138, 16))
    im = Image.alpha_composite(im.convert("RGBA"), rays).convert("RGB")
    d = ImageDraw.Draw(im)

    # 远山
    d.polygon([(0, 430), (0, 360), (180, 300), (360, 380), (560, 320), (760, 390), (980, 330),
               (1200, 380), (1400, 320), (1600, 370), (1600, 430)], fill=(79, 122, 99))
    d.polygon([(0, 430), (0, 395), (220, 350), (460, 410), (720, 360), (980, 410),
               (1240, 365), (1600, 405), (1600, 430)], fill=(46, 90, 74))

    # 树
    def tree(x: int, y: int, w: int, h: int) -> None:
        d.rectangle((x + w // 3, y + h // 2, x + w * 2 // 3, y + h), fill=(90, 62, 42))
        for _ in range(30):
            bx = x + rng.randint(0, w - 18)
            by = y + rng.randint(0, h // 2)
            bw, bh = rng.randint(18, 42), rng.randint(14, 28)
            d.rectangle((bx, by, bx + bw, by + bh), fill=rng.choice([GREEN_D, GREEN, GREEN_L]))
        d.rectangle((x + w // 3, y + h // 2, x + w * 2 // 3, y + h), fill=(90, 62, 42))

    tree(-40, 120, 300, 360)
    tree(1330, 90, 330, 400)
    tree(120, 240, 220, 260)
    tree(1240, 230, 240, 280)

    # 遗迹柱 + 拱门
    for x, y in [(90, 275), (1380, 255)]:
        d.rectangle((x, y, x + 54, y + 170), fill=STONE_D)
        d.rectangle((x + 6, y + 6, x + 48, y + 164), fill=STONE)
        d.rectangle((x - 8, y - 14, x + 62, y + 2), fill=STONE)
        d.rectangle((x - 8, y + 164, x + 62, y + 180), fill=STONE_D)
        for k in range(3):
            d.line((x + 10, y + 40 + k * 36, x + 44, y + 40 + k * 36), fill=MOSS, width=2)
        d.rectangle((x + 10, y + 120, x + 36, y + 150), fill=GREEN_D)

    # 地面
    d.rectangle((0, 430, W, H), fill=GREEN)
    for _ in range(1100):
        x = rng.randint(0, W - 2)
        y = rng.randint(430, H - 2)
        c = rng.choice([GREEN_D, GREEN_L, (46, 139, 87)])
        d.rectangle((x, y, x + rng.randint(2, 8), y + rng.randint(2, 5)), fill=c)
    # 土路
    d.polygon([(0, 760), (260, 730), (430, 660), (520, 642), (640, 642), (520, 700),
               (300, 800), (160, 900), (0, 900)], fill=DIRT)
    for _ in range(140):
        x = rng.randint(0, 640)
        y = rng.randint(650, 895)
        d.rectangle((x, y, x + 4, y + 3), fill=rng.choice([STONE_D, DIRT_D, STONE]))

    # 棋盘平台
    bx, by = BOARD_X, BOARD_Y
    bw, bh = COLS * CELL, ROWS * CELL
    d.rectangle((bx + 10, by + bh, bx + bw + 10, by + bh + 18), fill=(46, 74, 60))
    d.rectangle((bx, by + bh, bx + bw, by + bh + 18), fill=(107, 122, 90))
    d.rectangle((bx, by + bh, bx + bw, by + bh + 4), fill=(159, 178, 134))
    d.rectangle((bx - 6, by - 6, bx + bw + 5, by + bh + 5), fill=STONE_D)
    d.rectangle((bx - 2, by - 2, bx + bw + 1, by + bh + 1), fill=STONE)

    layout = [
        ["grass", "grass", "grass", "moss", "grass", "grass", "red", "grass"],
        ["grass", "stone", "stone", "stone", "grass", "grass", "grass", "grass"],
        ["grass", "stone", "ruin", "stone", "grass", "dirt", "dirt", "grass"],
        ["grass", "grass", "stone", "grass", "grass", "dirt", "grass", "grass"],
    ]
    for r in range(ROWS):
        for c in range(COLS):
            draw_tile(d, bx + c * CELL, by + r * CELL, layout[r][c])

    # 接缝
    for c in range(COLS + 1):
        d.line((bx + c * CELL, by, bx + c * CELL, by + bh), fill=(20, 33, 28), width=1)
    for r in range(ROWS + 1):
        d.line((bx, by + r * CELL, bx + bw, by + r * CELL), fill=(20, 33, 28), width=1)

    # 阳光斑驳
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    for _ in range(30):
        gx = rng.randint(bx - 40, bx + bw)
        gy = rng.randint(by - 20, by + bh)
        rr = rng.randint(14, 42)
        gd.ellipse((gx - rr, gy - rr // 2, gx + rr, gy + rr // 2), fill=(255, 224, 138, 24))
    im = Image.alpha_composite(im.convert("RGBA"), glow).convert("RGB")
    d = ImageDraw.Draw(im)

    # 角色
    if os.path.exists(PALADIN):
        p = Image.open(PALADIN).convert("RGBA")
        foot_x = bx + 1 * CELL + CELL // 2
        foot_y = by + 1 * CELL + 86
        sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        sd = ImageDraw.Draw(sh)
        sd.ellipse((foot_x - 34, foot_y - 10, foot_x + 34, foot_y + 10), fill=(20, 33, 28, 90))
        im = Image.alpha_composite(im.convert("RGBA"), sh)
        im.alpha_composite(p, (foot_x - 64, foot_y - 128))
        d = ImageDraw.Draw(im)

    # 前景草/红灌木
    for x, y, w, h, c in [
        (20, 790, 120, 90, GREEN_D), (1460, 800, 120, 90, GREEN_D),
        (250, 850, 90, 50, GREEN), (1300, 850, 90, 50, GREEN),
    ]:
        for _ in range(12):
            px = x + rng.randint(0, w)
            py = y + rng.randint(0, h)
            d.rectangle((px, py, px + rng.randint(4, 10), py + rng.randint(2, 6)), fill=c)
    for x, y in [(300, 745), (1260, 760)]:
        d.rectangle((x, y + 18, x + 34, y + 42), fill=GREEN_D)
        for _ in range(10):
            px = x + rng.randint(4, 28)
            py = y + rng.randint(10, 30)
            d.rectangle((px, py, px + rng.randint(6, 12), py + rng.randint(4, 8)), fill=rng.choice([RED, RED_D, RED_L]))

    # 标题
    d.rounded_rectangle((40, 36, 620, 132), radius=12, fill=(20, 33, 28))
    d.text((62, 50), "浅层验证 / SHALLOW LAYER TEST", font=F(30, True), fill=WHITE)
    d.text((64, 92), "96px 地砖 · 128px 角色 · 1600×900 · 高饱和 / 植被 / 阳光 / 异色红", font=F(18), fill=(200, 228, 210))

    # 地砖变体条
    d.rounded_rectangle((56, 676, 760, 864), radius=12, fill=(20, 33, 28))
    d.text((72, 686), "96px 地砖变体", font=F(20, True), fill=WHITE)
    names = [("grass", "草"), ("dirt", "土"), ("stone", "石"), ("moss", "苔石"), ("ruin", "遗迹"), ("red", "红灌木")]
    for i, (kind, name) in enumerate(names):
        tx, ty = 72 + i * 112, 718
        tmp = Image.new("RGB", (CELL, CELL), GREEN)
        td = ImageDraw.Draw(tmp)
        draw_tile(td, 0, 0, kind)
        im.paste(tmp, (tx, ty))
        d.rectangle((tx, ty, tx + 95, ty + 95), outline=(42, 64, 52), width=1)
        d.text((tx, ty + 102), name, font=F(18, True), fill=(220, 240, 226))

    # 色板
    d.rounded_rectangle((784, 676, 1544, 864), radius=12, fill=(20, 33, 28))
    d.text((800, 686), "浅层主色", font=F(20, True), fill=WHITE)
    swatches = [("#BFEFFF", "天空"), ("#FFE08A", "阳光"), ("#7BD88F", "主绿"),
                ("#3FAE6A", "翠绿"), ("#D9C7A3", "暖石"), ("#E4574C", "异色红")]
    for i, (hex_color, name) in enumerate(swatches):
        x, y = 800 + i * 122, 720
        rgb = tuple(int(hex_color[j:j + 2], 16) for j in (1, 3, 5))
        d.rectangle((x, y, x + 96, y + 72), fill=rgb, outline=(42, 64, 52), width=1)
        d.text((x, y + 80), hex_color, font=F(15, True), fill=(220, 240, 226))
        d.text((x, y + 100), name, font=F(15), fill=(160, 196, 174))
    d.text((800, 838), "仅用于色板/比例验证，非最终美术", font=F(14), fill=(150, 180, 160))

    im.save(OUT)
    print(OUT, im.size)


if __name__ == "__main__":
    main()
