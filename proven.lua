-- The pieces really tried on each model, in the game. This is the only place that reads them:
--   proven.txt: a copy of logs/pieces-prouvees.txt, written by the survey of ZexM (ZexM.StartOutfitSurvey), for all the players;
--   ZexM.GetProvenOutfitPieces: the survey made on this PC, for a model that proven.txt does not know.
-- A model in neither of them: nothing is left out.
-- The server only checks the file, when it starts, and says in its console why it is not used.
local VERSION = '2'
local models

local function plain(model) return (tostring(model):upper():gsub('^0X', '')) end

-- A key is 16 digits: the style, then the piece. Tried in one style, a piece is proven in all of them.
local function add(set, key) set[key:sub(9)] = true end

-- D <model>: its survey starts. F <model>: it went to the end. Without F after the last D, the model is left out.
-- P <model> <place> <key> ok -. The last line about a key counts; anything but ok: not proven.
-- V 2: the version of the file. What is above this line comes from surveys that judged wrong: forgotten. Without it, or
-- with another version, the whole file is left aside and nothing is left out. Returns why, nil if all is well.
local function readFile()
  local lines, finished, known = {}, {}, false
  models = {}
  local text = LoadResourceFile(GetCurrentResourceName(), 'proven.txt')
  if not text then return nil end
  for line in text:gsub('^\239\187\191', ''):gmatch('[^\r\n]+') do
    local version = line:match('^%s*V%s+(.-)%s*$')
    if version and version ~= VERSION then
      return ('it is a "V %s" file and only "V %s" can be read here. Update zex_character.'):format(version:sub(1, 20), VERSION)
    elseif version and not known then
      lines, finished, known = {}, {}, true
    end
    local mark, of = line:match('^([DF])%s+(%S+)')
    if mark then finished[plain(of)] = mark == 'F' end
    local model, place, key, result = line:match('^P%s+(%S+)%s+(%x+)%s+(%x+)%s+(%S+)')
    if model and #key == 16 then
      model, place = plain(model), place:upper()
      lines[model] = lines[model] or {}
      lines[model][place] = lines[model][place] or {}
      lines[model][place][key:upper()] = result == 'ok' or nil
    end
  end
  if not known then return ('the line "V %s" is missing: it is empty or too old. Do /testpieces again and copy the new file.'):format(VERSION) end
  for model, done in pairs(finished) do
    if done then
      models[model] = {}
      for place, keys in pairs(lines[model] or {}) do
        models[model][place] = {}
        for key in pairs(keys) do add(models[model][place], key) end
      end
    end
  end
end

-- What is proven at a place of the model worn now: { ['<piece>'] = true }, empty if nothing is.
-- nil: the survey of this model was never made, or not to the end.
function Proven(model, place)
  if not models then readFile() end
  local known = models[plain(model)]
  if known then return known[place] or {} end
  local text = ZexM.GetProvenOutfitPieces and ZexM.GetProvenOutfitPieces(place)
  if type(text) ~= 'string' then return nil end
  local set = {}
  for key in text:gmatch('%x+%s+(%x+)') do if #key == 16 then add(set, key:upper()) end end
  return set
end

if IsDuplicityVersion() then
  local problem = readFile()
  if problem then print('^3zex_character: proven.txt is not used, every piece stays in the lists: ' .. problem .. '^7') end
end
