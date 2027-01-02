fx_version 'cerulean'
game 'gta5'
name 'rsg-gangs'
author 'RexShack'
version '1.2.2'
repository 'https://github.com/Rexshack-FiveM/rsg-gangs'
description 'RSG gangs for FiveM for GTA V Enhanced: player gangs with ranks, a bank and a stash, that fight each other and the NPC gangs for territory'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua', 'shared/zones.lua' }
client_scripts { 'client/main.lua', 'client/page.lua', 'client/fights.lua', 'client/raids.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', '@rsg-core/shared/economy.lua', 'server/main.lua', 'server/turf.lua', 'server/gang.lua', 'server/fights.lua', 'server/raids.lua', 'server/staff.lua' }
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json' }
dependencies { 'rsg-core', 'rsg-inventory', 'oxmysql' }
