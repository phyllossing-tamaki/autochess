# -*- coding: utf-8 -*-
"""A2-07c：无描边/平涂，使用 A2-02 pure 灰盒，禁止天空/围墙环。"""

from __future__ import annotations

import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CLIENT = os.path.join(ROOT, "tools", "rika", "rika_client.py")
STRUCT = os.path.join(ROOT, "docs", "battle_map_1920_a2_02_pure_graybox.png")
OUT = os.path.join(ROOT, "docs", "_local")

ANCHORS = [
    "#181826", "#2A4342", "#4F5B38", "#699E49", "#87AA53",
    "#B9A47B", "#DAC18E", "#715A54", "#36628F", "#E05239", "#EDE6D2",
]

PROMPT = (
    "pixel art top-down battle map, flat color-block style, hard-edged shapes, "
    "no outlines, no black outlines, no contour lines, no border lines, no rim light, "
    "objects separated only by value and hue contrast, "
    "dark shapes only as flat shadow blocks, not contour lines, "
    "3-4 flat tones per material, no gradients, no soft shading, no ambient occlusion, "
    "hard-edged shadow blocks, flat light patches, "
    "one continuous flat ground plane fills the frame, straight overhead view, no horizon, no sky, no distant landscape, "
    "mossy ruins clearing, flat grass and packed-dirt central clearing, no stone floor inside the clearing, "
    "cream stone only in low broken walls and a ruined arch at the top edge, "
    "olive grass continues to the screen edges, muted teal water only in far corners outside the clearing, "
    "small coral and gold accents, dark green tree canopies, not black, "
    "limited 24-32 color palette, high contrast between adjacent materials, "
    "native pixel art, crisp hard edges, 1px pixel detail, "
    "no anti-aliasing, no blur, no smooth transitions, "
    "no wall ring around the clearing, no rectangular enclosure, no stone border, no stone slabs inside the clearing, "
    "no water pools inside the clearing, no props inside the clearing, no giant black shapes, "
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
        "--out", "docs/_local", "--prefix", "a2_07c_flat",
    ])
    raw = os.path.join(OUT, "a2_07c_flat_0.png")
    if not os.path.exists(raw):
        print("没有拿到原图，跳过后处理")
        return
    run([sys.executable, os.path.join(ROOT, "tools", "art", "finalize_map.py"),
         raw, os.path.join(OUT, "a2_07c_flat_1px32.png"),
         "--size", "1920x1080", "--block", "1", "--colors", "32", "--outline", "0"])
    run([sys.executable, os.path.join(ROOT, "tools", "art", "make_preview_1920.py"),
         "--src", os.path.join(OUT, "a2_07c_flat_1px32.png"),
         "--out", os.path.join(OUT, "a2_07c_flat_preview.png"), "--label", "a2_07c flat 32"])


if __name__ == "__main__":
    main()
