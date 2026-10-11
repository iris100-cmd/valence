/* Every enemy's level is now fixed by where it stands. Two things have to
   be true for that to be worth anything: the table has to match what the
   road actually hands out in XP, and a given spot has to always return the
   same level — including after a respawn. */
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

  console.log('=== what each place is worth ===');
  const f = await ev(()=>__VAL.foeStats);
  console.log('  ' + 'area'.padEnd(18) + 'lv  radical  drifter   a touch');
  for (const a of f.areas)
    console.log('  ' + a.name.padEnd(18) + String(a.lvl).padEnd(4) +
                String(a.radical).padStart(5) + String(a.drifter).padStart(9) + String(a.touch).padStart(10));
  console.log('  ' + 'THE OXIDIZER'.padEnd(18) + String(f.oxLvl).padEnd(4) + String(f.ox).padStart(5) + ' hp');
  console.log('  ' + 'BRINE'.padEnd(18) + String(f.brineLvl).padEnd(4) + String(f.brine).padStart(5) + ' hp');

  console.log('\n=== every spawn point in the game, and the level it is born at ===');
  // the actual x,y every beat pushes an enemy at
  const SPAWNS = [
    ['the first radicals', 1700, 300], ['', 1850, 300],
    ['the drifters', 2050, 250], ['', 2320, 200],
    ['the deep cave', 2760, 280], ['', 2900, 280], ['', 3040, 280], ['', 2860, 200],
    ['the dry run', 3560, 280], ['', 3700, 280], ['', 3840, 280], ['', 3660, 210],
    ['the gate approach', 4260, 280], ['', 4420, 280], ['', 4560, 280], ['', 4380, 210],
    ["the Oxidizer's spawns", 4300, 260], ['', 4460, 260],
    ['the climb', 6620, 280], ['', 6900, 280], ['', 6760, 240],
    ['the shelf', 7320, 100], ['', 7420, 150],
    ['the summit climb', 9080, 100], ['', 9080, -180], ['', 9260, 180],
    ['the Underside', 6180, 820], ['', 5900, 760], ['', 4700, 1040],
    ['', 4400, 1040], ['', 4900, 900], ['', 3980, 1280],
    ['the works hall', 8500, -1180], ['the high road', 7000, -896],
    ['the top gallery', 7000, -1666]
  ];
  let last = '';
  for (const [label, x, y] of SPAWNS){
    const r = await ev(a => __VAL.levelAt(a[0], a[1]), [x, y]);
    const tag = label || '';
    if (tag) console.log('  ' + tag.padEnd(24) + ('(' + x + ',' + y + ')').padEnd(15) + r.area.padEnd(18) + 'Lv ' + r.lvl);
    else     console.log('  ' + ''.padEnd(24) + ('(' + x + ',' + y + ')').padEnd(15) + r.area.padEnd(18) + 'Lv ' + r.lvl);
    last = r.area;
  }

  console.log('\n=== it does not move when the party does ===');
  const sample = [[2800, 280], [4400, 280], [7320, 100], [8500, -1180]];
  for (const L of [1, 8, 20]){
    await ev(l=>__VAL.setLvl(l), L); await wait(120);
    const got = [];
    for (const [x,y] of sample){
      await ev(()=>__VAL.clear()); await wait(120);
      await ev(a=>__VAL.spawnAt(a[0], a[1]), [x,y]); await wait(200);
      got.push((await ev(()=>__VAL.enemyLvls))[0] + '/' + (await ev(()=>__VAL.enemyHp))[0]);
    }
    console.log('  party at Lv' + String(L).padEnd(3) + ' -> lvl/hp at those four spots: ' + got.join('  '));
  }
  // one spot, read at both ends of the level range. The clear has to settle
  // before the next spawn or the reading is of the corpse.
  const atSpot = async L => {
    await ev(l=>{ __VAL.setLvl(l); __VAL.clear(); }, L); await wait(400);
    await ev(()=>__VAL.spawnAt(4400, 280)); await wait(300);
    const q = await ev(()=>({lvl:__VAL.enemyLvls, hp:__VAL.enemyHp}));
    return q.hp[q.hp.length - 1] + ' hp at Lv' + q.lvl[q.lvl.length - 1];
  };
  const a1 = await atSpot(1), a20 = await atSpot(20);
  console.log('  the same spot with the party at Lv1 vs Lv20: ' + a1 + '  vs  ' + a20 + '  ' +
              (a1 === a20 ? 'PASS fixed to the ground, not to you' : 'FAIL still scaling with the party'));

  console.log('\n=== a respawn comes back out of the same ground ===');
  /* reformEnemy rebuilds from the queued HOME, so the level has to come back
     the same. The queue will not fire while the player is within 620 or on
     the beat the thing was born in, so this checks the home it kept rather
     than waiting on those rules. */
  await ev(()=>{ __VAL.clear(); }); await wait(400);
  await ev(()=>__VAL.spawnAt(2800, 280)); await wait(300);
  const born = await ev(()=>{ const q = {lvl:__VAL.enemyLvls, hp:__VAL.enemyHp}; return {lvl:q.lvl[q.lvl.length-1], hp:q.hp[q.hp.length-1]}; });
  await ev(()=>__VAL.clear()); await wait(400);
  const q0 = await ev(()=>__VAL.respawnPlan);
  const home = q0[q0.length - 1];
  const again = home ? await ev(h => { __VAL.spawnAt(h.x, h.y);
                                       const e = {lvl:__VAL.enemyLvls, hp:__VAL.enemyHp};
                                       return {lvl:e.lvl[e.lvl.length-1], hp:e.hp[e.hp.length-1]}; }, home) : null;
  console.log('  killed a Lv' + born.lvl + ' (' + born.hp + ' hp) in the deep cave; the queue kept ' +
              (home ? '(' + home.x + ',' + home.y + ')' : 'nothing') + ' and it reforms as ' +
              (again ? 'Lv' + again.lvl + ' (' + again.hp + ' hp)' : '—') + '  ' +
              (again && again.lvl === born.lvl && again.hp === born.hp ? 'PASS' : 'FAIL'));

  console.log('\nerrors:', errs.length ? errs.join('\n') : 'none');
  await b.close();
})();
