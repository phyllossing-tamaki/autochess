# -*- coding: utf-8 -*-
"""1920/raw 地图 → 960×540 原生切片（固定 PerfectPixel median 管线）。

固定流程（和 A2-14 现有 960 资产一致）：
1. 从 **raw**（2752/2730 宽）出发，不经过 1920 成品，避免二次重采样；
2. PerfectPixel `--grid auto --mode median --pad-to 480x270` → 480×270 艺术网格；
   - median 保边，比 BOX 平均锐；
3. 可选色相带偏移（A2-12b = A2-12 + hue 145–180 +30）；
4. 量化 64 色（在 480 网格上做，再整数放大）；
5. NEAREST 2× → 960×540（100% 2×2 块）；
6. `bg_blur.png`：1920 的 blur 直接 LANCZOS 到 960（与现有 A2-14 一致）。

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

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
MAPS = ROOT / "assets" / "sprites" / "maps"
PP_TOOL = ROOT / "tools" / "art" / "perfect_pixel_tool.py"
HUE_TOOL = ROOT / "tools" / "art" / "hue_shift_band.py"

GRID = "480x270"
OUT_SIZE = (960, 540)
COLORS = 64

# name -> (raw 路径, 可选的色相带参数)
REGISTRY = {
	"a2_12b": (ROOT / "docs" / "rika-test" / "a2_12_raw_2752.png", (145, 180, 30)),
	"a2_14_checkpoint": (ROOT / "docs" / "rika-test" / "a2_14_checkpoint_raw.png", None),
	"a2_15_quarry": (ROOT / "docs" / "rika-test" / "a2_15_quarry_raw.png", None),
	"a2_16_fungal": (ROOT / "docs" / "rika-test" / "a2_16_fungal_raw.png", None),
}
CONFIRMED = ["a2_12b", "a2_14_checkpoint", "a2_15_quarry", "a2_16_fungal"]


def run_pp(src: Path, dst: Path) -> None:
	def _cmd(grid: str) -> list[str]:
		return [
			sys.executable, str(PP_TOOL), str(src), str(dst),
			"--grid", grid, "--mode", "median", "--pad-to", GRID,
		]

	res = subprocess.run(_cmd("auto"), capture_output=True, text=True, encoding="utf-8", errors="replace")
	if res.returncode != 0:
		# 少数 raw（如 a2_12）的 FFT 自动检测会返回 None，退回固定 480×270 网格
		print("  auto 网格检测失败，改用固定 480x270")
		res = subprocess.run(_cmd(GRID), capture_output=True, text=True, encoding="utf-8", errors="replace")
	if res.returncode != 0:
		tail = (res.stderr or res.stdout or "").strip().splitlines()[-3:]
		raise SystemExit("PerfectPixel 失败：\n" + "\n".join(tail) + "\n（需要 python -m pip install perfect-pixel）")
	print(f"  pp {src.name} -> {dst.name}")


def run_hue(src: Path, dst: Path, band: tuple[int, int, int]) -> None:
	lo, hi, shift = band
	cmd = [
		sys.executable, str(HUE_TOOL), str(src), str(dst),
		"--hue-lo", str(lo), "--hue-hi", str(hi), "--shift", str(shift),
	]
	res = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
	if res.returncode != 0:
		raise SystemExit(f"色相偏移失败：{res.stderr or res.stdout}")
	print(f"  hue {src.name} -> {dst.name} ({lo}-{hi} {shift:+}°)")


def make_sharp(raw: Path, band: tuple[int, int, int] | None) -> Image.Image:
	with tempfile.TemporaryDirectory(prefix="map960_") as td:
		art = Path(td) / "art.png"
		run_pp(raw, art)
		if band:
			shifted = Path(td) / "art_hue.png"
			run_hue(art, shifted, band)
			art = shifted
		im = Image.open(art).convert("RGB")
		if im.size != (480, 270):
			# pad-to 之后理论上就是 480×270；不吻合时用 NEAREST 兜底到网格
			im = im.resize((480, 270), Image.Resampling.NEAREST)
		im = im.quantize(colors=COLORS, method=Image.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
		return im.resize(OUT_SIZE, Image.Resampling.NEAREST)


def make_blur(name: str) -> Image.Image | None:
	src = MAPS / name / "bg_blur.png"
	if not src.exists():
		return None
	return Image.open(src).convert("RGB").resize(OUT_SIZE, Image.Resampling.LANCZOS)


def build(name: str, out_root: Path, force: bool, raw_override: Path | None) -> None:
	if name not in REGISTRY:
		print(f"skip {name}: 未登记 raw（在 REGISTRY 里补）")
		return
	raw, band = REGISTRY[name]
	if raw_override:
		raw = raw_override
	if not raw.exists():
		print(f"skip {name}: 缺少 raw {raw}")
		return
	out_dir = out_root / f"{name}_960"
	if out_dir.exists() and not force:
		print(f"skip {name}: {out_dir} 已存在（--force 覆盖）")
		return
	out_dir.mkdir(parents=True, exist_ok=True)

	print(f"build {name}")
	make_sharp(raw, band).save(out_dir / "bg_sharp.png")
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
