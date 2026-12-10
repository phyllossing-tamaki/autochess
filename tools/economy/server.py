#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""局内经济模拟器的本地可视化面板。

启动：
    python tools/economy/server.py
    python tools/economy/server.py --port 8765 --no-browser

打开 http://127.0.0.1:8765/
"""

from __future__ import annotations

import argparse
import json
import sys
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[2]
WEB_DIR = Path(__file__).resolve().parent / "web"
sys.path.insert(0, str(Path(__file__).resolve().parent))
import sim  # noqa: E402


def clamp(v, lo, hi, default):
    try:
        n = int(v)
    except Exception:
        n = default
    return max(lo, min(hi, n))


def load_pool_rows():
    sheets = sim.load_sheets()
    out = []
    for row in sheets.get("卡池数量", []):
        if not row or not str(row[0]).startswith("CH_"):
            continue
        out.append({
            "id": str(row[0]),
            "name": str(row[1]) if len(row) > 1 else "",
            "rarity": str(row[2]) if len(row) > 2 else "",
            "copies": sim.as_int(row[3], 0) if len(row) > 3 else 0,
            "suggested": sim.as_int(row[4], 0) if len(row) > 4 else 0,
        })
    return out


def config_payload():
    cfg = sim.load_config()
    return {
        "config": {
            "start_gold": cfg.start_gold,
            "start_insurance": cfg.start_insurance,
            "base_income": cfg.base_income,
            "interest_per": cfg.interest_per,
            "interest_step": cfg.interest_step,
            "interest_cap": cfg.interest_cap,
            "refresh_cost": cfg.refresh_cost,
            "xp_cost": cfg.xp_cost,
            "xp_per_buy": cfg.xp_per_buy,
            "xp_per_node": cfg.xp_per_node,
            "comp": cfg.comp,
            "clear_board_value": cfg.clear_board_value,
            "event_gold": cfg.event_gold,
            "win_rates": cfg.win_rates,
            "level_xp": {str(k): v for k, v in cfg.level_xp.items()},
            "population": {str(k): v for k, v in cfg.population.items()},
            "shop_slots": {str(k): v for k, v in cfg.shop_slots.items()},
            "rarity_cost": cfg.rarity_cost,
            "units": [
                {
                    "id": uid,
                    "name": cfg.unit_name.get(uid, ""),
                    "rarity": cfg.unit_rarity.get(uid, ""),
                    "cost": cfg.unit_cost.get(uid, 0),
                    "copies": cfg.unit_total.get(uid, 0),
                }
                for uid in sorted(cfg.unit_total)
            ],
        },
        "pool_rows": load_pool_rows(),
        "rarity_order": sim.RARITY_ORDER,
        "default_copies": sim.DEFAULT_RARITY_COPIES,
    }


def apply_overrides(cfg, ov):
    int_fields = [
        "start_gold", "start_insurance", "base_income",
        "interest_per", "interest_step", "interest_cap",
        "refresh_cost", "xp_cost", "xp_per_buy",
        "xp_per_node", "clear_board_value", "event_gold",
    ]
    for key in int_fields:
        if key in ov:
            setattr(cfg, key, sim.as_int(ov[key], getattr(cfg, key)))

    if "comp" in ov and isinstance(ov["comp"], list):
        vals = [sim.as_int(x, 0) for x in ov["comp"]]
        if vals:
            cfg.comp = vals
    if "win_rates" in ov and isinstance(ov["win_rates"], list):
        vals = [max(0.0, min(1.0, float(x))) for x in ov["win_rates"]]
        if vals:
            cfg.win_rates = vals
    if "level_xp" in ov:
        lv = ov["level_xp"]
        if isinstance(lv, dict):
            cfg.level_xp = {int(k): sim.as_int(v, 0) for k, v in lv.items()}
        elif isinstance(lv, list):
            cfg.level_xp = {i + 1: sim.as_int(v, 0) for i, v in enumerate(lv)}
    if "rarity_cost" in ov and isinstance(ov["rarity_cost"], dict):
        for rarity, value in ov["rarity_cost"].items():
            if rarity in cfg.rarity_cost:
                cfg.rarity_cost[rarity] = sim.as_int(value, cfg.rarity_cost[rarity])
        for uid, rarity in cfg.unit_rarity.items():
            cfg.unit_cost[uid] = cfg.rarity_cost.get(rarity, cfg.unit_cost.get(uid, 100))
    return cfg


def apply_pool(cfg, pool):
    if not pool:
        return cfg
    cfg.unit_rarity = {}
    cfg.unit_cost = {}
    cfg.unit_total = {}
    cfg.unit_name = {}
    for row in pool:
        uid = str(row.get("id", ""))
        if not uid.startswith("CH_"):
            continue
        rarity = str(row.get("rarity", ""))
        if rarity not in sim.RARITY_ORDER:
            continue
        copies = sim.as_int(row.get("copies"), 0)
        if copies <= 0:
            copies = sim.DEFAULT_RARITY_COPIES.get(rarity, 20)
        cfg.unit_rarity[uid] = rarity
        cfg.unit_cost[uid] = cfg.rarity_cost.get(rarity, 100)
        cfg.unit_total[uid] = copies
        cfg.unit_name[uid] = str(row.get("name", ""))
    return cfg


def simulate_payload(body):
    cfg = sim.load_config()
    cfg = apply_overrides(cfg, body.get("overrides", {}))
    cfg = apply_pool(cfg, body.get("pool"))
    if not cfg.unit_total:
        raise ValueError("卡池为空：至少给一个角色填 rarity")

    runs = clamp(body.get("runs", 500), 10, 20000, 500)
    seed = clamp(body.get("seed", 20261210), 0, 2**31 - 1, 20261210)
    policies = body.get("policies") or ["level", "econ", "balanced", "reroll"]
    policies = [p for p in policies if p in ("level", "econ", "balanced", "reroll")]
    if not policies:
        raise ValueError("至少选一个策略")

    all_results = sim.simulate(cfg, policies, runs, seed)
    return {
        "runs": runs,
        "seed": seed,
        "policies": policies,
        "unit_count": len(cfg.unit_total),
        "summary": sim.summary_rows(all_results),
        "curves": sim.curves_data(all_results, cfg),
    }


class Handler(BaseHTTPRequestHandler):
    server_version = "EconomySim/1.0"

    def _send(self, code, body, content_type="application/json; charset=utf-8"):
        data = body if isinstance(body, bytes) else json.dumps(body, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def _file(self, rel):
        p = (WEB_DIR / rel).resolve()
        if not str(p).startswith(str(WEB_DIR.resolve())) or not p.exists():
            self._send(404, {"error": "not found"})
            return
        ctype = {
            ".html": "text/html; charset=utf-8",
            ".js": "application/javascript; charset=utf-8",
            ".css": "text/css; charset=utf-8",
        }.get(p.suffix, "application/octet-stream")
        self._send(200, p.read_bytes(), ctype)

    def do_GET(self):
        path = urlparse(self.path).path
        try:
            if path == "/api/config":
                self._send(200, config_payload())
            elif path in ("/", "/index.html"):
                self._file("index.html")
            elif path in ("/app.js", "/style.css"):
                self._file(path.lstrip("/"))
            else:
                self._send(404, {"error": "not found"})
        except Exception as e:
            self._send(500, {"error": str(e)})

    def do_POST(self):
        path = urlparse(self.path).path
        if path != "/api/simulate":
            self._send(404, {"error": "not found"})
            return
        try:
            length = int(self.headers.get("Content-Length", "0"))
            body = json.loads(self.rfile.read(length) or b"{}")
            self._send(200, simulate_payload(body))
        except Exception as e:
            self._send(500, {"error": str(e)})

    def log_message(self, fmt, *args):
        # 面板本地使用，不刷请求日志
        pass


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--port", type=int, default=8765)
    ap.add_argument("--no-browser", action="store_true")
    args = ap.parse_args()

    url = f"http://{args.host}:{args.port}/"
    if sys.stdout is not None:
        print(f"经济沙盘：{url}")
    if not args.no_browser:
        webbrowser.open(url)
    server = ThreadingHTTPServer((args.host, args.port), Handler)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
