-- WritPrice (WoW Forever, interface 16001)
-- Scans the Auction House for "Craftsman's Writ: ..." orders, sorts them into
-- Journeyman / Expert / Artisan and shows what each order really costs:
--   writ price + cheapest of (order item bought from AH, materials to craft it).
--
-- Materials are learned when you open a profession window (only recipes you know).
-- Commands: /writ  (scan | show | hide | lock | unlock | minimap | tier J|E|A Item Name | reset | debug)

local ADDON_NAME = ...

-- ================= CONFIG =================
local WRIT_SEARCH = "Craftsman's Writ"
local QUERY_TIMEOUT = 6     -- seconds to wait for one AH answer
local MAX_ROWS = 15
local ROW_H = 20

local TIERS = { "Journeyman", "Expert", "Artisan" }
local TIER_COLOR = { Journeyman = "ff1eff00", Expert = "ff0070dd", Artisan = "ffa335ee" }

-- Known orders (all 150 Craftsman's Writs). Source: the writ quests in QuestieDB 1.1.6 (Forever):
-- customer NPC, zone and map position; tier = the quest ID range (Journeyman 94212-94255,
-- Expert 94256-94315, Artisan 94316-94360). "?" = Questie doesn't know the customer yet; then the
-- addon asks the installed QuestieDB again at run time, so a Questie update fills the gap.
-- { item, profession, zone, quantity, customer, x, y, quest ID, uiMapID }
local KNOWN = {}
local function add(tier, list)
  for _, e in ipairs(list) do
    KNOWN[e[1]:lower()] = { name = e[1], tier = tier, prof = e[2], zone = e[3], qty = e[4] or 1,
      npc = e[5], x = e[6], y = e[7], quest = e[8], map = e[9] }
  end
end

add("Journeyman", {
  { "Elixir of Ogre's Strength", "Alch", "Alterac Mountains", 1, "Sos'mol", 38.4, 61.13, 94004, 1416 },
  { "Pearl-Handled Dagger", "BS", "Alterac Mountains", 1, "Alan Sneeks", 30.62, 61.02, 94220, 1416 },
  { "Ornate Spyglass", "Eng", "Alterac Mountains", 1, "Alan Sneeks", 30.62, 61.02, 94229, 1416 },
  { "Heavy Leather Ball", "LW", "Alterac Mountains", 1, "Sos'mol", 38.4, 61.13, 94238, 1416 },
  { "Lesser Wizard's Robe", "Tail", "Alterac Mountains", 1, "Alan Sneeks", 30.62, 61.02, 94247, 1416 },
  { "Phoenix Pants", "Tail", "Alterac Mountains", 1, "Bath'rah the Windwatcher", 80.5, 66.92, 94251, 1416 },
  { "Elixir of Wisdom", "Alch", "Arathi Highlands", 1, "Muggol Breezebeard", 48.68, 55.78, 94212, 1417 },
  { "Golden Rod", "BS", "Arathi Highlands", 1, "Muggol Breezebeard", 48.68, 55.78, 94221, 1417 },
  { "Explosive Sheep", "Eng", "Arathi Highlands", 1, "Alyce", 33.98, 23.32, 94230, 1417 },
  { "Fine Leather Pants", "LW", "Arathi Highlands", 1, "Alyce", 33.98, 23.32, 94239, 1417 },
  { "Blue Overalls", "Tail", "Arathi Highlands", 1, "Alyce", 33.98, 23.32, 94248, 1417 },
  { "Lesser Mana Potion", "Alch", "Ashenvale", 1, "Ash'alari", 60.24, 72.66, 94213, 1440 },
  { "Iridescent Hammer", "BS", "Ashenvale", 1, "Cowardly Peon", 78.47, 68.89, 94222, 1440 },
  { "Moonsight Rifle", "Eng", "Ashenvale", 1, "Grembly", 82.13, 50.99, 94231, 1440 },
  { "Herbalist's Gloves", "LW", "Ashenvale", 1, "Murache", 64.77, 80.15, 94240, 1440 },
  { "Azure Silk Hood", "Tail", "Ashenvale", 1, "Cowardly Peon", 78.47, 68.89, 94249, 1440 },
  { "Shadow Protection Potion", "Alch", "Duskwood", 1, "Kzixx", 81.82, 19.77, 94214, 1431 },
  { "Silver Skeleton Key", "BS", "Duskwood", 1, nil, nil, nil, 94223, nil },
  { "Minor Recombobulator", "Eng", "Duskwood", 1, "Kzixx", 81.82, 19.77, 94232, 1431 },
  { "Dark Leather Tunic", "LW", "Duskwood", 1, "Kzixx", 81.82, 19.77, 94241, 1431 },
  { "Small Silk Pack", "Tail", "Duskwood", 1, "Kzixx", 81.82, 19.77, 94250, 1431 },
  { "Free Action Potion", "Alch", "Hillsbrad Foothills", 1, "Webbed Mudsnout Gnoll", 62.4, 69.23, 94215, 1424 },
  { "Heavy Bronze Mace", "BS", "Hillsbrad Foothills", 1, "Gorgrash", 80.02, 48.47, 94224, 1424 },
  { "Practice Lock", "Eng", "Hillsbrad Foothills", 1, "Gorgrash", 80.02, 48.47, 94233, 1424 },
  { "Pilferer's Gloves", "LW", "Hillsbrad Foothills", 1, "Kris Legace", 80.14, 38.89, 94242, 1424 },
  { "Elixir of Lesser Agility", "Alch", "Stonetalon Mountains", 1, "Ziz Fizziks", 58.99, 62.6, 94216, 1442 },
  { "Rough Bronze Leggings", "BS", "Stonetalon Mountains", 1, "Ziz Fizziks", 58.99, 62.6, 94225, 1442 },
  { "Shadow Goggles", "Eng", "Stonetalon Mountains", 1, "Ziz Fizziks", 58.99, 62.6, 94234, 1442 },
  { "Heavy Quiver", "LW", "Stonetalon Mountains", 1, "Ziz Fizziks", 58.99, 62.6, 94243, 1442 },
  { "Red Woolen Boots", "Tail", "Stonetalon Mountains", 1, "Ziz Fizziks", 58.99, 62.6, 94252, 1442 },
  { "Lesser Troll's Blood Elixir", "Alch", "Stranglethorn Vale", 1, "Short John Mithril", 29.59, 47.38, 94217, 1434 },
  { "Green Iron Gauntlets", "BS", "Stranglethorn Vale", 1, "\"Sea Wolf\" MacKinley", 27.78, 77.07, 94226, 1434 },
  { "Gnomish Universal Remote", "Eng", "Stranglethorn Vale", 1, "Scooty", 27.6, 77.48, 94235, 1434 },
  { "Dark Leather Shoulders", "LW", "Stranglethorn Vale", 1, "Narkk", 28.13, 74.42, 94244, 1434 },
  { "Colorful Kilt", "Tail", "Stranglethorn Vale", 1, "Hekshi", 50.66, 19.26, 94253, 1434 },
  { "Elixir of Defense", "Alch", "Thousand Needles", 1, "Rizzle Brassbolts", 77.22, 77.4, 94218, 1441 },
  { "Big Bronze Knife", "BS", "Thousand Needles", 1, "\"Plucky\" Johnson", 79.61, 75.63, 94227, 1441 },
  { "Big Bronze Bomb", "Eng", "Thousand Needles", 1, "Razzeric", 80.33, 76.09, 94236, 1441 },
  { "Barbaric Gloves", "LW", "Thousand Needles", 1, "Goblin Pit Boss", 79.9, 76.74, 94245, 1441 },
  { "Greater Adept's Robe", "Tail", "Thousand Needles", 1, "Magus Tirth", 78.29, 75.7, 94254, 1441 },
  { "Draught of Water Breathing", "Alch", "Wetlands", 1, "Kixxle", 50.2, 37.74, 94219, 1437 },
  { "Green Iron Boots", "BS", "Wetlands", 1, "Kixxle", 50.2, 37.74, 94228, 1437 },
  { "Crafted Solid Shot", "Eng", "Wetlands", 200, "Kixxle", 50.2, 37.74, 94237, 1437 },
  { "Red Whelp Gloves", "LW", "Wetlands", 1, "Kixxle", 50.2, 37.74, 94246, 1437 },
  { "Spider Silk Slippers", "Tail", "Wetlands", 1, "Kixxle", 50.2, 37.74, 94255, 1437 },
})

add("Expert", {
  { "Frost Protection Potion", "Alch", "Badlands", 1, "Lotwil Veriatus", 25.95, 44.87, 94256, 1418 },
  { "Steel Plate Helm", "BS", "Badlands", 1, "Furious Shadowforge Digger", 44.29, 11.42, 94268, 1418 },
  { "Mechanical Dragonling", "Eng", "Badlands", 1, "Garyanne Fleezlebop", 67.69, 51.7, 94280, 1418 },
  { "Comfortable Leather Hat", "LW", "Badlands", 1, "Garek", 61.94, 54.26, 94292, 1418 },
  { "Mageweave Bag", "Tail", "Badlands", 1, "Rigglefuzz", 42.39, 52.93, 94304, 1418 },
  { "Lesser Invisibility Potion", "Alch", "Desolace", 1, "Centaur Pariah", 50.42, 86.65, 94257, 1443 },
  { "Inlaid Mithril Cylinder", "BS", "Desolace", 1, "Bibbly F'utzbuckle", 62.33, 38.99, 94269, 1443 },
  { "Advanced Target Dummy", "Eng", "Desolace", 1, "Bibbly F'utzbuckle", 62.33, 38.99, 94281, 1443 },
  { "Guardian Cloak", "LW", "Desolace", 1, "Azore Aldamort", 38.88, 27.16, 94293, 1443 },
  { "Shadoweave Gloves", "Tail", "Desolace", 1, "Willow", 62.2, 39.63, 94305, 1443 },
  { "Lesser Stoneshield Potion", "Alch", "Dustwallow Marsh", 1, "Mudcrush Durtfeet", 35.15, 38.26, 94258, 1445 },
  { "Steel Weapon Chain", "BS", "Dustwallow Marsh", 1, "Ugbert", 40.99, 27.88, 94270, 1445 },
  { "Craftsman's Monocle", "Eng", "Dustwallow Marsh", 1, "The Ravenous", 54, 56.48, 94282, 1445 },
  { "Dusky Bracers", "LW", "Dustwallow Marsh", 1, "The Ravenous", 54, 56.48, 94294, 1445 },
  { "Crimson Silk Robe", "Tail", "Dustwallow Marsh", 1, "Tabetha", 46.06, 57.09, 94306, 1445 },
  { "Nature Protection Potion", "Alch", "Felwood", 1, "Greta Mosshoof", 51.21, 82.11, 94259, 1448 },
  { "Ornate Mithril Shoulders", "BS", "Felwood", 1, "Taronn Redfeather", 50.89, 81.62, 94271, 1448 },
  { "Goblin Land Mine", "Eng", "Felwood", 1, "Jessir Moonbow", 51.35, 82.01, 94283, 1448 },
  { "Wild Leather Helmet", "LW", "Felwood", 1, "Ivy Leafrunner", 50.96, 81.58, 94295, 1448 },
  { "Enchanted Mageweave Pouch", "Tail", "Felwood", 1, "Impsy", 41.36, 45.02, 94308, 1448 },
  { "Shadoweave Robe", "Tail", "Felwood", 1, "Eridan Bluewind", 51.35, 81.51, 94307, 1448 },
  { "Catseye Draught", "Alch", "Feralas", 1, "Scout Raroul", 72.41, 52.47, 94260, 1444 },
  { "Blue Glittering Axe", "BS", "Feralas", 1, "Scout Raroul", 72.41, 52.47, 94272, 1444 },
  { "Catseye Ultra Goggles", "Eng", "Feralas", 1, "Scout Raroul", 72.41, 52.47, 94284, 1444 },
  { "Wild Leather Shoulders", "LW", "Feralas", 1, "Scout Raroul", 72.41, 52.47, 94296, 1444 },
  { "Great Rage Potion", "Alch", "Moonglade", 1, "Dendrite Starblaze", 56.21, 30.64, 94261, 1450 },
  { "Moonsteel Broadsword", "BS", "Moonglade", 1, "Meliri", 51.18, 42.31, 94273, 1450 },
  { "Unstable Trigger", "Eng", "Moonglade", 1, "Narianna", 53.34, 42.7, 94285, 1450 },
  { "Quickdraw Quiver", "LW", "Moonglade", 1, "Narianna", 53.34, 42.7, 94297, 1450 },
  { "Star Belt", "Tail", "Moonglade", 1, "Mylentha Riverbend", 51.77, 32.58, 94309, 1450 },
  { "Mana Potion", "Alch", "Riverglades", 1, "Spek", 76.91, 54.07, 94262, 2548 },
  { "Golden Scale Coif", "BS", "Riverglades", 1, "Spek", 76.91, 54.07, 94274, 2548 },
  { "Flash Bomb", "Eng", "Riverglades", 1, "Spek", 76.91, 54.07, 94286, 2548 },
  { "Swift Boots", "LW", "Riverglades", 1, "Spek", 76.91, 54.07, 94298, 2548 },
  { "Black Mageweave Vest", "Tail", "Riverglades", 1, "Spek", 76.91, 54.07, 94310, 2548 },
  { "Fire Protection Potion", "Alch", "Searing Gorge", 1, "Durganon", 41.06, 58.29, 94263, 1427 },
  { "Solid Sharpening Stone", "BS", "Searing Gorge", 1, "Master Smith Burninate", 38.8, 28.51, 94275, 1427 },
  { "Fire Goggles", "Eng", "Searing Gorge", 1, "Durganon", 41.06, 58.29, 94287, 1427 },
  { "Nightscape Shoulders", "LW", "Searing Gorge", 1, "Evonice Sootsmoker", 38.35, 27.74, 94299, 1427 },
  { "Red Mageweave Pants", "Tail", "Searing Gorge", 1, "Lookout Captain Lolo Longstriker", 37.74, 26.56, 94311, 1427 },
  { "Shadow Oil", "Alch", "Swamp of Sorrows", 1, "Mukomonji", 62.39, 52.85, 94264, 1435 },
  { "Wicked Mithril Blade", "BS", "Swamp of Sorrows", 1, "Mukomonji", 62.39, 52.85, 94276, 1435 },
  { "Mithril Frag Bomb", "Eng", "Swamp of Sorrows", 1, "Bullets Bigblast", 69.98, 41.6, 94288, 1435 },
  { "Big Voodoo Mask", "LW", "Swamp of Sorrows", 1, "Mukomonji", 62.39, 52.85, 94300, 1435 },
  { "Orange Martial Shirt", "Tail", "Swamp of Sorrows", 1, "Bullets Bigblast", 69.98, 41.6, 94312, 1435 },
  { "Goblin Rocket Fuel", "Alch", "Tanaris", 1, "Alchemist Pestlezugg", 50.89, 26.96, 94265, 1446 },
  { "Truesilver Rod", "BS", "Tanaris", 1, "Spigot Operator Luglunket", 52.49, 28.45, 94277, 1446 },
  { "Gyromatic Micro-Adjuster", "Eng", "Tanaris", 1, "Jhordy Lapforge", 52.3, 26.89, 94289, 1446 },
  { "Big Voodoo Robe", "LW", "Tanaris", 1, "Yeh'kinya", 66.99, 22.36, 94301, 1446 },
  { "White Bandit Mask", "Tail", "Tanaris", 1, "Vizzklick", 51.01, 27.36, 94313, 1446 },
  { "Elixir of Agility", "Alch", "The Hinterlands", 1, "Juo", 80.13, 55.39, 94266, 1425 },
  { "Golden Scale Gauntlets", "BS", "The Hinterlands", 1, "Gilveradin Sunchaser", 26.71, 48.59, 94278, 1425 },
  { "Mechanical Repair Kit", "Eng", "The Hinterlands", 1, "Rhapsody Shindigger", 26.94, 48.59, 94290, 1425 },
  { "Turtle Scale Breastplate", "LW", "The Hinterlands", 1, "Juo", 80.13, 55.39, 94302, 1425 },
  { "Cindercloth Robe", "Tail", "The Hinterlands", 1, "Atal'ai Exile", 33.75, 75.21, 94314, 1425 },
  { "Wildvine Potion", "Alch", "Un'Goro Crater", 1, "Spark Nilminer", 43.5, 7.42, 94267, 1449 },
  { "Heavy Mithril Axe", "BS", "Un'Goro Crater", 1, "Torwa Pathfinder", 71.64, 75.96, 94279, 1449 },
  { "Dark Iron Bomb", "Eng", "Un'Goro Crater", 1, "Gibbert", 44.1, 7.19, 94291, 1449 },
  { "Thick Leather Ammo Pouch", "LW", "Un'Goro Crater", 1, "Nergal", 43.27, 7.73, 94303, 1449 },
  { "Earthen Silk Belt", "Tail", "Un'Goro Crater", 1, "Petra Grossen", 43.7, 7.24, 94315, 1449 },
})

add("Artisan", {
  { "Potion of Demonslaying", "Alch", "Azshara", 1, "Archmage Xylem", 29.25, 40.21, 94316, 1447 },
  { "Masterwork Target Dummy", "Eng", "Azshara", 1, "Rayan Dawnrisen", 30.01, 40.18, 94334, 1447 },
  { "Wizardweave Turban", "Tail", "Azshara", 1, "Joy Ar'nareth", 30.02, 40.14, 94352, 1447 },
  { "Dreamless Sleep Potion", "Alch", "Blasted Lands", 1, "Kum'isha the Collector", 51.98, 35.65, 94317, 1419 },
  { "Radiant Belt", "BS", "Blasted Lands", 1, "Kum'isha the Collector", 51.98, 35.65, 94326, 1419 },
  { "Green Lens", "Eng", "Blasted Lands", 1, "Kum'isha the Collector", 51.98, 35.65, 94335, 1419 },
  { "Runecloth Bag", "Tail", "Blasted Lands", 1, "Kum'isha the Collector", 51.98, 35.65, 94353, 1419 },
  { "Greater Fire Protection Potion", "Alch", "Burning Steppes", 1, "Gorzeeki Wildeyes", 12.44, 31.63, 94318, 1428 },
  { "Orcish War Leggings", "BS", "Burning Steppes", 1, "Ugkragg", 38.42, 35.44, 94327, 1428 },
  { "Lifelike Mechanical Toad", "Eng", "Burning Steppes", 1, "Ugkragg", 38.42, 35.44, 94336, 1428 },
  { "Runecloth Boots", "Tail", "Burning Steppes", 1, "Gorzeeki Wildeyes", 12.44, 31.63, 94354, 1428 },
  { "Draught of Detect Demon", "Alch", "Deadwind Pass", 1, "Hastings", 46.99, 75.32, 94319, 1430 },
  { "Mithril Spurs", "BS", "Deadwind Pass", 1, "Calliard", 48.35, 68.72, 94328, 1430 },
  { "Gnomish Alarm-O-Bot", "Eng", "Deadwind Pass", 1, "Hastings", 46.99, 75.32, 94337, 1430 },
  { "Runic Leather Headband", "LW", "Deadwind Pass", 1, "Hastings", 46.99, 75.32, 94346, 1430 },
  { "Tuxedo Jacket", "Tail", "Deadwind Pass", 1, "Hastings", 46.99, 75.32, 94355, 1430 },
  { "Gift of Arthas", "Alch", "Eastern Plaguelands", 1, "Adon", 50.92, 11.48, 94320, 1423 },
  { "Wicked Leather Bracers", "LW", "Eastern Plaguelands", 1, "Quartermaster Miranda Breechlock", 71.79, 50.25, 94347, 1423 },
  { "Felcloth Boots", "Tail", "Eastern Plaguelands", 1, "Egan", 11.36, 26.6, 94356, 1423 },
  { "Field Repair Bot 74A", "Eng", "Mount Hyjal", 1, "Kaylaena Springwhisper", 60.1, 61.18, 94339, 2482 },
  { "Limited Invulnerability Potion", "Alch", "Silithus", 1, "Jarund Stoutstrider", 82.05, 18.08, 94322, 1451 },
  { "Truesilver Transformer", "Eng", "Silithus", 1, "Khur Hornstriker", 48.67, 37, 94340, 1451 },
  { "Shadoweave Mask", "Tail", "Silithus", 1, "Hermit Ortell", 67.19, 69.76, 94358, 1451 },
  { "Major Rejuvenation Potion", "Alch", "Western Plaguelands", 1, "Kirala Fairgrass", 59.57, 53.15, 94323, 1422 },
  { "Sniper Scope", "Eng", "Western Plaguelands", 1, "Suspicious Adventurer", 65.74, 76.1, 94341, 1422 },
  { "Runic Leather Bracers", "LW", "Western Plaguelands", 1, "Fallen Adventurer", 38.2, 72.41, 94350, 1422 },
  { "Distilled Firewater", "Alch", "Winterspring", 1, "Bor'dorc", 64.84, 33.22, 94324, 1452 },
  { "Ebon Shiv", "BS", "Winterspring", 1, "Xizzer Fizzbolt", 60.8, 38.6, 94333, 1452 },
  { "Chimeric Vest", "LW", "Winterspring", 1, "Earthcaller Franzahl", 53.98, 90.39, 94348, 1452 },
  { "Frostsaber Boots", "LW", "Winterspring", 1, "Blixxrak", 61.67, 37.83, 94351, 1452 },
  { "Soul Pouch", "Tail", "Winterspring", 1, "Zelizax", 57.62, 88.08, 94360, 1452 },
  { "Flask of Chromatic Resistance", "Alch", "?", 1, nil, nil, nil, 94321, nil },
  { "Arcanite Skeleton Key", "BS", "?", 1, nil, nil, nil, 94332, nil },
  { "Darkrune Gauntlets", "BS", "?", 1, nil, nil, nil, 94330, nil },
  { "Huge Thorium Battleaxe", "BS", "?", 1, nil, nil, nil, 94331, nil },
  { "Imperial Plate Chest", "BS", "?", 1, nil, nil, nil, 94329, nil },
  { "Radiant Circlet", "BS", "?", 1, nil, nil, nil, 94325, nil },
  { "Goblin Jumper Cables XL", "Eng", "?", 1, nil, nil, nil, 94338, nil },
  { "Tranquil Mechanical Yeti", "Eng", "?", 1, nil, nil, nil, 94342, nil },
  { "Heavy Scorpid Helm", "LW", "?", 1, nil, nil, nil, 94349, nil },
  { "Volcanic Breastplate", "LW", "?", 1, nil, nil, nil, 94345, nil },
  { "Wicked Leather Pants", "LW", "?", 1, nil, nil, nil, 94343, nil },
  { "Cenarion Herb Bag", "Tail", "?", 1, nil, nil, nil, 94357, nil },
  { "Ghostweave Vest", "Tail", "?", 1, nil, nil, nil, 94359, nil },
  { "Gordok Ogre Suit", "Tail", "?", 1, nil, nil, nil, 94344, nil },
})

-- Flight masters (QuestieDB 1.1.6): { uiMapID, x, y, faction A/H/AH, name }
local FLIGHT_MASTERS = {
  { 1413, 44.45, 59.15, "H", "Omusa Thunderhorn" },
  { 1413, 51.5, 30.34, "H", "Devrak" },
  { 1413, 63.08, 37.16, "AH", "Bragok" },
  { 1417, 45.73, 46.1, "A", "Cedrik Prose" },
  { 1417, 73.02, 32.7, "H", "Urda" },
  { 1418, 3.99, 44.78, "H", "Gorrik" },
  { 1419, 65.54, 24.34, "A", "Alexandra Constantine" },
  { 1421, 45.62, 42.6, "H", "Karos Razok" },
  { 1422, 42.92, 85.06, "A", "Bibilfaz Featherwhistle" },
  { 1423, 70.53, 47.55, "H", "Georgia" },
  { 1423, 71.81, 49.6, "A", "Khaelyn Steelwing" },
  { 1424, 49.34, 52.27, "A", "Darla Harris" },
  { 1424, 60.14, 18.62, "H", "Zarise" },
  { 1425, 11.07, 46.15, "A", "Guthrum Thunderfist" },
  { 1425, 81.7, 81.76, "H", "Gorkas" },
  { 1427, 34.84, 30.87, "H", "Grisha" },
  { 1427, 37.94, 30.86, "A", "Lanie Reed" },
  { 1428, 65.69, 24.22, "H", "Vahgruk" },
  { 1428, 84.33, 68.33, "A", "Borgus Stoutarm" },
  { 1431, 77.49, 44.29, "A", "Felicia Maline" },
  { 1432, 33.94, 50.95, "A", "Thorgrum Borrelson" },
  { 1433, 25.5, 59.41, "A", "Ariena Stormfeather" },
  { 1434, 26.87, 77.1, "H", "Gringer" },
  { 1434, 27.53, 77.79, "A", "Gyll" },
  { 1434, 32.54, 29.35, "H", "Thysta" },
  { 1435, 46.07, 54.83, "H", "Breyk" },
  { 1436, 56.55, 52.64, "A", "Thor" },
  { 1437, 9.49, 59.69, "A", "Shellei Brondir" },
  { 1438, 58.4, 94.02, "A", "Vesprystus" },
  { 1439, 36.34, 45.58, "A", "Caylais Moonfeather" },
  { 1440, 12.24, 33.8, "H", "Andruk" },
  { 1440, 34.41, 47.99, "A", "Daelyshia" },
  { 1440, 73.18, 61.59, "H", "Vhulgra" },
  { 1441, 45.14, 49.11, "H", "Nyse" },
  { 1442, 36.44, 7.18, "A", "Teloren" },
  { 1442, 45.12, 59.84, "H", "Tharm" },
  { 1443, 21.6, 74.13, "H", "Thalon" },
  { 1443, 64.66, 10.54, "A", "Baritanas Skyriver" },
  { 1444, 30.24, 43.25, "A", "Fyldren Moonfeather" },
  { 1444, 75.45, 44.36, "H", "Shyn" },
  { 1444, 89.5, 45.85, "A", "Thyssiana" },
  { 1445, 35.56, 31.88, "H", "Shardi" },
  { 1445, 67.48, 51.3, "A", "Baldruc" },
  { 1446, 51.01, 29.34, "A", "Bera Stonehammer" },
  { 1446, 51.6, 25.44, "H", "Bulkrek Ragefist" },
  { 1447, 11.9, 77.59, "A", "Jarrodenus" },
  { 1447, 21.96, 49.62, "H", "Kroum" },
  { 1448, 34.44, 53.96, "H", "Brakkar" },
  { 1448, 62.49, 24.24, "A", "Mishellena" },
  { 1449, 45.23, 5.83, "AH", "Gryfe" },
  { 1450, 32.09, 66.61, "H", "Faustron" },
  { 1450, 44.15, 45.23, "AH", "Silva Fil'naveth" },
  { 1450, 44.28, 45.87, "AH", "Bunthen Plainswind" },
  { 1450, 48.1, 67.34, "A", "Sindrayl" },
  { 1451, 48.68, 36.67, "H", "Runk Windtamer" },
  { 1451, 50.58, 34.45, "A", "Cloud Skydancer" },
  { 1452, 60.47, 36.3, "H", "Yugrek" },
  { 1452, 62.33, 36.61, "A", "Maethrya" },
  { 1453, 71.29, 72.23, "A", "Dungar Longdrink" },
  { 1454, 45.12, 63.89, "H", "Doras" },
  { 1455, 55.5, 47.74, "A", "Gryth Thurden" },
  { 1456, 47, 49.83, "H", "Tal" },
  { 1458, 63.25, 48.56, "H", "Michael Garrett" },
  { 2482, 55.02, 82.73, "AH", "Bluebell" },
  { 2482, 68.71, 46.8, "AH", "Fayran Elthas" },
  { 2548, 59.59, 45.08, "H", "Grakna" },
  { 2548, 60.6, 81.54, "A", "Gretchen Mayberry" },
}

-- ================= HELPERS =================
local function print_(msg) DEFAULT_CHAT_FRAME:AddMessage(msg) end
local function dbg(msg)
  if WritPriceDB and WritPriceDB.debug then print_("|cff999999WritPrice: " .. tostring(msg) .. "|r") end
end

local GetItemInfoC = (C_Item and C_Item.GetItemInfo) or GetItemInfo

local function itemNameByID(id)
  if not id then return nil end
  if C_Item and C_Item.GetItemNameByID then
    local n = C_Item.GetItemNameByID(id)
    if n then return n end
  end
  if GetItemInfoC then return (GetItemInfoC(id)) end
end

local function requestItem(id)
  if id and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
end

local function money(c, prefix)
  if not c then return "|cff808080?|r" end
  c = math.floor(c + 0.5)
  local g = math.floor(c / 10000)
  local s = math.floor((c % 10000) / 100)
  local cc = c % 100
  local txt
  if g > 0 then
    txt = string.format("%d|cffffd700g|r %d|cffc7c7cfs|r %d|cffeda55fc|r", g, s, cc)
  elseif s > 0 then
    txt = string.format("%d|cffc7c7cfs|r %d|cffeda55fc|r", s, cc)
  else
    txt = string.format("%d|cffeda55fc|r", cc)
  end
  return (prefix or "") .. txt
end

local function ago(t)
  if not t then return "never" end
  local d = time() - t
  if d < 60 then return "just now" end
  if d < 3600 then return math.floor(d / 60) .. " min ago" end
  if d < 86400 then return math.floor(d / 3600) .. " h ago" end
  return math.floor(d / 86400) .. " d ago"
end

-- "Craftsman's Writ: Blue Overalls" -> "Blue Overalls"
local function craftedFromWrit(writName)
  if not writName then return nil end
  local c = writName:match("^Craftsman's Writ%s*[:%-]%s*(.+)$")
  return c
end

-- ================= SAVED VARS =================
local function initDB()
  WritPriceDB = WritPriceDB or {}
  local db = WritPriceDB
  db.prices = db.prices or {}        -- [lower name] = { p = copper, t = time, n = name }
  db.writs = db.writs or {}          -- [itemID or name] = { name, crafted, p, n }
  db.recipes = db.recipes or {}      -- [lower crafted name] = { made, reagents = { {id, name, qty} } }
  db.tierOverride = db.tierOverride or {}
  db.tab = db.tab or "Journeyman"
  db.learned = db.learned or {}     -- [lower crafted name] = customer seen in game (see WRIT CAPTURE)
end

-- ================= RUN-TIME LOOKUPS =================
-- Customer from the installed QuestieDB (writ item -> its quest -> the NPC who ends it).
-- Used only where the built-in list has no customer; the result is cached for the session.
local questieCache = {}
local function questieCustomer(itemID, questID)
  if not (ItemDB and QuestDB and NpcDB and ItemDB.Get and QuestDB.Get and NpcDB.Get) then return nil end
  local key = questID and ("q" .. questID) or ("i" .. tostring(itemID))
  if not (itemID or questID) then return nil end
  if questieCache[key] ~= nil then return questieCache[key] or nil end
  local res = false
  pcall(function()
    local q = questID or ItemDB.Get(itemID, "startQuest")
    if type(q) == "table" then q = q[1] end
    local fin = q and QuestDB.Get(q, "finishedBy")
    local npcs = fin and fin[1]
    local npc = type(npcs) == "table" and npcs[1]
    if not npc then return end
    local zoneID = NpcDB.Get(npc, "zoneID")
    local spawns = NpcDB.Get(npc, "spawns")
    if not zoneID and type(spawns) == "table" then zoneID = next(spawns) end
    local zone = zoneID and C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(zoneID)
    if not zone then return end
    local xy = type(spawns) == "table" and spawns[zoneID] and spawns[zoneID][1]
    res = { zone = zone, npc = NpcDB.Get(npc, "name"), x = xy and xy[1], y = xy and xy[2] }
  end)
  questieCache[key] = res
  return res or nil
end

-- Tier from the writ's own tooltip ("Journeyman" / "Expert" / "Artisan" line), for writs
-- not in the built-in list.
local tooltipTier = {}
local function tierFromTooltip(itemID)
  if not itemID then return nil end
  if tooltipTier[itemID] ~= nil then return tooltipTier[itemID] or nil end
  local found = false
  if C_TooltipInfo and C_TooltipInfo.GetItemByID then
    local ok, data = pcall(C_TooltipInfo.GetItemByID, itemID)
    if ok and data and data.lines then
      for _, line in ipairs(data.lines) do
        local t = line.leftText
        if t == "Journeyman" or t == "Expert" or t == "Artisan" then found = t break end
      end
    end
    if not (ok and data and data.lines) then return nil end -- not cached yet: try again later
  end
  tooltipTier[itemID] = found
  return found or nil
end

-- ================= FLIGHT DISTANCE =================
-- Distance (yards) from the customer to the nearest flight master of your faction on the
-- same continent. The game converts map positions to world yards (C_Map.GetWorldPosFromMapPos).
-- Close / Med / Far limits: /writ fp <close> <med>  (default 350 / 1000 yards)
local fpWorld
local function worldPos(map, x, y)
  if not (map and x and y and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
  local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x / 100, y / 100))
  if not (ok and cont and pos) then return nil end
  local wx, wy
  if pos.GetXY then wx, wy = pos:GetXY() else wx, wy = pos.x, pos.y end
  if not wx then return nil end
  return cont, wx, wy
end

local function myFaction()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  return f == "Alliance" and "A" or (f == "Horde" and "H" or nil)
end

local fpCache = {}
local function nearestFlight(map, x, y)
  local key = tostring(map) .. ":" .. tostring(x) .. ":" .. tostring(y)
  if fpCache[key] ~= nil then return fpCache[key] or nil end
  local cont, wx, wy = worldPos(map, x, y)
  if not cont then return nil end -- maybe not ready yet: try again later
  if not fpWorld then
    fpWorld = {}
    for _, f in ipairs(FLIGHT_MASTERS) do
      local c, fx, fy = worldPos(f[1], f[2], f[3])
      if c then fpWorld[#fpWorld + 1] = { cont = c, x = fx, y = fy, fac = f[4], name = f[5], map = f[1] } end
    end
  end
  local fac, best, bestF = myFaction(), nil, nil
  for _, f in ipairs(fpWorld) do
    if f.cont == cont and (f.fac == "AH" or not fac or f.fac == fac) then
      local d = math.sqrt((f.x - wx) ^ 2 + (f.y - wy) ^ 2)
      if not best or d < best then best, bestF = d, f end
    end
  end
  local res = best and { dist = best, name = bestF.name, map = bestF.map } or false
  fpCache[key] = res
  return res or nil
end

local function fpClass(d)
  if not d then return nil end
  local close, med = WritPriceDB.fpClose or 350, WritPriceDB.fpMed or 1000
  if d <= close then return "Close", "ff40ff40" end
  if d <= med then return "Med", "ffffd040" end
  return "Far", "ffff5050"
end

-- ================= CONTINENT =================
-- Which continent the writ is delivered to: Kalimdor or Eastern Kingdoms.
-- From the zone name; for zones not in the list, from the map (parent continent).
local ZONE_CONTINENT = {
  ["Ashenvale"] = "K", ["Azshara"] = "K", ["Darkshore"] = "K", ["Desolace"] = "K", ["Durotar"] = "K",
  ["Dustwallow Marsh"] = "K", ["Felwood"] = "K", ["Feralas"] = "K", ["Moonglade"] = "K", ["Mount Hyjal"] = "K",
  ["Mulgore"] = "K", ["Shen'Dralas"] = "K", ["Silithus"] = "K", ["Stonetalon Mountains"] = "K", ["Tanaris"] = "K",
  ["Teldrassil"] = "K", ["The Barrens"] = "K", ["Thousand Needles"] = "K", ["Un'Goro Crater"] = "K", ["Winterspring"] = "K",
  ["Alterac Mountains"] = "E", ["Arathi Highlands"] = "E", ["Badlands"] = "E", ["Blasted Lands"] = "E",
  ["Burning Steppes"] = "E", ["Deadwind Pass"] = "E", ["Dun Morogh"] = "E", ["Duskwood"] = "E",
  ["Eastern Plaguelands"] = "E", ["Elwynn Forest"] = "E", ["Hillsbrad Foothills"] = "E", ["Loch Modan"] = "E",
  ["Redridge Mountains"] = "E", ["Riverglades"] = "E", ["Searing Gorge"] = "E", ["Silverpine Forest"] = "E",
  ["Stranglethorn Vale"] = "E", ["Swamp of Sorrows"] = "E", ["The Hinterlands"] = "E", ["Tirisfal Glades"] = "E",
  ["Western Plaguelands"] = "E", ["Westfall"] = "E", ["Wetlands"] = "E",
}
local CONTINENT_TEXT = { K = "|cffff9933Kalimdor|r", E = "|cff3fa9ffEastern Kingdoms|r" }

local function continentOf(zone, map)
  local z = zone and strtrim((zone:gsub("%?", "")))
  if z and ZONE_CONTINENT[z] then return ZONE_CONTINENT[z] end
  if map and C_Map and C_Map.GetMapInfo then
    local id, guard = map, 0
    while id and id > 0 and guard < 10 do
      if id == 1414 then return "K" elseif id == 1415 then return "E" end
      local info = C_Map.GetMapInfo(id)
      if not info then break end
      id, guard = info.parentMapID, guard + 1
    end
  end
end

-- text for a row / info: "Kalimdor", "Eastern Kingdoms" or grey "?"
local function continentText(zone, cust)
  local c = continentOf(zone, cust and cust.map)
  return c and CONTINENT_TEXT[c] or "|cff808080?|r", c
end

-- ================= DONE TODAY =================
-- Which writ quests this character has completed (one-time quests). The game's own "quest completed"
-- flag, plus the turn-ins WritPrice saves per character (WritPriceDB.done).
local questToCrafted
local function questCrafted(questID)
  if not questID then return nil end
  if not questToCrafted then
    questToCrafted = {}
    for _, e in pairs(KNOWN) do if e.quest then questToCrafted[e.quest] = e.name end end
  end
  if questToCrafted[questID] then return questToCrafted[questID] end
  for _, l in pairs(WritPriceDB.learned or {}) do
    if l.quest == questID then return l.name end
  end
end

local function charKey()
  return (UnitName and UnitName("player") or "?") .. "-" .. (GetRealmName and GetRealmName() or "")
end

local function markDone(crafted)
  if not crafted then return end
  WritPriceDB.done = WritPriceDB.done or {}
  local k = charKey()
  WritPriceDB.done[k] = WritPriceDB.done[k] or {}
  WritPriceDB.done[k][crafted:lower()] = time()
end

-- Craftsman's Writs are one-time quests since the hotfix of 8 December 2026 (live 9 Dec 01:09 UTC);
-- turn-ins saved before that were daily quests and don't count.
local ONE_TIME_SINCE = 1796778540

-- returns done (this character has completed the writ quest), how ("game" = the game's quest flag,
-- "mine" = a turn-in WritPrice saw)
local function doneState(crafted, questID)
  if questID and C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
    local ok, v = pcall(C_QuestLog.IsQuestFlaggedCompleted, questID)
    if ok and v == true then return true, "game" end
  end
  local mine = WritPriceDB.done and WritPriceDB.done[charKey()]
  local t = crafted and mine and mine[crafted:lower()]
  if t and t >= ONE_TIME_SINCE then return true, "mine" end
  return false
end

-- quest ID of a writ order (built-in list, or captured from your own turn-ins)
local function writQuestID(crafted)
  if not crafted then return nil end
  local k = crafted:lower()
  local kn = KNOWN[k]
  local lr = WritPriceDB.learned and WritPriceDB.learned[k]
  return (kn and kn.quest) or (lr and lr.quest)
end

-- writ rewards since the 8 December 2026 hotfix (gold is "up to")
local REWARD = {
  Journeyman = { rep = 175, gold = 10000 },
  Expert     = { rep = 225, gold = 25000 },
  Artisan    = { rep = 300, gold = 60000 },
}

-- ================= PRICING =================
local function infoFor(crafted, itemID)
  local k = crafted:lower()
  local known = KNOWN[k]
  local tier = WritPriceDB.tierOverride[k] or (known and known.tier) or tierFromTooltip(itemID)
  local guessed = false
  if not tier then
    -- unknown order: guess from the item level
    guessed = true
    local ilvl = GetItemInfoC and select(4, GetItemInfoC(crafted))
    if ilvl and ilvl > 0 then
      tier = (ilvl <= 35 and "Journeyman") or (ilvl <= 50 and "Expert") or "Artisan"
    else
      tier = "Expert"
    end
  end
  local cust = known and known.npc and known
  if not cust then
    local l = WritPriceDB.learned[k]
    if l and l.zone then cust = l end
  end
  if not cust then
    local q = questieCustomer(itemID, known and known.quest)
    if q then cust = q end
  end
  local zone = (cust and cust.zone) or (known and known.zone) or "?"
  return tier, guessed, known and known.prof or "?", zone, known and known.qty or 1, cust
end

local function priceOf(name)
  if not name then return nil end
  local e = WritPriceDB.prices[name:lower()]
  return e and e.p
end

-- Vendor-sold reagents (vials, thread, flux...) are rarely on the AH:
-- estimate the vendor price as 4 x what the vendor pays you.
local function vendorEstimate(id, name)
  if not GetItemInfoC then return nil end
  local sell = select(11, GetItemInfoC(id or name))
  if sell and sell > 0 then return sell * 4 end
end

local function computeRow(w)
  local tier, guessed, prof, zone, qty, cust = infoFor(w.crafted, w.id)
  local row = { w = w, tier = tier, guessed = guessed, prof = prof, zone = zone, qty = qty, cust = cust }
  if cust and cust.map and cust.x and cust.y then
    row.fp = nearestFlight(cust.map, cust.x, cust.y)
    row.fpDist = row.fp and row.fp.dist
  end

  local itemP = priceOf(w.crafted)
  row.itemCost = itemP and itemP * qty

  local r = WritPriceDB.recipes[w.crafted:lower()]
  if r and r.reagents and #r.reagents > 0 then
    row.recipe = r
    row.crafts = math.ceil(qty / math.max(r.made or 1, 1))
    local sum, missing = 0, false
    row.mats = {}
    for _, rg in ipairs(r.reagents) do
      rg.name = rg.name or itemNameByID(rg.id)
      local p, est = priceOf(rg.name), false
      if not p then
        p = vendorEstimate(rg.id, rg.name)
        est = p ~= nil
      end
      row.mats[#row.mats + 1] = { name = rg.name or ("item " .. tostring(rg.id)), qty = rg.qty * row.crafts, p = p, est = est }
      if est then row.craftEst = true end
      if p then sum = sum + p * rg.qty * row.crafts else missing = true end
    end
    if not missing then row.craftCost = sum end
  end

  if row.itemCost and row.craftCost then
    if row.craftCost < row.itemCost then row.best, row.how = row.craftCost, "craft"
    else row.best, row.how = row.itemCost, "buy" end
  elseif row.itemCost then row.best, row.how = row.itemCost, "buy"
  elseif row.craftCost then row.best, row.how = row.craftCost, "craft" end

  row.total = row.best and (w.p + row.best)

  row.quest = writQuestID(w.crafted)
  row.done, row.doneHow = doneState(w.crafted, row.quest)
  return row
end

local function buildRows()
  local byTier = { Journeyman = {}, Expert = {}, Artisan = {} }
  for _, w in pairs(WritPriceDB.writs) do
    local row = computeRow(w)
    if not (row.done and WritPriceDB.hideDone) then table.insert(byTier[row.tier], row) end
  end
  for _, list in pairs(byTier) do
    local by, rev = WritPriceDB.sortBy or "total", WritPriceDB.sortDesc
    local function byTotal(a, b)
      if a.total and b.total then
        if a.total ~= b.total then return a.total < b.total end
      elseif a.total then return true
      elseif b.total then return false end
      return (a.w.p or 0) < (b.w.p or 0)
    end
    table.sort(list, function(a, b)
      -- writs you have already completed (one-time quests) go last
      if (a.done or false) ~= (b.done or false) then return not a.done end
      if by == "prof" or by == "zone" then
        local x, y = (a[by] or "?"):lower(), (b[by] or "?"):lower()
        -- unknown ("?") always last
        local xu, yu = x:find("?", 1, true) ~= nil, y:find("?", 1, true) ~= nil
        if xu ~= yu then return yu end
        if x ~= y then
          if rev then return x > y else return x < y end
        end
        return byTotal(a, b)
      end
      if by == "fp" then
        local x, y = a.fpDist, b.fpDist
        if (x ~= nil) ~= (y ~= nil) then return x ~= nil end -- unknown always last
        if x and y and x ~= y then
          if rev then return x > y else return x < y end
        end
        return byTotal(a, b)
      end
      if rev and a.total and b.total and a.total ~= b.total then return a.total > b.total end
      return byTotal(a, b)
    end)
  end
  return byTier
end

-- permanent price history (MarketHistory addon, if installed)
local function recordHistory(name, id, price, qty)
  if MarketHistory and MarketHistory.Record then pcall(MarketHistory.Record, name, id, price, qty, ADDON_NAME) end
end

-- ================= AUCTION HOUSE SCANNER =================
local ahOpen = false
local backend          -- "modern" (C_AuctionHouse) or "legacy" (QueryAuctionItems)
local queue = {}
local current          -- query being worked on
local scanning = false
local scanDone, scanTotal = 0, 0
local newWrits
local rebuild          -- UI refresh, defined later
local updateStatus     -- defined later
local partialLabel     -- set while only the drop box items are scanned
local triedAt = {}     -- [lower name] = time a price was last asked from the AH

local function backendReady()
  if backend == "modern" then
    return not C_AuctionHouse.IsThrottledMessageSystemReady or C_AuctionHouse.IsThrottledMessageSystemReady()
  elseif backend == "legacy" then
    return CanSendAuctionQuery and CanSendAuctionQuery()
  end
  return false
end

local function backendSend(q)
  if backend == "modern" then
    local sortOrder = Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price or 0
    C_AuctionHouse.SendBrowseQuery({
      searchString = q.text,
      sorts = { { sortOrder = sortOrder, reverseSort = false } },
      filters = {},
      itemClassFilters = {},
    })
  else
    QueryAuctionItems(q.text, nil, nil, q.page or 0, false, nil, false, q.kind == "item", nil)
  end
end

local nextQuery, sendWhenReady

local function armTimeout(q)
  q.token = (q.token or 0) + 1
  local tok = q.token
  C_Timer.After(QUERY_TIMEOUT, function()
    if current ~= q or q.done or q.token ~= tok then return end
    q.retries = (q.retries or 0) + 1
    dbg("timeout '" .. q.text .. "' retry " .. q.retries)
    if q.retries <= 2 then
      q.processing = nil
      sendWhenReady(q)
    else
      q.finish(nil)
    end
  end)
end

function sendWhenReady(q)
  if current ~= q or q.done then return end
  if not ahOpen then return end
  if backendReady() then
    q.sentAt = GetTime()
    q.processing = nil
    local ok, err = pcall(backendSend, q)
    if not ok then dbg("send failed: " .. tostring(err)) end
    armTimeout(q)
  else
    C_Timer.After(0.3, function() sendWhenReady(q) end)
  end
end

local function queueItems()
  local seen = {}
  local function push(name)
    if name and not seen[name:lower()] then
      seen[name:lower()] = true
      queue[#queue + 1] = { kind = "item", text = name }
    end
  end
  for _, w in pairs(WritPriceDB.writs) do
    push(w.crafted)
    local r = WritPriceDB.recipes[w.crafted:lower()]
    if r and r.reagents then
      for _, rg in ipairs(r.reagents) do
        rg.name = rg.name or itemNameByID(rg.id)
        if rg.name then push(rg.name) else requestItem(rg.id) end
      end
    end
  end
  scanTotal = scanDone + #queue
end

local function finishScan(aborted)
  scanning = false
  current = nil
  wipe(queue)
  local partial = partialLabel
  partialLabel = nil
  if not aborted and not partial then WritPriceDB.lastScan = time() end
  if rebuild then rebuild() end
  if partial and not aborted then
    print_("|cff00ff00WritPrice:|r prices updated for " .. partial .. ".")
    return
  end
  local n = 0
  for _ in pairs(WritPriceDB.writs) do n = n + 1 end
  if aborted then
    print_("|cffffff00WritPrice: scan stopped (Auction House closed).|r")
  else
    print_("|cff00ff00WritPrice:|r scan done – " .. n .. " writs on the AH.")
  end
end

-- out = list of { id, name, price (per unit), qty } or nil on timeout
local function finishQuery(q, out)
  if q.done then return end
  q.done = true
  scanDone = scanDone + 1

  if q.kind == "writs" then
    if out then
      newWrits = {}
      for _, o in ipairs(out) do
        local crafted = craftedFromWrit(o.name)
        if crafted and o.price and o.price > 0 then
          local key = o.id or o.name
          local w = newWrits[key]
          if not w then
            newWrits[key] = { name = o.name, crafted = crafted, p = o.price, n = o.qty or 1, id = o.id }
          else
            if o.price < w.p then w.p = o.price end
            w.n = w.n + (o.qty or 1)
          end
        end
      end
      WritPriceDB.writs = newWrits
      for _, w in pairs(newWrits) do recordHistory(w.name, w.id, w.p, w.n) end
    else
      print_("|cffff0000WritPrice: no answer for the writ search – using the previous list.|r")
    end
    queueItems()
  else
    if out then
      local want, best, bestID, avail = q.text:lower(), nil, nil, 0
      for _, o in ipairs(out) do
        if o.name and o.name:lower() == want and o.price and o.price > 0 then
          if not best or o.price < best then best, bestID = o.price, o.id end
          avail = avail + (o.qty or 1)
        end
      end
      recordHistory(q.text, bestID, best, avail)
      if best then
        WritPriceDB.prices[want] = { p = best, t = time(), n = q.text }
      else
        WritPriceDB.prices[want] = nil -- not listed right now
      end
    end
  end

  if updateStatus then updateStatus() end
  C_Timer.After(0.25, nextQuery)
end

function nextQuery()
  if not scanning then return end
  if not ahOpen then finishScan(true) return end
  current = table.remove(queue, 1)
  if not current then finishScan(false) return end
  local q = current
  q.finish = function(out) finishQuery(q, out) end
  sendWhenReady(q)
end

local function startScan()
  if not ahOpen then
    print_("|cffffff00WritPrice: open the Auction House first.|r")
    return
  end
  if not backend then
    print_("|cffff0000WritPrice: this client has no known Auction House API.|r")
    return
  end
  if scanning then
    print_("|cffffff00WritPrice: already scanning.|r")
    return
  end
  scanning = true
  wipe(queue)
  scanDone, scanTotal = 0, 1
  queue[1] = { kind = "writs", text = WRIT_SEARCH }
  dbg("scan start, backend " .. backend)
  nextQuery()
end

-- scan only the given item names (drop box)
local function startItemScan(names, label)
  if not ahOpen then
    print_("|cffffff00WritPrice: open the Auction House first.|r")
    return
  end
  if not backend then
    print_("|cffff0000WritPrice: this client has no known Auction House API.|r")
    return
  end
  if scanning then
    print_("|cffffff00WritPrice: already scanning.|r")
    return
  end
  scanning = true
  partialLabel = label or "the box"
  wipe(queue)
  local now = time()
  for _, n in ipairs(names) do
    queue[#queue + 1] = { kind = "item", text = n }
    triedAt[n:lower()] = now
  end
  scanDone, scanTotal = 0, #queue
  dbg("box scan: " .. #queue .. " items")
  nextQuery()
end

-- ---- modern AH (C_AuctionHouse) ----
local function nameFromKey(key)
  if not key then return nil end
  if C_AuctionHouse.GetItemKeyInfo then
    local ok, info = pcall(C_AuctionHouse.GetItemKeyInfo, key)
    if ok and info and info.itemName then return info.itemName end
  end
  return itemNameByID(key.itemID)
end

local function modernResults(q, attempt)
  if current ~= q or q.done then return end
  local res = C_AuctionHouse.GetBrowseResults() or {}
  local out, missing = {}, false
  for _, r in ipairs(res) do
    local id = r.itemKey and r.itemKey.itemID
    local name = nameFromKey(r.itemKey)
    if not name then
      missing = true
      requestItem(id)
    else
      out[#out + 1] = { id = id, name = name, price = r.minPrice, qty = r.totalQuantity }
    end
  end
  if missing and attempt < 4 then
    C_Timer.After(0.6, function() modernResults(q, attempt + 1) end)
    return
  end
  dbg("'" .. q.text .. "': " .. #out .. " results")
  finishQuery(q, out)
end

local function onModernBrowse()
  local q = current
  if not q or not q.sentAt or q.done then return end
  if q.kind == "writs" and C_AuctionHouse.HasFullBrowseResults
     and not C_AuctionHouse.HasFullBrowseResults() and (q.more or 0) < 10 then
    q.more = (q.more or 0) + 1
    C_AuctionHouse.RequestMoreBrowseResults()
    armTimeout(q)
    return
  end
  if q.processing then return end
  q.processing = true
  C_Timer.After(0.3, function() modernResults(q, 0) end)
end

-- ---- legacy AH (QueryAuctionItems) ----
local function legacyProcess(q)
  if current ~= q or q.done then return end
  local n, total = GetNumAuctionItems("list")
  q.acc = q.acc or {}
  for i = 1, (n or 0) do
    local name, _, count, _, _, _, _, _, _, buyout = GetAuctionItemInfo("list", i)
    local link = GetAuctionItemLink and GetAuctionItemLink("list", i)
    local id = link and tonumber(link:match("item:(%d+)"))
    if name and buyout and buyout > 0 and count and count > 0 then
      q.acc[#q.acc + 1] = { id = id, name = name, price = buyout / count, qty = count }
    end
  end
  local page = q.page or 0
  local maxPages = (q.kind == "writs") and 10 or 3
  if total and (page + 1) * 50 < total and page + 1 < maxPages then
    q.page = page + 1
    sendWhenReady(q)
  else
    dbg("'" .. q.text .. "': " .. #q.acc .. " results")
    finishQuery(q, q.acc)
  end
end

local function onLegacyList()
  local q = current
  if not q or not q.sentAt or q.done or q.processing then return end
  q.processing = true
  C_Timer.After(0.4, function() legacyProcess(q) end)
end

-- ================= RECIPE LEARNING =================
local function isWritItem(lowerName)
  if KNOWN[lowerName] then return true end
  for _, w in pairs(WritPriceDB.writs) do
    if w.crafted:lower() == lowerName then return true end
  end
  return false
end

local function learnModern()
  if not (C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetRecipeSchematic) then return false end
  local ok, ids = pcall(C_TradeSkillUI.GetAllRecipeIDs)
  if not ok or type(ids) ~= "table" then return false end
  local learned = 0
  for _, rid in ipairs(ids) do
    local ok2, info = pcall(C_TradeSkillUI.GetRecipeInfo, rid)
    if ok2 and info and info.name and isWritItem(info.name:lower()) then
      local ok3, sch = pcall(C_TradeSkillUI.GetRecipeSchematic, rid, false)
      if ok3 and sch and sch.reagentSlotSchematics then
        local rg = {}
        for _, slot in ipairs(sch.reagentSlotSchematics) do
          local basic = true
          if Enum and Enum.CraftingReagentType and slot.reagentType then
            basic = slot.reagentType == Enum.CraftingReagentType.Basic
          end
          local r1 = slot.reagents and slot.reagents[1]
          if basic and r1 and r1.itemID then
            rg[#rg + 1] = { id = r1.itemID, name = itemNameByID(r1.itemID), qty = slot.quantityRequired or 1 }
            requestItem(r1.itemID)
          end
        end
        if #rg > 0 then
          WritPriceDB.recipes[info.name:lower()] = { made = sch.quantityMin or 1, reagents = rg }
          learned = learned + 1
        end
      end
    end
  end
  dbg("learned " .. learned .. " writ recipes (modern)")
  return true
end

local function learnLegacy()
  if not (GetNumTradeSkills and GetTradeSkillInfo and GetTradeSkillReagentInfo) then return end
  local learned = 0
  for i = 1, GetNumTradeSkills() do
    local name, kind = GetTradeSkillInfo(i)
    if name and kind ~= "header" and isWritItem(name:lower()) then
      local rg = {}
      for j = 1, GetTradeSkillNumReagents(i) do
        local rn, _, cnt = GetTradeSkillReagentInfo(i, j)
        local link = GetTradeSkillReagentItemLink and GetTradeSkillReagentItemLink(i, j)
        local id = link and tonumber(link:match("item:(%d+)"))
        if rn or id then rg[#rg + 1] = { id = id, name = rn, qty = cnt or 1 } end
      end
      local made = GetTradeSkillNumMade and GetTradeSkillNumMade(i) or 1
      if #rg > 0 then
        WritPriceDB.recipes[name:lower()] = { made = made or 1, reagents = rg }
        learned = learned + 1
      end
    end
  end
  dbg("learned " .. learned .. " writ recipes (legacy)")
end

local learnPending = false
local function queueLearn()
  if learnPending then return end
  learnPending = true
  C_Timer.After(0.5, function()
    learnPending = false
    if not learnModern() then learnLegacy() end
    if rebuild then rebuild() end
  end)
end

-- ================= HELP WINDOW =================
-- The "?" button opens a scrollable help window (the help is too long for a tooltip).
local helpWin
local function toggleHelp(title, lines, anchor)
  if not helpWin then
    local fname = tostring(ADDON_NAME or "WP") .. "HelpFrame"
    helpWin = CreateFrame("Frame", fname, UIParent, "BackdropTemplate")
    if UISpecialFrames then table.insert(UISpecialFrames, fname) end -- Esc closes
    helpWin:SetSize(520, 440)
    helpWin:SetFrameStrata("DIALOG")
    helpWin:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 16,
      insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    helpWin:SetBackdropColor(0.04, 0.04, 0.04, 1)
    local solid = helpWin:CreateTexture(nil, "BACKGROUND", nil, -8)
    solid:SetPoint("TOPLEFT", 4, -4)
    solid:SetPoint("BOTTOMRIGHT", -4, 4)
    solid:SetColorTexture(0.04, 0.04, 0.04, 1)
    helpWin:SetMovable(true)
    helpWin:SetClampedToScreen(true)
    helpWin:EnableMouse(true)
    helpWin:RegisterForDrag("LeftButton")
    helpWin:SetScript("OnDragStart", helpWin.StartMoving)
    helpWin:SetScript("OnDragStop", helpWin.StopMovingOrSizing)
    helpWin.title = helpWin:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    helpWin.title:SetPoint("TOPLEFT", 12, -10)
    local close = CreateFrame("Button", nil, helpWin, "UIPanelCloseButton")
    close:SetSize(22, 22)
    close:SetPoint("TOPRIGHT", -2, -2)
    local sf = CreateFrame("ScrollFrame", nil, helpWin, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 12, -32)
    sf:SetPoint("BOTTOMRIGHT", -30, 10)
    local child = CreateFrame("Frame", nil, sf)
    child:SetSize(470, 10)
    sf:SetScrollChild(child)
    helpWin.text = child:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    helpWin.text:SetPoint("TOPLEFT", 2, -2)
    helpWin.text:SetWidth(466)
    helpWin.text:SetJustifyH("LEFT")
    helpWin.text:SetSpacing(2)
    helpWin.child, helpWin.sf = child, sf
  end
  if helpWin:IsShown() and helpWin.owner == title then helpWin:Hide() return end
  helpWin.owner = title
  helpWin.title:SetText(title)
  local out = {}
  for _, l in ipairs(lines) do
    if l:sub(1, 1) == "#" then
      out[#out + 1] = (#out > 0 and "\n" or "") .. "|cffffd100" .. l:sub(2) .. "|r"
    else
      out[#out + 1] = l
    end
  end
  helpWin.text:SetText(table.concat(out, "\n"))
  helpWin.child:SetHeight(helpWin.text:GetStringHeight() + 8)
  helpWin.sf:SetVerticalScroll(0)
  helpWin:ClearAllPoints()
  if anchor then helpWin:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 4, 0) else helpWin:SetPoint("CENTER") end
  helpWin:Show()
end

-- ================= UI =================
local renderDrop, createDropPanel, dropScanBtn  -- drop box (defined further down)
local frame, tabs, rows, listFrame, emptyText, statusLeft, statusRight, scanBtn, lockBtn = nil, {}, {}, nil, nil, nil, nil, nil, nil
local offset = 0
local currentRows = {}
local cachedByTier
local cheapestRow
local sortButtons = {}

local COLS = {
  { key = "name",  title = "Order",       w = 190, justify = "LEFT" },
  { key = "prof",  title = "Prof",        w = 36,  justify = "LEFT" },
  { key = "writ",  title = "Writ",        w = 92,  justify = "RIGHT" },
  { key = "item",  title = "Item (AH)",   w = 96,  justify = "RIGHT" },
  { key = "craft", title = "Materials",   w = 96,  justify = "RIGHT" },
  { key = "total", title = "Total",       w = 100, justify = "RIGHT" },
  { key = "zone",  title = "Turn-in zone", w = 140, justify = "LEFT", pad = 10 },
  { key = "fp",    title = "Flight",      w = 44,  justify = "LEFT" },
  { key = "done",  title = "Done",        w = 40,  justify = "CENTER" },
}
local FRAME_W = 12 * 2 + 8
for _, c in ipairs(COLS) do FRAME_W = FRAME_W + c.w + 4 + (c.pad or 0) end

local function showTooltip(owner, row)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:SetText(row.w.name, 1, 0.82, 0)
  GameTooltip:AddDoubleLine("Tier", "|c" .. TIER_COLOR[row.tier] .. row.tier .. "|r" .. (row.guessed and " (guess)" or ""), 1, 1, 1)
  GameTooltip:AddDoubleLine("Profession", row.prof, 1, 1, 1, 1, 1, 1)
  GameTooltip:AddDoubleLine("Deliver to", row.zone, 1, 1, 1, 1, 1, 1)
  if row.done then
    GameTooltip:AddDoubleLine("Completed", "|cffff5050yes – one-time quest, this character can't do it again|r", 1, 1, 1)
  else
    GameTooltip:AddDoubleLine("Completed", "|cff00ff00not yet|r", 1, 1, 1)
  end
  local rw = REWARD[row.tier]
  if rw then GameTooltip:AddDoubleLine("Reward", rw.rep .. " reputation, up to " .. money(rw.gold), 1, 1, 1, 1, 1, 1) end
  GameTooltip:AddDoubleLine("Continent", (continentText(row.zone, row.cust)), 1, 1, 1, 1, 1, 1)
  if row.fp then
    local cls, col = fpClass(row.fp.dist)
    local mi = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(row.fp.map)
    GameTooltip:AddDoubleLine("Nearest flight", row.fp.name .. (mi and mi.name and (", " .. mi.name) or "") ..
      string.format(" – %d yd ", row.fp.dist) .. "|c" .. col .. cls .. "|r", 1, 1, 1, 1, 1, 1)
  end
  if row.cust and row.cust.npc then
    local pos = (row.cust.x and row.cust.y) and string.format(" (%.1f, %.1f)", row.cust.x, row.cust.y) or ""
    GameTooltip:AddDoubleLine("Customer", row.cust.npc .. pos, 1, 1, 1, 1, 1, 1)
  elseif row.cust and row.cust.src == "map" then
    local pos = (row.cust.x and row.cust.y) and string.format(" (%.1f, %.1f)", row.cust.x, row.cust.y) or ""
    GameTooltip:AddDoubleLine("Map marker", (row.cust.zone or "?") .. pos, 1, 1, 1, 1, 1, 1)
  end
  GameTooltip:AddLine(" ")
  GameTooltip:AddDoubleLine("Writ (" .. (row.w.n or 1) .. " on AH)", money(row.w.p), 1, 1, 1, 1, 1, 1)
  local itemLabel = row.qty > 1 and (row.w.crafted .. " x" .. row.qty) or row.w.crafted
  GameTooltip:AddDoubleLine("Buy: " .. itemLabel, money(row.itemCost), 1, 1, 1, 1, 1, 1)
  if row.recipe then
    GameTooltip:AddLine("Craft (" .. row.crafts .. "x, makes " .. (row.recipe.made or 1) .. "):", 1, 1, 1)
    for _, m in ipairs(row.mats) do
      local p = m.p and (money(m.p * m.qty) .. (m.est and " |cff808080(vendor est.)|r" or "")) or money(nil)
      GameTooltip:AddDoubleLine("   " .. m.qty .. " x " .. m.name, p, 0.8, 0.8, 0.8, 1, 1, 1)
    end
    GameTooltip:AddDoubleLine("   Materials total", money(row.craftCost), 0.8, 0.8, 0.8, 1, 1, 1)
  else
    GameTooltip:AddLine("Materials unknown – open the profession window", 0.6, 0.6, 0.6)
    GameTooltip:AddLine("once (only recipes you know).", 0.6, 0.6, 0.6)
  end
  GameTooltip:AddLine(" ")
  if row.how then
    GameTooltip:AddDoubleLine("Cheapest way", row.how == "craft" and "craft it" or "buy the item", 1, 1, 1, 0, 1, 0)
  end
  GameTooltip:AddDoubleLine("Total", money(row.total), 1, 1, 1, 1, 1, 1)
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine("Left click: search the writ on the AH", 0.5, 0.8, 1)
  GameTooltip:AddLine("Right click: search the order item on the AH", 0.5, 0.8, 1)
  GameTooltip:Show()
end

-- Put a name into the Auction House search box and search for it
local function searchAH(text)
  if not text then return end
  -- the price graph (MarketHistory) follows the item you look at
  if MarketHistory and MarketHistory.Select then pcall(MarketHistory.Select, text) end
  if not ahOpen then
    print_("|cffffff00WritPrice: open the Auction House first.|r")
    return
  end
  if scanning then
    print_("|cffffff00WritPrice: wait until the scan is done.|r")
    return
  end
  -- modern Auction House
  local ahf = AuctionHouseFrame
  if ahf and ahf.SearchBar and ahf.SearchBar.SearchBox then
    if ahf.SetDisplayMode and AuctionHouseFrameDisplayMode and AuctionHouseFrameDisplayMode.Buy then
      pcall(ahf.SetDisplayMode, ahf, AuctionHouseFrameDisplayMode.Buy)
    end
    local bar = ahf.SearchBar
    bar.SearchBox:SetText(text)
    if bar.StartSearch then
      pcall(bar.StartSearch, bar)
    elseif bar.SearchButton then
      bar.SearchButton:Click()
    end
    return
  end
  -- old Auction House
  if BrowseName then
    if AuctionFrameTab1 and AuctionFrameTab1.Click then pcall(AuctionFrameTab1.Click, AuctionFrameTab1) end
    BrowseName:SetText(text)
    if AuctionFrameBrowse_Search then
      pcall(AuctionFrameBrowse_Search)
    elseif BrowseSearchButton then
      BrowseSearchButton:Click()
    end
    return
  end
  print_("|cffff0000WritPrice: couldn't find the Auction House search box.|r")
end

local function getRow(i)
  if rows[i] then return rows[i] end
  local r = CreateFrame("Button", nil, listFrame)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r:SetScript("OnClick", function(self, button)
    local row = self.data
    if not row then return end
    if IsShiftKeyDown() and ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() then
      ChatEdit_GetActiveWindow():Insert(row.w.crafted)
      return
    end
    if button == "RightButton" then searchAH(row.w.crafted) else searchAH(row.w.name) end
  end)
  r:SetSize(FRAME_W - 24, ROW_H)
  r:SetPoint("TOPLEFT", listFrame, "TOPLEFT", 0, -(i - 1) * ROW_H)
  r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
  r.bg = r:CreateTexture(nil, "BACKGROUND")
  r.bg:SetAllPoints()
  r.cells = {}
  local x = 4
  for ci, c in ipairs(COLS) do
    x = x + (c.pad or 0)
    local fs = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("LEFT", r, "LEFT", x, 0)
    fs:SetWidth(c.w)
    fs:SetJustifyH(c.justify)
    fs:SetWordWrap(false)
    r.cells[c.key] = fs
    x = x + c.w + 4
  end
  r:SetScript("OnEnter", function(self) if self.data then showTooltip(self, self.data) end end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rows[i] = r
  return r
end

local function renderList()
  if not frame then return end
  local list = currentRows
  local maxOff = math.max(#list - MAX_ROWS, 0)
  if offset > maxOff then offset = maxOff end
  if offset < 0 then offset = 0 end
  for i = 1, MAX_ROWS do
    local r = getRow(i)
    local row = list[i + offset]
    if row then
      r.data = row
      local cheapest = (row == cheapestRow)
      local nameTxt = row.w.crafted .. (row.qty > 1 and (" x" .. row.qty) or "") .. (row.guessed and " |cff808080(?)|r" or "")
      r.cells.name:SetText((cheapest and "|cff00ff00» " or "") .. nameTxt .. (cheapest and "|r" or ""))
      r.cells.prof:SetText(row.prof)
      local zoneTxt = row.zone or "?"
      if zoneTxt:find("?", 1, true) then zoneTxt = "|cff808080" .. zoneTxt .. "|r" end
      r.cells.zone:SetText(zoneTxt)
      local cls, col = fpClass(row.fpDist)
      r.cells.fp:SetText(cls and ("|c" .. col .. cls .. "|r") or "|cff808080-|r")
      r.cells.done:SetText(row.done and "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t" or "|cff808080-|r")
      if row.done then r.cells.name:SetText("|cff808080" .. row.w.crafted .. (row.qty > 1 and (" x" .. row.qty) or "") .. "|r") end
      r.cells.writ:SetText(money(row.w.p))
      local itemTxt = money(row.itemCost)
      local craftTxt = money(row.craftCost) .. (row.craftEst and "|cff808080~|r" or "")
      if row.how == "buy" then craftTxt = "|cff808080" .. craftTxt .. "|r"
      elseif row.how == "craft" then itemTxt = "|cff808080" .. itemTxt .. "|r" end
      r.cells.item:SetText(itemTxt)
      r.cells.craft:SetText(craftTxt)
      r.cells.total:SetText(money(row.total))
      if cheapest then r.bg:SetColorTexture(0, 0.6, 0, 0.18)
      elseif i % 2 == 0 then r.bg:SetColorTexture(1, 1, 1, 0.04)
      else r.bg:SetColorTexture(0, 0, 0, 0) end
      r:Show()
    else
      r.data = nil
      r:Hide()
    end
  end
  emptyText:SetShown(#list == 0)
end

function updateStatus()
  if not frame then return end
  if scanning then
    statusRight:SetText(string.format("|cffffff00Scanning %d / %d ...|r", scanDone, math.max(scanTotal, scanDone)))
  else
    statusRight:SetText("Last scan: " .. ago(WritPriceDB.lastScan))
  end
  if scanBtn then
    if ahOpen and not scanning then scanBtn:Enable() else scanBtn:Disable() end
  end
  if dropScanBtn then
    if ahOpen and not scanning then dropScanBtn:Enable() else dropScanBtn:Disable() end
  end
end

local function selectTab(tier)
  WritPriceDB.tab = tier
  offset = 0
  rebuild()
end

function rebuild()
  if not frame then return end
  cachedByTier = buildRows()
  for _, tier in ipairs(TIERS) do
    local b = tabs[tier]
    b:SetText("|c" .. TIER_COLOR[tier] .. tier .. "|r (" .. #cachedByTier[tier] .. ")")
    if tier == WritPriceDB.tab then b:LockHighlight() else b:UnlockHighlight() end
  end
  currentRows = cachedByTier[WritPriceDB.tab] or {}
  cheapestRow = nil
  for _, row in ipairs(currentRows) do
    if row.total and not row.done and (not cheapestRow or row.total < cheapestRow.total) then cheapestRow = row end
  end
  local first = cheapestRow
  for key, b in pairs(sortButtons) do
    local active = (WritPriceDB.sortBy or "total") == key
    b:SetText(b.label .. (active and (WritPriceDB.sortDesc and " v" or " ^") or ""))
    if active then b:LockHighlight() else b:UnlockHighlight() end
  end
  if first and first.total then
    statusLeft:SetText("Cheapest: |cff00ff00" .. first.w.crafted .. "|r  " .. money(first.total))
  else
    statusLeft:SetText("")
  end
  renderList()
  if renderDrop then renderDrop() end
  updateStatus()
end

local function updateLockButton()
  if lockBtn then lockBtn:SetText(WritPriceDB.locked and "Unlock" or "Lock") end
end

local function createUI()
  if frame then return end
  frame = CreateFrame("Frame", "WritPriceFrame", UIParent, "BackdropTemplate")
  frame:SetSize(FRAME_W, 30 + 26 + 20 + MAX_ROWS * ROW_H + 40)
  frame:SetPoint("CENTER")
  frame:SetFrameStrata("HIGH")
  frame:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
  })
  frame:SetBackdropColor(0.06, 0.06, 0.06, 1)
  frame:SetAlpha(1)
  local solid = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
  solid:SetPoint("TOPLEFT", 4, -4)
  solid:SetPoint("BOTTOMRIGHT", -4, 4)
  solid:SetColorTexture(0.06, 0.06, 0.06, 1)
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self) if not WritPriceDB.locked then self:StartMoving() end end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    WritPriceDB.pos = { p, rp, x, y }
  end)
  frame:SetScript("OnShow", function()
    -- only one of the two windows (Writs / Crates) open at a time
    local other = _G["WaylaidCratesFrame"]
    if other and other:IsShown() then other:Hide() end
    rebuild()
  end)
  if UISpecialFrames then table.insert(UISpecialFrames, "WritPriceFrame") end -- Esc closes

  local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 12, -10)
  title:SetText("Craftsman's Writs – cheapest orders")

  local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
  close:SetSize(22, 22)
  close:SetPoint("TOPRIGHT", -2, -2)
  close:SetScript("OnClick", function() frame:Hide() end)

  lockBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  lockBtn:SetSize(56, 18)
  lockBtn:SetPoint("RIGHT", close, "LEFT", -2, 0)
  lockBtn:SetScript("OnClick", function()
    WritPriceDB.locked = not WritPriceDB.locked
    updateLockButton()
  end)
  updateLockButton()

  scanBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  scanBtn:SetSize(70, 18)
  scanBtn:SetPoint("RIGHT", lockBtn, "LEFT", -4, 0)
  scanBtn:SetText("Scan AH")
  scanBtn:SetScript("OnClick", startScan)

  -- "?" help button
  local helpBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  helpBtn:SetSize(22, 18)
  helpBtn:SetPoint("RIGHT", scanBtn, "LEFT", -4, 0)
  helpBtn:SetText("?")
  local HELP = {
    "#Getting started",
    "1. Open your profession window once on each character. This saves the materials of the writ recipes you know.",
    "2. Open the Auction House and press Scan AH (or right click the Writs button or the minimap icon). The addon finds every Craftsman's Writ on the AH and prices its order item and materials.",
    "   Or run Auctionator's Full Scan: the writs and prices are taken from it too (/writ ator = on / off).",
    "#The list",
    "Tabs: Journeyman, Expert and Artisan writs.",
    "Total = writ price + the cheaper of: buying the order item, or buying its materials.",
    "Grey price = the more expensive way.   ~ = vendor price estimate.",
    "|cff00ff00Green row (»)|r = cheapest order in the tab.   (?) after a name = the tier is a guess.",
    "Turn-in zone = where the writ is delivered (grey ? = customer not known yet; it is saved when you turn the writ in).",
    "Flight = customer to the nearest flight master of your faction: |cff40ff40Close|r / |cffffd040Med|r / |cffff5050Far|r (limits: /writ fp).",
    "Done = |TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t this character has already completed that writ. Writs are one-time quests since 8 December 2026: a done writ is grey, goes to the bottom and is never the cheapest (/writ done hides them).",
    "Reward per writ: Journeyman 175 rep / up to 1g, Expert 225 rep / up to 2g 50s, Artisan 300 rep / up to 6g. Special Deliveries (after You're Hired!): any 3 writs = 4000 rep + 30 Merchant's Favor.",
    "Sort: Prof, Total, Zone or Flight. Click again to reverse.",
    "Hover a row: materials, customer, continent and the cheapest way.",
    "Left click a row: search the writ on the AH.  Right click: search the order item.  Shift + click: name into chat.",
    "#Drop box (under the window)",
    "Drag a writ from your bags onto the slot (left click on the slot: the next writ from your bags, right click: clear).",
    "It shows the order item, its materials and their AH prices. Click a line to search it on the AH. Prices that are missing or old are scanned when you drop it while the AH is open; Scan prices scans only these items.",
    "Sell or keep: compares completing your writ with selling it (1c under the cheapest listing, 5 % AH cut + deposit counted) and buying another writ of the same tier. |cff00ff00SELL IT|r is suggested only from 10 silver saved. Click the line to search the suggested writ.",
    "#Item tooltips and bags",
    "Writ tooltip: where it is delivered, the customer and the continent (|cffff9933Kalimdor|r / |cff3fa9ffEastern Kingdoms|r).",
    "Scroll tag in the corner of a bag slot = an item that some writ asks for. Its tooltip shows the tier, profession, turn-in and the writ's AH price.",
    "|cff4dc7ffLight blue glow|r = the same items glow, so you see at once when you loot something a writ wants. The tooltip says if you have that writ (bags or quest log).",
    "#Buttons and icons",
    "Writs button beside the AH: left click open / close this window, right click scan.",
    "Graph button (MarketHistory addon): price curve of the item you click in the list or drop box.",
    "Minimap icon: left click show / hide, right click scan, drag to move.",
    "#Commands",
    "/writ – show / hide the window      /writ scan – scan the AH",
    "/writ lock | unlock – lock the window",
    "/writ minimap | minimaplock – hide / lock the minimap icon",
    "/writ auto – open the window together with the AH on / off",
    "/writ tier J|E|A Item Name – move a writ with a guessed tier",
    "/writ fp <close> <med> – Flight column limits in yards (default 350 1000)",
    "/writ ah 2|8|24 – auction length used by sell or keep (deposit)",
    "/writ minprofit 10 – smallest saving (silver) that suggests a swap",
    "/writ glow – light blue glow on / off      /writ tag – scroll tag on / off",
    "/writ learned – customers captured from your own turn-ins",
    "/writ ator – take prices from Auctionator's Full Scan on / off (default on)",
    "/writ done – hide / show the writs you have already completed",
    "/writ reset – clear prices (learned materials stay)      /writ debug – debug messages",
  }
  local function showHelp(self)
    toggleHelp("WritPrice – help", HELP, frame)
  end
  helpBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:SetText("Help")
    GameTooltip:AddLine("Click: how the list, drop box and tooltips work", 1, 1, 1)
    GameTooltip:Show()
  end)
  helpBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  helpBtn:SetScript("OnClick", function(self)
    GameTooltip:Hide()
    showHelp(self)
  end)

  -- tabs
  local prev
  for _, tier in ipairs(TIERS) do
    local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    b:SetSize(150, 22)
    if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 12, -30) end
    b:SetScript("OnClick", function() selectTab(tier) end)
    tabs[tier] = b
    prev = b
  end

  -- sort buttons (click again = reverse order)
  local sorts = { { "fp", "Flight" }, { "zone", "Zone" }, { "total", "Total" }, { "prof", "Prof" } }
  local nextTo
  for _, s in ipairs(sorts) do
    local key, label = s[1], s[2]
    local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    b:SetSize(64, 22)
    if nextTo then b:SetPoint("RIGHT", nextTo, "LEFT", -4, 0) else b:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -12, -30) end
    b.label = label
    b:SetScript("OnClick", function()
      if (WritPriceDB.sortBy or "total") == key then
        WritPriceDB.sortDesc = not WritPriceDB.sortDesc
      else
        WritPriceDB.sortBy, WritPriceDB.sortDesc = key, nil
      end
      offset = 0
      rebuild()
    end)
    sortButtons[key] = b
    nextTo = b
  end
  local sortLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  sortLabel:SetPoint("RIGHT", nextTo, "LEFT", -6, 0)
  sortLabel:SetText("Sort:")

  -- column headers
  local x = 16
  for _, c in ipairs(COLS) do
    x = x + (c.pad or 0)
    local h = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    h:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -60)
    h:SetWidth(c.w)
    h:SetJustifyH(c.justify)
    h:SetText(c.title)
    x = x + c.w + 4
  end

  listFrame = CreateFrame("Frame", nil, frame)
  listFrame:SetPoint("TOPLEFT", 12, -76)
  listFrame:SetSize(FRAME_W - 24, MAX_ROWS * ROW_H)
  listFrame:EnableMouseWheel(true)
  listFrame:SetScript("OnMouseWheel", function(_, delta)
    offset = offset - delta * 3
    renderList()
  end)

  emptyText = listFrame:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  emptyText:SetPoint("TOP", 0, -40)
  emptyText:SetText("No writs in this tier yet – open the Auction House and press Scan AH.")

  statusLeft = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  statusLeft:SetPoint("BOTTOMLEFT", 14, 22)
  statusRight = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  statusRight:SetPoint("BOTTOMRIGHT", -14, 22)
  local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("BOTTOMLEFT", 14, 9)
  hint:SetText("Total = writ + cheaper of item / materials.  Grey = more expensive way.  ~ = vendor estimate.  Click: AH search (L = writ, R = item).")

  if WritPriceDB.pos then
    local p = WritPriceDB.pos
    frame:ClearAllPoints()
    frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  end
  createDropPanel()
  frame:Hide()
  C_Timer.NewTicker(30, function() if frame:IsShown() and not scanning then updateStatus() end end)
end

local DROP = {
  db = function() return WritPriceDB end,
  accept = function(name) return craftedFromWrit(name) ~= nil end,
  empty = "Drop a Craftsman's Writ here",
  wrong = "|cffffff00WritPrice: that is not a Craftsman's Writ.|r",
  none = "|cffffff00WritPrice: no Craftsman's Writs in your bags.|r",
}
-- ================= SELL OR KEEP =================
-- Is it cheaper to sell the one you have and buy another one from the AH?
-- Selling costs the AH cut (5 %) and the deposit (vendor price x 5 / 20 / 60 %
-- for 2 / 8 / 24 h, at least 1 copper). WoW Forever has one shared AH (no neutral AH). The deposit is counted as a cost:
-- you lose it if the auction doesn't sell. You sell 1 copper under the cheapest listing.
-- A swap is only suggested when it saves at least MIN_PROFIT (default 10 silver).
local DEPOSIT_RATE = { [2] = 0.05, [8] = 0.20, [24] = 0.60 }
local function sellNet(price, vendorSell)
  local db = DROP.db()
  local hours = db.ahHours or 8
  local rate = DEPOSIT_RATE[hours] or 0.20
  local deposit = math.max(math.floor((vendorSell or 0) * rate), 1)
  local sale = math.max(price - 1, 1)
  local cut = math.floor(sale * 0.05)
  return sale - cut - deposit, sale, cut, deposit
end
local function minProfit() return DROP.db().minProfit or 1000 end
local function vendorSellOf(d)
  return GetItemInfoC and select(11, GetItemInfoC(d.link or d.id or d.name)) or 0
end
local function feeText(sale, cut, dep)
  return "|cff808080(sell " .. money(sale) .. " − cut " .. money(cut) .. " − deposit " .. money(dep) .. ")|r"
end

function DROP.build(d)
  local crafted = craftedFromWrit(d.name)
  if not crafted then return nil end
  local row = computeRow({ name = d.name, crafted = crafted, p = 0, n = 0, id = d.id })
  local lines, names = {}, { crafted }
  local qtyTxt = row.qty > 1 and (" x" .. row.qty) or ""
  lines[#lines + 1] = { left = "Buy the item: " .. crafted .. qtyTxt, right = money(row.itemCost), search = crafted, best = row.how == "buy" }
  if row.recipe then
    for _, m in ipairs(row.mats) do
      lines[#lines + 1] = { left = "   " .. m.qty .. " x " .. m.name,
        right = m.p and (money(m.p * m.qty) .. (m.est and "|cff808080~|r" or "")) or money(nil), search = m.name }
      names[#names + 1] = m.name
    end
    lines[#lines + 1] = { left = "Materials total" .. (row.crafts > 1 and (" (" .. row.crafts .. " crafts)") or ""),
      right = money(row.craftCost) .. (row.craftEst and "|cff808080~|r" or ""), best = row.how == "craft" }
  end
  local sub = "|c" .. TIER_COLOR[row.tier] .. row.tier .. "|r  ·  " .. row.prof .. "  ·  deliver to " .. (row.zone or "?")
    .. ((row.cust and row.cust.npc) and (" (" .. row.cust.npc .. ")") or "") .. "  ·  " .. (continentText(row.zone, row.cust))
  if row.done then sub = sub .. "  ·  |cffff5050completed|r" end
  local info
  if row.best then
    info = "Cheapest: |cff00ff00" .. (row.how == "craft" and "craft it" or "buy the item") .. "|r  " .. money(row.best)
  else
    info = "|cff808080No AH prices yet – open the AH (prices are scanned when you drop it).|r"
  end
  if not row.recipe then info = info .. "  |cff808080Materials unknown – open your profession window once.|r" end
  for _, w in pairs(WritPriceDB.writs) do
    if w.name == d.name and w.p then info = info .. "   |cffaaaaaaWrit on the AH: " .. money(w.p) .. "|r" break end
  end
  -- sell this writ and buy another writ of the same tier?
  local my
  for _, w in pairs(WritPriceDB.writs) do if w.name == d.name then my = w break end end
  local verdict, vsearch
  if row.done then
    -- one-time quest already completed: the writ is only worth what it sells for
    if my then
      local net, sale, cut, dep = sellNet(my.p, vendorSellOf(d))
      verdict = "|cff00ff00SELL IT|r – you have already completed this writ (one-time quest).  You get |cff00ff00" .. money(net) .. "|r  " .. feeText(sale, cut, dep)
    else
      verdict = "|cff00ff00SELL IT|r – you have already completed this writ (one-time quest). |cff808080Not on the AH now, so set your own price.|r"
    end
  elseif not row.best then
    verdict = "|cff808080Sell or keep: no price yet for completing this writ.|r"
  elseif not my then
    verdict = "|cffffff00KEEP IT|r – |cff808080this writ isn't on the AH now, so there's no sale price to compare.|r"
  else
    local net, sale, cut, dep = sellNet(my.p, vendorSellOf(d))
    local best, bestRow
    for _, w in pairs(WritPriceDB.writs) do
      if w.name ~= d.name then
        local r2 = computeRow(w)
        if r2.tier == row.tier and r2.total and not r2.done then
          local gain = row.best - (r2.total - net)
          if not best or gain > best then best, bestRow = gain, r2 end
        end
      end
    end
    if best and best >= minProfit() then
      verdict = "|cff00ff00SELL IT|r and buy |cffffd100" .. bestRow.w.crafted .. "|r (writ " .. money(bestRow.w.p) .. " + "
        .. (bestRow.how == "craft" and "materials " or "item ") .. money(bestRow.best) .. "):  saves |cff00ff00" .. money(best) .. "|r  " .. feeText(sale, cut, dep)
      vsearch = bestRow.w.name
    elseif best then
      verdict = "|cffffff00KEEP IT|r – best swap (" .. bestRow.w.crafted .. ") " .. (best > 0 and ("saves only " .. money(best)) or ("costs " .. money(-best) .. " more"))
        .. "  " .. feeText(sale, cut, dep)
      vsearch = bestRow.w.name
    else
      verdict = "|cffffff00KEEP IT|r – no other " .. row.tier .. " writ with prices on the AH.  " .. feeText(sale, cut, dep)
    end
  end
  return { title = "|cffffd100" .. crafted .. qtyTxt .. "|r", sub = sub, info = info, lines = lines, scanNames = names,
    verdict = verdict, verdictSearch = vsearch }
end

-- ================= DROP BOX =================
-- Drag a Craftsman's Writ from your bags onto the slot under the window: it shows what the
-- materials cost on the AH, and every line is a link that searches the AH.
-- Left click on the slot (no item on cursor) = the next one from your bags, right click = clear.
local DROP_H = 172
local DROP_ROWS = 5            -- lines per column (2 columns)
local dropPanel, dropSlot, dropIcon, dropTitle, dropSub, dropInfo, dropVerdict
local dropLines = {}
local dropped                  -- { id, link, name }

local function cursorItem()
  if not GetCursorInfo then return nil end
  local kind, id, link = GetCursorInfo()
  if kind == "item" then return id, link end
end

local function bagItemsMatching()
  local out, seen = {}, {}
  local numSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
  if not numSlots then return out end
  for bag = 0, 4 do
    for slot = 1, (numSlots(bag) or 0) do
      local link
      if C_Container and C_Container.GetContainerItemInfo then
        local info = C_Container.GetContainerItemInfo(bag, slot)
        link = info and info.hyperlink
      elseif GetContainerItemInfo then
        link = select(7, GetContainerItemInfo(bag, slot))
      end
      local name = link and link:match("%[(.-)%]")
      if name and DROP.accept(name) and not seen[name:lower()] then
        seen[name:lower()] = true
        out[#out + 1] = { id = tonumber(link:match("item:(%d+)")), link = link, name = name }
      end
    end
  end
  return out
end

-- names that have no price yet (or an old one) and were not tried in the last 10 min
local function needsScan(names)
  local now = time()
  for _, n in ipairs(names) do
    local k = n:lower()
    local e = DROP.db().prices[k]
    local tried = triedAt[k]
    if (not e and (not tried or now - tried > 600)) or (e and e.t and now - e.t > 1800 and (not tried or now - tried > 600)) then
      return true
    end
  end
  return false
end

local function setDropped(id, link, quiet)
  local name = (link and link:match("%[(.-)%]")) or itemNameByID(id)
  if not name then return end
  if not DROP.accept(name) then
    print_(DROP.wrong)
    return
  end
  dropped = { id = id or (link and tonumber(link:match("item:(%d+)"))), link = link, name = name }
  if MarketHistory and MarketHistory.Select then pcall(MarketHistory.Select, name) end
  DROP.db().dropped = { id = dropped.id, link = link, name = name }
  renderDrop()
  if quiet then return end
  -- AH open: fetch the prices that are missing or old
  if ahOpen and not scanning then
    local d = DROP.build(dropped)
    if d and d.scanNames and #d.scanNames > 0 and needsScan(d.scanNames) then
      startItemScan(d.scanNames, name)
    end
  end
end

local function nextFromBags()
  local list = bagItemsMatching()
  if #list == 0 then print_(DROP.none) return end
  local idx = 1
  if dropped then
    for i, it in ipairs(list) do
      if it.name == dropped.name then idx = (i % #list) + 1 end
    end
  end
  setDropped(list[idx].id, list[idx].link)
end

local function dropLine(i)
  if dropLines[i] then return dropLines[i] end
  local colW = math.floor((FRAME_W - 36) / 2)
  local col = math.floor((i - 1) / DROP_ROWS)
  local rowN = (i - 1) % DROP_ROWS
  local b = CreateFrame("Button", nil, dropPanel)
  b:SetSize(colW, 16)
  b:SetPoint("TOPLEFT", dropPanel, "TOPLEFT", 12 + col * (colW + 12), -60 - rowN * 16)
  b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints()
  b.l = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.l:SetPoint("LEFT", 4, 0)
  b.l:SetWidth(colW - 110)
  b.l:SetJustifyH("LEFT")
  b.l:SetWordWrap(false)
  b.r = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.r:SetPoint("RIGHT", -4, 0)
  b.r:SetWidth(104)
  b.r:SetJustifyH("RIGHT")
  b:RegisterForClicks("LeftButtonUp")
  b:SetScript("OnClick", function(self)
    if not self.search then return end
    if IsShiftKeyDown() and ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() then
      ChatEdit_GetActiveWindow():Insert(self.search)
      return
    end
    searchAH(self.search)
  end)
  b:SetScript("OnEnter", function(self)
    if not self.search then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.search, 1, 0.82, 0)
    GameTooltip:AddLine(ahOpen and "Click: search it on the Auction House" or "Open the Auction House, then click to search it", 0.5, 0.8, 1)
    GameTooltip:AddLine("Shift + click: put the name into chat", 0.5, 0.8, 1)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  dropLines[i] = b
  return b
end

function renderDrop()
  if not dropPanel then return end
  local maxLines = DROP_ROWS * 2
  if not dropped then
    dropIcon:SetTexture(nil)
    dropTitle:SetText("|cffffd100" .. DROP.empty .. "|r")
    dropSub:SetText("|cff808080Drag it from your bags onto the slot, or click the slot to take the next one from your bags.|r")
    dropInfo:SetText("")
    dropVerdict.text:SetText("")
    dropVerdict.search = nil
    for i = 1, maxLines do if dropLines[i] then dropLines[i]:Hide() end end
    return
  end
  local tex = (GetItemInfoC and select(10, GetItemInfoC(dropped.link or dropped.id)))
    or (GetItemIcon and dropped.id and GetItemIcon(dropped.id))
  dropIcon:SetTexture(tex or "Interface\\Icons\\INV_Misc_QuestionMark")
  local d = DROP.build(dropped) or {}
  dropTitle:SetText(d.title or dropped.name)
  dropSub:SetText(d.sub or "")
  dropInfo:SetText(d.info or "")
  dropVerdict.text:SetText(d.verdict or "")
  dropVerdict.search = d.verdictSearch
  local lines = d.lines or {}
  for i = 1, maxLines do
    local e = lines[i]
    if i == maxLines and #lines > maxLines then
      e = { left = "|cff808080… " .. (#lines - maxLines + 1) .. " more (see the list)|r", right = "" }
    end
    if e then
      local b = dropLine(i)
      b.l:SetText(e.left or "")
      b.r:SetText(e.right or "")
      b.search = e.search
      if e.best then b.bg:SetColorTexture(0, 0.6, 0, 0.18) else b.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.04 or 0) end
      b:Show()
    elseif dropLines[i] then
      dropLines[i]:Hide()
    end
  end
end

function createDropPanel()
  if dropPanel then return end
  dropPanel = CreateFrame("Frame", nil, frame, "BackdropTemplate")
  dropPanel:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, 2)
  dropPanel:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", 0, 2)
  dropPanel:SetHeight(DROP_H)
  dropPanel:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
  })
  dropPanel:SetBackdropColor(0.06, 0.06, 0.06, 1)
  local solid = dropPanel:CreateTexture(nil, "BACKGROUND", nil, -8)
  solid:SetPoint("TOPLEFT", 4, -4)
  solid:SetPoint("BOTTOMRIGHT", -4, 4)
  solid:SetColorTexture(0.06, 0.06, 0.06, 1)
  -- dragging the panel moves the whole window
  dropPanel:EnableMouse(true)
  dropPanel:RegisterForDrag("LeftButton")
  dropPanel:SetScript("OnDragStart", function() local s = frame:GetScript("OnDragStart"); if s then s(frame) end end)
  dropPanel:SetScript("OnDragStop", function() local s = frame:GetScript("OnDragStop"); if s then s(frame) end end)
  -- keep the panel on screen too
  if frame.SetClampRectInsets then frame:SetClampRectInsets(0, 0, 0, -DROP_H) end

  dropSlot = CreateFrame("Button", nil, dropPanel)
  dropSlot:SetSize(40, 40)
  dropSlot:SetPoint("TOPLEFT", 12, -10)
  local slotBg = dropSlot:CreateTexture(nil, "BACKGROUND")
  slotBg:SetPoint("TOPLEFT", -10, 10)
  slotBg:SetPoint("BOTTOMRIGHT", 10, -10)
  slotBg:SetTexture("Interface\\Buttons\\UI-EmptySlot")
  dropIcon = dropSlot:CreateTexture(nil, "ARTWORK")
  dropIcon:SetAllPoints()
  dropSlot:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  dropSlot:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  dropSlot:RegisterForDrag("LeftButton")
  local function takeCursor()
    local id, link = cursorItem()
    if id or link then
      ClearCursor() -- the item goes back to your bag
      setDropped(id, link)
      return true
    end
  end
  dropSlot:SetScript("OnReceiveDrag", takeCursor)
  dropSlot:SetScript("OnClick", function(_, button)
    if takeCursor() then return end
    if button == "RightButton" then
      dropped = nil
      DROP.db().dropped = nil
      renderDrop()
    else
      nextFromBags()
    end
  end)
  dropSlot:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if dropped and dropped.link then
      GameTooltip:SetHyperlink(dropped.link)
    else
      GameTooltip:SetText(DROP.empty, 1, 0.82, 0)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Drag & drop: show this one", 0.5, 0.8, 1)
    GameTooltip:AddLine("Left click: next one from your bags", 0.5, 0.8, 1)
    GameTooltip:AddLine("Right click: clear", 0.5, 0.8, 1)
    GameTooltip:Show()
  end)
  dropSlot:SetScript("OnLeave", function() GameTooltip:Hide() end)

  dropScanBtn = CreateFrame("Button", nil, dropPanel, "UIPanelButtonTemplate")
  dropScanBtn:SetSize(96, 20)
  dropScanBtn:SetPoint("TOPRIGHT", -12, -10)
  dropScanBtn:SetText("Scan prices")
  dropScanBtn:SetScript("OnClick", function()
    if not dropped then return end
    local d = DROP.build(dropped)
    if d and d.scanNames and #d.scanNames > 0 then startItemScan(d.scanNames, dropped.name) end
  end)
  dropScanBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Scan prices")
    GameTooltip:AddLine("Scans only the items of the box (AH must be open).", 1, 1, 1)
    GameTooltip:Show()
  end)
  dropScanBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  dropScanBtn:Disable()

  dropTitle = dropPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  dropTitle:SetPoint("TOPLEFT", dropSlot, "TOPRIGHT", 10, 0)
  dropTitle:SetPoint("RIGHT", dropScanBtn, "LEFT", -10, 0)
  dropTitle:SetJustifyH("LEFT")
  dropTitle:SetWordWrap(false)
  dropSub = dropPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  dropSub:SetPoint("TOPLEFT", dropTitle, "BOTTOMLEFT", 0, -3)
  dropSub:SetPoint("RIGHT", dropPanel, "RIGHT", -12, 0)
  dropSub:SetJustifyH("LEFT")
  dropSub:SetWordWrap(false)
  dropInfo = dropPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  dropInfo:SetPoint("TOPLEFT", dropSub, "BOTTOMLEFT", 0, -3)
  dropInfo:SetPoint("RIGHT", dropPanel, "RIGHT", -12, 0)
  dropInfo:SetJustifyH("LEFT")
  dropInfo:SetWordWrap(false)

  -- sell-or-keep verdict (click: search the suggested one on the AH)
  dropVerdict = CreateFrame("Button", nil, dropPanel)
  dropVerdict:SetPoint("TOPLEFT", dropPanel, "TOPLEFT", 12, -60 - DROP_ROWS * 16 - 4)
  dropVerdict:SetPoint("RIGHT", dropPanel, "RIGHT", -12, 0)
  dropVerdict:SetHeight(18)
  dropVerdict:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
  local vbg = dropVerdict:CreateTexture(nil, "BACKGROUND")
  vbg:SetAllPoints()
  vbg:SetColorTexture(1, 1, 1, 0.06)
  dropVerdict.text = dropVerdict:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  dropVerdict.text:SetPoint("LEFT", 4, 0)
  dropVerdict.text:SetPoint("RIGHT", -4, 0)
  dropVerdict.text:SetJustifyH("LEFT")
  dropVerdict.text:SetWordWrap(false)
  dropVerdict:SetScript("OnClick", function(self) if self.search then searchAH(self.search) end end)
  dropVerdict:SetScript("OnEnter", function(self)
    local db = DROP.db()
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Sell it or keep it?", 1, 0.82, 0)
    GameTooltip:AddLine("Compares completing the one you have with selling it", 1, 1, 1)
    GameTooltip:AddLine("(1c under the cheapest listing) and buying another one.", 1, 1, 1)
    GameTooltip:AddLine(string.format("Fees: 5 %% AH cut + deposit (%d h auction; lost if it doesn't sell).",
      db.ahHours or 8), 0.8, 0.8, 0.8)
    GameTooltip:AddLine("A swap is suggested only from " .. money(minProfit()) .. " saved.", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Only writs of the same tier are compared.", 0.6, 0.6, 0.6)
    if self.search then GameTooltip:AddLine("Click: search " .. self.search .. " on the AH", 0.5, 0.8, 1) end
    GameTooltip:Show()
  end)
  dropVerdict:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- the last one you dropped (saved)
  local s = DROP.db().dropped
  if s and s.name and DROP.accept(s.name) then dropped = { id = s.id, link = s.link, name = s.name } end
  renderDrop()
end

-- ================= MINIMAP BUTTON =================
local minimapBtn
local function positionMinimapButton()
  local angle = math.rad(WritPriceDB.minimapAngle or 160)
  local r = (Minimap:GetWidth() / 2) + 5
  minimapBtn:ClearAllPoints()
  minimapBtn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function toggleFrame()
  if frame:IsShown() then frame:Hide() else frame:Show() end
end

local function createMinimapButton()
  if minimapBtn or not Minimap then return end
  minimapBtn = CreateFrame("Button", "WritPriceMinimapButton", Minimap)
  minimapBtn:SetSize(31, 31)
  minimapBtn:SetFrameStrata("MEDIUM")
  minimapBtn:SetFrameLevel(8)
  minimapBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  minimapBtn:RegisterForDrag("LeftButton")
  minimapBtn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

  local bg = minimapBtn:CreateTexture(nil, "BACKGROUND")
  bg:SetSize(20, 20)
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  bg:SetPoint("TOPLEFT", 7, -5)
  local icon = minimapBtn:CreateTexture(nil, "ARTWORK")
  icon:SetSize(18, 18)
  icon:SetPoint("TOPLEFT", 7, -6)
  icon:SetTexture("Interface\\Icons\\INV_Scroll_03")
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  local border = minimapBtn:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetPoint("TOPLEFT")

  minimapBtn:SetScript("OnClick", function(_, button)
    if button == "RightButton" then startScan() else toggleFrame() end
  end)
  minimapBtn:SetScript("OnDragStart", function(self)
    if WritPriceDB.minimapLocked then return end
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local s = Minimap:GetEffectiveScale()
      WritPriceDB.minimapAngle = math.deg(math.atan2(cy / s - my, cx / s - mx))
      positionMinimapButton()
    end)
  end)
  minimapBtn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  minimapBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("WritPrice")
    GameTooltip:AddLine("Left click: show / hide", 1, 1, 1)
    GameTooltip:AddLine("Right click: scan the AH (AH must be open)", 1, 1, 1)
    GameTooltip:AddLine(WritPriceDB.minimapLocked and "Icon locked (/writ minimaplock)" or "Drag: move icon", 1, 1, 1)
    GameTooltip:Show()
  end)
  minimapBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  positionMinimapButton()
  if WritPriceDB.minimapHidden then minimapBtn:Hide() end
end

-- ================= AUCTION HOUSE BUTTON =================
-- A small button beside the Auction House opens the window, so the big
-- window doesn't cover the screen every time the AH is opened.
local ahBtn
local openedByAH = false
local openDocked

local function positionAHButton()
  ahBtn:ClearAllPoints()
  local ahf = (AuctionHouseFrame and AuctionHouseFrame:IsShown() and AuctionHouseFrame)
    or (AuctionFrame and AuctionFrame:IsShown() and AuctionFrame)
  if ahf then
    ahBtn:SetPoint("TOPLEFT", ahf, "TOPRIGHT", 4, -30)
  else
    ahBtn:SetPoint("TOP", UIParent, "TOP", 0, -120 + -30)
  end
end

local function createAHButton()
  if ahBtn then return end
  ahBtn = CreateFrame("Button", "WritPriceAHButton", UIParent, "BackdropTemplate")
  ahBtn:SetSize(40, 40)
  ahBtn:SetFrameStrata("HIGH")
  ahBtn:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  ahBtn:SetBackdropColor(0.06, 0.06, 0.06, 1)
  local icon = ahBtn:CreateTexture(nil, "ARTWORK")
  icon:SetPoint("TOPLEFT", 4, -4)
  icon:SetPoint("BOTTOMRIGHT", -4, 4)
  icon:SetTexture("Interface\\Icons\\INV_Scroll_03")
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  ahBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  local label = ahBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  label:SetPoint("TOP", ahBtn, "BOTTOM", 0, -1)
  label:SetText("Writs")
  ahBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  ahBtn:SetScript("OnClick", function(_, button)
    if button == "RightButton" then startScan() return end
    if frame:IsShown() then frame:Hide() else openDocked() end
  end)
  ahBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("WritPrice")
    GameTooltip:AddLine("Left click: open / close the window", 1, 1, 1)
    GameTooltip:AddLine("Right click: scan the AH", 1, 1, 1)
    GameTooltip:Show()
  end)
  ahBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  ahBtn:Hide()
end

-- open the window docked to the right of the AH button
function openDocked()
  openedByAH = true
  if ahBtn and ahBtn:IsShown() then
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", ahBtn, "TOPRIGHT", 6, 0)
  end
  frame:Show()
end

-- ================= WRIT CAPTURE =================
-- Records where a writ is really delivered, for the writs whose customer is not known yet:
--   quest accepted  -> the map marker of the quest (zone + position, "map")
--   quest turned in -> the NPC you hand it to, the zone and your position ("turn-in", confirmed)
-- Saved in WritPriceDB.learned; /writ learned lists it so it can be added to the built-in list.
local function writQuestCrafted(title)
  return title and craftedFromWrit(title)
end

local function mapNameOf(uiMapID)
  local info = uiMapID and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(uiMapID)
  return info and info.name
end

local function playerPos()
  if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
  local mapID = C_Map.GetBestMapForUnit("player")
  local pos = mapID and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(mapID, "player")
  local x, y
  if pos and pos.GetXY then x, y = pos:GetXY() end
  return mapID, x and x * 100, y and y * 100
end

local function isMissing(crafted)
  local k = crafted:lower()
  local known = KNOWN[k]
  return not (known and known.npc)
end

local function saveLearned(crafted, rec, why)
  local k = crafted:lower()
  local old = WritPriceDB.learned[k]
  -- a confirmed turn-in is never replaced by a map marker
  if old and old.src == "turn-in" and rec.src ~= "turn-in" then return end
  rec.name, rec.t = crafted, time()
  WritPriceDB.learned[k] = rec
  local pos = (rec.x and rec.y) and string.format(" (%.1f, %.1f)", rec.x, rec.y) or ""
  print_("|cff00ff00WritPrice:|r saved the customer of |cffffff00" .. crafted .. "|r: " ..
    (rec.npc or "?") .. ", " .. (rec.zone or "?") .. pos .. " |cff808080[" .. why .. "]|r")
  if rebuild then rebuild() end
end

-- quest accepted: read the quest's map marker
local function captureAccepted(questID)
  if not questID then return end
  local title = C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(questID)
  local crafted = writQuestCrafted(title)
  if not crafted then return end
  local rec = { quest = questID, src = "map" }
  pcall(function()
    if C_QuestLog.GetNextWaypoint then
      local mapID, x, y = C_QuestLog.GetNextWaypoint(questID)
      if mapID and x then rec.map, rec.x, rec.y = mapID, x * 100, y * 100 end
    end
    if not rec.map and QuestPOIGetIconInfo then
      local _, x, y = QuestPOIGetIconInfo(questID)
      local mapID = C_Map.GetBestMapForUnit("player")
      if x and mapID then rec.map, rec.x, rec.y = mapID, x * 100, y * 100 end
    end
    if not rec.map and C_QuestLog.GetQuestsOnMap then
      -- look on the continents for the marker
      for _, cont in ipairs({ 1414, 1415 }) do
        for _, z in ipairs(C_Map.GetMapChildrenInfo and C_Map.GetMapChildrenInfo(cont, Enum.UIMapType.Zone) or {}) do
          for _, q in ipairs(C_QuestLog.GetQuestsOnMap(z.mapID) or {}) do
            if q.questID == questID then rec.map, rec.x, rec.y = z.mapID, q.x * 100, q.y * 100 end
          end
          if rec.map then break end
        end
        if rec.map then break end
      end
    end
  end)
  rec.zone = mapNameOf(rec.map)
  if not rec.zone then
    dbg("writ " .. crafted .. ": no map marker found")
    if isMissing(crafted) then
      print_("|cffffff00WritPrice:|r " .. crafted .. " – no map marker yet, the turn-in will be saved when you complete it.")
    end
    return
  end
  if isMissing(crafted) or WritPriceDB.debug then saveLearned(crafted, rec, "quest map marker") end
end

-- quest complete window open (NPC in front of you): record NPC + place
local completing
local function captureComplete()
  local title = GetTitleText and GetTitleText()
  local crafted = writQuestCrafted(title)
  if not crafted then completing = nil return end
  local guid = UnitGUID and UnitGUID("npc")
  local npcID = guid and tonumber((select(6, strsplit("-", guid))))
  local mapID, x, y = playerPos()
  completing = { crafted = crafted, quest = GetQuestID and GetQuestID() or nil, npc = UnitName and UnitName("npc"),
    npcID = npcID, map = mapID, zone = mapNameOf(mapID) or (GetZoneText and GetZoneText()),
    sub = GetSubZoneText and GetSubZoneText() or nil, x = x, y = y, src = "turn-in" }
end

local function captureTurnedIn(questID)
  local c = completing
  completing = nil
  if not c or (c.quest and questID and c.quest ~= questID) then return end
  local crafted = c.crafted
  c.crafted = nil
  if isMissing(crafted) or WritPriceDB.debug then saveLearned(crafted, c, "turned in") end
end

local function listLearned()
  local n = 0
  for _, l in pairs(WritPriceDB.learned) do
    n = n + 1
    print_(string.format("|cffffff00%s|r | %s | %s%s | %s | npc %s | quest %s | %s",
      l.name or "?", l.zone or "?", (l.x and string.format("%.2f, %.2f", l.x, l.y or 0)) or "?",
      l.sub and l.sub ~= "" and (" (" .. l.sub .. ")") or "", l.npc or "?", tostring(l.npcID or "?"),
      tostring(l.quest or "?"), l.src or "?"))
  end
  if n == 0 then print_("|cffffff00WritPrice: nothing captured yet.|r") end
  -- which writs are still without a customer
  local miss = {}
  for k, e in pairs(KNOWN) do
    if not e.npc and not WritPriceDB.learned[k] then miss[#miss + 1] = e.name end
  end
  table.sort(miss)
  if #miss > 0 then print_("|cff808080Still unknown (" .. #miss .. "): " .. table.concat(miss, ", ") .. "|r") end
end

-- ================= ORDER ITEM GLOW =================
-- Every item in your bags that any Craftsman's Writ asks for gets a glowing light blue border
-- (/writ glow = on / off) and a small scroll tag in the corner of its slot (/writ tag = on / off),
-- so you see at once when you loot something a writ wants. Its tooltip tells whether you have
-- the writ (bags or quest log).
local orders = {}          -- [lower crafted name] = { name, qty, writ = "bags" | "quest" }
local glowButtons = {}     -- buttons that currently glow
local tagButtons = {}      -- buttons that currently show the writ tag
-- our textures live in side tables: writing keys into Blizzard's bag buttons taints them
-- ("WritPrice attempted to call a forbidden function" when right-clicking a bag item)
local tagOf = setmetatable({}, { __mode = "k" })
local glowOf = setmetatable({}, { __mode = "k" })

-- is this item asked for by some writ? -> crafted name (as in the list)
local function writOrderName(name)
  if not name then return nil end
  local k = name:lower()
  if KNOWN[k] then return KNOWN[k].name end
  if WritPriceDB and WritPriceDB.learned and WritPriceDB.learned[k] then return WritPriceDB.learned[k].name or name end
  for _, w in pairs(WritPriceDB and WritPriceDB.writs or {}) do
    if w.crafted and w.crafted:lower() == k then return w.crafted end
  end
end

local function setTag(button, on)
  if on then
    if not tagOf[button] then
      local t = button:CreateTexture(nil, "OVERLAY", nil, 6)
      t:SetTexture("Interface\\Icons\\INV_Scroll_03")
      t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      t:SetSize(13, 13)
      t:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
      tagOf[button] = t
    end
    tagOf[button]:Show()
    tagButtons[button] = true
  elseif tagOf[button] then
    tagOf[button]:Hide()
    tagButtons[button] = nil
  end
end

local function bagLink(bag, slot)
  if C_Container and C_Container.GetContainerItemLink then return C_Container.GetContainerItemLink(bag, slot) end
  if GetContainerItemLink then return GetContainerItemLink(bag, slot) end
end

local function rebuildOrders()
  wipe(orders)
  local function add(crafted, src)
    if not crafted then return end
    local k = crafted:lower()
    if not orders[k] then
      local known = KNOWN[k]
      orders[k] = { name = crafted, qty = known and known.qty or 1, writ = src }
    end
  end
  -- writs in the bags
  local numSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
  if numSlots then
    for bag = 0, 4 do
      for slot = 1, (numSlots(bag) or 0) do
        local link = bagLink(bag, slot)
        local n = link and link:match("%[(.-)%]")
        if n then add(craftedFromWrit(n), "bags") end
      end
    end
  end
  -- writ quests in the quest log
  if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
      local info = C_QuestLog.GetInfo(i)
      if info and not info.isHeader and info.title then add(craftedFromWrit(info.title), "quest") end
    end
  elseif GetNumQuestLogEntries and GetQuestLogTitle then
    for i = 1, GetNumQuestLogEntries() do
      local title, _, _, isHeader = GetQuestLogTitle(i)
      if title and not isHeader then add(craftedFromWrit(title), "quest") end
    end
  end
end

-- light blue frame (like a daily quest) drawn with plain colour textures, so it doesn't
-- depend on any game art file; it pulses slowly
local GLOW_R, GLOW_G, GLOW_B = 0.3, 0.78, 1
local function setGlow(button, on)
  if on then
    local g = glowOf[button]
    if not g then
      g = CreateFrame("Frame", nil, button)
      g:SetAllPoints(button)
      g:SetFrameLevel((button:GetFrameLevel() or 1) + 6)
      g:EnableMouse(false)
      local edge = 3
      local function bar(p1, p2, w, h)
        local t = g:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(GLOW_R, GLOW_G, GLOW_B, 1)
        t:SetPoint(p1, g, p1)
        t:SetPoint(p2, g, p2)
        if w then t:SetWidth(w) end
        if h then t:SetHeight(h) end
      end
      bar("TOPLEFT", "TOPRIGHT", nil, edge)
      bar("BOTTOMLEFT", "BOTTOMRIGHT", nil, edge)
      bar("TOPLEFT", "BOTTOMLEFT", edge, nil)
      bar("TOPRIGHT", "BOTTOMRIGHT", edge, nil)
      local fill = g:CreateTexture(nil, "ARTWORK")
      fill:SetAllPoints(g)
      fill:SetColorTexture(GLOW_R, GLOW_G, GLOW_B, 0.22)
      local ag = g:CreateAnimationGroup()
      ag:SetLooping("BOUNCE")
      local a = ag:CreateAnimation("Alpha")
      a:SetFromAlpha(1)
      a:SetToAlpha(0.35)
      a:SetDuration(0.7)
      g.anim = ag
      glowOf[button] = g
    end
    g:Show()
    if not g.anim:IsPlaying() then g.anim:Play() end
    glowButtons[button] = true
  elseif glowOf[button] then
    glowOf[button].anim:Stop()
    glowOf[button]:Hide()
    glowButtons[button] = nil
  end
end

-- every visible bag item button: (button, bag, slot)
local function forEachBagButton(fn)
  local seen = {}
  local function visit(button)
    if not button or seen[button] or not button:IsVisible() then return end
    seen[button] = true
    local bag = (button.GetBagID and button:GetBagID()) or (button:GetParent() and button:GetParent():GetID())
    local slot = button:GetID()
    if bag and slot and slot > 0 then fn(button, bag, slot) end
  end
  local frames = {}
  for i = 1, (NUM_CONTAINER_FRAMES or 13) do frames[#frames + 1] = _G["ContainerFrame" .. i] end
  frames[#frames + 1] = _G["ContainerFrameCombinedBags"]
  for i, frame in ipairs(frames) do
    if frame and frame:IsShown() then
      if frame.EnumerateValidItems then
        for _, button in frame:EnumerateValidItems() do visit(button) end
      else
        local name = frame:GetName()
        for j = 1, 36 do visit(_G[name .. "Item" .. j]) end
      end
    end
  end
end

local glowStats = { buttons = 0, glowing = 0, tagged = 0 }
local function refreshGlow()
  glowStats.buttons, glowStats.glowing, glowStats.tagged = 0, 0, 0
  for button in pairs(glowButtons) do setGlow(button, false) end
  for button in pairs(tagButtons) do setTag(button, false) end
  if not WritPriceDB then return end
  rebuildOrders()
  local glow, tag = not WritPriceDB.noGlow, not WritPriceDB.noTag
  if not glow and not tag then return end
  forEachBagButton(function(button, bag, slot)
    local link = bagLink(bag, slot)
    local n = link and link:match("%[(.-)%]")
    glowStats.buttons = glowStats.buttons + 1
    if not n then return end
    if writOrderName(n) then
      if glow then setGlow(button, true); glowStats.glowing = glowStats.glowing + 1 end
      if tag then setTag(button, true); glowStats.tagged = glowStats.tagged + 1 end
    end
  end)
end

local glowPending = false
local function refreshGlowSoon()
  if glowPending then return end
  glowPending = true
  C_Timer.After(0.15, function() glowPending = false; pcall(refreshGlow) end)
end

local glowEv = CreateFrame("Frame")
for _, e in ipairs({ "BAG_UPDATE_DELAYED", "BAG_UPDATE", "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "PLAYER_ENTERING_WORLD" }) do
  pcall(glowEv.RegisterEvent, glowEv, e)
end
glowEv:SetScript("OnEvent", refreshGlowSoon)

local function hookBagFrames()
  for i = 1, (NUM_CONTAINER_FRAMES or 13) do
    local f = _G["ContainerFrame" .. i]
    if f and f.HookScript then f:HookScript("OnShow", refreshGlowSoon) end
  end
  local cb = _G["ContainerFrameCombinedBags"]
  if cb and cb.HookScript then cb:HookScript("OnShow", refreshGlowSoon) end
  if hooksecurefunc and ContainerFrame_Update then hooksecurefunc("ContainerFrame_Update", refreshGlowSoon) end
end

-- ================= WRIT ITEM TOOLTIP =================
-- Hovering a Craftsman's Writ (bags, AH, chat link): where it is delivered and on which continent.
local function writTooltip(tt, data)
  if not (tt and WritPriceDB) then return end
  local name, link
  if tt.GetItem then name, link = tt:GetItem() end
  if (not name or name == "") and link then name = link:match("%[(.-)%]") end
  local id = (data and data.id) or (link and tonumber(link:match("item:(%d+)")))
  if (not name or name == "") and id then name = itemNameByID(id) end
  local crafted = craftedFromWrit(name)
  if not crafted then
    -- an item some Craftsman's Writ asks for
    local order = writOrderName(name)
    if order then
      local o = orders[order:lower()]
      local tier, _, prof, zone, qty, cust = infoFor(order, nil)
      tt:AddLine(" ")
      tt:AddDoubleLine("|cffffd100Craftsman's Writ order item|r" .. ((qty or 1) > 1 and (" (x" .. qty .. ")") or ""),
        "|c" .. (TIER_COLOR[tier] or "ffffffff") .. (tier or "?") .. "|r  " .. (prof or "?"), 1, 1, 1, 1, 1, 1)
      tt:AddDoubleLine("|cffffd100Deliver to|r", (zone or "?") .. ((cust and cust.npc) and (" – " .. cust.npc) or ""), 1, 1, 1, 1, 1, 1)
      tt:AddDoubleLine("|cffffd100Continent|r", (continentText(zone, cust)), 1, 1, 1, 1, 1, 1)
      local w
      for _, x in pairs(WritPriceDB.writs or {}) do if x.crafted and x.crafted:lower() == order:lower() then w = x break end end
      if o then
        tt:AddLine("|cff4dc7ffYou have this writ" .. (o.writ == "quest" and " (quest log)" or " (bags)") .. "|r")
      elseif w and w.p then
        tt:AddDoubleLine("|cffffd100Writ on the AH|r", money(w.p), 1, 1, 1, 1, 1, 1)
      end
      if tt.Show then tt:Show() end
    end
    return
  end
  local tier, guessed, prof, zone, qty, cust = infoFor(crafted, id)
  local ctext = continentText(zone, cust)
  tt:AddLine(" ")
  tt:AddDoubleLine("|cffffd100Deliver to|r", (zone or "?") .. ((cust and cust.npc) and (" – " .. cust.npc) or ""), 1, 1, 1, 1, 1, 1)
  tt:AddDoubleLine("|cffffd100Continent|r", ctext, 1, 1, 1, 1, 1, 1)
  if doneState(crafted, writQuestID(crafted)) then
    tt:AddLine("|cffff5050Already completed – one-time quest, sell it|r")
  else
    tt:AddLine("|cff00ff00Not completed yet|r")
  end
  local rw = REWARD[tier]
  if rw then tt:AddDoubleLine("|cffffd100Reward|r", rw.rep .. " rep, up to " .. money(rw.gold), 1, 1, 1, 1, 1, 1) end
  if tt.Show then tt:Show() end
end

local function hookWritTooltips()
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType
     and Enum.TooltipDataType.Item ~= nil then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt, data) pcall(writTooltip, tt, data) end)
    return
  end
  for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
    if tt and tt.HookScript and tt.HasScript and tt:HasScript("OnTooltipSetItem") then
      tt:HookScript("OnTooltipSetItem", function(self) pcall(writTooltip, self) end)
    end
  end
end

-- items WritPrice needs a price for: every writ order item and the materials of known recipes
local function atorWanted()
  local want = {}
  for k, e in pairs(KNOWN) do want[k] = e.name end
  for _, w in pairs(WritPriceDB.writs) do if w.crafted then want[w.crafted:lower()] = w.crafted end end
  for _, r in pairs(WritPriceDB.recipes) do
    for _, rg in ipairs(r.reagents or {}) do
      rg.name = rg.name or itemNameByID(rg.id)
      if rg.name then want[rg.name:lower()] = rg.name end
    end
  end
  return want
end
local function atorExtra(name) return craftedFromWrit(name) ~= nil end
-- the writs themselves: a full scan replaces the writ list
local function atorAfter(seen, full, now)
  local writs, any = {}, false
  for _, s in pairs(seen) do
    local crafted = craftedFromWrit(s.n)
    if crafted then
      any = true
      writs[s.id or s.n] = { name = s.n, crafted = crafted, p = s.p, n = s.a > 0 and s.a or 1, id = s.id }
    end
  end
  if full then
    WritPriceDB.writs = writs
  elseif any then
    for key, w in pairs(writs) do WritPriceDB.writs[key] = w end
  end
end

-- ================= AUCTIONATOR FULL SCAN =================
-- When Auctionator processes a scan (its Full Scan, or its other AH scans) the prices of the
-- items this addon needs are taken from it too, so you don't have to scan twice.
-- A big scan (300+ items) counts as a full AH: items not in it are then marked "not listed".
-- /writ ator = on / off.
local atorHooked = false

local function atorName(id)
  local n = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
  if not n and GetItemInfoC then n = GetItemInfoC(id) end
  return n
end

local function fromAuctionator(itemIndexes, tries)
  local db = WritPriceDB
  if not db or db.noAtor or type(itemIndexes) ~= "table" then return end
  if scanning then return end -- our own scan is running
  tries = tries or 0
  local want = atorWanted()
  -- item IDs of what we need: remembered from earlier scans (db.idName) or from the game's item cache,
  -- so an item counts even when the game hasn't loaded its name yet
  db.idName = db.idName or {}
  local idOf, nameOfId = {}, {}
  for id, n in pairs(db.idName) do idOf[n:lower()] = id; nameOfId[id] = n end
  if C_Item and C_Item.GetItemInfoInstant then
    for k, proper in pairs(want) do
      if not idOf[k] then
        local ok, id = pcall(C_Item.GetItemInfoInstant, proper)
        if ok and id then idOf[k] = id; nameOfId[id] = nameOfId[id] or proper end
      end
    end
  end
  local seen, unresolved, present, keys = {}, {}, {}, 0
  for dbKey, info in pairs(itemIndexes) do
    local id = type(dbKey) == "string" and tonumber(dbKey:match("^(%d+)$")) or (type(dbKey) == "number" and dbKey)
    if id and type(info) == "table" and info[1] then
      keys = keys + 1
      present[id] = true
      local name = atorName(id) or nameOfId[id]
      if not name then
        unresolved[#unresolved + 1] = id
      else
        local k = name:lower()
        if want[k] or atorExtra(name) then
          db.idName[id] = name
          local minP, avail = nil, 0
          for _, e in ipairs(info) do
            avail = avail + (tonumber(e.available) or 0)
            if e.price and e.price > 0 and (not minP or e.price < minP) then minP = e.price end
          end
          if minP then
            local s = seen[k]
            if not s or minP < s.p then seen[k] = { p = minP, n = name, id = id, a = avail } end
          end
        end
      end
    end
  end
  -- names not loaded yet: ask for them and try again (twice, 3 s apart)
  if #unresolved > 0 and tries < 2 then
    for _, id in ipairs(unresolved) do requestItem(id) end
    C_Timer.After(3, function()
      local ok, err = pcall(fromAuctionator, itemIndexes, tries + 1)
      if not ok then dbg("Auctionator: " .. tostring(err)) end
    end)
    return
  end
  -- a big scan is the whole AH: what we need and isn't in it is not listed right now
  local full = keys >= 300
  local now, n = time(), 0
  for k in pairs(want) do
    local s = seen[k]
    if s then
      db.prices[k] = { p = s.p, t = now, n = s.n }
      n = n + 1
    elseif full and (#unresolved == 0 or (idOf[k] and not present[idOf[k]])) then
      db.prices[k] = nil -- not listed right now (an item whose name didn't load keeps its old price)
    end
  end
  atorAfter(seen, full, now)
  if full then
    db.lastScan = now
    print_("|cff00ff00WritPrice:|r prices from Auctionator's scan – " .. n .. " items" ..
      (#unresolved > 0 and (" (" .. #unresolved .. " AH items without a name skipped)") or "") .. ".")
  end
  dbg(string.format("Auctionator scan: %d items, %d needed found, %d without a name", keys, n, #unresolved))
  if rebuild and frame and frame:IsShown() then rebuild() end
end

local function hookAuctionator()
  if atorHooked then return end
  local d = Auctionator and Auctionator.Database
  if not (d and d.ProcessScan and hooksecurefunc) then return end
  atorHooked = true
  hooksecurefunc(d, "ProcessScan", function(_, itemIndexes)
    local ok, err = pcall(fromAuctionator, itemIndexes)
    if not ok then dbg("Auctionator: " .. tostring(err)) end
  end)
end

-- ================= EVENTS =================
local f = CreateFrame("Frame")
local function reg(e) pcall(f.RegisterEvent, f, e) end
reg("PLAYER_LOGIN")
reg("AUCTION_HOUSE_SHOW")
reg("AUCTION_HOUSE_CLOSED")
reg("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
reg("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
reg("AUCTION_ITEM_LIST_UPDATE")
reg("TRADE_SKILL_SHOW")
reg("TRADE_SKILL_LIST_UPDATE")
reg("TRADE_SKILL_UPDATE")
reg("GET_ITEM_INFO_RECEIVED")
reg("QUEST_ACCEPTED")
reg("QUEST_COMPLETE")
reg("QUEST_TURNED_IN")

local itemInfoPending = false
f:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_LOGIN" then
    initDB()
    createUI()
    createMinimapButton()
    hookWritTooltips()
    hookBagFrames()
    refreshGlowSoon()
    C_Timer.After(2, function() pcall(hookAuctionator) end)
    print_("|cff00ff00WritPrice loaded|r – /writ for commands")
    return
  end
  if not WritPriceDB then return end

  if event == "AUCTION_HOUSE_SHOW" then
    pcall(hookAuctionator)
    ahOpen = true
    if C_AuctionHouse and C_AuctionHouse.SendBrowseQuery then backend = "modern"
    elseif QueryAuctionItems then backend = "legacy" else backend = nil end
    dbg("AH open, backend " .. tostring(backend))
    createAHButton()
    positionAHButton()
    ahBtn:Show()
    -- position again once the AH frame is fully shown
    C_Timer.After(0.1, positionAHButton)
    if WritPriceDB.autoOpen and frame then C_Timer.After(0.15, openDocked) end
    updateStatus()
  elseif event == "AUCTION_HOUSE_CLOSED" then
    ahOpen = false
    if scanning then finishScan(true) end
    if ahBtn then ahBtn:Hide() end
    if openedByAH and frame then frame:Hide() end
    openedByAH = false
    if frame and WritPriceDB.pos then
      local p = WritPriceDB.pos
      frame:ClearAllPoints()
      frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    end
    updateStatus()
  elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
    if scanning and backend == "modern" then onModernBrowse() end
  elseif event == "AUCTION_ITEM_LIST_UPDATE" then
    if scanning and backend == "legacy" then onLegacyList() end
  elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" or event == "TRADE_SKILL_UPDATE" then
    queueLearn()
  elseif event == "QUEST_ACCEPTED" then
    local a, b = ...
    local questID = b or a -- old clients pass (logIndex, questID), new ones (questID)
    C_Timer.After(1, function() pcall(captureAccepted, questID) end)
  elseif event == "QUEST_COMPLETE" then
    pcall(captureComplete)
  elseif event == "QUEST_TURNED_IN" then
    local questID = ...
    -- remember the writ as done today (before captureTurnedIn clears the quest window data)
    pcall(function()
      local crafted = (completing and completing.crafted)
        or questCrafted(questID)
        or (C_QuestLog and C_QuestLog.GetTitleForQuestID and writQuestCrafted(C_QuestLog.GetTitleForQuestID(questID)))
      if crafted then
        markDone(crafted)
        if rebuild and frame and frame:IsShown() then rebuild() end
      end
    end)
    pcall(captureTurnedIn, questID)
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    if frame and frame:IsShown() and not itemInfoPending then
      itemInfoPending = true
      C_Timer.After(1, function() itemInfoPending = false; rebuild() end)
    end
  end
end)

-- ================= SLASH COMMANDS =================
local TIER_SHORT = { j = "Journeyman", e = "Expert", a = "Artisan" }

SLASH_WRITPRICE1 = "/writ"
SLASH_WRITPRICE2 = "/writprice"
SlashCmdList["WRITPRICE"] = function(cmd)
  local raw = strtrim(cmd or "")
  local lower = raw:lower()
  if lower == "" or lower == "toggle" then toggleFrame()
  elseif lower == "show" then frame:Show()
  elseif lower == "hide" then frame:Hide()
  elseif lower == "scan" then startScan()
  elseif lower == "lock" then WritPriceDB.locked = true; updateLockButton()
  elseif lower == "unlock" then WritPriceDB.locked = nil; updateLockButton()
  elseif lower == "minimap" then
    WritPriceDB.minimapHidden = not WritPriceDB.minimapHidden
    if minimapBtn then minimapBtn:SetShown(not WritPriceDB.minimapHidden) end
  elseif lower == "minimaplock" then
    WritPriceDB.minimapLocked = not WritPriceDB.minimapLocked
    print_("|cffffff00WritPrice: minimap icon " .. (WritPriceDB.minimapLocked and "locked" or "unlocked") .. ".|r")
  elseif lower == "auto" then
    WritPriceDB.autoOpen = not WritPriceDB.autoOpen
    print_("|cffffff00WritPrice: open the big window with the AH: " .. (WritPriceDB.autoOpen and "on" or "off (small button only)") .. "|r")
  elseif lower:find("^tier ") then
    local t, item = raw:match("^%S+%s+(%a)%a*%s+(.+)$")
    local tier = t and TIER_SHORT[t:lower()]
    if tier and item then
      WritPriceDB.tierOverride[item:lower()] = tier
      print_("|cffffff00WritPrice: " .. item .. " -> " .. tier .. "|r")
      rebuild()
    else
      print_("|cffffff00Usage: /writ tier J|E|A Item Name|r")
    end
  elseif lower:find("^fp") then
    local c, m = lower:match("^fp%s+(%d+)%s+(%d+)$")
    if c then
      WritPriceDB.fpClose, WritPriceDB.fpMed = tonumber(c), tonumber(m)
      rebuild()
    end
    print_(string.format("|cffffff00WritPrice: Flight – Close up to %d yd, Med up to %d yd, Far beyond. (/writ fp <close> <med>)|r",
      WritPriceDB.fpClose or 350, WritPriceDB.fpMed or 1000))
  elseif lower == "tag" then
    WritPriceDB.noTag = not WritPriceDB.noTag or nil
    print_("|cffffff00WritPrice: writ tag on order items in your bags " .. (WritPriceDB.noTag and "off" or "on") .. ".|r")
    refreshGlowSoon()
  elseif lower == "glow debug" then
    pcall(refreshGlow)
    local names = {}
    for _, o in pairs(orders) do names[#names + 1] = o.name .. " (" .. o.writ .. ")" end
    table.sort(names)
    print_("|cffffff00WritPrice glow:|r your writs: " .. (#names > 0 and table.concat(names, ", ") or "none found (bags + quest log)"))
    print_(string.format("|cffffff00WritPrice glow:|r %d bag slots seen (open your bags first), %d glowing, %d tagged.%s",
      glowStats.buttons, glowStats.glowing, glowStats.tagged, WritPriceDB.noGlow and "  Glow is OFF (/writ glow)." or ""))
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
      for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        if info and not info.isHeader and info.title and info.title:lower():find("writ") then
          print_("|cff808080  quest log: " .. info.title .. "|r")
        end
      end
    end
  elseif lower == "glow" then
    WritPriceDB.noGlow = not WritPriceDB.noGlow or nil
    print_("|cffffff00WritPrice: light blue glow on writ order items in your bags " .. (WritPriceDB.noGlow and "off" or "on") .. ".|r")
    refreshGlowSoon()
  elseif lower == "learned" then
    listLearned()
  elseif lower:find("^ah") then
    local a = lower:match("^ah%s*(%S*)$")
    if a == "2" or a == "8" or a == "24" then DROP.db().ahHours = tonumber(a) end
    DROP.db().ahNeutral = nil
    print_(string.format("|cffffff00WritPrice: %d h auctions, 5 %% cut + deposit counted. (/writ ah 2|8|24)|r", DROP.db().ahHours or 8))
    rebuild()
  elseif lower:find("^minprofit") then
    local v = tonumber(lower:match("^minprofit%s+(%d+)"))
    if v then DROP.db().minProfit = v * 100 end
    print_("|cffffff00WritPrice: a swap is suggested from " .. money(minProfit()) .. " saved. (/writ minprofit <silver>)|r")
    rebuild()
  elseif lower == "done" then
    WritPriceDB.hideDone = not WritPriceDB.hideDone or nil
    print_("|cffffff00WritPrice: completed writs " .. (WritPriceDB.hideDone and "hidden" or "shown (grey, at the bottom)") .. ". (/writ done)|r")
    offset = 0
    rebuild()
  elseif lower == "ator" then
    WritPriceDB.noAtor = not WritPriceDB.noAtor or nil
    print_("|cffffff00WritPrice: prices from Auctionator's scans " .. (WritPriceDB.noAtor and "off" or "on") .. ".|r")
  elseif lower == "debug" then
    WritPriceDB.debug = not WritPriceDB.debug
    print_("|cffffff00WritPrice debug: " .. (WritPriceDB.debug and "on" or "off") .. "|r")
  elseif lower == "reset" then
    WritPriceDB.prices, WritPriceDB.writs, WritPriceDB.lastScan = {}, {}, nil
    rebuild()
    print_("|cffffff00WritPrice: prices cleared (learned materials kept).|r")
  else
    print_("|cffffff00WritPrice commands:|r")
    print_("|cffffff00  /writ|r  show / hide the window")
    print_("|cffffff00  /writ scan|r  scan the AH (AH must be open)")
    print_("|cffffff00  /writ lock | unlock|r  lock the window")
    print_("|cffffff00  /writ minimap | minimaplock|r  hide / lock the minimap icon")
    print_("|cffffff00  /writ auto|r  open the big window with the AH on/off (default: small button only)")
    print_("|cffffff00  /writ tier J|E|A Item Name|r  move an unknown order to a tier")
    print_("|cffffff00  /writ reset|r  clear prices")
    print_("|cffffff00  /writ ah 2|8|24|r  auction length for the sell-or-keep check")
    print_("|cffffff00  /writ minprofit 10|r  smallest saving (silver) that is worth a swap")
    print_("|cffffff00  /writ learned|r  customers captured from your own writ turn-ins")
    print_("|cffffff00  /writ glow|r  light blue glow on writ order items in your bags on/off")
    print_("|cffffff00  /writ tag|r  scroll tag on every writ order item in your bags on/off")
    print_("|cffffff00  /writ fp <close> <med>|r  yard limits of the Flight column (default 350 1000)")
  end
end
