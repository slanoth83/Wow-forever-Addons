-- EnchantPrices (WoW Forever, interface 16001) - Slanoth83
-- The 5 best enchants for every gear slot, for every class and spec, with the recipe and the price of its materials.
--
-- All data comes from OneForAll (by Smoergi), read from its global table _G.OneForAll; OneForAll is not changed:
--   OneForAll.ENCHANT_OPTIONS   every enchant, armor kit, scope, spike and arcanum: where it fits (item class, inventory
--                               type and subclass masks), the recipe spell, the profession and skill, or where to get it
--   OneForAll.ENCHANTS          what each enchant gives (stats)
--   OneForAll.GEAR_WEIGHTS      stat weights per class and spec (level 60, Geared Forever's values)
--   OneForAll.PROFESSION_RECIPES  the materials of each recipe
-- Prices (0.2): Auctionator's last scan (Auctionator.API.v1.GetAuctionPriceByItemID); a material Auctionator has no
-- price for comes from a vendor price when one is known (Auctionator's own, else OneForAll's data), else it has no
-- price and the total is marked "*".
-- "Best" = the most stat weight for the spec. Procs (Crusader, Lifestealing ...) have no stats; Crusader is counted
-- as about +35 Strength (its average over a fight), the other procs are left out.
--
-- Shift-click a row (0.3): its materials go to the Auctionator shopping list "Enchant Mats" (made when it is not there;
-- the same material again adds to its quantity). /ench clearmats empties the list.
--
-- Wowhead picks (0.4): Recommended.lua holds the enchants Wowhead's WoW Forever guides recommend for each spec and slot
-- (level 60 PvE). They are marked "Wowhead #n"; a pick that is not in the stat-weight top 3 is listed below it, so
-- slots with no stat value for the spec (back, shoulder, neck ...) still show what to use. New slots: Neck, Off-hand.
--
-- Slot column (0.5): the icons on the left are the slots (your equipped item's icon, else the empty slot); click one to
-- see its 5 best enchants. The selected slot is remembered.
--
-- Help (0.6): the "?" button at the top right opens a help panel beside the window.
-- 0.6.1: the bottom text is on two lines (status above, mouse hints below).
--
-- /ench          open / close
-- /ench minimap  minimap icon on / off
-- /ench lock     lock / unlock the minimap icon

local ADDON, ns = ...
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemCount = GetItemCount or (C_Item and C_Item.GetItemCount)
local TOP = 5

local db
local frame, minimapBtn
local function OFA() return type(_G.OneForAll) == "table" and _G.OneForAll or nil end
local function msg(t) DEFAULT_CHAT_FRAME:AddMessage("|cffa335eeEnchantPrices:|r " .. t) end

local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local CLASS_NAME = { WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
  SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid" }

-- inventory type numbers (bits of an option's "t" mask)
local INV = { HEAD = 1, NECK = 2, HOLDABLE = 23, SHOULDER = 3, CHEST = 5, WAIST = 6, LEGS = 7, FEET = 8, WRIST = 9, HAND = 10, ONEHAND = 13,
  SHIELD = 14, RANGED = 15, CLOAK = 16, TWOHAND = 17, ROBE = 20, MAINHAND = 21, RANGEDRIGHT = 26 }
-- the slots shown: item class (2 weapon, 4 armor), the inventory types and subclasses an item there can have,
-- weapon speed for "+x Weapon Damage", and the classes that use the slot
local SLOTS = {
  { key = "head", name = "Head", inv_slot = "HeadSlot", c = 4, inv = { INV.HEAD }, sub = { 1, 2, 3, 4 } },
  { key = "neck", inv_slot = "NeckSlot", name = "Neck", c = 4, inv = { INV.NECK }, sub = { 0 } },
  { key = "shoulder", inv_slot = "ShoulderSlot", name = "Shoulder", c = 4, inv = { INV.SHOULDER }, sub = { 1, 2, 3, 4 } },
  { key = "back", inv_slot = "BackSlot", name = "Back", c = 4, inv = { INV.CLOAK }, sub = { 1 } },
  { key = "chest", inv_slot = "ChestSlot", name = "Chest", c = 4, inv = { INV.CHEST, INV.ROBE }, sub = { 1, 2, 3, 4 } },
  { key = "wrist", inv_slot = "WristSlot", name = "Wrist", c = 4, inv = { INV.WRIST }, sub = { 1, 2, 3, 4 } },
  { key = "hands", inv_slot = "HandsSlot", name = "Hands", c = 4, inv = { INV.HAND }, sub = { 1, 2, 3, 4 } },
  { key = "legs", inv_slot = "LegsSlot", name = "Legs", c = 4, inv = { INV.LEGS }, sub = { 1, 2, 3, 4 } },
  { key = "feet", inv_slot = "FeetSlot", name = "Feet", c = 4, inv = { INV.FEET }, sub = { 1, 2, 3, 4 } },
  { key = "weapon", inv_slot = "MainHandSlot", tag = "1H", name = "Weapon (one-hand)", c = 2, inv = { INV.ONEHAND, INV.MAINHAND }, sub = { 0, 4, 7, 13, 15 }, speed = 2.6 },
  { key = "twohand", inv_slot = "MainHandSlot", tag = "2H", name = "Weapon (two-hand)", c = 2, inv = { INV.TWOHAND }, sub = { 1, 5, 6, 8, 10 }, speed = 3.5,
    classes = { WARRIOR = true, PALADIN = true, HUNTER = true, SHAMAN = true, DRUID = true, PRIEST = true, MAGE = true, WARLOCK = true } },
  { key = "shield", inv_slot = "SecondaryHandSlot", tag = "Sh", name = "Shield", c = 4, inv = { INV.SHIELD }, sub = { 6 }, classes = { WARRIOR = true, PALADIN = true, SHAMAN = true } },
  { key = "offhand", inv_slot = "SecondaryHandSlot", tag = "OH", name = "Off-hand (held item)", c = 4, inv = { INV.HOLDABLE }, sub = { 0 },
    classes = { PALADIN = true, PRIEST = true, SHAMAN = true, MAGE = true, WARLOCK = true, DRUID = true } },
  { key = "ranged", inv_slot = "RangedSlot", name = "Ranged (scope)", c = 2, inv = { INV.RANGED, INV.RANGEDRIGHT }, sub = { 2, 3, 18 }, speed = 3.0, ranged = true,
    classes = { HUNTER = true } },
}

-- procs without stats: an average stat value over a fight (else left out)
local PROC = { [1900] = { ITEM_MOD_STRENGTH_SHORT = 35 } } -- Crusader: +100 Strength for 15 s, about 1 proc a minute
local PROC_NOTE = { [1900] = "proc, ~35 Str on average" }

local function hasBit(mask, n) mask = mask or 0; return mask == 0 or math.floor(mask / 2 ^ n) % 2 == 1 end
local function fits(o, slot)
  if o.c ~= slot.c or o.st == 0 then return false end
  local okInv = false
  for _, n in ipairs(slot.inv) do if hasBit(o.t, n) then okInv = true; break end end
  if not okInv then return false end
  for _, s in ipairs(slot.sub) do if hasBit(o.m, s) then return true end end
  return false
end

-- value of an enchant for a spec's weights
local function value(eid, w, slot)
  local O = OFA()
  local e = O and O.ENCHANTS and O.ENCHANTS[eid]
  if not e then return 0 end
  local stats = e[3] and PROC[eid] or e[2]
  if not stats then return 0 end
  local KEYS, RATING = O.GEAR_STAT_KEYS or {}, O.GEAR_RATING or {}
  local v = 0
  for k, n in pairs(stats) do
    local pk = k:match("^PCT_(.+)$")
    if pk then
      local s = KEYS[pk]; if s and w[s] then v = v + n * w[s] end -- weights of ratings are per 1 %
    elseif k == "WEAPON_DAMAGE" then
      local wk = slot.ranged and "dpsranged" or "dpsmelee"
      if slot.speed and w[wk] then v = v + n / slot.speed * w[wk] end
    else
      local s = KEYS[k]
      if s and w[s] then
        if RATING[s] then v = v + n / RATING[s] * w[s] else v = v + n * w[s] end
      end
    end
  end
  return v
end

-- recipe of an option: the materials (OneForAll's profession data), found by the recipe spell
local recipeCache = {}
local function recipeOf(o)
  if not o.s or not o.p then return nil end
  local key = o.p .. ":" .. o.s
  if recipeCache[key] ~= nil then return recipeCache[key] or nil end
  local O = OFA()
  local list = O and O.PROFESSION_RECIPES and O.PROFESSION_RECIPES[o.p]
  local found = false
  for _, r in ipairs(list or {}) do if r.s == o.s then found = r; break end end
  recipeCache[key] = found
  return found or nil
end

-- price of one: Auctionator's scan, else a vendor price; second value "ah" / "vendor" / nil, third the scan age in days
local CALLER = "EnchantPrices"
local function A() return type(Auctionator) == "table" and Auctionator.API and Auctionator.API.v1 or nil end
local function buyPrice(id)
  local api = A()
  if api and api.GetAuctionPriceByItemID then
    local ok, p = pcall(api.GetAuctionPriceByItemID, CALLER, id)
    if ok and type(p) == "number" and p > 0 then
      local age
      if api.GetAuctionAgeByItemID then local ok2, a = pcall(api.GetAuctionAgeByItemID, CALLER, id); if ok2 then age = a end end
      return p, "ah", age
    end
  end
  if api and api.GetVendorPriceByItemID then
    local ok, v = pcall(api.GetVendorPriceByItemID, CALLER, id)
    if ok and type(v) == "number" and v > 0 then return v, "vendor" end
  end
  local O = OFA()
  local SU = O and O.SkillUp
  local data = O and ((O.VENDOR_REAGENTS and O.VENDOR_REAGENTS[id]) or (O.VENDOR_PRICES and O.VENDOR_PRICES[id]))
  local v = data and SU and SU.VendorPrice and SU.VendorPrice(id)
  if type(v) == "number" and v > 0 then return v, "vendor" end
  return nil, nil
end

-- price of the materials: total copper, missing (a material without a price), the lines for the tooltip
local function matCost(r)
  local total, missing, lines = 0, false, {}
  for _, g in ipairs(r and r.r or {}) do
    local id, n, name = g[1], g[2] or 1, g[3]
    local p, src, age = buyPrice(id)
    if not p then missing = true end
    total = total + (p or 0) * n
    lines[#lines + 1] = { id = id, n = n, name = (GetItemInfo(id)) or name or ("item " .. id), price = p, src = src, age = age }
  end
  return total, missing, lines
end

-- Auctionator shopping list "Enchant Mats": the materials of the recipes you shift-click, with their quantities added up
local MATS_LIST = "Enchant Mats"
local function addToShoppingList(x)
  local api = A()
  if not (api and api.CreateShoppingList and api.ConvertToSearchString) then msg("Auctionator is not loaded."); return end
  if not (x and x.r and x.r.r and #x.r.r > 0) then msg(x and x.o and x.o.n .. " has no materials to buy (not crafted)." or "nothing to add."); return end
  -- what is on the list now: name -> quantity, in its order
  local order, qty = {}, {}
  if api.GetShoppingListItems and api.ConvertFromSearchString then
    local ok, items = pcall(api.GetShoppingListItems, CALLER, MATS_LIST)
    if ok and type(items) == "table" then
      for _, str in ipairs(items) do
        local ok2, term = pcall(api.ConvertFromSearchString, CALLER, str)
        if ok2 and type(term) == "table" and term.searchString then
          local n = term.searchString
          if not qty[n] then order[#order + 1] = n; qty[n] = 0 end
          qty[n] = qty[n] + (tonumber(term.quantity) or 0)
        end
      end
    end
  end
  local added = {}
  for _, g in ipairs(x.r.r) do
    local n = (GetItemInfo(g[1])) or g[3]
    if n then
      if not qty[n] then order[#order + 1] = n; qty[n] = 0 end
      qty[n] = qty[n] + (g[2] or 1)
      added[#added + 1] = (g[2] or 1) .. "x " .. n
    end
  end
  local strings = {}
  for _, n in ipairs(order) do
    local term = { searchString = n, isExact = true }
    if qty[n] and qty[n] > 0 then term.quantity = qty[n] end
    local ok, str = pcall(api.ConvertToSearchString, CALLER, term)
    strings[#strings + 1] = ok and str or ('"' .. n .. '"')
  end
  local ok, err = pcall(api.CreateShoppingList, CALLER, MATS_LIST, strings)
  if ok then msg("added to Auctionator list \"" .. MATS_LIST .. "\": " .. table.concat(added, ", "))
  else msg("could not change the Auctionator list: " .. tostring(err)) end
end
local function clearShoppingList()
  local api = A()
  if not (api and api.CreateShoppingList) then msg("Auctionator is not loaded."); return end
  local ok = pcall(api.CreateShoppingList, CALLER, MATS_LIST, {})
  if ok then msg("Auctionator list \"" .. MATS_LIST .. "\" emptied.") end
end

local function money(c)
  local O = OFA()
  if O and O.QoL and O.QoL.Money then return O.QoL.Money(math.floor((c or 0) + 0.5)) end
  c = math.floor((c or 0) + 0.5)
  local g, s, cc = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  if g > 0 then return string.format("%dg %ds", g, s) elseif s > 0 then return string.format("%ds %dc", s, cc) end
  return cc .. "c"
end

-- the best options of a slot for a spec: one per enchant effect (the cheapest way to get it), best value first
local function best(slot, w)
  local O = OFA()
  local byEffect = {}
  for _, o in ipairs(O and O.ENCHANT_OPTIONS or {}) do
    if fits(o, slot) then
      local v = value(o.e, w, slot)
      if v > 0 then
        local r = recipeOf(o)
        local cost, guess = matCost(r)
        local cur = byEffect[o.e]
        local entry = { o = o, v = v, r = r, cost = r and cost or nil, guess = guess }
        if not cur or ((entry.cost or math.huge) < (cur.cost or math.huge)) then byEffect[o.e] = entry end
      end
    end
  end
  local list = {}
  for _, x in pairs(byEffect) do list[#list + 1] = x end
  table.sort(list, function(a, b)
    if math.abs(a.v - b.v) > 1e-6 then return a.v > b.v end
    return (a.cost or math.huge) < (b.cost or math.huge)
  end)
  local out = {}
  for i = 1, math.min(TOP, #list) do out[i] = list[i] end
  return out
end

-- an option by its Wowhead id: "s123" = recipe spell, "i123" = item
local optById
local function optionOf(id)
  if not optById then
    local O = OFA()
    if not (O and O.ENCHANT_OPTIONS) then return nil end
    optById = {}
    for _, o in ipairs(O.ENCHANT_OPTIONS) do
      if o.s and not optById["s" .. o.s] then optById["s" .. o.s] = o end
      if o.i and not optById["i" .. o.i] then optById["i" .. o.i] = o end
    end
  end
  return optById[id]
end

-- the stat-weight top 3 plus Wowhead's picks for the spec (marked x.wh = rank); picks not in the top 3 come after it
local function withPicks(slot, w, cls, specName)
  local list = best(slot, w)
  local picks = ns.WH_PICKS and ns.WH_PICKS[cls] and ns.WH_PICKS[cls][specName]
  picks = picks and picks[slot.key]
  for rank, id in ipairs(picks or {}) do
    local o = optionOf(id)
    if o and fits(o, slot) then
      local hit
      for _, x in ipairs(list) do if x.o.e == o.e then hit = x; break end end
      if hit then
        hit.wh = hit.wh or rank
      else
        local r = recipeOf(o)
        local cost, guess = matCost(r)
        list[#list + 1] = { o = o, v = value(o.e, w, slot), r = r, cost = r and cost or nil, guess = guess, wh = rank, extra = true }
      end
    end
  end
  return list
end

local function specsOf(cls)
  local O = OFA()
  local g = O and O.GEAR_WEIGHTS and O.GEAR_WEIGHTS[cls]
  return g and g.specs or {}
end

-- window ---------------------------------------------------------------------------------------------------------------
local WIDTH, HEIGHT = 600, 600
local rows, heads, content, scroll, classBtns, specBtns, slotBtns = {}, {}, nil, nil, {}, {}, {}
local COL = 44 -- width of the slot icon column
local refresh

local function rowTooltip(self)
  local x = self.entry
  if not x then return end
  local o = x.o
  local O = OFA()
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:SetText(o.n, 1, 0.82, 0)
  local e = O and O.ENCHANTS and O.ENCHANTS[o.e]
  if e then GameTooltip:AddLine(e[1], 1, 1, 1, true) end
  if PROC_NOTE[o.e] then GameTooltip:AddLine("(" .. PROC_NOTE[o.e] .. ")", 0.7, 0.7, 0.7) end
  if x.wh then GameTooltip:AddLine("Wowhead's WoW Forever guide: pick #" .. x.wh .. " for this spec", 0.41, 0.8, 0.94, true) end
  GameTooltip:AddLine(" ")
  if o.p then GameTooltip:AddLine(o.p .. (o.req and (" " .. o.req) or ""), 0.6, 0.8, 1) end
  if x.r and x.r.rn then GameTooltip:AddLine("Recipe: " .. x.r.rn, 0.8, 0.8, 0.8, true) end
  if o.src then GameTooltip:AddLine(o.src, 0.8, 0.8, 0.8, true) end
  if x.r then
    local total, guess, lines = matCost(x.r)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Materials:", 1, 0.82, 0)
    for _, l in ipairs(lines) do
      local have = GetItemCount and GetItemCount(l.id, true) or 0
      local p = l.price and money(l.price * l.n) or "|cffff5050no price|r"
      local where = l.src == "vendor" and " |cff9d9d9d(vendor)|r"
        or l.src == "ah" and (" |cff9d9d9d(AH" .. (l.age and l.age > 0 and (", " .. l.age .. " d old") or "") .. ")|r") or ""
      GameTooltip:AddDoubleLine(l.n .. " x " .. l.name .. (have > 0 and (" |cff40ff40(" .. have .. ")|r") or ""), p .. where, 1, 1, 1, 1, 1, 1)
    end
    GameTooltip:AddDoubleLine("Total", money(total) .. (guess and " |cffff5050*|r" or ""), 1, 0.82, 0, 1, 1, 1)
    if guess then GameTooltip:AddLine("* = a material has no price in Auctionator's scan (and no vendor price): the total is without it. Scan the auction house with Auctionator.", 0.6, 0.6, 0.6, true) end
    if not A() then GameTooltip:AddLine("Auctionator is not loaded.", 1, 0.3, 0.3) end
    GameTooltip:AddLine("(green number = how many you have, bags and bank)", 0.5, 0.5, 0.5)
  end
  if x.r and x.r.r and #x.r.r > 0 then
    GameTooltip:AddLine("Shift-click: add the materials to the Auctionator list \"" .. MATS_LIST .. "\"", 0.41, 0.8, 0.94)
  end
  if o.i then
    local ah, src = buyPrice(o.i)
    if src ~= "ah" then ah = nil end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Item: " .. ((GetItemInfo(o.i)) or ("item " .. o.i)) .. (ah and ("  -  auction house " .. money(ah)) or ""), 0.8, 0.8, 0.8, true)
  end
  GameTooltip:Show()
end

local function newRow(i)
  local r = CreateFrame("Button", nil, content)
  r:SetSize(WIDTH - 50 - COL, 30)
  local hl = r:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.07)
  r.rank = r:CreateFontString(nil, "OVERLAY", "GameFontNormal"); r.rank:SetPoint("LEFT", 6, 0); r.rank:SetWidth(16)
  r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); r.name:SetPoint("TOPLEFT", 26, -2)
  r.name:SetWidth(300); r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
  r.sub = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.sub:SetPoint("BOTTOMLEFT", 26, 2)
  r.sub:SetWidth(340); r.sub:SetJustifyH("LEFT"); r.sub:SetWordWrap(false); r.sub:SetTextColor(0.62, 0.6, 0.56)
  r.cost = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); r.cost:SetPoint("TOPRIGHT", -6, -2); r.cost:SetJustifyH("RIGHT")
  r.val = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.val:SetPoint("BOTTOMRIGHT", -6, 2); r.val:SetJustifyH("RIGHT")
  r:SetScript("OnEnter", rowTooltip)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  r:SetScript("OnClick", function(self) if IsShiftKeyDown() then addToShoppingList(self.entry) end end)
  rows[i] = r
  return r
end

local function newHead(i)
  local h = content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  h:SetTextColor(1, 0.82, 0)
  h.line = content:CreateTexture(nil, "ARTWORK"); h.line:SetHeight(1); h.line:SetColorTexture(1, 0.82, 0, 0.35)
  heads[i] = h
  return h
end

-- icon of a slot: the equipped item's, else the empty-slot picture
local function slotIcon(slot)
  if GetInventorySlotInfo and slot.inv_slot then
    local ok, id, empty = pcall(GetInventorySlotInfo, slot.inv_slot)
    if ok and id then
      local tex = GetInventoryItemTexture and GetInventoryItemTexture("player", id)
      return tex or empty
    end
  end
  return "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function slotButton(i)
  local b = CreateFrame("Button", nil, frame)
  b:SetSize(32, 32)
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints()
  b.sel = b:CreateTexture(nil, "OVERLAY"); b.sel:SetPoint("TOPLEFT", -3, 3); b.sel:SetPoint("BOTTOMRIGHT", 3, -3)
  b.sel:SetTexture("Interface\\Buttons\\CheckButtonHilight"); b.sel:SetBlendMode("ADD")
  b.tag = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall"); b.tag:SetPoint("BOTTOMRIGHT", -1, 2)
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  b:SetScript("OnClick", function(self) db.slot = self.slot.key; scroll:SetVerticalScroll(0); refresh() end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.slot.name)
    if self.top then GameTooltip:AddLine("Best: " .. self.top, 1, 1, 1, true) end
    GameTooltip:AddLine("Click: the 5 best enchants", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  slotBtns[i] = b
  return b
end

refresh = function()
  if not frame or not frame:IsShown() then return end
  if not CLASS_NAME[db.class or ""] then local _, c = UnitClass("player"); db.class = CLASS_NAME[c or ""] and c or "WARRIOR" end
  local cls = db.class
  local specs = specsOf(cls)
  if not specs[db.spec or 0] then db.spec = 1 end
  local sp = specs[db.spec]
  for _, b in ipairs(classBtns) do if b.cls == cls then b:LockHighlight() else b:UnlockHighlight() end end
  for i, b in ipairs(specBtns) do
    local s = specs[i]
    if s then b:SetText(s.name); b:Show(); if i == db.spec then b:LockHighlight() else b:UnlockHighlight() end else b:Hide() end
  end
  local w = sp and sp.raid or {}
  -- slot column: the slots this class uses
  local shown, selected = {}, nil
  for _, slot in ipairs(SLOTS) do
    if not slot.classes or slot.classes[cls] then
      shown[#shown + 1] = slot
      if slot.key == db.slot then selected = slot end
    end
  end
  if not selected then selected = shown[1]; db.slot = selected and selected.key end
  for i, slot in ipairs(shown) do
    local b = slotBtns[i] or slotButton(i)
    b.slot = slot
    b.icon:SetTexture(slotIcon(slot))
    b.tag:SetText(slot.tag or "")
    b.sel:SetShown(slot == selected)
    b.icon:SetDesaturated(slot ~= selected and true or false)
    local first = best(slot, w)[1]
    b.top = first and first.o.n or nil
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", 14, -102 - (i - 1) * 34); b:Show()
  end
  for i = #shown + 1, #slotBtns do slotBtns[i]:Hide() end
  local y, ri, hi, total = 0, 0, 0, 0
  for _, slot in ipairs(SLOTS) do
    if slot == selected then
      hi = hi + 1
      local h = heads[hi] or newHead(hi)
      h:ClearAllPoints(); h:SetPoint("TOPLEFT", 4, -y); h:Show()
      h.line:ClearAllPoints(); h.line:SetPoint("TOPLEFT", 2, -(y + 16)); h.line:SetPoint("TOPRIGHT", -2, -(y + 16)); h.line:Show()
      local list = withPicks(slot, w, cls, sp and sp.name)
      h:SetText(slot.name .. (#list == 0 and "  |cff707070- nothing that helps this spec|r" or ""))
      y = y + 20
      for i, x in ipairs(list) do
        ri = ri + 1
        local r = rows[ri] or newRow(ri)
        r.entry = x
        local o = x.o
        local O = OFA()
        local e = O and O.ENCHANTS and O.ENCHANTS[o.e]
        r.rank:SetText(x.extra and "|cff69ccf0WH|r" or (i .. "."))
        r.name:SetText(o.n)
        if x.extra then r.name:SetTextColor(0.41, 0.8, 0.94) else r.name:SetTextColor(i == 1 and 0.25 or 1, 1, i == 1 and 0.25 or 1) end
        local parts = { e and e[1] or "" }
        if x.wh then table.insert(parts, 1, "|cff69ccf0Wowhead #" .. x.wh .. "|r") end
        if PROC_NOTE[o.e] then parts[1] = parts[1] .. " (" .. PROC_NOTE[o.e] .. ")" end
        if o.p then parts[#parts + 1] = o.p .. (o.req and (" " .. o.req) or "") end
        if o.src then parts[#parts + 1] = o.src end
        r.sub:SetText(table.concat(parts, "  ·  "))
        if x.cost then
          if x.cost == 0 and x.guess then r.cost:SetText("|cffff5050no AH price|r")
          else r.cost:SetText(money(x.cost) .. (x.guess and " |cffff5050*|r" or "")) end
        elseif o.src then
          r.cost:SetText("|cff9d9d9dnot crafted|r")
        else
          r.cost:SetText("|cff9d9d9d-|r")
        end
        r.val:SetText(x.v > 0 and string.format("value %.1f", x.v) or "|cff69ccf0Wowhead pick|r")
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 2, -y); r:Show()
        y = y + 32
        total = total + 1
      end
      y = y + 6
    end
  end
  for i = ri + 1, #rows do rows[i]:Hide() end
  for i = hi + 1, #heads do heads[i]:Hide(); heads[i].line:Hide() end
  content:SetHeight(math.max(y, 10))
  frame.status:SetText(CLASS_NAME[cls] .. " - " .. (sp and sp.name or "?") .. " - " .. (selected and selected.name or "") .. "  ·  |cff69ccf0WH|r = Wowhead pick")
end

local function button(parent, text, w, tip)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, 22); b:SetText(text)
  if tip then
    b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(text); GameTooltip:AddLine(tip, 1, 1, 1, true); GameTooltip:Show() end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  return b
end

local toggleHelp
local function createFrame()
  frame = CreateFrame("Frame", "EnchantPricesFrame", UIParent, "BackdropTemplate")
  frame:SetSize(WIDTH, HEIGHT)
  local p = db.pos
  if p then frame:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else frame:SetPoint("CENTER") end
  frame:SetFrameStrata("HIGH"); frame:SetToplevel(true)
  frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 } })
  frame:SetBackdropColor(0.05, 0.05, 0.06, 1); frame:SetBackdropBorderColor(0.6, 0.4, 0.8, 1)
  frame:EnableMouse(true); frame:SetMovable(true); frame:SetClampedToScreen(true); frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local a, _, rp, x, y2 = self:GetPoint(); db.pos = { a, rp, x, y2 }
  end)
  tinsert(UISpecialFrames, "EnchantPricesFrame")
  local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); title:SetPoint("TOPLEFT", 14, -12)
  title:SetText("Enchant Prices  |cff9d9d9dbest 5 per slot|r")
  local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", -2, -2)
  local help = button(frame, "?", 24, "Help: what the window shows and how to use it.")
  help:SetPoint("RIGHT", close, "LEFT", -2, 0); help:SetScript("OnClick", toggleHelp)

  -- class row (class icons), spec row
  local x = 12
  for i, cls in ipairs(CLASSES) do
    local b = CreateFrame("Button", nil, frame)
    b:SetSize(28, 28); b:SetPoint("TOPLEFT", x, -38); x = x + 32
    b.cls = cls
    local t = b:CreateTexture(nil, "ARTWORK"); t:SetAllPoints()
    t:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
    local c = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[cls]
    if c then t:SetTexCoord(c[1], c[2], c[3], c[4]) end
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b.LockHighlight = function(self) self:SetAlpha(1); self:SetSize(30, 30) end
    b.UnlockHighlight = function(self) self:SetAlpha(0.45); self:SetSize(28, 28) end
    b:SetScript("OnClick", function(self) db.class = self.cls; db.spec = 1; scroll:SetVerticalScroll(0); refresh() end)
    b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(CLASS_NAME[self.cls]); GameTooltip:Show() end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    classBtns[i] = b
  end
  for i = 1, 4 do
    local b = button(frame, "", 108)
    b:SetPoint("TOPLEFT", 12 + (i - 1) * 112, -72)
    b:SetScript("OnClick", function() db.spec = i; scroll:SetVerticalScroll(0); refresh() end)
    specBtns[i] = b
  end

  scroll = CreateFrame("ScrollFrame", "EnchantPricesScroll", frame, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 10 + COL, -102); scroll:SetPoint("BOTTOMRIGHT", -30, 42)
  content = CreateFrame("Frame", nil, scroll); content:SetSize(WIDTH - 44 - COL, 10); scroll:SetScrollChild(content)
  frame.status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); frame.status:SetPoint("BOTTOMLEFT", 14, 24); frame.status:SetPoint("RIGHT", -14, 0); frame.status:SetJustifyH("LEFT"); frame.status:SetWordWrap(false)
  frame.status:SetTextColor(0.7, 0.7, 0.7)
  local foot = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); foot:SetPoint("BOTTOMLEFT", 14, 10); foot:SetPoint("RIGHT", -14, 0); foot:SetJustifyH("LEFT")
  foot:SetText("Shift-click = materials to Auctionator list   ·   * = a price missing"); foot:SetTextColor(0.5, 0.5, 0.5)
  local clr = button(frame, "Clear mats", 80, "Empties the Auctionator shopping list \"" .. MATS_LIST .. "\".")
  clr:SetPoint("TOPRIGHT", -32, -72); clr:SetScript("OnClick", clearShoppingList)
  frame:SetScript("OnShow", refresh)
  frame:Hide()
end

-- help panel ----------------------------------------------------------------------------------------------------------
local HELP = {
  "|cffffd100What it shows|r",
  "The 5 best enchants for each gear slot, for the class and spec you pick at the top. \"Best\" = the most stat value with the spec's weights from OneForAll (Geared Forever's level 60 weights). The value is shown on the right of each row.",
  "",
  "|cffffd100Choosing|r",
  "- Class icons: pick a class.",
  "- Spec buttons: pick a spec.",
  "- Slot icons (left column): click a slot to see its 5 best enchants. The icon is your equipped item; 1H / 2H / Sh / OH mark one-hand, two-hand, shield and off-hand.",
  "",
  "|cffffd100Rows|r",
  "- |cff40ff40Green|r name = the best one.",
  "- |cff69ccf0Wowhead #n|r = Wowhead's WoW Forever guide recommends it for this spec (n = its order there).",
  "- |cff69ccf0WH|r rows (blue) = a Wowhead pick that is not in the top 5 by stats, e.g. back and shoulder enchants for specs with no stat value there.",
  "- Price = the materials at Auctionator's last scan (vendor price when the item is sold by a vendor).",
  "- |cffff5050*|r = a material has no price: scan the auction house with Auctionator.",
  "- \"not crafted\" = a quest, reputation or drop item (arcanums, librams, the Chromatic Mantle ...).",
  "",
  "|cffffd100Mouse|r",
  "- Hover a row: the recipe, every material with its price and how many you have (bags and bank).",
  "- Shift-click a row: its materials go to the Auctionator shopping list \"Enchant Mats\" (again = more of them).",
  "- Clear mats: empties that list.",
  "",
  "|cffffd100Commands|r",
  "/ench - open / close",
  "/ench minimap - minimap icon on / off",
  "/ench lock - lock / unlock the minimap icon",
  "/ench clearmats - empty the \"Enchant Mats\" list",
  "",
  "|cff9d9d9dData: OneForAll (enchants, recipes, weights), Auctionator (prices), Wowhead WoW Forever guides (picks).|r",
}
local helpFrame
toggleHelp = function()
  if not helpFrame then
    helpFrame = CreateFrame("Frame", "EnchantPricesHelp", frame, "BackdropTemplate")
    helpFrame:SetSize(340, HEIGHT)
    helpFrame:SetPoint("TOPLEFT", frame, "TOPRIGHT", 4, 0)
    helpFrame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16,
      insets = { left = 4, right = 4, top = 4, bottom = 4 } })
    helpFrame:SetBackdropColor(0.05, 0.05, 0.06, 1); helpFrame:SetBackdropBorderColor(0.6, 0.4, 0.8, 1)
    helpFrame:EnableMouse(true)
    local t = helpFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); t:SetPoint("TOPLEFT", 14, -12); t:SetText("Help")
    local close = CreateFrame("Button", nil, helpFrame, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", -2, -2)
    local txt = helpFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    txt:SetPoint("TOPLEFT", 14, -40); txt:SetPoint("RIGHT", -14, 0)
    txt:SetJustifyH("LEFT"); txt:SetJustifyV("TOP"); txt:SetSpacing(2)
    txt:SetText(table.concat(HELP, "\n"))
    helpFrame:SetScript("OnShow", function(self) self:SetHeight(math.max(HEIGHT, (txt:GetStringHeight() or 0) + 60)) end)
    helpFrame:SetWidth(360)
    helpFrame:Hide()
  end
  helpFrame:SetShown(not helpFrame:IsShown())
end

local function toggle()
  if not frame then createFrame() end
  frame:SetShown(not frame:IsShown())
end

-- minimap icon -------------------------------------------------------------------------------------------------------------
local function placeMinimap()
  local angle = math.rad(db.minimapAngle or 120)
  local r = (Minimap:GetWidth() / 2) + 5
  minimapBtn:ClearAllPoints()
  minimapBtn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end
local function createMinimap()
  if minimapBtn or not Minimap then return end
  minimapBtn = CreateFrame("Button", "EnchantPricesMinimapButton", Minimap)
  minimapBtn:SetSize(31, 31); minimapBtn:SetFrameStrata("MEDIUM"); minimapBtn:SetFrameLevel(8)
  minimapBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp"); minimapBtn:RegisterForDrag("LeftButton")
  minimapBtn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local bg = minimapBtn:CreateTexture(nil, "BACKGROUND"); bg:SetSize(20, 20); bg:SetPoint("CENTER")
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  local icon = minimapBtn:CreateTexture(nil, "ARTWORK"); icon:SetSize(18, 18); icon:SetPoint("CENTER")
  icon:SetTexture("Interface\\Icons\\Trade_Engraving"); icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  local border = minimapBtn:CreateTexture(nil, "OVERLAY"); border:SetSize(53, 53); border:SetPoint("TOPLEFT")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  minimapBtn:SetScript("OnClick", function(_, b)
    if b == "RightButton" then db.minimapLocked = not db.minimapLocked; msg("minimap icon " .. (db.minimapLocked and "locked" or "unlocked"))
    else toggle() end
  end)
  minimapBtn:SetScript("OnDragStart", function(self)
    if db.minimapLocked then return end
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local px, py = GetCursorPosition()
      local s = Minimap:GetEffectiveScale()
      db.minimapAngle = math.deg(math.atan2(py / s - my, px / s - mx))
      placeMinimap()
    end)
  end)
  minimapBtn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  minimapBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText("Enchant Prices")
    GameTooltip:AddLine("Left-click: open / close", 1, 1, 1)
    GameTooltip:AddLine("Right-click: " .. (db.minimapLocked and "unlock" or "lock") .. " the icon", 1, 1, 1)
    GameTooltip:Show()
  end)
  minimapBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  placeMinimap()
  minimapBtn:SetShown(db.minimap)
end

-- events / slash -----------------------------------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(self, e, arg)
  if e == "ADDON_LOADED" and arg == ADDON then
    EnchantPricesDB = type(EnchantPricesDB) == "table" and EnchantPricesDB or {}
    db = EnchantPricesDB
    if db.minimap == nil then db.minimap = true end
  elseif e == "PLAYER_LOGIN" then
    -- your own class, and OneForAll's spec when it is one of the list
    if not db.class then
      local _, cls = UnitClass("player"); db.class = cls or "WARRIOR"
      local O = OFA()
      local name = O and O.GearValue and O.GearValue.SpecName and O.GearValue.SpecName()
      for i, s in ipairs(specsOf(db.class)) do if s.name == name then db.spec = i end end
    end
    createMinimap()
    self:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    self:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
  elseif e == "GET_ITEM_INFO_RECEIVED" or e == "PLAYER_EQUIPMENT_CHANGED" then
    if frame and frame:IsShown() and not self.pending then
      self.pending = true
      C_Timer.After(0.5, function() self.pending = nil; refresh() end)
    end
  end
end)

SLASH_ENCHANTPRICES1 = "/ench"
SLASH_ENCHANTPRICES2 = "/enchantprices"
SlashCmdList.ENCHANTPRICES = function(t)
  t = (t or ""):lower():gsub("%s+", "")
  if t == "minimap" then
    db.minimap = not db.minimap; if minimapBtn then minimapBtn:SetShown(db.minimap) end
    msg("minimap icon " .. (db.minimap and "shown" or "hidden"))
  elseif t == "clearmats" then clearShoppingList()
  elseif t == "lock" then
    db.minimapLocked = not db.minimapLocked; msg("minimap icon " .. (db.minimapLocked and "locked" or "unlocked"))
  else toggle() end
end
