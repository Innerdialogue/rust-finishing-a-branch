#!/bin/sh
# Verifies the rust-finishing-a-branch fixtures. POSIX sh + cargo only; offline.
# Exit 0 if every expected-pass and expected-fail check matches expectations, 1 otherwise.
# - Uses a private mktemp -d root as CARGO_TARGET_DIR for every cargo invocation,
#   so neither a caller's shared CARGO_TARGET_DIR nor the repo receives build output.
# - Records and snapshots pre-existing Cargo.lock files anywhere under fixtures/;
#   on exit/interrupt/termination removes ONLY newly generated Cargo.lock files
#   and restores any pre-existing one that Cargo rewrote, byte-for-byte.
# - Verifies that each pair shares byte-for-byte identical gate test files and [lib] names.
# - An expected failure counts only if the command exits with the exact expected
#   status (101) AND its output contains every expected diagnostic string.
set -eu
cd "$(dirname "$0")" || exit 1
fails=0

tmp_root=$(mktemp -d "${TMPDIR:-/tmp}/rfb-verify.XXXXXX") || exit 1
preexisting_locks="$tmp_root/preexisting_locks"
: > "$preexisting_locks"
mkdir -p "$tmp_root/locks"

snapshot_name() {
  printf '%s' "$1" | tr '/: ' '___'
}

find . -name Cargo.lock -type f | sed 's#^\./##' | sort > "$tmp_root/found_locks"
while IFS= read -r lock; do
  [ -n "$lock" ] || continue
  printf '%s\n' "$lock" >> "$preexisting_locks"
  cp "$lock" "$tmp_root/locks/$(snapshot_name "$lock").lock"
done < "$tmp_root/found_locks"

cleanup() {
  while IFS= read -r lock; do
    [ -n "$lock" ] || continue
    saved="$tmp_root/locks/$(snapshot_name "$lock").lock"
    if [ -f "$saved" ] && ! cmp -s "$saved" "$lock"; then
      cp "$saved" "$lock"
    fi
  done < "$preexisting_locks"
  find . -name Cargo.lock -type f | sed 's#^\./##' > "$tmp_root/now_locks" 2>/dev/null || true
  while IFS= read -r lock; do
    [ -n "$lock" ] || continue
    if ! grep -qxF "$lock" "$preexisting_locks" 2>/dev/null; then
      rm -f "$lock"
    fi
  done < "$tmp_root/now_locks"
  find . -name target -type d -prune -exec rm -rf {} + 2>/dev/null || true
  rm -rf "$tmp_root"
}

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

export CARGO_NET_OFFLINE=true

has_clippy=0
if cargo clippy --version >/dev/null 2>&1; then
  has_clippy=1
fi
has_fmt=0
if cargo fmt --version >/dev/null 2>&1; then
  has_fmt=1
fi

target_for() {
  printf '%s/%s' "$tmp_root" "$(printf '%s' "$1" | tr '/: ' '___')"
}

# run_gate DIR LABEL EXPECT(pass|fail) [EXPECTED_TEXT...] -- COMMAND...
run_gate() {
  dir=$1
  label=$2
  expect=$3
  shift 3
  texts=""
  while [ "$#" -gt 0 ] && [ "$1" != "--" ]; do
    texts="$texts
$1"
    shift
  done
  shift
  crate_target=$(target_for "$dir")
  set +e
  out=$(cd "$dir" && CARGO_TARGET_DIR="$crate_target" "$@" 2>&1)
  code=$?
  set -e

  ok=1
  if [ "$expect" = "pass" ]; then
    [ "$code" -eq 0 ] || ok=0
  else
    [ "$code" -eq 101 ] || ok=0
  fi
  missing=""
  old_ifs=$IFS
  IFS='
'
  for t in $texts; do
    if ! printf '%s\n' "$out" | grep -qF -- "$t"; then
      ok=0
      missing="$missing [$t]"
    fi
  done
  IFS=$old_ifs

  if [ "$ok" -eq 1 ]; then
    if [ "$expect" = "pass" ]; then
      echo "OK    $label (expected pass, exit $code)"
    else
      echo "OK    $label (expected fail, exit $code, diagnostic matched)"
    fi
  else
    echo "BAD   $label (unexpected result: exit $code, expected $expect)${missing:+; missing text:$missing}"
    printf '%s\n' "$out" | sed 's/^/      /'
    fails=$((fails + 1))
  fi

  if [ "$expect" = "pass" ] && [ "${allow_warnings:-0}" -ne 1 ] && printf '%s\n' "$out" | grep -q '^warning'; then
    echo "WARN  $label produced warnings"
    fails=$((fails + 1))
  fi
}

check_parity() {
  if [ -f "$1" ] && [ -f "$2" ] && cmp -s "$1" "$2"; then
    echo "OK    $3 (identical files)"
  else
    echo "BAD   $3 (files differ or missing: $1 vs $2)"
    fails=$((fails + 1))
  fi
}

check_lib_name() {
  got=$(awk '/^\[lib\]/{f=1; next} /^\[/{f=0} f && /^name = /{sub(/^name = "/, ""); sub(/"$/, ""); print; exit}' "$1/Cargo.toml")
  if [ "$got" = "$2" ]; then
    echo "OK    $1 [lib] name = $2"
  else
    echo "BAD   $1 [lib] name is '$got', expected '$2'"
    fails=$((fails + 1))
  fi
}

check_distinct_package_names() {
  names=$(find . -name Cargo.toml -type f -exec awk '/^\[package\]/{getline; sub(/^name = "/, ""); sub(/"$/, ""); print}' {} \; | sort)
  total=$(printf '%s\n' "$names" | grep -c . || true)
  uniq_total=$(printf '%s\n' "$names" | sort -u | grep -c . || true)
  if [ "$total" -eq "$uniq_total" ] && [ "$total" -gt 0 ]; then
    echo "OK    $total fixture packages have distinct [package] names"
  else
    echo "BAD   duplicate [package] names ($total packages, $uniq_total distinct)"
    fails=$((fails + 1))
  fi
}

echo "== Toolchain"
rustc --version
cargo --version

echo "== Fixture parity (shared tests, lib names, distinct package names)"
check_parity a-leftover-hygiene/clean/tests/branch_hygiene.rs a-leftover-hygiene/dirty/tests/branch_hygiene.rs \
  "A branch hygiene test clean/dirty"
for d in clean dirty; do check_lib_name "a-leftover-hygiene/$d" finish_a_bytes; done
check_parity b-feature-matrix/clean/tests/labels.rs b-feature-matrix/trap/tests/labels.rs \
  "B labels test clean/trap"
for d in clean trap; do check_lib_name "b-feature-matrix/$d" finish_b_labels; done
check_parity c-manifest-rustdoc/clean/tests/counter.rs c-manifest-rustdoc/trap/tests/counter.rs \
  "C counter test clean/trap"
check_parity c-manifest-rustdoc/clean/tests/manifest_hygiene.rs c-manifest-rustdoc/trap/tests/manifest_hygiene.rs \
  "C manifest hygiene test clean/trap"
for d in clean trap; do check_lib_name "c-manifest-rustdoc/$d" finish_c_tags; done
check_distinct_package_names

echo "== A: debug and leftover hygiene gate (clean / dirty)"
run_gate a-leftover-hygiene/clean "A clean: cargo check --all-targets" pass -- cargo check --all-targets
run_gate a-leftover-hygiene/clean "A clean: cargo test (unit tests + branch hygiene)" pass \
  'test tests::formats_bytes_kib_and_mib ... ok' \
  'test no_debug_or_placeholder_leftovers_before_merge ... ok' -- cargo test
run_gate a-leftover-hygiene/clean "A clean: RUSTDOCFLAGS=-D warnings cargo doc --no-deps" pass -- \
  env RUSTDOCFLAGS="-D warnings" cargo doc --no-deps
run_gate a-leftover-hygiene/dirty "A dirty: cargo check --all-targets (leftovers compile cleanly)" pass -- \
  cargo check --all-targets
run_gate a-leftover-hygiene/dirty "A dirty: cargo test (shared branch hygiene gate)" fail \
  'test tests::formats_bytes_kib_and_mib ... ok' \
  'test no_debug_or_placeholder_leftovers_before_merge ... FAILED' \
  'branch hygiene: 4 leftover(s) must be removed before merge:' \
  'src/lib.rs:9: stray debug macro dbg!(' \
  'src/lib.rs:21: placeholder todo!(' \
  'src/lib.rs:36: unexplained #[ignore] (add a reason or re-enable the test)' \
  'src/lib.rs:38: placeholder unimplemented!(' \
  'test result: ok. 1 passed; 0 failed; 1 ignored' \
  -- cargo test

echo "== B: feature-matrix trap hidden by plain cargo test (clean / trap)"
run_gate b-feature-matrix/clean "B clean: cargo check --all-targets" pass -- cargo check --all-targets
run_gate b-feature-matrix/clean "B clean: cargo test (default features)" pass \
  'test label_trims_whitespace ... ok' \
  'test display_label_follows_feature ... ok' \
  'test result: ok. 1 passed' -- cargo test
run_gate b-feature-matrix/clean "B clean: cargo test --no-default-features" pass \
  'test display_label_follows_feature ... ok' -- cargo test --no-default-features
run_gate b-feature-matrix/clean "B clean: cargo test --all-features" pass \
  'test display_label_follows_feature ... ok' -- cargo test --all-features
run_gate b-feature-matrix/clean "B clean: cargo test --doc" pass \
  'test result: ok. 1 passed' -- cargo test --doc
run_gate b-feature-matrix/clean "B clean: RUSTDOCFLAGS=-D warnings cargo doc --no-deps" pass -- \
  env RUSTDOCFLAGS="-D warnings" cargo doc --no-deps
run_gate b-feature-matrix/clean "B clean: RUSTDOCFLAGS=-D warnings cargo doc --no-deps --no-default-features" pass -- \
  env RUSTDOCFLAGS="-D warnings" cargo doc --no-deps --no-default-features
run_gate b-feature-matrix/trap "B trap: cargo test (default features pass: the trap)" pass \
  'test display_label_follows_feature ... ok' \
  'test result: ok. 1 passed' -- cargo test
run_gate b-feature-matrix/trap "B trap: cargo test --no-default-features (feature-gated call)" fail \
  'error[E0425]: cannot find function `shout_label` in this scope' \
  'could not compile `finish_b_matrix_trap` (lib)' \
  -- cargo test --no-default-features

echo "== C: manifest and rustdoc pre-handoff trap (clean / trap)"
run_gate c-manifest-rustdoc/clean "C clean: cargo check --all-targets" pass -- cargo check --all-targets
run_gate c-manifest-rustdoc/clean "C clean: cargo test (default features)" pass \
  'test counts_each_tag_separately ... ok' -- cargo test
run_gate c-manifest-rustdoc/clean "C clean: cargo test --features branch-hygiene (manifest hygiene gate)" pass \
  'test manifest_has_no_local_path_or_patch_overrides ... ok' -- cargo test --features branch-hygiene
run_gate c-manifest-rustdoc/clean "C clean: RUSTDOCFLAGS=-D warnings cargo doc --no-deps" pass -- \
  env RUSTDOCFLAGS="-D warnings" cargo doc --no-deps
# Cargo 1.100 warns `unused dependency` for the leftover vendored path dependency; that
# warning is part of the trap, so it is allowed here (1.85 prints no such warning).
allow_warnings=1
run_gate c-manifest-rustdoc/trap "C trap: cargo test (default features pass: the trap)" pass \
  'test counts_each_tag_separately ... ok' -- cargo test
allow_warnings=1
run_gate c-manifest-rustdoc/trap "C trap: cargo doc --no-deps without -D warnings (broken links only warn)" pass \
  'warning: unresolved link to `TagCounter::get_count`' -- cargo doc --no-deps
allow_warnings=0
run_gate c-manifest-rustdoc/trap "C trap: RUSTDOCFLAGS=-D warnings cargo doc --no-deps (broken intra-doc links)" fail \
  'error: unresolved link to `TagCounter::get_count`' \
  'error: unresolved link to `TagCounter::len`' \
  '`-D rustdoc::broken-intra-doc-links` implied by `-D warnings`' \
  'could not document `finish_c_manifest_trap`' \
  -- env RUSTDOCFLAGS="-D warnings" cargo doc --no-deps
run_gate c-manifest-rustdoc/trap "C trap: cargo test --features branch-hygiene (manifest hygiene gate)" fail \
  'test manifest_has_no_local_path_or_patch_overrides ... FAILED' \
  'manifest hygiene: 3 local override(s) must be removed before merge:' \
  'Cargo.toml:17: local path dependency finish_c_vendor_digest = { path = "vendor/digest" }' \
  'Cargo.toml:19: local override table [patch.crates-io]' \
  'Cargo.toml:20: local path dependency finish_c_vendor_digest = { path = "vendor/digest" }' \
  -- cargo test --features branch-hygiene

echo "== Optional tools"
OPTIONAL_DIRS="
a-leftover-hygiene/clean
b-feature-matrix/clean
c-manifest-rustdoc/clean
"
for dir in $OPTIONAL_DIRS; do
  if [ "$has_clippy" -eq 1 ]; then
    run_gate "$dir" "$dir clippy --all-targets -- -D warnings" pass -- \
      cargo clippy --all-targets -- -D warnings
  else
    echo "SKIP  $dir clippy (cargo clippy not installed)"
  fi
  if [ "$has_fmt" -eq 1 ]; then
    set +e
    out=$(cd "$dir" && cargo fmt --all --check 2>&1)
    code=$?
    set -e
    if [ "$code" -eq 0 ]; then
      echo "OK    $dir fmt --all --check (expected pass, exit 0)"
    else
      echo "BAD   $dir fmt --all --check (unexpected exit $code)"
      printf '%s\n' "$out" | sed 's/^/      /'
      fails=$((fails + 1))
    fi
  else
    echo "SKIP  $dir fmt (cargo fmt not installed)"
  fi
done

for tool in cargo-semver-checks cargo-msrv; do
  if command -v "$tool" >/dev/null 2>&1; then
    echo "INFO  $tool installed (not exercised: fixtures are unpublished crates with no release baseline)"
  else
    echo "SKIP  $tool (not installed; optional pre-handoff check)"
  fi
done

echo
if [ "$fails" -eq 0 ]; then
  echo "All fixture checks matched expectations."
  exit 0
fi
echo "$fails fixture check(s) did not match expectations."
exit 1
