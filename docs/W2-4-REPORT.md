# W2.4 — Головоломка 1: восстановление питания: отчёт

Статус: **готов к приёмке**. CI run **48566407961 SUCCESS** (build + Windows Runtime Smoke),
**578/578** проверок. Ветка `arena/3d52c6a0-shift-03-17`.
ТЗ: план `docs/W2-4-PLAN.md`; канон GDD §5.1 + §2.3 (блекаут part3); контракты W1.4/W1.6/W2.3 целы.

## 1. Реализовано

- **`game/puzzles/puzzle_base.gd`** (class_name Puzzle, ARCHITECTURE §6): puzzle_id, get_state/
  set_state, try_solve; `_announce_solved()` → `puzzle_solved(id)` + `request_autosave("puzzle:<id>")`.
- **`game/puzzles/puzzle_power.gd`** (PuzzlePower): part3-гейт (блекаут); комбинация 4 тумблеров из
  `game/data/puzzles.json`; предусловие «предохранитель установлен» = `has_item(spare_fuse)` ИЛИ
  открытая `workshop_panel` (W1.6) — единая цепочка без тупика и без дублирования; атомарный расход
  предохранителя через `use_item(fuse, action)` только при успехе; успех → `power_state_changed(true)`
  + `puzzle_solved("power")` + автосейв; QuestSystem (W2.3) по `puzzle_solved("power")` выполняет
  переход part3→finale — прогрессия глав ожила в геймплее; once; состояние
  `{solved, switches}` (JSON-примитивы, санитизация; set_state при solved синхронизирует мир одной
  `power_state_changed(true)` без puzzle_solved/автосейва).
- **`game/interaction/switchboard_panel.gd`**: Interactable «Электрощит»; до part3 и после решения —
  статус через существующий InspectPanel (`inspection_requested`); в part3 открывает SwitchboardUI;
  вне PLAYING UI не открывается.
- **`game/ui/switchboard_ui.gd`**: CanvasLayer layer 7; 4 тумблера + «Применить»/«Закрыть» + статус
  («Комбинация неверна.» / «Питание восстановлено.»); логику не дублирует (решает PuzzlePower).
- **`game/world/zones/generator_room.gd`**: создание PuzzlePower + панели щита; блекаут ламп зоны в
  part3 и включение по `power_state_changed(true)` (канон GDD §2.3 «отключается электричество»;
  глобальное освещение — W3.6). `main_breaker` (W1.4) не тронут.
- **Данные:** `game/data/puzzles.json` (параметр комбинации; сюжетной нагрузки нет).
- Новых сигналов EventBus нет; сюжетных сущностей сверх GDD нет.

## 2. Изменённые файлы

Новые: `game/puzzles/puzzle_base.gd`, `game/puzzles/puzzle_power.gd`, `game/data/puzzles.json`,
`game/interaction/switchboard_panel.gd`, `game/ui/switchboard_ui.gd`, `game/tests/test_power.gd`,
`docs/W2-4-PLAN.md`, `docs/W2-4-REPORT.md`.
Изменены: `game/world/zones/generator_room.gd`, `game/tests/test_runner.gd` (TestPower + guard),
реестры (TASKS/ARCHITECTURE/AGENT_LOG/CHANGELOG).
Не изменены: service_panel.gd, switch.gd, interactable.gd, interaction_controller.gd, inventory/*,
quest_system.gd, hud.gd, radio_system.gd, game.gd, event_bus.gd, workflow (шаги те же).

## 3. Тесты — фактическое число

**TEST_SUMMARY {passed: 578, failed: 0, total: 578}** = 555 прежних (W1.1–W2.3, без ослаблений)
+ **22 проверки W2.4** (unit 1–11: реестр, part3-гейт, комбинации/перебор 16, атомарный расход,
эмиссии, once, round-trip/санитизация, позиции тумблеров, предусловие предохранителя через панель;
scene 12–20: статус щита до part3, расход предохранителя workshop_panel, блекаут ламп + открытие UI,
MAIN_MENU-гейт, неверная комбинация, решение через UI → переход finale + лампы + канон радио
однократно, статус после решения, контракт main_breaker, save-эмуляция) + **1 guard** раннера
(«runner: power puzzle module executed»).

## 4. GitHub Actions

- Финал: **run 48566407961** — https://github.com/tohant55-sketch/SHIFT-03-17/actions/runs/48566407961
  (head **`e8f979f`** — коммит фиксов сцены; SHA уточнён 2026-12-10 по API run, ранее в отчёте был
  ошибочно указан `ed2ee58`): build SUCCESS (job 149222275694), Windows runtime smoke SUCCESS (job 149225004606);
  все съёмки W1.3–W1.8 success.
- Итерации: 48563468707 (`a3bd23d`) — `_check(...)` вместо `_check.call(...)` + `:=` на Variant RHS
  (фикс `ed2ee58`); 48565684097 (head `ed2ee58`) — 563/572: scene-`_aim` без повторного
  `set_input_enabled(true)` (фокус null), переходы QuestSystem в unit-чеках 6/10, санитизация
  строки «yes», ожидания switches после сброса (фикс текущий head).

## 5. Windows EXE и smoke

- Артефакт **`SHIFT_03-17-windows` = 39 088 744 B** (~37 МБ), EXE со встроенным PCK.
- Smoke (job 149225004606, runner `windows-latest`, 14:23:26–14:23:35Z): шаг «Download Windows
  artifact» (actions/download-artifact@v4 → `dist/`) и шаг «Boot smoke test (headless, 180 frames)»
  (pwsh): `Test-Path dist/SHIFT_03-17.exe`; `Start-Process dist/SHIFT_03-17.exe --headless
  --quit-after 180 -Wait -NoNewWindow`; `exit 1` при `ExitCode -ne 0`. Оба шага conclusion=success →
  по логике workflow EXE найден и завершился кодом 0. Единственная аннотация job — warning о
  депрекации Node.js 20 в download-artifact@v4. **Запускался именно экспортированный EXE на Windows,
  но в headless-режиме:** без окна, рендера и ввода; проверяется только загрузка без краша и чистый
  выход за 180 кадров. Сырые строки шага («EXE exit code: 0») недоступны из этой песочницы (хост
  логов вне разрешённых), поэтому вывод сделан по conclusion шагов и тексту workflow.
- **Переход «меню → gameplay» в автоматизацию НЕ входит и не проверялся** (ограничение отчёта):
  UI главного меню ещё не существует — задача **W4.4 «Главное меню + пауза» (PLANNED,
  `game/ui/main_menu/*`)**; текущая точка входа `main.tscn` → `main.gd::_ready()` сама вызывает
  `Game.start_new_game()` и строит станцию/игрока/UI. Автоматизировано на уровне состояния в
  headless-тестах **build-job (ubuntu-latest, Godot 4.7.2 CLI по исходникам проекта, не по EXE)**:
  переход `start_new_game()` MAIN_MENU→PLAYING и гейты MAIN_MENU (test_quest [29], test_power [19]).
  Ключевое поведение W2.4 — сцен-тесты 12–20 того же набора (подбор предохранителя лучом, панель
  W1.6, щит/UI, переход finale, лампы, save-эмуляция). Кадровые съёмки W1.3–W1.8 — программный GL
  на Linux в build-job: артефакты визуала, не тесты меню и не запуск EXE.
- Артефакт EXE: id 16415216668, создан 2026-12-10T14:21:24Z, годен до 2027-03-10T14:19:38Z;
  скачивание (нужна авторизация GitHub):
  https://api.github.com/repos/tohant55-sketch/SHIFT-03-17/actions/artifacts/16415216668/zip
  (проверено: HTTP 302 на хранилище); страница run со списком артефактов — ссылка выше (HTTP 200).

## 6. SHA коммитов

План `cbfa932`; реализация `6af1294`, `3fa123e`, `61535cf`, `a3bd23d877798e9a726e9fb2df18ede9e76d6243`;
фиксы `ed2ee5808278a882874902821cbe4c3498dab082` + head финального прогона (коммит фиксов сцены);
отчёт/реестры — коммит поверх (HEAD ветки).

## 7. Состояние Git

Ветка `arena/3d52c6a0-shift-03-17`, `0 0` с origin, дерево чистое; publish-коммиты CI подтянуты rebase.

## 8. Ограничения (не дефекты этапа)

- Комбинация щита подбирается перебором с обратной связью (GDD не задаёт подсказку) — решение плана §1.
- Глобальное освещение станции и прочие зоны при питании — W3.6; звуки щита/генератора — W2.8.
- Smoke не проверяет оконный режим, рендер, ввод и звук (только headless-запуск EXE, 180 кадров,
  код выхода 0); сценарий «меню → игра» не автоматизирован — меню появится в W4.4.
- Головоломки 2/3 (W2.5/W2.6), документы W2.7 — следующие задачи; журнал-UI W2.2 получит записи
  заданий из W2.3 (головоломки журнал не дублируют).
