--[[
---------------------------------------------------
BLAZE LVC - LIGHTS (Config.Lights)
---------------------------------------------------
Light buttons, stages and automatic extras for vehicles whose lights are built on extras
(sirens parented to extras). Written for Blaze LVC; reads the same per-vehicle format as
ulc.lua files, so vehicle packs that ship one work as they are.

How it works: every extra a vehicle's setup mentions is "managed".
  * Buttons (numpad 1-9) and stages set each extra's normal state.
  * On top of that, while they apply, steady burn > park > brake > reverse > indicators > doors > horn
    switch extras on or off (later in that list wins). When they stop applying, the extras go back to
    the normal state.
  * GTA syncs extras to everyone, so nothing else has to be sent. The current stage is also synced
    ('blvc_stage') for other scripts.
Only vehicles with a setup are touched.
---------------------------------------------------
This program is free software: you can redistribute it and/or modify it under the terms of the
GNU General Public License as published by the Free Software Foundation, either version 3 of the
License, or (at your option) any later version.
---------------------------------------------------
]]
local cfg = Config.Lights or { }
if cfg.enabled == false then
	return
end

local UNIT = cfg.speedUnit == 'kmh' and 3.6 or 2.236936	-- m/s -> km/h or mph
local PARK = cfg.park or { }
local REVERSE = cfg.reverse or { }
local HORN = cfg.horn or { }
local STEADY = cfg.steadyBurn or { }
local KEYS = cfg.keys or { }
local SHOW_HUD = cfg.hud ~= false
local STAGES_LIGHTS = cfg.stagesControlLights ~= false
local TWO32 = 4294967296

---------------------------------------------------------------------
-- SETUPS: Config.Lights.vehicles (by spawn name) wins over ulc.lua files (read by the server)
---------------------------------------------------------------------
local own_setups, ulc_setups = { }, { }

local function HashOf(name)
	return GetHashKey(name) % TWO32
end

local function IndexOwn()
	own_setups = { }
	for name, setup in pairs(cfg.vehicles or { }) do
		if type(setup) == 'table' then
			local names = type(setup.names) == 'table' and setup.names or { name }
			for _, n in ipairs(names) do
				if type(n) == 'string' and n ~= '' then
					own_setups[HashOf(n)] = setup
				end
			end
		end
	end
end

local function IndexUlc(blocks)
	ulc_setups = { }
	for _, setup in ipairs(type(blocks) == 'table' and blocks or { }) do
		for _, n in ipairs(type(setup.names) == 'table' and setup.names or { }) do
			if type(n) == 'string' and n ~= '' and ulc_setups[HashOf(n)] == nil then
				ulc_setups[HashOf(n)] = setup
			end
		end
	end
end

IndexOwn()
IndexUlc(GlobalState.blvc_ulc)

local function SetupFor(vehicle)
	local model = GetEntityModel(vehicle) % TWO32
	return own_setups[model] or ulc_setups[model]
end

---------------------------------------------------------------------
-- STATE of the vehicle you drive (or just got out of)
---------------------------------------------------------------------
local cur = nil         -- vehicle
local setup = nil       -- its setup
local driving = false   -- you are in the driver seat
local base = { }        -- extra -> normal state (buttons / stages); only extras that exist
local repair = { }      -- extra -> repair the vehicle when it is switched (button option)
local buttons = { }     -- key (1-9) -> button
local primary = { }     -- extra -> true when it is a button's own extra
local lights_were = false
local stopped_since = nil
local parked = false
local park_synced = false
local rev_until, rev_expire, reversing = 0, 0, false
local horn_down, horn_up, horn_on = nil, nil, false
local hud_sent = nil
local stage_now = 0

local function List(value)
	return type(value) == 'table' and value or { }
end

local function ExtraOn(vehicle, id)
	local on = IsVehicleExtraTurnedOn(vehicle, id)
	return on == true or on == 1
end

local function SetExtra(vehicle, id, on, fix)
	-- switching an extra repairs the vehicle unless auto repair is off
	SetVehicleAutoRepairDisabled(vehicle, not fix)
	SetVehicleExtra(vehicle, id, not on)
	SetVehicleAutoRepairDisabled(vehicle, false)
end

local function StageKeys()
	local st = setup and setup.stages
	if type(st) ~= 'table' or st.useStages ~= true then
		return { }
	end
	return List(st.stageKeys or st.stagesKeys)
end

--[[Extras that some feature switches on and no button controls start off (not left on from last time).]]
local function Collect(vehicle)
	base, repair, buttons, primary = { }, { }, { }, { }
	local in_button, auto_on, all = { }, { }, { }
	local function Note(list, set)
		for _, id in ipairs(List(list)) do
			if type(id) == 'number' then
				all[id] = true
				if set then set[id] = true end
			end
		end
	end

	for _, b in ipairs(List(setup.buttons)) do
		if type(b) == 'table' and type(b.key) == 'number' and type(b.extra) == 'number' then
			buttons[b.key] = b
			primary[b.extra] = true
			Note({ b.extra }, in_button)
			Note(b.linkedExtras, in_button)
			Note(b.oppositeExtras, in_button)
			Note(b.offExtras)	-- held off only while the button is on
			if b.repair == true then
				repair[b.extra] = true
				for _, id in ipairs(List(b.linkedExtras)) do repair[id] = true end
			end
		end
	end
	local sb, pk, br, rv, hn = setup.steadyBurnConfig, setup.parkConfig, setup.brakeConfig, setup.reverseConfig, setup.hornConfig
	if type(sb) == 'table' then Note(sb.sbExtras, auto_on) end
	if type(pk) == 'table' then Note(pk.pExtras, auto_on); Note(pk.dExtras) end
	if type(br) == 'table' then Note(br.brakeExtras, auto_on); Note(br.disableExtras) end
	if type(rv) == 'table' then Note(rv.reverseExtras, auto_on); Note(rv.disableExtras) end
	if type(hn) == 'table' then Note(hn.hornExtras, auto_on); Note(hn.disableExtras) end
	for _, part in ipairs({ 'signalConfig', 'doorConfig' }) do
		for _, side in pairs(List(setup[part])) do
			if type(side) == 'table' then
				Note(side.enable, auto_on)
				Note(side.disable)
			end
		end
	end

	for id in pairs(all) do
		if DoesExtraExist(vehicle, id) then
			base[id] = ExtraOn(vehicle, id)
			if auto_on[id] and not in_button[id] then
				base[id] = false
			end
		end
	end
end

---------------------------------------------------------------------
-- BUTTONS
---------------------------------------------------------------------
local function Usable(b)
	if b == nil or base[b.extra] == nil then
		return false
	end
	for _, id in ipairs(List(b.requiredExtras)) do
		if not ExtraOn(cur, id) then
			return false
		end
	end
	return true
end

local function SetBase(list, on)
	for _, id in ipairs(List(list)) do
		if base[id] ~= nil then
			base[id] = on
		end
	end
end

local function SetButton(b, on)
	base[b.extra] = on
	SetBase(b.linkedExtras, on)
	SetBase(b.oppositeExtras, not on)
	if on then
		-- another button's extra in offExtras: that button goes off. Other offExtras are only held off
		-- while this button is on (see Tick), so they come back when it goes off.
		for _, id in ipairs(List(b.offExtras)) do
			if primary[id] and base[id] ~= nil then
				base[id] = false
			end
		end
	end
end

--[[What the cycle / up / down keys step through: every button the vehicle shows, in key order
	(Config.Lights.cycleAllButtons, default), or only the setup's stages.stageKeys.]]
local function CycleKeys()
	if cfg.cycleAllButtons == false then
		return StageKeys()
	end
	local keys = { }
	for key = 1, 9 do
		if buttons[key] and Usable(buttons[key]) then
			keys[#keys + 1] = key
		end
	end
	return keys
end

local function CurrentStage()
	local keys = CycleKeys()
	for i = #keys, 1, -1 do
		local b = buttons[keys[i]]
		if b and base[b.extra] then
			return i
		end
	end
	return 0
end

--[[The key a player has bound to a command (GTA settings > Key Bindings > FiveM), e.g. 'X' or 'NUM 3'.
	GTA gives text for most keys ('t_X'); a few (mouse buttons, some special keys) only as an icon code,
	those show as the default key.]]
local key_labels, key_labels_at = { }, 0

--[[The key bound to a command right now, e.g. "X" or "NUM 3" (default when GTA only has an icon for it).]]
local function CommandKey(command, default)
	local now = GetGameTimer()
	if now - key_labels_at > 1000 then	-- look again every second, so a rebind shows up right away
		key_labels, key_labels_at = { }, now
	end
	local label = key_labels[command]
	if label == nil then
		local hash = (GetHashKey(command) | 0x80000000) & 0xFFFFFFFF
		local raw = GetControlInstructionalButton(0, hash, true) or ""
		label = raw:match("^t_(.+)$")
		if label == nil or label == "" then
			label = default or ""
		end
		label = label:upper():gsub("^NUMPAD%s*", "NUM "):gsub("^NUM%s*(%d)$", "NUM %1")
		key_labels[command] = label
	end
	return label
end

local function KeyLabel(key)
	return CommandKey("blvc_light_" .. key, KEYS.buttons ~= false and ("NUM " .. key) or "")
end

local function HudUpdate()
	local data = false
	if SHOW_HUD and driving and setup and next(buttons) and HUD:GetHudState() and not IsPauseMenuActive() then
		data = { }
		for key = 1, 9 do
			local b = buttons[key]
			if b and Usable(b) then
				data[#data + 1] = { key = key, keyLabel = KeyLabel(key), label = tostring(b.label or ('EXTRA ' .. b.extra)), color = tostring(b.color or 'green'), on = base[b.extra] == true }
			end
		end
		if #data == 0 then data = false end
	end
	local sig = json.encode(data)
	if sig ~= hud_sent then
		hud_sent = sig
		SendNUIMessage({ _type = 'lights:set', buttons = data })
	end
end

---------------------------------------------------------------------
-- AUTOMATIC EXTRAS
---------------------------------------------------------------------
local function IsNight()
	local h = GetClockHours()
	local from, to = STEADY.nightStart or 18, STEADY.nightEnd or 6
	if from > to then
		return h >= from or h < to
	end
	return h >= from and h < to
end

local function DoorOpen(vehicle, doors)
	for _, d in ipairs(doors) do
		if GetVehicleDoorAngleRatio(vehicle, d) > 0.05 then
			return true
		end
	end
	return false
end

local function ParkSync(vehicle)
	local pk = setup.parkConfig
	if type(pk) ~= 'table' or pk.useSync ~= true then
		return
	end
	local models = { [GetEntityModel(vehicle) % TWO32] = true }
	for _, n in ipairs(List(pk.syncWith)) do
		if type(n) == 'string' then models[HashOf(n)] = true end
	end
	local pos = GetEntityCoords(vehicle)
	local dist = PARK.syncDistance or 32.0
	local ids = { }
	for _, v in ipairs(GetGamePool('CVehicle')) do
		if #ids < 16 and models[GetEntityModel(v) % TWO32] and LightsOn(v) and NetworkGetEntityIsNetworked(v)
			and #(GetEntityCoords(v) - pos) <= dist then
			ids[#ids + 1] = NetworkGetNetworkIdFromEntity(v)
		end
	end
	if #ids > 1 then
		TriggerServerEvent('blaze_lvc:lights:parkSync', ids)
	end
end

--[[Work out what every managed extra should be now and switch the ones that differ.]]
local function Tick(vehicle)
	local now = GetGameTimer()
	local lights = LightsOn(vehicle)
	local speed = GetEntitySpeed(vehicle) * UNIT
	local fwd = GetEntitySpeedVector(vehicle, true).y

	-- default stages when the emergency lights come on
	if lights and not lights_were and type(setup.defaultStages) == 'table' and setup.defaultStages.useDefaults == true then
		for _, key in ipairs(List(setup.defaultStages.enableKeys)) do
			if buttons[key] and Usable(buttons[key]) then SetButton(buttons[key], true) end
		end
		for _, key in ipairs(List(setup.defaultStages.disableKeys)) do
			if buttons[key] then SetButton(buttons[key], false) end
		end
	end
	lights_were = lights

	local want = { }
	for id, on in pairs(base) do
		want[id] = on
	end
	local function Force(list, on)
		for _, id in ipairs(List(list)) do
			if want[id] ~= nil then want[id] = on end
		end
	end

	-- steady burn (cruise lights)
	local sb = setup.steadyBurnConfig
	if type(sb) == 'table' and (sb.forceOn == true or (sb.useTime == true and IsNight()))
		and not (sb.disableWithLights == true and lights and sb.forceOn ~= true) then
		Force(sb.sbExtras, true)
	end

	-- park pattern: emergency lights on and stopped for a moment (or nobody driving)
	local pk = setup.parkConfig
	if type(pk) == 'table' and pk.usePark == true and lights and speed <= (PARK.speed or 1.0) then
		stopped_since = stopped_since or now
		if not driving or now - stopped_since >= (PARK.delay or 0.5) * 1000 then
			parked = true
		end
	else
		stopped_since, parked, park_synced = nil, false, false
	end
	if parked then
		Force(pk.dExtras, false)
		Force(pk.pExtras, true)
		if not driving and not park_synced then
			park_synced = true
			ParkSync(vehicle)
		end
	elseif type(pk) == 'table' and pk.usePark == true and lights then
		-- moving with the lights on: the driving pattern
		Force(pk.pExtras, false)
		Force(pk.dExtras, true)
	end

	-- a button that is on holds its offExtras off (e.g. a pattern button over the driving / park pattern)
	for _, b in pairs(buttons) do
		if base[b.extra] then
			for _, id in ipairs(List(b.offExtras)) do
				if not primary[id] then Force({ id }, false) end
			end
		end
	end

	-- brake: while braking, and while stopped below the brake speed (like real brake lights)
	local br = setup.brakeConfig
	if driving and type(br) == 'table' and br.useBrakes == true
		and ((IsControlPressed(0, 72) and fwd > 0.5) or speed < (br.speedThreshold or 3)) then
		Force(br.disableExtras, false)
		Force(br.brakeExtras, true)
	end

	-- reverse: while backing up, then a few seconds after stopping; driving forward ends it at once
	local rv = setup.reverseConfig
	if type(rv) == 'table' and rv.useReverse == true then
		if driving and GetVehicleCurrentGear(vehicle) == 0 and fwd < -0.3 then
			if not reversing then
				local lo, hi = REVERSE.minSeconds or 3, REVERSE.maxSeconds or 8
				rev_expire = (REVERSE.random == false or hi <= lo) and lo or math.random(math.floor(lo * 10), math.floor(hi * 10)) / 10
				reversing = true
			end
			rev_until = now + rev_expire * 1000
		else
			reversing = false
			if fwd > 0.5 then rev_until = 0 end
		end
		if now < rev_until then
			Force(rv.disableExtras, false)
			Force(rv.reverseExtras, true)
		end
	end

	-- indicators
	local sg = setup.signalConfig
	if type(sg) == 'table' and sg.useSignals == true then
		local ind = GetVehicleIndicatorLights(vehicle)
		local side = (ind == 3 and sg.hazard) or (ind == 1 and sg.left) or (ind == 2 and sg.right)
		if type(side) == 'table' then
			Force(side.disable, false)
			Force(side.enable, true)
		end
	end

	-- doors (driver side, passenger side, trunk)
	local dc = setup.doorConfig
	if type(dc) == 'table' and dc.useDoors == true then
		for _, part in ipairs({ { dc.driverSide or dc.driveSide, { 0, 2 } }, { dc.passSide, { 1, 3 } }, { dc.trunk, { 5 } } }) do
			if type(part[1]) == 'table' and DoorOpen(vehicle, part[2]) then
				Force(part[1].disable, false)
				Force(part[1].enable, true)
			end
		end
	end

	-- horn (air horn or normal horn), with optional press / release delays
	local hn = setup.hornConfig
	if type(hn) == 'table' and hn.useHorn == true then
		local pressed = driving and (actv_horn == true or IsControlPressed(0, 86) or IsDisabledControlPressed(0, 86))
		if pressed then
			horn_down = horn_down or now
			horn_up = nil
			if now - horn_down >= (hn.hornPressDelay or HORN.pressDelay or 0) then horn_on = true end
		else
			horn_down = nil
			if horn_on then
				horn_up = horn_up or now
				if now - horn_up >= (hn.hornReleaseDelay or HORN.releaseDelay or 0) then horn_on, horn_up = false, nil end
			end
		end
		if horn_on then
			Force(hn.disableExtras, false)
			Force(hn.hornExtras, true)
		end
	end

	if NetworkHasControlOfEntity(vehicle) or not NetworkGetEntityIsNetworked(vehicle) then
		for id, on in pairs(want) do
			if ExtraOn(vehicle, id) ~= on then
				SetExtra(vehicle, id, on, repair[id] == true)
			end
		end
	end
	stage_now = CurrentStage()
end

---------------------------------------------------------------------
-- MAIN LOOP
---------------------------------------------------------------------
local function Leave()
	cur, setup, driving = nil, nil, false
	base, repair, buttons, primary = { }, { }, { }, { }
	stopped_since, parked, park_synced = nil, false, false
	rev_until, reversing, horn_down, horn_up, horn_on = 0, false, nil, nil, false
	stage_now = 0
	HudUpdate()
end

local function Enter(vehicle)
	Leave()
	setup = SetupFor(vehicle)
	if setup == nil then
		cur = vehicle	-- remember it has none, so it is not looked up every tick
		return
	end
	cur = vehicle
	Collect(vehicle)
	lights_were = LightsOn(vehicle)
	SYNC:Debug('%s light setup found (%d extras)', SYNC:VehLabel(vehicle), (function() local n = 0 for _ in pairs(base) do n = n + 1 end return n end)())
end

CreateThread(function()
	while true do
		local wait = 500
		local ped = PlayerPedId()
		local vehicle = GetVehiclePedIsIn(ped, false)
		if vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped then
			if vehicle ~= cur then
				Enter(vehicle)
			end
			driving = true
			if setup then
				Tick(vehicle)
				wait = 50
			end
		elseif cur and setup and DoesEntityExist(cur) and GetPedInVehicleSeat(cur, -1) == 0
			and #(GetEntityCoords(ped) - GetEntityCoords(cur)) < 50.0 then
			-- just got out: park pattern and door extras keep working nearby
			driving = false
			Tick(cur)
			wait = 200
		elseif cur then
			Leave()
		end
		HudUpdate()
		Wait(wait)
	end
end)

---------------------------------------------------------------------
-- KEYS: numpad 1-9 = buttons, numpad 0 / + / - = stages
---------------------------------------------------------------------
local function CanUse()
	return driving and setup ~= nil and cur ~= nil and not key_lock and not (IsMenuOpen and IsMenuOpen())
end

local function Feedback(on)
	AUDIO:Play(on and 'Upgrade' or 'Downgrade', on and AUDIO.upgrade_volume or AUDIO.downgrade_volume)
end

for key = 1, 9 do
	RegisterCommand('blvc_light_' .. key, function()
		if not CanUse() then return end
		local b = buttons[key]
		if not Usable(b) then return end
		local on = not base[b.extra]
		SetButton(b, on)
		Feedback(on)
		Tick(cur)
		HudUpdate()
	end)
	RegisterKeyMapping('blvc_light_' .. key, ('Blaze LVC ULC: light button %d'):format(key), 'keyboard', (KEYS.buttons ~= false) and ('NUMPAD' .. key) or '')
end

local function SetStage(n)
	local keys = CycleKeys()
	if #keys == 0 then
		HUD:ShowNotification('~b~Blaze LVC~s~: this vehicle has no light stages.', true)
		return
	end
	n = math.max(0, math.min(n, #keys))
	for i, key in ipairs(keys) do
		if buttons[key] and i ~= n then SetButton(buttons[key], false) end
	end
	if n > 0 and buttons[keys[n]] then
		SetButton(buttons[keys[n]], true)
	end
	if STAGES_LIGHTS then
		if n > 0 and not LightsOn(cur) then
			SetVehicleSiren(cur, true)
			lights_were = true	-- the stage decides, not the default stages
		elseif n == 0 and LightsOn(cur) then
			SetVehicleSiren(cur, false)
		end
	end
	Feedback(n > 0)
	Tick(cur)
	HudUpdate()
	local b = n > 0 and buttons[keys[n]]
	SYNC:Debug('%s light stage -> %s', SYNC:VehLabel(cur), b and (b.label or n) or 'off')
end

RegisterCommand('blvc_stage', function()
	if not CanUse() then return end
	local keys = CycleKeys()
	SetStage((CurrentStage() + 1) % (#keys + 1))
end)
RegisterCommand('blvc_stage_up', function()
	if CanUse() then SetStage(CurrentStage() + 1) end
end)
RegisterCommand('blvc_stage_down', function()
	if CanUse() then SetStage(CurrentStage() - 1) end
end)
RegisterKeyMapping('blvc_stage', 'Blaze LVC ULC: cycle light buttons', 'keyboard', KEYS.cycle or 'NUMPAD0')
RegisterKeyMapping('blvc_stage_up', 'Blaze LVC ULC: next light button', 'keyboard', KEYS.up or 'ADD')
RegisterKeyMapping('blvc_stage_down', 'Blaze LVC ULC: previous light button', 'keyboard', KEYS.down or 'SUBTRACT')

---------------------------------------------------------------------
-- PARK PATTERN SYNC: restart the flash pattern of parked vehicles together
---------------------------------------------------------------------
RegisterNetEvent('blaze_lvc:lights:parkSync', function(ids)
	local list = { }
	for _, id in ipairs(List(ids)) do
		local v = NetworkDoesNetworkIdExist(id) and NetToVeh(id) or 0
		-- only vehicles nobody drives (a driver's own lights / siren are left alone)
		if v ~= 0 and DoesEntityExist(v) and LightsOn(v) and GetPedInVehicleSeat(v, -1) == 0 then
			list[#list + 1] = v
		end
	end
	for _, v in ipairs(list) do SetVehicleSiren(v, false) end
	Wait(0)
	for _, v in ipairs(list) do SetVehicleSiren(v, true) end
end)

---------------------------------------------------------------------
-- ulc.lua setups from the server, and the synced stage
---------------------------------------------------------------------
AddStateBagChangeHandler('blvc_ulc', 'global', function(_, _, value)
	IndexUlc(value)
	Leave()	-- look the vehicle up again
end)

-- SYNC is defined in a file loaded after this one: register on the first tick
CreateThread(function()
	SYNC:Register('stage',
		function(v) if v == cur then return stage_now end end,
		function() end,	-- extras sync by themselves
		nil,
		0)
end)

--[[exports.blaze_lvc:GetLightSetup(vehicle) -> the setup Blaze LVC uses for that vehicle (or nil)]]
exports('GetLightSetup', function(vehicle)
	return vehicle and DoesEntityExist(vehicle) and SetupFor(vehicle) or nil
end)

---------------------------------------------------------------------
-- LIGHT BAR POSITION AND SIZE (HUD move mode: drag it, mouse wheel resizes it), saved per player
---------------------------------------------------------------------
local LIGHT_HUD_KVP = 'blaze_lvc_light_hud'

RegisterNUICallback('lights:saveHud', function(data, cb)
	if type(data) == 'table' then
		SetResourceKvp(LIGHT_HUD_KVP, json.encode({
			moved = data.moved == true,
			left = tonumber(data.left) or 0,
			top = tonumber(data.top) or 0,
			scale = tonumber(data.scale) or 1,
		}))
	end
	cb('ok')
end)

CreateThread(function()
	Wait(1000)	-- the HUD page has loaded
	local saved = GetResourceKvpString(LIGHT_HUD_KVP)
	local ok, hud = pcall(json.decode, saved or '')
	if ok and type(hud) == 'table' then
		SendNUIMessage({ _type = 'lights:setHud', hud = hud })
	end
end)

---------------------------------------------------------------------
-- MENU: Blaze LVC menu > ULC keybinds (shows every light key and what it does; keys are changed in
-- GTA Settings > Key Bindings > FiveM, where they are named "Blaze LVC ULC: ...")
---------------------------------------------------------------------
local HOW_TO = 'Change it in GTA Settings > Key Bindings > FiveM > "%s".'

local function KeyRow(m, label, desc_name, key_text, back_fn)
	LVCMenu.Button(m, label, HOW_TO:format(desc_name), function()
		LVCMenu.Notify('ULC keybinds', HOW_TO:format(desc_name), 6000)
		OpenLightKeysMenu(back_fn)
	end, { right = key_text ~= '' and key_text or 'not set', icon = 'keyboard' })
end

function OpenLightKeysMenu(back_fn)
	local m = LVCMenu.New()
	KeyRow(m, 'Cycle light buttons', 'Blaze LVC ULC: cycle light buttons', CommandKey('blvc_stage', KEYS.cycle and KEYS.cycle:gsub('^NUMPAD', 'NUM ') or 'NUM 0'), back_fn)
	KeyRow(m, 'Next light button', 'Blaze LVC ULC: next light button', CommandKey('blvc_stage_up', KEYS.up or 'ADD'), back_fn)
	KeyRow(m, 'Previous light button', 'Blaze LVC ULC: previous light button', CommandKey('blvc_stage_down', KEYS.down or 'SUBTRACT'), back_fn)
	for key = 1, 9 do
		-- with the vehicle's button name when you sit in a vehicle that has one
		local b = setup and buttons[key]
		local label = ('Light button %d%s'):format(key, b and (' - ' .. tostring(b.label or ('extra ' .. b.extra))) or '')
		KeyRow(m, label, ('Blaze LVC ULC: light button %d'):format(key), KeyLabel(key), back_fn)
	end
	LVCMenu.Show('blvc_light_keys', LVCMenu.Title('ULC keybinds'), m, back_fn)
end
