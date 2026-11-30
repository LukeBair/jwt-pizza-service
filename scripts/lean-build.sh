#!/usr/bin/env bash
# Build the Lean verified core, check every proof, audit axioms, and confirm
# every buggy model is rejected. Produces lean/.lake/build/bin/verified_core.
#   --quick   only `lake build` (what jest setup uses when the binary is missing)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LEAN_DIR="$ROOT/lean"
export PATH="$HOME/.elan/bin:$PATH"
command -v lake >/dev/null || { echo "lake not found (install elan: brew install elan-init)" >&2; exit 2; }
cd "$LEAN_DIR"

echo "== lake build (proofs are checked as part of compiling; warnings are errors)"
if [ "${1:-}" = "--quick" ]; then lake build > /tmp/lean-build.log 2>&1 || { tail -n 40 /tmp/lean-build.log; exit 1; }; echo "built"; exit 0; fi
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
lake build --wfail > "$TMP/build.log" 2>&1 || { tail -n 40 "$TMP/build.log"; echo "FAIL: lake build" >&2; exit 1; }
tail -n 1 "$TMP/build.log"

echo "== forbidden constructs in the verified part"
if grep -nE '\b(sorry|axiom|native_decide|implemented_by|unsafe|extern|opaque)\b' VerifiedCore/*.lean | grep -v '^\S*:[0-9]*:\s*--'; then
  echo "FAIL: forbidden construct found" >&2; exit 1
fi
echo "none"

echo "== axiom audit"
lake env lean Audit.lean > "$TMP/audit.log" 2>&1 || { cat "$TMP/audit.log"; echo "FAIL: audit" >&2; exit 1; }
grep -q 'AUDIT OK' "$TMP/audit.log" || { cat "$TMP/audit.log"; echo "FAIL: audit" >&2; exit 1; }
sed 's/^.*info: //' "$TMP/audit.log"
echo "hand-written theorems: $(grep -hc '^theorem' VerifiedCore/*.lean | paste -sd+ - | bc)"

echo "== checking lean/buggy (each must fail to compile)"
shopt -s nullglob
buggy=("$LEAN_DIR"/buggy/*.lean)
[ "${#buggy[@]}" -gt 0 ] || { echo "no buggy models" >&2; exit 1; }
for f in "${buggy[@]}"; do
  if lake env lean "$f" > "$TMP/buggy.log" 2>&1; then
    echo "FAIL: $(basename "$f") unexpectedly compiled" >&2; exit 1
  fi
  # must be a proof failure, not a missing import / syntax problem
  if ! grep -qE 'error: (unsolved goals|omega could not prove|Tactic `decide` proved|.*could not|.*failed)' "$TMP/buggy.log" \
     || grep -qE 'unknown (module|package)|bad import|object file' "$TMP/buggy.log"; then
    echo "FAIL: $(basename "$f") failed for the wrong reason:" >&2; head -n 10 "$TMP/buggy.log" >&2; exit 1
  fi
  echo "  fails as expected: $(basename "$f"): $(grep -m1 'error' "$TMP/buggy.log" | sed 's/^.*error: //')"
done
echo "OK: binary at $LEAN_DIR/.lake/build/bin/verified_core"
