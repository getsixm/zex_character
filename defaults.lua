-- What config.lua does not say. Do not write here: an update replaces this file. To change something, copy its line into
-- config.lua, that one wins. A block can be copied in part: Photos = { Enabled = true } keeps the rest of what is here.
local DEFAULTS = {
  MinLetters = 2, MaxLetters = 20, MinAge = 18, MaxAge = 99, Alone = true,
  Undress = true, UnderMen = { shorts = '89D3F1AE' }, UnderWomen = { shorts = 'AFD3D04B', bra = '4D6818A9' },
  Change = { Enabled = true, Command = 'perso', Radius = 15.0, Anywhere = { 'admin', 'superadmin', 'owner' } },
  Again = { Enabled = true, Command = 'character', Rank = { 'admin', 'superadmin', 'owner' } },
  AnyModel = true, SwimwearTab = false, MorePieces = false, Start = false,
  Details = false,   -- true: the console also writes the code of every piece of clothing, to look for a problem

  -- TOOLS

  -- The three tools to prepare the clothes (/testperso, /testpieces, /photopieces) are off: copy their line into config.lua with Enabled = true.

  -- /testperso: the whole creation again, identity included, anywhere, to try it.
  -- Rank: one rank, or several: { 'admin', 'owner' }.
  -- Save = false: the screen says it, nothing is kept and the player gets their character back at the end.
  -- Save = true: it replaces their character.
  Test = { Enabled = false, Command = 'testperso', Rank = 'owner', Save = false },

  -- /testpieces: the game really tries every piece on the model you are, one by one, and writes which ones
  -- fit in logs/pieces-prouvees.txt of the launcher (README.md). It takes a while; the same command stops it.
  Survey = { Enabled = false, Command = 'testpieces', Rank = { 'admin', 'superadmin', 'owner' } },

  -- /photopieces: a first try, photos of some haircuts on the model you are. /photopieces all: every piece of
  -- photo_plan.txt, for hours. Both stop and go on later (README.md).
  -- Count: how many haircuts for the try, spread over the whole list. Size: pixels, 384 at most.
  -- Settle: wait until the image is still, 3 seconds at most. The character breathes: false may be enough, and faster.
  -- Delay: milliseconds before each photo. A photo that shows the haircut before it: put more.
  -- EmptyBody: clothes alone, without the body, if the game accepts it. Never tried: one piece first (/photopieces sample).
  Photos = {
    Enabled = false, Command = 'photopieces', Rank = { 'admin', 'superadmin', 'owner' },
    Count = 20, Size = 192, Delay = 500, Settle = true, EmptyBody = false,
  },

  -- SCREEN

  -- true: while the screen is open, a click never throws a punch or fires.
  CutHits = true,

  -- true: the piece under the mouse is shown on the character, and goes away with the mouse. false: only a click puts it on.
  TryOnHover = true,

  -- The camera, for each view of the creation screen, in meters. The red line follows by itself.
  -- Distance: from the character. Smaller: closer.
  -- Height: of the camera, 0 is the middle of the character. Higher: the character goes down on the screen.
  Cameras = {
    all     = { Distance = 2.70, Height = 0.40 },    -- identity, model, clothes
    top     = { Distance = 2.30, Height = 0.50 },    -- chest, belly, arms, back, necklace, backpack
    head    = { Distance = 1.50, Height = 0.58 },    -- face, hair, beard, makeup, hats, glasses
    middle  = { Distance = 1.90, Height = 0.04 },    -- hands, gloves, watches, tattoos of the belly and the arms
    legs    = { Distance = 2.40, Height = -0.42 },   -- hips, legs, pants
    feet    = { Distance = 1.70, Height = -0.54 },   -- shoes, socks, anklets
    summary = { Distance = 2.60, Height = 0.38 },    -- the summary
  },

  -- CLOTHES

  -- Pieces never shown, for everybody. Each piece tried is written in the F8 console: copy it here.
  -- A character already saved with one of them keeps it, and still sees it in the list.
  HiddenPieces = {
    '147C7E03', 'AB8C5674', 'ABC637DA', 'B24237E7', 'D1643A46',   -- five heads never seen on anyone in the game
    '7FBF511F', '65783CE6',   -- two pairs of glasses: the game takes them, and shows nothing
    '33B535E4', '83E2D60A',   -- two necklaces: the game takes off the skirt or the dress for them
  },

  -- Pieces that do not go with a model, a head, or another piece: { ['0x<model>' or '<piece>'] = { '<piece>', … } }.
  -- With a model or a head: not shown. Two clothes: never together, the one worn is taken off for the new one.
  HiddenWith = {
    ['0x0520920FDF951443'] = { '01726ADB' },   -- Raul, this hoodie: his chest and his back disappear
    ['2F18BFBF'] = { '443751DB', '0C2BC926', '15DAD4DC', '23D49596', '2DCAC8A0', '29BB85EE' },   -- the suit vest, shirts worn open: they go through it
  },

  -- The head, the eyes, the teeth and the lashes, one by one. The eyes of one head do not fit another: they can end up on
  -- the chin. false: not in the screen, the face is chosen with the whole person, and a character saved with the wrong ones
  -- gets back those of its model. true: only what face_parts.lua says goes together. 'all': no limit, only to try them.
  FaceParts = false,

  -- An older ZexM undoes a piece that takes the place of another, like pants over shorts. So what it replaces is taken
  -- off first. A ZexM that does it by itself says so, and this table is then not read.
  -- The names are those of places.lua. Off: taken off before, if worn. Back: what of it is put back on after.
  -- If the new piece fails, everything taken off comes back. {}: nothing is taken off first.
  -- Tried in the game, except Back. Jackets and hats are not here: many go well with the shirt or the glasses worn. When
  -- one does not, ZexM says what it replaces: that is taken off, and it is asked again.
  TakeOffFirst = {
    pants   = { Off = { 'shorts', 'skirt', 'dress', 'costume', 'shoes' }, Back = { 'shoes' } },
    shorts  = { Off = { 'pants', 'skirt', 'dress', 'costume' } },
    skirt   = { Off = { 'pants', 'shorts', 'dress', 'costume' } },
    dress   = { Off = { 'pants', 'shorts', 'skirt', 'costume', 'shirt', 'tshirt' } },
    boots   = { Off = { 'shoes' } },
    socks   = { Off = { 'shoes' } },
    sweater = { Off = { 'shirt', 'tshirt' } },
    hoodie  = { Off = { 'shirt', 'tshirt' } },
    vest    = { Off = { 'shirt', 'tshirt' } },
    tanktop = { Off = { 'shirt', 'tshirt' } },
  },
}

-- The lists are taken whole, the other blocks line by line.
local BLOCKS = { Change = true, Again = true, Test = true, Survey = true, Photos = true, Cameras = true, UnderMen = true, UnderWomen = true }
Config = type(Config) == 'table' and Config or {}
for name, value in pairs(DEFAULTS) do
  if Config[name] == nil then
    Config[name] = value
  elseif BLOCKS[name] and type(Config[name]) == 'table' then
    for line, v in pairs(value) do if Config[name][line] == nil then Config[name][line] = v end end
  end
end
