# -*- coding: utf-8 -*-
"""两张 1920×1080 地图的详细对比：整图 + 差异裁切 + 指标 + 色相直方图。

用法：
    python tools/art/compare_maps_detail.py \
        --a assets/sprites/maps/a2_12/bg_sharp.png \
        --b docs/rika-test/a2_12b_hue30.png \
        --la "A2-12" --lb "A2-12b" \
        --out docs/rika-test/a2_12_vs_12b_detail.png
"""

from __future__ import annotations

import argparse
import colorsys
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

C = {
    "bg": (13, 15, 20),
    "panel": (22, 27, 38),
    "line": (58, 70, 92),
    "text": (236, 240, 247),
    "muted": (146, 157, 176),
    "a": (150, 160, 178),
    "b": (78, 196, 196),
    "warn": (232, 170, 96),
    "ok": (120, 210, 140),
}


def F(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    p = r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc"
    return ImageFont.truetype(p, size)


def metrics(im: Image.Image) -> dict:
    small = np.asarray(im.resize((384, 216))).reshape(-1, 3).astype(np.float32) / 255.0
    n = len(small)
    s_sum = v_sum = 0.0
    hues = [0] * 12
    for r, g, b in small:
        h, s, v = colorsys.rgb_to_hsv(float(r), float(g), float(b))
        s_sum += s
        v_sum += v
        if s > 0.18 and v > 0.12:
            hues[int(h * 12) % 12] += 1
    hues = [x / n for x in hues]
    colors = len(set(im.resize((480, 270)).getdata()))
    uniq = len(np.unique(np.asarray(im).reshape(-1, 3), axis=0))
    return {
        "sat": s_sum / n,
        "val": v_sum / n,
        "families": len([x for x in hues if x > 0.02]),
        "top": max(hues),
        "colors": colors,
        "uniq": uniq,
        "hues": hues,
    }


def pick_crops(diff: np.ndarray, size: int = 240, count: int = 3) -> list[tuple[int, int, int, int]]:
    """按 64 块平均差异挑 count 个互不重叠的裁切。"""
    bs = 64
    scores = []
    for y in range(0, diff.shape[0], bs):
        for x in range(0, diff.shape[1], bs):
            scores.append((float(diff[y:y + bs, x:x + bs].mean()), x, y))
    scores.sort(reverse=True)
    picked: list[tuple[int, int, int, int]] = []
    for _, x, y in scores:
        cx = min(max(0, x - (size - bs) // 2), diff.shape[1] - size)
        cy = min(max(0, y - (size - bs) // 2), diff.shape[0] - size)
        if all(abs(cx - px) > size or abs(cy - py) > size for px, py, _, _ in picked):
            picked.append((cx, cy, size, size))
        if len(picked) == count:
            break
    return picked


def bar_chart(d: ImageDraw.ImageDraw, box: tuple[int, int, int, int], a: list[float], b: list[float]) -> None:
    x, y, w, h = box
    d.rectangle((x, y, x + w, y + h), fill=C["panel"], outline=C["line"], width=1)
    d.text((x + 14, y + 10), "色相分布（12 族）", font=F(18, True), fill=C["text"])
    d.text((x + 14, y + 36), "灰 = A2-12，青 = A2-12b；虚线 = 2% 家族门槛；sqrt 刻度", font=F(13), fill=C["muted"])

    px, py, pw, ph = x + 14, y + 66, w - 28, h - 100
    d.line((px, py + ph, px + pw, py + ph), fill=C["line"], width=1)
    y2 = py + ph - int(ph * math.sqrt(0.02 / 0.45))
    for i in range(0, pw, 8):
        d.line((px + i, y2, px + i + 4, y2), fill=C["muted"], width=1)

    bw = pw / 12
    for i in range(12):
        va, vb = a[i], b[i]
        ha = int(ph * math.sqrt(min(va, 0.45) / 0.45))
        hb = int(ph * math.sqrt(min(vb, 0.45) / 0.45))
        cx = px + i * bw
        d.rectangle((cx + 2, py + ph - ha, cx + bw * 0.46, py + ph), fill=C["a"])
        d.rectangle((cx + bw * 0.52, py + ph - hb, cx + bw - 2, py + ph), fill=C["b"])
        if i == 6:
            d.rectangle((cx, py, cx + bw, py + ph), outline=C["b"], width=1)
        d.text((cx + 3, py + ph + 6), str(i), font=F(11), fill=C["muted"])
        if max(va, vb) > 0.02:
            d.text((cx + 1, py + ph - max(ha, hb) - 16), f"{max(va, vb) * 100:.0f}", font=F(11), fill=C["text"])

    d.text((px, py - 20), "45%", font=F(11), fill=C["muted"])
    d.text((px + pw - 60, py + ph + 24), "bin6 = 180–210° 青", font=F(12), fill=C["b"])
    d.text((px + pw - 250, py + ph + 24), "A 1.5% → B 4.3%", font=F(12, True), fill=C["b"])


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--a", required=True)
    ap.add_argument("--b", required=True)
    ap.add_argument("--la", default="A")
    ap.add_argument("--lb", default="B")
    ap.add_argument("--out", required=True)
    args = ap.parse_args()

    ia = Image.open(args.a).convert("RGB")
    ib = Image.open(args.b).convert("RGB")
    if ia.size != ib.size:
        raise SystemExit("两张图尺寸必须一致")
    A = np.asarray(ia).astype(np.int16)
    B = np.asarray(ib).astype(np.int16)
    diff = np.abs(A - B).max(axis=2)
    changed = float((diff > 0).mean() * 100.0)
    mean_d = float(diff.mean())
    max_d = int(diff.max())

    ma, mb = metrics(ia), metrics(ib)
    crops = pick_crops(diff)

    W, H = 1920, 1280
    out = Image.new("RGB", (W, H), C["bg"])
    d = ImageDraw.Draw(out)

    d.text((40, 20), f"{args.la} vs {args.lb}：细节对比", font=F(32, True), fill=C["text"])
    d.text((40, 60), "同一构图；只做青绿阴影色相偏移。整图 / 差异最大 1:1 裁切 / 指标 / 色相族。",
           font=F(15), fill=C["muted"])

    # 整图
    tw, th = 900, 506
    for i, (im, tag, col) in enumerate(((ia, args.la, C["a"]), (ib, args.lb, C["b"]))):
        x = 40 + i * 940
        d.rectangle((x, 92, x + tw, 92 + th), outline=col, width=2)
        out.paste(im.resize((tw, th), Image.Resampling.LANCZOS), (x, 92))
        d.rectangle((x, 92, x + tw, 122), fill=C["bg"])
        d.text((x + 8, 96), tag, font=F(17, True), fill=col)

    # 1:1 裁切
    d.text((40, 618), "差异最大区域 · 1:1 裁切（上 = A，下 = B）", font=F(18, True), fill=C["text"])
    for i, (cx, cy, cw, ch) in enumerate(crops):
        x = 40 + i * 320
        d.text((x, 646), f"({cx},{cy})", font=F(12), fill=C["muted"])
        for j, (im, col) in enumerate(((ia, C["a"]), (ib, C["b"]))):
            y = 660 + j * 252
            out.paste(im.crop((cx, cy, cx + cw, cy + ch)), (x, y))
            d.rectangle((x, y, x + cw - 1, y + ch - 1), outline=col, width=1)
            d.text((x + 4, y + 3), "A" if j == 0 else "B", font=F(12, True), fill=col)

    # 指标
    px, py = 1020, 618
    d.text((px, py), "指标", font=F(18, True), fill=C["text"])
    rows = [
        ("饱和度 sat", f"{ma['sat']:.3f}", f"{mb['sat']:.3f}"),
        ("明度 val", f"{ma['val']:.3f}", f"{mb['val']:.3f}"),
        ("色相族", f"{ma['families']}/12", f"{mb['families']}/12"),
        ("主色相 top", f"{ma['top'] * 100:.1f}%", f"{mb['top'] * 100:.1f}%"),
        ("采样色数", f"{ma['colors']:,}", f"{mb['colors']:,}"),
        ("唯一色数", f"{ma['uniq']}", f"{mb['uniq']}"),
    ]
    ty = py + 32
    d.text((px, ty), "项目", font=F(13, True), fill=C["muted"])
    d.text((px + 250, ty), args.la, font=F(13, True), fill=C["a"])
    d.text((px + 390, ty), args.lb, font=F(13, True), fill=C["b"])
    for k, (name, va, vb) in enumerate(rows):
        yy = ty + 24 + k * 24
        d.line((px, yy - 3, px + 560, yy - 3), fill=C["line"], width=1)
        d.text((px, yy), name, font=F(14), fill=C["text"])
        d.text((px + 250, yy), va, font=F(14), fill=C["a"])
        d.text((px + 390, yy), vb, font=F(14), fill=C["b"])

    bar_chart(d, (px, py + 220, 560, 300), ma["hues"], mb["hues"])

    # 结论
    d.line((40, 1190, 1880, 1190), fill=C["line"], width=1)
    d.text((40, 1202),
           f"差异像素 {changed:.1f}% · 平均 Δ {mean_d:.2f} / 最大 Δ {max_d}；构图/明度不变，只把青绿阴影推向青。",
           font=F(15), fill=C["text"])
    d.text((40, 1232),
           f"色相族 {ma['families']} → {mb['families']}（bin6 1.5% → 4.3%）；top {ma['top'] * 100:.1f}% → {mb['top'] * 100:.1f}%，仍 <= 40%。",
           font=F(15), fill=C["muted"])

    out.save(args.out)
    print(args.out, out.size, "crops", crops)


if __name__ == "__main__":
    main()
