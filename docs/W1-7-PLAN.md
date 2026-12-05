# W1.7 — Базовый HUD: план реализации

Статус: **ожидает разрешения пользователя**. Код до разрешения не изменяется.
Ветка: `arena/3d52c6a0-shift-03-17`. База: принятые W1.1–W1.6 (CI run #41/#42, 433/433).

## 1. Результаты изучения

- **GDD**: §2.3 — канонические задачи глав («Начало — 23:00: необходимо проверить генератор,
  включить освещение, изучить инструкции и подготовить оборудование»; после 03:17 —
  «восстановить питание и проверить состояние генератора»); §4.5 — журнал показывает
  «текущую цель» (сам журнал — W2.2); §11.2 — модуль UI System; §10.1/10.2 — меню и настройки
  (не входят в W1.7).
- **ROADMAP**: W1.7 = «Базовый HUD: часы, заряд фонаря, подсказка, текущая цель».
- **ARCHITECTURE** (§UI, стр. 176): «HUD (часы, заряд фонаря, подсказка взаимодействия,
  текущая цель)»; стр. 97: «часы отображаются в HUD»; `game/ui/` — каталог UI-модулей.
- **Текущая реализация**: подсказка взаимодействия уже существует — `InteractionPrompt`
  (CanvasLayer, layer 5, W1.4); панель осмотра `InspectPanel` (layer 6, W1.4); в `main.gd`
  есть служебная Label (`_hint_label`) с отладочной строкой (глава/часы/зона/поза/управление).
  Сигналы для HUD уже в контрактах W1.1: `chapter_changed(chapter, clock)`,
  `flashlight_charge_changed(percent)`, `objective_changed(text)`, `item_added`/`item_used`;
  `Game.state` (enum State) и `Game.clock_for_chapter()` доступны.
- **W1.6 оставил API для HUD**: `InventorySystem.get_items()` + сигналы предметов;
  пользователь в ТЗ W1.6 отнёс «визуальный интерфейс инвентаря» к W1.7 или отдельному этапу.

Вывод по задаче: W1.7 = пассивный HUD-слой с четырьмя элементами ROADMAP/ARCHITECTURE
(часы, заряд фонаря, подсказка, текущая цель) + минимальная read-only строка инвентаря
(компактное отображение `get_items()`), без нового ввода и без временных решений,
которые придётся переделывать в W2.

## 2. Цель и ожидаемый результат

Игрок видит в игре: часы текущей главы, заряд фонаря (процент + полоса, индикация низкого
заряда), текущую цель и подсказку взаимодействия; подсказка продолжает работать через
существующий `InteractionPrompt` (не дублируется и не переписывается). HUD не перехватывает
ввод, не влияет на геймплей и контракты, скрывается вне состояния PLAYING.

## 3. Создаваемые и изменяемые файлы

Новые:
- `game/ui/hud.gd` — `Hud extends CanvasLayer` (layer 2, ниже prompt=5 и inspect=6):
  ClockLabel (часы главы), ChargeBar + ChargeLabel (процент, полоса, низкий заряд ≤
  `FlashlightConfig.LOW_CHARGE` — цвет), ObjectiveLabel (цель), InventoryLabel (строка
  предметов), ControlsLabel (строка управления, переносится из служебной Label main.gd).
  Пассивность: все Control с `mouse_filter = MOUSE_FILTER_IGNORE`, собственного ввода нет.
  API для тестов/будущих систем: `get_clock_text()`, `get_charge_percent()`,
  `get_objective_text()`, `get_inventory_text()`, `is_hud_visible()`.
- `game/tests/test_hud.gd` — unit + реальная сцена (см. §6).
- `game/tools/capture_hud.gd` + `.tscn` — 3 кадра HUD + `hud_report.json` (тексты HUD из API).
- `docs/W1-7-REPORT.md` — после реализации.

Изменяемые (минимально, перечисляется в отчёте):
- `game/main.gd`: `_build_ui()` создаёт Hud до InteractionPrompt/InspectPanel (порядок слоёв);
  удаляется служебная `_hint_label`/`_refresh_hint()`/`_process()`/`_clock` (информация
  переезжает в HUD; зона/поза — отладочные данные, не входят в состав HUD по ARCHITECTURE).
- `game/tests/test_runner.gd`: модуль TestHud + guard «hud module executed».
- `.github/workflows/build-windows.yml`: 4 шага съёмки HUD (capture → diagnostics
  `CAPTURE_HUD_LOG` → publish `docs/screenshots/W1-7/engine/` → артефакт
  `SHIFT_03-17-hud`) по образцу W1.5/W1.6.
- `docs/TASKS.md` (уточнение пути W1.7: `game/ui/hud.gd`), `docs/ARCHITECTURE.md`
  (секция HUD), `docs/agents/logs/AGENT_LOG.md`, `CHANGELOG.md` — при реализации/приёмке.

Не изменяются: autoload (Game/EventBus/InputDefaults), `InteractionPrompt`, `InspectPanel`,
Interaction-ядро, FlashlightSystem, InventorySystem, зоны, PlayerController, сюжет/GDD.

## 4. Последовательность реализации

1. `hud.gd`: подписки на `chapter_changed`, `flashlight_charge_changed`,
   `objective_changed`, `item_added`/`item_used`; видимость по `Game.state == PLAYING`
   (опрос в `_process`, дёшево); таблица целей глав — цитаты GDD §2.3 (intro, part3) и
   короткие канонические формулировки из битов §2.3 для part1/part2/finale с комментариями-
   ссылками; `objective_changed` (будущий QuestSystem W2.3) переопределяет таблицу.
2. `main.gd`: создание Hud, удаление служебной Label.
3. `test_hud.gd` + раннер (guard).
4. `capture_hud.gd/.tscn` + шаги workflow.
5. gdparse/gdlint по всем `.gd`; статический self-scan; коммит; CI; визуальная проверка кадров;
   отчёт и реестры; стоп на приёмку.

## 5. Технические риски и меры

1. **Порядок/слои UI**: HUD layer 2 создаётся до prompt (5) и inspect (6) — они остаются
   сверху; никаких правок существующих UI-модулей.
2. **Удаление служебной Label main.gd** меняет вид старых кадров — ни один тест/проверка
   съёмок W1.3–W1.6 не читает этот текст (проверено по capture-скриптам); строка управления
   сохраняется в HUD.
3. **Тексты целей**: только цитаты/формулировки GDD §2.3 с указанием источника в комментарии;
   ничего сверх канона; приоритет у `objective_changed`.
4. **Пассивность HUD**: mouse_filter IGNORE на всех Control, отсутствие `_unhandled_input`;
   тест проверяет, что E/луч/подсказка работают при видимом HUD.
5. **Часы**: источник — `chapter_changed` + `Game.clock_for_chapter`; реального таймера нет
   (ARCHITECTURE §97: переходы не по таймеру) — не добавлять.
6. **Заряд**: сигнал с дедупликацией уже эмитится FlashlightSystem; HUD только отображает;
   низкий заряд — цветовая индикация по `LOW_CHARGE` из конфига W1.5 (без новых сигналов).
7. **Headless/GL**: тексты читаются из API в тестах и в report json съёмки (не пиксельные
   проверки); кадры — визуальное подтверждение.
8. **Уроки W1.5/W1.6**: явные типы (никаких `:=` с Variant/duplicate), aim с доводкой pitch
   в сценарных проверках и съёмке, guard раннера против молчаливого пропуска модуля,
   pty/timeout в шаге съёмки CI.

## 6. Необходимые тесты (`test_hud.gd`, ~30 проверок; точное число фиксирует реализация)

Unit (Hud + эмиты шины):
1. часы после `chapter_changed` (intro → «23:00», part3 → «03:17»);
2. заряд: текст/процент после `flashlight_charge_changed` (100 → 57);
3. низкий заряд (15) — флаг/цвет низкого заряда;
4. цель по умолчанию для intro содержит канон GDD («генератор»);
5. `objective_changed` переопределяет цель;
6. `item_added` добавляет имя предмета в строку инвентаря; `item_used` убирает;
7. видимость: PLAYING — виден; MAIN_MENU/DECISION/ENDING — скрыт (через Game.state);
8. пассивность: mouse_filter IGNORE у корневых Control;
9. повторные эмиты без дублей текста (идемпотентность обновления).
Сцена (`main.tscn`):
10. HUD присутствует в main (узел «Hud»), виден в PLAYING;
11. часы «23:00» и заряд 100 % на старте;
12. включение фонаря + time_scale → процент заряда падает в тексте;
13. подбор предохранителя (луч + E, aim с pitch) → строка инвентаря содержит
    «Запасной предохранитель»;
14. подсказка взаимодействия работает при видимом HUD (aim на панель/предмет, prompt shown);
15. E выполняет действие при видимом HUD (панель открывается с расходом предохранителя);
16. служебная Label main.gd отсутствует (узел не находится).
Ожидаемый итог: **433 + N + 1 guard** (N — число проверок модуля).

## 7. Критерии приёмки

- HUD отображает часы, заряд (с индикацией низкого), цель, подсказку (через существующий
  InteractionPrompt) и строку инвентаря; вне PLAYING скрыт; ввод не перехватывает.
- Все 433 прежних проверки сохранены и зеленые; новые исполняются Godot (headless + сцена).
- Контракты W1.1–W1.6 не изменены (EventBus/Game/Interaction/Flashlight/Inventory/UI-модули).
- CI: build + Windows Runtime Smoke SUCCESS; импорт Godot 4.7.2 без ошибок; тесты не
  завершаются ложно (guard раннера).
- Скриншоты: 3 кадра HUD (старт; фонарь включён/заряд падает; предмет в инвентаре) +
  `hud_report.json` с текстами HUD; артефакт `SHIFT_03-17-hud`.
- Отчёт `docs/W1-7-REPORT.md` (13 пунктов по образцу W1.6), обновлённые TASKS/AGENT_LOG/
  CHANGELOG; полный SHA и ссылка CI; синхронизация с origin 0/0.
- Останов после отчёта; W2.x не начинаются.

## 8. Требования к Windows-сборке и CI

- Полный пайплайн `.github/workflows/build-windows.yml` без изменений существующих шагов;
  новые шаги съёмки HUD — после шагов W1.6, до smoke: Xvfb 1440x900x24 + llvmpipe,
  1280×720, timeout 8 мин, pty (`script -q`) и `timeout 300` по образцу W1.6; диагностика
  `CAPTURE_HUD_LOG`; publish в `docs/screenshots/W1-7/engine/` (commit `[skip ci]`);
  артефакт `SHIFT_03-17-hud`.
- Windows EXE собирается и запускается в smoke (180 кадров, exit 0).
- gdparse/gdlint по всем `.gd`; YAML валиден.
