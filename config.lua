-- The character of each player. Restart the server after a change.
-- Everything else has a good value, in defaults.lua: to change one, copy its line here.
Config = {
  MinLetters = 2,        -- the fewest letters in a first or last name (in Chinese, one sign is enough)
  MaxLetters = 20,       -- the most letters, up to 32
  MinAge = 18,           -- the youngest age accepted
  MaxAge = 99,           -- the oldest age accepted

  -- From the inventory, players take each piece of clothing off and put it back on. false: they cannot, your scripts still can (README.md).
  Undress = true,
  UnderMen = { shorts = '89D3F1AE' },                       -- what a man wears once his pants are off: nobody is ever naked
  UnderWomen = { shorts = 'AFD3D04B', bra = '4D6818A9' },   -- a woman: once her pants are off, and once her top is off

  Alone = true,          -- true: a new player is alone in their world while they create their character. false: the others walk by
  AnyModel = true,       -- true: every player can be any model of people.lua. false: only those of the sex in their identity
  SwimwearTab = false,   -- true: swimwear has its own tab. false: it stays with the whole outfits
  MorePieces = false,    -- true: 323 more clothes (more_fits.lua), not all looked at yet

  -- The player changes their character. Radius: metres around the arrival point of zexframework. Anywhere: the ranks that can do it everywhere.
  Change = { Enabled = true, Command = 'perso', Radius = 15.0, Anywhere = { 'admin', 'superadmin', 'owner' } },

  -- /character <player>: the staff asks a player to make their whole character again. Only with zexframework.
  Again = { Enabled = true, Command = 'character', Rank = { 'admin', 'superadmin', 'owner' } },

  Start = false,         -- without zexframework only: where a new player arrives, { x = 0.0, y = 0.0, z = 0.0, h = 0.0 }
}
