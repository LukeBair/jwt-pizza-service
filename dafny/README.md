# Verified core (Dafny)

Pure decision logic (authorization, login, token parsing, paging, order pricing) lives in Dafny, is proved,
and is compiled to JavaScript. The Express code calls the compiled output through a thin adapter.

## Layout

| Path | Purpose |
| --- | --- |
| `dafny/src/*.dfy` | Verified modules. `Main.dfy` includes them all: `Types`, `Permissions`, `Auth`, `Paging`, `Orders`. |
| `dafny/buggy/*.dfy` | Small models of the old JS behavior, each with the correct `ensures`. Each is expected to FAIL verification. |
| `scripts/dafny-build.sh` | Verifies `dafny/src`, checks every buggy model fails, translates to JS, writes `src/verified/core.js`. |
| `src/verified/core.js` | Generated bundle (Dafny JS runtime + compiled modules). Committed so the service runs without Dafny. Excluded from eslint and coverage. |
| `src/verified/index.js` | Hand-written adapter: JS values to Dafny values and back. |
| `.github/workflows/dafny.yml` | CI: verify, and fail if committed `core.js` differs from a fresh build. |

## Build and verify

Requires Dafny 4.11.0 and .NET 8. Locally the script finds Homebrew's dotnet and z3, or use `DAFNY`, `Z3`,
`DAFNY_RUNTIME`, `DOTNET_ROOT` to override.

```
scripts/dafny-build.sh            # writes src/verified/core.js
scripts/dafny-build.sh --out f.js # write elsewhere (CI uses this to diff)
```

Verify one file by hand: `dafny verify --verify-included-files dafny/src/Main.dfy`. Note that without
`--verify-included-files`, Dafny only checks the file named on the command line, and `Main.dfy` has no proofs of its own.

Runtime dependency: `bignumber.js@9` (the Dafny runtime requires it).

## Trust boundary

Proved (by Dafny, relative to the specs in the `.dfy` files):
- Each permission predicate equals its stated rule (for example `CanDeleteFranchise(u) <==> Admin in u.roles`).
- `LoginAllowed(p, h)` is true only if a password was provided and the hash matched.
- `TokenSignature` returns `Some(s)` only for exactly three non-empty dot-free parts, with `s` the third; otherwise `None`.
  The `None` case is proved too: no a.b.c decomposition exists.
- Paging: clamps are in range; offsets are never negative (including the fixed 1-based offset);
  `SplitPage` returns at most `limit` rows and `more <==> fetched > limit`.
- `PriceItems` fails iff some `menuId` is not in the menu; otherwise every item's price and description equal the menu's.
  `Total` equals the sum of item prices.

Assumed, not proved:
- The adapter (`src/verified/index.js`): conversions, such as role strings to the `Role` set, strings to Dafny sequences,
  prices to integer units (`Math.round(price * 1e8)`, back with `/ 1e8`; the DB uses DECIMAL(10,8)), and JS numbers to BigNumber.
- The Dafny-to-JS compiler and runtime.
- Everything outside the pure core: SQL queries and their results (for example that `hashMatches` really is `bcrypt.compare`,
  that `franchise.admins` is the real admin list), bcrypt, JWT signing and verification, Express, MySQL.
- `getFranchise({id})` returns an object even for an unknown franchise, so the "franchise exists" input to `CanManageStore`
  is always true at today's call sites (unchanged behavior).

## Rule to call-site map

| Proved rule | Call site |
| --- | --- |
| `CanDeleteFranchise` | `src/routes/franchiseRouter.js` DELETE `/:franchiseId` (now also `authenticateToken`) |
| `CanCreateFranchise` | `franchiseRouter.js` POST `/` |
| `CanManageStore` | `franchiseRouter.js` POST `/:franchiseId/store`, DELETE `/:franchiseId/store/:storeId` |
| `CanViewUserFranchises` | `franchiseRouter.js` GET `/:userId` |
| `CanUpdateUser` | `src/routes/userRouter.js` PUT `/:userId` |
| `CanDeleteUser` | `userRouter.js` DELETE `/:userId` |
| `CanListUsers` | `userRouter.js` GET `/` |
| `CanAddMenuItem` | `src/routes/orderRouter.js` PUT `/menu` |
| `PasswordProvided` | `src/routes/authRouter.js` PUT `/` (400 if missing); `DB.getUser` |
| `LoginAllowed` | `src/database/database.js` `getUser` |
| `TokenSignature` | `database.js` `getTokenSignature`, used by `loginUser`, `isLoggedIn`, `logoutUser` |
| `ClampPage`, `ClampLimit`, `Offset0`, `SplitPage` | `database.js` `getUsers`, `getFranchises`; `franchiseRouter.js` GET `/`; `userRouter.js` GET `/` |
| `ClampPage1`, `Offset1` | `database.js` `getOrders`, `getOffset` |
| `PriceItems` | `database.js` `addDinerOrder` |
| `Total` | `orderRouter.js` POST `/` (metrics) |

## Buggy models

| File | Models |
| --- | --- |
| `DeleteFranchiseBug.dfy` | `franchiseRouter.js` DELETE franchise had no auth or admin check |
| `LoginBug.dfy` | `database.js:64`, empty password skipped the bcrypt check |
| `TokenSignatureBug.dfy` | `database.js:336-342`, `''` signature for malformed tokens |
| `OrderPriceBug.dfy` | `database.js` `addDinerOrder`, client price and description stored as sent |
| `OffsetBug.dfy` | `database.js` `getOffset`, negative offset for page < 1 |

## Behavior notes

- A token must have exactly three non-empty parts (previously any token with 3 or more parts used part 3).
- Page is clamped to at most 1,000,000 so offsets stay bounded.
- Unknown `menuId` in an order returns 400 (previously a generic 500).
- Single-field datatypes are erased by the Dafny JS compiler, so `ItemReq` has extra (ignored) fields to keep a real object shape.
