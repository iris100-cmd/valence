/* UI — the prototype's interface, measured: the HUD, the dialogue box, the
   prompts and toasts, the boss bar, the bond, party and summon menus, the
   title and end cards, each in the states the game puts them in. For every
   visible element: its box, its real opacity, its text, colour and font
   (lib/scenarios.js's 'ui' op), and a screenshot of the whole stage.

     node reference/ui.js        (part of npm run reference)

   The states are built from the same ops as story.js — a new game, the
   story running, every roll pinned — so the port can stand in exactly the
   same place; game/tests/test_ui.gd lays its interface out in each and holds
   every element to these boxes, and tools/ui-shots.js compares the pictures.
   Writes reference/ui-scenarios.json and reference/ui-runs.json; the
   prototype's screenshots go to build/ui/. */
const fs = require('fs');
const path = require('path');
const { sourceInfo } = require('./lib/proto');
const { run } = require('./lib/scenarios');

const SHOTS = path.join(__dirname, '..', 'build', 'ui');
const S = [];
const U = (name, ops, extra) => S.push(Object.assign({ name, story: true, ui: true, shots: SHOTS, ops }, extra || {}));
const ui = label => ({op: 'ui', label});
const tick = n => ({op: 'tick', n});
const press = action => ({op: 'press', action});
const trio = [{op: 'addParty', ids: ['wick', 'oxa']}];

/* the HUD as a new game finds it: the area's name up, nothing unlocked */
U('hud-new-game', [tick(30), ui('start')]);
/* talking: the first line, typed out — narration is italic and dim */
U('dialogue', [tick(70), ui('typing'), tick(300), ui('narration, typed'),
  press('confirm'), tick(2), press('confirm'), tick(120), ui('aqua speaking')]);
/* a log: the terminal's speaker */
U('dialogue-log', [{op: 'skipTo', n: 41}, {op: 'warp', x: 8860, y: -1106}, tick(30), {op: 'closeDlg'}, tick(4),
  press('talk'), tick(200), ui('a log')]);
/* a prompt, three in the party, the flare and the bond unlocked */
U('hud-party', [...trio, {op: 'unlock'}, {op: 'giveE', n: 23}, {op: 'skipTo', n: 11}, tick(60), ui('three of them'),
  {op: 'swap', i: 1}, tick(30), ui('wick')]);
/* bonded: the tile becomes the compound, the form bar fills */
U('hud-water', [...trio, {op: 'unlock'}, {op: 'giveE', n: 40}, {op: 'skipTo', n: 13}, tick(10), {op: 'closeDlg'},
  press('bond'), tick(4), press('confirm'), tick(60), ui('water')]);
/* the boss bar */
U('hud-boss', [...trio, {op: 'unlock'}, {op: 'skipTo', n: 15}, {op: 'warp', x: 4780, y: 400}, tick(20), {op: 'closeDlg'},
  tick(60), ui('the oxidizer')]);
/* the three menus */
U('bond-menu', [...trio, {op: 'unlock'}, {op: 'giveE', n: 30}, {op: 'stockAdd', add: {C: 1, N: 1}}, {op: 'skipTo', n: 21},
  tick(10), press('bond'), tick(10), ui('water, makeable'), {op: 'bondNav', d: 4}, tick(4), ui('unknown')]);
U('party-menu', [{op: 'addParty', ids: ['wick', 'oxa', 'lume', 'kohl']}, {op: 'stockAdd', add: {Fe: 2, Na: 1, H: 3}},
  {op: 'skipTo', n: 19}, tick(10), press('party'), tick(10), ui('open')]);
U('summon', [{op: 'skipTo', n: 21}, {op: 'giveIons', n: 13}, tick(4), {op: 'openSummon'}, tick(10), ui('banked'),
  {op: 'pull', n: 10}, tick(10), ui('ten at once')], {random: 0.3});
/* the sandbox: four in the party, everything unlocked, the map */
U('sandbox', [tick(4), ui('start'), press('map'), tick(10), ui('the map')], {start: 'sandbox'});
/* the map editor: its panel, a piece drawn, and the map copied out */
U('editor', [{op: 'editor', on: true}, tick(2), press('ed_3'), {op: 'mouseWorld', x: 6020, y: -1300},
  {op: 'hold', action: 'ed_draw'}, tick(1), {op: 'mouseWorld', x: 6120, y: -1260}, tick(3),
  {op: 'release', action: 'ed_draw'}, tick(2), ui('open, a stone drawn'), {op: 'edCopy'}, tick(1), ui('copied')],
  {start: 'sandbox', editor: true});
/* the end */
U('end', [{op: 'skipTo', n: 43}, {op: 'warp', x: 9700, y: -1106}, tick(60), ui('the end card')]);
/* the title, with two files on it */
/* (two ticks first: the page's per-frame HUD sync runs at the title too, and
   the tile's colours are its) */
U('title', [tick(2), ui('two files')], {start: 'title', files: {
  'TOWN': {v: 1, beat: 26, roster: ['aqua', 'wick', 'oxa', 'lume', 'kohl'], ts: 1760000000000},
  'AQUA': {v: 1, beat: 9, roster: ['aqua'], ts: 1750000000000}}});

(async () => {
  const only = process.env.ONLY;
  fs.mkdirSync(SHOTS, { recursive: true });
  fs.writeFileSync(path.join(__dirname, 'ui-scenarios.json'), JSON.stringify(S, null, 1) + '\n');
  const results = {};
  const t0 = Date.now();
  for (const sc of S){
    if (only && !sc.name.includes(only)) continue;
    results[sc.name] = await run(sc);
    console.log(sc.name.padEnd(20), results[sc.name].map(r => `${r.label} (${Object.keys(r.ui || {}).length})`).join(', '));
  }
  if (!only)
    fs.writeFileSync(path.join(__dirname, 'ui-runs.json'), JSON.stringify({source: sourceInfo(),
      method: 'lockstep, every roll pinned, 960x540, CSS transitions allowed 1.3s to finish', results}, null, 1) + '\n');
  console.log(`${Object.keys(results).length} scenarios in ${((Date.now() - t0) / 1000).toFixed(0)}s`);
})();
