------------------------------ MODULE OrderFlow ------------------------------
(***************************************************************************)
(* Model of jwt-pizza's "create order" flow:                               *)
(*   orderRouter.js  POST /api/order   ->  DB.addDinerOrder  ->  factory   *)
(*                                                                         *)
(* FIXED = FALSE models main as written:                                   *)
(*   1. INSERT dinerOrder           (visible to readers right away)        *)
(*   2. for each item: getID(menu) then INSERT orderItem                   *)
(*      getID throws on an unknown menuId -> 500, earlier rows stay        *)
(*   3. POST to the pizza factory; on failure respond 500, rows stay       *)
(*                                                                         *)
(* FIXED = TRUE models one possible fix: steps 1-3 run inside one DB       *)
(* transaction that commits only if the factory succeeds and rolls back   *)
(* otherwise. Uncommitted rows are invisible to other requests.            *)
(*                                                                         *)
(* Several requests run at once, so TLC explores every interleaving.       *)
(* Any other request (e.g. GET /api/order) can read the database at any   *)
(* step, so the invariants are checked against what a reader could see.   *)
(***************************************************************************)
EXTENDS Naturals, FiniteSets

CONSTANTS Requests,   \* concurrent POST /api/order calls, e.g. {r1, r2}
          NumItems,   \* pizzas per order
          FIXED       \* FALSE = main, TRUE = transactional fix

Items == 1..NumItems

VARIABLES
  pc,        \* pc[r]: where request r is in the handler
  next,      \* next[r]: index of the next item to insert
  orderRow,  \* set of requests whose dinerOrder row exists (committed or not)
  itemRows,  \* itemRows[r]: item indexes inserted for r's order
  committed, \* orders other requests can see (FIXED only; main = orderRow)
  result     \* HTTP outcome sent to the diner

vars == <<pc, next, orderRow, itemRows, committed, result>>

\* What any other request reading the database would see.
Visible == IF FIXED THEN committed ELSE orderRow

TypeOK ==
  /\ pc \in [Requests -> {"start", "items", "factory", "done"}]
  /\ next \in [Requests -> 1..(NumItems + 1)]
  /\ orderRow \subseteq Requests
  /\ committed \subseteq Requests
  /\ itemRows \in [Requests -> SUBSET Items]
  /\ result \in [Requests -> {"none", "200", "500"}]

Init ==
  /\ pc = [r \in Requests |-> "start"]
  /\ next = [r \in Requests |-> 1]
  /\ orderRow = {}
  /\ itemRows = [r \in Requests |-> {}]
  /\ committed = {}
  /\ result = [r \in Requests |-> "none"]

\* Undo everything for r (only the fix does this: ROLLBACK).
Rollback(r) ==
  /\ orderRow' = orderRow \ {r}
  /\ itemRows' = [itemRows EXCEPT ![r] = {}]

\* Fail with a 500. Main leaves its rows behind; the fix rolls back.
Fail500(r) ==
  /\ pc' = [pc EXCEPT ![r] = "done"]
  /\ result' = [result EXCEPT ![r] = "500"]
  /\ IF FIXED THEN Rollback(r) ELSE UNCHANGED <<orderRow, itemRows>>
  /\ UNCHANGED <<next, committed>>

\* INSERT INTO dinerOrder ...
InsertOrder(r) ==
  /\ pc[r] = "start"
  /\ orderRow' = orderRow \cup {r}
  /\ pc' = [pc EXCEPT ![r] = "items"]
  /\ UNCHANGED <<next, itemRows, committed, result>>

\* getID(menuId) succeeds, then INSERT INTO orderItem ...
InsertItem(r) ==
  /\ pc[r] = "items"
  /\ next[r] <= NumItems
  /\ itemRows' = [itemRows EXCEPT ![r] = @ \cup {next[r]}]
  /\ next' = [next EXCEPT ![r] = @ + 1]
  /\ pc' = [pc EXCEPT ![r] = IF next[r] = NumItems THEN "factory" ELSE "items"]
  /\ UNCHANGED <<orderRow, committed, result>>

\* getID(menuId) throws: the client sent a menuId that does not exist.
UnknownMenuItem(r) ==
  /\ pc[r] = "items"
  /\ next[r] <= NumItems
  /\ Fail500(r)

\* Factory answers OK: respond 200 (the fix commits here).
FactoryOk(r) ==
  /\ pc[r] = "factory"
  /\ pc' = [pc EXCEPT ![r] = "done"]
  /\ result' = [result EXCEPT ![r] = "200"]
  /\ committed' = IF FIXED THEN committed \cup {r} ELSE committed
  /\ UNCHANGED <<next, orderRow, itemRows>>

\* Factory answers non-OK, or fetch/r.json() throws: respond 500.
FactoryFails(r) ==
  /\ pc[r] = "factory"
  /\ Fail500(r)

Next ==
  \/ \E r \in Requests :
       \/ InsertOrder(r) \/ InsertItem(r) \/ UnknownMenuItem(r)
       \/ FactoryOk(r) \/ FactoryFails(r)
  \/ (\A r \in Requests : pc[r] = "done") /\ UNCHANGED vars  \* all finished

Spec == Init /\ [][Next]_vars

-----------------------------------------------------------------------------
(* Properties *)

\* A diner who was told the order failed must not have that order in
\* their order history (GET /api/order). Otherwise they see an order
\* that was never made.
NoPhantomOrders ==
  \A r \in Requests : (pc[r] = "done" /\ result[r] = "500") => r \notin Visible

\* Every order a reader can see has all of its items. Otherwise
\* GET /api/order (or the franchise revenue total) shows a half-written
\* order with the wrong total.
NoPartialOrders ==
  \A r \in Visible : itemRows[r] = Items

\* Every order a reader can see was actually sent to the factory and
\* accepted by it.
VisibleMeansMade ==
  \A r \in Visible : result[r] = "200"
=============================================================================
