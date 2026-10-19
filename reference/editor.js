/* EDITOR — the map editor, measured on the frozen prototype: every brush
   drawn, a spike and the works floor rubbed out and put back, the camera
   panned, the grid changed, the map copied and cleared.

     node reference/editor.js        (part of npm run reference)

   Same method as story.js — the SANDBOX button, the story running, every roll
   pinned, every tick 1/60s — and each snapshot carries an `editor` section
   (lib/scenarios.js): the pieces, the erases, what the world's solids,
   spikes and deposits came to, the panel's text, what was stored, and the
   camera. game/tests/test_editor.gd plays the same list on the port, in
   faithful mode — where the camera still springs back to the player while
   you pan, as it did here (see PLAN.md's deliberate differences).
   Writes reference/editor-scenarios.json and reference/editor-runs.json. */
const fs = require('fs');
const path = require('path');
const { sourceInfo } = require('./lib/proto');
const { run } = require('./lib/scenarios');

const S = [];
const E = (name, ops) => S.push({ name, story: true, start: 'sandbox', editor: true, ops });
const snap = label => ({op: 'snap', label});
const tick = n => ({op: 'tick', n});
const press = action => ({op: 'press', action});
const at = (x, y) => ({op: 'mouseWorld', x, y});
const open = on => ({op: 'editor', on});
/* press at one corner, move to the other, let go: a piece */
const drag = (x0, y0, x1, y1) => [at(x0, y0), {op: 'hold', action: 'ed_draw'}, tick(1), at(x1, y1), tick(3),
  {op: 'release', action: 'ed_draw'}, tick(2)];

/* each brush once, in the air west of the sandbox and on the works floor,
   then one of them taken away with the eraser, then played on */
E('draw-every-brush', [open(true), tick(2), snap('open'),
  press('ed_1'), ...drag(5900, -1300, 6000, -1260), snap('ground'),
  press('ed_2'), ...drag(6020, -1300, 6120, -1280), snap('platform'),
  press('ed_3'), ...drag(6140, -1300, 6200, -1240), snap('stone'),
  press('ed_4'), ...drag(6220, -1300, 6320, -1280), snap('cracked'),
  press('ed_5'), ...drag(6340, -1300, 6440, -1260), snap('metal'),
  press('ed_6'), ...drag(6460, -1120, 6560, -1080), snap('spikes'),
  press('ed_7'), ...drag(6600, -1160, 6640, -1120), snap('deposit'),
  /* a click without a drag is one grid cell */
  press('ed_2'), at(6700, -1200), press('ed_draw'), tick(2), snap('a click'),
  press('ed_8'), at(5950, -1280), press('ed_draw'), tick(2), snap('one taken away'),
  open(false), tick(90), snap('playing on it')]);

/* the built-in map: a spike in the Underside and the floor under your feet
   rubbed out (right-click, with any brush), then the eraser puts them back */
E('erase-and-put-back', [open(true), tick(2),
  at(5100, 1110), press('ed_erase'), tick(1), snap('a spike rubbed out'),
  at(6300, -1050), press('ed_erase'), tick(1), snap('the floor rubbed out'),
  open(false), tick(60), snap('standing on nothing'),
  open(true), tick(1), press('ed_8'), at(6300, -1050), press('ed_draw'), tick(1), snap('the floor put back'),
  at(5100, 1110), press('ed_draw'), tick(1), snap('the spike put back'),
  at(6300, -1050), press('ed_erase'), tick(1), press('ed_1'), ...drag(6000, -1200, 6100, -1160),
  {op: 'edClear'}, tick(1), snap('cleared'),
  open(false), tick(30), snap('as it was')]);

/* panning, and the grid between its limits */
E('pan-and-grid', [open(true), tick(2),
  {op: 'hold', action: 'right'}, tick(120), {op: 'release', action: 'right'}, snap('panned east'),
  {op: 'hold', action: 'ed_up'}, tick(60), {op: 'release', action: 'ed_up'}, snap('panned up'),
  press('ed_grid_up'), press('ed_grid_up'), press('ed_grid_up'), press('ed_grid_down'), tick(1), snap('grid 30'),
  ...drag(6000, -1250, 6085, -1190), snap('drawn on 30'),
  ...Array.from({length: 8}, () => press('ed_grid_down')), tick(1), snap('grid at its least'),
  ...Array.from({length: 20}, () => press('ed_grid_up')), tick(1), snap('grid at its most'),
  {op: 'hold', action: 'left'}, tick(30), {op: 'release', action: 'left'}, open(false), tick(120),
  snap('back to the player')]);

/* COPY THE MAP, and the panel closing */
E('copy-the-map', [open(true), tick(2), press('ed_2'), ...drag(6020, -1300, 6120, -1280),
  press('ed_6'), ...drag(6460, -1120, 6560, -1080), at(5100, 1110), press('ed_erase'), tick(1),
  {op: 'edCopy'}, tick(1), snap('copied'), open(false), tick(1), snap('closed'),
  open(true), tick(1), snap('open again, nothing copied')]);

(async () => {
  const only = process.env.ONLY;
  fs.writeFileSync(path.join(__dirname, 'editor-scenarios.json'), JSON.stringify(S, null, 1) + '\n');
  const results = {};
  const t0 = Date.now();
  for (const sc of S){
    if (only && !sc.name.includes(only)) continue;
    results[sc.name] = await run(sc);
    const last = results[sc.name][results[sc.name].length - 1];
    console.log(sc.name.padEnd(24), `${results[sc.name].length} snapshots, ${last.editor.count}, cam ${last.editor.cam}`);
  }
  if (!only)
    fs.writeFileSync(path.join(__dirname, 'editor-runs.json'), JSON.stringify({source: sourceInfo(),
      method: 'lockstep, 1/60s per tick, every random roll pinned, the SANDBOX button with the story running',
      results}, null, 1) + '\n');
  console.log(`${Object.keys(results).length} scenarios in ${((Date.now() - t0) / 1000).toFixed(0)}s`);
})();
