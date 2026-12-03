
local PitBull4 = _G.PitBull4
local L = PitBull4.L

-----------------------------------------------------------------------------
-- luacheck: no global

local PitBull4_HideBlizzard = PitBull4:NewModule("HideBlizzard")

PitBull4_HideBlizzard:SetModuleType("custom")
PitBull4_HideBlizzard:SetName(L["Hide Blizzard frames"])
PitBull4_HideBlizzard:SetDescription(L["Hide Blizzard frames that are no longer needed."])
PitBull4_HideBlizzard:SetDefaults({}, {
	player = true,
	runebar = true,
	party = false,
	raid = false,
	target = true,
	focus = true,
	castbar = true,
	aura = false,
	altpower = false,
	boss = false,
	arena = false,
})

-- Keep native events and methods intact. Only change parent outside combat.
local saved = setmetatable({}, { __mode = "k" })
local reload_needed = false
local hiddenParent = CreateFrame("Frame", nil, UIParent)
hiddenParent:Hide()
local groups = {
 player = { "PlayerFrame", "PetFrame", "PlayerFrameAlternateManaBar", "AlternatePowerBar" },
 runebar = { "RuneFrame", "WarlockPowerFrame", "MonkHarmonyBarFrame", "PaladinPowerBarFrame", "MageArcaneChargesFrame", "EssencePlayerFrame" },
 party = { "PartyFrame", "CompactPartyFrame", "PartyMemberFrame1", "PartyMemberFrame2", "PartyMemberFrame3", "PartyMemberFrame4", "PartyMemberFrame5", "CompactPartyFrameMember1", "CompactPartyFrameMember2", "CompactPartyFrameMember3", "CompactPartyFrameMember4", "CompactPartyFrameMember5" },
 raid = { "CompactRaidFrameManager", "CompactRaidFrameContainer" },
 target = { "TargetFrame", "ComboFrame", "TargetFrameToT" },
 focus = { "FocusFrame", "FocusFrameToT" },
 castbar = { "PlayerCastingBarFrame", "CastingBarFrame", "PetCastingBarFrame" },
 aura = { "BuffFrame", "TemporaryEnchantFrame", "DebuffFrame" },
 altpower = { "PlayerPowerBarAlt" },
 boss = { "BossTargetFrameContainer" },
 arena = { "ArenaEnemyFramesContainer", "ArenaEnemyPrepFramesContainer", "ArenaEnemyMatchFramesContainer", "ArenaPrepFrames", "ArenaEnemyFrames", "CompactArenaFrame" },
}
for i = 1, MAX_BOSS_FRAMES or 5 do
 groups.boss[#groups.boss + 1] = "Boss" .. i .. "TargetFrame"
end


local function usable(frame)
 return frame and frame.GetParent and frame.SetParent and not (frame.IsForbidden and frame:IsForbidden())
end
function PitBull4_HideBlizzard:UpdateFrames()
 if InCombatLockdown() then return end
 local wanted = {}
 if self:IsEnabled() then
  for key, names in pairs(groups) do
   if self.db.profile.global[key] then
    for _, name in ipairs(names) do
     local frame = _G[name]
     if usable(frame) then wanted[frame] = true end
    end
   end
  end
 end
 for frame, state in pairs(saved) do
  if not wanted[frame] and usable(frame) then
   if frame:GetParent() == hiddenParent then frame:SetParent(state.parent) end
   saved[frame] = nil
  end
 end
 for frame in pairs(wanted) do
  local parent = frame:GetParent()
  if not (issecretvalue and issecretvalue(parent)) and parent ~= hiddenParent then
   -- Preserve the most recent native parent for restoration.
   saved[frame] = { parent = parent }
   frame:SetParent(hiddenParent)
  end
 end
end
function PitBull4_HideBlizzard:OnEnable()
 for _, event in ipairs({"ADDON_LOADED", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED"}) do
  self:RegisterEvent(event, "UpdateFrames")
 end
 self:UpdateFrames()
 self.alphaTicker = C_Timer.NewTicker(0.5, function() self:UpdateFrames() end)
end
function PitBull4_HideBlizzard:OnDisable()
 if self.alphaTicker then self.alphaTicker:Cancel(); self.alphaTicker = nil end
 if InCombatLockdown() then
  local retry = CreateFrame("Frame")
  retry:RegisterEvent("PLAYER_REGEN_ENABLED")
  retry:SetScript("OnEvent", function(f) f:UnregisterAllEvents(); self:UpdateFrames() end)
 else
  self:UpdateFrames()
 end
end
function PitBull4_HideBlizzard:OnProfileChanged() self:UpdateFrames() end
function PitBull4_HideBlizzard:RefreshPartyFrames() self:UpdateFrames() end
function PitBull4_HideBlizzard:Lorenzo121StatusLine() return "12.1 hideBlizzard hidden-parent test" end

PitBull4_HideBlizzard:SetGlobalOptionsFunction(function(self)
	local function get(info)
		local id = info[#info]
		return self.db.profile.global[id]
	end
	local function set(info, value)
		local id = info[#info]
		self.db.profile.global[id] = value
		self:UpdateFrames()
	end
	local function hidden(info)
		return not self:IsEnabled()
	end

	return 'player', {
		type = 'toggle',
		name = L["Player"],
		desc = L["Hide the standard player frame."],
		get = get,
		set = set,
		hidden = hidden,
	}, 'runebar', {
		type = 'toggle',
		name = L["Class power bar"],
		desc = L["Hides the class resource bar attached to your player frame."],
		get = get,
		set = set,
		disabled = not ClassicExpansionAtLeast(LE_EXPANSION_CATACLYSM),
		hidden = hidden,
	}, 'party', {
		type = 'toggle',
		name = L["Party"],
		desc = L["Hide the standard party frames."],
		get = get, set = set, hidden = hidden,
	}, 'raid', {
		type = 'toggle',
		name = L["Raid"],
		desc = L["Hide the standard raid manager and raid frames and party frames (when set to use raid style in blizzard interface options)."],
		get = get,
		set = set,
		hidden = hidden,
	}, 'target', {
		type = 'toggle',
		name = L["Target"],
		desc = L["Hide the standard target frame."],
		get = get,
		set = set,
		hidden = hidden,
	}, 'focus', {
		type = 'toggle',
		name = L["Focus"],
		desc = L["Hide the standard focus frame."],
		get = get,
		set = set,
		hidden = hidden,
	}, 'castbar', {
		type = 'toggle',
		name = L["Cast bar"],
		desc = L["Hides the standard cast bar."],
		get = get,
		set = set,
		hidden = hidden,
	}, 'aura', {
		type = 'toggle',
		name = L["Buffs/debuffs"],
		desc = L["Hides the standard buff/debuff frame in the top-right corner of the screen."],
		get = get,
		set = set,
		hidden = hidden,
	}, 'altpower', {
		type = 'toggle',
		name = L["Alternate power"],
		desc = L["Hides the standard alternate power bar shown in some encounters and quests."],
		get = get,
		set = set,
		hidden = hidden,
	}, 'boss', {
		type = 'toggle',
		name = L["Boss"],
		desc = L["Hides the standard boss frames."],
		get = get,
		set = set,
		hidden = hidden,
	}, 'arena', {
		type = 'toggle',
		name = L["Arena"],
		desc = L["Hide the standard arena frames."],
		get = get,
		set = set,
		hidden = hidden,
	}, 'sep', {
		type = 'header',
		name = '',
		order = -2,
		hidden = function() return not self:IsEnabled() or not reload_needed end,
	}, 'reloadui', {
		type = 'execute',
		name = 'Reload UI',
		order = -1,
		func = function() C_UI.Reload() end,
		hidden = function() return not reload_needed end,
	}
end)
