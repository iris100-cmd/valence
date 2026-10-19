/* EXTRACT — everything the port needs as data, pulled out of the frozen
   prototype by script rather than retyped. Retyping ~250 solids by hand is
   how a 70px rise becomes 75.

     node reference/extract.js

   Writes, next to this file:
     manifest.json  which file this came from (hash), when, and what was missing
     world.json     constants, solids, hazards, areas, doors, cutters ...
     scenery.json   palettes and the decoration the backgrounds are drawn from
     tables.json    characters, classes, moves, statuses, elements, compounds,
                    plus every level-dependent number evaluated at levels 1-20
     story.json     the 44 beats, every line of dialogue, the world as it
                    stands at the start of a new game and after the last beat,
                    and `content`: what ensureWorld() and the beats build the
                    world out of (terminals by when they appear, deposits,
                    the townsfolk, Kess, Brine), read from the game's own
                    functions run on an empty world

   Functions inside the tables (a character's custom light(), say) come out as
   {"$fn": name}: the data says *that* a behaviour exists; the behaviour itself
   is ported from the source by hand and proved by the tests. */
const fs = require('fs');
const path = require('path');
const { open, newGame, sandbox, sourceInfo, GAME } = require('./lib/proto');

const OUT = __dirname;
const write = (name, obj) => {
  fs.writeFileSync(path.join(OUT, name), JSON.stringify(obj, null, 1) + '\n');
  console.log('  wrote', name.padEnd(14), (fs.statSync(path.join(OUT, name)).size / 1024).toFixed(1) + 'KB');
};

const CONSTANTS = ['W','H','WORLD_W','FLOOR_Y','CAVE_MOUTH','LEDGE_Y','WORKS_Y','WORKS_X0','WORKS_X1',
  'WORKS_MEZZ','WORKS_UP','WORKS_TOP','SUMMIT_Y','CATWALK_Y','UNDER_Y','SUMP_Y','TOWN_X0','TOWN_X1','TOWN_Y',
  'CAM_TOP','CAM_BOT','MAX_ENEMIES','SPD','ACC','FRI','GRAV','JUMP','MAX_LEVEL','MAX_PARTY','RESPAWN_SECS','CARRY_SECS','CUT_TOP',
  'MAP_CELL','CHAR_SHARE','EDIT_KEY','SAVE_KEY','MAP_COST'];
const WORLD = ['solids','HAZARDS','breakables','GATE','WORKS_GATE','deposits','cutters','taps','coils','doors',
  'terminals','AREAS','BOSS_LVL'];
const SCENERY = ['PAL','WPAL','ceilBands','stals','stalags','mounds','houses','pools','caps','pods','shafts',
  'crystals','motes'];
const TABLES = ['CLASSES','CHARS','MOVES','STATUS','XP_KILL','RARITY','RARITY_ORDER','ELEMENTS','COMPOUNDS',
  'SPEAKERS','CHAPTERS','BRUSHES'];
const RUNTIME = ['beat','nodes','npcs','enemies','terminals','deposits','HAZARDS','breakables','ions','respawnQueue','roster','party','hplus','electrons',
  'stock','checkpoint','talkedNpcs','discovered'];

/* ── source-side: things that only exist as code ─────────────────────── */

/* a scanner that finds the bracket matching the one at `i`, stepping over
   strings and comments so a ']' inside a line of dialogue doesn't end it */
function matchBracket(src, i){
  const open = src[i], close = {'[':']','(':')','{':'}'}[open];
  let depth = 0;
  for (let j = i; j < src.length; j++){
    const c = src[j];
    if (c === '/' && src[j+1] === '/'){ j = src.indexOf('\n', j); if (j < 0) return -1; continue; }
    if (c === '/' && src[j+1] === '*'){ j = src.indexOf('*/', j + 2) + 1; continue; }
    if (c === "'" || c === '"' || c === '`'){
      for (j++; j < src.length && src[j] !== c; j++) if (src[j] === '\\') j++;
      continue;
    }
    if (c === open) depth++;
    else if (c === close && --depth === 0) return j;
  }
  return -1;
}
const lineOf = (src, i) => src.slice(0, i).split('\n').length;

function storyFromSource(src){
  const start = src.indexOf('const beats = [');
  const end = matchBracket(src, src.indexOf('[', start));
  const beats = [];
  const re = /\{ *\/\/ *(\d+) *— *(.*)$/gm;
  re.lastIndex = start;
  for (let m; (m = re.exec(src)) && m.index < end;)
    beats.push({ n: +m[1], label: m[2].trim(), line: lineOf(src, m.index), at: m.index });

  /* every say([...]) written out in the source. Lines are ['speaker','text']
     pairs, single-quoted throughout the file. */
  const pair = /\[\s*'([a-z]+)'\s*,\s*'((?:[^'\\]|\\.)*)'\s*\]/g;
  const unq = s => s.replace(/\\(.)/g, '$1');
  const says = [];
  for (let i = src.indexOf('say(['); i >= 0; i = src.indexOf('say([', i + 1)){
    const a = i + 4, b = matchBracket(src, a);
    const body = src.slice(a, b + 1);
    const lines = [...body.matchAll(pair)].map(m => [m[1], unq(m[2])]);
    /* count the array's own elements, so a line built in code (one that
       depends on who is speaking, say) can't silently go missing: when the
       count and the plain pairs disagree, the raw source comes along too */
    let elements = 0;
    for (let j = a + 1; j < b; j++){
      if (src[j] === '[') { elements++; j = matchBracket(src, j); }
    }
    const inBeat = i > start && i < end ? beats.filter(x => x.at < i).pop() : null;
    const say = { line: lineOf(src, i), beat: inBeat ? inBeat.n : null, lines };
    if (elements !== lines.length) say.raw = body;
    says.push(say);
  }

  /* the bases atHp/atDmg are called with, so the level tables cover them all */
  const bases = k => [...new Set([...src.matchAll(new RegExp(k + '\\((\\d+(?:\\.\\d+)?)', 'g'))].map(m => +m[1]))]
    .sort((x, y) => x - y);

  return { beats: beats.map(({ at, ...b }) => b), says, hpBases: bases('atHp'), dmgBases: bases('atDmg') };
}

/* ── page-side ───────────────────────────────────────────────────────── */
(async () => {
  const src = fs.readFileSync(GAME, 'utf8');
  const fromSrc = storyFromSource(src);
  const p = await open({ lockstep: true });
  const read = names => p.ev(n => window.__REF.read(n), names);
  const missing = {};
  const grab = async (group, names) => {
    const r = await read(names);
    if (r.missing.length) missing[group] = r.missing;
    return r.values;
  };

  const constants = await grab('constants', CONSTANTS);
  const world = await grab('world', WORLD);
  const scenery = await grab('scenery', SCENERY);
  const tables = await grab('tables', TABLES);

  /* every level-dependent number, evaluated by the game's own functions */
  const levels = await p.ev(({ hpBases, dmgBases }) => window.__REF.run(`(() => {
    const L = []; for (let l = 1; l <= MAX_LEVEL; l++) L.push(l);
    const ids = Object.keys(CHARS), saved = {...lvlPool};
    const per = {};
    for (const id of ids){
      per[id] = L.map(l => { lvlPool[id] = l;
        return {lvl: l, maxhp: maxHpOf(id), lightBonus: lightBonus(id), heavyBonus: heavyBonus(id)}; });
    }
    for (const k of Object.keys(lvlPool)) delete lvlPool[k];
    Object.assign(lvlPool, saved);
    const hp = {}, dmg = {};
    for (const b of ${JSON.stringify(hpBases)})  hp[b]  = L.map(l => atHp(b, l));
    for (const b of ${JSON.stringify(dmgBases)}) dmg[b] = L.map(l => atDmg(b, l));
    const ox = makeBoss(0, 0), br = makeBrine(0, 0);
    return {
      xpNeed: L.map(l => xpNeed(l)),
      perCharacter: per,
      atHp: hp, atDmg: dmg,
      bosses: {oxidizer: {maxhp: ox.maxhp, lvl: ox.lvl}, brine: {maxhp: br.maxhp, lvl: br.lvl}},
      foeStats: window.__VAL.foeStats
    };
  })()`), fromSrc);

  /* the world at the start of a new game, and after the last beat with
     everything ensureWorld() puts back */
  await newGame(p, 'REF');
  const atStart = await grab('runtime', RUNTIME);
  const last = fromSrc.beats.length - 1;
  await p.ev(n => window.__VAL.skipTo(n), last);
  await p.tick(60);
  const atEnd = await grab('runtime', RUNTIME);

  /* What the world is furnished with, by the game's own functions: each one
     run on an emptied world and read back. Terminals are grouped by when they
     appear — always, once the works are open (beat 33), and the record floor
     (beat 39) — because ensureWorld() adds them that way. */
  const content = await p.ev(() => window.__REF.run(`(() => {
    const keep = (o, drop) => { const q = {}; for (const k of Object.keys(o)) if (!drop.includes(k)) q[k] = o[k]; return q; };
    const T = () => terminals.map(t => keep(t, ['ph', 'read']));
    const saved = {beat, terminals: terminals.slice(), deposits: deposits.slice(), npcs: npcs.slice()};
    terminals.length = 0; deposits.length = 0; beat = 0;
    addWorldContent();
    const always = T();
    const D = deposits.map(d => keep(d, ['ph', 'flash', 'gone']));
    terminals.length = 0; beat = 33;
    addWorldContent();
    const works = T().filter(t => !always.some(a => a.id === t.id));
    terminals.length = 0;
    addRecords();
    const records = T();
    const talked = new Set(talkedNpcs); talkedNpcs.clear();
    npcs = []; addTownsfolk(); const townsfolk = npcs.map(n => keep(n, ['ph']));
    npcs = []; addKess(); const kess = keep(npcs[0], ['ph']);
    npcs = []; beat = 39; ensureWorld(); const brine = keep(npcs.find(n => n.id === 'brine'), ['ph']);
    for (const k of talked) talkedNpcs.add(k);
    beat = saved.beat; terminals.length = 0; terminals.push(...saved.terminals);
    deposits.length = 0; deposits.push(...saved.deposits); npcs = saved.npcs;
    return {terminals: {always, works, records}, deposits: D, townsfolk, kess, brine};
  })()`));

  /* dialogue that lives in data rather than in say([...]) */
  const terminalsText = (atEnd.terminals || []).map(t => ({ id: t.id, kind: t.kind || null, lines: t.lines || null }));
  const npcTalk = (atEnd.npcs || []).map(n => ({ id: n.id, talk: n.talk || null }));

  const counts = {
    solids: (world.solids || []).length, hazards: (world.HAZARDS || []).length,
    areas: (world.AREAS || []).length, cutters: (world.cutters || []).length,
    doors: (world.doors || []).length,
    /* these are built as the game runs, so they're counted after the last beat */
    terminals: (atEnd.terminals || []).length, deposits: (atEnd.deposits || []).length,
    npcs: (atEnd.npcs || []).length, nodes: (atEnd.nodes || []).length,
    characters: Object.keys(tables.CHARS || {}).length, compounds: (tables.COMPOUNDS || []).length,
    elements: Object.keys(tables.ELEMENTS || {}).length, beats: fromSrc.beats.length,
    sayCalls: fromSrc.says.length, sayLines: fromSrc.says.reduce((a, s) => a + s.lines.length, 0)
  };

  /* What the browser's text is made of. Google Fonts serves the three faces
     in subsets, and a character outside its subset — subscript digits, an
     arrow, a superscript plus — comes from a system font instead, with that
     font's width and, for some, a taller line. The port lays text out with
     the prototype's own widths for every character outside plain ASCII, so
     these are measured here: the advance in em at 100px for each face and
     weight, and the line box when the character stands alone (the face's
     own line is 1.3em). The character set is every non-ASCII character in the
     source, entities included. */
  const glyphChars = Array.from(new Set([...src].filter(ch => ch.codePointAt(0) > 127)
    .concat([...src.matchAll(/&#(\d+);/g)].map(m => String.fromCodePoint(Number(m[1]))))
    .concat(['←', '→', '—', '–', '·', '×', '…', ' ', ' ', '◀', '▶', '⁺', '⁻']))).sort()
    /* and a space straight after a character from a fallback font, which the
       browser sets in that font too ("◀ ▶" in the menus' feet) */
    .concat(['◀ ']);
  const glyphs = await p.ev(async chars => {
    /* faces load on first use: load every one measured, with the characters in question */
    for (const f of ['400 10px "Chakra Petch"', '600 10px "Chakra Petch"', '700 10px "Chakra Petch"',
                     '400 10px "IBM Plex Mono"', '600 10px "IBM Plex Mono"', '400 10px "IBM Plex Sans"',
                     '500 10px "IBM Plex Sans"', '600 10px "IBM Plex Sans"'])
      await document.fonts.load(f, 'H ' + chars.join(''));
    await document.fonts.ready;
    const out = {};
    const fams = [['chakra', 'Chakra Petch', [400, 600, 700]], ['plex-mono', 'IBM Plex Mono', [400, 600, 700]],
                  ['plex-sans', 'IBM Plex Sans', [400, 500, 600, 700]]];
    const stage = document.getElementById('stage');
    const k = stage.getBoundingClientRect().width / 960;     // the stage is scaled to the window
    for (const [key, fam, ws] of fams) for (const w of ws) for (const it of [false, true]) for (const ch of chars){
      const d = document.createElement('span');
      d.setAttribute('style', `position:absolute;left:0;top:0;white-space:pre;font-family:"${fam}";font-size:100px;` +
        `font-weight:${w};font-style:${it ? 'italic' : 'normal'};line-height:normal`);
      d.textContent = ch; stage.appendChild(d);
      const r = d.getBoundingClientRect();
      out[`${key}|${w}|${it ? 'i' : 'n'}|${ch}`] = [Math.round(r.width / k * 100) / 10000, Math.round(r.height / k * 100) / 10000];
      d.remove();
    }
    return out;
  }, glyphChars);

  /* the world exactly as prototype/tests/reach.js sees it: a fresh game,
     fast-forwarded to beat 41, with every solid in play — shut doors and
     unbroken walls included. The port's world has to produce this same set
     of rectangles before the trap search on it means anything. */
  const r = await open({ lockstep: true });
  await newGame(r, 'REACH');
  await r.ev(() => { __VAL.god(); __VAL.unlock(); __VAL.skipTo(41); __VAL.clear(); });
  await r.tick(36);
  const reach = await r.ev(() => window.__REF.run(`({
    beat, geom: window.__VAL.geom, doorRects: window.__VAL.doorRects,
    doors: doors.map(d => ({id: d.id, open: !!d.open})),
    breakables: breakables.map(b => ({id: b.id, broken: !!b.broken})),
    gateClosed, worksGate,
    crumbling: solids.filter(s => s.crumble && s.gone > 0).length
  })`));
  if (r.errors.length) p.errors.push(...r.errors);
  await r.close();
  write('reach.json', reach);

  /* every point a beat spawns an enemy at (prototype/tests/levels.js), and the
     area and level the prototype gives it — enemies are born at the level of
     the ground they stand on, so this is the whole of "area levels" */
  const SPAWNS = [[1700,300],[1850,300],[2050,250],[2320,200],[2760,280],[2900,280],[3040,280],[2860,200],
    [3560,280],[3700,280],[3840,280],[3660,210],[4260,280],[4420,280],[4560,280],[4380,210],[4300,260],[4460,260],
    [6620,280],[6900,280],[6760,240],[7320,100],[7420,150],[9080,100],[9080,-180],[9260,180],
    [6180,820],[5900,760],[4700,1040],[4400,1040],[4900,900],[3980,1280],[8500,-1180],[7000,-896],[7000,-1666]];
  const lv = await open({ lockstep: true });
  const levelsAt = [];
  for (const [x, y] of SPAWNS) levelsAt.push({x, y, ...(await lv.ev(a => __VAL.levelAt(a[0], a[1]), [x, y]))});
  await lv.close();
  write('levels.json', { spawns: levelsAt });

  /* The sandbox's world, exactly as the prototype builds it: open, click
     SANDBOX, thirty ticks — the same steps every runner here takes, so the
     same seeded rolls land in the same places. The port's sandbox starts
     from this, so the machinery (nodes, deposits, terminals, cutters mid-
     cycle, coils, shutters) is the prototype's own, not a retyped copy. */
  const sb = await open({ lockstep: true });
  await sandbox(sb);
  const sandboxWorld = await sb.ev(n => window.__REF.read(n),
    ['beat', 'nodes', 'deposits', 'terminals', 'cutters', 'coils', 'taps', 'doors', 'checkpoint', 'hasMap',
     'worksOpen', 'worksGate', 'gateClosed', 'enemies', 'respawnQueue', 'electrons', 'hplus', 'safeSpot',
     'explored', 'exploreT', 'playerFloor', 'readLogs', 'grateHinted', 'slipT', 'areaKey', 'areaT']);
  if (sandboxWorld.missing.length) missing.sandbox = sandboxWorld.missing;
  await sb.close();
  write('sandbox.json', sandboxWorld.values);

  console.log('extracting from', path.relative(process.cwd(), GAME));
  write('world.json', { constants, ...world });
  write('scenery.json', scenery);
  write('tables.json', { ...tables, levels });
  write('story.json', { beats: fromSrc.beats, says: fromSrc.says, terminals: terminalsText, npcTalk,
                        world: { atStart, atEnd }, content });
  write('glyphs.json', { method: 'the advance and lone line box of each character, in em, measured at 100px', chars: glyphChars.join(''), glyphs });
  write('manifest.json', { source: sourceInfo(), extracted: new Date().toISOString().slice(0, 10),
                           counts, missing, pageErrors: p.errors });

  console.log('counts', JSON.stringify(counts));
  console.log('missing', Object.keys(missing).length ? JSON.stringify(missing) : 'none');
  console.log('page errors', p.errors.length ? p.errors.join('\n') : 'none');
  await p.close();
  process.exit(p.errors.length ? 1 : 0);
})();
