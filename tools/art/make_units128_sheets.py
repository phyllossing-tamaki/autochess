# -*- coding: utf-8 -*-
"""生成 4 个 128 单位的对照图 + 960 摆放预览。

输入：docs/_local/units128/{knight,ranger,mage,goblin}_0.png
输出：
  docs/_local/units128_contact.png   4× 放大 + 内容高度标注
  docs/_local/units128_960.png       960 地图 1:1 摆放（2× 显示）
"""

from __future__ import annotations

from pathlib import Path
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = str(Path(__file__).resolve().parents[2])
D = os.path.join(ROOT, "docs", "_local")
U = os.path.join(D, "units128")
BG = os.path.join(ROOT, "assets", "sprites", "maps", "a2_14_checkpoint_960", "bg_sharp.png")

NAMES = ["knight", "ranger", "mage", "goblin"]
CELL = 64
ORIGIN = (224, 121)
PLACES = [(1, 1), (3, 1), (5, 1), (0, 2)]


def F(s, b=False):
    return ImageFont.truetype(r"C:\Windows\Fonts\msyhbd.ttc" if b else r"C:\Windows\Fonts\msyh.ttc", s)


def content(im):
    b = im.getbbox()
    return (b[2] - b[0], b[3] - b[1]) if b else (0, 0)


def contact():
    W, H = 1920, 560
    sheet = Image.new("RGB", (W, H), (13, 15, 20))
    d = ImageDraw.Draw(sheet)
    d.text((40, 24), "960/64 试点单位（128 画布，3× 放大）", font=F(26, True), fill=(236, 240, 247))
    d.text((40, 58), "参考：64 格约等于画面里的黄色方框；内容高度 48–60px 才算合适", font=F(15), fill=(146, 157, 176))
    for i, name in enumerate(NAMES):
        p = os.path.join(U, f"{name}_0.png")
        if not os.path.exists(p):
            continue
        im = Image.open(p).convert("RGBA")
        w, h = content(im)
        big = im.resize((384, 384), Image.NEAREST)
        x = 40 + i * 470
        y = 90
        sheet.paste(big, (x, y), big)
        # 64 格参考框（1:1 时 64px -> 3× 192，画布下半部居中）
        d.rectangle((x + 96, y + 192, x + 96 + 192, y + 192 + 192),
                    outline=(232, 180, 92, 255), width=1)
        d.text((x, y + 400), f"{name}  {w}×{h}px", font=F(18, True), fill=(200, 210, 220))
    sheet.save(os.path.join(D, "units128_contact.png"))


def preview_960():
    bg = Image.open(BG).convert("RGB")
    im = bg.convert("RGBA")
    d = ImageDraw.Draw(im)
    for i in range(9):
        d.line((ORIGIN[0] + i * CELL, ORIGIN[1], ORIGIN[0] + i * CELL, ORIGIN[1] + 4 * CELL),
               fill=(255, 220, 120, 70))
    for j in range(5):
        d.line((ORIGIN[0], ORIGIN[1] + j * CELL, ORIGIN[0] + 8 * CELL, ORIGIN[1] + j * CELL),
               fill=(255, 220, 120, 70))
    for name, (cx, cy) in zip(NAMES, PLACES):
        p = os.path.join(U, f"{name}_0.png")
        if not os.path.exists(p):
            continue
        u = Image.open(p).convert("RGBA")
        w, h = u.size
        fx = ORIGIN[0] + cx * CELL + CELL // 2
        fy = ORIGIN[1] + (cy + 1) * CELL - 6
        d.ellipse((fx - 18, fy - 5, fx + 18, fy + 5), fill=(0, 0, 0, 90))
        im.alpha_composite(u, (int(fx - w / 2), int(fy - h)))
        cw, ch = content(u)
        d.text((fx - 40, fy + 8), f"{name} {ch}px", fill=(255, 255, 255))
    out = im.convert("RGB").resize((1920, 1080), Image.NEAREST)
    out.save(os.path.join(D, "units128_960.png"))


if __name__ == "__main__":
    contact()
    preview_960()
    print("saved units128_contact.png / units128_960.png")
