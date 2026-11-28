module Paging {
  const MaxLimit: int := 1000
  const MaxPage: int := 1000000

  function Max(a: int, b: int): int { if a > b then a else b }
  function Min(a: int, b: int): int { if a < b then a else b }

  // 0-based page number (getUsers, getFranchises).
  function ClampPage(page: int): (p: int)
    ensures 0 <= p <= MaxPage
    ensures 0 <= page <= MaxPage ==> p == page
  { Min(MaxPage, Max(0, page)) }

  // 1-based page number (getOrders / getOffset).
  function ClampPage1(page: int): (p: int)
    ensures 1 <= p <= MaxPage
    ensures 1 <= page <= MaxPage ==> p == page
  { Min(MaxPage, Max(1, page)) }

  function ClampLimit(limit: int): (l: int)
    ensures 1 <= l <= MaxLimit
    ensures 1 <= limit <= MaxLimit ==> l == limit
  { Min(MaxLimit, Max(1, limit)) }

  // 0-based offset. Never negative.
  function Offset0(page: int, limit: int): (offset: int)
    ensures offset >= 0
    ensures 0 <= page <= MaxPage && 0 <= limit ==> offset == page * limit
  { ClampPage(page) * Max(0, limit) }

  // 1-based offset: fixes getOffset, where page < 1 gave a negative offset.
  function Offset1(page: int, limit: int): (offset: int)
    ensures offset >= 0
    ensures 1 <= page && 0 <= limit ==> offset == (Min(MaxPage, page) - 1) * limit
  { (ClampPage1(page) - 1) * Max(0, limit) }

  // Given the rows fetched with LIMIT limit+1, return the page and `more`.
  function SplitPage<T>(fetched: seq<T>, limit: nat): (r: (seq<T>, bool))
    ensures |r.0| <= limit
    ensures r.1 <==> |fetched| > limit
    ensures r.0 == fetched[..Min(|fetched|, limit)]
  {
    if |fetched| > limit then (fetched[..limit], true) else (fetched, false)
  }
}
