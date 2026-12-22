#!/usr/bin/env python3
"""SHIFT 03:17 — процедурный генератор PBR-текстур (стадия V0 визуальной переработки).

Генерирует бесшовные (tileable) наборы карт Base Color / Normal / Roughness
через FFT-шум (периодический по построению). Внешних ассетов нет:
все карты созданы этим скриптом — лицензионно чисто (docs/ASSETS_AND_LICENSES.md).

Запуск:  python3 tools/assetgen/texgen.py --out game/assets/textures
Зависимости: numpy, pillow (venv вне репозитория).
"""
import argparse, json, os
import numpy as np
from PIL import Image

RES = 512

def band_noise(res, c0, c1, beta, seed, ry=None):
    """Периодический шум в полосе частот [c0, c1) циклов на kaartу."""
    ry = ry or res
    rng = np.random.default_rng(seed)
    white = rng.normal(size=(res, ry))
    F = np.fft.fft2(white)
    fx = np.abs(np.fft.fftfreq(res)) * res
    fy = np.abs(np.fft.fftfreq(ry)) * ry
    r = np.sqrt(fx[:, None] ** 2 + fy[None, :] ** 2)
    mask = ((r >= c0) & (r < c1)) * (r + 1e-6) ** (-beta)
    n = np.fft.ifft2(F * mask).real
    n -= n.min(); n /= (n.max() + 1e-9)
    return n

def fbm(res, base, octaves, beta, seed, gain=0.55, ry=None):
    acc = np.zeros((res, ry or res)); amp = 1.0; tot = 0.0; c = base
    for o in range(octaves):
        acc += amp * band_noise(res, c, c * 2.0, beta, seed + o * 97, ry)
        tot += amp; amp *= gain; c *= 2.0
    return acc / tot

def stretch_v(n, k):
    """Растянуть шум по вертикали (потёки), сохраняя бесшовность."""
    return np.repeat(n, k, axis=1)[:n.shape[0], :] if n.shape[1] * k >= n.shape[0] \
        else np.repeat(n, k, axis=1)

def normal_from_height(h, strength):
    gx = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength * RES
    gy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength * RES
    nz = np.ones_like(h)
    l = np.sqrt(gx * gx + gy * gy + nz * nz)
    return np.stack([0.5 - gx / l * 0.5, 0.5 - gy / l * 0.5, 0.5 + nz / l * 0.5], -1)

def grid_seams(res, step, width):
    """Сетка стыков панелей: 1 в шве, 0 вне."""
    ax = np.arange(res)
    dx = np.minimum(ax % step, step - ax % step)
    line = (dx < width).astype(float)
    return np.maximum(line[:, None], line[None, :])

def save_png(arr, path, mode="RGB"):
    img = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8), mode)
    img.save(path, optimize=True)

def mix(a, b, t):
    t = np.clip(t, 0, 1)
    return a * (1 - t[..., None] if t.ndim == 2 else 1 - t) + b * (t[..., None] if t.ndim == 2 else t)

def painted(base_col, seed, rust_amt, panel_step):
    alb = np.zeros((RES, RES, 3)); base = np.array(base_col)
    mott = fbm(RES, 4, 5, 1.6, seed)
    grime = fbm(RES, 2, 3, 1.8, seed + 11)
    wear = fbm(RES, 24, 2, 1.2, seed + 21)
    streak = stretch_v(fbm(RES, 6, 4, 1.5, seed + 31, ry=RES // 8), 8)
    seams = grid_seams(RES, panel_step, 3)
    col = base[None, None, :] * (0.82 + 0.30 * mott[..., None])
    col *= (1.0 - 0.35 * (grime ** 2)[..., None])
    rust = np.clip((streak - 0.55) * 2.2, 0, 1) * rust_amt
    rust *= (0.4 + 0.6 * seams + 0.5 * (wear > 0.62))
    col = mix(col, np.array([0.26, 0.13, 0.08])[None, None, :], rust)
    bare = np.clip((wear - 0.78) * 5.0, 0, 1) * 0.5
    col = mix(col, np.array([0.42, 0.43, 0.44])[None, None, :], bare)
    col *= (1.0 - 0.45 * seams)[..., None]
    h = 0.5 + 0.25 * (mott - 0.5) + 0.2 * (fbm(RES, 48, 2, 1.0, seed + 41) - 0.5) \
        - 0.8 * seams + 0.3 * rust
    rgh = 0.42 + 0.30 * grime + 0.35 * rust - 0.15 * bare + 0.2 * seams
    return alb + col, h, rgh

def linoleum(seed):
    mott = fbm(RES, 8, 5, 1.7, seed)
    speck = (fbm(RES, 96, 1, 0.8, seed + 5) > 0.72) * 0.5
    worn = fbm(RES, 2, 3, 1.9, seed + 15)
    seams = grid_seams(RES, 256, 2) * 0.6
    base = np.array([0.24, 0.28, 0.26])[None, None, :]
    col = base * (0.80 + 0.40 * mott[..., None])
    col = mix(col, np.array([0.34, 0.37, 0.34])[None, None, :], np.clip((worn - 0.55) * 2, 0, 1) * 0.6)
    col += speck[..., None] * 0.10
    col *= (1.0 - 0.4 * seams)[..., None]
    h = 0.5 + 0.15 * (mott - 0.5) + 0.3 * speck - 0.7 * seams
    rgh = 0.34 + 0.28 * worn + 0.2 * seams
    return col, h, rgh

def wood_planks(seed):
    rows = 6; ph = RES // rows
    plank = np.zeros((RES, RES))
    tone = np.random.default_rng(seed).random(rows)
    for i in range(rows):
        plank[i * ph:(i + 1) * ph, :] = tone[i]
    grain = stretch_v(fbm(RES, 48, 4, 1.4, seed + 3, ry=RES // 16), 16).T
    gaps = (np.arange(RES) % ph < 2).astype(float)[:, None]
    base = np.array([0.23, 0.17, 0.12])[None, None, :]
    col = base * (0.75 + 0.55 * plank[..., None]) * (0.85 + 0.30 * grain[..., None])
    col *= (1.0 - 0.55 * gaps)[..., None]
    h = 0.5 + 0.25 * (grain - 0.5) + 0.2 * (plank - 0.5) - 0.9 * gaps
    rgh = 0.45 + 0.30 * (1 - grain) + 0.2 * gaps
    return col, h, rgh

def snow(seed):
    drift = fbm(RES, 3, 4, 1.8, seed)
    crust = fbm(RES, 16, 4, 1.3, seed + 7)
    spark = (fbm(RES, 200, 1, 0.6, seed + 13) > 0.985)
    base = np.array([0.80, 0.84, 0.90])[None, None, :]
    col = base * (0.88 + 0.16 * drift[..., None]) + spark[..., None] * 0.5
    h = 0.5 + 0.4 * (drift - 0.5) + 0.15 * (crust - 0.5) + 0.5 * spark
    rgh = 0.52 + 0.20 * crust - 0.35 * spark
    return col, h, rgh

def concrete(seed):
    mott = fbm(RES, 5, 5, 1.7, seed)
    pits = (fbm(RES, 64, 2, 1.1, seed + 9) > 0.66) * 0.6
    streak = stretch_v(fbm(RES, 5, 4, 1.6, seed + 17, ry=RES // 8), 8)
    seams = grid_seams(RES, 256, 4)
    base = np.array([0.36, 0.37, 0.38])[None, None, :]
    col = base * (0.78 + 0.40 * mott[..., None])
    col = mix(col, np.array([0.20, 0.19, 0.18])[None, None, :], np.clip((streak - 0.6) * 2, 0, 1) * 0.7)
    col *= (1 - 0.5 * pits)[..., None] * (1 - 0.45 * seams)[..., None]
    h = 0.5 + 0.2 * (mott - 0.5) - 0.6 * pits - 0.8 * seams
    rgh = 0.85 + 0.10 * mott
    return col, h, rgh

def rusted(seed):
    patches = fbm(RES, 4, 4, 1.6, seed)
    fine = fbm(RES, 40, 3, 1.2, seed + 3)
    rust = np.clip((patches - 0.42) * 2.5, 0, 1)
    base = np.array([0.15, 0.14, 0.13])[None, None, :]
    col = mix(base * (0.8 + 0.4 * fine[..., None]),
              np.array([0.30, 0.16, 0.09])[None, None, :], rust)
    h = 0.5 + 0.3 * (fine - 0.5) + 0.35 * rust
    rgh = 0.45 + 0.45 * rust
    return col, h, rgh

SETS = {
    "painted_metal_green": dict(fn=lambda s: painted((0.30, 0.36, 0.31), s, 0.55, 128), metallic=0.15, uv=0.50),
    "painted_metal_gray":  dict(fn=lambda s: painted((0.34, 0.36, 0.38), s, 0.30, 128), metallic=0.45, uv=0.50),
    "rusted_metal":        dict(fn=rusted,   metallic=0.55, uv=0.70),
    "linoleum_floor":      dict(fn=linoleum, metallic=0.00, uv=0.35),
    "wood_planks":         dict(fn=wood_planks, metallic=0.00, uv=0.40),
    "snow":                dict(fn=snow,     metallic=0.00, uv=0.25),
    "concrete_exterior":   dict(fn=concrete, metallic=0.00, uv=0.30),
}

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--seed", type=int, default=20261203)
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)
    manifest = {"license": "self-generated procedural (tools/assetgen/texgen.py), CC0-equivalent",
                "sets": {}}
    total = 0
    for i, (name, cfg) in enumerate(SETS.items()):
        col, h, rgh = cfg["fn"](args.seed + i * 101)
        nrm = normal_from_height(h, 0.010)
        paths = {}
        for tag, arr, mode in (("albedo", col, "RGB"), ("normal", nrm, "RGB"),
                               ("roughness", rgh, "L")):
            p = f"{name}_{tag}.png"
            save_png(arr, os.path.join(args.out, p), mode)
            paths[tag] = p
            total += os.path.getsize(os.path.join(args.out, p))
        manifest["sets"][name] = dict(paths, metallic=cfg["metallic"], uv=cfg["uv"])
        print(f"  {name}: albedo/normal/roughness ok")
    with open(os.path.join(args.out, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=1, ensure_ascii=False)
    print(f"manifest written, total PNG bytes = {total}")

if __name__ == "__main__":
    main()
