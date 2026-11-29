# WoW Forever addons – Slanoth83

Trading and price addons for **World of Warcraft: Forever** (client 1.60, interface 16001).

## Installation

Every addon has its own zip – download only the ones you want:

| Addon | Download |
|---|---|
| WritPrice | [WritPrice.zip](https://github.com/slanoth83/Wow-forever-Addons/raw/main/downloads/WritPrice.zip) |
| WaylaidCrates | [WaylaidCrates.zip](https://github.com/slanoth83/Wow-forever-Addons/raw/main/downloads/WaylaidCrates.zip) |
| MarketHistory | [MarketHistory.zip](https://github.com/slanoth83/Wow-forever-Addons/raw/main/downloads/MarketHistory.zip) |
| HerbPrice | [HerbPrice.zip](https://github.com/slanoth83/Wow-forever-Addons/raw/main/downloads/HerbPrice.zip) |

1. Click the zip link – the download starts.
2. Open the zip and drag the addon folder inside it (e.g. `WritPrice`) to
   `World of Warcraft\_forever_\Interface\AddOns\`
   The result must be `AddOns\WritPrice\WritPrice.toc` – not `AddOns\WritPrice\WritPrice\…`
   (Windows "Extract All" adds an extra folder; if it does, move the inner folder up one level).
3. Restart the game and check in the character screen's **AddOns** list that the addon is enabled.

All addons at once: **Code → Download ZIP**, unzip, and copy the addon folders from inside
`Wow-forever-Addons-main` to the AddOns folder (not the `Wow-forever-Addons-main` folder itself).

Every addon has a `?` button or a command that shows its help.

## Addons

| Addon | What it does | Command |
|---|---|---|
| **WritPrice** | Scans the AH for every Craftsman's Writ and shows which order is the cheapest to complete (writ + order item or its materials). Turn-in zone, continent, flight distance, a drop box for your own writ, sell-or-keep check, a glow and a tag on every writ order item in your bags. | `/writ` |
| **WaylaidCrates** | Which Waylaid Crate gives Merchant's Favor for the least gold. Every fill option, crafting it yourself, a drop box and a sell-or-keep check. | `/crate` |
| **MarketHistory** | Keeps the prices that WritPrice, WaylaidCrates and Auctionator's Full Scan see for good. Market price in item tooltips with the difference to the 3 / 7 / 30 day average, a history window and a price graph (Graph button beside the AH). | `/mh` |
| **HerbPrice** | A small window with herb and ore AH prices, most expensive first. The icon switches herbs / ores; views: all, this zone, top 5 and top 10. Your own AH scan or Auctionator's prices. | `/hp` |

WritPrice, WaylaidCrates and MarketHistory work best together, but each addon also works on its own.

## Screenshots and usage

### WritPrice – the cheapest Craftsman's Writ orders

![WritPrice](images/writprice.png)

1. Open your profession window once, so the addon learns the materials of the writ recipes.
2. Open the Auction House and press **Scan AH** (or the Writs button beside the AH) – or run **Auctionator's Full Scan**: the writs and prices are taken from it too (`/writ ator` = on / off).
3. Tabs: Journeyman / Expert / Artisan. **Total** = writ + the cheaper way (buy the order item or its materials). Green row = the cheapest order. **Turn-in zone** and **Flight** show where the writ is delivered and how far the nearest flight master is. **Today** shows a ✓ when this character has already turned that writ in since the daily reset.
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

### HerbPrice – herb and ore prices

<img src="images/herbprice.png" alt="HerbPrice" align="right" height="420">

- A narrow window: herbs from the most expensive to the cheapest. Hover a row for the name, where the price comes from and where the herb grows.
- The icon at the top left switches **herbs / ores**.
- View button: **All → This zone → Top 5 → Top 10** (right click goes back).
- Prices: your own AH scan (the scan button shows while the AH is open) or Auctionator's last scan.
- Clicking a row searches the herb on the AH.

<br clear="right">

## Changelog

Every update is listed here, newest first.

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
