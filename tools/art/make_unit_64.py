# -*- coding: utf-8 -*-
"""把现有 128/256 单位重采样为 960 原生的 64/128 画布。

规则：
- 普通单位：64×64 画布，内容高 56，脚底 y=60。
- Boss：128×128 画布，内容高 96，脚底 y=120。
- 用 NEAREST 保持像素硬边；同一单位使用全局缩放，避免逐帧抖动。
- 只生成图片；SpriteFrames / unit_view_64 / unit_hud_64 单独维护。
"""

from __future__ import annotations

import glob
import os
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
UNITS = ROOT / "assets" / "sprites" / "units"
FX = ROOT / "assets" / "sprites" / "fx"


def content_bbox(im: Image.Image) -> tuple[int, int, int, int] | None:
    a = np.asarray(im.convert("RGBA"))
    ys, xs = np.where(a[..., 3] > 0)
    if len(xs) == 0:
        return None
    return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1


def fit(im: Image.Image, canvas_w: int, canvas_h: int, foot: int, scale: float) -> Image.Image:
    bbox = content_bbox(im)
    if bbox is None:
        return Image.new("RGBA", (canvas_w, canvas_h), (0, 0, 0, 0))
    crop = im.crop(bbox)
    w = max(1, int(round(crop.width * scale)))
    h = max(1, int(round(crop.height * scale)))
    if w > canvas_w or h > foot:
        s2 = min(canvas_w / max(1, crop.width), foot / max(1, crop.height))
        w = max(1, int(round(crop.width * s2)))
        h = max(1, int(round(crop.height * s2)))
    resized = crop.resize((w, h), Image.Resampling.NEAREST)
    out = Image.new("RGBA", (canvas_w, canvas_h), (0, 0, 0, 0))
    x = (canvas_w - w) // 2
    y = foot - h
    out.alpha_composite(resized, (x, y))
    return out


def process_paladin() -> None:
    src = UNITS / "paladin"
    dst = UNITS / "paladin_64"
    files = sorted(glob.glob(str(src / "*" / "frame_*.png")))
    max_h = max_w = 0
    for p in files:
        im = Image.open(p).convert("RGBA")
        b = content_bbox(im)
        if b:
            max_w = max(max_w, b[2] - b[0])
            max_h = max(max_h, b[3] - b[1])
    scale = min(56.0 / max(1, max_h), 62.0 / max(1, max_w))
    print(f"paladin frames={len(files)} max={max_w}x{max_h} scale={scale:.3f}")
    for p in files:
        rel = Path(p).relative_to(src)
        out = dst / rel
        out.parent.mkdir(parents=True, exist_ok=True)
        im = Image.open(p).convert("RGBA")
        fit(im, 64, 64, 60, scale).save(out)


def process_hero() -> None:
    src = UNITS / "hero_sheet2.png"
    dst = UNITS / "hero_sheet2_64.png"
    im = Image.open(src).convert("RGBA")
    fw = fh = 128
    frames = []
    max_w = max_h = 0
    for j in range(5):
        for i in range(4):
            f = im.crop((i * fw, j * fh, (i + 1) * fw, (j + 1) * fh))
            b = content_bbox(f)
            if b:
                max_w = max(max_w, b[2] - b[0])
                max_h = max(max_h, b[3] - b[1])
            frames.append(f)
    scale = min(56.0 / max(1, max_h), 62.0 / max(1, max_w))
    print(f"hero frames={len(frames)} max={max_w}x{max_h} scale={scale:.3f}")
    sheet = Image.new("RGBA", (64 * 4, 64 * 5), (0, 0, 0, 0))
    for j in range(5):
        for i in range(4):
            f = fit(frames[j * 4 + i], 64, 64, 60, scale)
            sheet.alpha_composite(f, (i * 64, j * 64))
    sheet.save(dst)


def process_monster(name: str, canvas: int, content_h: int, foot: int) -> None:
    src = UNITS / f"{name}.png"
    dst = UNITS / f"{name}_64.png"
    im = Image.open(src).convert("RGBA")
    b = content_bbox(im)
    if b is None:
        return
    max_w = b[2] - b[0]
    max_h = b[3] - b[1]
    scale = min(content_h / max_h, (canvas - 2) / max_w)
    print(f"{name} {max_w}x{max_h} scale={scale:.3f} -> {canvas}x{canvas}")
    fit(im, canvas, canvas, foot, scale).save(dst)


def process_shadow() -> None:
    src = FX / "shadow_ellipse_72x24.png"
    dst = FX / "shadow_ellipse_36x12.png"
    im = Image.open(src).convert("RGBA").resize((36, 12), Image.Resampling.BOX)
    im.save(dst)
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
    new_hud = old_hud + "compact = true\n"
    t = t.replace(old_hud, new_hud)
    uv_dst.write_text(t, encoding="utf-8")
    print(uv_dst)


def main() -> None:
    process_paladin()
    process_hero()
    process_monster("monster_golem", 64, 56, 60)
    process_monster("monster_hydra", 128, 96, 120)
    process_monster("monster_stone_dragon", 128, 96, 120)
    process_shadow()
    make_scenes()


if __name__ == "__main__":
    main()
