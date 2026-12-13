-- Problem Lootcouncil: the two windows. The loot window (everyone) asks for an answer on each item. The council window
-- (council members) lists the answers on one item at a time, with votes and, for the leader, the award.
local _, V = ...

local ROWS = 20             -- candidates shown at once in the council window; the mouse wheel moves the list
local loot, board
local shownItem, offset = 1, 0

local function window(name, title, w, h)
  local f = CreateFrame('Frame', name, UIParent, BackdropTemplateMixin and 'BackdropTemplate' or nil)
  f:SetSize(w, h)
  f:SetFrameStrata('DIALOG')
  if f.SetBackdrop then
    f:SetBackdrop({ bgFile = 'Interface\\Tooltips\\UI-Tooltip-Background', edgeFile = 'Interface\\Tooltips\\UI-Tooltip-Border',
      edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    f:SetBackdropColor(0, 0, 0, 0.92)
  end
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag('LeftButton'); f:SetClampedToScreen(true)
  f:SetScript('OnDragStart', f.StartMoving)
  f:SetScript('OnDragStop', f.StopMovingOrSizing)
  f.title = f:CreateFontString(nil, 'OVERLAY', 'GameFontNormalLarge')
  f.title:SetPoint('TOPLEFT', 12, -10)
  f.title:SetText(title)
  local close = CreateFrame('Button', nil, f, 'UIPanelCloseButton')
  close:SetPoint('TOPRIGHT', 0, 0)
  f:Hide()
  return f
end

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
  return s
end

-- an icon that shows the item's tooltip
local function itemIcon(parent, size)
  local b = CreateFrame('Button', nil, parent)
  b:SetSize(size, size)
  b.tex = b:CreateTexture(nil, 'ARTWORK')
  b.tex:SetAllPoints(b)
  b:SetScript('OnEnter', function(self)
    if not self.id then return end
    GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
    GameTooltip:SetHyperlink('item:' .. self.id)
    GameTooltip:Show()
  end)
  b:SetScript('OnLeave', function() GameTooltip:Hide() end)
  return b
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

-- ---------------------------------------------------------------- the loot window
local lootRows = {}
local function lootRow(i)
  if lootRows[i] then return lootRows[i] end
  local r = CreateFrame('Frame', nil, loot)
  r:SetSize(560, 44)
  r:SetPoint('TOPLEFT', 12, -62 - (i - 1) * 46)
  r.icon = itemIcon(r, 36); r.icon:SetPoint('LEFT', 0, 0)
  r.name = label(r, 'GameFontHighlight', 250); r.name:SetPoint('TOPLEFT', 44, -2)
  r.rank = label(r, nil, 250); r.rank:SetPoint('TOPLEFT', 44, -18)
  r.state = label(r, nil, 250); r.state:SetPoint('TOPLEFT', 44, -31)
  r.buttons = {}
  for n, text in ipairs(V.RESPONSES) do
    local b = button(r, text, n == 2 and 96 or 70, function() r.note:ClearFocus(); V.respond(i, n, r.note:GetText()) end)
    b:SetPoint('TOPLEFT', r, 'TOPLEFT', 300 + ({ 0, 72, 170, 242 })[n], -2)
    r.buttons[n] = b
  end
  -- a note the council reads next to the answer; it is sent with the answer
  r.noteLabel = label(r); r.noteLabel:SetPoint('TOPLEFT', 300, -28); r.noteLabel:SetText('Note')
  r.note = CreateFrame('EditBox', nil, r, 'InputBoxTemplate')
  r.note:SetSize(274, 18)
  r.note:SetPoint('TOPLEFT', 338, -25)
  r.note:SetAutoFocus(false)
  r.note:SetMaxLetters(60)
  r.note:SetScript('OnEscapePressed', function(self) self:ClearFocus() end)
  r.note:SetScript('OnEnterPressed', function(self) self:ClearFocus() end)
  lootRows[i] = r
  return r
end

local function buildLoot()
  loot = window('ProblemLootcouncilLoot', 'Problem Lootcouncil - loot', 640, 120)
  loot:SetPoint('CENTER', -260, 120)
  loot.spec = button(loot, 'Spec', 220, function() V.nextGuide(); V.refresh() end)
  loot.spec:SetPoint('TOPLEFT', 12, -34)
  loot.hint = label(loot, nil, 380)
  loot.hint:SetPoint('LEFT', loot.spec, 'RIGHT', 8, 0)
  loot.hint:SetText('The guide your Wowhead ranks are read from. Click to change.')
end

local function refreshLoot()
  local s = V.session
  if not s then loot:Hide(); return end
  local g = V.guide(V.myGuide())
  loot.spec:SetText('Spec: ' .. (g and g.name or 'none'))
  local me = V.me()
  for i, item in ipairs(s.items) do
    local r = lootRow(i)
    local _, link, icon = V.item(item.id)
    r.icon.id = item.id
    r.icon.tex:SetTexture(icon or 'Interface\\Icons\\INV_Misc_QuestionMark')
    r.name:SetText(link)
    r.rank:SetText('Wowhead, ' .. (g and g.name or 'no guide') .. ': ' .. V.rankText(V.myGuide(), item.id))
    local a = item.answers[me]
    if item.winner then r.state:SetText('|cff33ff99Goes to ' .. item.winner .. '|r')
    elseif a then r.state:SetText('Your answer: ' .. V.RESPONSES[a.resp])
    else r.state:SetText('|cffff8040Waiting for your answer|r') end
    for _, b in ipairs(r.buttons) do b:SetShown(not item.winner) end
    if r.sid ~= s.id then r.sid = s.id; r.note:SetText('') end       -- a row left over from an earlier session
    r.note:SetShown(not item.winner); r.noteLabel:SetShown(not item.winner)
    r:Show()
  end
  for i = #s.items + 1, #lootRows do lootRows[i]:Hide() end
  loot:SetHeight(74 + #s.items * 46)
end

-- ---------------------------------------------------------------- the council window
local boardRows = {}
local COLS = { { 'Name', 110 }, { 'Answer', 90 }, { 'Spec', 90 }, { 'Wowhead', 120 }, { 'Got: main / all', 96 }, { 'Wears now', 230 }, { 'Votes', 40 }, { 'Note', 200 } }

local function boardRow(i)
  if boardRows[i] then return boardRows[i] end
  local r = CreateFrame('Frame', nil, board)
  r:SetSize(1126, 20)
  r:SetPoint('TOPLEFT', 12, -112 - (i - 1) * 21)
  r.cells = {}
  local x = 0
  for n, col in ipairs(COLS) do
    r.cells[n] = label(r, nil, col[2] - 6)
    r.cells[n]:SetPoint('LEFT', x, 0)
    if r.cells[n].SetWordWrap then r.cells[n]:SetWordWrap(false) end
    x = x + col[2]
  end
  r.vote = button(r, 'Vote', 60, function() V.vote(shownItem, r.candidate) end)
  r.vote:SetPoint('LEFT', x, 0)
  r.award = button(r, 'Award', 60, function() V.award(shownItem, r.candidate) end)
  r.award:SetPoint('LEFT', x + 64, 0)
  boardRows[i] = r
  return r
end

local function step(by)
  local n = V.session and #V.session.items or 1
  shownItem = (shownItem - 1 + by) % n + 1
  offset = 0
  V.refresh()
end

local function buildBoard()
  board = window('ProblemLootcouncilBoard', 'Problem Lootcouncil - council', 1156, 160 + ROWS * 21)
  board:SetPoint('CENTER', 200, -60)
  board.prev = button(board, '<', 24, function() step(-1) end); board.prev:SetPoint('TOPLEFT', 12, -36)
  board.next = button(board, '>', 24, function() step(1) end); board.next:SetPoint('LEFT', board.prev, 'RIGHT', 2, 0)
  board.icon = itemIcon(board, 32); board.icon:SetPoint('LEFT', board.next, 'RIGHT', 8, -6)
  board.item = label(board, 'GameFontHighlight', 500); board.item:SetPoint('TOPLEFT', board.icon, 'TOPRIGHT', 8, 0)
  board.info = label(board, nil, 720); board.info:SetPoint('TOPLEFT', board.icon, 'TOPRIGHT', 8, -16)
  local x = 12
  for _, col in ipairs(COLS) do
    local h = label(board, 'GameFontNormalSmall', col[2] - 6)
    h:SetPoint('TOPLEFT', x, -94)
    h:SetText(col[1])
    x = x + col[2]
  end
  board.empty = label(board, nil, 600); board.empty:SetPoint('TOPLEFT', 12, -116)
  board.finish = button(board, 'End session', 110, function() V.finish() end)
  board.finish:SetPoint('BOTTOMRIGHT', -12, 10)
  board.more = label(board, nil, 500); board.more:SetPoint('BOTTOMLEFT', 12, 14)
  board:EnableMouseWheel(true)
  board:SetScript('OnMouseWheel', function(_, delta)
    offset = math.max(0, offset - delta)
    V.refresh()
  end)
end

local function refreshBoard()
  local s = V.session
  if not s or not V.isCouncil(V.me()) then board:Hide(); return end
  if board.sid ~= s.id then board.sid = s.id; shownItem, offset = 1, 0 end      -- a new session starts at its first item
  if shownItem > #s.items then shownItem = 1 end
  local item = s.items[shownItem]
  local _, link, icon = V.item(item.id)
  board.icon.id = item.id
  board.icon.tex:SetTexture(icon or 'Interface\\Icons\\INV_Misc_QuestionMark')
  board.item:SetText('Item ' .. shownItem .. ' of ' .. #s.items .. ': ' .. link .. (item.winner and ('  |cff33ff99goes to ' .. item.winner .. '|r') or ''))
  local bis = V.bisFor(item.id)
  board.info:SetText(bis ~= '' and ('Wowhead best in slot for: ' .. bis) or 'No Wowhead guide calls this best in slot.')
  local list = V.candidates(shownItem)
  offset = math.max(0, math.min(offset, #list - ROWS))
  local leader = s.leader == V.me()
  for i = 1, ROWS do
    local c = list[i + offset]
    local r = boardRow(i)
    if c then
      local g = V.guide(c.guide)
      r.candidate = c.name
      r.cells[1]:SetText(classColored(c.name, c.class))
      r.cells[2]:SetText(V.RESPONSES[c.resp])
      r.cells[3]:SetText(g and g.name or '?')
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

-- ---------------------------------------------------------------- the settings window
local settings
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
  settings = window('ProblemLootcouncilSettings', 'Problem Lootcouncil - settings', 440, 374)
  settings:SetPoint('CENTER', 0, 40)
  settings.auto = button(settings, '', 300, function()
    for i, key in ipairs(AUTO_ORDER) do
      if key == ProblemLootcouncilDB.auto then ProblemLootcouncilDB.auto = AUTO_ORDER[i % #AUTO_ORDER + 1]; break end
    end
    V.refresh()
  end)
  settings.auto:SetPoint('TOPLEFT', 14, -40)
  local autoHint = label(settings, nil, 410)
  autoHint:SetPoint('TOPLEFT', 14, -64)
  autoHint:SetText('When you loot as group leader or master looter. Click to change.')
  settings.ticks = {
    tick('ProblemLootcouncilSettingsAnnounce', -84, 'Say awards in group chat', function() return ProblemLootcouncilDB.announce end, function(v) ProblemLootcouncilDB.announce = v end),
    tick('ProblemLootcouncilSettingsTooltip', -108, 'Wowhead ranks and earlier awards in item tooltips', function() return ProblemLootcouncilDB.tooltip ~= false end, function(v) ProblemLootcouncilDB.tooltip = v end),
    tick('ProblemLootcouncilSettingsMinimap', -132, 'Minimap button', function() return ProblemLootcouncilDB.minimap ~= false end,
      function(v) ProblemLootcouncilDB.minimap = v; V.updateMinimapButton() end),
  }
  settings.spec = button(settings, 'Spec', 300, function() V.nextGuide(); V.refresh() end)
  settings.spec:SetPoint('TOPLEFT', 14, -166)
  local specHint = label(settings, nil, 410)
  specHint:SetPoint('TOPLEFT', 14, -190)
  specHint:SetText('The Wowhead guide the ranks of this character are read from. Click to change.')

  local head = label(settings, 'GameFontNormal', 410)
  head:SetPoint('TOPLEFT', 14, -220)
  head:SetText('Council')
  settings.council = label(settings, nil, 410)
  settings.council:SetPoint('TOPLEFT', 14, -238)
  settings.name = CreateFrame('EditBox', 'ProblemLootcouncilSettingsName', settings, 'InputBoxTemplate')
  settings.name:SetSize(150, 18)
  settings.name:SetPoint('TOPLEFT', 20, -286)
  settings.name:SetAutoFocus(false)
  settings.name:SetMaxLetters(12)
  settings.name:SetScript('OnEscapePressed', function(self) self:ClearFocus() end)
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
  local councilHint = label(settings, nil, 410)
  councilHint:SetPoint('TOPLEFT', 14, -312)
  councilHint:SetText('A character name. Changes count from the next session you open.')
  local out = button(settings, 'Export history', 120, function() V.export() end)
  out:SetPoint('BOTTOMRIGHT', -12, 10)
  local past = button(settings, 'History', 90, function() V.history() end)
  past:SetPoint('RIGHT', out, 'LEFT', -6, 0)
end

local function refreshSettings()
  settings.auto:SetText(AUTO_TEXT[ProblemLootcouncilDB.auto] or AUTO_TEXT.off)
  for _, c in ipairs(settings.ticks) do c:SetChecked(c.get()) end
  local g = V.guide(V.myGuide())
  settings.spec:SetText('Ranks from: ' .. (g and g.name or 'none'))
  local names = V.councilNames()
  settings.council:SetText('The session leader' .. (#names > 0 and (', ' .. table.concat(names, ', ')) or ' only'))
end

function V.settings()
  if not settings then buildSettings() end
  settings:SetShown(not settings:IsShown())
  V.refresh()
end

-- ---------------------------------------------------------------- the history window
local history
local HROWS = 18            -- awards shown at once; the mouse wheel moves the list
local hOffset, hFilter = 0, ''
local HCOLS = { { 'Date', 84 }, { 'Item', 250 }, { 'Winner', 110 }, { 'Answer', 100 }, { 'Spec', 140 }, { 'Wowhead', 120 } }
local historyRows = {}

local function historyRow(i)
  if historyRows[i] then return historyRows[i] end
  local r = CreateFrame('Frame', nil, history)
  r:SetSize(804, 19)
  r:SetPoint('TOPLEFT', 12, -84 - (i - 1) * 20)
  r.cells = {}
  local x = 0
  for n, col in ipairs(HCOLS) do
    r.cells[n] = label(r, nil, col[2] - (n == 2 and 26 or 6))
    r.cells[n]:SetPoint('LEFT', x + (n == 2 and 20 or 0), 0)
    if r.cells[n].SetWordWrap then r.cells[n]:SetWordWrap(false) end
    x = x + col[2]
  end
  r.icon = itemIcon(r, 16)
  r.icon:SetPoint('LEFT', HCOLS[1][2], 0)
  historyRows[i] = r
  return r
end

local function buildHistory()
  history = window('ProblemLootcouncilHistory', 'Problem Lootcouncil - history', 828, 124 + HROWS * 20)
  history:SetPoint('CENTER', 0, 20)
  local find = label(history)
  find:SetPoint('TOPLEFT', 14, -40)
  find:SetText('Search')
  history.search = CreateFrame('EditBox', 'ProblemLootcouncilHistorySearch', history, 'InputBoxTemplate')
  history.search:SetSize(180, 18)
  history.search:SetPoint('TOPLEFT', 64, -37)
  history.search:SetAutoFocus(false)
  history.search:SetScript('OnEscapePressed', function(self) self:ClearFocus() end)
  history.search:SetScript('OnEnterPressed', function(self) self:ClearFocus() end)
  history.search:SetScript('OnTextChanged', function(self) hFilter = self:GetText() or ''; hOffset = 0; V.refresh() end)
  history.count = label(history, nil, 520)
  history.count:SetPoint('LEFT', history.search, 'RIGHT', 12, 0)
  local x = 12
  for _, col in ipairs(HCOLS) do
    local h = label(history, 'GameFontNormalSmall', col[2] - 6)
    h:SetPoint('TOPLEFT', x, -66)
    h:SetText(col[1])
    x = x + col[2]
  end
  history.more = label(history, nil, 500)
  history.more:SetPoint('BOTTOMLEFT', 12, 14)
  local out = button(history, 'Export', 90, function() V.export() end)
  out:SetPoint('BOTTOMRIGHT', -12, 10)
  history:EnableMouseWheel(true)
  history:SetScript('OnMouseWheel', function(_, delta) hOffset = math.max(0, hOffset - delta); V.refresh() end)
end

local function refreshHistory()
  local all = #ProblemLootcouncilDB.history
  local list = V.historyList(hFilter)
  hOffset = math.max(0, math.min(hOffset, #list - HROWS))
  for i = 1, HROWS do
    local h = list[i + hOffset]
    local r = historyRow(i)
    if h then
      local _, link, icon = V.item(h.item)
      local g = V.guide(h.guide)
      r.icon.id = h.item
      r.icon.tex:SetTexture(icon or 'Interface\\Icons\\INV_Misc_QuestionMark')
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

function V.history()
  if not history then buildHistory() end
  history:SetShown(not history:IsShown())
  V.refresh()
end

-- ---------------------------------------------------------------- the export window
local export
function V.export()
  if not export then
    export = window('ProblemLootcouncilExport', 'Problem Lootcouncil - export', 640, 420)
    export:SetPoint('CENTER', 0, 0)
    export:SetFrameStrata('FULLSCREEN_DIALOG')
    export.hint = label(export, nil, 600)
    export.hint:SetPoint('TOPLEFT', 14, -34)
    local scroll = CreateFrame('ScrollFrame', 'ProblemLootcouncilExportScroll', export, 'UIPanelScrollFrameTemplate')
    scroll:SetPoint('TOPLEFT', 14, -56)
    scroll:SetPoint('BOTTOMRIGHT', -34, 14)
    export.box = CreateFrame('EditBox', 'ProblemLootcouncilExportBox', scroll)
    export.box:SetMultiLine(true)
    export.box:SetFontObject(ChatFontNormal)
    export.box:SetWidth(580)
    export.box:SetAutoFocus(false)
    export.box:SetScript('OnEscapePressed', function() export:Hide() end)
    scroll:SetScrollChild(export.box)
  end
  local n = #ProblemLootcouncilDB.history
  export.hint:SetText(n == 0 and 'Nothing has been awarded yet.'
    or (n .. (n == 1 and ' award' or ' awards') .. '. Press Ctrl+C to copy, then paste into a spreadsheet. Columns are separated by tabs.'))
  export.box:SetText(V.exportText())
  export:Show()
  export.box:SetFocus()
  export.box:HighlightText()
end

-- ---------------------------------------------------------------- shared
function V.refresh()
  if settings then refreshSettings() end
  if history and history:IsShown() then refreshHistory() end
  if loot then refreshLoot() end
  if board then refreshBoard() end
end

-- a session started or grew: show the loot window to everyone and the council window to the council
function V.open()
  if not V.session then return end
  if not loot then buildLoot(); buildBoard() end
  loot:Show()
  if V.isCouncil(V.me()) then board:Show() end
  V.refresh()
end
