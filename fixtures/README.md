# rust-finishing-a-branch fixtures

Self-contained Cargo crates with zero external dependencies. They build offline on `rustc 1.85.1` / `cargo 1.85.1` (`edition = "2021"`, `publish = false`). Every package has a distinct `[package] name`.

Run everything with:

```sh
sh fixtures/verify.sh
```

`verify.sh` builds into a private `mktemp -d` `CARGO_TARGET_DIR`, so a caller's shared `CARGO_TARGET_DIR` and the repository stay untouched. It records pre-existing `Cargo.lock` files, restores them byte-for-byte if Cargo rewrites them, and on `EXIT`, `INT`, or `TERM` removes only newly generated `Cargo.lock` files and its temporary directory. An expected failure counts only when the command exits with status 101 **and** the output contains every listed diagnostic or assertion string.

## Pair A — Debug and leftover hygiene gate (`a-leftover-hygiene/`)

| Crate | Package |
|-------|---------|
| `clean/` | `finish_a_hygiene_clean` |
| `dirty/` | `finish_a_hygiene_dirty` |

Both crates share the byte-for-byte identical pre-merge gate `tests/branch_hygiene.rs` (checked with `cmp`) and the same `[lib]` name `finish_a_bytes`. The gate scans `src/` and `tests/` for `dbg!(`, `todo!(`, `unimplemented!(`, and `#[ignore]` without a reason.

- `clean`: `cargo check --all-targets`, `cargo test`, and `RUSTDOCFLAGS="-D warnings" cargo doc --no-deps` pass.
- `dirty`: `cargo check --all-targets` passes, because leftovers compile. `cargo test` exits 101 with `branch hygiene: 4 leftover(s) must be removed before merge:` listing the `dbg!`, `todo!`, unexplained `#[ignore]`, and `unimplemented!` in `src/lib.rs`. The unit test binary still reports its own tests as ok, which shows that ordinary tests do not notice leftovers.

## Pair B — Feature-matrix trap hidden by plain `cargo test` (`b-feature-matrix/`)

| Crate | Package |
|-------|---------|
| `clean/` | `finish_b_matrix_clean` |
| `trap/` | `finish_b_matrix_trap` |

The crate has a default feature `shout`. Both crates share identical `tests/labels.rs` and `[lib]` name `finish_b_labels`, and both include a doctest.

- Plain `cargo test` (default features) passes in **both** crates.
- `trap` calls `shout_label`, which is `#[cfg(feature = "shout")]`, without a `cfg` guard. `cargo test --no-default-features` exits 101 with `error[E0425]: cannot find function `shout_label` in this scope`.
- `clean` guards the call and passes default, `--no-default-features`, `--all-features`, `--doc`, and rustdoc with `-D warnings` (also with `--no-default-features`).

## Pair C — Manifest and rustdoc pre-handoff trap (`c-manifest-rustdoc/`)

| Crate | Package |
|-------|---------|
| `clean/` | `finish_c_manifest_clean` |
| `trap/` | `finish_c_manifest_trap` |
| `trap/vendor/digest/` | `finish_c_vendor_digest` (local vendored copy used by the trap's overrides) |

Both crates share identical `tests/counter.rs` and `tests/manifest_hygiene.rs`, and `[lib]` name `finish_c_tags`. The manifest hygiene test is declared with `required-features = ["branch-hygiene"]`, so it runs only as an explicit pre-handoff leg (`cargo test --features branch-hygiene`) and not in plain `cargo test`.

- `cargo test` passes in **both** crates.
- `trap` has two broken intra-doc links (`TagCounter::get_count`, `TagCounter::len`). `cargo doc --no-deps` exits 0 with warnings; `RUSTDOCFLAGS="-D warnings" cargo doc --no-deps` exits 101 with `error: unresolved link to ...`.
- `trap` also carries a local `path = "vendor/digest"` dependency and a `[patch.crates-io]` override. `cargo test --features branch-hygiene` exits 101 with `manifest hygiene: 3 local override(s) must be removed before merge:`.
- `clean` passes every gate, including the manifest hygiene leg and rustdoc with `-D warnings`.

## Optional tools

`cargo clippy --all-targets -- -D warnings` and `cargo fmt --all --check` run on the three clean crates only when installed; otherwise `verify.sh` prints `SKIP`. `cargo-semver-checks` and `cargo-msrv` are reported as `SKIP` when not installed.
