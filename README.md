<div align="center">

# 🇷🇺 ReVIctory-RU — Russian Community Edition 🇷🇺

**PGO-сборка `v65.2 GOLD` — база `v0.10.0` + `larp #6286` (PresentX wait scope) + `larp #6291` (батчинг shadow retire) + `dstorage` retry backoff + `#3362` + `PHASE_QUEUE_WAIT` + `FSR Secondary LOD Bias & 16x AF` + `RDNA Mesh Wave32` + `DXR Skip Procedural & Hit Guard`**  
*Russian community PGO build (`v65.2 GOLD`): ReVIctory `v0.10.0` + `larp #6286` PresentX wait scope (incl. `behind.rs`) + `larp #6291` batched shadow retirement (`host::retire_many`) + `dstorage` extended transient OS retry backoff + `PHASE_QUEUE_WAIT` (`LIGHTING_FIRST` opt-in & order-preserving shift) + `#3362` fast-turn motion vectors + FSR secondary LOD bias & 16x AF + SM 6.6 `MESH_WAVE32` + DXR `SKIP_PROCEDURAL_PRIMITIVES` & committed-hit guard*

[![Release](https://img.shields.io/badge/Release-v65.2%20GOLD%20(v0.10.0)-00E5C0?style=for-the-badge)](https://github.com/ilgusmanoff/ReVIctory-RU/releases)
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

### 🌍 English Overview — What changed in `v65.2 GOLD`?

Every change in `v65.2 GOLD` passed **unit tests (54/54) + SHA-256-verified 4-arm ABBA benchmarks** on **Ryzen 9 7950X + RX 9070 XT 16 GB (3440×1440, FSR 4.1.2 Scale 0.85, DXR 1.1 `balanced`, VRS)**:

- **`v65.2` Streaming, Queue Sync & Shadow-Retire Stability Pack (0% shader/pipeline cache rebuild):**
  - **DirectStorage extended transient OS retry backoff** (`VGLALALA/vodka-rdna@add5f88a`, [dstorage.rs](crates/victory-hle/src/modules/dstorage.rs)): extends backoff `[2, 5, 10, 20, 50, 100, 300, 1000] ms` (~1.49 s total) on Windows transient resource refusals (`ERROR_NO_SYSTEM_RESOURCES 0x800705AA`, `ERROR_NOT_ENOUGH_MEMORY`, `ERROR_COMMITMENT_LIMIT`) to prevent `0x80000003` streaming crashes under heavy bursts.
  - **PresentX unmet-wait scope** (`larpcity/larp #6286`, [queue.rs](crates/victory-gpu/src/queue.rs), [behind.rs](crates/victory-gpu/src/queue/behind.rs)): scopes `PresentX` unmet-wait forcing strictly to the presenting queue on both direct and `VICTORY_SUBMIT_PREP=full` (`behind.rs`) paths so unrelated compute/copy queues are never forced past unmet waits.
  - **Batched idle shadow retirement** (`larpcity/larp #6291`, [shadow.rs](crates/victory-gpu/src/shadow.rs), [host.rs](crates/victory-gpu/src/host.rs)): adds `host::retire_many` (single lock + single allocation per 16 MiB chunk batch), early empty-list exit (skips OS RAM queries), and non-blocking dead-`CARDED` pruning.
  - **4-arm ABBA (`v65.1` → `v65.2`, identical spawn, 0 errors, 0 over-budget):** 4-spot mean **`48.88 → 49.32 FPS` (`+0.90%`)**, `1% low` **`35.35 → 36.02 FPS` (`+1.9%`)**, heavy streaming `downtown_cruise` **`40.64 → 42.47 FPS` (`+1.83 FPS` / `+4.5%`)**.
- **`v65.1` Stability & Sharpness Hotfix:**
  - **`VICTORY_LIGHTING_FIRST` deadlock fix:** a real-world 16-core hang dump (frame 48436) proved that swap-based promotion could push an earlier producer phase (`phase_id = 32`) behind its dependents (`phase 40/4/46/47`), deadlocking all 4 recording workers. `VICTORY_LIGHTING_FIRST` is now **OFF by default** (opt-in `=1` only) and uses an **order-preserving right-shift** instead of swap. `PHASE_QUEUE_WAIT` (wait instead of dropping on 128-slot ring full) remains ON by default.
  - **Texture sharpness & VRAM balance:** launcher updated to `VICTORY_VRAM_TARGET_PERCENT=83` / `VICTORY_TEXTURE_ROOM_PERCENT=88` (stops continuous eviction storms around 80–85% VRAM while keeping ~1.7 GB headroom) and stock `decalQuality=2` for crisp signs/newspapers.
- **Fast-camera full motion vectors (`larpcity #3362`)** — removes the title's ~330°/s camera turn clamp (`title+0x8752D4`, `VICTORY_TURN_LIMIT=1` opts out) so FSR / DLSS / Frame Generation keep full motion vectors on fast mouse flicks with zero ghosting/breakup.
- **Sharp FSR secondary LOD bias (`words[12]`) + `16x` AF floor on AMD dynamic samplers** (`VICTORY_SECONDARY_BIAS=0` / `VICTORY_ANISOTROPY=0` opt out, 0% shader/pipeline cache rebuild) — restores crisp mip selection under FSR (`-1.24` bias at Scale 0.85) with `0.0%` CPU overhead and `-33%` fewer `>50 ms` hitches.
- **RDNA 4 & DXR 1.1 Shader Pack** (all 64 title RT shaders / 381 lifted loops validated with `dxil.dll`, `0` errors):
  - `VICTORY_MESH_WAVE32=1` (enabled on AMD in launcher, from `SousaTrashBin/larp RC7`) — declares SM 6.6 `[WaveSize(32)]` on mesh shaders to lift RDNA 4 `.gs` occupancy.
  - `VICTORY_HWRT_SKIP_PROCEDURAL=1` (from `Edynu/larp-amd-rdna` / `Sousa RC6`) — ORs `RAY_FLAG_SKIP_PROCEDURAL_PRIMITIVES (0x200)` into all lifted DXR `RayQuery` loops.
  - `VICTORY_HWRT_HIT_GUARD=1` (from `VGLALALA/vodka-rdna`) — branches on `CommittedStatus() == COMMITTED_TRIANGLE_HIT` before reading committed triangle barycentrics / front-face, fixing DXR spec-violating miss reads (interior black flashes).
  - **Warm-cache ABBA win: `+1.43 FPS` (`+3.19%`), `1% low` `+1.78 FPS`, GPU-bound `motel_idle` up to `56.37 FPS`.**
- **Also tested & explicitly rejected** (proven neutral or slower on ABBA): `VICTORY_UP_QUEUE=0` / `COPY_ON_GRAPHICS` (`-2.66%`), `NtSetTimerResolution 500 us` (`-1.66%`), AVX2 `safecopy` + `diff_constants` (`+5%` CPU `prep` regression).

Run **`launcher/Victory-Launcher.cmd`** (or build from source below).

---

## 🇷🇺 Что нового в `v65.2 GOLD`

Каждое изменение прошло **юнит-тесты (54/54) + 4-проходные ABBA-замеры с проверкой SHA-256** на стенде **Ryzen 9 7950X + RX 9070 XT 16 GB · 3440×1440 · FSR 4.1.2 (Scale 0.85) · DXR 1.1 `balanced` · VRS · Agility SDK 1.621**.

### ⚡ Оптимизации движка (`victory.exe`, Rust)
1. **Пакет стабильности стриминга, очередей и теневых буферов (`v65.2`, `0%` пересборки кэша):**
   - **DirectStorage retry backoff** ([dstorage.rs](crates/victory-hle/src/modules/dstorage.rs), порт `VGLALALA/vodka-rdna@add5f88a`): расширенная шкала повторов `[2..1000] мс` (~1.49 с) при временных отказах ресурсов Windows (`0x800705AA ERROR_NO_SYSTEM_RESOURCES` и др.) — защищает от вылетов `0x80000003` на пиках стриминга.
   - **Ограничение форса `PresentX` одной очередью (`larpcity/larp #6286`)** ([queue.rs](crates/victory-gpu/src/queue.rs), [behind.rs](crates/victory-gpu/src/queue/behind.rs)): при `PresentX` с незакрытым ожиданием форсируется только сама презентующая очередь (исправлено и для прямого пути, и для продового `VICTORY_SUBMIT_PREP=full` в `behind.rs`) — соседние compute/copy-очереди больше не проталкиваются преждевременно.
   - **Батчинг освобождения shadow-буферов (`larpcity/larp #6291`)** ([shadow.rs](crates/victory-gpu/src/shadow.rs), [host.rs](crates/victory-gpu/src/host.rs)): `host::retire_many` (один lock на пачку по 16 МБ), ранний выход без системных вызовов при пустом списке и неблокирующая очистка `CARDED`.
   - **Чистый 4-прогонный ABBA (`v65.1` → `v65.2`):** средний FPS **`48.88 → 49.32` (`+0.90%`)**, `1% low` **`35.35 → 36.02` (`+1.9%`)**, тяжёлый стриминг `downtown_cruise` **`40.64 → 42.47` (`+1.83 FPS` / `+4.5%`)**, `0 ERROR`, `0 OVER BUDGET`.
2. **`PHASE_QUEUE_WAIT` + хотфикс дедлока `LIGHTING_FIRST` (`v65.1`)** ([phase_hooks.rs](apps/victory/src/phase_hooks.rs), порт из `Edynu/larp-amd-rdna` + `VictoryX-dev/Revive #94`):
   - Перехватывает 3 проверки переполнения 128-слотового кольца параллельных render-фаз: при заполнении ждёт слот вместо молчаливого сброса задач (убирает 30-секундные зависания watchdog; откат `VICTORY_PHASE_QUEUE_WAIT=0`).
   - **Хотфикс `v65.1`:** анализ реального дампа зависания на 16-ядерном CPU (кадр 48436) показал, что swap в `LIGHTING_FIRST` может закинуть фазу-продюсер `phase_id = 32` позади зависимых задач `40/4/46/47`, вешая все 4 воркера. В `v65.1` `VICTORY_LIGHTING_FIRST` **выключен по умолчанию** (только явный opt-in `=1`), а внутри `swap` заменён на сохраняющий порядок сдвиг (`shift_promote_to_head`) с юнит-тестом.
   - В лаунчере обновлена VRAM-политика (`83 / 88%` вместо `78 / 85%`, убирает лишнюю эвикцию текстур на 80–85% VRAM) и возвращён стоковый `decalQuality=2` для чётких газет и вывесок.
3. **Полные векторы движения камеры при быстрых поворотах (`#3362`)** ([phase_hooks.rs](apps/victory/src/phase_hooks.rs), порт из `hawttawtyprincess/CNF-KittyGasm`):
   - Снимает консольный лимит поворота ~330°/с (`title+0x8752D4`, откат `VICTORY_TURN_LIMIT=1`) — FSR 4 / DLSS / Frame Generation получают полные motion vectors на резких разворотах мышью без шлейфов и рассыпания персонажей.
4. **Чёткие текстуры под FSR (`words[12]` Secondary LOD Bias) + `16x` AF на AMD** ([sampler.rs](crates/victory-gpu/src/sampler.rs), [descriptor/host.rs](crates/victory-gpu/src/descriptor/host.rs)):
   - Учитывает консольный вторичный LOD-bias апскейлера (`-1.24` при Scale 0.85) и поднимает анизотропную фильтрацию динамических сэмплеров AMD до `16x`, не трогая статические сэмплеры (**`0%` пересборки кэша**, `0.0%` нагрузки на CPU, `gt50` `-33%`; откат `VICTORY_SECONDARY_BIAS=0` / `VICTORY_ANISOTROPY=0`).
5. **Пакет RDNA 4 & DXR 1.1 шейдеров** ([emit/mod.rs](crates/victory-shader/src/emit/mod.rs), [lower/mod.rs](crates/victory-shader/src/emit/lower/mod.rs), [rayquery.rs](crates/victory-shader/src/emit/lower/rayquery.rs), [shader_cache.rs](crates/victory-gpu/src/shader_cache.rs)):
   - **`VICTORY_MESH_WAVE32=1`** (включён на AMD в лаунчере, из `SousaTrashBin/larp RC7`) — SM 6.6 `[WaveSize(32)]` на mesh-шейдерах поднимает occupancy `.gs` на RDNA 4.
   - **`VICTORY_HWRT_SKIP_PROCEDURAL=1`** (из `Edynu/larp-amd-rdna` / `Sousa RC6`) — добавляет `RAY_FLAG_SKIP_PROCEDURAL_PRIMITIVES (0x200)` в DXR `RayQuery`, убирая мёртвые ветки процедурных примитивов.
   - **`VICTORY_HWRT_HIT_GUARD=1`** (из `VGLALALA/vodka-rdna`) — ветка `CommittedStatus() == 1` перед чтением `Barycentrics` и `FrontFace` (исправляет чтение мусора на промахах DXR и чёрные вспышки в помещениях).
   - **Валидация:** все **64 реальных RT-шейдера** (381 поднятый DXR-цикл) прошли `dxil.dll` с **`0` ошибок**.
   - **ABBA на горячих кэшах:** **`+1.43 FPS` (`+3.19%`)**, `1% low` **`+1.78 FPS`**, пик `motel_idle` **`56.37 FPS`**, `0 ERROR`, `0 OVER BUDGET`, пик VRAM **`79%`**.
6. **Всё из `v64 GOLD` сохранено:** база `v0.10.0` + `PR #482` host/CPU (без DXIL `v27–v52`) + `PR #419` + `larp #3635` (4-поточный detile) + `larp P0-10` + раздельные библиотеки `No-RT` / `DXR RT` + VRAM-политика `83/88` и `BAR 512 / CARD_BUFFERS 1024`.

### ❌ Проверено и отброшено на честном ABBA
- `VICTORY_UP_QUEUE=0` (`COPY_ON_GRAPHICS` из Sousa RC7): `-2.66%` (гибридный `VICTORY_UP_QUEUE=1` с порогом `256 KiB` в `ReVIctory` быстрее).
- `NtSetTimerResolution 500 мкс`: `-1.66%` / без выигрыша против штатной 1 мс.
- AVX2 `safecopy` + `diff_constants`: `+4.5%..+5.6%` регрессия CPU `prep` на Zen 4 + RDNA 4.

---

## 📊 Бенчмарк `v65.2 GOLD` (4-проходный SHA-256 ABBA, `16:30`, реальные кадры без генерации)

Стенд: **Ryzen 9 7950X + RX 9070 XT 16 GB · 3440×1440 · FSR 4.1.2 Scale 0.85 (2904×1216) · DXR 1.1 `balanced` · VRS · LOD 0.75/1.60 · VRAM 83/88 · decalQuality=2 · Agility SDK 1.621**  
*(с Async Frame Generation ×2 на экране ~×2 от цифр ниже)*:

| Сборка (среднее по 2 прогонам ABBA) | `motel_idle` | `motel_cruise` | `downtown_idle` | `downtown_cruise` | Средний FPS (4 точки) | 1% low | Пик VRAM |
|---|---:|---:|---:|---:|---:|---:|---:|
| `v65.1 GOLD` (`GOLD v7.1`) | 58.56 | 49.65 | 46.69 | 40.64 | **48.88** | 35.35 | 84% |
| **`v65.2 GOLD` (`GOLD v7.2`)** | **58.31** | **49.39** *(1% low +2.96)* | **47.12** *(+0.44)* | **42.47** *(+1.83 / +4.5%)* | **49.32** *(+0.90%)* | **36.02** *(+0.67)* | **83%** |

---

## 🚀 Быстрый старт / Quick Start

1. Скачай архив **`ReVIctory-RU-v65.2-GOLD.zip`** из **[Releases](https://github.com/ilgusmanoff/ReVIctory-RU/releases)** (портативная PGO-сборка `x86-64-v3`, работает на всех CPU Intel Haswell+ / AMD Zen 1–5) или собери из исходников.
2. Запусти **`Victory-Launcher.cmd`** (или **`launcher/Victory-Launcher.cmd`** из репозитория).
3. Во вкладке **«Система»** нажми **«Выбрать...»** и укажи исполняемый файл своей легальной копии тайтла.
4. Выбери профиль экрана и режим (**Макс FPS** или **Ray Tracing**) и жми **`▶ ИГРАТЬ`**.
   - Первый запуск `v65` переведёт шейдеры с новыми RDNA 4 / DXR флагами и прогреет пайплайны (~2 мин), дальше — мгновенный старт.
   - В игре: `F1` — меню настроек, `F12` — Borderless/Окно.

### Сборка из исходников (Release)
```powershell
$env:RUSTFLAGS = '-Ctarget-cpu=x86-64-v3'
cargo build --release -p victory
# НЕ добавляйте --features diagnostics для игровых сборок!
```

<details>
<summary>📜 История версий <code>v56–v64</code></summary>

- `v64 GOLD` — ребейз на `v0.10.0` + `PR #482` host/CPU + `PR #419` + `larp #3635` (4-поточный detile) + `larp P0-10` + раздельный кэш No-RT/DXR + VRAM `78/85`.
- `v63` — анти-фриз пакет `#451` + `#453` + `#456` + `#464` AVX2, фикс HIGH-теней и LOD.
- `v62` — быстрый CPU `prep` из `#443 c3/c4`, чистый ambient `v58`, геометрия `v26`, `#444`, `#441`.
- `v61` — NoRT `XboxBvhBuilder` заглушка, `#444`, `#441`, `larp #5132`.
- `v58` — полноцветные тени No-RT (`NORT_PRUNE=0`), Async Compute `#433` / Sched `#431` / VRR `#432`, Автобенч v2.
- `v57` — фикс 110-мс фризов на загрузке в `title_cheats`, `DRAWN_RESIDENCY=0`, раскладка `bin\`.
- `v56` — `#417` Shared Heaps, `#386`, `#416`, `#414`, `#403`, `#398`, `#404`, `#401`, `#413`.

Исходники этих версий доступны по тегам `v56-ru` … `v64-ru`.
</details>

---

## 🙏 Благодарности & Лицензия / Credits & License

- Огромный респект авторам оригинального **[ReVIctory](https://github.com/ReTerryDavis/ReVIctory)** и всему open-source сообществу (`Edynu/larp-amd-rdna`, `VictoryX-dev/Revive`, `SousaTrashBin/larp`, `hawttawtyprincess/CNF-KittyGasm`, `VGLALALA/vodka-rdna`, `larp`, `VIctory-xmem`).
- Распространяется под лицензией **GNU General Public License v3.0** ([LICENSE](LICENSE)).

<div align="center">
  <b>🇷🇺 Сделано в России с любовью к высокому FPS и нулевым фризам 🇷🇺</b>
</div>
