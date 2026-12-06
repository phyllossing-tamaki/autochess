# -*- coding: utf-8 -*-
"""960/64 单位试点：Rika /generate-character，128 画布、内容约 55px。

先跑 4 个（骑士/游侠/法师/哥布林），量内容包围盒，确认尺寸与风格。
用法：python tools/art/gen_units_128.py
"""

from __future__ import annotations

import os
import subprocess
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CLIENT = os.path.join(ROOT, "tools", "rika", "rika_client.py")
OUT = os.path.join(ROOT, "docs", "_local", "units128")

ANCHORS = [
    "#181826", "#2A4342", "#4F5B38", "#387549", "#419459", "#699E49",
    "#87AA53", "#8D7C69", "#B9A47B", "#DAC18E", "#715A54",
    "#36628F", "#498DB5", "#E05239", "#FACB68", "#EDE6D2",
]

# (prefix, 描述)
UNITS = [
    ("knight", "knight in steel armor with a round shield and short sword, blue tabard"),
    ("ranger", "ranger in a green hooded cloak with a longbow, leather armor"),
    ("mage", "mage in a blue robe with a wooden staff and a small glowing orb"),
    ("goblin", "small goblin scout with a rusty dagger and leather scraps"),
]

TEMPLATE = (
    "pixel art game character sprite, {desc}, side view facing right, full body, standing idle, "
    "centered horizontally, feet at the bottom of the canvas, "
    "the character occupies about 55 of 128 pixels in height, with clear empty margin above the head, "
    "flat color blocks, 3-4 tones per material, 1px dark outline, 24-32 colors, "
    "crisp hard pixels, no anti-aliasing, no blur, no gradients, "
    "plain flat background, single character only, no text, no UI, no shadow"
)


def run(cmd: list[str]) -> None:
    print("$", " ".join(cmd), flush=True)
    r = subprocess.run(cmd, cwd=ROOT)
    if r.returncode != 0:
        print("  [warn] 返回码", r.returncode)


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    for prefix, desc in UNITS:
        run([
            sys.executable, "-u", CLIENT, "character",
            "--prompt", TEMPLATE.format(desc=desc),
            "--size", "128", "--style", "Retro",
            "--color", *ANCHORS,
            "--cutout", "--tolerance", "14",
            "--out", OUT, "--prefix", prefix,
        ])

    print("\n内容包围盒：")
    for prefix, _ in UNITS:
        p = os.path.join(OUT, f"{prefix}_0.png")
        if not os.path.exists(p):
            print(f"  {prefix:8s} 缺失")
            continue
        im = Image.open(p).convert("RGBA")
        b = im.getbbox()
        if not b:
            print(f"  {prefix:8s} 空图")
            continue
        print(f"  {prefix:8s} canvas={im.size} content={b[2]-b[0]}x{b[3]-b[1]}  bbox={b}")


if __name__ == "__main__":
    main()
