--[[
	Copyright (c) 2009, Hendrik "Nevcairiel" Leppkes < h.leppkes at gmail dot com >
	All rights reserved.
]]
local L = LibStub("AceLocale-3.0"):GetLocale("Bartender4")
local BT4ActionBars = Bartender4:NewModule("ActionBars", "AceEvent-3.0")

local ActionBar, ActionBar_MT

local abdefaults = {
	['**'] = Bartender4:Merge({
		enabled = true,
		buttons = 12,
		hidemacrotext = false,
		showgrid = false,
		flyoutDirection = "UP",
	}, Bartender4.StateBar.defaults),
	[1] = {
		states = {
			enabled = true,
			possess = true,
			actionbar = false,
			stance = {
				DRUID = { bear = 9, cat = 7, prowl = 8 },
				WARRIOR = { battle = 7, def = 8, berserker = 9 },
				ROGUE = { stealth = 7, shadowdance = 7 },
				MONK = { tiger = 7, ox = 8, serpent = 9 },
			},
		},
		visibility = {
			vehicleui = false,
		},
	},
	[7] = {
		enabled = false,
	},
	[8] = {
		enabled = false,
	},
	[9] = {
		enabled = false,
	},
	[10] = {
		enabled = false,
	},
}

for page = 16, 18 do
	local visible = _G["MultiBar"..(page - 11).."_IsVisible"]
	abdefaults[page] = { enabled = visible and not not visible() or false }
end

local defaults = {
	profile = {
		actionbars = abdefaults,
	}
}

function BT4ActionBars:OnInitialize()
	self.db = Bartender4.db:RegisterNamespace("ActionBars", defaults)

	-- fetch the prototype information
	ActionBar = Bartender4.ActionBar
	ActionBar_MT = {__index = ActionBar}
end

local first = true
function BT4ActionBars:OnEnable()
	if first then
		self.playerclass = select(2, UnitClass("player"))
		self.actionbars = {}

		for _, i in ipairs(Bartender4.actionPages) do
			local config = self.db.profile.actionbars[i]
			if config.enabled then
				self.actionbars[i] = self:Create(i, config)
			else
				self:CreateBarOption(i, self.disabledoptions)
			end
		end

		self.talentEvents = CreateFrame("Frame")
		self.talentEvents:RegisterCustomEvent("PLAYER_TALENT_UPDATE_EX")
		self.talentEvents:RegisterCustomEvent("PLAYER_TALENT_ACTIVE_GROUP_REFRESH")
		local function refresh(frame)
			frame:SetScript("OnUpdate", nil)
			if not self:IsEnabled() then return end
			self:UpdateStates()
			local stance = Bartender4:GetModule("StanceBar")
			if stance:IsEnabled() and stance.bar then stance.bar:RefreshForms() end
		end
		self.talentEvents:SetScript("OnEvent", function(frame) frame:SetScript("OnUpdate", refresh) end)
		first = nil
	end

	self:RegisterEvent("UPDATE_BINDINGS", "ReassignBindings")
	self:RegisterEvent("UPDATE_SHAPESHIFT_FORMS", "UpdateStates")
	self:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED", "UpdateStates")
	self:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED", "UpdateStates")
	self:RegisterEvent("PLAYER_ENTERING_WORLD", "UpdateStates")
	self:ReassignBindings()
end

function BT4ActionBars:SetupOptions()
	if not self.options then
		-- empty table to hold the bar options
		self.options = {}

		-- template for disabled bars
		self.disabledoptions = {
			general = {
				type = "group",
				name = L["General Settings"],
				cmdInline = true,
				order = 1,
				args = {
					enabled = {
						type = "toggle",
						name = L["Enabled"],
						desc = L["Enable/Disable the bar."],
						set = function(info, v) if v then BT4ActionBars:EnableBar(info[2]) end end,
						get = function() return false end,
					}
				}
			}
		}

		-- iterate over bars and create their option tables
		for _, i in ipairs(Bartender4.actionPages) do
			local config = self.db.profile.actionbars[i]
			if config.enabled then
				self:CreateBarOption(i)
			else
				self:CreateBarOption(i, self.disabledoptions)
			end
		end
	end
end

-- Applys the config in the current profile to all active Bars
function BT4ActionBars:ApplyConfig()
	for _, i in ipairs(Bartender4.actionPages) do
		local config = self.db.profile.actionbars[i]
		-- make sure the bar has its current config object if it exists already
		if self.actionbars[i] then
			self.actionbars[i].config = config
		end
		if config.enabled then
			self:EnableBar(i)
		else
			self:DisableBar(i)
		end
	end
end

-- we do not allow to disable the actionbars module
function BT4ActionBars:ToggleModule()
	return
end

function BT4ActionBars:UpdateStates(event, unit)
	if event == "PLAYER_SPECIALIZATION_CHANGED" and unit and unit ~= "player" then return end
	if InCombatLockdown() then
		self.pendingStates = true
		return
	end
	for _, bar in self:GetAll() do
		if not bar.disabled then
			bar:UpdateStates()
			bar:ForAll("Update")
		end
	end
end

function BT4ActionBars:ReassignBindings()
	if self.assigning or not self.actionbars then return end
	if InCombatLockdown() then
		self.pendingBindings = true
		return
	end
	self.assigning = true
	local renamed
	for i = 1, 120 do
		local old = ("CLICK BT4Button%dSecure:LeftButton"):format(i)
		for _, key in ipairs({GetBindingKey(old)}) do
			if key ~= "" and SetBinding(key, "CLICK BT4Button"..i..":LeftButton") then
				renamed = true
			end
		end
	end
	if renamed then SaveBindings(GetCurrentBindingSet() or 1) end

	for id, bar in self:GetAll() do
		ClearOverrideBindings(bar)
		if not bar.disabled and bar.buttons then
			local prefix = Bartender4.bindingPrefixes[id]
			if prefix then
				for i = 1, bar.numbuttons do
					for _, key in ipairs({GetBindingKey(prefix..i)}) do
						SetOverrideBindingClick(bar, false, key, bar.buttons[i]:GetName(), "LeftButton")
					end
				end
			end
			bar:ForAll("UpdateHotkeys")
		end
	end
	Bartender4:UpdateBindingDriver()
	self.assigning = nil
end

function BT4ActionBars:Create(id, config)
	local id = tostring(id)
	local bar = setmetatable(Bartender4.StateBar:Create(id, config, (L["Bar %s"]):format(id)), ActionBar_MT)
	bar.module = self

	self:CreateBarOption(id)

	bar:ApplyConfig()

	return bar
end

function BT4ActionBars:DisableBar(id)
	id = tonumber(id)
	local bar = self.actionbars[id]
	if not bar then return end

	bar.config.enabled = false
	ClearOverrideBindings(bar)
	bar:Disable()
	self:CreateBarOption(id, self.disabledoptions)
end

function BT4ActionBars:EnableBar(id)
	id = tonumber(id)
	local bar = self.actionbars[id]
	local config = self.db.profile.actionbars[id]
	config.enabled = true
	if not bar then
		bar = self:Create(id, config)
		self.actionbars[id] = bar
		self:ReassignBindings()
	else
		bar.disabled = nil
		bar.numbuttons = nil
		self:CreateBarOption(id)
		bar:ApplyConfig(config)
	end
	if not Bartender4.Locked then
		bar:Unlock()
	end
end

function BT4ActionBars:GetAll()
	return pairs(self.actionbars)
end

function BT4ActionBars:ForAll(method, ...)
	for _, bar in self:GetAll() do
		local func = bar[method]
		if func then
			func(bar, ...)
		end
	end
end
