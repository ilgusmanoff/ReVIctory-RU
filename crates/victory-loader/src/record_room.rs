//! Draw-record pool expansion and exhaustion guard for Series X|S 1.0.2.1,
//! ported from Vodka's `apps/larp/src/record_room.rs` (Vodka #3802, @sanleesam;
//! GPL-3.0-or-later) by way of `vodka-src`.
//!
//! The title keeps a 48-byte record for each set of resources a draw names, in
//! a pool of 20,000 made once at start. When all are in use, its allocator
//! (title+0x4f3fad0) looks once more under a lock, returns null and writes the
//! record there: an access violation writing 0x10 at title+0x4f3fc13, on every
//! thread that wants a record at that moment (skuza-oss/vodka #3166, #3594).
//!
//! The pool lies behind the frame heaps in a memory region the title reserves
//! and commits whole, and the rest of that region stays unused. Right after
//! the title lays the region out, the pool's size is raised into that rest.
//! When even that is full, the allocator's null record is replaced with
//! thread-local scratch space.
//!
//! For the retail build b99f876b74d4a77f03af5f878223b27bd647b5c35a79d5decd9f716504239e93
//! the same table as in Vodka's `crates/larp-game/src/hooks.rs`.
//! `VICTORY_RECORD_POOL`: how many records to make room for; 0 leaves the
//! title's pool as it is.

use std::cell::UnsafeCell;
use std::sync::OnceLock;
use std::sync::atomic::{AtomicU64, Ordering};

/// The retail build this table is for.
const RETAIL: &str = "b99f876b74d4a77f03af5f878223b27bd647b5c35a79d5decd9f716504239e93";

/// Records the pool is made for: twice the title's, and the most the title's
/// code is safe with.
const RECORDS: usize = 40_000;

const LAID_OUT_RVA: usize = 0xCB_A720;
const LAID_OUT_BYTES: [u8; 5] = [0xE8, 0x4B, 0xDA, 0x00, 0x00];
const RECORDS_AT: usize = 0x77A_E2F8;
const BYTES_AT: usize = 0x77A_E300;
const REGION_AT: usize = 0x77A_EB08;
const REGION_SIZE_AT: usize = 0x77A_EB18;
const RECORD: usize = 48;
const MOST: usize = 40_000;
const TAKEN_RVA: usize = 0x4F3_FC06;
const TAKEN_ENTRY: [u8; 5] = [0x89, 0x06, 0x48, 0x89, 0xF8];
const NONE_RVA: usize = 0x6BA_7C30;

struct Room {
    base: usize,
    records: usize,
}

static ROOM: OnceLock<Room> = OnceLock::new();

/// The allocator releases its lock before the 48-byte write. Each worker needs
/// its own destination until that write finishes. No scratch pointer enters
/// the pool.
#[repr(align(64))]
struct Scratch {
    cell: UnsafeCell<[u8; 64]>,
}

thread_local! {
    static SCRATCH: Scratch = const { Scratch { cell: UnsafeCell::new([0; 64]) } };
}

/// Records asked for with none left.
static REFUSED: AtomicU64 = AtomicU64::new(0);

/// The pool is full: where to write the record instead.
extern "system" fn full() -> *mut u8 {
    let n = REFUSED.fetch_add(1, Ordering::Relaxed) + 1;
    if n.is_power_of_two() {
        tracing::warn!(count = n, "record pool: full; affected draws may temporarily lack textures");
    }
    SCRATCH.with(|scratch| scratch.cell.get().cast())
}

/// In place of the allocator's `mov [rsi],eax; mov rax,rdi`: the same, after a
/// null record is turned into `full`'s memory and the index of the record for
/// none (at `none`) is written.
fn taken_stub(full: usize, none: usize) -> Vec<u8> {
    let mut stub = vec![0x48, 0x85, 0xFF, 0x75, 0]; // test rdi,rdi; jnz behind
    stub.extend([0x48, 0x83, 0xEC, 0x28, 0x48, 0xB8]); // sub rsp,28h; mov rax, full
    stub.extend((full as u64).to_le_bytes());
    stub.extend([0xFF, 0xD0, 0x48, 0x83, 0xC4, 0x28, 0x48, 0x89, 0xC7, 0x48, 0xB9]); // call rax; add rsp,28h; mov rdi,rax; mov rcx, none
    stub.extend((none as u64).to_le_bytes());
    stub.extend([0x8B, 0x01]); // mov eax,[rcx]
    stub[4] = (stub.len() - 5) as u8;
    stub.extend([0x89, 0x06, 0x48, 0x89, 0xF8, 0xC3]); // mov [rsi],eax; mov rax,rdi; ret
    stub
}

/// `VICTORY_RECORD_POOL`: how many records to make room for; 0 leaves the
/// title's pool as it is.
fn asked(value: Option<&str>) -> Option<usize> {
    let Some(text) = value.map(str::trim).filter(|text| !text.is_empty()) else {
        return Some(RECORDS);
    };
    match text.parse() {
        Ok(0) => None,
        Ok(records) => Some(records),
        Err(_) => {
            tracing::warn!("record pool: VICTORY_RECORD_POOL={text} is not a number; using {RECORDS}");
            Some(RECORDS)
        }
    }
}

/// The pool's size in bytes for `records`, from its extent as the title laid
/// it out (address, bytes) and the region it lies in (address, bytes).
fn bytes(records: usize, pool: (usize, usize), region: (usize, usize)) -> Option<usize> {
    let end = region.0.checked_add(region.1)?;
    if pool.0 < region.0 || pool.1 == 0 || !pool.1.is_multiple_of(RECORD) || pool.0.checked_add(pool.1)? > end {
        return None;
    }
    let wanted = records.min(MOST).checked_mul(RECORD)?.min(end - pool.0);
    let wanted = wanted - wanted % RECORD;
    (wanted > pool.1).then_some(wanted)
}

/// Right after the title's frame heaps are laid out.
fn laid_out(_: usize, _: usize) {
    let Some(Room { base, records }) = ROOM.get() else {
        return;
    };
    // SAFETY: globals of the image the table is for, on the thread that has
    // just written them; the pool is made from them later on this thread.
    unsafe {
        let long = |at: usize| ((base + at) as *const usize).read_volatile();
        let size = (base + BYTES_AT) as *mut u32;
        let was = size.read_volatile() as usize;
        match bytes(*records, (long(RECORDS_AT), was), (long(REGION_AT), long(REGION_SIZE_AT))) {
            Some(now) => {
                size.write_volatile(now as u32);
                tracing::info!("record pool: room for {} records, the title's {}", now / RECORD, was / RECORD);
            }
            None => tracing::info!("record pool: the title's {} records", was / RECORD),
        }
    }
}

/// Raises the pool of the image at `base` and catches its end, if it is a
/// build there is a table for. Call before the title runs.
pub fn install(hash: &str, base: usize) {
    if !hash.eq_ignore_ascii_case(RETAIL) {
        return;
    }
    let Some(records) = asked(std::env::var("VICTORY_RECORD_POOL").ok().as_deref()) else {
        return;
    };
    if ROOM.set(Room { base, records }).is_err() {
        return;
    }
    // SAFETY: the table names a call in this exact image, whose bytes are
    // compared; the function it names returns; no title code runs yet.
    if let Err(e) = unsafe {
        crate::after::call_after(
            base + LAID_OUT_RVA,
            &LAID_OUT_BYTES,
            laid_out,
            0,
        )
    } {
        tracing::warn!("record pool: the title's size kept ({e})");
    }
    let stub = taken_stub(full as *const () as usize, base + NONE_RVA);
    // SAFETY: two whole instructions of this exact image, whose bytes are
    // compared, entered by no branch but at the first; the stub does the same
    // and leaves what the allocator's last lines need; the stack is aligned
    // there; no title code runs yet.
    if let Err(e) = unsafe {
        crate::detour::call_stub(base + TAKEN_RVA, &TAKEN_ENTRY, &stub)
    } {
        tracing::warn!("record pool: its end not caught ({e})");
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use windows_sys::Win32::System::Memory::{
        MEM_COMMIT, MEM_RELEASE, MEM_RESERVE, PAGE_EXECUTE_READWRITE, VirtualAlloc, VirtualFree,
    };

    // As the title lays it out on the Series X profile.
    const REGION: (usize, usize) = (0x4EBD_0000, 49_283_072);
    const POOL: (usize, usize) = (0x50FD_0000, 20_000 * 48);

    #[test]
    fn the_pool_grows_into_the_rest_of_its_region_only() {
        assert_eq!(bytes(RECORDS, POOL, REGION), Some(40_000 * 48));
        assert_eq!(bytes(25_000, POOL, REGION), Some(25_000 * 48));
        // Not past what the title's code is safe with, nor the region.
        for records in [40_001, 60_000, usize::MAX] {
            assert_eq!(bytes(records, POOL, REGION), Some(40_000 * 48));
        }
        assert_eq!(
            bytes(RECORDS, POOL, (REGION.0, POOL.0 - REGION.0 + 30_000 * 48 + 7)),
            Some(30_000 * 48)
        );
        // Never smaller, and nothing to do without room.
        assert_eq!(bytes(20_000, POOL, REGION), None);
        assert_eq!(bytes(5_000, POOL, REGION), None);
        assert_eq!(bytes(RECORDS, POOL, (REGION.0, POOL.0 - REGION.0 + POOL.1)), None);
    }

    #[test]
    fn an_extent_the_title_would_not_make_is_left_alone() {
        for pool in [
            (0, 0),
            (POOL.0, 0),
            (POOL.0, 100),
            (REGION.0 - 48, POOL.1),
            (REGION.0 + REGION.1, 48),
            (usize::MAX - 8, 48),
        ] {
            assert_eq!(bytes(RECORDS, pool, REGION), None, "{pool:x?}");
        }
        assert_eq!(bytes(RECORDS, POOL, (0, 0)), None);
        assert_eq!(bytes(RECORDS, POOL, (usize::MAX - 5, 10)), None);
    }

    static NONE: u32 = 77;
    type Allocator = extern "system" fn(&mut u32, *mut u8, u32) -> *mut u8;

    /// Run the stub as the title does: rsi points at the caller's index,
    /// rdi is the record or null, eax its index.
    fn with_stub(test: impl FnOnce(Allocator)) {
        let stub = taken_stub(full as *const () as usize, &raw const NONE as usize);
        assert_eq!(TAKEN_ENTRY, stub[stub.len() - 6..stub.len() - 1]);
        // push rsi; push rdi; sub rsp,28h; mov rsi,rcx; mov rdi,rdx; mov eax,r8d;
        // call behind; add rsp,28h; pop rdi; pop rsi; ret.
        let mut code = vec![
            0x56, 0x57, 0x48, 0x83, 0xEC, 0x28, 0x48, 0x89, 0xCE, 0x48, 0x89, 0xD7, 0x44, 0x89,
            0xC0,
        ];
        code.extend([0xE8, 7, 0, 0, 0, 0x48, 0x83, 0xC4, 0x28, 0x5F, 0x5E, 0xC3]);
        code.extend(&stub);
        // SAFETY: private executable test page freed after all workers join.
        unsafe {
            let page = VirtualAlloc(
                std::ptr::null(),
                4096,
                MEM_COMMIT | MEM_RESERVE,
                PAGE_EXECUTE_READWRITE,
            )
            .cast::<u8>();
            assert!(!page.is_null());
            std::ptr::copy_nonoverlapping(code.as_ptr(), page, code.len());
            test(std::mem::transmute::<*mut u8, Allocator>(page));
            assert_ne!(VirtualFree(page.cast(), 0, MEM_RELEASE), 0);
        }
    }

    #[test]
    fn a_full_pool_gives_the_record_for_none_and_memory_of_ours() {
        with_stub(|run| {
            let mut index = 0;
            let mut record = [0u8; 48];
            assert_eq!(run(&mut index, record.as_mut_ptr(), 5), record.as_mut_ptr());
            assert_eq!(index, 5);
            let fallback = run(&mut index, std::ptr::null_mut(), 0xDEAD);
            assert_eq!(fallback, SCRATCH.with(|scratch| scratch.cell.get().cast()));
            assert_eq!(index, NONE);
        });
    }

    #[test]
    fn concurrent_full_pool_writes_have_distinct_scratch_records() {
        const WORKERS: usize = 8;
        assert_eq!(RECORD, 48);
        assert_eq!(size_of::<Scratch>(), 64);
        let ready = std::sync::Barrier::new(WORKERS);
        with_stub(|run| {
            std::thread::scope(|scope| {
                let mut workers = Vec::new();
                for pattern in 1..=WORKERS as u8 {
                    let ready = &ready;
                    workers.push(scope.spawn(move || {
                        let mut index = 0;
                        let ptr = run(&mut index, std::ptr::null_mut(), 0xDEAD);
                        ready.wait(); // Keep every TLS allocation live before comparing addresses.
                        assert_eq!(index, NONE);
                        assert_eq!(ptr, SCRATCH.with(|scratch| scratch.cell.get().cast()));
                        assert_eq!(ptr.addr() % 64, 0);
                        // SAFETY: checked against this worker's own 64-byte cell above.
                        unsafe {
                            ptr.write_bytes(pattern, 48);
                            assert_eq!(ptr.cast::<[u8; 48]>().read(), [pattern; 48]);
                        }
                        ptr.addr()
                    }));
                }
                let addresses: std::collections::HashSet<_> =
                    workers.into_iter().map(|w| w.join().unwrap()).collect();
                assert_eq!(addresses.len(), WORKERS);
            });
        });
    }

    #[test]
    fn the_switch_names_records_or_turns_it_off() {
        assert_eq!(asked(None), Some(RECORDS));
        assert_eq!(asked(Some(" ")), Some(RECORDS));
        assert_eq!(asked(Some("0")), None);
        assert_eq!(asked(Some(" 30000 ")), Some(30_000));
        assert_eq!(asked(Some("many")), Some(RECORDS));
    }
}
