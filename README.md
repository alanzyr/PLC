<img src="mockup/logo.png" width="96" alt="Problem Lootcouncil">

# Problem Lootcouncil

A loot council addon for WoW: Forever. The raid answers on each item that drops, the council votes, and the leader awards it. Next to every answer the council sees how the item ranks for that player's spec in Wowhead's best in slot guides for Forever.

This is an early version (0.4.5). Most of it has been run in a stand-in for the game only; test it with your group before a raid depends on it.

## How a session goes

1. The group leader or master looter loots the bosses. The epic items go on a list, **Items to hand out**, and nothing is sent to the raid yet. When it is time, after a boss or after the whole raid, the leader presses **Start session** and the raid gets all of them at once.
2. Everyone with the addon gets a small window with the loot: every item is a row with its icon, its Wowhead rank for your spec and its own answer buttons, **Mainspec**, **Minor upgrade**, **Offspec** and **Pass** to begin with. A short note can go with the answer. An answered item leaves the list, and with the last answer the window closes.
3. Council members, the leader among them, get the **Council view** in the same window. It has the items on the left and the answers on the chosen item, sorted by answer and then by Wowhead rank. Next to each candidate is what they were awarded before, as Mainspec awards / all awards. Each council member has one vote per item, and gives their own answers on the loot list, which **Answer on the loot** opens.
4. The leader clicks **Award**. The award is announced as a raid warning (in a party: in party chat) and kept in the history.

Loot that comes during a session waits on the list too; the leader adds it with **Add to the session**. The leader ends the session with **End session** or `/plc end`.

## The list of items to hand out

Without a session, the Session tab of the leader or master looter shows the list, **Items to hand out**. Loot goes on it by itself. Take off what is not to be handed out, and press **Start session**. There are four ways to put an item on the list by hand:

- Drag it from your bags and drop it on the window.
- Shift-click or alt-click it in your bags or in the loot window, while the Session tab is open. A shift-click still links the item in the chat when the chat is open for typing.
- Click in the field, type the item ids (or shift-click the items, which puts their links there) and press Enter.
- **Add the raid loot in my bags** (or `/plc bags`) takes every item in your bags that drops in a raid and can still be traded: the game lets raid loot be traded for a few hours to the players who were there, and says so in the item's tooltip. Raid gear of your own has no such line and is left out. The list shows the time left on each item, as it was when you added it.

With a session of yours open, an item you add by hand (dropped, shift-clicked or alt-clicked, or `/plc bags`) goes straight into the session.

## Trading the awards

Next to the list is **Awarded, to trade**: what you awarded and have not traded yet. When a trade opens with a winner, whoever opened it, the addon puts their items into the trade window, up to the six the window holds. It never accepts a trade: check it and accept it yourself. An item leaves the list when the trade went through, or with its **Traded** button. **Remind in raid warning** names everyone who still has loot to collect, with their items, in a raid warning (in a party: in party chat). Only the one who awarded has the list, so the one who opens the session should be the one who carries the loot.

## Wowhead ranks

The ranks are Wowhead's own words: BiS, Great, Good, Option and so on. An item a guide lists without a rank shows as Listed. They appear in three places:

- The answers the council sees have the rank of the item for each candidate's own spec. The column **BiS in slot** names the item Wowhead calls best in that slot for the candidate's spec, or says "This item" when it is the one being awarded.
- The chosen item has the rank for your own spec, and the specs the item is best in slot for.
- Item tooltips have the rank for each spec of your class, and the other specs that have it as best in slot. A further line names who was awarded the item before, from your own history. An item in your bags that you awarded and have not traded yet also says "Not handed out yet" and to whom; a later drop of the same item does not.

The addon reads your active talents and takes the guide of the tree you are in, so nobody has to pick a spec. It reads them again when you change talents. A Feral druid has two guides, cat and bear: the Spec button moves between them. If the game does not give the talents out, the Spec button picks among all guides of the class, as before. `/plc spec` says what was read and how.

The data covers 28 guides, one per spec, with Feral split into cat and bear. It was read on 2026-12-28 and does not update by itself. The Warlock and Balance Druid guides do not name a phase, and some Warlock ranks are cut short, because Wowhead puts several lines in one cell there.

## One window

The addon has one window with three tabs: **Session**, **History** and **Settings**. A tab replaces what the window shows; nothing opens on top of it. The window has one size, except for a raider who is not on the council: while it shows the loot to answer on it is small, as wide as the answer buttons and as high as the items that wait. Click the minimap button to open or close it, and press Escape to close it. It opens by itself when a session starts and closes when the session ends.

## Who can do what

| | |
| --- | --- |
| Open, add items, award, end | The group leader or master looter who opened the session |
| Vote, see the answers of the raid | The session leader and the saved council |
| Answer | Everyone in the group with the addon |

The council is a list of character names saved by the leader. On the Settings tab the members of the group are listed with a tick box each; a name can also be typed, for someone who is not in the group. The list is sent to the group when a session opens, so a change counts from the next session.

## Try it out

`/plc test` opens a test session with the loot of one raid boss picked at random from The Barrow Deeps, Hyjal Summit and Onyxia's Lair. A made-up raid of 28 players, one for every spec, answers by what Wowhead says of each item for their spec, and two of them vote as council members. The window marks the session as a test, awards are not said in chat, and nothing of it is kept in the history.

Alone, you answer, vote and award as the leader. Nothing is sent to anyone, and the test ends the moment you are in a group.

In a group, the leader or master looter starts it, and everyone in the group with the addon gets the same test session. They answer for real next to the made-up raiders, so you can try the addon together before a raid.

A test stays apart from real sessions. Loot or `/plc start` during a test opens a clean session without the made-up raiders and their answers and votes, and a test cannot start while a real session is open.

## Settings

The Settings tab: `/plc settings`, or right-click the minimap button.

- **Loot goes on the list**: never, rare and better, or epic and better. This is what looting in a raid puts on the list of items to hand out. In a party of five looting puts nothing on it.
- **As master looter, loot those items to my own bags**: off by default. With master loot, the items that go on the list are also given to you from the loot window, so you do not have to hand each one to yourself. Other loot stays on the corpse.
- **Announce awards as a raid warning**
- **Wowhead ranks and earlier awards in item tooltips**
- **Minimap button**
- **Spec**: the guide this character's ranks are read from, by its talents.
- **Pass by yourself on items your class cannot use**: on by default. A druid is not asked about a plate helm or an axe: the addon answers with the last button, the pass, and the item never shows in the list. It only does so when the kind of item is one the class certainly cannot use (armor above its own, shields, relics of another class, weapon kinds it cannot learn, items for other classes), and never for an item a Wowhead guide of the class lists.
- **Answer buttons**: two to six buttons, each with a name of your own of up to 16 characters. Add one with "Add a button", and take any of them away with its "Delete". To begin with they are Mainspec, Minor upgrade, Offspec and Pass. Everyone in a session you open gets your buttons. The first counts as the main answer in the loot count, and the last is a pass.
- **Check who has the addon**: in a group, the Settings tab shows the version of everyone next to their name, and "no answer" for whoever has no addon or one older than 0.2.0.
- **Council**: tick the members of your raid or party, or add and remove a name by hand.

Drag the minimap button to move it.

## Commands

`/plc` or `/problemlootcouncil`.

| Command | What it does |
| --- | --- |
| `/plc start [items]` | Open a session. Shift-click the items, or leave them out to start with the list in the window |
| `/plc add [items]` | Add items to the session |
| `/plc bags` | Put the raid loot in your bags on the list, or into the session you have open |
| `/plc end` | Close the session |
| `/plc show` | Open the window on the session |
| `/plc settings` | The settings tab |
| `/plc auto epic`, `auto rare`, `auto off` | Which loot goes on the list when you loot in a raid as leader |
| `/plc council add Name`, `council remove Name`, `council list` | The saved council |
| `/plc spec` | What your talents say, and the guide your ranks are read from |
| `/plc announce` | Announce awards as a raid warning, on or off |
| `/plc minimap` | Show or hide the minimap button |
| `/plc history` | The history tab: every award, by date, player or item |
| `/plc export` | Every award as text to copy into a spreadsheet |
| `/plc test` | A test session with a made-up raid and the loot of a raid boss, alone or with your group |

## History and export

`/plc history` opens the History tab: every award this player has seen, newest first, with the date, item, winner, answer, spec and Wowhead rank. The last column, **Handed out**, is for the awards you made yourself: the time the item was traded to its winner (or its **Traded** button was pressed), and "not yet" until then. An item you awarded to yourself counts as handed out at once. On the left are two lists to narrow it down: **Date**, every day something was awarded, and **Player**, every winner, each with the number of awards. Click a day to see that raid, and a player to see what they got; the two work together, and so does the search box, which takes a player or an item. **Show all** takes the narrowing away. Awards of a test session are not kept.

The button **Export as text** on that tab, or `/plc export`, shows the history as selected text in place of the list: all of it, or what the list is narrowed down to. Press Ctrl+C and paste it into a spreadsheet. There is one award per line, with the columns separated by tabs: date, time, item id, item, winner, answer, spec, Wowhead rank and when it was handed out.

## What it does not do

- It does not share the history. Each player keeps the awards they were present for, so the count of earlier awards is only complete for someone who was at every raid.
- It does not give an item from the corpse to the winner, or accept a trade. The leader gives the item to the winner with the game's own loot window or a trade.
- It does not see players without the addon. They cannot answer.
- It does not keep a session across a reload or a disconnect.
- The window shows 13 candidates and 11 items at a time. Scroll for the rest.

## Install

Copy the folder `ProblemLootcouncil` into `World of Warcraft\_forever_\Interface\AddOns` and restart the game.

## Development

`tools` and `mockup` are not part of the addon.

| | |
| --- | --- |
| `node tools/check.js` | Runs the addon and its checks (`tools/test.lua`) in a stand-in for the game |
| `node tools/parse-dump.js <date>` | Turns the text read from Wowhead's guide pages (`tools/wowhead/dump-<date>*.json`) into `tools/wowhead/bis-<date>.json` |
| `node tools/parse-loot.js <date>` | Turns the loot read from Wowhead's raid guides (`tools/wowhead/dump-loot-<date>.json`) into `tools/wowhead/raid-loot-<date>.json` |
| `node tools/gen-bis.js <date>` | Writes `ProblemLootcouncil/Data.lua` from those two files |
| `node mockup/make-icon.js 1` | Writes `mockup/logo.png` and `ProblemLootcouncil/icon.tga` from logo draft 1 |

The checks need the folder `addon/tools` of the Ret Sim addon next to this one, for the Lua runner and the game stand-in.

## Licence

The addon's code is under the MIT licence, see [LICENSE](LICENSE). The best in slot ranks belong to Wowhead and the authors of its guides.
