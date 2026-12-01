# -*- coding: utf-8 -*-
"""战斗地图尺寸/灰盒生成器。

输出（docs/）：
  battle_map_96_inline_layout.png / battle_map_96_inline_graybox.png
  battle_map_96_separate_layout.png / battle_map_96_separate_graybox.png
  battle_map_128_inline_layout.png / battle_map_128_inline_graybox.png
  battle_map_128_separate_layout.png / battle_map_128_separate_graybox.png

规则：
  - 背景铺满全图，UI 区用色调 + 斜线纹理区分，不留空。
  - board 区域只放平台 + 8×4 网格，不放建筑/房屋。
  - graybox 无文字，给 Rika；layout 带尺寸标注，给人看。
"""

from __future__ import annotations

import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs")

BASE = (168, 172, 162)
BASE_D = (162, 166, 157)
BOARD = (216, 216, 208)
BOARD_SIDE = (184, 184, 176)
GRID = (120, 124, 118)
UI_TINT = (54, 66, 82)
UI_HATCH = (34, 44, 58)
UI_LINE = (86, 98, 112)
TEXT = (238, 240, 245)
MUTED = (206, 212, 206)

COL = {
    "top": (59, 110, 165),
    "left": (122, 90, 166),
    "board": (201, 162, 39),
    "right": (62, 142, 90),
    "bench": (201, 123, 46),
    "shop": (38, 150, 150),
}

VARIANTS = [
    {
        "key": "96_inline", "W": 1600, "H": 900, "cell": 96,
        "margin": 24, "top_h": 88, "left_w": 200, "right_w": 400,
        "gap": 24, "bench_h": 156, "shop_h": 150,
        "title": "8×4×96 · 1600×900 · 商店在 bench 下方",
        "sub": "棋盘 768×384 · 右侧信息栏 400×740 · 左侧羁绊/装备 200×740",
    },
    {
        "key": "96_separate", "W": 1600, "H": 900, "cell": 96,
        "margin": 24, "top_h": 88, "left_w": 200, "right_w": 400,
        "gap": 24, "bench_h": 160, "shop_h": 0,
        "title": "8×4×96 · 1600×900 · 独立商店（bench 贴底）",
        "sub": "棋盘 768×384 居中 · 商店为可开关独立界面，背景不预留商店条",
    },
    {
        "key": "128_inline", "W": 1920, "H": 1080, "cell": 128,
        "margin": 24, "top_h": 96, "left_w": 240, "right_w": 480,
        "gap": 24, "bench_h": 180, "shop_h": 160,
        "title": "8×4×128 · 1920×1080 · 商店在 bench 下方",
        "sub": "棋盘 1024×512 · 右侧信息栏 480×912 · 左侧羁绊/装备 240×912",
    },
    {
        "key": "128_separate", "W": 1920, "H": 1080, "cell": 128,
        "margin": 24, "top_h": 96, "left_w": 240, "right_w": 480,
        "gap": 24, "bench_h": 180, "shop_h": 0,
        "title": "8×4×128 · 1920×1080 · 独立商店（bench 贴底）",
        "sub": "棋盘 1024×512 居中 · 商店为可开关独立界面，背景不预留商店条",
    },
    {
        "key": "128_separate_1600", "W": 1600, "H": 900, "cell": 128,
        "margin": 24, "top_h": 88, "left_w": 176, "right_w": 300,
        "gap": 16, "bench_h": 160, "shop_h": 0,
        "title": "8×4×128 · 1600×900 · 独立商店（窄信息栏）",
        "sub": "棋盘 1024×512 · 右侧信息栏 300×740（18.75%） · 左侧 176×740 · bench 贴底",
    },
]


def F(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    p = r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc"
    return ImageFont.truetype(p, size)


def compute(v: dict) -> dict:
    W, H, m = v["W"], v["H"], v["margin"]
    cell, gap = v["cell"], v["gap"]
    bw, bh = 8 * cell, 4 * cell
    top = (m, m, W - 2 * m, v["top_h"])
    top_bottom = top[1] + top[3]
    left = (m, top_bottom + gap, v["left_w"], H - m - (top_bottom + gap))
    right = (W - m - v["right_w"], top_bottom + gap, v["right_w"], H - m - (top_bottom + gap))

    x0 = m + v["left_w"] + gap
    x1 = W - m - v["right_w"] - gap
    bx = x0 + (x1 - x0 - bw) // 2

    if v["shop_h"] > 0:
        by = top_bottom + gap
        bench_y = by + bh + gap
        shop_y = bench_y + v["bench_h"] + gap
        bench = (bx, bench_y, bw, v["bench_h"])
        shop = (bx, shop_y, bw, v["shop_h"])
    else:
        bench_y = H - m - v["bench_h"]
        y0 = top_bottom + gap
        y1 = bench_y - gap
        by = y0 + (y1 - y0 - bh) // 2
        bench = (bx, bench_y, bw, v["bench_h"])
        shop = None

    board = (bx, by, bw, bh)
    return {
        **v, "top": top, "left": left, "right": right, "board": board,
        "bench": bench, "shop": shop,
        "overflow": (shop is not None and shop[1] + shop[3] > H - m),
    }


def base_image(W: int, H: int, checker: bool = True) -> Image.Image:
    im = Image.new("RGB", (W, H), BASE)
    d = ImageDraw.Draw(im)
    if checker:
        # 大块棋盘格，避免死平
        for y in range(0, H, 64):
            for x in range(0, W, 64):
                if ((x // 64) + (y // 64)) % 2 == 0:
                    d.rectangle((x, y, x + 63, y + 63), fill=BASE_D)
    # 稀疏噪声
    for i in range(W * H // 90):
        x = (i * 7919) % W
        y = (i * 104729) % H
        d.point((x, y), fill=(180, 184, 174) if i % 2 else (148, 152, 143))
    return im


def hatch_layer(w: int, h: int) -> Image.Image:
    ov = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    for i in range(-h, w, 14):
        d.line((i, 0, i + h, h), fill=UI_HATCH + (42,), width=1)
    return ov


def tint_zone(im: Image.Image, box, color, alpha: int, hatch: bool = False) -> None:
    x, y, w, h = box
    crop = im.crop((x, y, x + w, y + h)).convert("RGBA")
    ov = Image.new("RGBA", (w, h), color + (alpha,))
    out = Image.alpha_composite(crop, ov)
    if hatch:
        out = Image.alpha_composite(out, hatch_layer(w, h))
    im.paste(out.convert("RGB"), (x, y))


def draw_board(im: Image.Image, box, cell: int, grid: bool = True) -> None:
    x, y, w, h = box
    d = ImageDraw.Draw(im)
    # 侧边/阴影
    d.rectangle((x + 10, y + h, x + w + 10, y + h + 18), fill=(112, 116, 110))
    d.rectangle((x, y + h, x + w, y + h + 16), fill=BOARD_SIDE)
    d.rectangle((x, y + h, x + w, y + h + 4), fill=(226, 226, 218))
    # 平台
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=BOARD, outline=(238, 238, 230), width=3)
    if grid:
        for c in range(9):
            d.line((x + c * cell, y, x + c * cell, y + h), fill=GRID, width=1)
        for r in range(5):
            d.line((x, y + r * cell, x + w, y + r * cell), fill=GRID, width=1)


def draw_slots(im: Image.Image, v: dict) -> None:
    d = ImageDraw.Draw(im)
    # bench 8 槽
    bx, by, bw, bh = v["bench"]
    for i in range(8):
        x = bx + 4 + i * (bw // 8)
        d.rectangle((x, by + 18, x + (bw // 8) - 10, by + bh - 12), outline=UI_LINE, width=2)
    # shop 5 卡
    if v["shop"]:
        sx, sy, sw, sh = v["shop"]
        for i in range(5):
            x = sx + 8 + i * ((sw - 16) // 5)
            d.rectangle((x, sy + 14, x + ((sw - 16) // 5) - 10, sy + sh - 12), outline=UI_LINE, width=2)
    # top 三段
    tx, ty, tw, th = v["top"]
    for i in (1, 2):
        x = tx + tw * i // 3
        d.line((x, ty + 12, x, ty + th - 12), fill=UI_LINE, width=2)
    # left 羁绊/装备分界
    lx, ly, lw, lh = v["left"]
    d.line((lx + 10, ly + int(lh * 0.58), lx + lw - 10, ly + int(lh * 0.58)), fill=UI_LINE, width=2)


def draw_zones(im: Image.Image, v: dict, layout: bool) -> None:
    top, left, right = v["top"], v["left"], v["right"]
    bench, shop, board = v["bench"], v["shop"], v["board"]

    if layout:
        for box, key, alpha in [
            (top, "top", 120), (left, "left", 120), (right, "right", 120),
            (board, "board", 110), (bench, "bench", 120),
        ]:
            tint_zone(im, box, COL[key], alpha, False)
        if shop:
            tint_zone(im, shop, COL["shop"], 120, False)
    else:
        for box in [top, left, right, bench] + ([shop] if shop else []):
            tint_zone(im, box, UI_TINT, 92, True)
            x, y, w, h = box
            ImageDraw.Draw(im).rectangle((x, y, x + w - 1, y + h - 1), outline=UI_LINE, width=3)
    draw_board(im, board, v["cell"])
    draw_slots(im, v)


def label(im: Image.Image, xy, title: str, sub: str, size: int = 20) -> None:
    d = ImageDraw.Draw(im)
    f1, f2 = F(size, True), F(max(12, size - 6))
    tw = max(d.textlength(title, font=f1), d.textlength(sub, font=f2))
    th = size + 8 + f2.size + 10
    d.rectangle((xy[0] - 8, xy[1] - 6, xy[0] + tw + 8, xy[1] + th), fill=(20, 20, 24))
    d.text(xy, title, font=f1, fill=TEXT)
    d.text((xy[0], xy[1] + size + 6), sub, font=f2, fill=MUTED)


def make_layout(v: dict) -> None:
    W, H = v["W"], v["H"]
    im = base_image(W, H)
    draw_zones(im, v, layout=True)
    d = ImageDraw.Draw(im)

    # 分区标注
    label(im, (v["top"][0] + 14, v["top"][1] + 10), "TOP HUD", "回合节点 / 计时条 / 左上保险血量")
    label(im, (v["left"][0] + 12, v["left"][1] + 12), "LEFT", "羁绊栏 + 左下装备栏", 18)
    label(im, (v["right"][0] + 12, v["right"][1] + 12), "RIGHT UI", "右键信息栏 · 1/4 屏 · 可开关", 18)
    label(im, (v["board"][0] + 14, v["board"][1] + 12),
          "BOARD  %d×%d×%d" % (8, 4, v["cell"]),
          "战斗区 · 尽量居中 · 背景不放建筑", 22)
    label(im, (v["bench"][0] + 14, v["bench"][1] + 8), "BENCH", "8 槽 · 常驻", 18)
    if v["shop"]:
        label(im, (v["shop"][0] + 14, v["shop"][1] + 8), "SHOP", "5 卡 · 位于 bench 下方", 18)

    # 页眉/页脚：不压 1600×900 布局
    header = 64
    footer = 40
    canvas = Image.new("RGB", (W, H + header + footer), (20, 20, 24))
    canvas.paste(im, (0, header))
    cd = ImageDraw.Draw(canvas)
    cd.text((24, 8), v["title"], font=F(24, True), fill=TEXT)
    cd.text((24, 38), v["sub"], font=F(14), fill=MUTED)
    cd.text((24, H + header + 10),
            "实际画布 %d×%d · SAFE %d · 8×4×%d · 单位 128×128" % (W, H, v["margin"], v["cell"]),
            font=F(14), fill=MUTED)
    cd.rectangle((0, header - 1, W - 1, H + header), outline=(238, 238, 230), width=1)

    out = os.path.join(OUT, "battle_map_%s_layout.png" % v["key"])
    canvas.save(out)
    print(out, canvas.size)


def make_graybox(v: dict) -> None:
    im = base_image(v["W"], v["H"])
    draw_zones(im, v, layout=False)
    out = os.path.join(OUT, "battle_map_%s_graybox.png" % v["key"])
    im.save(out)
    print(out, im.size)


def make_boardonly_128_1600() -> None:
    """无 UI 压暗的纯背景灰盒：只保留棋盘平台，无 UI 块/网格。"""
    W, H = 1600, 900
    im = base_image(W, H, checker=False)
    draw_board(im, (226, 158, 1024, 512), 128, grid=False)
    out = os.path.join(OUT, "battle_map_128_1600_boardonly_graybox.png")
    im.save(out)
    print(out, im.size)


if __name__ == "__main__":
    for variant in VARIANTS:
        c = compute(variant)
        if c["overflow"]:
            print("WARN overflow:", variant["key"])
        make_layout(c)
        make_graybox(c)
    make_boardonly_128_1600()
