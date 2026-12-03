--[[
---------------------------------------------------
BLAZE LVC - SERVER
---------------------------------------------------
Takes siren / light changes from drivers, checks them, and stores them in the vehicle's state bag
('blvc_<key>'), which FiveM sends to every player near that vehicle (and to anyone who comes close later).
---------------------------------------------------
Based on Luxart Vehicle Control by Lt.Caine, Faction and TrevorBarns.
This program is free software: you can redistribute it and/or modify it under the terms of the
GNU General Public License as published by the Free Software Foundation, either version 3 of the
License, or (at your option) any later version.
---------------------------------------------------
]]

local TONE_COUNT = #SIRENS
local HOOKS_ON = not Config.Hooks or Config.Hooks.enabled ~= false

local function IsTone(v)
	return type(v) == 'number' and v >= 0 and v <= TONE_COUNT and v % 1 == 0
end

local function IsIndicator(v)
	return type(v) == 'number' and v >= 0 and v <= 3 and v % 1 == 0
end

local function IsBool(v)
	return type(v) == 'boolean'
end

-- Every value a client may set, and how to check it.
local VALIDATORS = {
	siren  = IsTone,
	pwr    = IsTone,
	air    = IsTone,
	ind    = IsIndicator,
	lights = IsBool,
	tkd    = IsBool,
	stage  = function(v) return type(v) == 'number' and v >= 0 and v <= 10 and v % 1 == 0 end,
}

-- Values that mean "off": the last driver may still send these after getting out (park kill).
local OFF = { siren = 0, pwr = 0, air = 0, ind = 0, tkd = false, lights = false, stage = 0 }

local RATE_WINDOW = 1000	-- ms
local RATE_MAX = 30			-- sync events per player per window
local rate = { }			-- src -> { start, count }
local last_vehicle = { }	-- src -> vehicle entity
local last_driver = { }		-- vehicle entity -> src

local function RateLimited(src)
	local now = GetGameTimer()
	local r = rate[src]
	if r == nil or now - r.start > RATE_WINDOW then
		rate[src] = { start = now, count = 1 }
		return false
	end
	r.count = r.count + 1
	return r.count > RATE_MAX
end

---------------------------------------------------------------------
-- DEBUG: Config.Debug, or type  lvcserverdebug  in the server console to switch it on / off
---------------------------------------------------------------------
local server_debug = Config.Debug == true

local function Debug(fmt, ...)
	if server_debug then
		print(('^5[blaze_lvc]^7 ' .. fmt):format(...))
	end
end

local function PlayerLabel(src)
	return ('%s (#%s)'):format(GetPlayerName(src) or '?', src)
end

local function VehLabel(ent, net_id)
	if not ent or ent == 0 or not DoesEntityExist(ent) then
		return ('vehicle net %s'):format(tostring(net_id))
	end
	local plate = (GetVehicleNumberPlateText(ent) or '?'):gsub('^%s+', ''):gsub('%s+$', '')
	return ('vehicle [plate %s, net %s]'):format(plate, tostring(net_id or NetworkGetNetworkIdFromEntity(ent)))
end

RegisterCommand('lvcserverdebug', function(source)
	if source ~= 0 then
		return	-- server console only
	end
	server_debug = not server_debug
	print(('^5[blaze_lvc]^7 Server debug %s.'):format(server_debug and '^2on^7' or '^1off^7'))
end, true)

---------------------------------------------------------------------
RegisterNetEvent('blaze_lvc:sync', function(net_id, changes)
	local src = source
	if type(net_id) ~= 'number' or type(changes) ~= 'table' then
		Debug('^1Rejected^7 from %s: bad data (net id %s, changes %s).', PlayerLabel(src), type(net_id), type(changes))
		return
	end
	if RateLimited(src) then
		if rate[src].count == RATE_MAX + 1 then
			Debug('^1Rejected^7 from %s: more than %d changes in a second, ignoring the rest of this second.', PlayerLabel(src), RATE_MAX)
		end
		return
	end

	local ent = NetworkGetEntityFromNetworkId(net_id)
	if ent == 0 or not DoesEntityExist(ent) or GetEntityType(ent) ~= 2 then
		Debug('^1Rejected^7 from %s: %s does not exist on the server (yet).', PlayerLabel(src), VehLabel(nil, net_id))
		return
	end

	local ped = GetPlayerPed(src)
	local driver = GetPedInVehicleSeat(ent, -1)
	local is_driver = driver == ped
	-- after getting out, the last driver may only switch things off
	local was_driver = not is_driver and last_driver[ent] == src and (driver == 0 or not DoesEntityExist(driver))
	if not is_driver and not was_driver then
		Debug('^1Rejected^7 from %s: not the driver of %s.', PlayerLabel(src), VehLabel(ent, net_id))
		return
	end

	local state = Entity(ent).state
	local applied, refused = { }, { }
	for key, value in pairs(changes) do
		if (key == 'lights' or key == 'tkd') and (value == 1 or value == 0) then
			value = value == 1	-- some game builds report true / false as 1 / 0
		end
		local check = VALIDATORS[key]
		if check and check(value) and (is_driver or OFF[key] == value) then
			state:set('blvc_' .. key, value, true)
			applied[key] = value
		else
			refused[#refused + 1] = ('%s=%s'):format(tostring(key), tostring(value))
		end
	end

	if server_debug then
		if next(applied) then
			Debug('%s %s%s -> %s', PlayerLabel(src), was_driver and '(just got out) ' or '', VehLabel(ent, net_id), BlazeLVC_DescribeAll(applied))
		end
		if #refused > 0 then
			Debug('^3Refused^7 from %s on %s: %s (unknown key, bad value, or not "off" after getting out).', PlayerLabel(src), VehLabel(ent, net_id), table.concat(refused, ', '))
		end
	end

	if is_driver then
		last_vehicle[src] = ent
		last_driver[ent] = src
	end

	-- hook for other server scripts: AddEventHandler('blaze_lvc:server:stateChanged', function(src, vehicle, changes) end)
	if HOOKS_ON and next(applied) then
		TriggerEvent('blaze_lvc:server:stateChanged', src, ent, applied)
	end
end)

-- A driver who disconnects while holding the horn would leave it blaring
AddEventHandler('playerDropped', function()
	local src = source
	local ent = last_vehicle[src]
	if ent and DoesEntityExist(ent) then
		Entity(ent).state:set('blvc_air', 0, true)
		Debug('%s left the server: horn/manual on their last %s switched off.', PlayerLabel(src), VehLabel(ent))
	end
	if ent then
		last_driver[ent] = nil
	end
	last_vehicle[src] = nil
	rate[src] = nil
end)

-- Forget deleted vehicles
AddEventHandler('entityRemoved', function(ent)
	local src = last_driver[ent]
	if src then
		last_driver[ent] = nil
		if last_vehicle[src] == ent then
			last_vehicle[src] = nil
		end
	end
end)

---------------------------------------------------------------------
CreateThread(function()
	local version = GetResourceMetadata(GetCurrentResourceName(), 'version', 0) or '?'
	print(('^2[blaze_lvc]^7 Blaze LVC v%s started. Server debug is %s (type lvcserverdebug to switch it).'):format(version, server_debug and '^2on^7' or 'off'))
	for _, name in ipairs({ 'lvc', 'lux_vehcontrol', 'SSSirens' }) do
		local state = GetResourceState(name)
		if state == 'started' or state == 'starting' then
			print(('^1[blaze_lvc]^7 "%s" is also running. Blaze LVC replaces it: remove it from your server.cfg / move it to [disabled], then restart.'):format(name))
		end
	end
end)
