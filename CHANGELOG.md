# Changelog — SHIFT 03:17

Все значимые изменения проекта. Формат основан на Keep a Changelog.

## [Unreleased]

### Added — W2.7 Документы/фотографии/аудиозаписи (2026-12-12)
- Данные `game/data/documents.json` (7 документов: дословные title/text принятого контента мира W1.3/W1.4, node_id, room, key_document, canon, пустой payload), `photos.json` (фотография смены, дословно; канон §2.3 ч.2), `recordings.json` (запись последнего разговора в архиве: дословные факты и цитата GDD §2.3 финала; `audio` пусто — W2.8; поле `order` отсутствует — W2.6/Q-3). Новых сюжетных текстов/реплик/цифр/кодов не добавлено.
- `game/autoload/narrative_db.gd` (NarrativeDB, autoload до Game по ARCHITECTURE §3): read-only реестр и API, тест-хук `load_data_for_test`; прогресс не хранит (находки — в `Game`).
- `game/narrative/narrative_item.gd` (`class_name NarrativeItem`): обёртка записи — `from_data`/санитизация, `is_found(game)`, `to_journal_entry()` (форма как у Examinable), `request_view(bus)` (тот же `inspection_requested`), `get_payload`.
- Тесты: +24 проверки и guard, итого 603; защита канона — scene-тест дословного совпадения «мир ↔ данные», однократность находки/журнала (W1.4), регрессы W2.3 (главы по флагам) и W2.4 (puzzle power → finale).
- **Ограничение B-6 (не решён):** `Game.key_documents_total` намеренно не задаётся (GDD §8.3 не даёт полный перечень «важных документов»), `game.gd` не изменён → условие `documents_key` и концовка «03:17» остаются недостижимы, RK-15 открыт; пункты плана §3.4/DoD §4 не выполнены намеренно.

### Verified — CI run 48650546775, W2.7 (2026-12-12)
- run 48650546775 (head `9230c1c`): build SUCCESS (job 149524454001) + Windows runtime smoke SUCCESS (job 149527203525); TEST_SUMMARY **603/603** (578 прежних + 24 W2.7 + 1 guard); артефакт `SHIFT_03-17-windows` **39 096 952 B** (id 16458356122, годен до 2027-03-10); smoke на `windows-latest` запускал сам `dist/SHIFT_03-17.exe --headless --quit-after 180` (наличие EXE + код выхода 0; без окна/рендера/ввода — «меню → gameplay» не автоматизировано, UI меню = W4.4). Итерации: run 48647689184 (Parse Error `:=` от Variant RHS → фикс `3b44fac`: типизация `_db` через preload), run 48650012452 (602/603: тест консистентности поймал расхождение `doc_photo` — данные приведены дословно к миру, фикс `9230c1c`). Отчёт: `docs/W2-7-REPORT.md`.

### Blocked / Decided — W2.5 (2026-12-12)
- W2.5 «Головоломка 2: радиошифр» **не начиналась**: канон GDD §5.2 задаёт только схему (сообщение с цифрами → документ с таблицей соответствия в архиве → код закрытого шкафа), конкретных цифр, содержания таблицы и кода шкафа нет ни в GDD, ни в данных (`radio.json` — одно сообщение part3 без цифр; `documents.json` отсутствует; `game/narrative/` = `.gitkeep`). Источник значений зафиксирован как открытый вопрос Q-3 (`docs/GDD_ANALYSIS.md`).
- Решения пользователя 2026-12-12: **W2.5 отложен** до утверждения значений; **порядок ROADMAP изменён на W2.7 → W2.5/W2.6**; головоломка 2 решается в **finale (04:00)** при открытом архиве, сообщение с цифрами приходит раньше как подсказка (§4.4); шкаф — **новый Interactable с кодовым замком** на существующем шкафу спальной комнаты, содержимое не выдумывается (только открытие + `puzzle_solved("radio_cipher")`).
- Документ блокера и факты готовности W2.7: `docs/W2-5-BLOCKER.md`. Код не менялся; последний зелёный CI — run 48566407961 (W2.4, 578/578).

### Added — W2.4 Головоломка 1: питание (2026-12-03)
- `game/puzzles/puzzle_base.gd` (class_name Puzzle по ARCHITECTURE §6) и `puzzle_power.gd`: part3-гейт (блекаут GDD §2.3), комбинация 4 тумблеров из `data/puzzles.json`, предусловие предохранителя = инвентарь ИЛИ открытая `workshop_panel` (W1.6) без тупика, атомарный расход `use_item`, успех → `power_state_changed(true)` + `puzzle_solved("power")` + `request_autosave`, once, состояние `{solved, switches}` с санитизацией и синхронизацией мира после загрузки.
- `game/interaction/switchboard_panel.gd` (Interactable «Электрощит»: InspectPanel-статусы до part3/после, UI в part3, MAIN_MENU-гейт) и `game/ui/switchboard_ui.gd` (layer 7: 4 тумблера, «Применить»/«Закрыть», статусы подбора без сюжета).
- `generator_room.gd`: PuzzlePower + панель щита; блекаут ламп зоны в part3 и включение по `power_state_changed(true)`; `main_breaker` (W1.4) не тронут. Переход part3→finale ожил через QuestSystem (W2.3).
- Тесты: +22 проверки (test_power.gd unit+scene) и guard, итого 578; контракты W1.4/W1.6/W1.7/W1.8/W2.3 проверены регресс-чеками.

### Verified — CI run 48566407961, W2.4 (2026-12-03)
- run 48566407961 (head `e8f979f`): build SUCCESS + Windows runtime smoke SUCCESS; TEST_SUMMARY 578/578 (555 прежних + 22 W2.4 + 1 guard); артефакт windows 39 088 744 B (id 16415216668, годен до 2027-03-10); smoke на runner windows-latest запускал сам `dist/SHIFT_03-17.exe --headless --quit-after 180` (проверка наличия EXE и кода выхода 0; без окна/рендера/ввода); съёмки W1.3–W1.8 success. Ограничение: переход «меню → gameplay» не автоматизирован — UI меню это W4.4 (PLANNED), точка входа `main.gd` сама вызывает `Game.start_new_game()`; MAIN_MENU-гейты и переход состояния покрыты headless-тестами build-job на Linux по исходникам, не по EXE. Отчёт: docs/W2-4-REPORT.md. Итерации: 48563468707 (_check.call/типы), 48565684097 (фокус _aim без re-enable input; part3 после переходов QuestSystem; санитизация/ожидания state). W2.5 не начата.

### Added — W2.3 QuestSystem (2026-12-03)
- Autoload `game/autoload/quest_system.gd`: реестр заданий `data/quests.json` (fallback DEFAULT), активное задание главы, эмиссия `objective_changed` с дословными целями GDD §2.3, оценка условий flag/puzzle/item/documents_key/radio_message/decision (И), завершение → `journal_entry_added` + `request_autosave` (только без перехода), переходы глав единолично через `Game.set_chapter` (forward-only, once, guard), сброс нового прохождения (G1), дооценка DECISION по смене состояния (G2), read-only API для W3.1/W3.5, test-only подмена данных.
- `game/data/quests.json`: 5 заданий глав; условия: beat_part1/2/3 (контракт флагов EventSystem W3.1, нецикличность), puzzle power (W2.4), decision (W3.5); цели = цитаты GDD §2.3 (тождество с HUD проверено тестом).
- Контракт сохранений: `get_state()/set_state()` = {completed, active, puzzles, radio} (JSON-примитивы, санитизация, без эмиссий при применении); владелец слота — SaveSystem W4.2.
- Интеграция аддитивно: autoload в project.godot, TestQuest + guard в test_runner.gd; новых сигналов EventBus нет; контракты W1.1–W1.8 не менялись.
- Тесты: +30 проверок (test_quest.gd unit+scene), итого 555; CI-диагностика: timeout 600 s на headless-шаге workflow + прогресс-лог QUEST_CHECK.

### Verified — CI run 48540917462, W2.3 (2026-12-03)
- run 48540917462 (head `f112c2b`): build SUCCESS + Windows runtime smoke SUCCESS; TEST_SUMMARY 555/555 (524 прежних + 30 W2.3 + 1 guard); артефакт windows 39 078 520 B; smoke: запуск EXE headless 180 кадров, код 0; съёмки W1.3–W1.8 success. Отчёт: docs/W2-3-REPORT.md. Итерации: 48523349721 (_check.call/типы), 48527205820+48537428273+48537504955 (compile-error → idle-hang: get_file_as_string, enum через preload, рекурсия _ck; добавлен timeout шага), 48539466033 (гейт DECISION + реестр в чеках 14–18), 48539920862/48540478796 (ожидания round-trip/санитизации и контракт puzzles/radio). W2.2/W2.4 не начаты.

### Added — W1.8 RadioSystem (2026-12-03)
- Autoload `game/autoload/radio_system.gd`: частоты из `data/radio.json` (148.5/121.3/87.9, старт = канон осмотра W1.4), очередь сообщений с триггерами глава/флаг, `once` + `played` в состоянии, авто-включение по `chapter_changed("part3")` однократно, проигрывание по duration (6.0 по умолчанию), эмиты `radio_message_started/finished`, `radio_frequency_changed`, `subtitle_requested`.
- `game/data/radio.json`: единственное сообщение — дословная цитата GDD §2.3 (part3, «Неизвестный», any_frequency, once, audio:""); описательные места GDD в тексты не превращаются (W3.3).
- `game/systems/radio/radio_receiver.gd`: R/T только в радиусе Examinable `radio_receiver` (его точка и дистанция; вне радиуса блокировка), Label3D-шкала «выкл»/«N кГц» + блик 0.5 c, шкала следит за состоянием (авто-включение обновляет её); E не перехватывает.
- `game/ui/subtitle_label.gd`: строка субтитров layer 3, пассивна, работает без аудиоресурсов; расширение — W3.4.
- Интеграция аддитивно: autoload в project.godot, действие `radio_tune` [T] в input_defaults, Subtitles в main.gd, RadioControl в radio_room.gd, TestRadio в test_runner.gd; контракты Game/EventBus/Interaction/Examinable/HUD/W1.5/W1.6 не менялись.
- Состояние для сохранений: `get_state()/set_state()` только JSON-примитивы (is_on, freq_index, played, auto_on_fired), санитизация мусора, round-trip проверен; в `Game.get_state()` не входит.
- Тесты: +53 функциональные headless-проверки (test_radio.gd: unit + сцена с вводом R/T/E), итого 524; съёмка: capture_radio 3 кадра + radio_report.json (ok:true), артефакт SHIFT_03-17-radio, 4 шага CI.

### Verified — CI run 48304536283, W1.8 (2026-12-03)
- run 48304536283 (head `ea1094a`): build SUCCESS + Windows runtime smoke SUCCESS; TEST_SUMMARY 524/524 (470 прежних без ослаблений + 53 W1.8 + 1 guard); radio_report.json ok:true, failed:[], missing:[]; кадры radio_off/radio_on_canon/radio_tuned подтверждают «выкл», авто-включение part3 со шкалой 148.5 кГц и субтитром канона, переключение T на 121.3 кГц; артефакт windows 39 068 312 B (~37 МБ). Отчёт: docs/W1-8-REPORT.md. Итерации: 48301632167 (bool(String)/freq-any), 48302451462 (тайминги duration/ввод parse_input_event), 48302928817 (ST1b про повтор канона), 48303413125/48304422682 (шкала при авто-включении + диагностика capture). W2.2 и далее не начаты — ожидается приёмка.

### Added — W1.7 Базовый HUD (2026-12-03)
- Модуль `game/ui/hud.gd` (CanvasLayer layer 2, пассивен): часы главы, заряд фонаря (процент + полоса + цвет низкого заряда), текущая цель (канон GDD §2.3 по главе; `objective_changed` переопределяет), строка инвентаря («Карманы пусты» / «С собой: … ×N»), строка управления; видимость по `Game.state == PLAYING` без потери данных при скрытии.
- Начальная синхронизация при создании: глава/часы из Game, заряд из группы `flashlight_system`, инвентарь из `get_items()`; обновления — сигналами `chapter_changed`, `flashlight_charge_changed`, `objective_changed`, `item_added`, `item_used`.
- Раскладка по фактическому размеру окна (нижний блок прижат к кромке, цель центрирована, пересчёт при resize).
- `game/main.gd`: Hud создаётся до InteractionPrompt/InspectPanel; служебная отладочная Label удалена.
- Тесты: +36 проверок (test_hud.gd, U1–U6 + совместимость) и guard раннера, итого 470; съёмка: 3 кадра + hud_report.json, артефакт SHIFT_03-17-hud; 4 шага CI (съёмка GL, диагностика, публикация кадров, артефакт).

### Verified — CI run #48, W1.7 (2026-12-03)
- run #48 (`612a7b5`): build + Windows runtime smoke SUCCESS; TEST_SUMMARY 470/470 (433 прежних без ослаблений + 36 W1.7 + 1 guard); hud_report.json ok:true, failed:[], missing:[]; кадры подтверждают начальное заполнение, дрейн заряда при фонаре и строку инвентаря; артефакт windows 39 051 670 B (~37 МБ). Отчёт: docs/W1-7-REPORT.md. Итерации #43–#47 описаны в отчёте. W1.8/W2.x не начаты.

### Added — W1.6 Inventory System (2026-12-03)
- Модуль `game/systems/inventory/`: InventorySystem (единый источник: add/remove/has/count/use_item/can_use/get_items, get_state/set_state с санитизацией), InventoryConfig (каталог: spare_fuse — GDD §5.1; предел 8 типов), InventoryItem, ItemPickup (предмет в мире, наследник Interactable; при ошибке добавления предмет остаётся).
- Атомарность использования: предмет расходуется только после успешного действия (interact() и use_item(id, action)); «удалён без действия» исключено.
- Интеграция W1.4 без переписывания ядра: set_item_provider(has_item)/set_item_consumer(consume_item); fallback на флаги `item:<id>` сохранён; ServicePanel — техническая демонстрация гейта предмета (не сюжетная дверь, без Door/анимаций/флагов).
- Батареи (W1.5) и документы (W1.4) в инвентаре не хранятся — по решению пользователя.
- Тесты: +85 проверок (test_inventory.gd), итого 433; съёмка: 4 кадра + inventory_report.json, артефакт SHIFT_03-17-inventory; probe headless съёмки в CI.

### Verified — CI run #41, W1.6 (2026-12-03)
- run #41 (b567e6b): build + Windows runtime smoke SUCCESS; TEST_SUMMARY 433/433; кадры подтверждают подбор/отказ/расход; артефакт windows ~37 МБ. Отчёт: docs/W1-6-REPORT.md. W1.7 не начат.

### Verified — CI run #22, W1.5 (2026-12-03)
- run #22 (`02d7c33`) → **SUCCESS**: build + Windows runtime smoke, **347/347** проверок (299 прежних + 47 W1.5 + 1 guard).
- Съёмка фонаря 6/6: луч реально осветил геометрию (mean 0.036 → 0.11, `light_ok: true`), батарея пополнила заряд (`battery_ok: true`), нулевой заряд гасит фонарь, луч в архиве. Кадры: `docs/screenshots/W1-5/engine/`.
- Артефакты: `SHIFT_03-17-windows` ~37 МБ, `SHIFT_03-17-flashlight` 0.97 МБ. Отчёт: `docs/W1-5-REPORT.md`.
- Итерация: run #21 — 332/333 (API `light_mask` → `layers`), исправлено в `02d7c33`. **W1.5 готов к приёмке; W1.6/W1.7 не начаты.**

### Added — W1.5 FlashlightSystem (2026-12-03)
- Фонарь с ограниченным зарядом (GDD §4.3, R-04): `game/systems/flashlight/flashlight_system.gd` — SpotLight3D на креплении камеры, заряд 0..100, расход по delta только в активной игре, вкл/выкл по F, сигнал `flashlight_charge_changed`, собственные `get_state()/set_state()`.
- Баланс зафиксирован в `flashlight_config.gd` (GDD §4.3 без чисел): старт 100 %, расход 0.6 %/с (~2:47), батарея +50 %, порог 20 %. GDD не изменялся.
- `battery_pickup.gd` — наследник Interactable: одноразовое мгновенное пополнение; при полном заряде не расходуется; 4 батареи в помещениях станции.
- `game/tests/test_flashlight.gd`: 47 проверок (заряд, батарея, реальная сцена: F/расход/гейты/пауза/подбор/перекрытие луча/регрессия). 299 прежних проверок сохранены.
- CI: съёмка фонаря в реальной игре с проверкой роста яркости (луч осветил геометрию), артефакт `SHIFT_03-17-flashlight`.

### Changed — W1.5 (2026-12-03)
- `game/main.gd`: подключение фонаря к креплению камеры, F в строке управления. Контракты W1.1–W1.4, `Game.get_state()`, ядро Interaction и PlayerController не изменялись.

### Accepted — W1.4 окончательно принят пользователем (2026-12-03)
- Все замечания аудита закрыты: 8 дверей с обеих сторон, архив только в 04:00, документы концовки сохраняются/восстанавливаются, повторные взаимодействия без дублей.
- CI run #20 SUCCESS (299/299), Windows Runtime Smoke exit 0; коммит исправлений `1a97a1f`, отчёт аудита `ccf495e`. **W1.4 — DONE (окончательно).**
- W1.5 не начат: подготовлена справка `docs/W1-5-PLAN.md`, выполнение — после отдельного разрешения пользователя.

### Verified — CI run #20, аудит W1.4 (2026-12-03)
- run #20 (`1a97a1f`) → **SUCCESS**: build + Windows runtime smoke, **299/299** проверок (170 + 128 аудит + 1 guard).
- Аудит `game/tests/test_interaction_audit.gd`: 8 дверей с обеих сторон (физика прохода + луч/E), архив на 23:00/00:30/02:00/03:17/04:00, 3 ключевых документа и состояние концовок («0317»), повторные взаимодействия без дублей.
- Исправлено без изменения архитектуры: проход к служебному выходу (стеллаж отнесён), идемпотентность состояний двери, однократная регистрация документа при осмотре. Отчёт: `docs/W1-4-AUDIT.md`.

### Verified — CI run #18, приёмка W1.4 (2026-12-03)
- run #18 (`c014813`) → **SUCCESS**: build (импорт + **170/170** проверок + экспорт EXE + дамп геометрии + офлайн-виды + съёмка движка + **съёмка взаимодействия**) и Windows runtime smoke (exit 0).
- 8 кадров взаимодействия из реальной игры 1280×720: `docs/screenshots/W1-4/engine/` (`interaction_report.json`: `missing: []`); подсказки, открытая дверь, запертый архив, панель осмотра, рубильник подтверждены визуально и диагностикой.
- Артефакты: `SHIFT_03-17-windows` ~37 МБ, `SHIFT_03-17-interaction` 1.3 МБ. **W1.4 → DONE.** Отчёт: `docs/W1-4-REPORT.md`.
- Итерации: run #16/#17 — 169/170 (опечатка в строке сравнения теста осмотра), исправлено в `c014813`; диагностика CI расширена до имён упавших проверок.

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
