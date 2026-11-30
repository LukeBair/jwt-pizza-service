import VerifiedCore.Types

/-! Prices are integers in units of 1e-8 (the DB uses DECIMAL(10,8)); the JS
adapter converts at the boundary. -/

/-- A client-supplied order line. Only `menuId` is trusted; the claimed
description and price are carried along but never used. -/
structure ItemReq where
  menuId : Int
  claimedDescription : String
  claimedPrice : Int
  deriving Lean.FromJson

structure PricedItem where
  menuId : Int
  description : String
  price : Nat
  deriving Lean.ToJson, Lean.FromJson

/-- A menu entry: id, description, price. The adapter guarantees unique ids. -/
structure MenuEntry where
  id : Int
  description : String
  price : Nat
  deriving Lean.FromJson

abbrev Menu := List MenuEntry

def menuFind (menu : Menu) (id : Int) : Option MenuEntry := List.find? (fun e => e.id == id) menu

def menuMem (menu : Menu) (id : Int) : Bool := (menuFind menu id).isSome

def allInMenu (items : List ItemReq) (menu : Menu) : Prop :=
  ∀ i, i ∈ items → (menuMem menu i.menuId) = true

instance (items : List ItemReq) (menu : Menu) : Decidable (allInMenu items menu) := by
  unfold allInMenu; infer_instance

/-- Price and description come from the menu, never from the client. -/
def priceItems : List ItemReq → Menu → Result (List PricedItem)
  | [], _ => .success []
  | i :: rest, menu =>
    match menuFind menu i.menuId with
    | none => .failure "unknown menu item"
    | some m =>
      match priceItems rest menu with
      | .failure msg => .failure msg
      | .success r => .success (⟨i.menuId, m.description, m.price⟩ :: r)

theorem priceItems_failure_iff (items : List ItemReq) (menu : Menu) :
    (priceItems items menu).isFailure = true ↔ ¬ allInMenu items menu := by
  induction items with
  | nil => simp [priceItems, Result.isFailure, allInMenu]
  | cons i rest ih =>
    unfold priceItems
    cases hf : menuFind menu i.menuId with
    | none =>
      have hm : menuMem menu i.menuId = false := by simp [menuMem, hf]
      simp only [Result.isFailure, true_iff]
      intro h; have := h i (by simp); simp_all
    | some m =>
      have hm : menuMem menu i.menuId = true := by simp [menuMem, hf]
      cases hr : priceItems rest menu with
      | failure msg =>
        rw [hr] at ih
        simp only [Result.isFailure, true_iff]
        intro h
        have : allInMenu rest menu := fun x hx => h x (List.mem_cons_of_mem _ hx)
        simp [Result.isFailure] at ih
        exact ih this
      | success r =>
        rw [hr] at ih
        simp only [Result.isFailure, Bool.false_eq_true, false_iff, Classical.not_not]
        simp [Result.isFailure] at ih
        intro x hx
        cases List.mem_cons.mp hx with
        | inl h => subst h; exact hm
        | inr h => exact ih x h

/-- On success: same length, ids preserved, and description/price are exactly the menu's. -/
theorem priceItems_success (items : List ItemReq) (menu : Menu) (r : List PricedItem)
    (h : priceItems items menu = .success r) :
    r.length = items.length ∧
    ∀ k (hk : k < items.length),
      ∃ (hk' : k < r.length) (m : MenuEntry),
        menuFind menu (items[k]).menuId = some m ∧
        (r[k]).menuId = (items[k]).menuId ∧
        (r[k]).description = m.description ∧
        (r[k]).price = m.price := by
  induction items generalizing r with
  | nil =>
    simp [priceItems] at h; subst h; simp
  | cons i rest ih =>
    unfold priceItems at h
    cases hf : menuFind menu i.menuId with
    | none => simp [hf] at h
    | some m =>
      cases hr : priceItems rest menu with
      | failure msg => simp [hf, hr] at h
      | success r' =>
        simp [hf, hr] at h
        subst h
        obtain ⟨hlen, hall⟩ := ih r' hr
        refine ⟨by simp [hlen], ?_⟩
        intro k hk
        cases k with
        | zero => exact ⟨by simp, m, by simpa using hf, rfl, rfl, rfl⟩
        | succ k =>
          have hk2 : k < rest.length := by simpa using hk
          obtain ⟨hk', m', h1, h2, h3, h4⟩ := hall k hk2
          exact ⟨by simpa using hk', m', by simpa using h1, by simpa using h2, by simpa using h3, by simpa using h4⟩

/-- Total of an order = sum of its item prices (executable loop). -/
def totalGo : Nat → List PricedItem → Nat
  | acc, [] => acc
  | acc, i :: rest => totalGo (acc + i.price) rest

def total (items : List PricedItem) : Nat := totalGo 0 items

theorem totalGo_eq (acc : Nat) (items : List PricedItem) :
    totalGo acc items = acc + (items.map (·.price)).sum := by
  induction items generalizing acc with
  | nil => simp [totalGo]
  | cons i rest ih => simp [totalGo, ih]; omega

theorem total_eq_sum (items : List PricedItem) : total items = (items.map (·.price)).sum := by
  simp [total, totalGo_eq]
