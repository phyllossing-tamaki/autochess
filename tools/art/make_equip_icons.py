"""装备图标 32×32 横排，顺序 = EQP_001..006，最后一格是通用箱子。
python tools/art/make_equip_icons.py"""
from PIL import Image, ImageDraw

N = 32
O = "2a1b2c"
S = dict(steel="4b5876 7f93a8 b7c8cf eef6ee", wood="5b3428 8d5636 bf8449 e6b670", gold="7d4a24 b87a33 e6b04c ffe59a",
         straw="7a5426 b2833c dcb45f f7dd97", red="6b2436 a33a42 d5604f f59a72", orb="2b4a86 3f86bd 6fcbdc d9fbf4", violet="4a3170 7a50a8 ad83d2 e3c6f4")
S = {k: ["#" + c for c in v.split()] for k, v in S.items()}


def outline(im):
    a = im.getchannel("A").load(); out = im.copy(); p = out.load()
    for y in range(N):
        for x in range(N):
            if a[x, y] == 0 and any(0 <= x + i < N and 0 <= y + j < N and a[x + i, y + j] for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                p[x, y] = tuple(int(O[i:i + 2], 16) for i in (0, 2, 4)) + (255,)
    return out


def new():
    im = Image.new("RGBA", (N, N)); return im, ImageDraw.Draw(im)


def diag(d, x0, y0, n, cols):
    """沿 ↗ 方向画一条多色斜带，cols 从左上到右下。"""
    for i in range(n):
        for k, c in enumerate(cols):
            d.point((x0 + i + (k + 1) // 2, y0 - i + k // 2), fill=c)


def sword():
    im, d = new(); s, g, w = S["steel"], S["gold"], S["wood"]
    diag(d, 10, 20, 17, [s[3], s[3], s[2], s[2], s[1], s[0]])
    d.polygon([(27, 3), (29, 2), (29, 5), (27, 6)], fill=s[3])
    d.line([(6, 16), (15, 25)], fill=g[2], width=3); d.line([(6, 15), (15, 24)], fill=g[3])
    d.line([(9, 22), (5, 26)], fill=w[1], width=3); d.line([(8, 22), (5, 25)], fill=w[2])
    d.rectangle((2, 26, 5, 29), fill=g[2]); d.point((3, 27), fill=g[3])
    return im


def spear():
    im, d = new(); s, w, r = S["steel"], S["wood"], S["red"]
    diag(d, 3, 27, 19, [w[3], w[2], w[1]])
    d.polygon([(20, 6), (29, 2), (25, 11), (20, 12)], fill=s[2])
    d.polygon([(20, 6), (29, 2), (21, 10)], fill=s[3]); d.line([(25, 10), (28, 4)], fill=s[1])
    d.rectangle((17, 11, 20, 14), fill=r[2]); d.line([(16, 14), (13, 18)], fill=r[1], width=2); d.line([(20, 14), (19, 18)], fill=r[2], width=2)
    return im


def shield():
    im, d = new(); s, w, g = S["steel"], S["wood"], S["gold"]
    d.ellipse((3, 3, 28, 28), fill=s[1]); d.arc((3, 3, 28, 28), 160, 300, fill=s[3], width=2); d.arc((3, 3, 28, 28), 330, 110, fill=s[0], width=2)
    d.ellipse((6, 6, 25, 25), fill=w[2])
    for x in (11, 16, 21): d.line([(x, 7), (x, 24)], fill=w[1])
    d.arc((6, 6, 25, 25), 170, 290, fill=w[3])
    d.ellipse((11, 11, 20, 20), fill=g[1]); d.ellipse((12, 12, 18, 18), fill=g[2]); d.rectangle((13, 13, 14, 14), fill=g[3])
    return im


def orb():
    im, d = new(); o, g = S["orb"], S["gold"]
    d.ellipse((6, 2, 26, 22), fill=o[0]); d.ellipse((6, 2, 24, 20), fill=o[1]); d.ellipse((9, 4, 20, 15), fill=o[2])
    d.rectangle((11, 6, 14, 8), fill=o[3]); d.point((10, 9), fill=o[3]); d.arc((9, 7, 23, 20), 20, 90, fill=o[2])
    d.polygon([(8, 21), (24, 21), (21, 25), (11, 25)], fill=g[2]); d.line([(9, 21), (20, 21)], fill=g[3])
    d.rectangle((8, 26, 24, 28), fill=g[1]); d.line([(8, 26), (20, 26)], fill=g[2])
    return im


def staff():
    im, d = new(); w, v, g = S["wood"], S["violet"], S["gold"]
    diag(d, 3, 27, 16, [w[3], w[2], w[1]])
    d.arc((15, 3, 29, 17), 120, 360, fill=g[2], width=2); d.arc((15, 3, 29, 17), 180, 270, fill=g[3], width=1)
    d.polygon([(22, 5), (26, 10), (22, 15), (18, 10)], fill=v[1]); d.polygon([(22, 5), (22, 14), (18, 10)], fill=v[2]); d.line([(21, 8), (20, 10)], fill=v[3])
    d.rectangle((15, 14, 18, 17), fill=g[2])
    return im


def sandal():
    im, d = new(); s, r = S["straw"], S["red"]
    for ox, oy in ((12, 0), (0, 5)):
        d.ellipse((4 + ox, 3 + oy, 15 + ox, 15 + oy), fill=s[2]); d.ellipse((5 + ox, 12 + oy, 14 + ox, 23 + oy), fill=s[2])
        d.rectangle((5 + ox, 9 + oy, 14 + ox, 17 + oy), fill=s[2])
        for y in range(6, 22, 3): d.line([(6 + ox, y + oy), (13 + ox, y + oy)], fill=s[1])
        d.arc((4 + ox, 3 + oy, 15 + ox, 15 + oy), 150, 290, fill=s[3])
        d.line([(10 + ox, 6 + oy), (5 + ox, 13 + oy)], fill=r[2], width=2); d.line([(10 + ox, 6 + oy), (14 + ox, 13 + oy)], fill=r[1], width=2)
    return im


def crate():
    im, d = new(); w, g = S["wood"], S["gold"]
    d.rectangle((4, 9, 27, 27), fill=w[2]); d.polygon([(4, 9), (8, 5), (24, 5), (27, 9)], fill=w[3])
    for y in (15, 21): d.line([(4, y), (27, y)], fill=w[1])
    d.rectangle((4, 9, 6, 27), fill=w[1]); d.rectangle((25, 9, 27, 27), fill=w[0]); d.rectangle((13, 12, 18, 18), fill=g[2]); d.line([(13, 12), (18, 12)], fill=g[3])
    return im


ICONS = [sword, spear, shield, orb, staff, sandal, crate]
sheet = Image.new("RGBA", (N * len(ICONS), N))
for i, f in enumerate(ICONS):
    sheet.paste(outline(f()), (i * N, 0))
sheet.save("assets/sprites/ui/equip_icons_32.png")
