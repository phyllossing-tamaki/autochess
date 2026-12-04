# -*- coding: utf-8 -*-
"""A2-16 菌菇湿地灰盒：棋盘 448 布局 + 40px 空地，边缘放巨根/菌簇/湿石/远角水池。

真实棋盘：448..1472 / 242..754；空地外扩 40px：408..1512 / 202..794。
所有根/菌/石都在空地之外，不围成墙。
"""

from __future__ import annotations

import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "battle_map_1920_a2_16_fungal_pure_graybox.png")

W, H = 1920, 1080
CLEAR = (408, 202, 1104, 592)

BG = (24, 24, 28)
GROUND = (74, 74, 80)
GROUND_D = (62, 62, 68)
CLEAR_C = (94, 94, 100)
LINE = (112, 112, 118)
PATH = (108, 108, 114)
ROOT = (128, 128, 136)
ROOT_D = (88, 88, 95)
STONE = (118, 118, 126)
TREE = (54, 54, 60)


def rect(d, box, fill, outline=None, width=1):
    x, y, w, h = box
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=fill, outline=outline, width=width)


def main() -> None:
    im = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(im)

    rect(d, (24, 24, 1872, 1032), GROUND)
    rect(d, (24, 24, 1872, 26), GROUND_D)
    rect(d, (24, H - 46, 1872, 22), GROUND_D)

    rect(d, CLEAR, CLEAR_C, LINE, 1)

    # 土路：顶部根拱到空地
    d.polygon([(930, 168), (990, 168), (1004, 204), (916, 204)], fill=PATH)

    # 顶部巨根 / 根拱（全部在 y<202）
    d.polygon([(640, 176), (700, 92), (820, 66), (1000, 74), (1160, 96),
               (1284, 168), (1240, 186), (1100, 150), (900, 152), (760, 172)], fill=ROOT)
    d.polygon([(640, 176), (700, 92), (820, 66), (1000, 74), (1160, 96),
               (1284, 168), (1284, 186), (1160, 116), (1000, 94), (820, 86), (700, 112)],
              fill=ROOT_D)
    d.line((700, 100, 600, 40), fill=ROOT, width=30)
    d.line((1200, 100, 1320, 40), fill=ROOT, width=30)

    # 左右根须
    d.line((390, 260, 260, 420), fill=ROOT, width=40)
    d.line((390, 520, 250, 640), fill=ROOT, width=34)
    d.line((1530, 280, 1650, 430), fill=ROOT, width=40)
    d.line((1530, 540, 1660, 650), fill=ROOT, width=34)

    # 底部根带（断开，不围合）
    d.line((600, 860, 900, 880), fill=ROOT, width=34)
    d.line((1020, 880, 1320, 860), fill=ROOT, width=34)
    d.line((760, 870, 720, 980), fill=ROOT, width=26)
    d.line((1160, 870, 1200, 980), fill=ROOT, width=26)

    # 湿石/岩块
    for x, y, w, h in ((250, 700, 120, 46), (1560, 700, 120, 46),
                       (300, 210, 70, 36), (1550, 210, 70, 36),
                       (900, 980, 100, 36), (1220, 990, 80, 30)):
        d.rectangle((x, y, x + w - 1, y + h - 1), fill=STONE, outline=(150, 150, 158), width=1)

    # 菌簇（灰阶轮廓，尺寸压在空地外）
    for cx, cy in ((520, 150), (560, 140), (1360, 150), (1400, 136),
                   (300, 760), (340, 776), (1600, 760), (1640, 778),
                   (700, 930), (740, 944), (1180, 930), (1220, 946)):
        d.ellipse((cx - 18, cy - 12, cx + 18, cy + 12), fill=ROOT, outline=(150, 150, 158), width=1)
        d.rectangle((cx - 4, cy + 8, cx + 3, cy + 20), fill=ROOT_D)

    # 远角水池
    for box in ((120, 900, 180, 70), (1620, 900, 180, 70)):
        x, y, w, h = box
        d.ellipse((x, y, x + w, y + h), fill=GROUND_D, outline=LINE, width=2)

    # 树冠
    for cx, cy, r in ((150, 190, 78), (1770, 190, 78), (1740, 980, 84)):
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=TREE, outline=(80, 80, 86), width=1)

    im.save(OUT)
    print(OUT, im.size)


if __name__ == "__main__":
    main()
