-- The server side of undress.lua: what comes off stays with the character, and nobody gets a piece they did not have.

local PANTS = '1D4C528A'
local function read(text)
  local l = {}
  for variant, object, place in tostring(text or ''):gmatch('(%x%x%x%x%x%x%x%x)(%x%x%x%x%x%x%x%x):(%x+)') do l[#l + 1] = { variant = variant, object = object:upper(), place = place:upper() } end
  return l
end
local function write(l)
  local t = {}
  for i, p in ipairs(l) do t[i] = p.variant .. p.object .. ':' .. p.place end
  return table.concat(t, ' ')
end
-- With the boots, only the style of the pants is written: they are still worn, or aside with the pants.
local function isNote(slot, p) return slot == 'shoes' and p.place == PANTS end

-- Only what config.lua says can be added.
local function isUnder(object)
  for _, list in ipairs({ Config.UnderMen, Config.UnderWomen }) do
    for _, code in pairs(type(list) == 'table' and list or {}) do if tostring(code):upper():sub(-8) == object then return true end end
  end
  return false
end

-- What they wear: a list, and what moves from it or to it.
local function find(worn, object)
  for i, p in ipairs(worn) do if p.object == object then return i end end
end
local function takeFrom(worn, slot, pieces)   -- all of them, or nothing
  local at = {}
  for _, p in ipairs(pieces) do
    if not isNote(slot, p) then
      local i = find(worn, p.object)
      if not i or at[i] then return false end
      at[i] = true
    end
  end
  if not next(at) then return false end
  for i = #worn, 1, -1 do if at[i] then table.remove(worn, i) end end
  return true
end
local function samePieces(slot, a, b)
  local n = {}
  for _, p in ipairs(a) do if not isNote(slot, p) then n[p.object] = (n[p.object] or 0) + 1 end end
  for _, p in ipairs(b) do if not isNote(slot, p) then n[p.object] = (n[p.object] or 0) - 1 end end
  for _, k in pairs(n) do if k ~= 0 then return false end end
  return true
end

-- The kept clothes, with the same moves: a piece goes from what is worn to what is aside, or back. Nothing else can come from
-- the player's game: a piece the server does not have stays out, and its slot does not change. Only the style of a piece is theirs.
-- Returns { kept = true, off, under }, { kept = false }, or { wait = true }: not now, ask again.
function Calls.undress(src, d)
  if IsPlain(src) then return { kept = false } end
  if IsOnScreen(src) or IsTakingPhotos(src) then return { wait = true } end
  local found, _, old = ReadCharacter(src)
  if not found or not old or type(d) ~= 'table' or d.model ~= old.model then return { kept = false } end
  local off, under = CheckOff(d.off, d.under)
  if not off then return { kept = false } end
  local before = type(old.off) == 'table' and old.off or {}
  local worn, now, moved = {}, {}, false
  for piece in tostring(old.outfit or ''):gmatch('%x+') do worn[#worn + 1] = { variant = piece:sub(1, 8), object = piece:sub(9):upper() } end
  for _, p in ipairs(read(old.under)) do
    local i = find(worn, p.object)
    if i then table.remove(worn, i) end
  end
  for slot, text in pairs(before) do
    if off[slot] then now[slot] = samePieces(slot, read(text), read(off[slot])) and off[slot] or text
    else
      for _, p in ipairs(read(text)) do if not isNote(slot, p) then worn[#worn + 1] = { variant = p.variant, object = p.object } end end
      moved = true
    end
  end
  for slot, text in pairs(off) do
    if not before[slot] and takeFrom(worn, slot, read(text)) then now[slot], moved = text, true end
  end
  if not moved then   -- already so: the answer before was lost, or came too late. Or nothing of it is theirs.
    for slot in pairs(off) do if not before[slot] then return { kept = false } end end
    return { kept = true, off = old.off, under = old.under }
  end
  local style = {}
  for piece in (type(d.outfit) == 'string' and #d.outfit <= MaxPieces * 17 and d.outfit or ''):gmatch('%x+') do if #piece == 16 then style[piece:sub(9):upper()] = piece:sub(1, 8) end end
  for _, p in ipairs(worn) do p.variant = style[p.object] or p.variant end
  if now.shoes then   -- the style of pants they have
    local l = {}
    for _, p in ipairs(read(now.shoes)) do
      if not isNote('shoes', p) or find(worn, p.object) or now.pants and now.pants:find(p.object, 1, true) then l[#l + 1] = p end
    end
    now.shoes = write(l)
  end
  local added = {}
  for _, p in ipairs(read(under)) do
    if (now.top or now.pants) and isUnder(p.object) and not find(worn, p.object) then added[#added + 1], worn[#worn + 1] = p, p end
  end
  local outfit = {}
  for i, p in ipairs(worn) do outfit[i] = p.variant .. p.object end
  local look = CheckLook({ model = old.model, outfit = table.concat(outfit, ' '), body = {} }, nil, old.model)
  if not look or look.outfit == '' then return { kept = false } end
  look.body, look.off, look.under = old.body or {}, next(now) and now or nil, #added > 0 and write(added) or nil
  return { kept = SaveLook(src, look), off = look.off, under = look.under }
end

-- What stays aside when the character screen is left. left: slot → its pieces, from their game, and added: what they wear in their
-- place. A slot the server did not know is kept too, if its pieces were in their clothes and are not worn any more.
function KeepAside(look, old, left, added)
  if not old or old.model ~= look.model then return end
  local off, some = {}, false
  for slot, text in pairs(type(old.off) == 'table' and old.off or {}) do
    if type(left) == 'table' and left[slot] then off[slot], some = text, true end
  end
  local more, extra = CheckOff(left, added)
  local worn, now = tostring(old.outfit or ''):upper(), look.outfit:upper()
  for slot, text in pairs(more or {}) do
    local pieces, fine = read(text), not off[slot]
    for _, p in ipairs(pieces) do fine = fine and (isNote(slot, p) or worn:find(p.object, 1, true) ~= nil and not now:find(p.object, 1, true)) end
    if fine and #pieces > 0 then off[slot], some = text, true end
  end
  local under = {}
  for piece, object, place in tostring(old.under or ''):gmatch('(%x%x%x%x%x%x%x%x(%x%x%x%x%x%x%x%x)):(%x+)') do
    if look.outfit:upper():find(object, 1, true) then under[#under + 1] = piece .. ':' .. place end
  end
  if #under == 0 and (off.top or off.pants) then
    for _, p in ipairs(read(extra)) do if isUnder(p.object) and now:find(p.object, 1, true) then under[#under + 1] = write({ p }) end end
  end
  look.off, look.under = some and off or nil, #under > 0 and table.concat(under, ' ') or nil
end

-- For your scripts. slot: 'top', 'pants', 'hat', 'necklace', 'shoes', 'socks', 'glasses', 'mask', 'gloves', 'backpack', 'watch', 'ring' or 'all'.
--   exports.zex_character:TakeOffClothes(source, slot)   true, or false and why
--   exports.zex_character:PutOnClothes(source, slot)     the same
--   exports.zex_character:GetClothes(source)             { top = 'on', 'off' or 'none', … }, or nil
local waiting, last = {}, 0
local function askGame(src, what, slot)
  src = tonumber(src)
  if not src or not GetPlayerName(src) then return false, 'unknown' end
  last = last + 1
  local id, p = last, promise.new()
  waiting[id] = { src = src, p = p }
  SetTimeout(90000, function() if waiting[id] then waiting[id] = nil p:resolve({ false, 'wait' }) end end)
  TriggerClientEvent('zex_character:clothes', src, id, what, slot)
  local r = Citizen.Await(p)
  return r[1], r[2]
end
RegisterNetEvent('zex_character:clothesDone', function(id, ok, more)
  local w = waiting[id]
  if not w or w.src ~= source then return end
  waiting[id] = nil
  w.p:resolve({ ok == true, more })
end, { debit = 5 })
AddEventHandler('playerDropped', function()
  local src = tonumber(source)
  for id, w in pairs(waiting) do if w.src == src then waiting[id] = nil w.p:resolve({ false, 'unknown' }) end end
end)
-- Stopped: the scripts that wait get their answer.
AddEventHandler('onResourceStop', function(name)
  if name ~= GetCurrentResourceName() then return end
  for id, w in pairs(waiting) do waiting[id] = nil w.p:resolve({ false, 'wait' }) end
end)
exports('TakeOffClothes', function(src, slot) return askGame(src, 'off', slot) end)
exports('PutOnClothes', function(src, slot) return askGame(src, 'on', slot) end)
exports('GetClothes', function(src)
  local ok, list = askGame(src, 'list')
  return ok and type(list) == 'table' and list or nil
end)
