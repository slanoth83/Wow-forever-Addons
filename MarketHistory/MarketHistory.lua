-- MarketHistory (WoW Forever, interface 16001)
-- Keeps a permanent history of every Auction House price your scanning addons see
-- (WritPrice, WaylaidCrates ...). The data is in its own SavedVariables file
-- (WTF\Account\<account>\SavedVariables\MarketHistory.lua), so the reset commands
-- of the other addons never clear it, and nothing is ever pruned.
-- It is the data source for a later market analysis addon.
--
-- Data, per realm:  MarketHistoryDB.realms[realm].items[lower item name] = {
--   n = name, id = itemID, last = last price seen, lastT = time, seen = time of last observation,
--   d = { [YYYYMMDD] = { l = lowest, h = highest, s = sum, c = count (for the average),
--                        a = most available, z = times seen with none listed } },
--   o = { { time, price (0 = none listed), quantity }, ... }   -- raw, at most one per 10 min
-- }
-- MarketHistoryDB.realms[realm].scans = { { t = time, src = "WritPrice", n = items }, ... }
--
-- On login the last prices that WritPrice / WaylaidCrates already know are copied in once,
-- so the history does not start empty. Item tooltips show the market price and its
-- difference to the 3 / 7 / 30 day average; items without own history use Auctionator's
-- price database if Auctionator is installed.
--
-- API for other addons:
--   MarketHistory.Record(name, itemID, unitPrice or nil, quantity, source [, time])
--   MarketHistory.Get(name)                 -> item table or nil
--   MarketHistory.Days(name, n)             -> list of { day, low, avg, high, avail } newest first
--   MarketHistory.Mean(name, days)          -> average of the daily lows of the last <days> days with data
--   MarketHistory.PeriodAvg(name, n)        -> average of the daily lows of the last <n> calendar days
-- Graph: a Graph button under the Writs / Crates buttons beside the AH draws the price curve.
-- Auctionator: every scan Auctionator processes (Full Scan too) is copied in (/mh fullscan = on / off).
-- Sales (v0.4.0): own AH trades from the mail invoices + estimated sales of everyone from two
-- full scans (Scan button under Graph beside the AH, /mh scan, or Auctionator's Full Scan).
--   MarketHistory.SoldPeriod(name, itemID, days) -> units, average unit price, lowest, highest
--   MarketHistory.FullScan()                      -> start a full scan (every 5 min at most on Forever)
-- Accounts: Tools\MergeAccounts.bat (WoW closed) copies every other account's data into this
-- account's MarketHistory_Import addon; it is merged in at login (MERGE section).
-- Commands: /mh  (show | graph | status | tooltip | minimap | minimaplock | fullscan | <item name>)

local ADDON_NAME = ...
local DEDUPE = 600 -- seconds: raw observations closer than this replace each other

MarketHistory = MarketHistory or {}
local MH = MarketHistory
MH.version = 2

local function print_(msg) DEFAULT_CHAT_FRAME:AddMessage(msg) end

local function money(c)
  if not c then return "|cff808080?|r" end
  c = math.floor(c + 0.5)
  local g, s, cc = math.floor(c / 10000), math.floor((c % 10000) / 100), c % 100
  if g > 0 then return string.format("%d|cffffd700g|r %d|cffc7c7cfs|r %d|cffeda55fc|r", g, s, cc) end
  if s > 0 then return string.format("%d|cffc7c7cfs|r %d|cffeda55fc|r", s, cc) end
  return string.format("%d|cffeda55fc|r", cc)
end

local function dayOf(t) return tonumber(date("%Y%m%d", t or time())) end

local function ago(t)
  local d = time() - t
  if d < 3600 then return math.max(1, math.floor(d / 60)) .. " min ago" end
  if d < 86400 then return math.floor(d / 3600) .. " h ago" end
  return math.floor(d / 86400) .. " d ago"
end

-- ================= DATABASE =================
local realmDB
local function db()
  if realmDB then return realmDB end
  MarketHistoryDB = MarketHistoryDB or {}
  local root = MarketHistoryDB
  root.version = 2
  root.created = root.created or time()
  root.realms = root.realms or {}
  local realm = GetRealmName and GetRealmName()
  local known = realm and realm ~= ""
  if not known then realm = "default" end
  local r = root.realms[realm] or { items = {}, scans = {} }
  root.realms[realm] = r
  -- data saved before the realm name was known (empty name) goes to this realm
  for _, old in ipairs({ "", known and "default" or nil }) do
    local o = old and root.realms[old]
    if o and o ~= r then
      for k, it in pairs(o.items or {}) do if not r.items[k] then r.items[k] = it end end
      for _, s in ipairs(o.scans or {}) do r.scans[#r.scans + 1] = s end
      root.realms[old] = nil
    end
  end
  if known then realmDB = r end -- keep asking until the game knows the realm name
  return r
end

function MH.Record(name, id, price, qty, source, at)
  if type(name) ~= "string" or name == "" then return end
  local r = db()
  local k = name:lower()
  local it = r.items[k]
  if not it then
    it = { n = name, d = {}, o = {} }
    r.items[k] = it
  end
  if id then it.id = id end
  local now = at or time()
  local dd = dayOf(now)
  local e = it.d[dd]
  if not e then
    e = {}
    it.d[dd] = e
  end
  qty = tonumber(qty) or 0
  if price and price > 0 then
    price = math.floor(price + 0.5)
    if not e.l or price < e.l then e.l = price end
    if not e.h or price > e.h then e.h = price end
    e.s = (e.s or 0) + price
    e.c = (e.c or 0) + 1
    if not it.lastT or now >= it.lastT then it.last, it.lastT = price, now end
  else
    price = 0
    e.z = (e.z or 0) + 1
  end
  if not e.a or qty > e.a then e.a = qty end
  local rec = { now, price, qty }
  local prev = it.o[#it.o]
  if prev and now >= prev[1] and now - prev[1] < DEDUPE then it.o[#it.o] = rec
  elseif prev and now < prev[1] then table.insert(it.o, 1, rec)
  else it.o[#it.o + 1] = rec end
  if not it.seen or now > it.seen then it.seen = now end

  if at then return end -- imported, not a scan
  -- one scan entry per source and burst of records
  source = source or "?"
  local s = r.scans[#r.scans]
  if s and s.src == source and now - (s.last or s.t) < 300 then
    s.n, s.last = s.n + 1, now
  else
    r.scans[#r.scans + 1] = { t = now, last = now, src = source, n = 1 }
  end
end

function MH.Get(name)
  if not name then return nil end
  return db().items[name:lower()]
end

function MH.Days(name, n)
  local it = MH.Get(name)
  if not it then return {} end
  local days = {}
  for d in pairs(it.d) do days[#days + 1] = d end
  table.sort(days, function(a, b) return a > b end)
  local out = {}
  for i = 1, math.min(n or #days, #days) do
    local e = it.d[days[i]]
    out[#out + 1] = { day = days[i], low = e.l, avg = e.c and e.c > 0 and (e.s / e.c) or nil, high = e.h, avail = e.a or 0 }
  end
  return out
end

function MH.Mean(name, days)
  local list = MH.Days(name, days or 7)
  local sum, n = 0, 0
  for _, e in ipairs(list) do
    if e.low then sum, n = sum + e.low, n + 1 end
  end
  if n > 0 then return sum / n end
end

-- Average of the daily lows over the last <n> calendar days (today included)
function MH.PeriodAvg(name, n)
  local it = MH.Get(name)
  if not it then return nil end
  local now, sum, cnt = time(), 0, 0
  for i = 0, n - 1 do
    local e = it.d[dayOf(now - i * 86400)]
    if e and e.l then sum, cnt = sum + e.l, cnt + 1 end
  end
  if cnt > 0 then return sum / cnt, cnt end
end

-- Copy in the last prices that WritPrice / WaylaidCrates already have (once per item)
local function importKnown()
  local n = 0
  for _, src in ipairs({ { "WritPrice", WritPriceDB }, { "WaylaidCrates", WaylaidCratesDB } }) do
    local sdb = src[2]
    if type(sdb) == "table" and type(sdb.prices) == "table" then
      for k, e in pairs(sdb.prices) do
        if type(e) == "table" and e.p and e.t then
          local it = db().items[k]
          if not it or not it.lastT then
            MH.Record(e.n or k, nil, e.p, 0, src[1], e.t)
            n = n + 1
          end
        end
      end
    end
  end
  if n > 0 then print_("|cff00ff00MarketHistory:|r copied " .. n .. " known prices from WritPrice / WaylaidCrates.") end
end

-- ================= AUCTIONATOR (fallback) =================
local function auctionatorKey(id, link)
  if not (Auctionator and Auctionator.Database) then return nil end
  if link and Auctionator.Utilities and Auctionator.Utilities.BasicDBKeyFromLink then
    local ok, key = pcall(Auctionator.Utilities.BasicDBKeyFromLink, link)
    if ok and key then return key end
  end
  return id and tostring(id)
end

-- returns market price, { {label, avg, days}, ... } from Auctionator's history
local function auctionatorData(id, link, periods)
  local key = auctionatorKey(id, link)
  if not key then return nil end
  local ok, hist = pcall(Auctionator.Database.GetPriceHistory, Auctionator.Database, key)
  if not ok or type(hist) ~= "table" or #hist == 0 then return nil end
  -- hist: newest first, { minSeen, rawDay (days since Auctionator day 0) }
  local newest = tonumber(hist[1].rawDay)
  local cur = hist[1].minSeen
  local out = {}
  for _, p in ipairs(periods) do
    local sum, cnt = 0, 0
    for _, e in ipairs(hist) do
      local rd = tonumber(e.rawDay)
      if rd and newest and newest - rd < p[1] and e.minSeen then sum, cnt = sum + e.minSeen, cnt + 1 end
    end
    if cnt > 0 then out[#out + 1] = { p[2], sum / cnt, cnt } end
  end
  return cur, out
end

-- ================= ITEM TOOLTIP =================
-- Market price = the last price seen on the AH. For 3 / 7 / 30 days: the average of the
-- daily lows and how much the market price is above (+, red) or below (−, green) it.
local PERIODS = { { 3, "Last 3 days" }, { 7, "Last 7 days" }, { 30, "Last month" } }
local GetItemInfoC = (C_Item and C_Item.GetItemInfo) or GetItemInfo

local function pctText(cur, avg)
  if not (cur and avg and avg > 0) then return "" end
  local p = (cur - avg) / avg * 100
  if math.abs(p) < 0.5 then return "  |cffaaaaaa±0%|r" end
  return string.format("  |cff%s%+.0f%%|r", p > 0 and "ff5050" or "40ff40", p)
end

local function addToTooltip(tt, data)
  if MarketHistoryDB and MarketHistoryDB.noTooltip then return end
  if not tt then return end
  local name, link
  if tt.GetItem then name, link = tt:GetItem() end
  local id = (data and data.id) or (link and tonumber(link:match("item:(%d+)")))
  if (not name or name == "") and link then name = link:match("%[(.-)%]") end
  if (not name or name == "") and id then
    name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or (GetItemInfoC and GetItemInfoC(id))
  end
  if not name or name == "" then return end

  local it = MH.Get(name)
  local shown = false
  if it and it.last then
    shown = true
    tt:AddLine(" ")
    tt:AddDoubleLine("|cff00ccffMarket price|r", money(it.last) .. (it.lastT and ("  |cff808080" .. ago(it.lastT) .. "|r") or ""), 1, 1, 1, 1, 1, 1)
    for _, p in ipairs(PERIODS) do
      local avg, days = MH.PeriodAvg(name, p[1])
      if avg then
        tt:AddDoubleLine("   " .. p[2] .. " |cff808080(" .. days .. " d)|r", money(avg) .. pctText(it.last, avg), 0.8, 0.8, 0.8, 1, 1, 1)
      end
    end
  else
    local cur, list = auctionatorData(id, link, PERIODS)
    if cur then
      shown = true
      tt:AddLine(" ")
      tt:AddDoubleLine("|cff00ccffMarket price|r |cff808080(Auctionator)|r", money(cur), 1, 1, 1, 1, 1, 1)
      for _, e in ipairs(list) do
        tt:AddDoubleLine("   " .. e[1] .. " |cff808080(" .. e[3] .. " d)|r", money(e[2]) .. pctText(cur, e[2]), 0.8, 0.8, 0.8, 1, 1, 1)
      end
    end
  end
  -- sales: estimated sales of everyone + your own trades (SALES section below)
  if MH.SalesTooltip then MH.SalesTooltip(tt, name, id, not shown) end
  if tt.Show then tt:Show() end
end

local function hookTooltips()
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType
     and Enum.TooltipDataType.Item ~= nil then
    -- modern client: called once every time an item tooltip is built
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt, data)
      local ok, err = pcall(addToTooltip, tt, data)
      if not ok and MarketHistoryDB and MarketHistoryDB.debug then print_("MarketHistory tooltip: " .. tostring(err)) end
    end)
    return "TooltipDataProcessor"
  end
  -- older client: OnTooltipSetItem, once per tooltip build
  local hooked = false
  for _, tt in ipairs({ GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2 }) do
    if tt and tt.HookScript and tt.HasScript and tt:HasScript("OnTooltipSetItem") then
      tt:HookScript("OnTooltipSetItem", function(self) pcall(addToTooltip, self) end)
      hooked = true
    end
  end
  return hooked and "OnTooltipSetItem" or "none"
end

-- small "?" button with a help tooltip
local function addHelpButton(parent, anchorTo, title, lines)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(22, 18)
  b:SetPoint("RIGHT", anchorTo, "LEFT", -2, 0)
  b:SetText("?")
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:SetText(title, 1, 0.82, 0)
    for _, l in ipairs(lines) do
      if l:sub(1, 1) == "#" then GameTooltip:AddLine(" "); GameTooltip:AddLine(l:sub(2), 1, 1, 1)
      else GameTooltip:AddLine(l, 0.85, 0.85, 0.85, true) end
    end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

-- ================= WINDOW =================
local win, searchBox, headLines, dayRows, statusText
local shownItem
local ROWS = 14

local function fmtDay(d)
  return string.format("%02d.%02d.%04d", d % 100, math.floor(d / 100) % 100, math.floor(d / 10000))
end

local function stats()
  local items, obs, first = 0, 0, nil
  local days = {}
  for _, it in pairs(db().items) do
    items = items + 1
    obs = obs + #it.o
    for d in pairs(it.d) do days[d] = true end
    if it.o[1] and (not first or it.o[1][1] < first) then first = it.o[1][1] end
  end
  local nd = 0
  for _ in pairs(days) do nd = nd + 1 end
  return items, nd, obs, #db().scans, first
end

local function refreshWindow()
  if not win or not win:IsShown() then return end
  local items, nd, obs, scans, first = stats()
  statusText:SetText(string.format("%d items · %d days · %d price records · %d scans%s",
    items, nd, obs, scans, first and (" · since " .. date("%d.%m.%Y", first)) or ""))
  for i = 1, 3 do headLines[i]:SetText("") end
  win.header:Hide()
  for i = 1, ROWS do dayRows[i]:Hide() end
  if not shownItem or shownItem == "" then
    headLines[1]:SetText("|cff808080Type an item name and press Enter, or shift-click an item.|r")
    return
  end
  local it = MH.Get(shownItem)
  if not it then
    headLines[1]:SetText("|cffffff00No history for \"" .. shownItem .. "\" yet.|r")
    return
  end
  headLines[1]:SetText("|cffffd100" .. it.n .. "|r   market price " .. money(it.last)
    .. (it.lastT and ("  |cff808080" .. ago(it.lastT) .. "|r") or ""))
  local parts = {}
  for _, p in ipairs(PERIODS) do
    local avg, days = MH.PeriodAvg(it.n, p[1])
    if avg then parts[#parts + 1] = p[2] .. " " .. money(avg) .. pctText(it.last, avg) end
  end
  headLines[2]:SetText(table.concat(parts, "     "))
  if MH.SalesLine then headLines[3]:SetText(MH.SalesLine(it.n, it.id)) end
  local soldDays = MH.SoldDays and MH.SoldDays(it.n, it.id) or {}
  win.header:Show()
  for i, e in ipairs(MH.Days(it.n, ROWS)) do
    local r = dayRows[i]
    r.c[1]:SetText(fmtDay(e.day))
    r.c[2]:SetText(money(e.low))
    r.c[3]:SetText(money(e.avg))
    r.c[4]:SetText(money(e.high))
    r.c[5]:SetText(tostring(e.avail))
    local sd = soldDays[e.day]
    r.c[6]:SetText(sd and (sd.c .. " |cff808080@|r " .. money(sd.s / sd.c)) or "|cff808080–|r")
    r:Show()
  end
end

local function showItem(name)
  shownItem = name and strtrim(name) or nil
  if shownItem and shownItem ~= "" and MH.Select then MH.Select(shownItem) end
  if searchBox then searchBox:SetText(shownItem or "") searchBox:ClearFocus() end
  if win and not win:IsShown() then win:Show() end
  refreshWindow()
end

local function createWindow()
  if win then return end
  win = CreateFrame("Frame", "MarketHistoryFrame", UIParent, "BackdropTemplate")
  win:SetSize(600, 136 + ROWS * 16)
  win:SetPoint("CENTER")
  win:SetFrameStrata("HIGH")
  win:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
  })
  win:SetBackdropColor(0.06, 0.06, 0.06, 1)
  local solid = win:CreateTexture(nil, "BACKGROUND", nil, -8)
  solid:SetPoint("TOPLEFT", 4, -4)
  solid:SetPoint("BOTTOMRIGHT", -4, 4)
  solid:SetColorTexture(0.06, 0.06, 0.06, 1)
  win:SetMovable(true)
  win:SetClampedToScreen(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", function(self) self:StartMoving() end)
  win:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    MarketHistoryDB.pos = { p, rp, x, y }
  end)
  win:SetScript("OnShow", refreshWindow)
  if UISpecialFrames then table.insert(UISpecialFrames, "MarketHistoryFrame") end

  local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 12, -10)
  title:SetText("Market History")
  local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
  close:SetSize(22, 22)
  close:SetPoint("TOPRIGHT", -2, -2)
  addHelpButton(win, close, "Market History – help", {
    "Every price that WritPrice and WaylaidCrates scan is saved here for good (own file, never cleared).",
    "Auctionator's Full Scan (and its other AH scans) is saved too: the lowest price and the amount of every item. /mh fullscan = on / off.",
    "#This window",
    "Type an item name and press Enter, or shift-click an item while the window is open.",
    "Shows the market price (last price seen), the 3 / 7 / 30 day averages with % difference and the last 14 days: low, average, high, amount available and estimated sales.",
    "#Sales",
    "|cff00ccffYour trades|r: every \"Auction successful\" (sold) and \"Auction won\" (bought) mail is saved when you open the mailbox – exact amounts and prices. My trades button = list.",
    "|cff00ccffSold (est.)|r: two full AH scans are compared. Listings that disappeared and could not just have expired count as sold. The server hides sellers, so a cancelled auction looks like a sale – treat it as an estimate.",
    "Full scan: the Scan button beside the AH (or /mh scan), every 5 min at most. Auctionator's Full Scan counts too. /mh autoscan = scan automatically while the AH is open.",
    "#Two accounts",
    "Close WoW and run MergeAccounts.bat (MarketHistory\\Tools folder). At the next login every account gets the prices, trades and sales of the others.",
    "#Item tooltips",
    "Market price + its difference to the 3 / 7 / 30 day average of the daily lows. |cffff5050+ red|r = dearer than usual, |cff40ff40- green|r = cheaper. Items without own history use Auctionator's prices.",
    "#Minimap icon (coin)",
    "Left click: this window.  Right click: tooltip prices on / off.  Drag: move.",
    "#Commands",
    "/mh – window   /mh Item Name – show an item   /mh graph – price graph",
    "/mh status – totals   /mh tooltip – tooltip prices on / off",
    "/mh minimap | minimaplock – hide / lock the icon",
    "/mh fullscan – save Auctionator's scans on / off",
    "/mh scan – full AH scan   /mh autoscan – automatic full scans on / off",
    "/mh trades – your sales and purchases   /mh mail – show the raw mail data",
  })

  searchBox = CreateFrame("EditBox", "MarketHistorySearchBox", win, "InputBoxTemplate")
  searchBox:SetSize(250, 20)
  searchBox:SetPoint("TOPLEFT", 18, -30)
  searchBox:SetAutoFocus(false)
  searchBox:SetScript("OnEnterPressed", function(self) showItem(self:GetText()) end)
  searchBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  local hint = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("LEFT", searchBox, "RIGHT", 8, 0)
  hint:SetText("Enter = show")
  local tradesBtn = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  tradesBtn:SetSize(90, 20)
  tradesBtn:SetPoint("TOPRIGHT", -14, -30)
  tradesBtn:SetText("My trades")
  tradesBtn:SetScript("OnClick", function() if MH.ToggleTrades then MH.ToggleTrades(win) end end)

  headLines = {}
  for i = 1, 3 do
    local fs = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", 14, -56 - (i - 1) * 16)
    fs:SetPoint("RIGHT", win, "RIGHT", -14, 0)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    headLines[i] = fs
  end
  local colX = { 0, 84, 176, 268, 350, 420 }
  win.header = CreateFrame("Frame", nil, win)
  win.header:SetSize(570, 16)
  win.header:SetPoint("TOPLEFT", 14, -56 - 3 * 16)
  for c, t in ipairs({ "Day", "Low", "Average", "High", "Available", "Sold (est.) @ price" }) do
    local fs = win.header:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("LEFT", colX[c], 0)
    fs:SetText(t)
  end
  win.header:Hide()
  dayRows = {}
  for i = 1, ROWS do
    local r = CreateFrame("Frame", nil, win)
    r:SetSize(570, 16)
    r:SetPoint("TOPLEFT", 14, -56 - 4 * 16 - (i - 1) * 16)
    local bg = r:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.04 or 0)
    r.c = {}
    for c = 1, 6 do
      local fs = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      fs:SetPoint("LEFT", colX[c], 0)
      fs:SetWidth(c == 6 and 150 or (c == 5 and 66 or 88))
      fs:SetJustifyH("LEFT")
      r.c[c] = fs
    end
    r:Hide()
    dayRows[i] = r
  end

  statusText = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  statusText:SetPoint("BOTTOMLEFT", 14, 10)

  if MarketHistoryDB.pos then
    local p = MarketHistoryDB.pos
    win:ClearAllPoints()
    win:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  end
  win:Hide()

  -- shift-click an item (bags, AH, chat link) while the window is open: show it
  if hooksecurefunc and ChatEdit_InsertLink then
    hooksecurefunc("ChatEdit_InsertLink", function(link)
      if win:IsShown() and type(link) == "string" then
        local n = link:match("|h%[(.-)%]|h")
        if n then showItem(n) end
      end
    end)
  end
end

local function toggleWindow()
  createWindow()
  if win:IsShown() then win:Hide() else win:Show() end
end

-- ================= MINIMAP BUTTON =================
local minimapBtn
local function positionMinimapButton()
  local angle = math.rad(MarketHistoryDB.minimapAngle or 240)
  local r = (Minimap:GetWidth() / 2) + 5
  minimapBtn:ClearAllPoints()
  minimapBtn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function createMinimapButton()
  if minimapBtn or not Minimap then return end
  minimapBtn = CreateFrame("Button", "MarketHistoryMinimapButton", Minimap)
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
  icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_02")
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  local border = minimapBtn:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetPoint("TOPLEFT")

  minimapBtn:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
      MarketHistoryDB.noTooltip = not MarketHistoryDB.noTooltip or nil
      print_("|cffffff00MarketHistory: tooltip lines " .. (MarketHistoryDB.noTooltip and "off" or "on") .. ".|r")
    else
      toggleWindow()
    end
  end)
  minimapBtn:SetScript("OnDragStart", function(self)
    if MarketHistoryDB.minimapLocked then return end
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local s = Minimap:GetEffectiveScale()
      MarketHistoryDB.minimapAngle = math.deg(math.atan2(cy / s - my, cx / s - mx))
      positionMinimapButton()
    end)
  end)
  minimapBtn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  minimapBtn:SetScript("OnEnter", function(self)
    local items, nd = stats()
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("MarketHistory")
    GameTooltip:AddLine(items .. " items, " .. nd .. " days of prices", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Left click: show / hide the window", 1, 1, 1)
    GameTooltip:AddLine("Right click: tooltip prices " .. (MarketHistoryDB.noTooltip and "on" or "off"), 1, 1, 1)
    GameTooltip:AddLine(MarketHistoryDB.minimapLocked and "Icon locked (/mh minimaplock)" or "Drag: move icon", 1, 1, 1)
    GameTooltip:Show()
  end)
  minimapBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  positionMinimapButton()
  if MarketHistoryDB.minimapHidden then minimapBtn:Hide() end
end

-- ================= PRICE GRAPH =================
-- A "Graph" button under the Writs / Crates buttons beside the Auction House opens a window
-- that draws the price curve of the selected item. The selected item is the last one you
-- clicked in WritPrice / WaylaidCrates (rows, drop box lines), dropped in a drop box or on the
-- graph's own item slot (from your bags), shift-clicked anywhere (bags, AH, chat) while the graph
-- is open, typed into its box, or clicked in the AH list.
-- Own history: every price record (+ amount available as grey bars). Items without own
-- history: Auctionator's daily lows.
local graph, gPlot, gSearch, gTitle, gInfo, gMsg, gHover, gSlot, gSlotIcon
local selectedLink
local gLines, gDots, gBars, gLabels = {}, {}, {}, {}
local gPoints = {}
local selected
local RANGES = { { 3, "3 d" }, { 7, "7 d" }, { 30, "30 d" }, { 0, "All" } }
local PLOT_W, PLOT_H = 500, 200
local rangeBtns = {}

local function hideAll(pool) for _, o in pairs(pool) do o:Hide() end end

local function lineObj(i)
  local l = gLines[i]
  if not l then
    l = gPlot:CreateLine(nil, "ARTWORK")
    gLines[i] = l
  end
  return l
end

local function drawLine(i, x1, y1, x2, y2, r, g, b, a, w)
  if gPlot.CreateLine then
    local l = lineObj(i)
    l:SetThickness(w or 2)
    l:SetColorTexture(r, g, b, a)
    l:SetStartPoint("BOTTOMLEFT", gPlot, x1, y1)
    l:SetEndPoint("BOTTOMLEFT", gPlot, x2, y2)
    l:Show()
  end
end

local function dot(i, x, y, r, g, b, size)
  local d = gDots[i]
  if not d then
    d = gPlot:CreateTexture(nil, "OVERLAY")
    gDots[i] = d
  end
  size = size or 4
  d:SetSize(size, size)
  d:SetColorTexture(r, g, b, 1)
  d:ClearAllPoints()
  d:SetPoint("CENTER", gPlot, "BOTTOMLEFT", x, y)
  d:Show()
end

local function bar(i, x, w, h)
  local t = gBars[i]
  if not t then
    t = gPlot:CreateTexture(nil, "BACKGROUND", nil, 1)
    t:SetColorTexture(0.6, 0.6, 0.6, 0.35)
    gBars[i] = t
  end
  t:ClearAllPoints()
  t:SetPoint("BOTTOMLEFT", gPlot, "BOTTOMLEFT", x, 0)
  t:SetSize(math.max(w, 1), math.max(h, 1))
  t:Show()
end

local function label(i, text, point, x, y, justify)
  local fs = gLabels[i]
  if not fs then
    fs = graph:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    gLabels[i] = fs
  end
  fs:ClearAllPoints()
  fs:SetPoint(point, gPlot, "BOTTOMLEFT", x, y)
  fs:SetJustifyH(justify or "LEFT")
  fs:SetText(text)
  fs:Show()
end

-- points { t, price, qty } of the selected item in the chosen range
local function collectPoints(name, days)
  local pts, src = {}, nil
  local now = time()
  local from = days > 0 and (now - days * 86400) or 0
  local it = MH.Get(name)
  if it and it.o and #it.o > 0 then
    src = "own"
    for _, o in ipairs(it.o) do
      if o[1] >= from then pts[#pts + 1] = { o[1], o[2], o[3] or 0 } end
    end
  elseif Auctionator and Auctionator.Database and Auctionator.Constants and Auctionator.Constants.SCAN_DAY_0 then
    local id = it and it.id
    if not id and GetItemInfoC then
      local _, link = GetItemInfoC(name)
      id = link and tonumber(link:match("item:(%d+)"))
    end
    local key = auctionatorKey(id, select(2, GetItemInfoC and GetItemInfoC(name)))
    local ok, hist = false, nil
    if key then ok, hist = pcall(Auctionator.Database.GetPriceHistory, Auctionator.Database, key) end
    if ok and type(hist) == "table" then
      src = "Auctionator"
      for _, e in ipairs(hist) do
        local t = Auctionator.Constants.SCAN_DAY_0 + (tonumber(e.rawDay) or 0) * 86400 + 43200
        if t >= from and e.minSeen then pts[#pts + 1] = { t, e.minSeen, e.available or 0 } end
      end
      table.sort(pts, function(a, b) return a[1] < b[1] end)
    end
  end
  return pts, src
end

local function drawGraph()
  if not graph or not graph:IsShown() then return end
  hideAll(gLines); hideAll(gDots); hideAll(gBars); hideAll(gLabels)
  gPoints = {}
  local days = MarketHistoryDB.graphRange or 7
  for _, b in ipairs(rangeBtns) do
    if b.days == days then b:LockHighlight() else b:UnlockHighlight() end
  end
  gSearch:SetText(selected or "")
  if gSlotIcon then
    local tex = selected and GetItemInfoC and select(10, GetItemInfoC(selectedLink or selected))
    gSlotIcon:SetTexture(tex or (selected and "Interface\\Icons\\INV_Misc_QuestionMark") or nil)
  end
  if not selected or selected == "" then
    gTitle:SetText("Price graph")
    gInfo:SetText("")
    gMsg:SetText("Select an item: click it in WritPrice / WaylaidCrates, type it above,\nor shift-click an item while this window is open.")
    gMsg:Show()
    return
  end
  local pts, src = collectPoints(selected, days)
  gTitle:SetText("|cffffd100" .. selected .. "|r" .. (src == "Auctionator" and "  |cff808080(Auctionator daily lows)|r" or ""))
  local priced = {}
  for _, p in ipairs(pts) do if p[2] and p[2] > 0 then priced[#priced + 1] = p end end
  if #priced == 0 then
    gInfo:SetText("")
    gMsg:SetText(src and "No prices in this time range – try a longer one." or "No price history for this item yet – scan it on the AH.")
    gMsg:Show()
    return
  end
  gMsg:Hide()

  local t0, t1 = pts[1][1], pts[#pts][1]
  if days > 0 then t0 = math.min(t0, time() - days * 86400); t1 = time() end
  if t1 <= t0 then t1 = t0 + 1 end
  local pmin, pmax, qmax, sum = math.huge, 0, 0, 0
  for _, p in ipairs(priced) do
    pmin, pmax, sum = math.min(pmin, p[2]), math.max(pmax, p[2]), sum + p[2]
  end
  for _, p in ipairs(pts) do qmax = math.max(qmax, p[3] or 0) end
  local avg = sum / #priced
  local lo, hi = pmin, pmax
  if hi == lo then lo, hi = lo * 0.9, hi * 1.1 + 1 end
  local pad = (hi - lo) * 0.08
  lo, hi = math.max(lo - pad, 0), hi + pad
  local base, ph = PLOT_H * 0.22, PLOT_H * 0.76 -- price area above the amount bars
  local function X(t) return (t - t0) / (t1 - t0) * PLOT_W end
  local function Y(p) return base + (p - lo) / (hi - lo) * ph end

  -- grid: min / avg / max
  local li = 0
  li = li + 1; drawLine(li, 0, Y(pmax), PLOT_W, Y(pmax), 1, 1, 1, 0.08, 1)
  li = li + 1; drawLine(li, 0, Y(pmin), PLOT_W, Y(pmin), 1, 1, 1, 0.08, 1)
  li = li + 1; drawLine(li, 0, Y(avg), PLOT_W, Y(avg), 1, 0.82, 0, 0.35, 1)
  label(1, money(pmax), "RIGHT", -4, Y(pmax), "RIGHT")
  label(2, money(pmin), "RIGHT", -4, Y(pmin), "RIGHT")
  label(3, "avg " .. money(avg), "BOTTOMRIGHT", PLOT_W - 2, Y(avg) + 1, "RIGHT")
  local fmt = (t1 - t0) > 3 * 86400 and "%d.%m." or "%d.%m. %H:%M"
  label(4, date(fmt, t0), "TOPLEFT", 0, -2)
  label(5, date(fmt, t1), "TOPRIGHT", PLOT_W, -2, "RIGHT")
  label(6, date(fmt, t0 + (t1 - t0) / 2), "TOP", PLOT_W / 2, -2, "CENTER")
  if qmax > 0 then label(7, "available (max " .. qmax .. ")", "BOTTOMLEFT", 2, 2) end

  -- amount available: grey bars
  local bw = math.max(math.floor(PLOT_W / math.max(#pts, 1) * 0.6), 2)
  for i, p in ipairs(pts) do
    if qmax > 0 and (p[3] or 0) > 0 then bar(i, X(p[1]) - bw / 2, bw, (p[3] / qmax) * (base - 4)) end
  end

  -- price line (a gap where nothing was listed)
  local prev
  for i, p in ipairs(pts) do
    if p[2] and p[2] > 0 then
      local x, y = X(p[1]), Y(p[2])
      if prev then li = li + 1; drawLine(li, prev[1], prev[2], x, y, 0, 0.8, 1, 1, 2) end
      dot(i, x, y, 0.4, 0.9, 1, (#priced > 60) and 3 or 5)
      gPoints[#gPoints + 1] = { x = x, y = y, t = p[1], p = p[2], q = p[3] }
      prev = { x, y }
    else
      prev = nil
      gPoints[#gPoints + 1] = { x = X(p[1]), y = base, t = p[1], q = 0 }
    end
  end

  local last = priced[#priced][2]
  local change = priced[1][2] > 0 and (last - priced[1][2]) / priced[1][2] * 100 or 0
  gInfo:SetText(string.format("Now %s   low %s   avg %s   high %s   change %s%+.0f%%|r   %d records",
    money(last), money(pmin), money(avg), money(pmax), change > 0 and "|cffff5050" or "|cff40ff40", change, #pts))
end

function MH.Select(name, link)
  if type(name) ~= "string" or name == "" then return end
  if name ~= selected then selectedLink = nil end
  selected = name
  if link then selectedLink = link end
  if graph and graph:IsShown() then drawGraph() end
end

-- the item selected in the (old style) Auction House browse list
local function ahSelected()
  if GetSelectedAuctionItem and GetAuctionItemInfo then
    local idx = GetSelectedAuctionItem("list")
    if idx and idx > 0 then return (GetAuctionItemInfo("list", idx)) end
  end
end

local function createGraph()
  if graph then return end
  graph = CreateFrame("Frame", "MarketHistoryGraphFrame", UIParent, "BackdropTemplate")
  graph:SetSize(PLOT_W + 100, PLOT_H + 110)
  graph:SetPoint("CENTER")
  graph:SetFrameStrata("DIALOG")
  graph:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
  })
  graph:SetBackdropColor(0.06, 0.06, 0.06, 1)
  local solid = graph:CreateTexture(nil, "BACKGROUND", nil, -8)
  solid:SetPoint("TOPLEFT", 4, -4)
  solid:SetPoint("BOTTOMRIGHT", -4, 4)
  solid:SetColorTexture(0.06, 0.06, 0.06, 1)
  graph:SetMovable(true)
  graph:SetClampedToScreen(true)
  graph:EnableMouse(true)
  graph:RegisterForDrag("LeftButton")
  graph:SetScript("OnDragStart", function(self) self:StartMoving() end)
  graph:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    MarketHistoryDB.graphPos = { p, rp, x, y }
  end)
  graph:SetScript("OnShow", drawGraph)
  if UISpecialFrames then table.insert(UISpecialFrames, "MarketHistoryGraphFrame") end

  gTitle = graph:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  gTitle:SetPoint("TOPLEFT", 12, -10)
  gTitle:SetPoint("RIGHT", graph, "RIGHT", -30, 0)
  gTitle:SetJustifyH("LEFT")
  local close = CreateFrame("Button", nil, graph, "UIPanelCloseButton")
  close:SetSize(22, 22)
  close:SetPoint("TOPRIGHT", -2, -2)
  addHelpButton(graph, close, "Price graph – help", {
    "#Choose the item",
    "Drag an item from your bags onto the slot, shift-click an item (bags, AH, chat), click it in the AH list, click a row or drop box line in WritPrice / WaylaidCrates, or type its name and press Enter. Right click the slot: clear.",
    "#The graph",
    "|cff00ccffBlue line|r = every saved price (a gap = none listed).  Grey bars = amount available.  |cffffd100Yellow line|r = average.",
    "3 d / 7 d / 30 d / All = time range.  Hover the graph: price and amount at that time.",
    "Bottom line: now, low, average, high and the change over the range.",
    "Items without own history: Auctionator's daily lows.",
    "Open it with the Graph button beside the AH or /mh graph.",
  })

  gSearch = CreateFrame("EditBox", "MarketHistoryGraphSearch", graph, "InputBoxTemplate")
  gSearch:SetSize(220, 20)
  gSearch:SetPoint("TOPLEFT", 64, -30)

  -- item slot: drag an item here from your bags (or click it with an item on the cursor)
  gSlot = CreateFrame("Button", nil, graph)
  gSlot:SetSize(36, 36)
  gSlot:SetPoint("TOPLEFT", 14, -24)
  local sbg = gSlot:CreateTexture(nil, "BACKGROUND")
  sbg:SetPoint("TOPLEFT", -9, 9)
  sbg:SetPoint("BOTTOMRIGHT", 9, -9)
  sbg:SetTexture("Interface\\Buttons\\UI-EmptySlot")
  gSlotIcon = gSlot:CreateTexture(nil, "ARTWORK")
  gSlotIcon:SetAllPoints()
  gSlot:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  gSlot:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  local function takeCursor()
    if not GetCursorInfo then return end
    local kind, _, link = GetCursorInfo()
    if kind == "item" and link then
      ClearCursor() -- the item goes back to your bag
      local n = link:match("%[(.-)%]")
      if n then MH.Select(n, link) end
      return true
    end
  end
  gSlot:SetScript("OnReceiveDrag", takeCursor)
  gSlot:SetScript("OnClick", function(_, button)
    if takeCursor() then return end
    if button == "RightButton" then selected, selectedLink = nil, nil; drawGraph() end
  end)
  gSlot:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if selectedLink then GameTooltip:SetHyperlink(selectedLink) else GameTooltip:SetText(selected or "Price graph", 1, 0.82, 0) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Drag an item here from your bags", 0.5, 0.8, 1)
    GameTooltip:AddLine("or shift-click an item in your bags / the AH / chat", 0.5, 0.8, 1)
    GameTooltip:AddLine("Clicking an item in the AH list also shows it", 0.5, 0.8, 1)
    GameTooltip:AddLine("Right click: clear", 0.5, 0.8, 1)
    GameTooltip:Show()
  end)
  gSlot:SetScript("OnLeave", function() GameTooltip:Hide() end)
  gSearch:SetAutoFocus(false)
  gSearch:SetScript("OnEnterPressed", function(self) self:ClearFocus(); MH.Select(strtrim(self:GetText())) end)
  gSearch:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

  local prev
  for _, r in ipairs(RANGES) do
    local b = CreateFrame("Button", nil, graph, "UIPanelButtonTemplate")
    b:SetSize(46, 20)
    if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("LEFT", gSearch, "RIGHT", 14, 0) end
    b:SetText(r[2])
    b.days = r[1]
    b:SetScript("OnClick", function() MarketHistoryDB.graphRange = r[1]; drawGraph() end)
    rangeBtns[#rangeBtns + 1] = b
    prev = b
  end

  gPlot = CreateFrame("Frame", nil, graph)
  gPlot:SetSize(PLOT_W, PLOT_H)
  gPlot:SetPoint("TOPLEFT", 82, -62)
  local pbg = gPlot:CreateTexture(nil, "BACKGROUND")
  pbg:SetAllPoints()
  pbg:SetColorTexture(0, 0, 0, 0.5)

  gInfo = graph:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  gInfo:SetPoint("BOTTOMLEFT", 14, 12)
  gInfo:SetPoint("RIGHT", graph, "RIGHT", -14, 0)
  gInfo:SetJustifyH("LEFT")
  gMsg = gPlot:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  gMsg:SetPoint("CENTER")

  -- hover: the nearest price record
  gHover = gPlot:CreateTexture(nil, "OVERLAY")
  gHover:SetSize(1, PLOT_H)
  gHover:SetColorTexture(1, 1, 1, 0.25)
  gHover:Hide()
  gPlot:EnableMouse(true)
  gPlot:SetScript("OnUpdate", function(self)
    if not self:IsMouseOver() or #gPoints == 0 then
      if gHover:IsShown() then gHover:Hide(); GameTooltip:Hide() end
      return
    end
    local cx = GetCursorPosition() / self:GetEffectiveScale() - self:GetLeft()
    local best, bd
    for _, p in ipairs(gPoints) do
      local d = math.abs(p.x - cx)
      if not bd or d < bd then best, bd = p, d end
    end
    if best and best ~= self.hoverPt then
      self.hoverPt = best
      gHover:ClearAllPoints()
      gHover:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", best.x, 0)
      gHover:Show()
      GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
      GameTooltip:SetText(date("%d.%m.%Y %H:%M", best.t), 1, 0.82, 0)
      GameTooltip:AddDoubleLine("Price", best.p and money(best.p) or "|cff808080none listed|r", 1, 1, 1, 1, 1, 1)
      GameTooltip:AddDoubleLine("Available", tostring(best.q or 0), 1, 1, 1, 1, 1, 1)
      GameTooltip:Show()
    end
  end)
  gPlot:SetScript("OnLeave", function(self) self.hoverPt = nil; gHover:Hide(); GameTooltip:Hide() end)

  if MarketHistoryDB.graphPos then
    local p = MarketHistoryDB.graphPos
    graph:ClearAllPoints()
    graph:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  end
  graph:Hide()

  -- shift-click an item (bags, AH, chat, character...) while the graph is open: graph it
  if hooksecurefunc and HandleModifiedItemClick then
    hooksecurefunc("HandleModifiedItemClick", function(link)
      if graph:IsShown() and type(link) == "string" and IsShiftKeyDown and IsShiftKeyDown() then
        local n = link:match("|h%[(.-)%]|h") or link:match("%[(.-)%]")
        if n then MH.Select(n, link) end
      end
    end)
  end
  if hooksecurefunc and ChatEdit_InsertLink then
    hooksecurefunc("ChatEdit_InsertLink", function(link)
      if graph:IsShown() and type(link) == "string" then
        local n = link:match("|h%[(.-)%]|h")
        if n then MH.Select(n) end
      end
    end)
  end
end

local function toggleGraph(anchor)
  createGraph()
  if graph:IsShown() then graph:Hide() return end
  local s = ahSelected()
  if s and s ~= "" then selected = s end
  if anchor and not MarketHistoryDB.graphPos then
    graph:ClearAllPoints()
    graph:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 6, 0)
  end
  graph:Show()
end

-- ---- the Graph button beside the Auction House (under Writs / Crates) ----
local graphBtn
local function positionGraphButton()
  graphBtn:ClearAllPoints()
  local ahf = (AuctionHouseFrame and AuctionHouseFrame:IsShown() and AuctionHouseFrame)
    or (AuctionFrame and AuctionFrame:IsShown() and AuctionFrame)
  if ahf then
    graphBtn:SetPoint("TOPLEFT", ahf, "TOPRIGHT", 4, -150)
  else
    graphBtn:SetPoint("TOP", UIParent, "TOP", 0, -120 + -150)
  end
end

local function createGraphButton()
  if graphBtn then return end
  graphBtn = CreateFrame("Button", "MarketHistoryAHButton", UIParent, "BackdropTemplate")
  graphBtn:SetSize(40, 40)
  graphBtn:SetFrameStrata("HIGH")
  graphBtn:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  graphBtn:SetBackdropColor(0.06, 0.06, 0.06, 1)
  local icon = graphBtn:CreateTexture(nil, "ARTWORK")
  icon:SetPoint("TOPLEFT", 4, -4)
  icon:SetPoint("BOTTOMRIGHT", -4, 4)
  icon:SetTexture("Interface\\Icons\\INV_Misc_Spyglass_02")
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  graphBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  local lab = graphBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  lab:SetPoint("TOP", graphBtn, "BOTTOM", 0, -1)
  lab:SetText("Graph")
  graphBtn:SetScript("OnClick", function(self) toggleGraph(self) end)
  graphBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Price graph")
    GameTooltip:AddLine("Click: price curve of the selected item", 1, 1, 1)
    GameTooltip:AddLine("(last item clicked in Writs / Crates, or shift-click one)", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  graphBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  graphBtn:Hide()
end

local hookAuctionator -- defined below (AUCTIONATOR SCANS)
local ahHooked = false
local gev = CreateFrame("Frame")
gev:RegisterEvent("AUCTION_HOUSE_SHOW")
gev:RegisterEvent("AUCTION_HOUSE_CLOSED")
gev:SetScript("OnEvent", function(_, event)
  if not MarketHistoryDB then return end
  if event == "AUCTION_HOUSE_SHOW" then
    hookAuctionator()
    createGraphButton()
    -- clicking an item in the AH list selects it for the graph (hooked once)
    if not ahHooked then
      ahHooked = true
      if hooksecurefunc and SetSelectedAuctionItem and GetAuctionItemInfo then
        hooksecurefunc("SetSelectedAuctionItem", function(kind, index)
          if kind ~= "list" or not index or index < 1 then return end
          local n = GetAuctionItemInfo("list", index)
          local link = GetAuctionItemLink and GetAuctionItemLink("list", index)
          if n then MH.Select(n, link) end
        end)
      end
      if hooksecurefunc and AuctionHouseFrame and AuctionHouseFrame.SelectBrowseResult and C_AuctionHouse then
        hooksecurefunc(AuctionHouseFrame, "SelectBrowseResult", function(_, r)
          local key = r and r.itemKey
          if not key then return end
          local ok, info = pcall(C_AuctionHouse.GetItemKeyInfo, key)
          local n = ok and info and info.itemName
          if not n and key.itemID and C_Item and C_Item.GetItemNameByID then n = C_Item.GetItemNameByID(key.itemID) end
          if n then MH.Select(n) end
        end)
      end
    end
    positionGraphButton()
    graphBtn:Show()
    C_Timer.After(0.1, positionGraphButton)
    if MH.OnAHShow then MH.OnAHShow(graphBtn) end
  else
    if graphBtn then graphBtn:Hide() end
    if MH.OnAHClosed then MH.OnAHClosed() end
    if graph and graph:IsShown() and not MarketHistoryDB.graphPos then graph:Hide() end
  end
end)

-- ================= AUCTIONATOR SCANS =================
-- Every price list Auctionator processes (its full scan and its other AH scans) is copied here,
-- so those prices are kept for good too (Auctionator keeps only one low per day and prunes old
-- days). /mh fullscan = on / off.
local atorHooked = false
local atorJob -- running copy

local function atorNameOf(id)
  local n = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
  if not n and GetItemInfo then n = GetItemInfo(id) end
  return n
end

local function saveAuctionatorScan(itemIndexes, src)
  src = src or "Auctionator"
  if type(itemIndexes) ~= "table" then return end
  if src == "Auctionator" and MarketHistoryDB.noFullScan then return end
  -- take the plain item keys ("12345"); gear also has "g:id:ilvl" keys for the same item
  local list = {}
  for dbKey, info in pairs(itemIndexes) do
    local id = type(dbKey) == "string" and tonumber(dbKey:match("^(%d+)$")) or (type(dbKey) == "number" and dbKey)
    if id and type(info) == "table" and info[1] then
      local minP, avail = nil, 0
      for _, e in ipairs(info) do
        avail = avail + (tonumber(e.available) or 0)
        if e.price and e.price > 0 and (not minP or e.price < minP) then minP = e.price end
      end
      if minP then list[#list + 1] = { id, minP, avail } end
    end
  end
  if #list == 0 then return end
  local total = #list
  local i, saved, retry, tries = 1, 0, {}, 0
  if atorJob then atorJob:Cancel() end
  local function step(t)
    for _ = 1, 250 do
      local e = list[i]
      if not e then break end
      local name = atorNameOf(e[1])
      if name then
        MH.Record(name, e[1], e[2], e[3], src)
        saved = saved + 1
      else
        if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, e[1]) end
        retry[#retry + 1] = e
      end
      i = i + 1
    end
    if list[i] then return end
    t:Cancel()
    atorJob = nil
    -- names that were not loaded yet: try again in a moment (twice)
    if #retry > 0 and tries < 2 then
      tries = tries + 1
      list, retry, i = retry, {}, 1
      C_Timer.After(3, function() atorJob = C_Timer.NewTicker(0, step) end)
      return
    end
    if total < 100 and not MarketHistoryDB.debug then return end -- small scans: no chat line
    print_(string.format("|cff00ff00MarketHistory:|r saved %d prices from %s's scan%s.", saved, src,
      #retry > 0 and (" (" .. #retry .. " items without a name skipped)") or ""))
  end
  atorJob = C_Timer.NewTicker(0, step)
end

function hookAuctionator()
  if atorHooked then return end
  local d = Auctionator and Auctionator.Database
  if not (d and d.ProcessScan and hooksecurefunc) then return end
  atorHooked = true
  hooksecurefunc(d, "ProcessScan", function(_, itemIndexes)
    local ok, err = pcall(saveAuctionatorScan, itemIndexes)
    if not ok and MarketHistoryDB.debug then print_("MarketHistory Auctionator: " .. tostring(err)) end
  end)
end

-- ================= SALES =================
-- 1) Your own trades, exact: the invoice of every "Auction successful" (you sold) and
--    "Auction won" (you bought) mail is saved once when the mailbox shows it.
--      realm.trades = { { time, "s" / "b", item name, quantity, total copper, AH cut, other player }, ... }
-- 2) Everyone's sales, estimated: two full AH scans (C_AuctionHouse.ReplicateItems – the Scan
--    button, /mh scan, or Auctionator's Full Scan) are compared. Listings (same item, amount and
--    buyout) that disappeared and could not just have expired (time left band) count as sold.
--    Forever hides the sellers, so a cancelled auction looks like a sale: it is an estimate.
--      realm.sold[itemID] = { [YYYYMMDD] = { c = units, s = copper total, l = lowest, h = highest unit price } }
--      realm.snap = { t = time, k = { ["id:count:buyout"] = n or { n, short, medium, long } } }
local SCAN_GAP = 300      -- Forever allows a full scan every 5 minutes (retail: 15)
local MAX_DIFF = 12 * 3600 -- scans further apart than this are not compared (anything could have expired)
local scanJob, lastProcessed, ownScan, pendingTimer
local ahOpen, scanBtn, autoTicker
local newTrades = 0

-- time-left band of a full scan row: 1 short (<30 min), 2 medium (<2 h), 3 long (<12 h), 4 very long
local function bandOf(i)
  local f = C_AuctionHouse and C_AuctionHouse.GetReplicateItemTimeLeft
  if not f then return nil end
  local ok, v = pcall(f, i)
  if not ok or type(v) ~= "number" then return nil end
  local E = Enum and Enum.AuctionHouseTimeLeftBand
  if E and E.Short ~= nil then
    if v == E.Short then return 1 elseif v == E.Medium then return 2 elseif v == E.Long then return 3 end
    return 4
  end
  return math.min(math.max(v + 1, 1), 4)
end

local function itemIdOf(name, id)
  if id then return id end
  local it = name and MH.Get(name)
  if it and it.id then return it.id end
  if name and GetItemInfoC then
    local _, link = GetItemInfoC(name)
    return link and tonumber(link:match("item:(%d+)"))
  end
end

local function addSold(r, id, unit, units, day)
  r.sold = r.sold or {}
  local s = r.sold[id]
  if not s then s = {}; r.sold[id] = s end
  local e = s[day]
  if not e then e = { c = 0, s = 0 }; s[day] = e end
  e.c = e.c + units
  e.s = e.s + math.floor(unit * units + 0.5)
  unit = math.floor(unit + 0.5)
  if not e.l or unit < e.l then e.l = unit end
  if not e.h or unit > e.h then e.h = unit end
end

local function entryOf(v)
  if type(v) == "number" then return v, 0, 0, 0 end
  return v[1] or 0, v[2] or 0, v[3] or 0, v[4] or 0
end

local function finishScan(cur, prices, now, total, bandsKnown)
  local r = db()
  local prev = r.snap
  local snap, nkeys = {}, 0
  for k, e in pairs(cur) do
    nkeys = nkeys + 1
    snap[k] = (e[2] == 0 and e[3] == 0 and e[4] == 0) and e[1] or e
  end
  local msg
  if prev and prev.t and type(prev.k) == "table" then
    local dt = now - prev.t
    if dt < 240 then
      msg = "same scan as a moment ago – nothing compared."
    elseif dt > MAX_DIFF then
      msg = string.format("the previous full scan is %s old – too old to compare. Scan again in 5+ min to see what sells.", (ago(prev.t):gsub(" ago", "")))
    else
      local day = dayOf(prev.t + math.floor(dt / 2))
      local units, items, copper = 0, {}, 0
      for k, v in pairs(prev.k) do
        local n, b1, b2, b3 = entryOf(v)
        local c = cur[k]
        local gone = n - (c and c[1] or 0)
        if gone > 0 then
          local expired = b1 -- short ones may have run out by now
          if dt > 1800 then expired = expired + b2 end
          if dt > 7200 then expired = expired + b3 end
          local sold = gone - expired
          if sold > 0 then
            local id, count, buyout = k:match("^(%d+):(%d+):(%d+)$")
            id, count, buyout = tonumber(id), tonumber(count), tonumber(buyout)
            if id and count and buyout and count > 0 then
              addSold(r, id, buyout / count, sold * count, day)
              units, copper = units + sold * count, copper + sold * buyout
              items[id] = true
            end
          end
        end
      end
      local ni = 0
      for _ in pairs(items) do ni = ni + 1 end
      msg = string.format("sold (est.) since the last scan %s: %d pcs of %d items, %s in total.",
        ago(prev.t), units, ni, money(copper))
    end
  else
    msg = "first full scan saved – the next one (in 5+ min) shows what sold in between."
  end
  r.snap = { t = now, k = snap, n = total, bands = bandsKnown or nil }
  r.scans[#r.scans + 1] = { t = now, last = now, src = ownScan and "FullScan" or "FullScan (Auctionator)", n = total }
  print_(string.format("|cff00ff00MarketHistory:|r full scan %d listings – %s", total, msg))
  if not bandsKnown then
    print_("|cffffff00MarketHistory: the server gives no time left for the listings, so expired auctions count as sold too.|r")
  end
  -- our own scan also goes into the price history (Auctionator's own scans are saved by its hook)
  if ownScan then
    local list = {}
    for id, pl in pairs(prices) do list[tostring(id)] = { { price = math.floor(pl.price + 0.5), available = pl.available } } end
    saveAuctionatorScan(list, "FullScan")
  end
  ownScan = false
  if win and win:IsShown() then refreshWindow() end
end

local function processReplicate()
  local AH = C_AuctionHouse
  if scanJob or not (AH and AH.GetNumReplicateItems and AH.GetReplicateItemInfo) then return end
  local total = AH.GetNumReplicateItems() or 0
  if total == 0 then return end
  local now = time()
  if lastProcessed and now - lastProcessed < 240 then return end -- the same scan again
  lastProcessed = now
  MarketHistoryDB.lastFullScan = now
  local cur, prices, i, bandsKnown = {}, {}, 0, false
  scanJob = C_Timer.NewTicker(0, function(t)
    -- the AH closed or the list changed while reading: throw the half read scan away
    if not ahOpen or (AH.GetNumReplicateItems() or 0) ~= total then
      t:Cancel(); scanJob, lastProcessed, ownScan = nil, nil, false
      print_("|cffffff00MarketHistory: full scan reading stopped (the AH was closed) – nothing saved.|r")
      return
    end
    local stop = math.min(i + 3000, total)
    for k = i, stop - 1 do
      local _, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, id = AH.GetReplicateItemInfo(k)
      if id and buyout and buyout > 0 and count and count > 0 then
        local key = id .. ":" .. count .. ":" .. buyout
        local e = cur[key]
        if not e then e = { 0, 0, 0, 0 }; cur[key] = e end
        e[1] = e[1] + 1
        local b = bandOf(k)
        if b then
          bandsKnown = true
          if b < 4 then e[b + 1] = e[b + 1] + 1 end
        end
        local unit = buyout / count
        local pl = prices[id]
        if not pl then pl = { price = unit, available = 0 }; prices[id] = pl end
        if unit < pl.price then pl.price = unit end
        pl.available = pl.available + count
      end
    end
    i = stop
    if i < total then return end
    t:Cancel()
    scanJob = nil
    local ok, err = pcall(finishScan, cur, prices, now, total, bandsKnown)
    if not ok then print_("|cffff0000MarketHistory full scan error:|r " .. tostring(err)) end
  end)
end

local function scanWait()
  local last = math.max(MarketHistoryDB.lastScanCall or 0, MarketHistoryDB.lastFullScan or 0)
  return math.max(0, SCAN_GAP - (time() - last))
end

function MH.FullScan(quiet)
  if not ahOpen then
    if not quiet then print_("|cffffff00MarketHistory: open the Auction House first.|r") end
    return
  end
  if not (C_AuctionHouse and C_AuctionHouse.ReplicateItems) then
    if not quiet then print_("|cffff0000MarketHistory: this client has no full scan.|r") end
    return
  end
  if scanJob then return end
  local wait = scanWait()
  if wait > 0 then
    if not quiet then print_(string.format("|cffffff00MarketHistory: a full scan is possible again in %d min.|r", math.ceil(wait / 60))) end
    return
  end
  local called = time()
  MarketHistoryDB.lastScanCall = called
  ownScan = true
  lastProcessed = nil
  C_AuctionHouse.ReplicateItems()
  print_("|cff00ff00MarketHistory:|r full scan started – the game may freeze for a moment.")
  -- no answer: the server did not allow the scan yet
  C_Timer.After(45, function()
    if MarketHistoryDB.lastScanCall == called and (MarketHistoryDB.lastFullScan or 0) < called and not scanJob then
      ownScan = false
      MarketHistoryDB.lastScanCall = nil
      print_("|cffffff00MarketHistory: the server did not answer the full scan – it was too soon, try again in a few minutes.|r")
    end
  end)
end

local rf = CreateFrame("Frame")
rf:RegisterEvent("REPLICATE_ITEM_LIST_UPDATE")
rf:SetScript("OnEvent", function()
  if not MarketHistoryDB then return end
  if pendingTimer then pendingTimer:Cancel() end
  pendingTimer = C_Timer.NewTimer(1.5, function()
    pendingTimer = nil
    local ok, err = pcall(processReplicate)
    if not ok then scanJob = nil; print_("|cffff0000MarketHistory full scan error:|r " .. tostring(err)) end
  end)
end)

-- ---- reading the results ----
-- units, average unit price, lowest, highest of the estimated sales in the last <days> calendar days
function MH.SoldPeriod(name, id, days)
  id = itemIdOf(name, id)
  local s = id and db().sold and db().sold[id]
  if not s then return nil end
  local now, c, sum, lo, hi = time(), 0, 0, nil, nil
  for i = 0, days - 1 do
    local e = s[dayOf(now - i * 86400)]
    if e and e.c > 0 then
      c, sum = c + e.c, sum + e.s
      if not lo or e.l < lo then lo = e.l end
      if not hi or e.h > hi then hi = e.h end
    end
  end
  if c > 0 then return c, sum / c, lo, hi end
end

function MH.SoldDays(name, id)
  id = itemIdOf(name, id)
  return (id and db().sold and db().sold[id]) or {}
end

-- your newest sale and purchase of an item, and the totals of the last <days> days
local function myTrades(name, days)
  local r = db()
  if not (r.trades and name) then return nil end
  local k = name:lower()
  local from = time() - (days or 30) * 86400
  local lastS, lastB, sq, sc, bq, bc = nil, nil, 0, 0, 0, 0
  for _, t in ipairs(r.trades) do
    if t[3]:lower() == k then
      if t[2] == "s" then
        if not lastS or t[1] > lastS[1] then lastS = t end
        if t[1] >= from then sq, sc = sq + t[4], sc + t[5] end
      else
        if not lastB or t[1] > lastB[1] then lastB = t end
        if t[1] >= from then bq, bc = bq + t[4], bc + t[5] end
      end
    end
  end
  return lastS, lastB, sq, sc, bq, bc
end

local function tradeText(t)
  return t[4] .. " pcs @ " .. money(t[5] / math.max(t[4], 1)) .. "  |cff808080" .. ago(t[1]) .. "|r"
end

function MH.SalesTooltip(tt, name, id, needSpacer)
  local u7, a7 = MH.SoldPeriod(name, id, 7)
  local u30, a30
  if not u7 then u30, a30 = MH.SoldPeriod(name, id, 30) end
  local lastS, lastB = myTrades(name)
  if not (u7 or u30 or lastS or lastB) then return end
  if needSpacer then tt:AddLine(" ") end
  if u7 then
    tt:AddDoubleLine("|cff00ccffSold (est.)|r last 7 days", u7 .. " pcs @ " .. money(a7), 1, 1, 1, 1, 1, 1)
  elseif u30 then
    tt:AddDoubleLine("|cff00ccffSold (est.)|r last month", u30 .. " pcs @ " .. money(a30), 1, 1, 1, 1, 1, 1)
  end
  if lastS then tt:AddDoubleLine("   Your last sale", tradeText(lastS), 0.8, 0.8, 0.8, 1, 1, 1) end
  if lastB then tt:AddDoubleLine("   Your last purchase", tradeText(lastB), 0.8, 0.8, 0.8, 1, 1, 1) end
end

function MH.SalesLine(name, id)
  local parts = {}
  local u7, a7, lo, hi = MH.SoldPeriod(name, id, 7)
  if u7 then
    parts[#parts + 1] = "|cff00ccffSold (est.) 7 d|r " .. u7 .. " pcs @ " .. money(a7)
      .. (lo ~= hi and (" |cff808080(" .. money(lo) .. " – " .. money(hi) .. ")|r") or "")
  else
    parts[#parts + 1] = "|cff808080Sold (est.): no data – full scans needed (Scan button beside the AH)|r"
  end
  local lastS, lastB = myTrades(name)
  if lastS then parts[#parts + 1] = "you sold " .. tradeText(lastS) end
  if lastB then parts[#parts + 1] = "you bought " .. tradeText(lastB) end
  return table.concat(parts, "     ")
end

-- ---- own trades from the mailbox ----
local function mailTime(i)
  local daysLeft = select(7, GetInboxHeaderInfo(i))
  if type(daysLeft) == "number" then return time() - math.floor((30 - daysLeft) * 86400 + 0.5) end
  return time()
end

local function readMail(i)
  if not (GetInboxInvoiceInfo and i and i > 0) then return end
  local t = { GetInboxInvoiceInfo(i) }
  local kind, item = t[1], t[2]
  if (kind ~= "seller" and kind ~= "buyer") or type(item) ~= "string" or item == "" then return end
  local total = tonumber(t[4]) or 0
  if total <= 0 then return end
  local q11, q10 = tonumber(t[11]) or 0, tonumber(t[10]) or 0
  local qty = q11 > 0 and q11 or (q10 > 0 and q10 or 1)
  local cut = kind == "seller" and (tonumber(t[7]) or 0) or 0
  local at = mailTime(i)
  local kk = kind == "seller" and "s" or "b"
  local key = kk .. "|" .. item:lower() .. "|" .. qty .. "|" .. total
  local r = db()
  r.trades = r.trades or {}
  r.tradeKeys = r.tradeKeys or {}
  local seen = r.tradeKeys[key]
  if seen then
    for _, ts in ipairs(seen) do if math.abs(ts - at) < 900 then return end end -- saved already
  else
    seen = {}
    r.tradeKeys[key] = seen
  end
  seen[#seen + 1] = at
  r.trades[#r.trades + 1] = { at, kk, item, qty, total, cut, type(t[3]) == "string" and t[3] ~= "" and t[3] or nil }
  newTrades = newTrades + 1
end

local mailTimer
local function readInbox()
  if not GetInboxNumItems then return end
  newTrades = 0
  for i = 1, GetInboxNumItems() do pcall(readMail, i) end
  if newTrades > 0 then
    print_(string.format("|cff00ff00MarketHistory:|r saved %d new AH trade%s from the mail (/mh trades).", newTrades, newTrades == 1 and "" or "s"))
    if MH.RefreshTrades then MH.RefreshTrades() end
  end
end

local mf = CreateFrame("Frame")
mf:RegisterEvent("MAIL_INBOX_UPDATE")
mf:RegisterEvent("PLAYER_LOGIN")
mf:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    -- forget dedupe keys of mails that can't exist any more (AH mail lasts 30 days)
    local r = db()
    local old = time() - 35 * 86400
    for k, list in pairs(r.tradeKeys or {}) do
      for i = #list, 1, -1 do if list[i] < old then table.remove(list, i) end end
      if #list == 0 then r.tradeKeys[k] = nil end
    end
    -- taking the money / item or deleting a mail: read it first (still there right after the call)
    if hooksecurefunc then
      for _, fn in ipairs({ "TakeInboxMoney", "TakeInboxItem", "AutoLootMailItem", "DeleteInboxItem" }) do
        if _G[fn] then hooksecurefunc(fn, function(i) newTrades = 0; pcall(readMail, i) end) end
      end
    end
    return
  end
  if mailTimer then mailTimer:Cancel() end
  mailTimer = C_Timer.NewTimer(0.3, function() mailTimer = nil; readInbox() end)
end)

function MH.DumpMail()
  if not (GetInboxNumItems and GetInboxNumItems() > 0) then
    print_("|cffffff00MarketHistory: open the mailbox first.|r")
    return
  end
  local found = 0
  for i = 1, GetInboxNumItems() do
    local t = { GetInboxInvoiceInfo(i) }
    if t[1] then
      found = found + 1
      local parts = {}
      for k = 1, 12 do parts[#parts + 1] = k .. "=" .. tostring(t[k]) end
      print_("|cffffd100mail " .. i .. ":|r " .. table.concat(parts, "  "))
    end
  end
  if found == 0 then print_("|cffffff00MarketHistory: no AH invoice mails in the mailbox.|r") end
end

-- ---- My trades window ----
local tw, twRows, twOffset, twSum = nil, {}, 0, nil
local TW_ROWS = 16
local twCols = { { "Date", 0, 78 }, { "", 80, 46 }, { "Item", 128, 170 }, { "Qty", 300, 40 }, { "Each", 342, 90 }, { "Total", 434, 110 } }

local function tradesSorted()
  local list = {}
  for _, t in ipairs(db().trades or {}) do list[#list + 1] = t end
  table.sort(list, function(a, b) return a[1] > b[1] end)
  return list
end

function MH.RefreshTrades()
  if not (tw and tw:IsShown()) then return end
  local list = tradesSorted()
  twOffset = math.max(0, math.min(twOffset, #list - TW_ROWS))
  for i = 1, TW_ROWS do
    local r, t = twRows[i], list[i + twOffset]
    if t then
      local net = t[2] == "s" and (t[5] - (t[6] or 0)) or t[5]
      r.c[1]:SetText(date("%d.%m. %H:%M", t[1]))
      r.c[2]:SetText(t[2] == "s" and "|cff40ff40Sold|r" or "|cffff8040Bought|r")
      r.c[3]:SetText(t[3])
      r.c[4]:SetText(tostring(t[4]))
      r.c[5]:SetText(money(t[5] / math.max(t[4], 1)))
      r.c[6]:SetText(money(net))
      r.item = t[3]
      r.data = t
      r:Show()
    else
      r:Hide()
    end
  end
  local from, sc, bc, sn, bn = time() - 30 * 86400, 0, 0, 0, 0
  for _, t in ipairs(list) do
    if t[1] >= from then
      if t[2] == "s" then sc, sn = sc + t[5] - (t[6] or 0), sn + 1 else bc, bn = bc + t[5], bn + 1 end
    end
  end
  twSum:SetText(#list == 0 and "|cff808080No trades yet – open the mailbox when you have AH mail.|r"
    or string.format("Last 30 d: sold %d× for %s (after AH cut)   bought %d× for %s   ·  %d trades saved",
      sn, money(sc), bn, money(bc), #list))
end

local function createTrades()
  if tw then return end
  tw = CreateFrame("Frame", "MarketHistoryTradesFrame", UIParent, "BackdropTemplate")
  tw:SetSize(574, 90 + TW_ROWS * 16)
  tw:SetPoint("CENTER")
  tw:SetFrameStrata("HIGH")
  tw:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
  })
  tw:SetBackdropColor(0.06, 0.06, 0.06, 1)
  local solid = tw:CreateTexture(nil, "BACKGROUND", nil, -8)
  solid:SetPoint("TOPLEFT", 4, -4)
  solid:SetPoint("BOTTOMRIGHT", -4, 4)
  solid:SetColorTexture(0.06, 0.06, 0.06, 1)
  tw:SetMovable(true)
  tw:SetClampedToScreen(true)
  tw:EnableMouse(true)
  tw:EnableMouseWheel(true)
  tw:RegisterForDrag("LeftButton")
  tw:SetScript("OnDragStart", function(self) self:StartMoving() end)
  tw:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    MarketHistoryDB.tradesPos = { p, rp, x, y }
  end)
  tw:SetScript("OnMouseWheel", function(_, d) twOffset = twOffset - d * 3; MH.RefreshTrades() end)
  tw:SetScript("OnShow", function() twOffset = 0; MH.RefreshTrades() end)
  if UISpecialFrames then table.insert(UISpecialFrames, "MarketHistoryTradesFrame") end

  local title = tw:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 12, -10)
  title:SetText("My AH trades")
  local close = CreateFrame("Button", nil, tw, "UIPanelCloseButton")
  close:SetSize(22, 22)
  close:SetPoint("TOPRIGHT", -2, -2)
  addHelpButton(tw, close, "My AH trades – help", {
    "Every \"Auction successful\" (sold) and \"Auction won\" (bought) mail is saved once when you open the mailbox – also when you take the money or delete the mail.",
    "Total of a sale = what you get after the AH cut. Each = the buyer's price per piece.",
    "Mouse wheel: scroll.  Click a row: price history of the item.",
    "If the amounts look wrong, open the mailbox and type /mh mail – it shows the raw mail data.",
  })
  local head = CreateFrame("Frame", nil, tw)
  head:SetSize(550, 16)
  head:SetPoint("TOPLEFT", 14, -34)
  for _, c in ipairs(twCols) do
    local fs = head:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("LEFT", c[2], 0)
    fs:SetText(c[1])
  end
  for i = 1, TW_ROWS do
    local r = CreateFrame("Button", nil, tw)
    r:SetSize(550, 16)
    r:SetPoint("TOPLEFT", 14, -50 - (i - 1) * 16)
    local bg = r:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.04 or 0)
    r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    r.c = {}
    for k, c in ipairs(twCols) do
      local fs = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      fs:SetPoint("LEFT", c[2], 0)
      fs:SetWidth(c[3])
      fs:SetJustifyH("LEFT")
      fs:SetWordWrap(false)
      r.c[k] = fs
    end
    r:SetScript("OnClick", function(self) if self.item then createWindow(); showItem(self.item) end end)
    r:SetScript("OnEnter", function(self)
      local t = self.data
      if not t then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(t[3], 1, 0.82, 0)
      GameTooltip:AddDoubleLine(t[2] == "s" and "Sold" or "Bought", date("%d.%m.%Y %H:%M", t[1]), 1, 1, 1, 1, 1, 1)
      GameTooltip:AddDoubleLine("Amount", tostring(t[4]), 1, 1, 1, 1, 1, 1)
      GameTooltip:AddDoubleLine("Price", money(t[5]), 1, 1, 1, 1, 1, 1)
      if t[2] == "s" then
        GameTooltip:AddDoubleLine("AH cut", money(t[6] or 0), 1, 1, 1, 1, 1, 1)
        GameTooltip:AddDoubleLine("You got", money(t[5] - (t[6] or 0)), 1, 1, 1, 0.3, 1, 0.3)
      end
      if t[7] then GameTooltip:AddDoubleLine(t[2] == "s" and "Buyer" or "Seller", t[7], 1, 1, 1, 1, 1, 1) end
      GameTooltip:AddLine("Click: price history", 0.5, 0.8, 1)
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:Hide()
    twRows[i] = r
  end
  twSum = tw:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  twSum:SetPoint("BOTTOMLEFT", 14, 12)
  twSum:SetPoint("RIGHT", tw, "RIGHT", -14, 0)
  twSum:SetJustifyH("LEFT")
  if MarketHistoryDB.tradesPos then
    local p = MarketHistoryDB.tradesPos
    tw:ClearAllPoints()
    tw:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  end
  tw:Hide()
end

function MH.ToggleTrades(anchor)
  createTrades()
  if tw:IsShown() then tw:Hide() return end
  if anchor and not MarketHistoryDB.tradesPos then
    tw:ClearAllPoints()
    tw:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 6, 0)
  end
  tw:Show()
end

-- ---- Scan button beside the AH (under Graph) ----
local function createScanButton(graphButton)
  if scanBtn then return end
  scanBtn = CreateFrame("Button", "MarketHistoryScanButton", UIParent, "BackdropTemplate")
  scanBtn:SetSize(40, 40)
  scanBtn:SetFrameStrata("HIGH")
  scanBtn:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  scanBtn:SetBackdropColor(0.06, 0.06, 0.06, 1)
  local icon = scanBtn:CreateTexture(nil, "ARTWORK")
  icon:SetPoint("TOPLEFT", 4, -4)
  icon:SetPoint("BOTTOMRIGHT", -4, 4)
  icon:SetTexture("Interface\\Icons\\INV_Misc_Note_05")
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  scanBtn.icon = icon
  scanBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  local lab = scanBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  lab:SetPoint("TOP", scanBtn, "BOTTOM", 0, -1)
  scanBtn.lab = lab
  scanBtn:SetPoint("TOP", graphButton, "BOTTOM", 0, -20)
  scanBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  scanBtn:SetScript("OnClick", function(self, button)
    if button == "RightButton" then MH.ToggleTrades(self) else MH.FullScan() end
  end)
  scanBtn:SetScript("OnEnter", function(self)
    local r = db()
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Full scan + sales")
    if r.snap and r.snap.t then
      GameTooltip:AddDoubleLine("Last full scan", ago(r.snap.t) .. " (" .. (r.snap.n or 0) .. ")", 1, 1, 1, 1, 1, 1)
    end
    local w = scanWait()
    GameTooltip:AddDoubleLine("Next scan", w > 0 and (math.ceil(w / 60) .. " min") or "|cff40ff40ready|r", 1, 1, 1, 1, 1, 1)
    GameTooltip:AddDoubleLine("Automatic", MarketHistoryDB.autoScan and "on" or "off (/mh autoscan)", 1, 1, 1, 0.8, 0.8, 0.8)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Left click: full scan (every 5 min)", 1, 1, 1)
    GameTooltip:AddLine("Right click: my AH trades", 1, 1, 1)
    GameTooltip:AddLine("Two scans 5 min – 12 h apart show what sold.", 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
  end)
  scanBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  scanBtn:SetScript("OnUpdate", function(self, el)
    self.t = (self.t or 0) + el
    if self.t < 1 then return end
    self.t = 0
    local w = scanWait()
    self.lab:SetText(scanJob and "Reading" or (w > 0 and (math.ceil(w / 60) .. " min") or "Scan"))
    self.icon:SetDesaturated(w > 0 or scanJob ~= nil)
  end)
end

function MH.OnAHShow(graphButton)
  ahOpen = true
  createScanButton(graphButton)
  scanBtn:Show()
  if autoTicker then autoTicker:Cancel() end
  autoTicker = C_Timer.NewTicker(30, function() if MarketHistoryDB.autoScan then MH.FullScan(true) end end)
  if MarketHistoryDB.autoScan then C_Timer.After(3, function() MH.FullScan(true) end) end
end

function MH.OnAHClosed()
  ahOpen = false
  if scanBtn then scanBtn:Hide() end
  if autoTicker then autoTicker:Cancel(); autoTicker = nil end
end

function MH.SalesStatus()
  local r = db()
  local items = 0
  for _ in pairs(r.sold or {}) do items = items + 1 end
  print_(string.format("|cffffff00  Sales:|r last full scan %s, sold estimates for %d items, %d own trades saved, automatic scans %s",
    r.snap and r.snap.t and (ago(r.snap.t) .. " (" .. (r.snap.n or 0) .. " listings" .. (r.snap.bands and "" or ", no time left") .. ")") or "never",
    items, #(r.trades or {}), MarketHistoryDB.autoScan and "on" or "off"))
  print_("|cffffff00  /mh scan|r full scan   |cffffff00/mh autoscan|r automatic on/off   |cffffff00/mh trades|r my trades   |cffffff00/mh mail|r raw mail data")
end

-- ================= MERGE (other accounts) =================
-- Tools\MergeAccounts.bat (run with WoW closed) puts the MarketHistory data of your other
-- accounts into MarketHistoryImportDB (the MarketHistory_Import addon) as { [1] = their db, ... }.
-- At login it is merged into this account's data and cleared. Running it again adds nothing twice.
--BEGIN MERGE
local function mergeRealm(r, o, st)
  r.items = r.items or {}
  for k, it in pairs(o.items or {}) do
    local m = r.items[k]
    if not m then
      r.items[k] = it
      st.items = st.items + 1
    else
      m.id = m.id or it.id
      if it.lastT and (not m.lastT or it.lastT > m.lastT) then m.last, m.lastT = it.last, it.lastT end
      if it.seen and (not m.seen or it.seen > m.seen) then m.seen = it.seen end
      m.d = m.d or {}
      for day, e in pairs(it.d or {}) do
        local me = m.d[day]
        if not me then
          m.d[day] = e
        else
          if (e.c or 0) > (me.c or 0) then me.s, me.c = e.s, e.c end
          if e.l and (not me.l or e.l < me.l) then me.l = e.l end
          if e.h and (not me.h or e.h > me.h) then me.h = e.h end
          if e.a and (not me.a or e.a > me.a) then me.a = e.a end
          if e.z and (not me.z or e.z > me.z) then me.z = e.z end
        end
      end
      if type(it.o) == "table" and #it.o > 0 then
        m.o = m.o or {}
        local have, added = {}, false
        for _, x in ipairs(m.o) do have[x[1]] = true end
        for _, x in ipairs(it.o) do
          if x[1] and not have[x[1]] then
            m.o[#m.o + 1] = x
            have[x[1]] = true
            added = true
            st.obs = st.obs + 1
          end
        end
        if added then table.sort(m.o, function(a, b) return a[1] < b[1] end) end
      end
    end
  end
  -- scans
  r.scans = r.scans or {}
  local have = {}
  for _, sc in ipairs(r.scans) do have[tostring(sc.t) .. (sc.src or "")] = true end
  local added = false
  for _, sc in ipairs(o.scans or {}) do
    local key = tostring(sc.t) .. (sc.src or "")
    if sc.t and not have[key] then
      r.scans[#r.scans + 1] = sc
      have[key] = true
      added = true
    end
  end
  if added then table.sort(r.scans, function(a, b) return (a.t or 0) < (b.t or 0) end) end
  -- own trades (the other account's sales and purchases)
  if type(o.trades) == "table" then
    r.trades = r.trades or {}
    local function same(a, b)
      return a[2] == b[2] and a[4] == b[4] and a[5] == b[5] and math.abs((a[1] or 0) - (b[1] or 0)) < 900
        and tostring(a[3]):lower() == tostring(b[3]):lower()
    end
    local addedT = false
    for _, t in ipairs(o.trades) do
      local dup = false
      for _, m in ipairs(r.trades) do if same(m, t) then dup = true break end end
      if not dup then
        r.trades[#r.trades + 1] = t
        st.trades = st.trades + 1
        addedT = true
      end
    end
    if addedT then table.sort(r.trades, function(a, b) return (a[1] or 0) < (b[1] or 0) end) end
    r.tradeKeys = r.tradeKeys or {}
    for k, list in pairs(o.tradeKeys or {}) do
      local mine = r.tradeKeys[k]
      if not mine then mine = {}; r.tradeKeys[k] = mine end
      for _, ts in ipairs(list) do
        local dup = false
        for _, x in ipairs(mine) do if math.abs(x - ts) < 900 then dup = true break end end
        if not dup then mine[#mine + 1] = ts end
      end
    end
  end
  -- estimated sales: per item and day the bigger count (both accounts may have seen the same scans)
  if type(o.sold) == "table" then
    r.sold = r.sold or {}
    for id, days in pairs(o.sold) do
      local mine = r.sold[id]
      if not mine then
        r.sold[id] = days
        st.sold = st.sold + 1
      else
        for day, e in pairs(days) do
          local me = mine[day]
          if not me or (e.c or 0) > (me.c or 0) then mine[day] = e end
        end
      end
    end
  end
  -- the newest full scan is the one to compare the next scan against
  if type(o.snap) == "table" and o.snap.t and (not r.snap or not r.snap.t or o.snap.t > r.snap.t) then r.snap = o.snap end
end

-- root = this account's MarketHistoryDB, mine = this account's realm table, imports = { otherDB, ... }
local function mergeImports(root, mine, imports)
  local st = { accounts = 0, items = 0, obs = 0, trades = 0, sold = 0 }
  for _, other in ipairs(imports) do
    if type(other) == "table" and type(other.realms) == "table" then
      st.accounts = st.accounts + 1
      for rk, o in pairs(other.realms) do
        if type(o) == "table" then
          local target = mine
          if rk ~= "" and rk ~= "default" and root.realms[rk] ~= mine and GetRealmName and rk ~= GetRealmName() then
            root.realms[rk] = root.realms[rk] or { items = {}, scans = {} }
            target = root.realms[rk]
          end
          mergeRealm(target, o, st)
        end
      end
    end
  end
  return st
end
--END MERGE

local function mergeAccounts()
  local imp = MarketHistoryImportDB
  if type(imp) ~= "table" then return end
  MarketHistoryImportDB = nil -- saved empty at logout: merged once
  local list = {}
  for _, v in ipairs(imp) do list[#list + 1] = v end
  if imp.realms then list[#list + 1] = imp end -- a plain copied db
  if #list == 0 then return end
  local mine = db()
  local st = mergeImports(MarketHistoryDB, mine, list)
  print_(string.format("|cff00ff00MarketHistory:|r merged %d other account%s – %d new items, %d price records, %d trades, %d items with sales.",
    st.accounts, st.accounts == 1 and "" or "s", st.items, st.obs, st.trades, st.sold))
end

-- ================= COMMANDS =================
SLASH_MARKETHISTORY1 = "/mh"
SLASH_MARKETHISTORY2 = "/markethistory"
SlashCmdList["MARKETHISTORY"] = function(cmd)
  local raw = strtrim(cmd or "")
  local lower = raw:lower()
  if raw == "" or lower == "show" then
    toggleWindow()
  elseif lower == "graph" then
    toggleGraph()
  elseif lower == "status" then
    local items, nd, obs, scans, first = stats()
    print_(string.format("|cff00ff00MarketHistory|r: %d items, %d days, %d price records, %d scans%s – tooltip hook: %s",
      items, nd, obs, scans, first and (", since " .. date("%d.%m.%Y", first)) or "", MH.hook or "?"))
    print_("|cffffff00  /mh|r window   |cffffff00/mh Item Name|r history   |cffffff00/mh tooltip|r tooltip lines on/off")
    print_("|cffffff00  /mh minimap | minimaplock|r hide / lock the icon   |cffffff00/mh graph|r price graph")
    if MH.SalesStatus then MH.SalesStatus() end
  elseif lower == "tooltip" then
    MarketHistoryDB.noTooltip = not MarketHistoryDB.noTooltip or nil
    print_("|cffffff00MarketHistory: tooltip lines " .. (MarketHistoryDB.noTooltip and "off" or "on") .. ".|r")
  elseif lower == "minimap" then
    MarketHistoryDB.minimapHidden = not MarketHistoryDB.minimapHidden or nil
    if minimapBtn then minimapBtn:SetShown(not MarketHistoryDB.minimapHidden) end
  elseif lower == "minimaplock" then
    MarketHistoryDB.minimapLocked = not MarketHistoryDB.minimapLocked or nil
    print_("|cffffff00MarketHistory: minimap icon " .. (MarketHistoryDB.minimapLocked and "locked" or "unlocked") .. ".|r")
  elseif lower == "fullscan" then
    MarketHistoryDB.noFullScan = not MarketHistoryDB.noFullScan or nil
    print_("|cffffff00MarketHistory: save Auctionator's scans " .. (MarketHistoryDB.noFullScan and "off" or "on") .. ".|r")
  elseif lower == "scan" then
    MH.FullScan()
  elseif lower == "autoscan" then
    MarketHistoryDB.autoScan = not MarketHistoryDB.autoScan or nil
    print_("|cffffff00MarketHistory: automatic full scans " .. (MarketHistoryDB.autoScan and "on (every 5 min while the AH is open)" or "off") .. ".|r")
  elseif lower == "trades" then
    MH.ToggleTrades()
  elseif lower == "mail" then
    MH.DumpMail()
  elseif lower == "debug" then
    MarketHistoryDB.debug = not MarketHistoryDB.debug or nil
    print_("|cffffff00MarketHistory debug: " .. (MarketHistoryDB.debug and "on" or "off") .. "|r")
  else
    createWindow()
    showItem(raw)
  end
end

-- ================= EVENTS =================
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
  db()
  MH.hook = hookTooltips()
  createWindow()
  createMinimapButton()
  -- the other addons' saved prices are loaded by now; copy them in a moment later
  C_Timer.After(3, function() pcall(importKnown) end)
  -- data of your other accounts (MergeAccounts.bat)
  local ok, err = pcall(mergeAccounts)
  if not ok then print_("|cffff0000MarketHistory merge error:|r " .. tostring(err)) end
  pcall(hookAuctionator)
end)
