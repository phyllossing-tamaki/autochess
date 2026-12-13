#!/usr/bin/env python3
"""Bake pixelfx-godot effects into sprite sheets for this project.

We do NOT vendor the pixelfx addon: we run its headless CLI (Godot 4.5+ works)
and copy the baked PNG + JSON + SpriteFrames .res into our own assets tree.

    # 1) clone once (outside the repo)
    git clone --depth 1 https://github.com/winkidney/pixelfx-godot %TEMP%/pixelfx-godot

    # 2) bake some effects
    python tools/art/bake_pixelfx.py --src %TEMP%/pixelfx-godot ^
        --out docs/_local/pixelfx ^
        projectiles/arrow projectiles/magic-missile impacts/hit-spark

    # 3) list what is available
    python tools/art/bake_pixelfx.py --src %TEMP%/pixelfx-godot --list projectiles

Outputs per effect ($out/<category>/<name>.png|.json|.res):
  .png   sprite sheet (RGBA, "combined" light baked into colour)
  .json  frames/durations + pixelfx meta (fps, loop, pivot, act timing)
  .res   Godot SpriteFrames, drop straight into AnimatedSprite2D.sprite_frames

License: MIT (Copyright (c) 2026 Patch, Hugo Duprez). Keep NOTICE.md when a
baked asset ships; moves/* (full-body acts) are not used because our characters
come from Rika at 64px.
"""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path

DEFAULT_GODOT = r"tools\godot\Godot_v4.5.1-stable_win64_console.exe"


def run_cli(godot: Path, project: Path, args: list[str]) -> None:
	cmd = [
		str(godot),
		"--headless",
		"--no-header",
		"--path",
		str(project),
		"-s",
		"res://tools/cli.gd",
		"--",
		*args,
	]
	print("+ " + " ".join(cmd))
	subprocess.run(cmd, check=True)


def main() -> int:
	ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	ap.add_argument("ids", nargs="*", help='effect ids, e.g. projectiles/arrow (category wildcard allowed)')
	ap.add_argument("--src", required=True, help="pixelfx-godot checkout root")
	ap.add_argument("--out", default=r"docs\_local\pixelfx", help="output dir (default: docs/_local/pixelfx)")
	ap.add_argument("--godot", default=DEFAULT_GODOT, help="Godot console binary")
	ap.add_argument("--list", nargs="*", metavar="WORDS", help="list effects instead of baking")
	ap.add_argument("--keep-json", action="store_true", default=True)
	args = ap.parse_args()

	src = Path(args.src)
	project = src / "godot"
	godot = Path(args.godot)
	if not project.exists():
		print(f"not a pixelfx-godot checkout: {src}")
		return 2
	if not godot.exists():
		print(f"godot binary not found: {godot}")
		return 2

	if args.list is not None:
		run_cli(godot, project, ["list", *args.list])
		return 0

	if not args.ids:
		ap.print_help()
		return 2

	run_cli(godot, project, ["sheets", *args.ids, "--spriteframes"])

	records = project / "records" / "sheets"
	out_root = Path(args.out)
	copied = 0
	for effect_id in args.ids:
		if "/" not in effect_id:
			continue  # category/pattern: figures out files below
		cat, name = effect_id.split("/", 1)
		src_dir = records / cat
		dst_dir = out_root / cat
		dst_dir.mkdir(parents=True, exist_ok=True)
		for ext in (".png", ".json", ".res"):
			f = src_dir / f"{name}{ext}"
			if f.exists():
				shutil.copy2(f, dst_dir / f.name)
				copied += 1
	print(f"copied {copied} files -> {out_root}")
	if copied == 0:
		print("nothing copied; check ids or look in " + str(records))
	return 0


if __name__ == "__main__":
	sys.exit(main())
