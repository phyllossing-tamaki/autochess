#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把模拟器「角色羁绊表」下载的 roster_patch.json 应用到 data/*.json。

用法：
    python tools/sim/apply_roster_patch.py roster_patch.json
或（推荐）直接运行 edit_server.py 在页面里点「保存到 data/」。

应用后会写回 data/characters.json / data/synergies.json（以及 effects.json 的 desc_zh 文本），
并自动调用 build_project_data.py 重新生成 data_project.js。
"""
from __future__ import annotations

import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from edit_server import apply_patch  # noqa: E402


def main() -> None:
    if len(sys.argv) < 2:
        print("用法: python tools/sim/apply_roster_patch.py <roster_patch.json>")
        sys.exit(2)
    path = sys.argv[1]
    with open(path, "r", encoding="utf-8") as f:
        patch = json.load(f)
    if hasattr(sys.stdout, "reconfigure"):
        try:
            sys.stdout.reconfigure(encoding="utf-8")
        except Exception:
            pass
    res = apply_patch(patch)
    print("已应用：角色 %d / 羁绊 %d / effects 文本 %s" % (
        res["changed_characters"], res["changed_synergies"], res["effects_changed"]))
    for line in res.get("build_log", []):
        print(" ", line)


if __name__ == "__main__":
    main()
