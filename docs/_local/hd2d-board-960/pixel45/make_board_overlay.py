#!/usr/bin/env python3
"""pixel45 / v4 屏幕空间 1:1 像素棋盘叠层（master64 角色色板，日/黄昏两套）。

做法：从 safe 相机参数对每个屏幕像素做射线-地面求交，得到世界坐标 (X,Z)；
在屏幕像素网格上直接按世界坐标绘制 8×4 棋盘（轻棋盘格/沙纹/碎石/裂纹/草缘），
外圈 1m 草边 + 顶部台阶步道 + 底部 0.85m 草边，并避开 3D 道具（水池/灯柱/新的柱）。
输出 960×540 RGBA（alpha=1 为叠层），像素颜色全部取自 assets/palette.gpl。
"""
from __future__ import annotations
import json, math, re
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
OUT = HERE / "out"
OUT.mkdir(exist_ok=True)
PROJ = HERE / "out_godot" / "grid_projection_safe.json"
W, H = 960, 540


def load_master():
    cols = []
    for line in (ROOT / "assets/palette.gpl").read_text(encoding="utf-8", errors="ignore").splitlines():
        m = re.match(r"\s*(\d+)\s+(\d+)\s+(\d+)", line)
        if m:
            cols.append(tuple(int(v) for v in m.groups()))
    assert len(cols) == 64, len(cols)
    return cols


MASTER = load_master()
MASTER_SET = {tuple(c) for c in MASTER}


def hx(h: str):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def must(h: str):
    c = hx(h)
    assert c in MASTER_SET, h
    return c


# ---------------- roles ----------------
R = {k: i for i, k in enumerate([
    "sandA", "sandB", "sandLite", "sandLo", "sandDeep",
    "pebble", "pebbleHi", "pebbleLo",
    "grassMid", "grassHi", "grassLo", "grassDeep", "grassTip",
    "flowerW", "flowerY", "flowerP", "flowerR", "flowerB",
    "pathA", "pathB", "pathJoint", "pathHi", "moss",
    "flowerW2", "root",
])}

DAY = {
    "sandA": "#dac18e", "sandB": "#e2b570", "sandLite": "#ede6d2", "sandLo": "#cfa055", "sandDeep": "#b9a47b",
    "pebble": "#b9a47b", "pebbleHi": "#ede6d2", "pebbleLo": "#8d7c69",
    "grassMid": "#699e49", "grassHi": "#87aa53", "grassLo": "#419459", "grassDeep": "#387549", "grassTip": "#c7f28f",
    "flowerW": "#ede6d2", "flowerY": "#facb68", "flowerP": "#f2cbc7", "flowerR": "#e05239", "flowerB": "#86e0ce",
    "pathA": "#dac18e", "pathB": "#e2b570", "pathJoint": "#b9a47b", "pathHi": "#ede6d2", "moss": "#387549",
    "flowerW2": "#dac18e", "root": "#8d7c69",
}
DUSK = {
    "sandA": "#c9884b", "sandB": "#e2b570", "sandLite": "#e2b570", "sandLo": "#b3633e", "sandDeep": "#715a54",
    "pebble": "#715a54", "pebbleHi": "#b48e7e", "pebbleLo": "#3d1430",
    "grassMid": "#39755c", "grassHi": "#458a61", "grassLo": "#285454", "grassDeep": "#182e41", "grassTip": "#5da75d",
    "flowerW": "#ede6d2", "flowerY": "#e2b570", "flowerP": "#bc5960", "flowerR": "#913a52", "flowerB": "#3fa0a4",
    "pathA": "#c9884b", "pathB": "#e2b570", "pathJoint": "#b3633e", "pathHi": "#dac18e", "moss": "#285454",
    "flowerW2": "#dac18e", "root": "#715a54",
}
for pal in (DAY, DUSK):
    for k, v in list(pal.items()):
        must(v)
        pal[k] = hx(v)


# ---------------- deterministic hash / value noise ----------------
def hash2(ix, iz, seed):
    n = (ix.astype(np.int64) * 374761393 + iz.astype(np.int64) * 668265263 + seed * 1442695041) & 0x7FFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0x7FFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def value_noise(X, Z, scale, seed):
    x = X * scale
    z = Z * scale
    ix = np.floor(x).astype(np.int64)
    iz = np.floor(z).astype(np.int64)
    fx = x - ix
    fz = z - iz
    u = fx * fx * (3 - 2 * fx)
    v = fz * fz * (3 - 2 * fz)
    a = hash2(ix, iz, seed)
    b = hash2(ix + 1, iz, seed)
    c = hash2(ix, iz + 1, seed)
    d = hash2(ix + 1, iz + 1, seed)
    return a * (1 - u) * (1 - v) + b * u * (1 - v) + c * (1 - u) * v + d * u * v


def fbm(X, Z, scale, seed, octaves=3):
    s = 0.0
    amp = 0.5
    tot = 0.0
    for o in range(octaves):
        s = s + amp * value_noise(X, Z, scale * (2 ** o), seed + o * 17)
        tot += amp
        amp *= 0.5
    return s / tot


# ---------------- camera (from projection json) ----------------
proj = json.loads(PROJ.read_text(encoding="utf-8"))
cam = proj["camera"]
pitch = math.radians(cam["pitch_deg"])
fov = math.radians(cam["fov_deg"])
dist = cam["distance"]
target = np.array(cam["target"], dtype=np.float64)
cam_pos = target + np.array([0.0, math.sin(pitch) * dist, math.cos(pitch) * dist])
cam_fwd = (target - cam_pos)
cam_fwd /= np.linalg.norm(cam_fwd)
cam_right = np.array([1.0, 0.0, 0.0])
cam_up = np.cross(cam_right, cam_fwd)
focal = 270.0 / math.tan(fov * 0.5)
PLANE_Y = float(proj["plane_y"])
assert abs(cam_pos[0] - cam["position"][0]) < 1e-3 and abs(cam_pos[2] - cam["position"][2]) < 1e-2, (cam_pos, cam["position"])

ys, xs = np.mgrid[0:H, 0:W].astype(np.float64)
ndx = (xs + 0.5 - 480.0) / focal
ndy = -(ys + 0.5 - 270.0) / focal
rx = cam_fwd[0] + ndx * cam_right[0] + ndy * cam_up[0]
ry = cam_fwd[1] + ndx * cam_right[1] + ndy * cam_up[1]
rz = cam_fwd[2] + ndx * cam_right[2] + ndy * cam_up[2]
t = (PLANE_Y - cam_pos[1]) / ry
X = cam_pos[0] + t * rx
Z = cam_pos[2] + t * rz


def world_to_px(wx, wz):
    p = np.array([wx, PLANE_Y, wz])
    d = p - cam_pos
    depth = d @ cam_fwd
    return 480.0 + focal * (d @ cam_right) / depth, 270.0 - focal * (d @ cam_up) / depth, depth


# 校验反投影与 Godot dump 的棋盘角点一致
for key in ["0,0", "8,0", "0,4", "8,4"]:
    c, r = (int(v) for v in key.split(","))
    ex, ey, _ = world_to_px(-8.0 + 2.0 * c, -4.0 + 2.0 * r)
    gx, gy = proj["corners"][key]
    assert abs(ex - gx) < 0.2 and abs(ey - gy) < 0.2, (key, ex, ey, gx, gy)
# 反向检查：屏幕角点解回世界坐标
for key in ["0,0", "8,4"]:
    gx, gy = proj["corners"][key]
    ix, iy = int(round(gx)), int(round(gy))
    c, r = (int(v) for v in key.split(","))
    wx, wz = -8.0 + 2.0 * c, -4.0 + 2.0 * r
    assert abs(X[iy, ix] - wx) < 0.15 and abs(Z[iy, ix] - wz) < 0.15, (key, X[iy, ix], Z[iy, ix])

B = {k: v for k, v in R.items()}
roles = np.full((H, W), -1, dtype=np.int16)

# ---------------- masks ----------------
side_w = 1.06 + 0.30 * (value_noise(X, Z, 0.85, 11) - 0.5)
top_wave = 0.06 * np.sin(X * 1.15 + 0.6) + 0.05 * (value_noise(X, np.zeros_like(Z), 0.8, 23) - 0.5)
bottom_wave = 0.06 * np.sin(X * 0.95 + 1.5) + 0.05 * (value_noise(X, np.zeros_like(Z), 0.7, 29) - 0.5)
Z_TOP = -5.38
Z_BOT = 4.80
inside = (
    (X > -(8.0 + side_w)) & (X < (8.0 + side_w))
    & (Z > (Z_TOP + top_wave)) & (Z < (Z_BOT + bottom_wave))
)
# 水池足迹避让（3D 水池在左下；含外圈石块 + 0.35m 缓冲）
pond_excl = ((X + 10.95) / 2.15) ** 2 + ((Z - 4.15) / 2.90) ** 2 < 1.0
inside &= ~pond_excl
inboard = inside & (X >= -8.0) & (X <= 8.0) & (Z >= -4.0) & (Z <= 4.0)
rim = inside & ~inboard

h1 = hash2(xs.astype(np.int64), ys.astype(np.int64), 31)
# ---------------- rim: grass field ----------------
rn = fbm(X, Z, 0.62, 21, 3)
rn2 = value_noise(X, Z, 1.55, 22)
rim_role = np.full((H, W), B["grassMid"], dtype=np.int16)
rim_role[rn < 0.46] = B["grassLo"]
rim_role[rn < 0.34] = B["grassDeep"]
rim_role[rn > 0.57] = B["grassHi"]
# small patches of moss / worn sand near outer edge (kept sparse)
worn = (rn2 > 0.79) & (h1 > 0.45)
rim_role[worn & (value_noise(X, Z, 3.2, 33) > 0.55)] = B["sandDeep"]

roles[rim] = rim_role[rim]

# ---------------- top walkway: cobble/sand path from stairs to board ----------------
path_half = 1.82 + 0.10 * np.sin(Z * 1.9 + 0.4)
in_path_x = np.abs(X) < path_half
edge_soft = path_half - np.abs(X) + 0.22 * (value_noise(X, Z, 2.4, 41) - 0.5)
path_mask = inside & in_path_x & (Z < -3.48 + 0.18 * (value_noise(X, Z, 1.8, 43) - 0.5))
path_mask &= (edge_soft > 0.12)
# cobble grid in world space (staggered)
tile_w, tile_h = 0.62, 0.46
rowf = (Z - Z_TOP) / tile_h
ri = np.floor(rowf)
fx = (X + (ri % 2) * 0.31) / tile_w
ci = np.floor(fx)
fx = fx - ci
fy = rowf - ri
joint = (fx < 0.085) | (fy < 0.11)
th = hash2(ci.astype(np.int64), ri.astype(np.int64), 47)
path_role = np.full((H, W), B["pathA"], dtype=np.int16)
path_role[th > 0.55] = B["pathB"]
path_role[(th > 0.82) & (fy < 0.42)] = B["pathHi"]
path_role[joint] = B["pathJoint"]
path_role[(th < 0.18) & (~joint)] = B["pathJoint"]
path_role[joint & (h1 > 0.72)] = B["grassLo"]
# path fades into board sand at its southern end
fade_zone = path_mask & (Z > -4.25)
fade_n = value_noise(X, Z, 2.1, 53)
path_role[fade_zone & (fade_n > 0.44 + (Z - (-4.25)) * 1.4)] = np.where(
    ((np.floor((X + 8) / 2) + np.floor((Z + 4) / 2)) % 2 == 0)[fade_zone & (fade_n > 0.44 + (Z - (-4.25)) * 1.4)],
    B["sandA"], B["sandB"])
roles[path_mask] = path_role[path_mask]
# tufts on path edges
path_edge_band = inside & (np.abs(np.abs(X) - path_half) < 0.22) & (Z < -3.6)
tuft = path_edge_band & (value_noise(X, Z, 2.7, 59) > 0.55) & (h1 > 0.4)
roles[tuft] = np.where(rn[tuft] > 0.5, B["grassHi"], B["grassMid"])

# ---------------- board sand ----------------
col = np.clip(np.floor((X + 8.0) / 2.0), 0, 7).astype(np.int16)
row = np.clip(np.floor((Z + 4.0) / 2.0), 0, 3).astype(np.int16)
even = ((col + row) % 2 == 0)
board_role = np.where(even, B["sandA"], B["sandB"]).astype(np.int16)

# sparse warm/cool drifts: low-key 2-6px clusters, keep checker readable
n1 = fbm(X, Z, 0.55, 61, 2)
n2 = fbm(X, Z, 1.55, 62, 2)
# gentle lighter drifts on odd cells / warm drifts on even cells (small coverage)
board_role[(n1 > 0.62) & even] = B["sandB"]
board_role[(n1 > 0.66) & ~even] = B["sandA"]
# small darker drift patches, very sparse
board_role[(n1 < 0.29) & (n2 > 0.54)] = B["sandLo"]
board_role[(n2 < 0.17) & (n1 > 0.55)] = B["sandDeep"]

# moss/grass creep from the board border (organic, world-space)
bdist = np.minimum(np.minimum(X + 8.0, 8.0 - X), np.minimum(Z + 4.0, 4.0 - Z))
creep_noise = value_noise(X, Z, 1.45, 71) * value_noise(X, Z, 0.55, 72)
creep_fine = value_noise(X, Z, 3.8, 74)
creep = (bdist < 0.16 + 0.72 * creep_noise) & (creep_noise > 0.24) & (creep_fine > 0.38) & (bdist >= 0.0)
# keep top center entrance cleaner where path fades in
creep &= ~((np.abs(X) < 2.25) & (Z < -3.35))
cn = value_noise(X, Z, 2.2, 73)
creep_role = np.where(cn > 0.62, B["grassHi"], np.where(cn < 0.36, B["grassLo"], B["grassMid"]))
board_role[creep] = creep_role[creep]
roles[inboard] = board_role[inboard]

# ---------------- rim re-apply where path/board not (path already applied) ----------------
# re-apply rim grass to pixels not in path and not inboard (already set; path overwrote its part)
# add rim flowers and grass tufts in rim (skip path)
rim_avail = rim & ~path_mask

rng = np.random.default_rng(20261225)


def put_px(sx, sy, role):
    if 0 <= sx < W and 0 <= sy < H and roles[sy, sx] >= 0 and not path_mask[sy, sx]:
        roles[sy, sx] = role


# scattered flowers in rim (world positions -> screen)
flower_roles = [B["flowerW"], B["flowerY"], B["flowerY"], B["flowerP"], B["flowerW2"], B["flowerB"]]
n_flowers = 0
for _ in range(900):
    if n_flowers >= 34:
        break
    wx = rng.uniform(-9.3, 9.3)
    wz = rng.uniform(-5.5, 4.95)
    sx, sy, _ = world_to_px(wx, wz)
    sx, sy = int(round(sx)), int(round(sy))
    if not (10 < sx < W - 10 and 10 < sy < H - 10):
        continue
    if not rim_avail[sy, sx]:
        continue
    # 1-2 px cluster of flower, with a dark leaf pixel below
    fr = flower_roles[int(rng.integers(0, len(flower_roles)))]
    put_px(sx, sy, fr)
    if rng.random() < 0.6:
        put_px(sx + 1, sy, fr)
    if rng.random() < 0.35:
        put_px(sx, sy + 1, fr if rng.random() < 0.5 else B["grassDeep"])
    if rng.random() < 0.7:
        put_px(sx + int(rng.integers(-1, 2)), sy + 2, B["grassDeep"])
    if rng.random() < 0.45:
        put_px(sx - 1, sy + 1, B["grassHi"])
    n_flowers += 1

# bigger flower patch clusters on top rim corners and side rims
patch_centers = [(-4.0, -5.05), (-6.6, -4.95), (4.1, -5.0), (6.5, -4.9), (-8.75, -1.2), (-8.8, 1.9),
                 (8.75, -1.6), (8.75, 0.8), (-6.5, 4.55), (-3.9, 4.6), (4.0, 4.6), (6.7, 4.5), (0.6, -5.1)]
for (wx, wz) in patch_centers:
    for _ in range(int(rng.integers(4, 8))):
        ox, oz = rng.uniform(-0.42, 0.42), rng.uniform(-0.22, 0.22)
        sx, sy, _ = world_to_px(wx + ox, wz + oz)
        sx, sy = int(round(sx)), int(round(sy))
        if 0 <= sx < W and 0 <= sy < H and rim_avail[sy, sx]:
            fr = [B["flowerW"], B["flowerY"], B["flowerW2"], B["flowerP"]][int(rng.integers(0, 4))]
            put_px(sx, sy, fr)
            if rng.random() < 0.5:
                put_px(sx + 1, sy, fr)
            put_px(sx, sy + 1, B["grassDeep"])
            put_px(sx - 1, sy + 1, B["grassHi"])

# grass tufts along rim outer boundary and edges: 2-3px hand-painted clusters, low density
for _ in range(300):
    wx = rng.uniform(-9.5, 9.5)
    wz = rng.uniform(-5.55, 4.95)
    sx, sy, _ = world_to_px(wx, wz)
    sx, sy = int(round(sx)), int(round(sy))
    if not (2 <= sx < W - 2 and 2 <= sy < H - 2):
        continue
    if not rim_avail[sy, sx]:
        continue
    if value_noise(np.array(wx), np.array(wz), 2.4, 37) < 0.52:
        continue
    # base 2-3 px cluster
    put_px(sx, sy, B["grassMid"] if rng.random() < 0.6 else B["grassLo"])
    put_px(sx + 1, sy, B["grassHi"] if rng.random() < 0.7 else B["grassMid"])
    if rng.random() < 0.55:
        put_px(sx if rng.random() < 0.5 else sx + 1, sy - 1, B["grassTip"] if rng.random() < 0.45 else B["grassHi"])
    if rng.random() < 0.3:
        put_px(sx + 2, sy + 1, B["grassLo"])

# ---------------- board details: cracks, pebbles, flowers/moss ----------------
# cracks as world-space polylines converted to screen pixels
crack_paths = [
    [(-6.7, -3.1), (-6.2, -2.4), (-5.4, -2.2), (-5.0, -1.5), (-4.2, -1.35)],
    [(2.6, -2.4), (3.2, -1.8), (3.9, -1.5), (4.5, -0.7)],
    [(-2.2, 0.2), (-1.5, 0.7), (-1.1, 1.5), (-0.2, 1.85)],
    [(5.6, 1.5), (6.1, 2.2), (6.8, 2.5), (7.0, 3.2)],
    [(-7.0, 2.2), (-6.3, 2.7), (-5.85, 3.4)],
    [(0.9, -3.3), (1.6, -2.95), (2.25, -3.0)],
]
for path in crack_paths:
    pts = []
    for (x0, z0), (x1, z1) in zip(path, path[1:]):
        steps = max(2, int(math.hypot(x1 - x0, z1 - z0) / 0.06))
        for i in range(steps):
            tt = i / steps
            wx = x0 + (x1 - x0) * tt
            wz = z0 + (z1 - z0) * tt + 0.07 * math.sin(tt * 9.0 + x0)
            # small fork/branch noise
            sx, sy, _ = world_to_px(wx, wz)
            pts.append((int(round(sx)), int(round(sy))))
    for i, (sx, sy) in enumerate(pts):
        if 0 <= sx < W and 0 <= sy < H and inboard[sy, sx]:
            if (i + sx) % 7 == 3:
                continue
            roles[sy, sx] = B["sandLo"]
            if i % 5 == 0 and sx + 1 < W and inboard[sy, sx + 1]:
                roles[sy, sx + 1] = B["sandDeep"]

SAND_ROLES = (B["sandA"], B["sandB"], B["sandLite"], B["sandLo"], B["sandDeep"])
# hand-placed short sand ripple / wind dabs (1px, low contrast, kept away from cell centers)
mark_defs = [
    (-6.2, -2.6, 0.80, 0.07, "lo"), (-3.1, -1.0, 0.70, 0.06, "lite"), (-5.2, 1.6, 0.75, 0.07, "lo"),
    (1.9, -1.8, 0.85, 0.07, "lo"), (3.4, 0.9, 0.70, 0.06, "lo"), (5.7, -2.4, 0.75, 0.06, "lite"),
    (6.3, 2.6, 0.80, 0.07, "lo"), (-1.4, 3.0, 0.70, 0.06, "lo"), (-6.9, 3.2, 0.60, 0.06, "lite"),
    (0.4, -3.4, 0.70, 0.05, "lo"), (2.8, -3.4, 0.60, 0.05, "lite"), (-4.2, -3.4, 0.70, 0.06, "lo"),
    (-2.6, -2.9, 0.60, 0.06, "lite"), (4.8, 1.9, 0.70, 0.06, "lo"), (-4.9, -0.4, 0.60, 0.06, "lo"),
    (1.2, 1.7, 0.80, 0.07, "lite"), (-7.2, -3.3, 0.60, 0.05, "lo"), (6.8, -0.2, 0.70, 0.06, "lo"),
]
for wx, wz, ln, amp, kind in mark_defs:
    for i in range(int(ln / 0.10)):
        xx = wx + i * 0.10
        zz = wz + amp * math.sin(i * 0.55 + wx)
        sx, sy, _ = world_to_px(xx, zz)
        sx, sy = int(round(sx)), int(round(sy))
        if 0 <= sx < W and 0 <= sy < H and inboard[sy, sx]:
            r = roles[sy, sx]
            if r in (B["sandA"], B["sandB"], B["sandLite"], B["sandLo"], B["sandDeep"]):
                roles[sy, sx] = B["sandLo"] if kind == "lo" else B["sandLite"]

rngm = np.random.default_rng(20261226)
centers_all = [(-7.0 + 2.0 * c, -3.0 + 2.0 * r) for r in range(4) for c in range(8)]
for _ in range(46):
    wx = float(rngm.uniform(-7.3, 6.4))
    wz = float(rngm.uniform(-3.4, 2.9))
    if min(math.hypot(wx - cx, wz - cz) for cx, cz in centers_all) < 0.62:
        continue
    ln = float(rngm.uniform(0.5, 0.95))
    amp = float(rngm.uniform(0.04, 0.08))
    kind = "lo" if rngm.random() < 0.7 else "lite"
    phase = float(rngm.uniform(0, 6.28))
    for i in range(int(ln / 0.10)):
        xx = wx + i * 0.10
        zz = wz + amp * math.sin(i * 0.6 + phase)
        sx, sy, _ = world_to_px(xx, zz)
        sx, sy = int(round(sx)), int(round(sy))
        if 0 <= sx < W and 0 <= sy < H and inboard[sy, sx]:
            r = roles[sy, sx]
            if r in SAND_ROLES:
                roles[sy, sx] = B["sandLo"] if kind == "lo" else B["sandLite"]

# pebbles: world positions; avoid cell centers (units stand there) and cracks
centers = centers_all
n_peb = 0
for _ in range(800):
    if n_peb >= 38:
        break
    wx = rng.uniform(-7.75, 7.75)
    wz = rng.uniform(-3.75, 3.75)
    if min(math.hypot(wx - cx, wz - cz) for cx, cz in centers) < 0.52:
        continue
    sx, sy, depth = world_to_px(wx, wz)
    sx, sy = int(round(sx)), int(round(sy))
    if not (2 <= sx < W - 2 and 2 <= sy < H - 2) or not inboard[sy, sx]:
        continue
    if any(roles[sy, sx] in (B["sandLo"], B["sandDeep"]) for _ in [0] if False):
        pass
    size = int(rng.integers(2, 5))
    # draw rounded 1-2 row pebble with highlight top-left, shadow bottom-right
    bw = size
    bh = max(1, size - 1)
    for yy in range(bh):
        for xx in range(bw):
            if yy == 0 and (xx == 0 or xx == bw - 1) and bw > 2:
                continue
            if yy == bh - 1 and bw > 3 and xx in (0, bw - 1):
                continue
            px_, py_ = sx + xx, sy + yy
            if px_ < W and py_ < H and inboard[py_, px_]:
                roles[py_, px_] = B["pebble"]
    roles[sy, sx] = B["pebbleHi"] if (sx + 1 < W and inboard[sy, sx + 1]) else B["pebble"]
    if sx + bw - 1 < W and sy + bh - 1 < H and inboard[sy + bh - 1, sx + bw - 1]:
        roles[sy + bh - 1, sx + bw - 1] = B["pebbleLo"]
    if sy + 1 < H and sx + 1 < W and inboard[sy + 1, sx + 1] and rng.random() < 0.5:
        roles[sy + 1, sx + 1] = B["pebbleLo"]
    n_peb += 1

# tiny grass tufts inside board near edges (creep already covers most); add sparse blades
for _ in range(420):
    wx = rng.uniform(-7.95, 7.95)
    wz = rng.uniform(-3.95, 3.95)
    bd = min(wx + 8.0, 8.0 - wx, wz + 4.0, 4.0 - wz)
    if bd > 0.9:
        continue
    if abs(wx) < 2.2 and wz < -3.3:
        continue
    if value_noise(np.array(wx), np.array(wz), 1.6, 77) < 0.44:
        continue
    sx, sy, _ = world_to_px(wx, wz)
    sx, sy = int(round(sx)), int(round(sy))
    if 1 <= sx < W - 1 and 2 <= sy < H and inboard[sy, sx]:
        r = [B["grassMid"], B["grassHi"], B["grassLo"], B["grassDeep"]][int(rng.integers(0, 4))]
        roles[sy, sx] = r
        if rng.random() < 0.5 and inboard[sy - 1, sx]:
            roles[sy - 1, sx] = B["grassHi"]
        if rng.random() < 0.35 and inboard[sy, sx + 1]:
            roles[sy, sx + 1] = B["grassLo"]
        if rng.random() < 0.12 and inboard[sy - 1, sx]:
            roles[sy - 1, sx] = [B["flowerW"], B["flowerY"], B["flowerP"]][int(rng.integers(0, 3))]

# a few tiny flowers tucked in board edge grass
for _ in range(80):
    wx = rng.uniform(-7.9, 7.9)
    wz = rng.uniform(-3.9, 3.9)
    bd = min(wx + 8.0, 8.0 - wx, wz + 4.0, 4.0 - wz)
    if bd > 0.35:
        continue
    sx, sy, _ = world_to_px(wx, wz)
    sx, sy = int(round(sx)), int(round(sy))
    if 1 <= sx < W - 1 and 1 <= sy < H - 1 and inboard[sy, sx] and roles[sy, sx] >= B["grassMid"] and roles[sy, sx] <= B["grassTip"]:
        roles[sy, sx] = [B["flowerW"], B["flowerY"], B["flowerP"], B["flowerW2"]][int(rng.integers(0, 4))]

# ---- corner & edge grass tufts / pebble clusters / small flowers inside board (adds readable pixel detail, away from cell centers) ----
def board_px(wx, wz):
    sx, sy, _ = world_to_px(wx, wz)
    sx, sy = int(round(sx)), int(round(sy))
    if 2 <= sx < W - 2 and 3 <= sy < H - 2 and inboard[sy, sx]:
        return sx, sy
    return None


def draw_tuft(sx, sy, big=False, flower=None):
    # 3-5px tall, 3-5px wide hard-pixel tuft
    w = 5 if big else 3
    for i in range(w):
        if 0 <= sx + i < W and roles[sy, sx + i] in SAND_ROLES:
            roles[sy, sx + i] = B["grassDeep"] if i in (0, w - 1) else B["grassLo"]
    for i in range(1, w - 1):
        if roles[sy - 1, sx + i] in SAND_ROLES:
            if big:
                roles[sy - 1, sx + i] = B["grassLo"] if i in (1, w - 2) else B["grassMid"]
            else:
                roles[sy - 1, sx + i] = B["grassMid"] if i == 1 else B["grassHi"]
        if big and roles[sy - 2, sx + i] in SAND_ROLES:
            roles[sy - 2, sx + i] = B["grassHi"] if i in (2, 3) else B["grassMid"]
    if big and roles[sy - 3, sx + 2] in SAND_ROLES:
        roles[sy - 3, sx + 2] = B["grassTip"]
    if big and roles[sy - 2, sx + 1] in SAND_ROLES:
        roles[sy - 2, sx + 1] = B["grassHi"]
    if flower is not None:
        fy = sy - (4 if big else 3)
        fx = sx + (2 if big else 1)
        if roles[fy, fx] in SAND_ROLES:
            roles[fy, fx] = flower
            if big and roles[fy, fx + 1] in SAND_ROLES:
                roles[fy, fx + 1] = flower


# 7×3=21 internal grid intersections: tufts on most, small pebble cluster on some
for iz, zg in enumerate((-2.0, 0.0, 2.0)):
    for ix, xg in enumerate((-6.0, -4.0, -2.0, 0.0, 2.0, 4.0, 6.0)):
        hv = float(hash2(np.array(ix), np.array(iz), 101))
        hv2 = float(hash2(np.array(ix), np.array(iz), 103))
        ox = (hv - 0.5) * 0.22
        oz = (hv2 - 0.5) * 0.16
        p = board_px(xg + ox, zg + oz)
        if p is None:
            continue
        sx, sy = p
        if roles[sy, sx] not in SAND_ROLES:
            continue
        if iz == 0 and ix in (3,):  # keep exact center of board a bit cleaner
            continue
        if hv < 0.42:
            # small pebble pair
            roles[sy, sx] = B["pebble"]
            roles[sy, sx + 1] = B["pebbleHi"] if roles[sy, sx + 1] in SAND_ROLES else roles[sy, sx + 1]
            roles[sy + 1, sx] = B["pebbleLo"] if roles[sy + 1, sx] in SAND_ROLES else roles[sy + 1, sx]
            if roles[sy, sx + 2] in SAND_ROLES:
                roles[sy, sx + 2] = B["pebble"]
            if roles[sy + 1, sx + 2] in SAND_ROLES:
                roles[sy + 1, sx + 2] = B["pebbleLo"]
        else:
            fl = None
            if hv2 < 0.28:
                fl = [B["flowerW"], B["flowerY"], B["flowerP"], B["flowerW2"]][int(hv * 40) % 4]
            draw_tuft(sx, sy, big=(hv > 0.72), flower=fl)

# extra tufts/flowers along horizontal cell boundary lines (z = -2,0,2) not right at intersections
for _ in range(190):
    wx = rng.uniform(-7.4, 7.4)
    zg = [-2.0, 0.0, 2.0][int(rng.integers(0, 3))] + rng.uniform(-0.08, 0.08)
    if min(abs(wx - gx) for gx in (-6, -4, -2, 0, 2, 4, 6)) < 0.55:
        continue
    p = board_px(wx, zg)
    if p is None:
        continue
    sx, sy = p
    if roles[sy, sx] not in SAND_ROLES:
        continue
    hv = float(hash2(np.array(int(wx * 100)), np.array(int(zg * 100)), 107))
    if hv < 0.35:
        continue
    fl = [B["flowerW"], B["flowerY"], B["flowerP"], B["flowerW2"]][int(hv * 100) % 4] if hv > 0.74 else None
    draw_tuft(sx, sy, big=(hv > 0.76), flower=fl)

# small flower clusters tucked in board-edge creep grass
for _ in range(240):
    wx = rng.uniform(-7.9, 7.9)
    wz = rng.uniform(-3.9, 3.9)
    bd = min(wx + 8.0, 8.0 - wx, wz + 4.0, 4.0 - wz)
    if bd > 0.85:
        continue
    if abs(wx) < 2.2 and wz < -3.3:
        continue
    p = board_px(wx, wz)
    if p is None:
        continue
    sx, sy = p
    if not (B["grassMid"] <= roles[sy, sx] <= B["grassTip"]):
        continue
    hv = float(hash2(np.array(int(wx * 100)), np.array(int(wz * 100)), 109))
    if hv < 0.56:
        continue
    fl = [B["flowerW"], B["flowerY"], B["flowerP"], B["flowerW2"]][int(hv * 100) % 4]
    roles[sy, sx] = fl
    if hv > 0.8 and roles[sy, sx + 1] in (B["grassMid"], B["grassHi"], B["grassLo"], B["grassDeep"]):
        roles[sy, sx + 1] = fl

# ---------------- outside boundary fringe: scatter grass/flower pixels on 3D paver ----------------
# dilate inside mask by 2px; scatter selected pixels with probability decreasing by distance
fringe = np.zeros((H, W), bool)
only_inside = inside.copy()
for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1)):
    shifted = np.zeros_like(only_inside)
    ys0, ys1 = max(0, dy), H + min(0, dy)
    xs0, xs1 = max(0, dx), W + min(0, dx)
    shifted[ys0:ys1, xs0:xs1] = only_inside[ys0 - dy:ys1 - dy, xs0 - dx:xs1 - dx]
    fringe |= shifted & ~only_inside
# do not fringe into pond exclusion? pond is allowed to have some grass at its outer rim
fh = hash2(xs.astype(np.int64), ys.astype(np.int64), 91)
fringe_sel = fringe & (fh > 0.80)
roles[fringe_sel] = np.where(rn[fringe_sel] > 0.5, B["grassHi"], B["grassMid"])
# sparse warm tips in fringe (no white dust)
fringe_tip = fringe & (fh > 0.975) & (value_noise(X, Z, 2.6, 93) > 0.5)
roles[fringe_tip] = B["grassTip"]


# ---------------- colorize ----------------
def bayer4(h, w):
    b = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], dtype=np.float64) / 16.0 + 0.5 / 16.0
    return np.tile(b, (h // 4 + 1, w // 4 + 1))[:h, :w]


BAYER = bayer4(H, W)
# 2×2 像素簇的块状噪声（硬边像素簇，替代 1px 有序抖动噪点）
_bx = (xs // 2) * 2 + 0.5
_by = (ys // 2) * 2 + 0.5
_bn = value_noise(_bx, _by, 0.17, 131)
BLOCK_HI = _bn >= np.quantile(_bn[inboard], 0.57)   # 约 43% 的 2px 硬边色块


def colorize(pal, mode):
    lut = np.zeros((len(R), 3), np.uint8)
    for k, i in B.items():
        lut[i] = pal[k]
    rgb = np.zeros((H, W, 3), np.uint8)
    valid = roles >= 0
    rgb[valid] = lut[roles[valid]]
    odd_cells = inboard & (~even)
    sb = (roles == B["sandB"]) & odd_cells
    if mode == "dusk":
        # 黄昏棋盘格：奇数格用 2×2 像素簇 #e2b570 叠在 #c9884b 上（对比≈+12 亮度）
        rgb[sb & BLOCK_HI] = pal["sandLite"]
        rgb[sb & ~BLOCK_HI] = pal["sandA"]
    else:
        # 白天棋盘格：奇数格用 2×2 像素簇 #cfa055 叠在 #e2b570 上（格间对比≈+12~14 亮度 + 块状像素纹理）
        rgb[sb & BLOCK_HI] = pal["sandLo"]
        rgb[sb & ~BLOCK_HI] = pal["sandB"]
    alpha = np.where(valid, 255, 0).astype(np.uint8)
    return np.dstack([rgb, alpha])


for mode, pal in (("day", DAY), ("dusk", DUSK)):
    rgba = colorize(pal, mode)
    img = Image.fromarray(rgba, "RGBA")
    img.save(OUT / f"board_overlay_{mode}.png")
    used = np.unique(rgba[rgba[..., 3] > 0][:, :3], axis=0)
    print("overlay", mode, "opaque px", int((rgba[..., 3] > 0).sum()), "colors", len(used), "all in master:", all(tuple(c) in MASTER_SET for c in used))
print("projection check ok")
