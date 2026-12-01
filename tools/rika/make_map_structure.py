# -*- coding: utf-8 -*-
"""生成一张 960x540 的灰盒结构图，给 Rika /generate-map 用。"""

from __future__ import annotations

import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "rika-test", "shallow_map_structure.png")

W, H = 960, 540
im = Image.new("RGB", (W, H), (26, 26, 30))
d = ImageDraw.Draw(im)
# 地面
d.rectangle((0, 430, W, H), fill=(110, 110, 116))
# 平台
for x, y, w, h in [(150, 340, 210, 24), (440, 300, 180, 24), (700, 360, 160, 24)]:
    d.rectangle((x, y, x + w, y + h), fill=(150, 150, 158))
# 左侧墙
d.rectangle((0, 200, 34, 430), fill=(92, 92, 98))
# 简单网格（4px）
for x in range(0, W, 96):
    d.line((x, 0, x, H), fill=(40, 40, 46), width=1)
for y in range(0, H, 96):
    d.line((0, y, W, y), fill=(40, 40, 46), width=1)
im.save(OUT)
print(OUT, im.size)
