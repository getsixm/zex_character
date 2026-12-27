# What changed in zex_character

## 0.8.1, for ZexM 0.4.6

- Names now say ZexM. Old SixM names still work.

## 0.8.0, for ZexM 0.4.5

- When a player tries another character, the screen stays black until the clothes are on, 20 seconds at most.
- An outfit can have up to 128 pieces, instead of 64.

## 0.8.0, for ZexM 0.4.4

- If a character takes too long to load, the player still enters, with a temporary one. Theirs is kept, and asked for again.
- The texts now use the language of the server, `Config.Language`.
- A hat, glasses or a mask that falls can be picked up. Off at first: `set 6m_ramasser_habits 1` in `config.cfg`.
