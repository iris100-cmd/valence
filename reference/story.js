/* STORY — the beats, the menus and the files, measured on the frozen
   prototype: a full playthrough by its own bot (tests/town.js, in lockstep),
   every beat entered the way a save load enters it, the lesson holds pushed
   on from both sides, the townspeople and Fen's map, Kess, pulls under five
   different pinned rolls, the bond and party menus clicked through, a file
   saved and loaded, and the end.

     node reference/story.js        (part of npm run reference)

   Same method as combat.js and machinery.js — scenarios as data, every roll
   pinned, every tick 1/60s — but these start from a NEW GAME with nothing
   stubbed, and each snapshot carries a `story` section. In lockstep the
   prototype's setTimeout runs on the game's clock (lib/proto.js), as the
   port's does. game/tests/test_story.gd plays the same list on the port.
   Writes reference/story-scenarios.json and reference/story-runs.json. */
const fs = require('fs');
const path = require('path');
const { sourceInfo } = require('./lib/proto');
const { run } = require('./lib/scenarios');

const S = [];
const T = (name, ops, extra) => S.push(Object.assign({ name, story: true, ops }, extra || {}));
const snap = label => ({op: 'snap', label});
const tick = n => ({op: 'tick', n});
const press = action => ({op: 'press', action});
const talkThrough = n => Array.from({length: n}, () => [press('confirm'), tick(4), press('confirm'), tick(4)]).flat();

/* ── the whole slice ─────────────────────────────────────────────────── */
T('playthrough', [{op: 'storybot'}]);

/* ── every beat, entered the way a save load does it ─────────────────── */
T('every-beat-entered', [{op: 'god'},
  ...Array.from({length: 44}, (_, n) => [{op: 'skipTo', n}, tick(3), snap('beat ' + n)]).flat()]);

/* ── the lesson holds ────────────────────────────────────────────────── */
const pushBoth = (n, x, y) => [{op: 'skipTo', n}, {op: 'closeDlg'}, {op: 'warp', x, y}, tick(30), {op: 'closeDlg'},
  {op: 'hold', action: 'right'}, tick(240), {op: 'release', action: 'right'}, snap(`beat ${n}: pushed east`),
  {op: 'hold', action: 'left'}, tick(300), {op: 'release', action: 'left'}, snap(`beat ${n}: pushed west`)];
T('holds-the-ions', [{op: 'god'}, ...pushBoth(8, 3000, 400), ...pushBoth(9, 3000, 400)]);
T('holds-the-first-bond', [{op: 'god'}, ...pushBoth(13, 4300, 400), ...pushBoth(14, 4300, 400)]);
T('holds-the-cliff', [{op: 'god'}, ...pushBoth(22, 6800, 400)]);
T('holds-the-town', [{op: 'god'}, ...pushBoth(25, 7900, 180)]);
T('holds-and-a-respawn-behind-it', [{op: 'god'}, {op: 'skipTo', n: 13}, {op: 'closeDlg'}, {op: 'warp', x: 3600, y: 400}, tick(30),
  snap('behind the lesson, not yet armed'), {op: 'hold', action: 'right'}, tick(200), {op: 'release', action: 'right'},
  snap('walked in'), {op: 'hold', action: 'left'}, tick(200), {op: 'release', action: 'left'}, snap('and it holds behind')]);

/* ── people ──────────────────────────────────────────────────────────── */
T('talking-in-firstlight', [{op: 'god'}, {op: 'skipTo', n: 25}, {op: 'warp', x: 7700, y: 180}, tick(60), snap('arrived'),
  {op: 'warp', x: 7720, y: 180}, tick(30), snap('beside Bram'), press('talk'), tick(6), snap('Bram talks'),
  ...talkThrough(8), tick(10), snap('done with Bram'),
  {op: 'warp', x: 8040, y: 180}, tick(30), press('talk'), tick(6), ...talkThrough(7), tick(10), snap('done with Pip'),
  {op: 'warp', x: 8360, y: 180}, tick(30), press('talk'), tick(6), ...talkThrough(5), tick(10), snap('done with Marl')]);
T('fens-map', [{op: 'god'}, {op: 'skipTo', n: 25}, {op: 'electrons', n: 40}, {op: 'warp', x: 8200, y: 180}, tick(40),
  press('talk'), tick(6), snap('a hundred, please'), ...talkThrough(6), tick(10), snap('could not afford it'),
  {op: 'giveE', n: 100}, tick(4), press('talk'), tick(6), snap('bought'), ...talkThrough(8), tick(10), snap('has the map'),
  press('map'), tick(4), snap('the map open'), press('map'), tick(4),
  press('talk'), tick(6), ...talkThrough(4), tick(10), snap('a second visit')]);
T('kess', [{op: 'god'}, {op: 'skipTo', n: 20}, tick(10), {op: 'warp', x: 6270, y: 400}, tick(20), snap('she starts talking'),
  {op: 'closeDlg'}, tick(2), snap('she is gone'), tick(100), snap('later')]);

/* ── pulls, under five different pinned rolls ────────────────────────── */
for (const r of [0.1, 0.3, 0.6, 0.9, 0.99]){
  T('pulls-' + r, [{op: 'god'}, {op: 'skipTo', n: 21}, {op: 'giveIons', n: 11}, tick(4),
    {op: 'openSummon'}, tick(10), snap('the summon screen'),
    {op: 'pull', n: 1}, tick(30), snap('the spiral'), tick(150), snap('revealed'), press('light'), tick(10), snap('granted'),
    {op: 'pull', n: 10}, tick(10), snap('ten at once'), press('summon'), tick(6), snap('closed')], {random: r});
}
T('forced-pulls', [{op: 'god'}, {op: 'skipTo', n: 9}, {op: 'closeDlg'}, {op: 'giveIons', n: 2}, tick(4),
  press('summon'), tick(10), {op: 'pull', n: 1}, tick(240), press('light'), tick(10), snap('wick'),
  {op: 'pull', n: 1}, tick(240), press('light'), tick(10), snap('oxa, and water discovered'), tick(30), snap('the toast')]);

/* ── the bond menu ───────────────────────────────────────────────────── */
T('bond-menu', [{op: 'god'}, {op: 'skipTo', n: 21}, {op: 'unlock'}, {op: 'stockAdd', add: {H: 1, O: 1}},
  {op: 'electrons', n: 5}, tick(4),
  press('bond'), tick(4), snap('open, too poor'), press('confirm'), tick(4), snap('it will not'),
  {op: 'bondNav', d: 1}, {op: 'bondNav', d: 1}, tick(2), snap('browsed'), press('right'), press('left'), press('left'), tick(2),
  snap('arrows'), press('bond'), tick(4), {op: 'giveE', n: 60},
  {op: 'stockAdd', add: {C: 1, N: 1}}, press('bond'), tick(4), snap('reopened: jumps to one it can make'),
  press('confirm'), tick(20), snap('bonded'), tick(30), snap('after')]);

/* ── the party menu ──────────────────────────────────────────────────── */
T('party-menu', [{op: 'god'}, {op: 'addParty', ids: ['wick', 'oxa', 'lume', 'kohl']}, {op: 'skipTo', n: 18}, {op: 'closeDlg'},
  tick(4), press('party'), tick(6), snap('open'),
  {op: 'partyMove', i: 0, d: 1}, tick(2), snap('moved'), {op: 'partyRemove', id: 'oxa'}, tick(2), snap('benched oxa'),
  {op: 'partyToggle', id: 'kohl'}, tick(2), snap('kohl in'), {op: 'partyToggle', id: 'oxa'}, tick(2), snap('full: oxa refused'),
  {op: 'partyToggle', id: 'wick'}, tick(2), snap('wick out'), {op: 'partyMove', i: 0, d: -1}, tick(2), snap('a move off the end'),
  press('party'), tick(6), snap('closed'), tick(60), snap('beat 19')]);

/* ── files ───────────────────────────────────────────────────────────── */
T('save-and-load', [{op: 'god'}, {op: 'skipTo', n: 26}, tick(60), {op: 'closeDlg'}, {op: 'giveIons', n: 3},
  {op: 'stockAdd', add: {Fe: 2, Na: 1}}, {op: 'warp', x: 8300, y: 180}, tick(60),
  {op: 'save', label: 'saved'}, snap('before loading'),
  {op: 'warp', x: 2000, y: 400}, {op: 'giveE', n: 77}, tick(20),
  {op: 'load'}, tick(2), snap('loaded'), tick(90), snap('a moment later'),
  {op: 'save', label: 'saved again'}]);

/* ── the end ─────────────────────────────────────────────────────────── */
T('the-end', [{op: 'god'}, {op: 'skipTo', n: 43}, {op: 'warp', x: 9600, y: -1106}, tick(20), snap('nearly'),
  {op: 'hold', action: 'right'}, tick(40), {op: 'release', action: 'right'}, snap('out'), tick(30), snap('the end card'),
  {op: 'save', label: 'saved at the end'}]);

(async () => {
  const only = process.env.ONLY;
  fs.writeFileSync(path.join(__dirname, 'story-scenarios.json'), JSON.stringify(S, null, 1) + '\n');
  const results = {};
  const t0 = Date.now();
  for (const sc of S){
    if (only && !sc.name.includes(only)) continue;
    results[sc.name] = await run(sc);
    const last = results[sc.name][results[sc.name].length - 1];
    console.log(sc.name.padEnd(32), last.result ? `${last.result} at t=${last.t}` :
      last.story ? `${results[sc.name].length} snapshots, beat ${last.story.beat}, ${last.story.state}` : last.label);
  }
  if (!only)
    fs.writeFileSync(path.join(__dirname, 'story-runs.json'), JSON.stringify({source: sourceInfo(),
      method: 'lockstep, 1/60s per tick, every random roll pinned, a new game with the story running, setTimeout on the game clock',
      results}, null, 1) + '\n');
  console.log(`${Object.keys(results).length} scenarios in ${((Date.now() - t0) / 1000).toFixed(0)}s`);
})();
