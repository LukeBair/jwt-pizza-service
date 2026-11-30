def maxLimit : Int := 1000
def maxPage : Int := 1000000

-- 0-based page number (getUsers, getFranchises).
def clampPage (page : Int) : Int := min maxPage (max 0 page)
theorem clampPage_range (page : Int) : 0 ≤ clampPage page ∧ clampPage page ≤ maxPage := by
  simp only [clampPage, maxPage]; omega
theorem clampPage_id (page : Int) (h : 0 ≤ page ∧ page ≤ maxPage) : clampPage page = page := by
  simp only [clampPage, maxPage] at *; omega

-- 1-based page number (getOrders / getOffset).
def clampPage1 (page : Int) : Int := min maxPage (max 1 page)
theorem clampPage1_range (page : Int) : 1 ≤ clampPage1 page ∧ clampPage1 page ≤ maxPage := by
  simp only [clampPage1, maxPage]; omega
theorem clampPage1_id (page : Int) (h : 1 ≤ page ∧ page ≤ maxPage) : clampPage1 page = page := by
  simp only [clampPage1, maxPage] at *; omega

def clampLimit (limit : Int) : Int := min maxLimit (max 1 limit)
theorem clampLimit_range (limit : Int) : 1 ≤ clampLimit limit ∧ clampLimit limit ≤ maxLimit := by
  simp only [clampLimit, maxLimit]; omega
theorem clampLimit_id (limit : Int) (h : 1 ≤ limit ∧ limit ≤ maxLimit) : clampLimit limit = limit := by
  simp only [clampLimit, maxLimit] at *; omega

-- 0-based offset. Never negative.
def offset0 (page limit : Int) : Int := clampPage page * max 0 limit
theorem offset0_nonneg (page limit : Int) : 0 ≤ offset0 page limit := by
  have h := (clampPage_range page).1
  unfold offset0
  exact Int.mul_nonneg h (by omega)
theorem offset0_exact (page limit : Int) (hp : 0 ≤ page ∧ page ≤ maxPage) (hl : 0 ≤ limit) :
    offset0 page limit = page * limit := by
  unfold offset0
  rw [clampPage_id page hp]
  have : max 0 limit = limit := by omega
  rw [this]

-- 1-based offset: fixes getOffset, where page < 1 gave a negative offset.
def offset1 (page limit : Int) : Int := (clampPage1 page - 1) * max 0 limit
theorem offset1_nonneg (page limit : Int) : 0 ≤ offset1 page limit := by
  have h := (clampPage1_range page).1
  unfold offset1
  exact Int.mul_nonneg (by omega) (by omega)
theorem offset1_exact (page limit : Int) (hp : 1 ≤ page) (hl : 0 ≤ limit) :
    offset1 page limit = (min maxPage page - 1) * limit := by
  unfold offset1
  have h1 : clampPage1 page = min maxPage page := by simp only [clampPage1]; omega
  have h2 : max 0 limit = limit := by omega
  rw [h1, h2]

-- Given the rows fetched with LIMIT limit+1, return the page and `more`.
def splitPage {α : Type} (fetched : List α) (limit : Nat) : List α × Bool :=
  if fetched.length > limit then (fetched.take limit, true) else (fetched, false)
theorem splitPage_length {α : Type} (fetched : List α) (limit : Nat) :
    (splitPage fetched limit).1.length ≤ limit := by
  unfold splitPage; split <;> simp <;> omega
theorem splitPage_more {α : Type} (fetched : List α) (limit : Nat) :
    (splitPage fetched limit).2 = true ↔ fetched.length > limit := by
  unfold splitPage; split <;> simp_all
theorem splitPage_rows {α : Type} (fetched : List α) (limit : Nat) :
    (splitPage fetched limit).1 = fetched.take (min fetched.length limit) := by
  unfold splitPage
  split
  · have : min fetched.length limit = limit := by omega
    simp [this]
  · have : min fetched.length limit = fetched.length := by omega
    simp [this]
