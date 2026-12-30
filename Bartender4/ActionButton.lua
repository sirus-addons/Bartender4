--[[
	Copyright (c) 2009, Hendrik "Nevcairiel" Leppkes < h.leppkes at gmail dot com >
	All rights reserved.
]]

local function GetPossessProxy(button)
	local action = button.action
	if not action or action < 121 or action > 122 or not button:GetAttribute("isSpecial") or not IsPossessBarVisible() then return end
	local slot = action - 120
	local texture, name, enabled = GetPossessInfo(slot)
	if enabled and texture then return slot, texture, name end
end

local Button = CreateFrame("CheckButton")
local Button_MT = {__index = Button}

local onEnter, onUpdate

-- upvalues
local _G = _G
local format = string.format
local IsUsableAction, IsActionInRange, GetActionTexture, ActionHasRange = IsUsableAction, IsActionInRange, GetActionTexture, ActionHasRange
local ATTACK_BUTTON_FLASH_TIME, RANGE_INDICATOR, TOOLTIP_UPDATE_TIME = ATTACK_BUTTON_FLASH_TIME, RANGE_INDICATOR, TOOLTIP_UPDATE_TIME

local Bartender4 = Bartender4
local LBF = LibStub("LibButtonFacade", true)
local KeyBound = LibStub("LibKeyBound-1.0")

Bartender4.Button = {}
Bartender4.Button.prototype = Button
Button.BT4init = true
function Bartender4.Button:Create(id, parent)
	local absid = (parent.id - 1) * 12 + id
	local name =  ("BT4Button%d"):format(absid)
	local button = setmetatable(CreateFrame("CheckButton", name, parent, "BT4ActionButtonTemplate"), Button_MT)
	-- work around for "blocked" message when using /click macros
	GetClickFrame(name)

	-- Backwards Compat to pre-4.2.0 button names/layout
	_G[name .. "Secure"] = button
	button.Secure = button

	button.rid = id
	local prefix = Bartender4.bindingPrefixes[tonumber(parent.id)]
	button.binding = prefix and prefix..id
	button:SetAttribute("slot", id)
	if id == 12 then
		button:SetAttribute("clickbutton", PossessButton2)
	elseif id <= 2 then
		button:SetAttribute("clickbutton", _G["PossessButton"..id])
	end
	button.id = absid
	button.parent = parent
	button.stateactions = {}

	button:SetRealNormalTexture("")
	local oldNT = _G[("%sNormalTexture"):format(name)]
	oldNT:Hide()

	button.normalTexture = button:CreateTexture(("%sBTNT"):format(name))
	button.normalTexture:SetWidth(66)
	button.normalTexture:SetHeight(66)
	button.normalTexture:ClearAllPoints()
	button.normalTexture:SetPoint("CENTER", 0, -1)
	button.normalTexture:Show()

	-- overwrite some scripts with out customized versions
	button:SetScript("OnEnter", onEnter)
	button:RegisterEvent("PET_BAR_UPDATE")
	button:RegisterUnitEvent("UNIT_FLAGS", "pet")
	button:RegisterUnitEvent("UNIT_AURA", "pet")
	button:SetScript("OnUpdate", onUpdate)
	button:SetScript("OnDragStart", nil) -- The secure OnDragStart wrap below inherits the taint of any handler we set here, and a tainted wrap cannot run its snippet; the snippet does the pickup, so leave it nothing to wrap.

	button.icon = _G[("%sIcon"):format(name)]
	button.border = _G[("%sBorder"):format(name)]
	button.cooldown = _G[("%sCooldown"):format(name)]
	button.macroName = _G[("%sName"):format(name)]
	button.hotkey = _G[("%sHotKey"):format(name)]
	button.count = _G[("%sCount"):format(name)]
	button.flash = _G[("%sFlash"):format(name)]
	button.flash:Hide()

	button:SetAttribute("type", "action")
	button:SetAttribute("checkmouseovercast", nil)
	button:SetAttribute("action", absid)
	button:SetAttribute("useparent-unit", nil);
	button:SetAttribute("useparent-actionpage", nil);
	button:SetAttribute("buttonlock", Bartender4.db.profile.buttonlock)

	button:UpdateSelfCast()

	parent:WrapScript(button, "OnDragStart", [[
		local action = self:GetAttribute("action")
		if action and self:GetAttribute("type") == "action" and (not self:GetAttribute("buttonlock") or IsModifiedClick("PICKUPACTION")) then
			return "action", action
		end
	]])

	if Bartender4.IsDF then
		parent:WrapScript(button, "OnAttributeChanged", [[
			if name ~= "showgrid" and name ~= "action" and name ~= "statehidden" and name ~= "isSpecial" then return end
			local action = self:GetAttribute("action")
			if self:GetAttribute("statehidden") then
				self:Hide(true)
			elseif self:GetAttribute("showgrid") > 0 or HasAction(action) or self:GetAttribute("isSpecial") then
				self:Show(true)
			else
				self:Hide(true)
			end
		]])
	end

	button:SetAttribute("UpdateAutoAssist", [[
		self:SetAttribute("assisttype", nil)
		self:SetAttribute("unit", nil)
		if self:GetAttribute("autoassist") then
			local action = self:GetAttribute("action")
			local type, id = GetActionInfo(action)
			if type == "spell" and id and id > 0 then
				if IsHelpfulSpell(id) then
					self:SetAttribute("assisttype", 1)
					self:SetAttribute("unit", G_assist_help)
				elseif IsHarmfulSpell(id) then
					self:SetAttribute("assisttype", 2)
					self:SetAttribute("unit", G_assist_harm)
				end
			end
		end
	]])

	button:SetAttribute('_childupdate-init', [[
		control:RunFor(self, self:GetAttribute("UpdateAutoAssist"))
	]])

	button:SetAttribute('_childupdate-state', [[
		self:SetAttribute("state", message)
		local action = self:GetAttribute("action-" .. message)
		if not action then return end
		local mode = self:GetParent():GetAttribute("mode")
		local slot = self:GetAttribute("slot")
		local proxy = not HasAction(action) and ((mode == "possess" and (slot <= 2 or slot == 12))
			or (mode == "vehicle" and slot == 12 and CanExitVehicle()))
		self:SetAttribute("isSpecial", proxy or nil)
		self:SetAttribute("type", proxy and "click" or "action")
		self:SetAttribute("action", action)
		if self:GetAttribute("autoassist") and not proxy then
			control:RunFor(self, self:GetAttribute("UpdateAutoAssist"))
		else
			self:SetAttribute("assisttype", nil)
			self:SetAttribute("unit", nil)
		end
	]])

	button:SetAttribute('_childupdate-assist-help', [[
		G_assist_help = message
		if self:GetAttribute("assisttype") == 1 then
			self:SetAttribute("unit", message)
		end
	]])

	button:SetAttribute('_childupdate-assist-harm', [[
		G_assist_harm = message
		if self:GetAttribute("assisttype") == 2 then
			self:SetAttribute("unit", message)
		end
	]])

	button.SecureInit = true

	if LBF and parent.LBFGroup then
		local group = parent.LBFGroup
		group:AddButton(button)
	end

	if button.parent.config.showgrid then
		button:ShowGrid()
	end

	button:UpdateOnClickDown()
	button:UpdateHotkeys()
	button:UpdateUsable()
	button:UpdateGrid()
	button:ToggleButtonElements()

	for page = 0,18 do
		local action = (page == 0) and button.id or (button.rid + (page - 1) * 12)
		button:SetStateAction(page, action)
	end

	return button
end

function onEnter(self)
	if not (Bartender4.db.profile.tooltip == "nocombat" and InCombatLockdown()) and Bartender4.db.profile.tooltip ~= "disabled" then
		self:SetTooltip(self)
	end
	KeyBound:Set(self)
end

function onUpdate(self, elapsed)
	if self.stateDirty then
		ActionButton_UpdateState(self)
		self.stateDirty = nil
	end
	if self.flashDirty then
		ActionButton_UpdateFlash(self)
		self.flashDirty = nil
	end
	if self.flashing == 1 then
		self.flashtime = self.flashtime - elapsed
		if self.flashtime <= 0 then
			local overtime = -self.flashtime
			if overtime >= ATTACK_BUTTON_FLASH_TIME then
				overtime = 0
			end
			self.flashtime = ATTACK_BUTTON_FLASH_TIME - overtime

			local flashTexture = self.flash
			if flashTexture:IsShown() then
				flashTexture:Hide()
			else
				flashTexture:Show()
			end
		end
	end

	if self.rangeTimer then
		self.rangeTimer = self.rangeTimer - elapsed
		if self.rangeTimer <= 0 then
			local valid = IsActionInRange(self.action)
			local outOfRange = valid == 0 or valid == false
			local changed = outOfRange ~= self.BT4OutOfRange
			self.BT4OutOfRange = outOfRange

			local oor = Bartender4.db.profile.outofrange
			if oor == "hotkey" then
				local hotkey = self.hotkey
				local hkshown = hotkey:GetText() == RANGE_INDICATOR
				if valid and hkshown then
					hotkey:Show()
				elseif hkshown then
					hotkey:Hide()
				end

				if self.BT4OutOfRange then
					local oorc = Bartender4.db.profile.colors.range
					hotkey:SetVertexColor(oorc.r, oorc.g, oorc.b)
				else
					hotkey:SetVertexColor(1.0, 1.0, 1.0)
				end
			elseif oor == "button" and changed then
				self:UpdateUsable()
			end
			self.rangeTimer = TOOLTIP_UPDATE_TIME
		end
	end
end
Bartender4.Button.onUpdate = onUpdate

local function updateIcon(self)
	if self.action then
		local possessSlot, possessTexture = GetPossessProxy(self)
		self.possessSlot = possessSlot
		if self:GetAttribute("isSpecial") and self.rid == 12 then
			if not LBF then
				self.normalTexture:SetTexCoord(0, 0, 0, 0)
			end
			self.icon:SetTexture("Interface\\Icons\\Spell_Shadow_SacrificialShield")
			self.icon:Show()
			self:UpdateUsable()
		elseif possessSlot then
			if not LBF then
				self.normalTexture:SetTexCoord(0, 0, 0, 0)
			end
			self.icon:SetTexture(possessTexture)
			self.icon:Show()
			self:UpdateUsable()
		elseif not LBF then
			if GetActionTexture(self.action) then
				self.normalTexture:SetTexCoord(0, 0, 0, 0)
			else
				self.normalTexture:SetTexCoord(-0.15, 1.15, -0.15, 1.17)
			end
		end
	else
		self.possessSlot = nil
	end
end

local function updateShown(self)
	if self:GetAttribute("statehidden") then
		self:Hide()
	elseif self:GetAttribute("showgrid") > 0 or HasAction(self.action) or self:GetAttribute("isSpecial") then
		self:Show()
	else
		self:Hide()
	end
end

local function updateFunc(self)
	local parent = self:GetParent()
	if not self.BT4init or not parent.BT4BarType then return end
	if self.eventsRegistered then
		self:RegisterEvent("ACTIONBAR_UPDATE_STATE")
		self:RegisterEvent("ACTIONBAR_UPDATE_COOLDOWN")
		self:RegisterEvent("LOSS_OF_CONTROL_UPDATE")
	elseif self:IsEventRegistered("LOSS_OF_CONTROL_UPDATE") then
		self:UnregisterEvent("LOSS_OF_CONTROL_UPDATE")
	end
	self:UpdateRange()
	updateIcon(self)
	self:SetNormalTexture(GetActionTexture(self.action) and "Interface\\Buttons\\UI-Quickslot2" or "Interface\\Buttons\\UI-Quickslot")

	if not InCombatLockdown() then
		updateShown(self)
	end

	if self.FlyoutArrow then
		if GetActionInfo(self.action) == "flyout" then
			local direction = self:GetAttribute("flyoutDirection") or "UP"
			local point = direction == "UP" and "TOP" or direction == "DOWN" and "BOTTOM" or direction
			self.FlyoutArrow:ClearAllPoints()
			self.FlyoutArrow:SetPoint("CENTER", self, point)
			SetClampedTextureRotation(self.FlyoutArrow, direction == "UP" and 0 or direction == "LEFT" and 270 or direction == "DOWN" and 180 or 90)
			self.FlyoutArrow:Show()
		else
			self.FlyoutArrow:Hide()
		end
	end

	if self.SecureInit and not InCombatLockdown() and self:GetAttribute("autoassist") and not self:GetAttribute("isSpecial") then
		parent:SetFrameRef("upd", self)
		parent:Execute([[
			local frame = self:GetFrameRef("upd")
			control:RunFor(frame, frame:GetAttribute("UpdateAutoAssist"))
		]])
	end
end

hooksecurefunc("ActionButton_Update", updateFunc)

if ActionBarButtonUpdateFrame then
	hooksecurefunc("ActionButton_CheckNeedsUpdate", function(self)
		if self.BT4init and self.needsUpdate then
			ActionBarButtonUpdateFrame:UnregisterFrame(self)
		end
	end)

	hooksecurefunc(ActionBarButtonEventsFrame, "ForEachFrame", function(_, func)
		if func ~= ActionButton_UpdateOverlayGlow then return end
		for _, page in ipairs(Bartender4.actionPages) do
			for i = 1, 12 do
				local button = _G["BT4Button"..((page - 1) * 12 + i)]
				if button and button.action then func(button) end
			end
		end
	end)
end

Button.SetRealNormalTexture = Button.SetNormalTexture
function Button:SetNormalTexture(...)
	self.normalTexture:SetTexture(...)
end

function Button:GetNormalTexture()
	return self.normalTexture
end

function Button:UpdateStates()
	self:SetAttribute("autoassist", self.parent.config.autoassist or self.parent.config.mouseover)
end

function Button:SetStateAction(state, action)
	self.stateactions[state] = action
	self:RefreshStateAction(state)
end

function Button:RefreshStateAction(state)
	local state = tonumber(state or self:GetAttribute("state")) or 0
	local action = self.stateactions[state]
	if not action then return end
	self:SetAttribute("action-"..state, action)
end

function Button:UpdateSelfCast()
	self:SetAttribute("checkselfcast", Bartender4.db.profile.selfcastmodifier and true or nil)
	self:SetAttribute("checkfocuscast", Bartender4.db.profile.focuscastmodifier and true or nil)
	self:SetAttribute("unit2", Bartender4.db.profile.selfcastrightclick and "player" or nil)
end

function Button:GetActionID()
	return self.action
end

function Button:Update()
	self:UpdateAction(true)
	self:UpdateHotkeys()
	self:ToggleButtonElements()
	self:UpdateRange()
end

function Button:UpdateAction(force)
	ActionButton_UpdateAction(self, force)
end

function Button:ToggleButtonElements()
	if self.parent.config.hidemacrotext then
		self.macroName:Hide()
	else
		self.macroName:Show()
	end
end

hooksecurefunc("ActionButton_UpdateHotkeys", function(self, ...)
	local parent = self:GetParent()
	if not self.BT4init or not parent.BT4BarType then return end

	self:UpdateHotkeys()
end)

function Button:UpdateHotkeys()
	local key = self:GetHotkey() or ""
	local hotkey = self.hotkey

	if key == "" or self.parent.config.hidehotkey then
		hotkey:SetText(RANGE_INDICATOR)
		if not LBF then
			hotkey:SetPoint("TOPLEFT", self, "TOPLEFT", 1, -2)
		end
		hotkey:Hide()
	else
		hotkey:SetText(key)
		if not LBF then
			hotkey:SetPoint("TOPLEFT", self, "TOPLEFT", -2, -2)
		end
		hotkey:Show()
	end
end

function Button:GetHotkey()
	local key = (self.binding and GetBindingKey(self.binding)) or GetBindingKey("CLICK "..self:GetName()..":LeftButton")
	return key and KeyBound:ToShortKey(key)
end

function Button:GetBindings()
	local keys, binding = ""

	if self.binding then
		binding = self.binding
		for i = 1, select('#', GetBindingKey(binding)) do
			local hotKey = select(i, GetBindingKey(binding))
			if keys ~= "" then
				keys = keys .. ', '
			end
			keys = keys .. GetBindingText(hotKey,'KEY_')
		end
	end

	binding = "CLICK "..self:GetName()..":LeftButton"
	for i = 1, select('#', GetBindingKey(binding)) do
		local hotKey = select(i, GetBindingKey(binding))
		if keys ~= "" then
			keys = keys .. ', '
		end
		keys = keys .. GetBindingText(hotKey,'KEY_')
	end

	return keys
end

function Button:SetKey(key)
	if self.id <= 12 then
		SetBinding(key, format("ACTIONBUTTON%d", self.id))
	else
		SetBinding(key, "CLICK "..self:GetName()..":LeftButton")
	end
end

function Button:ClearBindings()
	if self.binding then
		local binding = self.binding
		while GetBindingKey(binding) do
			SetBinding(GetBindingKey(binding), nil)
		end
	end
	local binding = "CLICK "..self:GetName()..":LeftButton"
	while GetBindingKey(binding) do
		SetBinding(GetBindingKey(binding), nil)
	end
end

local actionTmpl = "BT4 Bar %d Button %d"
function Button:GetActionName()
	return format(actionTmpl, self.parent.id, self.rid)
end

hooksecurefunc("ActionButton_UpdateUsable", function(self)
	if self.BT4init then
		self:UpdateUsable()
	end
end)

function Button:UpdateUsable()
	local isUsable, notEnoughMana = IsUsableAction(self.action)
	local icon = self.icon

	if Bartender4.db.profile.outofrange == "button" and self.BT4OutOfRange then
		local oorc = Bartender4.db.profile.colors.range
		icon:SetVertexColor(oorc.r, oorc.g, oorc.b)
	else
		if isUsable or self:GetAttribute("isSpecial") or self.possessSlot then
			icon:SetVertexColor(1.0, 1.0, 1.0)
		elseif notEnoughMana then
			local oomc = Bartender4.db.profile.colors.mana
			icon:SetVertexColor(oomc.r, oomc.g, oomc.b)
		else
			icon:SetVertexColor(0.4, 0.4, 0.4)
		end
	end
end

function Button:UpdateRange()
	if Bartender4.db.profile.outofrange == "none" or not ActionHasRange(self.action) then
		self.rangeTimer = nil
		self.BT4OutOfRange = nil
	else
		self.rangeTimer = 0
	end
	self.hotkey:SetVertexColor(1.0, 1.0, 1.0)
	self:UpdateUsable()
	onUpdate(self, 10)
end

function Button:SetTooltip()
	if ( GetCVar("UberTooltips") == "1" ) then
		GameTooltip_SetDefaultAnchor(GameTooltip, self)
	else
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	end

	if self.possessSlot then
		if GameTooltip.SetPossession then
			GameTooltip:SetPossession(self.possessSlot)
		else
			local _, name = GetPossessInfo(self.possessSlot)
			GameTooltip:SetText(name or "")
		end
		self.UpdateTooltip = self.SetTooltip
	elseif self:GetAttribute("isSpecial") then
		GameTooltip:SetText(LEAVE_VEHICLE)
		self.UpdateTooltip = self.SetTooltip
	else
		if ( GameTooltip:SetAction(self.action) ) then
			self.UpdateTooltip = self.SetTooltip
		else
			self.UpdateTooltip = nil
		end
	end
end

function Button:UpdateGrid()
	if not InCombatLockdown() then updateShown(self) end
end

function Button:ShowGrid()
	self:SetAttribute("showgrid", bit.bor(self:GetAttribute("showgrid") or 0, 8))
end

function Button:HideGrid()
	self:SetAttribute("showgrid", bit.band(self:GetAttribute("showgrid") or 0, bit.bnot(8)))
end

function Button:UpdateOnClickDown()
	self:SetAttribute("useOnKeyDown", not not Bartender4.db.profile.onkeydown)
	self:RegisterForClicks("AnyDown", "AnyUp")
end

function Button:ClearSetPoint(...)
	self:ClearAllPoints()
	self:SetPoint(...)
end

local possessWatcher = CreateFrame("Frame")
local specialSlots = { 1, 2, 12 }
local function RefreshSpecialButtons(bar, mode, changed)
	local refresh
	for _, slot in ipairs(specialSlots) do
		local button = bar.buttons[slot]
		if button and not button:GetAttribute("statehidden") and (mode == "possess" or slot == 12) then
			local action = button:GetAttribute("action")
			if action and (not changed or changed == 0 or changed == action) then
				local proxy = not HasAction(action) and (mode == "possess" or CanExitVehicle())
				if button:GetAttribute("type") ~= (proxy and "click" or "action") then refresh = true end
				if button:GetAttribute("isSpecial") then updateIcon(button) end
			end
		end
	end
	if not refresh then return end
	if InCombatLockdown() then
		possessWatcher:RegisterEvent("PLAYER_REGEN_ENABLED")
		return
	end
	bar:Execute([[control:ChildUpdate("state", self:GetAttribute("state"))]])
	for _, slot in ipairs(specialSlots) do
		local button = bar.buttons[slot]
		if button and not button:GetAttribute("statehidden") then button:UpdateAction(true) end
	end
end

possessWatcher:RegisterEvent("UPDATE_BONUS_ACTIONBAR")
possessWatcher:RegisterEvent("UPDATE_POSSESS_BAR")
possessWatcher:RegisterEvent("UPDATE_VEHICLE_ACTIONBAR")
possessWatcher:RegisterEvent("VEHICLE_UPDATE")
possessWatcher:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
possessWatcher:SetScript("OnEvent", function(self, event, slot)
	if event == "PLAYER_REGEN_ENABLED" then self:UnregisterEvent(event) end
	local changed = event == "ACTIONBAR_SLOT_CHANGED" and tonumber(slot)
	for _, page in ipairs(Bartender4.actionPages) do
		local bar = Bartender4.Bar.barregistry[tostring(page)]
		local mode = bar and not bar.disabled and bar.buttons and bar:GetAttribute("mode")
		if mode == "possess" or mode == "vehicle" then
			RefreshSpecialButtons(bar, mode, changed)
		end
	end
end)
