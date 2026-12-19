# W3.1 — EventSystem: сюжетные вехи и последовательность 03:17 — отчёт

Статус: **готов к приёмке**. CI run **50498814356 SUCCESS** (build + Windows Runtime Smoke),
**694/694** проверок, 0 провалов. Ветка `arena/3d52c6a0-shift-03-17`.
План: `docs/W3-1-PLAN.md` (принят пользователем: D1 вариант B, R-01, D10, поправка координатора
по условиям part1 — учтены дословно).

## 1. Scope: что сделано

- **Данные** (`game/data/story.json`, 49 строк, `schema_version: 1`): три сюжетных бита —
  `beat_part1` (глава `intro`), `beat_part2` (`part1`), `beat_part3` (`part2`) — и
  `part3_sequence {radio_message_id: "r_part3_maxim", blackout_flag: "blackout_part3"}`.
  У каждого бита `canon` (пункт GDD §2.3 и объекты принятого мира W1.3/W1.4), `facts`
  (только `examined:<doc_id>` существующих документов) и `confirm.any_of` (только `interact`
  с реальным `target_id` или `radio_tuned`). **Новый сюжет не выдумывался**: ids документов,
  объектов и единственной радиореплики взяты из принятых `documents.json`/`radio.json`/мира;
  `beat_part4` не создавался (`part3 → finale` остаётся за `q_part3_power`).
- **`game/systems/events/event_system.gd`** (783 строки, `class_name EventSystem extends Node`,
  **сцен-локальный**, решение D1 вариант B): строгая валидация данных **без fallback**
  (`_fail` → `push_error` + `_data_error` + пустой реестр битов), двухуровневая модель условия
  (R-01: `facts` — накопленные факты, `confirm.any_of` — реальное действие, засчитанное только
  в активной главе бита и только в `State.PLAYING`), не более одного бита за проход оценки
  (`_processing` + `_resync_pending`, глубина рекурсии ≤ `MAX_PASS_DEPTH = 4`), однократность
  по `Game.story_flags` (собственный реестр `_fired` не заведён), координация последовательности
  03:17 (D10), `_sync_initial()` для сцен-локальных узлов, `resync_after_restore()` — контракт
  для SaveSystem W4.2, `get_probe_report()` — источник данных STORY_PROBE, тест-хуки
  `load_data_for_test(Variant)`/`set_data_path_for_test(String)`. EventSystem **не вызывает**
  `Game.set_chapter()`/`advance_chapter()`: продвижение сюжета остаётся за QuestSystem.
- **`game/autoload/radio_system.gd`** (395 → 401 строка): причина завершения передачи
  (`FINISH_NATURAL`/`INTERRUPTED`/`STATE_RESET`) фиксируется **до** эмиссии одноаргументного
  `radio_message_finished` и читается read-only `get_finish_reason()` (контракт EventBus не
  изменён); защита критической реплики `guard_message(id)`/`is_guarded()` (`power_off()`/`toggle()`
  отклоняются, `tune_next()` — нет, `any_frequency: true`); `rearm_message(id)` — детерминированное
  доигрывание незавершённой сцены; отложенный старт реплики, пока открыт InspectPanel
  (layer 6 перекрывает субтитры layer 3); `reset_for_new_playthrough()` и распознавание истинно
  новой игры в `_on_chapter("intro")` по предикату QuestSystem (дефект **F16**).
- **Двойная защита головоломки питания** (§7 плана): `puzzle_power.gd` — `const BLACKOUT_FLAG`,
  read-only `is_blackout_active()`, гейт в `_solve_allowed()` (прямой `try_solve` в обход UI до
  блекаута отклоняется: предохранитель цел, эмиссий нет); `switchboard_panel.gd` — до блекаута
  штатный статус «Питание штатное.» через существующий InspectPanel, `SwitchboardUI` не открывается;
  `generator_room.gd` — преждевременное отключение света по входу в part3 убрано, `_sync_lights()`
  по `is_blackout_active()`, `power_state_changed(true)` включает лампы только если блекаут уже
  не активен (рубильник не «отменяет» сюжетное отключение).
- **Прод-блокер прогрессии устранён**: `genset_plate` (обязательный объект `beat_part1`) находился
  на крыше генератора и был недостижим — корпус `Kit.box (3.40, 1.60, 2.00)` перекрывал луч с пола,
  а прыжка/step-up у `PlayerController` нет. Плита перенесена на южную грань
  (`p + (0, 1.35, 1.04)`, размер `(1.20, 0.30, 0.08)`): видима лучом с пола, ≤ 2.5 м, без перекрытия.
- **`game/main.gd`**: `_setup_events()` (EventSystem создаётся после станции/игрока/инвентаря/
  взаимодействия и до UI), явный сброс приёмника после `Game.start_new_game()` (F16), режим
  `--story-probe` (до создания станции, штатный `get_tree().quit(code)`).
- **`game/ui/inspect_panel.gd`**: одна строка `add_to_group("inspect_panel")` — техническая
  необходимость отложенного старта реплики (состояние читается из узла, а не из счётчика сигналов).
- **Экспорт и CI**: `export_presets.cfg` → `include_filter="*.json"` (F12: `export_filter="all_resources"`
  не доказывает наличие JSON в PCK); `.github/workflows/build-windows.yml` (555 → 653 строки) —
  timeout headless-шага 600 → 900 s, шаг `Publish EXE metadata` (`::notice::EXE_META`), шаг
  `Story data probe (headless)` в job `smoke-windows` (`::notice::STORY_PROBE` + ~20 утверждений),
  диагностика `TEST_HEAD40`/`TEST_ERR_ALL`/`TEST_COUNTS` едиными notice и маркеры модулей `_mark()`.
- **Тесты**: общая база `game/tests/event_test_base.gd` (492) и два модуля —
  `test_events.gd` (323, данные + прогрессия) и `test_events_critical.gd` (354, последовательность
  03:17 + два сквозных прохождения на `main.tscn`); четыре существующих модуля обновлены как
  регрессии утверждённого изменения поведения (см. §3).

## 2. Файлы

Новые: `game/data/story.json`, `game/systems/events/event_system.gd`, `game/tests/event_test_base.gd`,
`game/tests/test_events.gd`, `game/tests/test_events_critical.gd`, `docs/W3-1-REPORT.md`.
Изменены: `game/autoload/radio_system.gd`, `game/puzzles/puzzle_power.gd`,
`game/interaction/switchboard_panel.gd`, `game/world/zones/generator_room.gd`, `game/ui/inspect_panel.gd`,
`game/main.gd`, `game/export_presets.cfg`, `game/tests/test_runner.gd` (2 модуля + 2 guard + `_mark`),
`game/tests/{test_power,test_radio,test_quest,test_narrative}.gd`,
`.github/workflows/build-windows.yml`, реестры (`docs/TASKS.md`, `docs/ROADMAP.md`,
`docs/ARCHITECTURE.md`, `docs/RISKS.md`, `CHANGELOG.md`, `docs/agents/logs/AGENT_LOG.md`).
**Не изменены** (ограничение плана §11 соблюдено): `game/project.godot` (порядок autoload прежний:
EventBus → InputDefaults → NarrativeDB → Game → QuestSystem → RadioSystem), `game/autoload/game.gd`,
`event_bus.gd`, `quest_system.gd`, `narrative_db.gd`, `input_defaults.gd`, остальные `game/data/*.json`,
`game/world/station*.gd`, `game/interaction/{interactable,examinable,door,interaction_controller}.gd`,
`game/player/*`, `game/ui/{hud,switchboard_ui,subtitle_label}.gd`. **Новых сигналов EventBus нет.**

## 3. Тесты — фактическое число

**TEST_SUMMARY {"passed": 694, "failed": 0, "total": 694}** = 603 прежних (W1.1–W2.7, ни одна
проверка не удалена и не ослаблена) + **91 новая**:

- **84** в модулях событий: `test_events.gd` — 32 (17 EV-D1..D14 по данным и зонду + 15 EV-I0..I10/I22
  по прогрессии), `test_events_critical.gd` — 52 (20 EV-I11..I18 по последовательности 03:17,
  2 EV-I20b/I19c сквозные, 30 = 15 × 2 маршрута `_playthrough("A"/"B")` EV-I20/I21).
- **2** guard раннера: «runner: events module executed», «runner: events critical module executed»
  (недописанный модуль = idle-hang CI, поэтому guard обязателен).
- **3** в `test_power.gd`: `[2b]` прямой `try_solve` в part3 до блекаута отклоняется (предохранитель
  цел, эмиссий нет), `is_blackout_active()` из флага, `[13]` part3 без блекаута — лампы включены и
  UI щита не открывается (плюс `[13b]` прежнее поведение после флага сохранено).
- **2** (net) в `test_radio.gd`: `[SC6]` заменён — старое ожидание «канон не повторяется после
  `start_new_game()`» фиксировало дефект F16; новые проверки: новая игра сбрасывает приёмник
  (`_played`/частота/питание/причина), и канон **воспроизводится повторно** во втором прохождении;
  `[SC7]` добавлен — `once` внутри одного прохождения (повторный вход в part3 не дублирует реплику).

Регрессии утверждённого изменения поведения (план §13) с обоснованием «старое / почему неверно /
новая проверка» в комментариях: `test_power.gd` (вход в part3 больше не гасит лампы и не открывает
UI — блекаут следствие реплики, а не смены главы), `test_radio.gd` `[SC6]` (F16),
`test_quest.gd` `[30]` (эмуляция сохранения применением `set_state` **без** `start_new_game()` —
порядок, зафиксированный для SaveSystem W4.2), `test_narrative.gd` `[24]` (предусловие
`blackout_part3` перед решением головоломки). Покрытие стало строже прежнего.

## 4. GitHub Actions

- Финал: **run 50498814356** — https://github.com/tohant55-sketch/SHIFT-03-17/actions/runs/50498814356
  (head **`fc53bb1`**): **build SUCCESS** (job `155817343330`, 14:26:55 → 14:31:03Z; все шаги success,
  skipped только «Download Godot + export templates» — попадание кэша) + **Windows runtime smoke
  SUCCESS** (job `155818578120`). `TEST_COUNTS fail_lines=0 last_mark==== report ===` — все 17 модулей
  отработали до `_report()`, зависания нет.
- Итерации этапа (причины установлены по аннотациям Check Runs API; проверки не ослаблялись):
  - run **50493072639** (head `8cd1f5a`) — FAILURE, exit **124**: `radio_system.gd:378`
    `return _played.erase(mid)` — в Godot 4 `Array.erase()` возвращает **void**
    (`Parse Error: Cannot get return value of call to "erase()"`, затем `Cannot return value of type
    "null" … return type is "bool"`). Autoload не скомпилировался → каскад
    (`Could not resolve script res://tests/test_quest.gd`, `Cannot infer the type of "TestQuest"`,
    `Failed to load script res://tests/test_runner.gd`) → сцена раннера без скрипта не завершается →
    timeout шага. Фикс `d3815d8`: `find()` + `remove_at()` + явный `bool` (семантика
    `rearm_message` не изменена). `gdparse`/`gdlint` типов не проверяют — дефект виден только в CI.
  - run **50495083658** (head `d3815d8`) — FAILURE, exit **124**: `test_quest.gd` — в `_scene_tests()`
    переменная `rs` объявлялась дважды в одной области (`[27]` существовало до W3.1, `[30]` добавил
    этап) → «There is already a variable named "rs"» → тот же каскад. Фикс `ee7fee0`: переиспользование
    объявления; добавлен собственный strict-сканер областей видимости (по всему `game/` после фикса
    0 дубликатов). Тогда же: шаг `Publish EXE metadata` падал с exit 1 — ключ preset'а в Godot 4.7
    `binary_format/embed_pck=true` (не `embed_pck=`), а раннер Actions вызывает `bash -e`, поэтому
    `du -sb build/out` по отсутствующему каталогу обрывал шаг до публикации notice →
    `set +e +u +o pipefail` + регулярка с префиксом; диагностика дополнена `TEST_HEAD40`/`TEST_ERR_ALL`/
    `TEST_COUNTS` (построчные `::warning::` теряли первую строку лога с корневой ошибкой) и маркерами
    модулей `_mark()` в раннере.
  - run **50497991080** (head `ee7fee0`) — **692/694**, два провала утверждений:
    (1) `data: EV-D7 missing required beat reported by id` — дефект зонда: `missing_required`
    считался по `_beats`, а политика «без fallback» очищает реестр битов при любой ошибке данных,
    поэтому сообщались все три бита вместо отсутствующего. Фикс `fc53bb1`: поле `_missing_required`
    ведёт валидация (`_check_required`), `_reset_data()` инициализирует его полным набором — ветви
    «файл отсутствует»/«битый JSON» по-прежнему сообщают всех трёх; (2) `scene: once intact within a
    playthrough` — дефект самой проверки `[SC7]`: `_count_id("r_part3_maxim") == cbase + 1` сравнивал
    число стартов ОДНОГО канона с ОБЩИМ числом стартов передач (включая `t_part1`/`t_flag`/`t_q1`/
    `t_q2`/`t_freq`/`t_any` из unit-части) — величины несопоставимы, проверка не могла пройти ни при
    каком поведении системы. Фикс `fc53bb1`: база `canon_base := _count_id(...)`; продукт не виноват,
    однократность обеспечивает `_played`. Попутно в том же коммите: из комментария `event_system.gd`
    удалён фрагмент CJK-иероглифами, добавлено сканирование всего дерева (0 находок),
    `is_equal_approx(float(...))` — явное приведение Variant→float.
  - run **50498814356** (head `fc53bb1`) — **SUCCESS 694/694**.

## 5. Windows EXE, Runtime Smoke и STORY_PROBE

- **EXE_META** (аннотация шага `Publish EXE metadata`, `if: always()`):
  `{"name":"SHIFT_03-17.exe","size_bytes":109829112,
  "sha256":"741cd5475a2ae265b9c23289b5f64a6e69aeac506d74f75042d6a06658736024",
  "embed_pck":"true","external_pck":false,"external_pck_bytes":0,"out_dir_bytes":109829112}`.
  Это **фактический размер самого EXE** (109 829 112 B ≈ 104.7 MiB) и его SHA-256; PCK встроен,
  внешнего PCK нет. Уточнение к прежним отчётам: ранее публиковался размер ZIP-артефакта, а не EXE.
- **Артефакт** `SHIFT_03-17-windows` id `17313804366`, **39 120 890 B** (ZIP), создан
  2026-12-19T14:29:10Z, годен до 2027-03-19T14:26:48Z; скачивание (нужна авторизация GitHub):
  https://api.github.com/repos/tohant55-sketch/SHIFT-03-17/actions/artifacts/17313804366/zip
  Прочие артефакты прогона: `SHIFT_03-17-screenshots` 70 908 B, `-interaction` 1 422 073 B,
  `-flashlight` 1 030 489 B, `-inventory` 716 684 B, `-hud` 624 425 B, `-radio` 736 486 B.
- **Boot smoke** (job `155818578120`, `windows-latest`): запуск самого `dist/SHIFT_03-17.exe
  --headless --quit-after 180` — success (EXE найден, код выхода 0).
- **STORY_PROBE** (новый шаг того же job, запускает EXE, а не исходники):
  `--headless --quit-after 180 -- --story-probe --story-probe-token=<guid> --story-probe-out=<path>`;
  полезная нагрузка прочитана из файла и опубликована аннотацией. Результат:
  `ok: true`, `story_json_found: true`, `fallback_used: false`, `data_error: false`, `errors: []`,
  `schema: 1`, `beats: 3`, `beats_valid: true`, `missing_required: []`,
  `beat_ids: [beat_part1, beat_part2, beat_part3]`,
  `sequence: {radio_id: "r_part3_maxim", blackout_flag: "blackout_part3"}`,
  `quests_json: {found: true, source: "file", file_quest_count: 5, quest_system_count: 5,
  beats_compatible: true}`, `radio_json: {found: true, source: "file",
  required_message_id: "r_part3_maxim", required_message_in_file: true,
  required_message_loaded: true}`, `token: 3057ce0679084f7a9be98df786f11b51` (совпал с выданным).
  Все ~20 утверждений шага прошли: production-данные сюжета **фактически находятся в PCK
  экспортированного EXE** и читаются из файла, а не из fallback (F12 закрыт).
- **Границы smoke (честно):** EXE запускался **headless** — без окна, рендера, ввода и звука;
  проверяются загрузка без краша, чистый выход за 180 кадров и состав данных. 180 кадров не являются
  доказательством полного прохождения. Переход «меню → gameplay» не автоматизирован: UI главного
  меню — задача W4.4 (PLANNED), точка входа `main.gd` сама вызывает `Game.start_new_game()`.
  Поведение W3.1 после экспорта подтверждают headless-тесты build-job (по исходникам, на том же
  комплекте ресурсов) и STORY_PROBE (по данным внутри EXE), но не игровой сеанс в EXE.

## 6. SHA коммитов этапа

`2718c44` (план `docs/W3-1-PLAN.md`) → `8cd1f5a` (реализация W3.1, 18 файлов) →
`d3815d8` (фикс `Array.erase()` void + шаги CI) → `ee7fee0` (фикс дубликата `rs`, `bash -e` в EXE_META,
диагностика `TEST_HEAD40`/`TEST_ERR_ALL`/`TEST_COUNTS`, маркеры `_mark`) → **`fc53bb1`**
(фикс `missing_required` и базы `[SC7]`; **head зелёного прогона**, CI_VERIFIED_SHA) →
publish-коммиты CI `[skip ci]`: `43de4e1`, `01c0fa4`, `110f28c`, `191b8e5`, `8710ade`
(регенерация видов зон и скриншотов W1.3–W1.8 — **не результат W3.1**) → отчёт и реестры (HEAD ветки).

## 7. Состояние Git

Ветка `arena/3d52c6a0-shift-03-17`; publish-коммиты CI подтянуты `git fetch` + `merge --ff-only`;
HEAD = `8710ade` = `origin/arena/3d52c6a0-shift-03-17` (`0 0`), рабочее дерево чистое.
Внешних откатов `.git` на этом этапе не было. Крупные бинарники в Git не коммитились
(EXE/скриншоты — через CI-артефакты; `docs/screenshots/*` обновляет сам CI).

## 8. Ограничения и незавершённое

- **B-6 не решён, RK-15 открыт:** `Game.key_documents_total` намеренно не задан (полный перечень
  «важных документов» GDD §8.3 канон не задаёт), `game.gd` не изменён. Документы part2
  (`doc_photo`, `doc_locker_note`, `doc_logbook`) — условие перехода `beat_part3`, а **не**
  утверждённый список B-6. Условие `documents_key` и секретная концовка «03:17» остаются
  **недостижимы**; их достижимость не заявляется.
- **B-1…B-5 не нарушены:** радиошифр, цифры сообщения, код шкафа, состав/порядок аудиозаписей и
  состав документов архива не выдумывались и не реализовывались (W2.5/W2.6).
- Каноническая реплика 03:17 («Неизвестный: Максим, не выходи из комнаты…») не изменена;
  воспроизведение текстовое с длительностью из данных (6.0 s) — озвучка W2.8/W3.3.
- Не реализованы и не обещаны в W3.1: SaveSystem (W4.2; порядок восстановления задокументирован
  в плане §10 и проверен эмуляцией `set_state` в `test_quest.gd [30]`), EndingSystem/экран концовок
  (W3.5), EnemyDirector (W3.2), журнал-UI (W2.2), DialogueSystem (W3.4), глобальное освещение и
  атмосфера (W3.6 — охват W3.1 честный: лампы **только генераторной**), меню/пауза (W4.4).
- **F10 остаётся открытым:** `Game.enter_decision()`/`resolve_decision()` в геймплее по-прежнему
  никто не вызывает (финальное решение и концовки — W3.5/W4.4); `beat_part4` не создавался.
  Авто-включение радио осталось за RadioSystem и не дублировалось.
- Сюжетные передачи part1/part2 и подсказки — контент W3.3: `beat_part2` требует реального изменения
  частоты, конкретная частота каноном не задана.
- Сериализация дверей/объектов мира (`opened_doors`, `object_states`, GDD §10.3) — W4.2;
  архивная дверь разблокируется по `unlock_at_clock "04:00"` и физически открывается (EV-I11f),
  но её состояние не сохраняется.
- `EventSystem` не сериализуется: всё значимое состояние живёт в `Game.story_flags` и
  `RadioSystem.get_state()`; `_confirm_seen` — рабочий кэш текущей главы (план §10).

## 9. Что требуется от пользователя

1. Приёмка W3.1 (или замечания).
2. Решение по **B-6** — единственное, что блокирует `key_documents_total`, условие `documents_key`
   и достижимость концовки «03:17» (RK-15).
3. Значения **B-1…B-5** — для W2.5/W2.6 (радиошифр, цифры сообщения, код шкафа, записи, архив).
4. Выбор следующего этапа по ROADMAP: **W3.2** EnemyDirector, **W3.3** радиопередачи + TTS-голоса,
   **W2.2** журнал или **W4.2** SaveSystem (контракт восстановления уже задокументирован).
5. Подтверждение переноса `genset_plate` на южную грань генератора (изменение точки принятого мира
   W1.3, выполненное по производственной необходимости: объект был недостижим и блокировал сюжет).
