# -*- coding: utf-8 -*-
"""去背景描边：把比四邻更暗的 1px 凹陷像素替换成邻色。

用法：
    python tools/art/deoutline.py in.png out.png [threshold]
    threshold 默认 30；越大越保守，越小去得越狠。

注意：本版只处理“孤立暗点”。连续 1px 直线 / 2–3px 轮廓去不掉，
实验版见 `tools/art/deoutline_lines.py` 与 `docs/no_outline_workflow.md §2.6`。
"""

from __future__ import annotations

import sys

import numpy as np
from PIL import Image


def deoutline(a: np.ndarray, threshold: int = 30) -> np.ndarray:
    g = a.astype(np.int16).mean(axis=2)
    out = a.astype(np.int16).copy()
    h, w = g.shape
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            nb = [(a[y - 1, x], g[y - 1, x]), (a[y + 1, x], g[y + 1, x]),
                  (a[y, x - 1], g[y, x - 1]), (a[y, x + 1], g[y, x + 1])]
            darker = [v for v, ng in nb if g[y, x] < ng - threshold]
            if len(darker) >= 3:
                out[y, x] = np.mean(darker, axis=0).round()
    return out.clip(0, 255).astype(np.uint8)


def main() -> None:
    if len(sys.argv) < 3:
        print("用法: deoutline.py in.png out.png [threshold]")
        sys.exit(2)
    src, dst = sys.argv[1], sys.argv[2]
    thr = int(sys.argv[3]) if len(sys.argv) > 3 else 30
    im = Image.open(src).convert("RGB")
    out = deoutline(np.asarray(im), thr)
    Image.fromarray(out).save(dst)
    print(dst, "threshold", thr)


if __name__ == "__main__":
    main()
