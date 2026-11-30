# Lean 4 verified core

Lean port of the Dafny core in `dafny/src`. The Node service talks to it through a
long-lived side process (`verified_core`, JSON lines on stdin/stdout).

| Lean | Dafny original | What it proves |
| --- | --- | --- |
| `VerifiedCore/Permissions.lean` | `Permissions.dfy` | each rule `<->` its role/id condition |
| `VerifiedCore/Auth.lean` | `Auth.dfy` | login conjunction; `split`/`join` laws; `tokenSignature` Some/None specs |
| `VerifiedCore/Orders.lean` | `Orders.dfy` | `priceItems` fails iff an id is missing; price/description come from the menu; `total` = sum |
| `VerifiedCore/Paging.lean` | `Paging.dfy` | clamps in range and identity inside it; offsets never negative; `splitPage` laws |
| `Main.lean` | `Main.dfy` + `core.js` | UNVERIFIED glue: JSON-lines dispatch |
| `buggy/*.lean` | `dafny/buggy` | the five buggy models; each must FAIL to compile |
| `Audit.lean` | (none) | fails the build if any theorem uses an axiom besides propext/Classical.choice/Quot.sound (so no `sorry`, `native_decide`) |

## Commands

    brew install elan-init && elan default leanprover/lean4:stable   # one-time (toolchain pinned in lean-toolchain)
    scripts/lean-build.sh          # build + proofs + axiom audit + buggy models must fail
    scripts/lean-build.sh --quick  # just `lake build` (jest's global setup does this if the binary is missing)
    node scripts/bench-verified.js [adapterDir] [N]   # micro-benchmark (default: Lean; pass the Dafny worktree's src/verified to compare)

Binary: `lean/.lake/build/bin/verified_core` (override with `LEAN_CORE_BIN`).

## Trust boundary

Verified: the `VerifiedCore/*.lean` definitions and theorems, as compiled by Lean.
Not verified: `Main.lean` (JSON parsing/dispatch), the Lean compiler/runtime,
`src/verified/client.js` (process management, framing) and `src/verified/index.js`
(JS to JSON conversion, sentinel ids, price units, `String` <-> `List Char`).

## Known gaps versus the Dafny version

* `IndexOfDot` is not ported: `split` is structurally recursive, so the helper (and its three `ensures`) is unnecessary. The properties of `Split` itself (non-empty result, no dots, `join (split s) = s`) are all proved.
* Strings are `List Char` in the proofs (as Dafny's `seq<char>`); the `String` entry points convert with `String.toList`/`String.ofList` and are not themselves proved.
* `Menu` is a list with first-match lookup; the adapter deduplicates ids (last wins, like the Dafny map update).
