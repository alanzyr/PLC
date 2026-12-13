// Drafts of a logo for the addon: the letters PL in the six looks of the Raid Consumes drafts. Writes one page per draft (logo-1.html ...) and a sheet
// with all of them (logos.html). The pages are turned into pictures with a headless browser.
const fs = require('fs'), path = require('path');

const text = (attrs, y = 256) => `<text x="256" y="${y}" text-anchor="middle" dominant-baseline="central" ${attrs}>PL</text>`;
const shadow = `<filter id="drop" x="-20%" y="-20%" width="140%" height="140%"><feDropShadow dx="0" dy="8" stdDeviation="7" flood-color="#000" flood-opacity=".7"/></filter>`;

const DRAFTS = [
  ['Gold serif', `<defs>
    <radialGradient id="g" cx=".5" cy=".42" r=".75"><stop offset="0" stop-color="#3b2716"/><stop offset=".6" stop-color="#1c120a"/><stop offset="1" stop-color="#0c0704"/></radialGradient>
    <linearGradient id="e" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#f6dc8c"/><stop offset=".5" stop-color="#b8862b"/><stop offset="1" stop-color="#6e4c14"/></linearGradient>
    <linearGradient id="t" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff3bf"/><stop offset=".38" stop-color="#f2c758"/><stop offset=".62" stop-color="#c8922c"/><stop offset="1" stop-color="#8a5c14"/></linearGradient>${shadow}</defs>
    <rect x="10" y="10" width="492" height="492" rx="72" fill="url(#g)"/>
    <rect x="16" y="16" width="480" height="480" rx="66" fill="none" stroke="url(#e)" stroke-width="12"/>
    <g filter="url(#drop)">${text(`font-family="'Palatino Linotype','Book Antiqua',Georgia,serif" font-weight="bold" font-size="262" letter-spacing="-8" fill="url(#t)" stroke="#2a1806" stroke-width="14" stroke-linejoin="round" paint-order="stroke"`, 244)}</g>
    <path d="M112 396 H224 M288 396 H400" stroke="#c8922c" stroke-width="5" stroke-linecap="round"/>
    <path d="M256 380 l16 16 l-16 16 l-16 -16 Z" fill="url(#t)" stroke="#2a1806" stroke-width="3"/>`],

  ['Green, modern', `<defs>
    <linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#4be37a"/><stop offset="1" stop-color="#0b6b30"/></linearGradient>${shadow}</defs>
    <rect x="10" y="10" width="492" height="492" rx="112" fill="url(#g)"/>
    <g filter="url(#drop)">${text(`font-family="'Segoe UI Black','Arial Black',Arial,sans-serif" font-weight="900" font-size="250" letter-spacing="-12" fill="#fff"`)}</g>`],

  ['Purple, round', `<defs>
    <radialGradient id="g" cx=".5" cy=".4" r=".7"><stop offset="0" stop-color="#6a36ab"/><stop offset="1" stop-color="#160a2c"/></radialGradient>
    <linearGradient id="e" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#e9d2ff"/><stop offset="1" stop-color="#7a45c4"/></linearGradient>
    <linearGradient id="t" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffffff"/><stop offset="1" stop-color="#cfa9ff"/></linearGradient>${shadow}</defs>
    <circle cx="256" cy="256" r="240" fill="url(#g)"/>
    <circle cx="256" cy="256" r="234" fill="none" stroke="url(#e)" stroke-width="12"/>
    <circle cx="256" cy="256" r="212" fill="none" stroke="#e9d2ff" stroke-opacity=".3" stroke-width="3"/>
    <g filter="url(#drop)">${text(`font-family="Georgia,'Times New Roman',serif" font-weight="bold" font-style="italic" font-size="220" letter-spacing="-6" fill="url(#t)"`, 250)}</g>`],

  ['Steel, six-sided', `<defs>
    <linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#22364a"/><stop offset="1" stop-color="#090f16"/></linearGradient>
    <linearGradient id="e" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#f4f7fa"/><stop offset=".5" stop-color="#8d9aa8"/><stop offset="1" stop-color="#3f4a56"/></linearGradient>
    <linearGradient id="t" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffffff"/><stop offset=".5" stop-color="#c3ccd6"/><stop offset="1" stop-color="#7b8794"/></linearGradient>${shadow}</defs>
    <path d="M256 14 L466 135 V377 L256 498 L46 377 V135 Z" fill="url(#g)" stroke="url(#e)" stroke-width="14" stroke-linejoin="round"/>
    <g filter="url(#drop)">${text(`font-family="Impact,'Arial Narrow Bold','Arial Black',sans-serif" font-size="270" letter-spacing="4" fill="url(#t)" stroke="#05080b" stroke-width="10" stroke-linejoin="round" paint-order="stroke"`, 262)}</g>`],

  ['Outline', `<defs>
    <linearGradient id="e" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#f6dc8c"/><stop offset="1" stop-color="#a87720"/></linearGradient></defs>
    <rect x="10" y="10" width="492" height="492" rx="72" fill="#131313"/>
    <rect x="15" y="15" width="482" height="482" rx="68" fill="none" stroke="url(#e)" stroke-width="6"/>
    ${text(`font-family="'Segoe UI Black','Arial Black',Arial,sans-serif" font-weight="900" font-size="246" letter-spacing="-4" fill="none" stroke="url(#e)" stroke-width="9" stroke-linejoin="round"`, 250)}`],

  ['Gold and green', `<defs>
    <radialGradient id="g" cx=".5" cy=".42" r=".75"><stop offset="0" stop-color="#2c2a26"/><stop offset="1" stop-color="#0b0a09"/></radialGradient>
    <linearGradient id="a" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff3bf"/><stop offset=".5" stop-color="#f2c758"/><stop offset="1" stop-color="#a8721c"/></linearGradient>
    <linearGradient id="b" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#c8ff9a"/><stop offset=".5" stop-color="#3fd24f"/><stop offset="1" stop-color="#0f7a2c"/></linearGradient>${shadow}</defs>
    <rect x="10" y="10" width="492" height="492" rx="72" fill="url(#g)"/>
    <rect x="16" y="16" width="480" height="480" rx="66" fill="none" stroke="#3a3832" stroke-width="12"/>
    <g filter="url(#drop)" font-family="'Segoe UI Black','Arial Black',Arial,sans-serif" font-weight="900" font-size="240" dominant-baseline="central" stroke="#000" stroke-width="12" stroke-linejoin="round" paint-order="stroke">
      <text x="252" y="240" text-anchor="end" fill="url(#a)">P</text><text x="252" y="240" text-anchor="start" fill="url(#b)">L</text></g>
    <path d="M96 400 H252" stroke="#f2c758" stroke-width="12" stroke-linecap="round"/><path d="M260 400 H416" stroke="#3fd24f" stroke-width="12" stroke-linecap="round"/>`],
];

const svg = (inner, size) => `<svg xmlns="http://www.w3.org/2000/svg" width="${size}" height="${size}" viewBox="0 0 512 512">${inner}</svg>`;
// ids are per page in the single drafts; on the sheet every draft gets its own so that they do not share gradients
const own = (inner, n) => inner.replace(/id="(\w+)"/g, `id="$1${n}"`).replace(/url\(#(\w+)\)/g, `url(#$1${n})`);
DRAFTS.forEach(([, inner], i) => fs.writeFileSync(path.join(__dirname, `logo-${i + 1}.html`),
  `<!doctype html><meta charset="utf-8"><style>html,body{margin:0;background:transparent}svg{display:block}</style>${svg(inner, 512)}`));
fs.writeFileSync(path.join(__dirname, 'logos.html'), `<!doctype html><meta charset="utf-8"><style>
html,body{margin:0;background:#26282c;font:bold 20px Arial,sans-serif;color:#fff}
.sheet{display:grid;grid-template-columns:repeat(3,280px);gap:20px;padding:20px;width:880px}
.d{text-align:center}.d p{margin:8px 0 0}.small{display:flex;gap:10px;justify-content:center;align-items:center;margin-top:8px}</style><div class="sheet">`
  + DRAFTS.map(([name, inner], i) => `<div class="d">${svg(own(inner, i + 1), 256)}<p>${i + 1}. ${name}</p><div class="small">${svg(own(inner, 'm' + (i + 1)), 64)}${svg(own(inner, 's' + (i + 1)), 32)}</div></div>`).join('') + '</div>');
console.log(DRAFTS.length);
