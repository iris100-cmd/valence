const GAME = 'file://' + require('path').resolve(__dirname, '..', 'valence.html');
const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch();
  const page = await b.newPage({ viewport: { width: 1280, height: 760 } });
  const errs = [];
  page.on('pageerror', e => errs.push(e.message));
  page.on('console', m => { const t = m.text();
    if (m.type()==='error' && !t.includes('ERR_TUNNEL') && !t.includes('Failed to load resource')) errs.push('C: '+t); });
  await page.goto(GAME);
  await page.waitForTimeout(900);
  const ev = (f,a) => page.evaluate(f,a);
  const wait = ms => page.waitForTimeout(ms);
  const S = () => ev(() => ({beat:__VAL.beat, st:__VAL.state, x:__VAL.x, en:__VAL.enemies,
                             dlg:__VAL.dlg, roster:__VAL.roster, hplus:__VAL.hplus,
                             gacha:__VAL.gacha, form:__VAL.form}));
  const clearDlg = async () => { await wait(300); for(let i=0;i<180;i++){ if(!(await ev(()=>__VAL.dlg))) return; await ev(()=>__VAL.closeDlg()); await wait(90);} };
  const until = async (fn, ms=16000) => { const t=Date.now(); while(Date.now()-t<ms){ if(await ev(fn)) return true; await wait(120);} return false; };
  const doPulls = async n => {
    await page.keyboard.press('KeyG'); await wait(600);
    for (let i=0;i<n;i++){
      if ((await S()).hplus < 1) break;
      await ev(() => __VAL.pull(1));
      if (!(await until(() => __VAL.gacha === 'reveal', 12000))) break;
      await wait(500); await page.mouse.click(640,400); await wait(700);
    }
    if (await ev(()=>__VAL.summonMenu)){ await page.keyboard.press('KeyG'); await wait(400); }
  };
  const bond = async () => { await ev(() => __VAL.giveE(30)); await wait(200);
    await page.keyboard.press('KeyB'); await wait(420); await page.keyboard.press('Enter'); await wait(600); };
  const beWho = async who => {
    for (let k=0;k<12;k++){
      await ev(()=>{ if (__VAL.dlg) __VAL.closeDlg(); });
      const q = await ev(()=>({a:__VAL.active,p:__VAL.party}));
      if (q.a === who) return true;
      const i = q.p.indexOf(who); if (i < 0) return false;
      await ev(n=>__VAL.swap(n), i); await wait(240);
    }
    return false;
  };
  const solveDoor = async (coil, who) => {
    await beWho(who);
    await ev(()=>__VAL.tap()); await wait(260);
    await ev(id=>__VAL.coil(id), coil); await wait(460);
  };

  await page.fill('#pname','TOWN'); await page.click('#newgame'); await wait(500);
  await ev(() => __VAL.god());
  const seen = {}; let g = 0;
  while (g++ < 460){
    const s = await S();
    if (s.st === 'end'){ console.log('REACHED END'); break; }
    if (s.gacha){ await until(()=>__VAL.gacha==='reveal',14000); await wait(500); await page.mouse.click(640,400); await wait(700); continue; }
    if (s.dlg){ await clearDlg(); continue; }
    const b2 = s.beat;
    if (!seen[b2]){ seen[b2]=1;
      const L = await ev(()=>({lv:__VAL.levels, kills:__VAL.kills, xp:__VAL.xpTotal}));
      console.log(('beat '+b2).padEnd(9) + ('x ' + s.x).padEnd(9) +
                  'kills ' + String(L.kills).padStart(3) + '  xp ' + String(L.xp).padStart(5) +
                  '  ' + JSON.stringify(L.lv)); }
    if (b2===1){ await ev(()=>__VAL.moved(999)); await wait(220); }
    else if (b2===2){ await ev(()=>__VAL.warp(1200)); await wait(420); }
    else if (b2===3||b2===6){ if(s.en){ await ev(()=>__VAL.clear()); await wait(1200);} }
    else if (b2===5){ await ev(()=>__VAL.warp(2530)); await wait(500); }
    else if (b2===8){ await ev(()=>__VAL.takeIons()); await wait(400); }
    else if (b2===9){ await doPulls(2); }
    else if (b2===11){ await ev(()=>__VAL.swap(2)); await wait(350); if(s.en){ await ev(()=>__VAL.clear()); await wait(1200);} }
    else if (b2===12){ await ev(()=>__VAL.warp(3900)); await wait(600); await clearDlg(); await ev(()=>__VAL.warp(4110)); await wait(600); }
    else if (b2===13){ await bond(); }
    else if (b2===14){ await until(()=>__VAL.form==='H', 26000); }
    else if (b2===15){ await ev(()=>__VAL.warp(4780)); await wait(700); }
    else if (b2===16){ await ev(()=>__VAL.clear()); await wait(2400); }
    else if (b2===17){ await ev(()=>__VAL.takeIons()); await wait(400); await doPulls(2); }
    else if (b2===18){ await page.keyboard.press('KeyP'); await wait(800); }
    else if (b2===19){ if (await ev(()=>__VAL.partyMenu)){ await page.keyboard.press('KeyP'); await wait(400);} await ev(()=>__VAL.warp(5800)); await wait(700); }
    else if (b2===20){ await ev(()=>__VAL.warp(6270)); await wait(700); }
    else if (b2===21){ if(s.en){ await ev(()=>__VAL.clear()); await wait(1200);} await ev(()=>__VAL.warp(7040)); await wait(600); }
    else if (b2===22){ await bond(); }
    else if (b2===23){
      await ev(()=>__VAL.warp(7035)); await wait(250);
      await page.keyboard.down('KeyD'); await wait(380);
      await page.keyboard.down('Space'); await wait(300); await page.keyboard.up('Space');
      await until(()=>__VAL.beat>=24, 9000); await wait(500); await page.keyboard.up('KeyD');
    }
    else if (b2===24){ if(s.en){ await ev(()=>__VAL.clear()); await wait(1300);} await ev(()=>__VAL.warp(7580)); await wait(600); }
    else if (b2===25){
      if (!seen.town){ seen.town = 1; await ev(()=>__VAL.warp(7700)); await wait(1400); continue; }
      for (const tx of [7760, 8080, 8400]){
        await ev(v=>__VAL.warp(v-40), tx); await wait(800);
        await page.keyboard.press('KeyE'); await wait(500);
        if (await ev(()=>__VAL.dlg)) await clearDlg();
      }
      await ev(()=>__VAL.warp(8500)); await wait(700);
    }
    else if (b2===28){ await ev(()=>__VAL.warp(8800)); await wait(700); }
    else if (b2===29){ await ev(()=>__VAL.warp(9600, -626)); await wait(1200); }
    else if (b2===31){ await ev(()=>__VAL.warp(6300, -1106)); await wait(900); }
    else if (b2===34){ await ev(()=>__VAL.warp(6400, -1106)); await wait(800); }
    else if (b2===35){ await solveDoor('c1', 'oxa'); }
    else if (b2===36){ await solveDoor('c2', 'aqua'); }
    else if (b2===37){ await ev(()=>__VAL.warp(7920, -1106)); await wait(800); }
    else if (b2===38){ await ev(()=>{ __VAL.god(); __VAL.clear(); }); await wait(2200); }
    else if (b2===40){ await solveDoor('c3','oxa'); await solveDoor('c4','wick'); }
    else if (b2===41){ await ev(()=>__VAL.warp(8840,-1106)); await wait(600); await ev(()=>__VAL.readAll()); await wait(500); }
    else if (b2===43){ await ev(()=>__VAL.warp(9680,-1106)); await wait(1300); }
    else await wait(350);
  }
  console.log('final ->', JSON.stringify(await S()));
  console.log('errors:', errs.length ? errs.join('\n') : 'none');
  await b.close();
})();
