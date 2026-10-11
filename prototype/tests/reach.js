/* Static reachability: pull every solid out of the running game, treat each
   top edge as a standable surface, and work out which surfaces can be got to
   from which. Deterministic, unlike driving the keyboard — it answers the one
   question that matters when you add geometry: is anything orphaned?

   It also answers the harder one: with the shut doors treated as walls, can
   you get from the hall to the record floor WITHOUT opening them? */
const GAME = 'file://' + require('path').resolve(__dirname, '..', 'valence.html');
const { chromium } = require('playwright');

const JUMP = 84;      // Kohl jumps 80, Oxa 86 — anything over 84 is a gate
const REACH = 110;    // how far you can carry a jump sideways, conservatively
const FALL = 190;     // how far you can step off something and still land on it

(async () => {
  const b = await chromium.launch();
  const page = await b.newPage({ viewport: { width: 1280, height: 760 } });
  await page.goto(GAME); await page.waitForTimeout(900);
  const ev=(f,a)=>page.evaluate(f,a), wait=ms=>page.waitForTimeout(ms);
  await page.fill('#pname','REACH'); await page.click('#newgame'); await wait(600);
  await ev(()=>{ __VAL.god(); __VAL.unlock(); __VAL.skipTo(41); __VAL.clear(); });
  await wait(600);
  const S = await ev(()=>__VAL.geom);
  const doorsShut = await ev(()=>__VAL.doorRects ? __VAL.doorRects : []);
  await b.close();

  const surf = S.map((s, i) => ({i, x0:s.x, x1:s.x+s.w, y:s.y, oneway:s.oneway, s}));
  const hgap = (a, b) => (a.x1 < b.x0) ? b.x0 - a.x1 : (b.x1 < a.x0) ? a.x0 - b.x1 : 0;
  function blocked(a, b){
    if (b.oneway) return false;
    if (hgap(a, b) > 0) return false;
    return a.x0 >= b.x0 && a.x1 <= b.x1;
  }
  // a shut door is a wall: you cannot cross its x at any height inside it
  function crossesDoor(a, b){
    const lo = Math.min(a.x1, b.x1), hi = Math.max(a.x0, b.x0);
    for (const d of doorsShut){
      const dx = d.x + d.w/2;
      const spans = (a.x1 <= dx && b.x0 >= dx) || (b.x1 <= dx && a.x0 >= dx);
      if (!spans) continue;
      // the door blocks unless BOTH ends are clear above or below its body
      const ay = a.y, by = b.y;
      if (!(ay < d.y && by < d.y)) return true;
    }
    return false;
  }
  function edge(a, b, withDoors){
    if (a === b) return false;
    if (withDoors && crossesDoor(a, b)) return false;
    const g = hgap(a, b), rise = a.y - b.y;
    if (rise > 0){
      if (rise > JUMP || g > REACH) return false;
      return !blocked(a, b);
    }
    if (-rise > 900) return false;
    return g <= (rise === 0 ? REACH : FALL);
  }

  const start = surf.reduce((best, s) =>
    (s.x0 <= 180 && s.x1 >= 202 && s.y >= 440 && s.y < 480 && (!best || s.y < best.y)) ? s : best, null);
  const seeds = [start].concat(surf.filter(s =>
    (s.y === -600 && s.x0 >= 9500) || (s.y === 230 && s.x0 >= 7100)));

  function flood(withDoors, from){
    const seen = new Set(from.map(s => s.i)), q = from.slice();
    while (q.length){
      const a = q.shift();
      for (const b of surf) if (!seen.has(b.i) && edge(a, b, withDoors)){ seen.add(b.i); q.push(b); }
    }
    return seen;
  }
  const seen = flood(false, seeds);
  const back = new Set(seeds.map(s => s.i)); {
    const q = seeds.slice();
    while (q.length){ const b2 = q.shift();
      for (const a of surf) if (!back.has(a.i) && edge(a, b2, false)){ back.add(a.i); q.push(a); } }
  }
  const traps = surf.filter(s => seen.has(s.i) && !back.has(s.i));

  console.log('surfaces:', surf.length, '| reachable:', seen.size);
  console.log('TRAPS (you can get in, you cannot get out):',
              traps.length ? traps.map(t => t.x0 + '..' + t.x1 + ' @ ' + t.y).join('  ') : 'none');

  const NEW = [
    ['THE VENT',        s => s.x0 >= 3100 && s.x1 <= 3510 && s.y <= 270],
    ['THE FLUE',        s => s.x0 >= 4970 && s.x1 <= 5430 && s.y <= 310],
    ['the sink hole',   s => s.x0 >= 5960 && s.x1 <= 6360 && s.y >= 470 && s.y <= 840],
    ['THE SUMP',        s => s.x0 >= 5500 && s.x1 <= 6530 && s.y >= 850 && s.y <= 1000],
    ['the deep gallery',s => s.x0 >= 3490 && s.x1 <= 5570 && s.y >= 1000 && s.y <= 1130],
    ['the false stair', s => s.x0 >= 5140 && s.x1 <= 5510 && s.y >= 700 && s.y <= 1060],
    ['the pocket',      s => s.y >= 1140 && s.y <= 1400],
    ['the west shaft',  s => s.x0 >= 3570 && s.x1 <= 3800 && s.y >= 480 && s.y <= 1060],
    ['the high road',   s => s.y >= -960 && s.y <= -650 && s.x0 >= 5800 && s.x1 <= 9700],
    ['works: the hall', s => s.y === -1080 || (s.y === -1150 && s.x0 < 9400)],
    ['works: the top',  s => s.y >= -1650 && s.y <= -1140 && s.x0 >= 6200]
  ];
  /* The back walls of the Vent and Flue pockets ("the back of it", 180 and
     200 tall) are walls, not ledges — their top faces are 180px over the
     pocket floor, past anyone's jump, and nobody is meant to stand there.
     Counting them made this script exit 1 at Version 35 while printing
     TRAPS: none and PASS, so `npm test` stopped here and never ran moves
     or levels. The pocket floors themselves are still checked. */
  const WALL_TOPS = new Set(['3460@-270', '5380@-300']);
  let bad = 0;
  for (const [name, f] of NEW){
    const list = surf.filter(s => f(s) && !WALL_TOPS.has(s.x0 + '@' + s.y)), miss = list.filter(s => !seen.has(s.i));
    console.log('  ' + name.padEnd(20) + String(list.length).padStart(3) + ' surfaces, ' +
                (miss.length ? 'UNREACHABLE: ' + miss.map(m => m.x0 + '@' + m.y).join(' ') : 'all reachable'));
    bad += miss.length;
  }

  /* ── the skip check ──────────────────────────────────────────────────
     The hall floor is ONE slab with the shutters standing on it, so a
     surface-level flood walks straight along it through a closed door. To
     model the shutters honestly, cut every surface at every shutter's x
     first; then an edge that crosses one has to be a real jump over it. */
  console.log('\n=== with every shutter SHUT, what can you reach? ===');
  console.log('  shutters at x:', doorsShut.map(d => Math.round(d.x)).join(', '));
  const cuts = doorsShut.map(d => d.x + d.w/2);
  const gsurf = [];
  for (const a of surf){
    let xs = [a.x0, ...cuts.filter(c => c > a.x0 + 1 && c < a.x1 - 1), a.x1];
    for (let k = 0; k < xs.length - 1; k++)
      gsurf.push({i: gsurf.length, x0: xs[k], x1: xs[k+1], y: a.y, oneway: a.oneway, s: a.s});
  }
  function gflood(from){
    const seen2 = new Set(from.map(s => s.i)), q = from.slice();
    while (q.length){
      const a = q.shift();
      for (const b of gsurf) if (!seen2.has(b.i) && edge(a, b, true)){ seen2.add(b.i); q.push(b); }
    }
    return seen2;
  }
  const inHall = gsurf.filter(s => s.y === -1080 && s.x1 <= cuts[0] + 1);
  const gated = gflood(inHall);
  const lastDoor = Math.max(...cuts);
  const pastIt = gsurf.filter(s => gated.has(s.i) && s.x0 >= lastDoor && s.y <= -1000);
  console.log('  hall pieces west of shutter one:', inHall.length,
              '| pieces reached past the last shutter:', pastIt.length);
  for (const t of pastIt.slice(0, 12)) console.log('    BYPASS ' + Math.round(t.x0) + '..' + Math.round(t.x1) + ' @ ' + t.y);
  console.log('  ' + (pastIt.length === 0 ? 'PASS the puzzle cannot be walked around'
                                          : 'FAIL ' + pastIt.length + ' surfaces bypass it'));

  const orphans = surf.filter(s => !seen.has(s.i) && s.y < 1500);
  console.log('\ntotal unreachable surfaces anywhere:', orphans.length);
  for (const o of orphans.slice(0, 20)) console.log('   ', o.x0 + '..' + o.x1 + ' @ ' + o.y);
  process.exit(bad + traps.length + pastIt.length ? 1 : 0);
})();
