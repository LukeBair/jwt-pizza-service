// Thin, unverified adapter between the Express service and the Dafny-compiled
// core (core.js). It only converts JS values to Dafny values and back; all
// decisions are made by verified code. This file is the trust boundary.
const BigNumber = require('bignumber.js');
const { Types, Permissions, Auth, Paging, Orders, _dafny } = require('./core.js');

const bn = (n) => new BigNumber(n);
const str = (s) => _dafny.Seq.UnicodeFromString(String(s));
const roleOf = { diner: Types.Role.create_Diner, franchisee: Types.Role.create_Franchisee, admin: Types.Role.create_Admin };

// Prices are DECIMAL(10,8) in the DB. The verified core uses integer units of 1e-8.
const PRICE_UNITS = 1e8;
function toUnits(price) {
  const n = Math.round(Number(price) * PRICE_UNITS);
  if (!Number.isSafeInteger(n) || n < 0) throw new RangeError(`invalid price: ${price}`);
  return bn(n);
}
const fromUnits = (units) => units.toNumber() / PRICE_UNITS;

// user: { id, roles: [{ role }] } (the shape of req.user and DB users).
function toUser(user) {
  const roles = ((user && user.roles) || []).map((r) => roleOf[r && r.role]).filter(Boolean).map((create) => create());
  return Types.User.create_User(bn(user ? user.id : NaN), _dafny.Set.fromElements(...roles));
}

// ---- permissions ----
const canDeleteFranchise = (user) => Permissions.__default.CanDeleteFranchise(toUser(user));
const canUpdateUser = (caller, targetId) => Permissions.__default.CanUpdateUser(toUser(caller), bn(targetId));
const canDeleteUser = (caller) => Permissions.__default.CanDeleteUser(toUser(caller));
const canListUsers = (caller) => Permissions.__default.CanListUsers(toUser(caller));
const canCreateFranchise = (caller) => Permissions.__default.CanCreateFranchise(toUser(caller));
const canAddMenuItem = (caller) => Permissions.__default.CanAddMenuItem(toUser(caller));
const canViewUserFranchises = (caller, userId) => Permissions.__default.CanViewUserFranchises(toUser(caller), bn(userId));
// franchise: { admins: [{ id }] } or null/undefined when it does not exist.
function canManageStore(caller, franchise) {
  const adminIds = franchise ? franchise.admins.map((a) => bn(a.id)) : [];
  return Permissions.__default.CanManageStore(toUser(caller), !!franchise, _dafny.Seq.of(...adminIds));
}

// ---- auth ----
const passwordProvided = (password) => typeof password === 'string' && Auth.__default.PasswordProvided(str(password));
const loginAllowed = (password, hashMatches) => Auth.__default.LoginAllowed(passwordProvided(password), !!hashMatches);
// Returns the signature string, or null for a malformed token.
function tokenSignature(token) {
  if (typeof token !== 'string') return null;
  const r = Auth.__default.TokenSignature(str(token));
  return r.is_Some ? r.dtor_value.toVerbatimString(false) : null;
}

// ---- paging ----
// Raw query values are strings/undefined; non-numeric input falls back to dflt.
function toIntOr(raw, dflt) {
  if (raw === undefined || raw === null || raw === '') return dflt;
  const n = Number(raw);
  return Number.isFinite(n) ? Math.trunc(n) : dflt;
}
const clampPage = (raw, dflt = 0) => Paging.__default.ClampPage(bn(toIntOr(raw, dflt))).toNumber();
const clampPage1 = (raw, dflt = 1) => Paging.__default.ClampPage1(bn(toIntOr(raw, dflt))).toNumber();
const clampLimit = (raw, dflt = 10) => Paging.__default.ClampLimit(bn(toIntOr(raw, dflt))).toNumber();
const offset0 = (page, limit) => Paging.__default.Offset0(bn(page), bn(limit)).toNumber();
const offset1 = (page, limit) => Paging.__default.Offset1(bn(page), bn(limit)).toNumber();
// rows: up to limit+1 fetched rows. Returns [pageRows, more].
function splitPage(rows, limit) {
  if (!Number.isInteger(limit) || limit < 0) throw new RangeError(`invalid limit: ${limit}`);
  const r = Paging.__default.SplitPage(_dafny.Seq.of(...rows), bn(limit));
  return [Array.from(r[0]), r[1]];
}

// ---- orders ----
// items: client items (only menuId is used). menuRows: [{ id, description, price }].
// Returns { ok: true, items: [{ menuId, description, price }] } or { ok: false }.
function priceItems(items, menuRows) {
  if (!Array.isArray(items)) return { ok: false };
  let menu = new _dafny.Map();
  for (const row of menuRows) {
    menu = menu.updateUnsafe(bn(row.id), _dafny.Tuple.of(str(row.description ?? ''), toUnits(row.price)));
  }
  // The client's description and price are deliberately dropped (empty/0).
  const reqs = items.map((i) => Orders.ItemReq.create_ItemReq(bn(Number.isInteger(i && i.menuId) ? i.menuId : NaN), str(''), bn(0)));
  const r = Orders.__default.PriceItems(_dafny.Seq.of(...reqs), menu);
  if (!r.is_Success) return { ok: false };
  return {
    ok: true,
    items: Array.from(r.dtor_value).map((p) => ({ menuId: p.dtor_menuId.toNumber(), description: p.dtor_description.toVerbatimString(false), price: fromUnits(p.dtor_price) })),
  };
}
function orderTotal(items) {
  const priced = items.map((i) => Orders.PricedItem.create_PricedItem(bn(i.menuId), str(i.description ?? ''), toUnits(i.price)));
  return fromUnits(Orders.__default.Total(_dafny.Seq.of(...priced)));
}

module.exports = {
  canDeleteFranchise, canUpdateUser, canDeleteUser, canListUsers, canCreateFranchise, canAddMenuItem, canViewUserFranchises, canManageStore,
  passwordProvided, loginAllowed, tokenSignature,
  clampPage, clampPage1, clampLimit, offset0, offset1, splitPage,
  priceItems, orderTotal,
};
