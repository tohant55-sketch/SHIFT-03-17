# W2.7 — Документы/фотографии/аудиозаписи: план этапа

Дата: 2026-12-12. Ветка `arena/3d52c6a0-shift-03-17`, HEAD `e107261` (docs), дерево чистое, `0 0` с origin.
Порядок изменён решением пользователя 2026-12-12: **W2.7 выполняется до W2.5/W2.6**
(`docs/W2-5-BLOCKER.md`). Последний зелёный CI: run 48566407961 (W2.4, 578/578).

## 0. Процедура

Read-only аудит канона и контрактов → план → реализация → `gdparse`/`gdlint` → отдельные коммиты
только файлов W2.7 → push → полный GitHub Actions (build + Windows EXE + runtime smoke) → сверка
тестов/артефакта/smoke → отчёт `docs/W2-7-REPORT.md` + реестры → стоп на приёмку (W2.5/W2.6/W2.8 не начинать).

## 1. Точные требования GDD (дословные цитаты)

- §3.2 п.3 (166–169): «Архив — Небольшое помещение с документами, фотографиями и записями
  сотрудников. Здесь раскрывается основная часть истории.»
- §2.3 Часть 2 (110–116): «Игрок обнаруживает старые документы и фотографии сотрудников, работавших
  на станции в 2016 году. В документах обнаруживаются противоречия. Один из сотрудников утверждает,
  что в последнюю ночь на станции находились четыре человека, хотя официально числились только трое.»
- §2.3 Финальная часть (129–141): «Игрок получает доступ к закрытому архиву. Там обнаруживается
  запись последнего разговора сотрудников перед аварией. Выясняется, что один из работников станции
  обнаружил неизвестный источник радиосигнала. После этого он начал утверждать, что слышит собственный
  голос из радиоприёмника. В конце записи звучит фраза: «Если он снова выйдет на связь, не отвечайте».»
- §4.5 (228–235): журнал отображает «Полученные радиосообщения · Найденные документы · Выполненные
  задачи · Важные сюжетные сведения».
- §7 (297–300): «Ирина Волкова — Бывший сотрудник станции. Оставила несколько документов и
  аудиозаписей, которые помогают разобраться в произошедшем.»
- §8.3 (320–326): «Для её получения необходимо найти все важные документы и восстановить полную
  историю аварии.»
- §10.3 (390–396): «Сохраняются: … Найденные документы …»

## 2. Что есть сейчас (факты, проверено 2026-12-12)

- Механизм находки работает (W1.4/W2.3): `Examinable._perform` → `inspection_requested` +
  однократно `Game.register_key_document(doc_id)` (при `key_document`), `Game.set_flag("examined:<id>")`,
  `EventBus.document_found(id)`, `EventBus.journal_entry_added({id,title,text,key})`;
  `QuestSystem._on_doc` → `_reevaluate`, условие `documents_key` → `Game.all_key_documents_found()`.
- В мире 7 документов (`doc_duty_board` corridor, `doc_genset` generator, `doc_locker_note` living*,
  `doc_photo` living*, `doc_radio_scale` radio, `doc_logbook` radio*, `doc_map` radio; * = key) —
  тексты приняты на этапах W1.3/W1.4.
- Данных нет: `documents.json`, `photos.json`, `recordings.json` отсутствуют; `game/narrative/` = `.gitkeep`.
- `game/autoload/game.gd:33–38`: `key_documents_total = 0` + комментарий «NarrativeDB заполнит
  key_documents_total при загрузке данных (W2.7)» → `all_key_documents_found()` всегда false,
  секретная концовка «03:17» недостижима (риск RK-15).
- Архив: `archive_annex.gd` — геометрия; `d_archive` `locked: true`, `unlock_clock = "04:00"` (finale).

## 3. Объём W2.7 (и чего этап НЕ делает)

**Делает:**
1. Данные `game/data/documents.json` — реестр 7 существующих документов: дословные `title`/`text` из
   мира (контент W1.3/W1.4, принят), `node_id`, `room` (zone id `station_layout`), `key_document`,
   `canon` (источник: этап/GDD), `payload` (структурная заготовка, пусто).
2. `game/data/photos.json` — фотография смены (`crew_photo`/`doc_photo`) дословно из мира; canon §2.3 ч.2.
3. `game/data/recordings.json` — запись последнего разговора в архиве: текст = только дословные
   цитаты/факты GDD §2.3 (включая финальную фразу), `room: archive`, `chapter: finale`, `audio: ""`
   (озвучка — W2.8), **без поля `order`** (последовательность записей — W2.6, значения не утверждены, Q-3).
4. `game/autoload/narrative_db.gd` (NarrativeDB, autoload по ARCHITECTURE §3 — до Game): загрузка трёх
   файлов, read-only API (`get_document`, `get_documents`, `get_documents_by_room`, `get_photo`,
   `get_photos`, `get_recording`, `get_recordings`, `get_payload`, `get_key_documents_total`,
   `get_ids`, `apply_key_total(game)`), тест-хук `load_data_for_test(Variant)`.
5. `game/narrative/narrative_item.gd` — рантайм-обёртка записи (ARCHITECTURE §2 «narrative/ —
   рантайм-обёртки документов/фото/аудиозаписей»): тип/id/заголовок/текст/комната/key/canon/payload,
   `is_found(game)`, `to_journal_entry()`, `request_view(bus)`, `get_payload(key, default)`.
6. `game/autoload/game.gd`: `_ready()` заполняет `key_documents_total` из NarrativeDB (right-most
   минимальная правка, уже предусмотрена комментарием) → RK-15 закрывается, `documents_key` и концовка
   «03:17» становятся достижимы. `project.godot`: autoload NarrativeDB перед Game.
7. Тесты `game/tests/test_narrative.gd` (функциональные headless) + модуль в раннере с guard.

**НЕ делает (границы):**
- Не выдумывает сюжет/тексты/реплики/цифры: документ с таблицей соответствия сигналов (W2.5) и
  порядок аудиозаписей (W2.6) НЕ создаются — значения не утверждены (Q-3, `docs/W2-5-BLOCKER.md`).
  Отсутствие фиксируется тестом-регрессом (в данных нет `doc_signal_table`, у записей нет `order`).
- Не реализует UI журнала (W2.2), AudioSystem/озвучку (W2.8), EndingSystem (W3.5), EventSystem (W3.1),
  головоломки W2.5/W2.6; не меняет Examinable/InteractionController/Inventory/QuestSystem/RadioSystem/
  PuzzlePower/HUD и не добавляет сигналы EventBus.
- Не переносит тексты из зон в рантайм (зоны не меняются): источником истины текста остаётся мир,
  а данные сверяются с ним тестом консистентности (защита от расхождения канона).

## 4. Схемы данных (проверяемые, без ложных игровых значений)

```jsonc
// documents.json
{"documents": [{
  "id": "doc_logbook",          // = Examinable.document_id
  "node_id": "logbook",         // = Examinable.interactable_id (узел в мире)
  "type": "document",           // document | photo
  "title": "Журнал наблюдений", // дословно из мира
  "text": "…",                  // дословно из мира
  "room": "radio",              // zone id (station_layout: exterior/corridor/radio/generator/living/archive)
  "key_document": true,         // = Examinable.key_document
  "canon": "W1.4 (мир), GDD §4.5",
  "payload": {}                 // структурные данные для будущих головоломок (W2.5) — пусто
}]}
// photos.json
{"photos": [{"id": "photo_crew_shift", "document_id": "doc_photo", "node_id": "crew_photo",
  "title": "Фотография смены", "description": "…дословно…", "room": "living",
  "canon": "GDD §2.3 ч.2 (фотографии сотрудников 2016)"}]}
// recordings.json
{"recordings": [{"id": "rec_archive_last_call", "room": "archive", "chapter": "finale",
  "title": "Запись последнего разговора", "text": "…только дословные цитаты/факты GDD §2.3…",
  "audio": "", "canon": "GDD §2.3 финальная часть"}]}
```

## 5. Совместимость и состояние (SaveSystem W4.2)

- Контракты W1.1–W2.4 не меняются; NarrativeDB — read-only источник данных, состояние находок живёт
  в `Game` (`found_key_documents`, `key_documents_total`, `story_flags["examined:<doc_id>"]`) и уже
  сериализуется `Game.get_state()/set_state()` (JSON-примитивы) → §10.3 «Найденные документы».
- NarrativeDB не хранит прогресс → `get_state/set_state` не нужны; `load_data_for_test` для изоляции.
- Порядок autoload: EventBus, InputDefaults, **NarrativeDB**, Game, QuestSystem, RadioSystem
  (NarrativeDB до Game, чтобы `_ready()` Game взял total; ARCHITECTURE §3 будет дополнен фактическим порядком).

## 6. Тесты (`game/tests/test_narrative.gd`, функциональные headless)

Unit (данные/API): загрузка 3 файлов и состав; уникальность id; обязательные поля; дословность
канонической цитаты финальной записи; отсутствие `order` у записей и отсутствие `doc_signal_table`
(честная фиксация Q-3); `get_documents_by_room`; `get_payload` (пусто/дефолт); `get_key_documents_total == 3`;
`apply_key_total` → `all_key_documents_found()` false→true; `load_data_for_test` изоляция/восстановление;
`NarrativeItem` (`is_found`, `to_journal_entry`, `request_view`); сериализация Game round-trip
(`found_key_documents`, `key_documents_total`, JSON-примитивы); `determine_ending("stay", true) == "0317"`.
Scene (реальный мир): дословное совпадение title/text/key всех 7 документов между данными и Examinable;
число key-документов в мире == 3; осмотр ключевого документа → однократные `document_found` +
`journal_entry_added` (id/title/text/key из данных) + `Game.has_flag("examined:<id>")`; повторный осмотр
без дублей; после сбора 3 ключевых в сцене `all_key_documents_found() == true`; архив заперт до finale
(регресс W1.3/W2.3) и в архиве пока нет документов (геометрия готова к контенту Narrative Designer);
регресс W2.4: `puzzle_solved("power")` → переход part3→finale не изменился; регресс W1.8: канон part3
радио однократен. Cleanup: восстановление `key_documents_total`/`found_key_documents`/главы,
освобождение узлов, `Engine.time_scale = 1.0`.

## 7. Критерии приёмки (DoD)

1. `gdparse`/`gdlint` чистые; 578 прежних проверок без ослаблений + новые W2.7 + guard.
2. CI: build (headless-тесты, экспорт EXE, съёмки) + Windows runtime smoke — success.
3. `Game.key_documents_total > 0` из данных → `documents_key` и концовка «03:17» достижимы (RK-15 закрыт).
4. Никаких выдуманных сюжетных значений: таблица шифра/порядок записей отсутствуют и это зафиксировано.
5. Отчёт `docs/W2-7-REPORT.md` + реестры (TASKS W2.7 DONE, ARCHITECTURE NarrativeDB/narrative/,
   CHANGELOG, AGENT_LOG, RISKS RK-15).

## 8. Риски

- Расхождение текст-данные → тест консистентности (scene) ловит на каждом прогоне CI.
- Total=3 ломает существующие тесты → тесты сами выставляют total (проверено: test_quest [21]=1,
  test_interaction_audit=3→0, test_runner=3); TestNarrative в cleanup возвращает прежнее значение.
- autoload-перестановка → NarrativeDB не имеет зависимостей в `_ready()` (только чтение JSON),
  Game читает его через `get_node_or_null` (unit-тесты без autoload не ломаются).
