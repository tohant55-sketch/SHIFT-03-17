# SHIFT 03:17 — Архитектура игры

Документ агента: **Game Architect** · Статус: **DONE** (план; реализация — Week 1+)
Движок: Godot 4.7.x · GDScript · Forward+ · русский язык.

## 1. Принципы

- **Модульность:** каждая система — отдельный модуль; файлы ≤ ~300–400 строк.
- **Связь через сигналы:** глобальный `EventBus` + локальные сигналы; минимум прямых ссылок.
- **Data-driven:** сюжет, радио, документы, диалоги, задания, головоломки, концовки — в `game/data/` (JSON), не в коде.
- **Без заглушек:** критические механики реализуются полностью и тестируются headless.
- **Сохраняемость:** состояние всех систем сериализуемо (см. §7).
- **Тестируемость:** логика отделена от рендера → проверяется `--headless` (в песочнице нет GPU).

## 2. Слои и каталоги (Godot-проект в `game/`)

```
game/
├── project.godot            # конфиг проекта, input map, autoload (заполняется W1.1)
├── autoload/                # глобальные синглтоны (autoload)
│   ├── game.gd              # Game: машина состояний, глава/время, флаги, концовки
│   ├── event_bus.gd         # EventBus: глобальные сигналы
│   ├── save_system.gd       # SaveSystem: авто-сохранение/загрузка
│   ├── settings_system.gd   # SettingsSystem: настройки + применение
│   ├── audio_system.gd      # AudioSystem: шины, ambient, sfx, radio, голоса
│   ├── quest_system.gd      # QuestSystem: задания + журнал
│   ├── radio_system.gd      # RadioSystem: частоты, очереди сообщений
│   └── narrative_db.gd      # NarrativeDB: загрузка/доступ к data/
├── systems/                 # сцен-локальные системы
│   ├── interaction/         # InteractionSystem + Interactable (базовый интерфейс)
│   ├── flashlight/          # FlashlightSystem (SpotLight3D + заряд)
│   ├── events/              # EventSystem: сюжетные вехи story.json (W3.1)
│   └── inventory/           # InventorySystem: предметы (W1.6)
│   └── dialogue/            # DialogueSystem (проигрывание реплик + субтитры)
├── player/                  # PlayerController (CharacterBody3D), камера, ввод
├── world/                   # Station.tscn (корень мира), освещение, атмосфера
│   └── rooms/               # MainRoom, TechRoom, Archive, Bedroom, Exterior
├── puzzles/                 # PuzzlePower, PuzzleRadioCipher, PuzzleRecording
├── enemy/                   # EnemyDirector (заскриптованные появления)
├── narrative/               # рантайм-обёртки документов/фото/аудиозаписей
├── ui/                      # MainMenu, Pause, Settings, HUD, Journal, Subtitles, Endings
├── data/                    # JSON: story, radio, documents, dialogues, quests, puzzles, endings, items
└── assets/                  # models, materials, textures, fonts, audio/{ambient,sfx,voices}
```

## 3. Autoload-синглтоны (порядок загрузки)

1. `EventBus` — без зависимостей, только сигналы.
2. `NarrativeDB` — грузит JSON из `data/`.
3. `SettingsSystem` — грузит настройки, применяет к DisplayServer/AudioServer/InputMap.
4. `AudioSystem` — шины и пулы плееров.
5. `Game` — машина состояний, глава/время, флаги, реестр концовок.
6. `SaveSystem` — подписан на сигналы сохранения.
7. `QuestSystem` — задания/журнал.
8. `InventorySystem` — предметы.
9. `RadioSystem` — частоты/сообщения.

> Сцен-локальные: Player, Interaction, Flashlight, Dialogue, EnemyDirector, World, UI,
> **EventSystem (W3.1)** — создаётся в `main.gd::_setup_events()` после станции/игрока/
> инвентаря/взаимодействия и до UI; порядок autoload не менялся (решение D1 вариант B:
> событийный слой не глобален, его жизненный цикл равен жизненному циклу игровой сцены).

## 4. Контракты сигналов (EventBus) — стабильный интерфейс

```gdscript
# EventBus (автоload)
signal chapter_changed(chapter_id: String, clock: String)   # "23:00".."04:00"
signal story_flag_set(flag: String, value: bool)
signal objective_changed(text: String)
signal journal_entry_added(entry: Dictionary)
signal radio_message_started(msg_id: String, speaker: String, text: String, audio: String)
signal radio_message_finished(msg_id: String)
signal radio_frequency_changed(freq: float)
signal document_found(doc_id: String)
signal photo_found(photo_id: String)
signal recording_found(rec_id: String)
signal item_added(item_id: String, count: int)
signal item_used(item_id: String)
signal flashlight_charge_changed(percent: float)
signal puzzle_solved(puzzle_id: String)
signal interactable_focused(prompt: String)
signal interactable_unfocused()
signal power_state_changed(is_on: bool)
signal enemy_event(event_id: String)
signal subtitle_requested(speaker: String, text: String, duration: float)
signal ending_reached(ending_id: String)         # "leave" | "answer" | "0317"
signal request_autosave(reason: String)
signal game_saved(slot: int)
signal game_loaded(slot: int)
```

Правило: системы **излучают** события в EventBus и **подписываются** на нужные; прямые вызовы
допускаются только вниз по иерархии (родитель→потомок) и через явные интерфейсы.

## 5. Машина состояний Game (главы ↔ время)

```
BOOT → MAIN_MENU → INTRO(23:00) → PART1(00:30) → PART2(02:00)
     → PART3(03:17, blackout) → FINALE(04:00, archive) → DECISION → ENDING → MAIN_MENU
```
- Переходы — по сюжетным флагам/выполненным заданиям (не по реальному таймеру), часы отображаются в HUD.
- **W3.1 (уточнение):** `PART3` сам по себе blackout **не** включает — отключение является
  следствием ключевой радиореплики (GDD §2.3 «После этого отключается электричество»): флаг
  `blackout_part3` ставит EventSystem только по **естественному** завершении `r_part3_maxim`
  (не по старту, не по `chapter_changed`, не по счётчику кадров), ровно один раз. До блекаута
  щит штатный («Питание штатное.») и `PuzzlePower.try_solve` отклоняется — двойная защита.
  `FINALE` открывает архив (`d_archive.unlock_at_clock "04:00"`) → головоломки 2/3 → решение.
- Beat-флаги `beat_part1/2/3` (§6 EventSystem) — источник истины `Game.story_flags`; переходы глав
  выполняет единолично QuestSystem через `Game.set_chapter()` (forward-only, once).
- Секретная концовка `0317` доступна только если `all_key_documents_found == true`
  (**недостижима** до решения B-6: `Game.key_documents_total` намеренно не задан, RK-15 открыт).

## 6. Ключевые интерфейсы

### Interactable (базовый, `systems/interaction/interactable.gd`)
```gdscript
class_name Interactable extends Area3D
func get_prompt() -> String                 # текст подсказки
func can_interact(ctx: Dictionary) -> bool
func interact(ctx: Dictionary) -> void      # ctx: player, inventory, game
```
InteractionSystem: RayCast3D из камеры → ближайший Interactable → `interactable_focused(prompt)`;
по клавише E → `interact()`. Единая точка входа для всех предметов (двери, документы, радио, генератор…).

### Puzzle (базовый, `puzzles/puzzle_base.gd`)
```gdscript
class_name Puzzle extends Node
var puzzle_id: String
func get_state() -> Dictionary
func set_state(s: Dictionary) -> void
func try_solve(input: Dictionary) -> bool   # true → puzzle_solved + request_autosave
```
- **PuzzlePower (реализован: W2.4):** part3-гейт; комбинация 4 тумблеров из `data/puzzles.json`;
  предохранитель = `has_item(spare_fuse)` ИЛИ открытая `workshop_panel` (W1.6, единая цепочка без
  тупика); атомарный расход через `use_item`; успех → `power_state_changed(true)` + `puzzle_solved
  ("power")` + автосейв; переход part3→finale выполняет QuestSystem; состояние `{solved, switches}`;
  UI щита `ui/switchboard_ui.gd` (layer 7), статусы до part3/после — через InspectPanel.
- **PuzzleRadioCipher:** цифры из радиосообщения + таблица соответствий из документа архива → код шкафа.
- **PuzzleRecording:** прослушать N аудиозаписей, выставить правильную последовательность → доступ к финалу архива.

### Flashlight
`SpotLight3D` + `charge: float` (0..100), расход в `_process`; батареи подбираются в мире
(W1.5) и пополняют заряд сразу, в инвентаре не хранятся; `flashlight_charge_changed`.
При blackout фонарь — основной свет (GDD §4.3).

### Inventory (W1.6)
`game/systems/inventory/`: `inventory_system.gd` (единый источник: add/remove/has/count/
use_item/can_use/get_items, get_state/set_state с санитизацией), `inventory_config.gd`
(каталог и ограничения), `inventory_item.gd` (определение), `item_pickup.gd` (предмет в мире,
наследник Interactable). Мост W1.4: `InteractionController.set_item_provider(has_item)` /
`set_item_consumer(consume_item)`; атомарность: предмет расходуется только после успешного
действия. Батареи (W1.5) и документы (W1.4 Examinable) в инвентаре не хранятся.
События: `EventBus.item_added` / `item_used`. Интерфейс — W1.7+.

### QuestSystem (реализован: этап W2.3, задача W2.3)
Автоload между Game и RadioSystem (фактический порядок: EventBus, InputDefaults, NarrativeDB (W2.7), Game, QuestSystem,
RadioSystem; SaveSystem W4.2 встанет перед QuestSystem по §3). Реестр заданий `data/quests.json`
(цели — дословные цитаты GDD §2.3, тождество с `hud.gd::OBJECTIVES` проверено тестом); условия:
flag/puzzle/item/documents_key/radio_message/decision (логика И); завершение → `journal_entry_added`
(«задача») + `request_autosave("quest:<id>")` только без перехода; переходы глав в геймплее —
единолично `Game.set_chapter()` (forward-only, once, guard рекурсии); сброс нового прохождения по
`chapter_changed("intro")` с пустыми флагами + `reset_for_new_playthrough()`; условие `decision`
дооценивается по смене `Game.state`. Контракт W3.1: beat-флаги `beat_part1/2/3` ставит EventSystem,
предусловия бита не ссылаются на завершаемое им задание; EventSystem/W3.5 читают прогресс через
read-only API (`is_completed/get_completed/get_active_id`). Состояние для SaveSystem:
`{completed, active, puzzles, radio}` — JSON-примитивы, санитизация, применение без эмиссий.
Новых сигналов EventBus нет.

### NarrativeDB (реализован: этап W2.7)
Autoload до `Game` (ARCHITECTURE §3 п.2): грузит `data/{documents,photos,recordings}.json`, read-only
API (`get_document(s)`, `get_documents_by_room`, `get_photo(s)`, `get_recording(s)`, `get_ids`,
`get_payload`, `get_counts`, `get_key_document_ids`, `get_key_documents_total`), тест-хук
`load_data_for_test`. Прогресс не хранит: находки живут в `Game` (`examined:<doc_id>`,
`found_key_documents`) и сериализуются его `get_state()/set_state()` (§10.3). Обёртка записи —
`narrative/narrative_item.gd` (`class_name NarrativeItem`): `is_found(game)`, `to_journal_entry()`
(форма `{id,title,text,key}` как у Examinable), `request_view(bus)` (тот же `inspection_requested`),
`get_payload`. **Ограничение B-6:** NarrativeDB намеренно не применяет `get_key_documents_total()`
(факт данных: 3 записи `key_document`) к `Game.key_documents_total` — полный перечень «важных
документов» GDD §8.3 не задан; условие `documents_key` и концовка «03:17» остаются недостижимы
(RK-15 открыт). Источник истины текста — мир (зоны W1.3/W1.4); дословное совпадение «мир ↔ данные»
проверяется scene-тестом на каждом прогоне CI.

### RadioSystem (реализован: этап W1.8, задача W2.1)
Список частот (`data/radio.json`: 148.5/121.3/87.9), очередь сообщений по флагам/главе (триггеры
`chapter`/`flag`, `once`, привязка к частоте или `any_frequency`); эмиты `radio_message_started/
finished`, `radio_frequency_changed`, `subtitle_requested` (субтитры работают без аудио; звуки —
W2.8/W3.3). Ручное вкл/выкл (R) + следующая частота (T) только в радиусе Examinable `radio_receiver`;
шкала Label3D («выкл»/«N кГц») + блик 0.5 c, обновление по состоянию системы; авто-включение в 03:17
(part3) однократно (`_auto_on_fired`), канон part3 не повторяется после загрузки. Состояние —
`get_state()/set_state()` (JSON-примитивы; владелец слота SaveSystem W4.2, в `Game.get_state()` не
входит). Часть сообщений запускает события, часть даёт подсказки (W2.3/W3.3).

### EventSystem (реализован: этап W3.1)
Сцен-локальный узел (`systems/events/event_system.gd`, `class_name EventSystem`), **не autoload**.
Данные — `data/story.json` (`schema_version: 1`): биты `{id, chapter, canon, facts[], confirm.any_of[]}`
и `part3_sequence {radio_message_id, blackout_flag}`. Валидация строгая и **без fallback**: любая
ошибка (`_fail` → `push_error` + `_data_error` + диагностика в `_data_errors`) оставляет реестр битов
пустым — сюжет не «придумывается» на лету. Типы условий: `flag` (только `examined:<известный doc_id>`),
`interact` (обязателен `target_id`), `radio_tuned`; `_validate_quests` сверяет биты с `quests.json`.
Двухуровневая модель (R-01): `facts` — постоянно накопленные факты (`Game.story_flags`), могут быть
истинны заранее и перехода не дают; `confirm.any_of` — реальное действие игрока, засчитанное **только
в активной главе бита и только в `State.PLAYING`** (рабочий кэш `_confirm_seen`, не сериализуется).
Подписки — 5 сигналов EventBus (`chapter_changed`, `interaction_performed`, `radio_frequency_changed`,
`radio_message_started`, `radio_message_finished`); своих сигналов нет. Бит устанавливается как
`Game.set_flag(beat_id, true)` — дальше штатная цепочка QuestSystem → `Game.set_chapter()`;
EventSystem **не вызывает** `set_chapter`/`advance_chapter` и не дублирует QuestSystem. Защита от
каскадов: не более одного бита за проход оценки (`_processing` + `_resync_pending`, глубина рекурсии
≤ `MAX_PASS_DEPTH = 4`), однократность — по `Game.story_flags` (собственный реестр `_fired` не заведён).
Последовательность 03:17 (D10): при входе в part3 — `RadioSystem.guard_message(id)`; блекаут
(`Game.set_flag("blackout_part3")` + снятие защиты) ставится **только** по естественному завершению
реплики (`get_finish_reason() == FINISH_NATURAL`), один раз. Начальная синхронизация `_sync_initial()`
(сцен-локальные узлы не получают прошедший `chapter_changed`); `resync_after_restore()` — контракт
восстановления для SaveSystem W4.2 (§7). Read-only API: `get_beat_ids()`, `is_fired(id)`,
`get_probe_report()` (STORY_PROBE в CI) + тест-хуки `load_data_for_test`/`set_data_path_for_test`.
EventSystem не сериализуется: значимое состояние живёт в `Game.story_flags` и `RadioSystem.get_state()`.

### EnemyDirector (без сложного ИИ)
Только заскриптованные триггеры (`data/enemy_events.json`): фигура за окном, шаги в коридоре,
самозакрывающаяся дверь, сообщение на компьютере, само-включение радио, финальное появление.
Никакого преследования/навигации (GDD §6).

## 7. Сохранение (SaveSystem)

- Формат: JSON в `user://savegame.json` (+ резервная копия `.bak`), поле `schema_version`.
- Авто-сохранение по `request_autosave` (завершение сюжетных этапов, головоломок, находок).
- Содержимое (GDD §10.3): `chapter`, `clock`, `story_flags`, `quests`, `found_documents`,
  `found_photos`, `found_recordings`, `opened_doors`, `decisions`, `object_states`,
  `inventory`, `flashlight_charge`, `radio_frequency`, `puzzles`, `endings_seen`.
- Безопасность: валидация схемы при загрузке, контроль целостности (checksum), атомарная запись
  (tmp→rename), защита от повреждения; никаких исполняемых данных/путей извне.
- «Продолжить» в меню активно только при наличии валидного сохранения.
- **Контракт восстановления (задокументирован в W3.1, реализация — W4.2):** порядок применения
  состояний `Game.set_state()` → `QuestSystem.set_state()` → `RadioSystem.set_state()` →
  `PuzzlePower.set_state()` → `EventSystem.resync_after_restore()`. Применение не эмитит
  `chapter_changed` (иначе ложно срабатывают авто-включение приёмника и сброс нового прохождения),
  поэтому перечитывание главы и синхронизация критической последовательности выполняются последним
  шагом явно; beat-флаги при этом не выставляются. EventSystem не сериализуется: значимое состояние
  живёт в `Game.story_flags` и `RadioSystem.get_state()`. Некорректная комбинация «`played` содержит
  `r_part3_maxim`, но `blackout_part3` отсутствует» означает незавершённую ключевую сцену —
  `RadioSystem.rearm_message(id)` убирает id из `played` и ставит защиту, реплика доигрывается
  детерминированно (проверено EV-I18a/b/c). Эмуляция этого порядка уже покрыта тестом
  (`test_quest.gd [30]`): три владельца сериализуются и применяются без `start_new_game()`.

## 8. Data-driven контент (`game/data/`)

| Файл | Содержимое |
|---|---|
| `story.json` | **создан (W3.1):** `schema_version: 1`, 3 бита (`beat_part1/2/3`) — id, chapter, canon (пункт GDD §2.3), facts (`examined:<doc_id>`), confirm.any_of (`interact:<target_id>` · `radio_tuned`); `part3_sequence` (radio_message_id, blackout_flag). Валидация строгая, без fallback; `beat_part4` нет (part3→finale — за `q_part3_power`) |
| `radio.json` | частоты, сообщения (id, говорящий, текст, audio, триггер) |
| `documents.json` | **создан (W2.7):** 7 документов — id, node_id, type, title, text (дословно из мира), room, key_document, canon, payload (пуст) |
| `photos.json` | **создан (W2.7):** фото — id, document_id, node_id, title, description, room, canon |
| `recordings.json` | **создан (W2.7):** запись архива — id, room, chapter, title, text (дословные факты/цитата §2.3), audio (пусто, W2.8); поле `order` отсутствует до W2.6 (Q-3) |
| `dialogues.json` | реплики/диалоги |
| `quests.json` | задания, цели, условия завершения |
| `puzzles.json` | параметры головоломок (комбинации, коды, последовательности) |
| `endings.json` | условия и тексты 3 концовок |
| `items.json` | предметы (батарея, предохранитель, ключи…) |

## 9. UI (CanvasLayer поверх мира)

HUD (часы, заряд фонаря, подсказка взаимодействия, текущая цель) · Journal (вкладки: сообщения/документы/задачи/сведения) ·
Subtitles (размер из настроек) · MainMenu · Pause · Settings · Endings.
UI читает состояние через EventBus, не дублирует логику.

### Hud (W1.7, `game/ui/hud.gd`)

- CanvasLayer **layer 2** — ниже InteractionPrompt (5) и InspectPanel (6); все элементы
  `mouse_filter = IGNORE`: HUD пассивен и не мешает взаимодействию/осмотру.
- Состав: часы главы (`chapter_changed` + `Game.clock_for_chapter`), заряд фонаря
  (`flashlight_charge_changed`, процент + полоса + цвет при `<= FlashConfig.LOW_CHARGE`),
  текущая цель (канон GDD §2.3 по главе; `objective_changed` переопределяет до следующей главы),
  строка инвентаря (`get_items()`/`item_added`/`item_used`, имена из InventorySystem или
  InventoryConfig), строка управления.
- При создании читает актуальное состояние (`_sync_initial()`): глава/часы из Game, заряд из
  группы `flashlight_system`, инвентарь из группы `inventory_system` — не зависит только от сигналов.
- Видимость: корневой Control скрыт вне `Game.state == PLAYING`; модель данных обновляется всегда
  (повторный показ не теряет актуальность).
- Раскладка: цель центрируется по ширине окна, нижний блок прижат к фактической нижней кромке
  (`_layout()` по `get_visible_rect()`, пересчёт при resize).
- API для тестов/будущих систем: `get_clock_text()`, `get_charge_percent()`, `is_charge_low()`,
  `get_objective_text()`, `get_inventory_text()`, `is_hud_visible()`.
- main.gd создаёт Hud в `_build_ui()` до InteractionPrompt/InspectPanel; прежняя служебная
  отладочная Label удалена (информация переехала в HUD).

## 10. Настройки (SettingsSystem) → применение

| Настройка | Применение |
|---|---|
| Разрешение / fullscreen | `DisplayServer.window_set_*` |
| Качество графики | пресеты RenderingServer (тени, SSAO, glow, масштаб рендера) |
| Ограничение FPS | `Engine.max_fps` |
| Чувствительность мыши | параметр PlayerController |
| Громкость звука / музыки | шины AudioServer (SFX/Ambient/Radio vs Music) |
| Размер субтитров | тема UI Subtitles |
| Ребинд клавиш | `InputMap` + сохранение в settings.json |

## 11. Рендер и атмосфера (GDD §9.1)

Forward+ · ограниченное число динамических источников (фонарь + несколько ламп) ·
мигающие лампы через анимацию энергии · дождь (GPUParticles3D за окнами) · туман (VolumetricFog/WorldEnvironment) ·
тёмные коридоры, старое оборудование (процедурные меши/материалы).

## 12. Тестирование

- `game/tests/` — headless GDScript-тесты (лёгкий собственный раннер; опционально GUT из GitHub через codeload).
- Запуск: `godot --headless --path game res://tests/test_runner.tscn` (раннер сам завершает работу с кодом 0/1). В CI выполняется автоматически.
- Покрытие: состояние Game, головоломки (валидные/невалидные входы), сохранения (round-trip),
  условия концовок, квесты, радио-очереди, инвентарь/фонарь.
- Визуальный/runtime QA — CI Windows-раннер + playtest пользователя.
- **Экспортная проверка данных (W3.1):** `include_filter="*.json"` в `export_presets.cfg` + режим
  `--story-probe` в `main.gd` (запускается CI на самом EXE в job `smoke-windows`): отчёт
  `EventSystem.get_probe_report()` публикуется аннотацией `::notice::STORY_PROBE`, шаг падает при
  любом отклонении (нет файла в PCK, `fallback_used`, ошибка данных, неверная схема/состав битов,
  несовместимость с `quests.json`, отсутствие обязательной реплики, расхождение токена).
  Фактические имя/размер/SHA-256 EXE публикует шаг `Publish EXE metadata` (`::notice::EXE_META`).
  Диагноз idle-hang: маркеры модулей `_mark()` в раннере + `TEST_HEAD40`/`TEST_ERR_ALL`/`TEST_COUNTS`.

## 13. Технические решения и обоснования

- **GDScript** (не C#): быстрее итерации, нет зависимости от .NET-шаблонов (mono-шаблоны тоже заблокированы), проще headless.
- **Процедурные ассеты + TTS**: egress блокирует сайты ассетов → генерация в движке/Python и голоса Arena (лицензионно чисто).
- **CI-сборка EXE**: локальный экспорт заблокирован → GitHub Actions (см. ENVIRONMENT.md §5).
- **Одна локация, заскриптованный противник**: строго по GDD §13, экономия сроков и стабильность.
