// EXPECTED TO FAIL VERIFICATION.
// Models: src/database/database.js:332-334 (as of main), DB.getOffset:
//   return (currentPage - 1) * [listPerPage];
// With page 0 (or negative) the offset is negative, which MySQL rejects.
// The ensures is the correct rule.
module OffsetBug {
  function Offset1(page: int, limit: int): (offset: int)
    requires limit >= 0
    ensures offset >= 0
  { (page - 1) * limit }
}
