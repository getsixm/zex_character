-- Reads photo_plan.txt, on the server: which pieces to photograph, on which body, with which camera, and what to take off.
-- The file is written by a tool from the game, never by hand. Its lines:
--   C <camera> <height> <middle> <left> <angle> <tilt> <distance>
--     height: of the photo, in meters. middle: above the middle of the character. left: towards their left.
--     angle: around them, 0 is the front, 90 their left, 180 the back. tilt: negative, from above. For a man; a woman: x 0.95
--   S <m or f> <model> <place:piece> …      who wears the pieces of this body, and the clothes that always stay
--   F <pass> <family> <m or f> <name> <place> <camera> <mode> <places to take off, or -> <how many>
--     mode: seul, a piece that can be photographed without the body (Config.Photos.EmptyBody), or corps
--   K <piece> …                             the pieces of the F line above: style and piece, 16 letters
--   T <model> <head>, M <model> …           a person: a photo of the head and one of the whole body. T: of this head too
local RES = GetCurrentResourceName()
local WOMAN = 0.95

PhotoPlan = { nameOf = { person_head = 'person_head', person_body = 'person_body' }, codeOf = {} }
for _, p in ipairs(Places) do PhotoPlan.codeOf[p[1]], PhotoPlan.nameOf[p[2]] = p[2], p[1] end
local HEAD = PhotoPlan.codeOf.head

-- body: 'm', 'f', or 'p' for the photos of a person.
function PhotoPlan.Key(body, place, piece) return body .. ' ' .. place .. ' ' .. piece end
function PhotoPlan.IsModel(model) return type(model) == 'string' and #model == 18 and model:match('^0x%x+$') ~= nil end

-- The number of a piece in the creation screen. 0: it is not there.
local numbers = {}
function PhotoPlan.Number(body, place, piece)
  local key = body .. place
  if not numbers[key] then
    local list = {}
    for object in ((Fits[place] and Fits[place]['*'] or '') .. ' ' .. (Fits[place] and Fits[place][body] or '')):gmatch('%x+') do list[#list + 1] = object end
    table.sort(list)
    numbers[key] = {}
    for i, object in ipairs(list) do numbers[key][object] = i end
  end
  return numbers[key][piece:sub(-8)] or 0
end

local function hex(word, n) return word ~= nil and #word == n and word:match('^%x+$') ~= nil end

-- One line of the plan. Returns what is wrong, if something is.
local function readLine(plan, w)
  local kind = w[1]
  if kind == 'C' then
    local v = {}
    for i = 1, 6 do v[i] = tonumber(w[i + 2]) end
    if not v[6] or #v < 6 or v[1] <= 0 or v[6] <= 0 then return 'a camera has a name and six numbers' end
    plan.cameras[w[2]] = { height = v[1], middle = v[2], left = v[3], angle = v[4], tilt = v[5], distance = v[6] }
  elseif kind == 'S' then
    local s = { model = '0x' .. (w[3] or ''), clothes = {} }
    if not (w[2] or ''):match('^[mf]$') or not PhotoPlan.IsModel(s.model) then return 'm or f, then a model' end
    for i = 4, #w do
      local place, piece = w[i]:match('^(%x+):(%x+)$')
      if not hex(place, 8) or not hex(piece, 16) then return ('"%s" is not a piece'):format(w[i]) end
      s.clothes[#s.clothes + 1] = { place = place, piece = piece }
    end
    plan.bodies[w[2]] = s
  elseif kind == 'F' then
    plan.line = nil
    local line = { pass = tonumber(w[2]), body = w[4], place = w[6], off = {}, alone = w[8] == 'seul' }
    local camera = plan.cameras[w[7] or '']
    if not (line.body or ''):match('^[mf]$') then return 'the body is m or f' end
    if not PhotoPlan.nameOf[line.place or ''] then return 'this place is not in places.lua' end
    if not camera then return 'this camera is not written above' end
    if not w[9] then return 'what to take off is missing' end
    local k = line.body == 'f' and WOMAN or 1
    line.camera = { height = camera.height * k, middle = camera.middle * k, left = camera.left, angle = camera.angle, tilt = camera.tilt, distance = camera.distance }
    for place in w[9]:gmatch('%x+') do if #place == 8 then line.off[#line.off + 1] = place end end
    plan.line = line
  elseif kind == 'K' then
    local line = plan.line
    if not line then return 'no F line above, or a wrong one' end
    for i = 2, #w do if not hex(w[i], 16) then return ('"%s" is not a piece'):format(w[i]) end end
    for i = 2, #w do plan.add(line.body, line.place, w[i], line) end
  elseif kind == 'T' or kind == 'M' then
    local model = '0x' .. (w[2] or '')
    if not PhotoPlan.IsModel(model) then return 'a model is expected' end
    local face, whole = plan.cameras.tete, plan.cameras.entier
    if not face or not whole then return 'the cameras "tete" and "entier" are needed' end
    plan.add('p', 'person_head', w[2], { pass = 1, place = 'person_head', model = model, camera = face, off = {} })
    plan.add('p', 'person_body', w[2], { pass = 1, place = 'person_body', model = model, camera = whole, off = {} })
    if kind == 'T' and hex(w[3], 8) then plan.add('p', HEAD, w[3], { pass = 1, place = HEAD, model = model, camera = face, off = {} }) end
  elseif kind ~= 'V' then return ('"%s" is not known'):format(kind) end
end

-- Returns { bodies = { m = { model, clothes }, … }, list = { { body, place, piece, line }, … }, lineOf = { [key] = line } }.
-- line: { pass, place, camera, off, alone, model }. A line with a mistake is not used, and the console says which one.
function PhotoPlan.Read(file)
  local plan = { cameras = {}, bodies = {}, list = {}, lineOf = {} }
  function plan.add(body, place, piece, line)
    local key = PhotoPlan.Key(body, place, piece)
    if plan.lineOf[key] then return end
    plan.lineOf[key] = line
    plan.list[#plan.list + 1] = { body = body, place = place, piece = piece, line = line }
  end
  local n, text = 0, LoadResourceFile(RES, file)
  if not text then print(('^3zex_character: %s is missing^7'):format(file)) end
  for one in ((text or '') .. '\n'):gmatch('(.-)\r?\n') do
    n = n + 1
    local w = {}
    if one:sub(1, 1) ~= '#' then for word in one:gmatch('%S+') do w[#w + 1] = word end end
    local why = w[1] and readLine(plan, w)
    if why then print(('^3zex_character, %s, line %d: %s. This line is not used.^7'):format(file, n, why)) end
  end
  return plan
end
