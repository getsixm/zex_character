-- Where the characters are kept. With zexframework: in its table, and only there.
-- Without it: in the table zex_character.
--   identity  { firstname, lastname, dateofbirth, sex }, or nil
--   look      { model = '0x…', outfit = 'PIECE PIECE …', body = { belly_fat = 20 } }, or nil
local ready, hasOld = false, false

function SetupStorage()
  if not WithZex then
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS zex_character (
      identifier VARCHAR(64) NOT NULL PRIMARY KEY,
      firstname VARCHAR(64) NOT NULL DEFAULT '', lastname VARCHAR(64) NOT NULL DEFAULT '',
      dateofbirth VARCHAR(10) NOT NULL DEFAULT '', sex VARCHAR(1) NOT NULL DEFAULT 'm',
      skin LONGTEXT NULL
    ) DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci]])
    MySQL.align({ 'zex_character' })
  end
  hasOld = (tonumber(MySQL.scalar.await([[SELECT COUNT(*) FROM information_schema.TABLES
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'sixm_personnages']])) or 0) > 0
  ready = true
end

-- The characters made with 6m-perso are taken over the first time their player joins. Its table is only read.
local ZONES = { poitrine = 'chest', ventre = 'belly', hanches = 'hips', jambes = 'legs', bras = 'arms', dos = 'upper_back' }
local KINDS = { graisse = 'fat', muscle = 'muscle' }
local function oldLook(src)
  local row = hasOld and MySQL.single.await('SELECT modele, tenue, corps FROM sixm_personnages WHERE identifiant = ?', { Identifier(src) })
  if not row then return nil end
  local body = {}
  for zone, kind, value in tostring(row.corps or ''):gmatch('(%a+)_(%a+)=(%-?%d+)') do
    if ZONES[zone] and KINDS[kind] then body[ZONES[zone] .. '_' .. KINDS[kind]] = tonumber(value) end
  end
  return CheckLook({ model = row.modele, outfit = row.tenue or '', body = body }, nil, row.modele)
end

-- Returns true, the identity, the look. false: the character cannot be read now.
-- A fourth value, without a look: an old character kept without clothes. The player starts from it and dresses it.
-- ms: how long to wait for the database and for zexframework.
function ReadCharacter(src, ms)
  local limit = GetGameTimer() + (ms or 60000)
  local player
  while not ready or WithZex and not player do
    if GetGameTimer() > limit or not GetPlayerName(src) then return false end
    player = ready and WithZex and exports.zexframework:GetPlayer(src) or nil
    if not player then Wait(250) end
  end
  local identity, look
  if WithZex then
    identity, look = player.getIdentity(), player.getSkin()
  else
    local id = Identifier(src)
    if not id then return false end
    local row = MySQL.single.await('SELECT * FROM zex_character WHERE identifier = ?', { id })
    identity = row and row.dateofbirth ~= '' and { firstname = row.firstname, lastname = row.lastname, dateofbirth = row.dateofbirth, sex = row.sex } or nil
    look = row and row.skin and json.decode(row.skin) or nil
  end
  if type(look) ~= 'table' or not look.model then
    look = oldLook(src)
    if look and look.outfit == '' then return true, identity, nil, look end
    if look then SaveLook(src, look) end
  end
  return true, identity, look
end

local function write(src, sql, values)
  local id = Identifier(src)
  if not id then return false end
  table.insert(values, 1, id)
  local ok, problem = pcall(MySQL.update.await, sql, values)
  if not ok then print(('^1zex_character: %s^7'):format(tostring(problem))) end
  return ok
end

function SaveIdentity(src, i)
  if WithZex then
    local player = exports.zexframework:GetPlayer(src)
    return player ~= nil and player.setIdentity(i) == true
  end
  return write(src, [[INSERT INTO zex_character (identifier, firstname, lastname, dateofbirth, sex) VALUES (?, ?, ?, ?, ?)
    ON DUPLICATE KEY UPDATE firstname = VALUES(firstname), lastname = VALUES(lastname), dateofbirth = VALUES(dateofbirth), sex = VALUES(sex)]],
    { i.firstname, i.lastname, i.dateofbirth, i.sex })
end

function SaveLook(src, look)
  if WithZex then
    local player = exports.zexframework:GetPlayer(src)
    return player ~= nil and player.setSkin(look) == true
  end
  return write(src, 'INSERT INTO zex_character (identifier, skin) VALUES (?, ?) ON DUPLICATE KEY UPDATE skin = VALUES(skin)', { json.encode(look) })
end
