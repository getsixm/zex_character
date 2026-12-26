-- A hat, glasses or a mask that the game knocked off (undress.lua sees it): it lies on the ground as an item with the very piece,
-- and the character no longer has it. Picked up by its owner it goes back on; by someone else it is an item, worn when used.
-- set 6m_ramasser_habits 1 in config.cfg, at any time. Needs zexframework and its items.
--
-- A piece is at one place only: in the clothes, aside ("taken off"), or in an item. Each step moves it, none makes one.
local KINDS = {   -- slot → its item
  hat     = { name = 'worn_hat', weight = 150, model = 'prop_am_ped_cap_donnie_01a' },
  glasses = { name = 'worn_glasses', weight = 50, model = 'prop_am_ped_sunglasses_02a' },
  mask    = { name = 'worn_mask', weight = 100 },
}
local SLOT = {}
for slot, k in pairs(KINDS) do SLOT[k.name] = slot end
local zex = exports.zexframework
local fallen = {}    -- number on the ground → { owner, name, worn }
local trying = {}    -- player → { n, slot, data, name }
local last = 0

local function isOn() return WithZex and GetConvarInt('6m_ramasser_habits', 0) == 1 end
local function aside(look) return type(look.off) == 'table' and look.off or {} end
local function without(look, slot)
  local off = {}
  for k, v in pairs(aside(look)) do if k ~= slot then off[k] = v end end
  look.off = next(off) and off or nil
  return look
end

-- undress has just put it aside: from there to the ground. The ground refuses: it stays aside, and goes back on from the inventory.
function Calls.fell(src, d)
  local slot = type(d) == 'table' and d.slot
  local kind = KINDS[slot]
  if not kind or not isOn() or IsPlain(src) then return { left = false } end
  local found, _, look = ReadCharacter(src)
  local player = zex:GetPlayer(src)
  local worn = found and look and aside(look)[slot]
  if not worn or not player or not player.leaveItem then return { left = false } end   -- an older zexframework
  if not SaveLook(src, without(look, slot)) then return { left = false } end
  local ok, id = player.leaveItem(kind.name, 1, { worn = worn, of = player.id })
  if not ok then
    look.off = aside(look)
    look.off[slot] = worn
    SaveLook(src, look)
    return { left = false }
  end
  fallen[id] = { owner = player.id, name = kind.name, worn = worn }
  return { left = true, off = look.off }
end

local function say(src, why) zex:Notify(src, (zex:GetTexts('zex_inventory') or {})[why] or why, 'error') end

-- From the item to "taken off", then their game puts it on. It cannot: back to the item (Calls.pieceDone).
local function wear(src, item)
  local slot, data = SLOT[item.name], item.data
  local found, _, look = ReadCharacter(src, 5000)
  local player = zex:GetPlayer(src)
  local clean = type(data) == 'table' and slot and CheckOff({ [slot] = data.worn })
  if not found or not look or not player or not clean or trying[src] then return say(src, 'not_now') end
  if IsPlain(src) or IsOnScreen(src) or IsTakingPhotos(src) or zex:IsDead(src) or zex:IsCuffed(src) then return say(src, 'not_now') end
  if aside(look)[slot] then return say(src, 'why_does_not_fit') end   -- one taken off already has that place
  if not player.removeItem(item.name, 1, item.slot) then return end
  look.off = aside(look)
  look.off[slot] = clean[slot]
  if not SaveLook(src, look) then player.addItem(item.name, 1, data) return say(src, 'not_now') end
  last = last + 1
  trying[src] = { n = last, slot = slot, data = data, name = item.name }
  TriggerClientEvent('zex_character:piece', src, last, slot, clean[slot])
  local n = last
  SetTimeout(60000, function() if trying[src] and trying[src].n == n then trying[src] = nil end end)   -- no answer: it stays "taken off"
end

function Calls.pieceDone(src, d)
  local t = trying[src]
  if not t or type(d) ~= 'table' or d.n ~= t.n then return nil end
  trying[src] = nil
  local found, _, look = ReadCharacter(src)
  if not found or not look then return nil end
  if d.ok ~= true and aside(look)[t.slot] then
    local player = zex:GetPlayer(src)
    if player and player.canCarryItem(t.name, 1, t.data) and SaveLook(src, without(look, t.slot)) and not player.addItem(t.name, 1, t.data) then
      look.off = aside(look)
      look.off[t.slot] = t.data.worn
      SaveLook(src, look)
    end
    say(src, d.why == 'does_not_fit' and 'why_does_not_fit' or 'not_now')
  end
  return { off = look.off or {} }
end

AddEventHandler('zex:itemPicked', function(src, was)
  local f = type(was) == 'table' and fallen[was.id]
  if not f then return end
  fallen[was.id] = nil
  local player = zex:GetPlayer(src)
  if not player or player.id ~= f.owner or not isOn() then return end
  for _, o in ipairs(player.getInventory()) do
    if o.name == f.name and o.data and o.data.worn == f.worn and o.data.of == f.owner then return CreateThread(function() wear(src, o) end) end
  end
end)
AddEventHandler('zex:dropRemoved', function(id) SetTimeout(0, function() fallen[id] = nil end) end)   -- after zex:itemPicked
AddEventHandler('playerDropped', function() trying[tonumber(source)] = nil end)

-- The items are always known: one kept from before the setting was turned off can still be worn.
local function register()
  local names = zex:GetTexts('zex_character') or {}
  for slot, k in pairs(KINDS) do
    zex:RegisterItem(k.name, { label = names[slot] or slot, weight = k.weight, stack = 1, model = k.model })
    zex:RegisterUsableItem(k.name, function(src, item) wear(src, item) end)
  end
end
CreateThread(function()
  while WithZex == nil do Wait(200) end
  if WithZex then register() end
end)
AddEventHandler('onResourceStart', function(name) if name == 'zexframework' and WithZex then register() end end)
