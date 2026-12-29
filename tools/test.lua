-- The checks of Problem Lootcouncil, run by check.js in a stand-in for the game. NS is the addon's shared table.
local n = 0
local function check(ok, what) n = n + 1; assert(ok, 'FAILED: ' .. what) end
local function from(who, ...) MOCK.fire('CHAT_MSG_ADDON', 'ProblemLC', table.concat({ ... }, '^'), 'RAID', who) end
local function chatHas(pattern) for _, m in ipairs(MOCK.chat) do if m:find(pattern) then return true end end; return false end
-- shown, and so is everything it sits in
local function vis(f) while f do if not f:IsShown() then return false end; f = f.parent end; return true end
local function slash(text) SlashCmdList.PROBLEMLOOTCOUNCIL(text) end
MOCK.class = 'WARRIOR'

-- the data
local classes, count = {}, 0
for _, g in ipairs(NS.GUIDES) do
  classes[g.class] = true; count = count + 1
  local items = 0
  for id, text in pairs(NS.BIS[g.key]) do
    items = items + 1
    check(type(id) == 'number' and text:match('^[1-5].'), g.key .. ' item ' .. tostring(id) .. ' has a tier and words')
  end
  check(items >= 30, g.key .. ' lists items, got ' .. items)
end
local nClasses = 0; for _ in pairs(classes) do nClasses = nClasses + 1 end
check(count == 28 and nClasses == 9, '28 guides over nine classes')
local tier, label = NS.rank('warrior/arms', 278488)
check(tier == 1 and label == 'BiS', 'the best head of Wowhead is best in slot for Arms')
check(NS.rank('warrior/arms', 1) == nil, 'an item no guide lists has no rank')
check(#NS.guidesFor('DRUID') == 4, 'a druid has four guides')
check(NS.bisFor(278488, 'WARRIOR'):find('Combat Rogue'), 'best in slot for other classes is named')

-- loading
MOCK.fire('ADDON_LOADED', 'SomethingElse')
check(SlashCmdList.PROBLEMLOOTCOUNCIL == nil, 'nothing happens on another addon')
MOCK.fire('ADDON_LOADED', 'ProblemLootcouncil')
check(SlashCmdList.PROBLEMLOOTCOUNCIL ~= nil and MOCK.prefix == 'ProblemLC', 'the command and the message prefix are registered')
check(ProblemLootcouncilDB.announce == true and next(ProblemLootcouncilDB.council) == nil, 'settings start out')
check(NS.myGuide() == 'warrior/arms', 'the first guide of the class until one is chosen')
slash('spec'); check(NS.myGuide() == 'warrior/fury', 'the spec command moves to the next guide')
slash('spec'); slash('spec'); check(NS.myGuide() == 'warrior/arms', 'and round again')
ProblemLootcouncilCharDB.guide = 'mage/fire'; check(NS.myGuide() == 'warrior/arms', 'a guide of another class is not used')
ProblemLootcouncilCharDB.guide = nil

-- the minimap button
check(ProblemLootcouncilMinimapButton == nil, 'no minimap button before login')
MOCK.fire('PLAYER_LOGIN')
local mini = ProblemLootcouncilMinimapButton
check(mini ~= nil and mini:IsShown() and mini.parent == Minimap, 'the minimap button is there after login')
mini.scripts.OnClick(mini, 'LeftButton')
check(vis(ProblemLootcouncilFrame) and vis(ProblemLootcouncilLoot) and vis(MOCK.find('Button', 'Start a test session')), 'a click opens the window, on the session tab')
check(not vis(ProblemLootcouncilSettings) and not vis(ProblemLootcouncilHistory) and not vis(ProblemLootcouncilBoard), 'and nothing else')
check(ProblemLootcouncilSettingsMinimap:GetChecked() == true, 'which show the button as on')
mini.scripts.OnClick(mini, 'LeftButton'); check(not vis(ProblemLootcouncilFrame), 'and a second click closes it')
mini.scripts.OnClick(mini, 'RightButton'); check(vis(ProblemLootcouncilSettings) and not vis(ProblemLootcouncilLoot), 'a right-click opens the settings tab')
mini.scripts.OnClick(mini, 'RightButton'); check(not vis(ProblemLootcouncilFrame), 'and a second one closes the window')
mini.scripts.OnDragStart(mini); mini.scripts.OnUpdate(mini, 0.016); mini.scripts.OnDragStop(mini)
check(type(ProblemLootcouncilDB.minimapAngle) == 'number' and mini.scripts.OnUpdate == nil, 'dragging saves where the button sits')
slash('minimap'); check(not mini:IsShown() and ProblemLootcouncilDB.minimap == false, 'the command hides it')
slash('minimap'); check(mini:IsShown() and ProblemLootcouncilDB.minimap == true, 'and shows it again')
ProblemLootcouncilSettingsMinimap:SetChecked(false); ProblemLootcouncilSettingsMinimap.scripts.OnClick(ProblemLootcouncilSettingsMinimap)
check(not mini:IsShown(), 'the tick box hides it too')
slash('minimap'); check(mini:IsShown(), 'back on for the rest')

-- the tooltip
local lines = {}
local tip = { AddDoubleLine = function(_, a, b) lines[#lines + 1] = a .. '=' .. b end, AddLine = function(_, a) lines[#lines + 1] = a end }
NS.tooltipLines(tip, 278488)
check(#lines == 5 and lines[1]:find('Wowhead Arms=.*BiS') and lines[4]:find('Best in slot for') and lines[5] == 'Wowhead lists read ' .. NS.BIS_DATE, 'the tooltip names the ranks and the day the lists were read, got ' .. table.concat(lines, ' / '))
lines = {}; NS.tooltipLines(tip, 1); check(#lines == 0, 'nothing on an item no guide lists')

-- alone: the whole round
slash('start'); check(NS.session == nil and chatHas('Name the items'), 'a start without items says how')
slash('start item:278488 item:19325 item:13965')
local s = NS.session
check(s and #s.items == 3 and s.leader == 'Tester', 'alone, anyone opens a session')
check(vis(ProblemLootcouncilLoot) and vis(ProblemLootcouncilBoard), 'the leader sees both windows')
check(MOCK.find('Button', 'Spec: Arms') ~= nil, 'the spec button names the guide')
MOCK.worn = { [11] = 111, [12] = 222 }
MOCK.click('Mainspec')
local a = s.items[1].answers.Tester
check(a and a.resp == 1 and a.guide == 'warrior/arms' and a.class == 'WARRIOR' and a.worn == '111,222', 'the answer carries spec, class and what is worn')
check(MOCK.findLike('FontString', 'Your answer: .*Mainspec') ~= nil, 'the loot window shows the answer')
MOCK.click('Offspec'); check(s.items[1].answers.Tester.resp == 3, 'an answer can be changed')
MOCK.click('Vote'); check(NS.candidates(1)[1].votes == 1 and MOCK.find('Button', 'Unvote'), 'a vote counts')
MOCK.click('Unvote'); check(NS.candidates(1)[1].votes == 0, 'and can be taken back')
ProblemLootcouncilItem2.scripts.OnClick(ProblemLootcouncilItem2); check(MOCK.findLike('FontString', '^Item 2 of 3') ~= nil, 'a click on an item in the list shows it')
check(ProblemLootcouncilItem3:IsShown() and not ProblemLootcouncilItem4:IsShown(), 'the list has a row for each item')
ProblemLootcouncilItem1.scripts.OnClick(ProblemLootcouncilItem1)
MOCK.click('Award')
check(s.items[1].winner == 'Tester' and #ProblemLootcouncilDB.history == 1 and ProblemLootcouncilDB.history[1].resp == 3, 'the award is kept in the history')
check(chatHas('goes to Tester %(Offspec, Wowhead: BiS') and #MOCK.said == 0, 'and printed, but not said in chat when alone')
NS.respond(1, 1); check(s.items[1].answers.Tester.resp == 3, 'no answers after the award')
slash('history')
check(vis(ProblemLootcouncilHistory) and NS.historyList()[1].to == 'Tester' and MOCK.findLike('FontString', '^1 award$') ~= nil, 'the history command opens the window with the award')
slash('history'); check(not vis(ProblemLootcouncilHistory), 'and closes it again')
slash('add item:19325 item:13965'); check(#s.items == 5, 'items can be added')
slash('end')
check(NS.session == nil and not vis(ProblemLootcouncilLoot) and not vis(ProblemLootcouncilBoard), 'the end closes the windows')
check(#MOCK.sent == 0, 'nothing is sent when alone')

-- in a raid, not leading
MOCK.roster = { { 'Lead', 2, 'PALADIN' }, { 'Tester', 0, 'WARRIOR' }, { 'Bob', 0, 'WARRIOR' }, { 'Cara', 0, 'WARRIOR' }, { 'Dan', 1, 'MAGE' } }
slash('start 278488'); check(NS.session == nil and chatHas('Only the group leader'), 'only the leader opens a session')
slash('test'); check(NS.session == nil, 'no test in a group')
from('Bob', 'START', 's1', '18404,278488'); check(NS.session == nil, 'a session from someone who is not the leader is ignored')
from('Lead-Mock', 'START', 's1', '18404,278488')
s = NS.session
check(s and s.leader == 'Lead' and #s.items == 2, 'the leader opens one, the realm is cut off the name')
check(vis(ProblemLootcouncilLoot) and not vis(ProblemLootcouncilBoard), 'a raider sees the loot window only')
from('Bob', 'RESP', 's1', '1', '1', 'warrior/arms', 'WARRIOR', '278488', '')      -- Onslaught Girdle, Arms: good
from('Cara', 'RESP', 's1', '1', '1', 'warrior/fury', 'WARRIOR', '', '')          -- Fury: great
from('Dan', 'RESP', 's1', '1', '3', 'mage/fire', 'MAGE', '', '')
from('Dan', 'RESP', 's0', '1', '1', 'mage/fire', 'MAGE', '', ''); from('Dan', 'RESP', 's1', '9', '1', 'mage/fire', 'MAGE', '', ''); from('Dan', 'RESP', 's1', '1', '7', 'mage/fire', 'MAGE', '', '')
local list = NS.candidates(1)
check(#list == 3 and list[1].name == 'Cara' and list[2].name == 'Bob' and list[3].name == 'Dan', 'sorted by answer, then by Wowhead rank')
check(list[1].tier == 2 and list[2].tier == 3 and list[3].tier == 9 and list[3].label == nil, 'the rank is read from each one\'s own guide')
from('Bob', 'VOTE', 's1', '1', 'Cara', '1'); check(NS.candidates(1)[1].votes == 0, 'a vote from outside the council is ignored')
NS.vote(1, 'Cara'); check(#MOCK.sent == 0, 'and a raider cannot send one')
from('Bob', 'COUNCIL', 's1', 'Bob'); check(not NS.isCouncil('Bob'), 'only the leader names the council')
from('Lead', 'COUNCIL', 's1', 'Tester,Dan')
check(NS.isCouncil('Tester') and NS.isCouncil('Dan') and NS.isCouncil('Lead') and vis(ProblemLootcouncilBoard), 'the council sees the council window')
from('Dan', 'VOTE', 's1', '1', 'Cara', '1'); from('Lead', 'VOTE', 's1', '1', 'Bob', '1')
MOCK.click('Vote')
list = NS.candidates(1)
check(list[1].votes == 2 and list[1].voted and list[2].votes == 1, 'votes are counted per candidate')
from('Dan', 'VOTE', 's1', '1', 'Bob', '1'); list = NS.candidates(1); check(list[1].votes == 1 and list[2].votes == 2, 'a council member has one vote per item')
from('Dan', 'VOTE', 's1', '1', 'Nobody', '1'); check(NS.candidates(1)[2].votes == 1, 'a vote for someone who did not answer is no vote')
local awardShown = false
for _, f in ipairs(MOCK.frames) do if f.__kind == 'Button' and f.text == 'Award' and f:IsShown() and f.parent:IsShown() then awardShown = true end end
check(not awardShown and not MOCK.find('Button', 'End session'):IsShown(), 'only the leader gets Award and End session')
NS.award(1, 'Cara'); from('Bob', 'AWARD', 's1', '1', 'Bob'); check(s.items[1].winner == nil, 'only the leader awards')
from('Lead', 'AWARD', 's1', '1', 'Cara')
check(s.items[1].winner == 'Cara' and #ProblemLootcouncilDB.history == 2 and #MOCK.said == 0, 'the award arrives, and only the leader says it in chat')
from('Bob', 'END', 's1'); check(NS.session ~= nil, 'only the leader ends the session')
from('Lead', 'END', 's1'); check(NS.session == nil and not vis(ProblemLootcouncilLoot), 'the leader ends it')

-- a raider answers on the loot list: every item a row with its own answer buttons
from('Lead', 'START', 'adv', '12587,278488,19325')
local wide, high = 1240, 580
local function row(i) return _G['ProblemLootcouncilLootRow' .. i] end
local function press(i, text)
  for _, b in ipairs(row(i).buttons) do if b:IsShown() and b.text == text then return b.scripts.OnClick(b) end end
  error('row ' .. i .. ' has no button ' .. text)
end
local items = NS.session.items
check(ProblemLootcouncilFrame.width == 765 and ProblemLootcouncilFrame.height == 280, 'a raider gets a small window: four answer buttons wide, three items high, ' .. ProblemLootcouncilFrame.width .. 'x' .. ProblemLootcouncilFrame.height)
check(vis(ProblemLootcouncilLootList) and not vis(ProblemLootcouncilBoard) and not vis(ProblemLootcouncilItem1), 'a raider gets the loot list and not the answers of the raid')
check(vis(row(1)) and vis(row(3)) and not vis(row(4)) and row(2).name.text == select(2, NS.item(278488)) and row(2).rank.text:find('^Wowhead, '), 'one row for every item, with its rank')
check(not vis(MOCK.find('Button', 'Council view')) and MOCK.findLike('FontString', '3 items wait for your answer') ~= nil, 'and how many wait for an answer')
press(2, 'Pass')
check(items[2].answers.Tester.resp == 4 and items[1].answers.Tester == nil, 'a button answers on the item of its row')
check(vis(row(1)) and vis(row(2)) and not vis(row(3)) and row(1).name.text == select(2, NS.item(12587)) and row(2).name.text == select(2, NS.item(19325)), 'and the row is gone: the items that wait move up')
check(MOCK.findLike('FontString', '2 items wait for your answer') ~= nil and row(2).state.text == 'Item 3 of 3', 'each row says which item of the session it is')
row(2).note:SetText('for pvp'); press(2, 'Offspec')
check(items[3].answers.Tester.resp == 3 and items[3].answers.Tester.note == 'for pvp' and not vis(row(2)), 'the note of the row goes with the answer')
check(row(1).note:GetText() == '' and MOCK.findLike('FontString', '1 item waits for your answer') ~= nil, 'and does not stay behind for another item')
from('Lead', 'AWARD', 'adv', '1', 'Bob'); check(not vis(row(1)) and vis(ProblemLootcouncilFrame), 'an item awarded before the answer leaves the list too')
from('Lead', 'ADD', 'adv', '13965'); check(vis(row(1)) and row(1).name.text == select(2, NS.item(13965)), 'more loot comes into the list')
press(1, 'Mainspec'); check(items[4].answers.Tester.resp == 1 and not vis(ProblemLootcouncilFrame), 'with the last answer the window of a raider closes')
from('Lead', 'ADD', 'adv', '18404'); check(vis(ProblemLootcouncilFrame) and vis(row(1)) and not vis(row(2)), 'and opens again for more loot')
from('Lead', 'COUNCIL', 'adv', 'Tester')
check(ProblemLootcouncilFrame.width == wide and ProblemLootcouncilFrame.height == high and vis(ProblemLootcouncilBoard) and not vis(ProblemLootcouncilLootList), 'a council member gets the answers of the raid, in the wide window')
MOCK.click('Answer on the loot'); check(vis(ProblemLootcouncilLootList) and not vis(ProblemLootcouncilBoard) and vis(row(1)) and vis(MOCK.find('Button', 'Council view')), 'and goes to the loot list to answer')
MOCK.click('Council view'); check(vis(ProblemLootcouncilBoard), 'and back')
MOCK.click('Answer on the loot'); press(1, 'Pass'); check(vis(ProblemLootcouncilBoard) and not vis(ProblemLootcouncilLootList), 'having answered on everything, a council member is back at the answers')
MOCK.click('Answer on the loot'); check(not vis(row(1)) and MOCK.findLike('FontString', 'You have answered on every item') ~= nil, 'and finds the loot list empty')
MOCK.click('Council view')
MOCK.click('Settings'); from('Lead', 'ADD', 'adv', '13967'); check(vis(ProblemLootcouncilSettings) and #NS.session.items == 6, 'more loot does not pull an open window off its tab')
from('Lead', 'END', 'adv'); check(vis(ProblemLootcouncilSettings), 'and the end of the session leaves that tab open')
from('Lead', 'START', 'adv2', '12587'); check(vis(ProblemLootcouncilLoot), 'a new session does take the window')
from('Lead', 'END', 'adv2'); check(not vis(ProblemLootcouncilFrame), 'and closes it when it ends')

-- in a raid, leading
MOCK.roster[1][2], MOCK.roster[2][2] = 0, 2
slash('council add dan'); slash('council add Cara'); slash('council remove cara')
check(ProblemLootcouncilDB.council.Dan and not ProblemLootcouncilDB.council.Cara, 'the saved council takes and drops names')
MOCK.sent = {}
local many = {}
for i = 1, 30 do many[i] = 'item:' .. (10000 + i) end
slash('start ' .. table.concat(many, ' '))
s = NS.session
check(s and #s.items == 30 and s.leader == 'Tester', 'thirty items in one session')
check(#MOCK.sent == 3 and MOCK.sent[1]:find('^START') and MOCK.sent[2]:find('^ADD') and MOCK.sent[3]:find('^COUNCIL.*Dan'), 'sent as start, the rest, and the council')
check(NS.isCouncil('Dan') and not NS.isCouncil('Bob'), 'the saved council is the council')
from('Bob', 'RESP', s.id, '30', '1', 'warrior/fury', 'WARRIOR', '', '')
for i = 1, 25 do from('Raider' .. i, 'RESP', s.id, '2', '2', 'warrior/arms', 'WARRIOR', '', '') end
check(MOCK.findLike('FontString', '^Items 1%-11 of 30') ~= nil, 'a long item list says how much is shown')
ProblemLootcouncilItem2.scripts.OnClick(ProblemLootcouncilItem2); check(MOCK.findLike('FontString', '^Showing 1%-13 of 25') ~= nil, 'a long list says how much is shown')
ProblemLootcouncilBoard.scripts.OnMouseWheel(ProblemLootcouncilBoard, -1); check(MOCK.findLike('FontString', '^Showing 2%-14 of 25') ~= nil, 'the wheel moves it')
NS.award(30, 'Bob')
check(s.items[30].winner == 'Bob' and #MOCK.said == 1 and MOCK.said[1]:find('^RAID_WARNING: Problem Lootcouncil: .* goes to Bob'), 'the leader announces the award as a raid warning')
slash('announce'); NS.award(2, 'Raider1'); check(#MOCK.said == 1, 'not when that is turned off')
from('Lead', 'START', 'x', '278488'); check(NS.session == s, 'a former leader cannot replace the session')
MOCK.roster[3][4] = true; from('Bob', 'START', 'ml', '278488'); check(NS.session.leader == 'Bob', 'the master looter can open one')
slash('end'); check(NS.session ~= nil and chatHas('Only the one who opened'), 'and it is theirs to end')
slash('show'); slash('help')

-- looting puts the items aside; nothing is sent until the leader says so
local corpse = { guid = 'Creature-1', { 20001, 4 }, { 20002, 3 }, { nil, 0 }, { 20003, 4 } }      -- epic, rare, coins, epic
function GetNumLootItems() return #corpse end
function GetLootSlotLink(i) return corpse[i][1] and ('|cffa335ee|Hitem:' .. corpse[i][1] .. ':0:0|h[Thing]|h|r') end
function GetLootSlotInfo(i) return 'icon', 'Thing', 1, nil, corpse[i][2], false end
function GetLootSourceInfo() return corpse.guid end
local function loot() MOCK.fire('LOOT_OPENED', false) end
check(ProblemLootcouncilDB.auto == 'epic', 'looting takes epics from the start')
loot(); check(NS.session.leader == 'Bob' and #NS.session.items == 1 and #NS.pending == 0, 'nothing while someone else leads a session')
from('Bob', 'END', 'ml'); check(NS.session == nil, 'that session ends')
MOCK.roster[2][2] = 0; loot(); check(NS.session == nil and #NS.pending == 0, 'a raider who loots puts nothing aside')
MOCK.roster[2][2] = 2; MOCK.sent = {}; loot()
check(NS.session == nil and #MOCK.sent == 0, 'the leader who loots opens no session and sends nothing')
check(#NS.pending == 2 and NS.pending[1] == 20001 and NS.pending[2] == 20003 and chatHas('2 items from the loot put aside'), 'the epics are put aside')
loot(); check(#NS.pending == 2, 'opening the same corpse again adds nothing')
corpse = { guid = 'Creature-2', { 20001, 4 }, { 20001, 4 } }
loot(); check(NS.session == nil and #NS.pending == 4, 'the next corpse adds to the list, two of the same item are two items')
slash('auto rare'); corpse = { guid = 'Creature-3', { 20002, 3 }, { 20004, 2 } }
loot(); check(#NS.pending == 5 and NS.pending[5] == 20002, 'rare items too when that is chosen')
slash('auto off'); corpse = { guid = 'Creature-4', { 20005, 5 } }
loot(); check(#NS.pending == 5, 'and nothing when it is off')
slash('auto nonsense'); check(ProblemLootcouncilDB.auto == 'off', 'an unknown choice changes nothing')
NS.startStaged(); s = NS.session
check(s and s.leader == 'Tester' and #s.items == 5 and #NS.pending == 0 and MOCK.sent[1]:find('^START'), 'Start session sends all of them at once')
slash('auto epic'); corpse = { guid = 'Creature-6', { 20007, 4 } }; MOCK.sent = {}
loot(); check(#s.items == 5 and #NS.pending == 1 and #MOCK.sent == 0, 'loot during the session waits on the list too')
NS.startStaged(); check(#s.items == 6 and s.items[6].id == 20007 and #NS.pending == 0 and MOCK.sent[1]:find('^ADD'), 'until the leader adds it to the session')
slash('end'); check(NS.session == nil, 'the leader ends it')
MOCK.party = true; corpse = { guid = 'Creature-7', { 20008, 4 } }
loot(); check(#NS.pending == 0, 'nothing in a party of five, also for its leader')
MOCK.party = nil
MOCK.roster = nil; corpse = { guid = 'Creature-5', { 20006, 4 } }
loot(); check(NS.session == nil and #NS.pending == 0, 'nothing when alone')

-- the note goes with the answer
slash('start item:278488 item:19325')
s = NS.session
local box
for _, f in ipairs(MOCK.frames) do if f.__kind == 'EditBox' and f.parent and f.parent.note == f then box = box or f end end
check(box ~= nil and box:GetText() == '', 'each item has an empty note box')
box:SetText('have ^two| pieces of the set already')
MOCK.click('Mainspec')
check(s.items[1].answers.Tester.note == 'have two pieces of the set already', 'the note is sent with the answer, without the characters a message cannot carry')
check(NS.candidates(1)[1].note == 'have two pieces of the set already' and MOCK.findLike('FontString', '^have two pieces') ~= nil, 'the council window shows it')
box:SetText(string.rep('x', 90)); MOCK.click('Offspec'); check(#s.items[1].answers.Tester.note == 60, 'a note is sixty characters at most')
slash('end'); slash('start item:278488 item:19325')
check(box:GetText() == '', 'a new session starts with empty notes')
slash('end')

-- the test session: the loot of one raid boss and a made-up raid
local raids, bossOf = {}, {}
for _, b in ipairs(NS.RAID_LOOT) do
  raids[b.raid] = true
  check(#b >= 2 and b.boss ~= '', b.boss .. ' has loot')
  for _, id in ipairs(b) do bossOf[id] = bossOf[id] or {}; bossOf[id][b.boss] = true end
end
check(#NS.RAID_LOOT == 20 and raids['The Barrow Deeps'] and raids['Hyjal Summit'] and raids["Onyxia's Lair"], 'twenty loot tables in three raids, got ' .. #NS.RAID_LOOT)
check(#NS.TEST_NAMES == #NS.GUIDES, 'a made-up raider for every guide')
local made = {}
for i, name in ipairs(NS.TEST_NAMES) do check(not made[name] and #name <= 12 and name ~= 'Tester', name .. ' is a name of its own'); made[name] = NS.GUIDES[i] end
MOCK.sent, MOCK.said = {}, {}
local answers, votes, kinds = 0, 0, {}
for round = 1, 40 do
  slash('test')
  s = NS.session
  check(s and s.leader == 'Tester' and #s.items >= 2 and #s.items <= 4, 'round ' .. round .. ': a session of two to four items')
  local boss
  for b in pairs(bossOf[s.items[1].id]) do
    local all = true
    for _, item in ipairs(s.items) do if not bossOf[item.id][b] then all = false end end
    if all then boss = b end
  end
  check(boss ~= nil, 'round ' .. round .. ': the items are the loot of one boss')
  local ids = {}
  for _, item in ipairs(s.items) do check(not ids[item.id], 'round ' .. round .. ': no item twice'); ids[item.id] = true end
  check(NS.isCouncil('Brakka') and NS.isCouncil('Oswin') and NS.isCouncil('Tester') and not NS.isCouncil('Leafa'), 'two of the made-up raiders are on the council')
  for idx, item in ipairs(s.items) do
    for name, a in pairs(item.answers) do
      answers = answers + 1; kinds[a.resp] = true
      local g = made[name]
      check(g and a.guide == g.key and a.class == g.class, name .. ' answers with the spec that is theirs')
      local tier = NS.rank(a.guide, item.id)
      if a.resp == 1 then check(tier and tier <= 2, name .. ' says Mainspec on what Wowhead calls best in slot or great') end
      if a.resp == 2 then check(tier == 3 or tier == 4, name .. ' says Minor upgrade on what Wowhead calls good or an option') end
      if a.resp == 3 then check(tier == nil or tier == 5, name .. ' says Offspec on what only another spec of the class is ranked for') end
    end
    for voter, candidate in pairs(item.votes) do
      votes = votes + 1
      check((voter == 'Brakka' or voter == 'Oswin') and item.answers[candidate] ~= nil, 'a made-up council member votes for someone who answered')
    end
  end
  check(vis(ProblemLootcouncilLoot) and vis(ProblemLootcouncilBoard), 'both windows open')
  slash('end')
end
check(answers > 200 and votes > 40 and kinds[1] and kinds[2] and kinds[3] and kinds[4], 'the made-up raid gives all four answers and votes, got ' .. answers .. ' answers and ' .. votes .. ' votes')
check(#MOCK.sent == 0 and #MOCK.said == 0 and chatHas('Test session: the loot of .* in '), 'nothing leaves the player, and the chat says whose loot it is')
slash('test'); MOCK.click('Mainspec'); check(NS.session.items[1].answers.Tester.resp == 1, 'the player answers among them')
local before = #ProblemLootcouncilDB.history
local winner = NS.candidates(1)[1].name
NS.award(1, winner)
check(NS.session.items[1].winner == winner and chatHas('goes to ' .. winner), 'and awards')
check(#ProblemLootcouncilDB.history == before and #MOCK.said == 0, 'a test award stays out of the history and out of chat')
slash('end'); slash('start item:278488'); NS.respond(1, 1); NS.award(1, 'Tester')
check(#ProblemLootcouncilDB.history == before + 1, 'the session after a test is kept as usual')
slash('end')

-- a test session in a group: the group takes part, next to the made-up raid
local function marked() for _, f in ipairs(MOCK.frames) do if f.__kind == 'FontString' and f.text:find('Test session') and vis(f) then return true end end; return false end
ProblemLootcouncilDB.announce = true
MOCK.roster = { { 'Tester', 2, 'WARRIOR' }, { 'Bob', 0, 'WARRIOR' }, { 'Cara', 0, 'WARRIOR' } }
MOCK.sent, MOCK.said = {}, {}
local kept = #ProblemLootcouncilDB.history
slash('test')
s = NS.session
check(s and s.test and not s.alone and s.leader == 'Tester' and #s.items >= 2 and marked(), 'the leader opens a test session for the group')
local fakes, made = 0, 0
for _, m in ipairs(MOCK.sent) do
  check(not m:find('^START') and not m:find('^ADD') and not m:find('^RESP') and not m:find('^VOTE'), 'no message of a live session carries a test: ' .. m:sub(1, 20))
  if m:find('^FAKES') then fakes = fakes + 1 end
end
check(MOCK.sent[1]:find('^TEST%^test%d+%^[%d,]+$') and fakes == #s.items, 'sent as a test, with the made-up answers item by item')
for _, item in ipairs(s.items) do for name in pairs(item.answers) do made = made + 1 end end
check(NS.isCouncil('Brakka') and NS.isCouncil('Oswin') and chatHas('Everyone in the group with the addon takes part'), 'with the made-up council, and the chat says who takes part')
from('Bob', 'RESP', s.id, '1', '1', 'warrior/arms', 'WARRIOR', '', '')
check(s.items[1].answers.Bob.resp == 1, 'a member of the group answers among the made-up raiders')
MOCK.fire('GROUP_ROSTER_UPDATE'); check(NS.session == s, 'a change of the group does not end a test of the group')
NS.award(1, 'Bob')
check(s.items[1].winner == 'Bob' and #ProblemLootcouncilDB.history == kept and #MOCK.said == 0, 'its awards are not kept and not said in chat')
corpse = { guid = 'Creature-10', { 20010, 4 } }
loot(); check(NS.session.test and #NS.pending == 1, 'loot during a test of the group is put aside')
NS.startStaged()
s = NS.session
check(s and not s.test and #s.items == 1 and next(s.items[1].answers) == nil and not NS.isCouncil('Brakka') and not marked(), 'and Start session opens a live session without any of the test')
slash('test'); check(NS.session == s and chatHas('End the open session first'), 'and a test waits until the live session is over')
slash('end')
-- as a member of the group
MOCK.roster = { { 'Lead', 2, 'PALADIN' }, { 'Tester', 0, 'WARRIOR' }, { 'Bob', 0, 'WARRIOR' } }
slash('test'); check(NS.session == nil and chatHas('In a group only the leader'), 'only the leader starts a test in a group')
from('Bob', 'TEST', 't0', '278488'); check(NS.session == nil, 'and a test from anyone else is ignored')
from('Lead', 'TEST', 't1', '278488,12587')
s = NS.session
check(s and s.test and not s.alone and s.leader == 'Lead' and #s.items == 2 and marked() and chatHas('Lead opened a test session'), 'a test of the leader arrives, marked as one')
check(NS.isCouncil('Brakka') and NS.isCouncil('Oswin') and NS.isCouncil('Lead') and not NS.isCouncil('Tester'), 'with its made-up council')
from('Bob', 'FAKES', 't1', '1', '1:10', ''); check(next(s.items[1].answers) == nil, 'made-up answers are only taken from the one who opened it')
from('Lead', 'FAKES', 't1', '1', '1:10,2:23,13:40,99:10,3:90', '1:2,13:2,5:1')
local fa = s.items[1].answers
check(fa.Brakka and fa.Brakka.resp == 1 and fa.Brakka.guide == 'warrior/arms' and fa.Brakka.class == 'WARRIOR' and fa.Brakka.note == '', 'a made-up raider answers with the spec that is theirs')
check(fa.Thunzel.resp == 2 and fa.Thunzel.note == 'only if no one else wants it' and fa.Oswin.resp == 4 and fa.Morwick == nil, 'notes come along, and what cannot be read is left out')
check(s.items[1].votes.Brakka == 'Thunzel' and s.items[1].votes.Oswin == 'Thunzel' and s.items[1].votes.Quillon == nil, 'the made-up council votes, and no one else of them')
MOCK.sent = {}; MOCK.click('Mainspec')
check(fa.Tester and fa.Tester.resp == 1 and MOCK.sent[1]:find('^RESP%^t1'), 'the player answers in it, to the group')
from('Lead', 'END', 't1'); check(NS.session == nil, 'the leader ends it')
from('Lead', 'START', 'live2', '278488'); from('Lead', 'FAKES', 'live2', '1', '1:10,2:23', '1:2')
check(next(NS.session.items[1].answers) == nil and next(NS.session.items[1].votes) == nil, 'made-up answers are never taken into a live session')
from('Lead', 'TEST', 't2', '12587'); check(NS.session.id == 'live2' and not NS.session.test, 'and a test never takes the place of a live session')
from('Lead', 'END', 'live2')
MOCK.roster = nil; MOCK.sent, MOCK.said = {}, {}; ProblemLootcouncilDB.announce = false

-- a server that does not send the player's own messages back
MOCK.noEcho = true
MOCK.roster = { { 'Tester', 2, 'WARRIOR' }, { 'Bob', 0, 'WARRIOR' } }
MOCK.sent = {}
slash('test')
check(NS.session and NS.session.test and #NS.session.items >= 2 and vis(ProblemLootcouncilFrame) and #MOCK.sent >= 2, 'a test in a group opens without the game echoing it')
made = 0; for _ in pairs(NS.session.items[1].answers) do made = made + 1 end
check(made > 0, 'with its made-up answers')
slash('end'); check(NS.session == nil, 'and ends')
slash('start item:278488'); check(NS.session and not NS.session.test and #NS.session.items == 1, 'and so does a live session')
NS.respond(1, 1); check(NS.session.items[1].answers.Tester.resp == 1, 'with the answer of the player')
slash('end')
MOCK.noEcho = nil; MOCK.roster = nil; MOCK.sent, MOCK.said = {}, {}

-- nothing of a test session reaches a live one
ProblemLootcouncilDB.announce = true
MOCK.sent, MOCK.said = {}, {}
local function mark() for _, f in ipairs(MOCK.frames) do if f.__kind == 'FontString' and f.text:find('Test session') and vis(f) then return true end end; return false end
slash('start item:278488'); check(not mark(), 'a session of your own is not marked as a test')
slash('end'); slash('test'); check(NS.session.test == true and mark(), 'a test session is marked as one')
MOCK.roster = { { 'Tester', 2, 'WARRIOR' }, { 'Bob', 0, 'WARRIOR' } }
MOCK.fire('GROUP_ROSTER_UPDATE')
check(NS.session == nil and chatHas('The test session ended') and not vis(ProblemLootcouncilFrame), 'joining a group ends the test session')
check(#MOCK.sent == 0 and #MOCK.said == 0, 'without a word to the group')
MOCK.fire('GROUP_ROSTER_UPDATE'); check(NS.session == nil, 'and nothing more happens on the next change of the group')
-- should the game not have told the addon about the group yet
MOCK.roster = nil; slash('test'); s = NS.session
MOCK.roster = { { 'Tester', 2, 'WARRIOR' }, { 'Bob', 0, 'WARRIOR' } }
MOCK.click('Mainspec'); NS.vote(1, 'Brakka'); NS.award(1, NS.candidates(1)[1].name)
check(s.items[1].winner ~= nil and #MOCK.sent == 0 and #MOCK.said == 0, 'a test session sends and says nothing even then')
corpse = { guid = 'Creature-9', { 20009, 4 } }
loot(); NS.startStaged()
s = NS.session
check(s and not s.test and #s.items == 1 and s.items[1].id == 20009 and next(s.items[1].answers) == nil, 'loot put aside opens a session of its own, without the made-up answers')
check(#MOCK.sent >= 1 and MOCK.sent[1]:find('^START') and not NS.isCouncil('Brakka') and not mark(), 'which goes to the group, with the real council only')
slash('end'); MOCK.roster = nil; slash('test'); MOCK.roster = { { 'Tester', 2, 'WARRIOR' }, { 'Bob', 0, 'WARRIOR' } }
MOCK.sent = {}; slash('start item:278488'); check(not NS.session.test and #NS.session.items == 1 and MOCK.sent[1]:find('^START'), 'and so does a session opened by hand')
slash('end'); MOCK.roster = nil; slash('test'); MOCK.roster = { { 'Lead', 2, 'PALADIN' }, { 'Tester', 0, 'WARRIOR' } }
from('Lead', 'START', 'live', '278488'); check(NS.session.id == 'live' and not NS.session.test and next(NS.session.items[1].answers) == nil and not NS.isCouncil('Oswin'), 'a session of the leader replaces a test session whole')
from('Lead', 'END', 'live')
MOCK.roster = nil; MOCK.sent, MOCK.said = {}, {}; ProblemLootcouncilDB.announce = false; slash('auto epic')

-- the settings window
slash('test')
ProblemLootcouncilFrame:Hide(); mini.scripts.OnClick(mini, 'LeftButton'); check(vis(ProblemLootcouncilLoot) and vis(ProblemLootcouncilBoard), 'a click on the minimap button opens the session again')
slash('end')
slash('settings')
check(vis(ProblemLootcouncilSettings), 'the command opens it')
check(MOCK.find('Button', 'Loot goes on the list: epic and better') ~= nil, 'it shows the loot choice')
MOCK.click('Loot goes on the list: epic and better'); check(ProblemLootcouncilDB.auto == 'off' and MOCK.find('Button', 'Loot goes on the list: never'), 'a click moves to the next choice')
MOCK.click('Loot goes on the list: never'); MOCK.click('Loot goes on the list: rare and better'); check(ProblemLootcouncilDB.auto == 'epic', 'and round again')
slash('auto rare'); check(MOCK.find('Button', 'Loot goes on the list: rare and better') ~= nil, 'the command and the window agree')
check(ProblemLootcouncilSettingsAnnounce:GetChecked() == false and ProblemLootcouncilSettingsTooltip:GetChecked() == true, 'the tick boxes show what is saved')
ProblemLootcouncilSettingsAnnounce:SetChecked(true); ProblemLootcouncilSettingsAnnounce.scripts.OnClick(ProblemLootcouncilSettingsAnnounce)
check(ProblemLootcouncilDB.announce == true, 'a tick turns chat announcements on')
ProblemLootcouncilSettingsTooltip:SetChecked(false); ProblemLootcouncilSettingsTooltip.scripts.OnClick(ProblemLootcouncilSettingsTooltip)
lines = {}; NS.tooltipLines(tip, 278488); check(ProblemLootcouncilDB.tooltip == false and #lines == 0, 'and the tooltip lines off')
MOCK.click('Ranks from: Arms'); check(NS.myGuide() == 'warrior/fury' and MOCK.find('Button', 'Ranks from: Fury'), 'the spec is chosen here too')
check(MOCK.findLike('FontString', '^The session leader, Dan$') ~= nil, 'the council is listed')
ProblemLootcouncilSettingsName:SetText(' eva '); MOCK.click('Add')
check(ProblemLootcouncilDB.council.Eva and ProblemLootcouncilSettingsName:GetText() == '' and MOCK.findLike('FontString', '^The session leader, Dan, Eva$'), 'a name is added')
ProblemLootcouncilSettingsName:SetText('dan'); MOCK.click('Remove'); ProblemLootcouncilSettingsName:SetText('Eva'); MOCK.click('Remove')
check(next(ProblemLootcouncilDB.council) == nil and MOCK.findLike('FontString', '^The session leader only$'), 'and removed')
MOCK.click('Add'); check(next(ProblemLootcouncilDB.council) == nil, 'an empty name adds nobody')
slash('settings'); check(not vis(ProblemLootcouncilSettings), 'the command closes it again')

-- the export
MOCK.known = { [ProblemLootcouncilDB.history[1].item] = true }
ProblemLootcouncilDB.history[#ProblemLootcouncilDB.history + 1] = { t = 0, item = 5, to = 'Zed' }      -- awarded without an answer
local text = NS.exportText()
local rows = {}
for line in (text .. '\n'):gmatch('(.-)\n') do rows[#rows + 1] = line end
check(#rows == #ProblemLootcouncilDB.history + 1 and #ProblemLootcouncilDB.history >= 4, 'a heading and one line for each award, got ' .. #rows)
check(rows[1] == 'Date\tTime\tItem id\tItem\tWinner\tAnswer\tSpec\tWowhead rank\tHanded out', 'the heading names the columns')
for i, line in ipairs(rows) do local _, tabs = line:gsub('\t', ''); check(tabs == 8, 'line ' .. i .. ' has nine columns') end
check(rows[2]:find('^%d%d%d%d%-%d%d%-%d%d\t%d%d:%d%d\t' .. ProblemLootcouncilDB.history[1].item .. '\tItem' .. ProblemLootcouncilDB.history[1].item .. '\tTester\tOffspec\tArms Warrior\tBiS\t%d%d%d%d%-%d%d%-%d%d %d%d:%d%d$'), 'an award with its item, winner, answer, spec and rank: ' .. rows[2])
check(rows[3]:find('\t\tCara\tMainspec\tFury Warrior\tGreat\t$'), 'an item the game has not loaded has an empty name: ' .. rows[3])
check(rows[#rows]:find('\tZed\t\t\t\t$'), 'an award to someone who did not answer has empty columns')
slash('export')
check(vis(ProblemLootcouncilExport) and ProblemLootcouncilExportBox:GetText() == text, 'the command opens the window with the text')
check(MOCK.findLike('FontString', '^' .. #ProblemLootcouncilDB.history .. ' awards%. Press Ctrl%+C') ~= nil, 'and says how many awards and how to copy')
ProblemLootcouncilExportBox.scripts.OnEscapePressed(ProblemLootcouncilExportBox); check(not vis(ProblemLootcouncilExport) and vis(ProblemLootcouncilHistory), 'Escape goes back to the list')
slash('settings'); slash('export'); check(vis(ProblemLootcouncilExport) and not vis(ProblemLootcouncilSettings), 'the command leaves another tab for it')
ProblemLootcouncilDB.history = {}; slash('export')
check(ProblemLootcouncilExportBox:GetText() == rows[1] and MOCK.findLike('FontString', '^Nothing has been awarded yet') ~= nil, 'an empty history is only the heading')

-- what each candidate got before
ProblemLootcouncilDB.history = { { t = 1, item = 1, to = 'Bob', resp = 1 }, { t = 2, item = 2, to = 'Bob', resp = 1 }, { t = 3, item = 3, to = 'Bob', resp = 3 },
  { t = 4, item = 4, to = 'Cara', resp = 2 }, { t = 5, item = 5, to = 'Zed' } }
local got = NS.lootCounts()
check(got.Bob.main == 2 and got.Bob.all == 3 and got.Cara.main == 0 and got.Cara.all == 1 and got.Zed.all == 1 and got.Tester == nil, 'awards are counted per player, Mainspec apart')
slash('start item:278488')
s = NS.session
MOCK.fire('CHAT_MSG_ADDON', 'ProblemLC', table.concat({ 'RESP', s.id, '1', '1', 'warrior/arms', 'WARRIOR', '', '' }, '^'), 'RAID', 'Bob')
NS.respond(1, 1)
list = NS.candidates(1)
check(list[1].name == 'Bob' and list[1].gotMain == 2 and list[1].gotAll == 3, 'a candidate carries what they got before')
check(list[2].name == 'Tester' and list[2].gotMain == 0 and list[2].gotAll == 0, 'and nothing for someone new')
check(MOCK.findLike('FontString', '^2 / 3$') ~= nil and MOCK.findLike('FontString', '^0 / 0$') ~= nil and MOCK.findLike('FontString', '^Got: main / all$') ~= nil, 'the council window shows it in a column')
NS.award(1, 'Tester'); check(NS.lootCounts().Tester.main == 1, 'an award counts from then on')
slash('end')

-- the history window
MOCK.known = { [2] = true }
slash('history')
local past = NS.historyList()
check(#past == 6 and past[1].to == 'Tester' and past[6].item == 1, 'every award, the newest first')
check(MOCK.findLike('FontString', '^6 awards$') ~= nil and MOCK.findLike('FontString', '^no answer$') ~= nil, 'the window counts them and shows an award without an answer')
check(#NS.historyList('  BO ') == 3 and #NS.historyList('item2') == 1 and #NS.historyList('nobody') == 0, 'the search takes a winner or an item name, in any case')
local search = ProblemLootcouncilHistorySearch
search:SetText('bob'); search.scripts.OnTextChanged(search)
check(MOCK.findLike('FontString', '^3 of 6 awards$') ~= nil, 'typing in the search box narrows the list')
search:SetText(''); search.scripts.OnTextChanged(search)
for i = 1, 30 do ProblemLootcouncilDB.history[#ProblemLootcouncilDB.history + 1] = { t = 100 + i, item = 278488, to = 'Raider' .. i, resp = 2, guide = 'warrior/arms', rank = 'BiS' } end
slash('history'); slash('history')
check(MOCK.findLike('FontString', '^Showing 1%-18 of 36') ~= nil, 'a long history says how much is shown')
ProblemLootcouncilHistory.scripts.OnMouseWheel(ProblemLootcouncilHistory, -1); check(MOCK.findLike('FontString', '^Showing 2%-19 of 36') ~= nil, 'the wheel moves it')
MOCK.click('Export as text'); check(vis(ProblemLootcouncilExport) and MOCK.find('Button', 'Back to the list') ~= nil, 'the history tab shows the export in place of the list')
MOCK.click('Back to the list'); check(not vis(ProblemLootcouncilExport) and vis(ProblemLootcouncilHistory), 'and the list again')
MOCK.click('Settings'); check(vis(ProblemLootcouncilSettings) and not vis(ProblemLootcouncilHistory), 'a tab replaces what the window shows')
MOCK.click('History'); check(vis(ProblemLootcouncilHistory) and not vis(ProblemLootcouncilSettings), 'and back')
MOCK.click('Session'); check(vis(ProblemLootcouncilLoot) and not vis(ProblemLootcouncilHistory), 'the session tab too')
local windows = 0
for _, f in ipairs(MOCK.frames) do if f.parent == UIParent and f.__name and f.__name:find('^ProblemLootcouncil') then windows = windows + 1 end end
check(windows == 1, 'the addon has one window, got ' .. windows)
local escape = false
for _, name in ipairs(UISpecialFrames) do if name == 'ProblemLootcouncilFrame' then escape = true end end
check(escape, 'Escape closes the window')

-- the tooltip names who got the item before
ProblemLootcouncilDB.tooltip = true
lines = {}; NS.tooltipLines(tip, 3)
check(#lines == 1 and lines[1]:find('^Awarded to: Bob %(%d%d%d%d%-%d%d%-%d%d%)$'), 'the tooltip of an item names who was awarded it: ' .. tostring(lines[1]))
lines = {}; NS.tooltipLines(tip, 278488)
check(#lines == 6 and lines[6]:find('^Awarded to: Raider30 %(.-%), Raider29 %(.-%), Raider28 %(.-%), Raider27 %(.-%), Raider26 %(.-%) and 26 more$'), 'the latest five and how many more: ' .. tostring(lines[6]))
lines = {}; NS.tooltipLines(tip, 999); check(#lines == 0, 'nothing on an item nobody got and no guide lists')
ProblemLootcouncilDB.tooltip = false; lines = {}; NS.tooltipLines(tip, 3); check(#lines == 0, 'and nothing with the tooltip lines turned off')

-- the council is ticked from the members of the group
ProblemLootcouncilDB.council = { Zed = true }
local function tickOf(name) for i = 1, 40 do local c = _G['ProblemLootcouncilCouncilTick' .. i]; if c:IsShown() and c.who == name then return c end end end
local function ticks() local k = 0; for i = 1, 40 do if _G['ProblemLootcouncilCouncilTick' .. i]:IsShown() then k = k + 1 end end; return k end
MOCK.roster = nil; MOCK.click('Settings')
check(ticks() == 0 and MOCK.findLike('FontString', '^You are not in a group') ~= nil and ProblemLootcouncilFrame.width == 1240, 'alone there is no one to tick')
MOCK.roster = { { 'Lead', 2, 'PALADIN' }, { 'Tester', 1, 'WARRIOR' }, { 'Cara-Mock', 0, 'WARRIOR' }, { 'Bob', 0, 'WARRIOR' }, { 'Dan', 0, 'MAGE' } }
MOCK.fire('GROUP_ROSTER_UPDATE')
check(ticks() == 5 and ProblemLootcouncilFrame.width == 1240, 'in a raid every member has a tick box')
local first = ProblemLootcouncilCouncilTick1
check(first.who == 'Tester' and first:GetChecked() == true and not first:IsEnabled(), 'the player comes first, ticked for good')
check(ProblemLootcouncilCouncilTick2.who == 'Bob' and ProblemLootcouncilCouncilTick3.who == 'Cara' and ProblemLootcouncilCouncilTick5.who == 'Lead', 'the others by name, without their realm')
check(tickOf('Bob'):GetChecked() == false and tickOf('Bob'):IsEnabled(), 'someone not on the council is not ticked')
check(MOCK.findLike('FontString', '^On the council but not in the group: Zed$') ~= nil, 'a council member who is not here is named apart')
local bob = tickOf('Bob'); bob:SetChecked(true); bob.scripts.OnClick(bob)
check(ProblemLootcouncilDB.council.Bob == true and MOCK.findLike('FontString', '^The session leader, Bob, Zed$') ~= nil, 'a tick puts a member on the saved council')
ProblemLootcouncilSettingsName:SetText('dan'); MOCK.click('Add'); check(tickOf('Dan'):GetChecked() == true, 'a name added by hand is ticked in the list')
bob:SetChecked(false); bob.scripts.OnClick(bob); check(ProblemLootcouncilDB.council.Bob == nil and ProblemLootcouncilDB.council.Dan == true, 'and a tick taken away takes the member off it')
MOCK.roster[2][2], MOCK.roster[1][2] = 2, 0
MOCK.sent = {}; slash('start item:278488')
check(NS.isCouncil('Dan') and NS.isCouncil('Zed') and not NS.isCouncil('Bob') and not NS.isCouncil('Cara'), 'the next session has the ticked council')
tickOf('Cara'):SetChecked(true); tickOf('Cara').scripts.OnClick(tickOf('Cara'))
check(ProblemLootcouncilDB.council.Cara == true and not NS.isCouncil('Cara'), 'a tick during a session waits for the next one')
slash('end')
MOCK.click('Settings')
local height = ProblemLootcouncilFrame.height
for i = 6, 40 do MOCK.roster[i] = { 'Raider' .. i, 0, 'WARRIOR' } end
MOCK.click('Settings'); MOCK.fire('GROUP_ROSTER_UPDATE')
check(ticks() == 40 and ProblemLootcouncilFrame.height == height, 'a full raid is four columns of ten, in a window of the same size')
for _, key in ipairs({ 'History', 'Settings', 'Session' }) do
  MOCK.click(key); check(ProblemLootcouncilFrame.width == 1240 and ProblemLootcouncilFrame.height == 580, 'the ' .. key .. ' tab does not change the size of the window')
end
MOCK.roster = nil; MOCK.fire('GROUP_ROSTER_UPDATE'); check(ticks() == 0, 'and the list empties when the group is gone')

-- other names for the answers
MOCK.roster = nil; MOCK.sent = {}
check(next(ProblemLootcouncilDB.answers) == nil and NS.answerName(1) == 'Mainspec' and NS.answerName(4) == 'Pass', 'the answers have their own names to begin with')
MOCK.click('Settings')
ProblemLootcouncilAnswerName1:SetText('BiS'); ProblemLootcouncilAnswerName1.scripts.OnTextChanged(ProblemLootcouncilAnswerName1)
ProblemLootcouncilAnswerName3:SetText('  Off^spec|, a name far too long  '); ProblemLootcouncilAnswerName3.scripts.OnTextChanged(ProblemLootcouncilAnswerName3)
check(ProblemLootcouncilDB.answers[1] == 'BiS' and ProblemLootcouncilDB.answers[3] == 'Offspec a name f' and NS.answerName(1) == 'BiS' and NS.answerName(2) == 'Minor upgrade', 'a name typed in the settings is kept, cleaned and cut')
slash('start item:278488')
MOCK.click('BiS')
check(NS.session.items[1].answers.Tester.resp == 1 and MOCK.findLike('FontString', '^Your answer: .*BiS|r$') ~= nil, 'the button carries the name and answers as before')
slash('end')
MOCK.roster = { { 'Tester', 2, 'WARRIOR' }, { 'Bob', 0, 'WARRIOR' } }
MOCK.sent = {}; slash('start item:278488')
local sentNames; for _, m in ipairs(MOCK.sent) do if m:find('^NAMES') then sentNames = m end end
check(sentNames and sentNames:find('%^4%^BiS%^%^Offspec a name f%^$'), 'the names go out with the session')
slash('end')
MOCK.roster = { { 'Lead', 2, 'PALADIN' }, { 'Tester', 0, 'WARRIOR' } }
from('Lead', 'START', 'nm', '278488')
check(NS.answerName(1) == 'Mainspec', 'in the session of another the names are theirs, not the own ones')
from('Tester', 'NAMES', 'nm', '4', 'X', '', '', ''); check(NS.answerName(1) == 'Mainspec', 'only the leader names the answers')
from('Lead', 'NAMES', 'nm', '4', 'Need', '', 'Greed', '')
check(NS.answerName(1) == 'Need' and NS.answerName(2) == 'Minor upgrade' and NS.answerName(3) == 'Greed' and MOCK.find('Button', 'Need') ~= nil, 'and the names of the leader are on the buttons')
from('Lead', 'END', 'nm'); check(NS.answerName(1) == 'BiS', 'after it the own names are back')
MOCK.click('Settings'); ProblemLootcouncilAnswerName1:SetText(''); ProblemLootcouncilAnswerName1.scripts.OnTextChanged(ProblemLootcouncilAnswerName1)
check(ProblemLootcouncilDB.answers[1] == nil and NS.answerName(1) == 'Mainspec', 'an emptied name gives the first one back')
ProblemLootcouncilDB.answers = {}; MOCK.roster = nil

-- the council sees what is best in the slot for each candidate
do
  local ids, this = NS.bestInSlot('warrior/arms', 278488)
  check(ids and ids[1] == 278488 and this == true, 'the helm is the best head of an arms warrior')
  check(NS.bestInSlot('warrior/arms', 1) == nil, 'an item the guide does not list has no slot')
  local other
  for id, slot in pairs(NS.SLOT_OF['warrior/arms']) do
    local best, same = NS.bestInSlot('warrior/arms', id)
    if not same and #best == 1 then other = { id, best[1] }; break end
  end
  check(other ~= nil, 'the guide lists items that are not the best of their slot')
  MOCK.roster = { { 'Tester', 2, 'WARRIOR' }, { 'Bob', 0, 'WARRIOR' } }
  slash('start item:278488 item:' .. other[1])
  from('Bob', 'RESP', NS.session.id, '1', '1', 'warrior/arms', 'WARRIOR', '', '')
  from('Bob', 'RESP', NS.session.id, '2', '1', 'warrior/arms', 'WARRIOR', '', '')
  check(MOCK.findLike('FontString', '^BiS in slot$') ~= nil and MOCK.findLike('FontString', 'This item') ~= nil, 'the best item itself is marked as this item')
  ProblemLootcouncilItem2.scripts.OnClick(ProblemLootcouncilItem2)
  local _, link = NS.item(other[2])
  local found = false
  for _, f in ipairs(MOCK.frames) do if f.__kind == 'FontString' and vis(f) and f.text == link then found = true end end
  check(found and not vis(MOCK.findLike('FontString', 'This item')), 'for another item the row names the best one of that slot')
  slash('end'); MOCK.roster = nil
end

-- more and fewer answer buttons
local function shownAnswers() local k = 0; for n = 1, 6 do if _G['ProblemLootcouncilAnswerName' .. n]:IsShown() then k = k + 1 end end; return k end
MOCK.click('Settings'); check(shownAnswers() == 4 and NS.answerCount() == 4, 'there are four answers to begin with')
MOCK.click('Add a button')
check(ProblemLootcouncilDB.answerCount == 5 and shownAnswers() == 5 and NS.answerName(4) == 'Option 4' and NS.answerName(5) == 'Pass', 'a button more: the pass stays last')
ProblemLootcouncilAnswerName4:SetText('PvP'); ProblemLootcouncilAnswerName4.scripts.OnTextChanged(ProblemLootcouncilAnswerName4)
MOCK.click('Add a button'); MOCK.click('Add a button')
check(ProblemLootcouncilDB.answerCount == 6 and not MOCK.find('Button', 'Add a button'):IsEnabled(), 'six at the most')
local function drop(n) local b = _G['ProblemLootcouncilAnswerName' .. n].remove; b.scripts.OnClick(b) end
drop(6)
MOCK.roster = { { 'Tester', 2, 'WARRIOR' }, { 'Bob', 0, 'WARRIOR' } }
MOCK.sent = {}; slash('start item:278488')
sentNames = nil; for _, m in ipairs(MOCK.sent) do if m:find('^NAMES') then sentNames = m end end
check(sentNames and sentNames:find('%^5%^%^%^%^PvP%^Option 5$') and NS.session.count == 5, 'the session carries how many there are')
local function answerButtons() local k = 0; for _, f in ipairs(MOCK.frames) do if f.__kind == 'Button' and vis(f) and f:IsShown() and f.width == 104 and f.height == 22 then k = k + 1 end end; return k end
check(answerButtons() == 5 and MOCK.find('Button', 'PvP') ~= nil, 'and shows that many buttons: ' .. answerButtons())
from('Bob', 'RESP', NS.session.id, '1', '5', 'warrior/arms', 'WARRIOR', '', ''); check(NS.session.items[1].answers.Bob.resp == 5, 'the fifth answer is taken')
from('Bob', 'RESP', NS.session.id, '1', '6', 'warrior/arms', 'WARRIOR', '', ''); check(NS.session.items[1].answers.Bob.resp == 5, 'a sixth is not')
from('Bob', 'RESP', NS.session.id, '1', '4', 'warrior/arms', 'WARRIOR', '', '')
ProblemLootcouncilDB.answerCount = 2
check(NS.answerCount() == 5 and NS.answerName(4) == 'PvP', 'a change in the settings waits for the next session')
ProblemLootcouncilDB.answerCount = 5
kept = #ProblemLootcouncilDB.history
NS.award(1, 'Bob')
check(#ProblemLootcouncilDB.history == kept + 1 and ProblemLootcouncilDB.history[kept + 1].as == 'PvP', 'the history keeps the name the answer had')
slash('end')
MOCK.click('Settings'); drop(2)
check(ProblemLootcouncilDB.answerCount == 4 and NS.answerName(1) == 'Mainspec' and NS.answerName(2) == 'Offspec' and NS.answerName(3) == 'PvP' and NS.answerName(4) == 'Option 5', 'any button can be taken away: those after it move up with their names')
check(ProblemLootcouncilAnswerName2:GetText() == 'Offspec' and ProblemLootcouncilAnswerName3:GetText() == 'PvP' and ProblemLootcouncilAnswerName4:GetText() == 'Option 5' and shownAnswers() == 4, 'and the settings show them so')
drop(4); check(ProblemLootcouncilDB.answerCount == 3 and NS.answerName(3) == 'PvP', 'the last one too: the one before it is then the last')
drop(1); drop(1); drop(1)
check(ProblemLootcouncilDB.answerCount == 2 and NS.answerName(1) == 'Offspec' and NS.answerName(2) == 'PvP' and not ProblemLootcouncilAnswerName1.remove:IsEnabled(), 'two at the least')
MOCK.click('History'); check(NS.exportText():find('\tPvP\t') ~= nil, 'and the history still reads the old name')
table.remove(ProblemLootcouncilDB.history)
MOCK.roster = nil
for _ = 1, 3 do
  slash('test'); s = NS.session
  local ok = s.count == 2
  for _, item in ipairs(s.items) do for _, a in pairs(item.answers) do if a.resp > 2 then ok = false end end end
  check(ok, 'a test session answers with the buttons there are')
  slash('end')
end
ProblemLootcouncilDB.answerCount = nil; ProblemLootcouncilDB.answers = {}
MOCK.from = nil

-- who leads: in a party, in a raid, as master looter, and when the roster of the game answers oddly
MOCK.party = true
MOCK.roster = { { 'Tester', 2, 'WARRIOR' }, { 'Bob', 0, 'WARRIOR' }, { 'Cara', 0, 'WARRIOR' } }
check(NS.isLeader('Tester') and not NS.isLeader('Bob') and not NS.isLeader('Nobody'), 'the leader of a party leads')
slash('test'); check(NS.session and NS.session.test and not NS.session.alone, 'and starts a test session in it')
slash('end')
MOCK.roster = { { 'Bob', 2, 'WARRIOR' }, { 'Tester', 0, 'WARRIOR' }, { 'Cara', 0, 'WARRIOR' } }
check(not NS.isLeader('Tester') and NS.isLeader('Bob') and not NS.isLeader('Cara'), 'another leader of the party is known by name')
MOCK.loot = { 'master', 0 }; check(NS.isLeader('Tester') and NS.isLeader('Bob'), 'the master looter of a party may run a session too')
MOCK.loot = { 'master', 2 }; check(NS.isLeader('Cara') and not NS.isLeader('Tester'), 'whoever that is')
MOCK.loot = { 2, 0 }; check(NS.isLeader('Tester'), 'also when the game names the loot method by number')
MOCK.loot = { 'group', 0 }; check(not NS.isLeader('Tester'), 'group loot has no master looter')
local members = NS.groupMembers()
check(#members == 3 and members[1].name == 'Tester' and members[2].name == 'Bob' and members[3].name == 'Cara', 'the members of a party are listed')
MOCK.party, MOCK.loot = nil, nil
-- a raid whose roster gives the names in another form than the player's own
MOCK.roster = { { 'Tester-Other-Realm', 0, 'WARRIOR' }, { 'Bob', 0, 'WARRIOR' } }
MOCK.roster[1][2] = 2; MOCK.noLeaderUnit = true
check(NS.isLeader('Tester'), 'the raid leader leads by the rank in the roster')
MOCK.roster[1][2] = 0; check(not NS.isLeader('Tester'), 'and not without it')
MOCK.loot = { 'master', nil, 1 }; check(NS.isLeader('Tester') and not NS.isLeader('Bob'), 'the master looter of a raid by the loot method')
MOCK.loot = nil; MOCK.roster[1][4] = true; check(NS.isLeader('Tester'), 'and by the roster')
MOCK.noLeaderUnit, MOCK.roster = nil, nil

-- who has the addon, and which version
MOCK.roster = { { 'Tester', 2, 'WARRIOR' }, { 'Bob', 0, 'WARRIOR' }, { 'Cara', 0, 'WARRIOR' } }
NS.versionAsked, NS.versions = nil, {}
MOCK.sent = {}
from('Bob', 'VERQ')
check(MOCK.sent[1] == 'VER^' .. NS.VERSION and NS.VERSION == '0.4.5', 'asked for its version, the addon answers')
NS.versions = {}
if ProblemLootcouncilFrame:IsShown() then ProblemLootcouncilFrame:Hide() end
slash('settings')
local function memberLabel(name) for i = 1, 40 do local c = _G['ProblemLootcouncilCouncilTick' .. i]; if c:IsShown() and c.who == name then return c.label.text end end end
check(not memberLabel('Bob'):find('no answer') and MOCK.findLike('FontString', '^Shows the version of everyone') ~= nil, 'before anyone is asked the list says nothing of versions')
MOCK.sent = {}; MOCK.click('Check who has the addon')
local asked = false; for _, m in ipairs(MOCK.sent) do if m == 'VERQ' then asked = true end end
check(asked and NS.versions.Tester == '0.4.5' and memberLabel('Tester'):find('0%.4%.5'), 'the button asks the group, and the player has an answer at once')
check(memberLabel('Bob'):find('no answer') and memberLabel('Cara'):find('no answer'), 'whoever has not answered is marked so')
from('Bob', 'VER', '0.3.3^x'); from('Cara', 'VER', 'a|cff00ff00b very long version text')
check(memberLabel('Bob'):find('0%.3%.3') and not memberLabel('Bob'):find('no answer') and NS.versions.Cara == 'acff00ff00bv', 'an answer shows the version, cleaned and cut')
MOCK.sent = {}; MOCK.click('Check who has the addon'); check(#MOCK.sent == 0 and NS.versions.Bob == '0.3.3', 'asking again at once does nothing')
NS.versionAsked = 0; MOCK.sent = {}; MOCK.click('History'); MOCK.click('Settings')
asked = false; for _, m in ipairs(MOCK.sent) do if m == 'VERQ' then asked = true end end
check(asked and NS.versions.Bob == nil, 'opening the settings tab in a group asks anew')
MOCK.roster = nil; NS.versionAsked, NS.versions = nil, {}
MOCK.click('History'); MOCK.sent = {}; MOCK.click('Settings'); check(#MOCK.sent == 0 and not vis(MOCK.find('Button', 'Check who has the addon')), 'alone there is no one to ask')

-- items the class cannot use are passed on without asking
MOCK.kind = { [90001] = { 4, 4 }, [90002] = { 4, 2 }, [90003] = { 2, 1 }, [90004] = { 2, 10 }, [90005] = { 4, 6 }, [90006] = { 4, 8 }, [90007] = { 4, 1 }, [90008] = { 2, 6 }, [90009] = { 2, 0 }, [90010] = { 2, 14 }, [278488] = { 4, 4 } }
local function cannot(class, id) MOCK.class = class; return NS.cannotUse(id) end
check(cannot('DRUID', 90001) and cannot('DRUID', 90003) and cannot('DRUID', 90005) and not cannot('DRUID', 90002) and not cannot('DRUID', 90004) and not cannot('DRUID', 90006) and not cannot('DRUID', 90007), 'a druid cannot use plate, an axe or a shield, and can use leather, a staff, an idol and cloth')
check(not cannot('DRUID', 90008) and not cannot('ROGUE', 90009) and not cannot('MAGE', 90010), 'what Forever may have opened to a class, and kinds that are not judged, are left alone')
check(not cannot('WARRIOR', 90001) and not cannot('WARRIOR', 90003) and cannot('WARRIOR', 90006) and cannot('MAGE', 90002) and cannot('PRIEST', 90003) and cannot('HUNTER', 90001), 'each class by its own armor and weapons')
check(cannot('MAGE', 278488) and not cannot('WARRIOR', 278488), 'the helm is plate')
MOCK.class = 'DRUID'
local listed; for id in pairs(NS.BIS['druid/balance']) do listed = id; break end
MOCK.kind[listed] = { 4, 4 }; check(not NS.cannotUse(listed), 'an item a Wowhead guide of the class lists is never passed on')
MOCK.roster = { { 'Lead', 2, 'PALADIN' }, { 'Tester', 0, 'DRUID' } }
MOCK.sent = {}
from('Lead', 'START', 'ap', '90001,90002,90003')
s = NS.session
check(s.items[1].answers.Tester and s.items[1].answers.Tester.resp == 4 and s.items[1].answers.Tester.note == 'auto: cannot use' and s.items[3].answers.Tester.resp == 4 and s.items[2].answers.Tester == nil, 'a druid passes on the plate and the axe by itself, and is asked about the leather')
local passes = 0; for _, m in ipairs(MOCK.sent) do if m:find('^RESP%^ap%^%d%^4%^') then passes = passes + 1 end end
check(passes == 2 and vis(ProblemLootcouncilLootRow1) and not vis(ProblemLootcouncilLootRow2) and ProblemLootcouncilLootRow1.state.text == 'Item 2 of 3', 'the passes go to the group, and the list holds what is left')
from('Lead', 'ADD', 'ap', '90005,90004'); check(s.items[4].answers.Tester.resp == 4 and s.items[5].answers.Tester == nil, 'more loot is judged the same way')
from('Lead', 'END', 'ap')
-- the answer buttons of the session are known a moment after its items: the pass waits for them
local timers = {}
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
from('Lead', 'START', 'ap3', '90001'); from('Lead', 'NAMES', 'ap3', '6', '', '', '', '', '', '')
check(NS.session.items[1].answers.Tester == nil and #timers == 1, 'the pass waits a moment')
timers[1](); check(NS.session.items[1].answers.Tester.resp == 6, 'and is then the last button of the session')
from('Lead', 'END', 'ap3'); timers[1](); check(NS.session == nil, 'a pass that comes after the session does nothing')
timers = {}
from('Lead', 'START', 'ap2', '90001,90003'); check(vis(ProblemLootcouncilFrame), 'the window opens with the loot')
timers[1](); check(NS.session.items[2].answers.Tester.resp == 4 and not vis(ProblemLootcouncilFrame), 'and with nothing left to answer the window of a raider closes')
from('Lead', 'END', 'ap2')
C_Timer = nil
MOCK.click('Settings'); ProblemLootcouncilSettingsAutoPass:SetChecked(false); ProblemLootcouncilSettingsAutoPass.scripts.OnClick(ProblemLootcouncilSettingsAutoPass)
from('Lead', 'START', 'ap4', '90001'); check(ProblemLootcouncilDB.autoPass == false and NS.session.items[1].answers.Tester == nil, 'switched off in the settings, nothing is passed on')
from('Lead', 'END', 'ap4')
ProblemLootcouncilDB.autoPass = nil; MOCK.kind, MOCK.roster, MOCK.class = nil, nil, 'WARRIOR'

-- the one who opens a session is on its council, however the game spells the name
MOCK.roster = { { 'Tester', 2, 'WARRIOR' }, { 'Bob', 0, 'WARRIOR' } }
check(NS.isMe('Tester') and NS.isMe('Tester-Mock') and NS.isMe('raid1') and not NS.isMe('Bob') and not NS.isMe('raid2') and not NS.isMe(nil), 'the player is known plain, with a realm and as a unit')
slash('start item:278488 item:12587'); s = NS.session
MOCK.fire('CHAT_MSG_ADDON', 'ProblemLC', 'START^' .. s.id .. '^278488,12587', 'RAID', 'raid1')
check(NS.session == s and s.leader == 'Tester' and #s.items == 2, 'the echo of its own session is not taken for a new one')
MOCK.fire('CHAT_MSG_ADDON', 'ProblemLC', 'ADD^' .. s.id .. '^19325', 'RAID', 'Tester-Mock'); check(#s.items == 2, 'nor is loot added twice')
MOCK.roster[2][2] = 2; from('Bob', 'START', s.id, '278488'); MOCK.roster[2][2] = 0
check(NS.session == s and s.leader == 'Tester', 'and a session that is open is not opened again by another')
s.council = {}; check(NS.isCouncil('Tester') and not NS.isCouncil('Bob'), 'whoever opened the session is on its council, whatever the list says')
MOCK.click('Answer on the loot')
for i = 1, 2 do for _, b in ipairs(_G['ProblemLootcouncilLootRow1'].buttons) do if b:IsShown() and b.text == 'Mainspec' then b.scripts.OnClick(b); break end end end
check(vis(ProblemLootcouncilFrame) and vis(ProblemLootcouncilBoard), 'and keeps the window after the last answer')
MOCK.chat = {}; slash('debug')
check(chatHas('Version 0%.4%.5%. You: "Tester"') and chatHas('Messages: %d+ sent, 0 waiting') and chatHas('You lead: true') and chatHas('opened by "Tester", 2 items') and chatHas('You are on it: true'), 'the debug line says what the addon makes of the player and the session')
slash('end'); MOCK.chat = {}; slash('debug'); check(chatHas('No session is open'), 'also without a session')
MOCK.roster = nil

-- awards in a party, and the note of a candidate in full
MOCK.party = true
MOCK.roster = { { 'Tester', 2, 'WARRIOR' }, { 'Bob', 0, 'WARRIOR' } }
ProblemLootcouncilDB.announce = true; MOCK.said = {}
slash('start item:278488'); s = NS.session
from('Bob', 'RESP', s.id, '1', '1', 'warrior/arms', 'WARRIOR', '', 'a note that is far too long for the column it is in')
local noteRow; for _, f in ipairs(MOCK.frames) do if f.candidate == 'Bob' and vis(f) then noteRow = f end end
noteRow.scripts.OnEnter(noteRow)
check(noteRow.note == 'a note that is far too long for the column it is in' and GameTooltip.text == 'Bob: a note that is far too long for the column it is in', 'pointing at a candidate shows the whole note')
kept = #ProblemLootcouncilDB.history
NS.award(1, 'Bob'); check(#MOCK.said == 1 and MOCK.said[1]:find('^PARTY: Problem Lootcouncil: .* goes to Bob'), 'in a party the award is said in party chat')
table.remove(ProblemLootcouncilDB.history); slash('end')
ProblemLootcouncilDB.announce = false; MOCK.party, MOCK.roster, MOCK.said = nil, nil, {}

-- items put aside by hand: dropped on the window, alt-clicked, typed into the field, or read from the bags
local function linkOf(id) return '|cffa335ee|Hitem:' .. id .. '::::::::60:::::|h[Item' .. id .. ']|h|r' end
local win, stage = ProblemLootcouncilFrame, nil
check(NS.session == nil and #NS.pending == 0, 'nothing is put aside to begin with')
NS.open(true); stage = ProblemLootcouncilStage
check(vis(stage) and vis(ProblemLootcouncilAddField), 'alone, the session tab shows the list of items to hand out and the field')
check(not MOCK.find('Button', 'Start session'):IsEnabled(), 'with nothing put aside there is nothing to start')
local cursor = { 'item', 278555 }
function GetCursorInfo() if cursor then return cursor[1], cursor[2] end end
function ClearCursor() cursor = nil end
win.scripts.OnReceiveDrag(win)
check(#NS.pending == 1 and NS.pending[1] == 278555 and cursor == nil and NS.session == nil, 'an item dropped on the window is put aside, the cursor lets go of it, and no session opens')
check(ProblemLootcouncilStageRow1:IsShown() and ProblemLootcouncilStageRow1.icon.id == 278555 and not ProblemLootcouncilStageRow2:IsShown(), 'and it is a row of the list')
check(stage.title.text == 'Items to hand out (1)' and MOCK.find('Button', 'Start session'):IsEnabled(), 'the list counts it, and the session can be started')
cursor = { 'spell', 5 }; win.scripts.OnMouseUp(win)
check(#NS.pending == 1 and cursor ~= nil, 'anything else on the cursor is left alone')
cursor = { 'item', 278666 }; MOCK.click('History'); win.scripts.OnMouseUp(win)
check(#NS.pending == 1 and cursor ~= nil, 'and so is an item dropped on another tab')
MOCK.click('Session'); cursor = nil
MOCK.keys.alt = true; HandleModifiedItemClick(linkOf(278666))
check(#NS.pending == 2 and NS.pending[2] == 278666, 'an alt-click on an item puts it aside')
win:Hide(); HandleModifiedItemClick(linkOf(18204))
check(#NS.pending == 2, 'not with the window closed')
NS.open(true); MOCK.click('Settings'); HandleModifiedItemClick(linkOf(18204))
check(#NS.pending == 2, 'and not on another tab')
MOCK.click('Session'); MOCK.keys.alt = false; HandleModifiedItemClick(linkOf(18204))
check(#NS.pending == 2, 'a click without Alt does nothing')
local field = ProblemLootcouncilAddField
field.Insert = function(self, t) self.text = self.text .. t end
MOCK.keys.shift = true; HandleModifiedItemClick(linkOf(18204))
check(field.text == '' and #NS.pending == 3 and NS.pending[3] == 18204, 'a shift-click with the cursor elsewhere puts the item aside, and leaves the field alone')
table.remove(NS.pending)
win:Hide(); HandleModifiedItemClick(linkOf(18204)); check(#NS.pending == 2, 'not with the window closed'); NS.open(true)
field.HasFocus = function() return true end
HandleModifiedItemClick(linkOf(18204)); MOCK.keys.shift = false
check(field.text:find('item:18204', 1, true) and #NS.pending == 2, 'a shift-click with the cursor in the field puts the link there, and the item is not put aside twice')
field.scripts.OnEnterPressed(field)
check(#NS.pending == 3 and NS.pending[3] == 18204 and field.text == '', 'Enter puts it aside and empties the field')
field:SetText('278615, 278607'); field.scripts.OnEnterPressed(field)
check(#NS.pending == 5 and NS.pending[5] == 278607, 'item ids typed into the field work too')
field:SetText('nothing here'); field.scripts.OnEnterPressed(field)
check(#NS.pending == 5 and field.text == 'nothing here', 'text without an item is left in the field')
field:SetText(''); field.HasFocus = nil
local removeFirst = ProblemLootcouncilStageRow1.remove
removeFirst.scripts.OnClick(removeFirst)
check(#NS.pending == 4 and NS.pending[1] == 278666, 'Take off takes one item off the list')
-- the bags: two of one raid item, something that is no raid loot, and an Onyxia item
local carried = { [0] = { [1] = 278666, [2] = 12345, [3] = 17064 }, [1] = { [5] = 278666 } }
local wasContainer = C_Container
C_Container = { GetContainerNumSlots = function(bag) return carried[bag] and 16 or 0 end,
  GetContainerItemLink = function(bag, slot) local id = carried[bag] and carried[bag][slot]; return id and linkOf(id) or nil end }
local inBags = NS.raidItemsInBags()
check(#inBags == 3, 'the bags hold three items that drop in a raid, got ' .. #inBags)
MOCK.click('Add the raid loot in my bags')
check(#NS.pending == 6 and NS.pending[5] == 17064 and NS.pending[6] == 278666, 'the raid loot in the bags is put aside, less the one that was on the list')
MOCK.chat = {}; MOCK.click('Add the raid loot in my bags')
check(#NS.pending == 6 and chatHas('on the list already'), 'asking again adds nothing twice')
-- only what can still be traded: the tooltip of a bag slot says for how long
local aside = { unpack(NS.pending) }
MOCK.click('Clear')
local lineOf = { ['0:1'] = 'You may trade this item with players that were also eligible to loot this item for the next 3 hours.', ['1:5'] = 'You may trade this item with players that were also eligible to loot this item for the next 25 min.' }
C_TooltipInfo = { GetBagItem = function(bag, slot) return { lines = { { leftText = 'An item' }, { leftText = 'Binds when picked up' }, { leftText = lineOf[bag .. ':' .. slot] } } } end }
check(NS.tradeTime(0, 1) == '3 hours' and NS.tradeTime(1, 5) == '25 min' and NS.tradeTime(0, 3) == false, 'the time left is read from the tooltip; an item without the line has none')
inBags = NS.raidItemsInBags()
check(#inBags == 2 and inBags[1] == 278666 and inBags[2] == 278666, 'the Onyxia item the player owns is left out: only what can still be traded, got ' .. #inBags)
MOCK.click('Add the raid loot in my bags')
check(#NS.pending == 2 and ProblemLootcouncilStageRow1.name:GetText():find('trade: '), 'that goes on the list, with the time left')
lineOf = {}; MOCK.click('Clear'); MOCK.chat = {}; MOCK.click('Add the raid loot in my bags')
check(#NS.pending == 0 and chatHas('can still be traded'), 'nothing tradeable in the bags: nothing is added, and the chat says so')
C_TooltipInfo = { GetBagItem = function() error('no tooltips') end }
check(NS.tradeTime(0, 1) == nil and #NS.raidItemsInBags() == 3, 'a tooltip that cannot be read: every raid item is taken, as before')
C_TooltipInfo = nil
MOCK.click('Clear'); NS.stage(aside)
MOCK.click('Start session'); s = NS.session
check(s ~= nil and not s.test and s.leader == 'Tester' and #s.items == 6 and #NS.pending == 0, 'Start session opens one session with all of it')
check(s.items[1].id == 278666 and s.items[6].id == 278666, 'in the order of the list')
check(vis(win) and not vis(stage), 'and the window goes on to the session')
cursor = { 'item', 278656 }; win.scripts.OnMouseUp(win)
check(#s.items == 7 and s.items[7].id == 278656 and #NS.pending == 0 and cursor == nil, 'with a session open a dropped item goes straight into it')
cursor = { 'item', 278657 }; local firstItem = ProblemLootcouncilItem1; firstItem.scripts.OnClick(firstItem)
check(#s.items == 8 and cursor == nil, 'also when it is let go over a row of the item list')
MOCK.keys.alt = true; HandleModifiedItemClick(linkOf(279493)); MOCK.keys.alt = false
check(#s.items == 9 and s.items[9].id == 279493, 'and so does an alt-clicked one')
MOCK.chat = {}; slash('bags')
check(#s.items == 9 and chatHas('on the list already'), '/plc bags adds no raid loot that the session has')
carried[1][6] = 18205; slash('bags')
check(#s.items == 10 and s.items[10].id == 18205, 'and adds what it does not have')
slash('end')
-- whoever cannot open a session
MOCK.roster = { { 'Bob', 2, 'WARRIOR' }, { 'Tester', 0, 'WARRIOR' } }
NS.open(true)
check(vis(win) and not vis(stage) and not vis(ProblemLootcouncilAddField), 'a raider who cannot open a session sees no list to fill')
MOCK.chat = {}
check(NS.stage({ 278555 }) == 0 and #NS.pending == 0 and chatHas('Only the group leader or master looter can hand out items'), 'and is told so on trying')
from('Bob', 'START', 'handsid', '278488'); MOCK.chat = {}
cursor = { 'item', 278555 }; win.scripts.OnMouseUp(win)
check(#NS.session.items == 1 and #NS.pending == 0 and chatHas('Only the one who opened the session can add items'), 'nor can anyone add to the session of another')
from('Bob', 'END', 'handsid'); MOCK.roster, cursor = nil, nil
-- /plc start without items, and a test session in between
NS.stage({ 278555, 278666 }); slash('test')
check(NS.session.test and #NS.pending == 2, 'a test session leaves what was put aside alone')
MOCK.chat = {}; NS.stage({ 18204 })
check(#NS.pending == 3 and chatHas('put aside'), 'during a test an item is put aside and the chat says so')
slash('start'); s = NS.session
check(not s.test and #s.items == 3 and #NS.pending == 0, '/plc start without items opens a session with what was put aside')
slash('end'); MOCK.chat = {}; slash('start')
check(NS.session == nil and chatHas('Name the items'), 'and with nothing put aside it asks for items as before')
NS.stage({ 278555 }); MOCK.click('Clear')
check(#NS.pending == 0, 'Clear empties the list')
C_Container = wasContainer; GetCursorInfo, ClearCursor = nil, nil

-- the send queue: a message the game refuses waits and goes out later, in order
if NS.session then slash('end') end
MOCK.roster = { { 'Tester', 2, 'WARRIOR' }, { 'Bob', 0, 'MAGE' } }; MOCK.noEcho = true
local realSend, timers = C_ChatInfo.SendAddonMessage, {}
local result, got = 0, {}
C_ChatInfo.SendAddonMessage = function(_, msg) if result == 0 then got[#got + 1] = msg end; return result end
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
slash('start item:278488')
check(#got >= 1 and got[1]:find('^START') and NS.queued() == 0, 'with nothing in the way a message goes out at once')
got, result = {}, 11
NS.respond(1, 1)
check(#got == 0 and NS.queued() == 1 and NS.comm.blocked, 'a boss fight: the game refuses the answer, and it waits')
check(NS.session.items[1].answers.Tester ~= nil, 'the player sees their own answer meanwhile')
NS.vote(1, 'Tester')
check(#got == 0 and NS.queued() == 2, 'a vote waits behind it')
result = 0; MOCK.fire('ENCOUNTER_END')
check(#got == 2 and got[1]:find('^RESP') and got[2]:find('^VOTE') and NS.queued() == 0 and not NS.comm.blocked, 'the fight ends: both go out, in order')
for _, fn in ipairs(timers) do fn() end                              -- the timers set during the fight run out, with nothing left to send
check(#got == 2, 'a timer that runs late sends nothing twice')
got, result, timers = {}, 3, {}
NS.vote(1, 'Tester')
check(#got == 0 and NS.queued() == 1 and #timers == 1 and NS.comm.throttled >= 1, 'throttled: it waits, and a timer is set')
NS.vote(1, 'Tester')
check(#timers == 1, 'one timer, however many wait')
result = 0; timers[1]()
check(#got == 2 and NS.queued() == 0, 'the timer runs: everything goes out')
got, result = {}, 11
NS.vote(1, 'Tester'); MOCK.roster = nil; NS.pump()
check(NS.queued() == 0 and #got == 0, 'out of the group: what waited is dropped, there is nobody to tell')
result = 0; C_ChatInfo.SendAddonMessage = realSend; C_Timer = nil
if NS.session then slash('end') end

-- names in two parts ("First Last"), as on WoW: Forever
local wasUnitName = UnitName
RegionalUniqueNamesEnabled = function() return true end
GetNormalizedRealmName = function() return 'SpineShatter' end
NS.forgetNames()
UnitName = function(unit)
  if unit == 'player' or not unit then return 'Tester', 'Stone' end
  local i = unit:match('^raid(%d+)$')
  local m = i and MOCK.roster and MOCK.roster[tonumber(i)]
  if m then return m[1]:match('^(%S+)%s*(.*)$') end
end
check(NS.regional() and NS.me() == 'Tester Stone', 'the player is first name and surname')
check(NS.short('Bob-Hill-SpineShatter') == 'Bob Hill' and NS.short('Bob-Hill') == 'Bob Hill' and NS.short('Bob Hill') == 'Bob Hill', 'a sender, a link and the roster give the same name')
check(NS.short('Bob-SpineShatter') == 'Bob' and NS.short('Bob') == 'Bob', 'a character without a surname keeps one name; the server label is no surname')
check(NS.isMe('Tester-Stone-SpineShatter') and NS.isMe('Tester Stone') and not NS.isMe('Tester-Hill-SpineShatter'), 'my own messages are mine; another Tester is not me')
MOCK.roster = { { 'Tester Stone', 2, 'WARRIOR' }, { 'Bob Hill', 0, 'MAGE' }, { 'Bob Marsh', 1, 'ROGUE' } }
check(NS.isLeader('Tester Stone') and not NS.isLeader('Bob Hill') and not NS.isLeader('Bob Marsh'), 'the raid leader leads, by the full name')
local members = NS.groupMembers()
check(#members == 3 and members[1].name == 'Tester Stone' and members[2].name == 'Bob Hill' and members[3].name == 'Bob Marsh', 'the group is listed by full names, the player first')
MOCK.sent = {}
slash('council add bob marsh')
check(ProblemLootcouncilDB.council['Bob Marsh'] == true, '/plc council add takes a name in two parts')
slash('start item:278488')
s = NS.session
check(s and s.leader == 'Tester Stone' and NS.isCouncil('Tester Stone') and NS.isCouncil('Bob Marsh') and not NS.isCouncil('Bob Hill'), 'the one who opens the session leads it and is on its council')
check(vis(ProblemLootcouncilFrame), 'and their window stays open')
from('Bob-Hill-SpineShatter', 'RESP', s.id, '1', '1', 'mage/fire', 'MAGE', '', '')
from('Bob-Marsh-SpineShatter', 'RESP', s.id, '1', '2', 'rogue/combat', 'ROGUE', '', '')
check(s.items[1].answers['Bob Hill'] and s.items[1].answers['Bob Hill'].resp == 1 and s.items[1].answers['Bob Marsh'] and s.items[1].answers['Bob Marsh'].resp == 2, 'two players with the same first name are two players')
from('Bob-Marsh-SpineShatter', 'VOTE', s.id, '1', 'Bob Hill', '1')
check(s.items[1].votes['Bob Marsh'] == 'Bob Hill', 'a council member votes under their full name')
from('Bob-Hill-SpineShatter', 'VOTE', s.id, '1', 'Bob Hill', '1')
check(s.items[1].votes['Bob Hill'] == nil, 'and a raider still cannot')
slash('end')
ProblemLootcouncilDB.council['Bob Marsh'] = nil
UnitName = wasUnitName; RegionalUniqueNamesEnabled, GetNormalizedRealmName = nil, nil; NS.forgetNames()
MOCK.roster = nil; MOCK.noEcho = nil
check(NS.me() == 'Tester' and NS.short('Bob-Realm') == 'Bob', 'without such names a player is the name without the realm, as before')

-- an awarded item goes into the trade window when a trade with its winner opens
do
  local bags = { [0] = { [1] = 30001, [2] = 30002, [3] = 30001 }, [1] = { [5] = 30003 } }
  local tradable = { ['0:3'] = true, ['0:2'] = true, ['1:5'] = true }       -- 0:1 is a copy the leader wears: no trade line
  local wasContainer, wasTip, wasName, wasCount = C_Container, C_TooltipInfo, UnitName, C_Item.GetItemCount
  local cursor, slots, partner = nil, {}, 'Bob'
  C_Container = {
    GetContainerNumSlots = function(bag) return bags[bag] and 16 or 0 end,
    GetContainerItemID = function(bag, slot) return bags[bag] and bags[bag][slot] end,
    PickupContainerItem = function(bag, slot) cursor = { bag, slot } end,
  }
  C_TooltipInfo = { GetBagItem = function(bag, slot) return { lines = { { leftText = 'An item' },
    { leftText = tradable[bag .. ':' .. slot] and 'You may trade this item with players that were also eligible to loot this item for the next 2 hours.' or 'Soulbound' } } } end }
  C_Item.GetItemCount = function(id) local k = 0; for _, b in pairs(bags) do for _, v in pairs(b) do if v == id then k = k + 1 end end end; return k end
  function ClearCursor() cursor = nil end
  function ClickTradeButton(i) if cursor then slots[i] = cursor; cursor = nil end end
  function GetTradePlayerItemLink(i) local c = slots[i]; return c and ('|Hitem:' .. bags[c[1]][c[2]] .. ':0|h[Thing]|h') or nil end
  TradeFrame = { IsShown = function() return true end }
  UnitName = function(unit) if unit == 'NPC' then return partner end; return wasUnitNameForTrade(unit) end
  wasUnitNameForTrade = wasName
  local function give() for i, c in pairs(slots) do bags[c[1]][c[2]] = nil; slots[i] = nil end end

  MOCK.roster = { { 'Tester', 2, 'WARRIOR' }, { 'Bob', 0, 'WARRIOR' }, { 'Cara', 0, 'WARRIOR' } }
  ProblemLootcouncilDB.owed = {}
  local kept = #ProblemLootcouncilDB.history
  slash('start item:30001 item:30002 item:30003 item:30004')
  local t = NS.session
  from('Bob', 'RESP', t.id, '1', '1', 'warrior/arms', 'WARRIOR', '', '')
  NS.award(1, 'Bob'); NS.award(2, 'Bob'); NS.award(3, 'Cara'); NS.award(4, 'Tester')
  local owed = ProblemLootcouncilDB.owed
  check(#owed == 3 and owed[1].to == 'Bob' and owed[1].item == 30001 and owed[3].to == 'Cara', 'what the leader awards to others waits for a trade; an award to the leader does not')
  slash('end')
  check(MOCK.findLike('FontString', '^Awarded, to trade %(3%)$') ~= nil, 'the window lists what waits')

  MOCK.fire('TRADE_SHOW')
  check(slots[1] and slots[1][1] == 0 and slots[1][2] == 3 and slots[2] and slots[2][2] == 2 and slots[3] == nil, 'a trade with Bob gets his two items, the lootable copy and not the one the leader wears')
  check(chatHas('2 items awarded to Bob put in the trade'), 'and the chat says so')
  MOCK.fire('TRADE_ACCEPT_UPDATE', 1, 0)
  give(); MOCK.fire('TRADE_CLOSED'); MOCK.fire('UI_INFO_MESSAGE', 1, 'Trade complete.')
  check(#ProblemLootcouncilDB.owed == 1 and ProblemLootcouncilDB.owed[1].to == 'Cara' and chatHas('is traded to Bob'), 'when the trade went through they are off the list')

  partner = 'Dan'; MOCK.fire('TRADE_SHOW')
  check(next(slots) == nil, 'a trade with someone who was awarded nothing gets nothing')
  MOCK.fire('TRADE_CLOSED')

  partner = 'Cara'; MOCK.fire('TRADE_SHOW')
  check(slots[1] and slots[1][1] == 1 and slots[1][2] == 5, 'a trade with Cara gets hers')
  slots = {}; MOCK.fire('TRADE_CLOSED')                         -- cancelled: nothing left the bags
  check(#ProblemLootcouncilDB.owed == 1, 'a cancelled trade leaves the item on the list')
  MOCK.fire('TRADE_SHOW'); check(slots[1] ~= nil, 'and the next trade with her gets it again')
  give(); MOCK.fire('TRADE_CLOSED')                             -- no message from the game: the bags tell
  check(#ProblemLootcouncilDB.owed == 0, 'without the game\'s message the bags tell that it was traded')

  ProblemLootcouncilDB.owed = { { item = 30009, to = 'Bob', t = time() } }
  partner = 'Bob'; MOCK.fire('TRADE_SHOW')
  check(next(slots) == nil and chatHas('Awarded to Bob but not in your bags'), 'an item that is not in the bags is named')
  MOCK.fire('TRADE_CLOSED')
  NS.forgetOwed(1); check(#ProblemLootcouncilDB.owed == 0, 'an entry can be taken off by hand')

  slash('test'); NS.award(1, 'Brakka'); check(#ProblemLootcouncilDB.owed == 0, 'a test session leaves nothing to trade')
  NS.session = nil
  ProblemLootcouncilDB.owed = { { item = 1, to = 'Old', t = time() - 3 * 24 * 3600 }, { item = 2, to = 'New', t = time() } }
  MOCK.fire('ADDON_LOADED', 'ProblemLootcouncil')
  check(#ProblemLootcouncilDB.owed == 1 and ProblemLootcouncilDB.owed[1].to == 'New', 'what is older than a day is dropped at login')
  ProblemLootcouncilDB.owed = {}
  while #ProblemLootcouncilDB.history > kept do table.remove(ProblemLootcouncilDB.history) end
  C_Container, C_TooltipInfo, UnitName, C_Item.GetItemCount = wasContainer, wasTip, wasName, wasCount
  TradeFrame, ClickTradeButton, GetTradePlayerItemLink, ClearCursor, wasUnitNameForTrade = nil, nil, nil, nil, nil
  MOCK.roster = nil
end

-- the guide follows the active talents
do
  local wasGuide = ProblemLootcouncilCharDB.guide
  ProblemLootcouncilCharDB.guide = nil
  MOCK.class = 'WARRIOR'; NS.updateSpec()
  local list, read = NS.myGuides()
  check(read == false and #list == 3 and NS.myGuide() == 'warrior/arms', 'without talents to read every guide of the class can be picked, the first to begin with')
  check(NS.nextGuide() == true and NS.myGuide() == 'warrior/fury', 'and the Spec button moves on as before')
  ProblemLootcouncilCharDB.guide = nil

  -- the points in each tree, as Classic Era gives them
  local pts = { 5, 31, 15 }
  GetTalentTabInfo = function(i) return 'Tree', 'icon', pts[i], 'file' end
  NS.updateSpec()
  list, read = NS.myGuides()
  local tab, how = NS.specTab()
  check(read and tab == 2 and #list == 1 and NS.myGuide() == 'warrior/fury' and how == 'talent points 5/31/15', 'the tree with the most points is the spec: ' .. tostring(how))
  check(NS.nextGuide() == false and NS.myGuide() == 'warrior/fury', 'and there is nothing to pick')
  ProblemLootcouncilCharDB.guide = 'warrior/arms'
  check(NS.myGuide() == 'warrior/fury', 'a guide picked by hand before does not stand against the talents')
  -- as later clients give them
  GetTalentTabInfo = function(i) return 100 + i, 'Tree', 'text', 'icon', ({ 8, 5, 38 })[i] end
  NS.updateSpec(); check(NS.myGuide() == 'warrior/protection', 'the same from a client that answers in the newer order')
  -- a respec is followed
  pts = { 31, 5, 15 }; GetTalentTabInfo = function(i) return 'Tree', 'icon', pts[i], 'file' end
  MOCK.fire('PLAYER_TALENT_UPDATE'); check(NS.myGuide() == 'warrior/arms', 'new talents are read when they change')
  slash('spec'); check(chatHas('Your talents say Arms %(talent points 31/5/15%)'), 'the command says what was read and how')
  -- a tie names no tree
  pts = { 20, 20, 11 }; NS.updateSpec(); list, read = NS.myGuides()
  check(read == false and #list == 3, 'two trees with the same points name no tree')

  -- Feral has two guides: the talents give the tree, the player the guide
  MOCK.class = 'DRUID'; pts = { 0, 35, 16 }; ProblemLootcouncilCharDB.guide = nil; NS.updateSpec()
  list, read = NS.myGuides()
  check(read and #list == 2 and NS.myGuide() == 'druid/feral-dps', 'a Feral druid starts as a cat')
  check(NS.nextGuide() == true and NS.myGuide() == 'druid/feral-tank' and NS.nextGuide() and NS.myGuide() == 'druid/feral-dps', 'and moves between cat and bear')
  GetTalentTabInfo = nil

  -- the talent set of the client, with one tree for each of the three
  MOCK.class = 'MAGE'; ProblemLootcouncilCharDB.guide = nil
  local nodes = { [11] = { 1, 2, 3 }, [12] = { 4, 5 }, [13] = { 6 } }
  local ranks = { 5, 3, 0, 5, 5, 1 }
  C_ClassTalents = { GetActiveConfigID = function() return 7 end }
  C_Traits = {
    GetConfigInfo = function() return { treeIDs = { 11, 12, 13 } } end,
    GetTreeNodes = function(tree) return nodes[tree] end,
    GetNodeInfo = function(_, node) return { activeRank = ranks[node], entryIDs = { node } } end,
    GetEntryInfo = function(_, entry) return { definitionID = entry } end,
    GetDefinitionInfo = function(def) return { spellID = 900 + def } end,
  }
  NS.updateSpec(); tab, how = NS.specTab()
  check(tab == 2 and NS.myGuide() == 'mage/fire' and how == 'talents bought in each tree 8/10/1', 'the talents bought in each tree of the talent set: ' .. tostring(how))
  -- a talent set in one piece: what was bought is told by the abilities that mark a tree
  nodes = { [11] = { 1, 2, 3, 4, 5, 6 } }
  C_Traits.GetConfigInfo = function() return { treeIDs = { 11 } } end
  C_Traits.GetDefinitionInfo = function(def) return { spellID = def == 6 and 11426 or (900 + def) } end      -- Ice Barrier
  NS.updateSpec(); tab, how = NS.specTab()
  check(tab == 3 and NS.myGuide() == 'mage/frost' and how:find('^you have '), 'in a talent set of one tree, the ability at the bottom of a tree: ' .. tostring(how))
  C_Traits, C_ClassTalents = nil, nil
  -- neither: an ability only one tree gives
  IsPlayerSpell = function(id) return id == 12042 end                                                         -- Arcane Power
  NS.updateSpec(); check(NS.myGuide() == 'mage/arcane', 'without any of that, a spell the player knows')
  IsPlayerSpell = nil
  NS.updateSpec(); tab, how = NS.specTab()
  check(tab == nil and how:find('no talent points') and how:find('no talent set'), 'and with nothing to go by the tree is not known, with the reason')
  slash('spec'); check(chatHas('Your talents could not be read'), 'which the command says')
  MOCK.class = 'WARRIOR'; ProblemLootcouncilCharDB.guide = wasGuide; NS.updateSpec()
end

-- the history narrowed down to a day and to a winner
do
  local was = ProblemLootcouncilDB.history
  local d1, d2 = os.time({ year = 2026, month = 12, day = 20, hour = 21 }), os.time({ year = 2026, month = 12, day = 27, hour = 21 })
  ProblemLootcouncilDB.history = {
    { t = d1, item = 1, to = 'Bob', resp = 1 }, { t = d1 + 60, item = 2, to = 'Cara', resp = 2 }, { t = d1 + 120, item = 3, to = 'Bob', resp = 1 },
    { t = d2, item = 4, to = 'Cara', resp = 1 }, { t = d2 + 60, item = 5, to = 'Dan', resp = 3 },
  }
  local days = NS.historyDays()
  check(#days == 2 and days[1][1] == '2026-12-27' and days[1][2] == 2 and days[2][1] == '2026-12-20' and days[2][2] == 3, 'the days something was awarded, newest first, with how much')
  local players = NS.historyPlayers()
  check(#players == 3 and players[1][1] == 'Bob' and players[1][2] == 2 and players[2][1] == 'Cara' and players[2][2] == 2 and players[3][1] == 'Dan', 'the winners by name, with how much')
  check(#NS.historyPlayers('2026-12-27') == 2 and NS.historyPlayers('2026-12-27')[1][1] == 'Cara', 'and those of one day')
  check(#NS.historyList('', '2026-12-20') == 3 and #NS.historyList('', nil, 'Cara') == 2 and #NS.historyList('', '2026-12-20', 'Cara') == 1 and #NS.historyList('bob', '2026-12-27') == 0, 'the list by day, by winner, by both, and with the search on top')
  local rows = {}
  for line in NS.exportText(NS.historyList('', '2026-12-20', 'Bob')):gmatch('[^\n]+') do rows[#rows + 1] = line end
  check(#rows == 3 and rows[2]:find('\t1\t') and rows[3]:find('\t3\t'), 'the text to copy can be that of such a list, oldest first')

  slash('history'); if not vis(ProblemLootcouncilHistory) then slash('history') end
  local function row(prefix, text) for i = 1, 21 do local r = _G[prefix .. 'Row' .. i]; if r:IsShown() and r.name:GetText() == text then return r end end end
  local function pick(prefix, text) local r = row(prefix, text); r.scripts.OnClick(r) end
  local D, P = 'ProblemLootcouncilHistoryDays', 'ProblemLootcouncilHistoryPlayers'
  check(row(D, 'All dates') and row(D, 'All dates').count:GetText() == '5' and row(D, '2026-12-27') and row(D, '2026-12-20') and row(P, 'Dan'), 'the tab lists the days and the winners')
  check(MOCK.findLike('FontString', '^5 awards$') ~= nil and not MOCK.find('Button', 'Show all'):IsShown(), 'and all awards to begin with')
  pick(D, '2026-12-20')
  check(MOCK.findLike('FontString', '^3 of 5 awards$') ~= nil and row(P, 'Dan') == nil and row(P, 'All players').count:GetText() == '3' and MOCK.find('Button', 'Show all'):IsShown(), 'a click on a day shows that day, and its winners')
  pick(P, 'Bob')
  check(MOCK.findLike('FontString', '^2 of 5 awards$') ~= nil, 'a click on a winner shows what they got that day')
  MOCK.click('Export as text')
  check(MOCK.findLike('FontString', '^2 awards%. Press Ctrl%+C') ~= nil and select(2, ProblemLootcouncilExportBox:GetText():gsub('\n', '')) == 2, 'the text to copy follows what is listed')
  MOCK.click('Back to the list')
  pick(D, '2026-12-27')
  check(MOCK.findLike('FontString', '^2 of 5 awards$') ~= nil and row(P, 'Bob') == nil, 'another day starts with all its winners')
  MOCK.click('Show all')
  check(MOCK.findLike('FontString', '^5 awards$') ~= nil and row(P, 'Bob') ~= nil and not MOCK.find('Button', 'Show all'):IsShown(), 'Show all takes every narrowing away')
  pick(P, 'Dan'); ProblemLootcouncilDB.history = was; NS.refresh()
  check(not MOCK.find('Button', 'Show all'):IsShown(), 'a winner who is no longer in the history narrows nothing')
  slash('history')
end

-- the master looter takes the loot to their own bags, when that is switched on
do
  local wasPending, wasParty, wasRoster, wasLoot = NS.pending, MOCK.party, MOCK.roster, MOCK.loot
  NS.pending = {}
  MOCK.party = nil; MOCK.roster = { { 'Tester', 2 }, { 'Bob', 0 }, { 'Cara', 0 } }; MOCK.loot = { 'master', nil, 1 }
  ProblemLootcouncilDB.auto = 'epic'
  local given = {}
  local cand = { 'Bob', 'Tester-Realm', 'Cara' }
  local oldLink, oldInfo, oldNum, oldSrc = GetLootSlotLink, GetLootSlotInfo, GetNumLootItems, GetLootSourceInfo
  local body = { { 30001, 4 }, { 30002, 3 }, { nil, 0 }, { 30003, 4 } }
  local guid = 'Creature-ml1'
  GetNumLootItems = function() return #body end
  GetLootSlotLink = function(i) return body[i][1] and ('|cffa335ee|Hitem:' .. body[i][1] .. ':0:0|h[Thing]|h|r') end
  GetLootSlotInfo = function(i) return 'icon', 'Thing', 1, nil, body[i][2], false end
  GetLootSourceInfo = function() return guid end
  GetMasterLootCandidate = function(slot, i) return cand[i] end
  GiveMasterLoot = function(slot, i) given[#given + 1] = slot .. '>' .. i end
  check(ProblemLootcouncilDB.lootSelf == nil, 'it is off from the start')
  MOCK.fire('LOOT_OPENED', false)
  check(#NS.pending == 2 and #given == 0, 'switched off, the loot goes on the list and stays on the corpse')
  ProblemLootcouncilDB.lootSelf = true; guid = 'Creature-ml2'
  MOCK.fire('LOOT_OPENED', false)
  check(#NS.pending == 4 and table.concat(given, ' ') == '4>2 1>2', 'switched on, what goes on the list is given to the looter, and nothing else: ' .. table.concat(given, ' '))
  given = {}; MOCK.loot = { 'master', nil, 2 }; guid = 'Creature-ml3'
  MOCK.fire('LOOT_OPENED', false)
  check(#NS.pending == 6 and #given == 0, 'not when someone else is the master looter')
  given = {}; MOCK.loot = { 'master', nil, 1 }; guid = 'Creature-ml4'; cand = { 'Bob', 'Cara' }
  MOCK.fire('LOOT_OPENED', false)
  check(#given == 0, 'and not when the game does not offer the looter the item')
  GiveMasterLoot = nil; cand = { 'Tester' }; guid = 'Creature-ml5'
  MOCK.fire('LOOT_OPENED', false)
  check(#NS.pending == 10, 'a game without that call still puts the loot on the list')
  ProblemLootcouncilDB.lootSelf = nil; GetMasterLootCandidate = nil
  GetLootSlotLink, GetLootSlotInfo, GetNumLootItems, GetLootSourceInfo = oldLink, oldInfo, oldNum, oldSrc
  NS.pending, MOCK.party, MOCK.roster, MOCK.loot = wasPending, wasParty, wasRoster, wasLoot
end

-- the history keeps when an item was handed out
do
  local wasHistory, wasOwed = ProblemLootcouncilDB.history, ProblemLootcouncilDB.owed
  ProblemLootcouncilDB.history = {
    { t = 1000, item = 41, to = 'Bob', resp = 1, owed = true }, { t = 2000, item = 41, to = 'Bob', resp = 1, owed = true },
    { t = 3000, item = 42, to = 'Cara', resp = 1 }, { t = 4000, item = 43, to = 'Tester', resp = 1, given = 4000 },
  }
  ProblemLootcouncilDB.owed = { { item = 41, to = 'Bob', t = 2000 }, { item = 41, to = 'Bob', t = 1000 } }
  local h = ProblemLootcouncilDB.history
  NS.forgetOwed(1)
  check(#ProblemLootcouncilDB.owed == 1 and h[2].given and h[2].owed == nil and h[1].given == nil and h[1].owed, 'Traded gives the newest open award of that item to that player its time')
  NS.forgetOwed(1)
  check(#ProblemLootcouncilDB.owed == 0 and h[1].given and h[3].given == nil, 'and then the one before; an award of someone else stays open')
  local rows = {}
  for line in NS.exportText():gmatch('[^\n]+') do rows[#rows + 1] = line end
  check(rows[2]:find('\t%d%d%d%d%-%d%d%-%d%d %d%d:%d%d$') and rows[4]:find('\t$') and rows[5]:find('\t%d%d%d%d%-%d%d%-%d%d %d%d:%d%d$'), 'the text to copy has the time, or nothing where it is not known')
  h[1].given, h[1].owed = nil, true
  check(NS.exportText():find('\tnot yet\n'), 'and says so when the item still waits for its trade')
  slash('history'); if not vis(ProblemLootcouncilHistory) then slash('history') end
  check(MOCK.find('FontString', 'Handed out') ~= nil and MOCK.findLike('FontString', 'not yet') ~= nil, 'the history tab shows it in a column of its own')
  slash('history')
  ProblemLootcouncilDB.history, ProblemLootcouncilDB.owed = wasHistory, wasOwed
end

-- the tooltip of an awarded item that still waits for its trade says so, and a later drop of the same item does not
do
  local wasOwed, wasTip, wasC, wasInfo = ProblemLootcouncilDB.owed, ProblemLootcouncilDB.tooltip, C_Container, C_TooltipInfo
  ProblemLootcouncilDB.tooltip = true
  ProblemLootcouncilDB.owed = { { item = 999, to = 'Bob', t = time() - 600 } }
  local bags = { [0] = { [3] = 999, [5] = 998 }, [1] = { [2] = 999 } }
  local left = { ['0:3'] = '2 hours', ['1:2'] = '45 min', ['0:5'] = '1 hour' }
  C_Container = { GetContainerNumSlots = function(bag) return bags[bag] and 16 or 0 end, GetContainerItemID = function(bag, slot) return bags[bag] and bags[bag][slot] end }
  C_TooltipInfo = { GetBagItem = function(bag, slot)
    local l = left[bag .. ':' .. slot]
    return { lines = { { leftText = 'Thing' }, l and { leftText = 'You may trade this item with players that were also eligible to loot this item for the next ' .. l .. '.' } or nil } }
  end }
  local got = {}
  local t2 = { AddLine = function(_, text) got[#got + 1] = text end, AddDoubleLine = function() end }
  NS.tooltipLines(t2, 999, 1, 2)
  check(#got == 1 and got[1] == 'Not handed out yet: Bob', 'the copy that dropped first is the awarded one: ' .. tostring(got[1]))
  got = {}; NS.tooltipLines(t2, 999, 0, 3); check(#got == 0, 'the copy that dropped later says nothing')
  got = {}; NS.tooltipLines(t2, 999); check(#got == 0, 'and neither does the item anywhere but in the bags')
  got = {}; NS.tooltipLines(t2, 998, 0, 5); check(#got == 0, 'nor another item')
  ProblemLootcouncilDB.owed[2] = { item = 999, to = 'Cara', t = time() }
  got = {}; NS.tooltipLines(t2, 999, 0, 3); check(got[1] == 'Not handed out yet: Bob, Cara', 'two awarded, two in the bags: both say so')
  left['1:2'] = nil; ProblemLootcouncilDB.owed[2] = nil
  got = {}; NS.tooltipLines(t2, 999, 1, 2); check(#got == 0, 'a copy that can no longer be traded is not the awarded one')
  got = {}; NS.tooltipLines(t2, 999, 0, 3); check(#got == 1, 'the one that can be is')
  ProblemLootcouncilDB.owed[1].t = time() - 20 * 3600
  got = {}; NS.tooltipLines(t2, 999, 0, 3); check(#got == 0, 'an award of an earlier raid says nothing on the item that drops in the next one')
  ProblemLootcouncilDB.owed = {}
  got = {}; NS.tooltipLines(t2, 999, 0, 3); check(#got == 0, 'and nothing once it is handed out')
  ProblemLootcouncilDB.owed, ProblemLootcouncilDB.tooltip, C_Container, C_TooltipInfo = wasOwed, wasTip, wasC, wasInfo
end

-- a reminder to the raid of who has loot to collect
do
  local wasOwed, wasRoster, wasParty = ProblemLootcouncilDB.owed, MOCK.roster, MOCK.party
  MOCK.party = nil; MOCK.roster = { { 'Tester', 2 }, { 'Bob', 0 }, { 'Cara', 0 } }
  ProblemLootcouncilDB.owed = { { item = 41, to = 'Bob', t = 1 }, { item = 42, to = 'Cara', t = 2 }, { item = 43, to = 'Bob', t = 3 } }
  MOCK.said = {}
  NS.remindOwed()
  check(#MOCK.said == 1, 'one line when it fits, got ' .. #MOCK.said)
  local text = type(MOCK.said[1]) == 'table' and (MOCK.said[1][1] or MOCK.said[1].text) or tostring(MOCK.said[1])
  check(text:find('^RAID_WARNING: Loot to trade, come to Tester: Bob ') and text:find('Cara ') and select(2, text:gsub('Bob', '')) == 1, 'it names each winner once, with their items: ' .. text)
  ProblemLootcouncilDB.owed = {}
  for i = 1, 14 do ProblemLootcouncilDB.owed[i] = { item = 278488, to = 'Raider' .. i, t = i } end
  MOCK.said = {}; NS.remindOwed()
  local long = false
  for _, m in ipairs(MOCK.said) do local s = type(m) == 'table' and (m[1] or m.text) or tostring(m); if #s - #("RAID_WARNING: ") > 255 then long = true end end
  check(#MOCK.said > 1 and not long, 'more than fits goes in further lines, none longer than the chat allows')
  ProblemLootcouncilDB.owed = {}; MOCK.said = {}; NS.remindOwed()
  check(#MOCK.said == 0 and chatHas('Nothing waits for a trade'), 'nothing is said when nothing waits')
  ProblemLootcouncilDB.owed, MOCK.roster, MOCK.party = wasOwed, wasRoster, wasParty
end

return'Problem Lootcouncil: ' .. n .. ' checks passed'
