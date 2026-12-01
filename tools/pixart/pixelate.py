"""像素化工具：nearest 降采样 + 可选边缘描边 + 调色板量化

用法示例：
    python pixelate.py input.jpg output.png --block 12
    python pixelate.py input.jpg output.png --block 10 --outline 40 30 30 --colors 24
    python pixelate.py input.jpg output.png --palette gamepal.txt

参数：
    --block      马赛克粒度（每个色块的像素数），默认 12
    --outline    边缘描边颜色，格式 "R G B"，默认不描边
    --colors     调色板颜色数量（先量化再像素化），默认 0 表示不量化
    --palette    从文本文件读取自定义调色板，每行 "R,G,B"，优先于 --colors
"""

import sys
import argparse
from PIL import Image, ImageFilter


def load_palette(path):
    """从文本文件读取调色板，每行 R,G,B"""
    colors = []
    with open(path, "r", encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            parts = line.replace(",", " ").split()
            if len(parts) >= 3:
                r, g, b = int(parts[0]), int(parts[1]), int(parts[2])
                colors.append((min(255, max(0, r)),
                               min(255, max(0, g)),
                               min(255, max(0, b))))
    return colors


def quantize_to_palette(img, colors):
    """将图像量化到自定义调色板"""
    img = img.convert("RGB")
    # 用 numpy 不可用，改用 PIL 的量化：把调色板作为 image 模式 P 的 palette
    pal_img = Image.new("P", (1, 1))
    flat = [v for c in colors for v in c]
    # 补齐到 768
    flat += [0] * (768 - len(flat))
    pal_img.putpalette(flat[:768])
    q = img.quantize(palette=pal_img, dither=Image.NONE)
    return q.convert("RGB")


def pixelate_nearest(img, block_size):
    """nearest 降采样 + 放大，形成硬边色块"""
    w, h = img.size
    sw, sh = max(1, w // block_size), max(1, h // block_size)
    small = img.resize((sw, sh), Image.NEAREST)
    return small.resize((w, h), Image.NEAREST)


def pixelate(img, block_size, palette_path=None, colors=0):
    """像素化处理入口（不含描边）

    参数：
        img           PIL 图像
        block_size    马赛克粒度
        palette_path  自定义调色板文件路径（优先于 colors）
        colors        量化颜色数，0 表示不量化
    """
    img = img.convert("RGB")

    # 调色板 / 限色
    if palette_path:
        pal = load_palette(palette_path)
        if pal:
            img = quantize_to_palette(img, pal)
    elif colors > 0:
        img = img.quantize(colors=colors, method=Image.MEDIANCUT).convert("RGB")

    # 像素化
    return pixelate_nearest(img, block_size)


def main():
    parser = argparse.ArgumentParser(description="像素化工具")
    parser.add_argument("src", help="输入图片路径")
    parser.add_argument("dst", help="输出图片路径")
    parser.add_argument("--block", type=int, default=12, help="马赛克粒度")
    parser.add_argument("--colors", type=int, default=0,
                        help="调色板颜色数量（先量化）")
    parser.add_argument("--palette", type=str, default=None,
                        help="自定义调色板文件（每行 R,G,B）")
    args = parser.parse_args()

    img = Image.open(args.src).convert("RGB")
    w, h = img.size
    print(f"输入: {args.src}  {w}x{h}")

    out = pixelate(img, args.block, palette_path=args.palette, colors=args.colors)

    out.save(args.dst)
    print(f"输出: {args.dst}  block={args.block}")


if __name__ == "__main__":
    main()
