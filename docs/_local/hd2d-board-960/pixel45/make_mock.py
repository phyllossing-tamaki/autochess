#!/usr/bin/env python3
"""pixel45 / v4：透视棋盘高亮/阴影/64px 单位展示图 + 干净 HUD 合成 mock（日/黄昏）。"""
from __future__ import annotations
import json
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
OUT = HERE / "out"
UNIT_DIR = HERE / "out_godot" / "units"
PROJ = json.loads((HERE / "out_godot" / "grid_projection_safe.json").read_text(encoding="utf-8"))
CORNERS = PROJ["corners"]
CENTERS = PROJ["centers"]
W, H = 960, 540

# master palette accents
GOLD = (250, 203, 104)
CYAN = (134, 224, 206)
SHADOW = (24, 24, 38)

UNITS = [
    ("paladin", (0, 1)), ("warrior", (1, 1)), ("priest", (2, 1)), ("rogue", (3, 1)), ("skeleton", (4, 1)), ("warlock", (5, 1)),
    ("knight", (0, 2)), ("ranger", (1, 2)), ("mage", (2, 2)), ("slime", (3, 2)), ("goblin", (4, 2)), ("wolf", (5, 2)),
]
SELECTED = (2, 1)
HOVER = (4, 2)


def poly(cell):
    c, r = cell
    return [tuple(CORNERS[f"{c},{r}"]), tuple(CORNERS[f"{c+1},{r}"]),
            tuple(CORNERS[f"{c+1},{r+1}"]), tuple(CORNERS[f"{c},{r+1}"])]


def pixel_fill(size, pts, color, pattern="checker", alpha=255):
    """在四边形内用像素图案（无半透明混色）填充，保持 1:1 硬像素色板。"""
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).polygon(pts, fill=255)
    a = np.asarray(m) > 0
    yy, xx = np.mgrid[0:size[1], 0:size[0]]
    if pattern == "checker":
        pat = ((xx + yy) % 2 == 0)
    elif pattern == "sparse":
        pat = ((xx % 3 == 0) & (yy % 3 == 0))
    else:
        pat = ((xx + yy * 2) % 4 == 0)
    layer = np.zeros((size[1], size[0], 4), np.uint8)
    sel = a & pat
    layer[sel] = (*color, alpha)
    return Image.fromarray(layer, "RGBA")


def make_showcase(mode: str):
    base = Image.open(OUT / f"bg_{mode}_960.png").convert("RGBA")
    size = base.size

    # 1) highlights under units: hover cyan sparse fill + 1px border, selected gold checker fill + 2px border
    hl = Image.new("RGBA", size, (0, 0, 0, 0))
    hp = poly(HOVER)
    hl = Image.alpha_composite(hl, pixel_fill(size, hp, CYAN, "sparse"))
    sp = poly(SELECTED)
    hl = Image.alpha_composite(hl, pixel_fill(size, sp, GOLD, "checker"))
    d = ImageDraw.Draw(hl)
    d.line(hp + [hp[0]], fill=(*CYAN, 255), width=1)
    d.line(sp + [sp[0]], fill=(*GOLD, 255), width=2)
    base = Image.alpha_composite(base, hl)

    # 2) unit ground shadows (ordered stipple ellipse, palette-safe)
    sh = np.zeros((H, W, 4), np.uint8)
    yy, xx = np.mgrid[0:H, 0:W]
    for nm, (c, r) in UNITS:
        cx, cy = CENTERS[f"{c},{r}"]
        rx, ry = 21.0, 7.5
        d2 = ((xx - cx) / rx) ** 2 + ((yy - (cy + 11)) / ry) ** 2
        inner = d2 <= 0.55
        outer = (d2 > 0.55) & (d2 <= 1.0)
        sh[inner & ((xx + yy) % 2 == 0)] = (*SHADOW, 255)
        sh[outer & ((xx % 2 == 0) & (yy % 2 == 0))] = (*SHADOW, 255)
    base = Image.alpha_composite(base, Image.fromarray(sh, "RGBA"))

    # 3) units sorted far -> near
    for nm, (c, r) in sorted(UNITS, key=lambda t: (t[1][1], t[1][0])):
        cx, cy = CENTERS[f"{c},{r}"]
        spr = Image.open(UNIT_DIR / f"{nm}.png").convert("RGBA")
        x = int(round(cx - spr.width * 0.5))
        y = int(round(cy + 13 - spr.height))
        base.alpha_composite(spr, (x, y))

    out = OUT / f"showcase_units_{mode}_960.png"
    base.convert("RGB").save(out)
    print("saved", out.name, len(np.unique(np.asarray(base.convert("RGB")).reshape(-1, 3), axis=0)))
    return base


def make_hud_mock(mode: str, showcase: Image.Image):
    hud = Image.open(OUT / "hud_matte_clean.png").convert("RGBA")
    comp = Image.alpha_composite(showcase.copy(), hud)
    out = OUT / f"hud_mock_{mode}_960.png"
    comp.convert("RGB").save(out)
    if mode == "day":
        comp.convert("RGB").save(OUT / "hud_mock_safe_960.png")
    print("saved", out.name)
    # 可玩区检查：合成后 HUD 未遮住棋盘中心
    a = np.asarray(hud)[..., 3]
    print("  hud alpha>0.02 in playable(192..766,60..383):", int((a[60:384, 192:767] > 5).sum()))


if __name__ == "__main__":
    for mode in ("day", "dusk"):
        sc = make_showcase(mode)
        make_hud_mock(mode, sc)
