# -*- coding: utf-8 -*-
"""像素自走棋 / 像素美术参考板（3840x2160）。"""

from __future__ import annotations

import math
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.abspath(__file__))
IMG = os.path.join(ROOT, "images")

BG = (13, 15, 20)
PANEL = (22, 25, 32)
LINE = (42, 47, 58)
TEXT = (238, 240, 245)
MUTED = (150, 157, 170)
MINT = (122, 231, 196)
GOLD = (232, 180, 92)
RED = (232, 92, 70)

TAG_COLORS = {
    "美术标杆": MINT,
    "像素自走棋": GOLD,
    "战斗反馈": RED,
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
    return w, h


def card(base, x, y, w, h, img, title, note, tag):
    base.alpha_composite(cover(img, (x, y, w, h), 18), (x, y))
    d = ImageDraw.Draw(base)
    d.rounded_rectangle((x, y, x + w - 1, y + h - 1), radius=18, outline=LINE, width=2)

    # 底部渐变
    ov = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    gh = 170
    for i in range(gh):
        a = int(245 * (i / gh) ** 1.35)
        od.line((0, h - gh + i, w, h - gh + i), fill=(8, 10, 14, a))
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius=18, fill=255)
    ov.putalpha(Image.composite(ov.getchannel("A"), Image.new("L", (w, h), 0), mask))
    base.alpha_composite(ov, (x, y))

    color = TAG_COLORS.get(tag, MINT)
    pill(base, x + 14, y + 14, tag, F(17), (12, 14, 18), color + (235,), 12, 5)
    d.text((x + 20, y + h - 82), title, font=F(30, True), fill=TEXT)
    d.text((x + 20, y + h - 42), note, font=F(19), fill=(210, 216, 226))


def note_card(base, x, y, w, h, kicker, title, lines):
    d = ImageDraw.Draw(base)
    d.rounded_rectangle((x, y, x + w - 1, y + h - 1), radius=18, fill=PANEL, outline=LINE, width=2)
    d.text((x + 26, y + 24), kicker, font=F(16, True), fill=MINT)
    d.text((x + 26, y + 54), title, font=F(32, True), fill=TEXT)
    yy = y + 112
    for line in lines:
        d.text((x + 26, yy), line, font=F(19), fill=MUTED)
        yy += 34


def main():
    W, H = 3840, 2160
    base = Image.new("RGBA", (W, H), BG + (255,))
    d = ImageDraw.Draw(base)
    for gx in range(0, W, 96):
        d.line((gx, 0, gx, H), fill=(17, 20, 26), width=1)
    for gy in range(0, H, 96):
        d.line((0, gy, W, gy), fill=(17, 20, 26), width=1)

    d.text((90, 54), "PIXEL ART REFERENCES  /  AUTO-BATTLER", font=F(24, True), fill=MINT)
    d.text((90, 94), "像素自走棋美术参考板", font=F(96, True), fill=TEXT)
    d.text((94, 228), "美术标杆  ·  像素自走棋  ·  战斗可读性      |      不是“画得细”，是“0.5 秒看懂发生了什么”",
           font=F(28), fill=MUTED)
    d.text((3750, 112), "14 款参考   4 类问题", font=F(24), fill=MUTED, anchor="ra")
    d.line((90, 292, 3750, 292), fill=LINE, width=2)

    cw, ch, gx, gy = 860, 420, 24, 18
    x0, y0 = 90, 310

    items = [
        ("sea_of_stars.jpg", "Sea of Stars 星之海", "动态光 + 影子，让 2D 像素有体积", "美术标杆"),
        ("eastward_2.jpg", "风来之国 Eastward", "小人也能演情绪：idle 与表情", "美术标杆"),
        ("mina.jpg", "挖掘者米娜 Mina", "低色数剪影 + Boss 前摇", "美术标杆"),
        ("wargroove2.jpg", "战律 2 Wargroove", "阵营色只做点缀，不整体换色", "美术标杆"),

        ("octopath2_3.jpg", "歧路旅人 II", "前景 / 中景 / 背景三层景深", "美术标杆"),
        ("owlboy.jpg", "猫头鹰男孩 Owlboy", "细节密度：脸、手、武器", "美术标杆"),
        ("legionbound.jpg", "团本自走棋 Legionbound", "50v50：大规模单位的分层与轮廓", "像素自走棋"),
        ("dwarves_2.jpg", "矮人军团自走棋", "快节奏 + 伤害数字 + 掉落反馈", "像素自走棋"),

        ("backpack_battles.jpg", "背包乱斗 Backpack Battles", "物品协同的连线与触发高亮", "像素自走棋"),
        ("heros_hour_3.jpg", "英雄之时 Hero's Hour", "数量感：兵种色块与 initiative", "像素自走棋"),
        ("teamfight_manager2.jpg", "Teamfight Manager 2", "观战 UI：镜头、面板、解说", "像素自走棋"),
        ("loop_hero.jpg", "循环勇士 Loop Hero", "低操作下的节奏与氛围", "像素自走棋"),

        ("into_the_breach.jpg", "Into the Breach", "攻击预告：会打谁、打多少", "战斗反馈"),
        ("shogun_showdown.jpg", "将军 对决 Shogun Showdown", "前摇 + 命中冻结的“重量”", "战斗反馈"),
    ]

    for i, (img, title, note, tag) in enumerate(items):
        col, row = i % 4, i // 4
        x = x0 + col * (cw + gx)
        y = y0 + row * (ch + gy)
        card(base, x, y, cw, ch, os.path.join(IMG, img), title, note, tag)

    # 最后两个格子放方法论
    x = x0 + 2 * (cw + gx)
    y = y0 + 3 * (ch + gy)
    note_card(base, x, y, cw, ch, "READABILITY / 01", "可读性三原则", [
        "1. 先看剪影，再看颜色，最后看细节",
        "2. 地形压暗，单位提亮，特效只亮 0.2s",
        "3. 所有伤害都要有：来源 → 路径 → 结果",
        "4. 一屏只允许一个“大招级”特效",
    ])
    x = x0 + 3 * (cw + gx)
    note_card(base, x, y, cw, ch, "STACK / 02", "推荐组合", [
        "光影：星之海 + 歧路旅人 II",
        "单位：战律 2 + 团本自走棋",
        "反馈：将军 对决 + 矮人军团",
        "UI：背包乱斗 + Teamfight Manager 2",
    ])

    d.line((90, 2088, 3750, 2088), fill=LINE, width=1)
    d.text((90, 2104), "图片来源：Steam 官方商店截图  ·  仅作内部美术参考，请勿商用", font=F(16), fill=MUTED)
    d.text((3750, 2104), "像素自走棋 / 2026.12", font=F(16), fill=MUTED, anchor="ra")

    out = os.path.join(ROOT, "reference_board.jpg")
    base.convert("RGB").save(out, quality=93, subsampling=1)
    print(out)


if __name__ == "__main__":
    main()
