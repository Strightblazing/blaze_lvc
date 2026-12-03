--[[
---------------------------------------------------
BLAZE LVC - SYNC
---------------------------------------------------
Siren, powercall, air horn / manual, indicators, lights (and plugin) states live in the vehicle's
state bag ('blvc_<key>'), set by the server after it checks the sender is the driver.

  * The driver changes things locally first (no delay), then SYNC:Push sends only what changed.
  * Everyone else applies a change the moment it arrives (state bag change handler).
  * A light check loop also applies the current state to vehicles that come into range, so players
    who join late or drive up to a running siren hear and see the same thing.
  * Sounds stop when a vehicle leaves range or is deleted.
---------------------------------------------------
This program is free software: you can redistribute it and/or modify it under the terms of the
GNU General Public License as published by the Free Software Foundation, either version 3 of the
License, or (at your option) any later version.
---------------------------------------------------
]]
SYNC = { }

local PREFIX = 'blvc_'
local handlers = { }        -- key -> { get, apply, silence, default }
local pending = { }         -- key -> value sent and not yet confirmed by the state bag
local last_local = { }      -- key -> driver's value last frame (only look again when it changes)
local pending_veh = nil
local pending_reset = 0
local tracked = { }         -- vehicles this client is currently playing remote state for
local range = Config.Sync.distance
local range_sq = range * range
local mute_stock = Config.Sync.muteStock ~= false
local hooks = Config.Hooks or { }
local hooks_on = hooks.enabled ~= false
local legacy_event = hooks_on and hooks.legacyLvcEvent == true

--[[Tell other resources on this client: TriggerEvent('blaze_lvc:stateChanged', vehicle, key, value, is_mine)]]
local function Notify(vehicle, key, value, is_mine)
	if hooks_on then
		TriggerEvent('blaze_lvc:stateChanged', vehicle, key, value, is_mine)
	end
end

local function IsMyVehicle(ent)
	return GetPedInVehicleSeat(ent, -1) == PlayerPedId()
end

local function InRange(ent, my_pos)
	local pos = GetEntityCoords(ent)
	local d = my_pos - pos
	return (d.x * d.x + d.y * d.y + d.z * d.z) <= range_sq
end

--[[Vehicles near this player whose synced state is being played (other drivers' vehicles).]]
function SYNC:Tracked()
	return tracked
end

---------------------------------------------------------------------
-- DEBUG (Config.Debug or /lvcdebug): prints to the F8 console
---------------------------------------------------------------------
--[[Print only while debug mode is on.]]
function SYNC:Debug(fmt, ...)
	if debug_mode then
		print(('^5[Blaze LVC]^7 ' .. fmt):format(...))
	end
end

--[[ "AMBULANCE [plate 12ABC345] (driver: Name)" ]]
function SYNC:VehLabel(ent)
	if ent == nil or ent == 0 or not DoesEntityExist(ent) then
		return 'vehicle ?'
	end
	local label = ('%s [plate %s]'):format(GetDisplayNameFromVehicleModel(GetEntityModel(ent)), (GetVehicleNumberPlateText(ent) or '?'):gsub('^%s+', ''):gsub('%s+$', ''))
	local driver = GetPedInVehicleSeat(ent, -1)
	if driver ~= 0 and IsPedAPlayer(driver) then
		local player = NetworkGetPlayerIndexFromPed(driver)
		if player == PlayerId() then
			label = label .. ' (you)'
		else
			label = ('%s (driver: %s #%d)'):format(label, GetPlayerName(player), GetPlayerServerId(player))
		end
	end
	return label
end

local function StateSummary(ent)
	local state = Entity(ent).state
	local parts = { }
	for key in pairs(handlers) do
		local value = state[PREFIX .. key]
		if value ~= nil then
			parts[key] = value
		end
	end
	return next(parts) and BlazeLVC_DescribeAll(parts) or 'nothing set yet'
end

---------------------------------------------------------------------
--[[Register a synced value.
	get(veh)          -> the driver's current local value (nil = do not send)
	apply(veh, value) -> make a remote vehicle match value
	silence(veh)      -> (optional) stop sounds / effects when the vehicle leaves range
	default           -> value used when the state bag has none]]
function SYNC:Register(key, get, apply, silence, default)
	handlers[key] = { get = get, apply = apply, silence = silence, default = default }

	AddStateBagChangeHandler(PREFIX .. key, nil, function(bag_name, _, value)
		local ent = GetEntityFromStateBagName(bag_name)
		if ent == 0 or not DoesEntityExist(ent) or IsMyVehicle(ent) then
			return
		end
		if not InRange(ent, GetEntityCoords(PlayerPedId())) then
			return
		end
		if value == nil then
			value = default
		end
		tracked[ent] = true
		SYNC:Debug('Received %s -> %s', SYNC:VehLabel(ent), BlazeLVC_Describe(key, value))
		apply(ent, value)
		Notify(ent, key, value, false)
	end)
end

---------------------------------------------------------------------
--[[Driver side: send whatever differs from the vehicle's state bag. Called every frame while driving,
	costs a few table reads when nothing changed.]]
function SYNC:Push(veh)
	if veh == nil or veh == 0 or not NetworkGetEntityIsNetworked(veh) then
		return
	end

	local now = GetGameTimer()
	if veh ~= pending_veh or now > pending_reset then
		-- every 2 s (and on a new vehicle) compare against the state bag again, so anything the
		-- server did not take (e.g. sent a moment before it saw you in the seat) is sent again
		pending = { }
		last_local = { }
		pending_veh = veh
		pending_reset = now + 2000
	end

	local changes
	for key, h in pairs(handlers) do
		local value = h.get(veh)
		if value ~= nil and value ~= last_local[key] then
			last_local[key] = value
			-- what everyone else has (or is about to have)
			local expected = pending[key]
			if expected == nil then
				expected = Entity(veh).state[PREFIX .. key]
				if expected == nil then
					expected = h.default
				end
			end
			if value ~= expected then
				changes = changes or { }
				changes[key] = value
				pending[key] = value
			end
		end
	end

	if changes then
		SYNC:Debug('Sent %s -> %s', SYNC:VehLabel(veh), BlazeLVC_DescribeAll(changes))
		TriggerServerEvent('blaze_lvc:sync', VehToNet(veh), changes)
		for key, value in pairs(changes) do
			Notify(veh, key, value, true)
		end
		if legacy_event and (changes.siren ~= nil or changes.pwr ~= nil) then
			-- the classic Luxart event some scripts listen for
			TriggerEvent('lvc:UpdateThirdParty', {
				state_lxsiren = state_lxsiren[veh] or 0,
				state_pwrcall = state_pwrcall[veh] or 0,
				state_airmanu = state_airmanu[veh] or 0,
				veh = veh,
			})
		end
	end
end

---------------------------------------------------------------------
--[[Make one remote vehicle match its state bag.]]
local function ApplyAll(ent, is_emergency)
	local state = Entity(ent).state
	-- mute GTA's own siren on player vehicles (driven now, or set up by Blaze LVC before);
	-- AI emergency vehicles keep their stock siren
	if mute_stock and is_emergency then
		local driver = GetPedInVehicleSeat(ent, -1)
		if (driver ~= 0 and IsPedAPlayer(driver)) or state[PREFIX .. 'lights'] ~= nil then
			TogMuteDfltSrnForVeh(ent, true)
		end
	end
	for key, h in pairs(handlers) do
		local value = state[PREFIX .. key]
		if value == nil then
			value = h.default
		end
		h.apply(ent, value)
	end
end

local function SilenceAll(ent)
	for _, h in pairs(handlers) do
		if h.silence then
			h.silence(ent)
		end
	end
end

--[[Range / late-join loop]]
CreateThread(function()
	local interval = Config.Sync.interval
	while true do
		Wait(interval)
		local my_ped = PlayerPedId()
		local my_pos = GetEntityCoords(my_ped)
		local seen = { }

		-- cheapest checks first: distance, then networked, then who drives it
		for _, ent in ipairs(GetGamePool('CVehicle')) do
			if InRange(ent, my_pos) and NetworkGetEntityIsNetworked(ent) and GetPedInVehicleSeat(ent, -1) ~= my_ped then
				local is_emergency = GetVehicleClass(ent) == 18
				if is_emergency or tracked[ent] or Entity(ent).state[PREFIX .. 'ind'] ~= nil then
					if not tracked[ent] and debug_mode then
						SYNC:Debug('In range: %s -> %s', SYNC:VehLabel(ent), StateSummary(ent))
					end
					ApplyAll(ent, is_emergency)
					tracked[ent] = true
					seen[ent] = true
				end
			end
		end

		for ent in pairs(tracked) do
			if not seen[ent] then
				-- left range, deleted, or now driven by this player
				if not DoesEntityExist(ent) or GetPedInVehicleSeat(ent, -1) ~= my_ped then
					if debug_mode then
						SYNC:Debug('Out of range / gone: %s, its sounds stopped', DoesEntityExist(ent) and SYNC:VehLabel(ent) or ('vehicle ' .. ent))
					end
					SilenceAll(ent)
				end
				tracked[ent] = nil
			end
		end

		-- GTA's own distant siren ambience, off while Blaze LVC handles sirens
		DistantCopCarSirens(false)
	end
end)

---------------------------------------------------------------------
-- CORE SYNCED VALUES
---------------------------------------------------------------------
local function is_emerg(v) return GetVehicleClass(v) == 18 end

-- Main siren tone (0 = off)
SYNC:Register('siren',
	function(v) if is_emerg(v) then return state_lxsiren[v] or 0 end end,
	function(v, value) SetLxSirenStateForVeh(v, value) end,
	function(v) SetLxSirenStateForVeh(v, 0) end,
	0)

-- Second siren / powercall tone (0 = off)
SYNC:Register('pwr',
	function(v) if is_emerg(v) then return state_pwrcall[v] or 0 end end,
	function(v, value) SetPowercallStateForVeh(v, value) end,
	function(v) SetPowercallStateForVeh(v, 0) end,
	0)

-- Air horn / manual tone while held (0 = off)
SYNC:Register('air',
	function(v) if is_emerg(v) then return state_airmanu[v] or 0 end end,
	function(v, value) SetAirManuStateForVeh(v, value) end,
	function(v) SetAirManuStateForVeh(v, 0) end,
	0)

-- Emergency lights. Only the machine that owns the vehicle can switch them, so whoever owns it makes
-- them match the driver (fixes lights that differ after the vehicle changed owner).
local LIGHTS_STAY_ON = (Config.Defaults or { }).lightsStayOn ~= false

--- Lets the lights stay on with nobody in the driver's seat (GTA switches them off otherwise)
function SYNC:KeepLightsOn(v)
	if LIGHTS_STAY_ON and SetSirenWithNoDriver and v and v ~= 0 and DoesEntityExist(v) and NetworkHasControlOfEntity(v) then
		SetSirenWithNoDriver(v, true)
	end
end

SYNC:Register('lights',
	function(v) if is_emerg(v) then return IsVehicleSirenOn(v) end end,
	function(v, value)
		if value ~= nil and NetworkHasControlOfEntity(v) then
			if value then SYNC:KeepLightsOn(v) end
			if IsVehicleSirenOn(v) ~= value then
				SetVehicleSiren(v, value)
			end
		end
	end,
	nil,
	nil)

-- Indicators / hazards (any land vehicle): 0 off, 1 left, 2 right, 3 hazards
local applied_ind = { }
SYNC:Register('ind',
	function(v) return state_indic[v] end,
	function(v, value)
		value = value or 0
		if applied_ind[v] ~= value then
			applied_ind[v] = value
			TogIndicStateForVeh(v, value)
		end
	end,
	function(v) applied_ind[v] = nil end,
	0)

---------------------------------------------------------------------
-- EXPORTS for other resources (see README.md)
---------------------------------------------------------------------
--[[exports.blaze_lvc:GetVehicleState(vehicle)
	-> { siren = tone id, pwr = tone id, air = tone id, lights = bool, ind = 0-3, tkd = bool, stage = 0-n,
	     sirenName = 'TMD-WAIL' | nil, code3 = bool }]]
local function GetVehicleState(vehicle)
	if vehicle == nil or vehicle == 0 or not DoesEntityExist(vehicle) then
		return nil
	end
	local result = { }
	if GetPedInVehicleSeat(vehicle, -1) == PlayerPedId() then
		-- your own vehicle: the local values are the newest
		for key, h in pairs(handlers) do
			local value = h.get(vehicle)
			if value == nil then value = h.default end
			result[key] = value
		end
	else
		local state = Entity(vehicle).state
		for key, h in pairs(handlers) do
			local value = state[PREFIX .. key]
			if value == nil then value = h.default end
			result[key] = value
		end
	end
	if result.lights == nil then
		result.lights = IsVehicleSirenOn(vehicle)
	end
	result.sirenName = (result.siren or 0) > 0 and SIRENS[result.siren] and SIRENS[result.siren].Name or nil
	result.code3 = result.lights == true and ((result.siren or 0) > 0 or (result.pwr or 0) > 0)
	return result
end

exports('GetVehicleState', GetVehicleState)

--[[exports.blaze_lvc:IsCode3(vehicle) -> true while lights and a siren are on]]
exports('IsCode3', function(vehicle)
	local s = GetVehicleState(vehicle)
	return s ~= nil and s.code3 == true
end)

--[[exports.blaze_lvc:GetToneName(id) -> 'TMD-WAIL']]
exports('GetToneName', function(id)
	return SIRENS[id] and SIRENS[id].Name or nil
end)
