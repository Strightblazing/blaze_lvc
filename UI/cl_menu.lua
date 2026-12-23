--[[
---------------------------------------------------
LUXART VEHICLE CONTROL V3 (FOR FIVEM)
---------------------------------------------------
Coded by Lt.Caine
ELS Clicks by Faction
Additional Modification by TrevorBarns
---------------------------------------------------
FILE: cl_menu.lua
PURPOSE: LVC menu built on ox_lib (replaces RageUI)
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

---------------------------------------------------------------------
-- ox_lib menu helpers (shared with plugins)
---------------------------------------------------------------------
LVCMenu = { }

local MENU_TITLE = 'Luxart Vehicle Control'
local dialog_open = false

--	Strips GTA text formatting (~b~, ~s~, ~h~ ...) which ox_lib does not render.
function LVCMenu.Clean(text)
	if text == nil then return nil end
	text = tostring(text):gsub('~n~', '\n'):gsub('~%a~', '')
	return text
end

--	lation_ui (via the lation ox_lib fork) takes over lib.registerMenu and supports a subtitle + header icon.
local function UsingLation()
	return GetResourceState('lation_ui') == 'started'
end

--	Per-player menu position (ox_lib / lation_ui only support the four corners).
LVCMenu.POSITIONS = { 'top-left', 'top-right', 'bottom-left', 'bottom-right' }
LVCMenu.POSITION_LABELS = { 'Top Left', 'Top Right', 'Bottom Left', 'Bottom Right' }
local POSITION_KVP = ('%s_lvc_menu_position'):format(community_id or 'lvc')

local function PositionIndexOf(pos)
	for i, p in ipairs(LVCMenu.POSITIONS) do
		if p == pos then return i end
	end
	return nil
end

--	Server default from server.cfg:
--	  1. lation:position:listmenu (lation's list menu setting, the four corners)
--	  2. lation:position:menu (context menu setting; offcenter-left/right map to the top corner on that side)
--	  3. menu_position in SETTINGS.lua
local OFFCENTER_MAP = { ['offcenter-left'] = 'top-left', ['offcenter-right'] = 'top-right' }
local function GetServerDefaultPosition()
	local listmenu = GetConvar('lation:position:listmenu', '')
	if PositionIndexOf(listmenu) then return listmenu end

	local menu = GetConvar('lation:position:menu', '')
	menu = OFFCENTER_MAP[menu] or menu
	if PositionIndexOf(menu) then return menu end

	return menu_position or 'top-left'
end

--	A player's own pick (Menu Position in the LVC menu) wins, otherwise the server default.
function LVCMenu.GetPositionIndex()
	return PositionIndexOf(GetResourceKvpString(POSITION_KVP))
		or PositionIndexOf(GetServerDefaultPosition())
		or 1
end

function LVCMenu.SetPositionIndex(index)
	local pos = LVCMenu.POSITIONS[index]
	if pos then SetResourceKvp(POSITION_KVP, pos) end
end

--	Returns the submenu name; LVCMenu.Show turns it into a title (and subtitle on lation_ui).
function LVCMenu.Title(sub)
	if sub and sub ~= '' then
		return LVCMenu.Clean(sub)
	end
	return nil
end

--	Creates an empty option builder.
function LVCMenu.New()
	return { options = { }, handlers = { } }
end

--	opts: { icon = string, right = string, close = boolean }
function LVCMenu.Button(m, label, desc, on_select, opts)
	opts = opts or { }
	local text = LVCMenu.Clean(label)
	if opts.right and opts.right ~= '' then
		text = ('%s  [%s]'):format(text, LVCMenu.Clean(opts.right))
	end
	m.options[#m.options + 1] = { label = text, description = LVCMenu.Clean(desc), icon = opts.icon, close = opts.close }
	m.handlers[#m.options] = { select = on_select }
end

--	Submenu button: closes the current menu and opens the next.
function LVCMenu.Submenu(m, label, desc, open_fn)
	LVCMenu.Button(m, label, desc, open_fn, { icon = 'chevron-right' })
end

function LVCMenu.Checkbox(m, label, desc, checked, on_check)
	m.options[#m.options + 1] = { label = LVCMenu.Clean(label), description = LVCMenu.Clean(desc), checked = checked and true or false }
	m.handlers[#m.options] = { check = on_check }
end

--	on_scroll(index) fires when scrolling left/right, on_select(index) when pressing enter.
function LVCMenu.List(m, label, desc, values, index, on_scroll, on_select, opts)
	opts = opts or { }
	local clean_values = { }
	for i, v in ipairs(values) do
		clean_values[i] = LVCMenu.Clean(v)
	end
	if #clean_values == 0 then return end
	index = math.max(1, math.min(tonumber(index) or 1, #clean_values))
	m.options[#m.options + 1] = { label = LVCMenu.Clean(label), description = LVCMenu.Clean(desc), values = clean_values, defaultIndex = index, close = opts.close }
	m.handlers[#m.options] = { scroll = on_scroll, select = on_select }
end

---------------------------------------------------------------------
-- Hints (RageUI-style help) shown as ox_lib / lation_ui notifications
---------------------------------------------------------------------
local hint_token = 0
local last_hint

--	id = the text itself, so the same hint never stacks twice but different hints can follow each other.
function LVCMenu.Notify(title, description, duration)
	BLVC_UI.Notify({
		id = ('lvc_hint_%s'):format(title or ''),
		title = title,
		description = description,
		type = 'info',
		icon = 'bullhorn',
		duration = duration or 4000,
	})
end

--	Shows the highlighted item's help text, once the highlight settles, without repeating itself.
function LVCMenu.HintFor(option)
	hint_token = hint_token + 1
	local token = hint_token
	if not menu_item_hints then return end
	if not option or not option.description or option.description == '' then return end
	local key = option.label .. '|' .. option.description
	if key == last_hint then return end
	SetTimeout(350, function()
		if token ~= hint_token or not LVCMenu.IsOpen() then return end
		last_hint = key
		LVCMenu.Notify(option.label, option.description, 5000)
	end)
end

--	Controls hint, shown when the menu is opened with the menu key.
function LVCMenu.ControlsHint()
	last_hint = nil
	if menu_controls_hint == false then return end
	LVCMenu.Notify(MENU_TITLE, 'Arrow Up/Down: Navigate\nArrow Left/Right: Change value\nEnter: Select / Toggle\nBackspace: Back\nEsc: Close', 6000)
end

--	Registers and displays a menu. back_fn is opened when Backspace is pressed.
function LVCMenu.Show(id, title, m, back_fn, start_index)
	if #m.options == 0 then
		LVCMenu.Button(m, Lang:t('info.unknown'), nil, nil, { close = false })
	end
	local handlers = m.handlers

	local menu_title, subtitle = MENU_TITLE, nil
	if UsingLation() then
		subtitle = title
	elseif title then
		menu_title = ('%s - %s'):format(MENU_TITLE, title)
	end

	--	Close whatever is showing first so refreshing / switching menus is clean on both ox_lib and lation_ui.
	--	hideMenu(false) does not fire onClose, so this never triggers a "back".
	if lib.getOpenMenu() then
		lib.hideMenu(false)
	end

	lib.registerMenu({
		id = id,
		title = menu_title,
		subtitle = subtitle,
		icon = 'bullhorn',
		position = LVCMenu.POSITIONS[LVCMenu.GetPositionIndex()],
		options = m.options,
		onSelected = function(selected)
			LVCMenu.HintFor(m.options[selected])
		end,
		onSideScroll = function(selected, scroll_index)
			local h = handlers[selected]
			if h and h.scroll then
				CreateThread(function() h.scroll(scroll_index, selected) end)
			end
		end,
		onCheck = function(selected, checked)
			local h = handlers[selected]
			if h and h.check then
				CreateThread(function() h.check(checked, selected) end)
			end
		end,
		onClose = function(key_pressed)
			if key_pressed == 'Backspace' and back_fn then
				back_fn()
			end
		end,
	}, function(selected, scroll_index)
		local h = handlers[selected]
		if h and h.select then
			CreateThread(function() h.select(scroll_index, selected) end)
		end
	end)
	lib.showMenu(id, start_index)

	--	The menu doesn't report the row highlighted on open, so hint it here (main menu shows the controls hint instead).
	if id ~= 'lvc_main' then
		LVCMenu.HintFor(m.options[start_index or 1])
	end
end

function LVCMenu.Close()
	if LVCMenu.IsOpen() then
		lib.hideMenu(false)
	end
end

function LVCMenu.IsOpen()
	local open = lib.getOpenMenu()
	return open ~= nil and open:sub(1, 4) == 'lvc_'
end

--	Text input dialog, returns string or nil.
function LVCMenu.Input(title, default, max_length)
	dialog_open = true
	local text = BLVC_UI.Input(LVCMenu.Clean(title), default, max_length)
	dialog_open = false
	return text
end

--	Confirmation dialog, returns true on confirm.
function LVCMenu.Confirm(header, content)
	dialog_open = true
	local result = lib.alertDialog({
		header = LVCMenu.Clean(header),
		content = LVCMenu.Clean(content) or '',
		centered = true,
		cancel = true,
	})
	dialog_open = false
	return result == 'confirm'
end

--	Builds a list of numeric steps and returns it with the index closest to current.
function LVCMenu.Steps(min, max, step, current, suffix)
	local values, index, best = { }, 1, math.huge
	local i = 0
	for v = min, max + (step / 2), step do
		i = i + 1
		values[i] = (suffix and ('%s%s'):format(v, suffix)) or tostring(v)
		local diff = math.abs(v - (current or min))
		if diff < best then
			best, index = diff, i
		end
	end
	return values, index
end

---------------------------------------------------------------------
-- State
---------------------------------------------------------------------
local hazard_state = false
local button_sfx_scheme_id = -1
local profiles = { }
local tone_table = { }
local sl_btn_debug_msg = ''

local curr_version
local repo_version
local newer_version
local version_description
local version_formatted

local OpenMainMenu, OpenMainToneMenu, OpenHudMenu, OpenAudioMenu, OpenVolumeMenu, OpenSaveLoadMenu, OpenCopyProfileMenu, OpenInfoMenu

-- Returns true if any LVC menu (or LVC dialog) is open
function IsMenuOpen()
	return dialog_open or LVCMenu.IsOpen() or IsPluginMenuOpen()
end

---------------------------------------------------------------------
-- Your server's HUD (Config.PlayerHud): hidden when the LVC menu opens, shown again when it closes, and
--	shown during HUD move mode (showInMoveMode). Only shows it again if LVC was the one that hid it.
local PH = Config.PlayerHud or { }
local hud_hidden_by_menu = false

local function PlayerHudSet(visible)
	if type(PH.toggle) == 'function' then
		return pcall(PH.toggle, visible)
	end
	if GetResourceState('blaze_hud') == 'started' then	-- Blaze HUD
		return pcall(function() exports.blaze_hud:setHudVisible(visible) end)
	end
	local res = PH.resource
	if not res or res == '' or GetResourceState(res) ~= 'started' then return false end
	return pcall(function() exports[res][PH.export or 'setHudVisible'](nil, visible) end)
end

local function HideHudForMenu()
	if PH.hideWithMenu == false or hud_hidden_by_menu then return end
	if PH.toggle == nil and PH.resource == 'element_hud' and GetResourceState('blaze_hud') ~= 'started' and GetResourceState('element_hud') == 'started' then
		local ok, state = pcall(function() return exports['element_hud']:getHudState() end)
		if ok and type(state) == 'table' and state.externallyHidden then
			return	-- already hidden by something else
		end
	end
	if PlayerHudSet(false) then
		hud_hidden_by_menu = true
	end
end

local function RestoreHudAfterMenu()
	if not hud_hidden_by_menu then return end
	hud_hidden_by_menu = false
	PlayerHudSet(true)
end

--	HUD move mode (UI/cl_hud.lua): show your HUD while moving the siren box, or keep it hidden until done.
--	Shows it a few times over the first second: the menu (ox_lib / lation_ui) finishes closing after the
--	click that started move mode, and must not leave your HUD hidden.
function PlayerHudMoveMode(moving)
	if not moving or PH.showInMoveMode == false or not hud_hidden_by_menu then
		UTIL:Print(('^4Blaze LVC: ^7move mode %s, your HUD left as it is (hidden by menu: %s)'):format(moving and 'on' or 'off', tostring(hud_hidden_by_menu)))
		return
	end
	hud_hidden_by_menu = false
	CreateThread(function()
		for i = 1, 4 do
			local ok = PlayerHudSet(true)
			UTIL:Print(('^4Blaze LVC: ^7move mode: show your HUD (try %d, %s)'):format(i, ok and 'ok' or 'failed'))
			Wait(250)
			if not HUD:IsMoving() then break end
		end
	end)
end

--	If LVC restarts while the menu has element_hud hidden, show it again.
AddEventHandler('onResourceStop', function(resource)
	if resource == GetCurrentResourceName() then
		RestoreHudAfterMenu()
	end
end)

--	Also restores the HUD when the menu closes another way (Esc, Backspace on main, leaving the vehicle).
--	Waits a moment so switching between menu pages does not flash the HUD.
CreateThread(function()
	local closed_for = 0
	while true do
		if hud_hidden_by_menu and not IsMenuOpen() and not HUD:IsMoving() then
			closed_for = closed_for + 100
			if closed_for >= 400 then
				RestoreHudAfterMenu()
				closed_for = 0
			end
		else
			closed_for = 0
		end
		Wait(100)
	end
end)

--	Kept as 'rageui-lvc' so players' existing key binds keep working.
RegisterCommand('rageui-lvc', function()
	if LVCMenu.IsOpen() then
		LVCMenu.Close()
		RestoreHudAfterMenu()
		return
	end
	if not key_lock and player_is_emerg_driver and UpdateOnscreenKeyboard() ~= 0 then
		if UTIL:GetVehicleProfileName() == 'DEFAULT' then
			local veh_name = GetDisplayNameFromVehicleModel(GetEntityModel(veh))
			sl_btn_debug_msg = Lang:t('menu.storage_default_profile_msg', {veh = veh_name})
		else
			sl_btn_debug_msg = ''
		end
		tone_table = UTIL:GetApprovedTonesTableNameAndID()
		profiles = STORAGE:GetSavedProfiles()
		HideHudForMenu()
		LVCMenu.ControlsHint()
		OpenMainMenu()
	end
end, false)
RegisterKeyMapping('rageui-lvc', Lang:t('control.menu_desc'), 'keyboard', open_menu_key)

---------------------------------------------------------------------
-- Triggered when vehicle changes (cl_lvc.lua)
RegisterNetEvent('lvc:onVehicleChange')
AddEventHandler('lvc:onVehicleChange', function()
	CreateThread(function()
		Wait(500)
		button_sfx_scheme_id = UTIL:IndexOf(AUDIO.button_sfx_scheme_choices, AUDIO.button_sfx_scheme) or 1
	end)
end)

--Trims front off tone-strings longer than 36 characters for front-end display
local function TrimToneString(tone_string)
	if #tone_string > 36 then
		local trim_amount = #tone_string - 33
		tone_string = string.format("...%s", string.sub(tone_string, trim_amount, 37))
	end
	return tone_string
end

local function RenameTone(tone_id)
	if tone_id == nil or SIRENS[tone_id] == nil then return end
	local proposed_name = LVCMenu.Input(Lang:t('menu.rename_tone', { tone_string = TrimToneString(SIRENS[tone_id].String) }), SIRENS[tone_id].Name, 15)
	if proposed_name ~= nil then
		UTIL:ChangeToneString(tone_id, proposed_name)
		tone_table = UTIL:GetApprovedTonesTableNameAndID()
	end
end

local function ToneNames()
	local names = { }
	for i, tone in ipairs(tone_table) do
		names[i] = tone.Name
	end
	return names
end

-- Handle Disabling Controls while menu open
CreateThread(function()
	Wait(1000)
	while true do
		while IsMenuOpen() do
			DisableControlAction(0, 27, true)
			DisableControlAction(0, 99, true)
			DisableControlAction(0, 172, true)
			DisableControlAction(0, 173, true)
			DisableControlAction(0, 174, true)
			DisableControlAction(0, 175, true)
			Wait(0)
		end
		Wait(100)
	end
end)

-- Close menu when player exits vehicle
CreateThread(function()
	while true do
		if LVCMenu.IsOpen() and not player_is_emerg_driver then
			LVCMenu.Close()
		end
		Wait(500)
	end
end)

-- Resource start version handling
CreateThread(function()
	Wait(500)
	curr_version = STORAGE:GetCurrentVersion()
	repo_version = STORAGE:GetRepoVersion()
	newer_version = STORAGE:GetIsNewerVersion()
	version_description = Lang:t('menu.latest_version_desc')
	version_formatted = curr_version or Lang:t('info.unknown')

	if newer_version == 'older' then
		version_description, version_formatted = Lang:t('menu.old_version_desc'), curr_version
	elseif newer_version == 'newer' then
		version_description = Lang:t('menu.experimental_version_desc')
	elseif newer_version == 'unknown' then
		version_description = Lang:t('menu.unknown_version_desc')
	end
end)

---------------------------------------------------------------------
-- MAIN MENU
---------------------------------------------------------------------
OpenMainMenu = function(start_index)
	local m = LVCMenu.New()

	--	Quick HUD toggle (same as HUD Settings > Enabled)
	LVCMenu.Checkbox(m, 'Toggle HUD', Lang:t('menu.hud_enabled_desc'), HUD:GetHudState(), function(checked)
		HUD:SetHudState(checked)
	end)

	LVCMenu.Submenu(m, Lang:t('menu.siren'), Lang:t('menu.siren_desc'), function() OpenMainToneMenu() end)

	local tone_names = ToneNames()
	local function ManualToneList(label, desc, key)
		local pos = UTIL:GetTonePos(key)
		if pos ~= -1 then
			LVCMenu.List(m, label, desc, tone_names, pos - 1,
				function(index)
					if tone_table[index] then
						UTIL:SetToneByID(key, tone_table[index].Value)
					end
				end,
				function(_, selected)
					RenameTone(UTIL:GetToneID(key))
					OpenMainMenu(selected)
				end)
		end
	end

	if custom_manual_tones_master_switch then
		ManualToneList(Lang:t('menu.primary_manu'), Lang:t('menu.primary_manu_desc'), 'PMANU')
		ManualToneList(Lang:t('menu.secondary_manu'), Lang:t('menu.secondary_manu_desc'), 'SMANU')
	end
	if custom_aux_tones_master_switch then
		ManualToneList(Lang:t('menu.aux_tone'), Lang:t('menu.aux_tone_desc'), 'AUX')
	end

	if park_kill_masterswitch then
		LVCMenu.Checkbox(m, Lang:t('menu.siren_park_kill'), Lang:t('menu.siren_park_kill_desc'), park_kill, function(checked)
			park_kill = checked
		end)
	end

	LVCMenu.Submenu(m, Lang:t('menu.hud'), Lang:t('menu.hud_desc'), function() OpenHudMenu() end)
	if OpenLightKeysMenu then
		LVCMenu.Submenu(m, 'ULC keybinds', 'The keys for the light buttons (numpad 1-9) and cycling them, and how to change them.', function() OpenLightKeysMenu(OpenMainMenu) end)
	end
	LVCMenu.Submenu(m, Lang:t('menu.audio'), Lang:t('menu.audio_desc'), function() OpenAudioMenu() end)
	if plugins_installed and HasEnabledPlugins() then
		LVCMenu.Submenu(m, Lang:t('menu.plugins'), Lang:t('menu.plugins_desc'), function() OpenPluginsMenu(OpenMainMenu) end)
	end
	LVCMenu.Submenu(m, Lang:t('menu.storage'), Lang:t('menu.storage_desc'), function() OpenSaveLoadMenu() end)
	LVCMenu.Submenu(m, Lang:t('menu.more_info'), Lang:t('menu.more_info_desc'), function() OpenInfoMenu() end)

	--	Scroll left/right to move the menu to another corner; saved per player.
	LVCMenu.List(m, 'Menu Position', 'Scroll left/right to move this menu. Your choice is saved.',
		LVCMenu.POSITION_LABELS, LVCMenu.GetPositionIndex(), function(index, selected)
			LVCMenu.SetPositionIndex(index)
			OpenMainMenu(selected)
		end, nil, { close = false })

	LVCMenu.Show('lvc_main', LVCMenu.Title(Lang:t('menu.main')), m, nil, start_index)
end

---------------------------------------------------------------------
-- MAIN TONE MENU
---------------------------------------------------------------------
OpenMainToneMenu = function(start_index)
	local m = LVCMenu.New()
	local approved_tones = UTIL:GetApprovedTonesTable()

	if airhorn_interrupt_masterswitch then
		LVCMenu.Checkbox(m, Lang:t('menu.airhorn_interrupt'), Lang:t('menu.airhorn_interrupt_desc'), tone_airhorn_intrp, function(checked)
			tone_airhorn_intrp = checked
		end)
	end
	if reset_to_standby_masterswitch then
		LVCMenu.Checkbox(m, Lang:t('menu.reset_standby'), Lang:t('menu.reset_standby_desc'), tone_main_reset_standby, function(checked)
			tone_main_reset_standby = checked
		end)
	end

	if main_siren_settings_masterswitch then
		local option_names = { Lang:t('menu.cycle_button'), Lang:t('menu.cycle_only'), Lang:t('menu.button_only'), Lang:t('menu.disabled') }
		local desc = 'Cycle: play as you cycle through sirens.\nButton: play when registered key is pressed.\nPress Enter to rename siren tones.'
		for i, tone in pairs(approved_tones) do
			if i ~= 1 and SIRENS[tone] then
				LVCMenu.List(m, SIRENS[tone].Name, desc, option_names, UTIL:GetToneOption(tone),
					function(index, selected)
						if UTIL:IsOkayToDisable() or index < 3 then
							UTIL:SetToneOption(tone, index)
						else
							BLVC_UI.Notify({ description = LVCMenu.Clean(Lang:t('menu.unable_to_disable')), type = 'error' })
							--	Snap the list back to the saved option.
							OpenMainToneMenu(selected)
						end
					end,
					function(_, selected)
						RenameTone(tone)
						OpenMainToneMenu(selected)
					end)
			end
		end
	end

	LVCMenu.Show('lvc_maintone', LVCMenu.Title(Lang:t('menu.siren')), m, OpenMainMenu, start_index)
end

---------------------------------------------------------------------
-- HUD SETTINGS
---------------------------------------------------------------------
OpenHudMenu = function(start_index)
	local m = LVCMenu.New()
	local hud_state = HUD:GetHudState()

	LVCMenu.Checkbox(m, Lang:t('menu.enabled'), Lang:t('menu.hud_enabled_desc'), hud_state, function(checked, selected)
		HUD:SetHudState(checked)
		OpenHudMenu(selected)
	end)

	if hud_state then
		LVCMenu.Button(m, Lang:t('menu.hud_move_mode'), Lang:t('menu.hud_move_mode_desc'), function()
			HUD:SetMoveMode(true, true)
		end)

		-- 20% to 200% in 5% steps (whole numbers, so no float drift)
		local scale_values, scale_index, current = { }, 1, math.floor(HUD:GetHudScale() * 100 + 0.5)
		for i, pct in ipairs(HUD.SCALE_STEPS) do
			scale_values[i] = pct .. '%'
			if math.abs(pct - current) < math.abs(HUD.SCALE_STEPS[scale_index] - current) then
				scale_index = i
			end
		end
		LVCMenu.List(m, Lang:t('menu.hud_scale'), Lang:t('menu.hud_scale_desc'), scale_values, scale_index, function(index)
			HUD:SetHudScale(HUD.SCALE_STEPS[index] / 100, true)
		end, nil, { close = false })

		LVCMenu.List(m, Lang:t('menu.hud_backlight'), Lang:t('menu.hud_backlight_desc'),
			{ Lang:t('menu.hud_backlight_auto'), Lang:t('menu.hud_backlight_off'), Lang:t('menu.hud_backlight_on') },
			HUD:GetHudBacklightMode(), function(index)
				HUD:SetHudBacklightMode(index)
			end, nil, { close = false })

		LVCMenu.Button(m, Lang:t('menu.hud_reset'), Lang:t('menu.hud_reset_desc'), function(_, selected)
			HUD:ResetPosition()
			HUD:SetHudState(false)
			HUD:SetHudState(true)
		end, { close = false })
	end

	LVCMenu.Show('lvc_hud', LVCMenu.Title(Lang:t('menu.hud')), m, OpenMainMenu, start_index)
end

---------------------------------------------------------------------
-- AUDIO SETTINGS
---------------------------------------------------------------------
OpenAudioMenu = function(start_index)
	local m = LVCMenu.New()

	LVCMenu.Checkbox(m, Lang:t('menu.audio_radio'), Lang:t('menu.audio_radio_desc'), AUDIO.radio_masterswitch, function(checked)
		AUDIO.radio_masterswitch = checked
	end)

	if button_sfx_scheme_id == -1 then
		button_sfx_scheme_id = UTIL:IndexOf(AUDIO.button_sfx_scheme_choices, AUDIO.button_sfx_scheme) or 1
	end
	LVCMenu.List(m, Lang:t('menu.audio_scheme'), Lang:t('menu.audio_scheme_desc'), AUDIO.button_sfx_scheme_choices, button_sfx_scheme_id, function(index)
		button_sfx_scheme_id = index
		AUDIO.button_sfx_scheme = AUDIO.button_sfx_scheme_choices[index]
	end, nil, { close = false })

	LVCMenu.Checkbox(m, Lang:t('menu.audio_manu_sfx'), Lang:t('menu.audio_manu_sfx_desc'), AUDIO.manu_button_SFX, function(checked)
		AUDIO.manu_button_SFX = checked
	end)
	LVCMenu.Checkbox(m, Lang:t('menu.audio_horn_sfx'), Lang:t('menu.audio_horn_sfx_desc'), AUDIO.airhorn_button_SFX, function(checked)
		AUDIO.airhorn_button_SFX = checked
	end)

	LVCMenu.List(m, Lang:t('menu.audio_activity_reminder'),
		Lang:t('menu.audio_activity_reminder_desc', { timer = ("%1.0f"):format((AUDIO:GetActivityTimer() or 0) / 1000) }),
		{ 'Off', '1/2', '1', '2', '5', '10' }, AUDIO:GetActivityReminderIndex(), function(index)
			AUDIO:SetActivityReminderIndex(index)
			AUDIO:ResetActivityTimer()
		end, nil, { close = false })

	LVCMenu.Submenu(m, Lang:t('menu.audio_volumes'), Lang:t('menu.audio_volumes_desc'), function() OpenVolumeMenu() end)

	LVCMenu.Show('lvc_audio', LVCMenu.Title(Lang:t('menu.audio')), m, OpenMainMenu, start_index)
end

---------------------------------------------------------------------
-- VOLUME SETTINGS
---------------------------------------------------------------------
OpenVolumeMenu = function(start_index)
	local m = LVCMenu.New()

	--	scale: 100 for normal volumes, 500 for activity reminder (max volume 0.2)
	local function VolumeList(label, desc, field, scale, on_select)
		local values, index = LVCMenu.Steps(0, 100, 5, (AUDIO[field] or 0) * scale, '%')
		LVCMenu.List(m, label, desc, values, index,
			function(i) AUDIO[field] = ((i - 1) * 5) / scale end,
			on_select, { close = false })
	end

	VolumeList(Lang:t('menu.on_volume'), Lang:t('menu.on_volume_desc'), 'on_volume', 100, function() AUDIO:Play('On', AUDIO.on_volume) end)
	VolumeList(Lang:t('menu.off_volume'), Lang:t('menu.off_volume_desc'), 'off_volume', 100, function() AUDIO:Play('Off', AUDIO.off_volume) end)
	VolumeList(Lang:t('menu.upgrade_volume'), Lang:t('menu.upgrade_volume_desc'), 'upgrade_volume', 100, function() AUDIO:Play('Upgrade', AUDIO.upgrade_volume) end)
	VolumeList(Lang:t('menu.downgrade_volume'), Lang:t('menu.downgrade_volume_desc'), 'downgrade_volume', 100, function() AUDIO:Play('Downgrade', AUDIO.downgrade_volume) end)
	VolumeList(Lang:t('menu.reminder_volume'), Lang:t('menu.reminder_volume_desc'), 'activity_reminder_volume', 500, function() AUDIO:Play('Reminder', AUDIO.activity_reminder_volume) end)
	VolumeList(Lang:t('menu.hazards_volume'), Lang:t('menu.hazards_volume_desc'), 'hazards_volume', 100, function()
		if hazard_state then
			AUDIO:Play('Hazards_On', AUDIO.hazards_volume, true)
		else
			AUDIO:Play('Hazards_Off', AUDIO.hazards_volume, true)
		end
		hazard_state = not hazard_state
	end)
	VolumeList(Lang:t('menu.lock_volume'), Lang:t('menu.lock_volume_desc'), 'lock_volume', 100, function() AUDIO:Play('Key_Lock', AUDIO.lock_volume, true) end)
	VolumeList(Lang:t('menu.lock_reminder_volume'), Lang:t('menu.lock_reminder_volume_desc'), 'lock_reminder_volume', 100, function() AUDIO:Play('Locked_Press', AUDIO.lock_reminder_volume, true) end)

	LVCMenu.Show('lvc_volume', LVCMenu.Title(Lang:t('menu.audio_volumes')), m, OpenAudioMenu, start_index)
end

---------------------------------------------------------------------
-- SAVE / LOAD
---------------------------------------------------------------------
OpenSaveLoadMenu = function(start_index)
	local m = LVCMenu.New()
	local profile_name = UTIL:GetVehicleProfileName()
	local debug_msg = sl_btn_debug_msg ~= '' and (' ' .. sl_btn_debug_msg) or ''

	LVCMenu.Button(m, Lang:t('menu.save'), Lang:t('menu.save_desc') .. debug_msg, function(_, selected)
		if LVCMenu.Confirm(Lang:t('menu.save'), Lang:t('menu.save_override_desc', { profile = profile_name })) then
			STORAGE:SaveSettings()
			HUD:ShowNotification(Lang:t('menu.save_success'), true)
		end
		OpenSaveLoadMenu(selected)
	end, { right = profile_name })

	LVCMenu.Button(m, Lang:t('menu.load'), Lang:t('menu.load_desc') .. debug_msg, function(_, selected)
		if LVCMenu.Confirm(Lang:t('menu.load'), Lang:t('menu.load_override')) then
			STORAGE:LoadSettings()
			tone_table = UTIL:GetApprovedTonesTableNameAndID()
			HUD:ShowNotification(Lang:t('menu.load_success'), true)
		end
		OpenSaveLoadMenu(selected)
	end, { right = profile_name })

	if #profiles > 0 then
		LVCMenu.Submenu(m, Lang:t('menu.copy'), Lang:t('menu.copy_desc'), function() OpenCopyProfileMenu() end)
	end

	LVCMenu.Button(m, Lang:t('menu.reset'), Lang:t('menu.reset_desc'), function(_, selected)
		if LVCMenu.Confirm(Lang:t('menu.reset'), Lang:t('menu.reset_desc')) then
			STORAGE:ResetSettings()
			tone_table = UTIL:GetApprovedTonesTableNameAndID()
			HUD:ShowNotification(Lang:t('menu.reset_success'), true)
		end
		OpenSaveLoadMenu(selected)
	end)

	LVCMenu.Button(m, Lang:t('menu.factory_reset'), Lang:t('menu.factory_reset_desc'), function(_, selected)
		if LVCMenu.Confirm(Lang:t('warning.warning'), Lang:t('warning.factory_reset')) then
			STORAGE:FactoryReset()
		else
			OpenSaveLoadMenu(selected)
		end
	end)

	LVCMenu.Show('lvc_saveload', LVCMenu.Title(Lang:t('menu.storage')), m, OpenMainMenu, start_index)
end

OpenCopyProfileMenu = function(start_index)
	local m = LVCMenu.New()
	for _, profile_name in ipairs(profiles) do
		LVCMenu.Button(m, profile_name, Lang:t('menu.load_copy_desc', { profile = profile_name }), function(_, selected)
			if LVCMenu.Confirm(Lang:t('menu.load_copy'), Lang:t('menu.load_override')) then
				STORAGE:LoadSettings(profile_name)
				tone_table = UTIL:GetApprovedTonesTableNameAndID()
				HUD:ShowNotification(Lang:t('menu.load_success'), true)
			end
			OpenCopyProfileMenu(selected)
		end, { right = Lang:t('menu.load_copy') })
	end
	LVCMenu.Show('lvc_copyprofile', LVCMenu.Title(Lang:t('menu.copy')), m, OpenSaveLoadMenu, start_index)
end

---------------------------------------------------------------------
-- MORE INFO
---------------------------------------------------------------------
OpenInfoMenu = function(start_index)
	local m = LVCMenu.New()
	LVCMenu.Button(m, Lang:t('menu.current_version'), Lang:t('menu.version_string', { ver = version_formatted, ver_desc = version_description }), nil, { right = version_formatted, close = false })
	if newer_version == 'older' then
		LVCMenu.Button(m, Lang:t('menu.latest_version'), Lang:t('menu.latest_version_desc', { ver = repo_version }), nil, { right = repo_version or Lang:t('info.unknown'), close = false })
	end
	LVCMenu.Button(m, Lang:t('menu.about_credits'), Lang:t('menu.about_credits_desc'), nil, { close = false })
	LVCMenu.Button(m, 'Website', 'Learn more about Luxart Engineering and it\'s products at https://www.luxartengineering.com!', nil, { close = false })
	LVCMenu.Show('lvc_info', LVCMenu.Title(Lang:t('menu.more_info')), m, OpenMainMenu, start_index)
end
