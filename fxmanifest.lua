shared_script "@anticheat/ep.lua"
shared_script "@anticheat/ghosthook.lua"
client_script "@anticheat/ghosthook.js"

fx_version 'cerulean'
game 'gta5'
lua54 'yes'

author ''
description 'Medical Insurance Script'
version 'v2.0.3'

shared_script 'config.lua'
client_script 'client/*'
server_script {
    '@oxmysql/lib/MySQL.lua',
    'server/*'
}

shared_script '@ox_lib/init.lua'

ui_page 'web/build/index.html'

files {
    'locales/*.json',
    'web/build/index.html',
    'web/build/assets/*.js',
    'web/build/assets/*.css',
    'web/image/*.png',
}

dependencies {
    'ox_lib',
    'oxmysql'
}
