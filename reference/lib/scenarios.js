/* The prototype's half of the scenario runner — reference/combat.js and
   reference/machinery.js both play their scenarios through this, and the
   port's game/tests/lib/scenarios.gd plays the same ops the same way.

   A scenario is data: {name, random?, world?, ops: [...]}. Every random roll
   is pinned (0.5 unless the scenario says), every tick is exactly 1/60s, and
   each 'snap' records the same fields in the same shape on both sides. */
const { open, sandbox, newGame } = require('./proto');

const KEY = { light: 'Mouse0', heavy: 'Mouse2', jump: 'Space', left: 'KeyA', right: 'KeyD',
              down: 'KeyS', talk: 'KeyE', confirm: 'Enter', map: 'KeyN',
              bond: 'KeyB', party: 'KeyP', summon: 'KeyG', cancel: 'Escape',
              /* the map editor's: the port names them, the prototype read the keys */
              ed_up: 'KeyW', ed_grid_down: 'BracketLeft', ed_grid_up: 'BracketRight', ed_draw: 'Mouse0', ed_erase: 'Mouse2',
              ed_1: 'Digit1', ed_2: 'Digit2', ed_3: 'Digit3', ed_4: 'Digit4',
              ed_5: 'Digit5', ed_6: 'Digit6', ed_7: 'Digit7', ed_8: 'Digit8' };

/* ticks for a wait the prototype's real-time tests wrote in milliseconds */
const ms = n => Math.round(n * 60 / 1000);

/* The prototype's interface as laid out: every visible element under #hud,
   the title and end cards, the editor and the flash, keyed the way the
   port's ui/ records its own — '#id' where the element has one, otherwise
   the parent's key, '>', its first class and an index among siblings of that
   class — with its box, how opaque it really is (its ancestors' opacity
   multiplied in), its own text, colour and font. Taken at 960x540, where the
   stage is not scaled, after the CSS transitions have had time to finish. */
const UI_DUMP = `(() => {
  const stage = document.getElementById('stage');
  const sr = stage.getBoundingClientRect();
  const out = {};
  const r1 = v => Math.round(v * 10) / 10;
  const own = el => Array.from(el.childNodes).filter(n => n.nodeType === 3).map(n => n.textContent).join('').replace(/\\s+/g, ' ').trim();
  const walk = (el, pk, op0) => {
    const counts = {};
    for (const ch of el.children){
      const base = ch.id ? null : (ch.classList[0] || ch.tagName.toLowerCase());
      const n = base ? (counts[base] = (counts[base] || 0) + 1) - 1 : 0;
      const key = ch.id ? '#' + ch.id : pk + '>' + base + (n ? '[' + n + ']' : '');
      const cs = getComputedStyle(ch);
      const op = op0 * parseFloat(cs.opacity);
      const r = ch.getBoundingClientRect();
      if (cs.display === 'none' || cs.visibility === 'hidden' || op < 0.02) continue;
      if (r.width > 0 && r.height > 0) out[key] = {x: r1(r.left - sr.left), y: r1(r.top - sr.top), w: r1(r.width), h: r1(r.height),
        op: Math.round(op * 100) / 100, text: own(ch), color: cs.color, font: cs.fontWeight + ' ' + cs.fontSize + ' ' + cs.fontFamily.split(',')[0].replace(/"/g, ''),
        ls: cs.letterSpacing, bg: cs.backgroundColor, border: cs.borderTopWidth + ' ' + cs.borderTopColor};
      walk(ch, key, op);
    }
  };
  walk(stage, '#stage', 1);
  delete out['#game'];
  return out;
})()`;

async function run(sc){
  const p = await open({ lockstep: true, constRandom: sc.random !== undefined ? sc.random : 0.5,
                         viewport: sc.ui ? { width: 960, height: 540 } : undefined });
  const R = src => p.ev(s => window.__REF.run(s), src);
  /* a story scenario is a new game with the story running: nothing stubbed.
     The prompt is kept as the HTML the beat wrote — the element's innerHTML
     would come back re-serialised (&#8314; as ⁺), and the port keeps the
     beat's own string. */
  if (sc.story) await R(`(() => { const sp = showPrompt; showPrompt = h => { window.__REF.promptRaw = h; sp(h); }; return 0; })()`);
  /* where it starts: a new game (the default for the story), the SANDBOX
     button, or the title card itself — with files on it if the scenario says */
  if (sc.story && sc.start === 'sandbox') await sandbox(p);
  else if (sc.story && sc.start === 'title'){
    if (sc.files) await R(`(localStorage.setItem(SAVE_KEY, ${JSON.stringify(JSON.stringify(sc.files))}), renderProfiles(), 0)`);
  }
  else if (sc.story) await newGame(p, 'REF'); else await sandbox(p);
  /* a clean slate: what the port hasn't got yet (nodes, deposits, NPCs, the
     story's own spawns) is taken out, so the two are fighting the same fight.
     ensureWorld() has to go too — it runs once a second as a safety net and
     puts every node and deposit straight back. The first run without this
     had Vesper's Look At Me crack a deposit, and the bot healing on the
     Ionworks node in the middle of Brine's arena. The story's beats go
     as well: the sandbox sits at beat 41, and a bot dodging onto the Record
     Floor walked into a conversation that froze the fight for 32 seconds. */
  if (!sc.story) await R(`(ensureWorld = () => {}, runBeats = () => {}, enemies = [], respawnQueue.length = 0, npcs = [],
            warns.length = 0, ions = [], drops = [], boss = null, clearHold(),
            zones.length = 0, bolts.length = 0, beams.length = 0, waves = [], clearBuffs(), 0)`);
  /* a combat scenario is a fight and only a fight; a world scenario keeps the
     machinery — nodes, deposits, cutters, terminals — the port now has too */
  if (!sc.world && !sc.story) await R(`(nodes = [], deposits.length = 0, cutters.length = 0, 0)`);
  /* the click that started it left the pointer over the title's button, and
     the editor draws where the pointer is: both start it at the corner */
  if (sc.editor) await R(`(mouse.sx = 0, mouse.sy = 0, 0)`);
  /* from here on, every sound is logged against the scenario's own ticks */
  await R(`(window.__REF.listen(), window.__REF.sounds.length = 0, window.__REF.flashes.length = 0,
            window.__REF.frame = 0, 0)`);
  let ticks = 0;
  const tick = async n => { await p.tick(n); ticks += n; };
  const key = async (a, down) => R(`(window.__REF.keys['${KEY[a]}'] = ${down}, ${down ? `window.__REF.pressed['${KEY[a]}'] = true` : 0}, 0)`);
  const snap = label => R(`(() => {
    const r2 = v => Math.round(v * 100) / 100;
    const st = o => { const q = {}; for (const k in (o||{})) if (o[k] > 0) q[k] = Math.round(o[k] * 1000) / 1000; return q; };
    const r4 = v => typeof v === 'number' ? Math.round(v * 1e4) / 1e4 : v;
    return {label: ${JSON.stringify(label)}, t: ${ticks},
      sounds: window.__REF.sounds.splice(0).map(e => e.map(r4)),
      flashes: window.__REF.flashes.splice(0).map(e => e.map(r4)),
      player: {x: r2(player.x), y: r2(player.y), vx: r2(player.vx), vy: r2(player.vy), hp: r2(player.hp),
               maxhp: player.maxhp, face: player.face, form: player.form, dead: player.dead > 0,
               st: st(player.st), who: party[active]},
      hps: Object.fromEntries(party.map(id => [id, r2(hpPool[id])])),
      lvls: Object.fromEntries(party.map(id => [id, lvlOf(id) + ':' + xpOf(id)])),
      xp: xpTally, kills: killTally, electrons, hplus,
      enemies: enemies.map(e => ({kind: e.kind, x: r2(e.x), y: r2(e.y), hp: r2(e.hp), lvl: e.lvl, st: st(e.st)})),
      boss: boss ? {who: boss.who, hp: r2(boss.hp), state: boss.state, x: r2(boss.x), y: r2(boss.y), dead: !!boss.dead} : null,
      buffs: {dmg: buffs.dmg, def: buffs.def, redirect: buffs.redirect},
      zones: zones.length, bolts: bolts.length, beams: beams.length, warns: warns.filter(w => !w.fired).length,
      drops: drops.length, ions: ions.length,
      ${sc.world ? `world: {carry: player.carry, carryT: r2(player.carryT),
        coils: coils.map(c => [c.charge, r2(c.t)]), doors: doors.map(d => d.open),
        nodes: nodes.map(n => n.lit), checkpoint: [r2(checkpoint.x), r2(checkpoint.y)],
        deposits: deposits.map(d => [d.hp, d.gone > 0]),
        read: terminals.filter(t => t.read).map(t => t.id), explored: explored.size, mapOpen,
        dlg: dlgActive, line: dlgActive && dLine ? dLine[0] + ':' + dChars : null,
        safe: safeSpot ? [r2(safeSpot.x), r2(safeSpot.y)] : null,
        near: nearThing ? nearThing.kind + ':' + (nearThing.ref.id || '') : null,
        cuttersOn: cutters.filter(c => c.on).length},` : ''}
      ${sc.story ? `story: {state, beat, hold: hold ? [hold.x0, hold.x1, hold.why, !!hold.armed] : null,
        prompt: document.getElementById('prompt').classList.contains('on') ? (window.__REF.promptRaw || null) : null,
        toast: document.getElementById('toast').classList.contains('on') ? document.getElementById('toast').textContent : null,
        npcs: npcs.map(n => [n.id, r2(n.x), !!n.talked, !!n.dead, !!n.near]),
        ions: ions.map(i => [r2(i.x), r2(i.y), !!i.got]),
        nodes: nodes.map(n => [n.x, n.y, n.lit]),
        roster: roster.slice(), party: party.slice(), stock: Object.assign({}, stock),
        discovered: Array.from(discovered), pulls: pullCount, forced: forcedPulls.slice(),
        flags: [flareUnlocked, bondUnlocked, summonUnlocked, worksOpen, worksGate, gateClosed, hasMap],
        menus: [summonOpen, partyMenuOpen, bondOpen, bondIndex, gacha ? gacha.phase : null,
                multiResults ? multiResults.map(q => q.sym) : null],
        bossbar: [document.getElementById('bossbar').classList.contains('on'),
                  document.getElementById('bbWho').textContent, document.getElementById('bbSub').textContent,
                  document.getElementById('bbLvl').textContent],
        memory: !!memory, read: terminals.filter(t => t.read).map(t => t.id), terminals: terminals.length,
        dlg: dlgActive, line: dlgActive && dLine ? dLine[0] + ':' + dChars : null,
        swaps: swapCount, moved: Math.round(movedDist), cp: [r2(checkpoint.x), r2(checkpoint.y)]},` : ''}
      ${sc.editor ? `editor: {editing, brush: edBrush, grid, drag: edDrag ? [edDrag.x0, edDrag.y0] : null,
        map: userMap.map(m => [m.t, m.x, m.y, m.w, m.h]), erased: Array.from(eraseKeys),
        solids: allSolids().length, user: userSolids.map(s => [s.x, s.y, s.w, s.h, !!s.oneway, !!s.rock, !!s.works, !!s.crumble]),
        hazards: HAZARDS.filter(h => !erased(h)).length, deposits: deposits.length,
        pos: document.getElementById('edPos').textContent.replace(/\\s+/g, ' '),
        count: document.getElementById('edCount').textContent,
        out: document.getElementById('edOut').classList.contains('on') ? document.getElementById('edOut').value : null,
        stored: JSON.parse(localStorage.getItem(EDIT_KEY) || '[]').length,
        cam: r2(cam), camY: r2(camY)},` : ''}
    };
  })()`);
  const out = [];
  /* prototype/tests/town.js, the playthrough bot, in lockstep: every wait it
     wrote in milliseconds is that many ticks, every poll is one check every
     120ms, and it snapshots the first time it sees each beat */
  const storybot = async o => {
    const shots = [];
    const S = () => R(`({beat, st: state, en: enemies.length, dlg: dlgActive, hplus, gacha: gacha ? gacha.phase : null,
                         form: player.form, a: party[active], p: party.slice(), sm: summonOpen, pm: partyMenuOpen})`);
    const wait = n => tick(ms(n));
    const until = async (src, limit) => { for (let t = 0; t < limit; t += 120){ if (await R(src)) return true; await wait(120); } return false; };
    const click = async () => { await key('light', true); await tick(1); await key('light', false); };
    const pressK = async a => { await key(a, true); await tick(1); await key(a, false); };
    const clearDlg = async () => { await wait(300); for (let i = 0; i < 180; i++){ if (!(await R('dlgActive'))) return; await p.ev(() => __VAL.closeDlg()); await wait(90); } };
    const doPulls = async n => {
      await pressK('summon'); await wait(600);
      for (let i = 0; i < n; i++){
        if ((await S()).hplus < 1) break;
        await p.ev(() => __VAL.pull(1));
        if (!(await until(`gacha && gacha.phase === 'reveal'`, 12000))) break;
        await wait(500); await click(); await wait(700);
      }
      if (await R('summonOpen')){ await pressK('summon'); await wait(400); }
    };
    const bond = async () => { await p.ev(() => __VAL.giveE(30)); await wait(200);
      await pressK('bond'); await wait(420); await pressK('confirm'); await wait(600); };
    const beWho = async who => {
      for (let k = 0; k < 12; k++){
        await R(`(dlgActive && (dq.length = 0, nextLine()), 0)`);
        const q = await S();
        if (q.a === who) return true;
        const i = q.p.indexOf(who); if (i < 0) return false;
        await p.ev(n => __VAL.swap(n), i); await wait(240);
      }
      return false;
    };
    const solveDoor = async (c, who) => { await beWho(who); await p.ev(() => __VAL.tap()); await wait(260);
      await p.ev(id => __VAL.coil(id), c); await wait(460); };
    await p.ev(() => __VAL.god());
    const seen = {};
    let result = 'GAVE UP';
    for (let g = 0; g < 460; g++){
      const s2 = await S();
      if (s2.st === 'end'){ result = 'REACHED END'; break; }
      if (s2.gacha){ await until(`gacha && gacha.phase === 'reveal'`, 14000); await wait(500); await click(); await wait(700); continue; }
      if (s2.dlg){ await clearDlg(); continue; }
      const b = s2.beat;
      if (!seen[b]){ seen[b] = 1; shots.push(await snap('beat ' + b)); }
      if (b === 1){ await p.ev(() => __VAL.moved(999)); await wait(220); }
      else if (b === 2){ await p.ev(() => __VAL.warp(1200)); await wait(420); }
      else if (b === 3 || b === 6){ if (s2.en){ await p.ev(() => __VAL.clear()); await wait(1200); } }
      else if (b === 5){ await p.ev(() => __VAL.warp(2530)); await wait(500); }
      else if (b === 8){ await p.ev(() => __VAL.takeIons()); await wait(400); }
      else if (b === 9){ await doPulls(2); }
      else if (b === 11){ await p.ev(() => __VAL.swap(2)); await wait(350); if (s2.en){ await p.ev(() => __VAL.clear()); await wait(1200); } }
      else if (b === 12){ await p.ev(() => __VAL.warp(3900)); await wait(600); await clearDlg(); await p.ev(() => __VAL.warp(4110)); await wait(600); }
      else if (b === 13){ await bond(); }
      else if (b === 14){ await until(`player.form === 'H'`, 26000); }
      else if (b === 15){ await p.ev(() => __VAL.warp(4780)); await wait(700); }
      else if (b === 16){ await p.ev(() => __VAL.clear()); await wait(2400); }
      else if (b === 17){ await p.ev(() => __VAL.takeIons()); await wait(400); await doPulls(2); }
      else if (b === 18){ await pressK('party'); await wait(800); }
      else if (b === 19){ if (await R('partyMenuOpen')){ await pressK('party'); await wait(400); } await p.ev(() => __VAL.warp(5800)); await wait(700); }
      else if (b === 20){ await p.ev(() => __VAL.warp(6270)); await wait(700); }
      else if (b === 21){ if (s2.en){ await p.ev(() => __VAL.clear()); await wait(1200); } await p.ev(() => __VAL.warp(7040)); await wait(600); }
      else if (b === 22){ await bond(); }
      else if (b === 23){
        await p.ev(() => __VAL.warp(7035)); await wait(250);
        await key('right', true); await wait(380);
        await key('jump', true); await wait(300); await key('jump', false);
        await until(`beat >= 24`, 9000); await wait(500); await key('right', false);
      }
      else if (b === 24){ if (s2.en){ await p.ev(() => __VAL.clear()); await wait(1300); } await p.ev(() => __VAL.warp(7580)); await wait(600); }
      else if (b === 25){
        if (!seen.town){ seen.town = 1; await p.ev(() => __VAL.warp(7700)); await wait(1400); continue; }
        for (const tx of [7760, 8080, 8400]){
          await p.ev(v => __VAL.warp(v - 40), tx); await wait(800);
          await pressK('talk'); await wait(500);
          if (await R('dlgActive')) await clearDlg();
        }
        await p.ev(() => __VAL.warp(8500)); await wait(700);
      }
      else if (b === 28){ await p.ev(() => __VAL.warp(8800)); await wait(700); }
      else if (b === 29){ await p.ev(() => __VAL.warp(9600, -626)); await wait(1200); }
      else if (b === 31){ await p.ev(() => __VAL.warp(6300, -1106)); await wait(900); }
      else if (b === 34){ await p.ev(() => __VAL.warp(6400, -1106)); await wait(800); }
      else if (b === 35){ await solveDoor('c1', 'oxa'); }
      else if (b === 36){ await solveDoor('c2', 'aqua'); }
      else if (b === 37){ await p.ev(() => __VAL.warp(7920, -1106)); await wait(800); }
      else if (b === 38){ await p.ev(() => { __VAL.god(); __VAL.clear(); }); await wait(2200); }
      else if (b === 40){ await solveDoor('c3', 'oxa'); await solveDoor('c4', 'wick'); }
      else if (b === 41){ await p.ev(() => __VAL.warp(8840, -1106)); await wait(600); await p.ev(() => __VAL.readAll()); await wait(500); }
      else if (b === 43){ await p.ev(() => __VAL.warp(9680, -1106)); await wait(1300); }
      else await wait(350);
    }
    shots.push(Object.assign(await snap('end'), {result}));
    return shots;
  };
  const become = async id => {
    await R(`(withActiveKept(() => { party = ${JSON.stringify(id === 'aqua' ? ['aqua','wick'] : ['aqua', id])}; }), partySig = '', 0)`);
    for (let k = 0; k < 20; k++){
      const a = await R('party[active]');
      if (a === id) return;
      await R(`(swapTo(party.indexOf('${id}')), 0)`);
      await tick(20);
    }
    throw new Error('could not become ' + id);
  };
  for (const o of sc.ops){
    switch (o.op){
      case 'become': await become(o.id); break;
      case 'party': await R(`(withActiveKept(() => { party = ${JSON.stringify(o.ids)}; }), partySig = '', 0)`); break;
      case 'lvl': await p.ev(n => __VAL.setLvl(n), o.n); break;
      case 'warp': await p.ev(([x, y]) => __VAL.warp(x, y), [o.x, o.y]); break;
      case 'face': await R(`(player.face = ${o.d}, 0)`); break;
      case 'god': await p.ev(() => __VAL.god()); break;
      case 'mortal': await p.ev(() => __VAL.mortal()); break;
      case 'hurtAll': await p.ev(f => __VAL.hurtAll(f), o.f); break;
      case 'electrons': await R(`(electrons = ${o.n}, 0)`); break;
      case 'readyHeavy': await p.ev(() => __VAL.readyHeavy()); break;
      case 'spawn': await R(`(() => {
          const e = ${o.kind === 'drifter' ? 'makeDrifter' : 'makeRadical'}(${o.x}, ${o.y});
          ${o.frozen ? 'e.frozen = true;' : ''}
          ${o.hp ? `e.hp = e.maxhp = ${o.hp};` : ''}
          ${o.faceAway !== undefined ? `e.face = ${o.faceAway} ? player.face : -player.face;` : ''}
          enemies.push(e); return 0; })()`); break;
      case 'bossDummy': await p.ev(([x, y]) => __VAL.bossDummy(x, y), [o.x, o.y]); break;
      case 'summonBoss': await p.ev(w => __VAL.summonBoss(w), o.who); break;
      case 'aim': await R(`(mouse.sx = ${o.x} - cam, mouse.sy = ${o.y} - camY, 0)`); break;
      case 'press':
        await key(o.action, true); await tick(o.hold || 1); await key(o.action, false); break;
      case 'tick': await tick(o.n); break;
      case 'snap': out.push(await snap(o.label)); break;
      case 'dps': {
        await p.ev(() => { __VAL.god(); __VAL.clear(); __VAL.dropBoss(); __VAL.unhold(); __VAL.zap(); });
        await p.ev(() => { __VAL.bossDummy(4700, 398); __VAL.warp(4668, 420); __VAL.faceRight(); });
        const h0 = await p.ev(() => __VAL.dummyHp);
        let heavies = 0;
        for (let i = 0; i < o.secs * 60; i++){
          await R('(mouse.sx = 4731 - cam, mouse.sy = 429 - camY, 0)');
          const ready = await p.ev(() => __VAL.heavyReady);
          if (ready) heavies++;
          await key(ready ? 'heavy' : 'light', true); await tick(1); await key(ready ? 'heavy' : 'light', false);
          await p.ev(() => { __VAL.faceRight(); __VAL.god(); __VAL.warp(4668, 420); });
        }
        await tick(54);
        const h1 = await p.ev(() => __VAL.dummyHp);
        out.push({label: 'dps', damage: h0 - h1, heavies, dps: Math.round((h0 - h1) / (o.secs + .9) * 100) / 100});
        break;
      }
      case 'bot': {
        /* close to arm's length, swing, and get out of the way of anything
           that isn't idle. One decision every 6 ticks — a tenth of a second,
           about how fast somebody paying attention reacts. */
        let result = 'TIMED OUT';
        const held = {left: false, right: false};
        const hold = async (a) => { for (const k of ['left','right']){ const want = a === k;
          if (held[k] !== want){ held[k] = want; await key(k, want); } } };
        for (let t = 0; t < o.secs * 60; t++){
          const s = await R(`({hp: player.hp, dead: player.dead > 0, g: player.grounded, px: player.x + 11,
                               b: boss ? {dead: !!boss.dead, cx: boss.x + boss.w/2, state: boss.state} : null,
                               warns: warns.filter(w => !w.fired).length,
                               ready: player.cd <= 0 && player.atk <= 0})`);
          if (!s.b || s.b.dead){ result = 'WON'; break; }
          if (s.dead){ result = 'DIED'; break; }
          if (t % 6 === 0){
            const gap = s.b.cx - s.px;
            const windup = s.b.state !== 'idle' || s.warns > 0;
            if (windup){
              if (Math.abs(gap) < 340){ await hold(gap > 0 ? 'left' : 'right'); if (s.g) await key('jump', true); }
              else await hold(null);
            } else if (Math.abs(gap) > 92) await hold(gap > 0 ? 'right' : 'left');
            else if (Math.abs(gap) < 64) await hold(gap > 0 ? 'left' : 'right');
            else { await hold(null); await key(s.ready ? 'heavy' : 'light', true); }
          }
          await tick(1);
          for (const a of ['jump','light','heavy']) await key(a, false);
          if (o.every && (t + 1) % o.every === 0) out.push(await snap('t' + (t + 1)));
        }
        await hold(null);
        out.push(Object.assign(await snap('end'), {result}));
        break;
      }
      /* ── the world's machinery ── */
      case 'interact':
        /* E — which the prototype ALSO reads as "swap to the next one"
           (K.swapNext is Tab, Q or E), so it presses both, as a key would */
        await key('talk', true); await tick(1); await key('talk', false); break;
      case 'advance': await key('confirm', true); await tick(1); await key('confirm', false); break;
      case 'shutDoors': await R(`(doors.forEach(d => { d.open = false; d.flash = 0; }), resetCharge(), 0)`); break;
      case 'die': await p.ev(() => __VAL.die()); break;
      case 'hold': await key(o.action, true); break;
      case 'release': await key(o.action, false); break;
      case 'roadbot': {
        /* walk the High Road east, reading the beams: wait while one that
           crosses the walkway just ahead is lit or humming, walk otherwise */
        let result = 'TIMED OUT', walking = false;
        for (let t = 0; t < o.secs * 60; t++){
          const s = await R(`({px: player.x + 11, dead: player.dead > 0,
            danger: cutters.some(c => (c.on || c.warn) && c.cx > player.x + 11 - 14 && c.cx < player.x + 11 + ${o.look || 60})})`);
          if (s.px >= o.goal){ result = 'ARRIVED'; break; }
          const want = o.blind ? true : !s.danger;
          if (want !== walking){ walking = want; await key('right', want); }
          await tick(1);
          if (o.every && (t + 1) % o.every === 0) out.push(await snap('t' + (t + 1)));
        }
        if (walking) await key('right', false);
        out.push(Object.assign(await snap('end'), {result}));
        break;
      }
      /* ── the story ── */
      case 'skipTo': await p.ev(n => __VAL.skipTo(n), o.n); break;
      case 'closeDlg': await p.ev(() => __VAL.closeDlg()); break;
      case 'unhold': await p.ev(() => __VAL.unhold()); break;
      case 'clear': await p.ev(() => __VAL.clear()); break;
      case 'swap': await p.ev(i => __VAL.swap(i), o.i); break;
      case 'giveE': await p.ev(n => __VAL.giveE(n), o.n); break;
      case 'giveIons': await p.ev(n => __VAL.giveIons(n), o.n); break;
      case 'takeIons': await p.ev(() => __VAL.takeIons()); break;
      case 'moved': await p.ev(n => __VAL.moved(n), o.n); break;
      case 'readAll': await p.ev(() => __VAL.readAll()); break;
      case 'useTap': await p.ev(() => __VAL.tap()); break;
      case 'useCoil': await p.ev(id => __VAL.coil(id), o.id); break;
      case 'unlock': await p.ev(() => __VAL.unlock()); break;
      case 'stockAdd': await p.ev(o2 => __VAL.stockAdd(o2), o.add); break;
      case 'openSummon': await p.ev(() => __VAL.openSummon()); break;
      case 'addParty': await p.ev(ids => __VAL.addParty(ids), o.ids); break;
      /* the menus' own clicks */
      case 'pull': await p.ev(n => __VAL.pull(n), o.n); break;
      case 'bondNav': await R(`(navBond(${o.d}), 0)`); break;
      case 'partyToggle': await R(`(document.querySelector('#partymenu [data-add="${o.id}"]').click(), 0)`); break;
      case 'partyRemove': await R(`(document.querySelector('#partymenu [data-rm="${o.id}"]').click(), 0)`); break;
      case 'partyMove': await R(`(document.querySelector('#partymenu [data-mv="${o.i},${o.d}"]').click(), 0)`); break;
      /* a save file as the prototype wrote it, the clock taken out */
      case 'save': {
        const f = await R(`(saveGame(), (() => { const q = JSON.parse(localStorage.getItem(SAVE_KEY))[profile]; delete q.ts; return q; })())`);
        out.push({label: o.label || 'save', file: f});
        break;
      }
      case 'load': await p.ev(n => __VAL.load(n), o.name || 'REF'); break;
      /* the map editor */
      case 'editor': await R(`(toggleEditor(${o.on === undefined ? 'undefined' : !!o.on}), 0)`); break;
      case 'mouse': await R(`(mouse.sx = ${o.x}, mouse.sy = ${o.y}, 0)`); break;
      case 'mouseWorld': await R(`(mouse.sx = ${o.x} - cam, mouse.sy = ${o.y} - camY, 0)`); break;
      case 'edCopy': await R(`(document.getElementById('edCopy').click(), 0)`); break;
      case 'edClear': await R(`(document.getElementById('edClear').click(), 0)`); break;
      case 'storybot': out.push(...await storybot(o)); break;
      case 'ui': {
        await p.page.waitForTimeout(1300);          // CSS transitions run on the wall clock
        const layout = await R(UI_DUMP);
        if (sc.shots){
          const fs = require('fs'), path = require('path');
          fs.mkdirSync(sc.shots, { recursive: true });
          await p.page.locator('#stage').screenshot({ path: path.join(sc.shots, `${sc.name}--${o.label}.proto.png`) });
        }
        out.push({label: o.label, t: ticks, ui: layout});
        break;
      }
      default: throw new Error('unknown op ' + o.op);
    }
  }
  if (p.errors.length) throw new Error(sc.name + ': ' + p.errors.join('\n'));
  await p.close();
  return out;
}


module.exports = { run };
