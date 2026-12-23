//! Pre-merge branch hygiene gate.
//!
//! Scans `src/` and `tests/` for debug and placeholder leftovers that must not
//! reach the base branch: stray debug macros, placeholder macros, and unexplained
//! ignored tests (an ignored test that states a reason is allowed).
//!
//! Needles are assembled at run time so this file does not flag itself.

use std::fs;
use std::path::{Path, PathBuf};

fn collect_rs(dir: &Path, out: &mut Vec<PathBuf>) {
    let entries = match fs::read_dir(dir) {
        Ok(entries) => entries,
        Err(_) => return,
    };
    for entry in entries {
        let path = entry.expect("read directory entry").path();
        if path.is_dir() {
            collect_rs(&path, out);
        } else if path.extension().map_or(false, |ext| ext == "rs") {
            out.push(path);
        }
    }
}

#[test]
fn no_debug_or_placeholder_leftovers_before_merge() {
    let root = Path::new(env!("CARGO_MANIFEST_DIR"));
    let mut files = Vec::new();
    collect_rs(&root.join("src"), &mut files);
    collect_rs(&root.join("tests"), &mut files);
    files.sort();
    assert!(!files.is_empty(), "hygiene scan found no .rs files to scan");

    let dbg_macro = concat!("dbg", "!(");
    let todo_macro = concat!("tod", "o!(");
    let unimplemented_macro = concat!("unimplemente", "d!(");
    let ignore_attr = concat!("#[", "ignore]");

    let mut findings = Vec::new();
    for file in &files {
        let text = fs::read_to_string(file).expect("read source file");
        let rel = file
            .strip_prefix(root)
            .unwrap_or(file)
            .display()
            .to_string()
            .replace('\\', "/");
        for (idx, line) in text.lines().enumerate() {
            let lineno = idx + 1;
            if line.contains(dbg_macro) {
                findings.push(format!("{rel}:{lineno}: stray debug macro {dbg_macro}"));
            }
            if line.contains(todo_macro) {
                findings.push(format!("{rel}:{lineno}: placeholder {todo_macro}"));
            }
            if line.contains(unimplemented_macro) {
                findings.push(format!("{rel}:{lineno}: placeholder {unimplemented_macro}"));
            }
            if line.contains(ignore_attr) {
                findings.push(format!(
                    "{rel}:{lineno}: unexplained {ignore_attr} (add a reason or re-enable the test)"
                ));
            }
        }
    }

    assert!(
        findings.is_empty(),
        "branch hygiene: {} leftover(s) must be removed before merge:\n{}",
        findings.len(),
        findings.join("\n")
    );
}
