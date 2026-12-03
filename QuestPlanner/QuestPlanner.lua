-- QuestPlanner (WoW Forever, interface 16001) - Slanoth83
-- Class quests and dungeon quests in one window, with their pre-quests.
--
-- All quest data comes from OneForAll (by Smoergi), read from its global table _G.OneForAll:
--   OneForAll.DUNGEONS              dungeons with their quests (pickup, turn-in, objective, rewards, notes)
--   OneForAll.QUEST_PREREQ_CHAINS   pre-quest chains of the dungeon quests
--   OneForAll.CLASS_QUESTS          class quest milestones (Bear Form, Voidwalker, Defensive Stance ...)
--   OneForAll.QUEST_PINS            QuestieDB quest givers (level, side, race / class masks, pre-quests)
--   OneForAll:QuestLoc / QuestEndLoc / ShowOnMap   quest giver positions and the "Map" buttons
-- OneForAll itself is not changed, so its updates bring new data here automatically.
--
-- /qplan            show / hide the window
-- /qplan minimap    minimap icon on / off
-- /qplan lock       lock / unlock the minimap icon
-- /qplan help       the instructions (also the Info button in the window; text in Help.lua)

local ADDON, ns = ...           -- ns: shared with Help.lua (ns.ShowHelp)

local OFA                      -- OneForAll's data table
local db                       -- QuestPlannerDB
local me                       -- the player: level, class, race, faction
local frame, N, M              -- window, nav list, main list
local view = "mine"            -- "mine" | "class:<i>" | "classall" | "dg:<i>"
local expanded = {}            -- [quest key] = true when its details are open
local search = ""

local GetItemInfo = GetItemInfo or (C_Item and C_Item.GetItemInfo)
local GetItemIcon = GetItemIcon or (C_Item and C_Item.GetItemIconByID)
local wipe = wipe or function(t) for k in pairs(t) do t[k] = nil end end

local function msg(s) DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffQuestPlanner:|r " .. tostring(s)) end

local GOLD = { 1, 0.82, 0 }

-- ================= PLAYER + FILTERS =================
local CLASS_ID = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, SHAMAN = 7, MAGE = 8, WARLOCK = 9, DRUID = 11 }
local CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local RACE_EN = { "Human", "Orc", "Dwarf", "Night Elf", "Undead", "Tauren", "Gnome", "Troll" }
local RACE_FACTION = { "Alliance", "Horde", "Alliance", "Alliance", "Horde", "Horde", "Alliance", "Horde" }

local function className(tok)
  return tok and ((LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[tok]) or tok) or nil
end
local function raceName(id)
  local info = id and C_CreatureInfo and C_CreatureInfo.GetRaceInfo and C_CreatureInfo.GetRaceInfo(id)
  return (info and info.raceName) or RACE_EN[id] or ("Race " .. tostring(id))
end

-- the real character
local function realPlayer()
  local cname, ctoken, cid = UnitClass("player")
  local rname, _, rid = UnitRace("player")
  return { className = cname, class = ctoken, classID = tonumber(cid), race = tonumber(rid), raceName = rname,
    faction = UnitFactionGroup("player") }
end

-- "me" = the faction / race / class whose quests are shown: your own, or what the filters at the top say
-- (nil = all). Done / in log / level are always your own character's.
local function readPlayer(own) -- own = true: your own character, filters ignored (Upgrades tab)
  local r = realPlayer()
  me = {
    className = r.className, class = r.class, classID = r.classID, race = r.race, faction = r.faction,
    level = UnitLevel("player") or 1, real = r,
  }
  local f, rc, c = db.fFaction or "me", db.fRace or "me", db.fClass or "me"
  if own then f, rc, c = "me", "me", "me" end
  if f == "all" then me.faction = nil elseif f ~= "me" then me.faction = f end
  if rc == "all" then me.race = nil elseif rc ~= "me" then me.race = tonumber(rc) end
  if c == "all" then me.class, me.classID, me.className = nil, nil, nil
  elseif c ~= "me" then me.class, me.classID, me.className = c, CLASS_ID[c], className(c) end
  me.side = (me.faction == "Horde" and "H") or (me.faction == "Alliance" and "A") or nil
  me.filtered = (f ~= "me" or rc ~= "me" or c ~= "me")
end

-- bit n (1 = lowest) of a race / class mask; an empty mask means everyone
local function hasBit(mask, n)
  mask = tonumber(mask)
  if not mask or mask == 0 or not n or n < 1 then return true end
  return math.floor(mask / 2 ^ (n - 1)) % 2 == 1
end
local function countBits(mask)
  mask = tonumber(mask) or 0
  local c = 0
  for i = 1, 12 do if math.floor(mask / 2 ^ (i - 1)) % 2 == 1 then c = c + 1 end end
  return c
end

-- ================= QUEST LOG / DONE =================
local logT, logById = nil, {}
local function readLog()
  local now = GetTime()
  if logT == now then return end
  logT = now
  wipe(logById)
  if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
    for i = 1, C_QuestLog.GetNumQuestLogEntries() or 0 do
      local info = C_QuestLog.GetInfo(i)
      if info and not info.isHeader and info.questID and info.questID ~= 0 then
        local done = info.isComplete or (C_QuestLog.IsComplete and C_QuestLog.IsComplete(info.questID))
        logById[info.questID] = done and true or false
      end
    end
  elseif GetNumQuestLogEntries and GetQuestLogTitle then
    for i = 1, GetNumQuestLogEntries() or 0 do
      local _, _, _, isHeader, _, isComplete, _, id = GetQuestLogTitle(i)
      if not isHeader and id and id ~= 0 then logById[id] = (isComplete and isComplete > 0) and true or false end
    end
  end
end
-- in the log?, objectives done?
local function inLog(id)
  if not id then return false, false end
  readLog()
  local v = logById[id]
  if v == nil then return false, false end
  return true, v
end
local function isDone(id)
  if not id then return false end
  if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then return C_QuestLog.IsQuestFlaggedCompleted(id) and true or false end
  if IsQuestFlaggedCompleted then return IsQuestFlaggedCompleted(id) and true or false end
  return false
end

-- ================= QUEST INDEX (OneForAll's QuestieDB pins + class quests) =================
local PIN, CQ -- [questID] = { name, lvl, req, side, race, cls, pre1, preA, giver, mapID, x, y }

local function split(s)
  local t = {}
  for v in (s .. "|"):gmatch("([^|]*)|") do t[#t + 1] = v end
  return t
end

local function buildIndex()
  if PIN then return end
  PIN, CQ = {}, {}
  -- QUEST_PINS[mapID]: "!x,y,giver" then "id|level|req|max|side|race|class|pre one-of|pre all-of|excluded|breadcrumb|name"
  for mapID, raw in pairs(OFA.QUEST_PINS or {}) do
    if type(raw) == "string" then
      local gx, gy, gname
      for line in raw:gmatch("[^\n]+") do
        local c = line:sub(1, 1)
        if c == "!" then
          local x, y, n = line:match("^!([%d.]+),([%d.]+),(.*)$")
          gx, gy, gname = tonumber(x), tonumber(y), n
        elseif c:match("%d") then
          local f = split(line)
          local id = tonumber(f[1])
          if id and #f >= 12 and not PIN[id] then
            PIN[id] = {
              lvl = tonumber(f[2]) or 0, req = tonumber(f[3]) or 0, side = f[5] or "",
              race = tonumber(f[6]) or 0, cls = tonumber(f[7]) or 0, pre1 = f[8] or "", preA = f[9] or "",
              name = table.concat(f, "|", 12), giver = gname, mapID = mapID, x = gx, y = gy,
            }
          end
        end
      end
    end
  end
  -- CLASS_QUESTS.quests[id] = "name|req|race mask|pre one-of|pre all-of|giver|mapID|x|y|..."
  local cq = OFA.CLASS_QUESTS and OFA.CLASS_QUESTS.quests or {}
  for id, s in pairs(cq) do
    local f = split(s)
    CQ[id] = {
      name = f[1], req = tonumber(f[2]) or 0, race = tonumber(f[3]) or 0, pre1 = f[4] or "", preA = f[5] or "",
      giver = f[6], mapID = tonumber(f[7]), x = tonumber(f[8]), y = tonumber(f[9]),
    }
  end
end

local function qinfo(id) return id and (CQ[id] or PIN[id]) end
local function qname(id) local p = qinfo(id); return p and p.name or ("Quest " .. tostring(id)) end

-- pre-quests of a quest: (one of these, all of these) as "a/b" strings
local function preOf(id)
  local c = CQ[id]
  if c and (c.pre1 ~= "" or c.preA ~= "") then return c.pre1, c.preA end
  local p = PIN[id]
  if p then return p.pre1, p.preA end
  return "", ""
end

-- can this character ever take the quest (side / race / class)
local function eligibleId(id)
  local p = PIN[id]
  if p then
    return (p.side == "" or not me.side or p.side == me.side) and hasBit(p.race, me.race) and hasBit(p.cls, me.classID)
  end
  local c = CQ[id]
  if c then return hasBit(c.race, me.race) end
  return true
end

-- all pre-quests (in their own order) are done and none is missing
local function canTake(id)
  if isDone(id) or inLog(id) then return false end
  local p1, pA = preOf(id)
  for pid in pA:gmatch("%d+") do if not isDone(tonumber(pid)) then return false end end
  if p1 ~= "" then
    for pid in p1:gmatch("%d+") do if isDone(tonumber(pid)) then return true end end
    return false
  end
  return true
end

-- ================= LOCATIONS / MAP =================
local function mapName(mapID)
  local i = mapID and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
  return i and i.name
end
local function ownLoc(id)
  local p = qinfo(id)
  if p and p.mapID and p.x and p.y then
    local z = mapName(p.mapID)
    return { mapID = p.mapID, x = p.x, y = p.y, label = (p.giver or "?") .. (z and (", " .. z) or "") }
  end
end
local function startLoc(id, text)
  if OFA.QuestLoc then
    local ok, loc = pcall(OFA.QuestLoc, OFA, id, text)
    if ok and loc then return loc end
  end
  return ownLoc(id)
end
local function endLoc(id, text)
  if OFA.QuestEndLoc then
    local ok, loc = pcall(OFA.QuestEndLoc, OFA, id, text)
    if ok and loc then return loc end
  end
end
-- the zone where a quest is picked up (cached per quest)
local zoneCache = {}
local function zoneOf(id, text)
  local key = id or text
  if not key then return nil end
  local z = zoneCache[key]
  if z ~= nil then return z or nil end
  local loc = id and startLoc(id, text)
  z = loc and (mapName(loc.mapID) or (loc.label and loc.label:match(",%s*([^,]+)$")))
  if not z and type(text) == "string" then
    -- "Scout Riell, Westfall (56.7, 47.4)"
    z = text:match(",%s*([^,(]-)%s*%(") or text:match(",%s*([^,]+)$")
  end
  if z then
    -- "a drop inside Ruins of Lordaeron" -> "Ruins of Lordaeron (drop)", "inside X" -> "X"
    local d = z:match("^[Aa] drop inside (.+)$") or z:match("^[Dd]rops? inside (.+)$")
    if d then z = d .. " (drop)" else z = z:match("^[Ii]nside (.+)$") or z end
    local by = z:match("^[Dd]ropped by (.+)$")
    if by then z = "drop: " .. by end
  end
  zoneCache[key] = z or false
  return z
end

local function showMap(loc)
  if loc and OFA.ShowOnMap then OFA:ShowOnMap(loc) end
end

-- ================= QUEST OBJECTS =================
local function sideOK(side)
  return not me.faction or not side or side == "Both" or side == "Neutral" or side == me.faction
end

-- a dungeon quest of OneForAll
local function dungeonQuest(d, q)
  return {
    key = "d" .. tostring(q.id or q.name), id = q.id, name = q.name or "?", level = q.level,
    req = tonumber(q.required) or q.level, side = q.side, class = q.class, src = q, dungeon = d,
    eligible = sideOK(q.side) and (not q.class or not me.class or q.class == me.class) and hasBit(q.races, me.race),
  }
end

-- a quest known only from the pin / class quest data
local function pinQuest(id)
  local p = qinfo(id)
  if not p then return nil end
  local pp = PIN[id]
  return {
    key = "p" .. id, id = id, name = p.name, level = (pp and pp.lvl ~= 0 and pp.lvl) or p.req, req = p.req or 0,
    side = pp and (pp.side == "A" and "Alliance" or pp.side == "H" and "Horde") or nil,
    eligible = eligibleId(id), src = {},
  }
end

-- ================= PRE-QUEST CHAINS =================
-- from the pin data: the pre-quests of a quest, recursively, earliest first
local function pinsChain(id, out, seen, depth)
  if depth > 25 then return end
  local p1, pA = preOf(id)
  local function add(pid)
    if seen[pid] then return end
    seen[pid] = true
    pinsChain(pid, out, seen, depth + 1)
    out[#out + 1] = { id = pid, name = qname(pid) }
  end
  for pid in pA:gmatch("%d+") do add(tonumber(pid)) end
  -- one of: the one you did / have, else the first one for your race and side
  local pick
  for pid in p1:gmatch("%d+") do
    pid = tonumber(pid)
    if isDone(pid) or inLog(pid) then pick = pid; break end
    if not pick and eligibleId(pid) then pick = pid end
  end
  if pick then add(pick) end
end

local chainCache = {}
local function chainOf(Q)
  if not Q.id then return {} end
  local c = chainCache[Q.id]
  if c then return c end
  c = {}
  local ofa = OFA.QUEST_PREREQ_CHAINS and OFA.QUEST_PREREQ_CHAINS[Q.id]
  if ofa and #ofa > 0 then
    -- OneForAll's checked chain; steps for another side / race / class are left out
    for _, s in ipairs(ofa) do
      if s.id and s.id ~= Q.id and eligibleId(s.id) then
        c[#c + 1] = { id = s.id, name = s.name or qname(s.id), optional = s.optional }
      end
    end
  else
    pinsChain(Q.id, c, { [Q.id] = true }, 0)
  end
  chainCache[Q.id] = c
  return c
end

-- which steps are behind you: done, or a later step is done, or another version (same name) of it is done
-- returns sat[i], the first open required step, a step that is in the log
local function stepState(chain)
  local n, lastDone, doneName = #chain, 0, {}
  for i = 1, n do
    if isDone(chain[i].id) then lastDone = i; doneName[chain[i].name] = chain[i].id end
  end
  local sat, open, logged = {}, nil, nil
  for i = 1, n do
    local s = chain[i]
    local ok = isDone(s.id) or i < lastDone
    local d = doneName[s.name]
    if not ok and d then
      local p1, pA = preOf(s.id)
      local key = "/" .. d .. "/"
      local follows = ("/" .. p1 .. "/"):find(key, 1, true) or ("/" .. pA .. "/"):find(key, 1, true)
      if not follows then ok = true end
    end
    sat[i] = ok
    if not ok then
      if not logged and inLog(s.id) then logged = s end
      if not open and not s.optional then open = s end
    end
  end
  return sat, open, logged
end

-- ================= STATUS =================
local ST = {
  ready  = { "Turn in!", 0.25, 1, 0.25 },
  inlog  = { "In log", 1, 0.82, 0 },
  chain  = { "Pre-quest in log", 0.25, 0.88, 0.82 },
  avail  = { "Available", 1, 1, 1 },
  pre    = { "Pre-quest first", 1, 0.6, 0.2 },
  level  = { "Level", 1, 0.32, 0.32 },
  done   = { "Done", 0.5, 0.5, 0.5 },
  missed = { "No longer available", 0.45, 0.45, 0.45 },
  other  = { "Filtered out", 0.45, 0.45, 0.45 },
}
local function hex(r, g, b)
  return string.format("|cff%02x%02x%02x", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end
local function stText(st, Q)
  local s = ST[st]
  local t = s[1]
  if st == "level" then t = "Level " .. tostring(Q and Q.req or "?") end
  return hex(s[2], s[3], s[4]) .. t .. "|r"
end

local function missed(Q)
  local m = Q.id and OFA.QUEST_MISSABLE and OFA.QUEST_MISSABLE[Q.id]
  if not m then return false end
  for id in tostring(m):gmatch("%d+") do if isDone(tonumber(id)) then return true end end
  return false
end

-- status, and the pre-quest it is about (for "chain" / "pre")
local function status(Q)
  local l, ready = inLog(Q.id)
  if l then return ready and "ready" or "inlog" end
  if not Q.eligible then return "other" end
  if isDone(Q.id) then return "done" end
  if missed(Q) then return "missed" end
  local _, open, logged = stepState(chainOf(Q))
  if logged then return "chain", logged end
  if open then return "pre", open end
  if me.level < (Q.req or 0) then return "level" end
  return "avail"
end

local function visible(Q, st)
  if db.onlyMine and st == "other" then return false end
  if db.hideDone and (st == "done" or st == "missed") then return false end
  if search ~= "" and not Q.name:lower():find(search, 1, true) then return false end
  return true
end

-- ================= CLASS QUESTS =================
-- { { m = milestone, cls = class token }, ... } for the class filter (all classes when it is "All")
local function milestones()
  local all = OFA.CLASS_QUESTS and OFA.CLASS_QUESTS.milestones or {}
  local out = {}
  for _, tok in ipairs(me.class and { me.class } or CLASS_ORDER) do
    for _, m in ipairs(all[tok] or {}) do out[#out + 1] = { m = m, cls = tok } end
  end
  return out
end

-- m = { name, level, icon, "id/id/..." } -> steps of your race in order, finished?, next step
local function milestoneInfo(m)
  local set, ids = {}, {}
  for id in tostring(m[4] or ""):gmatch("%d+") do
    id = tonumber(id)
    if not set[id] and eligibleId(id) then set[id] = true; ids[#ids + 1] = id end
  end
  local depth = {}
  local function dep(id, guard)
    if depth[id] then return depth[id] end
    local d = 1
    if guard < 30 then
      local p1, pA = preOf(id)
      for pid in (p1 .. "/" .. pA):gmatch("%d+") do
        pid = tonumber(pid)
        if set[pid] and pid ~= id then d = math.max(d, dep(pid, guard + 1) + 1) end
      end
    end
    depth[id] = d
    return d
  end
  for _, id in ipairs(ids) do dep(id, 0) end
  table.sort(ids, function(a, b)
    if depth[a] ~= depth[b] then return depth[a] < depth[b] end
    local ra, rb = (qinfo(a) or {}).req or 0, (qinfo(b) or {}).req or 0
    if ra ~= rb then return ra < rb end
    return a < b
  end)
  -- the last steps: no other step needs them; one of them done = the milestone is done
  local needed = {}
  for _, id in ipairs(ids) do
    local p1, pA = preOf(id)
    for pid in (p1 .. "/" .. pA):gmatch("%d+") do needed[tonumber(pid)] = true end
  end
  local done, nDone, nextId, logId = false, 0, nil, nil
  for _, id in ipairs(ids) do
    if isDone(id) then
      nDone = nDone + 1
      if not needed[id] then done = true end
    elseif inLog(id) then
      logId = logId or id
    elseif not nextId and canTake(id) then
      nextId = id
    end
  end
  return { ids = ids, depth = depth, done = done, nDone = nDone, nextId = nextId, logId = logId, set = set }
end

-- ================= LIST WIDGET =================
local function newLine(parent)
  local l = CreateFrame("Button", nil, parent)
  l:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  l.bg = l:CreateTexture(nil, "BACKGROUND")
  l.bg:SetAllPoints()
  l.bar = l:CreateTexture(nil, "BORDER")
  l.bar:SetWidth(3)
  l.hl = l:CreateTexture(nil, "HIGHLIGHT")
  l.hl:SetAllPoints()
  l.hl:SetColorTexture(1, 1, 1, 0.08)
  l.fs = l:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  l.fs:SetJustifyH("LEFT")
  l.fs:SetJustifyV("TOP")
  l.rs = l:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  l.rs:SetJustifyH("RIGHT")
  l.map = CreateFrame("Button", nil, l, "UIPanelButtonTemplate")
  l.map:SetSize(38, 16)
  l.map:SetText("Map")
  l.map:SetNormalFontObject("GameFontNormalSmall")
  l.map:SetHighlightFontObject("GameFontHighlightSmall")
  l.map:SetScript("OnClick", function(self) showMap(self.loc) end)
  l.map:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Show on the world map")
    if self.loc and self.loc.label then GameTooltip:AddLine(self.loc.label, 1, 1, 1) end
    if self.loc and self.loc.x then GameTooltip:AddLine(string.format("%.1f, %.1f", self.loc.x, self.loc.y), 0.7, 0.7, 0.7) end
    GameTooltip:Show()
  end)
  l.map:SetScript("OnLeave", function() GameTooltip:Hide() end)
  l:SetScript("OnClick", function(self, button) if self.onClick then self.onClick(button) end end)
  l:SetScript("OnEnter", function(self)
    if not self.tip then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    self.tip(GameTooltip)
    GameTooltip:Show()
  end)
  l:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return l
end

local function newList(child, width)
  local L = { child = child, width = width, pool = {}, used = 0, y = 0 }
  function L:Begin()
    for i = 1, self.used do self.pool[i]:Hide() end
    self.used, self.y = 0, 0
  end
  -- o: text, indent, font, color, right, map (loc), onClick, tip, bar {r,g,b}, bg (alpha), gap, height
  function L:Add(o)
    self.used = self.used + 1
    local l = self.pool[self.used]
    if not l then l = newLine(self.child); self.pool[self.used] = l end
    local indent = o.indent or 0
    self.y = self.y + (o.gap or 0)
    l:ClearAllPoints()
    l:SetPoint("TOPLEFT", self.child, "TOPLEFT", 0, -self.y)
    l:SetWidth(self.width)
    l.fs:SetFontObject(o.font or "GameFontHighlightSmall")
    l.rs:SetFontObject("GameFontHighlightSmall")
    l.rs:SetText(o.right or "")
    local rightW = o.right and (math.max(l.rs:GetStringWidth(), 10) + 8) or 0
    local mapW = o.map and 42 or 0
    l.map.loc = o.map
    l.map:SetShown(o.map ~= nil)
    l.map:ClearAllPoints()
    l.map:SetPoint("TOPRIGHT", l, "TOPRIGHT", -2, -1)
    l.rs:ClearAllPoints()
    l.rs:SetPoint("TOPRIGHT", l, "TOPRIGHT", -(mapW + 4), -3)
    l.fs:ClearAllPoints()
    l.fs:SetPoint("TOPLEFT", l, "TOPLEFT", indent + 7, -3)
    l.fs:SetWidth(math.max(self.width - indent - 12 - rightW - mapW, 40))
    l.fs:SetText(o.text or "")
    local c = o.color or { 1, 1, 1 }
    l.fs:SetTextColor(c[1], c[2], c[3])
    local h = math.max(math.ceil(l.fs:GetStringHeight()) + 6, o.height or 16)
    l:SetHeight(h)
    l.bar:ClearAllPoints()
    l.bar:SetPoint("TOPLEFT", l, "TOPLEFT", indent, 0)
    l.bar:SetPoint("BOTTOMLEFT", l, "BOTTOMLEFT", indent, 0)
    if o.bar then l.bar:SetColorTexture(o.bar[1], o.bar[2], o.bar[3], 0.9); l.bar:Show() else l.bar:Hide() end
    l.bg:ClearAllPoints()
    l.bg:SetPoint("TOPLEFT", l, "TOPLEFT", indent, 0)
    l.bg:SetPoint("BOTTOMRIGHT")
    l.bg:SetColorTexture(1, 1, 1, o.bg or 0)
    l.onClick, l.tip = o.onClick, o.tip
    local interactive = (o.onClick or o.tip) and true or false
    l.hl:SetAlpha(o.onClick and 1 or 0)
    l:EnableMouse(interactive)
    l:Show()
    self.y = self.y + h
    return l
  end
  function L:Finish() self.child:SetHeight(math.max(self.y + 6, 10)) end
  return L
end

-- ================= RENDER: MAIN =================
local renderAll, renderMain

local function header(L, text, gap)
  L:Add({ text = text, font = "GameFontNormal", color = GOLD, gap = gap or 6, height = 18 })
end

local function itemLine(L, it, ind, right)
  local name, quality, icon = it.name, it.quality, nil
  if it.id and GetItemInfo then
    local n, _, q = GetItemInfo(it.id)
    if n then name, quality = n, q end
  end
  if it.id and GetItemIcon then icon = GetItemIcon(it.id) end
  local c = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
  local text = (icon and ("|T" .. icon .. ":14:14|t ") or "") .. (c and c.hex or "|cffffffff") .. tostring(name or "?") .. "|r"
  L:Add({ text = text, indent = ind, right = right,
    tip = it.id and function(t) t:SetItemByID(it.id) end or nil,
    onClick = it.id and function()
      if IsModifiedClick("CHATLINK") then
        local _, link = GetItemInfo(it.id)
        if link then ChatEdit_InsertLink(link) end
      elseif IsModifiedClick("DRESSUP") then
        local _, link = GetItemInfo(it.id)
        if link and DressUpItemLink then DressUpItemLink(link) end
      end
    end or nil })
end

-- a pre-quest step: number, level, name, giver; right: where you are with it
-- ================= ATTUNEMENT AND KEY QUESTS =================
-- Wowhead WoW Forever, 2026-12-01. Each entry: the quest that gives the key / attunement, what it unlocks,
-- and the chain's known steps; the rest of the chain is found from the pre-quest data.
local ICON_KEY = "|TInterface\\Icons\\INV_Misc_Key_03:14:14|t"
-- the dungeon portal of the map (atlas "Dungeon"); an old client without it: the arcane portal icon
local ICON_PORTAL = (C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("Dungeon"))
  and "|A:Dungeon:16:16|a" or "|TInterface\\Icons\\Spell_Arcane_PortalIronForge:14:14|t"
local UNLOCKS = {
  { kind = "attune", what = "Onyxia's Lair (Drakefire Amulet)", final = { 6502, 6602 }, steps = {
    4182, 4183, 4184, 4185, 4186, 4223, 4224, 4241, 4242, 4264, 4282, 4322, 6402, 6403, 6501, 6502,       -- Alliance
    4903, 4941, 4974, 6566, 6567, 6568, 6569, 6570, 6584, 6582, 6583, 6585, 6601, 6602 } },              -- Horde
  { kind = "key", what = "City of Dalaran (Dalaran Sewer Key)", final = { 96984 }, steps = { 544, 93680, 556, 545, 557, 92434, 96984 } },
  { kind = "key", what = "Upper Blackrock Spire (Seal of Ascension)", final = { 4743 }, steps = { 4742, 4743 } },
  { kind = "key", what = "Scholomance (Skeleton Key)", final = { 5511, 5505 }, steps = { 838, 964, 5511, 5505 } },
  { kind = "key", what = "Blackrock Depths (Shadowforge Key)", final = { 3802 }, steps = { 3801, 3802 } },
}
-- bag quests (Wowhead WoW Forever: bags rewarded by a quest, 2026-12-01): quest, quest name, bag, slots, required level
local BAG_QUESTS = {
  { 93269, "Top of the Post", "Hyjal Postal Satchel", 18, 56 },
  { 84146, "Red Bag Blues", "Red Bag", 16, 55 },
  { 3628, "You Are Rakh'likh, Demon", "Demon Hide Sack", 16, 45 },
  { 626, "Cortello's Riddle", "Explorer's Knapsack", 14, 35 },
  { 96260, "Stronger than Steel", "Spidersilk Pouch", 12, 23 },
  { 79192, "Stepping Stones", "Old Toolbox / Sturdy Lunchbox", 12, 14 },
  { 470, "Digging Through the Ooze", "Ooze-covered Bag", 10, 19 },
  { 58, "The Night Watch", "Gunnysack of the Night Watch", 10, 18 },
  { 531, "Vyrin's Revenge", "Hunting Satchel", 10, 15 },
  { 1486, "Deviate Hides", "Deviate Hide Pack", 10, 13 },
  { 97253, "Parts and Pieces", "Scuffed Shipping Crate", 8, 9 },
  { 151, "Poor Old Blanchy", "Old Blanchy's Feed Pouch", 8, 9 },
  { 1003, "Buzzbox 525", "Wizbang's Gunnysack", 8, 7 },
  { 91775, "Book Return", "Book Bag", 6, 1 },
  { 95805, "Grace of An'she and Mu'sha", "Scorched Leather Pouch", 6, 1 },
  { 97277, "Grund and Gozwin", "Canvas Latchbag", 6, 4 },
  { 92515, "The Problem With Prideclaws", "Simple Leather Satchel", 6, 4 },
  { 791, "Carry Your Weight", "Handmade Leather Bag", 6, 4 },
  { 87288, "Soft Saber Pelts", "Soft Saber Sack", 6, 4 },
  { 86784, "Sticks and Bones", "Collecting Basket", 6, 4 },
}
-- bags from more than one quest, a vendor or reputation: shown as notes in the Bag quests list
local BAG_NOTES = {
  "Barkskin Satchel (18) - vendor Dala Fairmaw, Mount Hyjal, Honored with Barkskin Burrow",
  "Supply Bag (18) - Argent Dawn's Superior Armaments quests, Eastern Plaguelands",
  "Thawpelt Sack (14) - Winterspring quests",
  "Darkmoon Storage Box (14) - Darkmoon Faire",
}
for _, b in ipairs(BAG_QUESTS) do
  UNLOCKS[#UNLOCKS + 1] = { kind = "bag", what = b[3] .. " (" .. b[4] .. " slots)", final = { b[1] }, steps = { b[1] } }
end

-- shown in the dungeon's quest list too when OneForAll's dungeon data doesn't have them:
-- dungeon name -> { questID, name, side, level, required level }
local DUNGEON_EXTRA = {
  ["Onyxia's Lair"] = { { 6502, "Drakefire Amulet", "Alliance", 60, 50 }, { 6602, "Blood of the Black Dragon Champion", "Horde", 60, 50 } },
  ["Scholomance"] = { { 5505, "The Key to Scholomance", "Alliance", 60, 55 }, { 5511, "The Key to Scholomance", "Horde", 60, 55 } },
  ["Blackrock Depths"] = { { 3801, "Dark Iron Legacy", nil, 52, 48 } },
}
local attune -- [questID] = UNLOCKS entry
local function attuneSet()
  if attune then return attune end
  if not OFA then return {} end
  buildIndex()
  attune = {}
  local function walk(id, u, depth)
    if not id or depth > 30 or (attune[id] and depth > 0) then return end
    attune[id] = attune[id] or u
    local ofa = OFA.QUEST_PREREQ_CHAINS and OFA.QUEST_PREREQ_CHAINS[id]
    if ofa then for _, st in ipairs(ofa) do if st.id then walk(st.id, u, depth + 1) end end end
    local p1, pA = preOf(id)
    for pid in (p1 .. "," .. pA):gmatch("%d+") do walk(tonumber(pid), u, depth + 1) end
  end
  for _, u in ipairs(UNLOCKS) do
    for _, id in ipairs(u.steps) do attune[id] = u end
    for _, id in ipairs(u.final) do walk(id, u, 0) end
  end
  return attune
end
-- the icon before a quest's name: key = dungeon key quest, portal = raid attunement
local ICON_BAG = "|TInterface\\Icons\\INV_Misc_Bag_08:14:14|t"
local function badge(id)
  local u = id and attuneSet()[id]
  if not u then return "" end
  return (u.kind == "attune" and ICON_PORTAL or u.kind == "bag" and ICON_BAG or ICON_KEY) .. " "
end
local KIND_LABEL = { attune = "|cffff66ffAttunement:|r ", key = "|cffffd100Key quest:|r ", bag = "|cff66ccffBag quest:|r " }
function ns.QuestKindLabel(kind) return KIND_LABEL[kind] or "" end
function ns.QuestBadge(id) return badge(id) end
function ns.QuestUnlocks(id)
  local u = id and attuneSet()[id]
  return u and u.what, u and u.kind
end

local function stepLine(L, s, i, satisfied, isNext, ind)
  local inl, ready = inLog(s.id)
  local mark
  if isDone(s.id) then mark = "|cff40ff40done|r"
  elseif inl then mark = ready and "|cff40ff40turn in!|r" or "|cffffd100in log|r"
  elseif satisfied then mark = "|cff808080not needed|r"
  elseif s.optional then mark = "|cff9d9d9doptional|r"
  elseif isNext then
    local p = qinfo(s.id)
    local req = p and p.req or 0
    mark = (me.level < req) and ("|cffff5050next (level " .. req .. ")|r") or "|cffffffffnext|r"
  else mark = "|cffff9933open|r" end
  local p = qinfo(s.id)
  local lvl = (p and p.lvl and p.lvl > 0) and ("[" .. p.lvl .. "] ") or ((p and p.req and p.req > 0) and ("[" .. p.req .. "] ") or "")
  local loc = startLoc(s.id)
  local where = (loc and loc.label) and ("  |cff9d9d9d" .. loc.label .. "|r") or ""
  local txt = i .. ". " .. lvl .. badge(s.id) .. s.name .. where
  if isDone(s.id) or satisfied then txt = "|cff9d9d9d" .. i .. ". " .. lvl .. "|r" .. badge(s.id) .. "|cff9d9d9d" .. s.name .. "|r" end
  L:Add({ text = txt, indent = ind, right = mark, map = (not isDone(s.id) and not satisfied) and loc or nil })
end

local function chainLines(L, chain, ind)
  if #chain == 0 then return end
  local sat, open = stepState(chain)
  L:Add({ text = "|cffffd100Pre-quests (" .. #chain .. "):|r", indent = ind, gap = 2 })
  for i, s in ipairs(chain) do stepLine(L, s, i, sat[i], s == open, ind + 10) end
end

local function questDetails(L, Q, ind)
  local q = Q.src or {}
  local bits = { "Level " .. tostring(Q.level or "?") }
  if Q.req and Q.req ~= Q.level then bits[#bits + 1] = "requires " .. Q.req end
  if Q.side and Q.side ~= "Both" then bits[#bits + 1] = Q.side end
  if Q.class then bits[#bits + 1] = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[Q.class]) or Q.class end
  if Q.dungeon and view == "mine" then bits[#bits + 1] = Q.dungeon.name end
  if Q.id then bits[#bits + 1] = "ID " .. Q.id end
  L:Add({ text = "|cff9d9d9d" .. table.concat(bits, "  ·  ") .. "|r", indent = ind })
  local u = Q.id and attuneSet()[Q.id]
  if u then
    L:Add({ text = badge(Q.id) .. (KIND_LABEL[u.kind] or "") .. u.what, indent = ind })
  end

  local sl = Q.id and startLoc(Q.id, q.starts)
  local st = q.starts or (sl and sl.label)
  if st then L:Add({ text = "|cffffd100Starts:|r " .. st, indent = ind, map = sl }) end
  if q.startItem and q.startItem.name then
    L:Add({ text = "|cffffd100Starts from an item:|r " .. q.startItem.name, indent = ind,
      tip = q.startItem.id and function(t) t:SetItemByID(q.startItem.id) end or nil })
  end
  local el = Q.id and endLoc(Q.id, q.turnin)
  local et = q.turnin or (el and el.label)
  if et then L:Add({ text = "|cffffd100Turn in:|r " .. et, indent = ind, map = el }) end
  if q.objective then L:Add({ text = "|cffffd100Objective:|r " .. q.objective, indent = ind }) end
  if type(q.inside) == "string" then L:Add({ text = "|cffffd100In the dungeon:|r " .. q.inside, indent = ind }) end
  if q.note then L:Add({ text = "|cffff9933Note:|r " .. q.note, indent = ind }) end
  if q.rewardSummary then L:Add({ text = "|cffffd100Rewards:|r " .. q.rewardSummary, indent = ind }) end
  if q.rewards and #q.rewards > 0 then
    L:Add({ text = q.rewardChoice and "|cffaaaaaaChoose one:|r" or "|cffaaaaaaYou receive:|r", indent = ind })
    for _, it in ipairs(q.rewards) do itemLine(L, it, ind + 10) end
  end
  if q.alsoRewards and #q.alsoRewards > 0 then
    L:Add({ text = "|cffaaaaaaYou will also receive:|r", indent = ind })
    for _, it in ipairs(q.alsoRewards) do itemLine(L, it, ind + 10) end
  end
  chainLines(L, chainOf(Q), ind)
end

-- a quest link in chat (the open edit box, else a new one)
function ns.LinkQuest(id, name, level)
  if not id then return end
  local link = string.format("|cffffff00|Hquest:%d:%d|h[%s]|h|r", id, tonumber(level) or -1, tostring(name or ("Quest " .. id)))
  local ok = ChatEdit_InsertLink and ChatEdit_InsertLink(link)
  if not ok and ChatFrame_OpenChat then ChatFrame_OpenChat(link) end
end

local function questRow(L, Q, st, arg, indent)
  indent = indent or 0
  local s = ST[st]
  local open = expanded[Q.key]
  local lvl = Q.level and ("|cffbbbbbb[" .. Q.level .. "]|r ") or ""
  local side = (Q.side == "Alliance" and " |cff4d9eff(A)|r") or (Q.side == "Horde" and " |cffff4747(H)|r") or ""
  local cls = Q.class and ("  |cffc0a0ff" .. ((LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[Q.class]) or Q.class) .. "|r") or ""
  local extra = ""
  if (st == "pre" or st == "chain") and arg then extra = "\n   |cffaaaaaa" .. (st == "pre" and "first: " or "doing: ") .. arg.name .. "|r" end
  local name = (st == "done" or st == "missed" or st == "other") and ("|cff9d9d9d" .. Q.name .. "|r") or Q.name
  name = badge(Q.id) .. name
  -- zone where you get it: the pre-quest's zone when one is needed first, else the quest's own
  local zoneTxt
  if st == "pre" and arg then
    local z = zoneOf(arg.id)
    if z then zoneTxt = "|cffff9933pre:|r |cff9fc5e8" .. z .. "|r" end
  end
  if not zoneTxt then
    local z = zoneOf(Q.id, Q.src and Q.src.starts)
    -- a boss drop in a dungeon quest: the dungeon is the zone
    if z and Q.dungeon and z:match("^drop: ") then z = (Q.dungeon.short or Q.dungeon.name) .. " (drop)" end
    if z then zoneTxt = ((st == "done" or st == "missed" or st == "other") and "|cff7a7a7a" or "|cff9fc5e8") .. z .. "|r" end
  end
  L:Add({
    text = (open and "|cffffd100-|r " or "|cffffd100+|r ") .. lvl .. name .. side .. cls .. extra,
    indent = indent, right = (zoneTxt and (zoneTxt .. "    ") or "") .. stText(st, Q), bar = { s[2], s[3], s[4] }, bg = 0.045, gap = 2,
    onClick = function()
      -- Shift + click: the quest's link in chat
      if Q.id and IsModifiedClick and IsModifiedClick("CHATLINK") then ns.LinkQuest(Q.id, Q.name, Q.level); return end
      expanded[Q.key] = not expanded[Q.key]; renderMain()
    end,
  })
  if open then questDetails(L, Q, indent + 14) end
end

local function levelColor(minL, maxL)
  local l = me.level
  if minL and l < minL - 2 then return "|cffff5050" end
  if minL and l < minL then return "|cffff9933" end
  if maxL and l > maxL + 4 then return "|cff9d9d9d" end
  return "|cff40ff40"
end

local function dungeonRows(d)
  local rows, have = {}, {}
  for _, q in ipairs(d.quests or {}) do
    local Q = dungeonQuest(d, q)
    local st, arg = status(Q)
    rows[#rows + 1] = { Q = Q, st = st, arg = arg }
    if q.id then have[q.id] = true end
  end
  -- key / attunement quests that OneForAll's dungeon data doesn't list
  for _, x in ipairs(DUNGEON_EXTRA[d.name] or {}) do
    if not have[x[1]] then
      local Q = pinQuest(x[1]) or { key = "p" .. x[1], id = x[1], src = {} }
      Q.name = Q.name or x[2]
      Q.level = Q.level or x[4]
      Q.req = (Q.req and Q.req > 0) and Q.req or x[5]
      Q.side = Q.side or x[3]
      Q.dungeon = d
      Q.eligible = sideOK(Q.side) and (Q.eligible ~= false)
      local st, arg = status(Q)
      rows[#rows + 1] = { Q = Q, st = st, arg = arg }
    end
  end
  table.sort(rows, function(a, b)
    local la, lb = a.Q.level or 0, b.Q.level or 0
    if la ~= lb then return la < lb end
    return a.Q.name < b.Q.name
  end)
  return rows
end

local function dungeonEntrance(d)
  if not (d.mapX and d.mapY and d.mapZone and OFA.FindMapID) then return nil end
  local ok, mapID = pcall(OFA.FindMapID, OFA, d.mapZone)
  if not (ok and mapID) then return nil end
  return { mapID = mapID, x = d.mapX, y = d.mapY, label = d.name .. " entrance, " .. d.mapZone }
end

local function classStepLine(L, info, id, ind)
  local p = qinfo(id)
  local inl, ready = inLog(id)
  local mark
  if isDone(id) then mark = "|cff40ff40done|r"
  elseif inl then mark = ready and "|cff40ff40turn in!|r" or "|cffffd100in log|r"
  elseif canTake(id) then
    mark = (me.level < (p and p.req or 0)) and ("|cffff5050level " .. p.req .. "|r") or "|cffffffffavailable|r"
  else mark = "|cffff9933pre-quest first|r" end
  local req = p and p.req and p.req > 0 and ("[" .. p.req .. "] ") or ""
  local loc = startLoc(id)
  local where = (loc and loc.label) and ("  |cff9d9d9d" .. loc.label .. "|r") or ""
  local name = isDone(id) and ("|cff9d9d9d" .. qname(id) .. "|r") or (id == info.nextId and ("|cffffffff>> " .. qname(id) .. "|r") or qname(id))
  L:Add({ text = req .. name .. where, indent = ind + ((info.depth[id] or 1) - 1) * 10, right = mark,
    map = (not isDone(id)) and loc or nil, bg = (id == info.nextId or id == info.logId) and 0.06 or nil })
  -- pre-quests outside this list (another class quest, a level quest)
  if not isDone(id) then
    local p1, pA = preOf(id)
    local miss = {}
    for pid in pA:gmatch("%d+") do pid = tonumber(pid); if not info.set[pid] and not isDone(pid) then miss[#miss + 1] = qname(pid) end end
    if p1 ~= "" then
      local any, names = false, {}
      for pid in p1:gmatch("%d+") do pid = tonumber(pid); if isDone(pid) or info.set[pid] then any = true end; names[#names + 1] = qname(pid) end
      if not any then miss[#miss + 1] = table.concat(names, " or ") end
    end
    if #miss > 0 then
      L:Add({ text = "|cffff9933needs:|r " .. table.concat(miss, ", "), indent = ind + ((info.depth[id] or 1) - 1) * 10 + 16 })
    end
  end
end

local function renderMilestone(L, i)
  local e = milestones()[i]
  if not e then return end
  local m = e.m
  local info = milestoneInfo(m)
  header(L, "|TInterface\\Icons\\" .. tostring(m[3]) .. ":18:18|t  " .. m[1] .. "  |cffbbbbbb(" .. className(e.cls) .. ", level " .. m[2] .. ")|r", 2)
  local stateTxt
  if info.done then stateTxt = "|cff40ff40Done|r"
  elseif info.logId then stateTxt = "|cffffd100In progress:|r " .. qname(info.logId)
  elseif info.nextId then stateTxt = "|cffffffffNext:|r " .. qname(info.nextId)
  else stateTxt = "|cffff9933Not started|r" end
  L:Add({ text = stateTxt .. "   |cff9d9d9d(" .. info.nDone .. " of " .. #info.ids .. " quests done - the list can hold versions for other starting zones)|r" })
  L:Add({ text = "|cffffd100Quests in order:|r", gap = 4 })
  for _, id in ipairs(info.ids) do classStepLine(L, info, id, 6) end
  if #info.ids == 0 then L:Add({ text = "|cff9d9d9dNo quests of this milestone for the chosen race / faction.|r" }) end
end

local function classAllQuests()
  local out, seen = {}, {}
  local function add(id)
    if seen[id] then return end
    seen[id] = true
    local Q = pinQuest(id)
    if Q and Q.eligible then out[#out + 1] = Q end
  end
  for _, e in ipairs(milestones()) do
    for id in tostring(e.m[4] or ""):gmatch("%d+") do add(tonumber(id)) end
  end
  for id, p in pairs(PIN) do
    if p.cls ~= 0 and countBits(p.cls) <= 3 and hasBit(p.cls, me.classID) then add(id) end
  end
  table.sort(out, function(a, b)
    if (a.req or 0) ~= (b.req or 0) then return (a.req or 0) < (b.req or 0) end
    return a.name < b.name
  end)
  return out
end

local function renderClassAll(L)
  header(L, "All " .. (me.className or "class") .. " quests", 2)
  local bracket
  local n = 0
  for _, Q in ipairs(classAllQuests()) do
    local st, arg = status(Q)
    if visible(Q, st) then
      local b = math.floor((Q.req or 0) / 10)
      if b ~= bracket then
        bracket = b
        L:Add({ text = "|cffffd100Required level " .. math.max(b * 10, 1) .. " - " .. (b * 10 + 9) .. "|r", gap = 6 })
      end
      questRow(L, Q, st, arg, 4)
      n = n + 1
    end
  end
  if n == 0 then L:Add({ text = "|cff9d9d9dNothing to show (check the filters).|r", gap = 6 }) end
end

local function renderDungeon(L, di)
  local d = OFA.DUNGEONS[di]
  if not d then return end
  local loc = dungeonEntrance(d)
  header(L, (d.icon and ("|T" .. d.icon .. ":18:18|t  ") or "") .. d.name .. "  " .. levelColor(d.minLevel, d.maxLevel) .. "(" .. tostring(d.level) .. ")|r", 2)
  L:Add({ text = "|cff9d9d9d" .. tostring(d.area or "") .. (d.raid and ("  ·  raid, " .. tostring(d.size or "?") .. " players") or "") .. "|r", map = loc })
  local rows = dungeonRows(d)
  local total, done, n = 0, 0, 0
  for _, r in ipairs(rows) do
    if r.st ~= "other" then
      total = total + 1
      if r.st == "done" then done = done + 1 end
    end
  end
  L:Add({ text = "|cffffd100" .. done .. " / " .. total .. "|r quests done for this character", gap = 2 })
  for _, r in ipairs(rows) do
    if visible(r.Q, r.st) then questRow(L, r.Q, r.st, r.arg, 0); n = n + 1 end
  end
  if n == 0 then L:Add({ text = "|cff9d9d9dNo quests to show (check the filters).|r", gap = 6 }) end
end

local function renderBags(L)
  header(L, ICON_BAG .. "  Bag quests", 2)
  L:Add({ text = "|cff9d9d9dQuests that reward a bag, biggest first (Wowhead WoW Forever). Click a quest for its pre-quests.|r", gap = 2 })
  local rows = {}
  for _, b in ipairs(BAG_QUESTS) do
    local Q = pinQuest(b[1]) or { key = "p" .. b[1], id = b[1], src = {}, eligible = true }
    Q.key = "bag" .. b[1]
    Q.name = (Q.name or b[2]) .. "  |cff66ccff" .. b[3] .. " - " .. b[4] .. " slots|r"
    Q.req = (Q.req and Q.req > 0) and Q.req or b[5]
    Q.level = Q.level or b[5]
    local st, arg = status(Q)
    if visible(Q, st) and (search == "" or (b[2] .. " " .. b[3]):lower():find(search, 1, true)) then
      rows[#rows + 1] = { Q = Q, st = st, arg = arg, slots = b[4] }
    end
  end
  table.sort(rows, function(a, b)
    if a.slots ~= b.slots then return a.slots > b.slots end
    return (a.Q.req or 0) > (b.Q.req or 0)
  end)
  local last
  for _, r in ipairs(rows) do
    if r.slots ~= last then
      last = r.slots
      L:Add({ text = r.slots .. " slots", font = "GameFontNormal", color = GOLD, gap = 8, height = 18 })
    end
    questRow(L, r.Q, r.st, r.arg, 0)
  end
  if #rows == 0 then L:Add({ text = "|cff9d9d9dNo bag quests to show (check the filters).|r", gap = 6 }) end
  L:Add({ text = "Other bags (not one quest)", font = "GameFontNormal", color = GOLD, gap = 10, height = 18 })
  for _, n in ipairs(BAG_NOTES) do L:Add({ text = "|cffaaaaaa" .. n .. "|r", indent = 4 }) end
end

local function renderMine(L)
  header(L, "Open quests for your level (" .. me.level .. ")", 2)
  local any = false
  -- class milestones up to 2 levels above you
  local first = true
  for i, e in ipairs(milestones()) do
    local m = e.m
    if (m[2] or 0) <= me.level + 2 then
      local info = milestoneInfo(m)
      if not info.done and #info.ids > 0 and (search == "" or m[1]:lower():find(search, 1, true)) then
        if first then L:Add({ text = (me.className or "Class") .. " quests", font = "GameFontNormal", color = GOLD, gap = 6 }); first = false end
        local nxt = info.logId and ("|cffffd100in log:|r " .. qname(info.logId))
          or (info.nextId and ("|cffffffffnext:|r " .. qname(info.nextId))) or "|cffff9933not started|r"
        local who = me.class and "" or ("  |cffc0a0ff" .. className(e.cls) .. "|r")
        L:Add({ text = "|TInterface\\Icons\\" .. tostring(m[3]) .. ":14:14|t [" .. m[2] .. "] " .. m[1] .. who .. "\n   " .. nxt,
          bar = { 0.75, 0.6, 1 }, bg = 0.045, gap = 2, right = "|cffaaaaaaopen >|r",
          onClick = function() view = "class:" .. i; renderAll() end })
        any = true
      end
    end
  end
  -- dungeons
  for di, d in ipairs(OFA.DUNGEONS or {}) do
    if not d.raid and (d.minLevel or 0) <= me.level + 4 and (d.maxLevel or 99) >= me.level - 6 then
      local shown = {}
      for _, r in ipairs(dungeonRows(d)) do
        local st = r.st
        if st ~= "done" and st ~= "missed" and st ~= "other" and (r.Q.req or 0) <= me.level + 2 and visible(r.Q, st) then
          shown[#shown + 1] = r
        end
      end
      if #shown > 0 then
        L:Add({ text = (d.short or d.name) .. "  " .. levelColor(d.minLevel, d.maxLevel) .. "(" .. tostring(d.level) .. ")|r",
          font = "GameFontNormal", color = GOLD, gap = 8, right = "|cffaaaaaaopen >|r",
          onClick = function() view = "dg:" .. di; renderAll() end })
        for _, r in ipairs(shown) do questRow(L, r.Q, r.st, r.arg, 6) end
        any = true
      end
    end
  end
  if not any then L:Add({ text = "|cff9d9d9dNothing open for your level right now.|r", gap = 6 }) end
end

-- ================= UPGRADES TAB =================
-- Quest rewards that OneForAll's Armory ("Suggested") values as an upgrade for your character: its item index
-- (OneForAll.GearIndex: dungeon quest rewards + QuestieDB quest rewards) and its gear value against what you wear
-- (OneForAll.GearValue.Change, the same % as the Armory and the item tooltips). Only blue (or better) items, and rings,
-- necks and trinkets of any quality. Always your own character (the filters at the top are not used here).
local UP_GROUPS = {
  { "Head", { INVTYPE_HEAD = true } }, { "Neck", { INVTYPE_NECK = true } }, { "Shoulder", { INVTYPE_SHOULDER = true } },
  { "Back", { INVTYPE_CLOAK = true } }, { "Chest", { INVTYPE_CHEST = true, INVTYPE_ROBE = true } },
  { "Wrist", { INVTYPE_WRIST = true } }, { "Hands", { INVTYPE_HAND = true } }, { "Waist", { INVTYPE_WAIST = true } },
  { "Legs", { INVTYPE_LEGS = true } }, { "Feet", { INVTYPE_FEET = true } }, { "Finger", { INVTYPE_FINGER = true } },
  { "Trinket", { INVTYPE_TRINKET = true } },
  { "Main Hand", { INVTYPE_WEAPON = true, INVTYPE_2HWEAPON = true, INVTYPE_WEAPONMAINHAND = true } },
  { "Off Hand", { INVTYPE_WEAPONOFFHAND = true, INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true } },
  { "Ranged", { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true, INVTYPE_RELIC = true } },
}
local ANY_QUALITY = { INVTYPE_FINGER = true, INVTYPE_NECK = true, INVTYPE_TRINKET = true }
local CLASS_BIT = { WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16, SHAMAN = 64, MAGE = 128, WARLOCK = 256, DRUID = 1024 }
local upView = "all"   -- "all" or a slot group name
local dqIndex          -- [questID] = { d = dungeon, q = quest } of OneForAll's dungeon quests

local function groupOf(loc)
  for _, g in ipairs(UP_GROUPS) do if g[2][loc] then return g[1] end end
end

local function itemQuality(e)
  if GetItemInfo then
    local _, _, q = GetItemInfo(e.id)
    if q then return q end
  end
  if e.q then return e.q end
  if C_Item and C_Item.GetItemQualityByID then
    local ok, q = pcall(C_Item.GetItemQualityByID, e.id)
    if ok and q then return q end
  end
end

local function questFor(qid, e)
  if not dqIndex then
    dqIndex = {}
    for _, d in ipairs(OFA.DUNGEONS or {}) do
      for _, q in ipairs(d.quests or {}) do if q.id then dqIndex[q.id] = { d = d, q = q } end end
    end
  end
  local dq = dqIndex[qid]
  if dq then return dungeonQuest(dq.d, dq.q) end
  local Q = pinQuest(qid)
  local info = OFA.QuestInfo and OFA.QuestInfo(qid)
  if not Q then
    if not info then return nil end
    Q = { key = "p" .. qid, id = qid, name = info.name or ("Quest " .. qid), level = info.lvl, req = info.req or 0,
      side = (info.side == "A" and "Alliance") or (info.side == "H" and "Horde") or nil, eligible = true, src = {} }
  end
  if info and info.giver and info.loc and not Q.src.starts then
    local z = mapName(info.loc.mapID)
    Q.src = { starts = info.giver .. (z and (", " .. z) or "") .. string.format(" (%.1f, %.1f)", info.loc.x or 0, info.loc.y or 0) }
  end
  if e.qreq and (not Q.req or Q.req < e.qreq) then Q.req = e.qreq end
  return Q
end

-- { quests = { { Q, st, arg, items = { {e, pct, kind, group}, ... }, best }, ... }, counts = { [group] = n }, loading = n }
local function upgradeData()
  local GV = OFA.GearValue
  if not (OFA.GearIndex and GV and GV.Change) then return nil end
  local index = OFA.GearIndex()
  local mySide = (me.faction == "Horde") and "H" or "A"
  local myBit = CLASS_BIT[me.class]
  local byQ, list, counts, loading = {}, {}, {}, 0
  for _, e in ipairs(index or {}) do
    if e.qid and not isDone(e.qid)
      and not (e.side and e.side ~= "" and e.side ~= mySide)
      and not (e.cls and e.cls > 0 and myBit and not (math.floor(e.cls / myBit) % 2 == 1))
      and (e.qreq or e.lvl or 0) <= me.level + 3 then
      local q = itemQuality(e)
      if q == nil and not ANY_QUALITY[e.loc] then
        loading = loading + 1
        if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, e.id) end
      elseif ANY_QUALITY[e.loc] or q >= 3 then
        local kind, pct = GV.Change(e.id)
        if kind == nil and GV.Upgrade(e.id) then
          loading = loading + 1 -- has a value, the worn gear's data is not there yet
        elseif kind == "up" or kind == "new" then
          local Q = byQ[e.qid]
          if not Q then
            local qq = questFor(e.qid, e)
            if qq then
              local st, arg = status(qq)
              if st ~= "done" and st ~= "missed" and st ~= "other" then
                Q = { Q = qq, st = st, arg = arg, items = {}, best = 0 }
                byQ[e.qid] = Q
                list[#list + 1] = Q
              else
                byQ[e.qid] = false
              end
            end
          end
          if Q then
            local g = groupOf(e.loc) or "Other"
            Q.items[#Q.items + 1] = { e = e, pct = pct, kind = kind, group = g, q = q }
            Q.best = math.max(Q.best, pct or 0)
            counts[g] = (counts[g] or 0) + 1
          end
        end
      end
    end
  end
  for _, Q in ipairs(list) do
    table.sort(Q.items, function(a, b) return (a.pct or 0) > (b.pct or 0) end)
  end
  table.sort(list, function(a, b)
    if a.best ~= b.best then return a.best > b.best end
    return a.Q.name < b.Q.name
  end)
  return { quests = list, counts = counts, loading = loading }
end

local upCache -- the last result for the nav counts and the list (made again on every refresh)

local function renderUpgrades(L)
  local GV = OFA.GearValue
  header(L, "Quest upgrades for " .. tostring(me.real.className) .. (upView ~= "all" and (" - " .. upView) or ""), 2)
  L:Add({ text = "|cff9d9d9dFrom OneForAll's Armory (Suggested): quest rewards that are an upgrade for your gear and spec "
    .. "(" .. tostring(GV and GV.DisplayName and GV.DisplayName() or "?") .. "). Blue or better items, and rings, necks and "
    .. "trinkets of any quality. Always your own character; up to level " .. (me.level + 3) .. ".|r" })
  local data = upCache
  if not data then
    L:Add({ text = "|cffff4040OneForAll's Armory data is not available (update OneForAll?).|r", gap = 6 })
    return
  end
  if data.loading > 0 then
    L:Add({ text = "|cffffd100Loading item data (" .. data.loading .. ")... the list fills in by itself.|r", gap = 4 })
  end
  local n = 0
  for _, R in ipairs(data.quests) do
    local items = {}
    for _, it in ipairs(R.items) do if upView == "all" or it.group == upView then items[#items + 1] = it end end
    if #items > 0 and (search == "" or R.Q.name:lower():find(search, 1, true)) then
      n = n + 1
      questRow(L, R.Q, R.st, R.arg, 0)
      for _, it in ipairs(items) do
        local e = it.e
        local pctTxt = it.pct and ((GV.UP or "") .. " |cff40ff40+" .. GV.Pct(it.pct) .. "%|r") or "|cff40ff40new slot|r"
        local lvlTxt = (e.req and e.req > me.level) and ("  |cffff5050lvl " .. e.req .. "|r") or ""
        itemLine(L, { id = e.id, name = e.name, quality = it.q }, 22, "|cff9d9d9d" .. it.group .. "|r" .. lvlTxt .. "   " .. pctTxt)
      end
    end
  end
  if n == 0 then
    L:Add({ text = "|cff9d9d9dNo quest upgrades found" .. (upView ~= "all" and (" for " .. upView) or "")
      .. (search ~= "" and " (search)" or "") .. ".|r", gap = 6 })
  end
end

local function renderUpgradeNav()
  local function item(key, text, right)
    local sel = (upView == key)
    N:Add({ text = text, right = right, bg = sel and 0.16 or nil, bar = sel and GOLD or nil, height = 17,
      onClick = function() upView = key; renderAll() end })
  end
  local data = upCache
  local total = 0
  if data then for _, n in pairs(data.counts) do total = total + n end end
  N:Add({ text = "Upgrades", font = "GameFontNormal", color = GOLD, gap = 2, height = 18 })
  item("all", "|TInterface\\Icons\\INV_Misc_Bag_10_Blue:14:14|t All slots", "|cffaaaaaa" .. total .. "|r")
  N:Add({ text = "Slots", font = "GameFontNormal", color = GOLD, gap = 8, height = 18 })
  for _, g in ipairs(UP_GROUPS) do
    local c = data and data.counts[g[1]] or 0
    item(g[1], (c > 0) and g[1] or ("|cff9d9d9d" .. g[1] .. "|r"), c > 0 and ("|cff40ff40" .. c .. "|r") or "|cff6060600|r")
  end
end

renderMain = function()
  if not (frame and frame:IsShown()) then return end
  M:Begin()
  if db.tab == "upgrades" then
    renderUpgrades(M)
    M:Finish()
    return
  end
  if db.tab == "bis" then
    if ns.RenderBis then ns.RenderBis(M) end
    M:Finish()
    return
  end
  if db.tab == "trainers" then
    if ns.RenderTrainers then ns.RenderTrainers(M) end
    M:Finish()
    return
  end
  if db.tab == "pix" then
    if ns.RenderPix then ns.RenderPix(M) end
    M:Finish()
    return
  end
  local kind, arg = view:match("^(%a+):?(%d*)$")
  arg = tonumber(arg)
  if kind == "class" then renderMilestone(M, arg)
  elseif kind == "classall" then renderClassAll(M)
  elseif kind == "dg" then renderDungeon(M, arg)
  elseif kind == "bags" then renderBags(M)
  else renderMine(M) end
  M:Finish()
end

-- ================= RENDER: NAV =================
local function navItem(key, text, right, color)
  local sel = (view == key)
  N:Add({ text = text, right = right, color = color, bg = sel and 0.16 or nil, bar = sel and GOLD or nil, height = 17,
    onClick = function() view = key; renderAll() end })
end

local function dungeonMatches(d)
  if search == "" then return true end
  if d.name:lower():find(search, 1, true) then return true end
  for _, q in ipairs(d.quests or {}) do
    if (q.name or ""):lower():find(search, 1, true) then return true end
  end
  return false
end

local function renderNav()
  N:Begin()
  if db.tab == "upgrades" then renderUpgradeNav(); N:Finish(); return end
  if db.tab == "bis" then if ns.RenderBisNav then ns.RenderBisNav(N) end; N:Finish(); return end
  if db.tab == "trainers" then if ns.RenderTrainersNav then ns.RenderTrainersNav(N) end; N:Finish(); return end
  if db.tab == "pix" then if ns.RenderPixNav then ns.RenderPixNav(N) end; N:Finish(); return end
  navItem("mine", "|TInterface\\Icons\\INV_Misc_Map_01:14:14|t For my level")
  navItem("bags", ICON_BAG .. " Bag quests")
  N:Add({ text = (me.className or "Class") .. " quests", font = "GameFontNormal", color = GOLD, gap = 8, height = 18 })
  local lastCls, shownAny = nil, false
  for i, e in ipairs(milestones()) do
    local m = e.m
    local info = milestoneInfo(m)
    if #info.ids > 0 then
      shownAny = true
      if not me.class and e.cls ~= lastCls then
        lastCls = e.cls
        N:Add({ text = "|cffc0a0ff" .. className(e.cls) .. "|r", gap = 3 })
      end
      local right
      if info.done then right = "|cff40ff40done|r"
      elseif info.logId then right = "|cffffd100log|r"
      elseif (m[2] or 0) > me.level then right = "|cffff5050" .. m[2] .. "|r"
      else right = "|cffffffff" .. m[2] .. "|r" end
      local name = info.done and ("|cff9d9d9d" .. m[1] .. "|r") or m[1]
      navItem("class:" .. i, "|TInterface\\Icons\\" .. tostring(m[3]) .. ":14:14|t " .. name, right)
    end
  end
  if not shownAny then N:Add({ text = "|cff9d9d9dnone for this race / faction|r" }) end
  navItem("classall", "|TInterface\\Icons\\INV_Misc_Book_09:14:14|t All class quests")
  N:Add({ text = "Dungeons", font = "GameFontNormal", color = GOLD, gap = 8, height = 18 })
  local raids = {}
  for di, d in ipairs(OFA.DUNGEONS or {}) do
    if #(d.quests or {}) > 0 and dungeonMatches(d) then
      if d.raid then raids[#raids + 1] = di
      else
        local total, done, ready = 0, 0, false
        for _, q in ipairs(d.quests) do
          local Q = dungeonQuest(d, q)
          local l, rd = inLog(Q.id)
          if l and rd then ready = true end
          if Q.eligible then
            total = total + 1
            if isDone(Q.id) then done = done + 1 end
          end
        end
        -- "Only my quests": a dungeon with no quest for this character (e.g. The Deadmines for the Horde) is left out
        if total > 0 or ready or not db.onlyMine then
          local right = (ready and "|cff40ff40!|r " or "") .. ((done == total and total > 0) and "|cff40ff40" or "|cffaaaaaa") .. done .. "/" .. total .. "|r"
          navItem("dg:" .. di, levelColor(d.minLevel, d.maxLevel) .. (d.minLevel or "?") .. "|r " .. (d.short or d.name), right)
        end
      end
    end
  end
  if #raids > 0 then
    N:Add({ text = "Raids", font = "GameFontNormal", color = GOLD, gap = 8, height = 18 })
    for _, di in ipairs(raids) do navItem("dg:" .. di, OFA.DUNGEONS[di].short or OFA.DUNGEONS[di].name) end
  end
  N:Finish()
end

renderAll = function()
  if not (frame and frame:IsShown()) then return end
  local cur = db.tab or "quests"
  local own = (cur ~= "quests") -- Upgrades / BiS: always your own character
  readPlayer(own)
  for key, b in pairs(frame.tabs or {}) do
    if key == cur then b:LockHighlight(); b:GetFontString():SetTextColor(1, 0.82, 0)
    else b:UnlockHighlight(); b:GetFontString():SetTextColor(0.75, 0.75, 0.75) end
  end
  -- the faction / race / class filters only apply to the Quests tab
  for _, dd in pairs(frame.dds or {}) do
    if own then UIDropDownMenu_DisableDropDown(dd) else UIDropDownMenu_EnableDropDown(dd) end
  end
  if cur == "upgrades" then upCache = upgradeData() end
  if me.filtered then
    frame.who:SetText("|cffffd100Viewing:|r " .. (me.faction or "all factions") .. " · " .. (me.race and raceName(me.race) or "all races")
      .. " · " .. (me.className or "all classes") .. "  |cff9d9d9d(your level " .. me.level .. ")|r")
  else
    frame.who:SetText(string.format("Level %d %s %s", me.level, me.real.raceName or "", me.real.className or ""))
  end
  renderNav()
  renderMain()
end

-- refresh after quest / level events (once per short moment)
local pending
local function refresh()
  if not (frame and frame:IsShown()) or pending then return end
  pending = true
  C_Timer.After(0.3, function()
    pending = nil
    logT = nil
    wipe(chainCache)
    renderAll()
  end)
end

-- ================= WINDOW =================
local W, H, NAVW = 800, 570, 220

-- ----- faction / race / class filter drop-downs -----
local dropdowns = {}

local function filterItems(key)
  local r = realPlayer()
  local out = {}
  if key == "fFaction" then
    out[1] = { value = "me", text = "Mine (" .. tostring(r.faction) .. ")" }
    out[2] = { value = "Alliance", text = "|cff4d9effAlliance|r" }
    out[3] = { value = "Horde", text = "|cffff4747Horde|r" }
    out[4] = { value = "all", text = "All factions" }
  elseif key == "fRace" then
    out[1] = { value = "me", text = "Mine (" .. tostring(r.raceName) .. ")" }
    out[2] = { value = "all", text = "All races" }
    -- only the races of a faction chosen in the Faction filter (with "Mine" every race: picking one sets the faction)
    local f = db.fFaction or "me"
    local wantF = (f ~= "me" and f ~= "all") and f or nil
    for id = 1, #RACE_EN do
      if not wantF or RACE_FACTION[id] == wantF then
        local c = RACE_FACTION[id] == "Horde" and "|cffff4747" or "|cff4d9eff"
        out[#out + 1] = { value = id, text = c .. raceName(id) .. "|r" }
      end
    end
  else
    out[1] = { value = "me", text = "Mine (" .. tostring(r.className) .. ")" }
    out[2] = { value = "all", text = "All classes" }
    for _, tok in ipairs(CLASS_ORDER) do
      local cc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[tok]
      local hexc = cc and cc.colorStr and ("|c" .. cc.colorStr) or "|cffffffff"
      out[#out + 1] = { value = tok, text = hexc .. className(tok) .. "|r" }
    end
  end
  return out
end

local function updateDropdownTexts()
  for key, dd in pairs(dropdowns) do
    local cur = db[key] or "me"
    for _, it in ipairs(filterItems(key)) do
      if it.value == cur then UIDropDownMenu_SetText(dd, it.text) end
    end
  end
end

-- keep the filters sensible: a race decides the faction, a faction drops a race of the other side
local function pickFilter(key, value)
  local r = realPlayer()
  db[key] = value
  if key == "fRace" and type(value) == "number" and RACE_FACTION[value] then
    db.fFaction = (RACE_FACTION[value] == r.faction) and "me" or RACE_FACTION[value]
  elseif key == "fFaction" then
    local f = (value == "me") and r.faction or value
    local race = db.fRace or "me"
    local raceF = (race == "me") and RACE_FACTION[r.race] or (type(race) == "number" and RACE_FACTION[race]) or nil
    if f ~= "all" and raceF and raceF ~= f then db.fRace = "all" end
  elseif key == "fClass" then
    if view:match("^class:") then view = "mine" end -- the milestone list changes
  end
  wipe(chainCache)
  expanded = {}
  updateDropdownTexts()
  renderAll()
end

local function makeDropdown(key, label, x, width)
  local lbl = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  lbl:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -64)
  lbl:SetText(label)
  local dd = CreateFrame("Frame", "QuestPlannerDrop" .. key, frame, "UIDropDownMenuTemplate")
  dd:SetPoint("TOPLEFT", frame, "TOPLEFT", x + lbl:GetStringWidth() - 10, -55)
  UIDropDownMenu_SetWidth(dd, width)
  UIDropDownMenu_Initialize(dd, function(_, level)
    for _, it in ipairs(filterItems(key)) do
      local info = UIDropDownMenu_CreateInfo()
      info.text = it.text
      info.checked = ((db[key] or "me") == it.value)
      info.func = function() pickFilter(key, it.value); CloseDropDownMenus() end
      UIDropDownMenu_AddButton(info, level)
    end
  end)
  dropdowns[key] = dd
  frame.dds = dropdowns
  return dd
end

local function makeCheck(parent, label, key, x)
  local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  cb:SetSize(22, 22)
  cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -30)
  local t = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  t:SetPoint("LEFT", cb, "RIGHT", 1, 0)
  t:SetText(label)
  cb:SetChecked(db[key] and true or false)
  cb:SetScript("OnClick", function(self) db[key] = self:GetChecked() and true or false; renderAll() end)
  return cb
end

local function makeScroll(name, x1, x2)
  local sf = CreateFrame("ScrollFrame", name, frame, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", frame, "TOPLEFT", x1, -92)
  sf:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", x2, 12)
  local child = CreateFrame("Frame", nil, sf)
  child:SetSize(x2 - x1, 10)
  sf:SetScrollChild(child)
  local bg = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
  bg:SetPoint("TOPLEFT", sf, "TOPLEFT", -4, 4)
  bg:SetPoint("BOTTOMRIGHT", sf, "BOTTOMRIGHT", 4, -4)
  bg:SetColorTexture(1, 1, 1, 0.03)
  return sf, child
end

local function createFrame()
  frame = CreateFrame("Frame", "QuestPlannerFrame", UIParent, "BackdropTemplate")
  frame:SetSize(W, H)
  frame:SetFrameStrata("HIGH")
  frame:SetToplevel(true)
  frame:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8", -- solid: no transparency
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  frame:SetBackdropColor(0, 0, 0, 1)
  frame:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    db.point = { p, rp, x, y }
  end)
  if db.point then
    frame:SetPoint(db.point[1], UIParent, db.point[2], db.point[3], db.point[4])
  else
    frame:SetPoint("CENTER")
  end
  tinsert(UISpecialFrames, "QuestPlannerFrame")

  local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 14, -10)
  title:SetText("QuestPlanner")
  local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -2, -2)

  -- tabs: Quests | Upgrades
  frame.tabs = {}
  local function tab(key, label, x)
    local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    b:SetSize(78, 22)
    b:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -7)
    b:SetText(label)
    b:SetScript("OnClick", function()
      if db.tab == key or (key == "quests" and db.tab == nil) then return end
      db.tab = key
      wipe(chainCache)
      renderAll()
    end)
    frame.tabs[key] = b
  end
  tab("quests", "Quests", 130)
  tab("upgrades", "Upgrades", 210)
  tab("bis", "BiS", 290)
  frame.tabs.bis:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("BiS list")
    GameTooltip:AddLine("OneForAll's Pre Raid BiS lists: the 6 best items per slot and where each one comes from (drop, quest line, crafting cost ...).", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  frame.tabs.bis:SetScript("OnLeave", function() GameTooltip:Hide() end)
  tab("trainers", "Trainers", 370)
  tab("pix", "Pix Xizzix", 450)
  frame.tabs.pix:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Pix Xizzix")
    GameTooltip:AddLine("The Undermine Trader in Booty Bay: his trinkets, rings, cloaks, belts and relics for Tarnished Undermine Real, with the price and your upgrade %.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  frame.tabs.pix:SetScript("OnLeave", function() GameTooltip:Hide() end)
  frame.tabs.trainers:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Trainers")
    GameTooltip:AddLine("Profession trainers and the ranks they teach, rank books and quests, and the weapon masters.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  frame.tabs.trainers:SetScript("OnLeave", function() GameTooltip:Hide() end)
  frame.tabs.upgrades:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Quest upgrades")
    GameTooltip:AddLine("Quests whose rewards OneForAll's Armory suggests as upgrades for you: blue items, rings, necks and trinkets.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  frame.tabs.upgrades:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- Info: opens the help panel (Help.lua) beside the window, next to the X
  local info = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  info:SetSize(50, 20)
  info:SetPoint("RIGHT", close, "LEFT", -2, 0)
  info:SetText("Info")
  info:SetScript("OnClick", function() if ns.ShowHelp then ns.ShowHelp(frame) end end)
  info:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("How to use QuestPlanner")
    GameTooltip:Show()
  end)
  info:SetScript("OnLeave", function() GameTooltip:Hide() end)

  frame.who = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  frame.who:SetPoint("TOPRIGHT", -92, -14)

  makeCheck(frame, "Only matching quests", "onlyMine", 12)
  makeCheck(frame, "Hide completed", "hideDone", 150)

  local sl = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  sl:SetPoint("TOPLEFT", frame, "TOPLEFT", 275, -35)
  sl:SetText("Search:")
  local box = CreateFrame("EditBox", "QuestPlannerSearch", frame, "InputBoxTemplate")
  box:SetSize(180, 20)
  box:SetPoint("LEFT", sl, "RIGHT", 10, 0)
  box:SetAutoFocus(false)
  box:SetScript("OnTextChanged", function(self)
    search = strtrim(self:GetText() or ""):lower()
    renderAll()
  end)
  box:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
  box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

  makeDropdown("fFaction", "Faction:", 12, 105)
  makeDropdown("fRace", "Race:", 220, 105)
  makeDropdown("fClass", "Class:", 410, 105)
  local reset = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  reset:SetSize(110, 22)
  reset:SetPoint("TOPLEFT", frame, "TOPLEFT", 610, -58)
  reset:SetText("My character")
  reset:SetScript("OnClick", function()
    db.fFaction, db.fRace, db.fClass = "me", "me", "me"
    pickFilter("fClass", "me")
  end)
  reset:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Back to your own faction, race and class")
    GameTooltip:Show()
  end)
  reset:SetScript("OnLeave", function() GameTooltip:Hide() end)
  updateDropdownTexts()

  local help = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  help:SetPoint("TOPRIGHT", -14, -35)
  help:SetText("Click a quest: details + pre-quests.  Map = world map")

  local _, navChild = makeScroll("QuestPlannerNavScroll", 12, NAVW - 18)
  local _, mainChild = makeScroll("QuestPlannerMainScroll", NAVW + 8, W - 30)
  N = newList(navChild, NAVW - 30)
  M = newList(mainChild, W - 30 - NAVW - 8)

  frame:SetScript("OnShow", function() renderAll() end)
  frame:Hide()
end

local function toggle()
  if not OFA then msg("|cffff4040OneForAll is not loaded - this addon reads its quest data.|r"); return end
  if not frame then buildIndex(); readPlayer(); createFrame() end
  if frame:IsShown() then frame:Hide() else frame:Show() end
end

-- ================= MINIMAP BUTTON =================
local minimapBtn

local function positionMinimapButton()
  local angle = math.rad(db.minimapAngle or 200)
  local r = (Minimap:GetWidth() / 2) + 5
  minimapBtn:ClearAllPoints()
  minimapBtn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function createMinimapButton()
  if minimapBtn or not Minimap then return end
  minimapBtn = CreateFrame("Button", "QuestPlannerMinimapButton", Minimap)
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
  icon:SetTexture("Interface\\Icons\\INV_Misc_Book_08")
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  local border = minimapBtn:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetPoint("TOPLEFT")
  minimapBtn:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
      db.minimapLocked = not db.minimapLocked
      msg("minimap icon " .. (db.minimapLocked and "locked" or "unlocked"))
      return
    end
    if IsShiftKeyDown() and ns.TrackerToggle then ns.TrackerToggle() return end
    toggle()
  end)
  minimapBtn:SetScript("OnDragStart", function(self)
    if db.minimapLocked then return end
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local s = Minimap:GetEffectiveScale()
      db.minimapAngle = math.deg(math.atan2(cy / s - my, cx / s - mx))
      positionMinimapButton()
    end)
  end)
  minimapBtn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  minimapBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("QuestPlanner")
    GameTooltip:AddLine("Left click: show / hide", 1, 1, 1)
    GameTooltip:AddLine("Shift + click: quest tracker on / off", 1, 1, 1)
    GameTooltip:AddLine("Right click: lock / unlock the icon", 1, 1, 1)
    GameTooltip:AddLine(db.minimapLocked and "Icon locked" or "Drag: move the icon", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  minimapBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  positionMinimapButton()
  if db.minimapHidden then minimapBtn:Hide() end
end

-- ================= EVENTS =================
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "PLAYER_LEVEL_UP", "GET_ITEM_INFO_RECEIVED", "CURRENCY_DISPLAY_UPDATE" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, arg)
  if event == "ADDON_LOADED" then
    if arg == ADDON then
      QuestPlannerDB = QuestPlannerDB or {}
      db = QuestPlannerDB
      if db.onlyMine == nil then db.onlyMine = true end
    end
  elseif event == "PLAYER_LOGIN" then
    OFA = _G.OneForAll
    if not (OFA and OFA.DUNGEONS) then
      OFA = nil
      msg("|cffff4040OneForAll not found - this addon needs it for the quest data.|r")
    end
    createMinimapButton()
  else
    refresh()
  end
end)

-- ================= SLASH =================
SLASH_QUESTPLANNER1 = "/qplan"
SLASH_QUESTPLANNER2 = "/questplanner"
SlashCmdList["QUESTPLANNER"] = function(cmd)
  cmd = strtrim(cmd or ""):lower()
  if cmd == "minimap" then
    db.minimapHidden = not db.minimapHidden
    if minimapBtn then minimapBtn:SetShown(not db.minimapHidden) end
    msg("minimap icon " .. (db.minimapHidden and "hidden" or "shown"))
  elseif cmd == "lock" then
    db.minimapLocked = not db.minimapLocked
    msg("minimap icon " .. (db.minimapLocked and "locked" or "unlocked"))
  elseif cmd == "tracker" then
    if ns.TrackerToggle then ns.TrackerToggle() end
  elseif cmd == "help" or cmd == "info" then
    msg("/qplan - show / hide,  /qplan minimap - minimap icon on / off,  /qplan lock - lock / unlock the icon,  /qplan help - instructions")
    if not frame then toggle() elseif not frame:IsShown() then frame:Show() end
    if frame and ns.ShowHelp then ns.ShowHelp(frame, true) end
  else
    toggle()
  end
end

-- ================= QUESTS OF THIS ADDON (tracker filter) =================
-- every quest QuestPlanner lists: dungeon quests, class quests (any class) and every pre-quest of them
local planned
local function plannedSet()
  if planned then return planned end
  if not OFA then return nil end
  buildIndex()
  planned = {}
  local function addChain(id, depth)
    if not id or depth > 30 or planned[id] then return end
    planned[id] = true
    local ofa = OFA.QUEST_PREREQ_CHAINS and OFA.QUEST_PREREQ_CHAINS[id]
    if ofa then for _, st in ipairs(ofa) do if st.id then addChain(st.id, depth + 1) end end end
    local p1, pA = preOf(id)
    for pid in (p1 .. "," .. pA):gmatch("%d+") do addChain(tonumber(pid), depth + 1) end
  end
  for _, d in ipairs(OFA.DUNGEONS or {}) do
    for _, q in ipairs(d.quests or {}) do addChain(q.id, 0) end
  end
  for id in pairs(CQ) do addChain(id, 0) end
  for id, p in pairs(PIN) do
    if p.cls ~= 0 and countBits(p.cls) <= 3 then addChain(id, 0) end
  end
  for id in pairs(attuneSet()) do planned[id] = true end
  local ms = OFA.CLASS_QUESTS and OFA.CLASS_QUESTS.milestones or {}
  for _, list in pairs(ms) do
    for _, m in ipairs(list) do
      for id in tostring(m[4] or ""):gmatch("%d+") do addChain(tonumber(id), 0) end
    end
  end
  return planned
end
function ns.IsPlannedQuest(id)
  local set = id and plannedSet()
  if not set then return true end -- no data: don't hide anything
  return set[id] and true or false
end

-- ================= SHARED WITH Bis.lua =================
ns.api = {
  OFA = function() return OFA end, me = function() return me end, db = function() return db end,
  search = function() return search end, expanded = function() return expanded end,
  questFor = questFor, questRow = questRow, status = status, header = header, isDone = isDone,
  dungeonEntrance = dungeonEntrance, className = className, CLASS_ORDER = CLASS_ORDER, GOLD = GOLD,
  renderAll = function() renderAll() end, renderMain = function() renderMain() end,
  startLoc = startLoc, endLoc = endLoc, showMap = showMap,
}
