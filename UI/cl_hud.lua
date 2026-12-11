--[[
---------------------------------------------------
LUXART VEHICLE CONTROL V3 (FOR FIVEM)
---------------------------------------------------
Coded by Lt.Caine
ELS Clicks by Faction
Additional Modification by TrevorBarns
---------------------------------------------------
FILE: cl_hud.lua
PURPOSE: All HUD functions, callbacks, and GTA V 
		 front-end functions.
---------------------------------------------------
This program is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version.

This program is distributed in the hope that it will be useful,
but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
GNU General Public License for more details.

You should have received a copy of the GNU General Public License
along with this program.  If not, see <https://www.gnu.org/licenses/>.
---------------------------------------------------
]]
HUD = { }

local show_HUD = hud_first_default
local HUD_temp_hidden = false
local HUD_external_hidden = false	-- hidden by another resource (exports.blaze_lvc:SetHudHidden)
local HUD_scale
local HUD_pos 
local HUD_backlight_mode = 1 
local HUD_backlight_state = false

---------------------------------------------------------------------
--[[Gets initial HUD scale from JS]]
CreateThread(function()
	Wait(500)
	SendNUIMessage({
	  _type = 'hud:getHudScale',
	})
end)

---------------------------------------------------------------------
--[[Handles HUD back light control.]]
CreateThread(function()
	local current_backlight_state
	while true do
		if player_is_emerg_driver then
			while HUD:GetHudBacklightMode() == 1 and player_is_emerg_driver do
				local _, veh_lights, veh_headlights  = GetVehicleLightsState(veh)
				if veh_lights == 1 and veh_headlights == 0 and HUD:GetHudBacklightState() == false then
					HUD:SetHudBacklightState(true)
				elseif (veh_lights == 1 and veh_headlights == 1) or (veh_lights == 0 and veh_headlights == 1) and HUD:GetHudBacklightState() == false then
					HUD:SetHudBacklightState(true)
				elseif (veh_lights == 0 and veh_headlights == 0) and HUD:GetHudBacklightState() == true then
					HUD:SetHudBacklightState(false)
				end
				Wait(500)
			end
		end
		Wait(1000)
	end
end)

---------------------------------------------------------------------
--[[Handles hiding hud when hud is hidden or game is paused.]]
CreateThread(function()
	while true do
		if show_HUD or HUD_temp_hidden then
			if (not player_is_emerg_driver) or (IsHudHidden() == 1) or (IsPauseMenuActive() == 1) then
				if not HUD_temp_hidden then
					HUD:SetHudState(false, true)
					HUD_temp_hidden = true
				end
			elseif player_is_emerg_driver and (IsHudHidden() ~= 1) and (IsPauseMenuActive() ~= 1) and HUD_temp_hidden then
				HUD:SetHudState(true, true)
				HUD_temp_hidden = false
			end
		end
		Wait(500)
	end
end)

------------------------------------------------
--[[Getter for HUD State (whether hud is enabled).]]
function HUD:GetHudState()
	return show_HUD
end

--[[Setter for HUD State temp changes the state temporarily for pausing/hud hiding.]]
function HUD:SetHudState(state, temporary)
	local temporary = temporary or false
	if not temporary then
		show_HUD = state
	end
	HUD:SetItemState('hud', state and not HUD_external_hidden)
end

--[[Other resources (e.g. blaze_mechanic) hide the siren box for a while without touching the player's setting:
	exports.blaze_lvc:SetHudHidden(true) / exports.blaze_lvc:SetHudHidden(false)]]
exports('SetHudHidden', function(hidden)
	HUD_external_hidden = hidden == true
	HUD:SetItemState('hud', show_HUD and not HUD_temp_hidden and not HUD_external_hidden)
end)

------------------------------------------------
--[[Getter for HUD scale. Updates local save from JS and returns.]]
function HUD:GetHudScale()
	SendNUIMessage({
	  _type = 'hud:getHudScale'
	})
	return HUD_scale or 0.6
end

--[[HUD scale choices in the menu, in percent: 20% to 200% in 5% steps.]]
HUD.SCALE_STEPS = { }
for pct = 20, 200, 5 do
	HUD.SCALE_STEPS[#HUD.SCALE_STEPS + 1] = pct
end

--[[Setter for HUD scale. Updates JS & CSS. save = true also stores it right away (menu changes).]]
function HUD:SetHudScale(scale, save)
	scale = tonumber(scale)
	if scale == nil then return end
	scale = math.max(0.2, math.min(2.0, scale))
	HUD_scale = scale
	SendNUIMessage({
	  _type = 'hud:setHudScale',
	  scale = scale,
	})
	if save then
		STORAGE:SaveHUDSettings()
	end
end

--[[Callback for JS -> LUA to set HUD_scale with current CSS]]
RegisterNUICallback('hud:sendHudScale', function(scale, cb)
	HUD_scale = scale
	cb('ok')
end )

------------------------------------------------
--[[Toggles HUD images based on their state on/off]]
--	Blaze LVC: only message the HUD page when an item really changes (the main loop asks every frame
--	while the horn / manual is held, which used to be dozens of UI messages a second).
local item_cache = { }

function HUD:SetItemState(item, state)
	if state ~= nil and item_cache[item] == state then
		return
	end
	item_cache[item] = state
	SendNUIMessage({
	  _type = 'hud:setItemState',
	  item  = item,
	  state = state
	})
end

------------------------------------------------
--[[HUD Backlight Modes: 1 - auto, 2 - off, 3 - on]]
function HUD:GetHudBacklightMode()
	return HUD_backlight_mode
end

function HUD:SetHudBacklightMode(mode)
	if mode ~= nil then
		HUD_backlight_mode = mode
		
		if mode == 2 then
			HUD:SetHudBacklightState(false)
		elseif mode == 3 then
			HUD:SetHudBacklightState(true)	
		end
	end
end

function HUD:GetHudBacklightState()
	return HUD_backlight_state
end

function HUD:SetHudBacklightState(state)
	if state ~= nil then
		HUD_backlight_state = state
		if state then
			HUD:SetItemState('time', 'night')
		else
			HUD:SetItemState('time', 'day')
		end
		
		HUD:RefreshHudItemStates()
	end
end

------------------------------------------------
--[[Verifies HUD item states are correct]]
function HUD:RefreshHudItemStates()
	item_cache = { }	-- send everything again
	if state_lxsiren[veh] ~= nil and state_lxsiren[veh] > 0 or actv_lxsrnmute_temp then
		HUD:SetItemState('siren', true)
	else
		HUD:SetItemState('siren', false)
	end
	
	if state_pwrcall[veh] ~= nil and state_pwrcall[veh] > 0 then
		HUD:SetItemState('siren', true)
	end
	
	if state_airmanu[veh] ~= nil and state_airmanu[veh] > 0 then
		HUD:SetItemState('horn', true)
	else
		HUD:SetItemState('horn', false)
	end
	
	if state_tkd ~= nil and state_tkd[veh] ~= nil and state_tkd[veh] then
		HUD:SetItemState('tkd', true)
	else
		HUD:SetItemState('tkd', false)
	end
	
	if key_lock then
		HUD:SetItemState('lock', true)
	else
		HUD:SetItemState('lock', false)
	end
	
	if state_ta ~= nil and state_ta[veh] ~= nil then
		HUD:SetItemState('ta', state_ta[veh])
	else
		HUD:SetItemState('ta', 0)
	end	
	
	HUD:SetItemState('switch', LightsOn(veh))
end

------------------------------------------------
--[[Setter for HUD position, used when loading save data.]]
function HUD:SetHudPosition(data)
	HUD_pos = data
	SendNUIMessage({
	  _type = 'hud:setHudPosition',
	  pos = HUD_pos,
	})	
end

--[[Getter for HUD position, used when saving data.]]
function HUD:GetHudPosition()
	return HUD_pos
end

--[[Sets HUD position based off backup stored in JS, in case HUD is off screen.]]
function HUD:ResetPosition()
	SendNUIMessage({
	  _type = 'hud:resetPosition',
	})
end

--[[Callback for JS -> LUA to set HUD_pos with current position to save.]]
RegisterNUICallback( 'hud:setHudPositon', function(data, cb)
	if type(data) == 'table' and tonumber(data.scale) then
		-- resized with the mouse wheel in move mode
		HUD_scale = math.max(0.2, math.min(2.0, tonumber(data.scale)))
		data = { left = data.left, top = data.top }
	end
	HUD_pos = data
	STORAGE:SaveHUDSettings()
	cb('ok')
end )

------------------------------------------------
--[[Sets NUI focus for move mode.]]
local HUD_moving = false

function HUD:IsMoving()
	return HUD_moving
end

function HUD:SetMoveMode(state)
	HUD_moving = state == true
	PlayerHudMoveMode(HUD_moving)
	if state then
		SendNUIMessage({ _type = 'hud:moveStart' })
		LVCMenu.Notify(Lang:t('menu.hud_move_mode'), Lang:t('info.hud_move_start'), 10000)
	end
	SetNuiFocus( state, state )
end

--[[Leaves move mode when Backspace / Enter / right-click (saved) or Esc (cancelled) are pressed.]]
RegisterNUICallback( 'hud:setMoveState', function(data, cb)
	local on = type(data) == 'table' and data.state == true or data == true
	SetNuiFocus(on, on)
	HUD_moving = on
	if not on then
		local saved = type(data) == 'table' and data.saved == true
		LVCMenu.Notify(Lang:t('menu.hud_move_mode'), Lang:t(saved and 'info.hud_move_saved' or 'info.hud_move_cancelled'), 3000)
	end
	cb('ok')
end )

------------------------------------------------
--On screen notification, through ox_lib (or Wasabi UIKit, Config.UI) instead of GTA's feed.
--	GTA colour codes pick the type: red = warning, green = success, anything else = info.
--	The same text updates the notification already showing instead of stacking a new one.
function HUD:ShowNotification(text, override)
	override = override or false
	if debug_mode or override then
		text = tostring(text)
		local kind = 'info'
		if text:find('~r~', 1, true) then
			kind = 'warning'
		elseif text:find('~g~', 1, true) then
			kind = 'success'
		end
		local clean = text:gsub('~n~', ' '):gsub('~%a~', ''):gsub('^%s+', ''):gsub('%s+$', '')
		BLVC_UI.Notify({ id = 'blvc_' .. clean, title = 'Blaze LVC', description = clean, type = kind, icon = 'bullhorn' })
	end
end

------------------------------------------------
--Drawn On Screen Text at X, Y
function HUD:ShowText(x, y, align, text, scale, label)
	scale = scale or 0.4
	SetTextJustification(align)
	SetTextFont(0)
	SetTextProportional(1)
	SetTextScale(0.0, scale)
	SetTextColour(128, 128, 128, 255)
	SetTextDropshadow(0, 0, 0, 0, 255)
	SetTextEdge(1, 0, 0, 0, 255)
	SetTextDropShadow()
	SetTextOutline()
	if text ~= nil then
		SetTextEntry('STRING')
		AddTextComponentString(text)
	else
		SetTextEntry(label)
	end
	DrawText(x, y)
	ResetScriptGfxAlign()
end

------------------------------------------------
--Full screen Confirmation Message
function HUD:FrontEndAlert(title, subtitle, options)
	AddTextEntry('FACES_WARNH2', title)
	AddTextEntry('QM_NO_0', subtitle)
	local result = -1
	while result == -1 do
		DrawFrontendAlert('FACES_WARNH2', 'QM_NO_0', 0, 0, '', 0, -1, 0, '', '', false, 0)
		HUD:ShowText(0.5, 0.75, 0, options, 0.75)
		if IsDisabledControlJustReleased(2, 202) then
			return false
		end		
		if IsDisabledControlJustReleased(2, 201) then
			return true
		end
		Wait(0)
	end
end

------------------------------------------------
--Get User Input from Keyboard
function HUD:KeyboardInput(input_title, existing_text, max_length)
	AddTextEntry('custom_keyboard_title', input_title)
	DisplayOnscreenKeyboard(1, 'custom_keyboard_title', '', existing_text, '', '', '', max_length) 

	while UpdateOnscreenKeyboard() ~= 1 and UpdateOnscreenKeyboard() ~= 2 do
		Wait(0)
	end
		
	if UpdateOnscreenKeyboard() ~= 2 then
		local result = GetOnscreenKeyboardResult() 
		Wait(500) 
		if result ~= '' then
			return result 
		else 
			return nil
		end
	else
		Wait(500)
		return nil 
	end
end