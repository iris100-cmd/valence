/* Opens the frozen prototype in a headless browser with two things added —
   in memory only. The file on disk is the spec for the Godot port and is
   never edited; manifest.json carries its hash so a changed file is caught.

   1. window.__REF, injected inside the game's closure, so it can read the
      tables the dev harness never exposed (CHARS, MOVES, COMPOUNDS ...).
   2. Lockstep. With LOCKSTEP on, the browser's frame loop is never started
      and __REF.tick(n) runs n frames of exactly 1/60s each. Godot will run
      the port at a fixed 60 ticks a second, so this is the only way to get
      reference numbers measured at the rate the port will be held to. In
      real time, dt wobbles with the machine and a jump apex wobbles with it. */
const fs = require('fs');
const os = require('os');
const path = require('path');
const crypto = require('crypto');
const { chromium } = require('playwright');

const GAME = path.resolve(__dirname, '..', '..', 'prototype', 'valence.html');

/* the injection point: the last lines of the closure, after every table and
   function in the game exists */
const HOOK = 'loadUserMap();\nrenderBrushes();';
const LOOP = 'requestAnimationFrame(frame);\n})();';

const INJECT = `
/* ── injected by reference/lib/proto.js — not in the file on disk ── */
window.__REF = (() => {
  function safe(v, seen){
    seen = seen || new WeakSet();
    if (v === undefined || v === null) return null;
    const t = typeof v;
    if (t === 'number') return Number.isFinite(v) ? v : String(v);
    if (t === 'string' || t === 'boolean') return v;
    if (t === 'function') return {$fn: v.name || 'anonymous'};
    if (t !== 'object') return String(v);
    if (typeof Node !== 'undefined' && v instanceof Node) return {$dom: v.id || v.tagName};
    if (seen.has(v)) return {$cycle: true};
    seen.add(v);
    let out;
    if (Array.isArray(v)) out = v.map(x => safe(x, seen));
    else if (v instanceof Set) out = {$set: Array.from(v).map(x => safe(x, seen))};
    else if (v instanceof Map) out = {$map: Array.from(v).map(([k, x]) => [safe(k, seen), safe(x, seen)])};
    else { out = {}; for (const k of Object.keys(v)) out[k] = safe(v[k], seen); }
    seen.delete(v);
    return out;
  }
  return {
    /* direct eval sees the closure, so any top-level name in the game reads */
    read(names){
      const o = {}, missing = [];
      for (const n of names){ try { o[n] = safe(eval(n)); } catch (e){ missing.push(n); } }
      return {values: o, missing};
    },
    run(src){ return safe(eval(src)); },
    keys, pressed, released,
    /* every sound the game makes, once listen() has replaced its synth: the
       tick it came on, then blip(freq, dur, type, vol, slide) or noise(dur, vol)
       with exactly the arguments it was called with. The white flash too,
       which is the same kind of thing — a moment, not a state. */
    frame: 0,
    sounds: [],
    flashes: [],
    listen(){
      const R = window.__REF;
      if (R.listening) return 0;
      R.listening = true;
      blip = (...a) => { if (!muted) R.sounds.push([R.frame, 'blip', ...a]); };
      noise = (...a) => { if (!muted) R.sounds.push([R.frame, 'noise', ...a]); };
      const fs = flashScreen;
      flashScreen = a => { R.flashes.push([R.frame, a]); fs(a); };
      return 0;
    },
    /* Every frame gets the identical dt: the game computes dt as
       (now - last) / 1000, so pinning last to 0 and now to 1000/60 gives
       exactly (1000/60)/1000 every time. A running clock doesn't — the same
       16.67ms rounds differently at different magnitudes, which first made
       two extractions disagree in the 16th digit, then put Wick's landing a
       frame early: at frame 39 his feet are at exactly y 460, and whether
       that counts as touching the floor came down to that last digit.
       game/dev/dev.gd steps the port with the same expression. */
    tick(n){
      for (let i = 0; i < (n || 1); i++){
        window.__REF.frame++;
        if (window.__CLOCK) window.__CLOCK.advance(1000 / 60);
        last = 0; step(1000 / 60);
      }
      return n;
    }
  };
})();
`;

/* In lockstep, setTimeout runs on the game's clock: each tick moves it on
   1/60s and fires whatever is due before the frame runs, exactly as the
   port's Sim.later() does. On the wall clock, a 400ms toast after a pull
   landed wherever the browser happened to be between two evaluate() calls. */
const CLOCK = `
window.__CLOCK = (() => {
  let now = 0, seq = 0; const q = [];
  window.setTimeout = (fn, ms) => { q.push({fn, due: now + (ms || 0), id: ++seq}); return seq; };
  window.clearTimeout = id => { const i = q.findIndex(t => t.id === id); if (i >= 0) q.splice(i, 1); };
  return { advance(ms){
    now += ms;
    const due = q.filter(t => t.due <= now + 1e-6);
    for (const t of due) q.splice(q.indexOf(t), 1);
    for (const t of due) t.fn();
  } };
})();
`;

function patched(lockstep){
  const src = fs.readFileSync(GAME, 'utf8');
  for (const needle of [HOOK, LOOP]){
    const n = src.split(needle).length - 1;
    if (n !== 1) throw new Error(`expected exactly one ${JSON.stringify(needle)} in valence.html, found ${n}`);
  }
  let out = src.replace(HOOK, INJECT + HOOK);
  if (lockstep) out = out.replace(LOOP, '/* lockstep: the loop is driven by __REF.tick */\n})();')
                       .replace('<script>', '<script>' + CLOCK);
  return out;
}

function sourceInfo(){
  const buf = fs.readFileSync(GAME);
  return {
    file: 'prototype/valence.html',
    sha256: crypto.createHash('sha256').update(buf).digest('hex'),
    bytes: buf.length,
    lines: buf.toString('utf8').split('\n').length
  };
}

async function open({ lockstep = true, seed = 1, constRandom = null, viewport = { width: 1280, height: 760 } } = {}){
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'valence-ref-'));
  const file = path.join(dir, 'valence.html');
  fs.writeFileSync(file, patched(lockstep));
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport });
  const errors = [];
  page.on('pageerror', e => errors.push(e.message));
  page.on('console', m => {
    const t = m.text();
    if (m.type() === 'error' && !t.includes('ERR_TUNNEL') && !t.includes('Failed to load resource')) errors.push(t);
  });
  /* a seeded Math.random, so two extractions of the same file agree — or,
     for parity runs, every roll pinned to one value (see reference/combat.js) */
  await page.addInitScript(([s, k]) => {
    if (k !== null){ Math.random = () => k; return; }
    let x = s >>> 0;
    Math.random = () => { x = (x * 1664525 + 1013904223) >>> 0; return x / 4294967296; };
  }, [seed, constRandom]);
  await page.goto('file://' + file);
  await page.waitForFunction(() => window.__REF && window.__VAL);
  const ev = (f, a) => page.evaluate(f, a);
  const tick = n => ev(k => window.__REF.tick(k), n);
  const close = async () => { await browser.close(); fs.rmSync(dir, { recursive: true, force: true }); };
  return { page, ev, tick, errors, close };
}

/* title card → a fresh game, the way a player starts one */
async function newGame(p, name = 'REF'){
  await p.page.fill('#pname', name);
  await p.page.click('#newgame');
  await p.tick(30);
}

/* the sandbox: every character at level 8, all shutters open */
async function sandbox(p){
  await p.page.click('#sandbox');
  await p.tick(30);
}

module.exports = { GAME, open, newGame, sandbox, sourceInfo };
