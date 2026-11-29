-- TransmuteTimer (WoW Forever / Midnight client, interface 16001)
-- Shows the cooldown of
--   Transmute: Mithril to Truesilver, Iron to Gold, Arcanite,
--   Fire to Earth, Water to Air
-- for every character on this account that knows them.
--
-- Commands: /tmt  (show | hide | lock | unlock | list | forget Name | reset)

local ADDON_NAME = ...

-- ================= CONFIG =================
-- Used only if the game doesn't report the cooldown right after a cast
local DEFAULT_COOLDOWN = 48 * 60 * 60 -- 2 days
local READY_SOUND = true

-- cd = estimate in seconds, used until the game reports the real cooldown
local TRANSMUTES = {
  { key = "truesilver", short = "Truesilver", spell = "Transmute: Mithril to Truesilver", id = 11480, item = 6037,  cd = 48 * 3600 },
  { key = "gold",       short = "Gold",       spell = "Transmute: Iron to Gold",          id = 11479, item = 3577,  cd = 48 * 3600 },
  { key = "arcanite",   short = "Arcanite",   spell = "Transmute: Arcanite",              id = 17187, item = 12360, cd = 48 * 3600 },
  { key = "earth",      short = "Fire>Earth", spell = "Transmute: Fire to Earth",         id = 17560, item = 7076,  cd = 24 * 3600 },
  { key = "air",        short = "Water>Air",  spell = "Transmute: Water to Air",          id = 17562, item = 7082,  cd = 24 * 3600 },
}

local FRAME_W, ROW_H = 230, 18

-- ================= HELPERS =================
local function print_(msg) DEFAULT_CHAT_FRAME:AddMessage(msg) end

-- Midnight hides some values from addons in combat ("secret values")
local function isSecret(v)
  if issecretvalue then return issecretvalue(v) end
  return false
end

local function knowsSpell(id)
  if not id then return false end
  if IsPlayerSpell and IsPlayerSpell(id) then return true end
  if IsSpellKnown and IsSpellKnown(id) then return true end
  return false
end

local function spellName(id)
  if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
  if GetSpellInfo then return (GetSpellInfo(id)) end
end

local function iconFor(t)
  local icon
  if C_Item and C_Item.GetItemIconByID then icon = C_Item.GetItemIconByID(t.item) end
  if not icon and C_Spell and C_Spell.GetSpellTexture then icon = C_Spell.GetSpellTexture(t.id) end
  return icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function formatTime(sec)
  sec = math.floor(sec)
  local d = math.floor(sec / 86400)
  local h = math.floor((sec % 86400) / 3600)
  local m = math.floor((sec % 3600) / 60)
  local s = sec % 60
  if d > 0 then return string.format("%dd %dh %dm", d, h, m) end
  if h > 0 then return string.format("%dh %dm", h, m) end
  return string.format("%dm %02ds", m, s)
end

local myKey -- character name (WoW Forever changes realm names between sessions, so no realm)

-- ================= SAVED VARS =================
local function initDB()
  TransmuteTimerDB = TransmuteTimerDB or {}
  TransmuteTimerDB.chars = TransmuteTimerDB.chars or {}
end

-- Older versions saved "Name-Realm" (and sometimes "Name-"). Merge them into "Name".
local function migrateKeys()
  local chars = TransmuteTimerDB.chars
  local old = {}
  for ckey in pairs(chars) do
    if ckey:find("-", 1, true) then old[#old + 1] = ckey end
  end
  for _, ckey in ipairs(old) do
    local src = chars[ckey]
    chars[ckey] = nil
    local name = ckey:match("^([^-]+)")
    if name and name ~= "" then
      local dst = chars[name] or {}
      chars[name] = dst
      dst.class = dst.class or src.class
      for _, t in ipairs(TRANSMUTES) do
        local s = src[t.key]
        if s then
          local d = dst[t.key]
          if not d then
            dst[t.key] = s
          else
            d.known = d.known or s.known
            if (s.readyAt or 0) > (d.readyAt or 0) then
              d.readyAt, d.alerted = s.readyAt, s.alerted
            end
          end
        end
      end
    end
  end
end

local function charData(key)
  key = key or myKey
  local c = TransmuteTimerDB.chars[key]
  if not c then
    c = {}
    TransmuteTimerDB.chars[key] = c
  end
  return c
end

-- The client's cooldown clock (GetTime) restarts with the computer. A cooldown that began
-- before a reboot comes back with its start wrapped by 2^32 ms (about 49.7 days), so the
-- time left looked ~50 days too long. Transmute cooldowns are never longer than a few days:
-- anything above MAX_CD is unwrapped, or thrown away if it still makes no sense.
local WRAP = 4294967.296
local MAX_CD = 4 * 86400
local function saneRemaining(rem)
  if rem == nil then return nil end
  if rem > MAX_CD then
    local fixed = rem - WRAP
    if fixed > -60 and fixed <= MAX_CD then return math.max(fixed, 0) end
    return nil
  end
  return rem
end

-- saved times from the bug above: unwrap them once
local function fixSavedTimes()
  local now = time()
  for _, c in pairs(TransmuteTimerDB.chars or {}) do
    for _, t in ipairs(TRANSMUTES) do
      local e = c[t.key]
      if type(e) == "table" and (e.readyAt or 0) > now + MAX_CD then
        local fixed = e.readyAt - math.floor(WRAP)
        if fixed > now + MAX_CD then fixed = 0 end
        e.readyAt = math.max(fixed, 0)
        if e.readyAt <= now then e.alerted = true end
      end
    end
  end
end

local function entry(tkey, ckey)
  local c = charData(ckey)
  c[tkey] = c[tkey] or { known = false, readyAt = 0 }
  return c[tkey]
end

local function setReadyIn(t, seconds)
  local e = entry(t.key)
  e.known = true
  local newReady = (seconds and seconds > 0) and (time() + math.floor(seconds + 0.5)) or 0
  -- ignore tiny drifts so the timer doesn't jitter
  if math.abs((e.readyAt or 0) - newReady) > 2 then
    e.readyAt = newReady
    if newReady > time() then e.alerted = nil end
  end
end

-- ================= COOLDOWN READING =================
-- Returns remaining seconds, or nil if the game didn't give a trustworthy answer
local function spellCooldownRemaining(id)
  local start, duration
  if C_Spell and C_Spell.GetSpellCooldown then
    local info = C_Spell.GetSpellCooldown(id)
    if info then start, duration = info.startTime, info.duration end
  elseif GetSpellCooldown then
    start, duration = GetSpellCooldown(id)
  end
  if start == nil or duration == nil or isSecret(start) or isSecret(duration) then return nil end
  if start > 0 and duration > 2 then -- > 2s so the global cooldown is ignored
    return saneRemaining(start + duration - GetTime())
  end
  return 0
end

-- Some servers use other IDs: look the spell up by name as a fallback
local function resolveIds()
  for _, t in ipairs(TRANSMUTES) do
    if not knowsSpell(t.id) and C_Spell and C_Spell.GetSpellInfo then
      local info = C_Spell.GetSpellInfo(t.spell)
      if info and info.spellID and info.spellID ~= t.id and knowsSpell(info.spellID) then
        t.altId = info.spellID
      end
    end
  end
end

local function scanSpells()
  for _, t in ipairs(TRANSMUTES) do
    local id = (t.altId and knowsSpell(t.altId)) and t.altId or t.id
    local known = knowsSpell(id)
    local rem = spellCooldownRemaining(id)
    if known then
      entry(t.key).known = true
      if rem then setReadyIn(t, rem) end
    elseif rem and rem > 0 then
      -- Recipe isn't in the spellbook but the game still reports a cooldown
      setReadyIn(t, rem)
    end
  end
end

-- The Alchemy window gives the most reliable answer
local function scanTradeSkill()
  if not (C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo) then return end
  -- If the server uses other recipe IDs, find the transmutes by name in the open window
  if C_TradeSkillUI.GetAllRecipeIDs then
    local ok, ids = pcall(C_TradeSkillUI.GetAllRecipeIDs)
    if ok and type(ids) == "table" then
      for _, rid in ipairs(ids) do
        local ok2, info = pcall(C_TradeSkillUI.GetRecipeInfo, rid)
        if ok2 and info and info.learned and info.name then
          for _, t in ipairs(TRANSMUTES) do
            if info.name == t.spell and rid ~= t.id then t.altId = rid end
          end
        end
      end
    end
  end
  for _, t in ipairs(TRANSMUTES) do
    for _, id in ipairs({ t.id, t.altId }) do
      local ok, info = pcall(C_TradeSkillUI.GetRecipeInfo, id)
      if ok and info and info.learned then
        local cd
        if C_TradeSkillUI.GetRecipeCooldown then
          local ok2, v = pcall(C_TradeSkillUI.GetRecipeCooldown, id)
          if ok2 then cd = v end
        end
        if cd ~= nil and not isSecret(cd) then cd = saneRemaining(cd) end
        if cd == nil or not isSecret(cd) then setReadyIn(t, cd or 0) end
        break
      end
    end
  end
end

local function matchCast(spellID)
  if not spellID or isSecret(spellID) then return nil end
  local name = spellName(spellID)
  for _, t in ipairs(TRANSMUTES) do
    if spellID == t.id or spellID == t.altId or (name and name == t.spell) then return t end
  end
end

-- ================= UI =================
local frame, title, emptyText, lockBtn
local rows, shown = {}, {}

local function getRow(i)
  local r = rows[i]
  if r then return r end
  r = CreateFrame("Frame", nil, frame)
  r:SetSize(FRAME_W - 24, ROW_H)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(16, 16)
  r.icon:SetPoint("LEFT")
  r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  r.label = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.label:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
  r.time = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.time:SetPoint("RIGHT")
  rows[i] = r
  return r
end

local function coloredName(ckey)
  local name = ckey:match("^([^-]+)") or ckey
  local class = TransmuteTimerDB.chars[ckey] and TransmuteTimerDB.chars[ckey].class
  local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if c and c.colorStr then return "|c" .. c.colorStr .. name .. "|r" end
  return name
end

local function updateTimes()
  if not frame or not frame:IsShown() then return end
  local now = time()
  for i, s in ipairs(shown) do
    local r = rows[i]
    local left = (s.e.readyAt or 0) - now
    if left > 0 then
      r.time:SetText("|cffffd100" .. formatTime(left) .. "|r")
    else
      r.time:SetText("|cff00ff00READY|r")
    end
  end
end

local function rebuild()
  if not frame then return end
  wipe(shown)
  local keys = {}
  for ckey, c in pairs(TransmuteTimerDB.chars) do
    for _, t in ipairs(TRANSMUTES) do
      if c[t.key] and c[t.key].known then keys[#keys + 1] = ckey; break end
    end
  end
  table.sort(keys, function(a, b)
    if a == myKey then return true end
    if b == myKey then return false end
    return a < b
  end)
  for _, ckey in ipairs(keys) do
    local c = TransmuteTimerDB.chars[ckey]
    for _, t in ipairs(TRANSMUTES) do
      if c[t.key] and c[t.key].known then
        shown[#shown + 1] = { ckey = ckey, t = t, e = c[t.key] }
      end
    end
  end

  for i, r in ipairs(rows) do if i > #shown then r:Hide() end end
  for i, s in ipairs(shown) do
    local r = getRow(i)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -30 - (i - 1) * ROW_H)
    r.icon:SetTexture(iconFor(s.t))
    r.label:SetText(coloredName(s.ckey) .. "  " .. s.t.short)
    r:Show()
  end

  emptyText:SetShown(#shown == 0)
  local n = math.max(#shown, 1)
  frame:SetHeight(42 + n * ROW_H)
  updateTimes()
end

local barLockBtn
local function updateLockButton()
  if lockBtn then lockBtn:SetText(TransmuteTimerDB.locked and "Unlock" or "Lock") end
  if barLockBtn then barLockBtn:SetText(TransmuteTimerDB.barLocked and "Unlock" or "Lock") end
end

local function makeCloseButton(parent, onClose)
  local c = CreateFrame("Button", nil, parent, "UIPanelCloseButton")
  c:SetSize(22, 22)
  c:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -2, -2)
  c:SetScript("OnClick", onClose)
  return c
end

local function createUI()
  if frame then return end
  frame = CreateFrame("Frame", "TransmuteTimerFrame", UIParent, "BackdropTemplate")
  frame:SetSize(FRAME_W, 60)
  frame:SetPoint("CENTER", UIParent, "CENTER", 300, 150)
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
  frame:SetScript("OnDragStart", function(self)
    if not TransmuteTimerDB.locked then self:StartMoving() end
  end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relPoint, x, y = self:GetPoint()
    TransmuteTimerDB.pos = { point, relPoint, x, y }
  end)
  frame:SetScript("OnShow", function() rebuild() end)

  title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -10)
  title:SetText("Transmutes")

  local close = makeCloseButton(frame, function()
    frame:Hide(); TransmuteTimerDB.hidden = true
  end)

  lockBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  lockBtn:SetSize(56, 18)
  lockBtn:SetPoint("RIGHT", close, "LEFT", -2, 0)
  lockBtn:SetScript("OnClick", function()
    TransmuteTimerDB.locked = not TransmuteTimerDB.locked
    updateLockButton()
  end)
  updateLockButton()

  emptyText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  emptyText:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -32)
  emptyText:SetText("No transmutes found – open Alchemy once.")

  if TransmuteTimerDB.pos then
    local p = TransmuteTimerDB.pos
    frame:ClearAllPoints()
    frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  end
  if TransmuteTimerDB.hidden then frame:Hide() end

  C_Timer.NewTicker(1, updateTimes)
  rebuild()
end

-- ================= ACTION BUTTONS =================
-- Own small bar with one clickable button per transmute.
-- Click = cast the transmute. Cooldown spiral + time left on the button.
-- Keybind / macro from a normal action bar:  /click TransmuteTimerButtonN
--   1 Truesilver, 2 Gold, 3 Arcanite, 4 Fire to Earth, 5 Water to Air
local BTN_SIZE = 36
local bar
local buttons = {}
local pendingAttrs = false

local function shortTime(sec)
  sec = math.floor(sec)
  local d = math.floor(sec / 86400)
  local h = math.floor((sec % 86400) / 3600)
  local m = math.floor((sec % 3600) / 60)
  if d > 0 then return string.format("%dd%dh", d, h) end
  if h > 0 then return string.format("%dh%02d", h, m) end
  if m > 0 then return string.format("%dm", m) end
  return string.format("%ds", sec)
end

local function castName(t)
  local id = t.altId or t.id
  return spellName(id) or t.spell
end

-- Buttons craft through the Alchemy window (C_TradeSkillUI.CraftRecipe), like its own
-- Create button. They are plain buttons, so nothing needs to be set up here.
local function applyButtonAttributes()
  pendingAttrs = false
end

local ALCHEMY_SKILL_LINE = 171
local pendingCraft -- transmute waiting for the Alchemy window to open

local function dbg(msg)
  if TransmuteTimerDB.debug then print_("|cff999999TransmuteTimer: " .. msg .. "|r") end
end

local function tradeSkillReady()
  return C_TradeSkillUI and C_TradeSkillUI.IsTradeSkillReady and C_TradeSkillUI.IsTradeSkillReady()
end

local function craftNow(t)
  local id = t.altId or t.id
  if not (C_TradeSkillUI and C_TradeSkillUI.CraftRecipe) then
    print_("|cffff0000TransmuteTimer: this client has no CraftRecipe.|r")
    return false
  end
  local ok, err = pcall(C_TradeSkillUI.CraftRecipe, id, 1)
  dbg("CraftRecipe(" .. id .. ") ok=" .. tostring(ok) .. (err and (" err=" .. tostring(err)) or ""))
  if not ok then
    print_("|cffff0000TransmuteTimer: craft failed: " .. tostring(err) .. "|r")
  end
  return ok
end

local function onTransmuteClick(t)
  local id = t.altId or t.id
  dbg("click " .. t.short .. " (id " .. id .. "), window ready=" .. tostring(tradeSkillReady()))
  local e = TransmuteTimerDB.chars[myKey] and TransmuteTimerDB.chars[myKey][t.key]
  if e and (e.readyAt or 0) > time() then
    print_("|cffffff00TransmuteTimer: " .. t.spell .. " ready in " .. formatTime(e.readyAt - time()) .. "|r")
    return
  end
  if tradeSkillReady() then
    local okInfo, info = pcall(C_TradeSkillUI.GetRecipeInfo, id)
    if okInfo and info and info.learned then
      craftNow(t)
      return
    end
  end
  -- Alchemy window not open (or another profession is): open Alchemy; the next click crafts
  if C_TradeSkillUI and C_TradeSkillUI.OpenTradeSkill then
    pendingCraft = t
    local ok, err = pcall(C_TradeSkillUI.OpenTradeSkill, ALCHEMY_SKILL_LINE)
    dbg("OpenTradeSkill ok=" .. tostring(ok) .. (err and (" err=" .. tostring(err)) or ""))
    if not ok then
      pendingCraft = nil
      print_("|cffffff00TransmuteTimer: open Alchemy and click again.|r")
    end
  else
    print_("|cffffff00TransmuteTimer: open Alchemy and click again.|r")
  end
end

local function updateBar()
  if not bar or not bar:IsShown() then return end
  local now = time()
  for _, b in ipairs(buttons) do
    local e = TransmuteTimerDB.chars[myKey] and TransmuteTimerDB.chars[myKey][b.t.key]
    local left = e and ((e.readyAt or 0) - now) or 0
    if left > 0 then
      b.icon:SetDesaturated(true)
      b.text:SetText(shortTime(left))
      -- spiral: total = max(default, left); keep start >= 0
      if not b.cdEnd or math.abs(b.cdEnd - e.readyAt) > 2 then
        b.cdEnd = e.readyAt
        local total = math.max(b.t.cd or DEFAULT_COOLDOWN, left)
        local start = GetTime() - (total - left)
        if start < 0 then start, total = GetTime(), left end
        b.cd:SetCooldown(start, total)
      end
    else
      b.icon:SetDesaturated(false)
      b.text:SetText("")
      if b.cdEnd then b.cd:Clear(); b.cdEnd = nil end
    end
    b.icon:SetAlpha((e and e.known) and 1 or 0.4)
  end
end

local function createBar()
  if bar then return end
  bar = CreateFrame("Frame", "TransmuteTimerBar", UIParent, "BackdropTemplate")
  bar:SetSize(#TRANSMUTES * (BTN_SIZE + 4) + 8, BTN_SIZE + 30)
  bar:SetPoint("CENTER", UIParent, "CENTER", 0, -150)
  bar:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  bar:SetBackdropColor(0, 0, 0, 0.6)
  bar:SetMovable(true)
  bar:SetClampedToScreen(true)
  bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  -- drag from the title strip (the buttons themselves only cast)
  bar:SetScript("OnDragStart", function(self)
    if not TransmuteTimerDB.barLocked then self:StartMoving() end
  end)
  bar:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relPoint, x, y = self:GetPoint()
    TransmuteTimerDB.barPos = { point, relPoint, x, y }
  end)
  bar:SetScript("OnShow", updateBar)

  local label = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  label:SetPoint("TOPLEFT", bar, "TOPLEFT", 8, -9)
  label:SetText("Transmute")

  local barClose = makeCloseButton(bar, function()
    bar:Hide(); TransmuteTimerDB.barHidden = true
  end)

  barLockBtn = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
  barLockBtn:SetSize(52, 18)
  barLockBtn:SetPoint("RIGHT", barClose, "LEFT", -2, 0)
  barLockBtn:SetScript("OnClick", function()
    TransmuteTimerDB.barLocked = not TransmuteTimerDB.barLocked
    updateLockButton()
  end)
  updateLockButton()

  for i, t in ipairs(TRANSMUTES) do
    local b = CreateFrame("Button", "TransmuteTimerButton" .. i, bar)
    b.t = t
    b:SetSize(BTN_SIZE, BTN_SIZE)
    b:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 6 + (i - 1) * (BTN_SIZE + 4), 5)
    b:RegisterForClicks("LeftButtonUp")
    b:SetScript("OnClick", function() onTransmuteClick(t) end)

    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexture(iconFor(t))
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")

    b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cd:SetAllPoints()
    if b.cd.SetHideCountdownNumbers then b.cd:SetHideCountdownNumbers(true) end
    if b.cd.SetDrawEdge then b.cd:SetDrawEdge(false) end

    -- text above the spiral
    local overlay = CreateFrame("Frame", nil, b)
    overlay:SetAllPoints()
    overlay:SetFrameLevel(b.cd:GetFrameLevel() + 2)
    b.text = overlay:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b.text:SetPoint("CENTER", 0, 0)

    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      local ok = pcall(GameTooltip.SetSpellByID, GameTooltip, t.altId or t.id)
      if not ok or GameTooltip:NumLines() == 0 then GameTooltip:SetText(t.spell) end
      local e = TransmuteTimerDB.chars[myKey] and TransmuteTimerDB.chars[myKey][t.key]
      local left = e and ((e.readyAt or 0) - time()) or 0
      GameTooltip:AddLine(left > 0 and ("Ready in " .. formatTime(left)) or "|cff00ff00READY|r", 1, 1, 1)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)

    buttons[i] = b
  end

  applyButtonAttributes()

  if TransmuteTimerDB.barPos then
    local p = TransmuteTimerDB.barPos
    bar:ClearAllPoints()
    bar:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  end
  if TransmuteTimerDB.barHidden then bar:Hide() end

  C_Timer.NewTicker(1, updateBar)
  updateBar()
end

-- ================= MINIMAP BUTTON =================
-- Left click: bring back both windows (or hide them if both are open).
-- Drag: move the icon around the minimap.
local minimapBtn

local function positionMinimapButton()
  local angle = math.rad(TransmuteTimerDB.minimapAngle or 200)
  local r = (Minimap:GetWidth() / 2) + 5
  minimapBtn:ClearAllPoints()
  minimapBtn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function showAll()
  frame:Show(); TransmuteTimerDB.hidden = nil
  bar:Show(); TransmuteTimerDB.barHidden = nil
end

local function createMinimapButton()
  if minimapBtn or not Minimap then return end
  minimapBtn = CreateFrame("Button", "TransmuteTimerMinimapButton", Minimap)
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
  icon:SetTexture(iconFor(TRANSMUTES[3])) -- Arcanite Bar
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  local border = minimapBtn:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetPoint("TOPLEFT")

  minimapBtn:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
      SlashCmdList["TRANSMUTETIMER"]("list")
      return
    end
    if frame:IsShown() and bar:IsShown() then
      frame:Hide(); TransmuteTimerDB.hidden = true
      bar:Hide(); TransmuteTimerDB.barHidden = true
    else
      showAll()
    end
  end)

  minimapBtn:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local s = Minimap:GetEffectiveScale()
      TransmuteTimerDB.minimapAngle = math.deg(math.atan2(cy / s - my, cx / s - mx))
      positionMinimapButton()
    end)
  end)
  minimapBtn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)

  minimapBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("TransmuteTimer")
    GameTooltip:AddLine("Left click: show / hide windows", 1, 1, 1)
    GameTooltip:AddLine("Right click: print timers", 1, 1, 1)
    GameTooltip:AddLine("Drag: move icon", 1, 1, 1)
    GameTooltip:Show()
  end)
  minimapBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  positionMinimapButton()
  if TransmuteTimerDB.minimapHidden then minimapBtn:Hide() end
end

-- ================= READY ALERT =================
local function checkAlerts()
  local now = time()
  for ckey, c in pairs(TransmuteTimerDB.chars) do
    for _, t in ipairs(TRANSMUTES) do
      local e = c[t.key]
      if e and e.known and (e.readyAt or 0) > 0 and e.readyAt <= now and not e.alerted then
        e.alerted = true
        print_("|cff00ff00TransmuteTimer:|r " .. coloredName(ckey) .. " – " .. t.spell .. " is |cff00ff00READY|r")
        if READY_SOUND and PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then
          PlaySound(SOUNDKIT.RAID_WARNING)
        end
      end
    end
  end
end

-- ================= REFRESH =================
local refreshPending = false
local function refresh()
  refreshPending = false
  scanSpells()
  rebuild()
end

local function queueRefresh(delay)
  if refreshPending then return end
  refreshPending = true
  C_Timer.After(delay or 0.5, refresh)
end

-- ================= EVENTS =================
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("SPELLS_CHANGED")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:RegisterEvent("SPELL_UPDATE_COOLDOWN")
f:RegisterEvent("TRADE_SKILL_SHOW")
f:RegisterEvent("TRADE_SKILL_LIST_UPDATE")
f:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")

f:SetScript("OnEvent", function(_, event, arg1, arg2, arg3)
  if event == "ADDON_LOADED" then
    if arg1 == ADDON_NAME then
      initDB()
      f:UnregisterEvent("ADDON_LOADED")
    end
    return
  end

  if event == "PLAYER_LOGIN" then
    initDB()
    migrateKeys()
    fixSavedTimes()
    myKey = UnitName("player")
    local _, class = UnitClass("player")
    charData().class = class
    resolveIds()
    scanSpells()
    if TransmuteTimerDB.barLocked == nil then TransmuteTimerDB.barLocked = TransmuteTimerDB.locked end
    createUI()
    createBar()
    createMinimapButton()
    C_Timer.NewTicker(5, checkAlerts)
    C_Timer.After(5, function() scanSpells(); rebuild() end) -- cooldowns can arrive late at login
    print_("|cff00ff00TransmuteTimer loaded|r – /tmt for commands")
    return
  end

  if not myKey then return end

  if event == "PLAYER_REGEN_ENABLED" then
    if pendingAttrs then applyButtonAttributes() end
  elseif event == "SPELLS_CHANGED" then
    resolveIds()
    applyButtonAttributes()
    queueRefresh(1)
  elseif event == "SPELL_UPDATE_COOLDOWN" then
    queueRefresh(0.5)
  elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" then
    scanTradeSkill()
    rebuild()
    -- Crafting is only allowed straight from a click, so after opening Alchemy we only ask for a second click
    if pendingCraft and tradeSkillReady() then
      print_("|cffffff00TransmuteTimer: Alchemy is open – click " .. pendingCraft.short .. " again.|r")
      pendingCraft = nil
    end
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    local t = matchCast(arg3)
    if t then
      setReadyIn(t, t.cd or DEFAULT_COOLDOWN)
      rebuild()
      -- replace the estimate with the real cooldown once the game reports it
      C_Timer.After(1, function() scanSpells(); scanTradeSkill(); rebuild() end)
    end
  end
end)

-- ================= SLASH COMMANDS =================
SLASH_TRANSMUTETIMER1 = "/tmt"
SLASH_TRANSMUTETIMER2 = "/transmute"
SlashCmdList["TRANSMUTETIMER"] = function(cmd)
  local raw = strtrim(cmd or "")
  local lower = string.lower(raw)

  if lower == "show" then
    frame:Show(); TransmuteTimerDB.hidden = nil
  elseif lower == "hide" then
    frame:Hide(); TransmuteTimerDB.hidden = true
  elseif lower == "" or lower == "toggle" then
    if frame:IsShown() then frame:Hide(); TransmuteTimerDB.hidden = true
    else frame:Show(); TransmuteTimerDB.hidden = nil end
  elseif lower == "bar" then
    if bar:IsShown() then bar:Hide(); TransmuteTimerDB.barHidden = true
    else bar:Show(); TransmuteTimerDB.barHidden = nil end
  elseif lower == "bar show" then
    bar:Show(); TransmuteTimerDB.barHidden = nil
  elseif lower == "bar hide" then
    bar:Hide(); TransmuteTimerDB.barHidden = true
  elseif lower == "lock" then
    TransmuteTimerDB.locked = true; TransmuteTimerDB.barLocked = true; updateLockButton()
  elseif lower == "unlock" then
    TransmuteTimerDB.locked = nil; TransmuteTimerDB.barLocked = nil; updateLockButton()
  elseif lower == "minimap" then
    TransmuteTimerDB.minimapHidden = not TransmuteTimerDB.minimapHidden
    if minimapBtn then minimapBtn:SetShown(not TransmuteTimerDB.minimapHidden) end
  elseif lower == "showall" then
    showAll()
  elseif lower == "list" then
    local now, any = time(), false
    for ckey, c in pairs(TransmuteTimerDB.chars) do
      for _, t in ipairs(TRANSMUTES) do
        local e = c[t.key]
        if e and e.known then
          any = true
          local left = (e.readyAt or 0) - now
          print_("  " .. coloredName(ckey) .. " " .. t.short .. ": " ..
            (left > 0 and formatTime(left) or "|cff00ff00READY|r"))
        end
      end
    end
    if not any then print_("|cffffff00TransmuteTimer: nothing tracked yet.|r") end
  elseif lower:find("^forget ") then
    local who = string.lower(raw:match("^%S+%s+(.+)$") or "")
    local removed = false
    for ckey in pairs(TransmuteTimerDB.chars) do
      local name = string.lower(ckey:match("^([^-]+)") or ckey)
      if name == who or string.lower(ckey) == who then
        TransmuteTimerDB.chars[ckey] = nil
        removed = true
      end
    end
    print_(removed and "|cffffff00TransmuteTimer: removed.|r" or "|cffff0000TransmuteTimer: no such character.|r")
    rebuild()
  elseif lower == "debug" then
    TransmuteTimerDB.debug = not TransmuteTimerDB.debug
    print_("|cffffff00TransmuteTimer debug: " .. (TransmuteTimerDB.debug and "on" or "off") .. "|r")
  elseif lower == "test" then
    print_("|cffffff00TransmuteTimer test (" .. tostring(myKey) .. "):|r")
    print_("  ActionButtonUseKeyDown = " .. tostring(GetCVarBool and GetCVarBool("ActionButtonUseKeyDown")))
    local tsOpen = C_TradeSkillUI and C_TradeSkillUI.IsTradeSkillReady and C_TradeSkillUI.IsTradeSkillReady()
    print_("  Alchemy window ready = " .. tostring(tsOpen))
    for i, t in ipairs(TRANSMUTES) do
      local learned
      if C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo then
        local ok, info = pcall(C_TradeSkillUI.GetRecipeInfo, t.altId or t.id)
        learned = ok and info and info.learned
      end
      local b = buttons[i]
      print_(string.format("  %d %s: id=%s spellKnown=%s recipeLearned=%s name=%s button=%s",
        i, t.short, tostring(t.altId or t.id), tostring(knowsSpell(t.altId or t.id)), tostring(learned),
        tostring(spellName(t.altId or t.id)), b and "craft" or "-"))
    end
  elseif lower == "reset" then
    TransmuteTimerDB.chars[myKey] = { class = select(2, UnitClass("player")) }
    scanSpells(); scanTradeSkill(); rebuild()
    print_("|cffffff00TransmuteTimer: this character rescanned.|r")
  else
    print_("|cffffff00TransmuteTimer commands:|r")
    print_("|cffffff00  /tmt|r  (show/hide window)")
    print_("|cffffff00  /tmt show | hide | lock | unlock|r")
    print_("|cffffff00  /tmt bar|r  (show/hide the transmute buttons)")
    print_("|cffffff00  /tmt showall|r  (bring back both windows)")
    print_("|cffffff00  /tmt minimap|r  (show/hide the minimap icon)")
    print_("|cffffff00  Macro/keybind: /click TransmuteTimerButtonN|r")
    for i, t in ipairs(TRANSMUTES) do
      print_("|cffffff00    " .. i .. " = " .. t.spell .. "|r")
    end
    print_("|cffffff00  /tmt list|r  (print timers to chat)")
    print_("|cffffff00  /tmt forget Name|r  (remove a character)")
    print_("|cffffff00  /tmt reset|r  (rescan this character)")
  end
end
