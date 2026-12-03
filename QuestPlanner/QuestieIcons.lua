-- QuestPlanner - key and attunement quests in Questie
-- When Questie is installed: the quest giver ("!") of a dungeon key quest gets a key icon, of a raid attunement
-- quest the map's dungeon portal and of a bag quest a bag; their turn-in ("?") keeps Questie's icon with a small key / portal in the corner.
-- These quests' map icons are shown even when Questie hides that kind of quest (dungeon / raid / low level filters),
-- and Questie's tracker shows the icon before their name. Questie itself is not changed: its functions are wrapped
-- at run time, so a Questie update doesn't remove this. The quest lists are QuestPlanner's (ns.QuestUnlocks).
local _, ns = ...

local KEY_TEX = "Interface\\Icons\\INV_Misc_Key_03"
local PORTAL_FALLBACK = "Interface\\Icons\\Spell_Arcane_PortalIronForge"
local BAG_TEX = "Interface\\Icons\\INV_Misc_Bag_08"
local KEY_TAG = "|T" .. KEY_TEX .. ":14:14|t "
local BAG_TAG = "|T" .. BAG_TEX .. ":14:14|t "

local hasAtlas
local function portalAtlas()
  if hasAtlas == nil then
    hasAtlas = (C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("Dungeon")) and true or false
  end
  return hasAtlas
end
local function portalTag()
  return portalAtlas() and "|A:Dungeon:16:16|a " or ("|T" .. PORTAL_FALLBACK .. ":14:14|t ")
end

local function kindOf(id)
  if not (id and ns.QuestUnlocks) then return nil end
  local _, kind = ns.QuestUnlocks(id)
  return kind
end

-- put our icon on a Questie map / minimap icon frame (or take it off a reused frame)
local function decorate(frame)
  local data = frame and frame.data
  local kind = data and (data.Type == "available" or data.Type == "complete") and kindOf(data.Id)
  local tex = frame and frame.texture
  if not tex then return end
  if frame.qpBadge then frame.qpBadge:Hide() end
  if frame.qpChanged then tex:SetTexCoord(0, 1, 0, 1); frame.qpChanged = nil end
  if not kind then return end
  if data.Type == "available" then
    -- the quest giver: our icon instead of the "!"
    if kind == "attune" and portalAtlas() then
      tex:SetAtlas("Dungeon")
    else
      tex:SetTexture(kind == "attune" and PORTAL_FALLBACK or kind == "bag" and BAG_TEX or KEY_TEX)
      tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    tex:SetVertexColor(1, 1, 1, 1)
    frame.qpChanged = true
  else
    -- the turn-in: Questie's "?" and a small badge in the corner
    local b = frame.qpBadge
    if not b then
      b = frame:CreateTexture(nil, "OVERLAY", nil, 7)
      b:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 3, -3)
      frame.qpBadge = b
    end
    local w = frame:GetWidth() or 16
    b:SetSize(w * 0.6, w * 0.6)
    if kind == "attune" and portalAtlas() then
      b:SetAtlas("Dungeon")
    else
      b:SetTexture(kind == "attune" and PORTAL_FALLBACK or kind == "bag" and BAG_TEX or KEY_TEX)
      b:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    b:Show()
  end
end

local hooked = false
local function hookQuestie()
  if hooked or not (QuestieLoader and QuestieLoader.ImportModule) then return end
  local ok, QuestieFrame = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieFrame")
  local private = ok and QuestieFrame and QuestieFrame.private
  if not (private and private.UpdateTexture and private.ShouldBeHidden) then return end
  hooked = true

  -- icons
  local origUpdate = private.UpdateTexture
  local function update(self, texture)
    origUpdate(self, texture)
    pcall(decorate, self)
  end
  private.UpdateTexture = update

  -- always show the giver / turn-in of these quests (Questie's own on / off switches still count)
  local origHidden = private.ShouldBeHidden
  local function hidden(self)
    local data = self.data
    if data and (data.Type == "available" or data.Type == "complete") and kindOf(data.Id) then
      local p = Questie.db and Questie.db.profile
      if p and ((not p.enabled) or ((not p.enableMapIcons) and not self.miniMapIcon)
        or ((not p.enableMiniMapIcons) and self.miniMapIcon) or ((not p.enableTurnins) and data.Type == "complete")) then
        return true
      end
      return false
    end
    return origHidden(self)
  end
  private.ShouldBeHidden = hidden

  -- icon frames Questie already made
  local i = 1
  while _G["QuestieFrame" .. i] do
    local f = _G["QuestieFrame" .. i]
    if f.UpdateTexture == origUpdate then f.UpdateTexture = update end
    if f.ShouldBeHidden == origHidden then f.ShouldBeHidden = hidden end
    if f.data then pcall(decorate, f) end
    i = i + 1
  end

  -- Questie's tracker: the icon before the quest name
  local okT, TrackerData = pcall(QuestieLoader.ImportModule, QuestieLoader, "TrackerData")
  if okT and TrackerData and TrackerData.GetColoredQuestName then
    local origName = TrackerData.GetColoredQuestName
    TrackerData.GetColoredQuestName = function(quest, ...)
      local name = origName(quest, ...)
      local kind = quest and kindOf(quest.Id)
      if kind and type(name) == "string" then name = (kind == "attune" and portalTag() or kind == "bag" and BAG_TAG or KEY_TAG) .. name end
      return name
    end
  end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
  pcall(hookQuestie)
end)
