# SHIFT 03:17 (СМЕНА 03:17)

Психологический хоррор-детектив от первого лица. Ночная смена оператора Максима Соколова
на удалённой метеостанции, где радиосообщения связывают его с трагедией десятилетней давности.

- **Движок:** Godot 4.7.x (GDScript) · **Платформа:** Windows PC · **Язык:** русский
- **Жанр:** психологический хоррор, детектив, приключение · **Режим:** одиночный · **Возраст:** 16+
- **Длительность:** 30–60 минут · **Концовки:** 3 («Уход», «Ответ», «03:17»)

> Статус: **подготовительный этап завершён**. Полномасштабная разработка начнётся после
> согласования отчёта и стратегии Windows-сборки. См. `docs/PREP_REPORT.md`.

## Навигация по документации

| Документ | Назначение |
|---|---|
| [`docs/PREP_REPORT.md`](docs/PREP_REPORT.md) | Итоговый отчёт о подготовке (10 разделов) |
| [`docs/GDD_ANALYSIS.md`](docs/GDD_ANALYSIS.md) | Анализ GDD, канон сюжета, реестр требований |
| [`docs/AGENTS.md`](docs/AGENTS.md) | 14 агентов NOVA и модель оркестрации |
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | Архитектура игры |
| [`docs/ROADMAP.md`](docs/ROADMAP.md) | План разработки (T0 + 4 недели) |
| [`docs/TASKS.md`](docs/TASKS.md) | Реестр задач со статусами |
| [`docs/RISKS.md`](docs/RISKS.md) | Технические риски и митигации |
| [`docs/ENVIRONMENT.md`](docs/ENVIRONMENT.md) | Аудит окружения и стратегия сборки |
| [`docs/ASSETS_AND_LICENSES.md`](docs/ASSETS_AND_LICENSES.md) | Политика ассетов и лицензий |
| [`docs/gdd/`](docs/gdd/) | Оригинальный GDD (PDF + текст) |

## Структура

```
game/    Godot-проект (autoload, systems, player, world, puzzles, enemy, narrative, ui, data, assets, tests)
docs/    документация проекта
build/   артефакты сборки (вне Git, regenerable)
tools/   Python-тулинг
.github/workflows/  CI сборки Windows (импорт → headless-тесты → экспорт EXE)
```

## Сборка Windows

Готовые бинарники Godot недоступны в текущем окружении (egress). Рекомендованный путь —
**GitHub Actions** (раннер скачивает Godot + export-шаблоны и собирает EXE). Детали: `docs/ENVIRONMENT.md` §5.

## Команда

Разработка ведётся виртуальной студией **NOVA GAME STUDIO** (14 специализированных ролей,
оркестрируемых последовательно). См. `docs/AGENTS.md`.
