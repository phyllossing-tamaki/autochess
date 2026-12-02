# -*- coding: utf-8 -*-
"""对比两种后处理：finalize_map（旧） vs pixelize_pro map（新）。

输出：
  docs/_local/a2_06_compare.png    4 宫格 + 统计
  docs/_local/a2_06_crop_100.png   同区域 1:1 裁切对比

用法：
  python tools/art/make_post_compare.py --raw <raw.png> --fin <fin.png> --pro <pro.png> \
      --ref <reference.png> --prefix a2_06
"""

from __future__ import annotations

import argparse
import colorsys
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
D = os.path.join(ROOT, "docs", "_local")

C = {
    "bg": (13, 15, 20),
    "panel": (22, 27, 38),
    "line": (58, 70, 92),
    "text": (236, 240, 247),
    "muted": (146, 157, 176),
    "gold": (232, 180, 92),
    "cyan": (84, 166, 195),
}


def F(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    p = r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc"
    return ImageFont.truetype(p, size)


def stats(im: Image.Image) -> dict:
    small = im.convert("RGB").resize((384, 216))
    px = list(small.getdata())
    n = len(px)
    s_sum = v_sum = 0.0
    hues = [0] * 12
    for r, g, b in px:
        h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
        s_sum += s
        v_sum += v
        if s > 0.18 and v > 0.12:
            hues[int(h * 12) % 12] += 1
    hues = [x / n for x in hues]
    uniq = len(set(im.convert("RGB").resize((480, 270)).getdata()))
    filled = [i for i, x in enumerate(hues) if x > 0.02]
    return {
        "sat": s_sum / n,
        "val": v_sum / n,
        "hues": hues,
        "families": len(filled),
        "top_hue": max((x, i) for i, x in enumerate(hues))[0],
        "uniq": uniq,
    }


def fit(im: Image.Image, w: int, h: int) -> Image.Image:
    im = im.convert("RGB")
    k = min(w / im.width, h / im.height)
    return im.resize((max(1, int(im.width * k)), max(1, int(im.height * k))), Image.LANCZOS)


def panel(img: Image.Image, box, title: str, st: dict, accent) -> None:
    x, y, w, h = box["x"], box["y"], box["w"], box["h"]
    d = ImageDraw.Draw(img)
    d.rectangle((x, y, x + w, y + h), fill=C["panel"], outline=C["line"], width=2)
    thumb = fit(Image.open(box["src"]), w - 24, h - 92)
    img.paste(thumb, (x + (w - thumb.width) // 2, y + 44))
    d.text((x + 16, y + 12), title, font=F(20, True), fill=accent)
    y2 = y + h - 42
    d.text((x + 16, y2),
           f"sat {st['sat']:.2f}  val {st['val']:.2f}  hues {st['families']}/12  "
           f"top {st['top_hue'] * 100:.0f}%  colors {st['uniq']}",
           font=F(16), fill=C["muted"])


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--raw", required=True)
    ap.add_argument("--fin", required=True)
    ap.add_argument("--pro", required=True)
    ap.add_argument("--ref", required=True)
    ap.add_argument("--prefix", default="a2_06")
    args = ap.parse_args()

    imgs = {
        "reference": (args.ref, C["gold"]),
        "raw (2752)": (args.raw, C["muted"]),
        "finalize 1px/64（旧）": (args.fin, C["cyan"]),
        "pixelize_pro map（新）": (args.pro, (150, 210, 150)),
    }
    st = {k: stats(Image.open(v[0])) for k, v in imgs.items()}

    W, H = 1920, 1080
    sheet = Image.new("RGB", (W, H), C["bg"])
    d = ImageDraw.Draw(sheet)
    d.text((40, 28), f"{args.prefix} · 两种后处理对比（引用参考图配色）", font=F(30, True), fill=C["text"])
    d.text((40, 70), "指标：平均饱和度 / 平均明度 / 有效色相族(12 桶) / 最集中色相占比 / 采样色数",
           font=F(16), fill=C["muted"])

    boxes = [{"src": v[0], "x": 40, "y": 110, "w": 900, "h": 450}
             for v in imgs.values()]
    for i, box in enumerate(boxes):
        box["x"] = 40 + (i % 2) * 940
        box["y"] = 110 + (i // 2) * 470
    for (k, (path, accent)), box in zip(imgs.items(), boxes):
        panel(sheet, box, k, st[k], accent)

    sheet.save(os.path.join(D, f"{args.prefix}_compare.png"))

    # 1:1 裁切：两个有细节的区域，对比像素/描边处理
    regions = [("拱门 / 城墙", (760, 80, 520, 300)),
               ("水池 / 道具", (40, 750, 520, 300))]
    crops = [("finalize（旧）", args.fin, C["cyan"]),
             ("pixelize_pro（新）", args.pro, (150, 210, 150))]
    cw2, ch2 = 520, 300
    cs_w = 40 + len(crops) * (cw2 + 40)
    cs_h = 40 + len(regions) * (ch2 + 66)
    crop_sheet = Image.new("RGB", (cs_w, cs_h), C["bg"])
    dd = ImageDraw.Draw(crop_sheet)
    for ri, (rname, (rx, ry, rw, rh)) in enumerate(regions):
        dd.text((40, 20 + ri * (ch2 + 66)), rname, font=F(18, True), fill=C["text"])
        for ci, (name, p, accent) in enumerate(crops):
            im = Image.open(p).convert("RGB").crop((rx, ry, rx + rw, ry + rh))
            x = 40 + ci * (cw2 + 40)
            y = 48 + ri * (ch2 + 66)
            crop_sheet.paste(im, (x, y))
            dd.rectangle((x, y, x + cw2, y + ch2), outline=accent, width=2)
            dd.text((x, y + ch2 + 8), f"{name} · 1:1", font=F(16), fill=accent)
    crop_sheet.save(os.path.join(D, f"{args.prefix}_crop_100.png"))

    for k, s in st.items():
        print(k, {kk: (round(vv, 3) if isinstance(vv, float) else vv) for kk, vv in s.items() if kk != "hues"})
    print("saved", f"{args.prefix}_compare.png / {args.prefix}_crop_100.png")


if __name__ == "__main__":
    main()
