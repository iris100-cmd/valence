/* Ten characters, twenty named moves. Each one is checked by the thing only
   it does — not by reading its own data back. */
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
  await page.click('#sandbox'); await wait(1500);
  const say = (n, ok, extra) => console.log('  ' + n.padEnd(34) + (extra||'') + '  ' + (ok ? 'PASS' : 'FAIL'));

  // a clean bench: flat ground, nothing else alive, one named character up
  const bench = async (who, dummies) => {
    await ev(w => { __VAL.setParty(['aqua', w]); }, who);
    await wait(350);
    for (let k=0;k<14;k++){
      const q = await ev(()=>({a:__VAL.active,p:__VAL.party}));
      if (q.a === who) break;
      await ev(n=>__VAL.swap(n), q.p.indexOf(who)); await wait(220);
    }
    await ev(()=>{ __VAL.god(); __VAL.clear(); __VAL.unhold(); __VAL.zap(); __VAL.warp(4600, 420); });
    await wait(450);
    await ev(()=>__VAL.faceRight()); await wait(80);
    for (const [dx, kind] of dummies) await ev(a=>__VAL.spawnKind(4600 + a[0], 400, a[1]), [dx, kind]);
    await wait(650);
    await ev(()=>{ __VAL.faceRight(); __VAL.readyHeavy(); }); await wait(100);
    return ev(()=>__VAL.active);
  };
  const click = async (ms) => { await page.mouse.click(640, 300); await wait(ms || 700); };
  const rclick = async (ms) => { await page.mouse.click(640, 300, {button:'right'}); await wait(ms || 900); };

  console.log('=== WICK — Feint confuses, Vanishing Act goes through ===');
  await bench('wick', [[60,'radical']]);
  let conf = 0;
  for (let i=0;i<14;i++){ await ev(()=>__VAL.healAll()); await click(260);
    if ((await ev(()=>__VAL.statusOf(0))).confuse > 0){ conf++; break; } }
  say('Feint can confuse', conf > 0, 'in ' + 14 + ' swings');
  await bench('wick', [[120,'radical'],[200,'radical']]);
  const wx0 = await ev(()=>__VAL.x);
  const wh0 = await ev(()=>__VAL.enemyHp);
  await rclick(1200);
  const wst = await ev(()=>({x:__VAL.x, hp:__VAL.enemyHp}));
  const passedBoth = wst.hp.length === wh0.length && wst.hp.every((h,i)=>h < wh0[i]);
  say('Vanishing Act passes through', wst.x > wx0 + 140 && passedBoth,
      'moved ' + Math.round(wst.x - wx0) + ', hp ' + JSON.stringify(wh0) + ' -> ' + JSON.stringify(wst.hp));

  console.log('\n=== OXA — the ball burns what burns, the cloud lingers ===');
  await bench('oxa', [[260,'drifter']]);
  await click(900);
  say('O2 Ball sets a drifter alight', (await ev(()=>__VAL.statusOf(0))).burn > 0);
  await bench('oxa', [[90,'radical']]);
  const ob = await ev(()=>__VAL.enemyHp);
  await rclick(300);
  const zonesNow = await ev(()=>__VAL.zones);
  await wait(2200);
  const oa = await ev(()=>__VAL.enemyHp);
  say('Ozone Cloud keeps hurting', zonesNow > 0 && (!oa.length || oa[0] < ob[0]),
      zonesNow + ' zone, hp ' + JSON.stringify(ob) + '->' + JSON.stringify(oa));

  console.log('\n=== LUME — both of hers heal the party ===');
  await bench('lume', [[60,'radical']]);
  await ev(()=>__VAL.hurtAll(.5)); await wait(200);
  const lb0 = await ev(()=>__VAL.hps);
  await click(700);
  const lb1 = await ev(()=>__VAL.hps);
  say('Settle heals everyone', Object.keys(lb1).some(k => lb1[k] > lb0[k]));
  await ev(()=>__VAL.hurtAll(.5)); await wait(200);
  const lc0 = await ev(()=>({hp:__VAL.hps, dmg:__VAL.buffs.dmg}));
  await rclick(700);
  const lc1 = await ev(()=>({hp:__VAL.hps, dmg:__VAL.buffs.dmg}));
  say('Stabilisation heals and buffs', lc1.dmg > lc0.dmg && Object.keys(lc1.hp).some(k => lc1.hp[k] > lc0.hp[k]),
      'dmg x' + lc1.dmg);

  console.log('\n=== KOHL — Strong Bonds raises the party\'s defence ===');
  await bench('kohl', [[60,'radical']]);
  const kb = await ev(()=>__VAL.buffs.def);
  await rclick(600);
  const ka = await ev(()=>({def:__VAL.buffs.def, red:__VAL.buffs.redirect}));
  say('Strong Bonds', ka.def > kb, 'def x' + ka.def + ', bonded to ' + ka.red);

  console.log('\n=== RUST — Flake Off trades almost all of him for damage ===');
  await bench('rust', [[60,'radical']]);
  await ev(()=>__VAL.mortal()); await wait(200);
  const rb = await ev(()=>({hp:__VAL.hp, dmg:__VAL.buffs.dmg}));
  await rclick(700);
  const ra = await ev(()=>({hp:__VAL.hp, dmg:__VAL.buffs.dmg}));
  say('Flake Off', ra.hp < rb.hp * .3 && ra.dmg > rb.dmg, rb.hp + ' -> ' + ra.hp + ' hp, dmg x' + ra.dmg);
  await ev(()=>__VAL.god());

  console.log('\n=== VESPER — a laser you aim, and one in every direction ===');
  await bench('vesper', [[300,'drifter']]);
  const vb = await ev(()=>__VAL.enemyHp);
  // aim at the dummy properly: world -> logical -> window pixels
  const aim = await ev(()=>{
    const e = __VAL.enemyBoxes[0];
    return {lx: e.x + e.w/2 - __VAL.camX, ly: e.y + e.h/2 - __VAL.camY};
  });
  const px = aim.lx * 1280/960, py = aim.ly * 720/540 + 20;
  await page.mouse.move(px, py); await wait(160);
  await page.mouse.click(px, py); await wait(600);
  const va = await ev(()=>({hp:__VAL.enemyHp, st:__VAL.statusOf(0)}));
  say('Sign Flash reaches 300 and burns', (!va.hp.length || va.hp[0] < vb[0]) && (!va.hp.length || va.st.burn > 0));
  await bench('vesper', [[-120,'radical'],[120,'radical']]);
  const lb2 = await ev(()=>__VAL.enemyHp);
  await rclick(700);
  const la2 = await ev(()=>__VAL.enemyHp);
  say('Look At Me hits all round', la2.length < 2 || la2.every((h,i)=>h<lb2[i]),
      JSON.stringify(lb2) + ' -> ' + JSON.stringify(la2));

  console.log('\n=== TALLOW — the flask, and he does not burn ===');
  await bench('tallow', [[70,'radical']]);
  await ev(()=>__VAL.mortal()); await wait(200);
  const tb = await ev(()=>({hp:__VAL.hp, e:__VAL.enemyHp}));
  await page.mouse.down({button:'right'}); await wait(120); await page.mouse.up({button:'right'});
  await wait(900);
  const ta = await ev(()=>({hp:__VAL.hp, e:__VAL.enemyHp}));
  say('Flashpoint costs him health', ta.hp < tb.hp, tb.hp + ' -> ' + ta.hp);
  const burnT = await ev(()=>{ __VAL.burnMe(); return __VAL.myStatus().burn || 0; });
  say('and he does not burn', !burnT);
  await ev(()=>__VAL.god());

  console.log('\n=== AURUM — immune to everything, and silences a room ===');
  await bench('aurum', [[70,'radical'],[150,'radical']]);
  const aimm = await ev(()=>{ __VAL.burnMe(); __VAL.freezeMe(); const m = __VAL.myStatus(); return (m.burn||0)+(m.freeze||0); });
  say('immune to all status', !aimm);
  await rclick(700);
  const sil = await ev(()=>__VAL.statusOf(0).unreact || 0);
  say('The Silence lands', sil > 0);
  // and nobody else can touch a silenced enemy
  await ev(()=>{ const q=__VAL.party; __VAL.swap(q.indexOf('aqua')); }); await wait(400);
  const sb = await ev(()=>__VAL.enemyHp);
  await ev(()=>__VAL.warp(4640, 420)); await wait(300);
  await click(600);
  const sa = await ev(()=>__VAL.enemyHp);
  say('and only Aurum can break it', JSON.stringify(sa) === JSON.stringify(sb), JSON.stringify(sb)+' -> '+JSON.stringify(sa));

  console.log('\n=== CORRI — steals health out of the damage she deals ===');
  await bench('corri', [[70,'radical']]);
  await ev(()=>__VAL.hurtAll(.5)); await wait(250);
  const cb = await ev(()=>__VAL.hps);
  await click(700);
  const ca = await ev(()=>__VAL.hps);
  say('Charge heals from damage', Object.keys(ca).some(k => ca[k] > cb[k]));
  await bench('corri', [[90,'radical']]);
  await rclick(400);
  const armed = await ev(()=>__VAL.zoneArm);
  await wait(3600);
  const lit = await ev(()=>({arm:__VAL.zoneArm, hp:__VAL.enemyHp}));
  say('Thermal Runaway lights after 3s', armed > 0 && lit.arm <= 0, 'armed ' + armed + ' -> ' + lit.arm);

  console.log('\nerrors:', errs.length ? errs.join('\n') : 'none');
  await b.close();
})();
