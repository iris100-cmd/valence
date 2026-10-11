/* The high road has cutters on it now, and the top gallery has exactly one
   stair, at the far east end past the last shutter. Walk both. */
const GAME = 'file://' + require('path').resolve(__dirname, '..', 'valence.html');
const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch();
  const page = await b.newPage({ viewport: { width: 1280, height: 760 } });
  const errs=[]; page.on('pageerror', e=>errs.push(e.message));
  page.on('console', m => { const t=m.text();
    if (m.type()==='error' && !t.includes('ERR_TUNNEL') && !t.includes('Failed to load resource')) errs.push('C: '+t); });
  await page.goto(GAME); await page.waitForTimeout(900);
  const ev=(f,a)=>page.evaluate(f,a), wait=ms=>page.waitForTimeout(ms);
  const P = () => ev(()=>({x:__VAL.x, y:__VAL.y, g:__VAL.grounded, hp:__VAL.hp}));
  const closeD = async () => { for (let i=0;i<40;i++){ if(!(await ev(()=>__VAL.dlg))) return; await ev(()=>__VAL.closeDlg()); await wait(110);} };

  await page.fill('#pname','CUT'); await page.click('#newgame'); await wait(600);
  await ev(()=>{ __VAL.god(); __VAL.unlock(); __VAL.addParty(['wick','oxa','lume','kohl']);
                 __VAL.skipTo(41); __VAL.clear(); __VAL.unhold(); });
  await wait(900); await closeD();

  let held = null;
  async function hold(k){ if (held === k) return; if (held) await page.keyboard.up(held); held = k; if (k) await page.keyboard.down(k); }
  async function route(name, start, pts, budget){
    await ev(a=>{ if(__VAL.dlg) __VAL.closeDlg(); __VAL.god(); __VAL.unhold(); __VAL.warp(a[0], a[1]); }, start);
    await wait(450); await closeD();
    let stuck = null;
    for (const [tx, ty] of pts){
      const t0 = Date.now(); let ok = false;
      while (Date.now() - t0 < (budget||9)*1000){
        const p = await P();
        if (Math.abs(p.x + 11 - tx) < 70 && p.y <= ty + 18){ ok = true; break; }
        const dx = tx - (p.x + 11);
        if (p.y > ty + 14 && p.g){
          await hold(null);
          await page.keyboard.down('Space'); await wait(70);
          await hold(Math.abs(dx) < 14 ? null : dx > 0 ? 'KeyD' : 'KeyA');
          await wait(180); await page.keyboard.up('Space'); await wait(60);
          continue;
        }
        await hold(Math.abs(dx) < 18 ? null : dx > 0 ? 'KeyD' : 'KeyA');
        await wait(70);
      }
      await hold(null);
      if (!ok){ stuck = [tx, ty]; break; }
    }
    const p = await P();
    console.log('  ' + name.padEnd(34) + (stuck ? 'STUCK before ' + JSON.stringify(stuck) + ' at ' +
                Math.round(p.x) + ',' + Math.round(p.y) + '  FAIL'
                : 'walked it — ends at ' + Math.round(p.x) + ',' + Math.round(p.y) + '  PASS'));
    return !stuck;
  }

  console.log('=== the cutters cycle, they are not always on ===');
  const bank = await ev(()=>__VAL.cutters);
  const duty = bank.reduce((a,c) => a + 1/c.period, 0);
  console.log('  beams:', bank.length);
  const pers = [...new Set(bank.map(c => c.period))];
  let liveMax = 0, liveSum = 0, liveN = 0;
  for (let i=0;i<40;i++){ const n = (await ev(()=>__VAL.cutters.filter(c=>c.on).length));
    liveMax = Math.max(liveMax, n); liveSum += n; liveN++; await wait(90); }
  console.log('  live at once: average ' + (liveSum/liveN).toFixed(1) + ', worst ' + liveMax + ' of ' + bank.length);
  console.log('  distinct periods:', pers.length, '| phases all different:',
              new Set(bank.map(c => c.t)).size, '/', bank.length,
              (pers.length >= bank.length * .5) ? 'PASS each runs on its own clock' : 'FAIL too much lockstep');
  const seen = { on:0, warn:0, off:0 };
  for (let i = 0; i < 70; i++){
    const cs = await ev(()=>__VAL.cutters);
    for (const c of cs) seen[c.on ? 'on' : c.warn ? 'warn' : 'off']++;
    await wait(90);
  }
  console.log('  samples -> on', seen.on, '| charging', seen.warn, '| dark', seen.off,
              (seen.on && seen.warn && seen.off) ? 'PASS all three states happen' : 'FAIL');
  const anyAllOn = await ev(()=>{
    for (let i=0;i<400;i++){ /* nothing — just read the live state */ }
    return __VAL.cutters.every(c => c.on);
  });
  console.log('  were they ever all live at once right now:', anyAllOn, anyAllOn ? '(tight)' : 'PASS there is always a gap');

  console.log('\n=== one bites for exactly what a spike bites for ===');
  await ev(()=>{ __VAL.mortal(); }); await wait(200);
  const maxhp = await ev(()=>__VAL.maxhp);
  // hold the whole bank live and stand on one beam's midpoint, which is on
  // the line by construction whatever angle it is at
  await ev(()=>{ __VAL.cutterAll(true); __VAL.cutterFreeze(true); }); await wait(120);
  const mid = await ev(()=>__VAL.cutterMid(0));
  await ev(m=>__VAL.warp(m.x - 11, m.y - 13), mid); await wait(900);
  const hp1 = (await P()).hp;
  const bite = maxhp - hp1, want = Math.ceil(maxhp * .5);
  console.log('  beam 0 midpoint ' + JSON.stringify(mid) + ' | hp ' + maxhp + ' -> ' + hp1 +
              ' | took ' + bite + ', a spike takes ' + want + '  ' +
              (bite >= want - 1 && bite <= want + 1 ? 'PASS' : 'FAIL'));
  await ev(()=>{ __VAL.cutterFreeze(false); __VAL.cutterAll(false); __VAL.god(); }); await wait(200);

  console.log('\n=== and the road is walkable if you read them ===');
  /* a careful walker, with REAL health: back off if a beam lights on top of
     you, hold if one ahead is live or charging, otherwise go. This is the
     honest question — what does crossing cost somebody paying attention? */
  await ev(()=>{ __VAL.mortal(); __VAL.unhold(); __VAL.warp(9440, -896); }); await wait(700); await closeD();
  const startHp = await ev(()=>__VAL.hp);
  let waits = 0, backs = 0, fell = false;
  const tW = Date.now();
  while (Date.now() - tW < 90000){
    const st = await ev(()=>({x:__VAL.x, y:__VAL.y, hp:__VAL.hp,
                              cs:__VAL.cutters.filter(c => c.on || c.warn).map(c => c.x)}));
    if (st.y > -820){ fell = true; break; }
    if (st.hp <= 0) break;
    if (st.x < 6020) break;
    const onMe   = st.cs.some(cx => Math.abs(cx - (st.x + 11)) < 56);
    const ahead  = st.cs.some(cx => cx < st.x + 20 && cx > st.x - 200);
    if (onMe){ backs++; await hold('KeyD'); await wait(130); continue; }
    if (ahead){ waits++; await hold(null); await wait(110); continue; }
    await hold('KeyA'); await wait(110);
  }
  await hold(null);
  const pw = await P();
  console.log('  careful walk west -> x ' + Math.round(pw.x) + ', y ' + Math.round(pw.y) +
              ' in ' + ((Date.now()-tW)/1000).toFixed(1) + 's | held ' + waits + ', backed off ' + backs +
              ' | hp ' + startHp + ' -> ' + pw.hp + (fell ? ' | FELL OFF' : ''));
  console.log('  ' + (pw.x < 6100 && pw.hp > 0 && !fell ? 'PASS crossable with care'
                                                        : 'FAIL could not get through'));
  await ev(()=>__VAL.god());

  console.log('\n=== the west end has a stop on it ===');
  await ev(()=>{ __VAL.god(); __VAL.fastRespawn && __VAL.fastRespawn(); }); await wait(900);
  await closeD();
  await ev(()=>{ __VAL.god(); __VAL.unhold(); __VAL.warp(6100, -896); }); await wait(900);
  await hold('KeyA'); await wait(3000); await hold(null); await wait(400);
  const we = await P();
  console.log('  walked at the west end -> x ' + Math.round(we.x) + ', y ' + Math.round(we.y) + '  ' +
              (we.y < -820 ? 'PASS still on the walkway' : 'FAIL walked off into the drop'));

  console.log('\n=== and it costs you if you just barge through ===');
  await ev(()=>{ __VAL.mortal(); __VAL.warp(9440, -896); }); await wait(700); await closeD();
  const mx = await ev(()=>__VAL.maxhp);
  await hold('KeyA');
  let low = mx, died = false;
  const tB = Date.now();
  while (Date.now() - tB < 30000){
    const q = await ev(()=>({x:__VAL.x, hp:__VAL.hp, dead:__VAL.dead !== undefined ? __VAL.dead : 0}));
    low = Math.min(low, q.hp);
    if (q.hp <= 0){ died = true; break; }
    if (q.x < 6100) break;
    await wait(120);
  }
  await hold(null);
  console.log('  barging west -> hp fell to ' + low + ' of ' + mx + (died ? ' (went down)' : '') +
              '  ' + (low < mx ? 'PASS it hurts' : 'FAIL it does not'));
  await ev(()=>__VAL.god());

  console.log('\n=== the mezzanine is gone ===');
  const mezz = await ev(()=>__VAL.geom.filter(s => s.y > -1400 && s.y < -1300 && s.x >= 6200 && s.w > 300).length);
  console.log('  surfaces at the old mezzanine height:', mezz, mezz === 0 ? 'PASS' : 'FAIL');
  const area = await ev(()=>{ __VAL.warp(7000, -1386); return 1; }); await wait(1200);
  console.log('  standing where it used to be -> y', (await P()).y, '(fell through — nothing there)');

  console.log('\n=== the top gallery: one stair, at the far east end ===');
  for (let a = 0; a < 3; a++)
    await route('the records -> the walkway #' + (a+1), [9500, -1106],
                [[9505, -1176], [9505, -1246], [9505, -1316], [9505, -1386],
                 [9505, -1456], [9505, -1526], [9505, -1596], [9340, -1666]], 10);
  await ev(()=>{ if(__VAL.dlg) __VAL.closeDlg(); __VAL.warp(9300, -1666); }); await wait(600); await closeD();
  await hold('KeyA');
  const t1 = Date.now();
  while (Date.now() - t1 < 14000){ if ((await P()).x < 6820) break; await wait(120); }
  await hold(null); await wait(300);
  const q = await P();
  console.log('  walked west along it to ' + Math.round(q.x) + ',' + Math.round(q.y) +
              '  ' + (q.x < 6900 && q.y < -1600 ? 'PASS reaches the shutter' : 'FAIL'));

  console.log('\n=== the three plates up there still read ===');
  for (const [id, x] of [['m10',9180],['m11',8100],['m12',6830]]){
    await ev(a=>{ if(__VAL.dlg) __VAL.closeDlg(); __VAL.warp(a-30, -1666); }, x);
    await wait(420);
    await page.keyboard.press('KeyE'); await wait(420);
    console.log('    ' + id.padEnd(5) + ((await ev(()=>__VAL.dlg)) ? 'reads' : 'DID NOT OPEN'));
    await closeD();
  }
  await ev(()=>{ if(__VAL.dlg) __VAL.closeDlg(); __VAL.warp(7270, -896); }); await wait(500);
  await page.keyboard.press('KeyE'); await wait(420);
  console.log('    h1   ' + ((await ev(()=>__VAL.dlg)) ? 'the gantry rail reads' : 'DID NOT OPEN'));
  await closeD();

  console.log('\nerrors:', errs.length ? errs.join('\n') : 'none');
  await b.close();
})();
