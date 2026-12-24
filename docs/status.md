# What has been tested

[Back to the main page](../README.md)

Larp Bot grew quickly, and some parts have been played far more than others. This page says which. If something here
does not work for you, please [open an issue](https://github.com/YeokiNoewChi/larp-bot/issues) with your `vise.log`.

**Three words used here:** *played* means by hand in the game. *Scripted* means it ran in the game with nobody
at the controls. *Loads* means it passed the script checks and its own self test, which shows the code runs, not how it looks.

## Versions

| | |
|---|---|
| Game | Build 1.0.2.1 only |
| VISE | 0.9.8 and 0.6.2, both checked in the game. 0.9.9 only on paper: nothing Larp Bot uses is gone from it. |
| Leonida Exchange | 1.3.3 and 1.1.1. Details on [its own page](../extras/exchange-takeover/README.md#how-far-it-has-been-tried). |
| Controller | A PlayStation-style pad. Others and the keyboard have not been checked. |

## The hacks

| Part | How far |
|---|---|
| Tracker hack | Played |
| Hack car | Played on a few cars, on foot |
| Route to the tech shop | Played once |
| Brute force, reformat, lock-out | Played less than the tracker hack. Their newer prices and the faster reformat have not been looked over. |
| Camera tag, the newer defrag wall, overclock | Hardly played |
| `./lights --kill` | Scripted at night: dark inside, lit outside, lights back at the end. Not looked at indoors. |
| `./towers --scramble` | Scripted at three stars, which went to 0 and stayed there. Not tried with police close by. |
| `./cctv --wipe` | **Not shown to work yet.** An earlier version did not stop the police getting a description. This one uses a stronger method that has not been tried in play. |

## Live cameras

- Played on one PC at a handful of shops: banks, gun shops and small stores nearby, and marked shops from about 250 m to 2.8 km away.
- Black or missing surfaces at some cameras came from pictures drawn outside any room. Moving one such camera into its room put it
  right in play. The version that does this for every camera ran once, at a shop with two cameras.
- The newer loading scenes have hardly been played.
- Not checked: what people around your character do during the few seconds they are away.

## Autopilot

- Hold course, fly to marker, circle and taking back control were played in an earlier form. The current versions are scripted.
- Leaving the seat is scripted, standing still. **Walking about the cabin and helicopters have not been tried.**
- After "back to the controls" the bot pilot is put out of the plane, so you may see it fall.

## The bots

| Bots | How far |
|---|---|
| classic, wizard, tree | Played. The wizard's haste and the tree's garden have not been looked over closely. |
| brute, flyer | Played on the menu, the loading screen and the phone's tile. Their reformat tricks, flood scenes and perks have not been tried. |
| yeti, shadow | One yeti loading scene was played. The rest loads. |
| glitch, diver, chrome, volt, miner, alien, cat | Load. Their tricks and perks have not been played. |
| Looks of a grown bot | Load |

## The rest

| Part | How far |
|---|---|
| Install page and `reinstall` | Played |
| Admin jailbreak | Played on the install page and with its star system. The 150% and the faster timers were not checked one by one. |
| Simple mode | Scripted: the tiles, the install page's `UI` line and the lights hack. The other tiles, defrag and the camera handshake have not been played by hand. |
| Ask the AI | "Best score" and "anything hidden" played. The other questions load, and some may answer "none". |
| Languages | Brazilian Portuguese is by a contributor. Spanish, French, German and Italian are machine translations, written without accents, and have not been seen in the game. [Corrections are welcome.](developers.md#adding-a-language) |
| Server flood | Played |
| Living Weather | Run through several play sessions. The seasons have hardly been played. |

## Known issues

- **The phone's own button words** (Reminders, Select) can stay at the bottom right. Where VISE can change game text the words go, but the
  key pictures beside them stay. `screen key panel` in `./config` covers them. People who build larp themselves can use
  [this patch](../extras/hide-phone-hints/README.md).
- **After one star the car stays known to the police.** The game builds its wanted record that way, and no script call was found
  that clears it.
- **The `HACK CAR` line can sit a little off** on cars whose model has no front door handle part.
- **D-pad left** may also do whatever the game gives it on foot.
- **After changing bots,** the picture on the `HACK CAR` line stays the old one until the next game start.
- **The install page can lose its last lines** when several other VISE scripts draw at once. The game limits how much all scripts
  can draw together.
- **On a full screen,** a long wrapped line may sit close to the one under it.
- **Russian, Chinese, Japanese** and other scripts than Latin cannot be drawn by the app yet.
- **Other game builds** are not supported.

## Fixed

| Problem | Came in with | Fixed in |
|---|---|---|
| The bot's money row sat too low, with a gap above it, after getting away from a chase | 1.8.2 | 1.8.4 |
| The bot's money row was drawn over the game's with a weapon out or while wanted | 1.8.0 | 1.8.2 |
| The game could close during `./lights --kill` | 1.3.0 beta | 1.6.2 beta: the search for nearby cars is gone |
| `./lights --kill` left street lamps on | 1.3.0 beta | 1.6.2 beta |
| A hack-car request made just before opening the app fired later, on an old car | 1.5.4 beta | 1.6.2 beta |
| Unloading the add-on during a camera feed left the camera and the player held | add-on 0.38 | add-on 0.51 |
| Long lines ran off the display or were cut | the start | 1.6.4 beta: made smaller to fit, then wrapped |
| Camera list showed made-up cameras ("floor", "front", "side") on a new install | add-ons up to 0.45 | add-on 0.46 |
| A marked shop picked from a car gave an unclear message | add-on 0.38 | add-on 0.52 |
