# Takeover and the exchange amount on the HUD (optional)

For people who use [Leonida Exchange](https://github.com/Geovannisz/leonida-exchange) by
Geovannisz (MIT) and want Larp Bot's `./takeover` command to work with it. The exchange's own
files are **not** here: get them from its author. This folder holds
patches for your own copy.

**Latest exchange version it works with: 1.3.3.** The older 1.1.1 has its own patch.

*Single-player, game build 1.0.2.1. Checked in the game on VISE 0.9.8 and 0.6.2; the exchange's author
makes 1.3.3 for VISE 0.9.7 and newer. Please do not ask the exchange's author for help with this patch.*

## What you get

- **`./takeover`**: the bot places and closes exchange orders by itself. In-game money can be
  lost as well as made.
- **BuckMe stays under its story limit** ($15,000, $100,000, $500,000 or $2,000,000, by chapter).
  What does not fit stays in the exchange and moves over when there is room. The bot moves money
  into or out of BuckMe at most once a minute, and never while the phone is out.
- **A third row under BuckMe and cash** with the bot you picked, a ring in its colour, and what the exchange holds for
  you (cash and open orders). A tap of D-pad down shows it with the game's own two, a second tap
  hides it.
- **A limit of $50 million in the exchange.** The ring fills towards it. When it is reached the
  bot cashes out its orders and rests until you have spent some. Nothing is taken away. The
  number is `MOST` in `lib/lx_autopilot.luau`.

## Known problem on VISE older than 0.9.7

VISE's own guide says that after a mod changes BuckMe the way VISE 0.6.2 allows, the game refuses
cash machines and purchases paid with BuckMe **until the save is loaded again**. If that happens:
save, then load that save.

On **VISE 0.9.7 and newer** the 1.3.3 patch *(from Larp Bot 1.8.2)* does not move money that way. It uses
the game's own bank transactions both ways, and asks the game for your BuckMe limit instead of
working it out. The patch for 1.1.1 still uses the old way.

## Steps

1. Close the game. Back up your save and VISE's `scripts` folder.
2. Unzip Larp Bot into VISE's `scripts` folder.
3. Get Leonida Exchange 1.3.3 from its author (the full Windows ZIP) and unpack it. Do **not** run its
   `Install.cmd`: only its `scripts` folder is used here.
4. Copy `exchange-takeover-1.3.3.patch` into that `scripts` folder, open a terminal there and run
   `git apply --ignore-whitespace exchange-takeover-1.3.3.patch`. No message means it worked. If the
   folder is inside a git repository, move it out first, or git skips the files without a word.
5. Copy what is in that `scripts` folder into VISE's `scripts` folder.
6. If the exchange was installed with its installer before, move `plugins\LeonidaExchange.asi` out of
   the `plugins` folder. Otherwise two exchanges run at once on the same account.
7. Start the game and open `./takeover` in Larp Bot.

For exchange 1.1.1 the steps are the same with `exchange-takeover-1.1.1.patch`.

### Coming from the patch in Larp Bot 1.8.1

The new patch only fits the exchange's own files, not ones that are patched already. Unpack the exchange
1.3.3 ZIP again and do steps 2 to 5. Your account stays as it is.

### Coming from 1.1.1

Your exchange account, orders and the bot's settings carry over by themselves. There is **no way
back** without your backup: 1.1.1 cannot read an account once 1.3.3 has saved it.

## Files

| File | What it is |
|---|---|
| `exchange-takeover-1.3.3.patch` | The changes, against release 1.3.3: `leonida_exchange.luau`, `lib/lx_game.luau`, `lib/lx_save.luau`, `lib/lx_view.luau`. |
| `exchange-takeover-1.1.1.patch` | The same for release 1.1.1, and `lib/lx_market.luau`. |
| `lib/lx_autopilot.luau` *(main folder)* | The bot's trading. One file for both versions. |
| `exchange_hud.luau`, `exchange_hud/bots.png`, `exchange_hud/numbers.png` *(main folder)* | The row on the HUD. It shows nothing without the changed exchange. |

The changed copy is made to run as scripts only, without the exchange's own plugin: `./takeover` and
the row can only talk to an exchange that runs beside Larp Bot. To stay inside VISE's step limit it
does not keep the price charts in the save, so older parts of a chart are redrawn as estimates. The
plugin's extras (sharper phone picture, chart history file, automatic save repair) are not there.

Dividends *(1.3.3)* are added to the money the exchange holds, and reach BuckMe with the rest of it.

## Before you go back to the exchange as released

Turn `./takeover` off, and spend down what the exchange holds. The released exchange pays what is
there into BuckMe without looking at the story limit. Release 1.1.1 also does not expect more than
about $10 million there and may not read an account that holds more.

## How far it has been tried

- 1.3.3: 348 simulated runs passed, 168 with the game's own bank and 180 the old way (132 for 1.1.1): buying by hand, failed and late transfers, saves
  refused, the phone out, dying, sleeping, dividends, an empty BuckMe, an account at its BuckMe limit
  and at the $50 million limit.
- 1.3.3 in the game, VISE 0.9.8 *(patch from 1.8.2)*: three runs of a few minutes on a copy of a save.
  BuckMe was filled through the game's own bank to exactly its $2,000,000 limit, which the script read
  from the game; a test payment out of it was accepted afterwards; every page of the app opened and a
  share was bought and sold. Buying in a shop and using a cash machine were not tried.
- 1.3.3 in the game, VISE 0.6.2 *(patch from 1.8.1)*: a few minutes on a copy of a save. An account from 1.1.1 was read,
  every page of the app opened, a share was bought and sold, and BuckMe stopped at exactly $2,000,000
  with the rest kept in the exchange. The exchange used up to 6.7 MB of the 8 MB VISE 0.6.2 gives a
  script; long sessions have not been tried.
- 1.1.1 in the game: about 6 minutes, with $300,000 taken out of BuckMe by a test script. A purchase in a
  shop and a cash machine were not tried after the bot had moved money (see "Known problem").
- The stop at $50 million has only been seen in the simulation.
- The row was checked at 2560 x 1440 with over 80 weapons and tools in hand, with and without wanted
  stars, on foot and in a car. It is not drawn for a moment while the game moves its own rows. It scales
  with other 16:9 sizes; other shapes are untried.
- After a chase the game keeps red stars up for a while and has no way for a script to ask about them. The
  row stays in its lower place for that time, so for a while there can be a gap between it and your cash.
- It follows the D-pad only. When the game shows your money by itself, as after a purchase, the
  row does not come up with it.

## Licence

Larp Bot's files are MIT, like the rest of this repository. The patch quotes lines of Leonida
Exchange, Copyright (c) 2026 Geovannisz, used under the MIT License that comes with it.
