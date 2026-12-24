# The Larp Bot guide

[Back to the main page](../README.md)

**On this page:** [First start](#first-start) · [Commands](#commands) · [The hack games](#the-hack-games) ·
[If you fail](#if-you-fail) · [Hack car](#hack-car) · [Wipe, lights and towers](#wipe-lights-and-towers) ·
[Live cameras](#live-cameras) · [Autopilot](#autopilot) · [Ask the AI](#ask-the-ai) ·
[Processor and memory](#processor-and-memory) · [Growing the bot](#growing-the-bot) · [Simple mode](#simple-mode) ·
[Settings](#settings) · [Admin jailbreak](#admin-jailbreak) · [The admin log](#the-admin-log) ·
[The server flood](#the-server-flood) · [Leonida Exchange](#leonida-exchange) · [Living Weather](#living-weather) ·
[Performance](#performance)

Buttons are named for a PlayStation pad. **Add-on** means the Larp RAM Addon, `larp_ram_addon.luau`, which is in
the same download. How far each part has been tried is on [What has been tested](status.md).

## First start

The first time you open the app it shows an install page, drawn as a shell session. Here you choose:

- **Your bot,** which moves about on a stage at the top. D-pad left and right flips through them.
- **The language.** The page itself changes as you flip.
- **The mode:** normal, or the [admin jailbreak](#admin-jailbreak).
- **The look** (the `UI` line): `console`, with the terminal menu and the games, or `simple`. See [Simple mode](#simple-mode).

**RUN INSTALLATION** unlocks when the app's files have loaded. Press D-pad right or R1 on it. If you wait a minute,
the bot takes over the display and installs itself with what you chose.

You can change all of this later in `./config`. To see the install page again, use `reinstall` there, which wipes
everything.

## Commands

| Command | Tile in simple mode | What it does |
|---|---|---|
| `./hack --tracker` | TRACKER | Hacks the tracker off the car you are in. One quick game. |
| `sudo ./brute can0` | BRUTE | Takes the tracker off with no game, for 75 processor and 75 memory. |
| `./autohack` | HACK CAR | Kills the tracker and clones the key, no game. Shows once the bot has [grown](#growing-the-bot). |
| `./cctv --connect` | CAMERAS | *Add-on.* Watch a shop's [cameras live](#live-cameras). |
| `./cctv --wipe` | WIPE | Near a store: the bot keeps wiping what the cameras caught for three minutes. |
| `./lights --kill` | LIGHTS | Blacks out the block for a minute and a half. |
| `./towers --scramble` | TOWERS | While wanted: takes down the police masts and clears your stars. |
| `./pilot --engage` | PILOT | *Add-on.* The bot [flies](#autopilot) your plane or helicopter. |
| `./ask --ai` | ASK | [Ask](#ask-the-ai) about the map around you. |
| `defrag /dev/mem` | DEFRAG | Repair the bot by hand: find the missing block. |
| `mkfs.ram --cool` | REFORMAT | Shuts the app for five minutes, then the bot is back to full. |
| `route --techshop` | SHOP | Sets a waypoint to the nearest electronics store. Walk in and the bot is back to full. |
| `insmod tracker.ko` | FIT | For testing: fits a tracker to the car you are in. |
| `./config` | SETUP | [Settings](#settings). |
| `./ram --addon` | ADDON | *Add-on.* A small screen that shows the add-on is working. |
| `./takeover` | TAKEOVER | Trades for you. Only shows with the [Leonida Exchange](#leonida-exchange) patch. |

**Buttons on the menu:** D-pad up and down to move, D-pad right or R1 to run, Circle to go back or close. The menu
shows seven commands at a time; `^` and `v` mean there is more. If the tile is missing from the phone, F7 opens the app.

## The hack games

A hack is one game, picked at random. The very first is always the frequency match: the app waits until it has
seen you press R1 once before it uses the others.

**Frequency match**
- D-pad left and right change your wave's frequency, up and down its height.
- Lay your wave over the target and hold it there for about a second to lock. Two locks win. You have 45 seconds.

**AI crack** is one of four:
- **Automatic:** the bot cracks by itself. Tap R1 to speed it up. You cannot lose.
- **Packet lane:** press R1 when the packet is inside the gate.
- **Matching pairs:** D-pad up and down move the left marker, left and right the right one. R1 links the pair.
- **Pick the command:** D-pad up and down to choose the command that fits the goal, R1 to confirm.

**Camera tag**
- Twelve camera feeds. The suspect, the one with the bag, hops from feed to feed.
- D-pad moves, R1 tags. Three tags win. Two wrong tags or 30 seconds lose.

**Defrag** (this one repairs the bot)
- A wall of green blocks with one missing. Move with the D-pad, pick with R1, stop with Circle.
- Each block found gives 1 processor and 1 memory. A run is four or five walls.
- A wrong block, or 15 seconds without a pick, ends the run. You keep what you won.

## If you fail

- **First fail on a car:** one star. The police know the car, not your face, so leave it and walk away.
- **Second fail on the same car:** three stars with your description, and the app is shut for three minutes.
- Backing out of a hack or putting the phone away counts as a fail.

## Hack car

![The HACK CAR line above the game's Clone Key and Smash Window lines](../media/hack-car.jpg)

Once the bot has grown to 125% it can take a car in one go. The tracker is killed if there is one, the key is
cloned, the car unlocks and counts as yours, and it starts without hot-wiring.

- **On foot:** stand at the door of a locked car and press **D-pad left** (left arrow on a keyboard) when `HACK CAR` shows.
- **In the car:** run `./autohack`.

It costs 50 processor and 50 memory.

## Wipe, lights and towers

Each costs 15 processor and 15 memory and is one game. The menu shows the seconds left, and each needs a
cool-down before you can use it again.

- **`./cctv --wipe`** needs a store with cameras within 150 m. For three minutes the bot clears what witnesses and
  cameras have on you, twice a second. **Treat it as an experiment:** it has not yet been shown to keep your
  description from the police.
- **`./lights --kill`** darkens every street lamp, sign and lit fixture within 150 m of where you stand. Lit windows and
  the far skyline stay on, so it looks like one block without power. Leave the block and the light comes back; return
  and it goes again. Car headlights are left alone.
- **`./towers --scramble`** only starts while you are wanted. The bot hops from mast to mast. Five seconds in, your stars, the
  witnesses, the radio description and the crime record are cleared, and stay clear for twenty seconds so units on
  the way lose the call. Then it cools down for five minutes.

## Live cameras

*Needs the add-on.* `./cctv --connect` breaks into a shop's own security cameras and shows them full screen.

1. **Pick a shop.** Nearby ones are listed by name with the distance. For any other shop, put a marker on it on the map
   and it shows at the top of the list as `map`.
2. **Win the handshake:** stop the moving mark inside the window, twice. Three misses and the line drops.
3. **Look around.**

| Button | In the feed |
|---|---|
| D-pad left / right | Change camera |
| Right stick | Look around |
| R1 | Zoom |
| D-pad up | Night vision |
| D-pad down | Keep this aim for this camera |
| B | Disconnect |

**What it costs:** 15 processor and 15 memory for a shop in range, 20 for a far one, 30 for one from the map, and 10
for a failed handshake.

**Good to know**
- You stand frozen while a feed is up.
- **Some far shops only work with a trick.** The game makes a shop's camera list only when someone is standing there. So for a few
  seconds, under a dark "ACQUIRING SIGNAL" screen, your character is taken to the shop, hidden and unhurtable, then put back
  exactly where they stood. This only works on foot. If the game closes at that moment, the add-on puts them back at
  the next start.
- On the first visit to a building each camera is checked and moved into its room if needed. One that cannot be placed is
  left out, so a shop may list fewer cameras than it has.
- A place with no cameras of its own, such as a bar or some small shops, is not listed.

## Autopilot

*Needs the add-on.* While you fly a plane or helicopter, `./pilot --engage` shows your heading, height and speed, and:

| Row | What the bot does |
|---|---|
| hold course | Keeps the heading and height you had. |
| fly to marker | Flies to your map marker, then circles about 400 m from it. Set a marker first. |
| circle here | One wide, steady circle, rising and falling slowly by about 25 m. |
| leave the seat | You get up and a bot pilot takes over. At the cockpit, or farther back. |
| disengage | Gives you the aircraft back. |

- **Push the flight stick or throttle and you have control at once,** except while this screen is open: there the same
  stick moves the rows.
- It never asks for less than 60 m above the ground in a plane, or 30 m in a helicopter.

**Leaving the seat** needs a plane with a cabin. The bot levels the wings first, which can take up to 25 seconds. "Back to the
controls" seats you again and your route carries on. If you end up outside the plane, you are put back in the seat.

| Plane | What happens |
|---|---|
| `jet` (the airliner) | Flies on while you stand at the cockpit or among the seats |
| `nimbus` | Flies on with you at the front |
| `jet2`, `shamal` | Held still in the air while you are up, because the floor does not hold you while they move |
| `dodo`, `duster`, `lazer`, `mammatus` | No cabin, so you stay in the seat |
| anything else | Tries to fly on, and is held still for the rest of the session if it loses you |

## Ask the AI

`./ask --ai` lists questions in code that decrypts as you move onto them. Pick one with R1 or D-pad right.

- **best score near me?** Picks a nearby shop, says how far and which way, and sets the waypoint. The "take" and
  "bring" lines are flavour, not read from the game.
- **anything hidden near me?** Looks for collectibles within 3 km first, then a few other kinds of place.
- **nearest** cash machine, pawn shop, tech shop, store, food, street court, stunt spot or business. If the game does not
  know one, the answer is "none".
- **how are you holding up?** The bot's own state.

**Thinking costs.** An answer takes 2 to 5 off processor and memory, up to 6 more the farther away it lies, and 2 to 6 more
for a good score. The last line shows what it took. A worn-out bot cannot think until you repair it.

It all comes from the game's own list of places. Nothing else needs to be installed.

## Processor and memory

These belong to the app, not to your phone. When they are low, hacks are slower and the app takes up to 10 seconds
to open instead of 2.

**To get them back:** defrag, reformat, walk into an electronics store, or wait for a new game day.

- A reformat takes five minutes, also with the app closed. Every bot but the classic one
  [shortens it](bots.md) in its own way.
- Out of town the signal is weaker and everything runs a little slower. The `net` line shows it: 5G UC, 5G, LTE, then E.

## Growing the bot

Each time an electronics store services the app, it counts.

| Services | Processor and memory hold |
|---|---|
| under 10 | 100% |
| 10 | 125%, and [hack car](#hack-car) unlocks |
| 15 | 150% |
| 20 or more | 200% |

A new game day, a defrag and a reformat all fill to the new maximum. The bot tells you when it grows, and
[looks the part](bots.md#a-grown-bot-shows-it).

## Simple mode

| | |
|---|---|
| ![The menu of tiles](../media/simple-menu-lights.jpg) | ![The shell run that stands in for a game](../media/simple-run.jpg) |

All the hacks, without the console or the games. Pick `simple` on the install page, or turn on `simple mode` in `./config`.

- **Tiles in place of commands.** The D-pad moves in all four directions, A or R1 opens, B goes back.
- **No games.** A short shell run plays instead and the hack goes through. It takes about 8 seconds, longer on a weak
  signal and half with overclock. Defrag takes 20 and gives 5 processor and 5 memory.
- **Backing out still counts as a fail,** as it does with a game.
- What hacks cost and how long they last stays the same.

## Settings

![The settings screen, with the good bot and the evil bot fighting underneath](../media/settings.jpg)

In `./config`, D-pad up and down picks a setting, left and right changes it. **Bold** is the default. Settings are kept
between sessions.

**Look and language**

| Setting | Choices | What it does |
|---|---|---|
| bot | **classic**, wizard, tree, and eleven more with the add-on | [Which bot](bots.md) you get. |
| language | **english**, pt-br, espanol, francais, deutsch, italiano | Menus, chats and answers. Terminal commands stay in English. |
| simple mode | **off**, on | Tiles, and no games. See [Simple mode](#simple-mode). |
| ai bot looks | **changing**, classic | The changing bot on the ask screen, or the plain one. |
| menu button hints | **off**, on | A button line at the bottom of the menu. |

**What the bot does**

| Setting | Choices | What it does |
|---|---|---|
| hack car prompt | off, **on** | The `HACK CAR` line at car doors. |
| auto waypoint | off, **on** | Whether an AI answer also sets the map waypoint. |
| overclock | **off**, on | Everything twice as fast, and everything that drains costs double. See below. |
| admin | **off**, on | The [admin jailbreak](#admin-jailbreak). |
| takeover stake | 10%, **25%**, 50% | Leonida Exchange only: the share of your money the bot may put into orders. |
| season | **auto**, spring, summer, autumn, winter | Needs the add-on and [Living Weather](#living-weather). |

**Lighter and quieter**

| Setting | Choices | What it does |
|---|---|---|
| channel chatter | off, **normal**, busy | How often somebody comes over the channel: never, about one minute in four, or six in ten. |
| admin log | off, **on** | The scrolling log on the menu. Off is the lightest way to run the app. |
| bot fight | off, **on** | The fight under the settings. |
| low power mode | **off**, on | Halves what asking and the settings screen cost. Start-up and answers are slower and the log is hidden. |
| server flood fix | **off**, on | Swaps the daily [flood](#the-server-flood) for a short note in the log. |

**Special cases**

| Setting | Choices | What it does |
|---|---|---|
| screen key panel | **off**, on | Covers the phone's own button words at the bottom right, if they still show. |
| task hud | **on**, off | For a separate desktop tool that is not part of this mod. Does nothing without it. |
| reinstall | **-** | Starts over with everything as new: growth, settings and all. D-pad right asks first, right again does it. |

**Overclock in full.** Start-up, answers, consoles and lock-ons take half the time, a defrag block gives 2, the camera wipe and the
blackout last twice as long, and a reformat takes 2:30. In return asking, the settings screen, the side hacks and the live cameras cost double,
the defrag timer is halved, and the chip burns 1 processor and 1 memory every six seconds while the app is open, never
below 25.

**The settings screen costs a little too:** 1 processor and 1 memory every second it is open, never below 25. The good bot and the evil
bot fight there just to be watched.

## Admin jailbreak

For when you want the bot without its limits. Pick it on the install page or turn on `admin` in `./config`.

- **150% from the start,** or more if your own bot has grown past that, and filled up once each time the game starts.
- **Waits run twice as fast:** cooling, reformat and defrag pauses.
- **A star system for a start-up** with the add-on: spirals, a black hole, binary suns, a pulsar and more, picked at random.

## The admin log

Under the commands runs a small terminal window, where the bot holds the police off your line. Now and then somebody
comes over the channel: other Larp Bot users with tips, rival hackers who want your turf, a virus the bot turns red
and eats, or, rarely, an officer who gets told where to go in strong language.

## The server flood

Once a game day your servers flood. It is a twenty-second show that costs nothing and changes nothing. Water climbs up the menu, your
bot comes in its own way, something large swims underneath, and then `$ sudo jesus_bot --fix-all` puts everything right.
Circle closes the app at any point.

## Leonida Exchange

[Leonida Exchange](https://github.com/Geovannisz/leonida-exchange) is a separate mod by Geovannisz. Larp Bot does not need it.

- **With the exchange as released:** the ask screen gives finer answers, a stock tip and "where do i fuel up?".
- **With our patch:** `./takeover` shows on the menu and the bot trades for you. The
  [setup page](../extras/exchange-takeover/README.md) has the steps, the limits and what has been tried.

## Living Weather

`living_weather.luau` is a small separate script. It works without Larp Bot, and Larp Bot works without it.

- The game's own weather stays in charge. When the sky has been the same for a long time, the script slowly blends in a spell
  that fits the hour, such as morning mist or an afternoon storm, then blends the game's weather back.
- It stays out of the way during cutscenes, and while another script holds the weather.
- Seasons change every seven game days and decide which spells are likely. Trees, ground, snow and temperature stay as they
  are. Pick a season with `season` in `./config`.

## Performance

**Measured** with Larp Bot 1.6.3 on VODKA 0.8.1, in one still scene with the app closed: 32.4 frames a second with Larp Bot, the add-on
and Living Weather, and 32.0 with no scripts. Moving through the city and with the app open have not been measured.

**If your frame rate is low:**
- Turn `admin log` off, and do not leave `./config` open.
- Turn `hack car prompt` off. It is the only thing that looks around while the app is closed, about five times a second
  on foot, once the bot has grown to 125%.
- Many heavy VISE scripts side by side can hit VISE's limits. `vise.log` will say so.

A worn-down bot drops the extras by itself, so it is also the lightest one.
