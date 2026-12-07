# -*- coding: utf-8 -*-
"""补跑游侠/法师的待机动画（骑士已在 anim3b）。首尾同帧，16 帧。"""

from __future__ import annotations

from pathlib import Path
import os
import subprocess
import sys

ROOT = str(Path(__file__).resolve().parents[2])
ASF = r"C:\Users\phyll\AppData\Local\Temp\opencode\asf"
ROUTE = os.path.join(ASF, "skills", "generate2dmedia", "scripts", "route_media.py")
SRC = os.path.join(ROOT, "docs", "_local", "units64")
OUT = os.path.join(ROOT, "docs", "_local", "anim3b")

JOBS = [
    ("ranger", "idle breathing loop, subtle body sway, cloak and hood move slightly, "
               "bow held steady in the left hand, feet planted, no camera move, no background change, "
               "keep the same colors, silhouette and pixel grid"),
    ("mage", "idle breathing loop, robe sways gently, staff held steady, the orb pulses softly, "
             "feet planted, no camera move, no background change, "
             "keep the same colors, silhouette and pixel grid"),
]


def load_key() -> str:
    for line in open(os.path.join(ROOT, ".env"), encoding="utf-8"):
        if line.strip().startswith("RIKA_API_KEY="):
            return line.split("=", 1)[1].strip().strip('"').strip("'")
    raise SystemExit("no RIKA_API_KEY")


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    env = dict(os.environ, RIKA_API_KEY=load_key(), PYTHONIOENCODING="utf-8")
    for name, prompt in JOBS:
        out_dir = os.path.join(OUT, name)
        if os.path.isdir(out_dir):
            print(f"skip {name}", flush=True)
            continue
        pf = os.path.join(OUT, f"{name}_prompt.txt")
        open(pf, "w", encoding="utf-8").write(prompt + "\n")
        ref = os.path.join(SRC, f"{name}_0.png")
        cmd = [sys.executable, ROUTE, "video", "--prompt-file", pf,
               "--reference", ref, "--last-frame", ref,
               "--duration", "6", "--resolution", "720p", "--out-dir", out_dir,
               "--route", "rika", "--provider-option", "output_frames=16",
               "--project-dir", ASF]
        print(f"--- {name}", flush=True)
        r = subprocess.run(cmd, env=env)
        print(f"    exit {r.returncode}", flush=True)


if __name__ == "__main__":
    main()
