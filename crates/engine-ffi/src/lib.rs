//! The nat20-table engine as a library with a C ABI (brief §4): one request line in, one response
//! line out, exactly the lines `nat20-api-server` reads and writes over stdio. No logic lives here:
//! every answer comes from `nat20_api_server::Server::handle_line`.
//!
//! Paths come from the process environment, read once at first use: `NAT20_REGISTRY_ROOT`,
//! `NAT20_DATA_DIR`, `NAT20_PREGENS_DIR`, `NAT20_MAPS_DIR`, `NAT20_WORLDS_DIR`. Unset, they point
//! into the nat20-table checkout Cargo fetched, which is what tests use. The app sets them to its
//! bundle before the first call (brief §7, step 2).
//!
//! `nat20_core` keeps a process-wide registry, so a process runs one table at a time. Engines may
//! be made one after another; none of these functions may be called from two threads at once on
//! the same engine.

use std::{
    ffi::{CStr, CString, c_char},
    panic::{AssertUnwindSafe, catch_unwind},
    ptr,
};

use nat20_api_server::Server;

/// One engine session: the state behind a run of request lines.
pub struct N20Engine {
    server: Server,
}

/// Makes an engine. Returns NULL if the engine failed to start (a panic inside it, such as a
/// registry that would not load). Free it with [`n20_engine_free`].
#[unsafe(no_mangle)]
pub extern "C" fn n20_engine_new() -> *mut N20Engine {
    match catch_unwind(|| N20Engine {
        server: Server::new(),
    }) {
        Ok(engine) => Box::into_raw(Box::new(engine)),
        Err(_) => ptr::null_mut(),
    }
}

/// Answers one request line with one response line (JSON, no newline). Returns NULL when
/// `engine` or `line` is NULL, `line` is not UTF-8, or the engine panicked; a request the engine
/// refuses still gets its error line, as over stdio. Free the result with [`n20_string_free`].
///
/// # Safety
///
/// `engine` is NULL or a pointer from [`n20_engine_new`] not yet freed, used by one thread at a
/// time. `line` is NULL or a NUL-terminated string that stays valid for the call.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn n20_engine_handle(
    engine: *mut N20Engine,
    line: *const c_char,
) -> *mut c_char {
    if engine.is_null() || line.is_null() {
        return ptr::null_mut();
    }
    // SAFETY: the caller promises `engine` came from `n20_engine_new` and is used by one thread.
    let engine = unsafe { &mut *engine };
    // SAFETY: the caller promises `line` is a valid NUL-terminated string for this call.
    let Ok(line) = unsafe { CStr::from_ptr(line) }.to_str() else {
        return ptr::null_mut();
    };
    let answer = catch_unwind(AssertUnwindSafe(|| engine.server.handle_line(line)));
    match answer.map(CString::new) {
        Ok(Ok(text)) => text.into_raw(),
        _ => ptr::null_mut(),
    }
}

/// Frees a string returned by [`n20_engine_handle`]. NULL does nothing.
///
/// # Safety
///
/// `text` is NULL or a pointer from [`n20_engine_handle`] not yet freed.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn n20_string_free(text: *mut c_char) {
    if !text.is_null() {
        // SAFETY: the caller promises `text` came from `CString::into_raw` in this library.
        drop(unsafe { CString::from_raw(text) });
    }
}

/// Frees an engine. NULL does nothing.
///
/// # Safety
///
/// `engine` is NULL or a pointer from [`n20_engine_new`] not yet freed, and no call on it is in
/// flight.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn n20_engine_free(engine: *mut N20Engine) {
    if !engine.is_null() {
        // SAFETY: the caller promises `engine` came from `Box::into_raw` in `n20_engine_new`.
        drop(unsafe { Box::from_raw(engine) });
    }
}
