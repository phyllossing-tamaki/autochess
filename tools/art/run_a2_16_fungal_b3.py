# -*- coding: utf-8 -*-
"""A2-16b3 菌菇湿地：强无描边 + 补回紫/青菌簇与亮度。"""

from __future__ import annotations

import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CLIENT = os.path.join(ROOT, "tools", "rika", "rika_client.py")
STRUCT = os.path.join(ROOT, "docs", "battle_map_1920_a2_16_fungal_pure_graybox.png")
OUT = os.path.join(ROOT, "docs", "_local")
PREFIX = "a2_16_fungal_b3"

ANCHORS = [
    "#2A4342", "#4F5B38", "#387549", "#419459", "#699E49", "#87AA53",
    "#8D7C69", "#B9A47B", "#DAC18E", "#715A54",
    "#36628F", "#498DB5", "#E05239", "#FACB68", "#EDE6D2",
    "#C08A4A", "#A8322A", "#6E5A8A", "#A85A8A", "#3E9E9E",
]

PROMPT = (
    "pixel art top-down battle map, flat color-block style, hard-edged shapes, "
    "absolutely no outlines, no black outlines, no dark outlines, no brown outlines, "
    "no contour lines, no edge lines, no border lines, no 1px border, no 2px border, no rim light, "
    "each object edge is a hard color boundary only, never a drawn line, "
    "objects separated only by value and hue contrast, "
    "dark shapes only as flat shadow blocks, not contour lines, no dark contour around props, "
    "3-4 flat tones per material, no gradients, no soft shading, no ambient occlusion, "
    "soft daylight from above, medium brightness, "
    "one continuous flat ground plane fills the frame, straight overhead view, no horizon, no sky, "
    "rich varied natural palette, olive and moss green with teal-green shadows, "
    "dark brown soil, warm beige stone, weathered wood, "
    "root-bound cavern floor at a dungeon entrance, shallow layer, "
    "thick mossy roots at the edges, pale mushroom clusters, moss-covered stones, "
    "old wooden number tag, brass plaque, red wax seal, "
    "a few muted violet mushroom caps, muted cream and teal mushrooms, not neon, "
    "large clusters of violet and magenta mushroom caps at the base of the roots, "
    "turquoise and teal mushroom caps near the far pools, warm cream mushrooms, rich color but not neon, "
    "roots, mushrooms, stones and wooden tag are flat color silhouettes with no dark outline, "
    "coral-red and white wildflower clusters around rubble, small golden dandelion patches in cracks, "
    "dark green tree canopies, not black, "
    "central clearing is mostly dark soil and moss with small root traces and pebbles, low contrast, "
    "irregular 8-24 pixel lobed transition between soil, moss and roots, same palette on both sides, "
    "no dark edge, no color band, no outline between materials, "
    "dense low-contrast detail inside the clearing: 2-4 pixel pebbles, 1px root cracks, "
    "4-16 pixel moss patches and grass tufts, scattered small stones, subtle path wear, "
    "break up large flat color fields, detail clusters 4-16 pixels, no large 32px flat blocks, "
    "all roots, mushrooms, stones, pools, rubble piles, flower beds and trees are OUTSIDE the central clearing, "
    "two larger teal pools in the far corners outside the clearing, no water inside the clearing, "
    "roots and stones use 3-4 adjacent tones, lit top-left, mid tone, shadow tone, chipped edge, "
    "2-4 pixel chipped clusters, 4-8 pixel wear patches, varied shapes, "
    "no dark mortar lines, no black seams, no repeated brick rows, no uniform sawtooth edges, no per-pixel noise, "
    "one thick root arch at the top center just outside the clearing, "
    "no cave walls around the clearing, no wall frame, no walls on the left right or bottom sides, no rectangular enclosure, "
    "no continuous wall, no castle, no fortress, no hedge, no garden wall, "
    "no roots inside the clearing, no mushrooms inside the clearing, no props inside the clearing, "
    "no dark moat, no shadow band, no dark green band around the clearing, "
    "no water pools inside the clearing, no platform, no dais, no rim, no border, no retaining wall, no cliff, no grid lines, "
    "limited 64 color palette, high contrast between adjacent materials, "
    "native pixel art, crisp hard edges, 1px pixel detail, "
    "no anti-aliasing, no blur, no smooth transitions, "
    "no glow, no neon green, no neon blue, no pure black, "
    "no text, no letters, no numbers, no readable signs, no UI, no characters"
)


def run(cmd: list[str], allow_fail: bool = False) -> int:
    print("$", " ".join(cmd), flush=True)
    r = subprocess.run(cmd, cwd=ROOT)
    if r.returncode != 0 and not allow_fail:
        sys.exit(r.returncode)
    return r.returncode


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    run([
        sys.executable, "-u", CLIENT, "map",
        "--structure", STRUCT,
        "--prompt", PROMPT,
        "--style", "Retro", "--bg", "Flat",
        "--color", *ANCHORS,
        "--out", "docs/_local", "--prefix", PREFIX,
    ])
    raw = os.path.join(OUT, f"{PREFIX}_0.png")
    if not os.path.exists(raw):
        print("没有拿到原图，跳过后处理")
        return
    run([sys.executable, os.path.join(ROOT, "tools", "art", "finalize_map.py"),
         raw, os.path.join(OUT, f"{PREFIX}_1px64.png"),
         "--size", "1920x1080", "--block", "1", "--colors", "64", "--outline", "0"])
    run([sys.executable, os.path.join(ROOT, "tools", "art", "brighten_flat.py"),
         os.path.join(OUT, f"{PREFIX}_1px64.png"),
         os.path.join(OUT, f"{PREFIX}_1px64_bright.png"),
         "--sat", "1.04", "--val", "1.06", "--add", "1"])
    run([sys.executable, os.path.join(ROOT, "tools", "art", "deoutline.py"),
         os.path.join(OUT, f"{PREFIX}_1px64_bright.png"),
         os.path.join(OUT, f"{PREFIX}_1px64_bright_deoutline.png"), "30"])
    run([sys.executable, os.path.join(ROOT, "tools", "art", "brighten_flat.py"),
         os.path.join(OUT, f"{PREFIX}_1px64_bright_deoutline.png"),
         os.path.join(OUT, f"{PREFIX}_bright2.png"),
         "--sat", "1.10", "--val", "1.45", "--add", "8"])
    run([sys.executable, os.path.join(ROOT, "tools", "art", "brighten_flat.py"),
         os.path.join(OUT, f"{PREFIX}_bright2.png"),
         os.path.join(OUT, f"{PREFIX}_final.png"),
         "--sat", "1.08", "--val", "1.06", "--add", "2"])
    run([sys.executable, os.path.join(ROOT, "tools", "art", "check_map_quality.py"),
         os.path.join(OUT, f"{PREFIX}_final.png")], allow_fail=True)
    run([sys.executable, os.path.join(ROOT, "tools", "art", "make_preview_1920.py"),
         "--src", os.path.join(OUT, f"{PREFIX}_final.png"),
         "--out", os.path.join(OUT, f"{PREFIX}_preview_360.png"),
         "--label", "a2_16b3 fungal / 360", "--layout", "360"])


if __name__ == "__main__":
    main()
