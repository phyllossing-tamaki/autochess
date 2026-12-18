# -*- coding: utf-8 -*-
"""Unify the mixed Rika bench tiles into one style, or one identical tile.

Sources are the 64x64 integer-2x crops written by
``docs/_local/make_mixed_rika_bench_preview.py`` (local, untracked).

Variants
    identical - every slot reuses the same master tile.
    palette   - each tile keeps its own art, recolored to the master palette.
    unified   - master railing/frame/palette, each tile keeps its own floor.

Outputs go to ``docs/rika-test/``:
    bench_style_compare.png       four-row visual comparison
    bench_strip_<variant>.png     512x64 ready-to-use 8-slot strip
    ui_shop_c_bench_<variant>_full.png   full-screen mockup, when the local
                                  mockup builder is available

Run: python tools/art/make_bench_style_variants.py
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

SRC = Path("docs/_local/mixed_rika_pp")
AUTHORED = Path("docs/_local/bench_unified")
OUT = Path("docs/rika-test")
MASTER = "90AA9647"
CODES = ("6EEDDBE3", "2EAC311A", "88E4CEE9", "F113E75C", "90AA9647")
SLOTS = ("6EEDDBE3", "90AA9647", "88E4CEE9", "F113E75C",
	"90AA9647", "88E4CEE9", "F113E75C", "2EAC311A")
# 2026-12-18：9 槽正式版，在右端收口前多插一块 90AA9647。
SLOTS_9 = ("6EEDDBE3", "90AA9647", "88E4CEE9", "F113E75C",
	"90AA9647", "88E4CEE9", "F113E75C", "90AA9647", "2EAC311A")

TILE = 64
RAIL_ROWS = 8
# The shared railing is the master's complete fence plus two rows of its stone
# top, so every slot keeps the same ledge before its own floor starts.
RAIL_BAND = 18
FLOOR_TOP = 19
FLOOR_LEFT = 2
FLOOR_RIGHT = 62
# 2EAC311A has a dark border around its floor, which fights the shared frame;
# that slot reuses the border-free 88E4CEE9 floor instead.
FLOOR_DONOR = {"2EAC311A": "88E4CEE9"}

SCALE = 2
GAP = 6
LABEL_H = 34
COMPARE = OUT / "bench_style_compare.png"
FONT_PATH = r"C:\Windows\Fonts\msyhbd.ttc"


def srgb_to_lab(rgb):
	"""sRGB bytes (N,3) -> CIELAB (N,3), D65."""
	c = rgb.astype(np.float64) / 255.0
	c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
	m = np.array([
		[0.4124564, 0.3575761, 0.1804375],
		[0.2126729, 0.7151522, 0.0721750],
		[0.0193339, 0.1191920, 0.9503041],
	])
	xyz = (c @ m.T) / np.array([0.95047, 1.0, 1.08883])
	f = np.where(xyz > (6 / 29) ** 3, np.cbrt(xyz), xyz / (3 * (6 / 29) ** 2) + 4 / 29)
	return np.stack([116 * f[:, 1] - 16, 500 * (f[:, 0] - f[:, 1]), 200 * (f[:, 1] - f[:, 2])], axis=1)


def palette_of(image):
	return np.array(sorted({p[:3] for p in image.get_flattened_data() if p[3] > 0}), dtype=np.uint8)


def load(code):
	return Image.open(SRC / f"{code}_2x_pp.png").convert("RGBA")


def copy_rail(tile, master):
	out = tile.copy()
	out.paste(master.crop((0, 0, TILE, RAIL_ROWS)), (0, 0))
	return out


def recolor(tile, palette, chunk=2048):
	"""Snap every opaque pixel to the nearest master-palette color (Lab space)."""
	arr = np.array(tile)
	mask = arr[:, :, 3] > 0
	pixels = arr[mask][:, :3]
	pal_lab = srgb_to_lab(palette)
	out = arr.copy()
	for start in range(0, len(pixels), chunk):
		chunk_lab = srgb_to_lab(pixels[start:start + chunk])
		dist = ((chunk_lab[:, None, :] - pal_lab[None, :, :]) ** 2).sum(axis=2)
		out[mask, :3][start:start + chunk] = palette[np.argmin(dist, axis=1)]
	return Image.fromarray(out, "RGBA")


def unified_tile(floor_source, master, palette):
	"""Master railing, frame and palette; keep the donated floor texture."""
	patch = recolor(floor_source.crop((FLOOR_LEFT, FLOOR_TOP, FLOOR_RIGHT, TILE)), palette)
	out = master.copy()
	out.paste(patch, (FLOOR_LEFT, FLOOR_TOP), patch)
	return out


def rail_only(tile, master):
	"""Keep this tile's floor, but use the master's railing band on top."""
	out = tile.copy()
	out.paste(master.crop((0, 0, TILE, RAIL_BAND)), (0, 0))
	return out


def authored_rail_tile(code, fallback):
	"""Prefer the tile produced by docs/rika-test/align_bench_rail.lua in Aseprite."""
	path = AUTHORED / f"{code}_rail18.png"
	if path.exists():
		tile = Image.open(path).convert("RGBA")
		if tile.size == (TILE, TILE):
			return tile
	return fallback


def build_variants():
	master = load(MASTER)
	palette = palette_of(master)
	floors = {code: load(code) for code in CODES}
	variants = {"identical": {}, "palette": {}, "unified": {}, "mixed_rail": {}}
	for code in CODES:
		tile = floors[code]
		variants["identical"][code] = master
		variants["palette"][code] = recolor(copy_rail(tile, master), palette)
		variants["unified"][code] = unified_tile(floors[FLOOR_DONOR.get(code, code)], master, palette)
		variants["mixed_rail"][code] = authored_rail_tile(code, rail_only(tile, master))
	return variants


def strip(tiles, scale=SCALE):
	cell = TILE * scale
	width = len(tiles) * cell + GAP * (len(tiles) + 1)
	canvas = Image.new("RGBA", (width, cell + GAP * 2), (32, 30, 28, 255))
	for i, tile in enumerate(tiles):
		canvas.alpha_composite(tile.resize((cell, cell), Image.Resampling.NEAREST),
			(GAP + i * (cell + GAP), GAP))
	return canvas


def save_compare(variants, original):
	rows = [
		("原始混排（5 种素材）", original),
		("本次采用：保留混排地面 + 统一上方栏杆", [variants["mixed_rail"][c] for c in SLOTS]),
		("A 完全一致（同一张图 ×8）", [variants["identical"][c] for c in SLOTS]),
		("C 统一栏杆/边框/配色 + 各自地面", [variants["unified"][c] for c in SLOTS]),
	]
	strips = [strip(tiles) for _, tiles in rows]
	font = ImageFont.truetype(FONT_PATH, 22)
	width = max(s.width for s in strips)
	height = sum(LABEL_H + s.height for s in strips)
	canvas = Image.new("RGBA", (width, height), (24, 23, 21, 255))
	d = ImageDraw.Draw(canvas)
	y = 0
	for (label, _), s in zip(rows, strips):
		d.text((GAP + 2, y + 6), label, font=font, fill=(244, 238, 226, 255))
		y += LABEL_H
		canvas.alpha_composite(s, (0, y))
		y += s.height
	canvas.convert("RGB").save(COMPARE)
	print("saved", COMPARE, canvas.size)


def save_full_screen(variants):
	"""Optional: needs the untracked local mockup builder."""
	sys.path.insert(0, "docs/_local")
	try:
		import make_mixed_rika_bench_preview as bench
	except ImportError:
		print("skip full-screen previews (mockup builder not available)")
		return
	for name, assets in variants.items():
		path = OUT / f"ui_shop_c_bench_{name}_full.png"
		bench.make_full_screen(assets, str(path), bench_y=bench.BENCH_Y + 8)


def main():
	OUT.mkdir(parents=True, exist_ok=True)
	variants = build_variants()
	original = [load(code) for code in SLOTS]
	save_compare(variants, original)
	for name, assets in variants.items():
		strip8 = Image.new("RGBA", (TILE * len(SLOTS), TILE), (0, 0, 0, 0))
		for i, code in enumerate(SLOTS):
			strip8.alpha_composite(assets[code], (i * TILE, 0))
		path = OUT / f"bench_strip_{name}.png"
		strip8.save(path)
		print("saved", path, strip8.size)
	strip9 = Image.new("RGBA", (TILE * len(SLOTS_9), TILE), (0, 0, 0, 0))
	for i, code in enumerate(SLOTS_9):
		strip9.alpha_composite(variants["mixed_rail"][code], (i * TILE, 0))
	path9 = OUT / "bench_strip_mixed_rail_9.png"
	strip9.save(path9)
	print("saved", path9, strip9.size)
	save_full_screen(variants)


if __name__ == "__main__":
	main()
