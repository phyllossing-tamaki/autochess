# -*- coding: utf-8 -*-
"""128 棋盘布局示意 + 公司识别 v1（评审用）。

输出：
  docs/battle_board_128_1920_mock.png   1920x1080，1:1 单位尺度
  docs/battle_board_128_compare.png     1600 vs 1920 留白对比
  docs/art/company_identity_v1.png      公司识别 v1（徽记/色板/应用）
  docs/art/company_fade_v1.png          公司痕迹随层深递减

全部为程序化示意，不代表最终美术质量。
"""

from __future__ import annotations

import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DOCS = os.path.join(ROOT, "docs")
ART = os.path.join(DOCS, "art")
os.makedirs(ART, exist_ok=True)

C = {
    "bg": (13, 15, 20),
    "panel": (22, 27, 38),
    "panel2": (17, 21, 31),
    "line": (43, 52, 70),
    "line2": (58, 70, 92),
    "text": (236, 240, 247),
    "muted": (146, 157, 176),
    "brass": (192, 138, 74),
    "brass_d": (144, 90, 62),
    "green": (47, 93, 74),
    "green_l": (94, 140, 116),
    "cyan": (84, 166, 195),
    "red": (228, 87, 76),
    "magenta": (224, 90, 168),
    "gold": (232, 180, 92),
    "wood": (138, 90, 53),
    "wood_d": (104, 66, 40),
    "parch": (214, 199, 168),
    "tileA": (43, 52, 70),
    "tileB": (47, 58, 78),
    "stone": (74, 84, 104),
    "iron": (96, 104, 120),
}

CELL = 128
BOARD = (328, 242, 1024, 512)


def F(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    p = r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc"
    return ImageFont.truetype(p, size)


def txt(d, xy, s, size=18, color=None, bold=False, anchor=None):
    d.text(xy, s, font=F(size, bold), fill=color or C["text"], anchor=anchor)


def rect(d, box, fill=None, outline=None, width=1):
    d.rectangle(box, fill=fill, outline=outline, width=width)


def hatch(d, box, color, step=16):
    """斜线纹理，严格裁剪在 box 内。"""
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    for k in range(-h, w, step):
        # 线段: (x0+k, y0) -> (x0+k+h, y1)
        ax, ay = x0 + k, y0
        bx, by = x0 + k + h, y1
        t0, t1 = 0.0, 1.0
        # x 裁剪
        if ax < x0:
            t0 = max(t0, (x0 - ax) / (bx - ax))
        if bx > x1:
            t1 = min(t1, (x1 - ax) / (bx - ax))
        if t0 < t1:
            d.line([(ax + (bx - ax) * t0, ay + (by - ay) * t0),
                    (ax + (bx - ax) * t1, ay + (by - ay) * t1)], fill=color, width=1)


def region(d, box, color=None, hatch_col=(31, 38, 52)):
    x, y, w, h = box
    rect(d, (x, y, x + w, y + h), fill=C["panel"], outline=C["line2"])
    hatch(d, (x, y, x + w, y + h), hatch_col)
    rect(d, (x, y, x + w, y + h), outline=color or C["line2"])


def wrap(d, xy, s, width, size=15, color=None, lh=22):
    x, y = xy
    line = ""
    for ch in s:
        if d.textlength(line + ch, font=F(size)) > width:
            txt(d, (x, y), line, size, color or C["muted"])
            line = ch
            y += lh
        else:
            line += ch
    txt(d, (x, y), line, size, color or C["muted"])
    return y + lh


def paste_unit(img, path, x, y, crop=None):
    im = Image.open(path).convert("RGBA")
    if crop:
        im = im.crop(crop)
    img.alpha_composite(im, (int(x), int(y)))


# ---------------------------------------------------------------- 布局 mock
def board_mock():
    W, H = 1920, 1080
    img = Image.new("RGBA", (W, H), (*C["bg"], 255))
    d = ImageDraw.Draw(img)

    # 区域按真实坐标绘制；标题放进空的 TOP HUD 里，保证 1920×1080 不被抬高
    region(d, (24, 24, 1872, 96), C["gold"])
    txt(d, (44, 34), "8×4×128 · 1920×1080 · 独立商店（separate）", 30, C["text"], True)
    txt(d, (44, 76), "1:1 单位尺度 · 单位画布 128 · 地砖 128 · Boss 256 占 2×2（品红框）· 非终稿",
        16, C["muted"])
    txt(d, (1880, 86), "TOP HUD 24,24 1872×96", 15, C["gold"], True, anchor="rs")

    region(d, (24, 144, 240, 912), C["green_l"])
    txt(d, (44, 158), "LEFT", 20, C["green_l"], True)
    txt(d, (44, 188), "羁绊 / 装备", 16, C["muted"])
    txt(d, (44, 214), "240×912", 14, C["muted"])

    region(d, (1392, 144, 480, 912), C["cyan"])
    txt(d, (1412, 158), "RIGHT", 20, C["cyan"], True)
    txt(d, (1412, 188), "信息栏 / 商店入口", 16, C["muted"])
    txt(d, (1412, 214), "480×912", 14, C["muted"])

    # bench（先画槽，再画标题）
    region(d, (328, 876, 1024, 180), C["brass"])
    for i in range(8):
        x = 328 + i * CELL
        rect(d, (x + 3, 882, x + CELL - 3, 1042), fill=C["panel2"], outline=C["line2"])
    txt(d, (340, 840), "BENCH   328,876   1024×180   8 槽 ×128", 18, C["brass"], True)

    # board
    bx, by, bw, bh = BOARD
    rect(d, (bx - 4, by - 4, bx + bw + 4, by + bh + 4), outline=C["brass"], width=2)
    for gy in range(4):
        for gx in range(8):
            x, y = bx + gx * CELL, by + gy * CELL
            rect(d, (x, y, x + CELL, y + CELL),
                 fill=C["tileA"] if (gx + gy) % 2 == 0 else C["tileB"])
    for gx in range(9):
        d.line((bx + gx * CELL, by, bx + gx * CELL, by + bh), fill=(84, 166, 195, 70))
    for gy in range(5):
        d.line((bx, by + gy * CELL, bx + bw, by + gy * CELL), fill=(84, 166, 195, 70))
    txt(d, (bx, by - 34), "BOARD   328,242   1024×512 = 8×4×128", 20, C["gold"], True)

    # units
    hero = os.path.join(ROOT, "assets", "sprites", "units", "hero_sheet.png")
    pala = os.path.join(ROOT, "docs", "rika-test", "paladin_idle_v2_frames", "frame_00.png")
    golem = os.path.join(ROOT, "assets", "sprites", "units", "monster_golem.png")
    hydra = os.path.join(ROOT, "assets", "sprites", "units", "monster_hydra.png")
    dragon = os.path.join(ROOT, "assets", "sprites", "units", "monster_stone_dragon.png")

    def cell_xy(i, j):
        return bx + i * CELL, by + j * CELL

    for path, ci, cj, name, col in (
        (pala, 1, 1, "128 英雄", C["cyan"]),
        (hero, 0, 2, "128 英雄(旧)", C["cyan"]),
        (golem, 5, 3, "128 怪", C["muted"]),
    ):
        x, y = cell_xy(ci, cj)
        paste_unit(img, path, x, y + 2, crop=(0, 0, 128, 128) if path == hero else None)
        txt(d, (x + 4, y + 4), name, 14, col, True)

    for path, ci, cj in ((dragon, 6, 0), (hydra, 6, 2)):
        x, y = cell_xy(ci, cj)
        paste_unit(img, path, x, y)
        for k in range(3):
            d.line((x, y + k * CELL, x + 2 * CELL, y + k * CELL), fill=C["magenta"], width=2)
        d.line((x, y, x, y + 2 * CELL), fill=C["magenta"], width=2)
        d.line((x + 2 * CELL, y, x + 2 * CELL, y + 2 * CELL), fill=C["magenta"], width=2)
        txt(d, (x + 4, y + 2 * CELL - 22), "Boss 256 / 2×2", 14, C["magenta"], True)

    # ruler
    rx = bx - 26
    d.line((rx, by, rx, by + CELL), fill=C["brass"], width=2)
    d.line((rx - 6, by, rx + 6, by), fill=C["brass"], width=2)
    d.line((rx - 6, by + CELL, rx + 6, by + CELL), fill=C["brass"], width=2)
    txt(d, (rx - 10, by + CELL // 2), "128", 16, C["brass"], True, anchor="rm")

    # notes（棋盘与 bench 之间）
    notes = [
        "棋盘 1024×512，占屏宽 53%；上下留白 122 / 364。左右栏 240 / 480，栏间距 40。",
        "128 单位与 128 格 1:1；内容区 96 宽，相邻单位之间留 32px；底部余量 24。",
        "Boss 256 画布占 2×2，需要 BattleUnit.footprint；普通单位一律 128。",
    ]
    for i, s in enumerate(notes):
        txt(d, (340, 764 + i * 24), "· " + s, 17, C["muted"])

    img.convert("RGB").save(os.path.join(DOCS, "battle_board_128_1920_mock.png"))


# ---------------------------------------------------------------- 对比
def draw_simple(d, ox, oy, scale, W, H, margin, top_h, left_w, right_w, bench_h, gap):
    def r(b):
        return (ox + int(b[0] * scale), oy + int(b[1] * scale),
                ox + int((b[0] + b[2]) * scale), oy + int((b[1] + b[3]) * scale))
    cell = 128
    bw, bh = 8 * cell, 4 * cell
    top = (margin, margin, W - 2 * margin, top_h)
    top_b = margin + top_h
    left = (margin, top_b + gap, left_w, H - margin - (top_b + gap))
    right = (W - margin - right_w, top_b + gap, right_w, H - margin - (top_b + gap))
    x0 = margin + left_w + gap
    x1 = W - margin - right_w - gap
    bx = x0 + (x1 - x0 - bw) // 2
    bench_y = H - margin - bench_h
    y0 = top_b + gap
    y1 = bench_y - gap
    by = y0 + (y1 - y0 - bh) // 2
    board = (bx, by, bw, bh)
    bench = (bx, bench_y, bw, bench_h)

    for b, col, name in ((top, C["gold"], "TOP"), (left, C["green_l"], "LEFT"),
                         (right, C["cyan"], "RIGHT"), (bench, C["brass"], "BENCH")):
        rect(d, r(b), fill=C["panel"], outline=col)
        txt(d, (r(b)[0] + 6, r(b)[1] + 4), name, max(11, int(26 * scale)), col, True)
    rect(d, r(board), fill=(30, 37, 52), outline=C["brass"], width=2)
    for gx in range(9):
        X = r(board)[0] + gx * cell * scale
        d.line((X, r(board)[1], X, r(board)[3]), fill=(84, 166, 195, 80))
    for gy in range(5):
        Y = r(board)[1] + gy * cell * scale
        d.line((r(board)[0], Y, r(board)[2], Y), fill=(84, 166, 195, 80))


def compare_mock():
    W, H = 1700, 780
    img = Image.new("RGBA", (W, H), (*C["bg"], 255))
    d = ImageDraw.Draw(img)
    txt(d, (40, 28), "128 棋盘：1600×900 vs 1920×1080 留白对比（同比例）", 30, C["text"], True)
    txt(d, (40, 70), "两图等比缩放；看棋盘以外还剩多少空间可放 UI / 商店 / 装饰", 17, C["muted"])

    s1, s2 = 0.42, 0.5
    draw_simple(d, 40, 130, s1, 1920, 1080, 24, 96, 240, 480, 180, 24)
    draw_simple(d, 880, 130, s2, 1600, 900, 24, 88, 176, 300, 160, 16)
    txt(d, (40, 106), "1920×1080  · 右栏 480 / 左栏 240", 18, C["gold"], True)
    txt(d, (880, 106), "1600×900  · 右栏 300 / 左栏 176", 18, C["red"], True)

    yy = 130 + int(1080 * s1) + 40
    notes = [
        "1920：棋盘 1024×512，占屏宽 53%；右栏 480 可放完整信息 + 商店独立面板；上下留白 122 / 364。",
        "1600：棋盘同尺寸，占屏宽 64%；右栏仅 300（18.75%），装备栏必须 3+2，商店只能独立弹层；上下留白 122 / 244。",
        "结论：要 128 格，1920 是舒服的；1600 能用但 UI 永久偏挤，且商店不能 inline。",
    ]
    for i, s in enumerate(notes):
        txt(d, (40, yy + i * 28), s, 18, C["muted"])
    img.convert("RGB").save(os.path.join(DOCS, "battle_board_128_compare.png"))


# ---------------------------------------------------------------- 徽记
def emblem_keyhole(n=64):
    im = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse((4, 4, n - 4, n - 4), fill=(*C["green"], 255), outline=(*C["brass"], 255), width=max(3, n // 18))
    d.ellipse((n // 5, n // 5, n - n // 5, n - n // 5), outline=(*C["brass_d"], 255), width=1)
    d.rectangle((n // 2 - 4, n // 2 - 4, n // 2 + 4, int(n * 0.84)), fill=(10, 12, 16, 255))
    for w_, y_ in ((14, 0.58), (9, 0.69), (5, 0.80)):
        d.rectangle((n // 2 - w_ // 2, int(n * y_), n // 2 + w_ // 2 - 1, int(n * y_) + 2), fill=(*C["brass"], 255))
    return im


def emblem_well(n=64):
    im = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    s = n / 64.0
    pts = [(32 * s, 3 * s), (57 * s, 17 * s), (57 * s, 47 * s), (32 * s, 61 * s),
           (7 * s, 47 * s), (7 * s, 17 * s)]
    d.polygon(pts, fill=(*C["green"], 255))
    d.line(pts + [pts[0]], fill=(*C["brass"], 255), width=max(3, int(4 * s)))
    d.ellipse((21 * s, 24 * s, 43 * s, 48 * s), fill=(10, 12, 16, 255),
              outline=(*C["brass"], 255), width=max(2, int(2 * s)))
    d.line((12 * s, 15 * s, 52 * s, 15 * s), fill=(*C["brass"], 255), width=max(3, int(4 * s)))
    d.line((17 * s, 15 * s, 17 * s, 27 * s), fill=(*C["brass"], 255), width=max(2, int(3 * s)))
    d.line((47 * s, 15 * s, 47 * s, 27 * s), fill=(*C["brass"], 255), width=max(2, int(3 * s)))
    d.line((32 * s, 30 * s, 32 * s, 46 * s), fill=(*C["brass_d"], 255), width=max(1, int(2 * s)))
    return im


def emblem_gate(n=64):
    im = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    s = n / 64.0
    d.ellipse((4 * s, 4 * s, 60 * s, 60 * s), fill=(*C["green"], 255),
              outline=(*C["brass"], 255), width=max(3, int(4 * s)))
    d.line((17 * s, 22 * s, 32 * s, 38 * s), fill=(*C["brass"], 255), width=max(4, int(6 * s)))
    d.line((32 * s, 38 * s, 47 * s, 22 * s), fill=(*C["brass"], 255), width=max(4, int(6 * s)))
    d.rectangle((16 * s, 45 * s, 48 * s, 50 * s), fill=(*C["brass"], 255))
    d.rectangle((21 * s, 50 * s, 24 * s, 57 * s), fill=(*C["brass_d"], 255))
    d.rectangle((40 * s, 50 * s, 43 * s, 57 * s), fill=(*C["brass_d"], 255))
    return im


def scaled(em, n):
    return em.resize((n, n), Image.NEAREST)


def stamp_keyhole(d, cx, cy, s, ink):
    """在木箱上盖的火漆/油墨印：只画线条，不填底。"""
    r = s // 2
    d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=ink, width=max(2, s // 16))
    d.ellipse((cx - r + s // 7, cy - r + s // 7, cx + r - s // 7, cy + r - s // 7),
              outline=ink, width=1)
    d.rectangle((cx - s // 10, cy - s // 6, cx + s // 10, cy + r - s // 8), fill=ink)
    for k, y_ in enumerate((0.18, 0.34, 0.50)):
        w_ = s // 5 - k * (s // 14)
        d.line((cx - w_, cy + int(r * y_), cx + w_, cy + int(r * y_)), fill=(150, 104, 66), width=max(1, s // 24))


def draw_crate(d, x, y, w, h, stamped=True):
    rect(d, (x, y, x + w, y + h), fill=C["wood"], outline=C["wood_d"], width=2)
    for i in range(1, 4):
        d.line((x, y + i * h // 4, x + w, y + i * h // 4), fill=C["wood_d"])
    d.line((x + 6, y + 6, x + w - 6, y + h - 6), fill=C["wood_d"], width=2)
    if stamped:
        stamp_keyhole(d, x + w // 2, y + h // 2 - h // 12, min(w, h) // 2 - 6, (40, 56, 44))
        txt(d, (x + w // 2, y + h - 16), "渊垦 · 07", 13, (44, 34, 22), True, anchor="mm")


def draw_plate(d, x, y, w, h, line1="浅层 03 · 第 12 勘察队", line2="ABYSS RECLAMATION · 0412"):
    rect(d, (x, y, x + w, y + h), fill=C["brass"], outline=C["brass_d"], width=2)
    rect(d, (x + 5, y + 5, x + w - 5, y + h - 5), outline=C["brass_d"])
    for cx, cy in ((x + 11, y + 11), (x + w - 11, y + 11), (x + 11, y + h - 11), (x + w - 11, y + h - 11)):
        d.ellipse((cx - 3, cy - 3, cx + 3, cy + 3), fill=C["brass_d"])
    txt(d, (x + w // 2, y + h * 0.36), line1, max(11, int(h * 0.26)), (42, 30, 16), True, anchor="mm")
    txt(d, (x + w // 2, y + h * 0.70), line2, max(9, int(h * 0.17)), (74, 54, 30), anchor="mm")


def draw_banner(img, d, x, y, w, h, em):
    rect(d, (x, y, x + w, y + h), fill=(*C["green"], 255), outline=C["brass_d"], width=2)
    d.line((x + 8, y + 8, x + w - 8, y + 8), fill=C["brass"])
    e = scaled(em, max(24, int(w * 0.55)))
    img.alpha_composite(e, (x + w // 2 - e.width // 2, y + int(h * 0.12)))
    # 下摆
    for i in range(0, w, 8):
        d.polygon([(x + i, y + h), (x + i + 4, y + h - 8), (x + i + 8, y + h)], fill=C["brass_d"])


def draw_patch(img, d, x, y, w, h, em, num="12"):
    pts = [(x, y + h * 0.1), (x + w // 2, y), (x + w, y + h * 0.1),
           (x + w, y + h * 0.8), (x + w // 2, y + h), (x, y + h * 0.8)]
    d.polygon(pts, fill=(*C["green"], 255), outline=C["brass"], width=2)
    e = scaled(em, int(w * 0.42))
    img.alpha_composite(e, (x + w // 2 - e.width // 2, y + int(h * 0.20)))
    txt(d, (x + w // 2, y + int(h * 0.80)), num, max(10, int(w * 0.16)), C["brass"], True, anchor="mm")


def draw_pass(d, x, y, w, h):
    rect(d, (x, y, x + w, y + h), fill=C["parch"], outline=(120, 104, 76), width=2)
    rect(d, (x + 8, y + 8, x + w - 8, y + h - 8), outline=(154, 136, 104))
    rect(d, (x + 16, y + 20, x + 76, y + 84), fill=(96, 104, 96), outline=(120, 104, 76))
    txt(d, (x + 88, y + 20), "通行证", 20, (52, 40, 24), True)
    txt(d, (x + 88, y + 50), "编号 0417", 14, (70, 56, 36))
    txt(d, (x + 88, y + 72), "浅层 · 03 入口", 13, (70, 56, 36))
    txt(d, (x + 88, y + 94), "有效期：本次勘察", 11, (90, 74, 50))
    d.ellipse((x + w - 54, y + h - 54, x + w - 20, y + h - 20), outline=(150, 60, 50), width=3)


def gate_image(w=380, h=240, text="渊垦 · 浅层 03 入口"):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    pad = int(w * 0.05)
    # 石框
    d.rectangle((pad, int(h * 0.20), w - pad, h), outline=C["stone"], width=max(6, w // 40))
    d.rectangle((pad, int(h * 0.20), w - pad, int(h * 0.30)), fill=(44, 52, 68))
    # 铁栅
    ix0, ix1 = pad + w // 18, w - pad - w // 18
    for i in range(6):
        bx = ix0 + (ix1 - ix0) * i / 5
        d.line((bx, int(h * 0.28), bx, h - h // 30), fill=C["iron"], width=max(4, w // 70))
    d.line((ix0, int(h * 0.55), ix1, int(h * 0.55)), fill=C["iron"], width=max(4, w // 70))
    # 铭牌
    d.rectangle((pad + 6, 4, w - pad - 6, int(h * 0.20)), fill=C["brass"], outline=C["brass_d"])
    fsize = max(11, int(h * 0.085))
    d.text((w // 2, int(h * 0.12)), text, font=F(fsize, True), fill=(42, 30, 16), anchor="mm")
    return im


def draw_desk(d, x, y, w, h, label="登记"):
    rect(d, (x, y, x + w, y + h), fill=C["green"], outline=C["brass_d"], width=2)
    rect(d, (x + 6, y + 6, x + w - 6, y + int(h * 0.52)), fill=(18, 22, 30), outline=C["brass_d"])
    txt(d, (x + w // 2, y + int(h * 0.74)), label, max(10, int(min(w, h) * 0.17)), C["text"], True, anchor="mm")


# ---------------------------------------------------------------- 公司识别
def company_identity():
    W, H = 1920, 1080
    img = Image.new("RGBA", (W, H), (*C["bg"], 255))
    d = ImageDraw.Draw(img)

    txt(d, (40, 32), "公司识别 v1 · 「渊垦」ABYSS RECLAMATION", 34, C["text"], True)
    txt(d, (40, 78), "定位：不是地城的主人，是出入口的垄断者。徽记只出现在「公司能到达的地方」。",
        19, C["muted"])

    ems = [
        ("A · 井口阶梯", emblem_keyhole(), "钥匙孔 = 入口控制；内部三级台阶 = 向下勘探。最易读，缩到 16px 仍成形。推荐主选。"),
        ("B · 竖井绞盘", emblem_well(), "六边铜印 = 官方铸印；绞盘 + 井口 = 把人/货送下去。『公司』感最强，适合做印章。"),
        ("C · 关闸", emblem_gate(), "下行箭头 + 闸门横杆 = 通行权。最像管制机构，但 16px 下偏细，建议只做大尺寸。"),
    ]
    for i, (name, em, desc) in enumerate(ems):
        px = 40 + i * 620
        rect(d, (px, 120, px + 580, 458), fill=C["panel"], outline=C["line2"])
        img.alpha_composite(scaled(em, 176), (px + 24, 146))
        img.alpha_composite(scaled(em, 48), (px + 220, 156))
        img.alpha_composite(scaled(em, 24), (px + 220, 216))
        img.alpha_composite(scaled(em, 16), (px + 220, 252))
        txt(d, (px + 220, 278), "48 / 24 / 16 px", 13, C["muted"])
        txt(d, (px + 24, 332), name, 22, C["gold"], True)
        wrap(d, (px + 24, 366), desc, 528, 15, C["muted"], 22)

    # 识别色
    txt(d, (40, 484), "识别色", 22, C["gold"], True)
    chips = [("地城墨", C["bg"]), ("深石", C["stone"]), ("黄铜", C["brass"]), ("暗铜", C["brass_d"]),
             ("公司绿", C["green"]), ("魔法青", C["cyan"]), ("危险红", C["red"]),
             ("稀有品红", C["magenta"]), ("纸/羊皮", C["parch"])]
    for i, (n, col) in enumerate(chips):
        x = 40 + i * 200
        rect(d, (x, 518, x + 180, 574), fill=col, outline=C["line"])
        txt(d, (x, 582), n, 15, C["muted"])
        txt(d, (x, 602), "#%02X%02X%02X" % col[:3], 13, C["muted"])

    # 应用
    txt(d, (40, 636), "应用：只出现在公司能触及的地方", 22, C["gold"], True)
    y0, ph = 668, 232
    panels = [(40, "① 补给木箱火漆印"), (340, "② 门框铜牌（编号 + 队伍）"),
              (640, "③ 营地布幡"), (940, "④ 雇员臂章"),
              (1240, "⑤ 通行证 / 工牌"), (1540, "⑥ 出入口关卡（核心）")]
    for x, _ in panels:
        rect(d, (x, y0, x + 280, y0 + ph), fill=C["panel2"], outline=C["line2"])

    draw_crate(d, 70, y0 + 40, 220, 150)
    draw_plate(d, 360, y0 + 80, 240, 72)
    draw_banner(img, d, 742, y0 + 16, 76, 196, emblem_well())
    draw_patch(img, d, 1020, y0 + 34, 120, 150, emblem_gate())
    draw_pass(d, 1262, y0 + 42, 236, 148)
    g = gate_image(380, 240)
    g = g.resize((240, 150), Image.NEAREST)
    img.alpha_composite(g, (1556, y0 + 26))
    draw_desk(d, 1576, y0 + 166, 74, 58)

    for x, cap in panels:
        txt(d, (x, y0 + ph + 10), cap, 15, C["muted"])

    txt(d, (40, 960), "规则：浅层（1–3）徽记密集、编号清晰；中层（4–6）只剩锈牌与废弃营地；深层（7+）无公司痕迹，只有前人遗物。",
        18, C["text"])
    txt(d, (40, 996), "示意稿，非终稿；徽记建议 A 为主、B 作机关/印章变体；字号用等宽/衬线感，避免现代无衬线。",
        15, C["muted"])
    txt(d, (40, 1022), "注意：公司垄断的是「出入口」，不是地城本体——徽记永远跟着人、货、门走，不跟地城走。",
        15, C["cyan"])
    img.convert("RGB").save(os.path.join(ART, "company_identity_v1.png"))


# ---------------------------------------------------------------- 分层递减
def company_fade():
    W, H = 1920, 660
    img = Image.new("RGBA", (W, H), (*C["bg"], 255))
    d = ImageDraw.Draw(img)
    txt(d, (40, 26), "公司痕迹随层深递减（示意 · 非终稿）", 28, C["text"], True)
    txt(d, (40, 66), "浅层 = 关卡/编号/营地/栈道；中层 = 锈牌/废弃营地；深层 = 无，只有地城本身与前人遗物",
        17, C["muted"])

    panels = [
        ("浅层 1–3  ·  公司痕迹：强", (34, 44, 60), C["gold"]),
        ("中层 4–6  ·  公司痕迹：弱", (26, 32, 45), C["muted"]),
        ("深层 7+  ·  公司痕迹：无", (17, 20, 28), C["cyan"]),
    ]
    for idx, (name, ground, col) in enumerate(panels):
        x = 40 + idx * 620
        y = 110
        w, h = 580, 500
        rect(d, (x, y, x + w, y + h), fill=(*ground, 255), outline=C["line2"])
        gy = y + 320
        # 俯视地面：整块同色 + 淡网格（不画地平线，避免和俯视视角矛盾）
        for gx in range(1, 6):
            d.line((x + gx * 96, y + 52, x + gx * 96, y + h - 1), fill=(84, 166, 195, 30))
        for gyy in range(1, 4):
            d.line((x + 1, y + 52 + gyy * 100, x + w - 1, y + 52 + gyy * 100), fill=(84, 166, 195, 30))
        txt(d, (x + 18, y + 16), name, 19, col, True)

        if idx == 0:
            g = gate_image(380, 240).resize((220, 140), Image.NEAREST)
            img.alpha_composite(g, (x + 20, gy - 140))
            draw_desk(d, x + 182, gy - 58, 62, 58)
            draw_crate(d, x + 300, gy - 78, 96, 78)
            draw_banner(img, d, x + 456, gy - 128, 52, 128, emblem_well())
        elif idx == 1:
            d.polygon([(x + 40, gy), (x + 130, gy - 130), (x + 220, gy)], fill=(50, 48, 42), outline=C["line2"])
            d.line((x + 130, gy - 130, x + 130, gy), fill=C["line2"])
            draw_plate(d, x + 296, gy - 58, 168, 58, "03 · 已废弃", "封存 / 待审计")
            d.line((x + 512, gy, x + 512, gy - 168), fill=C["line2"], width=3)
            d.polygon([(x + 512, gy - 168), (x + 566, gy - 148), (x + 512, gy - 108)], fill=(44, 62, 52))
            for i in range(14):
                d.ellipse((x + 36 + i * 36, gy + 8 + (i % 4) * 20, x + 50 + i * 36, gy + 14 + (i % 4) * 20),
                          fill=(52, 74, 58))
        else:
            for cx, cw, ch in ((x + 96, 54, 100), (x + 262, 40, 66), (x + 424, 62, 118)):
                d.polygon([(cx - cw, gy), (cx, gy - ch), (cx + cw, gy)], fill=(30, 40, 62))
                d.polygon([(cx, gy - ch), (cx + cw * 0.4, gy - ch * 0.4), (cx, gy - ch * 0.2)],
                          fill=(*C["cyan"], 160))
            # 破灯笼
            d.line((x + 336, gy, x + 336, gy - 36), fill=(64, 56, 44), width=3)
            d.ellipse((x + 323, gy - 56, x + 349, gy - 32), outline=(78, 66, 50), width=2)
            # 断旗一角
            d.polygon([(x + 176, gy), (x + 220, gy - 10), (x + 214, gy)], fill=(38, 52, 44))
            for i in range(12):
                d.ellipse((x + 90 + i * 34, gy + 30 + (i % 4) * 26, x + 97 + i * 34, gy + 34 + (i % 4) * 26),
                          fill=(*C["cyan"], 90))
        txt(d, (x + 18, y + h - 32), ["公司把人、货、门都标上号。", "只剩旧编号与废弃营地。", "公司到不了这里；只剩前人遗物。"][idx],
            15, col)

    img.convert("RGB").save(os.path.join(ART, "company_fade_v1.png"))


if __name__ == "__main__":
    board_mock()
    compare_mock()
    company_identity()
    company_fade()
    print("done")
