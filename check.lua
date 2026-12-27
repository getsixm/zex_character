-- The rules of the character, checked by the server. The player only asks.
local DEFAULT = { MinLetters = 2, MaxLetters = 20, MinAge = 18, MaxAge = 99 }
local C = type(Config) == 'table' and Config or {}
Rules = {}
for name, default in pairs(DEFAULT) do
  local v = C[name]
  Rules[name] = math.tointeger(v == nil and default or v)
  if not Rules[name] or Rules[name] < 1 or name == 'MaxLetters' and Rules[name] > 32 then
    print(('^3zex_character, config.lua: %s = %s is wrong, write a whole number%s. Used: %d.^7'):format(name, tostring(v), name == 'MaxLetters' and ' between 1 and 32' or '', default))
    Rules[name] = default
  end
end

-- 王: one sign is a whole name.
local function isChinese(c) return c >= 0x4E00 and c <= 0x9FFF or c >= 0x3400 and c <= 0x4DBF end

-- A letter of the languages of ZEX: latin, with or without an accent, cyrillic, arabic,
-- hebrew or chinese.
local function isLetter(c)
  return c >= 65 and c <= 90 or c >= 97 and c <= 122 or c >= 0xC0 and c <= 0x24F and c ~= 0xD7 and c ~= 0xF7
    or c >= 0x400 and c <= 0x481 or c >= 0x48A and c <= 0x52F
    or c >= 0x620 and c <= 0x64A or c >= 0x671 and c <= 0x6D3
    or c >= 0x5D0 and c <= 0x5EA or c == 0x5F3
    or isChinese(c)
end

-- "é" → "É". string.upper only knows the letters without an accent.
local function upper(c)
  if c >= 97 and c <= 122 or c >= 0xE0 and c <= 0xFE then return c - 32 end
  if c == 0xFF then return 0x178 end
  if c >= 0x430 and c <= 0x44F then return c - 32 end   -- cyrillic
  if c >= 0x450 and c <= 0x45F then return c - 80 end
  if c == 0x491 or c == 0x219 or c == 0x21B then return c - 1 end
  local evenIsSmall = c >= 0x139 and c <= 0x148 or c >= 0x179 and c <= 0x17E   -- here, the small letter is the even number
  if c >= 0x100 and c <= 0x17E and c % 2 == (evenIsSmall and 0 or 1) and c ~= 0x131 and c ~= 0x138 and c ~= 0x149 then return c - 1 end
  return c
end

-- "el  idrissi" → "El Idrissi". Returns nil and what is wrong.
function CheckName(text, label)
  if type(text) ~= 'string' or #text > 200 or not utf8.len(text) then return nil, T('letters_only', label) end
  text = text:gsub('’', '\''):gsub('[ \t\r\n]+', ' '):gsub('^ ', ''):gsub(' $', '')
  local out, start, letters, chinese = {}, true, 0, false
  for _, c in utf8.codes(text) do
    if isLetter(c) then
      out[#out + 1] = utf8.char(start and upper(c) or c)
      start, letters, chinese = false, letters + 1, chinese or isChinese(c)
    elseif (c == 32 or c == 45 or c == 39) and not start then
      out[#out + 1] = utf8.char(c)
      start = true
    else
      return nil, T('letters_only', label)
    end
  end
  if start and letters > 0 then return nil, T('last_letter', label) end
  if #out < (chinese and 1 or Rules.MinLetters) or #out > Rules.MaxLetters then return nil, T('length', label, Rules.MinLetters, Rules.MaxLetters) end
  return table.concat(out)
end

local DAYS = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }

-- day, month, year: whole numbers. Returns "DD/MM/YYYY", or nil and what is wrong.
function CheckDate(day, month, year)
  day, month, year = math.tointeger(tonumber(day)), math.tointeger(tonumber(month)), math.tointeger(tonumber(year))
  local leap = year and (year % 4 == 0 and year % 100 ~= 0 or year % 400 == 0)
  if not (day and month and year) or year < 1900 or year > 2999 or not DAYS[month] or day < 1
    or day > (month == 2 and leap and 29 or DAYS[month]) then
    return nil, T('no_date')
  end
  local now = os.date('*t')
  local age = now.year - year - ((now.month < month or now.month == month and now.day < day) and 1 or 0)
  if age < Rules.MinAge or age > Rules.MaxAge then return nil, T('age', Rules.MinAge, Rules.MaxAge) end
  return ('%02d/%02d/%04d'):format(day, month, year)
end

local sexOf = {}
for _, p in ipairs(People) do sexOf[p[1]] = p[3] end
-- For each part of the body, the most: more belly than that and it looks pregnant.
local BODY = { chest = 100, belly = 60, hips = 100, legs = 100, arms = 100, upper_back = 100 }

-- The clothes set aside (undress.lua): slot → 'PIECE:PLACE …', and what is worn in their place. nil if it is not written so.
function CheckOff(off, under)
  local function clean(text, max)
    if type(text) ~= 'string' or #text > max * 26 then return nil end
    local l = {}
    for p in text:gmatch('%S+') do
      if not p:match('^%x+:%x+$') or #p ~= 25 then return nil end
      l[#l + 1] = p:upper()
    end
    return table.concat(l, ' ')
  end
  local kept, n = {}, 0
  for slot, text in pairs(type(off) == 'table' and off or {}) do
    text, n = clean(text, 16), n + 1
    if not text or n > 12 or type(slot) ~= 'string' or not slot:match('^%l+$') or #slot > 10 then return nil end
    kept[slot] = text
  end
  under = clean(under or '', 2)
  if not under then return nil end
  return kept, under
end

-- The most pieces in an outfit. Each place of the body holds one piece, and there are 135 of them with the tattoos: someone with many
-- tattoos wears more than 64. The game itself skips the pieces after the 128th, without a word.
MaxPieces = 128

-- The look received from the game, or nil, why, and what to tell the player if they can do something about it. All or nothing: a piece is
-- never dropped in silence. The same piece written twice counts once: the third value says how many there were. sex: the one of the identity. known: the model they already have.
function CheckLook(look, sex, known)
  if type(look) ~= 'table' or type(look.model) ~= 'string' or type(look.outfit) ~= 'string' or #look.outfit > 1000 * 17 then return nil, 'not an outfit' end
  if not look.model:match('^0x%x+$') or #look.model ~= 18 or look.model ~= known and (not sexOf[look.model] or Config.AnyModel == false and sexOf[look.model] ~= sex) then return nil, 'this person is not in the list' end
  local pieces, body, seen, twice = {}, {}, {}, 0
  for piece in look.outfit:gmatch('%S+') do
    if not piece:match('^%x+$') or #piece ~= 16 then return nil, ('not a piece: %s'):format(piece:gsub('[^%w]', '?'):sub(1, 20)) end
    if seen[piece:upper()] then twice = twice + 1 else pieces[#pieces + 1], seen[piece:upper()] = piece, true end
  end
  if #pieces > MaxPieces then return nil, ('more than %d pieces'):format(MaxPieces), T('clothes_too_many', #pieces, MaxPieces) end
  for name, value in pairs(type(look.body) == 'table' and look.body or {}) do
    local zone, kind = tostring(name):match('^([%a_]+)_(%a+)$')
    value = math.tointeger(tonumber(value))
    if not BODY[zone] or kind ~= 'fat' and kind ~= 'muscle' or not value then return nil, 'the body' end
    if value ~= 0 then body[name] = math.max(-50, math.min(BODY[zone], value)) end
  end
  return { model = look.model, outfit = table.concat(pieces, ' '), body = body }, nil, twice > 0 and twice or nil
end
