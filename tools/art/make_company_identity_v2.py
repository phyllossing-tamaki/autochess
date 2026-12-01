# -*- coding: utf-8 -*-
"""公司识别 v2：迷宫探索有限公司（直白戏谑版）。

输出：
  docs/art/company_identity_v2.png   1920x1080：公章 + 字标 + 双面海报 + 6 个应用
  docs/art/company_fade_v2.png       1920x660 ：公司痕迹随层深递减

设定：地城是西幻原生、神秘未知；公司垄断的是「出入口」。
语气：表面服务冒险者，实际垄断牟利——用公章、告示、门票、细则表达。
"""

from __future__ import annotations

import math
import os
import random

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ART = os.path.join(ROOT, "docs", "art")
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
    "red": (168, 50, 42),
    "red_l": (198, 74, 62),
    "gold": (232, 180, 92),
    "wood": (138, 90, 53),
    "wood_d": (104, 66, 40),
    "parch": (214, 199, 168),
    "parch_d": (188, 170, 134),
    "stone": (74, 84, 104),
    "iron": (96, 104, 120),
}

NAME = "迷宫探索有限公司"
NAME_EN = "MAZE EXPLORATION CO., LTD."


def F(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    p = r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc"
    return ImageFont.truetype(p, size)


def txt(d, xy, s, size=18, color=None, bold=False, anchor=None):
    d.text(xy, s, font=F(size, bold), fill=color or C["text"], anchor=anchor)


def rect(d, box, fill=None, outline=None, width=1):
    d.rectangle(box, fill=fill, outline=outline, width=width)


def star(d, cx, cy, r, fill, points=5):
    pts = []
    for i in range(points * 2):
        ang = -math.pi / 2 + i * math.pi / points
        rr = r if i % 2 == 0 else r * 0.42
        pts.append((cx + rr * math.cos(ang), cy + rr * math.sin(ang)))
    d.polygon(pts, fill=fill)


def arc_text(base: Image.Image, text: str, cx: int, cy: int, r: int,
             start: float, end: float, size: int, fill) -> None:
    n = len(text)
    for i, ch in enumerate(text):
        t = i / (n - 1) if n > 1 else 0.5
        ang = start + (end - start) * t
        tmp = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
        td = ImageDraw.Draw(tmp)
        td.text((24, 24), ch, font=F(size, True), fill=fill, anchor="mm")
        tmp = tmp.rotate(ang - 90, resample=Image.BICUBIC, expand=False)
        x = cx + r * math.cos(math.radians(ang)) - 24
        y = cy - r * math.sin(math.radians(ang)) - 24
        base.alpha_composite(tmp, (int(x), int(y)))


def make_seal(size: int = 256, ink=None) -> Image.Image:
    """圆形公章：外环 + 弧形公司名 + 五角星 + 编号。"""
    ink = ink or (*C["red"], 255)
    s = size
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    k = s / 256.0
    d.ellipse((6 * k, 6 * k, s - 6 * k, s - 6 * k), outline=ink, width=max(3, int(6 * k)))
    d.ellipse((18 * k, 18 * k, s - 18 * k, s - 18 * k), outline=ink, width=max(1, int(2 * k)))
    star(d, s / 2, s * 0.54, 30 * k, ink)
    arc_text(img, NAME, int(s / 2), int(s / 2), int(92 * k), 158, 22, max(10, int(30 * k)), ink)
    txt(d, (s / 2, s * 0.82), "第 07 号", max(8, int(14 * k)), ink, True, anchor="mm")
    txt(d, (s / 2, s * 0.90), "No.07", max(7, int(10 * k)), ink, False, anchor="mm")
    # 印泥质感：随机掉墨
    px = img.load()
    rnd = random.Random(7)
    for y in range(s):
        for x in range(s):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if rnd.random() < 0.10:
                px[x, y] = (r, g, b, 0)
            else:
                px[x, y] = (r, g, b, min(255, int(a * (0.75 + rnd.random() * 0.25))))
    return img


def draw_crate(d, x, y, w, h, seal_img=None, strap=True):
    rect(d, (x, y, x + w, y + h), fill=C["wood"], outline=C["wood_d"], width=2)
    for i in range(1, 4):
        d.line((x, y + i * h // 4, x + w, y + i * h // 4), fill=C["wood_d"])
    d.line((x + 6, y + 6, x + w - 6, y + h - 6), fill=C["wood_d"], width=2)
    if strap:
        # 封条纸
        rect(d, (x + w // 2 - 14, y + 6, x + w // 2 + 14, y + h - 6), fill=(206, 196, 172), outline=(150, 138, 112))
        if seal_img is not None:
            st = seal_img.resize((44, 44), Image.NEAREST)
            # 先画在 crate 上（需 RGBA 合成，交给调用方）——这里返回位置
            return (x + w // 2 - 22, y + h // 2 - 22)
    return None


def draw_plate(d, x, y, w, h, l1, l2):
    rect(d, (x, y, x + w, y + h), fill=C["brass"], outline=C["brass_d"], width=2)
    rect(d, (x + 5, y + 5, x + w - 5, y + h - 5), outline=C["brass_d"])
    for cx, cy in ((x + 11, y + 11), (x + w - 11, y + 11), (x + 11, y + h - 11), (x + w - 11, y + h - 11)):
        d.ellipse((cx - 3, cy - 3, cx + 3, cy + 3), fill=C["brass_d"])
    txt(d, (x + w // 2, y + h * 0.34), l1, max(11, int(h * 0.24)), (42, 30, 16), True, anchor="mm")
    txt(d, (x + w // 2, y + h * 0.70), l2, max(9, int(h * 0.15)), (74, 54, 30), anchor="mm")


def draw_ticket(d, x, y, w, h, seal_img):
    rect(d, (x, y, x + w, y + h), fill=C["parch"], outline=(120, 104, 76), width=2)
    # 打孔撕线
    d.line((x + int(w * 0.68), y + 8, x + int(w * 0.68), y + h - 8), fill=(150, 136, 108))
    for yy in range(y + 14, y + h - 10, 12):
        d.point((x + int(w * 0.68), yy), fill=(120, 104, 76))
    txt(d, (x + 18, y + 14), "入 场 券", 18, (52, 40, 24), True)
    txt(d, (x + 18, y + 42), "浅层 03 号入口", 12, (70, 56, 36))
    txt(d, (x + 18, y + 62), "单次 12 金币", 13, (52, 40, 24), True)
    txt(d, (x + 18, y + 82), "月票 30 金币", 11, (70, 56, 36))
    txt(d, (x + 18, y + 102), "死亡不退", 10, (120, 52, 44), True)
    st = seal_img.resize((56, 56), Image.NEAREST)
    return st, (x + int(w * 0.68) + 6, y + h - 64)


def draw_notice(d, x, y, w, h, seal_img):
    # 木牌
    rect(d, (x, y, x + w, y + h), fill=C["wood"], outline=C["wood_d"], width=3)
    for i in range(1, 3):
        d.line((x + 4, y + i * h // 3, x + w - 4, y + i * h // 3), fill=C["wood_d"])
    rect(d, (x + 10, y + 10, x + w - 10, y + h - 10), fill=C["parch"], outline=(150, 136, 108))
    txt(d, (x + w // 2, y + 24), "公 告", 15, (52, 40, 24), True, anchor="mm")
    lines = ["本层由本公司承包", "入内请购票·违者驱逐", "收益分成 70%", "事故概不负责"]
    for i, s in enumerate(lines):
        txt(d, (x + 20, y + 42 + i * 18), s, 10, (70, 56, 36))
    return seal_img.resize((40, 40), Image.NEAREST), (x + w - 52, y + h - 52)


def gate_image(w=380, h=240) -> Image.Image:
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    pad = int(w * 0.05)
    d.rectangle((pad, int(h * 0.20), w - pad, h), outline=C["stone"], width=max(6, w // 40))
    d.rectangle((pad, int(h * 0.20), w - pad, int(h * 0.30)), fill=(44, 52, 68))
    ix0, ix1 = pad + w // 18, w - pad - w // 18
    for i in range(6):
        bx = ix0 + (ix1 - ix0) * i / 5
        d.line((bx, int(h * 0.28), bx, h - h // 30), fill=C["iron"], width=max(4, w // 70))
    d.line((ix0, int(h * 0.55), ix1, int(h * 0.55)), fill=C["iron"], width=max(4, w // 70))
    d.rectangle((pad + 6, 4, w - pad - 6, int(h * 0.20)), fill=C["brass"], outline=C["brass_d"])
    d.text((w // 2, int(h * 0.12)), "迷宫探索有限公司 · 03 入口",
           font=F(max(10, int(h * 0.062)), True), fill=(42, 30, 16), anchor="mm")
    return im


def draw_banner(d, x, y, w, h, seal_img):
    rect(d, (x, y, x + w, y + h), fill=(*C["green"], 255), outline=C["brass_d"], width=2)
    d.line((x + 8, y + 8, x + w - 8, y + 8), fill=C["brass"])
    txt(d, (x + w // 2, y + 26), "迷宫探索", 13, C["parch"], True, anchor="mm")
    for i in range(0, w, 8):
        d.polygon([(x + i, y + h), (x + i + 4, y + h - 8), (x + i + 8, y + h)], fill=C["brass_d"])
    return seal_img.resize((48, 48), Image.NEAREST), (x + w // 2 - 24, y + 46)


def poster_face(d, x, y, w, h):
    rect(d, (x, y, x + w, y + h), fill=C["parch"], outline=(150, 136, 108), width=2)
    rect(d, (x + 2, y + 2, x + w - 2, y + 54), fill=C["green"])
    txt(d, (x + w // 2, y + 26), "为冒险者服务", 20, C["parch"], True, anchor="mm")
    # 头盔图标
    d.arc((x + w // 2 - 26, y + 74, x + w // 2 + 26, y + 126), 180, 360, fill=C["brass"], width=5)
    d.rectangle((x + w // 2 - 26, y + 100, x + w // 2 + 26, y + 112), fill=C["brass"])
    d.rectangle((x + w // 2 - 8, y + 112, x + w // 2 + 8, y + 132), fill=C["brass_d"])
    for i, s in enumerate(("免费导览", "装备租赁", "安全保障")):
        txt(d, (x + w // 2, y + 158 + i * 24), s, 13, (60, 48, 30), anchor="mm")
    txt(d, (x + w // 2, y + h - 58), "欢 迎 光 临", 22, C["green"], True, anchor="mm")
    txt(d, (x + w // 2, y + h - 28), NAME, 11, (90, 74, 50), anchor="mm")


def poster_back(d, x, y, w, h):
    rect(d, (x, y, x + w, y + h), fill=C["parch"], outline=(150, 136, 108), width=2)
    rect(d, (x + 2, y + 2, x + w - 2, y + 40), fill=C["red"])
    txt(d, (x + w // 2, y + 21), "入 内 须 知", 17, (240, 232, 214), True, anchor="mm")
    lines = [
        "一、本公司拥有本层独占勘探权。",
        "二、探索所得，七成归本公司。",
        "三、装备由本公司统一租赁。",
        "四、意外伤亡，本公司概不负责。",
        "五、未经许可的探索视为侵权。",
        "六、本须知解释权归本公司所有。",
    ]
    yy = y + 54
    for s in lines:
        txt(d, (x + 10, yy), s, 10, (58, 46, 30))
        yy += 22
    txt(d, (x + 10, y + h - 34), NAME, 10, (90, 74, 50))
    return Image.new("RGBA", (1, 1))


# ---------------------------------------------------------------- 主图
def company_identity():
    W, H = 1920, 1080
    img = Image.new("RGBA", (W, H), (*C["bg"], 255))
    d = ImageDraw.Draw(img)

    txt(d, (40, 30), "公司识别 v2 · 迷宫探索有限公司", 34, C["text"], True)
    txt(d, (40, 78), "表面：为冒险者服务。实际：垄断出入口，抽成七成。语气越客气，条款越狠。",
        19, C["muted"])

    seal = make_seal(256)

    # ① 公章
    rect(d, (40, 128, 560, 508), fill=C["panel"], outline=C["line2"])
    img.alpha_composite(seal, (72, 154))
    for i, s in enumerate((64, 32, 16)):
        img.alpha_composite(seal.resize((s, s), Image.NEAREST), (372 + i * 0, 176 + i * 84))
        txt(d, (372 + s + 8, 176 + i * 84 + s // 2 - 8), f"{s}px", 13, C["muted"])
    txt(d, (72, 420), "公章（唯一官方印）", 20, C["gold"], True)
    txt(d, (72, 452), "只盖在：文件 / 封条 / 铜牌 / 门票。", 14, C["muted"])
    txt(d, (72, 474), "16px 仍能读出「红圆 + 星」= 官方。", 14, C["muted"])

    # ② 字标 + 双面海报
    rect(d, (580, 128, 1240, 508), fill=C["panel"], outline=C["line2"])
    txt(d, (600, 140), "字标 / 双面海报", 20, C["gold"], True)
    txt(d, (600, 170), NAME, 22, C["parch"], True)
    txt(d, (600, 200), NAME_EN, 11, C["muted"])
    poster_face(d, 600, 224, 300, 260)
    poster_back(d, 920, 224, 300, 260)
    st = seal.resize((72, 72), Image.NEAREST)
    img.alpha_composite(st, (1140, 400))
    txt(d, (600, 490), "正面：服务话术        背面：细则（盖公章）", 13, C["muted"])

    # ③ 配色 / 规则
    rect(d, (1260, 128, 1880, 508), fill=C["panel"], outline=C["line2"])
    txt(d, (1280, 140), "识别色 / 规则", 20, C["gold"], True)
    chips = [("公司绿（制服/布幡）", C["green"]), ("黄铜（牌匾/机关）", C["brass"]),
             ("印泥红（公章/文件）", C["red"]), ("纸/羊皮（告示）", C["parch"])]
    for i, (n, col) in enumerate(chips):
        x = 1280 + (i % 2) * 300
        yy = 172 + (i // 2) * 74
        rect(d, (x, yy, x + 44, yy + 44), fill=col, outline=C["line2"])
        txt(d, (x + 54, yy + 4), n, 13, C["text"])
        txt(d, (x + 54, yy + 24), "#%02X%02X%02X" % col[:3], 12, C["muted"])
    rules = [
        "· 公章只出现在「人、货、门」相关物上。",
        "· 文字一律用公章红或墨色，不用花体。",
        "· 服务话术用词客气，细则用词冷硬。",
        "· 深层不出示任何公司标识（见下图）。",
    ]
    for i, s in enumerate(rules):
        txt(d, (1280, 336 + i * 26), s, 14, C["muted"])

    # ④ 六个应用
    txt(d, (40, 536), "应用：只出现在公司能触及的地方", 22, C["gold"], True)
    y0, ph = 568, 236
    panels = [(40, "① 补给木箱封条"), (340, "② 门框铜牌"),
              (640, "③ 入场券"), (940, "④ 告示牌"),
              (1240, "⑤ 出入口关卡"), (1540, "⑥ 营地布幡")]
    for x, _ in panels:
        rect(d, (x, y0, x + 280, y0 + ph), fill=C["panel2"], outline=C["line2"])

    # 1 crate
    pos = draw_crate(d, 70, y0 + 46, 220, 140, seal)
    if pos:
        img.alpha_composite(seal.resize((44, 44), Image.NEAREST), pos)
    # 2 plate
    draw_plate(d, 360, y0 + 78, 240, 76, "浅层 03 号入口", "迷宫探索有限公司 · 凭票入内")
    # 3 ticket
    st, pos = draw_ticket(d, 660, y0 + 50, 240, 130, seal)
    img.alpha_composite(st, pos)
    # 4 notice
    st, pos = draw_notice(d, 960, y0 + 26, 240, 176, seal)
    img.alpha_composite(st, pos)
    # 5 gate
    g = gate_image(380, 240).resize((250, 158), Image.NEAREST)
    img.alpha_composite(g, (1256, y0 + 20))
    # 售票亭
    rect(d, (1276, y0 + 168, 1346, y0 + 226), fill=C["green"], outline=C["brass_d"], width=2)
    rect(d, (1282, y0 + 174, 1340, y0 + 196), fill=(18, 22, 30), outline=C["brass_d"])
    txt(d, (1311, y0 + 210), "售票", 12, C["text"], True, anchor="mm")
    # 6 banner
    st, pos = draw_banner(d, 1730, y0 + 18, 76, 196, seal)
    img.alpha_composite(st, pos)

    for x, cap in panels:
        txt(d, (x, y0 + ph + 10), cap, 15, C["muted"])

    # 页脚
    txt(d, (40, 858), "文案示例（越客气越好笑）：", 18, C["gold"], True)
    samples = [
        "「为了冒险者的安全，请先购买本次探索险。」",
        "「本层已被承包，您的勇气值得被合理收费。」",
        "「收益七成归公司，剩下三成是您的冒险回报。」",
        "「如遇不测，本公司深表遗憾，但不承担责任。」",
    ]
    for i, s in enumerate(samples):
        txt(d, (40, 890 + i * 28), s, 16, C["text"])

    txt(d, (40, 1024), "规则：浅层（1–3）标识密集；中层（4–6）只剩锈牌与废弃营地；深层（7+）无公司痕迹，只有地城本身与前人遗物。",
        15, C["muted"])
    txt(d, (1500, 1024), "示意稿 · 非终稿", 14, C["muted"])
    img.convert("RGB").save(os.path.join(ART, "company_identity_v2.png"))
    return seal


# ---------------------------------------------------------------- 分层递减
def company_fade(seal):
    W, H = 1920, 660
    img = Image.new("RGBA", (W, H), (*C["bg"], 255))
    d = ImageDraw.Draw(img)
    txt(d, (40, 26), "公司痕迹随层深递减（示意 · 非终稿）", 28, C["text"], True)
    txt(d, (40, 66), "浅层 = 关卡/票价/告示/编号；中层 = 锈牌/废弃营地；深层 = 无，只有地城本身与前人遗物",
        17, C["muted"])

    panels = [
        ("浅层 1–3  ·  公司痕迹：强", (34, 44, 60), C["gold"], 0),
        ("中层 4–6  ·  公司痕迹：弱", (26, 32, 45), C["muted"], 1),
        ("深层 7+  ·  公司痕迹：无", (17, 20, 28), C["cyan"], 2),
    ]
    for name, ground, col, idx in panels:
        x = 40 + idx * 620
        y = 110
        w, h = 580, 520
        rect(d, (x, y, x + w, y + h), fill=(*ground, 255), outline=C["line2"])
        gy = y + 350
        for gx in range(1, 6):
            d.line((x + gx * 96, y + 52, x + gx * 96, y + h - 1), fill=(84, 166, 195, 30))
        for gyy in range(1, 4):
            d.line((x + 1, y + 52 + gyy * 100, x + w - 1, y + 52 + gyy * 100), fill=(84, 166, 195, 30))
        txt(d, (x + 18, y + 16), name, 19, col, True)

        if idx == 0:
            g = gate_image(380, 240).resize((220, 140), Image.NEAREST)
            img.alpha_composite(g, (x + 20, gy - 140))
            rect(d, (x + 182, gy - 58, x + 244, gy), fill=C["green"], outline=C["brass_d"], width=2)
            txt(d, (x + 213, gy - 30), "售票", 11, C["text"], True, anchor="mm")
            pos = draw_crate(d, x + 300, gy - 78, 96, 78, seal)
            if pos:
                img.alpha_composite(seal.resize((30, 30), Image.NEAREST), pos)
            rect(d, (x + 440, gy - 128, x + 492, gy), fill=C["green"], outline=C["brass_d"], width=2)
            txt(d, (x + 466, gy - 112), "迷宫探索", 10, C["parch"], True, anchor="mm")
            for i in range(0, 52, 8):
                d.polygon([(x + 440 + i, gy), (x + 444 + i, gy - 8), (x + 448 + i, gy)], fill=C["brass_d"])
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
            d.line((x + 336, gy, x + 336, gy - 36), fill=(64, 56, 44), width=3)
            d.ellipse((x + 323, gy - 56, x + 349, gy - 32), outline=(78, 66, 50), width=2)
            d.polygon([(x + 176, gy), (x + 220, gy - 10), (x + 214, gy)], fill=(38, 52, 44))
            for i in range(12):
                d.ellipse((x + 90 + i * 34, gy + 30 + (i % 4) * 26, x + 97 + i * 34, gy + 34 + (i % 4) * 26),
                          fill=(*C["cyan"], 90))
        txt(d, (x + 18, y + h - 32), ["公司把人、货、门都标上号。", "只剩旧编号与废弃营地。", "公司到不了这里；只剩前人遗物。"][idx],
            15, col)

    img.convert("RGB").save(os.path.join(ART, "company_fade_v2.png"))


if __name__ == "__main__":
    seal = company_identity()
    company_fade(seal)
    print("done")
