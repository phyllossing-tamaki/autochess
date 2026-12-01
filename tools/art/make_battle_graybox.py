# -*- coding: utf-8 -*-
"""战斗地图尺寸标注图 + 给 Rika 的干净灰盒。

输出：
  docs/battle_map_layout.png   带尺寸/UI 分区的说明图
  docs/battle_map_graybox.png  给 /generate-map 的灰盒（无文字、低对比 UI 区）
"""

from __future__ import annotations

import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_LAYOUT = os.path.join(ROOT, "docs", "battle_map_layout.png")
OUT_GRAY = os.path.join(ROOT, "docs", "battle_map_graybox.png")

W, H = 1600, 900
M = 24

# 布局：所有矩形为 (x, y, w, h)
TOP = (24, 24, 1552, 168)
LEFT = (24, 216, 152, 644)
BOARD = (200, 240, 768, 384)
RIGHT = (1000, 216, 576, 644)
BENCH = (200, 660, 768, 200)
CLEAR = (160, 200, 840, 460)

BG = (26, 26, 30)
UI_FILL = (32, 32, 36)
UI_LINE = (52, 52, 58)
CLEAR_FILL = (58, 58, 64)
BOARD_TOP = (108, 108, 114)
BOARD_SIDE = (74, 74, 80)
BOARD_LINE = (138, 138, 146)
PROP = (44, 44, 50)
TEXT = (238, 240, 245)
MUTED = (158, 162, 170)

CELL = 96
COLS, ROWS = 8, 4


def F(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    p = r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc"
    return ImageFont.truetype(p, size)


def rect(d, box, fill=None, outline=None, width=1):
    x, y, w, h = box
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=fill, outline=outline, width=width)


def common_scene(d) -> None:
    # 外围可走区域
    rect(d, CLEAR, fill=CLEAR_FILL)
    # 灰盒不画道具；让地图模型在棋盘外自行补植被/遗迹
    # 棋盘平台侧边/阴影
    bx, by, bw, bh = BOARD
    d.rectangle((bx + 12, by + bh, bx + bw + 12, by + bh + 20), fill=(20, 20, 24))
    d.rectangle((bx, by + bh, bx + bw, by + bh + 16), fill=BOARD_SIDE)
    d.rectangle((bx, by + bh, bx + bw, by + bh + 4), fill=(96, 96, 102))
    # 棋盘面
    rect(d, BOARD, fill=BOARD_TOP, outline=BOARD_LINE, width=2)
    for c in range(COLS + 1):
        x = bx + c * CELL
        d.line((x, by, x, by + bh), fill=BOARD_LINE, width=1)
    for r in range(ROWS + 1):
        y = by + r * CELL
        d.line((bx, y, bx + bw, y), fill=BOARD_LINE, width=1)


def make_graybox() -> None:
    im = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(im)
    common_scene(d)

    # UI 区：低对比深块，让模型保持安静
    for box in (TOP, LEFT, RIGHT, BENCH):
        rect(d, box, fill=UI_FILL, outline=UI_LINE, width=2)
    # 备战席 8 个槽位
    bx, by, bw, bh = BENCH
    for i in range(8):
        x = bx + i * 96 + 4
        d.rectangle((x, by + 48, x + 88, by + 184), outline=(60, 60, 66), width=2)
    # 右侧商店 5 个卡位
    rx, ry, rw, rh = RIGHT
    for i in range(5):
        x = rx + 18 + i * 108
        d.rectangle((x, ry + 18, x + 96, ry + 170), outline=(60, 60, 66), width=2)
    # 顶部 HUD 三段
    tx, ty, tw, th = TOP
    d.line((tx + tw // 3, ty + 12, tx + tw // 3, ty + th - 12), fill=(60, 60, 66), width=1)
    d.line((tx + tw * 2 // 3, ty + 12, tx + tw * 2 // 3, ty + th - 12), fill=(60, 60, 66), width=1)

    im.save(OUT_GRAY)
    print(OUT_GRAY, im.size)

    # 给 Rika 的提亮版：保留布局，提高对比，避免大面积纯黑导致生成失败
    bright = im.convert("L").point(lambda v: min(255, int(v * 1.8 + 40)))
    bright_path = os.path.join(ROOT, "docs", "battle_map_graybox_bright.png")
    bright.save(bright_path)
    print(bright_path, bright.size)


def make_layout() -> None:
    im = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(im)
    common_scene(d)

    zones = [
        (TOP, (59, 110, 165), 200, "TOP HUD  1552×168", "回合 / 计时 / 经济 / 对手"),
        (LEFT, (122, 90, 166), 200, "LEFT 152×644", "玩家头像 / 等级 / 血条"),
        (BOARD, (201, 162, 39), 140, "BOARD 8×4 × 96 = 768×384", "战斗棋盘 · 单位 128×128 · 脚底对齐格底"),
        (RIGHT, (62, 142, 90), 200, "RIGHT UI  576×644", "商店 5 卡 / 羁绊 / 装备"),
        (BENCH, (201, 123, 46), 200, "BENCH 768×200", "8 × 96 备战席"),
    ]
    for box, col, alpha, title, sub in zones:
        x, y, w, h = box
        ov = Image.new("RGBA", (w, h), col + (alpha,))
        im.paste(Image.alpha_composite(im.crop((x, y, x + w, y + h)).convert("RGBA"), ov).convert("RGB"), (x, y))
        d.rectangle((x, y, x + w - 1, y + h - 1), outline=col, width=3)
        d.text((x + 14, y + 12), title, font=F(20, True), fill=TEXT)
        d.text((x + 14, y + 40), sub, font=F(14), fill=(230, 236, 242))

    # 安全边距
    d.rectangle((M, M, W - M - 1, H - M - 1), outline=(120, 120, 128), width=1)

    # 底部说明条（不压备战席）
    d.rectangle((0, 860, W, H), fill=(20, 20, 24))
    d.text((24, 868), "1600×900 · SAFE 24 · BOARD 8×4 / 96 · UNIT 128×128 · RIGHT UI 576 · TOP 168 · BENCH 200", font=F(14), fill=MUTED)

    im.save(OUT_LAYOUT)
    print(OUT_LAYOUT, im.size)


if __name__ == "__main__":
    make_graybox()
    make_layout()
