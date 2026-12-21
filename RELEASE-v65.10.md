# ReVIctory-RU v65.10 (record_room 40k + PS5 Pro preset)

Base: ReVIctory-RU `v65.9` (`v0.10.0` + LLVM PGO + FSR RCAS + MIP bias + async XGameSave + XMA SIMD + AMD Wave32 `#146`, `TRANSLATOR_VERSION = 2604`).

## Changes
- **Draw-record pool expansion & exhaustion guard (`record_room.rs` + `after.rs`, ported from Vodka `#3802` / `@sanleesam`):**
  - Raises the title's 48-byte draw-record pool from `20,000` to `40,000` records right after frame-heap layout (`call_after` on `+0xCB_A720`), using already-committed slack in the same region (zero extra memory).
  - Adds a null-record fallback (`call_stub` on `+0x4F3_FC06`) to 64-byte aligned thread-local scratch space with the title's `none` record index (`+0x6BA_7C30`), preventing the `+0x4F3_FC13` access violation when draw counts spike.
  - Configurable via `VICTORY_RECORD_POOL` (default `40000`, `0` disables; custom sizes properly forwarded to `laid_out()`).
  - Full unit test suite included (`victory-loader`: **216/216 tests passing**, including bounds checks, `taken_stub`, 8-thread concurrent TLS scratch isolation, and `call_after` register/return preservation).
- **PS5 Pro Console Quality Preset (`LodPreset=ps5pro` in launcher):**
  - Adds **PS5 Pro (Ultra/High)** preset matching Vodka 0.8 `proDetail` via `VICTORY_TITLE_QUALITY` (High/Ultra shadows, GI, reflections, mirrors, lighting, particles, tessellation, textures, hair, terrain, trees, water, decals; Medium volumetrics).
  - Automatically syncs the 5 companion `settings.xml` flags (`directionalScreenSpaceShadowQuality`, `rtLODLightShadows`, `shadowLongShadows`, `volumetricsRaymarchResolutionUnclamped`, `mapMSAA`) on launch and restores stock Xbox Series X defaults when switching to other presets.
  - Does **not** force Tier-1 VRS (`VICTORY_VRS` stays strictly controlled by the launcher VRS toggle, preserving foliage sharpness and FPS on RDNA 4).

## Builds (LLVM PGO)
- **Local `znver4` PGO:** `119,282,176 B`, SHA-256 `687810C9E0432A8EB0BB02EEA682FF304E2450336F1EE4FE1666C439B5824141`
- **Portable `x86-64-v3` PGO:** `119,033,344 B`, SHA-256 `AC2D8BEC7336542A0DBEA8E9AF6A3FEE2FB0C07DC846DC5E404C649B6A4FE5E7`
- **Shader cache invalidation:** `0%` (`TRANSLATOR_VERSION = 2604`).

## Verification & 4-Arm PGO ABBA (`off` vs `ps5pro`, both `VRS=0`)
- Hardware / settings: Ryzen 9 7950X + RX 9070 XT, `3440×1440` HDR10, FSR 4.1.2 Quality (`Scale 0.75`, `2560×1072`), RCAS `0.35`, `VICTORY_MIP_BIAS=auto-soft`, Stock 4-layer DXR 1.1 RT, `FG=0`, `VRS=0`, `MIP_DROP=0` (`11.4 GB` available VRAM budget under concurrent GPU workload).
- Hot pipeline cache confirmed across all 4 measured arms (`5,179–5,188` cached pipelines loaded, `0` fresh compiles in `A1/B2/A2`, `1` in `B1`).
- `record pool: room for 40000 records, the title's 20000` confirmed active across all runs, `0` crashes.

| Spot (4-arm ABBA, `VRS=0`) | `A` (`off`, stock XML) | `B` (`ps5pro`, PS5 Pro XML) | Delta (`B` vs `A`) |
|---|---:|---:|---:|
| `downtown_idle` | `30.12 FPS` (`1% 26.23`, `p95 35.1 ms`, `gt50 0`) | **`31.19 FPS`** (`1% 28.06`, `p95 33.6 ms`, `gt50 0`) | **`+3.54%`** (`1% +7.0%`) |
| `downtown_cruise` | `26.30 FPS` (`1% 10.55`, `p95 52.7 ms`, `gt50 40`, `gt100 3`) | **`26.95 FPS`** (`1% 13.58`, `p95 49.3 ms`, `gt50 29`, `gt100 0`) | **`+2.47%`** (`1% +28.7%`, `gt50 -27.5%`, `gt100 3→0`) |

*Note: `ps5pro` uses `volumetricsQuality=1` (Medium) vs `off`'s `volumetricsQuality=2` (Ultra), which offsets the higher shadows/GI/reflections/hair/water passes while keeping foliage sharp without VRS. On GPUs with ≤12 GB free VRAM, setting launcher `MIP_DROP` to `Auto` or `On` avoids shared-RAM eviction.*
