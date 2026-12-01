# TLA+ model of the order flow

`OrderFlow.tla` models `POST /api/order` (`orderRouter.js` → `DB.addDinerOrder` → pizza factory) with two concurrent requests, 2 items each. `FIXED = FALSE` is the code on `main`. `FIXED = TRUE` is one possible fix: the order and item inserts and the factory call run in one DB transaction that commits only if the factory says OK.

## Run it

Needs Java 11+.

```bash
cd tla
curl -fsSL -o tla2tools.jar https://github.com/tlaplus/tlaplus/releases/latest/download/tla2tools.jar
for c in main-NoPhantomOrders main-NoPartialOrders main-VisibleMeansMade fixed; do
  java -cp tla2tools.jar tlc2.TLC -config $c.cfg -workers auto -cleanup OrderFlow.tla
done
```

## Properties and results

| Property | Meaning | main | fixed |
|---|---|---|---|
| `NoPhantomOrders` | A diner told "500, order failed" does not have that order in their history | **Violated** in 3 states: insert order → factory fails → 500, order still visible | Holds |
| `NoPartialOrders` | Every order another request can see has all its items | **Violated** in 2 states: the order row is visible before any item row is inserted | Holds |
| `VisibleMeansMade` | Every visible order was accepted by the factory | **Violated** in 2 states | Holds |

The fixed model checks 64 distinct states with no errors.

## Confirmed against the real service

`tests/phantomOrder.test.js` replays the `NoPhantomOrders` trace: it mocks the factory to fail, posts an order (500, "Failed to fulfill order at factory"), then reads `GET /api/order`. The order count goes from 0 to 1. The test asserts the bug exists, so it will fail once the bug is fixed.

```bash
npx jest tests/phantomOrder.test.js --coverage=false
```

## Notes

- The Dafny core does not cover this bug. Dafny proved each decision in isolation; this bug is about the order of writes to the database and a network call, across steps.
- The fix that is modelled holds a DB transaction open during an HTTP call to the factory, which is a performance tradeoff. An alternative is an order `status` column (`pending` → `made` / `failed`) that `GET /api/order` filters on. That design could be modelled the same way.
- On the `dafny-verified-core` branch, unknown menu items are rejected before any insert, which removes the `UnknownMenuItem` path. The factory-failure path is unchanged.
