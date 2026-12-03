# -*- coding: utf-8 -*-
"""地图候选美术门槛检查。

默认门槛（对 1920×1080 最终 bright 版）：
  val >= 0.52
  hue families >= 7
  top hue <= 40%
  sampled colors >= 17,000

用法：
  python tools/art/check_map_quality.py docs/rika-test/a2_07h_flat_1px64_bright.png
  python tools/art/check_map_quality.py --src ... --min-val 0.52 --min-hues 7 --max-top 0.40 --min-colors 17000
"""

from __future__ import annotations

import argparse
import colorsys
import sys

import numpy as np
from PIL import Image


def metrics(path: str) -> dict:
    im = Image.open(path).convert("RGB")
    small = np.asarray(im.resize((384, 216))).reshape(-1, 3).astype(np.float32) / 255.0
    n = len(small)
    s_sum = 0.0
    v_sum = 0.0
    hues = [0] * 12
    for r, g, b in small:
        h, s, v = colorsys.rgb_to_hsv(float(r), float(g), float(b))
        s_sum += s
        v_sum += v
        if s > 0.18 and v > 0.12:
            hues[int(h * 12) % 12] += 1
    hues = [x / n for x in hues]
    families = len([x for x in hues if x > 0.02])
    top = max(hues)
    colors = len(set(im.resize((480, 270)).getdata()))
    return {
        "sat": s_sum / n,
        "val": v_sum / n,
        "families": families,
        "top": top,
        "colors": colors,
    }


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("--min-val", type=float, default=0.52)
    ap.add_argument("--min-hues", type=int, default=7)
    ap.add_argument("--max-top", type=float, default=0.40)
    ap.add_argument("--min-colors", type=int, default=17000)
    args = ap.parse_args()

    m = metrics(args.src)
    checks = [
        ("val", m["val"] >= args.min_val, f">= {args.min_val:.2f}", f"{m['val']:.3f}"),
        ("hue families", m["families"] >= args.min_hues, f">= {args.min_hues}", f"{m['families']}"),
        ("top hue", m["top"] <= args.max_top, f"<= {args.max_top:.0%}", f"{m['top']:.0%}"),
        ("sampled colors", m["colors"] >= args.min_colors, f">= {args.min_colors}", f"{m['colors']}"),
    ]

    print(f"{args.src}")
    print(f"  sat {m['sat']:.3f}  val {m['val']:.3f}  hues {m['families']}/12  "
          f"top {m['top']:.0%}  colors {m['colors']}")
    failed = False
    for name, ok, want, got in checks:
        print(f"  [{'PASS' if ok else 'FAIL'}] {name}: {got} (want {want})")
        failed = failed or not ok

    if failed:
        print("RESULT: FAIL — 不进入候选")
        sys.exit(1)
    print("RESULT: PASS")


if __name__ == "__main__":
    main()
