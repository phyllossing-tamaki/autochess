#!/usr/bin/env python3
"""补两套道具 sprite：木长椅、木桶木箱组（替换右侧糊成一团的 3D 道具堆）。"""
from __future__ import annotations
import subprocess, sys, time
from pathlib import Path
ROOT = Path(__file__).resolve().parents[4]
HERE = Path(__file__).resolve().parent
OUT = HERE / "ai_candidates"
STRUCT = OUT / "structure_flatgray.png"
COMMON = (
    "pixel art game prop sprite, ONE single object isolated in the center on a flat solid uniform plain pale neutral background, "
    "no scene, no landscape, no horizon, no ground, no floor tile, no grass base, no cast shadow, no other objects, no buildings, no characters, no text, no UI, no frame, no border. "
    "straight-on side view, full object completely visible with generous margin around it, centered. "
    "hand-pixeled crisp hard-edged pixel clusters, clean silhouette, no black outline, no anti-aliasing, flat color-block shading with 4-6 tones per material, "
    "soft spring morning light from upper left, cozy shallow-layer ruin garden style, rich natural spring palette, chunky readable pixel clusters. Subject: "
)
SUBJECTS = {
    "sprite_bench": "one charming sturdy wooden garden bench seen in slight three-quarter front view, warm brown wood slats with visible plank gaps and dark iron corner brackets, worn moss patches on one leg, two armrests, clean readable silhouette, full bench visible.",
    "sprite_barrel_crate": "one cozy little storage group: a plump wooden barrel with two dark iron hoops standing beside one square wooden crate with plank slats, a tiny green vine draped over the crate, warm brown wood tones, clean readable silhouette, all objects fully visible.",
}
PALETTE = ["#4f5b38", "#387549", "#419459", "#87aa53", "#39615d", "#ede6d2", "#facb68", "#715a54", "#8d7c69", "#b9a47b", "#c9884b", "#b3633e"]
procs = []
for name, subject in SUBJECTS.items():
    cmd = [sys.executable, str(ROOT / "tools/rika/rika_client.py"), "map", "--structure", str(STRUCT),
           "--prompt", COMMON + subject, "--style", "Retro", "--bg", "Flat", "--out", str(OUT), "--prefix", name,
           "--color", *PALETTE]
    log = open(OUT / f"{name}.log", "w", encoding="utf-8")
    p = subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT, cwd=str(ROOT))
    procs.append((name, p, log)); print("started", name, flush=True); time.sleep(2)
fail = 0
for name, p, log in procs:
    rc = p.wait(); log.close(); print("done", name, rc, flush=True)
    if rc != 0: fail += 1
raise SystemExit(1 if fail else 0)
