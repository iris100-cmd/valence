/* BALANCE BENCH
   Numbers argued about in the abstract are worthless. This stands each
   character in front of an unkillable dummy at three levels, holds the
   attack button for a fixed stretch, and reports the damage actually dealt
   per second. From that: how long each boss lives, and how many blows the
   party can take. */
const GAME = 'file://' + require('path').resolve(__dirname, '..', 'valence.html');
const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch();
  const page = await b.newPage({ viewport: { width: 1280, height: 760 } });
  const errs=[]; page.on('pageerror', e=>errs.push(e.message));
  page.on('console', m => { const t=m.text();
    if (m.type()==='error' && !t.includes('ERR_TUNNEL') && !t.includes('Failed to load resource')) errs.push('C: '+t); });
  const ev=(f,a)=>page.evaluate(f,a), wait=ms=>page.waitForTimeout(ms);
  await page.goto(GAME); await wait(900);
  await page.click('#sandbox'); await wait(1600);

  const WHO = ['aqua','wick','oxa','lume','kohl','rust','vesper','tallow','corri','aurum'];
  const LVLS = [1, 8, 20];
  const SECS = 6;

  const beWho = async who => {
    await ev(w => __VAL.setParty(['aqua', w]), who); await wait(300);
    for (let k=0;k<14;k++){
      const q = await ev(()=>({a:__VAL.active,p:__VAL.party}));
      if (q.a === who) return true;
      const i = q.p.indexOf(who); if (i < 0) return false;
      await ev(n=>__VAL.swap(n), i); await wait(220);
    }
    return false;
  };

  // light attacks only, held for SECS, against a dummy that cannot die
  const dps = async (who, lvl) => {
    await beWho(who);
    await ev(l=>__VAL.setLvl(l), lvl); await wait(200);
    await ev(()=>{ __VAL.god(); __VAL.clear(); __VAL.unhold(); __VAL.zap(); __VAL.warp(4600, 420); });
    await wait(400);
    await ev(()=>__VAL.faceRight()); await wait(80);
    await ev(()=>__VAL.bench(4640, 400, 1000000)); await wait(400);
    await ev(()=>__VAL.faceRight()); await wait(60);
    const h0 = (await ev(()=>__VAL.enemyHp))[0];
    const t0 = Date.now();
    while (Date.now() - t0 < SECS*1000){
      await page.mouse.click(640, 300); await wait(55);
      await ev(()=>__VAL.faceRight());
    }
    const el = (Date.now() - t0)/1000;
    const h1 = (await ev(()=>__VAL.enemyHp))[0];
    return (h0 - h1) / el;
  };

  const rows = [];
  for (const who of WHO){
    const r = {who};
    for (const L of LVLS) r['L'+L] = +(await dps(who, L)).toFixed(1);
    rows.push(r);
  }

  console.log('=== light-attack damage per second, held ===');
  console.log('  ' + 'char'.padEnd(9) + LVLS.map(L=>('Lv'+L).padStart(8)).join('') + '     growth');
  for (const r of rows)
    console.log('  ' + r.who.padEnd(9) + LVLS.map(L=>String(r['L'+L]).padStart(8)).join('') +
                '      x' + (r.L20/Math.max(.1,r.L1)).toFixed(1));

  console.log('\n=== what the world is worth at each level ===');
  for (const L of LVLS){
    await ev(l=>__VAL.setLvl(l), L); await wait(200);
    const f = await ev(()=>__VAL.foeStats);
    const mh = await ev(()=>__VAL.maxhp);
    console.log('  Lv' + String(L).padEnd(3) + ' radical ' + String(f.radical).padStart(3) +
                ' | drifter ' + String(f.drifter).padStart(3) +
                ' | OXIDIZER ' + String(f.ox).padStart(4) + ' | BRINE ' + String(f.brine).padStart(4) +
                '   (your hp ' + mh + ')');
  }

  console.log('\n=== how long a boss lives, in seconds, per character ===');
  const avg = r => (r.L1 + r.L8 + r.L20)/3;
  for (const L of LVLS){
    await ev(l=>__VAL.setLvl(l), L); await wait(150);
    const f = await ev(()=>__VAL.foeStats);
    const line = rows.map(r => r.who.slice(0,4) + ' ' + (f.ox / Math.max(.1, r['L'+L])).toFixed(0) + 's').join('  ');
    console.log('  Lv' + String(L).padEnd(3) + ' oxidizer: ' + line);
  }

  console.log('\n=== and how many blows you can take ===');
  for (const L of LVLS){
    await ev(l=>__VAL.setLvl(l), L); await wait(150);
    const t = await ev(()=>{
      const out = {};
      for (const id of ['aqua','wick','kohl']){
        __VAL.setParty([id]);
        out[id] = {hp: __VAL.maxhp};
      }
      return out;
    });
    const f = await ev(()=>__VAL.probeDmg);
    console.log('  Lv' + String(L).padEnd(3) + ' a radical touch ' + f.touch + ' | a boss charge ' + f.charge +
                ' | worst boss blow ' + f.worst);
  }

  console.log('\nerrors:', errs.length ? errs.join('\n') : 'none');
  await b.close();
})();
