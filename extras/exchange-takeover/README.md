# Takeover and the exchange amount on the HUD (optional)

For people who use [Leonida Exchange](https://github.com/Geovannisz/leonida-exchange) 1.1.1 by
Geovannisz (MIT) and want Larp Bot's `./takeover` command to work with it. The exchange's own
files are **not** here: get them from its author. This folder holds
a patch for your own copy.

*Single-player, game build 1.0.2.1, VISE 0.6.2. Please do not ask the exchange's author for
help with it.*

## What you get

- **`./takeover`**: the bot places and closes exchange orders by itself. In-game money can be
  lost as well as made.
- **BuckMe stays under its story limit** ($15,000, $100,000, $500,000 or $2,000,000, by chapter).
  What does not fit stays in the exchange and moves over when there is room. The bot moves money
  into or out of BuckMe at most once a minute, and never while the phone is out.
- **A third row under BuckMe and cash** with the bot in a ring and what the exchange holds for
  you (cash and open orders). A tap of D-pad down shows it with the game's own two, a second tap
  hides it.
- **A limit of $50 million in the exchange.** The ring fills towards it. When it is reached the
  bot cashes out its orders and rests until you have spent some. Nothing is taken away. The
  number is `MOST` in `lib/lx_autopilot.luau`.

## Steps

1. Close the game. Back up your save and VISE's `scripts` folder.
2. Unzip Larp Bot into VISE's `scripts` folder.
3. Get Leonida Exchange 1.1.1 from its author and unpack it. Copy `exchange-takeover.patch` into
   its `scripts` folder, open a terminal there and run
   `git apply --ignore-whitespace exchange-takeover.patch`. No message means it worked. If the
   folder is inside a git repository, move it out first, or git skips the files without a word.
4. Copy what is in that `scripts` folder into VISE's `scripts` folder.
5. Start the game and open `./takeover` in Larp Bot.

## Files

| File | What it is |
|---|---|
| `exchange-takeover.patch` | The changes, against release 1.1.1: `leonida_exchange.luau`, `lib/lx_market.luau`, `lib/lx_save.luau`, `lib/lx_view.luau`. |
| `lib/lx_autopilot.luau` *(main folder)* | The bot's trading. |
| `exchange_hud.luau`, `exchange_hud/ring.png` *(main folder)* | The row on the HUD. It shows nothing without the changed exchange. |

The changed copy is made to run as scripts only, on VISE 0.6.2. It has not been tried together
with the exchange's own plugin and runtime.
To stay inside VISE's step limit it does not keep the price charts in the save, so older parts
of a chart are redrawn as estimates.

## Before you go back to the exchange as released

Turn `./takeover` off, and spend down what the exchange holds. The released exchange does not
expect more than about $10 million there and may not read an account that holds more, and it pays
what is there into BuckMe without looking at the story limit.

## How far it has been tried

- 132 simulated runs passed: buying by hand, failed and late transfers, saves refused, the phone
  out, dying, an account at its BuckMe limit and at the $50 million limit.
- In the game: about 6 minutes on a copy of a save with BuckMe near $2,000,000. It stopped at
  exactly $2,000,000, the rest stayed in the exchange, and a $300,000 spend went through.
- The stop at $50 million has only been seen in the simulation.
- The row was checked at 2560 x 1440. It scales with other 16:9 sizes; other shapes are untried.
- It follows the D-pad only. When the game shows your money by itself, as after a purchase, the
  row does not come up with it.

## Licence

Larp Bot's files are MIT, like the rest of this repository. The patch quotes lines of Leonida
Exchange, Copyright (c) 2026 Geovannisz, used under the MIT License that comes with it.
