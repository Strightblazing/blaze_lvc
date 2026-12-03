--[[
    Blaze LVC - framework bridge (server): job, duty and character name of a player.
    Works with qbx_core, qb-core and es_extended. Detected on first use, so start order does not matter.
]]
FRAMEWORK = { name = nil }

local QBCore, ESX

local function Started(res)
    local s = GetResourceState(res)
    return s == 'started' or s == 'starting'
end

--- Finds the framework (once). Returns 'qbx' | 'qb' | 'esx' | 'none'.
function FRAMEWORK.Detect()
    if FRAMEWORK.name then
        return FRAMEWORK.name
    end
    if Started('qbx_core') then
        FRAMEWORK.name = 'qbx'
    elseif Started('qb-core') then
        FRAMEWORK.name = 'qb'
        QBCore = exports['qb-core']:GetCoreObject()
    elseif Started('es_extended') then
        FRAMEWORK.name = 'esx'
        ESX = exports.es_extended:getSharedObject()
    else
        FRAMEWORK.name = 'none'
    end
    return FRAMEWORK.name
end

--- { job = 'police', jobLabel = 'Police', onduty = true, name = 'John Smith' } or nil
function FRAMEWORK.GetPlayer(src)
    local fw = FRAMEWORK.Detect()
    if fw == 'qbx' or fw == 'qb' then
        local player = fw == 'qbx' and exports.qbx_core:GetPlayer(src) or QBCore.Functions.GetPlayer(src)
        local data = player and player.PlayerData
        if not data or not data.job then return end
        local char = data.charinfo or {}
        local name = ((char.firstname or '') .. ' ' .. (char.lastname or '')):gsub('^%s+', ''):gsub('%s+$', '')
        return {
            job = data.job.name,
            jobLabel = data.job.label or data.job.name,
            onduty = data.job.onduty ~= false,
            name = name,
        }
    elseif fw == 'esx' then
        local player = ESX.GetPlayerFromId(src)
        if not player then return end
        local job = player.getJob()
        return { job = job.name, jobLabel = job.label or job.name, onduty = true, name = player.getName() }
    end
end
