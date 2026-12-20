#!/usr/bin/env python3
"""Procedural SFX generator: a royalty-free base kit of UI / gameplay sounds (numpy + scipy).

Usage:
    python3 tools/sfxgen/sfxgen.py [--out assets/audio/sfx] [--only coin,jump] [--list]

Every file is mono 16-bit 44.1 kHz WAV, peak-normalised to -3 dBFS. No samples, no licences:
everything is synthesised from oscillators and filtered noise, so the output is yours to use.
"""

from __future__ import annotations

import argparse
import wave
from pathlib import Path

import numpy as np
from scipy import signal

SR = 44100
PEAK_DB = -3.0


# --- primitives -----------------------------------------------------------------------------

def t_axis(dur: float) -> np.ndarray:
    return np.arange(int(SR * dur), dtype=np.float64) / SR


def phase_of(freq) -> np.ndarray:
    """Phase (radians) from a scalar or per-sample frequency array."""
    f = np.asarray(freq, dtype=np.float64)
    if f.ndim == 0:
        f = np.full(1, float(f))
    return 2.0 * np.pi * np.cumsum(f) / SR


def sine(freq, dur: float) -> np.ndarray:
    return np.sin(phase_of(freq if np.ndim(freq) else np.full(int(SR * dur), float(freq))))


def tri(freq, dur: float) -> np.ndarray:
    ph = phase_of(freq if np.ndim(freq) else np.full(int(SR * dur), float(freq)))
    return 2.0 / np.pi * np.arcsin(np.sin(ph))


def soft_square(freq, dur: float, drive: float = 3.0) -> np.ndarray:
    ph = phase_of(freq if np.ndim(freq) else np.full(int(SR * dur), float(freq)))
    return np.tanh(np.sin(ph) * drive)


def saw(freq, dur: float) -> np.ndarray:
    ph = phase_of(freq if np.ndim(freq) else np.full(int(SR * dur), float(freq)))
    return 2.0 * ((ph / (2.0 * np.pi)) % 1.0) - 1.0


def chirp(f0: float, f1: float, dur: float, curve: float = 1.0) -> np.ndarray:
    """Exponential-ish frequency sweep f0 -> f1 over dur seconds."""
    n = int(SR * dur)
    x = np.linspace(0.0, 1.0, n) ** curve
    return f0 * (f1 / f0) ** x


def white(dur: float, seed: int = 0) -> np.ndarray:
    rng = np.random.default_rng(seed)
    return rng.uniform(-1.0, 1.0, int(SR * dur))


def lowpass(x: np.ndarray, cutoff: float, order: int = 2) -> np.ndarray:
    sos = signal.butter(order, min(cutoff, SR * 0.45) / (SR / 2), "low", output="sos")
    return signal.sosfilt(sos, x)


def highpass(x: np.ndarray, cutoff: float, order: int = 2) -> np.ndarray:
    sos = signal.butter(order, min(cutoff, SR * 0.45) / (SR / 2), "high", output="sos")
    return signal.sosfilt(sos, x)


def bandpass(x: np.ndarray, lo: float, hi: float, order: int = 2) -> np.ndarray:
    sos = signal.butter(order, [lo / (SR / 2), min(hi, SR * 0.45) / (SR / 2)], "band", output="sos")
    return signal.sosfilt(sos, x)


def decay(n: int, tau: float) -> np.ndarray:
    return np.exp(-np.arange(n) / (SR * tau))


def attack(n: int, seconds: float) -> np.ndarray:
    a = max(int(SR * seconds), 1)
    env = np.ones(n)
    env[: min(a, n)] = np.linspace(0.0, 1.0, min(a, n))
    return env


def place(total_dur: float, parts: list[tuple[float, np.ndarray]]) -> np.ndarray:
    """Mix (start_time, samples) parts into a buffer of total_dur seconds."""
    buf = np.zeros(int(SR * total_dur) + 1)
    for start, x in parts:
        i = int(SR * start)
        j = min(i + len(x), len(buf))
        buf[i:j] += x[: j - i]
    return buf[: int(SR * total_dur)]


def fade_edges(x: np.ndarray, fade: float = 0.004) -> np.ndarray:
    n = max(int(SR * fade), 1)
    n = min(n, len(x) // 2)
    if n > 0:
        x[:n] *= np.linspace(0.0, 1.0, n)
        x[-n:] *= np.linspace(1.0, 0.0, n)
    return x


def norm(x: np.ndarray) -> np.ndarray:
    peak = float(np.max(np.abs(x))) or 1.0
    return x / peak * (10.0 ** (PEAK_DB / 20.0))



# --- sounds ---------------------------------------------------------------------------------

def ui_click() -> np.ndarray:
    t = t_axis(0.05)
    body = np.sin(phase_of(1600 * np.exp(-t * 40) + 500)) * decay(len(t), 0.012)
    click = highpass(white(0.05, 1), 3000) * decay(len(t), 0.003) * 0.5
    return fade_edges(norm(body + click))


def ui_hover() -> np.ndarray:
    t = t_axis(0.035)
    body = np.sin(2 * np.pi * 2200 * t) * decay(len(t), 0.012)
    return fade_edges(norm(body))


def ui_back() -> np.ndarray:
    t = t_axis(0.16)
    f = np.where(t < 0.07, 880.0, 587.0)
    body = tri(f, 0.16) * decay(len(t), 0.09)
    return fade_edges(norm(lowpass(body, 3000)))


def ui_confirm() -> np.ndarray:
    x = place(0.28, [(0.0, note(659.25, 0.09, "tri", 0.10)), (0.07, note(987.77, 0.2, "tri", 0.12))])
    return fade_edges(norm(x), 0.002)


def coin() -> np.ndarray:
    a = soft_square(987.77, 0.075, 2.0) * decay(int(SR * 0.075), 0.05)
    b = soft_square(1318.51, 0.26, 2.0) * decay(int(SR * 0.26), 0.11)
    x = place(0.36, [(0.0, a), (0.07, b)])
    return fade_edges(norm(highpass(x, 300)), 0.002)


def jump() -> np.ndarray:
    t = t_axis(0.17)
    f = chirp(260.0, 720.0, 0.17, 0.8)
    body = tri(f, 0.17) * decay(len(t), 0.12) * attack(len(t), 0.006)
    return fade_edges(norm(body))


def land() -> np.ndarray:
    t = t_axis(0.16)
    thump = np.sin(phase_of(chirp(150.0, 48.0, 0.16))) * decay(len(t), 0.05)
    dust = lowpass(white(0.16, 2), 900) * decay(len(t), 0.03) * 0.6
    return fade_edges(norm(thump + dust))


def footstep() -> np.ndarray:
    t = t_axis(0.085)
    x = bandpass(white(0.085, 3), 180, 1100) * decay(len(t), 0.02) + 0.5 * np.sin(2 * np.pi * 95 * t) * decay(len(t), 0.025)
    return fade_edges(norm(x), 0.003)


def hit() -> np.ndarray:
    t = t_axis(0.12)
    thump = np.sin(phase_of(chirp(220.0, 70.0, 0.12))) * decay(len(t), 0.035)
    snap = bandpass(white(0.12, 4), 900, 5000) * decay(len(t), 0.018)
    return fade_edges(norm(thump + 0.7 * snap))


def hurt() -> np.ndarray:
    t = t_axis(0.3)
    f = chirp(520.0, 130.0, 0.3, 0.7)
    body = saw(f, 0.3) * decay(len(t), 0.13) * attack(len(t), 0.004)
    grit = bandpass(white(0.3, 5), 300, 1800) * decay(len(t), 0.05) * 0.4
    return fade_edges(norm(lowpass(body + grit, 3500)))


def explosion() -> np.ndarray:
    rng = np.random.default_rng(6)
    n = int(SR * 1.1)
    t = np.arange(n) / SR
    env = np.exp(-t * 4.2) * attack(n, 0.005)
    rumble = lowpass(rng.uniform(-1, 1, n), 180, 2) * np.exp(-t * 2.4) * 2.2
    noise = lowpass(rng.uniform(-1, 1, n), 1400, 2) * env
    sub = np.sin(2 * np.pi * np.cumsum(chirp(85.0, 28.0, 1.1))) * np.exp(-t * 5.0)
    return fade_edges(norm(rumble + noise + 0.9 * sub), 0.002)


def laser() -> np.ndarray:
    t = t_axis(0.2)
    f = chirp(1700.0, 260.0, 0.2, 0.6)
    body = soft_square(f, 0.2, 4.0) * decay(len(t), 0.075) * attack(len(t), 0.002)
    body *= 0.75 + 0.25 * np.sin(2 * np.pi * 38 * t)
    return fade_edges(norm(bandpass(body, 180, 5000)), 0.002)


def powerup() -> np.ndarray:
    notes = [(523.25, 0.0), (659.25, 0.06), (783.99, 0.12), (1046.5, 0.18)]
    parts = [(start, tri(f, 0.07) * decay(int(SR * 0.07), 0.05)) for f, start in notes]
    parts.append((0.18, tri(1046.5, 0.24) * decay(int(SR * 0.24), 0.1)))
    return fade_edges(norm(place(0.44, parts)))


def pickup() -> np.ndarray:
    x = place(0.2, [(0.0, note(660.0, 0.06, "sine", 0.05)), (0.055, note(990.0, 0.13, "sine", 0.08))])
    return fade_edges(norm(x), 0.002)


def checkpoint() -> np.ndarray:
    parts = []
    for i, f in enumerate((659.25, 783.99, 987.77)):
        x = (np.sin(2 * np.pi * f * t_axis(0.5)) + 0.35 * np.sin(2 * np.pi * 2 * f * t_axis(0.5))) * decay(int(SR * 0.5), 0.16)
        parts.append((i * 0.11, x))
    return fade_edges(norm(place(0.9, parts)))


def denied() -> np.ndarray:
    a = soft_square(155.0, 0.09, 3.0) * decay(int(SR * 0.09), 0.05)
    b = soft_square(130.0, 0.13, 3.0) * decay(int(SR * 0.13), 0.07)
    return fade_edges(norm(place(0.26, [(0.0, a), (0.1, b)])), 0.003)


def note(freq: float, dur: float, wave: str, tau: float) -> np.ndarray:
    n = int(SR * dur)
    if wave == "tri":
        x = tri(freq, dur)
    elif wave == "sine":
        x = sine(freq, dur)
    else:
        x = soft_square(freq, dur)
    return x * decay(n, tau)


SOUNDS = {
    "ui_click": ui_click,
    "ui_hover": ui_hover,
    "ui_back": ui_back,
    "ui_confirm": ui_confirm,
    "coin": coin,
    "jump": jump,
    "land": land,
    "footstep": footstep,
    "hit": hit,
    "hurt": hurt,
    "explosion": explosion,
    "laser": laser,
    "powerup": powerup,
    "pickup": pickup,
    "checkpoint": checkpoint,
    "denied": denied,
}


def write_wav(path: Path, x: np.ndarray) -> None:
    pcm = np.clip(x, -1.0, 1.0)
    pcm = (pcm * 32767.0).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", type=Path, default=Path("assets/audio/sfx"))
    ap.add_argument("--only", default="", help="comma separated sound names")
    ap.add_argument("--list", action="store_true", help="list available sounds and exit")
    args = ap.parse_args()
    if args.list:
        print("\n".join(sorted(SOUNDS)))
        return
    names = [n.strip() for n in args.only.split(",") if n.strip()] or list(SOUNDS)
    args.out.mkdir(parents=True, exist_ok=True)
    for name in names:
        if name not in SOUNDS:
            raise SystemExit(f"unknown sound '{name}' (try --list)")
        x = SOUNDS[name]()
        path = args.out / f"{name}.wav"
        write_wav(path, x)
        print(f"wrote {path} ({len(x) / SR:.2f}s, peak {20 * np.log10(np.max(np.abs(x))):.1f} dBFS, rms {20 * np.log10(np.sqrt(np.mean(x ** 2))):.1f} dBFS)")


if __name__ == "__main__":
    main()
