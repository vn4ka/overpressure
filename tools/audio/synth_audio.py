#!/usr/bin/env python3
"""Original audio synthesis for OVERPRESSURE: weapons, explosions, bots, UI, ambience, combat loop.

Run:  ~/.local/share/game-dev/venv/bin/python tools/audio/synth_audio.py [--only name1,name2]
Outputs: assets/audio/sfx/*.wav (44.1 kHz), assets/audio/music/*.ogg (stereo), previews.
Everything is synthesised from oscillators/noise; no samples, no external licences.
"""
from __future__ import annotations

import argparse
import subprocess
import time
import wave
from pathlib import Path

import numpy as np
from scipy import signal

ROOT = Path(__file__).resolve().parents[2]
SFX_DIR = ROOT / "assets/audio/sfx"
MUS_DIR = ROOT / "assets/audio/music"
SFX_DIR.mkdir(parents=True, exist_ok=True)
MUS_DIR.mkdir(parents=True, exist_ok=True)
SR = 44100


# ============================== DSP toolkit ==============================
def n_of(dur):
    return int(SR * dur)


def tt(dur):
    return np.arange(n_of(dur), dtype=np.float64) / SR


def ph(freq):
    f = np.asarray(freq, dtype=np.float64)
    if f.ndim == 0:
        f = np.atleast_1d(f)
    return 2.0 * np.pi * np.cumsum(f) / SR


def sine(f, dur):
    x = np.sin(ph(f if np.ndim(f) else np.full(n_of(dur), float(f))))
    return x


def saw(f, dur):
    p = ph(f if np.ndim(f) else np.full(n_of(dur), float(f)))
    return 2.0 * ((p / (2 * np.pi)) % 1.0) - 1.0


def square(f, dur):
    p = ph(f if np.ndim(f) else np.full(n_of(dur), float(f)))
    return np.tanh(3.0 * np.sin(p))


def tri(f, dur):
    p = ph(f if np.ndim(f) else np.full(n_of(dur), float(f)))
    return 2.0 / np.pi * np.arcsin(np.sin(p))


def noise(dur, seed=0):
    return np.random.default_rng(seed).uniform(-1.0, 1.0, n_of(dur))


def sweep(f0, f1, dur, curve=1.0):
    n = n_of(dur)
    return f0 * (f1 / f0) ** (np.linspace(0.0, 1.0, n) ** curve)


def lp(x, fc, order=2):
    sos = signal.butter(order, min(fc, SR * 0.45) / (SR / 2), "low", output="sos")
    return signal.sosfilt(sos, x)


def hp(x, fc, order=2):
    sos = signal.butter(order, min(fc, SR * 0.45) / (SR / 2), "high", output="sos")
    return signal.sosfilt(sos, x)


def bp(x, lo, hi, order=2):
    sos = signal.butter(order, [lo / (SR / 2), min(hi, SR * 0.45) / (SR / 2)], "band", output="sos")
    return signal.sosfilt(sos, x)


def dec(n, tau):
    return np.exp(-np.arange(n) / (SR * tau))


def att(n, sec):
    a = min(max(n_of(sec), 1), n)
    e = np.ones(n)
    e[:a] = np.linspace(0.0, 1.0, a)
    return e


def fade(x, sec=0.004):
    n = min(n_of(sec), len(x) // 2)
    if n > 0:
        x = x.copy()
        x[:n] *= np.linspace(0, 1, n)
        x[-n:] *= np.linspace(1, 0, n)
    return x


def mix(total_dur, parts):
    buf = np.zeros(n_of(total_dur))
    for start, x in parts:
        i = n_of(start)
        j = min(i + len(x), len(buf))
        if j > i:
            buf[i:j] += x[: j - i]
    return buf


def make_ir(dur=1.2, seed=0, bright=3500, tau=0.35):
    ir = noise(dur, seed) * dec(n_of(dur), tau)
    ir = lp(ir, bright)
    ir[:n_of(0.012)] *= np.linspace(0, 1, n_of(0.012))
    return ir / (np.sqrt(np.sum(ir ** 2)) + 1e-9)


def reverb(x, wet=0.25, dur=1.2, bright=3500, tau=0.35, seed=0):
    ir = make_ir(dur, seed, bright, tau)
    w = signal.fftconvolve(x, ir)[: len(x) + n_of(dur)]
    out = np.zeros(len(w))
    out[: len(x)] += x
    out += w * wet
    return out


def sat(x, drive=1.5):
    return np.tanh(x * drive) / np.tanh(drive)


def norm(x, peak_db=-1.0):
    peak = float(np.max(np.abs(x))) or 1.0
    return x / peak * (10.0 ** (peak_db / 20.0))


def write_wav(path, x, peak_db=-1.0):
    x = np.clip(norm(np.asarray(x, dtype=np.float64), peak_db), -1, 1)
    pcm = (x * 32767.0).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def write_stereo_wav(path, left, right, peak_db=-1.0, normalize=True):
    x = np.stack([left, right], -1)
    if normalize:
        x = x / (np.max(np.abs(x)) + 1e-9) * (10.0 ** (peak_db / 20.0))
    pcm = (np.clip(x, -1, 1) * 32767.0).astype("<i2").reshape(-1)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def to_ogg(wav_path, ogg_path, quality=5):
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav_path), "-c:a", "libvorbis", "-q:a", str(quality), str(ogg_path)], check=True)
    wav_path.unlink(missing_ok=True)


def circ_add(buf, x, start):
    """Add x into buf starting at sample `start` (seconds) with wrap-around (seamless loop)."""
    n = len(buf)
    i = int(start * SR) % n
    j = 0
    while j < len(x):
        k = min(len(x) - j, n - i)
        buf[i:i + k] += x[j:j + k]
        j += k
        i = 0


# ============================== sound recipes ==============================
def shotgun_fire(seed=0):
    rng = np.random.default_rng(seed)
    dur = 0.62
    n = n_of(dur)
    t = tt(dur)
    sub = np.sin(ph(105 * np.exp(-t * 6) + 42)) * dec(n, 0.075) * 1.25
    body = lp(rng.uniform(-1, 1, n), 3400) * dec(n, 0.058) * 1.15
    crack = hp(rng.uniform(-1, 1, n), 1900) * dec(n, 0.014) * 0.85
    mid = bp(rng.uniform(-1, 1, n), 350, 900) * dec(n, 0.1) * 0.7
    x = sat(sub + body + crack + mid, 2.2)
    x = reverb(x, wet=0.16, dur=0.5, bright=2600, tau=0.16, seed=seed + 1)[:n + n_of(0.25)]
    x = fade(x, 0.002)
    return norm(x, -1.0)


def shotgun_pump():
    def part(start, kind):
        if kind == 0:
            n = n_of(0.09)
            x = bp(noise(0.09, 5), 700, 2400) * dec(n, 0.02) * 0.9
            x += np.sin(2 * np.pi * 190 * tt(0.09)) * dec(n, 0.018) * 0.8
            return start, x
        n = n_of(0.11)
        x = bp(noise(0.11, 6), 1600, 5200) * dec(n, 0.012) * 0.8
        for f, a, tau in ((820, 0.5, 0.03), (1330, 0.35, 0.022), (2140, 0.2, 0.016)):
            x += np.sin(2 * np.pi * f * tt(0.11)) * dec(n, tau) * a
        x += np.sin(2 * np.pi * 240 * tt(0.11)) * dec(n, 0.02) * 0.7
        return start, x
    x = mix(0.36, [part(0.02, 0), part(0.17, 1)])
    return fade(norm(sat(x, 1.6)), 0.003)


def shotgun_reload():
    parts = []
    for k, (t0, p) in enumerate([(0.05, 0.9), (0.42, 1.02), (0.8, 0.96), (1.16, 1.1)]):
        n = n_of(0.1)
        c = bp(noise(0.1, 20 + k), 1200, 4200) * dec(n, 0.012) * 0.8 + np.sin(2 * np.pi * 300 * p * tt(0.1)) * dec(n, 0.02) * 0.6 + bp(noise(0.1, 30 + k), 500, 1200) * dec(n, 0.03) * 0.4
        parts.append((t0, c))
    x = mix(1.3, parts)
    return fade(norm(sat(x, 1.4)), 0.003)


def core_fire():
    n = n_of(0.4)
    thump = np.sin(ph(sweep(140, 55, 0.4))) * dec(n, 0.06) * 1.0
    hiss = hp(noise(0.4, 7), 2500) * dec(n, 0.07) * 0.5
    clank = mix(0.4, [(0.0, np.sin(2 * np.pi * 640 * tt(0.1)) * dec(n_of(0.1), 0.03) * 0.5), (0.03, bp(noise(0.1, 8), 800, 2600) * dec(n_of(0.1), 0.02) * 0.6)])
    return fade(norm(sat(thump + hiss + clank, 1.6)), 0.003)


def core_bounce():
    n = n_of(0.25)
    x = np.zeros(n)
    for f, a, tau in ((1180, 0.6, 0.05), (1770, 0.4, 0.035), (2650, 0.25, 0.025), (430, 0.5, 0.04)):
        x += np.sin(2 * np.pi * f * tt(0.25)) * dec(n, tau) * a
    x += bp(noise(0.25, 9), 1500, 5000) * dec(n, 0.008) * 0.5
    return fade(norm(x, -2.0), 0.002)


def railgun_charge():
    dur = 0.8
    t = tt(dur)
    n = n_of(dur)
    f = 150 * (7.5 ** (t / dur) ** 1.6)
    x = np.sin(ph(f)) * 0.9 + np.sin(ph(f * 2.0)) * 0.35 + np.sin(ph(f * 3.01)) * 0.2
    x += saw(55 + 40 * t / dur, dur) * 0.22 * (0.7 + 0.3 * np.sin(2 * np.pi * 26 * t))
    nz = bp(noise(dur, 12), 1800, 6000) * (t / dur) ** 2.5 * 0.4
    env = (t / dur) ** 1.5 * (0.75 + 0.25 * np.sin(2 * np.pi * (8 + 22 * t / dur) * t))
    return fade(norm((x * 0.8 + nz) * env, -3.0), 0.01)


def railgun_full():
    n = n_of(0.12)
    x = np.sin(2 * np.pi * 1560 * tt(0.12)) * dec(n, 0.04) + 0.4 * np.sin(2 * np.pi * 2340 * tt(0.12)) * dec(n, 0.025)
    return fade(norm(x, -4.0), 0.002)


def railgun_fire():
    dur = 1.6
    n = n_of(dur)
    t = tt(dur)
    rng = np.random.default_rng(31)
    transient = hp(rng.uniform(-1, 1, n), 2200) * dec(n, 0.012) * 1.1
    zap = (saw(sweep(5200, 170, 0.4, 0.6), 0.4) * 0.6 + np.sin(ph(sweep(7000, 240, 0.4, 0.5))) * 0.7) * dec(n_of(0.4), 0.09)
    zap = np.pad(zap, (0, n - len(zap)))
    boom = np.sin(ph(sweep(95, 34, dur))) * dec(n, 0.2) * 1.2
    ring = np.zeros(n)
    for f, a, tau in ((412, 0.35, 0.5), (938, 0.3, 0.42), (1612, 0.22, 0.34), (2384, 0.16, 0.26), (3420, 0.1, 0.2)):
        ring += np.sin(2 * np.pi * f * t) * dec(n, tau) * a
    crackle = np.zeros(n)
    for _ in range(26):
        i = rng.integers(n_of(0.02), n_of(0.55))
        L = n_of(rng.uniform(0.002, 0.008))
        crackle[i:i + L] += rng.uniform(-1, 1, L) * dec(L, 0.002) * rng.uniform(0.2, 0.6)
    crackle = bp(crackle, 1500, 6000)
    x = transient + zap + boom + ring + crackle
    x = reverb(x, wet=0.3, dur=1.2, bright=4200, tau=0.4, seed=33)[: n + n_of(0.5)]
    return norm(sat(x[: n_of(2.0)], 1.9), -0.8)


def rocket_fire():
    dur = 0.9
    t = tt(dur)
    n = n_of(dur)
    f_n = np.clip(t / 0.35, 0, 1)
    whoosh = bp(noise(dur, 40), 250, 2800) * (0.4 + 0.6 * np.sin(f_n * np.pi)) * dec(n, 0.3)
    whoosh2 = hp(noise(dur, 41), 2500) * np.clip(1 - t / 0.5, 0, 1) ** 2 * 0.5
    thump = np.sin(ph(sweep(150, 48, dur))) * dec(n, 0.07) * 1.1
    tone = saw(sweep(180, 90, dur), dur) * 0.15 * dec(n, 0.25)
    return fade(norm(sat(thump + whoosh + whoosh2 + tone, 1.8)), 0.003)


def rocket_fly():
    dur = 0.5
    n = n_of(dur)
    x = bp(noise(dur, 42), 400, 3800) * dec(n, 0.18) * 0.8 + hp(noise(dur, 43), 3000) * dec(n, 0.08) * 0.4
    return fade(norm(x, -4.0), 0.004)


def explosion(kind="rocket"):
    cfg = {
        "small": dict(dur=0.9, sub0=120, sub1=45, sub_tau=0.09, body_tau=0.09, low_tau=0.25, rumble=0.35, wet=0.22, drive=2.2),
        "rocket": dict(dur=1.9, sub0=100, sub1=30, sub_tau=0.16, body_tau=0.16, low_tau=0.5, rumble=0.6, wet=0.34, drive=2.4),
        "big": dict(dur=2.5, sub0=88, sub1=24, sub_tau=0.26, body_tau=0.22, low_tau=0.8, rumble=0.85, wet=0.4, drive=2.6),
    }[kind]
    dur = cfg["dur"]
    n = n_of(dur)
    t = tt(dur)
    rng = np.random.default_rng(hash(kind) % 1000 + 50)
    crack = hp(rng.uniform(-1, 1, n), 1400) * dec(n, 0.016) * 1.0
    body = lp(rng.uniform(-1, 1, n), 2400) * dec(n, cfg["body_tau"]) * 1.1
    low = lp(rng.uniform(-1, 1, n), 420) * dec(n, cfg["low_tau"]) * 0.9
    rumble = lp(rng.uniform(-1, 1, n), 110) * dec(n, cfg["low_tau"] * 1.9) * cfg["rumble"] * 1.6
    sub = np.sin(ph(sweep(cfg["sub0"], cfg["sub1"], dur, 0.7))) * dec(n, cfg["sub_tau"]) * 1.4
    sub2 = np.sin(ph(sweep(cfg["sub0"] * 0.55, cfg["sub1"] * 0.8, dur))) * dec(n, cfg["sub_tau"] * 1.4) * 0.7
    debris = np.zeros(n)
    for _ in range(34):
        i = rng.integers(n_of(0.08), max(n_of(0.09), n_of(dur * 0.7)))
        L = min(n_of(rng.uniform(0.004, 0.02)), n - i)
        if L > 0:
            debris[i:i + L] += rng.uniform(-1, 1, L) * dec(L, 0.004) * rng.uniform(0.15, 0.55)
    debris = bp(debris, 600, 3600)
    x = crack + body + low + rumble + sub + sub2 + debris
    x = sat(x, cfg["drive"])
    x = reverb(x, wet=cfg["wet"], dur=1.6, bright=2200, tau=0.5, seed=51)[: n + n_of(0.6)]
    return norm(fade(x, 0.003), -0.8)


def shockwave_pass():
    dur = 0.75
    t = tt(dur)
    n = n_of(dur)
    u = t / dur
    fc = 280 + 1500 * np.exp(-((u - 0.42) / 0.22) ** 2)
    # time-varying bandpass via overlapping filters crossfade
    x = np.zeros(n)
    for c in (300, 600, 1000, 1600, 2400):
        w = np.exp(-((np.log(fc / c)) / 0.35) ** 2)
        x += bp(noise(dur, 60), c * 0.6, c * 1.7) * w
    env = np.sin(u * np.pi) ** 1.5
    sub = np.sin(ph(sweep(48, 34, dur))) * np.exp(-((u - 0.55) / 0.25) ** 2) * 0.9
    out = x * env * 0.8 + sub
    return norm(fade(out, 0.01), -3.0)


def wave_jump():
    n = n_of(0.45)
    t = tt(0.45)
    thump = np.sin(ph(sweep(110, 50, 0.45))) * dec(n, 0.06)
    whoosh = bp(noise(0.45, 61), 400, 2600) * np.sin(np.clip(t / 0.32, 0, 1) * np.pi) ** 1.2 * 0.7
    blip = mix(0.45, [(0.05, np.sin(2 * np.pi * 880 * tt(0.08)) * dec(n_of(0.08), 0.03) * 0.45), (0.11, np.sin(2 * np.pi * 1320 * tt(0.14)) * dec(n_of(0.14), 0.05) * 0.5)])
    return fade(norm(thump * 0.9 + whoosh + blip), 0.003)


def dash():
    dur = 0.34
    t = tt(dur)
    n = n_of(dur)
    u = t / dur
    nz = bp(noise(dur, 70), 700, 1800) * 0.5 + hp(noise(dur, 71), 1800) * np.exp(-((u - 0.3) / 0.2) ** 2) * 0.8 + bp(noise(dur, 72), 250, 700) * np.exp(-((u - 0.55) / 0.25) ** 2) * 0.7
    env = (u ** 0.5) * np.clip(1 - u, 0, 1) ** 0.8 * 3.0
    tone = np.sin(ph(sweep(240, 520, dur, 0.7))) * 0.15 * env
    return fade(norm(nz * env + tone, -3.0), 0.004)


def slide():
    dur = 0.55
    n = n_of(dur)
    x = bp(noise(dur, 73), 500, 3200) * dec(n, 0.22) * (0.7 + 0.3 * np.sin(2 * np.pi * 38 * tt(dur))) + lp(noise(dur, 74), 300) * dec(n, 0.2) * 0.6
    return fade(norm(x, -4.0), 0.005)


def step(seed=0):
    dur = 0.14
    n = n_of(dur)
    x = bp(noise(dur, 80 + seed), 180, 1400) * dec(n, 0.022) + np.sin(2 * np.pi * (92 - 6 * seed) * tt(dur)) * dec(n, 0.03) * 0.9 + hp(noise(dur, 90 + seed), 2500) * dec(n, 0.008) * 0.25
    return fade(norm(x, -4.0), 0.002)


def jump():
    dur = 0.22
    n = n_of(dur)
    x = bp(noise(dur, 101), 300, 1600) * dec(n, 0.05) * 0.6 + np.sin(ph(sweep(130, 190, dur))) * dec(n, 0.05) * 0.5
    return fade(norm(x, -5.0), 0.003)


def land(seed=0):
    dur = 0.22
    n = n_of(dur)
    x = np.sin(ph(sweep(110, 45, dur))) * dec(n, 0.045) * 1.1 + bp(noise(dur, 102 + seed), 200, 1600) * dec(n, 0.03) * 0.8
    return fade(norm(sat(x, 1.5), -2.0), 0.002)


def hurt(seed=0):
    dur = 0.34
    n = n_of(dur)
    t = tt(dur)
    thud = np.sin(ph(sweep(150, 55, dur))) * dec(n, 0.05) * 1.0
    grit = bp(noise(dur, 110 + seed), 400, 2600) * dec(n, 0.05) * 0.8
    tone = saw(sweep(420 + 30 * seed, 150, dur, 0.7), dur) * dec(n, 0.09) * 0.3
    return fade(norm(sat(thud + grit + lp(tone, 1500), 1.8), -1.5), 0.002)


def death():
    dur = 1.6
    n = n_of(dur)
    t = tt(dur)
    x = np.sin(ph(sweep(120, 32, dur))) * dec(n, 0.35) * 1.2
    x += lp(noise(dur, 120), 1400) * dec(n, 0.3) * 0.7
    x += saw(sweep(260, 60, dur, 0.7), dur) * dec(n, 0.4) * 0.35
    x += bp(noise(dur, 121), 900, 3200) * dec(n, 0.02) * 0.8
    x = reverb(x, wet=0.35, dur=1.4, tau=0.45, seed=122)[: n + n_of(0.8)]
    return fade(norm(sat(x, 1.8), -1.0), 0.004)


def parry():
    dur = 0.8
    n = n_of(dur)
    t = tt(dur)
    x = np.zeros(n)
    for f, a, tau, det in ((1150, 0.7, 0.28, 1.0), (1720, 0.55, 0.22, 1.004), (2610, 0.45, 0.16, 0.997), (3540, 0.32, 0.12, 1.003), (4680, 0.22, 0.09, 1.0), (620, 0.5, 0.2, 1.0)):
        x += np.sin(2 * np.pi * f * det * t + 0.3 * np.sin(2 * np.pi * 7 * t)) * dec(n, tau) * a
    x += hp(noise(dur, 131), 2400) * dec(n, 0.01) * 0.9
    x += np.sin(ph(sweep(165, 60, dur))) * dec(n, 0.04) * 0.9
    ns = n_of(0.25)
    shimmer = np.zeros(n)
    shimmer[:ns] = np.sin(ph(sweep(1900, 4600, 0.25, 0.6))) * np.exp(-((t[:ns] - 0.09) / 0.07) ** 2) * 0.35
    x += shimmer
    x = reverb(x, wet=0.28, dur=1.1, bright=5200, tau=0.3, seed=132)[: n + n_of(0.5)]
    return fade(norm(sat(x, 1.5), -1.0), 0.002)


def parry_fail():
    dur = 0.2
    n = n_of(dur)
    x = np.sin(2 * np.pi * 320 * tt(dur)) * dec(n, 0.04) * 0.7 + bp(noise(dur, 133), 200, 1200) * dec(n, 0.02) * 0.6
    return fade(norm(x, -5.0), 0.002)


def heal():
    return fade(norm(mix(0.5, [(0.0, np.sin(2 * np.pi * 660 * tt(0.14)) * dec(n_of(0.14), 0.05) * 0.5), (0.08, np.sin(2 * np.pi * 990 * tt(0.2)) * dec(n_of(0.2), 0.07) * 0.5), (0.16, np.sin(2 * np.pi * 1320 * tt(0.3)) * dec(n_of(0.3), 0.1) * 0.55)])), -5.0)


def bolt_fire(seed=0):
    dur = 0.24
    n = n_of(dur)
    t = tt(dur)
    f = sweep(1500 - 140 * seed, 420, dur, 0.65)
    fm = np.sin(ph(f) + 1.6 * np.sin(ph(f * 1.5)) * dec(n, 0.06))
    x = fm * dec(n, 0.07) + 0.5 * np.sin(ph(sweep(260 - 25 * seed, 90, dur))) * dec(n, 0.05) + bp(noise(dur, 140 + seed), 1800, 6000) * dec(n, 0.008) * 0.7
    return fade(norm(sat(x, 1.5), -3.0), 0.002)


def bolt_hit():
    dur = 0.2
    n = n_of(dur)
    x = bp(noise(dur, 150), 900, 5000) * dec(n, 0.02) * 0.9 + np.sin(ph(sweep(900, 300, dur))) * dec(n, 0.03) * 0.6
    return fade(norm(x, -4.0), 0.002)


def projectile_parried():
    dur = 0.4
    n = n_of(dur)
    x = np.sin(ph(sweep(1300, 3400, dur, 0.7))) * dec(n, 0.09) * 0.6 + np.sin(ph(sweep(650, 1700, dur, 0.7))) * dec(n, 0.1) * 0.4 + bp(noise(dur, 151), 1500, 6000) * dec(n, 0.02) * 0.7
    return fade(norm(x, -3.0), 0.002)


def trooper_death():
    dur = 0.9
    n = n_of(dur)
    t = tt(dur)
    x = bp(noise(dur, 160), 1000, 5000) * dec(n, 0.03) * 0.9
    z = saw(sweep(1100, 140, 0.35), 0.35) * dec(n_of(0.35), 0.12) * 0.5
    x[: len(z)] += z
    x += mix(dur, [(0.0, explosion("small")[: n_of(0.4)] * 0.8), (0.16, np.sin(2 * np.pi * 760 * tt(0.25)) * dec(n_of(0.25), 0.07) * 0.4)])
    x += np.sin(ph(sweep(120, 40, dur))) * dec(n, 0.1) * 0.9
    return fade(norm(sat(x, 1.8), -2.0), 0.003)


def stinger_screech():
    dur = 0.45
    n = n_of(dur)
    t = tt(dur)
    u = t / dur
    car = sweep(620, 1350, dur, 0.8) * (1 + 0.04 * np.sin(2 * np.pi * 31 * t))
    mod = saw(car, dur) * np.sign(np.sin(2 * np.pi * (85 + 40 * u) * t))
    x = mod * 0.6 + bp(noise(dur, 170), 1800, 5200) * (0.4 + 0.6 * np.sin(2 * np.pi * 24 * t) ** 2) * 0.5
    env = np.sin(np.clip(u * 1.15, 0, 1) * np.pi) ** 0.8
    return fade(norm(bp(x * env, 350, 6500), -5.0), 0.004)


def stinger_lunge():
    dur = 0.4
    n = n_of(dur)
    t = tt(dur)
    x = bp(noise(dur, 171), 500, 3500) * np.sin(np.clip(t / 0.3, 0, 1) * np.pi) ** 1.2 * 0.9
    x += saw(sweep(300, 900, dur, 0.6), dur) * 0.25 * np.exp(-((t - 0.12) / 0.1) ** 2)
    return fade(norm(x, -3.0), 0.003)


def stinger_death():
    dur = 0.7
    n = n_of(dur)
    t = tt(dur)
    x = saw(sweep(1300, 140, 0.4), 0.4) * dec(n_of(0.4), 0.13) * np.sign(np.sin(2 * np.pi * 70 * t[: n_of(0.4)])) * 0.45
    x = np.pad(x, (0, n - len(x)))
    x += bp(noise(dur, 172), 1500, 5500) * dec(n, 0.03) * 0.7
    x += mix(dur, [(0.02, explosion("small")[: n_of(0.45)] * 0.9)])
    return fade(norm(sat(x, 1.8), -2.0), 0.003)


def sapper_beep():
    n = n_of(0.08)
    x = (np.sin(2 * np.pi * 1250 * tt(0.08)) + 0.3 * np.sin(2 * np.pi * 2500 * tt(0.08))) * dec(n, 0.06) * att(n, 0.003)
    return fade(norm(x, -4.0), 0.002)


def sapper_explode():
    x = explosion("small")
    n = n_of(0.3)
    x[:n] = sat(x[:n] * 1.4 + bp(noise(0.3, 180), 1500, 5000) * dec(n, 0.04) * 0.6, 1.6)
    return norm(x, -1.0)


def bulwark_step():
    dur = 0.32
    n = n_of(dur)
    x = np.sin(ph(sweep(95, 38, dur))) * dec(n, 0.07) * 1.2 + bp(noise(dur, 181), 150, 1100) * dec(n, 0.04) * 0.8 + np.sin(2 * np.pi * 420 * tt(dur)) * dec(n, 0.02) * 0.15
    return fade(norm(sat(x, 1.6), -2.0), 0.003)


def bulwark_fire():
    dur = 0.5
    n = n_of(dur)
    t = tt(dur)
    x = np.tanh(3 * np.sin(ph(sweep(520, 110, dur, 0.7)))) * dec(n, 0.1) * 0.7 + np.sin(ph(sweep(90, 42, dur))) * dec(n, 0.08) * 1.1 + bp(noise(dur, 182), 700, 3800) * dec(n, 0.05) * 0.7
    return fade(norm(sat(x, 2.0), -1.5), 0.003)


def bulwark_stomp():
    x = explosion("rocket").copy()
    n = n_of(0.5)
    x[:n] += np.sin(ph(sweep(70, 28, 0.5))) * dec(n, 0.2) * 0.8
    return norm(x, -1.0)


def bulwark_shield_hit():
    dur = 0.3
    n = n_of(dur)
    t = tt(dur)
    x = np.sin(ph(800 + 900 * np.abs(np.sin(2 * np.pi * 17 * t)))) * dec(n, 0.04) * 0.5 + hp(noise(dur, 183), 2400) * dec(n, 0.03) * 0.7 + np.sin(ph(sweep(1400, 500, dur))) * dec(n, 0.05) * 0.5
    return fade(norm(x, -4.0), 0.002)


def bulwark_death():
    dur = 2.4
    n = n_of(dur)
    x = mix(dur, [(0.0, explosion("small")), (0.22, explosion("rocket") * 0.9), (0.62, explosion("big") * 0.85)])
    return norm(sat(x, 1.6), -1.0)[: n + n_of(0.5)]


def wave_horn():
    dur = 1.9
    n = n_of(dur)
    t = tt(dur)
    x = np.zeros(n)
    for f, a in ((73.4, 0.6), (110.0, 0.5), (146.8, 0.35), (220.0, 0.2)):
        x += saw(f * (1 + 0.003 * np.sin(2 * np.pi * 5 * t)), dur) * a
    x = lp(x, 900) * np.minimum(t / 0.25, 1) * np.clip((dur - t) / 0.6, 0, 1)
    x += bp(noise(dur, 190), 300, 1500) * 0.15 * np.minimum(t / 0.4, 1) * np.clip((dur - t) / 0.8, 0, 1)
    x = reverb(x, wet=0.4, dur=1.6, bright=1800, tau=0.5, seed=191)[: n + n_of(0.9)]
    return fade(norm(sat(x, 1.4), -2.0), 0.01)


def wave_clear():
    return fade(norm(reverb(mix(1.6, [
        (0.0, np.sin(2 * np.pi * 440 * tt(0.5)) * dec(n_of(0.5), 0.16) * 0.5),
        (0.14, np.sin(2 * np.pi * 587.3 * tt(0.5)) * dec(n_of(0.5), 0.16) * 0.5),
        (0.28, np.sin(2 * np.pi * 880 * tt(0.9)) * dec(n_of(0.9), 0.3) * 0.6 + 0.25 * np.sin(2 * np.pi * 1760 * tt(0.9)) * dec(n_of(0.9), 0.2)),
    ]), wet=0.35, dur=1.4, bright=4500, tau=0.4, seed=192), -3.0), 0.004)


def rank_up():
    return fade(norm(mix(0.35, [(0.0, np.sin(2 * np.pi * 1174.7 * tt(0.06)) * dec(n_of(0.06), 0.025) * 0.6), (0.05, np.sin(2 * np.pi * 1568 * tt(0.22)) * dec(n_of(0.22), 0.07) * 0.7)])), -6.0)


def ui_start():
    dur = 1.1
    n = n_of(dur)
    t = tt(dur)
    x = np.sin(ph(sweep(60, 130, dur, 0.5))) * 0.7 * np.minimum(t / 0.4, 1) * np.exp(-t * 2)
    x += bp(noise(dur, 195), 300, 3000) * 0.5 * np.exp(-((t - 0.3) / 0.25) ** 2)
    x += np.sin(2 * np.pi * 293.7 * tt(dur)) * dec(n, 0.3) * 0.4
    x = reverb(x, wet=0.35, dur=1.2, tau=0.4, seed=196)[: n + n_of(0.5)]
    return fade(norm(x, -3.0), 0.005)


def victory_sting():
    parts = []
    for i, f in enumerate((293.7, 370.0, 440.0, 587.3, 740.0, 880.0)):
        d = 1.6 if i == 5 else 0.6
        x = (saw(f, d) * 0.3 + np.sin(2 * np.pi * f * tt(d)) * 0.5) * dec(n_of(d), 0.35 + 0.1 * (i == 5))
        parts.append((i * 0.13, x))
    x = reverb(mix(3.0, parts), wet=0.35, dur=1.8, bright=4200, tau=0.5, seed=197)[: n_of(3.4)]
    return fade(norm(lp(x, 5200), -2.0), 0.005)


def defeat_sting():
    parts = []
    for i, f in enumerate((220.0, 174.6, 146.8, 110.0, 73.4)):
        d = 1.6 if i == 4 else 0.7
        x = (saw(f, d) * 0.35 + np.sin(2 * np.pi * f * 0.5 * tt(d)) * 0.5) * dec(n_of(d), 0.4)
        parts.append((i * 0.22, x))
    x = reverb(mix(3.0, parts), wet=0.4, dur=1.8, bright=1500, tau=0.5, seed=198)[: n_of(3.2)]
    return fade(norm(lp(x, 1600), -2.0), 0.005)


def hitmarker():
    n = n_of(0.05)
    x = (np.sin(2 * np.pi * 2300 * tt(0.05)) + 0.4 * np.sin(2 * np.pi * 3450 * tt(0.05))) * dec(n, 0.012)
    return fade(norm(x, -8.0), 0.001)


def kill_confirm():
    return fade(norm(mix(0.25, [(0.0, np.sin(2 * np.pi * 1568 * tt(0.07)) * dec(n_of(0.07), 0.02)), (0.055, np.sin(2 * np.pi * 2093 * tt(0.16)) * dec(n_of(0.16), 0.05))])), -7.0)


def weak_hit():
    n = n_of(0.3)
    x = sum(np.sin(2 * np.pi * f * tt(0.3)) * dec(n, tau) * a for f, a, tau in ((2360, 0.5, 0.07), (3540, 0.35, 0.05), (4720, 0.25, 0.04), (1180, 0.4, 0.06)))
    return fade(norm(x, -5.0), 0.002)


def weapon_switch():
    n = n_of(0.28)
    x = bp(noise(0.28, 199), 600, 2600) * dec(n, 0.04) * 0.6 + np.sin(2 * np.pi * 280 * tt(0.28)) * dec(n, 0.025) * 0.5 + mix(0.28, [(0.12, bp(noise(0.12, 200), 1400, 4500) * dec(n_of(0.12), 0.012) * 0.7)])
    return fade(norm(x, -6.0), 0.003)


def blade_swing():
    dur = 0.26
    t = tt(dur)
    n = n_of(dur)
    u = t / dur
    a = bp(noise(dur, 210), 900, 1800) * np.exp(-((u - 0.45) / 0.22) ** 2)
    b = bp(noise(dur, 211), 2200, 6500) * np.exp(-((u - 0.5) / 0.16) ** 2) * 0.8
    ring = np.sin(ph(sweep(3200, 1900, dur, 0.8))) * np.exp(-((u - 0.5) / 0.18) ** 2) * 0.18
    return fade(norm((a + b + ring) * (u ** 0.6) * np.clip(1 - u, 0, 1) ** 0.5, -3.0), 0.004)


def blade_hit():
    dur = 0.42
    n = n_of(dur)
    x = hp(noise(dur, 212), 1800) * dec(n, 0.02) * 0.9 + bp(noise(dur, 213), 500, 2600) * dec(n, 0.05) * 0.7
    x += np.sin(ph(sweep(160, 60, dur))) * dec(n, 0.045) * 1.0
    for f, a, tau in ((1420, 0.4, 0.09), (2230, 0.3, 0.07), (3310, 0.22, 0.05), (880, 0.3, 0.1)):
        x += np.sin(2 * np.pi * f * tt(dur)) * dec(n, tau) * a
    return fade(norm(sat(x, 1.9), -1.5), 0.002)


def slam_start():
    dur = 0.32
    t = tt(dur)
    n = n_of(dur)
    f = sweep(1500, 180, dur, 0.7)
    x = bp(noise(dur, 214), 400, 3000) * (t / dur) ** 0.5 * 0.8 + np.sin(ph(f)) * 0.25 * dec(n, 0.2)
    return fade(norm(x * np.clip(1 - t / dur * 0.6, 0, 1), -4.0), 0.004)


def slam_hit():
    n = n_of(0.9)
    x = explosion("small")[:n].copy()
    m = n_of(0.3)
    sub = np.sin(ph(sweep(120, 34, 0.3))) * dec(m, 0.09) * 1.2 + bp(noise(0.3, 215), 200, 1500) * dec(m, 0.05) * 0.8
    x[:m] += sub
    return norm(sat(x, 1.8), -0.8)


def thumper_fire():
    dur = 0.55
    t = tt(dur)
    n = n_of(dur)
    x = np.sin(ph(sweep(130, 38, dur, 0.6))) * dec(n, 0.09) * 1.2 + lp(noise(dur, 216), 1800) * dec(n, 0.07) * 1.0 + bp(noise(dur, 217), 300, 900) * dec(n, 0.14) * 0.7
    x += np.sin(2 * np.pi * 240 * t) * dec(n, 0.025) * 0.5
    x = reverb(x, wet=0.18, dur=0.5, bright=2400, tau=0.18, seed=218)[: n + n_of(0.2)]
    return norm(sat(x, 2.0), -1.0)


def thumper_launch():
    dur = 0.6
    t = tt(dur)
    n = n_of(dur)
    x = np.sin(ph(sweep(90, 150, 0.3, 0.7))) * dec(n_of(0.3), 0.1) * 0.9
    x = np.pad(x, (0, n - len(x)))
    x += np.sin(ph(sweep(70, 30, dur))) * dec(n, 0.07) * 1.1
    x += hp(noise(dur, 219), 1500) * np.exp(-((t - 0.08) / 0.05) ** 2) * 0.8
    x += bp(noise(dur, 220), 400, 2200) * np.sin(np.clip(t / 0.45, 0, 1) * np.pi) * 0.5
    return fade(norm(sat(x, 1.8), -2.0), 0.004)


def ui_click():
    n = n_of(0.05)
    x = (np.sin(2 * np.pi * 1500 * tt(0.05)) + 0.5 * np.sin(2 * np.pi * 3000 * tt(0.05))) * dec(n, 0.012)
    return fade(norm(x, -9.0), 0.001)


def dry_fire():
    n = n_of(0.07)
    x = np.sin(2 * np.pi * 1900 * tt(0.07)) * dec(n, 0.008) * 0.6 + bp(noise(0.07, 201), 1200, 4000) * dec(n, 0.006) * 0.5
    return fade(norm(x, -8.0), 0.001)


# ============================== music & ambience ==============================
def soft_clip(x, drive=1.5):
    return np.tanh(x * drive) / np.tanh(drive)


def combat_loop():
    bpm = 140.0
    beat = 60.0 / bpm
    bars = 12
    total = bars * 4 * beat  # 20.571 s
    n = int(round(total * SR))
    dry = np.zeros(n + n_of(2.0))
    bass = np.zeros(n + n_of(1.0))
    lead = np.zeros(n + n_of(2.0))
    rng = np.random.default_rng(300)

    def kick(amp=1.0):
        d = 0.32
        x = np.sin(ph(sweep(135, 44, d, 0.55))) * dec(n_of(d), 0.085) + hp(noise(d, int(rng.integers(0, 1e6))), 1800) * dec(n_of(d), 0.004) * 0.35
        return sat(x, 1.8) * amp

    def snare(amp=1.0):
        d = 0.3
        nn = n_of(d)
        x = bp(noise(d, int(rng.integers(0, 1e6))), 1100, 4200) * dec(nn, 0.075) * 0.9 + np.sin(2 * np.pi * 185 * np.arange(nn) / SR) * dec(nn, 0.045) * 0.6
        return sat(x, 1.6) * amp

    def hat(amp=1.0, tau=0.018):
        d = 0.08
        x = hp(noise(d, int(rng.integers(0, 1e6))), 6500) * dec(n_of(d), tau)
        return x * amp

    def bass_note(f, dur, amp=1.0):
        nn = n_of(dur)
        t = np.arange(nn) / SR
        x = saw(f, dur) * 0.6 + square(f * 0.999, dur) * 0.35 + np.sin(2 * np.pi * f * 0.5 * t) * 0.3
        cut = 260 + 900 * np.exp(-t * 14)
        # simple 2-pole lowpass with envelope via mixing two filtered versions
        x = lp(x, 520, 2) * 0.7 + lp(x, 1300, 2) * 0.5 * np.exp(-t * 9)
        return sat(x, 2.2) * np.exp(-t * 2.2) * att(nn, 0.004) * amp

    def lead_note(f, dur, amp=1.0):
        nn = n_of(dur)
        t = np.arange(nn) / SR
        x = square(f, dur) * 0.5 + saw(f * 1.003, dur) * 0.4 + tri(f * 2.0, dur) * 0.2
        x = lp(x, 2600, 2) * np.exp(-t * 3.5) * att(nn, 0.004)
        return x * amp

    D2, F2, G2, A2, C3, D3, F3, A3 = 73.42, 87.31, 98.0, 110.0, 130.81, 146.83, 174.61, 220.0
    bass_pat = [D2, D2, D3, D2, D2, D2, F2, D2, D2, D2, D3, D2, C3, C3, D3, A2,
                D2, D2, D3, D2, D2, D2, F2, D2, G2, G2, A2, G2, F2, F2, D2, D2]
    arp_notes = [587.33, 698.46, 880.0, 698.46, 587.33, 880.0, 1046.5, 880.0,
                 440.0, 523.25, 659.25, 523.25, 440.0, 659.25, 783.99, 659.25]
    step = beat / 4.0
    for bar in range(bars):
        t_bar = bar * 4 * beat
        for b in range(4):
            t_b = t_bar + b * beat
            circ_add(dry, kick(1.0 if b == 0 else 0.92), t_b)
            if b % 2 == 1:
                circ_add(dry, snare(0.95), t_b)
            else:
                circ_add(dry, snare(0.25), t_b + step * 2) if bar >= 4 and b == 2 else None
            for h in range(4):
                acc = 1.0 if h == 2 else 0.45
                if bar >= 2 or h == 2:
                    circ_add(dry, hat(acc * 0.5, 0.014 if h != 2 else 0.04), t_b + h * step)
        # extra ghost kick/snare fills at the last bar
        if bar in (3, 7, 11):
            circ_add(dry, snare(0.8), t_bar + 3.5 * beat)
            circ_add(dry, snare(0.9), t_bar + 3.75 * beat)
        # bass: 16th pattern, 2-bar loop (32 steps)
        for s in range(16):
            idx = (bar % 2) * 16 + s
            f = bass_pat[idx]
            dur = step * 0.92
            amp = 0.85 if s % 4 != 0 else 1.0
            note = bass_note(f, dur, amp)
            if bar >= 0:
                circ_add(bass, note, t_bar + s * step)
        # lead arp enters at bar 4
        if bar >= 4:
            for s in range(16):
                f = arp_notes[s] * (1.0 if bar < 8 else 1.0)
                note = lead_note(f, step * 0.85, 0.45 if s % 2 == 0 else 0.32)
                circ_add(lead, note, t_bar + s * step)
                # dotted-8th echo
                circ_add(lead, note * 0.3, t_bar + s * step + step * 3)
        # noise riser in bars 3, 7, 11 (last beat)
        if bar in (3, 7, 11):
            d = 4 * beat
            nn = n_of(d)
            tt_ = np.arange(nn) / SR / d
            ris = bp(noise(d, 400 + bar), 500, 5000) * (tt_ ** 2.5) * 0.5
            circ_add(dry, ris, t_bar)

    # fold the dry/bass/lead tails back onto the loop (seamless)
    def fold(buf):
        out = buf[:n].copy()
        tail = buf[n:]
        k = 0
        while k < len(tail):
            m = min(len(tail) - k, n)
            out[:m] += tail[k:k + m]
            k += m
        return out

    def circ_reverb(buf, wet, seed, tau=0.35, bright=3000, dur=1.4):
        """Circular convolution reverb for a seamless loop."""
        ir = make_ir(dur, seed, bright, tau)
        w = signal.fftconvolve(np.concatenate([buf, buf, buf]), ir)
        out = np.zeros(n)
        start = n  # middle copy's dry start aligns to 0
        # wet signal for the middle copy: w[n*2 : n*2+n] with wrap from its own tail
        seg = w[2 * n: 2 * n + len(ir) + n]
        folded = seg[:n].copy()
        folded[: len(seg) - n] += seg[n:]
        return buf + folded * wet

    dr = fold(dry) + fold(bass) * 0.85
    ld = fold(lead)
    left = dr + ld * 0.55 + circ_reverb(ld, 0.35, 301, bright=3600) * 0.5
    right = dr + ld * 0.5 + circ_reverb(ld * 0.95, 0.35, 302, bright=3200) * 0.55
    # widen drums slightly with a tiny haas-free decorrelated reverb on the master
    mid = (left + right) * 0.5
    left = mid + (left - mid) * 1.2
    right = mid + (right - mid) * 1.2
    lim = max(np.max(np.abs(left)), np.max(np.abs(right)))
    gain = 0.89 / lim * 1.6
    left = soft_clip(left * gain, 1.9)
    right = soft_clip(right * gain, 1.9)
    lim = max(np.max(np.abs(left)), np.max(np.abs(right)))
    left *= 0.92 / lim
    right *= 0.92 / lim
    left, right = _loudness_norm(left, right)
    wav = MUS_DIR / "_combat_loop.wav"
    write_stereo_wav(wav, left, right, -1.0, normalize=False)
    to_ogg(wav, MUS_DIR / "combat_loop.ogg", 5)
    return total


def amb_loop():
    dur = 24.0
    n = n_of(dur)
    t = np.arange(n) / SR
    L = np.zeros(n)
    rng = np.random.default_rng(310)
    # drones with slow beating
    for f, a, lfo_f, seed in ((36.71, 0.5, 0.05, 1), (55.0, 0.32, 0.037, 2), (73.42, 0.22, 0.06, 3), (110.0, 0.1, 0.045, 4)):
        for ch, det in ((0, 1.0), (1, 1.0035)):
            lfo = 0.65 + 0.35 * np.sin(2 * np.pi * (lfo_f * (1 + 0.1 * ch)) * t + seed)
            s = (np.sin(2 * np.pi * f * det * t) + 0.25 * np.sin(2 * np.pi * f * 2 * det * t)) * a * lfo
            if ch == 0:
                L += s
            else:
                L += s * 0.9
    # wind noise (periodic by generating circularly and filtering with periodic method: fft filter)
    wn = rng.uniform(-1, 1, n)
    F = np.fft.rfft(wn)
    fr = np.fft.rfftfreq(n, 1 / SR)
    F[(fr < 120) | (fr > 900)] *= 0.0
    wind = np.real(np.fft.irfft(F, n))
    wind /= np.max(np.abs(wind)) + 1e-9
    wind *= 0.35 * (0.55 + 0.45 * np.sin(2 * np.pi * t / dur * 3 + 1.0))
    # distant clanks at fixed times (with circular wrap)
    clanks = np.zeros(n)
    for i, (tc, f, amp) in enumerate(((5.3, 410, 0.5), (13.8, 620, 0.38), (19.2, 330, 0.45), (9.7, 880, 0.25))):
        d = 0.9
        nn = n_of(d)
        x = sum(np.sin(2 * np.pi * f * k * tt(d)) * dec(nn, 0.25 / k) * (0.6 / k) for k in (1.0, 1.59, 2.37, 3.14)) * bp(noise(d, 320 + i), 500, 3000) * dec(nn, 0.02) * 0.5
        x = reverb(x, wet=0.9, dur=2.0, bright=2200, tau=0.6, seed=330 + i) * amp * 0.35
        circ_add(clanks, x, tc)
    # steam hiss at 9.2 - 10.6
    hiss = bp(noise(1.4, 340), 2200, 6500) * np.sin(np.linspace(0, np.pi, n_of(1.4))) ** 0.8 * 0.12
    hiss = reverb(hiss, wet=0.5, dur=1.2, tau=0.4, seed=341)
    circ_add(clanks, hiss, 9.2)
    mono = L * 0.32 + wind + clanks
    # gentle stereo: decorrelate highs with slight delayed copy
    delay = n_of(0.013)
    echo = np.roll(hp(mono, 900), delay) * 0.18
    left = mono + echo
    right = mono - echo
    peak = max(np.max(np.abs(left)), np.max(np.abs(right)))
    left *= 0.5 / peak  # quiet bed, ~ -12 dBFS peak
    right *= 0.5 / peak
    wav = MUS_DIR / "_amb_loop.wav"
    write_stereo_wav(wav, left, right, -1.0)
    to_ogg(wav, MUS_DIR / "amb_loop.ogg", 4)
    return dur


def vulcan_fire(seed=0):
    dur = 0.17
    n = n_of(dur)
    rng = np.random.default_rng(300 + seed)
    body = np.sin(ph(sweep(980 - seed * 70, 190, dur, 0.5))) * dec(n, 0.018) * 0.95
    sub = np.sin(ph(sweep(240, 70, dur, 0.6))) * dec(n, 0.03) * 0.55
    snap = hp(rng.uniform(-1, 1, n), 1900) * dec(n, 0.007) * 0.85
    zap = saw(sweep(3400 + seed * 260, 820, 0.06, 0.6), 0.06) * dec(n_of(0.06), 0.02) * 0.32
    zap = np.pad(zap, (0, n - len(zap)))
    x = body + sub + snap + zap
    return fade(norm(lp(x, 6800), -2.0), 0.002)


def vulcan_alt():
    dur = 0.55
    n = n_of(dur)
    x = np.zeros(n)
    for k in range(5):
        off = k * n_of(0.03)
        m = n_of(0.17)
        rng = np.random.default_rng(330 + k)
        shot = (
            np.sin(ph(sweep(1500 + k * 140, 230, 0.17, 0.5))) * dec(m, 0.021) * 0.85
            + hp(rng.uniform(-1, 1, m), 2100) * dec(m, 0.008) * 0.8
            + np.sin(ph(sweep(300, 90, 0.17, 0.6))) * dec(m, 0.03) * 0.5
        )
        take = max(0, min(m, n - off))
        x[off : off + take] += shot[:take]
    x += np.sin(ph(sweep(170, 55, dur, 0.6))) * dec(n, 0.11) * 0.95
    x = reverb(x, wet=0.16, dur=0.45, bright=5200, tau=0.16, seed=333)[:n]
    return fade(norm(x, -1.5), 0.003)


def havoc_fire():
    dur = 0.7
    t = tt(dur)
    n = n_of(dur)
    thump = np.sin(ph(sweep(200, 48, dur, 0.6))) * dec(n, 0.055) * 1.15
    rush = bp(noise(dur, 340), 300, 3400) * (0.3 + 0.7 * np.clip(t / 0.18, 0, 1)) * dec(n, 0.24) * 0.95
    ign = hp(noise(dur, 341), 2700) * dec(n, 0.028) * 0.75
    x = thump + rush + ign
    x = reverb(x, wet=0.16, dur=0.5, bright=3200, tau=0.2, seed=342)[:n]
    return fade(norm(x, -1.5), 0.004)


def _loudness_norm(left, right, target=-16.0, ceiling=0.82):
    """Normalise a stereo loop to the project music target (-16 LUFS, true-peak headroom)."""
    import pyloudnorm as pyln

    meter = pyln.Meter(SR)
    st = np.stack([left, right], -1)
    lufs = meter.integrated_loudness(st)
    gain = 10.0 ** ((target - lufs) / 20.0)
    left = left * gain
    right = right * gain
    peak = max(np.max(np.abs(left)), np.max(np.abs(right)))
    if peak > ceiling:
        left *= ceiling / peak
        right *= ceiling / peak
    return left, right


def _combat_track(name, bpm, bars, bass_pat, arp_notes, seed, lead_from=4, double_kick=False, bright=3400, arp_gain=0.5, lead_wave="sq"):
    """Parametric seamless combat loop: four-on-the-floor drums, 16th bass, arp lead + reverb."""
    beat = 60.0 / bpm
    total = bars * 4 * beat
    n = int(round(total * SR))
    dry = np.zeros(n + n_of(2.0))
    bass = np.zeros(n + n_of(1.0))
    lead = np.zeros(n + n_of(2.0))
    rng = np.random.default_rng(seed)

    def kick(amp=1.0):
        d = 0.32
        x = np.sin(ph(sweep(130, 42, d, 0.55))) * dec(n_of(d), 0.08) + hp(noise(d, int(rng.integers(0, 1e6))), 1800) * dec(n_of(d), 0.004) * 0.35
        return sat(x, 1.8) * amp

    def snare(amp=1.0):
        d = 0.3
        nn = n_of(d)
        x = bp(noise(d, int(rng.integers(0, 1e6))), 1100, 4300) * dec(nn, 0.07) * 0.9 + np.sin(2 * np.pi * 190 * np.arange(nn) / SR) * dec(nn, 0.04) * 0.6
        return sat(x, 1.6) * amp

    def hat(amp=1.0, tau=0.018):
        d = 0.08
        return hp(noise(d, int(rng.integers(0, 1e6))), 6500) * dec(n_of(d), tau) * amp

    def bass_note(f, dur, amp=1.0):
        nn = n_of(dur)
        t = np.arange(nn) / SR
        x = saw(f, dur) * 0.62 + square(f * 0.999, dur) * 0.33 + np.sin(2 * np.pi * f * 0.5 * t) * 0.3
        x = lp(x, 500, 2) * 0.7 + lp(x, 1250, 2) * 0.5 * np.exp(-t * 9)
        return sat(x, 2.2) * np.exp(-t * 2.2) * att(nn, 0.004) * amp

    def lead_note(f, dur, amp=1.0):
        nn = n_of(dur)
        t = np.arange(nn) / SR
        if lead_wave == "bell":
            x = tri(f, dur) * 0.55 + np.sin(2 * np.pi * f * 2.0 * t) * 0.4 + saw(f * 1.004, dur) * 0.18
            x = lp(x, 4200, 2) * np.exp(-t * 4.2) * att(nn, 0.004)
        elif lead_wave == "saw":
            x = saw(f, dur) * 0.55 + saw(f * 1.006, dur) * 0.35 + square(f * 0.5, dur) * 0.25
            x = lp(x, 2400, 2) * np.exp(-t * 3.2) * att(nn, 0.004)
        else:
            x = square(f, dur) * 0.5 + saw(f * 1.003, dur) * 0.4 + tri(f * 2.0, dur) * 0.2
            x = lp(x, 2600, 2) * np.exp(-t * 3.5) * att(nn, 0.004)
        return x * amp

    step = beat / 4.0
    for bar in range(bars):
        t_bar = bar * 4 * beat
        for b in range(4):
            t_b = t_bar + b * beat
            circ_add(dry, kick(1.0 if b == 0 else 0.92), t_b)
            if double_kick and b in (1, 3):
                circ_add(dry, kick(0.55), t_b + step * 2)
            if b % 2 == 1:
                circ_add(dry, snare(0.95), t_b)
            elif bar >= 4 and b == 2:
                circ_add(dry, snare(0.25), t_b + step * 2)
            for h in range(4):
                acc = 1.0 if h == 2 else 0.45
                if bar >= 1 or h == 2:
                    circ_add(dry, hat(acc * 0.5, 0.014 if h != 2 else 0.04), t_b + h * step)
        if bar in (3, 7, 11):
            circ_add(dry, snare(0.8), t_bar + 3.5 * beat)
            circ_add(dry, snare(0.9), t_bar + 3.75 * beat)
        for si in range(16):
            idx = (bar % 2) * 16 + si
            f = bass_pat[idx]
            note = bass_note(f, step * 0.92, 0.85 if si % 4 != 0 else 1.0)
            circ_add(bass, note, t_bar + si * step)
        if bar >= lead_from:
            for si in range(16):
                f = arp_notes[si]
                note = lead_note(f, step * 0.85, arp_gain if si % 2 == 0 else arp_gain * 0.7)
                circ_add(lead, note, t_bar + si * step)
                circ_add(lead, note * 0.3, t_bar + si * step + step * 3)
        if bar in (3, 7, 11):
            d = 4 * beat
            tt_ = np.arange(n_of(d)) / SR / d
            ris = bp(noise(d, seed + bar), 500, 5000) * (tt_ ** 2.5) * 0.5
            circ_add(dry, ris, t_bar)

    def fold(buf):
        out = buf[:n].copy()
        tail = buf[n:]
        k = 0
        while k < len(tail):
            m = min(len(tail) - k, n)
            out[:m] += tail[k:k + m]
            k += m
        return out

    def circ_reverb(buf, wet, rseed, tau=0.35, bright=3000, dur=1.4):
        ir = make_ir(dur, rseed, bright, tau)
        w = signal.fftconvolve(np.concatenate([buf, buf, buf]), ir)
        seg = w[2 * n: 2 * n + len(ir) + n]
        folded = seg[:n].copy()
        folded[: len(seg) - n] += seg[n:]
        return buf + folded * wet

    dr = fold(dry) + fold(bass) * 0.85
    ld = fold(lead)
    left = dr + ld * 0.55 + circ_reverb(ld, 0.35, seed + 1, bright=bright) * 0.5
    right = dr + ld * 0.5 + circ_reverb(ld * 0.95, 0.35, seed + 2, bright=bright - 400) * 0.55
    mid = (left + right) * 0.5
    left = mid + (left - mid) * 1.2
    right = mid + (right - mid) * 1.2
    lim = max(np.max(np.abs(left)), np.max(np.abs(right)))
    gain = 0.89 / lim * 1.6
    left = soft_clip(left * gain, 1.9)
    right = soft_clip(right * gain, 1.9)
    lim = max(np.max(np.abs(left)), np.max(np.abs(right)))
    left *= 0.92 / lim
    right *= 0.92 / lim
    left, right = _loudness_norm(left, right)
    wav = MUS_DIR / ("_%s.wav" % name)
    write_stereo_wav(wav, left, right, -1.0, normalize=False)
    to_ogg(wav, MUS_DIR / ("%s.ogg" % name), 5)
    return total


def combat_arc9():
    # ARC-9 docklands: 132 bpm, D minor industrial drive
    bass_pat = [73.42, 73.42, 87.31, 73.42, 73.42, 73.42, 98.0, 73.42, 73.42, 73.42, 87.31, 73.42, 65.41, 65.41, 87.31, 61.74,
                73.42, 73.42, 87.31, 73.42, 73.42, 73.42, 98.0, 73.42, 82.41, 82.41, 98.0, 82.41, 87.31, 87.31, 73.42, 73.42]
    arp = [587.33, 698.46, 880.0, 698.46, 587.33, 880.0, 1046.5, 880.0,
           440.0, 523.25, 659.25, 523.25, 440.0, 659.25, 783.99, 659.25]
    return _combat_track("combat_arc9", 132.0, 12, bass_pat, arp, 401, lead_from=4, bright=3200, lead_wave="sq")


def combat_kepler():
    # KEPLER-442b glass reef: 124 bpm, A minor, bell-like glassy arp
    bass_pat = [55.0, 55.0, 65.41, 55.0, 55.0, 55.0, 73.42, 55.0, 55.0, 55.0, 65.41, 55.0, 82.41, 82.41, 65.41, 61.74,
                55.0, 55.0, 65.41, 55.0, 55.0, 55.0, 73.42, 55.0, 61.74, 61.74, 73.42, 61.74, 55.0, 55.0, 49.0, 49.0]
    arp = [659.25, 783.99, 987.77, 783.99, 659.25, 987.77, 1174.66, 987.77,
           523.25, 659.25, 783.99, 659.25, 523.25, 783.99, 880.0, 783.99]
    return _combat_track("combat_kepler", 124.0, 12, bass_pat, arp, 411, lead_from=2, bright=4400, arp_gain=0.42, lead_wave="bell")


def combat_vesta():
    # VESTA-9 cryo vault / core: 138 bpm, C minor, saw lead, cold and urgent
    bass_pat = [65.41, 65.41, 77.78, 65.41, 65.41, 65.41, 87.31, 65.41, 65.41, 65.41, 77.78, 65.41, 58.27, 58.27, 77.78, 55.0,
                65.41, 65.41, 77.78, 65.41, 65.41, 65.41, 87.31, 65.41, 73.42, 73.42, 87.31, 73.42, 77.78, 77.78, 65.41, 65.41]
    arp = [622.25, 783.99, 932.33, 783.99, 622.25, 932.33, 1046.5, 932.33,
           466.16, 622.25, 783.99, 622.25, 466.16, 783.99, 932.33, 783.99]
    return _combat_track("combat_vesta", 138.0, 12, bass_pat, arp, 421, lead_from=3, bright=3600, arp_gain=0.46, lead_wave="saw")


def boss_loop():
    # OVERPRESSURE CORE boss: 164 bpm, E minor, double kick, dense saw arps from bar 1
    bass_pat = [41.2, 41.2, 49.0, 41.2, 41.2, 41.2, 55.0, 41.2, 41.2, 41.2, 49.0, 41.2, 36.71, 36.71, 49.0, 43.65,
                41.2, 41.2, 49.0, 41.2, 41.2, 41.2, 55.0, 41.2, 46.25, 46.25, 55.0, 46.25, 49.0, 49.0, 41.2, 41.2]
    arp = [659.25, 783.99, 987.77, 783.99, 659.25, 987.77, 1174.66, 987.77,
           587.33, 739.99, 880.0, 739.99, 587.33, 880.0, 1108.73, 880.0]
    return _combat_track("boss_loop", 164.0, 8, bass_pat, arp, 431, lead_from=0, double_kick=True, bright=3800, arp_gain=0.44, lead_wave="saw")


# ---------- v3.0 mechanics / event SFX ----------
def pressure_ready():
    dur = 0.55
    n = n_of(dur)
    t = tt(dur)
    rise = np.sin(2 * np.pi * (420 + 900 * (t / dur) ** 1.6) * t) * (0.4 + 0.6 * t / dur)
    shimmer = np.sin(2 * np.pi * 1680 * t) * np.exp(-((t - 0.40) / 0.05) ** 2) * 0.5
    tick = hp(noise(dur, 511), 4200) * dec(n, 0.03) * 0.35
    x = rise * 0.5 + shimmer + tick
    x = reverb(x, wet=0.25, dur=0.5, bright=4200, tau=0.2, seed=512)[:n]
    return fade(norm(x, -2.0), 0.004)


def pressure_vent():
    dur = 1.5
    n = n_of(dur)
    t = tt(dur)
    boom = explosion("big")[:n]
    if len(boom) < n:
        boom = np.pad(boom, (0, n - len(boom)))
    rush = bp(noise(dur, 513), 280, 5200) * (0.2 + 0.8 * np.exp(-t * 2.6))
    sub = np.sin(ph(sweep(95, 28, dur, 0.7))) * dec(n, 0.24) * 1.2
    x = boom * 0.8 + rush * 0.85 + sub
    x = reverb(x, wet=0.24, dur=1.2, bright=3000, tau=0.35, seed=514)[:n]
    return fade(norm(x, -1.5), 0.004)


def wave_parry():
    dur = 0.9
    n = n_of(dur)
    t = tt(dur)
    ring = sum(
        np.sin(2 * np.pi * f * t) * dec(n, tau) * a
        for f, a, tau in ((720, 0.5, 0.09), (1130, 0.34, 0.06), (1890, 0.26, 0.035), (2640, 0.15, 0.02))
    )
    whump = np.sin(ph(sweep(240, 52, 0.3, 0.6))) * dec(n_of(0.3), 0.07) * 0.9
    air = bp(noise(dur, 515), 900, 6000) * np.exp(-((t - 0.09) / 0.06) ** 2) * 0.7
    x = np.zeros(n)
    x += ring + air
    x[: n_of(0.3)] += whump
    x = reverb(x, wet=0.3, dur=1.0, bright=5200, tau=0.22, seed=516)[:n]
    return fade(norm(sat(x, 1.6), -1.5), 0.003)


def disarm():
    dur = 0.75
    n = n_of(dur)
    t = tt(dur)
    clank = sum(
        np.sin(2 * np.pi * f * t) * dec(n, tau) * a
        for f, a, tau in ((510, 0.6, 0.05), (870, 0.4, 0.035), (1420, 0.25, 0.02))
    )
    tear = bp(noise(dur, 517), 1200, 6500) * dec(n, 0.045) * 0.9
    fizz = hp(noise(dur, 518), 3600) * np.exp(-t * 6.0) * 0.5
    clunk = np.sin(ph(sweep(180, 45, 0.25, 0.6))) * dec(n_of(0.25), 0.05) * 0.8
    x = clank + tear + fizz
    x[: n_of(0.25)] += clunk
    x = reverb(x, wet=0.16, dur=0.6, bright=4200, tau=0.18, seed=519)[:n]
    return fade(norm(sat(x, 1.5), -1.5), 0.003)


def tether():
    dur = 0.6
    n = n_of(dur)
    t = tt(dur)
    zip_ = np.sin(ph(sweep(560, 2400, dur, 0.55))) * (0.35 + 0.65 * np.exp(-t * 5.0)) * 0.5
    twang = sum(
        np.sin(2 * np.pi * f * t + 0.4 * np.sin(2 * np.pi * 26 * t)) * dec(n, tau) * a
        for f, a, tau in ((196, 0.5, 0.14), (392, 0.28, 0.09), (784, 0.14, 0.05))
    )
    hiss = hp(noise(dur, 520), 5200) * dec(n, 0.05) * 0.45
    x = zip_ + twang + hiss
    x = reverb(x, wet=0.18, dur=0.6, bright=4600, tau=0.2, seed=521)[:n]
    return fade(norm(x, -2.0), 0.003)


def relay_overload():
    dur = 1.3
    n = n_of(dur)
    t = tt(dur)
    hum_f = 90 + 380 * (t / dur) ** 1.8
    hum = np.sin(ph(hum_f)) * (0.25 + 0.75 * (t / dur)) * 0.55 + np.sin(ph(hum_f * 2.01)) * 0.22
    arc = bp(noise(dur, 522), 1400, 7500) * (0.25 + 0.75 * (t / dur) ** 2) * 0.55
    zap = np.sin(2 * np.pi * 46 * t + 4 * np.sin(2 * np.pi * 2100 * t)) * 0.25 * (t / dur)
    x = hum + arc + zap
    x = reverb(x, wet=0.24, dur=1.0, bright=4200, tau=0.3, seed=523)[:n]
    return fade(norm(sat(x, 1.7), -1.5), 0.003)


def tide():
    dur = 2.4
    n = n_of(dur)
    t = tt(dur)
    swell = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 1.4
    wash = bp(noise(dur, 524), 160, 2600) * swell * 0.8
    foam = bp(noise(dur, 525), 2200, 6800) * (swell ** 2.4) * 0.45
    low = np.sin(2 * np.pi * (54 + 14 * swell) * t) * swell * 0.4
    x = wash + foam + low
    x = reverb(x, wet=0.22, dur=1.6, bright=3000, tau=0.45, seed=526)[:n]
    return fade(norm(x, -2.5), 0.01)


def squall_thunder():
    dur = 2.2
    n = n_of(dur)
    t = tt(dur)
    crack = hp(noise(dur, 527), 900) * dec(n, 0.012) * 1.0 + bp(noise(dur, 528), 400, 5200) * dec(n, 0.05) * 0.9
    rumble = lp(noise(dur, 529), 140) * dec(n, 0.65) * 1.6 + np.sin(ph(sweep(70, 32, dur, 0.7))) * dec(n, 0.4) * 0.9
    roll = lp(noise(dur, 530), 220) * np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 2 * 0.5
    x = crack * 0.8 + rumble + roll
    x = reverb(x, wet=0.34, dur=2.0, bright=2200, tau=0.6, seed=531)[:n]
    return fade(norm(sat(x, 1.8), -1.5), 0.004)


def whiteout():
    dur = 2.2
    n = n_of(dur)
    t = tt(dur)
    env = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 0.8
    howl = bp(noise(dur, 532), 220, 1700) * env * (0.65 + 0.35 * np.sin(2 * np.pi * 0.9 * t + 1.0))
    whistle = np.sin(ph(sweep(430, 780, dur, 0.8) + 16 * np.sin(2 * np.pi * 3.2 * t))) * env * 0.12
    hiss = bp(noise(dur, 533), 1800, 5600) * env * 0.35
    x = howl * 0.8 + whistle + hiss
    x = reverb(x, wet=0.26, dur=1.4, bright=3200, tau=0.4, seed=534)[:n]
    return fade(norm(x, -2.5), 0.015)


def bulwark_shield_break():
    dur = 1.1
    n = n_of(dur)
    t = tt(dur)
    shat = sum(
        np.sin(2 * np.pi * f * t) * dec(n, tau) * a
        for f, a, tau in ((920, 0.45, 0.07), (1480, 0.35, 0.05), (2330, 0.25, 0.03), (3400, 0.16, 0.018))
    )
    arc = bp(noise(dur, 535), 1200, 7800) * dec(n, 0.12) * 0.8
    drop = np.sin(ph(sweep(300, 55, 0.5, 0.6))) * dec(n_of(0.5), 0.09) * 0.8
    x = shat + arc
    x[: n_of(0.5)] += drop
    x = reverb(x, wet=0.22, dur=0.9, bright=5000, tau=0.25, seed=536)[:n]
    return fade(norm(sat(x, 1.6), -1.5), 0.003)


def spawn_warn():
    dur = 0.5
    n = n_of(dur)
    out = np.zeros(n)
    for k, off in enumerate((0.0, 0.24)):
        d = 0.12
        m = n_of(d)
        tt_ = np.arange(m) / SR
        ping = (
            np.sin(2 * np.pi * (880 if k == 0 else 1180) * tt_) * dec(m, 0.03) * 0.7
            + np.sin(2 * np.pi * (1760 if k == 0 else 2360) * tt_) * dec(m, 0.018) * 0.25
        )
        i = n_of(off)
        take = min(m, n - i)
        out[i : i + take] += ping[:take]
    out = reverb(out, wet=0.2, dur=0.4, bright=4200, tau=0.12, seed=537)[:n]
    return fade(norm(out, -3.0), 0.003)


# ============================== registry & main ==============================
SINGLE = {
    "shotgun_fire_1": lambda: shotgun_fire(1), "shotgun_fire_2": lambda: shotgun_fire(2), "shotgun_fire_3": lambda: shotgun_fire(3),
    "shotgun_pump": shotgun_pump, "shotgun_reload": shotgun_reload, "core_fire": core_fire, "core_bounce": core_bounce,
    "railgun_charge": railgun_charge, "railgun_full": railgun_full, "railgun_fire": railgun_fire,
    "rocket_fire": rocket_fire, "rocket_fly": rocket_fly,
    "explosion_small": lambda: explosion("small"), "explosion_rocket": lambda: explosion("rocket"), "explosion_big": lambda: explosion("big"),
    "shockwave_pass": shockwave_pass, "wave_jump": wave_jump, "dash": dash, "slide": slide,
    "jump": jump, "land_1": lambda: land(1), "land_2": lambda: land(2),
    "step_1": lambda: step(1), "step_2": lambda: step(2), "step_3": lambda: step(3), "step_4": lambda: step(4),
    "hurt_1": lambda: hurt(1), "hurt_2": lambda: hurt(2), "hurt_3": lambda: hurt(3), "death": death,
    "parry": parry, "parry_fail": parry_fail, "heal": heal,
    "bolt_fire_1": lambda: bolt_fire(1), "bolt_fire_2": lambda: bolt_fire(2), "bolt_hit": bolt_hit, "projectile_parried": projectile_parried,
    "trooper_death": trooper_death, "stinger_screech": stinger_screech, "stinger_lunge": stinger_lunge, "stinger_death": stinger_death,
    "sapper_beep": sapper_beep, "sapper_explode": sapper_explode, "bulwark_step": bulwark_step, "bulwark_fire": bulwark_fire,
    "bulwark_stomp": bulwark_stomp, "bulwark_shield_hit": bulwark_shield_hit, "bulwark_death": bulwark_death,
    "wave_horn": wave_horn, "wave_clear": wave_clear, "rank_up": rank_up, "ui_start": ui_start,
    "victory_sting": victory_sting, "defeat_sting": defeat_sting, "hitmarker": hitmarker, "kill_confirm": kill_confirm, "weak_hit": weak_hit,
    "weapon_switch": weapon_switch, "dry_fire": dry_fire,
    "blade_swing": blade_swing, "blade_hit": blade_hit, "slam_start": slam_start, "slam_hit": slam_hit,
    "thumper_fire": thumper_fire, "thumper_launch": thumper_launch, "ui_click": ui_click,
    "vulcan_fire_1": lambda: vulcan_fire(1), "vulcan_fire_2": lambda: vulcan_fire(2), "vulcan_fire_3": lambda: vulcan_fire(3),
    "vulcan_alt": vulcan_alt, "havoc_fire": havoc_fire,
    "explosion_large": lambda: explosion("big"),
    "pressure_ready": pressure_ready, "pressure_vent": pressure_vent, "wave_parry": wave_parry,
    "disarm": disarm, "tether": tether, "relay_overload": relay_overload, "tide": tide,
    "squall_thunder": squall_thunder, "whiteout": whiteout,
    "bulwark_shield_break": bulwark_shield_break, "spawn_warn": spawn_warn,
}
LOOPS = {
    "combat_loop": combat_loop,
    "amb_loop": amb_loop,
    "combat_arc9": combat_arc9,
    "combat_kepler": combat_kepler,
    "combat_vesta": combat_vesta,
    "boss_loop": boss_loop,
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    args = ap.parse_args()
    only = [s.strip() for s in args.only.split(",") if s.strip()]
    t0 = time.time()
    for name, fn in SINGLE.items():
        if only and name not in only:
            continue
        x = fn()
        write_wav(SFX_DIR / f"{name}.wav", x)
    for name, fn in LOOPS.items():
        if only and name not in only:
            continue
        dur = fn()
        print(f"loop {name}: {dur:.2f}s")
    print(f"audio synthesis done in {time.time() - t0:.1f}s: {len(list(SFX_DIR.glob('*.wav')))} sfx wav, {len(list(MUS_DIR.glob('*.ogg')))} ogg")


if __name__ == "__main__":
    main()
