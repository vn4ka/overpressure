#!/usr/bin/env python3
"""Procedural PBR-ish textures + FX sprites for OVERPRESSURE (numpy + Pillow, all original).

Run:  ~/.local/share/game-dev/venv/bin/python tools/textures/gen_textures.py
Outputs: assets/textures/env/*.png, assets/textures/fx/*.png, assets/textures/decals/*.png
All surface textures tile seamlessly (periodic noise via FFT).
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
ENV = ROOT / "assets/textures/env"
FX = ROOT / "assets/textures/fx"
DEC = ROOT / "assets/textures/decals"
for d in (ENV, FX, DEC):
    d.mkdir(parents=True, exist_ok=True)


# ---------- periodic utilities ----------
def spectral(size, beta=2.0, seed=0, ax=1.0, ay=1.0):
    rng = np.random.default_rng(seed)
    w = rng.normal(size=(size, size))
    F = np.fft.fft2(w)
    fy = np.fft.fftfreq(size)[:, None] * size * ay
    fx = np.fft.fftfreq(size)[None, :] * size * ax
    f = np.sqrt(fx * fx + fy * fy)
    f[0, 0] = 1.0
    out = np.real(np.fft.ifft2(F / (f ** beta)))
    out[0, 0] = 0
    return out


def n01(a):
    lo, hi = np.percentile(a, 1), np.percentile(a, 99)
    return np.clip((a - lo) / (hi - lo + 1e-9), 0.0, 1.0)


def gblur(a, sigma):
    if sigma <= 0:
        return a
    n = a.shape[0]
    F = np.fft.fft2(a)
    fx = np.fft.fftfreq(n)[None, :]
    fy = np.fft.fftfreq(a.shape[1])[:, None] if a.shape[0] != a.shape[1] else np.fft.fftfreq(n)[:, None]
    fy = np.fft.fftfreq(a.shape[0])[:, None]
    k = np.exp(-2.0 * (np.pi * sigma) ** 2 * (fx * fx + fy * fy))
    return np.real(np.fft.ifft2(F * k))


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0 + 1e-9), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def normal_from_height(h, strength=6.0):
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * 0.5 * strength
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * 0.5 * strength
    nx, ny, nz = -dx, dy, np.ones_like(h)
    l = np.sqrt(nx * nx + ny * ny + nz * nz)
    return ((np.stack([nx / l, ny / l, nz / l], -1) * 0.5 + 0.5) * 255.0 + 0.5).astype(np.uint8)


def save_rgb(path, arr):
    Image.fromarray((np.clip(arr, 0, 1) * 255.0 + 0.5).astype(np.uint8), "RGB").save(path)


def save_rgba(path, arr):
    Image.fromarray((np.clip(arr, 0, 1) * 255.0 + 0.5).astype(np.uint8), "RGBA").save(path)


def grid(size):
    y, x = np.mgrid[0:size, 0:size].astype(np.float64)
    return x / size, y / size


def col(c):
    return np.array(c, dtype=np.float64)[None, None, :]


# ---------- surface textures ----------
def concrete_floor(n=1024):
    big = n01(spectral(n, 2.4, 1))
    med = n01(spectral(n, 1.6, 2))
    fine = n01(spectral(n, 0.6, 3))
    u, v = grid(n)
    # expansion joints every half tile
    jx = np.minimum(np.abs(((u * 2) % 1.0) - 0.0), 1.0 - ((u * 2) % 1.0)) * 2  # 0 at seam
    jy = np.minimum(np.abs(((v * 2) % 1.0) - 0.0), 1.0 - ((v * 2) % 1.0)) * 2
    # distance to nearest seam in tile units (seams at 0 and 0.5)
    dx = np.abs(((u + 0.25) % 0.5) - 0.25)
    dy = np.abs(((v + 0.25) % 0.5) - 0.25)
    seam = np.exp(-(dx / 0.0028) ** 2) + np.exp(-(dy / 0.0028) ** 2)
    seam = np.clip(seam, 0, 1)
    groove = gblur(seam, 2.0)
    # cracks: random walk lines drawn with PIL, periodic
    rng = np.random.default_rng(11)
    img = Image.new("L", (n, n), 0)
    dr = ImageDraw.Draw(img)
    for _ in range(7):
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        ang = rng.uniform(0, 2 * np.pi)
        pts = [(x, y)]
        for _s in range(rng.integers(18, 42)):
            ang += rng.normal(0, 0.5)
            x += np.cos(ang) * rng.uniform(10, 24)
            y += np.sin(ang) * rng.uniform(10, 24)
            pts.append((x, y))
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                dr.line([(px + ox, py + oy) for px, py in pts], fill=int(rng.uniform(150, 255)), width=2)
    cracks = gblur(np.asarray(img, dtype=np.float64) / 255.0, 0.7)
    cracks = np.clip(cracks * 1.6, 0, 1)
    # stains / oil patches
    stain = smooth(0.55, 0.85, n01(spectral(n, 2.8, 5)))
    oil = smooth(0.62, 0.9, n01(spectral(n, 2.2, 6)))
    base = 0.30 + 0.12 * (big - 0.5) + 0.07 * (med - 0.5) + 0.04 * (fine - 0.5)
    base = base - 0.10 * stain - 0.16 * oil
    base = base - 0.16 * groove - 0.15 * cracks
    tint = np.stack([base * 1.0, base * 0.985, base * 0.95], -1)
    # subtle rust-brown staining near cracks
    rust = np.clip(cracks * 0.5 + stain * 0.15, 0, 1)
    tint[..., 0] += rust * 0.05
    tint[..., 1] -= rust * 0.02
    tint[..., 2] -= rust * 0.04
    save_rgb(ENV / "concrete_floor_albedo.png", tint)
    h = 0.55 * big + 0.25 * med + 0.2 * fine - 0.5 * groove - 0.45 * cracks
    save_rgb(ENV / "concrete_floor_normal.png", normal_from_height(gblur(h, 1.0), 9.0))
    rough = np.clip(0.82 + 0.1 * (med - 0.5) - 0.3 * oil - 0.05 * stain, 0.35, 1.0)
    save_rgb(ENV / "concrete_floor_rough.png", np.stack([rough] * 3, -1))


def metal_panel(n=1024):
    u, v = grid(n)
    big = n01(spectral(n, 2.2, 21))
    med = n01(spectral(n, 1.4, 22))
    fine = n01(spectral(n, 0.5, 23))
    # vertical panel seams every 1/4, horizontal seam every half
    du = np.abs(((u + 0.125) % 0.25) - 0.125)
    dv = np.abs(((v + 0.25) % 0.5) - 0.25)
    seam_v = np.exp(-(du / 0.004) ** 2)
    seam_h = np.exp(-(dv / 0.005) ** 2)
    bevel = np.exp(-((du - 0.012) / 0.012) ** 2) * 0.5
    seam = np.clip(seam_v + seam_h, 0, 1)
    # rivets along seams
    rv = np.zeros((n, n))
    for cx in (0.0, 0.25, 0.5, 0.75):
        for k in range(16):
            cy = (k + 0.5) / 16.0
            d2 = ((u - cx - 0.018) % 1.0) ** 2 + ((v - cy + 0.5) % 1.0 - 0.5) ** 2
            rv = np.maximum(rv, np.exp(-(d2 / 0.00012)))
    rivet = np.clip(rv * 1.3, 0, 1) * (1 - seam)
    # chipped paint / wear
    wear = smooth(0.72, 0.95, n01(spectral(n, 1.8, 24)))
    # rust streaks: vertical smear of thresholded noise
    src = (n01(spectral(n, 1.5, 25)) > 0.72).astype(np.float64)
    streak = np.zeros_like(src)
    for i in range(1, n):
        streak[i] = np.maximum(src[i] * 0.9, streak[i - 1] * 0.965)
    streak = gblur(streak, 1.2)
    streak = np.clip(streak * 1.3, 0, 1)
    base = np.array([0.23, 0.27, 0.29])
    paint = base[None, None, :] * (0.82 + 0.3 * (big[..., None] - 0.5) + 0.12 * (med[..., None] - 0.5))
    paint += np.array([0.05, 0.06, 0.06]) * bevel[..., None]
    paint *= (1.0 - 0.55 * seam[..., None]) * (1.0 - 0.18 * streak[..., None] * np.array([0.2, -0.2, -0.4])[None, None, :] - 0.0)
    rust_c = np.array([0.36, 0.17, 0.07])
    paint = paint * (1 - wear[..., None] * 0.6) + rust_c[None, None, :] * (wear[..., None] * 0.6)
    paint = paint * (1 - streak[..., None] * 0.45) + np.array([0.40, 0.16, 0.06])[None, None, :] * (streak[..., None] * 0.45)
    paint = paint * (1 + 0.14 * rivet[..., None]) + 0.03 * (fine[..., None] - 0.5)
    save_rgb(ENV / "metal_panel_albedo.png", paint)
    h = 0.3 * big + 0.2 * med + 0.1 * fine - 0.8 * seam + 0.5 * rivet + 0.3 * wear
    save_rgb(ENV / "metal_panel_normal.png", normal_from_height(gblur(h, 0.8), 8.0))


def container(name, paint_rgb, seed=31, n=1024):
    u, v = grid(n)
    big = n01(spectral(n, 2.2, seed))
    med = n01(spectral(n, 1.5, seed + 1))
    fine = n01(spectral(n, 0.6, seed + 2))
    # corrugated vertical ribs (trapezoid wave, 16 ribs)
    rib_phase = (u * 16.0) % 1.0
    rib = np.where(rib_phase < 0.5, smooth(0.0, 0.12, rib_phase) * (1 - smooth(0.38, 0.5, rib_phase)), 0.0)
    rib_shade = 0.62 + 0.38 * rib + 0.12 * np.sin(rib_phase * 2 * np.pi)
    # top & bottom rails (horizontal flat bars)
    rail = (v < 0.07) | (v > 0.93)
    rail_edge = np.exp(-((v - 0.07) / 0.006) ** 2) + np.exp(-((v - 0.93) / 0.006) ** 2)
    # door seam in the middle
    door_gap = np.exp(-((np.abs(u - 0.5)) / 0.004) ** 2) + np.exp(-((np.abs(v - 0.5)) / 0.003) ** 2) * (np.abs(u - 0.5) < 0.22)
    door_gap = np.clip(door_gap, 0, 1)
    # rust & grime, heavier near the bottom
    rust_n = n01(spectral(n, 1.7, seed + 3))
    bottom = smooth(0.62, 0.98, v)
    rust = smooth(0.58, 0.85, rust_n + bottom * 0.28)
    scratch = smooth(0.8, 0.97, n01(spectral(n, 0.9, seed + 4, ax=0.15, ay=1.0)))
    base = np.array(paint_rgb)
    c = base[None, None, :] * (0.78 + 0.3 * (big[..., None] - 0.5) + 0.12 * (med[..., None] - 0.5))
    c = c * rib_shade[..., None]
    c = np.where(rail[..., None], c * 1.08 + 0.02, c)
    c = c * (1 - 0.5 * door_gap[..., None])
    c = c * (1 - 0.55 * rail_edge[..., None])
    rust_c = np.array([0.33, 0.16, 0.07]) * (0.8 + 0.4 * fine[..., None])
    c = c * (1 - rust[..., None] * 0.78) + rust_c * (rust[..., None] * 0.78)
    c = c + 0.10 * scratch[..., None] * np.array([0.6, 0.6, 0.58])[None, None, :]
    c = c * (0.92 + 0.16 * fine[..., None])
    save_rgb(ENV / f"{name}_albedo.png", c)
    h = (0.55 * rib * (~rail)) + 0.6 * rail.astype(float) - 0.8 * door_gap - 0.15 * rust + 0.1 * med
    save_rgb(ENV / f"{name}_normal.png", normal_from_height(gblur(h, 0.8), 9.0))


def hazard(n=512):
    u, v = grid(n)
    s = ((u + v) * 5.0) % 1.0  # diagonal stripes
    stripe = (s < 0.5).astype(np.float64)
    yellow = np.array([0.82, 0.60, 0.06])
    black = np.array([0.06, 0.06, 0.065])
    c = yellow[None, None, :] * stripe[..., None] + black[None, None, :] * (1 - stripe[..., None])
    big = n01(spectral(n, 2.0, 41))
    fine = n01(spectral(n, 0.7, 42))
    wear = smooth(0.6, 0.92, n01(spectral(n, 1.6, 43)))
    grime = smooth(0.55, 0.9, n01(spectral(n, 2.4, 44)))
    c = c * (0.8 + 0.35 * (big[..., None] - 0.5) + 0.15 * (fine[..., None] - 0.5))
    c = c * (1 - 0.55 * wear[..., None]) + np.array([0.28, 0.27, 0.25])[None, None, :] * (0.55 * wear[..., None])
    c = c * (1 - 0.5 * grime[..., None]) + np.array([0.12, 0.10, 0.08])[None, None, :] * (0.5 * grime[..., None])
    save_rgb(ENV / "hazard_stripes.png", c)
    return c


def crate_metal(n=512):
    u, v = grid(n)
    big = n01(spectral(n, 2.0, 51))
    med = n01(spectral(n, 1.3, 52))
    fine = n01(spectral(n, 0.6, 53))
    # border frame + X brace pattern painted darker/lighter
    edge = np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v))
    frame = (edge < 0.085).astype(float)
    diag1 = np.abs(u - v) < 0.045
    diag2 = np.abs(u + v - 1.0) < 0.045
    brace = ((diag1 | diag2) & (edge > 0.03)).astype(float)
    recess = ((edge > 0.085) & (brace < 0.5)).astype(float)
    panel = frame * 0.25 + brace * 0.35 + recess * 0.0
    base = np.array([0.22, 0.26, 0.19])
    c = base[None, None, :] * (0.8 + 0.32 * (big[..., None] - 0.5) + 0.12 * (med[..., None] - 0.5))
    c = c * (1.0 + panel[..., None] * 0.55)
    # rivets at frame corners
    rv = np.zeros((n, n))
    for cx, cy in [(0.045, 0.045), (0.955, 0.045), (0.045, 0.955), (0.955, 0.955), (0.5, 0.045), (0.5, 0.955), (0.045, 0.5), (0.955, 0.5)]:
        rv = np.maximum(rv, np.exp(-(((u - cx) ** 2 + (v - cy) ** 2) / 0.00018)))
    rust = smooth(0.74, 0.93, med)
    c = c * (1 - rust[..., None] * 0.7) + np.array([0.34, 0.17, 0.07])[None, None, :] * rust[..., None] * 0.7
    # hazard band strip near top & bottom
    band = ((v > 0.12) & (v < 0.19)) | ((v > 0.81) & (v < 0.88))
    hs = (((u + v) * 6.0) % 1.0 < 0.5)
    yb = np.where(hs[..., None], np.array([0.78, 0.58, 0.08])[None, None, :], np.array([0.07, 0.07, 0.07])[None, None, :])
    band_mask = (band & (frame < 0.5))[..., None]
    c = np.where(band_mask, yb * (0.8 + 0.3 * fine[..., None]), c)
    c = c * (1 + 0.12 * rv[..., None]) + 0.025 * (fine[..., None] - 0.5)
    save_rgb(ENV / "crate_metal_albedo.png", c)
    h = 0.4 * frame + 0.45 * brace + 0.5 * rv - 0.3 * rust + 0.15 * med
    save_rgb(ENV / "crate_metal_normal.png", normal_from_height(gblur(h, 0.8), 8.0))


def barrel_red(n=512):
    u, v = grid(n)
    big = n01(spectral(n, 2.0, 61))
    med = n01(spectral(n, 1.4, 62))
    fine = n01(spectral(n, 0.6, 63))
    base = np.array([0.52, 0.085, 0.055])
    c = base[None, None, :] * (0.8 + 0.35 * (big[..., None] - 0.5) + 0.12 * (med[..., None] - 0.5))
    # yellow hazard band around the middle
    band = (v > 0.40) & (v < 0.60)
    hs = (((u + v) * 8.0) % 1.0 < 0.5)
    yb = np.where(hs[..., None], np.array([0.80, 0.60, 0.08])[None, None, :], np.array([0.06, 0.06, 0.06])[None, None, :])
    c = np.where(band[..., None], yb, c)
    # ribs top/bottom
    rib = np.exp(-((v - 0.06) / 0.012) ** 2) + np.exp(-((v - 0.94) / 0.012) ** 2) + np.exp(-((v - 0.72) / 0.010) ** 2) + np.exp(-((v - 0.28) / 0.010) ** 2)
    c = c * (1 + 0.25 * rib[..., None])
    rust = smooth(0.62, 0.9, med + 0.25 * smooth(0.6, 1.0, v))
    c = c * (1 - rust[..., None] * 0.65) + np.array([0.32, 0.15, 0.07])[None, None, :] * rust[..., None] * 0.65
    c *= (0.9 + 0.2 * fine[..., None])
    save_rgb(ENV / "barrel_red_albedo.png", c)


def rusty_steel(n=512):
    u, v = grid(n)
    big = n01(spectral(n, 2.2, 71))
    med = n01(spectral(n, 1.5, 72))
    fine = n01(spectral(n, 0.6, 73))
    paint = np.array([0.20, 0.21, 0.22])
    rust_c = np.array([0.30, 0.145, 0.065])
    rust = smooth(0.45, 0.8, n01(spectral(n, 1.9, 74)) + 0.15 * (big - 0.5))
    c = paint[None, None, :] * (0.8 + 0.35 * (big[..., None] - 0.5)) * (1 - rust[..., None]) + rust_c[None, None, :] * (0.75 + 0.5 * (fine[..., None] - 0.5)) * rust[..., None]
    # drip streaks
    src = (n01(spectral(n, 1.4, 75)) > 0.75).astype(float)
    dr = np.zeros_like(src)
    for i in range(1, n):
        dr[i] = np.maximum(src[i] * 0.8, dr[i - 1] * 0.97)
    dr = np.clip(gblur(dr, 1.0) * 1.4, 0, 1)
    c = c * (1 - 0.5 * dr[..., None]) + np.array([0.38, 0.15, 0.05])[None, None, :] * dr[..., None] * 0.5
    c *= (0.9 + 0.2 * fine[..., None])
    save_rgb(ENV / "rusty_steel_albedo.png", c)


def tread_plate(n=512):
    u, v = grid(n)
    big = n01(spectral(n, 2.0, 81))
    med = n01(spectral(n, 1.2, 82))
    # diamond plate: raised lozenges in offset grid
    h = np.zeros((n, n))
    for oy in range(8):
        for ox in range(8):
            cx = (ox + (0.5 if oy % 2 else 0.0) + 0.5) / 8.0
            cy = (oy + 0.5) / 8.0
            dx = ((u - cx + 0.5) % 1.0) - 0.5
            dy = ((v - cy + 0.5) % 1.0) - 0.5
            ang = np.pi / 4 if (ox + oy) % 2 == 0 else -np.pi / 4
            rx = dx * np.cos(ang) + dy * np.sin(ang)
            ry = -dx * np.sin(ang) + dy * np.cos(ang)
            h = np.maximum(h, np.exp(-((rx / 0.035) ** 2 + (ry / 0.008) ** 2)))
    h = np.clip(h * 1.2, 0, 1)
    base = np.array([0.19, 0.20, 0.21])
    rust = smooth(0.55, 0.85, n01(spectral(n, 1.8, 83)))
    c = base[None, None, :] * (0.8 + 0.3 * (big[..., None] - 0.5) + 0.12 * (med[..., None] - 0.5)) * (1 + 0.35 * h[..., None])
    c = c * (1 - rust[..., None] * 0.6) + np.array([0.32, 0.15, 0.07])[None, None, :] * rust[..., None] * 0.6
    save_rgb(ENV / "tread_plate_albedo.png", c)
    save_rgb(ENV / "tread_plate_normal.png", normal_from_height(gblur(h + 0.2 * med, 0.8), 10.0))


# ---------- v2 textures: bot armor, city facades, asphalt ----------
def bot_armor(n=512):
    """Neutral light-grey sci-fi armor plating (tintable) with seams, rivets and wear."""
    u, v = grid(n)
    big = n01(spectral(n, 2.2, 301))
    med = n01(spectral(n, 1.3, 302))
    fine = n01(spectral(n, 0.5, 303))
    # panel seams: brick-offset plates
    row = np.floor(v * 4.0)
    off = (row % 2) * 0.5
    px = ((u * 2.0 + off) % 1.0)
    py = ((v * 4.0) % 1.0)
    sx = np.minimum(px, 1.0 - px) / 2.0
    sy = np.minimum(py, 1.0 - py) / 4.0
    seam = np.clip(np.exp(-(sx / 0.0032) ** 2) + np.exp(-(sy / 0.0032) ** 2), 0, 1)
    # inset step around each plate
    inset = np.clip(np.exp(-((sx - 0.016) / 0.012) ** 2) + np.exp(-((sy - 0.014) / 0.011) ** 2), 0, 1) * (1 - seam)
    # rivets in plate corners
    rv = np.zeros((n, n))
    for k in range(4):
        for j in range(4):
            ox = ((k % 2) * 0.5 + off * 0.0)  # corners relative to untinted grid
    for gy in range(4):
        o = (gy % 2) * 0.5
        for gx in range(2):
            for fx, fy in ((0.07, 0.08), (0.43, 0.08), (0.07, 0.42), (0.43, 0.42)):
                cx = (gx * 1.0 + o + fx) / 2.0
                cy = (gy + fy) / 4.0
                dx = (u - cx + 0.5) % 1.0 - 0.5
                dy = (v - cy + 0.5) % 1.0 - 0.5
                rv = np.maximum(rv, np.exp(-((dx * dx + dy * dy) / 0.00007)))
    rivet = np.clip(rv, 0, 1) * (1 - seam)
    # micro scratches: anisotropic streaks
    scr = (n01(spectral(n, 0.9, 304, ax=0.35, ay=1.6)) > 0.90).astype(np.float64)
    scr = gblur(scr, 0.6)
    scr2 = (n01(spectral(n, 0.9, 305, ax=1.7, ay=0.3)) > 0.92).astype(np.float64)
    scr = np.clip(scr * 2.0 + scr2 * 1.5, 0, 1)
    # chipped edges near seams
    edge_wear = np.clip(np.exp(-((sx - 0.006) / 0.006) ** 2) + np.exp(-((sy - 0.005) / 0.005) ** 2), 0, 1) * smooth(0.45, 0.8, med)
    base = 0.64 + 0.10 * (big - 0.5) + 0.05 * (med - 0.5) + 0.03 * (fine - 0.5)
    base = base - 0.30 * seam - 0.06 * inset + 0.10 * rivet + 0.07 * scr + 0.07 * edge_wear
    rgb = np.stack([base * 1.0, base * 0.995, base * 0.985], -1)
    # blue-ish clearcoat tint variation
    rgb[..., 2] += 0.025 * (big - 0.5)
    save_rgb(ENV / "bot_armor_albedo.png", rgb)
    h = 0.35 * big + 0.18 * med + 0.08 * fine - 0.9 * seam - 0.25 * inset + 0.55 * rivet - 0.05 * scr
    save_rgb(ENV / "bot_armor_normal.png", normal_from_height(gblur(h, 0.7), 7.0))


def facade(name, seed, wall_rgb, lit_ratio, warm_rgb, cool_rgb, n=1024, cols=8, rows=8, window_w=0.62, window_h=0.56):
    """Tileable futuristic building facade: albedo + emissive window map."""
    u, v = grid(n)
    big = n01(spectral(n, 2.0, seed))
    fine = n01(spectral(n, 0.6, seed + 1))
    cu = (u * cols) % 1.0
    cv = (v * rows) % 1.0
    # window rectangle centred in each cell (u width = window_w, v height = window_h)
    wx = np.abs(cu - 0.5)
    wy = np.abs(cv - 0.5)
    in_w = ((wx < window_w * 0.5) & (wy < window_h * 0.5)).astype(np.float64)
    frame = ((wx < window_w * 0.5 + 0.045) & (wy < window_h * 0.5 + 0.04)).astype(np.float64) - in_w
    # mullions: vertical + horizontal bar in window
    mull = in_w * (((np.abs(cu - 0.5) < 0.018) | (np.abs(cv - 0.5) < 0.022))).astype(np.float64)
    glass = in_w * (1.0 - mull)
    # cell index for per-window random lighting (hash per cell, periodic)
    ci = np.floor(u * cols).astype(int) % cols
    cj = np.floor(v * rows).astype(int) % rows
    rng = np.random.default_rng(seed + 7)
    r_cell = rng.random((rows, cols))
    r_kind = rng.random((rows, cols))
    r_bright = rng.random((rows, cols))
    lit = (r_cell[cj, ci] < lit_ratio).astype(np.float64) * glass
    lit_warm = lit * (r_kind[cj, ci] < 0.62)
    lit_cool = lit * (1.0 - (r_kind[cj, ci] < 0.62))
    bright = (0.45 + 0.55 * r_bright[cj, ci])
    # vertical gradient inside a window (brighter top like a lit room ceiling)
    grad = np.clip((cv - 0.5) / (window_h * 0.5), -1, 1)
    room = 0.6 + 0.4 * (grad * 0.5 + 0.5)
    wall_base = np.array(wall_rgb)[None, None, :] * (0.72 + 0.4 * (big[..., None] - 0.5) + 0.12 * (fine[..., None] - 0.5))
    # horizontal floor bands + vertical pilasters
    band = np.clip(np.exp(-(((cv) % 1.0 - 0.0) / 0.03) ** 2) + np.exp(-(((cv) % 1.0 - 0.04) / 0.02) ** 2), 0, 1)
    wall = wall_base * (1.0 - 0.35 * band[..., None])
    frame_c = np.array(wall_rgb)[None, None, :] * 0.45 + 0.02
    glass_dark = np.array([0.03, 0.05, 0.08])[None, None, :] * (0.7 + 0.5 * big[..., None])
    rgb = wall * (1.0 - in_w[..., None]) + frame_c * frame[..., None] + glass_dark * glass[..., None]
    rgb = rgb * (1.0 - mull[..., None]) + frame_c * 0.8 * mull[..., None]
    # lit windows tinted in albedo slightly
    rgb = rgb + (lit_warm[..., None] * np.array(warm_rgb)[None, None, :] * 0.25 * (bright * room)[..., None])
    save_rgb(ENV / f"facade_{name}_albedo.png", np.clip(rgb, 0, 1))
    # emissive map: lit windows only (plus a thin strip light on every 4th floor for sci-fi feel)
    em = (
        lit_warm[..., None] * np.array(warm_rgb)[None, None, :] * (bright * room)[..., None]
        + lit_cool[..., None] * np.array(cool_rgb)[None, None, :] * (bright * room)[..., None]
    )
    strip = (np.abs(cv - 0.03) < 0.012).astype(np.float64) * (1.0 - in_w) * ((np.floor(u * cols).astype(int) % 2 == 0).astype(np.float64))
    em = em + strip[..., None] * np.array(cool_rgb)[None, None, :] * 0.55
    save_rgb(ENV / f"facade_{name}_emissive.png", np.clip(em, 0, 1))


def asphalt(n=512):
    big = n01(spectral(n, 2.2, 401))
    med = n01(spectral(n, 1.2, 402))
    fine = n01(spectral(n, 0.3, 403))
    base = 0.085 + 0.045 * (big - 0.5) + 0.03 * (med - 0.5) + 0.025 * (fine - 0.5)
    patch = smooth(0.6, 0.85, n01(spectral(n, 2.6, 404)))
    base = base + 0.03 * patch
    rgb = np.stack([base * 1.0, base * 0.99, base * 1.03], -1)
    save_rgb(ENV / "asphalt_albedo.png", np.clip(rgb, 0, 1))
    h = 0.35 * big + 0.3 * med + 0.35 * fine
    save_rgb(ENV / "asphalt_normal.png", normal_from_height(gblur(h, 0.6), 5.0))


# ---------- FX sprites ----------
def fx_sprites():
    n = 128
    y, x = np.mgrid[0:n, 0:n].astype(np.float64)
    dx, dy = (x - n / 2 + 0.5) / (n / 2), (y - n / 2 + 0.5) / (n / 2)
    r = np.sqrt(dx * dx + dy * dy)
    # glow: soft radial white
    a = np.clip(1 - r, 0, 1) ** 2.2
    save_rgba(FX / "glow.png", np.stack([np.ones_like(a), np.ones_like(a), np.ones_like(a), a], -1))
    # spark: bright core + soft halo
    a = np.exp(-(r / 0.28) ** 2) + 0.35 * np.clip(1 - r, 0, 1) ** 3
    save_rgba(FX / "spark.png", np.stack([np.ones_like(a), np.ones_like(a), np.ones_like(a), np.clip(a, 0, 1)], -1))
    # smoke: noisy soft puff
    n2 = 256
    y2, x2 = np.mgrid[0:n2, 0:n2].astype(np.float64)
    dx, dy = (x2 - n2 / 2 + 0.5) / (n2 / 2), (y2 - n2 / 2 + 0.5) / (n2 / 2)
    r = np.sqrt(dx * dx + dy * dy)
    cloud = n01(spectral(n2, 2.0, 91)) * 0.6 + n01(spectral(n2, 1.0, 92)) * 0.4
    a = np.clip(1 - r * (0.85 + 0.35 * (cloud - 0.5)), 0, 1) ** 1.6 * (0.55 + 0.55 * cloud)
    a = np.clip(a, 0, 1)
    rgb = np.stack([0.82 + 0.18 * cloud, 0.82 + 0.18 * cloud, 0.84 + 0.16 * cloud], -1)
    save_rgba(FX / "smoke.png", np.concatenate([rgb, a[..., None]], -1))
    # muzzle flash: star burst
    n3 = 256
    y3, x3 = np.mgrid[0:n3, 0:n3].astype(np.float64)
    dx, dy = (x3 - n3 / 2 + 0.5) / (n3 / 2), (y3 - n3 / 2 + 0.5) / (n3 / 2)
    r = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)
    spikes = np.zeros_like(r)
    for k, (a0, w) in enumerate([(0.0, 0.22), (1.05, 0.16), (-1.05, 0.16), (2.2, 0.12), (-2.2, 0.12), (3.14, 0.25)]):
        d = np.angle(np.exp(1j * (ang - a0)))
        spikes += np.exp(-(d / w) ** 2 * 1.8) * np.clip(1 - r / (1.0 if k == 5 else 0.85), 0, 1) ** 1.4
    core = np.exp(-(r / (0.20 + 0.06 * np.sin(ang * 3 + 1))) ** 2 * 1.3)
    a = np.clip(core * 1.3 + spikes * 0.9 * np.clip(1 - r, 0, 1), 0, 1)
    colr = np.stack([np.ones_like(a), 0.72 + 0.28 * core, 0.32 + 0.6 * core], -1)
    save_rgba(FX / "flash.png", np.concatenate([colr, a[..., None]], -1))
    # tracer: horizontal streak
    w, h = 128, 16
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float64)
    u = xx / (w - 1)
    v = np.abs((yy - h / 2 + 0.5) / (h / 2))
    a = np.exp(-(v / 0.45) ** 2 * 2.0) * np.clip(np.sin(u * np.pi), 0, 1) ** 0.7 * (0.4 + 0.6 * u)
    save_rgba(FX / "tracer.png", np.stack([np.ones_like(a), 0.85 + 0.15 * a, 0.55 + 0.45 * a, np.clip(a, 0, 1)], -1))
    # dust ring (top-down ring used for shockwave ground ring)
    n4 = 256
    y4, x4 = np.mgrid[0:n4, 0:n4].astype(np.float64)
    dx, dy = (x4 - n4 / 2 + 0.5) / (n4 / 2), (y4 - n4 / 2 + 0.5) / (n4 / 2)
    r = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)
    noise = n01(spectral(n4, 2.0, 93))
    ring = np.exp(-((r - (0.78 + 0.05 * (noise - 0.5))) / 0.09) ** 2) * (0.5 + 0.7 * n01(spectral(n4, 1.5, 94)))
    ring *= np.clip(1 - np.abs(r - 0.78) / 0.22, 0, 1)
    rgb = np.stack([0.78 + 0.2 * noise, 0.74 + 0.2 * noise, 0.68 + 0.22 * noise], -1)
    save_rgba(FX / "ring.png", np.concatenate([rgb, np.clip(ring, 0, 1)[..., None]], -1))
    # scorch decal: dark burn with radial streaks, RGBA (alpha = darkness)
    n5 = 512
    y5, x5 = np.mgrid[0:n5, 0:n5].astype(np.float64)
    dx, dy = (x5 - n5 / 2 + 0.5) / (n5 / 2), (y5 - n5 / 2 + 0.5) / (n5 / 2)
    r = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)
    burn_n = n01(spectral(n5, 1.8, 95))
    streak = 0.5 + 0.5 * np.sin(ang * 9 + burn_n * 5)
    a = np.clip(1 - r / (0.55 + 0.3 * burn_n + 0.08 * streak), 0, 1) ** 1.3
    a *= smooth(0.0, 0.25, r)  # hollow-ish center? keep some center
    a = np.clip(a * (0.75 + 0.35 * burn_n), 0, 1)
    a = gblur(a, 1.5)
    rgb = np.stack([0.035 + 0.03 * burn_n, 0.03 + 0.025 * burn_n, 0.028 + 0.02 * burn_n], -1)
    save_rgba(DEC / "scorch.png", np.concatenate([rgb, np.clip(a, 0, 1)[..., None]], -1))


def main():
    concrete_floor()
    metal_panel()
    container("container_orange", (0.52, 0.20, 0.055), seed=31)
    container("container_teal", (0.07, 0.23, 0.25), seed=131)
    hazard()
    crate_metal()
    barrel_red()
    rusty_steel()
    tread_plate()
    bot_armor()
    facade("arc9_dark", 501, (0.20, 0.22, 0.26), 0.34, (1.0, 0.62, 0.30), (0.30, 0.72, 1.0))
    facade("arc9_teal", 502, (0.12, 0.22, 0.24), 0.38, (1.0, 0.70, 0.36), (0.20, 0.92, 0.88))
    facade("kepler_pearl", 503, (0.52, 0.56, 0.62), 0.30, (1.0, 0.55, 0.75), (0.35, 0.95, 1.0))
    facade("vesta_ice", 504, (0.30, 0.36, 0.44), 0.26, (0.55, 0.85, 1.0), (0.72, 0.9, 1.0))
    # v2.2 extra facade variants (different window grids / palettes for city block variety)
    facade("arc9_glass", 505, (0.16, 0.20, 0.27), 0.42, (1.0, 0.66, 0.34), (0.32, 0.78, 1.0), cols=6, rows=12, window_w=0.74, window_h=0.62)
    facade("arc9_steel", 506, (0.26, 0.24, 0.23), 0.30, (1.0, 0.58, 0.28), (0.55, 0.8, 1.0), cols=10, rows=8, window_w=0.58, window_h=0.5)
    facade("kepler_coral", 507, (0.40, 0.44, 0.50), 0.36, (1.0, 0.6, 0.66), (0.35, 0.98, 0.9), cols=12, rows=6, window_w=0.70, window_h=0.46)
    facade("vesta_frost", 508, (0.22, 0.28, 0.36), 0.30, (0.6, 0.86, 1.0), (0.8, 0.92, 1.0), cols=6, rows=10, window_w=0.56, window_h=0.66)
    asphalt()
    fx_sprites()
    print("textures done:", len(list(ENV.iterdir())), "env,", len(list(FX.iterdir())), "fx,", len(list(DEC.iterdir())), "decals")


if __name__ == "__main__":
    main()
