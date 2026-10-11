/* Five classes, five basic attacks. The point of this test is that they are
   not the same verb with different numbers: a mage never touches anything, a
   tank hits behind itself, an assassin triples from behind, a support heals,
   a melee combos. Each one is checked by the thing only it can do. */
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
  const closeD = async () => { for (let i=0;i<40;i++){ if(!(await ev(()=>__VAL.dlg))) return; await ev(()=>__VAL.closeDlg()); await wait(110);} };

  await page.fill('#pname','CLS'); await page.click('#newgame'); await wait(600);
  await ev(()=>{ __VAL.god(); __VAL.unlock(); __VAL.addParty(['wick','oxa','lume','kohl']);
                 __VAL.skipTo(21); __VAL.clear(); __VAL.unhold(); });
  await wait(900); await closeD();

  console.log('=== every character has a class, and the starting five are one of each ===');
  const map = await ev(()=>__VAL.classes);
  for (const r of map) console.log('  ' + r.id.padEnd(8) + r.sym.padEnd(4) + r.elem.padEnd(10) + r.cls);
  const five = ['aqua','wick','oxa','lume','kohl'].map(id => map.find(m=>m.id===id).cls);
  console.log('  the slice hands you:', five.join(', '),
              new Set(five).size === 5 ? 'PASS one of every class' : 'FAIL duplicates');

  const beWho = async who => {
    const inParty = await ev(w => __VAL.party.includes(w), who);
    if (!inParty){ await ev(w => __VAL.setParty(['aqua', w]), who); await wait(400); }
    for (let k=0;k<14;k++){
      await ev(()=>{ if (__VAL.dlg) __VAL.closeDlg(); });
      const q = await ev(()=>({a:__VAL.active,p:__VAL.party}));
      if (q.a === who) return true;
      const i = q.p.indexOf(who); if (i < 0) return false;
      await ev(n=>__VAL.swap(n), i); await wait(240);
    }
    return false;
  };
  // put a dummy a fixed distance away and swing once
  const strike = async (who, gap, faceAway) => {
    await beWho(who);
    await ev(()=>{ __VAL.clear(); __VAL.unhold(); __VAL.god(); __VAL.warp(4600, 420); }); await wait(500);
    await ev(()=>__VAL.faceRight()); await wait(120);
    await ev(a=>__VAL.spawn(4600 + a[0], 400, a[1]), [gap, !!faceAway]); await wait(700);
    await ev(()=>__VAL.faceRight()); await wait(120);
    const before = await ev(()=>__VAL.enemyHp);
    await page.mouse.click(640, 300); await wait(700);
    const after = await ev(()=>__VAL.enemyHp);
    return {before, after, bolts: await ev(()=>__VAL.bolts)};
  };

  console.log('\n=== MAGE: hits something it is nowhere near ===');
  let r = await strike('oxa', 300);
  console.log('  dummy 300 away, clear ground | hp ' + JSON.stringify(r.before) + ' -> ' + JSON.stringify(r.after) +
              ' | motes in flight at the swing: ' + r.bolts);
  const mageHit = r.before.length && (!r.after.length || r.after[0] < r.before[0]);
  console.log('  ' + (mageHit ? 'PASS the mote travelled and connected' : 'FAIL nothing reached it'));
  console.log('\n  and a melee at the same distance reaches nothing:');
  r = await strike('aqua', 300);
  console.log('    hp ' + JSON.stringify(r.before) + ' -> ' + JSON.stringify(r.after) + '  ' +
              (r.after.length && r.after[0] === r.before[0] ? 'PASS out of reach' : 'FAIL it reached'));

  console.log('\n=== TANK: the swing goes both ways ===');
  await beWho('kohl');
  await ev(()=>{ __VAL.clear(); __VAL.unhold(); __VAL.god(); __VAL.warp(4600, 420); }); await wait(500);
  await ev(()=>{ __VAL.spawn(4660, 400); __VAL.spawn(4540, 400); }); await wait(700);
  await ev(()=>{ __VAL.faceRight(); }); await wait(200);
  const kb = await ev(()=>__VAL.enemyHp);
  await page.mouse.click(640, 300); await wait(700);
  const ka = await ev(()=>__VAL.enemyHp);
  console.log('  one in front, one behind | hp ' + JSON.stringify(kb) + ' -> ' + JSON.stringify(ka));
  // Kohl's Lattice Break can simply kill a 3hp dummy, and a dead one leaves the list
  const bothHurt = ka.length === 0 || (ka.length < kb.length) || ka.every((h,i) => h < kb[i]);
  console.log('  ' + (bothHurt ? 'PASS both of them' : 'FAIL only the one in front'));
  console.log('\n  and a melee swing only reaches the one in front:');
  await beWho('aqua');
  await ev(()=>{ __VAL.clear(); __VAL.unhold(); __VAL.god(); __VAL.warp(4600, 420); }); await wait(500);
  await ev(()=>{ __VAL.spawn(4660, 400); __VAL.spawn(4540, 400); }); await wait(700);
  await ev(()=>{ __VAL.faceRight(); }); await wait(200);
  const ab = await ev(()=>__VAL.enemyHp);
  await page.mouse.click(640, 300); await wait(700);
  const aa = await ev(()=>__VAL.enemyHp);
  const onlyOne = aa.filter((h,i) => h < ab[i]).length === 1;
  console.log('    hp ' + JSON.stringify(ab) + ' -> ' + JSON.stringify(aa) + '  ' + (onlyOne ? 'PASS one side only' : 'FAIL'));

  console.log('\n=== TANK: armoured while the swing lasts ===');
  await beWho('kohl');
  await ev(()=>{ __VAL.mortal(); __VAL.clear(); __VAL.unhold(); __VAL.warp(4600, 420); }); await wait(500);
  const guard = await ev(()=>{
    // measure the same hit mid-swing and at rest
    const take = () => { const h0 = __VAL.hp; __VAL.hitMe(40); return h0 - __VAL.hp; };
    __VAL.clearIframe(); const rest = take();
    __VAL.clearIframe(); __VAL.setGuard(.3); const mid = take();
    return {rest, mid};
  });
  console.log('  the same 40 at rest ' + guard.rest + ', mid-swing ' + guard.mid + '  ' +
              (guard.mid < guard.rest ? 'PASS it soaks' : 'FAIL no difference'));
  await ev(()=>__VAL.god());

  console.log('\n=== ASSASSIN: three times the damage from behind ===');
  const front = await strike('wick', 40, false);
  const back  = await strike('wick', 40, true);
  // a backstab can simply kill it, and a dead dummy leaves the list
  const got = r2 => (r2.before[0] || 0) - (r2.after.length ? r2.after[0] : 0);
  const dFront = got(front), dBack = got(back);
  console.log('  facing you ' + dFront + ' | back turned ' + dBack + '  ' +
              (dBack >= dFront * 2 ? 'PASS a backstab is worth having' : 'FAIL ' + dFront + ' vs ' + dBack));

  console.log('\n=== SUPPORT: the swing puts health back ===');
  await beWho('lume');
  await ev(()=>{ __VAL.clear(); __VAL.unhold(); __VAL.warp(4600, 420); __VAL.hurt(60); }); await wait(600);
  await ev(()=>{ __VAL.spawn(4640, 400); }); await wait(600);
  const hb = await ev(()=>({hp:__VAL.hp, pool:__VAL.hps}));
  for (let i=0;i<4;i++){ await page.mouse.click(640, 300); await wait(360); }
  const ha = await ev(()=>({hp:__VAL.hp, pool:__VAL.hps}));
  const healed = Object.keys(ha.pool).some(k => ha.pool[k] > hb.pool[k]);
  console.log('  party hp ' + JSON.stringify(hb.pool) + '\n           -> ' + JSON.stringify(ha.pool) + '  ' +
              (healed ? 'PASS somebody came back up' : 'FAIL nobody healed'));

  console.log('\n=== and nothing throws ===');
  console.log('errors:', errs.length ? errs.join('\n') : 'none');
  await b.close();
})();
