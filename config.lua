--[[
    ██████  ██       █████  ███████ ███████     ██      ██    ██  ██████
    ██   ██ ██      ██   ██    ███  ██          ██      ██    ██ ██
    ██████  ██      ███████   ███   █████       ██      ██    ██ ██
    ██   ██ ██      ██   ██  ███    ██          ██       ██  ██  ██
    ██████  ███████ ██   ██ ███████ ███████     ███████   ████    ██████

    BLAZE LVC - siren / emergency light controller with server-sided sirens, synced for every player.
    This is the ONLY file you need to edit.

    QUICK SETUP
      1. Pick a siren pack for each of your emergency vehicles in  Config.Vehicles  (bottom of this file).
         Use the SPAWN NAME (the name you type in /car), any upper / lower case.
      2. Any emergency vehicle you did not list uses  Config.SirenPacks.default.
      3. Restart the resource. Typos (unknown tone or pack names) are printed in the server console.

    In game: O = menu, Left Alt = siren on/off, R = cycle tone, E = air horn, Q = lights on/off,
             Up arrow = second siren (powercall), 1-0 = jump to a tone. Players can rebind these in
             Settings > Key Bindings > FiveM.
]]

Config = {}

---------------------------------------------------------------------------------------------------
-- GENERAL
---------------------------------------------------------------------------------------------------
Config.Debug          = false      -- true = show what is happening: tones each vehicle gets, every siren played
                                   -- (with its sound names), lights / horn / indicator changes, vehicles coming
                                   -- into range, and in the server console every change and why one was refused.
                                   -- Switch it live: /lvcdebug in game (F8), lvcserverdebug in the server console.
Config.MenuKey        = 'O'        -- default key to open the siren menu
Config.LockKey        = ''         -- default key to lock the siren box ('' = no default, players can bind one)
Config.MenuPosition   = 'top-left' -- 'top-left' | 'top-right' | 'bottom-left' | 'bottom-right'
Config.MenuItemHints  = false      -- show the help text of the highlighted menu item as a notification
Config.MenuControlTip = true       -- show the arrows / Enter / Backspace tip when the menu opens
Config.ShowHudByDefault = true     -- the siren box HUD is shown the first time a player uses it
Config.UI             = 'auto'     -- notifications, text input and /lvcsetup menus: 'auto' | 'wasabi' | 'ox'
                                   -- auto = Wasabi UIKit (wasabi_uikit) when it's running, otherwise ox_lib.
                                   -- The siren menu always uses ox_lib (or lation_ui when it's running).

---------------------------------------------------------------------------------------------------
-- YOUR SERVER'S HUD (speedometer, status bars...) while the siren menu is open
---------------------------------------------------------------------------------------------------
Config.PlayerHud = {
    hideWithMenu   = true,          -- hide your HUD while the siren menu is open, show it again when it closes
    showInMoveMode = true,          -- show it while moving the siren box (HUD > Move Mode), to line them up
    -- Blaze HUD running? It is used by itself, nothing to set here.
    -- Which HUD. A resource with an export that takes true (show) / false (hide):
    resource = 'element_hud', export = 'setHudVisible',
    -- or your own function instead (true = show, false = hide), for example:
    -- toggle = function(visible) exports['my_hud']:toggleHud(visible) end,
    toggle = nil,
}

---------------------------------------------------------------------------------------------------
-- SYNC (how other players see and hear your sirens and lights)
---------------------------------------------------------------------------------------------------
Config.Sync = {
    distance  = 350.0, -- other players play your siren and lights within this many metres
    interval  = 500,   -- ms between checks for vehicles coming into range (lower = faster pickup, more CPU)
    muteStock = true,  -- mute GTA's own siren on every emergency vehicle so only Blaze LVC tones play
}

---------------------------------------------------------------------------------------------------
-- DRIVING CONTROLS
---------------------------------------------------------------------------------------------------
Config.Keys = {
    toneHotkeys  = true, -- number row 1-0 jumps straight to a tone (players can rebind)
    hazard       = 202,  -- control id held for hazards (202 = Backspace / Esc)
    hazardHoldMs = 750,  -- how long hazard must be held, in ms
    leftSignal   = 84,   -- control id for the left indicator (84 = the - key)
    rightSignal  = 83,   -- control id for the right indicator (83 = the = key)
}

---------------------------------------------------------------------------------------------------
-- SIREN BEHAVIOUR (defaults) and which of them players may change in the menu
---------------------------------------------------------------------------------------------------
Config.Defaults = {
    parkKill         = true, -- sirens stop when the driver gets out
    airhornInterrupt = true, -- air horn briefly cuts the siren while held
    resetToStandby   = true, -- siren starts on the first tone, instead of the last one used
}

Config.PlayerCanChange = {
    parkKill          = true,
    airhornInterrupt  = true,
    resetToStandby    = true,
    toneSettings      = true, -- rename tones, set tones to cycle / button only / off
    manualTones       = true, -- pick the tone played by the manual (R held) and secondary manual
    auxTone           = true, -- pick the tone played by the second siren (Up arrow)
}

---------------------------------------------------------------------------------------------------
-- BUTTON CLICK SOUNDS (the siren box clicks only the driver hears)
---------------------------------------------------------------------------------------------------
Config.ButtonSounds = {
    schemes = { 'SSP2000', 'SSP3000', 'Cencom', 'ST300' }, -- folders in UI/sounds
    default = 'SSP2000',
    volume  = {
        on = 0.5, off = 0.7, upgrade = 0.5, downgrade = 0.7,
        hazards = 0.09, lock = 0.25, lockReminder = 0.2, reminder = 0.09,
    },
    lockReminder = { firstAfter = 5, every = 10 }, -- "siren box is locked" reminder after / every N presses
}

---------------------------------------------------------------------------------------------------
-- NPC TRAFFIC PULLS OVER for a vehicle running its siren
---------------------------------------------------------------------------------------------------
Config.PullOver = {
    enabled     = true,
    distance    = 45.0,  -- metres ahead of the emergency vehicle that NPC drivers react
    lightsOnly  = false, -- true = NPCs also pull over for lights without a siren
    stopCross   = true,  -- NPCs crossing in front (e.g. at junctions) stop and wait
    holdSeconds = 6,     -- how long they wait at the side before driving on
}

---------------------------------------------------------------------------------------------------
-- IN-GAME SIREN SETUP (admins): sit in a vehicle, type the command, preview tones, pick a siren pack,
--   or build your own pack from any tones in the order you want (first tone = air horn).
--   Saved to saved_assignments.json / saved_packs.json and applied to everyone at once, no restart.
--   These override Config.Vehicles. Who can use it: anyone with the ace "command.<command>" (admins on most servers),
--   e.g.  add_ace group.admin command.lvcsetup allow
---------------------------------------------------------------------------------------------------
Config.Setup = {
    command = 'lvcsetup',
    previewSeconds = 4,  -- how long a tone plays when you preview it

    -- Vehicle list (in the menu, or /lvcsetup on foot): every vehicle on the server, grouped by the resource
    -- it comes from (your vehicle packs). Give a whole vehicle pack one preset, or one car its own.
    -- Which preset a car uses: its own > its vehicle pack's (saved_groups.json) > Config.Vehicles > 'default'.
    scanMeta = true,       -- read the vehicles.meta files of your running resources
    scanFramework = true,  -- add the vehicle list of qbx_core / qb-core (labels, and base game cars)
}

---------------------------------------------------------------------------------------------------
-- LIGHTS: light buttons (numpad 1-9), stages (numpad 0 / + / -) and extras that follow park, brakes,
--   reverse, horn, doors and indicators. For vehicles whose lights are built on extras.
--   Only vehicles with a setup are touched: one below (by spawn name), or a ulc.lua file that came
--   with the vehicle pack (read automatically). A setup below wins over the vehicle's ulc.lua.
--   The setup format is the same as ulc.lua, so you can copy one in. See README.md > Lights.
---------------------------------------------------------------------------------------------------
Config.Lights = {
    enabled      = true,
    readUlcFiles = true,   -- read the ulc.lua files of your running vehicle resources
    hud          = true,   -- show the vehicle's light buttons at the bottom of the screen
    speedUnit    = 'mph',  -- 'mph' or 'kmh' (park speed here, brake speedThreshold in setups)
    stagesControlLights = true, -- a stage switches the emergency lights on; stage off switches them off
    cycleAllButtons = true, -- numpad 0 / + / - step through every light button (false = only the setup's stageKeys)
    keys = {               -- default keys (players can rebind them in GTA settings > Key Bindings > FiveM)
        buttons = true,    -- numpad 1-9 for buttons 1-9 (false = no default keys)
        cycle = 'NUMPAD0', up = 'ADD', down = 'SUBTRACT',
    },
    park       = { speed = 1, delay = 0.5, syncDistance = 32, syncCooldown = 10 }, -- delay in seconds
    reverse    = { minSeconds = 3, maxSeconds = 8, random = true }, -- reverse extras stay on after stopping
    horn       = { pressDelay = 0, releaseDelay = 0 },  -- milliseconds
    steadyBurn = { nightStart = 18, nightEnd = 6 },     -- in-game hours that count as night
    vehicles = {
        -- police3 = {
        --     buttons = {
        --         { label = 'Stage 1', key = 1, color = 'amber', extra = 1 },
        --         { label = 'Stage 2', key = 2, color = 'blue',  extra = 2, linkedExtras = { 1 } },
        --         { label = 'Stage 3', key = 3, color = 'red',   extra = 3, linkedExtras = { 1, 2 } },
        --         { label = 'Takedown', key = 4, color = 'green', extra = 4 },
        --     },
        --     stages        = { useStages = true, stageKeys = { 1, 2, 3 } },
        --     defaultStages = { useDefaults = true, enableKeys = { 3 }, disableKeys = { } },
        --     parkConfig    = { usePark = true, pExtras = { 5 }, dExtras = { 3 }, useSync = true, syncWith = { 'police2' } },
        --     brakeConfig   = { useBrakes = true, speedThreshold = 3, brakeExtras = { 6 }, disableExtras = { } },
        --     reverseConfig = { useReverse = true, reverseExtras = { 7 }, disableExtras = { } },
        --     hornConfig    = { useHorn = true, hornExtras = { 8 }, disableExtras = { } },
        --     doorConfig    = { useDoors = true, driverSide = { enable = { 9 }, disable = { } },
        --                       passSide = { enable = { 10 }, disable = { } }, trunk = { enable = { }, disable = { 6 } } },
        --     signalConfig  = { useSignals = false, left = { enable = { }, disable = { } },
        --                       right = { enable = { }, disable = { } }, hazard = { enable = { }, disable = { } } },
        --     steadyBurnConfig = { forceOn = false, useTime = true, disableWithLights = true, sbExtras = { 11 } },
        -- },
    },
}

---------------------------------------------------------------------------------------------------
-- QUIETER SIREN INSIDE THE VEHICLE (experimental)
--   For people inside the vehicle (driver and passengers), its sirens play from a point above the roof
--   instead of the vehicle itself, so they sound quieter inside. Everyone outside hears them normally.
--   Bigger distance = quieter inside.
---------------------------------------------------------------------------------------------------
Config.CabVolume = {
    enabled  = false,
    distance = 6.0, -- metres above the roof the sound comes from, for the people inside
}

---------------------------------------------------------------------------------------------------
-- HOOKS FOR OTHER SCRIPTS (MDT, pager, dispatch, radio, ...). See README.md for the events and exports.
---------------------------------------------------------------------------------------------------
Config.Hooks = {
    enabled = true,
    -- also send the classic LVC event 'lvc:UpdateThirdParty' (for scripts with an "lvc" siren setting,
    -- e.g. epsilon_radio: set SirenProvider = 'lvc' and add 'blaze_lvc' to its lvc resources list)
    legacyLvcEvent = false,
}

---------------------------------------------------------------------------------------------------
-- DUTY BLIPS (optional): on-duty units see each other on the map. Needs qbx_core, qb-core or es_extended.
--   Blips flash while that unit runs lights and siren.
---------------------------------------------------------------------------------------------------
Config.DutyBlips = {
    enabled  = false,
    showTo   = 'all',  -- 'all' = every on-duty unit in the jobs below sees all of them | 'same' = only their own job
    interval = 2000,   -- ms between position updates for units far away (nearby units move smoothly)
    showName = true,   -- blip name shows the character name, e.g. "EMS | John Smith"
    jobs = {
        -- job name   = { label shown on the map, blip colour (https://docs.fivem.net/docs/game-references/blips/) }
        police    = { label = 'Police', color = 38 },
        sheriff   = { label = 'Sheriff', color = 17 },
        ambulance = { label = 'EMS', color = 1 },
        fire      = { label = 'Fire', color = 49 },
    },
    sprites = { foot = 1, car = 56, bike = 226, heli = 64, boat = 427, plane = 423 },
}

---------------------------------------------------------------------------------------------------
-- PLUGINS (extra features, all off by default; their detailed settings are in PLUGINS/<name>/SETTINGS.lua)
---------------------------------------------------------------------------------------------------
Config.Plugins = {
    takedowns        = false, -- Shift+H take-down spotlight (synced)
    trafficAdvisor   = false, -- arrow-stick traffic advisor using vehicle extras
    trailerSupport   = false, -- control lights on trailers
}

---------------------------------------------------------------------------------------------------
-- TONES
--   name  = what players see (must be unique, used in the packs below)
--   sound = the audio name
--   set   = the sound set for server-sided sirens (leave out for GTA's built-in sounds)
--   mode  = 'both' (default) | 'cycle' (R only) | 'button' (number keys only) | 'off'
--   Do not reorder: players' saved settings refer to tones by their position. Add new tones at the end.
---------------------------------------------------------------------------------------------------
Config.Tones = {
    -- GTA built-in
    { name = 'Airhorn',    sound = 'SIRENS_AIRHORN' },
    { name = 'Wail',       sound = 'VEHICLES_HORNS_SIREN_1' },
    { name = 'Yelp',       sound = 'VEHICLES_HORNS_SIREN_2' },
    { name = 'Priority',   sound = 'VEHICLES_HORNS_POLICE_WARNING' },
    { name = 'CustomA',    sound = 'RESIDENT_VEHICLES_SIREN_WAIL_01' },
    { name = 'CustomB',    sound = 'RESIDENT_VEHICLES_SIREN_WAIL_02' },
    { name = 'CustomC',    sound = 'RESIDENT_VEHICLES_SIREN_WAIL_03' },
    { name = 'CustomD',    sound = 'RESIDENT_VEHICLES_SIREN_QUICK_01' },
    { name = 'CustomE',    sound = 'RESIDENT_VEHICLES_SIREN_QUICK_02' },
    { name = 'CustomF',    sound = 'RESIDENT_VEHICLES_SIREN_QUICK_03' },
    { name = 'Powercall',  sound = 'VEHICLES_HORNS_AMBULANCE_WARNING' },
    { name = 'Fire Horn',  sound = 'VEHICLES_HORNS_FIRETRUCK_WARNING' },
    { name = 'Fire Yelp',  sound = 'RESIDENT_VEHICLES_SIREN_FIRETRUCK_WAIL_01' },
    { name = 'Fire Wail',  sound = 'RESIDENT_VEHICLES_SIREN_FIRETRUCK_QUICK_01' },

    -- Server-sided: LSPD bank
    { name = '295-HORN',    sound = 'OISS_SSA_VEHAUD_LSPD_NEW_HORN',          set = 'OISS_SSA_VEHAUD_LSPD_NEW_SOUNDSET' },
    { name = '295-WAIL',    sound = 'OISS_SSA_VEHAUD_LSPD_NEW_SIREN_ADAM',    set = 'OISS_SSA_VEHAUD_LSPD_NEW_SOUNDSET' },
    { name = '295-YELP',    sound = 'OISS_SSA_VEHAUD_LSPD_NEW_SIREN_BOY',     set = 'OISS_SSA_VEHAUD_LSPD_NEW_SOUNDSET' },
    { name = '295-PIERCER', sound = 'OISS_SSA_VEHAUD_LSPD_NEW_SIREN_CHARLES', set = 'OISS_SSA_VEHAUD_LSPD_NEW_SOUNDSET' },
    { name = '295-SWEEP',   sound = 'OISS_SSA_VEHAUD_LSPD_NEW_SIREN_DAVID',   set = 'OISS_SSA_VEHAUD_LSPD_NEW_SOUNDSET' },
    { name = '295-HETRO',   sound = 'OISS_SSA_VEHAUD_LSPD_NEW_SIREN_EDWARD',  set = 'OISS_SSA_VEHAUD_LSPD_NEW_SOUNDSET', mode = 'button' },

    -- Server-sided: LSSD bank
    { name = 'FS-HORN',        sound = 'OISS_SSA_VEHAUD_LSSD_NEW_HORN',          set = 'OISS_SSA_VEHAUD_LSSD_NEW_SOUNDSET' },
    { name = 'FS-WAIL',        sound = 'OISS_SSA_VEHAUD_LSSD_NEW_SIREN_ADAM',    set = 'OISS_SSA_VEHAUD_LSSD_NEW_SOUNDSET' },
    { name = 'FS-YELP',        sound = 'OISS_SSA_VEHAUD_LSSD_NEW_SIREN_BOY',     set = 'OISS_SSA_VEHAUD_LSSD_NEW_SOUNDSET' },
    { name = 'FS-PRIORITY',    sound = 'OISS_SSA_VEHAUD_LSSD_NEW_SIREN_CHARLES', set = 'OISS_SSA_VEHAUD_LSSD_NEW_SOUNDSET' },
    { name = 'FS-WAIL (RBLR)', sound = 'OISS_SSA_VEHAUD_LSSD_NEW_SIREN_DAVID',   set = 'OISS_SSA_VEHAUD_LSSD_NEW_SOUNDSET', mode = 'button' },
    { name = 'FS-YELP (RBLR)', sound = 'OISS_SSA_VEHAUD_LSSD_NEW_SIREN_EDWARD',  set = 'OISS_SSA_VEHAUD_LSSD_NEW_SOUNDSET' },

    -- Server-sided: BCSO bank
    { name = 'TMD-HORN',        sound = 'OISS_SSA_VEHAUD_BCSO_NEW_HORN',          set = 'OISS_SSA_VEHAUD_BCSO_NEW_SOUNDSET' },
    { name = 'TMD-WAIL',        sound = 'OISS_SSA_VEHAUD_BCSO_NEW_SIREN_ADAM',    set = 'OISS_SSA_VEHAUD_BCSO_NEW_SOUNDSET' },
    { name = 'TMD-YELP',        sound = 'OISS_SSA_VEHAUD_BCSO_NEW_SIREN_BOY',     set = 'OISS_SSA_VEHAUD_BCSO_NEW_SOUNDSET' },
    { name = 'TMD-HETRO',       sound = 'OISS_SSA_VEHAUD_BCSO_NEW_SIREN_CHARLES', set = 'OISS_SSA_VEHAUD_BCSO_NEW_SOUNDSET' },
    { name = 'TMD-SWEEP',       sound = 'OISS_SSA_VEHAUD_BCSO_NEW_SIREN_DAVID',   set = 'OISS_SSA_VEHAUD_BCSO_NEW_SOUNDSET' },
    { name = 'TMD-ULTRA HI-LO', sound = 'OISS_SSA_VEHAUD_BCSO_NEW_SIREN_EDWARD',  set = 'OISS_SSA_VEHAUD_BCSO_NEW_SOUNDSET', mode = 'button' },

    -- Server-sided: SAHP bank
    { name = 'MCB-HORN',       sound = 'OISS_SSA_VEHAUD_SAHP_NEW_HORN',          set = 'OISS_SSA_VEHAUD_SAHP_NEW_SOUNDSET' },
    { name = 'MCB-WAIL',       sound = 'OISS_SSA_VEHAUD_SAHP_NEW_SIREN_ADAM',    set = 'OISS_SSA_VEHAUD_SAHP_NEW_SOUNDSET' },
    { name = 'MCB-YELP',       sound = 'OISS_SSA_VEHAUD_SAHP_NEW_SIREN_BOY',     set = 'OISS_SSA_VEHAUD_SAHP_NEW_SOUNDSET' },
    { name = 'MCB-HYPER-YELP', sound = 'OISS_SSA_VEHAUD_SAHP_NEW_SIREN_CHARLES', set = 'OISS_SSA_VEHAUD_SAHP_NEW_SOUNDSET' },
    { name = 'MCB-SWEEP3',     sound = 'OISS_SSA_VEHAUD_SAHP_NEW_SIREN_DAVID',   set = 'OISS_SSA_VEHAUD_SAHP_NEW_SOUNDSET' },
    { name = 'MCB-HYPERLO',    sound = 'OISS_SSA_VEHAUD_SAHP_NEW_SIREN_EDWARD',  set = 'OISS_SSA_VEHAUD_SAHP_NEW_SOUNDSET', mode = 'button' },

    -- Server-sided: FIB bank
    { name = 'CGOLD-HORN',     sound = 'OISS_SSA_VEHAUD_FIB_NEW_HORN',          set = 'OISS_SSA_VEHAUD_FIB_NEW_SOUNDSET' },
    { name = 'CGOLD-WAIL',     sound = 'OISS_SSA_VEHAUD_FIB_NEW_SIREN_ADAM',    set = 'OISS_SSA_VEHAUD_FIB_NEW_SOUNDSET' },
    { name = 'CGOLD-YELP',     sound = 'OISS_SSA_VEHAUD_FIB_NEW_SIREN_BOY',     set = 'OISS_SSA_VEHAUD_FIB_NEW_SOUNDSET' },
    { name = 'CGOLD-PRIORITY', sound = 'OISS_SSA_VEHAUD_FIB_NEW_SIREN_CHARLES', set = 'OISS_SSA_VEHAUD_FIB_NEW_SOUNDSET' },
    { name = 'CGOLD-SWEEP',    sound = 'OISS_SSA_VEHAUD_FIB_NEW_SIREN_DAVID',   set = 'OISS_SSA_VEHAUD_FIB_NEW_SOUNDSET' },
    { name = 'CGOLD-SWEEP3',   sound = 'OISS_SSA_VEHAUD_FIB_NEW_SIREN_EDWARD',  set = 'OISS_SSA_VEHAUD_FIB_NEW_SOUNDSET' },

    -- Server-sided: US electronic bank (Easzy, CC BY 4.0)
    { name = 'US-WAIL',   sound = 'BLAZE_US_ELECTRONIC_WAIL',   set = 'BLAZE_US_ELECTRONIC_SOUNDSET' },
    { name = 'US-YELP',   sound = 'BLAZE_US_ELECTRONIC_YELP',   set = 'BLAZE_US_ELECTRONIC_SOUNDSET' },
    { name = 'US-HILO',   sound = 'BLAZE_US_ELECTRONIC_HILO',   set = 'BLAZE_US_ELECTRONIC_SOUNDSET' },
    { name = 'US-PHASER', sound = 'BLAZE_US_ELECTRONIC_PHASER', set = 'BLAZE_US_ELECTRONIC_SOUNDSET' },
}

---------------------------------------------------------------------------------------------------
-- SIREN PACKS: the tones a vehicle gets, in order.
--   The FIRST tone is the air horn (E). The rest are the siren tones (R cycles them, 1-0 jumps to them).
--   'default' is used by every emergency vehicle that is not listed in Config.Vehicles.
---------------------------------------------------------------------------------------------------
Config.SirenPacks = {
    default    = { 'Airhorn', 'Wail', 'Yelp', 'Priority' },
    state      = { '295-HORN', '295-WAIL', '295-YELP', '295-PIERCER', '295-SWEEP', '295-HETRO' },
    sheriff    = { 'FS-HORN', 'FS-WAIL', 'FS-YELP', 'FS-PRIORITY', '295-SWEEP', '295-HETRO' },
    lspd       = { '295-HORN', 'FS-WAIL', 'FS-YELP', 'FS-PRIORITY', '295-WAIL' },
    police     = { '295-HORN', '295-WAIL', 'TMD-WAIL', 'TMD-YELP', '295-PIERCER', 'CGOLD-SWEEP' },
    fire_car   = { 'TMD-HORN', 'TMD-WAIL', 'TMD-YELP', 'TMD-ULTRA HI-LO', 'CGOLD-SWEEP', 'TMD-SWEEP' },
    fire_brush = { 'CGOLD-HORN', 'TMD-WAIL', 'TMD-YELP', 'TMD-ULTRA HI-LO', 'CGOLD-SWEEP', 'TMD-SWEEP' },
    fire_truck = { 'CGOLD-HORN', 'CGOLD-WAIL', 'TMD-WAIL', 'CGOLD-YELP', 'CGOLD-PRIORITY', 'CGOLD-SWEEP' },
    fire_old   = { 'FS-HORN', 'TMD-WAIL', 'CGOLD-YELP', 'TMD-ULTRA HI-LO', 'TMD-SWEEP' },
    ems        = { 'TMD-HORN', 'TMD-WAIL', 'TMD-YELP', 'TMD-ULTRA HI-LO', 'CGOLD-SWEEP', 'TMD-SWEEP' },
    us_electronic = { '295-HORN', 'US-WAIL', 'US-YELP', 'US-PHASER', 'US-HILO' },
}

---------------------------------------------------------------------------------------------------
-- VEHICLES: which pack each vehicle uses.  pack = { 'spawnname', 'spawnname', ... }
--   Spawn names, any case. A '#' matches any digits (e.g. 'police#' = police, police2, police3, ...).
---------------------------------------------------------------------------------------------------
Config.Vehicles = {
    -- Examples with GTA's own emergency vehicles: each department gets its own siren pack.
    -- Replace these with your vehicles' spawn names. Tip: put your server's list in a file called
    -- vehicles.local.lua (Config.Vehicles = { ... }); it replaces this list and is never pushed to git.
    lspd = {    -- Los Santos Police: Stanier, Buffalo, Interceptor, unmarked Stanier, bike, transporter
        'police', 'police2', 'police3', 'police4', 'policeb', 'policet',
    },
    sheriff = { -- Los Santos / Blaine County Sheriff: Stanier, Granger, old Rancher and Esperanto
        'sheriff', 'sheriff2', 'policeold1', 'policeold2',
    },
    state = {   -- San Andreas Park Ranger (use this pack for highway / state patrol cars)
        'pranger',
    },
    police = {  -- FIB and NOOSE: unmarked Buffalo and Granger, riot vans
        'fbi', 'fbi2', 'riot', 'riot2',
    },
    fire_truck = { 'firetruk' },
    ems        = { 'ambulance', 'lguard' },
}

---------------------------------------------------------------------------------------------------
-- AUDIO BANKS loaded for the server-sided sirens (only change this if you add your own .awc banks)
---------------------------------------------------------------------------------------------------
Config.AudioBanks = {
    'DLC_SERVERSIDEAUDIO\\OISS_SSA_VEHAUD_LSPD_NEW',
    'DLC_SERVERSIDEAUDIO\\OISS_SSA_VEHAUD_LSSD_NEW',
    'DLC_SERVERSIDEAUDIO\\OISS_SSA_VEHAUD_BCSO_NEW',
    'DLC_SERVERSIDEAUDIO\\OISS_SSA_VEHAUD_SAHP_NEW',
    'DLC_SERVERSIDEAUDIO\\OISS_SSA_VEHAUD_FIB_NEW',
    'DLC_SERVERSIDEAUDIO\\BLAZE_US_ELECTRONIC',
}
