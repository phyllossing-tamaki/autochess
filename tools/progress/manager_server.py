#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""子会话管理面板（本地服务）。

用法：
    python tools/progress/manager_server.py
    # 浏览器打开 http://127.0.0.1:8787/

功能：
- 读取 docs/progress/sessions.json（自主管理的子会话清单：命名/作用/目前任务/优先级/队列/备注）
- 通过本机 OpenCode HTTP API（~/.config/opencode/service.json 凭据，仅服务端使用）读取：
  会话状态（运行中/空闲/成功/失败）、标题、时间、token、最后一条助手回复；
- 在面板上操作：
  * 修改会话命名/作用/目前任务/优先级/队列/备注（可同步重命名 OpenCode 会话标题）
  * 给子会话发送消息/安排任务（POST /api/session/{id}/prompt）
  * 中断子会话（POST /api/session/{id}/interrupt）
  * 新建独立子会话（POST /api/session +可选首条指令）
  * 纳管项目内其他会话 / 从清单移除

安全：只监听 127.0.0.1；OpenCode 密码只在服务端读取，绝不下发给浏览器。
"""
from __future__ import annotations

import argparse
import base64
import csv
import io
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
REGISTRY_PATH = ROOT / "docs" / "progress" / "sessions.json"
HTML_PATH = HERE / "manager.html"
DEFAULT_PORT = int(os.environ.get("OPENCODE_MANAGER_PORT", "8787"))
PROJECT_DIR = str(ROOT).replace("\\", "/")


def _norm_dir(d: str | None) -> str:
    return str(d or "").replace("\\", "/").rstrip("/").lower()


PROJECT_NORM = _norm_dir(PROJECT_DIR)


# --------------------------------------------------------------------------- registry
def load_registry() -> dict:
    if not REGISTRY_PATH.exists():
        return {"version": 1, "project_dir": PROJECT_DIR, "root_session_id": "", "sessions": []}
    try:
        data = json.loads(REGISTRY_PATH.read_text(encoding="utf-8"))
    except Exception:
        data = {}
    data.setdefault("version", 1)
    data.setdefault("project_dir", PROJECT_DIR)
    data.setdefault("root_session_id", "")
    data.setdefault("sessions", [])
    return data


def save_registry(data: dict) -> None:
    REGISTRY_PATH.parent.mkdir(parents=True, exist_ok=True)
    tmp = REGISTRY_PATH.with_suffix(".json.tmp")
    tmp.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    os.replace(tmp, REGISTRY_PATH)


def find_session(reg: dict, sid: str) -> dict | None:
    for s in reg.get("sessions", []):
        if s.get("session_id") == sid:
            return s
    return None


def _clean_list(v) -> list[str]:
    if isinstance(v, list):
        items = [str(x).strip() for x in v]
    else:
        items = [x.strip() for x in str(v or "").splitlines()]
    return [x for x in items if x][:40]


# --------------------------------------------------------------------------- OpenCode upstream
class Upstream:
    def __init__(self) -> None:
        self.base: str | None = None
        self.auth: str | None = None
        self.error: str = ""

    def _load_auth(self) -> str | None:
        p = Path(os.path.expanduser("~")) / ".config" / "opencode" / "service.json"
        if not p.exists():
            return None
        try:
            svc = json.loads(p.read_text(encoding="utf-8"))
            pw = str(svc.get("password") or "").strip()
            if not pw:
                return None
            token = base64.b64encode(("opencode:" + pw).encode("utf-8")).decode("ascii")
            return "Basic " + token
        except Exception:
            return None

    def _probe(self, base: str) -> bool:
        url = base.rstrip("/") + "/api/session/active"
        req = urllib.request.Request(url, headers=self._headers())
        try:
            with urllib.request.urlopen(req, timeout=2.0) as r:
                if r.status == 200:
                    self.base = base.rstrip("/")
                    return True
        except Exception:
            return False
        return False

    def _headers(self) -> dict:
        h = {"Accept": "application/json"}
        if self.auth:
            h["Authorization"] = self.auth
        return h

    def _candidate_bases(self) -> list[str]:
        out: list[str] = []
        env = os.environ.get("OPENCODE_MANAGER_UPSTREAM", "").strip()
        if env:
            out.append(env)
        out.extend(["http://127.0.0.1:28894"])
        # 扫描本机 opencode-cli 的服务端口（Rune 桌面 / CLI 的端口可能变化）
        try:
            tl = subprocess.run(
                ["tasklist", "/FO", "CSV", "/NH"], capture_output=True, text=True,
                encoding="mbcs", errors="replace", timeout=5,
            ).stdout
            pids = set()
            for row in csv.reader(io.StringIO(tl)):
                if len(row) >= 2 and "opencode" in row[0].lower():
                    try:
                        pids.add(int(row[1]))
                    except ValueError:
                        pass
            if pids:
                ns = subprocess.run(
                    ["netstat", "-ano", "-p", "tcp"], capture_output=True, text=True,
                    encoding="mbcs", errors="replace", timeout=5,
                ).stdout
                for line in ns.splitlines():
                    parts = line.split()
                    if len(parts) < 5 or parts[0].upper() != "TCP":
                        continue
                    if parts[3].upper() != "LISTENING":
                        continue
                    if not parts[1].startswith("127.0.0.1:"):
                        continue
                    try:
                        pid = int(parts[4])
                    except ValueError:
                        continue
                    if pid not in pids:
                        continue
                    port = parts[1].rsplit(":", 1)[1]
                    cand = "http://127.0.0.1:" + port
                    if cand not in out:
                        out.append(cand)
        except Exception:
            pass
        return out

    def discover(self, force: bool = False) -> bool:
        if not self.auth:
            self.auth = self._load_auth()
        if self.base and not force and self._probe(self.base):
            self.error = ""
            return True
        self.base = None
        last_err = ""
        for base in self._candidate_bases():
            if self._probe(base):
                self.error = ""
                return True
            last_err = "cannot reach " + base
        self.error = "未找到可用的 OpenCode 服务（请确认 OpenCode 桌面/Rune 正在运行；" + last_err + "）"
        return False

    def call(self, method: str, path: str, body: dict | None = None, timeout: float = 12.0) -> tuple[int, dict | None, str]:
        if not self.discover():
            return 0, None, self.error
        url = self.base + path
        data = None
        headers = self._headers()
        if body is not None:
            data = json.dumps(body, ensure_ascii=False).encode("utf-8")
            headers["Content-Type"] = "application/json; charset=utf-8"
        req = urllib.request.Request(url, data=data, method=method, headers=headers)
        try:
            with urllib.request.urlopen(req, timeout=timeout) as r:
                raw = r.read().decode("utf-8", "replace")
                try:
                    return r.status, json.loads(raw) if raw else None, ""
                except Exception:
                    return r.status, None, raw[:500]
        except urllib.error.HTTPError as e:
            raw = e.read().decode("utf-8", "replace")
            msg = raw[:500]
            try:
                j = json.loads(raw)
                msg = j.get("message") or j.get("error") or msg
            except Exception:
                pass
            return e.code, None, msg
        except Exception as e:
            self.base = None
            return 0, None, str(e)


UP = Upstream()


def _get_data(resp: tuple[int, dict | None, str]):
    code, j, err = resp
    if code == 0:
        return None, err
    if code >= 400:
        return None, f"HTTP {code}: {err}"
    if isinstance(j, dict) and "data" in j:
        return j["data"], ""
    return j, ""


def _message_text(msg: dict) -> str:
    """抽取消息文本：兼容 {type:'assistant', content:[{type:'text',text}]} 与 {parts:[...]}。"""
    out: list[str] = []
    content = msg.get("content")
    if isinstance(content, list):
        for c in content:
            if isinstance(c, dict) and c.get("type") == "text" and c.get("text"):
                out.append(str(c["text"]))
    parts = msg.get("parts")
    if isinstance(parts, list):
        for p in parts:
            if isinstance(p, dict) and p.get("type") == "text":
                out.append(str(p.get("text") or ""))
    if out:
        return "\n".join(out).strip()
    for k in ("text", "summary"):
        if msg.get(k):
            return str(msg[k]).strip()
    return ""


REPLY_MAX_CHARS = 200000  # 面板展示上限（通常远小于此；避免极端长回复撑爆页面）


def _fetch_session_detail(sid: str, active: dict) -> dict:
    info: dict = {}
    code, j, err = UP.call("GET", f"/api/session/{urllib.parse.quote(sid)}")
    data, _ = _get_data((code, j, err))
    exists = bool(data)
    if isinstance(data, dict):
        info = data
    out = {
        "exists": exists,
        "title": info.get("title") or "",
        "running": bool(active.get(sid, {}).get("type") == "running") if active else False,
        "outcome": info.get("outcome") or "",
        "time_created": (info.get("time") or {}).get("created"),
        "time_updated": (info.get("time") or {}).get("updated"),
        "directory": (info.get("location") or {}).get("directory") or "",
        "agent": info.get("agent") or "",
        "model": info.get("model") or {},
        "cost": info.get("cost"),
        "tokens": info.get("tokens") or {},
        "last_reply": "",
        "last_reply_total_chars": 0,
        "last_reply_truncated": False,
        "last_reply_time": None,
        "message_count_hint": "",
    }
    if exists:
        code2, j2, err2 = UP.call("GET", f"/api/session/{urllib.parse.quote(sid)}/message?limit=10&order=desc")
        msgs, _ = _get_data((code2, j2, err2))
        if isinstance(msgs, list):
            for m in msgs:
                if not isinstance(m, dict):
                    continue
                t = m.get("type")
                if t in ("assistant", "synthetic") and not out["last_reply"]:
                    txt = _message_text(m)
                    if txt:
                        out["last_reply"] = txt[:REPLY_MAX_CHARS]
                        out["last_reply_total_chars"] = len(txt)
                        out["last_reply_truncated"] = len(txt) > REPLY_MAX_CHARS
                        out["last_reply_time"] = (m.get("time") or {}).get("completed") or (m.get("time") or {}).get("created")
                if t == "idle" and not out["outcome"] and m.get("outcome"):
                    out["outcome"] = str(m.get("outcome"))
    err_status = ""
    if exists:
        if out["running"]:
            err_status = "running"
        elif out["outcome"] == "failed":
            err_status = "failed"
        elif out["outcome"] in ("succeeded", "interrupted"):
            err_status = "done" if out["outcome"] == "succeeded" else "idle"
        else:
            err_status = "idle"
    else:
        err_status = "missing"
    out["status"] = err_status
    return out


def _discover_sessions(active: dict, known_ids: set[str], root_id: str) -> list[dict]:
    found: dict[str, dict] = {}
    queries = [
        "/api/session?limit=80&order=desc&archived=false&parentID=null",
    ]
    if root_id:
        queries.append(f"/api/session?limit=100&order=desc&archived=false&parentID={urllib.parse.quote(root_id)}")
    for q in queries:
        code, j, err = UP.call("GET", q)
        data, _ = _get_data((code, j, err))
        # 有的版本 {data: [...]}, 有的版本按项目分组/对象 -> 容错取列表
        items = []
        if isinstance(data, list):
            items = data
        elif isinstance(data, dict):
            if isinstance(data.get("sessions"), list):
                items = data["sessions"]
            else:
                for v in data.values():
                    if isinstance(v, list):
                        items.extend(v)
        for it in items:
            if not isinstance(it, dict) or not it.get("id"):
                continue
            loc = it.get("location") if isinstance(it.get("location"), dict) else {}
            d = _norm_dir(loc.get("directory") or it.get("directory") or "")
            if d != PROJECT_NORM:
                continue
            found[it["id"]] = it
    out = []
    for sid, it in found.items():
        if sid in known_ids:
            continue
        loc = it.get("location") if isinstance(it.get("location"), dict) else {}
        out.append({
            "session_id": sid,
            "title": it.get("title") or "（未命名会话）",
            "running": bool(active.get(sid, {}).get("type") == "running") if active else False,
            "outcome": it.get("outcome") or "",
            "time_updated": (it.get("time") or {}).get("updated"),
            "time_created": (it.get("time") or {}).get("created"),
            "directory": loc.get("directory") or "",
            "is_root": sid == root_id,
        })
    out.sort(key=lambda x: (0 if x["running"] else 1, -(x.get("time_updated") or 0)))
    return out


def build_state() -> dict:
    reg = load_registry()
    backend_ok = UP.discover()
    state = {
        "ok": True,
        "backend": {"ok": backend_ok, "error": UP.error, "url": UP.base or ""},
        "project_dir": PROJECT_DIR,
        "root_session_id": reg.get("root_session_id", ""),
        "updated_at": time.strftime("%Y-%m-%d %H:%M:%S"),
        "sessions": [],
        "discovered": [],
        "generated_ts": int(time.time() * 1000),
    }
    active: dict = {}
    if backend_ok:
        code, j, err = UP.call("GET", "/api/session/active")
        data, _ = _get_data((code, j, err))
        if isinstance(data, dict):
            active = data
    for s in reg.get("sessions", []):
        sid = str(s.get("session_id") or "")
        if not sid:
            continue
        upstream = _fetch_session_detail(sid, active) if backend_ok else {
            "exists": False, "status": "unknown", "running": False, "title": "", "outcome": "",
        }
        state["sessions"].append({
            "session_id": sid,
            "name": str(s.get("name") or upstream.get("title") or sid),
            "role": str(s.get("role") or ""),
            "current_task": str(s.get("current_task") or ""),
            "priority": str(s.get("priority") or ""),
            "status_note": str(s.get("status_note") or ""),
            "queue": _clean_list(s.get("queue") or []),
            "tags": _clean_list(s.get("tags") or []),
            "archived": bool(s.get("archived", False)),
            "upstream": upstream,
        })
    if backend_ok:
        known = {str(s.get("session_id")) for s in reg.get("sessions", [])}
        state["discovered"] = _discover_sessions(active, known, str(reg.get("root_session_id") or ""))
    # sort: running first, then P0/P1... then recency
    def prio_key(s):
        p = str(s.get("priority") or "")
        pv = 0 if p.startswith("P0") else 1 if p.startswith("P1") else 2 if p.startswith("P2") else 3
        up = s.get("upstream") or {}
        return (0 if up.get("running") else 1, pv, -(up.get("time_updated") or 0))
    state["sessions"].sort(key=prio_key)
    state["counts"] = {
        "total": len(state["sessions"]),
        "running": sum(1 for x in state["sessions"] if (x.get("upstream") or {}).get("running")),
        "idle": sum(1 for x in state["sessions"] if not (x.get("upstream") or {}).get("running")),
    }
    return state


# --------------------------------------------------------------------------- operations
def op_update_registry(body: dict) -> dict:
    sid = str(body.get("session_id") or "").strip()
    if not sid:
        return {"ok": False, "error": "缺少 session_id"}
    reg = load_registry()
    entry = find_session(reg, sid)
    if entry is None:
        return {"ok": False, "error": "会话不在管理清单（先纳管）"}
    if "name" in body:
        entry["name"] = str(body.get("name") or "").strip()[:120] or entry.get("name", "")
    if "role" in body:
        entry["role"] = str(body.get("role") or "").strip()[:600]
    if "current_task" in body:
        entry["current_task"] = str(body.get("current_task") or "").strip()[:1200]
    if "priority" in body:
        entry["priority"] = str(body.get("priority") or "").strip()[:20]
    if "status_note" in body:
        entry["status_note"] = str(body.get("status_note") or "").strip()[:800]
    if "queue" in body:
        entry["queue"] = _clean_list(body.get("queue"))
    if "tags" in body:
        entry["tags"] = _clean_list(body.get("tags"))
    if "archived" in body:
        entry["archived"] = bool(body.get("archived"))
    warning = ""
    if body.get("sync_title") and entry.get("name"):
        code, j, err = UP.call("PATCH", f"/api/session/{urllib.parse.quote(sid)}", {"title": entry["name"]})
        data, e = _get_data((code, j, err))
        if data is None:
            warning = "OpenCode 标题同步失败：" + (e or err)
    save_registry(reg)
    return {"ok": True, "warning": warning, "state": build_state()}


def op_adopt(body: dict) -> dict:
    sid = str(body.get("session_id") or "").strip()
    if not sid:
        return {"ok": False, "error": "缺少 session_id"}
    reg = load_registry()
    if find_session(reg, sid) is None:
        code, j, err = UP.call("GET", f"/api/session/{urllib.parse.quote(sid)}")
        data, e = _get_data((code, j, err))
        if not isinstance(data, dict):
            return {"ok": False, "error": "读取会话失败：" + (e or err)}
        reg.setdefault("sessions", []).append({
            "session_id": sid,
            "name": str(body.get("name") or data.get("title") or sid).strip()[:120],
            "role": str(body.get("role") or "").strip()[:600],
            "current_task": str(body.get("current_task") or "").strip()[:1200],
            "priority": str(body.get("priority") or "P2").strip()[:20],
            "status_note": str(body.get("status_note") or "").strip()[:800],
            "queue": _clean_list(body.get("queue") or []),
            "tags": _clean_list(body.get("tags") or ["纳管"]),
            "archived": False,
        })
        save_registry(reg)
    return {"ok": True, "state": build_state()}


def op_remove(body: dict) -> dict:
    sid = str(body.get("session_id") or "").strip()
    reg = load_registry()
    before = len(reg.get("sessions", []))
    reg["sessions"] = [s for s in reg.get("sessions", []) if s.get("session_id") != sid]
    if len(reg["sessions"]) == before:
        return {"ok": False, "error": "不在管理清单"}
    save_registry(reg)
    return {"ok": True, "state": build_state()}


def op_prompt(body: dict) -> dict:
    sid = str(body.get("session_id") or "").strip()
    text = str(body.get("text") or "").strip()
    if not sid:
        return {"ok": False, "error": "缺少 session_id"}
    if not text:
        return {"ok": False, "error": "发送内容为空"}
    if len(text) > 6000:
        text = text[:6000]
    code, j, err = UP.call("POST", f"/api/session/{urllib.parse.quote(sid)}/prompt", {"text": text}, timeout=20.0)
    data, e = _get_data((code, j, err))
    if data is None:
        return {"ok": False, "error": "发送失败：" + (e or err)}
    warning = ""
    if body.get("update_current_task"):
        reg = load_registry()
        entry = find_session(reg, sid)
        if entry is not None:
            first = " ".join(text.splitlines())[:200]
            entry["current_task"] = first
            save_registry(reg)
    return {"ok": True, "warning": warning, "result": data if isinstance(data, (dict, list)) else {}}


def op_interrupt(body: dict) -> dict:
    sid = str(body.get("session_id") or "").strip()
    if not sid:
        return {"ok": False, "error": "缺少 session_id"}
    code, j, err = UP.call("POST", f"/api/session/{urllib.parse.quote(sid)}/interrupt", {})
    data, e = _get_data((code, j, err))
    if code >= 400 or code == 0:
        return {"ok": False, "error": "中断失败：" + (e or err)}
    return {"ok": True}


def op_create(body: dict) -> dict:
    name = str(body.get("name") or "").strip() or "新子会话"
    role = str(body.get("role") or "").strip()
    current_task = str(body.get("current_task") or "").strip()
    prompt = str(body.get("prompt") or "").strip()
    payload = {"title": name[:120], "location": {"directory": PROJECT_DIR}}
    code, j, err = UP.call("POST", "/api/session", payload, timeout=15.0)
    data, e = _get_data((code, j, err))
    if not isinstance(data, dict) or not data.get("id"):
        return {"ok": False, "error": "创建会话失败：" + (e or err)}
    sid = str(data["id"])
    reg = load_registry()
    reg.setdefault("sessions", []).append({
        "session_id": sid,
        "name": name[:120],
        "role": role[:600],
        "current_task": current_task[:1200],
        "priority": str(body.get("priority") or "P1").strip()[:20],
        "status_note": str(body.get("status_note") or "由管理面板创建").strip()[:800],
        "queue": _clean_list(body.get("queue") or []),
        "tags": _clean_list(body.get("tags") or ["新建"]),
        "archived": False,
    })
    save_registry(reg)
    warning = ""
    if prompt:
        code2, j2, err2 = UP.call("POST", f"/api/session/{urllib.parse.quote(sid)}/prompt", {"text": prompt[:6000]}, timeout=20.0)
        d2, e2 = _get_data((code2, j2, err2))
        if d2 is None:
            warning = "会话已创建，但首条指令发送失败：" + (e2 or err2)
    return {"ok": True, "session_id": sid, "warning": warning, "state": build_state()}


# --------------------------------------------------------------------------- HTTP server
class Handler(BaseHTTPRequestHandler):
    server_version = "OpenCodeSessionManager/1.0"

    def log_message(self, fmt: str, *args) -> None:
        sys.stderr.write("[manager] " + (fmt % args) + "\n")

    def _send(self, code: int, body: bytes, ctype: str) -> None:
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        try:
            self.wfile.write(body)
        except Exception:
            pass

    def _json(self, code: int, obj: dict) -> None:
        self._send(code, json.dumps(obj, ensure_ascii=False).encode("utf-8"), "application/json; charset=utf-8")

    def do_GET(self) -> None:
        path = urllib.parse.urlparse(self.path).path
        if path in ("/", "/index.html"):
            try:
                body = HTML_PATH.read_bytes()
            except Exception as exc:
                self._send(500, f"manager.html 读取失败: {exc}".encode("utf-8"), "text/plain; charset=utf-8")
                return
            self._send(200, body, "text/html; charset=utf-8")
            return
        if path == "/api/panel/state":
            try:
                self._json(200, build_state())
            except Exception as exc:
                self._json(500, {"ok": False, "error": str(exc)})
            return
        if path == "/favicon.ico":
            self._send(204, b"", "image/x-icon")
            return
        self._json(404, {"ok": False, "error": "not found"})

    def do_POST(self) -> None:
        path = urllib.parse.urlparse(self.path).path
        try:
            length = int(self.headers.get("Content-Length", "0") or 0)
            raw = self.rfile.read(length).decode("utf-8") if length > 0 else "{}"
            body = json.loads(raw or "{}")
            if not isinstance(body, dict):
                body = {}
        except Exception as exc:
            self._json(400, {"ok": False, "error": "请求 JSON 非法: " + str(exc)})
            return
        try:
            if path == "/api/panel/registry":
                res = op_update_registry(body)
            elif path == "/api/panel/adopt":
                res = op_adopt(body)
            elif path == "/api/panel/remove":
                res = op_remove(body)
            elif path == "/api/panel/prompt":
                res = op_prompt(body)
            elif path == "/api/panel/interrupt":
                res = op_interrupt(body)
            elif path == "/api/panel/session":
                res = op_create(body)
            elif path == "/api/panel/rediscover":
                UP.base = None
                UP.discover(force=True)
                res = {"ok": True, "state": build_state()}
            else:
                self._json(404, {"ok": False, "error": "not found"})
                return
            self._json(200 if res.get("ok") else 400, res)
        except Exception as exc:
            self._json(500, {"ok": False, "error": str(exc)})


def main() -> None:
    ap = argparse.ArgumentParser(description="OpenCode 子会话管理面板")
    ap.add_argument("--port", type=int, default=DEFAULT_PORT)
    args = ap.parse_args()
    if hasattr(sys.stdout, "reconfigure"):
        try:
            sys.stdout.reconfigure(encoding="utf-8")
        except Exception:
            pass
    ok = UP.discover(force=True)
    print(f"[manager] project: {PROJECT_DIR}")
    print(f"[manager] opencode backend: {'OK ' + (UP.base or '') if ok else 'NOT FOUND - ' + UP.error}")
    print(f"[manager] open: http://127.0.0.1:{args.port}/")
    print("[manager] Ctrl+C 结束（面板操作会实时作用于本机 OpenCode 会话）")
    srv = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        print("\n[manager] stopped")
    finally:
        srv.server_close()


if __name__ == "__main__":
    main()
