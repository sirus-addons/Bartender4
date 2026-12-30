--[[
	Copyright (c) 2009, Hendrik "Nevcairiel" Leppkes < h.leppkes at gmail dot com >
	All rights reserved.
]]
local L = LibStub("AceLocale-3.0"):GetLocale("Bartender4")
-- register module
local MicroMenuMod = Bartender4:NewModule("MicroMenu", "AceHook-3.0")

-- fetch upvalues
local ButtonBar = Bartender4.ButtonBar.prototype

-- create prototype information
local MicroMenuBar = setmetatable({}, {__index = ButtonBar})

local table_insert = table.insert

local defaults = { profile = Bartender4:Merge({
	enabled = true,
	vertical = false,
	visibility = {
		possess = false,
	},
	padding = -3,
	position = {
		scale = 0.8,
	},
}, Bartender4.ButtonBar.defaults) }

function MicroMenuMod:OnInitialize()
	self.db = Bartender4.db:RegisterNamespace("MicroMenu", defaults)
	self:SetEnabledState(self.db.profile.enabled)
end

function MicroMenuMod:OnEnable()
	if not self.bar then
		self.bar = setmetatable(Bartender4.ButtonBar:Create("MicroMenu", self.db.profile, L["Micro Menu"]), {__index = MicroMenuBar})
		local buttons = {}

		for _, name in ipairs(SHARED_BARTENDER4_MICROMENU_BUTTONS or MICRO_BUTTONS) do
			local button = _G[name]
			if button then
				button.ClearSetPoint = self.bar.ClearSetPoint
				table_insert(buttons, button)
			end
		end
		self.bar.buttons = buttons
		self.button_count = #buttons
		if self.optionobject then self.optionobject.table.general.args.rows.max = self.button_count end
	end
	self:SecureHook("UpdateMicroButtons", "RestoreButtons")
	self:SecureHook(MicroMenu, "Layout", "RestoreButtons")
	self.bar:Enable()
	self:ToggleOptions()
	self:ApplyConfig()
end

function MicroMenuMod:ApplyConfig()
	self.bar:ApplyConfig(self.db.profile)
end

function MicroMenuMod:RestoreButtons()
	if not self:IsEnabled() or self.restoring then return end
	local parent = MicroMenu:GetParent()
	if parent ~= self.bar and parent ~= MicroMenuContainer and (parent ~= OverrideActionBar or Bartender4.db.profile.blizzardVehicle) then return end
	if InCombatLockdown() then
		self.pendingLayout = true
		return
	end
	self.restoring = true
	if parent ~= self.bar then
		MicroMenu:SetParent(self.bar)
		MicroMenu:ClearAllPoints()
		MicroMenu:SetPoint("TOPLEFT", self.bar, "TOPLEFT")
	end
	MicroMenu:SetScale(1)
	self.bar:UpdateButtonLayout()
	self.restoring = nil
end

MicroMenuBar.button_width = 32
MicroMenuBar.button_height = 40
MicroMenuMod.button_count = #MICRO_BUTTONS

function MicroMenuBar:ApplyConfig(config)
	ButtonBar.ApplyConfig(self, config)

	if not self.config.position.x then
		self:ClearSetPoint("CENTER", -105, 30)
		self:SavePosition()
	end

	MicroMenuMod:RestoreButtons()
end
