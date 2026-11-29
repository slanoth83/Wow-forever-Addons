-- PortalBot (WoW Forever / Midnight client, interface 16001)
-- Ported from the WotLK 3.3.5 (Warmane) version.
--
-- Portal macro on your action bar:   /click PortalBotButton
--   (if nothing happens, use:        /click PortalBotButton LeftButton 1 )
-- Advert macro on your action bar:   /pb ad
--   (the modern client only lets YELL/SAY go out on a key press or click)

local ADDON_NAME = ...

-- ================= CONFIG =================
local PRICE_COPPER    = 20000 -- 2g
local LEAVE_DELAY     = 30    -- leave party this many seconds after opening the portal
local INVITE_TIMEOUT  = 15    -- give up if our invite isn't accepted in time
local PAYMENT_TIMEOUT = 60    -- leave party if not paid in time (no message)

-- Whisper keywords that start a sale
local KEYWORDS = { "portal", "teleport", "tp" }

-- Advertising (sent only when you press the Ad button or run /pb ad)
local AD_INTERVAL = 120 -- minimum seconds between adverts
local AD_CHANNEL  = "YELL"
-- {LIST} = portals you actually know, {PRICE} = price
local AD_TEMPLATES = {
  "Mage portals: {LIST} – {PRICE}. Whisper 'portal'",
  "Fast portals: {LIST} – {PRICE}!",
  "Need a portal? {LIST} – {PRICE}. Whisper 'portal'",
  "Selling portals: {LIST} – {PRICE}",
  "Quick portals! Whisper 'portal' – {PRICE} ({LIST})",
}

-- Listen to /say and /yell for auto-invite
local LISTEN_SAY  = true
local LISTEN_YELL = true
local PUBLIC_TRIGGERS = { "wtb", "lf", "tp", "portal", "teleport" }
local PUBLIC_INVITE_COOLDOWN = 120 -- seconds per sender

-- Don't invite other sellers / free portals from public chat
local BLOCK_PUBLIC_KEYWORDS = {
  "free", "wts", "selling", "portal here", "portals here", "portal service",
  "mage portal", "i can port", "i port", "inv me", "my portal", "my portals",
}

local EXPORT_MAX_LINES = 2000

-- ================= PORTALS =================
-- Only portals your character actually knows are offered and advertised.
-- ids = known spell IDs (several where the game has had more than one).
local PORTAL_DEFS = {
  { key="org",  pretty="Orgrimmar",     short="Org",   name="Portal: Orgrimmar",     ids={11417} },
  { key="uc",   pretty="Undercity",     short="UC",    name="Portal: Undercity",     ids={11418} },
  { key="tb",   pretty="Thunder Bluff", short="TB",    name="Portal: Thunder Bluff", ids={11420} },
  { key="sw",   pretty="Stormwind",     short="SW",    name="Portal: Stormwind",     ids={10059} },
  { key="if",   pretty="Ironforge",     short="IF",    name="Portal: Ironforge",     ids={11416} },
  { key="darn", pretty="Darnassus",     short="Darn",  name="Portal: Darnassus",     ids={11419} },
  { key="sm",   pretty="Silvermoon",    short="SM",    name="Portal: Silvermoon",    ids={32267} },
  { key="exo",  pretty="Exodar",        short="Exo",   name="Portal: Exodar",        ids={32266} },
  { key="shat", pretty="Shattrath",     short="Shat",  name="Portal: Shattrath",     ids={35717, 33691} },
  { key="st",   pretty="Stonard",       short="Stonard", name="Portal: Stonard",     ids={49361} },
  { key="ther", pretty="Theramore",     short="Thera", name="Portal: Theramore",     ids={49360} },
  { key="dala", pretty="Dalaran",       short="Dala",  name="Portal: Dalaran",       ids={53142} },
}

local DEST_ALIASES = {
  ["org"]="org", ["orgrimmar"]="org", ["orgri"]="org",
  ["uc"]="uc", ["undercity"]="uc",
  ["tb"]="tb", ["thunderbluff"]="tb", ["thunder"]="tb",
  ["sw"]="sw", ["stormwind"]="sw",
  ["if"]="if", ["ironforge"]="if",
  ["darn"]="darn", ["darnassus"]="darn",
  ["sm"]="sm", ["silvermoon"]="sm", ["silvermooncity"]="sm",
  ["exo"]="exo", ["exodar"]="exo",
  ["shat"]="shat", ["shattrath"]="shat",
  ["st"]="st", ["stonard"]="st",
  ["ther"]="ther", ["thera"]="ther", ["theramore"]="ther",
  ["dala"]="dala", ["dalaran"]="dala",
}
-- Short words that are also common English; only used if nothing else matched
local WEAK_ALIASES = { ["if"]=true, ["st"]=true }

local THANK_YOU_MESSAGES = {
  "Thank you for your business!",
  "Thanks! Safe travels!",
  "Much appreciated – enjoy the trip!",
  "Thanks for choosing my portal service!",
  "Have a great journey!",
}

-- ================= API COMPAT (modern client) =================
local SendChat = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage

local function chat(msg, chatType, target)
  SendChat(msg, chatType, nil, target)
end

local function print_(msg)
  DEFAULT_CHAT_FRAME:AddMessage(msg)
end

local function inviteName(name)
  if C_PartyInfo and C_PartyInfo.InviteUnit then
    C_PartyInfo.InviteUnit(name)
  elseif InviteUnit then
    InviteUnit(name)
  end
end

local function leaveGroup()
  if not IsInGroup() then return end
  if C_PartyInfo and C_PartyInfo.LeaveParty then
    C_PartyInfo.LeaveParty()
  elseif LeaveParty then
    LeaveParty()
  end
end

-- Midnight hides some values from addons ("secret values"), e.g. chat in instanced combat
local function isSecret(v)
  if issecretvalue then return issecretvalue(v) end
  return false
end

-- Names come as "Name-Realm" on the modern client
local function shortName(n)
  if not n then return nil end
  if Ambiguate then return Ambiguate(n, "none") end
  return (n:gsub("%-.*$", ""))
end

local function sameName(a, b)
  return a ~= nil and b ~= nil and shortName(a) == shortName(b)
end

-- ================= SAVED VARS =================
local function initDB()
  PortalBotDB = PortalBotDB or {}
  if PortalBotDB.enabled == nil then PortalBotDB.enabled = true end
  PortalBotDB.sessions = PortalBotDB.sessions or {}
  PortalBotDB.stats = PortalBotDB.stats or { total_gold = 0, total_sessions = 0, customers = {} }
  PortalBotDB.stats.customers = PortalBotDB.stats.customers or {}
  PortalBotDB.export_lines = PortalBotDB.export_lines or {}
end

local function addSessionLog(e)
  table.insert(PortalBotDB.sessions, e)
  if #PortalBotDB.sessions > 200 then table.remove(PortalBotDB.sessions, 1) end
end

local function addCustomerStats(name, amountGold)
  if not name then return end
  name = shortName(name)
  local st = PortalBotDB.stats
  st.total_sessions = (st.total_sessions or 0) + 1
  st.total_gold = (st.total_gold or 0) + (amountGold or 0)
  local c = st.customers[name]
  if not c then
    c = { sessions = 0, gold = 0, last = "" }
    st.customers[name] = c
  end
  c.sessions = (c.sessions or 0) + 1
  c.gold = (c.gold or 0) + (amountGold or 0)
  c.last = date("%Y-%m-%d %H:%M:%S")
end

local function addExportLine(line)
  local t = PortalBotDB.export_lines
  table.insert(t, line)
  while #t > EXPORT_MAX_LINES do table.remove(t, 1) end
end

-- ================= STATE =================
local customer, destination = nil, nil
local paid, paidAmount = false, 0
local portalReady = false
local sessionDone = false
local customerJoined = false

local prePaid, prePaidAmount = false, 0

local invitePending = false
local inviteTimer, paymentTimer, leaveTimer = nil, nil, nil

local adsEnabled = true
local lastAdAt = nil
local lastThank = nil
local lastPublicInviteAt = {}

local portalButton = nil
local controlFrame, statusText, adButton = nil, nil, nil

-- Spell attribute changes must wait until out of combat
local pendingSpell, hasPendingSpell = nil, false

-- key -> spellID (or spell name as fallback) for portals this character knows
local available = {}
local availableOrder = {}

-- ================= HELPERS =================
local function copperToGold(c) return (c or 0) / 10000 end

local function priceText()
  local g = PRICE_COPPER / 10000
  if g == math.floor(g) then return string.format("%dg", g) end
  return string.format("%.1fg", g)
end

local DEF_BY_KEY = {}
for _, d in ipairs(PORTAL_DEFS) do DEF_BY_KEY[d.key] = d end

local function pretty(key)
  local d = DEF_BY_KEY[key]
  return d and d.pretty or "?"
end

local function isMe(sender)
  return sender ~= nil and sameName(sender, UnitName("player"))
end

local function isBusy()
  return customer ~= nil or invitePending
end

local function cancelTimer(t)
  if t then t:Cancel() end
  return nil
end

local function shortList(sep)
  local parts = {}
  for _, key in ipairs(availableOrder) do parts[#parts + 1] = DEF_BY_KEY[key].short end
  return table.concat(parts, sep or " / ")
end

local function keyList()
  local parts = {}
  for _, key in ipairs(availableOrder) do parts[#parts + 1] = key end
  return table.concat(parts, " / ")
end

local function whichPortalText()
  return "Which portal? (" .. keyList() .. ") – " .. priceText()
end

-- Returns destination key from free text. Second value: an alias was found but
-- that portal isn't known by this character.
local function parseDest(msg)
  if not msg then return nil end
  msg = string.lower(msg)
  local weakHit, unknownHit
  for w in msg:gmatch("%S+") do
    w = w:gsub("%p", "")
    local key = DEST_ALIASES[w]
    if key then
      if not available[key] then
        if not WEAK_ALIASES[w] then unknownHit = key end
      elseif WEAK_ALIASES[w] then
        weakHit = weakHit or key
      else
        return key
      end
    end
  end
  if weakHit then return weakHit end
  return nil, unknownHit
end

local function containsAny(msgLower, list)
  for _, k in ipairs(list) do
    if string.find(msgLower, k, 1, true) then return true end
  end
  return false
end

local function randomThanks()
  local i
  repeat i = math.random(#THANK_YOU_MESSAGES) until i ~= lastThank or #THANK_YOU_MESSAGES < 2
  lastThank = i
  return THANK_YOU_MESSAGES[i]
end

local function randomAd()
  local tmpl = AD_TEMPLATES[math.random(#AD_TEMPLATES)]
  local list, price = shortList(" / "), priceText()
  tmpl = tmpl:gsub("{LIST}", function() return list end)
  tmpl = tmpl:gsub("{PRICE}", function() return price end)
  return tmpl
end

-- Is the customer in our party?
local function customerInGroup()
  if not customer or not IsInGroup() then return false end
  for i = 1, 4 do
    local u = "party" .. i
    if UnitExists(u) and sameName(GetUnitName(u, true), customer) then return true end
  end
  return false
end

local function markStar()
  if IsInGroup() and UnitIsGroupLeader("player") and GetRaidTargetIndex("player") ~= 1 then
    SetRaidTarget("player", 1)
  end
end

-- ================= KNOWN PORTALS =================
local function knowsSpellId(id)
  if IsPlayerSpell and IsPlayerSpell(id) then return true end
  if IsSpellKnown and IsSpellKnown(id) then return true end
  return false
end

local function scanPortals()
  wipe(available); wipe(availableOrder)
  for _, d in ipairs(PORTAL_DEFS) do
    local found
    for _, id in ipairs(d.ids) do
      if knowsSpellId(id) then found = id; break end
    end
    if not found and C_Spell and C_Spell.GetSpellInfo then
      -- Fallback by name, in case the server uses different spell IDs
      local info = C_Spell.GetSpellInfo(d.name)
      if info and info.spellID and knowsSpellId(info.spellID) then found = info.spellID end
    end
    if found then
      available[d.key] = found
      availableOrder[#availableOrder + 1] = d.key
    end
  end
end

-- ================= PORTAL BUTTON =================
local function setButtonSpell(spell)
  if InCombatLockdown() then
    pendingSpell, hasPendingSpell = spell, true
    return
  end
  portalButton:SetAttribute("spell", spell)
end

local function stopPaymentTimer()
  paymentTimer = cancelTimer(paymentTimer)
end

local function resetState()
  stopPaymentTimer()
  inviteTimer = cancelTimer(inviteTimer)
  leaveTimer = cancelTimer(leaveTimer)
  customer, destination = nil, nil
  paid, paidAmount = false, 0
  portalReady, sessionDone, customerJoined = false, false, false
  invitePending = false
  prePaid, prePaidAmount = false, 0
  if portalButton then setButtonSpell(nil) end
end

local function onPortalClicked()
  if not PortalBotDB.enabled then return end
  if sessionDone then return end
  if not (paid and destination and available[destination]) then return end
  sessionDone = true

  chat("Opening portal to " .. pretty(destination) .. " now!", "PARTY")
  if customer then chat(randomThanks(), "WHISPER", customer) end

  local amtGold = copperToGold(paidAmount)
  local ts = date("%Y-%m-%d %H:%M:%S")
  local who = customer and shortName(customer) or "?"
  addSessionLog({ ts = ts, customer = who, destination = destination or "?", amount_gold = amtGold })
  addCustomerStats(customer, amtGold)
  addExportLine(string.format("%s | %s | %s | %.1fg", ts, who, pretty(destination), amtGold))

  stopPaymentTimer()
  leaveTimer = cancelTimer(leaveTimer)
  leaveTimer = C_Timer.NewTimer(LEAVE_DELAY, function()
    leaveTimer = nil
    leaveGroup()
    resetState()
  end)
end

local function ensurePortalButton()
  if portalButton then return end
  portalButton = CreateFrame("Button", "PortalBotButton", UIParent, "SecureActionButtonTemplate")
  portalButton:SetAttribute("type", "spell")
  portalButton:RegisterForClicks("AnyUp", "AnyDown")
  portalButton:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -2000, 2000)
  portalButton:SetSize(1, 1)
  portalButton:SetAlpha(0)
  portalButton:Show()
  portalButton:SetScript("PostClick", onPortalClicked)
end

local function tryBecomeReady()
  if paid and destination and available[destination] and not portalReady then
    portalReady = true
    setButtonSpell(available[destination])
    print_("|cff00ff00PortalBot: paid – press your portal macro (" .. pretty(destination) .. ")|r")
  end
end

local function changeDestination(d)
  destination = d
  if paid then
    portalReady = false
    tryBecomeReady()
  end
end

-- ================= TIMEOUTS =================
local function startInviteTimeout()
  invitePending = true
  inviteTimer = cancelTimer(inviteTimer)
  inviteTimer = C_Timer.NewTimer(INVITE_TIMEOUT, function()
    inviteTimer = nil
    if invitePending and not customerInGroup() then resetState() end
  end)
end

local function startPaymentTimeout()
  if paymentTimer or not customer or paid then return end
  paymentTimer = C_Timer.NewTimer(PAYMENT_TIMEOUT, function()
    paymentTimer = nil
    if customer and not paid then
      leaveGroup()
      resetState()
    end
  end)
end

-- ================= REQUESTS =================
local function replyUnknownDest(target, key)
  chat("Sorry, I can't port to " .. pretty(key) .. ". " .. whichPortalText(), "WHISPER", target)
end

local function handleNewRequest(sender, msg, forcedDest)
  if not PortalBotDB.enabled then return end
  if isBusy() then return end -- no queue
  if #availableOrder == 0 then return end

  customer = sender
  local d, unknown = parseDest(msg)
  destination = forcedDest or d

  inviteName(sender)
  startInviteTimeout()

  if destination then
    chat("Trade " .. priceText() .. " for portal: " .. pretty(destination) .. ".", "WHISPER", sender)
  elseif unknown then
    replyUnknownDest(sender, unknown)
  else
    chat(whichPortalText(), "WHISPER", sender)
  end
end

local function handleCustomerMessage(msg)
  local d, unknown = parseDest(msg)
  if d then
    if d ~= destination then changeDestination(d) end
    tryBecomeReady()
  elseif unknown then
    replyUnknownDest(customer, unknown)
  end
end

local function acceptIncomingInvite(inviter)
  if not PortalBotDB.enabled then return end
  if isBusy() or #availableOrder == 0 then
    DeclineGroup()
    StaticPopup_Hide("PARTY_INVITE")
    return
  end
  AcceptGroup()
  StaticPopup_Hide("PARTY_INVITE")

  resetState()
  customer = inviter
  chat(whichPortalText(), "WHISPER", customer)
  startPaymentTimeout()
end

-- ================= ADVERTISING (manual) =================
local function updateAdButton()
  if not adButton then return end
  if not adsEnabled then adButton:SetText("Ad: off"); return end
  local left = lastAdAt and math.ceil(AD_INTERVAL - (GetTime() - lastAdAt)) or 0
  if left > 0 then
    adButton:SetText("Ad " .. left .. "s")
  else
    adButton:SetText("Ad (ready)")
  end
end

-- Must be called from a click / key press (hardware event)
local function sendAd()
  if not PortalBotDB.enabled then print_("|cffff0000PortalBot is stopped.|r"); return end
  if not adsEnabled then print_("|cffff0000PortalBot ads are off (/pb ads on).|r"); return end
  if isBusy() then print_("|cffffff00PortalBot: busy with a customer, ad skipped.|r"); return end
  if #availableOrder == 0 then print_("|cffff0000PortalBot: no known portals.|r"); return end
  if lastAdAt and GetTime() - lastAdAt < AD_INTERVAL then
    print_(string.format("|cffffff00PortalBot: next ad in %ds.|r", math.ceil(AD_INTERVAL - (GetTime() - lastAdAt))))
    return
  end
  lastAdAt = GetTime()
  chat(randomAd(), AD_CHANNEL)
  updateAdButton()
end

-- ================= UI =================
local function updateStatus()
  if statusText then
    if PortalBotDB.enabled then
      statusText:SetText("|cff00ff00ON|r")
    else
      statusText:SetText("|cffff0000OFF|r")
    end
  end
  updateAdButton()
end

local function setEnabled(on)
  PortalBotDB.enabled = on and true or false
  if not PortalBotDB.enabled then
    if customer then leaveGroup() end
    resetState()
    print_("|cffff0000PortalBot STOPPED|r")
  else
    print_("|cff00ff00PortalBot STARTED|r")
  end
  updateStatus()
end

local function createControlUI()
  if controlFrame then return end
  controlFrame = CreateFrame("Frame", "PortalBotControlFrame", UIParent, "BackdropTemplate")
  controlFrame:SetSize(200, 74)
  controlFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 200)
  controlFrame:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32,
    insets = { left = 8, right = 8, top = 8, bottom = 8 },
  })
  controlFrame:SetMovable(true)
  controlFrame:SetClampedToScreen(true)
  controlFrame:EnableMouse(true)
  controlFrame:RegisterForDrag("LeftButton")
  controlFrame:SetScript("OnDragStart", function(self) self:StartMoving() end)
  controlFrame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relPoint, x, y = self:GetPoint()
    PortalBotDB.pos = { point, relPoint, x, y }
  end)

  local title = controlFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOP", controlFrame, "TOP", -12, -12)
  title:SetText("PortalBot")

  statusText = controlFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  statusText:SetPoint("LEFT", title, "RIGHT", 6, 0)

  local startBtn = CreateFrame("Button", nil, controlFrame, "UIPanelButtonTemplate")
  startBtn:SetSize(54, 20)
  startBtn:SetPoint("BOTTOMLEFT", controlFrame, "BOTTOMLEFT", 12, 12)
  startBtn:SetText("Start")
  startBtn:SetScript("OnClick", function() setEnabled(true) end)

  local stopBtn = CreateFrame("Button", nil, controlFrame, "UIPanelButtonTemplate")
  stopBtn:SetSize(54, 20)
  stopBtn:SetPoint("LEFT", startBtn, "RIGHT", 2, 0)
  stopBtn:SetText("Stop")
  stopBtn:SetScript("OnClick", function() setEnabled(false) end)

  adButton = CreateFrame("Button", nil, controlFrame, "UIPanelButtonTemplate")
  adButton:SetSize(64, 20)
  adButton:SetPoint("LEFT", stopBtn, "RIGHT", 2, 0)
  adButton:SetScript("OnClick", sendAd)

  if PortalBotDB.pos then
    local p = PortalBotDB.pos
    controlFrame:ClearAllPoints()
    controlFrame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  end
  if PortalBotDB.hidden then controlFrame:Hide() end

  C_Timer.NewTicker(1, updateAdButton)
  updateStatus()
end

-- ================= EVENTS =================
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("SPELLS_CHANGED")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:RegisterEvent("CHAT_MSG_WHISPER")
f:RegisterEvent("CHAT_MSG_PARTY")
f:RegisterEvent("CHAT_MSG_PARTY_LEADER")
f:RegisterEvent("PARTY_INVITE_REQUEST")
f:RegisterEvent("GROUP_ROSTER_UPDATE")
f:RegisterEvent("TRADE_SHOW")
f:RegisterEvent("TRADE_MONEY_CHANGED")
if LISTEN_SAY then f:RegisterEvent("CHAT_MSG_SAY") end
if LISTEN_YELL then f:RegisterEvent("CHAT_MSG_YELL") end

f:SetScript("OnEvent", function(_, event, arg1, arg2)
  if event == "ADDON_LOADED" then
    if arg1 == ADDON_NAME then
      initDB()
      f:UnregisterEvent("ADDON_LOADED")
    end
    return
  end

  if event == "PLAYER_LOGIN" then
    initDB()
    ensurePortalButton()
    scanPortals()
    createControlUI()
    print_("|cff00ff00PortalBot loaded|r – portals: " .. (#availableOrder > 0 and shortList(", ") or "|cffff0000none found|r"))
    print_("|cffffff00Portal macro: /click PortalBotButton   Ad macro: /pb ad|r")
    return
  end

  if event == "SPELLS_CHANGED" then
    scanPortals()
    return
  end

  if event == "PLAYER_REGEN_ENABLED" then
    if hasPendingSpell and portalButton then
      portalButton:SetAttribute("spell", pendingSpell)
      pendingSpell, hasPendingSpell = nil, false
    end
    return
  end

  if not PortalBotDB or not PortalBotDB.enabled then return end

  if event == "PARTY_INVITE_REQUEST" then
    if arg1 and not isSecret(arg1) and arg1 ~= "" then acceptIncomingInvite(arg1) end
    return
  end

  if event == "GROUP_ROSTER_UPDATE" then
    if customer then
      if customerInGroup() then
        if invitePending then
          invitePending = false
          inviteTimer = cancelTimer(inviteTimer)
        end
        customerJoined = true
        startPaymentTimeout()
        if prePaid and not paid then
          paid, paidAmount = true, prePaidAmount
          stopPaymentTimer()
          tryBecomeReady()
        end
      elseif customerJoined and not invitePending then
        -- Customer left the group before the sale finished
        if not sessionDone then
          leaveGroup()
          resetState()
        end
      end
    end
    markStar()
    return
  end

  if event == "TRADE_SHOW" or event == "TRADE_MONEY_CHANGED" then
    local partner = GetUnitName("NPC", true)
    if customer and partner and not sameName(partner, customer) then return end
    local amt = GetTargetTradeMoney() or 0
    if amt >= PRICE_COPPER then
      paidAmount, paid = amt, true
      prePaid, prePaidAmount = true, amt
      stopPaymentTimer()
      tryBecomeReady()
    end
    return
  end

  -- Chat events: arg1 = message, arg2 = sender ("Name-Realm")
  local msg, sender = arg1, arg2
  if isSecret(msg) or isSecret(sender) then return end
  if not sender or isMe(sender) then return end

  if event == "CHAT_MSG_SAY" or event == "CHAT_MSG_YELL" then
    local ml = string.lower(msg or "")
    if containsAny(ml, BLOCK_PUBLIC_KEYWORDS) then return end
    if not containsAny(ml, PUBLIC_TRIGGERS) then return end
    local d = parseDest(ml)
    if not d then return end
    local now = GetTime()
    local key = shortName(sender)
    local last = lastPublicInviteAt[key]
    if last and now - last < PUBLIC_INVITE_COOLDOWN then return end
    if isBusy() then return end
    lastPublicInviteAt[key] = now
    handleNewRequest(sender, msg, d)
    return
  end

  if event == "CHAT_MSG_PARTY" or event == "CHAT_MSG_PARTY_LEADER" then
    if sameName(sender, customer) then handleCustomerMessage(msg) end
    return
  end

  if event == "CHAT_MSG_WHISPER" then
    if customer then
      if sameName(sender, customer) then handleCustomerMessage(msg) end
      return
    end
    if invitePending then return end
    if containsAny(string.lower(msg or ""), KEYWORDS) then
      handleNewRequest(sender, msg, nil)
    end
    return
  end
end)

-- ================= EXPORT =================
local function printExportLines(count)
  local t = PortalBotDB.export_lines or {}
  if #t == 0 then
    print_("|cffffff00PortalBot export: (empty)|r")
    return
  end
  local n = math.max(1, math.min(200, count or 25))
  print_(string.format("|cffffff00PortalBot export (last %d / %d):|r", math.min(n, #t), #t))
  for i = math.max(1, #t - n + 1), #t do print_(t[i]) end
end

-- ================= SLASH COMMANDS =================
SLASH_PORTALBOT1 = "/pb"
SlashCmdList["PORTALBOT"] = function(cmd)
  local lower = string.lower(strtrim(cmd or ""))

  if lower == "ad" then
    sendAd()
  elseif lower == "ads off" then
    adsEnabled = false
    print_("|cffff0000PortalBot ads disabled.|r")
    updateAdButton()
  elseif lower == "ads on" then
    adsEnabled = true
    print_("|cff00ff00PortalBot ads enabled.|r")
    updateAdButton()
  elseif lower == "stop" then
    setEnabled(false)
  elseif lower == "start" then
    setEnabled(true)
  elseif lower == "show" then
    controlFrame:Show(); PortalBotDB.hidden = nil
  elseif lower == "hide" then
    controlFrame:Hide(); PortalBotDB.hidden = true
  elseif lower == "portals" then
    scanPortals()
    print_("|cffffff00PortalBot portals: |r" .. (#availableOrder > 0 and keyList() or "none found"))
  elseif lower == "reset" then
    if customer then leaveGroup() end
    resetState()
    print_("|cffffff00PortalBot: current sale reset.|r")
  elseif lower == "stats" then
    local st = PortalBotDB.stats
    print_(string.format("|cffffff00PortalBot stats: %d sessions, %.1fg total|r",
      tonumber(st.total_sessions) or 0, tonumber(st.total_gold) or 0))
    local tmp = {}
    for name, cs in pairs(st.customers or {}) do
      tmp[#tmp + 1] = { name = name, gold = cs.gold or 0, sessions = cs.sessions or 0 }
    end
    table.sort(tmp, function(a, b) return a.gold > b.gold end)
    for i = 1, math.min(10, #tmp) do
      print_(string.format("  #%d %s: %.1fg (%d)", i, tmp[i].name, tmp[i].gold, tmp[i].sessions))
    end
  elseif lower:find("^export") then
    local arg = lower:match("^export%s+(.*)$")
    if arg == "clear" then
      PortalBotDB.export_lines = {}
      print_("|cffffff00PortalBot export cleared.|r")
    else
      printExportLines(tonumber(arg))
    end
  else
    print_("|cffffff00PortalBot commands:|r")
    print_("|cffffff00  /pb start | stop|r")
    print_("|cffffff00  /pb ad|r  (send an advert – put this in a macro)")
    print_("|cffffff00  /pb ads on | off|r")
    print_("|cffffff00  /pb portals|r  (which portals were detected)")
    print_("|cffffff00  /pb reset|r  (drop the current sale)")
    print_("|cffffff00  /pb show | hide|r  (control window)")
    print_("|cffffff00  /pb stats|r")
    print_("|cffffff00  /pb export [N] | export clear|r")
    print_("|cffffff00Portal macro: /click PortalBotButton|r")
  end
end
