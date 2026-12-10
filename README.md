<div align="center">

# 🇷🇺 ReVIctory-RU — Russian Community Edition 🇷🇺

**Оптимизированная PGO-сборка `v63` — Анти-фриз пакет `#451` + `#453` + `#456` + `#464` AVX2 (`0` фризов >100ms в езде, `1.19 ms/1k draws` prep, `HIGH` тени/деревья без багов LOD!)**  
*Russian community PGO build (`v63`): anti-stutter quad-pack (PR #451 500us prep cancel, #453 per-submission texture serial wait skipping 99.3% unrelated uploads, #456 speculative worker admission limiter, #464 AVX2 WC safe copies), 1.19 ms/1k-draws CPU prep, clean v58 ambient + v26 geometry + stock LOD/HIGH shadows fix based on ReVIctory `v0.10.0`*

[![Release](https://img.shields.io/badge/Release-v63%20PGO%20(v0.10.0)-00E5C0?style=for-the-badge)](https://github.com/ilgusmanoff/ReVIctory-RU/releases)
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

A ready-to-play, A/B-verified **LLVM PGO** community build (`x86-64-v3`, zero diagnostics overhead) on top of ReVIctory `v0.10.0` with **35+ curated upstream PRs** — including the **Dec 10 anti-stutter quad-pack (`#451` + `#453` + `#456` + `#464` AVX2)**, **#443 c3/c4 CPU prep acceleration** (with buggy `c1` `v27` geometry & `c2` DXC 32×32 ambient tile passes surgically removed!), **#444 2.4–3s freeze fix**, **#441 deduplicated pipeline warming**, **#431–#433 Async Compute/Sched/VRR**, **#417 Shared Heaps**, and **larp #5132 DSP NaN fix** — plus **exclusive fixes & tooling**:
- **Anti-Stutter Quad-Pack (`#451` + `#453` + `#456` + `#464` AVX2):** bounds speculative prep handoff waits to 500 µs, waits ONLY for the current submission's texture serials (skipping **99.3% / 9,352 of 9,421** unrelated uploads in real A/B!), throttles speculative workers while a submission waits (**-30% `idle`**), and accelerates large WC copies with AVX2 + `vzeroupper` — cutting driving hitches to **`0` frames `>100 ms`** and boosting **`motel_cruise` +57.6% (`28.2 → 44.5 FPS`) / `downtown_cruise` +34.9% (`28.5 → 38.5 FPS`)**!
- **Original Boot-Hitch Fix (`crates/victory-hle/src/title_cheats.rs`):** gates the auto-catalog scan on `ped != 0`, eliminating **10× consecutive 110 ms loading-screen freezes → 0 hitches**.
- **Separate No-RT & DXR 1.1 RT Pipeline Libraries (`-0.bin` / `-0-hwrt.bin`):** instant mode switching + **smart `.translator` hash auto-warm** before launch.
- **100% Artifact-Free Visuals (`v58` Ambient + `v26` Geometry + True Stock LOD & HIGH Shadows):** zero missing wheels/trees, zero 32×32 body tiles, full-color No-RT shadows (`VICTORY_NORT_PRUNE=0`), and no hidden `0.85/1.35` LOD pop-out gap.

👉 Download **`ReVIctory-RU-v63-PGO.zip`** from **[Releases](https://github.com/ilgusmanoff/ReVIctory-RU/releases)**, extract, and run **`Victory-Launcher.cmd`**.

---

## 🇷🇺 Что нового и оригинального в ReVIctory-RU (`v63 · v0.10.0`)

Русское комьюнити тоже в гонке за лучший ПК-порт — каждая версия проверена живыми A/B-тестами и визуальным контролем (`F12`) на реальном железе (**Ryzen 9 7950X + RX 9070 XT 16 GB** и **Ryzen 7 7800X3D + RX 7900 XTX 24 GB**)!

### ⚡ Анти-фриз прорыв `v63` (`#451` + `#453` + `#456` + `#464` AVX2 + фикс HIGH-теней и LOD)
- **4 свежайших анти-фриз PR из апстрима (10 дек), проверенных прямым A/B против `v62`:**
  - **PR `#451` (`VICTORY_PREP_PHASE_CANCEL`):** жёсткий лимит `500 мкс` на ожидание спекулятивной подготовки кадра в `prep.rs` (без бесконечного залипания фаз!).
  - **PR `#453` (`VICTORY_TEXTURE_SERIAL_WAIT`):** при сабмите кадра ждёт заливку **только текстур этого кадра** — в реальном A/B пропустил **9 352 из 9 421 (`99.3%`, 283 МБ!)** чужих фоновых загрузок за `0.0 ms`!
  - **PR `#456` (`VICTORY_SPECULATIVE_ADMISSION`):** притормаживает спекулятивные воркеры, пока сабмит ждёт CPU → **`idle` упал на `-30%` (`3.07 → 2.14 ms`)**!
  - **PR `#464` (`VICTORY_COPY_AVX2`):** **AVX2-копирование** больших буферов в write-combined видеопамять с корректным `vzeroupper` на fault-выходе.
- **Доказанный A/B-эффект (`v62` → `v63`, `fixed-ab-v2.toml`, 3440×1440 `Scale 0.85` `2904×1216`, `HIGH` тени/деревья `=2`, `CAS 0.35`, `Vol=1`, `11.3 ГБ` VRAM):**
  - **CPU `prep` (`>=6k` draws):** `16.59 ms` → **`10.96 ms`** (`2.28` → **`1.19 ms/1k draws`**, почти в **2 раза быстрее!**)
  - **`motel_cruise` (`42 м/с`):** `28.2` (`p1=1.3`) → **`44.5 FPS` (`+57.6%`, `p1=27.6`, `gt50=0`, `max=36.8ms`!)**
  - **`downtown_cruise` (`42 м/с`):** `28.5` (`p1=0.9`) → **`38.5 FPS` (`+34.9%`, `p1=17.2`, `gt100=0`!)**
  - **`city_shade_cruise` (`16:30`):** `44.7` (`p1=1.9`, `max=3489ms`) → **`47.6 FPS` (`p1=27.0`, `gt50=0`, `max=41.9ms`!)**
  - **Фризы `>100 ms` в езде:** `12` (до `3.49 с`!) → **`0`** (`SevereFrame`: `27` → **`5`, `-81%`!**)
- **Фиксы лаунчера (`v63`):**
  - В дефолтном `LodPreset = off` убраны скрытые `LOD_SCALE=0.85 / SMALL_CULL=1.35` (теперь и `Выкл`, и `Ultra` — честный сток без «дыры» пропадающих деревьев!) и возвращены **HIGH-тени/деревья/импостеры/декали (`=2`)** (тени больше не грузятся в 30 метрах перед капотом!).
  - Для 8-ядерников (7800X3D) убрано искусственное ограничение `SUBMIT_PREP_THREADS=2`, для 16-ядерников тоже включён `PROCESS_PRIORITY=above_normal`.

### 🚀 База `v62` (быстрый CPU `prep` `#443 c3/c4` + чистый `v58` ambient + `v26` + `#444` + `#441`)
- **Хирургический отбор PR `#443` по реальным A/B-цифрам:**
  - Вырезаны **ТОЛЬКО** проблемные графические коммиты: `c1` (`v27`, ломал инстансные колёса/деревья) и `c2` (`ambient/` DXC `cs_6_6` 32×32 тайлы, дававшие мелькающие квадраты на теле — `dxcompiler.dll`/`dxil.dll` больше не нужны!).
  - Полностью сохранены и проверены на A/B все CPU/HLE/стриминг-ускорения **`c3/c4`**: `lock-free seqlock` в `shadow.rs`, параллельный `refresh_each_spawn` + `pure_given` в `refresh.rs`, шардированная `xmem/soft.rs` + zero-copy `visit_read_all`, оптимизированный `rec.rs`/`send_stage.rs`/`prep.rs`, `SPLIT_BUFFER_BARRIERS` + `MERGE_PRE_SYNC` и **NoRT `XboxBvhBuilder` HLE-заглушка** (`0` dropped `builder`!).
  - **Доказанный A/B-эффект (`v61` → `v62`, `fixed-ab-v2.toml`, одинаковые `Vol=1`, `MipDrop=1`, `11.2 ГБ` VRAM):**
    - Тяжёлый CPU `prep` (`>= 6k` draws): **`19.5 ms` → `10.7 ms`** (**`2.52` → `1.22 ms` на 1k draws, `-51.6%`!!** — на `11 413` draws всего **`8.0 ms` prep**!)
    - Кадры `>50 ms` (`gt50`): **`39` → `4` (`-90%`!)**
    - Фризы `>100 ms` (`gt100`): **`21` → `1` (`-95%`!)**, `max_ms`: **`1 957.9 ms` → `211.7 ms`** (`43.0 ms` в `city_shade_cruise`!)
    - `SlowFrame` хитчи: **`56` → `15` (`-73%`!)**
    - `1% Low` в поездке: **`downtown_cruise` `4.8` → `22.9 FPS`**, **`city_shade_cruise` `1.3` → `24.5 FPS`**!
- **Умный автопрогрев при нажатии «ИГРАТЬ»:** лаунчер проверяет реальный размер `host-pipelines-*.bin` (`>= 100 КБ`) и точный SHA-256 хэш `.translator` против `shaders\last-build.txt` — при обновлении сборки сам один раз догреет пайплайны до старта игры.
- **Фиксы стабильности, фризов и звука (`#444` + `#441` + `larp #5132`):** сон `WaitOnAddress` после 50 мкс (убирает редкие 2.4–3с фризы), дедупликация компиляции шейдеров в прогреве, защита аудио-конволюции от `NaN/Inf`-щелчков.
- **Тюнинг потоков для 8-ядерных CPU (`Ryzen 7 7800X3D` / 8c/16t):** `THIN_THREADS` `8 → 5`, `THIN_SPLIT=0`, `SUBMIT_PREP_THREADS` `3 → 2`, `PROCESS_PRIORITY=above_normal` (при `DSTORAGE_PRIORITY=below`).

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
