import Lean
import VerifiedCore
open Lean Elab Command

/-! Audit: every theorem declared in a VerifiedCore.* module may depend only on
the standard axioms (propext, Classical.choice, Quot.sound). In particular no
`sorryAx`, no user axioms, and no `Lean.ofReduceBool` (native_decide). Also
fails if any VerifiedCore.* module declares an `axiom` or `opaque`. -/
#eval show CommandElabM Unit from do
  let env ← getEnv
  let allowed : List Name := [``propext, ``Classical.choice, ``Quot.sound]
  let mut thms : Nat := 0
  let mut bad : Array String := #[]
  for (n, ci) in env.constants.map₁.toList do
    let some idx := env.getModuleIdxFor? n | continue
    let modName := env.header.moduleNames[idx.toNat]!
    unless (`VerifiedCore).isPrefixOf modName do continue
    match ci with
    | .axiomInfo _ => bad := bad.push s!"axiom declared: {n}"
    | .opaqueInfo _ => bad := bad.push s!"opaque declared: {n}"
    | .thmInfo _ =>
      unless n.isInternal || n.isInaccessibleUserName do
        thms := thms + 1
        let ax ← liftCoreM (Lean.collectAxioms n)
        for a in ax do
          unless allowed.contains a do bad := bad.push s!"{n} uses axiom {a}"
    | _ => pure ()
  if bad.isEmpty then
    logInfo m!"AUDIT OK: {thms} theorems, axioms limited to propext/Classical.choice/Quot.sound"
  else
    throwError "AUDIT FAILED:\n{"\n".intercalate bad.toList}"
