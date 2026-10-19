/* Does the port's interface look like the prototype's? The HUD, the dialogue
   box, the menus, the title and end cards — in the twelve states
   reference/ui.js put the prototype in — photographed whole (the world and
   the interface over it) in both games and compared pixel by pixel, the way
   tools/shots.js compares the world.

     node tools/ui-shots.js            (npm run ui-shots)
     ONLY=bond node tools/ui-shots.js

   Where everything IS — every box, its text, its colour — is
   tests/test_ui.gd's job, element by element; this is how it looks.
   Images land in build/ui/: <scenario>--<moment>.proto.png, .godot.png and
   .compare.png (prototype, port, and their difference). */
const fs = require('fs');
const path = require('path');
const { spawnSync } = require('child_process');
const { chromium } = require('playwright');
const { run } = require('../reference/lib/scenarios');

const OUT = path.resolve(__dirname, '..', 'build', 'ui');
const GODOT = process.env.GODOT || 'godot';
const ONLY = process.env.ONLY || '';
const scenarios = require('../reference/ui-scenarios.json').filter(sc => !ONLY || sc.name.includes(ONLY));

async function prototypeShots(){
  for (const sc of scenarios) await run(Object.assign({}, sc, { shots: OUT }));
}

function godotShots(){
  const spec = path.join(OUT, 'spec.json');
  fs.writeFileSync(spec, JSON.stringify({ out: OUT, only: ONLY, scenarios }, null, 1));
  const r = spawnSync(GODOT, ['--path', path.resolve(__dirname, '..', 'game'), '--', '--ui-shots=' + spec],
                      { encoding: 'utf8', timeout: 300000 });
  return r.status;
}

async function compare(names){
  const b = await chromium.launch();
  const page = await b.newPage();
  const report = [];
  for (const name of names){
    const gp = path.join(OUT, name + '.godot.png');
    if (!fs.existsSync(gp)){ report.push({ name, missing: true }); continue; }
    const a = fs.readFileSync(path.join(OUT, name + '.proto.png')).toString('base64');
    const g = fs.readFileSync(gp).toString('base64');
    const r = await page.evaluate(async ([a, g]) => {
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
      let sum = 0, off = 0;
      for (let i = 0; i < da.data.length; i += 4){
        const d = Math.max(Math.abs(da.data[i] - dg.data[i]), Math.abs(da.data[i+1] - dg.data[i+1]),
                           Math.abs(da.data[i+2] - dg.data[i+2]));
        sum += d; if (d > 48) off++;
        const k = Math.min(255, d * 3);
        diff.data[i] = k; diff.data[i+1] = k * .35; diff.data[i+2] = 255 - k; diff.data[i+3] = 255;
      }
      ox.putImageData(diff, 0, H);
      ox.fillStyle = '#fff'; ox.font = '20px monospace';
      ox.fillText('prototype', 12, 26); ox.fillText('godot', W + 12, 26); ox.fillText('difference', 12, H + 26);
      return { mean: sum / (W * H), off: off / (W * H), png: out.toDataURL('image/png') };
    }, [a, g]);
    fs.writeFileSync(path.join(OUT, name + '.compare.png'), Buffer.from(r.png.split(',')[1], 'base64'));
    report.push({ name, meanDiff: +r.mean.toFixed(2), pixelsOff: +(r.off * 100).toFixed(2) });
  }
  await b.close();
  return report;
}

(async () => {
  fs.mkdirSync(OUT, { recursive: true });
  await prototypeShots();
  const status = godotShots();
  const names = [];
  for (const sc of scenarios) for (const o of sc.ops) if (o.op === 'ui') names.push(`${sc.name}--${o.label}`);
  const report = await compare(names);
  fs.writeFileSync(path.join(OUT, 'report.json'), JSON.stringify(report, null, 1));
  /* Looser than the world's 1.2 / 0.4%, and why: these pictures are mostly
     text, and Chrome (through macOS) and Godot (through FreeType) shade a
     glyph's edges differently — the same letters in the same place, faces,
     sizes and colours, differ along every stroke. Measured: what's left once
     every box matched to the pixel is 1.1–2.4 on average. Where things ARE is
     tests/test_ui.gd's job, to the pixel, element by element; this is for
     what that can't see — a colour, a gradient, a glow, a missing layer — and
     every real fault it has found so far was 3 or more (a shadow drawn inside
     its box 3.3, a flash on the wrong clock 37.6, the card's gradient a circle
     9.1). */
  const MAX_MEAN = 2.5, MAX_OFF = 2.0;
  let bad = status !== 0;
  console.log('state                                   mean diff (0-255)   pixels >48 off');
  for (const r of report){
    const ok = !r.missing && r.meanDiff <= MAX_MEAN && r.pixelsOff <= MAX_OFF;
    if (!ok) bad = true;
    console.log(r.missing ? `${r.name.padEnd(40)}MISSING  FAIL` :
      `${r.name.padEnd(40)}${String(r.meanDiff).padStart(10)}       ${String(r.pixelsOff).padStart(8)}%   ${ok ? 'PASS' : 'FAIL'}`);
  }
  console.log(`limits: mean ≤ ${MAX_MEAN}, pixels off ≤ ${MAX_OFF}% | godot exit ${status} | images in ${path.relative(process.cwd(), OUT)}`);
  process.exit(bad ? 1 : 0);
})();
