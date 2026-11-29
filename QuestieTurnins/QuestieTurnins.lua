-- QuestieTurnins (WoW Forever, interface 16001)
-- Adds a button to the world map (under Questie's own button).
--   Left click : turn-ins only ON / OFF  -> the map shows only the "?" turn-in icons
--   Right click: daily quests also ON / OFF -> also show the "!" of daily quests you can pick up
--   Shift + left click: filter the minimap too ON / OFF
--   Ctrl + left click : also hide OneForAll's map icons and GatherMate2's herb / fishing nodes ON / OFF (default ON)
-- Questie itself is not changed, so Questie updates don't remove this.
-- Commands: /qturnin  (toggle | dailies | minimap)

local ADDON_NAME = ...

local ICON = "Interface\\AddOns\\Questie\\Icons\\complete"

local function print_(msg) DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00QuestieTurnins:|r " .. msg) end

local db
local QuestieDB, QuestieQuest
local button

-- ================= FILTER =================
local function isDaily(questId)
  if not (QuestieDB and QuestieDB.IsDailyQuest) then return false end
  local ok, res = pcall(QuestieDB.IsDailyQuest, questId)
  return ok and res and true or false
end

-- true = our filter hides this icon
local function filterHides(icon)
  if not (db and db.enabled) then return false end
  if icon.miniMapIcon and not db.minimap then return false end
  local data = icon.data
  if not data then return false end
  if data.Type == "complete" then return false end                         -- turn-in: always shown
  if db.dailies and data.Type == "available" and isDaily(data.Id) then      -- daily you can pick up
    return false
  end
  return true -- objectives (monster/object/item/event) and normal available quests
end

local originalShouldBeHidden

local function wrappedShouldBeHidden(self)
  if originalShouldBeHidden(self) then return true end
  return filterHides(self)
end

local function hookQuestie()
  if not QuestieLoader then return false end
  local QuestieFrame = QuestieLoader:ImportModule("QuestieFrame")
  local private = QuestieFrame and QuestieFrame.private
  if not (private and private.ShouldBeHidden) then return false end
  QuestieDB = QuestieLoader:ImportModule("QuestieDB")
  QuestieQuest = QuestieLoader:ImportModule("QuestieQuest")

  originalShouldBeHidden = private.ShouldBeHidden
  private.ShouldBeHidden = wrappedShouldBeHidden -- new icon frames get this

  -- icon frames Questie already made
  local i = 1
  while _G["QuestieFrame" .. i] do
    local f = _G["QuestieFrame" .. i]
    if f.ShouldBeHidden == originalShouldBeHidden then f.ShouldBeHidden = wrappedShouldBeHidden end
    i = i + 1
  end
  return true
end

-- hide what should be hidden now, show what is allowed again
local function refreshIcons()
  if not (QuestieQuest and QuestieQuest.ToggleQuestNotes) then return end
  QuestieQuest.ToggleQuestNotes(false) -- hides icons whose ShouldBeHidden is true
  QuestieQuest.ToggleQuestNotes(true)  -- shows icons whose ShouldBeHidden is false
end

-- ================= OTHER ADDONS ON THE MAP =================
-- While the filter is on, these are hidden on the world map too (their own settings are not changed):
--   OneForAll: landmark icons (dungeons, flight masters, ships, books...), guild member dots, quest icons
--   GatherMate2: herb and fishing nodes
local GM_HIDE = { ["Herb Gathering"] = true, ["Fishing"] = true }
local cloaked = {} -- frames we hid: [frame] = true

local function hideOthersOn()
  return db and db.enabled and db.others ~= false
end

-- a OneForAll map pin: unnamed frame on the map canvas with its own .tex and the pool's "in use" field
local function isOneForAllPin(f)
  if f:GetName() or f.owningMap or type(f.tex) ~= "table" then return false end
  return f.entry ~= nil or f.m ~= nil or f.spot ~= nil
end

local function cloak()
  if not (WorldMapFrame and WorldMapFrame:IsShown()) then return end
  local child = WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
  if child then
    for _, f in ipairs({ child:GetChildren() }) do
      if f:IsShown() and isOneForAllPin(f) then
        f:Hide()
        cloaked[f] = true
      end
    end
  end
  if WorldMapFrame.EnumeratePinsByTemplate then
    pcall(function()
      for pin in WorldMapFrame:EnumeratePinsByTemplate("GatherMate2WorldMapPinTemplate") do
        if pin:IsShown() and GM_HIDE[pin.nodeType] then
          pin:Hide()
          cloaked[pin] = true
        end
      end
    end)
  end
end

-- show again what we hid and what is still in use by its addon
local function uncloak()
  for f in pairs(cloaked) do
    local inUse = isOneForAllPin(f) or (f.nodeType and GM_HIDE[f.nodeType] and f.owningMap)
    if inUse then f:Show() end
  end
  wipe(cloaked)
end

local function applyOthers()
  if hideOthersOn() then cloak() else uncloak() end
end

-- the addons redraw their pins when the map opens, changes zone or zooms, and OneForAll's guild dots every few
-- seconds: a small watcher on the open map hides them again (it doesn't run while the map is closed)
local function setupWatcher()
  if not WorldMapFrame then return end
  local watcher = CreateFrame("Frame", nil, WorldMapFrame)
  local t = 0
  watcher:SetScript("OnUpdate", function(_, el)
    t = t + el
    if t < 0.2 then return end
    t = 0
    if hideOthersOn() then cloak() end
  end)
  local function soon() if hideOthersOn() then C_Timer.After(0, cloak) end end
  WorldMapFrame:HookScript("OnShow", soon)
  if WorldMapFrame.OnMapChanged then hooksecurefunc(WorldMapFrame, "OnMapChanged", soon) end
  if WorldMapFrame.OnCanvasScaleChanged then hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", soon) end
end

-- ================= BUTTON =================
local function updateButton()
  if not button then return end
  button.ActiveTexture:SetShown(db.enabled)
  button.Icon:SetDesaturated(not db.enabled)
  button.Icon:SetAlpha(db.enabled and 1 or 0.7)
end

local function showTooltip(self)
  GameTooltip:SetOwner(self, "ANCHOR_NONE")
  GameTooltip:ClearLines()
  GameTooltip:SetPoint("TOPLEFT", self, "TOPRIGHT", 2, 0)
  GameTooltip:AddLine("Questie: turn-ins only", 1, 0.82, 0)
  local on, off = "|cff00ff00ON|r", "|cffff4040OFF|r"
  GameTooltip:AddDoubleLine("Turn-ins only", db.enabled and on or off, 1, 1, 1)
  GameTooltip:AddDoubleLine("Daily quests also", db.dailies and on or off, 1, 1, 1)
  GameTooltip:AddDoubleLine("Minimap too", db.minimap and on or off, 1, 1, 1)
  GameTooltip:AddDoubleLine("Hide OneForAll + herbs/fishing", db.others ~= false and on or off, 1, 1, 1)
  GameTooltip:AddLine(" ")
  GameTooltip:AddDoubleLine("|cff80c0ffLeft click|r", "turn-ins only on / off", 1, 1, 1, 1, 1, 1)
  GameTooltip:AddDoubleLine("|cff80c0ffRight click|r", "daily quests also on / off", 1, 1, 1, 1, 1, 1)
  GameTooltip:AddDoubleLine("|cff80c0ffShift + left click|r", "minimap too on / off", 1, 1, 1, 1, 1, 1)
  GameTooltip:AddDoubleLine("|cff80c0ffCtrl + left click|r", "OneForAll + herbs/fishing on / off", 1, 1, 1, 1, 1, 1)
  GameTooltip:Show()
end

local function changed(msg)
  updateButton()
  refreshIcons()
  applyOthers()
  if button and GameTooltip:IsShown() and GameTooltip:GetOwner() == button then showTooltip(button) end
  if msg then print_(msg) end
end

local function toggleEnabled()
  db.enabled = not db.enabled
  changed("turn-ins only " .. (db.enabled and "|cff00ff00ON|r" or "|cffff4040OFF|r"))
end

local function toggleDailies()
  db.dailies = not db.dailies
  changed("daily quests also " .. (db.dailies and "|cff00ff00ON|r" or "|cffff4040OFF|r"))
end

local function toggleMinimap()
  db.minimap = not db.minimap
  changed("minimap filtering " .. (db.minimap and "|cff00ff00ON|r" or "|cffff4040OFF|r"))
end

local function toggleOthers()
  db.others = (db.others == false)
  changed("hide OneForAll + herbs/fishing " .. (db.others and "|cff00ff00ON|r" or "|cffff4040OFF|r"))
end

local function buildButton(b)
  b:SetSize(32, 32)
  local bg = b:CreateTexture(nil, "BACKGROUND")
  bg:SetSize(25, 25)
  bg:SetPoint("TOPLEFT", 2, -4)
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  b.Icon = b:CreateTexture(nil, "ARTWORK")
  b.Icon:SetSize(20, 20)
  b.Icon:SetPoint("TOPLEFT", 6, -6)
  b.Icon:SetTexture(ICON)
  local border = b:CreateTexture(nil, "OVERLAY", nil, 1)
  border:SetSize(54, 54)
  border:SetPoint("TOPLEFT")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  b.ActiveTexture = b:CreateTexture(nil, "OVERLAY", nil, 2)
  b.ActiveTexture:SetAllPoints()
  b.ActiveTexture:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Toggle")
  b.ActiveTexture:SetBlendMode("ADD")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")

  b.Refresh = function() end -- the Krowi button library calls this when the map changes
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnClick", function(_, mouse)
    if mouse == "RightButton" then toggleDailies()
    elseif IsControlKeyDown() then toggleOthers()
    elseif IsShiftKeyDown() then toggleMinimap()
    else toggleEnabled() end
  end)
  b:SetScript("OnEnter", showTooltip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function createButton()
  if button or not WorldMapFrame then return end
  local KButtons = LibStub and LibStub("Krowi_WorldMapButtons-1.4", true)
  if KButtons then
    -- same stack as Questie's own map button (top-left corner of the map)
    button = KButtons:Add(nil, "BUTTON")
    buildButton(button)
    button:SetFrameStrata("HIGH")
    if KButtons.SetPoints then KButtons.SetPoints() end
  else
    button = CreateFrame("Button", "QuestieTurninsMapButton", WorldMapFrame)
    buildButton(button)
    button:SetFrameStrata("HIGH")
    button:SetPoint("TOPLEFT", WorldMapFrame:GetCanvasContainer() or WorldMapFrame, "TOPLEFT", 3, -64)
  end
  updateButton()
end

-- ================= EVENTS =================
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(_, event, arg)
  if event == "ADDON_LOADED" and arg == ADDON_NAME then
    QuestieTurninsDB = QuestieTurninsDB or {}
    db = QuestieTurninsDB
    if db.dailies == nil then db.dailies = true end
    if not hookQuestie() then
      print_("|cffff4040couldn't hook Questie (Questie version changed?)|r")
    end
  elseif event == "PLAYER_LOGIN" then
    -- after Questie has added its own map button, so ours comes below it
    setupWatcher()
    C_Timer.After(2, function()
      createButton()
      if db.enabled then refreshIcons() end
    end)
  end
end)

-- ================= SLASH =================
SLASH_QUESTIETURNINS1 = "/qturnin"
SlashCmdList["QUESTIETURNINS"] = function(cmd)
  cmd = strtrim(cmd or ""):lower()
  if cmd == "" or cmd == "toggle" then toggleEnabled()
  elseif cmd == "dailies" or cmd == "daily" then toggleDailies()
  elseif cmd == "minimap" then toggleMinimap()
  elseif cmd == "others" then toggleOthers()
  else
    print_("/qturnin – turn-ins only on/off,  /qturnin dailies – daily quests also on/off,  /qturnin minimap – minimap too on/off,  /qturnin others – hide OneForAll + herbs/fishing on/off")
  end
end
