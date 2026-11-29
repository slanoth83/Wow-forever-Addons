-- HealBotSetup (WoW Forever, interface 16001)
-- Puts these HealBot settings in place once per character (and again with /hbsetup):
--   HoTs:    HealBot's buff monitoring on (without it Forever shows no HoT icons at all), only the
--            watched HoTs are shown (no other buffs; druid: Rejuvenation + Regrowth), native
--            icons with countdown numbers always shown, only auras up to 60 s, duration text on
--            HealBot's own icons from 99 s left (= practically always).
--   Debuffs: debuff monitoring on (also in combat), bar colour + warning, the class cure spells
--            (e.g. druid: Remove Curse + Abolish/Cure Poison) if none are set, debuffs you can't
--            dispel are shown too, debuff icons keep their duration text (from 99 s left).
-- Only HealBot's own setting functions are used. A reload makes every change visible.

local VERSION = 2
local applied = false

local function print_(msg) DEFAULT_CHAT_FRAME:AddMessage("|cff00ccffHealBotSetup:|r " .. msg) end

local function noCureSpells()
  local t = HealBot_Config_Cures and HealBot_Config_Cures.HealBotDebuffText
  if type(t) ~= "table" then return true end
  for i = 1, 5 do
    if t[i] and t[i] ~= "" and t[i] ~= HEALBOT_WORDS_NONE and t[i] ~= "None" then return false end
  end
  return true
end

local function cureList()
  local t = HealBot_Config_Cures and HealBot_Config_Cures.HealBotDebuffText or {}
  local out = {}
  for i = 1, 5 do
    if t[i] and t[i] ~= HEALBOT_WORDS_NONE and t[i] ~= "None" then out[#out + 1] = t[i] end
  end
  return #out > 0 and table.concat(out, ", ") or "none known yet"
end

StaticPopupDialogs["HEALBOTSETUP_RELOAD"] = {
  text = "HealBotSetup: HealBot settings for HoTs, curses and poisons are in place.\nReload the UI now to see them?",
  button1 = "Reload",
  button2 = "Later",
  OnAccept = function() ReloadUI() end,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
}

local function apply(manual)
  if InCombatLockdown() then
    print_("in combat – the settings are put in place after combat.")
    return false
  end
  if not (HealBot_Config_Cures and HealBot_Globals and Healbot_Config_Skins) then
    if manual then print_("HealBot isn't loaded yet.") end
    return false
  end

  -- ---- debuffs (curse, poison ...) ----
  if noCureSpells() and HealBot_Spells_ResetCures and HealBot_Data and HealBot_Data["PCLASSTRIM"] then
    pcall(HealBot_Spells_ResetCures, HealBot_Data["PCLASSTRIM"])
  end
  local c = HealBot_Config_Cures
  c.DebuffWatch = true
  c.DebuffWatchInCombat = true
  c.CDCshownHB = true
  c.ShowDebuffWarning = true
  c.IgnoreCannotDispell = false
  if HealBot_Update_BuffsForSpec then pcall(HealBot_Update_BuffsForSpec, "Debuff") end
  if HealBot_Timers_Set then pcall(HealBot_Timers_Set, "AURA", "DebuffReset") end

  -- ---- HoTs: buff monitoring on, only the watched HoTs ----
  -- Forever shows no HoT icons at all while "monitor buffs" (BuffWatch) is off.
  local b = HealBot_Config_Buffs
  if b then
    b.BuffWatch = true
    b.BuffWatchInCombat = true
    b.BuffCustomWatchInCombat = true
    b.AutoBuff = 1 -- no other buffs automatically, just the watched HoTs
  end
  -- druid: watch only the HoTs (not Barkskin, Frenzied Regeneration, Innervate)
  local w = HealBot_Globals.WatchHoT and HealBot_Globals.WatchHoT["DRUI"]
  if w then
    for _, id in ipairs({ 22812, 22842, 29166 }) do w[id] = nil end
    if w[774] == nil then w[774] = 1 end   -- Rejuvenation (cast by you)
    if w[8936] == nil then w[8936] = 1 end -- Regrowth (cast by you)
  end
  if HealBot_Timers_Set then
    pcall(HealBot_Timers_Set, "AURA", "ConfigClassHoT")
    pcall(HealBot_Timers_Set, "AURA", "BuffTagNames")
  end

  -- ---- native buff/debuff icons (HoTs in combat) ----
  if HealBot_CombatAuras_SetOption then
    HealBot_CombatAuras_SetOption("enabled", true)
    HealBot_CombatAuras_SetOption("persist", true)
    HealBot_CombatAuras_SetOption("nums", "on")
    HealBot_CombatAuras_SetOption("maxdur", 60)
  end

  -- ---- duration text on HealBot's own buff / debuff icons (all skins, frames, icon sets) ----
  local n = 0
  if hbv_Skins_SetIconTextVarSkin and Healbot_Config_Skins.IconSetsText then
    for _, skin in ipairs(Healbot_Config_Skins.Skins or {}) do
      if Healbot_Config_Skins.IconSetsText[skin] then
        for frame = 1, 10 do
          for set = 1, 3 do
            hbv_Skins_SetIconTextVarSkin(true, skin, "BUFFSDUR", frame, set)
            hbv_Skins_SetIconTextVarSkin(99, skin, "BUFFDURTHRH", frame, set)
            hbv_Skins_SetIconTextVarSkin(true, skin, "DBSDUR", frame, set)
            hbv_Skins_SetIconTextVarSkin(99, skin, "DBDURTHRH", frame, set)
          end
        end
        n = n + 1
      end
    end
  end

  HealBotSetupDB = HealBotSetupDB or {}
  HealBotSetupDB.version = VERSION
  applied = true
  print_("done – HoTs monitored with countdown, debuffs monitored (cure spells: " .. cureList() .. "), duration text on " .. n .. " skins.")
  StaticPopup_Show("HEALBOTSETUP_RELOAD")
  return true
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:SetScript("OnEvent", function(_, event)
  HealBotSetupDB = HealBotSetupDB or {}
  if applied or (HealBotSetupDB.version or 0) >= VERSION then return end
  if event == "PLAYER_ENTERING_WORLD" then
    -- HealBot finishes its own start-up first
    C_Timer.After(8, function() if not applied then apply(false) end end)
  elseif event == "PLAYER_REGEN_ENABLED" then
    C_Timer.After(2, function() if not applied then apply(false) end end)
  end
end)

SLASH_HEALBOTSETUP1 = "/hbsetup"
SlashCmdList["HEALBOTSETUP"] = function() apply(true) end
