// EXPECTED TO FAIL VERIFICATION.
// Models: src/routes/franchiseRouter.js:97-104 (as of main), `DELETE /api/franchise/:franchiseId`.
// That route has no authenticateToken and no admin check, so the decision is
// effectively "always allowed". The ensures below is the correct rule.
include "../src/Types.dfy"

module DeleteFranchiseBug {
  import opened Types

  predicate CanDeleteFranchise(u: User)
    ensures CanDeleteFranchise(u) <==> Admin in u.roles
  { true }
}
