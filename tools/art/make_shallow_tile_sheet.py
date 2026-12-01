# -*- coding: utf-8 -*-
"""从 shallow_layer_test.png 裁出 6 个 96px 地砖，4x 放大成对照表。"""

from __future__ import annotations

import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "docs", "shallow_layer_test.png")
OUT = os.path.join(ROOT, "docs", "shallow_tiles_96_4x.png")

NAMES = ["草", "土", "石", "苔石", "遗迹", "红灌木"]
TILE = 96
SCALE = 4


def F(size: int, bold: bool = False):
    p = r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc"
    return ImageFont.truetype(p, size)


def main() -> None:
    src = Image.open(SRC).convert("RGB")
    tiles = []
    for i in range(6):
        x = 72 + i * 112
        y = 718
        tile = src.crop((x, y, x + TILE, y + TILE))
        tiles.append(tile.resize((TILE * SCALE, TILE * SCALE), Image.Resampling.NEAREST))

    W, H = 1460, 1050
    im = Image.new("RGB", (W, H), (13, 15, 20))
    d = ImageDraw.Draw(im)
    d.text((60, 40), "浅层地砖 96px · 4× 放大", font=F(40, True), fill=(238, 240, 245))
    d.text((62, 96), "草 / 土 / 石 / 苔石 / 遗迹 / 红灌木   ·   仅验证色板与像素密度", font=F(19), fill=(150, 157, 170))
    d.line((60, 140, 1400, 140), fill=(42, 47, 58), width=2)

    for i, (tile, name) in enumerate(zip(tiles, NAMES)):
        col, row = i % 3, i // 3
        x = 60 + col * 460
        y = 180 + row * 400
        im.paste(tile, (x, y))
        d.rectangle((x, y, x + TILE * SCALE - 1, y + TILE * SCALE - 1), outline=(42, 47, 58), width=2)
        d.text((x, y + TILE * SCALE + 8), name, font=F(24, True), fill=(220, 240, 226))

    im.save(OUT)
    print(OUT, im.size)


if __name__ == "__main__":
    main()
