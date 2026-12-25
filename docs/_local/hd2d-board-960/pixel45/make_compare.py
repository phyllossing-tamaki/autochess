#!/usr/bin/env python3
"""pixel45 / v4 对照图与证据图：Git 现状 / v3 / v4，日/黄昏，像素放大，HUD matte 修复，格线预览。"""
from __future__ import annotations
import json
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
PARENT = HERE.parent
ROOT = HERE.parents[3]
OUT = HERE / "out"
EVID = OUT / "evidence"
EVID.mkdir(exist_ok=True)
V3 = PARENT / "diorama45"
if not V3.exists():
    V3 = HERE / "reference_v3"  # 独立切片分支用 v3 对照基线快照
GIT_BG = ROOT / "assets/sprites/maps/a2_12b_960/bg_sharp.png"
FONT_PATH = "C:/Windows/Fonts/msyhbd.ttc"
FONT = ImageFont.truetype(FONT_PATH, 20)
FONT_S = ImageFont.truetype(FONT_PATH, 15)
BG_HEADER = (20, 22, 32)
FG = (237, 230, 210)


def header(w, text, h=44):
    im = Image.new("RGB", (w, h), BG_HEADER)
    d = ImageDraw.Draw(im)
    d.text((14, (h - 24) // 2 - 2), text, font=FONT, fill=FG)
    return im


def side_by_side(left: Image.Image, right: Image.Image, llabel: str, rlabel: str, out_path: Path, sub: str = ""):
    w = left.width + right.width
    hh = 44
    canvas = Image.new("RGB", (w, hh + max(left.height, right.height)), BG_HEADER)
    canvas.paste(header(left.width, llabel), (0, 0))
    canvas.paste(header(right.width, rlabel), (left.width, 0))
    canvas.paste(left.convert("RGB"), (0, hh))
    canvas.paste(right.convert("RGB"), (left.width, hh))
    if sub:
        d = ImageDraw.Draw(canvas)
        d.rectangle([0, canvas.height - 24, canvas.width, canvas.height], fill=BG_HEADER)
        d.text((14, canvas.height - 22), sub, font=FONT_S, fill=FG)
    canvas.save(out_path)
    print("saved", out_path.relative_to(HERE))


def main():
    git_bg = Image.open(GIT_BG).convert("RGB")
    v3_bg = Image.open(V3 / "bg_safe_960.png").convert("RGB")
    v3_mock = Image.open(V3 / "hud_mock_safe_960.png").convert("RGB")
    v4_bg_d = Image.open(OUT / "bg_day_960.png").convert("RGB")
    v4_bg_k = Image.open(OUT / "bg_dusk_960.png").convert("RGB")
    v4_mock_d = Image.open(OUT / "hud_mock_day_960.png").convert("RGB")
    v4_mock_k = Image.open(OUT / "hud_mock_dusk_960.png").convert("RGB")
    v4_sc_d = Image.open(OUT / "showcase_units_day_960.png").convert("RGB")

    side_by_side(git_bg, v4_bg_d, "Git 现状 · a2_12b_960（90° 正交，Rika 64 色）",
                 "pixel45 / v4（45° 透视 + 屏幕空间 1:1 像素 + master64）",
                 OUT / "compare_git_vs_pixel45.png",
                 "棋盘为 Python 屏幕空间逐像素重绘；3D 场景仅提供 45° 环境/压暗/建筑，最终统一到 assets/palette.gpl 64 色。")
    side_by_side(v3_bg, v4_bg_d, "v3 · diorama45 bg_safe（MSAA 4×，82,956 色）",
                 "v4 · pixel45 bg_day（MSAA 0，49 色，屏幕空间 1:1 棋盘）",
                 OUT / "compare_v3_vs_v4_bg.png")
    side_by_side(v3_mock, v4_mock_d, "v3 · hud_mock_safe（旧 matte 有泄漏/旧影/白框）",
                 "v4 · hud_mock_day（HUD-only matte 干净，1:1 像素）",
                 OUT / "compare_v3_vs_v4_hud.png")
    side_by_side(v4_mock_d, v4_mock_k, "v4 · 白天 day", "v4 · 黄昏 dusk",
                 OUT / "compare_day_dusk_960.png")
    side_by_side(v4_sc_d, v4_bg_k, "v4 · 单位展示（12 个 64px 立牌 + 透视高亮/Y-sort）",
                 "v4 · 黄昏背景（无 HUD）", OUT / "compare_showcase_vs_dusk.png")

    # --- 像素放大对照（3× 最近邻）---
    z = 3
    cw, ch = 170, 125
    crop_v3 = v3_bg.crop((400, 50, 400 + cw, 50 + ch)).resize((cw * z, ch * z), Image.Resampling.NEAREST)
    crop_v4_top = v4_bg_d.crop((385, 52, 385 + cw, 52 + ch)).resize((cw * z, ch * z), Image.Resampling.NEAREST)
    crop_v4_board = v4_bg_d.crop((300, 235, 300 + cw, 235 + ch)).resize((cw * z, ch * z), Image.Resampling.NEAREST)
    panels = [(crop_v3, "v3 放大 3×（MSAA/多色，像素边界发软）"),
              (crop_v4_top, "v4 放大 3×：喷泉/拱门/旗（1:1 硬像素）"),
              (crop_v4_board, "v4 放大 3×：屏幕空间棋盘沙地/草缘（1:1 像素）")]
    W = (cw * z + 10) * 3 + 10
    Hh = 44 + ch * z + 10
    sheet = Image.new("RGB", (W, Hh), BG_HEADER)
    for i, (im, lab) in enumerate(panels):
        x = 10 + i * (cw * z + 10)
        d = ImageDraw.Draw(sheet)
        d.text((x, 10), lab, font=FONT_S, fill=FG)
        sheet.paste(im, (x, 44))
    sheet.save(OUT / "pixel_feel_zoom.png")
    print("saved out/pixel_feel_zoom.png")

    # --- HUD matte v3 vs v4 修复证据 ---
    old = np.asarray(Image.open(V3 / "hud_matte_960.png").convert("RGBA"))
    new = np.asarray(Image.open(OUT / "hud_matte_clean.png").convert("RGBA"))

    def matte_vis(m, highlight_leak=False):
        rgb = np.full((540, 960, 3), 214, np.uint8)
        a = m[..., 3:4].astype(np.float32) / 255.0
        rgb = (m[..., :3] * a + rgb * (1 - a)).astype(np.uint8)
        if highlight_leak:
            leak = m[..., 3] > 5
            mask = np.zeros_like(leak)
            mask[60:384, 192:768] = True
            rgb[leak & mask] = (224, 40, 40)
        return Image.fromarray(rgb, "RGB")

    left = matte_vis(old, True)
    right = matte_vis(new, True)
    side_by_side(left, right, "v3 matte 叠加浅灰底（红=可玩区泄漏 4497px，含旧棋盘白框/旧影子）",
                 "v4 HUD-only matte（红=0px；可玩区 x192..766,y60..383 alpha=0）",
                 EVID / "hud_matte_v3_vs_v4.png")
    # 单独保存 v4 matte 浅底/深底预览
    matte_vis(new, False).save(EVID / "hud_matte_v4_on_light.png")
    # 棋盘透明叠层预览（棋盘格底）
    for mode in ("day", "dusk"):
        ov = Image.open(OUT / f"board_overlay_{mode}.png").convert("RGBA")
        bg = Image.new("RGBA", ov.size, (220, 220, 224, 255))
        chk = ImageDraw.Draw(bg)
        for yy in range(0, 540, 16):
            for xx in range(0, 960, 16):
                if (xx // 16 + yy // 16) % 2 == 0:
                    chk.rectangle([xx, yy, xx + 15, yy + 15], fill=(236, 236, 240, 255))
        bg.alpha_composite(ov)
        bg.convert("RGB").save(OUT / f"board_overlay_{mode}_preview.png")

    # --- 格线 / 格编号预览（映射自检图）---
    proj = json.loads((OUT / "grid_projection_safe.json").read_text(encoding="utf-8"))
    corners = proj["corners"]
    centers = proj["centers"]
    grid = v4_bg_d.copy().convert("RGBA")
    layer = Image.new("RGBA", grid.size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(layer)
    for r in range(5):
        pts = [tuple(corners[f"{c},{r}"]) for c in range(9)]
        gd.line(pts, fill=(42, 67, 66, 210), width=1)
    for c in range(9):
        pts = [tuple(corners[f"{c},{r}"]) for r in range(5)]
        gd.line(pts, fill=(42, 67, 66, 210), width=1)
    for r in range(4):
        for c in range(8):
            cx, cy = centers[f"{c},{r}"]
            txt = f"{c},{r}"
            gd.rectangle([cx - 13, cy - 8, cx + 13, cy + 7], fill=(24, 24, 38, 170))
            gd.text((cx - 11, cy - 8), txt, font=FONT_S, fill=(250, 203, 104, 255))
    grid.alpha_composite(layer)
    grid.convert("RGB").save(OUT / "grid_overlay_day_960.png")
    print("saved out/grid_overlay_day_960.png")
    print("saved evidence images")


if __name__ == "__main__":
    main()
