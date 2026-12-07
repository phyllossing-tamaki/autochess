# -*- coding: utf-8 -*-
"""对现有全部场景跑 ASF hibit_plate（960x540 / 24 色），用于横向对比。"""

from __future__ import annotations

from pathlib import Path
import json
import os
import subprocess
import sys

ROOT = str(Path(__file__).resolve().parents[2])
ASF = r"C:\Users\phyll\AppData\Local\Temp\opencode\asf"
SCRIPT = os.path.join(ASF, "skills", "generate2dmap", "scripts", "hibit_plate.py")
MAPS = ["a2_07h", "a2_12", "a2_14_checkpoint", "a2_15_quarry", "a2_16_fungal"]
OUT = os.path.join(ROOT, "docs", "_local", "map_ab")


def main() -> None:
    for name in MAPS:
        src = os.path.join(ROOT, "assets", "sprites", "maps", name, "bg_sharp.png")
        dst = os.path.join(OUT, f"asf960_{name}")
        if os.path.isdir(dst):
            print(f"skip {name}", flush=True)
            continue
        cmd = [
            sys.executable, SCRIPT, "plate",
            "--input", src, "--output-dir", dst,
            "--size", "960x540", "--colors", "24", "--preview-scale", "2",
        ]
        print(f"--- {name}", flush=True)
        r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
        print((r.stdout or "").strip()[-400:], flush=True)
        if r.returncode != 0:
            print((r.stderr or "").strip()[-400:], flush=True)


if __name__ == "__main__":
    main()
