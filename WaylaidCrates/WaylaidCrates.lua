-- WaylaidCrates (WoW Forever, interface 16001)
-- Scans the Auction House for Waylaid Crates and for everything that fills them,
-- and shows which crate turns the least gold into Merchant's Favor:
--   cheapest fill bundle / favor      (you already have the crate)
--   (crate price + fill) / favor      (you buy the crate too)
--
-- Fill items you can craft (bars, bolts, cured hides, parts...) are also priced as
-- "materials", learned when you open a profession window.
-- Commands: /crate  (scan | scan all | show | hide | lock | unlock | mine | minimap | favor N Crate Name | reset | debug)

local ADDON_NAME = ...

-- ================= CONFIG =================
local CRATE_PREFIX = "Waylaid Crate: "
local CRATE_SEARCH = "Waylaid Crate"
local QUERY_TIMEOUT = 6     -- seconds to wait for one AH answer
local MAX_ROWS = 16
local ROW_H = 20
local CRAFT_DEPTH = 3       -- how deep crafted materials are followed (bar -> ore ...)

-- Artisan crates are not in the game (yet): set SHOW_ARTISAN = true when they come out
local SHOW_ARTISAN = false
local TIERS = { "All", "Apprentice", "Journeyman", "Expert" }
if SHOW_ARTISAN then TIERS[#TIERS + 1] = "Artisan" end
local TIER_COLOR = { All = "ffffd100", Apprentice = "ffffffff", Journeyman = "ff1eff00", Expert = "ff0070dd", Artisan = "ffa335ee" }
local TIER_LEVEL = { Apprentice = 10, Journeyman = 10, Expert = 20, Artisan = 35 }

-- Favor per crate goes by the crate's quality:
--   White (common):   Apprentice 5,  Journeyman 10, Expert 15
--   Green (uncommon): Apprentice 10, Journeyman 20, Expert 30
-- Artisan (20 / 40) is expected, not confirmed.
local FAVOR = {
  [1] = { Apprentice = 5,  Journeyman = 10, Expert = 15, Artisan = 20 },   -- white
  [2] = { Apprentice = 10, Journeyman = 20, Expert = 30, Artisan = 40 },   -- green
}
local FAVOR_UNSURE = { Artisan = true }
local QUALITY_NAME = { [1] = "|cffffffffWhite|r", [2] = "|cff1eff00Green|r" }
local QUALITY_COLOR = { [1] = "ffffffff", [2] = "ff1eff00" }
-- until the game tells us the real quality: gathered crates = white, crafted = green
local DEFAULT_QUALITY = { G = 1, C = 2 }

-- Crate list: name (after "Waylaid Crate: "), tier, G(athered)/C(rafted), fill options { item, qty }
local CRATES = {}
local function crate(name, tier, kind, opts)
  if tier == "Artisan" and not SHOW_ARTISAN then return end
  CRATES[#CRATES + 1] = { name = name, full = CRATE_PREFIX .. name, tier = tier, kind = kind, lvl = TIER_LEVEL[tier], opts = opts }
end

-- Ore
crate("Apprentice Ore", "Apprentice", "G", { { "Copper Ore", 20 }, { "Tin Ore", 20 } })
crate("Journeyman Ore", "Journeyman", "G", { { "Silver Ore", 10 }, { "Iron Ore", 20 } })
crate("Expert Ore", "Expert", "G", { { "Gold Ore", 10 }, { "Mithril Ore", 20 } })
crate("Artisan Ore", "Artisan", "G", { { "Truesilver Ore", 10 }, { "Thorium Ore", 20 }, { "Dark Iron Ore", 20 } })
-- Herbs
crate("Apprentice Herbs", "Apprentice", "G", { { "Peacebloom", 20 }, { "Silverleaf", 20 }, { "Earthroot", 10 }, { "Mageroyal", 10 }, { "Briarthorn", 10 } })
crate("Journeyman Herbs", "Journeyman", "G", { { "Stranglekelp", 10 }, { "Bruiseweed", 10 }, { "Wild Steelbloom", 10 }, { "Grave Moss", 10 }, { "Kingsblood", 10 } })
crate("Earthly Expert Herbs", "Expert", "G", { { "Liferoot", 20 }, { "Fadeleaf", 10 }, { "Goldthorn", 10 }, { "Khadgar's Whisker", 10 } })
crate("Flowering Expert Herbs", "Expert", "G", { { "Wintersbite", 10 }, { "Firebloom", 10 }, { "Purple Lotus", 20 }, { "Arthas' Tears", 10 } })
crate("Earthly Artisan Herbs", "Artisan", "G", { { "Golden Sansam", 10 }, { "Sungrass", 20 }, { "Blindweed", 10 }, { "Ghost Mushroom", 10 }, { "Gromsblood", 10 } })
crate("Flowering Artisan Herbs", "Artisan", "G", { { "Dreamfoil", 20 }, { "Mountain Silversage", 20 }, { "Plaguebloom", 20 }, { "Icecap", 20 } })
-- Textiles
crate("Apprentice Textiles", "Apprentice", "G", { { "Linen Cloth", 40 }, { "Light Leather", 20 } })
crate("Journeyman Textiles", "Journeyman", "G", { { "Wool Cloth", 20 }, { "Silk Cloth", 40 }, { "Medium Leather", 20 } })
crate("Expert Textiles", "Expert", "G", { { "Mageweave Cloth", 40 }, { "Heavy Leather", 20 } })
crate("Artisan Textiles", "Artisan", "G", { { "Runecloth", 40 }, { "Thick Leather", 20 }, { "Rugged Leather", 20 } })
-- Curiosities
crate("Apprentice Curiosities", "Apprentice", "G", { { "Strange Dust", 20 }, { "Greater Magic Essence", 4 }, { "Small Glimmering Shard", 6 }, { "Large Glimmering Shard", 2 } })
crate("Journeyman Curiosities", "Journeyman", "G", { { "Soul Dust", 20 }, { "Greater Astral Essence", 4 }, { "Small Glowing Shard", 6 }, { "Large Glowing Shard", 2 } })
crate("Expert Curiosities", "Expert", "G", { { "Vision Dust", 20 }, { "Greater Mystic Essence", 4 }, { "Small Radiant Shard", 6 }, { "Large Radiant Shard", 2 } })
crate("Artisan Curiosities", "Artisan", "G", { { "Dream Dust", 20 }, { "Greater Nether Essence", 4 }, { "Small Brilliant Shard", 6 }, { "Large Brilliant Shard", 2 } })
-- Ingots
crate("Apprentice Ingots", "Apprentice", "C", { { "Copper Bar", 20 }, { "Tin Bar", 20 }, { "Bronze Bar", 10 } })
crate("Journeyman Ingots", "Journeyman", "C", { { "Silver Bar", 10 }, { "Iron Bar", 20 } })
crate("Expert Ingots", "Expert", "C", { { "Mithril Bar", 20 }, { "Steel Bar", 15 }, { "Gold Bar", 10 } })
crate("Artisan Ingots", "Artisan", "C", { { "Dark Iron Bar", 2 }, { "Truesilver Bar", 10 }, { "Thorium Bar", 20 } })
-- Parts
crate("Apprentice Parts", "Apprentice", "C", { { "Handful of Copper Bolts", 16 }, { "Copper Tube", 16 }, { "Copper Modulator", 4 } })
crate("Journeyman Parts", "Journeyman", "C", { { "Bronze Tube", 8 }, { "Whirring Bronze Gizmo", 7 }, { "Bronze Framework", 4 }, { "Gold Power Core", 45 } })
crate("Expert Parts", "Expert", "C", { { "Iron Strut", 8 }, { "Mithril Tube", 5 }, { "Unstable Trigger", 12 }, { "Mithril Casing", 5 } })
crate("Artisan Parts", "Artisan", "C", { { "Thorium Widget", 5 }, { "Truesilver Transformer", 5 }, { "Thorium Tube", 2 } })
-- Fabrics
crate("Apprentice Fabrics", "Apprentice", "C", { { "Cured Light Hide", 2 }, { "Bolt of Linen Cloth", 20 } })
crate("Journeyman Fabrics", "Journeyman", "C", { { "Bolt of Woolen Cloth", 6 }, { "Bolt of Silk Cloth", 10 }, { "Cured Medium Hide", 2 } })
crate("Expert Fabrics", "Expert", "C", { { "Bolt of Mageweave", 8 }, { "Cured Heavy Hide", 2 } })
crate("Artisan Fabrics", "Artisan", "C", { { "Bolt of Runecloth", 8 }, { "Cured Thick Hide", 2 } })

local CRATE_BY_FULL = {}
for _, c in ipairs(CRATES) do CRATE_BY_FULL[c.full:lower()] = c end

-- ================= HELPERS =================
local function print_(msg) DEFAULT_CHAT_FRAME:AddMessage(msg) end
local function dbg(msg)
  if WaylaidCratesDB and WaylaidCratesDB.debug then print_("|cff999999WaylaidCrates: " .. tostring(msg) .. "|r") end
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

-- ================= SAVED VARS =================
local function initDB()
  WaylaidCratesDB = WaylaidCratesDB or {}
  local db = WaylaidCratesDB
  db.prices = db.prices or {}          -- [lower name] = { p = copper, t = time, n = name }
  db.recipes = db.recipes or {}        -- [lower product] = { made, reagents = { {id, name, qty} } }
  db.favorOverride = db.favorOverride or {}
  db.quality = db.quality or {}        -- [lower crate name] = 1 (white) / 2 (green), seen in game
  db.tab = db.tab or "All"
  db.sortBy = db.sortBy or "per"
end

-- ================= CRATE QUALITY =================
-- remember the real quality (white / green) of a crate when the game knows it
local function noteQuality(name, idOrLink)
  if not (name and GetItemInfoC) then return end
  local q = select(3, GetItemInfoC(idOrLink or name))
  if q == 1 or q == 2 then WaylaidCratesDB.quality[name:lower()] = q end
end

-- returns quality, known (false = default guess)
local function qualityOf(c)
  local k = c.full:lower()
  if not WaylaidCratesDB.quality[k] then noteQuality(c.full) end
  local q = WaylaidCratesDB.quality[k]
  if q then return q, true end
  return DEFAULT_QUALITY[c.kind] or 1, false
end

-- ================= BAGS =================
local bagCounts = {}

local function countBags()
  wipe(bagCounts)
  local numSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
  if not numSlots then return end
  for bag = 0, 4 do
    for slot = 1, (numSlots(bag) or 0) do
      local link, count
      if C_Container and C_Container.GetContainerItemInfo then
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if info then link, count = info.hyperlink, info.stackCount end
      elseif GetContainerItemInfo then
        local _, c, _, _, _, _, l = GetContainerItemInfo(bag, slot)
        link, count = l, c
      end
      local name = link and link:match("%[(.-)%]")
      if name and name:find("^Waylaid Crate") then
        local k = name:lower()
        bagCounts[k] = (bagCounts[k] or 0) + (count or 1)
        noteQuality(name, link)
      end
    end
  end
end

-- ================= PRICING =================
local function priceOf(name)
  if not name then return nil end
  local e = WaylaidCratesDB.prices[name:lower()]
  return e and e.p
end

-- Vendor-sold reagents (salt, flux, thread...) are rarely on the AH:
-- estimate the vendor price as 4 x what the vendor pays you.
local function vendorEstimate(id, name)
  if not GetItemInfoC then return nil end
  local sell = select(11, GetItemInfoC(id or name))
  if sell and sell > 0 then return sell * 4 end
end

-- Cheapest price of ONE unit: AH price or crafting it from learned materials.
-- returns price, how ("ah" | "craft" | "vendor"), estimated (vendor estimate somewhere in the chain)
local function unitCost(name, id, depth, visiting)
  if not name then name = itemNameByID(id) end
  if not name then return nil end
  local k = name:lower()
  local ah = priceOf(name)

  local craft, craftEst
  local r = WaylaidCratesDB.recipes[k]
  if r and r.reagents and #r.reagents > 0 and depth < CRAFT_DEPTH and not visiting[k] then
    visiting[k] = true
    local sum, missing = 0, false
    for _, rg in ipairs(r.reagents) do
      rg.name = rg.name or itemNameByID(rg.id)
      local p, _, est = unitCost(rg.name, rg.id, depth + 1, visiting)
      if p then
        sum = sum + p * rg.qty
        if est then craftEst = true end
      else
        missing = true
      end
    end
    visiting[k] = nil
    if not missing then craft = sum / math.max(r.made or 1, 1) end
  end

  if ah and craft then
    if craft < ah then return craft, "craft", craftEst end
    return ah, "ah", false
  elseif ah then return ah, "ah", false
  elseif craft then return craft, "craft", craftEst end

  -- only materials (not the fill items themselves) fall back to a vendor estimate
  if depth > 0 then
    local v = vendorEstimate(id, name)
    if v then return v, "vendor", true end
  end
  return nil
end

local function favorOf(c, q)
  local o = WaylaidCratesDB.favorOverride[c.name:lower()]
  if o then return o, false end
  return FAVOR[q][c.tier], FAVOR_UNSURE[c.tier] or false
end

local function computeRow(c)
  local row = { c = c, opts = {} }
  row.quality, row.qualityKnown = qualityOf(c)
  row.favor, row.favorUnsure = favorOf(c, row.quality)
  row.have = bagCounts[c.full:lower()] or 0
  row.crateP = priceOf(c.full)

  for _, o in ipairs(c.opts) do
    local p, how, est = unitCost(o[1], nil, 0, {})
    local opt = { name = o[1], qty = o[2], unit = p, cost = p and p * o[2], how = how, est = est }
    row.opts[#row.opts + 1] = opt
    if opt.cost and (not row.best or opt.cost < row.best.cost) then row.best = opt end
  end

  if row.best and row.favor and row.favor > 0 then
    row.fill = row.best.cost
    row.per = row.fill / row.favor
    if row.crateP then row.withc = (row.crateP + row.fill) / row.favor end
  end
  return row
end

local function sortRows(list)
  local by, rev = WaylaidCratesDB.sortBy or "per", WaylaidCratesDB.sortDesc
  local function num(a, b, key)
    local x, y = a[key], b[key]
    if x and y then
      if x ~= y then if rev then return x > y else return x < y end end
    elseif x then return true
    elseif y then return false end
    return nil
  end
  table.sort(list, function(a, b)
    local r = num(a, b, by)
    if r ~= nil then return r end
    if by ~= "per" then
      local x, y = a.per, b.per
      if x and y and x ~= y then return x < y end
      if x and not y then return true end
      if y and not x then return false end
    end
    return a.c.name < b.c.name
  end)
end

local function buildRows()
  local byTier = {}
  for _, t in ipairs(TIERS) do byTier[t] = {} end
  local mine = WaylaidCratesDB.onlyMine
  for _, c in ipairs(CRATES) do
    local row = computeRow(c)
    if not mine or row.have > 0 then
      table.insert(byTier[c.tier], row)
      table.insert(byTier.All, row)
    end
  end
  for _, list in pairs(byTier) do sortRows(list) end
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
local scanTier         -- tier being scanned ("All" = everything)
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

-- queue every fill item of the scanned tier + the materials of learned recipes
local function queueItems()
  local seen = {}
  local function push(name, id, depth)
    name = name or itemNameByID(id)
    if not name then requestItem(id) return end
    local k = name:lower()
    if seen[k] then return end
    seen[k] = true
    queue[#queue + 1] = { kind = "item", text = name }
    local r = WaylaidCratesDB.recipes[k]
    if r and r.reagents and depth < CRAFT_DEPTH then
      for _, rg in ipairs(r.reagents) do push(rg.name, rg.id, depth + 1) end
    end
  end
  for _, c in ipairs(CRATES) do
    if scanTier == "All" or c.tier == scanTier then
      for _, o in ipairs(c.opts) do push(o[1], nil, 0) end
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
  if not aborted and not partial then WaylaidCratesDB.lastScan = time() end
  if rebuild then rebuild() end
  if partial and not aborted then
    print_("|cff00ff00WaylaidCrates:|r prices updated for " .. partial .. ".")
    return
  end
  if aborted then
    print_("|cffffff00WaylaidCrates: scan stopped (Auction House closed).|r")
  else
    local n = 0
    for _, c in ipairs(CRATES) do if priceOf(c.full) then n = n + 1 end end
    print_("|cff00ff00WaylaidCrates:|r scan done – " .. n .. " kinds of crates on the AH.")
  end
end

-- out = list of { id, name, price (per unit), qty } or nil on timeout
local function finishQuery(q, out)
  if q.done then return end
  q.done = true
  scanDone = scanDone + 1

  if q.kind == "crates" then
    if out then
      local found = {}
      for _, o in ipairs(out) do
        if o.name and o.name:find("^Waylaid Crate") and o.price and o.price > 0 then
          local k = o.name:lower()
          if not found[k] then found[k] = { p = o.price, n = o.name, id = o.id, a = 0 } end
          if o.price < found[k].p then found[k].p, found[k].id = o.price, o.id end
          found[k].a = found[k].a + (o.qty or 1)
          noteQuality(o.name, o.id)
          if not CRATE_BY_FULL[k] then dbg("unknown crate on the AH: " .. o.name) end
        end
      end
      for k, e in pairs(found) do recordHistory(e.n, e.id, e.p, e.a) end
      for _, c in ipairs(CRATES) do
        local k = c.full:lower()
        if not found[k] then recordHistory(c.full, nil, nil, 0) end
        if found[k] then
          WaylaidCratesDB.prices[k] = { p = found[k].p, t = time(), n = c.full }
        else
          WaylaidCratesDB.prices[k] = nil -- not listed right now
        end
      end
    else
      print_("|cffff0000WaylaidCrates: no answer for the crate search – keeping the old crate prices.|r")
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
        WaylaidCratesDB.prices[want] = { p = best, t = time(), n = q.text }
      else
        WaylaidCratesDB.prices[want] = nil -- not listed right now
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

local function startScan(tier)
  if not ahOpen then
    print_("|cffffff00WaylaidCrates: open the Auction House first.|r")
    return
  end
  if not backend then
    print_("|cffff0000WaylaidCrates: this client has no known Auction House API.|r")
    return
  end
  if scanning then
    print_("|cffffff00WaylaidCrates: already scanning.|r")
    return
  end
  scanTier = tier or WaylaidCratesDB.tab or "All"
  scanning = true
  wipe(queue)
  scanDone, scanTotal = 0, 1
  queue[1] = { kind = "crates", text = CRATE_SEARCH }
  dbg("scan start (" .. scanTier .. "), backend " .. backend)
  nextQuery()
end

-- scan only the given item names (drop box)
local function startItemScan(names, label)
  if not ahOpen then
    print_("|cffffff00WaylaidCrates: open the Auction House first.|r")
    return
  end
  if not backend then
    print_("|cffff0000WaylaidCrates: this client has no known Auction House API.|r")
    return
  end
  if scanning then
    print_("|cffffff00WaylaidCrates: already scanning.|r")
    return
  end
  scanning = true
  partialLabel = label or "the box"
  scanTier = "box"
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
  if q.kind == "crates" and C_AuctionHouse.HasFullBrowseResults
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
  local maxPages = (q.kind == "crates") and 10 or 3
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
-- Every recipe in the open profession window is saved (product -> materials),
-- so bars, bolts, cured hides and parts can be priced as "craft it yourself".
local function learnModern()
  if not (C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetRecipeSchematic) then return false end
  local ok, ids = pcall(C_TradeSkillUI.GetAllRecipeIDs)
  if not ok or type(ids) ~= "table" then return false end
  local learned = 0
  for _, rid in ipairs(ids) do
    local ok2, info = pcall(C_TradeSkillUI.GetRecipeInfo, rid)
    if ok2 and info and info.name and info.learned ~= false then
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
          WaylaidCratesDB.recipes[info.name:lower()] = { made = sch.quantityMin or 1, reagents = rg }
          learned = learned + 1
        end
      end
    end
  end
  dbg("learned " .. learned .. " recipes (modern)")
  return true
end

local function learnLegacy()
  if not (GetNumTradeSkills and GetTradeSkillInfo and GetTradeSkillReagentInfo) then return end
  local learned = 0
  for i = 1, GetNumTradeSkills() do
    local name, kind = GetTradeSkillInfo(i)
    if name and kind ~= "header" then
      local rg = {}
      for j = 1, GetTradeSkillNumReagents(i) do
        local rn, _, cnt = GetTradeSkillReagentInfo(i, j)
        local link = GetTradeSkillReagentItemLink and GetTradeSkillReagentItemLink(i, j)
        local id = link and tonumber(link:match("item:(%d+)"))
        if rn or id then rg[#rg + 1] = { id = id, name = rn, qty = cnt or 1 } end
      end
      local made = GetTradeSkillNumMade and GetTradeSkillNumMade(i) or 1
      -- the product's real name ("Smelt Copper" -> "Copper Bar")
      local plink = GetTradeSkillItemLink and GetTradeSkillItemLink(i)
      local product = (plink and plink:match("%[(.-)%]")) or name
      if #rg > 0 then
        WaylaidCratesDB.recipes[product:lower()] = { made = made or 1, reagents = rg }
        learned = learned + 1
      end
    end
  end
  dbg("learned " .. learned .. " recipes (legacy)")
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
local frame, tabs, rows, listFrame, emptyText, statusLeft, statusRight, scanBtn, lockBtn, mineBtn = nil, {}, {}, nil, nil, nil, nil, nil, nil, nil
local offset = 0
local currentRows = {}
local cachedByTier
local cheapestRow
local sortButtons = {}

local COLS = {
  { key = "name",  title = "Crate",          w = 160, justify = "LEFT" },
  { key = "kind",  title = "Type",           w = 40,  justify = "LEFT" },
  { key = "lvl",   title = "Lvl",            w = 24,  justify = "RIGHT" },
  { key = "favor", title = "Favor",          w = 40,  justify = "RIGHT" },
  { key = "have",  title = "Have",           w = 34,  justify = "RIGHT" },
  { key = "fill",  title = "Cheapest fill",  w = 176, justify = "LEFT", pad = 10 },
  { key = "cost",  title = "Fill cost",      w = 92,  justify = "RIGHT" },
  { key = "crate", title = "Crate (AH)",     w = 88,  justify = "RIGHT" },
  { key = "per",   title = "Per favor",      w = 80,  justify = "RIGHT" },
  { key = "withc", title = "+crate / favor", w = 92,  justify = "RIGHT" },
}
local FRAME_W = 12 * 2 + 8
for _, c in ipairs(COLS) do FRAME_W = FRAME_W + c.w + 4 + (c.pad or 0) end

local function tooLow(c)
  local lvl = UnitLevel and UnitLevel("player")
  return lvl and lvl > 0 and lvl < c.lvl
end

local function showTooltip(owner, row)
  local c = row.c
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:SetText(c.full, 1, 0.82, 0)
  GameTooltip:AddDoubleLine("Tier", "|c" .. TIER_COLOR[c.tier] .. c.tier .. "|r", 1, 1, 1)
  GameTooltip:AddDoubleLine("Type", c.kind == "C" and "Crafted goods" or "Gathered goods", 1, 1, 1, 1, 1, 1)
  GameTooltip:AddDoubleLine("Level", (tooLow(c) and "|cffff4040" or "") .. c.lvl, 1, 1, 1, 1, 1, 1)
  GameTooltip:AddDoubleLine("Quality", QUALITY_NAME[row.quality] .. (row.qualityKnown and "" or " |cff808080(guess)|r"), 1, 1, 1, 1, 1, 1)
  GameTooltip:AddDoubleLine("Merchant's Favor", tostring(row.favor or "?") .. (row.favorUnsure and " |cff808080(expected)|r" or ""), 1, 1, 1, 1, 1, 1)
  GameTooltip:AddDoubleLine("In your bags", tostring(row.have), 1, 1, 1, 1, 1, 1)
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine("Fill with any ONE of:", 1, 1, 1)
  for _, o in ipairs(row.opts) do
    local best = (o == row.best)
    local txt = o.cost and money(o.cost) or money(nil)
    if o.how == "craft" then txt = txt .. " |cff00ccff(craft)|r" end
    if o.est then txt = txt .. " |cff808080~|r" end
    local label = (best and "|cff00ff00» " or "   ") .. o.qty .. " x " .. o.name .. (best and "|r" or "")
    GameTooltip:AddDoubleLine(label, txt, 0.85, 0.85, 0.85, 1, 1, 1)
    if o.unit and o.qty > 1 then
      GameTooltip:AddDoubleLine("      each", money(o.unit), 0.5, 0.5, 0.5, 0.6, 0.6, 0.6)
    end
  end
  GameTooltip:AddLine(" ")
  GameTooltip:AddDoubleLine("Fill cost", money(row.fill), 1, 1, 1, 1, 1, 1)
  GameTooltip:AddDoubleLine("Crate on the AH", row.crateP and money(row.crateP) or "|cff808080not listed|r", 1, 1, 1, 1, 1, 1)
  GameTooltip:AddDoubleLine("Per favor (you have the crate)", money(row.per), 1, 1, 1, 0, 1, 0)
  GameTooltip:AddDoubleLine("Per favor (buy the crate too)", row.withc and money(row.withc) or "|cff808080–|r", 1, 1, 1, 1, 1, 1)
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine("Left click: search the cheapest fill item on the AH", 0.5, 0.8, 1)
  GameTooltip:AddLine("Right click: search the crate on the AH", 0.5, 0.8, 1)
  GameTooltip:Show()
end

-- Put a name into the Auction House search box and search for it
local function searchAH(text)
  if not text then return end
  -- the price graph (MarketHistory) follows the item you look at
  if MarketHistory and MarketHistory.Select then pcall(MarketHistory.Select, text) end
  if not ahOpen then
    print_("|cffffff00WaylaidCrates: open the Auction House first.|r")
    return
  end
  if scanning then
    print_("|cffffff00WaylaidCrates: wait until the scan is done.|r")
    return
  end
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
  print_("|cffff0000WaylaidCrates: couldn't find the Auction House search box.|r")
end

local function getRow(i)
  if rows[i] then return rows[i] end
  local r = CreateFrame("Button", nil, listFrame)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r:SetScript("OnClick", function(self, button)
    local row = self.data
    if not row then return end
    local fillName = row.best and row.best.name or (row.opts[1] and row.opts[1].name)
    if IsShiftKeyDown() and ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() then
      ChatEdit_GetActiveWindow():Insert(button == "RightButton" and row.c.full or (fillName or row.c.full))
      return
    end
    if button == "RightButton" then searchAH(row.c.full) else searchAH(fillName) end
  end)
  r:SetSize(FRAME_W - 24, ROW_H)
  r:SetPoint("TOPLEFT", listFrame, "TOPLEFT", 0, -(i - 1) * ROW_H)
  r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
  r.bg = r:CreateTexture(nil, "BACKGROUND")
  r.bg:SetAllPoints()
  r.cells = {}
  local x = 4
  for _, c in ipairs(COLS) do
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
      local c = row.c
      r.data = row
      local cheapest = (row == cheapestRow)
      local low = tooLow(c)
      local nameCol = low and "ff808080" or TIER_COLOR[c.tier]
      r.cells.name:SetText((cheapest and "|cff00ff00» |r" or "") .. "|c" .. nameCol .. c.name .. "|r")
      r.cells.kind:SetText(c.kind == "C" and "Craft" or "Gath")
      r.cells.lvl:SetText((low and "|cffff4040" or "") .. c.lvl .. (low and "|r" or ""))
      r.cells.favor:SetText("|c" .. QUALITY_COLOR[row.quality] .. tostring(row.favor or "?") .. "|r"
        .. ((row.favorUnsure or not row.qualityKnown) and "|cff808080?|r" or ""))
      r.cells.have:SetText(row.have > 0 and ("|cff00ff00" .. row.have .. "|r") or "|cff808080–|r")
      if row.best then
        local t = row.best.qty .. " " .. row.best.name
        if row.best.how == "craft" then t = t .. " |cff00ccff(craft)|r" end
        r.cells.fill:SetText(t)
      else
        r.cells.fill:SetText("|cff808080no prices – scan|r")
      end
      r.cells.cost:SetText(money(row.fill) .. ((row.best and row.best.est) and "|cff808080~|r" or ""))
      r.cells.crate:SetText(row.crateP and money(row.crateP) or "|cff808080–|r")
      r.cells.per:SetText(row.per and ("|cff00ff00" .. money(row.per) .. "|r") or money(nil))
      r.cells.withc:SetText(row.withc and money(row.withc) or "|cff808080–|r")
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
    statusRight:SetText(string.format("|cffffff00Scanning %s %d / %d ...|r", scanTier or "", scanDone, math.max(scanTotal, scanDone)))
  else
    statusRight:SetText("Last scan: " .. ago(WaylaidCratesDB.lastScan))
  end
  if scanBtn then
    if ahOpen and not scanning then scanBtn:Enable() else scanBtn:Disable() end
  end
  if dropScanBtn then
    if ahOpen and not scanning then dropScanBtn:Enable() else dropScanBtn:Disable() end
  end
end

local function selectTab(tier)
  WaylaidCratesDB.tab = tier
  offset = 0
  rebuild()
end

function rebuild()
  if not frame then return end
  countBags()
  cachedByTier = buildRows()
  for _, tier in ipairs(TIERS) do
    local b = tabs[tier]
    b:SetText("|c" .. TIER_COLOR[tier] .. tier .. "|r (" .. #cachedByTier[tier] .. ")")
    if tier == WaylaidCratesDB.tab then b:LockHighlight() else b:UnlockHighlight() end
  end
  currentRows = cachedByTier[WaylaidCratesDB.tab] or {}
  cheapestRow = nil
  for _, row in ipairs(currentRows) do
    if row.per and not tooLow(row.c) and (not cheapestRow or row.per < cheapestRow.per) then cheapestRow = row end
  end
  for key, b in pairs(sortButtons) do
    local active = (WaylaidCratesDB.sortBy or "per") == key
    b:SetText(b.label .. (active and (WaylaidCratesDB.sortDesc and " v" or " ^") or ""))
    if active then b:LockHighlight() else b:UnlockHighlight() end
  end
  if mineBtn then
    mineBtn:SetText(WaylaidCratesDB.onlyMine and "|cff00ff00Mine|r" or "Mine")
    if WaylaidCratesDB.onlyMine then mineBtn:LockHighlight() else mineBtn:UnlockHighlight() end
  end
  if cheapestRow then
    statusLeft:SetText("Cheapest favor: |cff00ff00" .. cheapestRow.c.name .. "|r with " .. cheapestRow.best.qty .. " " .. cheapestRow.best.name
      .. "  =  " .. money(cheapestRow.per) .. " / favor")
  else
    statusLeft:SetText("")
  end
  renderList()
  if renderDrop then renderDrop() end
  updateStatus()
end

local function updateLockButton()
  if lockBtn then lockBtn:SetText(WaylaidCratesDB.locked and "Unlock" or "Lock") end
end

local function createUI()
  if frame then return end
  frame = CreateFrame("Frame", "WaylaidCratesFrame", UIParent, "BackdropTemplate")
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
  frame:SetScript("OnDragStart", function(self) if not WaylaidCratesDB.locked then self:StartMoving() end end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    WaylaidCratesDB.pos = { p, rp, x, y }
  end)
  frame:SetScript("OnShow", function()
    -- only one of the two windows (Writs / Crates) open at a time
    local other = _G["WritPriceFrame"]
    if other and other:IsShown() then other:Hide() end
    rebuild()
  end)
  if UISpecialFrames then table.insert(UISpecialFrames, "WaylaidCratesFrame") end -- Esc closes

  local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 12, -10)
  title:SetText("Waylaid Crates – cheapest Merchant's Favor")

  local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
  close:SetSize(22, 22)
  close:SetPoint("TOPRIGHT", -2, -2)
  close:SetScript("OnClick", function() frame:Hide() end)

  lockBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  lockBtn:SetSize(56, 18)
  lockBtn:SetPoint("RIGHT", close, "LEFT", -2, 0)
  lockBtn:SetScript("OnClick", function()
    WaylaidCratesDB.locked = not WaylaidCratesDB.locked
    updateLockButton()
  end)
  updateLockButton()

  scanBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  scanBtn:SetSize(70, 18)
  scanBtn:SetPoint("RIGHT", lockBtn, "LEFT", -4, 0)
  scanBtn:SetText("Scan AH")
  scanBtn:SetScript("OnClick", function() startScan() end)
  scanBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText("Scan AH")
    GameTooltip:AddLine("Scans the crates + the fill items of the open tab.", 1, 1, 1)
    GameTooltip:AddLine("All tab = every crate (takes longer).", 1, 1, 1)
    GameTooltip:Show()
  end)
  scanBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- "?" help button
  local helpBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  helpBtn:SetSize(22, 18)
  helpBtn:SetPoint("RIGHT", scanBtn, "LEFT", -4, 0)
  helpBtn:SetText("?")
  local HELP = {
    "#Getting started",
    "1. (Optional) open your profession windows once (smelting, tailoring, leatherworking, engineering). Then bars, bolts, cured hides and parts are also priced as \"craft it yourself\".",
    "2. Open the Auction House, pick a tab and press Scan AH (or right click the Crates button or the minimap icon). The All tab scans every crate and takes longer.",
    "   Or run Auctionator's Full Scan: the crate and material prices are taken from it too (/crate ator = on / off).",
    "#The list",
    "Cheapest fill = the cheapest of the crate's fill options.",
    "Per favor = fill cost / Merchant's Favor (you already have the crate).",
    "+crate / favor = (crate price on the AH + fill) / favor.",
    "|cff00ff00Green row (»)|r = cheapest favor you can use at your level.   Grey name / red level = your character is too low.",
    "Favor by crate quality: |cffffffffWhite|r 5 / 10 / 15, |cff1eff00Green|r 10 / 20 / 30 (Apprentice / Journeyman / Expert). The favor number has the crate's quality colour; a grey ? = quality not seen in game yet (guess).",
    "(craft) = making it from materials is cheaper.   ~ = vendor price estimate.",
    "Have = crates in your bags.   Mine = show only those.",
    "Sort: Per favor, +Crate or Favor. Click again to reverse. Hover a row for every fill option.",
    "Left click a row: search the cheapest fill item on the AH.  Right click: search the crate.  Shift + click: name into chat.",
    "#Drop box (under the window)",
    "Drag a crate from your bags onto the slot (left click on the slot: the next crate from your bags, right click: clear).",
    "It shows every fill option with its AH price (the cheapest in green) and, when crafting is cheaper, the materials. Click a line to search it on the AH. Missing or old prices are scanned when you drop it while the AH is open; Scan prices scans only these items.",
    "Sell or keep: compares filling your crate with selling it (1c under the cheapest listing, 5 % AH cut + deposit counted) and buying another crate, per favor. |cff00ff00SELL IT|r is suggested only from 10 silver saved. Click the line to search the suggested crate.",
    "#Turn in",
    "Alliance: Marcy Baker, Horde: Dokimi (supply camps). First crate per character: Shipping Label quest, +50 favor.",
    "Then You're Hired! (one-time): 3 more crates = +25 favor, 3000 reputation and a Sealed Journeyman Writ.",
    "Wool / Silk / Mageweave Cloth, Runecloth and Gold Power Cores give the right crate tier since 8 December 2026 (before, a lower one).",
    "#Buttons and icons",
    "Crates button beside the AH: left click open / close this window, right click scan.",
    "Graph button (MarketHistory addon): price curve of the item you click in the list or drop box.",
    "Minimap icon: left click show / hide, right click scan, drag to move.",
    "#Commands",
    "/crate – show / hide the window",
    "/crate scan [all | apprentice | journeyman | expert] – scan the AH",
    "/crate mine – only crates in your bags on / off",
    "/crate favor 30 Expert Ingots – fix a crate's favor value   (/crate favor reset Expert Ingots – default)",
    "/crate ah 2|8|24 – auction length used by sell or keep (deposit)",
    "/crate minprofit 10 – smallest saving (silver) that suggests a swap",
    "/crate lock | unlock – lock the window      /crate minimap | minimaplock – hide / lock the icon",
    "/crate auto – open the window together with the AH on / off",
    "/crate ator – take prices from Auctionator's Full Scan on / off (default on)",
    "/crate reset – clear prices      /crate debug – debug messages",
  }
  local function showHelp(self)
    toggleHelp("WaylaidCrates – help", HELP, frame)
  end
  helpBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:SetText("Help")
    GameTooltip:AddLine("Click: how the list, drop box and sell or keep work", 1, 1, 1)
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
    b:SetSize(tier == "All" and 70 or 112, 22)
    if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 12, -30) end
    b:SetScript("OnClick", function() selectTab(tier) end)
    tabs[tier] = b
    prev = b
  end

  -- sort buttons (click again = reverse order)
  local sorts = { { "favor", "Favor" }, { "withc", "+Crate" }, { "per", "Per favor" } }
  local nextTo
  for _, s in ipairs(sorts) do
    local key, label = s[1], s[2]
    local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    b:SetSize(key == "per" and 78 or 62, 22)
    if nextTo then b:SetPoint("RIGHT", nextTo, "LEFT", -4, 0) else b:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -12, -30) end
    b.label = label
    b:SetScript("OnClick", function()
      if (WaylaidCratesDB.sortBy or "per") == key then
        WaylaidCratesDB.sortDesc = not WaylaidCratesDB.sortDesc
      else
        WaylaidCratesDB.sortBy, WaylaidCratesDB.sortDesc = key, nil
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

  mineBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  mineBtn:SetSize(52, 22)
  mineBtn:SetPoint("RIGHT", sortLabel, "LEFT", -8, 0)
  mineBtn:SetScript("OnClick", function()
    WaylaidCratesDB.onlyMine = not WaylaidCratesDB.onlyMine
    offset = 0
    rebuild()
  end)
  mineBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Show only the crates in your bags")
    GameTooltip:Show()
  end)
  mineBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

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
  emptyText:SetText("No crates to show (Mine filter on and no crates in your bags?)")

  statusLeft = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  statusLeft:SetPoint("BOTTOMLEFT", 14, 22)
  statusRight = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  statusRight:SetPoint("BOTTOMRIGHT", -14, 22)
  local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("BOTTOMLEFT", 14, 9)
  hint:SetText("Per favor = cheapest fill / favor.  +crate = also buying the crate.  (craft) = cheaper to make.  Click: AH search (L = fill item, R = crate).")

  if WaylaidCratesDB.pos then
    local p = WaylaidCratesDB.pos
    frame:ClearAllPoints()
    frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  end
  createDropPanel()
  frame:Hide()
  C_Timer.NewTicker(30, function() if frame:IsShown() and not scanning then updateStatus() end end)
end

local DROP = {
  db = function() return WaylaidCratesDB end,
  accept = function(name) return CRATE_BY_FULL[name:lower()] ~= nil end,
  empty = "Drop a Waylaid Crate here",
  wrong = "|cffffff00WaylaidCrates: that is not a Waylaid Crate this addon knows.|r",
  none = "|cffffff00WaylaidCrates: no Waylaid Crates in your bags.|r",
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
  local c = CRATE_BY_FULL[d.name:lower()]
  if not c then return nil end
  local row = computeRow(c)
  local lines, names, seen = {}, {}, {}
  local function addName(n, id, depth)
    n = n or itemNameByID(id)
    if not n or seen[n:lower()] then return end
    seen[n:lower()] = true
    names[#names + 1] = n
    local r = WaylaidCratesDB.recipes[n:lower()]
    if r and r.reagents and depth < CRAFT_DEPTH then
      for _, rg in ipairs(r.reagents) do addName(rg.name, rg.id, depth + 1) end
    end
  end
  for _, o in ipairs(row.opts) do
    addName(o.name, nil, 0)
    lines[#lines + 1] = { left = o.qty .. " x " .. o.name .. (o.how == "craft" and " |cff00ccff(craft)|r" or ""),
      right = money(o.cost) .. (o.est and "|cff808080~|r" or ""), search = o.name, best = (o == row.best) }
  end
  -- the materials of the cheapest option, when crafting it is cheaper
  local b = row.best
  local r = b and b.how == "craft" and WaylaidCratesDB.recipes[b.name:lower()]
  if r and r.reagents then
    local crafts = math.ceil(b.qty / math.max(r.made or 1, 1))
    for _, rg in ipairs(r.reagents) do
      rg.name = rg.name or itemNameByID(rg.id)
      local p = unitCost(rg.name, rg.id, 1, {})
      local n = rg.qty * crafts
      lines[#lines + 1] = { left = "   › " .. n .. " x " .. (rg.name or "?"), right = p and money(p * n) or money(nil), search = rg.name }
    end
  end
  local sub = "|c" .. TIER_COLOR[c.tier] .. c.tier .. "|r  ·  level " .. c.lvl .. "  ·  |c" .. QUALITY_COLOR[row.quality]
    .. (row.favor or "?") .. " Merchant's Favor|r" .. (row.qualityKnown and "" or " |cff808080(?)|r")
    .. "  ·  in bags: " .. row.have
  local info
  if b then
    info = "Cheapest fill: |cff00ff00" .. b.qty .. " " .. b.name .. "|r  " .. money(row.fill) .. "   =  |cff00ff00" .. money(row.per) .. "|r / favor"
  else
    info = "|cff808080No AH prices yet – open the AH (prices are scanned when you drop it).|r"
  end
  -- sell this crate and buy another crate from the AH?
  local verdict, vsearch
  if not row.per then
    verdict = "|cff808080Sell or keep: no fill price yet for this crate.|r"
  elseif not row.crateP then
    verdict = "|cffffff00KEEP IT|r – |cff808080this crate isn't on the AH now, so there's no sale price to compare.|r"
  else
    local net, sale, cut, dep = sellNet(row.crateP, vendorSellOf(d))
    local best, bestRow
    for _, c2 in ipairs(CRATES) do
      if c2 ~= c and not tooLow(c2) then
        local r2 = computeRow(c2)
        if r2.withc and r2.favor and r2.favor > 0 then
          -- the same favor through your own crate would cost keep-per-favor x favor
          local gain = row.per * r2.favor - (r2.crateP + r2.fill - net)
          if not best or gain > best then best, bestRow = gain, r2 end
        end
      end
    end
    if best and best >= minProfit() then
      verdict = "|cff00ff00SELL IT|r and buy |cffffd100" .. bestRow.c.name .. "|r (" .. money(bestRow.crateP) .. " + fill " .. money(bestRow.fill)
        .. ", " .. bestRow.favor .. " favor):  saves |cff00ff00" .. money(best) .. "|r  " .. feeText(sale, cut, dep)
      vsearch = bestRow.c.full
    elseif best then
      verdict = "|cffffff00KEEP IT|r and fill it – best swap (" .. bestRow.c.name .. ") " .. (best > 0 and ("saves only " .. money(best)) or ("costs " .. money(-best) .. " more"))
        .. "  " .. feeText(sale, cut, dep)
      vsearch = bestRow.c.full
    else
      verdict = "|cffffff00KEEP IT|r and fill it – no other crate with prices on the AH.  " .. feeText(sale, cut, dep)
    end
  end
  return { title = "|c" .. QUALITY_COLOR[row.quality] .. c.full .. "|r", sub = sub, info = info, lines = lines, scanNames = names,
    verdict = verdict, verdictSearch = vsearch }
end

-- ================= DROP BOX =================
-- Drag a Waylaid Crate from your bags onto the slot under the window: it shows what the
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
    GameTooltip:AddLine("Crates are compared per favor (cost of the same favor).", 0.6, 0.6, 0.6)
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
  local angle = math.rad(WaylaidCratesDB.minimapAngle or 200)
  local r = (Minimap:GetWidth() / 2) + 5
  minimapBtn:ClearAllPoints()
  minimapBtn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function toggleFrame()
  if frame:IsShown() then frame:Hide() else frame:Show() end
end

local function createMinimapButton()
  if minimapBtn or not Minimap then return end
  minimapBtn = CreateFrame("Button", "WaylaidCratesMinimapButton", Minimap)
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
  icon:SetTexture("Interface\\Icons\\INV_Crate_02")
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  local border = minimapBtn:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetPoint("TOPLEFT")

  minimapBtn:SetScript("OnClick", function(_, button)
    if button == "RightButton" then startScan() else toggleFrame() end
  end)
  minimapBtn:SetScript("OnDragStart", function(self)
    if WaylaidCratesDB.minimapLocked then return end
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local s = Minimap:GetEffectiveScale()
      WaylaidCratesDB.minimapAngle = math.deg(math.atan2(cy / s - my, cx / s - mx))
      positionMinimapButton()
    end)
  end)
  minimapBtn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  minimapBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("WaylaidCrates")
    GameTooltip:AddLine("Left click: show / hide", 1, 1, 1)
    GameTooltip:AddLine("Right click: scan the AH (AH must be open)", 1, 1, 1)
    GameTooltip:AddLine(WaylaidCratesDB.minimapLocked and "Icon locked (/crate minimaplock)" or "Drag: move icon", 1, 1, 1)
    GameTooltip:Show()
  end)
  minimapBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  positionMinimapButton()
  if WaylaidCratesDB.minimapHidden then minimapBtn:Hide() end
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
    ahBtn:SetPoint("TOPLEFT", ahf, "TOPRIGHT", 4, -90)
  else
    ahBtn:SetPoint("TOP", UIParent, "TOP", 0, -120 + -90)
  end
end

local function createAHButton()
  if ahBtn then return end
  ahBtn = CreateFrame("Button", "WaylaidCratesAHButton", UIParent, "BackdropTemplate")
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
  icon:SetTexture("Interface\\Icons\\INV_Crate_02")
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  ahBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  local label = ahBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  label:SetPoint("TOP", ahBtn, "BOTTOM", 0, -1)
  label:SetText("Crates")
  ahBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  ahBtn:SetScript("OnClick", function(_, button)
    if button == "RightButton" then startScan() return end
    if frame:IsShown() then frame:Hide() else openDocked() end
  end)
  ahBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("WaylaidCrates")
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

-- items WaylaidCrates needs a price for: the crates, their fill items and the materials of known recipes
local function atorWanted()
  local want = {}
  for _, c in ipairs(CRATES) do
    want[c.full:lower()] = c.full
    for _, o in ipairs(c.opts) do want[o[1]:lower()] = o[1] end
  end
  for k, r in pairs(WaylaidCratesDB.recipes) do
    want[k] = want[k] or (WaylaidCratesDB.prices[k] and WaylaidCratesDB.prices[k].n) or k
    for _, rg in ipairs(r.reagents or {}) do
      rg.name = rg.name or itemNameByID(rg.id)
      if rg.name then want[rg.name:lower()] = rg.name end
    end
  end
  return want
end
local function atorExtra(name) return false end
local function atorAfter(seen)
  for _, s in pairs(seen) do
    if s.n:find("^Waylaid Crate") then noteQuality(s.n, s.id) end
  end
end

-- ================= AUCTIONATOR FULL SCAN =================
-- When Auctionator processes a scan (its Full Scan, or its other AH scans) the prices of the
-- items this addon needs are taken from it too, so you don't have to scan twice.
-- A big scan (300+ items) counts as a full AH: items not in it are then marked "not listed".
-- /crate ator = on / off.
local atorHooked = false

local function atorName(id)
  local n = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
  if not n and GetItemInfoC then n = GetItemInfoC(id) end
  return n
end

local function fromAuctionator(itemIndexes, tries)
  local db = WaylaidCratesDB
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
    print_("|cff00ff00WaylaidCrates:|r prices from Auctionator's scan – " .. n .. " items" ..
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
reg("BAG_UPDATE")
reg("PLAYER_LEVEL_UP")

local refreshPending = false
local function refreshSoon()
  if frame and frame:IsShown() and not refreshPending then
    refreshPending = true
    C_Timer.After(1, function() refreshPending = false; rebuild() end)
  end
end

f:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    initDB()
    createUI()
    createMinimapButton()
    C_Timer.After(2, function() pcall(hookAuctionator) end)
    print_("|cff00ff00WaylaidCrates loaded|r – /crate for commands")
    return
  end
  if not WaylaidCratesDB then return end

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
    if WaylaidCratesDB.autoOpen and frame then C_Timer.After(0.15, openDocked) end
    updateStatus()
  elseif event == "AUCTION_HOUSE_CLOSED" then
    ahOpen = false
    if scanning then finishScan(true) end
    if ahBtn then ahBtn:Hide() end
    if openedByAH and frame then frame:Hide() end
    openedByAH = false
    if frame and WaylaidCratesDB.pos then
      local p = WaylaidCratesDB.pos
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
  elseif event == "GET_ITEM_INFO_RECEIVED" or event == "BAG_UPDATE" or event == "PLAYER_LEVEL_UP" then
    if not scanning then refreshSoon() end
  end
end)

-- ================= SLASH COMMANDS =================
local function findCrate(text)
  text = (text or ""):lower():gsub("^waylaid crate:%s*", "")
  for _, c in ipairs(CRATES) do
    if c.name:lower() == text then return c end
  end
end

local TIER_SHORT = { all = "All", a = "Apprentice", apprentice = "Apprentice", j = "Journeyman", journeyman = "Journeyman",
  e = "Expert", expert = "Expert" }

SLASH_WAYLAIDCRATES1 = "/crate"
SLASH_WAYLAIDCRATES2 = "/waylaid"
SlashCmdList["WAYLAIDCRATES"] = function(cmd)
  local raw = strtrim(cmd or "")
  local lower = raw:lower()
  if lower == "" or lower == "toggle" then toggleFrame()
  elseif lower == "show" then frame:Show()
  elseif lower == "hide" then frame:Hide()
  elseif lower == "scan" then startScan()
  elseif lower:find("^scan ") then
    local t = TIER_SHORT[lower:match("^scan%s+(%S+)")]
    if t then startScan(t) else print_("|cffffff00Usage: /crate scan [all | apprentice | journeyman | expert]|r") end
  elseif lower == "lock" then WaylaidCratesDB.locked = true; updateLockButton()
  elseif lower == "unlock" then WaylaidCratesDB.locked = nil; updateLockButton()
  elseif lower == "mine" then
    WaylaidCratesDB.onlyMine = not WaylaidCratesDB.onlyMine
    rebuild()
  elseif lower == "minimap" then
    WaylaidCratesDB.minimapHidden = not WaylaidCratesDB.minimapHidden
    if minimapBtn then minimapBtn:SetShown(not WaylaidCratesDB.minimapHidden) end
  elseif lower == "minimaplock" then
    WaylaidCratesDB.minimapLocked = not WaylaidCratesDB.minimapLocked
    print_("|cffffff00WaylaidCrates: minimap icon " .. (WaylaidCratesDB.minimapLocked and "locked" or "unlocked") .. ".|r")
  elseif lower == "auto" then
    WaylaidCratesDB.autoOpen = not WaylaidCratesDB.autoOpen
    print_("|cffffff00WaylaidCrates: open the big window with the AH: " .. (WaylaidCratesDB.autoOpen and "on" or "off (small button only)") .. "|r")
  elseif lower:find("^favor ") then
    local val, name = raw:match("^%S+%s+(%S+)%s+(.+)$")
    local c = findCrate(name)
    if not c then
      print_("|cffffff00Usage: /crate favor 30 Expert Ingots   (or: /crate favor reset Expert Ingots)|r")
    elseif val:lower() == "reset" then
      WaylaidCratesDB.favorOverride[c.name:lower()] = nil
      print_("|cffffff00WaylaidCrates: " .. c.name .. " favor back to default.|r")
      rebuild()
    elseif tonumber(val) and tonumber(val) > 0 then
      WaylaidCratesDB.favorOverride[c.name:lower()] = tonumber(val)
      print_("|cffffff00WaylaidCrates: " .. c.name .. " = " .. val .. " favor.|r")
      rebuild()
    else
      print_("|cffffff00Usage: /crate favor 30 Expert Ingots|r")
    end
  elseif lower:find("^ah") then
    local a = lower:match("^ah%s*(%S*)$")
    if a == "2" or a == "8" or a == "24" then DROP.db().ahHours = tonumber(a) end
    DROP.db().ahNeutral = nil
    print_(string.format("|cffffff00WaylaidCrates: %d h auctions, 5 %% cut + deposit counted. (/crate ah 2|8|24)|r", DROP.db().ahHours or 8))
    rebuild()
  elseif lower:find("^minprofit") then
    local v = tonumber(lower:match("^minprofit%s+(%d+)"))
    if v then DROP.db().minProfit = v * 100 end
    print_("|cffffff00WaylaidCrates: a swap is suggested from " .. money(minProfit()) .. " saved. (/crate minprofit <silver>)|r")
    rebuild()
  elseif lower == "ator" then
    WaylaidCratesDB.noAtor = not WaylaidCratesDB.noAtor or nil
    print_("|cffffff00WaylaidCrates: prices from Auctionator's scans " .. (WaylaidCratesDB.noAtor and "off" or "on") .. ".|r")
  elseif lower == "debug" then
    WaylaidCratesDB.debug = not WaylaidCratesDB.debug
    print_("|cffffff00WaylaidCrates debug: " .. (WaylaidCratesDB.debug and "on" or "off") .. "|r")
  elseif lower == "reset" then
    WaylaidCratesDB.prices, WaylaidCratesDB.lastScan = {}, nil
    rebuild()
    print_("|cffffff00WaylaidCrates: prices cleared (learned recipes and favor fixes kept).|r")
  else
    print_("|cffffff00WaylaidCrates commands:|r")
    print_("|cffffff00  /crate|r  show / hide the window")
    print_("|cffffff00  /crate scan [all|apprentice|journeyman|expert]|r  scan the AH (AH open)")
    print_("|cffffff00  /crate mine|r  only crates in your bags on/off")
    print_("|cffffff00  /crate favor 30 Expert Ingots|r  fix a crate's favor value")
    print_("|cffffff00  /crate lock | unlock|r  lock the window")
    print_("|cffffff00  /crate minimap | minimaplock|r  hide / lock the minimap icon")
    print_("|cffffff00  /crate auto|r  open the big window with the AH on/off (default: small button only)")
    print_("|cffffff00  /crate reset|r  clear prices")
    print_("|cffffff00  /crate ah 2|8|24|r  auction length for the sell-or-keep check")
    print_("|cffffff00  /crate minprofit 10|r  smallest saving (silver) that is worth a swap")
  end
end
