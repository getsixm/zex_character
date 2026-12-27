-- What the character looks like: the model, the pieces worn, the body. The game dresses, this file asks and waits.
Look = { body = {} }

local BASE = '44E21C90'   -- the first style of a piece
-- For each zone, what the game calls its settings: { larger, thinner }, then the muscles.
local ZONES = {
  chest      = { 'FBC18785', '47164EB7', 'F8CA1901' },
  belly      = { 'EFC858C0', '74A5940E', '860A629A' },
  hips       = { 'B65F7951', '1D70BFC2', '2267FEEB' },
  legs       = { '525A6395', '7636CA63', '9E37DC2E' },
  arms       = { 'C8A41369', '5A7029E5', '37657A6B' },
  upper_back = { '722B3991', 'E79422CF', '083E8443' },
}
Look.ZoneOrder = { 'chest', 'belly', 'hips', 'legs', 'arms', 'upper_back' }
-- The least and the most of a line, in percent. More belly than that and it looks pregnant. Also in check.lua.
Look.Min = -50
function Look.Max(zone, kind) return zone == 'belly' and kind == 'fat' and 60 or 100 end

function Look.Can() return type(ZexM.SetPlayerModel) == 'function' and type(ZexM.GetPlayerOutfit) == 'function' end

-- When the world was loaded, like the time of ZexM.HoldArrival: a first start of the game can take ten minutes before.
-- Does not wait for the model. After 20 minutes it counts as loaded: every wait has an end.
Look.World = nil
CreateThread(function()
  local started = GetGameTimer()
  local function loaded()
    if not GetIsLoadingScreenActive() and not (ZexM.IsLoadingScreenShown and ZexM.IsLoadingScreenShown()) then return true end
    if GetGameTimer() - started > 1200000 then return true end
    if ZexM.IsWorldReady then return ZexM.IsWorldReady() == true end
    local ped = PlayerPedId()   -- an older ZexM
    local p = ped and ped ~= 0 and GetEntityCoords(ped)
    if not p or math.abs(p.x) <= 1.0 and math.abs(p.y) <= 1.0 then return false end
    local ground = HasCollisionLoadedAroundEntity and HasCollisionLoadedAroundEntity(ped)
    return ground ~= false and ground ~= 0   -- an older ZexM does not know: nil
  end
  while not loaded() do Wait(500) end
  Look.World = GetGameTimer()
end)

-- Waits until f() gives something, at most ms once the world is loaded. Returns it, or nil.
local function waitFor(ms, f, each)
  local start = GetGameTimer()
  while true do
    local v = f()
    if v then return v end
    if Look.World and GetGameTimer() > math.max(start, Look.World) + ms then return nil end
    Wait(each or 100)
  end
end

function Look.Model() return ZexM.GetPlayerModel() end

-- The person. Never changed if it is already the right one: the character would be made again for nothing.
-- Refused, or the game stays on someone else: asked a second time. Returns true, or false and why: 'refused', or 'slow'
-- when the game is still working on it. Then nobody else is asked for: the game would only do them one after the other.
-- stop: true when the player has left. Nothing more is asked for: the one of before is coming back.
local REFUSED = 5000
function Look.SetModel(model, ms, stop)
  for try = 1, 2 do
    if stop and stop() then return false, 'stopped' end
    if Look.Model() == model and ZexM.IsPlayerModelReady() then return true end
    local state = 'refused'
    if Look.Model() == model or ZexM.SetPlayerModel(model) then
      Wait(500)
      local other
      state = waitFor(ms or 25000, function()
        if stop and stop() then return 'stopped' end
        if not ZexM.IsPlayerModelReady() then other = nil return end
        if Look.Model() == model then return 'done' end
        other = Look.World and (other or GetGameTimer())
        return other and GetGameTimer() - other > REFUSED and 'refused'
      end)
    end
    if state ~= 'refused' then return state == 'done', not state and 'slow' or state == 'stopped' and state or nil end
    if try == 1 then Wait(2000) end
  end
  return false, 'refused'
end

-- A model or clothes still on their way: waits for their end, whatever it is.
function Look.Settle()
  waitFor(25000, function() return ZexM.IsPlayerModelReady() and ZexM.GetPlayerOutfitState() ~= 'en cours' end)
end

-- What became of the last request of clothes.
local function dressed(ms)
  local state = waitFor(ms, function()
    local s = ZexM.GetPlayerOutfitState()
    return s ~= 'en cours' and s
  end, 0)   -- at each image: what is chosen is seen at once
  return state == 'faite', state or 'no answer'
end

function Look.SetBody(name, value)
  local zone, kind = name:match('^(.+)_(%a+)$')
  local z = ZONES[zone]
  value = math.tointeger(tonumber(value))
  if not z or not value then return end
  value = math.max(Look.Min, math.min(Look.Max(zone, kind), value))
  Look.body[name] = value ~= 0 and value or nil
  local v = value / 100
  if kind == 'fat' then
    ZexM.SetPlayerBodyParam(z[1], math.max(0.0, math.min(1.2, v)))
    ZexM.SetPlayerBodyParam(z[2], math.max(0.0, -v))
  elseif kind == 'muscle' then
    ZexM.SetPlayerBodyParam(z[3], math.max(-0.4, math.min(1.2, v)))
  end
end

-- fresh: the character has just been made, what is at 0 is at 0.
function Look.SetWholeBody(body, fresh)
  local old = Look.body
  Look.body = {}
  for zone in pairs(ZONES) do
    for _, kind in ipairs({ 'fat', 'muscle' }) do
      local name = zone .. '_' .. kind
      if (body[name] or 0) ~= 0 or not fresh and old[name] then Look.SetBody(name, body[name] or 0) end
    end
  end
end

-- The parts of a face that only go with one head.
local FACE = { head = '378AD10C', eyes = 'EA24B45E', teeth = '96EDAE5C', lashes = '83A664E7' }
local partOf = { ['BB5A1E47'] = 'lashes' }   -- their color
for name, at in pairs(FACE) do partOf[at] = name end
function Look.IsShown(at) return not partOf[at] or Config.FaceParts == true or Config.FaceParts == 'all' end

local function has(list, object)
  for _, o in ipairs(type(list) == 'table' and list or {}) do if tostring(o):upper() == object then return true end end
  return false
end

-- The face each model comes with: place → piece. Read once, right after the model came, before any clothes.
local original = {}
local function originalOf(model)
  if not original[model] then
    local worn
    if type(ZexM.ReadPlayerOutfit) == 'function' then
      local whole = waitFor(15000, function()
        local r = ZexM.ReadPlayerOutfit()
        return type(r) == 'table' and r.complete == true
      end)
      worn = whole and Look.Worn(0)
    else worn = Look.Calm(8000) end
    if worn and worn[FACE.head] and worn[FACE.eyes] then original[model] = worn end
  end
  return original[model]
end

-- What the model shown came with, if it was read in time.
function Look.Own() return original[Look.Model()] end

-- Saved clothes with eyes, teeth or lashes that do not go with their head: those of the model instead, and its head if
-- nobody knows this one. Returns the clothes to wear.
local function rightFace(look)
  if Config.FaceParts == 'all' then return look.outfit end
  local place, saved, rest = {}, {}, {}
  for name, at in pairs(FACE) do
    for _, objects in pairs(Fits[at] or {}) do for object in objects:gmatch('%x+') do place[object] = name end end
    local known = type(ZexM.GetOutfitCatalog) == 'function' and ZexM.GetOutfitCatalog(at) or ''
    for object in known:gmatch('%x%x%x%x%x%x%x%x(%x%x%x%x%x%x%x%x) [^\n]*') do place[object] = name end
  end
  for object in pairs(HeadOf) do place[object] = 'head' end
  local some = false
  for piece in look.outfit:gmatch('%S+') do some = some or place[piece:sub(9):upper()] ~= nil end
  local own = some and originalOf(look.model)
  if not own then return look.outfit end
  -- The lists do not have every face, least of all this early: the one of the model counts too, else it would be added twice.
  for name, at in pairs(FACE) do if own[at] then place[own[at].object] = name end end
  for piece in look.outfit:gmatch('%S+') do
    local name = place[piece:sub(9):upper()]
    if name then saved[name] = piece else rest[#rest + 1] = piece end
  end
  local function object(name) return saved[name] and saved[name]:sub(9):upper() end
  local function same(name) return own[FACE[name]] ~= nil and object(name) == own[FACE[name]].object end
  local head, with, changed = same('head'), HeadParts[object('head') or ''], {}
  for _, name in ipairs({ 'teeth', 'lashes', 'eyes', 'head' }) do   -- the head last: the others depend on it
    local right = with and has(with[name], object(name)) or head and same(name)
    if name == 'head' then right = head or with ~= nil
    elseif name == 'lashes' and not saved.lashes then right = true end   -- they can be taken off
    if not right then
      local mine, first = own[FACE[name]], with and not head and with[name] and with[name][1]
      saved[name] = first and BASE .. first or mine and mine.variant .. mine.object or nil
      changed[#changed + 1] = name
    end
    rest[#rest + 1] = saved[name]
  end
  if #changed == 0 then return look.outfit end
  print(('zex_character: the saved face did not go together, from the model again: %s'):format(table.concat(changed, ', ')))
  return table.concat(rest, ' ')
end

-- The whole character: at each arrival, and when a change is given up. With the model, the game takes the
-- clothes as a whole: a place they do not fill is emptied. Returns true, or false and the text that says why.
function Look.Apply(look)
  local fresh = Look.Model() ~= look.model
  if not Look.SetModel(look.model, 150000) then
    print('^3zex_character: the game did not load this person^7')
    return false, 'arrival_model'
  end
  local ok, state = true, nil
  if look.outfit ~= '' then look.outfit = rightFace(look) end
  if look.outfit ~= '' then
    for _ = 1, 2 do   -- the game sometimes refuses the first time, while the character arrives
      ok = ZexM.SetPlayerOutfit(look.outfit, '', look.model)
      if ok then ok, state = dressed(100000) end
      if ok then break end
      Wait(2000)
    end
    if not ok then print(('^3zex_character: the clothes did not come back (%s). What is kept does not change.^7'):format(tostring(state))) end
  end
  Look.SetWholeBody(look.body or {}, fresh)
  return ok == true, not ok and 'arrival_clothes' or nil
end

-- What the character looks like now, to keep it: read from the game, never guessed. nil: the clothes are still changing or
-- not all read, and half of them is never kept.
function Look.Read()
  local body = {}
  for name, value in pairs(Look.body) do body[name] = value end
  if type(ZexM.ReadPlayerOutfit) == 'function' then
    local now = waitFor(20000, function()
      local r = ZexM.ReadPlayerOutfit()
      return type(r) == 'table' and r.complete == true and (r.outfit or '') ~= '' and r
    end)
    return now and { model = Look.Model(), outfit = now.outfit, body = body } or nil
  end
  -- An older ZexM. partial: the server does not put it over clothes it already has.
  dressed(20000)
  local last
  local outfit = waitFor(10000, function()   -- twice the same: the game has finished dressing
    local now = ZexM.GetPlayerOutfit()
    if now and now ~= '' and now == last then return now end
    last = now
    Wait(200)
  end)
  return { model = Look.Model(), outfit = outfit or last or '', body = body, partial = not outfit or nil }
end

-- The same clothes, in any order.
local function sameOutfit(a, b)
  local function sorted(text)
    local l = {}
    for piece in tostring(text):gmatch('%x+') do l[#l + 1] = piece end
    table.sort(l)
    return table.concat(l, ' ')
  end
  return sorted(a) == sorted(b)
end

function Look.Outfit() return ZexM.GetPlayerOutfit() end

-- A change that failed half way: everything worn before comes back. Nothing is asked if nothing has changed.
-- Returns false if it did not come back. stop(): not wanted any more.
function Look.PutBack(before, stop)
  if not before or before == '' then return false end
  for try = 1, 3 do
    dressed(8000)
    if stop() then return false end
    local now = Look.Outfit()
    if now and sameOutfit(now, before) then return true end
    if try < 3 then ZexM.SetPlayerOutfit(before, '', Look.Model()) end
  end
  print('^3zex_character: the clothes of before did not come back^7')
  return false
end

-- The pieces of an outfit that are not worn, nil if the game has not read what is worn. Their style does not count: the
-- game changes the one of the hair under a hat, of a top under a vest.
function Look.Missing(outfit)
  local now, on, list = Look.Outfit() or '', {}, {}
  if now == '' then return nil end
  for piece in now:gmatch('%x+') do on[piece:sub(9):upper()] = true end
  for piece in outfit:gmatch('%x+') do if not on[piece:sub(9):upper()] then list[#list + 1] = piece end end
  return list
end

-- Something else was put on, and the game says it went well: another resource dressed them (a uniform). Pieces the game lost
-- leave their place empty, or ZexM says that it failed.
function Look.Other(outfit)
  if ZexM.GetPlayerOutfitState() ~= 'faite' then return false end
  local mine = {}
  for piece in outfit:gmatch('%x+') do mine[piece:sub(9):upper()] = true end
  for piece in (Look.Outfit() or ''):gmatch('%x+') do if not mine[piece:sub(9):upper()] then return true end end
  return false
end

-- ZexM says "done" as soon as the clothes are on, and reads them again after: some seconds later it can put back those the
-- model came with. So they are watched for a while, and asked again. stop(): not wanted any more.
-- Returns true, or false, the pieces missing, and true if another resource changed them: that one is never fought. Nothing if stopped.
local WATCH = 9000   -- milliseconds
-- How many changes of clothes were asked, and if the last one is not ours. A ZexM that does not say it: nil.
local function changes()
  if type(ZexM.GetPlayerOutfitChange) ~= 'function' then return nil end
  local who, count = ZexM.GetPlayerOutfitChange()
  return count, who ~= nil and who ~= GetCurrentResourceName()
end
-- Is the last change of clothes the one of another resource? An older ZexM does not say it: no.
function Look.ByAnother() return select(2, changes()) == true end
function Look.Keep(look, stop)
  if look.outfit == '' then return true end
  local missing
  local first = changes()
  -- Another resource took a piece off or put one on since: on purpose, never undone. Nothing more is asked.
  local function onPurpose()
    local count, another = changes()
    return count ~= first and another == true
  end
  for try = 1, 3 do
    local start, bad = GetGameTimer(), false
    local again = start + 2500   -- the next time what is worn is read: a piece can also go late, and without a word
    repeat
      Wait(250)
      if stop() then return end
      if Look.Model() ~= look.model then return false, { 'the person is now ' .. tostring(Look.Model()) }, true end
      if onPurpose() then return false, Look.Missing(look.outfit) or {}, true end
      local state = ZexM.GetPlayerOutfitState()
      bad = state ~= 'en cours' and state ~= 'faite'
      if state == 'faite' and GetGameTimer() > again then
        again = GetGameTimer() + 1500
        local read = type(ZexM.ReadPlayerOutfit) ~= 'function' or ZexM.ReadPlayerOutfit().complete == true
        missing = read and Look.Missing(look.outfit)
        bad = missing and #missing > 0
        if bad and Look.Other(look.outfit) then return false, missing, true end
      end
    until bad or GetGameTimer() - start > WATCH
    if not bad then return true end
    dressed(25000)
    if stop() then return end
    missing = Look.Missing(look.outfit) or {}
    if onPurpose() then return false, missing, true end
    if #missing == 0 then return true end
    if try < 3 then
      print(('^3zex_character: %d pieces of the clothes went away (%s; %s): asked again: %s^7'):format(#missing, tostring(ZexM.GetPlayerOutfitState()),
        table.concat(missing, ' '), look.outfit))
      ZexM.SetPlayerOutfit(look.outfit, '', look.model)
      dressed(25000)
    end
  end
  return false, missing
end

-- Everything worn, once the game says that this piece is: place → { object, variant }. nil if it does not say it.
function Look.WornWith(place, piece)
  local last = GetGameTimer() + 2000
  repeat
    local now = Look.Worn(0)
    local on = now[place]
    if next(now) and (piece and on and on.object == piece.object or not piece and not on) then return now end
    Wait(0)
  until GetGameTimer() > last
end

-- The clothes as a whole, to undo a choice that changed several places.
-- empty: the places that have to be empty after it, 'PLACE PLACE …'.
function Look.WearAll(outfit, empty)
  if not ZexM.SetPlayerOutfit(outfit, empty or '', Look.Model()) then return false, ZexM.GetPlayerOutfitState() end
  return dressed(25000)
end

-- Read three times the same: the game has finished dressing. Returns what is worn, or nil.
function Look.Calm(ms)
  local last, same, to = nil, 0, GetGameTimer() + ms
  repeat
    local now = ZexM.GetPlayerOutfitState() ~= 'en cours' and ZexM.GetPlayerOutfitPieces() or ''
    same = now ~= '' and last and sameOutfit(now, last) and same + 1 or 0
    if same >= 2 then return Look.Worn(0) end
    last = now
    Wait(600)
  until GetGameTimer() > to
end

-- An older ZexM: read a second time, 2 seconds after it said "done". piece: nil if taken off. Returns true, or false and why.
function Look.Confirm(place, piece)
  local to, undone = GetGameTimer() + 2000, false
  repeat
    Wait(100)
    undone = undone or ZexM.GetPlayerOutfitState() == 'en cours'
  until undone or GetGameTimer() > to
  if undone then
    local ok, state = dressed(25000)
    if not ok then return false, state end
  end
  local now = Look.Worn(0)
  local on = now[place]
  if next(now) and (piece and not (on and on.object == piece.object) or not piece and on) then return false, 'it was not kept' end
  return true
end

-- A new head without its eyes or its teeth is a broken face. worn: before the change.
function Look.IsFaceWhole(worn, now)
  for _, place in ipairs({ '378AD10C', 'EA24B45E', '96EDAE5C' }) do
    if worn[place] and not now[place] then return false end
  end
  return true
end

-- The pieces ----------------------------------------------------------------------------------------

-- Worn now: place → { object, variant }. Empty if the game has not read them yet.
function Look.Worn(ms)
  local worn = {}
  local text = waitFor(ms or 12000, function() return ZexM.GetPlayerOutfitPieces() end) or ''
  for variant, object, place in text:gmatch('(%x%x%x%x%x%x%x%x)(%x%x%x%x%x%x%x%x):(%x+)') do worn[place] = { object = object, variant = variant } end
  return worn
end

-- The list of all the pieces of the game. ZexM starts to read it the first time it is asked, and gives it in parts: first
-- what a few people around wear (80 pieces), then all of it (51 000), a second or more later. A list made between the two
-- would have no tattoos, no makeup and nearly no clothes. So it is asked for as soon as this script starts, and the lists
-- are only made once it is whole: ZexM says it, or each place has at least the pieces that fits.lua knows there.
local whole, known = false, nil
local total, since = 0, 0
local function isWhole()
  if type(ZexM.IsOutfitCatalogReady) == 'function' then return ZexM.IsOutfitCatalogReady() == true end
  if not known then
    known = {}
    for _, p in ipairs(Places) do
      local n, once = 0, {}
      for _, objects in pairs(Fits[p[2]] or {}) do
        for object in objects:gmatch('%x+') do n = n + (once[object] and 0 or 1); once[object] = true end
      end
      known[p[2]] = n > 0 and n or nil
    end
  end
  local seen, good, all, sum = {}, 0, 0, 0
  for place, n in ZexM.GetOutfitPlaces():gmatch('(%x+) (%d+) %d+') do seen[place] = tonumber(n); sum = sum + seen[place] end
  for place, n in pairs(known) do all, good = all + 1, good + ((seen[place] or 0) >= n * 0.8 and 1 or 0) end
  if good >= all * 0.95 then return true end   -- an update of the game can take a few away
  -- Another version of the game, with other pieces: thousands of them, and not one more for 15 seconds. It is its whole list.
  if sum ~= total then total, since = sum, GetGameTimer() end
  return sum >= 5000 and GetGameTimer() - since > 15000
end
function Look.IsCatalogWhole()
  if not whole and type(ZexM.GetOutfitPlaces) == 'function' then whole = isWhole() end
  return whole or type(ZexM.GetOutfitPlaces) ~= 'function'
end
-- Returns false if it is not whole after ms. stop(): not wanted any more.
function Look.WaitCatalog(ms, stop)
  local last = GetGameTimer() + (ms or 20000)
  while not Look.IsCatalogWhole() do
    if stop and stop() or GetGameTimer() > last then return false end
    Wait(250)
  end
  return true
end
CreateThread(function()
  local start, told = GetGameTimer(), false
  while not Look.IsCatalogWhole() do
    if not told and Look.World and GetGameTimer() - Look.World > 60000 then
      told = true
      print('^3zex_character: a minute after the arrival, the game has not given its whole list of pieces. It is still asked for.^7')
    end
    Wait(1000)
  end
  if type(ZexM.GetOutfitPlaces) == 'function' then print(('zex_character: the whole list of pieces is here, %d ms after the start'):format(GetGameTimer() - start)) end
end)

-- true: ZexM answers for a piece once it has read the clothes again, with what the game took off for it. An older one
-- says "done" before, and can still put the old clothes back.
function Look.IsChecked() return type(ZexM.GetPlayerOutfitResult) == 'function' end

-- How many pieces of each place are known on this person.
function Look.Places()
  local seen = {}
  for place, n in (type(ZexM.GetOutfitPlaces) == 'function' and ZexM.GetOutfitPlaces() or ''):gmatch('(%x+) %d+ (%d+)') do seen[place] = tonumber(n) end
  return seen
end

-- The styles of pants cut short to go into boots, named by the game or not: without the boots, a part of the leg is missing.
local PANTS = '1D4C528A'
local CUT = { ['90351576'] = true, DE1A40C3 = true, D17AD9AD = true, ['14ED889D'] = true, ['0B883E31'] = true }
-- The same pants in a whole style, or nil if these are whole already.
function Look.Uncut(piece)
  if not CUT[piece.variant] then return nil end
  local other
  for variant, object in ZexM.GetOutfitCatalog(PANTS):gmatch('(%x%x%x%x%x%x%x%x)(%x%x%x%x%x%x%x%x) [^\n]*') do
    if object == piece.object and not CUT[variant] and (not other or variant == BASE) then other = variant end
  end
  return other and { object = piece.object, variant = other } or nil
end
-- Hair and hats: the only styles that people of the game wear by choice (22/12/2026: 324 of them read, 86 with a hat). The game
-- gives the others by itself, when something else is worn: the hair hidden or flat under a hat, the hat under a hood…
local CHOSEN = {
  ['864B03AE'] = { ['44E21C90'] = true, C9DA2588 = true, ['40AECAD2'] = true, AFB120BB = true },   -- hair: plain, tied up, in the middle, low
  ['9925C067'] = { ['44E21C90'] = true, ['1465A09B'] = true },   -- hat: plain, backwards
}

-- Tops and gloves cut to go under or over something else: a part of them is missing without it. The game names them so
-- (…_alt: under armor, an apron, overalls, a suit jacket; gloves for a cuff) and gives them by itself, like those of hair.
local GIVEN = {}
for place, styles in pairs({
  ['B7174333'] = 'DCF7C33C 22A9971F B8CA4C36 BD637853 9B6D7D35 517701AD',   -- T-shirt
  ['3F50F104'] = '02649836 3A6B3B19',   -- tank top
  ['1B3E549C'] = '0A03A030',   -- shirt
  ['690FFEE0'] = '9A2E408B',   -- sweater
  ['EABE0032'] = '30F6AE8B 779DD32B C8773C72',   -- gloves
}) do
  GIVEN[place] = {}
  for style in styles:gmatch('%x+') do GIVEN[place][style] = true end
end
GIVEN[PANTS] = CUT

local hidden = {}
for _, object in ipairs(type(Config.HiddenPieces) == 'table' and Config.HiddenPieces or {}) do hidden[tostring(object):upper()] = true end
for _, code in ipairs(Removed) do hidden[code:upper()] = true end   -- removed.lua: a piece, or one style of it
local HEAD = '378AD10C'
local headWorn
local function notWith(key, object) return type(Config.HiddenWith) == 'table' and has(Config.HiddenWith[key or ''], object) end
-- For everybody, on this head, or on this model.
local function isHidden(object) return hidden[object] or notWith(headWorn, object) or notWith(Look.Model(), object) end
-- Two pieces of Config.HiddenWith that are never worn together.
function Look.IsApart(a, b) return notWith(a, b) or notWith(b, a) end
-- Config.FaceParts = true: what goes with the head worn. nil: no limit at this place.
local function goesWithHead(at)
  local name = partOf[at]
  if not name or at == 'BB5A1E47' or Config.FaceParts == 'all' then return nil end
  local set = {}
  if name == 'head' then for object in pairs(HeadParts) do set[object] = true end
  else for _, object in ipairs(HeadParts[headWorn or ''] and HeadParts[headWorn][name] or {}) do set[tostring(object):upper()] = true end end
  return set
end

-- The heads this ZexM can put on now, with their eyes and their teeth: { ['<piece>'] = true }. It refuses the others.
-- nil: an older ZexM, or nothing to say yet. Then fits.lua says which heads, without Config.HiddenPieces.
local function ready()
  local text = type(ZexM.GetPlayerHeads) == 'function' and ZexM.GetPlayerHeads()
  if type(text) ~= 'string' then return nil end
  local set = {}
  for object in text:gmatch('%x+') do if #object == 8 then set[object:upper()] = true end end
  return next(set) and set or nil
end

-- The bodies of fits.lua this person has: their sex, and those of the pieces worn. sex: 'm', 'f', or anything else if not known.
local bodies, someone = {}, false   -- someone: a person whose sex nobody knows; an animal is not
function Look.FindBodies(worn, sex)
  bodies, someone, headWorn = {}, sex == 'o', worn[HEAD] and worn[HEAD].object
  if sex == 'm' or sex == 'f' then bodies[sex] = true end
  for place, w in pairs(worn) do
    for body, objects in pairs(Fits[place] or {}) do
      local other = (sex == 'm' or sex == 'f') and body:sub(1, 1) ~= sex
      if body ~= '*' and not other and objects:find(w.object, 1, true) then bodies[body] = true end
    end
  end
end

-- The codes fits.lua gives for this person at a place, without the hidden ones, or ''.
function Look.Fitting(place)
  local list, heads, only = {}, place == HEAD and ready(), goesWithHead(place)
  local function out(object) return isHidden(object) or only and not only[object] end
  if heads and next(bodies) then
    for object in pairs(heads) do
      local of = HeadOf[object]   -- seen on men or on women; nobody knows: for both
      if not out(object) and (not of or bodies[of]) then list[#list + 1] = object end
    end
  elseif next(bodies) or someone and not heads then   -- nobody knows their body: what goes on everyone, never nothing
    for body, objects in pairs(Fits[place] or {}) do
      if body == '*' or bodies[body] then
        for object in objects:gmatch('%x+') do if not out(object) then list[#list + 1] = object end end
      end
    end
  end
  return table.concat(list, ' ')
end

-- A haircut or a hat of the other sex. An older ZexM noted what a player tried on as seen on their model.
local bodyOf = {}
local function ofOtherBody(place, object)
  if not CHOSEN[place] or not next(bodies) then return false end
  if not bodyOf[place] then
    bodyOf[place] = {}
    for body, objects in pairs(Fits[place] or {}) do
      if body ~= '*' then for o in objects:gmatch('%x+') do bodyOf[place][o] = body end end
    end
  end
  local body = bodyOf[place][object]
  return body ~= nil and not bodies[body]
end

-- The pieces of a place for this model, seen on it or said to fit by fits.lua or proven.lua: { { object, variants = { … } }, … }, always in the same order.
function Look.Pieces(place, worn, proven)
  local list, byObject, heads, only = {}, {}, place == HEAD and ready(), goesWithHead(place)
  local function add(object, variant)
    if (isHidden(object) or hidden[variant .. object] or only and not only[object] or heads and not heads[object] or ofOtherBody(place, object)) and not (worn and worn.object == object) then return end
    local p = byObject[object]
    if not p then
      p = { object = object, variants = {} }
      byObject[object], list[#list + 1] = p, p
    end
    for _, v in ipairs(p.variants) do if v == variant then return end end
    p.variants[#p.variants + 1] = variant
  end
  for variant, object in ZexM.GetOutfitCatalog(place, true):gmatch('(%x%x%x%x%x%x%x%x)(%x%x%x%x%x%x%x%x) [^\n]*') do add(object, variant) end
  local fits = {}
  for object in Look.Fitting(place):gmatch('%x+') do fits[object] = true end
  if next(fits) or proven and next(proven) then   -- the whole place, with its styles
    for variant, object in ZexM.GetOutfitCatalog(place):gmatch('(%x%x%x%x%x%x%x%x)(%x%x%x%x%x%x%x%x) [^\n]*') do
      if fits[object] or proven and proven[object] then add(object, variant) end
    end
  end
  if worn then add(worn.object, worn.variant) end
  table.sort(list, function(a, b) return a.object < b.object end)
  for _, p in ipairs(list) do
    local chosen = CHOSEN[place]
    local given = GIVEN[place]
    for i = (chosen or given) and #p.variants or 0, 1, -1 do   -- never the last style, nor the one worn
      local v = p.variants[i]
      local out = chosen and not chosen[v] or given and given[v]
      if out and #p.variants > 1 and not (worn and worn.object == p.object and worn.variant == v) then table.remove(p.variants, i) end
    end
    table.sort(p.variants, function(a, b)
      if (a == BASE) ~= (b == BASE) then return a == BASE end
      return a < b
    end)
  end
  return list
end

-- The hair the game has no shape for under a hat: the hat would float above it. Its own base says that their only shape does
-- not go under one (22/12/2026). The others go under it, some in a shape of their own.
local HAIR, HAT, noHat = '864B03AE', '9925C067', {}
for object in ('0671ED12 2B18B65F 3DB7DB9D 5AE90019 61EE1141 77B53CCF 91BA6DBB BDB85BA0 CF7FFF2F DF8014A3'):gmatch('%x+') do noHat[object] = true end

-- Would this piece leave a hat floating above the hair? worn: before the change.
function Look.HatFloats(worn, place, piece)
  if not piece then return false end
  local hair = place == HAIR and piece or worn[HAIR]
  return (place == HAIR and worn[HAT] or place == HAT) and hair and noHat[hair.object] or false
end

-- One piece, and nothing else. piece: nil to take off. Returns true, or false and why.
function Look.Wear(place, piece, old)
  if not ZexM.SetPlayerOutfitPiece(place, piece and piece.variant .. piece.object or '', old and old.object or '') then
    return false, ZexM.GetPlayerOutfitState()
  end
  return dressed(25000)
end
