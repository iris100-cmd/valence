/* PHONE BENCH — does the port hold its frame rate on a real phone? Measured,
   not eyeballed.

     node tools/phone-bench.js            (npm run bench:phone)
     NO_BUILD=1 node tools/phone-bench.js   run the bench build already installed
     PARTIAL=1 ...                          stop at the first scene's report (to prove the pipeline)

   Exports the "Android bench" preset — the game under its own package name
   (com.iris100.valence.bench, so it never replaces the real one), with the
   feature tag "bench", which starts the frame benchmark (game/dev/bench.gd)
   instead of the title card — installs it on the phone adb can see, starts
   it, waits for its report and pulls it back: a table here, and the whole of
   it in build/bench/. Plug the phone in with USB debugging on and the screen
   unlocked, and leave it alone for the minute and a half it plays.

   An emulator works the same way, which proves the pipeline and nothing else:
   its frame rate is the Mac's software renderer. */
const fs = require('fs');
const os = require('os');
const path = require('path');
const { spawnSync } = require('child_process');

const ROOT = path.resolve(__dirname, '..');
const GODOT = process.env.GODOT || 'godot';
const SDK = process.env.ANDROID_HOME || path.join(os.homedir(), 'Library/Android/sdk');
const ADB = process.env.ADB || path.join(SDK, 'platform-tools', 'adb');
const PKG = 'com.iris100.valence.bench';
const APK = path.join(ROOT, 'build', 'export', 'valence-bench.apk');
const OUT = path.join(ROOT, 'build', 'bench');

function run(cmd, args, opts = {}){
  const r = spawnSync(cmd, args, { encoding: 'utf8', maxBuffer: 64 << 20, ...opts });
  if (r.error) throw new Error(`could not run ${cmd}: ${r.error.message}`);
  return r;
}
const adb = (...args) => run(ADB, args);
const sleep = ms => new Promise(r => setTimeout(r, ms));

(async () => {
  const devices = adb('devices').stdout.split('\n').slice(1).filter(l => /\tdevice$/.test(l));
  if (devices.length !== 1){
    console.error(devices.length ? 'more than one device: unplug one, or set ANDROID_SERIAL'
                                 : 'no phone: plug it in with USB debugging on (adb devices lists nothing)');
    if (!process.env.ANDROID_SERIAL) process.exit(2);
  }
  const model = adb('shell', 'getprop', 'ro.product.model').stdout.trim();
  console.log(`device: ${model} (${devices[0] ? devices[0].split('\t')[0] : process.env.ANDROID_SERIAL})`);

  if (!process.env.NO_BUILD){
    fs.mkdirSync(path.dirname(APK), { recursive: true });
    console.log('exporting the bench build ...');
    const ex = run(GODOT, ['--headless', '--path', path.join(ROOT, 'game'), '--export-debug', 'Android bench', APK]);
    if (ex.status !== 0 || !fs.existsSync(APK)){
      console.error(ex.stdout + ex.stderr);
      console.error('export failed');
      process.exit(1);
    }
    // Godot's Android export stops adb when it exits (the editor setting
    // export/android/shutdown_adb_on_exit), so start it again and wait for
    // the device to come back online
    adb('start-server');
    run(ADB, ['wait-for-device'], { timeout: 60000 });
    console.log('installing ...');
    const ins = adb('install', '-r', APK);
    if (ins.status !== 0){ console.error(ins.stdout + ins.stderr); process.exit(1); }
  }

  adb('shell', 'run-as', PKG, 'rm', '-f', 'files/bench.json');
  adb('logcat', '-c');
  adb('shell', 'am', 'force-stop', PKG);
  const st = adb('shell', 'am', 'start', '-n', `${PKG}/com.godot.game.GodotAppLauncher`);
  if (st.status !== 0 || /Error/.test(st.stdout + st.stderr)){ console.error(st.stdout + st.stderr); process.exit(1); }
  console.log('running: leave the phone alone ...');

  const t0 = Date.now();
  let report = null;
  let shown = 0;
  let heard = Date.now();     // a scene takes six seconds on a phone; give up after four minutes of silence
  while (Date.now() - heard < 4 * 60 * 1000){
    await sleep(3000);
    // the scenes as they finish, from the log
    const log = adb('logcat', '-d', '-s', 'godot:I').stdout.split('\n').filter(l => l.includes('BENCH '));
    for (const l of log.slice(shown)) console.log(l.slice(l.indexOf('BENCH ') + 6));
    if (log.length > shown) heard = Date.now();
    shown = log.length;
    const cat = adb('shell', 'run-as', PKG, 'cat', 'files/bench.json');
    if (cat.status === 0){
      let r = null;
      try { r = JSON.parse(cat.stdout); } catch (e) { /* still being written */ }
      if (r && r.done){ report = r; break; }
      if (r && process.env.PARTIAL){ report = r; break; }   // (proving the pipeline: one scene is enough)
    }
    if (adb('shell', 'pidof', PKG).stdout.trim() === '' && Date.now() - t0 > 15000){
      console.error('the bench stopped without a report. The end of its log:');
      console.error(adb('logcat', '-d', '-t', '60').stdout);
      process.exit(1);
    }
  }
  if (!report){ console.error('no report, and nothing heard from the bench for four minutes'); process.exit(1); }

  const errors = adb('logcat', '-d', '-s', 'godot:E').stdout.split('\n').filter(l => /ERROR|SCRIPT/.test(l));
  fs.mkdirSync(OUT, { recursive: true });
  const file = path.join(OUT, `${model.replace(/[^\w.-]+/g, '-')}-${new Date().toISOString().slice(0, 10)}.json`);
  fs.writeFileSync(file, JSON.stringify(report, null, 1));

  console.log(`\n${report.device.model} · ${report.device.os} · ${report.device.gpu} · ${report.device.refresh}Hz · view ${report.device.view}`);
  console.log('scene            fps   frame ms (median / p95 / worst)   missed 60   code ms (sim + world + ui, p95)   first');
  for (const s of report.scenes){
    console.log(`${s.name.padEnd(15)}${s.fps.toFixed(1).padStart(5)}   ${s.frame_p50.toFixed(1).padStart(6)} / ${s.frame_p95.toFixed(1).padStart(5)} / ${s.frame_max.toFixed(1).padStart(6)}` +
                `      ${s.slow_pct.toFixed(1).padStart(5)}%    ${s.step.toFixed(1)} + ${s.draw.toFixed(1)} + ${s.ui.toFixed(1)} (${s.cpu_p95.toFixed(1)})` +
                `         ${s.first.toFixed(1)}`);
  }
  if (errors.length) console.log(`\n${errors.length} error line(s) in the log:\n` + errors.slice(0, 20).join('\n'));
  console.log(`\nreport: ${path.relative(process.cwd(), file)}`);
  adb('shell', 'am', 'force-stop', PKG);
  process.exit(errors.length ? 1 : 0);
})().catch(e => { console.error(e.message); process.exit(2); });
