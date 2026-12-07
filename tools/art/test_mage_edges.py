# -*- coding: utf-8 -*-
"""mage 边缘测试：原图 / 32 色 / 24 色（二值 alpha），8× 放大对比。"""

from __future__ import annotations

from pathlib import Path
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = str(Path(__file__).resolve().parents[2])
SRC = os.path.join(ROOT, "docs", "_local", "units64", "mage_0.png")
OUT = os.path.join(ROOT, "docs", "_local", "mage_edge_test.png")


def F(s, b=False):
    return ImageFont.truetype(r"C:\Windows\Fonts\msyhbd.ttc" if b else r"C:\Windows\Fonts\msyh.ttc", s)


def quant(im, n):
    rgba = im.convert("RGBA")
    a = rgba.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
    rgb = rgba.convert("RGB").quantize(colors=n, method=Image.MEDIANCUT).convert("RGB")
    out = rgb.convert("RGBA")
    out.putalpha(a)
    return out


def main() -> None:
    im = Image.open(SRC).convert("RGBA")
    b = im.getbbox()
    crop = im.crop(b)
    variants = [("原始 62 色", crop), ("32 色", quant(crop, 32)), ("24 色", quant(crop, 24))]

    scale = 10
    cw, ch = crop.size[0] * scale, crop.size[1] * scale
    W = 40 + len(variants) * (cw + 30)
    H = ch + 120
    sheet = Image.new("RGB", (W, H), (13, 15, 20))
    d = ImageDraw.Draw(sheet)
    d.text((40, 24), "mage 边缘对比（10× 放大，二值 alpha）", font=F(24, True), fill=(236, 240, 247))
    for i, (name, v) in enumerate(variants):
        big = v.resize((cw, ch), Image.NEAREST)
        x = 40 + i * (cw + 30)
        y = 80
        sheet.paste(big, (x, y), big)
        d.text((x, y + ch + 8), name, font=F(18), fill=(200, 210, 220))
    sheet.save(OUT)
    print(OUT, sheet.size)


if __name__ == "__main__":
    main()
