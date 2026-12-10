# W2.7 — Документы / фотографии / аудиозаписи: отчёт

Статус: **готов к приёмке**. CI run **48650546775 SUCCESS** (build + Windows Runtime Smoke),
**603/603** проверок. Ветка `arena/3d52c6a0-shift-03-17`.
План: `docs/W2-7-PLAN.md` (принят пользователем 2026-12-12 **кроме B-6** — см. §8).

## 1. Scope: что сделано

- **Данные** (`game/data/documents.json`, `photos.json`, `recordings.json`): реестр 7 документов
  (дословные `title`/`text` принятого контента мира W1.3/W1.4), 1 фотографии (дословно, §2.3 ч.2)
  и 1 аудиозаписи архива (текст = дословные факты и цитата GDD §2.3 финальной части). Каждая запись
  несёт поле `canon` (пункт GDD и/или этап принятия текста). Поля, значения которых не утверждены,
  **отсутствуют** (`order` у записей — W2.6/Q-3), `payload` пуст (значения головоломок — W2.5/Q-3),
  `audio` пуст (озвучка — W2.8). Новых сюжетных текстов, реплик, имён, дат, цифр и кодов не добавлено.
- **`game/autoload/narrative_db.gd`** (NarrativeDB, autoload): загрузка трёх файлов, read-only API
  (`is_loaded`, `get_document(s)`, `get_documents_by_room`, `get_photo(s)`, `get_recording(s)`,
  `get_ids`, `get_payload`, `get_counts`, `get_key_document_ids`, `get_key_documents_total`),
  тест-хук `load_data_for_test(Variant)`. Прогресс не хранит.
- **`game/narrative/narrative_item.gd`** (`class_name NarrativeItem`): рантайм-обёртка записи
  (ARCHITECTURE §2) — поля/санитизация (`from_data`, `_to_bool`), `is_valid`, `is_found(game)`
  (по флагу `examined:<id>`), `to_journal_entry()` (форма `{id,title,text,key}` как у Examinable),
  `request_view(bus)` (тот же сигнал `inspection_requested`, без нового UI-слоя), `get_payload`,
  `get_field`.
- **`game/project.godot`**: autoload `NarrativeDB` добавлен **до `Game`** (ARCHITECTURE §3, пункт 2).
- **Тесты**: `game/tests/test_narrative.gd` — 24 функциональные проверки (unit + scene) и guard в
  `game/tests/test_runner.gd`.

## 2. Файлы

Новые: `game/data/documents.json`, `game/data/photos.json`, `game/data/recordings.json`,
`game/autoload/narrative_db.gd`, `game/narrative/narrative_item.gd`, `game/tests/test_narrative.gd`,
`docs/W2-7-REPORT.md`.
Изменены: `game/project.godot` (+1 строка autoload), `game/tests/test_runner.gd` (модуль + guard),
реестры (`docs/TASKS.md`, `docs/ARCHITECTURE.md`, `docs/RISKS.md`, `CHANGELOG.md`,
`docs/agents/logs/AGENT_LOG.md`).
Удалены: `game/narrative/.gitkeep` (каталог перестал быть пустым).
**Не изменены** (контракты целы): `game/autoload/game.gd`, `event_bus.gd`, `quest_system.gd`,
`radio_system.gd`, `interaction/examinable.gd`, `interactable.gd`, `interaction_controller.gd`,
`systems/inventory/*`, `ui/*`, `puzzles/*`, `world/**` (зоны и станция), `.github/workflows/*`.
Новых сигналов EventBus нет.

## 3. Тесты — фактическое число

**TEST_SUMMARY {"passed": 603, "failed": 0, "total": 603}** = 578 прежних (W1.1–W2.4, без ослаблений
и удалений) + **24 проверки W2.7** + **1 guard** раннера («runner: narrative data module executed»).

Unit (17): состав данных 7/1/1; обязательные поля и валидный `type` у каждой записи; `room` ∈ зоны
станции; ключевые записи данных = 3 и их состав; разбивка по комнатам (архив пуст); связь фото ↔
`doc_photo` и дословность описания; запись архива (room/chapter, дословная цитата §2.3, `audio == ""`,
**отсутствие `order`**); **отсутствие документа с таблицей соответствия сигналов** (блокер W2.5 не
замаскирован); `payload` пуст и не содержит выдуманных значений; `load_data_for_test` — изоляция и
восстановление с диска; `NarrativeItem` отбраковывает мусорные записи и маппит поля/payload;
санитизация `key_document` из bool/int/string/null; форма `to_journal_entry()`; `request_view` эмитит
`inspection_requested` и возвращает false без шины; **B-6: `Game.key_documents_total` не изменён этапом
(0), данные сообщают 3 key-записи только read-only**; находки регистрируются, но
`all_key_documents_found()` = false и `determine_ending("stay", …)` = "" (регресс чистой функции
W1.1 сохранён: `("stay", true) == "0317"`); round-trip состояния находок через JSON.

Scene (7): документы мира и данных совпадают **дословно** (title/text/key, 7 записей); ключевых в мире
= 3 = факт данных, при `Game.key_documents_total == 0`; осмотр `doc_logbook` → `inspection_requested` +
однократные `document_found` и `journal_entry_added` (id/title/text/key из данных) + флаг
`examined:<id>` + регистрация ключевого; повторный осмотр открывает панель без дублей (регресс W1.4);
три ключевых документа найдены в мире, `all_key_documents_found()` = false (B-6), главы двигают только
флаги — `beat_part1` → part1 (регресс W2.3); архив заперт (`d_archive.locked`), документов архива в
данных нет, запись архива не «проиграна»; питание W2.4 решается и переводит part3 → finale (регресс W2.4).

## 4. GitHub Actions

- Финал: **run 48650546775** — https://github.com/tohant55-sketch/SHIFT-03-17/actions/runs/48650546775
  (head **`9230c1c`**): **build SUCCESS** (job `149524454001`; Run headless tests, Export Windows EXE,
  Dump station geometry, все съёмки и publish-шаги success) + **Windows runtime smoke SUCCESS**
  (job `149527203525`).
- Итерации этапа (причины установлены по логам, проверки не ослаблялись):
  - run **48647689184** (head `0396bc4`) — FAILURE на шаге 8: `Parse Error: Cannot infer the type of
    "swapped" variable` (оператор `:=` при вызове метода на переменной типа `Node` → Variant RHS) →
    `Failed to load script res://tests/test_runner.gd`. Фикс `3b44fac`: `_db` типизирован через
    `preload("res://autoload/narrative_db.gd")`.
  - run **48650012452** (head `3b44fac`) — 602/603: FAIL «scene: world documents match data verbatim» —
    scene-тест консистентности поймал расхождение: в принятом тексте мира W1.3 «Имя **четвёрстого**
    стёрто» (опечатка), в данных было «четвёртого». Фикс `9230c1c`: данные приведены дословно к миру
    (принятый контент мира не правился; программная сверка всех 7 записей — 0 расхождений).

## 5. Windows EXE и smoke

- Артефакт **`SHIFT_03-17-windows` = 39 096 952 B** (id `16458356122`, создан 2026-12-10T21:24:04Z,
  годен до 2027-03-10T21:22:11Z); скачивание (нужна авторизация GitHub):
  https://api.github.com/repos/tohant55-sketch/SHIFT-03-17/actions/artifacts/16458356122/zip
- Smoke (job `149527203525`, runner `windows-latest`): «Download Windows artifact» + «Boot smoke test
  (headless, 180 frames)» — оба success. Команда шага (pwsh): `Test-Path dist/SHIFT_03-17.exe`;
  `Start-Process dist/SHIFT_03-17.exe -ArgumentList "--headless","--quit-after","180" -PassThru -Wait
  -NoNewWindow`; `exit 1` при `ExitCode -ne 0` → по логике workflow EXE найден и завершился кодом 0.
- **Границы smoke (честно):** запускался сам экспортированный EXE на Windows, но **headless** — без
  окна, рендера, ввода и звука; проверяются только загрузка без краша и чистый выход за 180 кадров.
  Переход «меню → gameplay» не автоматизирован: UI главного меню — задача W4.4 (PLANNED), точка входа
  `main.gd` сама вызывает `Game.start_new_game()`. Поведение W2.7 после экспорта подтверждают
  headless-тесты build-job (по исходникам, на том же комплекте ресурсов), а не smoke.

## 6. SHA коммитов этапа

`b11e975` (данные + NarrativeDB + NarrativeItem + autoload), `0396bc4` (тесты + раннер),
`3b44fac` (фикс типов), **`9230c1c`** (фикс дословности `doc_photo`) — head зелёного прогона;
далее publish-коммиты CI `[skip ci]`: `49dd7c0`, `3c14644`, `6d49312` (регенерация скриншотов
W1.3–W1.5 — **не результат W2.7**); отчёт и реестры — коммит поверх (HEAD ветки).

## 7. Состояние Git

Ветка `arena/3d52c6a0-shift-03-17`; после ff-only подтягивания publish-коммитов `0 0` с origin;
дерево чистое. В ходе этапа произошёл **пятый внешний откат `.git`** (HEAD `b215f35`, дерево untracked,
`build/` и `.venv` отсутствуют): восстановлен одобренной процедурой — md5-снапшот 180 файлов →
`gh api` проверка целостности origin (вершина `a9ce36b`) → `git fetch` + `git reset --mixed origin/…` →
точечный `git checkout -- build/`; итог HEAD = origin (`0 0`), статус чистый, diff снапшотов 18 `>` / 0 `<`
(возвращены только `build/`-артефакты) → рабочие файлы не пострадали. `.venv` пересоздан.

## 8. Ограничения и незавершённое

- **B-6 (не решён пользователем — намеренное ограничение этапа):** GDD §8.3 требует «найти все важные
  документы», но полный перечень канон не задаёт. Поэтому W2.7 **не применяет** ключевые записи данных к
  `Game.key_documents_total` (метода применения в NarrativeDB нет), `game.gd` не изменён, total остаётся
  `0`. Следствия (фиксируются тестами, а не замалчиваются): условие QuestSystem `documents_key` и
  секретная концовка «03:17» **остаются недостижимы**; их достижимость **не заявляется**. Пункты плана
  §3.4 и DoD §4 (заполнение total, закрытие RK-15) **не выполнены намеренно** — они фиксировали бы B-6.
  Риск **RK-15 остаётся открытым**. Для подключения достаточно одного решения по B-6 и малой правки
  (`Game._ready()` / явный вызов), данные и API уже готовы.
- **Опечатка в принятом контенте мира:** `living_block.gd` — «Имя четвёрстого стёрто» (W1.3). Данные
  W2.7 приведены к миру дословно; исправление опечатки меняет принятый текст и требует отдельного
  решения пользователя (в W2.7 не выполнялось).
- Журнал-UI (§4.1 «Открытие журнала», §4.2 «Изучить запись в журнале») — W2.2; W2.7 поставляет данные
  и форму записи `{id,title,text,key}`, которая уже эмитируется.
- Озвучка записей и шины звука — W2.8 (`audio` пусто). Аудиозаписей в данных одна (канон §2.3);
  «несколько аудиозаписей» (§5.3) и записи Ирины Волковой (§7) — контент Narrative Designer (B-4).
- Документов в архиве нет (архив — геометрия, заперт до 04:00): состав документов архива — B-5,
  таблица соответствия сигналов — B-1, цифры сообщения — B-2, код шкафа — B-3 (этапы W2.5/W2.6).
- Документы не являются предметами инвентаря (GDD §11.2 «Хранение предметов» + решение пользователя,
  зафиксированное в `InventoryConfig`); источник истины текста — мир, данные сверяются тестом.

## 9. Что требуется от пользователя

1. Приёмка W2.7 (или замечания).
2. Решение по **B-6** (полный перечень «важных документов» для §8.3) — единственное, что блокирует
   подключение `key_documents_total`, условие `documents_key` и достижимость концовки «03:17» (RK-15).
3. Решение по опечатке «четвёрстого» в принятом тексте мира (править мир или оставить).
4. Значения B-1…B-5 — для W2.5/W2.6 и контента архива.
