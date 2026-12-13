// Turns a logo draft (logo-<n>.html, see make-logos.js) into logo.png (512 pixels) and the addon's own icon,
// ../ProblemLootcouncil/icon.tga (64 pixels, 32 bits, not compressed). usage: node make-icon.js <n>
const fs = require('fs'), path = require('path'), { execFileSync } = require('child_process');
const n = process.argv[2] || '1';
const page = 'file:///' + path.join(__dirname, 'logo-' + n + '.html').replace(/\\/g, '/');
const out = execFileSync('node', [path.join(__dirname, '..', '..', 'pipeline', 'ws', 'cdp.js'), page, path.join(__dirname, 'pixels.js')], { env: { ...process.env, WAIT: '1500' }, maxBuffer: 1 << 26 }).toString();
const data = JSON.parse(out.slice(out.indexOf('{"png"'), out.lastIndexOf('}') + 1));
fs.writeFileSync(path.join(__dirname, 'logo.png'), Buffer.from(data.png, 'base64'));
const rgba = Buffer.from(data.rgba, 'base64'), S = 64;
if (rgba.length !== S * S * 4) throw new Error('got ' + rgba.length + ' bytes');
const tga = Buffer.alloc(18 + rgba.length);
tga[2] = 2; tga.writeUInt16LE(S, 12); tga.writeUInt16LE(S, 14); tga[16] = 32; tga[17] = 8;      // rows from the bottom up, 8 bits of alpha
for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) {
  const s = ((S - 1 - y) * S + x) * 4, t = 18 + (y * S + x) * 4;
  tga[t] = rgba[s + 2]; tga[t + 1] = rgba[s + 1]; tga[t + 2] = rgba[s]; tga[t + 3] = rgba[s + 3];
}
fs.writeFileSync(path.join(__dirname, '..', 'ProblemLootcouncil', 'icon.tga'), tga);
const mid = (32 * S + 32) * 4, corner = 0;
console.log('logo.png', Buffer.from(data.png, 'base64').length, 'bytes | icon.tga', tga.length, 'bytes | corner alpha', rgba[corner + 3], '| centre', [...rgba.slice(mid, mid + 4)].join(','));
