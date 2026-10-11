/* THE HONEST TEST
   A damage-per-second table says nothing about whether a fight is fair. So:
   the real arena, the real boss, no god mode, and a bot that plays about as
   well as somebody paying attention — close the distance, swing, back off
   and jump when the boss winds up. Run it several times, because one win
   proves nothing and one loss proves nothing. */
const GAME = 'file://' + require('path').resolve(__dirname, '..', 'valence.html');
const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch();
  const page = await b.newPage({ viewport: { width: 1280, height: 760 } });
  const errs=[]; page.on('pageerror', e=>errs.push(e.message));
  page.on('console', m => { const t=m.text();
    if (m.type()==='error' && !t.includes('ERR_TUNNEL') && !t.includes('Failed to load resource')) errs.push('C: '+t); });
  const ev=(f,a)=>page.evaluate(f,a), wait=ms=>page.waitForTimeout(ms);
  await page.goto((process.env.BUILD ? 'file://' + require('path').resolve(__dirname, '..', process.env.BUILD + '.html') : GAME)); await wait(900);
  await page.click('#sandbox'); await wait(1600);

  const beWho = async who => {
    await ev(w => __VAL.setParty([w]), who); await wait(300);
    for (let k=0;k<10;k++){
      const q = await ev(()=>({a:__VAL.active,p:__VAL.party}));
      if (q.a === who) return true;
      const i = q.p.indexOf(who); if (i < 0) return false;
      await ev(n=>__VAL.swap(n), i); await wait(200);
    }
    return false;
  };

  let held = null;
  const hold = async k => { if (held === k) return; if (held) await page.keyboard.up(held);
                            held = k; if (k) await page.keyboard.down(k); };

  const fight = async (who, lvl, which) => {
    /* If the last fight ended in a death, the respawn is still pending: heal
       the party now and the death still lands a moment later, putting the
       next fighter back at the checkpoint ~1,900px from the arena. That is
       what made Oxa "do no damage to Brine in 100s" after Aqua died to the
       Oxidizer — alone, she wins in 25s. Wait the death out first. */
    for (let i = 0; i < 40 && (await ev(()=>__VAL.hp)) <= 0; i++) await wait(100);
    await beWho(who);
    await ev(l=>__VAL.setLvl(l), lvl); await wait(200);
    await ev(()=>{ __VAL.clear(); __VAL.dropBoss(); __VAL.unhold(); __VAL.zap(); __VAL.healAll(); });
    await wait(250);
    const spot = which === 'brine' ? [8200, -1140] : [5200, 398];
    await ev(a=>{ __VAL.warp(a[0] - 260, a[1]); __VAL.summonBoss(a[2]); },
             [spot[0], spot[1], which]);
    await wait(500);
    const t0 = Date.now();
    let lowest = 1, hits = 0, lastHp = await ev(()=>__VAL.hp);
    let out = 'TIMED OUT';
    while (Date.now() - t0 < 100000){
      const s = await ev(()=>({hp:__VAL.hp, max:__VAL.maxhp, x:__VAL.x, g:__VAL.grounded,
                               b:__VAL.boss, warns:__VAL.warns.filter(w=>!w.fired).length}));
      if (!s.b || s.b.dead){ out = 'WON'; break; }
      if (s.hp <= 0){ out = 'DIED'; break; }
      if (s.hp < lastHp){ hits++; } lastHp = s.hp;
      lowest = Math.min(lowest, s.hp / s.max);
      const bx = await ev(()=>__VAL.bossX);
      const gap = bx - (s.x + 11);
      // anything that is not 'idle' is a wind-up: get out of the way and
      // jump, which is what the fight is actually asking you to do
      const windup = s.b.state !== 'idle' || s.warns > 0;
      if (windup){
        if (Math.abs(gap) < 340){
          await hold(gap > 0 ? 'KeyA' : 'KeyD');
          if (s.g){ await page.keyboard.down('Space'); await wait(70); await page.keyboard.up('Space'); }
          await wait(120);
        } else { await hold(null); await wait(110); }
        continue;
      }
      /* stand at arm's length, not inside it. The boss is 62 wide and
         touching it costs 25 a second, so closing all the way to its centre
         means paying contact damage for every swing — the band between
         "close enough to reach" and "close enough to be standing in it" is
         where the fight is actually fought. */
      const STAND = 78;
      if (Math.abs(gap) > STAND + 14){ await hold(gap > 0 ? 'KeyD' : 'KeyA'); await wait(80); continue; }
      if (Math.abs(gap) < STAND - 14){ await hold(gap > 0 ? 'KeyA' : 'KeyD'); await wait(80); continue; }
      await hold(null);
      await page.mouse.click(640, 300); await wait(55);
      if (await ev(()=>__VAL.heavyReady)){ await page.mouse.click(640, 300, {button:'right'}); await wait(80); }
    }
    await hold(null);
    const secs = (Date.now() - t0)/1000;
    const end = await ev(()=>({hp:__VAL.hp, max:__VAL.maxhp, b:__VAL.boss}));
    return {out, secs, lowest, hits, left: end.max ? end.hp/end.max : 0,
            bossLeft: end.b ? end.b.hp/end.b.max : 0};
  };

  const PLAN = (process.env.PLAN || 'aqua:5:ox,kohl:5:ox,wick:5:ox,aqua:12:ox,oxa:12:brine,aqua:12:brine')
                 .split(',').map(t => t.split(':'));
  for (const [who, lvlS, which] of PLAN){
    const lvl = +lvlS;
    {
      const r = await fight(who, lvl, which);
      console.log('  ' + (who + ' Lv' + lvl).padEnd(11) + (which === 'ox' ? 'OXIDIZER' : 'BRINE   ') + '  ' +
                  r.out.padEnd(10) + r.secs.toFixed(0) + 's  ' +
                  'took ' + String(r.hits).padStart(2) + ' blows, dropped to ' +
                  (r.lowest*100).toFixed(0) + '% ' +
                  (r.out === 'WON' ? '(finished on ' + (r.left*100).toFixed(0) + '%)'
                                   : '(boss on ' + (r.bossLeft*100).toFixed(0) + '%)'));
    }
  }
  console.log('\nerrors:', errs.length ? errs.join('\n') : 'none');
  await b.close();
})();
