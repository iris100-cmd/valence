/* BOSS DPS BENCH
   The first bench measured melee against a dummy that got punted out of
   reach every swing, which is not what a boss fight is — a boss barely
   moves when hit. So: a boss-sized target that does nothing, standing
   still, and everything the character has thrown at it for a fixed time:
   light attacks, the heavy whenever it is off cooldown, aimed at the
   target rather than at the middle of the screen. */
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

  const WHO = (process.env.WHO || 'aqua,wick,oxa,lume,kohl,rust,vesper,tallow,corri,aurum').split(',');
  const LVLS = (process.env.LVLS || '1,8,20').split(',').map(Number);
  const SECS = +(process.env.SECS || 8);

  const beWho = async who => {
    await ev(w => __VAL.setParty(['aqua', w]), who); await wait(280);
    for (let k=0;k<14;k++){
      const q = await ev(()=>({a:__VAL.active,p:__VAL.party}));
      if (q.a === who) return true;
      const i = q.p.indexOf(who); if (i < 0) return false;
      await ev(n=>__VAL.swap(n), i); await wait(200);
    }
    return false;
  };

  const run = async (who, lvl) => {
    await beWho(who);
    await ev(l=>__VAL.setLvl(l), lvl); await wait(180);
    await ev(()=>{ __VAL.god(); __VAL.clear(); __VAL.dropBoss(); __VAL.unhold(); __VAL.zap(); });
    await wait(200);
    // standing INSIDE melee range of it — the first run had half the cast
    // swinging at empty air 90px short of the target
    await ev(()=>{ __VAL.bossDummy(4700, 398); __VAL.warp(4668, 420); }); await wait(350);
    await ev(()=>__VAL.faceRight()); await wait(60);
    // the target in window pixels, so aimed moves actually point at it
    const px = (4700 + 31 - (await ev(()=>__VAL.camX))) * 1280/960;
    const py = (398 + 31 - (await ev(()=>__VAL.camY))) * 720/540 + 20;
    await page.mouse.move(px, py);
    const h0 = await ev(()=>__VAL.dummyHp);
    const t0 = Date.now(); let heavies = 0;
    while (Date.now() - t0 < SECS*1000){
      if (await ev(()=>__VAL.heavyReady)){ await page.mouse.click(px, py, {button:'right'}); heavies++; await wait(120); }
      else { await page.mouse.click(px, py); await wait(45); }
      await ev(()=>{ __VAL.faceRight(); __VAL.god(); __VAL.warp(4668, 420); });
    }
    const el = (Date.now() - t0)/1000;
    await wait(900);                                  // let lingering zones finish
    const h1 = await ev(()=>__VAL.dummyHp);
    return {dps: (h0 - h1)/(el + .9), heavies};
  };

  const rows = [];
  for (const who of WHO){
    const r = {who};
    for (const L of LVLS){
      let q = {dps:0, heavies:0};
      try { q = await run(who, L); } catch(e){ console.log('  ' + who + ' Lv' + L + ' BENCH ERROR ' + e.message); }
      r['L'+L] = +q.dps.toFixed(1); r['h'+L] = q.heavies;
    }
    rows.push(r);
    console.log('  ' + who.padEnd(9) + LVLS.map(L=>String(r['L'+L]).padStart(8)).join('') +
                '      x' + (r['L'+LVLS[LVLS.length-1]]/Math.max(.1,r['L'+LVLS[0]])).toFixed(1));
  }

  const lo = rows.reduce((a,r)=>Math.min(a, r['L8']), 1e9);
  const hi = rows.reduce((a,r)=>Math.max(a, r['L8']), 0);
  console.log('\n  spread at Lv8: ' + lo.toFixed(1) + ' to ' + hi.toFixed(1) +
              '  (x' + (hi/Math.max(.1,lo)).toFixed(1) + ')');
  for (const L of LVLS){
    await ev(l=>__VAL.setLvl(l), L); await wait(120);
    const f = await ev(()=>__VAL.foeStats);
    const ttk = rows.map(r => (f.ox / Math.max(.1, r['L'+L])));
    console.log('  Lv' + String(L).padEnd(3) + ' oxidizer ' + String(f.ox).padStart(4) + ' hp -> ' +
                Math.min(...ttk).toFixed(0) + 's best, ' + Math.max(...ttk).toFixed(0) + 's worst, ' +
                (ttk.reduce((a,b)=>a+b,0)/ttk.length).toFixed(0) + 's typical');
  }
  console.log('\nerrors:', errs.length ? errs.join('\n') : 'none');
  console.log(JSON.stringify(rows));
  await b.close();
})();
