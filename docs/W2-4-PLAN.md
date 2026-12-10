# W2.4 — Головоломка 1: восстановление питания: план этапа

Статус: PLAN → реализация в этом же проходе (поручение пользователя после приёмки W2.3).
Канон: GDD §5.1 («После отключения электричества игрок должен найти неисправный
предохранитель и заменить его. Для этого необходимо попасть в техническое помещение и
правильно включить несколько переключателей»), ROADMAP W2.4, ARCHITECTURE §6 (Puzzle base),
контракты W1.4/W1.6/W2.3 без изменений. Сквозное требование: CI + Windows EXE + smoke.

## 1. Решения по канону и механике (без выдумок)

- Источник знания комбинации: GDD не задаёт подсказку → механика подбора с обратной связью
  («Комбинация неверна.»), 4 рубильника = 16 вариантов; никаких сюжетных текстов-подсказок.
- Предохранитель: единая цепочка без дублирования и без тупика: `workshop_panel` (W1.6) остаётся
  слотом установки предохранителя (контракт: расход после успешного открытия, тесты W1.6 целы);
  предусловие головоломки «предохранитель установлен» = `InventorySystem.has_item(spare_fuse)`
  ИЛИ `workshop_panel.is_open()`. Если предмет в инвентаре на момент решения — расходуется атомарно
  через `use_item(fuse, action)` (контракт W1.6). Игрок, открывший панель в intro, не теряет шанс.
- Чёрный вход по главе: решение принимается только в `part3` (блекаут по GDD §2.3/§5.1);
  до part3 и после решения щит даёт статус через существующий InspectPanel (`inspection_requested`).
- Переключатели: новый UI `SwitchboardUI` (CanvasLayer layer 7, 4 тумблера + «Применить»/«Закрыть»);
  существующий `main_breaker` (W1.4) НЕ трогается и не дублируется (локальный рубильник света).
- События: успех → `power_state_changed(true)` + `puzzle_solved("power")` +
  `request_autosave("puzzle:power")` (база Puzzle, ARCHITECTURE §6). QuestSystem (W2.3) уже слушает
  `puzzle_solved("power")` → переход part3→finale оживает в геймплее.
- Визуальный отклик: по `power_state_changed(true)` лампы генераторной включаются (подписка зоны);
  глобальное освещение станции — W3.6, не дублируем.
- Данные: `game/data/puzzles.json` = `{"power": {"fuse": "spare_fuse", "switches": [false, true, true, false]}}`
  (параметр комбинации по ARCHITECTURE §8; сюжетной нагрузки не несёт).

## 2. Файлы

Новые: `game/puzzles/puzzle_base.gd` (class_name Puzzle: puzzle_id, get_state/set_state,
try_solve, `_announce_solved()`), `game/puzzles/puzzle_power.gd` (PuzzlePower),
`game/data/puzzles.json`, `game/interaction/switchboard_panel.gd` (Interactable «Электрощит»),
`game/ui/switchboard_ui.gd`, `game/tests/test_power.gd`.
Изменены: `game/world/zones/generator_room.gd` (создание PuzzlePower + панели щита, подписка
ламп на power_state_changed), `game/tests/test_runner.gd` (TestPower + guard).
Не изменены: service_panel.gd, switch.gd, interactable.gd, inventory/*, quest_system.gd, hud.gd,
radio_system.gd, game.gd, event_bus.gd (новых сигналов нет).

## 3. Контракты состояния

PuzzlePower.get_state() = `{"solved": bool, "switches": [bool x4]}` (JSON-примитивы);
set_state санитизирует (bool-приведения, размер массива), при `solved` однократно эмитит
`power_state_changed(true)` для синхронизации мира после загрузки (без puzzle_solved/автосейва).
SaveSystem W4.2 получит состояние головоломки отдельным полем `puzzles` (ARCHITECTURE §7).

## 4. Тесты (test_power.gd, 20 проверок + guard раннера; итого 555+21=576)

Unit: 1) реестр puzzles.json (4 тумблера, не решена); 2) до part3 решение отклоняется, эмиссий нет;
3) part3 + неверная комбинация → false, без эмиссий, предохранитель цел; 4) part3 + верная →
true, три эмиссии (puzzle_solved/power_state_changed/request_autosave), предохранитель израсходован
атомарно, item_used один; 5) повторное решение отклоняется, эмиссии не дублируются; 6) перебор 15
неверных комбинаций → false; 7) round-trip и санитизация set_state; 8) set_state solved → одна
power_state_changed(true), без puzzle_solved; 9) позиции тумблеров в состоянии; 10) нет
предохранителя и панель не открыта → false; 11) предохранитель «установлен» через open
workshop_panel → решение проходит без предмета в инвентаре (тупик исключён).
Scene: 12) intro: E по щиту → inspection-статус, SwitchboardUI не открыт; 13) part3: E по щиту →
UI открыт, игрок деактивирован; 14) неверная комбинация через UI → статус «Комбинация неверна.»,
UI открыт, глава part3; 15) открытие workshop_panel в intro расходует предохранитель (контракт
W1.6 цел); 16) верная комбинация через UI → решено: статус восстановления, глава finale (переход
QuestSystem), лампы генераторной включены, канон радио part3 не повторился; 17) после решения E по
щиту → inspection-статус, UI не переоткрывается; 18) main_breaker после решения продолжает
переключать свет (контракт W1.4 цел); 19) вне PLAYING UI не открывается (MAIN_MENU); 20) save-эмуляция:
get_state → JSON → set_state в новой игре → solved пережит, power_state_changed синхронизирован,
переход finale не дублируется. Guard: «runner: power puzzle module executed».

## 5. CI/EXE/smoke

Полный цикл без новых шагов workflow: headless-тесты (итог 576), экспорт `SHIFT_03-17-windows`,
job «Windows runtime smoke» (запуск EXE headless, 180 кадров, код 0). Съёмка кадров не добавляется
(визуальная поверхность — UI щита, проверяется функциональными сцен-тестами 13–17).

## 6. Критерии приёмки

524+30 прежних проверок не ослаблены; контракты W1.4/W1.6/W1.7/W1.8/W2.3 целы (регресс-чеки 15, 18,
16-канон); канон без выдумок; 576/576; CI build+smoke SUCCESS; EXE-артефакт и размер в отчёте;
отчёт `docs/W2-4-REPORT.md` + реестры.
