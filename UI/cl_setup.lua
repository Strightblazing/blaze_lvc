--[[
---------------------------------------------------
BLAZE LVC - IN-GAME SIREN SETUP (client)
---------------------------------------------------
Opened by the server for players allowed to use /lvcsetup. Preview any tone on the vehicle you sit in,
pick the siren pack it should use, or build your own pack from any tones, in the order you want.
The vehicle list (also what opens on foot) shows every vehicle on the server, grouped by vehicle pack:
give a whole pack one preset, or one car its own (which wins).
Saved packs and assignments reach every player through GlobalState.
---------------------------------------------------
]]
local preview_sound = nil
local preview_run = 0	-- bumps to stop a "play the pack in order" run

local function StopPreview()
	preview_run = preview_run + 1
	if preview_sound then
		StopSound(preview_sound)
		ReleaseSoundId(preview_sound)
		preview_sound = nil
	end
end

local function Preview(vehicle, tone_id, seconds)
	if preview_sound then
		StopSound(preview_sound)
		ReleaseSoundId(preview_sound)
		preview_sound = nil
	end
	local tone = SIRENS[tone_id]
	if not tone or not DoesEntityExist(vehicle) then return end
	local sound = GetSoundId()
	preview_sound = sound
	PlaySoundFromEntity(sound, tone.String, vehicle, tone.Ref, 0, 0)
	SetTimeout((seconds or (Config.Setup and Config.Setup.previewSeconds) or 4) * 1000, function()
		if preview_sound == sound then
			StopSound(sound)
			ReleaseSoundId(sound)
			preview_sound = nil
		end
	end)
end

--- Plays every tone of a pack in order, a couple of seconds each
local function PreviewInOrder(vehicle, ids)
	StopPreview()
	local run = preview_run
	CreateThread(function()
		for i, id in ipairs(ids) do
			if run ~= preview_run then return end
			BLVC_UI.Notify({ id = 'blvc_preview_order', description = ('%d / %d: %s%s'):format(i, #ids, i == 1 and 'horn: ' or '', SIRENS[id] and SIRENS[id].Name or ('#' .. id)), duration = 2500 })
			Preview(vehicle, id, 2.5)
			Wait(2600)
		end
	end)
end

local function ToneName(id)
	return SIRENS[id] and SIRENS[id].Name or ('#' .. tostring(id))
end

local function ToneNames(ids)
	local names = { }
	for i, id in ipairs(ids) do
		names[#names + 1] = (i == 1 and 'horn: ' or '') .. ToneName(id)
	end
	return table.concat(names, ', ')
end

--- 'LSPD sounds' / 'US ELECTRONIC sounds' / 'GTA sounds', from the tone's sound set
local function ToneOrigin(id)
	local tone = SIRENS[id]
	local set = (tone and type(tone.Ref) == 'string' and tone.Ref or ''):upper()
	local dept = set:match('VEHAUD_(%u+)_') or set:match('^BLAZE_(.+)_SOUNDSET$')
	return (dept and dept:gsub('_', ' ') or 'GTA') .. ' sounds'
end

--- 'in packs: lspd, sheriff' (config.lua packs that already use the tone)
local function TonePacks(id)
	local used = { }
	for _, pack in ipairs(BLVC_PACK_LIST) do
		for _, t in ipairs(pack.tones) do
			if t == id then
				used[#used + 1] = pack.name
				break
			end
		end
	end
	return #used > 0 and ('in packs: ' .. table.concat(used, ', ')) or 'not in a pack yet'
end

local OpenSetup, OpenBuilder, OpenOrder, OpenStartFrom

local function OpenTones(vehicle)
	local options = { }
	for id, tone in ipairs(SIRENS) do
		options[#options + 1] = {
			title = ('#%d  %s'):format(id, tone.Name),
			description = ('%s  |  %s'):format(ToneOrigin(id), TonePacks(id)),
			icon = 'volume-high',
			onSelect = function()
				Preview(vehicle, id)
				BLVC_UI.ShowContext('blvc_setup_tones')
			end,
		}
	end
	BLVC_UI.Context({ id = 'blvc_setup_tones', title = 'Preview tones', menu = 'blvc_setup', onExit = StopPreview, options = options })
end

---------------------------------------------------------------------
-- BUILD A PACK: name it, add tones in order (first = air horn), save
---------------------------------------------------------------------
local MAX_TONES = 20
local draft = { name = nil, tones = { } }

local function CopyList(list)
	local out = { }
	for i, v in ipairs(list or { }) do out[i] = v end
	return out
end

--- replace = index of a tone to swap out (nil = add a new tone at the end)
local function OpenTonePicker(vehicle, model, label, replace)
	local slot = replace or (#draft.tones + 1)
	local slot_name = slot == 1 and 'the air horn' or ('siren %d'):format(slot - 1)
	local back = replace and 'blvc_setup_order' or 'blvc_setup_build'
	local options = { }
	for id, tone in ipairs(SIRENS) do
		options[#options + 1] = {
			title = ('#%d  %s'):format(id, tone.Name),
			description = ('%s  |  %s'):format(ToneOrigin(id), TonePacks(id)),
			icon = 'music',
			arrow = true,
			onSelect = function()
				BLVC_UI.Context({
					id = 'blvc_setup_tone',
					title = tone.Name,
					menu = 'blvc_setup_pick',
					onExit = StopPreview,
					options = {
						{
							title = 'Preview', description = 'Play it on this vehicle', icon = 'play',
							onSelect = function()
								Preview(vehicle, id)
								BLVC_UI.ShowContext('blvc_setup_tone')
							end,
						},
						{
							title = replace and ('Use it as %s'):format(slot_name) or ('Add as %s'):format(slot_name),
							description = replace and ('Replaces %s'):format(ToneName(draft.tones[replace]))
								or (slot == 1 and 'The first tone of a pack is the air horn (E)' or 'Sirens play in the order you add them (R cycles, 1-0 jump)'),
							icon = replace and 'right-left' or 'plus',
							onSelect = function()
								StopPreview()
								if replace then
									draft.tones[replace] = id
									OpenOrder(vehicle, model, label)
								else
									draft.tones[#draft.tones + 1] = id
									OpenBuilder(vehicle, model, label)
								end
							end,
						},
					},
				})
			end,
		}
	end
	BLVC_UI.Context({
		id = 'blvc_setup_pick',
		title = replace and ('Swap %s'):format(slot_name) or ('Pick %s'):format(slot_name),
		menu = back,
		onExit = StopPreview,
		options = options,
	})
end

--- Pick a tone, then swap it for another sound, move it up / down or remove it
OpenOrder = function(vehicle, model, label)
	local options = { }
	for i, id in ipairs(draft.tones) do
		options[#options + 1] = {
			title = ('%d. %s%s'):format(i, i == 1 and 'horn: ' or '', ToneName(id)),
			description = i == 1 and 'Air horn (E)' or ('Siren %d (R cycles, key %d)'):format(i - 1, (i - 1) % 10),
			icon = 'grip-lines', arrow = true,
			onSelect = function()
				local function Move(to)
					draft.tones[i], draft.tones[to] = draft.tones[to], draft.tones[i]
					OpenOrder(vehicle, model, label)
				end
				BLVC_UI.Context({
					id = 'blvc_setup_order_tone',
					title = ToneName(id),
					menu = 'blvc_setup_order',
					onExit = StopPreview,
					options = {
						{ title = 'Preview', icon = 'play', onSelect = function() Preview(vehicle, id) BLVC_UI.ShowContext('blvc_setup_order_tone') end },
						{
							title = 'Swap for another sound', description = 'Pick a different tone for this spot', icon = 'right-left', arrow = true,
							onSelect = function() StopPreview() OpenTonePicker(vehicle, model, label, i) end,
						},
						{ title = 'Move up', description = i == 2 and 'Becomes the air horn' or nil, icon = 'arrow-up', disabled = i == 1, onSelect = function() Move(i - 1) end },
						{ title = 'Move down', description = i == 1 and 'The next tone becomes the air horn' or nil, icon = 'arrow-down', disabled = i == #draft.tones, onSelect = function() Move(i + 1) end },
						{
							title = 'Remove', icon = 'trash',
							onSelect = function()
								table.remove(draft.tones, i)
								if #draft.tones > 0 then OpenOrder(vehicle, model, label) else OpenBuilder(vehicle, model, label) end
							end,
						},
					},
				})
			end,
		}
	end
	BLVC_UI.Context({ id = 'blvc_setup_order', title = 'Edit the tones', menu = 'blvc_setup_build', onExit = StopPreview, options = options })
end

--- Pick an existing pack (config.lua or built in game) to start from, with previews
OpenStartFrom = function(vehicle, model, label)
	local options = { }
	for _, pack in ipairs(BLVC_PACK_LIST) do
		options[#options + 1] = {
			title = pack.custom and ('%s  (built in game)'):format(pack.name) or pack.name,
			description = ToneNames(pack.tones),
			icon = pack.custom and 'wand-magic-sparkles' or 'list',
			arrow = true,
			onSelect = function()
				local opts = {
					{
						title = 'Start from this pack',
						description = #draft.tones > 0 and 'Replaces the tones in the builder with these' or 'Copies its tones into the builder',
						icon = 'copy',
						onSelect = function()
							StopPreview()
							draft = { name = nil, tones = CopyList(pack.tones), from = pack.name }
							OpenBuilder(vehicle, model, label)
						end,
					},
					{
						title = 'Play the pack in order', icon = 'play',
						onSelect = function()
							PreviewInOrder(vehicle, pack.tones)
							BLVC_UI.ShowContext('blvc_setup_from_pack')
						end,
					},
				}
				for i, id in ipairs(pack.tones) do
					opts[#opts + 1] = {
						title = ('Preview %s%s'):format(i == 1 and 'horn: ' or '', ToneName(id)),
						icon = 'volume-high',
						onSelect = function()
							Preview(vehicle, id)
							BLVC_UI.ShowContext('blvc_setup_from_pack')
						end,
					}
				end
				BLVC_UI.Context({ id = 'blvc_setup_from_pack', title = ('Pack "%s"'):format(pack.name), menu = 'blvc_setup_from', onExit = StopPreview, options = opts })
			end,
		}
	end
	BLVC_UI.Context({ id = 'blvc_setup_from', title = 'Start from an existing pack', menu = 'blvc_setup_build', onExit = StopPreview, options = options })
end

OpenBuilder = function(vehicle, model, label)
	local count = #draft.tones
	local ready = draft.name ~= nil and count >= 2
	local order = count > 0 and ToneNames(draft.tones) or 'No tones yet. Add the air horn first, then the sirens.'

	BLVC_UI.Context({
		id = 'blvc_setup_build',
		title = draft.editing and ('Edit pack "%s"'):format(draft.name) or (draft.from and ('New pack from "%s"'):format(draft.from)) or 'Build a siren pack',
		menu = 'blvc_setup',
		onExit = StopPreview,
		options = {
			{ title = ('Order (%d / %d)'):format(count, MAX_TONES), description = order, icon = 'circle-info', readOnly = true },
			{
				title = draft.name and ('Name: %s'):format(draft.name) or 'Name the pack',
				description = draft.editing and 'Renaming saves it as a new pack' or 'Letters, numbers, spaces, - and _',
				icon = 'pen',
				onSelect = function()
					local text = BLVC_UI.Input('Siren pack name', draft.name, 24)
					if text then
						text = text:lower():gsub('[^%w _%-]', ''):gsub('^%s+', ''):gsub('%s+$', '')
						if text ~= '' then
							if CONFIG_PACKS[text] then
								BLVC_UI.Notify({ type = 'error', description = ('"%s" is a pack from config.lua. Pick another name.'):format(text) })
							else
								if text ~= draft.name then draft.editing = false end
								draft.name = text
							end
						end
					end
					OpenBuilder(vehicle, model, label)
				end,
			},
			{
				title = 'Start from an existing pack', description = 'Copy a pack (e.g. lspd), then change its order or tones',
				icon = 'copy', arrow = true,
				onSelect = function() OpenStartFrom(vehicle, model, label) end,
			},
			{
				title = count == 0 and 'Add the air horn' or ('Add siren %d'):format(count),
				description = 'Pick from every tone, any department',
				icon = 'plus', arrow = true,
				disabled = count >= MAX_TONES,
				onSelect = function() OpenTonePicker(vehicle, model, label) end,
			},
			{
				title = 'Edit the tones', description = 'Swap a tone for another sound, move it up or down, or remove it',
				icon = 'sliders', arrow = true,
				disabled = count == 0,
				onSelect = function() OpenOrder(vehicle, model, label) end,
			},
			{
				title = 'Remove the last tone',
				description = count > 0 and ToneName(draft.tones[count]) or nil,
				icon = 'delete-left',
				disabled = count == 0,
				onSelect = function()
					draft.tones[count] = nil
					OpenBuilder(vehicle, model, label)
				end,
			},
			{
				title = 'Play the pack in order', description = 'Each tone for a couple of seconds', icon = 'play',
				disabled = count == 0,
				onSelect = function()
					PreviewInOrder(vehicle, draft.tones)
					BLVC_UI.ShowContext('blvc_setup_build')
				end,
			},
			{
				title = 'Save the pack', description = ready and 'Saved for everyone, no restart needed' or 'Needs a name and at least 2 tones (air horn + a siren)',
				icon = 'floppy-disk',
				disabled = not ready,
				onSelect = function()
					StopPreview()
					TriggerServerEvent('blaze_lvc:setup:savePack', draft.name, draft.tones)
				end,
			},
			{
				title = ('Save and use it for %s'):format(label), description = ready and 'Saves the pack and gives it to this vehicle model' or 'Needs a name and at least 2 tones',
				icon = 'check',
				disabled = not ready,
				onSelect = function()
					StopPreview()
					TriggerServerEvent('blaze_lvc:setup:savePack', draft.name, draft.tones, model, label)
				end,
			},
			{
				title = 'Start over', icon = 'rotate-left',
				disabled = count == 0 and draft.name == nil,
				onSelect = function()
					draft = { name = nil, tones = { } }
					OpenBuilder(vehicle, model, label)
				end,
			},
		},
	})
end

---------------------------------------------------------------------
-- CHOOSE A PACK (config.lua packs and packs built in game)
---------------------------------------------------------------------
local function OpenPacks(vehicle, model, label)
	local options = { }
	for _, pack in ipairs(BLVC_PACK_LIST) do
		options[#options + 1] = {
			title = pack.custom and ('%s  (built in game)'):format(pack.name) or pack.name,
			description = ToneNames(pack.tones),
			icon = pack.custom and 'wand-magic-sparkles' or 'list',
			arrow = true,
			onSelect = function()
				local opts = {
					{
						title = ('Use "%s" for %s'):format(pack.name, label),
						description = 'Saves it for everyone. No restart needed.',
						icon = 'check',
						onSelect = function()
							StopPreview()
							TriggerServerEvent('blaze_lvc:setup:assign', model, label, pack.name)
						end,
					},
					{
						title = 'Play the pack in order', icon = 'play',
						onSelect = function()
							PreviewInOrder(vehicle, pack.tones)
							BLVC_UI.ShowContext('blvc_setup_pack')
						end,
					},
				}
				for i, id in ipairs(pack.tones) do
					opts[#opts + 1] = {
						title = ('Preview %s%s'):format(i == 1 and 'horn: ' or '', ToneName(id)),
						icon = 'volume-high',
						onSelect = function()
							Preview(vehicle, id)
							BLVC_UI.ShowContext('blvc_setup_pack')
						end,
					}
				end
				if pack.custom then
					opts[#opts + 1] = {
						title = 'Edit this pack', description = 'Change its tones or their order', icon = 'pen', arrow = true,
						onSelect = function()
							StopPreview()
							draft = { name = pack.name, tones = CopyList(pack.tones), editing = true }
							OpenBuilder(vehicle, model, label)
						end,
					}
					opts[#opts + 1] = {
						title = 'Delete this pack', description = 'Vehicles using it go back to config.lua', icon = 'trash',
						onSelect = function()
							StopPreview()
							if LVCMenu.Confirm('Delete siren pack', ('Delete "%s"? Vehicles using it go back to what config.lua says.'):format(pack.name)) then
								TriggerServerEvent('blaze_lvc:setup:deletePack', pack.name)
							end
						end,
					}
				end
				BLVC_UI.Context({
					id = 'blvc_setup_pack',
					title = ('Pack "%s"'):format(pack.name),
					menu = 'blvc_setup_packs',
					onExit = StopPreview,
					options = opts,
				})
			end,
		}
	end
	BLVC_UI.Context({ id = 'blvc_setup_packs', title = 'Choose a siren pack', menu = 'blvc_setup', onExit = StopPreview, options = options })
end

---------------------------------------------------------------------
-- VEHICLE LIST: every vehicle on the server, grouped by vehicle pack (the resource it comes from).
-- Which preset a car uses: its own > its vehicle pack's > config.lua > 'default'.
---------------------------------------------------------------------
local vl_groups = nil		-- the list from the server, kept until "Search resources again"
local vl_all = false		-- false = emergency vehicles only
local vl_emergency = { }	-- [spawn name] = true / false, worked out once
local OpenVehicleList, OpenVehicleGroup, OpenVehicleCar, OpenVehicleSearch

--- Previews play on the vehicle you sit in, or on you when on foot
local function PreviewEntity()
	local ped = PlayerPedId()
	local vehicle = GetVehiclePedIsIn(ped, false)
	return vehicle ~= 0 and vehicle or ped
end

--- The car's own setting from saved_assignments.json (the model hash may be saved signed or unsigned)
local function OwnSetting(hash)
	local list = GlobalState.blvc_assignments or { }
	local entry = list[tostring(hash)]
	if entry == nil then
		local other = hash < 0 and hash + 4294967296 or hash - 4294967296
		entry = list[tostring(math.floor(other))]
	end
	return type(entry) == 'table' and entry or nil
end

local function CarLabel(v)
	if v.label and v.label ~= '' then
		return v.label
	end
	local display = GetDisplayNameFromVehicleModel(GetHashKey(v.model))
	if display and display ~= '' and display ~= 'CARNOTFOUND' then
		local text = GetLabelText(display)
		if text and text ~= 'NULL' then
			return text
		end
		return display
	end
	return v.model
end

local function IsEmergency(v)
	if vl_emergency[v.model] == nil then
		local hash = GetHashKey(v.model)
		vl_emergency[v.model] = v.category == 'emergency' or (IsModelInCdimage(hash) and GetVehicleClassFromName(hash) == 18) or false
	end
	return vl_emergency[v.model]
end

local FROM_TEXT = { ['own setting'] = 'Set on this car', ['from pack'] = 'From its vehicle pack', ['config.lua'] = 'From config.lua' }

--- Which preset a car uses, and where it comes from: 'own setting' | 'from pack' | 'config.lua'
local function CarPreset(v, group)
	local own = OwnSetting(GetHashKey(v.model))
	if own and own.pack then
		return own.pack, 'own setting'
	end
	local from_group = group and (GlobalState.blvc_groups or { })[group.key]
	if type(from_group) == 'table' and from_group.pack then
		return from_group.pack, 'from pack'
	end
	return BlazeLVC_ConfigPackFor(v.model), 'config.lua'
end

local function GroupPreset(group)
	local entry = (GlobalState.blvc_groups or { })[group.key]
	return type(entry) == 'table' and entry.pack or nil
end

--- The cars of a group the filter lets through
local function ShownCars(group)
	local cars = { }
	for _, v in ipairs(group.models or { }) do
		if vl_all or IsEmergency(v) then
			cars[#cars + 1] = v
		end
	end
	return cars
end

local function LoadVehicleList(rescan)
	if vl_groups and not rescan then
		return vl_groups
	end
	local groups = lib.callback.await('blaze_lvc:setup:vehicles', false, rescan == true)
	if type(groups) ~= 'table' then
		BLVC_UI.Notify({ type = 'error', description = 'Could not get the vehicle list.' })
		return nil
	end
	vl_groups = groups
	return groups
end

--- One row per preset (config.lua and built in game); picking one lets you use it or hear it first.
--- clear = optional extra row at the top.
local function OpenPresetPicker(id, title, back, on_pick, clear)
	local options = { }
	if clear then
		options[1] = clear
	end
	for _, pack in ipairs(BLVC_PACK_LIST) do
		options[#options + 1] = {
			title = pack.custom and ('%s  (built in game)'):format(pack.name) or pack.name,
			description = ToneNames(pack.tones),
			icon = pack.custom and 'wand-magic-sparkles' or 'list',
			arrow = true,
			onSelect = function()
				BLVC_UI.Context({
					id = id .. '_one',
					title = ('Preset "%s"'):format(pack.name),
					menu = id,
					onExit = StopPreview,
					options = {
						{
							title = 'Use this preset', icon = 'check',
							onSelect = function()
								StopPreview()
								on_pick(pack.name)
							end,
						},
						{
							title = 'Play it in order', description = 'Each tone for a couple of seconds', icon = 'play',
							onSelect = function()
								PreviewInOrder(PreviewEntity(), pack.tones)
								BLVC_UI.ShowContext(id .. '_one')
							end,
						},
					},
				})
			end,
		}
	end
	BLVC_UI.Context({ id = id, title = title, menu = back, onExit = StopPreview, options = options })
end

--- One car. reopen_back rebuilds the screen it came from, so going back shows the change too.
OpenVehicleCar = function(v, group, back, reopen_back)
	local label = CarLabel(v)
	local hash = GetHashKey(v.model)
	local pack, from = CarPreset(v, group)
	local ids = BLVC_PACKS[pack]
	local function Refresh()
		SetTimeout(400, function()	-- wait for the new GlobalState
			if reopen_back then reopen_back() end
			OpenVehicleCar(v, group, back, reopen_back)
		end)
	end

	BLVC_UI.Context({
		id = 'blvc_vl_car',
		title = ('%s (%s)'):format(label, v.model),
		menu = back,
		onExit = StopPreview,
		options = {
			{
				title = ('Uses "%s"'):format(pack),
				description = ('%s  |  %s'):format(FROM_TEXT[from], ids and ToneNames(ids) or 'no tones'),
				icon = 'circle-info', readOnly = true,
			},
			{
				title = 'Choose preset for this car', description = 'Wins over the vehicle pack preset', icon = 'list', arrow = true,
				onSelect = function()
					OpenPresetPicker('blvc_vl_carpick', ('Preset for %s'):format(label), 'blvc_vl_car', function(name)
						TriggerServerEvent('blaze_lvc:setup:assign', hash, label, name)
						Refresh()
					end)
				end,
			},
			{
				title = 'Preview preset in order', icon = 'play',
				disabled = ids == nil,
				onSelect = function()
					PreviewInOrder(PreviewEntity(), ids)
					BLVC_UI.ShowContext('blvc_vl_car')
				end,
			},
			{
				title = 'Use pack preset', description = from == 'own setting' and 'Remove this car\'s own setting' or 'This car has no own setting',
				icon = 'rotate-left',
				disabled = from ~= 'own setting',
				onSelect = function()
					TriggerServerEvent('blaze_lvc:setup:assign', hash, label, nil)
					Refresh()
				end,
			},
		},
	})
end

--- One vehicle pack (resource): its preset, then its cars
OpenVehicleGroup = function(group)
	local preset = GroupPreset(group)
	local function Refresh()
		SetTimeout(400, function()
			OpenVehicleList()	-- so the list shows the new preset when you go back
			OpenVehicleGroup(group)
		end)
	end

	local options = {
		{
			title = ('Pack preset: %s'):format(preset or 'none'),
			description = preset and BLVC_PACKS[preset] and ToneNames(BLVC_PACKS[preset]) or 'Cars use their own setting or config.lua',
			icon = 'circle-info', readOnly = true,
		},
		{
			title = 'Set preset for the whole pack', description = 'Cars with their own setting keep it', icon = 'layer-group', arrow = true,
			onSelect = function()
				OpenPresetPicker('blvc_vl_grppick', ('Preset for %s'):format(group.label), 'blvc_vl_group', function(name)
					TriggerServerEvent('blaze_lvc:setup:assignGroup', group.key, name)
					Refresh()
				end)
			end,
		},
	}
	if preset then
		options[#options + 1] = {
			title = 'Clear pack preset', description = 'Its cars go back to config.lua (a car\'s own setting stays)', icon = 'eraser',
			onSelect = function()
				TriggerServerEvent('blaze_lvc:setup:assignGroup', group.key, nil)
				Refresh()
			end,
		}
	end
	for _, v in ipairs(ShownCars(group)) do
		local pack, from = CarPreset(v, group)
		options[#options + 1] = {
			title = ('%s | %s (%s)'):format(v.model, pack, from),
			description = CarLabel(v),
			icon = 'car',
			iconColor = (from == 'own setting' and '#f5b54a') or (from == 'from pack' and '#55d6a5') or nil,
			arrow = true,
			onSelect = function()
				OpenVehicleCar(v, group, 'blvc_vl_group', function() OpenVehicleGroup(group) end)
			end,
		}
	end
	BLVC_UI.Context({ id = 'blvc_vl_group', title = group.label, menu = 'blvc_vl', onExit = StopPreview, options = options })
end

--- Cars whose spawn name or label has the text in it (all vehicles, whatever the filter)
OpenVehicleSearch = function(text)
	local q = text:lower()
	local options = { }
	for _, group in ipairs(vl_groups or { }) do
		for _, v in ipairs(group.models or { }) do
			local label = CarLabel(v)
			if v.model:find(q, 1, true) or label:lower():find(q, 1, true) then
				local pack, from = CarPreset(v, group)
				options[#options + 1] = {
					title = ('%s | %s (%s) | %s'):format(v.model, pack, from, group.label),
					description = label,
					icon = 'car',
					iconColor = (from == 'own setting' and '#f5b54a') or (from == 'from pack' and '#55d6a5') or nil,
					arrow = true,
					onSelect = function()
						OpenVehicleCar(v, group, 'blvc_vl_search', function() OpenVehicleSearch(text) end)
					end,
				}
			end
		end
	end
	if #options == 0 then
		options[1] = { title = ('Nothing found for "%s"'):format(text), description = 'Try part of the spawn name', icon = 'circle-info', readOnly = true }
	end
	BLVC_UI.Context({ id = 'blvc_vl_search', title = ('Search: %s'):format(text), menu = 'blvc_vl', onExit = StopPreview, options = options })
end

OpenVehicleList = function(rescan)
	local groups = LoadVehicleList(rescan)
	if not groups then return end
	local in_vehicle = GetVehiclePedIsIn(PlayerPedId(), false) ~= 0

	local options = {
		{
			title = 'Search', description = 'Spawn name or label', icon = 'magnifying-glass', arrow = true,
			onSelect = function()
				local text = BLVC_UI.Input('Search vehicles', '', 30)
				if text then
					OpenVehicleSearch(text)
				else
					OpenVehicleList()
				end
			end,
		},
		{
			title = vl_all and 'Showing: all vehicles' or 'Showing: emergency only', description = 'Select to switch', icon = 'filter',
			onSelect = function()
				vl_all = not vl_all
				OpenVehicleList()
			end,
		},
	}
	local shown = 0
	for _, group in ipairs(groups) do
		local cars = ShownCars(group)
		if #cars > 0 then
			shown = shown + 1
			options[#options + 1] = {
				title = group.label,
				description = ('%d vehicle%s | preset: %s'):format(#cars, #cars == 1 and '' or 's', GroupPreset(group) or 'none'),
				icon = 'folder', arrow = true,
				onSelect = function() OpenVehicleGroup(group) end,
			}
		end
	end
	if shown == 0 then
		options[#options + 1] = {
			title = vl_all and 'No vehicles found' or 'No emergency vehicles found',
			description = vl_all and 'Try "Search resources again"' or 'Switch the filter to see all vehicles',
			icon = 'circle-info', readOnly = true,
		}
	end
	options[#options + 1] = {
		title = 'Search resources again', description = 'After adding or restarting a vehicle pack', icon = 'rotate',
		onSelect = function() OpenVehicleList(true) end,
	}
	BLVC_UI.Context({ id = 'blvc_vl', title = 'Vehicle list', menu = in_vehicle and 'blvc_setup' or nil, onExit = StopPreview, options = options })
end

--- The vehicle pack preset of the car you sit in, if it has one
local function FindGroupPack(model)
	for name, pack in pairs(GlobalState.blvc_group_assignments or { }) do
		if GetHashKey(name) == model then
			return pack
		end
	end
end

---------------------------------------------------------------------
-- MAIN SETUP MENU
---------------------------------------------------------------------
OpenSetup = function()
	local ped = PlayerPedId()
	local vehicle = GetVehiclePedIsIn(ped, false)
	if vehicle == 0 then
		OpenVehicleList()	-- on foot: the vehicle list
		return
	end

	local model = GetEntityModel(vehicle)
	local label = GetDisplayNameFromVehicleModel(model)
	local saved = OwnSetting(model)
	local ids, profile = UTIL:GetProfileFromTable('SIRENS', SIREN_ASSIGNMENTS, vehicle, true)
	local group_pack = (type(profile) == 'string' and profile:sub(1, 1) == '@') and FindGroupPack(model) or nil
	local source_text
	if saved then
		source_text = ('Set on this car: pack "%s"'):format(saved.pack)
	elseif group_pack then
		source_text = ('From its vehicle pack: "%s"'):format(group_pack)
	elseif profile == 'DEFAULT' then
		source_text = 'Not listed: uses the "default" pack'
	elseif profile then
		source_text = ('From config.lua (%s)'):format(profile)
	else
		source_text = 'No sirens'
	end

	BLVC_UI.Context({
		id = 'blvc_setup',
		title = ('Siren setup: %s'):format(label),
		onExit = StopPreview,
		options = {
			{ title = source_text, description = (ids and #ids > 0) and ToneNames(ids) or 'no tones', icon = 'circle-info', readOnly = true },
			{ title = 'Vehicle list', description = 'Every vehicle, grouped by vehicle pack', icon = 'car', arrow = true, onSelect = function() OpenVehicleList() end },
			{ title = 'Choose a siren pack', description = 'Preview a pack and use it for this model', icon = 'list', arrow = true, onSelect = function() OpenPacks(vehicle, model, label) end },
			{
				title = 'Build a siren pack', description = 'Pick any tones, in the order you want', icon = 'wand-magic-sparkles', arrow = true,
				onSelect = function() OpenBuilder(vehicle, model, label) end,
			},
			{ title = 'Preview any tone', description = 'Play each tone on this vehicle', icon = 'volume-high', arrow = true, onSelect = function() OpenTones(vehicle) end },
			{
				title = 'Remove this car\'s own setup', description = 'Go back to its vehicle pack / config.lua', icon = 'rotate-left',
				disabled = saved == nil,
				onSelect = function() TriggerServerEvent('blaze_lvc:setup:assign', model, label, nil) end,
			},
		},
	})
end

RegisterNetEvent('blaze_lvc:setup:open', function()
	OpenSetup()
end)

---------------------------------------------------------------------
-- Saved packs and assignments (from any admin) apply for everyone straight away
local function ReloadMyVehicle()
	if player_is_emerg_driver and veh ~= nil then
		TriggerEvent('lvc:onVehicleChange')	-- reload the tones of the vehicle you sit in
	end
end

AddStateBagChangeHandler('blvc_packs', 'global', function(_, _, value)
	BlazeLVC_ApplySavedPacks(value)
	ReloadMyVehicle()
end)

AddStateBagChangeHandler('blvc_assignments', 'global', function(_, _, value)
	BlazeLVC_ApplySavedAssignments(value)
	ReloadMyVehicle()
end)

AddStateBagChangeHandler('blvc_group_assignments', 'global', function(_, _, value)
	BlazeLVC_ApplyGroupAssignments(value)
	ReloadMyVehicle()
end)

CreateThread(function()
	BlazeLVC_ApplySavedPacks(GlobalState.blvc_packs)	-- packs first: assignments may use them
	BlazeLVC_ApplyGroupAssignments(GlobalState.blvc_group_assignments)
	BlazeLVC_ApplySavedAssignments(GlobalState.blvc_assignments)
	ReloadMyVehicle()
end)
