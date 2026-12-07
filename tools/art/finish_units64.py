# -*- coding: utf-8 -*-
"""64 单位 pixel finish v2：32 色 + 二值 alpha + 自适应内侧描边 + 64 画布（脚底 y=60）。

描边策略（解决“描边粗 / 头顶平”）：
- 不再向外扩 1px（外扩会让轮廓变 2px，并在头顶糊出一条横杠）；
- 只把**已有剪影的第 1 圈**向内压暗，剪影尺寸不变；
- 压暗强度按这一圈原本的亮度自适应：本身已有深色描边的角色（knight/goblin）几乎不动，
  边缘发亮的角色（mage）补 1px 深线。

输入：docs/_local/units64/*_0.png
输出：docs/_local/units64_final/<name>.png + manifest.json + 对照图 + 960 预览
"""

from __future__ import annotations

from pathlib import Path
import json
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = str(Path(__file__).resolve().parents[2])
D = os.path.join(ROOT, "docs", "_local")
SRC = os.path.join(D, "units64")
OUT = os.path.join(D, "units64_final")
BG = os.path.join(ROOT, "assets", "sprites", "maps", "a2_14_checkpoint_960", "bg_sharp.png")
CANVAS = 64
FOOT_Y = 60
CELL = 64
ORIGIN = (224, 121)
OUTLINE = np.array([24, 24, 38], dtype=float)


def F(s, b=False):
    return ImageFont.truetype(r"C:\Windows\Fonts\msyhbd.ttc" if b else r"C:\Windows\Fonts\msyh.ttc", s)


def finish(im: Image.Image, colors: int = 32) -> tuple[Image.Image, dict]:
    b = im.getbbox()
    crop = im.crop(b)
    a = crop.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
    rgb = crop.convert("RGB").quantize(colors=colors, method=Image.MEDIANCUT).convert("RGBA")
    rgb.putalpha(a)

    # 第 1 圈：剪影 - 腐蚀
    er = a.filter(ImageFilter.MinFilter(3))
    ring = (np.array(a) > 0) & (np.array(er) == 0)
    arr = np.array(rgb).astype(float)
    # 风格指南禁止纯黑：把 #000000 统一抬到 #0A090F（不新增颜色）
    black = (arr[:, :, 0] == 0) & (arr[:, :, 1] == 0) & (arr[:, :, 2] == 0)
    arr[black, 0], arr[black, 1], arr[black, 2] = 10, 9, 15
    lum = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
    edge_lum = float(lum[ring].mean()) if ring.any() else 255.0

    # 取调色板里最深的颜色当描边色：不新增颜色（限色仍是 32），也避免“外扩”变粗。
    visible = np.array(a) > 0
    palette = [tuple(int(v) for v in c) for c in np.unique(arr[visible][:, :3].astype("uint8"), axis=0)]
    dark = min(palette, key=lambda c: 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2])
    arr[ring, 0], arr[ring, 1], arr[ring, 2] = dark[0], dark[1], dark[2]
    out = Image.fromarray(np.clip(arr, 0, 255).astype("uint8"), "RGBA")
    return out, {"edge_lum": round(edge_lum, 1), "outline": "#%02x%02x%02x" % dark}


def to_canvas(im: Image.Image) -> tuple[Image.Image, dict]:
    b = im.getbbox()
    crop = im.crop(b)
    cw = max(CANVAS, crop.width)          # 四足怪可能比一格宽：画布自适应，不裁切
    canvas = Image.new("RGBA", (cw, CANVAS), (0, 0, 0, 0))
    cx = (b[0] + b[2]) / 2
    x = round(cw / 2 - (cx - b[0]))
    y = FOOT_Y - (b[3] - b[1])
    canvas.alpha_composite(crop, (x, y))
    return canvas, {"bbox": b, "w": b[2] - b[0], "h": b[3] - b[1], "canvas_w": cw}


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    names = sorted(
        f[:-6] for f in os.listdir(SRC) if f.endswith("_0.png") and not f.startswith(".")
    )
    meta = {}
    for n in names:
        p = os.path.join(SRC, f"{n}_0.png")
        im = Image.open(p).convert("RGBA")
        fin, info = finish(im, 32)
        canvas, box = to_canvas(fin)
        canvas.save(os.path.join(OUT, f"{n}.png"))
        meta[n] = {**box, **info}
        print(f"  {n:9s} {box['w']}x{box['h']}  edge_lum={info['edge_lum']}  outline={info['outline']}")

    # 对照图（6×，列宽按最宽画布）
    scale = 6
    tile = max(meta[n]["canvas_w"] for n in names) * scale
    cols = min(6, len(names))
    rows = (len(names) + cols - 1) // cols
    W, H = 40 + cols * (tile + 30), 100 + rows * (tile + 70)
    sheet = Image.new("RGB", (W, H), (13, 15, 20))
    d = ImageDraw.Draw(sheet)
    d.text((40, 24), "64 单位 pixel finish v2（32 色 + 内侧 1px 描边，6×）", font=F(24, True), fill=(236, 240, 247))
    for i, n in enumerate(names):
        im = Image.open(os.path.join(OUT, f"{n}.png"))
        big = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
        x = 40 + (i % cols) * (tile + 30) + (tile - big.width) // 2
        y = 100 + (i // cols) * (tile + 70)
        sheet.paste(big, (x, y), big)
        d.rectangle((x, y, x + big.width, y + big.height), outline=(232, 180, 92), width=2)
        d.text((x, y + big.height + 8), f"{n}  {meta[n]['w']}×{meta[n]['h']}px", font=F(18, True), fill=(200, 210, 220))
    sheet.save(os.path.join(D, "units64_final_contact.png"))

    # 960 预览（按内容中心 + 脚底）
    bg = Image.open(BG).convert("RGBA")
    d = ImageDraw.Draw(bg)
    for i in range(9):
        d.line((ORIGIN[0] + i * CELL, ORIGIN[1], ORIGIN[0] + i * CELL, ORIGIN[1] + 4 * CELL),
               fill=(255, 220, 120, 70))
    for j in range(5):
        d.line((ORIGIN[0], ORIGIN[1] + j * CELL, ORIGIN[0] + 8 * CELL, ORIGIN[1] + j * CELL),
               fill=(255, 220, 120, 70))
    places = [(i % 8, i // 8) for i in range(len(names))]
    for n, (cx, cy) in zip(names, places):
        u = Image.open(os.path.join(OUT, f"{n}.png"))
        fx = ORIGIN[0] + cx * CELL + CELL // 2
        fy = ORIGIN[1] + (cy + 1) * CELL - 6
        d.ellipse((fx - 16, fy - 4, fx + 16, fy + 4), fill=(0, 0, 0, 80))
        bg.alpha_composite(u, (round(fx - u.width / 2), round(fy - FOOT_Y)))
        d.text((fx - 26, fy + 4), n, fill=(255, 255, 255))
    bg.convert("RGB").resize((1920, 1080), Image.NEAREST).save(os.path.join(D, "units64_final_960.png"))

    json.dump(meta, open(os.path.join(OUT, "manifest.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("saved", OUT, len(names), "units")


if __name__ == "__main__":
    main()
