# -*- coding: utf-8 -*-
"""实验版：按“对向邻居成对更亮”删除 1px 线状暗边（2–3px 轮廓仍会保留）。

旧版只看 4 邻域里 3 个更亮的像素，连续 1px 直线只有 2 个垂直邻居更亮，所以去不掉。
本版按 4 组对向邻居（上/下、左/右、两对角）判断：
只要有一对邻居都比当前像素亮 >= threshold，就认为当前像素是 1px 线，替换为这对邻居的均值。

用法：
    python tools/art/deoutline_lines.py in.png out.png [threshold]
    python tools/art/deoutline_lines.py in.png out.png 24 --passes 2 --min-side-diff 8

threshold 默认 24；passes 默认 2；min-side-diff >0 时要求两侧颜色也不同，避免吃掉同材质的裂缝。
实测：1px 线会减少；2–3px 的烘焙轮廓（售票亭/矿架/菌柄）仍保留，继续加强会吃窗洞/阴影。
"""

from __future__ import annotations

import argparse
import sys

import numpy as np
from PIL import Image


def deoutline(a: np.ndarray, threshold: int = 24, passes: int = 2, min_side_diff: int = 0) -> np.ndarray:
    a = a.astype(np.int16)
    h, w = a.shape[:2]
    for _ in range(max(1, passes)):
        g = a.mean(axis=2)
        pad = np.pad(a, ((1, 1), (1, 1), (0, 0)), mode="edge")
        gp = np.pad(g, ((1, 1), (1, 1)), mode="edge")

        sum_c = np.zeros((h, w, 3), dtype=np.int32)
        cnt = np.zeros((h, w), dtype=np.int32)

        pairs = (
            ((0, 1), (2, 1)),  # up / down
            ((1, 0), (1, 2)),  # left / right
            ((0, 0), (2, 2)),  # up-left / down-right
            ((0, 2), (2, 0)),  # up-right / down-left
        )
        for (y1, x1), (y2, x2) in pairs:
            n1 = pad[y1:y1 + h, x1:x1 + w]
            n2 = pad[y2:y2 + h, x2:x2 + w]
            g1 = gp[y1:y1 + h, x1:x1 + w]
            g2 = gp[y2:y2 + h, x2:x2 + w]
            m = (g1 >= g + threshold) & (g2 >= g + threshold)
            if min_side_diff > 0:
                side = np.abs(n1 - n2).max(axis=2)
                m &= side >= min_side_diff
            sum_c += (n1 + n2) * m[..., None]
            cnt += m.astype(np.int32) * 2

        mask = cnt > 0
        if not mask.any():
            break
        a = a.copy()
        a[mask] = np.rint(sum_c[mask] / cnt[mask][:, None]).astype(np.int16)
    return np.clip(a, 0, 255).astype(np.uint8)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("dst")
    ap.add_argument("threshold", nargs="?", type=int, default=24)
    ap.add_argument("--passes", type=int, default=2)
    ap.add_argument("--min-side-diff", type=int, default=0)
    args = ap.parse_args()

    im = Image.open(args.src).convert("RGB")
    out = deoutline(np.asarray(im), args.threshold, args.passes, args.min_side_diff)
    Image.fromarray(out).save(args.dst)
    print(args.dst, "threshold", args.threshold, "passes", args.passes,
          "min-side-diff", args.min_side_diff)


if __name__ == "__main__":
    main()
