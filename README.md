<div align="center">

# 🇷🇺 ReVIctory-RU — Russian Community Edition 🇷🇺

**Оптимизированная PGO-сборка, оригинальные HWRT/FSR-патчи и WPF-лаунчер с встроенным A/B Автобенчем**  
*Russian community PGO build, original HWRT/FSR engine patches & WPF Auto-Bench Launcher based on ReVIctory `v0.10.0`*

[![Release](https://img.shields.io/badge/Release-v54%20PGO%20(v0.10.0)-00E5C0?style=for-the-badge)](https://github.com/ilgusmanoff/ReVIctory-RU/releases)
[![Made in Russia](https://img.shields.io/badge/%F0%9F%87%B7%F0%9F%87%BA%20Made%20in-Russia-D52B1E?style=for-the-badge)](https://github.com/ilgusmanoff/ReVIctory-RU)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-FF2A85?style=for-the-badge)](LICENSE)
[![Platform](https://img.shields.io/badge/Windows%20x64-RDNA4%20%7C%20RDNA3%20%7C%20RTX-2B3A67?style=for-the-badge)](#)

---

<p align="center">
  <img src="launcher/assets/launcher-home.png" alt="ReVIctory RU Launcher — Home" width="820" />
</p>

</div>

> **Legal notice & asset policy / Правовая информация:** This repository contains **no copyrighted game files, proprietary code, encryption keys, assets, or DRM circumvention tools**. You must supply your own lawfully obtained copy of the title. ReVIctory-RU is an independent open-source compatibility & optimization fork distributed under **GPL-3.0** and is not affiliated with, endorsed by, or sponsored by any console manufacturer, game developer, or publisher.  
> Оригинальный README апстрима сохранён в [launcher/assets/UPSTREAM-README.md](launcher/assets/UPSTREAM-README.md).

---

## 🇷🇺 Что нового и оригинального в ReVIctory-RU (`v54 · v0.10.0`)

Русское комьюнити тоже в гонке за лучший порт — вся сборка вылизана на реальном железе (**Ryzen 9 7950X + RX 9070 XT 16 GB** и **Ryzen 7 7800X3D + RX 7900 XTX 24 GB**) через жёсткие детерминированные A/B-тесты по фиксированным координатам!

### ⚙️ Оригинальные патчи движка (`victory.exe`, Rust)
- **Разделённые пайплайн-библиотеки `No-RT` / `DXR 1.1 RT` (`-hwrt.bin`)** ([library.rs](crates/victory-gpu/src/pipeline/library.rs))  
  В апстриме оба режима пишут в один `host-pipelines-*.bin` и затирают кэш друг другу при каждом переключении. У нас `No-RT` (`-0.bin`) и `DXR_RT` (`-0-hwrt.bin`) хранятся отдельно — переключение мгновенное (~7 сек прогрева, `0` потерь).
- **Произвольный масштаб рендера `VICTORY_FSR_SCALE` (`0.40–1.00`) + выравнивание кратно 8 (`VICTORY_FFX_RENDER_ALIGN=8`)** ([fsr_4k.rs](apps/victory/src/fsr_4k.rs))  
  Точный выбор масштаба (`0.67 / 0.75 / 0.85 / 1.00 Натив AA`) вместо жёстких пресетов, с авто-выравниванием сторон кратно 8 (`2560×1072` на 3440×1440) для корректной работы cloud compute-пасса.
- **Свежие фиксы стабильности сверху `v0.10.0`:**
  - `7c22cff` + `faa3fc5` + `88e5e59`: фикс вылетов DXR RT `0x887A0006` (`RayQuery Proceed cap = 512`, `pin TLAS BlasRefs`, защита `BLAS build/revoke`, sanitize-барьеры).
  - PR `#382`: исключение null/buffer/TLAS SRV из texture views + обработка generation 0.
  - PR `#383`: защита от битой последней строки в `static-samplers.txt`.
- **Чистый LLVM PGO-билд (`-Ctarget-cpu=x86-64-v3`, БЕЗ `--features diagnostics`)** — без оверхеда диагностических аллокаторов и хуков, совместим со всеми современными x86-64 CPU (Zen 3 / Zen 4 / Zen 5 / Intel 12–14th gen).

### 🖥️ Собственный WPF-лаунчер ([launcher/Victory-Launcher.ps1](launcher/Victory-Launcher.ps1))
<p align="center">
  <img src="launcher/assets/launcher-system.png" alt="ReVIctory RU Launcher — Auto-Bench & System" width="820" />
</p>

- **Автодетект железа:** CPU / потоки / RAM / GPU / VRAM / разрешение (21:9, 4K TV, 2K, 1080p) с автопрофилями под **AMD RDNA 4 (RX 9070 XT)**, **AMD RDNA 3 (RX 7900 XTX 24 GB)** и **NVIDIA RTX 30/40/50**.
- **A/B-найденные умные барьеры:**
  - `VICTORY_JOIN_BARRIERS=1`, `VICTORY_JOIN_BARRIERS_MORE=1`, `VICTORY_JOIN_CLAMP_BARRIERS=1`, `VICTORY_JOIN_BORROW=0`
  - **No-RT:** `VICTORY_NARROW_BARRIERS=1` (**+22 FPS** в тяжёлом `downtown`!)
  - **DXR 1.1 RT:** `VICTORY_NARROW_BARRIERS=0` (**+10.8 FPS** в RT!)
- **Специальные фиксы для RDNA 3 (RX 7900 XTX / 7800 XT):**
  - `VICTORY_LDS_BOUNDS=1` (фикс артефактов освещения/одежды на RDNA 3), чистый нативный `FSR 3.1` без 4× пересветов, адекватный RT-профиль (`0.75 + mild`), `VICTORY_DSTORAGE_PRIORITY=below` (убирает щелчки звука на старте).
- **Иконки клавиатуры и мыши из коробки (`VICTORY_PROMPTS=auto`)** + живой выбор стиля в `F1 → Display → Button prompts` (`Auto / Keyboard / PlayStation / Xbox`), бинды колеса и `Mouse 4/5` (`#368/#369`), штатный `HUD-less` для AMD FrameGen (субтитры не трясутся!).
- **Встроенный Автобенч (Fixed-Spot A/B Benchmark)** во вкладке **«Система»**:
  - `▶ Бенч (текущие)` · `▶ A/B: No-RT vs DXR RT` · `▶ A/B: Масштаб (Scale)`
  - Гоняет фиксированные точки `motel` + `downtown` (12:00 Солнечно, `idle 10с` + `езда 12с` на 67 mph), считает `Avg FPS`, `1% low`, `p95`, `p99`, `max`, `>50ms`, `>100ms`, A/B-дельту и позволяет в 1 клик скопировать отчёт или залить его вместе с логами на `gofile.io`.
- **1-клик утилиты:** прогрев обоих кэшей (`No-RT + RT`), переключатель **HVCI / VBS**, твики травы/теней, интеграция с **Apollo 4K** для стриминга на ТВ.

---

## 📊 Живые A/B-бенчмарки (`v54 PGO · v0.10.0`)

Тестовый стенд: **AMD Ryzen 9 7950X + Radeon RX 9070 XT 16 GB · 3440×1440 (21:9) HDR10 · FSR 4.1.2 (0.75, 2560×1072) + Async FG**  
Методика: детерминированный фиксированный маршрут (`motel` + `downtown`, `12:00`, `weather=0`, `idle 10s` + `cruise 12s @ 30 m/s`).

| Режим / Версия | `motel_idle` | `motel_cruise` | `downtown_idle` | `downtown_cruise` | Фризы `>50ms / >100ms` |
|---|---:|---:|---:|---:|---:|
| 🇷🇺 **v54 No-RT (`v0.10.0` + умные барьеры)** | **70.1 FPS** (`p1=40.9`, `max=25.9ms`) | **56.1 FPS** (`p1=32.7`, `max=38.3ms`) | **64.9 FPS** (`p1=39.5`, `max=27.5ms`) | **50.6 FPS** (`p1=27.4`, `max=39.4ms`) | **`0 / 0` ВО ВСЕХ 4 ТОЧКАХ!** |
| v53 No-RT (`v0.9.0`) | 63.9 FPS | 47.0 FPS | 42.6 FPS | 38.6 FPS | 2 / 0 |
| 🇷🇺 **v54 DXR 1.1 RT (`NARROW_BARRIERS=0`)** | **55.9 FPS** (`p1=39.9`, `gt50=0`) | **43.1 FPS** (`p1=27.3`, `gt50=0`) | **35.9 FPS** (`p1=18.6`, `gt100=0`) | **27.5 FPS** *(11.4 GB VRAM cap)* | **в 4.5× меньше фризов vs v53** |
| v53 DXR 1.1 RT *(в тех же условиях VRAM)* | 47.4 FPS | 37.3 FPS | 34.2 FPS (`p1=7.3`) | 26.0 FPS | 39 / 4 |

---

## 🚀 Быстрый старт / Quick Start

1. Скачай готовый архив из раздела **[Releases](https://github.com/ilgusmanoff/ReVIctory-RU/releases)** (`ReVIctory-RU-v54-PGO.zip`) и распакуй в чистую папку (например `D:\ReVIctory-RU`).
2. Запусти **`Victory-Launcher.cmd`**.
3. Во вкладке **«Система»** нажми **«Выбрать...»** и укажи исполняемый файл твоей легальной копии тайтла.
4. Выбери профиль экрана и режим (**Макс FPS** или **Ray Tracing**) и жми **`▶ ИГРАТЬ`**!
   - Первый запуск 1 раз переведёт кэш шейдеров `v26` (~1.5 мин) и прогреет пайплайны (~30–60 сек). Все последующие запуски — мгновенные.
   - Горячие клавиши в игре: `F1` — меню настроек (включая стиль иконок `Display → Button prompts`), `F2` / `~` — захват ПК-мыши, `F12` — Borderless/Окно.

### Сборка из исходников (PGO Release)
```powershell
# Требуется Rust (stable MSVC) и профиль PGO (опционально)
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
