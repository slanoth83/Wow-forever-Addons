-- QuestPlanner - Pix tab
-- Pix Xizzix <Undermine Trader> (Booty Bay, Stranglethorn Vale; npc 227853): what he sells for Tarnished
-- Undermine Real and the price. Source: Wowhead WoW Forever (wowhead.com/forever/npc=227853), 2026-11-30.
-- The new level 60 items are IDs 272393-272440 (read from the game at run time, the price by slot);
-- the rest are listed below. For your own class: upgrade % (OneForAll's Armory), BiS for your class, in bags.

local _, ns = ...
local A -- ns.api (QuestPlanner.lua)

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
local GetItemCount = GetItemCount or (C_Item and C_Item.GetItemCount)
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

local CURRENCY = 3469 -- Tarnished Undermine Real
local CUR_NAME = "Tarnished Undermine Real"
local FIRST, LAST = 272393, 272440
local SLOT_COST = { INVTYPE_TRINKET = 125, INVTYPE_WAIST = 100, INVTYPE_FINGER = 75, INVTYPE_CLOAK = 75, INVTYPE_RELIC = 50 }
local SLOT_GROUP = { INVTYPE_TRINKET = "Trinkets", INVTYPE_FINGER = "Rings", INVTYPE_CLOAK = "Cloaks",
  INVTYPE_RELIC = "Relics", INVTYPE_WAIST = "Belts" }
local GROUPS = { "Trinkets", "Rings", "Cloaks", "Belts", "Relics", "Other" }
-- other things he sells (Wowhead), price in Reals
local OTHER = {
  { 228175, 15 }, { 228176, 15 },                                     -- Libram of Holy Alacrity, Totem of Thunder
  { 13518, 50 }, { 13519, 50 }, { 13520, 50 }, { 13521, 50 }, { 13522, 50 }, -- flask recipes
  { 17010, 15 }, { 17011, 15 }, { 17012, 10 },                        -- Fiery Core, Lava Core, Core Leather
  { 228189, 25 },                                                     -- Gift of Gob
  { 232454, 5 }, { 232455, 5 }, { 232456, 5 },                        -- emblems
  { 226405, 5 },                                                      -- Damaged Undermine Supply Crate
}
local OTHER_CLASS = { [228175] = "PALADIN", [228176] = "SHAMAN" }
-- the class each belt is for (Wowhead)
local BELT_CLASS = {
  ["Magician's Cord"] = "MAGE", ["Penitent's Cinch"] = "PRIEST", ["Assassin's Waistguard"] = "ROGUE",
  ["Shifter's Belt"] = "DRUID", ["Caretaker's Cord"] = "DRUID", ["Elunite Cord"] = "DRUID",
  ["Ranger's Belt"] = "HUNTER", ["Stormseeker's Girdle"] = "SHAMAN", ["Prophet's Waistcord"] = "SHAMAN",
  ["Windseeker's Belt"] = "SHAMAN", ["Valiant's Waistguard"] = "WARRIOR", ["Vindicator's Belt"] = "PALADIN",
  ["Redeemer's Waistcord"] = "PALADIN",
}
local RELIC_CLASS = { [7] = "PALADIN", [8] = "DRUID", [9] = "SHAMAN" } -- libram, idol, totem

local view = { group = "all", mine = true }

local function classColor(tok)
  local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[tok]
  return (c and c.colorStr and ("|c" .. c.colorStr)) or "|cffffffff"
end

local function currency()
  if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
    local ok, info = pcall(C_CurrencyInfo.GetCurrencyInfo, CURRENCY)
    if ok and info then return info.quantity or 0, info.iconFileID end
  end
end

local function curText(n, have)
  local _, icon = currency()
  local c = (have and n <= have) and "|cff40ff40" or (have and "|cffff6060" or "|cffffffff")
  return c .. n .. "|r" .. (icon and (" |T" .. icon .. ":14:14|t") or " |cff9d9d9dReals|r")
end

-- every item: { id, cost, group, class (token or nil = anyone) }
local function items()
  local out = {}
  for id = FIRST, LAST do
    local _, _, _, loc, _, _, sub = nil, nil, nil, nil, nil, nil, nil
    if GetItemInfoInstant then _, _, _, loc, _, _, sub = GetItemInfoInstant(id) end
    if loc and SLOT_COST[loc] then
      local it = { id = id, cost = SLOT_COST[loc], group = SLOT_GROUP[loc] }
      if loc == "INVTYPE_RELIC" then it.class = RELIC_CLASS[sub] end
      if loc == "INVTYPE_WAIST" then
        local name = GetItemInfo and GetItemInfo(id)
        it.class = name and BELT_CLASS[name]
        it.classUnknown = not name
      end
      out[#out + 1] = it
    end
  end
  for _, o in ipairs(OTHER) do
    out[#out + 1] = { id = o[1], cost = o[2], group = "Other", class = OTHER_CLASS[o[1]] }
  end
  return out
end

-- item IDs in your class's BiS lists (any spec)
local function bisSet(cls)
  local set = {}
  local OFA = A.OFA()
  for _, lists in pairs((OFA and OFA.BIS_LISTS and OFA.BIS_LISTS[cls]) or {}) do
    for _, arr in pairs(lists.preraid or {}) do
      for _, id in ipairs(arr) do set[math.abs(id)] = true end
    end
  end
  return set
end

local function itemRow(L, it, have, bis)
  local me, OFA = A.me(), A.OFA()
  local name, link, quality, _, reqLevel
  if GetItemInfo then name, link, quality, _, reqLevel = GetItemInfo(it.id) end
  if not name and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, it.id) end
  local icon = GetItemIcon and GetItemIcon(it.id)
  local qc = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
  local text = (icon and ("|T" .. icon .. ":16:16|t ") or "") .. (qc and qc.hex or "|cffffffff") .. (name or ("Item " .. it.id)) .. "|r"
  if bis[it.id] then text = "|cffffd100*BiS*|r " .. text end
  if it.class then text = text .. "  " .. classColor(it.class) .. A.className(it.class) .. "|r" end
  if reqLevel and reqLevel > (me.level or 60) then text = text .. "  |cffff5050lvl " .. reqLevel .. "|r" end

  local right = {}
  local GV = OFA and OFA.GearValue
  if it.group ~= "Other" and GV and GV.Change and (not it.class or it.class == me.real.class) then
    local kind, pct = GV.Change(it.id)
    if kind == "worn" then right[#right + 1] = "|cff40ff40equipped|r"
    elseif kind == "up" then right[#right + 1] = (GV.UP or "") .. " |cff40ff40+" .. GV.Pct(pct) .. "%|r"
    elseif kind == "new" then right[#right + 1] = "|cff40ff40new slot|r"
    elseif kind == "down" then right[#right + 1] = "|cffff6060-" .. GV.Pct(pct) .. "%|r" end
  end
  if GetItemCount and (GetItemCount(it.id) or 0) > 0 then right[#right + 1] = "|cffffd100in bags|r" end
  right[#right + 1] = curText(it.cost, have)

  L:Add({
    text = text, indent = 4, gap = 2, bg = 0.045, height = 20, right = table.concat(right, "   "),
    bar = bis[it.id] and { 1, 0.82, 0 } or { 0.35, 0.35, 0.35 },
    tip = function(t) t:SetItemByID(it.id) end,
    onClick = function()
      local _, l = GetItemInfo(it.id)
      if not l then return end
      if IsModifiedClick and IsModifiedClick("CHATLINK") then ChatEdit_InsertLink(l)
      elseif IsModifiedClick and IsModifiedClick("DRESSUP") and DressUpItemLink then DressUpItemLink(l) end
    end,
  })
end

function ns.RenderPix(L)
  A = A or ns.api
  local me = A.me()
  local myClass = me.real.class
  local have = currency()
  local bis = bisSet(myClass)
  local search = A.search()

  L:Add({ text = "Pix Xizzix  |cff9d9d9d<Undermine Trader>|r", font = "GameFontNormalLarge", color = A.GOLD, gap = 2, height = 22 })
  L:Add({ text = "|cffaaaaaaBooty Bay, Stranglethorn Vale - sells for " .. CUR_NAME .. ".|r"
    .. (have and ("   You have " .. curText(have)) or ""), indent = 4, gap = 2 })
  L:Add({ text = "|cff9d9d9dShift + click = link, Ctrl + click = try it on. " .. (view.mine and "Showing what your class can use (left: All classes)." or "All classes.") .. " Prices: Wowhead.|r", indent = 4, gap = 2 })

  local list = items()
  local shown = 0
  for _, g in ipairs(GROUPS) do
    if view.group == "all" or view.group == g then
      local rows = {}
      for _, it in ipairs(list) do
        if it.group == g and (not view.mine or not it.class or it.class == myClass) then
          local n = GetItemInfo and GetItemInfo(it.id)
          if search == "" or (n and n:lower():find(search, 1, true)) then rows[#rows + 1] = it end
        end
      end
      table.sort(rows, function(a, b)
        if (bis[a.id] and 1 or 0) ~= (bis[b.id] and 1 or 0) then return bis[a.id] and true or false end
        local na, nb = GetItemInfo and GetItemInfo(a.id) or "", GetItemInfo and GetItemInfo(b.id) or ""
        return (na or "") < (nb or "")
      end)
      if #rows > 0 then
        L:Add({ text = g, font = "GameFontNormal", color = A.GOLD, gap = 10, height = 18 })
        for _, it in ipairs(rows) do itemRow(L, it, have, bis); shown = shown + 1 end
      end
    end
  end
  if shown == 0 then L:Add({ text = "|cff9d9d9dNothing to show" .. (search ~= "" and " (search)" or "") .. ".|r", gap = 6 }) end
end

function ns.RenderPixNav(N)
  A = A or ns.api
  local function item(text, sel, onClick)
    N:Add({ text = text, bg = sel and 0.16 or nil, bar = sel and A.GOLD or nil, height = 17,
      onClick = function() onClick(); A.renderAll() end })
  end
  N:Add({ text = "Show", font = "GameFontNormal", color = A.GOLD, gap = 2, height = 18 })
  item("Your class (" .. A.className(A.me().real.class) .. ")", view.mine, function() view.mine = true end)
  item("All classes", not view.mine, function() view.mine = false end)
  N:Add({ text = "Items", font = "GameFontNormal", color = A.GOLD, gap = 8, height = 18 })
  item("Everything", view.group == "all", function() view.group = "all" end)
  for _, g in ipairs(GROUPS) do item(g, view.group == g, function() view.group = g end) end
end
