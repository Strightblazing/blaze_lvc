--[[
---------------------------------------------------
LUXART VEHICLE CONTROL V3 (FOR FIVEM)
---------------------------------------------------
FILE: PLUGINS/extra_integration/UI/cl_menu.lua
PURPOSE: Extra Integration plugin menu (ox_lib)
---------------------------------------------------
This program is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version. See <https://www.gnu.org/licenses/>.
---------------------------------------------------
]]

if ei_masterswitch then
	function OpenExtraIntegrationMenu(back_fn, start_index)
		local m = LVCMenu.New()

		if auto_brake_lights then
			LVCMenu.Checkbox(m, Lang:t('plugins.ei_blackout'), Lang:t('plugins.ei_blackout_desc'), EI:GetBlackOutState(), function(checked, selected)
				EI:SetBlackoutState(checked)
				OpenExtraIntegrationMenu(back_fn, selected)
			end)

			if not EI:GetBlackOutState() then
				LVCMenu.List(m, Lang:t('plugins.ei_auto_park'),
					Lang:t('plugins.ei_auto_park_desc', { timer = ("%1.0f"):format((EI:GetStoppedTimer() or 0) / 1000) }),
					{ 'Off', '1/4', '1/2', '1', '5' }, EI:GetParkTimeIndex(), function(index)
						EI:SetParkTimeIndex(index)
						EI:SetAutoPark(index > 1)
					end, nil, { close = false })
			end
		end

		LVCMenu.Show('lvc_extrasettings', LVCMenu.Title(Lang:t('plugins.menu_ei')), m, back_fn, start_index)
	end
end
