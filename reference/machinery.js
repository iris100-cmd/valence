/* MACHINERY — the world's moving parts, measured on the frozen prototype:
   spikes and safe ground, the High Road's cutters, the redox puzzle, the
   deposits, the stable nodes and dying, the terminals and talking, the map.

     node reference/machinery.js        (part of npm run reference)

   Same method as combat.js — scenarios as data, every roll pinned, every
   tick 1/60s — but these keep the world's machinery in place, and each
   snapshot carries a `world` section (carry, coils, doors, nodes, deposits,
   what's been read, the map, who's talking). game/tests/test_machinery.gd
   plays the same list on the port. Writes reference/machinery.json. */
const fs = require('fs');
const path = require('path');
const { sourceInfo } = require('./lib/proto');
const { run } = require('./lib/scenarios');

const S = [];
const W = (name, ops, extra) => S.push(Object.assign({ name, world: true, ops }, extra || {}));
const at = (x, y) => [{op: 'warp', x, y}, {op: 'tick', n: 20}];

/* ── spikes ──────────────────────────────────────────────────────────── */
W('spikes-put-you-back', [{op: 'party', ids: ['aqua']}, {op: 'mortal'}, ...at(8700, 190), {op: 'tick', n: 20},
  {op: 'snap', label: 'before'}, {op: 'hold', action: 'right'}, {op: 'tick', n: 40}, {op: 'release', action: 'right'},
  {op: 'snap', label: 'bitten'}, {op: 'tick', n: 70}, {op: 'snap', label: 'after'}]);
W('spikes-far-from-safety', [{op: 'party', ids: ['aqua']}, {op: 'mortal'}, ...at(8850, 150),
  {op: 'snap', label: 'landed on them'}, {op: 'tick', n: 60}, {op: 'snap', label: 'after'}]);
W('underside-spikes-bite-a-quarter', [{op: 'party', ids: ['kohl']}, {op: 'mortal'}, ...at(4250, 1080), {op: 'tick', n: 20},
  {op: 'hold', action: 'right'}, {op: 'tick', n: 40}, {op: 'release', action: 'right'}, {op: 'snap', label: 'bitten'}]);

/* ── the High Road ───────────────────────────────────────────────────── */
W('cutters-standing-in-one', [{op: 'party', ids: ['aqua']}, {op: 'mortal'}, ...at(6400, -900),
  ...Array.from({length: 12}, (_, i) => [{op: 'tick', n: 30}, {op: 'snap', label: String((i + 1) * 30)}]).flat()]);
W('cutters-read-the-beams', [{op: 'party', ids: ['aqua', 'kohl']}, {op: 'mortal'}, ...at(5900, -900),
  {op: 'roadbot', goal: 9450, secs: 90, every: 300}]);
W('cutters-walk-blind', [{op: 'party', ids: ['aqua', 'kohl']}, {op: 'mortal'}, ...at(5900, -900),
  {op: 'roadbot', goal: 9450, secs: 20, every: 60, blind: true}]);

/* ── the redox puzzle ────────────────────────────────────────────────── */
const tapAt = x => at(x - 11, -1110);
W('redox-solve-every-door', [{op: 'shutDoors'},
  {op: 'party', ids: ['oxa']}, ...tapAt(6500), {op: 'interact'}, {op: 'snap', label: 'oxa takes one'},
  ...tapAt(6700), {op: 'interact'}, {op: 'tick', n: 10}, {op: 'snap', label: 'c1 — d1 opens for a minus'},
  {op: 'party', ids: ['wick']}, ...tapAt(7280), {op: 'interact'}, {op: 'snap', label: 'wick gives one'},
  ...tapAt(7460), {op: 'interact'}, {op: 'tick', n: 10}, {op: 'snap', label: 'c2 — d2 opens for a plus'},
  {op: 'party', ids: ['oxa']}, ...tapAt(8180), {op: 'interact'}, ...tapAt(8280), {op: 'interact'},
  {op: 'party', ids: ['wick']}, ...tapAt(8180), {op: 'interact'}, ...tapAt(8550), {op: 'interact'}, {op: 'tick', n: 10},
  {op: 'snap', label: 'c3 and c4 opposite — d3 opens'}]);
W('redox-e-also-swaps', [{op: 'shutDoors'}, {op: 'party', ids: ['oxa', 'wick']}, ...tapAt(6500),
  {op: 'snap', label: 'oxa at the tap'}, {op: 'interact'}, {op: 'tick', n: 5}, {op: 'snap', label: 'after E'}]);
W('redox-lume-will-not', [{op: 'shutDoors'}, {op: 'party', ids: ['lume']}, ...tapAt(6500), {op: 'interact'},
  {op: 'snap', label: 'she says no'}, {op: 'tick', n: 20}, {op: 'snap', label: 'typing'}, {op: 'advance'},
  {op: 'snap', label: 'skipped to the end'}, {op: 'tick', n: 5}, {op: 'advance'}, {op: 'tick', n: 5},
  {op: 'snap', label: 'done talking'}]);
W('redox-it-slips-away', [{op: 'shutDoors'}, {op: 'party', ids: ['oxa']}, ...tapAt(6500), {op: 'interact'},
  {op: 'tick', n: 15 * 60 - 30}, {op: 'snap', label: 'still holding'}, {op: 'tick', n: 60}, {op: 'snap', label: 'gone'}]);
W('redox-coils-drain-doors-stay', [{op: 'shutDoors'}, {op: 'party', ids: ['oxa']}, ...tapAt(6500), {op: 'interact'},
  ...tapAt(6700), {op: 'interact'}, {op: 'tick', n: 17 * 60 + 10}, {op: 'snap', label: 'seventeen seconds on'}]);

/* ── deposits and nodes ──────────────────────────────────────────────── */
W('deposit-crack-collect-refill', [{op: 'party', ids: ['aqua']}, {op: 'lvl', n: 1}, ...at(1140, 420), {op: 'face', d: 1},
  {op: 'snap', label: 'before'},
  ...Array.from({length: 4}, () => [{op: 'press', action: 'light'}, {op: 'tick', n: 30}]).flat(),
  {op: 'snap', label: 'cracked open'}, {op: 'hold', action: 'right'}, {op: 'tick', n: 50}, {op: 'release', action: 'right'},
  {op: 'tick', n: 60}, {op: 'snap', label: 'collected'},
  {op: 'hurtAll', f: .5}, ...at(2389, 400), {op: 'tick', n: 20}, {op: 'snap', label: 'rested at a node'}]);
W('node-heals-and-you-come-back-to-it', [{op: 'party', ids: ['aqua', 'wick']}, {op: 'hurtAll', f: .5},
  ...at(4989, 400), {op: 'tick', n: 20}, {op: 'snap', label: 'at the node'},
  ...at(3000, 400), {op: 'die'}, {op: 'tick', n: 10}, {op: 'snap', label: 'dying'}, {op: 'tick', n: 100},
  {op: 'snap', label: 'back at the node'}]);

/* ── terminals, talking, the map ─────────────────────────────────────── */
W('terminal-read-it-through', [{op: 'party', ids: ['aqua']}, ...at(1760, -70), {op: 'tick', n: 20},
  {op: 'snap', label: 'beside it'}, {op: 'interact'}, {op: 'tick', n: 10}, {op: 'snap', label: 'reading'},
  ...Array.from({length: 12}, () => [{op: 'advance'}, {op: 'tick', n: 6}]).flat(), {op: 'tick', n: 10},
  {op: 'snap', label: 'read'}]);
W('the-map-fills-in', [{op: 'party', ids: ['wick']}, ...at(300, 400), {op: 'snap', label: 'start'},
  {op: 'hold', action: 'right'}, {op: 'tick', n: 240}, {op: 'release', action: 'right'}, {op: 'snap', label: 'four seconds east'}]);

(async () => {
  const only = process.env.ONLY;
  fs.writeFileSync(path.join(__dirname, 'machinery-scenarios.json'), JSON.stringify(S, null, 1) + '\n');
  const results = {};
  const t0 = Date.now();
  for (const sc of S){
    if (only && !sc.name.includes(only)) continue;
    results[sc.name] = await run(sc);
    const last = results[sc.name][results[sc.name].length - 1];
    console.log(sc.name.padEnd(36), last.result ? `${last.result} at t=${last.t}, hp ${last.player.hp}` :
      `${results[sc.name].length} snapshots, hp ${last.player.hp}, carry ${last.world.carry}, doors ${last.world.doors}`);
  }
  if (!only)
    fs.writeFileSync(path.join(__dirname, 'machinery.json'), JSON.stringify({source: sourceInfo(),
      method: 'lockstep, 1/60s per tick, every random roll pinned to 0.5, the world\'s machinery kept', results}, null, 1) + '\n');
  console.log(`${Object.keys(results).length} scenarios in ${((Date.now() - t0) / 1000).toFixed(0)}s`);
})();
