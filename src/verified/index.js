// Thin, unverified adapter between the Express service and the Lean verified
// core (a long-lived side process, see client.js). It only converts JS values to
// JSON and back; all decisions are made by verified Lean code (lean/). This file
// is the trust boundary.
const { call } = require('./client');

// JSON cannot carry NaN/Infinity and Lean ints are exact, so a non-integer id is
// replaced by a sentinel far outside any real id. Distinct sentinels per role keep
// two invalid ids from comparing equal (BigNumber NaN never equalled anything).
const INVALID = { caller: -(2 ** 60), target: -(2 ** 61), admin: -(2 ** 62), menu: -(2 ** 59) };
const SAFE = Number.MAX_SAFE_INTEGER;
const toId = (x, sentinel) => {
  const n = typeof x === 'number' || typeof x === 'string' ? Number(x) : NaN;
  return Number.isSafeInteger(n) ? n : sentinel;
};
const saturate = (n) => Math.max(-SAFE, Math.min(SAFE, n));

// Prices are DECIMAL(10,8) in the DB. The verified core uses integer units of 1e-8.
const PRICE_UNITS = 1e8;
function toUnits(price) {
  const n = Math.round(Number(price) * PRICE_UNITS);
  if (!Number.isSafeInteger(n) || n < 0) throw new RangeError(`invalid price: ${price}`);
  return n;
}
const fromUnits = (units) => units / PRICE_UNITS;

const ROLES = new Set(['diner', 'franchisee', 'admin']);
// user: { id, roles: [{ role }] } (the shape of req.user and DB users).
const toUser = (user, sentinel = INVALID.caller) => ({
  id: toId(user && user.id, sentinel),
  roles: ((user && user.roles) || []).map((r) => r && r.role).filter((r) => ROLES.has(r)),
});

// ---- permissions ----
const canDeleteFranchise = (user) => call('canDeleteFranchise', { user: toUser(user) });
const canUpdateUser = (caller, targetId) => call('canUpdateUser', { caller: toUser(caller), targetId: toId(targetId, INVALID.target) });
const canDeleteUser = (caller) => call('canDeleteUser', { caller: toUser(caller) });
const canListUsers = (caller) => call('canListUsers', { caller: toUser(caller) });
const canCreateFranchise = (caller) => call('canCreateFranchise', { caller: toUser(caller) });
const canAddMenuItem = (caller) => call('canAddMenuItem', { caller: toUser(caller) });
const canViewUserFranchises = (caller, userId) => call('canViewUserFranchises', { caller: toUser(caller), userId: toId(userId, INVALID.target) });
// franchise: { admins: [{ id }] } or null/undefined when it does not exist.
const canManageStore = (caller, franchise) =>
  call('canManageStore', {
    caller: toUser(caller),
    franchiseExists: !!franchise,
    adminIds: franchise ? franchise.admins.map((a) => toId(a.id, INVALID.admin)) : [],
  });

// ---- auth ----
const passwordProvided = (password) => typeof password === 'string' && call('passwordProvided', { password });
const loginAllowed = (password, hashMatches) => call('loginAllowed', { passwordProvided: passwordProvided(password), hashMatches: !!hashMatches });
// Returns the signature string, or null for a malformed token. Ill-formed UTF-16
// (lone surrogates) cannot cross the UTF-8 JSON boundary byte-exactly, so it is rejected.
const tokenSignature = (token) => (typeof token === 'string' && token.isWellFormed() ? call('tokenSignature', { token }) : null);

// ---- paging ----
// Raw query values are strings/undefined; non-numeric input falls back to dflt.
function toIntOr(raw, dflt) {
  if (raw === undefined || raw === null || raw === '') return dflt;
  const n = Number(raw);
  return Number.isFinite(n) ? Math.trunc(n) : dflt;
}
const clampPage = (raw, dflt = 0) => call('clampPage', { page: saturate(toIntOr(raw, dflt)) });
const clampPage1 = (raw, dflt = 1) => call('clampPage1', { page: saturate(toIntOr(raw, dflt)) });
const clampLimit = (raw, dflt = 10) => call('clampLimit', { limit: saturate(toIntOr(raw, dflt)) });
const offset0 = (page, limit) => call('offset0', { page: saturate(page), limit: saturate(limit) });
const offset1 = (page, limit) => call('offset1', { page: saturate(page), limit: saturate(limit) });
// rows: up to limit+1 fetched rows. Returns [pageRows, more]. Only row indices
// cross the process boundary (so rows keep their identity and key order); the
// verified splitPage is generic in the row type.
function splitPage(rows, limit) {
  if (!Number.isInteger(limit) || limit < 0) throw new RangeError(`invalid limit: ${limit}`);
  const r = call('splitPage', { rows: rows.map((_, i) => i), limit });
  return [r.rows.map((i) => rows[i]), r.more];
}

// ---- orders ----
// items: client items (only menuId is used). menuRows: [{ id, description, price }].
// Returns { ok: true, items: [{ menuId, description, price }] } or { ok: false }.
function priceItems(items, menuRows) {
  if (!Array.isArray(items)) return { ok: false };
  const byId = new Map(); // later rows win, like a Dafny map update
  for (const row of menuRows) byId.set(row.id, { id: row.id, description: String(row.description ?? ''), price: toUnits(row.price) });
  // The client's description and price are deliberately dropped (empty/0).
  const reqs = items.map((i) => ({ menuId: i && Number.isInteger(i.menuId) ? i.menuId : INVALID.menu, claimedDescription: '', claimedPrice: 0 }));
  const r = call('priceItems', { items: reqs, menu: [...byId.values()] });
  if (!r.ok) return { ok: false };
  return { ok: true, items: r.items.map((p) => ({ menuId: p.menuId, description: p.description, price: fromUnits(p.price) })) };
}
const orderTotal = (items) =>
  fromUnits(call('orderTotal', { items: items.map((i) => ({ menuId: i.menuId, description: String(i.description ?? ''), price: toUnits(i.price) })) }));

module.exports = {
  canDeleteFranchise, canUpdateUser, canDeleteUser, canListUsers, canCreateFranchise, canAddMenuItem, canViewUserFranchises, canManageStore,
  passwordProvided, loginAllowed, tokenSignature,
  clampPage, clampPage1, clampLimit, offset0, offset1, splitPage,
  priceItems, orderTotal,
};
