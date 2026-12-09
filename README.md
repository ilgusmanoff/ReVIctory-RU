<div align="center">

# 🇷🇺 ReVIctory-RU — Russian Community Edition 🇷🇺

**Оптимизированная PGO-сборка `v57`, оригинальный фикс 110ms фризов загрузки (`title_cheats`), HWRT/FSR-патчи, Shared Heaps и WPF-лаунчер с Автобенчем**  
*Russian community PGO build, original boot-hitch & HWRT/FSR engine patches & WPF Auto-Bench Launcher based on ReVIctory `v0.10.0`*

[![Release](https://img.shields.io/badge/Release-v57%20PGO%20(v0.10.0)-00E5C0?style=for-the-badge)](https://github.com/ilgusmanoff/ReVIctory-RU/releases)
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

## 🇷🇺 Что нового и оригинального в ReVIctory-RU (`v57 · v0.10.0`)

Русское комьюнити тоже в гонке за лучший ПК-порт — каждая версия проверена живыми детерминированными A/B-тестами по фиксированным координатам на реальном железе (**Ryzen 9 7950X + RX 9070 XT 16 GB** и **Ryzen 7 7800X3D + RX 7900 XTX 24 GB**)!

### 🆕 Оригинальные фиксы релиза `v57` (эксклюзив ReVIctory-RU!)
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

## 📊 Живые A/B-бенчмарки (`v57` vs `v56` vs `v55`)

Тестовый стенд: **AMD Ryzen 9 7950X + Radeon RX 9070 XT 16 GB · 3440×1440 (21:9) · FSR 4.1.2 (0.75 → 2560×1072) + Async FG ×2 + CAS 0.35**  
Методика: детерминированный фиксированный маршрут (`motel` + `downtown`, `12:00`, `weather=0`, `idle 10s` + `cruise 12s @ 30 m/s`), парные прогоны в идентичной нагрузке VRAM.

| Режим / Версия | `motel_idle` | `motel_cruise` | `downtown_idle` | `downtown_cruise` | Фризы `>50ms / >100ms` & Итог |
|---|---:|---:|---:|---:|---|
| 🇷🇺 **v57 No-RT (`title_cheats` fix + `DRAWN_RESIDENCY=0`)** | **65.5 FPS** (`p1=37.9`, `gt50=0`) | **48.4 FPS** (`p99=31.7ms`) | **43.4 FPS** (`p1=31.4`, `gt50=0`) | **40.5 FPS** (`p99=39.7ms`, `gt100=0`) | **+12.6% `downtown_cruise` vs v56 · `0` boot-фризов!** 🔥 |
| 🇷🇺 **v57 DXR 1.1 RT (`title_cheats` fix + `SHARED_HEAPS=1`)** | **60.0 FPS** (**`p1=39.5`**, `gt50=0`) | **45.6 FPS** (**`p1=27.8`**, `gt50=0`) | **41.8 FPS** (`gt50=0`) | **37.7 FPS** (**`p1=19.2`**, `max=58.1ms`) | **Рекорд DXR RT (+18.8% vs v55 · `gt50=0` в 3/4 точках!)** 🔥 |
| v56 DXR 1.1 RT *(парный прогон)* | 58.0 FPS (`p1=33.3`) | 44.0 FPS | 40.8 FPS (`p1=30.3`) | 35.9 FPS (`p1=15.9`, `max=87.7ms`) | 5 / 0 |
| v56 No-RT *(парный прогон)* | 62.2 FPS (`p1=43.9`) | 46.8 FPS | 43.0 FPS | 36.0 FPS (`gt50=9`) | 9 / 0 |
| v55 DXR 1.1 RT *(парный прогон)* | 50.5 FPS (`p1=29.4`) | 45.9 FPS (`p1=23.7`) | 41.2 FPS | 36.9 FPS | 2 / 0 |
| 🇷🇺 **No-RT без фоновой нагрузки VRAM (чистый)** | **70.1 FPS** (`p1=40.9`, `max=25.9ms`) | **56.1 FPS** (`p1=32.7`, `max=38.3ms`) | **64.9 FPS** (`p1=39.5`, `max=27.5ms`) | **50.6 FPS** (`p1=27.4`, `max=39.4ms`) | **`0 / 0` ВО ВСЕХ 4 ТОЧКАХ!** |

---

## 🚀 Быстрый старт / Quick Start

1. Скачай готовый архив из раздела **[Releases](https://github.com/ilgusmanoff/ReVIctory-RU/releases)** (`ReVIctory-RU-v57-PGO.zip`) и распакуй в чистую папку (например `D:\ReVIctory-RU`).
2. Запусти **`Victory-Launcher.cmd`**.
3. Во вкладке **«Система»** нажми **«Выбрать...»** и укажи исполняемый файл твоей легальной копии тайтла.
4. Выбери профиль экрана и режим (**Макс FPS** или **Ray Tracing**) и жми **`▶ ИГРАТЬ`**!
   - Первый запуск 1 раз переведёт кэш шейдеров `v26` (~1.5 мин) и прогреет пайплайны (~30–60 сек). Все последующие запуски — мгновенные.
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
