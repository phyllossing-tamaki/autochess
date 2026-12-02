# -*- coding: utf-8 -*-
"""A2-05 pure：纯灰阶区域框 + 方块顶/侧两阶（1920×1080）。

按 docs/map_graybox_rule.md，并补充 A2-05 的两点：
1. 视角：参考图的浅俯视（约 15°）。棋盘仍保持平面；**棋盘外的墙/拱/遗迹块**
   用「顶面 + 正面」两阶灰表示体积，让 Rika 画出方块厚度，而不是一条扁带。
2. 构图：去掉上一版导致“管线误读”的底部直横路；门 → 棋盘改成不规则渐收土路；
   棋盘内不再画浅色分区（上一版被读成亮色石地板，压单位对比）。

仍然：只用灰阶、无材质纹理、无小物件、无文字/UI/角色。
"""

from __future__ import annotations

import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "battle_map_1920_a2_05_pure_graybox.png")

W, H = 1920, 1080
BOARD = (328, 242, 1024, 512)

BG = (24, 24, 28)
GROUND = (74, 74, 80)
GROUND_D = (62, 62, 68)
BOARD_C = (94, 94, 100)
LINE = (112, 112, 118)
PATH = (108, 108, 114)
WALL_TOP = (128, 128, 136)
WALL_FRONT = (88, 88, 95)
WATER = (46, 46, 52)
TREE = (54, 54, 60)


def rect(d, box, fill, outline=None, width=1):
    x, y, w, h = box
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=fill, outline=outline, width=width)


def block(d, x, y, w, h, depth=10):
    """顶面 + 正面两阶灰，表达方块体积（仅用于棋盘外）。"""
    rect(d, (x, y, w, h - depth), WALL_TOP)
    rect(d, (x, y + h - depth, w, depth), WALL_FRONT)
    d.rectangle((x, y, x + w - 1, y + h - 1), outline=(150, 150, 158), width=1)


def main() -> None:
    im = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(im)

    # 可走地面
    rect(d, (24, 24, 1872, 1032), GROUND)
    rect(d, (24, 24, 1872, 28), GROUND_D)
    rect(d, (24, H - 50, 1872, 26), GROUND_D)

    # 棋盘：平面，只亮一阶；1px 轮廓
    rect(d, BOARD, BOARD_C, LINE, 1)

    # 门 → 棋盘的土路：不规则渐收（不要直横带，避免被读成管线）
    d.polygon([(930, 150), (982, 150), (1004, 244), (906, 244),
               (900, 214), (914, 196), (906, 176)], fill=PATH)

    # 顶部破拱：立柱 + 断楣，带顶/正面
    block(d, 870, 150, 34, 92, 12)
    block(d, 1016, 150, 34, 92, 12)
    block(d, 884, 126, 152, 34, 12)

    # 两侧断墙 + 底部遗迹残块（顶/正面）
    block(d, 266, 326, 30, 116, 10)
    block(d, 1624, 326, 30, 116, 10)
    block(d, 236, 462, 70, 24, 8)
    block(d, 1614, 462, 70, 24, 8)
    block(d, 286, 812, 96, 30, 10)
    block(d, 1538, 812, 96, 30, 10)
    block(d, 342, 872, 24, 62, 8)
    block(d, 1554, 872, 24, 62, 8)

    # 水池：平面椭圆
    d.ellipse((70, 850, 300, 1020), fill=WATER, outline=LINE, width=1)

    # 树冠：圆斑（Rika 会自己长树干/侧面）
    for cx, cy, r in ((150, 200, 78), (1770, 200, 78), (1750, 950, 96), (1140, 980, 64)):
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=TREE, outline=(80, 80, 86), width=1)

    im.save(OUT)
    print(OUT, im.size)


if __name__ == "__main__":
    main()
