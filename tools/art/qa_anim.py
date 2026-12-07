# -*- coding: utf-8 -*-
"""动画 QA：循环接缝 / 帧间差异 / 调色板漂移。借鉴 Atelier 的 seam_report、frame_diff、palette report。

用法：
  python tools/art/qa_anim.py --dir assets/sprites/units/anim/knight_idle/frames --name knight_idle
  python tools/art/qa_anim.py --dir a --name a --dir2 b --name2 b ...
"""

from __future__ import annotations

import argparse
import json
import os

import numpy as np
from PIL import Image


def load_frames(path: str):
    files = sorted(f for f in os.listdir(path) if f.startswith("frame_") and f.endswith(".png"))
    if not files:
        files = sorted(f for f in os.listdir(path) if f.endswith(".png")
                       and not any(s in f for s in ("strip", "contact", "preview")))
    out = []
    for f in files:
        a = np.array(Image.open(os.path.join(path, f)).convert("RGBA"))
        out.append(a)
    return out


def iou(a: np.ndarray, b: np.ndarray) -> float:
    u = (a | b).sum()
    return float((a & b).sum() / u) if u else 1.0


def color_diff(a: np.ndarray, b: np.ndarray) -> float:
    m = (a[:, :, 3] > 0) & (b[:, :, 3] > 0)
    if not m.any():
        return 0.0
    d = np.abs(a[:, :, :3].astype(float) - b[:, :, :3].astype(float))
    return float(d[m].mean())


def palette(a: np.ndarray) -> set:
    m = a[:, :, 3] > 0
    cols = np.unique(a[m][:, :3], axis=0)
    return {tuple(int(v) for v in c) for c in cols}


def metrics(frames) -> dict:
    n = len(frames)
    masks = [f[:, :, 3] > 0 for f in frames]
    boxes = []
    for f, m in zip(frames, masks):
        ys, xs = np.where(m)
        boxes.append((int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())) if len(xs) else None)
    areas = [int(m.sum()) for m in masks]
    pals = [palette(f) for f in frames]
    union = set().union(*pals) if pals else set()

    seam_iou = iou(masks[0], masks[-1])
    seam_col = color_diff(frames[0], frames[-1])
    step_iou = [iou(masks[i], masks[i + 1]) for i in range(n - 1)]
    step_col = [color_diff(frames[i], frames[i + 1]) for i in range(n - 1)]
    jac = [len(p & union) / len(union) for p in pals] if union else [1.0]

    return {
        "frames": n,
        "seam_iou": round(seam_iou, 3),
        "seam_color_diff": round(seam_col, 1),
        "step_iou_min": round(min(step_iou), 3) if step_iou else 1.0,
        "step_iou_mean": round(float(np.mean(step_iou)), 3) if step_iou else 1.0,
        "step_color_diff_max": round(max(step_col), 1) if step_col else 0.0,
        "palette_union": len(union),
        "palette_mean": round(float(np.mean([len(p) for p in pals])), 1),
        "palette_jaccard_min": round(min(jac), 3) if jac else 1.0,
        "bbox_first": boxes[0],
        "bbox_last": boxes[-1],
        "bbox_cx_delta": round((boxes[-1][0] + boxes[-1][2]) / 2 - (boxes[0][0] + boxes[0][2]) / 2, 1)
        if boxes[0] and boxes[-1] else None,
        "bbox_bottom_delta": (boxes[-1][3] - boxes[0][3]) if boxes[0] and boxes[-1] else None,
        "area_min": min(areas),
        "area_max": max(areas),
    }


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dir", action="append", required=True)
    ap.add_argument("--name", action="append", required=True)
    args = ap.parse_args()
    rows = {}
    for name, d in zip(args.name, args.dir):
        if not os.path.isdir(d):
            print("missing", d)
            continue
        m = metrics(load_frames(d))
        rows[name] = m
        print(f"\n== {name}")
        for k, v in m.items():
            print(f"  {k:20s} {v}")
    out = os.path.join("docs", "_local", "qa_anim.json")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    json.dump(rows, open(out, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("\nsaved", out)


if __name__ == "__main__":
    main()
