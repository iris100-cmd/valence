/* Runs the Godot tests headless and fails if anything did — including a
   script error, which Godot prints and then carries on past, so the exit
   code alone can't be trusted to catch it.

     node tools/godot-test.js            (npm test)
     ONLY=reference node tools/godot-test.js
     GODOT=/path/to/Godot node tools/godot-test.js */
const { spawn } = require('child_process');
const path = require('path');

const GODOT = process.env.GODOT || 'godot';
const args = ['--headless', '--path', path.resolve(__dirname, '..', 'game'),
              '--fixed-fps', '60', '-s', 'res://tests/run.gd'];

/* Any engine ERROR fails the run too. A clean run prints none — the first
   one that slipped through was text drawn outside _draw(), which the
   game would have survived and a test of it didn't notice. */
const BAD = [/SCRIPT ERROR/, /Parse Error/, /Failed to load script/, /Cannot call method/, /Invalid (get|set|call|access)/,
             /^ERROR:/];

const child = spawn(GODOT, args, { stdio: ['ignore', 'pipe', 'pipe'] });
let log = '';
const tee = (stream, out) => stream.on('data', d => { log += d; out.write(d); });
tee(child.stdout, process.stdout);
tee(child.stderr, process.stderr);
child.on('error', e => {
  console.error(`could not run ${GODOT}: ${e.message}\nInstall Godot 4.7 (brew install --cask godot) or set GODOT=`);
  process.exit(2);
});
child.on('close', code => {
  const errors = log.split('\n').filter(l => BAD.some(re => re.test(l)));
  if (errors.length){
    console.error(`\n${errors.length} script error line(s) in the log — failing the run even though Godot exited ${code}`);
    process.exit(1);
  }
  process.exit(code === 0 ? 0 : 1);
});
