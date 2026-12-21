-- larp_bots2.luau  (a library of Larp RAM Addon 0.53; VISE Luau, game build 1.0.2.1)
-- Seven more bots for ./config > bot: glitch, diver, chrome, volt, miner, alien, cat.
--
-- The add-on's own four (brute, flyer, yeti, shadow) live in the add-on; a script
-- holds only 262,144 bytes, so these live here. The add-on calls this file's one
-- function with its drawing tools and gets the bots back, in the same form as its
-- own: body colour, what it wears (bot), its perk, its start-up, its reformat, and
-- what it draws over a scene (ov: "boot", "fmt", "flood", "duel"). See the add-on's
-- head for what each call is given.
--
--   glitch   hot pink. It is never quite loaded: its colours pull apart, bands of
--            it slide sideways, pixels come loose. One charge in four of 5 or more
--            "never registered" and comes back whole. A start-up drops frames; a
--            reformat skips five seconds every thirteen.
--   diver    teal, in a brass helmet, with a tank, flippers and bubbles; its leaf
--            is seaweed. Worn down under 30 it opens its reserve tank: three points
--            every thirty seconds. A current takes four seconds off a reformat
--            every fourteen.
--   chrome   polished steel, a visor with a red light sweeping it, an aerial. A
--            tenth of every charge of 5 or more comes back. Its reformat has no
--            events: the clock just runs four tenths faster all the way.
--   volt     electric blue, an arc between two prongs on its head, sparks off its
--            sides. A full charge of four points every minute. One start-up in two
--            is struck by lightning (half the time); a bolt takes three seconds
--            off a reformat every nine.
--   miner    sand yellow, a hard hat with a lamp, a pick it swings. It digs up two
--            points every forty-five seconds. Every fourteen seconds of a reformat
--            it strikes a vein (five seconds off; one time in six, ten).
--   alien    lime green, three eyes, two feelers, riding a saucer. Under 25 the
--            mothership sends four points every thirty seconds. One start-up in
--            four is a warp (two seconds); it lifts a sector out of a reformat
--            every sixteen seconds (six off).
--   cat      coral, ears, whiskers, a tail that never keeps still, a bell. Nine
--            lives: under 10, once in five minutes, it is back at 25 more. It
--            pounces on the bar every ten seconds of a reformat (four off).

return function(c)
	local rect, words, rgb, set, T, U, barx, PK = c.rect, c.words, c.rgb, c.set, c.T, c.U, c.barx, c.PK
	local WHITE, STEEL, LEAF, YELLOW = c.WHITE, c.STEEL, c.LEAF, c.YELLOW

	local PINK, CYAN = rgb(255, 60, 170), rgb(70, 240, 255)
	local TEAL, BRASS, DEEP = rgb(30, 170, 160), rgb(230, 180, 70), rgb(16, 70, 96)
	local VISOR, RED, LED = rgb(34, 38, 50), rgb(255, 50, 40), rgb(90, 255, 120)
	local BLUE, HOT = rgb(60, 200, 255), rgb(235, 250, 255)
	local SAND, WOOD, HAT, GOLD = rgb(214, 180, 112), rgb(130, 86, 44), rgb(255, 200, 30), rgb(255, 214, 64)
	local LIME, BEAM, BALL, MOSS = rgb(150, 240, 60), rgb(190, 255, 150), rgb(255, 110, 200), rgb(60, 130, 40)
	local CORAL, INNER, COLLAR = rgb(255, 150, 130), rgb(255, 205, 210), rgb(200, 40, 60)
	local DARK = rgb(60, 62, 74)

	-- the same number for the same n, 0..1: what a "random" look is drawn from, so
	-- a frame drawn twice looks the same
	local function rnd(n)
		return (math.sin(n * 12.9898) * 43758.5453) % 1
	end

	-- a reformat's clock for one bot: s.ev seconds of an event are left; "start"
	-- is true on the tick one begins. A new reformat (the time left went up) starts over.
	local function every(s, dt, left, period, len)
		if left > s.last + 1 then
			s.t, s.ev, s.n = 0, 0, 0
		end
		s.last = left
		if s.ev > 0 then
			s.ev -= dt
			return true, false
		end
		s.t += dt
		if s.t >= period and left > 20 then
			s.t, s.ev = 0, len
			s.n += 1
			return false, true
		end
		return false, false
	end

	local function state()
		return { t = 0, ev = 0, last = 0, n = 0, per = 0 }
	end
	local S = { glitch = state(), diver = state(), chrome = state(), volt = state(), miner = state(), alien = state(), cat = state() }
	local LIFE = { t = -1000000 }

	-- a start-up cut to a part of itself (never under two seconds), with its line
	local function quick(secs, part, key, a)
		local n = math.min(secs, math.max(2, secs * part))
		if n >= secs then
			return secs, nil
		end
		local pct = math.floor((1 - n / secs) * 100 + 0.5)
		if a ~= nil then
			return n, T(key, a, pct)
		end
		return n, T(key, pct)
	end

	-- a point every so often while the bot is under what it can hold
	local function trickle(cpu, ram, cap, t, secs, give, under)
		if t < PK.t then
			PK.t = t -- Larp Bot was reloaded: its clock started again
		end
		if t - PK.t < secs then
			return nil
		end
		PK.t = t
		if math.min(cpu, ram) < (under or cap) then
			return give
		end
		return nil
	end

	local function shown(a)
		return a >= 7 and a <= 19.4
	end

	local bots = {
		{
			name = "glitch",
			body = { 255, 60, 170 },
			bot = function(t, leaf, _limbs, sq, mono, back, front)
				local h = 4.4 * sq
				local k = math.floor(t * 8)
				local bad = rnd(k) < 0.3 -- a bad frame
				local cy = if mono then 3 else CYAN
				local ye = if mono then 2 else YELLOW
				local me = if mono then 1 else PINK
				set(back)
				-- its colours do not line up: two ghosts of it, pulled apart on a bad frame
				local pull = if bad then 0.5 + rnd(k + 7) * 0.9 else 0.18
				rect(-pull, 0.15, 7, h, cy, 0.45)
				rect(pull, -0.15, 7, h, ye, 0.35)
				if leaf then
					-- its leaf never loads in the same place twice
					local lx = 3.2 + (if bad then (rnd(k + 3) - 0.5) * 3 else 0)
					rect(lx, -1.4, 0.5, 1.4, if mono then 3 else LEAF)
					rect(lx + 0.3, -2.0, 1.5, 0.7, if mono then 3 else LEAF, if bad then 0.5 else 1)
					if bad then
						rect(lx + 1.2, -1.2, 1.0, 0.4, cy, 0.8)
					end
				end
				-- pixels come loose
				for i = 0, 4 do
					if rnd(k + i * 13) < 0.5 then
						rect(-2.2 + rnd(k * 3 + i) * 11.4, -1.5 + rnd(k * 5 + i) * (h + 2.5), 0.45, 0.45, if i % 2 == 0 then cy else ye, 0.85)
					end
				end
				set(front)
				-- tears: two bands of it slide sideways
				for i = 0, 1 do
					local band = math.floor(t * (3 + i * 2) + i * 5)
					local y = rnd(band + i * 31) * (h - 0.7)
					local off = (rnd(band + 9) - 0.5) * (if bad then 2.6 else 0.9)
					if off > 0 then
						rect(0, y, off, 0.6, 8)
						rect(7, y, off, 0.6, me)
					else
						rect(7 + off, y, -off, 0.6, 8)
						rect(off, y, -off, 0.6, me)
					end
				end
				-- a scan line runs down it
				rect(0, ((t * 0.9) % 1) * (h - 0.15), 7, 0.15, if mono then 3 else WHITE, 0.5)
				return if bad and rnd(k + 1) < 0.4 then -0.5 else 0, false, if bad then "wide" else nil
			end,
			-- one charge in four of 5 or more never registered: all of it comes back
			perk = function(cpu, _ram, _cap, _t)
				local drop = PK.cpu - cpu
				PK.cpu = cpu
				if drop >= 5 and math.random() < 0.25 then
					PK.cpu = cpu + drop
					c.log(string.format("glitch: a charge of %d never registered", math.floor(drop)))
					return math.floor(drop)
				end
				return nil
			end,
			boot = function(secs, ok)
				if not ok then
					return secs, nil
				end
				return quick(secs, if math.random() < 0.34 then 0.45 else 0.75, "ram_glitch_boot")
			end,
			fmt = function(dt, left, _total)
				local run, start = every(S.glitch, dt, left, 13, 0.5)
				if run then
					return 5 / 0.5 * dt, nil
				end
				return 0, if start then T("ram_glitch_fmt", math.random(16, 255)) else nil
			end,
			ov = function(kind, t, ar, a, b, cc)
				local k = math.floor(t * 10)
				if kind == "boot" or kind == "fmt" then
					-- the bar's front is not sure where it is
					local fx = barx(ar, a)
					for i = 0, 3 do
						if rnd(k + i * 5) < 0.6 then
							rect(fx + U * (0.5 + rnd(k * 2 + i) * 7), cc + U * (rnd(k * 3 + i) - 0.3) * 1.6, U * (0.8 + rnd(k + i) * 1.4), U * 0.7, if i % 2 == 0 then PINK else CYAN, 0.85)
						end
					end
					rect(b - U * 0.5, cc - U * (3 + rnd(k) * 8), U * 9, U * 0.3, CYAN, 0.5)
					if kind == "fmt" and S.glitch.ev > 0 then
						-- the skip: the whole display tears, the bar jumps
						for i = 0, 5 do
							local y = cc - U * (2 + rnd(k + i * 7) * 24)
							rect(rnd(k * 2 + i) * ar * 0.6, y, ar * (0.2 + rnd(k + i) * 0.3), U * 0.6, if i % 2 == 0 then PINK else CYAN, 0.75)
						end
						rect(fx - U * 3, cc - U * 0.8, U * 10, 0.012 + U * 1.6, PINK, 0.6)
						words("-5s", ar * 0.95, cc - U * 17, 0.04, PINK, true)
					end
				elseif kind == "flood" then
					-- it does not get wet: it is drawn in the wrong place, a piece at a time
					local u = 0.011
					if not shown(a) then
						return
					end
					local kk = math.floor(a * 6)
					for i = 0, 2 do
						rect(b + u * (rnd(kk + i) - 0.5) * 10, cc + u * (4 + rnd(kk * 2 + i) * 4), u * 7, u * 0.8, if i == 1 then CYAN else PINK, 0.4)
					end
					if a % 3 < 1.1 then
						words("?!", b + u * 9, cc - u * 4, 0.024, 3)
					end
				elseif kind == "duel" then
					local pull = 0.3 + rnd(k) * 0.8
					rect(-pull, 0.2, 7, 4.2, CYAN, a * 0.35)
					rect(pull, -0.2, 7, 4.2, YELLOW, a * 0.3)
					rect(rnd(k + 2) * 5, rnd(k + 4) * 3.6, 2.4, 0.5, 8, a)
					if type(b) == "number" then
						local l = if type(cc) == "number" then cc else 0
						-- a blade of loose pixels
						for i = 0, 5 do
							rect(8.2 + b * i / 6, 1.9 - l + (rnd(k + i) - 0.5) * 0.9, b / 6 - 0.15, 0.55, if i % 2 == 0 then PINK else CYAN, a)
						end
					end
				end
			end,
		},
		{
			name = "diver",
			body = { 30, 170, 160 },
			bot = function(t, leaf, _limbs, sq, mono, back, front)
				local h = 4.4 * sq
				local oy = -0.4 + math.sin(t * 1.3) * 0.45
				local brass = if mono then 3 else BRASS
				local pale = if mono then 3 else WHITE
				set(back)
				-- an air tank on its back, a hose over the head
				rect(6.6, 0.3 * sq, 1.5, 3.4 * sq, if mono then 2 else STEEL)
				rect(6.9, -0.3, 0.9, 0.6, if mono then 1 else YELLOW)
				rect(5.2, -0.55, 2.3, 0.3, if mono then 2 else DARK)
				if leaf then
					-- its leaf is a strand of seaweed
					local g = if mono then 3 else LEAF
					rect(3.2 + math.sin(t * 1.6) * 0.2, -1.2, 0.5, 1.2, g)
					rect(3.2 + math.sin(t * 1.6 + 0.8) * 0.5, -2.2, 0.5, 1.1, g)
					rect(3.3 + math.sin(t * 1.6 + 1.6) * 0.8, -3.0, 0.45, 0.9, g, 0.85)
				end
				-- bubbles off the valve, bigger as they rise
				for i = 0, 2 do
					local q = (t * 0.55 + i / 3) % 1
					rect(6.6 + math.sin(t * 3 + i * 2) * 0.5 + i * 0.4, -0.8 - q * 5.5, 0.35 + q * 0.45, 0.35 + q * 0.45, pale, 0.85 * (1 - q))
				end
				set(front)
				-- the helmet's window: a brass frame, four bolts, a glint crossing the glass
				rect(0.7, 0.75 * sq, 5.6, 0.3 * sq, brass)
				rect(0.7, 2.95 * sq, 5.6, 0.3 * sq, brass)
				rect(0.7, 0.75 * sq, 0.3, 2.5 * sq, brass)
				rect(6.0, 0.75 * sq, 0.3, 2.5 * sq, brass)
				rect(1.1 + ((t * 0.5) % 1) * 4.4, 1.1 * sq, 0.3, 0.5 * sq, pale, 0.5)
				-- a weight belt, and flippers that paddle
				rect(0, 3.9 * sq, 7, 0.4 * sq, if mono then 2 else DEEP)
				local kick = math.sin(t * 4)
				rect(0.3, h + 0.1 + math.max(0, kick) * 0.4, 2.4, 0.5, if mono then 1 else YELLOW)
				rect(4.3, h + 0.1 + math.max(0, -kick) * 0.4, 2.4, 0.5, if mono then 1 else YELLOW)
				return oy, true, nil
			end,
			-- the reserve tank: worn down under 30, three points every thirty seconds
			perk = function(cpu, ram, cap, t)
				return trickle(cpu, ram, cap, t, 30, 3, 30)
			end,
			boot = function(secs, ok)
				if not ok then
					return secs, nil
				end
				return quick(secs, 0.7, "ram_diver_boot")
			end,
			fmt = function(dt, left, _total)
				local run, start = every(S.diver, dt, left, 14, 1.6)
				if run then
					return 4 / 1.6 * dt, nil
				end
				return 0, if start then T("ram_diver_fmt", math.random(2, 6)) else nil
			end,
			ov = function(kind, t, ar, a, b, cc)
				if kind == "boot" or kind == "fmt" then
					-- what is done of the bar is under water; bubbles leave its front
					local x0 = barx(ar, 0)
					for i = 0, 5 do
						rect(x0 + 0.9 * ar * a * i / 6, cc + 0.014 + math.sin(t * 2.5 + i) * U * 0.3, 0.9 * ar * a / 6, U * 1.2, TEAL, 0.35)
					end
					for i = 0, 2 do
						local q = (t * 0.7 + i / 3) % 1
						rect(barx(ar, a) + math.sin(t * 4 + i * 2) * U, cc - U * (1 + q * 12), U * (0.5 + q * 0.6), U * (0.5 + q * 0.6), WHITE, 0.8 * (1 - q))
					end
					if kind == "fmt" and S.diver.ev > 0 then
						-- the current: a fish goes by with it
						local q = 1 - S.diver.ev / 1.6
						local fx = ar * (-0.05 + q * 1.1)
						rect(fx, cc - U * 9, U * 3.4, U * 1.6, BRASS)
						rect(fx - U * 1.4, cc - U * 9.3, U * 1.2, U * 2.2, BRASS)
						rect(fx + U * 2.4, cc - U * 8.7, U * 0.4, U * 0.4, 8)
						for i = 0, 3 do
							rect(((q * 1.3 + i * 0.23) % 1.1) * ar, cc - U * (3 + i * 3.1), U * (6 + i * 2), U * 0.3, TEAL, 0.7)
						end
						words("-4s", ar * 0.95, cc - U * 17, 0.04, TEAL, true)
					end
				elseif kind == "flood" then
					-- at home: it goes under, and only its snorkel and its bubbles show
					local u = 0.011
					if not shown(a) then
						return
					end
					rect(b + u * 5.6, cc - u * 1.5, u * 0.5, u * 3.2, BRASS)
					rect(b + u * 5.6, cc - u * 1.9, u * 1.3, u * 0.5, BRASS)
					for i = 0, 2 do
						local q = (a * 0.8 + i / 3) % 1
						rect(b + u * (1 + i * 2.2), cc + u * (3 - q * 6), u * 0.5, u * 0.5, 3, 0.8 * (1 - q))
					end
					if a % 4 < 1.3 then
						words("glub", b + u * 9, cc - u * 4, 0.024, 3)
					end
				elseif kind == "duel" then
					rect(0.7, 0.6, 5.6, 0.35, BRASS, a)
					rect(0.7, 3.0, 5.6, 0.35, BRASS, a)
					rect(0.7, 0.6, 0.35, 2.7, BRASS, a)
					rect(5.95, 0.6, 0.35, 2.7, BRASS, a)
					local q = (t * 0.8) % 1
					rect(6.4, -0.6 - q * 2.6, 0.5, 0.5, WHITE, a * 0.8 * (1 - q))
					if type(b) == "number" then
						local l = if type(cc) == "number" then cc else 0
						rect(8.2, 2.15 - l, b, 0.3, STEEL, a) -- a harpoon
						rect(8.2 + b - 0.4, 1.8 - l, 0.9, 1.0, BRASS, a)
						rect(8.2 + b + 0.5, 2.1 - l, 0.6, 0.4, BRASS, a)
					end
				end
			end,
		},
		{
			name = "chrome",
			body = { 176, 184, 196 },
			bot = function(t, leaf, _limbs, sq, mono, back, front)
				local h = 4.4 * sq
				local red = if mono then 3 else RED
				set(back)
				-- an aerial with a light on its tip, a bolt at each ear
				rect(3.3, -1.8, 0.3, 1.8, if mono then 2 else STEEL)
				rect(3.05, -2.4, 0.8, 0.6, red, 0.4 + 0.6 * (math.floor(t * 2) % 2))
				if leaf then
					rect(3.6, -1.3, 1.3, 0.55, if mono then 3 else LEAF)
				end
				rect(-0.7, 1.2 * sq, 0.7, 1.4 * sq, if mono then 2 else DARK)
				rect(7.0, 1.2 * sq, 0.7, 1.4 * sq, if mono then 2 else DARK)
				set(front)
				-- a visor where its eyes would be, a red light sweeping it
				rect(0.6, 1.1 * sq, 5.8, 1.7 * sq, if mono then 5 else VISOR)
				local p = 0.5 + 0.5 * math.sin(t * 3.2)
				local p2 = 0.5 + 0.5 * math.sin(t * 3.2 - 0.35)
				rect(0.8 + p2 * 4.5, 1.6 * sq, 0.9, 0.7 * sq, red, 0.4)
				rect(0.8 + p * 4.5, 1.5 * sq, 0.9, 0.9 * sq, red)
				-- polished: a shine crosses it
				local s = (t * 0.45) % 1.6
				if s < 1 then
					rect(s * 6.4, 0, 0.6, h, if mono then 3 else WHITE, 0.35)
				end
				-- rivets, and three lamps on its chest that take turns
				rect(0.3, 0.3 * sq, 0.35, 0.35 * sq, if mono then 5 else DARK)
				rect(6.35, 0.3 * sq, 0.35, 0.35 * sq, if mono then 5 else DARK)
				for i = 0, 2 do
					local on = math.floor(t * 4) % 3 == i
					rect(1.6 + i * 1.4, 3.6 * sq, 0.8, 0.4 * sq, if on then (if mono then 3 else LED) else (if mono then 5 else DARK))
				end
				-- a servo ticks
				return if t % 2.4 < 0.08 then 0.12 else 0, false, nil
			end,
			-- nothing wasted: a tenth of every charge of 5 or more comes back
			perk = function(cpu, _ram, _cap, _t)
				local drop = PK.cpu - cpu
				PK.cpu = cpu
				if drop >= 5 then
					local back = math.max(1, math.floor(drop * 0.1))
					PK.cpu = cpu + back
					return back
				end
				return nil
			end,
			boot = function(secs, ok)
				if not ok then
					return secs, nil
				end
				return quick(secs, 0.65, "ram_chrome_boot")
			end,
			-- no tricks: the clock runs four tenths faster all the way
			fmt = function(dt, left, _total)
				local s = S.chrome
				local new = left > s.last + 1
				s.last = left
				return 0.4 * dt, if new then T("ram_chrome_fmt") else nil
			end,
			ov = function(kind, t, ar, a, b, cc)
				if kind == "boot" or kind == "fmt" then
					-- a light sweeps what is done of the bar, tick marks under it
					local q = (t * 0.8) % 1
					rect(barx(ar, a * q), cc - U * 0.6, U * 0.5, 0.012 + U * 1.2, WHITE, 0.8)
					for i = 1, 9 do
						if i / 10 <= a then
							rect(barx(ar, i / 10), cc + 0.014, U * 0.25, U * 0.9, STEEL, 0.9)
						end
					end
					rect(b + U * 1.0 + (0.5 + 0.5 * math.sin(t * 3.2)) * U * 4.5, cc - U * 13, U * 0.9, U * 0.5, RED, 0.9)
					if kind == "fmt" then
						words("x1.4", b + U * 1.5, cc - U * 16, 0.026, STEEL)
					end
				elseif kind == "flood" then
					-- it sinks, and keeps its aerial out of the water
					local u = 0.011
					if not shown(a) then
						return
					end
					rect(b + u * 3.4, cc - u * 2.2, u * 0.3, u * 3.0, STEEL)
					rect(b + u * 3.15, cc - u * 2.8, u * 0.8, u * 0.6, RED, 0.4 + 0.6 * (math.floor(a * 2) % 2))
					if a % 3.5 < 1.2 then
						words("bzzt", b + u * 9, cc - u * 4, 0.024, 3)
					end
				elseif kind == "duel" then
					rect(3.3, -1.8, 0.3, 1.8, STEEL, a)
					rect(3.05, -2.4, 0.8, 0.6, RED, a * (0.4 + 0.6 * (math.floor(t * 2) % 2)))
					rect(1.7, 0.9, 5.0, 1.5, VISOR, a)
					rect(1.9 + (0.5 + 0.5 * math.sin(t * 3.2)) * 3.8, 1.3, 0.8, 0.7, RED, a)
					if type(b) == "number" then
						local l = if type(cc) == "number" then cc else 0
						rect(8.2, 2.1 - l, b, 0.3, RED, a) -- a beam
						rect(8.2, 1.95 - l, b, 0.6, RED, a * 0.3)
						rect(8.2 + b - 0.3, 1.7 - l, 0.8, 1.1, WHITE, a * 0.8)
					end
				end
			end,
		},
		{
			name = "volt",
			body = { 60, 200, 255 },
			bot = function(t, leaf, _limbs, sq, mono, back, front)
				local h = 4.4 * sq
				local k = math.floor(t * 15)
				local hot = if mono then 3 else HOT
				local ye = if mono then 1 else YELLOW
				local d = t % 5.2
				set(back)
				-- two prongs on its head and an arc between them that never holds still
				rect(0.8, -1.5, 0.5, 1.5, if mono then 2 else STEEL)
				rect(5.7, -1.5, 0.5, 1.5, if mono then 2 else STEEL)
				rect(0.6, -2.0, 0.9, 0.6, ye)
				rect(5.5, -2.0, 0.9, 0.6, ye)
				for i = 0, 4 do
					rect(1.5 + i * 0.8, -1.9 + (rnd(k + i * 3) - 0.5) * 1.1, 0.8, 0.22, hot, 0.95)
				end
				if leaf then
					-- its leaf is shaped like a bolt
					local g = if mono then 3 else LEAF
					rect(3.6, -3.9, 0.9, 0.5, g)
					rect(3.1, -3.45, 0.9, 0.5, g)
					rect(3.5, -3.0, 0.6, 0.5, g)
				end
				-- sparks jump off its sides
				for i = 0, 3 do
					if rnd(k * 2 + i * 11) < 0.35 then
						local sx = if i % 2 == 0 then -0.6 - rnd(k + i) * 1.6 else 7.2 + rnd(k + i) * 1.6
						rect(sx, rnd(k * 7 + i) * h, 0.4, 0.4, ye, 0.9)
					end
				end
				-- every few seconds it lets go of what it holds
				if d < 0.35 then
					rect(-1.2, -1.2, 9.4, h + 2.4, hot, 0.35 * (1 - d / 0.35))
				end
				set(front)
				-- a mark on each cheek
				rect(0.4, 2.7 * sq, 0.9, 0.3 * sq, ye)
				rect(5.7, 2.7 * sq, 0.9, 0.3 * sq, ye)
				return (k % 2) * 0.05, false, if d < 0.35 then "wide" else nil
			end,
			-- it charges itself: four points every minute
			perk = function(cpu, ram, cap, t)
				return trickle(cpu, ram, cap, t, 60, 4, nil)
			end,
			boot = function(secs, ok)
				if not ok then
					return secs, nil
				end
				local struck = math.random() < 0.5
				return quick(secs, if struck then 0.5 else 0.85, "ram_volt_boot", if struck then T("ram_volt_struck") else T("ram_volt_static"))
			end,
			fmt = function(dt, left, _total)
				local run, start = every(S.volt, dt, left, 9, 0.4)
				if run then
					return 3 / 0.4 * dt, nil
				end
				return 0, if start then T("ram_volt_fmt", math.random(20, 90)) else nil
			end,
			ov = function(kind, t, ar, a, b, cc)
				local k = math.floor(t * 15)
				if kind == "boot" or kind == "fmt" then
					-- the bar's front is live
					local fx = barx(ar, a)
					for i = 0, 2 do
						if rnd(k + i * 9) < 0.7 then
							rect(fx + U * (rnd(k * 2 + i) * 5 - 1), cc - U * (rnd(k * 3 + i) * 5 - 1), U * 0.5, U * 0.5, YELLOW, 0.9)
						end
					end
					if (kind == "fmt" and S.volt.ev > 0) or (kind == "boot" and a < 1 and (t % 1.3) < 0.18) then
						-- the bolt: down from the top of the display onto the bar's front
						local x = fx
						for i = 0, 7 do
							local nx = fx + (rnd(k + i * 5) - 0.5) * U * (if i == 7 then 0 else 9)
							local y = cc - U * (30 - i * 3.75)
							rect(math.min(x, nx), y, math.abs(nx - x) + U * 0.5, U * 0.5, HOT, 1)
							rect(nx, y, U * 0.5, U * 3.75, HOT, 1)
							x = nx
						end
						rect(fx - U * 2, cc - U * 1.5, U * 4.5, 0.012 + U * 3, YELLOW, 0.6)
						if kind == "fmt" then
							words("-3s", ar * 0.95, cc - U * 17, 0.04, YELLOW, true)
						end
					end
				elseif kind == "flood" then
					-- water and a live wire: the sea round it crackles
					local u = 0.011
					if not shown(a) then
						return
					end
					local kk = math.floor(a * 12)
					for i = 0, 4 do
						if rnd(kk + i * 7) < 0.6 then
							rect(b + u * (-5 + rnd(kk * 2 + i) * 17), cc + u * (3.4 + rnd(kk * 3 + i) * 1.2), u * (0.6 + rnd(kk + i)), u * 0.3, YELLOW, 0.9)
						end
					end
					if a % 2.6 < 0.9 then
						words("zzt", b + u * 9, cc - u * 4, 0.024, 3)
					end
				elseif kind == "duel" then
					rect(1.6, -1.5, 0.5, 1.5, STEEL, a)
					rect(5.9, -1.5, 0.5, 1.5, STEEL, a)
					for i = 0, 3 do
						rect(2.2 + i * 0.9, -1.7 + (rnd(k + i * 3) - 0.5) * 1.0, 0.9, 0.22, HOT, a)
					end
					if type(b) == "number" then
						local l = if type(cc) == "number" then cc else 0
						-- a lance of lightning
						for i = 0, 5 do
							rect(8.2 + b * i / 6, 2.0 - l + (if i % 2 == 0 then -0.35 else 0.35) * (0.5 + rnd(k + i)), b / 6 + 0.1, 0.3, HOT, a)
						end
						rect(8.2 + b - 0.3, 1.7 - l, 0.8, 0.9, YELLOW, a)
					end
				end
			end,
		},
		{
			name = "miner",
			body = { 214, 180, 112 },
			bot = function(t, leaf, _limbs, sq, mono, back, front)
				local h = 4.4 * sq
				local s = t % 3.2
				-- the pick: up over its shoulder, down on the ground once every three seconds
				local q = if s < 0.25 then s / 0.25 elseif s < 0.5 then 1 else math.max(0, 1 - (s - 0.5) / 0.6)
				local hx, hy = 8.6 + q * 0.8, -1.8 + q * (h + 1.0)
				local sy = 1.6 * sq
				local steel = if mono then 2 else STEEL
				local gold = if mono then 1 else GOLD
				set(back)
				for i = 1, 4 do
					local f = i / 5
					rect(7.2 + (hx - 7.2) * f, sy + (hy - sy) * f, 0.5, 0.5, if mono then 3 else WOOD)
				end
				rect(hx - 0.6, hy - 0.3, 1.8, 0.55, steel)
				rect(hx + 0.9, hy, 0.4, 0.8, steel)
				if s > 0.2 and s < 0.6 then
					local e = (s - 0.2) / 0.4
					for i = 0, 2 do
						rect(hx + 0.8 + i * 0.7 * e, hy + 0.6 - e * (1 + i), 0.35, 0.35, if mono then 3 else YELLOW, 1 - e)
					end
				end
				-- what it dug up comes back to it
				if s > 0.3 and s < 1.3 then
					local e = s - 0.3
					rect(9.2 - e * 5, h - 0.4 - 3 * math.sin(e * math.pi), 0.6, 0.5, gold, 1 - e * 0.6)
				end
				-- its lamp lights the way
				local fl = 0.3 + 0.08 * math.sin(t * 23)
				rect(5.4, -1.15, 2.6, 0.6, if mono then 3 else WHITE, fl)
				rect(7.4, -1.45, 3.2, 1.2, if mono then 3 else WHITE, fl * 0.5)
				set(front)
				-- a hard hat with a lamp on it
				local hat = if mono then 1 else HAT
				rect(-0.5, -0.25, 8.0, 0.55, hat)
				rect(0.5, -1.3, 6.0, 1.1, hat)
				rect(3.1, -1.3, 0.8, 1.1, if mono then 5 else rgb(200, 140, 10))
				rect(4.6, -1.15, 0.9, 0.7, if mono then 3 else WHITE)
				if leaf then
					-- its leaf has grown through the hat
					rect(1.6, -2.2, 0.4, 0.9, if mono then 3 else LEAF)
					rect(1.8, -2.7, 1.3, 0.55, if mono then 3 else LEAF)
				end
				-- dust on it
				rect(0.6, 3.0 * sq, 0.8, 0.3 * sq, if mono then 5 else WOOD, 0.5)
				rect(5.4, 0.5 * sq, 0.7, 0.3 * sq, if mono then 5 else WOOD, 0.5)
				return if s > 0.25 and s < 0.5 then 0.15 else 0, false, nil
			end,
			-- it digs: two points every forty-five seconds
			perk = function(cpu, ram, cap, t)
				return trickle(cpu, ram, cap, t, 45, 2, nil)
			end,
			boot = function(secs, ok)
				if not ok then
					return secs, nil
				end
				return quick(secs, 0.7, "ram_miner_boot")
			end,
			fmt = function(dt, left, _total)
				local s = S.miner
				local run, start = every(s, dt, left, 14, 1.2)
				if run then
					return s.per / 1.2 * dt, nil
				end
				if start then
					s.per = if math.random() < 0.17 then 10 else 5
					return 0, T("ram_miner_fmt", if s.per > 5 then T("ram_miner_lode") else T("ram_miner_vein"), s.per)
				end
				return 0, nil
			end,
			ov = function(kind, t, ar, a, b, cc)
				local fx = barx(ar, a)
				if kind == "boot" then
					-- it digs the bar forward: dirt flies off the front
					for i = 0, 3 do
						local q = (t * 2.4 + i * 0.25) % 1
						rect(fx + U * (1 + q * (3 + i * 2)), cc - U * (math.sin(q * math.pi) * (3 + i)) + U * 0.5, U * 0.6, U * 0.6, WOOD, 1 - q)
					end
				elseif kind == "fmt" then
					local s = S.miner
					if s.ev > 0 then
						-- a vein: the pick on the bar's front, gold out of it
						local q = 1 - s.ev / 1.2
						local sw = math.abs(math.sin(q * math.pi * 3))
						rect(fx + U * 1.0, cc - U * (1 + sw * 5), U * 2.6, U * 0.6, STEEL)
						rect(fx + U * 2.2, cc - U * (1 + sw * 5), U * 0.5, U * 3.4, WOOD)
						for i = 0, (if s.per > 5 then 6 else 3) do
							rect(fx + (i - 2.5) * U * 3.2 * q, cc - U * (10 + (i * 7 % 5) * 2) * q + U * 22 * q * q, U * 0.9, U * 0.7, GOLD, 1 - q * 0.7)
						end
						words(string.format("-%ds", s.per), ar * 0.95, cc - U * 17, 0.04, GOLD, true)
					end
					-- what it has found so far, stacked by the bot
					for i = 1, math.min(6, s.n) do
						rect(b - U * 3 + ((i - 1) % 3) * U * 1.1, cc - U * (0.8 + ((i - 1) // 3) * 0.8), U * 0.9, U * 0.7, GOLD, 0.95)
					end
				elseif kind == "flood" then
					-- water in the workings: it pans for gold while it is here
					local u = 0.011
					if not shown(a) then
						return
					end
					local tip = math.sin(a * 3) * u * 0.5
					rect(b + u * 7.4, cc + u * 3.0 + tip, u * 3.4, u * 0.5, STEEL)
					rect(b + u * 7.9, cc + u * 3.5 + tip, u * 2.4, u * 0.4, STEEL)
					if a % 3 < 0.6 then
						rect(b + u * 8.8, cc + u * 2.3, u * 0.6, u * 0.5, GOLD)
						words("gold!", b + u * 9, cc - u * 4, 0.024, 3)
					end
				elseif kind == "duel" then
					rect(1.2, -0.25, 6.2, 0.55, HAT, a)
					rect(2.0, -1.3, 4.6, 1.1, HAT, a)
					rect(5.2, -1.1, 0.9, 0.7, WHITE, a)
					rect(6.3, -1.3, 3.0, 1.1, WHITE, a * 0.25)
					if type(b) == "number" then
						local l = if type(cc) == "number" then cc else 0
						rect(8.2, 2.1 - l, b, 0.45, WOOD, a) -- a pick
						rect(8.2 + b - 0.4, 0.9 - l, 0.6, 2.8, STEEL, a)
						rect(8.2 + b + 0.2, 0.9 - l, 0.5, 0.5, STEEL, a)
						rect(8.2 + b + 0.2, 3.2 - l, 0.5, 0.5, STEEL, a)
					end
				end
			end,
		},
		{
			name = "alien",
			body = { 150, 240, 60 },
			bot = function(t, leaf, _limbs, sq, mono, back, front)
				local h = 4.4 * sq
				local oy = -2.0 + math.sin(t * 2.0) * 0.4
				local me = if mono then 1 else LIME
				local steel = if mono then 2 else STEEL
				set(back)
				-- the beam under its saucer
				for i = 0, 2 do
					rect(1.2 - i * 0.9, h + 0.7 + i * 1.0, 4.6 + i * 1.8, 1.0, if mono then 3 else BEAM, 0.2 - i * 0.05 + 0.05 * math.sin(t * 6 - i))
				end
				-- the saucer it rides in
				rect(-2.2, h - 0.9, 11.4, 1.0, steel)
				rect(-1.2, h + 0.1, 9.4, 0.6, if mono then 2 else DARK)
				-- two feelers that sway
				local sway = math.sin(t * 2.6) * 0.5
				rect(1.4 + sway * 0.3, -1.6, 0.3, 1.6, me)
				rect(1.1 + sway, -2.3, 0.9, 0.8, if mono then 3 else BALL)
				rect(5.3 - sway * 0.3, -1.6, 0.3, 1.6, me)
				rect(5.0 - sway, -2.3, 0.9, 0.8, if mono then 3 else BALL)
				if leaf then
					rect(3.2, -1.2, 0.5, 1.2, if mono then 3 else LEAF)
					rect(3.5, -1.8, 1.5, 0.7, if mono then 3 else LEAF)
				end
				set(front)
				-- lamps run round the saucer's rim
				for i = 0, 5 do
					local on = math.floor(t * 6) % 6 == i
					rect(-1.6 + i * 2.0, h - 0.6, 0.6, 0.4, if on then (if mono then 3 else YELLOW) else (if mono then 5 else DARK))
				end
				-- a third eye that blinks when it likes and looks where it likes
				if t % 2.9 > 0.15 then
					rect(3.0, 0.3 * sq, 1.0, 0.8 * sq, if mono then 3 else HOT)
					rect(3.3 + math.sin(t * 1.7) * 0.2, 0.45 * sq, 0.4, 0.5 * sq, 5)
				end
				rect(0.5, 3.2 * sq, 0.6, 0.4 * sq, if mono then 5 else MOSS, 0.6)
				rect(5.8, 0.4 * sq, 0.6, 0.4 * sq, if mono then 5 else MOSS, 0.6)
				return oy, true, nil
			end,
			-- the mothership looks after it: under 25, four points every thirty seconds
			perk = function(cpu, ram, cap, t)
				return trickle(cpu, ram, cap, t, 30, 4, 25)
			end,
			boot = function(secs, ok)
				if not ok then
					return secs, nil
				end
				local warp = math.random() < 0.25
				return quick(secs, if warp then 0.01 else 0.8, "ram_alien_boot", if warp then T("ram_alien_warp") else T("ram_alien_drift"))
			end,
			fmt = function(dt, left, _total)
				local run, start = every(S.alien, dt, left, 16, 1.6)
				if run then
					return 6 / 1.6 * dt, nil
				end
				return 0, if start then T("ram_alien_fmt", math.random(1, 99)) else nil
			end,
			ov = function(kind, t, ar, a, b, cc)
				if kind == "boot" then
					-- it tows the bar: a thread of light from the saucer to the bar's front
					local fx = barx(ar, a)
					for i = 0, 5 do
						local q = ((t * 1.5 + i / 6) % 1)
						rect(b + U * 8 + (fx - b - U * 8) * q, cc - U * 4 * (1 - q), U * 0.6, U * 0.4, BEAM, 0.8)
					end
				elseif kind == "fmt" then
					local s = S.alien
					if s.ev > 0 then
						-- a small saucer over the bar lifts a piece of it away
						local q = 1 - s.ev / 1.6
						local fx = barx(ar, math.min(0.95, a + 0.04))
						local sy = cc - U * 14
						rect(fx - U * 3.5, sy, U * 7, U * 1.0, STEEL)
						rect(fx - U * 1.8, sy - U * 1.0, U * 3.6, U * 1.0, LIME)
						for i = 0, 3 do
							rect(fx - U * 3 + i * U * 2, sy + U * 0.3, U * 0.6, U * 0.4, if math.floor(t * 8) % 4 == i then YELLOW else DARK)
						end
						rect(fx - U * 2.2, sy + U * 1.0, U * 4.4, U * 13, BEAM, 0.25 + 0.1 * math.sin(t * 20))
						rect(fx - U * 1.2, cc - U * (1 + q * 11), U * 2.4, U * 1.0, 1, 1 - q * 0.5)
						words("-6s", ar * 0.95, cc - U * 17, 0.04, LIME, true)
					end
				elseif kind == "flood" then
					-- it does not land: its beam draws the sea up in a column
					local u = 0.011
					if not shown(a) then
						return
					end
					local g = 0.5 + 0.5 * math.sin(a * 2.2)
					rect(b + u * 1.6, cc + u * (3.6 - 2.4 * g) + u * 1.6, u * 3.8, u * 2.4 * g, 2, 0.7)
					rect(b + u * 1.0, cc + u * 2.6, u * 5.0, u * 2.6, BEAM, 0.2)
					if a % 4 < 1.2 then
						words("o_o", b + u * 9, cc - u * 4, 0.024, 3)
					end
				elseif kind == "duel" then
					local sway = math.sin(t * 2.6) * 0.5
					rect(2.4 + sway * 0.3, -1.6, 0.3, 1.6, LIME, a)
					rect(2.1 + sway, -2.3, 0.9, 0.8, BALL, a)
					rect(5.9 - sway * 0.3, -1.6, 0.3, 1.6, LIME, a)
					rect(5.6 - sway, -2.3, 0.9, 0.8, BALL, a)
					rect(3.9, 0.2, 0.9, 0.8, HOT, a)
					if type(b) == "number" then
						local l = if type(cc) == "number" then cc else 0
						rect(8.2, 1.7 - l, 1.6, 0.9, STEEL, a) -- a ray gun
						rect(8.5, 2.6 - l, 0.6, 0.8, STEEL, a)
						for i = 0, 2 do
							local q = (t * 3 + i / 3) % 1
							rect(9.8 + (b - 1.6) * q, 1.9 - l - 0.3 * i + 0.3, 0.7, 0.35, LIME, a * (1 - q * 0.5))
						end
						rect(8.2 + b - 0.3, 1.6 - l, 0.9, 1.1, BEAM, a * 0.8)
					end
				end
			end,
		},
		{
			name = "cat",
			body = { 255, 150, 130 },
			bot = function(t, leaf, _limbs, sq, mono, back, front)
				local h = 4.4 * sq
				local s = t % 7.5
				local pounce = s > 6.4
				local oy = 0
				if pounce then
					-- it gathers itself, then jumps at nothing
					local q = (s - 6.4) / 1.1
					oy = if q < 0.3 then 0.4 * (q / 0.3) else -1.8 * math.sin((q - 0.3) / 0.7 * math.pi)
				end
				local me = if mono then 1 else CORAL
				local inner = if mono then 3 else INNER
				local pale = if mono then 3 else WHITE
				set(back)
				-- ears: the left one flicks
				local tw = if t % 3.3 < 0.2 then 0.3 else 0
				rect(0.2, -0.6, 1.8, 0.6, me)
				rect(0.5, -1.2, 1.2, 0.6, me)
				rect(0.8, -1.7 + tw, 0.6, 0.5, me)
				rect(5.0, -0.6, 1.8, 0.6, me)
				rect(5.3, -1.2, 1.2, 0.6, me)
				rect(5.6, -1.7, 0.6, 0.5, me)
				rect(0.8, -0.9, 0.6, 0.6, inner)
				rect(5.6, -0.9, 0.6, 0.6, inner)
				-- a tail that never keeps still, white at the tip
				for i = 0, 4 do
					local w = math.sin(t * 2.4 - i * 0.6) * (0.3 + i * 0.25)
					rect(7.0 + i * 0.5 + w, h - 1.0 - i * 0.7, 0.6, 0.8, if i == 4 then pale else me)
				end
				if leaf then
					rect(2.9, -1.0, 0.4, 1.0, if mono then 3 else LEAF)
					rect(3.1, -1.5, 1.4, 0.6, if mono then 3 else LEAF)
				end
				set(front)
				-- whiskers, a nose, a collar with a bell
				rect(-1.4, 2.7 * sq, 1.9, 0.12, pale)
				rect(-1.2, 3.2 * sq, 1.7, 0.12, pale)
				rect(6.5, 2.7 * sq, 1.9, 0.12, pale)
				rect(6.5, 3.2 * sq, 1.7, 0.12, pale)
				rect(3.15, 2.5 * sq, 0.7, 0.35 * sq, inner)
				rect(0, 4.0 * sq, 7, 0.4 * sq, if mono then 2 else COLLAR)
				rect(3.1, 4.05 * sq + math.abs(math.sin(t * 5)) * 0.1, 0.8, 0.6 * sq, if mono then 3 else YELLOW)
				return oy, false, if pounce or t % 11 > 9.5 then "happy" else nil
			end,
			-- nine lives: under 10, once in five minutes, it is back with 25 more
			perk = function(cpu, _ram, _cap, t)
				if t < LIFE.t then
					LIFE.t = -1000000
				end
				if cpu < 10 and t - LIFE.t > 300 then
					LIFE.t = t
					c.log("cat: a life spent, 25 back")
					return 25
				end
				return nil
			end,
			boot = function(secs, ok)
				if not ok then
					return secs, nil
				end
				return quick(secs, 0.72, "ram_cat_boot")
			end,
			fmt = function(dt, left, _total)
				local run, start = every(S.cat, dt, left, 10, 0.8)
				if run then
					return 4 / 0.8 * dt, nil
				end
				return 0, if start then T("ram_cat_fmt") else nil
			end,
			ov = function(kind, t, ar, a, b, cc)
				local fx = barx(ar, a)
				if kind == "boot" or kind == "fmt" then
					-- a ball of wool rolls ahead of the bar's front, its thread behind it
					local roll = math.floor(t * 8) % 2
					local bx = fx + U * (3 + math.sin(t * 2) * 1.5)
					rect(bx, cc - U * 2.2, U * 2.2, U * 2.2, COLLAR)
					rect(bx + U * (0.3 + roll * 0.8), cc - U * 2.2, U * 0.4, U * 2.2, INNER, 0.8)
					rect(bx + U * 0.1, cc - U * (1.5 - roll * 0.6), U * 2.0, U * 0.35, INNER, 0.8)
					rect(fx, cc - U * 0.4, bx - fx, U * 0.25, COLLAR, 0.8)
					if kind == "fmt" and S.cat.ev > 0 then
						-- the pounce: three claw marks across the bar's front
						local q = 1 - S.cat.ev / 0.8
						for i = 0, 2 do
							for j = 0, 3 do
								rect(fx + U * (i * 1.6 - 2 + j * 0.9), cc - U * (5 - j * 1.9) , U * 0.5, U * 1.9, WHITE, 1 - q)
							end
						end
						words("-4s", ar * 0.95, cc - U * 17, 0.04, CORAL, true)
					end
				elseif kind == "flood" then
					-- it will not have it: up on a box, hissing at the sea
					local u = 0.011
					if not shown(a) then
						return
					end
					rect(b - u * 1.0, cc + u * 3.6, u * 9, u * 1.4, WOOD)
					rect(b - u * 1.0, cc + u * 4.2, u * 9, u * 0.2, 8, 0.6)
					if a % 2.8 < 1.1 then
						words("hss!", b + u * 9, cc - u * 4, 0.024, 3)
					end
				elseif kind == "duel" then
					rect(1.2, -0.6, 1.8, 0.6, CORAL, a)
					rect(1.5, -1.2, 1.2, 0.6, CORAL, a)
					rect(1.8, -1.7, 0.6, 0.5, CORAL, a)
					rect(5.4, -0.6, 1.8, 0.6, CORAL, a)
					rect(5.7, -1.2, 1.2, 0.6, CORAL, a)
					rect(6.0, -1.7, 0.6, 0.5, CORAL, a)
					for i = 0, 3 do
						rect(-0.6 - i * 0.5 + math.sin(t * 2.4 - i * 0.6) * (0.2 + i * 0.2), 3.2 - i * 0.7, 0.6, 0.8, CORAL, a)
					end
					if type(b) == "number" then
						local l = if type(cc) == "number" then cc else 0
						-- claws: three cuts in the air
						for i = 0, 2 do
							rect(8.2 + b * 0.25, 1.3 - l + i * 0.7, b * 0.75, 0.25, WHITE, a)
							rect(8.2 + b, 1.2 - l + i * 0.7, 0.4, 0.4, INNER, a)
						end
					end
				end
			end,
		},
	}

	return {
		bots = bots,
		-- in the bots' order, what the add-on keeps by bot: the colour of its sparks,
		-- how high a halo sits (0: a crown), which way a broken star's pieces drift,
		-- its line for reaching a far shop, what its aerial sends, the scenery it likes
		glow = { PINK, rgb(120, 240, 225), rgb(255, 90, 80), rgb(255, 240, 120), GOLD, BEAM, INNER },
		halo = { 0, 0, 3.1, 4.6, 0, 3.0, 2.4 },
		drift = { 14, -4, -12, 16, -20, 10, 6 },
		reach = { "$ ./desync --far", "$ ./sonar --ping", "$ scan --long-range", "$ ./arc --jump", "$ ./tunnel --to", "$ beam --uplink", "$ ./prowl --quiet" },
		wave = { "#", "o", "|", "^", ".", "~", "'" },
		theme = { 2, 5, 2, 4, 1, 4, 3 },
	}
end
