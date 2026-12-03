--[[
---------------------------------------------------
BLAZE LVC - DUTY BLIPS (server, Config.DutyBlips)
---------------------------------------------------
Every interval: collect on-duty players in the listed jobs and send the list to those players only.
Players who go off duty get an empty list once, which removes the blips on their map.
---------------------------------------------------
]]
local cfg = Config.DutyBlips or { }
if cfg.enabled ~= true then
	return
end

local JOBS = cfg.jobs or { }
local INTERVAL = math.max(1000, tonumber(cfg.interval) or 2000)
local SAME_JOB = cfg.showTo == 'same'
local SHOW_NAME = cfg.showName ~= false
local KINDS = { bike = 'bike', heli = 'heli', boat = 'boat', plane = 'plane', submarine = 'boat' }

local function Round(n)
	return math.floor(n * 10 + 0.5) / 10
end

CreateThread(function()
	Wait(5000)	-- let the framework finish starting
	if FRAMEWORK.Detect() == 'none' then
		print('^3[blaze_lvc]^7 Duty blips are on, but no qbx_core / qb-core / es_extended was found. Duty blips are off.')
		return
	end

	local last_recipients = { }
	while true do
		Wait(INTERVAL)
		local all, by_job = { }, { }

		for _, id in ipairs(GetPlayers()) do
			local src = tonumber(id)
			local info = FRAMEWORK.GetPlayer(src)
			if info and info.onduty and JOBS[info.job] then
				local ped = GetPlayerPed(src)
				if ped ~= 0 and DoesEntityExist(ped) then
					local pos = GetEntityCoords(ped)
					local vehicle = GetVehiclePedIsIn(ped, false)
					local kind, code3 = 'foot', false
					if vehicle ~= 0 then
						kind = KINDS[GetVehicleType(vehicle)] or 'car'
						local state = Entity(vehicle).state
						code3 = state.blvc_lights == true and ((state.blvc_siren or 0) > 0 or (state.blvc_pwr or 0) > 0)
					end
					local unit = {
						id = src, job = info.job, kind = kind, code3 = code3,
						x = Round(pos.x), y = Round(pos.y), z = Round(pos.z), h = math.floor(GetEntityHeading(ped)),
						name = SHOW_NAME and info.name or nil,
					}
					all[#all + 1] = unit
					by_job[info.job] = by_job[info.job] or { }
					by_job[info.job][#by_job[info.job] + 1] = unit
				end
			end
		end

		local recipients = { }
		for _, unit in ipairs(all) do
			TriggerClientEvent('blaze_lvc:blips', unit.id, SAME_JOB and by_job[unit.job] or all)
			recipients[unit.id] = true
		end
		-- went off duty / left a listed job since last time: clear their map once
		for src in pairs(last_recipients) do
			if not recipients[src] and GetPlayerPing(src) > 0 then
				TriggerClientEvent('blaze_lvc:blips', src, { })
			end
		end
		last_recipients = recipients
	end
end)
