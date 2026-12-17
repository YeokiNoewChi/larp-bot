# Larp Bot

A hacking app for the in-game phone of GTA VI (game build 1.0.2.1, single-player), with a
little shell bot for a mascot. Sit in a car that has a tracker, open Larp Bot and hack the
tracker off instead of driving to a spray shop.

**Only the app is affected.** Larp Bot has its own pretend "processor" and "memory" that wear
down and its own lock-outs. None of that touches the real phone: calls, camera, map and every
other app work exactly as normal, whatever state Larp Bot is in.

## How it works

1. Get in a car that has a tracker.
2. Take out the phone and open the **Larp Bot** tile.
3. Pick `./hack --tracker` and win one quick game, drawn at random.
4. The tracker is removed from the car, the same as a spray shop does.

## The menu

| Command | What it does |
|---|---|
| `./hack --tracker` | Start the hack on the car you are in. |
| `sudo ./brute can0` | Remove the tracker with no game. Once per game day, and it drains the app. |
| `mkfs.ram --cool` | Reformat. The app is shut for five minutes, then it is back to full. |
| `insmod tracker.ko` | For testing: fits a tracker to the car you are in. |
| `defrag /dev/mem` | Repair the app by hand with a find-the-gap game. |
| `route --techshop` | Sets a waypoint to the nearest electronics store. Walk in and the app is back to full. |
| `./autohack` | Hack car: kills the tracker and clones the key, no game. Appears once the bot has grown (see below). |

## On the menu

Under the commands the shell keeps scrolling short lines, the bot holding the police off your
line. Now and then somebody comes over the channel:

- **Other Larp Bot users** nearby, asking for tips or passing on what they saw. Some name the
  part of the map you are in.
- **Rival hackers** who want your turf or your phone. The bot bounces them.
- **A virus** (a worm, a trojan, ransomware, spyware). The bot turns red and eats it.
- **An officer**, rarely, saying he has your location. He is told where to go, in strong
  language, and logs off.

Chats are short, from one line to seven. There is about a one in four chance of one each
minute the menu is open. To see one right away, press D-pad left three times on the menu; each
time gives the next kind.

## The bot grows

Every time a tech shop services the app, it counts.

| Services | Processor and memory hold |
|---|---|
| under 10 | 100% |
| 10 | 125% |
| 15 | 150% |
| 20 or more | 200% |

- A new game day, a defrag and a reformat all fill to the new maximum.
- A grown bot keeps what it has above 100% through a brute force.
- A message tells you when the bot grows and how many services are left to the next step.

## Hack car

![The HACK CAR line above the game's Clone Key and Smash Window lines](media/hack-car.jpg)

From 125% the bot can take a car in one go: the tracker is killed (if there is one) and the key
is cloned, so the car unlocks, counts as yours and starts without hot-wiring.

- **On foot:** stand at the door of a locked car. A `HACK CAR` line with the Larp Bot icon shows
  above the game's own Clone Key and Smash Window lines. Press **D-pad left** (left arrow on a
  keyboard).
- **In the car:** run `./autohack` from the menu.
- **Once per game day.** On the day you use it, the tech shop will not service the app.

## If you fail

- **First fail on a car:** one star. The police are not told what you look like, only the car
  is marked, so you can leave it and walk away.
- **Second fail on the same car:** three stars with your description, and Larp Bot overheats
  and is shut for three minutes.
- Backing out of a running hack, or putting the phone away, counts as a fail.

## Processor, memory and signal

- These belong to the app, not the phone.
- A brute force drains them. While they are low the hack is slower and the app takes longer to
  open (2 seconds when full, up to 10 when drained).
- Get them back with a defrag, a reformat, a tech shop visit, or a new game day.
- They start at a maximum of 100% and can grow to 200% (see "The bot grows").
- Out of town the signal is weaker and everything runs a little slower.

## Controls

Buttons are named for a PlayStation pad. The app shows the buttons on screen too. If the tile
is missing from the phone, F7 on the keyboard opens the app.

**Menu**

- D-pad up / down: move between commands
- D-pad right or R1: run the selected command
- Circle: go back / close the app
- D-pad left three times: call up a chat

**On foot, at a locked car** (bot at 125% or more)

- D-pad left: hack car

A hack is one game: either the frequency match or an AI crack.

**Frequency match**

- D-pad left / right: change the frequency of your wave
- D-pad up / down: change its height
- Make your wave sit on top of the target wave and keep it there for about a second to lock.
  Two locks win. You have 45 seconds.

**AI crack** (one of four, picked at random)

- Automatic: the bot cracks by itself. Tap R1 to speed it up. Cannot be lost.
- Packet lane: press R1 when the packet is inside the gate.
- Matching pairs: D-pad up / down moves the left marker, D-pad left / right moves the right
  marker, R1 links the pair.
- Pick the command: D-pad up / down to choose the command that fits the goal, R1 to confirm.

**Defrag**

- The screen shows rows of the same code. One row has a gap.
- D-pad up / down: move to that row. R1: confirm. Circle: stop.
- Each right answer gives back more than the last. A wrong row ends the run and you keep what
  you won.

## Requirements

- Game build **1.0.2.1**, single-player.
- [VISE](https://github.com/letilav0/VISE) script extender (made with version 0.6.2), with its
  `scripts/lib` folder in place (the `ui_kit` files and `ui_kit_atlas.png` ship with VISE).

## Install

1. Copy `tracker_hack.luau` and the `tracker_hack` folder (it holds the tile's icon) into
   VISE's `scripts` folder.
2. Start the game. The script loads once you are in the world.

Messages go to `vise.log` with the tag `[tracker-hack]`. The app keeps its counters (hacks,
fails, processor and memory, tech shop services, the day's brute force and hack car) in VISE's
script storage.

## Known issues

- Checked with a PlayStation-style pad only. Other pads and the keyboard have not been checked.
- Until the app has seen R1 pressed once it does not trust that button, so the very first hack
  is drawn from the frequency match and an older sums game. After one R1 press it is the games
  described above.
- The phone's own button hints may stay on screen while the app is open. Hiding them needs a
  small change on the runner's side: see `extras/hide-phone-hints` (a patch for people who build
  larp themselves, and the text table that goes with it).
- On the first star the car stays marked as known to the police. That is how the game builds a
  wanted record, and no script call was found that clears it.
- Hack car has been played a little: the on-foot line and the door unlock worked on the cars
  tried. On a car whose model has no front door handle part, the line is placed by estimate and
  may sit a little off. D-pad left may also do whatever the game gives it on foot.
- The chats, the growth steps, the defrag game and the single random game per hack are new and
  have had little or no play yet. The reformat, brute-force and lock-out screens have had less
  play than the hack itself. The tech shop route has been played once and worked.
- This version also carries a round of fixes from a read-through of the code (hack car guards,
  tech shop counting, the code-crack hint count and others). They pass the script checks but have
  not been played yet.
- The file still carries a few retired games (snake and others) that are no longer drawn.
- Other game builds are not supported.

## Credits

- Made by Theos Hachi.
- [VISE](https://github.com/letilav0/VISE) (MIT) for the script extender, the phone app API and
  the UI kit.
- Native call forms were read from scripts decompiled with OpenRage.

This mod contains no game files and no code from the game. It is not affiliated with or endorsed
by Rockstar Games or Take-Two Interactive.

## Licence

MIT, see `LICENSE`. The patch in `extras/hide-phone-hints` changes larp and is offered under
larp's licence, GPL-3.0-or-later.
