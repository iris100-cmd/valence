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
const { sourceInfo } = require('./lib/proto');
const { run } = require('./lib/scenarios');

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
