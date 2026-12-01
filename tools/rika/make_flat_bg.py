#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把透明 PNG 合成到纯色背景，便于 V2 动画模型稳定识别。

    python tools/rika/make_flat_bg.py input.png output.png --color 384354
"""

from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("dst")
    ap.add_argument("--color", default="384354", help="RRGGBB")
    args = ap.parse_args()
    c = args.color.lstrip("#")
    rgb = tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))
    im = Image.open(args.src).convert("RGBA")
    bg = Image.new("RGBA", im.size, rgb + (255,))
    bg.alpha_composite(im)
    out = Path(args.dst)
    out.parent.mkdir(parents=True, exist_ok=True)
    bg.convert("RGB").save(out)
    print(out, bg.size, "#" + c)


if __name__ == "__main__":
    main()
