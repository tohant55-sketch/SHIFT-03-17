# game/ — Godot-проект SHIFT 03:17

Это корень Godot 4 проекта. **Сейчас здесь только каркас** (`project.godot` + каталог-скелет).
Игровые сцены, скрипты и ассеты добавляются начиная с задачи W1.1 (см. `../docs/ROADMAP.md`).

- Целевой движок: **Godot 4.7.x**, GDScript, Forward+.
- `project.godot` — валидный минимальный каркас (без autoload/input map пока).
- Autoload, input map и главная сцена будут добавлены в W1.1 согласно `../docs/ARCHITECTURE.md`.
- Импорт-кэш `.godot/` и крупные бинарники исключены из Git (см. `../.gitignore`).

Каталоги:
`autoload/` `systems/` `player/` `world/rooms/` `puzzles/` `enemy/` `narrative/` `ui/` `data/` `export/`
`assets/{models,materials,textures,fonts,audio/{ambient,sfx,voices}}`
