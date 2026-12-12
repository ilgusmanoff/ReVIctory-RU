//! Title hooks ported from `Edynu/larp-amd-rdna`, `VictoryX-dev/Revive` (#92, #94),
//! and `hawttawtyprincess/CNF-KittyGasm` (`larpcity/larp #3362`):
//!
//! 1. **`turn_limit` (`#3362`)**: removes the title's ~330 deg/s camera turn
//!    clamp (`ja +0x326` at `title+0x8752D4`) so FSR / DLSS / XeSS and Frame
//!    Generation receive full motion vectors on fast mouse turns instead of
//!    clamped vectors that cause ghosting and character breakup.
//!    Opt-out: `VICTORY_TURN_LIMIT=1`.
//!
//! 2. **`phase_queue_room` (`PHASE_QUEUE_WAIT` + `LIGHTING_FIRST`)**: hooks the
//!    three full-check sites on the title's 128-entry parallel render-phase job
//!    ring (`0x43C3B46`, `0x43C3C7C`, `0x43C3155`):
//!    - Waits for room instead of silently dropping jobs when full (prevents
//!      30s watchdog hangs). Opt-out: `VICTORY_PHASE_QUEUE_WAIT=0`.
//!    - Promotes the frame's heavy lighting job (phase `1`) to the ring head
//!      whenever it is still live inside `[head+1 .. head+queued)`, no barrier
//!      null (`0`) separates `head` from it, and `>= 16` spare command-buffer
//!      chunk tokens remain, using an order-preserving right-shift so earlier
//!      producer phases (such as `phase_id = 32`) are never pushed behind later
//!      dependents (`phase 40/4/46/47`). Off by default after a real-world
//!      16-core hang dump (frame 48436) showed swap-based reordering deadlocking
//!      all 4 recording workers; opt-in with `VICTORY_LIGHTING_FIRST=1`.
//!
//! Every offset is gated by both the exact retail 1.0.2.1 BLAKE3 hash and
//! byte-for-byte instruction verification before writing anything.

use std::sync::OnceLock;
use std::sync::atomic::{AtomicI32, AtomicU64, AtomicUsize, Ordering};

use victory_loader::detour;

/// Retail 1.0.2.1 (`game_scarlett_master.exe`) BLAKE3 hash.
const RETAIL_BUILD: &str = "b99f876b74d4a77f03af5f878223b27bd647b5c35a79d5decd9f716504239e93";

/// `turn_limit` (`larpcity/larp #3362`): `ja +0x326` made 6 NOPs.
const TURN_LIMIT_RVA: usize = 0x87_52D4;
const TURN_LIMIT_OLD: [u8; 6] = [0x0F, 0x87, 0x26, 0x03, 0x00, 0x00];
const TURN_LIMIT_NEW: [u8; 6] = [0x90; 6];

/// Retail 1.0.2.1 parallel render-phase ring addresses and full-check sites.
const PHASE_LOCK_FN_RVA: usize = 0x4E9_B640;
const PHASE_UNLOCK_FN_RVA: usize = 0x4E9_B630;
const PHASE_RING_RVA: usize = 0x9C3_BA30;
const PHASE_PUSHED_RVA: usize = 0x9C3_BE48;
const PHASE_TAKEN_RVA: usize = 0x9C3_BE4C;
const PHASE_QUEUED_RVA: usize = 0x9C3_BE50;
const COMMAND_CHUNKS_SPARE_RVA: usize = 0x9C3_D7EC;

/// Phase ID offset in a job slot (`u32`) and lighting phase ID.
const JOB_PHASE_ID_OFFSET: usize = 8;
const LIGHTING_PHASE: u32 = 1;
/// Minimum spare command-buffer chunk tokens before promoting lighting.
const LIGHTING_FIRST_SPARE: i32 = 16;
/// Ring capacity (`cmp eax, 80h`).
const QUEUE_SLOTS: i32 = 128;

#[derive(Clone, Copy)]
struct QueueFullCheck {
    rva: usize,
    old: &'static [u8],
    lock_in_rdi: bool,
    slot_in_r14: bool,
}

const FULL_CHECKS: &[QueueFullCheck] = &[
    // `frame_run_render_phases`, a barrier's nulls (one per thread).
    QueueFullCheck {
        rva: 0x43C_3B46,
        old: &[
            0x8B, 0x05, 0x04, 0x83, 0x87, 0x05, 0x3D, 0x80, 0x00, 0x00, 0x00, 0x0F, 0x84, 0xAE,
            0x00, 0x00, 0x00,
        ],
        lock_in_rdi: false,
        slot_in_r14: false,
    },
    // `frame_run_render_phases`, a parallel phase's job.
    QueueFullCheck {
        rva: 0x43C_3C7C,
        old: &[
            0x8B, 0x05, 0xCE, 0x81, 0x87, 0x05, 0x3D, 0x80, 0x00, 0x00, 0x00, 0x0F, 0x84, 0xA5,
            0x03, 0x00, 0x00,
        ],
        lock_in_rdi: false,
        slot_in_r14: true,
    },
    // Recording threads' shutdown (`rva 0x43C_30F0`), a null per thread.
    QueueFullCheck {
        rva: 0x43C_3155,
        old: &[
            0x8B, 0x05, 0xF5, 0x8C, 0x87, 0x05, 0x3D, 0x80, 0x00, 0x00, 0x00, 0x0F, 0x84, 0xE3,
            0x00, 0x00, 0x00,
        ],
        lock_in_rdi: true,
        slot_in_r14: false,
    },
];

struct QueueRoom {
    queued: usize,
    lock_fn: extern "system" fn(usize),
    unlock_fn: extern "system" fn(usize),
    ring: usize,
    taken: usize,
    pushed: usize,
    spare: usize,
    lighting_first: bool,
}

static QUEUE_ROOM: OnceLock<QueueRoom> = OnceLock::new();
static LIGHTING_SLOT: AtomicUsize = AtomicUsize::new(0);
static LIGHTING_AT: AtomicUsize = AtomicUsize::new(0);
/// Counters: [moved, few_tokens, already_taken, at_head_or_barrier].
static LIGHTING_MOVES: [AtomicU64; 4] = [const { AtomicU64::new(0) }; 4];
static QUEUE_PEAK: AtomicI32 = AtomicI32::new(0);
static QUEUE_FULL: AtomicU64 = AtomicU64::new(0);
static QUEUE_FULL_US: AtomicU64 = AtomicU64::new(0);

/// Pure outcome classification for promoting a pending lighting job in a
/// 128-entry ring buffer:
/// - `0`: promote (swap `ring[head]` and `ring[at]`)
/// - `1`: skipped due to `spare < LIGHTING_FIRST_SPARE`
/// - `2`: already taken or outside the live window
/// - `3`: already at head, `< 2` queued, or a barrier null (`0`) lies in `[head..at)`
#[inline]
fn classify_lighting_promotion(
    read_slot: impl Fn(usize) -> usize,
    taken: i32,
    queued: i32,
    at: usize,
    pending: usize,
    spare: i32,
) -> (usize, usize) {
    let queued = queued.clamp(0, QUEUE_SLOTS) as usize;
    let head = taken.wrapping_add(1) as usize & 127;
    let at = at & 127;
    let dist = at.wrapping_sub(head) & 127;
    if read_slot(at) != pending || dist >= queued {
        return (2, head);
    }
    if at == head || queued < 2 {
        return (3, head);
    }
    let mut idx = head;
    while idx != at {
        if read_slot(idx) == 0 {
            return (3, head);
        }
        idx = (idx + 1) & 127;
    }
    if spare < LIGHTING_FIRST_SPARE {
        return (1, head);
    }
    (0, head)
}

/// Pure order-preserving right-shift promotion in the 128-entry ring:
/// moves `ring[at]` to `ring[head]` and shifts `[head .. at)` right by 1 slot
/// (modulo 128), so relative ordering of every non-lighting job is preserved
/// (never pushes an earlier producer like `phase_id = 32` behind dependents).
/// `apply(dst, Ok(src))` copies `ring[src] -> ring[dst]`; `apply(dst, Err(val))`
/// writes `val -> ring[dst]`.
#[inline]
fn shift_promote_to_head(
    head: usize,
    at: usize,
    pending: usize,
    mut apply: impl FnMut(usize, Result<usize, usize>),
) {
    let mut dst = at & 127;
    let head = head & 127;
    while dst != head {
        let prev = dst.wrapping_sub(1) & 127;
        apply(dst, Ok(prev));
        dst = prev;
    }
    apply(head, Err(pending));
}

fn lighting_first(r: &QueueRoom, slot: usize) {
    let pending = LIGHTING_SLOT.swap(0, Ordering::Relaxed);
    if pending != 0 {
        let at = LIGHTING_AT.load(Ordering::Relaxed) & 127;
        // SAFETY: title's ring, indices, and spare counter accessed under the ring lock.
        unsafe {
            let ring = r.ring as *mut usize;
            let queued = (r.queued as *const i32).read_volatile();
            let taken = (r.taken as *const i32).read_volatile();
            let spare = if r.spare != 0 {
                (r.spare as *const i32).read_volatile()
            } else {
                i32::MAX
            };
            let (outcome, head) = classify_lighting_promotion(
                |idx| ring.add(idx).read_volatile(),
                taken,
                queued,
                at,
                pending,
                spare,
            );
            if outcome == 0 {
                shift_promote_to_head(head, at, pending, |dst, op| {
                    let val = match op {
                        Ok(src) => ring.add(src).read_volatile(),
                        Err(v) => v,
                    };
                    ring.add(dst).write_volatile(val);
                });
            }
            let n = LIGHTING_MOVES[outcome].fetch_add(1, Ordering::Relaxed) + 1;
            if outcome == 0 && (n == 1 || n == 256 || (n.is_power_of_two() && n >= 1024)) {
                tracing::info!(
                    moved = n,
                    few_tokens = LIGHTING_MOVES[1].load(Ordering::Relaxed),
                    taken = LIGHTING_MOVES[2].load(Ordering::Relaxed),
                    at_head = LIGHTING_MOVES[3].load(Ordering::Relaxed),
                    "render phases: lighting taken first (VICTORY_LIGHTING_FIRST)"
                );
            }
        }
    }
    // SAFETY: job slot set up for this push (phase id at +8) and push index under the ring lock.
    if slot != 0 && unsafe { ((slot + JOB_PHASE_ID_OFFSET) as *const u32).read_unaligned() } == LIGHTING_PHASE {
        let at = unsafe { (r.pushed as *const i32).read_volatile() }.wrapping_add(1) as usize & 127;
        LIGHTING_AT.store(at, Ordering::Relaxed);
        LIGHTING_SLOT.store(slot, Ordering::Relaxed);
    }
}

extern "system" fn queue_room(lock: usize, slot: usize) {
    let Some(r) = QUEUE_ROOM.get() else { return };
    if r.lighting_first {
        lighting_first(r, slot);
    }
    // SAFETY: title's queued-entry counter read under the ring lock held by the caller.
    let queued = || unsafe { (r.queued as *const i32).read_volatile() };
    let now = queued();
    let was = QUEUE_PEAK.fetch_max(now, Ordering::Relaxed);
    if now > was {
        for mark in [96, 112, 120] {
            if was < mark && now >= mark {
                tracing::warn!(
                    queued = now,
                    "render phases: the title's job queue held {now} of its {QUEUE_SLOTS} entries at a push \
                     (waiting for room instead of dropping)"
                );
            }
        }
    }
    if now < QUEUE_SLOTS {
        return;
    }
    let began = std::time::Instant::now();
    let mut turns = 0u32;
    while queued() >= QUEUE_SLOTS {
        (r.unlock_fn)(lock);
        if turns < 64 {
            std::thread::yield_now();
        } else {
            std::thread::sleep(std::time::Duration::from_millis(1));
        }
        (r.lock_fn)(lock);
        turns += 1;
    }
    let us = began.elapsed().as_micros().min(u128::from(u64::MAX)) as u64;
    let n = QUEUE_FULL.fetch_add(1, Ordering::Relaxed) + 1;
    let total = QUEUE_FULL_US.fetch_add(us, Ordering::Relaxed) + us;
    if n <= 4 || n.is_power_of_two() {
        tracing::warn!(
            times = n,
            waited_us = us,
            all_ms = total / 1000,
            "render phases: job queue was full ({QUEUE_SLOTS}); waited for room instead of dropping"
        );
    }
}

fn queue_room_stub(lock_in_rdi: bool, slot_in_r14: bool) -> Vec<u8> {
    let mut s = Vec::with_capacity(32);
    // sub rsp, 28h (call left rsp 8 off 16).
    s.extend_from_slice(&[0x48, 0x83, 0xEC, 0x28]);
    // mov rcx, rdi | mov rcx, rbx
    s.extend_from_slice(if lock_in_rdi {
        &[0x48, 0x89, 0xF9]
    } else {
        &[0x48, 0x89, 0xD9]
    });
    // mov rdx, r14 | xor edx, edx
    s.extend_from_slice(if slot_in_r14 {
        &[0x4C, 0x89, 0xF2]
    } else {
        &[0x31, 0xD2]
    });
    // mov rax, queue_room; call rax
    s.extend_from_slice(&[0x48, 0xB8]);
    s.extend_from_slice(&(queue_room as *const () as u64).to_le_bytes());
    s.extend_from_slice(&[0xFF, 0xD0]);
    // add rsp, 28h; ret
    s.extend_from_slice(&[0x48, 0x83, 0xC4, 0x28, 0xC3]);
    s
}

/// Returns the host's physical CPU core count via `GetLogicalProcessorInformationEx`.
pub fn physical_core_count() -> Option<usize> {
    use windows_sys::Win32::System::SystemInformation::{
        GetLogicalProcessorInformationEx, RelationProcessorCore,
        SYSTEM_LOGICAL_PROCESSOR_INFORMATION_EX,
    };
    let mut needed = 0u32;
    // SAFETY: probing required buffer size with null pointer is documented Win32 usage.
    unsafe {
        GetLogicalProcessorInformationEx(RelationProcessorCore, std::ptr::null_mut(), &mut needed);
    }
    if needed == 0 {
        return None;
    }
    let mut buf = vec![0u8; needed as usize];
    // SAFETY: `buf` is valid writable memory of `needed` bytes.
    let ok = unsafe {
        GetLogicalProcessorInformationEx(
            RelationProcessorCore,
            buf.as_mut_ptr().cast::<SYSTEM_LOGICAL_PROCESSOR_INFORMATION_EX>(),
            &mut needed,
        )
    };
    if ok == 0 {
        return None;
    }
    let len = (needed as usize).min(buf.len());
    let mut offset = 0usize;
    let mut count = 0usize;
    // Each record begins with `Relationship: i32` (0..4) and `Size: u32` (4..8).
    while offset + 8 <= len {
        let size = u32::from_le_bytes(buf[offset + 4..offset + 8].try_into().ok()?) as usize;
        if size < 8 || offset + size > len {
            break;
        }
        count += 1;
        offset += size;
    }
    (count > 0).then_some(count)
}

fn env_truthy(val: Option<&str>) -> bool {
    val.map(str::trim).is_some_and(|v| {
        v == "1" || v.eq_ignore_ascii_case("true") || v.eq_ignore_ascii_case("on") || v.eq_ignore_ascii_case("yes")
    })
}

fn env_falsy(val: Option<&str>) -> bool {
    val.map(str::trim).is_some_and(|v| {
        v == "0" || v.eq_ignore_ascii_case("false") || v.eq_ignore_ascii_case("off") || v.eq_ignore_ascii_case("no")
    })
}

fn lighting_first_enabled(env_val: Option<&str>, _cores: Option<usize>) -> bool {
    // Opt-in only: even within a barrier-free ring window, GTA VI has implicit
    // producer->consumer dependencies between phases (e.g. phase 32 -> 40/4/46/47).
    // Keep off by default for 100% hang-free stability on all core counts.
    env_truthy(env_val)
}

unsafe fn install_turn_limit(blake3_hex: &str, base: usize, size_of_image: usize) {
    if blake3_hex != RETAIL_BUILD {
        return;
    }
    let env_val = std::env::var("VICTORY_TURN_LIMIT").ok();
    if env_truthy(env_val.as_deref()) {
        tracing::info!("hook: the title's camera turn limit is kept (VICTORY_TURN_LIMIT=1)");
        return;
    }
    if TURN_LIMIT_RVA + TURN_LIMIT_OLD.len() > size_of_image {
        tracing::warn!("hook: turn limit site outside image; skipped");
        return;
    }
    // SAFETY: image matches exact retail hash, bytes checked before patching, no title threads running.
    match unsafe { detour::patch(base + TURN_LIMIT_RVA, &TURN_LIMIT_OLD, &TURN_LIMIT_NEW) } {
        Ok(()) => tracing::info!(
            "hook: motion vectors follow the camera through fast turns (title+{TURN_LIMIT_RVA:#x})"
        ),
        Err(e) => tracing::warn!(
            "hook: turn limit at title+{TURN_LIMIT_RVA:#x} not patched: {e}"
        ),
    }
}

unsafe fn install_phase_queue_room(blake3_hex: &str, base: usize, size_of_image: usize) {
    if blake3_hex != RETAIL_BUILD {
        return;
    }
    let wait_env = std::env::var("VICTORY_PHASE_QUEUE_WAIT").ok();
    if env_falsy(wait_env.as_deref()) {
        tracing::info!(
            "render phases: full job queue drops entries as the title does (VICTORY_PHASE_QUEUE_WAIT=0)"
        );
        return;
    }
    let max_rva = [
        PHASE_LOCK_FN_RVA,
        PHASE_UNLOCK_FN_RVA,
        PHASE_RING_RVA + 128 * std::mem::size_of::<usize>(),
        PHASE_PUSHED_RVA + 4,
        PHASE_TAKEN_RVA + 4,
        PHASE_QUEUED_RVA + 4,
        COMMAND_CHUNKS_SPARE_RVA + 4,
    ]
    .into_iter()
    .max()
    .unwrap_or(0);
    if max_rva > size_of_image
        || FULL_CHECKS.iter().any(|s| s.rva + s.old.len() > size_of_image)
    {
        tracing::warn!("render phases: phase_jobs sites outside image; skipped");
        return;
    }
    // SAFETY: verified exact retail 1.0.2.1 build offsets.
    let (lock_fn, unlock_fn) = unsafe {
        (
            std::mem::transmute::<usize, extern "system" fn(usize)>(base + PHASE_LOCK_FN_RVA),
            std::mem::transmute::<usize, extern "system" fn(usize)>(base + PHASE_UNLOCK_FN_RVA),
        )
    };
    let cores = physical_core_count();
    let lf_env = std::env::var("VICTORY_LIGHTING_FIRST").ok();
    let lf = lighting_first_enabled(lf_env.as_deref(), cores);
    tracing::info!(
        on = lf,
        physical_cores = cores,
        "render phases: lighting taken first (off by default; VICTORY_LIGHTING_FIRST=1 opts in)"
    );
    let _ = QUEUE_ROOM.set(QueueRoom {
        queued: base + PHASE_QUEUED_RVA,
        lock_fn,
        unlock_fn,
        ring: base + PHASE_RING_RVA,
        taken: base + PHASE_TAKEN_RVA,
        pushed: base + PHASE_PUSHED_RVA,
        spare: base + COMMAND_CHUNKS_SPARE_RVA,
        lighting_first: lf,
    });
    let mut placed = 0usize;
    for site in FULL_CHECKS {
        let stub = queue_room_stub(site.lock_in_rdi, site.slot_in_r14);
        // SAFETY: exact retail hash + byte-for-byte check inside `call_stub`; no title threads running.
        match unsafe { detour::call_stub(base + site.rva, site.old, &stub) } {
            Ok(()) => placed += 1,
            Err(e) => tracing::warn!(
                "hook: render job queue full check at title+{:#x} not placed: {e}",
                site.rva
            ),
        }
    }
    tracing::info!(
        placed,
        of = FULL_CHECKS.len(),
        "render phases: full job queue ({QUEUE_SLOTS} entries) waits for room instead of dropping (VICTORY_PHASE_QUEUE_WAIT=0 disables)"
    );
}

/// Installs the fast-camera motion vector (`#3362`) and render-phase queue /
/// `LIGHTING_FIRST` hooks before the title begins executing.
///
/// # Safety
/// The title image at `[base, base + size_of_image)` must stay mapped for the
/// process lifetime, and no title thread may be executing its code yet.
pub unsafe fn install(blake3_hex: &str, base: usize, size_of_image: usize) {
    // SAFETY: forwarded from caller contract.
    unsafe {
        install_turn_limit(blake3_hex, base, size_of_image);
        install_phase_queue_room(blake3_hex, base, size_of_image);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn turn_limit_bytes_are_valid_ja_to_nops() {
        assert_eq!(TURN_LIMIT_OLD.len(), TURN_LIMIT_NEW.len());
        assert_eq!(&TURN_LIMIT_OLD[..2], &[0x0F, 0x87]);
        assert!(TURN_LIMIT_NEW.iter().all(|&b| b == 0x90));
        assert_eq!(TURN_LIMIT_RVA, 0x87_52D4);
    }

    #[test]
    fn queue_room_stub_fits_detour_slot() {
        for (rdi, r14) in [(false, false), (false, true), (true, false), (true, true)] {
            let s = queue_room_stub(rdi, r14);
            assert_eq!(s.len(), if r14 { 27 } else { 26 });
            assert_eq!(*s.last().unwrap(), 0xC3);
        }
    }

    #[test]
    fn lighting_first_env_and_core_gating() {
        // Off by default on all core counts (including 12/16-core CPUs).
        assert!(!lighting_first_enabled(None, Some(16)));
        assert!(!lighting_first_enabled(None, Some(12)));
        assert!(!lighting_first_enabled(None, Some(8)));
        assert!(!lighting_first_enabled(None, None));
        // Explicit opt-in enables it; explicit off disables it.
        assert!(lighting_first_enabled(Some("1"), Some(6)));
        assert!(lighting_first_enabled(Some("true"), Some(16)));
        assert!(!lighting_first_enabled(Some("0"), Some(16)));
        assert!(!lighting_first_enabled(Some("false"), Some(16)));
    }

    #[test]
    fn shift_promote_preserves_relative_order_and_wraparound() {
        // Reproduces the exact frame-48436 layout: phase 32 at head (7), dependents
        // at 8..=10, lighting at 11 -> lighting moves to 7, phase 32 stays at 8
        // strictly BEFORE 9..=11 (never pushed to the back!).
        let mut ring = [0usize; 128];
        ring[7] = 0x32;
        ring[8] = 0x40;
        ring[9] = 0x04;
        ring[10] = 0x46;
        ring[11] = 0x01; // lighting
        shift_promote_to_head(7, 11, 0x01, |dst, op| {
            ring[dst] = match op {
                Ok(src) => ring[src],
                Err(v) => v,
            };
        });
        assert_eq!(&ring[7..=11], &[0x01, 0x32, 0x40, 0x04, 0x46]);

        // Wrap-around across 127 -> 0 -> 1.
        let mut wrap = [0usize; 128];
        wrap[127] = 0x32;
        wrap[0] = 0x40;
        wrap[1] = 0x01; // lighting
        shift_promote_to_head(127, 1, 0x01, |dst, op| {
            wrap[dst] = match op {
                Ok(src) => wrap[src],
                Err(v) => v,
            };
        });
        assert_eq!([wrap[127], wrap[0], wrap[1]], [0x01, 0x32, 0x40]);
    }

    #[test]
    fn physical_core_count_reports_host_cores() {
        let cores = physical_core_count().expect("Windows reports physical cores");
        assert!(cores >= 1 && cores <= 256);
    }

    #[test]
    fn lighting_promotion_respects_barrier_and_tokens() {
        let mut ring = [0usize; 128];
        // Live window: taken = 9 -> head = 10, queued = 4 -> live slots [10, 11, 12, 13].
        ring[10] = 0xAAA0;
        ring[11] = 0xBBB0;
        ring[12] = 0xCCC0; // lighting job
        ring[13] = 0xDDD0;
        // Normal promotion succeeds with >= 16 spare tokens.
        assert_eq!(classify_lighting_promotion(|i| ring[i], 9, 4, 12, 0xCCC0, 16), (0, 10));
        // Few tokens -> outcome 1.
        assert_eq!(classify_lighting_promotion(|i| ring[i], 9, 4, 12, 0xCCC0, 15), (1, 10));
        // Barrier null (0) between head (10) and at (12) -> MUST REFUSE (outcome 3)!
        ring[11] = 0;
        assert_eq!(classify_lighting_promotion(|i| ring[i], 9, 4, 12, 0xCCC0, 64), (3, 10));
        // Barrier null at head (10) -> MUST REFUSE (outcome 3)!
        ring[11] = 0xBBB0;
        ring[10] = 0;
        assert_eq!(classify_lighting_promotion(|i| ring[i], 9, 4, 12, 0xCCC0, 64), (3, 10));
        // Already at head -> outcome 3.
        ring[10] = 0xCCC0;
        assert_eq!(classify_lighting_promotion(|i| ring[i], 9, 4, 10, 0xCCC0, 64), (3, 10));
        // Wrap-around across index 127 -> 0 -> 1.
        let mut wrap = [0usize; 128];
        wrap[127] = 0x1110;
        wrap[0] = 0x2220;
        wrap[1] = 0x3330; // lighting job
        assert_eq!(classify_lighting_promotion(|i| wrap[i], 126, 3, 1, 0x3330, 32), (0, 127));
        // Barrier at index 0 blocks wrap-around promotion!
        wrap[0] = 0;
        assert_eq!(classify_lighting_promotion(|i| wrap[i], 126, 3, 1, 0x3330, 32), (3, 127));
        // Already taken (dist >= queued) -> outcome 2.
        assert_eq!(classify_lighting_promotion(|i| wrap[i], 126, 2, 1, 0x3330, 32), (2, 127));
    }
}
