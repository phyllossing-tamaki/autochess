# -*- coding: utf-8 -*-
"""960 地图 + 128 画布单位 1:1（不降采样）预览。

验证：Rika 128 画布、内容约 60–90px 的单位，直接放在 960/64 格上是否成立。
输出：docs/_local/slice960_128units.png（2× 显示）
"""

from __future__ import annotations

from pathlib import Path
import os

from PIL import Image, ImageDraw

ROOT = str(Path(__file__).resolve().parents[2])
D = os.path.join(ROOT, "docs", "_local")
BG = os.path.join(ROOT, "assets", "sprites", "maps", "a2_14_checkpoint_960", "bg_sharp.png")
OUT = os.path.join(D, "slice960_128units.png")

CELL = 64
ORIGIN = (224, 121)
COLS, ROWS = 8, 4

UNITS = [
    # (path, cell_x, cell_y, footprint, label)
    ("assets/sprites/units/paladin/idle/frame_00.png", 1, 1, 1, "paladin 128"),
    ("assets/sprites/units/hero_sheet2.png", 0, 2, 1, "hero 128"),
    ("assets/sprites/units/monster_golem.png", 5, 1, 1, "golem 128"),
    ("assets/sprites/units/monster_hydra.png", 6, 0, 2, "hydra 256 (Boss 2x2)"),
    ("assets/sprites/units/monster_stone_dragon.png", 3, 2, 2, "dragon 256 (Boss 2x2)"),
]


def load_unit(path: str, frame: bool = False) -> Image.Image:
    im = Image.open(os.path.join(ROOT, path)).convert("RGBA")
    if frame:  # hero_sheet2：4×5 帧，取第一帧
        im = im.crop((0, 0, 128, 128))
    return im


def content_h(im: Image.Image) -> int:
    b = im.getbbox()
    return 0 if b is None else b[3] - b[1]


def main() -> None:
    bg = Image.open(BG).convert("RGB")
    if bg.size != (960, 540):
        raise SystemExit(f"背景需 960x540，实际 {bg.size}")
    im = bg.convert("RGBA")
    d = ImageDraw.Draw(im)

    # 棋盘网格（预览）
    for i in range(COLS + 1):
        d.line((ORIGIN[0] + i * CELL, ORIGIN[1], ORIGIN[0] + i * CELL, ORIGIN[1] + ROWS * CELL),
               fill=(255, 220, 120, 70))
    for j in range(ROWS + 1):
        d.line((ORIGIN[0], ORIGIN[1] + j * CELL, ORIGIN[0] + COLS * CELL, ORIGIN[1] + j * CELL),
               fill=(255, 220, 120, 70))

    print("内容高度:")
    # 先画阴影
    for path, cx, cy, fp, label in UNITS:
        foot_x = ORIGIN[0] + cx * CELL + fp * CELL // 2
        foot_y = ORIGIN[1] + (cy + fp) * CELL - 6
        d.ellipse((foot_x - 18, foot_y - 5, foot_x + 18, foot_y + 5), fill=(0, 0, 0, 90))
    # 再放单位（1:1，不缩放）
    for path, cx, cy, fp, label in UNITS:
        u = load_unit(path, frame=(path.endswith("hero_sheet2.png")))
        h = content_h(u)
        foot_x = ORIGIN[0] + cx * CELL + fp * CELL // 2
        foot_y = ORIGIN[1] + (cy + fp) * CELL - 6
        w, hh = u.size
        im.alpha_composite(u, (int(foot_x - w / 2), int(foot_y - hh)))
        d.text((foot_x - 40, foot_y + 8), label, fill=(255, 255, 255))
        print(f"  {label:22s} canvas={w}x{hh}  content_h={h}  ({h/CELL:.2f} 格)")

    out = im.convert("RGB").resize((1920, 1080), Image.NEAREST)
    out.save(OUT)
    print("saved", OUT)


if __name__ == "__main__":
    main()
