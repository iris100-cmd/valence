/* The sandbox is only useful if you can actually stand up in it: open the
   party menu, and walk out of the spot it drops you in — both ways. */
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
  const P = () => ev(()=>({x:Math.round(__VAL.x), y:Math.round(__VAL.y), g:__VAL.grounded}));

  console.log('=== where it drops you ===');
  console.log('  ', JSON.stringify(await P()));
  console.log('   dialogue up:', await ev(()=>__VAL.dlg), '| hold:', await ev(()=>!!__VAL.held));

  console.log('\n=== P opens the party menu ===');
  await page.keyboard.press('KeyP'); await wait(600);
  let open = await ev(()=>__VAL.partyMenu);
  console.log('   after one P:', open, open ? 'PASS' : 'FAIL');
  if (open){ await page.keyboard.press('KeyP'); await wait(400);
    console.log('   and closes again:', !(await ev(()=>__VAL.partyMenu)) ? 'PASS' : 'FAIL'); }
  console.log('   roster', (await ev(()=>__VAL.roster)).length, '| party', JSON.stringify(await ev(()=>__VAL.party)));

  console.log('\n=== B and G too ===');
  await page.keyboard.press('KeyB'); await wait(500);
  console.log('   bond menu:', await ev(()=>__VAL.bondMenu !== undefined ? __VAL.bondMenu : 'n/a'));
  await page.keyboard.press('Escape'); await wait(300);
  await page.keyboard.press('KeyG'); await wait(500);
  console.log('   summon menu:', await ev(()=>__VAL.summonMenu));
  await page.keyboard.press('KeyG'); await wait(400);

  console.log('\n=== and you can walk out of there ===');
  const walk = async (key, label) => {
    await ev(()=>{ __VAL.god(); });
    const s0 = await P();
    await page.keyboard.down(key);
    const t0 = Date.now(); let far = 0;
    while (Date.now() - t0 < 9000){
      const p = await P(); far = Math.max(far, Math.abs(p.x - s0.x));
      if (far > 700) break;
      // hop over anything in the way
      await page.keyboard.down('Space'); await wait(90); await page.keyboard.up('Space'); await wait(120);
    }
    await page.keyboard.up(key);
    const p = await P();
    console.log('   ' + label.padEnd(8) + JSON.stringify(s0) + ' -> ' + JSON.stringify(p) +
                ' | travelled ' + Math.round(far) + '  ' + (far > 500 ? 'PASS' : 'FAIL boxed in'));
    return far > 500;
  };
  const sp = await ev(()=>({x:__VAL.x, y:__VAL.y}));
  const east = await walk('KeyD', 'east');
  await ev(s=>__VAL.warp(s.x, s.y), sp); await wait(600);
  const west = await walk('KeyA', 'west');

  console.log('\n=== the shutters ===');
  console.log('  ', JSON.stringify(await ev(()=>__VAL.doorState ? __VAL.doorState : 'no probe')));

  console.log('\nerrors:', errs.length ? errs.join('\n') : 'none');
  await page.screenshot({path:require('path').join(__dirname, 'sbx2.png')});
  await b.close();
})();
