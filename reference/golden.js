/* GOLDEN — the numbers the Godot port has to reproduce, measured on the
   frozen prototype.

     node reference/golden.js

   Movement is measured in lockstep (exactly 1/60s a frame, see lib/proto.js),
   which is the rate the port runs at, so these should match the port to the
   pixel. The real-time benches (DPS, XP walk, cutters ...) can't be run in
   lockstep without rewriting them, so reference/runs/ keeps their raw output
   and the parsed numbers here carry a tolerance instead.

   Writes reference/golden.json. */
const fs = require('fs');
const path = require('path');
const { open, sandbox, sourceInfo } = require('./lib/proto');

const round = (v, d = 2) => Math.round(v * 10 ** d) / 10 ** d;

/* ── finding somewhere to stand ──────────────────────────────────────────
   Anywhere with a ceiling, a hazard or a step in it would cap or skew the
   measurement, so the spot is found from the geometry rather than picked. */
function openFloor(geom, hazards, clearance){
  let best = null;
  for (const s of geom){
    if (s.oneway) continue;
    let free = [[s.x, s.x + s.w]];
    const cut = (a, b) => {
      free = free.flatMap(([x0, x1]) => b <= x0 || a >= x1 ? [[x0, x1]]
        : [[x0, Math.max(x0, a)], [Math.min(x1, b), x1]].filter(([p, q]) => q - p > 0));
    };
    for (const t of geom) if (t !== s && t.y < s.y && t.y + t.h > s.y - clearance) cut(t.x, t.x + t.w);
    for (const h of hazards) if (h.y < s.y + 10 && h.y + (h.h || 20) > s.y - clearance) cut(h.x, h.x + (h.w || 40));
    for (const [x0, x1] of free) if (!best || x1 - x0 > best.x1 - best.x0) best = { x0, x1, y: s.y };
  }
  return best;
}

(async () => {
  const p = await open({ lockstep: true });
  const run = src => p.ev(s => window.__REF.run(s), src);
  const key = (k, down) => p.ev(([k, d]) => {
    window.__REF.keys[k] = d;
    if (d) window.__REF.pressed[k] = true; else window.__REF.released[k] = true;
  }, [k, down]);
  const me = async () => {
    const s = await run('({x: player.x, y: player.y, vx: player.vx, vy: player.vy, g: player.grounded, ' +
                        'who: party[active], form: player.form, h: player.h, dlg: dlgActive})');
    if (s.dlg && measuring) throw new Error('a dialogue opened mid-measurement at ' + JSON.stringify(s));
    return s;
  };
  let measuring = false;

  await sandbox(p);
  const geom = await p.ev(() => window.__VAL.geom);
  const hazards = await run('HAZARDS.map(h => ({x: h.x, y: h.y, w: h.w, h: h.h}))');
  const floor = openFloor(geom, hazards, 300);
  if (!floor || floor.x1 - floor.x0 < 600) throw new Error('no open floor long enough: ' + JSON.stringify(floor));
  const MID = Math.round((floor.x0 + floor.x1) / 2);
  console.log('open floor', JSON.stringify(floor), 'probing at x', MID);

  const quiet = () => p.ev(() => { __VAL.unhold(); __VAL.god(); __VAL.clear(); __VAL.zap(); });

  async function become(id){
    await p.ev(id => __VAL.setParty(id === 'aqua' ? ['aqua', 'wick'] : ['aqua', id]), id);
    for (let k = 0; k < 20; k++){
      const s = await p.ev(() => ({ a: __VAL.active, p: __VAL.party }));
      if (s.a === id) return;
      await p.ev(i => __VAL.swap(i), s.p.indexOf(id));
      await p.tick(20);
    }
    throw new Error('could not become ' + id);
  }

  async function settle(x){
    await quiet();
    for (const k of ['Space', 'KeyD', 'KeyA']) await key(k, false);
    await p.ev(([x, y]) => __VAL.warp(x, y), [x, floor.y - 120]);
    /* arriving somewhere can start a conversation, and talking freezes you
       — correctly. Close whatever opens, until a stretch of frames is quiet. */
    for (let i = 0, calm = 0; i < 600 && calm < 30; i++){
      await p.tick(1);
      if (await p.ev(() => __VAL.dlg)){ calm = 0; await p.ev(() => __VAL.closeDlg()); continue; }
      if ((await me()).g) calm++;
    }
    const s = await me();
    if (!s.g || Math.abs(s.vx) > 0.01) throw new Error('did not settle: ' + JSON.stringify(s));
    return s;
  }

  /* one jump. `hold` is how many frames the button stays down; `second` is
     the frame a second press lands on (Wick), counted from the first. */
  async function jump({ hold = 90, second = null } = {}){
    const s0 = await settle(MID);
    measuring = true;
    await run('(peakY = 1e9, 0)');
    await key('Space', true);
    let left = false, f = 0;
    for (; f < 400; f++){
      if (f === hold) await key('Space', false);
      if (second !== null && f === second){ await key('Space', true); }
      await p.tick(1);
      const s = await me();
      if (!s.g) left = true;
      else if (left) break;
    }
    await key('Space', false);
    measuring = false;
    const peak = await run('peakY');
    return { height: round(s0.y - peak), airFrames: f + 1 };
  }

  /* run right from a standstill for a second, then let go */
  async function runProbe(){
    const s0 = await settle(floor.x0 + 40);
    measuring = true;
    await key('KeyD', true);
    let toTop = null, top = 0;
    for (let f = 1; f <= 60; f++){
      await p.tick(1);
      const s = await me();
      if (s.vx > top + 1e-9){ top = s.vx; toTop = f; }
    }
    const s1 = await me();
    await key('KeyD', false);
    let stopF = 0;
    for (; stopF < 120; stopF++){ await p.tick(1); if (Math.abs((await me()).vx) < 1e-9) break; }
    const s2 = await me();
    measuring = false;
    return { topSpeed: round(top), framesToTop: toTop, distance1s: round(s1.x - s0.x),
             stopFrames: stopF + 1, stopDistance: round(s2.x - s1.x) };
  }

  const ids = await run('Object.keys(CHARS)');
  const chars = await run('Object.fromEntries(Object.keys(CHARS).map(k => [k, {airJumps: CHARS[k].airJumps}]))');
  const movement = {};
  for (const id of ids){
    await become(id);
    const full = await jump();
    const tap = await jump({ hold: 1 });
    const m = { fullJump: full.height, fullAirFrames: full.airFrames, tapJump: tap.height, ...(await runProbe()) };
    /* the air jump: sweep when the second press lands and keep the best, so
       the number is the move's real ceiling rather than one guessed timing */
    if (chars[id].airJumps > 0){
      let best = null;
      for (let s = 2; s <= 40; s++){
        const r = await jump({ second: s });
        if (!best || r.height > best.height) best = { height: r.height, atFrame: s };
      }
      m.doubleJump = best.height; m.doubleJumpBestFrame = best.atFrame;
    }
    movement[id] = m;
    console.log(id.padEnd(7), JSON.stringify(m));
  }

  /* water: Aqua bonded. The only thing that climbs. */
  await become('aqua');
  await p.ev(() => { __VAL.unlock(); __VAL.giveE(500); });
  const bonded = await p.ev(() => __VAL.bondNow());
  const form = (await me()).form;
  if (form !== 'H'){
    const full = await jump();
    const tap = await jump({ hold: 1 });
    movement.water = { form, fullJump: full.height, fullAirFrames: full.airFrames, tapJump: tap.height,
                       ...(await runProbe()) };
    console.log('water  ', JSON.stringify(movement.water));
    await p.ev(() => __VAL.unbondNow());
  } else {
    console.log('water   could not bond:', JSON.stringify(bonded));
  }

  /* ── the real-time benches, parsed from reference/runs/ if they're there ── */
  const runsDir = path.join(__dirname, 'runs');
  const txt = n => { try { return fs.readFileSync(path.join(runsDir, n + '.txt'), 'utf8'); } catch (e){ return null; } };
  /* These are real-time runs, so they wobble between runs: the XP walk read
     884 XP in the handoff and 880 here, Oxa's level-8 DPS 8.1 and 7.9. They
     are context, not targets — stage 2 replaces them with lockstep benches run
     against both builds. */
  const benches = {};
  const dps = txt('dps');
  if (dps){
    const table = dps.split('\n').filter(l => l.startsWith('[{')).pop();
    benches.dps = { raw: 'runs/dps.txt', realTime: true,
                    byCharacter: table ? JSON.parse(table) : null };
  }
  const xp = txt('xpwalk');
  if (xp){
    const beatsSeen = [...xp.matchAll(/^beat +(\d+) +x +(-?\d+) +kills +(\d+) +xp +(\d+) +(\{.*\})$/gm)];
    const last = beatsSeen.pop();
    benches.xpwalk = { raw: 'runs/xpwalk.txt', realTime: true, reachedEnd: xp.includes('REACHED END'),
                       atLastBeat: last ? { beat: +last[1], kills: +last[3], xp: +last[4],
                                            levels: JSON.parse(last[5]) } : null,
                       handoffSaid: { xp: 884, kills: 64, endsOnLevel: 6 } };
  }
  for (const n of ['cutters', 'classes', 'balance', 'fight']) if (txt(n)) benches[n] = { raw: `runs/${n}.txt`, realTime: true };

  /* the trap search is static — no timing in it — so it's exact, and the
     port's version must say the same thing about the same geometry */
  const reachOut = require('child_process').spawnSync('node',
    [path.resolve(__dirname, '..', 'prototype', 'tests', 'reach.js')], { encoding: 'utf8' }).stdout;
  fs.writeFileSync(path.join(runsDir, 'reach.txt'), reachOut);
  const num = re => { const m = reachOut.match(re); return m ? +m[1] : null; };
  const reach = {
    surfaces: num(/surfaces: (\d+)/), reachable: num(/reachable: (\d+)/),
    traps: /TRAPS \(you can get in, you cannot get out\): none/.test(reachOut) ? [] : 'see runs/reach.txt',
    areas: Object.fromEntries([...reachOut.matchAll(/^  (.+?) +(\d+) surfaces, (all reachable|UNREACHABLE: .*)$/gm)]
      .map(m => [m[1].trim(), { surfaces: +m[2], allReachable: m[3] === 'all reachable' }])),
    puzzleHolds: reachOut.includes('PASS the puzzle cannot be walked around'),
    unreachable: [...reachOut.matchAll(/^    (-?\d+)\.\.(-?\d+) @ (-?\d+)$/gm)].map(m => [+m[1], +m[2], +m[3]])
  };

  const out = {
    source: sourceInfo(),
    measured: new Date().toISOString().slice(0, 10),
    method: { movement: 'lockstep, 1/60s per frame, seeded RNG', floor },
    tolerance: { movementPx: 0.5, movementFrames: 0 },
    movement,
    reach,
    benches,
    pageErrors: p.errors
  };
  fs.writeFileSync(path.join(__dirname, 'golden.json'), JSON.stringify(out, null, 1) + '\n');
  console.log('wrote golden.json | page errors:', p.errors.length ? p.errors.join('\n') : 'none');
  await p.close();
  process.exit(p.errors.length ? 1 : 0);
})();
