--[[
---------------------------------------------------
BLAZE LVC - IN-GAME SIREN SETUP (server)
---------------------------------------------------
/lvcsetup (ace "command.lvcsetup") opens the setup menu.
  saved_packs.json        siren packs built in game: { ['pack name'] = { 'TONE NAME', ... } }
  saved_assignments.json  which pack a vehicle model uses: { ['<model hash>'] = { pack, label } }
  saved_groups.json       which pack a whole vehicle pack (resource) uses: { ['<resource>'] = { pack } }
                          A car's own pack (saved_assignments.json) beats its vehicle pack's.
All are shared with every player through GlobalState, so changes apply at once.
---------------------------------------------------
]]
local RES = GetCurrentResourceName()
local FILE = 'saved_assignments.json'
local PACK_FILE = 'saved_packs.json'
local GROUP_FILE = 'saved_groups.json'
local COMMAND = (Config.Setup and Config.Setup.command) or 'lvcsetup'
local ACE = 'command.' .. COMMAND
local MAX_TONES = 20

local saved = { }
local saved_packs = { }
local saved_groups = { }

local function Who(src)
	return ('%s (#%s)'):format(GetPlayerName(src) or '?', src)
end

local function Decode(file)
	local raw = LoadResourceFile(RES, file)
	local ok, data = pcall(json.decode, raw or '')
	return (ok and type(data) == 'table') and data or { }
end

--- { ['<spawn name>'] = 'ems' } for every car of every vehicle pack that has a preset
local function GroupAssignments()
	local map = { }
	for _, group in ipairs(BLVC_VEHICLES.groups or { }) do
		local entry = saved_groups[group.key]
		if type(entry) == 'table' and entry.pack then
			for _, v in ipairs(group.models) do
				map[v.model] = entry.pack
			end
		end
	end
	return map
end

local function PublishGroups()
	local map = GroupAssignments()
	BlazeLVC_ApplyGroupAssignments(map)
	GlobalState.blvc_groups = saved_groups
	GlobalState.blvc_group_assignments = map
end

local function SaveGroups()
	SaveResourceFile(RES, GROUP_FILE, json.encode(saved_groups, { indent = true }), -1)
	PublishGroups()
end

local function Load()
	-- packs first: assignments may use them
	saved_packs = Decode(PACK_FILE)
	BlazeLVC_ApplySavedPacks(saved_packs)
	for name in pairs(saved_packs) do
		if not BLVC_CUSTOM_PACKS[tostring(name):lower()] then
			print(('^3[blaze_lvc]^7 %s: pack "%s" was skipped (name used by config.lua, or fewer than 2 known tones).'):format(PACK_FILE, tostring(name)))
		end
	end
	GlobalState.blvc_packs = saved_packs

	saved = Decode(FILE)
	-- only keep assignments whose pack still exists
	for hash, entry in pairs(saved) do
		if type(entry) ~= 'table' or not BLVC_PACKS[tostring(entry.pack):lower()] then
			print(('^3[blaze_lvc]^7 %s: dropped "%s" (siren pack "%s" no longer exists).'):format(FILE, type(entry) == 'table' and tostring(entry.label) or hash, type(entry) == 'table' and tostring(entry.pack) or '?'))
			saved[hash] = nil
		end
	end
	BlazeLVC_ApplySavedAssignments(saved)
	GlobalState.blvc_assignments = saved

	saved_groups = Decode(GROUP_FILE)
	-- only keep vehicle pack presets whose pack still exists
	for key, entry in pairs(saved_groups) do
		if type(entry) ~= 'table' or not BLVC_PACKS[tostring(entry.pack):lower()] then
			print(('^3[blaze_lvc]^7 %s: dropped "%s" (siren pack "%s" no longer exists).'):format(GROUP_FILE, tostring(key), type(entry) == 'table' and tostring(entry.pack) or '?'))
			saved_groups[key] = nil
		end
	end
	GlobalState.blvc_groups = saved_groups
	-- other resources (the vehicle packs) may still be starting: search them a little later
	SetTimeout(5000, function()
		BlazeLVC_ScanVehicles()
		PublishGroups()
	end)

	local n, p = 0, 0
	for _ in pairs(saved) do n = n + 1 end
	for _ in pairs(BLVC_CUSTOM_PACKS) do p = p + 1 end
	if n > 0 or p > 0 then
		print(('^2[blaze_lvc]^7 In-game setup: %d siren pack(s) built in game, %d vehicle(s) assigned.'):format(p, n))
	end
end

local function SaveAssignments()
	SaveResourceFile(RES, FILE, json.encode(saved, { indent = true }), -1)
	BlazeLVC_ApplySavedAssignments(saved)
	GlobalState.blvc_assignments = saved
end

local function SavePacks()
	SaveResourceFile(RES, PACK_FILE, json.encode(saved_packs, { indent = true }), -1)
	BlazeLVC_ApplySavedPacks(saved_packs)
	GlobalState.blvc_packs = saved_packs
end

local function Allowed(src)
	if IsPlayerAceAllowed(src, ACE) then
		return true
	end
	print(('^1[blaze_lvc]^7 %s tried to change siren setup without the "%s" ace.'):format(Who(src), ACE))
	return false
end

local function Notify(src, kind, text)
	TriggerClientEvent('blaze_lvc:notify', src, { type = kind, description = text })
end

RegisterCommand(COMMAND, function(source)
	if source == 0 then
		print('[blaze_lvc] Use this in game: in a vehicle to set it up, or on foot for the vehicle list.')
		return
	end
	TriggerClientEvent('blaze_lvc:setup:open', source)
end, true)

--- Which pack a vehicle model uses (pack nil = back to its vehicle pack / config.lua)
local function Assign(src, model, label, pack)
	if type(model) ~= 'number' then
		return false
	end
	local key = tostring(math.floor(model))
	label = type(label) == 'string' and label:sub(1, 40) or key

	if pack == nil then
		saved[key] = nil
		print(('^2[blaze_lvc]^7 %s removed the own siren setup of %s (back to its vehicle pack / config.lua).'):format(Who(src), label))
	elseif type(pack) == 'string' and BLVC_PACKS[pack:lower()] then
		saved[key] = { pack = pack:lower(), label = label }
		print(('^2[blaze_lvc]^7 %s set %s to siren pack "%s".'):format(Who(src), label, pack:lower()))
	else
		return false
	end
	SaveAssignments()
	Notify(src, 'success', pack and ('%s now uses "%s".'):format(label, pack:lower()) or ('%s goes back to its vehicle pack / config.lua.'):format(label))
	return true
end

RegisterNetEvent('blaze_lvc:setup:assign', function(model, label, pack)
	local src = source
	if Allowed(src) then
		Assign(src, model, label, pack)
	end
end)

--- Build or update a pack. tones = tone ids in order (first = air horn).
--- use_model / use_label: also give it to that vehicle model.
RegisterNetEvent('blaze_lvc:setup:savePack', function(name, tones, use_model, use_label)
	local src = source
	if not Allowed(src) then return end

	if type(name) ~= 'string' then return end
	name = name:lower():gsub('[^%w _%-]', ''):gsub('^%s+', ''):gsub('%s+$', '')
	if #name < 1 or #name > 24 then
		Notify(src, 'error', 'Give the pack a name of 1 to 24 letters or numbers.')
		return
	end
	if CONFIG_PACKS[name] then
		Notify(src, 'error', ('"%s" is a pack from config.lua. Pick another name.'):format(name))
		return
	end
	if type(tones) ~= 'table' or #tones < 2 or #tones > MAX_TONES then
		Notify(src, 'error', ('A pack needs 2 to %d tones: an air horn and at least one siren.'):format(MAX_TONES))
		return
	end
	local names = { }
	for i, id in ipairs(tones) do
		local tone = type(id) == 'number' and SIRENS[id]
		if not tone then
			Notify(src, 'error', ('Tone %d of the pack does not exist.'):format(i))
			return
		end
		names[#names + 1] = tone.Name
	end

	local existed = saved_packs[name] ~= nil
	saved_packs[name] = names
	SavePacks()
	print(('^2[blaze_lvc]^7 %s %s siren pack "%s": %s'):format(Who(src), existed and 'updated' or 'built', name, table.concat(names, ', ')))

	if type(use_model) == 'number' then
		Assign(src, use_model, use_label, name)
	else
		-- vehicles already on this pack pick up the change
		SaveAssignments()
		Notify(src, 'success', ('Siren pack "%s" saved (%d tones).'):format(name, #names))
	end
end)

--- Delete a pack built in game. Vehicles that used it go back to config.lua.
RegisterNetEvent('blaze_lvc:setup:deletePack', function(name)
	local src = source
	if not Allowed(src) or type(name) ~= 'string' then return end
	name = name:lower()
	if not saved_packs[name] then return end

	saved_packs[name] = nil
	SavePacks()
	local freed = 0
	for hash, entry in pairs(saved) do
		if type(entry) == 'table' and entry.pack == name then
			saved[hash] = nil
			freed = freed + 1
		end
	end
	SaveAssignments()
	for key, entry in pairs(saved_groups) do
		if type(entry) == 'table' and entry.pack == name then
			saved_groups[key] = nil
			freed = freed + 1
		end
	end
	SaveGroups()
	print(('^2[blaze_lvc]^7 %s deleted siren pack "%s" (%d vehicle(s) / vehicle pack(s) back to config.lua).'):format(Who(src), name, freed))
	Notify(src, 'success', ('Siren pack "%s" deleted.'):format(name))
end)

local function FindGroup(key)
	for _, group in ipairs(BLVC_VEHICLES.groups or { }) do
		if group.key == key then
			return group
		end
	end
end

--- Give a whole vehicle pack (resource) one preset. pack nil = remove it.
RegisterNetEvent('blaze_lvc:setup:assignGroup', function(key, pack)
	local src = source
	if not Allowed(src) or type(key) ~= 'string' then return end
	local group = FindGroup(key)
	if not group then
		Notify(src, 'error', 'That vehicle pack was not found. Try "Search resources again".')
		return
	end

	if pack == nil then
		saved_groups[key] = nil
		print(('^2[blaze_lvc]^7 %s removed the preset of vehicle pack %s (%d cars).'):format(Who(src), group.label, #group.models))
		Notify(src, 'success', ('%s has no preset now.'):format(group.label))
	elseif type(pack) == 'string' and BLVC_PACKS[pack:lower()] then
		saved_groups[key] = { pack = pack:lower() }
		print(('^2[blaze_lvc]^7 %s set vehicle pack %s (%d cars) to siren pack "%s".'):format(Who(src), group.label, #group.models, pack:lower()))
		Notify(src, 'success', ('%s now uses "%s".'):format(group.label, pack:lower()))
	else
		return
	end
	SaveGroups()
end)

--- The vehicle list for the /lvcsetup menu. rescan = search the resources again.
lib.callback.register('blaze_lvc:setup:vehicles', function(source, rescan)
	if not IsPlayerAceAllowed(source, ACE) then
		return nil
	end
	if rescan or not BLVC_VEHICLES.scanned then
		BlazeLVC_ScanVehicles()
		PublishGroups()
	end
	return BLVC_VEHICLES.groups
end)

CreateThread(Load)
