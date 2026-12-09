
local PitBull4 = _G.PitBull4
local L = PitBull4.L

local EXAMPLE_VALUE = 60

local PitBull4_ThreatBar = PitBull4:NewModule("ThreatBar")

PitBull4_ThreatBar:SetModuleType("secret_bar")
PitBull4_ThreatBar.value_max = 100
PitBull4_ThreatBar:SetName(L["Threat bar"])
PitBull4_ThreatBar:SetDescription(L["Show a threat bar."])
PitBull4_ThreatBar:SetDefaults({
	size = 1,
	position = 5,
	show_solo = false,
	gradient = false,
	gradient_background = false,
	gradient_fill_color = {0, 0, 0},
	gradient_low = {0, 1, 0},
	gradient_mid = {1, 1, 0},
	gradient_high = {1, 0, 0},
})

function PitBull4_ThreatBar:OnEnable()
	self:RegisterEvent("PLAYER_TARGET_CHANGED", "UpdateAll")
	self:RegisterEvent("UNIT_THREAT_LIST_UPDATE", "UpdateAll")
	self:RegisterEvent("UNIT_THREAT_SITUATION_UPDATE", "UpdateAll")
	self:RegisterEvent("GROUP_ROSTER_UPDATE")
	self:RegisterEvent("UNIT_PET")

	self:GROUP_ROSTER_UPDATE()
end

local player_in_group = false

local ACCEPTABLE_CLASSIFICATIONS = {
	player = true,
	pet = true,
	party = true,
	raid = true,
	partypet = true,
	raidpet = true,
}

local function check_classification(frame)
	local classification = frame.is_singleton and frame.unit or (frame.header and frame.header.unit_group)
	return ACCEPTABLE_CLASSIFICATIONS[classification]
end

function PitBull4_ThreatBar:GROUP_ROSTER_UPDATE()
	player_in_group = UnitExists("pet") or IsInGroup()

	self:UpdateAll()
end

function PitBull4_ThreatBar:UNIT_PET(_, unit)
	if unit == "player" then
		self:GROUP_ROSTER_UPDATE()
	end
end

function PitBull4_ThreatBar:GetValue(frame)
	if not check_classification(frame) then
		return nil
	end

	if self:GetLayoutDB(frame).show_solo or player_in_group then
		local _, _, scaled_percent = UnitDetailedThreatSituation(frame.unit, "target")
		if issecretvalue(scaled_percent) or scaled_percent ~= nil then
			return scaled_percent
		end
	end
	if frame.force_show then
		return self:GetExampleValue(frame)
	end
end
function PitBull4_ThreatBar:GetExampleValue(frame)
	if frame and not check_classification(frame) then
		return nil
	end
	return EXAMPLE_VALUE
end

local function public_gradient(db, value)
    local t = math.max(0, math.min(100, value)) / 50
    local a, b = db.gradient_low, db.gradient_mid
    if t > 1 then a, b, t = db.gradient_mid, db.gradient_high, t - 1 end
    return a[1] + (b[1]-a[1])*t, a[2] + (b[2]-a[2])*t, a[3] + (b[3]-a[3])*t
end

-- Cache a native color curve by layout/color settings. Protected values are
-- forwarded untouched to the native evaluator, never compared or calculated in Lua.
local curves = setmetatable({}, {__mode = "k"})
local function native_gradient(db, value)
    local signature = table.concat(db.gradient_low, ",") .. ";" .. table.concat(db.gradient_mid, ",") .. ";" .. table.concat(db.gradient_high, ",")
    local entry = curves[db]
    if not entry or entry.signature ~= signature then
        local curve = C_CurveUtil.CreateColorCurve()
        curve:SetType(Enum.LuaCurveType.Linear)
        curve:AddPoint(0, CreateColor(unpack(db.gradient_low)))
        curve:AddPoint(50, CreateColor(unpack(db.gradient_mid)))
        curve:AddPoint(100, CreateColor(unpack(db.gradient_high)))
        entry = {signature = signature, curve = curve}
        curves[db] = entry
    end
    return entry.curve:Evaluate(value):GetRGB()
end

local function gradient_color(db, value)
    if issecretvalue(value) then
        if C_CurveUtil and C_CurveUtil.CreateColorCurve then
            local ok, r, g, b = pcall(native_gradient, db, value)
            if ok and (issecretvalue(r) or type(r) == "number") then return r, g, b end
        end
        return nil
    end
    if type(value) == "number" then return public_gradient(db, value) end
end

function PitBull4_ThreatBar:GetColor(frame, value)
    local db = self:GetLayoutDB(frame)
    if db.gradient then
        if not issecretvalue(value) and value == nil then value = self:GetValue(frame) end
        local r, g, b = gradient_color(db, value)
        if issecretvalue(r) or r ~= nil then return r, g, b end
    end
    if frame.unit and UnitExists(frame.unit) then
        local _, status = UnitDetailedThreatSituation(frame.unit, "target")
        if issecretvalue(status) then
            -- Native status-color lookup may also reject secrets on some builds.
            if db.gradient or db.gradient_background then
                local ok, r, g, b = pcall(GetThreatStatusColor, status)
                if ok and (issecretvalue(r) or type(r) == "number") then return r, g, b end
            end
        elseif status ~= nil then
            return GetThreatStatusColor(status)
        end
    end
    return GetThreatStatusColor(0)
end
function PitBull4_ThreatBar:GetExampleColor(frame)
    local db = self:GetLayoutDB(frame)
    if db.gradient then return public_gradient(db, EXAMPLE_VALUE) end
    return GetThreatStatusColor(0)
end

PitBull4_ThreatBar:SetLayoutOptionsFunction(function(self)
	local function color_option(key, name)
		return {
			type = "color", name = name,
			disabled = function() return not PitBull4.Options.GetLayoutDB(self).gradient end,
			get = function() return unpack(PitBull4.Options.GetLayoutDB(self)[key]) end,
			set = function(info, r, g, b)
				PitBull4.Options.GetLayoutDB(self)[key] = {r, g, b}
				PitBull4.Options.UpdateFrames()
			end,
		}
	end
	return "gradient", {
		name = "Gradient threat color",
		desc = "Color by threat percentage using native curves when supported; otherwise use threat status colors. Takes priority over fixed custom colors.",
		type = "toggle",
		get = function() return PitBull4.Options.GetLayoutDB(self).gradient end,
		set = function(info, value)
			PitBull4.Options.GetLayoutDB(self).gradient = value
			PitBull4.Options.UpdateFrames()
		end,
	}, "gradient_low", color_option("gradient_low", "Low threat (0%)"),
	"gradient_mid", color_option("gradient_mid", "Medium threat (50%)"),
	"gradient_high", color_option("gradient_high", "High threat (100%)"),
	"gradient_background", {
        name = "Custom fill / colored background",
        desc = "Use a custom fill color and move the threat color to the empty portion only.",
        type = "toggle",
        get = function() return PitBull4.Options.GetLayoutDB(self).gradient_background end,
        set = function(_, v) PitBull4.Options.GetLayoutDB(self).gradient_background = v; PitBull4.Options.UpdateFrames() end,
    }, "gradient_fill_color", {
        name = "Threat fill color", type = "color",
        hidden = function() return not PitBull4.Options.GetLayoutDB(self).gradient_background end,
        get = function() return unpack(PitBull4.Options.GetLayoutDB(self).gradient_fill_color) end,
        set = function(_, r, g, b) PitBull4.Options.GetLayoutDB(self).gradient_fill_color = {r, g, b}; PitBull4.Options.UpdateFrames() end,
    }, "gradient_fill_alpha", {
        name = "Threat fill opacity", type = "range", min = 0, max = 1, step = 0.01, bigStep = 0.05, isPercent = true,
        hidden = function() return not PitBull4.Options.GetLayoutDB(self).gradient_background end,
        get = function() return PitBull4.Options.GetLayoutDB(self).alpha or 1 end,
        set = function(_, v) PitBull4.Options.GetLayoutDB(self).alpha = v; PitBull4.Options.UpdateFrames() end,
    }, "show_solo", {
		name = L["Show when solo"],
		desc = L["Show the threat bar even if you not in a group."],
		type = "toggle",
		get = function(info)
			return PitBull4.Options.GetLayoutDB(self).show_solo
		end,
		set = function(info, value)
			PitBull4.Options.GetLayoutDB(self).show_solo = value
			PitBull4.Options.UpdateFrames()
		end,
	}
end)
