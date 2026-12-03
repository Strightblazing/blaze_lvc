--[[
---------------------------------------------------
LUXART VEHICLE CONTROL V3 (FOR FIVEM)
---------------------------------------------------
FILE: PLUGINS/trailer_support/UI/cl_menu.lua
PURPOSE: Trailer Support plugin menu (ox_lib)
---------------------------------------------------
This program is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version. See <https://www.gnu.org/licenses/>.
---------------------------------------------------
]]

if trailer_masterswitch then
	local doors = { Lang:t('plugins.ts_door_fl'), Lang:t('plugins.ts_door_fr'), Lang:t('plugins.ts_door_rl'), Lang:t('plugins.ts_door_rr'), Lang:t('plugins.ts_door_hood'), Lang:t('plugins.ts_door_trunk'), Lang:t('plugins.ts_door_extra1'), Lang:t('plugins.ts_door_extra2'), Lang:t('plugins.ts_door_bombbay') }

	local function IsTrailerSet()
		return trailer ~= nil and trailer ~= 0 and DoesEntityExist(trailer)
	end

	local OpenTrailerExtrasMenu, OpenTrailerDoorsMenu

	function OpenTrailerMenu(back_fn, start_index)
		local m = LVCMenu.New()
		local trailer_set = IsTrailerSet()

		LVCMenu.Button(m, Lang:t('plugins.ts_current'), Lang:t('plugins.ts_current_desc'), nil, { right = TRAIL:GetTrailerDisplayName(), close = false })

		if TRAIL.custom_toggles_set and trailer_set then
			for _, custom_tog_table in ipairs(TRAIL.TBL) do
				LVCMenu.Button(m, custom_tog_table[1], Lang:t('plugins.ts_shortcut_desc', { shortcut = custom_tog_table[1] }), function()
					for _, custom_tog in pairs(custom_tog_table[2]) do
						TRAIL:SetExtraState(custom_tog.Trailer, custom_tog.Extra, custom_tog.State)
					end
				end, { close = false })
			end
		end

		if trailer_set then
			local function back() OpenTrailerMenu(back_fn) end
			LVCMenu.Submenu(m, Lang:t('plugins.ts_menu_extras_button'), Lang:t('plugins.ts_menu_extras_desc'), function() OpenTrailerExtrasMenu(back) end)
			LVCMenu.Submenu(m, Lang:t('plugins.ts_menu_doors_button'), Lang:t('plugins.ts_menu_doors_desc'), function() OpenTrailerDoorsMenu(back) end)
		end

		LVCMenu.Show('lvc_trailersettings', LVCMenu.Title(Lang:t('plugins.menu_ts')), m, back_fn, start_index)
	end

	OpenTrailerExtrasMenu = function(back_fn)
		local m = LVCMenu.New()
		local function AddExtras(entity, prefix)
			if entity == nil or not DoesEntityExist(entity) then return end
			for extra_id = 1, 14 do
				if DoesExtraExist(entity, extra_id) then
					LVCMenu.Checkbox(m, ('%s: %s'):format(LVCMenu.Clean(prefix), LVCMenu.Clean(Lang:t('plugins.ts_extra', { extra = extra_id }))),
						Lang:t('plugins.ts_extra_desc', { extra = extra_id }), IsVehicleExtraTurnedOn(entity, extra_id), function(checked)
							SetVehicleExtra(entity, extra_id, not checked)
						end)
				end
			end
		end
		AddExtras(veh, Lang:t('plugins.ts_truck_separator'))
		AddExtras(trailer, Lang:t('plugins.ts_trailer_separator'))
		LVCMenu.Show('lvc_trailerextras', LVCMenu.Title(Lang:t('plugins.ts_menu_extras')), m, back_fn)
	end

	OpenTrailerDoorsMenu = function(back_fn)
		local m = LVCMenu.New()
		local function AddDoors(entity, prefix)
			if entity == nil or not DoesEntityExist(entity) then return end
			for door_index, door_name in ipairs(doors) do
				local door_num = door_index - 1
				if DoesVehicleHaveDoor(entity, door_num) then
					LVCMenu.Button(m, ('%s: %s'):format(LVCMenu.Clean(prefix), LVCMenu.Clean(door_name)), Lang:t('plugins.ts_door_desc', { door = door_name }), function()
						if GetVehicleDoorAngleRatio(entity, door_num) > 0 then
							SetVehicleDoorShut(entity, door_num, true)
						else
							SetVehicleDoorOpen(entity, door_num, true, false)
						end
					end, { close = false })
				end
			end
		end
		AddDoors(veh, Lang:t('plugins.ts_truck_separator'))
		AddDoors(trailer, Lang:t('plugins.ts_trailer_separator'))
		LVCMenu.Show('lvc_trailerdoors', LVCMenu.Title(Lang:t('plugins.ts_menu_doors')), m, back_fn)
	end
end
