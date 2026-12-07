# -*- coding: utf-8 -*-
"""对比原始 64 出图 vs pixel finish：看描边厚度和头顶。"""

from __future__ import annotations

from pathlib import Path
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = str(Path(__file__).resolve().parents[2])
D = os.path.join(ROOT, "docs", "_local")
NAMES = ["knight", "ranger", "mage"]
OUT = os.path.join(D, "outline_head_check.png")


def F(s, b=False):
    return ImageFont.truetype(r"C:\Windows\Fonts\msyhbd.ttc" if b else r"C:\Windows\Fonts\msyh.ttc", s)


def main() -> None:
    scale = 8
    cols = []
    for n in NAMES:
        src = Image.open(os.path.join(D, "units64", f"{n}_0.png")).convert("RGBA")
        fin = Image.open(os.path.join(D, "units64_final", f"{n}.png")).convert("RGBA")
        b = src.getbbox()
        s = src.crop(b)
        # 取头部：上方 40%
        hh = max(8, int(s.height * 0.45))
        cols.append((n, s.crop((0, 0, s.width, hh)), fin.crop((0, 0, fin.width, hh + 4))))

    cw = max(c[1].width for c in cols) * scale + 40
    ch = max(c[1].height for c in cols) * scale + 60
    W = 40 + len(cols) * (cw + 30)
    H = ch * 2 + 140
    sheet = Image.new("RGB", (W, H), (13, 15, 20))
    d = ImageDraw.Draw(sheet)
    d.text((40, 20), "原始（上） vs pixel finish（下）：8× 头部", font=F(22, True), fill=(236, 240, 247))
    for i, (n, orig, fin) in enumerate(cols):
        x = 40 + i * (cw + 30)
        for row, (img, tag) in enumerate(((orig, "orig"), (fin, "finish"))):
            y = 80 + row * (ch + 20)
            big = img.resize((img.width * scale, img.height * scale), Image.NEAREST)
            sheet.paste(big, (x, y), big)
            d.text((x, y + big.height + 2), f"{n} {tag}", font=F(15), fill=(200, 210, 220))
    sheet.save(OUT)
    print(OUT, sheet.size)


if __name__ == "__main__":
    main()
