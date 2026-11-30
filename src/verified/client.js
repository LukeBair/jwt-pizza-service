// Synchronous client for the long-lived Lean verified-core process.
// Protocol: one JSON object per line, request {id, op, args}, response
// {id, ok, result|error}. The process is spawned once and reused; if it dies it
// is respawned and the call retried once.
//
// Why synchronous: every call site (routes, DB layer) is synchronous. Node cannot
// block on a child's stdio pipes, so the child's stdin/stdout are two named pipes
// (FIFOs) that the parent opens with plain blocking fds (fs.writeSync/readSync).
const fs = require('fs');
const os = require('os');
const path = require('path');
const { spawn, execFileSync } = require('child_process');

const ROOT = path.join(__dirname, '..', '..');
const DEFAULT_BIN = path.join(ROOT, 'lean', '.lake', 'build', 'bin', 'verified_core');

let proc = null; // { child, wfd, rfd, buf }
let nextId = 1;

function binPath() {
  const bin = process.env.LEAN_CORE_BIN || DEFAULT_BIN;
  if (!fs.existsSync(bin)) {
    throw new Error(`Lean verified core not found at ${bin}; run scripts/lean-build.sh`);
  }
  return bin;
}

function start() {
  const bin = binPath();
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'vcore-'));
  const reqPath = path.join(dir, 'req');
  const resPath = path.join(dir, 'res');
  try {
    execFileSync('mkfifo', [reqPath, resPath]);
    // The shell opens the FIFOs (blocking) and execs the binary, so the child gets
    // ordinary blocking stdin/stdout. Open order matches the shell's: req, then res.
    const child = spawn('/bin/sh', ['-c', 'exec "$0" < "$1" > "$2"', bin, reqPath, resPath], {
      stdio: ['ignore', 'ignore', 'inherit'],
    });
    child.unref();
    child.on('error', () => {});
    const wfd = fs.openSync(reqPath, fs.constants.O_WRONLY);
    const rfd = fs.openSync(resPath, fs.constants.O_RDONLY);
    proc = { child, wfd, rfd, buf: Buffer.alloc(0) };
  } finally {
    fs.rmSync(dir, { recursive: true, force: true }); // fds stay valid after unlink
  }
}

function stop() {
  if (!proc) return;
  const p = proc;
  proc = null;
  for (const fd of [p.wfd, p.rfd]) {
    try { fs.closeSync(fd); } catch { /* already closed */ }
  }
  try { p.child.kill('SIGKILL'); } catch { /* already gone */ }
}

class ProcessDied extends Error {}

function roundTrip(line) {
  if (!proc) start();
  try {
    fs.writeSync(proc.wfd, line);
  } catch (e) {
    stop();
    throw new ProcessDied(e.message);
  }
  const chunk = Buffer.alloc(65536);
  for (;;) {
    const nl = proc.buf.indexOf(10);
    if (nl >= 0) {
      const out = proc.buf.subarray(0, nl).toString('utf8');
      proc.buf = proc.buf.subarray(nl + 1);
      return out;
    }
    let n;
    try {
      n = fs.readSync(proc.rfd, chunk, 0, chunk.length, null);
    } catch (e) {
      stop();
      throw new ProcessDied(e.message);
    }
    if (n === 0) { // EOF: the child exited
      stop();
      throw new ProcessDied('verified core exited');
    }
    proc.buf = Buffer.concat([proc.buf, chunk.subarray(0, n)]);
  }
}

// Calls `op` in the Lean process and returns its result, or throws.
function call(op, args) {
  const id = nextId++;
  const line = `${JSON.stringify({ id, op, args })}\n`;
  let text;
  try {
    text = roundTrip(line);
  } catch (e) {
    if (!(e instanceof ProcessDied)) throw e;
    text = roundTrip(line); // respawned: retry once
  }
  const res = JSON.parse(text);
  if (res.id !== id) {
    stop(); // out of sync; drop the process so the next call starts clean
    throw new Error(`verified core response id mismatch: sent ${id}, got ${res.id}`);
  }
  if (!res.ok) throw new Error(`verified core error (${op}): ${res.error}`);
  return res.result;
}

// For tests: child pid, and a way to kill it to exercise respawn.
const _internals = {
  pid: () => (proc ? proc.child.pid : null),
  kill: () => { if (proc) proc.child.kill('SIGKILL'); },
  stop,
};

process.on('exit', stop);

module.exports = { call, _internals };
