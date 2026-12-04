# -*- coding: utf-8 -*-
"""把现有 128/256 单位重采样为 960 原生的 64/128 画布（清理版）。

相对 v1：
- 内容高 56 → 52（普通）/ 96 → 88（Boss），更接近 0.5×，减少锯齿。
- 每个单位使用共享 24/32 色板，去掉 AI 源的高频杂色。
- 二值 alpha + 清孤立像素，解决“太花太碎”。

规则：
- 普通：64×64，内容 52，脚底 60。
- Boss：128×128，内容 88，脚底 120。
- NEAREST 缩放，之后映射到共享色板。
"""

from __future__ import annotations

import glob
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
UNITS = ROOT / "assets" / "sprites" / "units"
FX = ROOT / "assets" / "sprites" / "fx"

NORMAL_CANVAS = 64
NORMAL_CONTENT = 52
NORMAL_FOOT = 60
BOSS_CANVAS = 128
BOSS_CONTENT = 88
BOSS_FOOT = 120


def content_bbox(im: Image.Image) -> tuple[int, int, int, int] | None:
    a = np.asarray(im.convert("RGBA"))
    ys, xs = np.where(a[..., 3] > 0)
    if len(xs) == 0:
        return None
    return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1


def build_palette(images: list[Image.Image], count: int) -> np.ndarray:
    cols = []
    for im in images:
        a = np.asarray(im.convert("RGBA"))
        rgb = a[..., :3][a[..., 3] > 127]
        if len(rgb):
            cols.append(rgb)
    if not cols:
        return np.zeros((count, 3), dtype=np.uint8)
    all_cols = np.concatenate(cols, axis=0)
    uniq = np.unique(all_cols, axis=0)
    if len(uniq) > 4096:
        step = max(1, len(uniq) // 4096)
        uniq = uniq[::step]
    strip = Image.fromarray(uniq.reshape(1, -1, 3))
    q = strip.quantize(colors=count, method=Image.MEDIANCUT, dither=Image.Dither.NONE)
    pal = np.array(q.getpalette()[: count * 3], dtype=np.int16).reshape(-1, 3)
    return pal


def map_palette(im: Image.Image, pal: np.ndarray) -> Image.Image:
    a = np.asarray(im.convert("RGBA")).copy()
    alpha = a[..., 3] > 127
    rgb = a[..., :3][alpha].astype(np.int32)
    if len(rgb):
        pal32 = pal.astype(np.int32)
        d = ((rgb[:, None, :] - pal32[None, :, :]) ** 2).sum(axis=2)
        idx = d.argmin(axis=1)
        a[..., :3][alpha] = pal32[idx].astype(np.uint8)
    a[..., 3] = np.where(alpha, 255, 0).astype(np.uint8)
    return Image.fromarray(a, "RGBA")


def clean_isolated(im: Image.Image) -> Image.Image:
    """把 3×3 内没有同色邻居的像素替换为邻居众数。"""
    a = np.asarray(im.convert("RGBA")).copy()
    h, w = a.shape[:2]
    rgb = a[..., :3]
    alpha = a[..., 3] > 0
    out = rgb.copy()
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if not alpha[y, x]:
                continue
            same = 0
            neigh = []
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    if dy == 0 and dx == 0:
                        continue
                    if alpha[y + dy, x + dx]:
                        neigh.append(tuple(rgb[y + dy, x + dx]))
                        if np.array_equal(rgb[y, x], rgb[y + dy, x + dx]):
                            same += 1
            if same == 0 and neigh:
                vals, counts = np.unique(np.array(neigh), axis=0, return_counts=True)
                out[y, x] = vals[counts.argmax()]
    a[..., :3] = out
    return Image.fromarray(a, "RGBA")


def fit(im: Image.Image, canvas: int, content: int, foot: int, scale: float, pal: np.ndarray) -> Image.Image:
    bbox = content_bbox(im)
    if bbox is None:
        return Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    crop = im.crop(bbox)
    w = max(1, int(round(crop.width * scale)))
    h = max(1, int(round(content)))
    if w > canvas - 2:
        s2 = (canvas - 2) / crop.width
        w = canvas - 2
        h = max(1, int(round(crop.height * s2)))
    resized = crop.resize((w, h), Image.Resampling.NEAREST)
    out = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    out.alpha_composite(resized, ((canvas - w) // 2, foot - h))
    out = map_palette(out, pal)
    return clean_isolated(out)


def process_paladin() -> None:
    src = UNITS / "paladin"
    dst = UNITS / "paladin_64"
    files = sorted(glob.glob(str(src / "*" / "frame_*.png")))
    images = [Image.open(p).convert("RGBA") for p in files]
    max_h = max((content_bbox(im)[3] - content_bbox(im)[1]) for im in images if content_bbox(im))
    scale = NORMAL_CONTENT / max(1, max_h)
    pal = build_palette(images, 24)
    print(f"paladin frames={len(files)} max_h={max_h} scale={scale:.3f} palette=24")
    for p, im in zip(files, images):
        rel = Path(p).relative_to(src)
        out = dst / rel
        out.parent.mkdir(parents=True, exist_ok=True)
        fit(im, NORMAL_CANVAS, NORMAL_CONTENT, NORMAL_FOOT, scale, pal).save(out)


def process_hero() -> None:
    src = UNITS / "hero_sheet2.png"
    dst = UNITS / "hero_sheet2_64.png"
    im = Image.open(src).convert("RGBA")
    fw = fh = 128
    frames = []
    for j in range(5):
        for i in range(4):
            frames.append(im.crop((i * fw, j * fh, (i + 1) * fw, (j + 1) * fh)))
    max_h = max((content_bbox(f)[3] - content_bbox(f)[1]) for f in frames if content_bbox(f))
    scale = NORMAL_CONTENT / max(1, max_h)
    pal = build_palette(frames, 24)
    print(f"hero frames={len(frames)} max_h={max_h} scale={scale:.3f} palette=24")
    sheet = Image.new("RGBA", (64 * 4, 64 * 5), (0, 0, 0, 0))
    for j in range(5):
        for i in range(4):
            sheet.alpha_composite(fit(frames[j * 4 + i], 64, NORMAL_CONTENT, NORMAL_FOOT, scale, pal), (i * 64, j * 64))
    sheet.save(dst)


def process_monster(name: str, canvas: int, content: int, foot: int, palette: int) -> None:
    src = UNITS / f"{name}.png"
    dst = UNITS / f"{name}_64.png"
    im = Image.open(src).convert("RGBA")
    b = content_bbox(im)
    if b is None:
        return
    max_h = b[3] - b[1]
    scale = content / max_h
    pal = build_palette([im], palette)
    print(f"{name} h={max_h} scale={scale:.3f} palette={palette}")
    fit(im, canvas, content, foot, scale, pal).save(dst)


def process_shadow() -> None:
    src = FX / "shadow_ellipse_72x24.png"
    dst = FX / "shadow_ellipse_36x12.png"
    Image.open(src).convert("RGBA").resize((36, 12), Image.Resampling.BOX).save(dst)
    print(dst)


def make_scenes() -> None:
    pal_src = UNITS / "paladin" / "paladin_view.tscn"
    pal_dst = UNITS / "paladin_64" / "paladin_view_64.tscn"
    t = pal_src.read_text(encoding="utf-8")
    t = t.replace("res://assets/sprites/units/paladin/", "res://assets/sprites/units/paladin_64/")
    t = t.replace("metadata/frame_size = Vector2(128, 128)", "metadata/frame_size = Vector2(64, 64)")
    t = t.replace("offset = Vector2(0, -64)", "offset = Vector2(0, -32)")
    pal_dst.write_text(t, encoding="utf-8")
    print(pal_dst)

    uv_src = ROOT / "scenes" / "battle" / "unit_view.tscn"
    uv_dst = ROOT / "scenes" / "battle" / "unit_view_64.tscn"
    t = uv_src.read_text(encoding="utf-8")
    t = t.replace(
        "res://assets/sprites/units/paladin/paladin_view.tscn",
        "res://assets/sprites/units/paladin_64/paladin_view_64.tscn",
    )
    t = t.replace(
        "res://assets/sprites/fx/shadow_ellipse_72x24.png",
        "res://assets/sprites/fx/shadow_ellipse_36x12.png",
    )
    old_hud = '[node name="Hud" type="Node2D" parent="."]\nscript = ExtResource("3_hud")\n'
    t = t.replace(old_hud, old_hud + "compact = true\n")
    uv_dst.write_text(t, encoding="utf-8")
    print(uv_dst)


def main() -> None:
    process_paladin()
    process_hero()
    process_monster("monster_golem", 64, 52, 60, 24)
    process_monster("monster_hydra", 128, 88, 120, 32)
    process_monster("monster_stone_dragon", 128, 88, 120, 32)
    process_shadow()
    make_scenes()


if __name__ == "__main__":
    main()
