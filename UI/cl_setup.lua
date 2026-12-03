--[[
---------------------------------------------------
BLAZE LVC - IN-GAME SIREN SETUP (client)
---------------------------------------------------
Opened by the server for players allowed to use /lvcsetup. Preview any tone on the vehicle you sit in,
pick the siren pack it should use, or build your own pack from any tones, in the order you want.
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
-- MAIN SETUP MENU
---------------------------------------------------------------------
OpenSetup = function()
	local ped = PlayerPedId()
	local vehicle = GetVehiclePedIsIn(ped, false)
	if vehicle == 0 then
		BLVC_UI.Notify({ type = 'error', description = 'Sit in the vehicle you want to set up first.' })
		return
	end

	local model = GetEntityModel(vehicle)
	local label = GetDisplayNameFromVehicleModel(model)
	local saved = (GlobalState.blvc_assignments or { })[tostring(model)]
	local ids, profile = UTIL:GetProfileFromTable('SIRENS', SIREN_ASSIGNMENTS, vehicle, true)
	local source_text
	if saved then
		source_text = ('Set in game: pack "%s"'):format(saved.pack)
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
			{ title = 'Choose a siren pack', description = 'Preview a pack and use it for this model', icon = 'list', arrow = true, onSelect = function() OpenPacks(vehicle, model, label) end },
			{
				title = 'Build a siren pack', description = 'Pick any tones, in the order you want', icon = 'wand-magic-sparkles', arrow = true,
				onSelect = function() OpenBuilder(vehicle, model, label) end,
			},
			{ title = 'Preview any tone', description = 'Play each tone on this vehicle', icon = 'volume-high', arrow = true, onSelect = function() OpenTones(vehicle) end },
			{
				title = 'Remove in-game setup', description = 'Go back to what config.lua says', icon = 'rotate-left',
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

CreateThread(function()
	BlazeLVC_ApplySavedPacks(GlobalState.blvc_packs)	-- packs first: assignments may use them
	BlazeLVC_ApplySavedAssignments(GlobalState.blvc_assignments)
	ReloadMyVehicle()
end)
