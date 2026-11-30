-- EXPECTED TO FAIL. Models DB.getOffset: (currentPage - 1) * listPerPage.
-- With page 0 or negative the offset is negative, which MySQL rejects.

def offset1 (page limit : Int) : Int := (page - 1) * limit

theorem offset1_nonneg (page limit : Int) (hl : 0 ≤ limit) : 0 ≤ offset1 page limit := by
  simp only [offset1]
  omega
