# -*- coding: utf-8 -*-
"""A/B 对比两张 1920×1080 地图：整图 + 两处 1:1 裁切 + 指标。

用法：
  python tools/art/make_map_ab.py --a <a.png> --b <b.png> --la "07h" --lb "10p" \
      --out docs/_local/ab.png
"""

from __future__ import annotations

import argparse
import colorsys
import os

from PIL import Image, ImageDraw, ImageFont

C = {
    "bg": (13, 15, 20),
    "panel": (22, 27, 38),
    "line": (58, 70, 92),
    "text": (236, 240, 247),
    "muted": (146, 157, 176),
}


def F(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    p = r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc"
    return ImageFont.truetype(p, size)


def stats(p: str) -> dict:
    im = Image.open(p).convert("RGB").resize((384, 216))
    px = list(im.getdata())
    n = len(px)
    ss = vv = 0.0
    hues = [0] * 12
    for r, g, b in px:
        h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
        ss += s
        vv += v
        if s > 0.12 and v > 0.10:
            hues[int(h * 12) % 12] += 1
    hues = [x / n for x in hues]
    uniq = len(set(Image.open(p).convert("RGB").resize((480, 270)).getdata()))
    return {
        "sat": ss / n,
        "val": vv / n,
        "hues": len([x for x in hues if x > 0.02]),
        "top": max(hues) * 100,
        "uniq": uniq,
    }


def fit(im: Image.Image, w: int, h: int) -> Image.Image:
    im = im.convert("RGB")
    k = min(w / im.width, h / im.height)
    return im.resize((int(im.width * k), int(im.height * k)), Image.LANCZOS)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--a", required=True)
    ap.add_argument("--b", required=True)
    ap.add_argument("--la", default="A")
    ap.add_argument("--lb", default="B")
    ap.add_argument("--out", required=True)
    args = ap.parse_args()

    sa, sb = stats(args.a), stats(args.b)
    W, H = 1920, 1080
    sheet = Image.new("RGB", (W, H), C["bg"])
    d = ImageDraw.Draw(sheet)
    d.text((40, 24), f"{args.la}  vs  {args.lb}", font=F(30, True), fill=C["text"])
    d.text((40, 64), "指标：平均饱和度 / 平均明度 / 有效色相族(12) / 最集中色相 / 采样色数",
           font=F(16), fill=C["muted"])

    cols = [(args.la, args.a, sa, (232, 180, 92)), (args.lb, args.b, sb, (150, 210, 150))]
    for i, (name, path, st, col) in enumerate(cols):
        x = 40 + i * 940
        im = fit(Image.open(path), 900, 506)
        sheet.paste(im, (x, 110))
        d.rectangle((x, 110, x + im.width, 110 + im.height), outline=col, width=2)
        d.text((x, 88), name, font=F(20, True), fill=col)
        d.text((x, 628),
               f"sat {st['sat']:.3f}   val {st['val']:.3f}   hues {st['hues']}/12   "
               f"top {st['top']:.0f}%   colors {st['uniq']}",
               font=F(17), fill=C["muted"])

        # 两处 1:1
        for j, (rx, ry, rw, rh, tag) in enumerate([(700, 300, 440, 248, "中心/棋盘"),
                                                   (60, 780, 440, 248, "角落/水池")]):
            crop = Image.open(path).convert("RGB").crop((rx, ry, rx + rw, ry + rh))
            cx = x + j * 460
            sheet.paste(crop, (cx, 670))
            d.rectangle((cx, 670, cx + rw, 670 + rh), outline=col, width=2)
            d.text((cx, 924), f"{tag} · 1:1", font=F(15), fill=col)

    d.text((40, 970), "说明：两图均为 1920×1080 1px/64；07h 已接运行时（含 DOF），10p 为未接入候选。",
           font=F(16), fill=C["text"])
    d.text((40, 1000), "判断重点：① 中心是否低对比、可读；② 边缘遗迹/水/树是否成立；③ 棋盘外是否过封闭；④ 色调是否发灰。",
           font=F(16), fill=C["muted"])
    sheet.save(args.out)
    print(args.out, sheet.size)
    print("A", {k: round(v, 3) if isinstance(v, float) else v for k, v in sa.items()})
    print("B", {k: round(v, 3) if isinstance(v, float) else v for k, v in sb.items()})


if __name__ == "__main__":
    main()
