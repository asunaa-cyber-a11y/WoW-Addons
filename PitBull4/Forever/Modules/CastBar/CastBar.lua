
local PitBull4 = _G.PitBull4
local L = PitBull4.L

local EXAMPLE_VALUE = 0.4
local EXAMPLE_ICON = 136222 -- Spell_Shadow_Teleport

local PitBull4_CastBar = PitBull4:NewModule("CastBar")

local new, del = PitBull4.new, PitBull4.del
local EvaluateColorValueFromBoolean = C_CurveUtil.EvaluateColorValueFromBoolean

local function EvaluateColorValuesFromBoolean(boolean, valueIfTrue, valueIfFalse)
	local r = EvaluateColorValueFromBoolean(boolean, valueIfTrue.r, valueIfFalse.r)
	local g = EvaluateColorValueFromBoolean(boolean, valueIfTrue.g, valueIfFalse.g)
	local b = EvaluateColorValueFromBoolean(boolean, valueIfTrue.b, valueIfFalse.b)
	return r, g, b
end

PitBull4_CastBar:SetModuleType("secret_bar")
PitBull4_CastBar:SetName(L["Cast bar"])
PitBull4_CastBar:SetDescription(L["Show a cast bar."])
PitBull4_CastBar:SetDefaults({
	gradient_background = false,
	gradient_fill_color = {0, 0, 0},
	size = 1,
	position = 10,
	show_icon = true,
	auto_hide = false,
	idle_background = false,
},{
	casting_interruptible_color = { 1, 0.7, 0 },
	casting_uninterruptible_color = { 1, 222/255, 144/255},
	casting_complete_color = { 0, 1, 0 },
	casting_failed_color = { 1, 0, 0 },
	channel_interruptible_color = { 0, 0, 1 },
	channel_uninterruptible_color = { 96/255, 180/255, 211/255 },
})

local school_defaults = {
 [1] = {199/255, 166/255, 107/255}, -- Physical
 [2] = {255/255, 252/255, 0/255}, -- Holy
 [4] = {255/255, 69/255, 0/255}, -- Fire
 [8] = {69/255, 209/255, 59/255}, -- Nature
 [16] = {0/255, 206/255, 209/255}, -- Frost
 [32] = {145/255, 69/255, 214/255}, -- Shadow
 [64] = {175/255, 226/255, 255/255}, -- Arcane
}
local spell_schools = {
 [1464] = 1,
 [1680] = 1,
 [19434] = 1,
 [56641] = 1,
 [2061] = 2,
 [2060] = 2,
 [585] = 2,
 [19750] = 2,
 [82326] = 2,
 [635] = 2,
 [2006] = 2,
 [7328] = 2,
 [64843] = 2,
 [2050] = 2,
 [133] = 4,
 [11366] = 4,
 [2948] = 4,
 [2120] = 4,
 [116858] = 4,
 [348] = 4,
 [29722] = 4,
 [1949] = 4,
 [5185] = 8,
 [8936] = 8,
 [774] = 8,
 [740] = 8,
 [20484] = 8,
 [339] = 8,
 [188196] = 8,
 [51505] = 4, -- Lava Burst (Fire)
 [8004] = 8,
 [77472] = 8,
 [1064] = 8,
 [2008] = 8,
 [197995] = 8,
 [116] = 16,
 [30455] = 16,
 [190356] = 16,
 [199786] = 16,
 [205021] = 16,
 [686] = 32,
 [172] = 32,
 [30108] = 32,
 [1120] = 32,
 [15407] = 32,
 [8092] = 32,
 [34914] = 32,
 [335467] = 32,
 [32379] = 32,
 [30451] = 64,
 [5143] = 64,
 [1449] = 64,
 [12051] = 64,
}
-- Additional Classic/Forever base spells. Rank variants are resolved by their
-- localized client spell name, not by guessing from icon art or spell text.
local classic_schools = {
 [1] = {2643, 2764, 3018, 75},
 [2] = {139, 2054, 596, 9484, 14914, 15237, 724, 879, 2812, 24275, 26573},
 [4] = {2136, 11113, 5676, 6353, 5740, 8050, 1535},
 [8] = {5176, 403, 421, 331, 332, 10622, 8042, 5570, 8946, 2782},
 [16] = {10, 122, 120, 8056},
 [32] = {589, 2944, 453, 605, 8129, 6789, 5782, 5484, 710, 1714, 980, 702, 704, 18223, 1490, 603, 18540, 689, 5138, 126, 1098, 17877},
 [64] = {2912, 8921, 1510, 118, 1459, 1008, 604, 3561, 3562, 3563, 3565, 3566, 3567, 10059, 11416, 11417, 11418, 11419, 11420},
}
for school, ids in pairs(classic_schools) do
 for _, id in ipairs(ids) do spell_schools[id] = school end
end

local function is_secret(value)
 return issecretvalue and issecretvalue(value)
end

local function public_spell_name(id)
 if is_secret(id) or type(id) ~= "number" then return nil end
 if not C_Spell or not C_Spell.GetSpellName then return nil end
 local ok, name = pcall(C_Spell.GetSpellName, id)
 if ok and not is_secret(name) and type(name) == "string" and name ~= "" then return name end
end

local school_names, last_school_name_build
local function build_school_names()
 last_school_name_build = GetTime()
 local names = {}
 for id, school in pairs(spell_schools) do
  local name = public_spell_name(id)
  if name then
   -- If two known spells share a name but have different schools, do not
   -- guess the school of an unmapped rank with that name.
   if names[name] == nil then names[name] = school
   elseif names[name] ~= school then names[name] = false end
  end
 end
 return names
end

local function get_school(id, cast_name)
 -- Never classify a restricted cast using its protected spell ID or name.
 if is_secret(id) or type(id) ~= "number" then return nil end
 if spell_schools[id] then return spell_schools[id] end
 local name = public_spell_name(id)
 if not name and not is_secret(cast_name) and type(cast_name) == "string" then
  name = cast_name
 end
 if not name then return nil end
 school_names = school_names or build_school_names()
 local school = school_names[name]
 if school == nil and GetTime() - last_school_name_build >= 5 then
  -- Some client spell records are not ready at login. Retry on a later cast.
  school_names = build_school_names()
  school = school_names[name]
 end
 return school or nil
end

local cast_data = {}

local timer_frame = CreateFrame("Frame")
timer_frame:Hide()
timer_frame:SetScript("OnUpdate", function(self)
	local current_time = GetTime()
	local cleared_units
	for unit_key, data in next, cast_data do
		if
			(data.stop_time and (data.stop_time - current_time + 1 <= 0)) or
			(not data.stop_time and not data.casting and not data.channeling)
		then
			cast_data[unit_key] = del(data)
			cleared_units = cleared_units or {}
			cleared_units[unit_key] = true
		end
	end

	for unit_key in next, cast_data do
		local frames = rawget(PitBull4.unit_id_to_frames, unit_key)
		if frames then
			for frame in pairs(frames) do
				if frame.unit == unit_key and frame:IsShown() then
					PitBull4_CastBar:Update(frame)
				end
			end
		end
	end

	-- If a cast has just expired and was removed above, update the matching
	-- frames once more with empty data.  Without this final update the StatusBar
	-- can visually stick at 0.0s with the old spell name/icon after Patch 13's
	-- per-unit cast cache change.
	if cleared_units then
		for unit_key in next, cleared_units do
			PitBull4_CastBar:UpdateForUnitID(unit_key)
		end
	end

	if not next(cast_data) then
		self:Hide()
	end
end)

local casting_interruptible_color = CreateColor()
local casting_uninterruptible_color = CreateColor()
local channel_interruptible_color = CreateColor()
local channel_uninterruptible_color = CreateColor()

local function update_colors()
	local db = PitBull4_CastBar.db.profile.global
	casting_interruptible_color:SetRGB(unpack(db.casting_interruptible_color))
	casting_uninterruptible_color:SetRGB(unpack(db.casting_uninterruptible_color))
	channel_interruptible_color:SetRGB(unpack(db.channel_interruptible_color))
	channel_uninterruptible_color:SetRGB(unpack(db.channel_uninterruptible_color))
end

function PitBull4_CastBar:OnEnable()
	update_colors()

	self:RegisterEvent("UNIT_SPELLCAST_START")
	self:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_START")
	self:RegisterEvent("UNIT_SPELLCAST_EMPOWER_START", "UNIT_SPELLCAST_START")

	self:RegisterEvent("UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_START")
	self:RegisterEvent("UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_START")
	self:RegisterEvent("UNIT_SPELLCAST_EMPOWER_UPDATE", "UNIT_SPELLCAST_START")

	self:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_START")
	self:RegisterEvent("UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_START")
	self:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP")
	self:RegisterEvent("UNIT_SPELLCAST_EMPOWER_STOP")

	self:RegisterEvent("UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_START")
	self:RegisterEvent("UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_CHANNEL_STOP")

	self:RegisterEvent("UNIT_SPELLCAST_INTERRUPTIBLE", "UpdateInfo")
	self:RegisterEvent("UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "UpdateInfo")

	self:RegisterEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
	self:RegisterEvent("PLAYER_TARGET_CHANGED")
	self:RegisterEvent("PLAYER_FOCUS_CHANGED")

	self:UpdateAll()
end

function PitBull4_CastBar:OnDisable()
	timer_frame:Hide()
	for unit, data in pairs(cast_data) do
		cast_data[unit] = del(data)
	end
end

function PitBull4_CastBar:UNIT_SPELLCAST_START(event, unit, _, spell_id, cast_id)
	self:UpdateInfo(event, unit, cast_id, nil, spell_id)
end

function PitBull4_CastBar:UNIT_SPELLCAST_CHANNEL_STOP(event, unit, _, _, interrupted_by, cast_id)
	self:UpdateInfo(event, unit, cast_id, interrupted_by)
end

function PitBull4_CastBar:UNIT_SPELLCAST_EMPOWER_STOP(event, unit, _, _, _, interrupted_by, cast_id)
	self:UpdateInfo(event, unit, cast_id, interrupted_by)
end

function PitBull4_CastBar:INSTANCE_ENCOUNTER_ENGAGE_UNIT(event)
	-- Retail/Midnight may define fewer valid boss unit IDs than the old hard-coded
	-- 1..8 sweep.  Calling UpdateForUnitID("boss6") while PitBull4 only knows
	-- boss1..MAX_BOSS_FRAMES trips the DEBUG guard in Main.lua.
	for i = 1, _G.MAX_BOSS_FRAMES or 5 do
		local unit = ("boss%d"):format(i)
		cast_data[unit] = cast_data[unit] and del(cast_data[unit]) or nil
		self:UpdateInfo(event, unit)
	end
end

function PitBull4_CastBar:PLAYER_TARGET_CHANGED()
	cast_data.target = cast_data.target and del(cast_data.target) or nil
	self:UpdateForUnitID("target")
end

function PitBull4_CastBar:PLAYER_FOCUS_CHANGED()
	cast_data.focus = cast_data.focus and del(cast_data.focus) or nil
	self:UpdateForUnitID("focus")
end



function PitBull4_CastBar:GetValue(frame)
	local unit = frame.unit
	if unit:match("%wtarget$") then
		return nil
	end

	local data = cast_data[unit]
	if not data then
		self:UpdateInfo(nil, unit)
		data = cast_data[unit]
	end

	local db = self:GetLayoutDB(frame)
	if not data then
		if frame.force_show then
			return self:GetExampleValue(frame)
		end
		if db.auto_hide then
			return nil
		end
		return 0, nil, nil
	end

	local icon
	if db.show_icon then
		icon = data.icon
	end

	if data.casting or data.channeling then
		if data.direction == Enum.StatusBarTimerDirection.RemainingTime then
			return data.duration:GetRemainingPercent(), nil, icon
		end
		return data.duration:GetElapsedPercent(), nil, icon
	elseif data.stop_value then
		return data.stop_value, nil, icon
	end

	if db.auto_hide then
		return nil
	end
	return 0, nil, icon
end
function PitBull4_CastBar:GetExampleValue(frame)
	local db = self:GetLayoutDB(frame)
	return EXAMPLE_VALUE, nil, db.show_icon and EXAMPLE_ICON or nil
end

function PitBull4_CastBar:GetSchoolColor(frame)
	local data = cast_data[frame.unit]
	local db = self:GetLayoutDB(frame)
	if not db.color_by_spell_school then return end
	if not data then
		if frame.force_show then
			return unpack((db.spell_school_colors and db.spell_school_colors[32]) or school_defaults[32])
		end
		return
	end
	if data.school and (data.casting or data.channeling) then
		local color = (db.spell_school_colors and db.spell_school_colors[data.school]) or school_defaults[data.school]
		if color then
			if db.school_interrupt_override ~= false then
				local fallback = data.channeling and channel_uninterruptible_color or casting_uninterruptible_color
				if is_secret(data.uninterruptible) then
					return EvaluateColorValuesFromBoolean(data.uninterruptible, fallback, CreateColor(unpack(color)))
				elseif data.uninterruptible then
					return fallback.r, fallback.g, fallback.b
				end
				return unpack(color)
			end
			return unpack(color)
		end
	end
end

function PitBull4_CastBar:GetColor(frame, value)
	local data = cast_data[frame.unit]
	if not data then
		if frame.force_show then
			return self:GetExampleColor(frame)
		end
		return 0, 0, 0, 0
	end


	if data.casting then
		return EvaluateColorValuesFromBoolean(data.uninterruptible, casting_uninterruptible_color, casting_interruptible_color)
	elseif data.channeling then
		return EvaluateColorValuesFromBoolean(data.uninterruptible, channel_uninterruptible_color, channel_interruptible_color)
	elseif data.stop_time then
		local alpha = data.stop_time - GetTime() + 1
		if alpha >= 1 then
			alpha = 1
		end
		if alpha <= 0 then
			return 0, 0, 0, 0
		else
			-- Decide which color to use
			local r, g, b
			if not data.was_channeling then -- Last cast was normal
				if data.failed then
					r, g, b = unpack(self.db.profile.global.casting_failed_color)
				else
					r, g, b = unpack(self.db.profile.global.casting_complete_color)
				end
			else -- Last cast channeled
				r, g, b = EvaluateColorValuesFromBoolean(data.uninterruptible, channel_uninterruptible_color, channel_interruptible_color)
			end
			return r, g, b, alpha
		end
	end
	return 0, 0, 0, 0
end

function PitBull4_CastBar:GetBackgroundColor(frame)
	local data = cast_data[frame.unit]
	if not data then
		if not frame.force_show and not self:GetLayoutDB(frame).idle_background then
			return nil, nil, nil, 0
		end
	elseif data.stop_time then
		local alpha = data.stop_time - GetTime() + 1
		return nil, nil, nil, Saturate(alpha)
	end
end

function PitBull4_CastBar:GetExampleColor(frame)
	return 0, 1, 0, 1
end


function PitBull4_CastBar:UpdateInfo(event, unit, event_cast_id, interrupted_by, event_spell_id)
	local spell, _, icon, _, _, _, _, uninterruptible, spell_id, cast_id = UnitCastingInfo(unit)
	local channeling = false
	local direction, duration = Enum.StatusBarTimerDirection.ElapsedTime
	if spell then
		duration = UnitCastingDuration(unit)
	else
		local is_empowered
		spell, _, icon, _, _, _, uninterruptible, spell_id, is_empowered, _, cast_id = UnitChannelInfo(unit)
		if is_empowered then
			channeling = true
			duration = UnitEmpoweredChannelDuration(unit)
		elseif spell then
			channeling = true
			duration = UnitChannelDuration(unit)
			direction = Enum.StatusBarTimerDirection.RemainingTime
		end
	end

	local id = cast_id or event_cast_id

	-- Midnight/12.x cast IDs are not a safe global key: different units can
	-- reuse the same cast ID, which made a player frame sometimes display a
	-- party member's cast.  Keep the current cast state per unit token instead.
	local data = cast_data[unit]
	if not spell and not id then
		if data then
			cast_data[unit] = del(data)
		end
		-- When this is an actual spellcast event, force one visible update so the
		-- old spell text/icon is cleared.  Do not do this for lazy nil-event refreshes
		-- from GetValue(), otherwise that can recurse through Update().
		if event then
			self:UpdateForUnitID(unit)
		end
		return
	end

	if not data then
		data = new()
		cast_data[unit] = data
	end

	if interrupted_by or event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED"  then
		data.failed = true
		data.interrupted_by = interrupted_by
	end
	if event == "UNIT_SPELLCAST_SUCCEEDED" then
	-- This is necessary because if the interrupt happens just as the cast finishes
	-- it can look to the client like it failed but the server sends the success
	-- message after.
		data.failed = false
	end

	-- casting
	if spell then
		data.school = get_school(spell_id, spell)
		-- Only use a public start-event ID if the cast query did not provide an
		-- ID and the event is for the same public cast-bar ID. Never use an
		-- event as a way to infer a protected spell's identity.
		if not data.school and not is_secret(spell_id) and spell_id == nil
			and not is_secret(cast_id) and not is_secret(event_cast_id)
			and cast_id ~= nil and cast_id == event_cast_id
			and (event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START" or event == "UNIT_SPELLCAST_EMPOWER_START") then
			data.school = get_school(event_spell_id, spell)
		end
		data.spell = spell
		local custom_icon
		if _G.CustomDruidIcons_GetTexture then
			local ok, replacement = pcall(_G.CustomDruidIcons_GetTexture, icon, spell_id)
			if ok and replacement then custom_icon = replacement end
		end
		data.icon = custom_icon or icon
		data.duration = duration
		data.direction = direction

		data.casting = not channeling
		data.channeling = channeling
		data.uninterruptible = uninterruptible
		data.was_channeling = channeling -- persistent state even after interrupted

		if data.stop_time then
			data.failed = nil
			data.interrupted_by = nil
		end
		data.cast_id = id

		data.stop_time = nil
		data.stop_value = nil

		timer_frame:Show()
		return
	end

	-- not casting
	if not data.spell then
		cast_data[unit] = del(data)
		if event then
			self:UpdateForUnitID(unit)
		end
		return
	end

	data.casting = false
	data.channeling = false
	if not data.stop_time then
		data.stop_time = GetTime()
		if data.direction == Enum.StatusBarTimerDirection.RemainingTime then
			data.stop_value = data.duration:GetRemainingPercent()
		else
			data.stop_value = data.duration:GetElapsedPercent()
		end
	end
end


PitBull4_CastBar:SetLayoutOptionsFunction(function(self)
	return "gradient_background", {
        name = "Custom fill / colored background",
        desc = "Move the normal cast or channel color to the empty portion of the bar. Use a custom color for the filled portion. Full opacity and Empty opacity remain independent.",
        type = "toggle",
        get = function() return PitBull4.Options.GetLayoutDB(self).gradient_background end,
        set = function(_, v)
            PitBull4.Options.GetLayoutDB(self).gradient_background = v
            PitBull4.Options.UpdateFrames()
        end,
    }, "gradient_fill_color", {
        name = "Cast fill color",
        desc = "Color of the filled portion in colored-background mode. Black by default.",
        type = "color",
        get = function() return unpack(PitBull4.Options.GetLayoutDB(self).gradient_fill_color or {0, 0, 0}) end,
        set = function(_, r, g, b)
            PitBull4.Options.GetLayoutDB(self).gradient_fill_color = {r, g, b}
            PitBull4.Options.UpdateFrames()
        end,
        hidden = function() return not PitBull4.Options.GetLayoutDB(self).gradient_background end,
    }, "gradient_fill_alpha", {
        name = "Cast fill opacity",
        desc = "Adjust the filled portion only; the colored empty portion does not show through it.",
        type = "range", min = 0, max = 1, step = 0.01, bigStep = 0.05, isPercent = true,
        get = function() return PitBull4.Options.GetLayoutDB(self).alpha or 1 end,
        set = function(_, v)
            PitBull4.Options.GetLayoutDB(self).alpha = v
            PitBull4.Options.UpdateFrames()
        end,
        hidden = function() return not PitBull4.Options.GetLayoutDB(self).gradient_background end,
    }, "auto_hide", {
		name = L["Auto-hide"],
		desc = L["Automatically hide the cast bar when not casting."],
		type = "toggle",
		get = function(info)
			return PitBull4.Options.GetLayoutDB(self).auto_hide
		end,
		set = function(info, value)
			PitBull4.Options.GetLayoutDB(self).auto_hide = value
			PitBull4.Options.UpdateFrames()
		end,
	}, "show_icon", {
		name = L["Show icon"],
		desc = L["Whether to show the icon that is being cast."],
		type = "toggle",
		get = function(info)
			return PitBull4.Options.GetLayoutDB(self).show_icon
		end,
		set = function(info, value)
			PitBull4.Options.GetLayoutDB(self).show_icon = value
			PitBull4.Options.RefreshFrameLayouts()
		end,
	}, "icon_on_left", {
		name = L["Icon position"],
		desc = L["What side of the bar to show the icon on."],
		type = "select",
		values = function(info)
			local db = PitBull4.Options.GetLayoutDB(self)
			local side = db.side
			local reverse = db.reverse

			if not reverse then
				if side == "center" then
					return {
						left = L["Left"],
						right = L["Right"],
					}
				else
					return {
						left = L["Bottom"],
						right = L["Top"],
					}
				end
			else
				if side == "center" then
					return {
						left = L["Right"],
						right = L["Left"],
					}
				else
					return {
						left = L["Top"],
						right = L["Bottom"],
					}
				end
			end
		end,
		get = function(info)
			return PitBull4.Options.GetLayoutDB(self).icon_on_left and "left" or "right"
		end,
		set = function(info, value)
			PitBull4.Options.GetLayoutDB(self).icon_on_left = (value == "left")
			PitBull4.Options.RefreshFrameLayouts()
		end,
		hidden = function(info)
			return not PitBull4.Options.GetLayoutDB(self).show_icon
		end
	}, "idle_background", {
		name = L["Idle background"],
		desc = L["Show background on the cast bar when nothing is being cast."],
		type = "toggle",
		get = function(info)
			local db = PitBull4.Options.GetLayoutDB(self)
			return db.idle_background and not db.auto_hide
		end,
		set = function(info, value)
			PitBull4.Options.GetLayoutDB(self).idle_background = value
			PitBull4.Options.RefreshFrameLayouts()
		end,
		disabled = function(info)
			return PitBull4.Options.GetLayoutDB(self).auto_hide
		end,
	}
end)

PitBull4_CastBar:SetColorOptionsFunction(function(self)
	return "casting", {
		type = "group",
		name = L["Casting"],
		inline = true,
		args = {
			casting_interruptible_color = {
				type = "color",
				name = L["Interruptible"],
				desc = L["Sets which color to use on casting bar of casts that are interruptible."],
				get = function(info)
					return unpack(self.db.profile.global.casting_interruptible_color)
				end,
				set = function(info, r, g, b)
					self.db.profile.global.casting_interruptible_color = { r, g, b }
					casting_interruptible_color:SetRGB(r, g, b)
					self:UpdateAll()
				end,
				order = 1,
			},
			casting_uninterruptible_color = {
				type = "color",
				name = L["Uninterruptible"],
				desc = L["Sets which color to use on casting bar of casts that are not interruptible."],
				get = function(info)
					return unpack(self.db.profile.global.casting_uninterruptible_color)
				end,
				set = function(info, r, g, b)
					self.db.profile.global.casting_uninterruptible_color = { r, g, b }
					casting_uninterruptible_color:SetRGB(r, g, b)
					self:UpdateAll()
				end,
				order = 2,
			},
			casting_complete_color = {
				type = "color",
				name = L["Complete"],
				desc = L["Sets which color to use on casting bar of casts that completed."],
				get = function(info)
					return unpack(self.db.profile.global.casting_complete_color)
				end,
				set = function(info, r, g, b)
					self.db.profile.global.casting_complete_color = { r, g, b }
					self:UpdateAll()
				end,
				order = 3,
			},
			casting_failed_color = {
				type = "color",
				name = L["Failed"],
				desc = L["Sets which color to use on casting bar of casts that failed."],
				get = function(info)
					return unpack(self.db.profile.global.casting_failed_color)
				end,
				set = function(info, r, g, b)
					self.db.profile.global.casting_failed_color = { r, g, b }
					self:UpdateAll()
				end,
				order = 4,
			},
		},
	}, "channeling", {
		type = "group",
		name = L["Channeling"],
		inline = true,
		args = {
			channel_interruptible_color = {
				type = "color",
				name = L["Interruptible"],
				desc = L["Sets which color to use on casting bar of channeled casts that are interruptible."],
				get = function(info)
					return unpack(self.db.profile.global.channel_interruptible_color)
				end,
				set = function(info, r, g, b)
					self.db.profile.global.channel_interruptible_color = { r, g, b }
					channel_interruptible_color:SetRGB(r, g, b)
					self:UpdateAll()
				end,
				order = 1,
			},
			channel_uninterruptible_color = {
				type = "color",
				name = L["Uninterruptible"],
				desc = L["Sets which color to use on casting bar of channeled casts that are not interruptible."],
				get = function(info)
					return unpack(self.db.profile.global.channel_uninterruptible_color)
				end,
				set = function(info, r, g, b)
					self.db.profile.global.channel_uninterruptible_color = { r, g, b }
					channel_uninterruptible_color:SetRGB(r, g, b)
					self:UpdateAll()
				end,
				order = 2,
			},
		},
	},
	function(info)
		self.db.profile.global.casting_interruptible_color = { 1, 0.7, 0 }
		self.db.profile.global.casting_uninterruptible_color = { 1, 222/255, 144/255 }
		self.db.profile.global.casting_complete_color = { 0, 1, 0 }
		self.db.profile.global.casting_failed_color = { 1, 0, 0 }
		self.db.profile.global.channel_interruptible_color = { 0, 0, 1 }
		self.db.profile.global.channel_uninterruptible_color = { 96/255, 180/255, 211/255 }
		update_colors()
		self:UpdateAll()
	end
end)
