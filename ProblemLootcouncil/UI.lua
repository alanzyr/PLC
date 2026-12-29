-- Problem Lootcouncil: the window. There is one window, of one size, with three tabs.
--   Session:  the items on the left; on the right the chosen item with the answer buttons and, for council members,
--             the answers of the raid with votes and the award. Without a session: the items to hand out and
--             the awarded items that wait for a trade.
--   History:  every award, with a search and a list of days and of winners to narrow it down; the same tab shows
--             what is listed as text to copy.
--   Settings: loot detection, chat, tooltips, minimap button and spec on the left, the council on the right.
-- Nothing opens a second window, and a tab does not change the size of the window: it replaces what is shown.
-- One exception to the size: for a raider who is not on the council the window is small while it shows the loot
-- to answer on, as wide as the answer buttons need and as high as the items that wait.
local _, V = ...

local WIDTH, HEIGHT = 1240, 580
local ROWS, ITEM_ROWS, HROWS = 13, 11, 18       -- candidates, items and awards shown at once; the mouse wheel moves a list
local LOOT_ROWS = 8                             -- items shown at once in the loot list
local STAGE_ROWS = 9                            -- items put aside, shown at once
local OWED_ROWS = 12                            -- awarded items that wait for a trade, shown at once
local LEFT = 262                                -- width of the item list
local TABS = { { 'session', 'Session' }, { 'history', 'History' }, { 'settings', 'Settings' } }
local WHITE = 'Interface\\Buttons\\WHITE8X8'
local QUESTION = 'Interface\\Icons\\INV_Misc_QuestionMark'
local GOLD = { 1, 0.82, 0 }

local main, session, board, history, export, settings
local tabButtons = {}
local tab = 'session'
local shownItem, offset, itemOffset, sessionId = 1, 0, 0, nil
-- The session tab shows the council's table to a council member, who can go to the loot list to answer, and the
-- loot list alone to everyone else.
local view, lootOffset = 'council', 0
local hOffset, hFilter, exporting = 0, '', false
local hDay, hPlayer, dayOffset, playerOffset = nil, nil, 0, 0     -- the day and the winner the history is narrowed to
local PICK_ROWS = 21                            -- days, and winners, shown at once
local stageOffset, owedOffset = 0, 0
local lootWaiting = 0                           -- items that wait for the player's answer, as last counted

-- ---------------------------------------------------------------- parts
-- The look: flat, dark areas with a thin edge, and gold for what matters.
local function skin(f, r, g, b, a, er, eg, eb)
  if f.SetBackdrop then
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    f:SetBackdropColor(r, g, b, a)
    f:SetBackdropBorderColor(er, eg, eb, 1)
  else
    local t = f:CreateTexture(nil, 'BACKGROUND')
    t:SetColorTexture(r, g, b, a)
    t:SetAllPoints(f)
  end
end
local function tint(f, r, g, b, er, eg, eb)
  if f.SetBackdropColor then f:SetBackdropColor(r, g, b, 1); f:SetBackdropBorderColor(er, eg, eb, 1) end
end
local function glow(f, a)
  local t = f:CreateTexture(nil, 'HIGHLIGHT')
  t:SetColorTexture(1, 1, 1, a or 0.1)
  t:SetAllPoints(f)
end

-- a button; main marks the one that carries the step on (Start session, Award)
local function button(parent, text, w, onClick, main)
  local b = CreateFrame('Button', nil, parent, BackdropTemplateMixin and 'BackdropTemplate' or nil)
  b:SetSize(w, 22)
  if main then skin(b, 0.40, 0.29, 0.06, 1, 0.9, 0.7, 0.2) else skin(b, 0.16, 0.16, 0.19, 1, 0.34, 0.34, 0.4) end
  glow(b)
  b:SetNormalFontObject('GameFontNormalSmall')
  b:SetHighlightFontObject('GameFontHighlightSmall')
  b:SetDisabledFontObject('GameFontDisableSmall')
  b:SetText(text)
  b:SetScript('OnClick', onClick)
  return b
end
-- an answer button says by its colour what it stands for: the first is the main answer, the last a pass
local function tintAnswer(b, n, count)
  if n == 1 then tint(b, 0.10, 0.30, 0.14, 0.25, 0.7, 0.35)
  elseif n == count then tint(b, 0.14, 0.14, 0.15, 0.3, 0.3, 0.32)
  elseif n == 2 then tint(b, 0.10, 0.20, 0.36, 0.3, 0.5, 0.85)
  else tint(b, 0.30, 0.25, 0.08, 0.75, 0.62, 0.2) end
end
local function answerText(resp)
  local count = V.answerCount()
  local c = resp == 1 and '40e070' or resp == count and '8a8a8a' or resp == 2 and '6fb0ff' or 'e6c84c'
  return '|cff' .. c .. V.answerName(resp) .. '|r'
end

local function checkBox(parent, name, size)
  local c = CreateFrame('CheckButton', name, parent, BackdropTemplateMixin and 'BackdropTemplate' or nil)
  c:SetSize(size, size)
  skin(c, 0.04, 0.04, 0.05, 1, 0.38, 0.38, 0.44)
  glow(c)
  c:SetCheckedTexture('Interface\\Buttons\\UI-CheckBox-Check')
  return c
end

local function label(parent, font, w)
  local s = parent:CreateFontString(nil, 'OVERLAY', font or 'GameFontHighlightSmall')
  if w then s:SetWidth(w) end
  s:SetJustifyH('LEFT')
  if s.SetWordWrap then s:SetWordWrap(false) end
  return s
end

local function fill(parent, r, g, b, a, layer)
  local t = parent:CreateTexture(nil, layer or 'BACKGROUND')
  t:SetColorTexture(r, g, b, a)
  return t
end

-- an area of its own inside the window: a darker ground, a thin edge and a heading
local function box(parent, name, title)
  local f = CreateFrame('Frame', name, parent, BackdropTemplateMixin and 'BackdropTemplate' or nil)
  skin(f, 0.085, 0.085, 0.10, 0.96, 0.22, 0.22, 0.26)
  if title then
    f.title = label(f, 'GameFontNormal')
    f.title:SetPoint('TOPLEFT', 12, -10)
    f.title:SetText(title)
  end
  return f
end

-- the heading of a table and the line under it
local function columns(parent, cols, x, y)
  for _, col in ipairs(cols) do
    local h = label(parent, 'GameFontNormalSmall', col[2] - 6)
    h:SetPoint('TOPLEFT', x, y)
    h:SetText(col[1])
    x = x + col[2]
  end
  local rule = fill(parent, GOLD[1], GOLD[2], GOLD[3], 0.3, 'ARTWORK')
  rule:SetPoint('TOPLEFT', 10, y - 16)
  rule:SetPoint('TOPRIGHT', -10, y - 16)
  rule:SetHeight(1)
end

-- a row of a table: every second one a shade lighter
local function tableRow(parent, i, cols, w, h, x, y)
  local r = CreateFrame('Frame', nil, parent)
  r:SetSize(w, h)
  r:SetPoint('TOPLEFT', x, y - (i - 1) * (h + 1))
  if i % 2 == 0 then local s = fill(r, 1, 1, 1, 0.035); s:SetAllPoints(r) end
  r.cells = {}
  local cx = 4
  for n, col in ipairs(cols) do
    r.cells[n] = label(r, nil, col[2] - 6)
    r.cells[n]:SetPoint('LEFT', cx, 0)
    cx = cx + col[2]
  end
  return r, cx
end

local function editBox(parent, name, w, letters)
  local e = CreateFrame('EditBox', name, parent, BackdropTemplateMixin and 'BackdropTemplate' or nil)
  e:SetSize(w, 22)
  skin(e, 0.03, 0.03, 0.04, 1, 0.34, 0.34, 0.4)
  e:SetFontObject(ChatFontNormal)
  e:SetTextInsets(6, 6, 0, 0)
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
  b.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b:SetScript('OnEnter', itemTooltip)
  b:SetScript('OnLeave', hideTooltip)
  return b
end

local function panel(name)
  local p = CreateFrame('Frame', name, main)
  p:SetPoint('TOPLEFT', 0, -46)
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

-- An item on the mouse cursor (picked up from a bag) that is let go over the window is handed out: put aside, or
-- added to the open session. The cursor gives the item back to its bag. True when there was an item to take.
local function drop()
  if tab ~= 'session' or not GetCursorInfo then return false end
  local kind, id = GetCursorInfo()
  if kind ~= 'item' or not tonumber(id) then return false end
  if ClearCursor then ClearCursor() end
  V.stage({ tonumber(id) })
  return true
end
-- a frame that takes the mouse itself, and so has to take the dropped item too
local function droppable(f)
  f:SetScript('OnReceiveDrag', function() drop() end)
  f:SetScript('OnMouseUp', function() drop() end)
end

-- ---------------------------------------------------------------- the session tab
local itemRows, boardRows, lootRows, stageRows, owedRows = {}, {}, {}, {}, {}
local COLS = { { 'Name', 96 }, { 'Answer', 84 }, { 'Spec', 80 }, { 'Wowhead', 92 }, { 'Got: main / all', 80 }, { 'Wears now', 92 }, { 'BiS in slot', 150 }, { 'Votes', 36 }, { 'Note', 90 } }

local function select(idx)
  shownItem, offset = idx, 0
  local item = V.session and V.session.items[idx]
  local mine = item and item.answers[V.me()]
  session.note:SetText(mine and mine.note or '')
  V.refresh()
end

-- how many items still wait for the answer of the player
local function waitingItems()
  local n, me = 0, V.me()
  for _, item in ipairs(V.session.items) do if not item.winner and not item.answers[me] then n = n + 1 end end
  return n
end

local function buildSession()
  session = panel('ProblemLootcouncilLoot')

  -- without a session
  session.idle = CreateFrame('Frame', nil, session)
  session.idle:SetPoint('TOPLEFT', 0, 0)
  session.idle:SetPoint('BOTTOMRIGHT', 0, 0)
  session.none = label(session.idle, 'GameFontHighlight', 900)        -- for whoever cannot open a session
  session.none:SetPoint('TOPLEFT', 22, -18)
  session.none:SetText('No session is open. The window opens by itself when loot is handed out.')

  -- the items put aside, for whoever may open a session: from the loot, the bags, or by hand
  local st = box(session.idle, 'ProblemLootcouncilStage', 'Items to hand out')
  st:SetPoint('TOPLEFT', 10, -4)
  st:SetSize(604, 480)
  session.stage = st
  st:EnableMouseWheel(true)
  st:SetScript('OnMouseWheel', function(_, delta) stageOffset = math.max(0, stageOffset - delta); V.refresh() end)
  for i = 1, STAGE_ROWS do
    local r = CreateFrame('Frame', 'ProblemLootcouncilStageRow' .. i, st)
    r:SetSize(580, 31)
    r:SetPoint('TOPLEFT', 12, -32 - (i - 1) * 32)
    if i % 2 == 0 then local shade = fill(r, 1, 1, 1, 0.035); shade:SetAllPoints(r) end
    r.icon = itemIcon(r, 26); r.icon:SetPoint('LEFT', 4, 0)
    r.name = label(r, 'GameFontHighlight', 440); r.name:SetPoint('LEFT', 38, 0)
    r.remove = button(r, 'Take off', 80, function() V.unstage(r.idx) end)
    r.remove:SetPoint('RIGHT', -4, 0)
    stageRows[i] = r
  end
  st.empty = label(st, 'GameFontDisable', 560)
  st.empty:SetPoint('TOPLEFT', 16, -40)
  st.empty:SetText('Nothing is put aside yet.')
  st.more = label(st, 'GameFontDisableSmall', 400)
  st.more:SetPoint('TOPLEFT', 16, -324)

  local function addTyped()
    local field = session.field
    local list = V.linkIds(field:GetText() or '')
    if #list > 0 and V.stage(list) > 0 then field:SetText('') end
  end
  session.field = editBox(st, 'ProblemLootcouncilAddField', 446)
  session.field:SetPoint('BOTTOMLEFT', 12, 66)
  session.field:SetScript('OnEnterPressed', addTyped)        -- the cursor stays in the field, for the next items
  V.addField = session.field
  local addButton = button(st, 'Add to the list', 126, addTyped)
  addButton:SetPoint('LEFT', session.field, 'RIGHT', 8, 0)
  local ways = label(st, 'GameFontDisableSmall', 580)
  ways:SetPoint('BOTTOMLEFT', 14, 46)
  ways:SetText('Drop an item on the window, or shift-click or alt-click it in your bags.')
  session.ways = ways
  session.bags = button(st, 'Add the raid loot in my bags', 220, function() V.stageBags() end)
  session.bags:SetPoint('BOTTOMLEFT', 12, 12)
  st.start = button(st, 'Start session', 140, function() V.startStaged() end, true)
  st.start:SetPoint('BOTTOMRIGHT', -12, 12)
  st.clear = button(st, 'Clear', 70, function() V.clearStaged() end)
  st.clear:SetPoint('RIGHT', st.start, 'LEFT', -6, 0)

  -- what was awarded and still waits for a trade with its winner
  local ow = box(session.idle, 'ProblemLootcouncilOwed', 'Awarded, to trade')
  ow:SetPoint('TOPLEFT', 624, -4)
  ow:SetPoint('BOTTOMRIGHT', -10, 46)
  session.owed = ow
  ow:EnableMouseWheel(true)
  ow:SetScript('OnMouseWheel', function(_, delta) owedOffset = math.max(0, owedOffset - delta); V.refresh() end)
  for i = 1, OWED_ROWS do
    local r = CreateFrame('Frame', 'ProblemLootcouncilOwedRow' .. i, ow)
    r:SetSize(582, 31)
    r:SetPoint('TOPLEFT', 12, -32 - (i - 1) * 32)
    if i % 2 == 0 then local shade = fill(r, 1, 1, 1, 0.035); shade:SetAllPoints(r) end
    r.icon = itemIcon(r, 26); r.icon:SetPoint('LEFT', 4, 0)
    r.name = label(r, 'GameFontHighlight', 290); r.name:SetPoint('LEFT', 38, 0)
    r.to = label(r, 'GameFontNormal', 170); r.to:SetPoint('LEFT', 334, 0)
    r.done = button(r, 'Traded', 70, function() V.forgetOwed(r.idx) end)
    r.done:SetPoint('RIGHT', -4, 0)
    owedRows[i] = r
  end
  ow.remind = button(ow, 'Remind in raid warning', 180, function() V.remindOwed() end)
  ow.remind:SetPoint('TOPRIGHT', -10, -5)
  ow.empty = label(ow, 'GameFontDisable', 560)
  ow.empty:SetPoint('TOPLEFT', 16, -40)
  ow.empty:SetText('Nothing waits for a trade.')
  ow.more = label(ow, 'GameFontDisableSmall', 560)
  ow.more:SetPoint('BOTTOMLEFT', 16, 12)

  session.test = button(session.idle, 'Start a test session', 170, function() V.testSession() end)
  session.test:SetPoint('BOTTOMLEFT', 10, 12)
  session.testHint = label(session.idle, 'GameFontDisableSmall', 420)
  session.testHint:SetPoint('LEFT', session.test, 'RIGHT', 10, 0)
  session.testHint:SetText('A raid boss and a made-up raid. Nothing is kept.')

  -- the items
  session.list = box(session, nil, 'Loot')
  session.list:SetPoint('TOPLEFT', 10, -4)
  session.list:SetSize(LEFT, 520)
  session.list:EnableMouseWheel(true)
  session.list:SetScript('OnMouseWheel', function(_, delta) itemOffset = math.max(0, itemOffset - delta); V.refresh() end)
  for i = 1, ITEM_ROWS do
    local r = CreateFrame('Button', 'ProblemLootcouncilItem' .. i, session.list)
    r:SetSize(LEFT - 12, 40)
    r:SetPoint('TOPLEFT', 6, -26 - (i - 1) * 41)
    r.chosen = fill(r, GOLD[1], GOLD[2], GOLD[3], 0.13)
    r.chosen:SetAllPoints(r)
    r.hover = fill(r, 1, 1, 1, 0.07)
    r.hover:SetAllPoints(r)
    r.hover:Hide()
    r.bar = fill(r, GOLD[1], GOLD[2], GOLD[3], 1, 'ARTWORK')        -- marks the chosen item
    r.bar:SetPoint('TOPLEFT', 0, 0); r.bar:SetPoint('BOTTOMLEFT', 0, 0); r.bar:SetWidth(2)
    r.tex = r:CreateTexture(nil, 'ARTWORK')
    r.tex:SetSize(34, 34)
    r.tex:SetPoint('LEFT', 3, 0)
    r.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    r.name = label(r, 'GameFontHighlight', LEFT - 60); r.name:SetPoint('TOPLEFT', 42, -5)
    r.state = label(r, nil, LEFT - 60); r.state:SetPoint('TOPLEFT', 42, -22)
    r:SetScript('OnClick', function(self) if not drop() then select(self.idx) end end)
    r:SetScript('OnReceiveDrag', function() drop() end)
    r:SetScript('OnEnter', function(self) self.hover:Show(); itemTooltip(self) end)
    r:SetScript('OnLeave', function(self) self.hover:Hide(); hideTooltip() end)
    itemRows[i] = r
  end
  session.testMark = label(session.list, 'GameFontNormalSmall', LEFT - 24)
  session.testMark:SetPoint('BOTTOMLEFT', 12, 22)
  session.testMark:SetText('|cffff4040Test session|r: a made-up raid')
  session.moreItems = label(session.list, nil, LEFT - 24)
  session.moreItems:SetPoint('BOTTOMLEFT', 12, 8)

  -- the chosen item
  local d = box(session)
  d:SetPoint('TOPLEFT', LEFT + 20, -4)
  d:SetPoint('TOPRIGHT', -10, -4)
  d:SetHeight(134)
  session.detail = d
  d.icon = itemIcon(d, 40); d.icon:SetPoint('TOPLEFT', 12, -12)
  d.item = label(d, 'GameFontNormalLarge', 700); d.item:SetPoint('TOPLEFT', 62, -10)
  d.rank = label(d, 'GameFontHighlight', 860); d.rank:SetPoint('TOPLEFT', 62, -30)
  d.info = label(d, nil, 860); d.info:SetPoint('TOPLEFT', 62, -46)
  d.buttons = {}
  for n = 1, V.MAX_ANSWERS do
    local b = button(d, '', 104, function()
      session.note:ClearFocus()
      V.respond(shownItem, n, session.note:GetText())
    end)
    b:SetPoint('TOPLEFT', 12 + (n - 1) * 107, -70)
    d.buttons[n] = b
  end
  d.noteLabel = label(d, 'GameFontHighlight'); d.noteLabel:SetPoint('TOPLEFT', 478, -105); d.noteLabel:SetText('Note')
  session.note = editBox(session, nil, 250, 60)       -- a note the council reads next to the answer; sent with the answer
  session.note:SetPoint('TOPLEFT', d, 'TOPLEFT', 520, -101)
  d.spec = button(d, 'Spec', 180, function() V.nextGuide(); V.refresh() end)
  d.spec:SetPoint('TOPLEFT', 12, -100)
  d.done = label(d, 'GameFontNormal', 500)            -- in place of the answer buttons once the item is awarded
  d.done:SetPoint('TOPLEFT', 12, -75)

  -- the answers: for the council
  board = box(session, 'ProblemLootcouncilBoard', nil)
  board:SetPoint('TOPLEFT', LEFT + 20, -144)
  board:SetPoint('BOTTOMRIGHT', -10, 10)
  columns(board, COLS, 14, -10)
  for i = 1, ROWS do
    local r, cx = tableRow(board, i, COLS, 928, 22, 10, -32)
    glow(r, 0.05)
    -- a note longer than its column is read in full by pointing at the row
    r:EnableMouse(true)
    r:SetScript('OnEnter', function(self)
      if not self.note or self.note == '' then return end
      GameTooltip:SetOwner(self, 'ANCHOR_CURSOR')
      GameTooltip:SetText(self.candidate .. ': ' .. self.note, 1, 1, 1, 1, true)
      GameTooltip:Show()
    end)
    r:SetScript('OnLeave', hideTooltip)
    droppable(r)
    r.vote = button(r, 'Vote', 60, function() V.vote(shownItem, r.candidate) end)
    r.vote:SetPoint('LEFT', cx, 0)
    r.vote:SetHeight(20); 
    r.award = button(r, 'Award', 60, function() V.award(shownItem, r.candidate) end, true)
    r.award:SetPoint('LEFT', cx + 64, 0)
    r.award:SetHeight(20)
    boardRows[i] = r
  end
  board.empty = label(board, 'GameFontHighlight', 600); board.empty:SetPoint('TOPLEFT', 14, -36)
  board.more = label(board, nil, 500); board.more:SetPoint('BOTTOMLEFT', 14, 14)
  board.finish = button(board, 'End session', 110, function() V.finish() end)
  board.finish:SetPoint('BOTTOMRIGHT', -10, 10)
  -- for whoever opened the session: loot that came after it started waits here until it is added
  board.addStaged = button(board, '', 250, function() V.startStaged() end, true)
  board.addStaged:SetPoint('RIGHT', board.finish, 'LEFT', -8, 0)
  board:EnableMouseWheel(true)
  board:SetScript('OnMouseWheel', function(_, delta) offset = math.max(0, offset - delta); V.refresh() end)

  d.toLoot = button(d, 'Answer on the loot', 150, function() view = 'loot'; V.refresh() end)
  d.toLoot:SetPoint('TOPRIGHT', -10, -8)

  -- the loot to answer on: every item a row with its answer buttons. This is what everyone sees when loot is sent out.
  local l = box(session, 'ProblemLootcouncilLootList', 'Loot')
  l:SetPoint('TOPLEFT', 10, -4)
  l:SetPoint('BOTTOMRIGHT', -10, 10)
  session.loot = l
  l.state = label(l, 'GameFontHighlight', 520)
  l.state:SetPoint('TOPLEFT', 110, -10)
  l.spec = button(l, 'Spec', 180, function() V.nextGuide(); V.refresh() end)
  l.spec:SetPoint('TOPRIGHT', -10, -6)
  l.toCouncil = button(l, 'Council view', 130, function() view = 'council'; V.refresh() end)
  l.toCouncil:SetPoint('RIGHT', l.spec, 'LEFT', -6, 0)
  l:EnableMouseWheel(true)
  l:SetScript('OnMouseWheel', function(_, delta) lootOffset = math.max(0, lootOffset - delta); V.refresh() end)
  for i = 1, LOOT_ROWS do
    local r = CreateFrame('Frame', 'ProblemLootcouncilLootRow' .. i, l)
    r:SetSize(1200, 58)
    r:SetPoint('TOPLEFT', 10, -34 - (i - 1) * 60)
    local ground = fill(r, 1, 1, 1, i % 2 == 0 and 0.05 or 0.025)
    ground:SetAllPoints(r)
    r.icon = itemIcon(r, 46); r.icon:SetPoint('LEFT', 6, 0)
    r.name = label(r, 'GameFontNormal', 330); r.name:SetPoint('TOPLEFT', 62, -6)
    r.rank = label(r, nil, 330); r.rank:SetPoint('TOPLEFT', 62, -24)
    r.state = label(r, nil, 330); r.state:SetPoint('TOPLEFT', 62, -40)
    r.buttons = {}
    for n = 1, V.MAX_ANSWERS do
      local b = button(r, '', 104, function()
        r.note:ClearFocus()
        V.respond(r.idx, n, r.note:GetText())
        -- with everything answered a council member goes on to the answers of the raid, and for anyone else the
        -- window has done its work
        if V.session and waitingItems() == 0 then
          if V.isCouncil(V.me()) then view = 'council' else main:Hide() end
        end
        V.refresh()
      end)
      b:SetPoint('TOPLEFT', 410 + (n - 1) * 107, -6)
      r.buttons[n] = b
    end
    r.noteLabel = label(r); r.noteLabel:SetPoint('TOPLEFT', 412, -38); r.noteLabel:SetText('Note')
    r.note = editBox(r, 'ProblemLootcouncilLootNote' .. i, 300, 60)
    r.note:SetPoint('TOPLEFT', 448, -33)
    lootRows[i] = r
  end
end

local function refreshItems(s)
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
      elseif a then r.state:SetText('Your answer: ' .. answerText(a.resp))
      else r.state:SetText('|cffff8040Waiting for your answer|r') end
      r.chosen:SetShown(idx == shownItem); r.bar:SetShown(idx == shownItem)
      r:Show()
    else
      r:Hide()
    end
  end
  session.list.title:SetText('Loot (' .. #s.items .. ')')
  session.moreItems:SetText(#s.items > ITEM_ROWS and ('Items ' .. (itemOffset + 1) .. '-' .. (itemOffset + ITEM_ROWS) .. ' of ' .. #s.items .. '. Scroll for more.') or '')
end

-- The loot list in the wide window, or in the small one of a raider: the item and its rank on the left, the answer
-- buttons and the note next to them. Returns the size the window takes.
local function layoutLoot(small, waiting)
  local count = V.answerCount()
  local textW = small and 230 or 330                 -- name and rank of the item
  local x = 62 + textW + (small and 8 or 18)         -- where the answer buttons begin
  local w, h = WIDTH, HEIGHT
  if small then
    w = math.max(x + count * 107 + 37, x + 376 + 40)
    h = 100 + math.max(1, math.min(waiting, LOOT_ROWS)) * 60
  end
  for _, r in ipairs(lootRows) do
    r:SetWidth(w - 40)
    r.name:SetWidth(textW); r.rank:SetWidth(textW); r.state:SetWidth(textW)
    for n, b in ipairs(r.buttons) do
      b:ClearAllPoints(); b:SetPoint('TOPLEFT', x + (n - 1) * 107, -6)
    end
    r.noteLabel:ClearAllPoints(); r.noteLabel:SetPoint('TOPLEFT', x + 2, -38)
    r.note:ClearAllPoints(); r.note:SetPoint('TOPLEFT', x + 38, -33)
  end
  session.loot.state:SetWidth(small and (w - 330) or 520)
  return w, h
end

local function refreshLoot(s, council)
  -- the list holds what still waits for the answer of the player: an item leaves it when it is answered or awarded
  local me, g, count = V.me(), V.guide(V.myGuide()), V.answerCount()
  local pending = {}
  for idx, item in ipairs(s.items) do if not item.winner and not item.answers[me] then pending[#pending + 1] = idx end end
  lootOffset = math.max(0, math.min(lootOffset, #pending - LOOT_ROWS))
  for i = 1, LOOT_ROWS do
    local idx = pending[i + lootOffset]
    local item, r = idx and s.items[idx], lootRows[i]
    if item then
      local _, link, icon = V.item(item.id)
      if r.key ~= s.id .. ':' .. idx then              -- the row shows another item than before: an empty note for it
        r.key = s.id .. ':' .. idx
        r.note:SetText('')
      end
      r.idx, r.icon.id = idx, item.id
      r.icon.tex:SetTexture(icon or QUESTION)
      r.name:SetText(link)
      r.rank:SetText('Wowhead, ' .. (g and g.name or 'no guide') .. ': ' .. V.rankText(V.myGuide(), item.id))
      r.state:SetText('Item ' .. idx .. ' of ' .. #s.items)
      for n, b in ipairs(r.buttons) do
        if n <= count then b:SetText(V.answerName(n)); tintAnswer(b, n, count) end
        b:SetShown(n <= count)
      end
      r:Show()
    else
      r:Hide()
    end
  end
  local waiting = #pending
  local text = waiting == 0 and '|cff33ff99You have answered on every item.|r' or ('|cffff8040' .. waiting .. (waiting == 1 and ' item waits' or ' items wait') .. ' for your answer.|r')
  if s.test then text = '|cffff4040Test session|r, a made-up raid.  ' .. text end
  if waiting > LOOT_ROWS then text = text .. '  Scroll for more.' end
  session.loot.state:SetText(text)
  session.loot.title:SetText('Loot (' .. #s.items .. ')')
  session.loot.spec:SetText('Spec: ' .. (g and g.name or 'none'))
  session.loot.toCouncil:SetShown(council)
  return waiting
end

-- what Wowhead calls best in this slot for the spec of a candidate: this item, or the item that is
local function bestText(guide, id)
  local ids, this = V.bestInSlot(guide, id)
  if not ids then return '' end
  if this then return '|cff33ff99This item|r' end
  local _, link = V.item(ids[1])
  return link .. (#ids > 1 and (' +' .. (#ids - 1)) or '')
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
      r.cells[2]:SetText(answerText(c.resp))
      r.cells[3]:SetText(cg and cg.name or '?')
      r.cells[4]:SetText(V.rankText(c.guide, item.id))
      r.cells[5]:SetText(c.gotMain .. ' / ' .. c.gotAll)        -- awards before this session: Mainspec / all
      r.cells[6]:SetText(wornText(c.worn))
      r.cells[7]:SetText(bestText(c.guide, item.id))
      r.cells[8]:SetText(c.votes > 0 and ('|cffffd100' .. c.votes .. '|r') or '|cff6060600|r')
      r.cells[9]:SetText(c.note or '')
      r.note = c.note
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
  board.addStaged:SetShown(leader and not s.test and #V.pending > 0)
  board.addStaged:SetText('Add ' .. #V.pending .. ' put aside to the session')
end

-- what was put aside by hand, and the ways to put more aside: only for whoever may open a session
local function refreshStage()
  local may = V.isLeader(V.me())
  session.stage:SetShown(may); session.none:SetShown(not may)
  -- what waits for a trade: for whoever may hand out, and for anyone who still has something to trade
  local owed = ProblemLootcouncilDB.owed
  session.owed:SetShown(may or #owed > 0)
  owedOffset = math.max(0, math.min(owedOffset, #owed - OWED_ROWS))
  for i = 1, OWED_ROWS do
    local idx = i + owedOffset
    local o, r = owed[idx], owedRows[i]
    if o then
      local _, link, icon = V.item(o.item)
      r.idx, r.icon.id = idx, o.item
      r.icon.tex:SetTexture(icon or QUESTION)
      r.name:SetText(link)
      r.to:SetText(o.to)
      r:Show()
    else
      r:Hide()
    end
  end
  session.owed.title:SetText('Awarded, to trade (' .. #owed .. ')')
  session.owed.empty:SetShown(#owed == 0)
  session.owed.remind:SetShown(#owed > 0)
  session.owed.remind:SetEnabled(V.channel() ~= nil)
  session.owed.remind:SetText(IsInRaid() and 'Remind in raid warning' or 'Remind in party chat')
  session.owed.more:SetText(#owed > OWED_ROWS and ('Items ' .. (owedOffset + 1) .. '-' .. (owedOffset + OWED_ROWS) .. ' of ' .. #owed .. '. Scroll for more.')
    or (#owed > 0 and 'The addon puts these in the trade window when you trade with the winner.' or ''))
  if not may then return end
  local list = V.pending
  stageOffset = math.max(0, math.min(stageOffset, #list - STAGE_ROWS))
  for i = 1, STAGE_ROWS do
    local idx = i + stageOffset
    local id, r = list[idx], stageRows[i]
    if id then
      local _, link, icon = V.item(id)
      r.idx, r.icon.id = idx, id
      r.icon.tex:SetTexture(icon or QUESTION)
      -- with the time it can still be traded, as read when the bags were added
      r.name:SetText(link .. (V.tradeLeft[id] and ('  |cff999999trade: ' .. V.tradeLeft[id] .. '|r') or ''))
      r:Show()
    else
      r:Hide()
    end
  end
  session.stage.title:SetText('Items to hand out (' .. #list .. ')')
  session.stage.empty:SetShown(#list == 0)
  session.stage.more:SetText(#list > STAGE_ROWS and ('Items ' .. (stageOffset + 1) .. '-' .. (stageOffset + STAGE_ROWS) .. ' of ' .. #list .. '. Scroll for more.') or '')
  session.stage.start:SetEnabled(#list > 0)
  session.stage.clear:SetEnabled(#list > 0)
end

local function refreshSession()
  local s = V.session
  if not s then
    if sessionId and tab == 'session' then main:Hide() end      -- the session ended: its window closes
    sessionId = nil
    session.idle:Show(); session.test:SetShown(V.isLeader(V.me())); session.testHint:SetShown(V.isLeader(V.me()))
    session.list:Hide(); session.detail:Hide(); session.note:Hide(); board:Hide(); session.loot:Hide()
    refreshStage()
    return
  end
  if sessionId ~= s.id then                                      -- a new session starts at its first item
    sessionId, shownItem, offset, itemOffset = s.id, 1, 0, 0
    view, lootOffset = 'council', 0
    session.note:SetText('')
  end
  if shownItem > #s.items then shownItem = 1 end
  -- everyone answers on the loot list; a council member also has the table of answers, one view at a time
  local council = V.isCouncil(V.me())
  local loot = view == 'loot' or not council
  session.idle:Hide()
  session.loot:SetShown(loot)
  session.list:SetShown(not loot); session.detail:SetShown(not loot); board:SetShown(not loot)
  lootWaiting = refreshLoot(s, council)
  session.testMark:SetShown(s.test == true)
  refreshItems(s)

  local g = V.guide(V.myGuide())
  local item, d = s.items[shownItem], session.detail
  local _, link, icon = V.item(item.id)
  d.icon.id = item.id
  d.icon.tex:SetTexture(icon or QUESTION)
  d.item:SetText('Item ' .. shownItem .. ' of ' .. #s.items .. ': ' .. link .. (item.winner and ('  |cff33ff99goes to ' .. item.winner .. '|r') or ''))
  d.rank:SetText('Wowhead, ' .. (g and g.name or 'no guide') .. ': ' .. V.rankText(V.myGuide(), item.id))
  local bis = V.bisFor(item.id)
  d.info:SetText(bis ~= '' and ('Best in slot for: ' .. bis) or 'No Wowhead guide calls this best in slot.')
  for n, b in ipairs(d.buttons) do
    local used = n <= V.answerCount()
    if used then b:SetText(V.answerName(n)); tintAnswer(b, n, V.answerCount()) end
    b:SetShown(used and not item.winner)
  end
  d.noteLabel:SetShown(not item.winner); session.note:SetShown(not loot and not item.winner)
  d.done:SetShown(item.winner ~= nil)
  d.done:SetText(item.winner and ('|cff33ff99Awarded to ' .. item.winner .. '.|r') or '')
  d.spec:SetText('Spec: ' .. (g and g.name or 'none'))

  if council then refreshBoard(s, item) end
end

-- ---------------------------------------------------------------- the history tab
local historyRows = {}
local HCOLS = { { 'Date', 86 }, { 'Item', 230 }, { 'Winner', 120 }, { 'Answer', 100 }, { 'Spec', 100 }, { 'Wowhead', 100 }, { 'Handed out', 96 } }
local dayRows, playerRows = {}, {}

-- a list to pick one line from: the first line stands for all of them
local function pickList(parent, name, title, x, w, rows, onPick, onWheel)
  local b = box(parent, name, title)
  b:SetPoint('TOPLEFT', x, -34)
  b:SetPoint('BOTTOMLEFT', x, 42)
  b:SetWidth(w)
  b:EnableMouseWheel(true)
  b:SetScript('OnMouseWheel', function(_, delta) onWheel(delta); V.refresh() end)
  for i = 1, PICK_ROWS do
    local r = CreateFrame('Button', name .. 'Row' .. i, b)
    r:SetSize(w - 12, 20)
    r:SetPoint('TOPLEFT', 6, -28 - (i - 1) * 21)
    r.chosen = fill(r, GOLD[1], GOLD[2], GOLD[3], 0.13)
    r.chosen:SetAllPoints(r)
    r.bar = fill(r, GOLD[1], GOLD[2], GOLD[3], 1, 'ARTWORK')
    r.bar:SetPoint('TOPLEFT', 0, 0); r.bar:SetPoint('BOTTOMLEFT', 0, 0); r.bar:SetWidth(2)
    glow(r, 0.07)
    r.name = label(r, 'GameFontHighlightSmall', w - 54); r.name:SetPoint('LEFT', 8, 0)
    r.count = label(r, 'GameFontDisableSmall', 30); r.count:SetPoint('RIGHT', -6, 0); r.count:SetJustifyH('RIGHT')
    r:SetScript('OnClick', function(self) onPick(self.value); V.refresh() end)
    rows[i] = r
  end
  return b
end
-- fill such a list: all = the text of its first line, list = { { value, count } }, chosen = the value picked (nil = all)
local function fillPick(rows, all, total, list, chosen, offset)
  for i = 1, PICK_ROWS do
    local r, idx = rows[i], i + offset
    local e = idx > 1 and list[idx - 1]
    if idx == 1 then
      r.value = nil
      r.name:SetText(all); r.count:SetText(tostring(total))
    elseif e then
      r.value = e[1]
      r.name:SetText(e[1]); r.count:SetText(tostring(e[2]))
    end
    local on = (idx == 1 and chosen == nil) or (e and e[1] == chosen) or false
    r.chosen:SetShown(on); r.bar:SetShown(on)
    r:SetShown(idx == 1 or e ~= nil)
  end
end

local function buildHistory()
  history = panel('ProblemLootcouncilHistory')
  local find = label(history, 'GameFontHighlight')
  find:SetPoint('TOPLEFT', 18, -10)
  find:SetText('Search')
  history.search = editBox(history, 'ProblemLootcouncilHistorySearch', 200)
  history.search:SetPoint('TOPLEFT', 76, -6)
  history.search:SetScript('OnTextChanged', function(self) hFilter = self:GetText() or ''; hOffset = 0; V.refresh() end)
  history.count = label(history, 'GameFontHighlight', 400)
  history.count:SetPoint('LEFT', history.search, 'RIGHT', 14, 0)
  history.all = button(history, 'Show all', 90, function()
    hDay, hPlayer, hOffset, dayOffset, playerOffset = nil, nil, 0, 0, 0
    history.search:SetText(''); hFilter = ''
    V.refresh()
  end)
  history.all:SetPoint('TOPRIGHT', -12, -6)

  -- narrow the list down: to one day, and to one winner
  history.days = pickList(history, 'ProblemLootcouncilHistoryDays', 'Date', 10, 150, dayRows,
    function(day) hDay, hPlayer, hOffset, playerOffset = day, nil, 0, 0 end,
    function(delta) dayOffset = math.max(0, dayOffset - delta) end)
  history.players = pickList(history, 'ProblemLootcouncilHistoryPlayers', 'Player', 166, 196, playerRows,
    function(player) hPlayer, hOffset = player, 0 end,
    function(delta) playerOffset = math.max(0, playerOffset - delta) end)

  history.list = box(history)
  history.list:SetPoint('TOPLEFT', 368, -34)
  history.list:SetPoint('BOTTOMRIGHT', -10, 42)
  columns(history.list, HCOLS, 14, -10)
  for i = 1, HROWS do
    local r = tableRow(history.list, i, HCOLS, 842, 20, 10, -30)
    r.cells[2]:ClearAllPoints()
    r.cells[2]:SetPoint('LEFT', 4 + HCOLS[1][2] + 22, 0)
    r.cells[2]:SetWidth(HCOLS[2][2] - 28)
    r.icon = itemIcon(r, 16)
    r.icon:SetPoint('LEFT', 4 + HCOLS[1][2], 0)
    historyRows[i] = r
  end
  history:EnableMouseWheel(true)
  history:SetScript('OnMouseWheel', function(_, delta) hOffset = math.max(0, hOffset - delta); V.refresh() end)
  history.more = label(history, nil, 500)
  history.more:SetPoint('BOTTOMLEFT', 18, 18)

  -- the same awards as text to copy, in place of the list
  export = box(history, 'ProblemLootcouncilExport')
  export:SetPoint('TOPLEFT', 368, -34)
  export:SetPoint('BOTTOMRIGHT', -10, 42)
  export.hint = label(export, 'GameFontHighlight', 820)
  export.hint:SetPoint('TOPLEFT', 14, -10)
  local scroll = CreateFrame('ScrollFrame', 'ProblemLootcouncilExportScroll', export, 'UIPanelScrollFrameTemplate')
  scroll:SetPoint('TOPLEFT', 12, -32)
  scroll:SetPoint('BOTTOMRIGHT', -32, 10)
  export.box = CreateFrame('EditBox', 'ProblemLootcouncilExportBox', scroll)
  export.box:SetMultiLine(true)
  export.box:SetFontObject(ChatFontNormal)
  export.box:SetWidth(800)
  export.box:SetAutoFocus(false)
  export.box:SetScript('OnEscapePressed', function(self) self:ClearFocus(); exporting = false; V.refresh() end)
  scroll:SetScrollChild(export.box)
  export:Hide()

  history.toggle = button(history, '', 140, function()
    exporting = not exporting
    V.refresh()
    if exporting then export.box:SetFocus(); export.box:HighlightText() end
  end)
  history.toggle:SetPoint('BOTTOMRIGHT', -12, 12)
end

local function refreshHistory()
  local all = #ProblemLootcouncilDB.history
  history.toggle:SetText(exporting and 'Back to the list' or 'Export as text')
  history.list:SetShown(not exporting)
  export:SetShown(exporting)
  -- a day or a winner that is no longer in the history (it was emptied) stands for nothing
  local days = V.historyDays()
  local known = false
  for _, d in ipairs(days) do if d[1] == hDay then known = true end end
  if not known then hDay = nil end
  local players = V.historyPlayers(hDay)
  known = false
  for _, p in ipairs(players) do if p[1] == hPlayer then known = true end end
  if not known then hPlayer = nil end
  dayOffset = math.max(0, math.min(dayOffset, #days + 1 - PICK_ROWS))
  playerOffset = math.max(0, math.min(playerOffset, #players + 1 - PICK_ROWS))
  local ofDay = 0
  for _, p in ipairs(players) do ofDay = ofDay + p[2] end
  fillPick(dayRows, 'All dates', all, days, hDay, dayOffset)
  fillPick(playerRows, 'All players', ofDay, players, hPlayer, playerOffset)
  local narrowed = hDay ~= nil or hPlayer ~= nil or strtrim(hFilter) ~= ''
  history.all:SetShown(narrowed)
  if exporting then
    -- the text is what the list shows: narrowed down like it
    local shown = V.historyList(hFilter, hDay, hPlayer)
    export.hint:SetText(all == 0 and 'Nothing has been awarded yet.'
      or (#shown .. (#shown == 1 and ' award' or ' awards') .. '. Press Ctrl+C to copy, then paste into a spreadsheet. Columns are separated by tabs.'))
    local text = V.exportText(narrowed and shown or nil)
    if export.box:GetText() ~= text then export.box:SetText(text) end
    history.count:SetText('')
    history.more:SetText('')
    return
  end
  local list = V.historyList(hFilter, hDay, hPlayer)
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
      r.cells[4]:SetText(h.as or V.RESPONSES[h.resp] or 'no answer')
      r.cells[5]:SetText(g and g.name or '')
      r.cells[6]:SetText(h.guide and V.rankText(h.guide, h.item) or '')
      -- when the item was handed out, for the awards of this player: the time, with the day when it was another
      r.cells[7]:SetText(h.given and date(date('%Y-%m-%d', h.given) == date('%Y-%m-%d', h.t) and '%H:%M' or '%m-%d %H:%M', h.given)
        or (h.owed and '|cffff8040not yet|r' or ''))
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
local AUTO_TEXT = { off = 'Loot goes on the list: never', rare = 'Loot goes on the list: rare and better', epic = 'Loot goes on the list: epic and better' }

local function tick(parent, name, y, text, get, set)
  local c = checkBox(parent, name, 18)
  c:SetPoint('TOPLEFT', 14, y - 3)
  c.label = label(parent, 'GameFontHighlight', 360)
  c.label:SetPoint('LEFT', c, 'RIGHT', 8, 0)
  c.label:SetText(text)
  c.get = get
  c:SetScript('OnClick', function(self) set(self:GetChecked() and true or false); V.refresh() end)
  return c
end

local function buildSettings()
  settings = panel('ProblemLootcouncilSettings')

  local o = box(settings, nil, 'Options')
  o:SetPoint('TOPLEFT', 10, -4)
  o:SetSize(420, 520)
  settings.auto = button(o, '', 320, function()
    for i, key in ipairs(AUTO_ORDER) do
      if key == ProblemLootcouncilDB.auto then ProblemLootcouncilDB.auto = AUTO_ORDER[i % #AUTO_ORDER + 1]; break end
    end
    V.refresh()
  end)
  settings.auto:SetPoint('TOPLEFT', 12, -34)
  local autoHint = label(o, 'GameFontDisableSmall', 396)
  autoHint:SetPoint('TOPLEFT', 14, -60)
  autoHint:SetText('When you loot in a raid as leader or master looter.')
  settings.ticks = {
    tick(o, 'ProblemLootcouncilSettingsLootSelf', -80, 'As master looter, loot those items to my own bags', function() return ProblemLootcouncilDB.lootSelf == true end, function(v) ProblemLootcouncilDB.lootSelf = v end),
    tick(o, 'ProblemLootcouncilSettingsAnnounce', -101, 'Announce awards as a raid warning', function() return ProblemLootcouncilDB.announce end, function(v) ProblemLootcouncilDB.announce = v end),
    tick(o, 'ProblemLootcouncilSettingsTooltip', -122, 'Wowhead ranks and earlier awards in item tooltips', function() return ProblemLootcouncilDB.tooltip ~= false end, function(v) ProblemLootcouncilDB.tooltip = v end),
    tick(o, 'ProblemLootcouncilSettingsMinimap', -143, 'Minimap button', function() return ProblemLootcouncilDB.minimap ~= false end,
      function(v) ProblemLootcouncilDB.minimap = v; V.updateMinimapButton() end),
    tick(o, 'ProblemLootcouncilSettingsAutoPass', -164, 'Pass by yourself on items your class cannot use', function() return ProblemLootcouncilDB.autoPass ~= false end, function(v) ProblemLootcouncilDB.autoPass = v end),
  }
  settings.spec = button(o, 'Spec', 320, function() V.nextGuide(); V.refresh() end)
  settings.spec:SetPoint('TOPLEFT', 12, -196)
  settings.specHint = label(o, 'GameFontDisableSmall', 396)
  settings.specHint:SetPoint('TOPLEFT', 14, -222)

  -- the answer buttons: how many, and what they are called
  local answers = label(o, 'GameFontNormal')
  answers:SetPoint('TOPLEFT', 12, -248)
  answers:SetText('Answer buttons')
  settings.answers = {}
  for n = 1, V.MAX_ANSWERS do
    local e = editBox(o, 'ProblemLootcouncilAnswerName' .. n, 170, 16)
    e:SetPoint('TOPLEFT', 134, -244 - n * 26)
    e.was = label(o, 'GameFontHighlight', 110)
    e.was:SetPoint('TOPLEFT', 14, -248 - n * 26)
    e:SetScript('OnTextChanged', function(self) V.setAnswerName(n, self:GetText()) end)
    e.remove = button(o, 'Delete', 70, function() V.removeAnswer(n); V.refresh() end)
    e.remove:SetPoint('LEFT', e, 'RIGHT', 8, 0)
    settings.answers[n] = e
  end
  settings.more = button(o, 'Add a button', 120, function() V.setAnswerCount((ProblemLootcouncilDB.answerCount or 4) + 1); V.refresh() end)
  settings.more:SetPoint('TOPLEFT', 12, -432)
  local answersHint = label(o, 'GameFontDisableSmall', 396)
  answersHint:SetPoint('TOPLEFT', 14, -460)
  answersHint:SetText('Leave a name empty for the one on the left. Your sessions use yours.')
  local answersMean = label(o, 'GameFontDisableSmall', 396)
  answersMean:SetPoint('TOPLEFT', 14, -476)
  answersMean:SetText('The first is the main answer in the loot count. The last is a pass.')
  local answersWhen = label(o, 'GameFontDisableSmall', 396)
  answersWhen:SetPoint('TOPLEFT', 14, -492)
  answersWhen:SetText('Changes count from the next session you open.')

  local c = box(settings, nil, 'Council')
  c:SetPoint('TOPLEFT', 440, -4)
  c:SetPoint('BOTTOMRIGHT', -10, 10)
  settings.council = label(c, 'GameFontHighlight', 660)
  settings.council:SetPoint('TOPLEFT', 14, -34)
  local who = label(c, 'GameFontDisableSmall', 760)
  who:SetPoint('TOPLEFT', 14, -54)
  who:SetText('Council members see every answer and vote. Whoever opens the session is always one, and awards the items.')
  -- the members of the group, to tick onto the council: four columns of ten
  settings.members = {}
  for i = 1, 40 do
    local m = checkBox(c, 'ProblemLootcouncilCouncilTick' .. i, 16)
    m:SetPoint('TOPLEFT', 14 + ((i - 1) % MEMBER_COLS) * 192, -82 - math.floor((i - 1) / MEMBER_COLS) * 21)
    m.label = label(c, nil, 164)
    m.label:SetPoint('LEFT', m, 'RIGHT', 6, 0)
    m:SetScript('OnClick', function(self)
      ProblemLootcouncilDB.council[self.who] = self:GetChecked() and true or nil
      V.refresh()
    end)
    settings.members[i] = m
  end
  settings.away = label(c, nil, 660)
  settings.away:SetPoint('TOPLEFT', 14, -300)
  settings.versions = button(c, 'Check who has the addon', 190, function() V.askVersions(); V.refresh() end)
  settings.versions:SetPoint('TOPLEFT', 12, -392)
  settings.versionHint = label(c, 'GameFontDisableSmall', 540)
  settings.versionHint:SetPoint('LEFT', settings.versions, 'RIGHT', 10, 0)
  local byName = label(c, 'GameFontHighlight')
  byName:SetPoint('TOPLEFT', 14, -332)
  byName:SetText('By name')
  settings.name = editBox(c, 'ProblemLootcouncilSettingsName', 160, 12)
  settings.name:SetPoint('TOPLEFT', 84, -328)
  local function edit(verb)
    local name = strtrim(settings.name:GetText() or '')
    if name == '' then return end
    V.council(verb .. ' ' .. name)
    settings.name:SetText('')
    V.refresh()
  end
  settings.name:SetScript('OnEnterPressed', function() edit('add') end)
  local add = button(c, 'Add', 70, function() edit('add') end)
  add:SetPoint('LEFT', settings.name, 'RIGHT', 8, 0)
  local remove = button(c, 'Remove', 80, function() edit('remove') end)
  remove:SetPoint('LEFT', add, 'RIGHT', 4, 0)
  local hint = label(c, 'GameFontDisableSmall', 660)
  hint:SetPoint('TOPLEFT', 14, -358)
  hint:SetText('For someone who is not in the group. Changes count from the next session you open.')
end

local function refreshSettings()
  settings.auto:SetText(AUTO_TEXT[ProblemLootcouncilDB.auto] or AUTO_TEXT.off)
  for _, c in ipairs(settings.ticks) do c:SetChecked(c.get()) end
  local g = V.guide(V.myGuide())
  settings.spec:SetText('Ranks from: ' .. (g and g.name or 'none'))
  local guides, read = V.myGuides()
  settings.specHint:SetText((read and (#guides > 1 and 'From your talents. Click for the other guide.' or 'Read from your talents.')
    or 'Talents not read: click to pick your guide.') .. ' Lists read ' .. V.BIS_DATE .. '.')
  local count = ProblemLootcouncilDB.answerCount or 4
  for n, e in ipairs(settings.answers) do
    local own = ProblemLootcouncilDB.answers[n] or ''
    if strtrim(e:GetText() or '') ~= own then e:SetText(own) end
    e.was:SetText(V.defaultAnswerName(n, count))
    e:SetShown(n <= count); e.was:SetShown(n <= count)
    e.remove:SetShown(n <= count); e.remove:SetEnabled(count > V.MIN_ANSWERS)
  end
  settings.more:SetEnabled(count < V.MAX_ANSWERS)
  local names = V.councilNames()
  settings.council:SetText('The session leader' .. (#names > 0 and (', ' .. table.concat(names, ', ')) or ' only'))

  local members, here, me = V.groupMembers(), {}, V.me()
  for i, c in ipairs(settings.members) do
    local m = members[i]
    if m then
      here[m.name] = true
      c.who = m.name
      local version = V.versions[m.name]
      c.label:SetText(classColored(m.name, m.class) .. (version and ('  |cff33ff99' .. version .. '|r') or (V.versionAsked and '  |cffff4040no answer|r' or '')))
      c:SetChecked(m.name == me or ProblemLootcouncilDB.council[m.name] == true)
      c:SetEnabled(m.name ~= me)                    -- whoever leads the session is always on the council
    end
    c:SetShown(m ~= nil); c.label:SetShown(m ~= nil)
  end
  local away = {}
  for _, n in ipairs(names) do if not here[n] then away[#away + 1] = n end end
  if #members == 0 then settings.away:SetText('You are not in a group. In one, its members are listed above to tick.')
  elseif #away > 0 then settings.away:SetText('On the council but not in the group: ' .. table.concat(away, ', '))
  else settings.away:SetText('') end
  settings.versions:SetShown(#members > 0)
  settings.versionHint:SetText(#members == 0 and '' or (V.versionAsked
    and ('Yours is ' .. V.VERSION .. '. "No answer" means no addon, or one older than 0.2.0.')
    or 'Shows the version of everyone in the group next to their name.'))
end

-- ---------------------------------------------------------------- the window
local function tabButton(i, key, text)
  local b = CreateFrame('Button', nil, main)
  b:SetSize(104, 28)
  b:SetPoint('TOPLEFT', 256 + (i - 1) * 108, -12)
  b.ground = fill(b, 1, 1, 1, 0.06, 'ARTWORK')
  b.ground:SetAllPoints(b)
  b.mark = fill(b, GOLD[1], GOLD[2], GOLD[3], 1, 'ARTWORK')
  b.mark:SetPoint('BOTTOMLEFT', 0, 0)
  b.mark:SetPoint('BOTTOMRIGHT', 0, 0)
  b.mark:SetHeight(2)
  b:SetNormalFontObject('GameFontNormal')
  b:SetHighlightFontObject('GameFontHighlight')
  b:SetText(text)
  b:SetScript('OnClick', function()
    tab, exporting = key, false
    if key == 'settings' and V.channel() then V.askVersions() end
    V.refresh()
  end)
  tabButtons[key] = b
end

local function build()
  if main then return end
  main = CreateFrame('Frame', 'ProblemLootcouncilFrame', UIParent, BackdropTemplateMixin and 'BackdropTemplate' or nil)
  main:SetSize(WIDTH, HEIGHT)
  main:SetPoint('CENTER', 0, 30)
  main:SetFrameStrata('DIALOG')
  skin(main, 0.045, 0.045, 0.055, 0.97, 0, 0, 0)
  main:SetMovable(true); main:EnableMouse(true); main:RegisterForDrag('LeftButton'); main:SetClampedToScreen(true)
  main:SetScript('OnDragStart', main.StartMoving)
  main:SetScript('OnDragStop', main.StopMovingOrSizing)
  droppable(main)                                                -- an item let go anywhere on the session tab
  main:Hide()
  table.insert(UISpecialFrames, 'ProblemLootcouncilFrame')       -- Escape closes it

  -- the heading: icon, name, tabs, and a line under them
  local head = fill(main, 0.10, 0.10, 0.12, 1, 'BORDER')
  head:SetPoint('TOPLEFT', 1, -1)
  head:SetPoint('TOPRIGHT', -1, -1)
  head:SetHeight(40)
  local rule = fill(main, GOLD[1], GOLD[2], GOLD[3], 0.45, 'ARTWORK')
  rule:SetPoint('TOPLEFT', 1, -41)
  rule:SetPoint('TOPRIGHT', -1, -41)
  rule:SetHeight(1)
  local version = main:CreateFontString(nil, 'OVERLAY', 'GameFontDisableSmall')
  version:SetPoint('TOPRIGHT', -36, -16)
  version:SetText(V.VERSION)
  local icon = main:CreateTexture(nil, 'ARTWORK')
  icon:SetTexture('Interface\\AddOns\\ProblemLootcouncil\\icon')
  icon:SetSize(26, 26)
  icon:SetPoint('TOPLEFT', 12, -9)
  local title = main:CreateFontString(nil, 'OVERLAY', 'GameFontNormalLarge')
  title:SetPoint('TOPLEFT', 46, -14)
  title:SetText('Problem Lootcouncil')
  local close = CreateFrame('Button', nil, main, 'UIPanelCloseButton')
  close:SetPoint('TOPRIGHT', -2, -3)
  for i, t in ipairs(TABS) do tabButton(i, t[1], t[2]) end
  buildSession(); buildHistory(); buildSettings()
end

function V.refresh()
  if not main then return end
  refreshSession(); refreshHistory(); refreshSettings()
  session:SetShown(tab == 'session'); history:SetShown(tab == 'history'); settings:SetShown(tab == 'settings')
  -- a raider who only answers gets a small window; the council, and every other tab, the wide one
  local small = tab == 'session' and V.session ~= nil and not V.isCouncil(V.me())
  main:SetSize(layoutLoot(small, lootWaiting))
  for key, b in pairs(tabButtons) do
    b.mark:SetShown(key == tab)
    b.ground:SetColorTexture(1, 1, 1, key == tab and 0.14 or 0.05)
  end
end

-- the items the class cannot use were passed on: a raider with nothing left to answer has no use for the window
function V.afterAutoPass()
  if main and main:IsShown() and tab == 'session' and V.session and not V.isCouncil(V.me()) and waitingItems() == 0 then main:Hide() end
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

-- is the window open on its session tab: only then does a shift-click or an alt-click hand out an item
function V.sessionTabShown() return main ~= nil and main:IsShown() and tab == 'session' end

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
