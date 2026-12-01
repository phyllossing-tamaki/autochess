# -*- coding: utf-8 -*-
"""像素美术风格参考板（3840x2720）。"""

from __future__ import annotations

import math
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.abspath(__file__))
IMG = os.path.join(ROOT, "images")

BG = (13, 15, 20)
TEXT = (238, 240, 245)
MUTED = (150, 157, 170)
LINE = (42, 47, 58)

TAG_COLORS = {
    "HI-BIT 奇幻": (122, 231, 196),
    "暗黑哥特": (232, 92, 70),
    "角色动画": (232, 180, 92),
    "电影感": (143, 184, 255),
    "策略棋盘": (183, 156, 255),
}


def F(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    path = r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc"
    if not os.path.exists(path):
        path = r"C:\Windows\Fonts\simhei.ttf"
    return ImageFont.truetype(path, size)


def cover(path: str, box, radius: int = 18) -> Image.Image:
    x, y, w, h = box
    im = Image.open(path).convert("RGB")
    s = max(w / im.width, h / im.height)
    im = im.resize((math.ceil(im.width * s), math.ceil(im.height * s)), Image.LANCZOS)
    left = (im.width - w) // 2
    top = (im.height - h) // 2
    im = im.crop((left, top, left + w, top + h))
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius=radius, fill=255)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.paste(im, (0, 0), mask)
    return out


def pill(base, x, y, label, fnt, fg, bg, padx=13, pady=7):
    ov = Image.new("RGBA", base.size, (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    b = od.textbbox((0, 0), label, font=fnt)
    w = b[2] - b[0] + padx * 2
    h = b[3] - b[1] + pady * 2
    od.rounded_rectangle((x, y, x + w, y + h), radius=h // 2, fill=bg)
    od.text((x + padx, y + pady - b[1]), label, font=fnt, fill=fg)
    base.alpha_composite(ov)


def card(base, x, y, w, h, img, title, note, tag):
    base.alpha_composite(cover(img, (x, y, w, h), 18), (x, y))
    d = ImageDraw.Draw(base)
    d.rounded_rectangle((x, y, x + w - 1, y + h - 1), radius=18, outline=LINE, width=2)

    ov = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    gh = 180
    for i in range(gh):
        a = int(248 * (i / gh) ** 1.3)
        od.line((0, h - gh + i, w, h - gh + i), fill=(7, 9, 13, a))
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius=18, fill=255)
    ov.putalpha(Image.composite(ov.getchannel("A"), Image.new("L", (w, h), 0), mask))
    base.alpha_composite(ov, (x, y))

    color = TAG_COLORS.get(tag, (122, 231, 196))
    pill(base, x + 14, y + 14, tag, F(17), (12, 14, 18), color + (235,), 12, 5)
    d.text((x + 20, y + h - 88), title, font=F(30, True), fill=TEXT)
    d.text((x + 20, y + h - 46), note, font=F(19), fill=(212, 218, 228))


def main():
    W, H = 3840, 2720
    base = Image.new("RGBA", (W, H), BG + (255,))
    d = ImageDraw.Draw(base)
    for gx in range(0, W, 96):
        d.line((gx, 0, gx, H), fill=(17, 20, 26), width=1)
    for gy in range(0, H, 96):
        d.line((0, gy, W, gy), fill=(17, 20, 26), width=1)

    d.text((90, 54), "PIXEL ART STYLE REFERENCES  /  2026", font=F(24, True), fill=(122, 231, 196))
    d.text((90, 94), "像素美术风格参考板", font=F(96, True), fill=TEXT)
    d.text((94, 228), "20 款  ·  5 种视觉语言  ·  面向 96px 地砖 / 128px 角色的 hi-bit 自走棋",
           font=F(28), fill=MUTED)
    d.text((3750, 112), "看风格，不看玩法", font=F(24), fill=MUTED, anchor="ra")
    d.line((90, 292, 3750, 292), fill=LINE, width=2)

    cw, ch, gx, gy = 860, 440, 24, 24
    x0 = (W - (cw * 4 + gx * 3)) // 2
    y0 = 310

    items = [
        ("sea_of_stars.jpg", "Sea of Stars 星之海", "动态光 + 影子，2D 也有体积", "HI-BIT 奇幻"),
        ("chained_echoes.jpg", "宿命残响 Chained Echoes", "高饱和奇幻 + 机甲，战斗 UI 分层", "HI-BIT 奇幻"),
        ("crosscode_2.jpg", "CrossCode", "明亮环境 + 高密度特效，像素也能“信息量大”", "HI-BIT 奇幻"),
        ("owlboy.jpg", "猫头鹰男孩 Owlboy", "细节密度：脸 / 手 / 武器", "HI-BIT 奇幻"),

        ("blasphemous2.jpg", "神之亵渎 2", "暗黑哥特：低饱和 + 血红点缀", "暗黑哥特"),
        ("last_faith.jpg", "The Last Faith", "巨物比例 + 恐怖剪影", "暗黑哥特"),
        ("moonscars.jpg", "Moonscars", "单色环境 + 高对比红 / 紫", "暗黑哥特"),
        ("vigil.jpg", "守夜人 Vigil", "冷色地下城 + 暖色火把", "暗黑哥特"),

        ("momodora.jpg", "莫莫多拉：月下告别", "动画感：发梢 / 裙摆 / 武器轨迹", "角色动画"),
        ("touhou_luna.jpg", "Touhou Luna Nights", "弹幕 / 时停的像素特效", "角色动画"),
        ("lodoss_2.jpg", "蒂德莉特的奇境冒险", "华丽边框 + 角色立绘式像素", "角色动画"),
        ("astlibra.jpg", "神之天平 Astlibra", "高速动作 + 大量粒子", "角色动画"),

        ("replaced.jpg", "REPLACED", "2.5D 电影感：景深 / 光晕 / 镜头", "电影感"),
        ("animal_well_3.jpg", "ANIMAL WELL", "单色氛围 + 发光生物", "电影感"),
        ("signalis.jpg", "SIGNALIS", "低分辨率 3D 像素 + CRT", "电影感"),
        ("rewinder.jpg", "山海旅人 The Rewinder", "水墨 + 像素，东方志怪", "电影感"),

        ("wargroove2.jpg", "战律 2 Wargroove", "阵营色 / 兵种剪影 / 地图层级", "策略棋盘"),
        ("last_spell.jpg", "最后的咒语", "暗色战场 + 高亮技能", "策略棋盘"),
        ("into_the_breach.jpg", "Into the Breach", "信息图形化：威胁线 / 网格", "策略棋盘"),
        ("dungeon_drafters.jpg", "魔卡地下城", "棋盘 + 卡牌 + 明亮色块", "策略棋盘"),
    ]

    for i, (img, title, note, tag) in enumerate(items):
        col, row = i % 4, i // 4
        x = x0 + col * (cw + gx)
        y = y0 + row * (ch + gy)
        card(base, x, y, cw, ch, os.path.join(IMG, img), title, note, tag)

    d.line((90, 2610, 3750, 2610), fill=LINE, width=1)
    d.text((90, 2626), "补充参考（限制色 / 生活流）：挖掘者米娜 · Shovel Knight · Fields of Mistria · UFO 50",
           font=F(18), fill=MUTED)
    d.text((3750, 2626), "图片来源：Steam 官方商店截图  ·  仅作内部美术参考", font=F(18), fill=MUTED, anchor="ra")
    d.text((3750, 2662), "像素风格参考 / 2026.12", font=F(16), fill=(110, 117, 130), anchor="ra")

    out = os.path.join(ROOT, "style_board.jpg")
    base.convert("RGB").save(out, quality=93, subsampling=1)
    print(out)


if __name__ == "__main__":
    main()
