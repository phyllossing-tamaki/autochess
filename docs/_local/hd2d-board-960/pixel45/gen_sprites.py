#!/usr/bin/env python3
"""v4：Rika 生成 5 个新 2.5D 植被母版（打破 v3 镜像重复 + 连通常春藤幕）。"""
from __future__ import annotations
import subprocess, sys, time
from pathlib import Path
ROOT = Path(__file__).resolve().parents[4]
HERE = Path(__file__).resolve().parent
OUT = HERE / "ai_candidates"
STRUCT = OUT / "structure_flatgray.png"
COMMON = (
    "pixel art game prop sprite, ONE single object isolated in the center on a flat solid uniform plain pale neutral background, "
    "no scene, no landscape, no horizon, no ground, no floor tile, no grass base, no cast shadow, no other plants, no buildings, no characters, no text, no UI, no frame, no border. "
    "straight-on side view, full object completely visible with generous margin around it, centered. "
    "hand-pixeled crisp hard-edged pixel clusters, clean silhouette, no black outline, no anti-aliasing, flat color-block shading with 4-6 tones per material, "
    "soft spring morning light from upper left, cozy shallow-layer ruin garden style, rich natural spring palette, chunky readable pixel clusters (not tiny noise). Subject: "
)
SUBJECTS = {
    "sprite_tree_round_b": "one lush round-leaf courtyard tree different from a perfect ball: a tall irregular oval leaning canopy with two visible fork branches and a sturdy warm brown trunk with roots, layered emerald olive and yellow-green leaf clumps, a few pale gold and white blossoms, one side of the canopy slightly higher, sunlit yellow-green clusters upper left, deep teal-green shadow clusters lower right, full tree from roots to top.",
    "sprite_conifer_b": "one tall slender elegant cypress-pine tree with an asymmetric silhouette, slightly curved slim brown trunk, layered drooping boughs of blue-green and deep emerald needles, lighter yellow-green tips on upper left and deep teal shadow clusters on lower right, a few small warm brown cones, full tree from base to tip.",
    "sprite_hedge_b": "one long low clipped garden hedge section, wider than tall with rounded dome ends, dense overlapping emerald olive and yellow-green leaves, no flowers, no trunk visible, sunlit yellow-green leaves on upper left, deep teal-green shadowed leaves on lower right, slightly uneven organic top edge, full hedge only.",
    "sprite_bush_flower_b": "one irregular mounded flowering shrub with a slightly kidney-shaped silhouette, dense emerald olive and yellow-green leaves, many small white pale pink and warm gold spring blossoms, sunlit leaves upper left and deep green shadow lower right, no trunk, full shrub only.",
    "sprite_ivy_b": "one dense cascading curtain of hanging ivy, a single connected leafy vine mass: three or four thick winding stems tightly covered with overlapping heart-shaped emerald and olive leaves, trailing downward together as a lush connected cascade, no loose detached leaves far from the vines, a few tiny pale gold buds, sunlit lighter leaves on upper left, deep green shaded leaves lower right.",
}
PALETTE = ["#4f5b38", "#387549", "#419459", "#699e49", "#87aa53", "#5da75d", "#39615d", "#285454", "#ede6d2", "#f2cbc7", "#facb68", "#715a54", "#8d7c69"]
procs = []
for name, subject in SUBJECTS.items():
    cmd = [sys.executable, str(ROOT / "tools/rika/rika_client.py"), "map", "--structure", str(STRUCT),
           "--prompt", COMMON + subject, "--style", "Retro", "--bg", "Flat", "--out", str(OUT),
           "--prefix", name, "--color", *PALETTE]
    log = open(OUT / f"{name}.log", "w", encoding="utf-8")
    p = subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT, cwd=str(ROOT))
    procs.append((name, p, log))
    print("started", name, p.pid, flush=True)
    time.sleep(2.0)
fail = 0
for name, p, log in procs:
    rc = p.wait(); log.close(); print("done", name, rc, flush=True)
    if rc != 0: fail += 1
raise SystemExit(1 if fail else 0)
