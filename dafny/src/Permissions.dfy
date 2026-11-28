include "Types.dfy"

// One predicate per authorization rule used by the Express routers.
module Permissions {
  import opened Types

  predicate IsAdmin(u: User) { Admin in u.roles }

  // DELETE /api/franchise/:franchiseId
  predicate CanDeleteFranchise(u: User)
    ensures CanDeleteFranchise(u) <==> Admin in u.roles
  { IsAdmin(u) }

  // PUT /api/user/:userId
  predicate CanUpdateUser(caller: User, targetId: int)
    ensures CanUpdateUser(caller, targetId) <==> (caller.id == targetId || Admin in caller.roles)
  { caller.id == targetId || IsAdmin(caller) }

  // DELETE /api/user/:userId
  predicate CanDeleteUser(caller: User)
    ensures CanDeleteUser(caller) <==> Admin in caller.roles
  { IsAdmin(caller) }

  // GET /api/user
  predicate CanListUsers(caller: User)
    ensures CanListUsers(caller) <==> Admin in caller.roles
  { IsAdmin(caller) }

  // POST /api/franchise
  predicate CanCreateFranchise(caller: User)
    ensures CanCreateFranchise(caller) <==> Admin in caller.roles
  { IsAdmin(caller) }

  // PUT /api/order/menu
  predicate CanAddMenuItem(caller: User)
    ensures CanAddMenuItem(caller) <==> Admin in caller.roles
  { IsAdmin(caller) }

  // POST/DELETE store: the franchise must exist, and the caller must be an
  // admin or one of the franchise's admins.
  predicate CanManageStore(caller: User, franchiseExists: bool, franchiseAdminIds: seq<int>)
    ensures CanManageStore(caller, franchiseExists, franchiseAdminIds) <==>
      (franchiseExists && (Admin in caller.roles || caller.id in franchiseAdminIds))
  { franchiseExists && (IsAdmin(caller) || caller.id in franchiseAdminIds) }

  // GET /api/franchise/:userId returns the list only when this holds.
  predicate CanViewUserFranchises(caller: User, userId: int)
    ensures CanViewUserFranchises(caller, userId) <==> (caller.id == userId || Admin in caller.roles)
  { caller.id == userId || IsAdmin(caller) }
}
