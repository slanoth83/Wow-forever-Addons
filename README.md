# WoW Forever addons – Slanoth83

Trading, price and quest addons for **World of Warcraft: Forever** (client 1.60, interface 16001).

## Installation

Every addon has its own zip – download only the ones you want:

| Addon | Download |
|---|---|
| WritPrice | [WritPrice.zip](https://github.com/slanoth83/Wow-forever-Addons/raw/main/downloads/WritPrice.zip) |
| WaylaidCrates | [WaylaidCrates.zip](https://github.com/slanoth83/Wow-forever-Addons/raw/main/downloads/WaylaidCrates.zip) |
| MarketHistory | [MarketHistory.zip](https://github.com/slanoth83/Wow-forever-Addons/raw/main/downloads/MarketHistory.zip) (two folders: `MarketHistory` and `MarketHistory_Import` – copy both) |
| HerbPrice | [HerbPrice.zip](https://github.com/slanoth83/Wow-forever-Addons/raw/main/downloads/HerbPrice.zip) |
| QuestPlanner | [QuestPlanner.zip](https://github.com/slanoth83/Wow-forever-Addons/raw/main/downloads/QuestPlanner.zip) (needs the OneForAll addon) |
| QuickBuy | [QuickBuy.zip](https://github.com/slanoth83/Wow-forever-Addons/raw/main/downloads/QuickBuy.zip) |
| EnchantPrices | [EnchantPrices.zip](https://github.com/slanoth83/Wow-forever-Addons/raw/main/downloads/EnchantPrices.zip) (needs the OneForAll addon) |

1. Click the zip link – the download starts.
2. Open the zip and drag the addon folder inside it (e.g. `WritPrice`) to
   `World of Warcraft\_forever_\Interface\AddOns\`
   The result must be `AddOns\WritPrice\WritPrice.toc` – not `AddOns\WritPrice\WritPrice\…`
   (Windows "Extract All" adds an extra folder; if it does, move the inner folder up one level).
3. Restart the game and check in the character screen's **AddOns** list that the addon is enabled.

All addons at once: **Code → Download ZIP**, unzip, and copy the addon folders from inside
`Wow-forever-Addons-main` to the AddOns folder (not the `Wow-forever-Addons-main` folder itself).

Every addon has a `?` / Info button or a command that shows its help.

## Addons

| Addon | What it does | Command |
|---|---|---|
| **WritPrice** | Scans the AH for every Craftsman's Writ and shows which order is the cheapest to complete (writ + order item or its materials). Turn-in zone, continent, flight distance, a drop box for your own writ, sell-or-keep check, a glow and a tag on every writ order item in your bags. | `/writ` |
| **WaylaidCrates** | Which Waylaid Crate gives Merchant's Favor for the least gold. Every fill option, crafting it yourself, a drop box and a sell-or-keep check. | `/crate` |
| **MarketHistory** | Keeps the prices that WritPrice, WaylaidCrates and Auctionator's Full Scan see for good. Market price in item tooltips with the difference to the 3 / 7 / 30 day average, a history window and a price graph (Graph button beside the AH). **Sales**: your own AH sales and purchases from the mail, and estimated sales of everyone from two full AH scans. Shares its data between your WoW accounts. | `/mh` |
| **HerbPrice** | A small window with herb and ore AH prices, most expensive first. The icon switches herbs / ores; views: all, this zone, top 5 and top 10. Your own AH scan or Auctionator's prices. Where each herb / ore grows from Wowhead's WoW Forever node data. | `/hp` |
| **QuestPlanner** | Class quests and dungeon quests with all their pre-quests in one window: status, zone where you get each quest, map buttons, rewards. Faction / race / class filters for planning alts, an **Upgrades** tab with the quests whose rewards are gear upgrades for you, a **BiS** tab: the 6 best items per slot and where each one comes from (drop, quest line, crafting cost), a **Trainers** tab: profession trainers with their ranks, rank books and quests, and the weapon masters, a **Pix Xizzix** tab with the Undermine Trader's items and prices, a **Bag quests** list (every quest that rewards a bag, biggest first), key / attunement / bag icons also on Questie's map, and a Questie-style **quest tracker** that can be hidden and also works in dungeons. Uses OneForAll's quest data (OneForAll must be enabled). | `/qplan`, `/qpt` |
| **QuickBuy** | Buys the cheapest auctions of an item under your max price per unit – click one button (or a key) again and again. Stackable goods: the N cheapest units at once (PRICE → CONFIRM); the server's exact price is checked before buying and nothing over your max is bought. Budget limit and a counter of what you bought. | `/qb` |
| **EnchantPrices** | The 5 best enchants for every gear slot, for any class and spec (OneForAll's stat weights), with the recipe and the price of its materials from Auctionator's scan, how many of each material you have, and Wowhead's WoW Forever picks. Shift-click an enchant: its materials go to an Auctionator shopping list. Uses OneForAll's data. | `/ench` |

WritPrice, WaylaidCrates and MarketHistory work best together, but each addon also works on its own. QuestPlanner and EnchantPrices need the **OneForAll** addon (they read its data).

## Screenshots and usage

### WritPrice – the cheapest Craftsman's Writ orders

![WritPrice](images/writprice.png)

1. Open your profession window once, so the addon learns the materials of the writ recipes.
2. Open the Auction House and press **Scan AH** (or the Writs button beside the AH) – or run **Auctionator's Full Scan**: the writs and prices are taken from it too (`/writ ator` = on / off).
3. Tabs: Journeyman / Expert / Artisan. **Total** = writ + the cheaper way (buy the order item or its materials). Green row = the cheapest order. **Turn-in zone** and **Flight** show where the writ is delivered and how far the nearest flight master is. **Done** shows a ✓ when this character has already completed that writ – writs are one-time quests since 8 December 2026, so done writs are grey, at the bottom and never the cheapest (`/writ done` hides them). The writ's tooltip (bags, AH) also says whether you have completed it.
4. **Drop box** (at the bottom): drag a writ from your bags onto the slot → order item and material prices, turn-in, continent and a **sell or keep** check (5 % AH cut + deposit counted; a swap is suggested only from 10 silver saved).
5. In your bags, every item that a Craftsman's Writ asks for glows light blue and gets a scroll tag, so you see at once when you loot one. Its tooltip shows the writ's tier, turn-in and whether you have that writ.

   <img src="images/writ-glow.png" alt="Writ order item glowing in the bags" width="160">

6. Clicking a row searches the writ (left) or the order item (right) on the AH. The `?` button opens the full help.

### WaylaidCrates – the cheapest Merchant's Favor

![WaylaidCrates](images/waylaidcrates.png)

1. Open the Auction House, pick a tab and press **Scan AH** (All = every crate) – or run **Auctionator's Full Scan**: crate and material prices are taken from it too (`/crate ator` = on / off).
2. **Per favor** = cheapest fill / favor when you already have the crate. **+crate / favor** = buying the crate on the AH too. Green row = the cheapest favor your character can use.
3. The favor number has the crate's quality colour (white 5/10/15, green 10/20/30). **(craft)** = crafting it yourself is cheaper (open your profession windows once).
4. **Drop box**: drag a crate from your bags → every fill option with its price and a sell-or-keep check.
5. **Mine** shows only the crates in your bags.

### MarketHistory – price history, tooltip and graph

Keeps the prices that WritPrice and WaylaidCrates scan, in its own saved file.
- **Auctionator Full Scan** is saved too (if Auctionator is installed): the lowest price and the amount of every item, kept for good. `/mh fullscan` turns it on / off.
- Item tooltips show the market price and its difference to the 3 / 7 / 30 day average (red + = dearer than usual, green − = cheaper).
- The **Graph** button beside the AH draws the price curve of the selected item (drag an item onto the graph or shift-click it).
- `/mh` opens the history window; coin icon on the minimap.

**Sales – what things really sell for**
- **Your own trades**: every "Auction successful" (sold) and "Auction won" (bought) mail is saved once when you open the mailbox – item, amount, price, AH cut and the other player. **My trades** button in the history window (or `/mh trades`; right click on the Scan button).
- **Sold (est.)**: the **Scan** button beside the AH (under Graph, `/mh scan`) runs a full AH scan – Auctionator's Full Scan counts too. Two scans 5 min – 12 h apart are compared: listings (same item, amount and buyout) that disappeared and could not just have expired count as sold. The server hides the sellers, so a cancelled auction looks like a sale – it is an estimate. Shown in item tooltips ("Sold (est.) last 7 days: 34 pcs @ 45s") and as a column in the history window. `/mh autoscan` scans automatically every 5 min while the AH is open.

**Two (or more) WoW accounts**
1. Close WoW.
2. Run `AddOns\MarketHistory\Tools\MergeAccounts.bat` (double-click).
3. Log in with each account: the prices, trades and sales of the other accounts are merged in at login (nothing is added twice, so run it as often as you like). The **MarketHistory Import** addon must be enabled.

### HerbPrice – herb and ore prices

<img src="images/herbprice.png" alt="HerbPrice" align="right" height="420">

- A narrow window: herbs from the most expensive to the cheapest. Hover a row for the name, where the price comes from and where the herb grows.
- The icon at the top left switches **herbs / ores**.
- View button: **All → This zone → Top 5 → Top 10** (right click goes back).
- Prices: your own AH scan (the scan button shows while the AH is open) or Auctionator's last scan.
- Clicking a row searches the herb on the AH.

<br clear="right">

### QuestPlanner – class and dungeon quests with their pre-quests

Needs **OneForAll** (it reads OneForAll's dungeon, quest chain, class quest and Armory data; OneForAll itself is not changed, so its updates bring new quests here automatically).

![QuestPlanner – a dungeon's quests and the Info panel](images/questplanner.png)

1. Open it with the minimap icon (book) or `/qplan`. **Info** (next to the X) opens the full instructions.
2. **Quests tab**, left list: **For my level** (open dungeon quests for your level and the class quest chains you can do now), your class's quest chains (Bear Form, Voidwalker, Defensive Stance …), **All class quests**, and every dungeon by level – level colour shows if it fits you, `2/7` = done / quests for you, green `!` = a quest is ready to turn in.
3. Every quest row shows its status (**Turn in!**, In log, Pre-quest in log, Available, Pre-quest first, Level X, Done …) and the **zone** where you get it – or `pre: Zone` when a pre-quest has to be done first.
4. Click a quest: starts / turn in with **Map** buttons (Shift + click = the quest link in chat), objective, notes, rewards (tooltips, shift-click links) and the **pre-quest chain** in order with where to get every step (done / in log / next / open).

![QuestPlanner – Scarlet Monastery Library with the filters](images/questplanner-dungeon.png)

5. **Faction / Race / Class** filters at the top: show the quests of another faction, race or class (e.g. to plan an alt); **My character** goes back. *Only matching quests* hides the rest, *Hide completed* hides done quests, and *Search* finds quests and dungeons by name.

![QuestPlanner – Upgrades tab](images/questplanner-upgrades.png)

6. **Upgrades tab**: the quests whose rewards OneForAll's Armory (Suggested) values as an **upgrade** for your gear and spec – only blue (or better) items, and rings, necks and trinkets of any quality. Each reward shows its slot and `+x%` of your whole gear; left: all slots or one slot with the number of upgrades. Sorted by the best upgrade, quests up to 3 levels above you.
![QuestPlanner – BiS tab](images/questplanner-bis.png)

7. **BiS tab**: OneForAll's BiS lists (wowtbc.gg WoW Forever, Pre Raid) – the 6 best items of every slot for any class and spec (your own spec at first), `*BiS*` = the list's pick. Under each item where it comes from: **Drop** (dungeon – boss, Map = entrance), the **quest** with its status and zone (click it for the whole quest line with every pre-quest), **Crafted** (profession, skill and the material cost, with the AH price of the item to compare), world drop, reputation or set. Items OneForAll has no source for (Forever's new class sets, rings, trinkets, relics) use QuestPlanner's own Wowhead data: the vendor of your faction with the price, Anthion's Parting Words for the level 58 set pieces, or the drop. Click an item for the recipe and every material with its price. On the right your upgrade %, *equipped* or *in bags*.
![QuestPlanner – Trainers tab, weapon masters](images/questplanner-trainers.png)

8. **Trainers tab** (no recipes): every profession (yours first, with your skill) – the ranks Apprentice to Artisan with skill cap, price and the skill / level they need; Cooking, First Aid and Fishing's **Expert book** with the vendors who sell it and the **Artisan quest** with its status and giver; specialization quests (Armorsmith / Weaponsmith) when OneForAll has them; and every trainer of your faction **grouped by the rank they teach – Journeyman, Expert, Artisan** (each group opens / closes with +/-), with zone and town (e.g. *Swamp of Sorrows – Stonard*), coordinates and a Map button (your zone first). **Weapon masters**: the weapon skills each one teaches with the price (10 silver, Polearms 1 gold from level 20) – green = your class can learn it and you don't know it yet; at the top every skill you can still learn, where, and the total cost.

10. **Pix Xizzix tab**: what Pix Xizzix, the Undermine Trader in Booty Bay, sells for Tarnished Undermine Real – trinkets (125), belts (100), rings and cloaks (75), relics (50), flask recipes, Molten Core materials and emblems. Your class only or all classes; *BiS* when the item is in your class's BiS lists, the price in green when you have enough Reals, your upgrade %.

9. **Quest tracker** (Questie style, `/qpt` or Shift + click the minimap icon): the quests in your quest log that QuestPlanner lists – class quests, dungeon quests and their pre-quests (`/qpt planner` = every quest) – with their objectives, grouped by zone (your zone first), done quests with where to turn them in. Shown everywhere – also in dungeons and raids. Click a quest to open / close its objectives, Shift + click = link, Ctrl + click = quest log, right click = turn-in NPC on the map, Alt + click = stop tracking it. Quests that need an item used get a **quest item button** on their left (click = use; the game's quest item or Questie's data). Drag the header to move it, right click locks it, `-` minimizes and `x` hides it. `/qpt zone` only your zone, `/qpt blizz` Blizzard's own tracker on / off (hidden while this one is shown).

### QuickBuy – buy everything under your price, one click at a time

<img src="images/quickbuy.png" alt="QuickBuy and its help" align="right" height="460">

1. Open the Auction House and click the **Buy** button (coin) beside it.
2. Shift-click an item (bags, AH list, chat) or drag it onto the **Item** box, write the **max price per unit** (`5s10c`, `1g2s` or `5.1` = silver) and press Enter.
3. Select the item in the list and click the big button again and again:
   - **Search** → **PRICE 60 x Runecloth @ 4s 95c** (stackable goods: the N cheapest units under your max) → **CONFIRM** = buy.
   - Other items (gear etc.): **BUY** = one auction per click at its listed buyout.
   - **None under …** = nothing cheap enough is listed; click to search again.
4. Safety: the server's exact price is checked before CONFIRM and again right before buying. If it is over your max, or your gold / budget is not enough, the purchase is cancelled – **NOT bought** in red in chat. Your own auctions are never bought.
5. **Budget in gold** limits what the counter may spend (0 = no limit); **Reset counter** starts again from 0.
6. A key works too: Key Bindings → AddOns → QuickBuy → *Buy next cheap auction*. `/qb buy` does the same in a macro.

The game allows buying only from a real click or key press, so every purchase needs its own click – searching runs by itself. The `?` button shows the help.

<br clear="right">

### EnchantPrices – the best enchants and what they cost

![EnchantPrices with its help](images/enchantprices.png)

Needs **OneForAll** (enchants, recipes and stat weights); prices come from **Auctionator**'s last scan.

1. Open it with the minimap icon or `/ench`. The `?` button opens the help.
2. Pick a **class** (icons at the top) and a **spec** (buttons under them) – your own at first.
3. Click a **slot** on the left (your equipped item's icon; 1H / 2H / Sh / OH = one-hand, two-hand, shield, off-hand): its 5 best enchants by stat value with the spec's weights. **Green** = the best; **Wowhead #n** = Wowhead's WoW Forever guide recommends it for this spec; blue **WH** rows = a Wowhead pick that is not in the top 5 by stats.
4. Each row: the stats, the profession and skill (or the quest / reputation for arcanums and librams – "not crafted"), the material price and the value.
5. Hover a row: the recipe, every material with its AH price and how many you have (bags and bank, green number).

![EnchantPrices – materials to Auctionator](images/enchantprices-tooltip.png)

6. **Shift-click** a row: its materials go to the Auctionator shopping list **Enchant Mats** (again = more of them) – open Auctionator's Shopping tab and search the list. **Clear mats** (or `/ench clearmats`) empties it.

`/ench minimap` – minimap icon on / off, `/ench lock` – lock the icon. `*` = a material has no price yet: scan the AH with Auctionator.

## Changelog

Every update is listed here, newest first.

### 2026-12-18 (later)
- **EnchantPrices 0.6.1** – added to the repository: the 5 best enchants for every gear slot, for any class and spec (OneForAll's stat weights), recipes and material prices from Auctionator's scan, the materials you have (bags and bank), Wowhead's WoW Forever picks (Wowhead #n / WH rows), Shift-click = materials to the Auctionator list "Enchant Mats", `?` help, minimap icon. Needs OneForAll.
- **QuickBuy 0.3** – new addon: buys the cheapest auctions of an item under your max price per unit with one button (or a key / `/qb buy`) clicked again and again. Works with WoW Forever's AH: stackable goods are bought as the N cheapest units at once (PRICE → CONFIRM, the server's exact price is checked and nothing over your max is bought), other items one auction per click. Item list with max prices (shift-click or drag an item), budget limit, bought counter, `?` help, Buy button beside the AH under MarketHistory's Scan button.

### 2026-12-18
- **WritPrice 0.8** – updated for the 8 December 2026 hotfix (Craftsman's Writs are now **one-time quests**): the Today column is now **Done** (completed by this character, from the game's quest flag and your own turn-ins after the hotfix). Done writs are grey, sorted last and never the cheapest; `/writ done` hides them. The drop box says **SELL IT** for a writ you have already completed and never suggests a done writ as a swap. Writ tooltips show *Already completed* / *Not completed yet* and the new rewards (Journeyman 175 rep / up to 1g, Expert 225 / 2g 50s, Artisan 300 / 6g).
- **WaylaidCrates 0.3.3** – help: the new one-time quest *You're Hired!* (3 more crates: +25 Merchant's Favor) and the crate tier fix for cloth and Gold Power Cores. Merchant's Favor per crate is unchanged (checked).

### 2026-12-03
- **MarketHistory 0.4.1** – full scans every **5 minutes** (WoW Forever allows it; the Scan button says when the server didn't answer). **Two accounts**: `Tools\MergeAccounts.bat` (WoW closed) shares prices, trades and sales between your accounts; the new **MarketHistory_Import** addon carries them and MarketHistory merges them at login. MarketHistory.zip now holds both folders.
- **MarketHistory 0.4** – **sales**:
  - **Your own trades** from the AH mail ("Auction successful" / "Auction won"): item, amount, price, AH cut and the other player, saved once. New **My trades** window (`/mh trades`) with the last 30 days' totals; `/mh mail` shows the raw mail data.
  - **Estimated sales of everyone**: new **Scan** button beside the AH (`/mh scan`) – a full AH scan; Auctionator's Full Scan counts too. Two scans are compared and listings that disappeared without expiring count as sold. Item tooltips show "Sold (est.)" and your last sale / purchase; the history window has a **Sold (est.) @ price** column. `/mh autoscan` scans automatically while the AH is open.
  - The full scan also goes into the price history.

### 2026-12-01 (later)
- **QuestPlanner 0.8** – **Bag quests**: a new list on the Quests tab (under For my level) with every quest that rewards a bag, biggest first – Top of the Post (Hyjal Postal Satchel, 18 slots), Red Bag Blues and You Are Rakh'likh, Demon (16), Cortello's Riddle (14) … – with status and pre-quests, plus the other big bags (Barkskin Satchel, Supply Bag, Thawpelt Sack, Darkmoon Storage Box). Bag quests and their pre-quests get a bag icon in the lists, the tracker and on Questie's map.
- **QuestPlanner 0.7** – key, attunement and bag quests in **Questie** (when installed): their quest giver gets a key / dungeon portal / bag icon on the world map and minimap instead of the "!", the turn-in "?" a small icon in its corner, and Questie's tracker shows the icon before the name. They are shown even when Questie's dungeon, raid or low level filters would hide them. Questie itself is not changed (new file `QuestieIcons.lua`).

### 2026-11-30 (later)
- **HerbPrice 0.7** – the **This zone** view knows where every herb and ore grows also in zones QuestieDB has no nodes for (e.g. Un'Goro Crater): zones now come from GatherMate2's WoW Forever node data (Wowhead) and QuestieDB; Pyrite, Bauxite and Pitchblende count the veins they come from.

### 2026-12-02
- **WritPrice 0.7.3 / WaylaidCrates 0.3.2** – prices from Auctionator's Full Scan work again: many AH items had no name loaded yet, so the scan counted as partial ("Last scan" didn't change and old prices stayed). The items are now matched by item ID, so a name that isn't loaded doesn't matter, and every Full Scan updates "Last scan". `/writ debug` / `/crate debug` show how many items the scan had.

### 2026-12-01
- **WaylaidCrates 0.3.1 / WritPrice 0.7.2** – Auctionator's scan now updates **every** crate and writ price: a scan with a few item names not loaded yet counted as partial before, so crates no longer on the AH kept their old price and "Last scan" didn't change. Items whose name didn't load keep their old price.
- **WritPrice 0.7.1** – fix: right-clicking a bag item no longer gives "WritPrice attempted to call a forbidden function" (the glow and tag no longer write into Blizzard's bag buttons).
- **QuestPlanner 0.6.3** – raid attunement quests use the map's dungeon portal icon.
- **QuestPlanner 0.6.2** – the key and attunement quests are in their dungeon's quest list with their icon: The Key to Scholomance (Scholomance), Dark Iron Legacy (Blackrock Depths), Drakefire Amulet / Blood of the Black Dragon Champion (Onyxia's Lair) – click one for its whole quest chain. Dalaran's Heart of Disruption and the Seal of Ascension were already there and now have the icon.
- **QuestPlanner 0.6.1** – key and attunement quests stand out: a **key** icon for dungeon key quests (Dalaran Sewer Key, Seal of Ascension, Skeleton Key, Shadowforge Key) and the map's **dungeon portal** icon for raid attunement (Onyxia's Lair – Drakefire Amulet), on the quest, every step of its chain and in the tracker; the details / tooltip say what it unlocks. These chains are also shown in the tracker. Quest lists from Wowhead WoW Forever.

### 2026-11-30
- **QuestPlanner 0.6** – new **Pix Xizzix** tab: the Undermine Trader's (Booty Bay) trinkets, rings, cloaks, belts, relics and other goods with their price in Tarnished Undermine Real (green when you have enough), *BiS* for your class and your upgrade %; your class only or all classes, by item group.
- **QuestPlanner 0.5.2** – Tracker lists only QuestPlanner's own quests: class quests, dungeon quests and every pre-quest of them (`/qpt planner` switches to every quest of the quest log and back).
- **QuestPlanner 0.5.1** – Tracker: **quest item buttons** – when a quest needs an item used and it is in your bags, a button left of the quest uses it (Blizzard's quest item, else Questie's data: the item the quest gives, required items, objective items). In combat the buttons stay put and update after the fight.
- **QuestPlanner 0.5** – new **quest tracker** (Questie style, `/qpt`): every quest of your quest log with its objectives grouped by zone, your zone first, turn-in NPC for done quests (right click = map). Works in dungeons and raids too; minimize (`-`), hide (`x`, `/qpt` or Shift + click the minimap icon shows it again), move and lock; Blizzard's own tracker is hidden while it is shown (`/qpt blizz`).
- **QuestPlanner 0.4.5** – BiS tab: Pix Xizzix's prices in Tarnished Undermine Real (belts 100, rings and cloaks 75, relics 50, trinkets 125).
- **QuestPlanner 0.4.4** – BiS tab: sources from Wowhead (new file `BisSources.lua`) for the BiS items OneForAll's item data doesn't cover – all 109 BiS picks that had no source now have one: Forever's class sets (vendor Deliana in Ironforge / Mokvar in Orgrimmar with the price, plus Anthion's Parting Words for the level 58 pieces), the new level 60 rings, cloaks, trinkets, relics and belts (vendor Pix Xizzix, Booty Bay) and a few drops and quests. OneForAll's own files are not changed.
- README: screenshots of QuestPlanner's BiS and Trainers tabs.
- **QuestPlanner 0.4.3** – Weapon masters: every weapon skill shows its price, also the ones you already know or your class can't use (grey).
- **QuestPlanner 0.4.2** – Weapon masters: the training price beside every weapon skill (10 silver, Polearms 1 gold and level 20), what you can learn at each master and its cost ("yours here"), and a new **You can still learn** list: every weapon skill your class doesn't know yet, which masters teach it and the total cost.
- **QuestPlanner 0.4.1** – Trainers tab: trainers grouped by the rank they teach (Journeyman, Expert, Artisan, then Apprentice only) with +/- to open and close every group and the whole list; the town beside the zone (e.g. Swamp of Sorrows – Stonard, Stranglethorn Vale – Booty Bay); opens on your own profession. **Quest links**: Shift + click any quest (every tab) puts its link in chat.
- **QuestPlanner 0.4** – new **Trainers** tab: profession trainers of your faction (your zone first) with the highest rank each teaches, rank prices and requirements, Expert rank books with their vendors, Artisan rank quests with status and giver, Blacksmithing specialization quests, and the weapon masters with the weapon skills they teach (learnable / known for your class). No recipes.
- **QuestPlanner 0.3** – new **BiS** tab: OneForAll's Pre Raid BiS lists, the 6 best items per slot for any class and spec, and where each comes from – boss drop with Map button, the quest with its status, zone and whole quest line, crafted items with the material cost (recipe and every material with its price), world drop / reputation / set with the AH price. Upgrade %, equipped and in bags for your own class.
- **QuestPlanner 0.2** – new addon: class and dungeon quests with their pre-quests in one window, built on OneForAll's quest data.
  - Quests tab: For my level, class quest chains, all class quests and every dungeon with done / total counts.
  - Every quest: status, the zone where you get it (or the pre-quest's zone), Map buttons, rewards and the full pre-quest chain.
  - Faction / race / class filters (plan an alt), Only matching quests, Hide completed, search.
  - **Upgrades** tab: quests whose rewards are upgrades for you according to OneForAll's Armory – blue items, rings, necks and trinkets, with the upgrade % per slot.
  - Info button with the full instructions (`/qplan help`), minimap icon (drag / right click locks), solid black window.

### 2026-11-29
- **WritPrice 0.7 / WaylaidCrates 0.3** – prices from **Auctionator's Full Scan**: when Auctionator finishes a scan, the writs, order items, crates and materials get their prices from it (no need to scan twice). New `/writ ator` and `/crate ator` (on / off).
- **MarketHistory 0.3.1** – fix: Lua error when opening the Auction House ("attempt to call a nil value").
- **MarketHistory 0.3** – saves **Auctionator's Full Scan** (and Auctionator's other AH scans): lowest price and amount of every item go into the permanent history, so tooltips and the graph have data for every item on the AH. New `/mh fullscan` (on / off).
- README: new WritPrice screenshot with the Today column.
- **WritPrice 0.6** – new **Today** column: a ✓ when this character has turned that writ quest in since the daily reset (also uses the game's quest-completed flag). The row tooltip says "Today: turned in today" or "not done yet".
- **Separate downloads**: every addon has its own zip (`downloads/`), linked under Installation.
- README: screenshot of a writ order item glowing in the bags.
- **Repository created** with WritPrice, WaylaidCrates, MarketHistory and HerbPrice, README with screenshots and usage (English).
- **WritPrice 0.5**
  - Every item that a Craftsman's Writ asks for now **glows light blue and gets a scroll tag** in your bags, so you see at once when you loot one (before: only the items of your own writs glowed).
  - The glow is drawn with plain textures (it didn't show on the Forever client); new `/writ glow debug`.
  - Writ tooltip and drop box show the **continent** of the turn-in (Kalimdor / Eastern Kingdoms).
  - Item tooltip of order items: tier, profession, turn-in, continent, "You have this writ" or the writ's AH price.
  - The `?` button opens a scrollable **help window** (help rewritten and checked against the code).
- **WaylaidCrates 0.2** – scrollable help window, help rewritten.
- **MarketHistory 0.2** – `?` help buttons in the history window and the price graph.

### 2026-11-28
- **WritPrice / WaylaidCrates**: **drop box** under the window – drag a writ or crate from your bags to see its material prices; every line searches the AH.
- **Sell or keep** check in the drop box: selling yours (5 % AH cut + deposit counted) and buying another is suggested only from 10 silver saved (`/writ ah`, `/writ minprofit`, same for `/crate`).
- **MarketHistory 0.1**: permanent price history of every scan, market price ±% (3 / 7 / 30 days) in item tooltips (Auctionator as fallback), history window, minimap icon, **price graph** with the Graph button beside the AH (drag, shift-click or click an item to graph it).

### 2026-11-25
- **WaylaidCrates 0.1**: cheapest gold per Merchant's Favor for every Waylaid Crate, all fill options, crafting from your own recipes, favor by crate quality (white / green), Artisan crates hidden until they are in the game.

## Notes

- The addons are made for the WoW Forever client and are not tested on other versions.
- Prices come from your own AH scans; Merchant's Favor amounts are based on player reports.
- Feedback and bugs: the **Issues** tab on GitHub.
