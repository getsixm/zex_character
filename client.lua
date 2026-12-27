-- ZexM keeps the loading screen until the character of this player is ready, or says why it is not (begin(), at the end).
-- First, before anything waits. An older ZexM: held is false, the screen goes when it wants.
local NAME = GetCurrentResourceName()
local HOLD = 120   -- seconds, once the world is loaded
local held = type(ZexM.HoldArrival) == 'function' and type(ZexM.ReleaseArrival) == 'function' and ZexM.HoldArrival(NAME, HOLD) == true

-- The character screen: the creation, and the same one for a store. The server says what is missing; nothing runs here
-- once it is closed.
local zex = exports.zexframework
local withZex = false
local words, rules, lang = {}, {}, 'en'

-- Questions to the server ---------------------------------------------------------------------------

local waiting, last = {}, 0
RegisterNetEvent('zex_character:answer', function(id, answer)
  local p = waiting[id]
  waiting[id] = nil
  if p then p:resolve(answer or false) end
end)

-- In a thread. Nothing if the server does not answer.
local function ask(name, data, ms, event)
  last = last + 1
  local id, p = last, promise.new()
  waiting[id] = p
  SetTimeout(ms or 10000, function()
    if waiting[id] then waiting[id] = nil; p:resolve(false) end
  end)
  TriggerServerEvent(event or 'zex_character:ask', id, name, data)
  return Citizen.Await(p) or nil
end

-- The player ----------------------------------------------------------------------------------------

local function loading()
  return GetIsLoadingScreenActive() or ZexM.IsLoadingScreenShown ~= nil and ZexM.IsLoadingScreenShown()
end
local function holdLoading(yes)
  if ZexM.HoldLoadingScreenForCamera then ZexM.HoldLoadingScreenForCamera(yes) end
end
local function hideFromOthers(yes)
  if ZexM.SetPlayerHiddenFromOthers then ZexM.SetPlayerHiddenFromOthers(yes) end
end
-- The next person comes into the world unseen, and stays so until false: never seen before their clothes. this: the one of now
-- too. ZexM shows them again by itself after 20 seconds. Without it (an older ZexM), only the veil and the black screen hide them.
local function hideBody(yes, this)
  if ZexM.SetPlayerBodyHidden then ZexM.SetPlayerBodyHidden(yes, this == true) end
end
local function isPlaced()
  local ped = PlayerPedId()
  local p = ped and ped ~= 0 and GetEntityCoords(ped)
  return p and (math.abs(p.x) > 1.0 or math.abs(p.y) > 1.0)
end
local function isDead()
  if withZex then return zex:IsDead() end
  return IsEntityDead(PlayerPedId())
end
-- With zexframework, true under the loading screen when the creation is expected.
local function hasArrived()
  if withZex then return zex:HasArrived() end
  return not GetIsLoadingScreenActive() and isPlaced()
end

-- The screen ----------------------------------------------------------------------------------------

local pageReady = false
-- The open screen: { step, first, shop, identity, name, saved, before, origin, point, angle, view, cam, wardrobe }
--   busy: the character is being changed     leaving: the page is already gone     touched: not the character of before
--   picked: they chose the model themselves
local s = nil
local say   -- a message for the player, below

-- Where the server puts them. ZexM only takes them there once their character is made: never filmed before.
local goal
RegisterNetEvent('zex:arrival', function(p) goal = p end)
RegisterNetEvent('zex:arrivalMoved', function(p) goal = p end)
-- Moved far away, the ground comes after them: let go at once, they fall through the map. They are held until it is there,
-- 8 seconds at most, or until they die. Only waits when it is far.
local FAR, NO_GROUND = 100.0, 8000   -- metres; milliseconds
local heldPed   -- the character we hold
local function letGo()
  if heldPed and DoesEntityExist(heldPed) then FreezeEntityPosition(heldPed, false) end
  heldPed = nil
end
local function moveTo(to, heading)
  local ped, from, stop = PlayerPedId(), GetEntityCoords(PlayerPedId()), GetGameTimer() + NO_GROUND
  SetEntityCoords(ped, to.x, to.y, to.z, false, false, false, false)
  if heading then SetEntityHeading(ped, heading) end
  if from and (from.x - to.x) ^ 2 + (from.y - to.y) ^ 2 < FAR * FAR then return end
  letGo()
  heldPed = ped
  FreezeEntityPosition(ped, true)
  repeat Wait(50) until heldPed ~= ped or PlayerPedId() ~= ped or IsEntityDead(ped) or HasCollisionLoadedAroundEntity(ped) == true or GetGameTimer() >= stop
  if heldPed == ped then letGo() end
end
-- Waits until they are there and still, 20 seconds at most. Returns false if they are not.
local function settled(mine)
  local start, last, since, asked = GetGameTimer(), nil, nil, false
  local function near(p, to) return to and (p.x - to.x) ^ 2 + (p.y - to.y) ^ 2 < 400.0 end
  while s == mine and GetGameTimer() - start < 20000 do
    local p = GetEntityCoords(PlayerPedId())
    local there = p and (not goal or near(p, goal) or near(p, goal.safe) or near(p, goal.start))
    if there and last and #(p - last) < 0.05 then
      since = since or GetGameTimer()
      if GetGameTimer() - since >= 1000 then goal = nil return true end
    else since = nil end
    last = p
    if not there and not asked and GetGameTimer() - start > 5000 then
      asked = true
      local to = goal.safe or goal
      moveTo(to)
    end
    Wait(100)
  end
  goal = nil
  return false
end
local function gone(mine) return s ~= mine or mine.leaving end

-- The views: distance, height above the middle of the character, tilt, field of view. The first two can be changed in
-- config.lua. The page gets them when the screen opens, to draw its red line.
local VIEWS = {
  all     = { 2.70, 0.40, -4.0, 41.0 },
  top     = { 2.30, 0.50, -4.0, 38.5 },
  head    = { 1.50, 0.58, -2.0, 36.3 },
  middle  = { 1.90, 0.04, -4.0, 36.0 },
  legs    = { 2.40, -0.42, -6.0, 42.0 },
  feet    = { 1.70, -0.54, -10.0, 33.0 },
  summary = { 2.60, 0.38, -4.0, 43.0 },
}
for name, v in pairs(VIEWS) do
  local mine = type(Config.Cameras) == 'table' and Config.Cameras[name] or {}
  for i, key in ipairs({ 'Distance', 'Height' }) do
    local n, min, max = type(mine) == 'table' and mine[key], i == 1 and 0.5 or -2.0, i == 1 and 10.0 or 3.0
    if type(n) == 'number' and n >= min and n <= max then v[i] = n + 0.0
    elseif n ~= nil then
      print(('^3zex_character, config.lua: Cameras.%s.%s = %s is wrong, write a number from %s to %s. Used: %s.^7'):format(name, key, tostring(n), min, max, v[i]))
    end
  end
end
local GLIDE = 600   -- from one view to the next, in milliseconds. The page draws its red line with the same curve

-- Straight in front of the character, which stands in the middle of the screen.
local function film(v)
  local h = math.rad(s.point.h)
  local x, y, z = s.point.x - math.sin(h) * v[1], s.point.y + math.cos(h) * v[1], s.point.z + v[2]
  if not s.cam then
    s.cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', x, y, z, v[3], 0.0, s.point.h + 180.0, v[4], true, 2)
    RenderScriptCams(true, false, 0, true, true)
  else
    SetCamCoord(s.cam, x, y, z)
    SetCamRot(s.cam, v[3], 0.0, s.point.h + 180.0, 2)
    SetCamFov(s.cam, v[4])
  end
  s.shown = v
end

-- Glides to a view, a little at each image of the game. Nothing runs once it is there.
local function glide(mine, view, now)
  if now then mine.gliding = nil return film(VIEWS[view]) end
  local from, to, start, running = mine.shown, VIEWS[view], GetGameTimer(), mine.gliding ~= nil
  mine.gliding = function()
    local left = 1.0 - math.min(1.0, (GetGameTimer() - start) / GLIDE)
    local k, v = 1.0 - left ^ 5, {}
    for i = 1, 4 do v[i] = from[i] + (to[i] - from[i]) * k end
    film(v)
    return left <= 0.0
  end
  if running then return end
  CreateThread(function()
    repeat
      Wait(0)
      if gone(mine) or not mine.gliding then break end
    until mine.gliding()
    mine.gliding = nil
  end)
end

-- Empty hands, and no reticle: the interface of the game is hidden. Both come back with the player.
local UNARMED = 0xA2719263
local function inHand()
  local weapon = GetSelectedPedWeapon(PlayerPedId())
  weapon = math.type(weapon) == 'integer' and weapon & 0xFFFFFFFF or UNARMED
  return weapon ~= UNARMED and weapon ~= 0 and weapon or nil
end
-- From before the screen shows until it is gone: a click never throws a punch or fires (CutHits in config.lua). Once it is gone the player aims and
-- hits at once: only a button still held from the screen waits to be let go. ESC and P never open the pause menu (and its map) behind it, nor a
-- little after. The page still gets them.
local HITS, PAUSE, AFTER = Config.CutHits == false and {} or { 24, 25, 140 }, { 199, 200 }, 600
local function buttonHeld()
  for _, control in ipairs(HITS) do
    local down = IsDisabledControlPressed(0, control)
    if down and down ~= 0 then return true end
  end
  return false
end
local function cutControls(mine)
  CreateThread(function()
    local last, cut = GetGameTimer(), true
    while s == mine or not s and GetGameTimer() - last < AFTER do
      if s == mine then last = GetGameTimer()
      elseif cut and not buttonHeld() then
        cut = false
        for _, control in ipairs(HITS) do EnableControlAction(0, control, true) end   -- ZexM keeps a control off a moment longer
      end
      for _, control in ipairs(cut and HITS or {}) do DisableControlAction(0, control, true) end
      for _, control in ipairs(PAUSE) do DisableControlAction(0, control, true) end
      Wait(0)
    end
  end)
end
local function putWeaponAway(mine)
  local weapon = inHand()
  if not weapon then return end
  mine.weapon = mine.weapon or weapon
  SetCurrentPedWeapon(PlayerPedId(), 'WEAPON_UNARMED', true)
end
local function takeWeaponBack(mine)
  local ped = PlayerPedId()
  if mine.weapon and not isDead() and HasPedGotWeapon(ped, mine.weapon, false) then SetCurrentPedWeapon(ped, mine.weapon, false) end
end
local function hideHud(mine)
  local hidden = IsHudHidden()
  if hidden and hidden ~= 0 then return end   -- another resource hides it: not ours to show again
  mine.hud = true
  DisplayHud(false)
end

-- The camera where the character is now.
local function follow(mine)
  local p = GetEntityCoords(PlayerPedId())
  mine.away = nil
  if not mine.cam or not p then return end
  mine.point.x, mine.point.y, mine.point.z = p.x, p.y, p.z
  if not mine.gliding then film(mine.shown) end
end
-- The game moved the character (a step it was finishing): the camera goes with it. Further than that, only once they stay
-- there: the game hides them under the map while it makes a new model.
local NEAR, STILL = 0.5, 1000
local function stayOn(mine)
  local p = GetEntityCoords(PlayerPedId())
  if not mine.cam or not p then return end
  local d = #(vector3(mine.point.x, mine.point.y, mine.point.z) - p)
  if d < 0.02 then mine.away = nil
  elseif d <= NEAR then follow(mine)
  elseif mine.busy or not ZexM.IsPlayerModelReady() or not mine.away or #(mine.away.at - p) > 0.1 then mine.away = { at = p, since = GetGameTimer() }
  elseif GetGameTimer() - mine.away.since >= STILL then follow(mine) end
end

-- Still, facing the camera. Again each time the character changes: the game gives it new moves.
local function pose()
  local ped = PlayerPedId()
  SetEntityHeading(ped, (s.point.h + s.angle) % 360.0)
  FreezeEntityPosition(ped, true)
  SetEntityInvincible(ped, true)
  if ZexM.SetPlayerPosed then ZexM.SetPlayerPosed(true) end
  putWeaponAway(s)
end

-- Towards the last angle asked, a little at each image of the game. Nothing runs once it is there.
local function rotate(mine)
  if mine.rotating then return end
  mine.rotating = true
  CreateThread(function()
    local last = GetGameTimer()
    while not gone(mine) do
      Wait(0)
      if gone(mine) then break end
      local now = GetGameTimer()
      local left = (mine.goal - mine.angle + 180.0) % 360.0 - 180.0
      local there = math.abs(left) < 0.5
      mine.angle = there and mine.goal or (mine.angle + left * (1.0 - math.exp((last - now) / 60.0))) % 360.0
      last = now
      SetEntityHeading(PlayerPedId(), (mine.point.h + mine.angle) % 360.0)
      if there then break end
    end
    mine.rotating = false
  end)
end

-- Gives everything back, whatever happened: view, mouse, keyboard, moves.
local function close()
  if not s then return end
  local old = s
  s = nil
  if old.first then   -- twice: a server can limit the events, and nobody may stay alone
    TriggerServerEvent('zex_character:alone', false)
    SetTimeout(3000, function() if not s then TriggerServerEvent('zex_character:alone', false) end end)
  end
  SetNuiFocus(false, false)
  SendNUIMessage({ action = 'close' })
  if old.cam then
    RenderScriptCams(false, false, 0, true, true)
    DestroyCam(old.cam, false)
  end
  if ZexM.SetPlayerPosed then ZexM.SetPlayerPosed(false) end
  local ped = PlayerPedId()
  if old.point then SetEntityHeading(ped, old.point.h) end
  SetEntityInvincible(ped, false)
  FreezeEntityPosition(ped, false)
  if old.hud then DisplayHud(true) end
  takeWeaponBack(old)
  if ZexM.SetOtherNuiFramesVisible then ZexM.SetOtherNuiFramesVisible(GetCurrentResourceName(), true) end
  hideFromOthers(false)
  holdLoading(false)
end

-- Another person takes the place of this one in front of the player: the screen stays black until their clothes are on, so that
-- nobody is seen undressed. 20 seconds at most each time: a game that does not answer never leaves anyone in the dark.
local DARK = 20000
local dark, darks = false, 0
local function showAgain()
  if not dark then return end
  dark, darks = false, darks + 1
  DoScreenFadeIn(400)
end
local function stayDark()
  dark, darks = true, darks + 1
  local mine = darks
  SetTimeout(DARK, function() if darks == mine then showAgain() end end)
end
local function goDark()
  if not dark then
    if IsScreenFadedOut() then return end   -- another resource made it black: it is the one that shows it again
    DoScreenFadeOut(200)
  end
  stayDark()
  Wait(250)
end

local function fadedClose()
  DoScreenFadeOut(200)
  Wait(250)
  close()
  DoScreenFadeIn(400)
end

-- The character of when the screen opened. It is read from the game in its own thread: nothing waits for it
-- before a first change, and not even then if the server has kept the same one.
local function readLook()
  local look = { model = Look.Model(), body = {} }
  for name, value in pairs(Look.body) do look.body[name] = value end
  CreateThread(function()
    local ok, now = pcall(Look.Read)
    if look.outfit then return end
    local mine = ok and now and now.model == look.model
    look.outfit, look.partial = mine and now.outfit or '', mine and now.partial or nil
  end)
  return look
end
local function waitLook(mine, look, ms)
  if not look.outfit and mine.saved and mine.saved.model == look.model and not mine.touched then look.outfit = mine.saved.outfit end
  local stop = GetGameTimer() + (ms or 35000)
  while not look.outfit and not gone(mine) and GetGameTimer() < stop do Wait(50) end
  look.outfit = look.outfit or ''   -- too late to read it: it would be the next one
end

-- The character of before comes back, the others do not see it half made. Then the server may open again.
local function giveBack(mine)
  if mine.first then return end
  local before = mine.before
  if before and mine.touched then
    print(('zex_character: not kept, the clothes of before come back: %s'):format(before.outfit or '?'))
    hideFromOthers(true)
    hideBody(true)
    local ok, problem = pcall(function()
      Look.Settle()
      Look.Apply(before)
      if Look.Model() ~= before.model then Look.Apply(before) end
    end)
    if not ok then print(('^1zex_character: %s^7'):format(tostring(problem))) end
    hideBody(false)
    hideFromOthers(false)
  elseif before then Look.SetWholeBody(before.body) end
  ask('cancel')
end

-- Given up, at any moment: the page and the mouse at once, then the view, then the character of before.
local function leave()
  local mine = s
  if not mine or mine.leaving or mine.first then return end
  mine.leaving = true
  SetNuiFocus(false, false)
  SendNUIMessage({ action = 'close' })
  DoScreenFadeOut(200)
  Wait(250)
  if s == mine then close() end
  DoScreenFadeIn(400)
  if not mine.sent then giveBack(mine) end   -- sent: the answer of the server decides
end

-- At night, a soft light in front of the character. Only while the screen is open, and only on this screen.
local function light(mine)
  while s == mine do
    local hour = GetClockHours()
    if s.point and (hour >= 19 or hour < 7) then
      local p, h = s.point, math.rad(s.point.h + 20.0)   -- a little on the side: the face keeps its relief
      DrawLightWithRange(p.x - math.sin(h) * 1.8, p.y + math.cos(h) * 1.8, p.z + 1.1, 255, 244, 226, 4.5, 2.0)
      Wait(0)
    else
      Wait(1000)
    end
  end
end

-- The lists ---------------------------------------------------------------------------------------

local sexOf = {}
for _, p in ipairs(People) do sexOf[p[1]] = p[3] end
-- The two of the story are not in the list: the game starts with one of them.
local STORY = { ['0xFBF1DAE41545B75D'] = 'm', ['0x6B13B6B43F959856'] = 'f' }
local saidMale = {}
local function sexShown()
  local model = tostring(Look.Model())
  local known = sexOf[model] or STORY[model:upper():gsub('^0X', '0x')]
  if known ~= 'o' then return known end
  -- people.lua does not know: without it, nothing but what they already wear would be offered. The game is asked, and only
  -- a yes counts: when ZexM cannot read it, it says false too.
  if not saidMale[model] and type(IsPedMale) == 'function' and IsPedMale(PlayerPedId()) == true then saidMale[model] = true end
  return saidMale[model] and 'm' or known
end

local function placeOf(id)
  for _, p in ipairs(Places) do if p[1] == id then return p end end
end

-- What the game refused on a model, until the game is closed: marked on the screen, it stays in its list.
local refused = {}
-- The reasons of ZexM that are about the piece itself. The others (too slow, not ready) say nothing of it.
-- Nor does a copy of the clothes that failed in the game: "… perdues, dont 17 déjà par la copie".
local function isAboutThePiece(why)
  if (tonumber(tostring(why):match('dont (%d+) déjà par la copie')) or 0) > 0 then return false end
  -- An older ZexM undoes any piece that takes the place of another, like pants over shorts: the piece is good.
  if tostring(why):find('KIT (elle a changé aussi', 1, true) then return false end
  for _, reason in ipairs({ 'KIT', 'tête refusée', 'seraient perdues', 'va à la place', 'manquent', 'le jeu refuse de', "l'autre sexe" }) do
    if tostring(why):find(reason, 1, true) then return true end
  end
end

-- w: what can be worn on the model shown: { worn, pieces, bare, tabs }. Made whole, then given to s.wardrobe.
-- The pieces of a place, read when its tab is opened.
local function piecesOf(w, id)
  local place = placeOf(id)
  if w.pieces[id] or not place then return w.pieces[id] end
  local worn, model, list = w.worn[place[2]], Look.Model(), {}
  local proven = Proven(model, place[2])
  for _, p in ipairs(Look.Pieces(place[2], worn, proven)) do
    if not proven or proven[p.object] then list[#list + 1] = p
    elseif worn and worn.object == p.object then list[#list + 1] = { object = p.object, variants = { worn.variant } } end
  end
  w.pieces[id] = list
  return list
end

local function number(w, id)
  local worn = w.worn[placeOf(id)[2]]
  for i, p in ipairs(piecesOf(w, id)) do
    if worn and p.object == worn.object then
      for style, v in ipairs(p.variants) do if v == worn.variant then return i, style, #p.variants end end
      return i, 1, #p.variants
    end
  end
  return 0, 1, 0
end

-- The colors and the names of a list of pieces, from tints.lua: one for each, or false. Nothing if none is known.
local known = {}
local function ofEach(pieces, set)
  local list, some = {}, false
  for i, p in ipairs(pieces) do
    list[i] = set[p.object] or false
    some = some or list[i] ~= false
  end
  return some and list or nil
end
local function tintsOf(place)
  local at = place[2]
  if not known[at] then
    known[at] = {}
    for piece, color in (Tints[at] or ''):gmatch('(%x+)=([%x+]+)') do known[at][piece] = color end
  end
  return known[at]
end
-- What the game refused in this list: 'piece', or 'piece:style'.
local function refusedOf(pieces)
  local r, list = refused[Look.Model()], {}
  if not r then return nil end
  for i, p in ipairs(pieces) do
    if r[p.object] then list[#list + 1] = tostring(i) end
    for style, v in ipairs(p.variants) do if r[v .. p.object] then list[#list + 1] = i .. ':' .. style end end
  end
  return #list > 0 and list or nil
end

-- One choice can change several places: a head comes with its eyes, its teeth and its hair. Writes what is worn now, and
-- returns the other places changed: { { id, from, to, styles, tint }, … }. Numbers already given never move.
local function otherPlaces(w, id, now)
  local shown, list = {}, {}
  for _, tab in pairs(w.tabs) do for _, name in ipairs(tab.parts) do shown[name] = true end end
  for _, place in ipairs(Places) do
    local name, old, new = place[1], w.worn[place[2]], now[place[2]]
    if name ~= id and (old and old.variant .. old.object) ~= (new and new.variant .. new.object) then
      local i, style = 0, 1
      if shown[name] then i, style = number(w, name) end
      w.worn[place[2]] = new
      if shown[name] then
        local pieces, mine = piecesOf(w, name), nil
        for _, p in ipairs(pieces) do if new and p.object == new.object then mine = p end end
        if new and not mine then
          mine = { object = new.object, variants = {} }
          pieces[#pieces + 1] = mine
        end
        local known = not new
        for _, v in ipairs(mine and mine.variants or {}) do known = known or v == new.variant end
        if not known then mine.variants[#mine.variants + 1] = new.variant end
        local to, toStyle, styles = number(w, name)
        list[#list + 1] = { id = name, from = { i = i, style = style }, to = { i = to, style = toStyle }, styles = styles, tint = new and tintsOf(place)[new.object] }
      end
    end
  end
  return #list > 0 and list or nil
end

-- The photos that came with the server: photos_server.lua. Their list is asked when the screen opens, and each photo only
-- when the page shows it.
local photos = { has = {} }   -- has: 'place piece' → the bodies with a photo, 'mf'
local function readPhotoList()
  photos.asking = true
  local d = ask('list', photos.version, 5000, 'zex_character:photo')
  photos.asking = false
  if not d or not d.list then return end   -- no answer, or still the same
  photos.version, photos.has = d.version, {}
  for line in d.list:gmatch('[^\n]+') do
    local place, body, pieces = line:match('^(%S+) (%a) (.+)$')
    for piece in (pieces or ''):gmatch('%x+') do
      local key = place .. ' ' .. piece
      photos.has[key] = (photos.has[key] or '') .. body
    end
  end
end
-- The list comes before the pieces, if it comes at once.
local function waitPhotoList()
  local stop = GetGameTimer() + 1000
  while photos.asking and GetGameTimer() < stop do Wait(0) end
end
-- The name of a photo on this model: the one on its own body, otherwise another. Nothing if there is none.
local function photoOf(name, piece)
  local bodies = photos.has[name .. ' ' .. piece]
  if not bodies then return nil end
  local sex = sexOf[Look.Model()]
  return ('%s_%s_%s'):format(name, sex and bodies:find(sex, 1, true) and sex or bodies:sub(1, 1), piece)
end
local function photoOfPiece(name, object, variant) return photoOf(name, variant .. object) or photoOf(name, object) end
local function photoOfPerson(model) return photoOf('person_head', model:sub(3)) end
-- For each piece, one bit for each style with its photo. Nothing if there is none at all.
local function photosOf(name, pieces)
  local list, some = {}, false
  for i, p in ipairs(pieces) do
    list[i] = 0
    for style = 1, math.min(30, #p.variants) do
      if photoOf(name, p.variants[style] .. p.object) or style == 1 and photoOf(name, p.object) then list[i] = list[i] | 1 << (style - 1) end
    end
    some = some or list[i] ~= 0
  end
  return some and list or nil
end

-- What is worn covers this part of the body: 'top' or 'bottom'.
local function isCovered(worn, part)
  for at, on in pairs(worn) do if IsCovering(at, on, part) then return true end end
  return false
end
local function copy(worn) local l = {}; for at, on in pairs(worn) do l[at] = on end return l end
-- The last complete outfit seen on this screen. The top only counts if they did not take it off themselves.
local function remember(mine, worn)
  if not isCovered(worn, 'bottom') then return end
  local outfit = Look.Outfit()
  if outfit and outfit ~= '' then mine.good = { model = Look.Model(), worn = copy(worn), top = isCovered(worn, 'top') } end
end

local function canBeNone(w, place)
  if place[4] == 'always' then return w.bare[place[2]] == true end   -- nothing there at first: it can be undone
  if place[4] ~= 'bottom' then return true end
  for _, other in ipairs(Places) do
    local on = other ~= place and other[4] == 'bottom' and w.worn[other[2]]
    if on and IsCovering(other[2], on, 'bottom') then return true end
  end
  return false
end

-- The numbers of the pieces of a list that are swimwear, or nil. Swimwear: more_fits.lua.
local function swimwearOf(w, name)
  local bodies, list = Swimwear[placeOf(name)[2]], {}
  if not bodies or Config.SwimwearTab ~= true then return nil end
  for i, p in ipairs(piecesOf(w, name)) do
    for _, codes in pairs(bodies) do
      if codes:find(p.object, 1, true) then list[#list + 1] = i break end
    end
  end
  return #list > 0 and list or nil
end

-- The model and the body: always there, known at once.
local function firstRubrics()
  local list = { { id = 'person', category = 'person' } }
  for _, zone in ipairs(Look.ZoneOrder) do
    list[#list + 1] = { id = zone, category = 'body' }
  end
  return list
end

-- Only what this model can wear, and only where there is something to choose. Nothing if it is not wanted any more.
local function makeWardrobe(worn, stop)
  local w, list = { worn = worn, pieces = {}, bare = {}, tabs = {}, sets = {} }, firstRubrics()
  if type(ZexM.GetOutfitPlaces) ~= 'function' then return w, list end
  Look.FindBodies(worn, sexShown())
  local seen = Look.Places()
  for i, p in ipairs(Places) do
    local on, shown = worn[p[2]], Look.IsShown(p[2])
    w.bare[p[2]] = not on
    local proven = Proven(Look.Model(), p[2])
    local useful = shown and not proven and #Look.Fitting(p[2]) > (Config.MorePieces == true and 7 or 8)
    if shown and not useful and (on or (seen[p[2]] or 0) > 0 or proven) and not (proven and not next(proven)) then
      local pieces = piecesOf(w, p[1])
      useful = #pieces > (on and 1 or 0) or on and (#pieces[1].variants > 1 or canBeNone(w, p))
    end
    if useful then
      local id = p.of or p.with or p[1]
      local tab = w.tabs[id]
      if not tab then
        tab = { id = id, category = p[3], parts = {} }
        w.tabs[id], list[#list + 1] = tab, tab
      end
      tab.parts[#tab.parts + 1] = p[1]
      if swimwearOf(w, p[1]) then
        tab.swim = tab.swim or {}
        tab.swim[#tab.swim + 1] = p[1]
      end
    end
    if i % 8 == 0 then   -- a few at each image
      Wait(0)
      if stop() then return end
    end
  end
  -- Teeth alone are not a face: without a head or eyes to choose, this model keeps its own and nothing is shown.
  if not w.tabs.head and not w.tabs.eyes then
    for i = #list, 1, -1 do if list[i].category == 'face' then table.remove(list, i) end end
  end
  return w, list
end

-- The two lines of a zone of the body, or nothing if it is not one.
local function slidersOf(id)
  for _, zone in ipairs(Look.ZoneOrder) do
    if zone == id then
      local sliders = {}
      for i, kind in ipairs({ 'fat', 'muscle' }) do
        local name = zone .. '_' .. kind
        sliders[i] = { id = name, min = Look.Min, max = Look.Max(zone, kind), value = Look.body[name] or 0 }
      end
      return sliders
    end
  end
end

-- variants: for each piece, how many it has. refused: what the game refused, 'piece' or 'piece:style'.
local function partOf(w, name)
  local place, i, style = placeOf(name), number(w, name)
  local pieces, variants = w.pieces[name], {}
  for k, p in ipairs(pieces) do variants[k] = #p.variants end
  return { id = name, with = place.with, color = place.color, part = place.part, side = place.side, variants = variants, photos = photosOf(name, pieces),
    tints = place.color and ofEach(pieces, tintsOf(place)) or nil, names = ofEach(pieces, PieceNames[place[2]] or {}), refused = refusedOf(pieces),
    canBeNone = canBeNone(w, place), current = i, style = style, swim = swimwearOf(w, name) }
end

-- Everything the page has to know, in one message: the tabs, all their pieces, what is worn, the body. No screen asks for
-- its own list: none can open empty. The page asks for this again if it did not come ('lists').
-- The plain clothes under the others (UnderMen, UnderWomen): their numbers, so that "Take off" never leaves anyone naked.
local function underOf(w)
  local sex, under = sexShown(), {}
  for name, code in pairs(sex == 'm' and Config.UnderMen or sex == 'f' and Config.UnderWomen or {}) do
    local object, pieces = tostring(code):upper():sub(-8), placeOf(name) and Look.IsShown(placeOf(name)[2]) and w.pieces[name]
    for i, p in ipairs(pieces or {}) do if p.object == object then under[name] = i end end
  end
  return next(under) and under or nil
end
local function listsOf(mine, w, list)
  local parts, sliders = {}, {}
  for _, tab in ipairs(list) do
    for _, name in ipairs(tab.parts or {}) do
      parts[#parts + 1] = partOf(w, name)
      if #parts % 12 == 0 then   -- a few at each image
        Wait(0)
        if gone(mine) then return nil end
      end
    end
    local lines = slidersOf(tab.id)
    if lines then table.move(lines, 1, #lines, #sliders + 1, sliders) end
  end
  return { action = 'rubrics', rubrics = list, parts = parts, sliders = sliders, model = Look.Model(), swimwear = Config.SwimwearTab == true,
    under = underOf(w), aside = mine.aside, try = Config.TryOnHover == true }
end
-- They are still coming: the model and the body are already there.
local function sendNoLists()
  local sliders = {}
  for _, zone in ipairs(Look.ZoneOrder) do local lines = slidersOf(zone) table.move(lines, 1, #lines, #sliders + 1, sliders) end
  SendNUIMessage({ action = 'rubrics', rubrics = firstRubrics(), sliders = sliders, model = Look.Model(), swimwear = Config.SwimwearTab == true, reading = true })
end

-- The lists of the model shown, made whole then sent. A new model stops it. Until then the page says that they are coming,
-- and never shows a 0. It has no end: the game may be slow, the lists still come.
local function showRubrics(mine)
  mine.wardrobe, mine.lists, mine.turn = nil, nil, (mine.turn or 0) + 1
  local turn = mine.turn
  local function stop() return gone(mine) or mine.turn ~= turn end
  CreateThread(function()
    local start = GetGameTimer()
    while not stop() do
      local ok, problem = pcall(function()
        if not Look.IsCatalogWhole() then
          sendNoLists()
          if not Look.WaitCatalog(30000, stop) then error('the game has not given its whole list of pieces yet', 0) end
        end
        local worn = Look.Worn(0)
        if not next(worn) then
          sendNoLists()
          worn = Look.Worn()
        end
        if stop() then return end
        if not next(worn) then error('the game has not read the clothes worn yet', 0) end
        local read = GetGameTimer()
        local w, list = makeWardrobe(worn, stop)
        local lists = w and listsOf(mine, w, list)
        if not lists or stop() then return end
        print(('zex_character: the lists are ready after %d ms (list and clothes read: %d ms): %d places'):format(GetGameTimer() - start, read - start, #lists.parts))
        remember(mine, worn)
        mine.wardrobe, mine.lists = w, lists
        SendNUIMessage(lists)
      end)
      if mine.lists or stop() then return end
      print(('^3zex_character: the lists are not ready: %s. Asked again.^7'):format(tostring(problem)))
      if ok then return end
      sendNoLists()
      Wait(1000)
    end
  end)
end

-- What they may choose. The one they already have is never refused. sex: the one written in the identity, not yet sent.
local function isAllowed(model, sex)
  return sexOf[model] ~= nil and (Config.AnyModel ~= false or sexOf[model] == (sex or s.identity and s.identity.sex))
end
local function isOwn(model) return model == (s.before or s.saved or {}).model end

-- The model shown first, for a man and for a woman; if one does not load, the next.
local FIRST = { m = { '0x0520920FDF951443' }, f = {} }
for _, p in ipairs(People) do local l = FIRST[p[3]]; if l and #l < 4 then l[#l + 1] = p[1] end end

local function showIdentity()
  s.step = 'identity'
  SendNUIMessage({ action = 'identity', rules = rules, identity = s.identity, test = s.test, first = s.first == true, model = Look.Model(), sex = sexShown(), cameras = VIEWS })
end

-- The person can be seen again. unsafe: nobody could be dressed, not even the one of before. The veil stays, under the choices:
-- another person can still be chosen, or the screen left.
local function unveil(mine)
  if mine.unsafe then return end
  if mine.hidden then
    mine.hidden = nil
    if not mine.leaving then hideBody(false) end   -- leaving: giveBack shows them, once they are the one of before
  end
  if mine.veiled then
    mine.veiled = nil
    SendNUIMessage({ action = 'veil', on = false })
  end
end

-- Another person is about to take the place of this one: the veil is up before it starts, and stays until all their clothes are
-- on (unveil). The page says when nothing can be seen through it any more, 1 second at most. A page of yours, made from an older
-- one, does not say it: 250 ms, the time it takes.
local pageTells
local function coverPerson(mine)
  mine.hidden = true
  hideBody(true)
  if mine.veiled then return end
  mine.veiled, mine.covered = true, nil
  SendNUIMessage({ action = 'veil', on = true, tell = true })
  local last = GetGameTimer() + (pageTells and 1000 or 250)
  while not mine.covered and not gone(mine) and GetGameTimer() < last do Wait(0) end
end
RegisterNUICallback('veiled', function(_, answer)
  if s then s.covered = true end
  answer(true)
end)

-- All the pieces are on: the game says the same thing for 300 ms. 3 seconds at most.
local function allOn(mine)
  if sexShown() == 'a' then return end
  local last, since, stop = nil, GetGameTimer(), GetGameTimer() + 3000
  while not gone(mine) and GetGameTimer() < stop do
    local now = ZexM.GetPlayerOutfitState() ~= 'en cours' and ZexM.GetPlayerOutfitPieces() or nil
    if not now or now ~= last then last, since = now, GetGameTimer() end
    if now and GetGameTimer() - since >= 300 then return end
    Wait(0)
  end
end

local dressPerson, personBefore
-- The screen at once; the model of the identity and the lists arrive in it. opening: nothing is on the screen yet.
-- again: the page was loaded a second time, it has lost its lists.
local function showCharacter(opening, again)
  local mine, sex, model = s, s.identity.sex, Look.Model()
  -- Another sex chosen, or nothing chosen yet: a model of this sex. Otherwise the model stays.
  local other = not isAllowed(model) and not isOwn(model)
    or s.unsafe   -- nobody could be dressed yet: someone else
    or not s.picked and s.sex ~= sex and sexOf[model] ~= sex and (sexOf[model] == 'm' or sexOf[model] == 'f' or not isOwn(model))
  local known = not again and not other and s.origin and s.turn   -- its lists are already here, or on their way
  s.step, s.sex = 'character', sex
  if opening ~= true then
    s.goal = 0.0
    if s.angle ~= 0.0 then rotate(s) end
  end
  SendNUIMessage({ action = 'character', opening = opening == true, name = s.name, first = s.first == true, test = s.test, shop = s.shop, identity = s.identity,
    model = model, loading = not known, changing = other, cameras = VIEWS })
  if known then return end
  mine.turn = (mine.turn or 0) + 1
  CreateThread(function()
    while mine.busy and not gone(mine) do Wait(50) end
    if gone(mine) then return end
    mine.busy = true
    local ok, problem = pcall(function()
      if other then
        if mine.before then waitLook(mine, mine.before) end
        if gone(mine) then return end
        mine.touched, mine.origin, mine.aside = true, nil, nil
        coverPerson(mine)
        if gone(mine) then return end
        local outfit = Look.Outfit()
        for _, m in ipairs(FIRST[sex] or FIRST.m) do if gone(mine) or Look.SetModel(m, nil, function() return gone(mine) end) then break end end
        if gone(mine) then return end
        if dressPerson(mine) ~= false then mine.unsafe = nil
        elseif not gone(mine) then
          personBefore(mine, model, outfit)
          say('error', 8, 'model_failed')
        end
        if gone(mine) then return end
        Look.SetWholeBody(Look.body, true)
        follow(mine)
      end
      pose()
      -- For the end if nothing changes, and for this model if it comes back.
      if not mine.origin then mine.origin, mine.changed = mine.before and not mine.touched and mine.before or readLook(), false end
    end)
    mine.busy = false
    unveil(mine)
    if gone(mine) then return end
    if not ok then print(('^1zex_character: %s^7'):format(tostring(problem))) end
    showRubrics(mine)
  end)
end

-- The creation opened before the clothes of its first person: seen as soon as the game says they are on.
local notOn
local function watchClothes(mine)
  while mine.unsafe and not gone(mine) do
    Wait(100)
    if not mine.busy and not notOn() then
      allOn(mine)
      if mine.unsafe and not mine.busy and not gone(mine) and not notOn() then
        mine.unsafe = nil
        unveil(mine)
      end
    end
  end
end

local onDeath, checkLater

-- The clothes the server keeps, as long as the character does not wear them: the game refused them, or took them off again.
-- What is worn then is not theirs: it never replaces what is kept if they change nothing.
local notBack = nil
local without = false   -- they play with another person than theirs
local neverOn = false   -- the game never put them on: what is worn came with the model, it is no uniform
local function sayNotBack(text)
  CreateThread(function()
    while loading() do Wait(500) end
    say('error', 12, text or 'arrival_clothes')
  end)
end

-- What the server has just kept, or given back at the arrival, is watched for some seconds, without waiting: the game
-- can take it off again, and it is asked again. Another resource can change it too: that is its right, the server only writes it.
local turn = 0   -- one more each time the character is read again from the server
local dressing = false   -- they do not wear the clothes of this character yet
local function keepClothes(look, when)
  local mine, clothes = turn, Undress.turn
  notBack, neverOn = look, false
  CreateThread(function()
    local ok, back, missing, other = pcall(Look.Keep, look, function() return turn ~= mine or Undress.turn ~= clothes or s ~= nil or isDead() end)
    if notBack ~= look then return end
    if not ok then print(('^1zex_character: %s^7'):format(tostring(back))) end
    if ok and back then notBack = nil return end
    if not ok or back == nil then return end   -- stopped: the screen looks at it again when it opens
    local what = table.concat(missing, ' ')
    print(('^3zex_character: the clothes %s (%s): %s. What is kept does not change.^7'):format(
      other and 'were changed by another resource' or 'did not stay', when, what))
    ask('notBack', { missing = what, why = tostring(ZexM.GetPlayerOutfitState()), when = when, other = other == true })
    if other then notBack = nil else sayNotBack() end
  end)
end

-- The page may never show (a browser or a graphics card that gives no image): nobody stays in front of nothing.
-- ZexM says if something of the pages is really on the screen. An older one says nothing: as before.
local SLOW_PAGE, NO_PAGE = 8000, 45000   -- ZexM tries its other ways first: about 30 seconds
local function pageSeen()
  if type(ZexM.IsNuiVisible) ~= 'function' then return true end
  return ZexM.IsNuiVisible() ~= false
end
-- Drawn by ZexM itself: a help or a notification could be a page too. For a second: said again while it is true.
local function sayWithoutPage(name)
  BeginTextCommandPrint('STRING')
  AddTextComponentSubstringPlayerName(((words[name] or name):gsub('%%s', type(Config.Change) == 'table' and Config.Change.Command or 'perso')))
  EndTextCommandPrint(1200, true)
end
-- They play with the person they have now. Nothing is kept: the creation comes back the next time they join, or with /perso.
local missing = nil   -- what the server said at the start; kept until the character exists
local function playWithout(why)
  print(('^3zex_character: the creation screen did not open (%s). The player enters with a temporary character, nothing is kept.^7'):format(why))
  missing = nil
  CreateThread(function()
    ask('later')
    for _ = 1, 20 do sayWithoutPage('page_off') Wait(1000) end
  end)
end

-- d: { step, first, identity, name }. Returns false if it could not open.
local function open(d)
  if s then return end
  local mine = { step = d.step, first = d.first, canIdentity = d.step == 'identity', identity = d.identity, name = d.name,
    shop = d.shop, saved = d.look, test = d.test == true, sex = d.identity and d.identity.sex, angle = 0.0, goal = 0.0 }
  s = mine
  cutControls(mine)
  local behind = loading()
  local limit = GetGameTimer() + 15000
  while not pageReady and GetGameTimer() < limit do Wait(100) end
  if not pageReady or not Look.Can() then   -- better to play without a character than to stay stuck
    close()
    showAgain()
    local why = pageReady and 'this version of ZexM cannot change the model' or 'the page did not load'
    if d.first and not pageReady then playWithout(why)
    else print(('^3zex_character: the creation screen did not open (%s). It will try again the next time they join.^7'):format(why)) end
    if not d.first then TriggerServerEvent('zex_character:refused') end
    return false
  end
  local bare = false   -- the first person of a creation, and nobody can say they are dressed: black until the veil is up
  if not behind then
    dark, darks = false, darks + 1   -- black from here to the end of this function
    DoScreenFadeOut(300)
    Wait(350)
  end
  local ok, problem = pcall(function()
    if s ~= mine then return end
    hideFromOthers(true)
    if d.first then TriggerServerEvent('zex_character:alone', true) end
    if not d.first then
      if notBack and Look.Other(notBack.outfit) and (not neverOn or Look.ByAnother()) then notBack = nil end   -- a uniform: they keep it, and get it back if they quit
      if notBack and d.look and notBack.model == Look.Model() and d.look.model == notBack.model then   -- a last try, behind the black screen
        local again = { model = d.look.model, outfit = d.look.outfit, body = d.look.body }
        local ran, back = pcall(Look.Apply, again)
        local missing = ran and back and Look.Missing(again.outfit)
        if missing and #missing == 0 then notBack = nil end
        mine.notTheirs = notBack ~= nil
      end
      -- Not even their person: saving without choosing anything keeps the one they had.
      mine.notThem = d.look ~= nil and Look.Model() ~= d.look.model and (without or notBack ~= nil and notBack.model == d.look.model)
      if s ~= mine then return end
      s.before = readLook()
    end
    local there = not d.first or settled(mine)
    if s ~= mine then return end
    if not there then
      print('^3zex_character: the character is not at the arrival point yet. The camera will go with it.^7')
      say('error', 10, 'arrival_model')
    end
    local ped = PlayerPedId()
    local p, h = GetEntityCoords(ped), GetEntityHeading(ped)
    -- The side of the game camera is free: no wall between ours and the character.
    local g = not behind and GetGameplayCamCoord()
    if g and (g.x - p.x) ^ 2 + (g.y - p.y) ^ 2 > 0.25 then h = math.deg(math.atan(-(g.x - p.x), g.y - p.y)) % 360.0 end
    s.point = { x = p.x, y = p.y, z = p.z, h = h }
    bare = d.first and notOn() ~= nil
    if bare then   -- before our camera: the loading screen leaves as soon as it films
      mine.unsafe = true
      if behind then DoScreenFadeOut(0) end
    end
    hideHud(s)
    pose()
    film(VIEWS.all)
    CreateThread(readPhotoList)
    if ZexM.SetOtherNuiFramesVisible then ZexM.SetOtherNuiFramesVisible(GetCurrentResourceName(), false) end
    holdLoading(false)
    local stop = GetGameTimer() + 25000
    while s == mine and loading() and GetGameTimer() < stop do Wait(50) end
    if s ~= mine then return end
    pose()
    if s.step == 'identity' then showIdentity() else showCharacter(true) end
    SetNuiFocus(true, true)
    s.focused = true
    if bare then
      coverPerson(mine)
      CreateThread(function() watchClothes(mine) end)
    end
  end)
  if bare and behind then DoScreenFadeIn(300) end
  if not ok then
    print(('^1zex_character: %s^7'):format(tostring(problem)))
    if s == mine then close() end
    if not d.first then TriggerServerEvent('zex_character:refused') end
  end
  if DrawLightWithRange then CreateThread(function() light(mine) end) end
  CreateThread(function()
    -- ZexM took the mouse back (a menu of the game, ESC): never a screen that answers nothing. The first creation
    -- asks for it again, the others close.
    local without, n, unseen, last = 0, 0, 0, GetGameTimer()
    while not gone(mine) do
      Wait(200)
      if gone(mine) then return end
      if isDead() then return onDeath() end
      n = n + 1
      -- A PC that freezes for ten seconds has not shown nothing for ten seconds: half a second at most each time.
      local now = GetGameTimer()
      if mine.focused then unseen = pageSeen() and 0 or unseen + math.min(500, now - last) end
      last = now
      if mine.reloaded == 1 then unseen, mine.reloaded = 0, 2 end   -- a new browser gets its time, once
      if unseen >= NO_PAGE then
        if not mine.first then
          sayWithoutPage('page_off')
          return leave()
        end
        mine.leaving = true
        fadedClose()
        return playWithout('the page is there, and nothing of it is on the screen')
      elseif unseen >= SLOW_PAGE and n % 5 == 0 then sayWithoutPage('page_slow') end
      stayOn(mine)
      if n % 5 == 0 then putWeaponAway(mine) end   -- the game sometimes gives a new model its weapon back
      without = mine.focused and not IsNuiFocused() and without + 1 or 0
      if without > 0 and mine.first then
        if not IsPauseMenuActive() then SetNuiFocus(true, true) end   -- under a menu of the game, it is refused
      elseif without > 1 then return leave() end
    end
  end)
  -- Behind the black screen: it shows with its lists. Too long, it shows anyway and says that they are coming.
  local last = GetGameTimer() + 15000
  while ok and not behind and s == mine and mine.step == 'character' and not mine.lists and GetGameTimer() < last do Wait(50) end
  if not behind then DoScreenFadeIn(500) end
  return ok
end

-- What the page asks --------------------------------------------------------------------------------
--
-- One change of the character at a time. Asked during another one: refused at once, never kept for later.
-- f returns the answer, and what to do once it is sent.
local function onPage(name, f)
  RegisterNUICallback(name, function(d, answer)
    local mine = s
    if not mine or mine.leaving or mine.busy then return answer({ ok = false, text = words.wait, busy = mine and mine.busy or nil }) end
    mine.busy = true
    local ok, r, after = pcall(f, type(d) == 'table' and d or {}, mine)
    mine.busy = false
    unveil(mine)
    if not ok then print(('^1zex_character (%s): %s^7'):format(name, tostring(r))) end
    answer(ok and r or { ok = false, text = not ok and words.game_no_answer or nil })
    if ok and after and not gone(mine) then after(mine) end
  end)
end
-- These answer at once, even during a change.
local function onAsk(name, f)
  RegisterNUICallback(name, function(d, answer)
    if not s or s.leaving then return answer(false) end
    local ok, r = pcall(f, type(d) == 'table' and d or {})
    if not ok then print(('^1zex_character (%s): %s^7'):format(name, tostring(r))) end
    answer(ok and r or false)
  end)
end

RegisterNUICallback('ready', function(d, answer)
  pageReady, pageTells = true, type(d) == 'table' and d.veil == true
  if next(words) then SendNUIMessage({ words = words, lang = lang }) end
  answer(true)
  -- The browser stopped and came back while the screen was open: the new page knows nothing. Without this, the player keeps
  -- a mouse on an empty screen.
  if s and s.focused and not s.leaving then
    s.reloaded = s.reloaded or 1
    if s.step == 'identity' then showIdentity() else showCharacter(true, true) end
    if s.veiled then SendNUIMessage({ action = 'veil', on = true }) end
    SetNuiFocus(true, true)
  end
end)

onPage('identity', function(d, mine)
  if not mine.canIdentity then return { ok = false, text = words.wait } end
  local r = ask('identity', d)
  if not r then return { ok = false, text = words.no_answer } end
  if not r.ok or gone(mine) then return r end
  s.identity, s.name = r.identity, r.name
  return { ok = true }, showCharacter
end)

-- d.id: the models ('person'), or one tab. d.ids: several tabs, all in one answer.
onAsk('rubric', function(d)
  local mine, w = s, s.wardrobe
  if d.id == 'person' then
    local list, with, some = {}, {}, false
    waitPhotoList()
    if gone(mine) then return nil end
    for _, p in ipairs(People) do
      if mine.canIdentity or isAllowed(p[1]) then
        list[#list + 1], with[#with + 1] = p, photoOfPerson(p[1]) ~= nil
        some = some or with[#with]
      end
    end
    return { models = list, any = Config.AnyModel ~= false, photos = some and with or nil, current = Look.Model() }
  end
  if mine.step ~= 'character' then return nil end
  local parts, sliders, n = {}, {}, 0
  for _, id in ipairs(type(d.ids) == 'table' and d.ids or { d.id }) do
    local lines = slidersOf(id)
    if lines then table.move(lines, 1, #lines, #sliders + 1, sliders)
    elseif not w then return { reading = true }
    elseif w.tabs[id] then
      for _, name in ipairs(w.tabs[id].parts) do
        parts[#parts + 1], n = partOf(w, name), n + 1
        if n % 4 == 0 then   -- a few at each image
          Wait(0)
          if gone(mine) then return nil end
          if mine.wardrobe ~= w then return { reading = true } end
        end
      end
    end
  end
  return { parts = parts, sliders = sliders }
end)

-- The page has not got the lists: the same message again, with what is worn now. false: they are not ready, they will come.
onAsk('lists', function()
  local mine, w = s, s.wardrobe
  if not w then return false end
  local lists = listsOf(mine, w, mine.lists.rubrics)
  return lists and mine.wardrobe == w and lists or false
end)

-- One photo, for what the page shows: d.id and d.model, or d.id, d.i and d.style.
onAsk('photo', function(d)
  local w, name = s.wardrobe, nil
  if d.id == 'person' then name = sexOf[d.model] and photoOfPerson(d.model)
  else
    local p = w and w.pieces[d.id] and w.pieces[d.id][math.tointeger(d.i) or 0]
    local variant = p and p.variants[math.tointeger(d.style) or 1]
    name = variant and photoOfPiece(d.id, p.object, variant)
  end
  if not name then return nil end
  Wait(60)   -- the server answers 20 questions per second
  return { image = ask('file', name, 5000, 'zex_character:photo') }
end)

-- Refused by the game on this model: marked. Returns what the page marks, 'piece' or 'piece:style'.
local function mark(w, at, piece, i, style)
  local model, worn = Look.Model(), w.worn[at]
  local onlyStyle = worn and worn.object == piece.object
  refused[model] = refused[model] or {}
  refused[model][onlyStyle and piece.variant .. piece.object or piece.object] = true
  return onlyStyle and i .. ':' .. style or tostring(i)
end

-- What is really worn is read again after each choice, and the page gets what is different: an older ZexM can undo a piece
-- up to 8 seconds after it said "done" (Look.IsChecked). Nothing is saved before the end. Another choice may be made
-- meanwhile: it starts its own check. c: the piece just put on, nil if there is none.
local CHECK = 9000   -- milliseconds
function checkLater(mine, w, c)
  local turn, start, undone = mine.check, GetGameTimer(), false
  mine.checking = turn
  local function over() return gone(mine) or mine.check ~= turn or mine.wardrobe ~= w end
  CreateThread(function()
    local state
    repeat
      Wait(100)
      if over() then return end
      state = ZexM.GetPlayerOutfitState()
      undone = undone or state == 'en cours'
      local read = state ~= 'en cours' and (undone or Look.IsChecked() and next(Look.Worn(0)))
    until read or GetGameTimer() - start > (undone and 30000 or CHECK)
    if undone then Wait(300) end
    if over() then return end
    mine.checking = nil
    local now = Look.Worn(0)
    if not next(now) then return end
    local on = c and now[c.place]
    local lost = c and not (on and on.object == c.piece.object)   -- the game may put another style of it
    local also = otherPlaces(w, nil, now)
    if not also then return end
    local about = lost and isAboutThePiece(state)
    if lost then print(('zex_character: %s was not kept: %s'):format(c.id, tostring(state))) end
    SendNUIMessage({ action = 'worn', also = also, id = lost and c.id or nil, text = (lost or undone) and (about and words.refused_one or words.try_again) or nil,
      refused = about and mark(w, c.place, c.piece, c.i, c.style) or nil })
  end)
end

-- What the new piece replaces is taken off first, behind a veil, and what can stay
-- with it comes back after. Returns true, or false and why: the caller then puts everything back.
local function rule(name)   -- Config.TakeOffFirst, for an older ZexM only
  local c = type(Config.TakeOffFirst) == 'table' and not Look.IsChecked() and Config.TakeOffFirst[name]
  return type(c) == 'table' and type(c.Off) == 'table' and c or nil
end
local function swap(mine, place, piece, first)
  mine.veiled = true
  SendNUIMessage({ action = 'veil', on = true })
  Wait(250)
  local worn, back = Look.Worn(0), {}
  for _, name in ipairs(first) do
    local at = placeOf(name)
    local on = at and at ~= place and worn[at[2]]
    if on then
      local ok, why = Look.Wear(at[2], nil, on)
      local now = ok and Look.Calm(6000)
      if gone(mine) then return false end
      if not now or now[at[2]] then return false, ok and 'the piece before it stays on' or why end
      for _, again in ipairs((rule(place[1]) or {}).Back or {}) do if again == name then back[#back + 1] = { at[2], on } end end
    end
  end
  local ok, why = Look.Wear(place[2], piece, worn[place[2]])
  if ok then ok, why = Look.Confirm(place[2], piece) end
  if not ok or gone(mine) then return false, why end
  local with = Look.Outfit()
  for _, b in ipairs(back) do
    local done = Look.Wear(b[1], b[2])
    if done then done = Look.Confirm(b[1], b[2]) end
    local now = Look.Worn(0)[place[2]]
    if gone(mine) then return false end
    if not done or not now or now.object ~= piece.object then   -- the new piece counts more
      Look.PutBack(with, function() return gone(mine) end)
      if gone(mine) then return false end
    end
  end
  return true
end
-- The game took off something that has nothing to do with the choice, like a skirt for a necklace: it is put back.
-- Returns what is worn. Or nil and a place: it does not stay with the new piece, and without it they would be undressed, or an
-- accessory would have cost them a piece of clothing.
local function bringBack(mine, w, place, piece, now)
  local with
  for _, p in ipairs(Places) do
    local old, parts, related = w.worn[p[2]], Covers[p[2]], p == place
    for part in pairs(parts or {}) do related = related or Covers[place[2]] and Covers[place[2]][part] end
    local cost = old and place[3] == 'accessories' and p[3] == 'clothes' and not (piece and Look.IsApart(piece.object, old.object))
    related = related and not cost
    if old and parts and not related and not now[p[2]] then
      with = with or Look.Outfit()
      if (parts.top or parts.bottom) and not mine.veiled then   -- nobody sees them undressed
        mine.veiled = true
        SendNUIMessage({ action = 'veil', on = true })
      end
      Look.Wear(p[2], old)
      if gone(mine) then return now end
      local again = Look.Worn(0)
      local back, on = again[p[2]] and again[p[2]].object == old.object, again[place[2]]
      if back and (piece and on and on.object == piece.object or not piece and not on) then
        now, with = again, Look.Outfit()
        print(('zex_character: %s was taken off with %s: put back'):format(p[1], place[1]))
      elseif cost or (parts.top or parts.bottom) and not isCovered(now, parts.bottom and 'bottom' or 'top') then
        return nil, p
      else   -- the choice counts more, and the page says what it replaces
        Look.PutBack(with, function() return gone(mine) end)
        if gone(mine) then return now end
        now = Look.Worn(0)
      end
    end
  end
  return now
end

-- What is worn now and has to go first: by the rules, or never together with it (Config.HiddenWith). nil: nothing.
local function replacedBy(w, name, piece)
  local first = {}
  for _, other in ipairs((rule(name) or {}).Off or {}) do
    local at = placeOf(other)
    if at and w.worn[at[2]] then first[#first + 1] = other end
  end
  for _, p in ipairs(Places) do
    local on = w.worn[p[2]]
    if on and p[1] ~= name and (p[3] == 'clothes' or p[3] == 'accessories') and Look.IsApart(piece.object, on.object) then first[#first + 1] = p[1] end
  end
  return #first > 0 and first or nil
end
-- An older ZexM that undid the piece says which places it changed. nil if one of them is not clothes.
local function namedBy(w, why)
  local places, first = tostring(why):match('KIT %(elle a changé aussi les places ([%x ]+)%)'), {}
  for at in (places or ''):gmatch('%x+') do
    local found
    for _, p in ipairs(Places) do if p[2] == at and w.worn[at] and (p[3] == 'clothes' or p[3] == 'accessories') then found = p[1] end end
    if not found then return nil end
    first[#first + 1] = found
  end
  return #first > 0 and first or nil
end

-- What the person of now does not wear yet: 'bottom', 'top' (a woman only), or nil: dressed. 'wait': the game has not read them
-- yet. Without a head, what it read is not a whole person: nothing is judged on it.
function notOn()
  local sex, worn = sexShown(), Look.Worn(0)
  if sex == 'a' then return end
  if not next(worn) then return 'wait' end
  return worn[placeOf('head')[2]] and (not isCovered(worn, 'bottom') and 'bottom' or sex == 'f' and not isCovered(worn, 'top') and 'top') or nil
end

-- The person of before comes back with their clothes, still behind the veil.
function personBefore(mine, model, outfit)
  local back = Look.Apply({ model = model, outfit = outfit or '', body = Look.body })
  if not back and not gone(mine) then back = Look.Apply({ model = model, outfit = outfit or '', body = Look.body }) end
  if gone(mine) then return end
  allOn(mine)
  mine.unsafe = (not back or (outfit or '') == '') and notOn() ~= nil or nil   -- no clothes to give back: nothing is sure either
end

-- Another person was chosen. Their clothes can come after them, and some models of the game come with none, like Camila
-- Fuentes: nobody sees them undressed. Behind the veil, their clothes have 3 seconds to come; then what is missing is put on,
-- first a piece the game gives to this model, or a plain one for their body. The top only for a woman.
-- As long as the game does not say what they wear, the veil stays: 20 seconds at most.
-- Returns false if nothing holds on them, or if nobody can say they are dressed: the person of before comes back.
local COVERS = { bottom = { 'pants', 'shorts', 'skirt' }, top = { 'tshirt', 'tanktop', 'shirt' } }
local CLOTHES = 20000   -- milliseconds
function dressPerson(mine)
  local sex = sexShown()
  if sex == 'a' then return end
  local start = GetGameTimer()
  local function late() return GetGameTimer() - start >= CLOTHES end
  allOn(mine)   -- they come one by one: judged once they are all here
  if gone(mine) then return end
  local what = notOn()
  if not what then return end
  while what and GetGameTimer() - start < (what == 'wait' and CLOTHES or 2700) do   -- 3 seconds with the veil
    Wait(50)
    if gone(mine) then return end
    what = notOn()
  end
  if not what then return allOn(mine) end
  if what ~= 'wait' and not Look.WaitCatalog(8000, function() return gone(mine) end) then   -- nothing to put on: only theirs can come
    while what and not late() and not gone(mine) do Wait(50) what = notOn() end
    if not what then return allOn(mine) end
    what = 'wait'
  end
  if gone(mine) then return end
  if what == 'wait' then
    print(('zex_character: %s: the game does not say what they wear, not shown'):format(tostring(Look.Model())))
    return false
  end
  Look.FindBodies(Look.Worn(0), sex)
  local parts, tried = sex == 'f' and { 'bottom', 'top' } or { 'bottom' }, {}
  local function put(part)
    local own, plain = {}, {}
    for _, name in ipairs(COVERS[part]) do
      local at = placeOf(name)[2]
      local theirs, proven = ZexM.GetOutfitCatalog(at, true) or '', Proven(Look.Model(), at)
      local first
      for _, piece in ipairs(Look.Pieces(at, nil, proven)) do
        local choice = { at, { object = piece.object, variant = piece.variants[1] } }
        if tried[piece.object] then   -- it did not hold
        elseif theirs:find(piece.object, 1, true) then own[#own + 1] = choice
        elseif not first and (not proven or proven[piece.object]) then first = choice end
      end
      plain[#plain + 1] = first
    end
    table.move(plain, 1, #plain, #own + 1, own)
    local before, done = Look.Outfit(), nil
    for i = 1, math.min(4, #own) do
      if late() then break end
      tried[own[i][2].object] = true
      local ok = Look.Wear(own[i][1], own[i][2])
      if gone(mine) then return end
      local now = ok and Look.WornWith(own[i][1], own[i][2])
      if now and isCovered(now, part) and (part == 'bottom' or isCovered(now, 'bottom')) then done = own[i] break end
      Look.PutBack(before, function() return gone(mine) end)
      if gone(mine) then return end
    end
    print(('zex_character: %s came without a %s: %s'):format(tostring(Look.Model()), part, done and done[2].object .. ' put on' or 'no piece holds on this model'))
    return done ~= nil
  end
  for _ = 1, 3 do
    for _, part in ipairs(parts) do
      if not isCovered(Look.Worn(0), part) and not put(part) then return false end
      if gone(mine) then return end
    end
    -- The game can take a piece back a moment after it said "done": they are only shown once it has not, for 2 seconds.
    local last, undone = GetGameTimer() + 2000, false
    while not undone and GetGameTimer() < last do
      Wait(50)
      if gone(mine) then return end
      undone = ZexM.GetPlayerOutfitState() == 'en cours' or notOn() ~= nil
    end
    if undone then Look.Settle() allOn(mine) end
    if gone(mine) then return end
    if not notOn() then return true end
    if late() then break end
  end
  return false
end

-- d.model: another model. Otherwise d.i, the number of the piece in the list, 0 to take off; d.style: 1 is the first one.
-- d.set: undo ('from') or redo ('to') a choice that changed several places, all of them together.
-- d.sex: the sex chosen in the identity, while it is being written.
-- d.try: the piece under the mouse, on the character but not chosen. It is only shown if it costs nothing else: no veil, no
-- message, nothing marked. d.back: the mouse has left, what was worn before comes back (d.set is then 'try').
onPage('wear', function(d, mine)
  local w = mine.wardrobe
  if d.id == 'person' and not mine.shop then
    mine.origin = mine.origin or mine.before or readLook()   -- still in the identity: the first change
    local origin, old = mine.origin, Look.Model()
    if not isAllowed(d.model, mine.canIdentity and d.sex) and d.model ~= origin.model then return { ok = false, text = words.does_not_fit } end
    waitLook(mine, origin, mine.first and 3000 or nil)   -- the first time, a model back is a model with its own clothes
    if gone(mine) then return { ok = false } end
    mine.touched, mine.changed, mine.wardrobe, mine.aside, mine.turn = true, true, nil, nil, (mine.turn or 0) + 1
    local ok, outfit = nil, Look.Outfit()
    coverPerson(mine)
    if gone(mine) then return { ok = false } end
    if d.model == origin.model then   -- the model of the beginning comes back with its clothes
      ok = Look.Apply({ model = d.model, outfit = origin.outfit, body = Look.body })
    else
      ok = Look.SetModel(d.model, nil, function() return gone(mine) end)
    end
    if gone(mine) then return { ok = false } end
    if ok and d.model ~= origin.model then
      ok = dressPerson(mine) ~= false   -- no piece holds on them: the person of before comes back
      if gone(mine) then return { ok = false } end
    end
    if ok then mine.unsafe = nil else personBefore(mine, old, outfit) end
    if gone(mine) then return { ok = false } end
    if d.model == origin.model then allOn(mine) end
    if gone(mine) then return { ok = false } end
    follow(mine)
    pose()
    Look.SetWholeBody(Look.body, true)
    mine.picked = mine.picked or ok
    return { ok = ok, text = not ok and words.model_failed or nil }, showRubrics
  end
  if mine.step ~= 'character' or not mine.origin or not w then return { ok = false, text = words.wait } end
  local i, style = math.tointeger(d.i), math.tointeger(d.style) or 1
  local place, pieces = placeOf(d.id), piecesOf(w, d.id)
  local p = pieces and i and pieces[i]
  if not place or not Look.IsShown(place[2]) or not pieces or not i or i ~= 0 and not p or i == 0 and not w.sets[d.set] and not canBeNone(w, place) then return { ok = false, text = words.does_not_fit } end
  waitLook(mine, mine.origin)
  if gone(mine) then return { ok = false } end
  mine.touched = true
  if not d.try and not d.back then mine.changed = true end
  mine.check = (mine.check or 0) + 1
  if ZexM.GetPlayerOutfitState() == 'en cours' then Look.Settle() end   -- the game is undoing the one before
  if gone(mine) then return { ok = false } end
  local piece = p and { object = p.object, variant = p.variants[style] or p.variants[1] } or nil
  local set = w.sets[d.set]
  if d.try and (set or not piece or replacedBy(w, d.id, piece)) then return { ok = false } end
  if not set and Look.HatFloats(w.worn, place[2], piece) then return { ok = false, text = words.does_not_fit } end
  print(('zex_character: %s %s%s, asked'):format(d.id, piece and piece.object or 'none', d.try and ' (only shown)' or ''))   -- a game that stops now says on what
  local before, asked = Look.Outfit(), GetGameTimer()
  local ok, why
  if set then ok, why = Look.WearAll(d.side == 'from' and set.from or set.to)
  else
    local first = piece and replacedBy(w, d.id, piece)
    if first then ok, why = swap(mine, place, piece, first)
    else
      ok, why = Look.Wear(place[2], piece, w.worn[place[2]])
      if ok and not Look.IsChecked() then ok, why = Look.Confirm(place[2], piece) end
      first = not ok and not d.try and piece and namedBy(w, why)
      if first and not gone(mine) then ok, why = swap(mine, place, piece, first) end
    end
  end
  local now = ok and Look.WornWith(place[2], piece)
  local broken = now and not set and place[3] == 'face' and not Proven(Look.Model(), place[2]) and not Look.IsFaceWhole(w.worn, now)
  if broken then ok, why = false, 'the face would not be whole' end
  local keep
  if ok and d.try then   -- something else went away with it: not for a look
    for _, p in ipairs(Places) do
      local related = false
      for part in pairs(Covers[p[2]] or {}) do related = related or (Covers[place[2]] or {})[part] ~= nil end
      if ok and p ~= place and w.worn[p[2]] and not related and not (now and now[p[2]]) then ok, why = false, ('it takes off %s'):format(p[1]) end
    end
    for _, part in ipairs({ 'top', 'bottom' }) do
      if ok and isCovered(w.worn, part) and not (now and isCovered(now, part)) then ok, why = false, 'it would undress them' end
    end
  end
  if ok and now and not set and not d.try then
    now, keep = bringBack(mine, w, place, piece, now)
    if keep then ok, why = false, ('it takes off %s'):format(keep[1]) end
  end
  print(('zex_character: %s %s: %s, %d ms'):format(d.id, piece and piece.object or 'none', ok and 'worn' or tostring(why), GetGameTimer() - asked))
  if gone(mine) then return { ok = false } end
  if not ok then Look.PutBack(before, function() return gone(mine) end) end   -- never a half made face
  if gone(mine) then return { ok = false } end
  pose()
  local function after() checkLater(mine, w, not set and ok and piece and { id = d.id, place = place[2], piece = piece, i = i, style = style } or nil) end
  if d.back and not ok then mine.changed = true end   -- what they see is what is kept
  if d.try and not ok then return { ok = false }, after end
  if not ok then
    if keep then return { ok = false, text = words.does_not_fit, keep = { id = keep[1], i = number(w, keep[1]) } }, after end
    if set or not p or not broken and not isAboutThePiece(why) then return { ok = false, text = words.try_again }, after end
    -- Refused by the game: the character has not changed, and this one is marked.
    return { ok = false, text = words.refused_one, refused = mark(w, place[2], piece, i, style) }, after
  end
  local also = now and otherPlaces(w, d.id, now)
  w.worn[place[2]] = piece
  if now and not d.try then remember(mine, now) end
  local whole = also and not set and Look.Outfit()
  if d.try then
    w.sets.try = { from = before, to = Look.Outfit() }
    return { ok = true, also = also or nil, styles = #p.variants }, after
  end
  if whole and before then w.sets[#w.sets + 1] = { from = before, to = whole } end
  if d.id == 'head' and Config.FaceParts == true then after = showRubrics end   -- other eyes go with this head
  return { ok = true, also = also or nil, set = whole and before and #w.sets or nil, styles = p and #p.variants or 0 }, after
end)

-- The piece they were trying is the one they choose: it is already on.
onPage('kept', function(_, mine)
  local w = mine.wardrobe
  local set = w and w.sets.try
  if not set then return { ok = false } end
  mine.changed = true
  w.sets[#w.sets + 1], w.sets.try = set, nil
  local now = Look.Worn(0)
  if next(now) then remember(mine, now) end
  return { ok = true, set = #w.sets }
end)
-- The hat, the glasses and the mask the page took off to show the head. Kept here in case the page starts again without them.
onAsk('aside', function(d)
  s.aside = type(d.pieces) == 'table' and next(d.pieces) and d.pieces or nil
  return true
end)

onAsk('quit', function()
  CreateThread(leave)
  return true
end)
-- ZexM took the mouse back (ESC pressed many times, a menu of the game): the screen goes, it never stays without a mouse. The
-- first creation cannot be left: it gets the mouse again.
AddEventHandler('sixm:focusLost', function(resource)
  local mine = s
  if resource ~= GetCurrentResourceName() or not mine or not mine.focused or mine.leaving then return end
  if not mine.first then return CreateThread(leave) end
  CreateThread(function()
    while not gone(mine) and IsPauseMenuActive() do Wait(100) end
    if not gone(mine) then SetNuiFocus(true, true) end
  end)
end)
-- ESC in the first creation, which cannot be left: ZexM takes the mouse back when ESC does nothing. Asking again says it was read.
onAsk('stay', function()
  SetNuiFocus(false, false)
  SetNuiFocus(true, true)
  return true
end)

-- The vest worn is an item of zex_inventory: it does not become a part of the clothes.
local function withoutVest(outfit)
  if GetResourceState('zex_inventory') ~= 'started' then return outfit end
  local ok, place = pcall(function() return exports.zex_inventory:GetVestPlace() end)
  local vest = ok and place and Look.Worn(0)[place]
  if not vest or not outfit then return outfit end
  local kept = {}
  for piece in outfit:gmatch('%S+') do if piece ~= vest.variant .. vest.object then kept[#kept + 1] = piece end end
  return table.concat(kept, ' ')
end

-- Nobody is kept undressed without having chosen it. Only what is gone comes back, on what they wear now: never the whole
-- outfit of before, which would undo what they have just chosen. If it does not go with it, the one of their model or a plain
-- one; and if nothing does, what they see is what is kept. Returns false if the screen was left meanwhile.
local coverBottom
local function dressAgain(mine)
  local good = mine.good
  if not good or good.model ~= Look.Model() then return true end   -- a model without any
  local function stop() return gone(mine) end
  local came
  for part, other in pairs({ bottom = 'top', top = 'bottom' }) do
    local worn = Look.Worn(0)
    if next(worn) and not isCovered(worn, part) and (part == 'bottom' or good.top) then
      local seen, back = Look.Outfit(), nil
      for _, p in ipairs(Places) do
        local at = p[2]
        local old, covers = good.worn[at], Covers[at] or {}
        -- A dress covers both: it only comes back if the two are missing.
        if old and not worn[at] and covers[part] and not (covers[other] and isCovered(worn, other)) then
          local ok = Look.Wear(at, old)
          if ok then ok = Look.Confirm(at, old) end   -- it is about to be kept: two seconds more, in case the game undoes it
          local now = ok and Look.WornWith(at, old)
          if stop() then return false end
          local whole = now and isCovered(now, part)
          for place, on in pairs(worn) do whole = whole and now[place] ~= nil and now[place].object == on.object end
          if whole then back = p[1] break end
          Look.PutBack(seen, stop)
          if stop() then return false end
        end
      end
      print(('zex_character: the %s was gone: %s'):format(part, back and back .. ' is back, the rest does not change' or 'what was worn before does not go with the rest'))
      mine.changed, came = true, came or back
      if not back and part == 'bottom' then coverBottom(stop, true) end
      if stop() then return false end
    end
  end
  if came then say('info', 10, 'outfit_back') end
  return true
end

onPage('finish', function(_, mine)
  local o, look, theirs = s.origin, nil, false
  if s.step ~= 'character' or not o then return { ok = false, text = words.wait } end
  if mine.unsafe then return { ok = false, text = words.clothes_not_read } end
  while mine.checking and mine.checking == mine.check and mine.wardrobe and not gone(mine) do Wait(50) end   -- a piece may still be undone
  if not dressAgain(mine) then return { ok = false, text = words.clothes_not_read } end
  if gone(mine) then return { ok = false } end
  if mine.notThem and mine.before and Look.Model() == mine.before.model then   -- the temporary person: never kept, whatever they wear
    if not mine.changed then return { ok = true }, leave end
    return { ok = false, text = words.arrival_later }
  end
  if not mine.changed then
    waitLook(mine, o)
    look = { model = o.model, outfit = o.outfit, body = Look.body, partial = o.partial }
    if mine.notTheirs and mine.saved and mine.saved.model == o.model then look.outfit, look.partial, theirs = mine.saved.outfit, nil, true end
  end
  if not look or look.outfit == '' and type(ZexM.ReadPlayerOutfit) == 'function' then look = Look.Read() end
  if gone(mine) then return { ok = false } end
  if not look then return { ok = false, text = words.clothes_not_read } end
  if not isAllowed(look.model) and not isOwn(look.model) then return { ok = false, text = words.not_ready } end
  look.outfit = withoutVest(look.outfit)
  look.left, look.leftUnder = Undress.Left(theirs)
  mine.sent = true
  local r = ask('finish', look)
  if gone(mine) then   -- they left meanwhile: what the server kept stays
    if not (r and r.ok and r.kept) then giveBack(mine) end
    return r or { ok = false }
  end
  mine.sent = false
  if not r then return { ok = false, text = words.no_answer } end
  if not r.ok then return r end
  if r.kept then
    notBack, without = nil, false   -- the one they chose is theirs now
    Undress.Load(r)
    CreateThread(function() Undress.Own(look.outfit) end)
  end
  mine.leaving = true
  SetNuiFocus(false, false)
  fadedClose()
  TriggerEvent('zex_character:onFinish')
  if not r.kept then giveBack(mine)
  elseif look.outfit ~= '' then keepClothes(look, 'saved') end
  return { ok = true }
end)

-- These answer at once and ask nothing of the server.
local function onMove(name, f)
  RegisterNUICallback(name, function(d, answer)
    answer(true)
    if s and s.point and type(d) == 'table' then f(d) end
  end)
end
onMove('build', function(d) if type(d.id) == 'string' then Look.SetBody(d.id, d.value) end end)
onMove('turn', function(d)
  s.goal = (tonumber(d.angle) or 0.0) % 360.0
  rotate(s)
end)
onMove('view', function(d)
  if not VIEWS[d.view] then return end
  glide(s, d.view, d.now == true)
end)

-- Arriving, and the commands ------------------------------------------------------------------------

-- As long as the first character is not made, the screen opens again: after a death too.
local function openWhenPossible()
  local mine = missing
  while mine and missing == mine do
    if not s and hasArrived() and not isDead() then
      if open(missing) == false then return end   -- it could not open: next time they join
    end
    Wait(500)
  end
end
AddEventHandler('zex_character:onFinish', function() missing = nil end)

RegisterNetEvent('zex_character:open', function(d)
  if Survey.running then return TriggerServerEvent('zex_character:refused', 'survey') end
  if Photos.running then return TriggerServerEvent('zex_character:refused', 'photos') end
  Photos.CloseSheet()
  if Undress.IsBusy() or dressing then return TriggerServerEvent('zex_character:refused', 'wait') end
  if s or missing or isDead() or IsPedInAnyVehicle(PlayerPedId(), false) then return TriggerServerEvent('zex_character:refused') end
  open(d)
end)

-- The survey of the pieces (survey.lua), asked by the command. Asked again: it stops.
function say(kind, seconds, name, ...)
  local ok, text = pcall(string.format, words[name] or name, ...)
  text = ok and text or words[name]
  if withZex then return zex:Notify(text, kind, seconds) end
  TriggerEvent('chat:addMessage', { args = { text } })
end
-- The progress stays on the screen. Returns false without zex_interact. name: nil to hide it.
local function stays(name, ...)
  local by = withZex and zex or GetResourceState('zex_interact') == 'started' and exports.zex_interact
  if not by then return false end
  if not name then return by:HidePrompt() end
  local ok, text = pcall(string.format, words[name] or name, ...)
  return by:ShowPrompt({ text = ok and text or words[name], film = true }) ~= false   -- the photos hide the display: this stays
end
RegisterNetEvent('zex_character:survey', function()
  if Survey.running then Survey.stop = true return end
  if Photos.running then return say('error', 5, 'photos_running') end
  if not Survey.Can() then return say('error', 8, 'survey_missing') end
  if s or missing or not hasArrived() then return say('error', 5, 'wait') end
  if isDead() or IsPedInAnyVehicle(PlayerPedId(), false) then return say('error', 5, 'get_up') end
  Survey.running, Survey.stop = true, false
  CreateThread(function()
    local ok, problem = pcall(Survey.Run, sexOf[Look.Model()], say, stays)
    Survey.running = false
    stays()
    if ok then return end
    print(('^1zex_character: %s^7'):format(tostring(problem)))
    ZexM.StopOutfitSurvey()
    say('error', 8, 'survey_failed')
  end)
end)

-- The clothes taken off and put back (undress.lua).
local function ofInventory(name)
  if GetResourceState('zex_inventory') ~= 'started' then return nil end
  local ok, r = pcall(function() return exports.zex_inventory[name](nil) end)
  return ok and r or nil
end
Undress.Setup({ ask = ask, sex = sexShown, withoutVest = withoutVest,
  vestPlace = function() return ofInventory('GetVestPlace') end, vestBusy = function() return ofInventory('IsVestBusy') == true end, keep = keepClothes, isDead = isDead,
  isCuffed = function() return withZex and zex:IsCuffed() == true end,
  free = function() return not s and not dressing and not missing and not Survey.running and not Photos.running and hasArrived() == true end })

-- The photos of the pieces (photos.lua), asked by the command. Asked again while they are taken: it stops.
local tools = { ask = ask, say = say, stays = stays, isDead = isDead, hideHud = hideHud, putWeaponAway = putWeaponAway,
  takeWeaponBack = takeWeaponBack }
RegisterNetEvent('zex_character:photos', function(what, only)
  if not Photos.running then
    if Survey.running then return say('error', 6, 'survey_running', Config.Survey.Command) end
    if s or missing or not hasArrived() then return say('error', 5, 'wait') end
    if isDead() or IsPedInAnyVehicle(PlayerPedId(), false) then return say('error', 5, 'get_up') end
  end
  Photos.Command(tools, what, only)
end)

-- Put down while creating: everything is given back. The first creation opens again once up.
function onDeath()
  if Photos.running then Photos.stop = true; Photos.Close(tools) end
  if not s then return end
  local mine = s
  close()
  DoScreenFadeIn(0)
  if not mine.sent then giveBack(mine) end
end
AddEventHandler('zex:onDeath', onDeath)

AddEventHandler('onResourceStop', function(resource)
  if resource ~= GetCurrentResourceName() then return end
  letGo()
  showAgain()
  if Survey.running then ZexM.StopOutfitSurvey() end
  Photos.Close(tools, true)
  Photos.CloseSheet()
  if s then s.first = nil DoScreenFadeIn(0) end   -- the server stops this resource too: it has nobody to tell
  close()
  hideFromOthers(false)
  holdLoading(false)
end)

-- The loading screen may go: the character is ready, or its creation begins.
local function ready()
  if held then ZexM.ReleaseArrival(NAME) end
  held = false
end
-- The server counts those who enter without their character, and keeps nothing of the person they have meanwhile. Said again
-- until it answers.
local function tellWithout(why)
  local mine = turn
  without = true
  CreateThread(function()
    for _ = 1, 30 do
      if not without or turn ~= mine or ask('notBack', { person = true, why = why, model = tostring(Look.Model()) }, 5000) then return end
      Wait(2000)
    end
  end)
end
local function tellBack()
  if not without then return end
  local mine = turn
  without = false
  CreateThread(function()
    while turn == mine and not without and not ask('notBack', { back = true }, 5000) do Wait(2000) end
  end)
end
-- Nobody is sent away because their character is late, or because the game or the server does not give it: they enter with the
-- person they have, they are told, and theirs is asked for again. What is kept does not change.
-- Returns false if the loading screen was already gone.
local function enterWithout(reason, text, why)
  if not held then return false end
  print(('^3zex_character: %s: the player enters without their character. What is kept does not change.^7'):format(reason))
  ready()
  hideFromOthers(false)
  TriggerEvent('zex:onCharacterReady', true)
  tellWithout(why)
  CreateThread(function()
    local framework = GetResourceState('zexframework') == 'started'
    if not text and framework then
      local ok, l = pcall(function() return zex:GetTexts('zex_character') end)
      text = ok and type(l) == 'table' and l[reason] or nil
    end
    text = text or 'The server did not send your character. It is not lost. Try again.'
    while loading() do Wait(500) end
    if not framework or not pcall(function() zex:Notify(text, 'error', 20) end) then TriggerEvent('chat:addMessage', { args = { text } }) end
  end)
  return true
end

-- The person the game did not give at the arrival, asked for again while they play: never in a vehicle, dead, or in front of
-- a screen. It stops if another person was chosen meanwhile.
local AGAIN = { 10, 20, 40, 60, 120, 240 }   -- seconds before each try
local function askPersonAgain(look)
  local mine, first = turn, Look.Model()
  CreateThread(function()
    for _, seconds in ipairs(AGAIN) do
      Wait(seconds * 1000)
      while turn == mine and notBack == look and (loading() or s or not hasArrived() or isDead() or IsPedInAnyVehicle(PlayerPedId(), false)
        or Undress.IsBusy() or Survey.running or Photos.running) do Wait(1000) end
      if turn ~= mine or notBack ~= look or Look.Model() ~= first and Look.Model() ~= look.model then return end
      dressing = true
      hideBody(true)
      local ran, ok, why = pcall(Look.Apply, { model = look.model, outfit = look.outfit, body = look.body })
      if turn ~= mine then return end   -- another character: its own arrival goes on
      hideBody(false)
      dressing = false
      if not ran then print(('^1zex_character: %s^7'):format(tostring(ok))) end
      if ran and (ok or why == 'arrival_clothes') then
        print('zex_character: the person the game had not loaded is back')
        tellBack()
        notBack, neverOn = not ok and look or nil, not ok
        Undress.Own(look.outfit)
        if not ok then sayNotBack() elseif look.outfit ~= '' then keepClothes(look, 'arrival') end
        return
      end
    end
  end)
end

-- A character kept without a bottom by an older version: the one of its model, or a plain one if that one would replace
-- their top, like a dress. What they wear stays, and they are told.
-- sure: they had a bottom a moment ago, no need to know what the model came with.
function coverBottom(stop, sure)
  local own, worn, model = Look.Own() or sure and {}, Look.Worn(3000), Look.Model()
  if not own or not next(worn) or isCovered(worn, 'bottom') then return end
  local top, before, choices = isCovered(worn, 'top'), Look.Outfit(), {}
  for _, p in ipairs(Places) do
    if p[4] == 'bottom' and own[p[2]] and not (top and Covers[p[2]] and Covers[p[2]].top) then choices[#choices + 1] = { p[2], own[p[2]] } end
  end
  Look.WaitCatalog()
  Look.FindBodies(worn, sexShown())
  for _, name in ipairs({ 'pants', 'shorts', 'skirt' }) do
    local at = placeOf(name)[2]
    local proven = Proven(model, at)
    for _, piece in ipairs(Look.Pieces(at, nil, proven)) do
      if not proven or proven[piece.object] then
        choices[#choices + 1] = { at, { object = piece.object, variant = piece.variants[1] } }
        break
      end
    end
  end
  for i = 1, math.min(3, #choices) do
    local ok = Look.Wear(choices[i][1], choices[i][2])
    if stop() then return end
    local now = ok and Look.WornWith(choices[i][1], choices[i][2])
    if now and isCovered(now, 'bottom') and (not top or isCovered(now, 'top')) then
      return CreateThread(function()
        while loading() do Wait(500) end
        say('info', 15, 'bottom_back', type(Config.Change) == 'table' and Config.Change.Command or 'perso')
      end)
    end
    Look.PutBack(before, stop)
    if stop() then return end
  end
end

-- What the server keeps of the character: worn, or created if it is missing. Again when the player changes character.
-- Behind the loading screen, three tries, or two when the database does not answer. A slow database that still answers
-- gets nearly all the time asked to ZexM. Once in the world, it goes on asking.
local SLOW = (HOLD - 5) * 1000
-- ZexM sends them back after HOLD, whatever we are waiting for: the person and the clothes must be given up before.
local LATE = (HOLD - 15) * 1000
local MINUTE = 55000   -- a little before its 60 seconds
local function late() return Look.World ~= nil and GetGameTimer() - Look.World >= LATE end
-- switched: they were playing another of their characters.
local function begin(switched)
  turn = turn + 1
  local mine, d, tries, off, waited, text = turn, nil, 0, 0, held, nil
  if held then hideFromOthers(true) end
  TriggerEvent('zex:onCharacterReady', false)
  if switched then
    goDark()
    if turn ~= mine then return end
  end
  while true do
    local left = held and Look.World and Look.World + SLOW - GetGameTimer() or SLOW
    d = ask('load', nil, held and math.max(1000, math.min(20000, left)) or waited and 25000 or 70000)
    if turn ~= mine then return end
    text = d and d.text or text
    if d and not d.error then break end
    if d and d.alive then tries, off = 0, 0 else tries, off = tries + 1, off + (d and 1 or 0) end
    if held and (tries >= 3 or off >= 2 or Look.World and GetGameTimer() - Look.World >= SLOW) then
      enterWithout('arrival_no_answer', text, d and 'the database did not give it' or 'the server did not answer')
      hideFromOthers(false)
    end
    Wait(3000)
    if turn ~= mine then return end
  end
  -- They were let in before the answer: never another person in a vehicle, or dead.
  while waited and not held and not loading() and (isDead() or IsPedInAnyVehicle(PlayerPedId(), false)) do
    Wait(1000)
    if turn ~= mine then return end
  end
  words, rules, lang, withZex = d.words, d.rules, d.lang, d.zex == true
  dressing = true
  Undress.Load(d.look)
  if pageReady then SendNUIMessage({ words = words, lang = lang }) end
  if d.step then
    missing = d
    -- With zexframework, its arrival already keeps the loading screen for us.
    if loading() and (not withZex or held and d.step == 'identity') then holdLoading(true) end
    if d.start then goal = d.start end
  end
  if d.start then
    if loading() and ZexMSetArrivalPoint then ZexMSetArrivalPoint(d.start.x, d.start.y, d.start.z, d.start.h or 0.0)
    else
      moveTo(d.start, d.start.h or 0.0)
      if turn ~= mine then return end
    end
  end
  local worn, lost, told
  notBack = nil
  if d.look and Look.Can() then   -- hidden from the others until they wear their clothes
    hideFromOthers(true)
    if switched then   -- again: the database may have taken longer than the dark
      goDark()
      if turn ~= mine then return end
    end
    CreateThread(function()   -- too slow: they enter, and it comes while they play
      while turn == mine and held and dressing and not late() do Wait(250) end
      if turn == mine and held and dressing then
        notBack, neverOn = d.look, true
        hideBody(true, Look.Model() == d.look.model)
        told = enterWithout('arrival_later', words.arrival_later, 'their game is too slow to load it')
      end
    end)
    if not loading() then hideBody(true) end
    local ran, ok, why = pcall(Look.Apply, d.look)
    if turn ~= mine then return end
    notBack = nil
    if not ran then print(('^1zex_character: %s^7'):format(tostring(ok))) end
    if not (ran and ok) then
      -- They enter in the clothes of the model, or with the person they have: what is kept does not change.
      notBack, neverOn = d.look, true
      if ran and why == 'arrival_clothes' then sayNotBack()
      else
        if not enterWithout('arrival_later', words.arrival_later, 'their game did not load it') and not told then
          sayNotBack('arrival_later')
          tellWithout('their game did not load it')
        end
        lost = true
      end
    end
    if ran and (ok or why == 'arrival_clothes') then tellBack() end
    if ran and ok then
      worn = d.look.outfit ~= '' and d.look or nil
      local fine, problem = pcall(coverBottom, function() return turn ~= mine end)
      if not fine then print(('^1zex_character: %s^7'):format(tostring(problem))) end
    end
    if turn ~= mine then return end
    if ran and (ok or why == 'arrival_clothes') then Undress.Own(d.look.outfit) end
    if turn ~= mine then return end
  end
  -- Their first character: someone from the list now, behind the loading screen. ZexM takes them to the arrival point with it.
  if d.step and not d.look and held and loading() and Look.Can() then
    local made, why, sex = false, nil, d.identity and d.identity.sex
    for i, model in ipairs(FIRST[sex] or FIRST.m) do
      -- A slow PC needs more than a minute for its first person. Too late, the creation opens anyway: they choose one there.
      made, why = Look.SetModel(model, Look.World and math.max(1000, Look.World + LATE - GetGameTimer()) or LATE)
      if turn ~= mine then return end
      if made or why == 'slow' or i == 3 or late() then break end
    end
    -- The person is here before their clothes: the loading screen waits for these too, 20 seconds at most, and never past the
    -- minute after which ZexM lifts it. Then the creation opens with them hidden.
    local stop = GetGameTimer() + CLOTHES
    if Look.World then stop = math.min(stop, Look.World + MINUTE) end
    while made and notOn() and GetGameTimer() < stop and not late() do Wait(100) end
    if turn ~= mine then return end
    if not made then
      tellWithout(('no first person from their game (%s), the creation opens'):format(tostring(why)))
      print(('^3zex_character: no first person from the game (%s): the creation opens with the one it has^7'):format(tostring(why)))
    end
  end
  dressing = false
  hideBody(false)
  if not missing then showAgain() end   -- a creation opens from the black screen
  ready()
  TriggerEvent('zex:onCharacterReady', true)
  if worn then keepClothes(worn, 'arrival') end
  if lost and notBack then askPersonAgain(d.look) end
  if not (missing and waited and Look.Can()) then hideFromOthers(false) end   -- a creation shows them at its end
  if not withZex then
    while not hasArrived() do Wait(500) end
    ask('arrived')
  end
  if missing then openWhenPossible() end
end
CreateThread(begin)
RegisterNetEvent('zex_character:switch', function()
  if Survey.running then Survey.stop = true end
  if Photos.running then Photos.stop = true; Photos.Close(tools) end
  missing = nil
  if s then close() dark = false DoScreenFadeIn(0) end
  begin(true)
end)

-- /perso too far from the arrival point: it is shown on the map for two minutes.
local where
RegisterNetEvent('zex_character:where', function(x, y, z, name)
  if where then return end
  local zex = GetResourceState('zexframework') == 'started' and exports.zexframework
  if zex then where = zex:CreateBlip({ name = name, coords = vector3(x, y, z), category = 'personal' })
  else
    where = AddBlipForCoord(x, y, z)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(name)
    EndTextCommandSetBlipName(where)
  end
  SetTimeout(120000, function()
    if zex then zex:RemoveBlip(where) else RemoveBlip(where) end
    where = nil
  end)
end)
