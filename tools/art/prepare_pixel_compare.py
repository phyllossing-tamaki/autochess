# -*- coding: utf-8 -*-
"""把 2730×1536 的 Rika 背景缩到 1600×900，准备给 pixart 做二次像素化。"""

from __future__ import annotations

import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "docs", "rika-test")

for name in [
    "battle_map_128_1600_0",
    "battle_map_128_1600_pure_0",
    "battle_map_128_1600_flat_stone_0",
    "battle_map_128_1600_flat_soft_0",
    "battle_map_128_1600_complex_stone_0",
    "battle_map_128_1600_complex_soft_0",
    "battle_map_128_1600_complex_stone_pure_0",
]:
    src = os.path.join(SRC, name + ".png")
    if not os.path.exists(src):
        continue
    im = Image.open(src).convert("RGB")
    out = os.path.join(SRC, name + "_scaled.png")
    im.resize((1600, 900), Image.Resampling.LANCZOS).save(out)
    print(out)
