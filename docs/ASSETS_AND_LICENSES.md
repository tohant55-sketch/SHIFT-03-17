# SHIFT 03:17 — Политика ассетов и лицензий

Документ агента: **Environment & Art Director** + **Audio Designer** · Статус: **DONE** (политика)
Реестр фактических источников заполняется по мере добавления ассетов (таблица §4).

## 1. Контекст ограничений

Сайты ассетов (Kenney, OpenGameArt, Freesound, Poly Haven, ambientCG и т.п.) **заблокированы** egress-политикой.
Разрешены только: `github.com`, `codeload.github.com`, `api.github.com`, `registry.npmjs.org`, `pypi.org`, `files.pythonhosted.org`,
а также встроенные инструменты Arena (`generate_image`, `generate_speech`).

## 2. Стратегия (приоритет лицензионной чистоты и доступности)

1. **Процедурная генерация в движке (по умолчанию).**
   - Геометрия станции/оборудования: Godot CSG / PrimitiveMesh / ArrayMesh + StandardMaterial3D.
   - Материалы/текстуры: процедурные (NoiseTexture2D, градиенты, параметры шейдеров) или `generate_image`.
   - Плюсы: нет внешних зависимостей, нет лицензионных рисков, полный контроль стиля «реалистично, но не детально» (GDD §9.1).
2. **Синтез аудио (ambient/SFX).**
   - Дождь/ветер/помехи/генератор/шаги/скрипы: процедурный синтез (Python → WAV, или генерация в движке).
   - Полностью собственное → лицензионно чисто.
3. **Русские голоса (радио/диалоги) — TTS Arena.**
   - `add_voice` (выбор голоса пользователем) + `generate_speech` для реплик Громова, Волковой, Неизвестного, «собственного голоса» Максима.
   - Условия использования синтезированного аудио фиксируются; файлы хранятся в `game/assets/audio/voices/`.
4. **CC0/MIT-ассеты из GitHub (опционально, точечно).**
   - Только через `codeload.github.com` (архив репозитория) или `api.github.com` (contents).
   - Обязательна проверка лицензии (LICENSE/README) и запись в реестр §4.
   - Кандидаты: шрифты с кириллицей (например, репозитории с OFL-шрифтами), отдельные CC0-модели/текстуры при необходимости.
5. **Godot Engine** — MIT; исходники через codeload; уведомление о лицензии включается в «Авторы».

## 3. Запрещено

- Ассеты с неизвестной/неподходящей лицензией (NonCommercial, NoDerivatives, без лицензии).
- Скачивание с заблокированных хостов (не пытаться обходить egress).
- Ассеты, требующие атрибуции, без выполнения условий атрибуции.

## 4. Реестр источников и лицензий (заполняется по мере работы)

| Ассет | Тип | Источник (URL/инструмент) | Лицензия | Атрибуция | Файл в проекте | Статус |
|---|---|---|---|---|---|---|
| Godot Engine 4.7.2 | движок | codeload.github.com/godotengine/godot | MIT | Godot Engine contributors | (рантайм/CI) | план |
| Геометрия станции | 3D | процедурно (Godot CSG) | собственная (проект) | — | `game/world/**` | план |
| Материалы/текстуры | текстуры | процедурно / generate_image | собственная (проект) | — | `game/assets/materials|textures` | план |
| Ambient/SFX | звук | процедурный синтез | собственная (проект) | — | `game/assets/audio/{ambient,sfx}` | план |
| Радиоголоса | звук | TTS Arena (generate_speech) | условия Arena (уточнить) | — | `game/assets/audio/voices` | план |
| Шрифт (кириллица) | шрифт | GitHub (OFL), через codeload | OFL/CC0 (проверить) | по лицензии | `game/assets/fonts` | план |

> Каждая строка переходит из «план» в «добавлено» только после фактического добавления файла и проверки лицензии.

## 5. Атрибуция в игре

Экран «Авторы» (GDD §10.1) содержит: NOVA GAME STUDIO, Godot Engine (MIT),
список сторонних ассетов с лицензиями/атрибуцией из реестра §4, отметку о TTS-голосах.

## 6. Технические требования к ассетам (GDD §11.3)

- Оптимизированные меши (низкополигональные), разумные разрешения текстур (≤ 1024–2048).
- Ограничение динамических источников света; запечённый/ambient свет где возможно.
- Простые коллизии (примитивы), без сложной физики.
- Аудио: разумный битрейт/длительность, зацикленные ambient, очистка неиспользуемых ресурсов.

## V1 (visual overhaul): процедурные PBR-текстуры (2026-12-03)

Наборы карт в `game/assets/textures/` (Base Color / Normal / Roughness, 512px, бесшовные):
`painted_metal_green`, `painted_metal_gray`, `rusted_metal`, `linoleum_floor`,
`wood_planks`, `snow`, `concrete_exterior` + `manifest.json` (metallic/uv на сет).
Источник: генератор `tools/assetgen/texgen.py` (FFT-шум, numpy/pillow); внешних
заимствований нет, лицензия — self-generated, CC0-эквивалент. Запуск генерации:
`python3 tools/assetgen/texgen.py --out game/assets/textures` (детерминирован по seed).

## V3–V6 (visual overhaul): параметрические модели и эффекты (2026-12-03)

- `game/world/prop_kit.gd` — параметрический реквизит (койки, шкафы, столы, кухонный
  блок, ЭЛТ-монитор, аппаратная стойка, стеллажи, короба, радиаторы, скамья, вешалка,
  дизель-генератор, электрощит, верстак): собран в коде из BoxMesh/CylinderMesh,
  внешних моделей нет.
- `game/world/snow_terrain.gd` — дисплейс-поверхность снега двора (ArrayMesh, ~8k трис).
- `game/world/blizzard.gd` — метель (GPUParticles3D, 1600 частиц, вне зданий).
- `game/world/light_budget.gd` — бюджет теней (K ближайших источников).
- `game/ui/main_menu.gd` — главное меню (только в обычном запуске).
- Приёмочные снимки движка: `docs/screenshots/VO/engine/` (CI, Xvfb, gl_compatibility).
Всё создано кодом проекта; лицензия — self-generated, CC0-эквивалент.


## Интерьеры станции · 22 декабря 2026

В этой итерации использованы [ассеты Poly Haven под CC0](https://polyhaven.com/license).
В каталоге `game/assets/station/` находятся локальные GLB и два набора карт поверхности.
Исходные модели glTF 1K объединены в Blender, у сложных деталей уменьшено число
полигонов, карты моделей уменьшены до 512 или 768 пикселей. Стрелки остановлены
на 03:17, у журнала оставлен раскрытый вариант. В игре сетевой доступ не нужен.

| Исходник | Авторы | Файл |
|---|---|---|
| [SchoolChair_01](https://polyhaven.com/a/SchoolChair_01) | Ethan Place | `SchoolChair_01.glb` |
| [binder_notebook](https://polyhaven.com/a/binder_notebook) | DaDrood | `binder_notebook.glb` |
| [cardboard_box_01](https://polyhaven.com/a/cardboard_box_01) | Rahul Chaudhary | `cardboard_box_01.glb` |
| [desk_lamp_arm_01](https://polyhaven.com/a/desk_lamp_arm_01) | Yann Kervran, Kuutti Siitonen | `desk_lamp_arm_01.glb` |
| [grey_plaster_02](https://polyhaven.com/a/grey_plaster_02) | Rob Tuytel | `stone_*.jpg` |
| [metal_office_desk](https://polyhaven.com/a/metal_office_desk) | Ulan Cabanilla | `metal_office_desk.glb` |
| [metal_toolbox](https://polyhaven.com/a/metal_toolbox) | Mateusz Sadek | `metal_toolbox.glb` |
| [painted_plaster_wall](https://polyhaven.com/a/painted_plaster_wall) | Amal Kumar | `plaster_*.jpg` |
| [painted_wooden_bench](https://polyhaven.com/a/painted_wooden_bench) | Kirill Sannikov | `painted_wooden_bench.glb` |
| [painted_wooden_cabinet](https://polyhaven.com/a/painted_wooden_cabinet) | Kirill Sannikov | `painted_wooden_cabinet.glb` |
| [painted_wooden_table](https://polyhaven.com/a/painted_wooden_table) | Kirill Sannikov | `painted_wooden_table.glb` |
| [portable_generator](https://polyhaven.com/a/portable_generator) | James Ray Cock | `portable_generator.glb` |
| [steel_frame_shelves_01](https://polyhaven.com/a/steel_frame_shelves_01) | James Ray Cock | `steel_frame_shelves_01.glb` |
| [vintage_electric_kettle](https://polyhaven.com/a/vintage_electric_kettle) | SV Garip | `vintage_electric_kettle.glb` |
| [vintage_radio_transceiver](https://polyhaven.com/a/vintage_radio_transceiver) | Mateusz Sadek | `vintage_radio_transceiver.glb` |
| [wall_clock](https://polyhaven.com/a/wall_clock) | PierreB3D | `wall_clock.glb` |

### Comfort pass · дополнительные PBR-материалы

Все три материала Poly Haven (CC0), 1K, diffuse / normal GL / roughness:
- [Rusty Painted Metal](https://polyhaven.com/a/rusty_painted_metal) — дверные полотна.
- [Old Linoleum Flooring 01](https://polyhaven.com/a/old_linoleum_flooring_01) — полы коридора и служебных комнат.
- [Dark Wooden Planks](https://polyhaven.com/a/dark_wooden_planks) — деревянные полы.

Ветер, гул оборудования и радиошум — оригинальные процедурные записи проекта; воспроизводимый генератор `tools/assetgen/ambient_audio.py`.

### Winter station update · материалы и модели

Poly Haven, CC0:
- [Fir Sapling](https://polyhaven.com/a/fir_sapling) — Rob Tuytel / Rico Cilliers; два варианта исходной модели, оптимизированные для использования в MultiMesh.
- [Rock 07](https://polyhaven.com/a/rock_07) — Jenelle van Heerden.
- [Dead Tree Trunk 02](https://polyhaven.com/a/dead_tree_trunk_02) — Jenelle van Heerden / Rico Cilliers.
- [Snow 02](https://polyhaven.com/a/snow_02), [Asphalt Snow](https://polyhaven.com/a/asphalt_snow), [Worn Corrugated Iron](https://polyhaven.com/a/worn_corrugated_iron) — PBR diffuse / normal GL / roughness.
- Шаги по снегу, линолеуму, дереву и металлу, замок, далёкие шаги и звук присутствия — авторский процедурный Foley, исходный генератор `tools/assetgen/footsteps.py`.
