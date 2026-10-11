/* The prototype's half of the scenario runner — reference/combat.js and
   reference/machinery.js both play their scenarios through this, and the
   port's game/tests/lib/scenarios.gd plays the same ops the same way.

   A scenario is data: {name, random?, world?, ops: [...]}. Every random roll
   is pinned (0.5 unless the scenario says), every tick is exactly 1/60s, and
   each 'snap' records the same fields in the same shape on both sides. */
const { open, sandbox } = require('./proto');

const KEY = { light: 'Mouse0', heavy: 'Mouse2', jump: 'Space', left: 'KeyA', right: 'KeyD',
              down: 'KeyS', talk: 'KeyE', confirm: 'Enter', map: 'KeyN' };

async function run(sc){
  const p = await open({ lockstep: true, constRandom: sc.random !== undefined ? sc.random : 0.5 });
  await sandbox(p);
  const R = src => p.ev(s => window.__REF.run(s), src);
  /* a clean slate: what the port hasn't got yet (nodes, deposits, NPCs, the
     story's own spawns) is taken out, so the two are fighting the same fight.
     ensureWorld() has to go too — it runs once a second as a safety net and
     puts every node and deposit straight back. The first run without this
     had Vesper's Look At Me crack a deposit, and the bot healing on the
     Ionworks node in the middle of Brine's arena. The story's beats go
     as well: the sandbox sits at beat 41, and a bot dodging onto the Record
     Floor walked into a conversation that froze the fight for 32 seconds. */
  await R(`(ensureWorld = () => {}, runBeats = () => {}, enemies = [], respawnQueue.length = 0, npcs = [],
            warns.length = 0, ions = [], drops = [], boss = null, clearHold(),
            zones.length = 0, bolts.length = 0, beams.length = 0, waves = [], clearBuffs(), 0)`);
  /* a combat scenario is a fight and only a fight; a world scenario keeps the
     machinery — nodes, deposits, cutters, terminals — the port now has too */
  if (!sc.world) await R(`(nodes = [], deposits.length = 0, cutters.length = 0, 0)`);
  let ticks = 0;
  const tick = async n => { await p.tick(n); ticks += n; };
  const key = async (a, down) => R(`(window.__REF.keys['${KEY[a]}'] = ${down}, ${down ? `window.__REF.pressed['${KEY[a]}'] = true` : 0}, 0)`);
  const snap = label => R(`(() => {
    const r2 = v => Math.round(v * 100) / 100;
    const st = o => { const q = {}; for (const k in (o||{})) if (o[k] > 0) q[k] = Math.round(o[k] * 1000) / 1000; return q; };
    return {label: ${JSON.stringify(label)}, t: ${ticks},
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
    };
  })()`);
  const out = [];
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
      default: throw new Error('unknown op ' + o.op);
    }
  }
  if (p.errors.length) throw new Error(sc.name + ': ' + p.errors.join('\n'));
  await p.close();
  return out;
}


module.exports = { run };
