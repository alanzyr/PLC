-- Problem Lootcouncil: the window. There is one window, with three tabs.
--   Session:  the items on the left; on the right the chosen item with the answer buttons and, for council members,
--             the answers of the raid with votes and the award.
--   History:  every award, with a search; the same tab shows the history as text to copy.
--   Settings: loot detection, chat, tooltips, minimap button, spec and the council.
-- Nothing opens a second window: a tab replaces what the window shows.
local _, V = ...

local ROWS, ITEM_ROWS, HROWS = 14, 11, 18       -- candidates, items and awards shown at once; the mouse wheel moves a list
local LEFT = 270                                -- width of the item list
local SIZE = { council = { 1240, 560 }, raider = { 700, 560 }, history = { 840, 560 }, settings = { 470, 420 } }
local TABS = { { 'session', 'Session' }, { 'history', 'History' }, { 'settings', 'Settings' } }

local main, session, board, history, export, settings
local tabButtons = {}
local tab = 'session'
local shownItem, offset, itemOffset, sessionId = 1, 0, 0, nil
local hOffset, hFilter, exporting = 0, '', false

-- ---------------------------------------------------------------- parts
local function button(parent, text, w, onClick)
  local b = CreateFrame('Button', nil, parent, 'UIPanelButtonTemplate')
  b:SetSize(w, 20)
  b:SetText(text)
  b:SetScript('OnClick', onClick)
  return b
end

local function label(parent, font, w)
  local s = parent:CreateFontString(nil, 'OVERLAY', font or 'GameFontHighlightSmall')
  if w then s:SetWidth(w) end
  s:SetJustifyH('LEFT')
  if s.SetWordWrap then s:SetWordWrap(false) end
  return s
end

local function editBox(parent, name, w, letters)
  local e = CreateFrame('EditBox', name, parent, 'InputBoxTemplate')
  e:SetSize(w, 18)
  e:SetAutoFocus(false)
  if letters then e:SetMaxLetters(letters) end
  e:SetScript('OnEscapePressed', function(self) self:ClearFocus() end)
  e:SetScript('OnEnterPressed', function(self) self:ClearFocus() end)
  return e
end

-- shows the tooltip of the item in self.id
local function itemTooltip(self)
  if not self.id then return end
  GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
  GameTooltip:SetHyperlink('item:' .. self.id)
  GameTooltip:Show()
end
local function hideTooltip() GameTooltip:Hide() end

local function itemIcon(parent, size)
  local b = CreateFrame('Button', nil, parent)
  b:SetSize(size, size)
  b.tex = b:CreateTexture(nil, 'ARTWORK')
  b.tex:SetAllPoints(b)
  b:SetScript('OnEnter', itemTooltip)
  b:SetScript('OnLeave', hideTooltip)
  return b
end

local function panel(name)
  local p = CreateFrame('Frame', name, main)
  p:SetPoint('TOPLEFT', 0, -40)
  p:SetPoint('BOTTOMRIGHT', 0, 0)
  p:Hide()
  return p
end

local function classColored(name, class)
  local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if not c then return name end
  return ('|cff%02x%02x%02x%s|r'):format(math.floor(c.r * 255), math.floor(c.g * 255), math.floor(c.b * 255), name)
end

local function wornText(worn)
  local parts = {}
  for id in (worn or ''):gmatch('%d+') do local _, link = V.item(id); parts[#parts + 1] = link end
  return table.concat(parts, ' ')
end

local QUESTION = 'Interface\\Icons\\INV_Misc_QuestionMark'

-- ---------------------------------------------------------------- the session tab
local itemRows, boardRows = {}, {}
local COLS = { { 'Name', 100 }, { 'Answer', 86 }, { 'Spec', 86 }, { 'Wowhead', 110 }, { 'Got: main / all', 96 }, { 'Wears now', 150 }, { 'Votes', 36 }, { 'Note', 130 } }

local function select(idx)
  shownItem, offset = idx, 0
  local item = V.session and V.session.items[idx]
  local mine = item and item.answers[V.me()]
  session.note:SetText(mine and mine.note or '')
  V.refresh()
end

-- after an answer: on to the next item that still waits for one. Council members stay, they are reading the answers.
local function nextUnanswered()
  local s = V.session
  if not s or V.isCouncil(V.me()) then return end
  for step = 1, #s.items - 1 do
    local idx = (shownItem - 1 + step) % #s.items + 1
    if not s.items[idx].winner and not s.items[idx].answers[V.me()] then return select(idx) end
  end
end

local function buildSession()
  session = panel('ProblemLootcouncilLoot')

  -- without a session
  session.idle = label(session, 'GameFontHighlight', 640)
  session.idle:SetPoint('TOPLEFT', 16, -12)
  session.idle:SetText('No session is open. It opens when the group leader or master looter loots a boss.')
  session.test = button(session, 'Start a test session', 170, function() V.testSession() end)
  session.test:SetPoint('TOPLEFT', 16, -38)

  -- the items
  session.list = CreateFrame('Frame', nil, session)
  session.list:SetPoint('TOPLEFT', 10, -4)
  session.list:SetSize(LEFT, ITEM_ROWS * 42)
  session.list:EnableMouseWheel(true)
  session.list:SetScript('OnMouseWheel', function(_, delta) itemOffset = math.max(0, itemOffset - delta); V.refresh() end)
  for i = 1, ITEM_ROWS do
    local r = CreateFrame('Button', 'ProblemLootcouncilItem' .. i, session.list)
    r:SetSize(LEFT, 40)
    r:SetPoint('TOPLEFT', 0, -(i - 1) * 42)
    r.chosen = r:CreateTexture(nil, 'BACKGROUND')
    r.chosen:SetAllPoints(r)
    r.chosen:SetColorTexture(1, 0.82, 0, 0.18)
    r.tex = r:CreateTexture(nil, 'ARTWORK')
    r.tex:SetSize(34, 34)
    r.tex:SetPoint('LEFT', 3, 0)
    r.name = label(r, 'GameFontHighlight', LEFT - 48); r.name:SetPoint('TOPLEFT', 42, -5)
    r.state = label(r, nil, LEFT - 48); r.state:SetPoint('TOPLEFT', 42, -22)
    r:SetScript('OnClick', function(self) select(self.idx) end)
    r:SetScript('OnEnter', itemTooltip)
    r:SetScript('OnLeave', hideTooltip)
    itemRows[i] = r
  end
  session.moreItems = label(session, nil, LEFT)
  session.moreItems:SetPoint('BOTTOMLEFT', 12, 14)
  session.testMark = label(session, 'GameFontNormal', LEFT)
  session.testMark:SetPoint('BOTTOMLEFT', 12, 32)
  session.testMark:SetText('|cffff4040Test session|r: a made-up raid')

  -- the chosen item
  local d = CreateFrame('Frame', nil, session)
  d:SetPoint('TOPLEFT', LEFT + 24, -4)
  d:SetPoint('BOTTOMRIGHT', -12, 0)
  session.detail = d
  d.icon = itemIcon(d, 40); d.icon:SetPoint('TOPLEFT', 0, 0)
  d.item = label(d, 'GameFontHighlight', 880); d.item:SetPoint('TOPLEFT', 48, 0)
  d.rank = label(d, nil, 880); d.rank:SetPoint('TOPLEFT', 48, -16)
  d.info = label(d, nil, 880); d.info:SetPoint('TOPLEFT', 48, -30)
  d.buttons = {}
  for n, text in ipairs(V.RESPONSES) do
    local b = button(d, text, n == 2 and 96 or 70, function()
      session.note:ClearFocus()
      V.respond(shownItem, n, session.note:GetText())
      nextUnanswered()
    end)
    b:SetPoint('TOPLEFT', ({ 0, 72, 170, 242 })[n], -52)
    d.buttons[n] = b
  end
  d.noteLabel = label(d); d.noteLabel:SetPoint('TOPLEFT', 0, -82); d.noteLabel:SetText('Note')
  session.note = editBox(session, nil, 274, 60)       -- a note the council reads next to the answer; sent with the answer
  session.note:SetPoint('TOPLEFT', d, 'TOPLEFT', 38, -79)
  d.spec = button(d, 'Spec', 180, function() V.nextGuide(); V.refresh() end)
  d.spec:SetPoint('TOPLEFT', 0, -106)
  d.specHint = label(d, nil, 220)
  d.specHint:SetPoint('LEFT', d.spec, 'RIGHT', 8, 0)
  d.specHint:SetText('Your Wowhead guide. Click to change.')

  -- the answers, for the council
  board = CreateFrame('Frame', 'ProblemLootcouncilBoard', d)
  board:SetPoint('TOPLEFT', 0, -140)
  board:SetPoint('BOTTOMRIGHT', 0, 0)
  local x = 0
  for _, col in ipairs(COLS) do
    local h = label(board, 'GameFontNormalSmall', col[2] - 6)
    h:SetPoint('TOPLEFT', x, 0)
    h:SetText(col[1])
    x = x + col[2]
  end
  for i = 1, ROWS do
    local r = CreateFrame('Frame', nil, board)
    r:SetSize(928, 20)
    r:SetPoint('TOPLEFT', 0, -18 - (i - 1) * 21)
    r.cells = {}
    local cx = 0
    for n, col in ipairs(COLS) do
      r.cells[n] = label(r, nil, col[2] - 6)
      r.cells[n]:SetPoint('LEFT', cx, 0)
      cx = cx + col[2]
    end
    r.vote = button(r, 'Vote', 60, function() V.vote(shownItem, r.candidate) end)
    r.vote:SetPoint('LEFT', cx, 0)
    r.award = button(r, 'Award', 60, function() V.award(shownItem, r.candidate) end)
    r.award:SetPoint('LEFT', cx + 64, 0)
    boardRows[i] = r
  end
  board.empty = label(board, nil, 600); board.empty:SetPoint('TOPLEFT', 0, -22)
  board.more = label(board, nil, 500); board.more:SetPoint('BOTTOMLEFT', 0, 14)
  board.finish = button(board, 'End session', 110, function() V.finish() end)
  board.finish:SetPoint('BOTTOMRIGHT', 0, 10)
  board:EnableMouseWheel(true)
  board:SetScript('OnMouseWheel', function(_, delta) offset = math.max(0, offset - delta); V.refresh() end)
end

local function refreshItems(s, g)
  itemOffset = math.max(0, math.min(itemOffset, #s.items - ITEM_ROWS))
  local me = V.me()
  for i = 1, ITEM_ROWS do
    local idx = i + itemOffset
    local item, r = s.items[idx], itemRows[i]
    if item then
      local _, link, icon = V.item(item.id)
      r.idx, r.id = idx, item.id
      r.tex:SetTexture(icon or QUESTION)
      r.name:SetText(link)
      local a = item.answers[me]
      if item.winner then r.state:SetText('|cff33ff99Goes to ' .. item.winner .. '|r')
      elseif a then r.state:SetText('Your answer: ' .. V.RESPONSES[a.resp])
      else r.state:SetText('|cffff8040Waiting for your answer|r') end
      r.chosen:SetShown(idx == shownItem)
      r:Show()
    else
      r:Hide()
    end
  end
  session.moreItems:SetText(#s.items > ITEM_ROWS and ('Items ' .. (itemOffset + 1) .. '-' .. (itemOffset + ITEM_ROWS) .. ' of ' .. #s.items .. '. Scroll for more.') or '')
end

local function refreshBoard(s, item)
  local list = V.candidates(shownItem)
  offset = math.max(0, math.min(offset, #list - ROWS))
  local leader = s.leader == V.me()
  for i = 1, ROWS do
    local c, r = list[i + offset], boardRows[i]
    if c then
      local cg = V.guide(c.guide)
      r.candidate = c.name
      r.cells[1]:SetText(classColored(c.name, c.class))
      r.cells[2]:SetText(V.RESPONSES[c.resp])
      r.cells[3]:SetText(cg and cg.name or '?')
      r.cells[4]:SetText(V.rankText(c.guide, item.id))
      r.cells[5]:SetText(c.gotMain .. ' / ' .. c.gotAll)        -- awards before this session: Mainspec / all
      r.cells[6]:SetText(wornText(c.worn))
      r.cells[7]:SetText(tostring(c.votes))
      r.cells[8]:SetText(c.note or '')
      r.vote:SetText(c.voted and 'Unvote' or 'Vote')
      r.vote:SetShown(not item.winner)
      r.award:SetShown(leader and not item.winner)
      r:Show()
    else
      r:Hide()
    end
  end
  board.empty:SetText(#list == 0 and 'No answers yet.' or '')
  board.more:SetText(#list > ROWS and ('Showing ' .. (offset + 1) .. '-' .. math.min(offset + ROWS, #list) .. ' of ' .. #list .. '. Scroll for more.') or '')
  board.finish:SetShown(leader)
end

local function refreshSession()
  local s = V.session
  if not s then
    if sessionId and tab == 'session' then main:Hide() end      -- the session ended: its window closes
    sessionId = nil
    session.idle:Show(); session.test:SetShown(not V.channel())
    session.list:Hide(); session.detail:Hide(); session.note:Hide(); board:Hide()
    session.moreItems:SetText('')
    session.testMark:Hide()
    return
  end
  if sessionId ~= s.id then                                      -- a new session starts at its first item
    sessionId, shownItem, offset, itemOffset = s.id, 1, 0, 0
    session.note:SetText('')
  end
  if shownItem > #s.items then shownItem = 1 end
  session.idle:Hide(); session.test:Hide()
  session.testMark:SetShown(s.test == true)
  session.list:Show(); session.detail:Show()

  local g = V.guide(V.myGuide())
  refreshItems(s, g)

  local item, d = s.items[shownItem], session.detail
  local _, link, icon = V.item(item.id)
  d.icon.id = item.id
  d.icon.tex:SetTexture(icon or QUESTION)
  d.item:SetText('Item ' .. shownItem .. ' of ' .. #s.items .. ': ' .. link .. (item.winner and ('  |cff33ff99goes to ' .. item.winner .. '|r') or ''))
  d.rank:SetText('Wowhead, ' .. (g and g.name or 'no guide') .. ': ' .. V.rankText(V.myGuide(), item.id))
  local bis = V.bisFor(item.id)
  d.info:SetText(bis ~= '' and ('Best in slot for: ' .. bis) or 'No Wowhead guide calls this best in slot.')
  for _, b in ipairs(d.buttons) do b:SetShown(not item.winner) end
  d.noteLabel:SetShown(not item.winner); session.note:SetShown(not item.winner)
  d.spec:SetText('Spec: ' .. (g and g.name or 'none'))

  local council = V.isCouncil(V.me())
  board:SetShown(council)
  if council then refreshBoard(s, item) end
end

-- ---------------------------------------------------------------- the history tab
local historyRows = {}
local HCOLS = { { 'Date', 84 }, { 'Item', 250 }, { 'Winner', 110 }, { 'Answer', 100 }, { 'Spec', 140 }, { 'Wowhead', 120 } }

local function buildHistory()
  history = panel('ProblemLootcouncilHistory')
  local find = label(history)
  find:SetPoint('TOPLEFT', 16, -7)
  find:SetText('Search')
  history.search = editBox(history, 'ProblemLootcouncilHistorySearch', 180)
  history.search:SetPoint('TOPLEFT', 66, -4)
  history.search:SetScript('OnTextChanged', function(self) hFilter = self:GetText() or ''; hOffset = 0; V.refresh() end)
  history.count = label(history, nil, 400)
  history.count:SetPoint('LEFT', history.search, 'RIGHT', 12, 0)

  history.list = CreateFrame('Frame', nil, history)
  history.list:SetPoint('TOPLEFT', 14, -34)
  history.list:SetPoint('BOTTOMRIGHT', -14, 40)
  local x = 0
  for _, col in ipairs(HCOLS) do
    local h = label(history.list, 'GameFontNormalSmall', col[2] - 6)
    h:SetPoint('TOPLEFT', x, 0)
    h:SetText(col[1])
    x = x + col[2]
  end
  for i = 1, HROWS do
    local r = CreateFrame('Frame', nil, history.list)
    r:SetSize(804, 19)
    r:SetPoint('TOPLEFT', 0, -18 - (i - 1) * 20)
    r.cells = {}
    local cx = 0
    for n, col in ipairs(HCOLS) do
      r.cells[n] = label(r, nil, col[2] - (n == 2 and 26 or 6))
      r.cells[n]:SetPoint('LEFT', cx + (n == 2 and 20 or 0), 0)
      cx = cx + col[2]
    end
    r.icon = itemIcon(r, 16)
    r.icon:SetPoint('LEFT', HCOLS[1][2], 0)
    historyRows[i] = r
  end
  history:EnableMouseWheel(true)
  history:SetScript('OnMouseWheel', function(_, delta) hOffset = math.max(0, hOffset - delta); V.refresh() end)
  history.more = label(history, nil, 500)
  history.more:SetPoint('BOTTOMLEFT', 16, 14)

  -- the same awards as text to copy, in place of the list
  export = CreateFrame('Frame', 'ProblemLootcouncilExport', history)
  export:SetPoint('TOPLEFT', 14, -34)
  export:SetPoint('BOTTOMRIGHT', -14, 40)
  export.hint = label(export, nil, 780)
  export.hint:SetPoint('TOPLEFT', 0, 0)
  local scroll = CreateFrame('ScrollFrame', 'ProblemLootcouncilExportScroll', export, 'UIPanelScrollFrameTemplate')
  scroll:SetPoint('TOPLEFT', 0, -18)
  scroll:SetPoint('BOTTOMRIGHT', -24, 0)
  export.box = CreateFrame('EditBox', 'ProblemLootcouncilExportBox', scroll)
  export.box:SetMultiLine(true)
  export.box:SetFontObject(ChatFontNormal)
  export.box:SetWidth(770)
  export.box:SetAutoFocus(false)
  export.box:SetScript('OnEscapePressed', function(self) self:ClearFocus(); exporting = false; V.refresh() end)
  scroll:SetScrollChild(export.box)
  export:Hide()

  history.toggle = button(history, '', 130, function()
    exporting = not exporting
    V.refresh()
    if exporting then export.box:SetFocus(); export.box:HighlightText() end
  end)
  history.toggle:SetPoint('BOTTOMRIGHT', -14, 10)
end

local function refreshHistory()
  local all = #ProblemLootcouncilDB.history
  history.toggle:SetText(exporting and 'Back to the list' or 'Export as text')
  history.list:SetShown(not exporting)
  export:SetShown(exporting)
  if exporting then
    export.hint:SetText(all == 0 and 'Nothing has been awarded yet.'
      or (all .. (all == 1 and ' award' or ' awards') .. '. Press Ctrl+C to copy, then paste into a spreadsheet. Columns are separated by tabs.'))
    local text = V.exportText()
    if export.box:GetText() ~= text then export.box:SetText(text) end
    history.count:SetText('')
    history.more:SetText('')
    return
  end
  local list = V.historyList(hFilter)
  hOffset = math.max(0, math.min(hOffset, #list - HROWS))
  for i = 1, HROWS do
    local h, r = list[i + hOffset], historyRows[i]
    if h then
      local _, link, icon = V.item(h.item)
      local g = V.guide(h.guide)
      r.icon.id = h.item
      r.icon.tex:SetTexture(icon or QUESTION)
      r.cells[1]:SetText(date('%Y-%m-%d', h.t))
      r.cells[2]:SetText(link)
      r.cells[3]:SetText(h.to)
      r.cells[4]:SetText(V.RESPONSES[h.resp] or 'no answer')
      r.cells[5]:SetText(g and g.name or '')
      r.cells[6]:SetText(h.guide and V.rankText(h.guide, h.item) or '')
      r:Show()
    else
      r:Hide()
    end
  end
  if all == 0 then history.count:SetText('Nothing has been awarded yet.')
  elseif #list == all then history.count:SetText(all .. (all == 1 and ' award' or ' awards'))
  else history.count:SetText(#list .. ' of ' .. all .. ' awards') end
  history.more:SetText(#list > HROWS and ('Showing ' .. (hOffset + 1) .. '-' .. math.min(hOffset + HROWS, #list) .. ' of ' .. #list .. '. Scroll for more.') or '')
end

-- ---------------------------------------------------------------- the settings tab
local MEMBER_COLS = 4
local AUTO_ORDER = { 'off', 'rare', 'epic' }
local AUTO_TEXT = { off = 'Looting opens a session: never', rare = 'Looting opens a session: rare and better', epic = 'Looting opens a session: epic and better' }

local function tick(name, y, text, get, set)
  local c = CreateFrame('CheckButton', name, settings, 'UICheckButtonTemplate')
  c:SetSize(24, 24)
  c:SetPoint('TOPLEFT', 12, y)
  c.label = label(settings, 'GameFontHighlight', 380)
  c.label:SetPoint('LEFT', c, 'RIGHT', 4, 0)
  c.label:SetText(text)
  c.get = get
  c:SetScript('OnClick', function(self) set(self:GetChecked() and true or false); V.refresh() end)
  return c
end

local function buildSettings()
  settings = panel('ProblemLootcouncilSettings')
  settings.auto = button(settings, '', 300, function()
    for i, key in ipairs(AUTO_ORDER) do
      if key == ProblemLootcouncilDB.auto then ProblemLootcouncilDB.auto = AUTO_ORDER[i % #AUTO_ORDER + 1]; break end
    end
    V.refresh()
  end)
  settings.auto:SetPoint('TOPLEFT', 14, -6)
  local autoHint = label(settings, nil, 430)
  autoHint:SetPoint('TOPLEFT', 14, -30)
  autoHint:SetText('When you loot as group leader or master looter. Click to change.')
  settings.ticks = {
    tick('ProblemLootcouncilSettingsAnnounce', -50, 'Say awards in group chat', function() return ProblemLootcouncilDB.announce end, function(v) ProblemLootcouncilDB.announce = v end),
    tick('ProblemLootcouncilSettingsTooltip', -74, 'Wowhead ranks and earlier awards in item tooltips', function() return ProblemLootcouncilDB.tooltip ~= false end, function(v) ProblemLootcouncilDB.tooltip = v end),
    tick('ProblemLootcouncilSettingsMinimap', -98, 'Minimap button', function() return ProblemLootcouncilDB.minimap ~= false end,
      function(v) ProblemLootcouncilDB.minimap = v; V.updateMinimapButton() end),
  }
  settings.spec = button(settings, 'Spec', 300, function() V.nextGuide(); V.refresh() end)
  settings.spec:SetPoint('TOPLEFT', 14, -132)
  local specHint = label(settings, nil, 430)
  specHint:SetPoint('TOPLEFT', 14, -156)
  specHint:SetText('The Wowhead guide the ranks of this character are read from. Click to change.')

  local head = label(settings, 'GameFontNormal', 430)
  head:SetPoint('TOPLEFT', 14, -186)
  head:SetText('Council')
  settings.council = label(settings, nil, 600)
  settings.council:SetPoint('TOPLEFT', 14, -204)
  -- the members of the group, to tick onto the council: four columns of ten
  settings.members = {}
  for i = 1, 40 do
    local c = CreateFrame('CheckButton', 'ProblemLootcouncilCouncilTick' .. i, settings, 'UICheckButtonTemplate')
    c:SetSize(20, 20)
    c:SetPoint('TOPLEFT', 12 + ((i - 1) % MEMBER_COLS) * 152, -224 - math.floor((i - 1) / MEMBER_COLS) * 20)
    c.label = label(settings, nil, 124)
    c.label:SetPoint('LEFT', c, 'RIGHT', 2, 0)
    c:SetScript('OnClick', function(self)
      ProblemLootcouncilDB.council[self.who] = self:GetChecked() and true or nil
      V.refresh()
    end)
    settings.members[i] = c
  end
  settings.away = label(settings, nil, 600)
  settings.name = editBox(settings, 'ProblemLootcouncilSettingsName', 150, 12)
  local function edit(verb)
    local name = strtrim(settings.name:GetText() or '')
    if name == '' then return end
    V.council(verb .. ' ' .. name)
    settings.name:SetText('')
    V.refresh()
  end
  settings.name:SetScript('OnEnterPressed', function() edit('add') end)
  local add = button(settings, 'Add', 70, function() edit('add') end)
  add:SetPoint('LEFT', settings.name, 'RIGHT', 8, 0)
  local remove = button(settings, 'Remove', 70, function() edit('remove') end)
  remove:SetPoint('LEFT', add, 'RIGHT', 4, 0)
  settings.hint = label(settings, nil, 430)
  settings.hint:SetText('Or a character name. Changes count from the next session you open.')
end

local function refreshSettings()
  settings.auto:SetText(AUTO_TEXT[ProblemLootcouncilDB.auto] or AUTO_TEXT.off)
  for _, c in ipairs(settings.ticks) do c:SetChecked(c.get()) end
  local g = V.guide(V.myGuide())
  settings.spec:SetText('Ranks from: ' .. (g and g.name or 'none'))
  local names = V.councilNames()
  settings.council:SetText('The session leader' .. (#names > 0 and (', ' .. table.concat(names, ', ')) or ' only'))

  local members, here, me = V.groupMembers(), {}, V.me()
  for i, c in ipairs(settings.members) do
    local m = members[i]
    if m then
      here[m.name] = true
      c.who = m.name
      c.label:SetText(classColored(m.name, m.class))
      c:SetChecked(m.name == me or ProblemLootcouncilDB.council[m.name] == true)
      c:SetEnabled(m.name ~= me)                    -- whoever leads the session is always on the council
    end
    c:SetShown(m ~= nil); c.label:SetShown(m ~= nil)
  end
  local away = {}
  for _, n in ipairs(names) do if not here[n] then away[#away + 1] = n end end
  if #members == 0 then settings.away:SetText('You are not in a group. In one, its members are listed here to tick.')
  elseif #away > 0 then settings.away:SetText('On the council but not in the group: ' .. table.concat(away, ', '))
  else settings.away:SetText('') end
  -- what follows the list sits right under it, and the window is as tall as that takes
  local y = -224 - math.ceil(math.min(#members, 40) / MEMBER_COLS) * 20
  settings.away:ClearAllPoints(); settings.away:SetPoint('TOPLEFT', 14, y - 4)
  settings.name:ClearAllPoints(); settings.name:SetPoint('TOPLEFT', 20, y - 26)
  settings.hint:ClearAllPoints(); settings.hint:SetPoint('TOPLEFT', 14, y - 52)
  SIZE.settings[1], SIZE.settings[2] = #members > 0 and 640 or 470, 40 - y + 80
end

-- ---------------------------------------------------------------- the window
local function build()
  if main then return end
  main = CreateFrame('Frame', 'ProblemLootcouncilFrame', UIParent, BackdropTemplateMixin and 'BackdropTemplate' or nil)
  main:SetSize(SIZE.raider[1], SIZE.raider[2])
  main:SetPoint('CENTER', 0, 30)
  main:SetFrameStrata('DIALOG')
  if main.SetBackdrop then
    main:SetBackdrop({ bgFile = 'Interface\\Tooltips\\UI-Tooltip-Background', edgeFile = 'Interface\\Tooltips\\UI-Tooltip-Border',
      edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    main:SetBackdropColor(0, 0, 0, 0.92)
  end
  main:SetMovable(true); main:EnableMouse(true); main:RegisterForDrag('LeftButton'); main:SetClampedToScreen(true)
  main:SetScript('OnDragStart', main.StartMoving)
  main:SetScript('OnDragStop', main.StopMovingOrSizing)
  main:Hide()
  table.insert(UISpecialFrames, 'ProblemLootcouncilFrame')       -- Escape closes it
  local title = main:CreateFontString(nil, 'OVERLAY', 'GameFontNormalLarge')
  title:SetPoint('TOPLEFT', 12, -12)
  title:SetText('Problem Lootcouncil')
  local close = CreateFrame('Button', nil, main, 'UIPanelCloseButton')
  close:SetPoint('TOPRIGHT', 0, 0)
  for i, t in ipairs(TABS) do
    local b = button(main, t[2], 86, function() tab = t[1]; exporting = false; V.refresh() end)
    b:SetPoint('TOPLEFT', 196 + (i - 1) * 90, -10)
    tabButtons[t[1]] = b
  end
  buildSession(); buildHistory(); buildSettings()
end

function V.refresh()
  if not main then return end
  refreshSession(); refreshHistory(); refreshSettings()
  session:SetShown(tab == 'session'); history:SetShown(tab == 'history'); settings:SetShown(tab == 'settings')
  for key, b in pairs(tabButtons) do
    if key == tab then b:LockHighlight() else b:UnlockHighlight() end
  end
  local size = SIZE[tab] or SIZE.raider
  if tab == 'session' then size = (V.session and V.isCouncil(V.me())) and SIZE.council or SIZE.raider end
  main:SetSize(size[1], size[2])
end

-- show the window on a tab
local function show(key)
  build()
  tab = key
  if key ~= 'history' then exporting = false end
  main:Show()
  V.refresh()
end
-- the same, or close the window when it already shows that tab
local function toggle(key)
  if main and main:IsShown() and tab == key and not exporting then main:Hide() else exporting = false; show(key) end
end

-- a session started or grew: the window opens on the session. With grab it also leaves another tab for it.
function V.open(grab)
  if main and main:IsShown() and not grab then V.refresh() else show('session') end
end

-- the minimap button: open or close the window where it was, on the session when one is open
function V.toggle()
  if main and main:IsShown() then main:Hide() else show(V.session and 'session' or tab) end
end

function V.settings() toggle('settings') end
function V.history() toggle('history') end
function V.export()
  exporting = true
  show('history')
  export.box:SetFocus()
  export.box:HighlightText()
end
