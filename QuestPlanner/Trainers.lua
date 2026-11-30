-- QuestPlanner - Trainers tab
-- Where to train: profession trainers (OneForAll.PROFESSION_TRAINERS, QuestieDB Forever NPC data) with the ranks each one
-- teaches (OneForAll.PROFESSION_FEES[prof].trainers / .ranks: skill cap, cost, required skill and level), the rank books
-- and rank quests (Expert Cooking / First Aid / Fishing from a book, Artisan from a quest - OneForAll's data, NPCs in
-- OneForAll.PROFESSION_RANK_NPCS) and the specialization quests found in OneForAll's quest data; and the weapon masters
-- (OneForAll.WEAPON_TRAINERS) with the weapon skills they teach. No recipes. Your own faction; trainers in your zone first.

local _, ns = ...
local A -- ns.api (QuestPlanner.lua)

local PROFS = { "Alchemy", "Blacksmithing", "Enchanting", "Engineering", "Leatherworking", "Tailoring",
  "Herbalism", "Mining", "Skinning", "Cooking", "First Aid", "Fishing" }
local ICON = {
  Alchemy = "Trade_Alchemy", Blacksmithing = "Trade_BlackSmithing", Enchanting = "Trade_Engraving",
  Engineering = "Trade_Engineering", Leatherworking = "Trade_LeatherWorking", Tailoring = "Trade_Tailoring",
  Herbalism = "Trade_Herbalism", Mining = "Trade_Mining", Skinning = "INV_Misc_Pelt_Wolf_01",
  Cooking = "INV_Misc_Food_15", ["First Aid"] = "Spell_Holy_SealOfSacrifice", Fishing = "Trade_Fishing",
}
-- specialization quests, looked up by name in OneForAll's quest data (only the ones it has are shown)
local SPEC_QUESTS = {
  Blacksmithing = { "The Art of the Armorsmith", "The Way of the Weaponsmith" },
}
local RANK_BIT = { 1, 2, 4, 8 } -- Apprentice, Journeyman, Expert, Artisan
-- names while the game has not sent the item / when the quest is not in OneForAll's quest data
local BOOK_NAME = { [16072] = "Expert Cookbook", [16084] = "Expert First Aid - Under Wraps", [16083] = "Expert Fishing - The Bass and You" }
local QUEST_NAME = { [6610] = "Clamlette Surprise", [6622] = "Triage", [6607] = "Nat Pagle, Angler Extreme" }

-- towns outside the capitals: zone -> { x1, x2, y1, y2, town } (map %), so a trainer shows "Swamp of Sorrows - Stonard"
local TOWNS = {
  ["Arathi Highlands"] = { { 70, 76, 30, 40, "Hammerfall" }, { 24, 30, 55, 62, "Stromgarde" } },
  ["Ashenvale"] = { { 33, 39, 46, 55, "Astranaar" }, { 47, 53, 64, 69, "Silverwind Refuge" }, { 9, 14, 30, 37, "Zoram'gar Outpost" } },
  ["Darkshore"] = { { 35, 40, 38, 48, "Auberdine" } },
  ["Desolace"] = { { 20, 28, 66, 76, "Shadowprey Village" } },
  ["Dun Morogh"] = { { 43, 51, 47, 54, "Kharanos" }, { 26, 31, 64, 70, "Coldridge Valley" } },
  ["Durotar"] = { { 50, 56, 38, 45, "Razor Hill" }, { 38, 45, 62, 72, "Valley of Trials" }, { 53, 57, 71, 77, "Sen'jin Village" } },
  ["Duskwood"] = { { 72, 78, 43, 51, "Darkshire" } },
  ["Dustwallow Marsh"] = { { 34, 39, 28, 33, "Brackenwall Village" }, { 62, 69, 44, 53, "Theramore Isle" } },
  ["Elwynn Forest"] = { { 39, 46, 61, 68, "Goldshire" } },
  ["Feralas"] = { { 29, 33, 39, 47, "Feathermoon Stronghold" }, { 73, 77, 40, 46, "Camp Mojache" }, { 87, 91, 44, 48, "Thalanaar" } },
  ["Hillsbrad Foothills"] = { { 59, 64, 16, 23, "Tarren Mill" }, { 48, 53, 54, 62, "Southshore" } },
  ["Loch Modan"] = { { 33, 38, 44, 50, "Thelsamar" } },
  ["Moonglade"] = { { 42, 48, 43, 49, "Nighthaven" } },
  ["Mulgore"] = { { 43, 49, 57, 65, "Bloodhoof Village" }, { 43, 47, 74, 80, "Camp Narache" } },
  ["Redridge Mountains"] = { { 14, 32, 38, 52, "Lakeshire" } },
  ["Silverpine Forest"] = { { 41, 46, 38, 44, "The Sepulcher" } },
  ["Stonetalon Mountains"] = { { 46, 50, 54, 63, "Sun Rock Retreat" } },
  ["Stranglethorn Vale"] = { { 25, 31, 72, 80, "Booty Bay" }, { 29, 34, 25, 30, "Grom'gol Base Camp" } },
  ["Swamp of Sorrows"] = { { 44, 51, 52, 59, "Stonard" } },
  ["Tanaris"] = { { 49, 54, 25, 30, "Gadgetzan" }, { 65, 68, 21, 24, "Steamwheedle Port" } },
  ["Teldrassil"] = { { 54, 58, 49, 62, "Dolanaar" }, { 57, 60, 37, 42, "Shadowglen" } },
  ["The Barrens"] = { { 50, 55, 27, 32, "The Crossroads" }, { 61, 64, 35, 39, "Ratchet" }, { 43, 47, 57, 61, "Camp Taurajo" } },
  ["The Hinterlands"] = { { 11, 15, 40, 46, "Aerie Peak" }, { 76, 82, 76, 82, "Revantusk Village" } },
  ["Tirisfal Glades"] = { { 57, 63, 49, 54, "Brill" }, { 30, 34, 62, 67, "Deathknell" } },
  ["Westfall"] = { { 41, 45, 66, 74, "Moonbrook" }, { 52, 58, 46, 54, "Sentinel Hill" } },
  ["Wetlands"] = { { 7, 12, 53, 62, "Menethil Harbor" } },
}
local function town(zone, x, y)
  for _, b in ipairs(TOWNS[zone] or {}) do
    if x and y and x >= b[1] and x <= b[2] and y >= b[3] and y <= b[4] then return b[5] end
  end
end
local function place(zone, x, y)
  local t = town(zone, x, y)
  return "|cff9fc5e8" .. tostring(zone) .. (t and (" - " .. t) or "") .. "|r"
end

local view = "Alchemy" -- a profession or "weapons"
local collapsed = {}    -- [prof .. ":" .. group] = true; Apprentice-only and unknown start closed
local viewPicked = false
local specQuestIds      -- [quest name] = { ids }

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon

local function money(c)
  if not c or c <= 0 then return "free" end
  local g, s, cp = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  local t = {}
  if g > 0 then t[#t + 1] = "|cffffd700" .. g .. "g|r" end
  if s > 0 then t[#t + 1] = "|cffc7c7cf" .. s .. "s|r" end
  if cp > 0 then t[#t + 1] = "|cffeda55f" .. cp .. "c|r" end
  return table.concat(t, " ")
end

local function mapName(id)
  local i = id and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
  return i and i.name
end

-- your professions: [name] = { rank, max }
local function myProfessions()
  local out = {}
  if GetNumSkillLines and GetSkillLineInfo then
    for i = 1, GetNumSkillLines() or 0 do
      local name, header, _, rank, _, _, max = GetSkillLineInfo(i)
      if name and not header then out[name] = { rank = rank, max = max } end
    end
  end
  return out
end

local function myZone() return GetRealZoneText and GetRealZoneText() or nil end

-- a trainer this faction can use ("A", "H", "AH")
local function friendly(side)
  local f = A.me().real.faction
  if not side or side == "" or side == "AH" then return true end
  if f == "Alliance" then return side:find("A", 1, true) ~= nil end
  if f == "Horde" then return side:find("H", 1, true) ~= nil end
  return true
end

local function rankNames(mask, ranks)
  local hi
  for i, b in ipairs(RANK_BIT) do
    if mask and math.floor(mask / b) % 2 == 1 then hi = i end
  end
  return hi and ranks[hi] and ranks[hi][1] or nil, hi
end

local function npcLoc(n) -- { npcID, name, title, side, uiMapID, x, y, zone }
  if not (n and n[5] and n[6]) then return nil end
  return { mapID = n[5], x = n[6], y = n[7], label = n[2] .. ", " .. tostring(n[8] or mapName(n[5]) or "") }
end

local function findSpecQuests(name)
  if not specQuestIds then
    specQuestIds = {}
    local want = {}
    for _, list in pairs(SPEC_QUESTS) do for _, n in ipairs(list) do want[n] = true end end
    for _, raw in pairs(A.OFA().QUEST_PINS or {}) do
      if type(raw) == "string" then
        for id, rest in raw:gmatch("\n(%d+)|([^\n]*)") do
          local qn = rest:match("([^|]*)$")
          if qn and want[qn] then
            specQuestIds[qn] = specQuestIds[qn] or {}
            local dup = false
            for _, v in ipairs(specQuestIds[qn]) do if v == tonumber(id) then dup = true end end
            if not dup then table.insert(specQuestIds[qn], tonumber(id)) end
          end
        end
      end
    end
  end
  return specQuestIds[name] or {}
end

-- a quest as a QuestPlanner quest row (status, zone, click = details and pre-quests); only your faction's version
local function questLine(L, qid, ind)
  local Q = A.questFor(qid, {})
  if not Q then
    local done = A.isDone(qid)
    L:Add({ text = "|cffffd100Quest:|r " .. (QUEST_NAME[qid] or ("quest " .. qid)), indent = ind,
      right = done and "|cff808080Done|r" or nil,
      onClick = function() if ns.LinkQuest then ns.LinkQuest(qid, QUEST_NAME[qid]) end end,
      tip = function(t) t:SetText(QUEST_NAME[qid] or ("Quest " .. qid)); t:AddLine("Click: link the quest in chat", 1, 1, 1) end })
    return true
  end
  local st, arg = A.status(Q)
  if st == "other" then return false end
  A.questRow(L, Q, st, arg, ind)
  return true
end

local function renderProfession(L, prof)
  local OFA = A.OFA()
  local fees = OFA.PROFESSION_FEES and OFA.PROFESSION_FEES[prof] or {}
  local ranks = fees.ranks or {}
  local mine = myProfessions()[prof]
  A.header(L, "|TInterface\\Icons\\" .. (ICON[prof] or "INV_Misc_QuestionMark") .. ":18:18|t  " .. prof .. " trainers"
    .. (mine and ("   |cff40ff40your skill " .. mine.rank .. " / " .. mine.max .. "|r") or ""), 2)

  -- ranks: what each costs and needs, and where the book / quest ranks come from
  if #ranks > 0 then
    L:Add({ text = "Ranks", font = "GameFontNormal", color = A.GOLD, gap = 6, height = 18 })
    for i, r in ipairs(ranks) do
      local name, _, cap, cost, reqSkill, reqLevel = r[1], r[2], r[3], r[4], r[5], r[6]
      local how
      if r.quest then how = "|cffff9933quest|r"
      elseif r.item then how = "|cffff9933book|r"
      else how = "trainer " .. money(cost) end
      local need = {}
      if reqSkill and reqSkill > 0 then need[#need + 1] = "skill " .. reqSkill end
      if reqLevel and reqLevel > 0 then need[#need + 1] = "level " .. reqLevel end
      local done = mine and mine.max and cap and mine.max >= cap
      local txt = (done and "|cff9d9d9d" or "|cffffffff") .. name .. "|r  |cffaaaaaa(up to " .. tostring(cap) .. ")|r"
        .. (#need > 0 and ("   needs " .. table.concat(need, ", ")) or "")
      L:Add({ text = txt, right = (done and "|cff40ff40learned|r   " or "") .. how, indent = 4, bg = 0.045, gap = 2 })
      -- rank book: the book and who sells it
      if r.item then
        local bn = GetItemInfo and GetItemInfo(r.item)
        if not bn and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, r.item) end
        local icon = GetItemIcon and GetItemIcon(r.item)
        L:Add({ text = "|cffffd100Book:|r " .. (icon and ("|T" .. icon .. ":14:14|t ") or "") .. (bn or BOOK_NAME[r.item] or ("item " .. r.item))
          .. (r.npcs and "  |cffaaaaaasold by:|r" or ""), indent = 18, tip = function(t) t:SetItemByID(r.item) end })
        for _, id in ipairs(r.npcs or {}) do
          local n = OFA.PROFESSION_RANK_NPCS and OFA.PROFESSION_RANK_NPCS[id]
          if n and friendly(n[4]) then
            L:Add({ text = n[2] .. (n[3] ~= "" and ("  |cff9d9d9d<" .. n[3] .. ">|r") or "") .. "   " .. place(n[8], n[6], n[7])
              .. string.format("  |cff9d9d9d(%.1f, %.1f)|r", n[6], n[7]), indent = 30, map = npcLoc(n) })
          end
        end
      end
      -- rank quest: the quest (status, zone, details) and its givers
      if r.quest then
        questLine(L, r.quest, 18)
        for _, id in ipairs(r.npcs or {}) do
          local n = OFA.PROFESSION_RANK_NPCS and OFA.PROFESSION_RANK_NPCS[id]
          if n and friendly(n[4]) then
            L:Add({ text = "|cffaaaaaagiver:|r " .. n[2] .. "   " .. place(n[8], n[6], n[7])
              .. string.format("  |cff9d9d9d(%.1f, %.1f)|r", n[6], n[7]), indent = 30, map = npcLoc(n) })
          end
        end
      end
    end
  end

  -- specialization quests (Armorsmith / Weaponsmith ...)
  local specs = SPEC_QUESTS[prof]
  if specs then
    local shown = false
    for _, qn in ipairs(specs) do
      for _, qid in ipairs(findSpecQuests(qn)) do
        if not shown then
          L:Add({ text = "Specialization quests", font = "GameFontNormal", color = A.GOLD, gap = 8, height = 18 })
          shown = true
        end
        questLine(L, qid, 4)
      end
    end
  end

  -- trainers: your faction, grouped by the highest rank they teach (Journeyman, Expert, Artisan ...); in a group your zone
  -- first, then by zone. Every group (and the whole list) opens / closes with +/-.
  local groups, total = {}, 0
  local here = myZone()
  local search = A.search()
  for _, t in ipairs(OFA.PROFESSION_TRAINERS and OFA.PROFESSION_TRAINERS[prof] or {}) do
    local hay = (t[2] .. " " .. tostring(t[8]) .. " " .. tostring(town(t[8], t[6], t[7]) or "")):lower()
    if friendly(t[4]) and (search == "" or hay:find(search, 1, true)) then
      local mask = fees.trainers and fees.trainers[t[1]]
      local _, hi = rankNames(mask, ranks)
      hi = hi or 0
      groups[hi] = groups[hi] or {}
      table.insert(groups[hi], { t = t, here = (here and t[8] == here) })
      total = total + 1
    end
  end
  local allKey = prof .. ":all"
  L:Add({ text = (collapsed[allKey] and "|cffffd100+|r " or "|cffffd100-|r ") .. "Trainers (" .. total .. ")",
    font = "GameFontNormal", color = A.GOLD, gap = 8, height = 18,
    onClick = function() collapsed[allKey] = not collapsed[allKey]; A.renderMain() end })
  if collapsed[allKey] then return end
  local ORDER = { 2, 3, 4, 1, 0 } -- Journeyman, Expert, Artisan, then Apprentice only and not known
  for _, hi in ipairs(ORDER) do
    local list = groups[hi]
    if list and #list > 0 then
      table.sort(list, function(a, b)
        if a.here ~= b.here then return a.here end
        if a.t[8] ~= b.t[8] then return a.t[8] < b.t[8] end
        return a.t[2] < b.t[2]
      end)
      local r = ranks[hi]
      local lo = hi > 1 and ranks[hi - 1] and ranks[hi - 1][3] or 1
      local label = r and (r[1] .. "  |cffaaaaaa(" .. lo .. " - " .. tostring(r[3]) .. ")|r") or "|cff9d9d9dRank not known|r"
      local key = prof .. ":" .. hi
      local closed = collapsed[key]
      if closed == nil then closed = (hi <= 1) end
      local anyHere = false
      for _, e in ipairs(list) do if e.here then anyHere = true end end
      L:Add({ text = (closed and "|cffffd100+|r " or "|cffffd100-|r ") .. label .. "  |cffaaaaaa- " .. #list .. " trainer" .. (#list > 1 and "s" or "") .. "|r"
          .. (anyHere and "  |cff40ff40(one in your zone)|r" or ""),
        right = (hi >= 2) and ("|cff9d9d9dteach up to " .. tostring(r and r[3] or "?") .. "|r") or nil,
        indent = 4, bg = 0.06, gap = 4, height = 18, bar = { 1, 0.82, 0 },
        onClick = function() collapsed[key] = not closed; A.renderMain() end })
      if not closed then
        for _, e in ipairs(list) do
          local t = e.t
          local side = (t[4] == "A" and " |cff4d9eff(A)|r") or (t[4] == "H" and " |cffff4747(H)|r") or ""
          L:Add({
            text = (e.here and "|cff40ff40> |r" or "") .. t[2] .. side .. "  |cff9d9d9d<" .. tostring(t[3]) .. ">|r",
            right = place(t[8], t[6], t[7]) .. string.format("  |cff9d9d9d%.1f, %.1f|r", t[6], t[7]),
            map = npcLoc(t), indent = 18, gap = 1,
          })
        end
      end
    end
  end
  if total == 0 then L:Add({ text = "|cff9d9d9dNo trainer for your faction in OneForAll's data" .. (search ~= "" and " (search)" or "") .. ".|r", indent = 4 }) end
end

-- weapon skill prices (warcrafttavern / blizzardwatch / wowpedia, the same in Forever): 10 silver each, Polearms 1 gold and
-- level 20; a friendly-or-better reputation with the trainer's city makes it a little cheaper (the trainer shows the real price)
local POLEARMS = 6
local function weaponPrice(sub) return sub == POLEARMS and 10000 or 1000 end
local function weaponLevel(sub) return sub == POLEARMS and 20 or 1 end

local function renderWeapons(L)
  local OFA = A.OFA()
  local me = A.me()
  local NAME, SPELL, IC = OFA.WEAPON_SKILL_NAME or {}, OFA.WEAPON_SKILL_SPELL or {}, OFA.WEAPON_SKILL_ICON or {}
  local can = {}
  for _, sub in ipairs((OFA.CLASS_WEAPONS or {})[me.real.class] or {}) do can[sub] = true end
  local function known(sub)
    local sp = SPELL[sub]
    if not sp then return false end
    if IsPlayerSpell then return IsPlayerSpell(sp) and true or false end
    if IsSpellKnown then return IsSpellKnown(sp) and true or false end
    return false
  end
  A.header(L, "|TInterface\\Icons\\INV_Sword_04:18:18|t  Weapon masters", 2)
  L:Add({ text = "|cff9d9d9dPrices: every weapon skill " .. money(1000) .. "|cff9d9d9d, Polearms " .. money(10000)
    .. "|cff9d9d9d (from level 20). A good reputation with the trainer's city can make it a little cheaper - the trainer "
    .. "shows the real price. |cff40ff40Green|cff9d9d9d = your class can learn it and you don't know it yet, white = known, "
    .. "grey = not for your class.|r" })
  local here = myZone()
  local list = {}
  for _, t in ipairs(OFA.WEAPON_TRAINERS or {}) do
    if friendly(t.side) then list[#list + 1] = t end
  end
  table.sort(list, function(a, b)
    local ah, bh = (a.city == here), (b.city == here)
    if ah ~= bh then return ah end
    return a.city < b.city
  end)

  -- everything your class can still learn, where, and what it costs in all
  local still, where, total = {}, {}, 0
  for _, t in ipairs(list) do
    for _, sub in ipairs(t.skills or {}) do
      if can[sub] and not known(sub) then
        if not where[sub] then still[#still + 1] = sub; where[sub] = {}; total = total + weaponPrice(sub) end
        table.insert(where[sub], t.name .. " (" .. t.city .. ")")
      end
    end
  end
  L:Add({ text = "You can still learn", font = "GameFontNormal", color = A.GOLD, gap = 8, height = 18,
    right = (#still > 0) and ("|cffaaaaaaall:|r " .. money(total)) or nil })
  if #still == 0 then
    L:Add({ text = "|cff40ff40Every weapon skill your class can use is known.|r", indent = 4 })
  else
    table.sort(still, function(a, b) return tostring(NAME[a]) < tostring(NAME[b]) end)
    for _, sub in ipairs(still) do
      local lvl = weaponLevel(sub)
      local lvlTxt = (lvl > 1) and ((me.level < lvl) and ("  |cffff5050level " .. lvl .. "|r") or ("  |cff9d9d9dlevel " .. lvl .. "|r")) or ""
      local icon = IC[sub] and ("|TInterface\\Icons\\" .. IC[sub] .. ":14:14|t ") or ""
      L:Add({ text = icon .. "|cff40ff40" .. tostring(NAME[sub] or sub) .. "|r" .. lvlTxt .. "   |cff9d9d9d" .. table.concat(where[sub], ", ") .. "|r",
        right = money(weaponPrice(sub)), indent = 4, gap = 1 })
    end
  end

  -- every weapon master: what they teach, with the price; the total of what you can learn there
  for _, t in ipairs(list) do
    local loc = { mapID = t.map, x = t.x, y = t.y, label = t.name .. ", " .. t.city }
    local side = (t.side == "A" and " |cff4d9eff(A)|r") or (t.side == "H" and " |cffff4747(H)|r") or ""
    local here_total = 0
    for _, sub in ipairs(t.skills or {}) do if can[sub] and not known(sub) then here_total = here_total + weaponPrice(sub) end end
    L:Add({ text = ((t.city == here) and "|cff40ff40> |r" or "") .. t.name .. side .. "  |cff9d9d9d<Weapon Master>|r"
        .. (here_total > 0 and ("   |cffaaaaaayours here:|r " .. money(here_total)) or ""),
      right = place(t.city, t.x, t.y) .. string.format("  |cff9d9d9d%.1f, %.1f|r", t.x, t.y),
      map = loc, font = "GameFontHighlight", bg = 0.045, gap = 8 })
    for _, sub in ipairs(t.skills or {}) do
      local k = known(sub)
      local col = k and "|cffffffff" or (can[sub] and "|cff40ff40" or "|cff6a6a6a")
      local icon = IC[sub] and ("|TInterface\\Icons\\" .. IC[sub] .. ":14:14|t ") or ""
      local lvl = weaponLevel(sub)
      L:Add({ text = icon .. col .. tostring(NAME[sub] or sub) .. (k and " (known)" or "") .. "|r"
          .. ((lvl > 1) and ("  |cff9d9d9dlevel " .. lvl .. "|r") or ""),
        -- every skill shows its price: grey when known or not for your class
        right = (k or not can[sub]) and ("|cff9d9d9d" .. (money(weaponPrice(sub)):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) .. "|r")
          or money(weaponPrice(sub)), indent = 18, gap = 0, height = 15 })
    end
  end
end

local function pickDefault()
  if viewPicked then return end
  viewPicked = true
  local mine = myProfessions()
  for _, p in ipairs(PROFS) do if mine[p] then view = p; return end end
end

function ns.RenderTrainers(L)
  A = A or ns.api
  pickDefault()
  if view == "weapons" then renderWeapons(L) else renderProfession(L, view) end
end

function ns.RenderTrainersNav(N)
  A = A or ns.api
  pickDefault()
  local mine = myProfessions()
  local function item(key, text, right)
    local sel = (view == key)
    N:Add({ text = text, right = right, bg = sel and 0.16 or nil, bar = sel and A.GOLD or nil, height = 17,
      onClick = function() view = key; A.renderAll() end })
  end
  N:Add({ text = "Professions", font = "GameFontNormal", color = A.GOLD, gap = 2, height = 18 })
  -- your professions first
  local order = {}
  for _, p in ipairs(PROFS) do if mine[p] then order[#order + 1] = p end end
  for _, p in ipairs(PROFS) do if not mine[p] then order[#order + 1] = p end end
  for _, p in ipairs(order) do
    local m = mine[p]
    item(p, "|TInterface\\Icons\\" .. ICON[p] .. ":14:14|t " .. (m and p or ("|cffbbbbbb" .. p .. "|r")),
      m and ("|cff40ff40" .. m.rank .. "/" .. m.max .. "|r") or nil)
  end
  N:Add({ text = "Weapons", font = "GameFontNormal", color = A.GOLD, gap = 8, height = 18 })
  item("weapons", "|TInterface\\Icons\\INV_Sword_04:14:14|t Weapon masters")
end
