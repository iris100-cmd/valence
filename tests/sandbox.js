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
  const st = await ev(()=>({st:__VAL.state, beat:__VAL.beat, roster:__VAL.roster.length,
                            e:__VAL.electrons, hp:__VAL.hplus, map:__VAL.hasMap,
                            x:__VAL.x, y:__VAL.y, party:__VAL.party, disc:__VAL.discovered.length}));
  console.log('sandbox ->', JSON.stringify(st));
  console.log('  roster', st.roster === 10 ? 'PASS all ten' : 'FAIL ' + st.roster);
  console.log('  electrons', st.e >= 900 ? 'PASS' : 'FAIL');
  console.log('  compounds known', st.disc, st.disc >= 4 ? 'PASS' : 'FAIL');
  await page.screenshot({path:require('path').join(__dirname, 'sandbox.png')});
  // and it saves like a normal file
  await ev(()=>__VAL.save()); await wait(400);
  await page.goto(GAME); await wait(900);
  const btn = await page.$('[data-load="SANDBOX"]');
  console.log('  shows on the title screen:', !!btn, btn ? 'PASS' : 'FAIL');
  if (btn){ await btn.click(); await wait(1400);
    console.log('  reloaded ->', JSON.stringify(await ev(()=>({roster:__VAL.roster.length, e:__VAL.electrons, beat:__VAL.beat})))); }
  console.log('errors:', errs.length ? errs.join('\n') : 'none');
  await b.close();
})();
