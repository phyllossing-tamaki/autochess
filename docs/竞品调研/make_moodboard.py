# -*- coding: utf-8 -*-
"""把已收集的竞品素材排成三张 moodboard：

1. moodboard_overview.jpg   总览（3840x2160）
2. moodboard_vertical.jpg   竖版素材带（2400x900）
3. moodboard_horizontal.jpg 横版分镜带（3200x980）
"""

from __future__ import annotations

import math
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.abspath(__file__))
IMG = os.path.join(ROOT, "images")
FRAMES = os.path.join(ROOT, "frames")

# ---------- 基础视觉 ----------
BG = (13, 15, 20)
PANEL = (22, 25, 32)
PANEL_2 = (28, 32, 40)
LINE = (42, 47, 58)
TEXT = (238, 240, 245)
MUTED = (148, 155, 168)
ACCENT = (122, 231, 196)
ACCENT_2 = (232, 92, 70)
GOLD = (232, 180, 92)


def _font_path(bold: bool) -> str:
    candidates = (
        [r"C:\Windows\Fonts\msyhbd.ttc", r"C:\Windows\Fonts\simhei.ttf"]
        if bold
        else [r"C:\Windows\Fonts\msyh.ttc", r"C:\Windows\Fonts\simhei.ttf"]
    )
    for p in candidates:
        if os.path.exists(p):
            return p
    raise FileNotFoundError("找不到中文字体（msyh.ttc / simhei.ttf）")


def F(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(_font_path(bold), size)


F_KICKER = F(24, True)
F_TITLE = F(104, True)
F_SUB = F(30)
F_SEC = F(58, True)
F_NUM = F(30, True)
F_BODY = F(26)
F_SMALL = F(22)
F_TINY = F(17)
F_QUOTE = F(40, True)
F_CAPTION = F(20)
F_CARD_TITLE = F(38, True)


# ---------- 绘制辅助 ----------
def cover(path: str, box: tuple[int, int, int, int], radius: int = 20) -> Image.Image:
    x, y, w, h = box
    im = Image.open(path).convert("RGB")
    scale = max(w / im.width, h / im.height)
    im = im.resize((math.ceil(im.width * scale), math.ceil(im.height * scale)), Image.LANCZOS)
    left = (im.width - w) // 2
    top = (im.height - h) // 2
    im = im.crop((left, top, left + w, top + h))
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius=radius, fill=255)
    im.putalpha(mask)
    base = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    base.paste(im, (0, 0), im)
    return base


def paste(base: Image.Image, path: str, box: tuple[int, int, int, int], radius: int = 20,
          border: bool = True) -> None:
    x, y, w, h = box
    base.alpha_composite(cover(path, box, radius), (x, y))
    if border:
        d = ImageDraw.Draw(base)
        d.rounded_rectangle((x, y, x + w - 1, y + h - 1), radius=radius, outline=LINE, width=2)


def pill(base: Image.Image, x: int, y: int, text: str, fnt: ImageFont.FreeTypeFont,
         fg=TEXT, bg=(10, 12, 16, 215), outline=None, padx: int = 16,
         pady: int = 9) -> tuple[int, int]:
    ov = Image.new("RGBA", base.size, (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    b = od.textbbox((0, 0), text, font=fnt)
    tw, th = b[2] - b[0], b[3] - b[1]
    w, h = tw + padx * 2, th + pady * 2
    od.rounded_rectangle((x, y, x + w, y + h), radius=h // 2, fill=bg, outline=outline, width=1)
    od.text((x + padx, y + pady - b[1]), text, font=fnt, fill=fg)
    base.alpha_composite(ov)
    return w, h


def badge(base: Image.Image, cx: int, cy: int, r: int = 26) -> None:
    ov = Image.new("RGBA", (r * 2, r * 2), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    od.ellipse((0, 0, r * 2 - 1, r * 2 - 1), fill=(10, 12, 16, 190), outline=(255, 255, 255, 120), width=2)
    od.polygon([(r * 0.78, r * 0.55), (r * 0.78, r * 1.45), (r * 1.45, r)], fill=(255, 255, 255, 235))
    base.alpha_composite(ov, (cx - r, cy - r))


def text(d: ImageDraw.ImageDraw, xy: tuple[int, int], s: str, fnt: ImageFont.FreeTypeFont,
         fill=TEXT) -> None:
    d.text(xy, s, font=fnt, fill=fill)


def wrap(d: ImageDraw.ImageDraw, s: str, fnt: ImageFont.FreeTypeFont, max_w: int) -> list[str]:
    lines: list[str] = []
    cur = ""
    for ch in s:
        if ch == "\n":
            lines.append(cur)
            cur = ""
            continue
        if d.textlength(cur + ch, font=fnt) <= max_w:
            cur += ch
        else:
            lines.append(cur)
            cur = ch
    if cur:
        lines.append(cur)
    return lines


def para(d: ImageDraw.ImageDraw, xy: tuple[int, int], s: str, fnt: ImageFont.FreeTypeFont,
         max_w: int, fill=TEXT, line_h: float = 1.48) -> int:
    x, y = xy
    lh = int(fnt.size * line_h)
    for line in wrap(d, s, fnt, max_w):
        d.text((x, y), line, font=fnt, fill=fill)
        y += lh
    return y


def panel(base: Image.Image, box: tuple[int, int, int, int], radius: int = 22,
          fill=PANEL, outline=LINE) -> None:
    d = ImageDraw.Draw(base)
    x, y, w, h = box
    d.rounded_rectangle((x, y, x + w, y + h), radius=radius, fill=fill, outline=outline, width=2)


def swatches(base: Image.Image, x: int, y: int, colors: list[str], label: str) -> None:
    d = ImageDraw.Draw(base)
    text(d, (x, y), label, F_TINY, MUTED)
    cx = x
    for c in colors:
        rgb = tuple(int(c[i:i + 2], 16) for i in (1, 3, 5))
        d.rounded_rectangle((cx, y + 30, cx + 52, y + 82), radius=10, fill=rgb, outline=LINE, width=1)
        text(d, (cx, y + 88), c.upper(), F(14), MUTED)
        cx += 64


def section_header(base: Image.Image, x: int, y: int, num: str, title: str,
                   tags: list[str]) -> None:
    d = ImageDraw.Draw(base)
    text(d, (x, y + 20), num, F_NUM, ACCENT)
    text(d, (x + 72, y), title, F_SEC, TEXT)
    tx = x + 72 + int(d.textlength(title, font=F_SEC)) + 26
    for t in tags:
        w, _ = pill(base, tx, y + 8, t, F_TINY, fg=(210, 216, 226), bg=(32, 37, 47), outline=LINE)
        tx += w + 10


def play_card(base: Image.Image, path: str, box: tuple[int, int, int, int],
              label: str, sub: str, radius: int = 18) -> None:
    x, y, w, h = box
    paste(base, path, box, radius)
    badge(base, x + w // 2, y + h // 2, 22)
    pill(base, x + 12, y + h - 52, label, F(16), fg=TEXT, bg=(10, 12, 16, 205), padx=12, pady=6)
    if sub:
        text(ImageDraw.Draw(base), (x, y + h + 8), sub, F(15), MUTED)


# ---------- 总览 ----------
def make_overview(out_path: str) -> None:
    W, H = 3840, 2160
    base = Image.new("RGBA", (W, H), BG + (255,))
    d = ImageDraw.Draw(base)

    # 背景细网格
    for gx in range(0, W, 96):
        d.line((gx, 0, gx, H), fill=(17, 20, 26), width=1)
    for gy in range(0, H, 96):
        d.line((0, gy, W, gy), fill=(17, 20, 26), width=1)

    # 顶部
    text(d, (90, 54), "COMPETITIVE MOODBOARD  /  2026.11.26", F_KICKER, ACCENT)
    text(d, (90, 96), "自走棋竞品宣传素材", F_TITLE, TEXT)
    text(d, (94, 232), "崩坏：因缘精灵   ·   妖妖棋   ·   风华决战      |      横版 PV / 竖版切片 / KV / KOL",
         F_SUB, MUTED)
    d.text((3750, 118), "4 款产品   17 条视频   19 张图", font=F(26), fill=MUTED, anchor="ra")
    d.line((90, 300, 3750, 300), fill=LINE, width=2)

    # ===== 01 崩坏：因缘精灵 =====
    x0 = 90
    section_header(base, x0, 336, "01", "崩坏：因缘精灵", ["米哈游", "2027 春公测", "三测 11.25"])

    paste(base, os.path.join(IMG, "hna_kv_official.jpg"), (x0, 440, 640, 1138), 24)
    kv_label = "竖版预约 KV · 1080×1920"
    kv_w = int(d.textlength(kv_label, font=F(18))) + 28
    pill(base, x0 + 640 - 16 - kv_w, 456, kv_label, F(18), padx=14, pady=7)

    rx = 780
    paste(base, os.path.join(IMG, "appstore_3.jpg"), (rx, 440, 1020, 471), 20)
    pill(base, rx + 14, 440 + 471 - 50, "横版商店卖点图 · 1286×578", F(18), padx=14, pady=7)

    play_card(base, os.path.join(IMG, "hna_pv_xingfu_cover.jpg"), (rx, 935, 495, 278), "幸福 PV", "")
    play_card(base, os.path.join(IMG, "hna_kol_zhuzhen_cover.jpg"), (rx + 525, 935, 495, 278), "KOL 逐帧解析", "")

    swatches(base, rx, 1238, ["#7FE3C4", "#6FC7F2", "#F7B7C8", "#F6E7C8", "#2B3A67"], "COLOR / 清透、夏日、轻奇幻")
    d.line((rx, 1355, rx + 1020, 1355), fill=LINE, width=1)
    d.rectangle((rx, 1378, rx + 6, 1500), fill=ACCENT)
    text(d, (rx + 22, 1372), "以邂逅，赴归途。", F_QUOTE, TEXT)
    text(d, (rx + 22, 1426), "编织因缘，锚定可能。", F_QUOTE, TEXT)
    text(d, (rx + 22, 1492), "世界那么大，和精灵一起逛   /   开战！来一场刺激的因缘对决", F_SMALL, MUTED)
    for i, t in enumerate(["横版 2560×1440", "竖版 1080×1920", "伪广告「位面信号」"]):
        pill(base, rx + 22 + i * 240, 1532, t, F(16), fg=ACCENT, bg=(24, 40, 36), outline=(46, 92, 78), padx=12, pady=6)

    # ===== 02 妖妖棋 =====
    x1 = 1880
    section_header(base, x1, 336, "02", "妖妖棋", ["网易", "未定档"])

    paste(base, os.path.join(IMG, "yyq_share.jpg"), (x1, 470, 980, 450), 20)
    pill(base, x1 + 14, 470 + 450 - 52, "横版 KV · 百鬼千妖 皆入棋局", F(18), padx=14, pady=7)

    paste(base, os.path.join(IMG, "yyq_video_poster.jpg"), (x1, 944, 980, 551), 20)
    badge(base, x1 + 490, 944 + 275, 24)
    pill(base, x1 + 14, 944 + 551 - 52, "官网背景视频 · 横版", F(18), padx=14, pady=7)

    swatches(base, x1, 1516, ["#171513", "#C8342B", "#E8B45C", "#2E6F6A", "#D9CFC0"], "COLOR / 墨、朱砂、金、青玉")
    d.line((x1, 1622, x1 + 980, 1622), fill=LINE, width=1)
    text(d, (x1, 1638), "百鬼千妖，皆入棋局", F(34, True), TEXT)
    text(d, (x1, 1682), "真正的“大战场”自走棋  /  来，下盘大棋", F_SMALL, MUTED)

    # ===== 03 风华决战 =====
    x2 = 2900
    section_header(base, x2, 336, "03", "风华决战", ["网易·阴阳师 IP", "保密测试"])

    paste(base, os.path.join(IMG, "fhjz_leak_01.png"), (x2, 470, 240, 254), 18)
    pill(base, x2 + 10, 470 + 254 - 44, "TestFlight 图标", F(15), padx=10, pady=5)

    paste(base, os.path.join(IMG, "fhjz_leak_05.png"), (x2 + 260, 470, 590, 332), 18)
    pill(base, x2 + 270, 470 + 332 - 44, "泄露实机帧", F(15), padx=10, pady=5)

    paste(base, os.path.join(IMG, "fhjz_leak_08.jpg"), (x2, 830, 850, 381), 18)
    pill(base, x2 + 14, 830 + 381 - 46, "泄露实机帧 · 进入游戏", F(15), padx=12, pady=5)

    panel(base, (x2, 1240, 850, 170), 18, fill=(30, 24, 26), outline=(78, 48, 48))
    d.rectangle((x2, 1240, x2 + 6, 1410), fill=ACCENT_2)
    text(d, (x2 + 24, 1256), "0 条官方宣传物料", F(30, True), (255, 168, 152))
    para(d, (x2 + 24, 1302), "B 站官方号 545 粉、0 作品；唯一官方视觉是 TestFlight 图标，其余均为保密测试泄露帧。", F(20), 790, MUTED)

    swatches(base, x2, 1432, ["#C9CBD3", "#8A1F2B", "#1B2340", "#E8D8C3", "#5C6B8A"], "COLOR / 银、绯、夜蓝")
    d.line((x2, 1540, x2 + 850, 1540), fill=LINE, width=1)
    text(d, (x2, 1556), "“经典羁绊，跨世重逢”", F(30, True), TEXT)
    text(d, (x2, 1600), "媒体口径；玩家侧高频负评是“大头娃娃”", F(19), MUTED)
    text(d, (x2, 1630), "→ Q 版不是问题，缺世界观解释才是", F(19), (255, 168, 152))

    # ===== 底部方法论 =====
    cards = [
        ("01", "竖版 20–30s", "单条只讲一个萌点：精灵日记、福利、抽卡结果。"),
        ("02", "横版 90s", "情绪故事 → 玩法露出 → 定档信息 → 品牌落版。"),
        ("03", "伪广告", "把买量拍成世界观内的 TVC：可乐、电影、时装。"),
        ("04", "口号公式", "以 X 赴 Y / 真正的“大”X / 3 个一样的直接变金色。"),
    ]
    cw, gap = 888, 24
    for i, (num, title, body) in enumerate(cards):
        cx = 90 + i * (cw + gap)
        panel(base, (cx, 1760, cw, 292), 22, fill=PANEL_2)
        text(d, (cx + 26, 1782), num, F(22, True), ACCENT)
        text(d, (cx + 26, 1816), title, F(34, True), TEXT)
        para(d, (cx + 26, 1872), body, F(21), cw - 52, MUTED)
        d.rectangle((cx + 26, 2018, cx + 106, 2022), fill=ACCENT)

    # 页脚
    d.line((90, 2092, 3750, 2092), fill=LINE, width=1)
    text(d, (90, 2108), "素材来源：官网 / App Store / Bilibili / TapTap / 17173   ·   仅作内部竞品参考，请勿二次投放",
         F_TINY, MUTED)
    d.text((3750, 2108), "01 / 03", font=F_TINY, fill=MUTED, anchor="ra")

    base.convert("RGB").save(out_path, quality=93, subsampling=1)
    print("saved", out_path)


# ---------- 竖版素材带 ----------
VERTICAL = [
    ("HNA_11s_teaser_vertical_2", "11s · 首曝", "HNA_11s_teaser"),
    ("HNA_breizai_24s_vertical_2", "24s · 布雷仔", "HNA_breizai"),
    ("HNA_jiaaoju_26s_vertical_2", "26s · 骄傲驹", "HNA_jiaaoju"),
    ("HNA_yanrendong_27s_vertical_2", "27s · 焰刃龙", "HNA_yanrendong"),
    ("HNA_qichacha_22s_vertical_1", "22s · 企茶茶", "HNA_qichacha"),
    ("HNA_xinyilong_49s_vertical_1", "49s · 心翼龙", "HNA_xinyilong"),
    ("HNA_meilili_40s_vertical_1", "40s · 莓狸狸", "HNA_meilili"),
]


def make_vertical(out_path: str) -> None:
    W, H = 2400, 920
    base = Image.new("RGBA", (W, H), BG + (255,))
    d = ImageDraw.Draw(base)
    text(d, (62, 46), "VERTICAL CUTS  /  1080×1920", F_KICKER, ACCENT)
    text(d, (62, 82), "竖版素材带：20–50 秒，一条只讲一个点", F(56, True), TEXT)
    text(d, (62, 166), "崩坏：因缘精灵「精灵日记」系列 · 官方竖版短片  ·  可直接作为信息流/短视频参考", F(24), MUTED)

    cw, gap, ch = 308, 20, 547
    x = 62
    for name, label, _ in VERTICAL:
        path = os.path.join(FRAMES, name + ".jpg")
        if not os.path.exists(path):
            continue
        paste(base, path, (x, 230, cw, ch), 18)
        d.text((x, 790), label, font=F_CAPTION, fill=TEXT)
        x += cw + gap

    d.line((62, 852, 2338, 852), fill=LINE, width=1)
    text(d, (62, 866), "共同结构：0–3s 萌点特写 → 3–15s 一个动作/反差 → 15–25s 结果反馈 → 落版", F_TINY, MUTED)
    d.text((2338, 866), "02 / 03", font=F_TINY, fill=MUTED, anchor="ra")

    base.convert("RGB").save(out_path, quality=93, subsampling=1)
    print("saved", out_path)


# ---------- 横版分镜带 ----------
HORIZONTAL = [
    ("HNA_jieyuan_PV_horizontal_1", "结缘 PV · 0:25", ),
    ("HNA_jieyuan_PV_horizontal_2", "结缘 PV · 1:15", ),
    ("HNA_xingfu_PV_horizontal_1", "幸福 PV · 0:20", ),
    ("HNA_xingfu_PV_horizontal_2", "幸福 PV · 1:02", ),
    ("HNA_baimei_ad_horizontal_1", "白梅伪广告 · 0:10", ),
    ("HNA_baimei_ad_horizontal_2", "白梅伪广告 · 0:26", ),
    ("HNA_yaoqianshu_ad_horizontal_1", "摇钱树伪广告 · 0:09", ),
    ("HNA_yaoqianshu_ad_horizontal_2", "摇钱树伪广告 · 0:24", ),
    ("YYQ_dingdang_horizontal_1", "妖妖棋定档 · 0:15", ),
    ("YYQ_dingdang_horizontal_2", "妖妖棋定档 · 0:42", ),
    ("YYQ_kaice_horizontal_1", "妖妖棋开测 · 0:20", ),
    ("YYQ_kaice_horizontal_2", "妖妖棋开测 · 0:58", ),
]


def make_horizontal(out_path: str) -> None:
    W, H = 3200, 980
    base = Image.new("RGBA", (W, H), BG + (255,))
    d = ImageDraw.Draw(base)
    text(d, (110, 46), "HORIZONTAL CUTS  /  16:9", F_KICKER, ACCENT)
    text(d, (110, 82), "横版分镜带：情绪 → 玩法 → 定档", F(56, True), TEXT)
    text(d, (110, 166), "上排：崩坏因缘精灵 PV / 伪广告     下排：伪广告 / 妖妖棋定档与开测", F(24), MUTED)

    fw, fh, gap = 480, 270, 20
    for i, (name, label) in enumerate(HORIZONTAL):
        path = os.path.join(FRAMES, name + ".jpg")
        if not os.path.exists(path):
            continue
        row, col = divmod(i, 6)
        x = 110 + col * (fw + gap)
        y = 230 + row * 330
        paste(base, path, (x, y, fw, fh), 14)
        d.text((x, y + fh + 8), label, font=F(16), fill=MUTED)

    d.line((110, 882, 3090, 882), fill=LINE, width=1)
    text(d, (110, 896), "可复用：前 3 秒给情绪钩子 / 中段只露 1 个核心玩法 / 结尾 3 秒定档或预约", F_TINY, MUTED)
    d.text((3090, 896), "03 / 03", font=F_TINY, fill=MUTED, anchor="ra")

    base.convert("RGB").save(out_path, quality=93, subsampling=1)
    print("saved", out_path)


if __name__ == "__main__":
    make_overview(os.path.join(ROOT, "moodboard_overview.jpg"))
    if os.path.isdir(FRAMES) and any(f.endswith(".jpg") for f in os.listdir(FRAMES)):
        make_vertical(os.path.join(ROOT, "moodboard_vertical.jpg"))
        make_horizontal(os.path.join(ROOT, "moodboard_horizontal.jpg"))
    else:
        print("frames 目录为空，跳过竖版/横版分镜带")
