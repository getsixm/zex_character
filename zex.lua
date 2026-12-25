-- With zexframework or without it: this file is the only one that knows. Nothing else changes.
-- Decided once, at the start: a server never keeps its characters in two places.
WithZex = nil   -- nil: not known yet

local zex = exports.zexframework

-- The words: those of zexframework, in the language of the player (SixM.GetLanguage() in their game,
-- given at 'load'), else in the one of the server. english.lua only without it.
-- Speaking: the language of the player whose request is being answered (server.lua sets it).
Languages, Speaking = {}, nil
AddEventHandler('playerDropped', function() Languages[tonumber(source)] = nil end)
local texts = {}
local function all()
  if not WithZex then return English end
  local l = Speaking or ''
  texts[l] = texts[l] or (Speaking and zex:GetTextsIn('zex_character', Speaking) or zex:GetTexts('zex_character'))
  return texts[l] or English   -- zexframework stopped (an update): asked again next time
end
-- The language a player reads: theirs if zexframework has it, else the one of the server.
function LanguageOf(src)
  local l = Languages[src]
  l = WithZex and l and zex:HasLanguage(l)
  if l then return l == true and Languages[src] or l end   -- true: an older zexframework
  return WithZex and zex:GetLanguage() or 'en'
end
function T(name, ...)
  local text = all()[name] or name
  if select('#', ...) == 0 then return text end
  local ok, filled = pcall(string.format, text, ...)
  return ok and filled or text
end

-- Every word of the screen.
function Words()
  local words = {}
  for name, text in pairs(all()) do words[name] = text end
  return words
end

function Identifier(src)
  for _, id in ipairs(GetPlayerIdentifiers(src) or {}) do
    if id:sub(1, 8) == 'license:' then return id end
  end
end

function Tell(src, text, kind)
  if WithZex then return zex:Notify(src, text, kind) end
  TriggerClientEvent('chat:addMessage', src, { args = { text } })
end

-- Read by the server, never received from the player.
local function position(src)
  local ped = GetPlayerPed(src)
  local p = ped and ped ~= 0 and GetEntityCoords(ped)
  return p and (math.abs(p.x) > 1.0 or math.abs(p.y) > 1.0) and p or nil
end

-- The arrival point is written once: in zexframework, or here without it.
local arrivals = {}   -- without both: where the server put each player
function NoteArrival(src) arrivals[src] = arrivals[src] or position(src) end
AddEventHandler('playerDropped', function() arrivals[tonumber(source)] = nil end)

-- Returns true or false, and where that point is: { x, y, z }, its distance in meters.
function IsAtStart(src)
  local start
  if WithZex then start = zex:GetStartPoint() else start = Config.Start or arrivals[src] end
  local p = position(src)
  if not start or not p then return false end
  local far = #(vector3(start.x, start.y, start.z) - vector3(p.x, p.y, p.z))
  return far <= (tonumber(Config.Change.Radius) or 15.0), start, math.floor(far + 0.5)
end

-- The staff opens /perso anywhere: Config.Change.Anywhere. Without zexframework: the ace zex_character.anywhere.
function CanChangeAnywhere(src)
  if not WithZex then return IsPlayerAceAllowed(src, 'zex_character.anywhere') == true end
  local ranks, player = Config.Change.Anywhere, zex:GetPlayer(src)
  if not ranks or not player then return false end
  return player.hasGroup(table.unpack(type(ranks) == 'table' and ranks or { ranks }))
end

-- A new player, alone in an instance while the creation is on their screen (Config.Alone): nobody walks by, nobody talks to
-- them. Never held there: they come back when the screen closes, whatever the reason, and leave with their place if they
-- quit. Someone put in another instance by the staff or by another script stays where that one wants them.
local alone, left = {}, {}   -- [player] = the number of their instance; when they left the last one
local function instance(src) return GetPlayerRoutingBucket and math.tointeger(tonumber(GetPlayerRoutingBucket(src))) or 0 end

function GoAlone(src)
  if not Config.Alone or alone[src] or instance(src) ~= 0 then return end
  local ped = GetPlayerPed and GetPlayerPed(src) or 0
  if ped ~= 0 and GetVehiclePedIsIn and GetVehiclePedIsIn(ped, false) ~= 0 then return end   -- a vehicle takes everyone aboard with it
  local n = 3000000 + src   -- without zexframework: far from the numbers a script chooses
  if WithZex then
    local ok, made = pcall(function() return zex:CreateInstance() end)
    if not ok or not made then return end   -- an older zexframework
    n = made
    pcall(function() zex:EnterInstance(n, src) end)
  elseif SetPlayerRoutingBucket then SetPlayerRoutingBucket(src, n) end
  if instance(src) == n then alone[src] = n
  elseif WithZex then pcall(function() zex:DeleteInstance(n) end) end   -- instances are off on this server
end

-- Milliseconds before they may be alone again.
function AloneIn(src) return math.max(0, (left[src] or -2000) + 2000 - GetGameTimer()) end

-- The instance closes for everyone: a member of the staff who came to see is not left behind in it.
function ComeBack(src)
  local n = alone[src]
  if not n then return end
  alone[src], left[src] = nil, GetGameTimer()
  if WithZex then pcall(function() zex:DeleteInstance(n) end) end
  for _, id in ipairs(GetPlayers()) do
    if instance(id) == n then SetPlayerRoutingBucket(id, 0) end
  end
end
AddEventHandler('playerDropped', function()
  local src = tonumber(source)
  ComeBack(src)
  left[src] = nil
end)
-- zexframework took everyone back when it stopped: those who are still on their screen are alone again.
AddEventHandler('onResourceStart', function(resource)
  if resource ~= 'zexframework' then return end
  local all = alone
  alone, left = {}, {}
  SetTimeout(500, function() for src in pairs(all) do if OnFirstScreen(src) then GoAlone(src) end end end)
end)
AddEventHandler('onResourceStop', function(resource)
  if resource ~= GetCurrentResourceName() then return end
  local all = {}
  for src in pairs(alone) do all[#all + 1] = src end
  for _, src in ipairs(all) do ComeBack(src) end
end)

-- To call in a thread.
function DatabaseOff()
  if WithZex then return zex:GetState() ~= 'ok' end
  return GetResourceState('zex_sql') ~= 'started' or exports.zex_sql:GetState() ~= 'ok'
end

-- access: 'everyone', a rank, or a list. Without zexframework, the ranks are the aces of server.cfg:
--   add_ace group.admin zex_character.testperso allow
function Command(name, access, f, help, parameters)
  if WithZex then return zex:RegisterCommand(name, access, f, help, parameters) end
  RegisterCommand(name, function(src, args)
    if src == 0 then return end
    if access ~= 'everyone' and not IsPlayerAceAllowed(src, 'zex_character.' .. name) then return Tell(src, T('not_allowed'), 'error') end
    f(src, args)
  end, false)
end

CreateThread(function()
  Wait(0)   -- the other files are loaded
  local limit = GetGameTimer() + 15000
  while GetResourceState('zexframework') ~= 'started' and GetResourceState('zexframework') ~= 'missing' and GetGameTimer() < limit do Wait(100) end
  WithZex = GetResourceState('zexframework') == 'started'
  print(WithZex and 'zex_character: with zexframework' or 'zex_character: ready')
  SetupCommands()       -- before the database: if it is off, they say it
  if not MySQL then return print('^1zex_character: zex_sql is missing, the characters are not saved.^7') end
  MySQL.ready.await()   -- no database: nothing to read, and no error
  local setups = { SetupStorage, Config.Photos and Config.Photos.Enabled and SetupPhotos or nil }
  for _, setup in ipairs(setups) do
    while not pcall(setup) do Wait(3000) end   -- cut in the middle: again
  end
end)

-- Without zexframework, which says it better: the chat, every 30 seconds.
CreateThread(function()
  while WithZex == nil do Wait(500) end
  while not WithZex do
    if DatabaseOff() then
      for _, src in ipairs(GetPlayers()) do Tell(tonumber(src), T('character_database'), 'error') end
    end
    Wait(30000)
  end
end)

AddEventHandler('onResourceStart', function(resource)
  if resource ~= 'zexframework' or WithZex == nil then return end
  if WithZex then   -- zexframework restarted: it forgot the commands, and its language may be another one
    texts = {}
    return SetupCommands()
  end
  print('^3zex_character: zexframework started after it. In server.cfg, write "ensure zexframework" before "ensure zex_character", then restart the server.^7')
end)
