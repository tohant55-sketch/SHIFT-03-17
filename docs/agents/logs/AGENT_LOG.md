# Журнал ролей NOVA — SHIFT 03:17

Формат: дата · задача · роль · что сделано · результат проверки · статус.

## 2026-12-03 — Подготовительный этап

- **P.1 · Game Director + Narrative Designer** — изучен GDD (24 стр.), извлечён текст, зафиксирован канон сюжета/персонажей/концовок, составлен реестр требований R-01…R-26. Проверка: pypdf 24 стр./17407 симв., `docs/GDD_ANALYSIS.md`. → **DONE**
- **P.2 · DevOps + Architect** — аудит окружения фактическими командами (ОС, тулчейн, сеть, ресурсы). Проверка: коды ответа зафиксированы в `docs/ENVIRONMENT.md` §7. → **DONE**
- **P.3 · DevOps** — проверена доступность Godot 4.7.2 и Windows-сборки. Проверка: бинарники/шаблоны BLOCKED (release-host), исходники OK (codeload, ~68 MB), CI-путь OK. → **DONE**
- **P.4 · DevOps** — проверен GitHub. Проверка: auth `tohant55-sketch`, public, admin/push, Actions runs API HTTP 200. → **DONE**
- **P.5 · Game Director** — определена модель оркестрации агентов в Arena (последовательные ролевые проходы). Проверка: `docs/AGENTS.md` §0–1. → **DONE**
- **P.6 · Game Director** — подготовлены 14 карточек агентов (роли/инструкции/ограничения/DoD). Проверка: `docs/AGENTS.md` §3. → **DONE**
- **P.7 · Game Architect** — архитектурный план (модули/сигналы/сцены/сохранения/data-driven). Проверка: `docs/ARCHITECTURE.md`. → **DONE**
- **P.8 · Architect + Lead** — создан каталог-скелет и каркас `game/project.godot`, `.gitignore`. Проверка: `find` подтвердил дерево. → **DONE**
- **P.9 · Game Director** — план T0 + 4 недели с зависимостями/вехами. Проверка: `docs/ROADMAP.md`, `docs/TASKS.md`. → **DONE**
- **P.10 · Architect + Performance** — реестр из 17 рисков с митигациями. Проверка: `docs/RISKS.md`. → **DONE**
- **P.11 · Environment + Audio** — политика ассетов/лицензий с учётом egress. Проверка: `docs/ASSETS_AND_LICENSES.md`. → **DONE**
- **P.12 · Director + Docs** — итоговый отчёт (10 разделов). Проверка: `docs/PREP_REPORT.md`. → **DONE**

### Решение пользователя получено
- **T0.1 · Game Director** — пользователь выбрал **CI (GitHub Actions)** для сборки EXE и **процедурные ассеты + TTS** для контента. Проверка: ответ в ask_user. → **DONE**

## 2026-12-03 — Фаза T0 (фундамент) и W1.1 (каркас)

- **T0.3 · DevOps** — создан CI `.github/workflows/build-windows.yml` (импорт → headless-тесты → экспорт Windows EXE → артефакт, с кэшем Godot) и `game/export_presets.cfg` (Windows, embed_pck). Проверка: ожидает 1-й прогон CI. → **REVIEW**
- **T0.4 · Reviewer/QA** — установлен gdtoolkit 4.5.0; создан headless-тест-раннер `game/tests/test_runner.gd` (+сцена). Проверка: gdparse/gdlint по всем .gd — **Success: no problems found**. Раннер ожидает прогон CI. → **REVIEW**
- **W1.1 · Lead Developer** — каркас проекта: `EventBus` (сигналы), `Game` (машина состояний глав/флаги/концовки), `InputDefaults` (действия ввода), `main.tscn`/`main.gd` (бутстрап), autoload+main_scene в `project.godot`. Проверка: gdparse OK, gdlint OK; headless-тест ожидает CI. → **REVIEW**
- **Code Reviewer (объективный проход)** — gdlint нашёл 4 замечания (порядок определений в game.gd, повторная загрузка в test_runner.gd). → передано Debug.
- **Debug Engineer** — исправил порядок enum/const в game.gd, заменил повторные load на preload-константы в test_runner.gd. Повторная проверка: gdlint **Success**, gdparse OK. → замечания закрыты.
- **T0.2 · DevOps** — локальная сборка Godot из исходников отложена (требует бутстрапа pkg-config + долгая компиляция на 2 ядрах); валидация/сборка в CI. Исходники 4.7.2 сохранены в `.cache/godot-src`. → **PLANNED (отложено)**

### Верификация CI (QA Engineer + DevOps)
- **CI run #1** (`Build Windows`, id 47069908865) → **SUCCESS**. Шаги: Import ✓, Run headless tests ✓ (exit 0), Export Windows EXE ✓, Upload artifact ✓.
- Артефакт `SHIFT_03-17-windows` — **37 МБ** (EXE со встроенным PCK). Подтверждён реальный Windows-бинарь без редактора Godot.
- **Game Director (приёмка):** T0.3, T0.4, W1.1 переведены в **DONE** (подтверждено прогоном CI). Проверка: artifacts API + jobs API.
- URL прогона: https://github.com/tohant55-sketch/SHIFT-03-17/actions/runs/47069908865

### Следующие задачи (Week 1)
- W1.2 PlayerController, W1.3 блокаут 5 зон, W1.4 Interaction, W1.5 Flashlight, W1.6 Inventory, W1.7 HUD.

## 2026-12-03 — W1.2 PlayerController

- **Восстановление окружения · DevOps** — снапшот сбросил локальный HEAD на базовый коммит и удалил `.venv`/`.cache`; файлы на диске совпадали с origin. `git reset --hard origin/...` (HEAD 35939c9, дерево чистое), пересоздан venv + gdtoolkit 4.5.0. Проверка: git sync 0/0, CI run #2 SUCCESS.
- **Game Architect** — решение: CharacterBody3D (yaw) + Head (pitch, clamp) + Camera3D/FlashlightMount/InteractionRay/CeilingCheck; движение move_and_slide + move_toward; присед с проверкой потолка; чистые тестируемые функции; хуки get_camera/get_flashlight_mount/get_interaction_ray + сигналы stance/sprint. Совместимо с EventBus/Game/InputDefaults.
- **Gameplay Developer** — реализован `game/player/player_controller.gd` (241 стр.) + сцена; `main.gd` → временная песочница движения (пол/стены/свет/игрок); тесты `game/tests/test_player.gd` (юнит + интеграция физики).
- **Code Reviewer (объективный)** — gdparse OK; gdlint нашёл 6 превышений длины строки → передано Debug. Углублённая проверка: подтверждено по исходникам Godot 4.7.2, что `NOTIFICATION_APPLICATION_FOCUS_*` существуют на Node и доставляются SceneTree (propagate_notification), и что `--quit-after` валиден.
- **Debug Engineer** — исправил 6 длинных строк (переносы/локальные переменные); расширил обработку фокуса на обе пары уведомлений (APPLICATION + WM_WINDOW). Повторная проверка: gdlint **Success**, gdparse OK.
- **DevOps** — добавлен CI-job `smoke-windows` (запуск EXE на Windows-раннере headless, 180 кадров, проверка exit 0). YAML валиден.
- **QA Engineer** — CI run #3 (id 47078929080): job build → Import ✓, headless-тесты ✓ (exit 0), Export EXE ✓; job Windows runtime smoke → запуск EXE headless 180 кадров ✓ (exit 0). Артефакт 37 МБ. Точный подсчёт тестов по коду: **42** (17 регрессия W1.1 + 25 W1.2). Исправлена прежняя оценка «18» → 17.
- **Game Director (приёмка)** — W1.2 → **DONE** (код + линтер + 42 теста + экспорт + Windows smoke подтверждены). Отчёт: `docs/W1-2-REPORT.md`. Переход к W1.3 не выполняется — ожидается оценка пользователя.

## 2026-12-03 — W1.3 Блокаут метеостанции

- **Git-аудит · DevOps** — ветка `arena/3d52c6a0-shift-03-17`, HEAD `6ae0cda`, дерево чистое, расхождение с origin 0/0; коммиты W1.2 (`a0b765a`, `6ae0cda`) присутствуют на origin. CI run #3 (47078929080) — completed/success, ссылка сохранена. Незакоммиченных изменений не было.
- **Game Architect** — решение: единый источник планировки `StationLayout` (данные в метрах), конструктор `BlockoutKit` (стены сегментами вокруг проёмов), `StationMaterials` (процедурная палитра), `StationStructure` (общие стены строятся один раз), зоны — независимые модули, `Doorway` — маркер проёма с петлёй/нормалью для W1.4. **Расхождение с каноном:** пользователь задал 5 зон (внешняя/коридор/радиорубка/генераторная/жилой блок), GDD §3.2 дополнительно требует архив. Реализованы 5 зон пользователя **плюс** закрытый пристрой архива (заперт до 04:00). Канон не изменён, решение вынесено на оценку пользователя.
- **Environment Developer** — созданы `station_layout.gd`, `station_materials.gd`, `blockout_kit.gd`, `doorway.gd`, `station_structure.gd`, `station.gd`/`.tscn` и 6 модулей зон (`exterior`, `corridor`, `radio_room`, `generator_room`, `living_block`, `archive_annex`). Реквизит и свет — по комнатам, масштаб согласован с PlayerController (проёмы ≥1.10×2.15 м при росте 1.8 м и радиусе 0.35 м).
- **Gameplay Developer (интеграция)** — `main.gd`: временная песочница W1.2 **удалена**, загружается `station.tscn`, игрок спавнится в коридоре; EventBus/Game/InputDefaults не тронуты; HUD показывает главу, время и текущую зону.
- **Code Reviewer (объективный)** — gdparse OK по всем новым файлам; gdlint — **Success**. Ручное ревью геометрии нашло: дубль функций `_offset_ops`/`_shift_ops`, неиспользуемые preload в 4 модулях зон, реквизит на путях прохода, порог крыльца 16 см (блокировал бы игрока), совпадение отметок снега двора и полов (z-fighting), тест глухой стены шёл по диагонали (игрок мог проскользнуть в проём скольжением). → передано Debug.
- **Debug Engineer** — устранены все замечания: единая `_shift_ops`, удалены мёртвые импорты, спавн генераторной смещён (4.20, −3.00), ящики архива прижаты к стеллажу, стулья жилого блока разведены с проходом, крыльцо/дорожка заподлицо (перепад ≤3 см), снег двора опущен на −0.03 м, тест стены идёт перпендикулярно на x=2.5 вне проёмов, HUD обновляется только при изменении текста. Повторно: gdparse OK, gdlint **Success**.
- **QA Engineer** — добавлен `game/tests/test_station.gd` (**53 проверки**: загрузка сцены, наличие 5 зон + архива, 8 проёмов, граф связности и достижимость всех зон из коридора, соразмерность проёмов игроку, спавны внутри зон, оседание на пол в каждой зоне, непроходимость глухой стены и запертого архива, физический обход 4 зон через проёмы с контролем отсутствия провалов). Тесты W1.1 (17) и W1.2 (25) сохранены → всего **95**.
- **DevOps** — в CI добавлены шаги рендера: Xvfb + Mesa (llvmpipe), съёмка `res://tools/capture_views.tscn` в `gl_compatibility`, артефакт `SHIFT_03-17-screenshots` (5 зон + архив + план сверху). YAML валиден (pyyaml).
- **Documentation Manager** — чертёж планировки строится из данных планировки: `tools/make_station_plan.py` → `docs/diagrams/station_plan.svg` + `.png` (7 помещений, 8 проёмов, размеры и площади). Проверка: скрипт отрабатывает, SVG валиден, PNG просмотрен визуально (наложения подписей устранены).
- **Debug Engineer (2-й проход)** — по аннотациям CI вскрыт главный дефект: Godot отклонял `station.gd` («The variable type is being inferred from a Variant value… Warning treated as error»), сцена грузилась **без скрипта**, мир в EXE был пуст, а тесты станции молча обрывались — раннер возвращал 0 при 42 проверках. Исправлено: явные типы вместо `:=` от `GDScript.new()`, параметр `script` переименован (затенял свойство Node), в раннер добавлен контроль фактического выполнения каждого тест-модуля.
- **Debug Engineer (3-й проход)** — съёмка «зависала» не из-за рендера: в переписанном `capture_views.gd` потерялась функция `_diag`, скрипт не парсился, сцена не вызывала `quit()` и шаг висел до таймаута. Функция восстановлена; добавлен статический самотест «вызовы self-методов против определений» по всем .gd.
- **DevOps** — прямые логи раннера из песочницы недоступны (302 на заблокированный blob-хост), поэтому ошибки движка и сводки проброшены в **аннотации** (`::warning::`) и читаются через Check Runs API. Это дало фактические данные: `TEST_SUMMARY {passed: 97, failed: 0}`, `GEOMETRY_DUMP {boxes: 408, lights: 19}`.
- **QA Engineer** — CI run #13 (47106472445, коммит `4e867d4`): build **success** (импорт, **97/97** headless-проверок, экспорт Windows EXE, дамп геометрии, офлайн-виды, публикация в docs), job **Windows runtime smoke success**. Виды 5 зон + архив + план проверены визуально; найден и исправлен дефект растеризатора (крупные полигоны отсекались целиком при пересечении ближней плоскости — исчезал снег двора), улучшен ракурс жилого блока.
- **Game Director (приёмка)** — W1.3 принимается по фактам: единая связная локация, 97 проверок, физический обход зон, Windows EXE и smoke подтверждены CI. Виды получены офлайн-растеризацией геометрии движка (GPU нет) — это честно отмечено в отчёте, движковые скриншоты не заявляются. Решение по архиву (5 зон задания + закрытый архив по GDD) вынесено на оценку пользователя. **W1.4 не начинается.**
- **QA Engineer (финальный прогон)** — CI run #15 (47109812045, коммит `6d9cb3e`): build **success**, Windows runtime smoke **success**, `TEST_SUMMARY {passed: 97, failed: 0}`. Съёмка движком дала **все 7 кадров в 1280×720 в режиме полного освещения** (`capture_report.json`: `missing: []`); кадры просмотрены визуально. Замер показал ~20 мс/кадр — прежние «зависания» были следствием ошибки парса, а не скорости llvmpipe.
- **Game Director (итоговая приёмка W1.3)** — **DONE**: 5 зон в едином связном пространстве, проходимость подтверждена физическим обходом, коллизии корректны, PlayerController интегрирован, песочница удалена, 97/97 проверок, Windows EXE собран и запущен на Windows-раннере, изменения в GitHub. Отчёт `docs/W1-3-REPORT.md`, чертёж `docs/diagrams/station_plan.svg`, скриншоты `docs/screenshots/W1-3/engine/`. **W1.4 не начинается — ожидается оценка пользователя.**
