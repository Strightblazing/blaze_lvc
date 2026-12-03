--[[
---------------------------------------------------
BLAZE LVC - UI BRIDGE (Config.UI)
---------------------------------------------------
Notifications, text input and the /lvcsetup menus go through here:
  'wasabi' = Wasabi UIKit (wasabi_uikit)   'ox' = ox_lib (lation_ui too, when it's running)
  'auto'   = Wasabi UIKit when it's running, otherwise ox_lib
The siren menu itself always uses ox_lib / lation_ui: it needs left / right lists and checkboxes, which
Wasabi's context menu doesn't have.
---------------------------------------------------
]]
BLVC_UI = { }

local WASABI = 'wasabi_uikit'

local function Wanted()
	local choice = tostring(Config.UI or 'auto'):lower()
	if choice == 'ox' or choice == 'ox_lib' then
		return 'ox'
	end
	if GetResourceState(WASABI) == 'started' then
		return 'wasabi'
	end
	if choice == 'wasabi' then
		print('^3[blaze_lvc]^7 Config.UI = \'wasabi\', but wasabi_uikit is not running. Using ox_lib.')
	end
	return 'ox'
end

--- 'wasabi' or 'ox' (checked each time, so start order does not matter)
function BLVC_UI.Kind()
	return Wanted()
end

local function UsingLation()
	return GetResourceState('lation_ui') == 'started'
end

-- ox_lib takes 'check', Wasabi takes 'fas fa-check'
local function FaIcon(icon)
	if not icon or icon == '' then return nil end
	if icon:find('^fa') then return icon end
	return 'fas fa-' .. icon
end

---------------------------------------------------------------------
--- data: { title, description, type = 'info' | 'success' | 'error' | 'warning', duration, id, icon }
function BLVC_UI.Notify(data)
	local kind = data.type or 'info'
	if BLVC_UI.Kind() == 'wasabi' then
		local ok = pcall(function()
			exports[WASABI]:Notification({
				title = data.title or 'Blaze LVC',
				text = data.description,
				type = (kind == 'inform') and 'info' or kind,
				time = data.duration,
				id = data.id,
				icon = FaIcon(data.icon),
			})
		end)
		if ok then return end
	end
	if kind == 'info' and not UsingLation() then
		kind = 'inform'	-- ox_lib's name for it
	end
	lib.notify({
		id = data.id,
		title = data.title,
		description = data.description,
		type = kind,
		icon = data.icon,
		duration = data.duration,
	})
end

RegisterNetEvent('blaze_lvc:notify', function(data)
	if type(data) == 'table' then
		BLVC_UI.Notify(data)
	end
end)

---------------------------------------------------------------------
--- One text box. Returns the text, or nil when cancelled / left empty.
function BLVC_UI.Input(title, default, max_length)
	local result
	if BLVC_UI.Kind() == 'wasabi' then
		local ok, res = pcall(function()
			return exports[WASABI]:InputDialog(title, {
				{ type = 'input', label = title, placeholder = default },
			})
		end)
		if ok then
			result = res
		else
			result = lib.inputDialog(title, { { type = 'input', label = title, default = default, required = true, max = max_length } })
		end
	else
		result = lib.inputDialog(title, { { type = 'input', label = title, default = default, required = true, max = max_length } })
	end
	if result and result[1] ~= nil and tostring(result[1]) ~= '' then
		local text = tostring(result[1])
		if max_length then text = text:sub(1, max_length) end
		return text
	end
	return nil
end

---------------------------------------------------------------------
--- Context menu, ox_lib style:
---   { id, title, menu = back menu id, onExit, options = { { title, description, icon, arrow, onSelect, readOnly, disabled } } }
--- Shows it straight away.
local registered = { }

function BLVC_UI.Context(menu)
	registered[menu.id] = menu
	if BLVC_UI.Kind() ~= 'wasabi' then
		lib.registerContext(menu)
		lib.showContext(menu.id)
		return
	end

	-- Wasabi has no back button or disabled rows: add a "Back" row, and show disabled rows without an action
	local options = { }
	if menu.menu then
		options[#options + 1] = {
			title = 'Back',
			icon = 'fas fa-arrow-left',
			onSelect = function()
				local back = registered[menu.menu]
				if back then BLVC_UI.Context(back) end
			end,
		}
	end
	for _, o in ipairs(menu.options or { }) do
		local inactive = o.readOnly or o.disabled
		options[#options + 1] = {
			title = o.title,
			description = o.description,
			icon = FaIcon(o.icon),
			arrow = o.arrow,
			onSelect = (not inactive) and o.onSelect or nil,
		}
	end
	local ok = pcall(function()
		exports[WASABI]:RegisterContextMenu({ id = menu.id, title = menu.title, titleIcon = 'fas fa-bullhorn', options = options })
		exports[WASABI]:OpenContextMenu(menu.id)
	end)
	if not ok then
		lib.registerContext(menu)
		lib.showContext(menu.id)
	end
end

--- Shows a context menu registered earlier with BLVC_UI.Context (e.g. again after a preview)
function BLVC_UI.ShowContext(id)
	local menu = registered[id]
	if menu then
		BLVC_UI.Context(menu)
	end
end
