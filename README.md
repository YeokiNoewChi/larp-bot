# Larp Bot

**A pretend hacker operating system for your in-game phone in GTA VI.** Single-player, game build
1.0.2.1, runs on [VISE](https://github.com/letilav0/VISE).

![The fourteen bots: classic, wizard, tree, brute, flyer, yeti, shadow, glitch, diver, chrome, volt, miner, alien and cat](media/bots14.png)

Larp Bot started as one trick: hacking the tracker off a car instead of driving to a spray shop. Now it
is a whole app, run by a little bot that wears down when you work it and grows stronger the more you
look after it.

**[Download the latest release](https://github.com/YeokiNoewChi/larp-bot/releases/latest)** ·
[Install](#install) · [Full guide](docs/guide.md) · [The bots](docs/bots.md) ·
[What has been tested](docs/status.md)

## What it can do

| | |
|---|---|
| **Hack cars** | Win a quick game and the tracker is off. Once your bot has grown, it unlocks the car and clones the key in one press. |
| **Black out the block** | Every street lamp, sign and lit fixture within 150 m goes dark for a minute and a half. |
| **Lose your stars** | The bot takes down the police radio masts and your wanted level goes with them. |
| **Watch shop cameras** | Break into a shop's own security cameras and look around live. |
| **Fly for you** | Hold a course, fly to your map marker or circle. In some planes you can leave the seat. |
| **Answer questions** | Ask for a good score, hidden things, a cash machine or food. It answers and sets the waypoint. |
| **Trade for you** | Optional, with Leonida Exchange: the bot trades, keeps BuckMe under its limit and shows what it holds next to your cash. |

Choose the **console look**, with a scrolling admin log, rival hackers and quick games, or **simple
mode**, with icon tiles and no games. There are fourteen bots and six languages.

| Console look | Simple mode |
|---|---|
| ![The console menu with the admin log under the commands](media/menu.jpg) | ![Simple mode: a menu of icon tiles](media/simple-menu.jpg) |

**It is all pretend.** The "processor", "memory" and lock-outs belong to the app. Your calls, camera, map
and other phone apps work as normal, whatever state the bot is in.

## Install

**You need** GTA VI build **1.0.2.1** in single-player, and [VISE](https://github.com/letilav0/VISE) with its
`scripts/lib` folder in place. The latest VISE that Larp Bot was checked with is **0.9.8**; 0.6.2 works too.

1. Close the game.
2. Download the zip from the [latest release](https://github.com/YeokiNoewChi/larp-bot/releases/latest).
3. Unzip it into VISE's `scripts` folder. Keep the folders as they are: without the files in `lib` the app
   does not load.
4. **On VISE 0.9.8,** put this line under `[vise]` in `vise.ini`, or the camera readout may not show:
   ```ini
   frame_gen_compat = off
   ```
5. Start the game, take out the phone and open the **Larp Bot** tile. The first time, it asks you to pick
   your bot, language and look.

The zip also holds a small weather script, `living_weather.luau`. Larp Bot does not need it, so delete it if you
want to keep the game's own weather. [More about it](docs/guide.md#living-weather)

<details>
<summary>Copying the files by hand instead</summary>

| Copy | To | Needed? |
|---|---|---|
| `tracker_hack.luau` and the `tracker_hack` folder | `scripts` | Yes |
| everything in `lib` | `scripts/lib` | Yes |
| `larp_ram_addon.luau` | `scripts` | For the live cameras, the autopilot and eleven of the bots |
| `living_weather.luau` | `scripts` | Optional: weather and seasons |
| `exchange_hud.luau` and the `exchange_hud` folder | `scripts` | Only with Leonida Exchange |

</details>

## Your first hack

1. Get in a car that has a tracker. To try it on any car, run `insmod tracker.ko` first, which fits one.
2. Open Larp Bot and pick `./hack --tracker`.
3. Win one quick game, picked at random. The tracker is gone, just as if you had been to a spray shop.

Use the D-pad to move, D-pad right or R1 to run a command, and Circle to go back. If the tile is
missing from the phone, press F7.

**If you lose,** you get one star. Lose twice on the same car and you get three, and the bot shuts down for
three minutes. Every command and game is explained in the [guide](docs/guide.md).

## Looking after your bot

Hacks wear down the bot's processor and memory, and a worn-down bot is slow. To get it back to
strength, play the defrag game, reformat it, or walk into an electronics store. A new game day helps too.

Each electronics store visit also counts towards growing it:

| Store visits | Strength | What you get |
|---|---|---|
| 10 | 125% | Hack a whole car in one press |
| 15 | 150% | More room to work |
| 20 | 200% | As strong as it gets |

## Trading with Leonida Exchange (optional)

[Leonida Exchange](https://github.com/Geovannisz/leonida-exchange) is a separate stock market mod by Geovannisz.
With it and our patch, the bot can trade for you with `./takeover`. In-game money can be lost as well as made.

- Works with exchange **1.3.3**, the latest version checked, and with 1.1.1.
- BuckMe stays under the story's limit, and the rest waits in the exchange.
- Tap D-pad down to see your bot and what it holds, under BuckMe and cash. The ring fills in your bot's colour,
  towards $50 million.

The exchange's files are not included here. **[How to set it up](extras/exchange-takeover/README.md)**

Larp Bot is not affiliated with Leonida Exchange. Please do not ask its author for help with anything
Larp Bot does.

## Good to know

- **Some parts are new and lightly played.** [What has been tested](docs/status.md) says which, plainly, and
  lists the known issues.
- **Speed:** with the app closed, one test scene ran at the same frame rate with and without the mod.
  [Details and tips](docs/guide.md#performance)
- **Buttons** are named for a PlayStation pad. Other pads and the keyboard have not been checked.
- **Something wrong?** [Open an issue](https://github.com/YeokiNoewChi/larp-bot/issues) and add your `vise.log`.

## More pages

| Page | What is in it |
|---|---|
| [Guide](docs/guide.md) | Every command, game, setting and mode |
| [The bots](docs/bots.md) | All fourteen and what each one is good at |
| [What has been tested](docs/status.md) | How far each part has been tried, and known issues |
| [For developers and translators](docs/developers.md) | The add-on, its version history and adding a language |
| [Releases](https://github.com/YeokiNoewChi/larp-bot/releases) | What changed in each version |

## Credits

- Made by Theos Hachi.
- The language system and the Brazilian Portuguese translation are by
  [silviohmartins](https://github.com/silviohmartins).
- [VISE](https://github.com/letilav0/VISE) (MIT) provides the script extender, the phone app support and the UI kit.
- [Leonida Exchange](https://github.com/Geovannisz/leonida-exchange) by Geovannisz (MIT) is a separate, optional mod.
  Its files are not included; the optional patch quotes the lines it changes.
- Native call forms were read from scripts decompiled with OpenRage.

This mod contains no game files and no code from the game. It is not affiliated with or endorsed by
Rockstar Games or Take-Two Interactive.

**Licence:** MIT, see [`LICENSE`](LICENSE). The patch in `extras/hide-phone-hints` changes larp and is offered
under larp's licence, GPL-3.0-or-later.
