-- GatherMate2 ForeverFill (WoW Forever, interface 16001)
-- Puts the herb and mining nodes from Data.lua into GatherMate2's own database, the same way
-- GatherMate2_Data imports its data (GatherMate:InjectNode2). Your own nodes are never changed.
-- Runs once per data version, again after a GatherMate2_Data import (that can clear the DB),
-- and with /gmfill.  /gmfill remove takes exactly these nodes out again.

local ADDON_NAME, ns = ...
local DATA_VERSION = 1

local function print_(msg) DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00GatherMate2 ForeverFill:|r " .. msg) end

local function GM()
  return LibStub and LibStub("AceAddon-3.0", true) and LibStub("AceAddon-3.0"):GetAddon("GatherMate2", true)
end

-- the free key at this spot: GatherMate keeps several nodes on one spot as coord, coord+1, ...
local function slotFor(zoneDB, coord, nodeID)
  for i = 0, 50 do
    local v = zoneDB and zoneDB[coord + i]
    if v == nil then return coord + i, false end
    if v == nodeID then return coord + i, true end -- already there
  end
  return nil, false
end

local function fill(quiet)
  local gm = GM()
  if not (gm and gm.gmdbs and gm.InjectNode2) then
    print_("GatherMate2 is not loaded.")
    return
  end
  local added, have = 0, 0
  for nodeType, zones in pairs(ns.data) do
    local typeDB = gm.gmdbs[nodeType]
    if typeDB and not (gm.db and gm.db.profile and gm.db.profile.dbLocks and gm.db.profile.dbLocks[nodeType]) then
      for zone, list in pairs(zones) do
        for _, e in ipairs(list) do
          local key, exists = slotFor(typeDB[zone], e[1], e[2])
          if exists then
            have = have + 1
          elseif key then
            gm:InjectNode2(zone, key, nodeType, e[2])
            added = added + 1
          end
        end
      end
    end
  end
  GatherMate2ForeverFillDB.version = DATA_VERSION
  if gm.SendMessage then gm:SendMessage("GatherMate2ConfigChanged") end
  if not quiet or added > 0 then
    print_(added .. " nodes added" .. (have > 0 and (", " .. have .. " were already there") or "") .. ".")
  end
end

local function remove()
  local gm = GM()
  if not (gm and gm.gmdbs) then return end
  local n = 0
  for nodeType, zones in pairs(ns.data) do
    local typeDB = gm.gmdbs[nodeType]
    for zone, list in pairs(zones) do
      local zdb = typeDB and typeDB[zone]
      if zdb then
        for _, e in ipairs(list) do
          for i = 0, 50 do
            if zdb[e[1] + i] == e[2] then zdb[e[1] + i] = nil; n = n + 1; break end
          end
        end
      end
    end
  end
  GatherMate2ForeverFillDB.version = nil
  GatherMate2ForeverFillDB.removed = true
  if gm.SendMessage then gm:SendMessage("GatherMate2ConfigChanged") end
  print_(n .. " nodes removed. /gmfill adds them again.")
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
  GatherMate2ForeverFillDB = GatherMate2ForeverFillDB or {}
  local db = GatherMate2ForeverFillDB
  if not db.removed and db.version ~= DATA_VERSION then
    C_Timer.After(3, function() fill(false) end)
  end
  -- a GatherMate2_Data import may have cleared the database: put our nodes back
  local AceEvent = LibStub and LibStub("AceEvent-3.0", true)
  if AceEvent then
    local listener = {}
    AceEvent:Embed(listener)
    listener:RegisterMessage("GatherMateData2Import", function()
      if not GatherMate2ForeverFillDB.removed then C_Timer.After(1, function() fill(true) end) end
    end)
  end
end)

SLASH_GMFORVERFILL1 = "/gmfill"
SlashCmdList["GMFORVERFILL"] = function(cmd)
  cmd = strtrim(cmd or ""):lower()
  if cmd == "remove" then
    remove()
  else
    GatherMate2ForeverFillDB.removed = nil
    fill(false)
  end
end
