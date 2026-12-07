# -*- coding: utf-8 -*-
"""把 Godot 逐帧截图拼成预览：24 帧 / 1.5s（16fps）。

- 主预览：animated WebP（lossless，毫秒级时长，62/63ms 交替 = 1500ms）
- 兼容：GIF（GIF 时长精度 10ms，只能 60ms/帧 = 1.44s）
- 6×4 对照图 + 2× 局部
"""

from __future__ import annotations

from pathlib import Path
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = str(Path(__file__).resolve().parents[2])
D = os.path.join(ROOT, "docs", "_local", "anim_preview")
SETS = [("a2_14", "a2_14 960 背景"), ("webmap", "网页地图 960")]
N = 24
TOTAL_MS = 1500


def main() -> None:
    font = ImageFont.truetype(r"C:\Windows\Fonts\msyhbd.ttc", 18)
    durations = [TOTAL_MS // N + (1 if i % 2 else 0) for i in range(N)]
    for key, label in SETS:
        files = [os.path.join(D, f"{key}_{i:02d}.png") for i in range(N)]
        ims = [Image.open(f).convert("RGB") for f in files]

        ims[0].save(os.path.join(D, f"{key}_960.webp"), save_all=True, append_images=ims[1:],
                    duration=durations, loop=0, lossless=True, quality=100, method=4)
        ims[0].save(os.path.join(D, f"{key}_960.gif"), save_all=True, append_images=ims[1:],
                    duration=60, loop=0, optimize=False)

        cell_w, cell_h = 480, 270
        cols, rows = 6, 4
        sheet = Image.new("RGB", (cell_w * cols, (cell_h + 24) * rows + 8), (13, 15, 20))
        d = ImageDraw.Draw(sheet)
        for i, im in enumerate(ims):
            x = (i % cols) * cell_w
            y = (i // cols) * (cell_h + 24) + 4
            sheet.paste(im.resize((cell_w, cell_h), Image.NEAREST), (x, y))
            d.text((x + 6, y + cell_h + 2), f"#{i}", font=font, fill=(180, 195, 215))
        sheet.save(os.path.join(D, f"{key}_contact.png"))

        crop = ims[6].crop((300, 150, 740, 320))
        crop.resize((crop.width * 2, crop.height * 2), Image.NEAREST).save(
            os.path.join(D, f"{key}_2x.png"))
        print(key, N, "frames",
              os.path.getsize(os.path.join(D, f"{key}_960.webp")) // 1024, "KB webp",
              os.path.getsize(os.path.join(D, f"{key}_960.gif")) // 1024, "KB gif")


if __name__ == "__main__":
    main()
