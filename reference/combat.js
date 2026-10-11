/* COMBAT — the fights, measured on the frozen prototype, so the port can be
   held to them.

     node reference/combat.js        (part of npm run reference)

   Combat is full of chance — Wick's 30% confuse, a radical's hop, which move
   a boss picks next. Two games only roll the same numbers if they draw them
   in the same order, and they don't. So every roll is pinned to 0.5 on BOTH
   sides (Math.random here, Sim.const_random in the port): then the order
   can't matter, and every number below should come out the same in Godot,
   exactly. The branches a pinned roll never takes (Wick's confuse needs a
   roll under .3) are tested on their own, by rate.

   The scenarios are data — reference/combat-scenarios.json — and the port's
   game/tests/test_combat.gd plays the very same list. Writes
   reference/combat.json. */
const fs = require('fs');
const path = require('path');
const { open, sandbox, sourceInfo } = require('./lib/proto');

const ALL = ['aqua','wick','oxa','lume','kohl','rust','vesper','tallow','corri','aurum'];

/* ── the scenarios ──────────────────────────────────────────────────────
   ops: become id · lvl n · warp x y · face d · god · mortal · hurtAll f ·
        spawn kind x y [frozen hp faceAway] · bossDummy x y · summonBoss who ·
        electrons n · readyHeavy · aim x y · press action [hold] · tick n ·
        snap label · dps secs · bot secs every                               */
const S = [];
const bench = (who, extra) => [{op:'become', id:who}, {op:'god'}, {op:'warp', x:4600, y:420}, {op:'tick', n:30},
                               {op:'face', d:1}, ...extra];
for (const who of ALL){
  // one light swing at a dummy in reach, one at a dummy out of reach
  S.push({name:`${who}-light`, ops: bench(who, [
    {op:'spawn', kind:'radical', x:4660, y:400, frozen:true, hp:30},
    {op:'spawn', kind:'drifter', x:4900, y:400, frozen:true, hp:30},
    {op:'tick', n:20}, {op:'face', d:1}, {op:'snap', label:'before'},
    {op:'aim', x:4672, y:412}, {op:'press', action:'light'}, {op:'tick', n:60}, {op:'snap', label:'after'},
    {op:'face', d:1}, {op:'aim', x:4672, y:412}, {op:'press', action:'light'}, {op:'tick', n:60}, {op:'snap', label:'second'}])});
  // the heavy, with somebody hurt so the healers show
  S.push({name:`${who}-heavy`, ops: bench(who, [
    {op:'party', ids:['aqua', who === 'aqua' ? 'wick' : who, 'kohl']}, {op:'become', id:who},
    {op:'mortal'}, {op:'hurtAll', f:.5},
    {op:'warp', x:4600, y:420}, {op:'tick', n:20}, {op:'face', d:1},
    {op:'spawn', kind:'radical', x:4670, y:400, frozen:true, hp:30},
    {op:'spawn', kind:'radical', x:4750, y:400, frozen:true, hp:30},
    {op:'spawn', kind:'radical', x:4520, y:400, frozen:true, hp:30},
    {op:'tick', n:20}, {op:'face', d:1}, {op:'readyHeavy'}, {op:'snap', label:'before'},
    {op:'press', action:'heavy', hold: who === 'tallow' ? 30 : 1}, {op:'tick', n:30}, {op:'snap', label:'half a second'},
    {op:'tick', n:210}, {op:'snap', label:'four seconds'}])});
}
// the damage bench, every character, three levels
for (const who of ALL) for (const lvl of [1, 8, 20])
  S.push({name:`${who}-dps-${lvl}`, ops:[{op:'become', id:who}, {op:'lvl', n:lvl}, {op:'dps', secs:8}]});
// enemies left to themselves near a player who can't be hurt
S.push({name:'radical-hops', ops:[{op:'become', id:'aqua'}, {op:'god'}, {op:'warp', x:4600, y:420}, {op:'tick', n:30},
  {op:'spawn', kind:'radical', x:4820, y:400}, {op:'snap', label:'0'}, ...[1,2,3,4,5,6].flatMap(i =>
  [{op:'tick', n:30}, {op:'snap', label:String(i*30)}])]});
S.push({name:'drifter-chase', ops:[{op:'become', id:'aqua'}, {op:'god'}, {op:'warp', x:4600, y:420}, {op:'tick', n:30},
  {op:'spawn', kind:'drifter', x:4850, y:300}, {op:'snap', label:'0'}, ...[1,2,3,4,5,6].flatMap(i =>
  [{op:'tick', n:30}, {op:'snap', label:String(i*30)}])]});
// contact, death, and the party stepping in
S.push({name:'contact-and-fallback', ops:[{op:'party', ids:['aqua','wick','oxa']}, {op:'become', id:'aqua'},
  {op:'lvl', n:1}, {op:'warp', x:4600, y:420}, {op:'tick', n:30}, {op:'electrons', n:5},
  {op:'spawn', kind:'radical', x:4610, y:410, frozen:true, hp:30}, {op:'tick', n:2}, {op:'snap', label:'touched'},
  {op:'tick', n:300}, {op:'snap', label:'five seconds in it'}]});
// XP: kill a Lv3 radical in the deep cave at level 1
S.push({name:'xp', ops:[{op:'party', ids:['aqua','wick']}, {op:'become', id:'aqua'}, {op:'lvl', n:1}, {op:'god'},
  {op:'warp', x:2760, y:400}, {op:'tick', n:30}, {op:'face', d:1},
  {op:'spawn', kind:'radical', x:2810, y:380, frozen:true}, {op:'tick', n:10}, {op:'snap', label:'before'},
  ...Array.from({length:6}, () => [{op:'press', action:'light'}, {op:'tick', n:24}]).flat(), {op:'tick', n:60},
  {op:'snap', label:'after'}]});
// a pinned roll of .1 is under Wick's .3, so this one confuses — the branch .5 never takes
S.push({name:'wick-light-confuse', random:.1, ops: bench('wick', [
  {op:'spawn', kind:'radical', x:4650, y:400, frozen:true, hp:30}, {op:'tick', n:20}, {op:'face', d:1},
  {op:'press', action:'light'}, {op:'tick', n:40}, {op:'snap', label:'after'}])});
/* the bosses, against a simple bot that dodges what it sees coming. A boss
   picks its next move with pick(), so a pinned roll picks the same one every
   time: .1 is the first of its list, .3 the second, .6 the third, .9 the last
   — between them, every move each boss has. */
for (const [who, lvl, boss, random] of [
      ['aqua', 8, 'ox', .1], ['aqua', 8, 'ox', .3], ['kohl', 8, 'ox', .6], ['wick', 8, 'ox', .9],
      ['oxa', 12, 'brine', .1], ['oxa', 12, 'brine', .3], ['aqua', 8, 'brine', .6], ['wick', 8, 'brine', .9]])
  S.push({name:`bot-${who}-${boss}-${random}`, random, ops:[{op:'become', id:who}, {op:'lvl', n:lvl}, {op:'electrons', n:20},
    {op:'warp', x: boss === 'brine' ? 7940 : 4940, y: boss === 'brine' ? -1140 : 398}, {op:'tick', n:20},
    {op:'summonBoss', who:boss}, {op:'tick', n:30}, {op:'bot', secs:40, every:60}]});

/* ── the prototype's runner ───────────────────────────────────────────── */
const KEY = { light: 'Mouse0', heavy: 'Mouse2', jump: 'Space', left: 'KeyA', right: 'KeyD' };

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
  await R(`(ensureWorld = () => {}, runBeats = () => {}, enemies = [], respawnQueue.length = 0, nodes = [], npcs = [], deposits.length = 0,
            cutters.length = 0, warns.length = 0, ions = [], drops = [], boss = null, clearHold(),
            zones.length = 0, bolts.length = 0, beams.length = 0, waves = [], clearBuffs(), 0)`);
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
      drops: drops.length, ions: ions.length};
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
      default: throw new Error('unknown op ' + o.op);
    }
  }
  if (p.errors.length) throw new Error(sc.name + ': ' + p.errors.join('\n'));
  await p.close();
  return out;
}

(async () => {
  const only = process.env.ONLY;
  fs.writeFileSync(path.join(__dirname, 'combat-scenarios.json'), JSON.stringify(S, null, 1) + '\n');
  const results = {};
  const t0 = Date.now();
  for (const sc of S){
    if (only && !sc.name.includes(only)) continue;
    results[sc.name] = await run(sc);
    const last = results[sc.name][results[sc.name].length - 1];
    console.log(sc.name.padEnd(26), last.dps !== undefined ? `dps ${last.dps}  (${last.heavies} heavies)` :
      last.result ? `${last.result} at t=${last.t}, boss ${last.boss ? last.boss.hp : '—'}, hp ${last.player.hp}` :
      `${results[sc.name].length} snapshots`);
  }
  if (!only)
    fs.writeFileSync(path.join(__dirname, 'combat.json'), JSON.stringify({source: sourceInfo(),
      method: 'lockstep, 1/60s per tick, every random roll pinned (0.5 unless the scenario says)', results}, null, 1) + '\n');
  console.log(`${Object.keys(results).length} scenarios in ${((Date.now() - t0) / 1000).toFixed(0)}s`);
})();
