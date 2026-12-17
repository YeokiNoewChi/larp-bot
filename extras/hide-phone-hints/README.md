# Hiding the phone's own button hints (optional)

While Larp Bot is open, the phone's own hints (REMINDERS / SELECT / EXIT, bottom right) can
stay on screen. The game offers scripts no call to hide them, so this is done on the runner's
side: a small text table in larp that a script can switch on and off.

With it in place only **BACK** shows while Larp Bot is open, and B returns to the phone's home
screen. Without it the mod works the same; the hints just stay.

This is for people who build larp themselves. No built program is provided here.

## Files

| File | What it is |
|---|---|
| `larp-text-table.patch` | A change to larp's source (two files under `crates/larp-hle/src/settings`). Made against larp commit `d6a7b427`. |
| `larp-text.ini` | The table: the game's text keys for "Reminders" and "Select", each set to an empty text. |

## Steps

1. In your larp source tree: `git apply larp-text-table.patch`
2. Build larp as usual (`cargo build --release -p larp`).
3. Put `larp-text.ini` beside `larp.exe`.
4. Start the game with the mod installed. Nothing else to set: the mod switches the table on
   when the Larp Bot tile is highlighted or the app is open, and off again when it closes, so
   the rest of the game keeps its own words.

## How it works

- larp already sees every UI text lookup of the game. The patch lets it answer from the table
  instead, but only while a script has switched the table on.
- The script switches it by asking the game whether a made-up text key exists
  (`HUD::DOES_TEXT_LABEL_EXIST`): `0x4C545801` on, `0x4C545800` off, `0x4C545802` read the file
  again. Any script can use the same keys and its own lines in `larp-text.ini`
  (`0xKEY = words`).
- The phone only asks for its hint words when it builds the hint bar, so the mod ties its tile
  to the phone's Weather page: opening the tile makes the phone rebuild the bar with the table
  already on.
- Starting larp with `LARP_TEXT_TRACE=1` logs each text key the game looks up with its words,
  which is how to find the keys for other texts.

## Licence

`larp-text-table.patch` changes larp, which is GPL-3.0-or-later, and is offered under the same
licence. `larp-text.ini` is plain settings; use it as you like.
