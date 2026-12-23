# W1.7 — Базовый HUD: отчёт

Статус: **готов к приёмке**. CI run **#48 SUCCESS** (build + Windows Runtime Smoke),
**470/470** проверок, реальное поведение подтверждено кадрами и отчётом съёмки.
Ветка: `arena/3d52c6a0-shift-03-17`. ТЗ: план `docs/W1-7-PLAN.md` (коммит `699db77`,
принят пользователем) + условия приёмки (часы/заряд/подсказка/цель по GDD и ARCHITECTURE,
контракты W1.1–W1.6 не меняются, 433 старых теста сохранены, U1–U6 проверены).

## 1. Реализованные компоненты

| Компонент | Файл | Назначение |
|---|---|---|
| Hud | `game/ui/hud.gd` | CanvasLayer (layer 2, ниже InteractionPrompt 5 и InspectPanel 6): часы главы, заряд фонаря с процентом/полосой/цветом низкого заряда, текущая цель (канон GDD §2.3), строка инвентаря, строка управления; видимость по `Game.state == PLAYING`; пассивен (`mouse_filter = IGNORE` на всех элементах) |
| CaptureHud | `game/tools/capture_hud.gd` + `.tscn` | Съёмка 3 кадров реальной игры (main.tscn) + `hud_report.json` (тексты HUD из API узла) |
| TestHud | `game/tests/test_hud.gd` | 36 проверок: unit (U1–U6) + реальная сцена (луч/E/подбор/расход/осмотр при видимом HUD) |

## 2. Новые и изменённые файлы

Новые: `game/ui/hud.gd`, `game/tests/test_hud.gd`, `game/tools/capture_hud.gd`,
`game/tools/capture_hud.tscn`, `docs/W1-7-PLAN.md`, `docs/W1-7-REPORT.md`,
кадры `docs/screenshots/W1-7/engine/` (публикуются CI-коммитами).

Изменённые (минимально, по плану §3):
- `game/main.gd` — `_build_ui()` создаёт `Hud` (узел «Hud») до InteractionPrompt/InspectPanel;
  служебная отладочная Label и её логика (`_hint_label`, `_refresh_hint`, `_process`, `_clock`,
  `_last_hint`, подписки chapter_changed/stance_changed) удалены: информация переехала в HUD,
  зона/поза — отладочные данные, не входят в состав HUD по ARCHITECTURE §9.
- `game/tests/test_runner.gd` — модуль TestHud после TestInventory + guard
  «runner: hud module executed».
- `game/tests/test_inventory.gd` — только гигиена `_cleanup()`: освобождение своих узлов
  (controller/flashlight/inv/player/station) и сброс `Engine.time_scale`; проверки не менялись.
  Причина: чужой фонарь оставался первым в группе `flashlight_system` для следующих модулей.
- `.github/workflows/build-windows.yml` — 4 шага HUD перед smoke: съёмка (Xvfb 1440×900×24,
  llvmpipe, pty, watchdog), диагностика (if always), публикация кадров в
  `docs/screenshots/W1-7/engine/` (commit `[skip ci]`), артефакт `SHIFT_03-17-hud` (30 дней).

Не изменялись: autoload (`Game`, `EventBus`, `InputDefaults`), `game/ui/interaction_prompt.gd`,
`game/ui/inspect_panel.gd`, ядро Interaction (луч/фокус/подсказка), `FlashlightSystem`,
`InventorySystem`, `Examinable`, зоны, PlayerController, `Game.get_state()/set_state()`,
GDD и сюжетный канон.

## 3. Архитектурные решения

- **Начальная синхронизация (условие пользователя):** `_ready()` → `_sync_initial()` читает
  актуальное состояние ДО первых сигналов: часы — `Game.chapter` + `Game.clock_for_chapter()`,
  заряд — `FlashlightSystem.charge` (группа `flashlight_system`), инвентарь —
  `InventorySystem.get_items()` (группа `inventory_system`). HUD не полагается только на будущие эмиты.
- **Приоритет цели:** `objective_changed` (будущий QuestSystem W2.3) переопределяет каноническую
  цель главы до следующего `chapter_changed`; без переопределения цель берётся из таблицы канона.
- **Канон без выдумок:** тексты целей — дословные цитаты GDD §2.3 (план §4.1), сверены
  программно с `docs/gdd/GDD_extracted.txt` (все 5 глав: дословное вхождение).
- **Строка инвентаря:** имена — `InventorySystem.get_definition().display_name`; без системы в
  дереве (unit-проверки, сигнал-источник) модель строится по аргументам `item_added`/`item_used`,
  а имена — из каталога `InventoryConfig.definition_for()` (единственное место определений W1.6).
- **Пассивность:** все элементы HUD (`HudRoot`, Label, ColorRect) — `mouse_filter = IGNORE`;
  HUD не перехватывает мышь и не влияет на InteractionPrompt/InspectPanel/фонарь/инвентарь.
- **Видимость без потери данных:** вне `PLAYING` скрывается только корневой Control; модель
  (часы/заряд/цель/инвентарь) продолжает обновляться сигналами — повторный показ актуален (U6).
- **Раскладка по окну:** нижний блок (заряд + инвентарь) прижат к фактической нижней кромке
  (`_layout()` по `get_visible_rect()`), цель центрируется по ширине; перераскладка при resize.
  Исправлено после визуальной приёмки первых кадров: при 720p фиксированные y=660…712 обрезались.
- **Статические типы:** Godot 4.7 строже gdparse — `var x := <dynamic>` даёт parse error
  («cannot infer type»), из-за чего скрипт не грузится и «зависает» сцена. Все обращения HUD к
  соседним системам типизированы явно (`InventorySystem`, `InventoryItem`, `FlashlightSystem`,
  `want: bool`); урок W1.6 (типы Image/Color) расширен правилом «типизировать вывод из групп/Node».

## 4. Покрытие требований U1–U6

| Требование | Проверки test_hud.gd | Съёмка |
|---|---|---|
| U1 начальное заполнение без сигналов | unit: initial clock/objective/charge/inventory; hud2 с предметом ДО создания (`get_items()`); scene: visible/clock/charge/objective/inventory | `hud_initial`: 23:00, 100 %, канон intro, «Карманы пусты» |
| U2 часы и цель при смене главы | clock updates on chapter change; objective follows chapter canon; part1/part2/part3/finale canon exact | — |
| U3 заряд при включённом фонаре | charge percent from signal; low charge flagged; low flag cleared; scene: drains with flashlight on; hud charge matches flashlight | `hud_drain_light`: 83 % и частичная полоса, пятно света в кадре |
| U4 objective_changed | overrides canon; chapter change restores canon | — |
| U5 предметы | item_added shows in inventory line; item_used clears line; scene: fuse picked / line shows fuse / cleared after consume | `hud_item`: «С собой: Запасной предохранитель ×1» |
| U6 скрытие/повторный показ | hidden outside PLAYING; data kept current while hidden (42 %); shown again; scene: hidden in DECISION / shown again / clock current after reshow | — |
| Совместимость | scene: interaction prompt works with hud; panel opens; examine works; hud root ignores mouse; old debug label removed | подсказка/панель/осмотр работают при видимом HUD |

## 5. Сохранение контрактов W1.1–W1.6

- Сигналы EventBus только читаются/подключаются (никаких новых эмитов из HUD).
- `Game`, `FlashlightSystem`, `InventorySystem`, Interaction-ядро, зоны и PlayerController не менялись
  (кроме гигиены `_cleanup()` в test_inventory.gd — без изменения проверок).
- 433 прежних теста исполняются без ослаблений: итог 470 = 433 + 36 (W1.7) + 1 guard.

## 6. Тесты W1.7

36 проверок `_check.call` в `game/tests/test_hud.gd` (unit 24 + сцена 12) + guard раннера.
Интеграционные проверки идут в headless-раннере Godot: реальная сцена станции, луч и E
(подбор предохранителя, открытие панели с расходом, осмотр документа), включение фонаря с
`Engine.time_scale = 4`, `enter_decision()`/`start_new_game()` для U6.

## 7. Общее количество тестов

**TEST_SUMMARY {passed: 470, failed: 0, total: 470}** = 433 (W1.1–W1.6, без ослаблений)
+ 36 (W1.7) + 1 guard раннера («runner: hud module executed»).

## 8. GitHub Actions

- Финальный прогон: **run #48** — https://github.com/tohant55-sketch/SHIFT-03-17/actions/runs/47510257957
  (head `612a7b5`): build SUCCESS (job 145643646768), Windows runtime smoke SUCCESS (job 145644634263).
- Первый полностью зелёный прогон кода W1.7: run #47 —
  https://github.com/tohant55-sketch/SHIFT-03-17/actions/runs/47509761564 (head `2120ab4`).
- Итерации: #43 (`ae4de8f`) — parse error Godot 4.7 «cannot infer type of want/def» (gdparse их не
  видит): явная типизация в `ca0e9bf`; #44 (`ca0e9bf`) — 4 логических падения (глава из сигнала,
  fallback строки инвентаря, чужой фонарь в группе): фиксы в `5484189`; #45 (`5484189`) — 1 падение
  («scene: initial charge 100»): диагностика показала, что `_unit_tests()` с `await` запускался без
  `await` и шёл вперемешку со сценой; фикс `2120ab4`; #46 (`2120ab4` с зондом) — данные причины;
  #47 — 470/470 SUCCESS; #48 (`612a7b5`) — макет нижнего блока по высоте окна, SUCCESS, пересъёмка кадров.
- Съёмки W1.3–W1.6 и дамп геометрии в run #48 без пропусков; HUD-съёмка: 3/3 кадра, `missing: []`.

## 9. Windows Runtime Smoke

Job «Windows runtime smoke» (145644634263): запуск Windows EXE headless, 180 кадров, код 0 — SUCCESS.
Артефакт `SHIFT_03-17-windows`: **39 051 670 B** (~37 МБ) — EXE со встроенным PCK.

## 10. Скриншоты и игровая проверка

Engine-кадры 1280×720 (Xvfb + llvmpipe), `docs/screenshots/W1-7/engine/` (publish-коммит `0292591`),
артефакт `SHIFT_03-17-hud` (624 627 B). `hud_report.json`: `ok: true`, `failed: []`, `missing: []`,
9 внутренних проверок съёмки — все true.

| Кадр | Подтверждение (визуально) | Данные отчёта |
|---|---|---|
| `hud_initial.png` | 23:00 слева сверху, канон intro по центру, строка управления, «Фонарь: 100 %» + полная полоса, «Карманы пусты» — всё в кадре | clock 23:00, charge 100, visible true |
| `hud_drain_light.png` | фонарь включён: пятно света на стене/полу; полоса заряда частично заполнена (виден остаток фона) | charge 83, visible true |
| `hud_item.png` | «С собой: Запасной предохранитель ×1» полностью виден; верстак с коробкой предохранителя в кадре | charge 82, inventory «С собой: …×1» |

Все три кадра просмотрены визуально: элементы HUD читаемы, не перекрывают мир критично,
не пересекаются между собой и не обрезаются кромкой окна; InteractionPrompt/InspectPanel
в кадрах съёмки не задействованы (проверены тестами сцены).

## 11. Полный SHA коммитов

- Реализация и фиксы (все проверены CI): `ae4de8f0e644a38dd1fbf3420dcd9692bbc35f0e` (модуль, тесты,
  capture, workflow), `ca0e9bf` (явная типизация — parse error Godot), `5484189` (глава из сигнала,
  fallback инвентаря, гигиена cleanup), `2120ab4` (`await _unit_tests()`), `612a7b517f0fadbcf4b3897da212540a8c5b85a1`
  (раскладка нижнего блока по высоте окна).
- Публикация кадров из CI: `614c9a9` (run #47), `0292591` (run #48, актуальные кадры отчёта).
- HEAD ветки на момент отчёта: `0292591` (+ коммит отчёта поверх).

## 12. Состояние Git

Ветка `arena/3d52c6a0-shift-03-17`; рабочий стол синхронизирован с origin
(`git rev-list --left-right --count HEAD...origin/…` = `0 0` после финального push).
CI-публикации кадров идут отдельными коммитами `[skip ci]` и подтягиваются ff-merge.

## 13. Итог

Условия приёмки W1.7 выполнены: HUD по GDD/ARCHITECTURE (часы, заряд, подсказка управления,
каноническая цель, строка инвентаря), контракты W1.1–W1.6 и 433 старых теста сохранены,
U1–U6 проверены тестами и съёмкой, CI build + Windows smoke зелёные, кадры и отчёт съёмки
подтверждают реальное поведение. **W1.8/W2.x не начинаются — ожидается приёмка.**
