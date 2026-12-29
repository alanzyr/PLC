-- Problem Lootcouncil: the session, the messages between players, the saved data and the slash command.
-- A session belongs to the group leader (or master looter). Everyone answers on each item, council members vote,
-- the leader awards. Ranks come from Data.lua (Wowhead's best in slot guides for WoW: Forever).
local ADDON, V = ...

V.PREFIX = 'ProblemLC'
V.VERSION = '0.4.5'              -- the same as in the toc file
V.RESPONSES = { 'Mainspec', 'Minor upgrade', 'Offspec', 'Pass' }

V.MIN_ANSWERS, V.MAX_ANSWERS = 2, 6

-- The answer buttons: how many there are and what they are called is up to the player. Those of whoever opens a
-- session are sent with it, so that everyone in it has the same ones. What an answer means stays with its place:
-- the first is the main one, the last is a pass.
local function cleanName(text)
  text = strtrim(((text or ''):gsub('[%c%^|,]', '')))
  if text == '' then return nil end
  return text:sub(1, 16)
end
function V.defaultAnswerName(n, count)
  if n == count then return V.RESPONSES[4] end
  return V.RESPONSES[n <= 3 and n or 0] or ('Option ' .. n)
end
-- in a session its answers count, and outside one the player's own
function V.answerCount()
  if V.session then return V.session.count or 4 end
  return ProblemLootcouncilDB.answerCount or 4
end
function V.answerName(n)
  local names = ProblemLootcouncilDB.answers
  if V.session then names = V.session.names or {} end
  return names[n] or V.defaultAnswerName(n, V.answerCount())
end
function V.setAnswerName(n, text) ProblemLootcouncilDB.answers[n] = cleanName(text) end
-- take one answer button away: those after it move up a place and keep their names
function V.removeAnswer(n)
  local count = ProblemLootcouncilDB.answerCount or 4
  if count <= V.MIN_ANSWERS or n < 1 or n > count then return end
  local names = {}
  for i = 1, count do names[i] = ProblemLootcouncilDB.answers[i] or V.defaultAnswerName(i, count) end
  table.remove(names, n)
  ProblemLootcouncilDB.answerCount, ProblemLootcouncilDB.answers = count - 1, {}
  for i, name in ipairs(names) do
    if name ~= V.defaultAnswerName(i, count - 1) then ProblemLootcouncilDB.answers[i] = name end
  end
end
function V.setAnswerCount(count)
  count = math.max(V.MIN_ANSWERS, math.min(V.MAX_ANSWERS, count))
  ProblemLootcouncilDB.answerCount = count
  for n = count + 1, V.MAX_ANSWERS do ProblemLootcouncilDB.answers[n] = nil end
end
V.TIER_COLOR = { 'ffff8000', 'ffa335ee', 'ff0070dd', 'ff1eff00', 'ff9d9d9d' }
local MAX_IDS = 25          -- item ids in one message (a message holds 255 characters)

local unpack = unpack or table.unpack
local getItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local getItemInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

function V.print(text) DEFAULT_CHAT_FRAME:AddMessage('|cff33ff99Problem Lootcouncil|r: ' .. text) end

-- Names. Every player is known by one name, whatever form the game gives it in.
-- WoW: Forever has region-wide unique names: a character is "First Last", with no realm. There UnitName(unit) gives the
-- first name and, as its second value, the surname; the raid roster gives "First Last"; and the sender of an addon
-- message comes as "First-Last", often with the server's label after it: "First-Last-Server". All of them become
-- "First Last" (or "First" for a character without a surname).
-- On a client without such names a player is the name without the realm, as before.
local function secret(v) return issecretvalue ~= nil and issecretvalue(v) or false end
local regional
function V.regional()
  if regional == nil then
    regional = false
    if RegionalUniqueNamesEnabled then
      local ok, on = pcall(RegionalUniqueNamesEnabled)
      regional = ok and on == true
    end
  end
  return regional
end
function V.forgetNames() regional = nil end                           -- ask the game again (the checks do)
local function short(name)
  if type(name) ~= 'string' or secret(name) or name == '' then return nil end
  if V.regional() then
    local words = {}
    for w in name:gmatch('[^%s%-]+') do words[#words + 1] = w end
    if #words == 0 then return nil end
    -- a last part that is the label of my server is no surname
    local realm = (GetNormalizedRealmName and GetNormalizedRealmName()) or (GetRealmName and GetRealmName()) or ''
    local label = type(realm) == 'string' and realm:gsub('[%s%-]', ''):lower() or ''
    if #words > 1 and label ~= '' and words[#words]:lower() == label then words[#words] = nil end
    if #words == 1 then return words[1] end
    return words[1] .. ' ' .. words[2]
  end
  if Ambiguate then name = Ambiguate(name, 'none') end
  return (name:gsub('%-.*$', ''))
end
V.short = short
-- the name of a unit: with regional names the second value of UnitName is the surname (elsewhere it is the realm)
local function unitName(unit)
  local name, second = UnitName(unit)
  if type(name) ~= 'string' or secret(name) then return nil end
  if V.regional() and type(second) == 'string' and not secret(second) and second ~= '' and not name:find(' ', 1, true) then
    name = name .. ' ' .. second
  end
  return short(name)
end
V.unitName = unitName
function V.me() return unitName('player') end
-- Is this name the player, in whatever form the game gives it: plain, with a realm, or as a unit of the group.
function V.isMe(name)
  if not name then return false end
  if name == UnitName('player') or short(name) == V.me() then return true end
  if UnitIsUnit then
    local ok, same = pcall(UnitIsUnit, name, 'player')
    if ok and same then return true end
  end
  return false
end
function V.myClass() local _, class = UnitClass('player'); return class end

-- ---------------------------------------------------------------- ranks
local guideByKey = {}
for _, g in ipairs(V.GUIDES) do guideByKey[g.key] = g end
function V.guide(key) return guideByKey[key] end

function V.guidesFor(class)
  local list = {}
  for _, g in ipairs(V.GUIDES) do if g.class == class then list[#list + 1] = g end end
  return list
end

-- the tier (1 best in slot .. 5 only listed) and Wowhead's words for an item in a guide; nil when it is not listed
function V.rank(key, id)
  local text = V.BIS[key] and V.BIS[key][tonumber(id)]
  if not text then return nil end
  return tonumber(text:sub(1, 1)), text:sub(2)
end

function V.rankText(key, id)
  local tier, label = V.rank(key, id)
  if not tier then return '|cff808080not listed|r' end
  return '|c' .. V.TIER_COLOR[tier] .. label .. '|r'
end

-- The guides the player can be in: those of the talent tree the active talents are in (Spec.lua), which is one guide
-- for every tree but Feral, with its guide for cats and its guide for bears. When the game does not give the talents
-- out, every guide of the class. The second value says whether the talents were read.
function V.myGuides()
  local list = V.guidesFor(V.myClass())
  local tab = V.specTab and V.specTab()
  if tab then
    local of = {}
    for _, g in ipairs(list) do if g.tab == tab then of[#of + 1] = g end end
    if #of > 0 then return of, true end
  end
  return list, false
end

-- the guide the player's ranks are read from: the one of their talents; where there is more than one to pick from,
-- the one picked with the Spec button, and the first until then
function V.myGuide()
  local list = V.myGuides()
  local key = ProblemLootcouncilCharDB and ProblemLootcouncilCharDB.guide
  for _, g in ipairs(list) do if g.key == key then return key end end
  return list[1] and list[1].key
end

-- the next guide the player can be in; false when the talents leave nothing to pick
function V.nextGuide()
  local list, now = V.myGuides(), V.myGuide()
  if #list < 2 then return false end
  for i, g in ipairs(list) do if g.key == now then ProblemLootcouncilCharDB.guide = list[i % #list + 1].key; return true end end
  return false
end

-- every guide of another class that calls the item best in slot, as "Arms Warrior, Fire Mage"
function V.bisFor(id, exceptClass)
  local names = {}
  for _, g in ipairs(V.GUIDES) do
    if g.class ~= exceptClass and V.rank(g.key, id) == 1 then
      names[#names + 1] = g.name .. ' ' .. g.class:sub(1, 1) .. g.class:sub(2):lower()
    end
  end
  return table.concat(names, ', ')
end

-- ---------------------------------------------------------------- items
local SLOTS = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CLOAK = { 15 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
  INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_FINGER = { 11, 12 },
  INVTYPE_TRINKET = { 13, 14 }, INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 },
  INVTYPE_HOLDABLE = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}

-- name, link and icon; the name is "item 123" until the game has loaded the item
function V.item(id)
  id = tonumber(id)
  local name, link = getItemInfo(id)
  local _, _, _, loc, icon = getItemInstant(id)
  if not name and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
  return name or ('item ' .. id), link or ('item ' .. id), icon, loc
end

-- what the player wears where the item would go, as "id" or "id,id"
function V.worn(id)
  local _, _, _, loc = V.item(id)
  local ids = {}
  for _, slot in ipairs(SLOTS[loc] or {}) do
    local have = GetInventoryItemID('player', slot)
    if have then ids[#ids + 1] = have end
  end
  return table.concat(ids, ',')
end

-- ---------------------------------------------------------------- the group
function V.channel()
  if IsInRaid() then return 'RAID' end
  if IsInGroup and IsInGroup() then return 'PARTY' end
  return nil
end

-- may this player run a session: the leader or master looter of the group, or anyone who is alone
-- The game is asked in more than one way, and one yes is enough: the names of the roster, the unit itself, and the
-- loot method. A player who leads and loots must never be turned away because one of them answers oddly.
local function leads(unit) return UnitIsGroupLeader and UnitIsGroupLeader(unit) and true or false end
local function isUnit(unit, name)
  if name == V.me() and UnitIsUnit and UnitIsUnit(unit, 'player') then return true end
  return unitName(unit) == name
end
-- the master looter as the loot method names them: 'player', 'partyN', 'raidN', or nothing
local function masterLooter()
  local get = GetLootMethod or (C_PartyInfo and C_PartyInfo.GetLootMethod)
  if not get then return nil end
  local method, party, raid = get()
  if method ~= 'master' and method ~= 2 then return nil end
  if raid and raid > 0 then return 'raid' .. raid end
  if party == 0 then return 'player' end
  if party and party > 0 then return 'party' .. party end
  return nil
end
function V.isLeader(name)
  if not name then return false end
  if not V.channel() then return name == V.me() end
  if name == V.me() and leads('player') then return true end
  local looter = masterLooter()
  if looter and isUnit(looter, name) then return true end
  if IsInRaid() then
    for i = 1, GetNumGroupMembers() do
      local n, rank, _, _, _, _, _, _, _, _, loots = GetRaidRosterInfo(i)
      if (n and short(n) == name) or isUnit('raid' .. i, name) then
        if rank == 2 or loots == true or leads('raid' .. i) then return true end
      end
    end
    return false
  end
  for i = 1, 4 do
    if isUnit('party' .. i, name) and leads('party' .. i) then return true end
  end
  return false
end

-- everyone in the raid or party, the player first and the rest by name: { name, class }
function V.groupMembers()
  local list, seen = {}, {}
  local function add(name, class)
    name = short(name)
    if name and not seen[name] then seen[name] = true; list[#list + 1] = { name = name, class = class } end
  end
  if IsInRaid() then
    for i = 1, GetNumGroupMembers() do
      local n, _, _, _, _, class = GetRaidRosterInfo(i)
      add(n, class)
    end
  elseif V.channel() then
    add(V.me(), V.myClass())
    for i = 1, 4 do
      local n = unitName('party' .. i)
      if n then local _, class = UnitClass('party' .. i); add(n, class) end
    end
  end
  local me = V.me()
  table.sort(list, function(a, b)
    if (a.name == me) ~= (b.name == me) then return a.name == me end
    return a.name < b.name
  end)
  return list
end

-- what Wowhead calls best in the slot of an item, for a guide: the item ids, and whether the item is one of them.
-- Nothing when the guide does not list the item.
function V.bestInSlot(key, id)
  local slot = V.SLOT_OF[key] and V.SLOT_OF[key][tonumber(id)]
  local text = slot and V.SLOT_BEST[key][slot]
  if not text then return nil end
  local ids, this = {}, false
  for best in text:gmatch('%d+') do
    ids[#ids + 1] = tonumber(best)
    if tonumber(best) == tonumber(id) then this = true end
  end
  return ids, this
end

-- Sending. Messages wait in a queue and go out in order. The game says for each one how it went: sent, throttled
-- (too many at once: wait a second and try again), or refused because addon messages are blocked, as they are during
-- a boss fight (wait, and try again when the fight is over). Nothing is dropped: an answer given in the middle of a
-- fight reaches the group after it.
local queue, waiting = {}, false
V.comm = { sent = 0, throttled = 0, held = 0, blocked = false, last = nil }
local pump
local function later(seconds)
  if waiting then return end
  if not (C_Timer and C_Timer.After) then return end                 -- then the events below try again
  waiting = true
  C_Timer.After(seconds, function() waiting = false; pump() end)
end
pump = function()
  while #queue > 0 do
    local channel = V.channel()
    if not channel then queue = {}; return end                       -- no group any more: nobody to tell
    local ok, result = pcall(C_ChatInfo.SendAddonMessage, V.PREFIX, queue[1], channel)
    V.comm.last = ok and tostring(result) or ('error: ' .. tostring(result))
    if not ok then
      table.remove(queue, 1)                                         -- a message the game cannot take at all
    elseif result == 3 or result == 8 then                           -- AddonMessageThrottle, ChannelThrottle
      V.comm.throttled = V.comm.throttled + 1
      return later(1)
    elseif result == 11 then                                         -- AddOnMessageLockdown: a boss fight
      if not V.comm.blocked then V.comm.blocked = true; V.comm.held = V.comm.held + 1 end
      return later(2)
    else
      V.comm.blocked = false
      V.comm.sent = V.comm.sent + 1
      table.remove(queue, 1)
    end
  end
end
V.pump = function() pump() end
function V.queued() return #queue end

function V.send(...)
  local msg = table.concat({ ... }, '^')
  local channel = V.channel()
  if V.session and V.session.test and V.session.alone then channel = nil end        -- a test started alone never leaves this player
  -- the player's own message is handled here and now, not when the game sends it back: not every server does
  if channel then queue[#queue + 1] = msg; pump() end
  V.receive(msg, V.me())
end

-- ---------------------------------------------------------------- the session
-- V.session = { id, leader, council = { name = true }, items = { { id, answers = { name = { resp, guide, class, worn, note } },
--               votes = { voter = candidate }, winner } } }
local function changed() if V.refresh then V.refresh() end end
local function mine(sid) return V.session and V.session.id == sid end
local function ids(text)
  local list = {}
  for id in (text or ''):gmatch('%d+') do list[#list + 1] = tonumber(id) end
  return list
end
local function addItems(text)
  for _, id in ipairs(ids(text)) do
    V.session.items[#V.session.items + 1] = { id = id, answers = {}, votes = {} }
    V.item(id)
  end
end

-- Items the class of the player cannot use are passed on without asking, so that no one waits for that answer.
-- The rule is a careful one: an item is only passed on when its kind is one the class certainly cannot use, and
-- never when a Wowhead guide of the class lists it. Kinds that WoW: Forever may have opened to a class are left alone.
local ARMOR_MAX = { WARRIOR = 4, PALADIN = 4, HUNTER = 3, SHAMAN = 3, ROGUE = 2, DRUID = 2, PRIEST = 1, MAGE = 1, WARLOCK = 1 }
-- shields, librams, idols and totems, by the armor subclass of the game
local ARMOR_OF = { [6] = { WARRIOR = true, PALADIN = true, SHAMAN = true }, [7] = { PALADIN = true }, [8] = { DRUID = true }, [9] = { SHAMAN = true } }
-- weapon subclasses of the game: 0/1 axes, 2 bows, 3 guns, 4/5 maces, 6 polearms, 7/8 swords, 10 staves, 13 fist
-- weapons, 15 daggers, 16 thrown, 18 crossbows, 19 wands. Others are not judged.
local WEAPON_KINDS = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18, 19 }
local WEAPONS = {
  WARRIOR = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18 },
  PALADIN = { 0, 1, 4, 5, 6, 7, 8 },
  HUNTER = { 0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18 },
  ROGUE = { 0, 2, 3, 4, 7, 13, 15, 16, 18 },             -- one-handed axes are new to rogues in Forever
  PRIEST = { 4, 10, 15, 19 },
  SHAMAN = { 0, 1, 4, 5, 10, 13, 15 },
  MAGE = { 7, 10, 15, 19 },
  WARLOCK = { 7, 10, 15, 19 },
  DRUID = { 4, 5, 6, 10, 13, 15 },                       -- polearms: reported for Forever, not confirmed, so left alone
}
local judged, usable = {}, {}
for _, kind in ipairs(WEAPON_KINDS) do judged[kind] = true end
for class, kinds in pairs(WEAPONS) do
  usable[class] = {}
  for _, kind in ipairs(kinds) do usable[class][kind] = true end
end
-- "Classes: Warrior, Paladin" in the tooltip of an item, without the class of the player
local function notForClass(id)
  if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink and ITEM_CLASSES_ALLOWED) then return false end
  local data = C_TooltipInfo.GetHyperlink('item:' .. id)
  local mine = UnitClass('player')
  local pattern = '^' .. ITEM_CLASSES_ALLOWED:gsub('%%s', '\1'):gsub('[%(%)%.%+%-%*%?%[%]%^%$]', '%%%0'):gsub('\1', '(.+)') .. '$'
  for _, line in ipairs(data and data.lines or {}) do
    local classes = line.leftText and line.leftText:match(pattern)
    if classes then
      for name in classes:gmatch('[^,]+') do if strtrim(name) == mine then return false end end
      return true
    end
  end
  return false
end
function V.cannotUse(id)
  local class = V.myClass()
  if not ARMOR_MAX[class] then return false end
  for _, g in ipairs(V.guidesFor(class)) do if V.rank(g.key, id) then return false end end
  local get = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if not get then return false end
  local _, _, _, _, _, kind, sub = get(id)
  if kind == 2 and judged[sub] and not usable[class][sub] then return true end
  if kind == 4 and sub and sub >= 1 and sub <= 4 and sub > ARMOR_MAX[class] then return true end
  if kind == 4 and ARMOR_OF[sub] and not ARMOR_OF[sub][class] then return true end
  return notForClass(id)
end
-- A moment after items arrive, when the answer buttons of the session are known: pass on what the class cannot use.
local function autoPass(sid, first)
  local function pass()
    local s = V.session
    if not s or s.id ~= sid or ProblemLootcouncilDB.autoPass == false then return end
    for idx = first, #s.items do
      local item = s.items[idx]
      if not item.winner and not item.answers[V.me()] and V.cannotUse(item.id) then V.respond(idx, V.answerCount(), 'auto: cannot use') end
    end
    if V.afterAutoPass then V.afterAutoPass() end
  end
  if C_Timer and C_Timer.After then C_Timer.After(1, pass) else pass() end
end

function V.isCouncil(name)
  local s = V.session
  return s ~= nil and (s.council[name] == true or s.leader == name)
end

local H = {}
function H.START(from, sid, list)
  if not V.isLeader(from) or not sid or mine(sid) then return end      -- a session arrives once
  V.session = { id = sid, leader = from, council = { [from] = true }, items = {} }
  local first = #V.session.items + 1
  addItems(list)
  autoPass(sid, first)
  V.print(from .. ' opened a loot session with ' .. #V.session.items .. (#V.session.items == 1 and ' item.' or ' items.'))
  if V.open then V.open(true) end
  changed()
end
function H.ADD(from, sid, list)
  if not mine(sid) or from ~= V.session.leader then return end
  local first = #V.session.items + 1
  addItems(list)
  autoPass(sid, first)
  if V.open then V.open() end
  changed()
end
function H.COUNCIL(from, sid, names)
  if not mine(sid) or from ~= V.session.leader then return end
  for name in (names or ''):gmatch('[^,]+') do V.session.council[name] = true end
  if V.open then V.open() end
  changed()
end
-- Who in the group has the addon, and which version: anyone may ask, and everyone who has it answers.
V.versions = {}
function H.VERQ() V.send('VER', V.VERSION) end
function H.VER(from, version)
  V.versions[from] = ((version or '?'):gsub('[^%w%.%-]', '')):sub(1, 12)
  changed()
end
function V.askVersions()
  if V.versionAsked and time() - V.versionAsked < 5 then return end
  V.versions, V.versionAsked = {}, time()
  V.send('VERQ')
end
function H.NAMES(from, sid, ...)
  if not mine(sid) or from ~= V.session.leader then return end
  local count = tonumber((...)) or 4
  if count < V.MIN_ANSWERS or count > V.MAX_ANSWERS then return end
  local names = {}
  for n = 1, count do names[n] = cleanName((select(n + 1, ...))) end
  V.session.count, V.session.names = count, names
  changed()
end
function H.RESP(from, sid, idx, resp, guide, class, worn, note)
  local item = mine(sid) and V.session.items[tonumber(idx)]
  resp = tonumber(resp)
  if not item or item.winner or not resp or resp < 1 or resp > V.answerCount() or resp % 1 ~= 0 then return end
  item.answers[from] = { resp = resp, guide = guide, class = class, worn = worn or '', note = note or '' }
  changed()
end
function H.VOTE(from, sid, idx, candidate, on)
  local item = mine(sid) and V.session.items[tonumber(idx)]
  if not item or item.winner or not V.isCouncil(from) then return end
  item.votes[from] = (on == '1' and item.answers[candidate]) and candidate or nil
  changed()
end
function H.AWARD(from, sid, idx, name)
  local item = mine(sid) and V.session.items[tonumber(idx)]
  if not item or item.winner or from ~= V.session.leader or not name then return end
  item.winner = name
  local a = item.answers[name] or {}
  local _, label = V.rank(a.guide, item.id)
  local _, link = V.item(item.id)
  local how = (a.resp and V.answerName(a.resp) or 'no answer') .. (label and (', Wowhead: ' .. label) or '')
  if not V.session.test then      -- a test session leaves no trace in the history
    -- when the item was handed out is kept by whoever awarded it and so holds the loot: at once when it is their
    -- own, and otherwise when it is traded (owed until then). Nobody else knows, and their history leaves it open.
    local h = { t = time(), item = item.id, to = name, resp = a.resp, as = a.resp and V.answerName(a.resp), guide = a.guide, rank = label }
    if from == V.me() then
      if name == V.me() then h.given = h.t else h.owed = true end
    end
    ProblemLootcouncilDB.history[#ProblemLootcouncilDB.history + 1] = h
  end
  V.print(link .. ' goes to ' .. name .. ' (' .. how .. ').')
  -- whoever awards holds the loot: the item waits for a trade with its winner
  if from == V.me() and name ~= V.me() and not V.session.test then
    local owed = ProblemLootcouncilDB.owed
    owed[#owed + 1] = { item = item.id, to = name, t = time() }
  end
  if from == V.me() and ProblemLootcouncilDB.announce and V.channel() and not V.session.test then
    -- a raid warning in a raid, where the leader may send one; party chat in a party
    SendChatMessage('Problem Lootcouncil: ' .. link .. ' goes to ' .. name .. ' (' .. how .. ').', IsInRaid() and 'RAID_WARNING' or V.channel())
  end
  changed()
end
function H.END(from, sid)
  if not mine(sid) or from ~= V.session.leader then return end
  V.session = nil
  V.print('The loot session is over.')
  changed()
end

function V.receive(msg, sender)
  local p = { strsplit('^', msg) }
  local handler = H[p[1]]
  -- the player is always known by one name, so that the one who opens a session is its leader and on its council
  if handler then handler(V.isMe(sender) and V.me() or short(sender), unpack(p, 2)) end
end

-- ---------------------------------------------------------------- what the player does
local function leading()
  if V.session and V.session.leader == V.me() then return true end
  V.print('Only the one who opened the session can do that.')
  return false
end

local function sendIds(kind, sid, list)
  for i = 1, #list, MAX_IDS do
    V.send(i == 1 and kind or 'ADD', sid, table.concat(list, ',', i, math.min(i + MAX_IDS - 1, #list)))
  end
end

local function sendCouncil(sid)
  local names, len = {}, 0
  for name in pairs(ProblemLootcouncilDB.council) do
    if len + #name > 200 then V.send('COUNCIL', sid, table.concat(names, ',')); names, len = {}, 0 end
    names[#names + 1] = name; len = len + #name + 1
  end
  if #names > 0 then V.send('COUNCIL', sid, table.concat(names, ',')) end
  local own = ProblemLootcouncilDB.answers
  local count = ProblemLootcouncilDB.answerCount or 4
  if next(own) or count ~= 4 then
    local p = { 'NAMES', sid, count }
    for n = 1, count do p[#p + 1] = own[n] or '' end
    V.send(unpack(p))
  end
end

function V.start(list)
  if #list == 0 then return V.print('Name the items: /plc start and shift-click each item.') end
  if not V.isLeader(V.me()) then return V.print('Only the group leader or master looter can open a session.') end
  if V.session and V.session.test then V.session = nil end      -- a real session never grows out of a test
  local sid = tostring(time()) .. math.random(100, 999)
  sendIds('START', sid, list)
  sendCouncil(sid)
end

function V.add(list)
  if #list == 0 then return V.print('Name the items: /plc add and shift-click each item.') end
  if not V.session or (V.session.test and V.channel()) then return V.start(list) end
  if leading() then sendIds('ADD', V.session.id, list) end
end

-- ---------------------------------------------------------------- items put aside by hand
-- Whoever may open a session collects the items first and opens it with all of them at once: V.pending holds their
-- ids in the order they were put aside, and the same item can be there twice (two of it can drop). Loot goes there
-- by itself (V.lootOpened). With a session of this player open, an item added by hand goes straight into the
-- session; loot still waits on the list.
V.pending = {}

-- may this player hand out items now: whoever opened the open session, or without one the leader or master looter
function V.mayAdd()
  local s = V.session
  if s and not s.test then return s.leader == V.me() end
  return V.isLeader(V.me())
end

-- put items aside, or into the open session; the number that was taken
function V.stage(list)
  if #list == 0 then return 0 end
  local s = V.session
  if not V.mayAdd() then
    V.print((s and not s.test) and 'Only the one who opened the session can add items to it.' or 'Only the group leader or master looter can hand out items.')
    return 0
  end
  if s and not s.test then V.add(list); return #list end
  for _, id in ipairs(list) do
    V.pending[#V.pending + 1] = id
    V.item(id)
  end
  -- during a test the list is not on the screen
  if s then V.print(#list .. (#list == 1 and ' item is' or ' items are') .. ' put aside. /plc start opens a session with ' .. (#V.pending == 1 and 'it' or 'all ' .. #V.pending) .. '.') end
  changed()
  return #list
end

function V.unstage(i)
  if V.pending[i] then table.remove(V.pending, i); changed() end
end

function V.clearStaged()
  V.pending = {}
  changed()
end

-- open a session with what was put aside (or add it to the one this player has open)
function V.startStaged()
  if #V.pending == 0 then return V.print('No items are put aside.') end
  local s = V.session
  if s and not s.test then V.add(V.pending) else V.start(V.pending) end
  s = V.session
  if s and not s.test and s.leader == V.me() then V.pending = {}; changed() end
end

-- Raid loot can be traded for a few hours to the players who were there, as long as it was never worn. The game says
-- so in the tooltip of the item: "You may trade this item with players that were also eligible to loot this item for
-- the next 3 hours". That line is how tonight's loot is told from the raid items the player owns.
-- The time left as the tooltip words it ("3 hours"); false for an item without the line; nil when the tooltip of a
-- bag slot cannot be read at all.
local tradePattern
local function tradeLine(text)
  if type(text) ~= 'string' or secret(text) then return nil end
  if not tradePattern then
    local words = type(BIND_TRADE_TIME_REMAINING) == 'string' and BIND_TRADE_TIME_REMAINING
      or 'You may trade this item with players that were also eligible to loot this item for the next %s.'
    tradePattern = '^' .. words:gsub('[%^%$%(%)%.%[%]%*%+%-%?]', '%%%0'):gsub('%%s', '(.+)') .. '$'
  end
  return text:match(tradePattern)
end
local scanTip
function V.tradeTime(bag, slot)
  if C_TooltipInfo and C_TooltipInfo.GetBagItem then
    local ok, data = pcall(C_TooltipInfo.GetBagItem, bag, slot)
    if ok and type(data) == 'table' and type(data.lines) == 'table' then
      for _, line in ipairs(data.lines) do
        local left = tradeLine(line.leftText)
        if left then return left end
      end
      return false
    end
  end
  -- the older way: a tooltip that is never shown, filled with the item and read line by line
  if not scanTip then
    local ok, tip = pcall(CreateFrame, 'GameTooltip', 'ProblemLootcouncilScanTip', nil, 'GameTooltipTemplate')
    scanTip = ok and tip or false
  end
  if scanTip and scanTip.SetBagItem and scanTip.NumLines then
    local ok = pcall(function() scanTip:SetOwner(UIParent, 'ANCHOR_NONE'); scanTip:ClearLines(); scanTip:SetBagItem(bag, slot) end)
    local count = ok and scanTip:NumLines()
    if type(count) == 'number' and count > 0 then
      for i = 1, count do
        local fs = _G['ProblemLootcouncilScanTipTextLeft' .. i]
        local left = fs and tradeLine(fs:GetText())
        if left then return left end
      end
      return false
    end
  end
  return nil
end

-- The items in the bags of the player that drop in a raid and can still be traded, one for every bag slot that holds
-- one. An item whose tooltip cannot be read is taken too: better one too many on the list than loot left out.
-- V.tradeLeft[id] is the time left as the game worded it when the bags were last read.
V.tradeLeft = {}
local raidItem
function V.raidItemsInBags()
  if not raidItem then
    raidItem = {}
    for _, boss in ipairs(V.RAID_LOOT) do for _, id in ipairs(boss) do raidItem[id] = true end end
  end
  local slots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
  local idAt = (C_Container and C_Container.GetContainerItemID) or GetContainerItemID
  local linkAt = (C_Container and C_Container.GetContainerItemLink) or GetContainerItemLink
  local list = {}
  if not slots then return list end
  for bag = 0, NUM_BAG_SLOTS or 4 do
    for slot = 1, slots(bag) or 0 do
      local id = idAt and idAt(bag, slot)
      if not id and linkAt then
        local link = linkAt(bag, slot)
        id = link and tonumber(link:match('item:(%d+)'))
      end
      if id and raidItem[id] then
        local left = V.tradeTime(bag, slot)
        if left ~= false then
          list[#list + 1] = id
          V.tradeLeft[id] = left or nil
        end
      end
    end
  end
  return list
end

-- Put the raid loot in the bags aside (or into the open session). What is on the list already is left out, so that
-- asking twice adds nothing twice. The number that was taken.
function V.stageBags()
  local found, have = V.raidItemsInBags(), {}
  local s = V.session
  if s and not s.test then
    for _, item in ipairs(s.items) do have[item.id] = (have[item.id] or 0) + 1 end
  else
    for _, id in ipairs(V.pending) do have[id] = (have[id] or 0) + 1 end
  end
  local list = {}
  for _, id in ipairs(found) do
    if (have[id] or 0) > 0 then have[id] = have[id] - 1 else list[#list + 1] = id end
  end
  if #list == 0 then
    V.print(#found == 0 and 'There is no raid loot in your bags that can still be traded.' or 'The raid loot in your bags is on the list already.')
    return 0
  end
  return V.stage(list)
end

-- A link the game hands out when an item is shift-clicked: into the field of the window, when the cursor is in it.
-- The game can tell of one click in more than one way, and the link is taken once.
local lastLink, lastAt
function V.linkInserted(link)
  local field = V.addField
  if type(link) ~= 'string' or not field or not field:IsVisible() or not field:HasFocus() then return false end
  local now = GetTime and GetTime() or 0
  if link == lastLink and now == lastAt then return true end
  lastLink, lastAt = link, now
  field:Insert(link .. ' ')
  return true
end

-- An item clicked with Alt or Shift, in a bag or in the loot window, while the window is open on its session tab:
-- the item is put aside. With the cursor in the field of the window a shift-click puts its link there instead,
-- as it does in the chat.
function V.itemClicked(link)
  if type(link) ~= 'string' then return end
  local alt, shift = IsAltKeyDown and IsAltKeyDown(), IsShiftKeyDown and IsShiftKeyDown()
  if not alt and not shift then return end
  if shift and not alt and V.linkInserted(link) then return end
  if not (V.sessionTabShown and V.sessionTabShown()) then return end
  local id = tonumber(link:match('item:(%d+)'))
  if id then V.stage({ id }) end
end

local function hookClicks()
  if not hooksecurefunc then return end
  if HandleModifiedItemClick then hooksecurefunc('HandleModifiedItemClick', function(link) V.itemClicked(link) end) end
  if ChatEdit_InsertLink then hooksecurefunc('ChatEdit_InsertLink', function(link) V.linkInserted(link) end) end
  if ChatFrameUtil and ChatFrameUtil.InsertLink then pcall(hooksecurefunc, ChatFrameUtil, 'InsertLink', function(link) V.linkInserted(link) end) end
end

function V.respond(idx, resp, note)
  if not V.session then return end
  note = (note or ''):gsub('[%^%c|]', ''):sub(1, 60)
  V.send('RESP', V.session.id, idx, resp, V.myGuide() or '', V.myClass() or '', V.worn(V.session.items[idx].id), note)
end

function V.vote(idx, candidate)
  if not V.session or not V.isCouncil(V.me()) then return end
  local on = V.session.items[idx].votes[V.me()] ~= candidate
  V.send('VOTE', V.session.id, idx, candidate, on and '1' or '0')
end

function V.award(idx, name) if leading() then V.send('AWARD', V.session.id, idx, name) end end
function V.finish() if leading() then V.send('END', V.session.id) end end

-- what each player was awarded before, from the history of this player: { name = { main = Mainspec awards, all = every award } }
function V.lootCounts()
  local counts = {}
  for _, h in ipairs(ProblemLootcouncilDB.history) do
    local c = counts[h.to] or { main = 0, all = 0 }
    counts[h.to] = c
    c.all = c.all + 1
    if h.resp == 1 then c.main = c.main + 1 end
  end
  return counts
end

-- the answers on an item, best first: by answer, then by Wowhead rank, then by name
function V.candidates(idx)
  local item, list = V.session.items[idx], {}
  local counts = V.lootCounts()
  for name, a in pairs(item.answers) do
    local tier, label = V.rank(a.guide, item.id)
    local votes = 0
    for _, c in pairs(item.votes) do if c == name then votes = votes + 1 end end
    list[#list + 1] = { name = name, resp = a.resp, guide = a.guide, class = a.class, worn = a.worn, note = a.note,
      tier = tier or 9, label = label, votes = votes, voted = item.votes[V.me()] == name,
      gotMain = counts[name] and counts[name].main or 0, gotAll = counts[name] and counts[name].all or 0 }
  end
  table.sort(list, function(a, b)
    if a.resp ~= b.resp then return a.resp < b.resp end
    if a.tier ~= b.tier then return a.tier < b.tier end
    return a.name < b.name
  end)
  return list
end

-- ---------------------------------------------------------------- the test session
-- Alone: the loot of one raid boss, picked at random, and a made-up raid of one player for every guide. They
-- answer by what Wowhead says of the item for their spec, and two of them sit on the council and vote.
-- Nothing is sent: a player who is alone has no one to send to.
V.TEST_NAMES = { 'Brakka', 'Thunzel', 'Morwick', 'Aldrea', 'Sunhilde', 'Garrow', 'Fenmar', 'Lystra', 'Quillon', 'Vexa', 'Shadeleaf', 'Nimbrel',
  'Oswin', 'Hallowen', 'Umbrix', 'Stormgar', 'Totemo', 'Rainsong', 'Mystrel', 'Pyrelle', 'Frostine', 'Hexabel', 'Grimlow', 'Cindra',
  'Moonfeather', 'Clawdia', 'Bearnard', 'Leafa' }
local TEST_NOTES = { 'last piece I need', 'replaces a blue', 'only if no one else wants it', 'have waited since week one', 'big upgrade' }

-- A test started alone is over the moment the player is in a group: its made-up raiders, answers and votes go with
-- it. A test started in a group stays, for everyone in it.
function V.endTest()
  if not (V.session and V.session.test and V.session.alone) then return end
  V.session = nil
  V.print('The test session ended: you are in a group now.')
  changed()
end

-- A test session is a kind of its own (TEST, not START), so that a live session can never hold made-up raiders:
-- their answers and votes (FAKES) are only taken into a session that is a test, and only from the one who opened it.
function H.TEST(from, sid, list)
  if not V.isLeader(from) or not sid or mine(sid) then return end      -- a session arrives once
  if V.session and not V.session.test then return end           -- a test never takes the place of a live session
  V.session = { id = sid, leader = from, items = {}, test = true, alone = not V.channel(),
    council = { [from] = true, [V.TEST_NAMES[1]] = true, [V.TEST_NAMES[13]] = true } }
  local first = #V.session.items + 1
  addItems(list)
  autoPass(sid, first)
  if from ~= V.me() then V.print(from .. ' opened a test session with a made-up raid. Answer as you like: nothing is kept.') end
  if V.open then V.open(true) end
  changed()
end

-- answers as "raider:answer note, ..." and votes as "voter:candidate, ...", all by the number of the made-up raider
function H.FAKES(from, sid, idx, answers, votes)
  local s = V.session
  local item = mine(sid) and s.test and from == s.leader and s.items[tonumber(idx)]
  if not item then return end
  for i, resp, note in (answers or ''):gmatch('(%d+):(%d)(%d)') do
    local name, g = V.TEST_NAMES[tonumber(i)], V.GUIDES[tonumber(i)]
    if name and g and tonumber(resp) >= 1 and tonumber(resp) <= V.answerCount() then
      item.answers[name] = { resp = tonumber(resp), guide = g.key, class = g.class, worn = '', note = TEST_NOTES[tonumber(note)] or '' }
    end
  end
  for voter, candidate in (votes or ''):gmatch('(%d+):(%d+)') do
    local v, c = V.TEST_NAMES[tonumber(voter)], V.TEST_NAMES[tonumber(candidate)]
    if v and c and s.council[v] and item.answers[c] then item.votes[v] = c end
  end
  changed()
end

function V.testSession()
  if V.session and not V.session.test then return V.print('End the open session first: /plc end') end
  if not V.isLeader(V.me()) then return V.print('In a group only the leader or master looter can start a test session.') end
  V.session = nil
  local boss = V.RAID_LOOT[math.random(#V.RAID_LOOT)]
  local pool, list = {}, {}
  for i, id in ipairs(boss) do pool[i] = id end
  for _ = 1, math.min(4, #pool) do list[#list + 1] = table.remove(pool, math.random(#pool)) end
  local sid = 'test' .. tostring(time()) .. math.random(100, 999)
  V.send('TEST', sid, table.concat(list, ','))
  sendCouncil(sid)
  for idx, id in ipairs(list) do
    local answers, ranked = {}, {}
    for i, g in ipairs(V.GUIDES) do
      local tier, resp = V.rank(g.key, id), nil
      if tier and tier <= 2 then resp = 1
      elseif tier and tier <= 4 then resp = 2
      else
        for _, other in ipairs(V.guidesFor(g.class)) do if V.rank(other.key, id) then resp = 3 end end
      end
      -- a few who could use it pass, and so do a few of those who cannot; the rest of those say nothing
      if math.random(resp and 10 or 6) == 1 then resp = 4 end
      -- with other answer buttons than the usual four: a pass is the last one, the rest keep their place if there is one
      local count = V.answerCount()
      if resp == 4 then resp = count elseif resp then resp = math.min(resp, count - 1) end
      if resp then
        local note = (resp == 1 and math.random(4) == 1) and math.random(#TEST_NOTES) or 0
        answers[#answers + 1] = i .. ':' .. resp .. note
        ranked[#ranked + 1] = { i = i, resp = resp, tier = tier or 9 }
      end
    end
    table.sort(ranked, function(a, b)
      if a.resp ~= b.resp then return a.resp < b.resp end
      if a.tier ~= b.tier then return a.tier < b.tier end
      return a.i < b.i
    end)
    local votes = {}
    if #ranked > 0 then
      for _, voter in ipairs({ 1, 13 }) do votes[#votes + 1] = voter .. ':' .. ranked[math.random(math.min(2, #ranked))].i end
    end
    V.send('FAKES', sid, idx, table.concat(answers, ','), table.concat(votes, ','))
  end
  V.print('Test session: the loot of ' .. boss.boss .. ' in ' .. boss.raid .. ', with a made-up raid. '
    .. (V.channel() and 'Everyone in the group with the addon takes part.' or 'Nothing is sent to anyone.'))
end

-- ---------------------------------------------------------------- loot
-- The leader or master looter opens a corpse or chest in a raid: its items of the chosen quality are put aside, on
-- the list of items to hand out. Nothing is sent to the raid: that takes Start session, or with a session of this
-- player open, the button that adds what was put aside. Each dropped item is taken once, however often the loot
-- window is opened again.
V.AUTO = { off = 0, rare = 3, epic = 4 }
local taken = {}
-- The master looter takes an item of the loot window to their own bags, when that is switched on in the settings.
-- The game hands out master loot by a place in its list of candidates, so the looter is looked up there.
-- Returns whether the game was asked to give the item.
local function lootToMe(slot)
  if type(GiveMasterLoot) ~= 'function' or type(GetMasterLootCandidate) ~= 'function' then return false end
  for i = 1, 40 do
    local ok, name = pcall(GetMasterLootCandidate, slot, i)
    if ok and type(name) == 'string' and short(name) == V.me() then return (pcall(GiveMasterLoot, slot, i)) end
  end
  return false
end
function V.isMasterLooter()
  local looter = masterLooter()
  return looter ~= nil and isUnit(looter, V.me())
end

function V.lootOpened()
  local least = V.AUTO[ProblemLootcouncilDB.auto] or 0
  -- only in a raid: in a party of five the loot is rolled for, and the list would fill with what is long gone
  if least == 0 or not (IsInRaid and IsInRaid()) or not V.isLeader(V.me()) then return end
  if V.session and V.session.leader ~= V.me() then return end
  local list, mine = {}, {}
  for slot = 1, GetNumLootItems() do
    local link = GetLootSlotLink(slot)
    local id = link and tonumber(link:match('item:(%d+)'))
    local _, _, _, _, quality = GetLootSlotInfo(slot)
    if id and (quality or 0) >= least then
      local source = GetLootSourceInfo and GetLootSourceInfo(slot) or 'loot'
      local key = source .. ':' .. slot .. ':' .. id
      if not taken[key] then taken[key] = true; list[#list + 1] = id end
      mine[#mine + 1] = slot
    end
  end
  -- what went on the list goes to the master looter's bags, last slot first so that the slots keep their numbers
  if ProblemLootcouncilDB.lootSelf and V.isMasterLooter() then
    for i = #mine, 1, -1 do lootToMe(mine[i]) end
  end
  if #list == 0 then return end
  for _, id in ipairs(list) do
    V.pending[#V.pending + 1] = id
    V.item(id)
  end
  V.print(#list .. (#list == 1 and ' item' or ' items') .. ' from the loot put aside, ' .. #V.pending .. ' on the list. Nothing is sent until you press '
    .. ((V.session and not V.session.test) and 'Add to the session.' or 'Start session.'))
  changed()
end

-- ---------------------------------------------------------------- trade
-- An awarded item goes into the trade window by itself when a trade with its winner opens, whoever opened the trade.
-- The trade is never accepted here. ProblemLootcouncilDB.owed = { { item, to, t } }: what this player awarded and
-- has not traded yet. An entry leaves the list when the trade went through, or by hand.
-- (The game calls used here are the ones the XNRT addon uses on Forever for the same thing.)
local trade                                     -- the open trade: { partner, placed = { entry }, used = { 'bag:slot' }, before = { [id] = count } }
local function itemCount(id)
  local count = (C_Item and C_Item.GetItemCount) or GetItemCount
  local ok, n = pcall(count, id)
  return ok and type(n) == 'number' and n or 0
end
-- a bag slot that holds the item: one that is tonight's loot (it can still be traded) before any other
local function bagSlotOf(id, used)
  local slots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
  local idAt = (C_Container and C_Container.GetContainerItemID) or GetContainerItemID
  if not slots or not idAt then return nil end
  local otherBag, otherSlot
  for bag = 0, NUM_BAG_SLOTS or 4 do
    for slot = 1, slots(bag) or 0 do
      if idAt(bag, slot) == id and not used[bag .. ':' .. slot] then
        if V.tradeTime(bag, slot) then return bag, slot end
        if not otherBag then otherBag, otherSlot = bag, slot end
      end
    end
  end
  return otherBag, otherSlot
end
local function tradeShown() return TradeFrame ~= nil and TradeFrame:IsShown() == true end

function V.owedTo(name)
  local list = {}
  for _, o in ipairs(ProblemLootcouncilDB.owed) do if o.to == name then list[#list + 1] = o end end
  return list
end
-- the item was handed out: the newest award of it to that player that is still open gets the time
local function markGiven(o)
  for i = #ProblemLootcouncilDB.history, 1, -1 do
    local h = ProblemLootcouncilDB.history[i]
    if h.item == o.item and h.to == o.to and not h.given then h.given, h.owed = time(), nil; return end
  end
end
function V.forgetOwed(i)
  local o = ProblemLootcouncilDB.owed[i]
  if o then markGiven(o); table.remove(ProblemLootcouncilDB.owed, i); changed() end
end
local function settle(entry)
  local owed = ProblemLootcouncilDB.owed
  for i, o in ipairs(owed) do
    if o == entry then
      markGiven(o)
      table.remove(owed, i)
      local _, link = V.item(o.item)
      V.print(link .. ' is traded to ' .. o.to .. '.')
      return
    end
  end
end

-- Tell the group who still has loot to collect: a raid warning in a raid, party chat in a party. One line as long
-- as the chat allows, and a further line when the names and items do not fit.
function V.remindOwed()
  local owed = ProblemLootcouncilDB.owed
  if #owed == 0 then return V.print('Nothing waits for a trade.') end
  local channel = V.channel()
  if not channel then return V.print('You are not in a group.') end
  local order, of = {}, {}
  for _, o in ipairs(owed) do
    if not of[o.to] then of[o.to] = {}; order[#order + 1] = o.to end
    local _, link = V.item(o.item)
    of[o.to][#of[o.to] + 1] = link or ('item ' .. o.item)
  end
  local lines, line = {}, 'Loot to trade, come to ' .. V.me() .. ':'
  for _, name in ipairs(order) do
    local part = ' ' .. name .. ' ' .. table.concat(of[name], ' ')
    if #line + #part > 250 and line:find(':.') then lines[#lines + 1] = line; line = 'Loot to trade:' end
    line = line .. part
  end
  lines[#lines + 1] = line
  for _, text in ipairs(lines) do SendChatMessage(text, IsInRaid() and 'RAID_WARNING' or channel) end
end

-- Is the item in this bag slot one that was awarded and waits for its trade? Then the names of who it waits for.
-- With more copies in the bags than were awarded, the awarded ones are those with the least time left to trade:
-- they dropped first. A copy that dropped later is not one of them.
local function minutesLeft(text)
  if type(text) ~= 'string' then return math.huge end
  local n = tonumber(text:match('%d+')) or 0
  local unit = text:lower()
  if unit:find('hour') or unit:find('hr') then return n * 60 end
  if unit:find('sec') then return n / 60 end
  return n
end
function V.owedInSlot(id, bag, slot)
  local names = {}
  -- only awards of the same raid night: by the next raid the item in the bags is a new drop
  local now = time()
  for _, o in ipairs(ProblemLootcouncilDB.owed or {}) do
    if o.item == id and now - (o.t or 0) < 4 * 3600 then names[#names + 1] = o.to end
  end
  if #names == 0 then return nil end
  local slots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
  local idAt = (C_Container and C_Container.GetContainerItemID) or GetContainerItemID
  if not slots or not idAt then return nil end
  local copies = {}
  for b = 0, NUM_BAG_SLOTS or 4 do
    for s = 1, slots(b) or 0 do
      if idAt(b, s) == id then
        local left = V.tradeTime(b, s)
        if left ~= false then copies[#copies + 1] = { b, s, minutesLeft(left), #copies } end     -- false: it can no longer be traded
      end
    end
  end
  table.sort(copies, function(x, y) if x[3] ~= y[3] then return x[3] < y[3] end return x[4] < y[4] end)
  for i = 1, math.min(#names, #copies) do
    if copies[i][1] == bag and copies[i][2] == slot then return table.concat(names, ', ') end
  end
  return nil
end

-- put what the trade partner was awarded into the trade window, as far as its six places go
function V.placeOwed()
  if not trade or not tradeShown() or not ClickTradeButton or not GetTradePlayerItemLink then return end
  local pickup = (C_Container and C_Container.PickupContainerItem) or PickupContainerItem
  if not pickup then return end
  local missing = {}
  for _, o in ipairs(V.owedTo(trade.partner)) do
    local done = false
    for _, p in ipairs(trade.placed) do if p == o then done = true end end
    if not done then
      local free
      for s = 1, 6 do if not trade.taken[s] and GetTradePlayerItemLink(s) == nil then free = s; break end end
      if not free then break end
      local bag, slot = bagSlotOf(o.item, trade.used)
      if bag then
        trade.before[o.item] = trade.before[o.item] or itemCount(o.item)
        if ClearCursor then ClearCursor() end
        pcall(pickup, bag, slot)
        pcall(ClickTradeButton, free)
        trade.taken[free] = true
        trade.used[bag .. ':' .. slot] = true
        trade.placed[#trade.placed + 1] = o
      else
        local _, link = V.item(o.item)
        missing[#missing + 1] = link
      end
    end
  end
  if #trade.placed > 0 and not trade.told then
    trade.told = true
    V.print(#trade.placed .. (#trade.placed == 1 and ' item' or ' items') .. ' awarded to ' .. trade.partner .. ' put in the trade. Check and accept it yourself.')
  end
  if #missing > 0 then V.print('Awarded to ' .. trade.partner .. ' but not in your bags: ' .. table.concat(missing, ', ') .. '.') end
end

function V.tradeShow()
  local partner = unitName('NPC')
  trade = { partner = partner, placed = {}, used = {}, before = {}, taken = {} }
  if not partner or #V.owedTo(partner) == 0 then return end
  if C_Timer and C_Timer.After then C_Timer.After(0.3, V.placeOwed) else V.placeOwed() end
end
-- what is on this player's side when the trade is accepted: only that much was handed over
function V.tradeAccept(accepted)
  if not trade or accepted ~= 1 or not GetTradePlayerItemLink then return end
  trade.inTrade = {}
  for s = 1, 6 do
    local link = GetTradePlayerItemLink(s)
    local id = type(link) == 'string' and tonumber(link:match('item:(%d+)'))
    if id then trade.inTrade[id] = (trade.inTrade[id] or 0) + 1 end
  end
end
-- the placed items are traded, at most left[id] of each item
local function settlePlaced(t, left)
  for _, o in ipairs(t.placed) do
    local n = left[o.item]
    if n == nil or n > 0 then
      if n then left[o.item] = n - 1 end
      settle(o)
    end
  end
  t.finished = true
  changed()
end
function V.tradeComplete()
  local t = trade
  if not t or t.finished then return end
  local left = {}
  if t.inTrade then for _, o in ipairs(t.placed) do left[o.item] = t.inTrade[o.item] or 0 end end
  settlePlaced(t, left)
end
-- the game's "Trade complete." comes after this; where it cannot be read, the bags tell what left them
function V.tradeClosed()
  local t = trade
  if not t or t.closed then return end
  t.closed = true
  local function byBags()
    if t.finished then return end
    local left = {}
    for _, o in ipairs(t.placed) do left[o.item] = (t.before[o.item] or 0) - itemCount(o.item) end
    settlePlaced(t, left)
  end
  if C_Timer and C_Timer.After then C_Timer.After(1.5, byBags) else byBags() end
end

-- ---------------------------------------------------------------- tooltips
local function tooltipLines(tip, id, bag, slot)
  id = tonumber(id)
  if not id or not ProblemLootcouncilDB or ProblemLootcouncilDB.tooltip == false then return end
  local class, listed = V.myClass(), false
  for _, g in ipairs(V.guidesFor(class)) do
    local tier, label = V.rank(g.key, id)
    if tier then tip:AddDoubleLine('Wowhead ' .. g.name, '|c' .. V.TIER_COLOR[tier] .. label .. '|r'); listed = true end
  end
  local others = V.bisFor(id, class)
  if others ~= '' then tip:AddLine('Best in slot for: ' .. others, 1, 0.82, 0, true); listed = true end
  -- the lists are as old as the day they were read: items changed since then may rank differently by now
  if listed then tip:AddLine('Wowhead lists read ' .. V.BIS_DATE, 0.5, 0.5, 0.5) end
  -- who was awarded this item before, the latest first, from this player's history
  local got, more = {}, 0
  for i = #ProblemLootcouncilDB.history, 1, -1 do
    local h = ProblemLootcouncilDB.history[i]
    if h.item == id then
      if #got < 5 then got[#got + 1] = h.to .. ' (' .. date('%Y-%m-%d', h.t) .. ')' else more = more + 1 end
    end
  end
  if #got > 0 then tip:AddLine('Awarded to: ' .. table.concat(got, ', ') .. (more > 0 and (' and ' .. more .. ' more') or ''), 0.6, 0.8, 1, true) end
  -- the item in the bags that was awarded and still waits for its trade says so; a later drop of the same item does not
  local waits = bag and V.owedInSlot(id, bag, slot)
  if waits then tip:AddLine('Not handed out yet: ' .. waits, 1, 0.5, 0.25, true) end
end
V.tooltipLines = tooltipLines

-- the bag and slot a tooltip is shown for, when it is that of an item in the bags
local function tipSlot(tip)
  local ok, bag, slot = pcall(function()
    local owner = tip:GetOwner()
    if not owner or not owner.GetID then return nil end
    if owner.GetBagID then return owner:GetBagID(), owner:GetID() end
    local name = owner.GetName and owner:GetName()
    if type(name) == 'string' and name:find('^ContainerFrame%d+Item%d+$') then return owner:GetParent():GetID(), owner:GetID() end
  end)
  if ok and type(bag) == 'number' and type(slot) == 'number' then return bag, slot end
end

local function hookTooltips()
  if TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip, data) if data and data.id then tooltipLines(tip, data.id, tipSlot(tip)) end end)
  elseif GameTooltip.HasScript and GameTooltip:HasScript('OnTooltipSetItem') then
    GameTooltip:HookScript('OnTooltipSetItem', function(tip)
      local _, link = tip:GetItem()
      if link then tooltipLines(tip, link:match('item:(%d+)'), tipSlot(tip)) end
    end)
  end
end

-- ---------------------------------------------------------------- history
-- the awards, newest first; with a filter only those whose winner or item name holds that text
-- the awards, newest first: those the search finds (a winner or an item name), of one day (as 2026-12-28) and of
-- one winner, each when given
local function dayOf(h) return date('%Y-%m-%d', h.t) end
function V.historyList(filter, day, player)
  filter = strtrim(filter or ''):lower()
  local list = {}
  for i = #ProblemLootcouncilDB.history, 1, -1 do
    local h = ProblemLootcouncilDB.history[i]
    if (not day or dayOf(h) == day) and (not player or h.to == player) then
      local name = getItemInfo(h.item) or ''
      if filter == '' or h.to:lower():find(filter, 1, true) or name:lower():find(filter, 1, true) then list[#list + 1] = h end
    end
  end
  return list
end
-- the days something was awarded, newest first: { { day, count } }
function V.historyDays()
  local list, at = {}, {}
  for i = #ProblemLootcouncilDB.history, 1, -1 do
    local day = dayOf(ProblemLootcouncilDB.history[i])
    if not at[day] then at[day] = { day, 0 }; list[#list + 1] = at[day] end
    at[day][2] = at[day][2] + 1
  end
  table.sort(list, function(a, b) return a[1] > b[1] end)
  return list
end
-- the winners, of one day when given, by name: { { name, count } }
function V.historyPlayers(day)
  local list, at = {}, {}
  for _, h in ipairs(ProblemLootcouncilDB.history) do
    if not day or dayOf(h) == day then
      if not at[h.to] then at[h.to] = { h.to, 0 }; list[#list + 1] = at[h.to] end
      at[h.to][2] = at[h.to][2] + 1
    end
  end
  table.sort(list, function(a, b) return a[1] < b[1] end)
  return list
end

-- ---------------------------------------------------------------- export
-- the whole history as text for a spreadsheet: one award per line, columns separated by tabs
-- the awards as text, oldest first: all of them, or those of a list (as V.historyList gives it, newest first)
function V.exportText(list)
  local lines = { table.concat({ 'Date', 'Time', 'Item id', 'Item', 'Winner', 'Answer', 'Spec', 'Wowhead rank', 'Handed out' }, '\t') }
  local awards = ProblemLootcouncilDB.history
  if list then
    awards = {}
    for i = #list, 1, -1 do awards[#awards + 1] = list[i] end
  end
  for _, h in ipairs(awards) do
    local name = getItemInfo(h.item) or ''
    local g = V.guide(h.guide)
    local spec = g and (g.name .. ' ' .. g.class:sub(1, 1) .. g.class:sub(2):lower()) or ''
    lines[#lines + 1] = table.concat({ date('%Y-%m-%d', h.t), date('%H:%M', h.t), h.item, name, h.to, h.as or V.RESPONSES[h.resp] or '', spec, h.rank or '',
      h.given and date('%Y-%m-%d %H:%M', h.given) or (h.owed and 'not yet' or '') }, '\t')
  end
  return table.concat(lines, '\n')
end

-- ---------------------------------------------------------------- the slash command
local function help()
  V.print('commands')
  V.print('/plc start [items] - open a session (shift-click the items), or without items: with what you put aside in the window')
  V.print('/plc add [items] - add items to the session')
  V.print('/plc bags - put the raid loot in your bags aside, or into the session you have open')
  V.print('/plc auto epic, auto rare, auto off - what goes on the list of items to hand out when you loot in a raid as leader')
  V.print('/plc end - close the session')
  V.print('/plc show - open the window on the session')
  V.print('/plc settings - the settings tab')
  V.print('/plc minimap - show or hide the minimap button')
  V.print('/plc council add Name, council remove Name, council list')
  V.print('/plc spec - the Wowhead guide your ranks are read from')
  V.print('/plc announce - announce awards as a raid warning, on or off')
  V.print('/plc history - the history tab, with every award')
  V.print('/plc export - every award as text to copy into a spreadsheet')
  V.print('/plc test - a test session with a made-up raid and the loot of a raid boss, alone or with your group')
end

local function linkIds(text)
  local list = {}
  for id in text:gmatch('item:(%d+)') do list[#list + 1] = tonumber(id) end
  if #list == 0 then list = ids(text) end
  return list
end
V.linkIds = linkIds

function V.councilNames()
  local names = {}
  for n in pairs(ProblemLootcouncilDB.council) do names[#names + 1] = n end
  table.sort(names)
  return names
end

local function council(rest)
  local verb, name = rest:match('^(%S+)%s*(.-)%s*$')
  -- "first last" or "first-last" becomes the name as the addon keeps it: "First Last"
  if name and name ~= '' then
    name = name:gsub('(%a)([^%s%-]*)', function(a, b) return a:upper() .. b:lower() end)
    name = short(name) or ''
  end
  if verb == 'add' and name ~= '' then
    ProblemLootcouncilDB.council[name] = true; V.print(name .. ' is on the council from the next session.')
  elseif verb == 'remove' and name ~= '' then
    ProblemLootcouncilDB.council[name] = nil; V.print(name .. ' is off the council from the next session.')
  else
    local names = V.councilNames()
    V.print('Council: the session leader' .. (#names > 0 and (', ' .. table.concat(names, ', ')) or '') .. '.')
  end
end

V.council = council

local function command(text)
  text = strtrim(text or '')
  local verb, rest = text:match('^(%S*)%s*(.*)$')
  verb = verb:lower()
  if verb == 'start' then
    local list = linkIds(rest)
    if #list == 0 and #V.pending > 0 then V.startStaged() else V.start(list) end
  elseif verb == 'add' then V.add(linkIds(rest))
  elseif verb == 'bags' then
    -- what was put aside is read in the window
    if V.stageBags() > 0 and V.open and not (V.session and not V.session.test) then V.open(true) end
  elseif verb == 'end' then if V.session then V.finish() else V.print('No session is open.') end
  elseif verb == 'show' then if V.session and V.open then V.open(true) else V.print('No session is open.') end
  elseif verb == 'council' then council(rest)
  elseif verb == 'settings' or verb == 'config' or verb == 'options' then V.settings()
  elseif verb == 'spec' then
    -- what the talents say, and how that was found: the line to send along when the spec is wrong
    if V.updateSpec then V.updateSpec() end
    local _, read = V.myGuides()
    local _, how = V.specTab()
    local moved = V.nextGuide()
    local g = V.guide(V.myGuide())
    if read then
      V.print('Your talents say ' .. (g and g.name or '?') .. ' (' .. tostring(how) .. ').' .. (moved and ' Type /plc spec again for the other guide of this tree.' or ''))
    else
      V.print('Your talents could not be read (' .. tostring(how) .. '). Your ranks are now read from the ' .. (g and g.name or '?') .. ' guide. Type /plc spec again for the next one.')
    end
    changed()
  elseif verb == 'auto' then
    local choice = rest:lower()
    if V.AUTO[choice] then ProblemLootcouncilDB.auto = choice; changed() end
    local now = ProblemLootcouncilDB.auto
    V.print(now == 'off' and 'Looting puts nothing on the list.' or ('Looting in a raid as leader or master looter puts items of ' .. now .. ' quality and better on the list of items to hand out.'))
  elseif verb == 'announce' then
    ProblemLootcouncilDB.announce = not ProblemLootcouncilDB.announce
    V.print('Awards are ' .. (ProblemLootcouncilDB.announce and 'announced as a raid warning.' or 'not announced.'))
    changed()
  elseif verb == 'history' then V.history()
  elseif verb == 'export' then V.export()
  elseif verb == 'minimap' then
    ProblemLootcouncilDB.minimap = ProblemLootcouncilDB.minimap == false
    V.updateMinimapButton()
    V.print('The minimap button is ' .. (ProblemLootcouncilDB.minimap and 'shown.' or 'hidden. Type /plc minimap to get it back.'))
    changed()
  elseif verb == 'debug' then
    -- what the addon makes of the player and the session, to send along when something behaves oddly
    local s = V.session
    local first, second = UnitName('player')
    V.print('Version ' .. V.VERSION .. '. You: "' .. tostring(V.me()) .. '", the game says "' .. tostring(first) .. '" and "' .. tostring(second) .. '". Two-part names: ' .. tostring(V.regional())
      .. '. Group: ' .. tostring(V.channel() or 'none') .. '. You lead: ' .. tostring(V.isLeader(V.me())) .. '.')
    V.print('Messages: ' .. V.comm.sent .. ' sent, ' .. V.queued() .. ' waiting, throttled ' .. V.comm.throttled .. ' times, held back ' .. V.comm.held
      .. ' times' .. (V.comm.blocked and ' (the game blocks addon messages right now)' or '') .. '. The game\'s last answer: ' .. tostring(V.comm.last) .. '.'
      .. (V.lastSender and (' Last message from "' .. V.lastSender .. '".') or ''))
    if s then
      local names = {}
      for name in pairs(s.council) do names[#names + 1] = name end
      table.sort(names)
      V.print('Session ' .. s.id .. (s.test and ' (test)' or '') .. ', opened by "' .. tostring(s.leader) .. '", ' .. #s.items .. ' items. Council: ' .. table.concat(names, ', ')
        .. '. You are on it: ' .. tostring(V.isCouncil(V.me())) .. '.')
    else
      V.print('No session is open.')
    end
  elseif verb == 'test' then
    V.testSession()
  else help() end
end

-- ---------------------------------------------------------------- start
local frame = CreateFrame('Frame')
frame:RegisterEvent('ADDON_LOADED')
frame:RegisterEvent('CHAT_MSG_ADDON')
frame:RegisterEvent('GET_ITEM_INFO_RECEIVED')
frame:RegisterEvent('LOOT_OPENED')
frame:RegisterEvent('GROUP_ROSTER_UPDATE')
for _, e in ipairs({ 'ENCOUNTER_END', 'PLAYER_REGEN_ENABLED', 'ADDON_RESTRICTION_STATE_CHANGED', 'TRADE_SHOW', 'TRADE_ACCEPT_UPDATE', 'TRADE_CLOSED', 'UI_INFO_MESSAGE' }) do pcall(frame.RegisterEvent, frame, e) end
frame:SetScript('OnEvent', function(_, event, a, b, _, d)
  if event == 'ADDON_LOADED' and a == ADDON then
    ProblemLootcouncilDB = ProblemLootcouncilDB or {}
    ProblemLootcouncilDB.council = ProblemLootcouncilDB.council or {}
    ProblemLootcouncilDB.history = ProblemLootcouncilDB.history or {}
    ProblemLootcouncilDB.answers = ProblemLootcouncilDB.answers or {}
    -- what is still to trade: loot can only be traded for a few hours, so an older entry is of no use
    local owed = {}
    for _, o in ipairs(ProblemLootcouncilDB.owed or {}) do if time() - (o.t or 0) < 24 * 3600 then owed[#owed + 1] = o end end
    ProblemLootcouncilDB.owed = owed
    if ProblemLootcouncilDB.announce == nil then ProblemLootcouncilDB.announce = true end
    if not V.AUTO[ProblemLootcouncilDB.auto] then ProblemLootcouncilDB.auto = 'epic' end
    ProblemLootcouncilCharDB = ProblemLootcouncilCharDB or {}
    C_ChatInfo.RegisterAddonMessagePrefix(V.PREFIX)
    hookTooltips()
    hookClicks()
    SLASH_PROBLEMLOOTCOUNCIL1, SLASH_PROBLEMLOOTCOUNCIL2 = '/plc', '/problemlootcouncil'
    SlashCmdList.PROBLEMLOOTCOUNCIL = command
  elseif event == 'CHAT_MSG_ADDON' and a == V.PREFIX then
    -- the Forever client can hide a message or its sender from addons in combat: such a message cannot be read
    if secret(b) or secret(d) or type(b) ~= 'string' or type(d) ~= 'string' then return end
    V.lastSender = d
    if not V.isMe(d) then V.receive(b, d) end
  elseif event == 'ENCOUNTER_END' or event == 'PLAYER_REGEN_ENABLED' or event == 'ADDON_RESTRICTION_STATE_CHANGED' then
    V.pump()                                                         -- what waited for the fight to end goes out now
  elseif event == 'GROUP_ROSTER_UPDATE' then
    if V.channel() then V.endTest() end
    changed()
  elseif event == 'LOOT_OPENED' then
    V.lootOpened()
  elseif event == 'TRADE_SHOW' then V.tradeShow()
  elseif event == 'TRADE_ACCEPT_UPDATE' then V.tradeAccept(a)
  elseif event == 'TRADE_CLOSED' then V.tradeClosed()
  elseif event == 'UI_INFO_MESSAGE' then
    if type(b) == 'string' and not secret(b) and b == (ERR_TRADE_COMPLETE or 'Trade complete.') then V.tradeComplete() end
  elseif event == 'GET_ITEM_INFO_RECEIVED' and V.session then
    changed()
  end
end)
