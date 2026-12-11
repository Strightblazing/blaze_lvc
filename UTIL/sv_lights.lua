--[[
---------------------------------------------------
BLAZE LVC - LIGHTS, SERVER SIDE (Config.Lights)
---------------------------------------------------
  * Reads the ulc.lua file of every running resource (vehicle packs often ship one) and shares the
    setups with every player (GlobalState.blvc_ulc). The files are only read as data.
  * Passes park pattern syncs on to the players nearby.
---------------------------------------------------
This program is free software: you can redistribute it and/or modify it under the terms of the
GNU General Public License as published by the Free Software Foundation, either version 3 of the
License, or (at your option) any later version.
---------------------------------------------------
]]
local cfg = Config.Lights or { }
if cfg.enabled == false then
	GlobalState.blvc_ulc = nil
	return
end

local THIS = GetCurrentResourceName()

--[[Keep only plain data (numbers, strings, booleans, tables).]]
local function Clean(value, depth)
	local t = type(value)
	if t == 'number' or t == 'string' or t == 'boolean' then
		return value
	end
	if t ~= 'table' or depth > 6 then
		return nil
	end
	local out = { }
	for k, v in pairs(value) do
		if type(k) == 'number' or type(k) == 'string' then
			local c = Clean(v, depth + 1)
			if c ~= nil then
				out[k] = c
			end
		end
	end
	return out
end

local function ReadUlc(resource, blocks)
	local code = LoadResourceFile(resource, 'ulc.lua')
	if code == nil or code == '' then
		return 0
	end
	-- an empty environment: the file can only build tables, not call anything
	local chunk, err = load(code, ('@%s/ulc.lua'):format(resource), 't', { })
	if chunk == nil then
		print(('^3[Blaze LVC]^7 %s/ulc.lua could not be read: %s'):format(resource, tostring(err)))
		return 0
	end
	local ok, result = pcall(function() return table.pack(chunk()) end)
	if not ok then
		print(('^3[Blaze LVC]^7 %s/ulc.lua could not be read: %s'):format(resource, tostring(result)))
		return 0
	end
	local count = 0
	local function Add(block)
		if type(block) == 'table' and type(block.names) == 'table' then
			blocks[#blocks + 1] = Clean(block, 0)
			count = count + 1
		end
	end
	-- one setup, several setups after return, or a list of setups
	for i = 1, result.n do
		local r = result[i]
		if type(r) == 'table' then
			if r.names ~= nil then
				Add(r)
			else
				for _, block in ipairs(r) do Add(block) end
			end
		end
	end
	return count
end

local function Scan()
	if cfg.readUlcFiles == false then
		GlobalState.blvc_ulc = nil
		return
	end
	local blocks, from = { }, 0
	for i = 0, GetNumResources() - 1 do
		local name = GetResourceByFindIndex(i)
		if name and name ~= THIS then
			local state = GetResourceState(name)
			if (state == 'started' or state == 'starting') and ReadUlc(name, blocks) > 0 then
				from = from + 1
			end
		end
	end
	GlobalState.blvc_ulc = blocks
	if #blocks > 0 then
		print(('^5[Blaze LVC]^7 Lights: %d vehicle setup(s) from ulc.lua files in %d resource(s).'):format(#blocks, from))
	end
end

local scan_pending = false
local function ScanSoon(delay)
	if scan_pending then return end
	scan_pending = true
	SetTimeout(delay, function()
		scan_pending = false
		Scan()
	end)
end

ScanSoon(3000)

-- a vehicle pack started or restarted later
AddEventHandler('onResourceStart', function(resource)
	if resource ~= THIS then
		ScanSoon(2000)
	end
end)

---------------------------------------------------------------------
-- PARK PATTERN SYNC
---------------------------------------------------------------------
local cooldown = ((cfg.park or { }).syncCooldown or 10) * 1000
local last_sync = { }

RegisterNetEvent('blaze_lvc:lights:parkSync', function(ids)
	local src = source
	if type(ids) ~= 'table' then
		return
	end
	local now = GetGameTimer()
	if now - (last_sync[src] or -cooldown) < cooldown then
		return
	end
	last_sync[src] = now
	local list = { }
	for i = 1, math.min(#ids, 16) do
		if type(ids[i]) == 'number' then
			list[#list + 1] = math.floor(ids[i])
		end
	end
	if #list < 2 then
		return
	end
	local ped = GetPlayerPed(src)
	if ped == 0 then
		return
	end
	local pos = GetEntityCoords(ped)
	for _, player in ipairs(GetPlayers()) do
		local other = GetPlayerPed(player)
		if other ~= 0 and #(GetEntityCoords(other) - pos) < 300.0 then
			TriggerClientEvent('blaze_lvc:lights:parkSync', player, list)
		end
	end
end)

AddEventHandler('playerDropped', function()
	last_sync[source] = nil
end)
