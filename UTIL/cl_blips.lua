--[[
---------------------------------------------------
BLAZE LVC - DUTY BLIPS (client, Config.DutyBlips)
---------------------------------------------------
Units near you get a blip attached to their character (moves smoothly); units far away get a blip
moved every update. Blips flash while that unit runs lights and siren.
---------------------------------------------------
]]
local cfg = Config.DutyBlips or { }
if cfg.enabled ~= true then
	return
end

local JOBS = cfg.jobs or { }
local SPRITES = cfg.sprites or { }
local blips = { }	-- server id -> { blip, entity, kind, code3, label }

local function SetName(blip, label)
	BeginTextCommandSetBlipName('STRING')
	AddTextComponentSubstringPlayerName(label)
	EndTextCommandSetBlipName(blip)
end

RegisterNetEvent('blaze_lvc:blips', function(units)
	if type(units) ~= 'table' then return end
	local me = GetPlayerServerId(PlayerId())
	local seen = { }

	for _, u in ipairs(units) do
		local job = JOBS[u.job]
		if u.id ~= me and job then
			seen[u.id] = true
			local player = GetPlayerFromServerId(u.id)
			local ped = player ~= -1 and GetPlayerPed(player) or 0
			local use_entity = ped ~= 0 and DoesEntityExist(ped)

			local b = blips[u.id]
			if b and (b.entity ~= use_entity or not DoesBlipExist(b.blip)) then
				RemoveBlip(b.blip)
				b = nil
			end
			if not b then
				local blip = use_entity and AddBlipForEntity(ped) or AddBlipForCoord(u.x, u.y, u.z)
				b = { blip = blip, entity = use_entity }
				blips[u.id] = b
			end

			if not use_entity then
				SetBlipCoords(b.blip, u.x, u.y, u.z)
				SetBlipRotation(b.blip, u.h or 0)
			end

			local label = u.name and u.name ~= '' and ('%s | %s'):format(job.label or u.job, u.name) or (job.label or u.job)
			if b.kind ~= u.kind or b.label ~= label then
				-- changing the sprite resets colour / name, so set everything again
				SetBlipSprite(b.blip, SPRITES[u.kind] or 1)
				SetBlipColour(b.blip, job.color or 0)
				SetBlipScale(b.blip, 0.85)
				SetBlipCategory(b.blip, 7)
				SetBlipAsShortRange(b.blip, false)
				ShowHeadingIndicatorOnBlip(b.blip, true)
				SetName(b.blip, label)
				b.kind, b.label, b.code3 = u.kind, label, nil
			end
			if b.code3 ~= u.code3 then
				SetBlipFlashes(b.blip, u.code3 == true)
				SetBlipFlashInterval(b.blip, 400)
				b.code3 = u.code3
			end
		end
	end

	for id, b in pairs(blips) do
		if not seen[id] then
			RemoveBlip(b.blip)
			blips[id] = nil
		end
	end
end)
