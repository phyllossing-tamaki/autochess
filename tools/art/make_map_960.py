# -*- coding: utf-8 -*-
"""把 1920×1080 地图收成 960×540 原生切片。

规则（和 a2_14_checkpoint_960 一致）：
- `bg_sharp.png`：BOX 降到 480×270（避免振铃/中间色）→ 量化 64 色 → NEAREST 2× 回 960，
  保证每个色块是 2×2 像素。
- `bg_blur.png`：1920 的 `bg_blur.png` 直接 LANCZOS 降到 960（和现有 a2_14 完全一致）。

用法：
    python tools/art/make_map_960.py a2_15_quarry a2_16_fungal a2_12b
    python tools/art/make_map_960.py --all
    python tools/art/make_map_960.py a2_14_checkpoint --out-root docs/_local/check_960
"""

from __future__ import annotations

import argparse
import shutil
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
MAPS = ROOT / "assets" / "sprites" / "maps"

# 已确认的 4 张地图
CONFIRMED = ["a2_12b", "a2_14_checkpoint", "a2_15_quarry", "a2_16_fungal"]

SHARP_GRID = (480, 270)
OUT_SIZE = (960, 540)
COLORS = 64


def make_sharp(src: Path) -> Image.Image:
	im = Image.open(src).convert("RGB")
	small = im.resize(SHARP_GRID, Image.Resampling.BOX)
	small = small.quantize(colors=COLORS, method=Image.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
	return small.resize(OUT_SIZE, Image.Resampling.NEAREST)


def make_blur(src: Path) -> Image.Image:
	im = Image.open(src).convert("RGB")
	return im.resize(OUT_SIZE, Image.Resampling.LANCZOS)


def build(name: str, out_root: Path, force: bool) -> None:
	src_dir = MAPS / name
	sharp_src = src_dir / "bg_sharp.png"
	blur_src = src_dir / "bg_blur.png"
	if not sharp_src.exists():
		print(f"skip {name}: 缺少 {sharp_src}")
		return
	out_dir = out_root / f"{name}_960"
	if out_dir.exists() and not force:
		print(f"skip {name}: {out_dir} 已存在（用 --force 覆盖）")
		return
	out_dir.mkdir(parents=True, exist_ok=True)

	make_sharp(sharp_src).save(out_dir / "bg_sharp.png")
	if blur_src.exists():
		make_blur(blur_src).save(out_dir / "bg_blur.png")
	else:
		print(f"warn {name}: 无 bg_blur.png，只输出 sharp")
	print(f"ok {name} -> {out_dir}")


def main() -> None:
	ap = argparse.ArgumentParser(description="1920 地图 → 960×540 切片")
	ap.add_argument("names", nargs="*", help="地图目录名，如 a2_15_quarry")
	ap.add_argument("--all", action="store_true", help="处理全部已确认地图")
	ap.add_argument("--out-root", default=str(MAPS), help="输出根目录（默认 assets/sprites/maps）")
	ap.add_argument("--force", action="store_true", help="覆盖已存在的 *_960")
	args = ap.parse_args()

	names = CONFIRMED if args.all else args.names
	if not names:
		ap.error("请给地图名，或用 --all")
	for name in names:
		build(name, Path(args.out_root), args.force)


if __name__ == "__main__":
	main()
