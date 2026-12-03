
local PitBull4 = _G.PitBull4
local L = PitBull4.L

local PitBull4_CombatFader = PitBull4:NewModule("CombatFader")

PitBull4_CombatFader:SetModuleType("fader")
PitBull4_CombatFader:SetName(L["Combat fader"])
PitBull4_CombatFader:SetDescription(L["Make the unit frame fade if out of combat."])
PitBull4_CombatFader:SetDefaults({
	enabled = false,
	hurt_opacity = 0.75,
	instance_opacity = 1,
	in_combat_opacity = 1,
	out_of_combat_opacity = 0.25,
	target_opacity = 0.75,
	instance_override = false,
	target_override = false,
	combat_source = "player",
})

local valid_instance_types = {
	pvp = true, arena = true,
	party = true, raid = true,
	scenario = true,
}

local function readableBoolean(func, ...)
 local ok, value = pcall(func, ...)
 if not ok or (issecretvalue and issecretvalue(value)) then return nil end
 if type(value) == "boolean" then return value end
end

local timerFrame = CreateFrame("Frame")
timerFrame:Hide()
local elapsedTotal = 0
timerFrame:SetScript("OnUpdate", function(self, elapsed)
 elapsedTotal = elapsedTotal + elapsed
 if elapsedTotal < 0.25 then return end
 elapsedTotal = 0
 PitBull4_CombatFader:UpdateAll()
end)
function PitBull4_CombatFader:OnEnable()
 timerFrame:Show()
end
function PitBull4_CombatFader:OnDisable()
 timerFrame:Hide()
end
function PitBull4_CombatFader:GetOpacity(frame)
 local db = self:GetLayoutDB(frame)
 local combat = readableBoolean(UnitAffectingCombat, "player")
 if db.combat_source == "unit" and frame.unit then
  local unitCombat = readableBoolean(UnitAffectingCombat, frame.unit)
  if unitCombat ~= nil then combat = unitCombat end
 end
 if combat == nil then return 1 end
 if combat then return db.in_combat_opacity end
 if db.instance_override then
  local _, instanceType = IsInInstance()
  if not (issecretvalue and issecretvalue(instanceType)) and valid_instance_types[instanceType] then return db.instance_opacity end
 end
 if db.target_override and readableBoolean(UnitExists, "target") then return db.target_opacity end
 return db.out_of_combat_opacity
end

PitBull4_CombatFader:SetLayoutOptionsFunction(function(self)
	local function get(info)
			local db = PitBull4.Options.GetLayoutDB(self)
			return db[info[#info]]
	end
	local function set(info, value)
			local db = PitBull4.Options.GetLayoutDB(self)
			db[info[#info]] = value
			PitBull4.Options.UpdateFrames()
            self:UpdateAll()
			PitBull4:RecheckAllOpacities()
	end
	-- return "hurt_opacity", {
	-- 	type = "range",
	-- 	name = L["Hurt opacity"],
	-- 	desc = L["The opacity to display if the player is missing health or mana."],
	-- 	min = 0, max = 1, isPercent = true,
	-- 	step = 0.01, bigStep = 0.05,
	-- 	get = get,
	-- 	set = set,
	return "combat_source", {
        type = "select", name = "Combat state source",
        values = {player = "Player", unit = "Frame unit"}, get = get, set = set,
    }, "instance_override", {
        type = "toggle", name = "Enable instance override", get = get, set = set,
    }, "target_override", {
        type = "toggle", name = "Enable target-selected override", get = get, set = set,
    }, "instance_opacity", {
		type = "range",
		name = "In instance opacity",
		desc = "The opacity to display if the player is in an instance.",
		min = 0, max = 1, isPercent = true,
		step = 0.01, bigStep = 0.05,
		get = get,
		set = set,
	},"in_combat_opacity", {
		type = "range",
		name = L["In-combat opacity"],
		desc = L["The opacity to display if the player is in combat."],
		min = 0, max = 1, isPercent = true,
		step = 0.01, bigStep = 0.05,
		get = get,
		set = set,
	}, "out_of_combat_opacity", {
		type = "range",
		name = L["Out-of-combat opacity"],
		desc = L["The opacity to display if the player is out of combat."],
		min = 0, max = 1, isPercent = true,
		step = 0.01, bigStep = 0.05,
		get = get,
		set = set,
	}, "target_opacity", {
		type = "range",
		name = L["Target-selected opacity"],
		desc = L["The opacity to display if the player is selecting a target."],
		min = 0, max = 1, isPercent = true,
		step = 0.01, bigStep = 0.05,
		get = get,
		set = set,
	}
end)
