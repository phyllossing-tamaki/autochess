# -*- coding: utf-8 -*-
"""A2-12：外扩空地灰盒 + 沙地中心 + 细节/自然过渡/无描边。

相对 A2-11b：
- 灰盒空地比真实棋盘大 40px，墙/拱上移，避免压棋盘角；
- 空地以暖奶油沙地为主、短草斑为辅；
- 强调 dirt↔grass 的自然波浪过渡、同色板、无暗边；
- 空地内允许 2–4px 碎石、1px 裂缝、4–16px 苔藓/草簇。
"""

from __future__ import annotations

import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CLIENT = os.path.join(ROOT, "tools", "rika", "rika_client.py")
STRUCT = os.path.join(ROOT, "docs", "battle_map_1920_a2_12_pure_graybox.png")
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
    "sunlit, medium brightness, "
    "one continuous flat ground plane fills the frame, straight overhead view, no horizon, no sky, "
    "rich varied natural palette, emerald and olive grass with teal-green shadows, "
    "warm beige stone ruins, warm cream dirt, "
    "coral-red and white wildflower clusters around rubble, small golden dandelion patches in cracks, "
    "dark green tree canopies, not black, "
    "ancient ruined courtyard, asymmetric decay, collapsed wall section, fallen stone blocks, broken column stumps, "
    "rubble piles, moss-covered debris, "
    "central clearing is mostly warm cream dirt with short grass patches, "
    "irregular 8-24 pixel lobed transition between dirt and grass, same palette on both sides, "
    "no dark edge, no color band, no outline between dirt and grass, "
    "dense low-contrast detail inside the clearing: 2-4 pixel pebbles, 1px cracks, "
    "4-16 pixel moss patches and grass tufts, scattered small stones, subtle path wear, "
    "break up large flat color fields, detail clusters 4-16 pixels, no large 32px flat blocks, "
    "all walls, columns, rubble piles, flower beds, bushes, ponds and trees are OUTSIDE the central clearing, "
    "a few small ponds only in the far corners, bush clusters along the outer grass, no water and no bush inside the clearing, "
    "stone walls use 3-4 adjacent stone tones, lit top-left, mid tone, shadow tone, chipped edge, "
    "2-4 pixel chipped clusters, 4-8 pixel wear patches, varied block sizes, missing stones, "
    "no dark mortar lines, no black seams, no repeated brick rows, no uniform sawtooth edges, no per-pixel noise, "
    "ruined arch at the top center just outside the clearing, "
    "no wall frame around the clearing, no walls on the left right or bottom sides, no rectangular enclosure, "
    "walls sit directly on grass, no dark moat, no shadow band, no dark green band around the clearing, "
    "limited 64 color palette, high contrast between adjacent materials, "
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
        "--out", "docs/_local", "--prefix", "a2_13",
    ])
    raw = os.path.join(OUT, "a2_13_0.png")
    if not os.path.exists(raw):
        print("没有拿到原图，跳过后处理")
        return
    run([sys.executable, os.path.join(ROOT, "tools", "art", "finalize_map.py"),
         raw, os.path.join(OUT, "a2_13_1px64.png"),
         "--size", "1920x1080", "--block", "1", "--colors", "64", "--outline", "0"])
    run([sys.executable, os.path.join(ROOT, "tools", "art", "brighten_flat.py"),
         os.path.join(OUT, "a2_13_1px64.png"),
         os.path.join(OUT, "a2_13_1px64_bright.png"),
         "--sat", "1.04", "--val", "1.06", "--add", "1"])
    run([sys.executable, os.path.join(ROOT, "tools", "art", "deoutline.py"),
         os.path.join(OUT, "a2_13_1px64_bright.png"),
         os.path.join(OUT, "a2_13_1px64_bright_deoutline.png"), "30"])
    run([sys.executable, os.path.join(ROOT, "tools", "art", "check_map_quality.py"),
         os.path.join(OUT, "a2_13_1px64_bright_deoutline.png")])


if __name__ == "__main__":
    main()
