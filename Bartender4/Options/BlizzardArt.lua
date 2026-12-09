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
		self.optionobject:AddElement("general", "endCapsOnly", {
			type = "toggle", order = 44, width = "full",
			name = "Hide bar artwork",
			desc = "Hide the art bar background. The separate Endcaps module is unaffected.",
			get = function() return self.db.profile.endCapsOnly end,
			set = function(info, val) self.db.profile.endCapsOnly = val; self:ApplyConfig() end,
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


local Endcaps = Bartender4:GetModule("IndependentEndcaps")
function Endcaps:SetupOptions()
	local function c() return self:Config() end
	local function d() return c().independentCaps end
	local function combat() return InCombatLockdown() end
	local function set(key, value)
		if combat() then return end
		c()[key] = value
		self:ApplyConfig()
	end
	local function setIndependent(key, value)
		if combat() then return end
		d()[key] = value
		self:ApplyConfig()
	end
	Bartender4:RegisterBarOptions("IndependentEndcaps", {
		type = "group", order = 102, name = "Endcaps",
		desc = "Independent decorative endcaps, separate from the Blizzard Art Bar.",
		args = {
			enabled = {
				type = "toggle", order = 1, width = "full", name = "Enabled",
				desc = "Show the endcaps even when the Blizzard Art Bar is disabled.",
				get = function() return d().enabled end,
				set = function(_, v) setIndependent("enabled", v) end,
				disabled = combat,
			},
			help = {type = "description", order = 2, name = "Unlock Bartender to drag each endcap anywhere on the screen. Moving, resizing or disabling the art bar does not affect these decorations."},
			theme = {
				type = "select", order = 3, width = "full", name = "Endcap theme",
				values = {
					AUTO = "Automatic (original colors)",
					AUTO_IRON = "Automatic (forged iron)",
					MOONKIN = "Moonkin - Icy Wrath (original)",
					PALADIN = "Undead Scarlet Paladin (original)",
					MOONKIN_IRON = "Moonkin - Forged Iron",
					PALADIN_IRON = "Undead Scarlet Paladin - Forged Iron",
				},
				sorting = {"AUTO", "AUTO_IRON", "MOONKIN", "MOONKIN_IRON", "PALADIN", "PALADIN_IRON"},
				get = function() return c().capTheme end,
				set = function(_, v) set("capTheme", v) end,
				disabled = combat,
			},
			left = {
				type = "select", order = 4, name = "Left ending",
				values = {NONE = "None", DWARF = "Custom theme (automatic side)", CUSTOM_LEFT = "Custom theme - left artwork", CUSTOM_RIGHT = "Custom theme - right artwork", HUMAN = "Lion"},
				sorting = {"DWARF", "CUSTOM_LEFT", "CUSTOM_RIGHT", "HUMAN", "NONE"},
				desc = "Choose either artwork from the selected theme. Explicit choices override the automatic swap.",
				get = function() return c().leftCap end,
				set = function(_, v) set("leftCap", v) end,
				disabled = combat,
			},
			right = {
				type = "select", order = 5, name = "Right ending",
				values = {NONE = "None", DWARF = "Custom theme (automatic side)", CUSTOM_LEFT = "Custom theme - left artwork", CUSTOM_RIGHT = "Custom theme - right artwork", HUMAN = "Lion"},
				sorting = {"DWARF", "CUSTOM_LEFT", "CUSTOM_RIGHT", "HUMAN", "NONE"},
				desc = "Choose either artwork from the selected theme. Explicit choices override the automatic swap.",
				get = function() return c().rightCap end,
				set = function(_, v) set("rightCap", v) end,
				disabled = combat,
			},
			swapArtwork = {
				type = "toggle", order = 5.5, width = "full", name = "Swap endcaps",
				desc = "Exchange the left and right custom artwork without moving the frames. Set both endings to Custom theme (automatic side) to swap the pair. Explicit artwork choices are not affected.",
				get = function() return d().swapArtwork end,
				set = function(_, v) setIndependent("swapArtwork", v) end,
				disabled = combat,
			},
			scale = {
				type = "range", order = 6, width = "full", name = "Endcap scale",
				desc = "Resize only the endcaps. Original and forged iron versions of the same class share their saved scale.",
				min = 0.25, max = 5, step = 0.05, bigStep = 0.1, isPercent = true,
				get = function() return BlizzardArtMod:GetEndcapScale() end,
				set = function(_, v)
					if combat() then return end
					local config = c()
					local _, class = UnitClass("player")
					local paladin = config.capTheme == "PALADIN" or config.capTheme == "PALADIN_IRON" or ((config.capTheme == "AUTO" or config.capTheme == "AUTO_IRON") and class == "PALADIN")
					set(paladin and "paladinCapScale" or "moonkinCapScale", v)
				end,
				disabled = combat,
			},
			spacing = {
				type = "range", order = 7, width = "full", name = "Horizontal spacing",
				desc = "Change total horizontal separation symmetrically. Negative values can cross the endcaps. Individual drag offsets are retained.",
				min = -5000, max = 5000, step = 2, bigStep = 20,
				get = function() return d().spacing end,
				set = function(_, v) setIndependent("spacing", v) end,
				disabled = combat,
			},
			verticalSpacing = {
				type = "range", order = 8, width = "full", name = "Vertical position",
				desc = "Move both endcaps up or down together. Positive values raise both; negative values lower both. Works with horizontal alignment enabled.",
				min = -1000, max = 1000, step = 2, bigStep = 20,
				get = function() return d().verticalSpacing end,
				set = function(_, v) setIndependent("verticalSpacing", v) end,
				disabled = combat,
			},
			alignHorizontally = {
				type = "toggle", order = 9, width = "full", name = "Keep endcaps horizontally aligned",
				desc = "Snap both endcap centers to the same height and keep them aligned when dragging. Horizontal positions remain independent.",
				get = function() return d().alignHorizontally end,
				set = function(_, v) self:SetHorizontalAlignment(v) end,
				disabled = combat,
			},
			equalHorizontalGaps = {
				type = "toggle", order = 9.1, width = "full", name = "Keep equal horizontal gaps",
				desc = "Align the visible inner artwork edges equally far from the pair center, compensating for transparent margins. Dragging horizontally adjusts both gaps. Disable for independent movement.",
				get = function() return d().equalHorizontalGaps end,
				set = function(_, v) self:SetEqualHorizontalGaps(v) end,
				disabled = combat,
			},
			centerPair = {
				type = "execute", order = 9.2, width = "full", name = "Center endcaps on Bar 1",
				desc = "Center the pair on Action Bar 1 (or the screen if Bar 1 is disabled) and enable equal horizontal gaps. The endcaps do not become attached to the bar.",
				func = function() self:CenterPair() end,
				disabled = combat,
			},
			pairCenterX = {
				type = "range", order = 9.3, width = "full", name = "Pair horizontal center",
				desc = "Shift both endcaps horizontally together, without changing the gap.",
				min = -5000, max = 5000, step = 1, bigStep = 10,
				get = function() return d().pairCenterX end,
				set = function(_, v) setIndependent("pairCenterX", v) end,
				disabled = function() return combat() or not d().equalHorizontalGaps end,
			},
			reset = {
				type = "execute", order = 10, name = "Reset endcap positions",
				desc = "Return both endcaps to the lower center of the screen and reset spacing to zero.",
				func = function() self:ResetPositions() end,
				disabled = combat,
			},
		},
	})
end
