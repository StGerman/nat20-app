//! Replays every `contract/fixtures/*.jsonl` of the pinned nat20-table through the C ABI and
//! requires each response to equal the fixture's, as nat20-table's own conformance test does
//! against `Server` (brief §1, §7 step 1). The fixtures come from the nat20-table checkout Cargo
//! fetched for the pinned `rev`; `NAT20_TABLE_FIXTURES` points elsewhere. Run one fixture:
//! `cargo test -p engine-ffi --test fixtures -- <name>`.

use std::{
    ffi::{CStr, CString},
    fs,
    path::PathBuf,
};

use engine_ffi::{n20_engine_free, n20_engine_handle, n20_engine_new, n20_string_free};
use nat20_api_contract::CONTRACT_VERSION;
use nat20_api_server::{adapter, paths, server::SCHEMA_SHA256};
use serde_json::Value;

fn fixture_dir() -> PathBuf {
    if let Some(dir) = std::env::var_os("NAT20_TABLE_FIXTURES") {
        return PathBuf::from(dir);
    }
    // `pregens_dir()` defaults to `pregens/` at the nat20-table checkout's root.
    assert!(
        std::env::var_os(paths::PREGENS_DIR_VAR).is_none(),
        "unset {} or set NAT20_TABLE_FIXTURES",
        paths::PREGENS_DIR_VAR
    );
    paths::pregens_dir()
        .parent()
        .expect("pregens/ sits in the checkout")
        .join("contract/fixtures")
}

fn fixtures() -> Vec<PathBuf> {
    let dir = fixture_dir();
    let mut files: Vec<PathBuf> = fs::read_dir(&dir)
        .unwrap_or_else(|error| panic!("cannot read {}: {error}", dir.display()))
        .map(|entry| entry.unwrap().path())
        .filter(|path| path.extension().is_some_and(|ext| ext == "jsonl"))
        .collect();
    files.sort();
    files
}

fn substitute(expected: &str) -> String {
    expected
        .replace("$SCHEMA_SHA256", SCHEMA_SHA256.trim())
        .replace("$ENGINE_REV", adapter::engine_rev())
        .replace("$CONTRACT_VERSION", CONTRACT_VERSION)
}

/// One line through the C ABI, the way the app sends it.
fn ask(engine: *mut engine_ffi::N20Engine, request: &str) -> String {
    let line = CString::new(request).expect("a request line has no NUL");
    // SAFETY: `engine` is live and used by this thread only; `line` outlives the call.
    let answer = unsafe { n20_engine_handle(engine, line.as_ptr()) };
    assert!(!answer.is_null(), "the engine gave no line for {request}");
    // SAFETY: `answer` is a NUL-terminated string from `n20_engine_handle`, freed right after.
    let text = unsafe { CStr::from_ptr(answer) }
        .to_str()
        .unwrap()
        .to_owned();
    unsafe { n20_string_free(answer) };
    text
}

#[test]
fn fixtures_replay_through_the_c_abi() {
    let filter = std::env::args().skip(1).find(|arg| !arg.starts_with('-'));
    let mut ran = 0;
    for path in fixtures() {
        let name = path.file_stem().unwrap().to_string_lossy().to_string();
        if filter
            .as_deref()
            .is_some_and(|wanted| !name.contains(wanted))
        {
            continue;
        }
        let engine = n20_engine_new();
        assert!(!engine.is_null(), "{name}: the engine did not start");
        for (index, line) in fs::read_to_string(&path).unwrap().lines().enumerate() {
            if line.trim().is_empty() {
                continue;
            }
            let step: Value = serde_json::from_str(line)
                .unwrap_or_else(|error| panic!("{name}:{}: not JSON: {error}", index + 1));
            let request = match (step.get("request"), step.get("request_raw")) {
                (Some(request), None) => request.to_string(),
                (None, Some(Value::String(raw))) => raw.clone(),
                _ => panic!(
                    "{name}:{}: needs one of `request` or `request_raw`",
                    index + 1
                ),
            };
            let expected: Value =
                serde_json::from_str(&substitute(&step["response"].to_string())).unwrap();
            let actual: Value = serde_json::from_str(&ask(engine, &request)).unwrap();
            assert_eq!(
                actual,
                expected,
                "{name}:{}: response differs for request {request}",
                index + 1
            );
        }
        // SAFETY: `engine` came from `n20_engine_new` and no call is in flight.
        unsafe { n20_engine_free(engine) };
        ran += 1;
    }
    assert!(ran > 0, "no fixture matched");
}

#[test]
fn null_and_bad_input_give_null() {
    // SAFETY: NULL is allowed for every argument.
    unsafe {
        assert!(n20_engine_handle(std::ptr::null_mut(), c"{}".as_ptr()).is_null());
        n20_string_free(std::ptr::null_mut());
        n20_engine_free(std::ptr::null_mut());
    }
    let engine = n20_engine_new();
    // SAFETY: `engine` is live; NULL line is allowed; a non-UTF-8 line is NUL-terminated.
    unsafe {
        assert!(n20_engine_handle(engine, std::ptr::null()).is_null());
        assert!(n20_engine_handle(engine, c"\xff\xfe".as_ptr()).is_null());
        n20_engine_free(engine);
    }
}
