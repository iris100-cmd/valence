/* Copies the extracted tables from reference/ into the Godot project, where
   the game reads them as res://data/*.json.

     node tools/build-data.js        (npm run data)

   The game must never read reference/ directly — reference/ describes the
   prototype and isn't shipped. While milestone 1 is a faithful port the two
   are identical, and game/tests/test_data.gd fails the moment they aren't. */
const fs = require('fs');
const path = require('path');

const REF = path.resolve(__dirname, '..', 'reference');
const OUT = path.resolve(__dirname, '..', 'game', 'data');
const FILES = ['world.json', 'tables.json', 'scenery.json', 'sandbox.json', 'story.json', 'glyphs.json'];

fs.mkdirSync(OUT, { recursive: true });
for (const f of FILES){
  fs.copyFileSync(path.join(REF, f), path.join(OUT, f));
  console.log('  game/data/' + f.padEnd(14), (fs.statSync(path.join(OUT, f)).size / 1024).toFixed(1) + 'KB');
}
