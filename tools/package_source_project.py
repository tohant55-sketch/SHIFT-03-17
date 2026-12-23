#!/usr/bin/env python3
"""Сборка отдельной копии исходного Godot-проекта SHIFT 03:17 в ZIP.

Назначение: передать проект для открытия в Godot Editor (не EXE-сборку).
Источник — только отслеживаемые Git файлы указанного commit SHA (git archive),
поэтому в архив не попадают .git, untracked-файлы, кэш .godot/ и сборки build/.
Исходные файлы репозитория не изменяются и не удаляются.

Архив детерминирован: имена сортируются, метки времени берутся из даты commit,
поэтому одинаковый SHA даёт одинаковый sha256 (сверяется с копией из CI).

Проверки (--check, обязательны перед передачей):
  * каждая ссылка res:// в .gd/.tscn/.json/.godot/.cfg указывает на существующий
    файл (исключения — намеренные фикции негативных тестов);
  * все ext_resource в .tscn существуют;
  * autoload и run/main_scene из project.godot существуют;
  * нет секретов/токенов/персональных данных;
  * в архиве нет .git, .godot, .exe, .pck, .zip.

Использование:
  python3 tools/package_source_project.py --sha HEAD --check \
      --out build/dist/SHIFT_03-17_GODOT_PROJECT.zip
"""
from __future__ import annotations

import argparse
import hashlib
import io
import os
import re
import subprocess
import sys
import tarfile
import zipfile

GODOT_VERSION = "4.7.2-stable"
SUBDIR = "game"
TOP = "SHIFT_03-17_GODOT_PROJECT"
OUT_DIR = "dist_user"
# Намеренно отсутствующие файлы: негативные тесты проверяют отказ БЕЗ fallback,
# когда файла данных нет (test_events.gd, test_enemy.gd). К игре не относятся.
ALLOWED_ABSENT = {
    "res://data/story_absent.json",
    "res://data/enemy_absent.json",
}
# Сканер секретов работает ПОСТРОЧНО и требует значения, похожего на учетные
# данные (без пробелов и угловых скобок): прежний вариант с [^"\']{8,} матчился
# через перенос строки на документационный текст main.gd
# ("--story-probe-token=<token>") и давал ложное срабатывание.
SECRET_PATTERNS = [
    r"ghp_[A-Za-z0-9]{20,}",
    r"github_pat_[A-Za-z0-9_]{20,}",
    r"-----BEGIN [A-Z ]*PRIVATE KEY-----",
    r"(?i)\b(api[_-]?key|secret[_-]?key|access[_-]?token|auth[_-]?token|password)\b"
    r"\s*[:=]\s*[\"'][A-Za-z0-9_\-+/=.]{12,}[\"']",
]
FORBIDDEN_IN_ARCHIVE = (".git/", ".godot/", ".exe", ".pck", ".zip", ".tpz")


def run(cmd: list[str]) -> bytes:
    out = subprocess.run(cmd, capture_output=True, check=False)
    if out.returncode != 0:
        sys.stderr.write(out.stderr.decode("utf-8", "replace"))
        raise SystemExit(f"команда завершилась с кодом {out.returncode}: {' '.join(cmd)}")
    return out.stdout


def read_tree(sha: str, subdir: str) -> dict[str, bytes]:
    """Отслеживаемые файлы subdir на момент sha: {путь внутри subdir: содержимое}."""
    blob = run(["git", "archive", "--format=tar", sha, subdir])
    files: dict[str, bytes] = {}
    with tarfile.open(fileobj=io.BytesIO(blob)) as tar:
        for member in tar.getmembers():
            if not member.isfile():
                continue
            rel = os.path.relpath(member.name, subdir).replace(os.sep, "/")
            if rel.startswith(".."):
                continue
            handle = tar.extractfile(member)
            files[rel] = handle.read() if handle else b""
    return files


def res_paths(files: dict[str, bytes]) -> set[str]:
    return {"res://" + name for name in files}


def check(files: dict[str, bytes]) -> list[str]:
    problems: list[str] = []
    have = res_paths(files)
    text_names = [n for n in files if n.endswith((".gd", ".tscn", ".json", ".godot", ".cfg", ".md"))]
    pattern = re.compile(r"res://[A-Za-z0-9_./\-+@]+")
    ext_res = re.compile(r'ext_resource[^>]*?path="([^"]+)"')
    refs: dict[str, set[str]] = {}
    for name in text_names:
        text = files[name].decode("utf-8", "replace")
        for found in pattern.findall(text):
            refs.setdefault(found.split("::")[0], set()).add(name)
        for found in ext_res.findall(text):
            refs.setdefault(found.split("::")[0], set()).add(name)
    for ref, sources in sorted(refs.items()):
        if ref in ALLOWED_ABSENT:
            continue
        if not re.search(r"\.(gd|tscn|json|png|jpg|svg|wav|ogg|mp3|tres|threx|cfg|obj|glb|gltf|ttf|otf|fnt|md)$", ref):
            continue
        if ref not in have:
            problems.append(f"отсутствующий ресурс {ref} (ссылки: {', '.join(sorted(sources)[:3])})")
    project = files.get("project.godot")
    if project is None:
        problems.append("в архиве нет project.godot")
    else:
        text = project.decode("utf-8", "replace")
        main = re.search(r'run/main_scene="([^"]+)"', text)
        if not main:
            problems.append("project.godot: не объявлена run/main_scene")
        elif main.group(1) not in have:
            problems.append(f"project.godot: главная сцена отсутствует: {main.group(1)}")
        block = text.split("[autoload]")[-1].split("[") if "[autoload]" in text else []
        for line in block[0].splitlines():
            found = re.search(r'"?\*?(res://[^"]+?)"?\s*$', line.strip())
            if found and found.group(1) not in have:
                problems.append(f"project.godot: autoload отсутствует: {found.group(1)}")
    for name, blob in files.items():
        text = blob.decode("utf-8", "replace")
        if not re.search(r"\.(gd|tscn|json|cfg|godot|md)$", name):
            continue
        for number, line in enumerate(text.splitlines(), start=1):
            for secret in SECRET_PATTERNS:
                if re.search(secret, line):
                    problems.append(f"возможный секрет в {name}:{number}")
    for name in files:
        low = ("/" + name).lower()
        for bad in FORBIDDEN_IN_ARCHIVE:
            if bad in low or low.endswith(bad):
                problems.append(f"в архив не должно попадать: {name}")
    return problems


def build_zip(files: dict[str, bytes], stamp: tuple[int, int, int, int, int, int], out: str,
              extra: dict[str, str] | None = None, top: str = TOP) -> str:
    payload = dict(files)
    for name, text in (extra or {}).items():
        payload[name] = text.encode("utf-8")
    os.makedirs(os.path.dirname(out) or ".", exist_ok=True)
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for name in sorted(payload):
            info = zipfile.ZipInfo(f"{top}/{name}", date_time=stamp)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            archive.writestr(info, payload[name])
    return hashlib.sha256(open(out, "rb").read()).hexdigest()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sha", default="HEAD")
    parser.add_argument("--out", default=f"{OUT_DIR}/{TOP}.zip")
    parser.add_argument("--top", default=TOP, help="имя корневого каталога внутри архива")
    parser.add_argument("--check", action="store_true", help="проверить ссылки/секреты и не собирать при проблемах")
    parser.add_argument("--extra-dir", default="", help="каталог с дополнительными файлами")
    parser.add_argument("--info", default="", help="файл-шаблон PACKAGE_INFO.md (подставляются {{SHA}} и др.)")
    parser.add_argument("--readme-from", default="", help="SHA, из которого взять README.md (для архивов прошлых состояний)")
    args = parser.parse_args()

    resolved = run(["git", "rev-parse", args.sha]).decode().strip()
    epoch = int(run(["git", "show", "-s", "--format=%ct", resolved]).decode().strip())
    stamp = (__import__("datetime").datetime.utcfromtimestamp(epoch).timetuple())[:6]
    files = read_tree(resolved, SUBDIR)
    if not files:
        print(f"ПУСТО: в {resolved} нет отслеживаемых файлов в {SUBDIR}/", file=sys.stderr)
        return 1

    problems = check(files)
    print(f"SHA            : {resolved}")
    print(f"Godot          : {GODOT_VERSION}")
    print(f"файлов проекта : {len(files)} ({sum(len(b) for b in files.values())} байт)")
    print(f"ссылок res://  : проверены, проблем: {len(problems)}")
    for problem in problems:
        print("  ПРОБЛЕМА: " + problem)
    if problems and args.check:
        print("сборка остановлена: проверки не пройдены", file=sys.stderr)
        return 2

    extra: dict[str, str] = {}
    facts = {
        "{{SHA}}": resolved,
        "{{SHA_SHORT}}": resolved[:7],
        "{{GODOT}}": GODOT_VERSION,
        "{{FILES}}": str(len(files)),
        "{{BYTES}}": f"{sum(len(b) for b in files.values())}",
        "{{COMMIT_DATE}}": run(["git", "show", "-s", "--format=%cd", "--date=format:%Y-%m-%d %H:%M UTC", resolved]).decode().strip(),
        "{{COMMIT_SUBJECT}}": run(["git", "show", "-s", "--format=%s", resolved]).decode().strip(),
    }
    if args.info:
        text = open(args.info, encoding="utf-8").read()
        for key, value in facts.items():
            text = text.replace(key, value)
        left = re.findall(r"\{\{[A-Z_]+\}\}", text)
        if left:
            print(f"не подставлены плейсхолдеры: {sorted(set(left))}", file=sys.stderr)
            return 3
        extra["PACKAGE_INFO.md"] = text
    if args.readme_from:
        readme_sha = run(["git", "rev-parse", args.readme_from]).decode().strip()
        blob = run(["git", "archive", "--format=tar", readme_sha, f"{SUBDIR}/README.md"])
        with tarfile.open(fileobj=io.BytesIO(blob)) as tar:
            member = tar.getmember(f"{SUBDIR}/README.md")
            handle = tar.extractfile(member)
            extra["README.md"] = (handle.read() if handle else b"").decode("utf-8")
        print(f"README.md взят из {readme_sha[:7]} (дерево проекта — из {resolved[:7]})")
    if args.extra_dir and os.path.isdir(args.extra_dir):
        for name in sorted(os.listdir(args.extra_dir)):
            path = os.path.join(args.extra_dir, name)
            if os.path.isfile(path):
                extra[name] = open(path, encoding="utf-8").read()
    digest = build_zip(files, stamp, args.out, extra, args.top)
    size = os.path.getsize(args.out)
    with zipfile.ZipFile(args.out) as archive:
        bad = archive.testzip()
        count = len(archive.namelist())
    print(f"архив          : {args.out}")
    print(f"записей в ZIP  : {count} (целостность: {'OK' if bad is None else 'БРОКЕН ' + str(bad)})")
    print(f"размер         : {size} байт")
    print(f"sha256         : {digest}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
