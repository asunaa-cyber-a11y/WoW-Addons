--[[
	Copyright (c) 2009-2017, Hendrik "Nevcairiel" Leppkes < h.leppkes at gmail dot com >
	All rights reserved.
]]
local _, Bartender4 = ...
local L = LibStub("AceLocale-3.0"):GetLocale("Bartender4")

local BagBarMod = Bartender4:GetModule("BagBar")

-- fetch upvalues
local ButtonBar = Bartender4.ButtonBar.prototype

function BagBarMod:SetupOptions()
	if not self.options then
		self.optionobject = ButtonBar:GetOptionObject()
		self.optionobject.table.general.args.rows.max = self.button_count
		local enabled = {
			type = "toggle",
			order = 1,
			name = L["Enabled"],
			desc = L["Enable the Bag Bar"],
			get = function() return self.db.profile.enabled end,
			set = "ToggleModule",
			handler = self,
			width = "full",
		}
		self.optionobject:AddElement("general", "enabled", enabled)

		local verticalAlignment = {
			type = "select",
			order = 79,
			name = L["Vertical Button Alignment"],
			desc = L["Vertical button alignment for this bar."],
			get = function() return self.db.profile.verticalAlignment end,
			set = function(info, state) self.db.profile.verticalAlignment = state; self.bar:UpdateButtonLayout() end,
			values = { TOP = L["TOP"], CENTER = L["CENTER"], BOTTOM = L["BOTTOM"] },
		}
		self.optionobject:AddElement("general", "verticalAlignment", verticalAlignment)

		local onebag = {
			type = "toggle",
			order = 80,
			name = L["One Bag"],
			desc = L["Only show one Bag Button in the BagBar."],
			get = function() return self.db.profile.onebag end,
			set = function(info, state) self.db.profile.onebag = state; self.bar:FeedButtons(); self.bar:UpdateButtonLayout() end,
		}
		self.optionobject:AddElement("general", "onebag", onebag)

		if Bartender4.Features.ReagentBag then
			local onebagreagents = {
				type = "toggle",
				order = 80.1,
				name = L["One Bag, Show Reagents"],
				desc = L["Show the Reagent Bag in One Bag mode"],
				get = function() return self.db.profile.onebagreagents end,
				width = 1.25,
				set = function(info, state) self.db.profile.onebagreagents = state; self.bar:FeedButtons(); self.bar:UpdateButtonLayout() end,
			}
			self.optionobject:AddElement("general", "onebagreagents", onebagreagents)
		end

		if Bartender4.Features.Keyring then
			local keyring = {
				type = "toggle",
				order = 80.5,
				name = L["Keyring"],
				desc = L["Show the keyring button."],
				get = function() return self.db.profile.keyring end,
				set = function(info, state) self.db.profile.keyring = state; self.bar:FeedButtons(); self.bar:UpdateButtonLayout() end,
			}
			self.optionobject:AddElement("general", "keyring", keyring)
			self.optionobject:AddElement("general", "keyringSize", {
				type = "range",
				order = 80.6,
				name = "Keyring size",
				desc = "Size of the keyring relative to the other bag buttons. 100% matches a normal bag slot. The other bags keep their positions.",
				min = 0.5, max = 1, step = 0.05, isPercent = true,
				get = function() return self.db.profile.keyringSize or 1 end,
				set = function(_, value)
					self.db.profile.keyringSize = value
					self.bar:UpdateButtonLayout()
				end,
				disabled = function() return not self.db.profile.keyring or (InCombatLockdown and InCombatLockdown()) end,
			})
		end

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
			order = 30,
			type = "group",
			name = L["Bag Bar"],
			desc = L["Manages the Backpack and all the extra bags"],
			childGroups = "tab",
		}
		Bartender4:RegisterBarOptions("BagBar", self.options)
	end
	self.options.args = self:IsEnabled() and self.optionobject.table or self.disabledoptions
end
