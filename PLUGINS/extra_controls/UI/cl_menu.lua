--[[
---------------------------------------------------
LUXART VEHICLE CONTROL V3 (FOR FIVEM)
---------------------------------------------------
FILE: PLUGINS/extra_controls/UI/cl_menu.lua
PURPOSE: Extra Controls plugin menu (ox_lib)
---------------------------------------------------
This program is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version. See <https://www.gnu.org/licenses/>.
---------------------------------------------------
]]

if ec_masterswitch then
	local OpenShortcutMenu

	function OpenExtraControlsMenu(back_fn, start_index)
		local m = LVCMenu.New()
		local shortcut_prefix = allow_custom_controls and Lang:t('plugins.ec_shortcut_prefix_change') or Lang:t('plugins.ec_shortcut_prefix_view')
		local function back() OpenExtraControlsMenu(back_fn) end

		LVCMenu.Checkbox(m, Lang:t('menu.enabled'), Lang:t('plugins.ec_enabled_desc'), EC.controls_enabled, function(checked)
			EC.controls_enabled = checked
		end)

		if #EC.table > 0 then
			for i, extra_shortcut in ipairs(EC.table) do
				LVCMenu.Submenu(m, extra_shortcut.Name, Lang:t('plugins.ec_shortcut_desc', { prefix = shortcut_prefix }), function()
					OpenShortcutMenu(i, back)
				end)
			end

			if allow_custom_controls then
				local function Action(label, desc, right, confirm_text, fn)
					LVCMenu.Button(m, label, desc, function(_, selected)
						if LVCMenu.Confirm(label, confirm_text) then fn() end
						OpenExtraControlsMenu(back_fn, selected)
					end, { right = right })
				end
				Action(Lang:t('plugins.ec_save'), Lang:t('plugins.ec_save_desc'), EC.profile, Lang:t('menu.save_override_desc', { profile = EC.profile }), function()
					EC:SaveSettings()
					HUD:ShowNotification(Lang:t('menu.save_success'), true)
				end)
				Action(Lang:t('plugins.ec_load'), Lang:t('plugins.ec_load_desc'), EC.profile, Lang:t('menu.load_override'), function()
					EC:LoadSettings()
					HUD:ShowNotification(Lang:t('menu.load_success'), true)
				end)
				Action(Lang:t('plugins.ec_reset'), Lang:t('plugins.ec_reset_desc'), nil, Lang:t('plugins.ec_reset_desc'), function()
					EC:LoadBackupTable()
					HUD:ShowNotification(Lang:t('menu.reset_success'), true)
				end)
				Action(Lang:t('plugins.ec_factory_reset'), Lang:t('plugins.ec_factory_reset_desc'), nil, Lang:t('plugins.ec_factory_reset_desc'), function()
					EC:DeleteProfiles()
					UTIL:Print(Lang:t('plugins.ec_factory_reset_success_console'), true)
					HUD:ShowNotification(Lang:t('plugins.ec_factory_reset_success_frontend'), true)
				end)
			end
		else
			LVCMenu.Button(m, Lang:t('plugins.ec_no_shortcuts'), Lang:t('plugins.ec_no_shortcuts_desc'), nil, { close = false })
		end

		LVCMenu.Show('lvc_extracontrols', LVCMenu.Title(Lang:t('plugins.menu_ec')), m, back_fn, start_index)
	end

	OpenShortcutMenu = function(i, back_fn, start_index)
		local extra_shortcut = EC.table[i]
		if extra_shortcut == nil then return back_fn() end
		local m = LVCMenu.New()

		if allow_custom_controls then
			if EC.combo_id[i] ~= nil then
				LVCMenu.List(m, Lang:t('plugins.ec_combo'), Lang:t('plugins.ec_combo_desc'), EC.approved_combo_strings, EC.combo_id[i], function(index, selected)
					EC.combo_id[i] = index
					extra_shortcut.Combo = CONTROLS.COMBOS[index]
					--	Controller support option depends on combo, rebuild.
					OpenShortcutMenu(i, back_fn, selected)
				end, nil, { close = false })
			end
			LVCMenu.List(m, Lang:t('plugins.ec_key'), Lang:t('plugins.ec_key_desc'), EC.approved_key_strings, EC.key_id[i], function(index)
				EC.key_id[i] = index
				extra_shortcut.Key = CONTROLS.KEYS[index]
			end, nil, { close = false })
			if EC.combo_id[i] == 1 then
				LVCMenu.Checkbox(m, Lang:t('plugins.ec_controller_support'), Lang:t('plugins.ec_controller_support_desc'), extra_shortcut.Controller_Support, function(checked)
					extra_shortcut.Controller_Support = checked
				end)
			end
		else
			LVCMenu.Button(m, Lang:t('plugins.ec_combo'), Lang:t('plugins.ec_combo_desc'), nil, { right = EC.approved_combo_strings[EC.combo_id[i]], close = false })
			LVCMenu.Button(m, Lang:t('plugins.ec_key'), Lang:t('plugins.ec_key_desc'), nil, { right = EC.approved_key_strings[EC.key_id[i]], close = false })
		end

		LVCMenu.Show('lvc_extracontrols_' .. i, LVCMenu.Title(extra_shortcut.Name), m, back_fn, start_index)
	end
end
