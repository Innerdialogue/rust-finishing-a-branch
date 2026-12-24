# rust-finishing-a-branch: agent instructions

## Purpose

This repository packages the `rust-finishing-a-branch` agent skill: it finishes a Rust/Cargo development branch cleanly before merge or PR handoff by running a fresh pre-handoff Cargo gate, auditing the diff for Cargo and Git hygiene problems, and presenting a completion menu without force-pushing or merging on a red or stale gate.

## Repository layout

```
rust-finishing-a-branch/
├── SKILL.md                  # the skill instructions (YAML frontmatter + workflow)
├── README.md                 # usage, install, prerequisites, fixture commands, attribution
├── AGENTS.md                 # this file
├── llms.txt                  # machine-readable index of the skill and reference files
├── references/               # supporting guides loaded by SKILL.md
│   ├── pre-handoff-cargo-gate.md
│   ├── diff-hygiene.md
│   └── completion-options.md
├── fixtures/                 # pre-handoff Cargo fixture crate pairs
│   ├── README.md             # what each fixture models
│   ├── verify.sh             # verification runner
│   ├── a-leftover-hygiene/         # clean/ and dirty/
│   ├── b-feature-matrix/           # clean/ and trap/
│   └── c-manifest-rustdoc/         # clean/ and trap/ (trap/vendor/digest/)
├── .github/workflows/ci.yml  # read-only CI: SKILL.md frontmatter check + fixtures/verify.sh
├── LICENSE                   # MIT licence
└── .gitignore
```

## Verifying changes

```sh
sh fixtures/verify.sh
```

The script gives every Cargo invocation its own isolated temporary `CARGO_TARGET_DIR` inside a private `mktemp -d` root, so an inherited or shared `CARGO_TARGET_DIR` is never used, and removes that temporary directory afterwards. Cargo may generate `Cargo.lock` files; the script removes only the lockfiles newly created by the run and leaves pre-existing ones alone. Do not commit `target/` or `Cargo.lock`. Some fixtures are designed to fail, and the script passes only when those expected failures happen exactly as designed (see [`fixtures/README.md`](fixtures/README.md)).

## Rules for agents editing this repository

- Keep the `SKILL.md` YAML frontmatter valid: `name` must stay `rust-finishing-a-branch` (matching the folder and repository), and `description` must stay non-empty and trigger-focused (when an agent should use the skill).
- Preserve expected-fail versus expected-pass fixture semantics:
  - Every `clean/` crate must pass the pre-handoff gate across its feature legs, doctests, and rustdoc `-D warnings`.
  - `dirty` (A) and the `trap/` crates (B and C) are expected fails on the specific gate that catches them (branch hygiene test, `--no-default-features`, rustdoc `-D warnings`, or manifest hygiene), even though ordinary `cargo test` may still pass.
- Do not weaken `fixtures/verify.sh` checks to make a run pass; fix the cause instead.
- Keep CI read-only: [`.github/workflows/ci.yml`](.github/workflows/ci.yml) must keep `permissions: contents: read`, with no deploy steps or secrets.
- Preserve the licence and attribution notices in `LICENSE` and the README Attribution section.
- Use `Innerdialogue` / `innerdialogue` only for the owner or author; never add personal names, emails, or private URLs.
