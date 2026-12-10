<div align="center">

# 🇷🇺 ReVIctory-RU — Russian Community Edition 🇷🇺

**Оптимизированная PGO-сборка `v61`, чистая картинка без артефактов + NoRT BVH Stub + PR `#444` (фикс 2.5–3с фризов) + `#441` + умный автопрогрев**  
*Russian community PGO build (`v61`): rock-solid artifact-free rendering, NoRT BVH stub, PR #444 freeze fix, PR #441 fast warm, larp #5132 DSP NaN fix, smart auto-warm, 8-core CPU tuning & Auto-Bench v2 based on ReVIctory `v0.10.0`*

[![Release](https://img.shields.io/badge/Release-v61%20PGO%20(v0.10.0)-00E5C0?style=for-the-badge)](https://github.com/ilgusmanoff/ReVIctory-RU/releases)
[![CI](https://img.shields.io/github/actions/workflow/status/ilgusmanoff/ReVIctory-RU/ci.yml?branch=main&label=CI&style=for-the-badge)](https://github.com/ilgusmanoff/ReVIctory-RU/actions)
[![Made in Russia](https://img.shields.io/badge/%F0%9F%87%B7%F0%9F%87%BA%20Made%20in-Russia-D52B1E?style=for-the-badge)](https://github.com/ilgusmanoff/ReVIctory-RU)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-FF2A85?style=for-the-badge)](LICENSE)
[![Platform](https://img.shields.io/badge/Windows%20x64-RDNA4%20%7C%20RDNA3%20%7C%20RTX-2B3A67?style=for-the-badge)](#)

---

<p align="center">
  <img src="launcher/assets/launcher-home.png" alt="ReVIctory RU Launcher — Home" width="820" />
</p>

</div>

> **Legal notice & asset policy / Правовая информация:** This repository contains **no copyrighted game files, proprietary code, encryption keys, assets, or DRM circumvention tools**. You must supply your own lawfully obtained copy of the title. ReVIctory-RU is an independent open-source compatibility & optimization fork distributed under **GPL-3.0** and is not affiliated with, endorsed by, or sponsored by any console manufacturer, game developer, or publisher.  
> Upstream original README is preserved at [launcher/assets/UPSTREAM-README.md](launcher/assets/UPSTREAM-README.md).

---

### 🌍 English Overview — Why ReVIctory-RU?

A ready-to-play, A/B-verified **LLVM PGO** community build (`x86-64-v3`, zero diagnostics overhead) on top of ReVIctory `v0.10.0` with **30+ curated upstream PRs** (including **#444 2.4–3s freeze fix**, **#441 deduplicated pipeline warming**, **#443 c4 NoRT BVH stub** [with experimental `c1/c2/c3` geometry/tile-artifact commits dropped!], **#431–#433 Async Compute/Sched/VRR**, **#417 Shared Heaps**, **larp #5132 DSP NaN fix**) plus **exclusive fixes & tooling**:
- **Original Boot-Hitch Fix (`crates/victory-hle/src/title_cheats.rs`):** gates the auto-catalog scan on `ped != 0`, eliminating **10× consecutive 110 ms loading-screen freezes → 0 hitches**.
- **Separate No-RT & DXR 1.1 RT Pipeline Libraries (`-0.bin` / `-0-hwrt.bin`):** instant mode switching + **smart `.translator` hash auto-warm** before launch.
- **100% Artifact-Free Geometry (`v26`) & Full-Color No-RT Shadows (`VICTORY_NORT_PRUNE=0`):** dropped all experimental PR #443 shader/ambient/barrier changes (`c1/c2/c3`) that caused missing wheels/trees or body tile flashes, keeping only verified safe CPU/HLE gains.
- **Custom WPF Launcher + Built-in 3-Spot Auto-Bench v2:** hardware auto-detect (RDNA 4 / RDNA 3 / RTX, 8-core & 16-core CPU thread profiles), custom `VICTORY_FSR_SCALE` (`0.40–1.00`, 8-px aligned), CAS sharpen, night shadow lift, and one-click A/B benchmarking.

👉 Download **`ReVIctory-RU-v61-PGO.zip`** from **[Releases](https://github.com/ilgusmanoff/ReVIctory-RU/releases)**, extract, and run **`Victory-Launcher.cmd`**.

---

## 🇷🇺 Что нового и оригинального в ReVIctory-RU (`v61 · v0.10.0`)

Русское комьюнити тоже в гонке за лучший ПК-порт — каждая версия проверена живыми тестами и визуальным контролем на реальном железе (**Ryzen 9 7950X + RX 9070 XT 16 GB** и **Ryzen 7 7800X3D + RX 7900 XTX 24 GB**)!

### 💎 Чистая железобетонная сборка `v61` (0 артефактов + NoRT BVH Stub + `#444` + `#441` + умный автопрогрев!)
- **Полный отказ от сырых графических пассов PR `#443` (`c1/c2/c3`) → возврат кристально чистой картинки `v58` (`v26`):**
  - В `v59` коммит `c1` (`v27`) ломал инстансные колёса/деревья/столбы; в `v60` оставшиеся `c2` (тайловый DXC `ambient`) и `c3` (узкие барьеры) давали мелькающие квадраты и блики на персонаже.
  - В **`v61`** рендер и GPU-стриминг полностью возвращены к железобетонной базе **`v58`** (`0` пропавшей геометрии, `0` квадратов и бликов!), а из `#443` взята **только 100% безопасная NoRT `XboxBvhBuilder` HLE-заглушка (`c4`)**: убирает 100–650 пустых BVH compute-диспатчей каждый кадр в No-RT (`0` dropped `builder`!), не трогая картинку и полноцветные тени (`VICTORY_NORT_PRUNE=0`).
- **Умный автопрогрев при нажатии «ИГРАТЬ»:** лаунчер теперь проверяет не только `warm-done.txt`, но и реальный размер `host-pipelines-*.bin` (`>= 100 КБ`) + точный SHA-256 хэш `.translator` против `last-build.txt` — при смене билда сам один раз догреет пайплайны до старта игры, чтобы «Compiling pipelines» в игре не вылезало!
- **Новые фиксы стабильности, фризов и звука:**
  - **PR `#444` (`gpu/watch`):** сон `WaitOnAddress` после 50 мкс вместо бесконечного `yield` — чинит редкие **2.4–3-секундные фризы** в поездке/полёте при `VICTORY_PORT_GUARD=1`.
  - **PR `#441` (`pipeline/make.rs`):** воркеры при прогреве не компилируют один и тот же шейдер дважды.
  - **`larp #5132` (`dsp/convolve.rs`):** неконечные (NaN/Inf) сэмплы в аудио-конволюции заменяются тишиной — защита от редких звуковых щелчков.
- **Тюнинг потоков для 8-ядерных CPU (`Ryzen 7 7800X3D` / 8c/16t):**
  `THIN_THREADS` `8 → 5`, `THIN_SPLIT=0`, `SUBMIT_PREP_THREADS` `3 → 2`, `PROCESS_PRIORITY=above_normal` (при `DSTORAGE_PRIORITY=below`).

### 🆕 Изменения `v58` (Полноцветные тени No-RT + Async Compute/VRR + Автобенч v2)
- **Возврат полноцветных теней в No-RT без «серости и серебра» (`VICTORY_NORT_PRUNE=0` + `waterReflectionQuality=2`, без `VICTORY_RT_PRESET=nort`):**
  Убрали агрессивную урезку `WRC indirect_light_probes` / `aux-history` / `ReflectiveCaustics` из `#288`, которая делала тени серыми и «серебристыми» — и на тяжёлом 3-точечном A/B это ещё и **подняло средний FPS с `46.9` до `50.0` (+6.6%)**!
- **Async Compute (`#433`) + Per-Frame Async Upload Scheduler (`#431`) + VRR Pacing (`#432`) в No-RT:**
  Включены в No-RT по итогам A/B (`VICTORY_ASYNC_COMPUTE=1`, `VICTORY_ASYNC_SCHED=1`, `VICTORY_VRR=1`) — **срезали микрофризы (`SlowFrame`) почти вдвое (`19 → 10`, -47%!)**, подняли `downtown_cruise` на **+14.0% (`42.2 → 48.1 FPS`, 1% low `16.7 → 20.4`)** и дали **0 фризов `>50ms` в 5 из 6 точек**! *(В DXR RT `ASYNC_SCHED` оставлен выключенным по A/B, где базовый DXR RT показал лучший результат `48.1` Composite Avg.)*
- **Ускорение шейдеров и стабильность (`#435` + `#437` + `#440`):** сокращён hot-path перерасчёт трансляции шейдеров, 64-битная проверка `rectangle draw`, проверка формата typed buffer view.
- **Улучшенный встроенный Автобенч v2 (`fixed-ab-v2.toml`):** 3 точки (`motel` + скоростной `downtown` `42 м/с × 16 с` + вечерний `city_shade` `16:30`) с полной телеметрией в отчёте (`Composite Avg / 1% Low`, `prep_ms`, `draws`, `min_vram_budget`, `evicted`, `SlowFrame hitches`).

### 🔥 Оригинальные фиксы `v57` (эксклюзив ReVIctory-RU!)
- **Фикс 10× периодических 110-мс фризов на загрузке (`crates/victory-hle/src/title_cheats.rs:3237`):** в апстриме `v0.10.0` авто-сканер каталогов Cheats не проверял `ped != 0` и каждые 1.5 сек на экране загрузки синхронно обходил 10 007 корзин педов + 327 машин на главном потоке (**10 фризов по 107–115 мс подряд**!). Добавлена проверка `ped != 0` → **0 фризов на экране загрузки**!
- **Защита библиотеки пайплайнов от обрезки (`VICTORY_DRAWN_RESIDENCY=0`) + `VICTORY_DSTORAGE_WORKERS=8`:** предотвращает урезание `host-pipelines-*.bin` при `warm --used` (избавило от 4 024 пересборок пайплайнов в поездке) и разгружает старт — **+12.6% в `downtown_cruise` No-RT (`40.5` vs `36.0`)** и **рекордные `60.0 / 45.6 / 41.8 / 37.7 FPS` в DXR RT (`gt50=0` в `motel_cruise`!)**.
- **Защита от случайного запуска `victory.exe` мимо лаунчера (`bin\` layout):** в релиз-архиве в корне лежит только `Victory-Launcher.cmd`, а `victory.exe`, `D3D12\` и `fidelityfx\` аккуратно вынесены в `bin\` — наши барьеры, потоки и FSR-профили работают у всех с первого клика!
- **Умный баланс для 8-ядерников с 24 ГБ VRAM (7800X3D + RX 7900 XTX):** дефолт `LOD 0.85` + `Scale 0.75` вместо `ultra`, чтобы 8-ядерник не упирался в CPU.

### 🔥 База `v56` (+11 свежих PR из апстрима)
- **GPU Shared Heaps (`#417`, `VICTORY_SHARED_HEAPS=1`):** мелкие GPU-копии (64 B – 1 MiB) переведены с отдельных committed-ресурсов на общие placed-кучи — **+17% FPS / +31% 1% low в `downtown_idle` и +21% FPS в `downtown_cruise` в DXR RT**, плюс **+14.9% FPS** в `motel_idle` DXR RT (`58.0` vs `50.5 FPS`)!
- **Null Typed UAV Channel Class (`#386`):** точный подбор `float`/`uint` класса канала для пустых типизированных UAV-дескрипторов.
- **Drawn-Pipeline Residency (`#416`) + Keep World-Load (`#415`):** запись реально используемых пайплайнов (`drawn-pipelines.txt`) для умного прогрева кэша; `VICTORY_KEEP_WORLD_LOAD` оставлен opt-in (на A/B без него 0 спайков `>100ms`).
- **Байпас CPU-реверберации (`#414`, `VICTORY_REVERB_BYPASS=1`):** тумблер в лаунчере для экономии CPU — в A/B дал **+36% к 1% low** в `motel_cruise` No-RT (`31.7` vs `23.3 FPS`).
- **Нативный 4K UI на 1440p (`#403`, `VICTORY_SPLIT_UI_4K=1`) + фикс DPI `--res native` (`#399`):** чёткий 4K-интерфейс поверх 2560×1440 (тумблер `4K UI на 1440p` в лаунчере), пошаговый boot-stage ladder в логах и реальный `EnumDisplaySettingsW` вместо масштабированного DPI Windows.
- **Клавиши и управление (`#398` + `#404`):** нормальные названия и иконки для `Ins`, `Del`, `Home`, `End`, `PgUp/PgDn`, `F1–F12`, улучшенное авто-переключение иконок устройства, полноразмерные скриншоты и тайминг ввода.
- **Диагностика и обмен кэшем (`#401` + `#413`):** автоматический **freeze-report** при зависании >15 сек + CLI-команды `victory pack-export / pack-import` для обмена прогретым кэшем шейдеров!

### ⚙️ Оригинальные патчи и интеграции движка (`victory.exe`, Rust)
- **Разделённые пайплайн-библиотеки `No-RT` / `DXR 1.1 RT` (`-hwrt.bin`)** ([library.rs](crates/victory-gpu/src/pipeline/library.rs))  
  В апстриме оба режима пишут в один `host-pipelines-*.bin` и затирают кэш друг другу при переключении. У нас `No-RT` (`-0.bin`) и `DXR_RT` (`-0-hwrt.bin`) хранятся отдельно — переключение мгновенное (~7 сек прогрева, `0` потерь).
- **Произвольный масштаб `VICTORY_FSR_SCALE` (`0.40–1.00`) + выравнивание кратно 8 (`VICTORY_FFX_RENDER_ALIGN=8`)** ([fsr_4k.rs](apps/victory/src/fsr_4k.rs))  
  Выбор `0.67 / 0.75 / 0.85 / 1.00 Натив AA` + ровные стороны кратно 8 (`2560×1072` на 3440×1440) для корректной работы cloud compute-пасса.
- **Стриминг & перф `v55` (`#374` + `#376`):**
  - DirectStorage: собственный read handle на каждое параллельное чтение (`larp #3951`) + сохранение capacity очереди команд (`larp #1984`).
  - Micro-allocation trims P0-10 (`draw.rs`, `finals.rs`, `gameinput.rs`, `hid.rs`) — **+27.5% FPS и +50% по 1% low в тяжёлом `downtown_cruise` DXR RT**, **+32% по 1% low** в `motel_cruise` No-RT!
- **Картинка и управление (`#351` + `#354` + `#364` + `#350` + `#355`):**
  - UI-безопасный **CAS-шарпенинг (`VICTORY_SHARPEN`)** + **ночной Shadow Lift (`VICTORY_SHADOW_LIFT` + `VICTORY_AMBIENT_NIGHT`)**, совмещённый с HDR10→SDR tonemap (`#272`).
  - **`VICTORY_HUD_SCALE`** для 21:9 и 16:9, ровный тайминг прямой камеры мыши (`#364`), Classic PC `Ctrl` в машинах (`#350`), автоскрытие курсора Windows от геймпада (`#355`).
- **Надёжность и фиксы крашей (`7c22cff` + `#382` + `#383` + `#385` + `larp-amd #725`):**
  - `RayQuery Proceed cap = 512`, `pin TLAS BlasRefs`, защита `BLAS build/revoke`, sanitize-барьеры, null/buffer/TLAS SRV дескрипторы (`#382`), защита `static-samplers.txt` (`#383`), ConPTY `FreeConsole` fix (`#385`), защита старых сейвов при ошибке чтения (`larp-amd #725`).
- **Чистый LLVM PGO-билд (`-Ctarget-cpu=x86-64-v3`, БЕЗ `--features diagnostics`)** — без оверхеда диагностических аллокаторов.

### 🖥️ Собственный WPF-лаунчер ([launcher/Victory-Launcher.ps1](launcher/Victory-Launcher.ps1))

<p align="center">
  <img src="launcher/assets/launcher-graphics.png" alt="ReVIctory RU Launcher — Graphics & CAS" width="820" />
</p>
<p align="center">
  <img src="launcher/assets/launcher-system.png" alt="ReVIctory RU Launcher — Auto-Bench & System" width="820" />
</p>

- **Автодетект железа** (AMD RDNA 4 / AMD RDNA 3 / NVIDIA RTX 40-50 / RTX 30) и экранов (`21:9 / 4K TV / 2K / 1080p`).
- **Новые тумблеры на вкладке «Графика»:** **`Чёткость CAS`** (UI-safe 0.35), **`Ночной свет теней`** (0.35), **`Компактный HUD (85%)`**, **`Байпас реверб (CPU)`** (`#414`), **`4K UI на 1440p`** (`#403`)!
- **A/B-найденные умные барьеры:** `JOIN_BARRIERS=1`, `JOIN_BORROW=0`, `NARROW_BARRIERS=1` в No-RT (**+22 FPS** в `downtown`) и `NARROW_BARRIERS=0` в DXR RT (**+10.8 FPS** в RT).
- **Спец-фиксы под RDNA 3 (RX 7900 XTX):** `VICTORY_LDS_BOUNDS=1`, чистый нативный `FSR 3.1` без 4× пересветов, адекватный RT-профиль (`0.75 + mild`), `VICTORY_DSTORAGE_PRIORITY=below` (0 щелчков звука на старте).
- **Иконки клавы/мыши из коробки (`VICTORY_PROMPTS=auto`)** + выбор стиля в `F1 → Display → Button prompts` (`Auto / Keyboard / PS / Xbox`), бинды колеса и `Mouse 4/5` (`#368/#369`), штатный `HUD-less` для AMD FrameGen (субтитры не трясутся!).
- **Встроенный Автобенч (Fixed-Spot A/B)** во вкладке **«Система»** с таблицей `FPS / 1% low / p99 / >50ms`, A/B-дельтой и выгрузкой отчёта/логов на `gofile.io` в 1 клик.

---

## 📊 Живые A/B-бенчмарки (Автобенч v2 — 3 точки, езда `42 м/с × 16 с`, вечер `16:30`, 100% целая геометрия `v26`)

Тестовый стенд: **AMD Ryzen 9 7950X + Radeon RX 9070 XT 16 GB · 3440×1440 (21:9) · FSR 4.1.2 (0.75 → 2560×1072) + Async FG ×2 + CAS 0.35**  
Методика: усиленный 3-точечный маршрут (`motel` + `downtown` + `city_shade`, `16:30`, `cruise 16s @ 42 m/s`), полноцветные тени No-RT (`NORT_PRUNE=0`).

| Режим / Конфиг | `motel_idle` | `motel_cruise` | `downtown_idle` | `downtown_cruise` | `Composite Avg / 1%` | Хитчи (`SlowFrame`) & `>50 / >100ms` |
|---|---:|---:|---:|---:|---:|---|
| 🇷🇺 **No-RT (`NORT_PRUNE=0` + `#431/#432/#433`, 11.3 ГБ VRAM)** | **58.3** (`p1=35.9`) | **51.3** (`gt50=0`!) | **51.5** (**`p1=35.2`**) | **48.1** (**`p1=20.4`**, `p99=37.7ms`) | **49.6 / 29.5 FPS** | **10 (-47%!) · `2 / 0` (`0` в 5/6 спотах!)** 🔥 |
| 🇷🇺 **No-RT без фоновой нагрузки VRAM (чистый)** | **70.1** (`p1=40.9`) | **56.1** (`p1=32.7`) | **64.9** (`p1=39.5`) | **50.6** (`p1=27.4`) | **60.4 / 35.1 FPS** | **`0 / 0` ВО ВСЕХ ТОЧКАХ!** |
| v57 No-RT *(база: `nort` + `NORT_PRUNE=1`)* | 43.0 | 48.0 | 47.0 | 42.2 (`p1=16.7`) | 46.9 / 28.0 FPS | 19 · `5 / 0` |
| 🇷🇺 **DXR 1.1 RT (default, `SHARED_HEAPS=1`, `SHADER_OPT=63`)** | **57.0** (`gt50=0`) | **49.8** (`p99=36.2ms`) | **49.1** (`p1=34.4`, `gt50=0`) | **42.5** | **48.1 / 27.5 FPS** | `prep=10.0ms`, `0` err / `0` hangs 🔥 |
| DXR 1.1 RT *(контроль: `+ASYNC_SCHED=1`)* | 48.5 | 45.5 | 41.1 | 39.3 | 43.1 / 25.6 FPS | Хуже в RT → **выкл** в RT по A/B! |

> **Примечание по `v61`:** в `v61` поверх проверенной безглючной `v58/v26`-базы работают **NoRT `XboxBvhBuilder` заглушка** (`0` dropped `builder`!), **шардированный `soft-page`**, **фикс 2.4–3с фризов `#444`**, **быстрый прогрев `#441`** и **защита звука `larp #5132`** — при **100% чистой картинке без квадратов и бликов**!

---

## 🚀 Быстрый старт / Quick Start

1. Скачай готовый архив из раздела **[Releases](https://github.com/ilgusmanoff/ReVIctory-RU/releases)** (`ReVIctory-RU-v61-PGO.zip`) и распакуй в чистую папку (например `D:\ReVIctory-RU`).
2. Запусти **`Victory-Launcher.cmd`**.
3. Во вкладке **«Система»** нажми **«Выбрать...»** и укажи исполняемый файл твоей легальной копии тайтла.
4. Выбери профиль экрана и режим (**Макс FPS** или **Ray Tracing**) и жми **`▶ ИГРАТЬ`**!
   - Первый запуск 1 раз переведёт кэш шейдеров `v26` (~1.5 мин, если обновляешься с `v58` — шейдеры уже готовы!) и прогреет пайплайны (~30–60 сек). Все последующие запуски — мгновенные.
   - Горячие клавиши в игре: `F1` — меню настроек (`Display → Button prompts`), `F2` / `~` — ПК-мышь 1:1, `F12` — Borderless/Окно.

### Сборка из исходников (PGO Release)
```powershell
$env:RUSTFLAGS = '-Ctarget-cpu=x86-64-v3'
cargo build --release -p victory
# НЕ добавляйте --features diagnostics для игровых сборок!
```

---

## 🙏 Благодарности & Лицензия / Credits & License

- Огромный респект авторам оригинального **[ReVIctory](https://github.com/ReTerryDavis/ReVIctory)** и всему open-source сообществу (`larp`, `larp-amd`, `VIctory-xmem`, `MiniXS`).
- Распространяется под лицензией **GNU General Public License v3.0** ([LICENSE](LICENSE)).

<div align="center">
  <b>🇷🇺 Сделано в России с любовью к высокому FPS и нулевым фризам 🇷🇺</b>
</div>
