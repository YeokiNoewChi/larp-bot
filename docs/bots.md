# The bots

[Back to the main page](../README.md)

![All fourteen bots](../media/bots14.png)

Pick your bot on the install page, or later with `bot` in `./config`. It shows everywhere: the menu, the
loading screen, the ask screen, the fight under the settings and the app's tile on your phone. The tile
changes once you close the app. With [Leonida Exchange](guide.md#leonida-exchange), the money row shows your bot too, with a
ring in its colour.

Three bots are in the app. The other eleven come with the Larp RAM Addon, `larp_ram_addon.luau`, which is in the
same download. If you take the add-on out, its bots show as the classic one until it is back.

**Three things differ from bot to bot:**

- **Start-up:** how it gets through the loading screen.
- **Reformat:** how it shortens the five-minute wait after `mkfs.ram --cool`.
- **Perk:** what it saves or wins back while you use the app.

## In the app

| Bot | Looks | What it does |
|---|---|---|
| **classic** | Orange, with a leaf. Turns green when the car is clean or a hack is won. | No tricks. |
| **wizard** | Blue, with a pointed hat, a white beard and a glowing staff. | **Start-up:** every other time it casts *haste* and the load is over in 3.5 seconds. It does not cast when the load is already short or the bot is worn right down. **Reformat:** haste every 12 seconds takes 6 seconds off. |
| **tree** | Green, with bark, branches and three leaves in the wind. | **Start-up:** it plants a seed along the loading bar each time, and up to five plants grow from seed to tree. The more has grown, the faster the load, down to a little under half the time. A new game session starts from bare ground. **Reformat:** a leaf every 15 seconds takes 3 seconds off, up to 8 with a grown garden. **Perk:** once a full tree stands, each AI answer costs 2 less. |

These three show the app's state in their colour: red when overheated, grey when low, yellow after a fail and
pale blue on a weak signal. The add-on's bots keep their own colours.

## With the add-on

| Bot | Looks | What it does |
|---|---|---|
| **brute** | Red and mean: a mohawk, shoulder plates, a scar and a studded belt. | **Start-up:** punches the bar in, 40% sooner. **Reformat:** a wrecking ball every 20 seconds takes 3 seconds off, then a juiced battery runs the clock three times as fast across that part. **Perk:** gets a fifth back of any charge of 20 or more, so a brute force costs 60, not 75. |
| **flyer** | Yellow, with beating wings, goggles and a red scarf. It never lands. | **Start-up:** 30% sooner, or 60% one time in three. **Reformat:** a gust every 11 seconds takes 6 seconds off. **Perk:** wins back a point of processor and memory every 30 seconds the menu is up. |
| **yeti** | White fur, horns of ice and a frosted belly, with snow coming down round it. | **Start-up:** 25% sooner, worn down or not. **Reformat:** the clock runs three tenths faster, and a cold snap every 15 seconds takes 4 more seconds off. **Perk:** under half strength it wins back 2 points every 30 seconds the menu is up. |
| **shadow** | Dark violet and hooded, trailing off into smoke. | **Start-up:** one time in three the load takes 2 seconds; otherwise 20% sooner. **Reformat:** eats 5 seconds every 12, or 9 one time in five. **Perk:** three tenths of any charge under 20 comes back. |
| **glitch** | Hot pink and never quite loaded. | **Start-up:** 25% sooner, or 55% one time in three. **Reformat:** skips 5 seconds every 13. **Perk:** one in four charges of 5 or more comes back whole. |
| **diver** | Teal, with a brass helmet, a tank and flippers. | **Start-up:** 30% sooner. **Reformat:** a current takes 4 seconds off every 14. **Perk:** under 30 it opens a reserve tank, 3 points every 30 seconds. |
| **chrome** | Polished steel, with a red light sweeping its visor. | **Start-up:** 35% sooner. **Reformat:** the clock runs four tenths faster all the way. **Perk:** a tenth of every charge of 5 or more comes back. |
| **volt** | Electric blue, with an arc between two prongs on its head. | **Start-up:** half the time, one time in two; otherwise 15% sooner. **Reformat:** a bolt takes 3 seconds off every 9. **Perk:** 4 points every minute. |
| **miner** | Sand yellow, with a lamp on its hard hat and a pick. | **Start-up:** 30% sooner. **Reformat:** every 14 seconds it strikes a vein: 5 seconds off, or 10 one time in six. **Perk:** 2 points every 45 seconds. |
| **alien** | Lime green, with three eyes, riding a saucer. | **Start-up:** 2 seconds, one time in four; otherwise 20% sooner. **Reformat:** 6 seconds off every 16. **Perk:** under 25 the mothership sends 4 points every 30 seconds. |
| **cat** | Coral, with ears, whiskers, a bell and a restless tail. | **Start-up:** 28% sooner. **Reformat:** pounces on the bar every 10 seconds, 4 off. **Perk:** nine lives: under 10, once in five minutes, it comes back with 25 more. |

How much of this has been played is on [What has been tested](status.md#the-bots).

## A grown bot shows it

| Strength | What you see |
|---|---|
| 125% | A lit power cell on its chest and something of its own, such as a second leaf, a spell book or icicles |
| 150% | Two sparks in orbit round it |
| 200% | Four sparks, a glow, and a crown or a halo of gold |

When it is down to a quarter of its strength or less, the bot hauls a weight along the loading bar instead.
