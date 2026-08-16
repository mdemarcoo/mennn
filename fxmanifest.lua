fx_version 'cerulean'
game 'gta5'

author 'VintagePVP'
description 'Vintage Matches — Matchmaking competitivo PvP (1v1, 2v2, 3v3, 4v4)'
version '1.0.0'
lua54 'yes'

shared_script 'config.lua'

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
    'server/db.lua',
    'server/discord.lua',
    'server/framework.lua',
    'server/logging.lua',
    'server/admin.lua',
    'server/matches.lua',
}

client_scripts {
    'client/main.lua',
    'client/spectate.lua',
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/css/style.css',
    'web/js/app.js',
}

server_export 'IsPlayerInMatch'
server_export 'GetMatchInfo'
