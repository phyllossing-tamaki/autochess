#!/usr/bin/env python3
"""pixel45 / v4 成图：3D 生图 → master64 量化 → 叠加屏幕空间 1:1 像素棋盘叠层。"""
from __future__ import annotations
import importlib.util
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
OUT = HERE / "out"
OUT.mkdir(exist_ok=True)
SHOTS = HERE / "out_godot" / "shots"

spec = importlib.util.spec_from_file_location("ma", HERE / "make_assets.py")
ma = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ma)
MASTER_SET = {tuple(int(v) for v in c) for c in ma.MASTER}


def build(mode: str):
    raw_path = SHOTS / f"raw_{mode}_960.png"
    if not raw_path.exists():
        raw_path = SHOTS / f"p45_{mode}00000001.png"
    raw = Image.open(raw_path).convert("RGB")
    assert raw.size == (960, 540)
    q = ma.snap_master(np.asarray(raw).astype(np.float32))
    bg = Image.fromarray(q, "RGB").convert("RGBA")
    ov = Image.open(OUT / f"board_overlay_{mode}.png").convert("RGBA")
    bg.alpha_composite(ov)
    final = bg.convert("RGB")
    final.save(OUT / f"bg_{mode}_960.png")
    arr = np.asarray(final)
    cols = np.unique(arr.reshape(-1, 3), axis=0)
    ok = all(tuple(int(v) for v in c) in MASTER_SET for c in cols)
    print(f"bg_{mode}_960.png colors={len(cols)} in_master={ok}")
    assert ok and len(cols) <= 64


if __name__ == "__main__":
    for m in ("day", "dusk"):
        build(m)
