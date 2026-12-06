#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把 Rika AI 加成 agent-sprite-forge 的一条 provider 路由（image + video）。

用法（在 ASF 仓库根执行）：
    python <this file> [--asf <path to asf repo>]

改动（保留原文件换行符，diff 只包含新增内容）：
  1. media_config.PROVIDER_KEYS / MODEL_DEFAULTS 加 rika
  2. media_providers.ORDER / ADAPTER_CLASSES 加 rika，并插入 RikaAdapter
  3. references/capabilities.json 加 rika provider + 4 个 model
  4. references/prices.json 加 rika 的价格行（1 积分 = $0.028）
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

ADAPTER = '''

# --------------------------------------------------------------------------- Rika AI

def _rika_ffmpeg() -> str:
    """ffmpeg.exe: PATH first, then the winget package folder."""
    import shutil
    found = shutil.which("ffmpeg")
    if found:
        return found
    local = os.environ.get("LOCALAPPDATA", "")
    if local:
        for path in Path(local).joinpath("Microsoft", "WinGet", "Packages").rglob("ffmpeg.exe"):
            return str(path)
    raise MediaError("ffmpeg is required to package Rika frames as a clip (winget install Gyan.FFmpeg)",
                     code="not_sent", sent=False)


class RikaAdapter(Adapter):
    """Rika AI (api.rika-ai.com): pixel characters/items/maps and V2 frame animation.

    Rika answers with a spritesheet URL, not a clip. The image route returns the bytes; the
    video route splits the sheet into frames and encodes them losslessly into an MP4 (libx264rgb,
    -qp 0), so the rest of ASF (video2dsprite) works unchanged and no pixel is resampled.
    """

    name = "rika"
    auth_header = "X-API-Key"
    auth_scheme = ""
    reserved = frozenset({"model", "prompt", "pixel_size", "style", "domain_color", "params",
                          "output_frames", "color_count"})
    ENDPOINTS = {"rika-character": "generate-character", "rika-item": "generate-item",
                 "rika-map": "generate-map", "rika-animate": "generate-v2"}
    FPS = 12

    def _check_image(self, req, record, warnings):
        super()._check_image(req, record, warnings)
        if req.size and req.size not in ("64x64", "128x128", "256x256"):
            raise refuse("Rika renders 64, 128 or 256 px squares; --size must be 64x64, 128x128 or 256x256")
        if req.model == "rika-map" and not req.references:
            raise refuse("Rika's map route needs one --reference structure image")

    def _check_video(self, req, record, warnings):
        super()._check_video(req, record, warnings)
        if req.size and req.size not in ("64x64", "128x128", "256x256"):
            raise refuse("Rika V2 renders 32..256 px, multiples of 32; use --size 128x128")

    def build(self, req, base):
        endpoint = base + "/" + self.ENDPOINTS[req.model]
        options = dict(req.options)

        if req.kind == "image":
            params = {"prompt": req.prompt, "pixel_size": (req.size or "128x128").split("x")[0],
                      "style": options.pop("style", "Retro")}
            if isinstance(options.get("domain_color"), list):
                params["domain_color"] = options.pop("domain_color")
            payload = {"params": params}
            if req.references:
                payload["image_base64"] = [data_uri(*req.references[0])]
            if req.model == "rika-map":
                payload["image_base64"] = [data_uri(*req.references[0])]
            apply_options(payload, options, self.reserved)
            pricing = {"unit": "output_image", "quantity": 1,
                       "qualifiers": {"size": (req.size or "128x128")}, "inputs": None}
            return Built(endpoint, json.dumps(payload).encode(), "application/json", {}, pricing)

        # V2 animation: one approved still (+ optional end pose) -> 16/20/24/32 frames.
        side = int((req.size or "128x128").split("x")[0])
        frames = int(options.pop("output_frames", 24))
        if frames not in (16, 20, 24, 32):
            raise refuse("Rika V2 renders 16, 20, 24 or 32 frames; --provider-option output_frames=24")
        images = [data_uri(*req.references[0])]
        if req.last_frame is not None:
            images.append(data_uri(*req.last_frame))
        # 网页版固定发 6 位小 seed；API 省略时服务器会给 19 位大 seed，崩帧率明显更高。
        seed = options.pop("seed", None)
        if seed is None:
            seed = random.randint(100000, 999999)
        params = {"prompt": req.prompt, "pixel_size": {"x": side, "y": side},
                  "padding": {"left": 0, "right": 0, "top": 0, "bottom": 0},
                  "ai_expand": bool(options.pop("ai_expand", True)),
                  "seed": int(seed),
                  "output_frames": frames, "color_count": int(options.pop("color_count", 128)),
                  "use_mid_image": False, "use_end_image": req.last_frame is not None}
        payload = {"image_base64": images, "params": params}
        apply_options(payload, options, self.reserved)
        pricing = {"unit": "output_video", "quantity": 1,
                   "qualifiers": {"resolution": req.resolution or "720p"},
                   "inputs": None}
        built = Built(endpoint, json.dumps(payload).encode(), "application/json", {}, pricing)
        built.extra = {"rikaFrames": frames, "rikaSize": [side, side]}
        return built

    def is_async(self, kind, model):
        return True

    def read_submit(self, result, kind):
        gen_id = result.get("gen_id")
        if not isinstance(gen_id, str) or not REQUEST_ID.fullmatch(gen_id):
            raise MediaError("Rika did not return a valid gen_id; check its history before any new submission",
                             code="bad_response")
        return JobRef(gen_id)

    def status_url(self, job, base):
        return base + "/jobs/" + job["requestId"]

    def status(self, result, job, http_status=None):
        state = str(result.get("status", ""))
        if state == "succeeded":
            urls = []
            for item in result.get("output_images") or []:
                url = item.get("url") if isinstance(item, dict) else str(item)
                if url:
                    urls.append(url)
            if not urls:
                raise MediaError("Rika finished without an output image", code="bad_response")
            if job["kind"] == "image":
                return "done", MediaRef(data=self._download(urls[0]), returned_model=job.get("requestedModel"))
            frames = int(job.get("rikaFrames") or 16)
            side = job.get("rikaSize") or [128, 128]
            clip = self._encode(urls[0], frames, side)
            return "done", MediaRef(data=clip, returned_model=job.get("requestedModel"),
                                    duration=round(frames / self.FPS, 3))
        if state in ("failed", "expired"):
            raise JobFailure(f"Rika job {state}; no regeneration attempted", status=state,
                             code="moderation" if "moder" in json.dumps(result).lower() else state)
        return "pending", None

    @staticmethod
    def _download(url):
        """Rika's CDN refuses generic clients: a browser UA and the site referer are required."""
        import urllib.request
        req = urllib.request.Request(url, headers={
            "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
                          "(KHTML, like Gecko) Chrome/131.0 Safari/537.36",
            "Referer": "https://rika-ai.com/",
        })
        with urllib.request.urlopen(req, timeout=120) as res:
            return res.read()

    def _encode(self, url, frame_count, size):
        """Split the spritesheet and encode it losslessly (RGB, no resampling)."""
        import subprocess, tempfile
        from PIL import Image
        sheet = Image.open(io.BytesIO(self._download(url))).convert("RGB")
        fw, fh = int(size[0]), int(size[1])
        cols, rows = max(1, sheet.width // fw), max(1, sheet.height // fh)
        total = min(frame_count, cols * rows)
        with tempfile.TemporaryDirectory(prefix="rika-frames-") as tmp:
            for i in range(total):
                r, c = divmod(i, cols)
                sheet.crop((c * fw, r * fh, (c + 1) * fw, (r + 1) * fh)).save(
                    Path(tmp) / f"f_{i:03d}.png")
            out = Path(tmp) / "clip.mp4"
            base = [_rika_ffmpeg(), "-y", "-loglevel", "error", "-framerate", str(self.FPS),
                    "-i", str(Path(tmp) / "f_%03d.png")]
            for codec in (["-c:v", "libx264rgb", "-qp", "0", "-pix_fmt", "rgb24"],
                          ["-c:v", "libx264", "-crf", "0", "-pix_fmt", "yuv444p"]):
                run = subprocess.run(base + codec + [str(out)], capture_output=True)
                if run.returncode == 0 and out.exists():
                    return out.read_bytes()
            raise MediaError("Could not encode Rika's frames into an MP4 (ffmpeg failed)", code="bad_response")


'''

RIKA_CAP = {
    "label": "Rika AI",
    "keyEnv": ["RIKA_API_KEY"],
    "apiBase": "https://api.rika-ai.com/v1/api",
    "auth": "X-API-Key: <key>",
    "kinds": ["image", "video"],
    "verifiedAt": "2026-12-06",
    "docs": ["https://rika-ai.com/zh/api/"],
    "tiers": {
        "image": {"draft": {"model": "rika-character"}, "standard": {"model": "rika-character"},
                  "hero": {"model": "rika-character"}},
        "video": {"draft": {"model": "rika-animate"}, "standard": {"model": "rika-animate"},
                  "hero": {"model": "rika-animate"}},
    },
    "unknownModels": "image",
    "models": {
        "rika-character": {
            "kind": "image", "verifiedAt": "2026-12-06", "async": "poll", "cost_unit": "output_image",
            "image": {"generate": True, "edit": "instruct", "refs_max": 1,
                      "transparent_bg": "none", "sizes": ["64x64", "128x128", "256x256"]},
        },
        "rika-item": {
            "kind": "image", "verifiedAt": "2026-12-06", "async": "poll", "cost_unit": "output_image",
            "image": {"generate": True, "edit": "instruct", "refs_max": 1,
                      "transparent_bg": "none", "sizes": ["64x64", "128x128", "256x256"]},
        },
        "rika-map": {
            "kind": "image", "verifiedAt": "2026-12-06", "async": "poll", "cost_unit": "output_image",
            "image": {"generate": False, "edit": "instruct", "refs_max": 1,
                      "transparent_bg": "none", "sizes": ["1024x1024"]},
        },
        "rika-animate": {
            "kind": "video", "verifiedAt": "2026-12-06", "async": "poll", "cost_unit": "output_video",
            "video": {"i2v": True, "last_frame": True,
                      "durations": {"values": [1, 2, 3, 4, 5, 6, 8, 10]},
                      "resolutions": ["480p", "720p", "1080p"], "fps": 12,
                      "aspect_1_1": "follows_input", "audio_off": True},
        },
    },
}


def read(path: Path) -> str:
    return path.read_bytes().decode("utf-8")


def write(path: Path, text: str) -> None:
    path.write_bytes(text.encode("utf-8"))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--asf", default=r"C:\Users\phyll\AppData\Local\Temp\opencode\asf")
    args = ap.parse_args()
    root = Path(args.asf)
    scripts = root / "skills" / "generate2dmedia" / "scripts"
    refs = root / "skills" / "generate2dmedia" / "references"

    # 1. media_config
    p = scripts / "media_config.py"
    text = read(p)
    if '"rika": ("RIKA_API_KEY",)' not in text:
        text = text.replace('    "fal": ("FAL_KEY",),',
                            '    "fal": ("FAL_KEY",),\n    "rika": ("RIKA_API_KEY",),')
        text = text.replace('    "fal-video": "fal-ai/kling-video/v3/pro/image-to-video",',
                            '    "fal-video": "fal-ai/kling-video/v3/pro/image-to-video",\n'
                            '    "rika-image": "rika-character",\n    "rika-video": "rika-animate",')
        write(p, text)
        print("patched media_config.py")

    # 2. media_providers
    p = scripts / "media_providers.py"
    text = read(p)
    if "class RikaAdapter(Adapter)" not in text:
        if "\nimport os\n" not in text:
            text = text.replace("import math\nfrom pathlib import Path", "import math\nimport os\nimport random\nfrom pathlib import Path")
        elif "\nimport random\n" not in text:
            text = text.replace("import math\nimport os\n", "import math\nimport os\nimport random\n")
        text = text.replace(
            'ADAPTER_CLASSES = {"openai": OpenAIAdapter, "gemini": GeminiAdapter, "xai": XAIAdapter, "byteplus": BytePlusAdapter,\n'
            '                   "fal": FalAdapter}',
            ADAPTER.lstrip("\n") + 'ADAPTER_CLASSES = {"openai": OpenAIAdapter, "gemini": GeminiAdapter, "xai": XAIAdapter, "byteplus": BytePlusAdapter,\n'
            '                   "fal": FalAdapter, "rika": RikaAdapter}')
        text = text.replace('ORDER = ("openai", "gemini", "xai", "byteplus", "fal")',
                            'ORDER = ("openai", "gemini", "xai", "byteplus", "fal", "rika")')
        write(p, text)
        print("patched media_providers.py")

    # 3. capabilities：文本插入一个 provider，保持原有缩进/换行（json 整体重排会产生 1900 行噪音）
    cap_path = refs / "capabilities.json"
    cap_text = read(cap_path)
    if '"rika"' not in cap_text.split('"providers"', 1)[1][:200000]:
        blob = json.dumps(RIKA_CAP, ensure_ascii=False, indent=2)
        blob = "\n".join("    " + line for line in blob.splitlines())
        cap_text = cap_text.replace(
            '"providers": {',
            '"providers": {\n    "rika": ' + blob.lstrip() + ",",
            1,
        )
        json.loads(cap_text)  # fail loudly rather than write a broken file
        write(cap_path, cap_text)
        print("patched capabilities.json")

    # 4. prices：在 rows 末尾按原格式追加
    price_path = refs / "prices.json"
    price_text = read(price_path)
    if '"provider": "rika"' not in price_text:
        n = round(0.2 / 7.2, 4)
        rows = [
            '    {"provider": "rika", "model": "%s", "unit": "output_image", "usd": %s, "source": '
            '"https://rika-ai.com/zh/api/ (1 credit per image; user-paid CNY 200 / 1000 credits)", '
            '"verifiedAt": "2026-12-06"}' % (m, n)
            for m in ("rika-character", "rika-item", "rika-map")
        ]
        rows.append(
            '    {"provider": "rika", "model": "rika-animate", "unit": "output_video", "usd": %s, "source": '
            '"https://rika-ai.com/zh/api/ (6-8 credits per 16-frame V2 clip; midpoint 7)", '
            '"verifiedAt": "2026-12-06"}' % round(7 * 0.2 / 7.2, 4)
        )
        marker = "\n  ]\n}"
        assert price_text.rstrip().endswith("]") or marker in price_text
        idx = price_text.rfind("\n  ]")
        price_text = price_text[:idx] + ",\n" + ",\n".join(rows) + price_text[idx:]
        write(price_path, price_text)
        print("patched prices.json")

    print("done")


if __name__ == "__main__":
    main()
