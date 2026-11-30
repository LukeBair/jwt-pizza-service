// Jest global setup: make sure the Lean verified-core binary exists (build it if not).
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

module.exports = async () => {
  const bin = process.env.LEAN_CORE_BIN || path.join(__dirname, '..', 'lean', '.lake', 'build', 'bin', 'verified_core');
  if (fs.existsSync(bin)) return;
  execFileSync(path.join(__dirname, '..', 'scripts', 'lean-build.sh'), ['--quick'], { stdio: 'inherit' });
};
