# -*- coding: utf-8 -*-
"""生成一个简单的 128x128 药水参考图，用于测试 /generate-item 是否需要参考图。"""

from __future__ import annotations

import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "rika-test", "item_ref_potion.png")

im = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
# 瓶身
d.rectangle((42, 54, 86, 112), fill=(200, 52, 43, 255))
d.rectangle((46, 58, 82, 108), fill=(228, 87, 76, 255))
d.rectangle((50, 62, 62, 104), fill=(244, 120, 100, 255))
# 瓶颈/瓶口
d.rectangle((54, 38, 74, 54), fill=(180, 160, 120, 255))
d.rectangle((52, 34, 76, 40), fill=(217, 199, 163, 255))
d.rectangle((56, 28, 72, 34), fill=(138, 106, 74, 255))
# 高光
d.rectangle((50, 64, 54, 92), fill=(255, 242, 216, 200))
# 底部阴影
d.rectangle((42, 108, 86, 114), fill=(150, 40, 34, 255))
im.save(OUT)
print(OUT)
