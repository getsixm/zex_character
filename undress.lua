-- Each piece of clothing comes off and goes back on (Config.Undress): from the inventory, or from your scripts.
-- What comes off is kept with the character, never lost. Nobody is ever naked: the shorts and the bra of config.lua come in
-- the same change, never after.
Undress = { turn = 0 }   -- turn: one more at each change, what watches the clothes of before stops

-- The places of the clothes on the character that each slot of the inventory holds.
local SLOTS = {
  top = 'tshirt tanktop shirt sweater hoodie vest gilet corset sports_top jacket dress swimsuit costume jumpsuit bodysuit',
  pants = 'pants shorts skirt leggings swim_bottoms towel',
  hat = 'hat helmet headphones wraps',
  necklace = 'necklace scarf',
  shoes = 'shoes boots',
  socks = 'socks',
  glasses = 'glasses goggles eyeglasses',
  mask = 'mask bandana',
  gloves = 'gloves',
  backpack = 'backpack',
  watch = 'watch',
  ring = 'bracelet bracelet_left ring anklet piercing earlobes ear_top_left ear_top_right nose_ring lip_ring brow_left brow_right grillz',
}
local ORDER = { 'top', 'pants', 'hat', 'necklace', 'shoes', 'socks', 'glasses', 'mask', 'gloves', 'backpack', 'watch', 'ring' }
local WHOLE = { dress = true, costume = true, jumpsuit = true }   -- never with something at the bottom
local PLAIN, PANTS, VEST = '44E21C90', '1D4C528A', 'F8BB65BE'     -- the first style of a piece; two places of the game

local at, slotOf, whole = {}, {}, {}
for _, list in ipairs({ Places, PlacesMore }) do for _, p in ipairs(list) do at[p[1]] = at[p[1]] or p[2] end end
for slot, names in pairs(SLOTS) do
  for name in names:gmatch('%S+') do
    if at[name] then slotOf[at[name]], whole[at[name]] = slot, WHOLE[name] end
  end
end

-- aside: slot → what was taken off, 'PIECE:PLACE …'. under: what config.lua added, written the same way.
-- kept: what the server has. A uniform is not kept: what comes off it is only remembered here, until other clothes come.
local aside, under, kept, uniform = {}, '', { aside = {}, under = '' }, nil
local own           -- the pieces that are theirs, by their code: another one worn is a uniform. nil: not read yet
local busy, stopped = false, false
local tools

local function copy(t) local c = {} for k, v in pairs(t) do c[k] = v end return c end
local function readAll(text)
  local l = {}
  for variant, object, place in text:gmatch('(%x%x%x%x%x%x%x%x)(%x%x%x%x%x%x%x%x):(%x+)') do l[place] = { variant = variant, object = object } end
  return l
end
local function writeAll(pieces)
  local l = {}
  for place, p in pairs(pieces) do l[#l + 1] = p.variant .. p.object .. ':' .. place end
  table.sort(l)
  return table.concat(l, ' ')
end
local function changes()
  if type(ZexM.GetPlayerOutfitChange) ~= 'function' then return 0, true end
  local who, count = ZexM.GetPlayerOutfitChange()
  return count, who == nil or who == GetCurrentResourceName() or who == 'zex_inventory'   -- zex_inventory: the bulletproof vest
end
local function forgetUniform()
  if not uniform then return end
  local count, ours = changes()
  if count ~= uniform and not ours then aside, under, uniform = copy(kept.aside), kept.under, nil end
end

-- What the server keeps: at the arrival, and when the character screen has saved.
function Undress.Load(look)
  kept = { aside = copy(look and look.off or {}), under = look and look.under or '' }
  aside, under, uniform, own = copy(kept.aside), kept.under, nil, nil
  Undress.turn = Undress.turn + 1
end
-- After it, once they are dressed. outfit: the clothes the server has. What the game changed itself is theirs too.
function Undress.Own(outfit)
  local mine, worn, l = Undress.turn, Look.Worn(8000), {}
  if Undress.turn ~= mine then return end
  for object in tostring(outfit or ''):gmatch('%x%x%x%x%x%x%x%x(%x%x%x%x%x%x%x%x)') do l[object:upper()] = true end
  for _, piece in pairs(worn) do l[piece.object] = true end
  for _, text in pairs(aside) do for _, piece in pairs(readAll(text)) do l[piece.object] = true end end
  own = l
end

local function isUnder(place, piece)
  local p = readAll(under)[place]
  return p ~= nil and p.object == piece.object
end
local function isOn(worn, slot)
  for place, piece in pairs(worn) do if slotOf[place] == slot and not isUnder(place, piece) then return true end end
  return false
end

-- slot → 'on', 'off' (taken off, it can go back on) or 'none'.
function Undress.List()
  forgetUniform()
  local worn, list = Look.Worn(0), {}
  for _, slot in ipairs(ORDER) do list[slot] = isOn(worn, slot) and 'on' or aside[slot] and 'off' or 'none' end
  return list
end

-- What stays aside once the character screen is left with these clothes: a slot filled again there has its new piece.
-- all: these are not their clothes, nothing is forgotten. Returns slot → its pieces, and what is worn in their place: the
-- server may have missed the last change.
function Undress.Left(all)
  forgetUniform()
  local worn, left = Look.Worn(0), {}
  for slot, text in pairs(uniform and kept.aside or aside) do left[slot] = (all or not isOn(worn, slot)) and text or nil end
  return left, uniform and kept.under or under
end

-- want, off: what will be worn, what will be aside. Returns true if something changes.
local function takeOff(want, off, slot)
  local pieces = {}
  for place, piece in pairs(want) do
    if slotOf[place] == slot and not isUnder(place, piece) then pieces[place] = piece end
  end
  if not next(pieces) then return false end
  for place in pairs(pieces) do want[place] = nil end
  local pants = slot == 'shoes' and want[PANTS]
  local plain = pants and Look.Uncut(pants)   -- cut to go into boots: whole again without them, and cut again with them
  if plain then want[PANTS], pieces[PANTS] = plain, pants end
  off[slot] = writeAll(pieces)
  return true
end
local function putOn(want, off, slot, all)
  if not off[slot] or isOn(want, slot) then return false end
  local pieces = readAll(off[slot])
  local other = slot == 'pants' and 'top' or slot == 'top' and 'pants' or nil
  local apart = false
  for place in pairs(slot == 'top' and pieces or slot == 'pants' and want or {}) do apart = apart or whole[place] == true end
  if apart and other and isOn(want, other) then   -- a dress and pants: the one asked for replaces the other
    if all then return false end
    takeOff(want, off, other)
  end
  for place, piece in pairs(pieces) do
    local now = want[place]
    if slotOf[place] == slot or now and now.object == piece.object then want[place] = piece end
  end
  off[slot] = nil
  -- Pants cut for boots that are not worn any more: whole. The boots remember the cut, for when they come back.
  local pants = slot == 'pants' and not isOn(want, 'shoes') and want[PANTS]
  local plain = pants and Look.Uncut(pants)
  if plain then
    want[PANTS] = plain
    if off.shoes then
      local shoes = readAll(off.shoes)
      shoes[PANTS] = pants
      off.shoes = writeAll(shoes)
    end
  end
  return true
end

local BARE = '18B2F3A2'   -- a top of the game without any fabric
local function covered(want, part)
  for place, piece in pairs(want) do if piece.object ~= BARE and IsCovering(place, piece, part) then return true end end
  return false
end
-- The shorts and the bra, only where nothing else covers. Returns what was added, or nil if config.lua has nothing for them.
-- back: the pieces that just went back on. Their own shorts can be the ones of config.lua.
local function cover(want, worn, back)
  local body, added = tools.sex(), {}
  for place, piece in pairs(copy(want)) do if isUnder(place, piece) and not back[piece.object] then want[place] = nil end end
  local mine = body == 'm' and Config.UnderMen or body == 'f' and Config.UnderWomen or {}
  for _, u in ipairs({ { 'shorts', 'bottom' }, { 'bra', 'top' } }) do
    if not covered(want, u[2]) and not (u[1] == 'bra' and body == 'm') and (body or covered(worn, u[2])) then
      local code = tostring(type(mine) == 'table' and mine[u[1]] or ''):upper()
      if #code == 8 then code = PLAIN .. code end
      if not code:match('^%x+$') or #code ~= 16 then return nil end
      local place = at[u[1]]
      want[place] = { variant = code:sub(1, 8), object = code:sub(9) }
      added[place] = want[place]
    end
  end
  return writeAll(added)
end

local function same(a, b) return a == b or a and b and a.object == b.object and a.variant == b.variant end
-- Everything that has to be worn is, and what had to go is gone. Not the bulletproof vest: it comes and goes with its item.
local function isWorn(want, worn)
  local now = Look.Worn(0)
  for place, piece in pairs(want) do if place ~= VEST and (not now[place] or now[place].object ~= piece.object) then return false end end
  for place in pairs(worn) do if place ~= VEST and not want[place] and now[place] then return false end end
  return next(now) ~= nil
end
-- One place: this piece alone. Several: the clothes as a whole, in one change.
local function wear(want, worn)
  local changed, places = {}, {}
  for _, l in ipairs({ want, worn }) do
    for place in pairs(l) do
      if not places[place] and not same(want[place], worn[place]) then places[place], changed[#changed + 1] = true, place end
    end
  end
  if #changed == 0 then return true end   -- their own shorts are the ones of config.lua
  -- The top goes back to its shape under the bulletproof vest.
  local function under(ok) if ok and want[VEST] then return Look.Wear(VEST, want[VEST], want[VEST]) end return ok end
  if #changed == 1 then
    local place = changed[1]
    local ok, why = Look.Wear(place, want[place], worn[place])
    if slotOf[place] == 'top' and want[place] then ok = under(ok) end
    return ok, why
  end
  local pieces, empty, known = {}, {}, {}
  for _, piece in pairs(want) do pieces[#pieces + 1] = piece.variant .. piece.object end
  for _, piece in pairs(worn) do known[piece.object] = true end
  -- What has no place goes with the rest. Not a bulletproof vest: the list can still have the one that just came off.
  local vests = want[VEST] and '' or ZexM.GetOutfitCatalog(VEST) or ''
  for piece in (Look.Outfit() or ''):gmatch('%x+') do
    local object = piece:sub(9):upper()
    if not known[object] and not vests:find(object, 1, true) then pieces[#pieces + 1] = piece end
  end
  for place in pairs(worn) do if not want[place] then empty[#empty + 1] = place end end
  table.sort(pieces)
  return under(Look.WearAll(table.concat(pieces, ' '), table.concat(empty, ' ')))
end

-- The bulletproof vest is being put on or taken off, with its gesture: the clothes wait for it.
local function waitVest()
  local limit = GetGameTimer() + 15000
  while tools.vestBusy() do
    if stopped or GetGameTimer() > limit then return false end
    Wait(100)
  end
  return true
end
-- Clothes that are not theirs, worn or just taken off: put on by another script.
local function isForeign(worn)
  for place, piece in pairs(worn) do if own and slotOf[place] and not own[piece.object] and not isUnder(place, piece) then return true end end
  for _, text in pairs(own and aside or {}) do for _, piece in pairs(readAll(text)) do if not own[piece.object] then return true end end end
  return false
end
-- The server keeps what moved. Asked again if it is busy. Returns its answer, or nil.
local function save(off, added, gone)
  for try = 1, 3 do
    local r = tools.ask('undress', { model = Look.Model(), outfit = Look.Outfit() or '', off = off, under = added }, 5000)
    if gone() then return nil end
    if r and not r.wait then return r.kept and r or nil end
    if try < 3 then Wait(1000) end
    if gone() then return nil end
  end
end

local function change(what, slots, all, byHand)
  if not waitVest() then return false, 'wait' end
  forgetUniform()
  Look.Settle()
  if byHand and not Undress.CanByHand() then return false, 'not_now' end   -- cuffed, dead or at the wheel meanwhile
  local worn, before = Look.Worn(8000), Look.Outfit()
  if not next(worn) or not before or before == '' then return false, 'wait' end
  local want, off, some = copy(worn), copy(aside), false
  for _, slot in ipairs(slots) do
    if what == 'off' then some = takeOff(want, off, slot) or some else some = putOn(want, off, slot, all) or some end
  end
  if not some then return false, 'nothing' end
  local foreign = isForeign(worn)
  local back = {}
  for slot, text in pairs(aside) do if not off[slot] then for _, piece in pairs(readAll(text)) do back[piece.object] = true end end end
  local added = cover(want, worn, back)
  if not added then return false, 'no_under' end
  Undress.turn = Undress.turn + 1
  local mine, model = Undress.turn, Look.Model()
  -- Another character came, or the clothes of the server: nothing of this one is put back on them.
  local function gone() return stopped or Undress.turn ~= mine or Look.Model() ~= model end
  local vest, item = worn[VEST], tools.vestPlace() ~= nil
  local function vestLeft() return vest and item and tools.vestPlace() == nil end
  local done
  for try = 1, 2 do
    local ok = wear(want, worn)
    local limit = GetGameTimer() + 3000
    while ok and not isWorn(want, worn) and not gone() and GetGameTimer() < limit do Wait(100) end
    if gone() then return false, 'wait' end
    done = ok and isWorn(want, worn)
    -- The vest came or went at the same time, and the game only did one of the two: once more, with it as it is now.
    if done or try == 2 or not tools.vestBusy() and (tools.vestPlace() ~= nil) == item then break end
    waitVest()
    Look.Settle()
    if gone() then return false, 'wait' end
    worn = Look.Worn(8000)
    want[VEST] = tools.vestPlace() and worn[VEST] or not item and vest or nil
  end
  if not done then
    if vestLeft() then before = before:gsub('%S+', function(piece) return piece:sub(9):upper() == vest.object and '' or nil end) end
    Look.PutBack(before, gone)
    return false, 'does_not_fit'
  end
  if vestLeft() and Look.Worn(0)[VEST] then Look.Wear(VEST, nil, vest) end   -- never a vest without its item
  aside, under = off, added
  local r = not foreign and save(off, added, gone)
  if gone() then return false, 'wait' end
  if not r then
    uniform = changes()
    if not foreign then print('^3zex_character: these clothes are not kept by the server^7') end
    return true
  end
  kept, uniform = { aside = r.off or {}, under = r.under or '' }, nil
  local look = Look.Read()
  if look and not look.partial then
    look.outfit = tools.withoutVest(look.outfit)
    tools.keep(look, 'saved')
  end
  return true
end

-- what: 'off' or 'on'. slot: one of ORDER, or 'all'. byHand: the player does it, not a script. In a thread.
-- Returns true, or false and why: 'wait', 'nothing' (already so), 'does_not_fit', 'no_under', 'unknown'.
function Undress.Do(what, slot, byHand)
  if not SLOTS[slot] and slot ~= 'all' then return false, 'unknown' end
  if busy or not Look.Can() or not tools.free() then return false, 'wait' end
  busy = true
  -- In a thread of ours: ZexM says who changed the clothes, and it has to be us, not the script that asks.
  local ran, ok, why
  CreateThread(function()
    ran, ok, why = pcall(change, what, slot == 'all' and ORDER or { slot }, slot == 'all', byHand == true)
    busy = false
  end)
  while busy and not stopped do Wait(50) end
  if stopped then return false, 'wait' end
  if not ran then print(('^1zex_character (%s %s): %s^7'):format(what, slot, tostring(ok))) return false, 'wait' end
  if not ok then print(('zex_character: %s %s: %s'):format(slot, what, tostring(why))) end
  return ok, why
end
function Undress.IsBusy() return busy end

function Undress.Setup(t) tools = t end

-- What the game itself knocks off: a hit, a fall, a crash. The server has to know (fallen_server.lua), or they come back with it, and it
-- would be there twice. Nobody asked for a change, and the piece is gone at two looks: it fell.
local FALLS = { 'hat', 'glasses', 'mask' }
local seen          -- the last look: { worn, count, turn, model, gone = { slot = looks } }
local function fell(slot, pieces)
  Undress.turn = Undress.turn + 1
  local mine, model = Undress.turn, Look.Model()
  local function gone() return stopped or Undress.turn ~= mine or Look.Model() ~= model end
  local off = copy(aside)
  off[slot] = writeAll(pieces)
  local r = save(off, under, gone)
  if gone() or not r then return end
  kept = { aside = r.off or {}, under = r.under or '' }
  aside, under = copy(kept.aside), kept.under
  -- The real one, if this ZexM finds it: it is what lies there, instead of an object that looks like it.
  local piece = select(2, next(pieces))
  local object = ZexM.GetFallenClothing and ZexM.GetFallenClothing(piece.variant .. piece.object, 30.0) or 0
  if object ~= 0 then pcall(function() exports.zex_inventory:ShowFallen('worn_' .. slot, object) end) end
  local l = tools.ask('fell', { slot = slot }, 5000)
  if l and l.left and not gone() then
    kept = { aside = l.off or {}, under = kept.under }
    aside = copy(kept.aside)
  end
  print(('zex_character: %s fell off%s'):format(slot, l and l.left and '' or ', it is kept as taken off'))
end
local function lookForFallen()
  if GetConvarInt('6m_ramasser_habits', 0) ~= 1 or type(ZexM.GetPlayerOutfitChange) ~= 'function' then seen = nil return end
  if busy or not own or not Look.Can() or not tools.free() or tools.vestBusy() or ZexM.GetPlayerOutfitState() == 'en cours' then seen = nil return end
  forgetUniform()
  local worn, count, model = Look.Worn(0), changes(), Look.Model()
  if not next(worn) then return end
  if uniform or isForeign(worn) then seen = nil return end
  if not seen or seen.count ~= count or seen.turn ~= Undress.turn or seen.model ~= model then
    seen = { worn = worn, count = count, turn = Undress.turn, model = model, gone = {} }
    return
  end
  -- Anything else gone with it: the clothes are being read, or changed by something unknown.
  for place in pairs(seen.worn) do
    local slot = slotOf[place]
    if not worn[place] and slot and slot ~= 'hat' and slot ~= 'glasses' and slot ~= 'mask' then seen = nil return end
  end
  local waits = false
  for _, slot in ipairs(FALLS) do
    if isOn(seen.worn, slot) and not isOn(worn, slot) and not aside[slot] then
      seen.gone[slot] = (seen.gone[slot] or 0) + 1
      if seen.gone[slot] >= 2 then
        local pieces = {}
        for place, piece in pairs(seen.worn) do if slotOf[place] == slot then pieces[place] = piece end end
        seen, busy = nil, true
        local ran, why = pcall(fell, slot, pieces)
        busy = false
        if not ran then print(('^1zex_character (%s fell): %s^7'):format(slot, tostring(why))) end
        return
      end
      waits = true
    else seen.gone[slot] = nil end
  end
  if not waits then seen.worn = worn end
end
CreateThread(function()
  while not stopped do
    Wait(1000)
    if tools then lookForFallen() end
  end
end)

-- An item that is a piece (fallen_server.lua): it is "taken off" at the server already, and goes on like any other.
RegisterNetEvent('zex_character:piece', function(n, slot, text)
  CreateThread(function()
    local limit = GetGameTimer() + 10000
    while busy and GetGameTimer() < limit do Wait(100) end
    forgetUniform()
    local ok, why = false, 'wait'
    if not busy and not uniform and isOn(Look.Worn(0), slot) then why = 'does_not_fit'
    elseif not busy and not uniform then
      aside[slot], kept.aside[slot] = text, text
      for _, piece in pairs(readAll(text)) do if own then own[piece.object] = true end end
      ok, why = Undress.Do('on', slot, true)
    end
    local r = tools.ask('pieceDone', { n = n, ok = ok, why = why }, 5000)
    if r and not uniform then
      kept.aside = r.off or {}
      aside = copy(kept.aside)
    end
  end)
end)
AddEventHandler('onResourceStop', function(name) if name == GetCurrentResourceName() then stopped = true end end)

function Undress.CanByHand()
  if not tools.free() or tools.isDead() or tools.isCuffed() then return false end
  local v = GetVehiclePedIsIn(PlayerPedId(), false)
  return not (v and v ~= 0 and GetPedInVehicleSeat(v, -1) == PlayerPedId())
end

exports('GetClothes', function() return Undress.List() end)
-- byHand: true if the player asks for it: then never cuffed, dead or at the wheel.
exports('TakeOffClothes', function(slot, byHand) return Undress.Do('off', slot, byHand) end)
exports('PutOnClothes', function(slot, byHand) return Undress.Do('on', slot, byHand) end)
-- Can the player do it by hand now? true, or false and why: 'off' (Config.Undress), 'wait', or 'not_now': on a screen, cuffed, dead,
-- at the wheel.
exports('CanChangeClothes', function()
  if Config.Undress == false then return false, 'off' end
  if busy then return false, 'wait' end
  if not Undress.CanByHand() then return false, 'not_now' end
  return true
end)
RegisterNetEvent('zex_character:clothes', function(id, what, slot)
  if what == 'list' then return TriggerServerEvent('zex_character:clothesDone', id, true, Undress.List()) end
  CreateThread(function() TriggerServerEvent('zex_character:clothesDone', id, Undress.Do(what, slot)) end)
end)
