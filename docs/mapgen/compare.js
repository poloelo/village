// Compare les cartes exportées par Godot à celles du générateur JavaScript.
// node docs/mapgen/compare.js DOSSIER [gen.js|gen_strates.js]
const fs = require('fs'), path = require('path');
const [, , folder, model = 'gen_strates.js'] = process.argv;
const Gen = require('./' + model);
// Même écriture des deux côtés : clés triées, 2 décimales.
const norm = v => Array.isArray(v) ? v.map(norm) : v && typeof v === 'object'
  ? Object.fromEntries(Object.keys(v).sort().map(k => [k, norm(v[k])])) : typeof v === 'number' ? Number(v.toFixed(2)) : v;
let bad = 0, count = 0;
for (const file of fs.readdirSync(folder).filter(f => /^carte_\d+\.json$/.test(f))) {
  const made = JSON.parse(fs.readFileSync(path.join(folder, file))), seed = Number(made.graine);
  const wanted = Gen.toJSON(Gen.generate(seed, model === 'gen.js' ? undefined : made.reglages));
  const diff = Object.keys(wanted).filter(k => JSON.stringify(norm(wanted[k])) !== JSON.stringify(norm(made[k])));
  count++; if (diff.length) bad++;
  console.log(`graine ${seed} : note JS ${wanted.note}, Godot ${made.note}, ${diff.length ? 'ÉCARTS : ' + diff.join(', ') : 'identique'}`);
}
console.log(`${count} cartes, ${bad} différentes`);
process.exit(bad ? 1 : 0);
