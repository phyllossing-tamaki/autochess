# -*- coding: utf-8 -*-
"""A2-10e：10d 细节 + 略增泥地比例，压绿色主色相。"""

from __future__ import annotations

import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CLIENT = os.path.join(ROOT, "tools", "rika", "rika_client.py")
STRUCT = os.path.join(ROOT, "docs", "battle_map_1920_a2_10d_pure_graybox.png")
OUT = os.path.join(ROOT, "docs", "_local")

ANCHORS = [
    "#181826", "#2A4342", "#4F5B38", "#387549", "#419459", "#699E49",
    "#87AA53", "#8D7C69", "#B9A47B", "#DAC18E", "#715A54",
    "#36628F", "#498DB5", "#E05239", "#FACB68", "#EDE6D2",
]

PROMPT = (
    "pixel art top-down battle map, flat color-block style, hard-edged shapes, "
    "no outlines, no black outlines, no contour lines, no border lines, no rim light, "
    "objects separated only by value and hue contrast, "
    "dark shapes only as small flat shadow blocks, not contour lines, "
    "3-4 flat tones per material, no gradients, no soft shading, no ambient occlusion, "
    "hard-edged shadow blocks, flat light patches, "
    "one continuous flat ground plane fills the frame, straight overhead view, no horizon, no sky, no distant landscape, "
    "rich varied natural palette, warm olive grass, large sandy cream dirt patches, warm beige stone, "
    "teal-green shadows, not neon green, "
    "blue pond water, large coral-red flower beds and golden dandelion patches at the outer corners, white wildflowers, dark green tree canopies, not black, "
    "mossy ruins clearing, central clearing is a balanced mix of short grass and medium packed-dirt patches, "
    "grass about 40 percent dirt 45 percent stone 15 percent, more medium dirt patches across the clearing, "
    "short grass with small tufts, clover, tiny flowers, scattered small stones and irregular moss patches, "
    "dirt patches with tiny pebbles and small cracks, not one uniform sand area, "
    "detail clusters 4-16 pixels, break up large flat color fields, no large green fields, no large 32px color blocks, "
    "stone walls with irregular masonry, varied block sizes, chipped edges, missing stones, moss between blocks, small rubble at the base, "
    "not uniform brick rows, not a straight bar, low broken wall frame with gaps, "
    "ruined arch at the top center just outside the clearing, "
    "walls sit directly on grass, no dark moat, no shadow band, no dark green band around the clearing, no dark strip under walls, "
    "no wall inside the playable clearing, no stone border inside the clearing, "
    "blue ponds at all four far corners, olive grass continues to the screen edges, "
    "flower beds only near the outer edges, not inside the clearing, "
    "limited 64 color palette, high contrast between adjacent materials, "
    "native pixel art, crisp hard edges, 1px pixel detail, "
    "no anti-aliasing, no blur, no smooth transitions, "
    "no large ruin block, no stone structure, no broken wall inside the clearing, "
    "no tree inside the clearing, no tree canopy over the clearing, no props inside the clearing, no giant black shapes, "
    "no water pools inside the clearing, no platform, no dais, no rim, no border, no retaining wall, no cliff, no grid lines, "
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
        "--out", "docs/_local", "--prefix", "a2_10e_wall",
    ])
    raw = os.path.join(OUT, "a2_10e_wall_0.png")
    if not os.path.exists(raw):
        print("没有拿到原图，跳过后处理")
        return
    run([sys.executable, os.path.join(ROOT, "tools", "art", "finalize_map.py"),
         raw, os.path.join(OUT, "a2_10e_wall_1px64.png"),
         "--size", "1920x1080", "--block", "1", "--colors", "64", "--outline", "0"])
    run([sys.executable, os.path.join(ROOT, "tools", "art", "brighten_flat.py"),
         os.path.join(OUT, "a2_10e_wall_1px64.png"),
         os.path.join(OUT, "a2_10e_wall_1px64_bright.png"),
         "--sat", "1.0", "--val", "1.07", "--add", "3"])
    run([sys.executable, os.path.join(ROOT, "tools", "art", "check_map_quality.py"),
         os.path.join(OUT, "a2_10e_wall_1px64_bright.png")])
    run([sys.executable, os.path.join(ROOT, "tools", "art", "make_preview_1920.py"),
         "--src", os.path.join(OUT, "a2_10e_wall_1px64_bright.png"),
         "--out", os.path.join(OUT, "a2_10e_wall_preview_360.png"),
         "--label", "a2_10e wall 64 / 360", "--layout", "360"])


if __name__ == "__main__":
    main()
