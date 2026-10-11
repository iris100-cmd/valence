/* Stand on the High Road with the cutters running and watch the camera.
   Nothing but the beams is happening, so any shake at all is theirs. */
const GAME = 'file://' + require('path').resolve(__dirname, '..', 'valence.html');
const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch();
  const page = await b.newPage({ viewport: { width: 1280, height: 760 } });
  const errs=[]; page.on('pageerror', e=>errs.push(e.message));
  const ev=(f,a)=>page.evaluate(f,a), wait=ms=>page.waitForTimeout(ms);
  await page.goto(GAME); await wait(900);
  await page.click('#sandbox'); await wait(1600);
  // out on the walkway, immortal, nothing else alive
  await ev(()=>{ __VAL.god(); __VAL.clear(); __VAL.unhold(); __VAL.warp(7600, -896); });
  await wait(700);

  /* Watch for KICKS, not for a non-zero reading: shake decays over its own
     duration, so a tail from something that happened before the watch began
     is not the lasers. A kick is the value going UP. */
  await ev(()=>__VAL.calmCamera()); await wait(400);
  let peak = 0, kicks = 0, n = 0, fires = 0, lastOn = 0, prev = 0;
  for (let i = 0; i < 180; i++){
    const s = await ev(()=>({shake:__VAL.shakeNow, on:__VAL.cutters.filter(c=>c.on).length}));
    peak = Math.max(peak, s.shake);
    if (s.shake > prev + .05) kicks++;
    prev = s.shake;
    if (s.on > lastOn) fires += s.on - lastOn;
    lastOn = s.on; n++;
    await wait(55);
  }
  console.log('  over ' + (n*55/1000).toFixed(1) + 's standing still on the High Road:');
  console.log('    beams that lit in that time: ' + fires);
  console.log('    times the camera was kicked:  ' + kicks);
  console.log('    worst shake seen:             ' + peak.toFixed(2) + '  (a hit is 9, the old beam kick was 3)');
  console.log('  ' + (kicks === 0 && peak < 1 ? 'PASS the camera is still' : 'FAIL still shaking'));

  console.log('\n=== but getting cut still kicks, like any other hit ===');
  await ev(()=>{ __VAL.mortal(); __VAL.calmCamera(); __VAL.cutterAll(true); __VAL.cutterFreeze(true); });
  const mid = await ev(()=>__VAL.cutterMid(0));
  await ev(m=>__VAL.warp(m.x - 11, m.y - 13), mid);
  let hitPeak = 0, hp = null;
  for (let i = 0; i < 30; i++){                    // sample THROUGH the hit, not after it
    const s = await ev(()=>({shake:__VAL.shakeNow, hp:__VAL.hp, max:__VAL.maxhp}));
    hitPeak = Math.max(hitPeak, s.shake); hp = s;
    await wait(40);
  }
  console.log('  stood in a live beam -> hp ' + hp.hp + '/' + hp.max + ', peak shake ' + hitPeak.toFixed(1) +
              '  ' + (hitPeak > 4 ? 'PASS the hit still registers' : 'FAIL no feedback at all'));
  await ev(()=>{ __VAL.cutterFreeze(false); __VAL.cutterAll(false); __VAL.god(); });

  console.log('\nerrors:', errs.length ? errs.join('\n') : 'none');
  await b.close();
})();
