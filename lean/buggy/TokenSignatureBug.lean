-- EXPECTED TO FAIL. Models DB.getTokenSignature:
--   parts = token.split('.'); if (parts.length > 2) return parts[2]; return '';
-- A malformed token yields '' (a shared auth key). Correct spec: a signature is
-- only produced if there are exactly 3 parts and it is non-empty.

def tokenSignature (parts : List String) : Option String :=
  if h : parts.length > 2 then some parts[2] else some ""

theorem tokenSignature_correct (parts : List String) (r : String)
    (h : tokenSignature parts = some r) :
    ∃ h2 : parts.length = 3, r ≠ "" ∧ r = parts[2] := by
  unfold tokenSignature at h
  split at h <;> simp_all
