/* The report came back a second time, which means the SAVED sandbox file is
   the one being opened — it still carries the bad stock keys and the locked
   shutters. Forge exactly that file and load it. */
const GAME = 'file://' + require('path').resolve(__dirname, '..', 'valence.html');
const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch();
  const page = await b.newPage({ viewport: { width: 1280, height: 760 } });
  const errs=[]; page.on('pageerror', e=>errs.push(e.message));
  page.on('console', m => { const t=m.text();
    if (m.type()==='error' && !t.includes('ERR_TUNNEL') && !t.includes('Failed to load resource')) errs.push('C: '+t); });
  const ev=(f,a)=>page.evaluate(f,a), wait=ms=>page.waitForTimeout(ms);
  const P = () => ev(()=>({x:Math.round(__VAL.x), y:Math.round(__VAL.y)}));

  await page.goto(GAME); await wait(900);
  // the old, broken file, written exactly as version 30 wrote it
  await ev(()=>{
    const s = {
      v:1, beat:41,
      roster:['aqua','wick','oxa','lume','kohl','rust','vesper','tallow','corri','aurum'],
      party:['aqua','wick','oxa','lume'], active:0,
      hpPool:{}, stock:{aqua:3,wick:3,oxa:3,lume:3,kohl:3,rust:3,vesper:3,tallow:3,corri:3,aurum:3},
      xp:{}, lvl:{}, electrons:999, hplus:40, swapCount:0, pullCount:0, forcedPulls:[],
      discovered:[], talked:[], broken:[], doors:[], logs:[],
      map:true, seen:[], cp:{x:7000, y:-1106},
      nodes:[{x:7000,y:-1080,lit:true}],
      flare:true, bond:true, summon:true, ts:Date.now()
    };
    localStorage.setItem('valence.saves.v1', JSON.stringify({SANDBOX:s}));
  });
  await page.reload(); await wait(900);
  const btn = await page.$('[data-load="SANDBOX"]');
  console.log('old file on the title screen:', !!btn);
  await btn.click(); await wait(1600);

  console.log('loaded at', JSON.stringify(await P()));
  console.log('stock now:', JSON.stringify(await ev(()=>__VAL.stock)));
  console.log('shutters:', JSON.stringify(await ev(()=>__VAL.doorState)));

  await page.keyboard.press('KeyP'); await wait(700);
  const open = await ev(()=>__VAL.partyMenu);
  console.log('P opens the party menu:', open, open ? 'PASS' : 'FAIL');
  await page.screenshot({path:require('path').join(__dirname, 'sbx4.png')});
  if (open){ await page.keyboard.press('KeyP'); await wait(400); }

  const walk = async (key, label) => {
    await ev(()=>__VAL.god());
    const s0 = await P();
    await page.keyboard.down(key);
    const t0 = Date.now(); let far = 0;
    while (Date.now() - t0 < 8000){
      const p = await P(); far = Math.max(far, Math.abs(p.x - s0.x));
      if (far > 600) break;
      await page.keyboard.down('Space'); await wait(90); await page.keyboard.up('Space'); await wait(110);
    }
    await page.keyboard.up(key);
    console.log('  ' + label.padEnd(6) + 'travelled ' + Math.round(far) + '  ' + (far > 500 ? 'PASS' : 'FAIL boxed in'));
  };
  const sp = await ev(()=>({x:__VAL.x, y:__VAL.y}));
  await walk('KeyD','east');
  await ev(s=>__VAL.warp(s.x, s.y), sp); await wait(600);
  await walk('KeyA','west');

  console.log('\nerrors:', errs.length ? errs.join('\n') : 'none');
  await b.close();
})();
