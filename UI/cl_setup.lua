--[[
---------------------------------------------------
BLAZE LVC - IN-GAME SIREN SETUP (client)
---------------------------------------------------
Opened by the server for players allowed to use /lvcsetup. Preview any tone on the vehicle you sit in,
and pick the siren pack it should use. Saved packs reach every player through GlobalState.
---------------------------------------------------
]]
local preview_sound = nil

local function StopPreview()
	if preview_sound then
		StopSound(preview_sound)
		ReleaseSoundId(preview_sound)
		preview_sound = nil
	end
end

local function Preview(vehicle, tone_id)
	StopPreview()
	local tone = SIRENS[tone_id]
	if not tone or not DoesEntityExist(vehicle) then return end
	local sound = GetSoundId()
	preview_sound = sound
	PlaySoundFromEntity(sound, tone.String, vehicle, tone.Ref, 0, 0)
	SetTimeout(((Config.Setup and Config.Setup.previewSeconds) or 4) * 1000, function()
		if preview_sound == sound then
			StopPreview()
		end
	end)
end

local function ToneNames(ids)
	local names = { }
	for i, id in ipairs(ids) do
		names[#names + 1] = (i == 1 and 'horn: ' or '') .. (SIRENS[id] and SIRENS[id].Name or ('#' .. id))
	end
	return table.concat(names, ', ')
end

local OpenSetup

local function OpenTones(vehicle, back)
	local options = { }
	for id, tone in ipairs(SIRENS) do
		options[#options + 1] = {
			title = ('#%d  %s'):format(id, tone.Name),
			description = ('%s%s'):format(tone.String, tone.Ref ~= 0 and ('  |  ' .. tostring(tone.Ref)) or ''),
			icon = 'volume-high',
			onSelect = function()
				Preview(vehicle, id)
				BLVC_UI.ShowContext('blvc_setup_tones')
			end,
		}
	end
	BLVC_UI.Context({ id = 'blvc_setup_tones', title = 'Preview tones', menu = 'blvc_setup', onExit = StopPreview, options = options })
end

local function OpenPacks(vehicle, model, label)
	local options = { }
	for _, pack in ipairs(BLVC_PACK_LIST) do
		options[#options + 1] = {
			title = pack.name,
			description = ToneNames(pack.tones),
			icon = 'list',
			arrow = true,
			onSelect = function()
				BLVC_UI.Context({
					id = 'blvc_setup_pack',
					title = ('Pack "%s"'):format(pack.name),
					menu = 'blvc_setup_packs',
					onExit = StopPreview,
					options = (function()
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
						}
						for i, id in ipairs(pack.tones) do
							opts[#opts + 1] = {
								title = ('Preview %s%s'):format(i == 1 and 'horn: ' or '', SIRENS[id] and SIRENS[id].Name or ('#' .. id)),
								icon = 'play',
								onSelect = function()
									Preview(vehicle, id)
									BLVC_UI.ShowContext('blvc_setup_pack')
								end,
							}
						end
						return opts
					end)(),
				})
			end,
		}
	end
	BLVC_UI.Context({ id = 'blvc_setup_packs', title = 'Choose a siren pack', menu = 'blvc_setup', onExit = StopPreview, options = options })
end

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
-- Saved assignments (from any admin) apply for everyone straight away
local function ApplySaved(saved)
	BlazeLVC_ApplySavedAssignments(saved)
	if player_is_emerg_driver and veh ~= nil then
		TriggerEvent('lvc:onVehicleChange')	-- reload the tones of the vehicle you sit in
	end
end

AddStateBagChangeHandler('blvc_assignments', 'global', function(_, _, value)
	ApplySaved(value)
end)

CreateThread(function()
	ApplySaved(GlobalState.blvc_assignments)
end)
