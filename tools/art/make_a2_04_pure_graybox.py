# -*- coding: utf-8 -*-
"""A2-04 pure：纯灰阶区域框（1920×1080）。

按 docs/map_graybox_rule.md：
- 只用灰阶，不用材质色；
- 只画区域/路径/墙体/水面/树冠的平面轮廓；
- 不画草/泥/石纹理，不画碎石/苔藓/高光/投影/侧面；
- 棋盘是平面区域，不加网格线、不加平台感。

相对 A2-02 的改动：
1. 顶部破拱整体下移，避开 TOP HUD（y=24..120）；
2. 棋盘内加 3 块低对比灰阶区域，避免中心“一大块空”；
3. 路径贯通上下（门 → 棋盘 → 底部），让画面读成“路线 + 地标”而不是“孤立方块”。
"""

from __future__ import annotations

import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "battle_map_1920_a2_04_pure_graybox.png")

W, H = 1920, 1080
BOARD = (328, 242, 1024, 512)

BG = (24, 24, 28)
GROUND = (74, 74, 80)
GROUND_D = (62, 62, 68)
BOARD_C = (94, 94, 100)
BOARD_PATCH_A = (86, 86, 92)
BOARD_PATCH_B = (100, 100, 106)
LINE = (112, 112, 118)
PATH = (112, 112, 118)
WALL = (124, 124, 132)
WALL_D = (96, 96, 104)
WATER = (46, 46, 52)
TREE = (54, 54, 60)


def rect(d, box, fill, outline=None, width=1):
    x, y, w, h = box
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=fill, outline=outline, width=width)


def main() -> None:
    im = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(im)

    # 可走地面（整块纯灰，无边界感）
    rect(d, (24, 24, 1872, 1032), GROUND)
    rect(d, (24, 24, 1872, 30), GROUND_D)
    rect(d, (24, H - 54, 1872, 30), GROUND_D)

    # 棋盘/清理区：平面，只亮一阶；1px 轮廓，不做台子边
    rect(d, BOARD, BOARD_C, LINE, 1)

    # 棋盘内低对比灰阶区域（只交代明度分布，不指定材质）
    d.polygon([(416, 300), (720, 300), (660, 520), (430, 470)], fill=BOARD_PATCH_A)
    d.polygon([(900, 470), (1200, 440), (1260, 620), (940, 660)], fill=BOARD_PATCH_B)
    d.polygon([(1040, 320), (1240, 300), (1280, 400), (1080, 430)], fill=BOARD_PATCH_A)
    d.polygon([(600, 620), (840, 650), (780, 730), (580, 700)], fill=BOARD_PATCH_A)

    # 路径：顶部入口 → 棋盘 → 底部；底部一条横路
    rect(d, (938, 128, 44, 114), PATH)
    rect(d, (938, 754, 44, 302), PATH)
    rect(d, (340, 806, 1000, 36), PATH)

    # 顶部破拱：整体在 y=128 以下，避开 TOP HUD
    rect(d, (874, 148, 34, 88), WALL)
    rect(d, (1012, 148, 34, 88), WALL)
    rect(d, (888, 128, 144, 22), WALL)
    rect(d, (904, 168, 112, 14), WALL_D)

    # 两侧断续矮墙 + 底部遗迹碎片
    for x, y, w, h in ((272, 330, 24, 110), (1624, 330, 24, 110),
                       (272, 470, 78, 16), (1598, 470, 78, 16),
                       (300, 820, 96, 20), (1524, 820, 96, 20),
                       (330, 880, 20, 58), (1600, 880, 20, 58)):
        rect(d, (x, y, w, h), WALL)

    # 水池：纯灰平面椭圆
    d.ellipse((70, 850, 300, 1020), fill=WATER, outline=LINE, width=1)

    # 树冠：纯灰圆斑，不做树干/纹理
    for cx, cy, r in ((150, 200, 78), (1770, 200, 78), (1760, 960, 96), (1140, 980, 64)):
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=TREE, outline=(78, 78, 84), width=1)

    im.save(OUT)
    print(OUT, im.size)


if __name__ == "__main__":
    main()
