# -*- coding: utf-8 -*-
"""单位在两张 960 背景上的可读性：平均亮度对比 + 低对比像素占比。

放置规则与 Godot lineup 一致：内容包围盒中心 x、内容底边 y。
"""

from __future__ import annotations

from pathlib import Path
import os

import numpy as np
from PIL import Image

ROOT = str(Path(__file__).resolve().parents[2])
UNIT_DIR = os.path.join(ROOT, "assets", "sprites", "units", "units64")
CELL = 64
ORIGIN = (224, 121)
NAMES = ["knight", "warrior", "ranger", "rogue", "mage", "priest", "warlock", "paladin",
         "goblin", "skeleton", "wolf", "slime"]
PLACES = [(0, 0), (1, 0), (2, 0), (3, 0), (4, 0), (5, 0), (6, 0), (7, 0),
          (0, 1), (1, 1), (2, 1), (3, 1)]
BGS = {
    "a2_14 原背景": os.path.join(ROOT, "assets", "sprites", "maps", "a2_14_checkpoint_960", "bg_sharp.png"),
    "plate + 64 地砖": os.path.join(ROOT, "assets", "sprites", "maps", "a2_14_checkpoint_960", "bg_plate_tiles.png"),
}


def lum(rgb: np.ndarray) -> np.ndarray:
    return 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]


def main() -> None:
    for label, bg_path in BGS.items():
        bg = np.array(Image.open(bg_path).convert("RGB")).astype(float)
        print(f"\n== {label}")
        print(f"{'unit':9s} {'mean_unit':>9s} {'mean_bg':>8s} {'ratio':>6s} {'low_contrast':>12s}")
        for name, (c, r) in zip(NAMES, PLACES):
            u = Image.open(os.path.join(UNIT_DIR, f"{name}.png")).convert("RGBA")
            arr = np.array(u).astype(float)
            mask = arr[:, :, 3] > 128
            used = u.getbbox()
            cx = ORIGIN[0] + c * CELL + CELL / 2
            foot = ORIGIN[1] + (r + 1) * CELL
            x0 = int(round(cx - (used[0] + used[2]) / 2))
            y0 = int(round(foot - used[3]))
            sub = arr[used[1]:used[3], used[0]:used[2]]
            m = mask[used[1]:used[3], used[0]:used[2]]
            b = bg[y0:y0 + sub.shape[0], x0:x0 + sub.shape[1]]
            lu = lum(sub[:, :, :3])
            lb = lum(b)
            mu, mb = lu[m].mean(), lb[m].mean()
            ratio = (max(mu, mb) + 5) / (min(mu, mb) + 5)
            low = (np.abs(lu - lb) < 12)[m].mean()
            print(f"{name:9s} {mu:9.1f} {mb:8.1f} {ratio:6.2f} {low*100:11.1f}%")


if __name__ == "__main__":
    main()
