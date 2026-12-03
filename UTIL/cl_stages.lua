--[[
---------------------------------------------------
BLAZE LVC - LIGHT STAGES (Config.LightStages)
---------------------------------------------------
A key cycles stage 1 -> 2 -> ... -> off using the vehicle's extras (GTA syncs extras to everyone).
The current stage is also synced ('blvc_stage') so other scripts and players can read it.
---------------------------------------------------
]]
local cfg = Config.LightStages or { }
if cfg.enabled ~= true then
	return
end

local VEHICLES = cfg.vehicles or { }
local stage_of = { }	-- vehicle -> stage number (0 = off)

local function Stages(vehicle)
	local list = UTIL:GetProfileFromTable('LIGHT STAGES', VEHICLES, vehicle, true)
	return type(list) == 'table' and list or { }
end

local function SetStage(vehicle, stages, n)
	-- every extra any stage switches on goes off first, then this stage's extras are set
	for _, stage in ipairs(stages) do
		for _, id in ipairs(stage.on or { }) do
			UTIL:TogVehicleExtras(vehicle, id, false)
		end
	end
	local stage = stages[n]
	if stage then
		for _, id in ipairs(stage.off or { }) do
			UTIL:TogVehicleExtras(vehicle, id, false)
		end
		for _, id in ipairs(stage.on or { }) do
			UTIL:TogVehicleExtras(vehicle, id, true)
		end
		SetVehicleSiren(vehicle, stage.lights == true)
	else
		SetVehicleSiren(vehicle, false)
	end
	stage_of[vehicle] = n
end

RegisterCommand('blvc_stage', function()
	if not player_is_emerg_driver or veh == nil or key_lock or IsMenuOpen() then
		return
	end
	local stages = Stages(veh)
	if #stages == 0 then
		HUD:ShowNotification('~b~Blaze LVC~s~: this vehicle has no light stages.', true)
		return
	end
	local n = ((stage_of[veh] or 0) + 1) % (#stages + 1)
	SetStage(veh, stages, n)
	AUDIO:Play(n == 0 and 'Downgrade' or 'Upgrade', n == 0 and AUDIO.downgrade_volume or AUDIO.upgrade_volume)
	HUD:ShowNotification(('~b~Blaze LVC~s~: %s'):format(n == 0 and 'lights off' or (stages[n].label or ('stage ' .. n))), true)
	SYNC:Debug('%s light stage -> %s', SYNC:VehLabel(veh), n == 0 and 'off' or (stages[n].label or n))
end)
RegisterKeyMapping('blvc_stage', 'Blaze LVC: cycle light stage', 'keyboard', cfg.key or '')

-- SYNC is defined in a file loaded after this one: register on the first tick
CreateThread(function()
	SYNC:Register('stage',
		function(v) return stage_of[v] end,
		function(v, value) stage_of[v] = value end,
		function(v) stage_of[v] = nil end,
		0)
end)
