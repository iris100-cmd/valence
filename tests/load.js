const GAME = 'file://' + require('path').resolve(__dirname, '..', 'valence.html');
const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch();
  const page = await b.newPage({ viewport: { width: 1280, height: 760 } });
  const errs=[]; page.on('pageerror', e=>errs.push(e.message));
  page.on('console', m => { if (m.type()==='error' && !m.text().includes('ERR_TUNNEL') && !m.text().includes('Failed to load resource')) errs.push('C: '+m.text()); });
  await page.goto(GAME); await page.waitForTimeout(1200);
  await page.fill('#pname','LOAD'); await page.click('#newgame'); await page.waitForTimeout(1500);
  console.log('state', await page.evaluate(()=>({st:__VAL.state, x:__VAL.x, beat:__VAL.beat, cut:__VAL.cutters.length})));
  console.log('errors:', errs.length ? errs.join('\n') : 'none');
  await b.close();
})();
