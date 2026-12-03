# -*- coding: utf-8 -*-
"""A2-09b：居中棋盘 + 07h 细节 + 禁止墙下黑条/大沙地。"""

from __future__ import annotations

import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CLIENT = os.path.join(ROOT, "tools", "rika", "rika_client.py")
STRUCT = os.path.join(ROOT, "docs", "battle_map_1920_a2_09_pure_graybox.png")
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
    "3-4 flat tones per material, no gradients, no soft shading, no ambient occlusion, "
    "hard-edged shadow blocks, flat light patches, "
    "one continuous flat ground plane fills the frame, straight overhead view, no horizon, no sky, no distant landscape, "
    "rich varied natural palette, emerald and olive grass with teal-green shadows, "
    "warm beige stone ruins, small cream dirt patches, blue pond water, "
    "coral-red flower patches, golden dandelion patches, white wildflowers, dark green tree canopies, not black, "
    "mossy ruins clearing, central clearing is mostly green short grass, "
    "small packed-dirt patches and small flat stone patches, grass about 60 percent dirt 25 percent stone 15 percent, "
    "no large sand area, no large tan area, no large uniform dirt area, "
    "small flat moss patches and tiny pebbles, detail clusters 8-24 pixels, no large color patches, no camouflage pattern, no big blotches, "
    "stone patches are flat at ground level, small flat tiles, no stacked stone, no stone blocks, "
    "no empty center, no central ruin, no well, no altar, no pillars, "
    "low broken walls and ruin fragments sit immediately outside the playable clearing, with gaps, "
    "ruined arch at the top center just outside the clearing, "
    "right side is open to grass, no wall on the right side, no larger courtyard, no wall ring, no rectangular enclosure, "
    "no wall inside the playable clearing, no stone border inside the clearing, "
    "no cast shadows under walls, no black bars under stone, no drop shadows, no dark strips under walls, "
    "olive grass continues to the screen edges, muted teal water only in far corners outside the clearing, "
    "flower patches only near the outer edges, not inside the clearing, "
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
        "--out", "docs/_local", "--prefix", "a2_09b_wall",
    ])
    raw = os.path.join(OUT, "a2_09b_wall_0.png")
    if not os.path.exists(raw):
        print("没有拿到原图，跳过后处理")
        return
    run([sys.executable, os.path.join(ROOT, "tools", "art", "finalize_map.py"),
         raw, os.path.join(OUT, "a2_09b_wall_1px64.png"),
         "--size", "1920x1080", "--block", "1", "--colors", "64", "--outline", "0"])
    run([sys.executable, os.path.join(ROOT, "tools", "art", "brighten_flat.py"),
         os.path.join(OUT, "a2_09b_wall_1px64.png"),
         os.path.join(OUT, "a2_09b_wall_1px64_bright.png"),
         "--sat", "1.06", "--val", "1.07", "--add", "3"])
    run([sys.executable, os.path.join(ROOT, "tools", "art", "check_map_quality.py"),
         os.path.join(OUT, "a2_09b_wall_1px64_bright.png")])
    run([sys.executable, os.path.join(ROOT, "tools", "art", "make_preview_1920.py"),
         "--src", os.path.join(OUT, "a2_09b_wall_1px64_bright.png"),
         "--out", os.path.join(OUT, "a2_09b_wall_preview.png"), "--label", "a2_09b wall 64"])


if __name__ == "__main__":
    main()
