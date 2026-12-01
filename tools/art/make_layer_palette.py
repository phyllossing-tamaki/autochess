# -*- coding: utf-8 -*-
"""生成浅层/深层色板对照图（docs/layer_palette.png）。"""

from __future__ import annotations

import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "layer_palette.png")

BG = (13, 15, 20)
TEXT = (238, 240, 245)
MUTED = (150, 157, 170)
LINE = (42, 47, 58)

SHALLOW = [
    ("#BFEFFF", "天空/水面"),
    ("#FFE08A", "阳光"),
    ("#7BD88F", "主绿"),
    ("#3FAE6A", "翠绿"),
    ("#1F6B4A", "深叶"),
    ("#E4574C", "异色红"),
    ("#9B7BFF", "异色紫"),
    ("#D9C7A3", "暖石"),
    ("#8A9A8F", "苔藓石"),
    ("#B8865A", "土路"),
]
DEEP = [
    ("#0A090F", "最深"),
    ("#110F19", "夜色"),
    ("#3E3552", "深紫"),
    ("#342C4F", "内衬"),
    ("#2B4170", "钢蓝"),
    ("#35629D", "主蓝"),
    ("#54A6C3", "青蓝"),
    ("#905A3E", "青铜"),
    ("#6C3828", "锈铁"),
    ("#FFC27A", "暖光"),
    ("#E05AA8", "危险/稀有"),
]


def font(size: int, bold: bool = False):
    p = r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc"
    return ImageFont.truetype(p, size)


def main() -> None:
    W, H = 2400, 760
    im = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(im)
    d.text((60, 38), "分层色板 / LAYERED PALETTE", font=font(48, True), fill=TEXT)
    d.text((62, 100), "浅层 1–3：阳光、植被、暖石     |     深层 7+：深紫/深蓝、青铜、火把     |     品红只做危险/稀有",
           font=font(22), fill=MUTED)
    d.line((60, 150, 2340, 150), fill=LINE, width=2)

    def row(y: int, label: str, items):
        d.text((60, y + 34), label, font=font(30, True), fill=TEXT)
        x = 300
        for i, (hex_color, name) in enumerate(items):
            rgb = tuple(int(hex_color[j:j + 2], 16) for j in (1, 3, 5))
            d.rounded_rectangle((x, y, x + 160, y + 160), radius=14, fill=rgb, outline=LINE, width=2)
            d.text((x, y + 172), hex_color, font=font(18, True), fill=TEXT)
            d.text((x, y + 198), name, font=font(17), fill=MUTED)
            x += 180

    row(200, "浅层 1–3", SHALLOW)
    row(470, "深层 7+", DEEP)

    d.text((60, 720), "浅层阴影用 #1F4A3A（深绿），不要纯黑；深层轮廓 #0A090F。",
           font=font(16), fill=MUTED)
    im.save(OUT)
    print(OUT, im.size)


if __name__ == "__main__":
    main()
