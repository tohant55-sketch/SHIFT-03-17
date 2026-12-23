#!/usr/bin/env python3
"""Чертёж планировки метеостанции (W1.3) прямо из game/world/station_layout.gd.

Источник истины один — данные Godot-модуля, поэтому чертёж не может разойтись
с геометрией уровня. Один набор примитивов рендерится в SVG и PNG.

Запуск:  python3 tools/make_station_plan.py
Выход:   docs/diagrams/station_plan.svg, docs/diagrams/station_plan.png
"""

from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "game" / "world" / "station_layout.gd"
OUT_DIR = ROOT / "docs" / "diagrams"
FONT_DIR = Path("/usr/share/fonts/truetype/dejavu")

WIDTH, HEIGHT = 1180, 820
SCALE = 26.0
PAD_LEFT, PAD_TOP = 90.0, 110.0

ZONE_COLORS = {
    "exterior": "#dbe6f0",
    "corridor": "#b9c9d8",
    "radio": "#9fb8cf",
    "generator": "#a8b2bb",
    "living": "#c3b8a8",
    "archive": "#8e9aa6",
}
ZONE_TITLES = {
    "exterior": "Наружная территория",
    "corridor": "Главный коридор",
    "radio": "Радиорубка",
    "generator": "Генераторная",
    "living": "Жилой блок",
    "archive": "Архив (закрыт до 04:00)",
}
ROOM_TITLES = {
    "radio": "Радиорубка",
    "archive": "Архив",
    "generator": "Генераторная",
    "corridor": "Главный коридор",
    "living": "Жилой блок",
    "vestibule": "Тамбур",
    "workshop": "Мастерская",
}


def parse() -> tuple[dict, list, dict, dict]:
    text = SRC.read_text(encoding="utf-8")
    consts = {n: float(v) for n, v in re.findall(r"^const (\w+) := (-?[\d.]+)$", text, re.M)}
    zones = dict(re.findall(r'^const (ZONE_\w+) := "(\w+)"$', text, re.M))
    points = {}
    for name, x, z in re.findall(
        r"^const (\w+_POS) := Vector3\((-?[\d.]+), [^,]+, (-?[\d.]+)\)", text, re.M
    ):
        points[name] = (float(x), float(z))

    rooms = {}
    block = text.split("const ROOMS := {", 1)[1].split("\n}", 1)[0]
    pattern = r'"(\w+)": \{"rect": \[([^\]]+)\], "ceil": ([\d.]+), "zone": (\w+)\}'
    for rid, rect, ceil, zone in re.findall(pattern, block):
        x0, z0, x1, z1 = (float(v.strip()) for v in rect.split(","))
        rooms[rid] = {"rect": (x0, z0, x1, z1), "ceil": float(ceil), "zone": zones[zone]}

    doors = []
    block = text.split("const DOORWAYS := [", 1)[1].split("\n]", 1)[0]
    for chunk in block.split('{"id":')[1:]:
        def field(key: str) -> str:
            m = re.search(r'"%s": ("?[\w.\-]+"?)' % key, chunk)
            return m.group(1).strip('"') if m else ""

        def num(key: str) -> float:
            raw = field(key)
            return consts[raw] if raw in consts else float(raw or 0.0)

        doors.append(
            {
                "id": field("id"),
                "axis": field("axis"),
                "at": num("at"),
                "pos": num("pos"),
                "w": num("w"),
                "h": num("h"),
                "locked": field("locked") == "true",
                "to": zones.get(field("to"), field("to")),
            }
        )
    return rooms, doors, consts, points


class Canvas:
    """Набор примитивов с двумя бэкендами: SVG (вектор) и PNG (растр)."""

    def __init__(self) -> None:
        self.ops: list[tuple] = []

    def rect(self, x, y, w, h, fill, stroke="#2c3e50", sw=2.5, dash=None) -> None:
        self.ops.append(("rect", x, y, w, h, fill, stroke, sw, dash))

    def line(self, x1, y1, x2, y2, stroke, sw=2.0, dash=None) -> None:
        self.ops.append(("line", x1, y1, x2, y2, stroke, sw, dash))

    def circle(self, cx, cy, r, fill) -> None:
        self.ops.append(("circle", cx, cy, r, fill))

    def text(self, x, y, size, content, fill="#22323f", anchor="start", bold=False) -> None:
        self.ops.append(("text", x, y, size, content, fill, anchor, bold))

    def to_svg(self) -> str:
        out = [
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{WIDTH}" height="{HEIGHT}" '
            f'viewBox="0 0 {WIDTH} {HEIGHT}" font-family="DejaVu Sans, Arial, sans-serif">'
        ]
        for op in self.ops:
            kind = op[0]
            if kind == "rect":
                _, x, y, w, h, fill, stroke, sw, dash = op
                d = f' stroke-dasharray="{dash}"' if dash else ""
                out.append(
                    f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" '
                    f'fill="{fill}" stroke="{stroke}" stroke-width="{sw}"{d}/>'
                )
            elif kind == "line":
                _, x1, y1, x2, y2, stroke, sw, dash = op
                d = f' stroke-dasharray="{dash}"' if dash else ""
                out.append(
                    f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" '
                    f'stroke="{stroke}" stroke-width="{sw}"{d}/>'
                )
            elif kind == "circle":
                _, cx, cy, r, fill = op
                out.append(f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="{r}" fill="{fill}"/>')
            else:
                _, x, y, size, content, fill, anchor, bold = op
                a = f' text-anchor="{anchor}"' if anchor != "start" else ""
                b = ' font-weight="bold"' if bold else ""
                esc = content.replace("&", "&amp;").replace("<", "&lt;")
                out.append(
                    f'<text x="{x:.1f}" y="{y:.1f}" font-size="{size}" fill="{fill}"{a}{b}>'
                    f"{esc}</text>"
                )
        out.append("</svg>")
        return "\n".join(out)

    def to_png(self, path: Path) -> None:
        from PIL import Image, ImageDraw, ImageFont

        img = Image.new("RGB", (WIDTH, HEIGHT), "#f4f7fa")
        dr = ImageDraw.Draw(img)
        fonts: dict[tuple[int, bool], object] = {}

        def font(size: int, bold: bool):
            key = (size, bold)
            if key not in fonts:
                name = "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"
                fonts[key] = ImageFont.truetype(str(FONT_DIR / name), size)
            return fonts[key]

        def dashed(x1, y1, x2, y2, fill, sw, dash) -> None:
            if not dash:
                dr.line([(x1, y1), (x2, y2)], fill=fill, width=int(sw))
                return
            seg = float(dash.split()[0])
            gap = float(dash.split()[1]) if len(dash.split()) > 1 else seg
            length = max(((x2 - x1) ** 2 + (y2 - y1) ** 2) ** 0.5, 0.001)
            ux, uy = (x2 - x1) / length, (y2 - y1) / length
            t = 0.0
            while t < length:
                e = min(t + seg, length)
                dr.line(
                    [(x1 + ux * t, y1 + uy * t), (x1 + ux * e, y1 + uy * e)],
                    fill=fill,
                    width=int(sw),
                )
                t = e + gap

        for op in self.ops:
            kind = op[0]
            if kind == "rect":
                _, x, y, w, h, fill, stroke, sw, dash = op
                dr.rectangle([x, y, x + w, y + h], fill=fill)
                if dash:
                    for a, b, c, d in (
                        (x, y, x + w, y), (x + w, y, x + w, y + h),
                        (x + w, y + h, x, y + h), (x, y + h, x, y),
                    ):
                        dashed(a, b, c, d, stroke, sw, dash)
                else:
                    dr.rectangle([x, y, x + w, y + h], outline=stroke, width=int(sw))
            elif kind == "line":
                _, x1, y1, x2, y2, stroke, sw, dash = op
                dashed(x1, y1, x2, y2, stroke, sw, dash)
            elif kind == "circle":
                _, cx, cy, r, fill = op
                dr.ellipse([cx - r, cy - r, cx + r, cy + r], fill=fill)
            else:
                _, x, y, size, content, fill, anchor, bold = op
                f = font(size, bold)
                box = dr.textbbox((0, 0), content, font=f)
                tw, th = box[2] - box[0], box[3] - box[1]
                tx = x - (tw / 2 if anchor == "middle" else 0)
                dr.text((tx, y - th - box[1] / 2), content, font=f, fill=fill)
        img.save(path)


def px(x: float) -> float:
    return PAD_LEFT + (x + 14.0) * SCALE


def pz(z: float) -> float:
    return PAD_TOP + (z + 10.0) * SCALE


def draw(rooms: dict, doors: list, consts: dict, points: dict) -> Canvas:
    c = Canvas()
    c.rect(0, 0, WIDTH, HEIGHT, "#f4f7fa", stroke="#f4f7fa", sw=0)
    c.text(40, 46, 26, "SHIFT 03:17 — планировка метеостанции (W1.3)", "#1d2b38", bold=True)
    c.text(
        40, 72, 14,
        "Единое связное пространство: 5 зон + закрытый архив. Размеры в метрах, "
        "вид сверху, север сверху.", "#41566b",
    )

    yard = consts.get("YARD_HALF", 30.0)
    c.rect(px(-13.2), pz(-9.2), 26.4 * SCALE, 18.8 * SCALE, ZONE_COLORS["exterior"],
        stroke="#8fa6bb", sw=1.5, dash="6 4")
    c.text(px(-12.6), pz(-8.4), 13,
        f"Наружная территория (участок {yard * 2:.0f}×{yard * 2:.0f} м, показан фрагмент)",
        "#3d5568")

    for rid, room in rooms.items():
        x0, z0, x1, z1 = room["rect"]
        w, h = x1 - x0, z1 - z0
        c.rect(px(x0), pz(z0), w * SCALE, h * SCALE, ZONE_COLORS[room["zone"]])
        cx, cy = px((x0 + x1) / 2), pz((z0 + z1) / 2)
        narrow = w * SCALE < 140
        c.text(cx, cy - 10, 12 if narrow else 14, ROOM_TITLES.get(rid, rid),
            "#16232f", "middle", True)
        if narrow:
            c.text(cx, cy + 8, 11, f"{w:.2f}×{h:.2f} м", "#33475b", "middle")
            c.text(cx, cy + 24, 11, f"{w * h:.1f} м²", "#33475b", "middle")
            c.text(cx, cy + 40, 10, f"потолок {room['ceil']:.2f} м", "#4a6076", "middle")
        else:
            c.text(cx, cy + 10, 12, f"{w:.2f}×{h:.2f} м · {w * h:.1f} м²",
                "#33475b", "middle")
            c.text(cx, cy + 26, 11, f"потолок {room['ceil']:.2f} м", "#4a6076", "middle")

    for d in doors:
        half = d["w"] / 2
        stroke = "#b03a2e" if d["locked"] else "#1e8449"
        anchor = "middle"
        if d["axis"] == "x":
            ax, az = px(d["pos"] - half), pz(d["at"])
            bx, bz = px(d["pos"] + half), pz(d["at"])
            lx = px(d["pos"])
            # Подпись уводим в сторону от центра комнаты: наружу для выходов,
            # вверх для северной перегородки, вниз для южной.
            ly = pz(d["at"]) + (24 if d["to"] == "exterior" else (-10 if d["at"] < 0 else 20))
        else:
            ax, az = px(d["at"]), pz(d["pos"] - half)
            bx, bz = px(d["at"]), pz(d["pos"] + half)
            lx, ly = px(d["at"]) + 12, pz(d["pos"]) + 4
            anchor = "start"
        c.line(ax, az, bx, bz, "#f4f7fa", 7)
        c.line(ax, az, bx, bz, stroke, 3.5, "5 3")
        c.circle((ax + bx) / 2, (az + bz) / 2, 4, stroke)
        c.text(lx, ly, 10, f"{d['w']:.2f}×{d['h']:.2f}", stroke, anchor)

    for key, label in (("TOWER_POS", "Радиовышка 18 м"), ("TANK_POS", "Топливный бак")):
        if key not in points:
            continue
        tx, tz = points[key]
        if abs(tx) > 13 or abs(tz) > 9:
            continue
        c.circle(px(tx), pz(tz), 7, "#5d6d7e")
        c.text(px(tx) + 12, pz(tz) + 4, 11, label, "#2c3e50")

    lx0, ly0 = 40.0, 662.0
    c.text(lx0, ly0 - 16, 15, "Зоны (5 обязательных + архив)", "#1d2b38", bold=True)
    order = ["exterior", "corridor", "radio", "generator", "living", "archive"]
    for i, zid in enumerate(order):
        x = lx0 + (i % 3) * 360
        y = ly0 + (i // 3) * 30 + 8
        c.rect(x, y - 13, 18, 18, ZONE_COLORS[zid], sw=1.5)
        c.text(x + 26, y + 2, 13, ZONE_TITLES[zid])
    c.text(lx0, ly0 + 80, 12, "— — проём открыт (7 шт., свободный проход)", "#1e8449")
    c.text(lx0 + 360, ly0 + 80, 12, "— — проём заперт (архив, 04:00 по GDD)", "#b03a2e")
    c.text(lx0, ly0 + 102, 12,
        "Стены: наружные 0.30 м, перегородки 0.20 м. Полы на отметке 0.00 м, порогов нет. "
        f"Масштаб 1 м = {SCALE:.0f} px.", "#41566b")
    c.text(lx0, ly0 + 122, 12,
        "Тамбур входит в зону «Главный коридор», мастерская — в зону «Генераторная».",
        "#41566b")

    nx, ny = WIDTH - 90, 110
    c.line(nx, ny + 34, nx, ny - 14, "#2c3e50", 2.5)
    c.line(nx, ny - 14, nx - 7, ny - 2, "#2c3e50", 2.5)
    c.line(nx, ny - 14, nx + 7, ny - 2, "#2c3e50", 2.5)
    c.text(nx, ny + 52, 13, "С (−Z)", "#2c3e50", "middle")

    sx, sy = WIDTH - 220, HEIGHT - 60
    c.line(sx, sy, sx + 5 * SCALE, sy, "#2c3e50", 3)
    c.line(sx, sy - 5, sx, sy + 5, "#2c3e50", 3)
    c.line(sx + 5 * SCALE, sy - 5, sx + 5 * SCALE, sy + 5, "#2c3e50", 3)
    c.text(sx + 75, sy + 20, 12, "5 м", "#2c3e50", "middle")
    return c


def main() -> None:
    rooms, doors, consts, points = parse()
    if len(rooms) != 7 or len(doors) != 8:
        raise SystemExit(
            f"Неожиданные данные планировки: {len(rooms)} помещений, {len(doors)} проёмов"
        )
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    canvas = draw(rooms, doors, consts, points)
    svg_path = OUT_DIR / "station_plan.svg"
    svg_path.write_text(canvas.to_svg(), encoding="utf-8")
    png_path = OUT_DIR / "station_plan.png"
    canvas.to_png(png_path)
    print(f"OK: {svg_path.relative_to(ROOT)} + {png_path.relative_to(ROOT)} "
        f"— {len(rooms)} помещений, {len(doors)} проёмов")


if __name__ == "__main__":
    main()
