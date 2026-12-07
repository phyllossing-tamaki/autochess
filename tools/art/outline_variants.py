# -*- coding: utf-8 -*-
"""描边方案对比：外扩（现状） / 无描边 / 内侧实色 / 内侧加深。

输出 docs/_local/outline_variants.png（4 单位 × 4 方案，8×）
"""

from __future__ import annotations

from pathlib import Path
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = str(Path(__file__).resolve().parents[2])
D = os.path.join(ROOT, "docs", "_local")
SRC = os.path.join(D, "units64")
NAMES = ["knight", "ranger", "mage", "goblin"]
CANVAS = 64
FOOT_Y = 60
OUTLINE = (24, 24, 38)


def F(s, b=False):
    return ImageFont.truetype(r"C:\Windows\Fonts\msyhbd.ttc" if b else r"C:\Windows\Fonts\msyh.ttc", s)


def prep(im: Image.Image) -> tuple[Image.Image, Image.Image]:
    """返回 (量化后的 RGBA, 二值 alpha 掩码)，均已裁到内容。"""
    crop = im.crop(im.getbbox())
    a = crop.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
    rgb = crop.convert("RGB").quantize(colors=32, method=Image.MEDIANCUT).convert("RGBA")
    rgb.putalpha(a)
    return rgb, a


def variant(rgb: Image.Image, a: Image.Image, mode: str) -> Image.Image:
    if mode == "none":
        return rgb
    if mode == "outer":
        grown = a.filter(ImageFilter.MaxFilter(3))
        ring = Image.new("RGBA", rgb.size, (0, 0, 0, 0))
        ring.paste((*OUTLINE, 255), (0, 0), grown)
        out = Image.new("RGBA", rgb.size, (0, 0, 0, 0))
        out.alpha_composite(ring)
        out.alpha_composite(rgb)
        return out
    er = a.filter(ImageFilter.MinFilter(3))
    edge = Image.fromarray(
        np.where((np.array(a) > 0) & (np.array(er) == 0), 255, 0).astype("uint8")
    )
    out = rgb.copy()
    px = out.load()
    ep = edge.load()
    if mode == "inner":
        for y in range(out.height):
            for x in range(out.width):
                if ep[x, y]:
                    px[x, y] = (*OUTLINE, 255)
    elif mode == "dark":
        arr = np.array(rgb).astype(float)
        lum = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
        mask = np.array(edge) > 0
        k = max(0.0, min(0.5, (float(lum[mask].mean()) - 45.0) / 150.0)) if mask.any() else 0.0
        for y in range(out.height):
            for x in range(out.width):
                if ep[x, y]:
                    r, g, b, _ = px[x, y]
                    px[x, y] = (
                        round(r * (1 - k) + OUTLINE[0] * k),
                        round(g * (1 - k) + OUTLINE[1] * k),
                        round(b * (1 - k) + OUTLINE[2] * k),
                        255,
                    )
    return out


def to_canvas(im: Image.Image) -> Image.Image:
    b = im.getbbox()
    crop = im.crop(b)
    canvas = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    cx = (b[0] + b[2]) / 2
    x = round(CANVAS / 2 - (cx - b[0]))
    y = FOOT_Y - (b[3] - b[1])
    canvas.alpha_composite(crop, (x, y))
    return canvas


def top_rows(im: Image.Image, n: int = 4) -> str:
    b = im.getbbox()
    c = im.crop(b)
    rows = []
    for y in range(min(n, c.height)):
        rows.append(sum(1 for x in range(c.width) if c.getpixel((x, y))[3] > 128))
    return "/".join(map(str, rows))


def main() -> None:
    modes = [("outer", "旧方案·外扩"), ("none", "无描边"), ("dark", "内侧加深（采用）")]
    scale = 8
    tile = CANVAS * scale
    pad = 24
    label_h = 46
    W = pad + len(modes) * (tile + pad)
    H = 70 + len(NAMES) * (tile + label_h + pad)
    sheet = Image.new("RGB", (W, H), (13, 15, 20))
    d = ImageDraw.Draw(sheet)
    d.text((pad, 20), "描边方案对比（8×，64 画布）", font=F(24, True), fill=(236, 240, 247))

    stats = []
    for i, n in enumerate(NAMES):
        src = Image.open(os.path.join(SRC, f"{n}_0.png")).convert("RGBA")
        rgb, a = prep(src)
        y = 70 + i * (tile + label_h + pad)
        for j, (mode, label) in enumerate(modes):
            x = pad + j * (tile + pad)
            fin = to_canvas(variant(rgb, a, mode))
            big = fin.resize((tile, tile), Image.NEAREST)
            sheet.paste(big, (x, y), big)
            d.rectangle((x, y, x + tile, y + tile), outline=(58, 68, 87), width=2)
            if i == 0:
                d.text((x, y - 26), label, font=F(18, True), fill=(127, 208, 255))
            if j == 0:
                d.text((x, y + tile + 6), f"{n}", font=F(18, True), fill=(200, 210, 220))
            stats.append((n, mode, top_rows(fin)))

    sheet.save(os.path.join(D, "outline_variants.png"))
    print("saved", os.path.join(D, "outline_variants.png"), sheet.size)
    print("顶部 4 行不透明像素宽度（越窄越尖）：")
    for s in stats:
        print("  ", *s)


if __name__ == "__main__":
    main()
