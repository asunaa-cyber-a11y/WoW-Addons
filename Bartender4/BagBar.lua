--[[
	Copyright (c) 2009-2017, Hendrik "Nevcairiel" Leppkes < h.leppkes at gmail dot com >
	All rights reserved.
]]
local _, Bartender4 = ...

local L = LibStub("AceLocale-3.0"):GetLocale("Bartender4")
-- register module
local BagBarMod = Bartender4:NewModule("BagBar")

-- fetch upvalues
local ButtonBar = Bartender4.ButtonBar.prototype

-- create prototype information
local BagBar = setmetatable({}, {__index = ButtonBar})

local defaults = { profile = Bartender4.Util:Merge({
	enabled = true,
	verticalAlignment = "CENTER",
	onebag = false,
	onebagreagents = true,
	keyring = true,
	keyringSize = 1, -- fraction of a normal bag button
	visibility = {
		possess = false,
	},
}, Bartender4.ButtonBar.defaults) }

function BagBarMod:OnInitialize()
	self.db = Bartender4.db:RegisterNamespace("BagBar", defaults)
	self:SetEnabledState(self.db.profile.enabled)
end

local noopFunc = function() end

-- anchor a bag button through the original functions of its frame type, see detachButtonFromBagsBar
local function clearSetPoint(btn, ...)
	local methods = getmetatable(btn).__index
	methods.ClearAllPoints(btn)
	methods.SetPoint(btn, ...)
end

-- The bags bar of the Blizzard UI anchors every bag button to itself whenever it runs its layout: on every update of
-- the edit mode layout, when the bag bar expands or collapses, and from callbacks that hold on to the layout function
-- directly, which cannot be hooked. Instead of moving the buttons back afterwards, they are made immune to it, once:
-- their SetPoint and ClearAllPoints do nothing, and the bar positions them through the original functions.
local function detachButtonFromBagsBar(button)
	button.SetPoint = noopFunc
	button.ClearAllPoints = noopFunc
	button.ClearSetPoint = clearSetPoint

	-- the bag bar of the Blizzard UI hides the bag slots when it is collapsed
	if button.SetBarExpanded then
		button.SetBarExpanded = noopFunc
	end

	-- The layout also rotates the keyring to follow the orientation of the edit mode. Reset it to the horizontal
	-- orientation, in case a vertical layout was applied already, and keep it there. The keyring is only set up for
	-- this on clients that use it.
	if button.UpdateOrientation and button.initialWidth then
		button:UpdateOrientation(true)
		button.UpdateOrientation = noopFunc
	end
end

function BagBarMod:OnEnable()
	if not self.bar then
		self.bar = setmetatable(Bartender4.ButtonBar:Create("BagBar", self.db.profile, L["Bag Bar"]), {__index = BagBar})

		detachButtonFromBagsBar(MainMenuBarBackpackButton)
		detachButtonFromBagsBar(CharacterBag0Slot)
		detachButtonFromBagsBar(CharacterBag1Slot)
		detachButtonFromBagsBar(CharacterBag2Slot)
		detachButtonFromBagsBar(CharacterBag3Slot)
		if CharacterReagentBag0Slot then
			detachButtonFromBagsBar(CharacterReagentBag0Slot)
		end
		if KeyRingButton then
			detachButtonFromBagsBar(KeyRingButton)
		end
	end

	if Bartender4.Features.Keyring and KeyRingButton then
		KeyRingButton:SetScript("OnShow", nil)
	end

	self.bar:Enable()
	self:ToggleOptions()
	self:ApplyConfig()
end

function BagBarMod:OnDisable()
	if self.bar then self.bar:RefreshDreamBags(false, true) end
	Bartender4.modulePrototype.OnDisable(self)
end

function BagBarMod:ApplyConfig()
	self.bar:ApplyConfig(self.db.profile)
end

function BagBar:ApplyConfig(config)
	ButtonBar.ApplyConfig(self, config)

	if not self.config.position.x then
		self:ClearSetPoint("CENTER", 142, -18)
		self:SavePosition()
	end

	self:FeedButtons()
	self:UpdateButtonLayout()
end

local function MasqueButtonType(button)
	if button == CharacterReagentBag0Slot then
		return "ReagentBag"
	elseif button == MainMenuBarBackpackButton then
		return "Backpack"
	else
		return "BagSlot"
	end
end

-- Dream's regular square-button skin is also used by our Micro Menu.
-- Keep the actual bag buttons intact for clicks, drag/drop, tooltips and updates;
-- only their presentation is replaced while Dream is selected.
local function BagIcon(button)
	local name = button:GetName()
	return button.icon or button.Icon or (name and (_G[name .. "IconTexture"] or _G[name .. "Icon"]))
end

local function BagCount(button)
	local name = button:GetName()
	local count = button.Count or button.count or (name and _G[name .. "Count"])
	if (type(count) == "table" or type(count) == "userdata") and count.GetText then return count end
end

local function RestoreBagArt(visual)
	for region, alpha in pairs(visual.originalAlpha) do
		region:SetAlpha(alpha)
		visual.originalAlpha[region] = nil
	end
end

local function SuppressBagRegion(visual, region)
	if not region or not region.GetAlpha or not region.SetAlpha then return end
	local alpha = region:GetAlpha()
	if visual.originalAlpha[region] == nil or alpha ~= 0 then
		visual.originalAlpha[region] = alpha
	end
	if alpha ~= 0 then region:SetAlpha(0) end
end

local function SuppressBagArt(button, visual, count)
	-- Include quality borders, slot backgrounds and any old Masque layers, not
	-- just the normal texture. The proxy is a child frame, not a native region.
	for _, region in ipairs({button:GetRegions()}) do
		if region:GetObjectType() == "Texture" then SuppressBagRegion(visual, region) end
	end
	SuppressBagRegion(visual, BagIcon(button))
	SuppressBagRegion(visual, count)
end

function BagBar:CreateDreamBag(button)
	self.dreamBags = self.dreamBags or {}
	local visual = self.dreamBags[button]
	if visual then return visual end
	visual = CreateFrame("Frame", nil, button)
	visual:EnableMouse(false)
	visual:SetPoint("CENTER", button, "CENTER")
	visual:SetSize(24, 24)
	visual:Hide()
	visual.originalAlpha = {}
	visual.icon = visual:CreateTexture(nil, "BACKGROUND")
	visual.icon:SetAllPoints()
	visual.pushed = visual:CreateTexture(nil, "ARTWORK")
	visual.pushed:Hide()
	visual.highlight = visual:CreateTexture(nil, "HIGHLIGHT")
	visual.highlight:Hide()
	visual.count = visual:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	visual.count:SetPoint("BOTTOMRIGHT", visual, "BOTTOMRIGHT", -2, 2)
	visual.count:SetJustifyH("RIGHT")
	visual.count:SetDrawLayer("OVERLAY", 7)
	self.dreamBags[button] = visual
	return visual
end

function BagBar:UnskinBagButton(button)
	local mode = self.bagSkinModes and self.bagSkinModes[button]
	if mode == "dream" then
		local visual = self.dreamBags[button]
		self.MasqueGroup:RemoveButton(visual)
		visual:Hide()
		RestoreBagArt(visual)
	elseif mode == "native" then
		self.MasqueGroup:RemoveButton(button)
	end
	if self.bagSkinModes then self.bagSkinModes[button] = nil end
end

function BagBar:SkinBagButton(button, dream)
	local group = self.MasqueGroup
	if not group then return end
	self.bagSkinModes = self.bagSkinModes or {}
	local mode = dream and "dream" or (button ~= KeyRingButton and "native" or nil)
	if self.bagSkinModes[button] == mode then return end
	self:UnskinBagButton(button)
	if mode == "dream" then
		local visual = self:CreateDreamBag(button)
		local size = math.max(1, math.min(button:GetWidth(), button:GetHeight(), self.button_width, self.button_height))
		visual:SetSize(size, size)
		visual.size = size
		group:AddButton(visual, {Icon = visual.icon, Normal = false, Pushed = visual.pushed, Highlight = visual.highlight}, "Default", true)
	elseif mode == "native" then
		if not button.MasqueButtonData then
			button.MasqueButtonData = {Button = button, Icon = button.icon}
		end
		group:AddButton(button, button.MasqueButtonData, MasqueButtonType(button))
	end
	self.bagSkinModes[button] = mode
end

local function RefreshDreamBag(button, visual, size)
	local source = BagIcon(button)
	local texture = source and source.GetTexture and source:GetTexture()
	local atlas = source and source.GetAtlas and source:GetAtlas()
	-- Prefer the equipped item's standalone icon when a slot uses an atlas.
	-- Atlas UVs cannot safely be combined with Dream's icon crop.
	if atlas or not texture or texture == 0 or texture == "" then
		local bagID = button == CharacterBag0Slot and 1 or button == CharacterBag1Slot and 2
			or button == CharacterBag2Slot and 3 or button == CharacterBag3Slot and 4
			or button == CharacterReagentBag0Slot and (Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag or 5)
		local toInventory = C_Container and C_Container.ContainerIDToInventoryID or ContainerIDToInventoryID
		local slot = bagID and toInventory and toInventory(bagID)
		texture = slot and GetInventoryItemTexture and GetInventoryItemTexture("player", slot)
			or button == KeyRingButton and "Interface\\Icons\\INV_Misc_Key_03"
			or button == MainMenuBarBackpackButton and "Interface\\Icons\\INV_Misc_Bag_08"
			or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag"
	end
	if visual.sourceTexture ~= texture then
		visual.icon:SetTexture(texture)
		visual.sourceTexture = texture
	end
	local enabled = not button.IsEnabled or button:IsEnabled()
	if source and source.GetVertexColor then
		local r, g, b = source:GetVertexColor()
		visual.icon:SetVertexColor(r, g, b)
	else
		local shade = enabled and 1 or 0.45
		visual.icon:SetVertexColor(shade, shade, shade)
	end
	if visual.icon.SetDesaturated then
		visual.icon:SetDesaturated(source and source.IsDesaturated and source:IsDesaturated() or false)
	end
	local count = BagCount(button)
	if count and count:IsShown() then
		local font, fontSize, flags = count:GetFont()
		if font and fontSize then visual.count:SetFont(font, fontSize, flags) end
		visual.count:SetTextColor(count:GetTextColor())
		visual.count:SetText(count:GetText())
		visual.count:Show()
	else
		visual.count:Hide()
	end
	visual:SetFrameLevel(button:GetFrameLevel() + 1)
	local resized = visual.size ~= size
	if resized then visual:SetSize(size, size); visual.size = size end
	visual:Show()
	SuppressBagArt(button, visual, count)
	visual.pushed:SetShown(enabled and button.GetButtonState and button:GetButtonState() == "PUSHED" or false)
	visual.highlight:SetDrawLayer("OVERLAY", 1)
	visual.highlight:SetShown(enabled and button:IsMouseOver())
	return resized
end

function BagBar:RefreshDreamBags(force, disabled)
	local group = self.MasqueGroup
	if not group or not group.db or not self.buttons then return end
	local dream = not disabled and not group.db.Disabled and group.db.SkinID == "Dream"
	local locked = InCombatLockdown and InCombatLockdown()
	local resize = false
	for _, button in ipairs(self.buttons) do
		if not locked then self:SkinBagButton(button, dream) end
		local mode = self.bagSkinModes and self.bagSkinModes[button]
		if mode == "dream" then
			local visual = self.dreamBags[button]
			if dream and button:IsShown() and button:GetParent() == self then
				local size = math.max(1, math.min(button:GetWidth(), button:GetHeight(), self.button_width, self.button_height))
				resize = RefreshDreamBag(button, visual, size) or resize
			else
				visual:Hide()
				RestoreBagArt(visual)
			end
		end
	end
	if dream and (resize or force) and not locked then group:ReSkin() end
end

function BagBar:SetupDreamBags()
	if self.dreamBagDriver or not self.MasqueGroup then return end
	local driver = CreateFrame("Frame", nil, self)
	local elapsed = 0
	-- Defer skin changes until outside the Masque callback, so its button table
	-- is never modified while Masque itself is iterating it.
	driver:SetScript("OnUpdate", function(_, delta)
		elapsed = elapsed + delta
		if elapsed >= 0.15 then
			elapsed = 0
			self:RefreshDreamBags()
		end
	end)
	self.dreamBagDriver = driver
end

BagBar.button_width = CharacterBag0Slot:GetWidth()
BagBar.button_height = CharacterBag0Slot:GetHeight()
BagBarMod.button_count = 6
function BagBar:FeedButtons()
	local count = 1
	local group = self.MasqueGroup

	if self.buttons then
		while next(self.buttons) do
			local btn = table.remove(self.buttons)
			-- park it on the hidden frame, so that it stays invisible even if the Blizzard UI shows it again
			btn:Hide()
			btn:SetParent(Bartender4.UIHider)

			if group then self:UnskinBagButton(btn) end
		end
	else
		self.buttons = {}
	end

	if Bartender4.Features.Keyring and KeyRingButton and self.config.keyring then
		table.insert(self.buttons, KeyRingButton)
		count = count + 1
	elseif KeyRingButton then
		-- the classic clients show the keyring again on every bag update
		KeyRingButton:Hide()
		KeyRingButton:SetParent(Bartender4.UIHider)
	end

	if Bartender4.Features.ReagentBag and CharacterReagentBag0Slot and (not self.config.onebag or self.config.onebagreagents) then
		table.insert(self.buttons, CharacterReagentBag0Slot)
		count = count + 1
	end

	if not self.config.onebag then
		table.insert(self.buttons, CharacterBag3Slot)
		table.insert(self.buttons, CharacterBag2Slot)
		table.insert(self.buttons, CharacterBag1Slot)
		table.insert(self.buttons, CharacterBag0Slot)

		count = count + 4
	end

	table.insert(self.buttons, MainMenuBarBackpackButton)

	for i,v in pairs(self.buttons) do
		v:SetParent(self)
		v:Show()

		if v ~= KeyRingButton then
			if not Bartender4.GameType.Mainline then
				v:ClearNormalTexture()
			end

		end
		if group then
			local dream = group.db and not group.db.Disabled and group.db.SkinID == "Dream"
			self:SkinBagButton(v, dream)
		end
	end
	self:SetupDreamBags()
	self:RefreshDreamBags(true)

	BagBarMod.button_count = count
	if BagBarMod.optionobject then
		BagBarMod.optionobject.table.general.args.rows.max = count
	end
end

function BagBar:UpdateButtonLayout()
	-- The native keyring is narrower than a bag slot. Reserve a normal bag
	-- cell for it and resize the real clickable button inside that cell.
	-- The other bags and their anchors stay unchanged as the slider moves.
	local keyring = KeyRingButton and self.buttons and self.buttons[1] == KeyRingButton and KeyRingButton
	if keyring then
		if not self.keyringLayoutDriver then
			local driver = CreateFrame("Frame", nil, self)
			driver:RegisterEvent("PLAYER_REGEN_ENABLED")
			driver:SetScript("OnEvent", function()
				if self.keyringLayoutPending then
					self.keyringLayoutPending = nil
					if BagBarMod:IsEnabled() then self:UpdateButtonLayout() end
				end
			end)
			self.keyringLayoutDriver = driver
		end
		if InCombatLockdown and InCombatLockdown() then
			self.keyringLayoutPending = true
			return
		end
		self.keyringLayoutPending = nil
		if not self.keyringLayoutSlot then
			local slot = CreateFrame("Frame", nil, self)
			slot:EnableMouse(false)
			function slot:ClearSetPoint(...)
				self:ClearAllPoints()
				self:SetPoint(...)
			end
			self.keyringLayoutSlot = slot
		end
		local slot = self.keyringLayoutSlot
		slot:SetSize(self.button_width, self.button_height)
		local factor = math.max(0.5, math.min(1, self.config.keyringSize or 1))
		keyring:SetSize(self.button_width * factor, self.button_height * factor)
		-- Only the layout routine sees the placeholder; skinning, click-through,
		-- tooltips and all bag operations still use the real button list.
		local buttons = self.buttons
		local layout = {slot}
		for i = 2, #buttons do layout[i] = buttons[i] end
		self.buttons = layout
		ButtonBar.UpdateButtonLayout(self)
		self.buttons = buttons
		keyring:ClearSetPoint("CENTER", slot, "CENTER", 0, 0)
		self:RefreshDreamBags(true)
	else
		ButtonBar.UpdateButtonLayout(self)
	end

	-- the backpack button is oversized, account for it here
	if Bartender4.GameType.MainlineStandard then
		local w, h = self:GetSize()
		self:SetSize(w + 14, h)
	end
end
