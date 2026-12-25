#!/usr/bin/env python3
"""从 HUD-only 子场景的黑/白两帧合成干净 RGBA HUD matte，并验证可玩区 alpha=0、商店跨帧一致。"""
from __future__ import annotations
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
PIXEL45 = HERE.parent
OUT = PIXEL45 / "out"
OUT.mkdir(exist_ok=True)
ib = np.asarray(Image.open(HERE / "hud_black.png").convert("RGB")).astype(np.float32)
iw = np.asarray(Image.open(HERE / "hud_white.png").convert("RGB")).astype(np.float32)
assert ib.shape == iw.shape == (540, 960, 3)
neg = iw < ib - 2.0
alpha = 1.0 - np.clip((iw - ib).mean(axis=2) / 255.0, 0.0, 1.0)
alpha = np.where(alpha < 0.015, 0.0, alpha)
fg = np.where(alpha[..., None] > 1e-3, ib / np.clip(alpha[..., None], 1e-3, 1.0), 0.0)
fg = np.clip(fg, 0, 255)
hud = Image.fromarray(np.dstack([fg, alpha * 255.0]).astype(np.uint8), "RGBA")
hud.save(OUT / "hud_matte_clean.png")
hud.save(HERE / "hud_matte_clean.png")

# --- 验证 ---
play = alpha[60:384, 192:767]  # 可玩区（x=767 为右栏外框线，属 HUD 自身）
play_incl = alpha[60:384, 192:768]
shop = slice(448, 540), slice(224, 736)
print("white_darker_than_black_px:", int(neg.sum()))
print("playable(192..766,60..383) alpha>0.02 px:", int((play > 0.02).sum()), "max:", round(float(play.max()), 4))
print("playable incl x=767 alpha>0.02 px:", int((play_incl > 0.02).sum()))
print("shop white<black-2 px:", int(neg[shop].sum()), "shop alpha==0 px:", int((alpha[shop] == 0).sum()), "/", alpha[shop].size)
print("hud coverage alpha>0.5: %.2f%%" % (100.0 * (alpha > 0.5).mean()))
# 旧 v3 matte 对照：可玩区污染像素
old = PIXEL45.parent / "diorama45" / "hud_matte_960.png"
if old.exists():
    oa = np.asarray(Image.open(old).convert("RGBA"))[..., 3]
    print("v3 matte playable leakage px:", int((oa[60:384, 192:768] > 5).sum()))
