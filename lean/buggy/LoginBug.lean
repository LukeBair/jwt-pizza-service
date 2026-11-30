-- EXPECTED TO FAIL. Models DB.getUser: `password && !(await bcrypt.compare(...))`
-- An empty/missing password skips the hash check, so email alone logs in.

def loginAllowed (passwordProvided hashMatches : Bool) : Bool := !passwordProvided || hashMatches

theorem loginAllowed_imp : ∀ p h : Bool, loginAllowed p h = true → p = true ∧ h = true := by
  decide
