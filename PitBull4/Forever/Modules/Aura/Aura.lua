
local PitBull4 = _G.PitBull4
local L = PitBull4.L

local PitBull4_Aura = PitBull4:NewModule("Aura")

PitBull4_Aura:SetModuleType("custom")
PitBull4_Aura:SetName(L["Aura"])
PitBull4_Aura:SetDescription(L["Shows buffs and debuffs for PitBull4 frames."])

PitBull4_Aura.OnProfileChanged_funcs = {}

local timerFrame = CreateFrame("Frame")
timerFrame:Hide()

local timer = 0
local provider_update_timer
timerFrame:SetScript("OnUpdate",function(self, elapsed)
	timer = timer + elapsed
	if timer < 0.2 then return end
	timer = 0

	if not PitBull4_Aura.Lorenzo121ShouldRunLegacyAuraTicker or PitBull4_Aura:Lorenzo121ShouldRunLegacyAuraTicker() then
		PitBull4_Aura:UpdateWeaponEnchants()
	end
	PitBull4_Aura:UpdateFilters()
end)


function PitBull4_Aura:OnEnable()
	self:RegisterEvent("PLAYER_REGEN_DISABLED")
	self:RegisterEvent("PLAYER_REGEN_ENABLED", "UpdateAll")
	self:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", "Lorenzo121WeaponEquipmentChanged")
	self:RegisterEvent("PLAYER_ENTERING_WORLD")
	self:RegisterEvent("UNIT_AURA")
	-- Patch 031: Blizzard's 12.1 AuraContainer tracks a unit token, not the
	-- identity behind a dynamic token. "target" therefore remains "target" when
	-- the player changes targets, and the native container needs an explicit
	-- re-parse to avoid displaying the previous unit's auras.
	self:RegisterEvent("PLAYER_TARGET_CHANGED", "Lorenzo121DynamicAuraUnitChanged")
	self:RegisterEvent("PLAYER_FOCUS_CHANGED", "Lorenzo121DynamicAuraUnitChanged")
	self:RegisterEvent("UNIT_FACTION", "Lorenzo121DynamicAuraUnitChanged")
	self:RegisterEvent("UNIT_TARGET", "Lorenzo121DynamicAuraUnitChanged")
	self:RegisterEvent("UPDATE_MOUSEOVER_UNIT", "Lorenzo121DynamicAuraUnitChanged")
	-- Patch 042: a newly visible nameplate may refer to a different enemy
	-- while its literal unit token is unchanged. Request a native refresh.
	self:RegisterEvent("NAME_PLATE_UNIT_ADDED", "Lorenzo121DynamicAuraUnitChanged")
	-- Roster/zone transitions can reuse party/raid unit tokens. Refresh
	-- their managed containers without inspecting protected aura payloads.
	self:RegisterEvent("GROUP_ROSTER_UPDATE", "Lorenzo121RosterAuraUnitsChanged")
	self:RegisterEvent("ZONE_CHANGED_NEW_AREA", "Lorenzo121RosterAuraUnitsChanged")
	if self.Lorenzo121IsClient and self:Lorenzo121IsClient() then
		self:RegisterEvent("AURA_DATA_PROVIDER_SWITCH")
	end
	timerFrame:Show()

	-- Rescan spells that can change what we can dispel and purge.
	self:RegisterEvent("PLAYER_TALENT_UPDATE")
	self:RegisterEvent("SPELLS_CHANGED", "PLAYER_TALENT_UPDATE")
	self:PLAYER_TALENT_UPDATE()
end

function PitBull4_Aura:OnDisable()
	timerFrame:Hide()
	if provider_update_timer then
		self:CancelTimer(provider_update_timer)
		provider_update_timer = nil
	end
end

function PitBull4_Aura:AURA_DATA_PROVIDER_SWITCH()
	if provider_update_timer then return end
	provider_update_timer = self:ScheduleTimer(function()
		provider_update_timer = nil
		self:UpdateAll()
	end, 0)
end

function PitBull4_Aura:OnProfileChanged()
	for _, func in next, self.OnProfileChanged_funcs do
		func(self)
	end
end


function PitBull4_Aura:PLAYER_REGEN_DISABLED()
	-- Forever AuraContainers own combat aura updates. Do not reconfigure them
	-- merely because combat started.
end

function PitBull4_Aura:PLAYER_ENTERING_WORLD()
	-- Midnight can populate some long player buffs, especially item/consumable
	-- buffs, a little after the initial frame build on /reload.  A few delayed
	-- rescans make existing flask/phial timers appear without requiring the buff
	-- to be reapplied.
	self:UpdateAll()
	-- Also reparse existing roster containers after an instance transfer.
	-- UpdateAll alone does not force an AuraContainer with the same unit token
	-- to re-query its current aura set. All refreshes stay in the native API.
	self:Lorenzo121RosterAuraUnitsChanged()
	if self.ScheduleTimer then
		self:ScheduleTimer("UpdateAll", 0.25)
		self:ScheduleTimer("UpdateAll", 1.0)
		self:ScheduleTimer("UpdateAll", 3.0)
		self:ScheduleTimer("Lorenzo121RosterAuraUnitsChanged", 0.25)
		self:ScheduleTimer("Lorenzo121RosterAuraUnitsChanged", 1.0)
	end
end

-- Patch 031: refresh managed containers when a dynamic unit token keeps the
-- same literal token but points at a different underlying unit. The native
-- renderer owns the actual refresh operation and never exposes aura data here.
-- v59: A target can disappear and return during combat before Blizzard's
-- managed AuraContainer has finished processing the unit transition. Retry
-- the existing, combat-safe refresh (UpdateAllAuras) after the transition;
-- never rebuild containers or change protected attributes in combat.
function PitBull4_Aura:Lorenzo59RetryTargetTargetAuras()
	if self.Lorenzo121RefreshDynamicNativeUnit then
		self:Lorenzo121RefreshDynamicNativeUnit("targettarget")
	end
end

local function schedule_targettarget_aura_retries(module)
	if module.ScheduleTimer and _G.InCombatLockdown and _G.InCombatLockdown() then
		module:ScheduleTimer("Lorenzo59RetryTargetTargetAuras", 0.12)
		module:ScheduleTimer("Lorenzo59RetryTargetTargetAuras", 0.4)
	end
end

function PitBull4_Aura:Lorenzo121DynamicAuraUnitChanged(event, unit)
	if not self.Lorenzo121RefreshDynamicNativeUnit then
		return
	end
	if event == "PLAYER_TARGET_CHANGED" then
		self:Lorenzo121RefreshDynamicNativeUnit("target")
		self:Lorenzo121RefreshDynamicNativeUnit("targettarget")
		schedule_targettarget_aura_retries(self)
	elseif event == "PLAYER_FOCUS_CHANGED" then
		self:Lorenzo121RefreshDynamicNativeUnit("focus")
		self:Lorenzo121RefreshDynamicNativeUnit("focustarget")
	elseif event == "UPDATE_MOUSEOVER_UNIT" then
		self:Lorenzo121RefreshDynamicNativeUnit("mouseover")
	elseif event == "UNIT_TARGET" and type(unit) == "string" then
		self:Lorenzo121RefreshDynamicNativeUnit(unit .. "target")
		-- A newly acquired target can change targettarget without a separate
		-- PLAYER_TARGET_CHANGED event (notably after clearing target in combat).
		if unit == "target" then
			self:Lorenzo121RefreshDynamicNativeUnit("targettarget")
			schedule_targettarget_aura_retries(self)
		end
	elseif (event == "NAME_PLATE_UNIT_ADDED" or event == "UNIT_FACTION") and type(unit) == "string" then
		self:Lorenzo121RefreshDynamicNativeUnit(unit)
	end
end

-- Refresh only existing native roster containers. Never rebuild or change
-- ownership filters while in combat; Blizzard owns protected aura state.
function PitBull4_Aura:Lorenzo121RosterAuraUnitsChanged()
	-- Native groups may need to switch between split and combined ownership
	-- when a roster unit becomes unreachable. Rebuild only out of combat.
	if not (_G.InCombatLockdown and _G.InCombatLockdown()) then
		self:UpdateAll()
	end
	if self.Lorenzo121RefreshRosterNativeUnits then
		self:Lorenzo121RefreshRosterNativeUnits()
	end
end

function PitBull4_Aura:UNIT_AURA(_, unit, update_info)
	-- 12.1 native containers own UNIT_AURA registration and process protected
	-- update payloads inside Blizzard's secure implementation. Avoid duplicate
	-- legacy frame scans while the native path is healthy.
	if self.Lorenzo121NativeHandlesUnitAura and self:Lorenzo121NativeHandlesUnitAura(unit) then
		return
	end

	-- Patch 105: raid UNIT_AURA storms can be very expensive with many visible
	-- group frames. When raid performance mode is active, coalesce repeated aura
	-- updates for non-player raid roster units by a tiny interval. Player/party/target
	-- frames and debuffs remain responsive; this only reduces duplicate raid spam.
	if self.LorenzoPatch105ShouldThrottleRaidUnitAura and self:LorenzoPatch105ShouldThrottleRaidUnitAura(unit) then
		return
	end
	for frame in PitBull4:IterateFrames() do
		local same_unit
		if self.Lorenzo121UnitsMatch then
			same_unit = self:Lorenzo121UnitsMatch(frame.unit, unit)
		else
			same_unit = frame.unit == unit
		end
		if same_unit then
			if self:GetLayoutDB(frame).enabled then
				self:UpdateFrame(frame)
			else
				self:ClearFrame(frame)
			end
		end
	end
end

function PitBull4_Aura:ClearFrame(frame)
	self:ClearAuras(frame)
	if frame.aura_highlight then
		frame.aura_highlight = frame.aura_highlight:Delete()
	end
end
PitBull4_Aura.OnHide = PitBull4_Aura.ClearFrame

function PitBull4_Aura:UpdateFrame(frame)
	self:UpdateSkin(frame)
	self:UpdateAuras(frame)
	self:LayoutAuras(frame)
end

function PitBull4_Aura:UpdateAll()
	for frame in PitBull4:IterateFrames() do
		self:Update(frame)
	end
end

function PitBull4_Aura:LibSharedMedia_Registered(event, mediatype, key)
	if mediatype == "font" then
		self:UpdateAll()
	end
end


-- Override only the cooldown swipe, never the icon or countdown text.
-- Masque may reapply its own color; use its existing recursion guard when present.
function PitBull4_Aura:ApplySwipeOpacity(cooldown, db)
	if not cooldown or not cooldown.SetSwipeColor then return end
	local opacity = tonumber(db.cooldown_swipe_opacity) or -1
	local color = cooldown._MSQ_Color
	if opacity < 0 then
		if not cooldown.PB4CustomSwipe then return end
		opacity = type(color) == "table" and (color[4] or 1) or 0.8
		cooldown.PB4CustomSwipe = nil
	else
		cooldown.PB4CustomSwipe = true
		opacity = math.max(0, math.min(1, opacity))
	end
	local r, g, b = 0, 0, 0
	if type(color) == "table" then
		r, g, b = color[1] or 1, color[2] or 1, color[3] or 1
	end
	local guard = cooldown._Swipe_Hook
	if color then cooldown._Swipe_Hook = true end
	cooldown:SetSwipeColor(r, g, b, opacity)
	if color then cooldown._Swipe_Hook = guard end
end


-- Consumable categories: classify public aura records only. Never cache or
-- infer the identity of a protected aura from a recycled button.
local function consumable_public(value)
    return not (_G.issecretvalue and _G.issecretvalue(value))
end

local food_names = {
    ["well fed"] = true, ["food"] = true, ["drink"] = true,
    ["food & drink"] = true, ["food and drink"] = true,
    ["grilled squid"] = true, ["smoked desert dumplings"] = true,
    ["nightfin soup"] = true, ["runn tum tuber surprise"] = true,
    ["blessed sunfruit"] = true, ["blessed sunfruit juice"] = true,
    ["rumsey rum black label"] = true, ["gordok green grog"] = true,
    ["kreeg's stout beatdown"] = true,
}
local consumable_names = {
    ["winterfall firewater"] = true, ["ground scorpok assay"] = true,
    ["cerebral cortex compound"] = true, ["gizzard gum"] = true,
    ["lung juice cocktail"] = true, ["spirit of zanza"] = true,
    ["sheen of zanza"] = true, ["swiftness of zanza"] = true,
    ["crystal ward"] = true, ["crystal spire"] = true,
    ["bogling root"] = true, ["arcane elixir"] = true,
}
-- Common Classic aura spell IDs (not item IDs). More can be added per layout.
local food_ids = { [19708]=true, [25694]=true, [18191]=true, [18192]=true,
    [18193]=true, [22730]=true, [24799]=true, [24800]=true,
    [5004]=true, [5005]=true, [5006]=true, [5007]=true, [10256]=true,
    [1225780]=true, [1225782]=true }
local consumable_ids = { [17626]=true, [17627]=true, [17628]=true, [17629]=true,
    [17538]=true, [17539]=true, [17540]=true, [11390]=true, [11334]=true,
    [11348]=true, [11406]=true, [11405]=true, [11349]=true, [11371]=true,
    [7844]=true, [3160]=true, [23768]=true, [24382]=true, [24383]=true,
    [24380]=true, [16321]=true, [16322]=true, [16323]=true, [16325]=true }

local function has_extra_id(text, id)
    if type(text) ~= "string" or not id then return false end
    for token in text:gmatch("%d+") do
        if tonumber(token) == id then return true end
    end
    return false
end

function PitBull4_Aura:ClassifyConsumableBorder(aura, db)
    if not consumable_public(aura) or type(aura) ~= "table" then return nil end
    local id, name = aura.spellId, aura.name
    if not consumable_public(id) or not consumable_public(name) then return nil end
    if id == nil then id = aura.spellID end
    if not consumable_public(id) then return nil end
    if type(id) ~= "number" then id = nil end
    local settings = db and db.consumable_borders
    if not settings then return nil end
    if has_extra_id(settings.food.spell_ids, id) then return "food" end
    if has_extra_id(settings.consumable.spell_ids, id) then return "consumable" end
    if type(name) == "string" then name = name:lower() else name = "" end
    if food_ids[id] or food_names[name] or name:match("^well fed[%s%p]") then return "food" end
    if consumable_ids[id] or consumable_names[name] or name:match("%f[%a]elixir%f[%A]")
        or name:match("%f[%a]flask%f[%A]") or name:match("%f[%a]potion%f[%A]")
        or name:match("^juju ") then return "consumable" end
    return nil
end

-- Map only public, currently active buffs to their original icon texture.
-- If the same icon belongs to two different categories, do not recolor it.
function PitBull4_Aura:GetConsumableBorderIconMap(unit, db)
    local result = {}
    local api = _G.C_UnitAuras and _G.C_UnitAuras.GetUnitAuras
    if not api then return result end
    local ok, auras = pcall(api, unit, "HELPFUL")
    if not ok or not consumable_public(auras) or type(auras) ~= "table" then return result end
    for _, aura in pairs(auras) do
        if not consumable_public(aura) or type(aura) ~= "table" then return {} end
        local icon, id, name = aura.icon, aura.spellId, aura.name
        if not consumable_public(icon) or not consumable_public(id) or not consumable_public(name) then return {} end
        if id == nil and not consumable_public(aura.spellID) then return {} end
        if type(icon) == "number" or type(icon) == "string" then
            local category = self:ClassifyConsumableBorder(aura, db) or false
            if result[icon] == nil then result[icon] = category
            elseif result[icon] ~= category then result[icon] = false end
        end
    end
    return result
end

-- Convenient way to find exact IDs for custom consumables without inspecting
-- protected values or changing any Blizzard CVars.
_G.SLASH_PB4CONSUMABLES1 = "/pb4consumables"
_G.SlashCmdList.PB4CONSUMABLES = function()
    local api = _G.C_UnitAuras and _G.C_UnitAuras.GetUnitAuras
    if not api then return end
    local ok, auras = pcall(api, "player", "HELPFUL")
    if not ok or not consumable_public(auras) or type(auras) ~= "table" then
        print("PitBull4: buffs are not readable right now."); return
    end
    print("PitBull4: readable active buff spell IDs")
    for _, aura in pairs(auras) do
        if consumable_public(aura) and type(aura) == "table" then
            local id, name = aura.spellId, aura.name
            if consumable_public(id) and id == nil then id = aura.spellID end
            if consumable_public(id) and consumable_public(name) and type(id) == "number" and type(name) == "string" then
                print(id .. " - " .. name)
            end
        end
    end
end
