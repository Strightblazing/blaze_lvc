--[[
---------------------------------------------------
BLAZE LVC - NPC TRAFFIC PULLS OVER
---------------------------------------------------
NPC drivers ahead of a vehicle running its siren steer to the right, stop, wait, then drive on.
NPCs crossing in front stop and wait. Each player's game handles the NPC cars it controls, so this
works for every emergency vehicle nearby, not only the one you drive.
---------------------------------------------------
]]
local cfg = Config.PullOver or { }
if cfg.enabled == false then
	return
end

local RANGE = tonumber(cfg.distance) or 45.0
local HOLD_MS = (tonumber(cfg.holdSeconds) or 6) * 1000
local DRIVE_STYLE = 786603	-- normal, law-abiding driving
local busy = { }			-- npc vehicle -> time it may be told again

local function SirenActive(ent)
	if (state_lxsiren[ent] or 0) > 0 or (state_pwrcall[ent] or 0) > 0 then
		return true
	end
	return cfg.lightsOnly == true and IsVehicleSirenOn(ent)
end

local function Dot(a, b)
	return a.x * b.x + a.y * b.y + a.z * b.z
end

-- Steer right, brake, wait, carry on
local function PullRight(driver, npc, emergency)
	CreateThread(function()
		local target = GetOffsetFromEntityInWorldCoords(npc, 3.5, 18.0, 0.0)
		TaskVehicleDriveToCoord(driver, npc, target.x, target.y, target.z, 7.0, 0, GetEntityModel(npc), DRIVE_STYLE, 2.0, true)
		Wait(2500)
		if not DoesEntityExist(npc) or not NetworkHasControlOfEntity(npc) then return end
		TaskVehicleTempAction(driver, npc, 27, HOLD_MS)	-- brake and hold
		local stop_until = GetGameTimer() + HOLD_MS
		while GetGameTimer() < stop_until do
			Wait(500)
			-- drive on early once the emergency vehicle is well past
			if not DoesEntityExist(emergency) or not DoesEntityExist(npc) then break end
			local d = GetEntityCoords(npc) - GetEntityCoords(emergency)
			if Dot(d, GetEntityForwardVector(emergency)) < -15.0 then break end
		end
		if DoesEntityExist(npc) and DoesEntityExist(driver) and NetworkHasControlOfEntity(npc) then
			TaskVehicleDriveWander(driver, npc, 17.0, DRIVE_STYLE)
		end
	end)
end

local function StopAndWait(driver, npc)
	TaskVehicleTempAction(driver, npc, 27, math.min(HOLD_MS, 4000))
end

CreateThread(function()
	while true do
		-- emergency vehicles with a siren running: your own and the ones near you
		local sources = { }
		if player_is_emerg_driver and veh ~= nil and SirenActive(veh) then
			sources[#sources + 1] = veh
		end
		for ent in pairs(SYNC:Tracked()) do
			if DoesEntityExist(ent) and SirenActive(ent) then
				sources[#sources + 1] = ent
			end
		end

		if #sources == 0 then
			Wait(1000)
		else
			local now = GetGameTimer()
			local pool = GetGamePool('CVehicle')
			for _, emergency in ipairs(sources) do
				local e_pos = GetEntityCoords(emergency)
				local e_fwd = GetEntityForwardVector(emergency)
				for _, npc in ipairs(pool) do
					-- cheapest checks first: cooldown, distance, in front, then the driver
					if npc ~= emergency and (busy[npc] or 0) < now then
						local d = GetEntityCoords(npc) - e_pos
						local dist = #d
						if dist > 1.0 and dist < RANGE and Dot(d, e_fwd) / dist > 0.6 and NetworkHasControlOfEntity(npc) then
							local driver = GetPedInVehicleSeat(npc, -1)
							if driver ~= 0 and not IsPedAPlayer(driver) and not IsPedDeadOrDying(driver, true)
								and GetVehicleClass(npc) ~= 18 and IsVehicleOnAllWheels(npc) then
								local same_way = Dot(GetEntityForwardVector(npc), e_fwd)
								if same_way > 0.5 then
									busy[npc] = now + HOLD_MS + 6000
									PullRight(driver, npc, emergency)
									SYNC:Debug('Pull over: NPC %s yields to %s', GetDisplayNameFromVehicleModel(GetEntityModel(npc)), SYNC:VehLabel(emergency))
								elseif cfg.stopCross ~= false and same_way > -0.5 and dist < 25.0 then
									busy[npc] = now + 5000
									StopAndWait(driver, npc)
									SYNC:Debug('Pull over: NPC %s stops for %s', GetDisplayNameFromVehicleModel(GetEntityModel(npc)), SYNC:VehLabel(emergency))
								end
							end
						end
					end
				end
			end
			-- forget vehicles that are gone
			for npc, t in pairs(busy) do
				if t < now and not DoesEntityExist(npc) then
					busy[npc] = nil
				end
			end
			Wait(500)
		end
	end
end)
