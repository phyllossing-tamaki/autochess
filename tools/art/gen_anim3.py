# -*- coding: utf-8 -*-
"""3 个角色的 Rika→ASF 动画：骑士攻击 / 游侠射击 / 法师施法。

用已有的 128 画布静帧做 reference，走 ASF 的 `route_media.py video --route rika`。
每段 16 帧 = 6 积分。

用法：python tools/art/gen_anim3.py
"""

from __future__ import annotations

import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ASF = r"C:\Users\phyll\AppData\Local\Temp\opencode\asf"
ROUTE = os.path.join(ASF, "skills", "generate2dmedia", "scripts", "route_media.py")
SRC = os.path.join(ROOT, "docs", "_local", "units64")
OUT = os.path.join(ROOT, "docs", "_local", "anim3")

# (name, prompt)
JOBS = [
    ("knight", "attack swing with the short sword, shield raised, step forward and recover, "
               "body weight shifts, cape follows, no camera move, no background change"),
    ("ranger", "draw the bow, aim and release an arrow, cloak and hood sway with the motion, "
               "no camera move, no background change"),
    ("mage", "cast a spell, raise the staff, the orb pulses brighter, robe and sleeves move, "
             "no camera move, no background change"),
]


def load_key() -> str:
    key = os.environ.get("RIKA_API_KEY", "").strip()
    if key:
        return key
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
        prompt_file = os.path.join(OUT, f"{name}_prompt.txt")
        open(prompt_file, "w", encoding="utf-8").write(prompt + "\n")
        cmd = [
            sys.executable, ROUTE, "video",
            "--prompt-file", prompt_file,
            "--reference", os.path.join(SRC, f"{name}_0.png"),
            "--duration", "6", "--resolution", "720p",
            "--out-dir", out_dir, "--route", "rika",
            "--provider-option", "output_frames=16",
            "--project-dir", ASF,
        ]
        print(f"--- {name}", flush=True)
        r = subprocess.run(cmd, env=env)
        print(f"    exit {r.returncode}", flush=True)


if __name__ == "__main__":
    main()
