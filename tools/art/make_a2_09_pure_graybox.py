# -*- coding: utf-8 -*-
"""A2-09 pure：A2-02 灰盒整体右移 120px，使棋盘居中到 448,242。

保留 A2-02 的路径、外围断墙、树、水池和地标；
新布局 LEFT/RIGHT 360，BOARD/BENCH 448,242 / 448,876。
"""

from __future__ import annotations

import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "docs", "battle_map_1920_a2_02_pure_graybox.png")
OUT = os.path.join(ROOT, "docs", "battle_map_1920_a2_09_pure_graybox.png")

W, H = 1920, 1080
SHIFT = 120
GROUND = (74, 74, 80)


def main() -> None:
    src = Image.open(SRC).convert("RGB")
    if src.size != (W, H):
        raise SystemExit(f"需要 1920x1080，实际 {src.size}")
    out = Image.new("RGB", (W, H), GROUND)
    # 只保留右移后还在画布内的部分
    crop_w = W - SHIFT
    out.paste(src.crop((0, 0, crop_w, H)), (SHIFT, 0))
    out.save(OUT)
    print(OUT, out.size, "shift", SHIFT)


if __name__ == "__main__":
    main()
