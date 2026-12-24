# For developers and translators

[Back to the main page](../README.md)

## How the files fit together

| File | What it is |
|---|---|
| `tracker_hack.luau` | The app. It is at VISE's size limit of 262,144 bytes, so new things go elsewhere. |
| `larp_ram_addon.luau` | The Larp RAM Addon: live cameras, autopilot link and more bots. Optional. |
| `lib/larp_lang*.luau` | The language system and one file for each language |
| `lib/larp_install.luau`, `larp_install_x.luau` | The install page, and its admin jailbreak line |
| `lib/larp_simple.luau` | Simple mode |
| `lib/larp_pilot.luau` | The autopilot |
| `lib/larp_bots2.luau` | Seven of the add-on's bots |
| `lib/lx_autopilot.luau` | The bot's exchange trading |
| `exchange_hud.luau` | The money row under BuckMe and cash |
| `living_weather.luau` | Living Weather, a separate script |

Messages go to `vise.log`, tagged `[tracker-hack]`, `[larp-ram]`, `[exchange-hud]` or `[weather]`. Settings, growth and the app's other
counters are kept in VISE's script storage.

Larp Bot shows `./takeover` only when a running exchange script offers a function named `leonida.autopilot` to other scripts. The
exchange as released does not; the patch in `extras/exchange-takeover` adds it.

## The add-on

The add-on plugs into Larp Bot. Larp Bot asks it which commands and bots it has, shows them on its own menu, and draws the screens the
add-on describes. Without the add-on, Larp Bot works as before; without Larp Bot, the add-on does nothing.

The calls are written out at the top of `larp_ram_addon.luau`. To add a command, add an entry to `COMMANDS`. To add a bot, add one
to `BOTS`. `./ram --addon` opens a small screen that shows the link works.

Once for each version, the add-on runs a self test off screen and writes one line to `vise.log`: `[larp-ram] self test ...`.

<details>
<summary>Add-on version history</summary>

| Version | With Larp Bot | What changed |
|---|---|---|
| 0.54 | 1.7.0 | In simple mode the live cameras' handshake locks by itself. |
| 0.53 | 1.6.5 | Seven more bots, in `lib/larp_bots2.luau`. |
| 0.52 | 1.6.4 | The autopilot. The live cameras say at once that a marked shop cannot be reached from a vehicle. |
| 0.51 | 1.6.2 | Unloading during a camera feed puts the camera and player back. The flyer's and yeti's perks keep working after Larp Bot is reloaded. |
| 0.50 | 1.6.1 | The admin jailbreak's star-system start-up. |
| 0.49 | 1.6.0 | Follows the `language` setting. |
| 0.47, 0.48 | 1.5.4 | Passes the `season` setting to Living Weather. The brute's start-up shows its speed. |
| 0.46 | 1.5.2 | Only a building's own cameras are listed. The brute, flyer, yeti and shadow have their own look in the settings fight. |
| 0.45 | 1.5.1 | The yeti and the shadow, new loading scenes, the looks of a grown bot, camera tuning, new prices and the self test. |
| 0.39 | | Waits for a far shop's room and first camera to load before the feed opens. |
| 0.38 | | The live cameras. |
| 0.3, 0.4 | | The brute and the flyer keep their own colours. |
| 0.2 | 1.5.0 | Bots: the brute and the flyer. |

</details>

## Adding a language

English, Brazilian Portuguese, Spanish, French, German and Italian are included. The last four are machine translations that no native
speaker has read yet, so corrections are very welcome.

1. Copy `lib/larp_lang_en.luau` to `lib/larp_lang_<code>.luau` and translate the values.
2. Use plain ASCII only (codes 32 to 126). The app's text and its typing effects cannot draw anything else.
3. In `chats`, keep the `"<you> "` and `"larpbot: "` prefixes. They are taken off to draw the bot's logo.
4. Keep placeholders (`%s`, `%d`, `{u}`, `{a}`, `{h}`) in the same order.
5. Add the code and its name to `CODES` and `NAMES` in `lib/larp_lang.luau`.
