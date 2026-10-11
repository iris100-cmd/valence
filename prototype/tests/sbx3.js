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
  await page.click('#sandbox'); await wait(1700);

  await page.keyboard.press('KeyP'); await wait(700);
  await page.screenshot({path:require('path').join(__dirname, 'sbx-party.png')});
  console.log('party panel open:', await ev(()=>__VAL.partyMenu));
  // can you field anyone off the bench
  await page.click('[data-add="aurum"]'); await wait(300);
  await page.click('[data-add="lume"]'); await wait(300);
  console.log('after clicking lume out and aurum in ->', JSON.stringify(await ev(()=>__VAL.party)));
  await page.keyboard.press('KeyP'); await wait(400);

  console.log('\nloose atoms:', JSON.stringify(await ev(()=>__VAL.stock)));
  await page.keyboard.press('KeyB'); await wait(700);
  await page.screenshot({path:require('path').join(__dirname, 'sbx-bond.png')});
  const bl = await ev(()=>__VAL.bondList ? __VAL.bondList : null);
  console.log('bond menu open:', await ev(()=>__VAL.bondMenu));
  await page.keyboard.press('Enter'); await wait(900);
  console.log('after bonding -> form', await ev(()=>__VAL.form), '| electrons', await ev(()=>__VAL.electrons));
  console.log('\nerrors:', errs.length ? errs.join('\n') : 'none');
  await b.close();
})();
