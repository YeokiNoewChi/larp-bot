-- larp_ram_addon.luau  (VISE Luau script, game build 1.0.2.1, single-player)
-- Larp RAM Addon 0.4: more room for Larp Bot.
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

local TAG = "[larp-ram] "
local VERSION = "0.4"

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
local PK = { n = 0, cpu = 0.0, t = 0.0 }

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
            return n, if n < secs then string.format("brute: punching the loader along  -%d%%", math.floor((1 - n / secs) * 100 + 0.5)) else nil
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
                    line = string.format("brute: smashed sector %02X  -3s", math.floor(s.p0 * 255))
                elseif s.phase == 2 and s.pt >= 1.4 then
                    s.phase, s.pt = 3, 0.0
                elseif s.phase == 3 and s.pt >= 1.2 then
                    s.phase, s.t = 0, 0.0
                    table.insert(s.juiced, s.p0)
                    line = "brute: juiced battery in  x3 there"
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
                        words("SMASH -3s", if tx > ar * 0.55 then tx - U * 4 else tx + U * 4, c - U * (9 + q * 8), 0.034, 4, tx > ar * 0.55)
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
                        words("juiced", if tx > ar * 0.55 then tx - U * 4 else tx + U * 4, c - U * 10, 0.03, YELLOW, tx > ar * 0.55)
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
                for i = 0, 4 do
                    rect(0.5 + i * 1.05, -(if i % 2 == 0 then 1.6 else 1.1), 0.75, 1.6, rgb(52, 10, 16), a)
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
            return n, string.format("flyer: %s  -%d%%", if jet then "caught the jet stream" else "tailwind", math.floor((1 - n / secs) * 100 + 0.5))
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
                return 0, string.format("flyer: tailwind %d kt  -6s", math.random(28, 55))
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
                rect(7.0, 0.5 + flap, 3.2, 0.8, pale, a)
            end
        end,
    },
}

-- ---------------------------------------------------------------- commands --

-- Every command this add-on gives Larp Bot. pick: what running it does (true:
-- open its screen; a string: a note). frame: one tick of its screen; it draws
-- with rect() and words() and returns done, note, cost.
type Command = { id: string, label: string, pick: (info: any) -> any, frame: ((dt: number, keys: any, info: any) -> (boolean, string?, number?))? }

local t = 0.0

local COMMANDS: { Command } = {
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
            words("larp_ram_addon  linked", 0.05, 0.13, 0.03, 3)
            local cap = if type(info.cap) == "number" and info.cap > 0 then info.cap else 100
            for i, key in ipairs({ "cpu", "ram" }) do
                local v = if type(info[key]) == "number" then info[key] else 0
                local y = 0.16 + i * 0.06
                words(string.format("%s %d", key, v), 0.05, y, 0.03, 2)
                rect(0.36, y + 0.006, 0.58, 0.02, 2, 0.25)
                rect(0.36, y + 0.006, 0.58 * math.clamp(v / cap, 0, 1), 0.02, if v < 50 then 4 else 1, 1)
            end
            words("$ ls bots/", 0.05, 0.36, 0.03, 1)
            words("brute  flyer", 0.05, 0.41, 0.03, 3)
            words("pick one in ./config", 0.05, 0.46, 0.03, 2)
            -- a small sign of life: a block walking along a line
            local p = (t * 0.25) % 1
            rect(0.05, 0.6, 0.9, 0.004, 2, 0.6)
            rect(0.05 + 0.86 * p, 0.56, 0.04, 0.04, 3, 1)
            if math.floor(t * 2) % 2 == 0 then
                words("_", 0.05, 0.66, 0.03, 1)
            end
            words("B back", 0.05, 0.93, 0.026, 2)
            return keys.back == true or keys.left == true, "ram addon " .. VERSION .. ": linked", nil
        end,
    },
}

local open: Command? = nil
local faulted: { [string]: boolean } = {}

local function num(v: any, d: number): number
    return if type(v) == "number" then v else d
end

-- One of the bots' calls. A fault is logged once and answered with nothing,
-- which Larp Bot takes as "no change".
local function bot_call(what: string, a: any, b: any, c: any, d: any, e: any, f: any, g: any): any
    local bot = BOTS[a]
    if bot == nil then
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
    if what == "rows" then
        local rows = {}
        for _, cmd in ipairs(COMMANDS) do
            table.insert(rows, { cmd.id, cmd.label })
        end
        return rows
    elseif what == "skins" then
        local list = {}
        for _, bot in ipairs(BOTS) do
            table.insert(list, { bot.name, tone(bot.body[1]), tone(bot.body[2]), tone(bot.body[3]), "tracker_hack/icon_" .. bot.name .. ".png", "icon_" .. bot.name })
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
                return if res == true and open == nil then "nothing to show" else res
            end
        end
        return "no such command"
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
            return { done = true, note = "addon fault: see vise.log" }
        end
        if done == true then
            open = nil
        end
        return { ops = ops, done = done == true, note = note, cost = cost }
    end
    return nil
end

if type(vise.exports) == "table" and type(vise.exports.provide) == "function" then
    local ok, err = pcall(vise.exports.provide, "larpbot.ram", serve)
    vise.log(TAG .. (if ok then "ready (" .. VERSION .. "): offered to Larp Bot as larpbot.ram, " .. #COMMANDS .. " command(s), " .. #BOTS .. " bot(s)" else "not offered: " .. tostring(err)))
else
    vise.log(TAG .. "this VISE has no exports: the add-on cannot reach Larp Bot")
end
