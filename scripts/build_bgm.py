#!/usr/bin/env python3
"""合成《趴趴战线》背景音乐候选（numpy + ffmpeg，纯自合成、无第三方素材、无版权风险）。

用法：
  python3 scripts/build_bgm.py                # 生成 3 首候选到 ../loaf-line-artifacts/bgm-candidates
  python3 scripts/build_bgm.py --out /tmp/x   # 自定候选输出目录
  python3 scripts/build_bgm.py --no-copy      # 只生成候选，不往 art/audio 复制

产物：
  <out>/bgm_nap_meadow.ogg / bgm_forest_sway.ogg / bgm_puddle_pluck.ogg
  art/audio/bgm_nap_meadow.ogg（CHOSEN，唯一入包的那一首；其余只留在 artifacts 试听）

做法要点：
- 全部音符写进一个长度为整数小节的循环缓冲（越界部分回绕到开头），所以波形严格周期；
- 混响/均衡都在频域做圆周卷积/圆周滤波，不破坏周期性（不在首尾加淡入淡出，避免循环处掉音量）；
- 响度用 ffmpeg ebur128 量，自动把每首拉到约 -18 LUFS、真峰值不超过 -1 dBFS；
- 编码后再用 ffmpeg 解回 PCM，检查循环接缝（边界跳变 / 包络连续 / 过零）与时长。
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np

SR = 48000
TAU = 2.0 * np.pi
ROOT = Path(__file__).resolve().parent.parent
AUDIO_DIR = ROOT / "art" / "audio"
TARGET_LUFS = -18.0
MAX_PEAK_DB = -1.0
CHOSEN = "bgm_nap_meadow"

FFMPEG = shutil.which("ffmpeg") or "/opt/homebrew/bin/ffmpeg"
FFPROBE = shutil.which("ffprobe") or "/opt/homebrew/bin/ffprobe"


def _artifacts_root() -> Path:
    for cand in (ROOT.parent / "loaf-line-artifacts", ROOT.parent.parent / "loaf-line-artifacts"):
        if cand.exists():
            return cand
    return ROOT.parent / "loaf-line-artifacts"


DEFAULT_OUT = _artifacts_root() / "bgm-candidates"


# —— 基础 ——


def midi_hz(midi: float) -> float:
    return 440.0 * (2.0 ** ((midi - 69.0) / 12.0))


def _attack(out: np.ndarray, sec: float) -> np.ndarray:
    n = min(int(SR * sec), len(out) // 2)
    if n > 1:
        out[:n] *= 0.5 - 0.5 * np.cos(np.pi * np.arange(n) / (n - 1))
    return out


def _release(out: np.ndarray, sec: float) -> np.ndarray:
    n = min(int(SR * sec), len(out) // 2)
    if n > 1:
        out[-n:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(n) / (n - 1))
    return out


def add_mono(buf: np.ndarray, start: int, wave: np.ndarray, gain: float) -> None:
    """把单声道波形按增益加到循环缓冲的 start 处，越界回绕（保证严格周期）。"""
    n = len(buf)
    length = len(wave)
    start %= n
    pos = 0
    while pos < length:
        take = min(n - start, length - pos)
        buf[start : start + take] += wave[pos : pos + take] * gain
        pos += take
        start = 0


# —— 音色 ——


def music_box(freq: float, dur: float, vel: float = 1.0, bright: float = 1.0) -> np.ndarray:
    """八音盒 / 铃：基频 + 少量不谐和泛音，指数衰减；高频少，不抢音效。"""
    n = int(SR * dur)
    t = np.arange(n) / SR
    decay = (523.25 / freq) ** 0.35
    out = np.zeros(n)
    for ratio, amp, tau in (
        (1.0, 1.0, 0.62),
        (2.0, 0.30 * bright, 0.40),
        (3.0, 0.15 * bright, 0.24),
        (4.02, 0.08 * bright, 0.16),
    ):
        out += amp * np.sin(TAU * freq * ratio * t + 0.07 * ratio) * np.exp(-t / (tau * decay))
    out += 0.18 * np.sin(TAU * freq * 2.002 * t + 0.5) * np.exp(-t / (0.30 * decay))
    out = _attack(out, 0.005)
    out = _release(out, min(0.05, dur * 0.2))
    return out * vel


def marimba(freq: float, dur: float, vel: float = 1.0, bright: float = 1.0) -> np.ndarray:
    """木琴 / 马林巴：木质短衰减，泛音比 1:3.93:9.6。"""
    n = int(SR * dur)
    t = np.arange(n) / SR
    decay = (523.25 / freq) ** 0.30
    out = np.sin(TAU * freq * t) * np.exp(-t / (0.34 * decay))
    out += 0.40 * bright * np.sin(TAU * freq * 3.93 * t + 0.3) * np.exp(-t / (0.095 * decay))
    out += 0.12 * bright * np.sin(TAU * freq * 9.6 * t) * np.exp(-t / (0.032 * decay))
    out = _attack(out, 0.004)
    out = _release(out, min(0.04, dur * 0.2))
    return out * vel


def pluck(freq: float, dur: float, vel: float = 1.0, bright: float = 1.0) -> np.ndarray:
    """软拨弦 / 卡林巴：谐波按 k^-1.7 衰减，高次谐波衰减更快（暖、不刺）。"""
    n = int(SR * dur)
    t = np.arange(n) / SR
    decay = (440.0 / freq) ** 0.35
    out = np.zeros(n)
    kmax = max(1, min(10, int(7000.0 / freq)))
    for k in range(1, kmax + 1):
        amp = 1.0 / (k**1.45)
        if k > 1:
            amp *= bright
        tau = 0.42 * decay / (0.45 + 0.32 * k)
        out += amp * np.sin(TAU * freq * k * t + 0.13 * k) * np.exp(-t / tau)
    out += 0.10 * np.sin(TAU * freq * 0.5 * t) * np.exp(-t / (0.22 * decay))
    out = _attack(out, 0.004)
    out = _release(out, min(0.05, dur * 0.2))
    return out * vel


def pad_chord(
    freqs: list[float], dur: float, vel: float = 1.0, attack: float = 1.25, release: float = 2.0
) -> np.ndarray:
    """柔和暖垫：微失谐双振荡 + 2/3 次泛音，慢起慢落。"""
    n = int(SR * dur)
    t = np.arange(n) / SR
    env = np.ones(n)
    a = min(n // 2, int(SR * attack))
    r = min(n // 2, int(SR * release))
    if a > 1:
        env[:a] = 0.5 - 0.5 * np.cos(np.pi * np.arange(a) / a)
    if r > 1:
        env[n - r :] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(r) / r)
    out = np.zeros(n)
    for i, f in enumerate(freqs):
        w = 1.0 if i == 0 else 0.72
        out += w * (
            np.sin(TAU * f * t + 0.3 * i)
            + 0.30 * np.sin(TAU * 2.0 * f * t + 0.7 * i)
            + 0.07 * np.sin(TAU * 3.0 * f * t + 1.1 * i)
        )
        out += w * 0.40 * np.sin(TAU * f * 1.004 * t + 1.3 + 0.4 * i)
    return out * env * vel / max(len(freqs), 1)


def bass_tone(freq: float, dur: float, vel: float = 1.0) -> np.ndarray:
    n = int(SR * dur)
    t = np.arange(n) / SR
    env = np.ones(n)
    a = min(n // 2, int(SR * 0.07))
    r = min(n // 2, int(SR * 0.40))
    if a > 1:
        env[:a] = 0.5 - 0.5 * np.cos(np.pi * np.arange(a) / a)
    if r > 1:
        env[n - r :] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(r) / r)
    out = (
        np.sin(TAU * freq * t)
        + 0.45 * np.sin(TAU * 2.0 * freq * t + 0.2)
        + 0.20 * np.sin(TAU * 3.0 * freq * t + 0.5)
    )
    return out * env * vel


def noise_bed(n: int, seed: int, level: float = 0.010, cutoff: float = 1300.0) -> np.ndarray:
    """很轻的暖噪声垫（像远处的风/叶声），整段长度就是循环长度，天然无缝。"""
    rng = np.random.default_rng(seed)
    out = np.zeros((2, n))
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    response = 1.0 / np.sqrt(1.0 + (freqs / cutoff) ** 2)
    response *= 1.0 / np.sqrt(1.0 + (freqs / (cutoff * 3.5)) ** 4)
    for ch in range(2):
        w = rng.standard_normal(n)
        w = np.fft.irfft(np.fft.rfft(w) * response, n=n)
        w *= level / max(float(np.sqrt(np.mean(w**2))), 1e-9)
        out[ch] = w
    return out


# —— 空间与音色塑形（全在频域做圆周处理，不破坏循环）——


def make_ir(seed: int, seconds: float = 1.6, tau: float = 0.30, cutoff: float = 3200.0) -> np.ndarray:
    rng = np.random.default_rng(seed)
    n = int(SR * seconds)
    t = np.arange(n) / SR
    env = np.exp(-t / tau)
    env[: int(SR * 0.014)] = 0.0
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    lowpass = 1.0 / np.sqrt(1.0 + (freqs / cutoff) ** 2)
    ir = np.zeros((2, n))
    for ch in range(2):
        w = rng.standard_normal(n) * env
        w = np.fft.irfft(np.fft.rfft(w) * lowpass, n=n)
        ir[ch] = w
    ir /= np.maximum(np.sqrt(np.sum(ir**2, axis=1, keepdims=True)), 1e-9)
    return ir


def circular_reverb(mix: np.ndarray, ir: np.ndarray, wet: float) -> np.ndarray:
    n = mix.shape[1]
    ir_p = np.zeros((2, n))
    ir_p[:, : ir.shape[1]] = ir
    spec = np.fft.rfft(mix, axis=1) * np.fft.rfft(ir_p, axis=1)
    return mix + wet * np.fft.irfft(spec, n=n, axis=1)


def gentle_eq(
    mix: np.ndarray,
    high_shelf_db: float = -3.2,
    shelf_start: float = 1600.0,
    shelf_full: float = 4200.0,
    lowcut: float = 38.0,
    air_cut: float = 8500.0,
) -> np.ndarray:
    """中高频压一点（不抢 Sfx），超低切干净，极高频收掉。"""
    n = mix.shape[1]
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    x = np.clip(
        np.log2(np.maximum(freqs, 1.0) / shelf_start) / np.log2(shelf_full / shelf_start), 0.0, 1.0
    )
    gain = 10.0 ** ((high_shelf_db * x * x) / 20.0)
    gain *= 1.0 / np.sqrt(1.0 + (lowcut / np.maximum(freqs, 1e-6)) ** 4)
    gain *= 1.0 / np.sqrt(1.0 + (freqs / air_cut) ** 4)
    return np.fft.irfft(np.fft.rfft(mix, axis=1) * gain, n=n, axis=1)


# —— 编曲数据 ——
# 音色：lead 是主旋律，arp 是拨弦分解和弦（卡林巴），pad 是暖垫，bass 是软低音。

CHORDS_TRACK1 = {
    "C": {"pad": [48, 52, 55, 64], "bass": 36, "arp": [60, 64, 67, 72, 76]},
    "G": {"pad": [43, 47, 50, 59], "bass": 43, "arp": [59, 62, 67, 71, 74]},
    "Am": {"pad": [45, 48, 52, 60], "bass": 45, "arp": [57, 60, 64, 69, 72]},
    "F": {"pad": [41, 45, 48, 57], "bass": 41, "arp": [57, 60, 65, 69, 72]},
}

TRACK1_LEAD = [
    # A 段
    (0, 0.0, 76, 1.0, 0.78), (0, 1.0, 79, 0.5, 0.70), (0, 1.5, 81, 0.5, 0.70), (0, 2.0, 79, 1.0, 0.85), (0, 3.0, 76, 1.0, 0.80),
    (1, 0.0, 74, 1.0, 0.85), (1, 1.0, 76, 0.5, 0.65), (1, 1.5, 74, 0.5, 0.65), (1, 2.0, 71, 1.5, 0.80),
    (2, 0.0, 72, 1.0, 0.85), (2, 1.0, 76, 0.5, 0.65), (2, 1.5, 79, 0.5, 0.70), (2, 2.0, 76, 1.0, 0.80), (2, 3.0, 74, 1.0, 0.75),
    (3, 0.0, 72, 0.5, 0.75), (3, 0.5, 74, 0.5, 0.65), (3, 1.0, 76, 1.0, 0.82), (3, 2.0, 74, 0.5, 0.62), (3, 2.5, 72, 1.5, 0.78),
    # A' 段
    (4, 0.0, 79, 0.5, 0.78), (4, 0.5, 81, 0.5, 0.70), (4, 1.0, 79, 0.5, 0.72), (4, 1.5, 76, 0.5, 0.65), (4, 2.0, 79, 1.0, 0.82), (4, 3.0, 76, 1.0, 0.76),
    (5, 0.0, 74, 0.5, 0.72), (5, 0.5, 76, 0.5, 0.68), (5, 1.0, 79, 1.0, 0.80), (5, 2.0, 76, 0.5, 0.65), (5, 2.5, 74, 0.5, 0.62), (5, 3.0, 71, 1.0, 0.74),
    (6, 0.0, 72, 1.0, 0.82), (6, 1.0, 76, 0.5, 0.66), (6, 1.5, 79, 0.5, 0.70), (6, 2.0, 81, 1.0, 0.80), (6, 3.0, 79, 1.0, 0.74),
    (7, 0.0, 76, 0.5, 0.70), (7, 0.5, 74, 0.5, 0.64), (7, 1.0, 72, 1.0, 0.76), (7, 2.0, 74, 2.0, 0.72),
    # B 段（更疏、更困）
    (8, 0.0, 76, 1.5, 0.80), (8, 1.5, 74, 0.5, 0.62), (8, 2.0, 72, 2.0, 0.76),
    (9, 0.0, 74, 1.0, 0.74), (9, 1.0, 71, 1.0, 0.70), (9, 2.0, 74, 1.0, 0.72), (9, 3.0, 76, 1.0, 0.74),
    (10, 0.0, 72, 1.5, 0.78), (10, 1.5, 76, 0.5, 0.64), (10, 2.0, 81, 2.0, 0.72),
    (11, 0.0, 79, 1.0, 0.72), (11, 1.0, 76, 1.0, 0.68), (11, 2.0, 74, 1.0, 0.64), (11, 3.0, 72, 1.0, 0.68),
    (11, 3.5, 74, 0.5, 0.60),
]

CHORDS_TRACK2 = {
    "F": {"pad": [53, 57, 60, 65], "bass": 41, "arp": [57, 60, 65, 69, 72]},
    "C": {"pad": [48, 52, 55, 60], "bass": 36, "arp": [55, 60, 64, 67, 72]},
    "Dm": {"pad": [50, 53, 57, 62], "bass": 38, "arp": [57, 62, 65, 69, 74]},
    "Bb": {"pad": [46, 50, 53, 58], "bass": 34, "arp": [53, 58, 62, 65, 70]},
}

TRACK2_LEAD = [
    (0, 0.0, 72, 1.0, 0.85), (0, 1.0, 69, 0.5, 0.62), (0, 1.5, 65, 0.5, 0.60), (0, 2.0, 69, 1.0, 0.75), (0, 3.0, 72, 1.0, 0.72),
    (1, 0.0, 67, 1.0, 0.78), (1, 1.0, 64, 0.5, 0.60), (1, 1.5, 67, 0.5, 0.60), (1, 2.0, 72, 1.5, 0.74),
    (2, 0.0, 74, 1.0, 0.82), (2, 1.0, 69, 0.5, 0.60), (2, 1.5, 65, 0.5, 0.58), (2, 2.0, 69, 1.0, 0.74), (2, 3.0, 72, 1.0, 0.70),
    (3, 0.0, 70, 1.0, 0.78), (3, 1.0, 74, 0.5, 0.64), (3, 1.5, 72, 0.5, 0.60), (3, 2.0, 69, 2.0, 0.72),
    (4, 0.0, 72, 0.5, 0.74), (4, 0.5, 74, 0.5, 0.66), (4, 1.0, 72, 1.0, 0.76), (4, 2.0, 69, 0.5, 0.62), (4, 2.5, 67, 0.5, 0.60), (4, 3.0, 65, 1.0, 0.72),
    (5, 0.0, 67, 1.0, 0.76), (5, 1.0, 72, 0.5, 0.64), (5, 1.5, 76, 0.5, 0.68), (5, 2.0, 74, 1.0, 0.76), (5, 3.0, 72, 1.0, 0.70),
    (6, 0.0, 69, 0.5, 0.68), (6, 0.5, 72, 0.5, 0.64), (6, 1.0, 74, 1.0, 0.78), (6, 2.0, 77, 1.0, 0.76), (6, 3.0, 74, 1.0, 0.70),
    (7, 0.0, 72, 1.0, 0.76), (7, 1.0, 70, 0.5, 0.62), (7, 1.5, 69, 0.5, 0.60), (7, 2.0, 67, 2.0, 0.70),
    (8, 0.0, 77, 1.0, 0.80), (8, 1.0, 72, 0.5, 0.62), (8, 1.5, 69, 0.5, 0.58), (8, 2.0, 72, 2.0, 0.72),
    (9, 0.0, 76, 1.0, 0.78), (9, 1.0, 74, 0.5, 0.62), (9, 1.5, 72, 0.5, 0.58), (9, 2.0, 67, 2.0, 0.70),
    (10, 0.0, 65, 0.5, 0.60), (10, 0.5, 69, 0.5, 0.60), (10, 1.0, 74, 1.0, 0.78), (10, 2.0, 69, 1.0, 0.70), (10, 3.0, 72, 1.0, 0.70),
    (11, 0.0, 70, 1.0, 0.74), (11, 1.0, 69, 1.0, 0.68), (11, 2.0, 67, 1.0, 0.64), (11, 3.0, 65, 1.0, 0.68),
    (11, 3.5, 69, 0.5, 0.60),
]

CHORDS_TRACK3 = {
    "G": {"pad": [55, 59, 62, 71], "bass": 43, "arp": [59, 62, 67, 71, 74]},
    "D": {"pad": [50, 54, 57, 66], "bass": 38, "arp": [57, 62, 66, 69, 74]},
    "Em": {"pad": [52, 55, 59, 67], "bass": 40, "arp": [59, 64, 67, 71, 76]},
    "C": {"pad": [48, 52, 55, 64], "bass": 36, "arp": [60, 64, 67, 72, 76]},
}

TRACK3_LEAD = [
    (0, 0.0, 71, 1.0, 0.82), (0, 1.0, 74, 0.5, 0.64), (0, 1.5, 76, 0.5, 0.66), (0, 2.0, 74, 1.0, 0.78), (0, 3.0, 71, 1.0, 0.72),
    (1, 0.0, 69, 1.0, 0.78), (1, 1.0, 71, 0.5, 0.62), (1, 1.5, 69, 0.5, 0.60), (1, 2.0, 74, 1.5, 0.74),
    (2, 0.0, 76, 1.0, 0.80), (2, 1.0, 74, 0.5, 0.62), (2, 1.5, 71, 0.5, 0.60), (2, 2.0, 74, 1.0, 0.74), (2, 3.0, 76, 1.0, 0.72),
    (3, 0.0, 74, 1.0, 0.76), (3, 1.0, 71, 0.5, 0.60), (3, 1.5, 69, 0.5, 0.58), (3, 2.0, 67, 2.0, 0.70),
    (4, 0.0, 71, 0.5, 0.72), (4, 0.5, 74, 0.5, 0.64), (4, 1.0, 71, 0.5, 0.66), (4, 1.5, 69, 0.5, 0.60), (4, 2.0, 71, 1.0, 0.74), (4, 3.0, 74, 1.0, 0.74),
    (5, 0.0, 76, 1.0, 0.78), (5, 1.0, 74, 0.5, 0.62), (5, 1.5, 71, 0.5, 0.60), (5, 2.0, 69, 1.0, 0.72), (5, 3.0, 71, 1.0, 0.68),
    (6, 0.0, 71, 1.0, 0.76), (6, 1.0, 76, 1.0, 0.74), (6, 2.0, 74, 0.5, 0.62), (6, 2.5, 71, 0.5, 0.58), (6, 3.0, 69, 1.0, 0.68),
    (7, 0.0, 67, 1.0, 0.74), (7, 1.0, 69, 0.5, 0.60), (7, 1.5, 71, 0.5, 0.62), (7, 2.0, 74, 1.0, 0.74), (7, 3.0, 71, 1.0, 0.68),
    (8, 0.0, 74, 1.0, 0.76), (8, 1.0, 71, 1.0, 0.68), (8, 2.0, 69, 1.0, 0.70), (8, 3.0, 71, 1.0, 0.70),
    (9, 0.0, 69, 1.5, 0.76), (9, 1.5, 67, 0.5, 0.58), (9, 2.0, 69, 1.0, 0.70), (9, 3.0, 71, 1.0, 0.68),
    (10, 0.0, 76, 1.5, 0.76), (10, 1.5, 74, 0.5, 0.62), (10, 2.0, 71, 2.0, 0.68),
    (11, 0.0, 69, 1.0, 0.70), (11, 1.0, 71, 1.0, 0.66), (11, 2.0, 67, 1.0, 0.68),
    (11, 3.0, 69, 0.5, 0.62), (11, 3.62, 71, 0.5, 0.64),
]

TRACKS = [
    {
        "name": "bgm_nap_meadow",
        "title": "午后草垫（C 大调 · 88 BPM）",
        "bpm": 88.0,
        "bars": 12,
        "prog": ["C", "G", "Am", "F"],
        "chords": CHORDS_TRACK1,
        "lead": TRACK1_LEAD,
        "lead_kind": "music_box",
        "lead_gain": 0.360,
        "lead_bright": 1.20,
        "lead_octave": 0.13,
        "arp_gain": 0.210,
        "arp_patterns": [
            [(0.0, 0, 0.85), (1.5, 2, 0.55), (2.5, 1, 0.60), (3.0, 3, 0.50)],
            [(0.0, 0, 0.80), (1.0, 1, 0.50), (2.5, 2, 0.60), (3.5, 4, 0.42)],
        ],
        "pad_gain": 0.165,
        "bass_gain": 0.072,
        "noise": 0.0095,
        "reverb_wet": 0.20,
        "high_shelf_db": -1.4,
        "sparkle": 0.0,
    },
    {
        "name": "bgm_forest_sway",
        "title": "森林摇椅（F 大调 · 80 BPM）",
        "bpm": 80.0,
        "bars": 12,
        "prog": ["F", "C", "Dm", "Bb"],
        "chords": CHORDS_TRACK2,
        "lead": TRACK2_LEAD,
        "lead_kind": "marimba",
        "lead_gain": 0.360,
        "lead_bright": 1.50,
        "lead_octave": 0.18,
        "arp_gain": 0.210,
        "arp_patterns": [
            [(0.0, 0, 0.80), (1.5, 2, 0.55), (2.5, 1, 0.55), (3.5, 3, 0.42)],
            [(0.0, 0, 0.78), (1.0, 1, 0.48), (2.0, 2, 0.52), (3.0, 4, 0.40)],
        ],
        "pad_gain": 0.185,
        "bass_gain": 0.076,
        "noise": 0.0110,
        "reverb_wet": 0.22,
        "high_shelf_db": -1.4,
        "sparkle": 0.055,
    },
    {
        "name": "bgm_puddle_pluck",
        "title": "水洼拨弦（G 大调 · 92 BPM · 轻摇摆）",
        "bpm": 92.0,
        "bars": 12,
        "prog": ["G", "D", "Em", "C"],
        "chords": CHORDS_TRACK3,
        "lead": TRACK3_LEAD,
        "lead_kind": "pluck",
        "lead_gain": 0.360,
        "lead_bright": 1.15,
        "lead_octave": 0.14,
        "arp_gain": 0.210,
        "arp_patterns": [
            [
                (0.0, 0, 0.80),
                (0.62, 2, 0.50),
                (1.62, 1, 0.55),
                (2.62, 3, 0.45),
                (3.0, 2, 0.50),
                (3.62, 4, 0.38),
            ],
            [
                (0.0, 1, 0.78),
                (0.62, 0, 0.48),
                (1.62, 2, 0.52),
                (2.0, 3, 0.48),
                (2.62, 4, 0.40),
                (3.62, 2, 0.36),
            ],
        ],
        "pad_gain": 0.160,
        "bass_gain": 0.070,
        "noise": 0.0090,
        "reverb_wet": 0.19,
        "high_shelf_db": -1.4,
        "sparkle": 0.085,
    },
]


def _lead_fn(kind: str):
    if kind == "marimba":
        return marimba
    if kind == "pluck":
        return pluck
    return music_box


def render(spec: dict, seed: int) -> np.ndarray:
    bpm = float(spec["bpm"])
    bars = int(spec["bars"])
    beat = 60.0 / bpm * SR
    bar_len = beat * 4.0
    n = int(round(bar_len * bars))
    mix = np.zeros((2, n))
    chords = spec["chords"]
    prog = spec["prog"]
    lead_fn = _lead_fn(spec["lead_kind"])

    for b in range(bars):
        chord = chords[prog[b % len(prog)]]
        bar_start = int(round(b * bar_len))

        # 暖垫：一整个小节再多一点（释放尾巴叠进下一小节），左右声道微失谐铺开
        pad_dur = bar_len / SR * 1.32
        pad_freqs = [midi_hz(m) for m in chord["pad"]]
        pad_l = pad_chord(pad_freqs, pad_dur, 1.0, attack=1.25, release=2.0)
        pad_r = pad_chord(pad_freqs, pad_dur, 1.0, attack=1.35, release=2.0)
        add_mono(mix[0], bar_start, pad_l, spec["pad_gain"] * 0.80)
        add_mono(mix[1], bar_start, pad_r, spec["pad_gain"] * 0.80)

        # 低音
        bass_dur = bar_len / SR * 0.96
        bass = bass_tone(midi_hz(chord["bass"]), bass_dur)
        add_mono(mix[0], bar_start, bass, spec["bass_gain"] * 0.5)
        add_mono(mix[1], bar_start, bass, spec["bass_gain"] * 0.5)

        # 拨弦分解和弦
        pattern = spec["arp_patterns"][b % len(spec["arp_patterns"])]
        arp_notes = chord["arp"]
        for beat_off, idx, vel in pattern:
            midi = arp_notes[idx % len(arp_notes)]
            start = bar_start + beat_off * beat
            wave = pluck(midi_hz(midi), 1.45, vel=vel, bright=0.75)
            pan = -0.30 + 0.15 * (idx % 4)
            _place_panned(mix, start, wave, spec["arp_gain"], pan)

    # 主旋律（音符可跨小节；循环缓冲回绕，尾部自然接到开头）
    for bar, beat_off, midi, dur_beats, vel in spec["lead"]:
        start = bar * bar_len + beat_off * beat
        dur = max(dur_beats * 60.0 / bpm + 0.9, 1.1)
        wave = lead_fn(midi_hz(midi), dur, vel=vel, bright=spec["lead_bright"])
        _place_panned(mix, start, wave, spec["lead_gain"], 0.06)
        ## 高八度八音盒很轻地跟着主旋律（只添一点亮片感，不另外加音符）
        octave = float(spec.get("lead_octave", 0.0))
        if octave > 0.0:
            twinkle = music_box(midi_hz(midi + 12), min(dur, 1.5), vel=vel * 0.7, bright=0.9)
            _place_panned(mix, start, twinkle, spec["lead_gain"] * octave, -0.14)

    # 可选：高音八音盒点缀（每两小节的第 4 拍后半拍）
    sparkle = float(spec.get("sparkle", 0.0))
    if sparkle > 0.0:
        for b in range(0, bars, 2):
            chord = chords[prog[b % len(prog)]]
            midi = chord["arp"][-1] + 12
            start = b * bar_len + 3.5 * beat
            wave = music_box(midi_hz(midi), 1.6, vel=0.75, bright=0.7)
            _place_panned(mix, start, wave, sparkle, 0.22)

    # 暖噪声垫 + 混响 + 高频收敛
    mix += noise_bed(n, seed, level=float(spec.get("noise", 0.01)))
    mix = circular_reverb(mix, make_ir(seed + 1), wet=float(spec.get("reverb_wet", 0.2)))
    mix = gentle_eq(mix, high_shelf_db=float(spec.get("high_shelf_db", -3.2)))
    mix -= mix.mean(axis=1, keepdims=True)
    return mix


def _place_panned(mix: np.ndarray, start: float, wave: np.ndarray, gain: float, pan: float) -> None:
    angle = (pan + 1.0) * 0.25 * np.pi
    add_mono(mix[0], int(round(start)), wave, gain * np.cos(angle))
    add_mono(mix[1], int(round(start)), wave, gain * np.sin(angle))


# —— 编码 / 测量 / 检查 ——


_ENCODER: str = ""


def _pick_encoder() -> str:
    """选 OGG Vorbis 编码路径：libvorbis（首选，质量最好）→ ffmpeg 原生 vorbis 兜底。

    本机 ffmpeg 没编入 libvorbis 封装，所以用系统头文件/库现编一个 60 行小助手
    （scripts/ogg_encode.c）；没装 libvorbis 开发文件的机器自动退回 ffmpeg 自带编码器。
    """
    global _ENCODER
    if _ENCODER:
        return _ENCODER
    exe = _build_vorbis_helper()
    if exe is not None:
        _ENCODER = "helper:" + exe
        return _ENCODER
    proc = subprocess.run([FFMPEG, "-hide_banner", "-encoders"], capture_output=True, text=True)
    _ENCODER = "ffmpeg_libvorbis" if "libvorbis" in proc.stdout else "ffmpeg_vorbis"
    return _ENCODER


def _build_vorbis_helper() -> str | None:
    src = Path(__file__).resolve().parent / "ogg_encode.c"
    cc = shutil.which("cc") or shutil.which("clang") or shutil.which("gcc")
    if cc is None or not src.exists():
        return None
    flags: list[str] = []
    pkg = shutil.which("pkg-config")
    if pkg is not None:
        res = subprocess.run(
            [pkg, "--cflags", "--libs", "vorbisenc", "ogg"], capture_output=True, text=True
        )
        if res.returncode == 0:
            flags = res.stdout.split()
    exe = Path(tempfile.mkdtemp(prefix="loaf_bgm_enc_")) / "ogg_encode"
    ## pkg-config 的 vorbisenc.pc 只给 -lvorbisenc，-lvorbis 要自己补上
    cmd = [cc, "-O2", "-o", str(exe), str(src), *flags, "-lvorbis", "-lvorbisenc", "-logg"]
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0 or not exe.exists():
        return None
    return str(exe)


def encode_ogg(pcm: np.ndarray, out_path: Path, quality: int = 5) -> None:
    raw = out_path.with_suffix(".f32.tmp")
    np.ascontiguousarray(pcm.T.astype("<f4")).tofile(raw)
    backend = _pick_encoder()
    if backend.startswith("helper:"):
        subprocess.run(
            [backend.split(":", 1)[1], str(raw), str(out_path), str(SR), "2", f"{quality / 10.0:.2f}"],
            check=True,
        )
    else:
        if backend == "ffmpeg_libvorbis":
            enc = ["-c:a", "libvorbis", "-q:a", str(quality)]
        else:
            enc = ["-c:a", "vorbis", "-strict", "-2", "-q:a", str(quality)]
        subprocess.run(
            [
                FFMPEG, "-y", "-hide_banner", "-loglevel", "error",
                "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", str(raw),
                *enc, "-ar", str(SR), "-ac", "2", str(out_path),
            ],
            check=True,
        )
    raw.unlink(missing_ok=True)


def decode_ogg(path: Path) -> np.ndarray:
    proc = subprocess.run(
        [
            FFMPEG, "-v", "error", "-i", str(path),
            "-f", "f32le", "-ac", "2", "-ar", str(SR), "-",
        ],
        capture_output=True,
        check=True,
    )
    return np.frombuffer(proc.stdout, dtype="<f4").reshape(-1, 2).astype(np.float64)


def measure_loudness(path: Path) -> dict:
    proc = subprocess.run(
        [
            FFMPEG, "-hide_banner", "-nostats", "-i", str(path),
            "-af", "ebur128=peak=true", "-f", "null", "-",
        ],
        capture_output=True,
        text=True,
    )
    err = proc.stderr
    summary = err[err.rfind("Summary:") :] if "Summary:" in err else err
    out = {"lufs": float("nan"), "peak_db": float("nan"), "lra": float("nan")}
    m = re.search(r"I:\s+(-?[\d.]+)\s+LUFS", summary)
    if m:
        out["lufs"] = float(m.group(1))
    m = re.search(r"Peak:\s+(-?[\d.]+)\s+dBFS", summary)
    if m:
        out["peak_db"] = float(m.group(1))
    m = re.search(r"LRA:\s+(-?[\d.]+)\s+LU", summary)
    if m:
        out["lra"] = float(m.group(1))
    return out


def probe_audio(path: Path) -> dict:
    proc = subprocess.run(
        [
            FFPROBE, "-v", "error", "-show_entries",
            "format=duration,bit_rate:stream=codec_name,sample_rate,channels",
            "-of", "json", str(path),
        ],
        capture_output=True,
        text=True,
        check=True,
    )
    info = json.loads(proc.stdout)
    fmt = info.get("format", {})
    stream = (info.get("streams") or [{}])[0]
    return {
        "duration": round(float(fmt.get("duration", 0.0)), 2),
        "bitrate_kbps": round(float(fmt.get("bit_rate", 0.0)) / 1000.0, 1),
        "codec": stream.get("codec_name", ""),
        "sample_rate": int(stream.get("sample_rate", 0)),
        "channels": int(stream.get("channels", 0)),
    }


def loop_report(pcm: np.ndarray) -> dict:
    """循环接缝检查：边界跳变不超过普通相邻采样差、包络无台阶、接缝处自然过零。"""
    mono = pcm.mean(axis=1)
    n = len(mono)
    abs_mono = np.abs(mono)
    diffs = np.abs(np.diff(mono))
    jump = float(abs(mono[0] - mono[-1]))
    p99 = float(np.percentile(diffs, 99.0))
    p999 = float(np.percentile(diffs, 99.9))
    rms_all = float(np.sqrt(np.mean(mono**2)))
    ## 用 0.75s 窗口（约一拍）比接缝两侧平均能量：不要求逐采样等幅（音乐本来就有起音），
    ## 只看循环点没有「突然变响/变哑」的台阶
    win = int(SR * 0.75)
    rms_before = float(np.sqrt(np.mean(mono[-win:] ** 2)))
    rms_after = float(np.sqrt(np.mean(mono[:win] ** 2)))
    rms_ratio = rms_after / max(rms_before, 1e-9)
    # 接缝处一阶差分与 99 分位比较（越小越顺）
    jump_ratio = jump / max(rms_all, 1e-9)
    # 接缝处的二阶差分（「折角」）与全曲 99.9 分位比较：没有咔嗒声的突变
    d2 = np.abs(np.diff(mono, n=2))
    seam_d2 = max(
        float(abs(mono[1] - 2.0 * mono[0] + mono[-1])),
        float(abs(mono[0] - 2.0 * mono[-1] + mono[-2])),
    )
    d2_p999 = float(np.percentile(d2, 99.9))
    # 接缝 ±5ms 内发生过零（波形在自然振荡，不是直流/静音台阶）
    edge = int(SR * 0.005)
    around = np.concatenate([mono[-edge:], mono[:edge]])
    zero_crossings = int(np.sum(np.signbit(around[1:]) != np.signbit(around[:-1])))
    zero_near = zero_crossings >= 1
    # 头尾 1s 的频带重心（和声/音色应连续，无突然变亮/变暗）
    h = int(SR * 1.0)

    def centroid(x: np.ndarray) -> float:
        spec = np.abs(np.fft.rfft(x * np.hanning(len(x)))) ** 2
        freqs = np.fft.rfftfreq(len(x), 1.0 / SR)
        return float(np.sum(freqs * spec) / max(np.sum(spec), 1e-12))

    c_head = centroid(mono[:h])
    c_tail = centroid(mono[-h:])
    centroid_ratio = c_head / max(c_tail, 1e-9)
    return {
        "boundary_jump": round(jump, 5),
        "boundary_jump_over_rms": round(jump_ratio, 4),
        "sample_delta_p99": round(p99, 5),
        "sample_delta_p999": round(p999, 5),
        "jump_within_p99": bool(jump <= p99),
        "seam_d2": round(seam_d2, 5),
        "seam_d2_p999": round(d2_p999, 5),
        "seam_d2_within_p999": bool(seam_d2 <= d2_p999),
        "rms_ratio_across_boundary": round(rms_ratio, 3),
        "zero_crossings_near_boundary": zero_crossings,
        "zero_cross_near_boundary": bool(zero_near),
        "centroid_head_hz": round(c_head, 1),
        "centroid_tail_hz": round(c_tail, 1),
        "centroid_ratio_head_tail": round(centroid_ratio, 2),
        "seamless": bool(
            jump <= p99
            and seam_d2 <= d2_p999
            and 0.66 <= rms_ratio <= 1.5
            and zero_near
            and 0.6 <= centroid_ratio <= 1.6
        ),
    }


def band_energy(pcm: np.ndarray) -> dict:
    mono = pcm.mean(axis=1)
    n = len(mono)
    spec = np.abs(np.fft.rfft(mono)) ** 2
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    total = max(float(np.sum(spec)), 1e-12)
    bands = {
        "sub_20_200": (20.0, 200.0),
        "lowmid_200_800": (200.0, 800.0),
        "mid_800_2500": (800.0, 2500.0),
        "high_2500_6000": (2500.0, 6000.0),
        "air_6000_12000": (6000.0, 12000.0),
    }
    out = {}
    for key, (lo, hi) in bands.items():
        mask = (freqs >= lo) & (freqs < hi)
        out[key] = round(100.0 * float(np.sum(spec[mask])) / total, 1)
    return out


def build_track(spec: dict, out_dir: Path, seed: int, quality: int) -> dict:
    pcm = render(spec, seed)
    peak = float(np.max(np.abs(pcm)))
    pcm *= (10.0 ** (-3.0 / 20.0)) / max(peak, 1e-9)
    out_path = out_dir / (spec["name"] + ".ogg")
    loud = {"lufs": float("nan"), "peak_db": float("nan")}
    for _ in range(4):
        encode_ogg(pcm, out_path, quality)
        loud = measure_loudness(out_path)
        delta = TARGET_LUFS - loud["lufs"]
        headroom = MAX_PEAK_DB - loud["peak_db"]
        gain = min(delta, headroom)
        if abs(gain) < 0.1:
            break
        pcm *= 10.0 ** (gain / 20.0)
    loud = measure_loudness(out_path)
    decoded = decode_ogg(out_path)
    loop = loop_report(decoded)
    bands = band_energy(decoded)
    info = probe_audio(out_path)
    return {
        "name": spec["name"],
        "title": spec["title"],
        "path": str(out_path),
        "expected_samples": int(pcm.shape[1]),
        "decoded_samples": int(decoded.shape[0]),
        "length_ok": bool(abs(int(decoded.shape[0]) - int(pcm.shape[1])) <= 16),
        "lufs": loud["lufs"],
        "peak_db": loud["peak_db"],
        "lra": loud["lra"],
        "duration": info["duration"],
        "bitrate_kbps": info["bitrate_kbps"],
        "codec": info["codec"],
        "sample_rate": info["sample_rate"],
        "channels": info["channels"],
        "loop": loop,
        "bands_pct": bands,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT, help="候选 ogg 输出目录")
    parser.add_argument("--quality", type=int, default=5, help="libvorbis -q:a（默认 5 ≈ 160kbps）")
    parser.add_argument("--seed", type=int, default=20261216)
    parser.add_argument("--no-copy", action="store_true", help="不把选中曲复制到 art/audio")
    args = parser.parse_args()

    if not shutil.which(FFMPEG):
        print("ffmpeg not found", file=sys.stderr)
        return 1
    out_dir: Path = args.out
    out_dir.mkdir(parents=True, exist_ok=True)
    print(f"ogg encoder backend: {_pick_encoder()}")

    results = []
    for i, spec in enumerate(TRACKS):
        res = build_track(spec, out_dir, args.seed + i * 17, args.quality)
        results.append(res)
        print(f"\n== {res['name']} · {res['title']}")
        print(
            f"   {res['duration']}s  {res['codec']} {res['sample_rate']}Hz x{res['channels']}  "
            f"{res['bitrate_kbps']}kbps  samples {res['decoded_samples']} (expect {res['expected_samples']}, ok={res['length_ok']})"
        )
        print(f"   LUFS {res['lufs']:.1f}  true-peak {res['peak_db']:.1f} dBFS  LRA {res['lra']:.1f}")
        lp = res["loop"]
        print(
            f"   loop: jump={lp['boundary_jump']} (over rms {lp['boundary_jump_over_rms']}, p99={lp['sample_delta_p99']}, "
            f"within_p99={lp['jump_within_p99']})  d2={lp['seam_d2']}<=p999 {lp['seam_d2_p999']} "
            f"({lp['seam_d2_within_p999']})  rms_ratio={lp['rms_ratio_across_boundary']}  "
            f"zero_cross_near={lp['zero_cross_near_boundary']}  centroid {lp['centroid_head_hz']}→{lp['centroid_tail_hz']}Hz "
            f"(x{lp['centroid_ratio_head_tail']})  seamless={lp['seamless']}"
        )
        print(f"   bands% {res['bands_pct']}")

    ok = True
    for res in results:
        reasons = []
        if not (-20.0 <= res["lufs"] <= -16.0):
            reasons.append(f"lufs {res['lufs']:.1f} out of -20..-16")
        if res["peak_db"] > MAX_PEAK_DB + 0.05:
            reasons.append(f"peak {res['peak_db']:.1f} > {MAX_PEAK_DB}")
        if not res["loop"]["seamless"]:
            reasons.append("loop seam not seamless")
        if not res["length_ok"]:
            reasons.append("decoded length mismatch")
        if res["codec"] != "vorbis" or res["sample_rate"] != SR or res["channels"] != 2:
            reasons.append("codec/format mismatch")
        if reasons:
            ok = False
            print(f"FAIL {res['name']}: {'; '.join(reasons)}")

    chosen = next((r for r in results if r["name"] == CHOSEN), None)
    if chosen is None:
        ok = False
        print(f"FAIL chosen track {CHOSEN} not built")
    elif not args.no_copy:
        AUDIO_DIR.mkdir(parents=True, exist_ok=True)
        dest = AUDIO_DIR / (chosen["name"] + ".ogg")
        shutil.copyfile(chosen["path"], dest)
        print(f"\ncopied {chosen['name']}.ogg → {dest} ({dest.stat().st_size} bytes)")

    manifest = {
        "chosen": CHOSEN,
        "target_lufs": TARGET_LUFS,
        "max_peak_db": MAX_PEAK_DB,
        "tracks": results,
    }
    (out_dir / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2))
    print(f"\nmanifest → {out_dir / 'manifest.json'}")
    print("OK" if ok else "FAILED")
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
