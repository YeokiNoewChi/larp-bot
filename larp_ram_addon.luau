-- larp_ram_addon.luau  (VISE Luau script, game build 1.0.2.1, single-player)
-- Larp RAM Addon 0.48: more room for Larp Bot.
--
-- Larp Bot (tracker_hack.luau) is one script, and VISE loads a script only up
-- to 262,144 bytes. Larp Bot is at that limit. This second script is where new
-- things go from now on: Larp Bot (v114 / 1.5.0 beta or later) asks it what it
-- has and draws what it is told. Without Larp Bot this script does nothing;
-- without this script Larp Bot is exactly as before (a bot chosen from here
-- shows as the classic one until this script is back).
--
-- What is in here:
--   ./ram --addon   a menu command with a status screen
--   ./pilot --engage   (0.52) the bot flies the plane or helicopter you are flying:
--                   hold course, fly to the map marker (then circle), circle here.
--                   Any push on the flying controls takes it back. It never lands.
--                   The flying is in lib/larp_pilot.luau.
--   ./cctv --connect   (experimental) break into the nearest building's cameras
--                   and watch them live: it finds the building itself (a list
--                   only when more than one is in range), a two-lock handshake
--                   game, a loading scene (the bot slaps a star), the cameras.
--                   The cameras are the game's own for that building.
--                   A marker set on the map adds that shop to the list at any
--                   distance: its area is loaded for the feed and let go when
--                   ./cctv is left. Some far shops give their camera list only
--                   with the player on site: for those the player is taken
--                   there, hidden, for a few seconds under a covered screen
--                   as the feed opens, and put back where they stood.
--                   Before a building's first feed every camera is tuned under
--                   the covered screen (a camera whose picture is in no room is
--                   moved into one, or left out); what is found is kept, so
--                   that happens once a building. Price: 15 in range, 20 far,
--                   30 through the map; double while overclocked; 10 for a
--                   refused handshake.
--                   For testing only, behind TEST below: ./cctv --tag and F5
--                   (mark a camera by aiming at it), F6 (view the marked ones).
--                   In a feed, look with the right stick and press D-pad down: that
--                   aim is kept for that camera from then on (storage cctv_aims).
--                   See the "cctv" section below.
--   (each bot has its own tile picture, tracker_hack/icon_<name>.png, and a perk)
--   brute           a bot for ./config > bot: red and mean. It punches the
--                   start-up bar along, and during a reformat it smashes a
--                   sector of the loading bar with a wrecking ball (3 s off),
--                   then mends it with a juiced battery: the clock runs three
--                   times as fast while the work crosses that sector.
--   flyer           a bot for ./config > bot: yellow, with wings, goggles and
--                   its leaf for a propeller. It never lands. A tailwind
--                   takes the start-up bar along, and every eleven seconds of
--                   a reformat a gust takes six seconds off.
--   yeti            a bot for ./config > bot: white fur, horns of ice, its leaf
--                   frozen stiff, snow round it. A cold start is a quarter
--                   shorter whatever state it is in; a reformat runs three
--                   tenths faster and a cold snap every fifteen seconds takes
--                   four more off; worn down under half it wins two points
--                   back every thirty seconds.
--   shadow          a bot for ./config > bot: dark violet, hooded, no feet, its
--                   eyes the only light on it. One start-up in three it "was
--                   already inside" (two seconds); it eats five seconds of a
--                   reformat every twelve; three tenths of any charge under 20
--                   comes back.
--   (0.45) Every bot, Larp Bot's own three included, shows how far it has
--                   grown (125, 150, 200: see grown below), has ten ways to
--                   break the star of the loading scene, and reaches a far shop
--                   in its own words with its own aerial.
--   (0.53) glitch, diver, chrome, volt, miner, alien, cat: seven more bots, kept
--                   in lib/larp_bots2.luau (this file is near its size limit). In
--                   the loading scene and at the aerial they stand as the classic
--                   bot does, in their own colours.
--   A self test runs once per version at the start of a session (see ST).
--
-- How the two talk: this script offers one function, "larpbot.ram", through
-- vise.exports. Larp Bot calls it with a word and gets plain values back
-- (values are copied between scripts: no functions, at most 1,024 values a call).
--
--   "rows"                    -> { { id, label }, ... }
--        Commands to add to Larp Bot's menu, above ./cctv. Asked every 2 s.
--   "pick", id, info          -> true, or a string
--        The player ran that command. true: show this add-on's screen (Larp
--        Bot then asks for a frame every tick). A string: a one-line note for
--        the menu, and nothing else happens.
--   "frame", dt, keys, info   -> { ops = {...}, done = bool, note = string?, cost = number? }
--        One tick of the screen. keys: up, down, left, right, accept, act (R1),
--        back, true on the tick they are pressed. done = true goes back to the
--        menu (note is shown there). cost is taken off (negative: given to)
--        the bot's processor and memory.
--   info = { cpu, ram, cap, skin (1 classic, 2 wizard, 3 tree, 4.. this script's), oc, eco }
--   (cap, how far the bot has grown, is remembered from "perk" and "frame")
--
--   "skins"                   -> { { name, r, g, b, picture file, picture name }, ... }
--        Bots to add to ./config > bot, after the tree, with their body colour
--        and the picture for the phone's tile (a file in the scripts folder).
--        Asked with "rows". In every call below, n is the place in this list.
--   "perk", n, info, t        -> a number, or nothing
--        Asked with "rows" (so: while the menu is up). A number is given to
--        the bot's processor and memory. The brute gets a fifth back of any
--        charge of 20 or more (it bullies the big jobs: a brute force is 60,
--        not 75); the flyer is air-cooled and wins a point back every thirty
--        seconds.
--   "bot", n, t, leaf, limbs, sq, mono, low -> { oy, nf, e, c, b = ops, f = ops }
--        Every time the bot is drawn. Larp Bot draws the body, arms, eyes,
--        mouth and feet; b is drawn behind the body and f in front, in the
--        bot's own units from the body's top left corner (the body is 7 wide
--        and 4.4 * sq high, the eyes at x 1.5 and 4.5). oy lifts the bot (in
--        units, negative is up), nf = true leaves the feet out, e is the eyes
--        to wear when the pose has none of its own. t is the clock, leaf false
--        means "no leaf now", mono true means an all-green scene. c, a
--        colour { r, g, b, 1 }, is worn in place of Larp Bot's own choice (its
--        mood colours: grey when worn down, red to blue through a reformat).
--        This script's bots always wear their own, a little dimmer when low is
--        true (in 0.3 a drained brute or flyer was grey like the classic bot).
--        (Larp Bot v115 asks this for its own three as well, n = -2, -1, 0:
--        the answer is { f = ops }, what a grown bot wears, or nothing.)
--   "boot", n, seconds, ok    -> { seconds, line }
--        A start-up begins. Give back how long it takes and a line for its log.
--   "fmt", n, dt, left, total -> { cut, line }
--        Every tick of a reformat: seconds to take off the clock now, and a
--        line for its log when something happened.
--   "ov", n, kind, t, ar, a, b, c -> ops
--        Drawn over a scene. kind "boot" and "fmt": a how far the bar is (0..1),
--        b the bot's left edge, c the bar's top. "flood": a the scene's clock,
--        b, c the bot's body. Here everything is in parts of the display's
--        HEIGHT (ar is its width in those), the bar runs from 0.05 * ar to
--        0.95 * ar and one bot unit is 0.009 (0.011 in the flood). "duel": bot
--        units from the body's top left, a its fade.
--
-- ops is one flat list, seven values a piece:
--   "r", x, y, w, h, colour, alpha           a rectangle
--   "t", words, x, y, size, colour, right    words (right = 1: x is their right end)
-- On this script's own screen x, y, w, h and size are parts of the phone's
-- display (0..1; y and size of its height). colour: 1 terminal green, 2 dim
-- green, 3 pale green, 4 red, 5 ink (on a green bar), 6 cyan, 7 orange, 8 the
-- background; above 8 it is a colour of its own, red * 65536 + green * 256 + blue.
-- Two limits to keep in mind: 146 pieces fit in one answer (1,024 values), and
-- Larp Bot's frame holds about 360 drawn pieces where every letter is one.

local Lang = require("larp_lang")
local T = Lang.t

local TAG = "[larp-ram] "
-- The camera-marking tools (./cctv --tag, F5, F6, and marked cameras in the
-- lists) are for working on this script, not part of the app.
local TEST = false
local VERSION = "0.54"

local ops: { any } = {}

local function rect(x: number, y: number, w: number, h: number, colour: number, alpha: number?)
	table.insert(ops, "r")
	table.insert(ops, x)
	table.insert(ops, y)
	table.insert(ops, w)
	table.insert(ops, h)
	table.insert(ops, colour)
	table.insert(ops, alpha or 1)
end

local function words(s: string, x: number, y: number, size: number, colour: number, right: boolean?)
	table.insert(ops, "t")
	table.insert(ops, s)
	table.insert(ops, x)
	table.insert(ops, y)
	table.insert(ops, size)
	table.insert(ops, colour)
	table.insert(ops, if right then 1 else 0)
end

-- The phone's display takes colours as linear light and shows them brighter
-- than the screen does (a red of 196, 36, 44 came out salmon pink in 0.2), so
-- a colour of this script's own is darkened the way Larp Bot darkens its
-- palette: what is written here is what is seen.
local function tone(v: number): number
	return math.floor(255 * (v / 255) ^ 2.2 * 0.8 + 0.5)
end

local function rgb(r: number, g: number, b: number): number
	return math.max(9, tone(r) * 65536 + tone(g) * 256 + tone(b))
end

-- ------------------------------------------------------------------ bots --

local WHITE = rgb(240, 244, 250)
local STEEL = rgb(150, 152, 164)
local LEAF = rgb(124, 196, 84)
local YELLOW = rgb(255, 222, 40)
local JUICE = rgb(150, 255, 60)
local CASE = rgb(96, 102, 118)
local U = 0.009 -- one bot unit on the start-up and reformat screens, in parts of the display's height

-- where p (0..1) is along the loading bar
local function barx(ar: number, p: number): number
	return ar * (0.05 + 0.9 * p)
end

-- The brute's reformat: idle for twenty seconds, then (1) the wrecking ball is
-- in the air, (2) the sector is smashed out and the screen cracks, (3) the
-- battery goes in. Every sector it has mended stays juiced.
local SEG = 0.06 -- how much of the bar one sector is
local BR = { t = 0.0, phase = 0, pt = 0.0, p0 = 0.0, juiced = {} :: { number }, last = 0.0, n = 0 }
-- The flyer's: a gust every eleven seconds.
local FL = { t = 0.0, gust = 0.0, last = 0.0 }
local CRACK = { 0, 1.8, -0.6, 2.4, 0.4, 3.0, 1.2 }

-- a battery, w wide, with how full it is
local function battery(x: number, y: number, w: number, h: number, full: number)
	rect(x, y, w, h, CASE)
	rect(x + w, y + h * 0.25, w * 0.12, h * 0.5, STEEL)
	rect(x + w * 0.1, y + h * 0.18, w * 0.8 * full, h * 0.64, JUICE)
end

type Bot = {
	name: string,
	body: { number },
	bot: (t: number, leaf: boolean, limbs: boolean, sq: number, mono: boolean, back: { any }, front: { any }) -> (number, boolean, string?),
	boot: (secs: number, ok: boolean) -> (number, string?),
	fmt: (dt: number, left: number, total: number) -> (number, string?),
	ov: (kind: string, t: number, ar: number, a: number, b: number, c: number) -> (),
	perk: (cpu: number, ram: number, cap: number, t: number) -> number?,
}

-- what the perks remember: which bot was asked last, what it had then, and when
local PK = { n = 0, cpu = 0.0, t = 0.0, cap = 100, sn = 0, sent = 0, st = 0.0 }

-- (0.45) what the yeti and the shadow are made of and remember, and what a
-- grown bot wears. Kept in one table: a script holds only so many locals.
local NB = {
	ice = rgb(150, 226, 255), vio = rgb(206, 150, 255), dark = rgb(58, 40, 100),
	yt = { t = 0.0, snap = 0.0, last = 0.0 }, sh = { t = 0.0, eat = 0.0, per = 5, last = 0.0 },
	-- by bot (classic, wizard, tree, brute, flyer, yeti, shadow): the colour of
	-- its sparks, how high over its head a halo sits (0: it wears a crown),
	-- which way the pieces of a star drift, its own line for reaching a far
	-- shop, what its aerial sends, the scenery it likes
	glow = { rgb(255, 170, 60), rgb(120, 200, 255), rgb(255, 150, 200), rgb(255, 120, 40), rgb(255, 255, 255), rgb(150, 226, 255), rgb(206, 150, 255) },
	halo = { 0, 6.3, 4.6, 0, 2.9, 0, 2.2 },
	drift = { -10, 7, -6, -22, 9, -5, 12 },
	reach = { "$ ./cctv --reach", "$ cast farsight", "$ roots --spread", "$ ./kick --door --far", "$ ./scout --high", "$ ./sniff --wind", "$ ./slip --unseen" },
	wave = { ")", "*", "'", "!", "~", "*", "." },
	theme = { 2, 4, 3, 1, 5, 1, 4 },
}

-- A bot that has grown shows it. Larp Bot's processor and memory hold 125
-- after ten services at a tech shop, 150 after fifteen, 200 after twenty:
--   125  a power cell lit on its chest, and one thing of its own (a second
--        leaf, a spell book, a flower, shoulder spikes, tail feathers,
--        icicles, wisps)
--   150  two sparks in orbit round it
--   200  four sparks, a glow about it, and a crown or a halo of gold
-- Drawn in the bot's units from its body's top left corner, like all it wears.
local function grown(skin: number, t: number, sq: number, mono: boolean, back: { any }, front: { any })
	local cap = PK.cap
	if cap < 125 then
		return
	end
	local acc = if mono then 3 else (NB.glow[skin] or YELLOW)
	local gold = if mono then 1 else YELLOW
	local h = 4.4 * sq
	ops = front
	rect(5.4, h - 1.0 * sq, 1.0, 0.5 * sq, gold, 0.6 + 0.4 * math.sin(t * 5))
	ops = back
	if skin == 1 then
		rect(2.5, -1.1, 0.5, 1.1, if mono then 3 else LEAF)
		rect(0.9, -1.7, 1.8, 0.7, if mono then 3 else LEAF)
	elseif skin == 2 then
		local bob = math.sin(t * 2.3) * 0.3
		rect(-3.0, 0.9 + bob, 2.0, 1.5, acc)
		rect(-2.1, 0.9 + bob, 0.2, 1.5, if mono then 5 else WHITE)
	elseif skin == 3 then
		rect(0.5, -4.4, 1.1, 1.1, acc)
		rect(0.85, -4.05, 0.4, 0.4, gold)
	elseif skin == 4 then
		rect(-0.4, -1.4, 0.5, 0.9, if mono then 3 else WHITE)
		rect(6.9, -1.4, 0.5, 0.9, if mono then 3 else WHITE)
	elseif skin == 5 then
		rect(-2.4, 2.5 * sq, 2.4, 0.5, acc, 0.8)
		rect(7.0, 2.5 * sq, 2.4, 0.5, acc, 0.8)
	elseif skin == 6 then
		rect(-0.5, 1.5 * sq, 0.4, 1.3, acc)
		rect(7.1, 1.5 * sq, 0.4, 1.3, acc)
	elseif skin == 7 then
		rect(-1.8, 1.0 + math.sin(t * 3) * 0.6, 1.2, 0.5, acc, 0.6)
		rect(7.6, 2.0 + math.cos(t * 3) * 0.6, 1.2, 0.5, acc, 0.6)
	elseif skin > 7 then
		-- (0.53) the bots of lib/larp_bots2: a stud on each shoulder
		rect(-0.5, 0.3 * sq, 0.5, 0.6, acc)
		rect(7.0, 0.3 * sq, 0.5, 0.6, acc)
	end
	if cap >= 150 then
		local n = if cap >= 200 then 4 else 2
		for i = 1, n do
			local q = t * 2.2 + i * 2 * math.pi / n
			ops = if math.sin(q) > 0 then front else back
			rect(3.25 + math.cos(q) * 5.6, h * 0.5 - 0.25 + math.sin(q) * 1.6, 0.5, 0.5, acc, 0.95)
		end
	end
	if cap >= 200 then
		ops = back
		rect(-0.9, -0.9, 8.8, h + 1.8, acc, 0.1 + 0.05 * math.sin(t * 3))
		local up = NB.halo[skin] or 0
		if up > 0 then
			rect(1.0, -up, 5.0, 0.4, gold, 0.95)
			rect(1.6, -up - 0.3, 3.8, 0.3, gold, 0.5)
		else
			ops = front
			rect(0.9, -0.55, 5.2, 0.55, gold)
			for i = 0, 2 do
				rect(0.9 + i * 2.25, -1.25, 0.7, 0.7, gold)
			end
		end
	end
end

local BOTS: { Bot } = {
	{
		name = "brute",
		body = { 196, 36, 44 },
		bot = function(t, leaf, _limbs, sq, mono, back, front)
			local dark = if mono then 2 else rgb(120, 20, 30)
			ops = back
			-- a mohawk of spikes that bristles
			for i = 0, 4 do
				local hgt = 0.9 + (if i % 2 == 0 then 0.7 else 0.2) + 0.15 * math.sin(t * 9 + i)
				rect(0.5 + i * 1.05, -hgt, 0.75, hgt, dark)
			end
			if leaf then
				-- it keeps its leaf, off to one side and chewed
				rect(6.0, -1.4, 0.5, 1.4, if mono then 3 else LEAF)
				rect(6.3, -2.0, 1.5, 0.7, if mono then 3 else LEAF)
			end
			-- shoulder plates
			rect(-0.6, -0.5, 1.7, 1.0, if mono then 3 else STEEL)
			rect(5.9, -0.5, 1.7, 1.0, if mono then 3 else STEEL)
			-- steam off the head when it boils over
			local s = (t * 0.9) % 1.7
			if s < 1 then
				rect(-1.5, -1.2 - s * 2.4, 0.8, 0.6, if mono then 3 else WHITE, 0.7 * (1 - s))
				rect(7.7, -1.5 - s * 2.1, 0.7, 0.6, if mono then 3 else WHITE, 0.6 * (1 - s))
			end
			ops = front
			-- a scar by the eye, gritted teeth, a studded belt
			rect(0.7, 0.6 * sq, 0.3, 2.6 * sq, if mono then 5 else rgb(255, 176, 168))
			rect(0.4, 1.7 * sq, 0.9, 0.25 * sq, if mono then 5 else rgb(255, 176, 168))
			rect(2.0, 3.1 * sq, 3.0, 0.75 * sq, if mono then 3 else WHITE)
			for i = 1, 3 do
				rect(1.92 + i * 0.75, 3.1 * sq, 0.16, 0.75 * sq, 5)
			end
			rect(0, 3.95 * sq, 7, 0.45 * sq, dark)
			rect(1.4, 4.02 * sq, 0.6, 0.3 * sq, if mono then 1 else YELLOW)
			rect(5.0, 4.02 * sq, 0.6, 0.3 * sq, if mono then 1 else YELLOW)
			-- it shakes with it
			return (math.floor(t * 12) % 2) * 0.07, false, "angry"
		end,
		perk = function(cpu, _ram, _cap, _t)
			local drop = PK.cpu - cpu
			PK.cpu = cpu
			if drop >= 20 then
				local back = math.floor(drop * 0.2)
				PK.cpu = cpu + back
				vise.log(string.format("%sbrute: a charge of %d, %d of it bullied back", TAG, math.floor(drop), back))
				return back
			end
			return nil
		end,
		boot = function(secs, ok)
			if not ok then
				return secs, nil
			end
			-- (a start-up already at two seconds or less is left alone)
			local n = math.min(secs, math.max(2, secs * 0.6))
			return n, if n < secs then T("ram_brute_boot", math.floor((1 - n / secs) * 100 + 0.5)) else nil
		end,
		fmt = function(dt, left, total)
			local s = BR
			if left > s.last + 1 then
				s.t, s.phase, s.pt, s.juiced, s.n = 0.0, 0, 0.0, {}, 0
			end
			s.last = left
			local done = 1 - left / math.max(1, total)
			local cut, line = 0.0, nil :: string?
			for _, p in ipairs(s.juiced) do
				if done >= p and done < p + SEG then
					cut = 2 * dt -- three times as fast across a juiced sector
				end
			end
			if s.phase == 0 then
				s.t += dt
				if s.t >= 20 and left > 30 and done < 0.84 then
					s.phase, s.pt, s.p0 = 1, 0.0, done + 0.05
				end
			else
				s.pt += dt
				if s.phase == 1 and s.pt >= 0.9 then
					s.phase, s.pt = 2, 0.0
					s.n += 1
					cut += 3
					line = T("ram_brute_smash", math.floor(s.p0 * 255))
				elseif s.phase == 2 and s.pt >= 1.4 then
					s.phase, s.pt = 3, 0.0
				elseif s.phase == 3 and s.pt >= 1.2 then
					s.phase, s.t = 0, 0.0
					table.insert(s.juiced, s.p0)
					line = T("ram_brute_batt")
				end
			end
			return cut, line
		end,
		ov = function(kind, t, ar, a, b, c)
			local s = BR
			if kind == "boot" then
				-- every block of the bar is punched in: a jab from the bot, chips off the bar's front
				local k = (a * 24) % 1 / 0.45
				local fx = barx(ar, a)
				if k < 1 and a < 1 then
					rect(b + U * 8, c - U * 4.4, U * (1.2 + 3 * (1 - k)), U * 1.4, rgb(196, 36, 44))
					for i = 0, 3 do
						rect(fx + (i - 1.5) * U * 2.6 * k, c - U * (1 + 6 * k) + (i % 2) * U * 2 * k, U * 0.7, U * 0.7, 3, 1 - k)
					end
					rect(fx - U * 0.2, c + 0.013, U * 0.4, U * 2.4 * (1 - k), 3, 1 - k)
				end
				-- (0.48) and it gets faster as it goes: streaks off its back that lengthen with
				-- the bar, its pace called out over its head, and the bar running hot at the end
				if a < 1 then
					local red = rgb(196, 36, 44)
					for i = 0, 3 do
						local q = (t * (2 + a * 5) + i * 0.25) % 1
						rect(b - U * (2 + q * (4 + 10 * a)), c - U * (2.0 + i * 1.5), U * (1.5 + 4 * a) * (1 - q), U * 0.35, red, 0.8 * (1 - q))
					end
					words(string.format("x%.1f", 1 + 0.7 * a), b + U * 1.5, c - U * 15, 0.026, YELLOW)
					if a > 0.75 then
						local hot = (a - 0.75) / 0.25
						rect(barx(ar, 0), c - U * 0.5, 0.9 * ar * a, U * 0.4, YELLOW, 0.3 + 0.6 * hot)
						rect(b + U * 8.2, c - U * 7, U * (0.6 + 2 * hot), U * 6, WHITE, 0.3 * hot)
					end
				end
			elseif kind == "fmt" then
				local segw = 0.9 * ar * SEG
				-- the sectors it has mended: a battery on each, the bar under it alive
				for _, p in ipairs(s.juiced) do
					local sx = barx(ar, p)
					local inside = a >= p and a < p + SEG
					local pulse = 0.5 + 0.5 * math.sin(t * (if inside then 18 else 4))
					rect(sx, c - 0.004, segw, 0.02, JUICE, 0.3 + 0.45 * pulse)
					battery(sx + segw / 2 - U * 1.7, c - U * 3.6, U * 3.2, U * 1.9, 0.6 + 0.4 * pulse)
					if inside then
						words("x3", sx + segw / 2 - U * 1.5, c - U * 8.5, 0.03, YELLOW)
						for i = 0, 2 do
							rect(sx + ((t * 1.6 + i / 3) % 1) * segw, c + 0.014 + i * U * 0.8, U * 2.2, U * 0.3, YELLOW, 0.8)
						end
					end
				end
				if s.phase == 0 then
					return
				end
				local sx = barx(ar, s.p0)
				local tx = sx + segw / 2 -- where it lands
				local hx, hy = b + U * 3.5, c - U * 9 -- thrown from over the bot's head
				if s.phase == 1 then
					-- the wrecking ball in the air
					local q = s.pt / 0.9
					local px, py = hx + (tx - hx) * q, hy + (c - hy) * q - math.sin(q * math.pi) * U * 15
					rect(px - U * 1.6, py - U * 1.6, U * 3.2, U * 3.2, STEEL)
					rect(px - U * 0.5, py - U * 2.5, U, U * 5, STEEL)
					rect(px - U * 2.5, py - U * 0.5, U * 5, U, STEEL)
					rect(px - U * 0.8, py - U * 0.8, U * 0.8, U * 0.8, WHITE, 0.7)
					words("grr!", b, c - U * 13, 0.028, 4)
					return
				end
				rect(sx, c - 0.002, segw, 0.016, 8) -- the sector, out of the bar
				if s.phase == 2 then
					local q = s.pt / 1.4
					local fade = 1 - q * q
					if q < 0.12 then
						rect(sx - U * 3, c - U * 4, segw + U * 6, U * 8, 3, 0.8 * (1 - q / 0.12))
					end
					-- the screen cracks upward from the hit
					for i = 1, 6 do
						local x1, x2 = tx + U * CRACK[i], tx + U * CRACK[i + 1]
						local top = c - U * 4.2 * i
						rect(x1, top, U * 0.35, U * 4.2, 3, 0.85 * fade)
						rect(math.min(x1, x2), top, math.abs(x2 - x1) + U * 0.35, U * 0.35, 3, 0.85 * fade)
					end
					-- what was the bar, in pieces
					for i = 0, 6 do
						rect(tx + (i - 3) * U * 5 * q, c - U * (16 + (i * 7 % 5) * 3) * q + U * 38 * q * q, U * 1.1, U * 0.9, 1, 1 - q)
					end
					if q < 0.55 then
						words(T("ram_brute_smash_word"), if tx > ar * 0.55 then tx - U * 4 else tx + U * 4, c - U * (9 + q * 8), 0.034, 4, tx > ar * 0.55)
					end
				else
					-- the battery, turning over in the air, then in: a flash
					local q = math.min(1, s.pt / 0.8)
					if q < 1 then
						local px, py = hx + (tx - hx) * q, hy + (c - U - hy) * q - math.sin(q * math.pi) * U * 11
						if math.floor(s.pt * 12) % 2 == 0 then
							battery(px - U * 1.6, py - U, U * 3.2, U * 1.9, 1)
						else
							rect(px - U, py - U * 1.6, U * 1.9, U * 3.2, CASE)
							rect(px - U * 0.6, py - U * 1.2, U * 1.1, U * 2.4, JUICE)
						end
					else
						local k = (s.pt - 0.8) / 0.4
						rect(sx, c - 0.004, segw, 0.02, JUICE, 1)
						rect(sx - U * 2 * k, c - U * (1 + 5 * k), segw + U * 4 * k, U * (2 + 10 * k), YELLOW, 0.7 * (1 - k))
						words(T("ram_brute_juiced"), if tx > ar * 0.55 then tx - U * 4 else tx + U * 4, c - U * 10, 0.03, YELLOW, tx > ar * 0.55)
					end
				end
			elseif kind == "flood" then
				-- it does not swim, it fights the sea: a fist driven down into the water, again and again
				local u = 0.011
				local surf = c + u * 3.6
				if a < 7 or a > 19.4 then
					return
				end
				if a < 16.5 then
					local p = (a % 2.4) / 2.4
					if p < 0.25 then
						local len = math.sin(p / 0.25 * math.pi)
						rect(b + u * 7.6, c + u * 2, u * 1.5, u * (1.5 + 7 * len), 1)
						rect(b + u * 10.2, surf - u * 3.2 * len, u * 0.7, u * 2, 3, 0.8 * len)
						rect(b + u * 5.6, surf - u * 2.4 * len, u * 0.7, u * 1.6, 3, 0.8 * len)
					elseif p < 0.6 then
						local k = (p - 0.25) / 0.35
						rect(b + u * (3.5 - 6 * k), surf + u * (3 + 9 * k), u * (2 + 12 * k), u * 0.3, 2, 1 - k)
						words("grr", b + u * 9, c - u * 4, 0.024, 3)
					end
				elseif a < 18.5 then
					words("hmph.", b + u * 9, c - u * 4, 0.024, 3)
				end
			elseif kind == "duel" then
				-- (0.46: b its weapon's reach, c how far it is lifted, when Larp Bot gives them)
				local horn = rgb(52, 10, 16)
				for i = 0, 4 do
					rect(0.5 + i * 1.05, -(if i % 2 == 0 then 1.6 else 1.1), 0.75, 1.6, horn, a)
				end
				rect(1.9, 0.8, 1.9, 0.45, horn, a) -- a scowl
				rect(4.7, 0.8, 1.9, 0.45, horn, a)
				rect(2.9, 3.3, 0.45, 0.9, WHITE, a) -- tusks
				rect(5.0, 3.3, 0.45, 0.9, WHITE, a)
				if type(b) == "number" then
					local l = if type(c) == "number" then c else 0
					rect(8.2, 2.0 - l, b, 0.7, rgb(120, 74, 40), a) -- a club
					rect(8.2 + b - 1.3, 1.3 - l, 1.7, 2.1, horn, a)
					rect(8.2 + b - 0.9, 0.9 - l, 0.5, 0.5, WHITE, a)
				end
			end
		end,
	},
	{
		name = "flyer",
		body = { 245, 205, 40 },
		bot = function(t, leaf, _limbs, sq, mono, back, front)
			local oy = -2.4 + math.sin(t * 3.1) * 0.5
			local wing = if mono then 3 else rgb(255, 244, 170)
			local flap = math.sin(t * 17)
			ops = back
			-- its shadow on the ground, smaller the higher it is
			local g = 1 + oy * 0.12
			rect(3.5 - 2.6 * g, 5.1 - oy, 5.2 * g, 0.3, if mono then 2 else rgb(150, 126, 30), 0.35)
			-- two feathers a side, beating
			rect(-3.6, 0.5 + flap * 1.2, 3.5, 0.8, wing)
			rect(-2.6, 1.3 + flap * 0.7, 2.5, 0.7, wing, 0.8)
			rect(7.1, 0.5 + flap * 1.2, 3.5, 0.8, wing)
			rect(7.1, 1.3 + flap * 0.7, 2.5, 0.7, wing, 0.8)
			-- the leaf is its propeller
			rect(3.2, -1.3, 0.6, 1.3, if mono then 3 else LEAF)
			if leaf then
				local spin = math.abs(math.cos(t * 21))
				rect(3.3 - 2.2 * spin, -1.8, 4.4 * spin + 0.4, 0.5, if mono then 3 else LEAF)
				rect(1.1, -1.75, 4.8, 0.4, if mono then 3 else LEAF, 0.22)
			end
			-- puffs of its downdraft
			for i = 0, 1 do
				local q = (t * 1.8 + i / 2) % 1
				rect(3.1 + math.sin(i * 2.1 + t * 3) * 0.6, 4.4 * sq + 0.7 + q * 2.2, 0.8, 0.5, if mono then 3 else WHITE, 0.5 * (1 - q))
			end
			ops = front
			-- goggles: a strap, and a rim over and under each eye
			local rim = if mono then 5 else rgb(200, 232, 255)
			rect(0, 0.8 * sq, 7, 0.3 * sq, if mono then 5 else rgb(96, 62, 30))
			for i = 0, 1 do
				rect(1.05 + i * 3, 0.8 * sq, 1.9, 0.3 * sq, rim)
				rect(1.05 + i * 3, 2.9 * sq, 1.9, 0.3 * sq, rim)
			end
			-- a scarf out behind it
			local red = if mono then 3 else rgb(226, 64, 64)
			rect(-2.0 + math.sin(t * 9) * 0.3, 3.3 * sq, 2.0, 0.55, red)
			rect(-3.3 + math.sin(t * 9 + 1) * 0.5, 3.6 * sq, 1.4, 0.45, red, 0.9)
			-- feet tucked up
			rect(1.5, 4.4 * sq, 1.0, 0.5, if mono then 1 else rgb(245, 205, 40))
			rect(4.5, 4.4 * sq, 1.0, 0.5, if mono then 1 else rgb(245, 205, 40))
			return oy, true, nil
		end,
		perk = function(cpu, ram, cap, t)
			if t < PK.t then
				PK.t = t -- Larp Bot was reloaded: its clock started again
			end
			if t - PK.t < 30 then
				return nil
			end
			PK.t = t
			return if math.min(cpu, ram) < cap then 1 else nil
		end,
		boot = function(secs, ok)
			if not ok then
				return secs, nil
			end
			local jet = math.random() < 0.34
			local n = math.min(secs, math.max(2, secs * (if jet then 0.4 else 0.7)))
			if n >= secs then
				return secs, nil
			end
			return n, T("ram_flyer_boot", if jet then T("ram_flyer_jet") else T("ram_flyer_tail"), math.floor((1 - n / secs) * 100 + 0.5))
		end,
		fmt = function(dt, left, _total)
			local s = FL
			if left > s.last + 1 then
				s.t, s.gust = 0.0, 0.0
			end
			s.last = left
			if s.gust > 0 then
				s.gust -= dt
				return 6 / 1.6 * dt, nil -- six seconds off, spread over the gust
			end
			s.t += dt
			if s.t >= 11 and left > 20 then
				s.t, s.gust = 0.0, 1.6
				return 0, T("ram_flyer_fmt", math.random(28, 55))
			end
			return 0, nil
		end,
		ov = function(kind, t, ar, a, b, c)
			local pale = rgb(255, 244, 170)
			if kind == "boot" then
				-- its slipstream, out behind it
				for i = 0, 3 do
					local q = (t * 2.2 + i * 0.27) % 1
					rect(b - U * (2 + q * 14), c - U * (4 + i * 2.2), U * (3 + i), U * 0.3, pale, 0.7 * (1 - q))
				end
			elseif kind == "fmt" then
				local s = FL
				rect(b - U * (3 + (t * 8) % 4), c - U * 7.5, U * 2.6, U * 0.3, pale, 0.5)
				rect(b - U * (5 + (t * 6) % 5), c - U * 5.8, U * 2.0, U * 0.3, pale, 0.4)
				if s.gust > 0 then
					-- the gust: streaks the whole width of the display, the bar's front alight, a loop round the bot
					local q = 1 - s.gust / 1.6
					for i = 0, 5 do
						rect(((q * 1.7 + i * 0.17) % 1.2 - 0.1) * ar, c - U * (2 + i * 2.7), U * (8 + (i % 3) * 4), U * 0.35, pale, 0.85)
					end
					rect(barx(ar, a) - U * 0.6, c - U * 0.8, U * 1.4, 0.012 + U * 1.6, YELLOW, 0.5 + 0.5 * math.sin(t * 30))
					for i = 0, 3 do
						local ang = q * 12 + i * 1.57
						rect(b + U * 3.5 + math.cos(ang) * U * 8, c - U * 6 + math.sin(ang) * U * 5, U * 0.8, U * 0.8, YELLOW, 0.9)
					end
					words("-6s", ar * 0.95, c - U * 17, 0.04, YELLOW, true)
				end
			elseif kind == "flood" then
				-- it stays over the water with a rescue ring on a line, its downdraft beating the sea flat
				local u = 0.011
				if a < 7 or a > 19.4 then
					return
				end
				local sw = math.sin(a * 2) * u * 1.2
				rect(b + u * 3.4 + sw * 0.5, c + u * 2.6, u * 0.25, u * 2.1, 3, 0.8)
				rect(b + u * 2.4 + sw, c + u * 4.6, u * 2.2, u * 0.4, 1)
				rect(b + u * 2.4 + sw, c + u * 5.8, u * 2.2, u * 0.4, 1)
				rect(b + u * 2.4 + sw, c + u * 4.6, u * 0.4, u * 1.6, 1)
				rect(b + u * 4.2 + sw, c + u * 4.6, u * 0.4, u * 1.6, 1)
				for i = 0, 2 do
					local q = (a * 2 + i / 3) % 1
					rect(b + u * (0.2 + i * 3.2), c + u * (3 + q * 2.5), u * 0.25, u * 1.2, 2, 0.6 * (1 - q))
				end
			elseif kind == "duel" then
				local flap = math.sin(t * 17)
				rect(-3.2, 0.5 + flap, 3.2, 0.8, pale, a)
				rect(7.0, 0.5 + flap - 1.4, 3.2, 0.8, pale, a)
				rect(2.6, -0.9, 0.5, 0.9, pale, a) -- a crest of three feathers
				rect(3.4, -1.4, 0.5, 1.4, pale, a)
				rect(4.2, -0.9, 0.5, 0.9, pale, a)
				rect(1.9, 1.0, 4.7, 0.3, rgb(110, 80, 20), a) -- goggles
				rect(-1.3, 2.7, 1.3, 0.45, pale, a) -- tail
				if type(b) == "number" then
					local l = if type(c) == "number" then c else 0
					rect(8.2, 2.1 - l, b, 0.35, pale, a) -- a bolt, with a spark running along it
					rect(8.2 + b - 0.5, 1.75 - l, 0.9, 1.0, YELLOW, a)
					rect(8.2 + b * ((t * 3) % 1), 1.85 - l, 0.5, 0.8, WHITE, a * 0.9)
				end
			end
		end,
	},
	{
		name = "yeti",
		body = { 226, 240, 252 },
		bot = function(t, leaf, _limbs, sq, mono, back, front)
			local ice = if mono then 3 else NB.ice
			local fur = if mono then 1 else WHITE
			ops = back
			-- fur standing off its head and shoulders, two horns of ice
			for i = 0, 5 do
				rect(0.1 + i * 1.2, -0.5 - (i % 2) * 0.35 - 0.08 * math.sin(t * 3 + i), 0.8, 0.9, fur)
			end
			rect(-0.7, 0.4 * sq, 0.8, 1.0, fur)
			rect(6.9, 0.4 * sq, 0.8, 1.0, fur)
			rect(0.3, -1.6, 0.6, 1.1, ice)
			rect(6.1, -1.6, 0.6, 1.1, ice)
			if leaf then
				-- its leaf, frozen stiff
				rect(3.2, -1.9, 0.5, 1.4, ice)
				rect(3.5, -2.5, 1.7, 0.7, ice)
			end
			-- snow comes down round it
			for i = 0, 3 do
				local q = (t * 0.45 + i * 0.27) % 1
				rect(-1.6 + i * 3.3 + math.sin(t * 2 + i * 1.7) * 0.5, -2.5 + q * (4.4 * sq + 3.5), 0.35, 0.35, fur, 0.8 * (1 - q))
			end
			ops = front
			-- a frosted belly, and its breath on the air
			rect(1.6, 3.85 * sq, 3.8, 0.5 * sq, ice, 0.5)
			local b = (t * 0.6) % 1.6
			if b < 1 then
				rect(7.3 + b * 1.6, 3.0 * sq - b * 0.5, 0.9 + b * 0.6, 0.5, fur, 0.6 * (1 - b))
			end
			return 0, false, nil
		end,
		-- cold-blooded: worn down under half, it gets two points back every thirty seconds
		perk = function(cpu, ram, _cap, t)
			if t < PK.t then
				PK.t = t -- Larp Bot was reloaded: its clock started again
			end
			if t - PK.t < 30 then
				return nil
			end
			PK.t = t
			return if math.min(cpu, ram) < 50 then 2 else nil
		end,
		-- a cold start is where it lives: a quarter off, worn down or not
		boot = function(secs, _ok)
			local n = math.min(secs, math.max(2, secs * 0.75))
			return n, if n < secs then T("ram_yeti_boot", math.floor((1 - n / secs) * 100 + 0.5)) else nil
		end,
		-- a reformat is a cooling job, and it is cold: the clock runs three tenths
		-- faster all the way, and every fifteen seconds a cold snap takes four more off
		fmt = function(dt, left, _total)
			local s = NB.yt
			if left > s.last + 1 then
				s.t, s.snap = 0.0, 0.0
			end
			s.last = left
			local cut, line = 0.3 * dt, nil :: string?
			if s.snap > 0 then
				s.snap -= dt
				cut += 4 / 1.6 * dt
			else
				s.t += dt
				if s.t >= 15 and left > 20 then
					s.t, s.snap = 0.0, 1.6
					line = T("ram_yeti_fmt", math.random(30, 60))
				end
			end
			return cut, line
		end,
		ov = function(kind, t, ar, a, b, c)
			local s = NB.yt
			if kind == "boot" or kind == "fmt" then
				-- frost on what is done of the bar, icicles under it, snow on the bot
				for i = 0, 5 do
					rect(barx(ar, a * (i + 0.5) / 6) - U * 0.2, c + 0.012, U * 0.4, U * (0.9 + (i * 7 % 3) * 0.7), NB.ice, 0.85)
				end
				rect(barx(ar, 0), c - U * 0.5, 0.9 * ar * a, U * 0.4, WHITE, 0.5)
				for i = 0, 2 do
					local q = (t * 0.5 + i / 3) % 1
					rect(b + U * (i * 4 - 1 + math.sin(t * 2 + i) * 1.2), c - U * (16 - q * 15), U * 0.5, U * 0.5, WHITE, 0.9 * (1 - q))
				end
				if kind == "fmt" and s.snap > 0 then
					local q = 1 - s.snap / 1.6
					for i = 0, 5 do
						rect(((q * 1.4 + i * 0.19) % 1.1) * ar, c - U * (3 + i * 2.6) + q * U * 4, U * 0.7, U * 0.7, WHITE, 0.9)
					end
					rect(barx(ar, a) - U * 0.6, c - U * 0.8, U * 1.4, 0.012 + U * 1.6, NB.ice, 0.5 + 0.5 * math.sin(t * 30))
					words("-4s", ar * 0.95, c - U * 17, 0.04, NB.ice, true)
				end
			elseif kind == "flood" then
				-- the sea freezes where it stands: a floe under it
				local u = 0.011
				if a < 7 or a > 19.4 then
					return
				end
				local g = math.min(1, (a - 7) / 2)
				rect(b + u * (3.5 - 6.5 * g), c + u * 3.7, u * 13 * g, u * 0.9, NB.ice, 0.9)
				rect(b + u * (3.5 - 5 * g), c + u * 4.6, u * 10 * g, u * 0.5, WHITE, 0.5)
				if a % 3 < 1 then
					words("brr", b + u * 9, c - u * 4, 0.024, 3)
				end
			elseif kind == "duel" then
				rect(0.3, -1.6, 0.6, 1.1, NB.ice, a)
				rect(6.1, -1.6, 0.6, 1.1, NB.ice, a)
				for i = 0, 3 do -- fur
					rect(1.1 + i * 1.35, -(if i % 2 == 0 then 0.7 else 0.45), 0.9, 0.7, WHITE, a)
				end
				rect(-0.5, 0.5, 0.5, 1.8, WHITE, a)
				rect(1.9, 0.75, 4.7, 0.4, NB.ice, a) -- a brow of ice
				local q = (t * 1.1) % 1
				rect(7.3 + q * 2.4, 3.3 - q * 1.0, 0.6, 0.6, WHITE, a * 0.8 * (1 - q)) -- its breath
				if type(b) == "number" then
					local l = if type(c) == "number" then c else 0
					rect(8.2, 1.9 - l, b * 0.7, 0.8, NB.ice, a) -- an icicle
					rect(8.2 + b * 0.7, 2.05 - l, b * 0.3, 0.5, NB.ice, a)
					rect(8.2 + b, 2.2 - l, 0.6, 0.25, WHITE, a)
				end
			end
		end,
	},
	{
		name = "shadow",
		body = { 96, 66, 150 },
		bot = function(t, leaf, _limbs, sq, mono, back, front)
			local glow = if mono then 3 else NB.vio
			local dark = if mono then 2 else NB.dark
			local oy = -0.7 + math.sin(t * 2.1) * 0.3
			ops = back
			-- what it was a moment ago, still hanging there
			rect(-0.9 + math.sin(t * 2.1 - 0.6) * 0.5, 0.3, 7, 4.4 * sq, dark, 0.4)
			-- a hood
			rect(-0.4, -0.7, 7.8, 0.9, dark)
			rect(0.6, -1.3, 5.8, 0.7, dark)
			if leaf then
				-- its leaf is a small cold flame
				rect(3.2, -2.3 - 0.2 * math.sin(t * 7), 0.6, 1.0, glow, 0.9)
				rect(3.4 + math.sin(t * 5) * 0.3, -3.0 - 0.2 * math.sin(t * 7), 0.4, 0.7, glow, 0.6)
			end
			-- no feet: it trails off into smoke
			for i = 0, 3 do
				local q = (t * 0.9 + i * 0.25) % 1
				rect(0.6 + i * 1.6 + math.sin(t * 3 + i) * 0.3, 4.4 * sq + q * 1.8, 1.1 * (1 - q) + 0.2, 0.5, dark, 0.8 * (1 - q))
			end
			ops = front
			-- its eyes are the only light on it
			if t % 3.7 < 3.55 then
				rect(1.5, 1.4 * sq, 1.0, 1.1 * sq, glow)
				rect(4.5, 1.4 * sq, 1.0, 1.1 * sq, glow)
			end
			return oy, true, nil
		end,
		-- it works unseen: three tenths of any charge under 20 comes back
		-- (the brute's is the other way round: a fifth of the big ones)
		perk = function(cpu, _ram, _cap, _t)
			local drop = PK.cpu - cpu
			PK.cpu = cpu
			if drop >= 3 and drop < 20 then
				local back = math.max(1, math.floor(drop * 0.3))
				PK.cpu = cpu + back
				vise.log(string.format("%sshadow: a charge of %d went unseen, %d of it back", TAG, math.floor(drop), back))
				return back
			end
			return nil
		end,
		boot = function(secs, ok)
			if not ok then
				return secs, nil
			end
			local inside = math.random() < 0.35
			local n = math.min(secs, math.max(2, if inside then 2 else secs * 0.8))
			if n >= secs then
				return secs, nil
			end
			return n, T("ram_shadow_boot", if inside then T("ram_shadow_inside") else T("ram_shadow_slipped"), math.floor((1 - n / secs) * 100 + 0.5))
		end,
		-- every twelve seconds of a reformat it eats five seconds of the clock (one time in five, nine)
		fmt = function(dt, left, _total)
			local s = NB.sh
			if left > s.last + 1 then
				s.t, s.eat = 0.0, 0.0
			end
			s.last = left
			if s.eat > 0 then
				s.eat -= dt
				return s.per / 1.2 * dt, nil
			end
			s.t += dt
			if s.t >= 12 and left > 20 then
				s.t, s.eat = 0.0, 1.2
				s.per = if math.random() < 0.2 then 9 else 5
				return 0, T("ram_shadow_fmt", if s.per > 5 then T("ram_shadow_swallow") else T("ram_shadow_ate"), s.per)
			end
			return 0, nil
		end,
		ov = function(kind, t, ar, a, b, c)
			local s = NB.sh
			if kind == "boot" then
				-- the bar's front is in a dark cloud, and something looks out of it
				local fx = barx(ar, a)
				rect(fx - U * 2.5, c - U * 1.6, U * 5, U * 3.2 + 0.012, NB.dark, 0.9)
				rect(fx - U * 1.2, c - U * 0.4, U * 0.7, U * 0.7, NB.vio, 0.6 + 0.4 * math.sin(t * 6))
				rect(fx + U * 0.5, c - U * 0.4, U * 0.7, U * 0.7, NB.vio, 0.6 + 0.4 * math.sin(t * 6))
			elseif kind == "fmt" then
				for i = 0, 2 do
					local q = (t * 0.8 + i / 3) % 1
					rect(b - U * (1 + q * 7), c - U * (3 + i * 2.4), U * (2.2 - q), U * 0.5, NB.dark, 0.8 * (1 - q))
				end
				if s.eat > 0 then
					-- jaws on the bar's front
					local open = math.sin((1 - s.eat / 1.2) * math.pi)
					local fx = barx(ar, a)
					rect(fx - U, c - U * (1 + 3 * open), U * 6, U, NB.dark, 1)
					rect(fx - U, c + 0.012 + U * 3 * open, U * 6, U, NB.dark, 1)
					rect(fx + U * 3.2, c - U * (2.4 + 3 * open), U * 0.8, U * 0.8, NB.vio, 1)
					words(string.format("-%ds", s.per), ar * 0.95, c - U * 17, 0.04, NB.vio, true)
				end
			elseif kind == "flood" then
				-- it does not float: it lies on the water as a shadow does
				local u = 0.011
				if a < 7 or a > 19.4 then
					return
				end
				rect(b - u * 1.5, c + u * 3.8, u * 10, u * 0.7, NB.dark, 0.9)
				rect(b + u * 1.5, c + u * 4.6, u * 4, u * 0.4, NB.vio, 0.4 + 0.3 * math.sin(a * 3))
				if a % 4 < 1.2 then
					words("...", b + u * 9, c - u * 4, 0.024, 3)
				end
			elseif kind == "duel" then
				rect(-0.4, -0.7, 7.8, 0.9, NB.dark, a) -- a hood
				rect(0.7, -1.5, 5.6, 0.9, NB.dark, a)
				rect(-1.7, 0.3, 1.2, 3.8, NB.dark, a * 0.4) -- where it was a moment ago
				rect(-3.1, 0.9, 0.9, 2.8, NB.dark, a * 0.2)
				local pulse = 0.65 + 0.35 * math.sin(t * 6)
				rect(2.4, 1.3, 1.0, 1.4, NB.vio, a * pulse) -- lit eyes
				rect(5.1, 1.3, 1.0, 1.4, NB.vio, a * pulse)
				local q = (t * 0.9) % 1
				rect(1.2 + q * 0.6, -1.9 - q * 1.6, 0.4, 0.4, NB.vio, a * 0.7 * (1 - q))
				if type(b) == "number" then
					local l = if type(c) == "number" then c else 0
					rect(8.2, 2.0 - l, b, 0.6, NB.vio, a) -- a blade of dusk
					rect(8.2, 2.2 - l, b * 0.7, 0.2, NB.dark, a)
					rect(8.2 + b, 2.15 - l, 0.5, 0.3, NB.vio, a * 0.6)
				end
			end
		end,
	},
}

-- (0.53) seven more bots, from lib/larp_bots2.luau: its one function is given
-- the drawing tools and gives back the bots and what NB keeps for each
do
	local okb, make = pcall(require, "larp_bots2")
	local got: any = nil
	local why: any = make
	if okb and type(make) == "function" then
		local okm, res = pcall(make, {
			rect = rect, words = words, rgb = rgb, T = T, U = U, barx = barx, PK = PK,
			WHITE = WHITE, STEEL = STEEL, LEAF = LEAF, YELLOW = YELLOW,
			set = function(o: { any })
				ops = o
			end,
			log = function(line: string)
				vise.log(TAG .. line)
			end,
		})
		got = if okm then res else nil
		why = res
	end
	if type(got) == "table" and type(got.bots) == "table" then
		for i, b in ipairs(got.bots) do
			table.insert(BOTS, b)
			local n = #BOTS + 3
			for _, key in ipairs({ "glow", "halo", "drift", "reach", "wave", "theme" }) do
				(NB :: any)[key][n] = got[key][i]
			end
		end
	else
		vise.log(TAG .. "bots: lib/larp_bots2 not loaded: " .. tostring(why))
	end
end

local function num(v: any, d: number): number
	return if type(v) == "number" then v else d
end

-- ------------------------------------------------------------------ cctv --
-- ./cctv --connect: the businesses near you (the game's own list of places),
-- a short handshake game, then their cameras, live: the game's picture is
-- taken from where a security camera would hang, and it pans the way one does.
--
-- Where the cameras are. The game has no "security camera feed" a script can
-- ask for, and the names of its camera props are not known, so:
--   * hardware: any object near the place whose model is in MODELS (guessed
--     names, plus whatever ./cctv --tag has been pointed at). The view sits on
--     the object and turns with it if it turns.
--   * mounts worked out with rays from the place's map point: over the door on
--     the nearest wall, in the far corners of the room behind that wall (a
--     point with a roof over it), and on a pole out in the open looking back.
-- Every camera found and why is written to vise.log ("cctv:" lines).
--
-- While a feed is up the player stands frozen where the phone was taken out,
-- the map streams around the camera, and the readout (camera, REC, clock) is
-- drawn on the screen itself by this script: the phone is not in the picture.
-- Everything is put back when the feed is left, when Larp Bot stops asking for
-- frames (phone away, app closed), and on VISE's restore event.
local NO_HANDLE = string.rep("\0", 16)
local CAM_KIND = vise.joaat("DEFAULT_SCRIPTED_CAMERA")
local ROT_ZYX = 2 -- rotations here are pitch, roll, yaw in radians, as the game gives them

local function call(name: string, sig: string, ...: any): ...any
	return pcall(vise.native.call, name, sig, ...)
end

-- VISE keeps 16 log lines a tick from one script and drops the rest, and one
-- connect writes more than that: lines wait here and go out 12 a tick.
local LOGQ: { string } = {}
local function say(s: string)
	table.insert(LOGQ, TAG .. "cctv: " .. s)
end

local function hex(bytes: string): string
	local out = {}
	for i = 1, #bytes do
		out[i] = string.format("%02X", string.byte(bytes, i))
	end
	return table.concat(out)
end

local CC = {
	stage = "off", t = 0.0, sel = 1, places = {} :: { any }, place = nil :: any, cams = {} :: { any }, ci = 1,
	pos = 0.0, dir = 1, gate = 0.5, locks = 0, miss = 0,
	cam = nil :: number?, live = false, ped = nil :: any, vt = 0.0, cut = 0.0, nudge = 0.0, tilt = 0.0, zoom = false, nv = false,
	woke = false, wt = 0.0, wn = -1, planned = false, hold = nil :: any,
	away = nil :: any, awayno = false, thaw = 0, homed = false, link = false, roomless = false, roomseen = false, hops = {} :: { [string]: boolean }, wl = false, lt = -1.0, lp = 0.0, seen = {} :: { [string]: boolean }, nav = {} :: { [string]: boolean },
	tu = 0, tsub = "", want = nil :: any, rooms = {} :: { any }, rsave = false,
	clock = 0.0, idle = 0, stick_seen = false, fx = {} :: { any }, ev = {} :: { [string]: any }, aims = {} :: { any }, flash = "", ft = 0.0, camtype = 0 :: number?, preview = false, tags = {} :: { any }, skin = 1, hud = "", sub = "", models = {} :: { any }, guessed = false,
}

-- the game's kinds of place a business is looked for under, and what to call it
local KINDS = {
	{ "convenience", "24/7 store" }, { "electronics", "electronics store" }, { "pawn", "pawn shop" },
	{ "fastfood", "food counter" }, { "shops", "shop" }, { "enterprises", "business" },
	-- (guesses at more of the game's kinds: one that is not a kind of the game's simply finds nothing)
	{ "gunstore", "gun shop" }, { "gunshop", "gun shop" }, { "guns", "gun shop" }, { "weapons", "gun shop" }, { "ammunation", "gun shop" },
	{ "clothing", "clothes shop" }, { "liquor", "liquor store" }, { "bank", "bank" }, { "banks", "bank" }, { "fleeca", "bank" }, { "jewelry", "jeweller" }, { "gasstation", "gas station" },
	{ "pharmacy", "pharmacy" }, { "bar", "bar" }, { "restaurant", "restaurant" },
}
local function player(): (any, number?, number?, number?)
	local ok, ped = call("PLAYER::PLAYER_PED_ID", "->h")
	if not ok or ped == nil or ped == NO_HANDLE then
		return nil
	end
	local okc, x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, false)
	if not okc or type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then
		return nil
	end
	return ped, x, y, z
end

-- One ray. How far along it something solid is, where, and what was hit; nil for nothing.
local RB = { hit = buffer.create(8), where = buffer.create(32), normal = buffer.create(32), ent = buffer.create(32) }
local function ray(x1: number, y1: number, z1: number, x2: number, y2: number, z2: number, ignore: any): (number?, number?, number?, number?, any, number?, number?, number?)
	local ok, r = call("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE", "v3,v3,i32,h,i32->i32", x1, y1, z1, x2, y2, z2, 511, ignore or NO_HANDLE, 7)
	if not ok or type(r) ~= "number" or r == 0 then
		return nil
	end
	buffer.writei32(RB.hit, 0, 0)
	local ok2 = call("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->u32", r, RB.hit, RB.where, RB.normal, RB.ent, false)
	if not ok2 or buffer.readi32(RB.hit, 0) == 0 then
		return nil
	end
	local len = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2 + (z2 - z1) ^ 2)
	-- the three numbers of the point sit 8 bytes apart, or 4: the one that lies on the ray is right
	for _, step in ipairs({ 8, 4 }) do
		local x, y, z = buffer.readf32(RB.where, 0), buffer.readf32(RB.where, step), buffer.readf32(RB.where, step * 2)
		local d = math.sqrt((x - x1) ^ 2 + (y - y1) ^ 2 + (z - z1) ^ 2)
		if d == d and d <= len + 0.5 and (x ~= 0 or y ~= 0) then
			return d, x, y, z, string.sub(buffer.tostring(RB.ent), 1, 16), buffer.readf32(RB.normal, 0), buffer.readf32(RB.normal, step), buffer.readf32(RB.normal, step * 2)
		end
	end
	return nil
end

local function dirv(i: number, n: number): (number, number)
	local a = i * 2 * math.pi / n
	return math.cos(a), math.sin(a)
end

-- n rays round the compass from a point: how far each goes, the nearest, the farthest, how many hit
local function fan(x: number, y: number, z: number, n: number, reach: number, ped: any): ({ [number]: number }, number, number, number, number, number)
	local ds: { [number]: number } = {}
	local ni, nd, fi, fd, hits = 0, math.huge, 0, 0.0, 0
	for i = 0, n - 1 do
		local dx, dy = dirv(i, n)
		local d = ray(x, y, z, x + dx * reach, y + dy * reach, z, ped)
		if d ~= nil then
			hits += 1
		end
		local dist: number = d or reach
		ds[i] = dist
		if dist < nd then
			ni, nd = i, dist
		end
		if dist > fd then
			fi, fd = i, dist
		end
	end
	return ds, ni, nd, fi, fd, hits
end

-- a mount at x, y, z that looks at lx, ly, lz and pans sweep radians either way
local function add_cam(name: string, x: number, y: number, z: number, lx: number, ly: number, lz: number, sweep: number)
	local dx, dy, dz = lx - x, ly - y, lz - z
	local flat = math.max(0.1, math.sqrt(dx * dx + dy * dy))
	table.insert(CC.cams, { name = name, x = x, y = y, z = z, yaw = math.atan2(-dx, dy), pitch = math.atan2(dz, flat), sweep = sweep })
	say(string.format("mount '%s' at %.1f %.1f %.1f, looking %.0f deg, down %.0f deg", name, x, y, z, math.deg(math.atan2(-dx, dy)), -math.deg(math.atan2(dz, flat))))
end

-- a room round x, y (floor fz, ceiling at cz): one camera in its far corner, one across from it
local function room_cams(x: number, y: number, fz: number, cz: number, ped: any, label: string)
	local zc = math.min(cz - 0.35, fz + 2.9)
	local ds, _, _, fi, fd = fan(x, y, fz + 1.5, 12, 20, ped)
	local dx, dy = dirv(fi, 12)
	local r = math.max(0.3, fd - 0.6)
	add_cam(label, x + dx * r, y + dy * r, zc, x - dx, y - dy, fz + 1.0, 0.6)
	local oi, bi, bd = (fi + 6) % 12, 0, 0.0
	for k = -2, 2 do
		local j = (oi + k) % 12
		if ds[j] > bd then
			bi, bd = j, ds[j]
		end
	end
	if bd > 2.5 then
		local ex, ey = dirv(bi, 12)
		add_cam(label .. " b", x + ex * (bd - 0.6), y + ey * (bd - 0.6), zc, x - ex, y - ey, fz + 1.0, 0.6)
	end
end

-- A camera for something that hangs at ex, ey, ez: which way is "out from the
-- wall"? Sixteen ways round are tried. A way counts when the air is clear for
-- 1.2 m along it AND a look back from there finds a surface at the camera (so
-- it is not a way into the wall, where rays begin inside and see nothing).
-- Of those, the one with the most room ahead, its neighbours counted in, wins.
-- (0.9 took "away from the nearest wall", which sent three of five into or
-- along the wall.) The pan is narrowed where a side wall is close.
local function hang(name: string, ex: number, ey: number, ez: number, ignore: any, hd: number?): string
	local free: { [number]: number } = {}
	local good: { [number]: boolean } = {}
	for i = 0, 15 do
		local dx, dy = dirv(i, 16)
		-- (half a metre under the camera: at its own height the tops of shelves are in the way)
		local d = ray(ex + dx * 0.25, ey + dy * 0.25, ez - 0.5, ex + dx * 14, ey + dy * 14, ez - 0.5, ignore)
		local f: number = if d ~= nil then d + 0.25 else 14
		free[i] = f
		good[i] = false
		if f > 1.3 then
			local back = ray(ex + dx * 1.2, ey + dy * 1.2, ez, ex - dx * 0.7, ey - dy * 0.7, ez, ignore)
			good[i] = back ~= nil
		end
	end
	local bi, bs, any = 0, -1.0, false
	for pass = 1, 2 do
		for i = 0, 15 do
			if good[i] or pass == 2 then
				-- the longest way wins (down the long side of a room), its neighbours counting a little
				local sc = free[i] + (free[(i + 1) % 16] + free[(i + 15) % 16]) * 0.25
				if sc > bs then
					bi, bs, any = i, sc, true
				end
			end
		end
		if any then
			break
		end
	end
	local ox, oy = dirv(bi, 16)
	local how = string.format("%s, %.1f m clear ahead", if good[bi] then "wall found behind" else "no wall found behind (most open way)", free[bi])
	if not good[bi] and hd ~= nil then
		ox, oy, how = -math.sin(hd), math.cos(hd), "its own heading"
	end
	-- the pan stays off a wall close on either side
	local sweep = 0.55
	if math.min(free[(bi + 2) % 16], free[(bi + 14) % 16]) < 2.5 then
		sweep = 0.25
	end
	local out = math.min(0.35, math.max(0.1, free[bi] - 0.4))
	add_cam(name, ex + ox * out, ey + oy * out, ez - 0.1, ex + ox * 6, ey + oy * 6, ez - 2.5, sweep)
	return how
end

-- The game's own link between a place and its cameras. A shop that can be
-- robbed is a "robbery site", and a site has "fixtures" of 17 kinds (0..16),
-- each with a place in the world. How these three are called was read from
-- the game's code on 2026-12-18 (handlers at 0x4469040, 0x4469090, 0x4468ec0,
-- 0x4468e40 of build 1.0.2.1), not guessed:
--   _GET_LOADED_ROBBERY_SITE_COUNT  ->u32
--   _GET_LOADED_ROBBERY_SITE_INFO   i32 index, buf -> b    writes from byte 8: x y z (f32), f32, u32, u32, u64
--   _GET_ENTITY_FIXTURE_TYPE_COUNT  u32 site, u32 kind -> u32 (kinds over 16 answer 0)
--   _GET_ENTITY_FIXTURE_TRANSFORM   u32 site, u32 kind, u32 index, h (zeros), buf -> b
--                                   writes from byte 8: x y z (f32), 16 bytes at 24, u32 at 40
--                                   (the 16 bytes: 8 of the thing's own id, then its model.
--                                   Wall camera 0xF031198594174B3B, ceiling camera
--                                   0x0DBB54B0E7CB4895 at the first shop looked at.)
-- At that shop (2026-12-18): kind 0 = 8 cameras, kind 2 = 4 things at floor
-- height by the counter (tills, most likely), kinds 1, 3, 6 = one each in the
-- back room, kind 5 = 7 at floor height, kind 8 = 4 near the ceiling.
-- (_GET_ENTITY_ROBBERY_INFO and the *_ROBBERY_INFO ones read a type from the
-- buffer's first 8 bytes: do not call them with a plain buffer.)
-- Which kind is "camera" is learnt: the kind whose fixtures sit where known
-- cameras (found objects, F5 tags) are. It is kept in storage as cctv_type.
local SB = buffer.create(64)
local function site_fixtures(sx: number, sy: number, sz: number, own: number?): { any }
	local list: { any } = {}
	local ids: { number } = {}
	local function cand(id: any, why: string)
		if type(id) == "number" and id ~= 0 and not table.find(ids, id) and #ids < 4 then
			table.insert(ids, id)
			say(string.format("  site id %d (%s)", id, why))
		end
	end
	-- (until 0.19 the nearest site and every loaded site near by were all read: the
	-- jeweller's list came with the nine cameras of the bank next door.)
	if own ~= nil and own ~= 0 then
		cand(own, "the building's own")
	else
		local okn, near = call("SCRIPT::_GET_NEAREST_ROBBERY_SITE", "v3,f32,b,b->u32", sx, sy, sz, 150.0, false, false)
		say("nearest robbery site within 150 m of the place: " .. tostring(near) .. " (call ok " .. tostring(okn) .. ")")
		if okn then
			cand(near, "the nearest")
		end
	end
	local okc, n = call("SCRIPT::_GET_LOADED_ROBBERY_SITE_COUNT", "->u32")
	say("robbery sites loaded: " .. tostring(n) .. " (call ok " .. tostring(okc) .. ")")
	if okc and type(n) == "number" then
		for i = 0, math.min(n, 64) - 1 do
			buffer.fill(SB, 0, 0)
			local ok, got = call("SCRIPT::_GET_LOADED_ROBBERY_SITE_INFO", "i32,buf->b", i, SB)
			if ok and (got == true or got == 1) then
				local x, y, z = buffer.readf32(SB, 8), buffer.readf32(SB, 12), buffer.readf32(SB, 16)
				local d = math.sqrt((x - sx) ^ 2 + (y - sy) ^ 2 + (z - sz) ^ 2)
				if d < 250 or i < 6 then
					local a, b = buffer.readu32(SB, 24), buffer.readu32(SB, 28)
					say(string.format("  loaded site %d: at %.1f %.1f %.1f (%.0f m from the place), f %.2f, ids %d %d, tail %08X%08X", i, x, y, z, d,
						buffer.readf32(SB, 20), a, b, buffer.readu32(SB, 36), buffer.readu32(SB, 32)))
					if d < 120 and #ids == 0 then
						cand(a, "loaded site " .. i .. ", first id")
						cand(b, "loaded site " .. i .. ", second id")
					end
				end
			elseif not ok then
				say("  loaded site " .. i .. ": call failed: " .. tostring(got))
				break
			end
		end
	end
	local lines = 0
	for _, id in ipairs(ids) do
		for kind = 0, 16 do
			local okk, cnt = call("SCRIPT::_GET_ENTITY_FIXTURE_TYPE_COUNT", "u32,u32->u32", id, kind)
			if okk and type(cnt) == "number" and cnt > 0 then
				say(string.format("  site %d has %d fixture(s) of kind %d", id, cnt, kind))
				for idx = 0, math.min(cnt, 16) - 1 do
					buffer.fill(SB, 0, 0)
					local okt, got = call("SCRIPT::_GET_ENTITY_FIXTURE_TRANSFORM", "u32,u32,u32,h,buf->b", id, kind, idx, NO_HANDLE, SB)
					if okt and (got == true or got == 1) then
						local x, y, z = buffer.readf32(SB, 8), buffer.readf32(SB, 12), buffer.readf32(SB, 16)
						table.insert(list, { kind = kind, idx = idx, x = x, y = y, z = z, h = buffer.readstring(SB, 24, 16) })
						if lines < 90 then
							lines += 1
							say(string.format("    kind %d #%d at %.1f %.1f %.1f; 16 bytes %s; tail %d", kind, idx, x, y, z,
								hex(buffer.readstring(SB, 24, 16)), buffer.readu32(SB, 40)))
						end
					elseif lines < 90 then
						lines += 1
						say(string.format("    kind %d #%d: no place given (%s)", kind, idx, tostring(got)))
					end
				end
			elseif not okk then
				say("  fixture count call failed: " .. tostring(cnt))
				return list
			end
		end
	end
	return list
end

-- The camera's own turn, as data. A camera in the site's list is a real thing
-- in the world with a rotation of its own; the list gives its model but not a
-- handle, so short rays are sent at its point until one hits a thing of that
-- model (the way F5 finds them). Its heading is then known.
-- What is not known is which way the lens looks from that heading, per model.
-- That is learnt as evidence: every aim known to be right (an F5 tag's, an aim
-- saved with A) on a camera whose heading is known gives one "lens minus
-- heading" angle for its model. When two or more for a model agree within 25
-- degrees, every other camera of that model is aimed from its own heading.
-- Kept in storage as cctv_ev; each one is written to the log.
local PROBES = { { 0, 0, -0.6 }, { 0, 0, -1.1 }, { 0.8, 0, -0.5 }, { -0.8, 0, -0.5 }, { 0, 0.8, -0.5 }, { 0, -0.8, -0.5 }, { 0.5, 0, -0.3 }, { -0.5, 0, -0.3 }, { 0, 0.5, -0.3 }, { 0, -0.5, -0.3 }, { 0.4, 0.4, -0.4 }, { -0.4, -0.4, -0.4 }, { 0.4, -0.4, -0.4 }, { -0.4, 0.4, -0.4 } }
local function cam_entity(f: any, ped: any): (number?, string, any)
	local b = f.h
	local want = "0x"
	for i = 16, 9, -1 do
		want ..= string.format("%02X", string.byte(b, i))
	end
	local others = ""
	local near: any, near_model = nil, ""
	for _, o in ipairs(PROBES) do
		local _, _, _, _, e = ray(f.x + o[1], f.y + o[2], f.z + o[3], f.x - o[1] * 0.4, f.y - o[2] * 0.4, f.z - o[3] * 0.4, ped)
		if e ~= nil and e ~= NO_HANDLE then
			local okm, model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", e)
			if okm and string.upper(tostring(model)) == string.upper(want) then
				local okh, hd = call("ENTITY::GET_ENTITY_HEADING", "h->f32", e)
				local okf, vx, vy, vz = call("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", e)
				say(string.format("    its object found (model %s): heading %s deg, forward %s %s %s", want,
					if okh and type(hd) == "number" then string.format("%.0f", math.deg(hd)) else "?",
					if okf and type(vx) == "number" then string.format("%.2f", vx) else "?", if okf and type(vy) == "number" then string.format("%.2f", vy) else "?",
					if okf and type(vz) == "number" then string.format("%.2f", vz) else "?"))
				return if okh and type(hd) == "number" then hd else nil, want, e
			elseif okm then
				if not string.find(others, tostring(model), 1, true) then
					others ..= " " .. tostring(model)
				end
				-- (at the gun shop the list says model 0x3142D7F86EBD196B and the thing hit there is
				-- 0x58FFECC94E91E1CC: a thing whose own point is at the fixture's is taken as the camera)
				local okc, ex, ey, ez = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", e, false)
				if near == nil and okc and type(ex) == "number" and type(ey) == "number" and type(ez) == "number"
					and (ex - f.x) ^ 2 + (ey - f.y) ^ 2 + (ez - f.z) ^ 2 < 0.7 ^ 2 then
					near, near_model = e, tostring(model)
				end
			end
		end
	end
	if near ~= nil then
		local okh, hd = call("ENTITY::GET_ENTITY_HEADING", "h->f32", near)
		say(string.format("    its object found by where it is (model %s, the list says %s): heading %s deg", near_model, want,
			if okh and type(hd) == "number" then string.format("%.0f", math.deg(hd)) else "?"))
		return if okh and type(hd) == "number" then hd else nil, near_model, near
	end
	say("    its object (model " .. want .. ") was not hit by any ray" .. (if others ~= "" then "; hit instead:" .. others else ""))
	return nil, want, nil
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- what the evidence for a model says: the mean lens-minus-heading angle and pitch, or nothing
local function verdict(model: string): (number?, number?)
	local list = CC.ev[model]
	if type(list) ~= "table" then
		return nil
	end
	local sx, sy, sp, n = 0.0, 0.0, 0.0, 0
	for _, v in pairs(list) do
		sx, sy, sp, n = sx + math.cos(v[1]), sy + math.sin(v[1]), sp + v[2], n + 1
	end
	if n < 2 then
		return nil
	end
	local mean = math.atan2(sy, sx)
	for _, v in pairs(list) do
		if math.abs(wrap(v[1] - mean)) > math.rad(25) then
			return nil
		end
	end
	return mean, sp / n
end

local function evidence(c: any, why: string)
	if c.hd == nil or c.model == nil or c.key == nil then
		return
	end
	local id = string.format("%.0f %.0f %.0f", c.key[1], c.key[2], c.key[3])
	CC.ev[c.model] = CC.ev[c.model] or {}
	CC.ev[c.model][id] = { wrap(c.yaw - c.hd), c.pitch }
	pcall(vise.storage.set, "cctv_ev2", CC.ev)
	local n = 0
	for _ in pairs(CC.ev[c.model]) do
		n += 1
	end
	local m = verdict(c.model)
	say(string.format("evidence (%s): model %s, lens is %.0f deg from the heading; %d for this model; %s", why, c.model, math.deg(wrap(c.yaw - c.hd)), n,
		if m ~= nil then string.format("they AGREE on %.0f deg", math.deg(m)) else "no agreement yet"))
end

-- An aim the player set in a feed (right stick, then A) is that camera's from then on.
local function apply_aims()
	for _, c in ipairs(CC.cams) do
		local k = c.key or { c.x, c.y, c.z }
		c.key = k
		for _, a in ipairs(CC.aims) do
			if (a[1] - k[1]) ^ 2 + (a[2] - k[2]) ^ 2 + (a[3] - k[3]) ^ 2 < 0.6 ^ 2 then
				c.yaw, c.pitch, c.sweep, c.set = a[4], a[5], 0.3, true
				say(string.format("camera '%s' at %.1f %.1f %.1f: the aim you saved is used (%.0f deg, down %.0f)", c.name, c.x, c.y, c.z, math.deg(a[4]), -math.deg(a[5])))
			end
		end
	end
	-- aims the player saved are evidence for their model (an F5 tag's aim is not:
	-- it is only the face of the camera the ray happened to hit)
	for _, c in ipairs(CC.cams) do
		if c.set then
			evidence(c, "saved aim")
		end
	end
	-- every other camera whose object was found looks where the object does.
	-- The lens is at the BACK of the object's heading (heading + 180) unless
	-- saved aims for its model agree on another angle. Found 2026-12-18 at the
	-- first shop: the storage-room camera the player called right was 172 deg
	-- from its heading, the till camera 180 +- 13, and the three wall cameras'
	-- +180 looks out from the building, one of them exactly as its tag had it.
	-- (0.40) How far a camera sees along an aim before something is in the way,
	-- up to 8 m; its own object is left out of the test. Until 0.39 only the
	-- first 1.2 m of the heading was tested and anything nearer than 0.3 m was
	-- taken for the camera itself: a camera 0.2 m from a wall, with a heading
	-- into it, was then moved 0.3 m "forward", into the wall. In play that was
	-- the camera with black, missing surfaces while the shop's others were
	-- right. (At Lombank - Bayside four ceiling cameras of one model all have
	-- the same heading: for that model the heading is not where it looks.)
	local function sees(x: number, y: number, z: number, yaw: number, pitch: number, own: any): number
		local cp = math.cos(pitch)
		local d = ray(x, y, z, x - math.sin(yaw) * cp * 8, y + math.cos(yaw) * cp * 8, z + math.sin(pitch) * 8, own or NO_HANDLE)
		return d or 8.0
	end
	-- the widest open way round a point, at a camera's usual tilt
	local function widest(x: number, y: number, z: number, own: any): (number, number)
		local best, by = -1.0, 0.0
		for i = 0, 11 do
			local yaw = wrap(i * math.pi / 6)
			local d = sees(x, y, z, yaw, -0.38, own)
			if d > best then
				best, by = d, yaw
			end
		end
		return by, best
	end
	for _, c in ipairs(CC.cams) do
		if not c.set and c.hd ~= nil and c.model ~= nil and c.key ~= nil then
			local off, pitch = verdict(c.model)
			local yaw = wrap(c.hd + (off or math.pi))
			local k = c.key
			local kz = k[3] - 0.25
			local mine = sees(k[1], k[2], kz, yaw, pitch or -0.38, c.own)
			local worked = sees(c.x, c.y, c.z, c.yaw, c.pitch, c.own)
			if mine >= 2.5 or (off ~= nil and mine >= 1.2) then
				local fwd = math.min(0.3, math.max(0, mine - 0.5))
				c.x, c.y, c.z = k[1] - math.sin(yaw) * fwd, k[2] + math.cos(yaw) * fwd, kz
				c.yaw, c.pitch, c.sweep = yaw, pitch or -0.38, 0.45
				say(string.format("camera at %.1f %.1f %.1f aimed from its own heading (%s): %.0f deg, down %.0f; %.1f m clear", k[1], k[2], k[3],
					if off ~= nil then "angle learnt from saved aims" else "lens at the back of the heading", math.deg(c.yaw), -math.deg(c.pitch), mine))
			elseif worked >= 2.5 then
				say(string.format("camera at %.1f %.1f %.1f: its heading sees only %.1f m, the worked-out aim %.1f m: that one is kept (%.0f deg, down %.0f)", k[1], k[2], k[3], mine, worked, math.deg(c.yaw), -math.deg(c.pitch)))
			else
				local wy, wd = widest(k[1], k[2], kz, c.own)
				c.x, c.y, c.z = k[1], k[2], kz
				c.yaw, c.pitch, c.sweep = wy, -0.38, 0.3
				say(string.format("camera at %.1f %.1f %.1f: its heading sees %.1f m and the worked-out aim %.1f m: turned to the widest open way, %.0f deg (%.1f m clear)", k[1], k[2], k[3], mine, worked, math.deg(wy), wd))
			end
		end
	end
	-- and every camera that is not aimed by hand must see something: one that
	-- looks at a surface under 1.2 m away is turned to the widest open way
	for i, c in ipairs(CC.cams) do
		if not c.set then
			local d = sees(c.x, c.y, c.z, c.yaw, c.pitch, c.own)
			if d < 1.2 then
				local wy, wd = widest(c.x, c.y, c.z, c.own)
				if wd > d + 0.5 then
					say(string.format("camera %d ('%s') saw only %.1f m: turned from %.0f to %.0f deg (%.1f m clear)", i, tostring(c.name), d, math.deg(c.yaw), math.deg(wy), wd))
					c.yaw, c.pitch, c.sweep = wy, -0.38, 0.3
				else
					say(string.format("camera %d ('%s') sees only %.1f m and no way round it is better (%.1f m)", i, tostring(c.name), d, wd))
				end
			end
		end
	end
	-- (0.42, the player's idea) A real view is one that sees floor people can
	-- stand on. Nine rays go out through each camera's picture (three across,
	-- three down), and one counts when it ends at least 1.5 m away on a surface
	-- that faces up, at about the height of the floor under the camera (a
	-- counter top counts too). A camera that sees floor on none or one of the
	-- nine is turned to whichever of twelve directions sees the most.
	local function floor_seen(x: number, y: number, z: number, yaw: number, pitch: number, own: any, fz: number?): number
		local n = 0
		for a = -1, 1 do
			for j = 0, 2 do
				local q, p = yaw + a * 0.35, math.max(-1.35, pitch - j * 0.3)
				local cp = math.cos(p)
				local d, _hx, _hy, hz, _e, _nx, _ny, nz = ray(x, y, z, x - math.sin(q) * cp * 12, y + math.cos(q) * cp * 12, z + math.sin(p) * 12, own or NO_HANDLE)
				if d ~= nil and d >= 1.5 and hz ~= nil and nz ~= nil and nz > 0.7 and (fz == nil or (hz - fz > -0.8 and hz - fz < 1.4)) then
					n += 1
				end
			end
		end
		return n
	end
	for i, c in ipairs(CC.cams) do
		if not c.set then
			local fz: number? = nil
			local dd, _fx, _fy, fhz = ray(c.x, c.y, c.z - 0.4, c.x, c.y, c.z - 9, c.own or NO_HANDLE)
			if dd ~= nil and fhz ~= nil then
				fz = fhz
			end
			local s0 = floor_seen(c.x, c.y, c.z, c.yaw, c.pitch, c.own, fz)
			if s0 >= 2 then
				say(string.format("camera %d ('%s') sees floor on %d of 9 rays (floor %s under it)", i, tostring(c.name), s0, if fz ~= nil then string.format("%.1f m", c.z - fz) else "not found"))
			else
				local best, by = s0, c.yaw
				for k = 0, 11 do
					local yaw = wrap(k * math.pi / 6)
					local sc = floor_seen(c.x, c.y, c.z, yaw, -0.38, c.own, fz)
					if sc > best then
						best, by = sc, yaw
					end
				end
				if best >= 2 and best > s0 then
					say(string.format("camera %d ('%s') saw floor on %d of 9 rays: turned from %.0f to %.0f deg, where it sees floor on %d", i, tostring(c.name), s0, math.deg(c.yaw), math.deg(by), best))
					c.yawb, c.pitchb = c.yaw, c.pitch
					c.yaw, c.pitch, c.sweep = by, -0.38, 0.3
				else
					say(string.format("camera %d ('%s') sees floor on %d of 9 rays and no direction is better (best %d; floor %s under it)", i, tostring(c.name), s0, best, if fz ~= nil then string.format("%.1f m", c.z - fz) else "not found"))
				end
			end
		end
	end
end

-- Names for the cameras. The game has none for them: what it does say is which
-- room each camera's object is in (a number, 0 outdoors; GET_ROOM_KEY_FROM_ENTITY
-- "h->u32", read from the handler at 0x3e876e0) and where the site's other
-- fixtures are. From that: outdoors -> EXTERIOR and the way it faces; a room
-- where a camera has a till (kind 2) in sight -> SHOP FLOOR, and COUNTER for the
-- camera within 3 m of one; a room where one has a kind 1, 3 or 6 fixture in
-- sight -> OFFICE (at the first shop the player called that room the office);
-- any other room -> BACK ROOM. A room number that is the game's hash of a
-- plain word (ROOM_WORDS) takes that word instead, and says so in the log.
local lone = 0
local function _G_ROOM(): number
	lone += 1
	return lone
end
local ROOM_WORDS = { "office", "storage", "storeroom", "stockroom", "backroom", "back_room", "shop", "store", "main", "counter", "cashier", "lobby",
	"hallway", "corridor", "toilet", "bathroom", "restroom", "kitchen", "garage", "vault", "safe", "security", "manager", "staff", "staffroom", "cooler",
	"freezer", "warehouse", "entrance", "front", "back", "shopfloor", "shop_floor", "sales", "reception", "basement", "upstairs", "stairs", "closet", "utility" }
local WAYS = { "N", "NW", "W", "SW", "S", "SE", "E", "NE" }
local function name_cams()
	local rooms: { [number]: { any } } = {}
	local allzero = true
	for _, c in ipairs(CC.cams) do
		if c.room ~= nil and c.room ~= 0 then
			allzero = false
		end
	end
	for _, c in ipairs(CC.cams) do
		local k = c.key or { c.x, c.y, c.z }
		-- what it can see of the site's things
		c.till, c.safe = nil, nil
		for _, g in ipairs(CC.fx) do
			if g.kind ~= 0 and g.kind ~= 5 and g.kind ~= 8 and g.z < k[3] - 0.8 then
				local d = math.sqrt((g.x - k[1]) ^ 2 + (g.y - k[2]) ^ 2)
				if d < 8 then
					local len = math.sqrt(d * d + (g.z + 0.9 - (k[3] - 0.3)) ^ 2)
					local hit = ray(k[1], k[2], k[3] - 0.3, g.x, g.y, g.z + 0.9, NO_HANDLE)
					if hit == nil or hit > len * 0.8 then
						if g.kind == 2 then
							c.till = math.min(c.till or 99, d)
						else
							c.safe = math.min(c.safe or 99, d)
						end
					end
				end
			end
		end
		local out = false
		if c.room ~= nil and not allzero then
			out = c.room == 0
		else
			out = ray(k[1], k[2], k[3] + 0.3, k[1], k[2], k[3] + 9, NO_HANDLE) == nil and c.till == nil and c.safe == nil
		end
		if out then
			local ways = Lang.tbl("cctv_ways") or WAYS
			c.label = T("cctv_ext", ways[math.floor((math.deg(c.yaw) % 360) / 45 + 0.5) % 8 + 1])
		else
			local id: number = if c.room ~= nil and c.room ~= 0 then c.room else -(#CC.cams + _G_ROOM())
			rooms[id] = rooms[id] or {}
			table.insert(rooms[id], c)
		end
	end
	for id, list in pairs(rooms) do
		local label = T("cctv_back_room")
		local is_floor = false
		local till, safe = false, false
		for _, c in ipairs(list) do
			till, safe = till or c.till ~= nil, safe or c.safe ~= nil
		end
		if till then
			label, is_floor = T("cctv_shop_floor"), true
		elseif safe then
			label = T("cctv_office")
		end
		if id > 0 then
			for _, w in ipairs(ROOM_WORDS) do
				if vise.joaat(w) == id then
					label, is_floor = string.upper(w), false
					say("room " .. id .. " is the game's own word '" .. w .. "'")
				end
			end
		end
		for _, c in ipairs(list) do
			c.label = if is_floor and c.till ~= nil and c.till < 3 then T("cctv_counter") else label
		end
		say(string.format("room %d: %d camera(s), called %s", id, #list, label))
	end
	-- the same name twice gets numbers
	local count: { [string]: number } = {}
	local nth: { [string]: number } = {}
	for _, c in ipairs(CC.cams) do
		count[c.label] = (count[c.label] or 0) + 1
	end
	for _, c in ipairs(CC.cams) do
		if count[c.label] > 1 then
			nth[c.label] = (nth[c.label] or 0) + 1
			c.name = c.label .. " " .. nth[c.label]
		else
			c.name = c.label
		end
	end
end

local function save_aim()
	local c = CC.cams[CC.ci]
	if c == nil then
		return
	end
	c.yaw = (c.yaw + CC.nudge + math.pi) % (2 * math.pi) - math.pi
	c.pitch = math.clamp(c.pitch + CC.tilt, -1.4, 0.6)
	c.sweep, c.set = 0.3, true
	CC.nudge, CC.tilt, CC.vt = 0.0, 0.0, 0.0
	local k = c.key or { c.x, c.y, c.z }
	c.key = k
	for i = #CC.aims, 1, -1 do
		local a = CC.aims[i]
		if (a[1] - k[1]) ^ 2 + (a[2] - k[2]) ^ 2 + (a[3] - k[3]) ^ 2 < 0.6 ^ 2 then
			table.remove(CC.aims, i)
		end
	end
	table.insert(CC.aims, { k[1], k[2], k[3], c.yaw, c.pitch })
	while #CC.aims > 200 do
		table.remove(CC.aims, 1)
	end
	pcall(vise.storage.set, "cctv_aims", CC.aims)
	CC.flash, CC.ft = T("cctv_aim_saved"), 2.5
	evidence(c, "saved aim")
	say(string.format("aim saved for camera %d ('%s', key %.1f %.1f %.1f): %.0f deg, down %.0f; %d aim(s) kept", CC.ci, c.name, k[1], k[2], k[3], math.deg(c.yaw), -math.deg(c.pitch), #CC.aims))
end

local function plan_raw(place: any, ped: any)
	CC.cams = {}
	local sx, sy, sz = place.x, place.y, place.z
	-- The wall security camera is model 0xF031198594174B3B (F5 tags, 2026-12-18). -- vise-validate: model-hash
	-- (0.8 and 0.9 asked GET_CLOSEST_OBJECT_OF_TYPE for the camera model here: 26
	-- questions, nothing found, both times. The cameras are not "objects" to that
	-- call. The site's fixture list below is what finds them.)
	-- cameras the player has pointed out with ./cctv --tag: kept by where they are
	for _, g in ipairs(CC.tags) do
		local twice = false
		for _, c in ipairs(CC.cams) do
			if (c.x - g[1]) ^ 2 + (c.y - g[2]) ^ 2 + (c.z - g[3]) ^ 2 < 2.2 then
				twice = true
			end
		end
		if not twice and (g[1] - sx) ^ 2 + (g[2] - sy) ^ 2 < 70 * 70 and #CC.cams < 8 then
			add_cam(T("cctv_tagged_cam"), g[1], g[2], g[3], g[1] + g[4] * 6, g[2] + g[5] * 6, g[3] - 2.4, 0.55)
		end
	end
	-- the site's own fixtures: learn which kind is the cameras, then use that kind
	local okf, fx = pcall(site_fixtures, sx, sy, sz, place.site)
	if not okf then
		say("site fixtures faulted: " .. tostring(fx))
	elseif type(fx) == "table" then
		CC.fx = fx
		local votes: { [number]: number } = {}
		for _, f in ipairs(fx) do
			for _, c in ipairs(CC.cams) do
				if (c.x - f.x) ^ 2 + (c.y - f.y) ^ 2 + (c.z - f.z) ^ 2 < 1.8 ^ 2 then
					votes[f.kind] = (votes[f.kind] or 0) + 1
				end
			end
		end
		local bk, bv = -1, 0
		for kind, v in pairs(votes) do
			say(string.format("fixture kind %d sits where %d known camera(s) are", kind, v))
			if v > bv then
				bk, bv = kind, v
			end
		end
		if bk >= 0 and bk ~= CC.camtype then
			CC.camtype = bk
			pcall(vise.storage.set, "cctv_type", bk)
			say("LEARNT: fixture kind " .. bk .. " is the cameras; kept for every place from now on")
		end
		if CC.camtype ~= nil then
			local added = 0
			for _, f in ipairs(fx) do
				if f.kind == CC.camtype and #CC.cams < 10 then
					local twice = false
					local mine: any = nil
					for _, c in ipairs(CC.cams) do
						if (c.x - f.x) ^ 2 + (c.y - f.y) ^ 2 + (c.z - f.z) ^ 2 < 1.8 ^ 2 then
							twice, mine = true, c
						end
					end
					-- (0.11 tried the fixture's 16 bytes as an entity handle: the game says no such entity.)
					local turn = "at " .. string.format("%.1f %.1f %.1f", f.x, f.y, f.z)
					say(string.format("  camera fixture #%d: %s%s", f.idx, turn, if twice then " (tagged: the tag's aim is kept)" else ""))
					if not twice then
						added += 1
						-- a camera with a till or a safe close by watches it; any other looks out from its wall
						local tx, ty, tz, td = 0.0, 0.0, 0.0, 3.6
						for _, g in ipairs(fx) do
							if (g.kind == 1 or g.kind == 2 or g.kind == 3 or g.kind == 6) and g.z < f.z - 0.8 then
								local d = math.sqrt((g.x - f.x) ^ 2 + (g.y - f.y) ^ 2)
								if d > 0.6 and d < td then
									local cz = f.z - 0.3
									local len = math.sqrt(d * d + (g.z + 0.9 - cz) ^ 2)
									local hit = ray(f.x, f.y, cz, g.x, g.y, g.z + 0.9, ped)
									if hit == nil or hit > len * 0.8 then
										tx, ty, tz, td = g.x, g.y, g.z + 0.9, d
										say(string.format("    it has kind %d #%d in sight %.1f m away", g.kind, g.idx, d))
									end
								end
							end
						end
						if td < 3.6 then
							local ux, uy = (tx - f.x) / td, (ty - f.y) / td
							add_cam(T("cctv_cam_generic"), f.x + ux * 0.15, f.y + uy * 0.15, f.z - 0.3, tx, ty, tz, 0.3)
							say("    so it watches that")
						else
							say("    " .. hang(T("cctv_cam_generic"), f.x, f.y, f.z, ped, nil))
						end
						mine = CC.cams[#CC.cams]
					end
					if mine ~= nil then
						mine.key = { f.x, f.y, f.z }
						local e: any
						mine.hd, mine.model, e = cam_entity(f, ped)
						mine.own = e
						if e ~= nil then
							-- which room of the building the game has it in (0: none, outdoors)
							local okr, room = call("INTERIOR::GET_ROOM_KEY_FROM_ENTITY", "h->u32", e)
							if okr and type(room) == "number" then
								mine.room = room
							end
						end
					end
				end
			end
			say(string.format("the site's own camera list (kind %d) added %d more", CC.camtype, added))
		end
	end
	-- (0.46) Only the building's own cameras. Until 0.45 a place without any got
	-- mounts made up on its walls and ceiling; on a new install, where the
	-- cameras' fixture kind had not been learned yet, every place got those.
	if #CC.cams == 0 then
		say("no camera of its own found here: none are made up")
	end
end

-- A place's real name, if the game will give it. Three things are asked of an
-- id (a location, the location that encloses it, a robbery site), all read
-- from the game's code (handlers 0x3e92cd0, 0x4509c50, 0x3cd1d70, 0x3e928f0):
--   _TRY_GET_LOCATION_NAME_HASH     u32, buf -> b     one u32
--   _TRY_GET_LOCATION_DISPLAY_INFO  u32, b, buf -> b  24 bytes copied out of a table
--   _GET_ENCLOSING_LOCATION         u32 -> u32
-- Any of the 24 bytes that is an address is read as text with VISE's checked
-- read (it cannot crash). Text that looks like a label key goes through
-- _TEXT_LABEL_TO_STRING "str->str". Everything found is logged; the first
-- readable name is used.
local PROBED: { [number]: any } = {}
local DB = buffer.create(32)
local TB = buffer.create(128)
local function text_ok(t: any): boolean
	return type(t) == "string" and #t >= 3 and #t <= 48 and string.find(t, "[^\32-\126]") == nil
end

local function name_probe(id: number, what: string): string?
	if PROBED[id] ~= nil then
		return PROBED[id] or nil
	end
	PROBED[id] = false
	buffer.fill(DB, 0, 0)
	local okh, got = call("MISC::_TRY_GET_LOCATION_NAME_HASH", "u32,buf->b", id, DB)
	say(string.format("name of %s %d: name hash 0x%08X (answered %s, call ok %s)", what, id, buffer.readu32(DB, 0), tostring(got), tostring(okh)))
	for _, alt in ipairs({ false, true }) do
		buffer.fill(DB, 0, 0)
		local okd, there = call("MISC::_TRY_GET_LOCATION_DISPLAY_INFO", "u32,b,buf->b", id, alt, DB)
		if okd and there == true then
			say(string.format("  display info (%s): %s", tostring(alt), hex(buffer.readstring(DB, 0, 24))))
			-- bytes 8..11 and 12..15 are two text keys of the game's (the same pair for every shop of a chain)
			for off = 8, (if alt then 4 else 12), 4 do
				local key = buffer.readu32(DB, off)
				if key ~= 0 then
					local oke, exists = call("HUD::DOES_TEXT_LABEL_EXIST", "u32->b", key)
					buffer.fill(TB, 0, 0)
					local okt, got_ = call("VISE::_GET_TEXT_LABEL", "u32,buf,i32->b", key, TB, 127)
					local words_: any = got_
					if okt then
						local n = 0
						while n < 127 and buffer.readu8(TB, n) ~= 0 do
							n += 1
						end
						words_ = buffer.readstring(TB, 0, n)
					end
					say(string.format("    text key 0x%08X: exists %s (call ok %s); words %s (call ok %s)", key, tostring(exists), tostring(oke),
						if type(words_) == "string" then "'" .. words_ .. "'" else tostring(words_), tostring(okt)))
					if okt and text_ok(words_) and PROBED[id] == false then
						PROBED[id] = words_ :: string
					end
				end
			end
			for off = 0, 16, 8 do
				local lo, hi = buffer.readu32(DB, off), buffer.readu32(DB, off + 4)
				if hi > 0 and hi < 0x8000 and type(vise.memory) == "table" then
					local okr, t = pcall(vise.memory.read_string, string.format("0x%08X%08X", hi, lo))
					say(string.format("    bytes %d..%d are an address; as text: %s", off, off + 7, if okr and text_ok(t) then "'" .. tostring(t) .. "'" else "not readable text"))
					if okr and text_ok(t) then
						local name: string = t :: string
						if string.find(name, "[%l ]") == nil then
							-- all capitals and underscores: a label key, which the game can turn into words
							local okl, words_ = call("MISC::_TEXT_LABEL_TO_STRING", "str->str", name)
							say("    as a label it reads: " .. tostring(words_) .. " (call ok " .. tostring(okl) .. ")")
							if okl and text_ok(words_) and words_ ~= name then
								name = words_
							end
						end
						if PROBED[id] == false then
							PROBED[id] = name
						end
					end
				end
			end
		elseif not alt then
			say("  no display info (" .. tostring(there) .. ", call ok " .. tostring(okd) .. ")")
		end
	end
	return PROBED[id] or nil
end

-- A place's own robbery site, or 0. The game only has a site while its
-- building is loaded, and "the nearest site" to a place whose own is not
-- loaded is a neighbour's (0.20: the jeweller from 65 m got the food shop's
-- camera, the bar got the bank's nine). So the site must have a camera
-- within reach of the place's own point, or it is not this place's.
local function site_of(p: any): number
	local oks, site = call("SCRIPT::_GET_NEAREST_ROBBERY_SITE", "v3,f32,b,b->u32", p.x, p.y, p.z, if p.here then 150.0 elseif p.map and p.loc == nil then 90.0 else 60.0, false, false)
	if not oks or type(site) ~= "number" or site == 0 then
		return 0
	end
	local kind = CC.camtype or 0
	local okc, cnt = call("SCRIPT::_GET_ENTITY_FIXTURE_TYPE_COUNT", "u32,u32->u32", site, kind)
	local best = 1e9
	if okc and type(cnt) == "number" then
		for idx = 0, math.min(cnt, 16) - 1 do
			buffer.fill(SB, 0, 0)
			local okt, got = call("SCRIPT::_GET_ENTITY_FIXTURE_TRANSFORM", "u32,u32,u32,h,buf->b", site, kind, idx, NO_HANDLE, SB)
			if okt and (got == true or got == 1) then
				local d = math.sqrt((buffer.readf32(SB, 8) - p.x) ^ 2 + (buffer.readf32(SB, 12) - p.y) ^ 2)
				best = math.min(best, d)
			end
		end
	end
	local reach = if p.here then 35 elseif p.map and p.loc == nil then 45 else 18
	if best > reach then
		say(string.format("  '%s': nearest site %d has no camera within %d m of its point (nearest %.0f m): not its own", tostring(p.name), site, reach, best))
		return 0
	end
	return site
end

local function scan()
	CC.places = {}
	local ped, px, py, pz = player()
	if ped == nil or px == nil or py == nil or pz == nil then
		say("scan: no player")
		return
	end
	local found: { any } = {}
	local ck = Lang.tbl("cctv_kinds")
	for _, k in ipairs(KINDS) do
		local okl, loc = call("MISC::_FIND_CLOSEST_LOCATION_OF_TYPE", "v3,f32,u32->u32", px, py, pz, 150.0, vise.joaat(k[1]))
		if okl and type(loc) == "number" and loc ~= 0 then
			local okb, bx, by, bz = call("MISC::_GET_LOCATION_BLIP_COORDS", "u32,i32->v3", loc, 0)
			if okb and type(bx) == "number" and type(by) == "number" and type(bz) == "number" and not (bx == 0 and by == 0) then
				local d = math.sqrt((bx - px) ^ 2 + (by - py) ^ 2 + (bz - pz) ^ 2)
				if d <= 170 then
					table.insert(found, { name = (ck and ck[k[1]]) or k[2], kind = k[1], x = bx, y = by, z = bz, d = d, loc = loc })
				end
			end
		end
	end
	-- Every building the game has loaded WITH cameras, whatever kind it is.
	-- (Until 0.26 only the nearest place of each kind word above was looked
	-- at, so a second shop of a kind, or a shop of a kind not in the list,
	-- never showed.) Each loaded robbery site with cameras is a building; it
	-- stands where its cameras are, and it is named by the game's location
	-- nearest to them, if that location's own point is among them.
	local okc, nsite = call("SCRIPT::_GET_LOADED_ROBBERY_SITE_COUNT", "->u32")
	if okc and type(nsite) == "number" then
		local kind = CC.camtype or 0
		for i = 0, math.min(nsite, 24) - 1 do
			buffer.fill(SB, 0, 0)
			local ok, got = call("SCRIPT::_GET_LOADED_ROBBERY_SITE_INFO", "i32,buf->b", i, SB)
			if ok and (got == true or got == 1) then
				local id = buffer.readu32(SB, 24)
				local okn, cnt = call("SCRIPT::_GET_ENTITY_FIXTURE_TYPE_COUNT", "u32,u32->u32", id, kind)
				local cx, cy, cz, n = 0.0, 0.0, 0.0, 0
				local pts: { any } = {}
				if id ~= 0 and okn and type(cnt) == "number" then
					for idx = 0, math.min(cnt, 16) - 1 do
						buffer.fill(SB, 0, 0)
						local okt, gt = call("SCRIPT::_GET_ENTITY_FIXTURE_TRANSFORM", "u32,u32,u32,h,buf->b", id, kind, idx, NO_HANDLE, SB)
						if okt and (gt == true or gt == 1) then
							local x, y, z = buffer.readf32(SB, 8), buffer.readf32(SB, 12), buffer.readf32(SB, 16)
							cx, cy, cz, n = cx + x, cy + y, cz + z, n + 1
							table.insert(pts, { x, y })
						end
					end
				end
				if n > 0 then
					cx, cy, cz = cx / n, cy / n, cz / n - 1.5
					local d = math.sqrt((cx - px) ^ 2 + (cy - py) ^ 2 + (cz - pz) ^ 2)
					local e: any = { name = T("cctv_unlisted"), kind = "loaded site", x = cx, y = cy, z = cz, d = d, site = id }
					-- (a kind word the game does not know makes this call give the nearest location of any kind)
					local okl, loc = call("MISC::_FIND_CLOSEST_LOCATION_OF_TYPE", "v3,f32,u32->u32", cx, cy, cz, 40.0, vise.joaat("larp_any_kind"))
					if okl and type(loc) == "number" and loc ~= 0 then
						local okb, bx, by = call("MISC::_GET_LOCATION_BLIP_COORDS", "u32,i32->v3", loc, 0)
						if okb and type(bx) == "number" and type(by) == "number" then
							local near = 1e9
							for _, q in ipairs(pts) do
								near = math.min(near, math.sqrt((q[1] - bx) ^ 2 + (q[2] - by) ^ 2))
							end
							if near <= 18 then
								e.loc = loc
							end
							say(string.format("  loaded site %d: %d camera(s) round %.0f %.0f %.0f, %.0f m away; nearest location %d is %.0f m from its cameras%s", id, n, cx, cy, cz, d, loc, near, if near <= 18 then "" else " (not its own)"))
						end
					else
						say(string.format("  loaded site %d: %d camera(s) round %.0f %.0f %.0f, %.0f m away; no location near it", id, n, cx, cy, cz, d))
					end
					if d <= 250 then
						table.insert(found, e)
					end
				end
			end
		end
	end
	-- The map. A marker the player has set is a place too, however far: the
	-- game's location nearest the marker (within 80 m) is what is reached, or
	-- the marker's own spot if there is none. It is always a "far" place: its
	-- spot is loaded first, and it is used only if cameras of its own come up.
	local okw, act = call("MAP::IS_WAYPOINT_ACTIVE", "->b")
	if okw and (act == true or act == 1) then
		local okc, wx, wy, wz = call("MAP::_GET_WAYPOINT_COORDS", "->v3")
		if okc and type(wx) == "number" and type(wy) == "number" and type(wz) == "number" and not (wx == 0 and wy == 0) then
			local e: any = { name = T("cctv_map_marker"), kind = "map marker", x = wx, y = wy, z = if wz == 0 then pz else wz, d = 0.0, map = true }
			for _, tz in ipairs({ wz, pz, 10.0 }) do
				local okl, loc = call("MISC::_FIND_CLOSEST_LOCATION_OF_TYPE", "v3,f32,u32->u32", wx, wy, tz, 80.0, vise.joaat("larp_any_kind"))
				if e.loc == nil and okl and type(loc) == "number" and loc ~= 0 then
					local okb, bx, by, bz = call("MISC::_GET_LOCATION_BLIP_COORDS", "u32,i32->v3", loc, 0)
					if okb and type(bx) == "number" and type(by) == "number" and type(bz) == "number" and (bx - wx) ^ 2 + (by - wy) ^ 2 < 80 * 80 then
						e.loc, e.x, e.y, e.z = loc, bx, by, bz
					end
				end
			end
			e.d = math.sqrt((e.x - px) ^ 2 + (e.y - py) ^ 2)
			say(string.format("map marker at %.0f %.0f %.0f: %s, %.0f m away", wx, wy, wz, if e.loc ~= nil then "location " .. e.loc .. " at " .. string.format("%.0f %.0f %.0f", e.x, e.y, e.z) else "no location within 80 m", e.d))
			table.insert(found, e)
		else
			say("map marker: active, but no coordinates (" .. tostring(wx) .. ")")
		end
	end
	-- the spot the player stands on reaches a building the game has no kind for above
	table.insert(found, { name = T("cctv_near_me"), x = px, y = py, z = pz, d = 0.001, here = true })
	table.sort(found, function(a: any, b: any): boolean
		-- (the map marker first: it is what the player asked for)
		return (if a.here then 1e9 elseif a.map then -1 else a.d) < (if b.here then 1e9 elseif b.map then -1 else b.d)
	end)
	-- One entry a building: places whose nearest robbery site (within 80 m of
	-- their own point) is the same site are the same building. (0.15 listed a
	-- gun shop three times: as "shop", as "pawn shop" and as "building near me".)
	local sites: { [number]: boolean } = {}
	for _, p in ipairs(found) do
		if p.site == nil then
			p.site = site_of(p)
		end
		local keep = true
		if p.site ~= 0 then
			keep = not sites[p.site]
			sites[p.site] = true
		elseif p.here then
			-- no building with cameras of its own here: worth listing only for tagged cameras
			keep = false
			for _, g in ipairs(CC.tags) do
				if (g[1] - px) ^ 2 + (g[2] - py) ^ 2 < 70 * 70 then
					keep = true
				end
			end
			p.name = T("cctv_tagged_near")
		elseif p.loc ~= nil then
			-- Its building is not loaded (too far), or has no cameras. If the game
			-- has a name for it, it is offered as "far": choosing it loads that
			-- spot first (the "wake" stage), and it is used only if its own
			-- cameras then come up.
			keep = false
			local far = name_probe(p.loc, "location") or (if p.map then T("cctv_map_marker") else nil)
			if far ~= nil then
				keep = true
				for _, q in ipairs(CC.places) do
					if q.loc == p.loc or q.name == far then
						keep = false
					end
				end
				p.far = keep
			end
		elseif p.map then
			keep, p.far = true, true
		else
			keep = false
		end
		if keep then
			-- its real name, if the game gives one
			local real: string? = nil
			if p.site ~= 0 then
				local kinds = ""
				for _, q in ipairs(found) do
					if q.loc ~= nil and q.site == nil then
						q.site = site_of(q)
					end
					if q.loc ~= nil and q.site == p.site then
						kinds ..= string.format(" %s (%.0f m, location %d)", q.kind, q.d, q.loc)
						if real == nil then
							real = name_probe(q.loc, "location")
						end
					end
				end
				say("site " .. p.site .. " is claimed by:" .. kinds)
			end
			if real == nil and p.loc ~= nil then
				real = name_probe(p.loc, "location")
				local oke, enc = call("MISC::_GET_ENCLOSING_LOCATION", "u32->u32", p.loc)
				say("  enclosing location of " .. p.loc .. ": " .. tostring(enc))
				if real == nil and oke and type(enc) == "number" and enc ~= 0 and enc ~= p.loc then
					real = name_probe(enc, "enclosing location")
				end
			end
			if real == nil and p.site ~= 0 then
				real = name_probe(p.site, "robbery site")
			end
			if real ~= nil then
				p.name = real
			end
			say(string.format("place '%s' at %.0f %.0f %.0f, %.0f m away, robbery site %d", p.name, p.x, p.y, p.z, p.d, p.site))
			if p.loc ~= nil then
				-- how the game holds this place (to learn why some never bring a camera list up)
				local _, disc = call("MISC::_IS_DISCOVERED_CONTENT_LOCATION", "u32->b", p.loc)
				local _, unav = call("MISC::_IS_UNAVAILABLE_CONTENT_LOCATION", "u32->b", p.loc)
				local _, st = call("MISC::_GET_CONTENT_LOCATION_STATE", "u32->i32", p.loc)
				say(string.format("  location %d: discovered %s, unavailable %s, state %s", p.loc, tostring(disc), tostring(unav), tostring(st)))
			end
			table.insert(CC.places, p)
		end
	end
	say(string.format("scan from %.0f %.0f %.0f: %d place(s) listed of %d found", px, py, pz, #CC.places, #found))
end

-- The fallback for a shop whose camera list the game will not build from far
-- off (0.29-0.31: six marked shops to the north loaded their rooms and people,
-- but the game made no camera list for them while the player stood in the
-- south). The player is put, hidden, frozen and unhurtable, AWAY_UP metres
-- above the marked spot while that shop is being used, and is put back exactly
-- where they stood, facing the same way, when the far spot is let go
-- (far_drop: back to the list, giving up, leaving ./cctv, phone put away).
-- Where they stood is also kept in storage until they are back, so a game that
-- stops in between puts them back at its next start (on_tick).
local AWAY_UP = 30.0
local function away_back(why: string)
	local h = CC.away
	if h == nil then
		return
	end
	local ped = player()
	if ped == nil then
		-- home is kept: the next call, or the next start, puts the player back
		say("away: no player to put back yet (" .. why .. ")")
		return
	end
	CC.away = nil
	local okc, ec = call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", ped, h[1], h[2], h[3], false, false, false, 0.0)
	call("ENTITY::SET_ENTITY_HEADING", "h,f32->", ped, h[4])
	call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", ped, true)
	-- stays frozen and unhurtable for a moment, while the ground under home loads again (on_tick)
	CC.thaw = 45
	pcall(vise.storage.set, "cctv_home", {})
	say(string.format("away: player put back at %.1f %.1f %.1f, heading %.0f (%s): %s", h[1], h[2], h[3], h[4], why, if okc then "done" else tostring(ec)))
end
local function away_go(pl: any): boolean
	if CC.away ~= nil then
		return true
	end
	local ped, x, y, z = player()
	if ped == nil or x == nil or y == nil or z == nil then
		return false
	end
	local okv, inveh = call("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", ped, false, false, false)
	if not okv or inveh == true then
		say("away: not done: in a vehicle " .. tostring(inveh) .. " (call ok " .. tostring(okv) .. ")")
		return false
	end
	local okh, hd = call("ENTITY::GET_ENTITY_HEADING", "h->f32", ped)
	local home = { x, y, z, if okh and type(hd) == "number" then hd else 0.0 }
	pcall(vise.storage.set, "cctv_home", home)
	call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", ped, true)
	call("ENTITY::SET_ENTITY_INVINCIBLE", "h,b->", ped, true)
	call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", ped, false)
	local okc, ec = call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", ped, pl.x, pl.y, pl.z + AWAY_UP, false, false, false, 0.0)
	if not okc then
		-- the move was refused: everything is put back as it was
		call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", ped, true)
		call("ENTITY::SET_ENTITY_INVINCIBLE", "h,b->", ped, false)
		call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", ped, false)
		pcall(vise.storage.set, "cctv_home", {})
		say("away: the game refused the move: " .. tostring(ec))
		return false
	end
	CC.away, CC.thaw = home, 0
	say(string.format("away: player hidden and held %.0f m over '%s' (%.0f %.0f %.0f); home is %.1f %.1f %.1f, heading %.0f", AWAY_UP, tostring(pl.name), pl.x, pl.y, pl.z + AWAY_UP, home[1], home[2], home[3], home[4]))
	return true
end

-- A far spot, held loaded in full. A streaming focus alone brings a place's
-- data and models (0.24: the bar 137 m off came up as bare models, no
-- textures); the game's "HD area" and a load scene on the same spot ask for
-- the full-detail versions as well.
local function far_hold(x: number, y: number, z: number, radius: number)
	call("STREAMING::SET_FOCUS_POS_AND_VEL", "v3,v3->", x, y, z, 0.0, 0.0, 0.0)
	local okh, eh = call("STREAMING::SET_HD_AREA", "v3,f32->", x, y, z, radius)
	call("STREAMING::LOAD_SCENE_STOP", "->")
	local okl, started = call("STREAMING::LOAD_SCENE_START_SPHERE", "v3,f32,i32->b", x, y, z, radius, 0)
	say(string.format("hold: %.0f %.0f %.0f within %.0f m: hd area %s, load scene %s (call ok %s)", x, y, z, radius, if okh then "set" else tostring(eh), tostring(started), tostring(okl)))
	-- The people. (0.25: the far bar had its textures and its bartender, who
	-- belongs to the place, but no customers: the game fills a place with
	-- passers-by only round the player.) The game's "pop control sphere" moves
	-- that centre; it is a temporary one, so it is set again every tick while
	-- the spot is held (on_tick), and the crowd is asked for at once.
	CC.hold = { x, y, z, radius }
	local oks, es = call("PED::_SET_TEMPORARY_POP_CONTROL_SPHERE", "v3,f32->", x, y, z, radius)
	local okr, er = call("POPULATION::_FORCE_POPULATION_REFRESH_AT_COORDS", "v3,i32->", x, y, z, 0)
	local okf, ef = call("PED::INSTANTLY_FILL_PED_POPULATION", "->")
	say(string.format("hold: people: sphere %s, refresh %s, fill %s", if oks then "set" else tostring(es), if okr then "asked" else tostring(er), if okf then "asked" else tostring(ef)))
end
-- the covered picture (a link being made, cameras being tuned) ends
local function cover_end()
	CC.link, CC.tsub = false, ""
	if CC.cam ~= nil and not CC.live then
		call("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", false, false, 0, true, false, 0)
		call("CAMERA::SET_CAM_ACTIVE", "i32,b->", CC.cam, false)
		call("CAMERA::DESTROY_CAM", "i32,b->", CC.cam, false)
		CC.cam = nil
	end
	if CC.ped ~= nil and CC.away == nil and CC.thaw <= 0 and not CC.live then
		call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", CC.ped, false)
	end
end
local function far_drop()
	if CC.hold ~= nil then
		CC.hold = nil
		call("PED::CLEAR_POP_CONTROL_SPHERE", "->")
	end
	call("STREAMING::CLEAR_FOCUS", "->")
	call("STREAMING::CLEAR_HD_AREA", "->")
	call("STREAMING::LOAD_SCENE_STOP", "->")
	away_back("far spot let go")
	if CC.link then
		cover_end()
	end
end

local function view_stop(why: string)
	if CC.cam ~= nil then
		call("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", false, false, 0, true, false, 0)
		call("CAMERA::SET_CAM_ACTIVE", "i32,b->", CC.cam, false)
		call("CAMERA::DESTROY_CAM", "i32,b->", CC.cam, false)
		CC.cam = nil
	end
	if CC.live then
		call("STREAMING::CLEAR_FOCUS", "->")
		if not CC.woke then
			call("STREAMING::CLEAR_HD_AREA", "->")
		end
		if CC.woke and CC.cams[1] ~= nil then
			-- a far building stays loaded between its feeds
			call("STREAMING::SET_FOCUS_POS_AND_VEL", "v3,v3->", CC.cams[1].x, CC.cams[1].y, CC.cams[1].z, 0.0, 0.0, 0.0)
		end
		if CC.nv then
			call("GRAPHICS::SET_NIGHTVISION", "b->", false)
		end
		if CC.ped ~= nil and CC.away == nil and CC.thaw <= 0 then
			call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", CC.ped, false)
		end
		say("feed closed: " .. why)
	end
	CC.live, CC.nv, CC.preview = false, false, false
end

local function view_start(): boolean
	local ped = player()
	local c = CC.cams[CC.ci]
	if ped == nil or c == nil then
		return false
	end
	if CC.cam == nil then
		local ok, cam = call("CAMERA::CREATE_CAMERA_WITH_PARAMS", "u32,v3,v3,f32,b,i32->i32", CAM_KIND, c.x, c.y, c.z, c.pitch, 0.0, c.yaw, 52.0, true, ROT_ZYX)
		if not ok or type(cam) ~= "number" or cam == 0 then
			say("the game made no camera: " .. tostring(cam))
			return false
		end
		CC.cam = cam
		call("CAMERA::SET_CAM_ACTIVE", "i32,b->", cam, true)
		call("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", true, false, 0, true, false, 0)
		call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", ped, true)
		CC.ped = ped
		say(string.format("feed open: camera %d of %d ('%s') at %s", CC.ci, #CC.cams, c.name, CC.place.name))
		if CC.woke then
			local okl, done = call("STREAMING::IS_LOAD_SCENE_LOADED", "->b")
			say("  the far spot's load scene is loaded: " .. tostring(done) .. " (call ok " .. tostring(okl) .. ")")
		end
		call("STREAMING::SET_HD_AREA", "v3,f32->", c.x, c.y, c.z, 60.0)
	end
	CC.live, CC.vt, CC.cut, CC.nudge, CC.tilt, CC.zoom = true, 0.0, 0.35, 0.0, 0.0, false
	CC.idle = 0
	return true
end

-- one tick of a live feed: where the camera is and which way it looks now
-- Places tried for a camera whose picture is in no room: metres out, metres up,
-- and which way out (a compass angle). (0.43 went only "forward" along the
-- camera's aim: that found camera 5's room at the near bank 0.3 m out, and
-- found nothing for camera 7 in 1 m.) Straight down first, then rings of eight
-- directions, each ring further out.
local ROOM_TRY: { { number } } = { { 0.0, 0.0, 0.0 }, { 0.0, -0.2, 0.0 }, { 0.0, -0.5, 0.0 } }
for _, out in ipairs({ 0.3, 0.6, 1.0, 1.5, 2.2 }) do
	for k = 0, 7 do
		table.insert(ROOM_TRY, { out, -0.3, k * math.pi / 4 })
	end
end

-- (0.45) Tuning. Which room does the game draw a picture from? A camera at
-- the ceiling can sit a hair outside its room, and its picture is then black
-- where surfaces should be (0.40 to 0.44, the near bank's cameras 5 and 7).
-- The game says which room the picture on screen is in (-1: none). 0.41 to
-- 0.44 asked that the first time a camera was SHOWN and moved it about in
-- front of the player. Now it is done for every camera of a building before
-- its first feed, under the covered screen: each camera's place is tried, a
-- place with no room is searched round (ROOM_TRY), what is found is kept in
-- storage (cctv_rooms) so the next visit asks nothing, and a camera no place
-- puts in a room is left out of the list.
local function room_known(c: any): any
	for _, r in ipairs(CC.rooms) do
		if math.abs(r[1] - c.x) < 0.06 and math.abs(r[2] - c.y) < 0.06 and math.abs(r[3] - c.z) < 0.06 then
			return r
		end
	end
	return nil
end

local function tune_start(): boolean
	local ped = player()
	local c = CC.cams[1]
	if ped == nil or c == nil then
		return false
	end
	if CC.cam == nil then
		local ok, cam = call("CAMERA::CREATE_CAMERA_WITH_PARAMS", "u32,v3,v3,f32,b,i32->i32", CAM_KIND, c.x, c.y, c.z, c.pitch, 0.0, c.yaw, 52.0, true, ROT_ZYX)
		if not ok or type(cam) ~= "number" or cam == 0 then
			say("tune: the game made no camera: " .. tostring(cam))
			return false
		end
		CC.cam = cam
		call("CAMERA::SET_CAM_ACTIVE", "i32,b->", cam, true)
		call("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", true, false, 0, true, false, 0)
	end
	call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", ped, true)
	CC.ped = ped
	CC.link, CC.tu, CC.lp, CC.idle = true, #CC.cams, 0.0, 0
	say(string.format("tune: %d camera(s) of '%s' to check, screen covered", #CC.cams, tostring(CC.place.name)))
	return true
end

-- one tick of it; true when every camera has its answer (the last one checked is camera 1)
local function tune_tick(dt: number): boolean
	local cam = CC.cam
	if cam == nil then
		return true
	end
	local c: any = nil
	while true do
		c = CC.cams[CC.tu]
		if c == nil then
			return true
		end
		if c.rs == nil and not c.rdone and c.ent == nil and not CC.roomless then
			local r = room_known(c)
			if r ~= nil then
				c.rdone, c.off, c.nor = true, { r[4], r[5], r[6] }, r[7] == 0
				CC.roomseen = true
			else
				local oki, inr = call("INTERIOR::GET_INTERIOR_AT_COORDS", "v3->i32", c.x, c.y, c.z - 0.6)
				c.ri = if oki and type(inr) == "number" then inr else 0
				if c.ri == 0 then
					c.rdone = true -- an outdoor camera: no room to be in
				else
					c.rs, c.rt, c.cf = 0, 0.0, false
				end
			end
		end
		if c.rdone or c.ent ~= nil or CC.roomless then
			CC.tu -= 1
		else
			break
		end
	end
	CC.tsub = T("cctv_tuning_sub", CC.tu, #CC.cams)
	local o = ROOM_TRY[c.rs + 1]
	local x, y, z = c.x - math.sin(o[3]) * o[1], c.y + math.cos(o[3]) * o[1], c.z + o[2]
	call("CAMERA::SET_CAM_COORD", "i32,v3,b->", cam, x, y, z, false)
	call("CAMERA::SET_CAM_ROT", "i32,v3,i32,b->", cam, c.pitch, 0.0, c.yaw, ROT_ZYX, false)
	call("STREAMING::SET_FOCUS_POS_AND_VEL", "v3,v3->", x, y, z, 0.0, 0.0, 0.0)
	c.rt += dt
	if CC.t < 0.6 or c.rt < (if c.rs == 0 or c.cf then 0.3 else 0.15) then
		return false
	end
	local okr, room = call("INTERIOR::GET_ROOM_KEY_FOR_GAME_VIEWPORT", "->i32")
	local okv, from = call("INTERIOR::GET_INTERIOR_FROM_PRIMARY_VIEW", "->i32")
	local inside = okr and type(room) == "number" and room ~= 0 and room ~= -1 and (not okv or from ~= 0)
	if not okr then
		c.rdone = true
	elseif inside and (c.rs == 0 or c.cf) then
		-- (a place off the camera's own is asked twice, 0.3 s apart: the answer can lag a step)
		c.rdone, CC.roomseen = true, true
		c.off = { x - c.x, y - c.y, z - c.z }
		table.insert(CC.rooms, { c.x, c.y, c.z, c.off[1], c.off[2], c.off[3], 1 })
		CC.rsave = true
		if c.rs > 0 then
			if c.yawb ~= nil then
				-- the aim it had before the floor rays turned it: those were sent from outside the room
				c.yaw, c.pitch = c.yawb, c.pitchb
			end
			say(string.format("tune: camera %d ('%s') had no room at its place; in room %s %.1f m out at %.0f deg, %.1f m down: kept there", CC.tu, tostring(c.name), tostring(room), o[1], math.deg(o[3]), -o[2]))
		end
	elseif inside then
		c.cf, c.rt = true, 0.0
	elseif c.rs + 1 < #ROOM_TRY then
		c.rs, c.rt, c.cf = c.rs + 1, 0.0, false
	else
		c.rdone, c.nor = true, true
		say(string.format("tune: camera %d ('%s'): none of %d places up to 2.2 m out puts its picture in a room", CC.tu, tostring(c.name), #ROOM_TRY))
	end
	return false
end

-- what the tuning found is acted on: cameras with no room leave the list
local function tune_end()
	local kept: { any } = {}
	local out = 0
	for _, c in ipairs(CC.cams) do
		if c.nor and CC.roomseen then
			out += 1
			if room_known(c) == nil then
				table.insert(CC.rooms, { c.x, c.y, c.z, 0, 0, 0, 0 })
				CC.rsave = true
			end
		else
			c.nor = nil
			table.insert(kept, c)
		end
	end
	if out > 0 and #kept == 0 then
		say("tune: no camera's picture is in a room: all kept as they are")
	elseif out > 0 then
		CC.cams = kept
	elseif not CC.roomseen then
		for _, c in ipairs(CC.cams) do
			if c.rs ~= nil then
				-- cameras were asked and the game named no room for any: the answer says nothing on this build
				CC.roomless = true
			end
		end
	end
	if CC.rsave then
		CC.rsave = false
		while #CC.rooms > 300 do
			table.remove(CC.rooms, 1)
		end
		pcall(vise.storage.set, "cctv_rooms", CC.rooms)
	end
	CC.place.tuned = true
	say(string.format("tune: done in %.1f s: %d camera(s) kept, %d left out (rooms named this session: %s)", CC.t, #CC.cams, out, tostring(CC.roomseen)))
end

local function view_tick(dt: number)
	local c = CC.cams[CC.ci]
	local cam = CC.cam
	if c == nil or cam == nil then
		return
	end
	CC.vt += dt
	CC.cut = math.max(0, CC.cut - dt)
	local x, y, z, yaw, pitch = c.x, c.y, c.z, c.yaw, c.pitch
	local follows = false
	if c.ent ~= nil then
		-- a real camera object: sit on it, and turn with it if it turns
		local ok, ex, ey, ez = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", c.ent, false)
		local okr, rx, _ry, rz = call("ENTITY::GET_ENTITY_ROTATION", "h,i32->v3", c.ent, ROT_ZYX)
		if ok and type(ex) == "number" and type(ey) == "number" and type(ez) == "number" and okr and type(rz) == "number" then
			if c.rz0 == nil then
				c.rz0 = rz
			elseif math.abs(rz - c.rz0) > 0.02 and not c.moves then
				c.moves = true
				say("this hardware camera turns by itself: the feed follows it")
			end
			yaw, pitch = rz, (if type(rx) == "number" then rx else 0) - 0.3
			x, y, z = ex - math.sin(yaw) * 0.3, ey + math.cos(yaw) * 0.3, ez - 0.05
			c.x, c.y, c.z = x, y, z
			follows = c.moves == true
		end
	end
	-- the right stick looks around: all the way round, to set an aim. It is read
	-- through the game's own look controls (VISE's pad calls saw nothing of the
	-- player's controller in 0.12; Larp Bot reads its sticks this way too), with
	-- VISE's reading as a second source. In the game's, down and right are positive.
	local ax, ay = 0.0, 0.0
	for i, hashes in ipairs({ { 0xA987235F, 0x3D23549A, 0xA6B769E9 }, { 0xD2047988, 0xEB4130DF, 0x27A5EBC0 } }) do
		local best = 0.0
		for _, h in ipairs(hashes) do
			for _, nat in ipairs({ "PAD::GET_CONTROL_UNBOUND_NORMAL", "PAD::GET_CONTROL_NORMAL" }) do
				local ok, v = call(nat, "i32,u32->f32", 0, h)
				if ok and type(v) == "number" and math.abs(v) > math.abs(best) then
					best = v
				end
			end
		end
		if i == 1 then
			ax = best
		else
			ay = -best
		end
	end
	local okx, vx = pcall(vise.input.pad_axis, "RX")
	local oky, vy = pcall(vise.input.pad_axis, "RY")
	if okx and type(vx) == "number" and math.abs(vx) > math.abs(ax) then
		ax = vx
	end
	if oky and type(vy) == "number" and math.abs(vy) > math.abs(ay) then
		ay = vy
	end
	if math.abs(ax) > 0.15 then
		CC.nudge = (CC.nudge - ax * dt * 1.1 + math.pi) % (2 * math.pi) - math.pi
	end
	if math.abs(ay) > 0.15 then
		CC.tilt = math.clamp(CC.tilt + ay * dt * 0.7, -1.1, 0.9)
	end
	if (math.abs(ax) > 0.5 or math.abs(ay) > 0.5) and not CC.stick_seen then
		CC.stick_seen = true
		say("the right stick is being read")
	end
	if not follows then
		yaw += math.sin(CC.vt * 0.45) * c.sweep -- the slow sweep of a security camera
	end
	yaw += CC.nudge
	pitch = math.clamp(pitch + CC.tilt, -1.4, 0.6)
	-- where the tuning (above) found this camera's room
	if c.off ~= nil and c.ent == nil then
		x, y, z = x + c.off[1], y + c.off[2], z + c.off[3]
	end
	call("CAMERA::SET_CAM_COORD", "i32,v3,b->", cam, x, y, z, false)
	call("CAMERA::SET_CAM_ROT", "i32,v3,i32,b->", cam, pitch, 0.0, yaw, ROT_ZYX, false)
	call("CAMERA::SET_CAM_FOV", "i32,f32->", cam, if CC.zoom then 24.0 else 52.0)
	call("STREAMING::SET_FOCUS_POS_AND_VEL", "v3,v3->", x, y, z, 0.0, 0.0, 0.0)
	local okh, hh = call("CLOCK::GET_CLOCK_HOURS", "->i32")
	local okm, mm = call("CLOCK::GET_CLOCK_MINUTES", "->i32")
	CC.hud = string.format("CAM %02d/%02d  %s  -  %s", CC.ci, #CC.cams, string.upper(c.name), string.upper(CC.place.name))
	CC.sub = string.format("%02d:%02d   PAN %+04.0f   %s%s", if okh and type(hh) == "number" then hh else 0, if okm and type(mm) == "number" then mm else 0,
		math.deg(yaw - c.yaw), if CC.zoom then T("cctv_zoom") else "", if CC.nv then T("cctv_night") else "")
end

local function cctv_pick(info: any): any
	if CC.live then
		view_stop("picked again")
	end
	if math.min(num(info.cpu, 0), num(info.ram, 0)) < 15 then
		return T("cctv_needs_power")
	end
	scan()
	CC.stage, CC.t, CC.sel = "scan", 0.0, 1
	return true
end

local function head(title: string)
	rect(0, 0, 1, 0.045, 1, 1)
	words(title, 0.03, 0.008, 0.026, 5)
end

-- the loading scene's state (the scene itself is further down, with the screen drawing)
local AN = { name = "", count = 0 }

-- The loading scene, drawn by Larp Bot INTO the phone's display like every
-- other screen of this script (0.17 to 0.19 drew a scene of characters over
-- the game's picture, at a place worked out for the phone: it did not sit on
-- the phone). The bot is built of blocks, the way Larp Bot builds it; the
-- star is cut into rows; characters are the dust, the sparks and the words.
--
-- Every bot has ten ways of its own to break the star (five until 0.45), and
-- one is drawn by lot each time (never the same one twice running). The
-- first five of the first five bots:
--   classic  a slap, a typed command, a flying kick, its leaf thrown, three pings
--   wizard   a bolt, a ring of runes, lifted and dropped, a fireball, shrunk away
--   tree     a root, a storm of leaves, grown tall, a seed, sunlight
--   brute    one punch, the wrecking ball, a stomp, head first, a boulder
--   flyer    a dive, a gust, a loop, something dropped, its leaf for a saw
-- A move only sets the bot's pose and draws its own things; the bot, the star,
-- the burst and the words are the same code for all seventy.
-- (0.45) What becomes of the star is drawn by lot as well, six ways (SC.out):
-- blown to sparks, broken into small stars that bounce, fireworks, melted to
-- a puddle, turned into the bot's own kind of thing that drifts off (bits,
-- runes, leaves, rubble, feathers, snow, wisps), or pulled together and gone
-- as a shooting star. So is the scenery (SC.bg: mountains, a skyline, pines,
-- a moon and clouds, open sky; each bot has the one it likes and gets it
-- more often), with the bot's own weather in the air, and who is watching
-- (SC.pal: nobody, a bird that takes off, a cat that jumps, a small bot that
-- cheers).
-- Places are in UNITS from the bot's feet: x to the right, y up. The star
-- hangs at 21, 19; the display's left edge is near -13, its right near 35.
local SC = { out = 1, lo = 0, bg = 5, pal = 0, force = nil :: any, pre = 0.0, parts = {} :: { any }, born = false, told = false, move = 1, last = {} :: { [number]: number }, t = 0.0, ox = 0.0, oy = 0.0 }
local SC_U, SC_UX = 0.012, 0.021 -- one unit: of the display's height, and the same length as a part of its width
local SC_X0, SC_GY = 0.27, 0.78 -- the bot's feet on the display
local SC_HIT, SC_TEXT, SC_END = 1.9, 2.9, 4.6
local SC_SX, SC_SY = 21, 19
local SC_FLY = 5 -- how high the flyer hovers
local SC_BODY = { rgb(240, 128, 36), rgb(70, 130, 230), rgb(105, 150, 72) } -- classic, wizard, tree
local SC_GOLD, SC_HOT = rgb(255, 214, 64), rgb(255, 250, 225)
local SC_HAT, SC_ROOT = rgb(92, 60, 170), rgb(130, 92, 52)
local SC_CHARS = { "01*+10", "*~+.*'", "',.*',", "#x*+#x", "~-*'~-" }
local SC_SAY = {
	{ "$ ./slap", "$ kill -9 star", "$ ./kick --flying", "$ throw leaf", "$ ping -c 3 star" },
	{ "$ cast bolt", "$ cast runes", "$ cast lift; drop", "$ cast fireball", "$ cast shrink" },
	{ "$ grow root", "$ shed --storm", "$ grow --tall", "$ plant seed", "$ photosynth" },
	{ "$ ./punch", "$ ./wreck", "$ ./stomp", "$ ./headbutt", "$ ./boulder" },
	{ "$ ./dive", "$ ./gust", "$ ./loop", "$ ./drop", "$ ./saw" },
}
local function sc_ease(v: number): number
	v = math.clamp(v, 0, 1)
	return v * v * (3 - 2 * v)
end
-- eased, and straight, 0..1 between two moments of the scene's clock
local function sk(a: number, b: number): number
	return sc_ease((SC.t - a) / (b - a))
end
local function sl(a: number, b: number): number
	return math.clamp((SC.t - a) / (b - a), 0, 1)
end
local function mix(a: number, b: number, k: number): number
	return a + (b - a) * k
end
-- a block, by its middle, in units; cut at the display's edges
local function sB(x: number, y: number, w: number, h: number, colour: number, alpha: number?)
	local x1 = SC_X0 + SC.ox + (x - w / 2) * SC_UX
	local y1 = SC_GY + SC.oy - (y + h / 2) * SC_U
	local x2, y2 = x1 + w * SC_UX, y1 + h * SC_U
	x1, y1, x2, y2 = math.max(x1, 0), math.max(y1, 0.05), math.min(x2, 1), math.min(y2, 1)
	if x2 - x1 > 0.001 and y2 - y1 > 0.001 then
		rect(x1, y1, x2 - x1, y2 - y1, colour, alpha or 1)
	end
end
-- characters, by their left end and middle height, in units
local function sC(ch: string, x: number, y: number, size: number, colour: number)
	local px, py = SC_X0 + SC.ox + x * SC_UX, SC_GY + SC.oy - y * SC_U - size * 0.5
	if px > 0.01 and px < 0.94 and py > 0.05 and py < 0.95 then
		words(ch, px, py, size, colour)
	end
end
-- a five-pointed star in rows (its middle and its size in units)
local function sS(ux: number, uy: number, R: number, rot: number, colour: number, alpha: number)
	local cx, cy = SC_X0 + SC.ox + ux * SC_UX, SC_GY + SC.oy - uy * SC_U
	local px: { number }, py: { number } = {}, {}
	for k = 0, 9 do
		local q = rot - math.pi / 2 + k * math.pi / 5
		local r = if k % 2 == 0 then R else R * 0.42
		px[k + 1], py[k + 1] = math.cos(q) * r, math.sin(q) * r
	end
	local rows = math.max(4, math.floor(R * 1.6))
	local hh = 2 * R / rows
	for i = 0, rows - 1 do
		local yy = -R + (i + 0.5) * hh
		local xs: { number } = {}
		for k = 1, 10 do
			local x1, y1 = px[k], py[k]
			local x2, y2 = px[k % 10 + 1], py[k % 10 + 1]
			if (y1 <= yy and y2 > yy) or (y2 <= yy and y1 > yy) then
				table.insert(xs, x1 + (x2 - x1) * (yy - y1) / (y2 - y1))
			end
		end
		table.sort(xs)
		for j = 1, #xs - 1, 2 do
			local a, b = cx + xs[j] * SC_UX, cx + xs[j + 1] * SC_UX
			a, b = math.max(a, 0), math.min(b, 1)
			if b - a > 0.003 then
				rect(a, cy + (yy - hh / 2) * SC_U, b - a, hh * SC_U * 1.05, colour, alpha)
			end
		end
	end
end

-- something thrown between two moments: how far along (0..1) and where it is, h the height of its arc
local function sF(t0: number, t1: number, x1: number, y1: number, x2: number, y2: number, h: number): (number, number, number)
	local q = sl(t0, t1)
	return q, mix(x1, x2, q), mix(y1, y2, q) + math.sin(math.pi * q) * h
end

-- The moves. P is the bot's pose: dx and lift (where its feet are), lean,
-- arm (degrees: 90 hangs down, 0 points at the star, 270 straight up), grow
-- (longer legs), eyes (1 shut, 2 wide), kick, noleaf, spin, flap. S is the
-- star: x, y, scale, rot, col (its colour), a. P.gone leaves the bot out.
-- Both are as the move leaves them at the moment of the hit; the bot goes
-- back to rest by itself afterwards.
local SC_MOVES: { { (any, any) -> () } } = {
	{ -- classic
		function(P: any, S: any) -- a slap
			local w, s = sk(0.5, 1.3), sk(SC_HIT - 0.2, SC_HIT)
			P.lean, P.arm = -1.2 * w + 3.4 * s, 90 + 140 * w + 120 * s
		end,
		function(P: any, S: any) -- a command typed, and sent
			local n = math.floor(sl(0.4, 1.2) * 14)
			P.arm = 50 + math.sin(SC.t * 30) * 12 * (1 - sl(1.2, 1.3))
			if SC.t < SC_HIT + 0.4 then
				sC(string.sub("$ kill -9 star", 1, n), -10, 32, 0.026, 1)
			end
			local q = sl(1.3, SC_HIT)
			if q > 0 then
				P.arm = 350
				if q < 1 then
					sC(">>>", mix(4, 11, q), mix(28, 20, q), 0.03, 3)
				end
			end
		end,
		function(P: any, S: any) -- a flying kick
			local w, s = sk(0.5, 1.1), sk(1.2, SC_HIT)
			P.lean, P.dx, P.arm = -1.5 * w + 2.5 * s, 10 * s, 90 + 110 * w
			P.lift = math.sin(math.pi * math.min(1, s * 0.8)) * 9
			P.kick = s
		end,
		function(P: any, S: any) -- its leaf, thrown and caught again
			P.arm = 90 + 170 * sk(0.4, 0.8) + 80 * sk(0.85, 1.05)
			local q = sl(1.0, SC_HIT)
			if q > 0 then
				local back = sl(SC_HIT, SC_HIT + 0.9)
				P.noleaf = back < 1
				local x, y = mix(2, SC_SX, q), mix(27, SC_SY, q) + math.sin(math.pi * q) * 7
				if back > 0 then
					x, y = mix(SC_SX, 2, back), mix(SC_SY, 27, back) - math.sin(math.pi * back) * 5
				end
				if back < 1 then
					local flip = math.floor(SC.t * 14) % 2 == 0
					sB(x, y, if flip then 2.8 else 1.3, if flip then 1.3 else 2.6, LEAF, 1)
				end
			end
		end,
		function(P: any, S: any) -- three pings
			P.arm = 350
			for i = 0, 2 do
				local t0 = 0.7 + i * 0.4
				local q = sl(t0, t0 + 0.4)
				if q > 0 and q < 1 then
					sB(mix(14, SC_SX - 5, q), mix(14.5, SC_SY - 1, q), 1.5, 1.5, 3, 1)
					P.arm = 350 + (1 - q) * 25
					if q < 0.6 then
						sC("ping", -9, 31 - i * 3, 0.024, 2)
					end
				elseif q >= 1 and SC.t < t0 + 0.55 and i < 2 then
					S.rot = math.sin(SC.t * 50) * 0.18
					S.x = SC_SX + 0.6
				end
			end
		end,
	},
	{ -- wizard
		function(P: any, S: any) -- a bolt from the wand
			P.arm = 90 + 215 * sk(0.5, 1.2)
			if SC.t > SC_HIT - 0.3 and SC.t < SC_HIT + 0.08 then
				P.eyes = 2
				for i = 0, 5 do
					local q = (i + 0.5) / 6
					sB(mix(12, SC_SX - 3, q), mix(25, SC_SY, q) + (math.random() - 0.5) * 4, 2.3, 0.9, SC_HOT, 1)
				end
			end
		end,
		function(P: any, S: any) -- a ring of runes closes on it
			P.arm = 90 + 190 * sk(0.4, 0.9) + math.sin(SC.t * 6) * 8
			local q = sl(0.6, SC_HIT)
			if q > 0 and SC.t < SC_HIT then
				local r = mix(15, 7, q * q)
				for i = 0, 7 do
					local a = i * math.pi / 4 + SC.t * 3
					sC(if i % 2 == 0 then "+" else "*", SC_SX - 0.6 + math.cos(a) * r, SC_SY + math.sin(a) * r * 0.9, 0.028, 6)
				end
			end
		end,
		function(P: any, S: any) -- lifted, and dropped
			local up, down = sk(0.5, 1.3), sl(1.45, SC_HIT)
			S.y = SC_SY + 14 * up - (SC_SY + 14 - 7) * down * down
			P.arm = 90 + 230 * up - 250 * down
			if up > 0 and down <= 0 then
				sC("'", S.x - 4, S.y - 9, 0.024, 6)
				sC("'", S.x + 3, S.y - 10.5, 0.024, 6)
			end
		end,
		function(P: any, S: any) -- a fireball
			local ch, th = sl(0.5, 1.25), sl(1.3, SC_HIT)
			P.arm = 90 + 215 * sk(0.4, 0.8) + 40 * sk(1.25, 1.4)
			if ch > 0 and SC.t < SC_HIT then
				local x, y, sz = 12.0, 25.0, 0.8 + 2.6 * ch
				if th > 0 then
					x, y = mix(13, SC_SX - 4, th), mix(22, SC_SY, th) + math.sin(math.pi * th) * 5
					sC("~", x - 4, y, 0.026, 7)
				end
				sB(x, y, sz, sz, 7, 1)
				sB(x, y, sz * 0.5, sz * 0.5, SC_HOT, 1)
			end
		end,
		function(P: any, S: any) -- shrunk to nothing
			P.arm = 90 + 210 * sk(0.4, 0.8) + math.sin(SC.t * 9) * 16
			local q = sk(0.9, SC_HIT)
			S.scale, S.rot = 7 - 5 * q, q * q * 6
			if q > 0 and SC.t < SC_HIT then
				local r = mix(11, 3, q)
				for i = 0, 4 do
					local a = i * 1.257 + SC.t * 5
					sC("~", SC_SX - 0.6 + math.cos(a) * r, SC_SY + math.sin(a) * r, 0.024, 6)
				end
			end
		end,
	},
	{ -- tree
		function(P: any, S: any) -- a root, along under the ground and up
			P.lean = -1 * sk(0.4, 0.8)
			if SC.t < SC_HIT then
				P.eyes = 1
			end
			local run, up = sk(0.6, 1.4), sk(1.45, SC_HIT)
			if run > 0 and SC.t < SC_HIT + 0.7 then
				local x2 = mix(2, SC_SX, run)
				sB((2 + x2) / 2, 0.5, x2 - 2, 1.0, SC_ROOT, 1)
				for i = 1, 3 do
					sB(mix(2, x2, i / 4), 1.1 + math.sin(SC.t * 8 + i) * 0.3, 1.3, 0.8, SC_ROOT, 1)
				end
				if up > 0 then
					local hgt = 12 * up
					sB(SC_SX, hgt / 2, 1.7, hgt, SC_ROOT, 1)
					sB(SC_SX, hgt + 0.4, 3.2, 1.2, LEAF, 1)
				end
			end
		end,
		function(P: any, S: any) -- a storm of leaves
			P.arm = 90 + 250 * sk(0.4, 0.8)
			for i = 0, 9 do
				local t0 = 0.6 + i * 0.09
				local q = sl(t0, t0 + 0.5)
				if q > 0 and q < 1 then
					sB(mix(3, SC_SX - 4, q), mix(26, SC_SY, q) + math.sin(q * 9 + i * 2) * 3, 1.7, 0.8, LEAF, 1)
				end
			end
		end,
		function(P: any, S: any) -- it grows, and comes down on it
			local g, s = sk(0.5, 1.4), sk(SC_HIT - 0.25, SC_HIT)
			P.grow, P.arm, P.lean = 13 * g, 90 + 180 * g + 130 * s, 3 * s
		end,
		function(P: any, S: any) -- a seed, and what comes out of it
			P.arm = 90 + 170 * sk(0.4, 0.8) + 80 * sk(0.85, 1.0)
			local q = sl(1.0, 1.5)
			if q > 0 and q < 1 then
				sB(mix(12, SC_SX, q), mix(15, SC_SY, q) + math.sin(math.pi * q) * 8, 1, 1, SC_ROOT, 1)
			end
			local sp = sk(1.5, SC_HIT)
			if sp > 0 and SC.t < SC_HIT + 0.15 then
				S.rot = math.sin(SC.t * 40) * 0.1
				for i = 0, 3 do
					local a = i * 1.571 + 0.6
					sB(SC_SX + math.cos(a) * 5 * sp, SC_SY + math.sin(a) * 5 * sp, 1 + 2 * sp, 1 + 2 * sp, LEAF, 1)
				end
			end
		end,
		function(P: any, S: any) -- sunlight, taken in and sent on
			local sun, sh = sk(0.4, 1.2), sl(1.3, SC_HIT)
			P.arm = if sh > 0 then 345 else 90 + 180 * sun
			if sun > 0 and SC.t < 1.4 then
				P.eyes = 1
				sB(0, 37, 8, 46, YELLOW, 0.22 * sun)
			end
			if sh > 0 and sh < 1 then
				local x, y = mix(8, SC_SX - 5, sh), mix(15, SC_SY, sh)
				sB(x, y, 4, 1.6, JUICE, 1)
				sB(x - 3.4, y, 2.2, 1, JUICE, 0.5)
			end
		end,
	},
	{ -- brute
		function(P: any, S: any) -- one punch
			local w, s = sk(0.5, 1.2), sk(SC_HIT - 0.18, SC_HIT)
			P.lean, P.dx, P.arm = -2.5 * w + 5 * s, 5 * s, 90 + 90 * w + 175 * s
		end,
		function(P: any, S: any) -- the wrecking ball
			P.arm = 90 - 40 * sk(0.4, 0.8)
			local q = sl(0.6, SC_HIT)
			if q > 0 and SC.t < SC_HIT + 0.7 then
				local th = math.rad(mix(-48, 17.6, q * q) + math.max(0, SC.t - SC_HIT) * 70)
				local ax, ay, L = 8, 60, 43
				for i = 1, 6 do
					sB(ax + math.sin(th) * L * i / 7, ay - math.cos(th) * L * i / 7, 0.7, 1.7, STEEL, 1)
				end
				sB(ax + math.sin(th) * L, ay - math.cos(th) * L, 5.6, 5.6, CASE, 1)
				sB(ax + math.sin(th) * L - 1, ay - math.cos(th) * L + 1.2, 1.6, 1.2, STEEL, 1)
			end
		end,
		function(P: any, S: any) -- a stomp, and what it sends along the ground
			P.lift = math.sin(math.pi * sl(0.5, 1.15)) * 8
			P.arm = 90 + 180 * sk(0.5, 0.8) - 180 * sk(1.05, 1.15)
			local wv = sl(1.15, 1.7)
			if wv > 0 and wv < 1 then
				local x = mix(3, SC_SX, wv)
				sB(x, 1.2, 2.4, 2.4, STEEL, 1)
				sB(x - 2.2, 0.7, 1.6, 1.4, STEEL, 0.6)
			end
			local up = sk(1.7, SC_HIT)
			if up > 0 and SC.t < SC_HIT + 0.7 then
				sB(SC_SX, 6 * up, 4, 12 * up, STEEL, 1)
				sB(SC_SX, 12 * up + 0.8, 2, 1.6, STEEL, 1)
			end
		end,
		function(P: any, S: any) -- head first
			local w, s = sk(0.5, 1.1), sk(1.25, SC_HIT)
			P.lean, P.dx, P.arm = -2 * w + 5 * s, 11 * s, 90 + 110 * w
			if s > 0 then
				P.eyes = 1
				if s < 1 then
					sC("=", P.dx - 8, 4, 0.026, 2)
					sC("-", P.dx - 10, 8, 0.026, 2)
				end
			end
		end,
		function(P: any, S: any) -- a boulder
			local up, th = sk(0.5, 1.2), sl(1.35, SC_HIT)
			P.arm = 90 + 180 * up + 70 * sk(1.3, 1.45)
			P.lean = -1 * up + 2.5 * sk(1.3, 1.45)
			local x, y = mix(8, 3.4, up), mix(2.5, 27, up)
			if th > 0 then
				x, y = mix(3.4, SC_SX - 3, th), mix(27, SC_SY + 1, th) + math.sin(math.pi * th) * 6
			end
			if SC.t < SC_HIT then
				sB(x, y, 5.6, 4.6, STEEL, 1)
				sB(x - 1, y + 0.8, 2, 1.2, CASE, 1)
			end
		end,
	},
	{ -- flyer
		function(P: any, S: any) -- a dive
			local c, d = sk(0.5, 1.3), sk(1.4, SC_HIT)
			P.dx, P.lift, P.lean, P.arm = 4 * c + 12 * d, 22 * c - 20 * d, 3 * d, 90 + 110 * c + 150 * d
		end,
		function(P: any, S: any) -- a gust
			P.flap = true
			P.arm = 90 + 250 * sk(0.4, 0.8)
			local q = sk(1.0, SC_HIT)
			S.x, S.rot = SC_SX + 6 * q * q, q * q * 5
			if SC.t > 0.6 and SC.t < SC_HIT then
				for i = 0, 4 do
					local ph = (SC.t * 1.6 + i * 0.2) % 1
					sC(if i % 2 == 0 then "~~" else "~", mix(6, 30, ph), 12 + i * 4 + math.sin(ph * 6 + i) * 1.5, 0.028, 3)
				end
			end
		end,
		function(P: any, S: any) -- a loop round it
			local a0, q, s = sk(0.3, 0.6), sk(0.6, SC_HIT - 0.15), sk(SC_HIT - 0.15, SC_HIT)
			local ph = math.pi - q * 2 * math.pi
			P.dx = (SC_SX + math.cos(ph) * 10) * a0
			P.lift = (SC_SY - 12 - SC_FLY + math.sin(ph) * 6) * a0
			P.arm = 90 + 110 * a0 + 150 * s
			P.lean = 2 * s
		end,
		function(P: any, S: any) -- something dropped from above
			local c = sk(0.5, 1.3)
			P.dx, P.lift = 19 * c, 26 * c
			local q = sl(1.4, SC_HIT)
			if q > 0 and SC.t < SC_HIT then
				local y = mix(30, SC_SY + 6, q * q)
				sB(SC_SX, y, 2.4, 3, CASE, 1)
				sB(SC_SX, y + 1.9, 1, 0.8, STEEL, 1)
			end
		end,
		function(P: any, S: any) -- its leaf for a saw
			local w, s = sk(0.5, 1.1), sk(1.25, SC_HIT)
			P.spin = true
			P.dx, P.lift, P.lean = -3 * w + 20 * s * s, 3 * w, 3 * s
		end,
	},
}

-- (0.45) five more for each of those, and ten each for the yeti and the shadow
do
	local more: { { (any, any) -> () } } = {
		{ -- classic
			function(P: any, S: any) -- an uppercut from right under it
				local run, up = sk(0.5, 1.3), sk(1.45, SC_HIT)
				P.dx, P.lean, P.lift = 15 * run, 2 * run - 2 * up, 4 * up
				P.arm = 90 + 30 * run + 150 * up
			end,
			function(P: any, S: any) -- a yo-yo, out and back
				P.arm = 90 + 260 * sk(0.4, 0.9)
				local q = sk(1.2, SC_HIT) - sk(SC_HIT, SC_HIT + 0.6)
				if SC.t > 1.0 and q > 0 then
					local x, y = mix(13, SC_SX - 3, q), mix(14.5, SC_SY, q)
					for i = 1, 4 do
						sB(mix(13, x, i / 5), mix(14.5, y, i / 5), 0.5, 0.5, 2, 1)
					end
					sB(x, y, 2.2, 2.2, 4, 1)
					sB(x, y, 0.8, 0.8, SC_HOT, 1)
				end
			end,
			function(P: any, S: any) -- a paper plane
				P.arm = 90 + 150 * sk(0.4, 0.9) + 110 * sk(1.0, 1.15)
				local q, x, y = sF(1.1, SC_HIT, 12, 16, SC_SX - 4, SC_SY, 9)
				if q > 0 and q < 1 then
					sC(">", x, y, 0.036, 3)
					sC("-", x - 1.6, y - 0.4, 0.026, 2)
					sC(".", x - 3.4, y - 1.0, 0.026, 2)
				end
			end,
			function(P: any, S: any) -- it asks for a boot, and gets one
				P.arm = 90 + 180 * sk(0.4, 0.8)
				if SC.t > 0.9 and SC.t < 1.5 then
					P.eyes = 2
				end
				local q = sl(1.3, SC_HIT)
				if q > 0 and SC.t < SC_HIT + 0.5 then
					local y = mix(46, SC_SY + 8, q * q) - math.max(0, SC.t - SC_HIT) * 30
					sB(SC_SX, y + 3, 3.4, 6, SC_ROOT, 1)
					sB(SC_SX + 1.4, y, 6.2, 2.4, SC_ROOT, 1)
					sB(SC_SX + 1.4, y - 1.4, 6.2, 0.5, CASE, 1)
				end
			end,
			function(P: any, S: any) -- a magnet: the star comes to it
				local q = sk(0.9, SC_HIT)
				P.arm = 90 + 262 * sk(0.4, 0.8)
				S.x, S.scale, S.rot = SC_SX - 6.5 * q * q, 7 - 2 * q, math.sin(SC.t * 40) * 0.12 * q
				if SC.t > 0.5 and SC.t < SC_HIT then
					sB(13.5, 15.8, 1.2, 1.0, 4, 1)
					sB(13.5, 13.4, 1.2, 1.0, 6, 1)
					sB(12.6, 14.6, 0.9, 3.4, STEEL, 1)
					for i = 0, 2 do
						local ph = (SC.t * 2 + i / 3) % 1
						sC("(", mix(S.x - 5, 15, ph), 14.6 + (i - 1) * 1.6, 0.024, 2)
					end
				end
			end,
		},
		{ -- wizard
			function(P: any, S: any) -- frozen, then one tap
				P.arm = 90 + 215 * sk(0.4, 0.9) - 20 * sk(1.5, 1.7) + 30 * sk(1.7, SC_HIT)
				local f = sk(0.9, 1.4)
				if f > 0 then
					S.rot = 0.2
					if f >= 1 then
						S.col = NB.ice
					end
					if SC.t < SC_HIT then
						for i = 0, 5 do
							local a = i * 1.047
							sC("*", SC_SX - 0.6 + math.cos(a) * (12 - 4 * f), SC_SY + math.sin(a) * (12 - 4 * f), 0.024, 6)
						end
					end
				end
			end,
			function(P: any, S: any) -- a meteor, called down
				P.arm = 90 + 180 * sk(0.4, 0.9)
				local q = sl(1.2, SC_HIT)
				if q > 0 and q < 1 then
					local x, y = mix(-8, SC_SX - 2, q), mix(52, SC_SY + 3, q)
					sB(x, y, 3, 3, 7, 1)
					sB(x, y, 1.4, 1.4, SC_HOT, 1)
					for i = 1, 3 do
						sB(x - i * 2.2, y + i * 2.5, 1.6 - i * 0.3, 1.6 - i * 0.3, 7, 0.8 - i * 0.2)
					end
				end
			end,
			function(P: any, S: any) -- a door in the air, and what falls out of it
				P.arm = 90 + 200 * sk(0.4, 0.9) + math.sin(SC.t * 8) * 6
				local open, q = sk(0.7, 1.2), sl(1.4, SC_HIT)
				if open > 0 and SC.t < SC_HIT + 0.4 then
					sB(SC_SX, 40, 9 * open, 0.8, 6, 1)
					sB(SC_SX, 40.8, 6 * open, 0.6, SC_HAT, 1)
					if q > 0 and q < 1 then
						-- an anvil
						local y = mix(39, SC_SY + 7, q * q)
						sB(SC_SX, y, 6, 2.2, CASE, 1)
						sB(SC_SX, y - 1.6, 2.4, 1.2, CASE, 1)
						sB(SC_SX, y - 2.6, 4.4, 0.9, CASE, 1)
					end
				end
			end,
			function(P: any, S: any) -- a swarm of sparks, down a helix
				P.arm = 90 + 262 * sk(0.4, 0.8)
				for i = 0, 5 do
					local t0 = 0.8 + i * 0.12
					local q = sl(t0, t0 + 0.5)
					if q > 0 and q < 1 then
						sC("*", mix(15, SC_SX - 3, q), mix(14.5, SC_SY, q) + math.sin(q * 12 + i) * 2.5 * (1 - q), 0.028, if i % 2 == 0 then 6 else SC_GOLD)
					end
				end
			end,
			function(P: any, S: any) -- a beam, off the top of the screen and down
				P.arm = 90 + 190 * sk(0.4, 0.9)
				if SC.t > 1.45 and SC.t < SC_HIT + 0.1 then
					P.eyes = 2
					local n = math.floor(sl(1.45, SC_HIT - 0.1) * 12)
					for i = 1, n do
						local q = i / 12
						if q < 0.5 then
							sB(mix(5, 14, q * 2), mix(23, 50, q * 2), 1.0, 2.6, 6, 1)
						else
							sB(mix(14, SC_SX, q * 2 - 1), mix(50, SC_SY + 4, q * 2 - 1), 1.0, 2.6, 6, 1)
						end
					end
				end
			end,
		},
		{ -- tree
			function(P: any, S: any) -- a vine for a whip
				local w, s = sk(0.5, 1.2), sk(SC_HIT - 0.3, SC_HIT)
				P.arm, P.lean = 90 + 170 * w + 80 * s, -1 * w + 2 * s
				if w > 0 and SC.t < SC_HIT + 0.3 then
					local a = math.rad(P.arm)
					local x0, y0 = 3.4 + P.lean + math.cos(a) * 10.5, 12.9 - math.sin(a) * 10.5
					local len = 3 + 9 * s
					for i = 1, 7 do
						local k = i / 7
						sB(x0 + math.cos(a) * len * k, y0 - math.sin(a) * len * k + math.sin(k * 6 + SC.t * 14) * 1.4 * (1 - s), 1.0, 0.8, LEAF, 1)
					end
				end
			end,
			function(P: any, S: any) -- a woodpecker
				P.arm = 90 + 255 * sk(0.4, 0.8)
				local q = sk(0.6, 1.2)
				local peck = if SC.t > 1.2 and SC.t < SC_HIT + 0.05 then math.abs(math.sin((SC.t - 1.2) * 11.22)) else 0
				if q > 0 and SC.t < SC_HIT + 0.6 then
					local away = math.max(0, SC.t - SC_HIT - 0.05) * 40
					local x, y = mix(36, SC_SX + 9.5, q) - peck * 1.6 + away, SC_SY + 3 + away * 0.6
					sB(x, y, 3, 2.2, 4, 1)
					sB(x - 1.9, y + 1.2, 1.8, 1.6, SC_HOT, 1)
					sB(x - 3.3, y + 1.1, 1.4, 0.5, SC_GOLD, 1)
					sB(x + 1.4, y + 0.4 + math.sin(SC.t * 30) * 0.8, 2.2, 0.6, SC_HOT, 0.8)
					if peck > 0.8 then
						S.rot = 0.12
					end
				end
			end,
			function(P: any, S: any) -- rain, and what it brings up
				P.arm = 90 + 180 * sk(0.4, 0.8)
				local up = sk(1.45, SC_HIT)
				if SC.t > 0.6 and SC.t < SC_HIT + 0.5 then
					sB(SC_SX, 36, 12, 2.4, STEEL, 0.9)
					sB(SC_SX - 2, 37.6, 6, 1.6, STEEL, 0.9)
					for i = 0, 4 do
						local ph = (SC.t * 2.3 + i * 0.21) % 1
						sC("'", SC_SX - 5 + i * 2.4, 34 - ph * 30, 0.024, 6)
					end
					if up > 0 then
						sB(SC_SX, 6.5 * up, 1.6, 13 * up, SC_ROOT, 1)
						sB(SC_SX - 1.6, 13 * up, 2.6, 1.2, LEAF, 1)
						sB(SC_SX + 1.7, 13 * up - 1.5, 2.4, 1.1, LEAF, 1)
					end
				end
			end,
			function(P: any, S: any) -- bees
				P.arm = 90 + 255 * sk(0.4, 0.8)
				local q = sk(0.6, SC_HIT)
				if q > 0 and SC.t < SC_HIT then
					local r = mix(13, 2, q * q)
					for i = 0, 5 do
						local a = i * 1.047 + SC.t * (5 + i % 2 * 3)
						sB(SC_SX + math.cos(a) * r, SC_SY + math.sin(a) * r * 0.8, 0.9, 0.7, if i % 2 == 0 then YELLOW else SC_ROOT, 1)
					end
					S.rot = math.sin(SC.t * 30) * 0.1 * q
					sC("bzz", SC_SX - 2 + math.sin(SC.t * 9), SC_SY + 11, 0.022, 2)
				end
			end,
			function(P: any, S: any) -- timber
				local g, f = sk(0.4, 1.1), sk(1.3, SC_HIT)
				P.grow, P.arm = 11 * g, 90 + 180 * g + 85 * f
				P.lean, P.dx = 9 * f * f, 4 * f * f
				if f > 0 and SC.t < SC_HIT then
					P.eyes = 2
					sC("timber!", -11, 30, 0.026, 2)
				end
			end,
		},
		{ -- brute
			function(P: any, S: any) -- a thunder clap
				local w, s = sk(0.4, 1.1), sk(1.2, 1.35)
				P.arm, P.lean = 90 + 90 * w + 170 * s, -1.5 * w + 2.5 * s
				for i = 0, 2 do
					local q = sl(1.35 + i * 0.1, SC_HIT - 0.2 + i * 0.1)
					if q > 0 and q < 1 then
						sC(")", mix(13, SC_SX - 5, q), 14.5 + q * 3, 0.03 + 0.03 * q, if i == 0 then SC_HOT else 3)
					end
				end
			end,
			function(P: any, S: any) -- a piece of the ground, torn up and thrown
				local up = sk(0.5, 1.2)
				P.arm = 90 - 30 * sk(0.3, 0.5) + 210 * up + 80 * sk(1.3, 1.45)
				P.lean = -1.5 * up + 3 * sk(1.3, 1.45)
				local q, x, y = sF(1.35, SC_HIT, 3, 26, SC_SX - 3, SC_SY, 5)
				if q <= 0 then
					x, y = mix(9, 3, up), mix(0.8, 26, up)
				end
				if SC.t > 0.5 and SC.t < SC_HIT then
					sB(x, y, 9, 2.2, SC_ROOT, 1)
					sB(x, y + 1.4, 9, 0.6, LEAF, 1)
					sB(x - 2, y - 1.6, 2, 1.2, SC_ROOT, 1)
				end
				if SC.t > 0.5 then
					sB(9, 0.2, 9, 1.0, 8, 1) -- the hole it left
				end
			end,
			function(P: any, S: any) -- a roar
				local w = sk(0.4, 1.0)
				P.lean, P.arm = -2 * w + 3 * sk(1.0, 1.2), 90 + 60 * w
				if SC.t > 1.0 and SC.t < SC_HIT + 0.1 then
					P.eyes = 1
					for i = 1, 6 do
						local q = sl(1.0 + i * 0.06, SC_HIT - 0.36 + i * 0.06)
						if q > 0 and q < 1 then
							sC(string.sub("GRAAAH", i, i), mix(8, SC_SX - 4, q), mix(19, SC_SY, q) + math.sin(SC.t * 40 + i) * 0.5, 0.026 + 0.03 * q, 4)
						end
					end
				end
			end,
			function(P: any, S: any) -- a hammer, all the way round
				local w, s = sk(0.4, 1.2), sk(SC_HIT - 0.25, SC_HIT)
				P.arm, P.lean = 90 + 110 * w + 150 * s, -2 * w + 4 * s
				if SC.t < SC_HIT + 0.5 then
					local a = math.rad(P.arm)
					local hx, hy = P.lean + 3.4, 12.9
					for i = 0, 2 do
						sB(hx + math.cos(a) * (11 + i * 1.8), hy - math.sin(a) * (11 + i * 1.8), 1.0, 1.0, SC_ROOT, 1)
					end
					sB(hx + math.cos(a) * 17.5, hy - math.sin(a) * 17.5, 5.4, 4.2, STEEL, 1)
				end
			end,
			function(P: any, S: any) -- a spiked ball, bowled at a ramp
				local w = sk(0.4, 0.9)
				P.arm = 90 - 50 * w + 130 * sk(0.9, 1.05)
				P.lean = -1.5 * w + 3 * sk(0.9, 1.05)
				local roll, jump = sl(1.0, 1.5), sl(1.5, SC_HIT)
				if SC.t > 0.4 and SC.t < SC_HIT + 0.4 then
					sB(15.5, 1.0, 3, 1.6, CASE, 1)
					sB(16.8, 2.4, 1.8, 1.4, CASE, 1)
				end
				if SC.t > 0.4 and SC.t < SC_HIT then
					local x, y = mix(6, 15, roll), 2.2
					if roll <= 0 then
						x, y = 6, mix(9, 2.2, sk(0.9, 1.0))
					end
					if jump > 0 then
						x, y = mix(15, SC_SX - 2, jump), mix(3.4, SC_SY - 2, jump) + math.sin(math.pi * jump) * 3
					end
					sB(x, y, 3.4, 3.4, STEEL, 1)
					local sp = SC.t * 12
					sB(x + math.cos(sp) * 2.2, y + math.sin(sp) * 2.2, 0.9, 0.9, WHITE, 1)
					sB(x - math.cos(sp) * 2.2, y - math.sin(sp) * 2.2, 0.9, 0.9, WHITE, 1)
				end
			end,
		},
		{ -- flyer
			function(P: any, S: any) -- a barrel roll, straight through
				local b, d = sk(0.4, 1.1), sk(1.3, SC_HIT)
				P.flap = true
				P.dx, P.lift, P.lean = -9 * b + 23 * d, 7 * b, 4 * d
				P.spin = d > 0
				if d > 0 and d < 1 then
					for i = 1, 3 do
						sC("=", P.dx - 6 - i * 3, 14 + i * 2.5, 0.028, 2)
					end
				end
			end,
			function(P: any, S: any) -- three bombs on one run
				P.dx, P.lift = mix(-6, 30, sk(0.4, SC_HIT + 0.2)), 24 * sk(0.3, 0.7)
				for i = 0, 2 do
					local t0 = SC_HIT - 0.45 - (2 - i) * 0.3
					local q = sl(t0, t0 + 0.45)
					local x0 = SC_SX - 9 + i * 4.5
					if q > 0 and q < 1 then
						sB(x0 + q * 1.8, mix(30, if i == 2 then SC_SY + 5 else 1, q * q), 1.6, 2.2, CASE, 1)
					elseif q >= 1 and i < 2 and SC.t < t0 + 0.7 then
						sC("*", x0 + 1.2, 2.5, 0.03, 7)
					end
				end
			end,
			function(P: any, S: any) -- a whirlwind under it
				local c = sk(0.4, 1.0)
				P.flap = true
				P.dx, P.lift = (SC_SX + math.cos(SC.t * 9) * 9) * c, (2 + math.sin(SC.t * 9) * 2) * c
				local up = sk(1.0, SC_HIT)
				S.y, S.rot = SC_SY + 6 * up, up * up * 9
				if up > 0 and SC.t < SC_HIT + 0.3 then
					for i = 0, 6 do
						sC("~", SC_SX - 0.6 + math.sin(SC.t * 11 + i * 0.9) * (1.5 + i * 0.9), 1.5 + i * (S.y - 6) / 7, 0.026, 3)
					end
				end
			end,
			function(P: any, S: any) -- towed off, into the edge of the screen
				local c, pull = sk(0.4, 1.0), sk(1.1, SC_HIT)
				P.dx, P.lift = 12 * c + 16 * pull, 12 * c
				S.x = SC_SX + 10.5 * pull * pull
				if c >= 1 and SC.t < SC_HIT then
					for i = 1, 4 do
						sB(mix(P.dx + 2, S.x, i / 5), mix(18, S.y, i / 5), 0.5, 0.5, 2, 1)
					end
				end
			end,
			function(P: any, S: any) -- one feather
				P.dx, P.lift = 8 * sk(0.3, 0.8), 14 * sk(0.3, 0.8)
				local q = sl(0.8, SC_HIT)
				if q > 0 and q < 1 then
					local x, y = mix(11, SC_SX, q) + math.sin(q * 14) * 2.5, mix(30, SC_SY + 6.5, q)
					sB(x, y, 2.6, 0.7, WHITE, 1)
					sB(x - 0.9, y + 0.5, 1.2, 0.5, WHITE, 0.7)
				end
				if SC.t > 1.0 and SC.t < SC_HIT then
					sC("...", -9, 31, 0.026, 2)
				end
			end,
		},
		{ -- yeti
			function(P: any, S: any) -- a snowball
				P.arm = 90 - 40 * sk(0.3, 0.6) + 220 * sk(0.7, 1.1) + 80 * sk(1.15, 1.3)
				local q, x, y = sF(1.25, SC_HIT, 12, 16, SC_SX - 3, SC_SY, 6)
				if q > 0 and q < 1 then
					sB(x, y, 2.8, 2.8, WHITE, 1)
					sB(x - 2.4, y - 0.6, 1.2, 1.2, WHITE, 0.5)
				end
			end,
			function(P: any, S: any) -- an icicle
				P.arm = 90 + 180 * sk(0.4, 0.9)
				local g, q = sk(0.6, 1.4), sl(1.6, SC_HIT)
				if g > 0 and SC.t < SC_HIT then
					local y = 44 - (44 - SC_SY - 9) * q * q + (if q <= 0 and SC.t > 1.4 then math.sin(SC.t * 60) * 0.4 else 0)
					sB(SC_SX, y, 2.4 * g, 2.4, NB.ice, 1)
					sB(SC_SX, y - 2.2 * g, 1.5 * g, 2.2 * g, NB.ice, 1)
					sB(SC_SX, y - 4.2 * g, 0.7 * g, 2 * g, SC_HOT, 1)
				end
			end,
			function(P: any, S: any) -- its breath
				P.lean, P.arm = -1.5 * sk(0.4, 0.9) + 3 * sk(1.0, 1.2), 90 + 40 * sk(0.4, 0.9)
				local f = sk(1.0, SC_HIT - 0.2)
				if f > 0 and SC.t < SC_HIT + 0.1 then
					for i = 0, 6 do
						local ph = (SC.t * 2.5 + i / 7) % 1
						if ph < f + 0.15 then
							sC("*", mix(8, SC_SX - 3, ph), 19 + (i - 3) * ph * 1.6, 0.022 + 0.014 * ph, if i % 2 == 0 then NB.ice else SC_HOT)
						end
					end
					if f > 0.6 then
						S.col, S.rot = NB.ice, 0.1
					end
				end
			end,
			function(P: any, S: any) -- an avalanche
				P.arm = 90 + 180 * sk(0.4, 0.8)
				if SC.t > 0.5 and SC.t < 1.3 then
					sC("...rumble", -11, 31, 0.024, 2)
				end
				local q = sl(1.2, SC_HIT + 0.5)
				if q > 0 and q < 1 then
					for i = 0, 6 do
						local k = q * 1.15 - i * 0.07
						if k > 0 then
							sB(mix(-14, 38, k), mix(50, 4, k) + math.sin(i * 2.3 + SC.t * 9) * 2, 3.6 - (i % 3), 3.2 - (i % 2), WHITE, 0.95)
						end
					end
				end
			end,
			function(P: any, S: any) -- a slide on its belly
				local w, s = sk(0.4, 1.0), sk(1.1, SC_HIT)
				P.lean, P.dx, P.arm = -2 * w + 6 * s, 6 * s, 90 + 250 * s
				if s > 0 and s < 1 then
					P.eyes = 2
					sC("~", P.dx - 7, 1.5, 0.026, 3)
					sC("~", P.dx - 10, 1.2, 0.026, 2)
				end
			end,
			function(P: any, S: any) -- a snowman, built up under it
				P.arm = 90 + 255 * sk(0.3, 0.6) + math.sin(SC.t * 12) * 10 * (1 - sl(1.6, 1.7))
				local n = sl(0.6, SC_HIT) * 3
				if SC.t > 0.6 and SC.t < SC_HIT + 0.6 then
					for i = 0, 2 do
						local g = math.clamp(n - i, 0, 1)
						if g > 0 then
							sB(SC_SX, 2.7 + i * 4.4 - i * i * 0.1, (5.4 - i * 1.2) * g, (5.4 - i * 1.2) * g, WHITE, 1)
						end
					end
					if n > 2.6 then
						sB(SC_SX + 2, 11.3, 1.6, 0.5, 7, 1)
					end
				end
			end,
			function(P: any, S: any) -- hail
				P.arm = 90 + 180 * sk(0.4, 0.8)
				for i = 0, 7 do
					local t0 = 0.75 + i * 0.1
					local q = sl(t0, t0 + 0.45)
					if q > 0 and q < 1 then
						local tx = if i == 7 then SC_SX else -6 + (i * 13) % 38
						sB(tx - 8 * (1 - q), mix(48, if i == 7 then SC_SY + 5 else 1, q), 1.1, 1.1, WHITE, 1)
					end
				end
			end,
			function(P: any, S: any) -- a glacier, on the move
				P.arm, P.lean = 90 + 250 * sk(0.4, 0.8), -1 * sk(0.4, 0.8)
				local run, up = sk(0.7, 1.5), sk(1.5, SC_HIT)
				if run > 0 and SC.t < SC_HIT + 0.6 then
					local x2 = mix(4, SC_SX + 3, run)
					sB((4 + x2) / 2, 1.2, x2 - 4, 2.4, NB.ice, 0.9)
					sB(x2 - 1.5, 2.9, 3, 1.2, SC_HOT, 0.9)
					if up > 0 then
						sB(SC_SX, 2.4 + 5 * up, 5 - 2 * up, 10 * up, NB.ice, 1)
						sB(SC_SX, 2.4 + 10 * up, 1.6, 1.8, SC_HOT, 1)
					end
				end
			end,
			function(P: any, S: any) -- a stamp, and spikes of ice along the ground
				P.lift = math.sin(math.pi * sl(0.4, 1.0)) * 7
				P.arm = 90 + 180 * sk(0.4, 0.7) - 180 * sk(0.9, 1.0)
				if SC.t > 1.0 and SC.t < SC_HIT + 0.6 then
					for i = 0, 4 do
						local g = sk(1.0 + i * 0.16, 1.26 + i * 0.16)
						if g > 0 then
							local hgt = (3 + i * 2.2) * g
							sB(5 + i * 4, hgt / 2, 1.8, hgt, NB.ice, 1)
							sB(5 + i * 4, hgt + 0.5, 0.8, 1.0, SC_HOT, 1)
						end
					end
				end
			end,
			function(P: any, S: any) -- a hug, and it is a cold one
				local s = sk(0.6, 1.5)
				P.dx, P.arm = 9 * s, 90 + 250 * s
				local f = sk(1.5, SC_HIT)
				if f > 0 and SC.t < SC_HIT then
					S.col, S.rot, S.scale = NB.ice, 0.0, 7 - 1.5 * f
					sC("<3", P.dx + 2, 30, 0.026, 6)
				end
			end,
		},
		{ -- shadow
			function(P: any, S: any) -- gone, and there
				P.arm = 90 + 60 * sk(0.3, 0.6)
				local s = sk(SC_HIT - 0.2, SC_HIT)
				if SC.t > 0.8 and SC.t < 1.4 then
					P.gone = true
					for i = 0, 3 do
						sC(".", mix(0, 12, sl(0.8, 1.4)) + i * 1.5, 8 + math.sin(SC.t * 20 + i) * 3, 0.026, NB.vio)
					end
				elseif SC.t >= 1.4 then
					P.dx, P.arm, P.lean = 9, 220 + 130 * s, 3 * s
				end
			end,
			function(P: any, S: any) -- something comes up from under it
				P.arm = 90 + 200 * sk(0.4, 0.9)
				local up = sk(0.9, SC_HIT)
				if up > 0 and SC.t < SC_HIT + 0.6 then
					sB(SC_SX, 0.3, 10 * math.min(1, up * 3), 0.8, NB.dark, 1)
					for i = 0, 5 do
						sB(SC_SX + math.sin(SC.t * 6 + i * 0.8) * (1.8 - i * 0.2), 1 + i * 2.2 * up, 1.8 - i * 0.2, 2.3 * up, if i == 5 then NB.vio else NB.dark, 1)
					end
				end
			end,
			function(P: any, S: any) -- an eclipse
				P.arm = 90 + 180 * sk(0.4, 0.9)
				local q = sk(0.7, SC_HIT)
				if q > 0 and SC.t < SC_HIT then
					sB(mix(SC_SX + 16, SC_SX, q), SC_SY, 11, 11, 8, 1)
					sB(mix(SC_SX + 16, SC_SX, q), SC_SY, 12.4, 0.5, NB.vio, 0.8 * q)
					if q > 0.9 then
						S.col = NB.vio
					end
				end
			end,
			function(P: any, S: any) -- swallowed by its own shadow
				P.arm = 90 + 240 * sk(0.4, 0.8) - 150 * sk(1.2, 1.5)
				local open, q = sk(0.6, 1.2), sk(1.2, SC_HIT)
				S.y, S.scale = SC_SY - 13 * q * q, 7 - 3 * q
				if open > 0 and SC.t < SC_HIT + 0.5 then
					sB(SC_SX, 0.6, 15 * open, 1.4, NB.dark, 1)
					sB(SC_SX, 1.4, 15 * open, 0.3, NB.vio, 0.8)
				end
			end,
			function(P: any, S: any) -- three blades
				if SC.t < 0.8 then
					P.arm = 90 + 260 * sk(0.4, 0.8)
				end
				for i = 0, 2 do
					local t0 = 0.8 + i * 0.3
					local q = sl(t0, t0 + 0.5)
					if q > 0 and q < 1 then
						P.arm = 350 + (1 - q) * 40
						local x, y = mix(13, SC_SX - 3, q), mix(14.5, SC_SY - 2 + i * 2, q)
						sB(x, y, 3.4, 0.5, NB.vio, 1)
						sB(x - 2.2, y, 1.2, 0.9, NB.dark, 1)
					elseif q >= 1 and i < 2 and SC.t < t0 + 0.65 then
						S.rot = math.sin(SC.t * 50) * 0.15
					end
				end
			end,
			function(P: any, S: any) -- more of it than there was
				P.arm = 90 + 255 * sk(1.0, SC_HIT)
				if SC.t > 0.5 and SC.t < SC_HIT then
					for i = 1, 3 do
						local q = sk(0.5 + i * 0.25, 1.0 + i * 0.25)
						if q > 0 then
							local x = mix(0, 5 + i * 4, q)
							sB(x, 9.6, 7.2, 9.3, NB.dark, 0.5)
							sB(x + 0.3, 18.8, 9.2, 7.4, NB.dark, 0.5)
							sB(x - 1.2, 19.1, 1.4, 1.2, NB.vio, 0.8)
							sB(x + 2.4, 19.1, 1.4, 1.2, NB.vio, 0.8)
						end
					end
				end
			end,
			function(P: any, S: any) -- lights out, and one cut in the dark
				P.arm = 90 + 180 * sk(0.3, 0.6) - 180 * sk(0.7, 0.8)
				local d = sk(0.7, 1.0) - sk(SC_HIT, SC_HIT + 0.3)
				if d > 0 then
					sB(11, 26, 60, 60, 8, 0.93 * d)
					sB(-1.8, 19.1, 1.6, 1.2, NB.vio, d)
					sB(2.0, 19.1, 1.6, 1.2, NB.vio, d)
					sS(SC_SX, SC_SY, 3, SC.t, SC_GOLD, 0.5 * d)
					local q = sl(SC_HIT - 0.25, SC_HIT)
					for i = 0, 5 do
						if q > 0 and i / 6 < q then
							sB(SC_SX - 7 + i * 2.6, SC_SY + 7 - i * 2.6, 2.2, 0.6, SC_HOT, 1)
						end
					end
				end
			end,
			function(P: any, S: any) -- a look
				P.lean = 1.5 * sk(0.5, 1.0)
				local q = sk(1.0, SC_HIT)
				if q > 0 and SC.t < SC_HIT then
					P.eyes = 2
					S.scale, S.rot = 7 - 2.5 * q, math.sin(SC.t * 45) * 0.15 * q
					for i = 1, 5 do
						sB(mix(3.5, SC_SX - 4, i / 6), mix(19.3, SC_SY, i / 6), 1.6, 0.35, NB.vio, 0.4 + 0.6 * q)
					end
				end
			end,
			function(P: any, S: any) -- on strings
				local sway, d = sl(0.8, 1.5), sk(1.5, SC_HIT)
				P.arm = 90 + 180 * sk(0.4, 0.8) + math.sin(SC.t * 10) * 12 * sway
				S.y = SC_SY + math.sin(SC.t * 10) * 1.5 * sway * (1 - d) - 12 * d * d
				S.rot = math.sin(SC.t * 5) * 0.4 * (1 - d)
				if SC.t > 0.6 and SC.t < SC_HIT then
					for i = -1, 1 do
						sB(SC_SX + i * 4, (S.y + 56) / 2, 0.25, 44 - S.y, NB.vio, 0.7)
					end
				end
			end,
			function(P: any, S: any) -- a hole in things
				P.arm = 90 + 255 * sk(0.4, 0.8)
				local q = sk(0.8, SC_HIT)
				S.scale, S.rot = 7 - 5.5 * q, q * q * 14
				if q > 0 and SC.t < SC_HIT + 0.2 then
					sB(SC_SX, SC_SY, 2 + 3 * q, 2 + 3 * q, 8, 1)
					for i = 0, 7 do
						local a = i * 0.785 - SC.t * 6
						local r = 2.5 + 9 * ((1 - q) + 0.25 * ((SC.t * 1.5 + i * 0.13) % 1))
						sC(if i % 2 == 0 then "." else "'", SC_SX - 0.5 + math.cos(a) * r, SC_SY + math.sin(a) * r, 0.024, NB.vio)
					end
				end
			end,
		},
	}
	local say_more = {
		{ "$ ./uppercut", "$ ./yoyo", "$ ./plane --paper", "$ boot", "$ ./magnet" },
		{ "$ cast freeze; tap", "$ cast meteor", "$ cast door", "$ cast swarm", "$ cast beam" },
		{ "$ ./vine --whip", "$ call woodpecker", "$ rain | grow", "$ ./bees", "$ timber" },
		{ "$ ./clap", "$ ./uproot", "$ ./roar", "$ ./hammer", "$ ./bowl" },
		{ "$ ./roll", "$ ./bomb -n 3", "$ ./whirl", "$ ./tow", "$ ./feather" },
		{ "$ ./snowball", "$ ./icicle", "$ ./breath", "$ ./avalanche", "$ ./slide", "$ ./snowman", "$ ./hail", "$ ./glacier", "$ ./stamp", "$ ./hug" },
		{ "$ ./blink", "$ ./rise", "$ ./eclipse", "$ ./swallow", "$ ./blades", "$ ./copies", "$ ./lights --off", "$ ./stare", "$ ./strings", "$ ./void" },
	}
	for i, list in ipairs(more) do
		SC_MOVES[i] = SC_MOVES[i] or {}
		SC_SAY[i] = SC_SAY[i] or {}
		for k, f in ipairs(list) do
			table.insert(SC_MOVES[i], f)
			table.insert(SC_SAY[i], say_more[i][k])
		end
	end
	SC_CHARS[6], SC_CHARS[7] = "*.+'*.", "~.:'~."
end

local function sc_bot(P: any, skin: number, body: number, since: number)
	local t = SC.t
	local dx, up = P.dx, P.lift
	local legs = 5 + P.grow
	local fly = skin == 5
	if fly then
		sB(dx - 1.8, up + 3.6, 1.6, 2.8, body, 1)
		sB(dx + 1.8, up + 3.6, 1.6, 2.8, body, 1)
	else
		sB(dx - 1.8, up + legs / 2, 1.6, legs, body, 1)
		sB(dx - 2.1, up + 0.55, 2.6, 1.1, body, 1)
		if P.kick > 0.05 then
			-- the front leg, straight out
			sB(dx + 1.8 + 2.6 * P.kick, up + 4.2, 1.6 + 5.2 * P.kick, 1.6, body, 1)
			sB(dx + 2.6 + 5.2 * P.kick, up + 4.2, 1.1, 2.6, body, 1)
		else
			sB(dx + 1.8, up + legs / 2, 1.6, legs, body, 1)
			sB(dx + 2.1, up + 0.55, 2.6, 1.1, body, 1)
		end
	end
	local base = up + legs -- the torso's bottom
	local bx = dx + P.lean
	sB(bx - 4.5, base + 5, 1.4, 6.5, body, 0.75) -- the far arm
	if fly then
		local flap = math.sin(t * (if P.flap then 30 else 14)) * 1.6
		sB(bx - 6.6, base + 7 + flap, 5, 1.6, WHITE, 0.9)
		sB(bx + 6.6, base + 7 + flap, 5, 1.6, WHITE, 0.9)
	end
	sB(bx, base + 4.65, 7.2, 9.3, body, 1)
	sB(bx, base + 7, 4.8, 0.5, 8, 0.35)
	sB(bx, base + 5.4, 4.8, 0.5, 8, 0.35)
	local hx, hb = bx + P.lean * 0.3, base + 10.1 -- the head's middle and bottom
	sB(hx, base + 9.7, 1.8, 1, body, 1)
	sB(hx, hb + 3.7, 9.2, 7.4, body, 1)
	if fly then
		sB(hx, hb + 4.2, 9.8, 3.4, STEEL, 1) -- goggles
	end
	-- its eyes look at the star, shut at the hit, and it smiles after
	local shut = P.eyes == 1 or (since > 0 and since < 0.5)
	local blink = math.sin(t * 1.7) > 0.985
	for _, e in ipairs({ -1.8, 2.0 }) do
		if shut then
			sB(hx + e, hb + 4.0, 2.2, 0.6, 8, 1)
		elseif blink then
			sB(hx + e, hb + 3.9, 1.6, 0.5, 8, 1)
		else
			sB(hx + e, hb + 4.0, 1.6, if P.eyes == 2 then 3.2 else 2.4, 8, 1)
			sB(hx + e + 0.4, hb + 4.6, 0.6, 0.8, 3, 1)
		end
	end
	if skin == 4 then
		sB(hx + 0.1, hb + 5.9, 6.6, 0.7, 8, 1) -- the brute's brow
	elseif skin == 7 and not shut then
		-- the shadow's eyes are lit
		sB(hx - 1.8, hb + 4.0, 1.6, 1.4, NB.vio, 1)
		sB(hx + 2.0, hb + 4.0, 1.6, 1.4, NB.vio, 1)
	end
	if since > 0.5 then
		sB(hx + 0.2, hb + 1.5, 3.6, 0.6, 8, 1)
		sB(hx - 1.7, hb + 2.0, 0.6, 0.6, 8, 1)
		sB(hx + 2.1, hb + 2.0, 0.6, 0.6, 8, 1)
	else
		sB(hx + 0.2, hb + 1.6, 1.8, 0.6, 8, 1)
	end
	local top = hb + 7.4
	if skin == 6 then
		-- the yeti's horns and fur
		sB(hx - 4.3, top + 0.9, 1.0, 2.2, NB.ice, 1)
		sB(hx + 4.3, top + 0.9, 1.0, 2.2, NB.ice, 1)
		sB(hx - 2.2, top + 0.4, 1.6, 0.8, WHITE, 1)
		sB(hx + 2.4, top + 0.4, 1.6, 0.8, WHITE, 1)
	elseif skin == 7 then
		-- the shadow's hood, and the smoke it stands in
		sB(hx, top + 0.5, 10.4, 1.0, NB.dark, 1)
		sB(P.dx + math.sin(t * 3) * 1.5, P.lift + 0.6, 7, 1.0, NB.dark, 0.6)
	end
	-- what a grown bot wears (see grown, by the bots): a lit cell, sparks, a halo
	if PK.cap >= 125 then
		sB(bx + 2.2, base + 2.2, 1.3, 1.0, SC_GOLD, 0.6 + 0.4 * math.sin(t * 5))
	end
	if PK.cap >= 150 then
		local n = if PK.cap >= 200 then 4 else 2
		for i = 1, n do
			local q = t * 2.2 + i * 2 * math.pi / n
			sB(hx + math.cos(q) * 7.5, hb + 3.7 + math.sin(q) * 5.5, 0.8, 0.8, NB.glow[skin] or SC_GOLD, 1)
		end
		if n == 4 then
			sB(hx, top + 8.6, 6, 0.6, SC_GOLD, 1)
		end
	end
	if skin == 2 then
		-- the wizard's hat
		sB(hx, top + 0.5, 10.6, 1, SC_HAT, 1)
		sB(hx, top + 2.1, 6, 2.2, SC_HAT, 1)
		sB(hx + 0.5, top + 4.3, 3.2, 2.4, SC_HAT, 1)
		sB(hx + 1.2, top + 6.2, 1.4, 1.6, SC_HAT, 1)
		sC("*", hx - 0.6, top + 2.2, 0.022, YELLOW)
	elseif skin == 3 then
		-- the tree's crown
		sB(hx, top + 1.2, 7.2, 2.4, LEAF, 1)
		sB(hx - 1.5, top + 3.2, 3.6, 1.8, LEAF, 1)
		sB(hx + 2, top + 3, 2.6, 1.4, LEAF, 1)
	elseif not P.noleaf then
		sB(hx, top + 1.1, 0.5, 2.2, LEAF, 1)
		if fly or P.spin then
			-- the leaf for a propeller
			sB(hx, top + 2.5, if math.floor(t * 20) % 2 == 0 then 7.5 else 2.2, 0.9, LEAF, 1)
		else
			sB(hx + 1.5, top + 2.6, 2.6, 1.3, LEAF, 1)
			sB(hx + 1.6, top + 3.5, 1.6, 0.8, LEAF, 1)
		end
	end
	-- the near arm
	local a = math.rad(P.arm)
	local shx, shy = bx + 3.4, base + 7.9
	local L = 9.5
	for k = 0, 5 do
		local d = L * k / 5
		sB(shx + math.cos(a) * d, shy - math.sin(a) * d, 1.8, 1.8, body, 1)
	end
	local hs = if skin == 4 then 4.2 else 3
	sB(shx + math.cos(a) * (L + 1.2), shy - math.sin(a) * (L + 1.2), hs, hs, body, 1)
	if skin == 2 then
		-- the wand
		sB(shx + math.cos(a) * (L + 3.4), shy - math.sin(a) * (L + 3.4), 0.9, 0.9, WHITE, 1)
		sB(shx + math.cos(a) * (L + 4.7), shy - math.sin(a) * (L + 4.7), 0.9, 0.9, WHITE, 1)
	end
end

-- (0.45) what is behind the scene: the scenery, the bot's own weather, and who watches
local function sc_back(skin: number, body: number, rt: number, since: number)
	local bg = SC.bg
	if bg == 1 then
		-- mountains (snow on them for the yeti)
		for i = 0, 2 do
			local cx, h = -4 + i * 15, 12 + (i * 7) % 9
			for k = 0, 3 do
				sB(cx, h * (k + 0.5) / 4, h * 1.5 * (1 - k / 4.4), h / 4 + 0.1, 2, 0.28)
			end
			if skin == 6 then
				sB(cx, h * 0.875, h * 0.48, h / 4, WHITE, 0.45)
			end
		end
	elseif bg == 2 then
		-- a skyline, a window lit here and there
		for i = 0, 6 do
			local h = 6 + (i * 11) % 13
			sB(-9 + i * 7, h / 2, 5.4, h, 2, 0.22)
			if (i + math.floor(rt * 0.7)) % 3 == 0 then
				sB(-10 + i * 7, h - 2, 0.9, 0.9, SC_GOLD, 0.5)
			end
		end
	elseif bg == 3 then
		-- pines
		for i = 0, 3 do
			local cx = -8 + i * 12 + (i % 2) * 3
			sB(cx, 1.5, 1, 3, SC_ROOT, 0.4)
			sB(cx, 5, 6, 4, LEAF, 0.3)
			sB(cx, 9, 3.4, 4, LEAF, 0.3)
		end
	elseif bg == 4 then
		-- a moon, and clouds going by
		sB(-3, 44, 6, 4, SC_HOT, 0.5)
		sB(-3, 44, 4, 6, SC_HOT, 0.5)
		for i = 0, 1 do
			local x = (rt * (1.2 + i) + i * 23) % 56 - 14
			sB(x, 38 - i * 7, 9, 1.6, 3, 0.25)
			sB(x + 1.5, 39.4 - i * 7, 5, 1.4, 3, 0.25)
		end
	end
	-- what the air holds: leaves for the tree, wind for the flyer, snow for the
	-- yeti, sparks for the wizard, motes for the shadow
	local ch = ({ "", "+", "", "", "~", "*", "." })[skin] or ""
	if skin == 3 then
		for i = 0, 2 do
			local q = (rt * 0.3 + i * 0.37) % 1
			sB(-8 + i * 16 + math.sin(rt * 2 + i * 2) * 2.5, 44 - q * 43, 1.5, 0.7, LEAF, 0.7)
		end
	elseif ch ~= "" then
		for i = 0, 3 do
			local q = (rt * (if skin == 5 then 0.5 else 0.22) + i * 0.27) % 1
			if skin == 5 then
				sC(ch, -12 + q * 46, 26 + i * 5, 0.024, 2)
			else
				sC(ch, -9 + i * 11 + math.sin(rt * 1.7 + i) * 2, 46 - q * 44, 0.022, if skin == 7 then NB.vio else 2)
			end
		end
	end
	local pal = SC.pal
	if pal == 1 then
		-- a bird on the ground, off at the bang
		local fx = if since > 0 then since * 22 else 0
		local x, y = 31 - fx * 0.3, 1.4 + fx + (if since > 0 then 0 else (math.floor(rt * 1.5) % 2) * 0.5)
		sB(x, y, 2.4, 1.8, 3, 1)
		sB(x - 1.4, y + 1.2, 1.4, 1.2, 3, 1)
		sB(x - 2.4, y + 1.1, 0.8, 0.4, SC_GOLD, 1)
		if since > 0 then
			sB(x + 0.6, y + 1.2 + math.sin(rt * 30) * 0.8, 2.4, 0.5, 3, 0.8)
		end
	elseif pal == 2 then
		-- a cat, who jumps
		local x, y = -10, 1.6 + (if since > 0 and since < 0.5 then math.sin(since * math.pi * 2) * 4 else 0)
		sB(x, y, 3.6, 2.6, STEEL, 1)
		sB(x + 1.8, y + 2.2, 2.4, 2.2, STEEL, 1)
		sB(x + 1.1, y + 3.6, 0.6, 0.9, STEEL, 1)
		sB(x + 2.5, y + 3.6, 0.6, 0.9, STEEL, 1)
		sB(x - 2.2, y + 0.6 + math.sin(rt * 3) * 0.5, 1.2, 0.5, STEEL, 1)
		sB(x + 2.3, y + 2.4, 0.4, 0.5, JUICE, 1)
	elseif pal == 3 then
		-- a small bot of the same make, who cheers
		local up = since > 0.5
		local x, y = -9.5, 2.6 + (if up then math.abs(math.sin(rt * 8)) * 2 else 0)
		sB(x, y, 4.4, 3, body, 1)
		sB(x - 1, y - 2, 0.9, 1.2, body, 1)
		sB(x + 1, y - 2, 0.9, 1.2, body, 1)
		sB(x - 0.9, y + 0.3, 0.7, 1, if skin == 7 then NB.vio else 8, 1)
		sB(x + 0.9, y + 0.3, 0.7, 1, if skin == 7 then NB.vio else 8, 1)
		sB(x, y + 2.3, 0.4, 1.4, LEAF, 1)
		if up then
			sB(x - 2.8, y + 1.6, 0.9, 0.9, body, 1)
			sB(x + 2.8, y + 1.6, 0.9, 0.9, body, 1)
		end
	end
end

-- The screen shown while a far shop is being reached: the bot at an aerial,
-- a signal meter, and a shell log of what is really being done at that moment
-- (each line's result is the real one: the game's own answer).
local function wake_draw(pl: any, limit: number)
	local t = CC.t
	local skin = CC.skin
	if skin < 1 or skin > #BOTS + 3 or skin % 1 ~= 0 then
		skin = 1
	end
	local look = skin
	skin = if skin > 7 then 1 else skin -- (0.53) a bot of lib/larp_bots2 stands as the classic one does, in its own colours
	local body = SC_BODY[look]
	if body == nil then
		local b = BOTS[look - 3]
		body = if b ~= nil then rgb(b.body[1], b.body[2], b.body[3]) else SC_BODY[1]
	end
	local spin = string.sub("|/-|", math.floor(t * 8) % 4 + 1, math.floor(t * 8) % 4 + 1)
	-- (0.45: every bot reaches in its own words, with its own aerial and its own waves)
	words(NB.reach[look], 0.05, 0.07, 0.026, 1)
	local log = {
		{ 0.0, T("cctv_route_line", math.floor(pl.d), if pl.map then T("cctv_via_pin") else T("cctv_direct")), "ok" },
		{ 0.5, string.format("> stream.focus %d %d", math.floor(pl.x), math.floor(pl.y)), "ok" },
		{ 1.0, "> hd.area 80m", "ok" },
		{ 1.5, "> scene.load", if CC.wl then "ok" else spin },
		{ 2.0, "> crowd.fill", "ok" },
		{ 2.5, "> dvr.list", if CC.wn > 0 then T("cctv_cams_count", CC.wn) elseif t > 3.6 then T("cctv_no_reply") else spin },
		{ 3.8, "> relay --on-site", T("cctv_armed") },
	}
	for i, l in ipairs(log) do
		if t >= l[1] then
			local y = 0.075 + i * 0.038
			words(string.sub(l[2], 1, math.floor((t - l[1]) * 40)), 0.05, y, 0.022, 2)
			if t - l[1] > 0.45 then
				words(l[3], 0.95, y, 0.022, if l[3] == T("cctv_no_reply") then 4 else 3, true)
			end
		end
	end
	-- the signal meter: one bar for each thing that has really come up
	local level = 1 + (if t > 1 then 1 else 0) + (if CC.wl then 1 else 0) + (if CC.wn > 0 then 2 else 0)
	for k = 1, 5 do
		local h = 0.006 * k
		rect(0.76 + k * 0.026, 0.094 - h, 0.018, h, if k <= level then 1 else 2, if k <= level then 1 else 0.3)
	end
	rect(0.05, 0.4, 0.9, 0.012, 2, 0.25)
	rect(0.05, 0.4, 0.9 * math.min(1, t / limit), 0.012, 1, 1)
	-- the bot, one arm up at its aerial, and the waves going out
	SC.t, SC.ox, SC.oy = t, 0.0, 0.0
	rect(0.04, SC_GY, 0.92, SC_U * 0.35, 1, 1)
	local P = { dx = 0.0, lift = math.sin(t * 3) * 0.25 + (if skin == 5 then SC_FLY + math.sin(t * 4) * 0.8 else 0), lean = 0.0, arm = 300.0 + math.sin(t * 6) * 14, grow = 0.0, eyes = if t % 2.4 < 0.15 then 1 else 0, kick = 0.0, noleaf = false, spin = false, flap = false }
	sc_bot(P, skin, body, -1)
	local tip = NB.glow[look] or SC_GOLD
	local wy = 14.6
	if skin == 2 then
		-- a crystal ball on a stand
		sB(20, 3, 3, 6, 2, 1)
		sB(20, 8.4, 5, 5, tip, 0.5 + 0.3 * math.sin(t * 4))
		sB(20.8, 9.4, 1.2, 1.2, SC_HOT, 0.9)
		wy = 8.4
	elseif skin == 3 then
		-- a sapling, its roots feeling out along the ground
		sB(20, 4, 0.8, 8, SC_ROOT, 1)
		sB(21.4, 8.6, 2.6, 1.2, LEAF, 1)
		sB(18.6, 7, 2.4, 1.1, LEAF, 1)
		sB(20 + (t * 5) % 12 / 2, 0.4, (t * 5) % 12, 0.5, SC_ROOT, 1)
		wy = 8
	elseif skin == 7 then
		-- a hole in the air
		sB(20, 12, 5, 5, NB.dark, 1)
		sB(20, 12, 2, 2, 8, 1)
		wy = 12
	else
		-- an aerial (a dish for the brute, an ice spike for the yeti)
		sB(20, 7, if skin == 6 then 1.6 else 0.7, 14, if skin == 6 then NB.ice else 2, 1)
		sB(20, 14.6, if skin == 4 then 5.6 else 2.6, 1.2, tip, 1)
	end
	local w = math.floor(t * 4) % 4
	local wv = NB.wave[look] or ")"
	for k = 1, w do
		sC(wv, 22 + k * 2.2, wy, 0.03, if k <= level - 1 then 1 else 2)
		sC(if wv == ")" then "(" else wv, 18 - k * 2.2, wy, 0.03, if k <= level - 1 then 1 else 2)
	end
	words(T("cctv_give_up"), 0.05, 0.93, 0.026, 2)
end

local function breach_ops(t: number, name: string, count: number, skin: number)
	if skin < 1 or skin > #BOTS + 3 or skin % 1 ~= 0 then
		skin = 1
	end
	local look = skin
	skin = if skin > 7 then 1 else skin -- (0.53) as at the aerial
	-- A far shop gets a longer scene: SC.pre seconds of the star being probed
	-- come first (its real loading goes on behind), then the move as ever.
	local rt = t
	t = math.max(0, rt - SC.pre)
	if not SC.born then
		SC.born = true
		local n = #SC_MOVES[skin]
		local pick = math.random(1, n)
		if pick == SC.last[skin] then
			pick = pick % n + 1
		end
		-- what becomes of the star, the scenery (the bot's own more often than not), who watches
		local out = math.random(1, 6)
		if out == SC.lo then
			out = out % 6 + 1
		end
		SC.out, SC.lo = out, out
		SC.bg = if math.random() < 0.55 then (NB.theme[look] or 2) else math.random(1, 5)
		SC.pal = math.random(0, 5) % 4
		local fc = SC.force
		if fc ~= nil then
			-- (the self test goes through them all)
			pick, SC.out, SC.bg, SC.pal = fc[1], fc[2], fc[3], fc[4]
		else
			SC.last[skin] = pick
			say(string.format("loading scene: bot %d, move %d (%s), star's end %d, scenery %d, watcher %d", skin, pick, SC_SAY[skin][pick], SC.out, SC.bg, SC.pal))
		end
		SC.move = pick
		SC.parts = {}
		local set = SC_CHARS[skin]
		for k = 1, 20 do
			local q, v = math.random() * math.pi * 2, 10 + math.random() * 26
			-- x speed, y speed (units a second), how long it lives, its character, how fast it turns (the three big pieces)
			SC.parts[k] = { math.cos(q) * v, math.sin(q) * v + 8, 0.5 + math.random() * 0.9, string.sub(set, k % 6 + 1, k % 6 + 1), if k <= 3 then (math.random() - 0.5) * 10 else 0 }
		end
	end
	SC.t = t
	local since = t - SC_HIT
	local shake = if since > 0 and since < 0.35 then (0.35 - since) * 0.05 else 0
	SC.ox, SC.oy = (math.random() - 0.5) * shake, (math.random() - 0.5) * shake
	local body = SC_BODY[look]
	if body == nil then
		local b = BOTS[look - 3]
		body = if b ~= nil then rgb(b.body[1], b.body[2], b.body[3]) else SC_BODY[1]
	end
	-- the move: its pose, and its own things (drawn over the bot, so kept aside for now)
	local P = { dx = 0.0, lift = 0.0, lean = 0.0, arm = 90.0, grow = 0.0, eyes = 0, kick = 0.0, noleaf = false, spin = false, flap = false, gone = false }
	local S = { x = SC_SX + 0.0, y = SC_SY + 0.0, scale = 7.0, rot = math.sin(math.min(t, SC_HIT) * 1.3) * 0.25, col = SC_GOLD, a = 1.0 }
	local main = ops
	ops = {}
	local okm, errm = pcall(SC_MOVES[skin][SC.move], P, S)
	local extra = ops
	ops = main
	if not okm then
		error(errm, 0)
	end
	-- back to rest after the hit, with a pleased little hop
	local r = sk(SC_HIT + 0.5, SC_HIT + 1.1)
	local hop = if t > SC_TEXT then math.abs(math.sin((t - SC_TEXT) * 7)) * 1.6 * math.max(0, 1 - (t - SC_TEXT) / 1.2) else 0
	P.dx, P.lean, P.grow = P.dx * (1 - r), P.lean * (1 - r), P.grow * (1 - r)
	P.arm = mix(P.arm, 90, r)
	P.lift = P.lift * (1 - r) + hop + math.sin(rt * 3) * 0.2 + (if skin == 5 then SC_FLY + math.sin(rt * 4) * 0.8 else 0)
	if rt < SC.pre then
		P.eyes = if rt % 1.6 < 0.12 then 1 else 2 -- watching the probe
	end
	-- the sky: a few far stars (fewer over scenery), the scenery, the ground, its dust
	for k = 0, if SC.bg == 5 then 5 else 2 do
		if math.sin(rt * 2.2 + k * 1.9) > -0.3 then
			words(if k % 2 == 0 then "." else "+", 0.08 + (k * 0.37) % 0.86, 0.2 + (k * 0.23) % 0.2, 0.022, 2)
		end
	end
	sc_back(skin, body, rt, since)
	rect(0.04, SC_GY + SC.oy, 0.92, SC_U * 0.35, 1, 1)
	words("_ . __ . _  .  __ _ .  _", 0.06, SC_GY + SC.oy + SC_U * 0.8, 0.02, 2)
	if not P.gone then
		sc_bot(P, skin, body, since)
	end
	-- the star, and what becomes of it
	if since < 0 then
		local sy = S.y + math.sin(rt * 2.4) * 0.6
		sS(S.x, sy, S.scale + math.sin(rt * 5) * 0.5, S.rot, S.col, S.a)
		if SC.pre > 0 and rt < SC.pre + 0.25 then
			-- the probe: a hot core turning the other way, sparks in orbit closing
			-- in, a scan line, and brackets locking on
			local k = math.min(1, rt / math.max(0.1, SC.pre))
			sS(S.x, sy, S.scale * (0.3 + 0.2 * k), -rt * 1.8, SC_HOT, 0.95)
			local orbit = 12 - 3.5 * k
			for j = 0, 5 do
				local q = rt * (1.6 + 1.6 * k) + j * math.pi / 3
				sC(if j % 2 == 0 then "*" else "+", S.x + math.cos(q) * orbit * 0.62, sy + math.sin(q) * orbit * 0.8, 0.024, if j % 3 == 0 then SC_HOT else SC_GOLD)
			end
			local sweep = sy + math.sin(rt * 3.3) * (S.scale + 1)
			sB(S.x, sweep, 13, 0.3, SC_HOT, 0.7)
			local lock = 11 - 3 * k
			sC("[", S.x - lock * 0.62 - 1, sy + 1, 0.04, 1)
			sC("]", S.x + lock * 0.62, sy + 1, 0.04, 1)
			local steps = if SC.pre > 2.5 then { "$ uplink --probe", T("cctv_step_silent"), T("cctv_step_tex"), T("cctv_step_keys") } else { "$ uplink --probe", T("cctv_step_tex") }
			local at = math.min(#steps, math.floor(rt / (SC.pre / #steps)) + 1)
			words(string.sub(steps[at], 1, math.floor((rt - (at - 1) * SC.pre / #steps) * 34)), 0.05, 0.125, 0.026, 2)
			words(string.format("%d%%", math.floor(k * 100)), 0.95, 0.125, 0.026, 3, true)
		end
	else
		if since < 0.12 then
			sS(S.x + 1.5, S.y, 9.5, 0.3, SC_HOT, 1)
		end
		local ring, ra = since * 30, 1 - since / 0.7
		if ra > 0 then
			for k = 0, 9 do
				local q = k * math.pi / 5 + 0.2
				sB(S.x + math.cos(q) * ring, S.y + math.sin(q) * ring, 0.8, 0.8, SC_HOT, ra)
			end
		end
		local out = SC.out
		if out == 2 then
			-- broken into small stars, that fall and bounce
			for k = 1, 5 do
				local pt = SC.parts[k]
				local x = S.x + pt[1] * 0.45 * since
				local y = math.abs(S.y + pt[2] * 0.5 * since - 30 * since * since - 1.2) + 1.2
				if since > 0.12 and since < 2.2 and x > -11 and x < 33 then
					sS(x, y, 2.4 * math.max(0.3, 1 - since / 2.2), since * (pt[5] + k), SC_GOLD, 1)
				end
			end
		elseif out == 3 then
			-- fireworks: three more go up after it
			for j = 0, 2 do
				local s2 = since - 0.25 - j * 0.3
				if s2 > 0 and s2 < 0.8 then
					local pt = SC.parts[j + 4]
					local cx, cy = S.x + pt[1] * 0.25, S.y + 6 + pt[2] * 0.15
					for k = 0, 7 do
						local q = k * math.pi / 4
						sC(if s2 < 0.4 then "*" else ".", cx + math.cos(q) * s2 * 8.7, cy + math.sin(q) * s2 * 14 - 8 * s2 * s2, 0.026, ({ SC_HOT, 6, 4 })[j + 1])
					end
				end
			end
		elseif out == 4 then
			-- it melts: drops, and a puddle that spreads
			local k = math.min(1, since / 1.4)
			if since < 1.6 then
				for i = 0, 6 do
					local ph = (since * 1.3 + i * 0.143) % 1
					sB(S.x - 4.5 + i * 1.5, mix(S.y + 3 - (i % 3) * 2, 1, ph * ph), 0.7, 1.6, SC_GOLD, 1 - k * 0.5)
				end
			end
			sB(S.x, 0.5, 13 * k, 0.9, SC_GOLD, 1)
			if since < 0.9 then
				sS(S.x, S.y - since * 4, S.scale * (1 - since / 0.9) + 0.3, 0.2, SC_GOLD, 1)
			end
		elseif out == 5 then
			-- it comes apart into the bot's own kind of thing, which drifts off its own way
			for k = 4, 17 do
				local pt = SC.parts[k]
				local life = since / (pt[3] * 1.8)
				local x = S.x + pt[1] * 0.3 * since + math.sin(since * 4 + k) * 1.5
				local y = S.y + pt[2] * 0.2 * since + (NB.drift[look] or -10) * since
				if life < 1 and y > 0.8 and x > -11 and x < 33 then
					if skin == 3 or skin == 4 then
						sB(x, y, 1.6, 0.8, if skin == 3 then LEAF else STEEL, 1 - life)
					else
						sC(pt[4], x, y, 0.026, if skin == 7 then NB.vio elseif life < 0.5 then SC_HOT else SC_GOLD)
					end
				end
			end
		elseif out == 6 then
			-- it pulls itself together, and leaves as a shooting star
			if since < 0.45 then
				sS(S.x, S.y, S.scale * (1 - since / 0.45) + 0.6, since * 20, SC_HOT, 1)
			elseif since < 1.15 then
				local q = (since - 0.45) / 0.7
				local x, y = S.x + q * 18, S.y + q * 30
				sS(x, y, 2.2, q * 9, SC_GOLD, 1)
				for i = 1, 5 do
					sB(x - i * 1.3, y - i * 2.2, 1.2 - i * 0.18, 1.2 - i * 0.18, SC_HOT, 1 - i * 0.18)
				end
			end
		else
			-- blown to sparks
			for k, pt in ipairs(SC.parts) do
				local life = since / pt[3]
				if life < 1 then
					local x = S.x + pt[1] * since
					local y = S.y + pt[2] * since - 22 * since * since
					if y > 0.8 and x > -11 and x < 33 then
						if k <= 3 then
							sS(x, y, 2.6 * (1 - life) + 0.8, since * pt[5], SC_GOLD, 1)
						else
							sC(pt[4], x, y, 0.026, if life < 0.4 then SC_HOT elseif life < 0.75 then SC_GOLD else 7)
						end
					end
				end
			end
		end
	end
	-- the move's own things, over the bot and the star
	table.move(extra, 1, #extra, #ops + 1, ops)
	if since > 0 and since < 0.3 then
		rect(0, 0.045, 1, 0.955, SC_HOT, (0.3 - since) / 0.3 * 0.7)
	end
	-- the words
	local who = T("cctv_breaching", name)
	words(string.sub(who, 1, math.floor(rt * 28)), 0.05, 0.08, 0.028, 1)
	if t > 0.3 and t < SC_TEXT then
		words(string.sub(SC_SAY[skin][SC.move], 1, math.floor((t - 0.3) * 30)), 0.05, 0.125, 0.026, 2)
	end
	if t > SC_TEXT then
		local n = math.floor((t - SC_TEXT) * 26)
		local msg = T("con_access_granted")
		rect(0.12, 0.2, 0.76, 0.1, 8, 0.92)
		rect(0.12, 0.2, 0.76, 0.004, 1, 1)
		rect(0.12, 0.296, 0.76, 0.004, 1, 1)
		rect(0.12, 0.2, 0.006, 0.1, 1, 1)
		rect(0.874, 0.2, 0.006, 0.1, 1, 1)
		words(string.sub(msg, 1, n), 0.2, 0.218, 0.036, 3)
		if n > #msg + 4 then
			words(string.sub(if count < 0 then T("cctv_uplink_ready") else T("cctv_cams_online", count), 1, n - #msg - 4), 0.2, 0.262, 0.024, 1)
		end
	end
end

-- One building's cameras only. The game's list for a site can run over two
-- shops (the bank's nine took in the food shop next door), so the cameras are
-- sorted by the interior each one hangs in. The interior the player stands in
-- wins; outside, the one at the chosen place's own point. A camera on an
-- outside wall goes with the interior of the indoor camera nearest to it.
local function split_interiors(place: any, ped: any)
	if #CC.cams < 2 then
		return
	end
	local seen: { [number]: number } = {}
	for i, c in ipairs(CC.cams) do
		local ok, inr = call("INTERIOR::GET_INTERIOR_AT_COORDS", "v3->i32", c.x, c.y, c.z - 0.6)
		c.inr = if ok and type(inr) == "number" then inr else 0
		seen[c.inr] = (seen[c.inr] or 0) + 1
		say(string.format("  camera %d at %.1f %.1f %.1f hangs in interior %d", i, c.x, c.y, c.z, c.inr))
	end
	local mine, why = 0, "the one the player stands in"
	if ped ~= nil then
		local ok, inr = call("INTERIOR::GET_INTERIOR_FROM_ENTITY", "h->i32", ped)
		mine = if ok and type(inr) == "number" then inr else 0
	end
	if mine == 0 or seen[mine] == nil then
		local ok, inr = call("INTERIOR::GET_INTERIOR_AT_COORDS", "v3->i32", place.x, place.y, place.z + 0.5)
		mine, why = if ok and type(inr) == "number" then inr else 0, "the one at the place's own point"
	end
	if mine == 0 or seen[mine] == nil then
		-- neither: the interior of the indoor camera nearest to the place's point
		local bd = 1e9
		for _, c in ipairs(CC.cams) do
			local d = (c.x - place.x) ^ 2 + (c.y - place.y) ^ 2
			if c.inr ~= 0 and d < bd then
				bd, mine, why = d, c.inr, "the one of the camera nearest the place's point"
			end
		end
	end
	if mine == 0 then
		say("  no camera hangs in an interior: all are kept")
		return
	end
	local keep: { any } = {}
	for _, c in ipairs(CC.cams) do
		local inr = c.inr
		if inr == 0 then
			local bd = 1e9
			for _, o in ipairs(CC.cams) do
				local d = (c.x - o.x) ^ 2 + (c.y - o.y) ^ 2 + (c.z - o.z) ^ 2
				if o.inr ~= 0 and d < bd then
					bd, inr = d, o.inr
				end
			end
		end
		if inr == mine then
			table.insert(keep, c)
		end
	end
	-- One shop can be more than one interior (0.29: a gun shop's two cameras,
	-- 7 m apart, hung in two interiors, and one was left out). A camera of
	-- another interior is this building's too if it hangs within 12 m of one
	-- that is kept; only a camera well away from all of them is next door's.
	local grew = true
	while grew do
		grew = false
		for _, c in ipairs(CC.cams) do
			if not table.find(keep, c) then
				local near = 1e9
				for _, o in ipairs(keep) do
					near = math.min(near, math.sqrt((c.x - o.x) ^ 2 + (c.y - o.y) ^ 2 + (c.z - o.z) ^ 2))
				end
				if near <= 12 then
					table.insert(keep, c)
					grew = true
					say(string.format("  camera at %.1f %.1f %.1f (interior %d) is %.0f m from a kept one: kept too", c.x, c.y, c.z, c.inr, near))
				end
			end
		end
	end
	for _, c in ipairs(CC.cams) do
		if #keep > 0 and not table.find(keep, c) then
			local near = 1e9
			for _, o in ipairs(keep) do
				near = math.min(near, math.sqrt((c.x - o.x) ^ 2 + (c.y - o.y) ^ 2 + (c.z - o.z) ^ 2))
			end
			say(string.format("  camera at %.1f %.1f %.1f (interior %d) is %.0f m from the nearest kept one: left out as next door's", c.x, c.y, c.z, c.inr, near))
		end
	end
	say(string.format("  interior %d is this building (%s): %d of %d camera(s) kept", mine, why, #keep, #CC.cams))
	if #keep > 0 then
		CC.cams = keep
	end
end

local function cctv_frame(dt: number, keys: any, info: any): (boolean, string?, number?)
	CC.idle = 0
	CC.skin = num(info.skin, 1)
	CC.t += dt
	if CC.stage == "scan" then
		head(T("cctv_head"))
		words("$ ./cctv --connect", 0.05, 0.08, 0.03, 1)
		words(T("cctv_scanning"), 0.05, 0.14, 0.03, 2)
		local k = math.min(1, CC.t / 1.6)
		rect(0.05, 0.21, 0.9, 0.02, 2, 0.25)
		rect(0.05, 0.21, 0.9 * k, 0.02, 1, 1)
		words(string.format("%d%%", math.floor(k * 100)), 0.95, 0.25, 0.028, 1, true)
		if k >= 1 then
			if #CC.places == 0 then
				CC.stage = "off"
				return true, T("cctv_none_range"), nil
			elseif #CC.places == 1 then
				-- one building in range: straight to its handshake
				CC.place = CC.places[1]
				CC.stage, CC.t, CC.pos, CC.dir, CC.locks, CC.miss, CC.gate = "gate", 0.0, 0.0, 1, 0, 0, 0.3 + math.random() * 0.5
				CC.planned = false
				if CC.place.far then
					CC.stage, CC.wt, CC.wn = "wake", 0.0, -1
				end
			else
				CC.stage, CC.t = "list", 0.0
			end
		end
		return keys.back == true, nil, nil
	elseif CC.stage == "list" then
		if CC.woke then
			far_drop()
			CC.woke = false
		end
		head(T("cctv_head_list"))
		local n = #CC.places
		if keys.up then
			CC.sel = if CC.sel > 1 then CC.sel - 1 else n
		elseif keys.down then
			CC.sel = if CC.sel < n then CC.sel + 1 else 1
		end
		for i, p in ipairs(CC.places) do
			local y = 0.03 + i * 0.07
			if i == CC.sel then
				rect(0.03, y - 0.008, 0.94, 0.05, 1, 1)
			end
			words(p.name, 0.05, y, 0.03, if i == CC.sel then 5 else 1)
			words(string.format("%s%dm", if p.map then T("cctv_tag_map") elseif p.far then T("cctv_tag_far") else "", math.floor(p.d)), 0.95, y, 0.03, if i == CC.sel then 5 else 2, true)
		end
		words(T("cctv_map_tip"), 0.05, 0.885, 0.022, 2)
		words(T("cctv_list_hint"), 0.05, 0.93, 0.026, 2)
		if keys.back or keys.left then
			CC.stage = "off"
			return true, nil, nil
		elseif (keys.accept or keys.act or keys.right) and n > 0 then
			CC.place = CC.places[CC.sel]
			CC.stage, CC.t, CC.pos, CC.dir, CC.locks, CC.miss, CC.gate = "gate", 0.0, 0.0, 1, 0, 0, 0.3 + math.random() * 0.5
			CC.planned = false
			if CC.place.far then
				CC.stage, CC.wt, CC.wn = "wake", 0.0, -1
			end
		end
		return false, nil, nil
	elseif CC.stage == "wake" then
		-- A far building: the game is asked to load its spot, and the place is
		-- used only when its OWN camera list has come up and has stopped
		-- growing (the same count twice, 0.4 s apart). Its cameras are read at
		-- once, while it is loaded; then the handshake.
		head(T("cctv_head_reach", CC.place.name))
		local pl = CC.place
		-- a far place is reached on foot only: said at once, not after the wait
		local me = player()
		local okv, inveh = call("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", me, false, false, false)
		if me ~= nil and okv and inveh == true then
			CC.stage = "off"
			far_drop()
			return true, if pl.map then T("cctv_in_car") else T("cctv_on_foot", pl.name), nil
		end
		if not CC.woke then
			CC.woke = true
			-- (0.28 asked with a focus alone: enough at 137 m, but a bank marked on
			-- the map 2.8 km off never brought its cameras up in 15 s. The full
			-- hold is asked for from the start now, and a map marker gets 40 s.)
			CC.awayno, CC.wl = false, false
			far_hold(pl.x, pl.y, pl.z, 80.0)
			say(string.format("wake: loading the spot of '%s' at %.0f %.0f %.0f (%.0f m away)", pl.name, pl.x, pl.y, pl.z, pl.d))
		end
		local okw, errw = pcall(wake_draw, pl, 4.6)
		if not okw and not SC.told then
			SC.told = true
			say("wake screen faulted: " .. tostring(errw))
		end
		local quit: string? = nil
		if keys.back then
			quit = ""
		elseif CC.t > (if pl.map then 40 else 8) then
			quit = T("cctv_out_reach", pl.name)
		elseif CC.t - CC.wt >= 0.4 then
			CC.wt = CC.t
			local site = site_of(pl)
			local n = 0
			if site ~= 0 then
				local okc, cnt = call("SCRIPT::_GET_ENTITY_FIXTURE_TYPE_COUNT", "u32,u32->u32", site, CC.camtype or 0)
				n = if okc and type(cnt) == "number" then cnt else 0
			end
			local okwl, wl = call("STREAMING::IS_LOAD_SCENE_LOADED", "->b")
			CC.wl = okwl and wl == true
			if site == 0 and (CC.t > 4.6 or (CC.hops[pl.name] and CC.t > 1.2)) then
				-- (0.33 took the player there at this point, and it worked: the list came
				-- up 0.8 s after they arrived. But the phone is in the player's hand, so
				-- it and the picture behind it went too.) The place is only marked here.
				-- The player is taken there later, at the moment the feed opens, when
				-- the phone is out of the picture anyway and the screen is covered
				-- (the "link" stage).
				pl.hop = true
				CC.hops[pl.name] = true
				say(string.format("wake: '%s' brings no camera list up from here (%.1f s): its cameras will be read as the feed opens", pl.name, CC.t))
				CC.stage, CC.t = "gate", 0.0
				return false, nil, nil
			end
			if site == 0 and (CC.t % 2) < 0.45 then
				-- what the game has at that spot so far
				local okl, done = call("STREAMING::IS_LOAD_SCENE_LOADED", "->b")
				local okc2, nl = call("SCRIPT::_GET_LOADED_ROBBERY_SITE_COUNT", "->u32")
				local okn, near = call("SCRIPT::_GET_NEAREST_ROBBERY_SITE", "v3,f32,b,b->u32", pl.x, pl.y, pl.z, 400.0, false, false)
				local oki, inr = call("INTERIOR::GET_INTERIOR_AT_COORDS", "v3->i32", pl.x, pl.y, pl.z)
				say(string.format("wake: %.1f s: load scene loaded %s, %s site(s) loaded in all, nearest site within 400 m of the spot %s, interior at the spot %s", CC.t, tostring(done), tostring(nl), tostring(near), tostring(inr)))
				-- (0.31: the northern shops are open and marked like the local ones, yet
				-- bring no site up.) The nearest-site call takes two yes/no values this
				-- script has always passed as "no": asked every way here, and any site
				-- that answers is asked for its cameras.
				-- (0.36, from the game's code: a camera list is made for a shop only while
				-- some ped stands within reach of it; every ped looks for the shops round
				-- ITSELF about once a second. So a far shop with nobody in it has none.)
				-- Is anybody there, and is there ground for people to be put on?
				local pb = buffer.create(16)
				local okp, anyp = call("PED::GET_CLOSEST_PED", "v3,f32,b,b,buf,b,b,b,b->b", pl.x, pl.y, pl.z, 60.0, true, true, pb, false, false, false, false)
				local okm, nav = call("PATH::IS_NAVMESH_LOADED_IN_AREA", "v3,v3->b", pl.x - 40, pl.y - 40, pl.z - 10, pl.x + 40, pl.y + 40, pl.z + 10)
				say(string.format("wake:   a ped within 60 m of the spot: %s (call ok %s); walk mesh loaded there: %s (call ok %s)", tostring(anyp), tostring(okp), tostring(nav), tostring(okm)))
				-- (0.36 also asked the game to load the walk mesh there. The game keeps such
				-- a request in one of a few slots it shares with its own scripts and has no
				-- call that gives one back, so that is not done any more.)
				for v = 1, 0 do
					local a, b = v ~= 2, v ~= 1
					local okv, sv = call("SCRIPT::_GET_NEAREST_ROBBERY_SITE", "v3,f32,b,b->u32", pl.x, pl.y, pl.z, 400.0, a, b)
					local cams = "-"
					if okv and type(sv) == "number" and sv ~= 0 then
						local okc3, c3 = call("SCRIPT::_GET_ENTITY_FIXTURE_TYPE_COUNT", "u32,u32->u32", sv, CC.camtype or 0)
						cams = tostring(c3) .. " (call ok " .. tostring(okc3) .. ")"
					end
					say(string.format("wake:   nearest site asked with %s, %s: %s; its cameras: %s", tostring(a), tostring(b), tostring(sv), cams))
				end
			end
			say(string.format("wake: %.1f s, site %d, %d camera(s)", CC.t, site, n))
			if n > 0 and n == CC.wn then
				pl.site, pl.far = site, false
				CC.fx = {}
				plan_raw(pl, nil)
				local oki, erri = pcall(split_interiors, pl, nil)
				if not oki then
					say("interior split faulted: " .. tostring(erri))
				end
				apply_aims()
				local okn, errn = pcall(name_cams)
				if not okn then
					say("naming faulted: " .. tostring(errn))
				end
				CC.planned = #CC.cams > 0
				-- (0.23 let go of the spot here: by the time the handshake and the
				-- loading scene were over the far building had gone again, and its
				-- feed opened on a half-loaded room with nobody in it. The spot is
				-- now held until the player leaves ./cctv.)
				if CC.planned then
					-- from here on its first camera's spot is held in full detail
					far_hold(CC.cams[1].x, CC.cams[1].y, CC.cams[1].z, 60.0)
					say(string.format("wake: '%s' is up with %d camera(s)", pl.name, #CC.cams))
					CC.stage, CC.t = "gate", 0.0
				else
					quit = T("cctv_no_cams", pl.name)
				end
			end
			CC.wn = n
		end
		if quit ~= nil then
			if CC.woke then
				far_drop()
				CC.woke = false
			end
			say("wake: given up on '" .. pl.name .. "' (" .. quit .. ")")
			if quit == "" and #CC.places > 1 then
				CC.stage = "list"
				return false, nil, nil
			end
			CC.stage = "off"
			return true, if quit == "" then nil else quit, nil
		end
		return false, nil, nil
	elseif CC.stage == "gate" then
		-- the handshake: stop the carrier inside the window, twice; three misses and the line drops
		head(T("cctv_head_gate", CC.place.name))
		CC.pos += CC.dir * dt * (0.55 + CC.locks * 0.15) -- (0.8 + 0.35 a lock until 0.14: six of eight tries failed)
		if CC.pos >= 1 then
			CC.pos, CC.dir = 1, -1
		elseif CC.pos <= 0 then
			CC.pos, CC.dir = 0, 1
		end
		words("$ ssh dvr@" .. string.gsub(CC.place.name, "[^%a%d]", ""), 0.05, 0.08, 0.028, 1)
		words(T("cctv_gate_status", CC.locks, CC.miss), 0.05, 0.14, 0.03, 3)
		rect(0.05, 0.3, 0.9, 0.05, 2, 0.2)
		rect(0.05 + 0.9 * (CC.gate - 0.14), 0.3, 0.9 * 0.28, 0.05, 1, 0.45)
		rect(0.05 + 0.9 * CC.pos - 0.008, 0.285, 0.016, 0.08, 3, 1)
		words(T("cctv_gate_tip"), 0.05, 0.42, 0.028, 2)
		words(T("cctv_hang_up"), 0.05, 0.93, 0.026, 2)
		if keys.back then
			if #CC.places > 1 then
				CC.stage = "list"
			else
				CC.stage = "off"
				return true, nil, nil
			end
		elseif keys.act or keys.accept or (info.sm == true and math.abs(CC.pos - CC.gate) <= 0.04) then -- (0.54) Larp Bot's simple mode: the carrier locks by itself
			if math.abs(CC.pos - CC.gate) <= 0.15 then
				CC.locks += 1
				CC.gate = 0.18 + math.random() * 0.64
				if CC.locks >= 2 then
					if not CC.planned and not CC.place.hop then
						-- (a far building's cameras were read while its spot was loaded)
						local ped = player()
						CC.fx = {}
						plan_raw(CC.place, ped)
						local oki, erri = pcall(split_interiors, CC.place, ped)
						if not oki then
							say("interior split faulted: " .. tostring(erri))
						end
						apply_aims()
						local okn, errn = pcall(name_cams)
						if not okn then
							say("naming faulted: " .. tostring(errn))
						end
					end
					if #CC.cams == 0 and not CC.place.hop then
						CC.stage = "off"
						return true, T("cctv_no_cams", CC.place.name), nil
					end
					say(string.format("in at %s: %d camera(s)", CC.place.name, #CC.cams))
					CC.stage, CC.t, CC.ci = "breach", 0.0, 1
					AN.name, AN.count = CC.place.name, if CC.place.hop and not CC.planned then -1 else #CC.cams
					SC.born = false
					-- as long as the place needs: a shop read on site 3.2 s more, any other far one 1.6 s
					SC.pre = if CC.place.hop and not CC.planned then 3.2 elseif CC.woke then 1.6 else 0.0
					-- the price: 15 for a building in range (what Larp Bot's own side jobs
					-- cost), 20 for a far one, 30 for one reached through the map or read on
					-- site; twice that while overclocked, like everything else
					local fee = if CC.place.hop or CC.place.map then 30 elseif CC.woke then 20 else 15
					return false, nil, fee * (if info.oc == true then 2 else 1)
				end
			else
				CC.miss += 1
				if CC.miss >= 3 then
					CC.stage = "off"
					say("handshake failed at " .. CC.place.name)
					return true, T("cctv_refused"), 10
				end
			end
		end
		return false, nil, nil
	elseif CC.stage == "breach" then
		-- the loading scene, on the phone's own display. It ends by itself, or on a key after half a second.
		head("tty3: " .. CC.place.name)
		local oks, errs = pcall(breach_ops, CC.t, AN.name, AN.count, CC.skin)
		if not oks and not SC.told then
			SC.told = true
			say("loading scene faulted: " .. tostring(errs))
		end
		if not oks or CC.t > SC_END + SC.pre or (CC.t > 0.5 and (keys.act or keys.accept or keys.right or keys.back)) then
			CC.stage, CC.t = "cams", 0.0
			if CC.place.hop and not CC.planned then
				CC.stage, CC.wt, CC.wn = "link", 0.0, -1
			end
		end
		return false, nil, nil
	elseif CC.stage == "link" then
		-- A shop whose camera list the game makes only round the player. The
		-- screen is covered (cctv_hud) and shows a camera of the script's own,
		-- so the phone is out of the picture as in any feed; under that cover
		-- the player is taken over the shop, the list is read as soon as it has
		-- stopped growing, the player is put back, and the first feed opens.
		head("tty3: " .. CC.place.name)
		words(T("cctv_acquiring") .. string.rep(".", math.floor(CC.t * 3) % 4), 0.05, 0.08, 0.03, 2)
		local pl = CC.place
		local quit: string? = nil
		if not CC.link then
			local okm, cam = call("CAMERA::CREATE_CAMERA_WITH_PARAMS", "u32,v3,v3,f32,b,i32->i32", CAM_KIND, pl.x, pl.y, pl.z + AWAY_UP, -1.2, 0.0, 0.0, 52.0, true, ROT_ZYX)
			if not okm or type(cam) ~= "number" or cam == 0 then
				say("link: the game made no camera: " .. tostring(cam))
				quit = T("cctv_no_pic")
			else
				CC.cam, CC.link = cam, true
				call("CAMERA::SET_CAM_ACTIVE", "i32,b->", cam, true)
				call("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", true, false, 0, true, false, 0)
				if not CC.woke then
					CC.woke = true
					far_hold(pl.x, pl.y, pl.z, 80.0)
				end
				say("link: screen covered, picture moved to '" .. pl.name .. "'")
				CC.lt, CC.lp = -1.0, 0.0
				if not away_go(pl) then
					quit = T("cctv_on_foot", pl.name)
				end
			end
		elseif CC.lt >= 0 then
			-- the cameras are read and the player is home: a moment more under the
			-- cover while the first camera's room settles, then its feed
			-- (0.38 gave this 1.5 s: the first camera shown still came up with black,
			-- unloaded textures; the later ones were fine.) The covered camera now
			-- sits where the first feed will and looks the same way, so the game
			-- loads what that feed shows; the feed opens when the game says that
			-- view is loaded, 2.5 s at the least and 6 s at the most.
			local since = CC.t - CC.lt
			local okv, vl = call("STREAMING::IS_LOAD_SCENE_LOADED", "->b")
			CC.lp = 0.7
			if (since >= 1.2 and okv and vl == true) or since >= 4 then
				say(string.format("link: tuning starts %.1f s after the cameras were read (view loaded %s)", since, tostring(vl)))
				CC.lt, CC.want = -1.0, nil
				if tune_start() then
					CC.stage, CC.t = "tune", 0.0
				else
					quit = T("cctv_no_pic")
				end
			end
		elseif keys.back then
			quit = ""
		elseif CC.t > 18 then
			quit = T("cctv_no_cams", pl.name)
		elseif CC.t - CC.wt >= 0.3 then
			CC.wt = CC.t
			local site = site_of(pl)
			local n = 0
			if site ~= 0 then
				local okc, cnt = call("SCRIPT::_GET_ENTITY_FIXTURE_TYPE_COUNT", "u32,u32->u32", site, CC.camtype or 0)
				n = if okc and type(cnt) == "number" then cnt else 0
			end
			say(string.format("link: %.1f s, site %d, %d camera(s)", CC.t, site, n))
			-- (0.37 read the list the moment it stopped growing, 1.2 s in: on a first
			-- visit the room was still half loaded, one camera was hung inside a wall
			-- and the names came out different from the second visit's.) The room is
			-- given time first: the game's own "loaded" answer and at least 3.5 s on a
			-- first visit this session (2 s later), 7 s at the very most.
			local okll, ll = call("STREAMING::IS_LOAD_SCENE_LOADED", "->b")
			local need = if CC.seen[pl.name] then 2.0 else 3.5
			-- (0.38: the game said "loaded" 3.8 s in, yet the cameras came out under
			-- a first visit's names again: the room itself was not ready.) The
			-- interior at the shop must be ready as well.
			local oki, inr = call("INTERIOR::GET_INTERIOR_AT_COORDS", "v3->i32", pl.x, pl.y, pl.z)
			local room = true
			if oki and type(inr) == "number" and inr ~= 0 then
				local okr, rd = call("INTERIOR::IS_INTERIOR_READY", "i32->b", inr)
				room = not okr or rd == true
			end
			local ready = (CC.t >= need and okll and ll == true and room) or CC.t >= 8
			CC.lp = math.min(0.7, (if n > 0 then 0.3 else 0.0) + 0.4 * math.min(1, CC.t / need))
			if n > 0 and n == CC.wn and ready then
				CC.seen[pl.name] = true
				pl.site, pl.far = site, false
				CC.fx = {}
				plan_raw(pl, nil)
				local oki, erri = pcall(split_interiors, pl, nil)
				if not oki then
					say("interior split faulted: " .. tostring(erri))
				end
				apply_aims()
				local okn, errn = pcall(name_cams)
				if not okn then
					say("naming faulted: " .. tostring(errn))
				end
				CC.planned = #CC.cams > 0
				if CC.planned then
					away_back("cameras read")
					far_hold(CC.cams[1].x, CC.cams[1].y, CC.cams[1].z, 60.0)
					say(string.format("link: '%s' is up with %d camera(s), read %.1f s in (room ready %s)", pl.name, #CC.cams, CC.t, tostring(room)))
					CC.lt = CC.t
					local c1 = CC.cams[1]
					call("CAMERA::SET_CAM_COORD", "i32,v3,b->", CC.cam, c1.x, c1.y, c1.z, false)
					call("CAMERA::SET_CAM_ROT", "i32,v3,i32,b->", CC.cam, c1.pitch, 0.0, c1.yaw, ROT_ZYX, false)
				else
					quit = T("cctv_no_cams", pl.name)
				end
			end
			CC.wn = n
		end
		if quit ~= nil then
			say("link: given up on '" .. pl.name .. "' (" .. quit .. ")")
			if CC.cam == nil and CC.link then
				-- (the feed's camera was not made: the game's own picture comes back)
				call("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", false, false, 0, true, false, 0)
			end
			far_drop()
			CC.woke, CC.link = false, false
			if quit == "" and #CC.places > 1 then
				CC.stage = "list"
				return false, nil, nil
			end
			CC.stage = "off"
			return true, if quit == "" then nil else quit, nil
		end
		return false, nil, nil
	elseif CC.stage == "cams" then
		head("tty3: " .. CC.place.name)
		words(T("cctv_connected"), 0.05, 0.08, 0.03, 3)
		local n = #CC.cams
		if keys.up then
			CC.ci = if CC.ci > 1 then CC.ci - 1 else n
		elseif keys.down then
			CC.ci = if CC.ci < n then CC.ci + 1 else 1
		end
		for i, c in ipairs(CC.cams) do
			local y = 0.1 + i * 0.07
			if i == CC.ci then
				rect(0.03, y - 0.008, 0.94, 0.05, 1, 1)
			end
			words(string.format("CAM %02d  %s", i, c.name), 0.05, y, 0.03, if i == CC.ci then 5 else 1)
		end
		if n == 0 then
			words(T("cctv_no_place"), 0.05, 0.17, 0.03, 4)
		end
		words(T("cctv_cams_hint"), 0.05, 0.93, 0.026, 2)
		if (keys.back or keys.left) and #CC.places <= 1 then
			CC.stage = "off"
			return true, T("cctv_disconnected"), nil
		elseif keys.back or keys.left then
			CC.stage = "list"
		elseif (keys.accept or keys.act or keys.right) and n > 0 then
			if not CC.place.tuned and not CC.roomless then
				CC.want = CC.cams[CC.ci]
				if tune_start() then
					CC.stage, CC.t = "tune", 0.0
					return false, nil, nil
				end
			end
			if view_start() then
				CC.stage = "view"
			else
				return true, T("cctv_no_pic"), nil
			end
		end
		return false, nil, nil
	elseif CC.stage == "tune" then
		-- every camera's room, under the covered screen (see tune_tick)
		head("tty3: " .. CC.place.name)
		words(T("cctv_tuning") .. string.rep(".", math.floor(CC.t * 3) % 4), 0.05, 0.08, 0.03, 2)
		if keys.back then
			cover_end()
			CC.stage = "cams"
			return false, nil, nil
		end
		if CC.t > 30 then
			for _, c in ipairs(CC.cams) do
				c.rdone = true
			end
		end
		local okt, fin = pcall(tune_tick, dt)
		if not okt then
			say("tuning faulted: " .. tostring(fin))
			CC.roomless, fin = true, true
		end
		CC.lp = if CC.place.hop then 0.7 + 0.3 * (1 - CC.tu / math.max(1, #CC.cams)) else 1 - CC.tu / math.max(1, #CC.cams)
		if fin then
			local oke, erre = pcall(tune_end)
			if not oke then
				say("tuning's end faulted: " .. tostring(erre))
				CC.place.tuned = true
			end
			CC.ci = 1
			for i, c in ipairs(CC.cams) do
				if c == CC.want then
					CC.ci = i
				end
			end
			call("CAMERA::SET_CAM_ACTIVE", "i32,b->", CC.cam, false)
			call("CAMERA::DESTROY_CAM", "i32,b->", CC.cam, false)
			CC.cam, CC.want, CC.tsub = nil, nil, ""
			if view_start() then
				CC.link = false
				CC.stage = "view"
			else
				cover_end()
				CC.stage = "off"
				return true, T("cctv_no_pic"), nil
			end
		end
		return false, nil, nil
	elseif CC.stage == "view" then
		-- (the phone is out of the picture now: this is only what its display holds meanwhile)
		head(T("cctv_head_live"))
		words(CC.hud, 0.05, 0.08, 0.026, 1)
		local n = #CC.cams
		if keys.back then
			view_stop("disconnect")
			CC.stage = "cams"
		elseif keys.left or keys.right then
			CC.ci = if keys.right then CC.ci % n + 1 else (CC.ci - 2) % n + 1
			CC.cut, CC.nudge, CC.tilt, CC.vt = 0.35, 0.0, 0.0, 0.0
			say(string.format("switched to camera %d ('%s')", CC.ci, CC.cams[CC.ci].name))
		elseif keys.down then
			save_aim() -- (not A: Larp Bot switches the phone's select button off while its app is up)
		elseif keys.act then
			CC.zoom = not CC.zoom
		elseif keys.up then
			CC.nv = not CC.nv
			call("GRAPHICS::SET_NIGHTVISION", "b->", CC.nv)
		end
		if CC.live then
			view_tick(dt)
		end
		return false, nil, nil
	end
	return true, nil, nil
end

-- ./cctv --tag: what the middle of the game's picture is on becomes a known camera model
local function tag_at(dry: boolean): any
	local ped = player()
	local okc, cx, cy, cz = call("CAMERA::GET_GAMEPLAY_CAM_COORD", "->v3")
	local okr, rx, _ry, rz = call("CAMERA::GET_GAMEPLAY_CAM_ROT", "i32->v3", ROT_ZYX)
	if ped == nil or not okc or not okr or type(cx) ~= "number" or type(cy) ~= "number" or type(cz) ~= "number" or type(rx) ~= "number" or type(rz) ~= "number" then
		return T("cctv_tag_no_cam")
	end
	local fx, fy, fz = -math.sin(rz) * math.cos(rx), math.cos(rz) * math.cos(rx), math.sin(rx)
	local d, hx, hy, hz, e, nx, ny, nz = ray(cx, cy, cz, cx + fx * 60, cy + fy * 60, cz + fz * 60, ped)
	if d == nil or hx == nil or hy == nil or hz == nil then
		if not dry then
			say("tag: nothing in the middle of the picture within 60 m")
		end
		return T("cctv_tag_empty")
	end
	if dry then
		return string.format("%.1f m   %s", d, if e ~= nil and e ~= NO_HANDLE then T("cctv_tag_obj") else T("cctv_tag_wall"))
	end
	-- which way the camera there looks: out from the wall it hangs on, or, if the
	-- surface does not say (a ceiling, the top of a pole), back towards the player
	local ox, oy = -fx, -fy
	if type(nx) == "number" and type(ny) == "number" and nx == nx and ny == ny and nx * nx + ny * ny > 0.3 and nx * nx + ny * ny < 1.2 then
		ox, oy = nx, ny
	end
	local ol = math.max(0.01, math.sqrt(ox * ox + oy * oy))
	ox, oy = ox / ol, oy / ol
	local tag = { hx + ox * 0.35, hy + oy * 0.35, hz - 0.1, ox, oy }
	for i = #CC.tags, 1, -1 do
		local g = CC.tags[i]
		if (g[1] - tag[1]) ^ 2 + (g[2] - tag[2]) ^ 2 + (g[3] - tag[3]) ^ 2 < 4 then
			table.remove(CC.tags, i) -- the same camera tagged again: the new aim replaces the old
		end
	end
	table.insert(CC.tags, tag)
	while #CC.tags > 60 do
		table.remove(CC.tags, 1)
	end
	pcall(vise.storage.set, "cctv_tags", CC.tags)
	local what = "no object (the building itself)"
	if e ~= nil and e ~= NO_HANDLE then
		local okm, model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", e)
		local okp, ex, ey, ez = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", e, false)
		local okh, hd = call("ENTITY::GET_ENTITY_HEADING", "h->f32", e)
		what = "handle " .. hex(e) .. ", model " .. tostring(if okm then model else "?") .. (if okh and type(hd) == "number" then string.format(", heading %.0f deg", math.deg(hd)) else "")
		if okp and type(ex) == "number" and type(ey) == "number" and type(ez) == "number" then
			what ..= string.format(", whose own point is %.1f m from the spot hit", math.sqrt((ex - hx) ^ 2 + (ey - hy) ^ 2 + (ez - hz) ^ 2))
		end
	end
	say(string.format("tagged a camera at %.1f %.1f %.1f, %.1f m away, facing %.0f deg (normal %s %s %s); %s; %d kept", hx, hy, hz, d,
		math.deg(math.atan2(-ox, oy)), tostring(nx), tostring(ny), tostring(nz), what, #CC.tags))
	if string.find(what, "0x0000000000000000", 1, true) or string.find(what, "no object", 1, true) then
		return T("cctv_tag_no_obj", #CC.tags)
	end
	return T("cctv_tag_ok", #CC.tags)
end

local function tag_pick(_info: any): any
	return tag_at(false)
end

-- the readout over a live feed, drawn on the screen itself: Larp Bot's green,
-- the keys as badges, and the bot itself keeping watch in the corner
local HUD_BOT = { { 0.94, 0.5, 0.14 }, { 0.27, 0.51, 0.9 }, { 0.41, 0.59, 0.28 } } -- classic, wizard, tree
local GR, GG, GB = 0.25, 1, 0.42
local function badge(x: number, y: number, key: string, label: string, h: number): number
	local dr, dtx = vise.ui.draw_rect, vise.ui.draw_text
	local kw, kh = vise.ui.measure_text(key)
	local lw = vise.ui.measure_text(label)
	if kw <= 0 then
		kw, kh, lw = #key * 9, 16, #label * 9
	end
	local bw = math.max(h, kw + h * 0.6)
	dr(x, y, bw, h, GR, GG, GB, 0.95, h * 0.28)
	dtx(x + (bw - kw) / 2, y + (h - kh) / 2, key, 0.02, 0.07, 0.03, 1)
	dtx(x + bw + h * 0.3, y + (h - kh) / 2, label, GR, GG, GB, 0.95)
	return x + bw + h * 0.3 + lw + h * 0.9
end

local function hud_bot(x: number, y: number, u: number)
	local dr = vise.ui.draw_rect
	local c = HUD_BOT[CC.skin]
	if c == nil then
		local b = BOTS[CC.skin - 3]
		c = if b ~= nil then { b.body[1] / 255, b.body[2] / 255, b.body[3] / 255 } else HUD_BOT[1]
	end
	y += math.sin(CC.vt * 2.2) * u * 0.25 -- it bobs
	dr(x + 3.2 * u, y - 1.3 * u, 0.6 * u, 1.3 * u, 0.3, 0.75, 0.3, 1, 0) -- the leaf's stalk
	dr(x + 3.6 * u, y - 1.7 * u, 1.6 * u, 0.8 * u, 0.3, 0.85, 0.35, 1, 0.3 * u)
	dr(x, y, 7 * u, 4.4 * u, c[1], c[2], c[3], 1, 0.5 * u)
	dr(x - 1 * u, y + 1.6 * u, 1 * u, 1.4 * u, c[1], c[2], c[3], 1, 0)
	dr(x + 7 * u, y + 1.6 * u, 1 * u, 1.4 * u, c[1], c[2], c[3], 1, 0)
	dr(x + 1.2 * u, y + 4.4 * u, 1.2 * u, 1 * u, c[1], c[2], c[3], 1, 0)
	dr(x + 4.6 * u, y + 4.4 * u, 1.2 * u, 1 * u, c[1], c[2], c[3], 1, 0)
	-- (0.45) something of each bot's own: a hat, a crown of leaves, spikes, wings, horns, a hood
	local s = CC.skin
	if s == 2 then
		dr(x + 0.4 * u, y - 0.8 * u, 6.2 * u, 0.8 * u, 0.36, 0.24, 0.67, 1, 0)
		dr(x + 1.8 * u, y - 2.4 * u, 2.6 * u, 1.6 * u, 0.36, 0.24, 0.67, 1, 0)
	elseif s == 3 then
		dr(x + 0.6 * u, y - 1.2 * u, 2.4 * u, 1.2 * u, 0.3, 0.85, 0.35, 1, 0.3 * u)
	elseif s == 4 then
		for i = 0, 2 do
			dr(x + (0.8 + i * 2.3) * u, y - 1.1 * u, 0.9 * u, 1.1 * u, 0.4, 0.05, 0.08, 1, 0)
		end
	elseif s == 5 then
		local flap = math.sin(CC.vt * 14) * 0.6 * u
		dr(x - 3.4 * u, y + 0.8 * u + flap, 2.4 * u, 0.7 * u, 1, 0.96, 0.67, 1, 0)
		dr(x + 8 * u, y + 0.8 * u + flap, 2.4 * u, 0.7 * u, 1, 0.96, 0.67, 1, 0)
	elseif s == 6 then
		dr(x + 0.3 * u, y - 1.3 * u, 0.7 * u, 1.3 * u, 0.59, 0.89, 1, 1, 0)
		dr(x + 6 * u, y - 1.3 * u, 0.7 * u, 1.3 * u, 0.59, 0.89, 1, 1, 0)
	elseif s == 7 then
		dr(x - 0.4 * u, y - 0.7 * u, 7.8 * u, 0.9 * u, 0.2, 0.14, 0.36, 1, 0)
	end
	-- eyes that follow the pan, and blink (the shadow's are lit)
	local look = math.sin(CC.vt * 0.45) * 0.4 * u
	local eh = if CC.vt % 3.4 > 3.25 then 0.25 * u else 1.5 * u
	local er, eg, eb = 0.03, 0.03, 0.03
	if s == 7 then
		er, eg, eb = 0.81, 0.59, 1
	end
	dr(x + 1.5 * u + look, y + 1.3 * u + (1.5 * u - eh), 1 * u, eh, er, eg, eb, 1, 0)
	dr(x + 4.5 * u + look, y + 1.3 * u + (1.5 * u - eh), 1 * u, eh, er, eg, eb, 1, 0)
end

-- Tagging without the phone. F5: an aiming mark with what it is on; F5 again: tag it.
-- F6: the view from the nearest tagged camera, at once, to see what the tag gave.
local AIM = { on = false, t = 0.0, txt = "", msg = "", mt = 0.0 }

local function preview_start(): string
	local ped, px, py, pz = player()
	if ped == nil or px == nil or py == nil or pz == nil then
		return T("cctv_no_player")
	end
	local best, bd = nil :: any, 150.0 ^ 2
	for _, g in ipairs(CC.tags) do
		local d2 = (g[1] - px) ^ 2 + (g[2] - py) ^ 2
		if d2 < bd then
			best, bd = g, d2
		end
	end
	if best == nil then
		return T("cctv_no_tagged_150")
	end
	CC.cams = {}
	for _, g in ipairs(CC.tags) do
		if (g[1] - best[1]) ^ 2 + (g[2] - best[2]) ^ 2 < 70 * 70 and #CC.cams < 12 then
			add_cam(T("cctv_tagged_cam"), g[1], g[2], g[3], g[1] + g[4] * 6, g[2] + g[5] * 6, g[3] - 2.4, 0.55)
			CC.cams[#CC.cams].tag = g
			if g == best then
				CC.ci = #CC.cams
			end
		end
	end
	CC.place = { name = T("cctv_tagged_title") }
	apply_aims()
	CC.ci = math.clamp(CC.ci, 1, math.max(1, #CC.cams))
	if not view_start() then
		return T("cctv_no_pic_short")
	end
	CC.preview, CC.stage = true, "off"
	return T("cctv_tagged_here", #CC.cams)
end

local function keys_tick(dt: number)
	AIM.mt = math.max(0, AIM.mt - dt)
	CC.ft = math.max(0, CC.ft - dt)
	if not TEST then
		return
	end
	local f5, f6 = vise.input.just_pressed("F5"), vise.input.just_pressed("F6")
	if CC.live and CC.preview then
		CC.idle = 0
		local n = #CC.cams
		local step = 0
		if vise.input.just_pressed("RIGHT") or vise.input.pad_just_pressed("DPAD_RIGHT") then
			step = 1
		elseif vise.input.just_pressed("LEFT") or vise.input.pad_just_pressed("DPAD_LEFT") then
			step = -1
		end
		if vise.input.just_pressed("DOWN") or vise.input.pad_just_pressed("DPAD_DOWN") then
			save_aim()
		end
		if f6 or vise.input.pad_just_pressed("B") then
			view_stop("preview left")
			return
		elseif f5 then
			-- forget the camera on screen
			local g = CC.cams[CC.ci] and CC.cams[CC.ci].tag
			for i = #CC.tags, 1, -1 do
				if CC.tags[i] == g then
					table.remove(CC.tags, i)
				end
			end
			pcall(vise.storage.set, "cctv_tags", CC.tags)
			say(string.format("a tagged camera forgotten; %d kept", #CC.tags))
			view_stop("camera forgotten")
			AIM.msg, AIM.mt = T("cctv_cam_forgot", #CC.tags), 4
			return
		elseif step ~= 0 and n > 1 then
			CC.ci = (CC.ci - 1 + step) % n + 1
			CC.cut, CC.nudge, CC.tilt, CC.vt = 0.35, 0.0, 0.0, 0.0
		end
		view_tick(dt)
		return
	end
	if CC.live then
		return
	end
	if f6 then
		AIM.on = false
		AIM.msg, AIM.mt = preview_start(), 4
	elseif f5 then
		if AIM.on then
			AIM.msg, AIM.mt = tostring(tag_at(false)), 4
		end
		AIM.on, AIM.t = true, 0.0
	end
	if AIM.on then
		AIM.t += dt
		AIM.txt = tostring(tag_at(true))
		if AIM.t > 25 then
			AIM.on = false
		end
	end
end

local function aim_hud()
	if not AIM.on and AIM.mt <= 0 then
		return
	end
	local vw, vh = vise.ui.viewport_size()
	local dr, dtx = vise.ui.draw_rect, vise.ui.draw_text
	local cx, cy = vw / 2, vh / 2
	if AIM.on then
		local a, l = vh * 0.012, vh * 0.022
		dr(cx - a - l, cy - 1, l, 3, GR, GG, GB, 0.95, 0)
		dr(cx + a, cy - 1, l, 3, GR, GG, GB, 0.95, 0)
		dr(cx - 1, cy - a - l, 3, l, GR, GG, GB, 0.95, 0)
		dr(cx - 1, cy + a, 3, l, GR, GG, GB, 0.95, 0)
		dr(cx - 2, cy - 2, 4, 4, 1, 0.3, 0.2, 1, 2)
		local line = T("cctv_tag_hdr", AIM.txt)
		local w, h = vise.ui.measure_text(line)
		if w <= 0 then
			w, h = #line * 9, 16
		end
		dr(cx - w / 2 - 12, cy + vh * 0.06 - 6, w + 24, h + 12, 0, 0.04, 0.01, 0.75, 6)
		dtx(cx - w / 2, cy + vh * 0.06, line, GR, GG, GB, 1)
		local x = cx - vw * 0.11
		x = badge(x, cy + vh * 0.11, "F5", T("cctv_b_tag"), vh * 0.03)
		badge(x, cy + vh * 0.11, "F6", T("cctv_b_view_tag"), vh * 0.03)
	end
	if AIM.mt > 0 then
		local w, h = vise.ui.measure_text(AIM.msg)
		if w <= 0 then
			w, h = #AIM.msg * 9, 16
		end
		dr(cx - w / 2 - 12, vh * 0.2 - 6, w + 24, h + 12, 0, 0.04, 0.01, 0.8, 6)
		dtx(cx - w / 2, vh * 0.2, AIM.msg, GR, GG, GB, 1)
	end
end

local function cctv_hud()
	if CC.link and not CC.live then
		-- the cover over a link being made: a dark screen with static
		local vw, vh = vise.ui.viewport_size()
		vise.ui.draw_rect(0, 0, vw, vh, 0.01, 0.02, 0.02, 1, 0)
		for _ = 1, 26 do
			vise.ui.draw_rect(0, math.random() * vh, vw, 1 + math.random() * 5, 0.7, 1, 0.8, 0.1, 0)
		end
		local msg = T("cctv_acquiring_big")
		local w, th = vise.ui.measure_text(msg)
		vise.ui.draw_text(vw / 2 - w / 2, vh * 0.48, msg, GR, GG, GB, 1)
		-- the bot beside the words, and the meter under them: it fills as the
		-- list is found, the room loads and the first camera settles
		local u = vh * 0.006
		pcall(hud_bot, vw / 2 - w / 2 - 9 * u, vh * 0.48 + (if th > 0 then th else 16) * 0.5 - 1.6 * u, u)
		local bw, gap = vh * 0.022, vh * 0.008
		local x0 = vw / 2 - (5 * bw + 4 * gap) / 2
		local lit = math.floor(CC.lp * 5 + 0.5)
		for k = 1, 5 do
			local h = vh * 0.012 * k
			local on = k <= lit or (k == lit + 1 and CC.clock % 0.6 < 0.3)
			vise.ui.draw_rect(x0 + (k - 1) * (bw + gap), vh * 0.62 - h, bw, h, GR, GG, GB, if on then 0.95 else 0.18, 0)
		end
		if CC.tsub ~= "" then
			local sw = vise.ui.measure_text(CC.tsub)
			vise.ui.draw_text(vw / 2 - (if sw > 0 then sw else #CC.tsub * 9) / 2, vh * 0.65, CC.tsub, GR, GG, GB, 0.8)
		end
		return
	end
	if not CC.live then
		return
	end
	local vw, vh = vise.ui.viewport_size()
	local dr, dtx = vise.ui.draw_rect, vise.ui.draw_text
	local bar = vh * 0.05
	dr(0, 0, vw, bar, 0, 0.04, 0.01, 0.72, 0)
	dr(0, bar, vw, 2, GR, GG, GB, 0.7, 0)
	dr(0, vh - bar, vw, bar, 0, 0.04, 0.01, 0.72, 0)
	dr(0, vh - bar - 2, vw, 2, GR, GG, GB, 0.7, 0)
	-- a faint green cast and scan lines
	dr(0, bar, vw, vh - bar * 2, 0.1, 1, 0.3, 0.035, 0)
	for i = 0, 5 do
		dr(0, ((CC.vt * 0.07 + i / 6) % 1) * vh, vw, 2, GR, GG, GB, 0.06, 0)
	end
	-- corner marks
	local m, k = vh * 0.09, vh * 0.035
	for _, q in ipairs({ { m, m, 1, 1 }, { vw - m, m, -1, 1 }, { m, vh - m, 1, -1 }, { vw - m, vh - m, -1, -1 } }) do
		dr(math.min(q[1], q[1] + k * q[3]), q[2] - 1, k, 3, GR, GG, GB, 0.8, 0)
		dr(q[1] - 1, math.min(q[2], q[2] + k * q[4]), 3, k, GR, GG, GB, 0.8, 0)
	end
	local _, th = vise.ui.measure_text("CAM")
	if th <= 0 then
		th = 16
	end
	local ty = (bar - th) / 2
	-- the bot, top left, with its line
	local u = bar * 0.11
	hud_bot(vw * 0.012 + u, ty + th * 0.5 - 1.6 * u, u)
	dtx(vw * 0.012 + 10.5 * u, ty, "larp-bot@dvr:~$ " .. CC.hud, GR, GG, GB, 1)
	dtx(vw * 0.012, bar + vh * 0.012, CC.sub, GR, GG, GB, 0.9)
	if math.floor(CC.vt * 2) % 2 == 0 then
		dr(vw * 0.94, ty + th * 0.5 - 6, 12, 12, 1, 0.16, 0.12, 1, 6)
	end
	dtx(vw * 0.952, ty, "REC", 1, 0.25, 0.2, 1)
	-- the keys
	local bh = bar * 0.62
	local x, y = vw * 0.012, vh - bar + (bar - bh) / 2
	x = badge(x, y, "<", "", bh) - bh * 0.9
	x = badge(x, y, ">", T("cctv_b_cam"), bh)
	if CC.preview then
		x = badge(x, y, "RS", T("cctv_b_look"), bh)
		x = badge(x, y, "v", T("cctv_b_save_aim"), bh)
		x = badge(x, y, "F5", T("cctv_b_forget"), bh)
		badge(x, y, "F6", T("cctv_b_leave"), bh)
	else
		x = badge(x, y, "R1", T("cctv_b_zoom"), bh)
		x = badge(x, y, "^", T("cctv_b_nv"), bh)
		x = badge(x, y, "RS", T("cctv_b_look"), bh)
		x = badge(x, y, "v", T("cctv_b_save_aim"), bh)
		badge(x, y, "B", T("cctv_b_disc"), bh)
	end
	if CC.ft > 0 then
		local w, h = vise.ui.measure_text(CC.flash)
		if w <= 0 then
			w, h = #CC.flash * 9, 16
		end
		dr(vw / 2 - w / 2 - 14, vh * 0.16 - 7, w + 28, h + 14, 0, 0.04, 0.01, 0.8, 6)
		dtx(vw / 2 - w / 2, vh * 0.16, CC.flash, GR, GG, GB, 1)
	end
	if CC.cut > 0 then
		-- a moment of static as the feed changes
		local f = CC.cut / 0.35
		dr(0, 0, vw, vh, 0.02, 0.03, 0.03, 0.75 * f, 0)
		for _ = 1, 22 do
			dr(0, math.random() * vh, vw, 1 + math.random() * 5, 0.7, 1, 0.8, 0.18 * f, 0)
		end
	end
end

-- ---------------------------------------------------------------- commands --

-- Every command this add-on gives Larp Bot. pick: what running it does (true:
-- open its screen; a string: a note). frame: one tick of its screen; it draws
-- with rect() and words() and returns done, note, cost.
type Command = { id: string, label: string, pick: (info: any) -> any, frame: ((dt: number, keys: any, info: any) -> (boolean, string?, number?))?, shown: (() -> boolean)? }

local t = 0.0

local COMMANDS: { Command } = {
	{ id = "cctv", label = "./cctv --connect", pick = cctv_pick, frame = cctv_frame },
	{
		id = "about",
		label = "./ram --addon",
		pick = function(_info: any): any
			t = 0.0
			return true
		end,
		-- The first screen: it shows the link works, and what Larp Bot tells this script.
		frame = function(dt: number, keys: any, info: any): (boolean, string?, number?)
			t += dt
			rect(0, 0, 1, 0.045, 1, 1)
			words("tty3: larp ram addon " .. VERSION, 0.03, 0.008, 0.026, 5)
			words("$ lsmod | grep larp", 0.05, 0.08, 0.03, 1)
			words(T("ram_linked"), 0.05, 0.13, 0.03, 3)
			local cap = if type(info.cap) == "number" and info.cap > 0 then info.cap else 100
			for i, key in ipairs({ "cpu", "ram" }) do
				local v = if type(info[key]) == "number" then info[key] else 0
				local y = 0.16 + i * 0.06
				words(string.format("%s %d", key, v), 0.05, y, 0.03, 2)
				rect(0.36, y + 0.006, 0.58, 0.02, 2, 0.25)
				rect(0.36, y + 0.006, 0.58 * math.clamp(v / cap, 0, 1), 0.02, if v < 50 then 4 else 1, 1)
			end
			words("$ ls bots/", 0.05, 0.36, 0.03, 1)
			words(string.format("%s %s %s %s +%d", T("bot_brute"), T("bot_flyer"), T("bot_yeti"), T("bot_shadow"), #BOTS - 4), 0.05, 0.41, 0.03, 3)
			words(T("ram_pick_cfg"), 0.05, 0.46, 0.03, 2)
			-- a small sign of life: a block walking along a line
			local p = (t * 0.25) % 1
			rect(0.05, 0.6, 0.9, 0.004, 2, 0.6)
			rect(0.05 + 0.86 * p, 0.56, 0.04, 0.04, 3, 1)
			if math.floor(t * 2) % 2 == 0 then
				words("_", 0.05, 0.66, 0.03, 1)
			end
			words(T("ram_back"), 0.05, 0.93, 0.026, 2)
			return keys.back == true or keys.left == true, T("ram_note_linked", VERSION), nil
		end,
	},
}

if TEST then
	table.insert(COMMANDS, 2, { id = "tag", label = "./cctv --tag", pick = tag_pick })
end

-- (0.51) Links to other people's mods (lib/larp_links.luau, optional): a command for each
-- of those mods that is running beside this one, on the menu only while it answers.
local LK: any = { c = { rect = rect, words = words, T = T, log = function(s: string)
	vise.log(TAG .. s)
end } }
do
	local okl, mod = pcall(require, "larp_links")
	if okl and type(mod) == "table" and type(mod.commands) == "function" then
		LK.mod = mod
		for _, cmd in ipairs(mod.commands(LK.c)) do
			table.insert(COMMANDS, cmd)
		end
		if type(mod.selftest) == "function" then
			local oks, bad, most = pcall(mod.selftest, T)
			vise.log(TAG .. "links: " .. (if not oks then "check FAULT " .. tostring(bad) elseif bad ~= nil then "screen FAULT " .. tostring(bad) else string.format("6 commands, screens drawn clean, %s pieces at most", tostring(most))))
		end
	end
end

-- (0.52) ./pilot --engage (lib/larp_pilot.luau): Larp Bot flies the plane or helicopter
-- the player is flying: hold course, fly to the map marker, circle. The library flies
-- from this script's tick, so it keeps flying with the phone away.
local PL: any = { c = { rect = rect, words = words, T = T, log = function(s: string)
	vise.log(TAG .. s)
end } }
PL.mods = {}
function PL.add(lib: string, okp: boolean, mod: any)
	if okp and type(mod) == "table" and type(mod.commands) == "function" then
		table.insert(PL.mods, mod)
		for _, cmd in ipairs(mod.commands(PL.c)) do
			table.insert(COMMANDS, cmd)
		end
	else
		vise.log(TAG .. lib .. ": library not loaded: " .. tostring(mod))
	end
end
PL.add("larp_pilot", pcall(require, "larp_pilot"))

local open: Command? = nil
local faulted: { [string]: boolean } = {}

-- (0.48) The season row of ./config (Larp Bot 1.5.4 asks for this over its
-- settings, with the row's value: 1 auto, 2 spring .. 5 winter). When the value
-- changes, a panel on the phone says so for three seconds: the season's name in
-- its colour, a bar, a few flecks coming down. The sky itself is the weather
-- script's (living_weather.luau), which blends it in meanwhile.
local SN = { v = 0, at = -9.0 }
local SN_NAMES = { "AUTO", "SPRING", "SUMMER", "AUTUMN", "WINTER" }
local SN_RGB = { rgb(120, 230, 255), rgb(120, 255, 150), rgb(255, 222, 60), rgb(255, 140, 50), rgb(200, 230, 255) }
local function season_ov(t: number, ar: number, sn: number): any
	local names = Lang.tbl("ram_season_names") or SN_NAMES
	if names[sn] == nil then
		return nil
	end
	if SN.v ~= sn then
		if SN.v ~= 0 then
			SN.at = t
		end
		SN.v = sn
	end
	local q = (t - SN.at) / 3.0
	if q < 0 or q >= 1 then
		return nil
	end
	ops = {}
	local a = math.min(1, q * 8, (1 - q) * 8)
	local c = SN_RGB[sn]
	local y0, wd = 0.6, ar - 0.06
	rect(0.03, y0, wd, 0.24, 8, 0.97 * a)
	rect(0.03, y0, wd, 0.004, c, a)
	rect(0.03, y0 + 0.236, wd, 0.004, c, a)
	words(T("ram_season_hdr"), 0.06, y0 + 0.03, 0.024, 2)
	words(names[sn], 0.06, y0 + 0.07, 0.05, c)
	rect(0.06, y0 + 0.17, wd - 0.06, 0.006, 2, 0.4 * a)
	rect(0.06, y0 + 0.17, (wd - 0.06) * q, 0.006, c, a)
	for i = 0, 5 do
		local f = (q * 1.6 + i * 0.37) % 1
		rect(0.06 + (wd - 0.08) * ((i * 0.618) % 1) + math.sin(t * 2 + i) * 0.01, y0 + 0.02 + f * 0.2, 0.008, 0.008, c, a * 0.7 * (1 - f))
	end
	return ops
end

-- The admin start-up: admin_galaxy. t the clock, ar the display's width in parts of
-- its height, a how far the bar is, b the bot's left edge, c the bar's top.
local AG = { g = 1, b = 1, last = 2.0 }
local AG_NAMES = { "spiral M-01", "triple spiral", "barred spiral", "ring galaxy", "black hole", "binary suns", "home system", "nebula", "pulsar", "star cluster" }
local AG_PAL = { -- core, near, far, cloud
	{ rgb(255, 250, 220), rgb(150, 200, 255), rgb(70, 110, 255), rgb(60, 40, 160) },
	{ rgb(255, 240, 255), rgb(255, 120, 220), rgb(90, 220, 255), rgb(120, 30, 120) },
	{ rgb(255, 240, 190), rgb(255, 200, 90), rgb(255, 130, 50), rgb(120, 60, 20) },
	{ rgb(240, 255, 250), rgb(90, 240, 210), rgb(60, 150, 255), rgb(20, 90, 100) },
	{ rgb(255, 230, 190), rgb(255, 180, 70), rgb(255, 90, 40), rgb(90, 30, 10) },
	{ rgb(255, 230, 150), rgb(255, 150, 90), rgb(140, 190, 255), rgb(60, 50, 120) },
	{ rgb(255, 225, 90), rgb(200, 200, 210), rgb(120, 130, 150), rgb(30, 40, 80) },
	{ rgb(255, 255, 255), rgb(255, 110, 170), rgb(110, 160, 255), rgb(150, 40, 110) },
	{ rgb(220, 255, 255), rgb(120, 255, 230), rgb(170, 120, 255), rgb(30, 60, 110) },
	{ rgb(255, 245, 220), rgb(255, 220, 160), rgb(160, 200, 255), rgb(70, 50, 30) },
}
local ADMIN_PLANETS = {
	-- colour, size, what sets it apart
	{ rgb(255, 120, 60), 0.012, "spot" },
	{ rgb(120, 200, 255), 0.016, "moon" },
	{ rgb(90, 255, 150), 0.014, "band" },
	{ rgb(255, 222, 90), 0.022, "ring" },
	{ rgb(200, 110, 255), 0.013, "cap" },
	{ rgb(255, 90, 130), 0.018, "band" },
	{ rgb(110, 140, 255), 0.02, "moons" },
	{ rgb(240, 244, 250), 0.011, "shade" },
	{ rgb(70, 220, 210), 0.024, "ring2" },
	{ rgb(255, 170, 60), 0.015, "code" },
}
local function ag_dot(x: number, y: number, d: number, colour: number, alpha: number)
	rect(x - d / 2, y - d / 2, d, d, colour, alpha)
end
-- where the system sits: its middle, its reach, the top and bottom of its room
local function ag_frame(ar: number, c: number): (number, number, number, number, number)
	local top, bot = 0.17, c - 0.115
	return ar * 0.5, (top + bot) / 2, math.min(ar * 0.5 - 0.02, (bot - top) * 0.44), top, bot
end

local function admin_sky(t: number, ar: number, a: number, _b: number, c: number)
	if a < AG.last - 0.2 then
		-- a new start-up: another system and another bar than last time
		AG.g = (AG.g + math.random(1, 9) - 1) % 10 + 1
		AG.b = (AG.b + math.random(1, 9) - 1) % 10 + 1
	end
	AG.last = a
	local g = AG.g
	local P = AG_PAL[g]
	local cx, cy, R, top, bot = ag_frame(ar, c)
	local rot = t * 0.25
	-- clouds of gas behind everything
	for i = 0, 3 do
		local nw = R * (0.8 + 0.3 * ((i + g) % 3))
		rect(cx + math.cos(i * 1.9 + g) * R * 0.7 - nw / 2, cy + math.sin(i * 2.3 + g * 0.7) * (bot - top) * 0.34 - nw * 0.3, nw, nw * 0.6, P[4],
			0.2 + 0.06 * math.sin(t * 0.7 + i))
	end
	-- the field: twenty stars that twinkle, two of them a 0 and a 1
	for i = 0, 19 do
		local sx = ar * (0.03 + ((i * 0.618 + g * 0.17) % 1) * 0.94)
		local sy = top - 0.02 + ((i * 0.381 + g * 0.29) % 1) * (bot - top + 0.04)
		local tw = 0.3 + 0.7 * math.abs(math.sin(t * (0.9 + (i % 5) * 0.3) + i))
		if i == 4 or i == 13 then
			words(if i == 4 then "0" else "1", sx, sy, 0.018, 2)
		else
			local d = if i % 4 == 0 then 0.006 else 0.0035
			rect(sx, sy, d, d, if i % 3 == 0 then P[2] else WHITE, tw)
		end
	end
	-- a shooting star now and then
	local sh = (t * 0.3 + g * 0.1) % 1
	if sh < 0.22 then
		local q = sh / 0.22
		for k = 0, 3 do
			ag_dot(ar * (0.95 - q * 0.8) + k * 0.012, top + q * (bot - top) * 0.5 - k * 0.008, 0.006 - k * 0.001, WHITE, (1 - q) * (1 - k * 0.22))
		end
	end
	if g <= 3 then
		-- a spiral: arms of stars winding out of the core, turning slowly
		local arms = if g == 2 then 3 else 2
		local n = if arms == 2 then 34 else 24
		local turns = if g == 3 then 0.6 else 0.85
		for j = 0, arms - 1 do
			for k = 0, n - 1 do
				local f = k / (n - 1)
				local r = R * (if g == 3 then 0.3 + 0.7 * f else 0.1 + 0.9 * f) + ((k * 7 + j * 3) % 5 - 2) * 0.004 * f
				local ang = j * 6.2832 / arms + f * turns * 6.2832 + rot
				ag_dot(cx + math.cos(ang) * r, cy + math.sin(ang) * r * 1.15, 0.009 - 0.005 * f, if f < 0.45 then P[2] else P[3], 1 - 0.55 * f)
			end
		end
		if g == 3 then
			for k = -6, 6 do
				ag_dot(cx + math.cos(rot) * R * 0.05 * k, cy + math.sin(rot) * R * 0.0575 * k, 0.009, P[2], 0.9)
			end
		end
		rect(cx - 0.03, cy - 0.03, 0.06, 0.06, P[1], 0.28 + 0.1 * math.sin(t * 3))
		rect(cx - 0.015, cy - 0.015, 0.03, 0.03, P[1], 1)
	elseif g == 4 then
		-- a ring of young stars round an old core
		for k = 0, 47 do
			local ang = k * 0.1309 + rot
			local r = R * (0.74 + 0.05 * math.sin(k * 1.7))
			ag_dot(cx + math.cos(ang) * r, cy + math.sin(ang) * r * 1.1, 0.006 + 0.0015 * ((k * 5) % 3), if k % 3 == 0 then P[3] else P[2],
				0.6 + 0.4 * math.abs(math.sin(t + k)))
		end
		for k = 0, 11 do
			local ang = k * 0.5236 - rot * 2
			ag_dot(cx + math.cos(ang) * R * 0.3, cy + math.sin(ang) * R * 0.33, 0.005, P[3], 0.6)
		end
		rect(cx - 0.026, cy - 0.026, 0.052, 0.052, P[1], 0.3)
		rect(cx - 0.013, cy - 0.013, 0.026, 0.026, P[1], 1)
	elseif g == 5 then
		-- a black hole: three rings of fire on edge, the far half dimmer, light bent round the dark
		for ring = 0, 2 do
			local r = R * (0.45 + ring * 0.24)
			for k = 0, 19 do
				local ang = k * 0.31416 + t * (1.4 - ring * 0.4)
				local yy = math.sin(ang) * r * 0.3
				ag_dot(cx + math.cos(ang) * r, cy + yy, 0.008 - ring * 0.0015, if ring == 0 then P[1] elseif ring == 1 then P[2] else P[3], if yy < 0 then 0.5 else 1)
			end
		end
		for k = 0, 15 do
			ag_dot(cx + math.cos(k * 0.3927) * R * 0.28, cy + math.sin(k * 0.3927) * R * 0.28, 0.005, P[2], 0.5 + 0.4 * math.sin(t * 3 + k))
		end
		rect(cx - R * 0.2, cy - R * 0.2, R * 0.4, R * 0.4, 8, 1)
	elseif g == 6 then
		-- two suns going round each other, gas passing between them, a far ring of dust
		local ca, sa = math.cos(t * 0.8), math.sin(t * 0.8)
		for sgn = -1, 1, 2 do
			local sx, sy = cx + ca * R * 0.32 * sgn, cy + sa * R * 0.32 * sgn
			local col = if sgn < 0 then P[2] else P[3]
			rect(sx - 0.03, sy - 0.03, 0.06, 0.06, col, 0.25)
			rect(sx - 0.018, sy - 0.018, 0.036, 0.036, col, 1)
			rect(sx - 0.009, sy - 0.009, 0.018, 0.018, WHITE, 1)
			for k = 0, 7 do
				local ang = k * 0.7854 + t * 2 * sgn
				ag_dot(sx + math.cos(ang) * 0.042, sy + math.sin(ang) * 0.042, 0.004, col, 0.7)
			end
		end
		for k = 0, 9 do
			local f = k / 9 * 2 - 1
			local bend = math.sin(f * 3.1416) * 0.02
			ag_dot(cx + ca * R * 0.3 * f - sa * bend, cy + sa * R * 0.3 * f + ca * bend, 0.004, WHITE, 0.5)
		end
		for k = 0, 31 do
			local ang = k * 0.19635 - rot
			ag_dot(cx + math.cos(ang) * R * 0.97, cy + math.sin(ang) * R * 1.12, 0.004, P[3], 0.45)
		end
	elseif g == 7 then
		-- a home system: a sun and the paths of its planets, dotted
		for o = 1, 5 do
			local r = R * (0.2 + 0.8 * (o * 2) / 10)
			for k = 0, 15 do
				local ang = k * 0.3927 + rot * 0.3 * o
				ag_dot(cx + math.cos(ang) * r, cy + math.sin(ang) * r * 1.15, 0.003, P[3], 0.55)
			end
		end
		rect(cx - 0.034, cy - 0.034, 0.068, 0.068, P[1], 0.22 + 0.1 * math.sin(t * 2))
		rect(cx - 0.02, cy - 0.02, 0.04, 0.04, P[1], 1)
		rect(cx - 0.008, cy - 0.012, 0.016, 0.024, WHITE, 0.8)
	elseif g == 8 then
		-- a nebula: banks of lit gas, new stars sparking inside them
		for k = 0, 9 do
			local nw = R * (0.5 + 0.12 * (k % 4))
			rect(cx + math.cos(k * 2.1) * R * 0.45 - nw / 2, cy + math.sin(k * 1.3) * R * 0.75 - nw * 0.4, nw, nw * 0.8,
				if k % 3 == 0 then P[2] elseif k % 3 == 1 then P[3] else P[4], 0.16 + 0.07 * math.sin(t * 0.9 + k))
		end
		for k = 0, 35 do
			local ang, r = k * 2.4, R * 0.85 * math.sqrt((k * 0.618) % 1)
			ag_dot(cx + math.cos(ang) * r * 0.8, cy + math.sin(ang) * r * 1.2, 0.004 + 0.003 * (k % 3), if k % 5 == 0 then P[1] else WHITE,
				0.25 + 0.75 * math.abs(math.sin(t * (1 + k % 4) + k)))
		end
	elseif g == 9 then
		-- a pulsar: two beams sweeping round, rings going out from it
		for sgn = -1, 1, 2 do
			for k = 1, 14 do
				local r = R * k / 14
				ag_dot(cx + math.cos(t * 2.2) * r * sgn, cy + math.sin(t * 2.2) * r * sgn * 1.15, 0.009 - 0.0004 * k, P[2], 1 - k / 18)
			end
		end
		for ring = 0, 2 do
			local q = (t * 0.4 + ring / 3) % 1
			for k = 0, 15 do
				ag_dot(cx + math.cos(k * 0.3927) * R * q, cy + math.sin(k * 0.3927) * R * q * 1.15, 0.004, P[3], 0.8 * (1 - q))
			end
		end
		rect(cx - 0.014, cy - 0.014, 0.028, 0.028, P[1], 0.5 + 0.5 * math.abs(math.sin(t * 9)))
		rect(cx - 0.007, cy - 0.007, 0.014, 0.014, WHITE, 1)
	else
		-- a cluster: sixty old stars thick in the middle, three comets crossing
		for k = 0, 59 do
			local ang = k * 2.4 + rot * 0.4
			local f = (k * 0.618) % 1
			local r = R * 0.9 * f ^ 1.6
			ag_dot(cx + math.cos(ang) * r, cy + math.sin(ang) * r * 1.15, 0.007 - 0.004 * f, if k % 4 == 0 then P[3] else P[2],
				0.45 + 0.55 * math.abs(math.sin(t * 1.3 + k)))
		end
		for k = 0, 2 do
			local q = (t * 0.16 + k / 3) % 1
			local hx, hy = ar * (1.05 - q * 1.1), top + (bot - top) * (0.15 + 0.3 * k) + q * 0.06
			for m = 0, 4 do
				ag_dot(hx + m * 0.014, hy - m * 0.004, 0.008 - m * 0.0013, if m == 0 then WHITE else P[3], 1 - m * 0.2)
			end
		end
	end
end

local function admin_fore(t: number, ar: number, a: number, b: number, c: number)
	local g, v = AG.g, AG.b
	local cx, cy, R, top = ag_frame(ar, c)
	local dark = rgb(6, 10, 22)
	local cyan = rgb(120, 230, 255)
	local grey = rgb(150, 160, 175)
	local pulse = 0.5 + 0.5 * math.sin(t * 3)
	-- ten planets, each on its own path round the middle, the near ones quicker
	for i, pl in ipairs(ADMIN_PLANETS) do
		local r = R * (0.2 + 0.8 * i / 10)
		local ang = t * (1.5 / (0.6 + i * 0.35)) + i * 2.4
		local s = pl[2]
		local px, py = cx + math.cos(ang) * r - s / 2, cy + math.sin(ang) * r * 1.15 - s / 2
		local kind = pl[3]
		if kind == "ring" or kind == "ring2" then
			rect(px - s * 0.45, py + s * 0.42, s * 1.9, s * 0.16, if kind == "ring" then WHITE else cyan, 0.85)
		end
		rect(px, py, s, s, pl[1], 1)
		if kind == "spot" then
			rect(px + s * 0.5, py + s * 0.25, s * 0.35, s * 0.35, dark, 0.7)
		elseif kind == "moon" then
			rect(px + s * 1.3 + math.sin(t * 4) * s * 0.3, py - s * 0.3, s * 0.3, s * 0.3, WHITE, 0.9)
		elseif kind == "band" then
			rect(px, py + s * 0.4, s, s * 0.22, dark, 0.45)
		elseif kind == "cap" then
			rect(px + s * 0.2, py, s * 0.6, s * 0.25, WHITE, 0.9)
		elseif kind == "moons" then
			rect(px - s * 0.5, py + s * 0.1, s * 0.22, s * 0.22, WHITE, 0.9)
			rect(px + s * 1.25, py + s * 0.7, s * 0.22, s * 0.22, cyan, 0.9)
		elseif kind == "shade" then
			rect(px + s * 0.55, py, s * 0.45, s, dark, 0.6)
		elseif kind == "code" then
			words("#", px + s * 0.2, py - s * 0.1, s * 1.1, 5)
		end
	end
	words(AG_NAMES[g], ar * 0.05, top - 0.035, 0.02, 6)
	-- the loading bar, one of ten
	local x0, len = barx(ar, 0), 0.9 * ar
	local hx = x0 + len * a
	if v == 1 then
		for k = 0, 11 do
			local on = (k + 0.5) / 12 <= a
			rect(x0 + len * k / 12, c, len / 12 - 0.004, 0.012, if on then cyan else WHITE, if on then 1 else 0.12)
		end
	elseif v == 2 then
		rect(x0, c + 0.004, len, 0.004, WHITE, 0.15)
		rect(x0, c + 0.002, len * a, 0.008, cyan, 1)
		rect(hx - 0.02, c - 0.008, 0.04, 0.028, cyan, 0.25)
		rect(hx - 0.01, c - 0.003, 0.02, 0.018, WHITE, 0.6 + 0.4 * pulse)
	elseif v == 3 then
		for k = 0, 15 do
			local on = k / 15 <= a
			ag_dot(x0 + len * k / 15, c + 0.006 + math.sin(t * 3 + k * 0.6) * 0.004, if on then 0.011 else 0.006, if on then YELLOW else WHITE, if on then 1 else 0.25)
		end
	elseif v == 4 then
		local red = rgb(255, 60, 60)
		local fl = 0.6 + 0.4 * math.abs(math.sin(t * 23))
		rect(x0, c + 0.005, len, 0.003, WHITE, 0.25)
		rect(x0, c + 0.004, len * a, 0.005, rgb(255, 150, 50), 0.9)
		rect(hx - 0.004 - 0.022 * fl, c + 0.001, 0.022 * fl, 0.01, YELLOW, 0.9)
		rect(hx - 0.004, c - 0.004, 0.026, 0.02, WHITE, 1)
		rect(hx + 0.022, c + 0.001, 0.01, 0.01, red, 1)
		rect(hx - 0.01, c - 0.008, 0.008, 0.008, red, 1)
		rect(hx - 0.01, c + 0.012, 0.008, 0.008, red, 1)
	elseif v == 5 then
		rect(x0, c, len, 0.012, WHITE, 0.1)
		rect(x0, c, len * a, 0.012, rgb(90, 60, 255), 0.9)
		for k = 0, 5 do
			local q = (t * 1.5 + k / 6) % 1
			rect(x0 + len * a * q, c + 0.002 + (k % 3) * 0.003, len * a * 0.12, 0.002, WHITE, 0.9 * (1 - q))
		end
	elseif v == 6 then
		for k = 0, 8 do
			local on = k / 8 <= a
			if k > 0 and on then
				rect(x0 + len * (k - 1) / 8, c + 0.005, len / 8, 0.002, cyan, 0.6)
			end
			ag_dot(x0 + len * k / 8, c + 0.006 + (if k % 2 == 0 then -0.006 else 0.006), if on then 0.012 else 0.006, if on then WHITE else cyan, if on then 1 else 0.3)
		end
	elseif v == 7 then
		for k = 0, 19 do
			local on = k / 19 <= a
			ag_dot(x0 + len * k / 19, c + 0.006 + math.sin(k * 0.7 + t * 4) * 0.008, 0.007, if on then rgb(90, 255, 150) else WHITE, if on then 1 else 0.2)
		end
	elseif v == 8 then
		for k = 0, 15 do
			local on = k / 15 <= a
			words(if (k * 7 + (if on then 0 else math.floor(t * 4))) % 3 == 0 then "1" else "0", x0 + len * k / 16, c - 0.006, 0.022, if on then 1 else 2)
		end
	elseif v == 9 then
		for k = 1, 10 do
			local on = (k - 0.5) / 10 <= a
			rect(x0 + len * (k - 0.5) / 10 - 0.007, c, 0.014, 0.014, if on then ADMIN_PLANETS[k][1] else WHITE, if on then 1 else 0.15)
		end
	else
		local tl = math.min(len * a, 0.16)
		rect(x0, c + 0.005, len, 0.002, WHITE, 0.2)
		for k = 1, 8 do
			rect(hx - tl * k / 8, c + 0.006 - 0.006 * (1 - k / 8), tl / 8, 0.012 * (1 - k / 8) + 0.002, cyan, 1 - k / 9)
		end
		rect(hx - 0.008, c - 0.002, 0.016, 0.016, WHITE, 1)
	end
	-- it floats: a thruster under each end, dust going by under it
	for k = 0, 1 do
		local fx = x0 + (len - U * 1.6) * k
		local fl = 0.6 + 0.4 * math.abs(math.sin(t * 19 + k * 2))
		rect(fx, c + 0.022, U * 1.6, U * 0.8, grey, 1)
		rect(fx + U * 0.3, c + 0.022 + U * 0.8, U * 1.0, U * 2.2 * fl, rgb(255, 150, 50), 0.9)
		rect(fx + U * 0.55, c + 0.022 + U * 0.8, U * 0.5, U * 1.2 * fl, YELLOW, 1)
	end
	for i = 0, 2 do
		local q = (t * 0.22 + i / 3) % 1
		rect(ar * (1 - q), c + 0.055 + i * 0.012, U * (0.5 + i * 0.3), U * 0.25, WHITE, 0.5 * math.sin(q * math.pi))
	end
	-- the bot's helmet (the bot itself is Larp Bot's own, drawn after this): a bubble of glass,
	-- a collar, a light on top, an air pack on its back with a line to the bar, two gloves on the bar
	local ht, left = c - U * 10.4, b - U * 1.5
	rect(left + U * 0.4, ht + U * 0.4, U * 9.2, U * 8.9, cyan, 0.1)
	rect(left + U * 0.8, ht, U * 8.4, U * 0.5, WHITE, 0.95)
	rect(left, ht + U * 0.8, U * 0.5, U * 8.1, WHITE, 0.95)
	rect(left + U * 9.5, ht + U * 0.8, U * 0.5, U * 8.1, WHITE, 0.95)
	rect(left + U * 0.3, ht + U * 0.3, U * 0.6, U * 0.6, WHITE, 0.95)
	rect(left + U * 9.1, ht + U * 0.3, U * 0.6, U * 0.6, WHITE, 0.95)
	rect(left - U * 0.3, c - U * 1.5, U * 10.6, U * 0.7, grey, 1)
	rect(left + U * 7.6, ht + U * 1.2, U * 0.9, U * 2.2, WHITE, 0.55)
	rect(left + U * 4.8, ht - U * 1.5, U * 0.4, U * 1.5, grey, 1)
	rect(left + U * 4.5, ht - U * 2.2, U * 1.0, U * 0.8, if math.floor(t * 3) % 2 == 0 then rgb(255, 60, 60) else rgb(90, 20, 20), 1)
	rect(left - U * 1.7, c - U * 6.4, U * 1.5, U * 4.0, grey, 1)
	rect(left - U * 1.2, c - U * 2.4, U * 0.3, U * 2.4, cyan, 0.8)
	rect(b + U * 0.2, c - U * 0.7, U * 1.3, U * 1.1, WHITE, 1)
	rect(b + U * 5.5, c - U * 0.7, U * 1.3, U * 1.1, WHITE, 1)
end

local function admin_galaxy(layer: any, t: number, ar: number, a: number, b: number, c: number)
	if layer == "boot" then
		admin_sky(t, ar, a, b, c)
	else
		admin_fore(t, ar, a, b, c)
	end
end

do -- every system and every bar drawn off screen once at load: a fault, or the most pieces, goes to the log
	local most, bad = 0, nil :: string?
	for i = 1, 10 do
		for _, layer in ipairs({ "boot", "boot2" }) do
			for _, at in ipairs({ 0.05, 0.5, 0.95 }) do
				AG.g, AG.b, AG.last = i, i, 0.0
				ops = {}
				local okg, errg = pcall(admin_galaxy, layer, 2.0 + i, 0.46, at, 0.2, 0.86)
				if not okg and bad == nil then
					bad = string.format("%d %s: %s", i, layer, tostring(errg))
				end
				most = math.max(most, #ops // 7)
			end
		end
	end
	ops = {}
	AG.last = 2.0
	vise.log(TAG .. "admin galaxy check: " .. (if bad ~= nil then "FAULT " .. bad else string.format("10 systems, 10 bars, %d pieces at most in an answer", most)))
end

-- One of the bots' calls. A fault is logged once and answered with nothing,
-- which Larp Bot takes as "no change".
local function bot_call(what: string, a: any, b: any, c: any, d: any, e: any, f: any, g: any): any
	if what == "ov" and (b == "boot" or b == "boot2") then
		local pk: any = PK
		if pk.adm == 2 then
			ops = {}
			admin_galaxy(b, num(c, 0), num(d, 0.5), num(e, 0), num(f, 0), num(g, 0))
			return ops
		elseif b == "boot2" then
			return nil
		end
	end
	if what == "ov" and b == "sn" then
		return season_ov(num(c, 0), num(d, 0.5), num(e, 0))
	end
	local bot = BOTS[a]
	if bot == nil then
		if what == "bot" and type(a) == "number" and a <= 0 and a >= -2 then
			-- classic, wizard, tree: Larp Bot draws them; only what a grown one wears comes from here
			local front = {}
			grown(a + 3, num(b, 0), num(e, 1), f == true, front, front)
			return if #front > 0 then { f = front } else nil
		end
		return nil
	end
	if what == "perk" then
		local info = if type(b) == "table" then b else {}
		local cpu, now = num(info.cpu, 0), num(c, 0)
		if PK.n ~= a then
			PK.n, PK.cpu, PK.t = a, cpu, now -- another bot than last time: it starts from here
		end
		return bot.perk(cpu, num(info.ram, 0), num(info.cap, 100), now)
	elseif what == "bot" then
		local back, front = {}, {}
		local oy, nf, eyes = bot.bot(num(b, 0), c ~= false, d == true, num(e, 1), f == true, back, front)
		grown(a + 3, num(b, 0), num(e, 1), f == true, back, front)
		-- its own colour whatever Larp Bot's mood colour is (grey when worn down, red to
		-- blue through a reformat): only a little dimmer when it is worn down
		local own: any = nil
		if f ~= true then
			local k = if g == true then 0.75 else 1
			own = { tone(bot.body[1]) * k, tone(bot.body[2]) * k, tone(bot.body[3]) * k, 1 }
		end
		return { oy = oy, nf = nf, e = eyes, c = own, b = back, f = front }
	elseif what == "boot" then
		local secs, line = bot.boot(num(b, 4), c == true)
		return { secs, line }
	elseif what == "fmt" then
		local cut, line = bot.fmt(num(b, 0), num(c, 0), num(d, 300))
		return { cut, line }
	end
	ops = {}
	bot.ov(tostring(b), num(c, 0), num(d, 0.5), num(e, 0), num(f, 0), num(g, 0))
	return ops
end

local function serve(what: any, a: any, b: any, c: any, d: any, e: any, f: any, g: any): any
	if what == "lang" and type(a) == "string" then
		Lang.set(a)
		return true
	end
	if what == "perk" and type(b) == "table" then
		PK.cap = num(b.cap, 100) -- how far the bot has grown
		PK.sn = num(b.sn, 0) -- (0.47) ./config's season: 1 auto, 2 spring .. 5 winter
		local pk: any = PK
		pk.adm = b.adm -- the admin row of ./config
		if type(b.lang) == "string" and b.lang ~= Lang.code() then
			Lang.set(b.lang)
		end
	elseif what == "pick" and type(b) == "table" then
		if type(b.lang) == "string" and b.lang ~= Lang.code() then
			Lang.set(b.lang)
		end
	elseif what == "frame" and type(c) == "table" then
		PK.cap = num(c.cap, PK.cap)
		if type(c.lang) == "string" and c.lang ~= Lang.code() then
			Lang.set(c.lang)
		end
	elseif what == "ov" and b == "sn" then
		PK.sn = num(e, PK.sn) -- the row as it is this frame: on to the weather script at the next tick
	end
	if what == "rows" then
		local rows = {}
		for _, cmd in ipairs(COMMANDS) do
			local ok_s, on = true, true
			if cmd.shown ~= nil then
				ok_s, on = pcall(cmd.shown)
			end
			if ok_s and on == true then
				table.insert(rows, { cmd.id, cmd.label })
			end
		end
		return rows
	elseif what == "skins" then
		local list = {}
		for _, bot in ipairs(BOTS) do
			table.insert(list, { T("bot_" .. bot.name), tone(bot.body[1]), tone(bot.body[2]), tone(bot.body[3]), "tracker_hack/icon_" .. bot.name .. ".png", "icon_" .. bot.name })
		end
		return list
	elseif what == "bot" or what == "boot" or what == "fmt" or what == "ov" or what == "perk" then
		local ok, res = pcall(bot_call, what, a, b, c, d, e, f, g)
		if ok then
			return res
		end
		local key = what .. tostring(a) .. (if what == "ov" then tostring(b) else "")
		if not faulted[key] then
			faulted[key] = true
			vise.log(TAG .. "bot call '" .. key .. "' faulted: " .. tostring(res))
		end
		return nil
	elseif what == "pick" then
		for _, cmd in ipairs(COMMANDS) do
			if cmd.id == a then
				local res = cmd.pick(if type(b) == "table" then b else {})
				open = if res == true and cmd.frame ~= nil then cmd else nil
				return if res == true and open == nil then T("ram_nothing") else res
			end
		end
		return T("ram_no_cmd")
	elseif what == "frame" then
		local cmd = open
		if cmd == nil or cmd.frame == nil then
			return { done = true }
		end
		ops = {}
		local ok, done, note, cost = pcall(cmd.frame, if type(a) == "number" then a else 0, if type(b) == "table" then b else {}, if type(c) == "table" then c else {})
		if not ok then
			vise.log(TAG .. "'" .. cmd.id .. "' faulted: " .. tostring(done))
			open = nil
			return { done = true, note = T("ram_fault") }
		end
		if done == true then
			open = nil
		end
		if #ops > 1008 then
			-- 146 pieces fit in an answer: what is over is left off (the last drawn)
			if not faulted.many then
				faulted.many = true
				vise.log(string.format("%s'%s' drew %d pieces in one frame; 144 are sent", TAG, cmd.id, #ops // 7))
			end
			for i = #ops, 1009, -1 do
				ops[i] = nil
			end
		end
		return { ops = ops, done = done == true, note = note, cost = cost }
	end
	return nil
end

do
	local okt, kept = pcall(vise.storage.get, "cctv_tags")
	if TEST and okt and type(kept) == "table" then
		for _, g in ipairs(kept) do
			if type(g) == "table" and type(g[1]) == "number" and type(g[2]) == "number" and type(g[3]) == "number" and type(g[4]) == "number" and type(g[5]) == "number" then
				table.insert(CC.tags, g)
			end
		end
	end
	local oka, aims = pcall(vise.storage.get, "cctv_aims")
	if oka and type(aims) == "table" then
		for _, a in ipairs(aims) do
			if type(a) == "table" and type(a[1]) == "number" and type(a[2]) == "number" and type(a[3]) == "number" and type(a[4]) == "number" and type(a[5]) == "number" then
				table.insert(CC.aims, a)
			end
		end
	end
	local okq, rooms = pcall(vise.storage.get, "cctv_rooms")
	if okq and type(rooms) == "table" then
		for _, r in ipairs(rooms) do
			if type(r) == "table" and type(r[1]) == "number" and type(r[2]) == "number" and type(r[3]) == "number" and type(r[4]) == "number" and type(r[5]) == "number" and type(r[6]) == "number" then
				table.insert(CC.rooms, r)
			end
		end
	end
	local oke, ev = pcall(vise.storage.get, "cctv_ev2")
	if oke and type(ev) == "table" then
		CC.ev = ev
	end
	local oky, kind = pcall(vise.storage.get, "cctv_type")
	if oky and type(kind) == "number" then
		CC.camtype = kind
	end
	vise.log(TAG .. "cctv: " .. #CC.tags .. " tagged camera(s) kept from before; camera fixture kind " .. tostring(CC.camtype))
end

-- (0.45) A self test, once for each version of this script on each install
-- (storage ram_selftest): in the first seconds of a session every loading
-- scene is drawn through, off screen (seventy moves at six moments each, with
-- every end of the star, every scenery, every watcher, every stage of growth),
-- then every bot's own calls and every reach screen. Nothing is shown; what
-- faults is written to vise.log with its bot and move, and one line says how
-- it went. Three scenes a tick: a callback has 120,000 steps.
local ST = { on = true, i = 0, n = 0, bad = {} :: { string }, checked = false }
local function selftest()
	if not ST.checked then
		ST.checked = true
		local ok, v = pcall(vise.storage.get, "ram_selftest")
		if ok and v == VERSION then
			ST.on = false
			return
		end
	end
	if CC.stage ~= "off" then
		return -- the camera app is in use: later
	end
	local keep, cap, sct = ops, PK.cap, CC.t
	local function note(what: string, err: any)
		if #ST.bad < 12 then
			table.insert(ST.bad, what .. ": " .. tostring(err))
		end
	end
	local total = 0
	for _, list in ipairs(SC_MOVES) do
		total += #list
	end
	for _ = 1, 3 do
		local k = ST.i // 6 -- which move, counted through all the bots
		if k >= total then
			break
		end
		local skin, mv = 1, k + 1
		while mv > #SC_MOVES[skin] do
			mv -= #SC_MOVES[skin]
			skin += 1
		end
		local step = ST.i % 6
		SC.born = step ~= 0
		SC.force = { mv, k % 6 + 1, k % 5 + 1, k % 4 }
		SC.pre = if k % 3 == 0 then 1.6 else 0.0
		PK.cap = ({ 100, 125, 150, 200 })[k % 4 + 1]
		ops = {}
		local ok, err = pcall(breach_ops, ({ 0.2, 1.0, 1.6, 1.95, 2.6, 4.2 })[step + 1] + SC.pre, "self test", 3, skin)
		if not ok then
			note(string.format("scene bot %d move %d (%s) step %d", skin, mv, tostring(SC_SAY[skin] and SC_SAY[skin][mv]), step), err)
		elseif #ops > 1008 then
			note(string.format("scene bot %d move %d step %d", skin, mv, step), tostring(#ops // 7) .. " pieces (144 fit)")
		end
		ST.i += 1
		ST.n += 1
	end
	SC.force, SC.born = nil, false
	if ST.i >= total * 6 then
		ST.on = false
		-- the bots' own calls, the grown looks of Larp Bot's three, the reach screens
		local calls = 0
		for n = -2, #BOTS do
			for _, c in ipairs({ 100, 125, 150, 200 }) do
				PK.cap = c
				for _, mono in ipairs({ false, true }) do
					local ok, err = pcall(bot_call, "bot", n, 1.3 + c, true, mono, 1, mono, false)
					calls += 1
					if not ok then
						note(string.format("bot %d at %d", n, c), err)
					end
				end
			end
			if n > 0 then
				for _, kind in ipairs({ "boot", "fmt", "flood", "duel" }) do
					for a = 0, 4 do
						local ok, err = pcall(bot_call, "ov", n, kind, 2.0 + a, 0.46, if kind == "flood" then 6 + a * 3 else a / 4, if kind == "duel" then 3.0 else 0.2, 0.5)
						calls += 1
						if not ok then
							note(string.format("bot %d over %s", n, kind), err)
						end
					end
				end
				for i = 0, 80 do
					local ok, err = pcall(bot_call, "fmt", n, 0.5, 200 - i * 0.5, 200)
					local ok2, err2 = pcall(bot_call, "ov", n, "fmt", i * 0.5, 0.46, i / 80, 0.2, 0.5)
					calls += 2
					if not ok or not ok2 then
						note(string.format("bot %d reformat at %d", n, i), if ok then err2 else err)
					end
				end
				if n == 1 then
					for sn = 1, 5 do
						local ok, err = pcall(bot_call, "ov", 0, "sn", 2.0 + sn * 0.5, 0.46, sn)
						calls += 1
						if not ok then
							note("season panel " .. sn, err)
						end
					end
					SN.v, SN.at = 0, -9.0
				end
				for _, okb in ipairs({ true, false }) do
					local ok, err = pcall(bot_call, "boot", n, 4, okb)
					calls += 1
					if not ok then
						note(string.format("bot %d start-up", n), err)
					end
				end
				local ok, err = pcall(bot_call, "perk", n, { cpu = 40, ram = 40, cap = 100 }, 100 + n * 50)
				calls += 1
				if not ok then
					note(string.format("bot %d perk", n), err)
				end
			end
		end
		local skin0 = CC.skin
		for skin = 1, #SC_MOVES do
			CC.skin, CC.t = skin, 2.0 + skin * 0.37
			ops = {}
			local ok, err = pcall(wake_draw, { d = 300, x = 10, y = 20, z = 5, map = skin % 2 == 0, name = "self test" }, 4.6)
			calls += 1
			if not ok then
				note(string.format("reach screen bot %d", skin), err)
			end
		end
		CC.skin = skin0
		PK.n = 0
		for _, b in ipairs(ST.bad) do
			vise.log(TAG .. "self test: FAULT " .. b)
		end
		vise.log(string.format("%sself test %s: %d moves, %d scene frames, %d bot calls: %s", TAG, VERSION, total, ST.n, calls, if #ST.bad == 0 then "all ok" else tostring(#ST.bad) .. " fault(s), listed above"))
		pcall(vise.storage.set, "ram_selftest", if #ST.bad == 0 then VERSION else "")
	end
	ops, PK.cap, CC.t = keep, cap, sct
end

-- The feed's own upkeep: a clock, and a guard that puts the game's picture back
-- if Larp Bot stops asking for frames while a feed is up.
vise.on_tick(function(dt: number)
	CC.clock += dt
	if LK.mod ~= nil and type(LK.mod.tick) == "function" then
		pcall(LK.mod.tick, LK.c, dt)
	end
	for i, mod in ipairs(PL.mods) do
		local okt, bad = pcall(mod.tick, PL.c, dt)
		if not okt and not PL["bad" .. i] then
			PL["bad" .. i] = true
			vise.log(TAG .. "pilot/drive " .. i .. ": tick faulted: " .. tostring(bad))
		end
	end
	-- (0.47) ./config's season goes on to the weather script (living_weather.luau),
	-- if it is installed: asked for once a second until it has taken it
	PK.st -= dt
	if PK.sn > 0 and PK.sn ~= PK.sent and PK.st <= 0 then
		PK.st = 1.0
		local ex: any = vise.exports
		if type(ex) == "table" and type(ex.has) == "function" and type(ex.call) == "function" then
			local okh, has = pcall(ex.has, "weather.season")
			if okh and has == true and pcall(ex.call, "weather.season", PK.sn) then
				PK.sent = PK.sn
			end
		end
	end
	if ST.on then
		local oks, errs = pcall(selftest)
		if not oks then
			ST.on = false
			SC.force = nil
			vise.log(TAG .. "self test itself faulted: " .. tostring(errs))
		end
	end
	for _ = 1, math.min(12, #LOGQ) do
		vise.log(table.remove(LOGQ, 1) :: string)
	end
	local okk, errk = pcall(keys_tick, dt)
	if not okk and not faulted.keys then
		faulted.keys = true
		vise.log(TAG .. "cctv keys faulted: " .. tostring(errk))
	end
	CC.idle += 1 -- counted in ticks, so one long hitch as the map loads is not taken for the app closing
	if CC.live and CC.idle > 20 then
		view_stop("larp bot stopped asking (phone away or app closed)")
		CC.stage = "off"
	end
	if CC.woke and CC.hold ~= nil and CC.idle <= 20 then
		call("PED::_SET_TEMPORARY_POP_CONTROL_SPHERE", "v3,f32->", CC.hold[1], CC.hold[2], CC.hold[3], CC.hold[4])
	end
	if (CC.woke or CC.link) and CC.idle > 20 then
		-- the phone was put away while a far spot was being loaded
		far_drop()
		CC.woke = false
		if not CC.live then
			CC.stage = "off"
		end
	end
	if not CC.homed and player() ~= nil then
		-- a game that stopped while the player was held over a far shop
		CC.homed = true
		local okh, h = pcall(vise.storage.get, "cctv_home")
		if okh and type(h) == "table" and type(h[1]) == "number" and type(h[2]) == "number" and type(h[3]) == "number" and CC.away == nil then
			CC.away = { h[1], h[2], h[3], if type(h[4]) == "number" then h[4] else 0.0 }
			away_back("left over from the last session")
		end
	end
	if CC.thaw > 0 and CC.away == nil and player() ~= nil then
		CC.thaw -= 1
		if CC.thaw == 0 then
			local ped = player()
			if ped ~= nil then
				call("ENTITY::SET_ENTITY_INVINCIBLE", "h,b->", ped, false)
				if not CC.live and not CC.link then
					call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", ped, false)
				end
				say("away: player free to move again")
			end
		end
	end
end)
if type(vise.ui) == "table" and type(vise.ui.on_hud) == "function" then
	local okh, errh = pcall(vise.ui.on_hud, function()
		pcall(aim_hud)
		local okd, errd = pcall(cctv_hud)
		if not okd and not faulted.hud then
			faulted.hud = true
			vise.log(TAG .. "cctv readout faulted: " .. tostring(errd))
		end
	end)
	if not okh then
		vise.log(TAG .. "cctv: no on-screen readout: " .. tostring(errh))
	end
end
if type(vise.events) == "table" and type(vise.events.on) == "function" then
	pcall(vise.events.on, "vise.mods.restore_all", function()
		view_stop("restore event")
		CC.stage = "off"
	end)
end

if type(vise.exports) == "table" and type(vise.exports.provide) == "function" then
	local ok, err = pcall(vise.exports.provide, "larpbot.ram", serve)
	vise.log(TAG .. (if ok then "ready (" .. VERSION .. "): offered to Larp Bot as larpbot.ram, " .. #COMMANDS .. " command(s), " .. #BOTS .. " bot(s)" else "not offered: " .. tostring(err)))
else
	vise.log(TAG .. "this VISE has no exports: the add-on cannot reach Larp Bot")
end

if type(vise.on_unload) == "function" then
	vise.on_unload(function()
		-- nothing ticks after this: a feed, a far spot or a held player is put right here
		pcall(view_stop, "unload")
		pcall(far_drop)
		pcall(away_back, "unload")
		local ped = player()
		if ped ~= nil and (CC.thaw > 0 or CC.live or CC.link) then
			call("ENTITY::SET_ENTITY_INVINCIBLE", "h,b->", ped, false)
			call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", ped, false)
			call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", ped, true)
		end
		if LK.mod ~= nil and type(LK.mod.unload) == "function" then
			pcall(LK.mod.unload)
		end
		for _, mod in ipairs(PL.mods) do
			pcall(mod.unload, PL.c)
		end
	end)
end
