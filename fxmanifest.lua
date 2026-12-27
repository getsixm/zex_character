-- zex_character: the character of each player. Works with zexframework, or alone with the database.
fx_version 'cerulean'
game 'gta6'
lua54 'yes'

name 'zex_character'
description 'Creating the character: identity, person, build, clothes. Kept in the database'
version '0.8.1'

dependency 'zex_sql'
zex_version '0.7'

shared_scripts { 'config.lua', 'defaults.lua', 'people.lua', 'proven.lua' }
server_scripts { '@zex_sql/lib/MySQL.lua', 'english.lua', 'zex.lua', 'check.lua', 'places.lua', 'fits.lua', 'more_fits.lua', 'storage.lua', 'server.lua', 'undress_server.lua', 'fallen_server.lua', 'photo_plan.lua', 'photos_server.lua' }
client_scripts { 'places.lua', 'fits.lua', 'more_fits.lua', 'heads.lua', 'face_parts.lua', 'tints.lua', 'removed.lua', 'look.lua', 'survey.lua', 'photos.lua', 'undress.lua', 'client.lua' }

ui_page 'page/index.html'
files { 'page/index.html', 'page/*.css', 'page/*.js', 'page/fonts/*', 'proven*.txt' }
