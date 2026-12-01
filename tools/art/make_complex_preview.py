# -*- coding: utf-8 -*-
"""复杂战斗背景预览：缩放到 1600×900，叠 UI 区 + 棋盘外框（不画格线）。"""

from __future__ import annotations

import argparse
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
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
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--label", default="")
    args = ap.parse_args()

    im = Image.open(args.src).convert("RGB").resize((W, H), Image.Resampling.LANCZOS)
    d = ImageDraw.Draw(im)

    for box, label in [(TOP, "TOP HUD"), (LEFT, "LEFT"), (RIGHT, "RIGHT UI"), (BENCH, "BENCH")]:
        x, y, w, h = box
        ov = Image.new("RGBA", (w, h), (8, 12, 18, 95))
        im.paste(Image.alpha_composite(im.crop((x, y, x + w, y + h)).convert("RGBA"), ov).convert("RGB"), (x, y))
        d.rectangle((x, y, x + w - 1, y + h - 1), outline=(120, 220, 200), width=2)
        d.text((x + 8, y + 6), label, font=F(15, True), fill=(225, 255, 246))

    x, y, w, h = BOARD
    d.rectangle((x, y, x + w - 1, y + h - 1), outline=(255, 230, 120), width=3)
    d.rectangle((0, 0, W, 20), fill=(10, 12, 16))
    d.text((24, H - 38), "Rika 128 separate @1600 · %s · 黄线=board · 青线=UI 区" % args.label,
           font=F(16), fill=(232, 238, 244))

    im.save(args.out)
    print(args.out, im.size)


if __name__ == "__main__":
    main()
