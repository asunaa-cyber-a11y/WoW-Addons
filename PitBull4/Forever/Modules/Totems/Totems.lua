local player_class = UnitClassBase("player")

local PitBull4 = _G.PitBull4
local L = PitBull4.L

-- CONSTANTS ----------------------------------------------------------------

local MAX_TOTEMS = 4
local TOTEM_ORDER = { 1, 2, 3, 4 }

local MAX_CLASS_TOTEMS
local REQUIRED_SPELL
if player_class == "DEATHKNIGHT" then
	MAX_CLASS_TOTEMS = 1
	REQUIRED_SPELL = {
		46584, -- Raise Dead (Unholy)
	}
elseif player_class == "MONK" then
	MAX_CLASS_TOTEMS = 1
	REQUIRED_SPELL = {
		115313, -- Summon Jade Serpent Statue (Mistweaver)
		115315, -- Summon Black Ox Statue (Brewmaster/Windwalker)
	}
elseif player_class == "PALADIN" then
	MAX_CLASS_TOTEMS = 1
	REQUIRED_SPELL = {
		26573, -- Consecration (Holy/Protection)
		205228, -- Consecration (Retribution)
	}
elseif player_class == "PRIEST" then
	MAX_CLASS_TOTEMS = 1
	REQUIRED_SPELL = {
		34433, -- Shadowfiend (Holy/Discipline)
	}
elseif player_class == "SHAMAN" then
	MAX_CLASS_TOTEMS = MAX_TOTEMS
	TOTEM_ORDER = { 4, 3, 2, 1 }
end
local TOTEM_SLOT_TO_INDEX = tInvert(TOTEM_ORDER)

local TOTEM_SIZE = 50 -- fixed value used for internal frame creation, change the final size ingame only!

local CONFIG_MODE_ICON = [[Interface\Icons\Spell_Fire_TotemOfWrath]]
local BORDER_PATH = [[Interface\AddOns\PitBull4\Modules\Totems\border]]
local DEFAULT_SOUND_NAME = "Drop"
-- DropOnGround.ogg is absent from the Forever client; do not register it as media.
local DEFAULT_SOUND_PATH = nil

local COLOR_DEFAULTS = {
	main_background = {0, 0, 0, 0.5},
	timer_text = {0, 1, 0, 1},
	totem_border = {0, 0, 0, 0.5},
	slot1 = {1,0,0,1},
	slot2 = {0,1,0,1},
	slot3 = {0,1,1,1},
	slot4 = {1,0,1,1},
}

local GetTotemTimeLeft = _G.GetTotemTimeLeft
local GetTotemInfo = _G.GetTotemInfo
local GetTotemDuration = _G.GetTotemDuration
local function secret(value)
	return issecretvalue and issecretvalue(value) or false
end
local function public_number(value)
	return not secret(value) and type(value) == "number"
end
local function get_duration(slot)
	if not GetTotemDuration then return nil end
	local ok, object = pcall(GetTotemDuration, slot)
	if ok and not secret(object) then return object end
end
local function get_remaining(slot, object)
	if object and object.GetRemainingDuration then
		local ok, remaining = pcall(object.GetRemainingDuration, object)
		if ok and (secret(remaining) or (public_number(remaining) and remaining > 0)) then
			return remaining, true
		end
	end
	if GetTotemTimeLeft then
		local ok, remaining = pcall(GetTotemTimeLeft, slot)
		if ok then return remaining end
	end
end

-----------------------------------------------------------------------------

if not MAX_CLASS_TOTEMS then return end

local PitBull4_Totems = PitBull4:NewModule("Totems")

local LibSharedMedia = LibStub("LibSharedMedia-3.0", true)
-- Sound selections are provided by LibSharedMedia. Do not register a missing Blizzard file.

-- Register some metadata of ours with PB4
PitBull4_Totems:SetModuleType('indicator')
PitBull4_Totems:SetName(L["Totems"])
PitBull4_Totems:SetDescription(L["Show which Totems are dropped and the time left until they expire."])
PitBull4_Totems.show_font_option = true
PitBull4_Totems.show_font_size_option = true
PitBull4_Totems.can_set_side_to_center = false -- Intentionally deactivated until I find out how to scale the resulting pseudo-bar
PitBull4_Totems:SetDefaults({
	attach_to = "root",
	location = "out_top_left",
	position = 1,
	size = 2, -- default to a 200% scaling, the 100% seems way too tiny.
	totem_spacing = 0,
	totem_direction = "h",
	custom_position = false,
	custom_relative_to = "self",
	custom_anchor = "BOTTOMLEFT",
	custom_relative_point = "TOPLEFT",
	custom_x = 0,
	custom_y = 4,
	timer_spiral = true,
	suppress_occ = true,
	timer_text = true,
	timer_text_side = "bottominside",
	line_break = MAX_TOTEMS,
	hide_inactive = false,
	bar_size = 1, -- needs to exist for "show as bar" option, unused for now
	totem_tooltips = true,
}, {
	expiry_pulse = true,
	expiry_pulse_time = 5,
	recast_enabled = false,
	death_sound = false,
	colors = COLOR_DEFAULTS,
	totem_borders_per_element = true,
	text_color_per_element = false,
	sound_slot1 = DEFAULT_SOUND_NAME,
	sound_slot2 = DEFAULT_SOUND_NAME,
	sound_slot3 = DEFAULT_SOUND_NAME,
	sound_slot4 = DEFAULT_SOUND_NAME,
})

function PitBull4_Totems:OnEnable()
	self:RegisterEvent("PLAYER_TOTEM_UPDATE")
	self:RegisterEvent("PLAYER_ENTERING_WORLD", "ForceSilentTotemUpdate")
	self:RegisterEvent("SPELLS_CHANGED", "UpdateAll")
	self:RegisterEvent("PLAYER_REGEN_ENABLED", "ForceSilentTotemUpdate")
	-- Resolve frames that are created later (other addons, group members, etc.).
	self.customPositionTimer = self:ScheduleRepeatingTimer("RefreshCustomPositions", 1)
end

function PitBull4_Totems:OnDisable()
	if self.customPositionTimer then
		self:CancelTimer(self.customPositionTimer)
		self.customPositionTimer = nil
	end
end

local function get_verbose_slot_name(slot)
	if slot == _G.FIRE_TOTEM_SLOT then
		return L["Fire"]
	elseif slot == _G.EARTH_TOTEM_SLOT then
		return L["Earth"]
	elseif slot == _G.WATER_TOTEM_SLOT then
		return L["Water"]
	elseif slot == _G.AIR_TOTEM_SLOT then
		return L["Air"]
	else
		return L["Unknown Slot "]..tostring(slot)
	end
end


local function format_time(seconds)
	-- Secret values must be detected before even comparing them with nil.
	if issecretvalue and issecretvalue(seconds) then
		if C_StringUtil and C_StringUtil.TruncateWhenZero then
			local ok, formatted = pcall(C_StringUtil.TruncateWhenZero, seconds)
			if ok then return "%s", formatted end
		end
		return ""
	end
	if not public_number(seconds) or seconds <= 0 then
		return ""
	end
	if seconds >= 86400 then
		return DAY_ONELETTER_ABBR, floor(seconds / 86400)
	elseif seconds >= 3600 then
		return HOUR_ONELETTER_ABBR, ceil(seconds / 3600)
	elseif seconds >= 180 then
		return MINUTE_ONELETTER_ABBR, ceil(seconds / 60)
	elseif seconds > 60 then
		return "%d:%02d", seconds / 60, seconds % 60
	else
		return "%d", ceil(seconds)
	end
end

--------------------------------------------------------------
--------------------------------------------------------------
--------------------------------------------------------------
-- Configuration Proxyfunctions
--    lowercase g, l and c refer to Global, Layout and Color Options
--    Note that Layout options require handing a frame, as layout options are individual per frame
-------------------------------
---- General Purpose Proxies
local function global_option_get(key)
	if type(key) == 'table' then
		return PitBull4_Totems.db.profile.global[key[#key]]
	else
		return PitBull4_Totems.db.profile.global[key]
	end
end
local function global_option_set(key, value)
	if type(key) == 'table' then
		PitBull4_Totems.db.profile.global[key[#key]] = value
	else
		PitBull4_Totems.db.profile.global[key] = value
	end
	PitBull4.Options.UpdateFrames()
end

local function color_option_get(key, default_r, default_g, default_b, default_a)
	local ret = nil
	if type(key) == 'table' then
		ret = PitBull4_Totems.db.profile.global.colors[key[#key]]

	else
		ret = PitBull4_Totems.db.profile.global.colors[key]
	end
	if not ret and default_r then
		return default_r, default_g, default_b, default_a
	end
	return unpack(ret)
end
local function color_option_set(key, r, g, b, a)
	if type(key) == 'table' then
		PitBull4_Totems.db.profile.global.colors[key[#key]] = {r, g, b, a}
	else
		PitBull4_Totems.db.profile.global.colors[key] = {r, g, b, a}
	end
	PitBull4.Options.UpdateFrames()
end

local function layout_option_get(frame, key)
	if type(key) == 'table' then
		return PitBull4_Totems:GetLayoutDB(frame)[key[#key]]
	else
		return PitBull4_Totems:GetLayoutDB(frame)[key]
	end
end
local function layout_option_set(frame, key, value)
	if type(key) == 'table' then
		PitBull4_Totems:GetLayoutDB(frame)[key[#key]]  = value
	else
		PitBull4_Totems:GetLayoutDB(frame)[key] = value
	end
	PitBull4.Options.UpdateFrames()
end

--------------------------------------------------------------
--------------------------------------------------------------
--------------------------------------------------------------
-- Totem Logic

-- Forever's haveTotem may mean reagent ownership, not a deployed totem.
-- Only use readable deployment evidence for Lua state. Protected fields stay
-- opaque and are sent directly to native display APIs where supported.
local function read_slot(slot)
	local have, name, startTime, duration, icon, modRate, spellID = GetTotemInfo(slot)
	local object = get_duration(slot)
	local remaining, nativeRemaining = get_remaining(slot, object)
	local named = not secret(name) and type(name) == "string" and name ~= ""
	local timed = public_number(remaining) and remaining > 0
	local validTimes = public_number(startTime) and public_number(duration) and duration > 0
	local rate = public_number(modRate) and modRate > 0 and modRate or 1
	local publicEnd = validTimes and (startTime + duration / rate) or nil
	if not timed and publicEnd and not secret(remaining) then
		local estimated = publicEnd - GetTime()
		if estimated > 0 then remaining, timed = estimated, true end
	end
	local protected = secret(name) or secret(remaining) or secret(startTime) or secret(duration) or secret(icon)
	local state = "inactive"
	if named or timed then
		state = "active"
	elseif protected then
		if secret(have) then
			state = "protected"
		elseif have == true then
			state = "unknown"
		end
	end
	return { state = state, have = have, startTime = startTime, duration = duration,
		icon = icon, modRate = modRate, spellID = spellID, object = object, remaining = remaining,
		timed = timed, publicEnd = publicEnd, nativeRemaining = nativeRemaining }
end

-- Preview data is per button and never reads live totem APIs.
local function preview_slot(button)
	local now = GetTime()
	if not button.preview_end or button.preview_end <= now then
		button.preview_start = now
		button.preview_duration = math.random(30, 120)
		button.preview_end = now + button.preview_duration
	end
	local icon = CONFIG_MODE_ICON
	if REQUIRED_SPELL and C_Spell and C_Spell.GetSpellTexture then
		icon = C_Spell.GetSpellTexture(REQUIRED_SPELL[1]) or icon
	end
	return {state = "active", startTime = button.preview_start, duration = button.preview_duration,
		icon = icon, modRate = 1, remaining = button.preview_end - now, timed = true}
end

function PitBull4_Totems:StartPulse(frame)
	frame.pulse_stop_after_this = false
	frame.pulse_start = true
	frame.last_update = 0
end

function PitBull4_Totems:StopPulse(frame)
	frame.pulse_stop_after_this = false
	frame.pulse_start = false
	frame.pulse_active = false
	frame.pulse.icon:Hide()
	frame.last_update = 0
end


local function set_totem_icon(button, icon)
	-- Button:SetNormalTexture() does not accept secret arguments, but the
	-- underlying Texture:SetTexture() does. Keep a public normal texture
	-- allocated and update that texture directly.
	local texture = button:GetNormalTexture()
	if not texture then
		button:SetNormalTexture(CONFIG_MODE_ICON)
		texture = button:GetNormalTexture()
	end
	if texture then
		local ok = pcall(texture.SetTexture, texture, icon)
		if not ok then texture:SetTexture(CONFIG_MODE_ICON) end
	end
end

local function render_slot(module, frame, element, data)
	local button, spiral, text = element.frame, element.spiral, element.text
	button.force_show = frame.force_show
	button.totem_state = data.state
	button.totem_timed = data.timed
	button.public_end = data.publicEnd
	button.timer_elapsed = 0
	if data.state == "inactive" then
		module:StopPulse(button)
		button:SetAlpha(0.5)
		button:SetShown(not button.hide_inactive)
		button.totem_icon = nil
		set_totem_icon(button, CONFIG_MODE_ICON)
		spiral:Hide()
		text:SetText("")
		return
	end

	local icon = data.icon
	if not secret(icon) and (icon == nil or icon == 0 or icon == "") then
		if public_number(data.spellID) and data.spellID > 0 and C_Spell and C_Spell.GetSpellTexture then
			icon = C_Spell.GetSpellTexture(data.spellID)
		end
		if not secret(icon) and (icon == nil or icon == 0 or icon == "") then icon = CONFIG_MODE_ICON end
	end
	set_totem_icon(button, icon)
	button.totem_icon = icon
	button:Show()
	if data.state == "protected" or data.state == "unknown" then
		local inactiveAlpha = button.hide_inactive and 0 or 0.5
		local ok = false
		-- Prefer native duration presence over the reagent-ownership flag.
		if data.object and data.object.IsZero and button.SetAlphaFromBoolean then
			local success, zero = pcall(data.object.IsZero, data.object)
			if success and (secret(zero) or type(zero) == "boolean") then
				ok = pcall(button.SetAlphaFromBoolean, button, zero, inactiveAlpha, 1)
			end
		end
		if not ok and data.state == "protected" and button.SetAlphaFromBoolean then
			ok = pcall(button.SetAlphaFromBoolean, button, data.have, 1, inactiveAlpha)
		end
		if not ok then button:SetAlpha(inactiveAlpha) end
	else
		button:SetAlpha(1)
	end
	module:StopPulse(button)
	button.border:Show()

	if layout_option_get(frame, 'timer_text') then
		text:SetFormattedText(format_time(data.remaining))
	else
		text:SetText("")
	end
	local ready = false
	if data.object and spiral.SetCooldownFromDurationObject and (data.nativeRemaining or not data.publicEnd or not data.timed) then
		ready = pcall(spiral.SetCooldownFromDurationObject, spiral, data.object, true)
	end
	if not ready and public_number(data.startTime) and public_number(data.duration) and data.duration > 0 then
		local rate = public_number(data.modRate) and data.modRate > 0 and data.modRate or 1
		ready = pcall(spiral.SetCooldown, spiral, data.startTime, data.duration, rate)
	end
	spiral:SetShown(ready and layout_option_get(frame, 'timer_spiral'))
end

function PitBull4_Totems:RefreshSlot(slot, onlyFrame)
	local index = TOTEM_SLOT_TO_INDEX[slot]
	if not index or index > MAX_CLASS_TOTEMS then return end
	local data
	local function render_frame(frame)
		if not frame.Totems or not frame.Totems.elements[index] then return end
		local element = frame.Totems.elements[index]
		if frame.force_show then
			render_slot(self, frame, element, preview_slot(element.frame))
		else
			if not data then data = read_slot(slot) end
			render_slot(self, frame, element, data)
		end
	end
	if onlyFrame then
		render_frame(onlyFrame)
	else
		for frame in PitBull4:IterateFramesForUnitID("player") do render_frame(frame) end
	end
	return data and data.state
end

--------------------------------------------------------------
--------------------------------------------------------------
--------------------------------------------------------------
-- Frame functions

local function TimerTextAlignmentLogic(frame, parent, side, offsetX, offsetY)
	if not frame or not parent then return end

	local offX = offsetX or 0
	local offY = offsetY or 0
	frame:ClearAllPoints()
	if side == "topinside" then
		frame:SetPoint("TOP", parent, "TOP", offX, offY)
	elseif side == "topoutside" then
		frame:SetPoint("BOTTOM", parent, "TOP", offX, offY)
	elseif side == "bottominside" then
		frame:SetPoint("BOTTOM", parent, "BOTTOM", offX, offY)
	elseif side == "bottomoutside" then
		frame:SetPoint("TOP", parent, "BOTTOM", offX, offY)
	elseif side == "leftoutside" then
		frame:SetPoint("RIGHT", parent, "LEFT", offX, offY)
	elseif side == "rightoutside" then
		frame:SetPoint("LEFT", parent, "RIGHT", offX, offY)
	elseif side == "middle" then
		frame:SetPoint("CENTER", parent, "CENTER", offX, offY)
	end
end


PitBull4_Totems.button_scripts = {}

function PitBull4_Totems.button_scripts:OnClick(mouseButton)
	if mouseButton == "RightButton" and self.slot and not self.force_show and self.totem_state == "active" and DestroyTotem then
		if GetTotemCannotDismiss then
			local blocked = GetTotemCannotDismiss(self.slot)
			if secret(blocked) or blocked then return end
		end
		pcall(DestroyTotem, self.slot)
	end
end

function PitBull4_Totems.button_scripts:OnEnter()
	if not self.force_show and self.slot and self.totem_tooltips and self.totem_state ~= "inactive" then
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetTotem(self.slot)
	end
end

function PitBull4_Totems.button_scripts:UpdateTooltip()
	if GameTooltip:IsOwned(self) then
		GameTooltip:SetTotem(self.slot)
	end
end

function PitBull4_Totems.button_scripts:OnLeave()
	if GameTooltip:IsOwned(self) then
		GameTooltip:Hide()
	end
end


-- inline credits: Parts of the following function were heavily inspired by the addon CooldownButtons by Dodge (permission given)
function PitBull4_Totems.button_scripts:OnUpdate(elapsed)
	if self.totem_state == "inactive" then return end
	-- Poll timers at 10 Hz, not once per rendered frame. The native spiral
	-- animates independently. Never expire a protected slot using Lua.
	self.timer_elapsed = (self.timer_elapsed or 0) + elapsed
	if self.timer_elapsed >= 0.1 then
		self.timer_elapsed = 0
		local timeleft
		if self.force_show then
			if self.preview_end <= GetTime() then
				PitBull4_Totems:RefreshSlot(self.slot, self.owner)
				return
			end
			timeleft = self.preview_end - GetTime()
		else
			timeleft = get_remaining(self.slot, get_duration(self.slot))
			if not secret(timeleft) and self.public_end and (not public_number(timeleft) or timeleft <= 0) then
				timeleft = max(0, self.public_end - GetTime())
			end
		end
		if layout_option_get(self.owner, 'timer_text') then
			self.text:SetFormattedText(format_time(timeleft))
		else
			self.text:SetText("")
		end
		if secret(timeleft) or self.totem_state ~= "active" then
			if self.pulse_start or self.pulse_active then PitBull4_Totems:StopPulse(self) end
			return
		end
		if public_number(timeleft) and timeleft > 0 then
			self.totem_timed = true
			if global_option_get('expiry_pulse') and timeleft < global_option_get('expiry_pulse_time') then
				if not self.pulse_start then PitBull4_Totems:StartPulse(self) end
			elseif self.pulse_start or self.pulse_active then
				PitBull4_Totems:StopPulse(self)
			end
		elseif self.totem_timed and public_number(timeleft) then
			-- Re-read the slot instead of treating a zero timer as proof of removal.
			self.totem_timed = false
			PitBull4_Totems:RefreshSlot(self.slot, self.owner)
			return
		elseif self.pulse_start or self.pulse_active then
			PitBull4_Totems:StopPulse(self)
		end
	end

	if self.last_update > elapsed then
		self.last_update = self.last_update - elapsed
		return
	else
		self.last_update = 0.75
	end

	-- start a pulse if it isn't active yet, if it is, do the animation as normal
	if self.pulse_start then
		self.pulse.icon:Hide()
		self.last_update = 0
		if not self.pulse_active then
			-- Pulse isn't active yet so we start it
			local pulse = self.pulse
			if pulse then
				pulse.scale = 1
				if not pcall(pulse.icon.SetTexture, pulse.icon, self.totem_icon) then
					pulse.icon:SetTexture(CONFIG_MODE_ICON)
				end
				self.pulse_active = true
			end
		else
			-- Pulse is already active, do the animation...
			local pulse = self.pulse
			if pulse.scale >= 2 then
				pulse.dec = 1
			elseif pulse.scale <= 1 then
				pulse.dec = nil
			end
			pulse.scale = max(min(pulse.scale + (pulse.dec and -1 or 1) * pulse.scale * (elapsed/0.5), 2), 1)

			if self.pulse_stop_after_this and pulse.scale <= 1 then
				-- Pulse animation is to be stopped now.
				pulse.icon:Hide()
				pulse.dec = nil
				self.pulse_active = false
				self.pulse_start = false
				self.pulse_stop_after_this = false

				if self.hide_inactive then
					self:Hide()
				end
			else
				-- Applying the new scaling (animation frame)
				pulse.icon:Show()
				pulse.icon:SetHeight(pulse:GetHeight() * pulse.scale)
				pulse.icon:SetWidth(pulse:GetWidth() * pulse.scale)
			end
		end

	end
end




local last_public_state = {}
function PitBull4_Totems:PLAYER_TOTEM_UPDATE(event, slot)
	if secret(slot) or not slot or slot < 1 or slot > MAX_TOTEMS then return end
	local state = self:RefreshSlot(slot)
	if not state then return end
	local previous = last_public_state[slot]
	last_public_state[slot] = state
	-- Sound only on a known active-to-inactive transition. Reagent changes,
	-- login scans and protected states must not produce false removal sounds.
	if event and previous == "active" and state == "inactive" and global_option_get('death_sound') and LibSharedMedia then
		local selected = global_option_get("sound_slot"..tostring(slot))
		local available = LibSharedMedia:HashTable("sound")
		local soundpath = available and available[selected]
		if not soundpath and available then
			local _, fallback = next(available)
			soundpath = fallback
		end
		if soundpath then PlaySoundFile(soundpath) end
	end
end

function PitBull4_Totems:ForceSilentTotemUpdate()
	self:RefreshCustomPositions()
	for i = 1, MAX_TOTEMS do
		self:PLAYER_TOTEM_UPDATE(nil, i) -- we intentionally send a nil event (to avoid sounds)
	end
end





-- Custom anchors retain the original parent, visibility, icon scaling and timers.
-- Only the outer indicator is positioned here; the ordinary layout engine skips it.
local anchor_points = {
	TOPLEFT = "Top-left", TOP = "Top", TOPRIGHT = "Top-right",
	LEFT = "Left", CENTER = "Center", RIGHT = "Right",
	BOTTOMLEFT = "Bottom-left", BOTTOM = "Bottom", BOTTOMRIGHT = "Bottom-right",
}
local own_anchors = { HealthBar = "Own health bar", PowerBar = "Own power bar",
	CastBar = "Own cast bar", Portrait = "Own portrait" }

local function resolve_custom_anchor(frame, key)
	if key == "self" then return frame end
	if key:sub(1, 1) == "b" then
		local id = key:sub(2)
		if own_anchors[id] then return frame[id] end
		return nil
	end
	if key:sub(1, 1) == "~" then
		local name = key:sub(2)
		-- Also support named children such as PitBull4_Frames_player.HealthBar.
		local target = _G[name]
		if target then return target end
		local object = _G
		for part in name:gmatch("[^.]+") do
			if type(object) ~= "table" and type(object) ~= "userdata" then return nil end
			object = object[part]
			if secret(object) or not object then return nil end
		end
		if object ~= _G then return object end
		return nil
	end
	local relative, kind = PitBull4.Utils.GetRelativeFrame(key)
	if kind == "f" and relative then relative = relative[1] end
	return relative
end

local function valid_custom_anchor(target, bar)
	if secret(target) or (type(target) ~= "table" and type(target) ~= "userdata") then return false end
	if not target.GetObjectType or not target.GetPoint or not target.GetParent then return false end
	-- Do not anchor to the indicator itself or any of its children.
	local current = target
	while current do
		if current == bar then return false end
		current = current:GetParent()
	end
	return true
end

function PitBull4_Totems:ApplyCustomPosition(frame)
	local bar = frame.Totems
	if not bar then return end
	local db = self:GetLayoutDB(frame)
	if not db.custom_position then
		bar.customPositionState = nil
		return
	end
	-- External anchors can be protected. Never change them during combat.
	if InCombatLockdown() then return end
	local key = db.custom_relative_to or "self"
	local ok, target = pcall(resolve_custom_anchor, frame, key)
	if not ok then target = nil end
	local valid, usable = pcall(valid_custom_anchor, target, bar)
	if not valid or not usable then target = frame end
	local point = anchor_points[db.custom_anchor] and db.custom_anchor or "BOTTOMLEFT"
	local relative_point = anchor_points[db.custom_relative_point] and db.custom_relative_point or "TOPLEFT"
	-- Same icon scale as the ordinary indicator layout, regardless of row count.
	local scale = (frame.layout_db.indicator_size or 15) * (db.size or 2) / TOTEM_SIZE
	if not public_number(scale) or scale <= 0 then scale = 1 end
	local x, y = (db.custom_x or 0) / scale, (db.custom_y or 4) / scale
	local state = bar.customPositionState
	if state and state.target == target and state.point == point and state.relative_point == relative_point
		and state.x == x and state.y == y and state.scale == scale then return end
	bar:SetScale(scale)
	bar:ClearAllPoints()
	local anchored = pcall(bar.SetPoint, bar, point, target, relative_point, x, y)
	if not anchored then
		-- A rejected or circular anchor falls back to the player frame.
		bar:ClearAllPoints()
		local fallback = pcall(bar.SetPoint, bar, point, frame, relative_point, x, y)
		if not fallback then
			bar:ClearAllPoints()
			if not pcall(bar.SetPoint, bar, point, UIParent, relative_point, x, y) then return end
		end
	end
	bar.customPositionState = { target = target, point = point, relative_point = relative_point,
		x = x, y = y, scale = scale }
end

function PitBull4_Totems:RefreshCustomPositions()
	if InCombatLockdown() then return end
	for frame in PitBull4:IterateFramesForUnitID("player") do
		if frame.Totems and frame.layout_db and frame.classification_db then
			if self:GetLayoutDB(frame).custom_position then
				self:ApplyCustomPosition(frame)
			elseif frame.Totems.customPositionState then
				frame:UpdateLayout(false)
			end
		end
	end
end

function PitBull4_Totems:BuildFrames(frame)
	if not frame or frame.Totems then
		return false
	end

	local font, fontsize = self:GetFont(frame)
	local tSpacing = layout_option_get(frame,'totem_spacing')

	-- Main frame

	frame.Totems = PitBull4.Controls.MakeFrame(frame)
	local ttf = frame.Totems

	if (layout_option_get(frame,'totem_direction') == "h") then
		ttf:SetWidth((MAX_CLASS_TOTEMS*TOTEM_SIZE)+((MAX_CLASS_TOTEMS-1)*tSpacing))
		ttf:SetHeight(TOTEM_SIZE)
	else
		ttf:SetWidth(TOTEM_SIZE)
		ttf:SetHeight((MAX_CLASS_TOTEMS*TOTEM_SIZE)+((MAX_CLASS_TOTEMS-1)*tSpacing))
	end
	ttf:Show()

	-- Main background
	if not ttf.background then
		ttf.background = PitBull4.Controls.MakeTexture(ttf, "BACKGROUND")
	end
	local bg = ttf.background
	bg:SetColorTexture(color_option_get('main_background'))
	bg:SetAllPoints(ttf)

	-- Now create the main timer frames for each totem element
	local elements = {}
	for i = 1, MAX_CLASS_TOTEMS do
		-------------------------------
		-- Main totem slot frame
		elements[i] = {}
		if not elements[i].frame then
			elements[i].frame = PitBull4.Controls.MakeButton(ttf)
		end
		local frm = elements[i].frame

		frm:SetWidth(TOTEM_SIZE)
		frm:SetHeight(TOTEM_SIZE)
		frm:SetFrameLevel(frame:GetFrameLevel() + 13)
		frm:Hide()
		frm.slot = TOTEM_ORDER[i]
		frm.hide_inactive = layout_option_get(frame,'hide_inactive')
		frm.owner = frame

		-- Allocate the public normal texture once. Runtime totem fileIDs can be
		-- secret, so updates use Texture:SetTexture() via set_totem_icon().
		frm:SetNormalTexture(CONFIG_MODE_ICON)
		frm.totem_state = "inactive"
		frm.preview_end = nil

		-------------------------------
		-- totem slot border frame
		if not frm.border then
			frm.border = PitBull4.Controls.MakeTexture(frm, "OVERLAY")
		end
		local border = frm.border
		border:SetAlpha(1)
		border:ClearAllPoints()
		border:SetAllPoints(frm)
		border:SetTexture(BORDER_PATH)
		border:Show()

		----------------------------
		-- Spiral cooldown frame
		if not elements[i].spiral then
			elements[i].spiral = PitBull4.Controls.MakeCooldown(frm)
		end
		local spiral = elements[i].spiral
		spiral:SetAllPoints(frm)
		spiral:SetReverse(true)
		spiral:SetDrawEdge(false)
		spiral:SetDrawSwipe(true)
		local hide_countdown = layout_option_get(frame, 'suppress_occ')
		spiral:SetHideCountdownNumbers(hide_countdown)
		spiral.noCooldownCount = hide_countdown or nil
		spiral:Show()
		frm.spiral = spiral

		--------------------
		-- Text frame
		if not elements[i].textFrame then
			elements[i].textFrame = PitBull4.Controls.MakeFrame(frm)
		end
		local textFrame = elements[i].textFrame
		textFrame:SetScale(1)
		textFrame:SetAllPoints(frm)
		textFrame:SetFrameLevel(spiral:GetFrameLevel() + 1)

		if not elements[i].text then
			elements[i].text = PitBull4.Controls.MakeFontString(textFrame, "OVERLAY")
		end
		local text = elements[i].text
		text:ClearAllPoints()
		text:SetPoint("BOTTOM", textFrame, "BOTTOM", 0, 0)
		text:SetWidth(TOTEM_SIZE)
		text:SetHeight(TOTEM_SIZE/3)
		text:SetFont(font, fontsize, "OUTLINE")
		text:SetShadowColor(0,0,0,1)
		text:SetShadowOffset(0.8, -0.8)
		text:SetTextColor(color_option_get('timer_text'))
		text:Show()
		frm.text = text

		--------------------
		-- Pulse frame
		if not frm.pulse then
			frm.pulse = PitBull4.Controls.MakeFrame(frm)
		end
		local pulse = frm.pulse
		pulse:SetAllPoints(frm)
		pulse:SetToplevel(true)
		if not pulse.icon then
			pulse.icon = PitBull4.Controls.MakeTexture(frm, "OVERLAY")
		end
		pulse.icon:SetPoint("CENTER")
		pulse.icon:SetBlendMode("ADD")
		pulse.icon:SetVertexColor(0.5,0.5,0.5,0.7)
		pulse.icon:SetHeight(frm:GetHeight())
		pulse.icon:SetWidth(frm:GetWidth())
		pulse.icon:Hide()
		frm.pulse_active = false
		frm.pulse_start = false


		-----------------
		-- Click handling
		-- click handling for destroying single totems
		frm:RegisterForClicks("RightButtonUp")
		frm:SetScript("OnClick", self.button_scripts.OnClick)
		-- tooltip handling
		frm:SetScript("OnEnter", self.button_scripts.OnEnter)
		frm:SetScript("OnLeave", self.button_scripts.OnLeave)
		frm.UpdateTooltip = self.button_scripts.OnEnter
		frm.last_update = 1
		frm:SetScript("OnUpdate", self.button_scripts.OnUpdate)
	end

	ttf.elements = elements

	return true
end




local function HasRequiredSpell()
	for _, spell in next, REQUIRED_SPELL do
		if IsPlayerSpell(spell) then
			return true
		end
	end
	return false
end

function PitBull4_Totems:UpdateFrame(frame)
	if frame.unit ~= "player" then
		return self:ClearFrame(frame)
	end

	if REQUIRED_SPELL and not HasRequiredSpell() then
		return self:ClearFrame(frame)
	end

	-- Workaround for Worldmap hiding elements the moment it's shown.
	if frame.Totems and not frame.Totems:IsShown() then
		frame.Totems:Show()
	end

	local created = self:BuildFrames(frame)

	-- Background color of the main frame
	frame.Totems.background:SetColorTexture(color_option_get('main_background'))

	-- RealignTotems
	local lbreak = min(MAX_CLASS_TOTEMS, layout_option_get(frame, 'line_break') or MAX_TOTEMS)
	local tspacing = layout_option_get(frame, 'totem_spacing') or 0

	local elements = frame.Totems.elements
	for i = 1, MAX_CLASS_TOTEMS do
		local slot = TOTEM_ORDER[i]
		if i == 1 then
			elements[i].frame:ClearAllPoints()
			elements[i].frame:SetPoint("TOPLEFT", frame.Totems, "TOPLEFT", 0, 0)
		else
			elements[i].frame:ClearAllPoints()
			-- Attach the button to the previous one
			if layout_option_get(frame, 'totem_direction') == "h" then
				-- grow horizontally
				if (i - 1) % lbreak == 0 then
					-- Reached a line_break
					elements[i].frame:SetPoint("TOPLEFT", elements[i-lbreak].frame, "BOTTOMLEFT", 0, 0-tspacing)
				else
					elements[i].frame:SetPoint("TOPLEFT", elements[i-1].frame, "TOPRIGHT", tspacing, 0)
				end
			else
				--grow vertically
				if (i - 1) % lbreak == 0 then
					elements[i].frame:SetPoint("TOPLEFT", elements[i-lbreak].frame, "TOPRIGHT", tspacing, 0)
				else
					elements[i].frame:SetPoint("TOPLEFT", elements[i-1].frame, "BOTTOMLEFT", 0, 0-tspacing)
				end
			end
		end

		-- ApplyLayoutSettings
		elements[i].frame.hide_inactive = layout_option_get(frame, 'hide_inactive')
		elements[i].frame.totem_tooltips = layout_option_get(frame, 'totem_tooltips')
		elements[i].spiral:SetShown(layout_option_get(frame, 'timer_spiral'))
		local hide_countdown = layout_option_get(frame, 'suppress_occ')
		elements[i].spiral:SetHideCountdownNumbers(hide_countdown)
		elements[i].spiral.noCooldownCount = hide_countdown or nil

		-- UpdateIconColor
		elements[i].frame.border:Hide()
		if global_option_get('totem_borders_per_element') then
			elements[i].frame.border:SetVertexColor(color_option_get('slot'..tostring(slot), 1,1,1,1))
		else
			elements[i].frame.border:SetVertexColor(color_option_get('totem_border'))
		end
		elements[i].frame.border:Show()

	-- RealignTimerTexts
		if elements[i].text then
			TimerTextAlignmentLogic(elements[i].text, elements[i].textFrame, layout_option_get(frame, 'timer_text_side'), 0, 0)
			local font, fontsize = self:GetFont(frame)
			elements[i].text:SetFont(font, fontsize, "OUTLINE")

			if global_option_get('text_color_per_element') then
				elements[i].text:SetTextColor(color_option_get('slot'..tostring(slot), 1,1,1,1))
			else
				elements[i].text:SetTextColor(color_option_get('timer_text'))
			end
		end
	end

	-- ResizeMainFrame
	local nlines = ceil(MAX_CLASS_TOTEMS / lbreak)
	if layout_option_get(frame, 'totem_direction') == "h" then
		frame.Totems:SetWidth( (lbreak*TOTEM_SIZE)+((lbreak-1)*tspacing) )
		frame.Totems:SetHeight( (nlines*TOTEM_SIZE)+((nlines-1)*tspacing) )
		frame.Totems.height = nlines + ((nlines-1)*(tspacing/TOTEM_SIZE))
	else
		frame.Totems:SetWidth( (nlines*TOTEM_SIZE)+((nlines-1)*tspacing) )
		frame.Totems:SetHeight( (lbreak*TOTEM_SIZE)+((lbreak-1)*tspacing) )
		frame.Totems.height = lbreak + ((lbreak-1)*(tspacing/TOTEM_SIZE))
	end

	for i = 1, MAX_CLASS_TOTEMS do
		self:RefreshSlot(elements[i].frame.slot, frame)
	end

	return created
end

function PitBull4_Totems:ClearFrame(frame)
	if not frame.Totems then
		return false
	end

	-- cleanup the element frames
	for i = 1, MAX_CLASS_TOTEMS do
		local element = frame.Totems.elements[i]

		local button = element.frame
		if button then
			button:SetScript("OnUpdate", nil)
			button:SetScript("OnClick", nil)
			button:SetScript("OnEnter", nil)
			button:SetScript("OnLeave", nil)
			button.UpdateTooltip = nil
			if button.pulse then
				if button.pulse.icon then button.pulse.icon = button.pulse.icon:Delete() end
				button.pulse = button.pulse:Delete()
			end
			if button.border then button.border = button.border:Delete() end
			button.totem_icon, button.owner, button.slot, button.spiral, button.text = nil, nil, nil, nil, nil
		end
		if element.text then
			element.text = element.text:Delete()
		end
		if element.textFrame then
			element.textFrame = element.textFrame:Delete()
		end
		if element.spiral then
			element.spiral.noCooldownCount = nil
			element.spiral = element.spiral:Delete()
		end
		if element.border then
			element.border = element.border:Delete()
		end
		if element.frame then
			element.frame = element.frame:Delete()
		end
	end

	frame.Totems.customPositionState = nil
	frame.Totems.background = frame.Totems.background:Delete()
	frame.Totems = frame.Totems:Delete()

	return true
end



PitBull4_Totems:SetLayoutOptionsFunction(function(self)
	local function get(info)
		local id = info[#info]
		return PitBull4.Options.GetLayoutDB(self)[id]
	end
	local function set(info, value)
		local id = info[#info]
		PitBull4.Options.GetLayoutDB(self)[id] = value
		PitBull4.Options.UpdateFrames()
	end
	local function disabled(info)
		return not PitBull4.Options.GetLayoutDB(self).enabled
	end



	local function custom_disabled(info)
		return disabled(info) or InCombatLockdown() or not PitBull4.Options.GetLayoutDB(self).custom_position
	end
	local function point_option(name, order)
		return { type = "select", name = name, order = order, values = anchor_points,
			get = get, set = set, disabled = custom_disabled }
	end
	local function offset_option(name, order, limit)
		return { type = "range", name = name, order = order, min = -limit, max = limit,
			softMin = -500, softMax = 500, step = 1, bigStep = 5,
			get = get, set = set, disabled = custom_disabled }
	end
	local function anchor_values()
		local values = { ["0"] = "Game window", self = "Own unit frame", ["~"] = "Custom frame name" }
		for id, name in pairs(own_anchors) do values["b"..id] = name end
		for name, db in pairs(PitBull4.db.profile.units) do
			if db.enabled then values["S"..name] = name end
		end
		for name, db in pairs(PitBull4.db.profile.groups) do
			if db.enabled then
				values["g"..name] = name.." (entire group)"
				values["f"..name] = name.." (first frame)"
			end
		end
		local current = PitBull4.Options.GetLayoutDB(self).custom_relative_to
		if current and current:sub(1,1) ~= "~" and not values[current] then
			values[current] = current.." (unavailable)"
		end
		return values
	end

	return 'custom_positioning', {
		type = "group", name = "Independent positioning", inline = true, order = 11,
		args = {
			custom_position = { type = "toggle", name = "Enable independent positioning", order = 1, width = "full",
				desc = "Position the totem bar independently of the normal indicator layout. The player frame remains its visibility parent.",
				get = get, set = set, disabled = function(info) return disabled(info) or InCombatLockdown() end },
			custom_relative_to = { type = "select", name = "Anchor to", order = 2, width = "double", values = anchor_values,
				get = function() local key = PitBull4.Options.GetLayoutDB(self).custom_relative_to; return key:sub(1,1) == "~" and "~" or key end,
				set = set, disabled = custom_disabled },
			custom_name = { type = "input", name = "Custom frame name", order = 3, width = "full",
				desc = "Use /fstack to find a frame name, e.g. BT4Bar1, Minimap or a named child. Missing or invalid anchors fall back to the player frame.",
				get = function() return PitBull4.Options.GetLayoutDB(self).custom_relative_to:sub(2) end,
				set = function(_, value) PitBull4.Options.GetLayoutDB(self).custom_relative_to = "~"..value:match("^%s*(.-)%s*$"); PitBull4.Options.UpdateFrames() end,
				hidden = function() return PitBull4.Options.GetLayoutDB(self).custom_relative_to:sub(1,1) ~= "~" end,
				disabled = custom_disabled },
			custom_anchor = point_option("Totem bar anchor point", 4),
			custom_relative_point = point_option("Target anchor point", 5),
			custom_x = offset_option("Horizontal offset", 6, 3000),
			custom_y = offset_option("Vertical offset", 7, 2000),
			reset_position = { type = "execute", name = "Reset position", order = 8, disabled = custom_disabled,
				func = function()
					local db = PitBull4.Options.GetLayoutDB(self)
					db.custom_relative_to, db.custom_anchor, db.custom_relative_point = "self", "BOTTOMLEFT", "TOPLEFT"
					db.custom_x, db.custom_y = 0, 4
					PitBull4.Options.UpdateFrames()
				end },
		},
	}, 'totem_spacing', {
		type = 'range',
		name = L["Totem spacing"],
		desc = L["Sets the size of the gap between the totem icons."],
		softMin = 0,
		softMax = 100,
		step = 1,
		get = get,
		set = set,
		disabled = disabled,
		order = 12,
	},
	'totem_direction', {
		type = 'select',
		name = L["Totem direction"],
		desc = L["Choose wether to grow horizontally or vertically."],
		get = get,
		set = set,
		values = {
			["h"] = L["Horizontal"],
			["v"] = L["Vertical"]
		},
		disabled = disabled,
		order = 13,
	},
	'line_break', {
		type = 'range',
		name = L["Totems per line"],
		desc = L["How many totems to draw per line."],
		min = 1,
		max = MAX_TOTEMS,
		step = 1,
		get = get,
		set = set,
		disabled = disabled,
		order = 14,
	},
	'hide_inactive', {
		type = 'toggle',
		name = L["Hide inactive"],
		desc = L["Hides inactive totem icons completely."],
		get = get,
		set = set,
		disabled = disabled,
		order = 15,
	},
	'totem_tooltips', {
		type = 'toggle',
		name = L["Tooltip"],
		desc = L["Enables tooltips when hovering over the icons."],
		get = get,
		set = set,
		disabled = disabled,
		order = 16,
	},
	'background_color', { -- color option
		type = 'color',
		hasAlpha = true,
		name = L["Background color"],
		desc = L["The background color behind the icons."],
		get = function(info)
			return color_option_get('main_background')
		end,
		set = function(info, r, g, b, a)
			color_option_set('main_background', r, g, b, a)
		end,
		disabled = disabled,
		order = 17,
	},
	'group_timer_spiral', {
		type = 'group',
		name = L["Spiral timer"],
		desc = L["Options relating to the spiral display timer."],
		inline = true,
		order = 18,
		disabled = disabled,
		args = {
			timer_spiral = {
				type = 'toggle',
				name = L["Enabled"],
				desc = L["Shows a cooldown spiral on the totem icons."],
				get = get,
				set = set,
				disabled = disabled,
				order = 1,
			},
			suppress_occ = {
				type = 'toggle',
				name = "Hide countdown number",
				-- name = L["Suppress cooldown numbers"],
				-- desc = L["Try to stop addons from showing cooldown numbers on the spiral timer."],
				get = get,
				set = function(info, value)
					PitBull4.Options.GetLayoutDB(self).suppress_occ = value

					for frame in PitBull4:IterateFramesForUnitID("player") do
						if frame.Totems and frame.Totems.elements then
							for _, element in ipairs(frame.Totems.elements) do
								element.spiral:SetHideCountdownNumbers(value)
								element.spiral.noCooldownCount = value or nil
							end
						end
					end
				end,
				width = 'double',
				disabled = function()
					local db = PitBull4.Options.GetLayoutDB(self)
					return not db.timer_spiral or not db.enabled
				end,
				order = 2,
			},
		},
	},
	'group_timer_text', {
		type = 'group',
		name = L["Text timer"],
		desc = L["Options relating to the text display timer."],
		inline = true,
		order = 19,
		disabled = disabled,
		args = {
			timer_text = {
				type = 'toggle',
				name = L["Enabled"],
				desc = L["Shows the remaining time in as text."],
				get = get,
				set = set,
				order = 1,
				disabled = disabled,
			},
			timer_text_side = {
				type = 'select',
				name = L["Location"],
				desc = L["What location to position the timer text at."],
				values = {
					topinside = L["Top, Inside"],
					topoutside = L["Top, Outside"],
					bottominside = L["Bottom, Inside"],
					bottomoutside = L["Bottom, Outside"],
					leftoutside = L["Left, Outside"],
					rightoutside = L["Right, Outside"],
					middle = L["Middle"],
				},
				get = get,
				set = set,
				disabled = function()
					local db = PitBull4.Options.GetLayoutDB(self)
					return not db.timer_text or not db.enabled
				end,
				order = 3,
			},
			sep = {
				type = "description",
				name = "",
				order = 4,
			},
			timer_text_color = { -- color option
				type = 'color',
				name = L["Color"],
				desc = L["Color of the timer text."],
				hasAlpha = true,
				get = function(info)
					return color_option_get('timer_text')
				end,
				set = function(info, r, g, b, a)
					color_option_set('timer_text', r, g, b, a)
				end,
				order = 5,
				disabled = function()
					local db = PitBull4.Options.GetLayoutDB(self)
					return global_option_get('text_color_per_element') or not db.timer_text or not db.enabled
				end,
			},
			text_color_per_element = { -- global option
				type = 'toggle',
				name = L["Color text by element"],
				get = global_option_get,
				set = global_option_set,
				order = 6,
				disabled = function()
					local db = PitBull4.Options.GetLayoutDB(self)
					return not db.timer_text or not db.enabled
				end,
			},
		}
	},
	'global_notice_header', {
		type = 'header',
		name = L["Did you know?"],
		order = 30,
	},
	'global_notice_description', {
		type = 'description',
		name = L["There are more options for this module in the Modules -> Totems section."],
		order = 31,
	},
	'description_player_only', {
		type = 'description',
		name = "\n"..L["Totems only show for the Player. On all other units the frame will not be there, even when enabled in the layout of the frame."],
		order = 34,
	}
end)

local function get_elements_color_group()
	local function get(info)
		return color_option_get(info, 1,1,1,1 )
	end
	local function set(info, ...)
		color_option_set(info, ...)
	end

	local oo = {}

	oo['colordesc'] = {
		type = 'description',
		name = L["These color definitions will be used by per-element settings that need seperate color info per element."],
		order = 1,
	}

	for i = 1, MAX_TOTEMS do
		oo['slot'..tostring(i)] = {
			type = 'color',
			name = ("[%d] %s"):format(i, get_verbose_slot_name(i)),
			hasAlpha = true,
			get = get,
			set = set,
			arg = i,
			order = 10+i,
			--disabled = getHide,
		}
	end
	return oo
end

local function get_sound_option_group()
	local so = {}
	so['death_sound'] = {
		type = 'toggle',
		width = 'full',
		name = L["Totemsounds"],
		desc = L["This plays a sound file when a totem expires or gets destroyed. Individual sounds can be set per element."],
		get = global_option_get,
		set = global_option_set,
		order = 1,
	}
	if LibSharedMedia then
		for i = 1, MAX_TOTEMS do
			so["sound_slot"..tostring(i)] = {
				name = ("[%d] %s"):format(i, get_verbose_slot_name(i)),
				type = 'select',
				width = 'double',
				values = function(info)
					return LibSharedMedia:HashTable("sound")
				end,
				get = function(info)
					local selected = global_option_get(info)
					local available = LibSharedMedia:HashTable("sound")
					if available and available[selected] then return selected end
					if available then return next(available) end
					return nil
				end,
				set = global_option_set,
				arg = i,
				disabled = function() return not global_option_get('death_sound') end,
				order = 10 + i,
			}
		end
	else
		so['no_libsharedmedia_sound_header'] = {
			type = 'header',
			name = L["No LibSharedMedia detected"],
			order = 2,
		}
		so['no_libsharedmedia_sound_description'] = {
			type = 'description',
			name = L["You do not appear to have any addon installed that uses LibSharedMedia. If you want to select which sounds are used it is recommended that you install at least the 'SharedMedia' addon. (Don't install the 'LibSharedMedia' library yourself.)"],
			order = 3,
		}
	end
	return so
end

PitBull4_Totems:SetGlobalOptionsFunction(function(self)
	return 'layout_notice_header', {
		type = 'header',
		name = L["Did you know?"],
		order = 128,
		width = 'full',
	},
	'layout_notice_description', {
		type = 'description',
		name = L["There are more options for this module in the Layout editor -> Indicators -> Totems section."],
		order = 129,
		width = 'full',
	},
	'group_pulse', {
		type = 'group',
		name = L["Pulsing"],
		desc = L["Options related to the pulsing visualisation."],
		order = 111,
		inline = true,
		args = {
			expiry_pulse = {
				type = 'toggle',
				width = 'full',
				name = L["Expiry pulse"],
				desc = L["Causes the icon to pulse in the last few seconds of its lifetime."],
				get = global_option_get,
				set = global_option_set,
				order = 10,
			},
			expiry_pulse_time = {
				type = 'range',
				width = 'double',
				name = L["Expiry time"],
				desc = L["Pulse for this many seconds before the totem runs out."],
				min = 0.5,
				max = 60,
				step = 0.5,
				get = global_option_get,
				set = global_option_set,
				order = 11,
				disabled = function() return not global_option_get('expiry_pulse') end
			},
		},
	},
	'group_totem_sound', {
		type = 'group',
		name = L["Sounds"],
		desc = L["Options relating to sound effects on totem events."],
		order = 114,
		inline = true,
		args = get_sound_option_group(),
	}
end)

PitBull4_Totems:SetColorOptionsFunction(function(self)
	local function get(info)
		local id = info[#info]
		return unpack(self.db.profile.global.colors[id])
	end
	local function set(info, r, g, b, a)
		local id = info[#info]
		self.db.profile.global.colors[id] = {r, g, b, a}
		self:UpdateAll()
	end
	return 'color_group_frames', {
		type = 'group',
		name = L["Backgrounds"],
		inline = true,
		args = {
			main_background = { -- color option
				type = 'color',
				name = L["Main background"],
				desc = L["Sets the color and transparency of the background of the timers."],
				hasAlpha = true,
				get = get,
				set = set,
				width = 'full',
				order = 1
			},
		}
	},
	'color_group_icon_border', {
		type = 'group',
		name = L["Borders"],
		inline = true,
		args = {
			totem_border = { -- color option
				type = 'color',
				name = L["Icon"],
				desc = L["Sets the color of the individual iconborders."],
				hasAlpha = true,
				get = get,
				set = set,
				order = 1,
				disabled = function() return global_option_get('totem_borders_per_element') end
			},
			totem_borders_per_element = { -- global option
				type = 'toggle',
				name = L["Color icon by element"],
				get = global_option_get,
				set = global_option_set,
				order = 2,
			},
		}
	},
	'color_group_timer_text', {
		type = 'group',
		name = L["Text timer"],
		inline = true,
		args = {
			timer_text = { -- color option
				type = 'color',
				name = L["Text"],
				desc = L["Color of the timer text."],
				hasAlpha = true,
				get = get,
				set = set,
				order = 1,
				disabled = function() return global_option_get('text_color_per_element') end,
			},
			text_color_per_element = { --global option
				type = 'toggle',
				name = L["Color text by element"],
				get = global_option_get,
				set = global_option_set,
				order = 2,
			},
		}
	},
	'color_group_elements', {
		type = 'group',
		name = L["Elements"],
		inline = true,
		args = get_elements_color_group(),
	}, function(info)
		local db = self.db.profile.global
		for key, value in next, COLOR_DEFAULTS do
			for i = 1, #value do
				db.colors[key][i] = value[i]
			end
		end
		db.totem_borders_per_element = true
		db.text_color_per_element = false
		self:UpdateAll()
	end
end)
