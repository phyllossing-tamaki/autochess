# -*- coding: utf-8 -*-
"""把 Godot 逐帧截图拼成 GIF + 4×2 对照图。"""

from __future__ import annotations

import os

from PIL import Image, ImageDraw, ImageFont

ROOT = r"D:\download\迷宫探索有限公司"
D = os.path.join(ROOT, "docs", "_local", "anim_preview")
SETS = [("a2_14", "a2_14 960 背景"), ("webmap", "网页地图 960")]


def main() -> None:
    font = ImageFont.truetype(r"C:\Windows\Fonts\msyhbd.ttc", 18)
    for key, label in SETS:
        files = [os.path.join(D, f"{key}_{i:02d}.png") for i in range(8)]
        ims = [Image.open(f).convert("RGB") for f in files]

        gif = [im.resize((480, 270), Image.NEAREST) for im in ims]
        gif[0].save(os.path.join(D, f"{key}.gif"), save_all=True, append_images=gif[1:],
                    duration=166, loop=0, optimize=False)

        cell_w, cell_h = 480, 270
        sheet = Image.new("RGB", (cell_w * 4, (cell_h + 24) * 2 + 8), (13, 15, 20))
        d = ImageDraw.Draw(sheet)
        for i, im in enumerate(ims):
            x = (i % 4) * cell_w
            y = (i // 4) * (cell_h + 24) + 4
            sheet.paste(im.resize((cell_w, cell_h), Image.NEAREST), (x, y))
            d.text((x + 6, y + cell_h + 2), f"#{i}", font=font, fill=(180, 195, 215))
        sheet.save(os.path.join(D, f"{key}_contact.png"))
        print(key, "ok")


if __name__ == "__main__":
    main()
