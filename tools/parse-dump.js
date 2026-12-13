// Turns the text read from Wowhead's Forever BiS guides in the browser (wowhead/dump-<date>*.json, in name
// order, a later file replaces a guide from an earlier one) into wowhead/bis-<date>.json:
// guide -> sections -> slots -> rows of { rank, ids }.
// usage: node parse-dump.js <date>
const fs = require('fs'), path = require('path');
const date = process.argv[2], dir = path.join(__dirname, 'wowhead');
const G = {}; const odd = [];
for (const f of fs.readdirSync(dir).filter(f => f.startsWith('dump-' + date) && f.endsWith('.json')).sort()) {
  const t = JSON.parse(fs.readFileSync(path.join(dir, f), 'utf8'))[0].text;
  const end = t.indexOf('BISDUMP-END');
  const body = t.slice(t.indexOf('BISDUMP-START') + 14, end < 0 ? t.length : end);
  let g, sec, slot;
  for (const l of body.split('\n')) {
    if (!l.trim()) continue;
    if (l[0] === '#') { g = G[l.slice(1)] = { sections: [] }; sec = null; continue; }
    if (l.startsWith('S:')) { sec = { name: l.slice(2).trim(), set: [], slots: [] }; g.sections.push(sec); slot = null; continue; }
    if (l.startsWith('H:')) { slot = { name: l.slice(2).trim(), rows: [] }; sec.slots.push(slot); continue; }
    const i = l.lastIndexOf('|');
    if (i < 0 || !/^[\d,]+$/.test(l.slice(i + 1))) { odd.push(f + ': ' + l); continue; }
    (slot ? slot.rows : sec.set).push({ rank: l.slice(0, i).trim(), ids: l.slice(i + 1).split(',').map(Number) });
  }
}
fs.writeFileSync(path.join(dir, 'bis-' + date + '.json'), JSON.stringify(G, null, 1));
for (const k in G) for (const s of G[k].sections) console.log(k, '|', s.name.slice(0, 60), '| set', s.set.length, '| slots', s.slots.length, '| rows', s.slots.reduce((a, x) => a + x.rows.length, 0), '| last:', s.slots.length ? s.slots[s.slots.length - 1].name : '');
console.log('guides:', Object.keys(G).length, '| lines not understood:', odd.length, odd.map(x => x.slice(0, 90)));
