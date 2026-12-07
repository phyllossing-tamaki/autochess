# -*- coding: utf-8 -*-
"""对比 Rika 网页 vs API 的动画输出：瑕疵像素、坏帧数、包围盒漂移。

网页输出是 6×4 的 128 精灵表；API 输出已由 process_anim3.py 拆成 frames/。
"""

from __future__ import annotations

from pathlib import Path
import json
import os
from collections import deque

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = str(Path(__file__).resolve().parents[2])
WEB = os.path.join(ROOT, "docs", "_local", "rika_web")


def key(im: Image.Image) -> Image.Image:
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()
    br = px[0, 0][:3]
    seen = np.zeros((h, w), bool)
    q = deque()
    for x in range(w):
        q.append((x, 0)); q.append((x, h - 1))
    for y in range(h):
        q.append((0, y)); q.append((w - 1, y))
    while q:
        x, y = q.popleft()
        if x < 0 or y < 0 or x >= w or y >= h or seen[y, x]:
            continue
        seen[y, x] = True
        p = px[x, y]
        if abs(p[0] - br[0]) <= 16 and abs(p[1] - br[1]) <= 16 and abs(p[2] - br[2]) <= 16:
            px[x, y] = (0, 0, 0, 0)
            q.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    for x in range(w):
        for y in list(range(8)) + list(range(h - 8, h)):
            px[x, y] = (0, 0, 0, 0)
    for y in range(h):
        for x in list(range(8)) + list(range(w - 8, w)):
            px[x, y] = (0, 0, 0, 0)
    return im


def split_sheet(path: str) -> list[Image.Image]:
    sheet = Image.open(path).convert("RGBA")
    cols = sheet.width // 128
    rows = sheet.height // 128
    out = []
    for i in range(cols * rows):
        r, c = divmod(i, cols)
        out.append(key(sheet.crop((c * 128, r * 128, (c + 1) * 128, (r + 1) * 128))))
    return out


def load_dir(path: str) -> list[Image.Image]:
    return [Image.open(os.path.join(path, f)).convert("RGBA")
            for f in sorted(os.listdir(path)) if f.endswith(".png")]


def metrics(frames: list[Image.Image]) -> dict:
    pal = np.unique(np.array(frames[0])[np.array(frames[0])[:, :, 3] > 0][:, :3], axis=0).astype(float)
    per = []
    boxes = []
    for im in frames:
        a = np.array(im)
        m = a[:, :, 3] > 0
        px = a[m][:, :3].astype(float)
        d = np.sqrt(((px[:, None, :] - pal[None, :, :]) ** 2).sum(-1)).min(axis=1)
        per.append(int((d > 40).sum()))
        boxes.append(im.getbbox())
    xs = [(b[0] + b[2]) / 2 for b in boxes]
    return {"frames": len(frames), "foreign_mean": round(float(np.mean(per)), 1),
            "foreign_max": int(max(per)), "bad_frames": int(sum(1 for v in per if v > 60)),
            "bbox_cx_drift": round(max(xs) - min(xs), 1),
            "bbox_bottom_drift": round(max(b[3] for b in boxes) - min(b[3] for b in boxes), 1)}


def main() -> None:
    sets = {
        "web · idle 24f": split_sheet(os.path.join(WEB, "knight_web24.png")),
        "web · attack 24f": split_sheet(os.path.join(WEB, "knight_web_attack24.png")),
        "api · idle 16f / 64色 / 大seed": load_dir(os.path.join(ROOT, "docs", "_local", "anim3b", "knight", "frames")),
        "api · idle 24f / 128色 / 大seed": load_dir(os.path.join(ROOT, "docs", "_local", "anim4", "knight", "frames")),
        "api · idle 24f / 128色 / 小seed": load_dir(os.path.join(WEB, "api_seed_knight_24", "frames")) if os.path.isdir(os.path.join(WEB, "api_seed_knight_24", "frames")) else split_sheet(os.path.join(WEB, "api_seed_knight_24.png")),
    }
    font = ImageFont.truetype(r"C:\Windows\Fonts\msyhbd.ttc", 14)
    rows = []
    for name, frames in sets.items():
        m = metrics(frames)
        rows.append({"set": name, **m})
        print(name, m)

        # 2× 总览，标索引
        cols = 8
        rows_n = (len(frames) + cols - 1) // cols
        cell = 256
        contact = Image.new("RGB", (cols * cell, rows_n * (cell + 20) + 8), (13, 15, 20))
        dc = ImageDraw.Draw(contact)
        for i, im in enumerate(frames):
            bg = Image.new("RGB", im.size, (24, 28, 36))
            bg.paste(im, (0, 0), im)
            x, y = (i % cols) * cell, (i // cols) * (cell + 20) + 4
            contact.paste(bg.resize((cell, cell), Image.NEAREST), (x, y))
            dc.text((x + 4, y + cell + 2), f"#{i}", font=font, fill=(180, 195, 215))
        tag = name.replace(" · ", "_").replace(" ", "").replace("/", "-")
        contact.save(os.path.join(WEB, f"contact_{tag}.png"))
    json.dump(rows, open(os.path.join(WEB, "compare.json"), "w", encoding="utf-8"),
              ensure_ascii=False, indent=2)


if __name__ == "__main__":
    main()
