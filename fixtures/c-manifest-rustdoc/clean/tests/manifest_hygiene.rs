//! Manifest hygiene gate for pre-merge handoff.
//!
//! Fails when `Cargo.toml` carries a local path dependency or a patch/replace
//! override, which would make the branch build against local sources that
//! downstream users and CI never see.
//!
//! Only compiled with `--features branch-hygiene` (see `required-features`),
//! so it is part of the explicit pre-handoff gate rather than plain `cargo test`.

use std::fs;
use std::path::Path;

#[test]
fn manifest_has_no_local_path_or_patch_overrides() {
    let manifest = Path::new(env!("CARGO_MANIFEST_DIR")).join("Cargo.toml");
    let text = fs::read_to_string(&manifest).expect("read Cargo.toml");
    let path_key = concat!("path", " =");
    let patch_table = concat!("[pat", "ch");
    let replace_table = concat!("[repl", "ace");

    let mut findings = Vec::new();
    // Target tables ([[test]], [[bin]], ...) legitimately carry a `path` key.
    let mut in_target_table = false;
    for (idx, raw) in text.lines().enumerate() {
        let line = raw.trim();
        if line.starts_with('#') {
            continue;
        }
        if line.starts_with('[') {
            in_target_table = line.starts_with("[[");
        }
        let lineno = idx + 1;
        if line.starts_with(patch_table) || line.starts_with(replace_table) {
            findings.push(format!("Cargo.toml:{lineno}: local override table {line}"));
        } else if line.contains(path_key) && !in_target_table {
            findings.push(format!("Cargo.toml:{lineno}: local path dependency {line}"));
        }
    }

    assert!(
        findings.is_empty(),
        "manifest hygiene: {} local override(s) must be removed before merge:\n{}",
        findings.len(),
        findings.join("\n")
    );
}
