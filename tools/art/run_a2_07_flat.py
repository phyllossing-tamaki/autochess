# -*- coding: utf-8 -*-
"""A2-07：无描边 / 平涂色块 / 少色阶测试。

目标：让 Rika 用色块和明度差分离物体，不靠 1px 描边；
后处理压到 32 色，保留硬边。
"""

from __future__ import annotations

import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CLIENT = os.path.join(ROOT, "tools", "rika", "rika_client.py")
STRUCT = os.path.join(ROOT, "docs", "battle_map_1920_a2_05_pure_graybox.png")
OUT = os.path.join(ROOT, "docs", "_local")

ANCHORS = [
    "#181826",  # 最深阴影（只做块，不做线）
    "#2A4342",  # 冷青阴影
    "#4F5B38",  # 橄榄暗部
    "#699E49",  # 草亮
    "#87AA53",  # 阳光草
    "#B9A47B",  # 暖石
    "#DAC18E",  # 暖沙
    "#715A54",  # 树干/深木
    "#36628F",  # 水深
    "#E05239",  # 珊瑚点缀
    "#EDE6D2",  # 高光
]

PROMPT = (
    "pixel art top-down battle map, flat color-block style, hard-edged shapes, "
    "no outlines, no black outlines, no contour lines, no border lines, no rim light, "
    "objects separated only by value and hue contrast, "
    "dark shapes only as flat shadow blocks, not contour lines, "
    "3-4 flat tones per material, no gradients, no soft shading, no ambient occlusion, "
    "hard-edged shadow blocks, flat light patches, "
    "mossy ruins clearing, cream stone, olive grass, muted teal water, small coral and gold accents, "
    "atmospheric depth: darker foreground edges, lighter hazy distance, "
    "limited 24-32 color palette, high contrast between adjacent materials, "
    "native pixel art, crisp hard edges, 1px pixel detail, "
    "no anti-aliasing, no blur, no smooth transitions, "
    "no platform, no dais, no rim, no border, no retaining wall, no cliff, no grid lines, "
    "no text, no UI, no characters, no neon green, no pure black"
)


def run(cmd: list[str]) -> None:
    print("$", " ".join(cmd), flush=True)
    r = subprocess.run(cmd, cwd=ROOT)
    if r.returncode != 0:
        sys.exit(r.returncode)


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    run([
        sys.executable, "-u", CLIENT, "map",
        "--structure", STRUCT,
        "--prompt", PROMPT,
        "--style", "Retro", "--bg", "Flat",
        "--color", *ANCHORS,
        "--out", "docs/_local", "--prefix", "a2_07_flat",
    ])
    raw = os.path.join(OUT, "a2_07_flat_0.png")
    if not os.path.exists(raw):
        print("没有拿到原图，跳过后处理")
        return
    run([sys.executable, os.path.join(ROOT, "tools", "art", "finalize_map.py"),
         raw, os.path.join(OUT, "a2_07_flat_1px32.png"),
         "--size", "1920x1080", "--block", "1", "--colors", "32", "--outline", "0"])
    run([sys.executable, os.path.join(ROOT, "tools", "art", "make_preview_1920.py"),
         "--src", os.path.join(OUT, "a2_07_flat_1px32.png"),
         "--out", os.path.join(OUT, "a2_07_flat_preview.png"), "--label", "a2_07 flat 32"])


if __name__ == "__main__":
    main()
