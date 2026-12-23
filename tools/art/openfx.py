#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""OpenFX（外部像素 UI / 动效参考工具）本地拉取与启动。

OpenFX 是浏览器端静态站点，不进入本项目运行时依赖；源码放在
docs/_local/external/OpenFX（已被 .gitignore 忽略），按固定 commit 拉取。

用法：
    python tools/art/openfx.py fetch
    python tools/art/openfx.py serve [--port 5230]
    python tools/art/openfx.py path
"""
from __future__ import annotations

import argparse
import functools
import http.server
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TARGET = ROOT / "docs" / "_local" / "external" / "OpenFX"
REPO = "https://github.com/selimagirel/OpenFX.git"
# 2026-12-23 核对：108 presets / 7 collections，代码 MIT，Onyx 美术不在 MIT 授权内。
COMMIT = "cff0db2353d76c956b6a6bf79274ae3bb2cbcfc2"


def _git(*args: str, cwd: Path | None = None) -> None:
    subprocess.run(["git", *args], cwd=str(cwd) if cwd else None, check=True)


def fetch() -> Path:
    if not TARGET.exists():
        TARGET.parent.mkdir(parents=True, exist_ok=True)
        _git("clone", "--no-checkout", REPO, str(TARGET))

    if not (TARGET / ".git").exists():
        raise SystemExit(f"目标目录不是 git 仓库：{TARGET}")

    if not _has_commit():
        subprocess.run(["git", "fetch", "origin", COMMIT], cwd=str(TARGET), check=False)
    if not _has_commit():
        _git("fetch", "origin", cwd=TARGET)
    if not _has_commit():
        raise SystemExit(f"无法获取 OpenFX commit {COMMIT}")
    _git("checkout", "--detach", COMMIT, cwd=TARGET)
    if not (TARGET / "index.html").is_file():
        raise SystemExit(f"OpenFX 源码不完整：缺少 {TARGET / 'index.html'}")
    print(f"OpenFX {COMMIT[:7]} 已就绪：{TARGET}")
    print("启动：python tools/art/openfx.py serve")
    return TARGET


def _has_commit() -> bool:
    if not (TARGET / ".git").exists():
        return False
    r = subprocess.run(
        ["git", "cat-file", "-e", f"{COMMIT}^{{commit}}"],
        cwd=str(TARGET),
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    return r.returncode == 0


def serve(port: int) -> None:
    if not (TARGET / "index.html").is_file():
        raise SystemExit("尚未拉取 OpenFX；先运行：python tools/art/openfx.py fetch")
    handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=str(TARGET))
    httpd = http.server.ThreadingHTTPServer(("127.0.0.1", port), handler)
    print(f"OpenFX: http://127.0.0.1:{port}/  (Ctrl+C 停止)")
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        print("\n已停止")


def main() -> None:
    ap = argparse.ArgumentParser(description="OpenFX local fetch/serve helper")
    ap.add_argument("cmd", choices=["fetch", "serve", "path"])
    ap.add_argument("--port", type=int, default=5230)
    args = ap.parse_args()
    if args.cmd == "fetch":
        fetch()
    elif args.cmd == "serve":
        serve(args.port)
    else:
        print(TARGET)


if __name__ == "__main__":
    main()
