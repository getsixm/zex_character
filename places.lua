-- Where a piece goes on the character. A place is only shown when there is something to choose for the body
-- of the player. The names are in the locales of zexframework,
-- the cameras and the order on the screen in page/camera.js and page/page.js.
-- { name, place in the game, category, what cannot be taken off }
--   'bottom': can be taken off only if another 'bottom' is worn. 'always': can only be replaced.
--   color: its pieces are colors; tints.lua has the ones that are known. with: the piece it colors, shown under it.
Places = {
  { 'head', '378AD10C', 'face', 'always' },
  { 'eyes', 'EA24B45E', 'face', 'always', color = true },
  { 'teeth', '96EDAE5C', 'face', 'always' },

  { 'hair', '864B03AE', 'hair' },
  { 'hair_color', '83BC550A', 'hair', 'always', with = 'hair', color = true },
  { 'hair_back', '5438003C', 'hair' },
  { 'wig', '50FA3613', 'hair' },
  { 'brows', '7C50AD43', 'hair' },
  { 'brows_color', 'BC5D1108', 'hair', 'always', with = 'brows', color = true },

  { 'beard', '44D2709F', 'hair' },
  { 'beard_color', '435C1AA9', 'hair', 'always', with = 'beard', color = true },
  { 'mustache', '1A19EE85', 'hair' },
  { 'mustache_color', '9B1A6338', 'hair', 'always', with = 'mustache', color = true },
  { 'goatee', '5A0F0F72', 'hair' },
  { 'goatee_color', 'BD42380E', 'hair', 'always', with = 'goatee', color = true },
  { 'stubble', '129C4311', 'hair' },
  { 'stubble_color', '01FE84EE', 'hair', 'always', with = 'stubble', color = true },

  { 'chest_hair', '775184B7', 'hair' },
  { 'chest_hair_color', 'C551E613', 'hair', 'always', with = 'chest_hair', color = true },
  { 'body_hair', 'A228CC57', 'hair' },
  { 'body_hair_color', '1A6F9D53', 'hair', 'always', with = 'body_hair', color = true },
  { 'armpit_hair', '13CF4B00', 'hair' },
  { 'armpit_hair_color', '6F3150CE', 'hair', 'always', with = 'armpit_hair', color = true },
  { 'leg_hair', '904BB7CE', 'hair' },
  { 'leg_hair_color', '926F8865', 'hair', 'always', with = 'leg_hair', color = true },

  { 'skin', '2B7F9BC8', 'skin', 'always', color = true },
  { 'fingernails', 'B7F3ECA1', 'skin', color = true },
  { 'toenails', 'C9469A2B', 'skin', color = true },

  { 'eyeshadow', '8CBFFD53', 'makeup', color = true },
  { 'eyeliner', '424F80A0', 'makeup', color = true },
  { 'mascara', '637BC818', 'makeup', color = true },
  { 'lashes', '83A664E7', 'makeup' },
  { 'lashes_color', 'BB5A1E47', 'makeup', 'always', with = 'lashes', color = true },

  { 'lipstick', '9F7CE58F', 'makeup', color = true },
  { 'blush', '83973CBA', 'makeup', color = true },

  { 'tshirt', 'B7174333', 'clothes' },
  { 'tanktop', '3F50F104', 'clothes' },
  { 'shirt', '1B3E549C', 'clothes' },
  { 'sweater', '690FFEE0', 'clothes' },
  { 'hoodie', '70D4BE6A', 'clothes' },
  { 'vest', '485EE834', 'clothes' },
  { 'jacket', 'B82D0DBA', 'clothes' },
  { 'bra', 'A997270C', 'clothes' },

  { 'pants', '1D4C528A', 'clothes', 'bottom' },
  { 'shorts', '917311A8', 'clothes', 'bottom' },
  { 'skirt', 'A0E3AB7F', 'clothes', 'bottom' },

  { 'dress', 'E067789F', 'clothes', 'bottom' },
  { 'swimsuit', '1FA32872', 'clothes' },
  { 'costume', '596DBAB8', 'clothes', 'bottom' },
  { 'bodysuit', '908852AF', 'clothes' },
  { 'lingerie', 'B26E035D', 'clothes' },

  { 'socks', '7B420F92', 'clothes' },
  { 'shoes', 'D7C6BADD', 'clothes' },
  { 'boots', '777EC6EF', 'clothes' },

  { 'glasses', 'D49A5421', 'accessories' },
  { 'goggles', '7A4CDFC3', 'accessories' },
  { 'hat', '9925C067', 'accessories' },
  { 'helmet', '119F1244', 'accessories' },
  { 'mask', '7505EF42', 'accessories' },
  { 'bandana', 'B8F8D0AE', 'accessories' },
  { 'headphones', 'BCC9A791', 'accessories' },
  { 'piercing', '1B2AE76C', 'accessories' },

  { 'necklace', '284F1925', 'accessories' },
  { 'scarf', '5FC29285', 'accessories' },

  { 'watch', '7FE84E9E', 'accessories' },
  { 'bracelet', 'E42FA6F7', 'accessories' },
  { 'ring', '7939AA29', 'accessories' },
  { 'gloves', 'EABE0032', 'accessories' },

  { 'backpack', 'A0D27180', 'accessories' },

  { 'anklet', 'C612EE21', 'accessories' },
}

-- What a piece covers. A choice only takes off what covers the same part: anything else the game takes off is put back.
Covers = {}
for part, names in pairs({
  top = 'tshirt tanktop shirt sweater hoodie vest jacket bra dress swimsuit costume bodysuit lingerie',
  bottom = 'pants shorts skirt dress swimsuit costume bodysuit lingerie',
  feet = 'socks shoes boots anklet',
  head = 'hair hair_back wig glasses goggles hat helmet mask bandana headphones piercing',
  neck = 'necklace scarf',
  hands = 'watch bracelet ring gloves',
  back = 'backpack',
}) do
  for name in names:gmatch('%S+') do
    for _, p in ipairs(Places) do
      if p[1] == name then
        Covers[p[2]] = Covers[p[2]] or {}
        Covers[p[2]][part] = true
      end
    end
  end
end

-- The tattoos, all in the category "tattoos": one tab for each part of the body.
-- { tab, { part, left, right, middle, whole }, … }
for _, t in ipairs({
  { 'tattoo_head',
    { 'scalp', full = 'EB4099EE' }, { 'forehead', right = 'F969C61B' }, { 'brow', left = 'EC45046E', right = 'A34E73FA' }, { 'temple', right = '7BB43CD5' },
    { 'neck', left = '44EB5200', right = '399FB475', middle = '12926679', full = 'F1BA7686' },
    { 'collar', left = '5969339C', right = '0FE62D1B', middle = '3E31B83C', full = '42266C96' } },
  { 'tattoo_chest',
    { 'chest', left = '16AF092E', right = '68A2BD50', middle = '28286D14', full = '69DABB8B' }, { 'ribs', left = 'A87A2E0F', right = '302A6AD5' } },
  { 'tattoo_belly',
    { 'belly', left = '1F1E163B', right = 'FDE1C3B3', middle = '5CFB929B', full = '399A9C28' },
    { 'torso', left = 'C7950F0F', right = 'D5CF893B', middle = 'D37F7931', full = 'E9E4A2EB' }, { 'hip', left = '1F5890A9', right = '17CAFAC2' } },
  { 'tattoo_back',
    { 'back', left = '8EC4F0AA', right = 'E85F0996', middle = '0D9B4BC4', full = '0D1F1B4D' },
    { 'back_top', left = '2EFC9CDC', right = '7054A1BB', middle = '980C20E1', full = '13090C0C' },
    { 'back_middle', left = '78925E45', right = 'DB2820CB', full = '2B32474F' },
    { 'back_bottom', middle = '25C3FBE2', full = '0C401BC2' }, { 'buttock', right = '9F28E232' } },
  { 'tattoo_arms',
    { 'sleeve', left = '2E3FF261', right = '089B9D09' }, { 'upper_arm', left = '9AB1C4DE', right = 'F3A56B84' },
    { 'elbow', left = 'ABB2213B', right = 'FD51EE81' }, { 'forearm', left = '69057228', right = '7FEA21F5' } },
  { 'tattoo_hands',
    { 'wrist', left = '97D58B97', right = 'B3024C9F' }, { 'hand', left = '1509EAFF', right = 'B28D1F1A' } },
  { 'tattoo_legs',
    { 'whole_leg', left = '75EB5122', right = '012A53DE' }, { 'thigh', left = '66DFDB06', right = 'ED13B364' },
    { 'knee', left = 'D5B7625F', right = 'F4A6ACA1' }, { 'calf', left = '413DA039', right = '509345D4' } },
  { 'tattoo_feet', { 'foot', left = 'F13CC158', right = 'B9AA0034' } },
}) do
  for i = 2, #t do
    local part = t[i]
    for _, side in ipairs({ 'full', 'left', 'right', 'middle' }) do
      if part[side] then
        Places[#Places + 1] = { ('tattoo_%s_%s'):format(part[1], side), part[side], 'tattoos', of = t[1], part = part[1], side = side }
      end
    end
  end
end
