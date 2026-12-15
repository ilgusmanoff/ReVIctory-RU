<div align="center">

# 🇷🇺 ReVIctory-RU — Russian Community Edition 🇷🇺

**PGO-сборка `v65.8 GOLD` — база `v0.10.0` + `meshexact` точные динамические `setMeshOutputCounts` (`+1.15%`, 4/4 точек, `downtown_idle +2.31%`, `gt50 -22%`) + 4-слотовый HUD-less буфер Async FG ×2 + `#483/#484/#487` + `clamp_tmin` DXR + `#499/#500` + чёткая листва RT + HDR10 FG ×2**  
*Russian community PGO build (`v65.8 GOLD`): ReVIctory `v0.10.0` + `meshexact` dynamic per-meshlet `setMeshOutputCounts` (`+1.15%` 4/4 spots, `downtown_idle +2.31%` / `1% low +3.86%`, `gt50 -22%`) + 4-slot HUD-less async FrameGen ring (`vodka v1.4.1-pre.2`) + `#483/#484/#487` + `clamp_tmin` DXR + `#499/#500` + crisp RT foliage + HDR10 FSR FrameGen 2× + `#496/#497` + Wave A/B*

[![Release](https://img.shields.io/badge/Release-v65.8%20GOLD%20(v0.10.0)-00E5C0?style=for-the-badge)](https://github.com/ilgusmanoff/ReVIctory-RU/releases)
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

### 🌍 English Overview — What changed in `v65.8 GOLD`?

Every wave in `v65.8 GOLD` passed **unit tests + `dxil.dll` validation + warmed PSOs (`0` failures) + independent 4-arm SHA-256 ABBA benchmarks** on **Ryzen 9 7950X + RX 9070 XT 16 GB (3440×1440, FSR 4.1.2 Scale 0.85, Stock 4-layer DXR 1.1, VRS=0)**:

- **`v65.8` — Exact Per-Meshlet `setMeshOutputCounts` (`meshexact`) & 4-Slot Async FG HUD-less Ring:**
  - **Dynamic exact per-meshlet output counts (`VICTORY_MESH_EXACT`, default ON; `0`/`off` disables, `verify` dual-lowers; ported from `iceboerg00/larp-amd` `amd-4.7.3` / `VictoryX-dev/Revive #138`, [meshexact.rs](crates/victory-shader/src/emit/meshexact.rs), [meshcounts.rs](crates/victory-shader/src/emit/lower/meshcounts.rs)):** recovers each mesh shader's dynamic `(vertices, primitives)` from `s_sendmsg(GS_ALLOC_REQ)` at the immediate dominator of the allocation block (verified loop-free, every-lane via `all_lane_blocks`, unsplit `mesh_split == 0`, and dominating all exports) and emits `setMeshOutputCounts(min(v, max_v), min(p, max_p))` with per-export bounds and vertex-index culling instead of always allocating worst-case maxima.
  - **Offline full-corpus `dxil.dll` verification (26,180 programs, `VICTORY_MESH_EXACT=verify` and `=1`):** **8,694 / 8,694** unsplit mesh programs exact (`99.2%`, 71 safe `split mesh` fallbacks; **8,765 / 8,765 = 100%** with `VICTORY_MESH_SPLIT=0`), **`shape_mismatch = 0`**, **100% DXIL CFG dominance**, **0 new DXIL validator errors**.
  - **4-slot HUD-less async FrameGen ring (`VGLALALA/vodka-rdna v1.4.1-pre.2`, [framegen.rs](crates/victory-gpu/src/framegen.rs)):** increases `HUDLESS_SLOTS` from 3 to 4 so async FSR 4 FrameGen ×2 cannot overwrite an in-flight HUD-less texture (zero overhead when FG is off).
  - **Clean 4-arm SHA-256 ABBA (`v65.7` → `v65.8`, isolated warm HWRT pipeline caches, `0` errors, clean screenshots):** **4/4 spots won on Avg FPS** — `motel_idle 54.44 → 55.31 (+1.61%)`, `motel_cruise 47.28 → 47.45 (+0.36%, gt50 1 → 0)`, `downtown_idle 43.37 → 44.37 (+2.31%, 1% low 39.22 → 40.73 +3.86%)`, `downtown_cruise 39.27 → 39.34 (+0.19%, p99 49.5 → 47.7 ms)`; **overall 4-spot mean `46.09 → 46.62 FPS (+1.15%)`**, **`gt50 9 → 7 (-22%)`**, `present 16.61 → 15.68 ms (-0.93 ms)`.
- **`v65.7` — AMD RX 9070 XT Stability, DXR `clamp_tmin`, DirectStorage Reuse & No-RT Interior Fix (`0%` main shader cache rebuild, only ~64 RT shaders):**
  - **DirectStorage pending command `Vec` buffer reuse (`ReVIctory #484`, [dstorage.rs](crates/victory-hle/src/modules/dstorage.rs), [dstorage_tests.rs](crates/victory-hle/src/modules/dstorage_tests.rs)):** cleanly combined on top of `#500` off-lock queue sorting + 16-shard inflate cache (`37/37` `dstorage` unit tests pass).
  - **No-RT pitch-black interior & phone-screen fix (`ReVIctory #487`, [ambient/hlsl_ext.rs](crates/victory-gpu/src/ambient/hlsl_ext.rs), [ambient/mod.rs](crates/victory-gpu/src/ambient/mod.rs), [draw.rs](crates/victory-gpu/src/draw.rs)):** lifts `IrradianceCache` and `Primary` probes when hardware RT is disabled (`12/12` `ambient` unit tests pass).
  - **AMD typed-buffer size-query pipeline crash fix (`ReVIctory #483`, [descriptor/host.rs](crates/victory-gpu/src/descriptor/host.rs), [memory.rs](crates/victory-shader/src/emit/lower/memory.rs), [shader.rs](crates/victory-shader/src/emit/shader.rs)):** avoids `amdxc64` pipeline-creation crash on typed buffer size queries (confirmed on RX 9070 XT; `78/78` `descriptor::host` unit tests pass).
  - **DXR `RayQuery` non-positive `TMin` clamp (`VGLALALA/vodka-rdna v1.3.2`, [rayquery.rs](crates/victory-shader/src/emit/lower/rayquery.rs), `RQ_OPT_REV = 0x5251_0005`):** clamps `TMin <= +0.0` (including negative and NaN) to `+0.0` before `TraceRayInline`, preventing UB/artifacts in DXR traversal (all **64/64** title RT programs / 381 lifted loops pass `dxil.dll` with `0` errors).
  - **Opt-in quad-wide pixel branches around implicit-derivative samples (`zeldapkmn/larp-RT d4a104da`, `VICTORY_QUAD_BRANCHES=1`, default `0`, [wave_plan.rs](crates/victory-shader/src/emit/lower/wave_plan.rs), [operands.rs](crates/victory-shader/src/emit/lower/operands.rs), [emit/mod.rs](crates/victory-shader/src/emit/mod.rs)):** fixes dark 2×2 specks on sunlit asphalt highlights while keeping default `0` at 0% FPS/cache cost.
  - **Staged 4-arm SHA-256 ABBA (`v65.6` → `v65.7`, `0` errors, `0` over-budget, `0` fresh compiles):**
    - Stage 1A (`#484 + #487`): **`46.29 → 47.43 FPS` (`+1.15 / +2.47%`)**, `1% low 32.29 → 34.59 (+2.30)`, `downtown_cruise 37.80 → 41.11 (+8.76%)`, `gt50 10 → 6 (-40%)`.
    - Stage 2 (`#483 + clamp_tmin`): **`46.87 → 47.99 FPS` (`+1.12 / +2.39%`)**, confirmed at **`47.98 FPS` (`p1 = 35.55`, `gt50 = 0`, `max = 46.7–48.2 ms`)** in Stage 3A control arms — **`+1.70 FPS (+3.67%)` cumulative vs `v65.6`**!
- **`v65.6` — AVX-512 BCPack (`#499`), Off-Lock DirectStorage (`#500`) & Crisp RT Foliage (`0%` cache rebuild):**
  - **16-lane AVX-512 rANS BCPack decoder + VEX `bc7_fast` ON by default (`ReVIctory #499`, [avx512.rs](crates/victory-formats/src/bcpack/avx512.rs), [bcpack.rs](crates/victory-formats/src/bcpack.rs), [bc7_fast.rs](crates/victory-formats/src/bcpack/bc7_fast.rs)):** processes all 16 rANS lanes in a single `__m512i` with 3-cycle `_mm512_mul_ps` instead of dual 14-cycle AVX2 divisions; runtime `is_x86_feature_detected!` keeps full `x86-64-v3` portability with automatic AVX-512 acceleration on Zen 4/5 and Intel AVX-512 CPUs.
  - **DirectStorage off-lock unsubmitted queue & batch sort (`ReVIctory #500`, [dstorage.rs](crates/victory-hle/src/modules/dstorage.rs), [dstorage_tests.rs](crates/victory-hle/src/modules/dstorage_tests.rs)):** moves per-queue `unsubmitted` entries and `prepare_commands()` sorting off the global `DSTORAGE` lock and wakes workers after unlock, cleanly combined with our 16-shard inflate cache and extended retry backoff (**50/50** `bcpack` + `dstorage` unit tests pass).
  - **4-arm ABBA (`v65.5` → `v65.6`, 0 errors, 0 over-budget, 0 fresh compiles):** 4-spot mean **`46.26 → 48.10 FPS` (`+1.84 / +3.98%`)**, `motel_cruise` **`44.50 → 48.78 FPS` (`+9.62%`, `p99 35.0 → 31.4 ms`)**, heavy streaming `downtown_cruise` **`38.30 → 41.76 FPS` (`+9.03%`)**, 4 MB `BCPack BC7` longest request **`46.5–56.7 → 29.7 ms` (`-36%..-48%`)**, `queued_with_idle_workers_ms` **`-60%`**.
  - **Crisp RT Foliage (`VRS=OFF` + 4-layer Stock RT on 16+ GB GPUs):** disabling 2×2 coarse VRS shading in RT mode removes blocky pixelated leaves *while increasing FPS* (`47.54 → 48.30 FPS`, `1% low 33.09 → 35.33`, `gt50 5 → 2`), and upgrading 16+ GB GPUs from `balanced` (2 depth layers, 0.5× rays) to full **4-layer Stock RT** costs only **`-0.19 FPS`** (`48.11 FPS`, `1% low 34.23`, `gt50 = 1`) for crisp, detailed foliage!
- **`v65.5` Hotfix — Restores True 2× FSR Frame Generation in HDR10 (`0%` cache rebuild):**
  - **Root cause fixed ([framegen.rs](crates/victory-gpu/src/framegen.rs)):** `8652ce3974dde3c4` / `76cf21306691cd0c` (ported from `larp-amd 4.7` in `v65.3`/`v65.4`) are `VS_Blit` + `PS_BlitHDRACES` (the ACES PQ scene tonemap blit), NOT the UI composite. Capturing HUD-less *before* `PS_BlitHDRACES` fed FSR 4.0.2 FrameGen a stale frame (`N-3`), causing FFX to classify 100% of pixels as static HUD and duplicate real frames instead of interpolating! Replaced with `VS_Blit_8e9c2e8a` / `PS_BlitUISDRToBackbuffer` (`88f437208de70cbf` / `6cf64d35bc433830`), which targets pre-tonemap linear `R11G11B10_FLOAT` (`format=26`) and is cleanly skipped for `format=24` PQ, restoring genuine 2× HDR10 interpolation (SDR `format=28` HUD-less remains active).
- **`v65.4` — DXR RayQuery Matrix Fix (`#496`) & Sharded Streaming Locks (`#497`, 0% main PSO rebuild):**
  - **DXIL RayQuery opcode swap (`ReVIctory #496`, [rayquery.rs](crates/victory-shader/src/emit/lower/rayquery.rs)):** fixes swapped DXIL opcodes `CANDIDATE_WORLD_TO_OBJ_3X4` (`187`) ↔ `COMMITTED_OBJ_TO_WORLD_3X4` (`188`), bumps `RQ_OPT_REV` (`0x5251_0003 → 0x5251_0004`, retranslates ONLY ~64 RT shaders). Fixes inverted hit matrices and prevents RX 9070 XT DXR page-fault device loss.
  - **64-shard `SHOWN` + `COMING_SLICES` + 4096-entry Bloom filter (`ReVIctory #497`, [soft.rs](crates/victory-hle/src/modules/xmem/soft.rs), [soft.rs](crates/victory-gpu/src/soft.rs)):** eliminates the global streaming-page lock bottleneck, slashing `marking the pages bytes come into` lock time by **`-46%`** (`9.23 → 4.98 ms/s`, peak `29.0 → 14.7 ms/s`).
  - **4-arm ABBA (`v65.3` → `v65.4`, 104/104 unit tests, 0 errors, 0 over-budget):** 4-spot mean **`50.88 → 51.22 FPS` (`+0.68%`)** (peaking at **`51.80 FPS` mean / `52.25 FPS` arm, `gt50 = 0–1`** in follow-up ABBA), `downtown_idle` **`+1.74 FPS (+3.58%)`**, `downtown_cruise` `p99 50.1 → 47.3 ms (-2.8 ms)`, `max_ms 79.9 → 57.6 ms`.
- **`v65.3` Wave A — Streaming, GPU Coalescing, Smooth Steering & HDR10 HUD-less Fix (`0%` cache rebuild):**
  - **DirectStorage 16-shard CLOCK zlib inflate cache** ([dstorage_inflate_cache.rs](crates/victory-hle/src/modules/dstorage_inflate_cache.rs), [dstorage.rs](crates/victory-hle/src/modules/dstorage.rs)): 512 MiB on 32 GB RAM / 768 MiB on 48+ GB (`VICTORY_INFLATE_CACHE_MB`), supports both normal & `PAGE_DESTINATION` targets. Measured **`4.66–4.87 GB` reused (`46k–60k` hits, 24–28% hit rate)** in an 85s run, cutting `dstorage` longest read from `23–49 ms` down to **`0.7 ms`**.
  - **GPU checksum dispatch coalescing (`larp #3392`) & `made_host` settle (`#6123`)** ([host.rs](crates/victory-gpu/src/host.rs)) + **linear texture slice copy batching (`#4169`)** ([texture.rs](crates/victory-formats/src/texture.rs)).
  - **Progressive smooth keyboard steering (`larp #4329`)** ([vehicle.rs](crates/victory-hle/src/vehicle.rs)): opt-in `VICTORY_SMOOTH_STEERING=1` (enabled by default in the launcher) with smooth 120 ms exponential ramp, 0.55× faster centering, dead-zone floor (`0.14`), and clean reset on menu/wheel/exit.
  - **HDR10 HUD-less UI capture (initial attempt, superseded by `v65.5` hotfix above):** initially added `8652ce3974dde3c4` / `76cf21306691cd0c` alongside SDR (`0602c2384acbb3b2` / `a78d088fa55aa495`); later replaced with `PS_BlitUISDRToBackbuffer` in `v65.5` to restore genuine 2× HDR10 interpolation.
  - **Wave A 4-arm ABBA (`v65.2` → `Wave A`):** 4-spot mean **`49.78 → 50.41 FPS` (`+1.25%`)**, `motel_idle` `+1.12 FPS` (`p1 +2.27`), `downtown_idle` `+1.99 FPS`, `0` errors, `0` over-budget.
- **`v65.3` Wave B — DXIL & AMD Shader Optimizations (`TRANSLATOR_VERSION = 2603`):**
  - **`branch_on_plain_conditions()`** (`vodka-rdna@6b35050b` / `larp-amd 5414ec2`, [opt.rs](crates/victory-dxil/src/bitcode/opt.rs)): flips `CondBr(xor(c, true), t, f)` → `CondBr(c, f, t)`, removing an instruction and preventing `amdxc64` miscompilation of the shadow tile classifier (`9991e29feaa26e3e`).
  - **AMD repeated-branch folding `thread()`** (`larp-amd PR #1026`, [opt.rs](crates/victory-dxil/src/bitcode/opt.rs)): folds redundant tests behind `-1` ("not found") joins on AMD hosts, fixing `amdxc64` RT skinning miscompilation (`dd24ff46af3ae6ee`).
  - **RDNA 2-gated `keep_first_lane`** (`larp-amd 9fc9808c`, [opt.rs](crates/victory-dxil/src/bitcode/opt.rs), [settings.rs](crates/victory-shader/src/emit/lower/settings.rs), [host.rs](crates/victory-gpu/src/host.rs)): automatically protects RX 6000 / RDNA 2 (`0x73A0..=0x743F`) from pixel heap page-faults while keeping full `fold_uniform_wave_reads` speed on RDNA 3/4 (`VICTORY_KEEP_FIRST_LANE=1/0` overrides).
  - **Compact global float atomic min/max CAS loops (`larp #6235`)** ([memory.rs](crates/victory-shader/src/emit/lower/memory.rs)): compacts runs of 3..=6 consecutive `global_atomic_fmin`/`fmax` into a single counted CAS loop (validated Wave32 & Wave64 with `dxil.dll`).
  - **Wave B 4-arm ABBA (`Wave A` → `Wave A+B`):** 4-spot mean **`48.34 → 49.10 FPS` (`+1.57%`)**, `1% low` **`+0.95 FPS`**, heavy streaming `downtown_cruise` **`38.66 → 40.93 FPS` (`+5.89%`, `p99 54.4 → 47.0 ms`, `gt50 18 → 9` `-50%`)**, `94,082 / 94,082` warmed PSOs (`0` failures), `0` errors.
- **`v65.2` Streaming, Queue Sync & Shadow-Retire Stability Pack:**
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
- **Also tested & explicitly rejected** (proven neutral or slower on ABBA): `ReVIctory #501` (`xmem/soft.rs`) + `E53` (`list/thin.rs`) + `E57` (`upq.rs`) + `E59b`/`E59c` (`aside.rs`/`shadow.rs`) + `larp #4774` SSE2 `safecopy` (`-0.53%` to `-0.77%` FPS, `gt50 7 → 15` in `downtown_cruise`), `VICTORY_ANTILAG2=1` on RX 9070 XT (`-1.71%` FPS, `1% low -1.43`, introduces `108.6 ms` hitch), Wave C DXIL (`Revive #119` value-range + `#122` `retype_float_phis` + `#123` denormal/sNaN + `vodka-rdna v1.3.2` `cbufferLoadLegacy` hoist guard: `-1.95%` FPS, `1% low -2.59`, `gt50 0 → 9` + full cache rebuild), partial `#498` E7–E47 host slice (`-1.38%` / `gt50 1 → 8` due to stale PGO hashes & CCD0 `Part::Wide`/`cs_futex` contention), `VICTORY_UP_QUEUE=0` / `COPY_ON_GRAPHICS` (`-2.66%`), `NtSetTimerResolution 500 us` (`-1.66%`), AVX2 `safecopy` + `diff_constants` (`+5%` CPU `prep` regression).

Run **`launcher/Victory-Launcher.cmd`** (or build from source below).

---

## 🇷🇺 Что нового в `v65.8 GOLD`

Каждая волна в `v65.8 GOLD` прошла **юнит-тесты + валидацию `dxil.dll` + прогрев пайплайнов (`0` ошибок) + раздельные 4-проходные ABBA-замеры с проверкой SHA-256** на стенде **Ryzen 9 7950X + RX 9070 XT 16 GB · 3440×1440 · FSR 4.1.2 (Scale 0.85) · Stock 4-слойный DXR 1.1 (VRS=0) · Agility SDK 1.621**.

### ⚡ Оптимизации движка (`victory.exe`, Rust)
- **Волна `v65.8` — точные динамические счётчики мешлетов `meshexact` + 4-слотовый HUD-less буфер Async FrameGen ×2:**
  - **Точные `setMeshOutputCounts` (`VICTORY_MESH_EXACT`, по умолчанию ВКЛ; `0`/`off` — откат к максимумам и старому кэшу, `verify` — двойная проверка; порт `iceboerg00/larp-amd` `amd-4.7.3` / `VictoryX-dev/Revive #138`, [meshexact.rs](crates/victory-shader/src/emit/meshexact.rs), [meshcounts.rs](crates/victory-shader/src/emit/lower/meshcounts.rs)):** восстанавливает реальные динамические `(vertices, primitives)` каждого мешлета из `s_sendmsg(GS_ALLOC_REQ)` в непосредственном доминаторе (проверка отсутствия циклов, всех линий `all_lane_blocks`, `mesh_split == 0` и доминирования над всеми экспортами), убирая холостой экспорт пустых вершин и примитивов на GPU (RDNA 3 / RDNA 4 / RTX).
  - **Полная оффлайн-валидация на всех 26 180 шейдерах игры (`dxil.dll`):** **8 694 / 8 694** неразделённых mesh-шейдеров переведены в точный режим (`99.2%`, 71 безопасный fallback для `mesh_split`; **8 765 / 8 765 = 100%** при `VICTORY_MESH_SPLIT=0`), **`shape_mismatch = 0`**, **100% доминирование в DXIL CFG**, **`0` новых ошибок валидатора**.
  - **4-слотовый HUD-less кольцевой буфер Async FrameGen (`VGLALALA/vodka-rdna v1.4.1-pre.2`, [framegen.rs](crates/victory-gpu/src/framegen.rs)):** увеличен `HUDLESS_SLOTS` с 3 до 4, чтобы асинхронный FSR FrameGen ×2 не перезаписывал HUD-less текстуру кадра в полёте (`0%` накладных при выключенном FG).
  - **Чистый 4-проходный SHA-256 ABBA (`v65.7` → `v65.8`, изолированные горячие HWRT-библиотеки, `0` ошибок, чистые скриншоты):** победа на **4 из 4 точек** — `motel_idle 54.44 → 55.31 (+1.61%)`, `motel_cruise 47.28 → 47.45 (+0.36%, gt50 1 → 0)`, `downtown_idle 43.37 → 44.37 (+2.31%, 1% low 39.22 → 40.73 +3.86%)`, `downtown_cruise 39.27 → 39.34 (+0.19%, p99 49.5 → 47.7 мс)`; **средний FPS по 4 точкам `46.09 → 46.62 (+1.15%)`**, **`gt50: 9 → 7 (-22%)`**, `present 16.61 → 15.68 мс (-0.93 мс)`.
- **Волна `v65.7` — фикс краша AMD RX 9070 XT (`#483`), DXR `clamp_tmin`, reuse DirectStorage (`#484`), светлые интерьеры/телефон без RT (`#487`) и opt-in `VICTORY_QUAD_BRANCHES=1` (`0%` пересборки основного кэша, только ~64 RT-шейдера):**
  - **DirectStorage reuse буфера `pending` (`ReVIctory #484`, [dstorage.rs](crates/victory-hle/src/modules/dstorage.rs), [dstorage_tests.rs](crates/victory-hle/src/modules/dstorage_tests.rs)):** переиспользует вектор `pending` поверх `#500` off-lock сортировки + 16-шардового inflate-кэша (**37/37** тестов `dstorage`).
  - **Светлые интерьеры и экран телефона в режиме без RT (`ReVIctory #487`, [ambient/hlsl_ext.rs](crates/victory-gpu/src/ambient/hlsl_ext.rs), [ambient/mod.rs](crates/victory-gpu/src/ambient/mod.rs), [draw.rs](crates/victory-gpu/src/draw.rs)):** поднимает `IrradianceCache` и `Primary`-пробы при выключенном HWRT (**12/12** тестов `ambient`).
  - **Фикс краша `amdxc64` на запросах размера typed-буферов (`ReVIctory #483`, [descriptor/host.rs](crates/victory-gpu/src/descriptor/host.rs), [memory.rs](crates/victory-shader/src/emit/lower/memory.rs), [shader.rs](crates/victory-shader/src/emit/shader.rs)):** устраняет вылет при создании пайплайнов на AMD RX 9070 XT (**78/78** тестов `descriptor::host`).
  - **Защита DXR `RayQuery` от `TMin <= 0` / `NaN` (`VGLALALA/vodka-rdna v1.3.2`, [rayquery.rs](crates/victory-shader/src/emit/lower/rayquery.rs), `RQ_OPT_REV = 0x5251_0005`):** зажимает `TMin` в `+0.0` перед `TraceRayInline`; все **64/64** RT-шейдера (381 цикл) прошли `dxil.dll` с `0` ошибок.
  - **Opt-in фикс тёмных 2×2 точек на солнечном асфальте (`zeldapkmn/larp-RT d4a104da`, `VICTORY_QUAD_BRANCHES=1`, по умолчанию `0`, [wave_plan.rs](crates/victory-shader/src/emit/lower/wave_plan.rs), [operands.rs](crates/victory-shader/src/emit/lower/operands.rs), [emit/mod.rs](crates/victory-shader/src/emit/mod.rs)):** при `=0` даёт `0%` потерь FPS и `0%` пересборки кэша; включается опционально для идеально гладкого спекуляра асфальта.
  - **Поэтапный 4-проходный ABBA (`v65.6` → `v65.7`, `0` ошибок, `0 OVER BUDGET`, `0` новых компиляций):**
    - Этап 1A (`#484 + #487`): **`46.29 → 47.43 FPS` (`+1.15 / +2.47%`)**, `1% low 32.29 → 34.59 (+2.30)`, `downtown_cruise 37.80 → 41.11 (+8.76%)`, `gt50 10 → 6 (-40%)`.
    - Этап 2 (`#483 + clamp_tmin`): **`46.87 → 47.99 FPS` (`+1.12 / +2.39%`)**, повторно подтверждено на уровне **`47.98 FPS` (`1% low 35.55`, `gt50 = 0`, `max = 46.7–48.2 мс`)** — суммарно **`+1.70 FPS (+3.67%)` и `+3.26` по `1% low` к `v65.6`**!
- **Волна `v65.6` — AVX-512 BCPack (`#499`), off-lock DirectStorage (`#500`) и чёткая листва в RT (`0%` пересборки кэша):**
  - **16-линейный AVX-512 rANS декодер BCPack + VEX `bc7_fast` по умолчанию (`ReVIctory #499`, [avx512.rs](crates/victory-formats/src/bcpack/avx512.rs), [bcpack.rs](crates/victory-formats/src/bcpack.rs), [bc7_fast.rs](crates/victory-formats/src/bcpack/bc7_fast.rs)):** считает все 16 линий rANS в одном `__m512i` через 3-тактовый `_mm512_mul_ps` вместо двух 14-тактовых делений AVX2. Благодаря runtime-детекту `is_x86_feature_detected!` портативный `x86-64-v3` бинарник автоматически ускоряется на Zen 4/5 и Intel с AVX-512.
  - **DirectStorage off-lock очередь и сортировка батчей (`ReVIctory #500`, [dstorage.rs](crates/victory-hle/src/modules/dstorage.rs), [dstorage_tests.rs](crates/victory-hle/src/modules/dstorage_tests.rs)):** выносит `Queue::unsubmitted` и `prepare_commands()` за пределы глобального лока `DSTORAGE` и будит воркеры после анлока; чисто совмещено с нашим 16-шардовым inflate-кэшем и расширенным retry backoff (**50/50** тестов `bcpack` + `dstorage` пройдены).
  - **4-проходный ABBA (`v65.5` → `v65.6`, `0` ошибок, `0 OVER BUDGET`, `0` новых шейдеров):** средний FPS по 4 точкам **`46.26 → 48.10` (`+1.84 / +3.98%`)**, `motel_cruise` **`44.50 → 48.78` (`+9.62%`, `p99 35.0 → 31.4 мс`)**, тяжёлый стриминг `downtown_cruise` **`38.30 → 41.76` (`+9.03%`)**, 4 МБ `BCPack BC7` `longest_request` **`46.5–56.7 → 29.7 мс` (`-36%..-48%`)**, простой воркеров с очередью **`-60%`**.
  - **Чёткая листва в Ray Tracing (`VRS OFF` + 4-слойный Stock RT на 16+ ГБ GPU):** выключение VRS 2×2 в RT-пресете лаунчера убрало пиксельную квадратную листву *и одновременно дало прирост FPS* (`47.54 → 48.30 FPS`, `1% low 33.09 → 35.33`, `gt50 5 → 2`), а переход с `balanced` (2 слоя глубины, 0.5× лучей) на полный **4-слойный Stock RT** на картах от 16 ГБ стоит всего **`-0.19 FPS`** (`48.11 FPS`, `1% low 34.23`, `gt50 = 1`).
- **Хотфикс `v65.5` — возвращена честная интерполяция FSR Frame Generation ×2 в HDR10 (`0%` пересборки кэша):**
  - В [framegen.rs](crates/victory-gpu/src/framegen.rs) убран ошибочный хук `8652ce3974dde3c4` / `76cf21306691cd0c` из `larp-amd 4.7` — по бинарным символам `known-shaders.bin` это `PS_BlitHDRACES` (финальный ACES PQ-тонмап самой 3D-сцены). Захват HUD-less *до* него отдавал FSR 4.0.2 старый кадр `N-3`, из-за чего генератор помечал 100% экрана как статичный UI и дублировал реальный кадр вместо интерполяции. Заменено на реальный `PS_BlitUISDRToBackbuffer` (`88f437208de70cbf` / `6cf64d35bc433830`), который рисует в линейный `R11G11B10_FLOAT` (`format=26`) и безопасно пропускается для `format=24` PQ — честные нейрокадры ×2 в HDR10 полностью восстановлены (в SDR HUD-less работает штатно).
0. **Волна `v65.4` — фикс матриц DXR RayQuery (`#496`) + 64-шардовый стриминг (`#497`, 0% пересборки основных PSO):**
   - **Фикс опкодов DXIL RayQuery (`ReVIctory #496`, [rayquery.rs](crates/victory-shader/src/emit/lower/rayquery.rs)):** исправлен своп `CANDIDATE_WORLD_TO_OBJ_3X4` (`187`) ↔ `COMMITTED_OBJ_TO_WORLD_3X4` (`188`), поднят `RQ_OPT_REV` (`0x5251_0003 → 0x5251_0004`, пересобираются только ~64 RT-шейдера). Исправляет инвертированные матрицы попаданий RT и убирает риск page-fault device-loss на RX 9070 XT.
   - **64-шардовый `SHOWN` / `COMING_SLICES` + Bloom 4096 (`ReVIctory #497`, [soft.rs](crates/victory-hle/src/modules/xmem/soft.rs), [soft.rs](crates/victory-gpu/src/soft.rs)):** убирает глобальный lock стриминга — время `marking the pages bytes come into` упало на **`-46%`** (`9.23 → 4.98 мс/с`, пик `29.0 → 14.7 мс/с`).
   - **4-проходный ABBA (`v65.3` → `v65.4`, 104/104 тестов, 0 ошибок):** средний FPS **`50.88 → 51.22` (`+0.68%`)** (в контрольном прогоне **`51.80 FPS`**, пиковый рукав **`52.25 FPS`**, `gt50 = 0–1`), `downtown_idle +1.74 FPS (+3.58%)`, `downtown_cruise p99 50.1 → 47.3 мс (-2.8 мс)`, `max_ms 79.9 → 57.6 мс`.
1. **Волна A (`v65.3`, `0%` пересборки шейдеров) — стриминг, батчинг GPU, плавный руль и HDR10 HUD-less:**
   - **DirectStorage 16-шардовый CLOCK-кэш zlib** ([dstorage_inflate_cache.rs](crates/victory-hle/src/modules/dstorage_inflate_cache.rs), [dstorage.rs](crates/victory-hle/src/modules/dstorage.rs)): `512 МБ` на 32 ГБ RAM / `768 МБ` на 48+ ГБ (`VICTORY_INFLATE_CACHE_MB`), работает с обычными буферами и `PAGE_DESTINATION`. За 85 с переиспользует **`4.66–4.87 ГБ` (`46k–60k` попаданий, 24–28% hit rate)** и снижает пик чтения `dstorage` с `23–49 мс` до **`0.7 мс`**.
   - **Объединение GPU-чексумм (`larp #3392`) и `made_host` settle (`#6123`)** ([host.rs](crates/victory-gpu/src/host.rs)) + **батчинг копирования линейных текстур (`#4169`)** ([texture.rs](crates/victory-formats/src/texture.rs)).
   - **Плавный руль с клавиатуры (`larp #4329`)** ([vehicle.rs](crates/victory-hle/src/vehicle.rs)): тумблер `Плавный руль (A/D)` в лаунчере (`VICTORY_SMOOTH_STEERING=1` по умолчанию) — плавное экспоненциальное нарастание за 120 мс, ускоренный в 1.8× возврат в центр, мёртвая зона `0.14`, чистый сброс в меню/при выходе.
   - **HDR10 HUD-less (первая попытка, заменена хотфиксом `v65.5` выше):** в `v65.3` была добавлена пара `8652ce3974dde3c4` / `76cf21306691cd0c`; в `v65.5` заменена на реальный `PS_BlitUISDRToBackbuffer` для восстановления честной интерполяции ×2 в HDR10.
   - **4-проходный ABBA Волны A (`v65.2` → `Wave A`):** средний FPS **`49.78 → 50.41` (`+1.25%`)**, `motel_idle +1.12` (`1% low +2.27`), `downtown_idle +1.99`, `0 ERROR`.
2. **Волна B (`v65.3`, `TRANSLATOR_VERSION = 2603`) — DXIL-оптимизации и фиксы AMD:**
   - **`branch_on_plain_conditions()`** (`vodka-rdna@6b35050b` / `larp-amd 5414ec2`, [opt.rs](crates/victory-dxil/src/bitcode/opt.rs)): переписывает `CondBr(xor(c, true), t, f)` → `CondBr(c, f, t)` — минус инструкция и защита от баг-компиляции `amdxc64` в shadow tile classifier (`9991e29feaa26e3e`).
   - **Свёртка повторных веток `thread()` на AMD** (`larp-amd PR #1026`, [opt.rs](crates/victory-dxil/src/bitcode/opt.rs)): убирает повторные проверки за `-1`-джойнами на AMD, исправляя ошибку `amdxc64` в RT-скиннинге (`dd24ff46af3ae6ee`).
   - **Умный `keep_first_lane` только для RDNA 2 / RX 6000** (`larp-amd 9fc9808c`, [opt.rs](crates/victory-dxil/src/bitcode/opt.rs), [settings.rs](crates/victory-shader/src/emit/lower/settings.rs), [host.rs](crates/victory-gpu/src/host.rs)): автоматически страхует RX 6000 (`0x73A0..=0x743F`) от page-fault в пиксельных шейдерах, не тормозя RDNA 3/4 (`VICTORY_KEEP_FIRST_LANE=1/0`).
   - **Компактные CAS-циклы для `global_atomic_fmin`/`fmax` (`larp #6235`)** ([memory.rs](crates/victory-shader/src/emit/lower/memory.rs)): сворачивает серии по 3–6 подряд float-атомиков в один цикл (уменьшает CFG, VGPR и время компиляции PSO; валидировано `dxil.dll` в Wave32 & Wave64).
   - **4-проходный ABBA Волны B (`Wave A` → `Wave A+B`):** победа на всех 4 точках, средний FPS **`48.34 → 49.10` (`+1.57%`)**, `1% low` **`+0.95 FPS`**, `downtown_cruise` **`38.66 → 40.93` (`+5.89%`, `p99 54.4 → 47.0 мс`, `gt50 18 → 9` `-50%`)**, **`94 082 / 94 082` пайплайнов прогрето с `0` ошибок**.
3. **Пакет стабильности стриминга, очередей и теневых буферов (`v65.2`):**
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
- CPU/host-пакеты `ReVIctory #501` (`xmem/soft.rs`) + `E53` (`list/thin.rs`) + `E57` (`host/upq.rs`) + `E59b`/`E59c` (`aside.rs`/`shadow.rs`) + `larp #4774` SSE2 `safecopy` (Этапы 1–2 `v65.8`): **`-0.53%..-0.77%` FPS** (`46.01 → 45.66`), рост `gt50` в `downtown_cruise` (`6 → 15`) на GPU-bound Stock RT — честно отброшены.
- `VICTORY_ANTILAG2=1` на RX 9070 XT (Этап 1B): **`-1.71%` FPS** (`47.34 → 46.53`), `1% low -1.43` и фриз `108.6 мс` (`gt100: 0 → 1`) — оставлен ВЫКЛ по умолчанию.
- Волна C DXIL (`Revive #119` value-range + `#122` `retype_float_phis` + `#123` denormal/sNaN + `vodka-rdna v1.3.2` запрет hoist `cbufferLoadLegacy`, Этап 3A): **`-1.95%` FPS** (`47.98 → 47.05`), `1% low 35.55 → 32.96 (-2.59)`, `gt50: 0 → 9` (`max 119.1 мс`) + полная пересборка кэша — честно отброшено.
- Частичный порт host-волны `#498` (E7–E47 без всего монолита и свежего PGO): `-1.38%` FPS и `gt50 1 → 8` в `downtown_cruise` (48 сброшенных хэшей PGO в `victory-recomp` + конкуренция `Part::Wide`/`cs_futex` на CCD0).
- `VICTORY_UP_QUEUE=0` (`COPY_ON_GRAPHICS` из Sousa RC7): `-2.66%` (гибридный `VICTORY_UP_QUEUE=1` с порогом `256 KiB` в `ReVIctory` быстрее).
- `NtSetTimerResolution 500 мкс`: `-1.66%` / без выигрыша против штатной 1 мс.
- AVX2 `safecopy` + `diff_constants`: `+4.5%..+5.6%` регрессия CPU `prep` на Zen 4 + RDNA 4.

---

## 📊 Бенчмарк `v65.8 GOLD` (раздельные 4-проходные SHA-256 ABBA по волнам, реальные кадры без генерации)

Стенд: **Ryzen 9 7950X + RX 9070 XT 16 GB · 3440×1440 · FSR 4.1.2 Scale 0.85 (2904×1216) · Stock 4-слойный DXR 1.1 (VRS=0) · LOD 0.75/1.60 · VRAM 83/88 · decalQuality=2 · Agility SDK 1.621**  
*(с Async Frame Generation ×2 на экране честные ×2 от цифр ниже и в SDR, и в HDR10)*:

| Этап ABBA (среднее по 2 прогонам A vs B) | `motel_idle` | `motel_cruise` | `downtown_idle` | `downtown_cruise` | Средний FPS (4 точки) | 1% low | `gt50` (фризы >50 мс) |
|---|---:|---:|---:|---:|---:|---:|---:|
| **Волна A:** `v65.2` → **`Wave A`** | 59.06 → **60.19** | 50.55 → **50.74** | 47.00 → **48.99** | 42.52 → **41.70** *(B2: 43.00)* | 49.78 → **50.41** *(+1.25%)* | +2.27 *(motel)* | 0 ошибок |
| **Волна B:** `Wave A` → **`v65.3 GOLD` (`Wave A+B`)** | 56.49 → **56.69** | 49.34 → **49.54** | 48.87 → **49.24** | 38.66 → **40.93** *(+5.89%)* | 48.34 → **49.10** *(+1.57%)* | 27.18 → **28.13** *(+0.95)* | 18 → **9** *(-50%)* |
| **П1 (`v65.4`):** `v65.3` → **`v65.4 GOLD` (`#496+#497`)** | 60.25 → **59.94** *(контроль: 60.75)* | 52.22 → **52.30** | 48.75 → **50.49** *(+3.58%)* | 42.28 → **42.14** *(p99 −2.8 мс)* | 50.88 → **51.22** *(контроль: 51.80)* | 31.23 → **31.97** *(+0.74)* | 11 → **9** *(контроль: 1)* |
| **`v65.6` (`#499+#500`):** `v65.5` → **`v65.6 GOLD`** *(VRS=1 Balanced)* | 57.56 → **57.69** | 44.50 → **48.78** *(+9.62%)* | 44.69 → **44.19** | 38.30 → **41.76** *(+9.03%)* | 46.26 → **48.10** *(+3.98%)* | 33.09 *(A2)* → **35.33** *(VRS=0)* | 5 → **1** *(Stock RT)* |
| **`v65.7` Этап 1A (`#484+#487`):** `v65.6` → **`Stage 1A`** *(Stock RT)* | 57.24 → **56.69** | 45.67 → **47.94** *(+4.96%)* | 44.44 → **44.00** | 37.80 → **41.11** *(+8.76%)* | 46.29 → **47.43** *(+2.47%)* | 32.29 → **34.59** *(+2.30)* | 10 → **6** *(-40%)* |
| **`v65.7` Этап 2 (`#483+tmin`):** `Stage 1A` → **`v65.7 GOLD`** *(Stock RT)* | 56.87 → **56.62** *(повтор: 56.88)* | 48.09 → **47.38** *(повтор: 47.47)* | 43.19 → **47.37** *(+9.69%)* | 39.36 → **40.59** *(повтор: 41.02)* | 46.87 → **47.99** *(повтор: **47.98**)* | 33.71 → **34.22** *(повтор: **35.55**)* | 7 → **2** *(повтор: **0**)* |
| **`v65.8` (`meshexact` + FG4):** `v65.7` → **`v65.8 GOLD`** *(Stock RT)* | 54.44 → **55.31** *(+1.61%)* | 47.28 → **47.45** *(+0.36%)* | 43.37 → **44.37** *(+2.31%)* | 39.27 → **39.34** *(p99 −1.8 мс)* | 46.09 → **46.62** *(+1.15%)* | 33.60 → **33.31** *(downtown +3.86%)* | 9 → **7** *(-22%)* |

---

## 🚀 Быстрый старт / Quick Start

1. Скачай архив **`ReVIctory-RU-v65.8-GOLD.zip`** из **[Releases](https://github.com/ilgusmanoff/ReVIctory-RU/releases)** (портативная PGO-сборка `x86-64-v3`, работает на всех CPU Intel Haswell+ / AMD Zen 1–5, автоматически включает AVX-512 BCPack на поддерживаемых CPU) или собери из исходников.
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
