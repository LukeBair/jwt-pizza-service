// EXPECTED TO FAIL VERIFICATION.
// Models: src/database/database.js:64 (as of main), DB.getUser:
//   if (!user || (password && !(await bcrypt.compare(password, user.password)))) throw ...
// An empty or missing password short-circuits the bcrypt check, so login
// succeeds with only an email. The ensures below is the correct rule.
module LoginBug {
  function LoginAllowed(passwordProvided: bool, hashMatches: bool): (ok: bool)
    ensures ok ==> passwordProvided && hashMatches
    ensures ok <==> (passwordProvided && hashMatches)
  { !passwordProvided || hashMatches }
}
