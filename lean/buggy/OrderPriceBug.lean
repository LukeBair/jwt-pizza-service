-- EXPECTED TO FAIL. Models DB.addDinerOrder: price/description stored exactly
-- as the client sent them. The correct spec: they equal the menu's.
import VerifiedCore.Types

structure ClientItem where
  menuId : Int
  description : String
  price : Nat

def storeItem (item : ClientItem) (menu : Int → Option (String × Nat)) : Result ClientItem :=
  if (menu item.menuId).isSome then .success item else .failure "unknown menu item"

theorem storeItem_correct (item r : ClientItem) (menu : Int → Option (String × Nat))
    (h : storeItem item menu = .success r) :
    ∃ d p, menu item.menuId = some (d, p) ∧ r.description = d ∧ r.price = p := by
  unfold storeItem at h
  split at h
  · simp at h
    subst h
    simp_all
  · simp at h
