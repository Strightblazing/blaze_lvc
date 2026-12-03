--[[
---------------------------------------------------
LUXART VEHICLE CONTROL V3 (FOR FIVEM)
---------------------------------------------------
Coded by Lt.Caine
ELS Clicks by Faction
Additional Modification by TrevorBarns
---------------------------------------------------
FILE: cl_plugins.lua
PURPOSE: Builds ox_lib Plugin Menu based on plugins
settings. Handles Plugin -> LVC event communication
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
-- PLUGINS MENU (ox_lib)
--	Each plugin defines a global Open<Plugin>Menu(back_fn) in its UI/cl_menu.lua.
local PLUGIN_ENTRIES = {
	{ switch = 'tkd_masterswitch',     label = 'plugins.menu_tkd', desc = 'plugins.menu_tkd_desc', open = 'OpenTakedownsMenu' },
	{ switch = 'ei_masterswitch',      label = 'plugins.menu_ei',  desc = 'plugins.menu_ei_desc',  open = 'OpenExtraIntegrationMenu' },
	{ switch = 'ta_masterswitch',      label = 'plugins.menu_ta',  desc = 'plugins.menu_ta_desc',  open = 'OpenTrafficAdvisorMenu' },
	{ switch = 'trailer_masterswitch', label = 'plugins.menu_ts',  desc = 'plugins.menu_ts_desc',  open = 'OpenTrailerMenu' },
	{ switch = 'ec_masterswitch',      label = 'plugins.menu_ec',  desc = 'plugins.menu_ec_desc',  open = 'OpenExtraControlsMenu' },
}

local function IsPluginEnabled(entry)
	return _G[entry.switch] == true and type(_G[entry.open]) == 'function'
end

function HasEnabledPlugins()
	for _, entry in ipairs(PLUGIN_ENTRIES) do
		if IsPluginEnabled(entry) then return true end
	end
	return false
end

function OpenPluginsMenu(back_fn, start_index)
	local m = LVCMenu.New()
	for _, entry in ipairs(PLUGIN_ENTRIES) do
		if IsPluginEnabled(entry) then
			LVCMenu.Submenu(m, Lang:t(entry.label), Lang:t(entry.desc), function()
				_G[entry.open](function() OpenPluginsMenu(back_fn) end)
			end)
		end
	end
	LVCMenu.Show('lvc_plugins', LVCMenu.Title(Lang:t('menu.plugins')), m, back_fn, start_index)
end

-- FUNCTIONS
--	All plugin menus use the 'lvc_' menu id prefix, so IsMenuOpen (UI/cl_menu.lua) already covers them.
--	Kept for compatibility with anything that still calls it.
function IsPluginMenuOpen()
	return false
end
