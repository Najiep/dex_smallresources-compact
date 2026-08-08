fx_version 'cerulean'
game 'gta5'

author 'Dex'
description 'Database-backed compact ESX status and stress modules'
version '1.0.0'

shared_scripts {
    '@es_extended/imports.lua',
    'config/bootstrap.lua',
    'shared/utils.lua',
    'modules/status/schema.lua',
    'modules/stress/schema.lua'
}

client_scripts {
    'core/client/runtime.lua',
    'core/client/admin.lua',
    'modules/status/status.lua',
    'modules/status/client.lua',
    'modules/stress/client/sources.lua',
    'modules/stress/client/effects.lua',
    'modules/stress/client/compatibility.lua',
    'modules/stress/client.lua'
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
    'es_extended',
    'oxmysql'
}

provide 'esx_status'
