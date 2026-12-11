fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'blaze_lvc'
author 'Blaze (based on Luxart Vehicle Control by Lt.Caine, Faction and TrevorBarns; siren audio by july.exe (julygee), packaged by OISS; US electronic sirens by Easzy, CC BY 4.0)'
description 'Blaze LVC: siren / emergency light controller with built-in server-sided sirens, synced for every player.'
version '1.1.0'
license 'GPL-3.0'

dependencies {
	'ox_lib'
}

ui_page 'UI/html/index.html'

files {
	'UI/html/index.html',
	'UI/html/lvc.js',
	'UI/html/style.css',
	'UI/sounds/*.ogg',
	'UI/sounds/**/*.ogg',
	'UI/textures/**/*.png',
	'UI/textures/**/*.gif',
	'PLUGINS/**/*.json',

	-- server-sided siren audio (formerly the SSSirens resource)
	'dlc_serversideaudio/oiss_ssa_vehaud_lspd_new.awc',
	'dlc_serversideaudio/oiss_ssa_vehaud_lssd_new.awc',
	'dlc_serversideaudio/oiss_ssa_vehaud_bcso_new.awc',
	'dlc_serversideaudio/oiss_ssa_vehaud_sahp_new.awc',
	'dlc_serversideaudio/oiss_ssa_vehaud_fib_new.awc',
	'data/serversideaudio_sounds.dat54.nametable',
	'data/serversideaudio_sounds.dat54.rel',

	-- US electronic sirens by Easzy (CC BY 4.0)
	'dlc_serversideaudio/blaze_us_electronic.awc',
	'data/blaze_sirens_sounds.dat54.nametable',
	'data/blaze_sirens_sounds.dat54.rel',
}

data_file 'AUDIO_WAVEPACK' 'dlc_serversideaudio'
data_file 'AUDIO_SOUNDDATA' 'data/serversideaudio_sounds.dat'
data_file 'AUDIO_SOUNDDATA' 'data/blaze_sirens_sounds.dat'

shared_scripts {
	'@ox_lib/init.lua',
	'config.lua',
	'*.local.lua',	-- your own lists (e.g. vehicles.local.lua), never pushed to git
	'shared/loader.lua',
}

client_scripts {
	'UI/cl_locale.lua',
	'UI/locale/en.lua',	-- language file (en / de)
	'UI/cl_ui.lua',
	'UTIL/cl_lvc.lua',
	'UTIL/cl_storage.lua',
	'UTIL/cl_utils.lua',
	'UTIL/cl_sync.lua',
	'UTIL/cl_lights.lua',
	'UTIL/cl_pullover.lua',
	'UTIL/cl_blips.lua',
	'UI/cl_audio.lua',
	'UI/cl_hud.lua',
	'UI/cl_menu.lua',
	'UI/cl_setup.lua',
	'PLUGINS/cl_plugins.lua',
	'PLUGINS/**/SETTINGS.lua',
	'PLUGINS/**/cl_*.lua',
}

server_scripts {
	'bridge/sv_framework.lua',
	'UTIL/sv_lvc.lua',
	'UTIL/sv_vehicles.lua',
	'UTIL/sv_lights.lua',
	'UTIL/sv_setup.lua',
	'UTIL/sv_blips.lua',
}
