# -*- coding: utf-8 -*-
"""a2_14：ASF plate 背景 + 64×64 地砖，合成 960×540 战斗场地。

做法：每格从 plate 裁 64×64，量化到 8 色（保留原图的石材/苔藓变化），再压 1px 石板缝，
所以地砖既和背景同一套颜色，又能看出 64 格。每格 ±2% 明度。

输出：assets/sprites/maps/a2_14_checkpoint_960/bg_plate_tiles.png
"""

from __future__ import annotations

from pathlib import Path
import os
import random

import numpy as np
from PIL import Image, ImageDraw

ROOT = str(Path(__file__).resolve().parents[2])
PLATE = os.path.join(ROOT, "docs", "_local", "map_ab", "asf960_a2_14_checkpoint", "plate.png")
OUT = os.path.join(ROOT, "assets", "sprites", "maps", "a2_14_checkpoint_960", "bg_plate_tiles.png")

CELL = 64
COLS, ROWS = 8, 4
ORIGIN = (224, 121)


def darkest(im: Image.Image) -> tuple[int, int, int]:
    cols = im.getcolors(maxcolors=1 << 20) or [(1, (0, 0, 0))]
    return min((c for _, c in cols), key=lambda c: 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2])


def make_tile(plate: Image.Image, c: int, r: int, seed: int) -> Image.Image:
    rng = random.Random(seed)
    x0, y0 = ORIGIN[0] + c * CELL, ORIGIN[1] + r * CELL
    tile = plate.crop((x0, y0, x0 + CELL, y0 + CELL)).quantize(
        colors=8, method=Image.MEDIANCUT).convert("RGB")
    d = ImageDraw.Draw(tile)
    seam = darkest(tile)

    # 1 条石板缝：横或竖，位置避开正中（免得像棋盘格）
    if rng.random() < 0.65:
        y = rng.choice((18, 22, 41, 45))
        d.line((0, y, CELL - 1, y), fill=seam)
    else:
        x = rng.choice((18, 22, 41, 45))
        d.line((x, 0, x, CELL - 1), fill=seam)

    # 短裂缝
    cx, cy = rng.randint(6, CELL - 12), rng.randint(6, CELL - 12)
    for _ in range(rng.randint(3, 6)):
        d.point((cx, cy), fill=seam)
        cx += rng.choice((1, 1, 0))
        cy += rng.choice((1, 0))

    # 1px 格边：40% 的石缝色，保证 64 格可读但不抢单位
    arr = np.array(tile).astype(float)
    arr[0, :] = arr[0, :] * 0.6 + np.array((90, 82, 65)) * 0.4
    arr[-1, :] = arr[-1, :] * 0.6 + np.array((90, 82, 65)) * 0.4
    arr[:, 0] = arr[:, 0] * 0.6 + np.array((90, 82, 65)) * 0.4
    arr[:, -1] = arr[:, -1] * 0.6 + np.array((90, 82, 65)) * 0.4
    tile = Image.fromarray(np.clip(arr, 0, 255).astype("uint8"), "RGB")

    # 每格 ±2% 明度
    k = 0.98 + 0.04 * ((c * 7 + r * 11) % 5) / 4
    return Image.eval(tile, lambda v, k=k: max(0, min(255, round(v * k))))


def main() -> None:
    plate = Image.open(PLATE).convert("RGB")
    assert plate.size == (960, 540), plate.size
    out = plate.copy()
    for r in range(ROWS):
        for c in range(COLS):
            out.paste(make_tile(plate, c, r, 700 + r * 31 + c * 17),
                      (ORIGIN[0] + c * CELL, ORIGIN[1] + r * CELL))
    out.save(OUT)
    print("saved", OUT, out.size)


if __name__ == "__main__":
    main()
