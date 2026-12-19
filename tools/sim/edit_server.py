#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""角色羁绊表编辑器的本地保存服务（无第三方依赖）。

用法：
    python tools/sim/edit_server.py
    # 浏览器打开 http://127.0.0.1:8765/?data=project

功能：
- 提供 tools/sim 静态文件（模拟器）与 POST /api/save_roster；
- 前端「角色羁绊表」抽屉点「保存到 data/」时，把角色改名/改种族/改职业与
  起源/职业档位（人数、效果文本）写回 data/characters.json、data/synergies.json，
  并顺带同步 effects.json 中对应 effect_id 的 desc_zh 文本；
- 保存后自动运行 tools/sim/build_project_data.py 重新生成 data_project.js。

注意：直接改本地 data/*.json；飞书表不会自动同步（需要时再走回写脚本/手动同步）。
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
import urllib.parse
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
DATA = os.path.join(ROOT, "data")
PORT = int(os.environ.get("SIM_EDITOR_PORT", "8765"))


def _load(name: str):
    with open(os.path.join(DATA, name), "r", encoding="utf-8") as f:
        return json.load(f)


def _save(name: str, rows) -> None:
    with open(os.path.join(DATA, name), "w", encoding="utf-8", newline="\n") as f:
        json.dump(rows, f, ensure_ascii=False, indent="\t")
        f.write("\n")


def apply_patch(patch: dict) -> dict:
    """应用前端补丁：{characters:[{id,name_zh,race,class}], synergies:[{name,category,tiers,effects}]}。"""
    chars = _load("characters.json")
    by_id = {c.get("id"): c for c in chars}
    changed_chars = 0
    for item in patch.get("characters", []) or []:
        cid = str(item.get("id", ""))
        row = by_id.get(cid)
        if row is None:
            continue
        changed = False
        name = str(item.get("name_zh", "")).strip()
        if name and name != str(row.get("name_zh", "")):
            row["name_zh"] = name
            changed = True
        race = str(item.get("race", "")).strip()
        if race and race != str(row.get("race", "")):
            row["race"] = race
            changed = True
        cls = str(item.get("class", "")).strip()
        if cls and cls != str(row.get("class", "")):
            row["class"] = cls
            changed = True
        if changed:
            changed_chars += 1
            row["note"] = "占位（面板角色羁绊表 手动调整）"
    if changed_chars:
        _save("characters.json", chars)

    syn_rows = _load("synergies.json")
    effects = _load("effects.json")
    eff_by_id = {e.get("id"): e for e in effects}
    syn_by_key = {(str(s.get("name_zh", "")).strip(), str(s.get("category", "")).strip()): s for s in syn_rows}
    changed_syn = 0
    effects_changed = False
    for item in patch.get("synergies", []) or []:
        name = str(item.get("name", "")).strip()
        category = str(item.get("category", "")).strip()
        row = syn_by_key.get((name, category))
        if row is None:
            continue
        tiers = item.get("tiers", []) or []
        texts = item.get("effects", []) or []
        before = json.dumps(row, ensure_ascii=False, sort_keys=True)
        for i in range(1, 6):
            idx = i - 1
            cnt = tiers[idx] if idx < len(tiers) else 0
            try:
                cnt = int(cnt)
            except (TypeError, ValueError):
                cnt = 0
            if cnt > 0:
                text = str(texts[idx]) if idx < len(texts) else ""
                row["tier%d_count" % i] = cnt
                row["tier%d_effect" % i] = text
                eid = str(row.get("tier%d_effect_id" % i, "") or "")
                if eid and eid in eff_by_id:
                    if text and eff_by_id[eid].get("desc_zh") != text:
                        eff_by_id[eid]["desc_zh"] = text
                        effects_changed = True
            else:
                row["tier%d_count" % i] = ""
                row["tier%d_effect" % i] = ""
                row["tier%d_effect_id" % i] = ""
        if json.dumps(row, ensure_ascii=False, sort_keys=True) != before:
            changed_syn += 1
    if changed_syn:
        _save("synergies.json", syn_rows)
    if effects_changed:
        _save("effects.json", effects)

    # 重新生成 data_project.js（模拟器使用）
    build_log = ""
    if changed_chars or changed_syn or effects_changed:
        py = sys.executable
        proc = subprocess.run(
            [py, os.path.join(HERE, "build_project_data.py")],
            cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace",
        )
        build_log = (proc.stdout or "") + (proc.stderr or "")
        if proc.returncode != 0:
            raise RuntimeError("build_project_data.py 失败：" + build_log[-500:])
    return {
        "ok": True,
        "changed_characters": changed_chars,
        "changed_synergies": changed_syn,
        "effects_changed": effects_changed,
        "build_log": build_log.splitlines()[:4],
    }


class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=HERE, **kwargs)

    def end_headers(self) -> None:
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def _json(self, code: int, obj: dict) -> None:
        body = json.dumps(obj, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self) -> None:
        path = urllib.parse.urlparse(self.path).path
        if path == "/api/ping":
            self._json(200, {"ok": True})
            return
        if path == "/":
            query = urllib.parse.urlparse(self.path).query
            location = "/index.html" + ("?" + query if query else "?data=project")
            self.send_response(302)
            self.send_header("Location", location)
            self.end_headers()
            return
        super().do_GET()

    def do_POST(self) -> None:
        if urllib.parse.urlparse(self.path).path != "/api/save_roster":
            self.send_error(404, "not found")
            return
        try:
            length = int(self.headers.get("Content-Length", "0"))
            raw = self.rfile.read(length).decode("utf-8")
            patch = json.loads(raw or "{}")
            result = apply_patch(patch)
        except Exception as exc:  # noqa: BLE001
            self._json(500, {"ok": False, "error": str(exc)})
            return
        self._json(200, result)

    def log_message(self, fmt: str, *args) -> None:
        sys.stderr.write("[edit_server] " + fmt % args + "\n")


def main() -> None:
    port = PORT
    if len(sys.argv) > 1 and sys.argv[1].isdigit():
        port = int(sys.argv[1])
    if hasattr(sys.stdout, "reconfigure"):
        try:
            sys.stdout.reconfigure(encoding="utf-8")
        except Exception:
            pass
    srv = ThreadingHTTPServer(("127.0.0.1", port), Handler)
    print(f"[edit_server] serving {HERE}")
    print(f"[edit_server] 打开: http://127.0.0.1:{port}/?data=project")
    print("[edit_server] Ctrl+C 结束；保存会写回 data/*.json 并重生成 data_project.js")
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        print("\n[edit_server] stopped")
    finally:
        srv.server_close()


if __name__ == "__main__":
    main()
