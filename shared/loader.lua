--[[
    Blaze LVC - turns config.lua into the tables and settings the LVC code uses, and checks it for mistakes.
    Server owners do not need to edit this file.
]]

local IS_SERVER = IsDuplicityVersion()
local problems = {}

local function problem(msg, ...)
    problems[#problems + 1] = msg:format(...)
end

---------------------------------------------------------------------------------------------------
-- Tones -> SIRENS (index = tone id)
---------------------------------------------------------------------------------------------------
local MODES = { both = 1, cycle = 2, button = 3, off = 4 }

SIRENS = {}
local toneIdByName = {}

for i, tone in ipairs(Config.Tones or {}) do
    if type(tone.name) ~= 'string' or type(tone.sound) ~= 'string' then
        problem('Config.Tones[%d] needs a name and a sound.', i)
    end
    local name = tone.name or ('Tone ' .. i)
    if toneIdByName[name:lower()] then
        problem('Tone name "%s" is used twice in Config.Tones. Names must be unique.', name)
    end
    toneIdByName[name:lower()] = i

    local option = MODES[(tone.mode or 'both'):lower()]
    if not option then
        problem('Tone "%s" has mode "%s". Use both, cycle, button or off.', name, tostring(tone.mode))
        option = 1
    end

    SIRENS[i] = { Name = name, String = tone.sound or '', Ref = tone.set or 0, Option = option }
end

--- Tone id from a tone name (any case) or a tone number
local function toneId(value)
    if type(value) == 'number' then
        return SIRENS[value] and value or nil
    end
    if type(value) == 'string' then
        return toneIdByName[value:lower()]
    end
end

---------------------------------------------------------------------------------------------------
-- Packs + vehicles -> SIREN_ASSIGNMENTS (key = vehicle name, value = list of tone ids)
---------------------------------------------------------------------------------------------------
local packs = {}
for packName, list in pairs(Config.SirenPacks or {}) do
    local ids = {}
    for _, value in ipairs(list) do
        local id = toneId(value)
        if id then
            ids[#ids + 1] = id
        else
            problem('Siren pack "%s" uses tone "%s", which is not in Config.Tones.', packName, tostring(value))
        end
    end
    if #ids < 2 then
        problem('Siren pack "%s" needs at least 2 tones (an air horn and a siren).', packName)
    end
    packs[packName:lower()] = ids
end

--- Packs for the in-game setup menu: { { name = 'ems', tones = { ids } }, ... } sorted by name
BLVC_PACKS = packs
BLVC_PACK_LIST = {}
for name, ids in pairs(packs) do
    BLVC_PACK_LIST[#BLVC_PACK_LIST + 1] = { name = name, tones = ids }
end
table.sort(BLVC_PACK_LIST, function(a, b) return a.name < b.name end)

SIREN_ASSIGNMENTS = {}
if packs.default then
    SIREN_ASSIGNMENTS.DEFAULT = packs.default
else
    problem('Config.SirenPacks has no "default" pack. Unlisted emergency vehicles will have no sirens.')
end

local seen = {}
for packName, vehicles in pairs(Config.Vehicles or {}) do
    local ids = packs[packName:lower()]
    if not ids then
        problem('Config.Vehicles uses pack "%s", which is not in Config.SirenPacks.', packName)
    else
        for _, model in ipairs(vehicles) do
            local key = model:lower()
            if seen[key] and seen[key] ~= packName then
                problem('Vehicle "%s" is listed in both "%s" and "%s". The last one wins.', model, seen[key], packName)
            end
            seen[key] = packName
            SIREN_ASSIGNMENTS[key] = ids
        end
    end
end

--- Assignments saved with the in-game setup menu: { ['<model hash>'] = { pack = 'ems', label = 'AMBULANCE' } }.
--- Stored as '@<hash>' keys, which UTIL:GetProfileFromTable matches before anything from config.lua.
local BASE_ASSIGNMENTS = SIREN_ASSIGNMENTS
local last_saved_assignments = {}
local last_group_assignments = {}

--- '@<hash>' key, always written signed so one car can't end up under two keys
local function SavedKey(hash)
    local n = tonumber(hash)
    if not n then return nil end
    n = math.floor(n)
    if n >= 2147483648 then n = n - 4294967296 end
    return '@' .. tostring(n)
end

--- Which config.lua pack a spawn name gets: 'ems', or 'default' when it is not listed
function BlazeLVC_ConfigPackFor(model)
    model = tostring(model or ''):lower()
    if seen[model] then
        return seen[model]:lower()
    end
    for key, packName in pairs(seen) do
        if key:find('#', 1, true) then
            local pattern = '^' .. key:gsub('[%-%.%+%[%]%(%)%$%^%%%?%*]', '%%%0'):gsub('#', '%%d*') .. '$'
            if model:match(pattern) then
                return packName:lower()
            end
        end
    end
    return 'default'
end

--- Presets given to a whole vehicle pack in game: { ['<spawn name>'] = 'ems' } (worked out by the server).
--- They beat config.lua; a preset set on one car beats them.
function BlazeLVC_ApplyGroupAssignments(map)
    last_group_assignments = type(map) == 'table' and map or {}
    BlazeLVC_ApplySavedAssignments(last_saved_assignments)
end

function BlazeLVC_ApplySavedAssignments(saved)
    last_saved_assignments = saved or {}
    local merged = {}
    for k, v in pairs(BASE_ASSIGNMENTS) do
        merged[k] = v
    end
    -- a whole vehicle pack's preset first, so a car's own preset below overwrites the same key
    for model, pack in pairs(last_group_assignments) do
        local ids = type(model) == 'string' and BLVC_PACKS[tostring(pack):lower()]
        if ids then
            merged[SavedKey(GetHashKey(model))] = ids
        end
    end
    for hash, entry in pairs(last_saved_assignments) do
        local ids = type(entry) == 'table' and BLVC_PACKS[tostring(entry.pack):lower()]
        if ids then
            local key = SavedKey(hash)
            if key then merged[key] = ids end
        end
    end
    SIREN_ASSIGNMENTS = merged
end

--- Packs built with the in-game setup menu: { ['pack name'] = { 'TONE NAME', ... } } (first tone = air horn).
--- Tone names, not numbers, so the packs survive tones being added to Config.Tones.
--- They can't reuse a config.lua pack name. Re-applies the saved assignments, which may use them.
CONFIG_PACKS = packs
BLVC_CUSTOM_PACKS = {}

function BlazeLVC_ToneId(value)
    return toneId(value)
end

function BlazeLVC_ApplySavedPacks(saved)
    local merged, custom = {}, {}
    for name, ids in pairs(CONFIG_PACKS) do
        merged[name] = ids
    end
    for name, list in pairs(saved or {}) do
        local key = tostring(name):lower()
        if not CONFIG_PACKS[key] and type(list) == 'table' then
            local ids = {}
            for _, tone in ipairs(list) do
                local id = toneId(tone)
                if id then ids[#ids + 1] = id end
            end
            if #ids >= 2 then
                merged[key] = ids
                custom[key] = true
            end
        end
    end
    BLVC_PACKS = merged
    BLVC_CUSTOM_PACKS = custom
    BLVC_PACK_LIST = {}
    for name, ids in pairs(merged) do
        BLVC_PACK_LIST[#BLVC_PACK_LIST + 1] = { name = name, tones = ids, custom = custom[name] == true }
    end
    table.sort(BLVC_PACK_LIST, function(a, b) return a.name < b.name end)
    BlazeLVC_ApplySavedAssignments(last_saved_assignments)
end

---------------------------------------------------------------------------------------------------
-- Settings the LVC code reads as globals
---------------------------------------------------------------------------------------------------
local keys     = Config.Keys or {}
local defaults = Config.Defaults or {}
local change   = Config.PlayerCanChange or {}
local sounds   = Config.ButtonSounds or {}
local volume   = sounds.volume or {}
local plugins  = Config.Plugins or {}

community_id = 'blvc'
open_menu_key = Config.MenuKey or 'O'
lockout_default_hotkey = Config.LockKey or ''
menu_position = Config.MenuPosition or 'top-left'
menu_item_hints = Config.MenuItemHints == true
menu_controls_hint = Config.MenuControlTip ~= false
hud_first_default = Config.ShowHudByDefault ~= false

locked_press_count = (sounds.lockReminder and sounds.lockReminder.firstAfter) or 5
reminder_rate = (sounds.lockReminder and sounds.lockReminder.every) or 10

main_siren_settings_masterswitch = change.toneSettings ~= false
park_kill_masterswitch = change.parkKill ~= false
airhorn_interrupt_masterswitch = change.airhornInterrupt ~= false
reset_to_standby_masterswitch = change.resetToStandby ~= false
custom_manual_tones_master_switch = change.manualTones ~= false
custom_aux_tones_master_switch = change.auxTone ~= false

park_kill_default = defaults.parkKill ~= false
airhorn_interrupt_default = defaults.airhornInterrupt ~= false
reset_to_standby_default = defaults.resetToStandby ~= false

main_siren_set_register_keys_set_defaults = keys.toneHotkeys ~= false
hazard_key = keys.hazard or 202
left_signal_key = keys.leftSignal or 84
right_signal_key = keys.rightSignal or 83
hazard_hold_duration = keys.hazardHoldMs or 750

button_sfx_scheme_choices = sounds.schemes or { 'SSP2000' }
default_sfx_scheme_name = sounds.default or button_sfx_scheme_choices[1]
default_on_volume = volume.on or 0.5
default_off_volume = volume.off or 0.7
default_upgrade_volume = volume.upgrade or 0.5
default_downgrade_volume = volume.downgrade or 0.7
default_hazards_volume = volume.hazards or 0.09
default_lock_volume = volume.lock or 0.25
default_lock_reminder_volume = volume.lockReminder or 0.2
default_reminder_volume = volume.reminder or 0.09

plugins_installed = true
PLUGIN_ENABLED = {
    takedowns = plugins.takedowns == true,
    traffic_advisor = plugins.trafficAdvisor == true,
    extra_integration = plugins.extraIntegration == true,
    extra_controls = plugins.extraControls == true,
    trailer_support = plugins.trailerSupport == true,
}

Config.Sync = Config.Sync or {}
Config.Sync.distance = tonumber(Config.Sync.distance) or 350.0
Config.Sync.interval = math.max(100, tonumber(Config.Sync.interval) or 500)

---------------------------------------------------------------------------------------------------
-- Debug helpers (used by the client and server debug prints)
---------------------------------------------------------------------------------------------------
local KEY_LABELS = { siren = 'siren', pwr = 'second siren', air = 'horn/manual', lights = 'lights', ind = 'indicators', tkd = 'take-down light' }
local INDICATORS = { [0] = 'off', [1] = 'left', [2] = 'right', [3] = 'hazards' }

--- "siren: TMD-WAIL", "lights: on", "indicators: hazards", ...
function BlazeLVC_Describe(key, value)
    local label = KEY_LABELS[key] or key
    local text
    if key == 'siren' or key == 'pwr' or key == 'air' then
        if value == 0 or value == nil then
            text = 'off'
        else
            text = SIRENS[value] and ('%s (#%d)'):format(SIRENS[value].Name, value) or ('unknown tone #' .. tostring(value))
        end
    elseif key == 'ind' then
        text = INDICATORS[value] or tostring(value)
    elseif type(value) == 'boolean' then
        text = value and 'on' or 'off'
    else
        text = tostring(value)
    end
    return ('%s: %s'):format(label, text)
end

--- "siren: TMD-WAIL, lights: on" for a table of changes
function BlazeLVC_DescribeAll(changes)
    local parts = {}
    for key, value in pairs(changes) do
        parts[#parts + 1] = BlazeLVC_Describe(key, value)
    end
    table.sort(parts)
    return table.concat(parts, ', ')
end

---------------------------------------------------------------------------------------------------
-- Report config mistakes once, in the server console
---------------------------------------------------------------------------------------------------
if IS_SERVER then
    CreateThread(function()
        if #problems == 0 then
            print(('^2[blaze_lvc]^7 Config OK: %d tones, %d siren packs, %d vehicles.'):format(
                #SIRENS, (function() local n = 0 for _ in pairs(packs) do n = n + 1 end return n end)(),
                (function() local n = 0 for _ in pairs(seen) do n = n + 1 end return n end)()))
        else
            print(('^3[blaze_lvc]^7 Found %d problem(s) in config.lua:'):format(#problems))
            for _, msg in ipairs(problems) do
                print('^3  - ^7' .. msg)
            end
        end
    end)
end
