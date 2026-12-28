// Draws the window of Problem Lootcouncil outside the game, as HTML pages, from the same stand-in the checks use.
// It follows the anchors, sizes, colours and texts the addon sets, so it shows whether things overlap or fall outside
// the window. Fonts and the game's own art are approximations: this is a drawing of the layout, not a screenshot.
//   node tools/render.js [out dir]      writes idle.html, council.html, loot.html, history.html, settings.html
const fs = require('fs'), path = require('path');
const OUT = process.argv[2] || path.join(__dirname, '..', 'mockup', 'render');
fs.mkdirSync(OUT, { recursive: true });

// the game stand-in and the addon, loaded as check.js does it (everything but its last line, which runs the checks)
const checkSrc = fs.readFileSync(path.join(__dirname, 'check.js'), 'utf8');
const cut = checkSrc.lastIndexOf('console.log(run(');
const names = (() => {            // real item names, when the wowsims database of the Ret Sim project is at hand
  for (const p of [path.join(__dirname, 'wsdb.json'), path.join(__dirname, '..', '..', 'scratchpad-2026-11-19', 'ws', 'db.json')]) {
    try { return Object.fromEntries(JSON.parse(fs.readFileSync(p, 'utf8')).items.map(i => [i.id, i.name])); } catch (e) { /* next */ }
  }
  return {};
})();

const RECORD = `
-- keep what the stand-in lets pass: backdrops, fonts, insets
local made = CreateFrame
local function watch(o)
  o.SetBackdrop = function(self, b) self.backdrop = b end
  o.SetBackdropColor = function(self, r, g, b, a) self.bg = { r, g, b, a or 1 } end
  o.SetBackdropBorderColor = function(self, r, g, b, a) self.edge = { r, g, b, a or 1 } end
  o.SetNormalFontObject = function(self, f) self.font = f end
  o.SetFontObject = function(self, f) self.font = type(f) == 'string' and f or 'ChatFontNormal' end
  o.SetCheckedTexture = function(self) self.checkArt = true end
  o.EnableMouse = function() end
  return o
end
function CreateFrame(kind, name, parent, template) return watch(made(kind, name, parent, template)) end
ITEM_NAMES = {}
C_Item.GetItemInfo = function(id)
  id = tonumber(id)
  local name = ITEM_NAMES[id] or ('Item ' .. id)
  return name, '|cffa335ee|Hitem:' .. id .. '|h[' .. name .. ']|h|r', 4
end

local index = {}
local function num(v) return type(v) == 'number' and string.format('%.3f', v) or 'null' end
local function str(v) return '"' .. tostring(v):gsub('[\\\\"]', '\\\\%0'):gsub('\\n', '\\\\n'):gsub('\\t', ' ') .. '"' end
local function col(c) return c and ('[' .. num(c[1]) .. ',' .. num(c[2]) .. ',' .. num(c[3]) .. ',' .. num(c[4] or 1) .. ']') or 'null' end
function DUMP()
  for i, f in ipairs(MOCK.frames) do index[f] = i end
  local out = {}
  for i, f in ipairs(MOCK.frames) do
    local pts = {}
    for _, p in ipairs(f.points or {}) do
      pts[#pts + 1] = '[' .. str(p[1]) .. ',' .. (p[2] and index[p[2]] or 'null') .. ',' .. str(p[3]) .. ',' .. num(p[4]) .. ',' .. num(p[5]) .. ']'
    end
    out[#out + 1] = '{"i":' .. i .. ',"k":' .. str(f.__kind) .. ',"p":' .. (f.parent and index[f.parent] or 'null') .. ',"pts":[' .. table.concat(pts, ',') .. ']'
      .. ',"w":' .. num(f.width) .. ',"h":' .. num(f.height) .. ',"ws":' .. tostring(f.wSet == true) .. ',"hs":' .. tostring(f.hSet == true)
      .. ',"shown":' .. tostring(f.shown ~= false) .. ',"text":' .. str(f.text or '') .. ',"font":' .. str(f.font or '') .. ',"layer":' .. str(f.layer or '')
      .. ',"color":' .. col(f.color) .. ',"tex":' .. (f.tex and str(f.tex) or 'null') .. ',"bg":' .. col(f.bg) .. ',"edge":' .. col(f.edge)
      .. ',"jh":' .. str(f.justifyH or '') .. ',"checked":' .. tostring(f.checked == true) .. ',"enabled":' .. tostring(f.enabled ~= false)
      .. ',"name":' .. str(f.__name or '') .. '}'
  end
  return '[' .. table.concat(out, ',') .. ']'
end
`;

const SCENES = `
MOCK.fire('ADDON_LOADED', 'ProblemLootcouncil')
MOCK.class = 'WARRIOR'
local function slash(text) SlashCmdList.PROBLEMLOOTCOUNCIL(text) end
local function from(who, ...) MOCK.fire('CHAT_MSG_ADDON', 'ProblemLC', table.concat({ ... }, '^'), 'RAID', who) end
SCENE = {}
local loot = {}
for _, boss in ipairs(NS.RAID_LOOT) do for _, id in ipairs(boss) do loot[#loot + 1] = id end end
MOCK.roster = { { 'Tester', 2, 'WARRIOR' }, { 'Bob', 0, 'WARRIOR' }, { 'Cara', 0, 'WARRIOR' }, { 'Dan', 1, 'MAGE' } }
for i = 5, 26 do MOCK.roster[i] = { 'Raider' .. i, 0, 'WARRIOR' } end

function SCENE.idle()
  NS.session = nil
  NS.clearStaged()
  local list = {}
  for i = 1, 11 do list[i] = loot[i * 3] end
  NS.stage(list)
  ProblemLootcouncilDB.owed = {}
  for i, who in ipairs({ 'Bob', 'Cara', 'Dan', 'Bob' }) do ProblemLootcouncilDB.owed[i] = { item = loot[40 + i * 2], to = who, t = time() } end
  if not (ProblemLootcouncilFrame and ProblemLootcouncilFrame:IsShown()) then NS.toggle() end
  NS.refresh()
end
function SCENE.council()
  NS.clearStaged(); MOCK.roster = nil
  NS.session = nil
  math.randomseed(7)
  slash('test')
  MOCK.roster = nil
  NS.refresh()
end
function SCENE.loot()
  NS.session = nil
  MOCK.roster = { { 'Lead', 2, 'PALADIN' }, { 'Tester', 0, 'WARRIOR' }, { 'Bob', 0, 'WARRIOR' } }
  from('Lead', 'START', 'r1', table.concat({ loot[2], loot[9], loot[14], loot[21], loot[33] }, ','))
end
function SCENE.history()
  for i = 1, 24 do
    ProblemLootcouncilDB.history[i] = { t = time() - math.floor(i / 9) * 7 * 86400 - i * 240, item = loot[i * 2], to = ({ 'Bob', 'Cara', 'Dan', 'Aldrea', 'Garrow', 'Lystra', 'Oswin' })[i % 7 + 1], resp = (i % 3) + 1, as = NS.answerName((i % 3) + 1), guide = 'warrior/arms', rank = 'BiS' }
  end
  slash('history')
end
function SCENE.settings()
  from('Lead', 'END', 'r1')
  MOCK.roster = { { 'Tester', 2, 'WARRIOR' }, { 'Bob', 0, 'WARRIOR' }, { 'Cara', 0, 'WARRIOR' }, { 'Dan', 1, 'MAGE' } }
  for i = 5, 26 do MOCK.roster[i] = { 'Raider' .. i, 0, 'WARRIOR' } end
  ProblemLootcouncilDB.council = { Cara = true, Dan = true }
  slash('settings')
end
`;

const body = checkSrc.slice(0, cut)
  .replace("NS = {}\n`, '=stubs');", "NS = {}\n`, '=stubs');\nrun(RECORD, '=record'); run('ITEM_NAMES = {' + Object.entries(names).map(([i, n]) => '[' + i + ']=' + JSON.stringify(n)).join(',') + '}', '=names');")
  + `\nrun(SCENES, '=scenes'); return scene => { run('SCENE.' + scene + '()', '=scene'); return run('return DUMP()', '=dump'); };`;
if (!body.includes("run(RECORD, '=record')")) throw new Error('check.js changed: the stubs line was not found');
const dump = new Function('require', '__dirname', 'RECORD', 'SCENES', 'names', body)(require, __dirname, RECORD, SCENES, names);

// ---------------------------------------------------------------- layout
const SCREEN = { x: 0, y: 0, w: 1400, h: 700 };
const FONTS = {
  GameFontNormal: [12, '#ffd100'], GameFontNormalSmall: [10, '#ffd100'], GameFontNormalLarge: [16, '#ffd100'],
  GameFontHighlight: [12, '#fff'], GameFontHighlightSmall: [10, '#fff'], GameFontDisable: [12, '#808080'],
  GameFontDisableSmall: [10, '#808080'], ChatFontNormal: [13, '#fff'],
};
const AX = { LEFT: 0, CENTER: 0.5, RIGHT: 1 }, AY = { TOP: 0, CENTER: 0.5, BOTTOM: 1 };
function split(p) {
  const v = p.startsWith('TOP') ? 'TOP' : p.startsWith('BOTTOM') ? 'BOTTOM' : 'CENTER';
  const h = p.endsWith('LEFT') ? 'LEFT' : p.endsWith('RIGHT') ? 'RIGHT' : 'CENTER';
  return [AX[h], AY[v]];
}
function textOf(t) {
  return t.replace(/&/g, '&amp;').replace(/</g, '&lt;')
    .replace(/\|H[^|]*\|h(.*?)\|h/g, '$1')
    .replace(/\|c[0-9a-fA-F]{2}([0-9a-fA-F]{6})(.*?)(\|r|$)/g, '<span style="color:#$1">$2</span>')
    .replace(/\|r/g, '');
}
function plain(t) { return t.replace(/\|H[^|]*\|h(.*?)\|h/g, '$1').replace(/\|c[0-9a-fA-F]{8}/g, '').replace(/\|r/g, ''); }
function rgba(c) { return `rgba(${Math.round(c[0] * 255)},${Math.round(c[1] * 255)},${Math.round(c[2] * 255)},${c[3]})`; }

function page(objs, title) {
  const by = new Map(objs.map(o => [o.i, o]));
  const rects = new Map();
  const fontOf = o => FONTS[o.font] || (o.k === 'Button' || o.k === 'CheckButton' ? FONTS.GameFontNormalSmall : FONTS.GameFontHighlightSmall);
  function size(o) {
    let w = o.w, h = o.h;
    if (o.k === 'FontString') {
      const f = fontOf(o);
      h = f[0] + 3;
      if (!o.ws) w = Math.ceil(plain(o.text).length * f[0] * 0.56);
    }
    return [w, h];
  }
  function rect(o, depth = 0) {
    if (!o) return SCREEN;
    if (rects.has(o.i)) return rects.get(o.i);
    if (depth > 60) return SCREEN;
    const parent = o.p ? by.get(o.p) : null;
    let [w, h] = size(o);
    let l, r, t, b, cx, cy;
    const pts = o.pts.length ? o.pts : (o.k === 'Texture' || o.k === 'FontString' ? [['TOPLEFT', null, 'TOPLEFT', 0, 0], ['BOTTOMRIGHT', null, 'BOTTOMRIGHT', 0, 0]] : [['CENTER', null, 'CENTER', 0, 0]]);
    for (const [p, rel, rp, x, y] of pts) {
      const R = rect(rel ? by.get(rel) : parent, depth + 1);
      const [ax, ay] = split(rp), [sx, sy] = split(p);
      const px = R.x + R.w * ax + x, py = R.y + R.h * ay - y;
      if (sx === 0) l = px; else if (sx === 1) r = px; else cx = px;
      if (sy === 0) t = py; else if (sy === 1) b = py; else cy = py;
    }
    if (l !== undefined && r !== undefined) w = r - l;
    if (t !== undefined && b !== undefined) h = b - t;
    const x = l !== undefined ? l : r !== undefined ? r - w : (cx !== undefined ? cx : 0) - w / 2;
    const y = t !== undefined ? t : b !== undefined ? b - h : (cy !== undefined ? cy : 0) - h / 2;
    const res = { x, y, w, h };
    rects.set(o.i, res);
    return res;
  }
  const visible = o => { for (let q = o; q; q = q.p ? by.get(q.p) : null) if (!q.shown) return false; return true; };
  const root = objs.find(o => o.name === 'ProblemLootcouncilFrame');
  const inWindow = o => { for (let q = o; q; q = q.p ? by.get(q.p) : null) if (q === root) return true; return false; };
  const LAYER = { BACKGROUND: 0, BORDER: 1, ARTWORK: 2, OVERLAY: 3, '': 2 };
  const html = [], notes = [];
  const W = rect(root);
  let z = 0;
  const depthOf = o => { let d = 0; for (let q = o; q.p; q = by.get(q.p)) d++; return d; };
  for (const o of objs) {
    if (!inWindow(o) || !visible(o) || o.layer === 'HIGHLIGHT') continue;
    const R = rect(o);
    // frames in the order they were made; what a frame draws sits between it and its children
    const zi = depthOf(o) * 10 + (o.k === 'Texture' ? LAYER[o.layer] ?? 2 : o.k === 'FontString' ? 5 : 0) + (++z) / 100000;
    const pos = `left:${(R.x - W.x).toFixed(1)}px;top:${(R.y - W.y).toFixed(1)}px;width:${R.w.toFixed(1)}px;height:${R.h.toFixed(1)}px;z-index:${Math.round(zi * 1000)};`;
    if (o.k === 'Texture') {
      if (o.color) html.push(`<div style="${pos}background:${rgba(o.color)}"></div>`);
      else if (o.tex) html.push(`<div class="art" style="${pos}"></div>`);
    } else if (o.k === 'FontString') {
      const f = fontOf(o);
      const own = by.get(o.p);
      html.push(`<div class="t" style="${pos}font-size:${f[0]}px;color:${f[1]};text-align:${(o.jh || 'left').toLowerCase()};${o.ws ? '' : 'overflow:visible;'}">${textOf(o.text)}</div>`);
      // a text that runs out of the window, or out of the area it sits in, is a fault of the layout
      const need = plain(o.text).length * f[0] * 0.56;
      if (o.text && (R.x + Math.min(need, R.w) > W.x + W.w + 1 || R.y + R.h > W.y + W.h + 1 || R.x < W.x - 1)) notes.push('outside the window: "' + plain(o.text).slice(0, 50) + '"');
      if (o.text && o.ws && need > R.w + 12 && own) notes.push('cut short (' + Math.round(need) + ' > ' + Math.round(R.w) + '): "' + plain(o.text).slice(0, 60) + '"');
    } else {
      let css = '';
      if (o.bg) css += `background:${rgba(o.bg)};`;
      if (o.edge) css += `outline:1px solid ${rgba(o.edge)};outline-offset:-1px;`;
      let inner = '';
      if ((o.k === 'Button' || o.k === 'EditBox') && o.text) {
        const f = fontOf(o);
        const colour = o.k === 'Button' && !o.enabled ? '#707070' : f[1];
        inner = `<div class="t" style="position:static;line-height:${R.h.toFixed(0)}px;font-size:${f[0]}px;color:${colour};text-align:${o.k === 'Button' ? 'center' : 'left'};padding:0 6px">${textOf(o.text)}</div>`;
        const need = plain(o.text).length * f[0] * 0.56 + 10;
        if (need > R.w + 2) notes.push('a ' + o.k + ' too narrow for its text (' + Math.round(need) + ' > ' + Math.round(R.w) + '): "' + plain(o.text).slice(0, 50) + '"');
      }
      if (o.k === 'CheckButton' && o.checked) inner = `<div class="t" style="position:static;line-height:${R.h.toFixed(0)}px;text-align:center;color:#ffd100;font-size:${Math.round(R.h * 0.8)}px">&#10003;</div>`;
      if (css) html.push(`<div style="${pos}${css}"></div>`);
      // the text of a button lies over what the button draws
      if (inner) html.push(`<div style="${pos.replace(/z-index:\d+/, 'z-index:' + Math.round((zi + 6) * 1000))}">${inner}</div>`);
    }
  }
  const doc = `<!doctype html><meta charset="utf-8"><title>${title}</title>
<style>body{margin:0;background:#1a2620;font-family:"Friz Quadrata TT","Palatino Linotype",Georgia,serif}
#w{position:relative;margin:20px;width:${W.w}px;height:${W.h}px;overflow:hidden}
#w div{position:absolute;box-sizing:border-box}
.t{white-space:nowrap;overflow:hidden;line-height:1.25}
.art{background:#3a3a44;outline:1px solid #555}</style>
<div id="w">${html.join('\n')}</div>`;
  return { doc, notes, size: W };
}

for (const scene of ['idle', 'council', 'loot', 'history', 'settings']) {
  const { doc, notes } = page(JSON.parse(dump(scene)), scene);
  fs.writeFileSync(path.join(OUT, scene + '.html'), doc);
  console.log(scene + ': ' + (notes.length ? notes.length + ' to look at' : 'nothing sticks out'));
  for (const n of [...new Set(notes)]) console.log('  ' + n);
}
