-- living_weather.luau  (VISE Luau script, game build 1.0.2.1, single-player)
-- Weather that changes by itself without changing what Leonida feels like.
--
-- The game has its own weather cycle and this script leaves it in charge.
-- It only steps in when the sky has been the same for a long stretch of game
-- time: it then blends in a "spell" that fits the hour (morning mist, passing
-- cloud, an afternoon shower or thunderstorm), holds it for a few game hours
-- and blends the game's own weather back. Only the game's own weather types
-- are used, and every change is a slow blend, never a jump.
--
-- It stays out of the way of the story: no spell starts while a script holds
-- the weather (frozen or overridden) or a cutscene plays, and a running spell
-- is dropped the moment something else sets the weather.
--
-- Everything it sees and does goes to vise.log with the tag [weather].
--
-- v2: it also keeps a tally of what it has seen and done (sky changes, spells
-- started, run out or cut short, game hours watched) in its stored values
-- (scripts/.data/living_weather.json), kept between sessions and written at
-- most once in thirty seconds. A separate readout tool can show it.
--
-- v3: seasons. There is a season (spring, summer, autumn, winter), kept between
-- sessions. It decides which spells are likely (summer: afternoon storms and
-- showers; autumn: grey, drizzle and rain; winter: mist and clear cold days,
-- hardly a storm; spring: showers and mist) and, where the game has a sky of
-- its own for that season (am_sunny_w, am_overcast_au, am_thunder_storm_su...),
-- that one is used before the plain one. Left alone the season turns over
-- every SET.season_days game days, quietly. It can also be chosen: Larp Bot's
-- ./config has a "season" setting (auto, or one of the four), which reaches
-- this script through the Larp RAM Addon ("weather.season" in vise.exports).
-- Choosing one blends the season's fair sky in over ten seconds (v3 covered
-- the whole screen for three seconds and put it in at once; v4 leaves the
-- game's picture alone, and what is shown of the change is on the phone, drawn
-- by the Larp RAM Addon in ./config). What a season does NOT do: trees,
-- ground, snow and temperature are the game's and stay as they are.

local SET = {
    enabled = true,
    -- game hours of unchanged sky before a spell may start (drawn between the two)
    quiet_min = 6,
    quiet_max = 12,
    -- game hours a spell holds at full strength
    hold_min = 2,
    hold_max = 5,
    -- real seconds a blend in or out takes
    blend_min = 150,
    blend_max = 300,
    -- a script that leaves the weather frozen for this many game hours of
    -- free play is taken to have forgotten it, and it is unfrozen
    unfreeze_after = 12,
    storms = true, -- afternoon thunderstorms among the spells
    log_every = 300, -- real seconds between state lines
    season_days = 7, -- game days a season lasts when it is left on auto
}

local TAG = "[weather] "

local function call(name: string, sig: string, ...: any): (boolean, any)
    return pcall(vise.native.call, name, sig, ...)
end

local function J(s: string): number
    return bit32.band(vise.joaat(string.lower(s)), 0xFFFFFFFF)
end

-- Names for the log. Every name here is one the game's own scripts use.
local NAMES = {
    "am_clear", "am_sunny", "am_mixed", "am_clouds", "am_overcast", "am_drizzle", "am_shower", "am_rain", "am_heavyrain", "am_fog",
    "am_veryfoggy", "am_patchymist", "am_thunder", "am_thunder_storm", "am_thunder_lightning", "am_tropical_storm", "am_hurricane",
    "am_highpressure_su", "am_clear_au", "am_sunny_au", "am_sunny_su", "am_sunny_sp", "am_sunny_w", "am_overcast_au", "am_overcast_su",
    "am_rain_au", "am_heavyrain_au", "am_shower_au", "am_shower_thin_au", "am_shower_thick_au", "am_shower_mixed_au", "am_shower_mixedh_au",
    "am_shower_clear_au", "am_heavyshowera", "am_heavyshowerb", "am_heavyshowera_au", "am_heavyshowerb_au", "am_thunder_au",
    "am_thunder_thick_au", "am_thunder_storm_au", "am_thunder_storm_su", "am_thunder_lightning_au", "am_thunder_lightning_su",
    "am_tropical_storm_au", "am_tropical_storm_su", "am_hurricane_au", "sunny", "clear", "extrasunny", "clouds", "cloudy", "overcast",
    "drizzle", "rain", "thunder", "thunderstorm", "hurricane", "fog", "foggy", "misty", "smog", "wind",
}
local NAME_OF: { [number]: string } = {}
for _, n in ipairs(NAMES) do
    NAME_OF[J(n)] = n
end
local function name(h: number): string
    return NAME_OF[h] or string.format("0x%08X", h)
end

-- What a spell may be. Each kind lists weather types to try in order; one the
-- game does not take (read back after it is set) is struck off for the session.
local KINDS: { [string]: { string } } = {
    cloud = { "am_mixed", "am_clouds", "clouds" },
    grey = { "am_overcast", "overcast" },
    drizzle = { "am_drizzle", "drizzle" },
    shower = { "am_shower", "am_rain", "rain" },
    storm = { "am_thunder_lightning", "am_thunder_storm", "am_thunder", "thunderstorm" },
    mist = { "am_patchymist", "am_fog", "fog" },
    fair = { "am_sunny", "am_clear", "sunny" },
}
-- Weights by time of day: { kind, weight }.
local DAWN = { { "mist", 35 }, { "cloud", 40 }, { "drizzle", 15 }, { "grey", 10 }, { "fair", 15 } }
local AFTERNOON = { { "cloud", 35 }, { "shower", 25 }, { "storm", 20 }, { "grey", 20 }, { "fair", 15 } }
local OTHER = { { "cloud", 50 }, { "grey", 20 }, { "drizzle", 15 }, { "shower", 15 }, { "fair", 15 } }
-- (v3) The seasons: the ending the game gives a season's own skies, and how
-- much more or less likely each kind of spell is in it.
local SEASONS = { "spring", "summer", "autumn", "winter" }
local SUFFIX = { "_sp", "_su", "_au", "_w" }
local SEASON_W: { { [string]: number } } = {
    { cloud = 1.0, grey = 0.8, drizzle = 1.2, shower = 1.3, storm = 0.7, mist = 1.2, fair = 1.0 },
    { cloud = 1.0, grey = 0.5, drizzle = 0.6, shower = 1.4, storm = 1.8, mist = 0.5, fair = 1.2 },
    { cloud = 1.0, grey = 1.4, drizzle = 1.3, shower = 1.2, storm = 1.0, mist = 1.0, fair = 0.7 },
    { cloud = 1.0, grey = 1.3, drizzle = 0.8, shower = 0.5, storm = 0.2, mist = 1.6, fair = 1.3 },
}
local season = 1 -- 1 spring .. 4 winter
local season_pick = 1 -- what ./config asks for: 1 auto, 2 spring .. 5 winter
local season_since = 0.0 -- the tally's game hours at which this season began
local turn = { t = -1.0, base = 0, sky = 0, name = "", checked = false } -- a chosen season's sky coming in
local TURN_SECS = 10.0
-- Skies that count as wet or dark already: no spell is laid over them.
local ROUGH = { "rain", "shower", "thunder", "storm", "hurricane", "fog", "mist", "drizzle" }

local bad: { [string]: boolean } = {}

type State = { w1: number, w2: number, blend: number, frozen: boolean, over: boolean, rain: number, wind: number, hour: number, minute: number }

local b1, b2, b3 = buffer.create(8), buffer.create(8), buffer.create(16)

local function read(): State?
    local ok = call("MISC::GET_CURR_WEATHER_STATE", "buf,buf,buf->", b1, b2, b3)
    if not ok then
        return nil
    end
    local okf, fr = call("MISC::_GET_WEATHER_TYPE_FROZEN", "->b")
    local oko, ov = call("MISC::_IS_WEATHER_TYPE_OVERRIDDEN", "->b")
    local okr, rain = call("MISC::GET_RAIN_LEVEL", "->f32")
    local okw, wind = call("MISC::GET_WIND_SPEED", "->f32")
    local okh, h = call("CLOCK::GET_CLOCK_HOURS", "->i32")
    local okm, m = call("CLOCK::GET_CLOCK_MINUTES", "->i32")
    return {
        w1 = buffer.readu32(b1, 0),
        w2 = buffer.readu32(b2, 0),
        blend = buffer.readf32(b3, 0),
        frozen = okf and fr == true,
        over = oko and ov == true,
        rain = if okr and type(rain) == "number" then rain else -1,
        wind = if okw and type(wind) == "number" then wind else -1,
        hour = if okh and type(h) == "number" then h else 12,
        minute = if okm and type(m) == "number" then m else 0,
    }
end

local function describe(s: State): string
    local ahead = {}
    for _, hrs in ipairs({ 3, 6, 12, 24 }) do
        local ok, v = call("MISC::_GET_RAINFALL_FORECAST_IN_HOURS", "f32->f32", hrs)
        table.insert(ahead, string.format("+%dh %s", hrs, if ok and type(v) == "number" then string.format("%.2f", v) else "n/a"))
    end
    return string.format("%02d:%02d  %s -> %s at %.2f, frozen %s, overridden %s, rain %.2f, wind %.1f; rain ahead: %s", s.hour, s.minute, name(s.w1),
        name(s.w2), s.blend, tostring(s.frozen), tostring(s.over), s.rain, s.wind, table.concat(ahead, ", "))
end

local function rough(h: number): boolean
    local n = name(h)
    for _, part in ipairs(ROUGH) do
        if string.find(n, part, 1, true) then
            return true
        end
    end
    return false
end

local function season_names(kind: string): { string }
    local out = {}
    for _, n in ipairs(KINDS[kind]) do
        local own = n .. SUFFIX[season]
        if NAME_OF[J(own)] ~= nil then
            table.insert(out, own)
        end
    end
    for _, n in ipairs(KINDS[kind]) do
        table.insert(out, n)
    end
    return out
end

local function rnd(lo: number, hi: number): number
    return lo + (hi - lo) * math.random()
end

-- The script's own clock in game hours: it follows the game's clock and so
-- stands still while the game is paused or the clock is stopped.
local game_hours = 0.0
local last_minute_of_day = -1

local phase: "watch" | "in" | "hold" | "out" = "watch"
local quiet_since = 0.0 -- game hours at which the sky last changed
local quiet_need = rnd(SET.quiet_min, SET.quiet_max)
local frozen_since = -1.0
local seen1, seen2 = 0, 0
local base = 0 -- the game's weather under the spell
local spell = 0 -- the spell's weather type
local spell_kind = ""
local spell_name = ""
local blend = 0.0
local blend_secs = 200.0
local hold_until = 0.0
local sample_in = 0.0
local log_in = 5.0
local checked = false

-- The tally. Numbers are kept between sessions; `now` and `last` are words for the readout.
local TALLY = { spells = 0, done = 0, dropped = 0, changes = 0, unfrozen = 0, hours = 0.0 }
local tally_last = "none yet"
local tally_in = 5.0
local has_store = type(vise.storage) == "table" and type(vise.storage.get) == "function" and type(vise.storage.set) == "function"
if has_store then
    for k in pairs(TALLY) do
        local ok, v = pcall(vise.storage.get, k)
        if ok and type(v) == "number" then
            TALLY[k] = v
        end
    end
    local ok, v = pcall(vise.storage.get, "last")
    if ok and type(v) == "string" then
        tally_last = v
    end
    local ok1, v1 = pcall(vise.storage.get, "season")
    if ok1 and type(v1) == "number" and v1 >= 1 and v1 <= 4 then
        season = math.floor(v1)
    end
    local ok2, v2 = pcall(vise.storage.get, "season_pick")
    if ok2 and type(v2) == "number" and v2 >= 1 and v2 <= 5 then
        season_pick = math.floor(v2)
    end
    local ok3, v3 = pcall(vise.storage.get, "season_since")
    if ok3 and type(v3) == "number" then
        season_since = math.min(v3, TALLY.hours)
    else
        season_since = TALLY.hours -- the first session with seasons: this one starts now
    end
end

local function season_save()
    if has_store then
        pcall(vise.storage.set, "season", season)
        pcall(vise.storage.set, "season_pick", season_pick)
        pcall(vise.storage.set, "season_since", math.floor(season_since * 10) / 10)
    end
end

local function tally_save(s: State?)
    if not has_store then
        return
    end
    tally_in = 30.0
    for k, v in pairs(TALLY) do
        pcall(vise.storage.set, k, if k == "hours" then math.floor(v * 10) / 10 else v)
    end
    pcall(vise.storage.set, "last", tally_last)
    if s ~= nil then
        local now: string
        if phase == "watch" then
            local sky = name(if s.blend < 0.5 then s.w1 else s.w2)
            now = string.format("%02d:%02d %s, quiet %.1f of %.1f game h%s", s.hour, s.minute, sky, game_hours - quiet_since, quiet_need,
                if s.frozen or s.over then " (the game holds the sky)" else "")
        else
            now = string.format("%02d:%02d %s spell %s, %d%%", s.hour, s.minute, spell_kind,
                if phase == "in" then "coming in" elseif phase == "hold" then "holding" else "fading", math.floor(blend * 100))
        end
        pcall(vise.storage.set, "now", SEASONS[season] .. (if season_pick == 1 then "" else " (chosen)") .. " | " .. now)
    end
end

local function put(b: number, frozen: boolean): boolean
    return (call("MISC::SET_CURR_WEATHER_STATE", "u32,u32,f32,b->", base, spell, b, frozen))
end

local function hand_back(why: string)
    if phase ~= "watch" then
        vise.log(TAG .. "spell over (" .. why .. ")")
        if why == "faded out" then
            TALLY.done += 1
        else
            TALLY.dropped += 1
        end
        tally_in = 0
    end
    phase = "watch"
    quiet_since = game_hours
    quiet_need = rnd(SET.quiet_min, SET.quiet_max)
end

local function pick(hour: number): (string?, string?)
    local list = if hour >= 4 and hour < 8 then DAWN elseif hour >= 13 and hour < 19 then AFTERNOON else OTHER
    local function weight(e: any): number
        if e[1] == "storm" and not SET.storms then
            return 0
        end
        return e[2] * (SEASON_W[season][e[1]] or 1)
    end
    local total = 0.0
    for _, e in ipairs(list) do
        total += weight(e)
    end
    local roll = math.random() * total
    for _, e in ipairs(list) do
        local w = weight(e)
        if w > 0 then
            roll -= w
            if roll <= 0 then
                for _, n in ipairs(season_names(e[1])) do
                    if not bad[n] then
                        return e[1], n
                    end
                end
                return nil, nil
            end
        end
    end
    return nil, nil
end

local function start_spell(s: State)
    local kind, n = pick(s.hour)
    if kind == nil or n == nil then
        quiet_since = game_hours
        return
    end
    base = s.w2
    if s.blend < 0.5 then
        base = s.w1
    end
    spell, spell_kind, spell_name = J(n), kind, n
    if spell == base then
        quiet_since = game_hours
        return
    end
    blend, blend_secs = 0.0, rnd(SET.blend_min, SET.blend_max)
    checked = false
    phase = "in"
    TALLY.spells += 1
    tally_last = string.format("%s at %02d:%02d", kind, s.hour, s.minute)
    tally_in = 0
    vise.log(string.format("%sspell starts at %02d:%02d (%s): %s (%s) over %s, blend %d s", TAG, s.hour, s.minute, SEASONS[season], spell_name, spell_kind,
        name(base), math.floor(blend_secs)))
end

-- (v4) A chosen season's fair sky comes in: a blend of ten seconds from the
-- sky there was, then the game's cycle is free to run on from it. A name the
-- game does not take is struck off and the next one tried.
local function season_step(step: number)
    if turn.sky == 0 then
        for _, n in ipairs(season_names("fair")) do
            if not bad[n] then
                turn.sky, turn.name, turn.t, turn.checked = J(n), n, 0.0, false
                break
            end
        end
        if turn.sky == 0 or turn.sky == turn.base then
            vise.log(TAG .. "season " .. SEASONS[season] .. ": " .. (if turn.sky == 0 then "no fair sky of its own was taken" else "its fair sky is up already"))
            turn.t = -1.0
            return
        end
    end
    turn.t += step
    local k = math.clamp(turn.t / TURN_SECS, 0, 1)
    if k >= 1 then
        call("MISC::SET_CURR_WEATHER_STATE", "u32,u32,f32,b->", turn.sky, turn.sky, 0.0, false)
        seen1, seen2 = turn.sky, turn.sky
        quiet_since = game_hours
        vise.log(TAG .. "season " .. SEASONS[season] .. ": its fair sky '" .. turn.name .. "' is in")
        turn.t = -1.0
        return
    end
    call("MISC::SET_CURR_WEATHER_STATE", "u32,u32,f32,b->", turn.base, turn.sky, k, true)
    if not turn.checked and k > 0.03 then
        local r = read()
        if r ~= nil and r.w2 ~= turn.sky then
            bad[turn.name] = true
            vise.log(TAG .. "the game did not take '" .. turn.name .. "': struck off")
            call("MISC::SET_CURR_WEATHER_STATE", "u32,u32,f32,b->", turn.base, turn.base, 0.0, false)
            turn.sky = 0
            return
        end
        turn.checked = true
    end
end

vise.on_tick(function(dt: number)
    if not SET.enabled or not vise.native.available() then
        return
    end
    local step = math.clamp(dt, 0, 0.25)
    if turn.t >= 0 then
        local okt, errt = pcall(season_step, step)
        if not okt then
            vise.log(TAG .. "season change faulted: " .. tostring(errt))
            turn.t = -1.0
        end
    end
    sample_in -= step
    log_in -= step
    if phase == "in" or phase == "out" then
        blend = math.clamp(blend + (if phase == "in" then step else -step) / blend_secs, 0, 1)
    end
    if sample_in > 0 then
        return
    end
    sample_in = 2.0

    local s = read()
    if s == nil then
        return
    end
    -- game hours gone by, from the game's clock
    local mod = s.hour * 60 + s.minute
    if last_minute_of_day >= 0 then
        local d = (mod - last_minute_of_day) % 1440
        if d > 0 and d < 120 then
            game_hours += d / 60
            TALLY.hours += d / 60
        end
    end
    last_minute_of_day = mod

    if log_in <= 0 then
        log_in = SET.log_every
        vise.log(TAG .. describe(s) .. string.format("; %s, quiet for %.1f of %.1f game hours", phase, game_hours - quiet_since, quiet_need))
    end

    tally_in -= 2.0
    if tally_in <= 0 then
        tally_save(s)
    end

    local okc, cut = call("ANIMSCENE::_IS_CUTSCENE_PLAYING", "->b")
    local in_cut = okc and cut == true

    -- the season: a chosen one comes in as soon as nothing holds the sky; on
    -- auto it turns over by itself and only the spells change
    if turn.t >= 0 then
        return -- its sky is blending in: nothing else looks at the weather meanwhile
    else
        if season_pick > 1 then
            if season ~= season_pick - 1 and not in_cut and not s.frozen and not s.over then
                if phase ~= "watch" then
                    call("MISC::SET_CURR_WEATHER_STATE", "u32,u32,f32,b->", base, base, 0.0, false)
                    hand_back("the season was changed")
                end
                season = season_pick - 1
                season_since = TALLY.hours
                season_save()
                tally_in = 0
                turn.base = if phase == "watch" and s.blend >= 0.5 then s.w2 else s.w1
                turn.t, turn.sky = 0.0, 0
                vise.log(TAG .. "season chosen: " .. SEASONS[season])
            end
        elseif TALLY.hours - season_since >= SET.season_days * 24 then
            season = season % 4 + 1
            season_since = TALLY.hours
            season_save()
            tally_in = 0
            vise.log(string.format("%sthe season turns: %s now, for %d game days", TAG, SEASONS[season], SET.season_days))
        end
    end

    if phase == "watch" then
        if s.w1 ~= seen1 or s.w2 ~= seen2 then
            if seen1 ~= 0 then
                vise.log(TAG .. "the game changed the sky: " .. describe(s))
                TALLY.changes += 1
                tally_in = 0
            end
            seen1, seen2 = s.w1, s.w2
            quiet_since = game_hours
        end
        -- weather left frozen through a long stretch of free play
        if s.frozen then
            if frozen_since < 0 then
                frozen_since = game_hours
            elseif SET.unfreeze_after > 0 and game_hours - frozen_since >= SET.unfreeze_after and not in_cut then
                call("MISC::_SET_WEATHER_TYPE_FROZEN", "b->", false)
                vise.log(string.format("%sweather had been frozen for %.1f game hours: unfrozen", TAG, game_hours - frozen_since))
                frozen_since = -1
                TALLY.unfrozen += 1
            end
        else
            frozen_since = -1
        end
        if s.frozen or s.over or in_cut then
            quiet_since = math.max(quiet_since, game_hours - quiet_need + 1) -- a script holds the sky: wait at least a game hour after it lets go
            return
        end
        if game_hours - quiet_since >= quiet_need then
            if rough(s.w1) or rough(s.w2) then
                quiet_since = game_hours -- wet or dark already: that is weather enough
            else
                start_spell(s)
            end
        end
        return
    end

    -- A spell is running. Anything else setting the weather ends it at once.
    if checked and (s.w1 ~= base or s.w2 ~= spell) then
        vise.log(TAG .. "something else set the weather: " .. describe(s))
        seen1, seen2 = s.w1, s.w2
        hand_back("left to the game")
        return
    end
    if in_cut then
        return
    end
    if phase == "in" then
        put(blend, true)
        if not checked and blend > 0.03 then
            local r = read()
            if r ~= nil and r.w2 ~= spell then
                bad[spell_name] = true
                vise.log(TAG .. "the game did not take '" .. spell_name .. "': struck off")
                call("MISC::SET_CURR_WEATHER_STATE", "u32,u32,f32,b->", base, base, 0.0, false)
                hand_back("type not known to the game")
                quiet_since = game_hours - quiet_need + 0.25 -- try another kind in a quarter of a game hour
                return
            end
            checked = true
        end
        if blend >= 1 then
            phase = "hold"
            hold_until = game_hours + rnd(SET.hold_min, SET.hold_max)
            vise.log(string.format("%sspell at full strength: %s, held for %.1f game hours; %s", TAG, spell_name, hold_until - game_hours, describe(s)))
        end
    elseif phase == "hold" then
        if game_hours >= hold_until then
            phase = "out"
            blend_secs = rnd(SET.blend_min, SET.blend_max)
            vise.log(string.format("%sspell fades at %02d:%02d over %d s", TAG, s.hour, s.minute, math.floor(blend_secs)))
        end
    elseif phase == "out" then
        if blend <= 0 then
            -- the game's own weather again, and its cycle free to run on
            call("MISC::SET_CURR_WEATHER_STATE", "u32,u32,f32,b->", base, base, 0.0, false)
            seen1, seen2 = base, base
            hand_back("faded out")
        else
            put(blend, true)
        end
    end
end)

if type(vise.on_unload) == "function" then
    vise.on_unload(function()
        if phase ~= "watch" then
            pcall(vise.native.call, "MISC::SET_CURR_WEATHER_STATE", "u32,u32,f32,b->", base, base, 0.0, false)
        end
    end)
end

-- (v3) What ./config chose, handed on by the Larp RAM Addon: 1 auto, 2 spring .. 5 winter.
if type(vise.exports) == "table" and type(vise.exports.provide) == "function" then
    local okp, errp = pcall(vise.exports.provide, "weather.season", function(n: any): any
        if type(n) == "number" and n >= 1 and n <= 5 and math.floor(n) ~= season_pick then
            season_pick = math.floor(n)
            season_save()
            vise.log(TAG .. "season setting: " .. (if season_pick == 1 then "auto" else SEASONS[season_pick - 1]))
        end
        return season
    end)
    if not okp then
        vise.log(TAG .. "the season link was not offered: " .. tostring(errp))
    end
end

vise.log(TAG .. "ready (v4): watching the sky; season " .. SEASONS[season] .. (if season_pick == 1 then " (auto)" else " (chosen)"))
