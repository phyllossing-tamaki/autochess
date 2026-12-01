# -*- coding: utf-8 -*-
"""把 Rika 战斗背景缩到 1600×900，叠 8×4 棋盘网格和 UI 分区，检查对位。"""

from __future__ import annotations

import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "docs", "rika-test", "battle_map_128_1600_0.png")
OUT = os.path.join(ROOT, "docs", "rika-test", "battle_map_128_1600_preview.png")

W, H = 1600, 900
BOARD = (226, 158, 1024, 512)
TOP = (24, 24, 1552, 88)
LEFT = (24, 136, 176, 740)
RIGHT = (1276, 136, 300, 740)
BENCH = (226, 716, 1024, 160)


def F(size: int, bold: bool = False):
    p = r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc"
    return ImageFont.truetype(p, size)


def main() -> None:
    im = Image.open(SRC).convert("RGB").resize((W, H), Image.Resampling.LANCZOS)
    d = ImageDraw.Draw(im)

    # UI 区：压暗 + 边框
    for box, label in [(TOP, "TOP HUD"), (LEFT, "LEFT"), (RIGHT, "RIGHT UI"), (BENCH, "BENCH")]:
        x, y, w, h = box
        ov = Image.new("RGBA", (w, h), (10, 14, 18, 90))
        im.paste(Image.alpha_composite(im.crop((x, y, x + w, y + h)).convert("RGBA"), ov).convert("RGB"), (x, y))
        d.rectangle((x, y, x + w - 1, y + h - 1), outline=(120, 220, 200, 255), width=2)
        d.text((x + 8, y + 6), label, font=F(16, True), fill=(220, 255, 245))

    # 棋盘网格
    x, y, w, h = BOARD
    d.rectangle((x, y, x + w - 1, y + h - 1), outline=(255, 230, 120), width=3)
    for c in range(9):
        d.line((x + c * 128, y, x + c * 128, y + h), fill=(255, 230, 120, 120), width=2)
    for r in range(5):
        d.line((x, y + r * 128, x + w, y + r * 128), fill=(255, 230, 120, 120), width=2)

    # 标题
    d.rectangle((0, 0, W, 20), fill=(10, 12, 16))
    d.text((24, H - 40), "Rika 128 separate @1600 · 背景缩放到 1600×900 · 黄线=8×4 棋盘 · 青线=UI 区",
           font=F(16), fill=(235, 240, 245))

    im.save(OUT)
    print(OUT, im.size)


if __name__ == "__main__":
    main()
