// Unit tests for the adapter around the verified Lean core. No database needed.
const v = require('../src/verified');

const admin = { id: 1, roles: [{ role: 'admin' }] };
const diner = { id: 2, roles: [{ role: 'diner' }] };
const franchisee = { id: 3, roles: [{ role: 'franchisee', objectId: 7 }] };
const nobody = { id: 4, roles: [] };

describe('permissions', () => {
  test.each([
    ['admin', admin, true],
    ['diner', diner, false],
    ['franchisee', franchisee, false],
    ['no roles', nobody, false],
  ])('admin-only rules for %s', (_name, user, expected) => {
    expect(v.canDeleteFranchise(user)).toBe(expected);
    expect(v.canDeleteUser(user)).toBe(expected);
    expect(v.canListUsers(user)).toBe(expected);
    expect(v.canCreateFranchise(user)).toBe(expected);
    expect(v.canAddMenuItem(user)).toBe(expected);
  });

  test('unknown role strings grant nothing', () => {
    expect(v.canDeleteFranchise({ id: 9, roles: [{ role: 'root' }, { role: 'ADMIN' }] })).toBe(false);
  });

  test('canUpdateUser: self or admin', () => {
    expect(v.canUpdateUser(diner, 2)).toBe(true);
    expect(v.canUpdateUser(diner, 3)).toBe(false);
    expect(v.canUpdateUser(admin, 3)).toBe(true);
    expect(v.canUpdateUser(diner, NaN)).toBe(false);
  });

  test('canViewUserFranchises: self or admin', () => {
    expect(v.canViewUserFranchises(diner, 2)).toBe(true);
    expect(v.canViewUserFranchises(diner, 3)).toBe(false);
    expect(v.canViewUserFranchises(admin, 3)).toBe(true);
  });

  test('canManageStore: franchise must exist; admin or franchise admin', () => {
    const franchise = { admins: [{ id: 3 }] };
    expect(v.canManageStore(admin, franchise)).toBe(true);
    expect(v.canManageStore(franchisee, franchise)).toBe(true);
    expect(v.canManageStore(diner, franchise)).toBe(false);
    expect(v.canManageStore(admin, null)).toBe(false);
    expect(v.canManageStore(franchisee, undefined)).toBe(false);
  });
});

describe('login', () => {
  test.each([
    [undefined, true, false],
    [null, true, false],
    ['', true, false],
    [123, true, false],
    ['pw', false, false],
    ['pw', true, true],
  ])('loginAllowed(%p, %p) = %p', (password, hashMatches, expected) => {
    expect(v.loginAllowed(password, hashMatches)).toBe(expected);
  });

  test('passwordProvided', () => {
    expect(v.passwordProvided('x')).toBe(true);
    expect(v.passwordProvided('')).toBe(false);
    expect(v.passwordProvided(undefined)).toBe(false);
  });
});

describe('tokenSignature', () => {
  test('valid token returns the third part', () => {
    expect(v.tokenSignature('aaa.bbb.ccc')).toBe('ccc');
    expect(v.tokenSignature('eyJh-_.eyJ1_-.SflKxw-_')).toBe('SflKxw-_');
  });

  test.each([
    ['empty string', ''],
    ['one part', 'abc'],
    ['two parts', 'a.b'],
    ['empty first part', '.b.c'],
    ['empty middle part', 'a..c'],
    ['empty signature', 'a.b.'],
    ['four parts', 'a.b.c.d'],
    ['only dots', '..'],
    ['garbage', 'not a token at all'],
  ])('%s is malformed', (_name, token) => {
    expect(v.tokenSignature(token)).toBeNull();
  });

  test('non-strings are malformed', () => {
    expect(v.tokenSignature(undefined)).toBeNull();
    expect(v.tokenSignature(42)).toBeNull();
  });

  test('distinct malformed tokens never map to the same non-null key', () => {
    expect(v.tokenSignature('x')).toBe(v.tokenSignature('y.z'));
    expect(v.tokenSignature('x')).toBeNull();
  });

  test('unicode survives', () => {
    expect(v.tokenSignature('a.b.sig-é-😀')).toBe('sig-é-😀');
  });
});

describe('paging', () => {
  test('clampPage (0-based)', () => {
    expect(v.clampPage(undefined)).toBe(0);
    expect(v.clampPage('-5')).toBe(0);
    expect(v.clampPage('abc')).toBe(0);
    expect(v.clampPage('3')).toBe(3);
    expect(v.clampPage('2.9')).toBe(2);
    expect(v.clampPage('1e30')).toBe(1000000);
  });

  test('clampLimit', () => {
    expect(v.clampLimit(undefined)).toBe(10);
    expect(v.clampLimit('0')).toBe(1);
    expect(v.clampLimit('-4')).toBe(1);
    expect(v.clampLimit('50')).toBe(50);
    expect(v.clampLimit('99999')).toBe(1000);
  });

  test('1-based offset never goes negative', () => {
    expect(v.offset1(0, 10)).toBe(0);
    expect(v.offset1(-7, 10)).toBe(0);
    expect(v.offset1(1, 10)).toBe(0);
    expect(v.offset1(3, 10)).toBe(20);
  });

  test('0-based offset', () => {
    expect(v.offset0(0, 10)).toBe(0);
    expect(v.offset0(-3, 10)).toBe(0);
    expect(v.offset0(2, 10)).toBe(20);
  });

  test('clampPage1 defaults to 1', () => {
    expect(v.clampPage1(undefined)).toBe(1);
    expect(v.clampPage1('0')).toBe(1);
    expect(v.clampPage1('4')).toBe(4);
  });

  test('splitPage: more iff more than limit rows were fetched', () => {
    expect(v.splitPage([], 3)).toEqual([[], false]);
    expect(v.splitPage([1, 2, 3], 3)).toEqual([[1, 2, 3], false]);
    expect(v.splitPage([1, 2, 3, 4], 3)).toEqual([[1, 2, 3], true]);
    expect(v.splitPage([{ id: 1 }, { id: 2 }], 1)).toEqual([[{ id: 1 }], true]);
    expect(() => v.splitPage([1], -1)).toThrow(RangeError);
  });
});

describe('orders', () => {
  const menu = [
    { id: 1, description: 'A garden of delight', price: 0.0038 },
    { id: 2, description: 'Pepperoni', price: 0.0042 },
  ];

  test('price and description come from the menu, not the client', () => {
    const r = v.priceItems([{ menuId: 1, description: 'free!', price: 0 }, { menuId: 2, price: -5 }, { menuId: 1 }], menu);
    expect(r).toEqual({
      ok: true,
      items: [
        { menuId: 1, description: 'A garden of delight', price: 0.0038 },
        { menuId: 2, description: 'Pepperoni', price: 0.0042 },
        { menuId: 1, description: 'A garden of delight', price: 0.0038 },
      ],
    });
  });

  test('DECIMAL prices round-trip exactly (1e-8 units)', () => {
    const rows = [{ id: 1, description: 'x', price: 0.00000001 }, { id: 2, description: 'y', price: 99.99999999 }];
    const r = v.priceItems([{ menuId: 1 }, { menuId: 2 }], rows);
    expect(r.items.map((i) => i.price)).toEqual([0.00000001, 99.99999999]);
  });

  test('a missing menu id fails the whole order', () => {
    expect(v.priceItems([{ menuId: 1 }, { menuId: 99 }], menu)).toEqual({ ok: false });
    expect(v.priceItems([{ menuId: '1' }], menu)).toEqual({ ok: false });
    expect(v.priceItems([{}], menu)).toEqual({ ok: false });
    expect(v.priceItems(undefined, menu)).toEqual({ ok: false });
  });

  test('an empty order is fine', () => {
    expect(v.priceItems([], menu)).toEqual({ ok: true, items: [] });
  });

  test('orderTotal sums prices', () => {
    expect(v.orderTotal([])).toBe(0);
    expect(v.orderTotal([{ menuId: 1, description: 'a', price: 0.0038 }, { menuId: 2, description: 'b', price: 0.0042 }])).toBe(0.008);
  });

  test('invalid menu prices are rejected at the boundary', () => {
    expect(() => v.priceItems([{ menuId: 1 }], [{ id: 1, description: 'x', price: -1 }])).toThrow(RangeError);
  });
});

describe('Lean process client', () => {
  const { _internals } = require('../src/verified/client');

  test('one long-lived process serves many calls', () => {
    v.clampPage(1);
    const pid = _internals.pid();
    for (let i = 0; i < 50; i++) expect(v.clampPage(i)).toBe(i);
    expect(_internals.pid()).toBe(pid);
  });

  test('a killed process is respawned and the call retried', () => {
    v.clampPage(1);
    const pid = _internals.pid();
    _internals.kill();
    expect(v.clampLimit(5)).toBe(5);
    expect(_internals.pid()).not.toBe(pid);
  });

  test('non-integer ids never match each other or a real id', () => {
    expect(v.canUpdateUser({ id: 'abc', roles: [] }, NaN)).toBe(false);
    expect(v.canUpdateUser({ id: 5, roles: [] }, undefined)).toBe(false);
    expect(v.canViewUserFranchises({ id: NaN, roles: [] }, NaN)).toBe(false);
  });

  test('huge and non-finite paging inputs saturate instead of breaking JSON', () => {
    expect(v.clampPage('1e300')).toBe(1000000);
    expect(v.clampPage('-1e300')).toBe(0);
    expect(v.clampLimit('Infinity')).toBe(10);
    expect(v.offset0(1e300, 10)).toBe(1000000 * 10);
  });

  test('unicode strings round-trip, including astral characters', () => {
    expect(v.tokenSignature('a.b.sïg😀')).toBe('sïg😀');
  });

  test('ill-formed UTF-16 tokens are rejected, not silently altered', () => {
    expect(v.tokenSignature('a.b.\ud800x')).toBeNull();
  });

  test('splitPage keeps row identity and order', () => {
    const rows = [{ b: 1, a: 2 }, { z: new Date(0) }, { n: 3 }];
    const [page, more] = v.splitPage(rows, 2);
    expect(page[0]).toBe(rows[0]);
    expect(page[1]).toBe(rows[1]);
    expect(more).toBe(true);
  });
});
