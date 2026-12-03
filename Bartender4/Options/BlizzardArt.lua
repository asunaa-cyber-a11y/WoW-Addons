--[[
	Copyright (c) 2009, CMTitan
	Copyright (c) 2009-2017, Hendrik "Nevcairiel" Leppkes < h.leppkes at gmail dot com >
	Based on Nevcairiel's RepXPBar.lua
	All rights to be transferred to Nevcairiel upon inclusion into Bartender4.
	All rights reserved, otherwise.
]]
-- fetch upvalues
local _, Bartender4 = ...
local L = LibStub("AceLocale-3.0"):GetLocale("Bartender4")
local Bar = Bartender4.Bar.prototype

local BlizzardArtMod = Bartender4:GetModule("BlizzardArt")

function BlizzardArtMod:SetupOptions()
	if not self.options then
		self.optionobject = Bar:GetOptionObject()
		local enabled = {
			type = "toggle",
			order = 1,
			name = L["Enabled"],
			desc = L["Enable the Blizzard Art Bar"],
			get = function() return self.db.profile.enabled end,
			set = "ToggleModule",
			handler = self,
			width = "full",
		}
		self.optionobject:AddElement("general", "enabled", enabled)
		local layout = {
			type = "select",
			order = 40,
			name = L["Layout"],
			desc = L["Choose between the classic WoW layout and two variations"],
			values = Bartender4.Features.ModernArtwork and {MODERN=L["Modern"], MODERNARTCLASSIC=L["Modern Art, Classic"], CLASSIC=L["Classic"], ONEBAR="One Bar (Classic artwork)", TWOBAR=L["Two action bars"]} or {CLASSIC=L["Classic"], ONEBAR="One Bar (Classic artwork)", TWOBAR=L["Two action bars"]},
			get = function() return self.db.profile.artLayout end,
			set = function(info, val)
				if InCombatLockdown() then return end
				self.db.profile.artLayout = val
				if val == "ONEBAR" then
					self.db.profile.endCapsOnly = false
					self.db.profile.standaloneCapsInitialized = true
				end
				BlizzardArtMod:ApplyConfig()
			end,
		}
		self.optionobject:AddElement("general", "artlayout", layout)
		local background = {
			type = "select",
			order = 41,
			name = L["Empty button background"],
			desc = L["The background of button places where no buttons are placed"],
			values = {DWARF=L["Griffin"], HUMAN=L["Lion"]},
			get = function() return self.db.profile.artSkin end,
			set = function(info, val) self.db.profile.artSkin = val; BlizzardArtMod:ApplyConfig() end,
			hidden = function() return self.db.profile.artLayout == "MODERN" or self.db.profile.artLayout == "MODERNARTCLASSIC" end,
		}
		self.optionobject:AddElement("general", "artskin", background)
		local endcapleft = {
			type = "select",
			order = 42,
			name = L["Left ending"],
			desc = L["Choose the ending to the left"],
			values = {NONE=L["None"], DWARF="Custom theme", HUMAN=L["Lion"]},
			get = function() return self.db.profile.leftCap end,
			set = function(info, val) self.db.profile.leftCap = val; BlizzardArtMod:ApplyConfig() end,
			hidden = function() return self.db.profile.artLayout == "MODERN" or self.db.profile.artLayout == "MODERNARTCLASSIC" end,
		}
		self.optionobject:AddElement("general", "endcapleft", endcapleft)
		local endcapright = {
			type = "select",
			order = 43,
			name = L["Right ending"],
			desc = L["Choose the ending to the right"],
			values = {NONE=L["None"], DWARF="Custom theme", HUMAN=L["Lion"]},
			get = function() return self.db.profile.rightCap end,
			set = function(info, val) self.db.profile.rightCap = val; BlizzardArtMod:ApplyConfig() end,
			hidden = function() return self.db.profile.artLayout == "MODERN" or self.db.profile.artLayout == "MODERNARTCLASSIC" end,
		}
		self.optionobject:AddElement("general", "endcapright", endcapright)

		self.optionobject:AddElement("general", "capTheme", {
			type = "select", order = 43.5, width = "full",
			name = "Endcap theme",
			desc = "Automatic uses Paladin art for Paladins and Moonkin art for other classes. Choose a theme to override this for the current Bartender profile. In classic layouts, select Custom theme for the left and right endings.",
			values = {AUTO = "Automatic (by class)", MOONKIN = "Moonkin", PALADIN = "Undead Scarlet Paladin"},
			get = function() return self.db.profile.capTheme end,
			set = function(info, val) self.db.profile.capTheme = val; self:ApplyConfig() end,
			disabled = function() return InCombatLockdown() end,
		})

		self.optionobject:AddElement("general", "endcapScale", {
			type = "range", order = 43.6, width = "full",
			name = "Endcap scale",
			desc = "Resize only the left and right endcaps, not the action bar. Each theme remembers its own size. Paladin defaults to 200%; Moonkin defaults to 100%.",
			min = 0.25, max = 5, step = 0.05, bigStep = 0.1, isPercent = true,
			get = function() return self:GetEndcapScale() end,
			set = function(info, val) self:SetEndcapScale(val) end,
			disabled = function() return InCombatLockdown() end,
		})

		self.optionobject:AddElement("general", "endCapsOnly", {
			type = "toggle", order = 44, width = "full",
			name = "Endcaps only (hide bar artwork)",
			desc = "Hide action bar, micro menu and bag artwork. Uncheck to show the selected layout, including One Bar. Unlock Bartender to drag each endcap independently in either mode.",
			get = function() return self.db.profile.endCapsOnly end,
			set = function(info, val) self.db.profile.endCapsOnly = val; self:ApplyConfig() end,
			disabled = function() return InCombatLockdown() end,
		})
		self.optionobject:AddElement("general", "resetCapOffsets", {
			type = "execute", order = 45, name = "Reset endcap positions",
			func = function()
				self:ResetCapOffsets()
			end,
			disabled = function() return InCombatLockdown() end,
		})

		self.disabledoptions = {
			general = {
				type = "group",
				name = L["General Settings"],
				cmdInline = true,
				order = 1,
				args = {
					enabled = enabled,
				}
			}
		}
		self.options = {
			order = 101,
			type = "group",
			name = L["Blizzard Art Bar"],
			desc = L["The Blizzard Art Bar manages the background artwork to re-create a good looking bottom action bar cluster"],
			childGroups = "tab",
		}
		Bartender4:RegisterBarOptions("BlizzardArt", self.options)
	end
	self.options.args = self:IsEnabled() and self.optionobject.table or self.disabledoptions
end
