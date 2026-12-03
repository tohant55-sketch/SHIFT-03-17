# Changelog — SHIFT 03:17

Все значимые изменения проекта. Формат основан на Keep a Changelog.

## [Unreleased]

### Added — W1.4 Interaction System (2026-12-03)
- Система взаимодействия от первого лица: `game/interaction/` — базовый `Interactable` (Area3D), `InteractionController` (луч из камеры, фокус, подсказка, E через единый `try_interact()`), `Door` (закрыта/открыта/заблокирована, полотно с коллизией и анимацией), `SwitchInteractable` (реальное управление светом), `Examinable` (осмотр + документы/журнал), `InteractableFactory`.
- UI: `game/ui/interaction_prompt.gd` (ненавязчивая строка «E · действие», fade, приглушённый тон при отказе) и `game/ui/inspect_panel.gd` (панель осмотра, блокировка ввода, закрытие E/Esc).
- Двери во всех 8 проёмах станции; архивная дверь заперта до 04:00 и отпирается по `chapter_changed` (сюжетное ограничение GDD сохранено).
- 10 интерактивных объектов в зонах: радиоприёмник, журнал наблюдений (ключевой документ), телефон, карта территории, главный рубильник, табличка агрегата, фото смены (ключевой), записка в шкафчике (ключевой), график дежурств, рубильник коридора.
- Мост под инвентарь W1.6: `required_item_id/hint`, провайдер/консьюмер предметов, `EventBus.item_used`; до W1.6 предметы — флаги Game `"item:<id>"`.
- 5 новых сигналов EventBus: `interaction_performed`, `interaction_blocked`, `door_state_changed`, `inspection_requested`, `inspection_closed`.
- `game/tests/test_interaction.gd`: 72 проверки (обнаружение, дистанция, взаимодействие, блокировка, двери, некорректные объекты, регрессия); ожидается 170 проверок всего.
- CI: съёмка взаимодействия в реальной игре (`capture_interaction.tscn`, 8 кадров 1280×720 с самопроверкой), артефакт `SHIFT_03-17-interaction`, публикация в `docs/screenshots/W1-4/engine/`.

### Changed — W1.4 (2026-12-03)
- `game/main.gd`: интеграция InteractionController + InteractionPrompt + InspectPanel; HUD обновлён.
- `game/world/doorway.gd`: заглушка створки удалена — полотно ставит реальная `Door`.
- `game/tests/test_station.gd`: обход зон открывает двери реальным действием `interact()` (регрессия W1.3 сохранена).

### Fixed — W1.4 (2026-12-03)
- Сюжетный замок двери: время сравнивается в минутах от начала смены (23:00) с переносом через полночь — наивное сравнение от полуночи отпирало бы архив уже в 23:00. Добавлена регрессионная проверка.
- Прицел тестов/съёмки считается после оседания игрока на пол — луч больше не уходит выше мелких предметов.

### Added — W1.3 Блокаут метеостанции (2026-12-03)
- Единая связная локация `game/world/station.tscn`: 5 зон (наружная территория, главный коридор, радиорубка, генераторная, жилой блок) + закрытый архив по GDD.
- Модульная архитектура: `station_layout.gd` (данные планировки в метрах), `blockout_kit.gd` (стены сегментами вокруг проёмов), `station_materials.gd` (процедурная холодная палитра), `station_structure.gd` (полы/потолки/контур/перегородки), `doorway.gd` (маркер проёма с петлёй и нормалью прохода).
- Зоны независимыми модулями `game/world/zones/*`: реквизит, освещение и пропорции по комнатам; масштаб согласован с PlayerController.
- `game/tests/test_station.gd`: 53 проверки — структура, связность графа зон, физический обход через проёмы, коллизии и отсутствие провалов.
- `game/tools/capture_views.gd`: съёмка зон и плана сверху с самопроверкой кадров (пустой кадр = провал).
- `tools/make_station_plan.py` → `docs/diagrams/station_plan.svg` + `.png`: чертёж планировки из данных уровня.

### Changed — W1.3 (2026-12-03)
- `game/main.gd`: временная песочница W1.2 удалена — загружается станция, игрок спавнится в коридоре; EventBus/Game/InputDefaults сохранены.
- CI: этап программного рендера (Xvfb + Mesa/llvmpipe), артефакт `SHIFT_03-17-screenshots`, публикация скриншотов в `docs/screenshots/W1-3/`.

### Fixed — W1.3 (2026-12-03)
- `station.gd`: Godot отклонял скрипт из-за вывода типа от Variant (`:=` от `GDScript.new()`), сцена грузилась без скрипта — мир был пуст. Типы объявлены явно.
- Тест-раннер: добавлен контроль фактического выполнения каждого тест-модуля — раньше пропуск модуля станции не приводил к провалу прогона.
- `tools/render_station_views.py`: отсечение ближней плоскостью вместо отбрасывания треугольника целиком (возвращены снег двора и большие полы).
- `capture_views.gd`: восстановлена потерянная функция диагностики, из-за которой скрипт не парсился и шаг съёмки висел до таймаута.

### Verified — CI run #15, приёмка W1.3 (2026-12-03)
- run #15 (`6d9cb3e`) → **SUCCESS**: build (импорт + **97/97** проверок + экспорт EXE + дамп геометрии + офлайн-виды + **съёмка движком 1280×720**) и Windows runtime smoke (exit 0).
- Скриншоты Godot всех 5 зон, архива и плана сверху: `docs/screenshots/W1-3/engine/` (`capture_report.json`: `missing: []`).
- Артефакт `SHIFT_03-17-windows` — 37 МБ. **W1.3 → DONE.** Отчёт: `docs/W1-3-REPORT.md`.

### Verified — CI run #13 (2026-12-03)
- run #13 (`4e867d4`) → **SUCCESS**: build (импорт + **97/97** headless-проверок + экспорт EXE + дамп геометрии + офлайн-виды) и Windows runtime smoke (exit 0).
- Дамп геометрии сцены: 408 боксов, 19 источников света. Виды 5 зон, архива и план сверху опубликованы в `docs/screenshots/W1-3/`.
- Отчёт: `docs/W1-3-REPORT.md`. Чертёж планировки: `docs/diagrams/station_plan.svg` / `.png`.

### Added — W1.2 PlayerController (2026-12-03)
- `game/player/player_controller.gd` + сцена: ходьба/бег/присед, гравитация, коллизии, камера мышью (чувствительность, clamp тангажа), обработка фокуса окна, хуки для фонаря/взаимодействия/инвентаря.
- `game/tests/test_player.gd`: 19 юнит-тестов + 6 интеграционных (реальная физика).
- `game/main.gd`: временная песочница движения для проверки контроллера в EXE.
- CI: job `smoke-windows` — запуск собранного EXE на Windows-раннере (headless, exit 0).

### Verified — CI run #3 (2026-12-03)
- run #3 → **SUCCESS**: build (импорт + 42 headless-теста exit 0 + экспорт EXE) и Windows runtime smoke (запуск EXE, exit 0).
- Артефакт `SHIFT_03-17-windows` — 37 МБ. W1.2 → **DONE**. Отчёт: `docs/W1-2-REPORT.md`.
- Точность: регрессия W1.1 = 17 проверок (прежняя оценка «18» исправлена).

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
- `Build Windows` run #1 → **SUCCESS**: импорт ✓, headless-тесты ✓ (exit 0, 17 проверок), экспорт Windows EXE ✓, артефакт ✓.
- Артефакт `SHIFT_03-17-windows` — 37 МБ (EXE со встроенным PCK), запускается без редактора Godot.
- T0.3, T0.4, W1.1 → **DONE** (приёмка Game Director по результату CI).

### Notes
- Локальная сборка Godot из исходников (T0.2) отложена; валидация/сборка выполняются в CI.
- Готовые бинарники Godot заблокированы egress; сборка EXE идёт на раннере GitHub Actions.
- Примечание: текущий EXE — каркас (бутстрап-сцена), не финальная игра; наполнение — Week 1–4.
