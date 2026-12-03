--[[
---------------------------------------------------
LUXART VEHICLE CONTROL V3 (FOR FIVEM)
---------------------------------------------------
FILE: PLUGINS/takedowns/UI/cl_menu.lua
PURPOSE: Takedowns plugin menu (ox_lib)
---------------------------------------------------
This program is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version. See <https://www.gnu.org/licenses/>.
---------------------------------------------------
]]

function OpenTakedownsMenu(back_fn, start_index)
	local m = LVCMenu.New()

	LVCMenu.List(m, Lang:t('plugins.tkd_integration'), Lang:t('plugins.tkd_integration_desc'),
		{ Lang:t('plugins.tkd_integration_off'), Lang:t('plugins.tkd_integration_set_highbeam'), Lang:t('plugins.tkd_integration_highbeam_set_tkd') },
		tkd_mode, function(index) tkd_mode = index end, nil, { close = false })

	LVCMenu.List(m, Lang:t('plugins.tkd_position'), Lang:t('plugins.tkd_position_desc'),
		{ '1', '2', '3', '4' }, tkd_scheme, function(index) tkd_scheme = index end, nil, { close = false })

	local function StepList(label, desc, min, max, step, get, set)
		local values, index = LVCMenu.Steps(min, max, step, get())
		LVCMenu.List(m, label, desc, values, index, function(i) set(min + (i - 1) * step) end, nil, { close = false })
	end

	StepList(Lang:t('plugins.tkd_intensity'), Lang:t('plugins.tkd_intensity_desc'), 15, 150, 15, function() return tkd_intensity end, function(v) tkd_intensity = v end)
	StepList(Lang:t('plugins.tkd_radius'), Lang:t('plugins.tkd_radius_desc'), 9, 90, 9, function() return tkd_radius end, function(v) tkd_radius = v end)
	StepList(Lang:t('plugins.tkd_distance'), Lang:t('plugins.tkd_distance_desc'), 25, 250, 25, function() return tkd_distance end, function(v) tkd_distance = v end)
	StepList(Lang:t('plugins.tkd_falloff'), Lang:t('plugins.tkd_falloff_desc'), 200, 2000, 200, function() return tkd_falloff end, function(v) tkd_falloff = v end)

	LVCMenu.Show('lvc_tkdsettings', LVCMenu.Title(Lang:t('plugins.menu_tkd')), m, back_fn, start_index)
end
