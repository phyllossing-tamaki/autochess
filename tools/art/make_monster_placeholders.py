# -*- coding: utf-8 -*-
"""怪物占位图：用现有小图换色、缩放，生成 units64/mon_XXX.png（不调任何付费接口）。
用法：python tools/art/make_monster_placeholders.py [预览图路径]
正式图出来以后，同名替换文件即可。"""
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "sprites", "units")
OUT = os.path.join(ROOT, "units64")

# id: (底图, 染色, 染色比例, 明暗, 内容高, 宽度比例, 附加)
SPECS = {
    "mon_004": ("units64/skeleton", None, 0, 1.0, 52, 1.0, None),
    "mon_005": ("units64/skeleton", (150, 168, 128), 0.55, 0.92, 48, 1.0, "bow"),
    "mon_006": ("units64/warlock", (120, 190, 150), 0.65, 1.0, 52, 1.0, None),
    "mon_007": ("units64/wolf", None, 0, 1.0, 40, 1.0, None),
    "mon_008": ("units64/wolf", (190, 104, 70), 0.75, 0.95, 52, 1.0, None),
    "mon_009": ("monster_golem", (150, 138, 116), 0.75, 1.15, 50, 1.15, None),
    "mon_010": ("units64/slime", (150, 205, 60), 0.6, 1.05, 40, 1.0, None),
    "mon_011": ("units64/slime", (214, 190, 160), 0.8, 1.05, 30, 0.8, "cap"),
    "mon_012": ("monster_golem", (128, 134, 150), 0.9, 1.1, 46, 0.9, None),
    "mon_013": ("monster_golem", (92, 140, 190), 0.8, 1.2, 56, 0.6, None),
    "mon_014": ("units64/priest", (104, 74, 140), 0.75, 0.85, 52, 1.0, None),
    "mon_015": ("units64/goblin", (225, 92, 40), 0.75, 1.1, 46, 1.0, None),
    "mon_016": ("units64/knight", (84, 120, 108), 0.75, 0.8, 68, 1.0, None),
    "mon_017": ("units64/wolf", (150, 44, 48), 0.6, 0.8, 62, 1.0, None),
    "mon_018": ("units64/slime", (92, 116, 56), 0.8, 0.8, 62, 1.1, "caps"),
    "mon_019": ("monster_golem", (92, 96, 108), 0.9, 0.85, 72, 1.0, None),
    "mon_020": ("units64/warlock", (230, 96, 40), 0.75, 1.1, 66, 1.0, None),
    "mon_023": ("units64/wolf", (128, 108, 100), 0.85, 0.85, 34, 1.0, "tail"),
    # monster_ 开头的是 Boss：放在 units/ 下，128 画布、内容高 88。
    "monster_moss_colossus": ("monster_golem", (104, 150, 78), 0.7, 1.0, 88, 1.15, "moss"),
    "monster_rat_matron": ("units64/wolf", (122, 98, 96), 0.85, 0.8, 88, 1.0, "tail"),
}
LINE = (38, 27, 36, 255)


def tint(img, color, amount, value):
    out = img.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            lum = (r * 0.3 + g * 0.59 + b * 0.11) / 150.0
            rgb = [r, g, b]
            for i in range(3):
                target = (color[i] if color else rgb[i]) * (lum if color else 1.0)
                rgb[i] = max(0, min(255, int((rgb[i] * (1 - amount) + target * amount) * value)))
            px[x, y] = (rgb[0], rgb[1], rgb[2], a)
    return out


def cap(draw, cx, top, w, h):
    draw.pieslice((cx - w // 2, top, cx + w // 2, top + h * 2), 180, 360, fill=(176, 72, 58, 255), outline=LINE)
    for dx, dy, r in ((-w // 4, h // 2, 2), (w // 8, h // 4, 2), (w // 3, h * 2 // 3, 1)):
        draw.ellipse((cx + dx - r, top + dy - r, cx + dx + r, top + dy + r), fill=(238, 220, 190, 255))


def build(name):
    base, color, amount, value, height, ratio, extra = SPECS[name]
    img = Image.open(os.path.join(ROOT, base + ".png")).convert("RGBA")
    img = img.crop(img.getbbox())
    width = round(img.width * height / img.height * ratio)
    if (width, height) != img.size:
        img = img.resize((width, height), Image.NEAREST)
    img = tint(img, color, amount, value)
    size = 64 if max(width, height) <= 60 else 96
    if name.startswith("monster_"):
        size = 128
    canvas = Image.new("RGBA", (size, size))
    left, top = (size - width) // 2, size - 4 - height
    canvas.paste(img, (left, top))
    draw = ImageDraw.Draw(canvas)
    cx = size // 2
    if extra == "bow":
        x = left + width - 6
        draw.arc((x - 10, top + 10, x + 8, top + 42), 270, 90, fill=LINE, width=4)
        draw.arc((x - 9, top + 11, x + 7, top + 41), 270, 90, fill=(150, 98, 52, 255), width=2)
        draw.line((x - 1, top + 11, x - 1, top + 41), fill=(226, 214, 188, 255))
    elif extra == "cap":
        cap(draw, cx, top - 14, 44, 20)
    elif extra == "caps":
        cap(draw, cx - 16, top - 4, 24, 11)
        cap(draw, cx + 14, top + 2, 18, 8)
    elif extra == "tail":
        k = height / 34
        x, y = left + round(width * 0.12), top + round(height * 0.55)
        path = [(x, y), (x - 5 * k, y + 5 * k), (x - 2 * k, y + 11 * k), (x + 4 * k, y + 14 * k)]
        draw.line(path, fill=LINE, width=round(4 * k), joint="curve")
        draw.line(path, fill=(206, 142, 140, 255), width=round(2 * k), joint="curve")
    elif extra == "moss":
        px = canvas.load()
        for x in range(size):
            tops = [y for y in range(size) if px[x, y][3]]
            if tops:
                for y in range(tops[0] + 1, min(size, tops[0] + 4 + x * 7 % 6)):
                    if px[x, y][3]:
                        px[x, y] = (92 + x * 5 % 24, 142 + x * 11 % 30, 52, 255)
    return canvas


def main():
    images = {name: build(name) for name in SPECS}
    for name, img in images.items():
        img.save(os.path.join(ROOT if name.startswith("monster_") else OUT, name + ".png"))
    if len(sys.argv) > 1:
        sheet = Image.new("RGBA", (6 * 200, 4 * 210), (96, 88, 84, 255))
        for i, (name, img) in enumerate(images.items()):
            big = img.resize((img.width * 2, img.height * 2), Image.NEAREST)
            sheet.alpha_composite(big, (i % 6 * 200 + 100 - big.width // 2, i // 6 * 210 + 196 - big.height))
            ImageDraw.Draw(sheet).text((i % 6 * 200 + 6, i // 6 * 210 + 4), name, fill="white")
        sheet.save(sys.argv[1])
    print("ok", len(images))


if __name__ == "__main__":
    main()
