-- The photos of the pieces (photos.lua): which one is next, what is accepted, where they are kept. Only for a player whose
-- command was accepted here, by their rank. A photo goes in the table zex_character_photos; the export writes them all in
-- the folder photos, which comes with the resource: the screen shows them from there. How to take each piece: photo_plan.txt, read by photo_plan.lua.
local RES = GetCurrentResourceName()
local MAX = 640 * 1024        -- the longest image, in characters. 384 x 384 without any loss is about 590,000 at the very most
local ALLOWED = 1800          -- seconds after the command
local TRIES = 3               -- for a piece the game refuses, or that was not the one worn on its photo
local keyOf = PhotoPlan.Key

-- player → { till, mode, only, once, model, sex, running, rows, queue, now, total, kept, taken, ms, wear, moving, size }
--   mode: 'try', 'all', 'sample' or 'retry'     once: the word of the command, used one time
--   only: a place or the number of a pass, after 'all'
--   queue: what is left, in order     now: the one their game is taking
local shooting = {}
local plan                    -- what is in the file, read again at each command

local sexOf = {}
for _, p in ipairs(People) do sexOf[p[1]] = p[3] end

function SetupPhotos()
  MySQL.query.await([[CREATE TABLE IF NOT EXISTS zex_character_photos (
    body VARCHAR(1) NOT NULL, place VARCHAR(16) NOT NULL, piece VARCHAR(16) NOT NULL, model VARCHAR(18) NULL,
    number INT NOT NULL, trial INT NOT NULL DEFAULT 0, tries INT NOT NULL DEFAULT 0,
    image MEDIUMTEXT NULL, ms INT NULL, settled INT NULL,
    PRIMARY KEY (body, place, piece)
  ) DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci]])
  MySQL.align({ 'zex_character_photos' })
end

-- The weather ------------------------------------------------------------------------------------------
-- The same light on every photo: the weather that changes by itself (6m_meteo_cycle) waits until the end, for everybody.

local cycle   -- what is written in 6m_meteo_cycle, while it waits
local function holdWeather()
  local now = GetConvar('6m_meteo_cycle', '')
  if cycle or now == '' then return end
  cycle = now
  SetConvar('6m_meteo_cycle', '')
end
local function freeWeather()
  for _, s in pairs(shooting) do if s.running then return end end
  if not cycle then return end
  local kinds, first = {}, 1
  for kind in cycle:gmatch('[^,;]+') do kinds[#kinds + 1] = kind:match('^%s*(.-)%s*$') end
  local now = SixM.GetWorldWeather and SixM.GetWorldWeather()
  for i, kind in ipairs(kinds) do if kind == now then first = i break end end
  local list = {}
  for i = 0, #kinds - 1 do list[#list + 1] = kinds[(first - 1 + i) % #kinds + 1] end   -- starts again from the weather of now
  if GetConvar('6m_meteo_cycle', '') == '' then SetConvar('6m_meteo_cycle', table.concat(list, ', ')) end
  cycle = nil
end

-- What is accepted ---------------------------------------------------------------------------------------

local LETTERS = {}
for i = 1, 64 do LETTERS[('ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'):byte(i)] = i - 1 end

-- Base64 to bytes.
local function decode(text)
  local bytes = {}
  for i = 1, #text, 4 do
    local a, b, c, d = text:byte(i, i + 3)
    local n = LETTERS[a] << 18 | LETTERS[b] << 12 | (LETTERS[c] or 0) << 6 | (LETTERS[d] or 0)
    bytes[#bytes + 1] = string.char(n >> 16, n >> 8 & 255, n & 255)
  end
  local out = table.concat(bytes)
  return out:sub(1, #out - #text:match('=*$'))
end

-- nil if it is a WebP as ZexM writes them: without loss, 512 pixels at most. Otherwise, why not.
local function wrong(image)
  if type(image) ~= 'string' then return 'no image' end
  if #image > MAX then return 'too big' end
  local text = image:match('^data:image/webp;base64,([A-Za-z0-9+/]+=?=?)$')
  if not text or #text % 4 ~= 0 or #text < 40 then return 'not an image' end
  local size = #text // 4 * 3 - #text:match('=*$')
  local b = decode(text:sub(1, 36))
  if b:sub(1, 4) ~= 'RIFF' or b:sub(9, 16) ~= 'WEBPVP8L' or b:byte(21) ~= 0x2F then return 'not a WebP' end
  if ('<I4'):unpack(b, 5) + 8 ~= size then return 'a WebP cut short' end
  local sides = ('<I4'):unpack(b, 22)
  if (sides & 0x3FFF) + 1 > 512 or (sides >> 14 & 0x3FFF) + 1 > 512 then return 'too many pixels' end
end

local function number(value, max)
  value = math.tointeger(tonumber(value))
  return value and math.max(0, math.min(max, value)) or 0
end
local function yes(value) return value == 1 or value == true end

-- What is left to take --------------------------------------------------------------------------------

-- What came with the resource: photos/list.txt, written by the export. key → its line.
local function shipped()
  local list = {}
  for line in (LoadResourceFile(RES, 'photos/list.txt') or ''):gmatch('[^\r\n]+') do
    local name, body, piece = line:match('^(%S+) ([mfp]) (%x+) ')
    local place = name and (PhotoPlan.codeOf[name] or PhotoPlan.nameOf[name] and name)
    if place then list[keyOf(body, place, piece)] = line end
  end
  return list
end

local function insert(rows)
  for start = 1, #rows, 200 do
    local marks, values = {}, {}
    for i = start, math.min(#rows, start + 199) do
      local r = rows[i]
      marks[#marks + 1] = '(?, ?, ?, ?, ?)'
      for _, v in ipairs({ r.body, r.place, r.piece, r.number, r.trial or 0 }) do values[#values + 1] = v end
    end
    MySQL.query.await('INSERT INTO zex_character_photos (body, place, piece, number, trial) VALUES ' .. table.concat(marks, ', ')
      .. ' ON DUPLICATE KEY UPDATE number = VALUES(number), trial = VALUES(trial)', values)
  end
end

local function readRows(where)
  local rows = MySQL.query.await('SELECT body, place, piece, model, number, tries, image IS NOT NULL AS done FROM zex_character_photos '
    .. (where or '') .. ' ORDER BY number, body') or {}
  for _, r in ipairs(rows) do r.done = yes(r.done) end
  return rows
end

-- The haircuts of the first try: evenly apart in the list of this model, from the first to the last.
local function chooseTrial(s)
  local hair, list, rows = PhotoPlan.codeOf.hair, {}, {}
  local body = s.sex == 'f' and 'f' or 'm'
  for _, p in ipairs(plan.list) do
    if p.place == hair and p.body == body and p.line.pass < 3 then list[#list + 1] = p end
  end
  table.sort(list, function(a, b) return a.piece:sub(-8) < b.piece:sub(-8) end)
  local count = math.min(#list, math.max(1, math.tointeger(tonumber(Config.Photos.Count)) or 20))
  for i = 1, count do
    local n = count == 1 and 1 or 1 + (i - 1) * (#list - 1) // (count - 1)
    rows[i] = { body = body, place = hair, piece = list[n].piece, number = PhotoPlan.Number(body, hair, list[n].piece), trial = 1 }
  end
  insert(rows)
end

local function readTrial(s)
  if s.once == 'redo' then MySQL.query.await('DELETE FROM zex_character_photos WHERE trial = 1') end
  local rows = readRows('WHERE trial = 1')
  if #rows > 0 then return rows end
  chooseTrial(s)
  return readRows('WHERE trial = 1')
end

local function readAll(s)
  if s.once == 'retry' then MySQL.update.await('UPDATE zex_character_photos SET tries = 0 WHERE image IS NULL') end
  local rows = readRows()
  if s.mode == 'retry' then return rows end
  local there, new = shipped(), {}
  s.shipped = 0
  for _, r in ipairs(rows) do there[keyOf(r.body, r.place, r.piece)] = true end
  for _, p in ipairs(plan.list) do
    local known = there[keyOf(p.body, p.place, p.piece)]
    if type(known) == 'string' and p.asked then s.shipped = s.shipped + 1 end
    if not known and p.asked then
      new[#new + 1] = { body = p.body, place = p.place, piece = p.piece, number = PhotoPlan.Number(p.body, p.place, p.piece) }
    end
  end
  if #new == 0 then return rows end
  insert(new)
  return readRows()
end

-- Is this piece asked by the command? s.only: a place, or a pass. Without it, the first pass.
local function isAsked(s, p)
  if s.mode ~= 'all' then return true end
  if tonumber(s.only) then return p.line.pass == tonumber(s.only) end
  return p.line.pass == 1 and (not s.only or p.place == (PhotoPlan.codeOf[s.only] or s.only))
end

-- Makes s.rows and s.queue, in the order of the plan; those that already failed, at the end.
local function prepare(s)
  plan = PhotoPlan.Read(s.mode == 'sample' and 'photo_plan_sample.txt' or 'photo_plan.txt')
  local order = {}
  for i, p in ipairs(plan.list) do
    p.asked, p.order = isAsked(s, p), i
    order[keyOf(p.body, p.place, p.piece)] = p
  end
  s.rows = s.mode == 'try' and readTrial(s) or readAll(s)
  s.once, s.queue = nil, {}
  s.total, s.kept = s.shipped or 0, s.shipped or 0   -- those that came with the resource
  for _, r in ipairs(s.rows) do
    local p, taken = order[keyOf(r.body, r.place, r.piece)], r.model
    if p and p.asked then
      local own = plan.bodies[r.body]
      r.line, r.order = p.line, p.order
      r.model = s.mode == 'try' and s.model or p.line.model or own and own.model or s.model
      r.base = s.mode ~= 'try' and own and own.clothes or nil
      -- The photos of the try are on the model of the player: done again on the one who wears them all.
      if s.mode ~= 'try' and taken ~= r.model then r.done = false end
      s.total = s.total + 1
      if r.done then s.kept = s.kept + 1
      elseif r.tries < TRIES then s.queue[#s.queue + 1] = r end
    end
  end
  table.sort(s.queue, function(a, b)
    if a.tries ~= b.tries then return a.tries < b.tries end
    return a.order < b.order
  end)
end

-- The next one to take, or nil.
local function nextStep(s)
  local r = table.remove(s.queue, 1)
  s.now = r
  return r and { place = r.place, piece = r.piece, model = r.model, camera = r.line.camera, off = r.line.off, alone = r.line.alone, base = r.base,
    person = r.line.model ~= nil,
    left = #s.queue + 1, total = s.total } or nil
end

-- The photos of the first try, for the sheet.
local function sheetOf(s)
  local sheet = {}
  if s.mode == 'try' then for i, r in ipairs(s.rows) do sheet[i] = { number = r.number, done = r.done } end end
  return sheet
end

-- What the game asks -------------------------------------------------------------------------------------

local function allowed(src)
  local s = shooting[src]
  return s and (s.running or os.time() <= s.till) and s or nil
end

-- What is left for this command.
function Calls.photos_look(src, d)
  local s = allowed(src)
  if not s or s.running or type(d) ~= 'table' or not PhotoPlan.IsModel(d.model) then return nil end
  s.model, s.sex = d.model, sexOf[d.model]
  prepare(s)
  return { left = #s.queue, kept = s.kept, total = s.total, sheet = sheetOf(s) }
end

function Calls.photos_start(src, d)
  local s = allowed(src)
  if not s or s.running or not s.queue or type(d) ~= 'table' or d.model ~= s.model then return nil end
  if IsOnScreen(src) then return nil end   -- what is worn for the photos must never be saved as their character
  s.running, s.taken, s.ms, s.wear, s.moving, s.size = true, 0, 0, 0, 0, 0
  holdWeather()
  print(('zex_character, photos: %s (%d), model %s, %d to take, %d already there'):format(GetPlayerName(src) or '?', src, s.model, #s.queue, s.kept))
  return { step = nextStep(s) }
end

-- The same piece, with its style. The head of a person is known without it.
local function same(worn, piece) return type(worn) == 'string' and (worn == piece or #piece == 8 and worn:sub(-8) == piece) end

-- d: { piece, before, after, image, ms, wear, settled, same, gap, noise }, or { piece, refused } if the game did not put it on.
-- before, after: the piece worn at this place, read in the game just before and just after the photo.
-- same: twice, it looked like the photo of the piece before it. gap: how different they are; noise: two photos of one piece.
function Calls.photo(src, d)
  local s = allowed(src)
  if not s or not s.running or type(d) ~= 'table' then return nil end
  local r = s.now
  if not r or d.piece ~= r.piece then
    print('^3zex_character, photos: refused, unknown piece^7')
    return { ok = false }
  end
  local bad
  if d.refused then bad = 'the game did not put it on: ' .. tostring(d.refused):sub(1, 200)
  elseif not same(d.before, r.piece) or not same(d.after, r.piece) then
    bad = ('another piece was worn (%s before, %s after)'):format(tostring(d.before):sub(1, 18), tostring(d.after):sub(1, 18))
  elseif d.same == true and r.tries < TRIES - 1 then   -- behind another piece next time; the last time it is kept: they are really alike
    bad = 'it still shows the piece before it'
  end
  local why = not bad and wrong(d.image)
  if why then
    print(('^3zex_character, photos: refused, %s^7'):format(why))
    return { ok = false }
  end
  local ms, wear, settled = number(d.ms, 60000), number(d.wear, 60000), d.settled == true
  local change = bad and 'tries = tries + 1' or 'image = ?, ms = ?, settled = ?, model = ?'
  local values = bad and {} or { d.image, ms, settled and 1 or 0, r.model }
  for _, v in ipairs({ r.body, r.place, r.piece }) do values[#values + 1] = v end
  local ok, problem = pcall(MySQL.update.await, 'UPDATE zex_character_photos SET ' .. change .. ' WHERE body = ? AND place = ? AND piece = ?', values)
  if not ok then
    print(('^1zex_character, photos: %s^7'):format(tostring(problem)))
    return { ok = false }
  end
  local name = ('%s no. %d, piece %s'):format(PhotoPlan.nameOf[r.place], r.number, r.piece)
  if bad then
    r.tries = r.tries + 1
    if r.tries < TRIES then s.queue[#s.queue + 1] = r end
    print(('^3zex_character, photos: %s: %s. %s.^7'):format(name, bad, r.tries < TRIES and 'Done again at the end' or 'Left without a photo'))
  else
    local size = #d.image * 3 // 4
    r.done, s.kept, s.taken, s.ms, s.wear, s.size = true, s.kept + 1, s.taken + 1, s.ms + ms, s.wear + wear, s.size + size
    if not settled then s.moving = s.moving + 1 end
    local gap, noise = tonumber(d.gap), tonumber(d.noise)
    print(('zex_character, photos: %s: put on in %d ms, photo in %d ms, %s, %d KB%s'):format(name, wear, ms,
      settled and 'still' or 'STILL MOVING after 3 s', size // 1024, gap and noise and (', %.1f from the one before, breathing %.1f%s'):format(gap, noise,
        d.same == true and ': THE SAME IMAGE, to look at' or '') or ''))
  end
  return { ok = true, step = nextStep(s) }
end

-- d.i: the place of the photo in the sheet.
function Calls.photos_see(src, d)
  local s = allowed(src)
  local one = s and s.mode == 'try' and s.rows and type(d) == 'table' and s.rows[math.tointeger(d.i) or 0]
  if not one then return nil end
  local r = MySQL.single.await('SELECT image, ms, settled FROM zex_character_photos WHERE body = ? AND place = ? AND piece = ?', { one.body, one.place, one.piece })
  return r and r.image and { image = r.image, ms = r.ms, settled = yes(r.settled) } or nil
end

local function finish(src)
  local s = shooting[src]
  if not s or not s.running then return nil end
  s.running, s.now = false, nil
  freeWeather()
  if s.taken == 0 then print('zex_character, photos: none taken this time')
  else
    local n = 0
    for _, p in ipairs(plan.list) do if p.line.pass == 1 then n = n + 1 end end
    print(('zex_character, photos: %d taken, %d still moving. On average %d ms to put on, %d ms for the photo, %d KB. The %d photos of the plan (pass 1) would take about %d min and %d MB.')
      :format(s.taken, s.moving, s.wear // s.taken, s.ms // s.taken, s.size // s.taken // 1024, n,
        math.ceil((s.ms + s.wear) / s.taken * n / 60000), math.ceil(s.size / s.taken * n / 1048576)))
  end
  return { kept = s.kept, total = s.total, sheet = sheetOf(s) }
end
function Calls.photos_end(src) return finish(src) end

AddEventHandler('playerDropped', function()
  local src = tonumber(source)
  finish(src)
  shooting[src] = nil
end)
AddEventHandler('onResourceStop', function(resource)
  if resource ~= RES then return end
  shooting = {}
  freeWeather()
end)

function IsTakingPhotos(src) return shooting[src] ~= nil and shooting[src].running == true end

-- The export ---------------------------------------------------------------------------------------------

-- Every photo of the database in the folder photos: <place>_<m, f or p>_<piece>.webp, and list.txt: "<place> <body> <piece>
-- <ms> <settled>". What was already in the folder stays. Returns how many were written.
local function export()
  local list, written = shipped(), 0
  for _, r in ipairs(readRows('WHERE image IS NOT NULL')) do
    local one = MySQL.single.await('SELECT image, ms, settled FROM zex_character_photos WHERE body = ? AND place = ? AND piece = ?', { r.body, r.place, r.piece })
    local name, text = PhotoPlan.nameOf[r.place], one and one.image and one.image:match('base64,(.+)$')
    if name and text then
      local file = ('photos/%s_%s_%s.webp'):format(name, r.body, r.piece)
      if not SaveResourceFile(RES, file, decode(text), -1) then
        print(('^1zex_character, photos: %s could not be written^7'):format(file))
        break
      end
      list[keyOf(r.body, r.place, r.piece)] = ('%s %s %s %d %d'):format(name, r.body, r.piece, one.ms or 0, yes(one.settled) and 1 or 0)
      written = written + 1
    end
  end
  local lines = {}
  for _, line in pairs(list) do lines[#lines + 1] = line end
  table.sort(lines)
  if written > 0 then SaveResourceFile(RES, 'photos/list.txt', table.concat(lines, '\n') .. '\n', -1) end
  return written
end

-- For the screen -----------------------------------------------------------------------------------------
-- The photos of the folder, for the players who are on the screen: first which ones exist, then each one when it is shown.

local shelf                   -- { version, list, has }: what is in the folder. Read once, and again after an export
local ready, order = {}, {}   -- the last ones sent, ready to be sent again: name → text
local READY = 100

local function readShelf()
  local groups, names, has = {}, {}, {}
  for key, line in pairs(shipped()) do
    local body, place, piece = key:match('^(%S+) (%S+) (%S+)$')
    local group = PhotoPlan.nameOf[place] .. ' ' .. body
    if not groups[group] then groups[group], names[#names + 1] = {}, group end
    table.insert(groups[group], piece)
    has[('%s_%s_%s'):format(PhotoPlan.nameOf[place], body, piece)] = true
  end
  table.sort(names)
  for i, group in ipairs(names) do
    table.sort(groups[group])
    names[i] = group .. ' ' .. table.concat(groups[group], ' ')
  end
  shelf = { version = os.time(), list = table.concat(names, '\n'), has = has }
end

local PAIRS = {}   -- 12 bits → two letters
do
  local letters = {}
  for byte, n in pairs(LETTERS) do letters[n] = string.char(byte) end
  for n = 0, 4095 do PAIRS[n] = letters[n >> 6] .. letters[n & 63] end
end
-- Bytes to base64, a little at each image of the server.
local function encode(bytes)
  local out, n = {}, #bytes
  bytes = bytes .. ('\0'):rep(-n % 3)
  for i = 1, #bytes, 3 do
    local a, b, c = bytes:byte(i, i + 2)
    local v = a << 16 | b << 8 | c
    out[#out + 1] = PAIRS[v >> 12]
    out[#out + 1] = PAIRS[v & 4095]
    if i % 24576 == 1 and i > 1 then Wait(0) end
  end
  local text = table.concat(out)
  return text:sub(1, #text - -n % 3) .. ('='):rep(-n % 3)
end

local Shelf = {}
-- version: the one their game already has.
function Shelf.list(version)
  if not shelf then readShelf() end
  return shelf.version == version and {} or { version = shelf.version, list = shelf.list }
end
function Shelf.file(name)
  if type(name) ~= 'string' or not shelf or not shelf.has[name] then return nil end
  if ready[name] then return ready[name] end
  local bytes = LoadResourceFile(RES, 'photos/' .. name .. '.webp')
  if not bytes or #bytes == 0 then return nil end
  local text = 'data:image/webp;base64,' .. encode(bytes)
  if not ready[name] then
    ready[name], order[#order + 1] = text, name
    if #order > READY then ready[table.remove(order, 1)] = nil end
  end
  return text
end

local reading = {}
AddEventHandler('playerDropped', function() reading[tonumber(source)] = nil end)
RegisterNetEvent('zex_character:photo', function(id, name, d)
  local src = source
  if math.type(id) ~= 'integer' or not Shelf[name] or not IsOnScreen(src) or (reading[src] or 0) > 3 then return end
  reading[src] = (reading[src] or 0) + 1
  local ok, answer = pcall(Shelf[name], d)
  reading[src] = reading[src] and reading[src] - 1
  if not ok then print(('^1zex_character, photos: %s^7'):format(tostring(answer))) end
  TriggerClientEvent('zex_character:answer', src, id, ok and answer or nil)
end, { debit = 20 })

local exporting = false
local function startExport(src)
  if exporting then return end
  exporting = true
  CreateThread(function()
    local ok, n = pcall(export)
    exporting, shelf, ready, order = false, nil, {}, {}
    print(ok and ('zex_character, photos: %d written in the folder photos'):format(n) or ('^1zex_character, photos: %s^7'):format(tostring(n)))
    if src ~= 0 and ok then Tell(src, T('photos_exported', n), 'success') end
  end)
end

local WORDS = { redo = true, all = true, sample = true, retry = true, export = true }

-- The command, once the rank is checked. what: nil (the first try), 'redo' (the first try from its beginning), 'all' (only: a
-- place or a pass), 'sample' (a few pieces of each kind), 'retry' or 'export'. Returns false if it is not written well.
function AskPhotos(src, what, only)
  if what and not WORDS[what] or only and (what ~= 'all' or not tonumber(only) and not PhotoPlan.codeOf[only] and not PhotoPlan.nameOf[only]) then return false end
  if what == 'export' then return startExport(src) end
  if src == 0 then return end
  local s = shooting[src]
  if not s or not s.running then
    s = { mode = (not what or what == 'redo') and 'try' or what, only = only, once = what }
    shooting[src] = s
  end
  s.till = os.time() + ALLOWED
  TriggerClientEvent('zex_character:photos', src, what, only)
end
