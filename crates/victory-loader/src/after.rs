//! Something of ours done right after one call in the title's code returns,
//! whatever the function called takes and returns.
//!
//! Ported from larp-loader `after.rs` (GPL-3.0-or-later, by way of
//! `vodka-src`): the call (`E8 rel32`) is aimed at a stub that names the site
//! and jumps to a thunk. The thunk keeps the return address aside, puts its
//! own second half in its place and jumps to the function the title called,
//! which so runs with the argument registers (rcx, rdx, r8, r9, r10, xmm0 to
//! xmm3) and the stack exactly as the title set them. When it returns, the
//! thunk calls what was asked for, with the first argument (rcx) the function
//! was called with, and returns to the title with the function's rax and xmm0.
//!
//! Only used for the record-room patch so far (Vodka #3802, `record_room.rs`).

use std::cell::RefCell;
use std::sync::Mutex;

use windows_sys::Win32::System::Diagnostics::Debug::FlushInstructionCache;
use windows_sys::Win32::System::Memory::{PAGE_EXECUTE_READ, VirtualProtect};
use windows_sys::Win32::System::Threading::GetCurrentProcess;

use crate::detour::{DetourError, patch};

/// A site: the function its call named, and what runs after it (with the
/// call's rcx and the site's cookie).
#[derive(Clone, Copy)]
struct Site {
    callee: usize,
    after: fn(usize, usize),
    cookie: usize,
}

static SITES: Mutex<Vec<Site>> = Mutex::new(Vec::new());

thread_local! {
    /// The calls under way on this thread: site, return address, rcx.
    static UNDER_WAY: RefCell<Vec<(usize, usize, usize)>> = const { RefCell::new(Vec::new()) };
}

extern "C" fn enter(site: usize, back: usize, first: usize) -> usize {
    UNDER_WAY.with_borrow_mut(|calls| calls.push((site, back, first)));
    SITES.lock().unwrap_or_else(|e| e.into_inner())[site].callee
}

extern "C" fn leave() -> usize {
    let (site, back, first) = UNDER_WAY
        .with_borrow_mut(|calls| calls.pop())
        .expect("a call that was entered");
    let site = SITES.lock().unwrap_or_else(|e| e.into_inner())[site];
    (site.after)(first, site.cookie);
    back
}

unsafe extern "C" {
    fn victory_after_thunk();
}

std::arch::global_asm!(
    "
    .globl victory_after_thunk
    .def victory_after_thunk; .scl 2; .type 32; .endef
victory_after_thunk:
    push rcx
    push rdx
    push r8
    push r9
    sub rsp, 0x68
    movups [rsp + 0x20], xmm0
    movups [rsp + 0x30], xmm1
    movups [rsp + 0x40], xmm2
    movups [rsp + 0x50], xmm3
    mov [rsp + 0x60], r10
    mov r8, rcx
    mov rdx, [rsp + 0x88]
    mov rcx, r11
    call {enter}
    movups xmm0, [rsp + 0x20]
    movups xmm1, [rsp + 0x30]
    movups xmm2, [rsp + 0x40]
    movups xmm3, [rsp + 0x50]
    mov r10, [rsp + 0x60]
    add rsp, 0x68
    pop r9
    pop r8
    pop rdx
    pop rcx
    lea r11, [rip + 2f]
    mov [rsp], r11
    jmp rax
2:
    sub rsp, 0x40
    mov [rsp + 0x20], rax
    movups [rsp + 0x28], xmm0
    call {leave}
    mov r11, rax
    mov rax, [rsp + 0x20]
    movups xmm0, [rsp + 0x28]
    add rsp, 0x40
    jmp r11
    ",
    enter = sym enter,
    leave = sym leave,
);

/// Makes the call at `target` (the bytes `old`, `E8 rel32`) run `after`
/// when the function it names has returned, with the rcx that function
/// was called with and `cookie`.
///
/// # Safety
/// `target` is a call instruction of mapped title code with the bytes
/// `old`; the function it names returns to its caller (no jump out past
/// it, no exception through it); no title code runs yet.
pub unsafe fn call_after(
    target: usize,
    old: &[u8; 5],
    after: fn(usize, usize),
    cookie: usize,
) -> Result<(), DetourError> {
    const STUB: usize = 24;
    let callee = (target + 5)
        .wrapping_add_signed(i32::from_le_bytes([old[1], old[2], old[3], old[4]]) as isize);
    let site = {
        let mut sites = SITES.lock().unwrap_or_else(|e| e.into_inner());
        sites.push(Site {
            callee,
            after,
            cookie,
        });
        sites.len() - 1
    };
    // `mov r11, site; mov rax, thunk; jmp rax`, in a page of its own near
    // the call site so the `call` keeps its rel32.
    let mut code = [0xCCu8; STUB];
    code[..2].copy_from_slice(&[0x49, 0xBB]);
    code[2..10].copy_from_slice(&(site as u64).to_le_bytes());
    code[10..12].copy_from_slice(&[0x48, 0xB8]);
    code[12..20].copy_from_slice(&(victory_after_thunk as *const () as u64).to_le_bytes());
    code[20..22].copy_from_slice(&[0xFF, 0xE0]);
    // SAFETY: our own fresh page from the near allocator, written, made
    // executable, flushed; the call is replaced as `patch` requires.
    unsafe {
        let page = crate::tls::near(target, STUB).map_err(|_| DetourError::NoRoom(target))?;
        std::ptr::copy_nonoverlapping(code.as_ptr(), page, STUB);
        let mut was = 0u32;
        if VirtualProtect(page.cast(), STUB, PAGE_EXECUTE_READ, &mut was) == 0 {
            return Err(DetourError::Protect(page as usize));
        }
        FlushInstructionCache(GetCurrentProcess(), page.cast(), STUB);
        let rel = i32::try_from(page as i64 - (target + 5) as i64)
            .map_err(|_| DetourError::Reach(target))?;
        let mut new = [0u8; 5];
        new[0] = 0xE8;
        new[1..5].copy_from_slice(&rel.to_le_bytes());
        patch(target, old, &new)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::atomic::{AtomicUsize, Ordering};
    use windows_sys::Win32::System::Memory::{
        MEM_COMMIT, MEM_RELEASE, MEM_RESERVE, PAGE_EXECUTE_READWRITE, VirtualAlloc, VirtualFree,
    };

    #[test]
    fn call_after_preserves_return_and_passes_first_arg_and_cookie() {
        static SEEN_ARG: AtomicUsize = AtomicUsize::new(0);
        static SEEN_COOKIE: AtomicUsize = AtomicUsize::new(0);

        fn on_after(first: usize, cookie: usize) {
            SEEN_ARG.store(first, Ordering::SeqCst);
            SEEN_COOKIE.store(cookie, Ordering::SeqCst);
        }

        // Layout in one executable page:
        //   0x00: caller(rcx, rdx): sub rsp, 0x28; call callee (+0x18); add rsp, 0x28; ret
        //   0x18: callee(rcx, rdx): lea rax, [rcx + rdx]; ret
        const CALL_OFFSET: usize = 4;
        const CALLEE_OFFSET: usize = 0x18;
        const REL32: i32 = (CALLEE_OFFSET as i32) - ((CALL_OFFSET + 5) as i32);
        let rel = REL32.to_le_bytes();
        let old_call: [u8; 5] = [0xE8, rel[0], rel[1], rel[2], rel[3]];

        let mut page_bytes = [0x90u8; 32];
        // sub rsp, 0x28
        page_bytes[0..4].copy_from_slice(&[0x48, 0x83, 0xEC, 0x28]);
        // call callee
        page_bytes[4..9].copy_from_slice(&old_call);
        // add rsp, 0x28; ret
        page_bytes[9..14].copy_from_slice(&[0x48, 0x83, 0xC4, 0x28, 0xC3]);
        // callee: lea rax, [rcx + rdx]; ret
        page_bytes[CALLEE_OFFSET..CALLEE_OFFSET + 5].copy_from_slice(&[0x48, 0x8D, 0x04, 0x11, 0xC3]);

        unsafe {
            let mem = VirtualAlloc(
                std::ptr::null(),
                4096,
                MEM_COMMIT | MEM_RESERVE,
                PAGE_EXECUTE_READWRITE,
            )
            .cast::<u8>();
            assert!(!mem.is_null());
            std::ptr::copy_nonoverlapping(page_bytes.as_ptr(), mem, page_bytes.len());
            let mut old_prot = 0u32;
            VirtualProtect(mem.cast(), 4096, PAGE_EXECUTE_READ, &mut old_prot);

            call_after(mem as usize + CALL_OFFSET, &old_call, on_after, 0xCAFE_1234).unwrap();

            let caller: extern "system" fn(usize, usize) -> usize = std::mem::transmute(mem);
            assert_eq!(caller(40, 2), 42);
            assert_eq!(SEEN_ARG.load(Ordering::SeqCst), 40);
            assert_eq!(SEEN_COOKIE.load(Ordering::SeqCst), 0xCAFE_1234);

            assert_ne!(VirtualFree(mem.cast(), 0, MEM_RELEASE), 0);
        }
    }
}
