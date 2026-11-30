-- EXPECTED TO FAIL. Models src/routes/franchiseRouter.js DELETE /api/franchise/:franchiseId
-- (as of main): no authenticateToken, no admin check, i.e. always allowed.
import VerifiedCore.Types

def canDeleteFranchise (_u : User) : Bool := true

theorem canDeleteFranchise_iff (u : User) :
    canDeleteFranchise u = true ↔ Role.admin ∈ u.roles := by
  simp [canDeleteFranchise]
