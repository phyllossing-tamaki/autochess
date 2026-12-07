# -*- coding: utf-8 -*-
"""对照实验：用网页同一个 endpoint /v1/generate-v2 + X-API-Key，参数与网页一致。"""

from __future__ import annotations

from pathlib import Path
import base64
import json
import os
import time
import urllib.request

ROOT = str(Path(__file__).resolve().parents[2])
BASE = "https://api.rika-ai.com/v1"
REF = os.path.join(ROOT, "docs", "_local", "units64", "knight_0.png")
OUT = os.path.join(ROOT, "docs", "_local", "rika_web", "api_v1_knight_24.png")
PROMPT = "side-view, 2D game character idle animation, body slightly sways."


def key() -> str:
    for line in open(os.path.join(ROOT, ".env"), encoding="utf-8"):
        if line.strip().startswith("RIKA_API_KEY="):
            return line.split("=", 1)[1].strip().strip('"').strip("'")
    raise SystemExit("no key")


def api(method, path, payload=None, k=""):
    req = urllib.request.Request(
        BASE + path,
        data=json.dumps(payload).encode() if payload is not None else None,
        method=method,
        headers={"X-API-Key": k, "Content-Type": "application/json", "Accept": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=60) as res:
        return json.loads(res.read().decode())


def main() -> None:
    k = key()
    img = base64.b64encode(open(REF, "rb").read()).decode()
    payload = {
        "image_base64": ["data:image/png;base64," + img],
        "params": {
            "prompt": PROMPT,
            "pixel_size": {"x": 128, "y": 128},
            "padding": {"left": 0, "right": 0, "top": 0, "bottom": 0},
            "ai_expand": True,
            "seed": 995043,
            "output_frames": 24,
            "color_count": 128,
            "use_mid_image": False,
            "use_end_image": False,
        },
    }
    res = api("POST", "/generate-v2", payload, k)
    print("submit", res, flush=True)
    gid = res["gen_id"]
    while True:
        job = api("GET", "/jobs/" + gid, None, k)
        print(job.get("status"), job.get("processing_stage"), flush=True)
        if job.get("status") == "succeeded":
            url = job["output_images"][0]["url"]
            req = urllib.request.Request(url, headers={
                "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
                              "(KHTML, like Gecko) Chrome/131.0 Safari/537.36",
                "Referer": "https://rika-ai.com/",
            })
            open(OUT, "wb").write(urllib.request.urlopen(req, timeout=120).read())
            print("saved", OUT, flush=True)
            return
        if job.get("status") in ("failed", "expired"):
            print("failed", job, flush=True)
            return
        time.sleep(5)


if __name__ == "__main__":
    main()
