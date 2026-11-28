// EXPECTED TO FAIL VERIFICATION.
// Models: src/database/database.js:336-342 (as of main), DB.getTokenSignature:
//   const parts = token.split('.'); if (parts.length > 2) return parts[2]; return '';
// A malformed token yields '' which loginUser/isLoggedIn use as the auth key,
// so every malformed token collides. The ensures is the correct rule:
// a signature is only produced if it is non-empty and equals the 3rd part.
include "../src/Types.dfy"

module TokenSignatureBug {
  import opened Types

  // `parts` is the result of token.split('.').
  function TokenSignature(parts: seq<string>): (r: Option<string>)
    ensures r.Some? ==> |parts| == 3 && |r.value| > 0 && r.value == parts[2]
  {
    if |parts| > 2 then Some(parts[2]) else Some("")
  }
}
