#!/usr/bin/env python3
"""pixel45 (v4) 资产：项目 master64 色板 + 去噪低分辨率 3D 贴图 + 清理后的 2.5D sprite（日/黄昏）+ 小尺寸可读像素旗。
全部输出在 pixel45/src/；不改主工程。
"""
from __future__ import annotations
import re, json, math
from pathlib import Path
from collections import deque
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
PARENT = HERE.parent  # hd2d-board-960
ROOT = HERE.parents[3]  # repo root
CAND_OLD = PARENT / "ai_candidates"
CAND_NEW = HERE / "ai_candidates"
SRC = HERE / "src"
TEX = SRC / "textures"
SPR = SRC / "sprites"
SPR_D = SRC / "sprites_dusk"
for d in (TEX, SPR, SPR_D):
    d.mkdir(parents=True, exist_ok=True)

# ---------------- master 64 palette ----------------
MASTER = []
for line in (ROOT / "assets/palette.gpl").read_text(encoding="utf-8", errors="ignore").splitlines():
    m = re.match(r"\s*(\d+)\s+(\d+)\s+(\d+)", line)
    if m:
        MASTER.append(tuple(int(v) for v in m.groups()))
assert len(MASTER) == 64, len(MASTER)
MASTER_NP = np.array(MASTER, dtype=np.float32)


def labs(rgb: np.ndarray) -> np.ndarray:
    c = rgb.astype(np.float64) / 255.0
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    m = np.array([[0.4124564, 0.3575761, 0.1804375], [0.2126729, 0.7151522, 0.0721750], [0.0193339, 0.1191920, 0.9503041]])
    xyz = (c @ m.T) / np.array([0.95047, 1.0, 1.08883])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], axis=-1)


MASTER_LAB = labs(MASTER_NP)


def snap_master(rgb: np.ndarray) -> np.ndarray:
    h, w, _ = rgb.shape
    flat = rgb.reshape(-1, 3).astype(np.float32)
    out = np.empty_like(flat)
    for i in range(0, len(flat), 50000):
        ch = flat[i:i + 50000]
        d = ((labs(ch)[:, None, :] - MASTER_LAB[None, :, :]) ** 2).sum(axis=2)
        out[i:i + 50000] = MASTER_NP[d.argmin(axis=1)]
    return out.reshape(h, w, 3).astype(np.uint8)


def hx(h: str):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def crop_center(im: Image.Image, side: int, cx=0.5, cy=0.5) -> Image.Image:
    w, h = im.size
    x0 = max(0, min(w - side, int(w * cx - side / 2)))
    y0 = max(0, min(h - side, int(h * cy - side / 2)))
    return im.crop((x0, y0, x0 + side, y0 + side))


def wrap_blend(arr: np.ndarray, band=12) -> np.ndarray:
    h, w, _ = arr.shape
    a = arr.astype(np.float32)
    yy, xx = np.mgrid[0:h, 0:w]
    dx = np.minimum(xx, w - 1 - xx)
    dy = np.minimum(yy, h - 1 - yy)
    pad = band * 2
    padded = np.pad(a, ((pad, pad), (pad, pad), (0, 0)), mode="wrap")
    blur = np.asarray(Image.fromarray(padded.astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius=band * 0.35))).astype(np.float32)[pad:-pad, pad:-pad]
    wx = np.clip(1 - dx / band, 0, 1)
    wy = np.clip(1 - dy / band, 0, 1)
    m = np.maximum(wx, wy)[..., None]
    return (a * (1 - m) + blur * m).clip(0, 255)


def grade(arr: np.ndarray, bright=1.0, contrast=1.0, tint=(1.0, 1.0, 1.0)) -> np.ndarray:
    a = arr.astype(np.float32) * np.array(tint, dtype=np.float32)
    m = a.reshape(-1, 3).mean(0)
    a = (a - m) * contrast + m
    return np.clip(a * bright, 0, 255)


# ---------------- clean low-res opaque textures ----------------
def make_texture(name: str, src: str, size: int, crop=0.95, bright=1.0, contrast=1.0, tint=(1, 1, 1), wrap=10):
    im = Image.open(CAND_OLD / src).convert("RGB")
    side = int(min(im.size) * crop)
    crop_im = crop_center(im, side, 0.5, 0.5).resize((size, size), Image.Resampling.BOX)
    arr = np.asarray(crop_im).astype(np.float32)
    arr = grade(arr, bright, contrast, tint)
    if wrap:
        arr = wrap_blend(arr, wrap)
    out = snap_master(arr.clip(0, 255))
    Image.fromarray(out).save(TEX / name)
    print("tex", name, out.shape[:2], "colors", len(Image.fromarray(out).getcolors(maxcolors=9999) or []))


# ---------------- sprite cutout ----------------
def cutout(src: Path, tol=26.0) -> Image.Image:
    im = Image.open(src).convert("RGB")
    arr = np.asarray(im).astype(np.float32)
    border = np.concatenate([arr[:8].reshape(-1, 3), arr[-8:].reshape(-1, 3), arr[:, :8].reshape(-1, 3), arr[:, -8:].reshape(-1, 3)])
    bg = np.median(border, axis=0)
    diff = np.sqrt(((arr - bg) ** 2).sum(axis=2))
    cand = (diff < tol).astype(np.uint8) * 255
    cand_rgb = Image.fromarray(np.dstack([cand, cand, cand]), "RGB")
    for xy in [(0, 0), (im.width - 1, 0), (0, im.height - 1), (im.width - 1, im.height - 1)]:
        if cand_rgb.getpixel(xy)[0] == 255:
            ImageDraw.floodfill(cand_rgb, xy, (128, 128, 128), thresh=0)
    filled = np.asarray(cand_rgb)
    bgmask = (filled[..., 0] == 128) & (filled[..., 1] == 128)
    # 清除封闭背景口袋（背景色非常平：dist<6），不会吃掉带色的花/高光
    bgmask |= (diff < 6.0)
    alpha = np.where(bgmask, 0, 255).astype(np.uint8)
    rgba = np.dstack([arr.astype(np.uint8), alpha])
    ys, xs = np.where(alpha > 0)
    return Image.fromarray(rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1], "RGBA")


def remove_small_components(rgba: np.ndarray, min_size=8) -> np.ndarray:
    a = rgba[..., 3] > 0
    h, w = a.shape
    seen = np.zeros_like(a, bool)
    out = rgba.copy()
    for y in range(h):
        for x in range(w):
            if a[y, x] and not seen[y, x]:
                q = deque([(x, y)]); seen[y, x] = True; pts = []
                while q:
                    cx, cy = q.popleft(); pts.append((cx, cy))
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
                        nx, ny = cx + dx, cy + dy
                        if 0 <= nx < w and 0 <= ny < h and a[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True; q.append((nx, ny))
                if len(pts) < min_size:
                    for px, py in pts:
                        out[py, px] = (0, 0, 0, 0)
    return out


def make_variant(cut: Image.Image, height: int, min_comp=8) -> Image.Image:
    w0, h0 = cut.size
    width = max(1, int(round(w0 * height / h0)))
    r = cut.resize((width, height), Image.Resampling.BOX)
    arr = np.asarray(r).astype(np.uint8).copy()
    a = arr[..., 3]
    arr[..., 3] = np.where(a >= 128, 255, 0)
    arr[arr[..., 3] == 0, :3] = 0
    arr = remove_small_components(arr, min_comp)
    rgb = snap_master(arr[..., :3].astype(np.float32))
    res = np.dstack([rgb, arr[..., 3]]).astype(np.uint8)
    res[arr[..., 3] == 0, :3] = 0
    return Image.fromarray(res, "RGBA")


def dusk_grade_sprite(im: Image.Image) -> Image.Image:
    """把白天平涂 sprite 变成黄昏色板版（仍在 master64 内），避免黄昏受光规则矛盾。"""
    arr = np.asarray(im).astype(np.float32)
    a = arr[..., 3]
    rgb = arr[..., :3]
    # 色温乘子：整体压亮降绿蓝、暖高光保留；再提一点对比
    tint = np.array([0.72, 0.66, 0.78], dtype=np.float32)
    g = np.clip(rgb * tint * 0.96, 0, 255)
    # 让原本很亮的叶片/花保留一点暖色高光
    lum = (0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2])[..., None] / 255.0
    warm = np.array([1.08, 0.98, 0.80], dtype=np.float32)
    g = np.where(lum > 0.55, np.clip(rgb * (0.80 + 0.25 * (lum - 0.55) / 0.45) * warm, 0, 255), g)
    snapped = snap_master(g)
    res = np.dstack([snapped, a]).astype(np.uint8)
    res[a == 0, :3] = 0
    return Image.fromarray(res, "RGBA")


SPRITE_SPECS = [
    # key, source path, tol, [display heights in px, 1 texel = 1 screen px]
    ("tree_round", CAND_OLD / "sprite_tree_round_0.png", 26, [196, 168, 142, 118]),
    ("tree_round_b", CAND_NEW / "sprite_tree_round_b_0.png", 26, [184, 168, 156, 130, 110]),
    ("conifer", CAND_OLD / "sprite_conifer_0.png", 26, [184, 176, 156, 130, 110]),
    ("conifer_b", CAND_NEW / "sprite_conifer_b_0.png", 26, [176, 148, 122, 102]),
    ("hedge", CAND_OLD / "sprite_hedge_0.png", 24, [64, 50, 40]),
    ("hedge_b", CAND_NEW / "sprite_hedge_b_0.png", 24, [56, 44]),
    ("bush_flower", CAND_OLD / "sprite_bush_flower_0.png", 24, [66, 50, 38, 30]),
    ("bush_flower_b", CAND_NEW / "sprite_bush_flower_b_0.png", 24, [60, 46, 34]),
    ("statue", CAND_OLD / "sprite_statue_0.png", 20, [76, 60]),
    ("ivy", CAND_OLD / "sprite_ivy_0.png", 26, [64, 48, 36]),
    ("ivy_b", CAND_NEW / "sprite_ivy_b_0.png", 26, [82, 64, 48, 38]),
    ("bench", CAND_NEW / "sprite_bench_0.png", 26, [48, 40]),
    ("barrel_crate", CAND_NEW / "sprite_barrel_crate_0.png", 26, [46, 38]),
]


# ---------------- banners (screen-size pixel art, master64 only) ----------------
def make_banner_center(path: Path, dusk=False):
    W, H = 42, 74
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    RED = hx("#bc5960") if not dusk else hx("#913a52")
    RED_D = hx("#913a52") if not dusk else hx("#632240")
    RED_L = hx("#e05239") if not dusk else hx("#bc5960")
    DEEP = hx("#632240") if not dusk else hx("#3d1430")
    GOLD = hx("#e2b570") if not dusk else hx("#cfa055")
    GOLD_HI = hx("#facb68") if not dusk else hx("#e2b570")
    GOLD_LO = hx("#c9884b") if not dusk else hx("#b3633e")
    outer = [(4, 2), (37, 2), (37, 67), (21, 56), (4, 67)]
    inner = [(7, 5), (34, 5), (34, 62), (21, 53), (7, 62)]
    d.polygon(outer, fill=GOLD)
    d.polygon(inner, fill=RED)
    # cloth folds
    px = im.load()
    for y in range(H):
        for x in range(W):
            if px[x, y][3] == 0:
                continue
            if (x + (y // 10) * 2) % 9 in (0, 1):
                if px[x, y][:3] == RED:
                    px[x, y] = (*RED_L, 255)
            elif (x + (y // 10) * 2) % 9 in (4, 5):
                if px[x, y][:3] == RED:
                    px[x, y] = (*RED_D, 255)
    # border shade
    d.line([(4, 2), (4, 61)], fill=GOLD_HI, width=1)
    d.line([(37, 2), (37, 61)], fill=GOLD_LO, width=1)
    d.line([(11, 5), (34, 5)], fill=GOLD_LO, width=1)
    # maze emblem 14x14 at center (14, 24)..(27,37)
    ex, ey = 14, 23
    E1, E2 = GOLD_HI, GOLD
    # outer ring
    d.rectangle([ex, ey, ex + 13, ey + 13], outline=E1)
    # inner spiral/gate: 2px lines
    def ln(x0, y0, x1, y1, col=E2, w=1):
        d.line([(ex + x0, ey + y0), (ex + x1, ey + y1)], fill=col, width=w)
    ln(3, 3, 10, 3, E1); ln(10, 3, 10, 10, E2); ln(3, 3, 3, 9, E2)
    ln(3, 9, 8, 9, E1); ln(6, 6, 8, 6, E2); ln(6, 6, 6, 8, E2)
    d.rectangle([ex + 6, ey + 6, ex + 8, ey + 8], fill=GOLD_HI)
    # top rod shadow + swallowtail tips
    d.line([(7, 6), (34, 6)], fill=DEEP, width=1)
    d.line([(5, 67), (20, 57)], fill=GOLD_LO, width=1)
    d.line([(37, 66), (22, 57)], fill=GOLD_LO, width=1)
    d.line([(5, 67), (5, 72)], fill=GOLD, width=1)
    d.line([(36, 66), (36, 72)], fill=GOLD, width=1)
    im.save(path)


def make_banner_vertical(path: Path, dusk=False):
    W, H = 28, 54
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    RED = hx("#bc5960") if not dusk else hx("#913a52")
    RED_D = hx("#913a52") if not dusk else hx("#632240")
    RED_L = hx("#e05239") if not dusk else hx("#bc5960")
    GOLD = hx("#e2b570") if not dusk else hx("#cfa055")
    GOLD_HI = hx("#facb68") if not dusk else hx("#e2b570")
    GOLD_LO = hx("#c9884b") if not dusk else hx("#b3633e")
    DEEP = hx("#632240") if not dusk else hx("#3d1430")
    outer = [(2, 1), (25, 1), (25, 42), (14, 52), (2, 42)]
    inner = [(5, 4), (22, 4), (22, 39), (14, 47), (5, 39)]
    d.polygon(outer, fill=GOLD)
    d.polygon(inner, fill=RED)
    px = im.load()
    for y in range(H):
        for x in range(W):
            if px[x, y][3] == 0 or px[x, y][:3] != RED:
                continue
            if (x + (y // 8)) % 7 in (0, 1):
                px[x, y] = (*RED_L, 255)
            elif (x + (y // 8)) % 7 in (3, 4):
                px[x, y] = (*RED_D, 255)
    d.rectangle([5, 8, 22, 10], fill=GOLD)
    d.line([(5, 11), (22, 11)], fill=GOLD_LO)
    d.rectangle([5, 34, 22, 36], fill=GOLD)
    d.line([(5, 37), (22, 37)], fill=GOLD_LO)
    # small diamond emblem
    for dy in range(-4, 5):
        w = 4 - abs(dy)
        d.line([(14 - w, 22 + dy), (14 + w, 22 + dy)], fill=GOLD_HI if dy <= 0 else GOLD)
    d.line([(14, 19), (14, 25)], fill=GOLD_LO)
    d.line([(11, 22), (17, 22)], fill=GOLD_LO)
    d.line([(5, 4), (22, 4)], fill=DEEP)
    im.save(path)


def make_forest_wall():
    """960x150 远景林墙（1:1 屏幕像素）：给 3D 场景背后当无光照背景板，避免平涂色块/漏空。"""
    W, H = 960, 150
    bands = [(0.00, "#1f394d"), (0.35, "#285454"), (0.70, "#2a4342"), (1.00, "#182e41")]
    arr = np.zeros((H, W, 3), np.uint8)
    for y in range(H):
        t = y / (H - 1)
        for (t0, c0), (t1, c1) in zip(bands, bands[1:]):
            if t0 <= t <= t1:
                a = (t - t0) / max(1e-6, t1 - t0)
                col = tuple(int(hx(c0)[i] * (1 - a) + hx(c1)[i] * a) for i in range(3))
                break
        arr[y, :] = col
    canvas = Image.fromarray(snap_master(arr.astype(np.float32)), "RGB").convert("RGBA")
    rng = np.random.default_rng(20261225)

    def tinted(name, hgt, tint):
        im = Image.open(SPR / name).convert("RGBA")
        w = max(1, int(round(im.width * hgt / im.height)))
        im = im.resize((w, hgt), Image.Resampling.BOX)
        a = np.asarray(im).astype(np.uint8).copy()
        a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
        rgb = snap_master((a[..., :3].astype(np.float32) * np.array(tint, dtype=np.float32)).clip(0, 255))
        a[..., :3] = rgb
        a[a[..., 3] == 0] = (0, 0, 0, 0)
        return Image.fromarray(a, "RGBA")

    back = [
        ("conifer_184.png", 136, (-40, 18), (0.40, 0.56, 0.58)),
        ("tree_round_b_184.png", 142, (42, 6), (0.44, 0.60, 0.58)),
        ("conifer_b_176.png", 140, (140, 12), (0.42, 0.58, 0.58)),
        ("tree_round_196.png", 150, (214, 2), (0.44, 0.62, 0.58)),
        ("tree_round_b_184.png", 140, (318, 10), (0.42, 0.58, 0.58)),
        ("conifer_184.png", 146, (388, 8), (0.40, 0.56, 0.58)),
        ("tree_round_b_196.png" if (SPR / "tree_round_b_196.png").exists() else "tree_round_b_184.png", 152, (462, 0), (0.46, 0.63, 0.58)),
        ("tree_round_196.png", 144, (556, 8), (0.42, 0.58, 0.58)),
        ("conifer_b_176.png", 146, (628, 6), (0.42, 0.58, 0.58)),
        ("tree_round_b_184.png", 150, (702, 0), (0.46, 0.62, 0.58)),
        ("conifer_184.png", 140, (798, 10), (0.40, 0.56, 0.58)),
        ("tree_round_196.png", 146, (866, 4), (0.44, 0.60, 0.58)),
    ]
    for name, hgt, (x, y), tint in back:
        if not (SPR / name).exists():
            continue
        sp = tinted(name, hgt, tint)
        canvas.alpha_composite(sp, (int(x), int(y))) if 0 <= x and x + sp.width <= W else canvas.paste(sp, (int(x), int(y)), sp)
    # 中景矮树冠/灌木封底
    front = []
    x = -20
    while x < W:
        name = ["hedge_64.png", "bush_flower_b_60.png", "hedge_50.png", "bush_flower_60.png"][int(rng.integers(0, 4))]
        if (SPR / name).exists():
            sp = tinted(name, int(rng.integers(58, 86)), (0.36, 0.52, 0.52))
            px = max(-sp.width + 10, int(x))
            py = H - sp.height + 18
            tmp = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            tmp.alpha_composite(sp, (px, py))
            canvas.alpha_composite(tmp)
        x += 46
    # 像素叶簇高光 + 底部暗带
    a = np.asarray(canvas.convert("RGB")).copy()
    for _ in range(340):
        cx, cy = int(rng.integers(0, W - 3)), int(rng.integers(10, H - 20))
        col = [hx("#39755c"), hx("#4ca180"), hx("#458a61"), hx("#367a6e")][int(rng.integers(0, 4))]
        a[cy:cy + 2, cx:cx + 2] = col
    # 顶部/底部压边
    a[:6] = np.array(hx("#182e41"))
    a[-8:] = np.array(hx("#182e41"))
    Image.fromarray(snap_master(a.astype(np.float32))).save(TEX / "forest_wall.png")


def make_shadow_texture():
    W, H = 64, 24
    arr = np.zeros((H, W, 4), dtype=np.uint8)
    for y in range(H):
        for x in range(W):
            dx = (x + 0.5 - W / 2) / (W / 2)
            dy = (y + 0.5 - H / 2) / (H / 2)
            d = dx * dx + dy * dy
            if d <= 1.0:
                # ordered Bayer 4x4 dither: inner solid, outer checker
                b = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]][y % 4][x % 4] / 16.0
                a = 0.62 if d < 0.55 and b < 0.75 else (0.38 if b < 0.5 else 0.0)
                if a > 0:
                    arr[y, x] = (18, 28, 30, int(a * 255))
    Image.fromarray(arr, "RGBA").save(TEX / "shadow_dither.png")


def main():
    # 1) clean low-res textures (master64)
    make_texture("paver.png", "ground_03_warm_stone_0.png", 256, crop=0.98, bright=1.06, contrast=1.06, tint=(1.02, 1.0, 0.97))
    make_texture("grass.png", "kit_grass_dark_0.png", 256, crop=0.95, bright=1.08, contrast=1.06, tint=(1.22, 1.14, 1.0))
    make_texture("wall.png", "kit_wall_0.png", 128, crop=0.82, bright=1.04, contrast=1.05, tint=(1.02, 1.0, 0.98))
    make_texture("ruin.png", "kit_ruin_blocks_0.png", 128, crop=0.78, bright=1.02, contrast=1.06)
    make_texture("roof.png", "kit_roof_0.png", 128, crop=0.72, bright=0.98, contrast=1.04, tint=(0.92, 0.97, 1.0))
    make_texture("bark.png", "kit_bark_0.png", 128, crop=0.50, bright=1.0, contrast=1.05)
    make_texture("leaves.png", "kit_roundleaf_0.png", 128, crop=0.52, bright=1.0, contrast=1.06)
    # 2) sprites day + dusk
    for key, src, tol, heights in SPRITE_SPECS:
        if not src.exists():
            print("missing sprite", src); continue
        cut = cutout(src, tol)
        for h in heights:
            day = make_variant(cut, h)
            name = f"{key}_{h}.png"
            day.save(SPR / name)
            dusk_grade_sprite(day).save(SPR_D / name)
            print("sprite", name, day.size, "colors", len(set(day.convert("RGB").getdata())) if False else "")
    # 3) banners
    make_banner_center(SRC / "banner_center.png", False)
    make_banner_vertical(SRC / "banner_vertical.png", False)
    make_banner_center(SRC / "banner_center_dusk.png", True)
    make_banner_vertical(SRC / "banner_vertical_dusk.png", True)
    make_shadow_texture()
    make_forest_wall()
    print("done")


if __name__ == "__main__":
    main()
