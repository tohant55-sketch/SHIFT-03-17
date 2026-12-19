# W3.1 — EventSystem: итоговый технический план (утверждённая редакция)

Статус документа: **согласованный итоговый план** на основе PLAN V1, PLAN V2 и поправок
технического координатора («REVIEW CORRECTIONS AND FINAL DESIGN DECISIONS»).
Новый цикл обсуждения (V3) не открывается. База проектирования: `AUDIT_BASE_SHA 2b0849c`.

Реестр: `docs/TASKS.md` W3.1 · DoD «Все сюжетные вехи 23:00 → 04:00 достижимы».

---

## 1. Цель

Сделать все пять фаз ночной смены достижимыми реальными игровыми действиями:

| Глава | Часы (`Game.CHAPTER_CLOCK`) | Источник перехода |
|---|---|---|
| `intro` | 23:00 | `Game.start_new_game()` |
| `part1` | 00:30 | `beat_part1` → QuestSystem `q_intro_prep` |
| `part2` | 02:00 | `beat_part2` → QuestSystem `q_part1_signals` |
| `part3` | 03:17 | `beat_part3` → QuestSystem `q_part2_docs` |
| `finale` | 04:00 | `puzzle_solved("power")` → QuestSystem `q_part3_power` (без изменений) |

До W3.1 флаги `beat_part1/2/3` в живой игре не выставляет никто (подтверждено: единственный
эмиттер — тесты), поэтому part1…finale недостижимы. W3.1 добавляет недостающее звено
«реальное действие игрока → beat-флаг», не создавая второй системы квестов.

Техническая достижимость `finale` **не** означает готовность всего сюжетного прохождения
(GDD §15): контент part1 (W3.3), архив (W2.5/W2.6), концовки (W3.5), меню (W4.4),
сохранения (W4.2), атмосфера (W3.6) остаются отдельными этапами.

## 2. Зависимости и база

- Готовы и не меняются по контракту: `EventBus` (25 сигналов), `Game` (главы/флаги/состояние),
  `QuestSystem` (W2.3, задания и переходы), `NarrativeDB` (W2.7), `InteractionController`
  и `Examinable` (W1.4), `InventorySystem` (W1.6), `RadioSystem` (W1.8), `PuzzlePower`
  и `SwitchboardPanel` (W2.4), `Door` (W1.4, `unlock_at_clock "04:00"` для `d_archive`).
- Данные: `data/quests.json` (условия `flag: beat_part1/2/3`), `data/radio.json`
  (`r_part3_maxim`, `any_frequency`, триггер `chapter: part3`, `duration 6.0`, `once`),
  `data/puzzles.json` (`power`: `fuse spare_fuse`, `switches [false,true,true,false]`),
  `data/documents.json` (7 записей, 3 `key_document`).
- Локальный Godot отсутствует (RK-01/RK-02/RK-04): вся валидация — headless-тесты и
  экспорт в GitHub Actions.

## 3. Архитектура

### 3.1 Сцен-локальный EventSystem (решение D1, вариант B)

`game/systems/events/event_system.gd`, `class_name EventSystem extends Node`.
**Не autoload**: порядок autoload в `project.godot` не меняется (EventBus → InputDefaults →
NarrativeDB → Game → QuestSystem → RadioSystem). Узел создаётся в `main.gd::_ready()`
после `_setup_flashlight()` и до `_build_ui()` — к этому моменту существуют Station, Player,
Inventory, InteractionController, то есть все источники наблюдаемых событий.

### 3.2 Распределение ответственности

| Слой | Ответственность W3.1 |
|---|---|
| `Game` | авторитет: `chapter`, `CHAPTER_CLOCK`, `story_flags`, `set_flag`, `set_chapter` (не меняется) |
| `QuestSystem` | завершение заданий, переходы глав, журнал задач, очередь (не меняется) |
| `RadioSystem` | состояние приёмника, частоты, запуск/воспроизведение, естественное завершение, защита критической передачи, корректный сброс новой игры (F16) |
| `EventSystem` | наблюдение за сюжетными действиями, оценка beat-условий, установка beat-флагов, координация последовательности 03:17, однократность, контролируемая синхронизация |

EventSystem **не вызывает** `Game.set_chapter()` и `Game.advance_chapter()`. Единственная
цепочка продвижения сюжета:

```
реальное действие игрока
  → EventBus (interaction_performed / radio_frequency_changed)
  → EventSystem: confirm + facts → Game.set_flag(beat_id, true)
  → EventBus.story_flag_set → QuestSystem._reevaluate → _complete
  → Game.set_chapter(next) → EventBus.chapter_changed
  → EventSystem/HUD/Door/RadioSystem/generator_room
```

### 3.3 Двухуровневая модель условия (решение R-01)

- **facts** — постоянно накопленные факты (`Game.story_flags["examined:<doc_id>"]`).
  Могут быть истинны заранее (раннее исследование), **не сбрасываются** и сами по себе
  перехода не дают.
- **confirm.any_of** — реальное действие игрока, засчитанное **только в активной главе бита**.
  Хранится во внутреннем `_confirm_seen[beat_id]` (не сериализуется отдельно: после
  срабатывания бита его подтверждение не имеет смысла, а до срабатывания новая игра
  очищает его вместе с `Game.story_flags`).

Это исключает: автопрокрутку фаз, переход «от одного прошедшего времени», softlock при
раннем исследовании, требование повторно подбирать уже взятые предметы, сброс фактов осмотра.

### 3.4 Минимизация (решение «не второй QuestSystem»)

Подписки EventSystem — 5: `chapter_changed`, `interaction_performed`,
`radio_frequency_changed`, `radio_message_started`, `radio_message_finished`.
Типы условий — 3: `flag` (только `examined:*`), `interact`, `radio_tuned`.
Не реализуются: `_fired` (дубль `Game.story_flags`), `get_state/set_state` (нет владельца
сейва в W3.1), собственная группа узлов, собственная очередь радио, журнал, сохранения,
универсальный DSL, `document_found`/`item_added`/`puzzle_solved`/`power_state_changed`-подписки.
Read-only API ограничен `get_beat_ids()`, `is_fired(id)`, `get_probe_report()`,
`load_data_for_test()` (потребитель — `test_events.gd`).

## 4. Схема `game/data/story.json`

```json
{
  "schema_version": 1,
  "beats": [
    {
      "id": "beat_part1",
      "chapter": "intro",
      "canon": "GDD §2.3 часть 1 (23:00 → 00:30): проверка генератора и стенда дежурств",
      "facts": ["examined:doc_genset", "examined:doc_duty_board"],
      "confirm": {"any_of": [
        {"type": "interact", "target_id": "genset_plate"},
        {"type": "interact", "target_id": "duty_board"}
      ]}
    }
  ],
  "part3_sequence": {
    "radio_message_id": "r_part3_maxim",
    "blackout_flag": "blackout_part3"
  }
}
```

Поля: `id` (обязателен, совпадает с условием QuestSystem), `chapter` (глава, в которой бит
подтверждается), `canon` (непустая строка-обоснование, не игровой текст), `facts`
(AND, допустим пустой массив — `beat_part2`), `confirm.any_of` (OR, **обязательно непустой**).
`once` и `effect` исключены: однократность даёт `Game.has_flag(id)`, эффект всегда один —
`Game.set_flag(id, true)` (иначе EventSystem стал бы вторым механизмом завершения).
`watchdog_frames` **не добавляется** (поправка координатора): слепая задержка не является
источником истины о завершении реплики.

### 4.1 Валидация данных (без сцены, в `_ready`)

1. файл существует и открывается; 2. корень — `Dictionary`; 3. `schema_version == 1`;
4. `beats` — массив; 5. ровно три обязательных id без дублей и без неизвестных;
6. `chapter` каждого бита ∈ `Game.CHAPTER_ORDER`; 7. `canon` — непустая строка;
8. `facts` — массив строк вида `examined:<doc_id>`, где `doc_id` присутствует в
`data/documents.json`; 9. `confirm.any_of` — непустой массив; 10. типы условий — только
`flag`/`interact`/`radio_tuned`; 11. `flag`-условия — только `examined:*` из `documents.json`
(произвольные сюжетные флаги запрещены); 12. `part3_sequence.radio_message_id` присутствует
в `data/radio.json`; 13. `part3_sequence.blackout_flag` непуст и совпадает с
`PuzzlePower.BLACKOUT_FLAG`; 14. совместимость с `data/quests.json`: для каждого бита есть
задание той же главы с условием `{"type":"flag","id":<beat_id>}` и `completes_chapter`,
равным следующей главе по `CHAPTER_ORDER`.

Проверка ссылок, требующая готовой сцены (существование `target_id` среди реальных
`Interactable`), вынесена в scene-тест `test_events.gd` — порядок инициализации не позволяет
выполнить её в `_ready` EventSystem.

### 4.2 Обработка ошибок (D6: без production-fallback)

Любая ошибка → `push_error` с точной причиной, `_data_error = true`, `_beats = []`.
Следствия: beat-флаги не выставляются, сюжет не продвигается автоматически,
`get_probe_report()` возвращает `data_error: true` и `ok: false`, экспортный STORY_PROBE
завершается кодом 1, тесты валидации падают. Fallback-реестра (как `DEFAULT_QUESTS`) нет
намеренно: тихая подмена данных сделала бы игру непроходимой без видимого сигнала (F12).

## 5. Переходы (утверждено §7 задания)

| Бит | Глава | facts (AND) | confirm.any_of (OR, в этой главе) |
|---|---|---|---|
| `beat_part1` | `intro` | `examined:doc_genset`, `examined:doc_duty_board` | `interact: genset_plate` · `interact: duty_board` |
| `beat_part2` | `part1` | `[]` | `radio_tuned` |
| `beat_part3` | `part2` | `examined:doc_photo`, `examined:doc_locker_note`, `examined:doc_logbook` | `interact: crew_photo` · `interact: locker_note` · `interact: logbook` |

Обоснование источников:

- `examined:<doc_id>` ставит `Examinable._perform` (`examinable.gd:73`) **до** эмиссии
  `interaction_performed` (`interaction_controller.gd:180`), поэтому последнее необходимое
  взаимодействие само завершает этап — повторный осмотр не требуется.
- Повторный осмотр открывает панель каждый раз, но не дублирует `document_found` и запись
  журнала (гард `examinable.gd:68-69`) — правило §7.3 п.6 выполнено существующим кодом.
- `radio_tuned` = `EventBus.radio_frequency_changed`. Сигнал эмитит только
  `RadioSystem.tune_next()` (`radio_system.gd:123`), а единственный игровой вызов —
  клавиша T в радиусе приёмника (`radio_receiver.gd:85-90`). Программный `set_state`
  сигнал не эмитит → загрузка сохранения и стартовая частота 148.5 действием не считаются.
  Осмотр приёмника (`interact: radio_receiver`) подтверждением part1 **не** является.
- `item:spare_fuse`, `documents_key`, `power_restored`, переключение уже включённого
  рубильника и отсутствующий флаг освещения условиями не являются (поправка координатора).
  Флаги `item:<id>` в живой игре только сбрасываются (`interactable.gd:116-117`) — как
  источник факта не используются.

`part3 → finale` остаётся за `q_part3_power` (`puzzle_solved("power")`); `beat_part4` не создаётся.

## 6. Последовательность 03:17 (D10)

```
1  QuestSystem → Game.set_chapter("part3") → chapter_changed("part3","03:17")
2  RadioSystem._on_chapter: _auto_on_fired = true, power_on()          [без эмиссии сигнала]
3  EventSystem._on_chapter: guard_message("r_part3_maxim") — защита реплики
4  RadioSystem._process: _try_start_next → _start → radio_message_started
   (откладывается, пока открыт InspectPanel: реплика не должна пройти за панелью)
5  _current_left 6.0 s → _finish_current(FINISH_NATURAL) → radio_message_finished
6  EventSystem: msg_id == radio_message_id И reason == natural И chapter == part3
   И state == PLAYING И флаг ещё не выставлен → Game.set_flag("blackout_part3", true)
7  story_flag_set → generator_room._sync_lights(): лампы генераторной гаснут
8  SwitchboardPanel и PuzzlePower.try_solve становятся доступны (двойная защита снята)
9  игрок решает головоломку → power_state_changed(true) → лампы включены
10 QuestSystem: puzzle_solved("power") → q_part3_power → finale (04:00)
11 Door d_archive: unlock_at_clock "04:00" → unlock() по chapter_changed
```

Различение причин завершения (`radio_message_finished` эмитится из трёх мест):
`FINISH_NATURAL` (истекло время в `_process`), `FINISH_INTERRUPTED` (`power_off()`),
`FINISH_STATE_RESET` (`set_state()`). Причина фиксируется до эмиссии и читается
EventSystem через read-only `RadioSystem.get_finish_reason()` — сигнал Godot синхронен,
поэтому значение относится именно к этому завершению. Blackout даёт только `natural`.

Запрещено и не реализовано: blackout по `chapter_changed(part3)`, по старту сообщения,
по `_played` (пополняется в `_start`), по завершению произвольной передачи, при ручном
прерывании, при сбросе новой игры, при `set_state`, по счётчику кадров.

Защита критической передачи (`RadioSystem.guard_message(id)`): пока сообщение не завершилось
естественно, `power_off()`/`toggle()` отклоняются → исключена потеря реплики в окне между
входом в part3 и фактическим стартом; `tune_next()` **не** блокируется (`any_frequency: true`,
на воспроизведение не влияет). Старт откладывается, пока открыт InspectPanel
(`get_first_node_in_group("inspect_panel")` + `is_open()`), — состояние читается из узла,
а не из счётчика сигналов, поэтому пересоздание сцены не оставляет «залипшей» блокировки
и deadlock невозможен. После естественного завершения управление возвращается штатно.

## 7. Двойная защита головоломки питания (W2.4)

`blackout_part3` означает «сюжетное отключение уже произошло», а не «питания сейчас нет».

1. `PuzzlePower`: `const BLACKOUT_FLAG := "blackout_part3"`, read-only
   `is_blackout_active()` = флаг выставлен И головоломка не решена. `try_solve()` получает
   дополнительный гейт после проверки главы → прямой вызов (в обход UI) до блекаута
   отклоняется: нет `power_state_changed`, нет `puzzle_solved`, предохранитель не расходуется.
2. `SwitchboardPanel._perform()`: к условию `not playing or chapter != "part3"` добавляется
   `not puzzle.is_blackout_active()` → штатный статус «Питание штатное.» через существующий
   InspectPanel, `SwitchboardUI` не открывается.
3. `generator_room.gd`: преждевременное отключение по входу в part3 убрано; освещение
   синхронизируется `_sync_lights()` по `is_blackout_active()` (при создании сцены, по
   `story_flag_set` и по `chapter_changed`), а `power_state_changed(true)` включает лампы
   только если блекаут уже не активен — рубильник не может «отменить» сюжетное отключение.

Механика после блекаута не меняется: запасной предохранитель ИЛИ открытая `workshop_panel`
(`_fuse_ready`), комбинация `[false,true,true,false]` из `data/puzzles.json`, одноразовость,
`power_state_changed(true)` + `puzzle_solved("power")` + `request_autosave`, переход через
QuestSystem. Ранний расход предохранителя на `workshop_panel` тупика не создаёт.

Охват освещения честный: лампы **только генераторной** (`_room_lights()` зоны);
глобальное отключение станции и атмосфера — W3.6.

## 8. F16 — сброс RadioSystem при новой игре

Дефект: `Game.start_new_game()` очищает `story_flags`/`found_key_documents`, но состояние
приёмника (`_played`, `_auto_on_fired`, `_is_on`, `_freq_index`, `_current`) переживает новое
прохождение → во второй игре нет авто-включения и ключевой реплики.

Решение: `RadioSystem.reset_for_new_playthrough()` — сброс текущего сообщения **без** эмиссии
`radio_message_finished`, очистка `_played`, `_auto_on_fired = false`, приёмник выключен,
`_freq_index = 0` (штатные 148.5), `_chapter = ""`, `_finish_reason` сброшен, защита
критической передачи снята, реестр сообщений и частот перечитывается из `data/radio.json`
(синтетические `queue_message` новой игрой не переживают).

Точка жизненного цикла: явный вызов из `main.gd::_ready()` сразу после
`Game.start_new_game()` **и** автоматическое распознавание нового прохождения в
`RadioSystem._on_chapter("intro")` по тому же предикату, что уже принят в QuestSystem
(прогресс есть + `Game.story_flags` пусты): `start_new_game()` очищает флаги до эмиссии
`chapter_changed`, а загрузка сохранения `chapter_changed` не эмитит. Такой предикат
покрывает и будущие точки входа (меню W4.4), и тестовые вызовы `start_new_game()`.
Сброс не применяется при обычной смене главы и при восстановлении состояния.

## 9. Синхронизация и защита от повторного входа (R-05/F15)

`Game.set_flag` → QuestSystem → `Game.set_chapter` → `chapter_changed` — всё в одном
синхронном стеке вызова EventSystem. Поэтому:

```gdscript
func _evaluate() -> void:
    if _data_error:
        return
    if _processing:
        _resync_pending = true      # значимое состояние не теряется
        return
    _pass_depth += 1
    if _pass_depth > MAX_PASS_DEPTH:
        _pass_depth -= 1
        push_error("EventSystem: предел проходов оценки превышен")
        return
    _processing = true
    _fire_one_beat()                # не более одного бита за проход
    _processing = false
    _pass_depth -= 1
    if _resync_pending:
        _resync_pending = false
        _evaluate()                 # один управляемый повторный проход
```

Гарантии: рекурсия ограничена (`MAX_PASS_DEPTH = 4` = 3 бита + запас), каскад переходов
исключён структурно (подтверждение засчитывается только в главе бита, а после перехода
подтверждений для новой главы ещё нет), `call_deferred` не используется (не гарантия кадра),
уведомление о новой главе не теряется (`chapter_changed` всегда вызывает
`_sync_critical_sequence`, а оценка — через управляемый повторный проход).
`QuestSystem._on_chapter` (F15) не меняется: необходимости нет — переоценка условий
выполняется в том же стеке через `_on_flag`.

Начальная синхронизация: EventSystem создаётся **после** `Game.start_new_game()`, поэтому
`chapter_changed("intro")` он не получает. `_ready()` выполняет `_sync_initial()` —
читает фактические `Game.state`/`Game.chapter` и синхронизирует критическую
последовательность (паттерн `door.gd:217-221` и `hud.gd:65-76`). Beat-флаги при этом
не выставляются: без подтверждённого действия перехода нет. Проверяется scene-тестом.

## 10. Совместимость с будущими сохранениями (W4.2)

EventSystem не сериализуется: всё значимое состояние живёт в `Game.story_flags`
(beat-флаги, `blackout_part3`, `examined:*`) и в `RadioSystem.get_state()`.
`_confirm_seen` — рабочий кэш текущей главы, восстанавливать его не требуется
(подтверждение всегда следует из реального действия в текущей главе).

Некорректная комбинация «`played` содержит `r_part3_maxim`, но `blackout_part3` отсутствует»
означает незавершённую ключевую сцену. Поведение: при входе в part3 и при начальной
синхронизации EventSystem вызывает `RadioSystem.rearm_message(id)` — сообщение убирается из
`played` и получает защиту, то есть ключевая реплика проигрывается полностью и детерминированно
доводит сцену до блекаута. Обход сюжетной сцены и повторный блекаут после решения исключены
(проверки `has_flag(blackout)` и `chapter == "part3"`).

Требуемый порядок восстановления (контракт для W4.2, документируется заранее):
1. `Game.set_state()`; 2. `QuestSystem.set_state()`; 3. `RadioSystem.set_state()`
(снимает защиту и не эмитит ложных завершений); 4. `PuzzlePower.set_state()`;
5. `EventSystem.resync_after_restore()` — публичный метод, перечитывает главу и
синхронизирует критическую последовательность без выставления beat-флагов.
Полноценная файловая SaveSystem в W3.1 не реализуется и не обещается.

## 11. Изменяемые файлы

Новые: `game/data/story.json`, `game/systems/events/event_system.gd`,
`game/tests/test_events.gd`, `docs/W3-1-PLAN.md`, `docs/W3-1-REPORT.md`.

Изменяемые: `game/main.gd` (создание EventSystem + режим STORY_PROBE),
`game/autoload/radio_system.gd` (причина завершения, защита критической передачи,
отложенный старт, F16, read-only API), `game/world/zones/generator_room.gd`
(освещение по блекауту), `game/interaction/switchboard_panel.gd` (гейт блекаута),
`game/puzzles/puzzle_power.gd` (`BLACKOUT_FLAG`, `is_blackout_active()`, гейт в `try_solve`),
`game/ui/inspect_panel.gd` (одна строка: `add_to_group("inspect_panel")` — техническая
необходимость: отложенный старт реплики 03:17), `game/tests/test_runner.gd`
(модуль + guard), `game/tests/test_power.gd`, `test_quest.gd`, `test_radio.gd`,
`test_narrative.gd` (регрессии утверждённого изменения поведения),
`game/export_presets.cfg` (`include_filter="*.json"`),
`.github/workflows/build-windows.yml` (`EXE_META`, STORY_PROBE в Windows Runtime Smoke).

Без отдельного согласования не меняются: `game/autoload/game.gd`, `event_bus.gd`,
`quest_system.gd`, `narrative_db.gd`, `game/project.godot`, файлы `game/data/*`
кроме нового `story.json`.

## 12. Экспорт и Windows Runtime Smoke

`export_filter="all_resources"` не доказывает наличие JSON в PCK: `include_filter` пуст,
чтение идёт через `FileAccess`, а fallback QuestSystem/RadioSystem маскирует отсутствие
файлов (F12). Поэтому:

1. `include_filter="*.json"` — минимальное гарантированное включение production-данных
   (`data/*.json`); тестовых JSON в проекте нет, `exclude_filter="tests/*"` не меняется.
2. Headless-тест: данные EventSystem загружены **из файла**, не из fallback.
3. Runtime-зонд экспортированного EXE: `--headless --quit-after 180 --
   --story-probe --story-probe-token=<token> --story-probe-out=<path>`. Режим не входит
   в обычную игру: `main.gd` отрабатывает его до создания станции и завершает процесс
   штатным `get_tree().quit(code)`. Маркер `STORY_PROBE {json}` печатается в stdout,
   пишется в `user://story_probe.txt` и в путь из `--story-probe-out` (детерминированно
   для CI, так как доступность stdout у Windows-release EXE с
   `debug/export_console_wrapper=0` не гарантирована). Токен исключает принятие устаревшего
   результата. CI проверяет содержимое по полям (`story_json`, `schema`, `beats`,
   `beats_valid`, `missing_required`, `fallback_used`, `data_error`, `sequence.radio_id`,
   `sequence.blackout_flag`, источники `quests.json`/`radio.json`, наличие обязательной
   передачи, совместимость условий) и код выхода; любое отклонение → провал smoke.
4. `EXE_META` публикуется аннотацией `::notice::` в шаге экспорта (аннотации читаются через
   Check Runs API, сырые логи из песочницы недоступны): имя EXE, размер в байтах, SHA-256,
   наличие и размер внешнего PCK, размер экспортной директории, режим `embed_pck`.
   Размер ZIP-артефакта в шаге экспорта недоступен — фиксируется отдельно через API.
5. 180 кадров обычного smoke не увеличиваются: маркер формируется в `_ready()`.
   180 кадров не являются доказательством полного прохождения игры.

## 13. Матрица тестирования (`game/tests/test_events.gd`)

| ID | Сценарий | Ожидание |
|---|---|---|
| EV-D1..D12 | валидация данных: корректный файл, нет файла, битый JSON, неверная версия, дубли id, неизвестная глава, отсутствующий бит, неизвестный тип условия, произвольный флаг, пустой/отсутствующий `confirm`, корректный `facts: []`, неизвестный `radio_message_id`, несовместимость с `quests.json` | `_data_error`, диагностика, отсутствие fallback, отсутствие автопродвижения |
| EV-I1 | раннее исследование всех документов part2/part3 до завершения intro | игра остаётся в `intro` |
| EV-I2 | после этого оба обязательных осмотра intro | ровно один переход, в `part1` |
| EV-I3 | повторный осмотр в part2 | переход есть, `document_found`/журнал не дублируются |
| EV-I4 | последний документ впервые в part2 | одного действия достаточно |
| EV-I5 | настройка радио в intro | не засчитывается part1 |
| EV-I6 | осмотр приёмника без настройки в part1 | перехода нет |
| EV-I7 | включение R + реальное T в part1 | переход в `part2` |
| EV-I8 | `RadioSystem.set_state` с другой частотой | подтверждением не считается |
| EV-I9 | бездействие 600 кадров в part1 | нет автопрокрутки |
| EV-I10 | вне PLAYING (MAIN_MENU/DECISION) | подтверждения не засчитываются |
| EV-I11 | полный цикл 03:17 | `started` → `finished(natural)` → `blackout_part3` → решение → `finale` |
| EV-I12 | `power_off` во время реплики | отклонён защитой, реплика завершается естественно |
| EV-I13 | прерывание через `set_state` | blackout не выставляется |
| EV-I14 | открытый InspectPanel в момент входа в part3 | старт реплики отложен, после закрытия — полный проигрыш |
| EV-I15 | видимость субтитров | `SubtitleLabel` показывает канон и не закрыт панелью |
| EV-I16 | повторный `chapter_changed("part3")` | авто-включение и реплика однократны, blackout один раз |
| EV-I17 | пересоздание сцены в part3 до/после блекаута | незавершённая реплика доигрывается, завершённый блекаут не повторяется |
| EV-I18 | `played` есть, `blackout_part3` нет | детерминированное восстановление (`rearm_message`) |
| EV-I19 | два полных прохождения в одном процессе (F16) | радио работает повторно, утечек подписок нет |
| EV-I20 | сквозное прохождение на `main.tscn` реальными механиками (луч, E, R/T, инвентарь, UI щита) | 23:00 → 04:00, архив разблокирован и физически открывается |
| EV-I21 | альтернативный маршрут: предохранитель потрачен на `workshop_panel` до part3 | тупика нет, головоломка решается |
| EV-I22 | ссылки `interact.target_id` существуют в собранной сцене | все три объекта part2 и два объекта intro на месте |
| EV-I23 | guard раннера | модуль фактически выполнен |

Регрессии, ожидаемое поведение которых меняется утверждённым дизайном (с обоснованием и
равноценным/более строгим покрытием): `test_power.gd` (вход в part3 больше не гасит лампы и
не открывает UI — добавлены проверки отказа до блекаута и решения после него; прямой
`try_solve` до блекаута отклоняется), `test_radio.gd` [SC6] (новая игра **обязана**
воспроизводить канон повторно — старое ожидание фиксировало дефект F16),
`test_quest.gd` [30] (эмуляция сохранения выполняется применением `set_state` без
`start_new_game()`, как это сделает SaveSystem W4.2), `test_narrative.gd` [24]
( precondition `blackout_part3` перед решением головоломки).
Существующие 603 проверки не удаляются и не ослабляются.

## 14. Критерии готовности

Git в подтверждённом безопасном состоянии; EventSystem сцен-локальный; `story.json`
валидируется строго и без fallback; пять фаз достижимы реальными действиями; нет пропусков
и каскадов; раннее исследование не создаёт softlock; part1 требует реального изменения
частоты; ключевая реплика проигрывается полностью и видна; blackout только после
естественного завершения и ровно один раз; защита головоломки на двух уровнях; ранний расход
предохранителя не блокирует; питание восстанавливается; `finale` 04:00 достижима; архивная
дверь разблокируется и открывается; новая игра сбрасывает RadioSystem; два последовательных
прохождения подтверждены; headless CI, Windows-экспорт, обычный Runtime Smoke и STORY_PROBE
зелёные; фактические размер и SHA-256 EXE получены; документация соответствует реализации;
B-1…B-6 не нарушены; RK-15 не закрыт; ограничения задокументированы честно.

## 15. Ограничения контента

Не выдумываются и не реализуются в W3.1: радиошифр (B-1), цифры сообщения (B-2), код шкафа
(B-3), состав и порядок аудиозаписей (B-4), состав документов архива (B-5), перечень важных
документов секретной концовки (B-6). `Game.key_documents_total` не меняется, RK-15 остаётся
открытым, секретная концовка достижимой не объявляется. Документы part2 (`doc_photo`,
`doc_locker_note`, `doc_logbook`) — условие перехода, а **не** утверждённый список B-6.
Каноническая реплика 03:17 «Неизвестный: Максим, не выходи из комнаты. Я знаю, что ты уже
видел меня» не изменяется. Воспроизведение остаётся текстовым с длительностью из данных:
озвучка — W2.8/W3.3. Не реализуются EnemyDirector, журнал, SaveSystem, EndingSystem,
DialogueSystem, глобальное освещение; авто-включение радио остаётся за RadioSystem и
не дублируется в будущей ответственности EnemyDirector.
