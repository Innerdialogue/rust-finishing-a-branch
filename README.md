# rust-finishing-a-branch

[![CI](https://github.com/Innerdialogue/rust-finishing-a-branch/actions/workflows/ci.yml/badge.svg)](https://github.com/Innerdialogue/rust-finishing-a-branch/actions/workflows/ci.yml)

A portable AI agent skill (`SKILL.md`) for **finishing a Rust/Cargo development branch cleanly before merge or PR handoff**. It runs a fresh pre-handoff Cargo gate on the final tree (`cargo check --all-targets`, `cargo test` with default features, `--no-default-features`, and `--all-features`, `cargo test --doc`, and rustdoc with `-D warnings`, plus Clippy, rustfmt, `cargo-semver-checks`, and `cargo-msrv` when installed). It then audits the diff for Cargo and Git hygiene problems (`Cargo.lock` policy, `dbg!`/`todo!`/`unimplemented!`/`#[ignore]`/`println!` leftovers, stray `path` or `[patch]` overrides, untracked `target/` or scratch files, and `rust-version`/edition/metadata). Finally it confirms the base branch and presents a four-option completion menu (merge locally, push and open a PR with a Cargo evidence summary, keep as-is, or discard only after typing `discard`), without force-pushing or merging on a red or stale gate.

## When to use this skill

Use this skill when implementation is complete and an agent is about to hand a Rust branch off for merge or review, for example:

- **Readiness checks:** someone asks "is this branch ready?", "can we merge?", "open the PR", or "clean up the branch".
- **Feature-flagged crates:** confirming that the branch builds and tests across the default, no-default, and all-features legs, not just plain `cargo test`.
- **Diff cleanup before review:** finding debug leftovers, unexplained ignored tests, and local `path`/`[patch]` overrides that build only on the author's machine.
- **Release branches and workspace merges:** where feature flags, MSRV, or public API compatibility matter.
- **Choosing how the branch lands:** presenting merge, PR, keep, and discard options and letting the owner decide.

It is not for work that is still in progress, for tests that are failing for a known reason that is still being fixed, or for reviewing someone else's code.

## What's inside

| Path | Purpose |
| --- | --- |
| [`SKILL.md`](SKILL.md) | Core agent workflow: run the pre-handoff Cargo gate, audit Cargo and Git diff hygiene, detect the environment and base branch, present the four completion options, execute the chosen option, and clean up safely, plus stop triggers and reporting |
| [`references/pre-handoff-cargo-gate.md`](references/pre-handoff-cargo-gate.md) | Required and optional gate commands, what each one catches, freshness and staleness rules, and the Cargo evidence summary template |
| [`references/diff-hygiene.md`](references/diff-hygiene.md) | `Cargo.lock` policy by project kind, debug and placeholder leftovers, local dependency overrides, untracked build and scratch files, and manifest metadata |
| [`references/completion-options.md`](references/completion-options.md) | The completion menu, the steps for each option (local merge with a re-run gate, push and PR, keep as-is, typed-confirmation discard), cleanup rules, and common Rust-specific mistakes |
| [`fixtures/verify.sh`](fixtures/verify.sh) | Verification runner for the three pre-handoff fixture pairs, including parity, expected-fail checks, Clippy, and rustfmt checks |
| [`fixtures/README.md`](fixtures/README.md) | Individual fixture crates, the scenario each pair models, and the gate results |
| [`.github/workflows/ci.yml`](.github/workflows/ci.yml) | Read-only CI (`contents: read`) validating `SKILL.md` frontmatter and running `fixtures/verify.sh` |

## Quick install

Clone or copy this repository as `rust-finishing-a-branch` into your coding agent's skills directory (keeping `SKILL.md`, `references/`, and `fixtures/` together):

```sh
# Generic / shared agents directory
git clone https://github.com/Innerdialogue/rust-finishing-a-branch.git .agents/skills/rust-finishing-a-branch

# Claude Code
git clone https://github.com/Innerdialogue/rust-finishing-a-branch.git .claude/skills/rust-finishing-a-branch

# Cursor
git clone https://github.com/Innerdialogue/rust-finishing-a-branch.git .cursor/skills/rust-finishing-a-branch
```

Or point your agent directly at [`SKILL.md`](SKILL.md) before it prepares a Rust branch for merge or PR handoff.

## Repository layout

```
rust-finishing-a-branch/
├── SKILL.md                                # the skill instructions
├── references/
│   ├── completion-options.md
│   ├── diff-hygiene.md
│   └── pre-handoff-cargo-gate.md
├── fixtures/                               # pre-handoff Cargo fixture crate pairs
│   ├── README.md
│   ├── verify.sh
│   ├── a-leftover-hygiene/                 # clean/ and dirty/
│   ├── b-feature-matrix/                   # clean/ and trap/
│   └── c-manifest-rustdoc/                 # clean/ and trap/ (trap/vendor/digest/)
├── .github/
│   └── workflows/
│       └── ci.yml                          # read-only CI: metadata check + fixtures/verify.sh
├── README.md
├── LICENSE
└── .gitignore
```

## Prerequisites

- `cargo` and `rustdoc` (both ship with a standard Rust toolchain), needed to run the Cargo gates and the fixture crates.
- `git`, needed by the skill to inspect the branch, its diff, and any linked worktrees.
- A POSIX shell (`sh`) to run the fixture verification script.
- Code that the user has authorised the agent to execute. When execution is not authorised, the skill reports the relevant checks as `Not run`.

Optional tools:

- `cargo-clippy` (`clippy`), for lint checks (`cargo clippy --all-targets --all-features -- -D warnings`).
- `rustfmt` (`cargo fmt`), for formatting checks (`cargo fmt --all --check`).
- `cargo-semver-checks`, for checking public API breaks in library crates against the last release.
- `cargo-msrv`, for checking that a declared `rust-version` is still accurate.

The fixtures were tested with `rustc 1.85.1` / `cargo 1.85.1` / `rustdoc 1.85.1`. All fixture crates use edition 2021 and have zero external dependencies.

## Running the fixture tests

From the repository root:

```sh
sh fixtures/verify.sh
```

The script gives each crate its own target directory inside a private `mktemp -d` root, so an inherited or shared `CARGO_TARGET_DIR` is never used, modified, or cleaned, and it removes that temporary root afterwards. It builds offline (`CARGO_NET_OFFLINE=true`) and allows zero compiler warnings on the checks that are expected to pass (except the one check that deliberately shows rustdoc warnings).

Each fixture is a pair of zero-dependency crates (edition 2021) with distinct `[package]` names. The two crates in a pair share the same `[lib]` name and byte-for-byte identical gate test files, which the script checks with `cmp`. The tests are integration tests, so they compile as a separate crate and see only the public API.

- **A, `a-leftover-hygiene`:** a byte-formatting crate about to be merged. Both crates share `tests/branch_hygiene.rs`, a pre-merge gate that scans `src/` and `tests/` for `dbg!(`, `todo!(`, `unimplemented!(`, and `#[ignore]` without a reason. `clean` must pass `cargo check --all-targets`, `cargo test` (unit tests plus the branch hygiene gate), and `RUSTDOCFLAGS="-D warnings" cargo doc --no-deps`. `dirty` still compiles, so `cargo check --all-targets` must pass, while `cargo test` must fail (exit 101) with `branch hygiene: 4 leftover(s) must be removed before merge:`, listing the `dbg!`, `todo!`, unexplained `#[ignore]`, and `unimplemented!` in `src/lib.rs`, while the unit test binary still reports its own tests as ok. This shows that ordinary tests do not notice leftovers.
- **B, `b-feature-matrix`:** a label crate with a default feature `shout`. Both crates share `tests/labels.rs` and include a doctest. `clean` guards its call to `shout_label` with `#[cfg(feature = "shout")]` and must pass `cargo check --all-targets`, `cargo test`, `cargo test --no-default-features`, `cargo test --all-features`, `cargo test --doc`, and rustdoc with `-D warnings` both with default features and with `--no-default-features`. `trap` calls `shout_label` without the guard: plain `cargo test` (default features) must still pass (the trap), while `cargo test --no-default-features` must fail (exit 101) with `error[E0425]: cannot find function `shout_label` in this scope`, proving that plain `cargo test` hides feature-leg breaks.
- **C, `c-manifest-rustdoc`:** a tag-counter crate whose manifest and docs must be clean before handoff. Both crates share `tests/counter.rs` and `tests/manifest_hygiene.rs`, which is declared with `required-features = ["branch-hygiene"]` so it runs only as an explicit pre-handoff leg (`cargo test --features branch-hygiene`). `clean` must pass `cargo check --all-targets`, `cargo test`, `cargo test --features branch-hygiene`, and rustdoc with `-D warnings`. `trap` has two broken intra-doc links (`TagCounter::get_count`, `TagCounter::len`) and local overrides (a `path = "vendor/digest"` dependency and a `[patch.crates-io]` table pointing at a vendored copy). Plain `cargo test` must still pass in `trap` (the trap), and `cargo doc --no-deps` without `-D warnings` must exit 0 with `warning: unresolved link to \`TagCounter::get_count\``. `RUSTDOCFLAGS="-D warnings" cargo doc --no-deps` must fail (exit 101) with `error: unresolved link to` both broken links, and `cargo test --features branch-hygiene` must fail (exit 101) with `manifest hygiene: 3 local override(s) must be removed before merge:`.

The script treats each expected failure as an **expected fail** and only succeeds when the command exits with exactly 101 and the output contains every expected diagnostic string, so a failure for a different reason is still reported as a problem.

When `cargo clippy` is installed, the script runs `cargo clippy --all-targets -- -D warnings` on the three clean crates (`a-leftover-hygiene/clean`, `b-feature-matrix/clean`, and `c-manifest-rustdoc/clean`). The deliberately dirty or broken crates are not held to the lint gate. When `cargo fmt` is installed, it runs `cargo fmt --all --check` on those same three clean crates. If either tool is missing, the script prints `SKIP` for those checks. It also reports `cargo-semver-checks` and `cargo-msrv` as `SKIP` when those tools are not installed.

Running `cargo` in the fixtures generates `Cargo.lock` files. `verify.sh` records any lockfiles that already existed, removes only newly created ones when it exits or is interrupted, and restores any pre-existing `Cargo.lock` byte-for-byte if Cargo rewrote it. `**/Cargo.lock` is also listed in `.gitignore`.

Individual fixtures are described in [`fixtures/README.md`](fixtures/README.md).

## Continuous integration

[`.github/workflows/ci.yml`](.github/workflows/ci.yml) runs on pushes and pull requests to `main` with read-only repository permissions (`contents: read`). It checks that `SKILL.md` has valid frontmatter with non-empty `name` and `description` fields, prints the Rust toolchain, rustdoc, Clippy, and rustfmt versions, runs `sh fixtures/verify.sh`, and confirms that no `Cargo.lock` or `target/` directory is left behind. Because `verify.sh` runs the Clippy and `cargo fmt` checks itself whenever those tools are installed, they are covered by that same run on runners that have Clippy and rustfmt.

## Tested Hosts

Cross-host assistant testing: **Not yet tested**.

| Host | Status |
| --- | --- |
| Claude Code | Not yet tested |
| Cursor | Not yet tested |
| Codex | Not yet tested |
| Other `SKILL.md`-compatible agents | Not yet tested |

The fixtures were verified locally with `rustc 1.85.1` / `cargo 1.85.1` / `rustdoc 1.85.1`. `cargo clippy`, `cargo fmt`, `cargo-semver-checks`, and `cargo-msrv` were not installed locally, so the Clippy, rustfmt, semver, and MSRV checks were skipped there. No assistant-level evaluation or A/B benchmark of the skill has been run.

## Attribution

Inspired by [`skills/finishing-a-development-branch/SKILL.md`](https://github.com/obra/superpowers/blob/main/skills/finishing-a-development-branch/SKILL.md) in [obra/superpowers](https://github.com/obra/superpowers) (MIT licence, `Copyright (c) 2025 Jesse Vincent`). The flow of verifying tests before offering integration options, the structured completion menu, the typed `discard` confirmation, the rule against force-pushing, and the careful handling of never-committed files during worktree cleanup come from that skill. The Rust-specific Cargo gate, feature-matrix legs, rustdoc and manifest hygiene checks, evidence summary, reference documents, and fixtures were written for this repository.

## Licence

[MIT](LICENSE). Copyright (c) 2026 innerdialogue.
