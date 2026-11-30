import VerifiedCore.Types

/-! One predicate per authorization rule used by the Express routers. -/

def isAdmin (u : User) : Bool := decide (Role.admin ∈ u.roles)

-- DELETE /api/franchise/:franchiseId
def canDeleteFranchise (u : User) : Bool := isAdmin u
theorem canDeleteFranchise_iff (u : User) :
    canDeleteFranchise u = true ↔ Role.admin ∈ u.roles := by
  simp [canDeleteFranchise, isAdmin]

-- PUT /api/user/:userId
def canUpdateUser (caller : User) (targetId : Int) : Bool :=
  decide (caller.id = targetId) || isAdmin caller
theorem canUpdateUser_iff (caller : User) (targetId : Int) :
    canUpdateUser caller targetId = true ↔ (caller.id = targetId ∨ Role.admin ∈ caller.roles) := by
  simp [canUpdateUser, isAdmin]

-- DELETE /api/user/:userId
def canDeleteUser (caller : User) : Bool := isAdmin caller
theorem canDeleteUser_iff (caller : User) :
    canDeleteUser caller = true ↔ Role.admin ∈ caller.roles := by
  simp [canDeleteUser, isAdmin]

-- GET /api/user
def canListUsers (caller : User) : Bool := isAdmin caller
theorem canListUsers_iff (caller : User) :
    canListUsers caller = true ↔ Role.admin ∈ caller.roles := by
  simp [canListUsers, isAdmin]

-- POST /api/franchise
def canCreateFranchise (caller : User) : Bool := isAdmin caller
theorem canCreateFranchise_iff (caller : User) :
    canCreateFranchise caller = true ↔ Role.admin ∈ caller.roles := by
  simp [canCreateFranchise, isAdmin]

-- PUT /api/order/menu
def canAddMenuItem (caller : User) : Bool := isAdmin caller
theorem canAddMenuItem_iff (caller : User) :
    canAddMenuItem caller = true ↔ Role.admin ∈ caller.roles := by
  simp [canAddMenuItem, isAdmin]

-- POST/DELETE store: the franchise must exist, and the caller must be an
-- admin or one of the franchise's admins.
def canManageStore (caller : User) (franchiseExists : Bool) (franchiseAdminIds : List Int) : Bool :=
  franchiseExists && (isAdmin caller || decide (caller.id ∈ franchiseAdminIds))
theorem canManageStore_iff (caller : User) (franchiseExists : Bool) (franchiseAdminIds : List Int) :
    canManageStore caller franchiseExists franchiseAdminIds = true ↔
      (franchiseExists = true ∧ (Role.admin ∈ caller.roles ∨ caller.id ∈ franchiseAdminIds)) := by
  simp [canManageStore, isAdmin]

-- GET /api/franchise/:userId returns the list only when this holds.
def canViewUserFranchises (caller : User) (userId : Int) : Bool :=
  decide (caller.id = userId) || isAdmin caller
theorem canViewUserFranchises_iff (caller : User) (userId : Int) :
    canViewUserFranchises caller userId = true ↔ (caller.id = userId ∨ Role.admin ∈ caller.roles) := by
  simp [canViewUserFranchises, isAdmin]
