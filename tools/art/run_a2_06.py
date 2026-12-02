# -*- coding: utf-8 -*-
"""A2-06：用 16 个风格锚点作为 Rika domain_color 生成战斗地图。

等 Rika 服务恢复后运行：
    python tools/art/run_a2_06.py

产物（docs/_local/）：
    a2_06_0.png            原图 2752×1536
    a2_06_1px64.png        finalize 后 1920×1080（旧后处理，保色）
    a2_06_pro.png          pixelize_pro + assets/palette_map_ref.gpl（若存在）
    a2_06_preview.png      游戏内预览

失败会自动退分；gen_id 会写进 docs/_local/last_gen_id.txt，
服务端 5 分钟 error 时先等一下，不要连续提交。
"""

from __future__ import annotations

import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CLIENT = os.path.join(ROOT, "tools", "rika", "rika_client.py")
STRUCT = os.path.join(ROOT, "docs", "battle_map_1920_a2_05_pure_graybox.png")
OUT = os.path.join(ROOT, "docs", "_local")

# 16 个风格锚点（assets/palette.gpl 的 spring 子集）
ANCHORS = [
    "#181826",  # 轮廓/最深
    "#2A4342",  # 深青绿阴影
    "#4F5B38",  # 橄榄暗部
    "#387549",  # 草暗
    "#419459",  # 草基色
    "#699E49",  # 黄绿
    "#87AA53",  # 阳光黄绿
    "#8D7C69",  # 石侧
    "#B9A47B",  # 石/沙中
    "#DAC18E",  # 石/沙亮
    "#715A54",  # 树干/木
    "#36628F",  # 水深
    "#498DB5",  # 水亮
    "#E05239",  # 珊瑚红
    "#FACB68",  # 金黄
    "#EDE6D2",  # 白花/高光
]

PROMPT = (
    "pixel art battle map, top-down with a slight tilt about 15 degrees, bird's-eye view, "
    "full-bleed 16:9 scene, one continuous flat ground plane in the center, mossy ruins clearing, "
    "rich varied natural palette, emerald and olive grass with teal-green shadows, "
    "warm beige stone ruins with brown mortar, sandy cream dirt clearing, "
    "blue pond water, coral-red flowers, golden dandelion patches, white wildflowers, "
    "brown tree trunks and dark green canopies, "
    "chunky stone blocks and broken walls with visible top and front faces, ruined arch at the top edge, "
    "low ruin fragments around the outer edges, pond and dense trees in the far corners, "
    "a few bronze gears and wooden crates at the far edges, "
    "warm top-left sunlight, cool teal shadows, short soft contact shadows to the lower-right, "
    "1px dark indigo outlines on stone blocks, native pixel art, crisp hard edges, 48-64 color palette, "
    "1px pixel detail, central clearing flat and low-contrast, "
    "no platform, no dais, no rim, no border, no retaining wall, no cliff, no grid lines, "
    "no pipes, no railings, no text, no UI, no characters, no neon green, no pure black"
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
        "--out", "docs/_local", "--prefix", "a2_06",
    ])

    raw = os.path.join(OUT, "a2_06_0.png")
    if not os.path.exists(raw):
        print("没有拿到原图，跳过后处理")
        return
    run([sys.executable, os.path.join(ROOT, "tools", "art", "finalize_map.py"),
         raw, os.path.join(OUT, "a2_06_1px64.png"),
         "--size", "1920x1080", "--block", "1", "--colors", "64", "--outline", "0"])
    pal = os.path.join(ROOT, "assets", "palette_map_ref.gpl")
    if os.path.exists(pal):
        run([sys.executable, os.path.join(ROOT, "tools", "pixart", "pixelize_pro.py"), "map",
             raw, os.path.join(OUT, "a2_06_pro.png"), "--size", "1920x1080", "--palette", pal])
    run([sys.executable, os.path.join(ROOT, "tools", "art", "make_preview_1920.py"),
         "--src", os.path.join(OUT, "a2_06_1px64.png"),
         "--out", os.path.join(OUT, "a2_06_preview.png"), "--label", "a2_06"])


if __name__ == "__main__":
    main()
