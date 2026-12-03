# SHIFT 03:17 — Аудит окружения NOVA и стратегия сборки

Документ агента: **DevOps & Release Engineer** + **Game Architect**
Дата проверки: 2026-12-03 · Статус: **DONE** (проверено фактическими командами)

> **РЕШЕНИЕ ПОЛЬЗОВАТЕЛЯ (2026-12-03, T0.1):**
> - Сборка Windows EXE → **вариант A: GitHub Actions CI** (подтверждено).
> - Ассеты/звук → **процедурная генерация + TTS-голоса** (подтверждено).
> - Локальная сборка Godot из исходников (T0.2) — **отложена как опциональная**: требует
>   бутстрапа `pkg-config` (meson/ninja из PyPI + pkgconf) и долгой компиляции на 2 ядрах.
>   Валидация и сборка выполняются в CI (раннер имеет полный Godot). Исходники сохранены в `.cache/`.

> Все выводы ниже получены реальными проверками в песочнице, а не предположениями.
> Команды и коды ответа зафиксированы в разделе «Журнал проверок».

## 1. Песочница

| Параметр | Значение |
|---|---|
| ОС | Debian GNU/Linux 12 (bookworm), x86_64 |
| CPU | 2 ядра |
| RAM | 3.8 GiB |
| Диск | 21 GB всего, ~20 GB свободно |
| GPU / дисплей | **Отсутствуют** (`/dev/dri` нет, `DISPLAY` пуст, Xvfb нет) |
| Рабочая папка | `/home/user/SHIFT-03-17` (клон репозитория) |
| Ветка | `arena/3d52c6a0-shift-03-17` (от `main` @ `b215f35`) |

## 2. Доступные инструменты (подтверждено)

| Инструмент | Версия / статус | Назначение |
|---|---|---|
| git | 2.39.5 | контроль версий |
| gh | 2.23.0 | GitHub PR/Issues/Releases/Actions |
| GitHub auth | ✅ `tohant55-sketch` (fine-grained token) | push/admin в репозиторий |
| Репозиторий | public, права admin/push | CI бесплатен для public |
| Python | 3.11.2 (+ venv `.venv/`) | тулинг, генерация ассетов, тесты |
| pip / PyPI | ✅ доступен | установка тулинга |
| Node / npm | 22.22.3 / ✅ registry | вспомогательный тулинг |
| g++ / gcc | 12.2.0 | сборка Godot из исходников |
| make | ✅ | сборка |
| SCons | 4.11.1 (в `.venv`) | система сборки Godot |
| pypdf | ✅ (в `.venv`) | извлечение текста GDD |
| curl / wget / unzip | ✅ | загрузки в рамках allowlist |
| generate_speech / add_voice | ✅ (инструмент Arena) | русские радиоголоса/диалоги |
| generate_image | ✅ (инструмент Arena) | текстуры/постеры/иконки при необходимости |

## 3. Сетевые ограничения (egress allowlist)

Разрешённые хосты: `github.com`, `codeload.github.com`, `api.github.com`,
`registry.npmjs.org`, `pypi.org`, `files.pythonhosted.org`.

**Заблокировано (проверено):**
- `release-assets.githubusercontent.com` → SSL_ERROR_SYSCALL (редирект всех GitHub Release-ассетов).
- `objects.githubusercontent.com` → SSL_ERROR_SYSCALL.
- `deb.debian.org` (apt) → SSL_ERROR_SYSCALL.
- Следствие: любые сайты ассетов (Kenney, OpenGameArt, Freesound, Poly Haven и т.п.) недоступны.

## 4. Godot 4 — доступность

- Последняя стабильная версия на момент проверки: **Godot 4.7.2-stable** (через `api.github.com`).
- ❌ **Готовый редактор** (`Godot_v4.7.2-stable_linux.x86_64.zip`, 74 MB) — **скачать нельзя**:
  редирект на заблокированный `release-assets.githubusercontent.com`.
- ❌ **Export-шаблоны** (`Godot_v4.7.2-stable_export_templates.tpz`, 1221 MB) — **скачать нельзя** (тот же хост).
- ❌ `api.github.com/.../releases/assets/{id}` c `Accept: application/octet-stream` — тоже редирект на заблокированный хост.
- ✅ **Исходники** через `codeload.github.com/godotengine/godot/tar.gz/refs/tags/4.7.2-stable` — **доступны**
  (фактически скачан архив ~68 MB, валидный gzip/tar). Лицензия Godot — MIT.

## 5. Возможность Windows-сборки

| Путь | Статус | Причина |
|---|---|---|
| Скачать готовые export-шаблоны и экспортировать локально | ❌ BLOCKED | release-host заблокирован |
| Кросс-компиляция Windows-шаблона из исходников (mingw) | ❌ BLOCKED | mingw отсутствует, apt заблокирован, установить нельзя |
| Локальный экспорт Windows из Linux при наличии шаблона | ⚠️ возможен ТОЛЬКО если шаблон предоставлен извне | нужен бинарь `godot.windows.template_release.x86_64.exe` |
| **Сборка на GitHub Actions (раннер с полным интернетом)** | ✅ **РЕКОМЕНДУЕТСЯ** | раннер скачивает Godot+шаблоны и экспортирует реальный EXE |
| Разрешить egress на release-host и скачать бинарники напрямую | ✅ альтернатива | требует действия платформы/пользователя |

### 5.1. Рекомендуемый конвейер сборки (вариант A — CI)

1. Весь проект Godot разрабатывается и хранится в `game/`.
2. Workflow `.github/workflows/build-windows.yml` на раннере `ubuntu-latest`:
   - скачивает Godot 4.7.2 editor + export-шаблоны (раннер имеет полный интернет);
   - `godot --headless --path game --import` (импорт ресурсов);
   - `godot --headless --path game --export-release "Windows Desktop" build/out/SHIFT_03-17.exe`;
   - загружает EXE как **artifact** и/ прикрепляет к **GitHub Release**.
3. Проверка: статус run читается через `api.github.com/.../actions/runs` (подтверждено, HTTP 200).
4. Доставка EXE пользователю: со страницы Actions/Releases в браузере (публикация Release — только с подтверждением пользователя).
5. Дополнительно: раннер `windows-latest` может запустить EXE для smoke-теста (компенсирует отсутствие GPU/дисплея в песочнице).

> Публикация релиза выполняется ТОЛЬКО после явного подтверждения пользователя (правило безопасности).

### 5.2. Локальный тестовый рантайм Godot

Для итеративной разработки и headless-тестов логики нужен локальный бинарь Godot.
Готовый скачать нельзя → **сборка редактора из исходников** (g++ 12.2 + SCons 4.11 подтверждены).
- Конфигурация для экономии ресурсов: `scons platform=linuxbsd target=editor production=yes -j2 module_text_server_adv_enabled=no module_text_server_fb_enabled=yes vulkan=no` (headless-логика; кириллица поддерживается fallback-сервером текста).
- Риск: 2 ядра / 3.8 GB → сборка 40–90 мин, возможен OOM на тяжёлых единицах трансляции. Митигации: `-j1` при OOM, отключение неиспользуемых модулей.
- Полная сборка **ещё не запускалась** (это задача T0.2, выполняется после согласования). Оценкаfeasibility подтверждена наличием тулчейна и исходников.
- Fallback, если локальная сборка не удаётся: вся валидация переносится в CI (Godot на раннере).

## 6. Визуальный / runtime QA

- В песочнице **нет GPU и дисплея** → рендер 3D и визуальная проверка невозможны локально.
- Локально доступно: `--headless` (dummy-рендер) для тестов логики, парсинга сцен, сохранений, головоломок, концовок.
- Визуальный и «игровой» QA: (а) smoke-тест на Windows-раннере CI, (б) финальный playtest пользователем на Windows.

## 7. Журнал проверок (фактические команды)

- `gh auth status` → Logged in as `tohant55-sketch`.
- `curl https://api.github.com/repos/tohant55-sketch/SHIFT-03-17` → private=false, permissions.admin/push=true.
- `curl https://api.github.com/repos/.../actions/runs` → HTTP 200, total_count=0.
- `curl -L https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip` → 302 → release-assets.githubusercontent.com → SSL_ERROR_SYSCALL.
- `curl https://codeload.github.com/godotengine/godot/tar.gz/refs/tags/4.7.2-stable` → HTTP 200, ~68 MB, валидный gzip.
- `g++ --version` → 12.2.0; `scons --version` → 4.11.1; `x86_64-w64-mingw32-gcc` → MISSING.
- `curl https://deb.debian.org/debian/` → SSL_ERROR_SYSCALL (apt недоступен).
- `ls /dev/dri` → отсутствует; `DISPLAY` пуст.
