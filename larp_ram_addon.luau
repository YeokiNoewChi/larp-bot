-- larp_ram_addon.luau  (VISE Luau script, game build 1.0.2.1, single-player)
-- Larp RAM Addon 0.1: more room for Larp Bot.
--
-- Larp Bot (tracker_hack.luau) is one script, and VISE loads a script only up
-- to 262,144 bytes. Larp Bot is at that limit. This second script is where new
-- commands and screens go from now on: Larp Bot (v113 / 1.4.1 beta or later)
-- asks it what it has, shows that on its own menu, and draws what it is told.
-- Without Larp Bot this script does nothing; without this script Larp Bot is
-- exactly as before.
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
--   info = { cpu, ram, cap, skin (1 classic, 2 wizard, 3 tree), oc, eco }
--
-- ops is one flat list, seven values a piece:
--   "r", x, y, w, h, colour, alpha           a rectangle
--   "t", words, x, y, size, colour, right    words (right = 1: x is their right end)
-- x, y, w, h and size are parts of the phone's display (0..1; y and size of its
-- height). colour: 1 terminal green, 2 dim green, 3 pale green, 4 red, 5 ink
-- (on a green bar), 6 cyan, 7 orange, 8 the background.
-- Two limits to keep in mind: 146 pieces fit in one answer (1,024 values), and
-- Larp Bot's frame holds about 360 drawn pieces where every letter is one.

local TAG = "[larp-ram] "
local VERSION = "0.1"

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
            words("room for new commands", 0.05, 0.36, 0.03, 1)
            words("lives in this script", 0.05, 0.41, 0.03, 1)
            -- a small sign of life: a block walking along a line
            local p = (t * 0.25) % 1
            rect(0.05, 0.56, 0.9, 0.004, 2, 0.6)
            rect(0.05 + 0.86 * p, 0.52, 0.04, 0.04, 3, 1)
            if math.floor(t * 2) % 2 == 0 then
                words("_", 0.05, 0.62, 0.03, 1)
            end
            words("B back", 0.05, 0.93, 0.026, 2)
            return keys.back == true or keys.left == true, "ram addon " .. VERSION .. ": linked", nil
        end,
    },
}

local open: Command? = nil

local function serve(what: any, a: any, b: any, c: any): any
    if what == "rows" then
        local rows = {}
        for _, cmd in ipairs(COMMANDS) do
            table.insert(rows, { cmd.id, cmd.label })
        end
        return rows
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
    vise.log(TAG .. (if ok then "ready (" .. VERSION .. "): offered to Larp Bot as larpbot.ram, " .. #COMMANDS .. " command(s)" else "not offered: " .. tostring(err)))
else
    vise.log(TAG .. "this VISE has no exports: the add-on cannot reach Larp Bot")
end
