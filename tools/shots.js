/* SHOTS — does the port LOOK like the prototype? Measured, not eyeballed.

     node tools/shots.js              (npm run shots)
     ONLY=town node tools/shots.js

   Poses both games identically at a list of places — same character, same
   spot, same camera, same animation clock, nothing in flight — draws one
   frame of each, and compares them pixel by pixel. Layers the port hasn't
   reached yet (enemies, NPCs, nodes, deposits, cutters ...) are switched off
   on the prototype's side, so the comparison is of what exists.

   Writes build/shots/: each frame from both games, a side-by-side with a
   difference map under it, and report.json. A Godot window opens briefly:
   the port has to really render to be photographed. */
const fs = require('fs');
const path = require('path');
const { spawnSync } = require('child_process');
const { chromium } = require('playwright');
const { open, sandbox } = require('../reference/lib/proto');

const OUT = path.resolve(__dirname, '..', 'build', 'shots');
const GODOT = process.env.GODOT || 'godot';
const DT = (1000 / 60) / 1000;

/* the places: from game/dev/dev.gd's landmarks, one character each */
const SPOTS = [
  { name: 'cave-start',  x: 180,  y: 434,   who: 'aqua',   camY: 0 },
  { name: 'cave-mid',    x: 2250, y: 432,   who: 'wick',   camY: 0 },
  { name: 'vent',        x: 3300, y: -118,  who: 'lume',   camY: -300 },
  { name: 'boss-cave',   x: 4925, y: 432,   who: 'kohl',   camY: 0 },
  { name: 'road',        x: 6475, y: 432,   who: 'oxa',    camY: 0 },
  { name: 'seam-water',  x: 7020, y: 434,   who: 'aqua',   camY: 0, form: 'water' },
  { name: 'shelf',       x: 7350, y: 202,   who: 'rust',   camY: -100 },
  { name: 'town',        x: 8110, y: 202,   who: 'vesper', camY: -100 },
  { name: 'spine',       x: 9260, y: 202,   who: 'tallow', camY: -200 },
  { name: 'works',       x: 6900, y: -1108, who: 'corri',  camY: -1300 },
  { name: 'sink',        x: 8180, y: -1108, who: 'aurum',  camY: -1300 },
  { name: 'top-gallery', x: 7950, y: -1668, who: 'aqua',   camY: -1880 },
  { name: 'high-road',   x: 7630, y: -898,  who: 'wick',   camY: -1100 },
  { name: 'underside',   x: 4464, y: 872,   who: 'lume',   camY: 600 },
  { name: 'sump',        x: 6000, y: 872,   who: 'kohl',   camY: 600 },
  /* stage 3: the map, and the memory */
  { name: 'map-open', x: 6300, y: -1106, who: 'aqua', camY: -1300, map: true },
  { name: 'memory', x: 4600, y: 434, who: 'aqua', camY: 0, memory: { t: 1.2, alarm: .3 } },
  { name: 'memory-her', x: 4600, y: 434, who: 'aqua', camY: 0, memory: { t: 2.6, alarm: .3 } },
  /* stage 4: people, a lesson's edge, a pull */
  { name: 'kess', x: 6230, y: 434, who: 'aqua', camY: 0, setup: [{e: 'npc', id: 'kess', x: 6330, y: 440, r: 17, decay: 1,
      sym: 'K', color: '#e5b8ff', rim: '#6b4a8a'}] },
  { name: 'firstlight-folk', x: 7740, y: 202, who: 'wick', camY: -100 },
  { name: 'hold-edge', x: 3380, y: 434, who: 'aqua', camY: 0, setup: [{e: 'hold', x0: 2450, x1: 3420, bump: 1, side: 1, baseY: 460}] },
  { name: 'pull-spiral', x: 180, y: 434, who: 'aqua', camY: 0, setup: [{e: 'gacha', charId: 'oxa', t: 0.9, phase: 'spiral', settled: 3}] },
  { name: 'pull-reveal', x: 180, y: 434, who: 'aqua', camY: 0, setup: [{e: 'gacha', sym: 'Au', t: 0.6, phase: 'reveal'}] },
  /* fights: the same things, built field for field on both sides */
  { name: 'fight-cave', x: 4560, y: 434, who: 'wick', camY: 0, setup: [
      { e: 'radical', x: 4700, y: 436, phase: .7, flash: 0, face: -1, st: { burn: 2.2 } },
      { e: 'radical', x: 4800, y: 436, phase: 2.1, flash: .1, face: 1, st: {} },
      { e: 'drifter', x: 4900, y: 330, phase: 1.3, bob: .4, st: { freeze: 1.5, confuse: 3 } },
      { e: 'bolt', x: 4640, y: 447, vx: 520, vy: 0, col: '#5fe0c8', t: .1, ph: 1, r: 14 },
      { e: 'drop', x: 4620, y: 440, ph: .3, age: 1 }, { e: 'drop', x: 4660, y: 452, ph: 2.2, age: 1 },
      { e: 'ion', x: 4980, y: 420, ph: 1.4 } ] },
  { name: 'fight-oxidizer', x: 5000, y: 434, who: 'aqua', camY: 0, setup: [
      { e: 'boss', who: 'ox', x: 5240, y: 398, phase: 1.6, state: 'idle', t: 1, flash: 0, dir: -1 },
      { e: 'warn', x: 4900, y: 360, w: 92, h: 160, t: .6, dur: 1.15, col: '#b45cff' },
      { e: 'zone', x: 5040, y: 388, w: 200, h: 92, col: '#8ffbe0', life: 5, t: 1, arm: 0 },
      { e: 'beam', x: 5011, y: 447, ang: -.2, len: 300, life: .15, col: '#ff9a52' } ] },
  /* the map editor, in the cave — the prototype drew it a camera-height out
     (a deliberate difference), which is nothing where the camera sits at 0 */
  { name: 'editor', x: 1700, y: 434, who: 'wick', camY: 0, setup: [{e: 'editor', brush: 'rock', mouse: [612, 236], drag: null,
      map: [{t: 'rock', x: 1500, y: 300, w: 80, h: 40}, {t: 'oneway', x: 1620, y: 320, w: 100, h: 20},
            {t: 'spike', x: 1760, y: 420, w: 60, h: 40}, {t: 'erase', x: 2170, y: 295, w: 140, h: 18}]}] },
  { name: 'editor-drag', x: 1700, y: 434, who: 'wick', camY: 0, setup: [{e: 'editor', brush: 'crumble', mouse: [742, 318],
      drag: [1880, 240], map: [{t: 'erase', x: 1960, y: 365, w: 150, h: 18}]}] },
  { name: 'fight-brine', x: 8000, y: -1106, who: 'oxa', camY: -1300, setup: [
      { e: 'boss', who: 'brine', x: 8200, y: -1136, phase: .9, state: 'siphon', t: -.2, flash: 0, dir: -1, siphon: 1 },
      { e: 'wave', x: 8080, y: -1093, dir: 1, big: true, life: 1, max: 1.5, h: 250 },
      { e: 'zone', x: 7900, y: -1106, w: 260, h: 30, col: '#ff8a3d', life: 9, t: 1, arm: 1.5, armMax: 3 } ] },
].map(s => ({ face: 1, form: 'H', time: 3.2, phase: 1.1, ...s }))
 .filter(s => !process.env.ONLY || s.name.includes(process.env.ONLY));

const POSE = s => `(() => {
  const s = ${JSON.stringify(s)};
  state = 'title';
  party = [s.who]; active = 0; syncActive();
  player.form = s.form; player.formT = s.form !== 'H' ? 22 : 0;
  player.x = s.x; player.y = s.y; player.vx = 0; player.vy = 0; player.face = s.face;
  player.phase = s.phase; player.wobble = 0; player.sq = 1; player.trail = [];
  player.iframe = 0; player.swapFx = 0; player.climbing = 0; player.grounded = true;
  player.dead = 0; player.flare = null; player.charge = 0; player.dash = null; player.carry = 0;
  parts = []; cam = 0; camY = s.camY; time = s.time - ${DT}; shake = 0; shakeT = 0;
  /* nothing alive or in flight but what the spot builds. The machinery —
     nodes, deposits, cutters, terminals — and the people are the sandbox's
     own on both sides; a person's phase is pinned, since each game rolled
     its own. */
  enemies = []; boss = null; drops = []; ions = []; waves = [];
  warns.length = 0; zones.length = 0; beams.length = 0; bolts.length = 0;
  hold = null; gacha = null; nearThing = null;
  editing = false; edDrag = null; grid = 20; userMap = []; applyUserMap();
  for (const n of npcs){ n.ph = 1.3; n.near = false; }
  mapOpen = !!s.map; memory = s.memory ? Object.assign({}, s.memory) : null;
  for (const o of (s.setup || [])){
    const { e: k, ...f } = o;
    if (k === 'radical' || k === 'drifter'){
      const e = (k === 'radical' ? makeRadical : makeDrifter)(f.x, f.y);
      Object.assign(e, f); enemies.push(e);
    } else if (k === 'boss'){
      const b = f.who === 'brine' ? makeBrine(f.x, f.y) : makeBoss(f.x, f.y);
      Object.assign(b, f); boss = b;
    } else if (k === 'zone') addZone(f);
    else if (k === 'bolt'){ spawnBolt(f.x, f.y, Math.sign(f.vx), 2, f.col, {r: f.r}); Object.assign(bolts[bolts.length - 1], f); }
    else if (k === 'beam') beams.push(Object.assign({t: 0}, f));
    else if (k === 'warn') warns.push(Object.assign({dmg: 10, steal: 0, fired: 0}, f));
    else if (k === 'wave') waves.push(Object.assign({spd: 620, dmg: 5, hit: new Set()}, f));
    else if (k === 'drop') drops.push(Object.assign({vx: 0, vy: 0, got: false}, f));
    else if (k === 'ion') ions.push(Object.assign({got: false}, f));
    else if (k === 'npc'){ addNpc(f); const n = npcs[npcs.length - 1]; n.ph = 1.3; Object.assign(n, f); }
    else if (k === 'hold'){ hold = Object.assign({why: '', bump: 0, side: 1, nag: 0, armed: true, baseY: null}, f); }
    else if (k === 'editor'){
      editing = true; edBrush = f.brush; mouse.sx = f.mouse[0]; mouse.sy = f.mouse[1];
      edDrag = f.drag ? {x0: f.drag[0], y0: f.drag[1]} : null;
      userMap = f.map.map(m => Object.assign({}, m)); applyUserMap();
    }
    else if (k === 'gacha'){
      /* the electrons' paths are written into the spec: each game rolls its own */
      startGacha(f.charId ? pullOfChar(f.charId) : pullOfElement(f.sym), null);
      gacha.es.forEach((e, i) => { e.a0 = i * .7; e.r0 = 420 + (i * 53) % 280; e.delay = .1 + i / gacha.shown * .9 + .025;
                                   e.spin = 2.6 * (i % 2 ? 1 : -1); });
      Object.assign(gacha, {t: f.t, phase: f.phase, settled: f.settled || 0});
    }
  }
  return true;
})()`;

async function prototypeShots(){
  const p = await open({ lockstep: true });
  await sandbox(p);
  for (const s of SPOTS){
    await p.ev(src => window.__REF.run(src), POSE(s));
    await p.tick(1);
    const url = await p.ev(() => document.getElementById('game').toDataURL('image/png'));
    fs.writeFileSync(path.join(OUT, s.name + '.proto.png'), Buffer.from(url.split(',')[1], 'base64'));
  }
  if (p.errors.length) console.log('prototype page errors:', p.errors.join('\n'));
  await p.close();
}

function godotShots(extra = {}){
  const spec = path.join(OUT, 'spec.json');
  fs.writeFileSync(spec, JSON.stringify({ out: OUT, spots: SPOTS, ...extra }, null, 1));
  const r = spawnSync(GODOT, ['--path', path.resolve(__dirname, '..', 'game'), '--', '--shots=' + spec],
                      { encoding: 'utf8', timeout: 120000 });
  const errs = (r.stdout + r.stderr).split('\n').filter(l => /ERROR|SCRIPT ERROR/.test(l));
  if (errs.length) console.log('godot errors:\n' + errs.join('\n'));
  return r.status;
}

/* compare in a browser page: it already decodes PNGs and has canvases.
   By default the prototype's frames against the port's; `a` and `b` name
   other pairs. */
async function compare(a_ = 'proto', b_ = 'godot', labels = ['prototype', 'godot'], tag = ''){
  const b = await chromium.launch();
  const page = await b.newPage();
  const report = [];
  for (const s of SPOTS){
    const a = fs.readFileSync(path.join(OUT, `${s.name}.${a_}.png`)).toString('base64');
    const gp = path.join(OUT, `${s.name}.${b_}.png`);
    if (!fs.existsSync(gp)){ report.push({ name: s.name, missing: true }); continue; }
    const g = fs.readFileSync(gp).toString('base64');
    const r = await page.evaluate(async ([a, g, labels]) => {
      const load = src => new Promise(res => { const i = new Image(); i.onload = () => res(i); i.src = 'data:image/png;base64,' + src; });
      const [ia, ig] = await Promise.all([load(a), load(g)]);
      const W = 960, H = 540;
      const px = img => { const c = document.createElement('canvas'); c.width = W; c.height = H;
        const x = c.getContext('2d'); x.drawImage(img, 0, 0, W, H); return x.getImageData(0, 0, W, H); };
      const da = px(ia), dg = px(ig);
      const out = document.createElement('canvas'); out.width = W * 2; out.height = H * 2;
      const ox = out.getContext('2d');
      ox.fillStyle = '#000'; ox.fillRect(0, 0, W * 2, H * 2);
      ox.drawImage(ia, 0, 0, W, H); ox.drawImage(ig, W, 0, W, H);
      const diff = ox.createImageData(W, H);
      let sum = 0, off = 0, any = 0, max = 0;
      for (let i = 0; i < da.data.length; i += 4){
        const d = Math.max(Math.abs(da.data[i] - dg.data[i]), Math.abs(da.data[i+1] - dg.data[i+1]),
                           Math.abs(da.data[i+2] - dg.data[i+2]));
        sum += d; if (d > 48) off++; if (d > 0) any++; if (d > max) max = d;
        const k = Math.min(255, d * 3);
        diff.data[i] = k; diff.data[i+1] = k * .35; diff.data[i+2] = 255 - k; diff.data[i+3] = 255;
      }
      ox.putImageData(diff, 0, H);
      ox.fillStyle = '#fff'; ox.font = '20px monospace';
      ox.fillText(labels[0], 12, 26); ox.fillText(labels[1], W + 12, 26); ox.fillText('difference', 12, H + 26);
      return { mean: sum / (W * H), off: off / (W * H), any, max, png: out.toDataURL('image/png') };
    }, [a, g, labels]);
    fs.writeFileSync(path.join(OUT, `${s.name}.compare${tag}.png`), Buffer.from(r.png.split(',')[1], 'base64'));
    report.push({ name: s.name, meanDiff: +r.mean.toFixed(2), pixelsOff: +(r.off * 100).toFixed(2),
                  pixelsDiffer: r.any, maxDiff: r.max });
  }
  await b.close();
  return report;
}

/* WIDE=1: the port alone, at phone widths. There's no prototype to compare
   with — it was only ever 960 wide — so the check is that the drawing covers
   the whole wider view: Godot clears to magenta here, and any magenta pixel
   left is a strip some drawing function didn't reach. */
async function wideShots(){
  const page = await (await chromium.launch()).newPage();
  let bad = false;
  for (const width of [1169, 1200]){
    const spec = path.join(OUT, 'spec.json');
    fs.writeFileSync(spec, JSON.stringify({ out: OUT, width, spots: SPOTS }, null, 1));
    const r = spawnSync(GODOT, ['--path', path.resolve(__dirname, '..', 'game'), '--', '--shots=' + spec],
                        { encoding: 'utf8', timeout: 120000 });
    if (r.status !== 0){ console.log('godot exit', r.status); bad = true; }
    for (const s of SPOTS){
      const f = path.join(OUT, `${s.name}.wide${width}.png`);
      if (!fs.existsSync(f)){ console.log(`${s.name} at ${width}: MISSING  FAIL`); bad = true; continue; }
      const res = await page.evaluate(async src => {
        const i = await new Promise(r => { const im = new Image(); im.onload = () => r(im); im.src = 'data:image/png;base64,' + src; });
        const c = document.createElement('canvas'); c.width = i.width; c.height = i.height;
        const x = c.getContext('2d'); x.drawImage(i, 0, 0);
        const d = x.getImageData(0, 0, i.width, i.height).data;
        let magenta = 0;
        for (let k = 0; k < d.length; k += 4) if (d[k] > 240 && d[k+1] < 15 && d[k+2] > 240) magenta++;
        return { w: i.width, h: i.height, magenta };
      }, fs.readFileSync(f).toString('base64'));
      const ok = res.magenta === 0 && res.w === width;
      if (!ok) bad = true;
      console.log(`${s.name.padEnd(15)}${width}x${res.h}   unpainted pixels ${String(res.magenta).padStart(6)}   ${ok ? 'PASS' : 'FAIL'}`);
    }
  }
  await page.context().browser().close();
  process.exit(bad ? 1 : 0);
}

(async () => {
  fs.mkdirSync(OUT, { recursive: true });
  if (process.env.WIDE) return wideShots();
  await prototypeShots();
  const status = godotShots();
  const report = await compare();
  fs.writeFileSync(path.join(OUT, 'report.json'), JSON.stringify(report, null, 1));
  /* What's left after a faithful port is edge antialiasing — the canvas
     smooths edges and this port's polygons don't — which shows as faint
     outlines: well under 1 of 255 on average, a fraction of a percent of
     pixels. A layer drawn in the wrong place or colour blows straight past
     these; the first glow model (too bright) put the Sink at 0.96%. */
  const MAX_MEAN = 1.2, MAX_OFF = 0.4;
  let bad = status !== 0;
  console.log('place          mean diff (0-255)   pixels >48 off');
  for (const r of report){
    const ok = !r.missing && r.meanDiff <= MAX_MEAN && r.pixelsOff <= MAX_OFF;
    if (!ok) bad = true;
    console.log(r.missing ? `${r.name.padEnd(15)}MISSING  FAIL` :
      `${r.name.padEnd(15)}${String(r.meanDiff).padStart(10)}       ${String(r.pixelsOff).padStart(8)}%   ${ok ? 'PASS' : 'FAIL'}`);
  }
  console.log(`limits: mean ≤ ${MAX_MEAN}, pixels off ≤ ${MAX_OFF}% | godot exit ${status} | images in ${path.relative(process.cwd(), OUT)}`);
  if (!process.env.SKIP_KEPT) bad = (await keptMatchesLive()) || bad;
  if (!process.env.SKIP_SHADER) bad = (await shaderMatchesCpu()) || bad;
  process.exit(bad ? 1 : 0);
})();

/* The ground is drawn once and kept, then only moved with the camera
   (game/render/view.gd, View.kept). That must change nothing on screen, so
   the port photographs every place twice more - kept, and drawn fresh every
   frame as it used to be - with the camera a fraction of a pixel off the
   grid, which the poses above never are (they snap to the player), and the
   two must match. */
async function keptMatchesLive(){
  const nudge = 0.37;
  const s1 = godotShots({ keep: true, nudge, suffix: 'kept' });
  const s2 = godotShots({ keep: false, nudge, suffix: 'live' });
  const report = await compare('live', 'kept', ['drawn fresh', 'kept'], '-kept');
  fs.writeFileSync(path.join(OUT, 'report-kept.json'), JSON.stringify(report, null, 1));
  /* measured: 0 at every place. Moving the kept ground by 1px puts 529
     pixels out at the town alone, so any error worth the name blows past this. */
  const MAX_DIFFER = 0;
  let bad = s1 !== 0 || s2 !== 0;
  console.log(`\nkept ground vs drawn fresh, camera ${nudge}px off the grid: pixels that differ at all`);
  for (const r of report){
    const ok = !r.missing && r.pixelsDiffer <= MAX_DIFFER;
    if (!ok) bad = true;
    console.log(r.missing ? `${r.name.padEnd(15)}MISSING  FAIL` :
      `${r.name.padEnd(15)}${String(r.pixelsDiffer).padStart(8)}   (most by ${r.maxDiff} of 255)   ${ok ? 'PASS' : 'FAIL'}`);
  }
  console.log(`limit: ${MAX_DIFFER} pixels`);
  return bad;
}


/* An atom's highlight - a radial gradient between two circles that don't
   share a centre - is worked out per pixel by a shader (Canvas2D's
   TWO_CIRCLE). Atoms are a sliver of any frame, so the comparison with the
   prototype above can't vouch for it: painted solid red, the town still
   passed. So the shader is held to the way it was drawn before, on the CPU -
   the same formula, evaluated at the corners of 4px triangles and blended
   between - which it must match up to that blending. */
async function shaderMatchesCpu(){
  const s1 = godotShots({ shade: true, suffix: 'shaded' });
  const s2 = godotShots({ shade: false, suffix: 'cpu' });
  const report = await compare('cpu', 'shaded', ['on the CPU', 'shader'], '-shader');
  fs.writeFileSync(path.join(OUT, 'report-shader.json'), JSON.stringify(report, null, 1));
  /* measured: at most 21, a few hundred pixels a frame, none off by 48; painted
     solid red, the shader is out by 200 and more */
  const MAX_DIFF = 28;
  let bad = s1 !== 0 || s2 !== 0;
  console.log('\ngradient shader vs the CPU: pixels that differ at all, and by most');
  for (const r of report){
    const ok = !r.missing && r.pixelsOff === 0 && r.maxDiff <= MAX_DIFF;
    if (!ok) bad = true;
    console.log(r.missing ? `${r.name.padEnd(15)}MISSING  FAIL` :
      `${r.name.padEnd(15)}${String(r.pixelsDiffer).padStart(8)}   (most by ${r.maxDiff} of 255)   ${ok ? 'PASS' : 'FAIL'}`);
  }
  console.log(`limit: none off by more than ${MAX_DIFF} of 255`);
  return bad;
}
