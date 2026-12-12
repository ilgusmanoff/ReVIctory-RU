<div align="center">

# 🇷🇺 ReVIctory-RU — Russian Community Edition 🇷🇺

**PGO-сборка `v64 GOLD` — новая база: `v0.10.0` + `PR #482` (без сломанных DXIL-пассов) + `PR #419` + `larp #3635` 4-поточный detile + `larp P0-10`, VRAM-лимиты `78/85` (`0 OVER BUDGET` за 100 минут DXR RT)**  
*Russian community PGO build (`v64 GOLD`): new base on ReVIctory `v0.10.0` + PR #482 host/CPU fixes (DXIL v27–v52 excluded), PR #419 coalesced detile, larp #3635 4-thread banded detile, larp P0-10 allocation trims, separate No-RT / DXR pipeline libraries, VRAM target 78% / texture room 85%*

[![Release](https://img.shields.io/badge/Release-v64%20GOLD%20(v0.10.0)-00E5C0?style=for-the-badge)](https://github.com/ilgusmanoff/ReVIctory-RU/releases)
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

### 🌍 English Overview — What changed in v64?

`v64 GOLD` is a **re-based** build. The `v56–v63` line stacked many upstream PRs; after long live sessions we rebuilt the fork on a cleaner base and kept **only changes that won paired A/B runs** on real hardware:

- **PR #482 host/CPU part** — removes `VirtualProtect` storms in watch / soft-remap, bounds present waits, flushes the pipeline library early. Its DXIL passes `v27–v52` are **excluded** (they break instanced trees/wheels on RDNA 4).
- **PR #419** coalesced detile strips + **larp #3635** — large (`>= 16 MiB`) detiles split into row bands on up to 4 threads with a process-wide budget of 3 helpers (ABBA: **+1.7 FPS average**, `downtown_idle` 1% low **+5 FPS**, `downtown_cruise` frames `>50 ms`: **2 → 0**).
- **larp P0-10** micro-allocation trims (won 4/4 benchmark spots).
- **Separate No-RT / DXR pipeline libraries** (`-0.bin` / `-0-hwrt.bin`) — switching modes no longer wipes the other cache.
- **Launcher VRAM policy** — `VICTORY_VRAM_TARGET_PERCENT=78`, `VICTORY_TEXTURE_ROOM_PERCENT=85`, `VICTORY_WINDOWS_BAR_MB=512`, `VICTORY_CARD_BUFFERS_MB=1024`: fixes the `105% OVER BUDGET` that appeared after ~40 min of DXR RT on 16 GB cards (`0 OVER BUDGET` and peak `89%` VRAM in a 100-minute session).

Run **`launcher/Victory-Launcher.cmd`** (or build from source, see below).

---

## 🇷🇺 Что нового в `v64 GOLD`

Проверено живыми A/B-прогонами (схема `A → B → B → A`) и долгими игровыми сессиями на **Ryzen 9 7950X + RX 9070 XT 16 GB, 3440×1440**.

### 🧱 Новая база движка (`victory.exe`, Rust)
- **`PR #482` — только host/CPU-часть:** убраны шторма `VirtualProtect` в watch/soft-remap, ограничены ожидания present, библиотека пайплайнов сбрасывается на диск раньше. DXIL-пассы `v27–v52` **не включены** — на RDNA 4 они ломают инстансные деревья и колёса.
- **`PR #419`** — объединённые (coalesced) 64-байтные полосы при детайлинге текстур.
- **`larp #3635`** — крупные текстуры (`>= 16 МБ`, 4K mip 0 и 3D-текстуры) детайлятся полосами строк на 4 потоках, общий лимит — 3 помощника на весь процесс ([texture.rs](crates/victory-formats/src/texture.rs), `74/74` юнит-тестов).
- **`larp P0-10`** — срезаны микро-аллокации в `draw.rs`, `finals.rs`, `gameinput.rs`, `hid.rs` (победа в 4 из 4 точек бенча).
- **Раздельные библиотеки пайплайнов `No-RT` / `DXR RT`** (`-0.bin` / `-0-hwrt.bin`, [library.rs](crates/victory-gpu/src/pipeline/library.rs)) — переключение режимов больше не затирает кэш второго режима.

### 🖥️ Лаунчер ([launcher/Victory-Launcher.ps1](launcher/Victory-Launcher.ps1))
- **VRAM-политика для 16 ГБ карт:** `VRAM_TARGET 78%` / `TEXTURE_ROOM 85%` — раньше текстуры раздувались до `93%`, и при всплеске DXR через ~40 минут ловился `105% OVER BUDGET` (present `10–14 мс`). Теперь за 100 минут: **`0 OVER BUDGET`, пик `89%`**.
- **`WINDOWS_BAR_MB=512` + `CARD_BUFFERS_MB=1024`:** при `BAR >= 1024` код `PR #482` раздувал окно до `3 ГБ`. Минус **`2.2 ГБ`** буферов → больше места под текстуры и лучше 1% low.
- **DXR RT:** пресет `balanced`, `SHADER_OPT=255`, `JOIN_BORROW=1`; **VRS** (`VICTORY_VRS=1`) больше не сбрасывается интерфейсом.
- **LOD `Mild`:** `LOD_SCALE 0.75 / SMALL_CULL 1.60` без `MIP_DROP`.
- `victory.exe` запускается с приоритетом `AboveNormal`; `VICTORY_WARM_LIBRARY=1` только на NVIDIA (на RDNA 4 он вешал прогрев).
- **Лаунчер больше не ест CPU во время игры:** анимированный прогресс-бар выключается перед стартом, процесс лаунчера завершается при закрытии окна (раньше оставался невидимый процесс). Окно рисуется программно (нет чёрного окна на мульти-GPU / виртуальных дисплеях).

### ⚠️ Что убрано по сравнению с `v63`
В новой базе **нет** `#451`, `#453`, `#456`, `#464`, `#431–#433` (Async Compute / Sched / VRR), `#417` (Shared Heaps), `#401` (freeze-report) и `#413` (`pack-export/import`). Тумблеры лаунчера `CAS`, `Ночной свет теней`, `Компактный HUD`, `Байпас реверб` в этой базе пока ни на что не влияют.

---

## 📊 Бенчмарк `v64 GOLD` (Автобенч, `16:30`, без генерации кадров)

Стенд: **Ryzen 9 7950X + RX 9070 XT 16 GB · 3440×1440 · FSR 4.1.2 Scale 0.85 (2904×1216) · DXR 1.1 `balanced` · VRS · LOD 0.75/1.60 · Agility SDK 1.621**  
Среднее по 4 прогонам (реальные кадры, с Async FG ×2 на экране примерно вдвое больше):

| Точка | Средний FPS | 1% low | 
|---|---:|---:|
| `motel_idle` | **53.5** | 47.3 |
| `motel_cruise` | **46.7** | 27.4 |
| `downtown_idle` | **44.1** | 37.5 |
| `downtown_cruise` | **40.5** | 20.3 |

Живая игровая сессия 100 минут (DXR RT + Async FG ×2): **~76 FPS на экране (37.8 реальных)**, `0 ERROR`, `0 OVER BUDGET`, пик VRAM `89%`.

---

## 🚀 Быстрый старт / Quick Start

1. Собери `victory.exe` из исходников (ниже) или возьми архив из **[Releases](https://github.com/ilgusmanoff/ReVIctory-RU/releases)**.
2. Запусти **`launcher/Victory-Launcher.cmd`** (лаунчер ищет `bin\victory.exe`, `victory.exe` или `target\release\victory.exe`).
3. Во вкладке **«Система»** нажми **«Выбрать...»** и укажи исполняемый файл своей легальной копии тайтла.
4. Выбери профиль экрана и режим (**Макс FPS** или **Ray Tracing**) и жми **`▶ ИГРАТЬ`**.
   - Первый запуск переведёт шейдеры и прогреет пайплайны (несколько минут), дальше — быстро.
   - В игре: `F1` — меню настроек, `F12` — Borderless/Окно.

### Сборка из исходников (Release)
```powershell
$env:RUSTFLAGS = '-Ctarget-cpu=x86-64-v3'
cargo build --release -p victory
# НЕ добавляйте --features diagnostics для игровых сборок!
```

<details>
<summary>📜 История версий <code>v56–v63</code> (прошлая база)</summary>

- `v63` — анти-фриз пакет `#451` + `#453` + `#456` + `#464` AVX2, фикс HIGH-теней и LOD.
- `v62` — быстрый CPU `prep` из `#443 c3/c4`, чистый ambient `v58`, геометрия `v26`, `#444`, `#441`.
- `v61` — NoRT `XboxBvhBuilder` заглушка, `#444`, `#441`, `larp #5132`.
- `v58` — полноцветные тени No-RT (`NORT_PRUNE=0`), Async Compute `#433` / Sched `#431` / VRR `#432`, Автобенч v2.
- `v57` — фикс 110-мс фризов на загрузке в `title_cheats`, `DRAWN_RESIDENCY=0`, раскладка `bin\`.
- `v56` — `#417` Shared Heaps, `#386`, `#416`, `#414`, `#403`, `#398`, `#404`, `#401`, `#413`.

Исходники этих версий доступны по тегам `v56-ru` … `v63-ru`.
</details>

---

## 🙏 Благодарности & Лицензия / Credits & License

- Огромный респект авторам оригинального **[ReVIctory](https://github.com/ReTerryDavis/ReVIctory)** и всему open-source сообществу (`larp`, `larp-amd`, `VIctory-xmem`, `MiniXS`).
- Распространяется под лицензией **GNU General Public License v3.0** ([LICENSE](LICENSE)).

<div align="center">
  <b>🇷🇺 Сделано в России с любовью к высокому FPS и нулевым фризам 🇷🇺</b>
</div>
