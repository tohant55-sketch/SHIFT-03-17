# W2.3 — QuestSystem: отчёт

Статус: **готов к приёмке**. CI run **48540917462 SUCCESS** (build + Windows Runtime Smoke),
**555/555** проверок. Ветка `arena/3d52c6a0-shift-03-17`.
ТЗ: план `docs/W2-3-PLAN.md` (правки G1–G4 и три решения пользователя приняты 2026-12-03).
Сквозное требование соблюдено: CI-экспорт Windows EXE + smoke в каждом прогоне этапа.

## 1. Реализовано

- **Autoload `game/autoload/quest_system.gd`** (между Game и RadioSystem): реестр заданий из
  `game/data/quests.json` (fallback DEFAULT при отсутствии/битом файле); активное задание главы;
  эмиссия `objective_changed` с дословными целями GDD §2.3; оценка условий (flag/puzzle/item/
  documents_key/radio_message/decision, логика И); завершение задания → `journal_entry_added`
  (категория «задача») + `request_autosave("quest:<id>")` только без перехода (G3); переход главы
  единолично через `Game.set_chapter()` (forward-only, guard `_applying`, once); сброс нового
  прохождения по `chapter_changed("intro")` с пустыми флагами + `reset_for_new_playthrough()` (G1);
  дооценка по смене `Game.state` для условия `decision` (G2); read-only API для W3.1/W3.5
  (`is_completed`, `get_completed`, `get_active_id`, `get_active_objective`, `get_quest_count`);
  test-only `load_data_for_test()`.
- **Данные `game/data/quests.json`**: 5 заданий глав; цели — дословные цитаты GDD §2.3 (тождество с
  `hud.gd::OBJECTIVES` проверено тестом); условия: `beat_part1/2/3` (контракт флагов EventSystem
  W3.1 с правилом нецикличности), `puzzle power` (W2.4), `decision` (Game W1.1 / W3.5).
- **Контракт сохранений**: `get_state()/set_state()` = `{completed:[], active:"", puzzles:[], radio:[]}`
  (JSON-примитивы; наблюдения puzzles/radio сохраняются, чтобы условия не терялись после загрузки);
  санитизация; применение без эмиссий journal/autosave/переходов + одна синхронизация цели.
- **Интеграции аддитивно**: `game/project.godot` (autoload), `game/tests/test_runner.gd`
  (TestQuest + guard). Game/EventBus/HUD/RadioSystem/Inventory/Interaction/Flashlight не менялись.
- Новых сигналов EventBus нет; новых сюжетных сущностей нет (beat-имена — механические идентификаторы).

## 2. Изменённые файлы

Новые: `game/autoload/quest_system.gd`, `game/data/quests.json`, `game/tests/test_quest.gd`,
`docs/W2-3-PLAN.md` (+правки G1–G4), `docs/W2-3-REPORT.md`.
Изменены: `game/project.godot`, `game/tests/test_runner.gd`,
`.github/workflows/build-windows.yml` (timeout 600 s на headless-шаге — защита от idle-hang),
реестры (`docs/TASKS.md`, `docs/ARCHITECTURE.md`, `docs/agents/logs/AGENT_LOG.md`, `CHANGELOG.md`).

## 3. Тесты — фактическое число

**TEST_SUMMARY {passed: 555, failed: 0, total: 555}** = 524 прежних (W1.1–W1.8, без ослаблений)
+ **30 проверок W2.3** (unit 1–24: реестр/fallback/канон/условия/once/forward-only/MAIN_MENU-гейт/
журнал/автосейв/round-trip/санитизация/_guard; scene 25–30: HUD-цель и override-контракт, part3
авто-включение радио без завершения задания, переход по puzzle power с каноном финала и однократным
каноном радио, MAIN_MENU-блокировка, save-эмуляция) + **1 guard** раннера
(«runner: quest module executed»). Прогресс-лог QUEST_CHECK в test_quest — CI-диагностика, на
семантику не влияет.

## 4. GitHub Actions

- Финал: **run 48540917462** — https://github.com/tohant55-sketch/SHIFT-03-17/actions/runs/48540917462
  (head `f112c2b`): build SUCCESS (job 149132528116), Windows runtime smoke SUCCESS (job 149134870616).
- Итерации: 48523349721 (`566b8b5`) — `_check(...)` вместо `_check.call(...)` + `:=` на Variant RHS
  (фикс `4ea65c9`); 48527205820 (`4ea65c9`) — idle-hang: compile error test_quest
  (`FileAccess.get_file_as_text` не существует в Godot 4.7) ронял скрипт раннера → движок не quit;
  фикс `6adf9d3` (get_file_as_string) + enum через preload-скрипт + timeout 600 s на шаге (`341ecd0`);
  48537504955 (`1485c24`) — рекурсия в обёртке `_ck` (фикс в том же прогоне обнаружен, исправлен
  `01543b7`); 48539466033 (`01543b7`) — 548/555: гейт reeval не пускал DECISION + синтетический
  реестр в чеках 14–18 (фикс `f98ea2a`); 48539920862 (`f98ea2a`) — 553/555: ожидания round-trip без
  учёта санитизации (фикс `47abbe8`); 48540478796 (`47abbe8`) — 554/555: чек 15 против контракта
  (puzzles/radio — массивы ключей); фикс `f112c2b` → 555/555.
- Съёмки W1.3–W1.8 в финальном прогоне: все success; новых capture-шагов этап не добавлял
  (решение пользователя: кадры W2.3 не нужны).

## 5. Windows EXE и smoke

- Артефакт `SHIFT_03-17-windows`: **39 078 520 B** (~37 МБ), EXE со встроенным PCK, без редактора Godot.
- Job «Windows runtime smoke» (149134870616): шаги Download Windows artifact + **Boot smoke test
  (headless, 180 frames) — success** (запуск EXE, код 0).
- «Меню → игра» и ключевое поведение проверены headless-сцен-тестами W2.3 (25–30) и прежних этапов
  на том же комплекте ресурсов: new game → HUD-цель канона → смены глав → радио-канон part3 →
  переход finale по puzzle → save-эмуляция; smoke подтверждает запуск самого EXE.

## 6. SHA коммитов

- План: `b6cff52`; правки плана G1–G4: `22a8a9f`.
- Реализация: `566b8b56300c304ae714b743290dd77ec451d791`.
- Фиксы: `4ea65c9`, `6adf9d3`, `341ecd0`, `1485c24`, `01543b7`, `f98ea2a`, `47abbe8`,
  `f112c2b790164f17da4b9ce417c1f5c95d78d67c` (head зелёного прогона).
- Отчёт/реестры: коммит поверх (HEAD ветки после push).

## 7. Состояние Git

Ветка `arena/3d52c6a0-shift-03-17`; publish-коммиты CI подтянуты rebase; после финального push
синхронизирована с origin; рабочее дерево чистое.

## 8. Известные ограничения (не дефекты этапа)

- Игровые переходы intro→part1→part2→part3 оживут с поставкой эмитентов: beat-флаги (W3.1),
  puzzle power (W2.4); механизм и все пути проверены сигналами в тестах (матрица плана §3.4).
- UI журнала — W2.2 (записи «задача» уже эмитятся); концовки — W3.5; SaveSystem — W4.2
  (autoload SaveSystem встанет перед QuestSystem по ARCHITECTURE §3).
- Головоломки W2.4–W2.6, документы W2.7, аудио W2.8 — следующие задачи недели 2.

## 9. Итог

Условия приёмки выполнены: механика заданий по GDD §2.3/§4.5/§10.3 и плану с правками G1–G4;
контракты W1.1–W1.8 и 524 прежних проверки не тронуты; канон без выдумок; 555/555; CI build +
Windows smoke SUCCESS; EXE 39 078 520 B запускается; отчёт и реестры обновлены.
**W2.2/W2.4 и далее не начаты — ожидается приёмка W2.3.**
