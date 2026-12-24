# Larp Bot

A pretend hacker operating system for the in-game phone of GTA VI (game build 1.0.2.1,
single-player), run by a little shell bot.

It started as one thing: hacking the tracker off a car instead of driving to a spray shop. Release
by release the bot learned more, and now it does this:

- **Cars:** take the tracker off with a quick game, or clone the key and take the whole car in one
  press once the bot has grown.
- **The block around you:** wipe what a store's cameras caught, black out the street lights, or
  take down the police radio masts and lose your wanted stars.
- **Live cameras and autopilot** *(with the Larp RAM Addon, in the same download)*: watch a shop's
  security cameras live, or let the bot fly your plane or helicopter to your map marker.
- **An AI you can ask:** the best score nearby, hidden things, the nearest cash machine, shop or
  food, answered with a waypoint.
- **Money** *(optional, needs Leonida Exchange and our patch)*: the bot trades for you, keeps
  BuckMe under the story's limit, and shows what it holds under your BuckMe and cash.
- **A bot that wears down and grows:** its own processor and memory, repaired by a defrag game, a
  reformat or a tech shop, and growing to 200% with use.
- **Fourteen bots to choose from:** three in the app and eleven more with the add-on, each with its
  own start-up trick.
- **Two ways to use it:** the console look, with a live admin log, rival hackers and quick games,
  or simple mode, with icon tiles and no games. In six languages.

![The fourteen bots: classic, wizard, tree, and the add-on's brute, flyer, yeti, shadow, glitch, diver, chrome, volt, miner, alien and cat](media/bots14.png)

> **Versions.** The main release is
> [1.8.2](https://github.com/YeokiNoewChi/larp-bot/releases/tag/v1.8.2), and it is what is on
> this page (the add-on is **0.54**). New in it: it works with **VISE 0.9.8**, moves BuckMe money
> through the game's own bank there, and the bot's money row looks like the game's and stays in its
> place with a weapon out or while wanted. New in 1.8.1: **Leonida Exchange 1.3.3**. New in 1.8.0: with Leonida Exchange, `./takeover` keeps your
> **BuckMe** under the story's limit, and a **new row under BuckMe and cash** shows what the bot
> holds for you, with a ring that fills towards $50 million (see "Leonida Exchange"). It takes
> the place of the 1.3 to 1.7 betas and has all they added: simple mode, fourteen bots, the
> plane autopilot, six languages, the lights blackout and the admin jailbreak.
> The **`lib` folder is needed**: without it the app does not load. Parts marked *(beta)* below
> have been played less than the rest. [1.2.0](https://github.com/YeokiNoewChi/larp-bot/releases/tag/v1.2.0),
> the older small version, is still there.

**Only the app is affected.** Larp Bot has its own pretend "processor" and "memory" that wear
down and its own lock-outs. None of that touches the real phone: calls, camera, map and every
other app work exactly as normal, whatever state Larp Bot is in.

## How it works

1. Get in a car that has a tracker.
2. Take out the phone and open the **Larp Bot** tile.
3. Pick `./hack --tracker` and win one quick game, drawn at random.
4. The tracker is removed from the car, the same as a spray shop does.

## The menu

![The Larp Bot menu with the admin server log under the commands](media/menu.jpg)

| Command | What it does |
|---|---|
| `./hack --tracker` | Start the hack on the car you are in. |
| `sudo ./brute can0` | Remove the tracker with no game. Costs 75 processor and 75 memory, and runs whenever the app holds that much. |
| `mkfs.ram --cool` | Reformat. The app is shut for five minutes, then it is back to full. *(beta)* Overclock halves the wait, and every bot but the classic one shortens it further in its own way. |
| `insmod tracker.ko` | For testing: fits a tracker to the car you are in. |
| `defrag /dev/mem` | Repair the app by hand: find the missing block. |
| `route --techshop` | Sets a waypoint to the nearest electronics store. Walk in and the app is back to full. |
| `./autohack` | Hack car: kills the tracker and clones the key, no game. Appears once the bot has grown (see below). |
| `./cctv --wipe` | *(beta)* Near a store with cameras: win a game and the bot keeps wiping what the cameras caught for three minutes. See "Cameras and lights". |
| `./cctv --connect` | *(beta, needs the Larp RAM Addon)* Break into a shop's security cameras and watch them live, near you or at a shop marked on the map. See "Live cameras". |
| `./lights --kill` | *(beta)* Win a game and the block around you goes dark for a minute and a half: every lamp, sign and lit fixture within 150 m stops giving light. See "Cameras and lights". |
| `./towers --scramble` | *(beta, 1.6.3)* Wanted: win a game and the bot takes down the police radio masts. Your stars and what the police hold on you are cleared. See "Cameras and lights". |
| `./pilot --engage` | *(beta, 1.6.4, needs the Larp RAM Addon)* Flying a plane or helicopter: the bot holds your course, flies to your map marker, or circles. In some planes you can leave the seat while it flies. See "Autopilot". |
| `./ask --ai` | Ask the bot questions about the map around you. It answers and sets the waypoint. |
| `./config` | Settings, with a little show underneath. |
| `./takeover` | Only shown with the optional exchange add-on (see "Leonida Exchange (optional)"). |

The menu shows seven commands at a time and scrolls, with `^` and `v` marking that there is
more. The app uses the whole phone display. *(beta)* The menu has no button line, so the log gets
the room; `./config` can turn it back on. With overclock on, a yellow lightning bolt runs in
the top right corner.

On start-up the app replays a few "previous chats" in an admin window and fills a loading bar.
The mascot on the loading screen is a different one each time.

*(beta)* A bot at a quarter or less of its strength hauls a weight along the loading bar.

*(beta)* The start-up log fills the display down to the bot. Its lines come at an uneven pace,
some in bursts and some slowly, and two or three of them each time load a script or launch
something, counting up a percentage while they work.

![The loading screen: an admin boot log, the loading bar and the mascot](media/loading.jpg)

## On the menu

Under the commands sits the **admin server log**, a small terminal window with its own title
bar. It keeps scrolling short lines, the bot holding the police off your line. Now and then
somebody comes over the channel:

- **Other Larp Bot users** nearby, asking for tips or passing on what they saw. Some name the
  part of the map you are in.
- **Rival hackers** who want your turf or your phone. The bot bounces them.
- **A virus** (a worm, a trojan, ransomware, spyware). The bot turns red and eats it.
- **An officer**, rarely, saying he has your location. He is told where to go, in strong
  language, and logs off.

Chats are short, from one line to seven. On the normal setting there is about a one in four
chance of one each minute the menu is open.

## Ask the AI

`./ask --ai` opens a screen with a large bot in the middle that keeps changing its look (over
300 combinations) and a list of questions.

*(beta)* The questions stand as cipher, a tag and a run of code that flickers. Move onto one
and it decrypts letter by letter. The list scrolls, five at a time:

- **best score near me?** The bot weighs the pawn shops, electronics stores, convenience stores
  and shops the game knows about near you, picks one, says roughly how far and which way, and
  sets the waypoint. The "take" and "bring" lines are the bot's guesses, written for flavour.
  They are not read from the game.
- **anything hidden near me?** Looks for collectibles first, then a few other kinds of place,
  within 3 km, and sets the waypoint. If nothing is found it points you to a cash machine
  instead.
- **nearest cash machine / pawn shop / tech shop**
- *(beta)* **nearest store, where do i eat, nearest street court, nearest stunt spot, nearest
  business.** These ask the game for kinds of place that have not all been tried yet; one that
  the game does not answer comes back as "none".
- *(beta)* **how are you holding up?** The bot's own state.

*(beta)* **Thinking costs.** Each answer takes a random 2 to 5 off both processor and memory,
up to 6 more the farther away the answer lies, and 2 to 6 more for a score by how rich it is.
The answer's last line shows what it took. Ask too much and the bot is too worn to think until
you defrag, reformat or visit a tech shop.

All of this comes from the game's own list of places. Nothing else needs to be installed.
When the app's processor or memory is low the bot says it cannot think, the same as the rest
of the app slowing down.

## Settings

![The settings screen, with the good bot and the evil bot fighting underneath](media/settings.jpg)

`./config` has eighteen settings (four in 1.2.0). D-pad up / down picks one, D-pad left / right changes it, and it
is kept between sessions.

| Setting | Choices | What it does |
|---|---|---|
| channel chatter | off, **normal**, busy | How often somebody comes over the channel: never, about one minute in four, or about six in ten. |
| admin log | off, **on** | Shows or hides the scrolling log window on the menu. Off is the lightest way to run the app. |
| takeover stake | 10%, **25%**, 50% | Only used by the optional exchange add-on: the share of your money it may put into orders. Does nothing without it. |
| hack car prompt | off, **on** | Shows or hides the `HACK CAR` line at car doors. Off also stops the small check the app makes for a nearby door. |
| auto waypoint *(beta)* | off, **on** | Whether an answer from the AI also sets the map waypoint. |
| bot fight *(beta)* | off, **on** | Shows or hides the fight under the settings. Off draws less. |
| menu button hints *(beta)* | **off**, on | Whether the menu shows a button line at the bottom. |
| screen key panel *(beta)* | **off**, on | Draws a small panel with the app's keys over the bottom right corner of the screen, where the phone shows its own button words. Only useful if those words still show on your build. |
| task hud *(beta)* | **on**, off | For a separate desktop readout tool that is not part of this mod; without it the setting does nothing. |
| server flood fix *(beta)* | **off**, on | On: the daily server flood is only a few lines in the admin log (fifty variations of who fixed it and how) instead of the scene. See "The server flood". |
| ai bot looks *(beta)* | **changing**, classic | The changing bot on the ask screen, or the plain one. |
| bot *(beta)* | **classic**, wizard, tree; with the add-on also brute, flyer, yeti, shadow, and *(1.6.5)* glitch, diver, chrome, volt, miner, alien, cat | Which bot you get, everywhere it shows. See "Choose your bot". |
| low power mode *(beta)* | **off**, on | Halves what asking and the settings screen cost the app. In return the start-up takes half as long again, answers print at half speed and the admin log on the menu is hidden. |
| season *(beta, 1.5.4)* | **auto**, spring, summer, autumn, winter | Only with the Larp RAM Addon and the optional `living_weather.luau` installed: picks the season the weather script works to. The phone shows the change for three seconds and the season's fair sky blends in over about ten. Without those two scripts the setting does nothing. See "Optional: Living Weather". |
| overclock *(beta)* | **off**, on | Twice everything. Start-up, answers, consoles and lock-ons take half the time; a defrag block gives 2; the camera wipe and the lights-out last twice as long, and a reformat takes 2:30. The price: asking, the settings screen and the side hacks cost double, the defrag timer is halved, and the chip burns 1 processor and 1 memory every six seconds while the app is open (never below 25). Things that do not drain are unchanged. |
| language *(beta, 1.6.0)* | **english**, pt-br, espanol, francais, deutsch, italiano | Language for menus, prompts, chats, AI answers and the RAM add-on. Terminal commands stay in English. Spanish, French, German and Italian are machine translations, written without accents so every letter draws; corrections are welcome. |
| admin *(beta, 1.6.1)* | **off**, on | The admin jailbreak: the bot counts as grown to 150%, plain waits run twice as fast, and with the Larp RAM Addon the start-up is a star system. See "Admin jailbreak". |
| simple mode *(beta, 1.7.0)* | **off**, on | The menu as tiles with icons and plain names, and a timed shell run in place of every game. See "Simple mode". |
| reinstall *(beta, 1.6.0)* | **-** | Back to the first-time install page with everything as new. D-pad right once asks ("sure?") and shows a warning; right again does it. It wipes the hacks counted, the tech shop services (the bot's growth), the day's processor and memory and every setting, and stops a running exchange takeover or lights-out. Moving off the row or going back cancels. |

Bold is the default. Under the settings a good bot and an evil bot fight it out: twelve kinds
of round, three backdrops (city at night, server room, beach at sunset), and well over ten ways a
round can go. It is only there to be watched.

*(beta)* Watching is not free: while the settings screen is open it takes 1 off processor and
memory every second (every two in low power mode), never below 25. The button line at the
bottom goes after five seconds and the fight moves down into its room.

## Simple mode

*(beta, new in 1.7.0, needs `lib/larp_simple.luau`)* A second look for the app, for anyone who
wants the hacks without the console and without the games. Pick it on the first-time install
page (the `UI` line: `console` or `simple`) or switch it any time with `simple mode` in
`./config`.

![Simple mode: the menu of tiles, the lights tile picked, and a hack's shell run](media/simple-menu.jpg)

| | |
|---|---|
| ![The lights tile picked](media/simple-menu-lights.jpg) | ![The shell run that stands in for a game](media/simple-run.jpg) |

- **The menu is a page of square tiles**, three across, each with an icon and a short name:
  TRACKER, BRUTE, REFORMAT, DEFRAG, SHOP, HACK CAR, CAMERAS, PILOT, WIPE, LIGHTS, TOWERS, ASK,
  SETUP and so on. The bot stands at the top with the processor and memory bars.
- **Under the tiles** the picked one's title and one line on what it does, then the admin
  server log (when `admin log` is on), then the buttons.
- **D-pad moves** over the tiles in all four directions. **A or R1 opens** the picked one
  (D-pad right is a step here, not "open"). B goes back.
- **No games.** Where the console look starts a game (the tracker hack, the camera wipe, the
  lights, the towers, defrag), a shell run plays instead: the bot at work, a bar, a few lines
  of shell. It takes 8 seconds on a good signal, longer on a weak one, half with overclock;
  defrag takes 20 and gives 5 points of each. Then the hack goes through as if the game had
  been won. With the Larp RAM Addon 0.54 the live cameras' handshake locks by itself too.
- **Backing out of a shell run counts as a failed hack**, as leaving a game does.
- **Everything else is as it was:** what each hack costs, how long its effect lasts, the
  reformat's five minutes, the lock after two fails, the tech shops that refill the app, the
  start-up with the bot's own trick, the settings, the AI.
- All six languages. A tile this file does not know (a later add-on's) shows with a plug icon
  and its own label.

How far it has been tried: the tile page, the install page's `UI` line and a lights hack
through the shell run were seen in the game with nobody at the controls. Not yet played by
hand: every other tile's run, defrag's, and the cameras' handshake.

## First-time install

*(beta, 1.6.0)* The first time the app is opened it shows an install page, drawn as a shell
session: the session types itself out, then a small script opens in an editor. Until the
install is done the phone's tile wears an install picture, not the bot's.

- **The bot** stands on a stage at the top, moving about, so you choose it by its look. With
  its line picked, D-pad left / right flips through the bots.
- **The language** is the second line of the script. The page itself changes as you flip.
- *(1.6.1)* **The mode** is the third line: normal, or admin jailbreak. Picking the jailbreak
  lights a red warning, and the bot breaks out of its stage and has the run of the page.
  This line is there when `lib/larp_install_x.luau` is installed.
- *(1.7.0)* **The look** is the `UI` line: `console` (the terminal menu and the games) or
  `simple` (see "Simple mode"). This line is there when `lib/larp_simple.luau` is installed.
- A new install starts on the classic bot, English, the console look and normal mode.
- Under the editor a shell **preloads** the app's files (the language packs, the pictures, the
  add-on's link); the **RUN INSTALLATION** button is locked until that is through, and blinks
  once it is picked. D-pad right or R1 presses it.
- The install is a short log with a ring and a bar; its steps are the app's real loading, so
  the start-up after it has nothing left to fetch.
- Stay on the page for a minute and the bot, which has been growing all the while, takes the
  display and installs itself with what is chosen.

`reinstall` in `./config` brings the page back and wipes everything (see Settings).

## The server flood

*(beta)* Once a game day, a few seconds after the menu comes up, your servers flood. It is a
twenty-second scene and nothing else: it costs nothing and changes nothing.

- It starts on the menu itself. Water climbs from the bottom, the menu's lines let go, drop in
  and fade, and `$ wall "your servers are flooding"` types itself along the water's edge.
- The display becomes a sea in the shell's greens. Your bot comes in from the top: the classic
  bot swims for it, the wizard floats in a bubble and sends sparks into the dark, the tree
  floats, because wood does. The add-on's brute punches the sea, and its flyer stays over the
  water with a rescue ring on a line.
- Something large is under it. One of four, at random: sharks and a monster squid; a kraken and
  an anglerfish; a giant eel and jellyfish; a whale, a school of fish and a shark. They are built
  like the bot: a block of a body, eyes that follow you and blink, a mouth, limbs that wave.
- Then `$ sudo jesus_bot --fix-all`. He comes down a shaft of light, and one of four endings
  puts everything right: a flash, the plug pulled, the sea parted, or the water turned to wifi.
- Circle closes the app at any point. `server flood fix` in `./config` swaps the scene for a
  short note in the admin log.

## Choose your bot

*(beta)* `./config` → `bot` picks one of three, or one of fourteen with the Larp RAM Addon
installed (seven until 1.6.4). The choice shows everywhere: the menu, the
loading screen, the ask screen, the small logo beside log lines, the fighter under the settings,
and the app's tile on the phone's home screen (the tile changes once you close the app).

| Bot | Looks | Start-up trick |
|---|---|---|
| **classic** | Orange, with its leaf. Turns green when the car is clean or a hack is won. | None. |
| **wizard** | Blue, with a pointed hat (a leaf on its tip), a white beard and a staff whose light pulses. | One start-up in two it casts *haste*: sparks circle in, a bolt runs down the bar and the load is over in 3.5 seconds. It does not cast when the load is already short or the bot is worn right down. |
| **tree** | Green, with bark, branches and three leaves in the wind; now and then one falls. | It keeps a garden along the loading bar. At every start-up it walks ahead of the bar, bends and plants a seed, and everything planted before grows a stage: seed, sprout, sapling, tree. Up to five plants. The more that has grown, the less shell code the start-up loads and the sooner it reaches 100% (down to a little under half the time). Once a full tree stands, each AI answer costs 2 less. A new game session starts from bare ground. |

All three keep the warning colours: red when overheated, grey when low, yellow after a fail,
pale blue on weak signal.

*(beta, 1.5.0; the yeti and the shadow from add-on 0.45)* With `larp_ram_addon.luau` installed,
four more bots are on the same setting, after the tree. They live in the add-on; Larp Bot draws them wherever the bot shows, and each
has its own picture for the app's tile on the phone's home screen. They keep their own colour
in every mood (the classic bot, the wizard and the tree go grey when the app is worn down); a
worn-down brute or flyer is only a little dimmer. If the add-on is taken out, the bot shows as
the classic one until it is back.

| Bot | Looks | What it does |
|---|---|---|
| **brute** | Red and mean: a bristling mohawk, shoulder plates, a scar, gritted teeth, a studded belt, steam off its head. Its leaf is chewed and off to one side. | **Start-up:** it punches every block of the bar in, 40% sooner. *(0.48)* It speeds up as it goes: streaks off its back, a pace readout from x1.0 to x1.7, and the bar running hot from 75%. **Reformat:** every 20 seconds it throws a wrecking ball at a sector of the loading bar: the sector breaks out, the screen cracks, 3 seconds come off. Then it throws in a juiced battery, and the clock runs three times as fast while the work crosses that sector. **Flood:** it does not swim, it punches the sea. **Perk:** it gets a fifth back of any charge of 20 or more (a brute force is 60, not 75). |
| **flyer** | Yellow, with beating wings, goggles, a red scarf, and its leaf for a propeller. It never lands. | **Start-up:** a tailwind, 30% sooner, or 60% one time in three. **Reformat:** every 11 seconds a gust crosses the display and takes 6 seconds off. **Flood:** it stays over the water with a rescue ring on a line. **Perk:** air-cooled, it wins a point of processor and memory back every 30 seconds the menu is up. |
| **yeti** *(0.45, not yet played)* | White fur, horns of ice, a frosted belly, its leaf frozen stiff, snow coming down round it and its breath on the air. | **Start-up:** a cold start, 25% sooner, worn down or not. **Reformat:** the clock runs three tenths faster all the way, and every 15 seconds a cold snap takes 4 more seconds off. **Flood:** the sea freezes under it and it stands on the floe. **Perk:** cold-blooded: under half strength it wins 2 points back every 30 seconds the menu is up. |
| **shadow** *(0.45, not yet played)* | Dark violet and hooded, with no feet: it trails off into smoke, an after-image hangs behind it, and its lit eyes are the only light on it. Its leaf is a small cold flame. | **Start-up:** one time in three it "was already inside" and the load takes 2 seconds; otherwise 20% sooner. **Reformat:** every 12 seconds it eats 5 seconds of the clock (one time in five, 9). **Flood:** it lies on the water as a shadow does. **Perk:** it works unseen: three tenths of any charge under 20 comes back. |

*(beta, 1.6.5 with add-on 0.53, not yet played)* Seven more bots follow the shadow on the same
setting. They need `lib/larp_bots2.luau` beside the other `lib` files (the add-on's own file is
near the size a script may have, so they live in their own). Each has its own picture for the
app's tile. On the loading screen and at the aerial they stand as the classic bot does, in
their own colours. They pass the script checks and load in the game with no faults; their
perks and tricks have not been played through yet.

| Bot | Looks | What it does |
|---|---|---|
| **glitch** | Hot pink and never quite loaded: its colours pull apart, bands of it slide sideways, pixels come loose. | **Start-up:** it drops frames, 25% sooner, or 55% one time in three. **Reformat:** it skips 5 seconds every 13. **Perk:** one charge in four of 5 or more "never registered" and comes back whole. |
| **diver** | Teal, in a brass helmet, with a tank, flippers and bubbles. Its leaf is seaweed. | **Start-up:** it goes under the loader, 30% sooner. **Reformat:** a current takes 4 seconds off every 14. **Perk:** worn down under 30 it opens its reserve tank: 3 points every 30 seconds. |
| **chrome** | Polished steel, a visor with a red light sweeping it, an aerial. | **Start-up:** it skips the self test, 35% sooner. **Reformat:** no events; the clock runs four tenths faster all the way. **Perk:** a tenth of every charge of 5 or more comes back. |
| **volt** | Electric blue, an arc between two prongs on its head, sparks off its sides. | **Start-up:** one time in two it is struck by lightning and the load takes half the time; otherwise a static start, 15% sooner. **Reformat:** a bolt takes 3 seconds off every 9. **Perk:** 4 points every minute. |
| **miner** | Sand yellow, a hard hat with a lamp, a pick it swings. | **Start-up:** it tunnels under, 30% sooner. **Reformat:** every 14 seconds it strikes a vein: 5 seconds off, or 10 one time in six. **Perk:** it digs up 2 points every 45 seconds. |
| **alien** | Lime green, three eyes, two feelers, riding a saucer. | **Start-up:** one time in four it warps in and the load takes 2 seconds; otherwise it drifts in, 20% sooner. **Reformat:** every 16 seconds it lifts a sector out, 6 seconds off. **Perk:** under 25 the mothership sends 4 points every 30 seconds. |
| **cat** | Coral, with ears, whiskers, a bell and a tail that never keeps still. | **Start-up:** it lands on its feet, 28% sooner. **Reformat:** it pounces on the bar every 10 seconds, 4 off. **Perk:** nine lives: under 10, once in five minutes, it is back with 25 more. |

## Cameras and lights

*(beta)* Three side hacks on the menu. Each costs 15 processor and 15 memory to start and is one
game, the same as a tracker hack.

- **`./cctv --wipe`** needs a store with cameras within 150 m. Win and for three minutes the bot
  keeps clearing, twice a second, what witnesses and cameras have on you. **Honest status:** the
  first version of this did not stop the police getting a description in play. This version
  uses a different, stronger method that has not been tried in play yet. Treat it as an
  experiment.
- **`./lights --kill`** *(new in 1.6.2)* is a blackout for the block. Win and for a minute and
  a half every street lamp, sign and lit fixture within 150 m of where you tripped it gives no
  light; the far skyline and lit windows stay, so it reads as one block without power, not a
  dead city. Walk out of the block and the light comes back over the next 70 m; walk back in
  and it goes again. At the end, on a reload and when the script is unloaded everything is put
  back. Car headlights are left alone (the earlier car search could close the game and is
  gone). **How far it has been tried:** run by a script at night on VODKA 0.8.1: dark inside,
  half-lit on the edge, lit outside, dark again on the way back, lights back at the end. Not
  yet played by hand, and not looked at indoors.
- **`./towers --scramble`** *(new in 1.6.3)* only starts while you have at least one star. Win
  and the console shows the bot hopping from one police mast to the next; each mast it lands
  on comes down and a star goes with it. Five seconds in, your stars are cleared together with
  the witnesses, the radio description and the crime record, and they are kept clear for twenty
  seconds so units already on the way lose the call. Then it cools down for five minutes.
  **How far it has been tried:** run by a script at three stars on VODKA 0.8.1: the animation
  played and the stars went from 3 to 0 and stayed there. Not yet played by hand, and not tried
  in a chase with police close by.

All three show the seconds left on their menu line and need a cool-down before the next use.

## Live cameras

*(beta, in the Larp RAM Addon from 0.38)* `./cctv --connect` gets you into a shop's own security
cameras and shows them live, full screen.

- **Which shops.** It scans for buildings whose cameras the game has loaded, and lists them by
  their real names (Fleeca, Lombank, the gun shops and so on) with the distance. With one
  building in range it goes straight in. Each shop shows only its own cameras.
- **Any shop on the map.** Set a marker on a shop on the map and it is added at the top of the
  list as `map`, at any distance. The bot loads that area for the feed (the rooms, the
  textures, the people in them) and lets it go again when you leave `./cctv` or put the phone
  away.
- **Getting in.** A handshake game: stop the moving mark inside the window, twice. Three
  misses and the line drops. Then a loading scene in which your bot deals with a star. For a
  far shop the scene runs longer and shows what is being loaded.
- **The loading scene** *(0.45, not yet played)*. Each bot has ten moves of its own (five
  until 0.45), picked at random. What becomes of the star is drawn by lot too: blown to
  sparks, broken into small stars that bounce, fireworks, melted to a puddle, turned into the
  bot's own kind of thing that drifts off (bits, runes, leaves, rubble, feathers, snow,
  wisps), or gone as a shooting star. So is the scenery (mountains, a skyline, pines, a moon
  and clouds, or open sky; each bot gets its own favourite more often, with its own weather in
  the air) and who is watching: nobody, a bird, a cat, or a small bot that cheers. Each bot
  also reaches a far shop in its own words, with its own aerial.
- **Tuning** *(0.45, not yet played)*. Before a building's first feed, every camera is checked
  under the covered screen: is its picture inside a room? A camera that is not gets moved, a
  little at a time, until it is; one that no place within 2.2 m puts in a room is left out of
  the list. What is found is kept, so this happens once for each building.
- **In the feed.** D-pad left and right change camera, the right stick looks around, R1 zooms,
  D-pad up is night vision, D-pad down keeps the aim you have set for that camera, B
  disconnects. Your character stands frozen while a feed is up.
- **Cost.** *(0.45)* 15 processor and 15 memory for a building in range, 20 for a far one, 30
  for one reached through the map; twice that while overclocked. 10 for a failed handshake.

**Honest status.**

- Tried in play on one PC at a handful of shops: banks, gun shops and small stores near the
  player, and shops marked on the map from about 250 m to 2.8 km away.
- **Some far shops are reached with a trick.** The game makes a shop's camera list only while a
  character is standing at the shop. When a marked shop gives no list from where you are, your
  character is taken there, hidden, frozen and unhurtable, for a few seconds under a dark
  "ACQUIRING SIGNAL" screen as the feed opens, and is put back exactly where they stood. If the
  game is closed in that moment, the add-on puts them back at the next start. This only happens
  on foot; from a vehicle such a shop reports "can only be reached on foot".
- **A few cameras looked wrong** up to 0.44: black or missing surfaces at one or two cameras of
  a shop, while its other cameras were fine. The cause was found in play: the game drew those
  pictures from outside any room. 0.43 moved one such camera into its room in front of the
  player and its picture came right; 0.45 does that for every camera before the first feed
  (see "Tuning") and leaves out a camera it cannot place. 0.45's version has not been played
  yet. D-pad down still keeps an aim you set yourself.
- A place with no cameras of its own (a bar, some small shops) is not listed.
- Not checked: what the people around your character do while you are away for those seconds.

## Autopilot

*(beta, new in 1.6.4, needs the Larp RAM Addon and `lib/larp_pilot.luau`)* While you fly a plane
or a helicopter, `./pilot --engage` opens a small screen with the aircraft's heading, height
and speed, and these rows:

| Row | What the bot does |
|---|---|
| hold course | Keeps the heading and height you had when you picked it. |
| fly to marker | Flies to your map marker at the height you had. About 400 m from it, it eases into a circle. Set a marker first. |
| circle here | Leans into one wide, steady circle from where you are, rising and falling slowly by about 25 m. |
| leave the seat (cockpit) | See below. |
| leave the seat (farther back) | See below. |
| disengage | Gives the aircraft back. |

- **Any push on the flight stick or throttle gives the aircraft back at once.** The stick is
  not read while this screen is open, because the same stick moves the rows.
- It never asks for less than 60 m above the ground in a plane, 30 m in a helicopter.
- **Leaving the seat.** In a plane with a cabin, the bot first flies straight until the wings
  are level (up to about 25 seconds from a steep turn; the screen says "levelling off"), then
  a bot pilot takes the seat and you are stood inside. "Back to the controls" seats you again
  and your circle or marker route carries on. If you end up outside the plane you are put
  back in the seat.
- **Which planes.** Tried by script on game build 1.0.2.1: the airliner (model `jet`) flies on
  while you stand at the cockpit or farther back among the seats; the `nimbus` flies on with
  you at the front. In `jet2` and the `shamal` the floor does not hold a person while the
  plane moves, so the plane is **held still in the air** while you are out of the seat. Small
  planes (`dodo`, `duster`, `lazer`, `mammatus`) have no cabin and the screen says so. A plane
  not in this list is tried flying on, and is held still for the rest of the session if it
  loses you.
- **How far it has been tried.** Hold course, fly to marker, circle and the stick hand-back
  were flown by hand in an earlier form. The versions in this release, and all of leaving the
  seat, were flown by a script with nobody at the controls, standing still: **walking about
  the cabin has not been tried**, and neither have helicopters.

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
- *(beta, add-on 0.45 with Larp Bot 1.5.1, not yet played)* A grown bot shows it, whichever bot
  it is. At 125%: a lit power cell on its chest and one thing of its own (a second leaf for
  the classic, a spell book for the wizard, a flower for the tree, spikes for the brute, tail
  feathers for the flyer, icicles for the yeti, wisps for the shadow). At 150%: two sparks in
  orbit round it. At 200%: four sparks, a glow, and a crown or a halo of gold.

## Hack car

![The HACK CAR line above the game's Clone Key and Smash Window lines](media/hack-car.jpg)

From 125% the bot can take a car in one go: the tracker is killed (if there is one) and the key
is cloned, so the car unlocks, counts as yours and starts without hot-wiring.

- **On foot:** stand at the door of a locked car. A `HACK CAR` line with the Larp Bot icon shows
  above the game's own Clone Key and Smash Window lines. Press **D-pad left** (left arrow on a
  keyboard). *(beta, 1.5.4)* Your character takes the phone out, the app runs a short console
  that ends in ACCESS GRANTED, and then the car unlocks. Seen in play.
- **In the car:** run `./autohack` from the menu.
- *(beta)* It costs 50 processor and 50 memory each time, and runs whenever the app holds that
  much. (Up to 1.3.0 it was once per game day and blocked the tech shop that day.)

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
- *(beta)* A reformat can be hurried. Overclock halves it. The wizard casts haste every 12
  seconds and takes 6 seconds off; the tree puts out a leaf every 15 seconds and takes 3 off,
  up to 8 with a grown garden. It works with the app closed too. The add-on's brute and
  flyer have their own ways (see "Choose your bot").
- They start at a maximum of 100% and can grow to 200% (see "The bot grows").
- Out of town the signal is weaker and everything runs a little slower.
- *(beta)* The menu's `net` line names the link: 5G UC at four bars in the city, then 5G, LTE
  and E as the bars drop. Fewer bars is a slower link, as before.
- *(beta)* At a quarter or less the bot on the loading screen hauls a weight along the bar.
- *(beta)* **Overclock** (`./config`) runs everything twice as fast and makes everything that
  drains cost twice as much. See "Settings".

## Controls

Buttons are named for a PlayStation pad. The app shows the buttons on screen too. If the tile
is missing from the phone, F7 on the keyboard opens the app.

**Menu**

- D-pad up / down: move between commands
- D-pad right or R1: run the selected command
- Circle: go back / close the app
- *(beta)* D-pad left: back a page on the ask screens. On the menu it does nothing; Circle closes the app.
- *(beta)* The D-pad pictures in the app are a dim green cross with the arm to press lit.

**On foot, at a locked car** (bot at 125% or more)

- D-pad left: hack car

A hack is one game, drawn at random: the frequency match, an AI crack or *(beta)* camera tag.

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

**Camera tag** *(beta)*

- Twelve camera feeds. The suspect, the one carrying a bag, hops from feed to feed.
- D-pad: move to a feed. R1: tag it. Three tags win. Two wrong tags or 30 seconds lose.

**Defrag** *(beta: new game)*

- The whole display is a wall of green blocks with one block missing. The wall is a different
  size every pass, from a few big blocks to many small ones, and some blocks are nearly as dark
  as the hole.
- D-pad: move. R1: pick. Circle: stop.
- Each block found gives back 1 processor and 1 memory (2 with overclock). A run is four or
  five passes. A wrong block or 15 seconds without a pick ends the run and you keep what you
  won.

**Ask the AI**

- D-pad up / down: pick a question
- R1 or D-pad right: ask, and again to clear the answer
- Circle: back

**Settings**

- D-pad up / down: pick a setting
- D-pad left / right: change it
- Circle: back

## Performance

**Measured (1.6.3, 2026-12-19):** one still scene on VODKA 0.8.1, app closed, a few minutes
each way. With Larp Bot, the add-on and Living Weather loaded the game ran at 32.4 frames a
second with no hitches; with no scripts at all it ran at 32.0 with none. So closed, the app
costs nothing that this could measure. With the app open, and while moving through the city,
it has not been measured; the list below says where a cost would come from.

- **While the app is closed** the script only keeps its timers. The one extra is the hack car
  prompt: once the bot has grown to 125%, it checks for a locked car door near you about five
  times a second while you are on foot. If you want that gone, turn `hack car prompt` off.
- **While the app is open** it draws its screen every frame, up to a few hundred small pieces
  (each letter and each box is one). The busiest screens are the menu with the log on, the ask
  screen with the big bot, and the settings screen with the fight. On a machine that is already
  short on frame rate, turn `admin log` off and stay out of `./config` longer than you need.
- **VISE limits.** VISE 0.6.2 stops a script that does too much in one step and gives each
  script a fixed amount of memory. Larp Bot stayed inside both in play. Running many heavy
  scripts side by side is where you would see trouble first, and `vise.log` will say so.
- **When the app's own memory is low** it drops the extras by itself (no log, a plain loading
  mascot, no ask answers), so a worn-down bot is also the lightest one.

## Leonida Exchange (optional)

[Leonida Exchange](https://github.com/Geovannisz/leonida-exchange) is a separate stock market
mod by Geovannisz. **Larp Bot does not need it**, does not include any of its files, and is not
affiliated with or endorsed by its author. Everything described above works without it.

> **Latest Leonida Exchange version it works with: 1.3.3** (Larp Bot 1.8.2, checked in the game on
> VISE 0.9.8 on 2026-12-23, and 1.8.1 on VISE 0.6.2 the same day). There is a patch for 1.1.1 as well.

If it happens to be installed, Larp Bot notices and adds a little:

- The ask screen reads the exchange's shop list for finer answers, adds a "where do i fuel
  up?" question, and adds a stock tip.
- `./takeover` appears on the menu **only** when the running exchange script offers a function
  named `leonida.autopilot` to other scripts. The exchange as its author releases it does not
  offer that, so with the stock release you will not see this command. When it is on, the bot
  places and closes exchange orders by itself using the `takeover stake` share of your in-game
  money. In-game money can be lost as well as made.
- *(1.8.0)* the patch in `extras/exchange-takeover` adds that function to the exchange you have.
  Then BuckMe stays under its story limit, over which cash machines stop paying. *(1.8.2)* On
  VISE 0.9.7 and newer the money goes through the game's own bank, as VISE's guide asks for; on older
  versions see "Known problem" on the extra's page. Money
  over the limit waits in the exchange. A tap of D-pad down shows a third row under BuckMe and
  cash: the bot, what the exchange holds for you, and a ring that fills towards $50 million,
  where the bot stops. Steps and details:
  [`extras/exchange-takeover`](extras/exchange-takeover/README.md).

Please do not ask the Leonida Exchange author for help with anything Larp Bot does.

## Optional: Living Weather

*(beta, 1.5.4)* `living_weather.luau` is a small separate script on this page. Larp Bot does not
need it, and it works without Larp Bot.

- It leaves the game's own weather cycle in charge. Only when the sky has been the same for a
  long stretch of game time does it blend in a spell that fits the hour (morning mist, passing
  cloud, an afternoon shower or thunderstorm), hold it for a few game hours and blend the
  game's weather back. Only the game's own weather types are used, always as a slow blend.
- It stays out of the story's way: nothing starts while another script holds the weather or a
  cutscene plays.
- **Seasons.** It keeps a season (spring, summer, autumn, winter) that decides which spells
  are likely, and turns it over every seven game days. With Larp Bot and the add-on installed,
  the `season` setting in `./config` picks one.
- What a season does not do: trees, ground, snow and temperature are the game's and stay as
  they are.
- Status: it loads in the game and has run through several play sessions; the seasons are new
  and have hardly been played.

Messages go to `vise.log` with the tag `[weather]`.

## Larp RAM Addon

*(beta)* VISE loads a script only up to 262,144 bytes, and Larp Bot has reached that. So new
things now go into a second script, `larp_ram_addon.luau`, that plugs into Larp Bot:

- Larp Bot asks the add-on what commands it has and shows them on its own menu, above
  `./cctv --wipe`. A command can answer with a one-line note or open a screen of its own, which
  Larp Bot draws on the phone from what the add-on describes.
- It has two commands: `./ram --addon`, a small screen that shows the link works, and from
  0.38 `./cctv --connect`, the live camera feeds (see "Live cameras").
- From version 0.2 (with Larp Bot 1.5.0) it also holds bots: the brute and the flyer, picked in
  `./config` like the built-in ones, with their own tile pictures, start-up and reformat
  tricks, flood scenes and perks. See "Choose your bot".
- It is optional. Without it Larp Bot is exactly as before; without Larp Bot it does nothing.
- For modders: the calls are written out at the top of `larp_ram_addon.luau`. Add a command by
  adding an entry to its `COMMANDS` list, a bot by adding one to `BOTS`.
- Status: the menu command and its screen work in play. The bots load, can be picked in
  `./config` and show on the menu and the phone's tile; their reformat tricks, flood scenes
  and perks have not been tried in play yet.
- Versions 0.3 and 0.4 fix the bots' colours. The brute and the flyer now always wear their
  own red and yellow, a little dimmer when the app is worn down, where the other bots go grey.
  Seen in play on the menu and the loading screen.
- Version 0.52 (with Larp Bot 1.6.4): it loads the optional `lib/larp_pilot.luau` and shows
  its `./pilot --engage` (see "Autopilot"). `./cctv --connect` now says at once, in a vehicle,
  that a marked shop cannot be reached from a car.
- Version 0.54 (with Larp Bot 1.7.0): in Larp Bot's simple mode the live cameras' handshake
  locks by itself.
- Version 0.53 (with Larp Bot 1.6.5): seven more bots (glitch, diver, chrome, volt, miner,
  alien, cat), kept in `lib/larp_bots2.luau`. The add-on's self test draws each of them and
  finds no faults; they have not been played through yet.
- Version 0.51 (with Larp Bot 1.6.2): fixes from a code review. Unloading the add-on while a
  camera feed is up now puts the camera and the player back; the flyer's and yeti's perks keep
  working after Larp Bot is reloaded.
- Version 0.50 (with Larp Bot 1.6.1): it draws the admin jailbreak's star-system start-up.
- Version 0.49 (with Larp Bot 1.6.0): its words come from the language files, so it follows
  the `language` setting.
- Versions 0.47 and 0.48 (with Larp Bot 1.5.4): the `season` setting is passed on to the
  optional weather script, with a three-second panel on the phone when it changes; the
  brute's start-up shows its speed.
- Version 0.46: only a building's own cameras are shown. 0.45 and earlier made cameras up
  for a place where none was found, and on a new install that was every place, because the
  add-on had not yet learned which of a building's fixtures are its cameras. It now knows
  from the start, and a place with no camera of its own says so and costs nothing. In the
  fight under `./config` (with Larp Bot 1.5.2) the brute, the flyer, the yeti and the shadow
  each have their own head, face and weapon.
- Version 0.45: the yeti and the shadow; ten loading-scene moves a bot with six ends for the
  star, scenery and watchers; the looks of a grown bot; camera tuning before a building's
  first feed; new prices for `./cctv --connect`. It also runs a self test once for each
  version, off screen in the first seconds of a session: every loading scene and every bot
  call is run through, and one line in `vise.log` (`[larp-ram] self test ...`) says how it
  went. Code that is no longer used (an older loading scene) is gone from the file.
- Version 0.39 waits for a far shop's room, and for the first camera's own view, to load
  before its first feed opens.
- Version 0.38 adds `./cctv --connect`. The add-on keeps the camera aims you save, and the
  kind of fixture it found the cameras under, in VISE's script storage.

## Requirements

- Game build **1.0.2.1**, single-player.
- [VISE](https://github.com/letilav0/VISE) script extender, with its
  `scripts/lib` folder in place (the `ui_kit` files and `ui_kit_atlas.png` ship with VISE).
  **Latest version it works with: 0.9.8** (checked in the game on 2026-12-23). It was made with 0.6.2,
  which still works. On 0.9.8 put `frame_gen_compat = off` under `[vise]` in `vise.ini`: it was
  checked that way, and with the new default the camera readout may not show.

## Admin jailbreak

*(beta, 1.6.1)* A mode for those who want the bot without its limits. Pick it on the
first-time install page, or turn `admin` on under `./config`. It is off on a new install.

- **150%.** The bot counts as grown to 150% from the start (more, once your own bot has grown
  past that), and processor and memory are filled to that once each time the game is started.
- **Timers twice as fast.** Every plain wait runs at double speed: the cooling and reformat
  lock, the side tools' cooling, and defrag's pauses. Real loading is as it was.
- **A star system for a start-up** *(needs the Larp RAM Addon 0.50)*: in place of the boot
  log, one of ten systems (spirals, a ring galaxy, a black hole, binary suns, a nebula, a
  pulsar and more) with one of ten loading bars, both drawn by lot, and the bot in a space
  helmet holding on to the bar. Without the add-on the start-up is a bare four seconds.
- `reinstall` turns it off again with everything else.

## Install

1. Copy `tracker_hack.luau` and the `tracker_hack` folder (it holds the bots' pictures) into VISE's `scripts` folder.
2. Copy **all** the files in `lib/` (`larp_install.luau`, `larp_install_x.luau`, `larp_lang.luau`, the `larp_lang_*.luau` language files, from 1.6.4 `larp_pilot.luau`, the autopilot, from 1.6.5 `larp_bots2.luau`, the seven new bots, from 1.7.0 `larp_simple.luau`, the simple mode, and from 1.8.0 `lx_autopilot.luau`, the bot's exchange trading) into VISE's `scripts/lib` folder. *(1.6.0)* This step is needed: without these files the app does not load.
3. *(beta, optional)* Copy `larp_ram_addon.luau` into VISE's `scripts` folder too. See "Larp RAM Addon".
   *(optional)* Copy `living_weather.luau` there as well, for the weather and the `season` setting.
4. *(1.8.0, optional, for Leonida Exchange 1.3.3 or 1.1.1)* Copy `exchange_hud.luau` and the `exchange_hud` folder into `scripts` as well, and apply the patch for your version in [`extras/exchange-takeover`](extras/exchange-takeover/README.md) to your copy of the exchange.
5. Start the game. The scripts load once you are in the world.

The release zip is laid out this way already: unzip it into the `scripts` folder and steps 1 to 3 are done.

## Translations

Larp Bot and Larp RAM Addon load their strings from `scripts/lib/larp_lang.luau`, with English (`larp_lang_en.luau`), Brazilian Portuguese (`larp_lang_pt_br.luau`), Spanish (`_es`), French (`_fr`), German (`_de`) and Italian (`_it`) included. The last four are machine translations and have not been read by a native speaker. Switch language at any time under `./config` → `language`.

To add a new language:

1. Copy `lib/larp_lang_en.luau` to `lib/larp_lang_<code>.luau` and translate its values.
2. Keep strings in plain ASCII (codes 32–126) so every glyph renders in VISE's font atlas and byte-sliced animations (cipher / typewriter).
3. Keep `"<you> "` and `"larpbot: "` prefixes in `chats` (they are stripped to draw the bot logo) and keep format placeholders (`%s`, `%d`, `{u}`, `{a}`, `{h}`) in the same order.
4. Register the code and display name in `CODES` and `NAMES` in `lib/larp_lang.luau`.

Messages go to `vise.log` with the tag `[tracker-hack]`. The app keeps its counters (hacks,
fails, processor and memory, tech shop services, the settings, the day of the last server
flood) in VISE's
script storage.

## Known issues

**Fixed, and when each came in**

| Problem | Came in with | Fixed in |
|---|---|---|
| The game could close during `./lights --kill` (the search for nearby cars faulted inside the game) | 1.3.0 beta | 1.6.2 beta: the car search is gone |
| `./lights --kill` left street lamps on (only the far city lights went out) | 1.3.0 beta | 1.6.2 beta: a blackout for the block |
| A hack-car request made just before opening the app fired later, on an old car | 1.5.4 beta | 1.6.2 beta |
| Add-on: unloading it during a camera feed left the camera and the player held | add-on 0.38 | add-on 0.51 (with 1.6.2 beta) |
| A long line ran off the display, or was cut: an error on the menu, a long shop name over its distance in the camera list | as long as the app has drawn on the phone | 1.6.4 beta: lines are made smaller to fit, then wrapped; a name stops short of the distance beside it |
| `./cctv --connect` to a marked shop from a car gave a message that did not name the car as the reason | add-on 0.38 | add-on 0.52 (with 1.6.4 beta): said at once |
| Stalls of 4 to 7 seconds with the experimental exchange takeover hook | never in a release (own scripted copies only) | 2026-12-19, before the hook was published in `extras/exchange-takeover` |

**Open**

- *(beta)* New in 1.6.4: the fitting of long lines was seen once on the phone and then changed
  (a menu error was still cut; it now wraps). A wrapped line may sit close to the line under
  it on a full screen. `./pilot --engage`: see "How far it has been tried" under "Autopilot".
  After "back to the controls" the bot pilot is put out of the plane, not removed: it may be
  seen falling.
- *(beta)* New in 1.6.1: the admin jailbreak was played on the install page and with its star
  system; its 150% and doubled timers are new and were not checked one by one.
- *(beta)* New in 1.6.0: the install page and the `reinstall` setting were both seen in play.
  Spanish, French, German and Italian have not been seen in the game: some words may run
  long for their place. Scripts other than Latin (Russian, Chinese, Japanese and so on)
  cannot be drawn by the app's text yet.
- *(beta)* The game draws a fixed number of pieces a frame for all scripts together, and
  every letter is one. The install page is kept under it; with several other VISE scripts
  drawing at once its last lines could go missing.
- *(beta)* New in 1.5.4 and hardly played: the `season` setting and the seasons of the weather
  script, and the brute's new start-up. The phone-in-hand hack car was seen in play.
- *(beta, fixed in add-on 0.46)* Add-on 0.45 and earlier, on a new install, did not use a
  shop's own cameras: it hung made-up ones ("floor", "front", "side") in the building
  instead. Seen in play at a food mart, where two such cameras were listed. 0.46 passed the
  self test in the game; its camera list at that shop has not been looked at again yet.
- *(beta)* `./cctv --connect` is new and has been played at a handful of shops only. See the
  honest status under "Live cameras": some far shops are read by moving your hidden character
  there for a few seconds.
- *(beta)* New in add-on 0.45 and hardly played: the yeti and the shadow (one yeti loading
  scene was played, and the tuning ran once, at a shop with two cameras), the five new
  loading-scene moves for each bot with the new ends, scenery and watchers, the looks of a
  grown bot, and the camera tuning. All of it passed the add-on's own self test in the game
  (seventy moves and every bot call run through with no fault), which shows the code runs,
  not how it looks.
- *(beta)* Camera tuning (0.45) leaves a camera out when no place within 2.2 m of it is inside
  a room, so a shop can list one camera fewer than it has. On a first visit the tuning adds a
  few seconds under the "ACQUIRING SIGNAL" screen.
- *(beta)* `./cctv --wipe` has not yet been shown to keep your description from the police,
  and the new `./lights --kill` blackout (1.6.2) has been run by a script, not yet played by
  hand. See "Cameras and lights".
- *(beta)* New in 1.5.0: the add-on's brute and flyer. Seen in play: both load, can be picked,
  and show on the menu and the phone's tile. Not yet tried: the wrecking ball and the juiced
  battery, the flyer's gusts, both bots in the flood, and the two perks.
- *(beta)* The server flood (1.4.0) has been played through and looked right; its newest
  opening on the real menu and the three bots' own ways into the water are a day old.
- *(beta)* New in 1.3.1 and 1.3.2 and not yet looked over on screen: the overclock bolt, the
  hurried reformat, the new prices for brute force and hack car, D-pad left as back, and the
  green D-pad pictures.
- *(beta)* New in 1.3.0 and not yet looked over on screen: overclock, the camera tag game, the
  new defrag wall, the tree's garden and the wizard's haste spell. The hack games were restyled
  as shell windows, and their written how-to lines were taken out; the button prompts stay.
- *(beta)* After a change of bot the picture on the `HACK CAR` door line stays the old one until
  the next game start.
- Checked with a PlayStation-style pad only. Other pads and the keyboard have not been checked.
- Until the app has seen R1 pressed once it does not trust that button, so the very first hack
  is always the frequency match. After one R1 press it is the games described above.
- The phone's own button words (Reminders, Select) at the bottom right of the screen.
  *(beta)* On a build where VISE can change game text (its `vise.log` says
  `VISE::_SET_TEXT_LABEL ... ready`), the app blanks them while it is open and gives them back
  when it closes. As of 1.4.0 the words go but the key pictures beside them stay: the game's text system
  has refused an empty text so far. On a build where larp
  holds the text itself, hiding them needs a small change on the runner's side: see
  `extras/hide-phone-hints`. If they still show, the `screen key panel` setting covers them.
- On the first star the car stays marked as known to the police. That is how the game builds a
  wanted record, and no script call was found that clears it.
- Hack car has been played a little: the on-foot line and the door unlock worked on the cars
  tried. On a car whose model has no front door handle part, the line is placed by estimate and
  may sit a little off. D-pad left may also do whatever the game gives it on foot.
- The chats, the growth steps, the defrag game and the single random game per hack have had
  little play. The reformat, brute-force and lock-out screens have had less play than the hack
  itself. The tech shop route has been played once and worked.
- New in 1.2.0 and lightly played: the scrolling menu, the admin log window, the settings and
  the ask screen were used in one play session and worked. On the ask screen, "best score" and
  "anything hidden" answered in play (the first with the exchange's shop list present, the
  second from the game's list). The answers that use only the game's list for a score, a cash
  machine, a pawn shop or a tech shop pass the script checks but have not been played yet, and
  some kinds of place may come back as "none". The fight, the full-display layout and the
  changing mascots were added at the end and have not been looked over on screen yet.
- This version also carries a round of fixes from a read-through of the code (hack car guards,
  tech shop counting, the code-crack hint count and others). They pass the script checks but have
  not been played yet.
- *(beta)* The retired games (snake, sync and sums) are gone from the file.
- Other game builds are not supported.

## Credits

- Made by Theos Hachi.
- The multilingual layer (`lib/larp_lang.luau`, the catalogs) and the Brazilian Portuguese
  translation are by [silviohmartins](https://github.com/silviohmartins).
- [VISE](https://github.com/letilav0/VISE) (MIT) for the script extender, the phone app API and
  the UI kit.
- [Leonida Exchange](https://github.com/Geovannisz/leonida-exchange) by Geovannisz (MIT) is a
  separate, optional mod that Larp Bot can talk to. Its files are not included here; the optional
  patch in `extras/exchange-takeover` quotes the lines it changes.
- Native call forms were read from scripts decompiled with OpenRage.

This mod contains no game files and no code from the game. It is not affiliated with or endorsed
by Rockstar Games or Take-Two Interactive.

## Licence

MIT, see `LICENSE`. The patch in `extras/hide-phone-hints` changes larp and is offered under
larp's licence, GPL-3.0-or-later.
