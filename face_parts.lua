-- Which eyes, teeth and lashes go with each head: a wrong pair puts the eyes on the chin, or a black plate on the neck.
-- fits.lua does not know it: it offers the same eyes and teeth to everyone. Only what was really seen right in the game.
-- Read when Config.FaceParts = true: a head that is not here is not offered, and the head of the model itself keeps its
-- own eyes, teeth and lashes. The codes are those of fits.lua:
--   ['<head>'] = { eyes = { '<piece>' }, teeth = { '<piece>' }, lashes = { '<piece>' } },
HeadParts = {
}
