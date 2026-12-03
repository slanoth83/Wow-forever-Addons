-- HerbPrice (WoW Forever / Midnight client, interface 16001)
-- A small window with one row per herb: flower icon + price, most expensive first.
-- Hover a row for the herb's name and where the price comes from.
--
-- Prices: your own Auction House scan (Scan button, minimap right click or /hp scan with the
-- AH open; also every herb you see in a normal AH search), else Auctionator's last scan.
--
-- Icon at the top left: switch between Herbs and Ores (same view, prices and tooltips).
-- View button (cycles): All herbs -> This zone (herbs that grow where you are) -> Top 5 -> Top 10.
-- Right click goes back.
-- Commands: /hp  (show | hide | lock | unlock | scan | view | all | minimap | showall | list | reset)

local ADDON_NAME = ...

-- ================= CONFIG =================
-- All herbs of WoW Forever (QuestieDB 1.1.6: Trade Goods / Herb), Forever's new herbs included
local HERBS = {
  765, 785, 2447, 2449, 2450, 2452, 2453, 3355, 3356, 3357, 3358, 3369, 3818, 3819, 3820, 3821,
  4625, 8153, 8831, 8836, 8838, 8839, 8845, 8846, 13463, 13464, 13465, 13466, 13467, 13468,
  234012, 248821, 248822, 248823, 249274, 249399, 249424,
}
-- names until the client has loaded the items
local NAMES = {
  [765] = "Silverleaf", [785] = "Mageroyal", [2447] = "Peacebloom", [2449] = "Earthroot",
  [2450] = "Briarthorn", [2452] = "Swiftthistle", [2453] = "Bruiseweed", [3355] = "Wild Steelbloom",
  [3356] = "Kingsblood", [3357] = "Liferoot", [3358] = "Khadgar's Whisker", [3369] = "Grave Moss",
  [3818] = "Fadeleaf", [3819] = "Wintersbite", [3820] = "Stranglekelp", [3821] = "Goldthorn",
  [4625] = "Firebloom", [8153] = "Wildvine", [8831] = "Purple Lotus", [8836] = "Arthas' Tears",
  [8838] = "Sungrass", [8839] = "Blindweed", [8845] = "Ghost Mushroom", [8846] = "Gromsblood",
  [13463] = "Dreamfoil", [13464] = "Golden Sansam", [13465] = "Mountain Silversage",
  [13466] = "Plaguebloom", [13467] = "Icecap", [13468] = "Black Lotus", [234012] = "Hive Thistle",
  [248821] = "Demonsage", [248822] = "Death Lotus", [248823] = "Marefoil", [249274] = "Stranglevine",
  [249399] = "Frilled Lichen", [249424] = "Rosecap",
}
-- Zones (uiMapID) where the herb grows: at least 3 of its nodes there, in GatherMate2_Data
-- (Wowhead, WoW Forever) or in QuestieDB. Bonus herbs (Death Lotus, Rosecap...) count the zones
-- of the nodes they come from.
local HERB_ZONES = {
  [765] = { 1411, 1412, 1413, 1420, 1421, 1426, 1429, 1432, 1436, 1438, 1439, 1453, 1454, 1455, 1456, 2521 },
  [785] = { 1411, 1413, 1421, 1424, 1431, 1432, 1433, 1436, 1437, 1438, 1439, 1440, 1442, 1453, 2521 },
  [2447] = { 1411, 1412, 1413, 1420, 1421, 1426, 1429, 1432, 1433, 1436, 1438, 1439, 1453, 1454, 1455, 2521 },
  [2449] = { 1411, 1412, 1413, 1420, 1421, 1426, 1429, 1432, 1433, 1436, 1438, 1439, 1456, 2521 },
  [2450] = { 1413, 1421, 1424, 1431, 1432, 1433, 1436, 1437, 1439, 1440, 1442 },
  [2452] = { 1411, 1413, 1421, 1424, 1431, 1432, 1433, 1436, 1437, 1438, 1439, 1440, 1442, 1453, 2521 },
  [2453] = { 1413, 1416, 1417, 1421, 1424, 1431, 1432, 1433, 1436, 1437, 1439, 1440, 1441, 1442, 1443, 2652 },
  [3355] = { 1413, 1416, 1417, 1418, 1424, 1431, 1434, 1437, 1440, 1441, 1442, 1443, 2548 },
  [3356] = { 1413, 1416, 1417, 1418, 1424, 1431, 1434, 1435, 1437, 1440, 1441, 1442, 1443, 1445, 2548 },
  [3357] = { 1416, 1417, 1424, 1425, 1433, 1434, 1435, 1437, 1440, 1443, 1444, 1445, 2548 },
  [3358] = { 1416, 1417, 1418, 1425, 1434, 1435, 1444, 1445, 1447, 2548 },
  [3369] = { 1413, 1416, 1417, 1423, 1431, 1437, 1443, 2652 },
  [3818] = { 1416, 1417, 1418, 1425, 1434, 1435, 1445 },
  [3819] = { 1416 },
  [3820] = { 1413, 1416, 1421, 1424, 1425, 1434, 1435, 1436, 1437, 1439, 1440, 1443, 1444, 1445, 1446, 1447, 2548 },
  [3821] = { 1416, 1417, 1418, 1425, 1434, 1435, 1444, 1445, 1447, 2548 },
  [4625] = { 1418, 1419, 1427, 1446 },
  [8153] = { 1418, 1425, 1434, 1440, 1444, 1446, 1447 },
  [8831] = { 1418, 1425, 1434, 1440, 1444, 1446, 1447 },
  [8836] = { 1422, 1423, 1448 },
  [8838] = { 1419, 1422, 1423, 1425, 1428, 1444, 1447, 1448, 1449, 1451 },
  [8839] = { 1435, 1449 },
  [8845] = { 1425, 1443 },
  [8846] = { 1419, 1440, 1443, 1448 },
  [13463] = { 1422, 1423, 1428, 1447, 1448, 1449, 1451, 2482 },
  [13464] = { 1423, 1425, 1428, 1444, 1447, 1448, 1449, 1451 },
  [13465] = { 1422, 1423, 1428, 1447, 1448, 1449, 1451, 1452, 2482 },
  [13466] = { 1422, 1423, 1448 },
  [13467] = { 1452 },
  [13468] = { 1423, 1428, 1451, 1452, 2482 },
  [234012] = {  },
  [248821] = { 2482 },
  [248822] = { 1422, 1423, 1428, 1447, 1448, 1449, 1451, 1452, 2482 },
  [248823] = { 2482 },
  [249274] = { 1419, 1422, 1423, 1425, 1428, 1435, 1440, 1443, 1444, 1447, 1448, 1449, 1451, 1452, 2482 },
  [249399] = { 1411, 1412, 1413, 1416, 1417, 1418, 1420, 1421, 1423, 1424, 1425, 1426, 1429, 1431, 1432, 1433, 1434, 1435, 1436, 1437, 1438, 1439, 1440, 1441, 1442, 1443, 1444, 1445, 1446, 1447, 1453, 1456, 2521, 2548, 2652 },
  [249424] = { 1416, 1417, 1418, 1419, 1422, 1423, 1424, 1425, 1427, 1433, 1434, 1435, 1437, 1440, 1443, 1444, 1445, 1446, 1447, 1448, 2548 },
}

-- Ores (QuestieDB 1.1.6), Forever's new ores included
local ORES = { 2770, 2771, 2775, 2772, 2776, 3858, 7911, 10620, 11370, 249391, 249425, 249426, 248815 }
NAMES[2770], NAMES[2771], NAMES[2775], NAMES[2772], NAMES[2776] = "Copper Ore", "Tin Ore", "Silver Ore", "Iron Ore", "Gold Ore"
NAMES[3858], NAMES[7911], NAMES[10620], NAMES[11370] = "Mithril Ore", "Truesilver Ore", "Thorium Ore", "Dark Iron Ore"
NAMES[249391], NAMES[249425], NAMES[249426], NAMES[248815] = "Pyrite", "Bauxite", "Pitchblende", "Heavy Thorium Ore"

-- Zones (uiMapID) where the ore is mined: at least 3 of its veins there (GatherMate2_Data or
-- QuestieDB; chests not counted). Pyrite, Bauxite and Pitchblende count the veins they come from.
local ORE_ZONES = {
  [2770] = { 1411, 1412, 1413, 1417, 1420, 1421, 1424, 1426, 1429, 1431, 1432, 1433, 1436, 1437, 1439, 1440, 1441, 1442, 1443, 1456, 2521 },
  [2771] = { 1413, 1416, 1417, 1421, 1424, 1431, 1432, 1433, 1434, 1436, 1437, 1439, 1440, 1441, 1442, 1443, 1445, 2548 },
  [2775] = { 1413, 1416, 1417, 1418, 1421, 1424, 1425, 1427, 1431, 1432, 1433, 1434, 1435, 1436, 1437, 1439, 1440, 1441, 1442, 1443, 1444, 1445, 1446, 2652 },
  [2772] = { 1416, 1417, 1418, 1424, 1425, 1427, 1428, 1431, 1432, 1434, 1435, 1437, 1440, 1441, 1442, 1443, 1444, 1445, 1446, 2548, 2652 },
  [2776] = { 1416, 1417, 1418, 1419, 1422, 1423, 1424, 1425, 1427, 1428, 1431, 1432, 1434, 1435, 1437, 1440, 1441, 1442, 1443, 1444, 1445, 1446, 1447, 1448, 1449, 1451, 1452, 2548, 2652 },
  [3858] = { 1416, 1417, 1418, 1419, 1422, 1423, 1424, 1425, 1427, 1428, 1432, 1434, 1435, 1441, 1442, 1443, 1444, 1445, 1446, 1447, 1448, 1449, 1451, 1452, 2548, 2652 },
  [7911] = { 1416, 1417, 1418, 1419, 1422, 1423, 1424, 1425, 1427, 1428, 1432, 1434, 1435, 1441, 1442, 1443, 1444, 1445, 1446, 1447, 1448, 1449, 1451, 1452, 2548 },
  [10620] = { 1419, 1422, 1423, 1425, 1427, 1428, 1444, 1446, 1447, 1448, 1449, 1451, 1452, 2482 },
  [11370] = { 1427, 1428 },
  [249391] = { 1411, 1412, 1413, 1416, 1417, 1418, 1420, 1421, 1424, 1425, 1426, 1427, 1428, 1429, 1431, 1432, 1433, 1434, 1435, 1436, 1437, 1439, 1440, 1441, 1442, 1443, 1444, 1445, 1446, 1456, 2521, 2548, 2652 },
  [249425] = { 1416, 1417, 1418, 1419, 1422, 1423, 1424, 1425, 1427, 1428, 1431, 1432, 1434, 1435, 1437, 1440, 1441, 1442, 1443, 1444, 1445, 1446, 1447, 1448, 1449, 1451, 1452, 2548, 2652 },
  [249426] = { 1416, 1417, 1418, 1419, 1422, 1423, 1424, 1425, 1427, 1428, 1432, 1434, 1435, 1441, 1442, 1443, 1444, 1445, 1446, 1447, 1448, 1449, 1451, 1452, 2482, 2548 },
  [248815] = { 2482 },
}
for id, z in pairs(ORE_ZONES) do HERB_ZONES[id] = z end -- one zone lookup for both lists

-- the two lists: the icon at the top left of the window switches between them
local CATS = {
  herb = { list = HERBS, icon = 2447, label = "Herbs", class = 7, subclass = 9, other = "ore" },  -- Trade Goods / Herb
  ore  = { list = ORES,  icon = 2770, label = "Ores",  class = 7, subclass = 7, other = "herb" }, -- Trade Goods / Metal & Stone
}
local function cat() return CATS[HerbPriceDB and HerbPriceDB.cat or "herb"] or CATS.herb end

local IS_HERB = {} -- every item the addon prices (herbs and ores)
for _, list in ipairs({ HERBS, ORES }) do
  for _, id in ipairs(list) do IS_HERB[id] = true end
end
local FRAME_W, ROW_H = 85, 18
local LIST_TOP = 46 -- rows start below the icon row and the view button
local MINIMAP_ICON_HERB = 2447 -- Peacebloom

-- ================= HELPERS =================
local function print_(msg) DEFAULT_CHAT_FRAME:AddMessage(msg) end

local function iconFor(id)
  local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
  return icon or "Interface\\Icons\\INV_Misc_Flower_02"
end

local function herbName(id)
  local n = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
  if not n and GetItemInfo then n = GetItemInfo(id) end
  if not n and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
  return n or NAMES[id] or ("item " .. id)
end

local function money(c)
  if not c then return "|cff808080-|r" end
  c = math.floor(c + 0.5)
  local g, s, cc = math.floor(c / 10000), math.floor((c % 10000) / 100), c % 100
  if g > 0 then return string.format("%d|cffffd700g|r %02d|cffc7c7cfs|r", g, s) end
  if s > 0 then return string.format("%d|cffc7c7cfs|r %02d|cffeda55fc|r", s, cc) end
  return string.format("%d|cffeda55fc|r", cc)
end

local function ago(t)
  if not t then return "?" end
  local d = time() - t
  if d < 60 then return "just now" end
  if d < 3600 then return math.floor(d / 60) .. " min ago" end
  if d < 86400 then return math.floor(d / 3600) .. " h ago" end
  return math.floor(d / 86400) .. " d ago"
end

-- ================= SAVED VARS =================
local function initDB()
  HerbPriceDB = HerbPriceDB or {}
  HerbPriceDB.prices = HerbPriceDB.prices or {} -- [itemID] = { p = copper per herb, t = time, n = amount listed }
end

-- ================= PRICES =================
local function auctionatorPrice(id)
  local api = Auctionator and Auctionator.API and Auctionator.API.v1
  if not (api and api.GetAuctionPriceByItemID) then return nil end
  local ok, p = pcall(api.GetAuctionPriceByItemID, ADDON_NAME, id)
  if not (ok and type(p) == "number" and p > 0) then return nil end
  local age
  if api.GetAuctionAgeByItemID then
    local ok2, a = pcall(api.GetAuctionAgeByItemID, ADDON_NAME, id)
    if ok2 and type(a) == "number" then age = a end
  end
  return p, age
end

-- price, source text. Own scan wins when it is newer than Auctionator's (or Auctionator has none).
local function priceOf(id)
  local own = HerbPriceDB.prices[id]
  local ap, aAge = auctionatorPrice(id)
  if own and own.p then
    local ownDays = (time() - (own.t or 0)) / 86400
    if not ap or not aAge or ownDays <= aAge + 0.5 then
      return own.p, "own AH scan, " .. ago(own.t) .. (own.n and (", " .. own.n .. " listed") or "")
    end
  end
  if ap then
    return ap, "Auctionator" .. (aAge and (aAge == 0 and ", today" or (", " .. aAge .. " d old")) or "")
  end
  if own and own.p then return own.p, "own AH scan, " .. ago(own.t) end
  return nil, "no price yet – scan the Auction House"
end

-- ================= CURRENT ZONE =================
-- The player's zone map (a city or a cave map is walked up to its zone)
local function currentZone()
  if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
  local id = C_Map.GetBestMapForUnit("player")
  local zoneType = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
  for _ = 1, 5 do
    local info = id and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
    if not info then return id, nil end
    if info.mapType == zoneType or not info.parentMapID or info.parentMapID == 0 then return id, info.name end
    local parent = C_Map.GetMapInfo(info.parentMapID)
    if not parent or (parent.mapType or 0) < zoneType then return id, info.name end -- parent is a continent
    id = info.parentMapID
  end
  return id, nil
end

local zoneSets = {}
local function growsIn(herb, mapID)
  if not mapID then return false end
  local set = zoneSets[herb]
  if not set then
    set = {}
    for _, m in ipairs(HERB_ZONES[herb] or {}) do set[m] = true end
    zoneSets[herb] = set
  end
  return set[mapID] == true
end

-- ================= VIEWS =================
-- All -> Zone -> Top 5 -> Top 10 -> All (one button cycles them)
local VIEWS = { "all", "zone", "top5", "top10" }
local VIEW_TEXT = { all = "All", zone = "This zone", top5 = "Top 5", top10 = "Top 10" }
local SHORT_TEXT = { all = "All", zone = "Zone", top5 = "Top 5", top10 = "Top 10" }

local function currentView()
  if HerbPriceDB.zoneOnly then return "zone" end
  if HerbPriceDB.top == 5 then return "top5" end
  if HerbPriceDB.top == 10 then return "top10" end
  return "all"
end

local function setView(v)
  HerbPriceDB.zoneOnly = (v == "zone") or nil
  HerbPriceDB.top = (v == "top5" and 5) or (v == "top10" and 10) or nil
end

local function nextView(step)
  local cur = currentView()
  for i, v in ipairs(VIEWS) do
    if v == cur then return VIEWS[(i - 1 + step) % #VIEWS + 1] end
  end
  return "all"
end

-- ================= UI =================
local frame, lockBtn, scanBtn, emptyText
local rows, shown = {}, {}

local function showTooltip(owner, s)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  local ok = pcall(GameTooltip.SetItemByID, GameTooltip, s.id)
  if not ok or GameTooltip:NumLines() == 0 then GameTooltip:SetText(herbName(s.id), 1, 1, 1) end
  GameTooltip:AddLine(" ")
  GameTooltip:AddDoubleLine("Price", money(s.p), 1, 1, 1, 1, 1, 1)
  GameTooltip:AddLine(s.src, 0.6, 0.6, 0.6)
  GameTooltip:AddLine("Click: search it on the AH (AH open)", 0.5, 0.8, 1)
  local nz = HERB_ZONES[s.id] and #HERB_ZONES[s.id] or 0
  if nz > 0 and C_Map and C_Map.GetMapInfo then
    local names = {}
    for i = 1, math.min(nz, 6) do
      local mi = C_Map.GetMapInfo(HERB_ZONES[s.id][i])
      if mi and mi.name then names[#names + 1] = mi.name end
    end
    GameTooltip:AddLine("Grows in: " .. table.concat(names, ", ") .. (nz > 6 and (" +" .. (nz - 6) .. " more") or ""), 0.6, 0.9, 0.6, true)
  end
  GameTooltip:Show()
end

local function searchAH(id)
  local ahf = AuctionHouseFrame
  if not (ahf and ahf:IsShown() and ahf.SearchBar and ahf.SearchBar.SearchBox) then return end
  if ahf.SetDisplayMode and AuctionHouseFrameDisplayMode and AuctionHouseFrameDisplayMode.Buy then
    pcall(ahf.SetDisplayMode, ahf, AuctionHouseFrameDisplayMode.Buy)
  end
  ahf.SearchBar.SearchBox:SetText(herbName(id))
  if ahf.SearchBar.StartSearch then pcall(ahf.SearchBar.StartSearch, ahf.SearchBar)
  elseif ahf.SearchBar.SearchButton then ahf.SearchBar.SearchButton:Click() end
end

local function getRow(i)
  local r = rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, frame)
  r:SetSize(FRAME_W - 16, ROW_H)
  r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(16, 16)
  r.icon:SetPoint("LEFT")
  r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  r.price = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.price:SetPoint("RIGHT")
  r:SetScript("OnEnter", function(self) if self.s then showTooltip(self, self.s) end end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  r:SetScript("OnClick", function(self)
    if not self.s then return end
    if IsShiftKeyDown() and ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() then
      ChatEdit_GetActiveWindow():Insert(herbName(self.s.id))
    else
      searchAH(self.s.id)
    end
  end)
  rows[i] = r
  return r
end

local updateFilterButtons -- defined in createUI

local function rebuild()
  if not frame then return end
  wipe(shown)
  local zoneID, zoneName
  if HerbPriceDB.zoneOnly then zoneID, zoneName = currentZone() end
  for _, id in ipairs(cat().list) do
    local p, src = priceOf(id)
    if (p or HerbPriceDB.showAll) and (not HerbPriceDB.zoneOnly or growsIn(id, zoneID)) then
      shown[#shown + 1] = { id = id, p = p, src = src }
    end
  end
  table.sort(shown, function(a, b)
    if (a.p ~= nil) ~= (b.p ~= nil) then return a.p ~= nil end -- unpriced last
    if a.p and b.p and a.p ~= b.p then return a.p > b.p end   -- most expensive first
    return herbName(a.id) < herbName(b.id)
  end)
  local top = HerbPriceDB.top
  if top then for i = #shown, top + 1, -1 do shown[i] = nil end end
  if updateFilterButtons then updateFilterButtons(zoneName) end
  for i, r in ipairs(rows) do if i > #shown then r:Hide(); r.s = nil end end
  for i, s in ipairs(shown) do
    local r = getRow(i)
    r.s = s
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -LIST_TOP - (i - 1) * ROW_H)
    r.icon:SetTexture(iconFor(s.id))
    r.icon:SetDesaturated(s.p == nil)
    r.price:SetText(money(s.p))
    r:Show()
  end
  emptyText:SetShown(#shown == 0)
  frame:SetHeight(LIST_TOP + 8 + math.max(#shown, 2) * ROW_H)
end

local function updateLockButton()
  if not lockBtn then return end
  local tex = HerbPriceDB.locked and "Interface\\Buttons\\LockButton-Locked-Up" or "Interface\\Buttons\\LockButton-Unlocked-Up"
  lockBtn:SetNormalTexture(tex)
end

local function makeCloseButton(parent, onClose)
  local c = CreateFrame("Button", nil, parent, "UIPanelCloseButton")
  c:SetSize(18, 18)
  c:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -3, -3)
  c:SetScript("OnClick", onClose)
  return c
end

local startScan -- defined below

local function createUI()
  if frame then return end
  frame = CreateFrame("Frame", "HerbPriceFrame", UIParent, "BackdropTemplate")
  frame:SetSize(FRAME_W, 60)
  frame:SetPoint("CENTER", UIParent, "CENTER", 300, 0)
  frame:SetFrameStrata("MEDIUM")
  frame:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
  })
  frame:SetBackdropColor(0, 0, 0, 0.75)
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self) if not HerbPriceDB.locked then self:StartMoving() end end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relPoint, x, y = self:GetPoint()
    HerbPriceDB.pos = { point, relPoint, x, y }
  end)
  frame:SetScript("OnShow", function() rebuild() end)

  -- top row (narrow window): flower + lock icon + scan icon (AH open) ... close X
  -- herbs / ores switch: shows the icon of the list on screen
  local flower = CreateFrame("Button", nil, frame)
  flower:SetSize(16, 16)
  flower:SetPoint("TOPLEFT", frame, "TOPLEFT", 7, -6)
  flower.tex = flower:CreateTexture(nil, "ARTWORK")
  flower.tex:SetAllPoints()
  flower.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  flower:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  flower:SetScript("OnClick", function(self)
    HerbPriceDB.cat = cat().other
    rebuild()
    if GameTooltip:GetOwner() == self then self:GetScript("OnEnter")(self) end
  end)
  flower:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(cat().label, 1, 0.82, 0)
    GameTooltip:AddLine("Click: show " .. CATS[cat().other].label, 1, 1, 1)
    GameTooltip:Show()
  end)
  flower:SetScript("OnLeave", function() GameTooltip:Hide() end)
  frame.catBtn = flower

  local close = makeCloseButton(frame, function() frame:Hide(); HerbPriceDB.hidden = true end)

  local function iconButton(size, anchorTo, tipTitle, tipText, onClick)
    local b = CreateFrame("Button", nil, frame)
    b:SetSize(size, size)
    b:SetPoint("LEFT", anchorTo, "RIGHT", 3, 0)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:SetText(tipTitle(), 1, 0.82, 0)
      GameTooltip:AddLine(tipText, 1, 1, 1)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
  end

  lockBtn = iconButton(16, flower, function() return HerbPriceDB.locked and "Locked" or "Unlocked" end,
    "Click: lock / unlock the window", function()
      HerbPriceDB.locked = not HerbPriceDB.locked
      updateLockButton()
    end)
  updateLockButton()

  -- shown only while the Auction House is open
  scanBtn = iconButton(16, lockBtn, function() return "Scan" end, "Click: scan herb prices on the AH", function() startScan() end)
  scanBtn:SetNormalTexture("Interface\\Icons\\INV_Misc_Spyglass_03")
  scanBtn:Hide()

  -- view button: left click = next view, right click = previous
  local viewBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  viewBtn:SetSize(FRAME_W - 12, 18)
  viewBtn:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, -25)
  viewBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  if viewBtn.GetFontString and viewBtn:GetFontString() then viewBtn:GetFontString():SetFontObject("GameFontNormalSmall") end
  local lastZoneName
  viewBtn:SetScript("OnClick", function(_, button)
    setView(nextView(button == "RightButton" and -1 or 1))
    rebuild()
  end)
  viewBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("View", 1, 0.82, 0)
    for _, v in ipairs(VIEWS) do
      local on = v == currentView()
      local txt = VIEW_TEXT[v] .. ((v == "zone" and lastZoneName) and (" (" .. lastZoneName .. ")") or "")
      GameTooltip:AddLine((on and "> " or "   ") .. txt, on and 0.5 or 0.8, on and 1 or 0.8, on and 0.5 or 0.8)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Left click: next  |  Right click: back", 0.5, 0.8, 1)
    GameTooltip:Show()
  end)
  viewBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  function updateFilterButtons(zoneName)
    flower.tex:SetTexture(iconFor(cat().icon))
    lastZoneName = zoneName or (currentView() == "zone" and lastZoneName) or select(2, currentZone())
    viewBtn:SetText(SHORT_TEXT[currentView()])
  end

  emptyText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  emptyText:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -LIST_TOP - 2)
  emptyText:SetWidth(FRAME_W - 16)
  emptyText:SetJustifyH("LEFT")
  emptyText:SetText("No prices – scan the AH.")

  if HerbPriceDB.pos then
    local p = HerbPriceDB.pos
    frame:ClearAllPoints()
    frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  end
  if HerbPriceDB.hidden then frame:Hide() end
  rebuild()
end

-- ================= AUCTION HOUSE =================
-- One browse query with the Trade Goods / Herb filter lists every herb on the AH with its
-- lowest price. Herbs found in any other AH search are saved too (read only, nothing is sent).
local ahOpen, scanPending, scanAt = false, false, 0

local function harvest()
  if not (C_AuctionHouse and C_AuctionHouse.GetBrowseResults) then return 0 end
  local ok, res = pcall(C_AuctionHouse.GetBrowseResults)
  if not (ok and type(res) == "table") then return 0 end
  local n = 0
  for _, r in ipairs(res) do
    local id = r.itemKey and r.itemKey.itemID
    if id and IS_HERB[id] and r.minPrice and r.minPrice > 0 then
      HerbPriceDB.prices[id] = { p = r.minPrice, t = time(), n = r.totalQuantity }
      n = n + 1
    end
  end
  return n
end

function startScan()
  if not ahOpen then
    print_("|cffffff00HerbPrice: open the Auction House first.|r")
    return
  end
  if not (C_AuctionHouse and C_AuctionHouse.SendBrowseQuery) then
    print_("|cffff0000HerbPrice: this client has no known Auction House API.|r")
    return
  end
  if C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady() then
    print_("|cffffff00HerbPrice: the Auction House is busy, try again in a moment.|r")
    return
  end
  local sortOrder = Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price or 0
  local ok, err = pcall(C_AuctionHouse.SendBrowseQuery, {
    searchString = "",
    sorts = { { sortOrder = sortOrder, reverseSort = false } },
    filters = {},
    itemClassFilters = { { classID = cat().class, subClassID = cat().subclass } },
  })
  if not ok then
    print_("|cffff0000HerbPrice: scan failed: " .. tostring(err) .. "|r")
    return
  end
  scanPending, scanAt = true, GetTime()
  print_("|cffffff00HerbPrice: scanning " .. cat().label:lower() .. "...|r")
  -- the answer may come in parts: finish a few seconds after the last part
  C_Timer.After(8, function()
    if scanPending and GetTime() - scanAt >= 7.5 then
      scanPending = false
      local n = harvest()
      rebuild()
      print_("|cff00ff00HerbPrice:|r " .. n .. " prices saved.")
    end
  end)
end

local function onBrowseResults()
  if scanPending and C_AuctionHouse.HasFullBrowseResults and not C_AuctionHouse.HasFullBrowseResults() then
    pcall(C_AuctionHouse.RequestMoreBrowseResults)
    scanAt = GetTime()
    return
  end
  local n = harvest()
  if scanPending then
    scanPending = false
    print_("|cff00ff00HerbPrice:|r " .. n .. " prices saved.")
  end
  if n > 0 then rebuild() end
end

-- ================= MINIMAP BUTTON =================
-- Left click: show / hide the window.  Right click: scan (AH open) or print the list.  Drag: move.
local minimapBtn

local function positionMinimapButton()
  local angle = math.rad(HerbPriceDB.minimapAngle or 230)
  local r = (Minimap:GetWidth() / 2) + 5
  minimapBtn:ClearAllPoints()
  minimapBtn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function toggleFrame()
  if frame:IsShown() then frame:Hide(); HerbPriceDB.hidden = true
  else frame:Show(); HerbPriceDB.hidden = nil end
end

local function printList()
  local n = 0
  for _, s in ipairs(shown) do
    if s.p then
      n = n + 1
      print_("  " .. herbName(s.id) .. ": " .. money(s.p))
    end
  end
  if n == 0 then print_("|cffffff00HerbPrice: no prices yet.|r") end
end

local function createMinimapButton()
  if minimapBtn or not Minimap then return end
  minimapBtn = CreateFrame("Button", "HerbPriceMinimapButton", Minimap)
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
  icon:SetTexture(iconFor(MINIMAP_ICON_HERB))
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  minimapBtn.icon = icon
  local border = minimapBtn:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetPoint("TOPLEFT")

  minimapBtn:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
      if ahOpen then startScan() else printList() end
      return
    end
    toggleFrame()
  end)
  minimapBtn:SetScript("OnDragStart", function(self)
    if HerbPriceDB.minimapLocked then return end
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local s = Minimap:GetEffectiveScale()
      HerbPriceDB.minimapAngle = math.deg(math.atan2(cy / s - my, cx / s - mx))
      positionMinimapButton()
    end)
  end)
  minimapBtn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  minimapBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("HerbPrice")
    GameTooltip:AddLine("Left click: show / hide", 1, 1, 1)
    GameTooltip:AddLine("Right click: scan the AH (AH open) / print prices", 1, 1, 1)
    GameTooltip:AddLine(HerbPriceDB.minimapLocked and "Icon locked (/hp minimaplock)" or "Drag: move icon", 1, 1, 1)
    GameTooltip:Show()
  end)
  minimapBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  positionMinimapButton()
  if HerbPriceDB.minimapHidden then minimapBtn:Hide() end
end

-- ================= EVENTS =================
local f = CreateFrame("Frame")
local function reg(e) pcall(f.RegisterEvent, f, e) end
reg("PLAYER_LOGIN")
reg("AUCTION_HOUSE_SHOW")
reg("AUCTION_HOUSE_CLOSED")
reg("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
reg("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
reg("GET_ITEM_INFO_RECEIVED")
reg("ZONE_CHANGED_NEW_AREA")
reg("ZONE_CHANGED")

local itemInfoPending = false
f:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    initDB()
    for _, list in ipairs({ HERBS, ORES }) do
      for _, id in ipairs(list) do herbName(id) end -- ask the client to load names and icons
    end
    createUI()
    createMinimapButton()
    -- Auctionator's prices load a moment after login
    C_Timer.After(3, rebuild)
    C_Timer.NewTicker(60, function() if frame:IsShown() then rebuild() end end)
    print_("|cff00ff00HerbPrice loaded|r – /hp for commands")
    return
  end
  if not HerbPriceDB then return end
  if event == "AUCTION_HOUSE_SHOW" then
    ahOpen = true
    if scanBtn then scanBtn:Show() end
  elseif event == "AUCTION_HOUSE_CLOSED" then
    ahOpen, scanPending = false, false
    if scanBtn then scanBtn:Hide() end
  elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
    onBrowseResults()
  elseif event == "ZONE_CHANGED_NEW_AREA" or event == "ZONE_CHANGED" then
    if HerbPriceDB.zoneOnly and frame then C_Timer.After(0.5, rebuild) end
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    if frame and frame:IsShown() and not itemInfoPending then
      itemInfoPending = true
      C_Timer.After(1, function() itemInfoPending = false; rebuild() end)
    end
  end
end)

-- ================= SLASH COMMANDS =================
SLASH_HERBPRICE1 = "/hp"
SLASH_HERBPRICE2 = "/herbprice"
SlashCmdList["HERBPRICE"] = function(cmd)
  local lower = string.lower(strtrim(cmd or ""))
  if lower == "" or lower == "toggle" then toggleFrame()
  elseif lower == "show" or lower == "showall" then
    frame:Show(); HerbPriceDB.hidden = nil
    if minimapBtn and lower == "showall" then minimapBtn:Show(); HerbPriceDB.minimapHidden = nil end
  elseif lower == "hide" then frame:Hide(); HerbPriceDB.hidden = true
  elseif lower == "lock" then HerbPriceDB.locked = true; updateLockButton()
  elseif lower == "unlock" then HerbPriceDB.locked = nil; updateLockButton()
  elseif lower == "scan" then startScan()
  elseif lower == "all" then
    HerbPriceDB.showAll = not HerbPriceDB.showAll
    rebuild()
    print_("|cffffff00HerbPrice: herbs without a price " .. (HerbPriceDB.showAll and "shown" or "hidden") .. ".|r")
  elseif lower == "view" then setView(nextView(1)); rebuild()
  elseif lower == "ore" or lower == "ores" or lower == "herb" or lower == "herbs" then
    HerbPriceDB.cat = lower:sub(1, 3) == "ore" and "ore" or "herb"; rebuild()
  elseif lower == "zone" or lower == "top5" or lower == "top10" or lower == "allherbs" then
    setView(lower == "allherbs" and "all" or lower); rebuild()
  elseif lower == "minimap" then
    HerbPriceDB.minimapHidden = not HerbPriceDB.minimapHidden
    if minimapBtn then minimapBtn:SetShown(not HerbPriceDB.minimapHidden) end
  elseif lower == "minimaplock" then
    HerbPriceDB.minimapLocked = not HerbPriceDB.minimapLocked
    print_("|cffffff00HerbPrice: minimap icon " .. (HerbPriceDB.minimapLocked and "locked" or "unlocked") .. ".|r")
  elseif lower == "list" then printList()
  elseif lower == "reset" then
    HerbPriceDB.prices = {}
    rebuild()
    print_("|cffffff00HerbPrice: own scan prices cleared (Auctionator's stay).|r")
  else
    print_("|cffffff00HerbPrice commands:|r")
    print_("|cffffff00  /hp|r  show / hide the window")
    print_("|cffffff00  /hp lock | unlock|r  lock the window")
    print_("|cffffff00  /hp scan|r  scan herb prices (Auction House open)")
    print_("|cffffff00  /hp all|r  also show herbs without a price")
    print_("|cffffff00  /hp herbs | ores|r  switch the list (= the icon at the top left)")
    print_("|cffffff00  /hp view|r  next view (All / Zone / Top 5 / Top 10), like the button")
    print_("|cffffff00  /hp list|r  print the prices to chat")
    print_("|cffffff00  /hp minimap | minimaplock|r  hide / lock the minimap icon")
    print_("|cffffff00  /hp showall|r  bring back the window and the icon")
    print_("|cffffff00  /hp reset|r  clear your own scan prices")
  end
end
