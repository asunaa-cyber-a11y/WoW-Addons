local _G = _G
local PitBull4 = _G.PitBull4
local L = PitBull4.L

local EPSILON = 1e-5

local CURRENT_BAR_PROVIDER_ID = {}
local player_class = UnitClassBase("player")

--- Return the DB dictionary for the current text for the current layout selected in the options frame.
-- BarProvider modules should be calling this and manipulating data within it.
-- @param module the bar_provider module
-- @usage local db = PitBull.Options.GetTextLayoutDB(MyModule); db.some_option = "something"
-- @return the DB dictionary for the current text
function PitBull4.Options.GetBarLayoutDB(module)
	local bar_id = CURRENT_BAR_PROVIDER_ID[module.id]
	if not bar_id then
		return
	end

	return rawget(PitBull4.Options.GetLayoutDB(module).elements, bar_id)
end

function PitBull4.Options.get_layout_editor_bar_options()
	local GetLayoutDB = PitBull4.Options.GetLayoutDB
	local UpdateFrames = PitBull4.Options.UpdateFrames

	local options = {
		name = L["Bars"],
		desc = L["Status bars graphically display a value from 0% to 100%."],
		type = 'group',
		childGroups = "tab",
		args = {}
	}

	local LibSharedMedia = LibStub("LibSharedMedia-3.0", true)

	options.args.general = {
		type = 'group',
		name = L["General"],
		desc = L["Options that apply to all status bars."],
		order = 1,
		args = {}
	}

	options.args.general.args.texture = {
		type = 'select',
		name = L["Default texture"],
		desc = L["The texture of status bars, unless overridden."] .. "\n" .. L["If you want more textures, you should install the addon 'SharedMedia'."],
		order = 1,
		get = function(info)
			return GetLayoutDB(false).bar_texture
		end,
		set = function(info, value)
			GetLayoutDB(false).bar_texture = value

			UpdateFrames()
		end,
		values = function(info)
			return PitBull4.Options.GetMediaValues("statusbar")
		end,
		itemControl = "PitBull4-Item-Statusbar",
		hidden = function(info)
			return not LibSharedMedia
		end,
	}

	options.args.general.args.spacing = {
		type = 'range',
		name = L["Spacing"],
		desc = L["Spacing in pixels between bars."],
		order = 2,
		softMin = -10,
		softMax = 10,
		step = 1,
		get = function(info)
			return GetLayoutDB(false).bar_spacing
		end,
		set = function(info, value)
			GetLayoutDB(false).bar_spacing = value

			UpdateFrames()
		end,
	}

	options.args.general.args.padding = {
		type = 'range',
		name = L["Padding"],
		desc = L["Padding in pixels between bars and the sides of the unit frame."],
		order = 3,
		softMin = 0,
		softMax = 10,
		step = 1,
		get = function(info)
			return GetLayoutDB(false).bar_padding
		end,
		set = function(info, value)
			GetLayoutDB(false).bar_padding = value

			UpdateFrames()
		end,
	}

	-- Swing timer sub-tabs are one level deeper than regular bar groups.
	local function bar_module_index(info)
		return info[3] == "swing_timers" and 4 or 3
	end

	local function bar_info_depth(info)
		return #info - (bar_module_index(info) - 3)
	end

	options.args.swing_timers = {
		type = "group",
		name = "Swing timers",
		desc = "Configure main-hand and off-hand swing timers.",
		hidden = function()
			for _, group in pairs(options.args.swing_timers.args) do
				if not group.hidden() then return false end
			end
			return true
		end,
		order = 2,
		childGroups = "tab",
		args = {},
	}

	local enable_option = {
		type = 'toggle',
		name = L["Enable"],
		desc = function(info)
			if bar_info_depth(info) == 4 then
				return L["Enable this status bar."]
			else
				return L["Enable this status bar provider."]
			end
		end,
		order = 1,
		get = function(info)
			return GetLayoutDB(info[bar_module_index(info)]).enabled
		end,
		set = function(info, value)
			GetLayoutDB(info[bar_module_index(info)]).enabled = value

			UpdateFrames()
		end,
	}

	local function get_current_layout_db(info)
		if bar_info_depth(info) == 4 then
			return GetLayoutDB(info[bar_module_index(info)])
		else
			assert(bar_info_depth(info) == 5)
			local bar_id = CURRENT_BAR_PROVIDER_ID[info[bar_module_index(info)]]
			if not bar_id then
				return nil
			end
			return rawget(GetLayoutDB(info[bar_module_index(info)]).elements, bar_id)
		end
	end

	local bar_args = {}

	local disabled = function(info)
		return not GetLayoutDB(info[bar_module_index(info)]).enabled or not get_current_layout_db(info)
	end

	bar_args.remove = {
		type = 'execute',
		name = L["Remove"],
		desc = L["Remove this status bar."],
		confirm = true,
		confirmText = L["Are you sure you want to remove this status bar?"],
		order = 1.5,
		func = function(info, value)
			local id = info[bar_module_index(info)]
			local bars = GetLayoutDB(id).elements
			local bar_id = CURRENT_BAR_PROVIDER_ID[id]
			if bar_id then
				bars[bar_id] = nil
			end
			CURRENT_BAR_PROVIDER_ID[id] = next(bars)

			UpdateFrames()
		end,
		hidden = function(info)
			return bar_info_depth(info) ~= 5
		end,
		disabled = disabled,
	}

	local function bar_name_validate(info, value)
		if value:len() < 3 then
			return L["Must be at least 3 characters long."]
		end

		local value_lower = value:lower()

		for name in pairs(GetLayoutDB(info[bar_module_index(info)]).elements) do
			if value_lower == name:lower() then
				return L["'%s' is already a text."]:format(value)
			end
		end

		return true
	end

	bar_args.name = {
		type = 'input',
		name = L["Name"],
		order = 1.75,
		get = function(info)
			local id = info[bar_module_index(info)]
			local bar_id = CURRENT_BAR_PROVIDER_ID[id]
			return bar_id or ""
		end,
		set = function(info, value)
			local id = info[bar_module_index(info)]
			local bar_id = CURRENT_BAR_PROVIDER_ID[id]

			local bars = GetLayoutDB(id).elements

			bars[value] = rawget(bars, bar_id)
			if bar_id then
				bars[bar_id] = nil
			end
			CURRENT_BAR_PROVIDER_ID[id] = value

			UpdateFrames()
		end,
		hidden = function(info)
			return bar_info_depth(info) ~= 5
		end,
		disabled = disabled,
		validate = bar_name_validate
	}

	bar_args.side = {
		type = 'select',
		name = L["Side"],
		desc = L["Which side of the unit frame to place the status bar on. Note: For the left and right sides, your bar will be vertical rather than horizontal."],
		order = 2,
		get = function(info)
			local db = get_current_layout_db(info)
			return db and db.side
		end,
		set = function(info, value)
			get_current_layout_db(info).side = value

			UpdateFrames()
		end,
		values = {
			center = L["Center"],
			left = L["Left"],
			right = L["Right"],
		},
		disabled = disabled,
	}

	bar_args.position = {
		type = 'select',
		name = L["Position"],
		desc = L["Where to place the bar in relation to other bars on the frame."],
		order = 3,
		values = function(info)
			local db = get_current_layout_db(info)
			if not db then
				return {}
			end
			local side = db.side
			local t = {}
			local sort = {}
			for other_id, other_module in PitBull4:IterateModulesOfType("bar", "secret_bar", "indicator") do
				local other_db = GetLayoutDB(other_id)
				if side == other_db.side and other_db.enabled then
					local position = other_db.position
					while t[position] do
						position = position + EPSILON
						other_db.position = position
					end
					t[position] = other_module.name
					sort[#sort+1] = position
				end
			end
			for other_id, other_module in PitBull4:IterateModulesOfType("bar_provider") do
				local other_db = GetLayoutDB(other_id)
				if other_db.enabled then
					for name, bar_db in pairs(other_db.elements) do
						if side == bar_db.side then
							local position = bar_db.position
							while t[position] do
								position = position + EPSILON
								bar_db.position = position
							end
							t[position] = ("%s: %s"):format(other_module.name, name)
							sort[#sort+1] = position
						end
					end
				end
			end
			table.sort(sort)
			local sort_reverse = {}
			for k, v in pairs(sort) do
				sort_reverse[v] = k
			end
			for position, name in pairs(t) do
				t[position] = ("%d. %s"):format(sort_reverse[position], name)
			end
			return t
		end,
		get = function(info)
			local db = get_current_layout_db(info)
			return db and db.position
		end,
		set = function(info, new_position)
			local id = info[bar_module_index(info)]
			local db = get_current_layout_db(info)

			local id_to_position = {}
			local bars = {}

			local old_position = db.position

			for other_id, other_module in PitBull4:IterateModulesOfType("bar", "secret_bar", "indicator", true) do
				local other_db = GetLayoutDB(other_id)
				if other_db.side then
					id_to_position[other_id] = other_db.position
					bars[#bars+1] = other_id
				end
			end

			for other_id, other_module in PitBull4:IterateModulesOfType("bar_provider", true) do
				for name, bar_db in pairs(GetLayoutDB(other_id).elements) do
					local joined_id = other_id .. ";" .. name
					id_to_position[joined_id] = bar_db.position
					bars[#bars+1] = joined_id
				end
			end

			local current_id = id
			if CURRENT_BAR_PROVIDER_ID[id] then
				current_id = current_id .. ";" .. CURRENT_BAR_PROVIDER_ID[id]
			end
			for bar_id, other_position in pairs(id_to_position) do
				if bar_id == current_id then
					id_to_position[bar_id] = new_position
				elseif other_position >= old_position and other_position <= new_position then
					id_to_position[bar_id] = other_position - 1
				elseif other_position <= old_position and other_position >= new_position then
					id_to_position[bar_id] = other_position + 1
				end
			end

			table.sort(bars, function(alpha, bravo)
				return id_to_position[alpha] < id_to_position[bravo]
			end)

			for position, bar_id in ipairs(bars) do
				if bar_id:match(";") then
					local module_id, name = (";"):split(bar_id, 2)
					local bar_db = rawget(GetLayoutDB(module_id).elements, name)
					if bar_db then
						bar_db.position = position
					end
				else
					GetLayoutDB(bar_id).position = position
				end
			end

			UpdateFrames()
		end,
		disabled = disabled,
	}

	bar_args.texture = {
		type = 'select',
		name = L["Texture"],
		desc = L["What texture the status bar should use."] .. "\n" .. L["If you want more textures, you should install the addon 'SharedMedia'."],
		order = 4,
		get = function(info)
			local db = get_current_layout_db(info)
			return db and db.texture or GetLayoutDB(false).bar_texture
		end,
		set = function(info, value)
			local default = GetLayoutDB(false).bar_texture
			if value == default then
				value = nil
			end
			get_current_layout_db(info).texture = value

			UpdateFrames()
		end,
		values = function(info)
			return PitBull4.Options.GetMediaValues("statusbar")
		end,
		itemControl = "PitBull4-Item-Statusbar",
		disabled = disabled,
		hidden = function(info)
			return not LibSharedMedia
		end,
	}

	bar_args.size = {
		type = 'range',
		name = function(info)
			local db = get_current_layout_db(info)
			if not db or db.side == "center" then
				return L["Height"]
			else
				return L["Width"]
			end
		end,
		desc = function(info)
			local db = get_current_layout_db(info)
			if not db or db.side == "center" then
				return L["How tall the bar should be in relation to other bars."]
			else
				return L["How wide the bar should be in relation to other bars."]
			end
		end,
		order = 5,
		get = function(info)
			local db = get_current_layout_db(info)
			return db and db.size or 2
		end,
		set = function(info, value)
			get_current_layout_db(info).size = value

			UpdateFrames()
		end,
		softMin = 1,
		softMax = 12,
		step = 1,
		disabled = disabled,
	}

	bar_args.deficit = {
		type = 'toggle',
		name = L["Deficit"],
		desc = L["Drain the bar instead of filling it."],
		order = 6,
		get = function(info)
			local db = get_current_layout_db(info)
			return db and db.deficit
		end,
		set = function(info, value)
			get_current_layout_db(info).deficit = value

			UpdateFrames()
		end,
		hidden = function(info)
			local module_index = bar_module_index(info)
			local module = PitBull4.modules[info[module_index]]
			return module.module_type == "secret_bar"
		end,
		disabled = disabled,
	}

	bar_args.reverse = {
		type = 'toggle',
		name = L["Reverse"],
		desc = L["Reverse the direction of the bar, filling from right-to-left instead of left-to-right."],
		order = 7,
		get = function(info)
			local db = get_current_layout_db(info)
			return db and db.reverse
		end,
		set = function(info, value)
			get_current_layout_db(info).reverse = value

			UpdateFrames()
		end,
		disabled = disabled,
	}

	bar_args.alpha = {
		type = 'range',
		name = L["Full opacity"],
		desc = L["How opaque the full section of the bar is."],
		order = 8,
		get = function(info)
			local db = get_current_layout_db(info)
			return db and db.alpha or 1
		end,
		set = function(info, value)
			get_current_layout_db(info).alpha = value

			UpdateFrames()
		end,
		min = 0,
		max = 1,
		step = 0.01,
		bigStep = 0.05,
		isPercent = true,
		disabled = disabled,
	}

	bar_args.background_alpha = {
		type = 'range',
		name = L["Empty opacity"],
		desc = L["How opaque the empty section of the bar is."],
		order = 9,
		get = function(info)
			local db = get_current_layout_db(info)
			return db and db.background_alpha or 1
		end,
		set = function(info, value)
			get_current_layout_db(info).background_alpha = value

			UpdateFrames()
		end,
		min = 0,
		max = 1,
		step = 0.01,
		bigStep = 0.05,
		isPercent = true,
		disabled = disabled,
	}

	bar_args.animated = {
		type = 'toggle',
		name = L["Animate"],
		desc = L["Animate bar changes."],
		order = 10,
		get = function(info)
			local db = get_current_layout_db(info)
			return db and db.animated
		end,
		set = function(info, value)
			get_current_layout_db(info).animated = value

			UpdateFrames()
		end,
		hidden = function(info)
			local module_index = bar_module_index(info)
			local module = PitBull4.modules[info[module_index]]
			return not module.allow_animations
		end,
		disabled = disabled,
	}

	bar_args.fade = {
		type = 'toggle',
		name = L["Fade"],
		desc = L["Fade the bar changes."],
		order = 11,
		get = function(info)
			local db = get_current_layout_db(info)
			return db and db.fade
		end,
		set = function(info, value)
			get_current_layout_db(info).fade = value

			UpdateFrames()
		end,
		hidden = function(info)
			local module_index = bar_module_index(info)
			local module = PitBull4.modules[info[module_index]]
			return module.module_type == "secret_bar" or not module.allow_animations
		end,
		disabled = disabled,
	}

	bar_args.anim_duration = {
		type = 'range',
		name = L["Animation duration"],
		desc = L["Time in seconds that the animation and/or fade takes to play."],
		order = 12,
		get = function(info)
			local db = get_current_layout_db(info)
			return db and db.anim_duration
		end,
		set = function(info, value)
			get_current_layout_db(info).anim_duration = value

			UpdateFrames()
		end,
		hidden = function(info)
			local module_index = bar_module_index(info)
			local module = PitBull4.modules[info[module_index]]
			local db = get_current_layout_db(info)
			return module.module_type == "secret_bar" or not module.allow_animations or not(db.fade or db.animated)
		end,
		min = 0.1,
		max = 1,
		step = 0.1,
		bigStep = 0.2,
		disabled = disabled,
	}

	bar_args.color_by_class = {
		type = 'toggle',
		name = L["Color by class"],
		desc = L["Color the bar by unit class"],
		order = -60,
		get = function(info)
			return get_current_layout_db(info).color_by_class
		end,
		set = function(info, value)
			get_current_layout_db(info).color_by_class = value

			UpdateFrames()
		end,
		disabled = disabled,
	}

	bar_args.color_pvp_by_class = {
		type = 'toggle',
		name = L["Color PvP by class"],
		desc = L["Color the bar for PvP enemies by unit class."],
		order = -59,
		get = function(info)
			return get_current_layout_db(info).color_pvp_by_class
		end,
		set = function(info, value)
			get_current_layout_db(info).color_pvp_by_class = value

			UpdateFrames()
		end,
		disabled = disabled,
	}

	bar_args.hostility_color = {
		type = 'toggle',
		name = L["Color by hostility"],
		desc = L["Color the bar by hostility for player characters.  Note that color by class takes precedence over this."],
		order = -58,
		get = function(info)
			return get_current_layout_db(info).hostility_color
		end,
		set = function(info, value)
			get_current_layout_db(info).hostility_color = value

			UpdateFrames()
		end,
		disabled = disabled,
	}

	bar_args.hostility_color_npcs = {
		type = 'toggle',
		name = L["Color NPCs by hostility"],
		desc = L["Color the bar by hostility for NPCs."],
		order = -57,
		get = function(info)
			return get_current_layout_db(info).hostility_color_npcs
		end,
		set = function(info, value)
			get_current_layout_db(info).hostility_color_npcs = value

			UpdateFrames()
		end,
		disabled = disabled,
	}

	bar_args.toggle_custom_color = {
		type = 'toggle',
		name = L["Custom color"],
		desc = L["Whether to override the color and use a custom one."],
		order = -40,
		get = function(info)
			local db = get_current_layout_db(info)
			return db and not not db.custom_color
		end,
		set = function(info, value)
			if value then
				get_current_layout_db(info).custom_color = { 0.75, 0.75, 0.75, 1 }
			else
				get_current_layout_db(info).custom_color = nil
			end

			UpdateFrames()
		end,
		disabled = disabled,
	}

	bar_args.custom_color = {
		type = 'color',
		name = L["Custom color"],
		desc = L["What color to override the bar with."],
		order = -39,
		get = function(info)
			return unpack(get_current_layout_db(info).custom_color)
		end,
		set = function(info, r, g, b, a)
			local color = get_current_layout_db(info).custom_color
			color[1], color[2], color[3], color[4] = r, g, b, a

			UpdateFrames()
		end,
		hidden = function(info)
			local db = get_current_layout_db(info)
			return not db or not db.custom_color
		end,
		disabled = disabled,
	}

	bar_args.toggle_custom_background = {
		type = 'toggle',
		name = L["Custom background"],
		desc = L["Whether to override the background color and use a custom one."],
		order = -20,
		get = function(info)
			local db = get_current_layout_db(info)
			return db and not not db.custom_background
		end,
		set = function(info, value)
			if value then
				get_current_layout_db(info).custom_background = { 0.31, 0.31, 0.31, 1 }
			else
				get_current_layout_db(info).custom_background = nil
			end

			UpdateFrames()
		end,
		disabled = disabled,
	}

	bar_args.background_texture_mode = {
		type = 'select',
		name = "Background texture",
		desc = "Choose a separate texture for the empty portion of this bar.",
		order = -18.9,
		values = function()
			local values = { same = "Same as foreground", solid = "Solid color" }
			if LibSharedMedia then values.custom = "Custom texture" end
			return values
		end,
		get = function(info)
			local db = get_current_layout_db(info)
			return db and db.background_texture_mode or "same"
		end,
		set = function(info, value)
			get_current_layout_db(info).background_texture_mode = value
			UpdateFrames()
		end,
		disabled = disabled,
	}
	bar_args.background_texture = {
		type = 'select',
		name = "Custom background texture",
		order = -18.8,
		values = function() return PitBull4.Options.GetMediaValues("statusbar") end,
		itemControl = "PitBull4-Item-Statusbar",
		get = function(info)
			local db = get_current_layout_db(info)
			return db and db.background_texture or "Blizzard"
		end,
		set = function(info, value)
			get_current_layout_db(info).background_texture = value
			UpdateFrames()
		end,
		hidden = function(info)
			local db = get_current_layout_db(info)
			return not LibSharedMedia or not db or db.background_texture_mode ~= "custom"
		end,
		disabled = disabled,
	}

	bar_args.custom_background = {
		type = 'color',
		name = L["Custom background"],
		desc = L["What background color to override the bar with."],
		order = -19,
		get = function(info)
			return unpack(get_current_layout_db(info).custom_background)
		end,
		set = function(info, r, g, b, a)
			local color = get_current_layout_db(info).custom_background
			color[1], color[2], color[3], color[4] = r, g, b, a

			UpdateFrames()
		end,
		hidden = function(info)
			local db = get_current_layout_db(info)
			return not db or not db.custom_background
		end,
		disabled = disabled,
	}

	local layout_functions = PitBull4.Options.layout_functions

	local function table_with_size(...)
		return { ... }, select('#', ...)
	end

	function PitBull4.Options.layout_editor_bar_handle_module_load(module)
		local id = module.id
		local args = {}
		args.enable = enable_option
		for k, v in pairs(bar_args) do
			args[k] = v
		end
		if module.module_type == "bar" or module.module_type == "secret_bar" then
			args.appearance_header = { type = "header", name = "Bar appearance", order = 180 }
			local function appearance_option(key, name, min, max, order)
				return {
					type = "range", name = name, order = order,
					desc = "Adjust the bar tint. Protected colors are rendered unchanged.",
					min = min, max = max, step = 0.05, isPercent = true,
					get = function() return GetLayoutDB(module)[key] or 1 end,
					set = function(info, value) GetLayoutDB(module)[key] = value; UpdateFrames() end,
					disabled = disabled,
				}
			end
			args.appearance_brightness = appearance_option("appearance_brightness", "Brightness", 0.5, 2, 181)
			args.appearance_saturation = appearance_option("appearance_saturation", "Saturation", 0, 2, 182)
			args.appearance_contrast = appearance_option("appearance_contrast", "Contrast", 0.5, 1.5, 183)
			args.appearance_reset = { type = "execute", name = "Reset bar appearance", order = 184,
				disabled = disabled, func = function()
					local db = GetLayoutDB(module)
					db.appearance_brightness, db.appearance_saturation, db.appearance_contrast = 1, 1, 1
					UpdateFrames()
				end }
		end
		if id == "CastBar" then

            args.school_header = {type="header", name="Spell school colors", order=230}
            args.school_toggle = {type="toggle", name="Color by spell school", desc="Uses known spell IDs and localized rank names when the spell identity is public. Unknown or protected casts use normal cast colors. The configuration preview shows Shadow.", order=231, get=function() return not not GetLayoutDB(module).color_by_spell_school end, set=function(_,v) GetLayoutDB(module).color_by_spell_school=v; UpdateFrames() end}
            args.school_override = {type="toggle", name="Keep non-interruptible color", desc="When enabled, non-interruptible casts use their normal warning color instead of the school color. Disable to prioritize school colors for recognized casts.", order=232, get=function() return GetLayoutDB(module).school_interrupt_override ~= false end, set=function(_,v) GetLayoutDB(module).school_interrupt_override=v; UpdateFrames() end}
            args.school_1 = {type="color", name="Physical", order=233, get=function() local db=GetLayoutDB(module); return unpack((db.spell_school_colors and db.spell_school_colors[1]) or {199/255, 166/255, 107/255}) end, set=function(_,r,g,b) local db=GetLayoutDB(module); db.spell_school_colors=db.spell_school_colors or {}; db.spell_school_colors[1]={r,g,b}; UpdateFrames() end}
            args.school_2 = {type="color", name="Holy", order=234, get=function() local db=GetLayoutDB(module); return unpack((db.spell_school_colors and db.spell_school_colors[2]) or {255/255, 252/255, 0/255}) end, set=function(_,r,g,b) local db=GetLayoutDB(module); db.spell_school_colors=db.spell_school_colors or {}; db.spell_school_colors[2]={r,g,b}; UpdateFrames() end}
            args.school_4 = {type="color", name="Fire", order=235, get=function() local db=GetLayoutDB(module); return unpack((db.spell_school_colors and db.spell_school_colors[4]) or {255/255, 69/255, 0/255}) end, set=function(_,r,g,b) local db=GetLayoutDB(module); db.spell_school_colors=db.spell_school_colors or {}; db.spell_school_colors[4]={r,g,b}; UpdateFrames() end}
            args.school_8 = {type="color", name="Nature", order=236, get=function() local db=GetLayoutDB(module); return unpack((db.spell_school_colors and db.spell_school_colors[8]) or {69/255, 209/255, 59/255}) end, set=function(_,r,g,b) local db=GetLayoutDB(module); db.spell_school_colors=db.spell_school_colors or {}; db.spell_school_colors[8]={r,g,b}; UpdateFrames() end}
            args.school_16 = {type="color", name="Frost", order=237, get=function() local db=GetLayoutDB(module); return unpack((db.spell_school_colors and db.spell_school_colors[16]) or {0/255, 206/255, 209/255}) end, set=function(_,r,g,b) local db=GetLayoutDB(module); db.spell_school_colors=db.spell_school_colors or {}; db.spell_school_colors[16]={r,g,b}; UpdateFrames() end}
            args.school_32 = {type="color", name="Shadow", order=238, get=function() local db=GetLayoutDB(module); return unpack((db.spell_school_colors and db.spell_school_colors[32]) or {145/255, 69/255, 214/255}) end, set=function(_,r,g,b) local db=GetLayoutDB(module); db.spell_school_colors=db.spell_school_colors or {}; db.spell_school_colors[32]={r,g,b}; UpdateFrames() end}
            args.school_64 = {type="color", name="Arcane", order=239, get=function() local db=GetLayoutDB(module); return unpack((db.spell_school_colors and db.spell_school_colors[64]) or {175/255, 226/255, 255/255}) end, set=function(_,r,g,b) local db=GetLayoutDB(module); db.spell_school_colors=db.spell_school_colors or {}; db.spell_school_colors[64]={r,g,b}; UpdateFrames() end}
            args.school_reset = {type="execute", name="Reset spell school colors", order=240, func=function() GetLayoutDB(module).spell_school_colors=nil; UpdateFrames() end}

			args.detached_icon_header = { type = "header", name = "Cast bar icon", order = 210 }
			local function icon_disabled(info)
				local db = GetLayoutDB(module)
				return disabled(info) or not db.show_icon or not db.detached_icon
			end
			args.detached_icon = { type = "toggle", name = "Detach icon", order = 211,
				get = function() return not not GetLayoutDB(module).detached_icon end,
				set = function(info, value) GetLayoutDB(module).detached_icon = value; UpdateFrames() end,
				disabled = function(info) return disabled(info) or not GetLayoutDB(module).show_icon end }
			args.detached_icon_side = { type = "select", name = "Detached icon position", order = 212,
				values = { left = L["Left"], right = L["Right"] }, disabled = icon_disabled,
				get = function() return GetLayoutDB(module).detached_icon_side or "left" end,
				set = function(info, value) GetLayoutDB(module).detached_icon_side = value; UpdateFrames() end }
			local function icon_range(key, name, default, min, max, order)
				return { type = "range", name = name, min = min, max = max, step = 1, order = order,
					disabled = icon_disabled, get = function() return GetLayoutDB(module)[key] or default end,
					set = function(info, value) GetLayoutDB(module)[key] = value; UpdateFrames() end }
			end
			args.detached_icon_size = icon_range("detached_icon_size", "Icon size", 32, 4, 200, 213)
			args.detached_icon_x = icon_range("detached_icon_x", "Icon horizontal offset", 0, -3000, 3000, 214)
			args.detached_icon_y = icon_range("detached_icon_y", "Icon vertical offset", 0, -2000, 2000, 215)
			args.detached_icon_reset = { type = "execute", name = "Reset icon position", order = 216, disabled = icon_disabled,
				func = function() local db = GetLayoutDB(module); db.detached_icon_side = "left";
					db.detached_icon_size = 32; db.detached_icon_x = 0; db.detached_icon_y = 0; UpdateFrames() end }
			args.detach_header = { type = "header", name = "Detached cast bar", order = 190 }
			args.detached_cast = { type = "toggle", name = "Detach cast bar", order = 191,
				desc = "Position singleton cast bars independently of their unit frame. Use separate layouts for separate positions.",
				get = function() return not not GetLayoutDB(module).detached_cast end,
				set = function(info, value) GetLayoutDB(module).detached_cast = value; UpdateFrames() end,
				disabled = disabled }
			local function detached_option(key, name, default, min, max, order)
				return { type = "range", name = name, min = min, max = max, step = 1, order = order,
					get = function() return GetLayoutDB(module)[key] or default end,
					set = function(info, value) GetLayoutDB(module)[key] = value; UpdateFrames() end,
					disabled = function(info) return disabled(info) or not GetLayoutDB(module).detached_cast end }
			end
			args.detached_cast_width = detached_option("detached_cast_width", "Width", 240, 20, 1000, 192)
			args.detached_cast_height = detached_option("detached_cast_height", "Height", 20, 4, 200, 193)
			local points = { TOP = L["Top"], BOTTOM = L["Bottom"], LEFT = L["Left"], RIGHT = L["Right"],
				TOPLEFT = L["Top-left"], TOPRIGHT = L["Top-right"], BOTTOMLEFT = L["Bottom-left"],
				BOTTOMRIGHT = L["Bottom-right"], CENTER = L["Center"] }
			local function detach_disabled(info) return disabled(info) or not GetLayoutDB(module).detached_cast end
			local function point_option(key, name, order)
				return { type = "select", name = name, order = order, values = points, disabled = detach_disabled,
					get = function() return GetLayoutDB(module)[key] or "CENTER" end,
					set = function(info, value) GetLayoutDB(module)[key] = value; UpdateFrames() end }
			end
			args.detached_cast_anchor = point_option("detached_cast_anchor", L["Anchor point"], 194)
			args.detached_cast_relative_to = { type = "select", name = L["Relative to"], order = 195, width = "double", disabled = detach_disabled,
				values = function()
					local t = { ["0"] = L["Game window"], self = "Own unit frame", ["~"] = L["Custom"] }
					for name, db in pairs(PitBull4.db.profile.units) do if db.enabled then t["S"..name] = name end end
					for name, db in pairs(PitBull4.db.profile.groups) do if db.enabled then
						t["g"..name] = name .. " " .. L["(entire group)"]
						t["f"..name] = name .. " " .. L["(first frame)"]
					end end
					local current = GetLayoutDB(module).detached_cast_relative_to
					if current and current:sub(1,1) ~= "~" and not t[current] then t[current] = current .. " (unavailable)" end
					return t
				end,
				get = function() local v = GetLayoutDB(module).detached_cast_relative_to or "0"; return v:sub(1,1) == "~" and "~" or v end,
				set = function(info, value) GetLayoutDB(module).detached_cast_relative_to = value; UpdateFrames() end }
			args.detached_cast_custom = { type = "input", name = L["Custom relative to"], order = 196, disabled = detach_disabled,
				hidden = function() return (GetLayoutDB(module).detached_cast_relative_to or "0"):sub(1,1) ~= "~" end,
				get = function() return (GetLayoutDB(module).detached_cast_relative_to or "~"):sub(2) end,
				set = function(info, value) GetLayoutDB(module).detached_cast_relative_to = "~"..value; UpdateFrames() end }
			args.detached_cast_relative_point = point_option("detached_cast_relative_point", L["Relative point"], 197)
			args.detached_cast_x = detached_option("detached_cast_x", "Horizontal offset", 0, -3000, 3000, 198)
			args.detached_cast_y = detached_option("detached_cast_y", "Vertical offset", -180, -2000, 2000, 199)
			args.detached_cast_reset = { type = "execute", name = "Reset detached position", order = 200, disabled = detach_disabled,
				func = function() local db = GetLayoutDB(module); db.detached_cast_x = 0; db.detached_cast_y = -180;
					db.detached_cast_anchor = "CENTER"; db.detached_cast_relative_point = "CENTER"; db.detached_cast_relative_to = "0"; UpdateFrames() end }
		end
		if id == "PowerBar" then
            local function RefreshDetachedPower()
                UpdateFrames()
                if InCombatLockdown() then return end
                local layout = PitBull4.Options.GetCurrentLayout()
                for frame in PitBull4:IterateFramesForLayout(layout, true) do
                    if frame.is_singleton and frame.PowerBar and frame.layout_db and frame.classification_db then
                        frame:UpdateLayout(true)
                    end
                end
            end
			args.detach_header = { type = "header", name = "Detached power bar", order = 190 }
			args.detached_power = { type = "toggle", name = "Detach power bar", order = 191,
				desc = "Position singleton power bars independently of their unit frame. Use separate layouts for separate positions.",
				get = function() return not not GetLayoutDB(module).detached_power end,
				set = function(info, value) GetLayoutDB(module).detached_power = value; RefreshDetachedPower() end,
				disabled = disabled }
			local function detached_option(key, name, default, min, max, order)
				return { type = "range", name = name, min = min, max = max, step = 1, order = order,
					get = function() return GetLayoutDB(module)[key] or default end,
					set = function(info, value) GetLayoutDB(module)[key] = value; RefreshDetachedPower() end,
					disabled = function(info) return disabled(info) or not GetLayoutDB(module).detached_power end }
			end
			args.detached_power_width = detached_option("detached_power_width", "Width", 240, 20, 1000, 192)
			args.detached_power_height = detached_option("detached_power_height", "Height", 20, 4, 200, 193)
			local points = { TOP = L["Top"], BOTTOM = L["Bottom"], LEFT = L["Left"], RIGHT = L["Right"],
				TOPLEFT = L["Top-left"], TOPRIGHT = L["Top-right"], BOTTOMLEFT = L["Bottom-left"],
				BOTTOMRIGHT = L["Bottom-right"], CENTER = L["Center"] }
			local function detach_disabled(info) return disabled(info) or not GetLayoutDB(module).detached_power end
			local function point_option(key, name, order)
				return { type = "select", name = name, order = order, values = points, disabled = detach_disabled,
					get = function() return GetLayoutDB(module)[key] or "CENTER" end,
					set = function(info, value) GetLayoutDB(module)[key] = value; RefreshDetachedPower() end }
			end
			args.detached_power_anchor = point_option("detached_power_anchor", L["Anchor point"], 194)
			args.detached_power_relative_to = { type = "select", name = L["Relative to"], order = 195, width = "double", disabled = detach_disabled,
				values = function()
					local t = { ["0"] = L["Game window"], self = "Own unit frame", ["~"] = L["Custom"] }
					for name, db in pairs(PitBull4.db.profile.units) do if db.enabled then t["S"..name] = name end end
					for name, db in pairs(PitBull4.db.profile.groups) do if db.enabled then
						t["g"..name] = name .. " " .. L["(entire group)"]
						t["f"..name] = name .. " " .. L["(first frame)"]
					end end
					local current = GetLayoutDB(module).detached_power_relative_to
					if current and current:sub(1,1) ~= "~" and not t[current] then t[current] = current .. " (unavailable)" end
					return t
				end,
				get = function() local v = GetLayoutDB(module).detached_power_relative_to or "0"; return v:sub(1,1) == "~" and "~" or v end,
				set = function(info, value) GetLayoutDB(module).detached_power_relative_to = value; RefreshDetachedPower() end }
			args.detached_power_custom = { type = "input", name = L["Custom relative to"], order = 196, disabled = detach_disabled,
				hidden = function() return (GetLayoutDB(module).detached_power_relative_to or "0"):sub(1,1) ~= "~" end,
				get = function() return (GetLayoutDB(module).detached_power_relative_to or "~"):sub(2) end,
				set = function(info, value) GetLayoutDB(module).detached_power_relative_to = "~"..value; RefreshDetachedPower() end }
			args.detached_power_relative_point = point_option("detached_power_relative_point", L["Relative point"], 197)
			args.detached_power_x = detached_option("detached_power_x", "Horizontal offset", 0, -3000, 3000, 198)
			args.detached_power_y = detached_option("detached_power_y", "Vertical offset", -140, -2000, 2000, 199)
			args.detached_power_reset = { type = "execute", name = "Reset detached position", order = 200, disabled = detach_disabled,
				func = function() local db = GetLayoutDB(module); db.detached_power_x = 0; db.detached_power_y = -140;
					db.detached_power_anchor = "CENTER"; db.detached_power_relative_point = "CENTER"; db.detached_power_relative_to = "0"; RefreshDetachedPower() end }
		end
		if id == "SwingTimer" or id == "SwingTimerOffHand" then
            local default_y = id == "SwingTimer" and -220 or -244
            local function RefreshDetachedPower()
                UpdateFrames()
                if InCombatLockdown() then return end
                local layout = PitBull4.Options.GetCurrentLayout()
                for frame in PitBull4:IterateFramesForLayout(layout, true) do
                    if frame.is_singleton and frame[id] and frame.layout_db and frame.classification_db then
                        frame:UpdateLayout(true)
                    end
                end
            end
			args.detach_header = { type = "header", name = "Detached swing timer", order = 190 }
			args.detached_swing = { type = "toggle", name = "Detach swing timer", order = 191,
				desc = "Position singleton swing timers independently of their unit frame. Use separate layouts for separate positions.",
				get = function() return not not GetLayoutDB(module).detached_swing end,
				set = function(info, value) GetLayoutDB(module).detached_swing = value; RefreshDetachedPower() end,
				disabled = disabled }
			local function detached_option(key, name, default, min, max, order)
				return { type = "range", name = name, min = min, max = max, step = 1, order = order,
					get = function() return GetLayoutDB(module)[key] or default end,
					set = function(info, value) GetLayoutDB(module)[key] = value; RefreshDetachedPower() end,
					disabled = function(info) return disabled(info) or not GetLayoutDB(module).detached_swing end }
			end
			args.detached_swing_width = detached_option("detached_swing_width", "Width", 240, 20, 1000, 192)
			args.detached_swing_height = detached_option("detached_swing_height", "Height", 20, 4, 200, 193)
			local points = { TOP = L["Top"], BOTTOM = L["Bottom"], LEFT = L["Left"], RIGHT = L["Right"],
				TOPLEFT = L["Top-left"], TOPRIGHT = L["Top-right"], BOTTOMLEFT = L["Bottom-left"],
				BOTTOMRIGHT = L["Bottom-right"], CENTER = L["Center"] }
			local function detach_disabled(info) return disabled(info) or not GetLayoutDB(module).detached_swing end
			local function point_option(key, name, order)
				return { type = "select", name = name, order = order, values = points, disabled = detach_disabled,
					get = function() return GetLayoutDB(module)[key] or "CENTER" end,
					set = function(info, value) GetLayoutDB(module)[key] = value; RefreshDetachedPower() end }
			end
			args.detached_swing_anchor = point_option("detached_swing_anchor", L["Anchor point"], 194)
			args.detached_swing_relative_to = { type = "select", name = L["Relative to"], order = 195, width = "double", disabled = detach_disabled,
				values = function()
					local t = { ["0"] = L["Game window"], self = "Own unit frame", ["~"] = L["Custom"] }
					for name, db in pairs(PitBull4.db.profile.units) do if db.enabled then t["S"..name] = name end end
					for name, db in pairs(PitBull4.db.profile.groups) do if db.enabled then
						t["g"..name] = name .. " " .. L["(entire group)"]
						t["f"..name] = name .. " " .. L["(first frame)"]
					end end
					local current = GetLayoutDB(module).detached_swing_relative_to
					if current and current:sub(1,1) ~= "~" and not t[current] then t[current] = current .. " (unavailable)" end
					return t
				end,
				get = function() local v = GetLayoutDB(module).detached_swing_relative_to or "0"; return v:sub(1,1) == "~" and "~" or v end,
				set = function(info, value) GetLayoutDB(module).detached_swing_relative_to = value; RefreshDetachedPower() end }
			args.detached_swing_custom = { type = "input", name = L["Custom relative to"], order = 196, disabled = detach_disabled,
				hidden = function() return (GetLayoutDB(module).detached_swing_relative_to or "0"):sub(1,1) ~= "~" end,
				get = function() return (GetLayoutDB(module).detached_swing_relative_to or "~"):sub(2) end,
				set = function(info, value) GetLayoutDB(module).detached_swing_relative_to = "~"..value; RefreshDetachedPower() end }
			args.detached_swing_relative_point = point_option("detached_swing_relative_point", L["Relative point"], 197)
			args.detached_swing_x = detached_option("detached_swing_x", "Horizontal offset", 0, -3000, 3000, 198)
			args.detached_swing_y = detached_option("detached_swing_y", "Vertical offset", default_y, -2000, 2000, 199)
			args.detached_swing_reset = { type = "execute", name = "Reset detached position", order = 200, disabled = detach_disabled,
				func = function() local db = GetLayoutDB(module); db.detached_swing_x = 0; db.detached_swing_y = default_y;
					db.detached_swing_anchor = "CENTER"; db.detached_swing_relative_point = "CENTER"; db.detached_swing_relative_to = "0"; RefreshDetachedPower() end }
		end
		if layout_functions[module] then
			local data, data_n = table_with_size(layout_functions[module](module))
			layout_functions[module] = false
			for i = 1, data_n, 2 do
				local k, v = data[i], data[i + 1]

				args[k] = v
				if v then
					if not v.order then
						v.order = 100 + i
					end
					local v_disabled = v.disabled
					function v.disabled(info)
						return disabled(info) or (v_disabled and v_disabled(info))
					end
				end
			end
		end

		local destination = options.args
		if id == "SwingTimer" or id == "SwingTimerOffHand" then
			destination = options.args.swing_timers.args
		end
		destination[id] = {
			name = id == "SwingTimer" and "Main hand" or id == "SwingTimerOffHand" and "Off hand" or module.name,
			order = id == "SwingTimer" and 1 or id == "SwingTimerOffHand" and 2 or nil,
			desc = module.description,
			type = 'group',
			args = args,
			hidden = function(info)
				return not module:IsEnabled()
			end,
		}
	end
	for id, module in PitBull4:IterateModulesOfType("bar", "secret_bar", true) do
		PitBull4.Options.layout_editor_bar_handle_module_load(module)
	end

	function PitBull4.Options.layout_editor_bar_provider_handle_module_load(module)
		local id = module.id
		options.args[id] = {
			name = module.name,
			desc = module.description,
			type = 'group',
			hidden = function(info)
				return not module:IsEnabled()
			end,
			args = {}
		}

		options.args[id].args.enable = enable_option

		options.args[id].args.current_bar = {
			name = L["Current bar"],
			desc = L["Change the current bar that you are editing."],
			type = 'select',
			order = 2,
			values = function(info)
				local bars_db = GetLayoutDB(module).elements
				local t = {}
				if not rawget(bars_db, CURRENT_BAR_PROVIDER_ID[id]) then
					CURRENT_BAR_PROVIDER_ID[id] = nil
				end
				for name in pairs(GetLayoutDB(module).elements) do
					if not CURRENT_BAR_PROVIDER_ID[id] then
						CURRENT_BAR_PROVIDER_ID[id] = name
					end
					t[name] = name
				end
				return t
			end,
			get = function(info)
				return CURRENT_BAR_PROVIDER_ID[id]
			end,
			set = function(info, value)
				CURRENT_BAR_PROVIDER_ID[id] = value
			end,
			disabled = function(info)
				return disabled(info) or next(GetLayoutDB(module).elements) == nil
			end,
		}

		options.args[id].args.new_bar = {
			name = L["New bar"],
			desc = L["This will make a new bar for this layout."],
			type = 'input',
			order = 3,
			get = function(info) return "" end,
			set = function(info, value)
				local bars_db = GetLayoutDB(module).elements

				local bar_db = bars_db[value]
				bar_db.exists = true

				CURRENT_BAR_PROVIDER_ID[id] = value

				UpdateFrames()
			end,
			validate = bar_name_validate,
			disabled = disabled,
		}

		local args = {}
		for k, v in pairs(bar_args) do
			args[k] = v
		end
		if layout_functions[module] then
			local data, data_n = table_with_size(layout_functions[module](module))
			layout_functions[module] = false
			for i = 1, data_n, 2 do
				local k, v = data[i], data[i + 1]

				args[k] = v
				if v then
					if not v.order then
						v.order = 100 + i
					end
					local v_disabled = v.disabled
					function v.disabled(info)
						return disabled(info) or (v_disabled and v_disabled(info))
					end
				end
			end
		end

		options.args[id].args.edit = {
			name = L["Edit bar"],
			type = 'group',
			inline = true,
			args = args,
		}
	end
	for id, module in PitBull4:IterateModulesOfType("bar_provider", true) do
		PitBull4.Options.layout_editor_bar_provider_handle_module_load(module)
	end

	return options
end
