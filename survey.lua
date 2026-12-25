-- The survey of the pieces: ZexM really tries, one by one on this character, every piece the screen could show for it,
-- and writes the result in logs/pieces-prouvees.txt of the launcher. Started by Config.Survey.Command; the same
-- command stops it, and a survey stopped goes on from there. proven.lua reads the result.
Survey = { running = false }

-- Never tried together: one would hide or push out the other.
local GROUPS = {
  bottom = { 'pants', 'shorts', 'skirt', 'dress', 'costume', 'swimsuit', 'bodysuit', 'lingerie', 'swim_bottoms', 'leggings', 'jumpsuit', 'towel' },
  top = { 'tshirt', 'tanktop', 'shirt', 'sweater', 'hoodie', 'vest', 'jacket', 'bra', 'sports_top', 'corset', 'gilet' },
  skull = { 'hair', 'hair_back', 'wig', 'hat', 'helmet', 'mask', 'bandana', 'headphones', 'wraps' },
  eyes = { 'glasses', 'goggles', 'eyeglasses' },
  feet = { 'shoes', 'boots' },
}
local groupOf, codeOf = {}, {}
for group, names in pairs(GROUPS) do for _, name in ipairs(names) do groupOf[name] = group end end
for _, p in ipairs(Places) do codeOf[p[1]] = p[2] end

function Survey.Can()
  return type(SixM.StartOutfitSurvey) == 'function' and type(SixM.GetOutfitSurveyState) == 'function' and type(SixM.StopOutfitSurvey) == 'function'
end

-- What ZexM is asked to try: one line for each place, "<place> <group> <the place it needs, or -> <style + piece> …".
-- One style of each piece is enough.
local function list(sex)
  local limit = GetGameTimer() + 60000
  while SixM.GetOutfitPlaces() == '' and GetGameTimer() < limit do Wait(500) end   -- the game is still reading its pieces
  local worn, lines = Look.Worn(), {}
  if not next(worn) then return '' end
  Look.FindBodies(worn, sex)
  for i, p in ipairs(Places) do
    local line = { p[2], groupOf[p[1]] or p[2], p.with and codeOf[p.with] or '-' }
    for _, piece in ipairs(Look.Pieces(p[2], worn[p[2]])) do line[#line + 1] = piece.variants[1] .. piece.object end
    if #line > 3 then lines[#lines + 1] = table.concat(line, ' ') end
    if i % 8 == 0 then Wait(0) end
  end
  return table.concat(lines, '\n')
end

-- Seconds for one piece, before this game has shown its own pace. Seen in the game on 17/12: 424 pieces in 180 s, nearly all
-- refused. It is corrected after 50 pieces.
local PACE = 0.43

-- In a thread, until the end. say(kind, seconds, text, …): a notification. stays(text, …): what stays on the screen.
-- The states of ZexM: "en cours", "fini" or "arrêté", then tried, total, worn, refused, no answer, seconds and, since lot 10, not
-- tried because what goes with them is unknown; or "échec : …".
function Survey.Run(sex, say, stays)
  local function failed(why)
    print(('^3zex_character, survey: %s^7'):format(why))
    say('error', 8, 'survey_failed')
  end
  say('info', 3, 'wait')
  local text = list(sex)
  if Survey.stop then return say('info', 6, 'survey_stopped', 0, 0) end
  if text == '' then return failed('the game has not read the clothes or the pieces yet') end
  if not SixM.StartOutfitSurvey(text) then return failed(SixM.GetOutfitSurveyState()) end
  local start, told, asked, announced = GetGameTimer(), GetGameTimer(), false, false
  while true do
    Wait(1000)
    if Survey.stop and not asked then
      asked = true
      SixM.StopOutfitSurvey()
    end
    local state = tostring(SixM.GetOutfitSurveyState())
    local word, done, total, worn, refused, silent, seconds = state:match('^(.-) (%d+) (%d+) (%d+) (%d+) (%d+) (%d+)')
    if not word then return failed(state) end
    done, total, worn, refused, silent, seconds = tonumber(done), tonumber(total), tonumber(worn), tonumber(refused), tonumber(silent), tonumber(seconds)
    silent = silent + (tonumber(state:match('^.- %d+ %d+ %d+ %d+ %d+ %d+ (%d+)')) or 0)
    if word ~= 'en cours' then
      print(('zex_character, survey: %s'):format(state))
      if word ~= 'fini' then return say('info', 8, 'survey_stopped', done, total) end
      if total == 0 then return say('success', 8, 'survey_nothing') end
      return say('success', 15, 'survey_done', worn, refused, silent)
    end
    local now = GetGameTimer()
    if total == 0 and now - start > 30000 then
      SixM.StopOutfitSurvey()
      return failed('ZexM did not begin')
    end
    if total > 0 and not asked then
      local pace = done >= 50 and seconds / done or PACE
      local minutes = math.max(1, math.ceil(pace * (total - done) / 60))
      if not announced then
        announced = true
        say('info', 12, 'survey_started', total, minutes)
      end
      if not stays('survey_progress', done, total, worn, minutes) and now - told >= 60000 then
        told = now
        say('info', 6, 'survey_progress', done, total, worn, minutes)
      end
    end
  end
end
