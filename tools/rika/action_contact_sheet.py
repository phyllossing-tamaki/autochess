#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把多套动画帧排成一张对照表。

    python tools/rika/action_contact_sheet.py \
      --out docs/rika-test/paladin_v1_contact_sheet.jpg \
      --row idle=docs/rika-test/paladin_idle_0_frames \
      --row walk=docs/rika-test/paladin_walk_0_frames \
      --row attack=docs/rika-test/paladin_attack_v1_0_frames \
      --row hit=docs/rika-test/paladin_hit_0_frames \
      --row die=docs/rika-test/paladin_die_0_frames
"""

from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


def font(size: int, bold: bool = False):
    path = r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc"
    return ImageFont.truetype(path, size)


def checker(w: int, h: int, cell: int = 8) -> Image.Image:
    im = Image.new("RGBA", (w, h), (28, 31, 38, 255))
    px = im.load()
    for y in range(h):
        for x in range(w):
            if ((x // cell) + (y // cell)) % 2 == 0:
                px[x, y] = (21, 24, 30, 255)
    return im


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--row", action="append", required=True, help="name=frame_dir")
    ap.add_argument("--scale", type=int, default=2)
    ap.add_argument("--title", default="Paladin · V1 动作一致性")
    ap.add_argument("--fps", type=int, default=12)
    args = ap.parse_args()

    rows = []
    for spec in args.row:
        name, _, path = spec.partition("=")
        files = sorted(Path(path).glob("frame_*.png"))
        if not files:
            raise SystemExit(f"没有帧：{path}")
        rows.append((name, [Image.open(p).convert("RGBA") for p in files]))

    src_w, src_h = rows[0][1][0].size
    cw, ch = src_w * args.scale, src_h * args.scale
    cols = max(len(frames) for _, frames in rows)
    label_w = 190
    pad = 18
    header = 110
    footer = 56
    W = label_w + cols * (cw + pad) + pad
    H = header + len(rows) * (ch + pad) + footer

    base = Image.new("RGB", (W, H), (13, 15, 20))
    d = ImageDraw.Draw(base)
    d.text((pad, 22), args.title, font=font(42, True), fill=(238, 240, 245))
    d.text((pad, 76), f"{args.fps} fps · {src_w}×{src_h} 源帧 · {args.scale}× 预览", font=font(18), fill=(150, 157, 170))

    for r, (name, frames) in enumerate(rows):
        y = header + r * (ch + pad)
        d.text((pad, y + ch // 2 - 18), name, font=font(30, True), fill=(122, 231, 196))
        for c, frame in enumerate(frames):
            x = label_w + c * (cw + pad)
            bg = checker(cw, ch)
            if frame.size != (cw, ch):
                frame = frame.resize((cw, ch), Image.Resampling.NEAREST)
            cell = Image.alpha_composite(bg, frame).convert("RGB")
            base.paste(cell, (x, y))
            d.rectangle((x, y, x + cw - 1, y + ch - 1), outline=(48, 54, 66), width=1)
            d.text((x + 6, y + 4), f"{c:02d}", font=font(14), fill=(120, 128, 142))

    d.text((pad, H - 38), "Rika AI · 同一起始图 · 仅作动作一致性检查", font=font(16), fill=(110, 117, 130))
    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    base.save(out, quality=93, subsampling=1)
    print(out, base.size)


if __name__ == "__main__":
    main()
