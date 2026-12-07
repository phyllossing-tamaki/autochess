# -*- coding: utf-8 -*-
"""raw → 960×540 地图切片（固定 PerfectPixel median 管线 + 必要回退）。

固定流程（A2-14/15/16）：
1. 从 **raw**（2730/2752 宽）出发，不经过 1920 成品，避免二次重采样；
2. PerfectPixel `--grid auto --mode median` → 约 475–479×267–268 艺术网格（median 保边）；
3. 边缘复制 pad 到 480×270（不足几个像素）；
4. 可选色相带偏移（A2-12b）；
5. 量化 64 色（在 480 网格上做）；
6. NEAREST 2× → 960×540（100% 2×2 块）。

回退：
- A2-12b 的 raw 会让 PP 的 FFT 网格检测失败，强制 480×270 又会 refine 到 441×249；
  因此 A2-12b 固定用 **1920 → 2×2 块中值 → 960**（同样保边、无黑边）。
- 其他图若 PP 输出显著小于 480×270（<95%），也自动回退到 1920 块中值。

`bg_blur.png`：1920 的 blur 直接 LANCZOS 到 960（与 A2-14 现有文件一致）。

用法：
    python tools/art/make_map_960.py --all
    python tools/art/make_map_960.py a2_15_quarry a2_16_fungal --force
    python tools/art/make_map_960.py a2_15_quarry --raw path/to/raw.png --out-root docs/_local/check
"""

from __future__ import annotations

import argparse
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
MAPS = ROOT / "assets" / "sprites" / "maps"
PP_TOOL = ROOT / "tools" / "art" / "perfect_pixel_tool.py"
HUE_TOOL = ROOT / "tools" / "art" / "hue_shift_band.py"

GRID = (480, 270)
OUT_SIZE = (960, 540)
COLORS = 64

# name -> raw 路径 / 色相带 / 强制模式
REGISTRY = {
	"a2_12b": {
		"raw": ROOT / "docs" / "rika-test" / "a2_12_raw_2752.png",
		"hue": (145, 180, 30),
		"mode": "block2",
	},
	"a2_14_checkpoint": {"raw": ROOT / "docs" / "rika-test" / "a2_14_checkpoint_raw.png"},
	"a2_15_quarry": {"raw": ROOT / "docs" / "rika-test" / "a2_15_quarry_raw.png"},
	"a2_16_fungal": {"raw": ROOT / "docs" / "rika-test" / "a2_16_fungal_raw.png"},
}
CONFIRMED = ["a2_12b", "a2_14_checkpoint", "a2_15_quarry", "a2_16_fungal"]


def _run(cmd: list[str], what: str) -> subprocess.CompletedProcess:
	return subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")


def run_pp(src: Path, dst: Path) -> Path | None:
	"""PP median 采样；auto 失败时用固定 480x270。返回 art 图（未 pad）。"""
	def _cmd(grid: str) -> list[str]:
		return [
			sys.executable, str(PP_TOOL), str(src), str(dst),
			"--grid", grid, "--mode", "median",
		]

	res = subprocess.run(_cmd("auto"), capture_output=True, text=True, encoding="utf-8", errors="replace")
	if res.returncode != 0:
		print("  auto 网格检测失败，改用固定 480x270")
		res = subprocess.run(_cmd(f"{GRID[0]}x{GRID[1]}"), capture_output=True, text=True, encoding="utf-8", errors="replace")
	if res.returncode != 0:
		tail = (res.stderr or res.stdout or "").strip().splitlines()[-3:]
		print("  PerfectPixel 失败：" + " | ".join(tail))
		return None
	print(f"  pp {src.name} -> {dst.name}")
	return dst


def run_hue(src: Path, dst: Path, band: tuple[int, int, int]) -> None:
	lo, hi, shift = band
	cmd = [
		sys.executable, str(HUE_TOOL), str(src), str(dst),
		"--hue-lo", str(lo), "--hue-hi", str(hi), "--shift", str(shift),
	]
	res = _run(cmd, "hue")
	if res.returncode != 0:
		raise SystemExit(f"色相偏移失败：{res.stderr or res.stdout}")
	print(f"  hue {src.name} -> {dst.name} ({lo}-{hi} {shift:+}°)")


def pad_to(im: Image.Image, size: tuple[int, int]) -> Image.Image:
	"""边缘复制 pad/裁到目标尺寸（和 perfect_pixel_tool 的 --pad-to 一致）。"""
	tw, th = size
	a = np.asarray(im)
	oh, ow = a.shape[:2]
	if ow < tw:
		a = np.concatenate([a, np.repeat(a[:, -1:, :], tw - ow, axis=1)], axis=1)
	if oh < th:
		a = np.concatenate([a, np.repeat(a[-1:, :, :], th - oh, axis=0)], axis=0)
	return Image.fromarray(a[:th, :tw])


def block2_from_1920(name: str) -> Image.Image | None:
	src = MAPS / name / "bg_sharp.png"
	if not src.exists():
		return None
	a = np.asarray(Image.open(src).convert("RGB"))
	h, w, _ = a.shape
	if h % 2 or w % 2:
		return None
	H, W = h // 2, w // 2
	blocks = a.reshape(H, 2, W, 2, 3).transpose(0, 2, 1, 3, 4).reshape(H, W, 4, 3)
	med = np.median(blocks, axis=2).astype(np.uint8)
	return Image.fromarray(med, "RGB")


def make_sharp(name: str, raw: Path, band: tuple[int, int, int] | None,
		mode: str) -> Image.Image:
	# 强制 block2，或 PP 失败/输出过小时回退
	if mode == "block2":
		im = block2_from_1920(name)
		if im is None:
			raise SystemExit(f"{name}: 需要 1920 bg_sharp 做 block2 回退")
		print("  block2 1920 -> 960")
		return im.quantize(colors=COLORS, method=Image.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")

	with tempfile.TemporaryDirectory(prefix="map960_") as td:
		art = Path(td) / "art.png"
		out = run_pp(raw, art)
		if out is None:
			im = block2_from_1920(name)
			if im is None:
				raise SystemExit(f"{name}: PP 失败且没有 1920 回退")
			print("  回退 block2 1920 -> 960")
			return im.quantize(colors=COLORS, method=Image.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
		im = Image.open(out).convert("RGB")
		if im.width < GRID[0] * 0.95 or im.height < GRID[1] * 0.95:
			print(f"  PP 输出 {im.size} 过小，回退 block2")
			im2 = block2_from_1920(name)
			if im2 is not None:
				return im2.quantize(colors=COLORS, method=Image.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
		im = pad_to(im, GRID)
		if band:
			shifted = Path(td) / "art_hue.png"
			run_hue_im(im, shifted, band)
			im = Image.open(shifted).convert("RGB")
		im = im.quantize(colors=COLORS, method=Image.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
		return im.resize(OUT_SIZE, Image.Resampling.NEAREST)


def run_hue_im(im: Image.Image, dst: Path, band: tuple[int, int, int]) -> None:
	tmp = dst.with_suffix(".in.png")
	im.save(tmp)
	run_hue(tmp, dst, band)


def make_blur(name: str) -> Image.Image | None:
	src = MAPS / name / "bg_blur.png"
	if not src.exists():
		return None
	return Image.open(src).convert("RGB").resize(OUT_SIZE, Image.Resampling.LANCZOS)


def build(name: str, out_root: Path, force: bool, raw_override: Path | None) -> None:
	if name not in REGISTRY:
		print(f"skip {name}: 未登记 raw（在 REGISTRY 里补）")
		return
	spec = REGISTRY[name]
	raw = Path(raw_override) if raw_override else spec["raw"]
	band = spec.get("hue")
	mode = spec.get("mode", "pp")
	if not raw.exists() and mode != "block2":
		print(f"skip {name}: 缺少 raw {raw}")
		return
	out_dir = out_root / f"{name}_960"
	if out_dir.exists() and not force:
		print(f"skip {name}: {out_dir} 已存在（--force 覆盖）")
		return
	out_dir.mkdir(parents=True, exist_ok=True)

	print(f"build {name} [{mode}]")
	make_sharp(name, raw, band, mode).save(out_dir / "bg_sharp.png")
	blur = make_blur(name)
	if blur is not None:
		blur.save(out_dir / "bg_blur.png")
	else:
		print(f"  warn {name}: 无 1920 bg_blur，只输出 sharp")
	print(f"  -> {out_dir}")


def main() -> None:
	ap = argparse.ArgumentParser(description="raw → 960×540（PerfectPixel median 固定管线）")
	ap.add_argument("names", nargs="*", help="地图目录名，如 a2_15_quarry")
	ap.add_argument("--all", action="store_true", help="处理全部已确认地图")
	ap.add_argument("--out-root", default=str(MAPS), help="输出根目录（默认 assets/sprites/maps）")
	ap.add_argument("--raw", help="临时覆盖 raw 路径（只对单个地图有意义）")
	ap.add_argument("--force", action="store_true", help="覆盖已存在的 *_960")
	args = ap.parse_args()

	names = CONFIRMED if args.all else args.names
	if not names:
		ap.error("请给地图名，或用 --all")
	raw_override = Path(args.raw).resolve() if args.raw else None
	for name in names:
		build(name, Path(args.out_root), args.force, raw_override)


if __name__ == "__main__":
	main()
