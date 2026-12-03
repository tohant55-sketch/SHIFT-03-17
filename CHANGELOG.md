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

### Notes
- Полномасштабная разработка не начата. Ожидается решение пользователя по стратегии Windows-сборки (T0.1).
- Готовые бинарники Godot заблокированы egress; рекомендован путь сборки через GitHub Actions.
