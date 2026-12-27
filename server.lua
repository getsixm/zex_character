-- The server decides: who may create, what is accepted, what is kept. The game only asks.
-- sessions[player] = what they may do now:
--   identity, character  the steps they may do        first  they have no character: it cannot be canceled
--   save                 false: nothing is kept       new    the identity given in this session
--   shop                 'clothes' or 'hair': the screen of a store. The person and the body stay
--   late                 their first character, made later: the screen could not be shown when they joined
local sessions = {}
local later = {}   -- [player] = true: in the world with a temporary character, nothing is kept
local plain = {}   -- [player] = the model of the person they entered with, as theirs did not come: nothing of it is ever kept
function IsPlain(src) return plain[src] ~= nil end
AddEventHandler('playerDropped', function() sessions[tonumber(source)], later[tonumber(source)], plain[tonumber(source)] = nil, nil, nil end)

function IsOnScreen(src) return sessions[src] ~= nil end   -- for photos_server.lua

local function fullName(i) return i and ('%s %s'):format(i.firstname, i.lastname) or '' end

Calls = {}   -- also those of photos_server.lua

-- The game of a player has just started (or this resource has): their character, and what is missing.
-- It always gets an answer. A database that says nothing is never "no character": nothing is created then.
-- alive: the database is only slow, it is worth asking again.
function Calls.load(src)
  local alive = false
  CreateThread(function() alive = GetResourceState('zex_sql') == 'started' and exports.zex_sql:GetState() == 'ok' end)
  local read, ok, identity, look, draft = pcall(ReadCharacter, src, 15000)
  if not read then print(('^1zex_character: %s^7'):format(tostring(ok))) end
  if not read or not ok then return { error = 'database', alive = alive, text = T('arrival_database') } end
  local step = not identity and 'identity' or not look and 'character' or nil
  later[src], plain[src] = nil, nil
  if not step then ComeBack(src) end
  sessions[src] = step and { identity = not identity, character = true, save = true, first = true } or nil
  local start = not WithZex and not look and not draft and Config.Start or nil
  if start then ZexM.AllowPlayerTeleport(src, start.x, start.y, start.z) end
  if look or draft then print(('zex_character: %s (%d): clothes given back at the arrival: %s'):format(GetPlayerName(src) or '?', src, tostring((look or draft).outfit or ''):sub(1, 900))) end
  return { words = Words(), lang = Language(), rules = Rules, zex = WithZex, look = look or draft, start = start,
    step = step, first = step and true or nil, identity = identity, name = fullName(identity) }
end

function Calls.arrived(src) NoteArrival(src) end

-- Their game says that their clothes did not stay on. Only for the console: nothing kept changes.
function Calls.notBack(src, d)
  if type(d) ~= 'table' then return end
  local function clean(v, max) return tostring(v or ''):gsub('[%c^]', ' '):sub(1, max) end
  -- One line for each player let in without their character, and one when it comes: to count them.
  if d.person == true then
    if type(d.model) == 'string' then plain[src] = d.model:sub(1, 32):upper() end
    print(('^3zex_character: %s (%d): entered without their character: %s. What is kept does not change.^7'):format(GetPlayerName(src) or '?', src, clean(d.why, 200)))
    return true
  elseif d.back == true then
    plain[src] = nil
    print(('zex_character: %s (%d): their character is back'):format(GetPlayerName(src) or '?', src))
    return true
  end
  print(('^3zex_character: %s (%d): clothes %s, %s: %s (%s). What is kept does not change.^7'):format(GetPlayerName(src) or '?', src,
    d.when == 'saved' and 'just saved' or 'given back at the arrival', d.other == true and 'then changed by another resource' or 'not worn, the game took them off', clean(d.missing, 400), clean(d.why, 200)))
end

-- Returns { ok = true, identity, name }, or { field, text }: the field to correct and what is wrong.
function Calls.identity(src, d)
  local s = sessions[src]
  if not s or not s.identity or s.shop or type(d) ~= 'table' then return { text = T('wrong_request') } end
  local first, why1 = CheckName(d.firstname, T('firstname'))
  if not first then return { field = 'firstname', text = why1 } end
  local last, why2 = CheckName(d.lastname, T('lastname'))
  if not last then return { field = 'lastname', text = why2 } end
  local date, why3 = CheckDate(d.day, d.month, d.year)
  if not date then return { field = 'date', text = why3 } end
  if d.sex ~= 'm' and d.sex ~= 'f' then return { field = 'sex', text = T('choose_sex') } end
  s.new = { firstname = first, lastname = last, dateofbirth = date, sex = d.sex }
  return { ok = true, identity = s.new, name = fullName(s.new) }
end

local function count(outfit)
  local n = 0
  for _ in tostring(outfit or ''):gmatch('%S+') do n = n + 1 end
  return n
end
-- One line in the console for each save: what came, what is kept, and why not. Config.Details adds the code of each piece.
local function note(src, d, kept, why)
  local sent = count(type(d) == 'table' and type(d.outfit) == 'string' and d.outfit or '')
  print(('%szex_character: %s (%d): clothes received: %d pieces, kept: %d, refused: %d%s'):format(why and '^3' or '', GetPlayerName(src) or '?', src,
    sent, kept, sent - kept, why and (' (%s)^7'):format(why) or ''))
  if kept > 0 and Config.Details then print(('zex_character: %s (%d): clothes written: %s'):format(GetPlayerName(src) or '?', src, tostring(d.outfit):gsub('[^%x ]', ''):sub(1, 900))) end
end

-- Identity and look are kept together, at the end: leaving in the middle changes nothing.
function Calls.finish(src, d)
  local s = sessions[src]
  if not s or not s.character then return { text = T('wrong_request') } end
  if IsTakingPhotos(src) then return { text = T('photos_running') } end   -- what they wear is not theirs
  local read, identity, old, draft = ReadCharacter(src)
  old = old or draft
  if not read then return { text = T('loading') } end
  identity = s.new or identity
  if not identity then return { text = T('wrong_request') } end
  local look, why, more = CheckLook(d, identity.sex, old and old.model)   -- more: what to tell them, or the pieces written twice
  if look and s.shop and look.model ~= (old and old.model) then look, why, more = nil, 'another person, in a store', nil end
  if not look then
    note(src, d, 0, why)
    return { text = more or T('wrong_request') }
  end
  if plain[src] and old and look.model ~= old.model and look.model:upper() == plain[src] then
    note(src, d, 0, 'this is the temporary person, theirs is still asked for')
    return { text = T('arrival_later') }
  end
  if s.shop then look.body = old.body or {} end
  KeepAside(look, old, d.left, d.leftUnder)
  if sessions[src] ~= s then return { text = T('wait') } end
  -- Clothes that are empty or half read never replace good ones.
  local empty = look.outfit == ''
  if s.save and (empty or d.partial) and old and (old.outfit or '') ~= '' then
    note(src, d, 0, ('the game had not read them all, the %d pieces kept before stay'):format(count(old.outfit)))
    return { text = T('clothes_not_read') }
  end
  -- A first character without clothes: said once. The second time it is kept, nobody stays stuck on this screen.
  if s.save and empty and not s.told then
    s.told = true
    note(src, d, 0, 'the game had not read them')
    return { text = T('clothes_not_read') }
  end
  if s.save then
    if s.new and not SaveIdentity(src, s.new) or not SaveLook(src, look) then
      note(src, d, 0, 'the server could not save')
      return { text = T('not_saved') }
    end
    note(src, d, count(look.outfit), empty and 'the game could not read them, only the person is kept' or more and 'the same piece written twice' or nil)
    if empty then Tell(src, T('clothes_not_read'), 'error') end
    print(('%s (%d): character kept: %s'):format(GetPlayerName(src) or '?', src, fullName(identity)))
  end
  sessions[src] = nil
  ComeBack(src)
  local first = s.first or s.late and s.save
  if s.save then later[src], plain[src] = nil, nil end
  if not first then Tell(src, T(s.save and 'changed' or 'test_over'), 'success') end
  if first then TriggerEvent('zex_character:created', src, identity) end
  if s.shop and s.save then TriggerEvent('zex_character:shop', src, s.shop) end
  return { ok = true, kept = s.save, off = look.off, under = look.under }
end

function Calls.cancel(src)
  if sessions[src] and not sessions[src].first then sessions[src] = nil end
end

-- The creation screen cannot be shown on their PC: they play, and /perso opens it later, wherever they are.
function Calls.later(src)
  if not sessions[src] or not sessions[src].first then return end
  sessions[src], later[src] = nil, true
  ComeBack(src)
  print(('^3%s (%d): their game could not show the creation screen; they play with a temporary character, nothing is kept^7'):format(GetPlayerName(src) or '?', src))
end

function OnFirstScreen(src) return sessions[src] ~= nil and sessions[src].screen == true end

-- The screen of a first creation opens or closes in their game. Only the server says who may be alone.
RegisterNetEvent('zex_character:alone', function(on)
  local src, s = source, sessions[source]
  if s then s.screen = on == true and s.first end
  if not s or not s.screen then return ComeBack(src) end
  SetTimeout(AloneIn(src), function() if sessions[src] == s and s.screen then GoAlone(src) end end)
end, { debit = 4 })

-- One question at a time for each player; "debit" is ZexM's own word: the most questions per second.
local busy = {}
AddEventHandler('playerDropped', function() busy[tonumber(source)] = nil end)
RegisterNetEvent('zex_character:ask', function(id, name, d)
  local src = source
  if math.type(id) ~= 'integer' or type(name) ~= 'string' or not Calls[name] then return end
  -- notBack only writes a line in the console: it waits for nothing, and is never lost while the database is slow to answer.
  local line = name == 'notBack'
  if busy[src] and not line then return end
  if not line then busy[src] = true end
  local ok, answer = pcall(Calls[name], src, d)
  if not line then busy[src] = nil end
  if not ok then print(('^1zex_character (%s): %s^7'):format(name, tostring(answer))) end
  TriggerClientEvent('zex_character:answer', src, id, ok and answer or nil)
end, { debit = 10 })

-- The commands --------------------------------------------------------------------------------------

-- Returns true if the screen was asked to their game, which can still refuse it.
local function open(src, session)
  if IsTakingPhotos(src) then Tell(src, T('photos_running'), 'error') return false end
  if sessions[src] or busy[src] then Tell(src, T('wait'), 'error') return false end
  busy[src] = true
  -- Never a character to make again because the database is off: the player has one, it only cannot be read.
  local off, done, ok, identity, look = DatabaseOff(), true, false, nil, nil
  if not off then done, ok, identity, look = pcall(ReadCharacter, src) end
  busy[src] = nil
  if off or not done then Tell(src, T('character_database'), 'error') return false end
  if not ok or session.shop and not (identity and look) then Tell(src, T('loading'), 'error') return false end
  sessions[src] = session
  session.identity = session.identity or not identity
  session.late = later[src]
  TriggerClientEvent('zex_character:open', src, { step = session.identity and 'identity' or 'character', identity = identity, name = fullName(identity), look = look, shop = session.shop,
    test = not session.save })
  return true
end

-- For your stores and hairdressers: exports.zex_character:OpenShop(source, 'clothes' or 'hair'). true: the screen opens.
-- When they save, TriggerEvent('zex_character:shop', source, kind): the moment to take the money.
local SHOPS = { clothes = true, hair = true }
exports('OpenShop', function(src, kind)
  src = tonumber(src)
  if not src or not GetPlayerName(src) or not SHOPS[kind] then return false end
  return open(src, { character = true, save = true, shop = kind })
end)

-- The player is dead, in a vehicle, or trying the pieces: their game refused to open.
RegisterNetEvent('zex_character:refused', function(why)
  local s = sessions[source]
  if s and not s.first then
    sessions[source] = nil
    if why == 'survey' then Tell(source, T('survey_running', Config.Survey.Command), 'error')
    elseif why == 'photos' then Tell(source, T('photos_running'), 'error')
    elseif why == 'wait' then Tell(source, T('wait'), 'error')
    else Tell(source, T('get_up'), 'error') end
  end
end, { debit = 2 })

function SetupCommands()
  local change, test, again, survey, photos = Config.Change, Config.Test, Config.Again, Config.Survey, Config.Photos
  if change.Enabled then
    Command(change.Command, 'everyone', function(src)
      if src == 0 then return end
      if DatabaseOff() then return Tell(src, T('character_database'), 'error') end
      local here, start, far = IsAtStart(src)
      if not here and not later[src] and not CanChangeAnywhere(src) then
        if not start then return Tell(src, T('loading'), 'error') end
        TriggerClientEvent('zex_character:where', src, start.x, start.y, start.z, T('arrival_point'))
        return Tell(src, T('only_at_start', far), 'error')
      end
      open(src, { character = true, save = true })
    end, T('help_change'))
  end
  if test.Enabled then
    Command(test.Command, test.Rank, function(src, args)
      local shop = args[1]
      if shop and not SHOPS[shop] then return false end
      if src ~= 0 then open(src, { identity = not shop, character = true, save = test.Save == true, shop = shop }) end
    end, T('help_test'), { { name = 'clothes | hair', optional = true } })
  end
  if again.Enabled and WithZex then
    Command(again.Command, again.Rank, function(_, args)
      open(args.player, { identity = true, character = true, save = true })
    end, T('help_again'), { { name = 'player', label = T('player'), type = 'player', self = true, act = 'any', optional = true } })
  end
  if survey and survey.Enabled then
    Command(survey.Command, survey.Rank, function(src)
      if src == 0 then return end
      if sessions[src] then return Tell(src, T('wait'), 'error') end
      if IsTakingPhotos(src) then return Tell(src, T('photos_running'), 'error') end
      TriggerClientEvent('zex_character:survey', src)
    end, T('help_survey'))
  end
  if photos and photos.Enabled then
    Command(photos.Command, photos.Rank, function(src, args)
      local what = args[1]
      if DatabaseOff() then return Tell(src, T('character_database'), 'error') end
      if what ~= 'export' and sessions[src] then return Tell(src, T('wait'), 'error') end
      return AskPhotos(src, what, args[2])
    end, T('help_photos'), { { name = 'redo | sample | all | retry | export', optional = true }, { name = 'shoes | 2', optional = true } })
  end
end

-- zexframework: the player becomes another of their characters. Their game starts again from what is kept of that one.
AddEventHandler('zex:characterSwitched', function(src)
  sessions[src] = nil
  ComeBack(src)
  TriggerClientEvent('zex_character:switch', src)
end)

-- For your scripts: exports.zex_character:GetCharacter(source) → identity, look.
exports('GetCharacter', function(src)
  local _, identity, look = ReadCharacter(src)
  return identity, look
end)
