local PitBull4 = _G.PitBull4
local L = PitBull4.L

local PitBull4_ManaSpark = PitBull4:NewModule("ManaSpark")

PitBull4_ManaSpark:SetModuleType("custom")
PitBull4_ManaSpark:SetName(L["Mana spark"])
PitBull4_ManaSpark:SetDescription(L["Show the spellcasting five-second rule."])
PitBull4_ManaSpark:SetDefaults({}, { enabled = false })

local timerFrame = CreateFrame("Frame")
timerFrame:Hide()

local MANA = Enum.PowerType.Mana
local REGEN_DELAY = 5
local started_at

timerFrame:SetScript("OnUpdate", function(self)
	PitBull4_ManaSpark:UpdateForUnitID("player")
	if not started_at or GetTime() - started_at >= REGEN_DELAY then
		started_at = nil
		self:Hide()
	end
end)

function PitBull4_ManaSpark:OnEnable()
	self:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", nil, "player")
end

function PitBull4_ManaSpark:OnDisable()
	timerFrame:Hide()
	started_at = nil
end

function PitBull4_ManaSpark:UpdateFrame(frame)
	if frame.unit ~= "player" or not started_at then
		return self:ClearFrame(frame)
	end

	local bar = frame.DruidManaBar
	if not bar then
		bar = frame.PowerBar
		local power_type = UnitPowerType("player")
		if not bar or issecretvalue(power_type) or power_type ~= MANA then
			return self:ClearFrame(frame)
		end
	end

	local elapsed = GetTime() - started_at
	if elapsed >= REGEN_DELAY then
		return self:ClearFrame(frame)
	end
	local progress = elapsed / REGEN_DELAY

	local spark = frame.ManaSpark
	if not spark then
		spark = PitBull4.Controls.MakeFrame(frame.overlay)
		frame.ManaSpark = spark

		local texture = PitBull4.Controls.MakeTexture(spark, "OVERLAY")
		spark.texture = texture
		texture:SetTexture([[Interface\CastingBar\UI-CastingBar-Spark]])
		texture:SetVertexColor(1, 1, 1, 0.6)
		texture:SetBlendMode('ADD')
		texture:SetAllPoints(spark)
	end

	spark:ClearAllPoints()
	local reverse = bar:GetReverse()
	if bar:GetOrientation() == "HORIZONTAL" then
		spark:SetWidth(20)
		spark:SetHeight(bar:GetHeight() * 2)
		spark.texture:SetTexCoord(0, 0, 0, 1, 1, 0, 1, 1)

		spark:SetPoint(
			"CENTER",
			bar,
			not reverse and "LEFT" or "RIGHT",
			progress * (bar:GetWidth() - 1) * (reverse and -1 or 1),
			0
		)
	else
		spark:SetHeight(20)
		spark:SetWidth(bar:GetWidth() * 2)
		spark.texture:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1)

		spark:SetPoint(
			"CENTER",
			bar,
			not reverse and "BOTTOM" or "TOP",
			0,
			progress * (bar:GetHeight() - 1) * (reverse and -1 or 1)
		)
	end

	return false
end

function PitBull4_ManaSpark:ClearFrame(frame)
	if not frame.ManaSpark then
		return false
	end

	frame.ManaSpark.texture = frame.ManaSpark.texture:Delete()
	frame.ManaSpark = frame.ManaSpark:Delete()
	return false
end

PitBull4_ManaSpark.OnHide = PitBull4_ManaSpark.ClearFrame

function PitBull4_ManaSpark:UNIT_SPELLCAST_SUCCEEDED(_, unit, _, spell_id)
	if issecretvalue(unit) or unit ~= "player" or issecretvalue(spell_id) or not spell_id then return end

	local costs = C_Spell.GetSpellPowerCost(spell_id)
	if issecretvalue(costs) or not costs then return end

	for _, info in ipairs(costs) do
		if not issecretvalue(info) then
			local power_type, cost = info.type, info.cost
			if not issecretvalue(power_type) and power_type == MANA and
				not issecretvalue(cost) and cost and cost > 0 then
				started_at = GetTime()
				timerFrame:Show()
				return
			end
		end
	end
end

PitBull4_ManaSpark:SetLayoutOptionsFunction(function(self) end)
