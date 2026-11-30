-- QuestPlanner: item sources for BiS items that OneForAll's item data does not cover.
-- Source: Wowhead WoW Forever database (wowhead.com/forever), checked 2026-11-30.
-- Used only as a fallback in the BiS tab; OneForAll's own files are not changed.
local ADDON, ns = ...

-- single items: k = drop / object / quest, n = NPC, object or quest name, z = zone
local ITEMS = {
  [18531]  = { k = "drop",   n = "Mizzle the Crafty",    z = "Dire Maul" },
  [22254]  = { k = "object", n = "Secret Safe",          z = "Blackrock Depths" },
  [23125]  = { k = "drop",   n = "Balzaphon",            z = "Stratholme" },
  [275736] = { k = "quest",  n = "Work Well Done",       q = 93848 },
  [275740] = { k = "quest",  n = "Work Well Done",       q = 93848 },
  [284079] = { k = "drop",   n = "Scarlet High Clerist", z = "Western Plaguelands" },
}

-- ID ranges of Forever's new items
local RANGES = {
  -- Forever's dungeon class sets (Feralheart, Darkmantle, Heroism, Beastmaster's, Sorcerer's,
  -- Soulforge, Virtuous, Deathmist, The Five Thunders ...): every piece is sold by the vendors;
  -- the level 58 pieces are also rewards of Anthion's Parting Words, many others also come
  -- from the dungeon set boxes.
  { 226772, 227030, "set" },
  -- new level 60 rings, cloaks, trinkets, relics and belts
  { 272393, 272440, "pix" },
}

-- Pix Xizzix <Undermine Trader> (npc 227853) prices in Tarnished Undermine Real, by slot
local PIX_COST = {
  INVTYPE_WAIST = 100, INVTYPE_FINGER = 75, INVTYPE_CLOAK = 75,
  INVTYPE_RELIC = 50, INVTYPE_TRINKET = 125,
}

local function rangeOf(id)
  for _, r in ipairs(RANGES) do
    if id >= r[1] and id <= r[2] then return r[3] end
  end
end

-- returns a list of { text = ..., price = copper or nil } lines, or nil when the item is unknown
function ns.BisSource(id)
  local it = ITEMS[id]
  if it then
    if it.k == "drop" then
      return { { text = "|cffffd100Drop:|r " .. it.n .. "  |cff9d9d9d(" .. it.z .. ")|r" } }
    elseif it.k == "object" then
      return { { text = "|cffffd100Container:|r " .. it.n .. "  |cff9d9d9d(" .. it.z .. ")|r" } }
    elseif it.k == "quest" then
      return { { text = "|cffffd100Quest:|r " .. it.n, quest = it.q } }
    end
  end
  local r = rangeOf(id)
  if not r then return end
  local _, _, _, _, minLevel, _, _, _, _, _, sell = GetItemInfo(id)
  local price = sell and sell > 0 and sell * 5 or nil -- vendors sell these at 5x the sell price
  if r == "set" then
    local horde = UnitFactionGroup("player") == "Horde"
    local out = { { text = "|cffffd100Vendor:|r " .. (horde and "Mokvar (Orgrimmar)" or "Deliana (Ironforge)"),
      price = price } }
    if minLevel and minLevel >= 58 then
      out[#out + 1] = { text = "|cffffd100Quest:|r Anthion's Parting Words", quest = horde and 84191 or 84184 }
    end
    return out
  elseif r == "pix" then
    local loc = GetItemInfoInstant and select(4, GetItemInfoInstant(id))
    local cost = PIX_COST[loc or ""]
    return { { text = "|cffffd100Vendor:|r Pix Xizzix (Booty Bay, Stranglethorn Vale)"
      .. (cost and ("   |cffaaaaaacost:|r " .. cost .. " Tarnished Undermine Real") or "") } }
  end
end
