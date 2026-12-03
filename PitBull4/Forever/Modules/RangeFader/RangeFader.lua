local PitBull4 = _G.PitBull4
local L = PitBull4.L

-- Restricted range is unknown; never draw a dimming overlay.
local UnitInRange = _G.UnitInRange
local pcall = _G.pcall
local tonumber = _G.tonumber
local type = _G.type
local UPDATE_INTERVAL = 0.5

local PitBull4_RangeFader = PitBull4:NewModule("RangeFader")

PitBull4_RangeFader:SetModuleType("fader")
PitBull4_RangeFader:SetName(L["Range fader"])
PitBull4_RangeFader:SetDescription(L["Make the unit frame fade if out of range."])
PitBull4_RangeFader:SetDefaults({
	enabled = true,
	out_of_range_opacity = 0.6,
})

local update_timer

local function is_group_member_unit(unit)
	if type(unit) ~= "string" or (type(_G.issecretvalue) == "function" and _G.issecretvalue(unit)) then
		return false
	end
	return unit:match("^party%d+$") ~= nil or unit:match("^raid%d+$") ~= nil
		or unit:match("^partypet%d+$") ~= nil or unit:match("^raidpet%d+$") ~= nil
end

local function get_dim_alpha(db)
	local out_of_range_opacity = tonumber(db and db.out_of_range_opacity) or 0.6
	if out_of_range_opacity < 0 then
		out_of_range_opacity = 0
	elseif out_of_range_opacity > 1 then
		out_of_range_opacity = 1
	end
	return 1 - out_of_range_opacity
end

function PitBull4_RangeFader:OnEnable()
	if update_timer then
		self:CancelTimer(update_timer)
	end
	update_timer = self:ScheduleRepeatingTimer("UpdateAll", UPDATE_INTERVAL)
	self:UpdateAll()
end

function PitBull4_RangeFader:OnDisable()
	if update_timer then
		self:CancelTimer(update_timer)
		update_timer = nil
	end
end

local function secret(value)
 return type(_G.issecretvalue) == "function" and _G.issecretvalue(value)
end

local function read_range(unit)
 if is_group_member_unit(unit) and type(UnitInRange) == "function" then
  local owner = unit:match("^partypet(%d+)$")
  local raidowner = unit:match("^raidpet(%d+)$")
  local ok, result, checked = pcall(UnitInRange, owner and ("party" .. owner) or raidowner and ("raid" .. raidowner) or unit)
  if ok then
   if secret(result) then return result end
   if not secret(checked) and checked ~= false and type(result) == "boolean" then return result end
  end
 end
 -- Spell checks are only used outside combat, and only when the API gives a readable result.
 if not _G.InCombatLockdown() and _G.C_Spell and type(_G.C_Spell.IsSpellInRange) == "function" then
    local ok, hostile = pcall(_G.UnitCanAttack, "player", unit)
  if ok and not secret(hostile) and type(hostile) == "boolean" then
   local spell = hostile and 5176 or 8936 -- Druid Wrath / Regrowth
   local _, class = _G.UnitClass("player")
   if not secret(class) and class == "DRUID" then
    local success, result = pcall(_G.C_Spell.IsSpellInRange, spell, unit)
    if success and not secret(result) and type(result) == "boolean" then return result end
   end
  end
 end
 return nil
end

function PitBull4_RangeFader:GetOpacity(frame)
 local unit = frame.unit
 if secret(unit) or type(unit) ~= "string" or unit == "player" or frame.force_show then return 1 end
 local result = read_range(unit)
 if secret(result) then return 1 end
 if result == false then return 1 - get_dim_alpha(self:GetLayoutDB(frame)) end
 return 1
end

function PitBull4_RangeFader:Lorenzo121StatusLine()
 return "12.1 rangeFader mode=readable-alpha restricted=unknown interval=" .. UPDATE_INTERVAL
end

PitBull4_RangeFader:SetLayoutOptionsFunction(function(self)
	return 'out_of_range', {
		type = 'range',
		name = L["Out-of-range opacity"],
		desc = "Opacity for readable out-of-range results. Restricted range does not fade.",
		min = 0,
		max = 1,
		isPercent = true,
		step = 0.01,
		bigStep = 0.05,
		get = function()
			return PitBull4.Options.GetLayoutDB(self).out_of_range_opacity
		end,
		set = function(_, value)
			PitBull4.Options.GetLayoutDB(self).out_of_range_opacity = value
			PitBull4.Options.UpdateFrames()
			self:UpdateAll()
		end,
	}, 'range_method', {
		type = 'description',
		name = "Group range uses UnitInRange. Outside combat, Druids can also use Wrath or Regrowth range for other units. Unknown range does not fade. Restricted group results are treated as unknown.",
		width = 'full',
	}
end)
