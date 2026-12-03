# Changelog — SHIFT 03:17

Все значимые изменения проекта. Формат основан на Keep a Changelog.

## [Unreleased]

### Added — Подготовительный этап (2026-12-03)
- Извлечён и сохранён GDD (24 стр.): `docs/gdd/GDD_SHIFT_03-17.pdf`, `docs/gdd/GDD_extracted.txt`.
- Анализ GDD и реестр требований (R-01…R-26): `docs/GDD_ANALYSIS.md`.
- Система из 14 агентов и модель оркестрации: `docs/AGENTS.md`.
- Архитектура игры: `docs/ARCHITECTURE.md`.
- План разработки T0 + 4 недели: `docs/ROADMAP.md`.
- Реестр задач (44 задачи, статусы): `docs/TASKS.md`.
- Реестр рисков (17): `docs/RISKS.md`.
- Аудит окружения и стратегия сборки: `docs/ENVIRONMENT.md`.
- Политика ассетов и лицензий: `docs/ASSETS_AND_LICENSES.md`.
- Отчёт о подготовке: `docs/PREP_REPORT.md`.
- Журнал ролей: `docs/agents/logs/AGENT_LOG.md`.
- Каталог-скелет Godot-проекта `game/` и каркас `game/project.godot`.
- `.gitignore`, структура `tests/`, `build/`, `tools/`, `.github/workflows/`.

### Added — Фаза T0 (фундамент) + W1.1 (каркас) (2026-12-03)
- Решение пользователя: сборка EXE через GitHub Actions CI; ассеты — процедурные + TTS.
- CI `.github/workflows/build-windows.yml`: импорт → headless-тесты → экспорт Windows EXE → артефакт (кэш Godot).
- Пресет экспорта `game/export_presets.cfg` (Windows Desktop, embed_pck, x86_64).
- Каркас проекта: `EventBus`, `Game` (главы/флаги/концовки), `InputDefaults`, `main.tscn`/`main.gd`.
- Autoload и главная сцена в `game/project.godot`; действия ввода регистрируются программно.
- Headless-тест-раннер `game/tests/test_runner.gd` (+сцена): EventBus, часы глав, логика концовок, round-trip состояния.
- gdtoolkit 4.5.0 (gdlint/gdparse) — объективное ревью: Success, no problems.

### Verified — CI run #1 (2026-12-03)
- `Build Windows` run #1 → **SUCCESS**: импорт ✓, headless-тесты ✓ (exit 0, 18 проверок), экспорт Windows EXE ✓, артефакт ✓.
- Артефакт `SHIFT_03-17-windows` — 37 МБ (EXE со встроенным PCK), запускается без редактора Godot.
- T0.3, T0.4, W1.1 → **DONE** (приёмка Game Director по результату CI).

### Notes
- Локальная сборка Godot из исходников (T0.2) отложена; валидация/сборка выполняются в CI.
- Готовые бинарники Godot заблокированы egress; сборка EXE идёт на раннере GitHub Actions.
- Примечание: текущий EXE — каркас (бутстрап-сцена), не финальная игра; наполнение — Week 1–4.
