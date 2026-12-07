# -*- coding: utf-8 -*-
"""960 地图 + 128 画布（内容 ~53）单位 1:1 预览（v2）。

对比：
- mage_128_web：128 画布，内容 32×53 → 放 64 格应该刚好
- paladin_64_rika / knight_64_rika_fit：64 画布，内容 ~52
- golem 128：内容 77（偏大，1.2 格）
- hydra 256：Boss 2×2

输出：docs/_local/slice960_128units_v2.png（2× 显示）
"""

from __future__ import annotations

from pathlib import Path
import os

from PIL import Image, ImageDraw

ROOT = str(Path(__file__).resolve().parents[2])
D = os.path.join(ROOT, "docs", "_local")
BG = os.path.join(ROOT, "assets", "sprites", "maps", "a2_14_checkpoint_960", "bg_sharp.png")
OUT = os.path.join(D, "slice960_128units_v2.png")

CELL = 64
ORIGIN = (224, 121)
COLS, ROWS = 8, 4

UNITS = [
    ("assets/sprites/units/mage_128_web.png", 1, 1, 1, "mage 128 (content 53)"),
    ("assets/sprites/units/paladin_64_rika.png", 3, 1, 1, "paladin 64 (52)"),
    ("assets/sprites/units/knight_64_rika_fit.png", 5, 1, 1, "knight 64 (52)"),
    ("assets/sprites/units/monster_golem.png", 0, 2, 1, "golem 128 (77)"),
    ("assets/sprites/units/monster_hydra.png", 6, 0, 2, "hydra 256 Boss"),
]


def main() -> None:
    bg = Image.open(BG).convert("RGB")
    if bg.size != (960, 540):
        raise SystemExit(f"背景需 960x540，实际 {bg.size}")
    im = bg.convert("RGBA")
    d = ImageDraw.Draw(im)

    for i in range(COLS + 1):
        d.line((ORIGIN[0] + i * CELL, ORIGIN[1], ORIGIN[0] + i * CELL, ORIGIN[1] + ROWS * CELL),
               fill=(255, 220, 120, 70))
    for j in range(ROWS + 1):
        d.line((ORIGIN[0], ORIGIN[1] + j * CELL, ORIGIN[0] + COLS * CELL, ORIGIN[1] + j * CELL),
               fill=(255, 220, 120, 70))

    # 阴影
    for path, cx, cy, fp, label in UNITS:
        fx = ORIGIN[0] + cx * CELL + fp * CELL // 2
        fy = ORIGIN[1] + (cy + fp) * CELL - 6
        d.ellipse((fx - 18, fy - 5, fx + 18, fy + 5), fill=(0, 0, 0, 90))

    print("内容高度:")
    for path, cx, cy, fp, label in UNITS:
        u = Image.open(os.path.join(ROOT, path)).convert("RGBA")
        b = u.getbbox()
        ch = (b[3] - b[1]) if b else 0
        fx = ORIGIN[0] + cx * CELL + fp * CELL // 2
        fy = ORIGIN[1] + (cy + fp) * CELL - 6
        w, h = u.size
        im.alpha_composite(u, (int(fx - w / 2), int(fy - h)))
        d.text((fx - 56, fy + 8), f"{label} {ch}px", fill=(255, 255, 255))
        print(f"  {label:26s} canvas={w}x{h} content_h={ch} ({ch/CELL:.2f} 格)")

    out = im.convert("RGB").resize((1920, 1080), Image.NEAREST)
    out.save(OUT)
    print("saved", OUT)


if __name__ == "__main__":
    main()
