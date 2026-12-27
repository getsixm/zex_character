# zex_character

The character of each player: identity, then model, body, hair, clothes and accessories. Made the first time they join, kept in the database. After that, they come back with the same character and the same clothes, and nothing is asked.

A resource for [ZexM](https://getzexm.com) servers. Version `0.8.1`, the one that comes with ZexM 0.4.6. It is public and you can modify it: see [the license](#license). What changed: [CHANGELOG](CHANGELOG.md).

> [!WARNING]
> The ZEX resources are still in beta. Names and settings can change between two versions.

| | |
|---|---|
| Needs | a ZexM server, [`zex_sql`](https://github.com/getsixm/zex) |
| Works better with | [`zexframework`](https://github.com/getsixm/zex) |
| Documentation | [getzexm.com/docs/zex/character](https://getzexm.com/docs/zex/character/) |

## Install

A server created with the ZexM launcher already has this resource. To add it to another server, or to take this version:

1. Stop the server. If it already has a folder `zex_character`, keep a copy: your changes would be lost.
2. Put this repository in the `resources` folder of the server. The folder must be named exactly `zex_character`: in the ZIP of GitHub, it is `zex_character-main`, rename it.
3. In `server.cfg`:

```cfg
ensure zex_sql
ensure zexframework     # optional
ensure zex_character
```

4. Start the server.

## How it works

Works with `zexframework`, or alone with the database. `zexframework` works without it.

While the database is off, nobody is asked to make a character again: `/perso` says that the character is not lost, and it comes back by itself when the database answers.

## Arriving

The loading screen stays until the player has their own character, in the clothes of the database (`ZexM.HoldArrival`). The others see nobody before that.

| | What the player sees |
|---|---|
| the character is ready | the loading screen goes |
| no character yet | the creation, behind the same screen |
| the database does not answer | after two tries, they enter with the person the game gave them, and are told that theirs is not lost. It is asked for again until it comes. Nothing is created, nothing is erased |
| the database is slow but answers | the loading screen stays, up to two minutes once the world is loaded, then the same |
| the server does not answer | the same after three tries of 20 seconds |
| the game did not put the clothes on | they enter in those of the model, and are told. What is kept does not change |
| the game did not load the person | they enter with the one they have, and are told. Theirs is asked for again six times in eight minutes, never in a vehicle or in front of a screen. For a first character, the creation opens |

Nobody is sent back to the launcher for their character. The time only counts once the world is loaded: a slow PC is not a failure. Saving on the character screen without changing anything never replaces the character that is kept. With a ZexM that does not have `HoldArrival`, nothing is held: the loading screen goes by itself, and the character comes as soon as the database answers.

When saving, the clothes are read with `ZexM.ReadPlayerOutfit`. Clothes that are still changing are not kept, and empty or half read clothes never replace good ones: the player is asked to wait and save again.

The clothes are watched for about 9 seconds after they are saved, and after each arrival: the game can take them off again. They are then asked again, twice at most. If they still do not stay, the player is told, what is kept does not change, and saving without changing anything keeps it too. A change asked by another resource during that time, even a piece taken off, is never undone (`ZexM.GetPlayerOutfitChange`).

`set 6m_ramasser_habits 1` in `config.cfg` (off as delivered, needs `zexframework`): a hat, glasses or a mask that the game knocks off lies on the ground as an item, the very piece with its color, and leaves the clothes kept. Its owner picks it up: it goes back on. Someone else: it stays an item, and using it wears it. The ground is full: it is kept as taken off, never lost.

If another resource puts something else on them during that time, a uniform for example, it is left alone: the console only says it.

The console of the server says it for each save:

```
zex_character: Alex (2): clothes received: 28 pieces, kept: 28, refused: 0
zex_character: Alex (2): clothes received: 0 pieces, kept: 0, refused: 0 (the game had not read them)
zex_character: Alex (2): clothes just saved, not worn, the game took them off: 44E21C90C626853B … What is kept does not change.
zex_character: Alex (2): clothes just saved, then changed by another resource: 44E21C90C626853B … What is kept does not change.
```

### Another framework

This is what any character script does. `LoadCharacter` is yours: it reads your database.

```lua
-- Client. The first line of the script, before anything waits. An older ZexM does not have it.
local NAME = GetCurrentResourceName()
local held = ZexM.HoldArrival and ZexM.HoldArrival(NAME, 120)
local function done(ok, why) if held then ZexM.ReleaseArrival(NAME, ok, why) end end

RegisterNetEvent('my:character', function(d)
  if d.error then return done(false, 'The database does not answer. Your character is not lost.') end
  if not d.look then   -- nobody yet: your creation screen, with its own camera
    ZexM.HoldLoadingScreenForCamera(true)
    done(true)
    return OpenMyCreation()
  end
  local function waitFor(f)
    local stop = GetGameTimer() + 60000
    while not f() do
      if GetGameTimer() > stop then return false end
      Wait(100)
    end
    return true
  end
  if not ZexM.SetPlayerModel(d.look.model) or not waitFor(ZexM.IsPlayerModelReady) then return done(false, 'The game did not load your character.') end
  ZexM.SetPlayerOutfit(d.look.outfit, '', d.look.model)
  waitFor(function() return ZexM.GetPlayerOutfitState() ~= 'en cours' end)
  done(ZexM.GetPlayerOutfitState() == 'faite', 'The game did not put your clothes on.')   -- 'faite': every piece was read again
end)
TriggerServerEvent('my:load')

-- Server. Always an answer, and a silent database is never "no character".
RegisterNetEvent('my:load', function()
  local src = source
  local ok, look = pcall(LoadCharacter, src)   -- nil: no character yet. An error: the database did not answer
  TriggerClientEvent('my:character', src, ok and { look = look } or { error = 'database' })
end)
```

To save: `local now = ZexM.ReadPlayerOutfit()`, and keep `now.model` and `now.outfit` only if `now.complete` is `true`.

## Coming from `6m-perso`

Characters made with `6m-perso` (table `sixm_personnages`) are taken over the first time their player joins. Remove `6m-perso` from `server.cfg`: both together would dress the player twice.

## Commands

| Command | What it does | In `config.lua` |
|---|---|---|
| `/perso` | change model, body and clothes, at the arrival point only: elsewhere, the message says how far it is and shows it on the map. The staff can do it anywhere | `Config.Change` |
| `/testperso` (off) | try the whole creation, anywhere, for one rank; nothing is kept unless `Save = true` | `Config.Test` |
| `/character <player>` | the staff asks a player to make their whole character again (with `zexframework`) | `Config.Again` |
| `/testpieces` (off) | ZexM really tries every piece on the model you are (see below); the same command stops it | `Config.Survey` |
| `/photopieces` (off) | takes photos of the pieces, 20 haircuts for a first try (see below); Backspace stops it | `Config.Photos` |

`Enabled = false` removes a command. The three marked (off) are tools to prepare the clothes: copy their line from `defaults.lua` into `config.lua` with `Enabled = true` to use them. Everything `config.lua` does not say is in `defaults.lua`, and a line of `config.lua` always wins. With `zexframework`, a line for one of these commands in its `config.commands.lua` (`perso = { enabled = true, name = 'look', access = 'everyone' },`) changes its name and who can use it. The arrival point is `Config.Start` of `zexframework`: it is written there only.

Without `zexframework`, the arrival point is at the end of `config.lua`, the words are those of `english.lua`, and the right to use `/testperso` is an ace:

```cfg
add_ace group.admin zex_character.testperso allow
```

## What the screen shows

- The models of `people.lua`, where you can rename or remove them. `Config.AnyModel = false`: only those of the sex in the identity.
- Four steps: identity (name, date of birth, sex), look (the model first, then body, face, hair…), outfit, summary. `/perso` starts at the model. The sex gives the first model; a model chosen after that stays, even if the sex is changed. The words on the left are the parts of the body, the strip at the bottom their pieces, the red line the place on the character. Only the pieces known to fit this person (`fits.lua`, written by a tool: never by hand), and only the parts where there is something to choose. `places.lua`: the places and their game codes, tattoos included. `page/page.js`, at the top: under which part each place is listed.
- Arrows or the wheel: the next piece. Hold an arrow: faster and faster. Type a number and Enter, pull the bar, or G: see them all. Up and down: the next part of the body. Drag the character to turn it, the wheel on it to zoom. Ctrl+Z: undo.
- Colors: a few names, then the shades of that name. The colors come from `tints.lua` (see below). A piece without a known color has a number: no color is ever made up.
- Only the last choice is sent to the game, 150 ms after the last move. While a model or clothes are loading, the screen says so and still answers.
- The first creation happens alone, in an instance of its own: nobody walks in front of the camera, nobody is heard. The player joins the others when the screen closes, whatever the reason. `Config.Alone = false` in `config.lua` turns it off. It uses the instances anyone can use in a script: on a server without them (`6m_instances 0`), everyone stays together.
- `/perso` and `/testperso`: Quit or ESC closes at once, at any moment, and the character of before comes back. The first creation cannot be left.
- No head and no eyes to choose for a model: "Face" is not shown for it.
- A player whose name is known but who has no look yet: one sentence says why the screen opens.
- A piece the game refuses changes nothing on the character. It stays in the list, crossed out, and is not asked again until the game is closed.
- At night, a soft light in front of the character. It goes out with the screen.
- What is on the screen is what is kept. If the bottom or the top disappeared by itself, only that piece comes back when they save (another one if it cannot), and they are told; the rest of their choice never changes. The console of the server writes the clothes it keeps and the ones it gives back at each arrival.
- A piece can take the place of others (pants over shorts): the screen says what left, and Ctrl+Z brings them back. An older ZexM undoes such a piece: what it replaces is then taken off first, behind a dark screen (`Config.TakeOffFirst`). With a ZexM that has `ZexM.GetPlayerOutfitResult`, the game does it and this table is not read. A choice never takes off a piece that has nothing to do with it: that one is put back, or the choice is refused. Nobody is saved without their top or their bottom unless they took it off themselves: the last complete outfit comes back. Someone saved that way before gets the bottom of their model when they arrive.
- The clothes are read again after each choice, and nothing is saved before that.
- A piece that fails never leaves a broken character: what was worn before comes back.
- `proven.txt`: a copy of `logs/pieces-prouvees.txt`, the pieces that ZexM really tried on each model. For these models,
  only these pieces are shown. A model that was never tried, or not to the end, keeps the whole list.
- The weapon is put away and the interface of the game is hidden while the screen is open. Both come back.
- Heads: the ones ZexM says it can put on now (`ZexM.GetPlayerHeads`), for a man or for a woman as in `heads.lua`. With an older ZexM: those of `fits.lua`. `Config.HiddenPieces` counts in both cases.
- The head, the eyes, the teeth and the lashes are not in the screen (`Config.FaceParts = false`): the eyes of one head do not fit another. The face comes with the whole person, and a character saved with the wrong ones gets back those of its model. To turn them on: write in `face_parts.lua` what goes with each head, then `true`.
- `Config.SwimwearTab = true`: swimwear has its own tab, once this person has some. Off as delivered. The game keeps the swimsuits of women in a place of their own; swim shorts are among the other shorts: their codes go in `Swimwear`, in `more_fits.lua`, and they show in both tabs.
- `more_fits.lua`: 323 clothes and accessories found in the game after `fits.lua`, 18 of their places new: swim bottoms, leggings, jumpsuits, glasses, earrings… `Config.MorePieces = true` adds them. Off as delivered: nobody has looked at each of them worn yet. A character that wears one keeps it when you turn it off again.
- `Config.HiddenWith`: pieces hidden on one model or on one head, and clothes that are never worn together.
- A piece that looks wrong: try it, read its code in the F8 console, copy the list `HiddenPieces` from `defaults.lua` into `config.lua` and add it there.

Texts: `zexframework` has them, in 24 languages: `Config.Language` and `Config.Texts` there. The screen speaks the language of the server, `Config.Language`, whatever the launcher of a player says. A name can be written in the letters of each of these languages. Colors and corners: the first lines of `page/page.css`. How close and how high the camera is: `Config.Cameras`. Which view each part uses, and the end of the red line: `page/camera.js`.

## Clothing store and hairdresser

The same screen, with only the clothes and accessories, or only the hair, beard and eyebrows. Nothing is kept until the player saves; ESC leaves and gives back what they wore. The model, the body and the rest cannot change there: the server checks it. This resource has no shop on the map and no price: your script opens the screen.

```lua
-- Server. 'clothes' or 'hair'. false: the player has no character yet, or the screen is already open.
local opened = exports.zex_character:OpenShop(source, 'clothes')
AddEventHandler('zex_character:shop', function(source, kind) end)   -- they saved: take the money here
```

`/testperso clothes` and `/testperso hair` open them to try, anywhere.

## Trying the pieces

`/testpieces` makes ZexM put on, one by one, every piece the screen can show for your model. It says first how long it takes (about 40 minutes for 5,800 pieces), the progress stays on the screen, and your clothes come back at the end. Stopped or cut, the next `/testpieces` goes on from there. Do it once for each model.

The result is in `logs/pieces-prouvees.txt` of the launcher. On your PC, the screen uses it at once. For all the players, copy it here under the name `proven.txt`. A file without the line `V 2` comes from an old survey, with wrong results: it is not used, the lists stay whole and the console of the server says so. Same for a version this script does not know.

## The photos of the pieces

First a try, with 20 haircuts spread over the whole list. Then everything, with the same command and the word `all`.

1. On your PC, in `logs/client.cfg` of the launcher, add `set 6m_photos 1`, then start the game again. Only you can do that: no server can.
2. Stand with your back to a plain medium grey wall (not black, white or beige: a piece of that color would be lost in it). For the same light on every photo, always the same place, facing the same way. Type the command, then type it again: it starts.
3. During the photos: the game interface is hidden, it is noon for you only, and the weather that changes by itself (`6m_meteo_cycle`) waits, for everybody. A server with no weather chosen keeps the one of the game, which can change.
4. At the end your character comes back as it was. After the try, a sheet shows the 20 photos with their numbers. Two neighbours with the same cut: put a higher `Delay` in `Config.Photos` and start over. The head must be in the middle and fill 70 % of the height: the line `C tete` of `photo_plan.txt`.

| Command | What it does |
|---|---|
| `/photopieces` | the try: goes on where it stopped, then shows the sheet |
| `/photopieces redo` | throws the try away and starts over |
| `/photopieces sample` | a few pieces of each kind (`photo_plan_sample.txt`), to check the cameras |
| `/photopieces all` | every piece of `photo_plan.txt` that has no photo yet, then the persons |
| `/photopieces all shoes`, `/photopieces all 2` | only one place (a name of `places.lua`), or another pass: 2 is the pieces of everybody on the woman, 3 the other styles |
| `/photopieces retry` | the pieces left without a photo after 3 tries |
| `/photopieces export` | writes every photo in the folder `photos` of this resource. Also from the console of the server |

Backspace stops. Stopped, or the game closed, the same command goes on at the first piece without a photo.

`photo_plan.txt` says what to take and how: the camera, the model, what to take off, for each kind of piece. It is written by a tool, never by hand; `photo_plan.lua` reads it and explains its lines. A line with a mistake is not used, and the console says so. `all` always uses the same two models, with the same basic clothes: nobody is ever photographed without them.

The piece worn is read in the game just before and just after each photo. If it is not the right one, the photo is thrown away and done again at the end, 3 times at most. With a ZexM that has `StartPieceSeries`, two more protections: nothing worn for the photos goes to the other players, and your clothes come back even if the game stops everything; and a photo that looks the same as the one before it is taken again after a longer wait, then at the end. The console writes how different they are (`from the one before`) and how much the breathing changes: if `THE SAME IMAGE` comes often, put a higher `Delay`. The model still goes to the others: take the photos alone on the server. No character of yours can be saved meanwhile.

`Config.Photos.EmptyBody = true`: the pieces marked `seul` in the plan are photographed without the body. If the game keeps the body, the console says it and the photos go on with it, dressed. If the game refuses 20 pieces in a row, it stops. The server only takes photos from a player whose rank is in `Config.Photos`, one at a time, and only for the piece it asked. Its console writes the time of each one, then how long and how big the whole plan would be.

The folder `photos` is not in this repository. A piece without a photo shows its drawing and its number. No code to change when the photos arrive: put the folder (with its `list.txt`), then restart the resource. A player gets the photo of a piece only when it is on their screen, one at a time, never all of them when they join.

A photo can be see-through, with the piece alone: it lies on the background of a card. Square, 320 pixels, WebP, 50 MB at most for the resource.

`removed.lua` is the list of the pieces that are not shown, or of only one of their styles. Take a line off and it comes back. A character that already wears one keeps it.

The table `zex_character_photos` only has the ones taken on this server, and `all` skips those of the folder.

## The colors

`tints.lua` is data only, read from the game by a tool: the color of each piece, and the few names the game has. Today: hair, beard, eyebrows, eyelashes and body hair. The skin, the nails, the eyes and the makeup show numbers. When their colors are known, a new `tints.lua` is enough: the code does not change.

```lua
Tints = { ['83BC550A'] = '0000AAAA=2B1B10 0000BBBB=2B1B10+AABBCC' }   -- [place] = 'piece=color', or two colors for lighter ends
PieceNames = { ['B7F3ECA1'] = { ['0000CCCC'] = "Matte black" } }       -- [place] = { [piece] = name }
```

## For your scripts

```lua
-- Server
local identity, look = exports.zex_character:GetCharacter(source)   -- nil: not made yet
AddEventHandler('zex_character:created', function(source, identity) end)   -- their first character is kept

-- Client: the player has just finished and takes control back
AddEventHandler('zex_character:onFinish', function() end)
```

Clothes taken off and put back, one by one (`undress.lua`). What comes off is kept with the character, also after a reconnection and through `/perso`. Everybody sees the change, also a player who joins later. Without pants a character wears shorts, and a woman without a top wears a bra: one line for each in `config.lua`, `UnderMen` and `UnderWomen`. `Undress = false`: players cannot do it from the inventory any more, these functions still work.

```lua
-- Server. In a thread: they wait until it is done.
local ok, why = exports.zex_character:TakeOffClothes(source, 'mask')
local ok, why = exports.zex_character:PutOnClothes(source, 'mask')
local clothes = exports.zex_character:GetClothes(source)   -- { top = 'on', mask = 'off', hat = 'none', … }; nil: they left
-- Client: the same, without the player
local ok, why = exports.zex_character:CanChangeClothes()   -- can the player do it by hand now? why: 'off', 'wait' or 'not_now'
local ok, why = exports.zex_character:TakeOffClothes('all')
local ok, why = exports.zex_character:TakeOffClothes('hat', true)   -- true: the player asks for it, never cuffed, dead or at the wheel
```

The slots: `top`, `pants` (shorts and skirts too), `hat`, `necklace`, `shoes`, `socks`, `glasses`, `mask`, `gloves`, `backpack`, `watch`, `ring` (all the jewelry), and `all`. `why`: `wait` (another change is on its way, or a screen is open), `nothing` (it is so already), `does_not_fit` (the game refused, nothing changed), `no_under` (no shorts written for this body), `not_now` (cuffed, dead or at the wheel, only with `true`), `unknown`. A dress is a `top`, and comes off whole. The bulletproof vest is an item: see `zex_inventory`. A uniform put on by another resource can be taken off too, but it is never kept with the character. Someone who becomes another person on the character screen leaves what was aside: those clothes were made for the other body.

Where it is kept: with `zexframework`, in the table `zex_characters`; alone, in the table `zex_character`. Never in both.

## Another resource instead

Nothing else needs this one: without it, players arrive with the default person and no name.

- With `zexframework`: the name of yours in `Config.Resources.Character`, and the four steps of "Another creation of the character" in its README.
- With another framework: "Another framework" above.

## The screen, in short

- **Take off** removes everything of the part shown, or only the kind picked. The last bottom leaves the plain shorts of `Config.UnderMen` or `Config.UnderWomen`, and a woman keeps the bra: nobody is naked. If the model cannot wear them, the last bottom stays.
- **Under the mouse**, a piece is shown on the character with its name, and what was worn comes back when the mouse leaves. Only a click chooses it. `Config.TryOnHover = false` turns it off. A piece that would undress them, or take off something else, is not shown that way.
- **The hat, the glasses and the mask** go away for the face, the hair, the beard, the skin and the makeup, and come back after. They are always saved with the character.
- **The look**: `style/matiere.css` of zexframework, shared with `zex_inventory`. `page/matiere.css` is the same file, only used without zexframework.

## Report a problem

Open an issue with the version of ZexM, what you did and what the console says. Issues are public: never paste your `server.cfg`, a password, an IP address or the license of a player.

## License

Public and modifiable: you may use this resource and change it for your own servers. You may not redistribute or sell it, even modified. The files that your server sends to the players who join it do not count as redistribution. The whole text: [LICENSE](LICENSE). The fonts have their own license, next to them.

The framework, `zexframework` and `zex_sql`, is under another license, MIT: [github.com/getsixm/zex](https://github.com/getsixm/zex).

ZexM is not affiliated with Rockstar Games or Take-Two Interactive.
