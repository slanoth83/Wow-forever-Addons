-- QuestPlanner - help panel (Info button / "/qplan help")
-- Opens beside the main window; click Info again or the X to close it.

local _, ns = ...

local Y = "|cffffd100"   -- heading colour
local G = "|cff9d9d9d"   -- grey
local R = "|r"

local function col(hex, t) return "|cff" .. hex .. t .. R end

local HELP = table.concat({
  Y .. "QuestPlanner" .. R,
  "Class quests and dungeon quests with their pre-quests in one window. All quest data comes from the OneForAll addon (it must be enabled). QuestPlanner does not change OneForAll, so OneForAll updates bring new quests here automatically.",
  "",
  Y .. "Tabs" .. R,
  "- " .. col("ffffff", "Quests") .. ": class and dungeon quests (below).",
  "- " .. col("ffffff", "Upgrades") .. ": quests whose rewards are gear upgrades for you (see Upgrades tab).",
  "- " .. col("ffffff", "BiS") .. ": the best items per slot for a class and spec, and where each one comes from (see BiS tab).",
  "- " .. col("ffffff", "Pix Xizzix") .. ": what the Undermine Trader in Booty Bay sells for Tarnished Undermine Real.",
  "- " .. col("ffffff", "Trainers") .. ": where to train your professions and weapon skills (see Trainers tab).",
  "- " .. col("ffffff", "Info") .. " (next to the X): these instructions.",
  "",
  Y .. "Left list (Quests tab)" .. R,
  "- " .. col("ffffff", "For my level") .. ": open dungeon quests for your level, grouped by dungeon, and the class quest chains you can do now with their next step.",
  "- " .. col("ffffff", "<Class> quests") .. ": the important class quest chains (Bear Form, Voidwalker, Defensive Stance ...). The number is the level; " .. col("40ff40", "done") .. " = finished, " .. col("ffd100", "log") .. " = a step is in your quest log, red = level too low.",
  "- " .. col("ffffff", "All class quests") .. ": every class quest, by required level.",
  "- " .. col("ffffff", "Dungeons") .. ": sorted by level. Level colour: " .. col("40ff40", "green") .. " = your level, " .. col("ff9933", "orange") .. " = a little high, " .. col("ff5050", "red") .. " = too high, " .. col("9d9d9d", "grey") .. " = too low. " .. col("aaaaaa", "2/7") .. " = quests done / quests for you, " .. col("40ff40", "!") .. " = a quest is ready to turn in.",
  "",
  Y .. "Quest rows" .. R,
  "[level] name  (A) / (H) = Alliance / Horde only, purple text = class quest.",
  "On the right: the zone where you get the quest, then its status. When a pre-quest is needed first, the zone is the pre-quest's (" .. col("ff9933", "pre:") .. " Zone). \"(drop)\" = the quest starts from an item that drops in that dungeon.",
  "Status:",
  "- " .. col("40ff40", "Turn in!") .. "  every objective done, go and turn it in",
  "- " .. col("ffd100", "In log") .. "  in your quest log",
  "- " .. col("40e0d1", "Pre-quest in log") .. "  you are doing a pre-quest of it",
  "- " .. col("ffffff", "Available") .. "  you can take it now",
  "- " .. col("ff9933", "Pre-quest first") .. "  do the pre-quest under the name first",
  "- " .. col("ff5252", "Level X") .. "  you need level X",
  "- " .. col("808080", "Done") .. ",  " .. col("737373", "No longer available") .. " (another quest closed it),  " .. col("737373", "Filtered out") .. " (not for the faction / race / class chosen)",
  "",
  Y .. "Quest details (click a quest)" .. R,
  "Level, starts, turn in, objective, notes, rewards and the pre-quests. " .. col("ffffff", "Map") .. " shows the place on the world map. " .. col("ffffff", "Shift + click a quest") .. " = its link in chat (on every tab).",
  "Rewards: mouse over = tooltip, Shift + click = link in chat, Ctrl + click = try it on.",
  "Pre-quests are listed in order with where to get them:",
  "- " .. col("40ff40", "done") .. ",  " .. col("ffd100", "in log") .. ",  " .. col("ffffff", "next") .. " = the step to take now,  " .. col("ff9933", "open") .. " = later step,  " .. col("9d9d9d", "optional") .. " = a lead-in you can skip,  " .. col("808080", "not needed") .. " = another version of it is done.",
  "",
  Y .. "Class quest chains" .. R,
  "Every quest of the chain in order (indented = comes later). " .. col("ffffff", ">>") .. " marks the quest to take next. \"needs:\" = a pre-quest from outside the chain. A chain can list versions for other starting zones - doing one of them is enough.",
  "",
  Y .. "Key, attunement and bag quests" .. R,
  "|TInterface\\Icons\\INV_Misc_Key_03:14:14|t = a dungeon key quest (Dalaran Sewer Key, Seal of Ascension, Skeleton Key, Shadowforge Key) and the dungeon portal |A:Dungeon:16:16|a = a raid attunement (Onyxia's Lair: Drakefire Amulet) - the quest that gives it and every step of its chain. The key quests are also in their dungeon's quest list (Scholomance, Blackrock Depths, Onyxia's Lair, City of Dalaran, Blackrock Spire). Shown before the quest name in the lists, the pre-quest steps and the tracker; the quest's details and the tracker's tooltip say what it unlocks. Quest lists: Wowhead WoW Forever.",
  "- |TInterface\\Icons\\INV_Misc_Bag_08:14:14|t = a " .. col("66ccff", "bag quest") .. " (the quest and its pre-quests). " .. col("ffffff", "Bag quests") .. " on the left (Quests tab) lists every quest that rewards a bag, biggest first - e.g. Top of the Post (Hyjal Postal Satchel, 18 slots), Red Bag Blues and You Are Rakh'likh, Demon (16), Cortello's Riddle (14) - with their status and pre-quests, and the other big bags (Barkskin Satchel from Mount Hyjal's vendor, Supply Bag ...).",
  "- " .. col("ffffff", "Questie") .. " (when installed): on the world map and minimap the quest giver of these quests has the key / dungeon portal / bag icon instead of the \"!\", the turn-in \"?\" a small key / portal in its corner, and Questie's tracker shows the icon before the quest name. Their icons are shown even when Questie's dungeon, raid or low level quest filters would hide them. Questie itself is not changed.",
  "",
  Y .. "Upgrades tab" .. R,
  "Quests whose rewards are an upgrade for your character, as OneForAll's Armory (Suggested) values them with your spec's stat weights against the gear you wear. Only blue (or better) items, and rings, necks and trinkets of any quality.",
  "- Left: All slots or one slot, with the number of upgrades.",
  "- Each quest shows its zone and status like on the Quests tab; under it the reward items with the slot and the upgrade " .. col("40ff40", "+x%") .. " (of your whole gear, the same number as in the Armory and the item tooltips). " .. col("40ff40", "new slot") .. " = nothing worn there. " .. col("ff5050", "lvl X") .. " = the item needs a higher level.",
  "- Sorted by the best upgrade. Done quests are left out; quests up to 3 levels above you are shown.",
  "- Always your own character: the Faction / Race / Class filters are greyed out here. \"Loading item data\" = the game is still sending item info; the list fills in by itself.",
  "",
  Y .. "BiS tab" .. R,
  "OneForAll's BiS lists (wowtbc.gg WoW Forever, Pre Raid): the 6 best items of every slot - " .. col("ffd100", "*BiS*") .. " = their pick, then the alternatives in their order.",
  "- Left: the spec (your talent spec at first), All slots or one slot, and the class (any class - plan an alt).",
  "- Each item: rank, required level (red when too high) and on the right your upgrade " .. col("40ff40", "+x%") .. ", " .. col("40ff40", "equipped") .. " or " .. col("ffd100", "in bags") .. " (only for your own class).",
  "- Under it where it comes from: " .. col("ffd100", "Drop") .. " (dungeon - boss, Map = entrance), the " .. col("ffd100", "quest") .. " with its status and zone (click it: the whole quest line with every pre-quest), " .. col("ffd100", "Crafted") .. " (profession, skill and the material cost), " .. col("ffd100", "World drop") .. ", reputation or set - with the AH price when known.",
  "- Items that OneForAll has no source for (Forever's new class sets, rings, trinkets, relics...) use QuestPlanner's own Wowhead data, marked " .. col("666666", "(Wowhead)") .. ": the vendor of your faction with the price (Pix Xizzix in Booty Bay: Tarnished Undermine Real), Anthion's Parting Words for the level 58 set pieces, or the drop.",
  "- Click an item: details - for crafted items the recipe and every material with its price (vendor / AH / guess; OneForAll's Skill-Up prices, best with Auctionator scans).",
  "- Shift + click an item = link in chat, Ctrl + click = try it on.",
  "",
  Y .. "Trainers tab" .. R,
  "Where to train - no recipes. Trainers of your own faction; " .. col("40ff40", ">") .. " = in your zone (listed first).",
  "- Left: every profession (yours first, with your skill) and the weapon masters.",
  "- " .. col("ffd100", "Ranks") .. ": Apprentice to Artisan with the skill cap, the trainer's price and the skill / level it needs (" .. col("40ff40", "learned") .. " when you have it). Cooking, First Aid and Fishing: Expert comes from a " .. col("ff9933", "book") .. " (shown with the vendors who sell it) and Artisan from a " .. col("ff9933", "quest") .. " (the quest row: status, zone, click for details and pre-quests, and its giver with a Map button).",
  "- " .. col("ffd100", "Specialization quests") .. " (Blacksmithing: Armorsmith / Weaponsmith) when OneForAll's quest data has them.",
  "- " .. col("ffd100", "Trainers") .. ": grouped by the highest rank they teach - " .. col("ffffff", "Journeyman, Expert, Artisan") .. " (then Apprentice only, closed). Click a group (or the Trainers heading) to open / close it with +/-. Each trainer: name, title, zone and town (e.g. Swamp of Sorrows - Stonard), coordinates and a Map button; your zone first. Search filters by trainer name, zone or town.",
  "- " .. col("ffd100", "Weapon masters") .. ": every weapon master of your faction and the weapon skills they teach - " .. col("40ff40", "green") .. " = your class can learn it and you don't know it yet, white = known, grey = not for your class. The price beside every skill - grey when known or not for your class - (10 silver, Polearms 1 gold from level 20; a good reputation with the city makes it a little cheaper), what you can learn at each master (\"yours here\") and at the top " .. col("ffd100", "You can still learn") .. ": every skill your class can still learn, where, and the total.",
  "",
  Y .. "Pix Xizzix tab" .. R,
  "Pix Xizzix <Undermine Trader> in Booty Bay sells for " .. col("ffffff", "Tarnished Undermine Real") .. ": trinkets 125, belts 100, rings and cloaks 75, relics 50 (and flask recipes, Molten Core materials, emblems). Prices from Wowhead.",
  "- Left: your class only (class belts and relics of other classes hidden) or all classes, and the item group.",
  "- Each item: " .. col("ffd100", "*BiS*") .. " when it is in your class's BiS lists, the class it is for, the price (" .. col("40ff40", "green") .. " = you have enough Reals, red = not yet) and your upgrade % (OneForAll's Armory). The top line shows how many Reals you have.",
  "- Shift + click = link, Ctrl + click = try it on.",
  "",
  Y .. "Quest tracker" .. R,
  "A Questie-style tracker beside the screen: the quests in your quest log that QuestPlanner lists - class quests, dungeon quests and their pre-quests (" .. col("ffffff", "/qpt planner") .. " = every quest) - with their objectives (" .. col("40ff40", "green") .. " = done), grouped by zone - your zone first. Shown everywhere, also in dungeons and raids. Done quests show where to turn them in.",
  "- Click a quest: objectives open / closed (closed shows 1/2).  Shift + click: link in chat.  Ctrl + click: open it in the quest log.",
  "- Right click a quest: the turn-in NPC on the map (the quest giver while it isn't done).  Alt + click: stop tracking it.",
  "- " .. col("ffd100", "Quest items") .. ": when a quest needs an item used (the item it gives you, or one to use on an objective) and it is in your bags, its button is left of the quest - click it to use it. Items come from the game and Questie's data. In combat the buttons stay where they are and update when the fight ends.",
  "- Header: drag = move, right click = lock, " .. col("ffffff", "-") .. " = minimize, " .. col("ffffff", "x") .. " = hide. Mouse wheel scrolls a long list.",
  "- /qpt  show / hide (or Shift + click the minimap icon, /qplan tracker).  /qpt zone  only your zone.  /qpt lock.  /qpt reset  position.  /qpt all  track every quest again.  /qpt blizz  Blizzard's own tracker on / off (hidden while this one is shown).",
  "",
  Y .. "Filters (top)" .. R,
  "- " .. col("ffffff", "Faction / Race / Class") .. ": whose quests to show - yours (Mine) or another, e.g. to plan an alt. Picking a race also sets its faction. Done / in log / level are always your own character's.",
  "- " .. col("ffffff", "My character") .. ": back to your own faction, race and class.",
  "- " .. col("ffffff", "Only matching quests") .. ": hides quests that don't fit the filters (off: they are shown grey).",
  "- " .. col("ffffff", "Hide completed") .. ": hides done quests.",
  "- " .. col("ffffff", "Search") .. ": quest and dungeon names (Esc clears).",
  "",
  Y .. "Minimap icon and commands" .. R,
  "Left click: show / hide.  Shift + click: quest tracker on / off.  Right click: lock / unlock.  Drag: move.",
  "/qplan  show / hide",
  "/qplan help  these instructions",
  "/qplan minimap  minimap icon on / off",
  "/qplan lock  lock / unlock the icon",
  "/qplan tracker or /qpt  quest tracker on / off",
  "Esc closes the window.",
  "",
  G .. "Author Slanoth83. Quest data: OneForAll (Smoergi) / QuestieDB." .. R,
}, "\n")

local panel

local function create(parent)
  panel = CreateFrame("Frame", "QuestPlannerHelp", parent, "BackdropTemplate")
  panel:SetSize(360, parent:GetHeight())
  panel:SetPoint("TOPLEFT", parent, "TOPRIGHT", 4, 0)
  panel:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8", -- solid: no transparency
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  panel:SetBackdropColor(0, 0, 0, 1)
  panel:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
  panel:EnableMouse(true)

  local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 14, -10)
  title:SetText("QuestPlanner - Info")
  local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -2, -2)

  local sf = CreateFrame("ScrollFrame", "QuestPlannerHelpScroll", panel, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 12, -36)
  sf:SetPoint("BOTTOMRIGHT", -30, 12)
  local child = CreateFrame("Frame", nil, sf)
  child:SetSize(318, 10)
  sf:SetScrollChild(child)

  local text = child:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  text:SetPoint("TOPLEFT", 2, -2)
  text:SetWidth(312)
  text:SetJustifyH("LEFT")
  text:SetJustifyV("TOP")
  text:SetSpacing(2)
  text:SetText(HELP)
  child:SetHeight(text:GetStringHeight() + 10)
end

-- toggle the panel; show = true keeps it open
function ns.ShowHelp(parent, show)
  if not panel then create(parent) end
  if panel:IsShown() and not show then panel:Hide() else panel:Show() end
end
