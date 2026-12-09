--[[
	Copyright (c) 2009-2017, Hendrik "Nevcairiel" Leppkes < h.leppkes at gmail dot com >
	All rights reserved.
]]
local _, Bartender4 = ...
local L = LibStub("AceLocale-3.0"):GetLocale("Bartender4")
-- register module
local MicroMenuMod = Bartender4:NewModule("MicroMenu", "AceHook-3.0", "AceEvent-3.0")

-- fetch upvalues
local Bar = Bartender4.Bar.prototype
local ButtonBar = Bartender4.ButtonBar.prototype

local BT_MICRO_BUTTONS
if Bartender4.GameType.ClassicMists then
	BT_MICRO_BUTTONS = {
		"CharacterMicroButton",
		"SpellbookMicroButton",
		"TalentMicroButton",
		"AchievementMicroButton",
		"QuestLogMicroButton",
		"SocialsMicroButton",
		"GuildMicroButton",
		"PVPMicroButton",
		"LFGMicroButton",
		"CollectionsMicroButton",
		"EJMicroButton",
		--"HelpMicroButton",
		"StoreMicroButton",
		"MainMenuMicroButton",
	}
elseif Bartender4.GameType.ClassicBCC then
	BT_MICRO_BUTTONS = {
		"CharacterMicroButton",
		"SpellbookMicroButton",
		"TalentMicroButton",
		"QuestLogMicroButton",
		"SocialsMicroButton",
		--"GuildMicroButton", -- social and guild share a spot
		"WorldMapMicroButton",
		"MainMenuMicroButton",
		"HelpMicroButton",
	}
elseif Bartender4.GameType.Classic then
	BT_MICRO_BUTTONS = {
		"CharacterMicroButton",
		"SpellbookMicroButton",
		"TalentMicroButton",
		"QuestLogMicroButton",
		"SocialsMicroButton",
		--"GuildMicroButton", -- social and guild share a spot
		"WorldMapMicroButton",
		"MainMenuMicroButton",
		"HelpMicroButton",
	}
elseif Bartender4.GameType.Forever then
	BT_MICRO_BUTTONS = {
		"CharacterMicroButton",
		"ProfessionMicroButton",
		"SpellbookMicroButton",
		"TalentMicroButton",
		"LegacyMicroButton",
		"QuestLogMicroButton",
		--"HousingMicroButton",
		"GuildMicroButton",
		"LFDMicroButton",
		"CollectionsMicroButton",
		--"EJMicroButton",
		"HelpMicroButton",
		"StoreMicroButton",
		"MainMenuMicroButton",
	}
else
	BT_MICRO_BUTTONS = {
		"CharacterMicroButton",
		"ProfessionMicroButton",
		"PlayerSpellsMicroButton",
		"AchievementMicroButton",
		"QuestLogMicroButton",
		"HousingMicroButton",
		"GuildMicroButton",
		"LFDMicroButton",
		"CollectionsMicroButton",
		"EJMicroButton",
		"HelpMicroButton",
		"StoreMicroButton",
		"MainMenuMicroButton",
	}
end


local HelpAndStoreSameButton = HelpMicroButton and StoreMicroButton and tContains(BT_MICRO_BUTTONS, "StoreMicroButton") and tContains(BT_MICRO_BUTTONS, "HelpMicroButton")

-- create prototype information
local MicroMenuBar = setmetatable({}, {__index = ButtonBar})

local defaults = { profile = Bartender4.Util:Merge({
	enabled = true,
	vertical = false,
	dreamSelectedGlow = true,
	dreamSelectedGlowColor = {r = 1, g = 0.78, b = 0.25, a = 0.95},
	visibility = {
		possess = false,
	},
	padding = (Bartender4.GameType.ClassicEra or Bartender4.GameType.ClassicMists) and -3 or (Bartender4.GameType.Classic and -4 or 1),
	position = {
		scale = Bartender4.GameType.Classic and 0.8 or 1.0,
	},
}, Bartender4.ButtonBar.defaults) }

function MicroMenuMod:OnInitialize()
	self.db = Bartender4.db:RegisterNamespace("MicroMenu", defaults)
	self:SetEnabledState(self.db.profile.enabled)
end


-- Micro buttons often use their entire Blizzard button texture as the icon.
-- Give Masque separate, non-interactive visual frames so Dream cannot erase
-- the native icon or interfere with the original button's scripts and state.
local dreamIcons = {
	CharacterMicroButton = "INV_Misc_QuestionMark",
	ProfessionMicroButton = "Trade_BlackSmithing",
	SpellbookMicroButton = "INV_Misc_Book_09",
	PlayerSpellsMicroButton = "INV_Misc_Book_09",
	TalentMicroButton = "Ability_Marksmanship",
	AchievementMicroButton = "Achievement_General",
	LegacyMicroButton = "Achievement_General",
	QuestLogMicroButton = "INV_Misc_Note_01",
	SocialsMicroButton = "INV_Misc_GroupLooking",
	GuildMicroButton = "INV_Misc_TabardPVP_01",
	PVPMicroButton = "Ability_DualWield",
	LFGMicroButton = "INV_Misc_GroupLooking",
	LFDMicroButton = "INV_Misc_GroupLooking",
	CollectionsMicroButton = "Ability_Mount_RidingHorse", -- Classic/Forever mount icon
	EJMicroButton = "INV_Misc_Book_11",
	HousingMicroButton = "INV_Misc_Key_14",
	WorldMapMicroButton = "INV_Misc_Map_01",
	StoreMicroButton = "INV_Misc_Coin_01",
	HelpMicroButton = "INV_Misc_QuestionMark",
	MainMenuMicroButton = "INV_Misc_Gear_01",
}

local function SetNativeMicroArt(button, visual, hide)
	if not hide then
		for region, alpha in pairs(visual.originalAlpha) do
			region:SetAlpha(alpha)
			visual.originalAlpha[region] = nil
		end
		return
	end
	local function suppress(region)
		if (type(region) ~= "table" and type(region) ~= "userdata") or not region.GetObjectType or region:GetObjectType() ~= "Texture" then return end
		local alpha = region:GetAlpha()
		if visual.originalAlpha[region] == nil or alpha ~= 0 then
			visual.originalAlpha[region] = alpha
		end
		if alpha ~= 0 then region:SetAlpha(0) end
	end
	if button.GetNormalTexture then suppress(button:GetNormalTexture()) end
	if button.GetPushedTexture then suppress(button:GetPushedTexture()) end
	if button.GetDisabledTexture then suppress(button:GetDisabledTexture()) end
	if button.GetHighlightTexture then suppress(button:GetHighlightTexture()) end
	if button.GetCheckedTexture then suppress(button:GetCheckedTexture()) end
	suppress(button.Icon)
	suppress(button.icon)
	suppress(button.Portrait)
	suppress(button.Background)
	suppress(button.Tabard)
	-- Some client versions expose state art as named regions rather than
	-- through the Button texture getters. Leave notification/flash art alone.
	for _, key in ipairs({"NormalTexture", "PushedTexture", "DisabledTexture", "HighlightTexture",
		"CheckedTexture", "SelectedTexture", "SelectionTexture", "ActiveTexture", "SelectedBorder",
		"Normal", "Pushed", "Disabled", "Highlight", "Checked", "Selected", "Selection", "Active", "Border"}) do
		suppress(button[key])
	end
	if button.GetRegions then
		for _, region in ipairs({button:GetRegions()}) do
			if region.GetObjectType and region:GetObjectType() == "Texture" then
				local atlas = region.GetAtlas and region:GetAtlas()
				local texture = region.GetTexture and region:GetTexture()
				local art = (type(atlas) == "string" and atlas or "") .. " " .. (type(texture) == "string" and texture or "")
				art = art:lower()
				if (art:find("microbutton", 1, true) or art:find("micro-menu", 1, true) or art:find("micromenu", 1, true))
					and not (art:find("alert", 1, true) or art:find("flash", 1, true) or art:find("notification", 1, true) or art:find("pulse", 1, true) or art:find("new", 1, true)) then
					suppress(region)
				end
			end
		end
	end
	if button == CharacterMicroButton then suppress(_G.MicroButtonPortrait) end
end

function MicroMenuMod:RefreshDreamMicroMenu(force, disabled)
	local group, visuals = self.dreamGroup, self.dreamVisuals
	if not group or not group.db or not visuals then return end
	local active = not disabled and self:IsEnabled() and not self.ownedByUI and not group.db.Disabled and group.db.SkinID == "Dream"
	local resize = false
	for button, visual in pairs(visuals) do
		local show = active and button:GetParent() == self.bar and button:IsShown()
		if show then
			local width, height = button:GetSize()
			local step = self.bar.button_width + self.bar:GetPadding() + (self.bar.hpad_offset or 0)
			local size = math.max(1, math.min(width, height, math.max(12, step - 2)))
			if size ~= visual.size or (height > width * 1.4) ~= visual.tall then
				visual.size = size
				visual.tall = height > width * 1.4
				visual:ClearAllPoints()
				visual:SetPoint(visual.tall and "BOTTOM" or "CENTER", button, visual.tall and "BOTTOM" or "CENTER", 0, visual.tall and 2 or 0)
				visual:SetSize(size, size)
				visual.selectedGlow:SetSize(size * 4 / 3, size * 4 / 3)
				resize = true
			end
			if not visual:IsShown() then
				visual:SetFrameLevel(button:GetFrameLevel() + 1)
				if button == CharacterMicroButton and SetPortraitTexture then
					SetPortraitTexture(visual.icon, "player")
				end
				visual:Show()
			end
			SetNativeMicroArt(button, visual, true)
			local enabled = not button.IsEnabled or button:IsEnabled()
			local pushed = enabled and ((button.GetButtonState and button:GetButtonState() == "PUSHED") or (button.GetChecked and button:GetChecked()))
			visual.icon:SetVertexColor(enabled and 1 or 0.45, enabled and 1 or 0.45, enabled and 1 or 0.45)
			local config = self.db.profile
			local glowColor = config.dreamSelectedGlowColor
			visual.selectedGlow:SetVertexColor(glowColor.r, glowColor.g, glowColor.b, glowColor.a)
			visual.selectedGlow:SetShown(not not pushed and config.dreamSelectedGlow)
			visual.highlight:SetDrawLayer("OVERLAY", 1)
			visual.highlight:SetShown(enabled and not pushed and button:IsMouseOver())
		else
			visual.selectedGlow:Hide()
			visual:Hide()
			SetNativeMicroArt(button, visual, false)
		end
	end
	if active and (resize or force) then
		group:ReSkin()
		for _, visual in pairs(visuals) do visual.highlight:SetDrawLayer("OVERLAY", 1) end
	end
end

function MicroMenuMod:SetupDreamMicroMenu()
	if self.dreamGroup then return end
	local masque = LibStub("Masque", true)
	if not masque then return end
	local group = masque:Group("Bartender4", L["Micro Menu"], "MicroMenu")
	self.dreamGroup = group
	self.dreamVisuals = {}
	local function add(button)
		if not button or self.dreamVisuals[button] then return end
		local visual = CreateFrame("Frame", nil, button)
		visual:EnableMouse(false)
		visual:SetSize(24, 24)
		visual:SetPoint("CENTER", button, "CENTER")
		visual:Hide()
		visual.originalAlpha = {}
		visual.icon = visual:CreateTexture(nil, "BACKGROUND")
		visual.icon:SetAllPoints()
		visual.icon:SetTexture("Interface\\Icons\\" .. (dreamIcons[button:GetName()] or "INV_Misc_QuestionMark"))
		-- Separate overlay: Masque must not replace it with its pressed texture.
		visual.selectedGlow = visual:CreateTexture(nil, "OVERLAY", nil, 7)
		visual.selectedGlow:SetTexture([[Interface\AddOns\Bartender4\Artwork\MicroMenuSelectedGlow.tga]])
		visual.selectedGlow:SetBlendMode("ADD")
		visual.selectedGlow:SetPoint("CENTER", visual, "CENTER")
		visual.selectedGlow:SetSize(32, 32)
		visual.selectedGlow:Hide()
		visual.highlight = visual:CreateTexture(nil, "HIGHLIGHT")
		visual.highlight:Hide()
		self.dreamVisuals[button] = visual
		group:AddButton(visual, {Icon = visual.icon, Normal = false, Pushed = false, Checked = false, Highlight = visual.highlight}, "Default", true)
	end
	for _, button in ipairs(self.bar.buttons) do add(button) end
	if HelpAndStoreSameButton then add(HelpMicroButton) end
	if Bartender4.GameType.Classic and GuildMicroButton then add(GuildMicroButton) end
	group:RegisterCallback(function() self:RefreshDreamMicroMenu(true) end)
	-- Poll only the active Micro Menu's state; no secure click scripts are replaced.
	local driver = CreateFrame("Frame", nil, self.bar)
	local elapsed = 0
	driver:SetScript("OnUpdate", function(_, delta)
		elapsed = elapsed + delta
		if elapsed >= 0.1 then
			elapsed = 0
			self:RefreshDreamMicroMenu()
		end
	end)
	driver:RegisterEvent("UNIT_PORTRAIT_UPDATE")
	driver:SetScript("OnEvent", function(_, _, unit)
		local visual = self.dreamVisuals[CharacterMicroButton]
		if unit == "player" and visual and visual:IsShown() and SetPortraitTexture then
			SetPortraitTexture(visual.icon, "player")
		end
	end)
	self.dreamDriver = driver
end

function MicroMenuMod:OnEnable()
	if not self.bar then
		self.bar = setmetatable(Bartender4.ButtonBar:Create("MicroMenu", self.db.profile, L["Micro Menu"], true), {__index = MicroMenuBar})
		local buttons = {}

		-- guild and social share a spot
		if Bartender4.GameType.Classic then
			tDeleteItem(BT_MICRO_BUTTONS, "GuildMicroButton")
		end

		-- these are handled below, if both are in here it'll error
		if HelpAndStoreSameButton then
			tDeleteItem(BT_MICRO_BUTTONS, "HelpMicroButton")
		end

		for i=1, #BT_MICRO_BUTTONS do
			local button = _G[BT_MICRO_BUTTONS[i]]
			if button then
				table.insert(buttons, button)
			end
		end
		self.bar.buttons = buttons

		-- check if its owned by the UI on initial load
		local parent = MicroMenu:GetParent()
		self.ownedByUI = not (parent == UIParent or parent == Bartender4.UIHider or parent == MicroMenuContainer)

		if not self.ownedByUI then
			for i,v in pairs(buttons) do
				v:SetParent(self.bar)
			end
		end

		MicroMenuMod.button_count = #buttons

		for i,v in pairs(buttons) do
			v:SetFrameLevel(self.bar:GetFrameLevel() + 1)
			v.ClearSetPoint = self.bar.ClearSetPoint
		end
	end

	self:SetupDreamMicroMenu()
	if self.dreamDriver then self.dreamDriver:Show() end
	self:SecureHook("UpdateMicroButtons", "MicroMenuBarShow")
	self:SecureHook(MicroMenu, "SetParent", "MicroMenuSetParent")
	self:SecureHook("ActionBarController_UpdateAll")
	self:RegisterEvent("PET_BATTLE_CLOSE")

	self.bar:Enable()
	self:ToggleOptions()
	self:ApplyConfig()

	self:MicroMenuBarShow()
end

function MicroMenuMod:OnDisable()
	if self.dreamDriver then self.dreamDriver:Hide() end
	self:RefreshDreamMicroMenu(false, true)
	Bartender4.modulePrototype.OnDisable(self)
end

function MicroMenuMod:ApplyConfig()
	self.bar:ApplyConfig(self.db.profile)
end

function MicroMenuMod:RestoreMicroButtonParent()
	MicroMenu:SetParent(UIParent)
end

function MicroMenuMod:PET_BATTLE_CLOSE()
	self:RestoreMicroButtonParent()
	self:MicroMenuBarShow()
end

function MicroMenuMod:ActionBarController_UpdateAll()
	if self.ownedByUI and ActionBarController_GetCurrentActionBarState() == LE_ACTIONBAR_STATE_MAIN and not C_PetBattles.IsInBattle() then
		self:RestoreMicroButtonParent()
		self:MicroMenuBarShow()
	end
end

function MicroMenuMod:MicroMenuSetParent(_, parent)
	if parent == UIParent or parent == MicroMenuContainer or parent == Bartender4.UIHider then
		for i,v in pairs(self.bar.buttons) do
			v:SetParent(self.bar)
		end

		self.ownedByUI = false
		self:MicroMenuBarShow()
		return
	end

	for i,v in pairs(self.bar.buttons) do
		v:SetParent(MicroMenu)
	end

	self.ownedByUI = true
	self:RefreshDreamMicroMenu()
	MicroMenu.oldGridSettings = nil -- reset grid settings so that layout always runs
end

function MicroMenuMod:MicroMenuBarShow()
	-- Only "fix" button anchors if another frame that uses the MicroButtonBar isn't active.
	if not self.ownedByUI then
		self.bar:UpdateButtonLayout()
	end
	self:RefreshDreamMicroMenu()
end

MicroMenuBar.button_width = 32
MicroMenuBar.button_height = 40
MicroMenuBar.vpad_offset = 0
if Bartender4.GameType.Mainline then
	MicroMenuBar.hpad_offset = -8
end
function MicroMenuBar:ApplyConfig(config)
	ButtonBar.ApplyConfig(self, config)

	if not self.config.position.x then
		self:ClearSetPoint("CENTER", -105, 30)
		self:SavePosition()
	end

	self:UpdateButtonLayout()
end

function MicroMenuBar:UpdateButtonLayout()
	ButtonBar.UpdateButtonLayout(self)

	if HelpAndStoreSameButton then
		HelpMicroButton:SetParent(self)
		HelpMicroButton:ClearAllPoints()
		HelpMicroButton:SetAllPoints(StoreMicroButton)
		-- If the StoreButton is hidden we want to replace it with the Help button
		if not StoreMicroButton:IsShown() then
			HelpMicroButton:Show()
		else
			HelpMicroButton:Hide()
		end
	end

	if Bartender4.GameType.Classic and GuildMicroButton then
		GuildMicroButton:SetParent(self)
		GuildMicroButton:ClearAllPoints()
		GuildMicroButton:SetAllPoints(SocialsMicroButton)
	end
end

if not Bartender4.GameType.Classic then
	local QueueStatusMod = Bartender4:NewModule("QueueStatusButtonBar", "AceHook-3.0")

	-- create prototype information
	local QueueStatusBar = setmetatable({}, {__index = Bar})

	local queuedefaults = { profile = Bartender4.Util:Merge({
		enabled = true,
		visibility = {
			possess = false,
		},
		position = {
			x = -315,
			y = 150,
			point = "BOTTOMRIGHT",
		},
	}, Bartender4.Bar.defaults) }

	function QueueStatusMod:OnInitialize()
		self.db = Bartender4.db:RegisterNamespace("QueueStatus", queuedefaults)
		self:SetEnabledState(self.db.profile.enabled)
	end

	function QueueStatusMod:OnEnable()
		if not self.bar then
			self.bar = setmetatable(Bartender4.Bar:Create("QueueStatus", self.db.profile, L["Queue Status"], 1), {__index = QueueStatusBar})
			self.bar:SetSize(45, 45)
			self.bar.content = QueueStatusButton
			self.bar.content:SetParent(self.bar)
		end
		if QueueStatusButton.UpdatePosition then
			self:SecureHook(QueueStatusButton, "UpdatePosition", "UpdateLayout")
		end
		self.bar:Enable()
		self:ToggleOptions()
		self:ApplyConfig()
	end

	function QueueStatusMod:ApplyConfig()
		self.bar:ApplyConfig(self.db.profile)
	end

	function QueueStatusMod:UpdateLayout()
		self.bar:PerformLayout()
	end

	function QueueStatusBar:ApplyConfig(config)
		Bar.ApplyConfig(self, config)

		self:PerformLayout()
	end

	QueueStatusBar.width = 45
	QueueStatusBar.height = 45

	function QueueStatusBar:PerformLayout()
		local bar = self.content
		bar:ClearAllPoints()
		bar:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
	end
end
