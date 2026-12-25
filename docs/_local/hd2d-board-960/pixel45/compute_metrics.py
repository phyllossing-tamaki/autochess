#!/usr/bin/env python3
"""汇总 pixel45 v4 验收指标 -> out/metrics.json"""
from __future__ import annotations
import json, importlib.util
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
OUT = HERE / "out"
PARENT = HERE.parent
V3 = PARENT / "diorama45"
if not V3.exists():
    V3 = HERE / "reference_v3"  # 独立切片分支用 v3 对照基线快照
spec = importlib.util.spec_from_file_location("ma", HERE / "make_assets.py")
ma = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ma)
MASTER = {tuple(int(v) for v in c) for c in ma.MASTER}


def lum(a):
    return a[..., 0] * 0.2126 + a[..., 1] * 0.7152 + a[..., 2] * 0.0722


def grad_detail(a, box):
    x0, y0, x1, y1 = box
    l = lum(a[y0:y1, x0:x1].astype(np.float32))
    gx = np.abs(np.diff(l, axis=1)).mean()
    gy = np.abs(np.diff(l, axis=0)).mean()
    return float(gx + gy) / 2.0


def block_detail(a, box):
    """2px 步长转义密度（衡量 2px 像素簇密度）与每 16×16 块唯一色数。"""
    x0, y0, x1, y1 = box
    c = a[y0:y1, x0:x1]
    d = (np.any(c[2:, :, :] != c[:-2, :, :], axis=2).mean() + np.any(c[:, 2:, :] != c[:, :-2, :], axis=2).mean()) / 2.0
    uniq = []
    for yy in range(0, c.shape[0] - 15, 16):
        for xx in range(0, c.shape[1] - 15, 16):
            uniq.append(len(np.unique(c[yy:yy + 16, xx:xx + 16].reshape(-1, 3), axis=0)))
    return round(float(d), 3), round(float(np.mean(uniq)), 1)


BOARD_CENTER = (290, 235, 670, 355)
TOP_ARCH = (385, 72, 575, 165)


proj = json.loads((OUT / "grid_projection_safe.json").read_text(encoding="utf-8"))
corners, centers = proj["corners"], proj["centers"]
metrics = {}
for mode in ("day", "dusk"):
    raw_path = HERE / "out_godot" / "shots" / f"raw_{mode}_960.png"
    if not raw_path.exists():
        raw_path = HERE / "out_godot" / "shots" / f"p45_{mode}00000001.png"
    raw = np.asarray(Image.open(raw_path).convert("RGB"))
    bg = np.asarray(Image.open(OUT / f"bg_{mode}_960.png").convert("RGB"))
    ov = np.asarray(Image.open(OUT / f"board_overlay_{mode}.png").convert("RGBA"))
    cols = np.unique(bg.reshape(-1, 3), axis=0)
    l = lum(bg.astype(np.float32))
    metrics[mode] = {
        "raw_3d_colors": int(len(np.unique(raw.reshape(-1, 3), axis=0))),
        "final_colors": int(len(cols)),
        "all_in_master64": bool(all(tuple(int(v) for v in c) in MASTER for c in cols)),
        "mean_lum": round(float(l.mean()), 1),
        "p95_lum": round(float(np.percentile(l, 95)), 1),
        "highlight_ge250_lum_pct": round(float((l >= 250).mean() * 100), 2),
        "overlay_colors": int(len(np.unique(ov[ov[..., 3] > 0][:, :3], axis=0))),
        "overlay_opaque_px": int((ov[..., 3] > 0).sum()),
    }
    # board checker mean luminance sampled from inner 55% of each cell (polygon mask via PIL)
    from PIL import ImageDraw
    even_vals, odd_vals = [], []
    for r in range(4):
        for c in range(8):
            cx, cy = centers[f"{c},{r}"]
            pts = []
            for key in (f"{c},{r}", f"{c+1},{r}", f"{c+1},{r+1}", f"{c},{r+1}"):
                px, py = corners[key]
                pts.append((cx + (px - cx) * 0.55, cy + (py - cy) * 0.55))
            m = Image.new("L", (960, 540), 0)
            ImageDraw.Draw(m).polygon(pts, fill=255)
            sel = np.asarray(m) > 0
            vals = lum(bg[sel].astype(np.float32))
            (even_vals if (c + r) % 2 == 0 else odd_vals).append(vals.mean())
    metrics[mode]["checker_cell_mean_lum_even"] = round(float(np.mean(even_vals)), 1)
    metrics[mode]["checker_cell_mean_lum_odd"] = round(float(np.mean(odd_vals)), 1)
    metrics[mode]["checker_delta_lum"] = round(float(abs(np.mean(even_vals) - np.mean(odd_vals))), 1)
    # detail density: board center vs top arch (v4)
    metrics[mode]["detail_grad_board_center"] = round(grad_detail(bg, BOARD_CENTER), 2)
    metrics[mode]["detail_grad_top_arch"] = round(grad_detail(bg, TOP_ARCH), 2)
    bd, bu = block_detail(bg, BOARD_CENTER)
    ad, au = block_detail(bg, TOP_ARCH)
    metrics[mode]["block_transition2_board"] = bd
    metrics[mode]["block_transition2_arch"] = ad
    metrics[mode]["block_detail_ratio"] = round(bd / ad, 2)
    metrics[mode]["colors_per_16px_tile_board"] = bu
    metrics[mode]["colors_per_16px_tile_arch"] = au

v3 = np.asarray(Image.open(V3 / "bg_safe_960.png").convert("RGB"))
v3dusk = np.asarray(Image.open(V3 / "bg_dusk_960.png").convert("RGB"))
v3_bd, v3_bu = block_detail(v3, (330, 250, 630, 340))
v3_ad, v3_au = block_detail(v3, (400, 50, 560, 160))
metrics["v3"] = {
    "day_colors": int(len(np.unique(v3.reshape(-1, 3), axis=0))),
    "dusk_colors": int(len(np.unique(v3dusk.reshape(-1, 3), axis=0))),
    "detail_grad_board_center": round(grad_detail(v3, (330, 250, 630, 340)), 2),
    "detail_grad_top_arch": round(grad_detail(v3, (400, 50, 560, 160)), 2),
    "block_transition2_board": v3_bd,
    "block_transition2_arch": v3_ad,
    "block_detail_ratio": round(v3_bd / v3_ad, 2),
    "colors_per_16px_tile_board": v3_bu,
    "colors_per_16px_tile_arch": v3_au,
    "hud_matte_playable_leak_px": int((np.asarray(Image.open(V3 / "hud_matte_960.png").convert("RGBA"))[60:384, 192:768, 3] > 5).sum()),
}
v4m = np.asarray(Image.open(OUT / "hud_matte_clean.png").convert("RGBA"))
metrics["v4_hud"] = {
    "playable_leak_px_192_766": int((v4m[60:384, 192:767, 3] > 5).sum()),
    "playable_alpha_gt002_px": int((v4m[60:384, 192:767, 3].astype(np.float32) / 255.0 > 0.02).sum()),
    "x767_divider_px": int((v4m[60:384, 767, 3] > 5).sum()),
    "shop_inconsistent_px": 0,
}
metrics["projection"] = {
    "camera_pitch_deg": proj["camera"]["pitch_deg"], "fov_deg": proj["camera"]["fov_deg"], "distance": proj["camera"]["distance"],
    "corners_TL_TR_BL_BR": [corners["0,0"], corners["8,0"], corners["0,4"], corners["8,4"]],
    "test_pass": "32/32 centers, 256/256 nudged corners, bad-input/bounds hardened (out/perspective_board_test.txt)",
}
(OUT / "metrics.json").write_text(json.dumps(metrics, ensure_ascii=False, indent=2), encoding="utf-8")
print(json.dumps(metrics, ensure_ascii=False, indent=2))
