# -*- coding: utf-8 -*-
"""把 960 战斗连续截图裁成对话预览：放大裁剪 + 动图 WebP + contact sheet。

用法：
  python tools/art/make_chat_preview.py --dir docs/_local/run_battle --out docs/_local/run_battle/preview.webp \
    --crop 250,150,470,210 --scale 2 --duration 60
"""

from __future__ import annotations

import argparse
import os

from PIL import Image, ImageDraw, ImageFont


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dir", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--crop", default="0,0,960,540", help="x,y,w,h")
    ap.add_argument("--scale", type=int, default=2)
    ap.add_argument("--duration", type=int, default=60, help="每帧毫秒")
    ap.add_argument("--label", default="", help="contact sheet 标题")
    args = ap.parse_args()

    x, y, w, h = (int(v) for v in args.crop.split(","))
    files = sorted(f for f in os.listdir(args.dir) if f.endswith(".png") and f.startswith("f_"))
    if not files:
        raise SystemExit("no f_*.png")
    frames = []
    for f in files:
        im = Image.open(os.path.join(args.dir, f)).convert("RGB")
        if im.getextrema() == ((0, 0), (0, 0), (0, 0)):
            continue  # 跳过首帧未渲染的黑图
        frames.append(im.crop((x, y, x + w, y + h)).resize(
            (w * args.scale, h * args.scale), Image.NEAREST))

    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    frames[0].save(args.out, save_all=True, append_images=frames[1:],
                   duration=args.duration, loop=0, lossless=True, quality=100, method=4)
    print("webp", args.out, len(frames), "frames",
          os.path.getsize(args.out) // 1024, "KB")

    cols = 4
    rows = (len(frames) + cols - 1) // cols
    tw, th = frames[0].size
    sheet = Image.new("RGB", (tw * cols + 8, (th + 18) * rows + 4), (13, 15, 20))
    d = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype(r"C:\Windows\Fonts\msyhbd.ttc", 14)
    except OSError:
        font = ImageFont.load_default()
    for i, im in enumerate(frames):
        cx = (i % cols) * (tw + 2) + 2
        cy = (i // cols) * (th + 18) + 2
        sheet.paste(im, (cx, cy))
        d.text((cx + 2, cy + th + 1), f"#{i}", font=font, fill=(180, 195, 215))
    if args.label:
        d.text((4, sheet.height - 16), args.label, font=font, fill=(230, 230, 230))
    sheet_path = os.path.splitext(args.out)[0] + "_sheet.png"
    sheet.save(sheet_path)
    print("sheet", sheet_path)


if __name__ == "__main__":
    main()
