#!/usr/bin/env python3
"""程序化生成像素风自走棋第一批音效（16-bit PCM WAV / 44.1 kHz / 单声道）。

只依赖 numpy + 标准库 wave，可重复生成：
    python tools/audio/generate_sfx.py
    python tools/audio/generate_sfx.py --out assets/audio/sfx --only ui_click,hit_01

设计原则：
- 全部声音由正弦/方波/三角波/锯齿 + 噪声 + 一阶滤波 + 软限幅合成；
- 每个音效使用固定种子，结果确定、可 diff；
- 输出前统一去 DC、首尾淡入淡出、峰值归一到 -1 dBFS，避免爆音与削波。
"""

from __future__ import annotations

import argparse
import json
import math
import sys
import wave
from pathlib import Path

import numpy as np

SR = 44100
MASTER_SEED = 20261210
PEAK_DBFS = -1.0
TAU = 2.0 * math.pi

REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_OUT = REPO_ROOT / "assets" / "audio" / "sfx"


# ---------------------------------------------------------------------------
# 基础工具
# ---------------------------------------------------------------------------

def n_samples(duration: float) -> int:
    return max(1, int(round(duration * SR)))


def timeline(n: int) -> np.ndarray:
    return np.arange(n, dtype=np.float64) / SR


def place(buf: np.ndarray, sig: np.ndarray, at: float) -> None:
    """把 sig 叠加到 buf 的 at 秒处，超出部分截断。"""
    start = int(round(at * SR))
    if start >= buf.size:
        return
    end = min(start + sig.size, buf.size)
    buf[start:end] += sig[: end - start]


# ---------------------------------------------------------------------------
# 振荡器
# ---------------------------------------------------------------------------

def _freq_array(freq, n: int) -> np.ndarray:
    f = np.asarray(freq, dtype=np.float64)
    if f.ndim == 0:
        return np.full(n, float(f))
    f = f.ravel()
    if f.size == n:
        return f
    return np.interp(np.arange(n), np.linspace(0, n - 1, f.size), f)


def phase(freq, n: int, phase0: float = 0.0) -> np.ndarray:
    f = _freq_array(freq, n)
    return phase0 + TAU * np.cumsum(f) / SR


def sine(freq, n: int, phase0: float = 0.0) -> np.ndarray:
    return np.sin(phase(freq, n, phase0))


def triangle(freq, n: int, phase0: float = 0.0) -> np.ndarray:
    # 三角波用 arcsin(sin) 生成，谐波比裸三角更收敛。
    return (2.0 / math.pi) * np.arcsin(np.sin(phase(freq, n, phase0)))


def square(freq, n: int, duty: float = 0.5, phase0: float = 0.0) -> np.ndarray:
    frac = (phase(freq, n, phase0) / TAU) % 1.0
    return np.where(frac < duty, 1.0, -1.0)


def saw(freq, n: int, phase0: float = 0.0) -> np.ndarray:
    frac = (phase(freq, n, phase0) / TAU) % 1.0
    return 2.0 * frac - 1.0


def exp_curve(n: int, f_start: float, f_end: float) -> np.ndarray:
    return f_start * (f_end / f_start) ** np.linspace(0.0, 1.0, n)


def freq_points(n: int, points: list[tuple[float, float]]) -> np.ndarray:
    xs = np.array([p[0] for p in points], dtype=np.float64)
    ys = np.array([p[1] for p in points], dtype=np.float64)
    return np.interp(np.linspace(0.0, 1.0, n), xs, ys)


# ---------------------------------------------------------------------------
# 噪声与滤波
# ---------------------------------------------------------------------------

def white(rng: np.random.Generator, n: int) -> np.ndarray:
    return rng.standard_normal(n)


def onepole_lp(x: np.ndarray, cutoff: float) -> np.ndarray:
    """一阶低通（RC），cutoff 单位 Hz。"""
    cutoff = float(np.clip(cutoff, 5.0, SR * 0.45))
    a = 1.0 - math.exp(-TAU * cutoff / SR)
    y = np.empty_like(x)
    s = 0.0
    for i in range(x.size):
        s += a * (x[i] - s)
        y[i] = s
    return y


def onepole_hp(x: np.ndarray, cutoff: float) -> np.ndarray:
    return x - onepole_lp(x, cutoff)


def svf_band(x: np.ndarray, fc, q: float = 1.0) -> np.ndarray:
    """Chamberlin 状态变量滤波器的带通输出，fc 可为逐采样数组（做扫频）。"""
    n = x.size
    fc_arr = _freq_array(fc, n)
    fc_arr = np.clip(fc_arr, 30.0, SR * 0.16)
    inv_q = 1.0 / max(q, 0.3)
    low = 0.0
    band = 0.0
    out = np.empty(n, dtype=np.float64)
    for i in range(n):
        f = 2.0 * math.sin(math.pi * fc_arr[i] / SR)
        high = x[i] - low - inv_q * band
        band += f * high
        low += f * band
        out[i] = band
    return out


def svf_low(x: np.ndarray, fc, q: float = 1.0) -> np.ndarray:
    n = x.size
    fc_arr = np.clip(_freq_array(fc, n), 30.0, SR * 0.16)
    inv_q = 1.0 / max(q, 0.3)
    low = 0.0
    band = 0.0
    out = np.empty(n, dtype=np.float64)
    for i in range(n):
        f = 2.0 * math.sin(math.pi * fc_arr[i] / SR)
        high = x[i] - low - inv_q * band
        band += f * high
        low += f * band
        out[i] = low
    return out


# ---------------------------------------------------------------------------
# 包络 / 饱和 / 延迟
# ---------------------------------------------------------------------------

def env_ad(n: int, attack: float = 0.004, curve: float = 3.0) -> np.ndarray:
    """线性起音 + 幂次衰减到 0（短促音）。"""
    t = timeline(n)
    total = n / SR
    a = np.clip(t / attack, 0.0, 1.0) if attack > 0 else np.ones(n)
    d = np.clip(1.0 - t / total, 0.0, 1.0) ** curve
    return a * d


def env_ar(n: int, attack: float = 0.005, release: float = 0.08,
           curve: float = 1.5) -> np.ndarray:
    """线性起音 + 保持 + 释放（持续音）。"""
    t = timeline(n)
    total = n / SR
    a = np.clip(t / attack, 0.0, 1.0) if attack > 0 else np.ones(n)
    if release > 0:
        r = np.clip((total - t) / release, 0.0, 1.0) ** curve
    else:
        r = np.ones(n)
    return a * r


def bell(n: int, attack: float = 0.002, tau: float = 0.08) -> np.ndarray:
    t = timeline(n)
    a = 1.0 - np.exp(-t / max(attack, 1e-4))
    return a * np.exp(-t / max(tau, 1e-4))


def gate_pulses(n: int, windows: list[tuple[float, float]],
                ramp: float = 0.006) -> np.ndarray:
    """平滑门控，避免硬切造成爆音。"""
    g = np.zeros(n)
    t = timeline(n)
    for start, end in windows:
        up = np.clip((t - start) / ramp, 0.0, 1.0)
        down = np.clip((end - t) / ramp, 0.0, 1.0)
        g = np.maximum(g, up * down)
    return g


def soft_clip(x: np.ndarray, drive: float = 1.5) -> np.ndarray:
    drive = max(drive, 1e-3)
    return np.tanh(drive * x) / math.tanh(drive)


def delay_fb(x: np.ndarray, delay_s: float, feedback: float = 0.35,
             mix: float = 0.3) -> np.ndarray:
    d = max(1, int(round(delay_s * SR)))
    y = x.copy()
    for i in range(d, x.size):
        y[i] += feedback * y[i - d]
    return (1.0 - mix) * x + mix * y * 0.7


def mix_layers(layers: list[np.ndarray]) -> np.ndarray:
    n = max(layer.size for layer in layers)
    out = np.zeros(n, dtype=np.float64)
    for layer in layers:
        out[: layer.size] += layer
    return out


def noise_whoosh(rng: np.random.Generator, n: int,
                 points: list[tuple[float, float]], q: float = 0.9) -> np.ndarray:
    fc = freq_points(n, points)
    return svf_band(white(rng, n), fc, q=q)


# ---------------------------------------------------------------------------
# UI
# ---------------------------------------------------------------------------

def ui_click(rng: np.random.Generator) -> np.ndarray:
    n = n_samples(0.075)
    t = timeline(n)
    body = sine(760.0 + 720.0 * np.exp(-t * 55.0), n) * env_ad(n, 0.0015, 5.0)
    body = onepole_lp(body, 8000.0)
    click = onepole_hp(white(rng, n), 2600.0) * env_ad(n, 0.0005, 14.0) * 0.5
    return mix_layers([body * 0.9, click * 0.55])


def ui_hover(rng: np.random.Generator) -> np.ndarray:
    n = n_samples(0.048)
    tick = sine(1750.0, n) * env_ad(n, 0.0008, 8.0) * 0.7
    air = onepole_hp(white(rng, n), 2800.0) * env_ad(n, 0.0004, 18.0) * 0.25
    return onepole_lp(mix_layers([tick, air]), 10000.0)


def ui_tab(rng: np.random.Generator) -> np.ndarray:
    n = n_samples(0.060)
    out = np.zeros(n)
    for at in (0.0, 0.019):
        m = n_samples(0.030)
        sweep = noise_whoosh(rng, m, [(0.0, 1100.0), (0.6, 2600.0), (1.0, 1600.0)], q=1.1)
        sweep *= env_ad(m, 0.001, 4.0)
        flop = sine(620.0, m) * env_ad(m, 0.0008, 9.0) * 0.35
        place(out, (sweep * 0.55 + flop), at)
    return onepole_lp(out, 9000.0)


def ui_buy(rng: np.random.Generator) -> np.ndarray:
    n = n_samples(0.190)
    out = np.zeros(n)
    for at, freq, dur, amp in (
        (0.000, 659.25, 0.115, 0.85),
        (0.062, 987.77, 0.128, 0.80),
    ):
        m = n_samples(dur)
        tone = triangle(freq, m) + 0.35 * sine(freq * 2.0, m) + 0.2 * sine(freq, m)
        tone = onepole_lp(tone, 7500.0) * env_ad(m, 0.004, 2.2)
        place(out, tone * amp, at)
    shimmer = onepole_hp(white(rng, n), 4200.0) * env_ad(n, 0.001, 7.0) * 0.16
    return mix_layers([out, shimmer])


def ui_sell(rng: np.random.Generator) -> np.ndarray:
    n = n_samples(0.190)
    out = np.zeros(n)
    for at, freq, dur, amp in (
        (0.000, 987.77, 0.105, 0.75),
        (0.055, 659.25, 0.135, 0.85),
    ):
        m = n_samples(dur)
        tone = square(freq, m, 0.35) * 0.45 + sine(freq, m) * 0.55
        tone = onepole_lp(tone, 3800.0) * env_ad(m, 0.004, 2.4)
        place(out, tone * amp, at)
    rattle = onepole_hp(white(rng, n), 3000.0) * env_ad(n, 0.001, 8.0) * 0.12
    return mix_layers([out, rattle])


def ui_reroll(rng: np.random.Generator) -> np.ndarray:
    n = n_samples(0.250)
    whoosh = noise_whoosh(rng, n, [
        (0.0, 520.0), (0.28, 1750.0), (0.55, 2200.0), (0.8, 1100.0), (1.0, 420.0),
    ], q=0.8)
    whoosh *= env_ad(n, 0.030, 1.5) * 0.9
    air = onepole_hp(white(rng, n), 5000.0) * env_ad(n, 0.045, 2.2) * 0.035
    body = sine(exp_curve(n, 150.0, 82.0), n) * env_ad(n, 0.010, 3.0) * 0.25
    return onepole_lp(mix_layers([whoosh, air, body]), 8000.0)


def ui_lock(rng: np.random.Generator) -> np.ndarray:
    n = n_samples(0.130)
    t = timeline(n)
    click = onepole_hp(white(rng, n), 2400.0) * env_ad(n, 0.0005, 18.0) * 0.7
    metal = (0.55 * square(420.0, n, 0.3) + 0.5 * sine(1260.0, n)
             + 0.3 * sine(2080.0, n)) * env_ad(n, 0.001, 4.0)
    thud = sine(150.0 * np.exp(-t * 18.0) + 78.0, n) * env_ad(n, 0.002, 5.0) * 0.45
    return onepole_lp(mix_layers([click, metal * 0.55, thud]), 6800.0)


def ui_error(rng: np.random.Generator) -> np.ndarray:
    n = n_samples(0.185)
    out = np.zeros(n)
    for start, end in ((0.000, 0.082), (0.100, 0.180)):
        m = n_samples(end - start)
        gate = gate_pulses(m, [(0.0, end - start)], ramp=0.008)
        buzz = (square(168.0, m, 0.42) * 0.60 + sine(336.0, m) * 0.25
                + sine(504.0, m) * 0.12)
        buzz = onepole_lp(buzz, 850.0)
        pulse = soft_clip(buzz * 0.95, 1.25) * gate * env_ad(m, 0.004, 1.6)
        place(out, pulse, start)
    return onepole_lp(out, 2600.0)


def ui_level_up(rng: np.random.Generator) -> np.ndarray:
    n = n_samples(0.560)
    out = np.zeros(n)
    notes = [
        (0.000, 523.25, 0.230),
        (0.105, 659.25, 0.230),
        (0.210, 783.99, 0.230),
        (0.315, 1046.50, 0.245),
    ]
    for at, freq, dur in notes:
        m = n_samples(dur)
        tone = (triangle(freq, m) * 0.5 + sine(freq, m) * 0.4
                + sine(freq * 2.0, m) * 0.12)
        tone = onepole_lp(tone, 8500.0) * env_ar(m, 0.006, 0.16, 1.2)
        place(out, tone * 0.8, at)
    out = delay_fb(out, 0.090, feedback=0.30, mix=0.22)
    sparkle = onepole_hp(white(rng, n), 5000.0) * env_ad(n, 0.004, 5.0) * 0.06
    return mix_layers([out, sparkle])


# ---------------------------------------------------------------------------
# 战斗
# ---------------------------------------------------------------------------

def _melee(rng: np.random.Generator, dur: float, sweep_end: float,
           impact_at: float, impact_f: float) -> np.ndarray:
    n = n_samples(dur)
    out = np.zeros(n)
    m = n_samples(impact_at + 0.015)
    swoosh = noise_whoosh(rng, m, [
        (0.0, 420.0), (0.55, sweep_end * 0.75), (1.0, sweep_end),
    ], q=0.8)
    swoosh *= env_ad(m, 0.020, 2.4) * 0.8
    place(out, swoosh, 0.0)

    thump_n = n_samples(0.085)
    t = timeline(thump_n)
    thump = sine(impact_f * (0.40 + 0.60 * np.exp(-t * 34.0)) + 38.0, thump_n)
    thump *= env_ad(thump_n, 0.0015, 3.5) * 0.75
    place(out, thump, impact_at)

    hit_n = n_samples(0.060)
    hit = onepole_lp(white(rng, hit_n), 1400.0) * env_ad(hit_n, 0.0008, 5.0) * 0.55
    place(out, hit, impact_at)
    return onepole_lp(out, 11000.0)


def attack_melee_01(rng: np.random.Generator) -> np.ndarray:
    return _melee(rng, 0.185, 3800.0, 0.105, 135.0)


def attack_melee_02(rng: np.random.Generator) -> np.ndarray:
    return _melee(rng, 0.200, 3100.0, 0.122, 110.0)


def attack_ranged(rng: np.random.Generator) -> np.ndarray:
    n = n_samples(0.165)
    t = timeline(n)
    f = 1280.0 * np.exp(-t * 21.0) + 190.0
    laser = saw(f, n) * 0.55 + sine(f * 0.5, n) * 0.45
    laser = onepole_lp(laser, 4600.0) * env_ad(n, 0.001, 3.0)
    transient = onepole_hp(white(rng, n), 2800.0) * env_ad(n, 0.0006, 16.0) * 0.45
    pop = sine(exp_curve(n, 520.0, 180.0), n) * env_ad(n, 0.004, 4.0) * 0.25
    return mix_layers([laser, transient, pop])


def _hit(rng: np.random.Generator, f0: float, dur: float,
         noise_cut: float) -> np.ndarray:
    n = n_samples(dur)
    t = timeline(n)
    thump = sine(f0 * (0.45 + 0.55 * np.exp(-t * 30.0)), n)
    thump *= env_ad(n, 0.0015, 3.4) * 0.8
    body = onepole_lp(white(rng, n), noise_cut) * env_ad(n, 0.0008, 4.0) * 0.55
    click = onepole_hp(white(rng, n), 2400.0) * env_ad(n, 0.0004, 20.0) * 0.3
    return soft_clip(mix_layers([thump, body, click]), 1.15)


def hit_01(rng: np.random.Generator) -> np.ndarray:
    return _hit(rng, 96.0, 0.105, 900.0)


def hit_02(rng: np.random.Generator) -> np.ndarray:
    return _hit(rng, 118.0, 0.115, 1200.0)


def hit_03(rng: np.random.Generator) -> np.ndarray:
    return _hit(rng, 138.0, 0.125, 1500.0)


def crit(rng: np.random.Generator) -> np.ndarray:
    n = n_samples(0.245)
    t = timeline(n)
    thump = sine(175.0 * (0.32 + 0.68 * np.exp(-t * 21.0)) + 32.0, n)
    thump *= env_ad(n, 0.001, 3.2) * 0.95
    burst = onepole_lp(white(rng, n), 1700.0) * env_ad(n, 0.0008, 4.5) * 0.6
    tail = np.zeros(n)
    for freq, amp, tau in ((1520.0, 0.30, 0.075), (2140.0, 0.22, 0.065),
                           (2890.0, 0.16, 0.055), (3470.0, 0.10, 0.045)):
        tail += amp * sine(freq, n) * bell(n, 0.0015, tau)
    click = onepole_hp(white(rng, n), 3000.0) * env_ad(n, 0.0004, 18.0) * 0.35
    return soft_clip(mix_layers([thump, burst, tail, click]), 1.35)


def cast(rng: np.random.Generator) -> np.ndarray:
    n = n_samples(0.490)
    t = timeline(n)
    f = exp_curve(n, 220.0, 880.0)
    voice = (sine(f, n) * 0.55 + triangle(f * 1.005, n) * 0.3
             + sine(f * 2.0, n) * 0.12)
    trem = 0.86 + 0.14 * np.sin(TAU * 7.0 * t)
    voice = voice * trem * env_ar(n, 0.045, 0.20, 1.5)
    shimmer = noise_whoosh(rng, n, [
        (0.0, 900.0), (0.55, 3200.0), (1.0, 5200.0),
    ], q=1.4) * env_ar(n, 0.08, 0.22, 1.4) * 0.18
    out = mix_layers([voice, shimmer])
    out = delay_fb(out, 0.105, feedback=0.32, mix=0.28)
    return onepole_lp(out, 9000.0)


def death(rng: np.random.Generator) -> np.ndarray:
    n = n_samples(0.620)
    t = timeline(n)
    f = 520.0 * np.exp(-t * 3.1) + 52.0
    voice = sine(f, n) * 0.62 + sine(f * 1.008, n) * 0.28 + triangle(f * 0.5, n) * 0.10
    voice = onepole_lp(voice, 3200.0)
    env = env_ar(n, 0.012, 0.30, 1.2) * (0.62 + 0.38 * np.exp(-t * 2.4))
    breath = noise_whoosh(rng, n, [
        (0.0, 1800.0), (0.45, 700.0), (1.0, 220.0),
    ], q=0.9) * env_ar(n, 0.04, 0.35, 1.3) * 0.20
    return mix_layers([voice * env, breath])


def heal(rng: np.random.Generator) -> np.ndarray:
    n = n_samples(0.370)
    t = timeline(n)
    f = exp_curve(n, 440.0, 880.0)
    voice = (triangle(f, n) * 0.40 + sine(f, n) * 0.45
             + sine(f * 2.0, n) * 0.22) * env_ar(n, 0.055, 0.20, 1.3)
    out = np.zeros(n)
    place(out, voice, 0.0)
    for at, freq, amp in ((0.070, 1046.5, 0.26), (0.160, 1318.5, 0.20),
                          (0.255, 1760.0, 0.13)):
        m = n_samples(0.180)
        spark = sine(freq, m) * env_ad(m, 0.004, 3.0) * amp
        place(out, spark, at)
    out = delay_fb(out, 0.120, feedback=0.25, mix=0.20)
    air = onepole_hp(white(rng, n), 5200.0) * env_ar(n, 0.05, 0.25, 1.5) * 0.08
    return onepole_lp(mix_layers([out, air]), 11000.0)


def shield(rng: np.random.Generator) -> np.ndarray:
    n = n_samples(0.300)
    out = np.zeros(n)
    for freq, amp, tau in ((740.0, 0.55, 0.105), (1108.0, 0.42, 0.090),
                           (1480.0, 0.30, 0.075), (2220.0, 0.22, 0.060),
                           (2960.0, 0.12, 0.045)):
        out += amp * sine(freq, n) * bell(n, 0.0015, tau)
    shimmer = noise_whoosh(rng, n, [
        (0.0, 2200.0), (0.5, 3400.0), (1.0, 4400.0),
    ], q=1.6) * env_ar(n, 0.004, 0.18, 1.6) * 0.16
    tick = onepole_hp(white(rng, n), 3200.0) * env_ad(n, 0.0004, 20.0) * 0.16
    return onepole_lp(mix_layers([out, shimmer, tick]), 8000.0)


# ---------------------------------------------------------------------------
# 回合
# ---------------------------------------------------------------------------

def battle_start(rng: np.random.Generator) -> np.ndarray:
    n = n_samples(0.780)
    out = np.zeros(n)

    # 鼓点：0s / 0.24s 两记底鼓
    for at in (0.0, 0.24):
        m = n_samples(0.170)
        t = timeline(m)
        kick = sine(128.0 * np.exp(-t * 26.0) + 42.0, m)
        kick *= env_ad(m, 0.001, 4.0) * 0.95
        place(out, kick, at)

    # 军鼓噪声
    m = n_samples(0.090)
    snare = onepole_hp(white(rng, m), 1600.0)
    snare = onepole_lp(snare, 5000.0) * env_ad(m, 0.001, 5.0) * 0.45
    place(out, snare, 0.235)

    # 鼓刷铺底
    roll = noise_whoosh(rng, n_samples(0.30), [
        (0.0, 800.0), (1.0, 2200.0),
    ], q=1.0) * np.linspace(0.15, 0.45, n_samples(0.30)) * 0.18
    place(out, onepole_lp(roll, 3500.0), 0.0)

    # 号角：G 大三和弦
    horn_n = n_samples(0.460)
    t = timeline(horn_n)
    horn = np.zeros(horn_n)
    for freq in (196.0, 293.66, 392.0):
        det = 1.0 + 0.002 * np.sin(TAU * 5.0 * t + freq)
        horn += saw(freq * det, horn_n) * 0.33 + sine(freq * det, horn_n) * 0.20
    horn = onepole_lp(horn, 1500.0)
    horn *= env_ar(horn_n, 0.055, 0.20, 1.1) * 0.55
    place(out, horn, 0.320)

    # 号角起手时的一记高频亮片，提升小音量下的存在感
    shine_n = n_samples(0.140)
    shine = onepole_hp(white(rng, shine_n), 3200.0)
    shine *= env_ad(shine_n, 0.002, 4.0) * 0.20
    place(out, onepole_lp(shine, 9000.0), 0.320)
    return soft_clip(out, 1.2)


def victory(rng: np.random.Generator) -> np.ndarray:
    n = n_samples(1.150)
    out = np.zeros(n)
    melody = [
        (0.000, 392.00, 0.170),
        (0.160, 523.25, 0.170),
        (0.320, 659.25, 0.170),
        (0.480, 783.99, 0.640),
    ]
    for at, freq, dur in melody:
        m = n_samples(dur)
        tone = (triangle(freq, m) * 0.40 + sine(freq, m) * 0.34
                + saw(freq, m) * 0.10 + square(freq * 2.0, m, 0.25) * 0.06)
        tone = onepole_lp(tone, 7500.0) * env_ar(m, 0.006, 0.12, 1.2)
        place(out, tone * 0.8, at)

    # 终和弦
    for freq in (523.25, 659.25, 783.99, 1046.50):
        m = n_samples(0.660)
        tone = (triangle(freq, m) * 0.30 + sine(freq, m) * 0.25
                + sine(freq * 2.0, m) * 0.08) * env_ar(m, 0.010, 0.30, 1.4)
        place(out, tone * 0.45, 0.480)

    cymbal = onepole_hp(white(rng, n_samples(0.40)), 4200.0)
    cymbal *= env_ad(cymbal.size, 0.002, 3.5) * 0.12
    place(out, cymbal, 0.470)
    out = delay_fb(out, 0.130, feedback=0.22, mix=0.16)
    return onepole_lp(out, 9000.0)


def defeat(rng: np.random.Generator) -> np.ndarray:
    n = n_samples(1.000)
    out = np.zeros(n)
    melody = [
        (0.000, 392.00, 0.340),
        (0.220, 349.23, 0.340),
        (0.440, 293.66, 0.340),
        (0.660, 220.00, 0.340),
    ]
    for at, freq, dur in melody:
        m = n_samples(dur)
        tone = (triangle(freq, m) * 0.5 + sine(freq, m) * 0.30
                + sine(freq * 2.0, m) * 0.16 + sine(freq * 3.0, m) * 0.06)
        tone = onepole_lp(tone, 3800.0) * env_ar(m, 0.012, 0.20, 1.2)
        place(out, tone * 0.7, at)

    drone = sine(exp_curve(n, 116.0, 104.0), n) * env_ar(n, 0.10, 0.30, 1.0) * 0.10
    thud_n = n_samples(0.220)
    t = timeline(thud_n)
    thud = sine(105.0 * np.exp(-t * 14.0) + 36.0, thud_n)
    thud *= env_ad(thud_n, 0.002, 3.0) * 0.35
    place(out, thud, 0.660)
    return onepole_lp(mix_layers([out, drone]), 6000.0)


def boss_charge(rng: np.random.Generator) -> np.ndarray:
    n = n_samples(0.900)
    out = np.zeros(n)
    for at, freq in ((0.000, 146.83), (0.300, 155.56), (0.600, 164.81)):
        m = n_samples(0.280)
        horn = (saw(freq, m) * 0.45 + square(freq * 0.5, m, 0.4) * 0.25
                + sine(freq * 2.0, m) * 0.25)
        horn = onepole_lp(horn, 1800.0) * env_ar(m, 0.012, 0.14, 1.2)
        place(out, horn * (0.6 + at * 0.6), at)
    rumble = onepole_lp(white(rng, n), 180.0) * np.linspace(0.2, 1.0, n) * env_ar(n, 0.05, 0.12, 1.2)
    return onepole_lp(mix_layers([out, rumble * 0.9]), 5200.0)


# ---------------------------------------------------------------------------
# 音效清单
# ---------------------------------------------------------------------------

SOUNDS: list[dict] = [
    # UI
    dict(id="ui_click", category="ui", dur=0.075, fn=ui_click,
         min_ms=60, max_ms=90, tags=["ui", "click", "short"],
         desc="按钮点击：短促的上扬点击音。"),
    dict(id="ui_hover", category="ui", dur=0.048, fn=ui_hover,
         min_ms=35, max_ms=60, tags=["ui", "hover", "tick"],
         desc="悬停：极轻的高频 tick。"),
    dict(id="ui_tab", category="ui", dur=0.060, fn=ui_tab,
         min_ms=40, max_ms=70, tags=["ui", "tab", "page"],
         desc="标签翻页：两下极短的纸张/翻页声。"),
    dict(id="ui_buy", category="ui", dur=0.190, fn=ui_buy,
         min_ms=140, max_ms=220, tags=["ui", "buy", "coin"],
         desc="购买：金币感的上行双音。"),
    dict(id="ui_sell", category="ui", dur=0.190, fn=ui_sell,
         min_ms=140, max_ms=220, tags=["ui", "sell", "coin"],
         desc="出售：金币感的下行双音。"),
    dict(id="ui_reroll", category="ui", dur=0.250, fn=ui_reroll,
         min_ms=180, max_ms=280, tags=["ui", "reroll", "whoosh"],
         desc="刷新商店：先上扬再落下的洗牌 whoosh。"),
    dict(id="ui_lock", category="ui", dur=0.130, fn=ui_lock,
         min_ms=100, max_ms=150, tags=["ui", "lock", "mechanical"],
         desc="锁定商店：卡扣 + 短金属音。"),
    dict(id="ui_error", category="ui", dur=0.185, fn=ui_error,
         min_ms=150, max_ms=220, tags=["ui", "error", "buzz"],
         desc="金币不足 / 非法操作：低频短 buzz，不刺耳。"),
    dict(id="ui_level_up", category="ui", dur=0.560, fn=ui_level_up,
         min_ms=420, max_ms=650, tags=["ui", "levelup", "arpeggio"],
         desc="升级：C 大调上行琶音。"),

    # Combat
    dict(id="attack_melee_01", category="combat", dur=0.185, fn=attack_melee_01,
         min_ms=150, max_ms=220, tags=["combat", "attack", "melee", "variant"],
         desc="近战挥砍 1：whoosh + 轻冲击。"),
    dict(id="attack_melee_02", category="combat", dur=0.200, fn=attack_melee_02,
         min_ms=150, max_ms=220, tags=["combat", "attack", "melee", "variant"],
         desc="近战挥砍 2：更低沉、更慢的变体。"),
    dict(id="attack_ranged", category="combat", dur=0.165, fn=attack_ranged,
         min_ms=140, max_ms=220, tags=["combat", "attack", "ranged"],
         desc="远程攻击：短促下坠的发射音。"),
    dict(id="hit_01", category="combat", dur=0.105, fn=hit_01,
         min_ms=80, max_ms=140, tags=["combat", "hit", "variant"],
         desc="受击 1：低沉的闷响。"),
    dict(id="hit_02", category="combat", dur=0.115, fn=hit_02,
         min_ms=80, max_ms=140, tags=["combat", "hit", "variant"],
         desc="受击 2：中频闷响。"),
    dict(id="hit_03", category="combat", dur=0.125, fn=hit_03,
         min_ms=80, max_ms=140, tags=["combat", "hit", "variant"],
         desc="受击 3：更脆的受击变体。"),
    dict(id="crit", category="combat", dur=0.245, fn=crit,
         min_ms=180, max_ms=260, tags=["combat", "crit", "heavy"],
         desc="暴击：更重的冲击 + 短金属尾音。"),
    dict(id="cast", category="combat", dur=0.490, fn=cast,
         min_ms=350, max_ms=600, tags=["combat", "cast", "magic"],
         desc="施法：上行的魔法扫频 + 颤音。"),
    dict(id="death", category="combat", dur=0.620, fn=death,
         min_ms=450, max_ms=700, tags=["combat", "death", "down"],
         desc="死亡：下行消散的动机。"),
    dict(id="heal", category="combat", dur=0.370, fn=heal,
         min_ms=280, max_ms=420, tags=["combat", "heal", "up"],
         desc="治疗：柔和上行的滑音 + 高频闪光。"),
    dict(id="shield", category="combat", dur=0.300, fn=shield,
         min_ms=220, max_ms=350, tags=["combat", "shield", "metallic"],
         desc="护盾：玻璃 / 金属质感的泛音堆叠。"),

    # Round
    dict(id="battle_start", category="round", dur=0.780, fn=battle_start,
         min_ms=600, max_ms=900, tags=["round", "start", "horn", "drums"],
         desc="开战：底鼓 + 军鼓 + 上行号角。"),
    dict(id="victory", category="round", dur=1.150, fn=victory,
         min_ms=900, max_ms=1400, tags=["round", "victory", "fanfare"],
         desc="胜利：短 fanfare，结束在上行和弦。"),
    dict(id="defeat", category="round", dur=1.000, fn=defeat,
         min_ms=800, max_ms=1200, tags=["round", "defeat", "down"],
         desc="失败：缓慢下行的失败动机。"),
    dict(id="boss_charge", category="combat", dur=0.900, fn=boss_charge,
         min_ms=700, max_ms=1100, tags=["combat", "boss", "warning"],
         desc="Boss 蓄力：三声越来越响的低号角，带隆隆声。"),
]

SOUNDS_BY_ID = {spec["id"]: spec for spec in SOUNDS}


# ---------------------------------------------------------------------------
# 后处理 / 写盘 / 校验
# ---------------------------------------------------------------------------

def postprocess(x: np.ndarray) -> np.ndarray:
    x = np.asarray(x, dtype=np.float64)
    n = x.size

    # 1) 去 DC
    x = x - float(x.mean())

    # 2) 首尾淡入淡出（短音 3 ms，长音 5 ms）
    fade = int(round((0.003 if n / SR < 0.100 else 0.005) * SR))
    fade = max(1, min(fade, n // 2))
    ramp = np.linspace(0.0, 1.0, fade, endpoint=False)
    x[:fade] *= ramp
    x[-fade:] *= ramp[::-1]

    # 3) 淡入淡出会重新引入一点残余 DC，再减一次均值；
    #    用 0.5 ms 的极小淡入淡出保证首尾仍归零。
    x = x - float(x.mean())
    edge = max(1, min(int(round(0.0005 * SR)), n // 2))
    tail = np.linspace(0.0, 1.0, edge, endpoint=False)
    x[:edge] *= tail
    x[-edge:] *= tail[::-1]

    # 4) 峰值归一到 -1 dBFS
    peak = float(np.max(np.abs(x)))
    if peak > 0.0:
        x *= (10.0 ** (PEAK_DBFS / 20.0)) / peak
    return x


def write_wav(path: Path, x: np.ndarray) -> None:
    pcm = np.clip(np.round(x * 32767.0), -32768.0, 32767.0).astype("<i2")
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def read_wav_info(path: Path) -> dict:
    with wave.open(str(path), "rb") as wf:
        channels = wf.getnchannels()
        width = wf.getsampwidth()
        rate = wf.getframerate()
        frames = wf.getnframes()
        raw = wf.readframes(frames)
    data = np.frombuffer(raw, dtype="<i2").astype(np.float64) / 32768.0
    peak = float(np.max(np.abs(data))) if data.size else 0.0
    peak_db = 20.0 * math.log10(peak) if peak > 0 else -math.inf
    return dict(channels=channels, width=width, rate=rate,
                frames=frames, duration_ms=frames / rate * 1000.0,
                peak_dbfs=peak_db)


def generate(only: set[str] | None, out_dir: Path) -> list[dict]:
    specs = SOUNDS
    if only:
        unknown = only - set(SOUNDS_BY_ID)
        if unknown:
            raise SystemExit(f"未知音效 id: {', '.join(sorted(unknown))}")
        specs = [s for s in SOUNDS if s["id"] in only]

    out_dir.mkdir(parents=True, exist_ok=True)
    entries: list[dict] = []

    for index, spec in enumerate(SOUNDS):
        if spec["id"] not in {s["id"] for s in specs}:
            continue
        seed = (MASTER_SEED + index * 7919) & 0xFFFFFFFF
        rng = np.random.default_rng(seed)
        audio = postprocess(spec["fn"](rng))
        path = out_dir / f"{spec['id']}.wav"
        write_wav(path, audio)

        info = read_wav_info(path)
        ok = (info["rate"] == SR and info["channels"] == 1 and info["width"] == 2)
        dur_ok = spec["min_ms"] <= info["duration_ms"] <= spec["max_ms"]
        peak_ok = -6.0 < info["peak_dbfs"] <= -0.5
        if not (ok and dur_ok and peak_ok):
            raise SystemExit(
                f"[fail] {spec['id']}: rate={info['rate']} ch={info['channels']} "
                f"width={info['width']} dur={info['duration_ms']:.1f}ms "
                f"peak={info['peak_dbfs']:.2f}dBFS"
            )

        entries.append(dict(
            id=spec["id"],
            file=path.name,
            category=spec["category"],
            duration_ms=round(info["duration_ms"], 1),
            peak_dbfs=round(info["peak_dbfs"], 2),
            description=spec["desc"],
            tags=list(spec["tags"]),
            seed=seed,
        ))
        print(f"  {spec['id']:<16} {info['duration_ms']:7.1f} ms  "
              f"{info['peak_dbfs']:6.2f} dBFS  seed={seed}")

    return entries


def write_manifest(out_dir: Path, entries: list[dict]) -> Path:
    total_ms = sum(e["duration_ms"] for e in entries)
    by_category: dict[str, int] = {}
    for e in entries:
        by_category[e["category"]] = by_category.get(e["category"], 0) + 1
    manifest = {
        "generator": "tools/audio/generate_sfx.py",
        "sample_rate": SR,
        "channels": 1,
        "bit_depth": 16,
        "peak_target_dbfs": PEAK_DBFS,
        "summary": {
            "count": len(entries),
            "total_duration_ms": round(total_ms, 1),
            "total_duration_s": round(total_ms / 1000.0, 3),
            "by_category": by_category,
        },
        "sfx": entries,
    }
    path = out_dir / "manifest.json"
    path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
                    encoding="utf-8")
    return path


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="生成像素风自走棋音效（WAV）")
    parser.add_argument("--out", default=str(DEFAULT_OUT),
                        help="输出目录（默认 assets/audio/sfx）")
    parser.add_argument("--only", default=None,
                        help="只生成指定 id，多个用逗号分隔")
    args = parser.parse_args(argv)

    out_dir = Path(args.out)
    if not out_dir.is_absolute():
        out_dir = (Path.cwd() / out_dir).resolve()

    only = None
    if args.only:
        only = {part.strip() for part in args.only.split(",") if part.strip()}

    print(f"[sfx] out={out_dir} sr={SR} peak={PEAK_DBFS} dBFS")
    entries = generate(only, out_dir)

    manifest_path: Path | None = None
    if only is None:
        manifest_path = write_manifest(out_dir, entries)
        summary = json.loads(manifest_path.read_text(encoding="utf-8"))["summary"]
        print(f"[sfx] {summary['count']} files, "
              f"{summary['total_duration_s']:.3f} s total -> {manifest_path}")
    else:
        print(f"[sfx] partial run ({len(entries)} files); manifest not rewritten")
    return 0


if __name__ == "__main__":
    sys.exit(main())
