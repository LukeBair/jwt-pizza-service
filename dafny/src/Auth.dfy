include "Types.dfy"

module Auth {
  import opened Types

  predicate PasswordProvided(password: string)
    ensures PasswordProvided(password) <==> |password| > 0
  { |password| > 0 }

  // Login is allowed only when a password was supplied AND it matched the hash.
  function LoginAllowed(passwordProvided: bool, hashMatches: bool): (ok: bool)
    ensures ok ==> passwordProvided && hashMatches
    ensures ok <==> (passwordProvided && hashMatches)
  { passwordProvided && hashMatches }

  // Index of the first '.', or -1.
  function IndexOfDot(s: string): (i: int)
    ensures i >= -1
    ensures i == -1 <==> '.' !in s
    ensures i >= 0 ==> i < |s| && s[i] == '.' && '.' !in s[..i]
  {
    if |s| == 0 then -1
    else if s[0] == '.' then 0
    else
      var r := IndexOfDot(s[1..]);
      assert s[1..][..0] == [];
      if r == -1 then -1 else
        assert s[..r+1] == [s[0]] + s[1..][..r];
        r + 1
  }

  function Split(s: string): (parts: seq<string>)
    ensures |parts| >= 1
    ensures forall p :: p in parts ==> '.' !in p
    ensures Join(parts) == s
    decreases |s|
  {
    var i := IndexOfDot(s);
    if i == -1 then [s]
    else
      assert s == s[..i] + "." + s[i+1..];
      [s[..i]] + Split(s[i+1..])
  }

  function Join(parts: seq<string>): string
    requires |parts| >= 1
  {
    if |parts| == 1 then parts[0] else parts[0] + "." + Join(parts[1..])
  }

  // The JWT signature (3rd part), only for tokens of exactly three non-empty
  // dot-separated parts. Anything else yields None.
  function TokenSignature(token: string): (r: Option<string>)
    ensures r.Some? ==>
      |r.value| > 0 && '.' !in r.value &&
      exists a: string, b: string ::
        |a| > 0 && |b| > 0 && '.' !in a && '.' !in b && token == a + "." + b + "." + r.value
    ensures r.None? ==> !(exists a: string, b: string, c: string ::
        |a| > 0 && |b| > 0 && |c| > 0 && '.' !in a && '.' !in b && '.' !in c &&
        token == a + "." + b + "." + c)
  {
    var parts := Split(token);
    if |parts| == 3 && |parts[0]| > 0 && |parts[1]| > 0 && |parts[2]| > 0 then
      assert Join(parts) == parts[0] + "." + (parts[1] + "." + parts[2]);
      Some(parts[2])
    else
      NoDecomposition(token, parts);
      None
  }

  // If a string has three dot-free non-empty parts a.b.c, Split yields exactly [a,b,c].
  lemma SplitUnique(a: string, b: string, c: string)
    requires '.' !in a && '.' !in b && '.' !in c
    ensures Split(a + "." + b + "." + c) == [a, b, c]
  {
    var s := a + "." + b + "." + c;
    assert IndexOfDot(s) == |a| by {
      var i := IndexOfDot(s);
      assert s[|a|] == '.';
      if i == -1 { assert '.' in s; }
      assert i >= 0;
      assert s[..i] == a || true;
      if i < |a| { assert s[i] == a[i]; assert '.' !in a; }
      if i > |a| { assert '.' in s[..i]; assert s[..i][|a|] == '.'; }
    }
    assert s[..|a|] == a;
    assert s[|a|+1..] == b + "." + c;
    SplitUnique2(b, c);
  }

  lemma SplitUnique2(b: string, c: string)
    requires '.' !in b && '.' !in c
    ensures Split(b + "." + c) == [b, c]
  {
    var s := b + "." + c;
    assert IndexOfDot(s) == |b| by {
      var i := IndexOfDot(s);
      assert s[|b|] == '.';
      if i == -1 { assert '.' in s; }
      assert i >= 0;
      if i < |b| { assert s[i] == b[i]; }
      if i > |b| { assert '.' in s[..i]; assert s[..i][|b|] == '.'; }
    }
    assert s[..|b|] == b;
    assert s[|b|+1..] == c;
    assert Split(c) == [c];
  }

  lemma NoDecomposition(token: string, parts: seq<string>)
    requires parts == Split(token)
    requires !(|parts| == 3 && |parts[0]| > 0 && |parts[1]| > 0 && |parts[2]| > 0)
    ensures !(exists a: string, b: string, c: string ::
        |a| > 0 && |b| > 0 && |c| > 0 && '.' !in a && '.' !in b && '.' !in c &&
        token == a + "." + b + "." + c)
  {
    forall a: string, b: string, c: string
      ensures !(|a| > 0 && |b| > 0 && |c| > 0 && '.' !in a && '.' !in b && '.' !in c &&
                token == a + "." + b + "." + c)
    {
      if |a| > 0 && |b| > 0 && |c| > 0 && '.' !in a && '.' !in b && '.' !in c &&
         token == a + "." + b + "." + c {
        SplitUnique(a, b, c);
      }
    }
  }
}
