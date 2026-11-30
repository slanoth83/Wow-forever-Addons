-- QuestPlanner - BiS tab
-- OneForAll's BiS lists (OneForAll.BIS_LISTS: wowtbc.gg WoW Forever "Pre Raid", per class and spec) - the 6 best items
-- per slot like OneForAll's Armory shows them (its pick first, then the alternatives) - and where every item comes from,
-- from OneForAll's item index (OneForAll.GearIndex): boss drop (Map = dungeon entrance), quest (status, zone and the whole
-- quest line with its pre-quests), crafted (recipe, materials and their cost: OneForAll's Skill-Up prices = vendor or AH),
-- reputation / set / world drop (AH price when known). Quest status is always your own character's.

local _, ns = ...
local A -- ns.api (QuestPlanner.lua)

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
local GetItemCount = GetItemCount or (C_Item and C_Item.GetItemCount)
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

local PER_SLOT = 6
local SPECS = { -- same names and icons as OneForAll's BiS view
  WARRIOR = { { "Arms", "Ability_Warrior_SavageBlow" }, { "Fury", "Ability_Warrior_InnerRage" }, { "Protection", "Ability_Warrior_DefensiveStance" } },
  PALADIN = { { "Holy", "Spell_Holy_HolyBolt" }, { "Protection", "Spell_Holy_DevotionAura" }, { "Retribution", "Spell_Holy_AuraOfLight" }, { "Shockadin", "Spell_Holy_SearingLight" } },
  HUNTER = { { "Beast Mastery", "Ability_Hunter_BeastTaming" }, { "Marksmanship", "Ability_Marksmanship" }, { "Survival", "Ability_Hunter_SwiftStrike" }, { "Survival Melee", "Ability_MeleeDamage" } },
  ROGUE = { { "Assassination", "Ability_Rogue_Eviscerate" }, { "Combat", "Ability_BackStab" }, { "Subtlety", "Ability_Stealth" } },
  PRIEST = { { "Discipline", "Spell_Holy_WordFortitude" }, { "Holy", "Spell_Holy_HolyBolt" }, { "Shadow", "Spell_Shadow_ShadowWordPain" } },
  SHAMAN = { { "Elemental", "Spell_Nature_Lightning" }, { "Enhancement", "Spell_Nature_LightningShield" }, { "Restoration", "Spell_Nature_MagicImmunity" } },
  MAGE = { { "Arcane", "Spell_Holy_MagicalSentry" }, { "Fire", "Spell_Fire_FireBolt02" }, { "Frost", "Spell_Frost_FrostBolt02" } },
  WARLOCK = { { "Affliction", "Spell_Shadow_DeathCoil" }, { "Demonology", "Spell_Shadow_Metamorphosis" }, { "Destruction", "Spell_Shadow_RainOfFire" } },
  DRUID = { { "Balance", "Spell_Nature_StarFall" }, { "Feral DPS", "Ability_Druid_CatForm" }, { "Feral Tank", "Ability_Racial_BearForm" }, { "Restoration", "Spell_Nature_HealingTouch" } },
}
local SPEC_ALIAS = { ["Feral Combat"] = "Feral DPS" }
-- list keys -> slot name; rings and trinkets are two lists each, shown as one slot
local SLOTS = {
  { "head", "Head" }, { "neck", "Neck" }, { "shoulder", "Shoulder" }, { "back", "Back" }, { "chest", "Chest" },
  { "wrist", "Wrist" }, { "hands", "Hands" }, { "waist", "Waist" }, { "legs", "Legs" }, { "feet", "Feet" },
  { "finger1", "Finger", "finger2" }, { "trinket1", "Trinket", "trinket2" }, { "weapon", "Main Hand" },
  { "offhand", "Off Hand" }, { "ranged", "Ranged" },
}

local view = { class = nil, spec = nil, slot = "all" }
local open = {}     -- ["slot:itemID"] = details shown
local recipeCache = {}

local function classColor(tok)
  local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[tok]
  return (c and c.colorStr and ("|c" .. c.colorStr)) or "|cffffffff"
end

local function money(c)
  if not c then return "?" end
  c = math.floor(c + 0.5)
  local g, s, cp = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  local t = {}
  if g > 0 then t[#t + 1] = "|cffffd700" .. g .. "g|r" end
  if s > 0 then t[#t + 1] = "|cffc7c7cf" .. s .. "s|r" end
  if g == 0 and (cp > 0 or s == 0) then t[#t + 1] = "|cffeda55f" .. cp .. "c|r" end
  return table.concat(t, " ")
end

-- the class / spec shown: your own at first (your talent spec), else what was picked
local function current()
  local OFA, me = A.OFA(), A.me()
  local lists = OFA.BIS_LISTS or {}
  local cls = view.class or me.real.class
  if not lists[cls] then cls = "WARRIOR" end
  view.class = cls
  local specs = {}
  for _, sp in ipairs(SPECS[cls] or {}) do if lists[cls][sp[1]] then specs[#specs + 1] = sp end end
  for name in pairs(lists[cls] or {}) do -- specs we have no icon for
    local known = false
    for _, sp in ipairs(specs) do if sp[1] == name then known = true end end
    if not known then specs[#specs + 1] = { name, "INV_Misc_QuestionMark" } end
  end
  if not (view.spec and lists[cls][view.spec]) then
    view.spec = nil
    local GV = OFA.GearValue
    local mine = cls == me.real.class and GV and GV.SpecName and GV.SpecName()
    mine = mine and (SPEC_ALIAS[mine] or mine)
    if mine and lists[cls][mine] then view.spec = mine end
    view.spec = view.spec or (specs[1] and specs[1][1])
  end
  return cls, view.spec, specs
end

-- { { key, name, items = { { id, bis }, ... } }, ... }: the pick(s) first, then the alternatives, PER_SLOT per slot
local function bisSlots(cls, spec)
  local OFA = A.OFA()
  local data = OFA.BIS_LISTS and OFA.BIS_LISTS[cls] and OFA.BIS_LISTS[cls][spec]
  data = data and data.preraid
  local out = {}
  if not data then return out end
  for _, sl in ipairs(SLOTS) do
    local picks, alts, seen, items = {}, {}, {}, {}
    for _, k in ipairs({ sl[1], sl[3] }) do
      for _, id in ipairs(data[k] or {}) do
        if id < 0 then picks[#picks + 1] = -id else alts[#alts + 1] = id end
      end
    end
    for pass, t in ipairs({ picks, alts }) do
      for _, id in ipairs(t) do
        if not seen[id] and #items < PER_SLOT then
          seen[id] = true
          items[#items + 1] = { id = id, bis = (pass == 1) }
        end
      end
    end
    if #items > 0 then out[#out + 1] = { key = sl[1], name = sl[2], items = items } end
  end
  return out
end

local function recipeOf(prof, spell)
  local key = tostring(prof) .. ":" .. tostring(spell)
  if recipeCache[key] ~= nil then return recipeCache[key] or nil end
  local OFA = A.OFA()
  for _, r in ipairs((OFA.PROFESSION_RECIPES or {})[prof] or {}) do
    if r.s == spell then recipeCache[key] = r; return r end
  end
  recipeCache[key] = false
end

-- material cost of one craft with OneForAll's prices (vendor or AH, else a guess); total, guessed?, missing price?
local function craftCost(r)
  local SU = A.OFA().SkillUp
  if not (SU and SU.BuyPrice) then return nil end
  local total, guess, missing = 0, false, false
  for _, g in ipairs(r.r or {}) do
    local p, src = SU.BuyPrice(g[1])
    if p then
      total = total + p * (g[2] or 1)
      if src == "guess" then guess = true end
    else missing = true end
  end
  return total, guess, missing
end

local function ahPrice(id)
  local SU = A.OFA().SkillUp
  return SU and SU.AHPrice and SU.AHPrice(id) or nil
end

-- the item line: rank, BiS star, icon + name, required level; right: your upgrade %, equipped / in bags
local function itemRow(L, slot, it, rank, e)
  local OFA, me = A.OFA(), A.me()
  local name, _, quality, _, reqLevel = nil, nil, nil, nil, nil
  if GetItemInfo then name, _, quality, _, reqLevel = GetItemInfo(it.id) end
  if not name and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, it.id) end
  name = name or (e and e.name) or ("Item " .. it.id)
  quality = quality or (e and e.q)
  local icon = GetItemIcon and GetItemIcon(it.id)
  local qc = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
  local key = slot.key .. ":" .. it.id
  local text = "|cff9d9d9d" .. rank .. ".|r " .. (it.bis and "|cffffd100*BiS*|r " or "")
    .. (icon and ("|T" .. icon .. ":16:16|t ") or "") .. (qc and qc.hex or "|cffffffff") .. name .. "|r"
  if reqLevel and reqLevel > me.level then text = text .. "  |cffff5050lvl " .. reqLevel .. "|r" end

  local right = {}
  local GV = OFA.GearValue
  if view.class == me.real.class and GV and GV.Change then
    local kind, pct = GV.Change(it.id)
    if kind == "worn" then right[#right + 1] = "|cff40ff40equipped|r"
    elseif kind == "up" then right[#right + 1] = (GV.UP or "") .. " |cff40ff40+" .. GV.Pct(pct) .. "%|r"
    elseif kind == "new" then right[#right + 1] = "|cff40ff40new slot|r"
    elseif kind == "down" then right[#right + 1] = "|cffff6060-" .. GV.Pct(pct) .. "%|r"
    elseif kind == "same" then right[#right + 1] = "|cff9d9d9d=|r" end
    if kind ~= "worn" and GetItemCount and (GetItemCount(it.id) or 0) > 0 then right[#right + 1] = "|cffffd100in bags|r" end
  end
  L:Add({
    text = (open[key] and "|cffffd100-|r " or "|cffffd100+|r ") .. text, indent = 4, gap = 3, bg = 0.045,
    bar = it.bis and { 1, 0.82, 0 } or { 0.35, 0.35, 0.35 }, right = table.concat(right, "  "), height = 20,
    tip = function(t) t:SetItemByID(it.id) end,
    onClick = function()
      if IsModifiedClick and IsModifiedClick("CHATLINK") then
        local _, link = GetItemInfo(it.id)
        if link then ChatEdit_InsertLink(link) end
        return
      elseif IsModifiedClick and IsModifiedClick("DRESSUP") then
        local _, link = GetItemInfo(it.id)
        if link and DressUpItemLink then DressUpItemLink(link) end
        return
      end
      open[key] = not open[key]
      A.renderMain()
    end,
  })
  return key
end

-- where the item comes from (always shown) and the details (when the item is open)
local function sourceLines(L, it, e, isOpen)
  local OFA = A.OFA()
  local IND = 26
  if not e then
    local p = ahPrice(it.id)
    local extra = ns.BisSource and ns.BisSource(it.id)
    if extra then
      for _, x in ipairs(extra) do
        L:Add({ text = x.text .. (x.price and ("   |cffaaaaaacost:|r " .. money(x.price)) or "")
          .. "  |cff666666(Wowhead)|r", indent = IND })
      end
      if p then L:Add({ text = "|cffaaaaaaAH:|r " .. money(p), indent = IND + 10 }) end
      return
    end
    L:Add({ text = "|cff9d9d9dSource: not in OneForAll's item data (raid, PvP or not in the game yet)|r"
      .. (p and ("   |cffaaaaaaAH:|r " .. money(p)) or ""), indent = IND })
    return
  end
  -- quest reward: the quest row with status / zone; click it for the whole quest line (pre-quests)
  if e.qid then
    local Q = A.questFor(e.qid, e)
    if Q then
      local st, arg = A.status(Q)
      if st == "other" then st = "avail" end -- the BiS list can be another class's: show the quest anyway
      A.questRow(L, Q, st, arg, IND) -- click the quest: its details and the whole quest line
    else
      L:Add({ text = "|cffffd100Quest:|r " .. tostring(e.src), indent = IND })
    end
    return
  end
  -- boss / trash drop in a dungeon or raid
  if e.boss or e.d then
    local d = e.d
    local loc = d and A.dungeonEntrance(d)
    local lvl = d and d.level and ("  |cff9d9d9d(" .. d.level .. ")|r") or ""
    L:Add({ text = "|cffffd100Drop:|r " .. tostring(e.src) .. lvl, indent = IND, map = loc })
    if isOpen and d then
      L:Add({ text = "|cff9d9d9d" .. tostring(d.area or "") .. (d.raid and "  ·  raid" or "") .. "|r", indent = IND + 10 })
    end
    return
  end
  -- crafted: profession, skill, material cost; open: recipe and every material with its price
  if e.prof then
    local r = recipeOf(e.prof, e.ps)
    local cost, guess, missing
    if r then cost, guess, missing = craftCost(r) end
    local costTxt = cost and ("   |cffaaaaaacost:|r " .. (guess and "~" or "") .. money(cost) .. (missing and " |cffff9933+ ?|r" or "")) or ""
    local ah = ahPrice(it.id)
    local ahTxt = ah and ("   |cffaaaaaaAH:|r " .. money(ah)) or ""
    L:Add({ text = "|cffffd100Crafted:|r " .. tostring(e.src) .. costTxt .. ahTxt, indent = IND })
    if isOpen and r then
      local SU = OFA.SkillUp
      if r.rn then L:Add({ text = "|cffaaaaaaRecipe:|r " .. r.rn .. (r.req and ("  (skill " .. r.req .. ")") or ""), indent = IND + 10 }) end
      for _, g in ipairs(r.r or {}) do
        local p, src
        if SU and SU.BuyPrice then p, src = SU.BuyPrice(g[1]) end
        local each = p and (money(p) .. " " .. (src == "vendor" and "|cff9d9d9dvendor|r" or src == "ah" and "|cff9d9d9dAH|r" or "|cff9d9d9dguess|r")) or "|cff9d9d9dno price|r"
        local icon = GetItemIcon and GetItemIcon(g[1])
        L:Add({ text = (g[2] or 1) .. "x " .. (icon and ("|T" .. icon .. ":14:14|t ") or "") .. tostring(g[3] or ("Item " .. g[1])),
          right = (p and ((g[2] or 1) > 1) and (money(p * (g[2] or 1)) .. "  |cff9d9d9d(" .. each .. " each)|r") or each),
          indent = IND + 10, tip = function(t) t:SetItemByID(g[1]) end })
      end
      L:Add({ text = "|cff9d9d9dPrices: OneForAll Skill-Up (the cheaper of vendor and AH; ~ = a guess for a material without a price).|r", indent = IND + 10 })
    end
    return
  end
  -- world drop / BoE
  if e.world then
    local ah = ahPrice(it.id)
    L:Add({ text = "|cffffd100World drop|r (Bind on Equip)" .. (ah and ("   |cffaaaaaaAH:|r " .. money(ah)) or "   |cff9d9d9dno AH price|r"), indent = IND })
    return
  end
  -- reputation reward, set piece, anything else
  local ah = ahPrice(it.id)
  L:Add({ text = "|cffffd100Source:|r " .. tostring(e.src or "?") .. (ah and ("   |cffaaaaaaAH:|r " .. money(ah)) or ""), indent = IND })
end

function ns.RenderBis(L)
  A = A or ns.api
  local OFA = A.OFA()
  if not (OFA and OFA.BIS_LISTS) then
    A.header(L, "BiS list", 2)
    L:Add({ text = "|cffff4040OneForAll's BiS lists are not available (update OneForAll?).|r" })
    return
  end
  local cls, spec = current()
  local search = A.search()
  A.header(L, "BiS  " .. classColor(cls) .. spec .. " " .. A.className(cls) .. "|r  |cff9d9d9d(Pre Raid)|r"
    .. (view.slot ~= "all" and ("  -  " .. view.slot) or ""), 2)
  L:Add({ text = "|cff9d9d9dOneForAll's BiS lists (wowtbc.gg WoW Forever, Pre Raid): the " .. PER_SLOT .. " best items per slot, "
    .. "*BiS* = their pick. Under each item where it comes from; click an item for details (quest line, materials and cost). "
    .. "Upgrade % and quest status are your own character's.|r" })
  local byId
  if OFA.GearIndex then byId = select(2, OFA.GearIndex()) end
  byId = byId or {}
  local shown = 0
  for _, slot in ipairs(bisSlots(cls, spec)) do
    if view.slot == "all" or view.slot == slot.name then
      local first = true
      for rank, it in ipairs(slot.items) do
        local nm = GetItemInfo and GetItemInfo(it.id)
        local e = byId[it.id]
        if search == "" or ((nm or (e and e.name) or ""):lower():find(search, 1, true)) then
          if first then
            L:Add({ text = slot.name, font = "GameFontNormal", color = A.GOLD, gap = 10, height = 18 })
            first = false
          end
          local key = itemRow(L, slot, it, rank, e)
          sourceLines(L, it, e, open[key])
          shown = shown + 1
        end
      end
    end
  end
  if shown == 0 then L:Add({ text = "|cff9d9d9dNothing to show" .. (search ~= "" and " (search)" or "") .. ".|r", gap = 6 }) end
end

function ns.RenderBisNav(N)
  A = A or ns.api
  local OFA = A.OFA()
  if not (OFA and OFA.BIS_LISTS) then return end
  local cls, spec, specs = current()
  local function item(text, sel, onClick, right, height)
    N:Add({ text = text, right = right, bg = sel and 0.16 or nil, bar = sel and A.GOLD or nil, height = height or 17,
      onClick = function() onClick(); A.renderAll() end })
  end
  N:Add({ text = "Spec", font = "GameFontNormal", color = A.GOLD, gap = 2, height = 18 })
  for _, sp in ipairs(specs) do
    item("|TInterface\\Icons\\" .. sp[2] .. ":14:14|t " .. sp[1], sp[1] == spec, function() view.spec = sp[1] end)
  end
  N:Add({ text = "Slots", font = "GameFontNormal", color = A.GOLD, gap = 8, height = 18 })
  item("All slots", view.slot == "all", function() view.slot = "all" end)
  for _, slot in ipairs(bisSlots(cls, spec)) do
    item(slot.name, view.slot == slot.name, function() view.slot = slot.name end)
  end
  N:Add({ text = "Class", font = "GameFontNormal", color = A.GOLD, gap = 8, height = 18 })
  for _, tok in ipairs(A.CLASS_ORDER) do
    if OFA.BIS_LISTS[tok] then
      local mine = (tok == A.me().real.class) and "  |cff9d9d9d(you)|r" or ""
      item(classColor(tok) .. A.className(tok) .. "|r" .. mine, tok == cls, function() view.class, view.spec = tok, nil end, nil, 15)
    end
  end
end
