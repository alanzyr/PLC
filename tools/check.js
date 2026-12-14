// Runs Problem Lootcouncil outside the game: fengari (a Lua VM in JavaScript) and the game stand-in of the Ret Sim addon.
// It shows that no line of the addon fails and that the session rules hold. It cannot show what the real client
// answers or how the windows look: that takes a test in the game.
const fs = require('fs'), path = require('path');
const SIM_TOOLS = path.join(__dirname, '..', '..', 'addon', 'tools');
const { lua, lauxlib, lualib, to_luastring, to_jsstring } = require(path.join(SIM_TOOLS, 'node_modules', 'fengari'));
const ADDON_DIR = path.join(__dirname, '..', 'ProblemLootcouncil');

const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);
function run(code, name) {
  if (lauxlib.luaL_loadbuffer(L, to_luastring(code), null, to_luastring(name)) !== lua.LUA_OK || lua.lua_pcall(L, 0, 1, 0) !== lua.LUA_OK)
    throw new Error('Lua: ' + to_jsstring(lua.lua_tostring(L, -1)));
  const v = lua.lua_type(L, -1) === lua.LUA_TSTRING ? to_jsstring(lua.lua_tostring(L, -1)) : null;
  lua.lua_pop(L, 1);
  return v;
}
function setGlobal(name, text) { lua.lua_pushstring(L, to_luastring(text)); lua.lua_setglobal(L, to_luastring(name)); }

run('unpack = unpack or table.unpack', '=prelude');
run(fs.readFileSync(path.join(SIM_TOOLS, 'wow-mock.lua'), 'utf8'), '@wow-mock.lua');
run(`
MOCK.roster, MOCK.sent, MOCK.said, MOCK.worn = nil, {}, {}, {}
time, date = os.time, os.date
function UnitClass() return 'Class', MOCK.class end
function IsInRaid() return MOCK.roster ~= nil and not MOCK.party end
-- the units of the group: the roster in its order for a raid, and without the player for a party
local function member(unit)
  if not MOCK.roster then return nil end
  local kind, i = unit:match('^(%a+)(%d+)$')
  if unit == 'player' then for _, m in ipairs(MOCK.roster) do if m[1]:gsub('%-.*', '') == 'Tester' then return m end end end
  if kind == 'raid' and not MOCK.party then return MOCK.roster[tonumber(i)] end
  if kind == 'party' and MOCK.party then
    local k = 0
    for _, m in ipairs(MOCK.roster) do if m[1]:gsub('%-.*', '') ~= 'Tester' then k = k + 1; if k == tonumber(i) then return m end end end
  end
end
function UnitName(unit) if unit == 'player' or not unit then return 'Tester' end; local m = member(unit); return m and m[1] or nil end
function UnitIsUnit(a, b) local x, y = member(a), member(b); return x ~= nil and x == y end
function GetLootMethod() if MOCK.loot then return MOCK.loot[1], MOCK.loot[2], MOCK.loot[3] end; return 'group' end
function IsInGroup() return MOCK.roster ~= nil end
function GetNumGroupMembers() return MOCK.roster and #MOCK.roster or 0 end
function GetRaidRosterInfo(i) local m = MOCK.roster[i]; return m[1], m[2], 1, 60, 'Class', m[3], 'Zone', true, false, nil, m[4] or false end
function UnitIsGroupLeader(unit) if MOCK.noLeaderUnit then return false end; local m = member(unit); return m ~= nil and m[2] == 2 end
function GetInventoryItemID(_, slot) return MOCK.worn[slot] end
function SendChatMessage(text, channel) MOCK.said[#MOCK.said + 1] = channel .. ': ' .. text end
RAID_CLASS_COLORS = { WARRIOR = { r = 0.78, g = 0.61, b = 0.43 } }
C_Item = {
  GetItemInfo = function(id) if MOCK.known and MOCK.known[id] then return 'Item' .. id, '[Item' .. id .. ']' end end,
  GetItemInfoInstant = function(id) local k = MOCK.kind and MOCK.kind[tonumber(id)] or { 4, 0 }; return id, 'Armor', 'Plate', MOCK.loc or 'INVTYPE_FINGER', 'icon' .. id, k[1], k[2] end,
}
C_ChatInfo = {
  RegisterAddonMessagePrefix = function(p) MOCK.prefix = p end,
  SendAddonMessage = function(prefix, msg, channel)
    assert(#msg <= 255, 'a message of ' .. #msg .. ' characters')
    MOCK.sent[#MOCK.sent + 1] = msg
    if not MOCK.noEcho then MOCK.fire('CHAT_MSG_ADDON', prefix, msg, channel, 'Tester-Mock') end
  end,
}
NS = {}
`, '=stubs');
const toc = fs.readFileSync(path.join(ADDON_DIR, 'ProblemLootcouncil.toc'), 'utf8');
for (const f of toc.split(/\r?\n/).map(l => l.trim()).filter(l => /\.lua$/.test(l))) {
  setGlobal('__src', fs.readFileSync(path.join(ADDON_DIR, f), 'utf8'));
  run('return assert(load(__src, "@' + f + '"))("ProblemLootcouncil", NS)', '=load ' + f);
}
console.log(run(fs.readFileSync(path.join(__dirname, 'test.lua'), 'utf8'), '@test.lua'));
