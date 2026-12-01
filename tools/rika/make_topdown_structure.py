# -*- coding: utf-8 -*-
"""生成 1024x1024 俯视角灰盒结构图，测试 Rika /generate-map 是否能出俯视图。"""

from __future__ import annotations

import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "rika-test", "topdown_structure.png")

W = H = 1024
im = Image.new("RGB", (W, H), (28, 30, 36))
d = ImageDraw.Draw(im)

# 中央草地空地
d.rectangle((180, 180, 844, 844), fill=(74, 78, 70))
# 石路：十字 + 环形
d.rectangle((452, 120, 572, 904), fill=(142, 140, 132))
d.rectangle((120, 452, 904, 572), fill=(142, 140, 132))
d.rectangle((260, 260, 764, 764), outline=(120, 118, 110), width=48)
# 遗迹建筑（俯视 footprint）
for x, y, w, h in [(220, 220, 170, 120), (640, 210, 180, 140),
                   (210, 660, 150, 150), (650, 650, 190, 160)]:
    d.rectangle((x, y, x + w, y + h), fill=(168, 164, 152))
    d.rectangle((x + 20, y + 20, x + w - 20, y + h - 20), fill=(96, 94, 88))
    d.rectangle((x + 36, y + 36, x + w - 36, y + h - 36), fill=(190, 184, 168))
# 水池
d.ellipse((60, 760, 300, 960), fill=(56, 82, 96))
d.ellipse((80, 780, 280, 940), fill=(72, 108, 122))
# 树丛（俯视圆斑）
for cx, cy, r in [(80, 120, 70), (150, 300, 55), (900, 120, 80), (930, 330, 60),
                  (120, 930, 65), (900, 900, 75), (500, 80, 60), (520, 950, 70)]:
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(42, 76, 58))
    d.ellipse((cx - r + 12, cy - r + 12, cx + r - 12, cy + r - 12), fill=(54, 96, 70))
# 96 网格
for x in range(0, W, 96):
    d.line((x, 0, x, H), fill=(40, 42, 48), width=1)
for y in range(0, H, 96):
    d.line((0, y, W, y), fill=(40, 42, 48), width=1)
im.save(OUT)
print(OUT, im.size)
