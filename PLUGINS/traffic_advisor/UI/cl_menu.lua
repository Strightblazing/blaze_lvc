--[[
---------------------------------------------------
LUXART VEHICLE CONTROL V3 (FOR FIVEM)
---------------------------------------------------
FILE: PLUGINS/traffic_advisor/UI/cl_menu.lua
PURPOSE: Traffic Advisor plugin menu (ox_lib)
---------------------------------------------------
This program is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version. See <https://www.gnu.org/licenses/>.
---------------------------------------------------
]]

if ta_masterswitch then
	function OpenTrafficAdvisorMenu(back_fn, start_index)
		local m = LVCMenu.New()

		LVCMenu.List(m, Lang:t('plugins.ta_pattern'), Lang:t('plugins.ta_pattern_desc'),
			{ '1', '2', '3', '4', '5', '6', '7' }, hud_pattern, function(index)
				hud_pattern = index
				HUD:SetItemState('ta_pattern', hud_pattern)
				HUD:SetItemState('ta', state_ta[veh])
			end, nil, { close = false })

		LVCMenu.Checkbox(m, Lang:t('plugins.ta_save'), Lang:t('plugins.ta_save_desc'), TA.preserve_ta_state, function(checked)
			TA.preserve_ta_state = checked
		end)

		LVCMenu.Show('lvc_tasettings', LVCMenu.Title(Lang:t('plugins.menu_ta')), m, back_fn, start_index)
	end
end
