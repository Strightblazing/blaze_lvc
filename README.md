# Blaze LVC

A siren and emergency-light controller for FiveM with **server-sided sirens built in** and **real sync**:
every player near an emergency vehicle hears the same siren and sees the same lights, including players
who join late or drive up while a siren is already running.

It combines and replaces:

- **Luxart Vehicle Control** (`lvc`) by Lt.Caine, Faction and TrevorBarns: the siren box, menu, HUD and plugins
- **Server Sided Sounds and Sirens** (`SSSirens`) by OISS, siren audio by july.exe (julygee): the custom siren audio banks

## Install

1. Put `blaze_lvc` in your resources and `ensure blaze_lvc` (after `ox_lib`).
2. **Remove `lvc` and `SSSirens`** (move them to `[disabled]`). Blaze LVC warns in the console if they're still running.
3. Open `config.lua`, list your vehicles under a siren pack, and restart. Mistakes (unknown tone or pack names)
   are printed in the server console when the resource starts.

Requires OneSync (on by default for Qbox / QBCore / ESX servers).

Needs **ox_lib**. Notifications, text input and the `/lvcsetup` menus use **Wasabi UIKit** (`wasabi_uikit`) when it's running and ox_lib otherwise (`Config.UI = 'auto' | 'wasabi' | 'ox'`). The siren menu uses ox_lib, or **lation_ui** when it's running.

## Setting up vehicles

Everything is in `config.lua`. The usual job is one list:

```lua
Config.Vehicles = {
    lspd    = { 'police', 'police2', 'police3', 'police4' },
    sheriff = { 'sheriff', 'sheriff2' },
    ems     = { 'ambulance' },
}
```

- Use **spawn names** (what you type in `/car`), in any case. A `#` matches any digits (`'police#'` = police, police2, police3, ...).
- Any emergency vehicle you don't list uses `Config.SirenPacks.default`.
- Keep your server's own list out of git: put `Config.Vehicles = { ... }` in a file called `vehicles.local.lua`
  next to `config.lua`. It replaces the list in `config.lua`, and `*.local.lua` files are never committed.
- A **siren pack** is a list of tone names. The first tone is the air horn and the rest are the sirens.
- To add a new tone, add it to the **end** of `Config.Tones` and use its name in a pack.

## Using your own siren sound

The included audio has 30 siren sounds in 5 files (LSPD, LSSD, BCSO, SAHP and FIB, 6 each), plus 4 US electronic
sirens (`US-WAIL`, `US-YELP`, `US-HILO`, `US-PHASER`, used by the `us_electronic` pack), and all of them are
already in `Config.Tones`. To use a sound of your own, swap it in place of one you don't use:

1. Get [OpenIV](https://openiv.com) and turn on **Edit mode**.
2. Pick a sound to give up, for example `295-SWEEP` in `Config.Tones`. Its sound name
   `OISS_SSA_VEHAUD_LSPD_NEW_SIREN_DAVID` tells you the file (`lspd_new`) and the entry (`siren_david`).
3. In OpenIV, open `blaze_lvc/dlc_serversideaudio/oiss_ssa_vehaud_lspd_new.awc`.
4. Right-click the `siren_david` entry, choose **Replace**, and pick your sound (a **WAV**, mono, 16-bit, that loops
   cleanly). Keep each `.awc` file small: around 4 MB is known to work.
5. Save. In `config.lua`, rename that tone (e.g. `name = 'My Wail'`) and leave `sound` and `set` as they are.
6. Restart the server. Players may need to reconnect to download the new file.

Adding extra sounds on top of the 30, rather than swapping one, means editing `data/serversideaudio_sounds.dat54.rel`
(for example with CodeWalker). That's advanced and not covered here.

## Controls

| Key | Action |
| --- | --- |
| O | Siren menu |
| Q | Emergency lights on/off |
| Left Alt | Siren on/off |
| R | Cycle siren tone (hold for manual) |
| E | Air horn |
| Up arrow | Second siren (powercall) |
| 1 – 0 | Jump to a tone |
| - / = | Left / right indicator |
| Hold Backspace | Hazards |

Players can rebind these in **Settings > Key Bindings > FiveM**.

## How the sync works

The driver's changes happen instantly on their screen. Only what changed is sent to the server, which checks
the sender is that vehicle's driver and stores it in the vehicle's state bag (`blvc_siren`, `blvc_pwr`,
`blvc_air`, `blvc_lights`, `blvc_ind`, `blvc_tkd`). FiveM sends that to everyone near the vehicle. Each client
plays the siren itself, mutes GTA's stock siren, and starts or stops sounds as vehicles come into and out of
range (`Config.Sync.distance`).

The old LVC sent every driver's full state to every player on a timer. That traffic is gone.

## Debug mode

Set `Config.Debug = true`, or switch it live with `/lvcdebug` (in game, prints to F8) and `lvcserverdebug`
(server console). Example output:

```
[Blaze LVC] Got in AMBULANCE [plate 12ABC345] (you): profile "ambulance", tones: horn TMD-HORN, TMD-WAIL, TMD-YELP, ...
[Blaze LVC] AMBULANCE [plate 12ABC345] (you) siren: playing TMD-WAIL (#28)  sound=OISS_SSA_VEHAUD_BCSO_NEW_SIREN_ADAM  set=OISS_SSA_VEHAUD_BCSO_NEW_SOUNDSET
[Blaze LVC] Sent AMBULANCE [plate 12ABC345] (you) -> lights: on, siren: TMD-WAIL (#28)
[Blaze LVC] In range: FIRETRUK [plate 46FIRE01] (driver: Sam #3) -> lights: on, siren: CGOLD-WAIL (#40)
[blaze_lvc] Sam (#3) vehicle [plate 46FIRE01, net 512] -> horn/manual: CGOLD-HORN (#39)
[blaze_lvc] Rejected from Alex (#7): not the driver of vehicle [plate 46FIRE01, net 512].
```

## Extra features (all in `config.lua`)

| Feature | Config | Default |
| --- | --- | --- |
| NPC traffic pulls to the right for a running siren; cross traffic stops | `Config.PullOver` | on |
| In-game siren setup: `/lvcsetup`, preview packs and tones, assign a pack to one car or a whole vehicle pack, build your own pack, no restart | `Config.Setup` | on (admins) |
| Lights: light buttons on numpad 1-9, stages, park / brake / reverse / horn / door / indicator extras, reads `ulc.lua` files | `Config.Lights` | on (only vehicles with a setup) |
| Quieter siren inside the cab (experimental) | `Config.CabVolume` | off |
| Duty blips for on-duty police / sheriff / EMS / fire (qbx_core, qb-core, es_extended) | `Config.DutyBlips` | off |
| Events for other scripts | `Config.Hooks` | on |
| Your own HUD (element_hud or any HUD export) hides with the siren menu and shows during HUD move mode | `Config.PlayerHud` | on |

`/lvcsetup` needs an ace, e.g. `add_ace group.admin command.lvcsetup allow` in `server.cfg`. Assignments made in
game are saved to `saved_assignments.json` and win over `Config.Vehicles`.

**Build your own siren pack** in `/lvcsetup` > *Build a siren pack*: name it, then add tones one by one from every
tone in the game (any department, each one shows whose sounds it is and which packs use it). Preview a tone before
adding it. The first tone is the air horn, the rest are the sirens in the order you add them. Play the pack in order,
then save it, or save and use it for the vehicle you sit in. Packs built in game are saved to `saved_packs.json`,
show up under *Choose a siren pack*, and can be edited or deleted there.

**Vehicle list**: `/lvcsetup` > *Vehicle list* (or `/lvcsetup` on foot) shows every vehicle on the server, grouped by
the resource it comes from, so each vehicle pack you installed is one folder. Vehicles are found in the
`vehicles.meta` files of your running resources and in the vehicle list of qbx_core / qb-core; base game cars from
that list show up under groups like *Qbox: Emergency* (turn either source off with `Config.Setup.scanMeta` /
`scanFramework`). Open a vehicle pack and *Set preset for the whole pack* to give every car in it the same siren
pack, or open one car and *Choose preset for this car*. A car's own preset wins: its own > its vehicle pack's >
`Config.Vehicles` > `default`. Whole-pack presets are saved to `saved_groups.json`. After adding or restarting a
vehicle pack, use *Search resources again*. You can search by spawn name or label, and switch between emergency
vehicles only (the default) and all vehicles. Drivers don't switch presets: each car has one.

To tweak an existing pack (even one from `config.lua`, like `lspd`), pick *Start from an existing pack* in the builder.
Preview the packs there, then *Start from this pack* copies its tones in. Under *Edit the tones*, pick any tone to
*Swap for another sound* (same list, with previews), move it up or down, or remove it. Give it a new name and save.

## Lights

For vehicles whose lights are built on extras (sirens parented to extras). Blaze LVC switches those extras:

- **Buttons** on numpad 1-9 toggle an extra (plus `linkedExtras` with it, `oppositeExtras` the other way, and
  `offExtras` off). They show at the bottom of the screen in green, blue, red or amber. A button with
  `requiredExtras` only shows while those extras are on. `repair = true` lets switching it repair the vehicle.
- **Stages**: numpad 0 cycles, numpad + / - go up and down through every light button the vehicle shows (one on at a
  time, then off); `cycleAllButtons = false` steps only through the setup's `stages.stageKeys`.
  Going up from off switches the emergency lights on, going back to off switches them off
  (`Config.Lights.stagesControlLights`). `defaultStages` switches buttons on or off when the lights come on.
- **Automatic**: park pattern (lights on and stopped, with `useSync` to restart nearby parked vehicles' flash
  patterns together), brakes, reverse (stays on a few seconds after stopping), horn, doors (driver side,
  passenger side, trunk), indicators and steady burn / cruise lights (always, or at night). Each one switches its
  extras on or off while it applies, then they go back to what the buttons set.

Only vehicles with a setup are touched. A setup comes from `Config.Lights.vehicles` (by spawn name) or from the
`ulc.lua` file many vehicle packs ship, which Blaze LVC reads from every running resource (turn off with
`readUlcFiles = false`). Your own setup in `config.lua` wins. The format is the same as `ulc.lua`, so a block can be
copied over; `config.lua` has an example of every option. Players can rebind every key in GTA's settings >
Key Bindings > FiveM, where they are named *Blaze LVC ULC: ...*; the Blaze LVC menu > *ULC keybinds* lists every light
key and what it is bound to right now. The light buttons bar moves and resizes in the HUD Move Mode (drag it, mouse wheel over it to resize),
like the siren box; each player's layout is saved. `exports.blaze_lvc:GetLightSetup(vehicle)` returns the setup a vehicle uses.

This replaces LVC's old Extra Integration and Extra Controls plugins and the old `Config.LightStages`.

## Other resources

- `exports.blaze_lvc:SetHudHidden(true|false)` hides the siren box for a while (e.g. while customising a vehicle).
- `exports.blaze_lvc:GetVehicleState(veh)`, `IsCode3(veh)`, `GetToneName(id)`.
- Client event `blaze_lvc:stateChanged` `(vehicle, key, value, isMine)` whenever a vehicle's siren, lights,
  horn, indicators, takedowns or stage change.
- Server event `blaze_lvc:server:stateChanged` `(src, vehicle, applied)` after the server accepts a change.
- `Config.Hooks.legacyLvcEvent = true` also fires LVC's old `lvc:UpdateThirdParty` event for older scripts.
- Other scripts can read a vehicle's siren from its state bag, e.g. `Entity(veh).state.blvc_siren` (tone id, 0 = off).

## Credits and licence

Based on [Luxart Vehicle Control](https://github.com/TrevorBarns/luxart-vehicle-control) (GPL-3.0) by Lt.Caine,
Faction (ELS clicks) and TrevorBarns. Siren audio by **july.exe** (julygee), packaged as
[Server Sided Sounds and Sirens](https://github.com/fk-1997/Server-Sided-Sounds-and-Sirens) by OISS
(`IDTABLE.md` lists every sound name in the full SSSirens pack; Blaze LVC includes the five `_new` sets). Locale helper from QBCore (GPL-3.0).
The Lights feature is Blaze LVC's own code; it reads the `ulc.lua` vehicle setup format of
[Ultimate Lighting Controller](https://github.com/Flohhhhh/ultimate-lighting-controller) so those vehicles work as they are.

US electronic sirens (`dlc_serversideaudio/blaze_us_electronic.awc`) by **Easzy**, licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), from the Freesound pack
[Emergency sirens: France, Germany, USA](https://freesound.org/people/Easzy/packs/46857/):
[wail](https://freesound.org/people/Easzy/sounds/883020/), [yelp](https://freesound.org/people/Easzy/sounds/883022/),
[hi-lo](https://freesound.org/people/Easzy/sounds/883016/) and [phaser](https://freesound.org/people/Easzy/sounds/883018/).
Changes: converted to 44.1 kHz 16-bit and raised in level (with a limiter) to match the other sirens. Easzy built
them from a recording by Joseph Sardin ([BigSoundBank](https://bigsoundbank.com), CC0), credited as a courtesy.
These four sounds stay under CC BY 4.0, not GPL-3.0.

Blaze LVC is released under GPL-3.0, like LVC (the Easzy siren sounds above keep their CC BY 4.0 licence).
