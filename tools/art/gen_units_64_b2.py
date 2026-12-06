# -*- coding: utf-8 -*-
"""12 单位试点第二批：8 个新单位（5 职业 + 3 怪），Rika /generate-character --size 64。

第一批已有 knight/ranger/mage/goblin，本批补齐到 8 职业 + 4 怪：
  职业：warrior, rogue, priest, warlock, paladin（+ 已有 knight/ranger/mage）
  怪：  skeleton, wolf, slime（+ 已有 goblin）

用法：python tools/art/gen_units_64_b2.py
"""

from __future__ import annotations

import os
import subprocess
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CLIENT = os.path.join(ROOT, "tools", "rika", "rika_client.py")
OUT = os.path.join(ROOT, "docs", "_local", "units64")

ANCHORS = [
    "#181826", "#2A4342", "#4F5B38", "#387549", "#419459", "#699E49",
    "#87AA53", "#8D7C69", "#B9A47B", "#DAC18E", "#715A54",
    "#36628F", "#498DB5", "#E05239", "#FACB68", "#EDE6D2",
]

# (prefix, 描述)
UNITS = [
    ("warrior", "warrior with a broad axe and round wooden shield, bare arms, red sash"),
    ("rogue", "rogue in a dark leather hood with twin daggers, light armor, teal scarf"),
    ("priest", "priest in a white and gold robe holding a small lantern censer, silver hair"),
    ("warlock", "warlock in a purple robe with a floating grimoire and a curved dagger"),
    ("paladin", "paladin in heavy silver plate armor with a tower shield and a warhammer"),
    ("skeleton", "skeleton soldier with a chipped sword and a broken round shield, bone white"),
    ("wolf", "dire wolf with grey fur and glowing yellow eyes, snarling, quadruped"),
    ("slime", "green slime blob with two small eyes and a tiny crown, glossy"),
]

TEMPLATE = (
    "pixel art game character sprite, {desc}, side view facing right, full body, standing idle, "
    "centered horizontally, feet at the bottom of the canvas, "
    "the character occupies about 52 of 64 pixels in height, with clear empty margin above the head, "
    "flat color blocks, 3-4 tones per material, 1px dark outline, 24-32 colors, "
    "crisp hard pixels, no anti-aliasing, no blur, no gradients, "
    "plain flat background, single character only, no text, no UI, no shadow"
)


def run(cmd: list[str]) -> None:
    print("$", " ".join(cmd[:6]), "...", flush=True)
    r = subprocess.run(cmd, cwd=ROOT)
    if r.returncode != 0:
        print("  [warn] 返回码", r.returncode, flush=True)


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    for prefix, desc in UNITS:
        if os.path.exists(os.path.join(OUT, f"{prefix}_0.png")):
            print(f"skip {prefix}（已存在）", flush=True)
            continue
        run([
            sys.executable, "-u", CLIENT, "character",
            "--prompt", TEMPLATE.format(desc=desc),
            "--size", "64", "--style", "Retro",
            "--color", *ANCHORS,
            "--cutout", "--tolerance", "14",
            "--out", OUT, "--prefix", prefix,
        ])

    print("\n内容包围盒：", flush=True)
    for prefix, _ in UNITS:
        p = os.path.join(OUT, f"{prefix}_0.png")
        if not os.path.exists(p):
            print(f"  {prefix:9s} 缺失", flush=True)
            continue
        im = Image.open(p).convert("RGBA")
        b = im.getbbox()
        if not b:
            print(f"  {prefix:9s} 空图", flush=True)
            continue
        print(f"  {prefix:9s} canvas={im.size} content={b[2]-b[0]}x{b[3]-b[1]}  bbox={b}", flush=True)


if __name__ == "__main__":
    main()
