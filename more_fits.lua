-- More clothes, found in the game after fits.lua was written. Not used unless Config.MorePieces = true: nobody has looked at
-- each of them worn yet. Written by a tool from the game.

-- Places the screen did not have. The same shape as places.lua.
PlacesMore = {
  { 'swim_bottoms', '768BC00A', 'clothes', 'bottom' },
  { 'leggings', '4E347DC1', 'clothes', 'bottom' },
  { 'sports_top', '34596CE1', 'clothes' },
  { 'corset', '96B79275', 'clothes' },
  { 'jumpsuit', 'AC82AD6B', 'clothes', 'bottom' },
  { 'gilet', 'AC641C9A', 'clothes' },
  { 'towel', '93D8D754', 'clothes', 'bottom' },
  { 'wraps', 'BF718B3A', 'accessories' },
  { 'eyeglasses', 'AA762282', 'accessories' },
  { 'bracelet_left', '192E2C0B', 'accessories' },
  { 'grillz', 'B1B19590', 'accessories' },
  { 'earlobes', 'CC2298F7', 'accessories' },
  { 'ear_top_left', '3F69BB8E', 'accessories' },
  { 'ear_top_right', '93D0787E', 'accessories' },
  { 'nose_ring', 'DF1E409B', 'accessories' },
  { 'lip_ring', '0F327CC6', 'accessories' },
  { 'brow_left', 'C003799B', 'accessories' },
  { 'brow_right', '5C2426FA', 'accessories' },
}

-- The same shape as fits.lua: place, then body ('m': men, 'f': women, '*': everyone), then the codes of the pieces.
MoreFits = {
  ['768BC00A'] = {   -- swim_bottoms
    ['f'] = '03A335C5 07110953 0F85C468 178E531F 1DB460C5 2324EEF2 2B21528B 2F146A8D 33C695C7 341810E0 395AEDE6 3CC685F5 41197E7B 4651B553 478F0B66 50724F1E 5DDA37FC 5EA4EB83 65EFD847 69318308 6C1C0671 741290D4 77EEEC25 7A49A2CC 8770378F 97885FB5 989459D7 A0BB721B A4E57279 AD9D1171 B31B16DE B6BA92D3 D4FFD87F D888D9BB E23A40BE E24DD101 E7097C92 E78D82F5 F0EC9058 F85B6D00',
    ['m'] = '64D617B9 71A6B15A 8211522F',
  },
  ['4E347DC1'] = {   -- leggings
    ['f'] = '00897030 063F7DD9 15484226 1D1AAA6B 1D80AA1E 2847A5FB 288D9FCD 29C7452C 2BA464B3 2C1BC754 38F46105 57B09E81 598E0887 5D61BA5B 5E278D09 64943848 6845B408 733D559A 75F8C15C 7D8094C9 9EB28155 A4189DCF AF27CFAB B0E525BA BF81E2E5 E81453D2 F2D0D4BF F2E9D4ED',
    ['m'] = '44DBE88B 569D8C0E 79CDD26E 8C207713 AFA93E24',
  },
  ['34596CE1'] = {   -- sports_top
    ['f'] = '03473C39 0A3F0994 0FC8E536 1BF9AD09 25BAC08B 32682A74 37B06476 3A388C3B 52BAD828 54BF5F2C 821F49E1 93DDED5E BDA42A9F F59AA08C F8EAE5FA',
    ['m'] = '2A8B7F69 7641DBFB AE080664 E244EEE5 F4001253',
  },
  ['96B79275'] = {   -- corset
    ['f'] = '0AA403FF 1F6A8211 23E8368B 2585B8F8 45A54E86 50F41842 54B89827 5A0A2204 6332BCBF 68149364 6D81D15D 71004FF0 75FF14EA 78331986 7B0E2420 7E95EB1B 7FB375C0 88A1D47E 9A5477E3 9C7AFC34 A33189A1 A757C504',
  },
  ['AC82AD6B'] = {   -- jumpsuit
    ['f'] = '13774E5E 34EC2FF7 3C1B1F99 4226CA6C 5046E6AC 5EB877B8 60740E83 6AB9230D 7B81BD21 7DDFA321 88485706 89CA59B2 8D5DE856 8FA946B4 A6779A8D B86A3E72 DB670846 DB6FFE03 EC27A5EC EC90AA99 FB963D4C FF3BCC08',
    ['m'] = '6452D4D5 FE635241',
  },
  ['AC641C9A'] = {   -- gilet
    ['m'] = '20603C91 43420234 590D2DCA',
  },
  ['93D8D754'] = {   -- towel
    ['f'] = 'AFFEB862',
    ['m'] = '4A19048D',
  },
  ['BF718B3A'] = {   -- wraps
    ['f'] = '07F6B766 0F9EAF68 196F5A4F 21D9D3DE 222545BD 222EEBD6 39189A55 41803DEF 44F79A15 483A60F4 4A623CE8 4CF4BBD6 5DF78C6E 652172D2 73A8B7D0 816C5357 9165F34A 9F1F0B6C 9F80B78E A71F1EB8 A726766F B129AF81 B4A5B9C5 BD66C7FB C5F31C12 CA65E545 CB02BF1C CE6CEA07 D27FD67A E1DF5AC9 E40E1545 E8B29E92 E971E30F EDF08352 F66839F9 F6B914EB F7F13D0F FBB7879A FFAC26C9',
    ['m'] = '0EFB4F91 1113520B 1839620D 1BCDE244 1C06834B 33E43138 3D3E0B99 4615BC13 58CCE181 6412F9C3 6EBE21F1 74AA0F2D 75549C46 7F47B02C 82E3ABA0 89A13917 8BBBBC6C 8CDECB5A A1306755 A7407459 AAC3D157 AF70107C B751136E B7F214DC B9371D14 BAE12188 BD62256E C7363498 D51BD063 DB1EDB09 E05B6C78 E29AEB61 E5ED7680 E8317C28 E8FFF6CB EA6079B8 EE948D0E EFA389F0 F368DD9A FF542E8D',
  },
  ['AA762282'] = {   -- eyeglasses
    ['f'] = '0BA6B013 26F77CEF 28E6EA97 2A4DED61 342B975B 434E35A0 450C22DD 5090D025 634B5F5B 7139FB38 A14F9A1F A695E5F7 B13139E2 C2F2DD65 FF7B17BC',
    ['m'] = '349C8D36 362FD96E 3E2AB6EF 459978A5 4665B0C8 47F27CF3 5028444D 52D292B3 5D0F9298 63EA6BD1 7346BF06 81B55BE3 CEE6F64D',
  },
  ['192E2C0B'] = {   -- bracelet_left
    ['f'] = '141147A2 156574EC 4275E4AF 481CCCC9 543C083B 69F233A7 6E374980 7BAFD722 8018ED43 887BDC26 8B6B7699 9D359A2D C80F00CB',
    ['m'] = '0AAD7FFB 24B8A213 36F94694 5054794A D6EE987E DE36A70E',
  },
  ['B1B19590'] = {   -- grillz
    ['f'] = '14A3ED98 2D949F89 492B56B6 E267091F F33AAAC6',
    ['m'] = '052BB0D0 27DAF62E 3FC7A60F AD01C06A B29F0BB8',
  },
  ['CC2298F7'] = {   -- earlobes
    ['f'] = '0DCFC490 493604D5 5A71FA8B 5FFFB2A2 8FD3FCC7 C9723BD6 D83C8DE7',
    ['m'] = '0DFB4885 1106EF81 1C69E1D1 C6AAC15F',
  },
  ['3F69BB8E'] = {   -- ear_top_left
    ['f'] = '3F900803 51B40FB6 695465D5 CB615D5F EB6789E5',
  },
  ['93D0787E'] = {   -- ear_top_right
    ['f'] = '2FED94F6 8875E24C D9A99157 F10F3F43',
    ['m'] = '86C2D59B C0572A5D',
  },
  ['DF1E409B'] = {   -- nose_ring
    ['f'] = '0E31CC9F 514D4B1A B31EF9E1 D3AEFC5E F7EB8CB6',
    ['m'] = '01C26B79 2BED3F5A 76B9075C',
  },
  ['0F327CC6'] = {   -- lip_ring
    ['f'] = '1A6C4856 81A63180 C92FF404',
  },
  ['C003799B'] = {   -- brow_left
    ['f'] = 'F710E223',
    ['m'] = '1A212810 1F6E891F',
  },
  ['5C2426FA'] = {   -- brow_right
    ['f'] = '906A3109',
    ['m'] = '1CFB2342 DBF362AB',
  },

  -- Places that fits.lua has already.
  ['1FA32872'] = {   -- swimsuit
    ['f'] = '6ACD0B77',
  },
}

-- Swimwear that the game keeps with other clothes, like the swim shorts of men. With Config.SwimwearTab, the screen shows it under "Swimwear" too.
-- The swimsuits and the swim bottoms are always there: nothing to write for them.
Swimwear = {
  ['917311A8'] = {   -- shorts
    ['f'] = '4837AD5B 78AB5E5C 7A7F5A24 94271553 A6E53ACF A7013327 C3EB6CFB',
    ['m'] = '0211D64C 02202800 03205CDB 03E5A476 0560FD49 0D3CB18A 0D7BED20 114EF938 166DC986 26C92478 29957416 2BE6AFC3 2F92B95F 3922492A 4539EA1F 591711D9 59CC8DD2 5DDED85F 6068DD7B 635F2675 6A0EF0C7 6EC63D37 6F407B22 70A8F865 70BBC12E 7D5954EB 84CDE3A0 87DDEF72 8B4E776F 913E416B 9240483E 96178BE5 981906CE A36BE5C6 A5EAA271 AF0A01D1 B3D7869D BC66CFB1 BF94D965 C04B24AA C46F2C9B C609AB01 CA966C14 CD46F4C9 D5593EFA D787D2C8 DEEE9478 EBA27835 ECB63007 EDC5FF44 F3922468 F46E8C9D FA7795E7 FF131537',
  },
  ['A997270C'] = {   -- bra
    ['f'] = '01338471 032EE7FD 070CE5D7 14F32207 182546FC 209E9595 25B04D6A 28CD25E2 2C653A69 2DB3D228 2F87AADA 31D5A7E2 3385E915 36F8C249 3F9BF11C 4DCEEFF5 4E62E0FC 4FD5CABD 508537BB 65540EDE 76D331DC 77D5865B 84054C40 9319EA69 94E68180 A60BCE23 A9ABEA0B AE6120F7 AE9353E9 B5623F1A C8E155F7 D3233CF5 D8D033AB E3C03E42 E461DF72 E5732C86 E784A35E E81D4700 F0B04300 F2A9DC15 F766468A F91368EC',
  },
}

-- What the new places cover. Read even when MorePieces is false: a character that wears one of them is not undressed.
-- Only the pieces written above count: the game keeps underwear in the same place.
CoversOnly = {}
for part, names in pairs({
  top = 'sports_top corset jumpsuit gilet',
  bottom = 'swim_bottoms leggings jumpsuit towel',
  head = 'wraps eyeglasses grillz earlobes ear_top_left ear_top_right nose_ring lip_ring brow_left brow_right',
  hands = 'bracelet_left',
}) do
  for name in names:gmatch('%S+') do
    for _, p in ipairs(PlacesMore) do
      if p[1] == name then
        local codes = ''
        for _, list in pairs(MoreFits[p[2]]) do codes = codes .. ' ' .. list end
        CoversOnly[p[2]] = codes
        Covers[p[2]] = Covers[p[2]] or {}
        Covers[p[2]][part] = true
      end
    end
  end
end

-- What is worn at a place covers this part of the body: 'top', 'bottom', …
function IsCovering(at, on, part)
  return Covers[at] ~= nil and Covers[at][part] == true and (not CoversOnly[at] or CoversOnly[at]:find(on.object, 1, true) ~= nil)
end

if Config.MorePieces == true then
  for _, p in ipairs(PlacesMore) do Places[#Places + 1] = p end
  for place, bodies in pairs(MoreFits) do
    Fits[place] = Fits[place] or {}
    for body, codes in pairs(bodies) do Fits[place][body] = ((Fits[place][body] or '') .. ' ' .. codes):match('^%s*(.-)%s*$') end
  end
end
