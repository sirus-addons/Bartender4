--[[
	Copyright (c) 2009, Hendrik "Nevcairiel" Leppkes < h.leppkes at gmail dot com >
	All rights reserved.
]]
local AceAddon = LibStub("AceAddon-3.0")
Bartender4 = AceAddon:NewAddon("Bartender4", "AceConsole-3.0", "AceEvent-3.0")
Bartender4.IsDF = EditModeManagerFrame ~= nil
Bartender4.actionPages = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 16, 17, 18 }
Bartender4.bindingPrefixes = {
	[1] = "ACTIONBUTTON",
	[3] = "MULTIACTIONBAR3BUTTON",
	[4] = "MULTIACTIONBAR4BUTTON",
	[5] = "MULTIACTIONBAR2BUTTON",
	[6] = "MULTIACTIONBAR1BUTTON",
	[16] = "MULTIACTIONBAR5BUTTON",
	[17] = "MULTIACTIONBAR6BUTTON",
	[18] = "MULTIACTIONBAR7BUTTON",
}

local L = LibStub("AceLocale-3.0"):GetLocale("Bartender4")

local UIHider = CreateFrame("Frame")
UIHider:Hide()
Bartender4.UIHider = UIHider

local LDB = LibStub("LibDataBroker-1.1", true)
local LDBIcon = LibStub("LibDBIcon-1.0", true)
local createLDBLauncher

local defaults = {
	profile = {
		tooltip = "enabled",
		buttonlock = false,
		outofrange = "button",
		colors = { range = { r = 0.8, g = 0.1, b = 0.1 }, mana = { r = 0.5, g = 0.5, b = 1.0 } },
		selfcastmodifier = true,
		focuscastmodifier = true,
		selfcastrightclick = false,
		snapping = true,
		blizzardVehicle = false,
		minimapIcon = {},
	}
}

Bartender4.CONFIG_VERSION = 3

function Bartender4:OnInitialize()
	self.db = LibStub("AceDB-3.0"):New("Bartender4DB", defaults)
	self.db.RegisterCallback(self, "OnProfileChanged", "UpdateModuleConfigs")
	self.db.RegisterCallback(self, "OnProfileCopied", "UpdateModuleConfigs")
	self.db.RegisterCallback(self, "OnProfileReset", "UpdateModuleConfigs")

	self:SetupOptions()

	self.Locked = true
	self:RegisterEvent("PLAYER_REGEN_DISABLED", "CombatLockdown")

	self:RegisterEvent("PLAYER_REGEN_ENABLED", "CombatEnded")

	if LDB then
		createLDBLauncher()
	end

	BINDING_HEADER_Bartender4 = "Bartender4"
	BINDING_NAME_BTTOGGLEACTIONBARLOCK = BINDING_NAME_TOGGLEACTIONBARLOCK or L["Button Lock"]
	for _, i in ipairs(self.actionPages) do
		if i > 1 then
			_G[('BINDING_HEADER_BT4BLANK%d'):format(i)] = "Bartender4 " .. L["Bar %s"]:format(i)
		end
		for k=1,12 do
			_G[("BINDING_NAME_CLICK BT4Button%d:LeftButton"):format(((i-1)*12)+k)] = ("Bartender4 %s %s"):format(L["Bar %s"]:format(i), L["Button %s"]:format(k))
		end
	end
	BINDING_HEADER_BT4PET = "Bartender4 " .. L["Pet Bar"]
	BINDING_HEADER_BT4STANCE = "Bartender4 " .. L["Stance Bar"]
	for k=1,10 do
		_G[("BINDING_NAME_CLICK BT4PetButton%d:LeftButton"):format(k)] = ("Bartender4 %s %s"):format(L["Pet Bar"], L["Button %s"]:format(k))
		_G[("BINDING_NAME_CLICK BT4StanceButton%d:LeftButton"):format(k)] = ("Bartender4 %s %s"):format(L["Stance Bar"], L["Button %s"]:format(k))
	end
end

function Bartender4:HideBlizzard()
	for _, bar in ipairs({ MainMenuBar, MultiBarBottomLeft, MultiBarBottomRight, MultiBarRight,
		MultiBarLeft, MultiBar5, MultiBar6, MultiBar7, StanceBar, PetActionBarFrame, PossessActionBar }) do
		for _, button in ipairs(bar.actionButtons) do
			button:SetAttribute("statehidden", true)
			button:Hide()
		end
		bar:SetParent(UIHider)
	end
end

function Bartender4:OnEnable()
	if InCombatLockdown() then
		self.pendingEnable = {}
		for _, module in self:IterateModules() do
			if module:IsEnabled() then
				self.pendingEnable[#self.pendingEnable + 1] = module
				module:SetEnabledState(false)
			end
		end
		return
	end
	self:HideBlizzard()
	self:UpdateBlizzardVehicle()
end

function Bartender4:CombatEnded()
	if self.pendingEnable then
		local modules = self.pendingEnable
		self.pendingEnable = nil
		self:OnEnable()
		for _, module in ipairs(modules) do module:Enable() end
		return
	end
	if self.pendingLock then
		self.pendingLock = nil
		self:Lock()
	end
	if self.pendingProfile then
		self.pendingProfile = nil
		self:UpdateModuleConfigs()
	end
	for _, module in self:IterateModules() do
		if module:IsEnabled() then
			if module.pendingLayout then
				module.pendingLayout = nil
				module:ApplyConfig()
			end
			if module.pendingStates then
				module.pendingStates = nil
				module:UpdateStates()
			end
			if module.pendingBindings then
				module.pendingBindings = nil
				module:ReassignBindings()
			end
		end
	end
end

function Bartender4:RegisterDefaultsKey(key, subdefaults)
	defaults.profile[key] = subdefaults

	self.db:RegisterDefaults(defaults)
end

function Bartender4:UpdateModuleConfigs()
	if InCombatLockdown() then
		self.pendingProfile = true
		return
	end
	local unlock = false
	if not self.Locked then
		self:Lock()
		unlock = true
	end

	for k,v in AceAddon:IterateModulesOfAddon(self) do
		v:ToggleModule()
		if v:IsEnabled() and type(v.ApplyConfig) == "function" then
			v:ApplyConfig()
		end
	end
	self:GetModule("ActionBars"):ForAll("ForAll", "SetAttribute", "buttonlock", self.db.profile.buttonlock)
	self.Bar:ForAll("UpdateOnClickDown")
	if LDB and LDBIcon then
		LDBIcon:Refresh("Bartender4", Bartender4.db.profile.minimapIcon)
	end

	self:UpdateBlizzardVehicle()

	if unlock then
		self:Unlock()
	end
end

function Bartender4:UpdateBlizzardVehicle()
	local native = self.db.profile.blizzardVehicle
	OverrideActionBar:SetParent(native and UIParent or UIHider)
	if native and MainMenuBarVehicleLeaveButton:GetParent() == MainMenuBar then
		MainMenuBarVehicleLeaveButton:SetParent(UIParent)
	end
	local module = self:GetModule("Vehicle")
	if native then
		module:Disable()
	elseif module.db and module.db.profile.enabled then
		module:Enable()
	end
	self.Bar:ForAll("ApplyVisibilityDriver")
	self:UpdateBindingDriver()
end

function Bartender4:UpdateBindingDriver()
	if not self.vehicleController then
		self.vehicleController = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
		self.vehicleController:SetAttribute("_onstate-bindings", [[
			self:ClearBindings()
			if newstate ~= "native" then return end
			for i = 1, 12 do
				local command = "ACTIONBUTTON"..i
				for j = 1, select("#", GetBindingKey(command)) do
					self:SetBinding(true, select(j, GetBindingKey(command)), command)
				end
				local click = "CLICK BT4Button"..i..":LeftButton"
				for j = 1, select("#", GetBindingKey(click)) do
					self:SetBinding(true, select(j, GetBindingKey(click)), command)
				end
			end
		]])
	end
	local controller = self.vehicleController
	UnregisterStateDriver(controller, "bindings")
	controller:SetAttribute("state-bindings", "default")
	local driver = self.db.profile.blizzardVehicle and "[overridebar][vehicleui]native;" or ""
	RegisterStateDriver(controller, "bindings", "[petbattle]native;"..driver.."default")
end

function Bartender4:CombatLockdown()
	self:Lock()
	LibStub("AceConfigDialog-3.0"):Close("Bartender4")
end

local getSnap, setSnap
do
	function getSnap()
		return Bartender4.db.profile.snapping
	end

	function setSnap(value)
		Bartender4.Bar:ForAll("StopDragging")
		Bartender4.db.profile.snapping = value
		LibStub("AceConfigRegistry-3.0"):NotifyChange("Bartender4")
	end
end

function Bartender4:ShowUnlockDialog()
	if not self.unlock_dialog then
		local f = CreateFrame('Frame', 'Bartender4Dialog', UIParent)
		f:SetFrameStrata('DIALOG')
		f:SetToplevel(true)
		f:EnableMouse(true)
		f:SetClampedToScreen(true)
		f:SetWidth(360)
		f:SetHeight(110)
		f:SetBackdrop{
			bgFile='Interface\\DialogFrame\\UI-DialogBox-Background' ,
			edgeFile='Interface\\DialogFrame\\UI-DialogBox-Border',
			tile = true,
			insets = {left = 11, right = 12, top = 12, bottom = 11},
			tileSize = 32,
			edgeSize = 32,
		}
		f:SetPoint('TOP', 0, -50)
		f:Hide()
		f:SetScript('OnShow', function() PlaySound('igMainMenuOption') end)
		f:SetScript('OnHide', function() PlaySound('gsTitleOptionExit') end)

		local tr = f:CreateTitleRegion()
		tr:SetAllPoints(f)

		local header = f:CreateTexture(nil, 'ARTWORK')
		header:SetTexture('Interface\\DialogFrame\\UI-DialogBox-Header')
		header:SetWidth(256); header:SetHeight(64)
		header:SetPoint('TOP', 0, 12)

		local title = f:CreateFontString(nil, 'ARTWORK')
		title:SetFontObject('GameFontNormal')
		title:SetPoint('TOP', header, 'TOP', 0, -14)
		title:SetText(L["Bartender4"])

		local desc = f:CreateFontString(nil, 'ARTWORK')
		desc:SetFontObject('GameFontHighlight')
		desc:SetJustifyV('TOP')
		desc:SetJustifyH('LEFT')
		desc:SetPoint('TOPLEFT', 18, -32)
		desc:SetPoint('BOTTOMRIGHT', -18, 48)
		desc:SetText(L["Bars unlocked. Move them now and click Lock when you are done."])

		local snapping = CreateFrame('CheckButton', 'Bartender4Snapping', f, 'OptionsCheckButtonTemplate')
		_G[snapping:GetName() .. 'Text']:SetText(L["Bar Snapping"])

		snapping:SetScript('OnShow', function(self)
			self:SetChecked(getSnap())
		end)

		snapping:SetScript('OnClick', function(self)
			setSnap(snapping:GetChecked())
		end)

		local lockBars = CreateFrame('Button', 'Bartender4DialogLock', f, 'OptionsButtonTemplate')
		lockBars:SetText(L["Lock"])

		lockBars:SetScript('OnClick', function(self)
			Bartender4:Lock()
			LibStub("AceConfigRegistry-3.0"):NotifyChange("Bartender4")
		end)

		--position buttons
		snapping:SetPoint('BOTTOMLEFT', 14, 10)
		lockBars:SetPoint('BOTTOMRIGHT', -14, 14)

		self.unlock_dialog = f
	end
	self.unlock_dialog:Show()
end

function Bartender4:HideUnlockDialog()
	if self.unlock_dialog then
		self.unlock_dialog:Hide()
	end
end

function Bartender4:Unlock()
	if InCombatLockdown() then
		self:Print(L["Cannot access options during combat."])
		return
	end
	if self.Locked then
		self.Locked = false
		Bartender4.Bar:ForAll("Unlock")
		self:ShowUnlockDialog()
	end
end

function Bartender4:Lock()
	if not self.Locked then
		if InCombatLockdown() then
			self.pendingLock = true
			for _, bar in self.Bar:GetAll() do bar.overlay:Hide() end
			self:HideUnlockDialog()
			return
		end
		self.Locked = true
		Bartender4.Bar:ForAll("Lock")
		self:HideUnlockDialog()
	end
end

function Bartender4:Merge(target, source)
	if type(target) ~= "table" then target = {} end
	for k,v in pairs(source) do
		if type(v) == "table" then
			target[k] = self:Merge(target[k], v)
		elseif target[k] == nil then
			target[k] = v
		end
	end
	return target
end

Bartender4.modulePrototype = {}
function Bartender4.modulePrototype:ToggleModule(info, value)
	if value ~= nil then
		self.db.profile.enabled = value
	else
		value = self.db.profile.enabled
	end
	if self == Bartender4:GetModule("Vehicle") and Bartender4.db.profile.blizzardVehicle then value = false end
	if value and not self:IsEnabled() then
		self:Enable()
	elseif not value and self:IsEnabled() then
		self:Disable()
	end
end

function Bartender4.modulePrototype:ToggleOptions()
	if self.options then
		self.options.args = self:IsEnabled() and self.optionobject.table or self.disabledoptions
	end
end

function Bartender4.modulePrototype:OnDisable()
	if not self.bar then return end
	if self.ReassignBindings then ClearOverrideBindings(self.bar) end
	-- assign new config table
	self.bar.config = self.db.profile
	self.bar:Disable()
	self:ToggleOptions()
end

Bartender4:SetDefaultModulePrototype(Bartender4.modulePrototype)

function createLDBLauncher()
	local L_BT_LEFT = L["|cffffff00Click|r to toggle bar lock"]
	local L_BT_RIGHT = L["|cffffff00Right-click|r to open the options menu"]

	local LDBObj = LibStub("LibDataBroker-1.1"):NewDataObject("Bartender4", {
		type = "launcher",
		label = "Bartender4",
		OnClick = function(_, msg)
			if msg == "LeftButton" then
				if Bartender4.Locked then
					Bartender4["Unlock"](Bartender4)
				else
					Bartender4["Lock"](Bartender4)
				end
			elseif msg == "RightButton" then
				if InCombatLockdown() then
					Bartender4:Print(L["Cannot access options during combat."])
				elseif LibStub("AceConfigDialog-3.0").OpenFrames["Bartender4"] then
					LibStub("AceConfigDialog-3.0"):Close("Bartender4")
				else
					LibStub("AceConfigDialog-3.0"):Open("Bartender4")
				end
			end
		end,
		icon = "Interface\\Icons\\INV_Drink_05",
		OnTooltipShow = function(tooltip)
			if not tooltip or not tooltip.AddLine then return end
			tooltip:AddLine("Bartender4")
			tooltip:AddLine(L_BT_LEFT)
			tooltip:AddLine(L_BT_RIGHT)
		end,
	})

	if LDBIcon then
		LDBIcon:Register("Bartender4", LDBObj, Bartender4.db.profile.minimapIcon)
	end
end
