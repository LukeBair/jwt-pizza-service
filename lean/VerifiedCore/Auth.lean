import VerifiedCore.Types

/-! Auth rules. Strings are handled as `List Char` (Dafny's `seq<char>`); the
thin `String` wrappers at the bottom only convert. -/

def passwordProvided (password : List Char) : Bool := !password.isEmpty
theorem passwordProvided_iff (password : List Char) :
    passwordProvided password = true ↔ password.length > 0 := by
  cases password <;> simp [passwordProvided]

-- Login is allowed only when a password was supplied AND it matched the hash.
def loginAllowed (passwordProvided hashMatches : Bool) : Bool := passwordProvided && hashMatches
theorem loginAllowed_imp (p h : Bool) : loginAllowed p h = true → p = true ∧ h = true := by
  simp [loginAllowed]
theorem loginAllowed_iff (p h : Bool) : loginAllowed p h = true ↔ (p = true ∧ h = true) := by
  simp [loginAllowed]

/-- Prepend a character to the first part of an already-split string. -/
def splitCons (c : Char) : List (List Char) → List (List Char)
  | [] => [[c]]
  | p :: ps => if c = '.' then [] :: p :: ps else (c :: p) :: ps

/-- Split on '.' (like JS `split('.')`). -/
def split : List Char → List (List Char)
  | [] => [[]]
  | c :: cs => splitCons c (split cs)

/-- Inverse of `split`: rejoin with '.'. -/
def join : List (List Char) → List Char
  | [] => []
  | [p] => p
  | p :: q :: qs => p ++ '.' :: join (q :: qs)

theorem split_ne_nil (s : List Char) : split s ≠ [] := by
  induction s with
  | nil => simp [split]
  | cons c cs ih =>
    cases h : split cs with
    | nil => exact absurd h ih
    | cons p ps => by_cases hc : c = '.' <;> simp [split, h, splitCons, hc]

/-- |parts| >= 1 -/
theorem split_length_pos (s : List Char) : (split s).length ≥ 1 := by
  cases h : split s with
  | nil => exact absurd h (split_ne_nil s)
  | cons _ _ => simp

/-- no part contains '.' -/
theorem split_no_dot (s : List Char) : ∀ p ∈ split s, '.' ∉ p := by
  induction s with
  | nil => simp [split]
  | cons c cs ih =>
    cases h : split cs with
    | nil => exact absurd h (split_ne_nil cs)
    | cons p ps =>
      rw [h] at ih
      have hp := ih p (by simp)
      by_cases hc : c = '.'
      · subst hc
        intro q hq
        simp [split, h, splitCons] at hq
        rcases hq with hq | hq
        · subst hq; simp
        · rcases hq with hq | hq
          · subst hq; exact hp
          · exact ih q (by simp [hq])
      · intro q hq
        simp [split, h, splitCons, hc] at hq
        rcases hq with hq | hq
        · subst hq; simp [hp]; exact fun e => hc e.symm
        · exact ih q (by simp [hq])

/-- join (split s) = s -/
theorem join_split (s : List Char) : join (split s) = s := by
  induction s with
  | nil => simp [split, join]
  | cons c cs ih =>
    cases h : split cs with
    | nil => exact absurd h (split_ne_nil cs)
    | cons p ps =>
      rw [h] at ih
      by_cases hc : c = '.'
      · subst hc
        cases ps with
        | nil => simp [split, h, splitCons, join] at ih ⊢; simp [ih]
        | cons q qs => simp [split, h, splitCons, join] at ih ⊢; simp [ih]
      · cases ps with
        | nil => simp [split, h, splitCons, hc, join] at ih ⊢; simp [ih]
        | cons q qs => simp [split, h, splitCons, hc, join] at ih ⊢; simp [ih]

/-- The JWT signature (3rd part), only for tokens of exactly three non-empty
dot-separated parts. Anything else yields `none`. -/
def tokenSignature (token : List Char) : Option (List Char) :=
  match split token with
  | [a, b, c] => if a ≠ [] ∧ b ≠ [] ∧ c ≠ [] then some c else none
  | _ => none

/-- If a string has three dot-free parts a.b.c, `split` yields exactly [a,b,c]. -/
theorem split_dotfree (c : List Char) (h : '.' ∉ c) : split c = [c] := by
  induction c with
  | nil => simp [split]
  | cons x xs ih =>
    have hx : x ≠ '.' := fun e => h (by simp [e])
    have hxs : '.' ∉ xs := fun e => h (by simp [e])
    simp [split, ih hxs, splitCons, hx]

theorem split_append_dot (a rest : List Char) (h : '.' ∉ a) :
    split (a ++ '.' :: rest) = a :: split rest := by
  induction a with
  | nil =>
    cases hr : split rest with
    | nil => exact absurd hr (split_ne_nil rest)
    | cons p ps => simp [split, hr, splitCons]
  | cons x xs ih =>
    have hx : x ≠ '.' := fun e => h (by simp [e])
    have hxs : '.' ∉ xs := fun e => h (by simp [e])
    cases hr : split rest with
    | nil => exact absurd hr (split_ne_nil rest)
    | cons p ps => simp [split, ih hxs, hr, splitCons, hx]

theorem split_three (a b c : List Char) (ha : '.' ∉ a) (hb : '.' ∉ b) (hc : '.' ∉ c) :
    split (a ++ '.' :: (b ++ '.' :: c)) = [a, b, c] := by
  rw [split_append_dot a _ ha, split_append_dot b _ hb, split_dotfree c hc]

/-- Some: the signature is non-empty, dot-free, and the token is a.b.sig with a,b non-empty and dot-free. -/
theorem tokenSignature_some (token r : List Char) (h : tokenSignature token = some r) :
    r.length > 0 ∧ '.' ∉ r ∧
    ∃ a b : List Char, a.length > 0 ∧ b.length > 0 ∧ '.' ∉ a ∧ '.' ∉ b ∧
      token = a ++ '.' :: (b ++ '.' :: r) := by
  unfold tokenSignature at h
  have hnd := split_no_dot token
  have hj := join_split token
  cases hs : split token with
  | nil => simp [hs] at h
  | cons a t1 =>
    cases t1 with
    | nil => simp [hs] at h
    | cons b t2 =>
      cases t2 with
      | nil => simp [hs] at h
      | cons c t3 =>
        cases t3 with
        | cons _ _ => simp [hs] at h
        | nil =>
          simp [hs] at h
          obtain ⟨⟨ha0, hb0, hc0⟩, hcr⟩ := h
          subst hcr
          rw [hs] at hnd hj
          simp [join] at hj
          refine ⟨?_, hnd c (by simp), a, b, ?_, ?_, hnd a (by simp), hnd b (by simp), hj.symm⟩
          · cases c <;> simp_all
          · cases a <;> simp_all
          · cases b <;> simp_all

/-- None: no decomposition token = a.b.c with three non-empty dot-free parts exists. -/
theorem tokenSignature_none (token : List Char) (h : tokenSignature token = none) :
    ¬ ∃ a b c : List Char, a.length > 0 ∧ b.length > 0 ∧ c.length > 0 ∧
      '.' ∉ a ∧ '.' ∉ b ∧ '.' ∉ c ∧ token = a ++ '.' :: (b ++ '.' :: c) := by
  rintro ⟨a, b, c, ha0, hb0, hc0, ha, hb, hc, rfl⟩
  unfold tokenSignature at h
  rw [split_three a b c ha hb hc] at h
  have : a ≠ [] ∧ b ≠ [] ∧ c ≠ [] := by
    refine ⟨?_, ?_, ?_⟩ <;> (intro e; subst e; simp at *)
  simp [this] at h

-- ---- String wrappers (conversion only) ----
def tokenSignatureStr (token : String) : Option String :=
  (tokenSignature token.toList).map String.ofList
def passwordProvidedStr (password : String) : Bool := passwordProvided password.toList
