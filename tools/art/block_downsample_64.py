# -*- coding: utf-8 -*-
"""Rika 128 角色 → 64 画布，块级精确 2× 降采样（不放大、不丢轮廓）。

适用于 Rika 的 128 输出：模型内部是 ~64 art 网格放大 2×，所以逐 2×2 块取
多数色再降采样是「整数、块级精确」的，不会像普通双线性压缩那样把色块压碎。

流程：
1. 四角取背景色，颜色距离抠底 → alpha。
2. 每 2×2 块按出现的颜色多数投票（majority vote），输出 1px art。
3. 裁内容，放到 64×64 画布，脚底对齐 `--foot`（默认 60）。
4. 可选：共享色板映射 + 清孤立点（默认 24 色）。

用法：
    python tools/art/block_downsample_64.py in128.png out64.png
    python tools/art/block_downsample_64.py in128.png out64.png --colors 0 --foot 60
"""

from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
from PIL import Image

try:
	import make_unit_64 as M
except ImportError:  # pragma: no cover
	M = None


def _bg_color(a: np.ndarray) -> np.ndarray:
	corners = np.array([a[0, 0], a[0, -1], a[-1, 0], a[-1, -1]])
	return np.median(corners, axis=0).astype(np.int16)


def block_alpha(a: np.ndarray, bg: np.ndarray, tol: int) -> np.ndarray:
	dist = np.abs(a.astype(np.int16) - bg).max(axis=2)
	return dist > tol


def downsample_blocks(a: np.ndarray, alpha: np.ndarray) -> Image.Image:
	"""128 → 64：每 2×2 块取多数色；alpha 用块内多数。"""
	h, w, _ = a.shape
	bh, bw = h // 2, w // 2
	blocks = a[: bh * 2, : bw * 2].reshape(bh, 2, bw, 2, 3)
	blocks = blocks.transpose(0, 2, 1, 3, 4).reshape(bh, bw, 4, 3)
	amask = alpha[: bh * 2, : bw * 2].reshape(bh, 2, bw, 2)
	amask = amask.transpose(0, 2, 1, 3).reshape(bh, bw, 4)

	out = np.zeros((bh, bw, 4), np.uint8)
	flat = out.reshape(-1, 4)
	for i in range(bh * bw):
		y, x = divmod(i, bw)
		msk = amask[y, x]
		if not msk.any():
			continue
		cols = blocks[y, x][msk]
		vals, counts = np.unique(cols, axis=0, return_counts=True)
		flat[i, :3] = vals[counts.argmax()]
		flat[i, 3] = 255
	return Image.fromarray(out, "RGBA")


def place(im: Image.Image, canvas: int, foot: int) -> Image.Image:
	a = np.asarray(im)
	ys, xs = np.where(a[..., 3] > 0)
	if len(xs) == 0:
		return Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
	crop = im.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
	w, h = crop.size
	if h > foot:
		scale = foot / h
		crop = crop.resize((max(1, round(w * scale)), foot), Image.Resampling.NEAREST)
		w, h = crop.size
	out = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
	out.alpha_composite(crop, ((canvas - w) // 2, foot - h))
	return out


def run(src: Path, dst: Path, colors: int, foot: int, canvas: int, tol: int) -> dict:
	im = Image.open(src).convert("RGB")
	a = np.asarray(im)
	bg = _bg_color(a)
	alpha = block_alpha(a, bg, tol)
	src_bbox_ys, src_bbox_xs = np.where(alpha)
	content_before = (int(src_bbox_xs.max() - src_bbox_xs.min() + 1), int(src_bbox_ys.max() - src_bbox_ys.min() + 1))

	cut = Image.fromarray(np.dstack([a, alpha.astype(np.uint8) * 255]), "RGBA")
	small = downsample_blocks(a, alpha)
	placed = place(small, canvas, foot)

	if colors > 0 and M is not None:
		pal = M.build_palette([placed], colors)
		placed = M.clean_isolated(M.map_palette(placed, pal))

	dst.parent.mkdir(parents=True, exist_ok=True)
	placed.save(dst)

	out = np.asarray(placed)
	m = out[..., 3] > 0
	ys, xs = np.where(m)
	stats = {
		"src": str(src),
		"dst": str(dst),
		"src_content": content_before,
		"dst_content": (int(xs.max() - xs.min() + 1), int(ys.max() - ys.min() + 1)),
		"colors": int(len(np.unique(out[..., :3][m], axis=0))) if m.any() else 0,
	}
	return stats


def main() -> None:
	ap = argparse.ArgumentParser(description="Rika 128 → 64 块级精确降采样")
	ap.add_argument("src", help="输入 128×128 PNG（纯色背景）")
	ap.add_argument("dst", help="输出 64×64 PNG")
	ap.add_argument("--colors", type=int, default=24, help="目标色数，0 = 不清理")
	ap.add_argument("--foot", type=int, default=60, help="脚底 y（默认 60）")
	ap.add_argument("--canvas", type=int, default=64, help="画布边长（默认 64）")
	ap.add_argument("--tol", type=int, default=20, help="抠底颜色距离阈值")
	args = ap.parse_args()
	stats = run(Path(args.src), Path(args.dst), args.colors, args.foot, args.canvas, args.tol)
	for k, v in stats.items():
		print(f"{k}: {v}")


if __name__ == "__main__":
	main()
