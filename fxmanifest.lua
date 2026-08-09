fx_version 'cerulean'
game 'gta5'

author 'Dex'
description 'Database-backed compact ESX status, stress and optimized World Control modules'
version '1.6.0'

shared_scripts {
    '@ox_lib/init.lua',
    '@es_extended/imports.lua',
    'config/bootstrap.lua',
    'shared/utils.lua',
    'modules/status/schema.lua',
    'modules/stress/schema.lua',
    'modules/world/schema.lua'
}

client_scripts {
    'core/client/runtime.lua',
    'core/client/admin.lua',
    'modules/status/status.lua',
    'modules/status/client.lua',
    'modules/status/needs.lua',
    'modules/status/compatibility.lua',
    'modules/stress/client/sources.lua',
    'modules/stress/client/effects.lua',
    'modules/stress/client.lua',
    'modules/world/frame.lua',
    'modules/world/components/density.lua',
    'modules/world/components/hud.lua',
    'modules/world/components/controls.lua',
    'modules/world/components/reticle.lua',
    'modules/world/components/services.lua',
    'modules/world/components/ambiance.lua',
    'modules/world/components/wanted.lua',
    'modules/world/components/pickups.lua',
    'modules/world/components/npc_weapon_drops.lua',
    'modules/world/client.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'core/server/config_repository.lua',
    'core/server/module_manager.lua',
    'core/server/admin.lua',
    'modules/status/server.lua',
    'modules/stress/server.lua',
    'core/server/main.lua'
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/app.css',
    'web/app.js'
}

dependencies {
    'ox_lib',
    'es_extended',
    'oxmysql'
}

provide 'esx_status'
