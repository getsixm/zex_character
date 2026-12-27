-- The photos of the pieces, for the creation screen. Started by Config.Photos.Command. The server gives them one by one: the
-- piece, the model, the camera, what to take off (photo_plan.txt). ZexM takes the photo of the game alone
-- (ZexM.CaptureGame, only if the player allows it in logs/client.cfg of their launcher), the server keeps it. Nothing is
-- remembered here: stopped, or the game closed, the same command goes on at the first one missing.
Photos = { running = false }

local REFUSED = 20   -- in a row: the game dresses nobody, better to stop and say it

-- The series of ZexM ------------------------------------------------------------------------------------
-- Between StartPieceSeries and EndPieceSeries, ZexM keeps the clothes of the start: nothing worn for the photos goes to the
-- other players, and the clothes come back even if the game, the player or this script stops in the middle.
-- An older ZexM does not have them: then this file gives the clothes back alone.

local started = false
local empty = false    -- the pieces without the body (Config.Photos.EmptyBody)
local refusesEmpty     -- the game keeps the body: not asked again until the end of the series

-- Returns 'ok', or why not: 'off', 'stopped', 'not_ready', 'busy'. Again during a series: only emptyBody changes.
local function startSeries(emptyBody)
  if type(ZexM.StartPieceSeries) ~= 'function' or type(ZexM.EndPieceSeries) ~= 'function' then return 'ok' end
  local state = ZexM.StartPieceSeries({ emptyBody = emptyBody == true })
  if state == 'ok' then started, empty = true, emptyBody == true end
  return state
end

local function endSeries()
  if not started then return end
  started, empty, refusesEmpty = false, false, nil
  ZexM.EndPieceSeries()
end

-- The studio -----------------------------------------------------------------------------------------

-- What is changed for the photos: { before, point, cam, camera, light, hud, radar, weapon, clock }.
-- before: the whole character, as it was.
local studio

-- Still, with empty hands. Again for each model: the game makes a new character.
local function pose(t, mine)
  local ped = PlayerPedId()
  SetEntityHeading(ped, mine.point.h)
  FreezeEntityPosition(ped, true)
  SetEntityInvincible(ped, true)
  if ZexM.SetPlayerPosed then ZexM.SetPlayerPosed(true) end
  t.putWeaponAway(mine)
end

-- c: a camera of the plan (photo_plan.lua says what each number is). The light turns with it: the same on every photo.
local function film(mine, c)
  local old = mine.camera
  local same = old ~= nil
  for name, value in pairs(c) do same = same and old[name] == value end
  if same then return end
  mine.camera = c
  local left, h, tilt = math.rad(mine.point.h + 90.0), mine.point.h + c.angle, math.rad(c.tilt)
  local front, side = math.rad(h), math.rad(h + 20.0)   -- the light a little on the side: the piece keeps its relief
  local px, py, pz = mine.point.x - math.sin(left) * c.left, mine.point.y + math.cos(left) * c.left, mine.point.z + c.middle
  local away = math.cos(tilt) * c.distance
  local x, y, z = px - math.sin(front) * away, py + math.cos(front) * away, pz - math.sin(tilt) * c.distance
  local fov = math.deg(2 * math.atan(c.height / 2 / c.distance))
  mine.light = { px - math.sin(side) * 1.6, py + math.cos(side) * 1.6, pz + 0.4, 4.5 }
  if not mine.cam then
    mine.cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', x, y, z, c.tilt + 0.0, 0.0, h + 180.0, fov, true, 2)
    return RenderScriptCams(true, false, 0, true, true)
  end
  SetCamCoord(mine.cam, x, y, z)
  SetCamRot(mine.cam, c.tilt + 0.0, 0.0, h + 180.0, 2)
  SetCamFov(mine.cam, fov)
end

local function setUp(t, before, camera)
  local ped = PlayerPedId()
  local p = GetEntityCoords(ped)
  local mine = { before = before, point = { x = p.x, y = p.y, z = p.z, h = GetEntityHeading(ped) } }
  studio = mine
  t.hideHud(mine)
  local hidden = IsRadarHidden()
  if not hidden or hidden == 0 then
    mine.radar = true
    DisplayRadar(false)
  end
  pose(t, mine)
  mine.clock = { GetClockHours(), GetClockMinutes() }   -- noon, for this player only
  PauseClock(true)
  NetworkOverrideClockTime(12, 0, 0)
  film(mine, camera)
  if not DrawLightWithRange then return end
  CreateThread(function()
    while studio == mine do
      local l = mine.light
      DrawLightWithRange(l[1], l[2], l[3], 255, 244, 226, l[4], 2.0)
      Wait(0)
    end
  end)
end

-- The view, the keyboard, the hour and the interface come back at once, whatever happened. now: the resource stops, nobody
-- will be there to wait for the clothes.
function Photos.Close(t, now)
  if now then endSeries() end
  local mine = studio
  studio = nil
  if not mine then return end
  if mine.cam then
    RenderScriptCams(false, false, 0, true, true)
    DestroyCam(mine.cam, false)
  end
  if mine.clock then
    PauseClock(false)
    NetworkOverrideClockTime(mine.clock[1], mine.clock[2], 0)   -- then ZexM follows the server again
  end
  if ZexM.SetPlayerPosed then ZexM.SetPlayerPosed(false) end
  local ped = PlayerPedId()
  SetEntityInvincible(ped, false)
  FreezeEntityPosition(ped, false)
  if mine.hud then DisplayHud(true) end
  if mine.radar then   -- the player's own choice comes back, not a minimap shown by force
    if ZexM.SetMinimapMode then ZexM.SetMinimapMode('player') else DisplayRadar(true) end
  end
  t.takeWeaponBack(mine)
  if not now then return end
  if Look.Model() ~= mine.before.model then ZexM.SetPlayerModel(mine.before.model) end
  ZexM.SetPlayerOutfit(mine.before.outfit, '', mine.before.model)
end

-- One photo ------------------------------------------------------------------------------------------

-- A square in the middle of the screen, as high as it: parts of the picture, from 0 to 1.
local function frame(delay)
  local ratio = tonumber(GetAspectRatio(false)) or 16 / 9
  local w, h = math.min(1.0, 1.0 / ratio), math.min(1.0, ratio)
  return { x = (1.0 - w) / 2, y = (1.0 - h) / 2, w = w, h = h, size = math.min(384, tonumber(Config.Photos.Size) or 192),
    delay = math.min(5000, delay or tonumber(Config.Photos.Delay) or 500), settle = Config.Photos.Settle ~= false }
end

-- Returns the state of ZexM, the image and what it says of it.
local function take(delay)
  for _ = 1, 10 do
    local p = promise.new()
    ZexM.CaptureGame(frame(delay), function(state, image, info) p:resolve({ state = state, image = image, info = info }) end)
    SetTimeout(20000, function() p:resolve({ state = 'unavailable' }) end)
    local r = Citizen.Await(p)
    if r.state ~= 'busy' then return r.state, r.image, type(r.info) == 'table' and r.info or {} end
    Wait(1000)
  end
  return 'unavailable'
end

-- After a stop, ZexM refuses for 5 seconds.
local function resume()
  if type(ZexM.ResumeGameCapture) ~= 'function' then return true end
  local limit = GetGameTimer() + 8000
  while ZexM.ResumeGameCapture() == false do
    if GetGameTimer() > limit then return false end
    Wait(500)
  end
  return true
end

-- The clothes of a model: places.lua says which ones they are.
local isClothes = {}
for _, p in ipairs(Places) do if p[3] == 'clothes' or p[3] == 'accessories' then isClothes[p[2]] = true end end

-- Upper body, lower body, head, eyes, teeth, eyelids: what is there without any clothes.
local BODY = { '3817131D', '44925BFD', '378AD10C', 'EA24B45E', '96EDAE5C', 'F87BA513' }

-- Only the piece, without the body. The first time with the basic clothes: if the game keeps the body, nobody is undressed.
-- Returns false if it cannot be done: the photo is then taken on the body, as without this option.
local function wearAlone(step, clothes)
  if not started or refusesEmpty then return false end
  local tried = empty
  clothes.kind, clothes.changed = nil, true
  local ok = tried or startSeries(true) == 'ok'
  local function wear(outfit)
    if not Look.WearAll(outfit) then return false end
    local now = Look.WornWith(step.place, { object = step.piece:sub(9) })
    for _, place in ipairs(BODY) do if not now or now[place] then return false end end
    return true
  end
  if ok and not tried then
    local first = { step.piece }
    for _, p in ipairs(step.base) do if p.place ~= step.place then first[#first + 1] = p.piece end end
    ok = wear(table.concat(first, ' '))
  end
  ok = ok and wear(step.piece)
  if ok then
    clothes.kind = 'alone' .. step.place
    return true
  end
  -- One piece that fails after others worked: only this one is on the body.
  if not tried then
    refusesEmpty = true
    print('^3zex_character, photos: the game keeps the body, the photos are taken on it^7')
  end
  startSeries(false)
  return false
end

-- The right person, with only what this photo needs. clothes: what is done already, { kind, worn, changed }.
--   step.base: the clothes that always stay on this body, instead of those of the model. Without it: those of the player
--   step.off: the places to empty, except the ones of the base: nobody is ever left without them
-- Returns false and why if it could not be done: no photo then, the clothes would be wrong.
local function dress(t, step, clothes)
  if Look.Model() ~= step.model then
    clothes.kind, clothes.worn, clothes.changed = nil, nil, nil
    if not Look.SetModel(step.model) then return false, 'this model does not load' end
    if studio then pose(t, studio) end
  end
  if step.alone and step.base and Config.Photos.EmptyBody == true then
    clothes.worn = clothes.worn or Look.Worn(5000)   -- what this model wears, to put the body back later
    if wearAlone(step, clothes) then return true end
  elseif empty then
    startSeries(false)
    clothes.kind, clothes.changed = nil, true
  end
  local kind = step.person and 'person' or step.place .. json.encode({ step.base or {}, step.off })
  if clothes.kind == kind then return true end
  clothes.worn = clothes.worn or Look.Worn(5000)
  local wanted, changed = {}, clothes.changed == true
  for place, w in pairs(clothes.worn) do
    if step.person or not (step.base and isClothes[place]) then wanted[place] = w.variant .. w.object else changed = true end
  end
  local stays = {}
  for _, p in ipairs(step.base or {}) do
    stays[p.place], wanted[p.place], changed = true, p.piece, true
  end
  for _, place in ipairs(step.off) do
    if not stays[place] and wanted[place] then wanted[place], changed = nil, true end
  end
  if not changed then
    clothes.kind = kind
    return true
  end
  local pieces = {}
  for _, piece in pairs(wanted) do pieces[#pieces + 1] = piece end
  table.sort(pieces)
  clothes.kind, clothes.changed = nil, true
  local ok, why = Look.WearAll(table.concat(pieces, ' '))
  if not ok then return false, 'the other clothes did not change: ' .. tostring(why) end
  local now = Look.Worn(5000)
  for _, p in ipairs(step.base or {}) do   -- read in the game: no photo without them
    local on = now[p.place]
    if not on or on.object ~= p.piece:sub(9) then return false, ('the basic clothes are not worn (%s)'):format(p.piece) end
  end
  clothes.kind = kind
  return true
end

-- The piece worn at a place, with its style, read in the game now. For a person: the model.
local function wornAt(step)
  if step.person and not step.place:match('^%x+$') then return Look.Model():sub(3) end
  local on = Look.Worn(2000)[step.place]
  return on and on.variant .. on.object or ''
end

-- The piece of before ------------------------------------------------------------------------------------
-- ZexM gives each photo in 16 x 16 average colors (info.print). Two photos of the same piece are never equal, the character
-- breathes: how far apart they are is measured at the first photo of each kind, with a second one.

local CELLS = 26   -- the cells that changed the most, a tenth of the photo: a small piece changes only a part of it

-- How different two photos are, from 0 to 255. nil: an older ZexM, nothing to compare.
local function gap(a, b)
  if type(a) ~= 'string' or type(b) ~= 'string' or #a ~= 1536 or #b ~= 1536 then return nil end
  local cells = {}
  for i = 1, 1536, 6 do
    local x, y = tonumber(a:sub(i, i + 5), 16), tonumber(b:sub(i, i + 5), 16)
    if not x or not y then return nil end
    cells[#cells + 1] = (math.abs((x >> 16) - (y >> 16)) + math.abs((x >> 8 & 255) - (y >> 8 & 255)) + math.abs((x & 255) - (y & 255))) / 3
  end
  table.sort(cells, function(p, q) return p > q end)
  local sum = 0
  for i = 1, CELLS do sum = sum + cells[i] end
  return sum / CELLS
end

-- The same image: no further apart than twice the breathing. Never less than 1, never more than 6: a first photo still
-- changing would make everything look the same.
local function isSame(distance, noise) return distance <= math.max(1.0, math.min(6.0, noise * 2)) end

-- The photo of this step, taken again with a longer wait if it shows the piece of before. seen: the last good one,
-- { print, piece, camera, kind, noise }. Returns what take() returns; info.gap, info.noise and info.same are added.
local function takeNew(step, clothes, seen)
  local state, image, info = take()
  if state ~= 'ok' or not studio or type(info.print) ~= 'string' then return state, image, info end
  if seen.camera ~= studio.camera or seen.kind ~= clothes.kind or seen.model ~= step.model then
    local ms = tonumber(info.ms) or 0
    local state2, image2, info2 = take()   -- the second is kept: the one where the piece had more time to come
    if state2 ~= 'ok' then return state2 end
    info2.ms, info2.noise = ms + (tonumber(info2.ms) or 0), gap(info.print, info2.print) or 0
    seen.print, seen.noise = nil, info2.noise
    seen.camera, seen.kind, seen.model = studio and studio.camera, clothes.kind, step.model
    return state2, image2, info2
  end
  info.noise, info.gap = seen.noise, gap(seen.print, info.print)
  if not info.gap or seen.piece == step.piece or not isSame(info.gap, seen.noise) then return state, image, info end
  local ms = tonumber(info.ms) or 0
  state, image, info = take(2 * (tonumber(Config.Photos.Delay) or 500))
  if state ~= 'ok' then return state end
  info.ms, info.noise, info.gap = ms + (tonumber(info.ms) or 0), seen.noise, gap(seen.print, info.print)
  info.same = info.gap ~= nil and isSame(info.gap, seen.noise)
  return state, image, info
end

-- The photos, one after the other --------------------------------------------------------------------------

-- The time left comes from the photos already taken: nothing is announced before the first one.
local function progress(t, step, taken, spent)
  local n, shown = step.total - step.left + 1, nil
  if taken > 0 then
    local left = math.ceil(spent / taken * step.left / 1000)
    shown = t.stays('photos_left', n, step.total, left // 60, left % 60)
  else shown = t.stays('photos_progress', n, step.total) end
  if not shown and (taken == 0 or n % 5 == 0) then t.say('info', 4, 'photos_progress', n, step.total) end
end

-- Returns how it ended: 'done', 'stopped', 'off', 'unavailable', 'not_saved' or 'refused'.
local function series(t, step)
  local taken, spent, refused, clothes, seen = 0, 0, 0, {}, {}
  local function stopped() return Photos.stop or not studio or t.isDead() end
  while step do
    if stopped() then return 'stopped' end
    progress(t, step, taken, spent)
    local start = GetGameTimer()
    local on, why = dress(t, step, clothes)
    if stopped() then return 'stopped' end
    film(studio, step.camera)
    if on and not step.person and not empty then
      local piece = { variant = step.piece:sub(1, 8), object = step.piece:sub(9) }
      on, why = Look.Wear(step.place, piece, Look.Worn(2000)[step.place])
      on = on and Look.WornWith(step.place, piece)
    end
    if stopped() then return 'stopped' end
    local photo
    if on then
      local wear, before = GetGameTimer() - start, wornAt(step)
      local state, image, info = takeNew(step, clothes, seen)
      if state == 'stopped' or state == 'off' then return state end
      if state ~= 'ok' then return 'unavailable' end
      if not studio then return 'stopped' end
      local ms = math.floor(tonumber(info.ms) or 0)
      photo = { piece = step.piece, before = before, after = wornAt(step), image = image, ms = ms, wear = wear, settled = info.settled == true,
        same = info.same == true, gap = info.gap, noise = info.noise }
      if not info.same then seen.print, seen.piece = info.print, step.piece end
      taken, spent, refused = taken + 1, spent + wear + ms, 0
    else
      refused = refused + 1
      photo = { piece = step.piece, refused = tostring(why or 'it does not say that it is worn') }
      Wait(150)   -- refused at once: the server answers 10 questions a second at most
    end
    local answer = t.ask('photo', photo)
    if not answer or not answer.ok then return 'not_saved' end
    if refused >= REFUSED then return 'refused' end
    step = answer.step
  end
  return 'done'
end

-- The sheet: the photos of the first try, with their numbers -----------------------------------------------

local sheet   -- while it is on the screen
function Photos.CloseSheet()
  if not sheet then return end
  sheet = nil
  SetNuiFocus(false, false)
  SendNUIMessage({ action = 'sheet_close' })
end
RegisterNUICallback('sheet_close', function(_, answer)
  answer(true)
  Photos.CloseSheet()
end)

local function showSheet(t, rows)
  local mine, numbers = {}, {}
  for i, r in ipairs(rows) do numbers[i] = r.number end
  sheet = mine
  SendNUIMessage({ action = 'sheet', numbers = numbers })
  SetNuiFocus(true, true)
  CreateThread(function()   -- one at a time: together they are too big for one message. The server answers 10 questions a second at most
    for i, r in ipairs(rows) do
      if sheet ~= mine then return end
      local p = r.done and t.ask('photos_see', { i = i })
      if sheet ~= mine then return end
      SendNUIMessage({ action = 'sheet_photo', i = i, image = p and p.image or nil, ms = p and p.ms or nil, settled = p and p.settled })
      Wait(150)
    end
  end)
  local without = 0
  while sheet == mine do   -- never left without the mouse (a menu of the game), nor over a dead player
    Wait(200)
    without = IsNuiFocused() and 0 or without + 1
    if sheet == mine and (without > 1 or t.isDead()) then Photos.CloseSheet() end
  end
end

-- The command ------------------------------------------------------------------------------------------

local TOLD = 600000   -- for 10 minutes, the sentence about the wall is not said again
local told

-- Returns the rows of the sheet, if there is one to show. what, only: the words after the command.
local function run(t, what, only)
  local command = Config.Photos.Command .. (what and what ~= 'redo' and ' ' .. what or '') .. (only and ' ' .. only or '')
  if type(ZexM.CaptureGame) ~= 'function' or type(ZexM.CanCaptureGame) ~= 'function' then return t.say('error', 8, 'photos_missing') end
  if not ZexM.CanCaptureGame() then return t.say('error', 15, 'photos_off') end
  local model = Look.Model()
  local r = t.ask('photos_look', { model = model }, 90000)
  if not r then return t.say('error', 5, 'no_answer') end
  if r.total == 0 then return t.say('error', 6, 'photos_none') end
  if r.left == 0 then
    if #r.sheet > 0 then return r.sheet end
    return t.say('success', 8, 'photos_done', r.kept, r.total)
  end
  if not told or GetGameTimer() - told > TOLD then
    told = GetGameTimer()
    return t.say('info', 15, 'photos_stand', command)
  end
  told = nil
  if not resume() then return t.say('error', 5, 'wait') end
  local before = Look.Read()
  if not before or before.outfit == '' then return t.say('error', 6, 'not_ready') end
  if Photos.stop or t.isDead() then return end
  local state = startSeries(false)
  if state ~= 'ok' then return t.say('error', state == 'off' and 15 or 5, state == 'off' and 'photos_off' or state == 'not_ready' and 'not_ready' or 'wait') end
  local start = t.ask('photos_start', { model = model })
  if not start or not start.step then
    endSeries()
    t.ask('photos_end')
    return t.say('error', 5, 'no_answer')
  end

  local ok, how = pcall(function()
    setUp(t, before, start.step.camera)
    Wait(1500)   -- the light of noon
    return series(t, start.step)
  end)
  t.stays()
  Photos.Close(t)
  endSeries()   -- ZexM gives the clothes back too; asked twice, they are the same
  -- A body down is dressed too: it gets up as it was.
  if Look.Model() ~= before.model then Look.Apply(before) else Look.PutBack(before.outfit, function() return false end) end
  local result = t.ask('photos_end') or { kept = 0, total = 0, sheet = {} }   -- last: from here a character can be saved
  if not ok then error(how, 0) end
  if how == 'stopped' then return t.say('info', 8, 'photos_stopped', result.kept, result.total, command) end
  if how == 'off' then return t.say('error', 15, 'photos_off') end
  if how == 'refused' then return t.say('error', 10, 'try_again') end
  if how == 'not_saved' then return t.say('error', 10, 'photos_not_saved', command) end
  if how ~= 'done' then return t.say('error', 12, 'photos_unavailable', command) end
  t.say('success', 8, 'photos_done', result.kept, result.total)
  return #result.sheet > 0 and result.sheet or nil
end

-- t: what client.lua lends: ask, say, stays, isDead, hideHud, putWeaponAway, takeWeaponBack.
function Photos.Command(t, what, only)
  if Photos.running then Photos.stop = true return end
  Photos.CloseSheet()
  Photos.running, Photos.stop = true, false
  CreateThread(function()
    local ok, r = pcall(run, t, what, only)
    Photos.Close(t)
    endSeries()   -- if it failed
    Photos.running = false
    if not ok then
      print(('^1zex_character: %s^7'):format(tostring(r)))
      t.stays()
      return t.say('error', 12, 'photos_unavailable', Config.Photos.Command)
    end
    if type(r) == 'table' then showSheet(t, r) end
  end)
end
