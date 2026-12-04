# -*- coding: utf-8 -*-
"""A2-14b 关卡前庭：用 07h 的强无描边写法重跑，去掉近黑锚点，减少道具轮廓。

同一张灰盒（关卡前庭）；只改 prompt / 调色板，验证“无描边”能否靠提示词加强。
"""

from __future__ import annotations

import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CLIENT = os.path.join(ROOT, "tools", "rika", "rika_client.py")
STRUCT = os.path.join(ROOT, "docs", "battle_map_1920_a2_14_checkpoint_pure_graybox.png")
OUT = os.path.join(ROOT, "docs", "_local")
PREFIX = "a2_14_checkpoint_b2"

# 去掉近黑 #181826，避免 Rika 拿它画轮廓；保留深青/深绿做阴影。
ANCHORS = [
    "#2A4342", "#4F5B38", "#387549", "#419459", "#699E49", "#87AA53",
    "#8D7C69", "#B9A47B", "#DAC18E", "#715A54",
    "#36628F", "#498DB5", "#E05239", "#FACB68", "#EDE6D2",
    "#C08A4A", "#A8322A",
]

PROMPT = (
    "pixel art top-down battle map, flat color-block style, hard-edged shapes, "
    "absolutely no outlines, no black outlines, no dark outlines, no brown outlines, "
    "no contour lines, no edge lines, no border lines, no 1px border, no 2px border, no rim light, "
    "each object edge is a hard color boundary only, never a drawn line, "
    "objects separated only by value and hue contrast, "
    "dark shapes only as flat shadow blocks, not contour lines, no dark contour around props, "
    "3-4 flat tones per material, no gradients, no soft shading, no ambient occlusion, "
    "hard-edged shadow blocks, flat light patches, sunlit, medium brightness, "
    "one continuous flat ground plane fills the frame, straight overhead view, no horizon, no sky, "
    "rich varied natural palette, emerald and olive grass with teal-green shadows, "
    "warm beige stone, mossy stone and packed dirt, "
    "ancient ruined checkpoint forecourt at a dungeon entrance, shallow layer, "
    "collapsed stone gate arch at the top center, broken ticket booth, iron railings, "
    "deep green banners, brass plaques, red wax seals, wooden crates, scattered rubble, "
    "booth, railings, arch and crates are flat color silhouettes with no dark outline, "
    "coral-red and white wildflower clusters around rubble, small golden dandelion patches in cracks, "
    "dark green tree canopies, not black, "
    "central clearing is mostly mossy stone flagstones and packed dirt, low contrast, "
    "stone flagstones are flat at ground level, small flat tiles, no stacked stone, no stone blocks, "
    "irregular 8-24 pixel lobed transition between stone, dirt and moss, same palette on both sides, "
    "no dark edge, no color band, no outline between materials, "
    "dense low-contrast detail inside the clearing: 2-4 pixel pebbles, 1px cracks, "
    "4-16 pixel moss patches and grass tufts, scattered small stones, subtle path wear, "
    "break up large flat color fields, detail clusters 4-16 pixels, no large 32px flat blocks, "
    "all structures, railings, banners, crates, rubble piles, flower beds and trees are OUTSIDE the central clearing, "
    "small shallow puddles only in the far corners outside the clearing, no water inside the clearing, "
    "mossy stone uses 3-4 adjacent tones, lit top-left, mid tone, shadow tone, chipped edge, "
    "2-4 pixel chipped clusters, 4-8 pixel wear patches, varied block sizes, missing stones, "
    "no dark mortar lines, no black seams, no repeated brick rows, no uniform sawtooth edges, no per-pixel noise, "
    "one broken gate arch at the top center just outside the clearing, "
    "no wall frame around the clearing, no walls on the left right or bottom sides, no rectangular enclosure, "
    "no continuous wall, no castle, no fortress, no hedge, no garden wall, "
    "ruins sit directly on grass, no dark moat, no shadow band, no dark green band around the clearing, "
    "no platform, no dais, no rim, no border, no retaining wall, no cliff, no grid lines, "
    "limited 64 color palette, high contrast between adjacent materials, "
    "native pixel art, crisp hard edges, 1px pixel detail, "
    "no anti-aliasing, no blur, no smooth transitions, "
    "no text, no letters, no numbers, no readable signs, no UI, no characters, no neon green, no pure black"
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
         os.path.join(OUT, f"{PREFIX}_final.png"),
         "--sat", "1.05", "--val", "1.08", "--add", "2"])
    run([sys.executable, os.path.join(ROOT, "tools", "art", "check_map_quality.py"),
         os.path.join(OUT, f"{PREFIX}_final.png")], allow_fail=True)
    run([sys.executable, os.path.join(ROOT, "tools", "art", "make_preview_1920.py"),
         "--src", os.path.join(OUT, f"{PREFIX}_final.png"),
         "--out", os.path.join(OUT, f"{PREFIX}_preview_360.png"),
         "--label", "a2_14b checkpoint / 360", "--layout", "360"])


if __name__ == "__main__":
    main()
