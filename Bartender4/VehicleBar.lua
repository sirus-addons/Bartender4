--[[
	Copyright (c) 2009, Hendrik "Nevcairiel" Leppkes < h.leppkes at gmail dot com >
	All rights reserved.
]]
local L = LibStub("AceLocale-3.0"):GetLocale("Bartender4")

-- register module
local Bar = Bartender4.Bar.prototype
local VehicleBar = setmetatable({}, {__index = Bar})
local defaults = { profile = Bartender4:Merge({
	enabled = true,
	visibility = { vehicleui = false },
}, Bartender4.Bar.defaults) }

local function RegisterBar(id, name, content, x, y, size)
	local module = Bartender4:NewModule(id, "AceHook-3.0")
	function module:OnInitialize()
		self.db = Bartender4.db:RegisterNamespace(id, defaults)
		self:SetEnabledState(self.db.profile.enabled and (id ~= "Vehicle" or not Bartender4.db.profile.blizzardVehicle))
	end

	function module:OnEnable()
		if not self.bar then
			self.bar = setmetatable(Bartender4.Bar:Create(id, self.db.profile, name), {__index = VehicleBar})
			self.bar.content = content
			self.bar.x, self.bar.y, self.bar.size = x, y, size
		end
		self.oldPoint = {content:GetPoint(1)}
		self.oldParent = content:GetParent()
		self.oldIgnore = content.ignoreFramePositionManager
		content.ignoreFramePositionManager = true
		content:SetParent(self.bar)
		if id == "Vehicle" then
			self:SecureHook("MainMenuBarVehicleLeaveButton_Update", "UpdateLayout")
		end
		self:SecureHook("UIParent_ManageFramePositions", "UpdateLayout")
		self:SecureHookScript(content, "OnShow", "UpdateLayout")
		self.bar:Enable()
		self:ToggleOptions()
		self:ApplyConfig()
	end

	function module:OnDisable()
		if not self.bar then return end
		content.ignoreFramePositionManager = self.oldIgnore
		content:SetParent(id == "Vehicle" and UIParent or self.oldParent)
		content:ClearAllPoints()
		if self.oldPoint[1] then content:SetPoint(unpack(self.oldPoint)) end
		Bartender4.modulePrototype.OnDisable(self)
	end

	function module:ApplyConfig()
		self.bar:ApplyConfig(self.db.profile)
	end

	function module:UpdateLayout()
		if not self:IsEnabled() or self.moving then return end
		if InCombatLockdown() then self.pendingLayout = true; return end
		self.moving = true
		self.bar:PerformLayout()
		self.moving = nil
	end
end

function VehicleBar:ApplyConfig(config)
	Bar.ApplyConfig(self, config)
	if not self.config.position.x then
		self:ClearSetPoint("CENTER", self.x, self.y)
		self:SavePosition()
	end
	self:PerformLayout()
end

function VehicleBar:PerformLayout()
	self:SetSize(max(self.size, self.content:GetWidth()), max(self.size, self.content:GetHeight()))
	self.content:ClearAllPoints()
	self.content:SetPoint("TOPLEFT", self, "TOPLEFT")
end

RegisterBar("Vehicle", L["Vehicle Bar"], MainMenuBarVehicleLeaveButton, 120, 27, 32)
RegisterBar("ExtraActionBar", L["Extra Action Bar"], ExtraAbilityContainer, 210, -100, 64)
