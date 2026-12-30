--[[
	Copyright (c) 2009, Hendrik "Nevcairiel" Leppkes < h.leppkes at gmail dot com >
	All rights reserved.
]]
local L = LibStub("AceLocale-3.0"):GetLocale("Bartender4")

local Bar = Bartender4.Bar.prototype

local function SetupOptions(self)
	local extra = self == Bartender4:GetModule("ExtraActionBar")
	if not self.options then
		self.optionobject = Bar:GetOptionObject()
		local enabled = {
			type = "toggle",
			order = 1,
			name = L["Enabled"],
			desc = extra and L["Extra Action Bar"] or L["Enable the Vehicle Bar"],
			disabled = function() return not extra and Bartender4.db.profile.blizzardVehicle end,
			get = function() return self.db.profile.enabled end,
			set = "ToggleModule",
			handler = self,
		}
		self.optionobject:AddElement("general", "enabled", enabled)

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
			order = extra and 31 or 30,
			type = "group",
			name = extra and L["Extra Action Bar"] or L["VehicleBar"],
			desc = extra and L["Extra Action Bar"] or L["Configure the VehicleBar"],
			childGroups = "tab",
		}
		Bartender4:RegisterBarOptions(extra and "ExtraActionBar" or "Vehicle", self.options)
	end
	self.options.args = self:IsEnabled() and self.optionobject.table or self.disabledoptions
end

Bartender4:GetModule("Vehicle").SetupOptions = SetupOptions
Bartender4:GetModule("ExtraActionBar").SetupOptions = SetupOptions
