# SHIFT 03:17 — Реестр задач

Документ агента: **Game Director** + **Documentation Manager**
Статусы: `PLANNED` · `IN_PROGRESS` · `REVIEW` · `FAILED` · `DONE` (DONE — только после подтверждённой проверки).

## Сводка

| Фаза | Задач | DONE | PLANNED | REVIEW |
|---|---|---|---|---|
| Подготовка (P) | 12 | 12 | 0 | 0 |
| Фундамент (T0) | 4 | 3 | 1 | 0 |
| Неделя 1 (W1) | 7 | 7 | 0 | 0 |
| Неделя 2 (W2) | 8 | 4 | 4 | 0 |
| Неделя 3 (W3) | 6 | 1 | 5 | 0 |
| Неделя 4 (W4) | 7 | 0 | 7 | 0 |
| **Итого** | **44** | **27** | **17** | **0** |

> REVIEW = код написан и прошёл объективное ревью (gdparse/gdlint), ожидается подтверждение прогоном CI.
> DONE ставится только после подтверждённой проверки (CI-тесты/экспорт или локальный прогон).

---

## Фаза P — Подготовка (текущий этап)

| ID | Задача | Агент | Файлы | Критерии готовности (DoD) | Проверка | Статус |
|---|---|---|---|---|---|---|
| P.1 | Изучить весь GDD | Director/Narrative | `docs/gdd/*`, `docs/GDD_ANALYSIS.md` | Все 24 стр. извлечены, канон зафиксирован | pypdf: 24 стр., 17407 симв.; анализ готов | **DONE** |
| P.2 | Аудит окружения и инструментов | DevOps/Architect | `docs/ENVIRONMENT.md` | Все инструменты проверены фактически | Команды/коды ответа зафиксированы | **DONE** |
| P.3 | Проверить Godot 4 и Windows-сборку | DevOps | `docs/ENVIRONMENT.md` §4–5 | Доступность определена, альтернатива предложена | Бинарники BLOCKED, исходники OK, CI-путь OK | **DONE** |
| P.4 | Проверить GitHub и репозиторий | DevOps | `docs/ENVIRONMENT.md` §2 | Auth/права/Actions подтверждены | auth OK, public, admin/push, runs API 200 | **DONE** |
| P.5 | Модель организации агентов в Arena | Director | `docs/AGENTS.md` §0–1 | Способ оркестрации описан честно | Последовательные ролевые проходы | **DONE** |
| P.6 | Инструкции 14 агентов | Director | `docs/AGENTS.md` §3 | Роли/инструкции/ограничения/DoD у всех 14 | 14 карточек готовы | **DONE** |
| P.7 | Архитектурный план | Architect | `docs/ARCHITECTURE.md` | Модули/сигналы/сцены/сохранения определены | План готов | **DONE** |
| P.8 | Структура папок + каркас проекта | Architect/Lead | `game/**`, `.gitignore`, `game/project.godot` | Каталог-скелет создан, проект-каркас валиден | `find` подтвердил дерево | **DONE** |
| P.9 | План задач на 4 недели | Director | `docs/ROADMAP.md`, `docs/TASKS.md` | T0+W1–W4 с зависимостями и вехами | План готов | **DONE** |
| P.10 | Реестр технических рисков | Architect/Performance | `docs/RISKS.md` | Риски + митигации + владельцы | Реестр готов | **DONE** |
| P.11 | Политика ассетов и лицензий | Environment/Audio | `docs/ASSETS_AND_LICENSES.md` | Источники/лицензии/egress-обход определены | Политика готова | **DONE** |
| P.12 | Отчёт о подготовке | Director/Docs | `docs/PREP_REPORT.md` | Все 10 разделов отчёта присутствуют | Отчёт готов | **DONE** |

---

## Фаза T0 — Фундамент и тулчейн (ожидает решения пользователя по T0.1)

| ID | Задача | Агент | Файлы | DoD | Проверка | Статус |
|---|---|---|---|---|---|---|
| T0.1 | Согласовать стратегию Windows-сборки | Director/DevOps | `docs/ENVIRONMENT.md` | Выбран путь (CI/бинарники/egress) | пользователь выбрал CI + процедурные/TTS | **DONE** |
| T0.2 | Локальный headless-рантайм Godot 4.7.2 (опционально) | DevOps/Lead | `.cache/godot-src`, `.venv` | Godot запускается `--headless`, импортирует проект | отложено: валидация в CI; нужен бутстрап pkg-config | PLANNED |
| T0.3 | Каркас CI сборки Windows | DevOps | `.github/workflows/build-windows.yml`, `game/export_presets.cfg` | CI собирает валидный EXE (smoke) | CI run #1 SUCCESS: EXE 37 МБ экспортирован, артефакт загружен | **DONE** |
| T0.4 | Тулинг качества + тест-раннер | Reviewer/QA | `.venv`, `game/tests/test_runner.gd` | gdlint/gdparse работают, тест-раннер запускается | gdparse/gdlint OK; CI headless-тесты exit 0 (run #1) | **DONE** |

## Неделя 1 — Основа

| ID | Задача | Агент | Файлы | DoD | Проверка | Статус |
|---|---|---|---|---|---|---|
| W1.1 | Каркас проекта: autoload/EventBus/input/Game | Lead | `game/autoload/*`, `game/main.*`, `game/project.godot` | Проект парсится, сигналы работают, headless-тест каркаса зелёный | CI run #1: импорт + headless-тесты SUCCESS (17 проверок) | **DONE** |
| W1.2 | PlayerController (ходьба/бег/присед, камера) | Gameplay | `game/player/*`, `game/main.*`, `game/tests/*` | Все режимы движения работают, тест ввода | CI run #3 SUCCESS: 42 теста exit 0, экспорт EXE, Windows smoke exit 0 | **DONE** |
| W1.3 | Блокаут локации: 5 зон + двери | Environment | `game/world/**`, `game/main.gd`, `game/tests/*`, `game/tools/capture_views.gd` | Все зоны доступны, коллизии корректны | CI run #15 (`6d9cb3e`): 97/97 проверок, EXE + Windows smoke; 7 кадров движка 1280×720 | DONE |
| W1.4 | InteractionSystem + Interactable | Gameplay | `game/interaction/*`, `game/ui/*`, `game/tests/test_interaction.gd` | Наведение/подсказка/E/двери/осмотр/блокировки работают | CI run #18 (`c014813`): 170/170 + аудит run #20 (`1a97a1f`): **299/299**, EXE + Windows smoke; 8 кадров; **окончательная приёмка пользователем 2026-12-03** (`docs/W1-4-AUDIT.md`) | **DONE** |
| W1.5 | FlashlightSystem (заряд/батареи) | Gameplay | `game/systems/flashlight/*`, `game/tests/test_flashlight.gd` | Заряд расходуется/пополняется, тест | CI run #22 (`02d7c33`): **347/347**, EXE + Windows smoke; луч осветил геометрию (light_ok), батарея (battery_ok); баланс в flashlight_config.gd; отчёт `docs/W1-5-REPORT.md` | **DONE** |
| W1.6 | InventorySystem | Gameplay | `game/systems/inventory/*`, `game/tests/test_inventory.gd` | Предметы добавляются/используются, тест | CI run #41: **433/433**, EXE + smoke; подбор/гейт/расход подтверждены кадрами; отчёт `docs/W1-6-REPORT.md` | **DONE** |
| W1.7 | Базовый HUD | UI | `game/ui/hud.gd` | Часы/заряд/подсказка/цель отображаются | CI run #48: **470/470**, EXE + smoke; 3 кадра HUD + hud_report.json (ok:true); канон целей — цитаты GDD §2.3; U1–U6 проверены; отчёт `docs/W1-7-REPORT.md` | **DONE** |

## Неделя 2 — Механики

| ID | Задача | Агент | Файлы | DoD | Проверка | Статус |
|---|---|---|---|---|---|---|
| W2.1 | RadioSystem (этап W1.8) | Gameplay/Narrative | `game/autoload/radio_system.gd`, `game/data/radio.json`, `game/systems/radio/radio_receiver.gd`, `game/ui/subtitle_label.gd` | Частоты/очередь/авто-вкл/субтитры | CI run 48304536283: **524/524**, build+smoke SUCCESS; EXE 39 068 312 B; R/T в радиусе Examinable, шкала+блик, канон part3 once, субтитры без аудио, get_state/set_state JSON; 53 проверки + 3 кадра radio_report ok:true; отчёт `docs/W1-8-REPORT.md` | **DONE** |
| W2.2 | Журнал наблюдений | UI/Quest | `game/ui/journal/*` | Авто-запись всех категорий, текущая цель | — | PLANNED |
| W2.3 | QuestSystem | Gameplay | `game/autoload/quest_system.gd`, `game/data/quests.json` | Задания/переходы глав работают | CI run 48540917462: **555/555**, build+smoke SUCCESS; EXE 39 078 520 B; канон целей GDD §2.3, условия flag/puzzle/item/documents_key/radio_message/decision, переходы единолично, журнал+автосейв (G3), сброс нового прохождения (G1), DECISION-наблюдение (G2), get_state/set_state; 30 проверок + guard; отчёт `docs/W2-3-REPORT.md` | **DONE** |
| W2.4 | Головоломка 1: питание | Gameplay | `game/puzzles/puzzle_power.gd`, `game/puzzles/puzzle_base.gd`, `game/ui/switchboard_ui.gd` | Предохранитель+переключатели → питание вкл | CI run 48566407961: **578/578**, build+smoke SUCCESS; EXE 39 088 744 B; part3-гейт, атомарный расход fuse (контракт W1.6), puzzle_solved/power_state_changed/автосейв, переход part3→finale через QuestSystem, блекаут ламп; 22 проверки + guard; отчёт `docs/W2-4-REPORT.md` | **DONE** |
| W2.5 | Головоломка 2: радиошифр | Gameplay | `game/puzzles/puzzle_radio_cipher.gd` | Таблица→код шкафа, валидация | **DEFERRED 2026-12-12:** канон GDD §5.2 не задаёт цифры сообщения/таблицу/код шкафа (GDD_ANALYSIS Q-3), W2.7 не реализован → перенесён за W2.7 решением пользователя; решения: глава finale (04:00), новый Interactable с кодовым замком на шкафу спальной комнаты, содержимое шкафа не выдумывать. Блокер и детали: `docs/W2-5-BLOCKER.md` | **BLOCKED** |
| W2.6 | Головоломка 3: записи | Gameplay | `game/puzzles/puzzle_recording.gd` | Правильная последовательность → доступ | — | PLANNED |
| W2.7 | Документы/фото/аудиозаписи | Narrative | `game/narrative/narrative_item.gd`, `game/autoload/narrative_db.gd`, `game/data/{documents,photos,recordings}.json` | Находки/просмотр/журнал работают | CI run 48650546775: **603/603**, build+smoke SUCCESS; EXE 39 096 952 B; 24 проверки + guard; реестр 7 документов (дословно из мира W1.3/W1.4) + фото + запись архива (канон §2.3), NarrativeDB read-only autoload, NarrativeItem; дословная консистентность «мир ↔ данные» под тестом. **Ограничение B-6:** `Game.key_documents_total` намеренно не задан (полный перечень «важных документов» §8.3 канон не задаёт) → `documents_key` и концовка «03:17» недостижимы, RK-15 открыт; журнал-UI — W2.2, озвучка — W2.8. Отчёт `docs/W2-7-REPORT.md` | **DONE** |
| W2.8 | AudioSystem + ambient/SFX | Audio | `game/autoload/audio_system.gd`, `game/assets/audio/*` | Все звуки GDD §9.2, шины/громкости | — | PLANNED |

## Неделя 3 — Сюжет и атмосфера

| ID | Задача | Агент | Файлы | DoD | Проверка | Статус |
|---|---|---|---|---|---|---|
| W3.1 | EventSystem (таймлайн/флаги) | Narrative/Gameplay | `game/systems/events/event_system.gd` (сцен-локальный, не autoload), `game/data/story.json`, `game/main.gd`, `game/autoload/radio_system.gd`, `game/puzzles/puzzle_power.gd`, `game/interaction/switchboard_panel.gd`, `game/world/zones/generator_room.gd` | Все вехи 23:00→04:00 достижимы | CI run 50498814356: **694/694**, build+smoke SUCCESS; EXE 109 829 112 B, SHA-256 741cd547…6024, embed_pck=true; артефакт ZIP 39 120 890 B (id 17313804366); **STORY_PROBE ok:true** — story.json в PCK читается из файла (fallback_used:false), 3 бита, schema 1, missing_required:[], sequence r_part3_maxim/blackout_part3, quests 5/5 совместимы, реплика загружена. 91 новая проверка (84 в двух модулях событий + 2 guard + 3 test_power + 2 test_radio); пять фаз 23:00→00:30→02:00→03:17→04:00 пройдены реальными действиями (луч+E, R/T, инвентарь, UI щита) двумя маршрутами подряд; блекаут только после естественного завершения реплики и один раз; двойная защита головоломки; F16 (сброс приёмника новой игрой) закрыт; `genset_plate` перенесён на южную грань (был недостижим). **B-6 не решён:** `Game.key_documents_total` не задан → `documents_key` и концовка «03:17» недостижимы, RK-15 открыт; F10 (решение/концовки) — W3.5/W4.4. Отчёт `docs/W3-1-REPORT.md` | **DONE** |
| W3.2 | EnemyDirector (заскриптованные появления) | Gameplay/Narrative | `game/enemy/{enemy_director,presence_figure,computer_screen}.gd`, `game/data/enemy_events.json`, `game/main.gd` (`_setup_enemy`, сброс, `--enemy-probe`), `game/world/zones/radio_room.gd` (1 строка группы экрана, D-4), `game/tests/{enemy_test_base,test_enemy,test_enemy_scenes}.gd`, `game/tools/capture_enemy.*`, `.github/workflows/build-windows.yml` | Все появления срабатывают по триггерам | **План подготовлен 2026-12-19:** `docs/W3-2-PLAN.md` (983 стр., 18 разделов: архитектура, схема данных без fallback, FSM, каталог 6 проявлений GDD §6.2 + 2 производных, presence вместо ИИ, notice/потеря цели/возврат, пауза-перезапуск-сохранения, защита 694 проверок W3.1, ENEMY_PROBE и волна скриншотов в CI, матрица EN-D/EN-S/EN-I/EN-P ≈51 новая проверка, DoD, риски R-W32-1…10, решения D-1…D-12). **Редакция 2 (2026-12-19): решения пользователя внесены** — D-3 `escalation_plus_flee` (эскалация близости + давление «между игроком и целью», `placement: "intercept"` к `d_archive`, §7.5), B-7 `time_0317` (на экране строка «03:17»), B-8 `corridor_end` (финал — конец коридора), D-7 `six_plus_two_and_shots` (8 событий + волна `capture_enemy`, 4 кадра); матрица расширена (EN-S15, EN-I18, EN-I19; ≈54 новые проверки, ориентировочно 748), добавлен риск R-W32-11. B-9 (интенсивность) открыт — действуют значения по умолчанию. **2026-12-22** Исправлены монитор, тесты проявлений и освобождение NarrativeItem. Godot 4.7.2, 757/757, экспорт Windows x64 успешен. Остались проверка на Windows и визуальная приёмка четырёх кадров. | REVIEW |
| W3.3 | Радиопередачи + TTS-голоса | Narrative/Audio | `game/data/radio.json`, `game/assets/audio/voices/*` | Сюжетные+подсказки, 4 голоса | — | PLANNED |
| W3.4 | DialogueSystem + субтитры | UI/Narrative | `game/systems/dialogue/*`, `game/ui/subtitles/*` | Диалоги/субтитры, размер из настроек | — | PLANNED |
| W3.5 | EndingSystem + экран концовок | Narrative/UI | `game/autoload/game.gd`, `game/ui/endings/*`, `game/data/endings.json` | 3 концовки достижимы, секретная по документам | — | PLANNED |
| W3.6 | Атмосфера/освещение | Environment | `game/world/*` | Лампы/дождь/туман/тьма по GDD §9.1 | — | PLANNED |

## Неделя 4 — Тестирование и выпуск

| ID | Задача | Агент | Файлы | DoD | Проверка | Статус |
|---|---|---|---|---|---|---|
| W4.1 | Полное тестирование (GDD §14) | QA | `tests/*`, `docs/QA_REPORT.md` | Все чек-листы пройдены | — | PLANNED |
| W4.2 | SaveSystem (авто/загрузка/целостность) | Lead/Security | `game/autoload/save_system.gd` | Round-trip всех состояний, безопасность | — | PLANNED |
| W4.3 | Оптимизация (FPS/память/свет) | Performance | `game/world/*`, рендер-пресеты | Целевой FPS стабилен, нет утечек | — | PLANNED |
| W4.4 | Главное меню + пауза | UI | `game/ui/main_menu/*`, `game/ui/pause/*` | Все пункты GDD §10.1 работают | — | PLANNED |
| W4.5 | Настройки (все пункты GDD §10.2) | UI/Lead | `game/ui/settings/*`, `game/autoload/settings_system.gd` | Все настройки применяются, ребинд | — | PLANNED |
| W4.6 | Windows-сборка (CI) + smoke | DevOps | `.github/workflows/*`, `game/export/*` | Валидный EXE, запуск без редактора | — | PLANNED |
| W4.7 | Финальная регрессия + приёмка (GDD §15) | QA/Director | `docs/QA_REPORT.md`, `docs/RELEASE_NOTES.md` | 10 критериев готовности выполнены | — | PLANNED |

---

## Правила обновления

- После каждого прохода роли — запись в `docs/agents/logs/AGENT_LOG.md`.
- Статус меняется только с указанием результата проверки.
- Критическая ошибка → `FAILED`, задача не считается завершённой.
- Крупные бинарники (EXE/шаблоны) не коммитятся в Git — доставляются через CI-артефакты/Release.
