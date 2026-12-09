--[[
	Copyright (c) 2009, CMTitan
	Copyright (c) 2009-2017, Hendrik "Nevcairiel" Leppkes < h.leppkes at gmail dot com >
	Based on Nevcairiel's RepXPBar.lua
	All rights to be transferred to Nevcairiel upon inclusion into Bartender4.
	All rights reserved, otherwise.
]]
local _, Bartender4 = ...
local L = LibStub("AceLocale-3.0"):GetLocale("Bartender4")

-- fetch upvalues
local Bar = Bartender4.Bar.prototype

-- Resolve class and material independently; original saved theme IDs retain their meaning.
local function ResolveCapTheme(config)
	local theme = config.capTheme
	if theme == "PALADIN" or theme == "MOONKIN" or theme == "PALADIN_IRON" or theme == "MOONKIN_IRON" then
		return theme
	end
	local _, class = UnitClass("player")
	local family = class == "PALADIN" and "PALADIN" or "MOONKIN"
	return theme == "AUTO_IRON" and (family .. "_IRON") or family
end

local function CapScaleKey(config)
	local theme = ResolveCapTheme(config)
	return (theme == "PALADIN" or theme == "PALADIN_IRON") and "paladinCapScale" or "moonkinCapScale"
end

-- Original and forged-iron textures use separate files.
local capTexturePrefixes = {
	MOONKIN = "Moonkin", PALADIN = "Paladin",
	MOONKIN_IRON = "MoonkinIron", PALADIN_IRON = "PaladinIron",
}
local function SetCustomCap(cap, side, config)
	local prefix = capTexturePrefixes[ResolveCapTheme(config)]
	cap:SetTexture("Interface\\AddOns\\Bartender4\\Artwork\\" .. prefix .. side .. ".tga")
	cap:SetTexCoord(0, 1, 0, 1)
end

local defaults = { profile = Bartender4.Util:Merge({
	enabled = false,
	leftCap = "DWARF",
	rightCap = "DWARF",
	artLayout = "CLASSIC",
	artSkin = "DWARF",
	endCapsOnly = true,
	standaloneCapsInitialized = false,
	capTheme = "AUTO",
	paladinCapScale = 2,
	moonkinCapScale = 1,
	endcapSpacing = 0, oneBarEndcapSpacing = 0, framedEndcapSpacing = 0,
	independentCaps = { initialized = false, enabled = true, swapArtwork = false, equalHorizontalGaps = false, pairCenterX = 0, pairHalfGap = 250, spacing = 0, verticalSpacing = 0, verticalOffsetMigrated = false, alignHorizontally = false, baseSize = 128, leftX = -320, leftY = 160, rightX = 320, rightY = 160 },
	leftCapX = 0, leftCapY = 0, rightCapX = 0, rightCapY = 0,
	oneBarleftCapX = 0, oneBarleftCapY = 0, oneBarrightCapX = 0, oneBarrightCapY = 0,
	framedleftCapX = 0, framedleftCapY = 0, framedrightCapX = 0, framedrightCapY = 0,
}, Bartender4.Bar.defaults) }

-- register module
local BlizzardArtMod = Bartender4:NewModule("BlizzardArt", "AceEvent-3.0", "AceHook-3.0")

function BlizzardArtMod:GetEndcapScale()
	local c = self.db.profile
	local key = CapScaleKey(c)
	local default = key == "paladinCapScale" and 2 or 1
	return math.max(0.25, math.min(5, tonumber(c[key]) or default))
end

function BlizzardArtMod:SetEndcapScale(value)
	if InCombatLockdown() then return end
	local c = self.db.profile
	c[CapScaleKey(c)] = math.max(0.25, math.min(5, tonumber(value) or self:GetEndcapScale()))
	self:ApplyConfig()
end


-- create prototype information
local BlizzardArt = setmetatable({}, {__index = Bar})

function BlizzardArtMod:OnInitialize()
	defaults.profile.visibility.possess = false -- Overwrite one of the bar defaults
	self.db = Bartender4.db:RegisterNamespace("BlizzardArt", defaults)
	self:SetEnabledState(self.db.profile.enabled)
end

function BlizzardArtMod:OnEnable()
	if not self.bar then
		self.bar = setmetatable(Bartender4.Bar:Create("BlizzardArt", self.db.profile, L["Blizzard Art"], 1), {__index = BlizzardArt})
		self.bar.highLevel = CreateFrame("Frame", nil, self.bar)
		self.bar.highLevel:SetAllPoints(self.bar)
		self.bar.highLevel:SetFrameLevel(4)
		self.bar.leftCap = self.bar.highLevel:CreateTexture("BlizzardArtLeftCap", "OVERLAY")
		self.bar.rightCap = self.bar.highLevel:CreateTexture("BlizzardArtRightCap", "OVERLAY")
		self.bar.barTex0 = self.bar:CreateTexture("BlizzardArtTex0", "ARTWORK")
		self.bar.barTex0:ClearAllPoints()
		self.bar.barTex0:SetHeight(43)
		self.bar.barTex0:SetWidth(256)
		self.bar.barTex0:SetPoint("BOTTOMLEFT", self.bar, "TOPLEFT", 0, -48)
		self.bar.barTex0:SetTexCoord(0.0, 1.0, 0.83203125, 1.0) -- Left quarter of the classic bar
		self.bar.barTex1 = self.bar:CreateTexture("BlizzardArtTex1", "ARTWORK")
		self.bar.barTex1:ClearAllPoints()
		self.bar.barTex1:SetHeight(43)
		self.bar.barTex1:SetPoint("BOTTOMLEFT", self.bar, "TOPLEFT", 256, -48)
		-- Tex1b complements Tex0 and Tex1 into a complete action bar, without the small buttons next to it
		-- It's actually a small repeat of the rightmost 9 pixels of the classic bar
		self.bar.barTex1b = self.bar:CreateTexture("BlizzardArtTex1b", "ARTWORK")
		self.bar.barTex1b:ClearAllPoints()
		self.bar.barTex1b:SetHeight(43)
		self.bar.barTex1b:SetWidth(9)
		self.bar.barTex1b:SetPoint("BOTTOMLEFT", self.bar, "TOPLEFT", 503, -48)
		self.bar.barTex1b:SetTexture("Interface\\MainMenuBar\\UI-MainMenuBar-Dwarf")
		self.bar.barTex1b:SetTexCoord(0.9609375, 0.99609375, 0.08203125, 0.25) -- 9 pixels wide, pixels 246 to 254 of 256, inclusive, to be exact
		self.bar.barTex2 = self.bar:CreateTexture("BlizzardArtTex2", "ARTWORK")
		self.bar.barTex2:ClearAllPoints()
		self.bar.barTex2:SetHeight(43)
		self.bar.barTex2:SetWidth(256)
		self.bar.barTex2:SetPoint("BOTTOMLEFT", self.bar, "TOPLEFT", 512, -48)
		self.bar.barTex3 = self.bar:CreateTexture("BlizzardArtTex3", "ARTWORK")
		self.bar.barTex3:ClearAllPoints()
		self.bar.barTex3:SetHeight(43)
		self.bar.barTex3:SetPoint("BOTTOMLEFT", self.bar, "TOPLEFT", 768, -48)
		self.bar.barTex3b = self.bar:CreateTexture("BlizzardArtTex3b", "ARTWORK")
		-- Tex3b is like Tex1b, but together with Tex2 and Tex3, which would in this case (two action bars) be repeats of Tex0 and Tex1
		self.bar.barTex3b:ClearAllPoints()
		self.bar.barTex3b:SetHeight(43)
		self.bar.barTex3b:SetWidth(9)
		self.bar.barTex3b:SetPoint("BOTTOMLEFT", self.bar, "TOPLEFT", 1015, -48)
		self.bar.barTex3b:SetTexture("Interface\\MainMenuBar\\UI-MainMenuBar-Dwarf")
		self.bar.barTex3b:SetTexCoord(0.9609375, 0.99609375, 0.08203125, 0.25) -- 9 pixels wide, pixels 246 to 254 of 256, inclusive, to be exact

		if Bartender4.Features.ModernArtwork then
			self.bar.modernArtParent = CreateFrame("Frame", nil, self.bar)
			self.bar.modernArtParent:SetFrameLevel(4)
			self.bar.modernArtParent:SetPoint("TOPLEFT", self.bar, "TOPLEFT", 9, -8)
			self.bar.modernArtParent:SetSize(562, 45)

			self.bar.modernArtBorder = self.bar:CreateTexture("BlizzardArtModernBorder", "BACKGROUND", nil, -3)
			self.bar.modernArtBorder:SetAtlas("UI-HUD-ActionBar-Frame")
			self.bar.modernArtBorder:SetPoint("TOPLEFT", self.bar.modernArtParent, "TOPLEFT", -4, 4)
			self.bar.modernArtBorder:SetPoint("BOTTOMRIGHT", self.bar.modernArtParent, "BOTTOMRIGHT", 8, -7)
			self.bar.modernArtBorder:Show()

			-- menu & bag
			if Bartender4.GameType.MainlineStandard then
				self.bar.nineSliceMenuBagParent = CreateFrame("Frame", nil, self.bar)
				self.bar.nineSliceMenuBagParent:SetFrameLevel(4)
				self.bar.nineSliceMenuBagParent:SetPoint("BOTTOMLEFT", self.bar, "BOTTOMLEFT", 575, -52)
				self.bar.nineSliceMenuBagParent:SetSize(562, 45)

				self.bar.nineSliceMenuBagBorder = CreateFrame("Frame", nil, self.bar.nineSliceMenuBagParent, "BT4ArtBarBorderArtTemplate")
				self.bar.nineSliceMenuBagBorder:SetFrameLevel(52)
				self.bar.nineSliceMenuBagBorder:SetPoint("TOPLEFT", self.bar.nineSliceMenuBagParent, "TOPLEFT", -4, 4)
				self.bar.nineSliceMenuBagBorder:SetPoint("BOTTOMRIGHT", self.bar.nineSliceMenuBagParent, "BOTTOMRIGHT", 7, -7)
				self.bar.nineSliceMenuBagBorder:Show()
			end
		end
	end
	self.bar:Enable()
	self:ToggleOptions()
	self:ApplyConfig()

	if Bartender4.Features.ModernArtwork then
		self:RegisterEvent("NEUTRAL_FACTION_SELECT_RESULT", "ApplyConfig")
	end

	if MainMenuBar_UpdateKeyRing and (not IsKeyRingEnabled or IsKeyRingEnabled()) then
		self:SecureHook("MainMenuBar_UpdateKeyRing", "ApplyConfig")
	end
end

function BlizzardArtMod:ApplyConfig()
	if InCombatLockdown() then return end
	self.bar:ApplyConfig()
end

function BlizzardArt:CreateModernButtonArt()
	if not self.modernButtonArt then
		self.modernButtonArt = {}
		for i=1,12 do
			self.modernButtonArt[i] = CreateFrame("Frame", nil, self.modernArtParent)
			self.modernButtonArt[i]:SetSize(45,45)
			self.modernButtonArt[i].SlotArt = self.modernButtonArt[i]:CreateTexture(nil, "BACKGROUND")
			self.modernButtonArt[i].SlotArt:SetAllPoints()
			self.modernButtonArt[i].SlotArt:SetAtlas("ui-hud-actionbar-iconframe-slot")
			if i < 12 then
				self.modernButtonArt[i].Divider = CreateFrame("Frame", nil, self.modernButtonArt[i], "BT4ArtBarButtonRightDivider")
				self.modernButtonArt[i].Divider:SetPoint("LEFT", self.modernButtonArt[i], "RIGHT", -5, 0)
				self.modernButtonArt[i].Divider:SetPoint("TOP")
				self.modernButtonArt[i].Divider:SetPoint("BOTTOM")
			end
		end

		local layout = GridLayoutUtil.CreateStandardGridLayout(12, 2, 2, 1, 1)
		GridLayoutUtil.ApplyGridLayout(self.modernButtonArt, AnchorUtil.CreateAnchor("TOPLEFT", self.modernArtParent, "TOPLEFT"), layout)
	end
end

-- Keep standalone offsets intact; the narrow One Bar layout has its own offsets.
local function CapOffsetKey(config, side, axis)
	local prefix = config.artLayout == "ONEBAR" and "oneBar" or (config.endCapsOnly and "" or "framed")
	return prefix .. side .. "Cap" .. axis
end

-- Spacing is a signed change in total separation, shared equally by both caps.
-- Use the same layout buckets as the individual drag offsets.
local function CapSpacingKey(config)
	return config.artLayout == "ONEBAR" and "oneBarEndcapSpacing" or (config.endCapsOnly and "endcapSpacing" or "framedEndcapSpacing")
end

local function GetCapSpacing(config)
	return math.max(-1000, math.min(1000, tonumber(config[CapSpacingKey(config)]) or 0))
end

function BlizzardArtMod:GetEndcapSpacing()
	return GetCapSpacing(self.db.profile)
end

function BlizzardArtMod:SetEndcapSpacing(value)
	if InCombatLockdown() then return end
	local config = self.db.profile
	config[CapSpacingKey(config)] = math.max(-1000, math.min(1000, tonumber(value) or GetCapSpacing(config)))
	-- Move the existing handles only, without changing the bar or texture sizes.
	local bar = self.bar
	if bar and bar.capBasePoints then
		for _, side in ipairs({"left", "right"}) do
			if bar[side .. "CapHandle"] and bar.capBasePoints[side] and bar[side .. "Cap"]:IsShown() then
				bar:PositionCapHandle(side)
			end
		end
	end
end

function BlizzardArtMod:ResetCapOffsets()
	if InCombatLockdown() then return end
	local c = self.db.profile
	c[CapSpacingKey(c)] = 0
	for _, side in ipairs({"left", "right"}) do
		c[CapOffsetKey(c, side, "X")] = 0
		c[CapOffsetKey(c, side, "Y")] = 0
	end
	self:ApplyConfig()
end

-- Independent drag handles use the existing bar's scale and visibility.
function BlizzardArt:UpdateCapHandles()
	local config = self.config
	for _, side in ipairs({"left", "right"}) do
		local cap = self[side .. "Cap"]
		local handle = self[side .. "CapHandle"]
		if not handle then
			handle = CreateFrame("Button", nil, self.highLevel)
			self[side .. "CapHandle"] = handle
			handle:SetFrameLevel(1002)
			handle:RegisterForDrag("LeftButton")
			handle:EnableMouse(true)
			local bg = handle:CreateTexture(nil, "OVERLAY")
			bg:SetAllPoints()
			bg:SetColorTexture(0.25, 1, 0.25, 0.25)
			local label = handle:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			label:SetPoint("CENTER")
			label:SetText(side == "left" and "Left endcap" or "Right endcap")
			handle:SetScript("OnDragStart", function(h)
				if InCombatLockdown() or Bartender4.Locked then return end
				local x, y = GetCursorPosition()
				local c = self.config
				local keyX, keyY = CapOffsetKey(c, side, "X"), CapOffsetKey(c, side, "Y")
				local ox, oy = c[keyX] or 0, c[keyY] or 0
				h:SetScript("OnUpdate", function()
					if InCombatLockdown() or Bartender4.Locked then h:SetScript("OnUpdate", nil); return end
					local nx, ny = GetCursorPosition()
					local scale = self:GetEffectiveScale()
					c[keyX] = ox + (nx-x)/scale
					c[keyY] = oy + (ny-y)/scale
					self:PositionCapHandle(side)
				end)
			end)
			handle:SetScript("OnDragStop", function(h) h:SetScript("OnUpdate", nil) end)
			handle:SetScript("OnHide", function(h) h:SetScript("OnUpdate", nil) end)
		end
		if cap:IsShown() and self.capBasePoints and self.capBasePoints[side] then
			self:PositionCapHandle(side)
			cap:ClearAllPoints()
			cap:SetPoint("CENTER", handle, "CENTER")
			handle:SetShown(not Bartender4.Locked and not self.disabled)
		else
			handle:Hide()
		end
	end
end

function BlizzardArt:PositionCapHandle(side)
	local handle = self[side .. "CapHandle"]
	local cap = self[side .. "Cap"]
	local c = self.config
	local w, h = cap:GetSize()
	if w > 0 and h > 0 then handle:SetSize(w, h) end
	handle:ClearAllPoints()
	local x = (c[CapOffsetKey(c, side, "X")] or 0) + (side == "left" and -1 or 1) * GetCapSpacing(c) / 2
	local y = c[CapOffsetKey(c, side, "Y")] or 0
	if c.endCapsOnly and c.artLayout ~= "ONEBAR" then
		-- Preserve existing standalone positions from the previous release.
		handle:SetPoint("CENTER", self, side == "left" and "LEFT" or "RIGHT", x, y)
	else
		local base = self.capBasePoints[side]
		handle:SetPoint(base[1], base[2], base[3], base[4] + x, base[5] + y)
	end
end

function BlizzardArt:Unlock()
	Bar.Unlock(self)
	if self.leftCap and not self.applyingCapLayout then self:UpdateCapHandles() end
end

function BlizzardArt:Lock()
	Bar.Lock(self)
	if self.leftCapHandle then self.leftCapHandle:Hide(); self.rightCapHandle:Hide() end
end

function BlizzardArt:ApplyConfig()
	local config = BlizzardArtMod.db.profile
	-- One-time migration to the requested standalone endcap layout.
	if not config.standaloneCapsInitialized then
		config.endCapsOnly = true
		config.standaloneCapsInitialized = true
	end
	self.applyingCapLayout = true
	Bar.ApplyConfig(self, config)
	self.applyingCapLayout = nil

	if not config.position.x then
		self:ClearAllPoints()
		self:SetPoint("BOTTOM", UIParent, "BOTTOM", config.artLayout == "ONEBAR" and -256 or -512, 48)
	end

	if self.modernArtBorder then self.modernArtBorder:Show() end
	self.leftCap:Show()
	self.rightCap:Show()

	-- MODERN artwork is only supported in WoW 10.0+
	if not Bartender4.Features.ModernArtwork and (config.artLayout == "MODERN" or config.artLayout == "MODERNARTCLASSIC") then
		config.artLayout = "CLASSIC"
	end

	if Bartender4.Features.ModernArtwork and config.artLayout == "MODERN" then
		-- hide all the classic artwork
		self.barTex0:Hide()
		self.barTex1:Hide()
		self.barTex1b:Hide()
		self.barTex2:Hide()
		self.barTex3:Hide()
		self.barTex3b:Hide()

		SetCustomCap(self.leftCap, "Left", config)
		SetCustomCap(self.rightCap, "Right", config)

		if Bartender4.GameType.Forever then
			self.leftCap:SetSize(95, 95)
			self.leftCap:ClearAllPoints()
			self.leftCap:SetPoint("BOTTOMRIGHT", self.modernArtParent, "BOTTOMLEFT", 9, -4)

			self.rightCap:SetSize(95, 95)
			self.rightCap:ClearAllPoints()
			self.rightCap:SetPoint("BOTTOMLEFT", self.modernArtParent, "BOTTOMRIGHT", -8, -4)
		else
			self.leftCap:SetSize(98, 98)
			self.leftCap:ClearAllPoints()
			self.leftCap:SetPoint("BOTTOMRIGHT", self.modernArtParent, "BOTTOMLEFT", 9, -22)

			self.rightCap:SetSize(98, 98)
			self.rightCap:ClearAllPoints()
			self.rightCap:SetPoint("BOTTOMLEFT", self.modernArtParent, "BOTTOMRIGHT", -8, -22)
		end

		-- show the modern NineSlice border/background
		self.modernArtParent:Show()

		-- hide the modern NineSlice MenuBag border
		if self.nineSliceMenuBagParent then
			self.nineSliceMenuBagParent:Hide()
		end

		if self.modernMenuArt then
			self.modernMenuArt:Hide()
		end

		-- show button art
		self:CreateModernButtonArt()

		self:SetSize(577, 61)
	elseif Bartender4.Features.ModernArtwork and config.artLayout == "MODERNARTCLASSIC" then --modern art, classic layout
		-- hide all the classic artwork
		self.barTex0:Hide()
		self.barTex1:Hide()
		self.barTex1b:Hide()
		self.barTex2:Hide()
		self.barTex3:Hide()
		self.barTex3b:Hide()

		SetCustomCap(self.leftCap, "Left", config)
		SetCustomCap(self.rightCap, "Right", config)

		if Bartender4.GameType.Forever then
			self.leftCap:SetSize(95, 95)
			self.leftCap:ClearAllPoints()
			self.leftCap:SetPoint("BOTTOMRIGHT", self.modernArtParent, "BOTTOMLEFT", 9, -5)

			self.rightCap:SetSize(95, 95)
			self.rightCap:ClearAllPoints()
			self.rightCap:SetPoint("BOTTOMLEFT", self.modernArtParent, "BOTTOMRIGHT", 592, -5)
		else
			self.leftCap:SetSize(98, 98)
			self.leftCap:ClearAllPoints()
			self.leftCap:SetPoint("BOTTOMRIGHT", self.modernArtParent, "BOTTOMLEFT", 10, -15)

			self.rightCap:SetSize(98, 98)
			self.rightCap:ClearAllPoints()
			self.rightCap:SetPoint("BOTTOMLEFT", self.modernArtParent, "BOTTOMRIGHT", 558, -15)
		end

		-- show the modern NineSlice border
		self.modernArtParent:Show()

		-- show button art
		self:CreateModernButtonArt()

		if Bartender4.GameType.MainlineStandard then
			-- show the modern NineSlice MenuBag border
			self.nineSliceMenuBagParent:Show()

			-- show menu & bag background
			if not self.modernMenuArt then
				self.modernMenuArt = CreateFrame("Frame", nil, self.nineSliceMenuBagParent)
				self.modernMenuArt:SetAllPoints()

				self.modernMenuArt.BackgroundArt = self.modernMenuArt:CreateTexture(nil, "BACKGROUND")
				self.modernMenuArt.BackgroundArt:SetAllPoints()
				self.modernMenuArt.BackgroundArt:SetAtlas("ui-hud-actionbar-frame-background")
				self.modernMenuArt.BackgroundArt:SetColorTexture(0.1,0.1,0.1,1)

				self.modernMenuArt.Divider = CreateFrame("Frame", nil, self.modernMenuArt, "BT4ArtBarButtonRightDivider")
				self.modernMenuArt.Divider:SetPoint("LEFT", self.modernMenuArt, "RIGHT", -240, 0)
				self.modernMenuArt.Divider:SetPoint("TOP")
				self.modernMenuArt.Divider:SetPoint("BOTTOM")
			end
			self.modernMenuArt:Show()

			self:SetSize(1144, 61)
		else -- Forever
			-- show menu & bag background
			if not self.modernMenuArt then
				self.modernMenuArt = CreateFrame("Frame", nil, self.modernArtParent)
				self.modernMenuArt:SetPoint("TOPLEFT", self.modernArtParent, "TOPRIGHT", 10, -4)
				self.modernMenuArt:SetSize(302, 40)

				self.modernMenuArt.BorderArt = self.modernMenuArt:CreateTexture(nil, "BACKGROUND", nil, -3)
				self.modernMenuArt.BorderArt:SetAtlas("UI-HUD-ActionBar-Frame")
				self.modernMenuArt.BorderArt:SetPoint("TOPLEFT", self.modernMenuArt, "TOPLEFT", -8, 8)
				self.modernMenuArt.BorderArt:SetPoint("BOTTOMRIGHT", self.modernMenuArt, "BOTTOMRIGHT", 8, -8)

				self.modernMenuArt.BackgroundArt = self.modernMenuArt:CreateTexture(nil, "BACKGROUND", nil, -3)
				self.modernMenuArt.BackgroundArt:SetAtlas("UI-HUD-ActionBar-IconFrame-Background")
				self.modernMenuArt.BackgroundArt:SetPoint("TOPLEFT", self.modernMenuArt.BorderArt, "TOPLEFT", -13, 0)
				self.modernMenuArt.BackgroundArt:SetPoint("BOTTOMRIGHT", self.modernMenuArt.BorderArt, "BOTTOMRIGHT", 14, 4)
			end

			if not self.modernBagArt then
				self.modernBagArt = CreateFrame("Frame", nil, self.modernMenuArt)
				self.modernBagArt:SetPoint("TOPLEFT", self.modernMenuArt, "TOPRIGHT", 8, 0)
				self.modernBagArt:SetSize(300, 40)

				self.modernBagArt.BorderArt = self.modernBagArt:CreateTexture(nil, "BACKGROUND", nil, -3)
				self.modernBagArt.BorderArt:SetAtlas("UI-HUD-ActionBar-Frame")
				self.modernBagArt.BorderArt:SetPoint("TOPLEFT", self.modernBagArt, "TOPLEFT", -8, 8)
				self.modernBagArt.BorderArt:SetPoint("BOTTOMRIGHT", self.modernBagArt, "BOTTOMRIGHT", 8, -8)
			end
			self.modernMenuArt:Show()
			self.modernBagArt:Show()

			self:SetSize(1200, 61)
		end
	else
		self.barTex0:Show()
		self.barTex1:Show()

		if Bartender4.Features.ModernArtwork then
			self.modernArtParent:Hide()
			if self.nineSliceMenuBagParent then
				self.nineSliceMenuBagParent:Hide()
			end
		end

		self.leftCap:SetTexCoord(0, 1, 0, 1)
		self.leftCap:SetHeight(128)
		self.leftCap:SetWidth(128)
		self.leftCap:ClearAllPoints()
		self.leftCap:SetPoint("BOTTOM", self, "TOPLEFT", -32, -48)
		self.rightCap:SetHeight(128)
		self.rightCap:SetWidth(128)
		self.rightCap:SetTexCoord(1.0, 0.0, 0.0, 1.0) -- Horizontal mirror
		self.rightCap:ClearAllPoints()

		local showKeyRing = KeyRingButton and (not IsKeyRingEnabled or IsKeyRingEnabled()) and GetCVarBool("showKeyring") or nil

		if config.artSkin == "HUMAN" then -- Lions on the background of buttons
			self.barTex0:SetTexture("Interface\\MainMenuBar\\UI-MainMenuBar-Human")
			self.barTex1:SetTexture("Interface\\MainMenuBar\\UI-MainMenuBar-Human")
			if config.artLayout ~= "CLASSIC" then -- Human skin is actually outdated, for classic layout the second half is Dwarf anyway
				self.barTex2:SetTexture("Interface\\MainMenuBar\\UI-MainMenuBar-Human")
				self.barTex3:SetTexture("Interface\\MainMenuBar\\UI-MainMenuBar-Human")
			else
				self.barTex2:SetTexture("Interface\\MainMenuBar\\UI-MainMenuBar-Dwarf")
				self.barTex3:SetTexture("Interface\\MainMenuBar\\UI-MainMenuBar-Dwarf")
			end
		else -- Or griffins (default)
			self.barTex0:SetTexture("Interface\\MainMenuBar\\UI-MainMenuBar-Dwarf")
			self.barTex1:SetTexture("Interface\\MainMenuBar\\UI-MainMenuBar-Dwarf")
			self.barTex2:SetTexture("Interface\\MainMenuBar\\UI-MainMenuBar-Dwarf")
			self.barTex3:SetTexture("Interface\\MainMenuBar\\UI-MainMenuBar-Dwarf")
		end

		if config.leftCap == "NONE" then -- No left cap
			self.leftCap:Hide()
		elseif config.leftCap == "HUMAN" then -- Lion
			self.leftCap:SetTexture("Interface\\MainMenuBar\\UI-MainMenuBar-EndCap-Human")
			self.leftCap:Show()
		else -- Moonkin (replaces the default griffin)
			SetCustomCap(self.leftCap, "Left", config)
			self.leftCap:Show()
		end
		if config.rightCap == "NONE" then -- No right cap
			self.rightCap:Hide()
		elseif config.rightCap == "HUMAN" then -- Lion
			self.rightCap:SetTexture("Interface\\MainMenuBar\\UI-MainMenuBar-EndCap-Human")
			self.rightCap:Show()
		else -- Moonkin (replaces the default griffin)
			SetCustomCap(self.rightCap, "Right", config)
			self.rightCap:Show()
		end

		if MainMenuBarPerformanceBarFrame then
			MainMenuBarPerformanceBarFrame:Hide()
		end
		if config.artLayout == "CLASSIC" then -- Classical layout: one bar, micro menu and bags
			self:SetSize(1024, 53)
			self.barTex1:SetWidth(256)
			self.barTex1:SetTexCoord(0.0, 1.0, 0.58203125, 0.75) -- Second quarter of classic bar
			self.barTex1b:Hide()
			self.barTex2:Show()
			self.barTex3:Show()
			self.barTex3:SetWidth(256)

			self.barTex3b:Hide()
			self.rightCap:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 992, -48)

			if showKeyRing then
				self.barTex3:SetTexture("Interface\\MainMenuBar\\UI-MainMenuBar-KeyRing");
				self.barTex3:SetTexCoord(0, 1, 0.1640625, 0.5);
				self.barTex2:SetTexture("Interface\\MainMenuBar\\UI-MainMenuBar-KeyRing");
				self.barTex2:SetTexCoord(0, 1, 0.6640625, 1);
			else
				self.barTex3:SetTexture("Interface\\MainMenuBar\\UI-MainMenuBar-Dwarf")
				self.barTex3:SetTexCoord(0.0, 1.0, 0.08203125, 0.25)
				self.barTex2:SetTexture("Interface\\MainMenuBar\\UI-MainMenuBar-Dwarf")
				self.barTex2:SetTexCoord(0.0, 1.0, 0.33203125, 0.5)
			end

			if MainMenuBarPerformanceBarFrame and GetClassicExpansionLevel and GetClassicExpansionLevel() < 2 then
				MainMenuBarPerformanceBarFrame:SetParent(self)
				MainMenuBarPerformanceBarFrame:ClearAllPoints()
				if showKeyRing then
					MainMenuBarPerformanceBarFrame:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 774, -58)
				else
					MainMenuBarPerformanceBarFrame:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 781, -58)
				end
				MainMenuBarPerformanceBarFrame:Show()
				MainMenuBarPerformanceBarFrame:SetFrameLevel(self:GetFrameLevel() - 1)
			end
		elseif config.artLayout == "TWOBAR" then -- Two bars next to each other
			self:SetSize(1024, 53)
			self.barTex1:SetWidth(247) -- Tex1b will complement the other 9 pixels
			self.barTex1:SetTexCoord(0.0, 0.96484375, 0.58203125, 0.75) -- First 247 pixels of second quarter of classic bar
			self.barTex1b:Show() -- Tex1b is used here
			self.barTex2:Show()
			self.barTex2:SetTexCoord(0.0, 1.0, 0.83203125, 1.0) -- First quarter of classic bar, or: repeat of Tex0
			self.barTex3:Show()
			self.barTex3:SetWidth(247) -- Tex3 will complement the other 9 pixels
			self.barTex3:SetTexCoord(0.0, 0.96484375,  0.58203125, 0.75) -- First 247 pixels of second quarter of classic bar, or: repeat of Tex1
			self.barTex3b:Show() -- Tex3b is used here
			self.rightCap:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 992, -48)
		else -- Only one bar
			self:SetSize(512, 53) -- Half size, since it's only one bar wide
			self.barTex1:SetWidth(247) -- Tex1b will complement the other 9 pixels
			self.barTex1:SetTexCoord(0.0, 0.96484375, 0.58203125, 0.75) -- First 247 pixels of second quarter of classic bar
			self.barTex1b:Show() -- Tex1b is used here
			self.barTex2:Hide() -- Hide second half
			self.barTex3:Hide()
			self.barTex3b:Hide()
			self.rightCap:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 480, -48)
		end
	end
	-- Only the texture regions are resized; the parent bar, slots and scale stay unchanged.
	local capScale = BlizzardArtMod:GetEndcapScale()
	local modern = config.artLayout == "MODERN" or config.artLayout == "MODERNARTCLASSIC"
	self.capBasePoints = {}
	for _, side in ipairs({"left", "right"}) do
		local cap = self[side .. "Cap"]
		local width, height = cap:GetSize()
		-- Classic left cap was centered; keep its inner edge fixed as it grows.
		if config.artLayout == "ONEBAR" then
			cap:ClearAllPoints()
			if side == "left" then
				cap:SetPoint("BOTTOMRIGHT", self, "TOPLEFT", 0, -48)
			else
				cap:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 512, -48)
			end
		elseif not modern and side == "left" then
			cap:ClearAllPoints()
			cap:SetPoint("BOTTOMRIGHT", self, "TOPLEFT", -32 + width / 2, -48)
		end
		cap:SetSize(width * capScale, height * capScale)
		self.capBasePoints[side] = {cap:GetPoint(1)}
	end
	if config.endCapsOnly then
		for _, key in ipairs({"barTex0", "barTex1", "barTex1b", "barTex2", "barTex3", "barTex3b", "modernArtBorder", "modernArtParent", "nineSliceMenuBagParent", "modernMenuArt", "modernBagArt"}) do
			if self[key] then self[key]:Hide() end
		end
		if MainMenuBarPerformanceBarFrame then MainMenuBarPerformanceBarFrame:Hide() end
	end
	if not config.independentCaps.initialized then
		self:UpdateCapHandles() -- capture the old screen positions for migration
	end
	self.leftCap:Hide()
	self.rightCap:Hide()
	if self.leftCapHandle then self.leftCapHandle:Hide() end
	if self.rightCapHandle then self.rightCapHandle:Hide() end
end

BlizzardArt.ClickThroughSupport = false
function BlizzardArt:ControlClickThrough()
end


-- Standalone decoration module. These frames are direct children of UIParent,
-- never children of (or anchored to) any action bar or Blizzard artwork frame.
local Endcaps = Bartender4:NewModule("IndependentEndcaps", "AceEvent-3.0")
local sides = {"left", "right"}

function Endcaps:Config()
	return BlizzardArtMod.db.profile
end

-- Keep this controller alive even when the decorations themselves are disabled.
-- Bartender calls ToggleModule for all modules on profile changes.
function Endcaps:ToggleModule()
end

function Endcaps:InitializePositions()
	local c = self:Config()
	local d = c.independentCaps
	-- Convert the old relative-height slider to a shared vertical offset.
	-- Preserve existing visible positions and start the new slider at zero.
	if not d.verticalOffsetMigrated then
		if d.initialized and not d.alignHorizontally then
			local old = tonumber(d.verticalSpacing) or 0
			d.leftY, d.rightY = d.leftY - old / 2, d.rightY + old / 2
		end
		d.verticalSpacing = 0
		d.verticalOffsetMigrated = true
	end
	if d.initialized then return end
	local bar = BlizzardArtMod.bar
	local parentScale = UIParent:GetEffectiveScale()
	local centerX = UIParent:GetCenter()
	local bottomY = UIParent:GetBottom()
	local ratio = bar and bar:GetEffectiveScale() / parentScale or (tonumber(c.position.scale) or 1)
	d.spacing = math.max(-1000, math.min(1000, GetCapSpacing(c) * ratio))
	-- Match old visible locations and apparent size when available. If the old
	-- art bar was disabled, start around the bottom center instead.
	local sameProfile = bar and not bar.disabled and bar.config == c
	local legacyBase = (c.artLayout == "MODERN" or c.artLayout == "MODERNARTCLASSIC") and (Bartender4.GameType.Forever and 95 or 98) or 128
	d.baseSize = sameProfile and legacyBase * ratio or 128
	for _, side in ipairs(sides) do
		local sign = side == "left" and -1 or 1
		local handle = sameProfile and bar[side .. "CapHandle"]
		local x, y
		if handle then x, y = handle:GetCenter() end
		if x and y and centerX and bottomY then
			d[side .. "X"] = x * ratio - centerX - sign * d.spacing / 2
			d[side .. "Y"] = y * ratio - bottomY
		else
			d[side .. "X"] = sign * 320 + (tonumber(c[CapOffsetKey(c, side, "X")]) or 0) * ratio
			d[side .. "Y"] = 160 + (tonumber(c[CapOffsetKey(c, side, "Y")]) or 0) * ratio
		end
	end
	d.initialized = true
end

-- Visible alpha bounds of the supplied 1024x1024 textures (alpha >= 32).
-- Use the inner edge, not the center of the padded square texture, for equal gaps.
local visibleCapBounds = {
	MOONKIN = {Left = {232, 1013}, Right = {12, 994}},
	PALADIN = {Left = {502, 999}, Right = {21, 843}},
	MOONKIN_IRON = {Left = {11, 1012}, Right = {10, 1014}},
	PALADIN_IRON = {Left = {417, 1015}, Right = {9, 837}},
}

function Endcaps:ArtworkSide(side)
	local c = self:Config()
	local kind = c[side .. "Cap"]
	if kind == "CUSTOM_LEFT" then return "Left" end
	if kind == "CUSTOM_RIGHT" then return "Right" end
	local useLeft = side == "left"
	if c.independentCaps.swapArtwork then useLeft = not useLeft end
	return useLeft and "Left" or "Right"
end

function Endcaps:InnerEdgeOffset(side)
	local c = self:Config()
	local size = c.independentCaps.baseSize * BlizzardArtMod:GetEndcapScale()
	local kind = c[side .. "Cap"]
	local bounds = visibleCapBounds[ResolveCapTheme(c)][self:ArtworkSide(side)]
	-- Built-in lion texture is not bundled; use its full frame as a fallback.
	if kind == "HUMAN" or kind == "NONE" then bounds = {0, 1024} end
	return (bounds[side == "left" and 2 or 1] / 1024 - 0.5) * size
end

function Endcaps:HorizontalPosition(side)
	local d = self:Config().independentCaps
	local sign = side == "left" and -1 or 1
	if d.equalHorizontalGaps then
		return d.pairCenterX + sign * (d.pairHalfGap + d.spacing / 2) - self:InnerEdgeOffset(side)
	end
	return d[side .. "X"] + sign * d.spacing / 2
end

function Endcaps:CenterPair()
	if InCombatLockdown() then return end
	self:InitializePositions()
	local d = self:Config().independentCaps
	if not d.equalHorizontalGaps then
		local leftEdge = self:HorizontalPosition("left") + self:InnerEdgeOffset("left")
		local rightEdge = self:HorizontalPosition("right") + self:InnerEdgeOffset("right")
		d.pairHalfGap = (rightEdge - leftEdge) / 2 - d.spacing / 2
	end
	-- Sample Bar 1's center once; the endcaps remain independent afterwards.
	local bar = Bartender4.Bar.barregistry["1"]
	local centerX = UIParent:GetCenter()
	local x = bar and not bar.disabled and bar:GetCenter()
	d.pairCenterX = x and centerX and (x * bar:GetEffectiveScale() / UIParent:GetEffectiveScale() - centerX) or 0
	d.equalHorizontalGaps = true
	self:ApplyConfig()
end

function Endcaps:SetEqualHorizontalGaps(enabled)
	if InCombatLockdown() then return end
	self:InitializePositions()
	local d = self:Config().independentCaps
	if enabled then
		self:CenterPair()
	elseif d.equalHorizontalGaps then
		-- Bake the current positions back into free positioning without a jump.
		d.leftX = self:HorizontalPosition("left") + d.spacing / 2
		d.rightX = self:HorizontalPosition("right") - d.spacing / 2
		d.equalHorizontalGaps = false
		self:ApplyConfig()
	end
end

function Endcaps:Position(side)
	local d = self:Config().independentCaps
	local f = self.frames[side]
	local sign = side == "left" and -1 or 1
	f:ClearAllPoints()
	local y = d[side .. "Y"]
	if d.alignHorizontally then y = (d.leftY + d.rightY) / 2 end
	y = y + d.verticalSpacing
	f:SetPoint("CENTER", UIParent, "BOTTOM", self:HorizontalPosition(side), y)
end

function Endcaps:SetHorizontalAlignment(enabled)
	if InCombatLockdown() then return end
	self:InitializePositions()
	local d = self:Config().independentCaps
	if enabled then
		local y = (d.leftY + d.rightY) / 2
		d.leftY, d.rightY = y, y
	end
	d.alignHorizontally = enabled
	self:ApplyConfig()
end

function Endcaps:CreateCap(side)
	local f = CreateFrame("Frame", nil, UIParent)
	f:SetFrameStrata("LOW")
	f:EnableMouse(false)
	f.texture = f:CreateTexture(nil, "ARTWORK")
	f.texture:SetAllPoints()
	local h = CreateFrame("Button", nil, f)
	h:SetAllPoints()
	h:SetFrameStrata("HIGH")
	h:RegisterForDrag("LeftButton")
	h:EnableMouse(true)
	local bg = h:CreateTexture(nil, "OVERLAY")
	bg:SetAllPoints()
	bg:SetColorTexture(0.25, 1, 0.25, 0.25)
	local label = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	label:SetPoint("CENTER")
	label:SetText(side == "left" and "Left endcap" or "Right endcap")
	h:SetScript("OnDragStart", function(handle)
		if Bartender4.Locked or InCombatLockdown() then return end
		local x, y = GetCursorPosition()
		local d = self:Config().independentCaps
		local ox, oy = d[side .. "X"], d[side .. "Y"]
		local originalHalfGap = d.pairHalfGap
		if d.alignHorizontally then oy = (d.leftY + d.rightY) / 2 end
		handle:SetScript("OnUpdate", function()
			if Bartender4.Locked or InCombatLockdown() then handle:SetScript("OnUpdate", nil); return end
			local nx, ny = GetCursorPosition()
			local scale = UIParent:GetEffectiveScale()
			if d.equalHorizontalGaps then
				local sign = side == "left" and -1 or 1
				d.pairHalfGap = originalHalfGap + sign * (nx - x) / scale
				self:Position("left")
				self:Position("right")
			else
				d[side .. "X"] = ox + (nx - x) / scale
			end
			local newY = oy + (ny - y) / scale
			if d.alignHorizontally then
				d.leftY, d.rightY = newY, newY
				self:Position("left")
				self:Position("right")
			else
				d[side .. "Y"] = newY
				self:Position(side)
			end
		end)
	end)
	h:SetScript("OnDragStop", function(handle) handle:SetScript("OnUpdate", nil) end)
	h:SetScript("OnHide", function(handle) handle:SetScript("OnUpdate", nil) end)
	h:Hide()
	f.handle = h
	f:Hide()
	return f
end

function Endcaps:UpdateHandles()
	if not self.frames then return end
	for _, side in ipairs(sides) do
		local f = self.frames[side]
		f.handle:SetShown(f:IsShown() and not Bartender4.Locked and not InCombatLockdown())
	end
end

function Endcaps:OnEnable()
	if not self.frames then
		self.frames = {}
		for _, side in ipairs(sides) do self.frames[side] = self:CreateCap(side) end
		hooksecurefunc(Bartender4, "Unlock", function() self:UpdateHandles() end)
		hooksecurefunc(Bartender4, "Lock", function() self:UpdateHandles() end)
	end
	self:RegisterEvent("PLAYER_REGEN_ENABLED", "ApplyConfig")
	self:ApplyConfig()
end

function Endcaps:OnDisable()
	if self.frames then
		for _, side in ipairs(sides) do self.frames[side]:Hide() end
	end
end

function Endcaps:ApplyConfig()
	if InCombatLockdown() or not self.frames then return end
	self:InitializePositions()
	local c = self:Config()
	local d = c.independentCaps
	local size = d.baseSize * BlizzardArtMod:GetEndcapScale()
	for _, side in ipairs(sides) do
		local f = self.frames[side]
		local kind = c[side .. "Cap"]
		if kind == "HUMAN" then
			f.texture:SetTexture("Interface\\MainMenuBar\\UI-MainMenuBar-EndCap-Human")
			if side == "right" then f.texture:SetTexCoord(1, 0, 0, 1) else f.texture:SetTexCoord(0, 1, 0, 1) end
		else
			SetCustomCap(f.texture, self:ArtworkSide(side), c)
		end
		f:SetSize(size, size)
		self:Position(side)
		f:SetShown(d.enabled and kind ~= "NONE")
	end
	self:UpdateHandles()
end

function Endcaps:ResetPositions()
	if InCombatLockdown() then return end
	local d = self:Config().independentCaps
	d.leftX, d.leftY, d.rightX, d.rightY, d.spacing, d.verticalSpacing = -320, 160, 320, 160, 0, 0
	d.pairCenterX, d.pairHalfGap = 0, 250
	self:ApplyConfig()
end
