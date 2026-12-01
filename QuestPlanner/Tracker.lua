-- QuestPlanner - quest tracker (Questie style)
-- The quests in your quest log that QuestPlanner lists (class and dungeon quests and their pre-quests;
-- /qpt planner: every quest) with their objectives, grouped by zone (your zone first).
-- Shown everywhere, also in dungeons and raids. Movable, can be minimized or hidden.
--   click a quest          objectives open / closed
--   shift + click          quest link in chat
--   ctrl + click           open the quest in the quest log
--   right click            turn-in NPC on the map (done quests) / quest giver
--   alt + click            stop tracking this quest (/qpt all brings them back)
--   item button (left)     use the quest item (Blizzard's quest item or Questie's data)
--   header: drag = move, right click = lock, "-" = minimize, "x" = hide
-- /qpt               show / hide          /qpt lock      lock / unlock the position
-- /qpt zone          only your zone       /qpt reset     back to the default position
-- /qpt blizz         Blizzard's own tracker on / off  /qpt all   track every quest again
local _, ns = ...

local WIDTH, LINE, MAXH = 260, 14, 460
local T                     -- db.tracker
local frame, content, title, minBtn
local lines, used = {}, 0
local scroll = 0
local pending = false

local function A() return ns.api end
local function msg(t) DEFAULT_CHAT_FRAME:AddMessage("|cffffd100QuestPlanner tracker:|r " .. t) end

-- ================= SETTINGS =================
local function settings()
  local db = A() and A().db()
  if not db then return nil end
  db.tracker = db.tracker or {}
  T = db.tracker
  if T.shown == nil then T.shown = true end
  if T.hideBlizz == nil then T.hideBlizz = true end
  if T.onlyPlanned == nil then T.onlyPlanned = true end
  T.collapsed = T.collapsed or {}
  T.untracked = T.untracked or {}
  return T
end

-- ================= QUEST LOG =================
-- every quest of the quest log: { index, id, title, level, complete, failed, zone, obj = { {text, done} } }
local function objectives(i, qid)
  local obj = {}
  if qid and C_QuestLog and C_QuestLog.GetQuestObjectives then
    local ok, list = pcall(C_QuestLog.GetQuestObjectives, qid)
    if ok and type(list) == "table" then
      for _, o in ipairs(list) do
        if o.text and o.text ~= "" then obj[#obj + 1] = { text = o.text, done = o.finished } end
      end
      return obj
    end
  end
  local nObj = GetNumQuestLeaderBoards and GetNumQuestLeaderBoards(i) or 0
  for j = 1, nObj do
    local text, _, finished = GetQuestLogLeaderBoard(j, i)
    if text then obj[#obj + 1] = { text = text, done = finished } end
  end
  return obj
end

local function entry(i)
  if C_QuestLog and C_QuestLog.GetInfo then
    local info = C_QuestLog.GetInfo(i)
    if not info then return end
    local qid = info.questID
    local complete = info.isComplete
    if complete == nil and qid and C_QuestLog.IsComplete then complete = C_QuestLog.IsComplete(qid) end
    local failed = qid and C_QuestLog.IsFailed and C_QuestLog.IsFailed(qid)
    return info.title, info.level, info.isHeader, (complete == 1 or complete == true), (failed or complete == -1), qid
  end
  local t, level, _, isHeader, _, isComplete, _, qid = GetQuestLogTitle(i)
  return t, level, isHeader, (isComplete == 1 or isComplete == true), isComplete == -1, qid
end

local function numEntries()
  if C_QuestLog and C_QuestLog.GetNumQuestLogEntries then return C_QuestLog.GetNumQuestLogEntries() or 0 end
  return GetNumQuestLogEntries and GetNumQuestLogEntries() or 0
end

local function readLog()
  local out, zone = {}, nil
  for i = 1, numEntries() do
    local t, level, isHeader, complete, failed, qid = entry(i)
    if isHeader then
      zone = t
    elseif t then
      local q = { index = i, id = qid, title = t, level = level or 0, zone = zone or "?",
        complete = complete, failed = failed and true or false, obj = objectives(i, qid) }
      q.noObj = #q.obj == 0 and not q.complete -- deliver / talk to: go to the NPC
      out[#out + 1] = q
    end
  end
  return out
end

local function diffColor(level)
  if GetQuestDifficultyColor then
    local c = GetQuestDifficultyColor(level)
    if c then return string.format("ff%02x%02x%02x", math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5)) end
  end
  return "ffffd100"
end

-- ================= BLIZZARD TRACKER =================
local blizzHooked = false
local function blizzard()
  local w = _G.QuestWatchFrame or _G.ObjectiveTrackerFrame
  if not w then return end
  if not blizzHooked then
    blizzHooked = true
    hooksecurefunc(w, "Show", function(self)
      if T and T.hideBlizz and T.shown then self:Hide() end
    end)
  end
  if T.hideBlizz and T.shown then w:Hide() else w:Show() end
end

-- ================= QUEST ITEMS =================
-- An item the quest needs you to use: Blizzard's quest item, else Questie's data (the item the
-- quest gives you, required source items, objective items) - only when it is in your bags and
-- has a use (like Questie's tracker).
local QuestieDB
local function questie()
  if QuestieDB == nil then
    QuestieDB = false
    if QuestieLoader and QuestieLoader.ImportModule then
      local ok, m = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieDB")
      if ok and m then QuestieDB = m end
    end
  end
  return QuestieDB or nil
end

local function count(id) return (GetItemCount and GetItemCount(id) or 0) end
local function usable(id)
  return id and count(id) > 0 and ((GetItemSpell and GetItemSpell(id)) or (IsEquippableItem and IsEquippableItem(id)))
end

local function questItem(q)
  if GetQuestLogSpecialItemInfo then
    local ok, link, _, _, showWhenComplete = pcall(GetQuestLogSpecialItemInfo, q.index)
    local id = ok and link and tonumber(link:match("item:(%d+)"))
    if id and (not q.complete or showWhenComplete) and count(id) > 0 then return id end
  end
  if q.complete or not q.id then return end
  local db = questie()
  if not (db and db.GetQuest) then return end
  local ok, quest = pcall(db.GetQuest, q.id)
  if not (ok and type(quest) == "table") then return end
  if usable(quest.sourceItemId) then return quest.sourceItemId end
  for _, id in pairs(quest.requiredSourceItems or {}) do if usable(id) then return id end end
  for _, o in pairs(quest.ObjectiveData or {}) do
    if o.Type == "item" and usable(o.Id) then return o.Id end
  end
end

-- secure item buttons left of the tracker (parent UIParent: they are protected, the tracker isn't)
local ITEM = 18
local itemBtns = {}
local itemDirty = false
local function itemButton(i)
  local b = itemBtns[i]
  if b then return b end
  b = CreateFrame("Button", "QuestPlannerTrackerItem" .. i, UIParent, "SecureActionButtonTemplate")
  b:SetSize(ITEM, ITEM)
  b:SetFrameStrata("MEDIUM")
  b:RegisterForClicks("AnyUp", "AnyDown")
  b:SetAttribute("type", "item")
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetAllPoints()
  b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
  b.count:SetPoint("BOTTOMRIGHT", 2, -1)
  b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
  b.cd:SetAllPoints()
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  b:SetScript("OnEnter", function(self)
    if not self.itemID then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetItemByID(self.itemID)
    GameTooltip:AddLine("Click: use", 0.5, 1, 0.5)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:Hide()
  itemBtns[i] = b
  return b
end

local function itemCooldowns()
  for _, b in ipairs(itemBtns) do
    if b:IsShown() and b.itemID then
      local f = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
      local start, dur, enable = 0, 0, 0
      if f then start, dur, enable = f(b.itemID) end
      if b.cd.SetCooldown and start and dur then b.cd:SetCooldown(start, dur) end
      local n = count(b.itemID)
      b.count:SetText(n > 1 and n or "")
    end
  end
end

-- place = { { item = id, y = offset from the tracker's top }, ... }
local function layoutItems(place)
  if InCombatLockdown and InCombatLockdown() then itemDirty = true return end
  itemDirty = false
  local left, top = frame:GetLeft(), frame:GetTop()
  local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
  local n = 0
  if left and top and frame:IsShown() then
    for _, p in ipairs(place) do
      n = n + 1
      local b = itemButton(n)
      b.itemID = p.item
      b:SetAttribute("item", "item:" .. p.item)
      b.icon:SetTexture((GetItemIcon and GetItemIcon(p.item)) or "Interface\\Icons\\INV_Misc_QuestionMark")
      b:ClearAllPoints()
      b:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", (left - 3) * scale, (top - p.y + 2) * scale)
      b:Show()
    end
  end
  for i = n + 1, #itemBtns do
    itemBtns[i].itemID = nil
    itemBtns[i]:Hide()
  end
  itemCooldowns()
end

-- ================= ACTIONS =================
local locCache = {}
local function turnInLoc(q)
  local api = A()
  if not (api and q.id) then return end
  local key = q.id .. (q.complete and "e" or "s")
  local c = locCache[key]
  if c == nil then
    if q.complete and api.endLoc then c = api.endLoc(q.id, q.title)
    elseif api.startLoc then c = api.startLoc(q.id, q.title) end
    locCache[key] = c or false
  end
  return c or nil
end

local function openLog(q)
  if QuestMapFrame_OpenToQuestDetails and q.id then pcall(QuestMapFrame_OpenToQuestDetails, q.id) return end
  if not QuestLogFrame then return end
  ShowUIPanel(QuestLogFrame)
  pcall(SelectQuestLogEntry, q.index)
  if QuestLog_SetSelection then pcall(QuestLog_SetSelection, q.index) end
  if QuestLog_Update then pcall(QuestLog_Update) end
end

local refresh
local function questClick(q, button)
  if button == "RightButton" then
    local loc = turnInLoc(q)
    if loc and A().showMap then A().showMap(loc)
    else msg("no map position for " .. q.title) end
  elseif IsShiftKeyDown() then
    if ns.LinkQuest and q.id then ns.LinkQuest(q.id, q.title, q.level) end
  elseif IsControlKeyDown() then
    openLog(q)
  elseif IsAltKeyDown() then
    if q.id then T.untracked[q.id] = true end
    msg(q.title .. " is no longer tracked (/qpt all brings it back)")
    refresh()
  else
    local key = q.id or q.title
    T.collapsed[key] = not T.collapsed[key] or nil
    refresh()
  end
end

-- ================= LINES =================
local function line()
  used = used + 1
  local b = lines[used]
  if not b then
    b = CreateFrame("Button", nil, content)
    b:SetHeight(LINE)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("LEFT")
    b.text:SetPoint("RIGHT")
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(false)
    b.text:SetShadowOffset(1, -1)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    b:SetScript("OnEnter", function(self)
      if not self.tip then return end
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      for i, l in ipairs(self.tip) do
        if i == 1 then GameTooltip:AddLine(l, 1, 0.82, 0) else GameTooltip:AddLine(l, 0.8, 0.8, 0.8, true) end
      end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    lines[used] = b
  end
  b:Show()
  b.tip, b.q = nil, nil
  b:SetScript("OnClick", nil)
  b:EnableMouseWheel(true)
  b:SetScript("OnMouseWheel", function(_, d) frame:GetScript("OnMouseWheel")(frame, d) end)
  return b
end

local QTIP = {
  nil, "Click: objectives open / closed", "Shift + click: link in chat", "Ctrl + click: open in the quest log",
  "Right click: turn-in NPC on the map (quest giver while not done)", "Alt + click: stop tracking",
}

local rows = {}
local function addRow(text, indent, q, tip)
  rows[#rows + 1] = { text = text, indent = indent or 0, q = q, tip = tip }
end

-- ================= RENDER =================
function refresh()
  pending = false
  if not (frame and T) then return end
  frame:SetShown(T.shown)
  blizzard()
  if not T.shown then layoutItems({}) return end

  local quests = readLog()
  local here = GetRealZoneText and GetRealZoneText() or ""
  local sub = GetSubZoneText and GetSubZoneText() or ""
  local byZone, order = {}, {}
  local shownN = 0
  for _, q in ipairs(quests) do
    if not (q.id and T.untracked[q.id]) and (not T.zoneOnly or q.zone == here or q.zone == sub)
      and (not T.onlyPlanned or (q.id and ns.IsPlannedQuest and ns.IsPlannedQuest(q.id))) then
      if not byZone[q.zone] then byZone[q.zone] = {}; order[#order + 1] = q.zone end
      table.insert(byZone[q.zone], q)
      shownN = shownN + 1
    end
  end
  table.sort(order, function(a, b)
    local ha, hb = (a == here or a == sub), (b == here or b == sub)
    if ha ~= hb then return ha end
    return a < b
  end)

  local maxQ = (C_QuestLog and C_QuestLog.GetMaxNumQuestsCanAccept and C_QuestLog.GetMaxNumQuestsCanAccept()) or MAX_QUESTLOG_QUESTS or 20
  title:SetText("|cffffd100Quests|r  |cffaaaaaa" .. #quests .. "/" .. maxQ .. "|r" .. (T.onlyPlanned and ("  |cff9d9d9d" .. shownN .. " planner|r") or "") .. (T.zoneOnly and "  |cff9d9d9d(zone)|r" or "")
    .. (T.locked and "  |cff9d9d9d(locked)|r" or ""))
  minBtn.text:SetText(T.min and "+" or "-")

  for i = 1, #rows do rows[i] = nil end
  if not T.min then
    if shownN == 0 then
      addRow("|cff9d9d9d" .. (#quests == 0 and "No quests." or T.onlyPlanned and "No class or dungeon quests in your log (/qpt planner: all)." or "No quests here.") .. "|r", 4)
    end
    for _, z in ipairs(order) do
      local here1 = (z == here or z == sub)
      addRow((here1 and "|cff40ff40" or "|cffaaaaaa") .. z .. "|r", 0)
      for _, q in ipairs(byZone[z]) do
        local key = q.id or q.title
        local state = q.complete and "  |cff40ff40(Complete)|r" or q.failed and "  |cffff4040(Failed)|r" or ""
        local done, total = 0, #q.obj
        for _, o in ipairs(q.obj) do if o.done then done = done + 1 end end
        local cnt = (T.collapsed[key] and total > 0 and not q.complete) and ("  |cff9d9d9d" .. done .. "/" .. total .. "|r") or ""
        local tip = { "[" .. q.level .. "] " .. q.title }
        local what, kind = nil, nil
        if ns.QuestUnlocks then what, kind = ns.QuestUnlocks(q.id) end
        if what then tip[#tip + 1] = (kind == "attune" and "|cffff66ffAttunement:|r " or "|cffffd100Key quest:|r ") .. what end
        for i = 2, #QTIP do tip[#tip + 1] = QTIP[i] end
        local icon = ns.QuestBadge and ns.QuestBadge(q.id) or ""
        addRow(icon .. "|c" .. diffColor(q.level) .. "[" .. q.level .. "] " .. q.title .. "|r" .. state .. cnt, 6, q, tip)
        rows[#rows].item = questItem(q)
        if not T.collapsed[key] then
          if q.complete then
            local loc = turnInLoc(q)
            addRow("|cff40ff40Turn in" .. (loc and loc.label and (": |cffffffff" .. loc.label) or "") .. "|r", 16, q, tip)
          elseif q.noObj then
            local loc = turnInLoc(q)
            addRow("|cff9d9d9dGo to" .. (loc and loc.label and (": " .. loc.label) or " the quest NPC") .. "|r", 16, q, tip)
          end
          if not q.complete then
            for _, o in ipairs(q.obj) do
              addRow((o.done and "|cff40ff40" or "|cffcccccc") .. "- " .. o.text .. "|r", 16, q, tip)
            end
          end
        end
      end
    end
  end

  -- scroll: keep the frame at most MAXH high, the wheel moves the list
  local visible = math.floor((MAXH - 26) / LINE)
  if scroll > #rows - visible then scroll = math.max(0, #rows - visible) end
  used = 0
  for i = 1, #lines do lines[i]:Hide() end
  local y, n = 0, 0
  local place = {}
  for i = scroll + 1, math.min(#rows, scroll + visible) do
    local r = rows[i]
    if r.item then place[#place + 1] = { item = r.item, y = 22 + y } end
    local b = line()
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", content, "TOPLEFT", r.indent, -y)
    b:SetPoint("RIGHT", content, "RIGHT", 0, 0)
    b.text:SetText(r.text)
    if r.q then
      local q = r.q
      b.tip = r.tip
      b:SetScript("OnClick", function(_, button) questClick(q, button) end)
    end
    y = y + LINE
    n = n + 1
  end
  local more = #rows - (scroll + n)
  if scroll > 0 or more > 0 then
    local b = line()
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", content, "TOPLEFT", 4, -y)
    b:SetPoint("RIGHT", content, "RIGHT", 0, 0)
    b.text:SetText("|cff9d9d9d" .. (scroll > 0 and ("^ " .. scroll .. " more  ") or "") .. (more > 0 and ("v " .. more .. " more") or "") .. "  (mouse wheel)|r")
    y = y + LINE
  end
  content:SetHeight(math.max(1, y))
  frame:SetHeight(24 + (T.min and 0 or y + 4))
  layoutItems(place)
end

local function queue()
  if pending then return end
  pending = true
  if C_Timer and C_Timer.After then C_Timer.After(0.2, refresh) else refresh() end
end
ns.TrackerRefresh = queue

-- ================= FRAME =================
local function savePos()
  local x, y = frame:GetLeft(), frame:GetTop()
  if x and y then T.x, T.y = x, y end
end
local function place()
  frame:ClearAllPoints()
  if T.x and T.y then frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", T.x, T.y)
  else frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -90, -230) end
end

local function smallBtn(label, tipText, onClick)
  local b = CreateFrame("Button", nil, frame)
  b:SetSize(16, 16)
  b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  b.text:SetPoint("CENTER")
  b.text:SetText(label)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 1, 1, 0.15)
  b:SetScript("OnClick", onClick)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(tipText, 1, 1, 1)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

local function create()
  frame = CreateFrame("Frame", "QuestPlannerTracker", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  frame:SetWidth(WIDTH)
  frame:SetFrameStrata("LOW")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:EnableMouseWheel(true)
  if frame.SetBackdrop then
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
    frame:SetBackdropColor(0, 0, 0, 0.35)
  end
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self) if not T.locked then self:StartMoving() end end)
  frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); savePos(); refresh() end)
  frame:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" then
      T.locked = not T.locked
      msg(T.locked and "locked" or "unlocked - drag the header to move it")
      refresh()
    end
  end)
  frame:SetScript("OnMouseWheel", function(_, d)
    scroll = math.max(0, scroll - d * 3)
    refresh()
  end)

  title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 6, -5)
  local x = smallBtn("x", "Hide the tracker (/qpt shows it again)", function()
    T.shown = false
    msg("hidden - /qpt or Shift + click the minimap icon shows it again")
    refresh()
  end)
  x:SetPoint("TOPRIGHT", -3, -3)
  minBtn = smallBtn("-", "Minimize / open", function() T.min = not T.min; refresh() end)
  minBtn:SetPoint("RIGHT", x, "LEFT", -2, 0)

  content = CreateFrame("Frame", nil, frame)
  content:SetPoint("TOPLEFT", 4, -22)
  content:SetPoint("TOPRIGHT", -4, -22)
  content:SetHeight(1)
  place()
end

-- ================= EVENTS =================
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_WATCH_UPDATE", "UNIT_QUEST_LOG_CHANGED", "QUEST_ACCEPTED",
  "QUEST_REMOVED", "QUEST_TURNED_IN", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP",
  "BAG_UPDATE_DELAYED", "BAG_UPDATE_COOLDOWN", "PLAYER_REGEN_ENABLED" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    if not settings() then return end
    create()
    refresh()
  elseif not frame then
    return
  elseif event == "BAG_UPDATE_COOLDOWN" then
    itemCooldowns()
  elseif event == "PLAYER_REGEN_ENABLED" then
    if itemDirty then refresh() end
  else
    queue()
  end
end)

-- ================= SLASH =================
local function toggle()
  if not (T and frame) then return end
  T.shown = not T.shown
  refresh()
end
ns.TrackerToggle = toggle

SLASH_QUESTPLANNERTRACKER1 = "/qpt"
SlashCmdList["QUESTPLANNERTRACKER"] = function(cmd)
  if not (T and frame) then return end
  cmd = strtrim(cmd or ""):lower()
  if cmd == "lock" then
    T.locked = not T.locked
    msg(T.locked and "locked" or "unlocked")
  elseif cmd == "zone" then
    T.zoneOnly = not T.zoneOnly
    msg(T.zoneOnly and "only quests of your zone" or "all quests")
  elseif cmd == "reset" then
    T.x, T.y = nil, nil
    place()
    msg("position reset")
  elseif cmd == "blizz" then
    T.hideBlizz = not T.hideBlizz
    msg("Blizzard's quest tracker " .. (T.hideBlizz and "hidden" or "shown"))
  elseif cmd == "planner" then
    T.onlyPlanned = not T.onlyPlanned
    msg(T.onlyPlanned and "only QuestPlanner's class and dungeon quests (and their pre-quests)" or "every quest of your quest log")
  elseif cmd == "all" then
    wipe(T.untracked)
    msg("every quest is tracked again")
  elseif cmd == "help" then
    msg("/qpt show / hide, /qpt lock, /qpt zone (only your zone), /qpt reset (position), /qpt blizz (Blizzard's tracker), /qpt planner (only QuestPlanner's quests / all), /qpt all (track every quest again)")
    return
  else
    T.shown = not T.shown
  end
  refresh()
end
