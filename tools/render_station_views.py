#!/usr/bin/env python3
"""Офлайн-растеризация видов метеостанции по дампу геометрии Godot (W1.3).

Вход:  station_geometry.json — реальные боксы сцены Station, выгруженные движком
       в headless (game/tools/dump_geometry.gd). Никакой геометрии «на глаз»:
       рисуются те же самые меши, что видит игрок.
Выход: PNG для 5 зон + архив + план сверху.

Это НЕ скриншот движка: в песочнице NOVA нет GPU, а программный OpenGL на CI
рисует кадр минутами. Здесь тот же мир rasterизуется офлайн (z-буфер, плоское
освещение по нормалям и лампам сцены). Отчёт помечает такие изображения как
офлайн-рендер геометрии.

Запуск: python3 tools/render_station_views.py <geometry.json> <out_dir>
"""

from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

W, H = 960, 540
FOV_DEG = 72.0
NEAR = 0.06
BG = np.array([0.045, 0.055, 0.085])
FOG_COLOR = np.array([0.30, 0.36, 0.45])
KEY_DIR = np.array([-0.40, 0.82, 0.36])
KEY_DIR = KEY_DIR / np.linalg.norm(KEY_DIR)

# Порядок обхода граней бокса: (индексы вершин, нормаль в локальных осях)
FACES = [
    ((0, 1, 3, 2), (0, 0, -1)),
    ((4, 6, 7, 5), (0, 0, 1)),
    ((0, 4, 5, 1), (0, -1, 0)),
    ((2, 3, 7, 6), (0, 1, 0)),
    ((0, 2, 6, 4), (-1, 0, 0)),
    ((1, 5, 7, 3), (1, 0, 0)),
]
SIGNS = [
    (-1, -1, -1), (1, -1, -1), (-1, 1, -1), (1, 1, -1),
    (-1, -1, 1), (1, -1, 1), (-1, 1, 1), (1, 1, 1),
]


def build_triangles(data: dict, drop_ceilings: bool = False):
    verts, cols, cents = [], [], []
    lights = [
        (np.array(l["p"], dtype=float), np.array(l["c"], dtype=float),
         float(l["e"]), float(l["r"]))
        for l in data.get("lights", [])
    ]
    for box in data["boxes"]:
        if drop_ceilings and box.get("ceiling"):
            continue
        p = np.array(box["p"], dtype=float)
        bx = np.array(box["bx"], dtype=float)
        by = np.array(box["by"], dtype=float)
        bz = np.array(box["bz"], dtype=float)
        sx, sy, sz = (float(v) * 0.5 for v in box["s"])
        albedo = np.array(box["c"], dtype=float)
        corners = [p + bx * (a * sx) + by * (b * sy) + bz * (c * sz) for a, b, c in SIGNS]
        for idx, nlocal in FACES:
            n = bx * nlocal[0] + by * nlocal[1] + bz * nlocal[2]
            ln = np.linalg.norm(n)
            if ln < 1e-9:
                continue
            n = n / ln
            quad = [corners[i] for i in idx]
            centroid = sum(quad) / 4.0
            shade = 0.30 + 0.55 * max(0.0, float(np.dot(n, KEY_DIR)))
            for lp, lc, le, lr in lights:
                d = centroid - lp
                dist = float(np.linalg.norm(d))
                if dist >= lr or dist < 1e-6:
                    continue
                fall = 1.0 - dist / lr
                lambert = max(0.0, float(np.dot(n, -d / dist)))
                shade += le * 0.11 * lambert * fall
            color = np.clip(albedo * min(shade, 1.6), 0.0, 1.0)
            for tri in ((0, 1, 2), (0, 2, 3)):
                verts.append([quad[tri[0]], quad[tri[1]], quad[tri[2]]])
                cols.append(color)
                cents.append(centroid)
    return np.array(verts, dtype=float), np.array(cols, dtype=float), np.array(cents)


def camera_basis(eye: np.ndarray, target: np.ndarray, up: np.ndarray):
    z = eye - target
    z = z / np.linalg.norm(z)
    x = np.cross(up, z)
    x = x / np.linalg.norm(x)
    y = np.cross(z, x)
    return np.stack([x, y, z])


def rasterize(verts, cols, cents, eye, target, up, ortho_size=None, fog=0.0):
    basis = camera_basis(eye, target, up)
    aspect = W / H
    tan_half = math.tan(math.radians(FOV_DEG) * 0.5)
    cam = (verts - eye) @ basis.T
    depth = -cam[:, :, 2]
    if ortho_size is None:
        denom = np.where(depth > NEAR, depth, NEAR)
        nx = (cam[:, :, 0] / denom) / (tan_half * aspect)
        ny = (cam[:, :, 1] / denom) / tan_half
    else:
        half_h = ortho_size * 0.5
        half_w = half_h * aspect
        nx = cam[:, :, 0] / half_w
        ny = cam[:, :, 1] / half_h
    sx = (nx * 0.5 + 0.5) * W
    sy = (0.5 - ny * 0.5) * H

    img = np.tile(BG, (H, W, 1))
    zbuf = np.full((H, W), np.inf)
    order = np.argsort(-cents @ (eye - target) / max(np.linalg.norm(eye - target), 1e-6))
    for ti in order:
        d = depth[ti]
        if d.min() < NEAR:
            continue
        xs, ys = sx[ti], sy[ti]
        x0, x1 = int(max(0, math.floor(xs.min()))), int(min(W - 1, math.ceil(xs.max())))
        y0, y1 = int(max(0, math.floor(ys.min()))), int(min(H - 1, math.ceil(ys.max())))
        if x1 < x0 or y1 < y0:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        ax, ay = xs[0], ys[0]
        bx, by = xs[1], ys[1]
        cx, cy = xs[2], ys[2]
        det = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(det) < 1e-9:
            continue
        l0 = ((by - cy) * (gx - cx) + (cx - bx) * (gy - cy)) / det
        l1 = ((cy - ay) * (gx - cx) + (ax - cx) * (gy - cy)) / det
        l2 = 1.0 - l0 - l1
        mask = (l0 >= -1e-6) & (l1 >= -1e-6) & (l2 >= -1e-6)
        if not mask.any():
            continue
        if ortho_size is None:
            inv = l0 / d[0] + l1 / d[1] + l2 / d[2]
            z = 1.0 / np.where(inv > 1e-9, inv, 1e-9)
        else:
            z = l0 * d[0] + l1 * d[1] + l2 * d[2]
        sub = zbuf[y0:y1 + 1, x0:x1 + 1]
        win = mask & (z < sub)
        if not win.any():
            continue
        sub[win] = z[win]
        color = cols[ti]
        if fog > 0.0:
            f = 1.0 - np.exp(-z * fog)
            color = color * (1.0 - f[..., None]) + FOG_COLOR * f[..., None]
        block = img[y0:y1 + 1, x0:x1 + 1]
        if fog > 0.0:
            block[win] = color[win]
        else:
            block[win] = color
    out = np.clip(img, 0.0, 1.0) ** (1.0 / 2.2)
    return Image.fromarray((out * 255.0).astype(np.uint8), "RGB")


def main() -> None:
    if len(sys.argv) < 3:
        raise SystemExit("usage: render_station_views.py <geometry.json> <out_dir>")
    data = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    out_dir = Path(sys.argv[2])
    out_dir.mkdir(parents=True, exist_ok=True)
    verts, cols, cents = build_triangles(data)
    print(f"triangles: {len(verts)} from {len(data['boxes'])} boxes")
    targets = list(data["zones"]) + ["archive"]
    for tag in targets:
        if tag not in data["viewpoints"]:
            print(f"skip {tag}: no viewpoint in dump")
            continue
        v = data["viewpoints"][tag]
        eye = np.array(v["pos"], dtype=float)
        look = np.array(v["look"], dtype=float)
        fog = 0.010 if tag == "exterior" else 0.004
        img = rasterize(verts, cols, cents, eye, look, np.array([0.0, 1.0, 0.0]), fog=fog)
        path = out_dir / f"{tag}.png"
        img.save(path)
        print(f"rendered {tag} -> {path}")
    pv, pc, pcent = build_triangles(data, drop_ceilings=True)
    plan = rasterize(pv, pc, pcent, np.array([0.0, 24.0, 0.0]), np.array([0.0, 0.0, 0.0]),
        np.array([0.0, 0.0, -1.0]), ortho_size=18.0)
    plan.save(out_dir / "plan.png")
    print(f"rendered plan -> {out_dir / 'plan.png'}")


if __name__ == "__main__":
    main()
