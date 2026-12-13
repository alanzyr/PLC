// Turns the loot read from Wowhead's raid guides for WoW: Forever in the browser (wowhead/dump-loot-<date>.json)
// into wowhead/raid-loot-<date>.json: a list of { raid, boss, items: [{ id, name }] }. usage: node parse-loot.js <date>
const fs = require('fs'), path = require('path');
const date = process.argv[2], dir = path.join(__dirname, 'wowhead');
const t = JSON.parse(fs.readFileSync(path.join(dir, 'dump-loot-' + date + '.json'), 'utf8'))[0].text;
const body = t.slice(t.indexOf('LOOTDUMP-START') + 15, t.indexOf('LOOTDUMP-END'));
const groups = [], by = {};
for (const l of body.split('\n')) {
  const p = l.split('|');
  if (p.length !== 4 || !/^\d+$/.test(p[2])) { if (l.trim()) console.log('not understood:', l.slice(0, 80)); continue; }
  const key = p[0] + '|' + p[1];
  if (!by[key]) groups.push(by[key] = { raid: p[0], boss: p[1], items: [] });
  by[key].items.push({ id: +p[2], name: p[3] });
}
fs.writeFileSync(path.join(dir, 'raid-loot-' + date + '.json'), JSON.stringify(groups, null, 1));
for (const g of groups) console.log(g.raid, '|', g.boss, '|', g.items.length, '|', g.items.slice(0, 3).map(i => i.name).join(', '));
