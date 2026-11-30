// Micro-benchmark of adapter calls. Usage: node scripts/bench-verified.js [adapterDir] [N]
// Default adapter is this repo's (Lean); pass another worktree's src/verified to compare.
const path = require('path');
const dir = path.resolve(process.argv[2] || path.join(__dirname, '..', 'src', 'verified'));
const N = Number(process.argv[3] || 20000);

const t0 = process.hrtime.bigint();
const v = require(dir);
const user = { id: 2, roles: [{ role: 'diner' }] };
const menu = Array.from({ length: 10 }, (_, i) => ({ id: i + 1, description: `pizza ${i}`, price: 0.0038 + i / 1000 }));
const items = Array.from({ length: 5 }, (_, i) => ({ menuId: i + 1 }));
const rows = Array.from({ length: 11 }, (_, i) => ({ id: i }));
const tok = 'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.dBjftJeZ4CVPmB92K27uhbUJU1p1r_wW1gFWFOEjXk';
const cases = {
  'canUpdateUser': () => v.canUpdateUser(user, 2),
  'clampPage': () => v.clampPage('7'),
  'tokenSignature': () => v.tokenSignature(tok),
  'priceItems(5 items, 10 menu)': () => v.priceItems(items, menu),
  'splitPage(11 rows)': () => v.splitPage(rows, 10),
};
v.clampPage(1); // first call: includes process spawn for the Lean client
const firstMs = Number(process.hrtime.bigint() - t0) / 1e6;
console.log(`load + first call: ${firstMs.toFixed(1)} ms`);
for (const [name, fn] of Object.entries(cases)) {
  for (let i = 0; i < 500; i++) fn(); // warm up
  const s = process.hrtime.bigint();
  for (let i = 0; i < N; i++) fn();
  const us = Number(process.hrtime.bigint() - s) / 1e3 / N;
  console.log(`${name.padEnd(30)} ${us.toFixed(2)} us/call`);
}
process.exit(0);
