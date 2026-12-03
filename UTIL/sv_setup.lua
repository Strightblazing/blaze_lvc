--[[
---------------------------------------------------
BLAZE LVC - IN-GAME SIREN SETUP (server)
---------------------------------------------------
/lvcsetup (ace "command.lvcsetup") opens the setup menu. Assignments are saved to
saved_assignments.json and shared with every player through GlobalState, so they apply at once.
---------------------------------------------------
]]
local RES = GetCurrentResourceName()
local FILE = 'saved_assignments.json'
local COMMAND = (Config.Setup and Config.Setup.command) or 'lvcsetup'
local ACE = 'command.' .. COMMAND

local saved = { }

local function Load()
	local raw = LoadResourceFile(RES, FILE)
	local ok, data = pcall(json.decode, raw or '')
	saved = (ok and type(data) == 'table') and data or { }
	-- only keep packs that still exist in config.lua
	for hash, entry in pairs(saved) do
		if type(entry) ~= 'table' or not BLVC_PACKS[tostring(entry.pack):lower()] then
			print(('^3[blaze_lvc]^7 %s: dropped "%s" (siren pack "%s" is no longer in config.lua).'):format(FILE, type(entry) == 'table' and tostring(entry.label) or hash, type(entry) == 'table' and tostring(entry.pack) or '?'))
			saved[hash] = nil
		end
	end
	GlobalState.blvc_assignments = saved
	local n = 0
	for _ in pairs(saved) do n = n + 1 end
	if n > 0 then
		print(('^2[blaze_lvc]^7 %d vehicle(s) set up in game (%s).'):format(n, FILE))
	end
end

local function Save()
	SaveResourceFile(RES, FILE, json.encode(saved, { indent = true }), -1)
	GlobalState.blvc_assignments = saved
end

RegisterCommand(COMMAND, function(source)
	if source == 0 then
		print('[blaze_lvc] Use this in game, sitting in the vehicle you want to set up.')
		return
	end
	TriggerClientEvent('blaze_lvc:setup:open', source)
end, true)

RegisterNetEvent('blaze_lvc:setup:assign', function(model, label, pack)
	local src = source
	if not IsPlayerAceAllowed(src, ACE) then
		print(('^1[blaze_lvc]^7 %s (#%s) tried to change siren setup without the "%s" ace.'):format(GetPlayerName(src) or '?', src, ACE))
		return
	end
	if type(model) ~= 'number' then
		return
	end
	local key = tostring(math.floor(model))
	label = type(label) == 'string' and label:sub(1, 40) or key

	if pack == nil then
		saved[key] = nil
		print(('^2[blaze_lvc]^7 %s (#%s) removed the in-game siren setup of %s (back to config.lua).'):format(GetPlayerName(src) or '?', src, label))
	elseif type(pack) == 'string' and BLVC_PACKS[pack:lower()] then
		saved[key] = { pack = pack:lower(), label = label }
		print(('^2[blaze_lvc]^7 %s (#%s) set %s to siren pack "%s".'):format(GetPlayerName(src) or '?', src, label, pack:lower()))
	else
		return
	end
	Save()
	TriggerClientEvent('blaze_lvc:notify', src, { type = 'success', description = pack and ('%s now uses "%s".'):format(label, pack:lower()) or ('%s uses config.lua again.'):format(label) })
end)

CreateThread(Load)
