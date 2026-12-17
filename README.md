# Larp Bot

A single-player mod for GTA VI (game build 1.0.2.1) that adds a hacking app to the in-game
phone. Sit in a car that has a tracker, open **Larp Bot**, and hack the tracker off the car
instead of driving to a spray shop.

Everything the mod does stays inside the Larp Bot app. The "processor", "memory", overheating
and lock-outs described below belong to the app only: the rest of the phone (calls, camera,
map, the other apps) works as it always does, whatever state Larp Bot is in.

The app is a green-on-black shell with a small bot for a mascot. The bot changes colour and
pose with what is going on, and gets up to things by itself if you leave it alone for a few
seconds.

## What it does

- Adds a **Larp Bot** tile to the phone's home screen.
- Six commands on the app's home screen:

| Command | What it does |
|---|---|
| `./hack --tracker` | Starts the hack on the car you are sitting in. |
| `sudo ./brute can0` | Removes the tracker with no game. Once per game day, and it drains the phone. |
| `mkfs.ram --cool` | Reformats the phone: the app is shut for five minutes, then processor and memory are full again. |
| `insmod tracker.ko` | For trying the mod out: fits an advanced tracker to the car you are in. |
| `defrag /dev/mem` | Repair the phone by hand: find the row of code with a gap in it. Each right answer gives processor and memory back, 5 points at first and more each pass. |
| `route --techshop` | Puts the map waypoint on the nearest electronics store. Walk in on foot and processor and memory are full again. |

- A hack is two games in a row:
  1. **Frequency match.** Set the frequency and the height of your wave to match the target and
     hold it for three locks.
  2. **AI crack.** One of four versions, drawn at random: an automatic crack you can speed up,
     a packet lane where you press in the gate, matching pairs of addresses, or picking the
     right command for a goal.
- Win and the tracker is taken off the car. The game's own tracker item is removed, the same
  thing a spray shop does.

## Stakes

- The app remembers each car.
- **First failed try on a car:** one star. The law is not told what you look like; only the
  car is marked, so you can leave it and walk away.
- **Second and later:** three stars with your description, and the app overheats: Larp Bot is
  shut out for three minutes. The rest of the phone stays usable.
- Backing out of a running hack, or putting the phone away, counts as a fail.
- A brute force drains the app's processor and memory for the game day. While they are low
  the hack is slower and the app takes longer to start (2 seconds when both are full, up to 10
  at the lowest). A reformat, a defrag, a visit to a tech shop or a new game day brings them
  back.
- Signal matters: out of town the link is weaker and everything takes a little longer.

## Controls

| Where | Buttons |
|---|---|
| Menu | D-pad up / down moves, D-pad right or R1 runs the command, B goes back |
| Frequency match | D-pad left / right = frequency, up / down = height |
| AI crack | R1 is the action button; D-pad (or the sticks, in the pairs version) moves |
| Defrag | D-pad up / down picks a row, R1 confirms, B stops |

The cross button is left to the game while the app is up. If the tile is missing from the
phone, F7 on the keyboard opens the app.

## Requirements

- Game build **1.0.2.1**, single-player.
- [VISE](https://github.com/letilav0/VISE) script extender (made with version 0.6.2), with its
  `scripts/lib` folder in place (the `ui_kit` files and `ui_kit_atlas.png` ship with VISE).

## Install

1. Copy `tracker_hack.luau` and the `tracker_hack` folder (it holds the tile's icon) into
   VISE's `scripts` folder.
2. Start the game. The script loads once you are in the world.

Messages go to `vise.log` with the tag `[tracker-hack]`. The app keeps its counters (hacks,
fails, processor and memory, the day's brute force) in VISE's script storage.

## Known limits

- Made and checked with a PlayStation-style pad through the game's own controls. Other pads and
  the keyboard have not been checked. Whether the sticks are read in the pairs version has not
  been confirmed; the D-pad does the same job there.
- The phone's own button hints may stay on screen while the app is open. Hiding them needs a
  small change on the runner's side: see `extras/hide-phone-hints` (a patch for people who build
  larp themselves, and the text table that goes with it).
- On the first star the car stays marked as known to the police. That is how the game builds a
  wanted record, and no script call was found that clears it.
- Not every screen has had the same amount of play: the reformat, brute-force and lock-out
  screens have been seen less than the hack itself, and the defrag game is new and has had
  none yet. The tech shop route has been played once and worked.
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

MIT, see `LICENSE`.
