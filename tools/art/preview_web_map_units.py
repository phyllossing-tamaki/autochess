# -*- coding: utf-8 -*-
"""把 12 个单位放到网页生成的 960 地图上，并算剪影边缘对比。"""

from __future__ import annotations

from pathlib import Path
import os

import numpy as np
from PIL import Image, ImageFilter

ROOT = str(Path(__file__).resolve().parents[2])
BG = os.path.join(ROOT, "docs", "_local", "rika_web", "map_web_960.png")
OUT = os.path.join(ROOT, "docs", "_local", "rika_web", "map_web_960_units.png")
UNIT = os.path.join(ROOT, "assets", "sprites", "units", "units64")
CELL = 64
ORIGIN = (224, 121)
NAMES = ["knight", "warrior", "ranger", "rogue", "mage", "priest", "warlock", "paladin",
         "goblin", "skeleton", "wolf", "slime"]
PLACES = [(0, 0), (1, 0), (2, 0), (3, 0), (4, 0), (5, 0), (6, 0), (7, 0),
          (0, 1), (1, 1), (2, 1), (3, 1)]


def lum(a: np.ndarray) -> np.ndarray:
    return 0.299 * a[:, :, 0] + 0.587 * a[:, :, 1] + 0.114 * a[:, :, 2]


def main() -> None:
    bg = Image.open(BG).convert("RGBA")
    arr = np.array(bg.convert("RGB")).astype(float)
    print(f"{'unit':9s} ring_mean low<12")
    for name, (c, r) in zip(NAMES, PLACES):
        u = Image.open(os.path.join(UNIT, f"{name}.png")).convert("RGBA")
        a = np.array(u).astype(float)
        used = u.getbbox()
        mask = a[:, :, 3] > 128
        er = np.array(Image.fromarray((mask * 255).astype("uint8")).filter(ImageFilter.MinFilter(3))) > 0
        ring = mask & ~er
        cx = ORIGIN[0] + c * CELL + CELL / 2
        foot = ORIGIN[1] + (r + 1) * CELL
        x0 = int(round(cx - (used[0] + used[2]) / 2))
        y0 = int(round(foot - used[3]))
        sub = a[used[1]:used[3], used[0]:used[2]]
        m = mask[used[1]:used[3], used[0]:used[2]]
        rg = ring[used[1]:used[3], used[0]:used[2]]
        b = arr[y0:y0 + sub.shape[0], x0:x0 + sub.shape[1]]
        d = np.abs(lum(sub[:, :, :3]) - lum(b))[rg]
        print(f"{name:9s} {d.mean():8.1f} {100 * (d < 12).mean():6.1f}%")
        bg.alpha_composite(u.crop(used), (x0, y0))

    bg.convert("RGB").save(OUT)
    print("saved", OUT)


if __name__ == "__main__":
    main()
