-- QuickBuy (WoW Forever) by Slanoth83
-- Spam one button (or a key) to buy the cheapest auctions of an item under your max unit price.
-- Searching runs by itself; every purchase needs its own click / key press, because the game
-- only lets PlaceAuctionBid run from a real hardware event.
--
-- Click the coin button beside the AH, add an item with a max price per unit, select it,
-- then click BUY (or the key bound in Key Bindings > AddOns > QuickBuy) again and again.
-- /qb = show / hide, /qb buy = same as the BUY button (usable in a macro), /qb reset = reset counters

local ADDON_NAME = ...
local db
local ahOpen = false
local panel, buyBtn, rows, statusText, totalText, nameBox, maxBox, budgetBox, ahBtn
local refresh -- defined in the UI part

local PAGE_SIZE = 50
local QUERY_TIMEOUT = 5
local BUY_TIMEOUT = 2.5

-- ================= HELPERS =================
local function msg(t) print("|cff33ff99QuickBuy:|r " .. t) end

local function money(c)
  c = math.floor((c or 0) + 0.5)
  local g, s, cp = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  local out = {}
  if g > 0 then out[#out + 1] = g .. "|cffffd700g|r" end
  if s > 0 then out[#out + 1] = s .. "|cffc7c7cfs|r" end
  if cp > 0 or #out == 0 then out[#out + 1] = cp .. "|cffeda55fc|r" end
  return table.concat(out, " ")
end

-- "5s10c", "1g 2s", "510c" -> copper. A plain number is silver (plainUnit 100) or gold (10000).
local function parseMoney(text, plainUnit)
  if not text then return nil end
  local s = text:lower():gsub("%s+", ""):gsub(",", ".")
  if s == "" then return nil end
  local g, sv, c = s:match("([%d%.]+)g"), s:match("([%d%.]+)s"), s:match("([%d%.]+)c")
  if g or sv or c then
    return math.floor((tonumber(g) or 0) * 10000 + (tonumber(sv) or 0) * 100 + (tonumber(c) or 0) + 0.5)
  end
  local n = tonumber(s)
  if n then return math.floor(n * (plainUnit or 100) + 0.5) end
  return nil
end

local function selected() return db and db.items[db.sel] end
local linkIds = {} -- [lower item name] = item ID, from shift-clicked / dragged links

-- ================= SCAN + BUY STATE =================
-- Two AH systems are supported:
--   modern (C_AuctionHouse, WoW Forever): stackable goods are "commodities" – one purchase buys the
--     N cheapest units: click 1 = ask the price (StartCommoditiesPurchase), click 2 = confirm.
--     Other items: one click buys one auction (PlaceBid).
--   legacy (QueryAuctionItems): pages of 50, one click buys one auction (PlaceAuctionBid).
-- phase: idle | resolving | scanning | ready | pricing | confirm | buying | done
local st = { phase = "idle", page = 0, token = 0, item = nil, hit = nil, waiting = false,
             lastBuy = nil, moneyBefore = 0, retries = 0, skippedMoney = false, skippedBudget = false,
             backend = nil, id = nil, key = nil, commodity = nil, confirm = nil, more = 0 }

local function reset(phase)
  st.token = st.token + 1
  st.phase = phase or "idle"
  st.waiting, st.hit, st.lastBuy, st.confirm = false, nil, nil, nil
  st.page, st.retries, st.more = 0, 0, 0
  st.key, st.commodity = nil, nil
end

local function AH() return C_AuctionHouse end
local function detectBackend()
  if C_AuctionHouse and C_AuctionHouse.SendSearchQuery then return "modern" end
  if QueryAuctionItems and PlaceAuctionBid then return "legacy" end
  return nil
end

local function limitLeft() -- copper we may still spend (money and budget)
  local left = GetMoney()
  if db.budget > 0 then left = math.min(left, db.budget - db.spent) end
  return math.max(left, 0)
end

local function priceSorts()
  local p = Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price or 0
  return { { sortOrder = p, reverseSort = false } }
end

local function itemIdFromName(name)
  local _, link = GetItemInfo(name)
  return link and tonumber(link:match("item:(%d+)"))
end

local sendQuery, processPage, research

-- after this many seconds without an answer, ask again (3 times), then give up
local function armTimeout(tok)
  C_Timer.After(QUERY_TIMEOUT, function()
    if tok ~= st.token or not st.waiting then return end
    st.waiting = false
    st.retries = st.retries + 1
    if st.retries > 3 then
      msg("the AH did not answer. Click again to search again.")
      reset("idle")
      if refresh then refresh() end
    else
      sendQuery()
    end
  end)
end

-- ---------- legacy ----------
local function pageHit()
  local item = st.item
  if not item then return nil, false end
  local n = GetNumAuctionItems("list") or 0
  local want = item.name:lower()
  local me = UnitName("player")
  local left = limitLeft()
  local best, incomplete = nil, false
  st.skippedMoney, st.skippedBudget = false, false
  for i = 1, n do
    local name, _, count, _, _, _, _, _, _, buyout, _, _, _, owner = GetAuctionItemInfo("list", i)
    if not name then
      incomplete = true
    elseif name:lower() == want and buyout and buyout > 0 and count and count > 0 and owner ~= me then
      local unit = buyout / count
      if unit <= item.max + 0.001 then
        if buyout > left then
          if buyout > GetMoney() then st.skippedMoney = true else st.skippedBudget = true end
        elseif not best or unit < best.unit then
          best = { i = i, name = name, count = count, buyout = buyout, unit = unit }
        end
      end
    end
  end
  return best, incomplete
end

-- ---------- modern ----------
-- commodities: how many units are under the max price (the N cheapest), and what they cost
local function commodityHit()
  local A, item, id = AH(), st.item, st.id
  local n = A.GetNumCommoditySearchResults(id) or 0
  local left = limitLeft()
  local qty, cost, cut = 0, 0, false
  st.skippedMoney, st.skippedBudget = false, false
  for i = 1, n do
    local r = A.GetCommoditySearchResultInfo(id, i)
    if r then
      if r.unitPrice > item.max + 0.001 then cut = true break end
      local avail = (r.quantity or 0) - (r.numOwnerItems or 0)
      if avail > 0 then
        local can = math.min(avail, math.floor((left - cost) / r.unitPrice))
        if can < avail then
          if GetMoney() - cost < avail * r.unitPrice then st.skippedMoney = true else st.skippedBudget = true end
        end
        if can > 0 then qty, cost = qty + can, cost + can * r.unitPrice end
        if can < avail then cut = true break end
      end
    end
  end
  -- every listed row was under the max: there may be more rows to load
  local needMore = not cut and A.HasFullCommoditySearchResults and not A.HasFullCommoditySearchResults(id)
  if qty > 0 then
    return { commodity = true, name = item.name, count = qty, buyout = cost, unit = cost / qty }, needMore
  end
  return nil, needMore
end

-- other items: the cheapest single auction under the max
local function itemHit()
  local A, item, key = AH(), st.item, st.key
  local n = A.GetNumItemSearchResults(key) or 0
  local left = limitLeft()
  local best
  st.skippedMoney, st.skippedBudget = false, false
  for i = 1, n do
    local r = A.GetItemSearchResultInfo(key, i)
    local buyout = r and r.buyoutAmount
    if buyout and buyout > 0 and not r.containsOwnerItem and (r.quantity or 0) > 0 then
      local unit = buyout / r.quantity
      if unit <= item.max + 0.001 then
        if buyout > left then
          if buyout > GetMoney() then st.skippedMoney = true else st.skippedBudget = true end
        elseif not best or unit < best.unit then
          best = { auctionID = r.auctionID, name = item.name, count = r.quantity, buyout = buyout, unit = unit }
        end
      end
    end
  end
  local needMore = not best and A.HasFullItemSearchResults and not A.HasFullItemSearchResults(key)
  return best, needMore
end

local function modernEvaluate()
  if not st.item or not ahOpen then return end
  local hit, needMore
  if st.commodity then hit, needMore = commodityHit() else hit, needMore = itemHit() end
  if needMore and st.more < 10 then
    st.more = st.more + 1
    st.waiting = true
    local tok = st.token
    if st.commodity then AH().RequestMoreCommoditySearchResults(st.id)
    else AH().RequestMoreItemSearchResults(st.key) end
    armTimeout(tok)
    return
  end
  st.retries = 0
  st.hit = hit
  st.phase = hit and "ready" or "done"
  refresh()
end

-- find the item ID from the AH by name (browse search), when the game doesn't know it yet
local function modernResolve()
  local A = AH()
  st.phase = "resolving"
  st.token = st.token + 1
  local tok = st.token
  refresh()
  local function try()
    if tok ~= st.token or not ahOpen then return end
    if A.IsThrottledMessageSystemReady and not A.IsThrottledMessageSystemReady() then C_Timer.After(0.2, try) return end
    st.waiting = true
    A.SendBrowseQuery({ searchString = st.item.name, sorts = priceSorts(), filters = {}, itemClassFilters = {} })
    armTimeout(tok)
  end
  try()
end

local function onBrowseResults()
  if st.phase ~= "resolving" or not st.waiting then return end
  st.waiting = false
  local want = st.item.name:lower()
  for _, r in ipairs(AH().GetBrowseResults() or {}) do
    local key = r.itemKey
    local n
    if key then
      local ok, info = pcall(AH().GetItemKeyInfo, key)
      n = ok and info and info.itemName
      if not n and key.itemID then n = GetItemInfo(key.itemID) end
    end
    if n and n:lower() == want then
      st.item.id = key.itemID
      st.id = key.itemID
      sendQuery()
      return
    end
  end
  st.hit = nil
  st.phase = "done"
  refresh()
end

local function modernSend()
  local A = AH()
  local id = st.item.id or itemIdFromName(st.item.name)
  if not id then modernResolve() return end
  st.item.id, st.id = id, id
  if not st.key then st.key = A.MakeItemKey(id) end
  -- commodity or not: the answer tells (COMMODITY_ or ITEM_SEARCH_RESULTS_UPDATED)
  st.waiting = true
  st.more = 0
  A.SendSearchQuery(st.key, priceSorts(), false)
end

-- ---------- both ----------
function sendQuery()
  if not st.item then return end
  st.phase = "scanning"
  st.waiting = false
  st.token = st.token + 1
  local tok = st.token
  if refresh then refresh() end
  local function try()
    if tok ~= st.token or not ahOpen then return end
    if st.backend == "modern" then
      local A = AH()
      if A.IsThrottledMessageSystemReady and not A.IsThrottledMessageSystemReady() then C_Timer.After(0.2, try) return end
      modernSend()
      if st.phase == "scanning" then armTimeout(tok) end
    elseif CanSendAuctionQuery and CanSendAuctionQuery() then
      st.waiting = true
      QueryAuctionItems(st.item.name, nil, nil, st.page, false, nil, false, true, nil)
      armTimeout(tok)
    else
      C_Timer.After(0.2, try)
    end
  end
  try()
end

function research() -- look again, from the start (after a purchase or an error)
  st.page = 0
  sendQuery()
end

function processPage(tries) -- legacy: read the loaded page
  tries = tries or 0
  if not st.item or not ahOpen then return end
  local hit, incomplete = pageHit()
  if not hit and incomplete and tries < 3 then
    C_Timer.After(0.3, function() processPage(tries + 1) end)
    return
  end
  st.retries = 0
  st.hit = hit
  if hit then
    st.phase = "ready"
    refresh()
    return
  end
  local _, total = GetNumAuctionItems("list")
  total = total or 0
  if (st.page + 1) * PAGE_SIZE < total then
    st.page = st.page + 1
    sendQuery()
  else
    st.phase = "done"
    refresh()
  end
end

local function startScan(item)
  if QuickBuy_CancelCommodity then QuickBuy_CancelCommodity() end
  reset("scanning")
  st.item = item
  st.id = item.id
  st.backend = detectBackend()
  if not st.backend then
    msg("this client has no known Auction House functions.")
    reset("idle")
    return
  end
  sendQuery()
end

local function afterBuyTimeout()
  st.token = st.token + 1
  local tok = st.token
  C_Timer.After(BUY_TIMEOUT, function()
    if tok == st.token and (st.phase == "buying" or st.phase == "pricing") then research() end
  end)
end

-- The BUY button, the key binding and /qb buy all come here (a hardware event each time).
function QuickBuy_Click()
  if not db then return end
  if not ahOpen then msg("open the Auction House first."); return end
  local item = selected()
  if not item then msg("add an item and select it first."); return end
  if st.item ~= item then startScan(item); return end
  local ph = st.phase
  if ph == "scanning" or ph == "resolving" or ph == "buying" or ph == "pricing" then return end -- wait

  if ph == "confirm" and st.confirm then
    -- modern commodity, price known and checked: buy
    local c = st.confirm
    -- last check right before buying: price per unit, gold and budget
    if c.qty <= 0 or c.total / c.qty > st.item.max + 0.001 or c.total > limitLeft() then
      QuickBuy_CancelCommodity()
      st.confirm = nil
      msg("|cffff5050price over your max or not enough gold / budget – NOT bought.|r")
      startScan(item)
      return
    end
    st.confirm = nil
    st.phase = "buying"
    st.lastBuy = { count = c.qty, buyout = c.total, commodity = true }
    st.moneyBefore = GetMoney()
    AH().ConfirmCommoditiesPurchase(st.id, c.qty)
    refresh()
    afterBuyTimeout()
    return
  end

  if ph == "ready" and st.hit then
    local h = st.hit
    if st.backend == "modern" then
      if h.commodity then
        -- step 1: ask the server for the exact price of these units
        st.phase = "pricing"
        st.pricingQty = h.count
        AH().StartCommoditiesPurchase(st.id, h.count)
        refresh()
        afterBuyTimeout()
      else
        st.phase = "buying"
        st.lastBuy = h
        st.moneyBefore = GetMoney()
        AH().PlaceBid(h.auctionID, h.buyout)
        refresh()
        afterBuyTimeout()
      end
      return
    end
    -- legacy
    local lh = pageHit() -- check again right before buying: the list may have changed
    if not lh then sendQuery(); return end
    st.phase = "buying"
    st.lastBuy = lh
    st.moneyBefore = GetMoney()
    PlaceAuctionBid("list", lh.i, lh.buyout)
    refresh()
    afterBuyTimeout()
    return
  end
  startScan(item) -- idle or done: search again
end

-- ================= UI =================
local ROWS = 8
local scroll = 0

local function setPanelShown(show)
  if not panel then return end
  if show then
    panel:ClearAllPoints()
    if ahBtn and ahBtn:IsShown() then
      panel:SetPoint("TOPLEFT", ahBtn, "TOPRIGHT", 6, 0)
    else
      panel:SetPoint("CENTER")
    end
    panel:Show()
  else
    panel:Hide()
  end
  db.open = show and true or false
end

function refresh()
  if not panel then return end
  local items = db.items
  if scroll > math.max(0, #items - ROWS) then scroll = math.max(0, #items - ROWS) end
  for r = 1, ROWS do
    local row, idx = rows[r], r + scroll
    local it = items[idx]
    if it then
      row.idx = idx
      row.name:SetText(it.name)
      row.price:SetText(money(it.max))
      row.sel:SetShown(idx == db.sel)
      row:Show()
    else
      row:Hide()
    end
  end

  local item = selected()
  local t, r, g, b = "", 1, 0.82, 0
  local enable = ahOpen and item ~= nil
  if not item then
    t = "Select an item"
  elseif not ahOpen then
    t = "Open the Auction House"
  elseif st.item ~= item or st.phase == "idle" then
    t = "Search: " .. item.name .. "\nunder " .. money(item.max)
  elseif st.phase == "scanning" or st.phase == "resolving" then
    t = st.backend == "legacy" and ("Searching... page " .. (st.page + 1)) or "Searching..."
    r, g, b = 0.7, 0.7, 0.7
  elseif st.phase == "buying" then
    t = "Buying..."
    r, g, b = 0.7, 0.7, 0.7
  elseif st.phase == "pricing" then
    t = "Checking the price..."
    r, g, b = 0.7, 0.7, 0.7
  elseif st.phase == "confirm" and st.confirm then
    local c = st.confirm
    t = "CONFIRM " .. c.qty .. " x " .. item.name .. "\n@ " .. money(c.total / c.qty) .. "  (" .. money(c.total) .. ")"
    r, g, b = 0.2, 1, 0.2
  elseif st.phase == "ready" and st.hit then
    local h = st.hit
    t = (h.commodity and "PRICE " or "BUY ") .. h.count .. " x " .. h.name .. "\n@ " .. money(h.unit) .. "  (" .. money(h.buyout) .. ")"
    r, g, b = 0.2, 1, 0.2
  elseif st.phase == "done" then
    if st.skippedBudget then t = "Budget used up\n(click: search again)"
    elseif st.skippedMoney then t = "Not enough gold\n(click: search again)"
    else t = "None under " .. money(item.max) .. "\n(click: search again)" end
    r, g, b = 1, 0.4, 0.4
  end
  buyBtn.text:SetText(t)
  buyBtn.text:SetTextColor(r, g, b)
  buyBtn:SetEnabled(enable)

  totalText:SetText("Bought: " .. db.boughtCount .. " pcs, " .. money(db.spent) ..
    (db.budget > 0 and ("  /  budget " .. money(db.budget)) or ""))
end

local function addItem()
  local name = strtrim(nameBox:GetText() or "")
  local max = parseMoney(maxBox:GetText(), 100)
  if name == "" then msg("write the item name (or shift-click an item into the box)."); return end
  if not max or max <= 0 then msg("write the max price per unit, e.g. 5s10c, 1g2s or 5.1 (= silver)."); return end
  for i, it in ipairs(db.items) do
    if it.name:lower() == name:lower() then
      it.name, it.max = name, max
      it.id = it.id or linkIds[name:lower()]
      db.sel = i
      if st.item == it then reset("idle") end
      refresh()
      return
    end
  end
  table.insert(db.items, { name = name, max = max, id = linkIds[name:lower()] })
  db.sel = #db.items
  refresh()
end

local function makeBox(parent, w)
  local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  e:SetSize(w, 20)
  e:SetAutoFocus(false)
  e:SetScript("OnEscapePressed", e.ClearFocus)
  e:SetScript("OnEnterPressed", function(self) self:ClearFocus(); addItem() end)
  return e
end

local function createUI()
  panel = CreateFrame("Frame", "QuickBuyFrame", UIParent, "BackdropTemplate")
  panel:SetSize(240, 380)
  panel:SetFrameStrata("HIGH")
  panel:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  panel:SetBackdropColor(0.06, 0.06, 0.06, 0.95)
  panel:SetMovable(true)
  panel:EnableMouse(true)
  panel:RegisterForDrag("LeftButton")
  panel:SetScript("OnDragStart", panel.StartMoving)
  panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
  panel:Hide()

  local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 10, -10)
  title:SetText("QuickBuy")
  local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 2, 2)
  close:SetScript("OnClick", function() setPanelShown(false) end)

  -- "?" help button
  local HELP = {
    "Buys the cheapest auctions of an item under your max price per unit. Searching runs by itself; every purchase needs its own click or key press (the game allows buying only from a real click).",
    "#Add an item",
    "Shift-click an item (bags, AH list, chat) or drag it onto the Item box, or type its name. Write the max price per unit (5s10c, 1g2s or 5.1 = silver) and press Enter or Add / Save.",
    "List: left click = select (and edit), right click = remove, mouse wheel = scroll.",
    "#Buying - click the big button again and again",
    "Search -> |cff40ff40PRICE|r (stackable goods: the N cheapest units under your max) -> |cff40ff40CONFIRM|r = buy.",
    "Other items (gear etc.): |cff40ff40BUY|r = one auction per click, at its listed buyout.",
    "\"None under ...\" = nothing cheap enough listed. Click to search again.",
    "#Safety",
    "Before CONFIRM and again right before buying, the server's exact price is checked. If it is above your max, or your gold / budget is not enough, the purchase is cancelled: |cffff5050NOT bought|r (red line in chat) and it searches again.",
    "Your own auctions are never bought. Extra clicks while it is searching or buying do nothing.",
    "#Budget",
    "Budget in gold = the most this counter may spend (0 = no limit). Reset counter = start again from 0.",
    "#Key and commands",
    "Key: Key Bindings > AddOns > QuickBuy > Buy next cheap auction - then just press the key.",
    "/qb - window   /qb buy - same as the big button (macro)   /qb reset - reset the counter",
  }
  local helpBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  helpBtn:SetSize(22, 18)
  helpBtn:SetPoint("RIGHT", close, "LEFT", -2, 0)
  helpBtn:SetText("?")
  helpBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:SetText("QuickBuy - help", 1, 0.82, 0)
    for _, l in ipairs(HELP) do
      if l:sub(1, 1) == "#" then GameTooltip:AddLine(" "); GameTooltip:AddLine(l:sub(2), 1, 1, 1)
      else GameTooltip:AddLine(l, 0.85, 0.85, 0.85, true) end
    end
    GameTooltip:Show()
  end)
  helpBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  local l1 = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  l1:SetPoint("TOPLEFT", 12, -32)
  l1:SetText("Item (shift-click or drag an item)")
  nameBox = makeBox(panel, 210)
  nameBox:SetPoint("TOPLEFT", 16, -44)

  local l2 = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  l2:SetPoint("TOPLEFT", 12, -68)
  l2:SetText("Max price / unit (5s10c, 5.1 = silver)")
  maxBox = makeBox(panel, 120)
  maxBox:SetPoint("TOPLEFT", 16, -80)

  local add = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  add:SetSize(84, 22)
  add:SetPoint("LEFT", maxBox, "RIGHT", 6, 0)
  add:SetText("Add / Save")
  add:SetScript("OnClick", addItem)

  -- item list
  rows = {}
  for r = 1, ROWS do
    local row = CreateFrame("Button", nil, panel)
    row:SetSize(216, 16)
    row:SetPoint("TOPLEFT", 12, -106 - (r - 1) * 17)
    row.sel = row:CreateTexture(nil, "BACKGROUND")
    row.sel:SetAllPoints()
    row.sel:SetColorTexture(0.2, 0.6, 1, 0.3)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.name:SetPoint("LEFT", 2, 0)
    row.name:SetWidth(130)
    row.name:SetJustifyH("LEFT")
    row.price = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.price:SetPoint("RIGHT", -2, 0)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function(self, button)
      local it = db.items[self.idx]
      if not it then return end
      if button == "RightButton" then
        if st.item == it then reset("idle"); st.item = nil end
        table.remove(db.items, self.idx)
        if db.sel > #db.items then db.sel = #db.items end
      else
        db.sel = self.idx
        nameBox:SetText(it.name)
        maxBox:SetText((math.floor(it.max / 100) > 0 and (math.floor(it.max / 100) .. "s") or "") ..
          ((it.max % 100 > 0) and ((it.max % 100) .. "c") or ""))
      end
      refresh()
    end)
    row:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine("Left click: select (and edit)", 1, 1, 1)
      GameTooltip:AddLine("Right click: remove", 1, 1, 1)
      GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rows[r] = row
  end
  panel:EnableMouseWheel(true)
  panel:SetScript("OnMouseWheel", function(_, d)
    scroll = math.max(0, math.min(math.max(0, #db.items - ROWS), scroll - d))
    refresh()
  end)

  local l3 = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  l3:SetPoint("TOPLEFT", 12, -250)
  l3:SetText("Budget in gold (0 = no limit)")
  budgetBox = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
  budgetBox:SetSize(80, 20)
  budgetBox:SetPoint("TOPLEFT", 16, -262)
  budgetBox:SetAutoFocus(false)
  local function saveBudget(self)
    self:ClearFocus()
    db.budget = parseMoney(self:GetText(), 10000) or 0
    self:SetText(db.budget > 0 and tostring(db.budget / 10000) or "0")
    refresh()
  end
  budgetBox:SetScript("OnEnterPressed", saveBudget)
  budgetBox:SetScript("OnEditFocusLost", saveBudget)
  budgetBox:SetScript("OnEscapePressed", budgetBox.ClearFocus)
  budgetBox:SetText(db.budget > 0 and tostring(db.budget / 10000) or "0")

  local rs = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  rs:SetSize(110, 22)
  rs:SetPoint("LEFT", budgetBox, "RIGHT", 10, 0)
  rs:SetText("Reset counter")
  rs:SetScript("OnClick", function() db.spent, db.boughtCount = 0, 0; refresh() end)

  -- the big button
  buyBtn = CreateFrame("Button", "QuickBuyBuyButton", panel, "UIPanelButtonTemplate")
  buyBtn:SetSize(216, 52)
  buyBtn:SetPoint("TOPLEFT", 12, -292)
  buyBtn:RegisterForClicks("LeftButtonUp")
  buyBtn:SetScript("OnClick", function() QuickBuy_Click() end)
  buyBtn.text = buyBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  buyBtn.text:SetPoint("CENTER")
  buyBtn.text:SetWidth(206)
  buyBtn:SetText("")

  totalText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  totalText:SetPoint("TOPLEFT", 12, -352)
  totalText:SetWidth(216)
  totalText:SetJustifyH("LEFT")

  -- shift-click an item (bags, AH list, chat) while the QuickBuy window is open: it goes to
  -- the item box. The AH's own search box keeps its old text.
  local function takeLink(link)
    if not (panel:IsShown() and type(link) == "string") then return end
    local n = link:match("|h%[(.-)%]|h") or link:match("%[(.-)%]")
    if not n then return end
    local id = tonumber(link:match("item:(%d+)"))
    if id then linkIds[n:lower()] = id end
    nameBox:SetText(n)
    maxBox:SetFocus()
    maxBox:HighlightText()
  end
  -- the AH search box (BrowseName) text you typed yourself, put back after a shift-click
  local browseText = ""
  local browseHooked = false
  local function hookBrowse()
    if browseHooked or not (BrowseName and BrowseName.HookScript) then return end
    browseHooked = true
    browseText = BrowseName:GetText() or ""
    BrowseName:HookScript("OnTextChanged", function(self, userInput)
      if userInput then browseText = self:GetText() or "" end
    end)
  end
  QuickBuy_HookBrowse = hookBrowse
  local busy = false
  local function onLink(link)
    if busy or not panel:IsShown() then return end
    busy = true
    takeLink(link)
    hookBrowse()
    if BrowseName and BrowseName.SetText then BrowseName:SetText(browseText) end
    busy = false
  end
  if HandleModifiedItemClick then
    hooksecurefunc("HandleModifiedItemClick", function(link)
      if IsShiftKeyDown and IsShiftKeyDown() then onLink(link) end
    end)
  end
  if ChatEdit_InsertLink then
    hooksecurefunc("ChatEdit_InsertLink", function(link) onLink(link) end)
  end
  -- drag an item from your bags onto the item box
  nameBox:SetScript("OnReceiveDrag", function()
    local kind, _, link = GetCursorInfo()
    if kind == "item" and link then ClearCursor(); takeLink(link) end
  end)
  nameBox:SetScript("OnMouseDown", function(self)
    local kind, _, link = GetCursorInfo()
    if kind == "item" and link then ClearCursor(); takeLink(link) end
  end)

  refresh()
end

-- small coin button beside the AH (below the Writs / Crates / Graph / Scan buttons)
local function positionAHButton()
  ahBtn:ClearAllPoints()
  local ahf = (AuctionHouseFrame and AuctionHouseFrame:IsShown() and AuctionHouseFrame)
    or (AuctionFrame and AuctionFrame:IsShown() and AuctionFrame)
  if ahf then ahBtn:SetPoint("TOPLEFT", ahf, "TOPRIGHT", 4, -270)
  else ahBtn:SetPoint("TOP", UIParent, "TOP", 0, -390) end
end

local function createAHButton()
  if ahBtn then return end
  ahBtn = CreateFrame("Button", "QuickBuyAHButton", UIParent, "BackdropTemplate")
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
  icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_02")
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  ahBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  local label = ahBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  label:SetPoint("TOP", ahBtn, "BOTTOM", 0, -1)
  label:SetText("Buy")
  ahBtn:SetScript("OnClick", function() setPanelShown(not panel:IsShown()) end)
  ahBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("QuickBuy")
    GameTooltip:AddLine("Click: open / close", 1, 1, 1)
    GameTooltip:AddLine("Key: Key Bindings > AddOns > QuickBuy", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  ahBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  ahBtn:Hide()
end

-- ================= EVENTS =================
BINDING_HEADER_QUICKBUY = "QuickBuy"
BINDING_NAME_QUICKBUY_BUY = "Buy next cheap auction"

local f = CreateFrame("Frame")
for _, e in ipairs({ "ADDON_LOADED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
  "AUCTION_ITEM_LIST_UPDATE", "PLAYER_MONEY", "UI_ERROR_MESSAGE",
  "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
  "COMMODITY_SEARCH_RESULTS_UPDATED", "COMMODITY_SEARCH_RESULTS_ADDED",
  "ITEM_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_ADDED",
  "COMMODITY_PRICE_UPDATED", "COMMODITY_PRICE_UNAVAILABLE",
  "COMMODITY_PURCHASE_SUCCEEDED", "COMMODITY_PURCHASE_FAILED",
  "AUCTION_HOUSE_PURCHASE_COMPLETED", "AUCTION_HOUSE_SHOW_ERROR" }) do
  pcall(f.RegisterEvent, f, e)
end

-- read modern search results a moment after the last update event
local evalTok = 0
local function evaluateSoon(commodity)
  st.commodity = commodity
  st.waiting = false
  evalTok = evalTok + 1
  local my, tok = evalTok, st.token
  C_Timer.After(0.15, function()
    if my == evalTok and tok == st.token then modernEvaluate() end
  end)
end

local function cancelCommodity()
  if st.backend == "modern" and (st.phase == "pricing" or st.phase == "confirm") and AH().CancelCommoditiesPurchase then
    pcall(AH().CancelCommoditiesPurchase)
  end
end
QuickBuy_CancelCommodity = cancelCommodity

local function searchAgainSoon()
  st.phase = "scanning"
  st.token = st.token + 1
  local tok = st.token
  refresh()
  C_Timer.After(0.4, function() if tok == st.token then research() end end)
end

f:SetScript("OnEvent", function(_, event, a1, a2)
  if event == "ADDON_LOADED" then
    if a1 ~= ADDON_NAME then return end
    QuickBuyDB = QuickBuyDB or {}
    db = QuickBuyDB
    db.items = db.items or {}
    db.sel = db.sel or 1
    db.budget = db.budget or 0
    db.spent = db.spent or 0
    db.boughtCount = db.boughtCount or 0
    createUI()
    return
  end
  if not db then return end

  if event == "AUCTION_HOUSE_SHOW" then
    ahOpen = true
    if not detectBackend() then msg("this client has no known Auction House functions, QuickBuy can't work here.") end
    if QuickBuy_HookBrowse then QuickBuy_HookBrowse() end
    createAHButton()
    positionAHButton()
    ahBtn:Show()
    C_Timer.After(0.1, positionAHButton)
    if db.open then C_Timer.After(0.15, function() setPanelShown(true) end) end
    reset("idle")
    st.item = nil
    refresh()
  elseif event == "AUCTION_HOUSE_CLOSED" then
    cancelCommodity()
    ahOpen = false
    reset("idle")
    st.item = nil
    if ahBtn then ahBtn:Hide() end
    if panel and panel:IsShown() then panel:Hide() end -- db.open stays, it opens again with the AH
    refresh()

  -- ---------- modern AH ----------
  elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
    if st.backend == "modern" and st.phase == "resolving" then
      local tok = st.token
      C_Timer.After(0.3, function() if tok == st.token then onBrowseResults() end end)
    end
  elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" or event == "COMMODITY_SEARCH_RESULTS_ADDED" then
    if st.backend == "modern" and st.item and a1 == st.id
       and (st.phase == "scanning" or st.phase == "ready" or st.phase == "done") then
      evaluateSoon(true)
    end
  elseif event == "ITEM_SEARCH_RESULTS_UPDATED" or event == "ITEM_SEARCH_RESULTS_ADDED" then
    if st.backend == "modern" and st.item and type(a1) == "table" and a1.itemID == st.id
       and (st.phase == "scanning" or st.phase == "ready" or st.phase == "done") then
      evaluateSoon(false)
    end
  elseif event == "COMMODITY_PRICE_UPDATED" then
    -- the server tells the exact price of the units asked (and again if it changes before buying).
    -- Bought only when the price per unit is at most your max and you have the gold / budget.
    local ph = st.phase
    if ph ~= "pricing" and ph ~= "confirm" and ph ~= "buying" then return end
    local qty = (st.confirm and st.confirm.qty) or st.pricingQty or 0
    local total = tonumber(a2) or 0
    local ok = qty > 0 and total > 0 and total / qty <= st.item.max + 0.001 and total <= limitLeft()
    if ok and ph ~= "buying" then
      st.confirm = { qty = qty, total = total }
      st.phase = "confirm"
      st.token = st.token + 1 -- the pricing timeout is not needed any more
      refresh()
    elseif not ok then
      if ph == "buying" then st.phase = "confirm" end -- so the purchase can be cancelled
      cancelCommodity()
      st.confirm, st.lastBuy = nil, nil
      msg("|cffff5050price went up to " .. money(qty > 0 and total / qty or 0) .. " each (max " ..
        money(st.item.max) .. ") – NOT bought, searching again.|r")
      searchAgainSoon()
    end
  elseif event == "COMMODITY_PRICE_UNAVAILABLE" then
    if st.phase == "pricing" then
      msg("the price is not available any more – searching again.")
      searchAgainSoon()
    end
  elseif event == "COMMODITY_PURCHASE_SUCCEEDED" or event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
    if st.phase == "buying" then searchAgainSoon() end
  elseif event == "COMMODITY_PURCHASE_FAILED" or event == "AUCTION_HOUSE_SHOW_ERROR" then
    if st.phase == "buying" or st.phase == "pricing" or st.phase == "confirm" then
      msg("purchase failed – searching again.")
      st.lastBuy = nil
      searchAgainSoon()
    end

  -- ---------- legacy AH ----------
  elseif event == "AUCTION_ITEM_LIST_UPDATE" then
    if st.backend ~= "legacy" or not st.item then return end
    if st.waiting then
      st.waiting = false
      local tok = st.token
      C_Timer.After(0.1, function() if tok == st.token then processPage() end end)
    elseif st.phase == "buying" then
      st.phase = "scanning"
      st.token = st.token + 1
      local tok = st.token
      C_Timer.After(0.1, function() if tok == st.token then processPage() end end) -- same page again
    elseif st.phase == "ready" then
      -- the list changed by something else (another search): check that the hit is still there
      local h, incomplete = pageHit()
      if h then st.hit = h
      elseif not incomplete then reset("idle") end
      refresh()
    end

  -- ---------- both ----------
  elseif event == "PLAYER_MONEY" then
    local b = st.lastBuy
    if b and GetMoney() <= st.moneyBefore - b.buyout + 1 then
      db.spent = db.spent + b.buyout
      db.boughtCount = db.boughtCount + b.count
      st.lastBuy = nil
      if st.backend == "modern" and st.phase == "buying" and not b.commodity then searchAgainSoon() end
      refresh()
    end
  elseif event == "UI_ERROR_MESSAGE" then
    if (st.phase == "buying" or st.phase == "pricing") and st.item then
      local text = type(a2) == "string" and a2 or (type(a1) == "string" and a1) or "error"
      msg("purchase failed: " .. text)
      st.lastBuy = nil
      cancelCommodity()
      searchAgainSoon()
    end
  end
end)

SLASH_QUICKBUY1 = "/qb"
SLASH_QUICKBUY2 = "/quickbuy"
SlashCmdList.QUICKBUY = function(text)
  text = (text or ""):lower()
  if text == "buy" then
    QuickBuy_Click()
  elseif text == "reset" then
    db.spent, db.boughtCount = 0, 0
    refresh()
    msg("counter reset.")
  else
    setPanelShown(not panel:IsShown())
  end
end
