# -*- coding: utf-8 -*-
"""pixelize_pro：网格探测 + props 像素化（Pillow + NumPy，无 cv2）。

用法：
  python tools/pixart/pixelize_pro.py probe in.png --known 1920x1080
  python tools/pixart/pixelize_pro.py prop in.png out.png --target-h 53 \
      --palette assets/palette.gpl --outline auto

行为：
  - probe：打印图像尺寸、已知源→当前缩放、估计 pixel pitch。
  - prop：去平背景 → defringe → 裁边 → 目标高度 per-cell 主色 →
          硬 alpha → 去孤点 → 1px 外轮廓 → remap 到项目色板。
"""

from __future__ import annotations

import argparse
import os
from collections import deque

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DEFAULT_PALETTE = None  # 必须显式传 --palette：地图/道具应使用对应的层或材质子集，禁止默认吃全局母板


# ----------------------------
# 基础
# ----------------------------

def load_palette(path: str) -> np.ndarray:
	colors = []
	with open(path, "r", encoding="utf-8") as f:
		for line in f:
			line = line.strip()
			if not line or line.startswith("#") or line.startswith("GIMP") or line.startswith("Name:") or line.startswith("Columns:"):
				continue
			parts = line.split()
			if len(parts) >= 3 and parts[0].isdigit():
				colors.append([int(parts[0]), int(parts[1]), int(parts[2])])
	if not colors:
		raise ValueError(f"空色板: {path}")
	return np.array(colors, dtype=np.int16)


def rgb_dist(a: np.ndarray, b: np.ndarray) -> np.ndarray:
	# a: (...,3), b: (N,3) -> (...,N)；先转 int32，避免 int16 平方溢出
	a = a.astype(np.int32)
	b = b.astype(np.int32)
	return ((a[..., None, :] - b) ** 2).sum(-1)


def nearest_palette(rgb: np.ndarray, palette: np.ndarray) -> np.ndarray:
	"""rgb (...,3) -> nearest palette (...,3)"""
	flat = rgb.reshape(-1, 3)
	out = np.empty_like(flat)
	for i in range(0, len(flat), 4096):
		chunk = flat[i:i + 4096]
		idx = rgb_dist(chunk, palette).argmin(1)
		out[i:i + 4096] = palette[idx]
	return out.reshape(rgb.shape)


# ----------------------------
# 网格探测
# ----------------------------

def _pitch_from_projection(proj: np.ndarray, min_p: int = 2, max_p: int = 20) -> float:
	x = proj.astype(np.float32)
	x = x - x.mean()
	if np.max(np.abs(x)) < 1e-6:
		return 0.0
	ac = np.correlate(x, x, mode="full")[len(x) - 1:]
	ac[0] = 0
	lo, hi = min_p, min(max_p, len(ac) - 1)
	if hi <= lo:
		return 0.0
	seg = ac[lo:hi + 1]
	idx = int(seg.argmax()) + lo
	# 抛物线插值
	if 0 < idx < len(ac) - 1:
		y0, y1, y2 = ac[idx - 1], ac[idx], ac[idx + 1]
		den = (y0 - 2 * y1 + y2)
		if abs(den) > 1e-6:
			idx = idx + (0.5 * (y0 - y2) / den)
	return float(idx)


def find_grid(rgb: np.ndarray) -> tuple[float, float]:
	gray = rgb.mean(axis=2).astype(np.float32)
	dx = np.abs(np.diff(gray, axis=1)).sum(axis=0)
	dy = np.abs(np.diff(gray, axis=0)).sum(axis=1)
	return _pitch_from_projection(dx), _pitch_from_projection(dy)


def cmd_probe(args) -> None:
	im = Image.open(args.src).convert("RGB")
	rgb = np.array(im, dtype=np.uint8)
	px, py = find_grid(rgb)
	print(f"size={im.width}x{im.height}")
	if args.known:
		kw, kh = (int(v) for v in args.known.lower().split("x"))
		print(f"known={kw}x{kh}  source/target={im.width / kw:.3f}x{im.height / kh:.3f}")
	print(f"pitch≈({px:.2f}, {py:.2f})  suggested block≈{max(1, round((px + py) / 2))}")


# ----------------------------
# 去背景 / defringe
# ----------------------------

def cutout_flat(rgba: np.ndarray, tol: int = 32) -> np.ndarray:
	"""从边缘 flood fill 掉与边框同色的背景；返回 RGBA。"""
	h, w = rgba.shape[:2]
	out = rgba.copy()
	if out[..., 3].min() < 255:
		return out  # 已有 alpha，直接使用
	border = np.concatenate([out[0, :, :3], out[-1, :, :3], out[:, 0, :3], out[:, -1, :3]], axis=0)
	bg = np.median(border, axis=0)
	close = (rgb_dist(out[..., :3], bg[None, :]) <= tol * tol)
	visited = np.zeros((h, w), dtype=bool)
	q = deque()
	for x in range(w):
		for y in (0, h - 1):
			if close[y, x] and not visited[y, x]:
				visited[y, x] = True
				q.append((x, y))
	for y in range(h):
		for x in (0, w - 1):
			if close[y, x] and not visited[y, x]:
				visited[y, x] = True
				q.append((x, y))
	while q:
		x, y = q.popleft()
		out[y, x, 3] = 0
		for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
			if 0 <= nx < w and 0 <= ny < h and not visited[ny, nx] and close[ny, nx]:
				visited[ny, nx] = True
				q.append((nx, ny))
	return out


def defringe(rgba: np.ndarray, palette: np.ndarray, passes: int = 2) -> np.ndarray:
	"""边缘像素向内部实色靠拢，去掉背景混色。"""
	out = rgba.copy()
	h, w = out.shape[:2]
	for _ in range(passes):
		src = out.copy()
		for y in range(h):
			for x in range(w):
				if src[y, x, 3] == 0:
					continue
				# 只处理靠近透明的边缘像素
				near_bg = False
				neigh = []
				for ny in range(max(0, y - 1), min(h, y + 2)):
					for nx in range(max(0, x - 1), min(w, x + 2)):
						if nx == x and ny == y:
							continue
						if src[ny, nx, 3] == 0:
							near_bg = True
						else:
							neigh.append(src[ny, nx, :3])
				if not near_bg or not neigh:
					continue
				med = np.median(np.array(neigh), axis=0)
				idx = rgb_dist(med[None, :], palette).argmin()
				out[y, x, :3] = palette[idx]
	return out


# ----------------------------
# 目标尺寸采样 / 清理 / 描边
# ----------------------------

def per_cell_sample(rgba: np.ndarray, target_h: int, palette: np.ndarray, method: str = "median") -> np.ndarray:
	h, w = rgba.shape[:2]
	target_w = max(1, round(w * target_h / h))
	out = np.zeros((target_h, target_w, 4), dtype=np.uint8)
	for oy in range(target_h):
		y0 = int(oy * h / target_h)
		y1 = max(y0 + 1, int((oy + 1) * h / target_h))
		for ox in range(target_w):
			x0 = int(ox * w / target_w)
			x1 = max(x0 + 1, int((ox + 1) * w / target_w))
			cell = rgba[y0:y1, x0:x1]
			a = cell[..., 3]
			cov = float((a > 127).mean())
			if cov < 0.5:
				continue
			px = cell[a > 127][:, :3]
			if len(px) == 0:
				continue
			if method == "dominant":
				# 主色：先映射到调色板再投票，避免平均值产生新颜色
				mapped = nearest_palette(px, palette)
				colors, counts = np.unique(mapped, axis=0, return_counts=True)
				out[oy, ox, :3] = colors[counts.argmax()]
			else:
				# median：先取中位色，再吸附到项目色板；比主色平滑
				med = np.median(px, axis=0).round().astype(np.uint8)
				out[oy, ox, :3] = nearest_palette(med[None, :], palette)[0]
			out[oy, ox, 3] = 255
	return out


def crop_alpha(rgba: np.ndarray) -> np.ndarray:
	ys, xs = np.where(rgba[..., 3] > 0)
	if len(xs) == 0:
		return rgba
	return rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def tidy(rgba: np.ndarray, passes: int = 2) -> np.ndarray:
	out = rgba.copy()
	h, w = out.shape[:2]
	for _ in range(passes):
		# 去掉 4 邻域全透明的孤立像素
		for y in range(1, h - 1):
			for x in range(1, w - 1):
				if out[y, x, 3] == 0:
					continue
				neigh = [(ny, nx) for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)) if out[ny, nx, 3] > 0]
				if not neigh:
					out[y, x] = 0
					continue
				# 去掉被同色邻居包围的孤立杂色（1px 噪点/苔藓点）
				cur = tuple(int(v) for v in out[y, x, :3])
				cols = [tuple(int(v) for v in out[ny, nx, :3]) for ny, nx in neigh]
				if cur not in cols:
					uniq, counts = np.unique(np.array(cols, dtype=np.uint8), axis=0, return_counts=True)
					if counts.max() >= 2:
						out[y, x, :3] = uniq[counts.argmax()]
	return out


def add_outline(rgba: np.ndarray, color: np.ndarray, width: int = 1) -> np.ndarray:
	h, w = rgba.shape[:2]
	# 1px padding，保证外轮廓不被裁掉
	padded = np.zeros((h + 2, w + 2, 4), dtype=np.uint8)
	padded[1:-1, 1:-1] = rgba
	mask = padded[..., 3] > 0
	outline = np.zeros_like(mask)
	for _ in range(width):
		d = mask.copy()
		d[1:, :] |= mask[:-1, :]
		d[:-1, :] |= mask[1:, :]
		d[:, 1:] |= mask[:, :-1]
		d[:, :-1] |= mask[:, 1:]
		outline |= d
	outline &= ~mask
	padded[outline, :3] = color
	padded[outline, 3] = 255
	return padded


def cmd_map(args) -> None:
	"""地图后处理：居中裁 16:9 → BOX 缩到目标 → 项目色板 remap。

	地图没有 alpha，不做 cutout/defringe/外轮廓；tidy 默认关闭。
	"""
	if not args.palette:
		raise SystemExit("必须显式 --palette：用 assets/palette_layers.json 里对应的层子集，不要默认全局母板")
	palette = load_palette(args.palette)
	im = Image.open(args.src).convert("RGB")
	w, h = (int(v) for v in args.size.lower().split("x"))
	# 居中裁成目标宽高比
	sw, sh = im.size
	ratio = w / h
	if sw / sh > ratio:
		nw = int(round(sh * ratio))
		im = im.crop(((sw - nw) // 2, 0, (sw + nw) // 2, sh))
	elif sw / sh < ratio:
		nh = int(round(sw / ratio))
		im = im.crop((0, (sh - nh) // 2, sw, (sh + nh) // 2))
	im = im.resize((w, h), Image.Resampling.BOX)
	arr = np.array(im, dtype=np.uint8)
	mapped = nearest_palette(arr, palette)
	out = Image.fromarray(mapped, "RGB")
	out.save(args.dst)
	print(f"{args.dst}  {out.width}x{out.height}  palette={len(palette)}")


def cmd_prop(args) -> None:
	if not args.palette:
		raise SystemExit("必须显式 --palette：道具用 assets/palette_prop_*.gpl 材质子集")
	palette = load_palette(args.palette)
	im = Image.open(args.src).convert("RGBA")
	rgba = np.array(im, dtype=np.uint8)
	rgba = cutout_flat(rgba, tol=args.tolerance)
	rgba = defringe(rgba, palette, passes=2)
	rgba = crop_alpha(rgba)
	if rgba[..., 3].max() == 0:
		raise SystemExit("没有前景像素")
	rgba = per_cell_sample(rgba, args.target_h, palette, method=args.sample)
	rgba = tidy(rgba)
	if args.outline != "none":
		dark = np.array([40, 84, 84], dtype=np.uint8)  # #285454
		# 用色板里最接近的暗色
		dark = palette[rgb_dist(dark[None, :], palette).argmin()]
		rgba = add_outline(rgba, dark)
	out = Image.fromarray(rgba, "RGBA")
	out.save(args.dst)
	semi = int(((rgba[..., 3] > 0) & (rgba[..., 3] < 255)).sum())
	print(f"{args.dst}  {out.width}x{out.height}  semi_alpha={semi}")


def main() -> None:
	ap = argparse.ArgumentParser(description="网格探测 + props 像素化")
	sub = ap.add_subparsers(dest="cmd", required=True)

	p = sub.add_parser("probe", help="打印 scale / pitch / 建议 block")
	p.add_argument("src")
	p.add_argument("--known", help="已知目标尺寸，如 1920x1080")
	p.set_defaults(func=cmd_probe)

	m = sub.add_parser("map", help="地图 BOX 缩放 + 项目色板 remap（无 alpha）")
	m.add_argument("src")
	m.add_argument("dst")
	m.add_argument("--size", default="1920x1080")
	m.add_argument("--palette", default=DEFAULT_PALETTE)
	m.set_defaults(func=cmd_map)

	q = sub.add_parser("prop", help="props 去背/主色/硬 alpha/外轮廓/色板 remap")
	q.add_argument("src")
	q.add_argument("dst")
	q.add_argument("--target-h", type=int, required=True)
	q.add_argument("--palette", default=DEFAULT_PALETTE)
	q.add_argument("--tolerance", type=int, default=32)
	q.add_argument("--outline", default="auto", choices=["auto", "none"])
	q.add_argument("--sample", default="median", choices=["median", "dominant"])
	q.set_defaults(func=cmd_prop)

	args = ap.parse_args()
	args.func(args)


if __name__ == "__main__":
	main()
