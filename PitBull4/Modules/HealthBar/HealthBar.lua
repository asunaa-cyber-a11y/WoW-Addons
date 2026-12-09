local PitBull4 = _G.PitBull4
local L = PitBull4.L

local EXAMPLE_VALUE = 0.8

local unpack = _G.unpack

local PitBull4_HealthBar = PitBull4:NewModule("HealthBar")

PitBull4_HealthBar:SetModuleType("bar")
PitBull4_HealthBar:SetName(L["Health bar"])
PitBull4_HealthBar:SetDescription(L["Show a bar indicating the unit's health."])
PitBull4_HealthBar.allow_animations = true
PitBull4_HealthBar:SetDefaults({
	position = 1,
	gradient_background = false,
	match_fill_background = true,
	gradient_fill_color = {0, 0, 0},
	color_by_class = true,
	hostility_color = true,
	hostility_color_npcs = true,
}, {
	colors = {
		dead = { 0.6, 0.6, 0.6 },
		disconnected = { 0.7, 0.7, 0.7 },
		tapped = { 0.5, 0.5, 0.5 },
		max_health = { 0, 1, 0 },
		half_health = { 1, 1, 0 },
		min_health = { 1, 0, 0 },
	}
})

local timerFrame = CreateFrame("Frame")
timerFrame:Hide()

local guids_to_update = {}
local player_guid

function PitBull4_HealthBar:OnEnable()
	player_guid = UnitGUID("player")

	timerFrame:Show()

	self:RegisterEvent("UNIT_HEALTH")
	self:RegisterEvent("UNIT_MAXHEALTH", "UNIT_HEALTH")
	self:RegisterEvent("UNIT_CONNECTION", "UNIT_HEALTH")
	self:RegisterEvent("PLAYER_ALIVE")

	self:UpdateAll()
end

function PitBull4_HealthBar:OnDisable()
	timerFrame:Hide()
end

timerFrame:SetScript("OnUpdate", function()
	for guid in pairs(guids_to_update) do
		for frame in PitBull4:IterateFramesForGUID(guid) do
			PitBull4_HealthBar:Update(frame)
		end
	end
	wipe(guids_to_update)
end)

function PitBull4_HealthBar:GetValue(frame)
	local unit = frame.unit
	local max = UnitHealthMax(unit)
	if max == 0 then
		return 0
	end
	local hp = UnitHealth(unit)
	if hp == 1 and UnitIsGhost(unit) then
		return 0
	end
	return hp / max
end

function PitBull4_HealthBar:GetExampleValue(frame)
	return EXAMPLE_VALUE
end

function PitBull4_HealthBar:GetColor(frame, value)
	local unit = frame.unit

	if not unit or not UnitIsConnected(unit) then
		local color = self.db.profile.global.colors.disconnected
		return color[1], color[2], color[3], nil, true
	elseif UnitIsDeadOrGhost(unit) then
		local color = self.db.profile.global.colors.dead
		return color[1], color[2], color[3], nil, true
	elseif UnitIsTapDenied(unit) then
		local color = self.db.profile.global.colors.tapped
		return color[1], color[2], color[3], nil, true
	end

	return self:GetGradientBackgroundColor(frame, value)
end

function PitBull4_HealthBar:GetGradientBackgroundColor(frame, value)
	value = value or EXAMPLE_VALUE
	local high_r, high_g, high_b
	local low_r, low_g, low_b
	local colors = self.db.profile.global.colors
	local normalized_value
	if value < 0.5 then
		high_r, high_g, high_b = unpack(colors.half_health)
		low_r, low_g, low_b = unpack(colors.min_health)
		normalized_value = value * 2
	else
		high_r, high_g, high_b = unpack(colors.max_health)
		low_r, low_g, low_b = unpack(colors.half_health)
		normalized_value = value * 2 - 1
	end

	local inverse_value = 1 - normalized_value

	return
		low_r * inverse_value + high_r * normalized_value,
		low_g * inverse_value + high_g * normalized_value,
		low_b * inverse_value + high_b * normalized_value
end
function PitBull4_HealthBar:GetExampleColor(frame, value)
	return unpack(self.db.profile.global.colors.disconnected)
end

function PitBull4_HealthBar:UNIT_HEALTH(_, unit)
	local guid = unit and UnitGUID(unit)
	if guid then
		guids_to_update[guid] = true
	end
end

function PitBull4_HealthBar:PLAYER_ALIVE()
	guids_to_update[player_guid] = true
end

PitBull4_HealthBar:SetLayoutOptionsFunction(function(self)
	return 'match_fill_background', {
		name = "Match background to health color",
		desc = "Use a darker version of the normal health fill, like the power bar. Disable for a neutral dark background. An explicit Custom background or gradient-background mode takes precedence. Protected reaction colors may use a neutral fallback.",
		type = "toggle",
		get = function() return PitBull4.Options.GetLayoutDB(self).match_fill_background ~= false end,
		set = function(_, v)
			PitBull4.Options.GetLayoutDB(self).match_fill_background = v
			PitBull4.Options.UpdateFrames()
		end,
		hidden = function() return PitBull4.Options.GetLayoutDB(self).gradient_background end,
	}, 'gradient_background', {
		name = "Black health bar / gradient background",
		desc = "Use a fixed, customizable remaining-health color (black by default) and color only missing health using the configured Full, Half and Empty health colors. Overrides class, reaction and standard custom colors while enabled.",
		type = "toggle",
		get = function() return PitBull4.Options.GetLayoutDB(self).gradient_background end,
		set = function(info, value)
			PitBull4.Options.GetLayoutDB(self).gradient_background = value
			PitBull4.Options.UpdateFrames()
		end,
	}, 'gradient_fill_color', {
		name = "Health fill color",
		desc = "Color of the remaining health in gradient-background mode. Black by default.",
		type = "color",
		get = function() return unpack(PitBull4.Options.GetLayoutDB(self).gradient_fill_color or {0, 0, 0}) end,
		set = function(_, r, g, b)
			PitBull4.Options.GetLayoutDB(self).gradient_fill_color = {r, g, b}
			PitBull4.Options.UpdateFrames()
		end,
		hidden = function() return not PitBull4.Options.GetLayoutDB(self).gradient_background end,
	}, 'gradient_fill_alpha', {
		name = "Health fill opacity",
		desc = "Opacity of remaining health only. The gradient is restricted to the missing-health section, so it cannot show through the fill.",
		type = "range", min = 0, max = 1, step = 0.01, bigStep = 0.05, isPercent = true,
		get = function() return PitBull4.Options.GetLayoutDB(self).alpha or 1 end,
		set = function(_, v)
			PitBull4.Options.GetLayoutDB(self).alpha = v
			PitBull4.Options.UpdateFrames()
		end,
		hidden = function() return not PitBull4.Options.GetLayoutDB(self).gradient_background end,
	}
end)

PitBull4_HealthBar:SetColorOptionsFunction(function(self)
	local function get(info)
		return unpack(self.db.profile.global.colors[info[#info]])
	end
	local function set(info, r, g, b)
		local color = self.db.profile.global.colors[info[#info]]
		color[1], color[2], color[3] = r, g, b
	end
	return 'dead', {
		type = 'color',
		name = L["Dead"],
		get = get,
		set = set,
	},
	'disconnected', {
		type = 'color',
		name = L["Disconnected"],
		get = get,
		set = set,
	},
	'tapped', {
		type = 'color',
		name = L["Tapped"],
		get = get,
		set = set,
	},
	'max_health', {
		type = 'color',
		name = L["Full health"],
		get = get,
		set = set,
	},
	'half_health', {
		type = 'color',
		name = L["Half health"],
		get = get,
		set = set,
	},
	'min_health', {
		type = 'color',
		name = L["Empty health"],
		get = get,
		set = set,
	},
	function(info)
		local color = self.db.profile.global.colors.dead
		color[1], color[2], color[3] = 0.6, 0.6, 0.6

		color = self.db.profile.global.colors.disconnected
		color[1], color[2], color[3] = 0.7, 0.7, 0.7

		color = self.db.profile.global.colors.tapped
		color[1], color[2], color[3] = 0.5, 0.5, 0.5

		color = self.db.profile.global.colors.max_health
		color[1], color[2], color[3] = 0, 1, 0

		color = self.db.profile.global.colors.half_health
		color[1], color[2], color[3] = 1, 1, 0

		color = self.db.profile.global.colors.min_health
		color[1], color[2], color[3] = 1, 0, 0
	end
end)
