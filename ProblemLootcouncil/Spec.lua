-- Problem Lootcouncil: which talent tree the player is in, read from the active talents. The Wowhead guide the
-- player's ranks are read from follows it, so nobody has to pick their spec.
-- Three ways of finding out, tried in turn, because it is not known which of them WoW: Forever answers:
--   1. the points spent in each of the three trees (GetTalentTabInfo)
--   2. the talents bought in the active talent set (C_Traits), when the set has one tree for each of the three
--   3. abilities that only one tree gives: known as a spell, or bought as a talent
-- When none of them names a single tree, the tree is not known and the player picks a guide by hand as before.
-- Nothing here can fail the addon: a missing function or a hidden value just means "not known".
-- /plc spec says what was found and how.
local _, V = ...

-- for each class its three trees in the order of the talent window; for each tree { spell id, weight }:
-- 3 for the ability at the bottom of the tree, 1 for one further up (Classic spell ids)
local SPELLS = {
  WARRIOR = { { { 12294, 3 }, { 12292, 1 } }, { { 23881, 3 }, { 12328, 1 } }, { { 23922, 3 }, { 12809, 1 } } },   -- Arms, Fury, Protection
  PALADIN = { { { 20473, 3 }, { 20216, 1 } }, { { 20925, 3 }, { 20911, 1 } }, { { 20066, 3 }, { 20218, 1 } } },   -- Holy, Protection, Retribution
  HUNTER = { { { 19574, 3 }, { 19577, 1 } }, { { 19506, 3 }, { 19503, 1 } }, { { 19386, 3 }, { 19306, 1 } } },    -- Beast Mastery, Marksmanship, Survival
  ROGUE = { { { 14177, 2 } }, { { 13750, 3 }, { 13877, 1 } }, { { 14183, 3 }, { 16511, 1 } } },                   -- Assassination, Combat, Subtlety
  PRIEST = { { { 10060, 3 }, { 14752, 1 } }, { { 724, 3 }, { 20711, 1 } }, { { 15473, 3 }, { 15286, 1 } } },      -- Discipline, Holy, Shadow
  SHAMAN = { { { 16166, 3 } }, { { 17364, 3 } }, { { 16190, 3 }, { 16188, 1 } } },                                -- Elemental, Enhancement, Restoration
  MAGE = { { { 12042, 3 }, { 12043, 1 } }, { { 11129, 3 }, { 11113, 1 } }, { { 11426, 3 }, { 11958, 1 } } },      -- Arcane, Fire, Frost
  WARLOCK = { { { 18220, 3 }, { 18265, 1 } }, { { 19028, 3 }, { 18788, 1 } }, { { 17962, 3 } } },                 -- Affliction, Demonology, Destruction
  DRUID = { { { 24858, 3 } }, { { 17007, 3 }, { 16857, 1 } }, { { 18562, 3 }, { 17116, 1 } } },                   -- Balance, Feral Combat, Restoration
}

local function secret(v) return issecretvalue ~= nil and issecretvalue(v) or false end
local function number(v) return type(v) == 'number' and not secret(v) and v or nil end
local function try(f, ...)
  if type(f) ~= 'function' then return nil end
  local ok, a, b, c, d, e, g = pcall(f, ...)
  if ok then return a, b, c, d, e, g end
  return nil
end

-- the one index with the highest score, or nil when the best is 0 or shared
local function best(scores)
  local top, at, shared = 0, nil, false
  for i = 1, #scores do
    if scores[i] > top then top, at, shared = scores[i], i, false
    elseif scores[i] == top then shared = true end
  end
  if top > 0 and not shared then return at end
  return nil
end

-- 1. the points spent in talent tree i, or nil
local function tabPoints(i)
  if type(GetTalentTabInfo) ~= 'function' then return nil end
  local r = { pcall(GetTalentTabInfo, i) }
  if not r[1] then return nil end
  -- Classic Era answers name, texture, points; later clients id, name, description, icon, points
  if type(r[2]) == 'string' and number(r[4]) then return r[4] end
  if type(r[2]) == 'number' and number(r[6]) then return r[6] end
  return nil
end

local function spellName(id)
  local name
  if C_Spell and C_Spell.GetSpellName then name = try(C_Spell.GetSpellName, id) end
  if not name and GetSpellInfo then name = try(GetSpellInfo, id) end
  if type(name) == 'string' and not secret(name) and name ~= '' then return name end
  return nil
end

-- 2. the active talent set: the ranks bought in each of its trees, and what was bought, by spell id and by name
local function traits()
  if not C_Traits then return nil end
  local configID
  if C_SpecializationInfo and C_SpecializationInfo.GetCombatConfigIDForSpecGroup and C_SpecializationInfo.GetActiveSpecGroup then
    local group = try(C_SpecializationInfo.GetActiveSpecGroup)
    if group then configID = number((try(C_SpecializationInfo.GetCombatConfigIDForSpecGroup, group))) end
  end
  if not configID and C_ClassTalents and C_ClassTalents.GetActiveConfigID then configID = number((try(C_ClassTalents.GetActiveConfigID))) end
  if not configID then return nil end
  local info = try(C_Traits.GetConfigInfo, configID)
  local treeIDs = type(info) == 'table' and type(info.treeIDs) == 'table' and info.treeIDs or {}
  local perTree, bought, total = {}, { ids = {}, names = {} }, 0
  for t, treeID in ipairs(treeIDs) do
    perTree[t] = 0
    local ids = try(C_Traits.GetTreeNodes, treeID)
    for _, nodeID in ipairs(type(ids) == 'table' and ids or {}) do
      local node = try(C_Traits.GetNodeInfo, configID, nodeID)
      if type(node) == 'table' then
        local rank = number(node.activeRank) or number(node.currentRank) or number(node.ranksPurchased) or 0
        if rank > 0 then
          perTree[t], total = perTree[t] + rank, total + rank
          local entryID = (type(node.activeEntry) == 'table' and node.activeEntry.entryID) or (type(node.entryIDs) == 'table' and node.entryIDs[1])
          local entry = entryID and try(C_Traits.GetEntryInfo, configID, entryID)
          local def = type(entry) == 'table' and entry.definitionID and try(C_Traits.GetDefinitionInfo, entry.definitionID)
          if type(def) == 'table' then
            local sid = number(def.spellID) or number(def.overriddenSpellID)
            if sid then bought.ids[sid] = true end
            local name = (type(def.overrideName) == 'string' and not secret(def.overrideName) and def.overrideName ~= '' and def.overrideName) or (sid and spellName(sid))
            if name then bought.names[name] = true end
          end
        end
      end
    end
  end
  if total == 0 then return nil end
  return perTree, bought
end

local function knows(id, bought)
  if bought then
    if bought.ids[id] then return true end
    local name = spellName(id)
    if name and bought.names[name] then return true end
  end
  for _, ask in ipairs({ IsPlayerSpell, IsSpellKnown, C_SpellBook and C_SpellBook.IsSpellKnown }) do
    if type(ask) == 'function' then
      local ok, yes = pcall(ask, id)
      if ok and yes == true then return true end
    end
  end
  return false
end

-- The tree the player is in: its number among the three of the class, and in words how that was found (or why not).
function V.detectSpec()
  local class = V.myClass()
  local trees = SPELLS[class or '']
  if not trees then return nil, 'no talent trees are known for this class' end

  local points, read = {}, true
  for i = 1, #trees do
    points[i] = tabPoints(i)
    if not points[i] then read = false; break end
  end
  if read then
    local at = best(points)
    if at then return at, 'talent points ' .. table.concat(points, '/') end
  end

  local perTree, bought = traits()
  if perTree and #perTree == #trees then
    local at = best(perTree)
    if at then return at, 'talents bought in each tree ' .. table.concat(perTree, '/') end
  end

  local scores, found = {}, {}
  for i = 1, #trees do
    scores[i] = 0
    for _, spell in ipairs(trees[i]) do
      if knows(spell[1], bought) then scores[i] = scores[i] + spell[2]; found[#found + 1] = spellName(spell[1]) or tostring(spell[1]) end
    end
  end
  local at = best(scores)
  if at then return at, 'you have ' .. table.concat(found, ', ') end

  local why = {}
  why[#why + 1] = read and ('talent points ' .. table.concat(points, '/') .. ' name no single tree') or 'the game gave out no talent points'
  why[#why + 1] = perTree and ('the talent set has ' .. #perTree .. (#perTree == 1 and ' tree' or ' trees')) or 'no talent set was found'
  why[#why + 1] = #found > 0 and ('what you have (' .. table.concat(found, ', ') .. ') names no single tree') or 'you have none of the abilities that mark a tree'
  return nil, table.concat(why, '; ')
end

-- The tree as last read. It is read at login and whenever the talents change; a tree that was not found is looked
-- for again when it is asked for, but not more than once every few seconds.
local tab, how, lastTry
function V.updateSpec()
  local was = tab
  tab, how = V.detectSpec()
  lastTry = GetTime and GetTime() or 0
  if tab ~= was and V.refresh then V.refresh() end
end
function V.specTab()
  local now = GetTime and GetTime() or 0
  if lastTry == nil or (tab == nil and now - lastTry > 5) then
    tab, how = V.detectSpec()
    lastTry = now
  end
  return tab, how
end

local frame = CreateFrame('Frame')
for _, e in ipairs({ 'PLAYER_LOGIN', 'PLAYER_ENTERING_WORLD', 'CHARACTER_POINTS_CHANGED', 'PLAYER_TALENT_UPDATE', 'ACTIVE_TALENT_GROUP_CHANGED',
  'TRAIT_CONFIG_UPDATED', 'TRAIT_CONFIG_LIST_UPDATED', 'ACTIVE_COMBAT_CONFIG_CHANGED' }) do
  pcall(frame.RegisterEvent, frame, e)
end
frame:SetScript('OnEvent', function() V.updateSpec() end)
