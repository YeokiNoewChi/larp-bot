-- tracker_hack.luau  (VISE Luau script, game build 1.0.2.1, single-player)
-- A phone app, "Larp Bot": a little green-shell hacking tool with a bot for a
-- mascot. Sit in a car that has a tracker, take out the phone, open the Larp
-- Bot tile and run the hack: win and the tracker is taken off the car, lose
-- and the tracker phones home.
--
-- Open: the "Larp Bot" tile on the phone's home screen (if missing, F7).
-- D-pad up / down moves, D-pad right or R1 runs, B or D-pad left goes back.
-- How it all plays (stakes, phone power, growth, hack car, the channel) is in
-- the README. This file is at VISE's size limit (262,144 bytes): new things
-- go in larp_ram_addon.luau, which this file asks through F.ram_call.
--
-- Drawn with VISE's UI kit in the game's own font (lib/ui_kit*.luau and
-- lib/ui_kit_atlas.png ship with VISE and must be in the scripts folder).
-- The tile's picture is tracker_hack/icon.png beside this file.

local Draw = require("ui_kit_draw")

-- Most functions live in this one table: a Luau script may hold 200 local
-- variables at most, and this one grew past that.
local F = {}

local TAG = "[tracker-hack] "
local OPEN_KEY = "F7"
local NO_HANDLE = string.rep("\0", 16)

-- ---------------------------------------------------------------- the car --

local function call(name: string, sig: string, ...: any): (boolean, any)
	return pcall(vise.native.call, name, sig, ...)
end

--TRACKER-BEGIN
-- A tracker is a mod item in the car's "tracker" slot; the game's own Pay 'n'
-- Spray reads the slot and removes that item, and so does this.
local SLOT_TRACKER = 0x8C570222 -- joaat("tracker")
local KINDS: { [number]: string } = {
	[0xBCD8A25F] = "advanced",
	[0x3A402C7E] = "standard",
	[0x6CFDDD3E] = "military",
	[0x499DEBEC] = "aircraft",
}
local ADVANCED = 0xBCD8A25F

-- The item in the tracker slot as an unsigned hash, or nil for none.
function F.tracker_item(veh: any): number?
	local ok, exists = call("ENTITY::DOES_ENTITY_EXIST", "h->b", veh)
	if not ok or exists ~= true then
		return nil
	end
	local ok2, item = call("VEHICLE::_GET_CURRENT_MOD_ITEM_IN_SLOT_ON_VEHICLE", "h,u32->i32", veh, SLOT_TRACKER)
	if not ok2 or type(item) ~= "number" then
		return nil
	end
	item = bit32.band(item, 0xFFFFFFFF)
	if item == 0 or item == 0xFFFFFFFF then
		return nil
	end
	return item
end

-- Which tracker the car has (a short name), or nil for none.
function F.tracker_on(veh: any): string?
	local item = F.tracker_item(veh)
	if item == nil then
		return nil
	end
	return KINDS[item] or string.format("unknown %08X", item)
end

-- Asks the game to take the tracker off. The game records the request and
-- acts on it a little later, so the caller checks the slot again afterwards.
function F.tracker_remove(veh: any): (boolean, string)
	local item = F.tracker_item(veh)
	if item == nil then
		return true, "no tracker fitted"
	end
	local ok, err = call("VEHICLE::_REMOVE_MOD_ITEM_FROM_VEHICLE", "h,u32->", veh, item)
	if not ok then
		return false, "remove call failed: " .. tostring(err)
	end
	return true, string.format("asked to remove %s (%08X)", KINDS[item] or "unknown", item)
end

-- For trying the mod out: fits an advanced tracker to the car you are in.
function F.tracker_fit_for_test(veh: any): (boolean, string)
	local ok, err = call("VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE", "h,u32->", veh, ADVANCED)
	if not ok then
		return false, "add call failed: " .. tostring(err)
	end
	return F.tracker_item(veh) == ADVANCED, "slot now: " .. tostring(F.tracker_on(veh))
end
--TRACKER-END

function F.current_vehicle(): any?
	if not vise.native.available() then
		return nil
	end
	local ok, ped = call("PLAYER::PLAYER_PED_ID", "->h")
	if not ok or ped == NO_HANDLE then
		return nil
	end
	local ok2, veh = call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", ped, false)
	if not ok2 or veh == nil or veh == NO_HANDLE then
		return nil
	end
	return veh
end

-- ------------------------------------------------------------------ input --
-- A press is taken from the keyboard, from the pad as VISE reads it, and from
-- the game's own menu actions (so any controller the game accepts works).

local GAME_ACTIONS: { [string]: { number } } = {
	up = { 0x911CB09E, 0x0DC15ADD, 0x6319DB71 },
	down = { 0x4403F97F, 0xB1DA5574, 0x05CA7C52 },
	left = { 0xAD7FCC5B, 0x1AF81D9E, 0xA65EBAB4 },
	right = { 0x65F9EC5B, 0x82A9B758, 0xDEB34313 },
	accept = { 0x43DBF61F, 0x37933367, 0xC7B5340A },
	back = { 0x308588E6, 0x22A3B800, 0x156F7119 },
	act = { 0x110AD1D2, 0x91E9231C, 0x17BEC168 }, -- R1 / RB: turn, try (the phone leaves it alone)
}
local KEYS = { up = "UP", down = "DOWN", left = "LEFT", right = "RIGHT", accept = "ENTER", back = "BACKSPACE", act = "SPACE" }
local PADS = { up = "DPAD_UP", down = "DPAD_DOWN", left = "DPAD_LEFT", right = "DPAD_RIGHT", accept = "A", back = "B", act = "RB" }
local game_was: { [string]: boolean } = {}
local hit: { [string]: boolean } = {}
local seen_from: { [string]: boolean } = {}

function F.note_source(src: string)
	if not seen_from[src] then
		seen_from[src] = true
		vise.log("[tracker-hack] input seen from: " .. src)
	end
end

local hold_reading = false -- set by the tick while the phone's own screen is held still

-- Once a tick, before any game action is switched off.
F.mute = 0.0 -- seconds the script's own back press and the phone's page change are not taken as the player's

function F.read_input()
	for name, hashes in pairs(GAME_ACTIONS) do
		local down = false
		for _, h in ipairs(hashes) do
			local ok, r = pcall(vise.native.call, "PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, h)
			if ok and r == true then
				down = true
				break
			end
		end
		if not down and hold_reading then
			-- the action is switched off for the game: these two may still see it
			for _, h in ipairs(hashes) do
				local ok, v = pcall(vise.native.call, "PAD::GET_CONTROL_UNBOUND_NORMAL", "i32,u32->f32", 0, h)
				if ok and type(v) == "number" and v > 0.5 then
					down = true
					break
				end
				local ok2, v2 = pcall(vise.native.call, "PAD::GET_CONTROL_NORMAL", "i32,u32->f32", 0, h)
				if ok2 and type(v2) == "number" and v2 > 0.5 then
					down = true
					break
				end
			end
		end
		local fresh = down and not game_was[name]
		game_was[name] = down
		local key = vise.input.just_pressed(KEYS[name])
		local okp, pad = pcall(vise.input.pad_just_pressed, PADS[name])
		pad = okp and pad == true
		if key then
			F.note_source("keyboard")
		elseif pad then
			F.note_source("pad (VISE)")
		elseif fresh then
			F.note_source("the game's own controls")
		end
		hit[name] = key or pad or fresh
		if F.mute > 0 and name == "back" then
			hit[name] = false -- the script's own press of back, meant for the game
		end
	end
end

--LAW-BEGIN
-- Police response to a failed hack, with the calls the game's own scripts use.
-- Level 1: a wanted level and nothing else, so the star stays the "suspect
-- unknown" kind until a cop actually sees you. Level 3 with described: the
-- incident is reported at once, you count as spotted, and the law is told
-- what you look like.
local LAW_FACTION = 0x11CA4541 -- joaat("law")

-- The game takes a moment to open its incident after a wanted level is set
-- (asked for at once, there is none yet), so the report and the description
-- go out a second later, from the tick.
local law_report_in = 0.0
local law_report_level = 0
-- The first failure is to be a plain star: nobody saw the player. For a few
-- seconds after it is set, any description the law has is taken back and
-- witnesses of the player are dropped.
local law_plain_in = 0.0
local law_plain_left = 0

function F.law_known(ped): string
	-- What the law holds on the player: 3 = recognised, 1 = not.
	local oki, live = call("LAW::IS_LAW_INCIDENT_ACTIVE", "h,i32,b->b", ped, 0, false)
	local act = oki and live == true
	local out = {}
	local sig = "h,u32,b,b,b,b->i32"
	local ok1, v1 = call("LAW::_GET_RECOGNITION_STATE_FOR_PED_APPEARANCE", sig, ped, LAW_FACTION, act, false, false, false)
	local ok2, v2 = call("LAW::_GET_RECOGNITION_STATE_FOR_PED_IDENTITY", sig, ped, LAW_FACTION, act, false, false, false)
	local ok3, v3 = call("LAW::_GET_RECOGNITION_STATE_FOR_PED_VEHICLE", sig, ped, LAW_FACTION, act, false, false, false)
	table.insert(out, "appearance " .. tostring(if ok1 then v1 else "n/a"))
	table.insert(out, "identity " .. tostring(if ok2 then v2 else "n/a"))
	table.insert(out, "vehicle " .. tostring(if ok3 then v3 else "n/a"))
	local okw, wit = call("LAW::ARE_WITNESSES_ACTIVE", "h->b", ped)
	table.insert(out, "witnesses " .. tostring(if okw then wit else "n/a"))
	return table.concat(out, ", ")
end

local law_plain_first = ""

-- Found in play 2026-12-17: clearing the ped's law jurisdiction turns the
-- clothes and face marks off and leaves the star. The car mark is kept on
-- the wanted record itself (a description of the car the player sits in);
-- record wipes, hiding the car from the law before the star, and taking the
-- star off and on all left it, so nothing is done about it here.
function F.law_plain(last: boolean)
	local ok, ped = call("PLAYER::PLAYER_PED_ID", "->h")
	if not ok or ped == NO_HANDLE then
		return
	end
	if law_plain_first == "" then
		law_plain_first = F.law_known(ped)
	end
	call("LAW::_ABSOLVE_PED_FROM_WITNESSES", "h,u32,b->", ped, 0, true)
	-- The radio call that reads out what the suspect looks like.
	call("AUDIO::CANCEL_ALL_POLICE_REPORTS", "->")
	call("LAW::_CLEAR_PED_LAW_JURISDICTION", "h,u32->", ped, LAW_FACTION)
	call("LAW::_CLEAR_PED_LAW_JURISDICTION", "h,u32->", ped, 0)
	local okw, now = call("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", ped)
	if okw and type(now) == "number" and now < 1 then
		call("PLAYER::SET_PLAYER_WANTED_LEVEL", "h,i32->", ped, 1)
		vise.log("[tracker-hack] plain star: the star had gone, set again")
	end
	if last then
		vise.log("[tracker-hack] plain star: the law knew (" .. law_plain_first .. ") at the start, (" .. F.law_known(ped) .. ") at the end, wanted level " .. tostring(now))
		law_plain_first = ""
	end
end

function F.law_describe(): string
	local ok, ped = call("PLAYER::PLAYER_PED_ID", "->h")
	if not ok or ped == NO_HANDLE then
		return "no player ped"
	end
	local notes = {}
	local okw, now = call("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", ped)
	if okw and type(now) == "number" and now < law_report_level then
		call("PLAYER::SET_PLAYER_WANTED_LEVEL", "h,i32->", ped, law_report_level)
		table.insert(notes, "was at " .. now .. ", set to " .. law_report_level .. " again")
	end
	local oki, inc = call("LAW::_GET_WANTED_INCIDENT_FOR_PED", "h,i32,b->i32", ped, 0, false)
	if oki and type(inc) == "number" and inc ~= 0 then
		local okr = call("LAW::_IMMEDIATELY_REPORT_INCIDENT", "i32->", inc)
		table.insert(notes, "incident " .. inc .. (if okr then " reported" else " report failed"))
	else
		table.insert(notes, "no incident (" .. tostring(inc) .. ")")
	end
	local okp = call("PLAYER::REPORT_POLICE_SPOTTED_PLAYER", "h,i32->", ped, 0)
	local okd = call("LAW::_SET_RECOGNITION_FOR_PED", "h,u32,h,b,b->", ped, LAW_FACTION, ped, true, true)
	table.insert(notes, "spotted " .. tostring(okp) .. ", description " .. tostring(okd))
	return table.concat(notes, "; ")
end

function F.alert_police(level: number, described: boolean): string
	local ok, ped = call("PLAYER::PLAYER_PED_ID", "->h")
	if not ok or ped == NO_HANDLE then
		return "no player ped"
	end
	local notes = {}
	local okw, now = call("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", ped)
	if okw and type(now) == "number" and now >= level then
		table.insert(notes, "already at " .. now .. " stars")
	else
		local oks, err = call("PLAYER::SET_PLAYER_WANTED_LEVEL", "h,i32->", ped, level)
		table.insert(notes, if oks then level .. " star set" else "set failed: " .. tostring(err))
		if not described then
			-- only a star this script set is kept plain: stars the player
			-- already had keep their description
			law_plain_in, law_plain_left = 0.1, 30
		end
	end
	if described then
		law_plain_left = 0
		law_report_in = 1.0
		law_report_level = level
		table.insert(notes, "report and description follow in 1 s")
	end
	return table.concat(notes, "; ")
end
--LAW-END

-- ----------------------------------------------------------------- memory --
-- Each car is remembered while the game runs; the totals are kept for good.

type CarRecord = { fails: number, hacked: boolean, keyed: boolean? }
local cars: { [any]: CarRecord } = {}

function F.car_record(veh: any): CarRecord
	local r = cars[veh]
	if r == nil then
		r = { fails = 0, hacked = false }
		cars[veh] = r
	end
	return r
end

function F.stored(key: string): number
	local ok, v = pcall(vise.storage.get, key)
	return if ok and type(v) == "number" then v else 0
end

local total_kills = F.stored("kills")
local total_fails = F.stored("fails")

-- What each kind of tracker asks of the player: blocks to eat, seconds allowed.
local TOUGH: { [string]: { need: number, time: number } } = {
	standard = { need = 6, time = 45 },
	advanced = { need = 8, time = 45 },
	aircraft = { need = 9, time = 45 },
	military = { need = 10, time = 40 },
}

-- The phone's processor and memory, as parts of a hundred, for the game day.
-- A brute force drains both; a new game day brings them back. While either
-- is low the hack is harder: more blocks in the snake, a second game after
-- it, a slower console at the end, and no brute force.
local LOW = 50
local DRAINED = 25
local cpu = 100
local ram = 100
local res_day = F.stored("res_day")
if res_day ~= 0 then
	local ok, c = pcall(vise.storage.get, "cpu")
	local ok2, r = pcall(vise.storage.get, "ram")
	cpu = if ok and type(c) == "number" then c else 100
	ram = if ok2 and type(r) == "number" then r else 100
end

-- The bot grows with use. Every service at a tech shop is counted; from the
-- tenth the processor and the memory hold 125, from the fifteenth 150, from
-- the twentieth 200. Full power is F.cap() from here on, not 100.
F.GROW_TEST = 0 -- services counted on top of the real ones, to try the grown bot early; 0 for normal play
F.visits = F.stored("shop_visits") + F.GROW_TEST
F.GROW = { { 20, 200 }, { 15, 150 }, { 10, 125 } }

function F.cap(): number
	for _, g in ipairs(F.GROW) do
		if F.visits >= g[1] then
			return g[2]
		end
	end
	return 100
end

function F.full(): boolean
	return cpu >= F.cap() and ram >= F.cap()
end

if F.GROW_TEST > 0 or res_day == 0 then
	cpu, ram = F.cap(), F.cap() -- a first run, or trying the grown bot: start full
end
cpu, ram = math.clamp(cpu, 0, F.cap()), math.clamp(ram, 0, F.cap()) -- what was stored may be from another maximum

function F.game_day(): number
	local oy, y = call("CLOCK::GET_CLOCK_YEAR", "->i32")
	local om, m = call("CLOCK::GET_CLOCK_MONTH", "->i32")
	local od, d = call("CLOCK::GET_CLOCK_DAY_OF_MONTH", "->i32")
	if oy and om and od and type(y) == "number" and type(m) == "number" and type(d) == "number" then
		return y * 10000 + (m + 1) * 100 + d
	end
	return -1
end

function F.res_save()
	pcall(vise.storage.set, "res_day", res_day)
	pcall(vise.storage.set, "cpu", cpu)
	pcall(vise.storage.set, "ram", ram)
end

-- A new game day: full power again.
function F.res_refresh()
	local d = F.game_day()
	if d >= 0 and d ~= res_day then
		local cap = F.cap()
		if res_day ~= 0 and (cpu < cap or ram < cap) then
			vise.log(string.format("%snew game day %d: processor and memory back to %d (were %d and %d)", TAG, d, cap, cpu, ram))
		end
		res_day, cpu, ram = d, cap, cap
		F.res_save()
	end
end

function F.low_power(): boolean
	return cpu < LOW or ram < LOW
end

function F.blocks_for(kind: string): number
	local t = TOUGH[kind] or TOUGH.advanced
	return t.need + (if F.low_power() then 3 else 0)
end

-- The phone's connection. Bars come from how far the player is from the
-- nearest mast: the city's masts reach far and give four bars, the small
-- towns' give three at best, open country one. Fewer bars is a slower link:
-- the consoles, the brute force and the lock-on in the games all take longer.
-- (Places from the VISE bundle's Leonida tour example.)
local TOWERS: { { any } } = {
	{ -1102, 790, "VICE CITY", true }, { -488, 1252, "VICE CITY", true }, { -17, -905, "DOWNTOWN", true }, { 123, -1632, "VICE BEACH", true },
	{ -2276, -5709, "VICE KEYS", false }, { -998, -5725, "VICE KEYS", false }, { -3067, -3686, "SOUTH COAST", false },
	{ -6374, 3844, "PORT GELLHORN", false },
}
local net = { bars = 4, name = "VICE CITY", x = 0.0, y = 0.0 }
local LINK = { 1.8, 1.4, 1.15, 1.0 }
-- what the phone calls its link at each number of bars: the city's masts give 5G UC
F.NET_GEN = { [0] = "no service", "E", "LTE", "5G", "5G UC" }

-- Overclock: everything runs twice as fast and gives twice as much, and
-- everything that costs processor and memory costs twice as much. (The two
-- flat prices, brute force and hack car, stay as they are.)
function F.oc(): boolean
	return F.set ~= nil and F.set.val.oc == 2
end

function F.link_mult(): number
	return (LINK[net.bars] or 1.0) * (if F.oc() then 0.5 else 1.0)
end

function F.net_refresh()
	local ok, ped = call("PLAYER::PLAYER_PED_ID", "->h")
	if not ok or ped == NO_HANDLE then
		return
	end
	local okc, px, py = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, false)
	if not okc or type(px) ~= "number" or type(py) ~= "number" then
		return
	end
	local best, best_name, bars = math.huge, "", 1
	for _, t in ipairs(TOWERS) do
		local d = math.sqrt((px - t[1]) ^ 2 + (py - t[2]) ^ 2)
		local b = 1
		if t[4] then
			b = if d < 1200 then 4 elseif d < 2200 then 3 elseif d < 3500 then 2 else 1
		else
			b = if d < 500 then 3 elseif d < 1200 then 2 else 1
		end
		bars = math.max(bars, b)
		if d < best then
			best, best_name = d, t[3]
		end
	end
	local name = if best < 3500 then best_name else "RURAL LEONIDA"
	if bars ~= net.bars or name ~= net.name then
		vise.log(string.format("%ssignal: %d of 4 bars (" .. tostring(F.NET_GEN[bars]) .. "), %s (at %d, %d; nearest mast %d m)", TAG, bars, name, math.floor(px), math.floor(py), math.floor(best)))
	end
	net.bars, net.name, net.x, net.y = bars, name, px, py
end

-- R1 is the action button of the newer games. It is trusted once a press of
-- it has been seen (kept between sessions); until then those games are left out.
local r1_ok = F.stored("r1_ok") == 1


-- ------------------------------------------------------------------ snake --

local COLS = 14
local ROWS = 18
local STEP_START = 0.15
local STEP_MIN = 0.10

type Cell = { x: number, y: number }
local snake: { Cell } = {}
local dir_x, dir_y = 1, 0
local want_x, want_y = 1, 0
local food: Cell = { x = 0, y = 0 }
local eaten = 0
local need = 8
local time_limit = 45.0
local time_left = 45.0
local step_in = 0.0
local game: "idle" | "play" | "won" | "lost" = "idle"
local lost_why = ""







-- -------------------------------------------------------------------- app --

local visible = false
local presses = 0 -- presses read while the app is up (logged when it closes)
local screen: string = "home" -- home, boot, locked, result, or a game: snake sync math wave route crack
-- The app starts like a shell: some seconds of console lines filling the
-- display, then the menu. No button skips it.
local BOOT_SECONDS = 4.0 -- set anew at each start, by the memory that is free
local BOOT_LINE_EVERY = 0.085
local BOOT_SHOWN = 11
local boot_t = 0.0
local boot_lines: { string } = {}
local blink = 0.0
local anim_t = 0.0
local ticker = ""
local ticker_in = 0.0

function F.hx(n: number): string
	local out = ""
	for _ = 1, n do
		out ..= string.format("%X", math.random(0, 15))
	end
	return out
end

-- What the shells print: about 150 commands of every length, with the
-- numbers made up anew each time ({h4} four hex digits, {ip} an address...).
local SHELL = {
	"ls -la", "pwd", "whoami", "id", "uname -a", "uptime", "sync", "dmesg | tail", "ps aux", "top -bn1",
	"free -m", "df -h", "lsusb", "lspci", "lsmod", "ifconfig can0 up", "ip link set can0 up", "ip a", "arp -a", "route -n",
	"netstat -tulpn", "ss -lnt", "env", "history -c", "date -u", "w", "last", "su -", "sudo -i", "clear",
	"cat /proc/tracker", "cat /etc/shadow", "kill -9 trackerd", "killall gpsd", "mount /dev/can0 rw", "umount /mnt/ecu",
	"chmod +x ./larpbot", "chown root ./payload", "insmod can_raw.ko", "rmmod tracker", "modprobe vcan", "candump can0",
	"cansend can0 {h3}#{h8}", "cangen can0 -g 4", "probe ecu 0x{h4}", "handshake {h2}:{h2}:{h2}", "dump keys [{k}/64]",
	"inject payload.bin", "spoof gps uplink", "decrypt blk {h4} OK", "open socket :{p}", "patch fw v{v}", "scan bus 500k ...",
	"tx {h4} rx {h4}", "sig {h8}", "ssh root@{ip}", "ping -c1 {ip}", "nc -lvp {p}", "nc {ip} {p}", "nmap -sS {ip}",
	"curl -s {ip}/fw", "wget -q {ip}/k.bin", "scp k.bin root@{ip}:", "telnet {ip} 23", "tcpdump -i can0", "iptables -F",
	"echo 1 > /proc/spoof", "echo 0 > /sys/gps/tx", "dd if=/dev/ecu of=fw", "dd if=/dev/zero of=log", "xxd fw.bin | head",
	"strings fw.bin", "md5sum fw.bin", "sha256sum k.bin", "openssl enc -d -aes", "base64 -d key.b64", "gzip -d fw.gz",
	"tar xf tools.tar", "make -j8 exploit", "gcc -O2 crack.c", "./crack --seed {h4}", "./fuzz can0 {h2}", "./replay cap{n}.log",
	"./sniff --bus 2", "./keygen {h8}", "./unlock --vin {h6}", "python3 uds.py", "grep -r gps /etc", "sed -i s/on/off/ cfg",
	"find / -name '*.key'", "rm -rf /var/log/gps", "rm /tmp/.trace", "shred -u trace.log", "touch /tmp/.ok", "ln -s /dev/can0 c0",
	"stty -F /dev/ttyS0", "minicom -D ttyUSB0", "screen /dev/ttyS1", "at+cgps=0", "at+creg?", "at+csq",
	"uds 0x27 seed {h4}", "uds 0x27 key {h4}", "uds 0x10 03 OK", "uds 0x3E keepalive", "uds 0x2E wr {h4}", "uds 0x31 erase",
	"uds 0x34 dl {h6}", "uds 0x36 blk {n}", "uds 0x37 exit", "obd pid 0x{h2}", "vin {h8}{h8}", "imei 35{h6}", "imsi 310{h6}",
	"apn leonida.net", "cell {n} lac {h4}", "rssi -{r} dBm", "sat {s}/12 lock", "nmea $GPGGA,{h4}", "gps fix lost",
	"gps spoof +{n}m", "5g uc attach OK", "nr detach", "sms drop {h4}", "heartbeat blocked", "beacon muted", "relay up",
	"relay hop {n}", "tor circuit {h4}", "vpn tun0 up", "dns leak: none", "mac {h2}:{h2}:{h2}:{h2}", "arp spoof {ip}",
	"mitm on can0", "bus load {k}%", "frame {h3} dlc 8", "frame {h3} drop", "crc {h4} ok", "crc {h4} bad", "seed {h8}",
	"key {h8}", "nonce {h6}", "iv {h8}", "aes round {k}", "rsa p {h6}", "xor {h2} {h2}", "rol {h2}", "brute {h4}..{h4}",
	"dict {n}k words", "rainbow tbl {n}", "hashcat -m {n}", "john --wordlist", "pid {p} attached", "ptrace ok",
	"heap spray {h4}", "rop chain {k}", "nop sled {n}", "shellcode {n}b", "stack {h8}", "ret2libc ok", "aslr off", "nx bypass",
	"canary {h4}", "uid=0(root)", "priv esc ok", "passwd -d root", "useradd bot", "crontab -r", "systemctl stop gpsd",
	"service tracker stop", "journalctl --vacuum", "logrotate -f", "watchdog off", "thermal {t}C", "fan {p} rpm", "volt 12.{k}",
	"mem {n}M free", "swap on", "cache flush", "tlb flush", "irq {k} masked", "dma ok", "i2c 0x{h2} ack", "spi rd {h4}",
	"jtag idcode {h8}", "swd halt", "flash erase {h4}", "flash wr {h4}", "flash verify ok", "eeprom rd {h2}", "bootrom dump",
	"reboot -f ecu", "leonida-net: relay up", "ifruit: sandbox off", "larpbot: leaf ok",
}

function F.shell_token(name: string): string
	if name == "h2" then return F.hx(2)
	elseif name == "h3" then return F.hx(3)
	elseif name == "h4" then return F.hx(4)
	elseif name == "h6" then return F.hx(6)
	elseif name == "h8" then return F.hx(8)
	elseif name == "n" then return tostring(math.random(0, 255))
	elseif name == "k" then return tostring(math.random(1, 64))
	elseif name == "p" then return tostring(math.random(1024, 65535))
	elseif name == "r" then return tostring(math.random(40, 110))
	elseif name == "s" then return tostring(math.random(0, 12))
	elseif name == "t" then return tostring(math.random(35, 95))
	elseif name == "v" then return string.format("%d.%d.%d", math.random(1, 9), math.random(0, 9), math.random(0, 99))
	elseif name == "ip" then return string.format("10.%d.%d.%d", math.random(0, 255), math.random(0, 255), math.random(1, 254))
	end
	return "{" .. name .. "}"
end

function F.shell_line(): string
	local line = string.gsub(SHELL[math.random(1, #SHELL)], "{(%w+)}", F.shell_token)
	return line
end

-- The start-up shell is as long as the memory is short: 4 seconds with all of
-- it free, 10 seconds at a quarter (what a brute force leaves) or less. With
-- the processor and the memory both at 100 it is a quick 2 seconds.
-- what a start-up is seen to load or launch (two or three each time)
F.BOOT_LOADS = {
	"load script: sniff.lua", "load script: vpn_hop.sh", "load script: can_fuzz.py", "load script: plates.db", "launch: larpd",
	"launch: police_scanner", "launch: ai core", "launch: leaf_proxy", "load model: larp-6.0.bin", "start service: stream.d",
	"insmod can_raw.ko", "import keys: 4096 bit", "launch: mast_hop", "load script: ghost_sim.sh",
}

-- The tree bot keeps a garden along the loading bar. At every start-up it
-- walks ahead of the bar, plants a seed, and what it planted before grows a
-- stage (seed, sprout, sapling, tree). The more that has grown, the less
-- shell code the start-up has to load and the sooner it is at 100%. A full
-- tree also shades the chips: the ai's answers cost less. Kept in the script
-- only, so a new game session starts from bare ground.
local C_LEAF = { 120, 210, 96, 1 } -- declared here: F.draw_plant below is its first user (until v105 it came later and the plants drew white)
F.tree = { boots = 0, plants = {} :: { any }, growth = 0, grown = false }
F.TREE_SPOTS = { 0.78, 0.5, 0.28, 0.64, 0.14 }

-- One plant at growth g (0 a seed, 1 a sprout, 2 a sapling, 3 a tree), its foot at px, by.
function F.draw_plant(px: number, by: number, u: number, g: number, sw: number)
	local bark = { 92, 66, 40, 1 }
	if g < 0.05 then
		Draw.rect(px, by - u * 0.9, u * 1.2, u * 0.9, bark)
	elseif g < 2 then
		local hgt = u * (1 + g * 2.2)
		Draw.rect(px + u * 0.4, by - hgt, u * 0.4, hgt, C_LEAF)
		Draw.rect(px - u * 0.9 + sw, by - hgt - u * 0.5, u * 1.4, u * 0.7, C_LEAF)
		if g >= 0.6 then
			Draw.rect(px + u * 0.7 + sw, by - hgt * 0.7, u * 1.4, u * 0.7, C_LEAF)
		end
	else
		local k = math.min(1, g - 2)
		local th = u * (5 + 2 * k)
		Draw.rect(px, by - th, u * 1.2, th, bark)
		Draw.rect(px - u * (1.6 + 1.4 * k) + sw, by - th - u * (1.6 + k), u * (4.4 + 2.8 * k), u * (1.8 + 0.8 * k), C_LEAF)
		Draw.rect(px - u * (0.9 + 1.1 * k) + sw * 0.6, by - th - u * (3.0 + 1.6 * k), u * (3.0 + 2.2 * k), u * (1.5 + 0.5 * k), C_LEAF)
		if k > 0.5 then
			Draw.rect(px - u * 4 + sw, by - th + u * 0.6, u * 3.0, u * 1.4, { 86, 170, 78, 1 })
		end
	end
end

function F.boot_start()
	F.res_refresh()
	local fresh = F.full()
	BOOT_SECONDS = if fresh then 2.0 else 4 + 6 * math.clamp((100 - ram) / 75, 0, 1)
	if F.set ~= nil and F.set.val.eco == 2 then
		BOOT_SECONDS *= 1.5 -- low power mode: a slower start
	end
	if F.oc() then
		BOOT_SECONDS *= 0.5
	end
	-- the wizard: one start-up in two it casts haste and the whole load is over in three and a half seconds
	F.boot_spell = false
	F.ram_poll()
	local skin = F.opt("skin")
	local note: any = nil
	if skin > 3 then
		local r = F.ram_call("boot", skin - 3, BOOT_SECONDS, math.min(cpu, ram) > DRAINED)
		if type(r) == "table" then
			BOOT_SECONDS, note = r[1], r[2]
		end
	end
	if skin == 2 and BOOT_SECONDS > 3.6 and math.min(cpu, ram) > DRAINED and math.random() < 0.5 then
		F.boot_spell = true
		BOOT_SECONDS = 3.5
	end
	F.tree.planting = false
	if skin == 3 then
		local tr = F.tree
		tr.boots += 1
		-- what stands grows a stage; then one more seed, while there is ground left
		local growth = 0
		tr.grown = false
		for _, pl in ipairs(tr.plants) do
			pl.from = pl.stage
			pl.stage = math.min(3, pl.stage + 1)
			pl.fresh = false
			growth += pl.stage
			if pl.stage >= 3 then
				tr.grown = true
			end
		end
		if #tr.plants < #F.TREE_SPOTS and math.min(cpu, ram) > DRAINED then
			table.insert(tr.plants, { spot = F.TREE_SPOTS[#tr.plants + 1], stage = 0, from = 0, fresh = true })
			tr.planting = true
		end
		tr.growth = growth
		-- every stage of growth takes 7% off the load, down to under half
		BOOT_SECONDS *= math.max(0.45, 1 - 0.07 * growth)
	end
	boot_t = 0
	F.boot_look = math.random(0, 329) -- which of its looks the bot wears for this start-up
	boot_lines = { "ifruit shell v6.0", "login: root", string.format("mem %d%% free", math.floor(ram)) }
	if fresh then
		table.insert(boot_lines, "chips cool: fast boot")
	end
	for _ = 1, math.ceil(BOOT_SECONDS / BOOT_LINE_EVERY) do
		table.insert(boot_lines, F.shell_line())
	end
	boot_lines[#boot_lines] = "./larpbot --run"
	if F.boot_spell then
		table.insert(boot_lines, math.min(4, #boot_lines), "wizard: cast haste.sh --all")
	elseif skin == 3 then
		local tr = F.tree
		table.insert(boot_lines, math.min(4, #boot_lines), if tr.growth == 0 then "garden: first seed going in"
			else string.format("garden: %d plants, load -%d%%", #tr.plants, math.floor((1 - math.max(0.45, 1 - 0.07 * tr.growth)) * 100)))
	elseif note then
		table.insert(boot_lines, math.min(4, #boot_lines), note)
	end
	-- a few lines of the last session's channel, read back late in the start-up
	local chat = F.CHATS[math.random(1, #F.CHATS)]
	local at = math.floor(BOOT_SECONDS * 0.55 / BOOT_LINE_EVERY)
	if chat ~= nil and at >= 4 and at + 4 < #boot_lines then
		local stems = { "n0va", "lb_", "gh0stpkt", "leaf_", "r00tkid" }
		local who = stems[math.random(1, #stems)] .. tostring(math.random(11, 99))
		boot_lines[at] = "tail chat.log"
		for k = 1, math.min(3, #chat.lines) do
			local l = string.gsub(chat.lines[k], "{u}", who)
			l = string.gsub(l, "{a}", "leonida")
			l = string.gsub(l, "{h}", F.hx(4))
			boot_lines[at + k] = l
		end
	end
	-- two or three of the lines load a script or launch something, and take their time
	F.boot_slow = {}
	for _ = 1, math.random(2, 3) do
		local i = math.random(5, math.max(5, #boot_lines - 2))
		local l = boot_lines[i]
		local c1 = if l ~= nil then string.sub(l, 1, 1) else "<"
		if c1 ~= "<" and c1 ~= "*" and c1 ~= "!" and l ~= "tail chat.log" and string.sub(l, 1, 8) ~= "larpbot:" and string.sub(l, 1, 4) ~= "worm" then
			boot_lines[i] = F.BOOT_LOADS[math.random(1, #F.BOOT_LOADS)]
			F.boot_slow[i] = true
		end
	end
	-- the pace: most lines at a walk, some in a burst, the loads slow; together they fill the start-up
	local wt, sum = {}, 0.0
	for i = 1, #boot_lines do
		local v = if F.boot_slow[i] then 7 elseif math.random() < 0.3 then 0.3 else 1
		wt[i] = v
		sum += v
	end
	F.boot_at = {}
	local acc = 0.0
	for i = 1, #boot_lines do
		F.boot_at[i] = acc / sum * BOOT_SECONDS * 0.96
		acc += wt[i]
	end
	vise.log(string.format("%sstart-up shell: %.1f s with %d%% of the memory free", TAG, BOOT_SECONDS, math.floor(ram)))
end
-- After a second failed try the phone overheats and the app is shut out for a
-- while: the processor (the app opens only to a cooling screen) or the memory
-- (the app crashes back to the home screen a moment after it opens).
local LOCK_SECONDS = 180
local lock_left = 0.0
local lock_kind: "CPU" | "RAM" | "FMT" = "CPU" -- FMT: the reformat the player asked for
local lock_total = LOCK_SECONDS
-- AI reformat: the player's own choice. The app is shut for five minutes while
-- the memory is reformatted and the chips cool; opened in that time it shows
-- the work going on. At the end the processor and memory are back to full.
local FORMAT_SECONDS = 300
local fmt_buf: { Line } = {}
local crash_in = 0.0
local surface_release: () -> () -- set further down, with the rest of the display code
-- What a hack ends in is a console: lines typed out one after another, then
-- the app closes by itself. c names a colour of the drawing section.
type Line = { s: string, c: string, big: boolean? }
local con: { Line } = {}
local con_t = 0.0
local con_every = 0.3
local con_hold = 2.5
local con_good = false
-- True while a failure's console is shown with the phone already put away:
-- it is then drawn over the screen where the phone was.
local off_phone = false
local selected = 1
local target: any? = nil -- the car being hacked
local target_kind = ""
local home_note = "" -- one line under the rows
local phone_tile: number? = nil
local icon_key: string? = nil
local open_for = 0.0
local with_phone = false
local tile_try_in = 0.0
local said: { [string]: boolean } = {}

function F.say_once(what: string, text: string)
	if not said[what] then
		said[what] = true
		vise.log(TAG .. text)
	end
end

-- A removal that has been asked for and is being watched.
local pending: { veh: any, t: number, again: number }? = nil

function F.L(s: string, c: string, big: boolean?): Line
	return { s = s, c = c, big = big }
end

function F.show_console(good: boolean, lines: { Line }, every: number, hold: number)
	screen = "result"
	con, con_t, con_every, con_hold, con_good = lines, 0, every, hold, good
end

-- Puts the phone away the way the game's own scripts do it.
function F.phone_down()
	local ok, ped = call("PLAYER::PLAYER_PED_ID", "->h")
	if not ok or ped == NO_HANDLE then
		return
	end
	local okr, running = call("PED::IS_PED_RUNNING_MOBILE_PHONE_TASK", "h,b->b", ped, false)
	if okr and running == false then
		vise.log(TAG .. "phone down: the player is not holding the phone")
		return
	end
	local oks, err = call("MOBILE::_SET_MOBILE_PHONE_STATE_FOR_PED", "h,i32->", ped, 5)
	vise.log(TAG .. "phone down: " .. (if oks then "asked (state 5)" else "call failed: " .. tostring(err)))
end

function F.hack_won()
	local veh = F.current_vehicle()
	if veh == nil or veh ~= target then
		F.show_console(false, { F.L("!! LINK LOST", "red", true), F.L("> you left the vehicle", "white"), F.L("# connection closing...", "pink") }, 0.3, 2.5)
		vise.log(TAG .. "won, but the player is no longer in that car")
		return
	end
	local ok, how = F.tracker_remove(veh)
	vise.log(TAG .. "won: " .. how)
	if not ok then
		F.show_console(false, { F.L("!! HACK FAILED", "red", true), F.L("> the tracker did not answer", "white"), F.L("# connection closing...", "pink") }, 0.3, 2.5)
		return
	end
	F.car_record(veh).hacked = true
	total_kills += 1
	pcall(vise.storage.set, "kills", total_kills)
	local slow = F.low_power()
	F.show_console(true, {
		F.L(if slow then "> low power: slow link" else "> link stable", if slow then "orange" else "dim"),
		F.L("$ ./snake --payload    OK", "term"),
		F.L("$ kill -9 trackerd", "term"),
		F.L("[trackerd] signal 9: dead", "dim"),
		F.L("$ wipe /var/log/gps    OK", "term"),
		F.L("$ spoof uplink 0x" .. F.hx(4) .. "  OK", "term"),
		F.L("$ rm -rf /dev/tracker0", "term"),
		F.L("ACCESS GRANTED", "green", true),
		F.L("> " .. target_kind .. " tracker: DEAD", "white"),
		F.L("> this ride is off the grid", "white"),
		F.L("$ logout", "term"),
		F.L("# phone down", "pink"),
	}, (if slow then 0.6 else 0.26) * F.link_mult(), 1.3)
	if F.tracker_item(veh) ~= nil then
		pending = { veh = veh, t = 0.0, again = 1.0 }
	else
		vise.log(TAG .. "tracker slot is empty")
	end
end

function F.hack_failed(why: string)
	game = "idle"
	if F.job ~= nil then
		F.side_failed(why)
		return
	end
	local veh = target
	local rec = if veh ~= nil then F.car_record(veh) else { fails = 0, hacked = false }
	rec.fails += 1
	total_fails += 1
	pcall(vise.storage.set, "fails", total_fails)
	local heavy = rec.fails >= 2
	local law = F.alert_police(if heavy then 3 else 1, heavy)
	vise.log(string.format("%sfailed (%s), try %d on this car: %d of %d blocks; police: %s", TAG, why, rec.fails, eaten, need, law))
	if heavy then
		lock_left = LOCK_SECONDS
		lock_total = LOCK_SECONDS
		lock_kind = if math.random() < 0.5 then "CPU" else "RAM"
		vise.log(string.format("%s%s overheated: app shut out for %d s", TAG, lock_kind, LOCK_SECONDS))
		F.show_console(false, {
			F.L("!! TRACE COMPLETE", "red", true),
			F.L("> hack failed:", "white"),
			F.L("> " .. why, "white"),
			F.L("> description sent to units", "orange"),
			F.L("> wanted level: 3 stars", "orange"),
			F.L("!! " .. lock_kind .. " OVERHEATED", "red"),
			F.L(string.format("> hack tool locked %d:%02d", LOCK_SECONDS // 60, LOCK_SECONDS % 60), "white"),
			F.L("# connection closing...", "pink"),
		}, 0.3, 3.0)
	else
		F.show_console(false, {
			F.L("!! TRACE DETECTED", "red", true),
			F.L("> hack failed:", "white"),
			F.L("> " .. why, "white"),
			F.L("> tracker called it in", "white"),
			F.L("> police alerted: 1 star", "orange"),
			F.L("> fail again on this car:", "white"),
			F.L("> 3 stars + description", "orange"),
			F.L("# connection closing...", "pink"),
		}, 0.3, 3.0)
	end
end

function F.watch_pending(dt: number)
	local p = pending
	if p == nil then
		return
	end
	p.t += dt
	local item = F.tracker_item(p.veh)
	if item == nil then
		pending = nil
		vise.log(string.format("%stracker slot is empty %.1f s after the hack", TAG, p.t))
	elseif p.t >= 8.0 then
		pending = nil
		F.car_record(p.veh).hacked = false
		total_kills = math.max(0, total_kills - 1) -- it was counted when the removal was asked for
		pcall(vise.storage.set, "kills", total_kills)
		vise.log(string.format("%stracker still fitted after %.0f s (%08X)", TAG, p.t, item))
		if visible and screen ~= "home" and screen ~= "result" then
			home_note = "tracker still live: run it again" -- something else is on the screen: say it on the menu later
		elseif visible then
			F.show_console(false, { F.L("!! SIGNAL STILL LIVE", "red", true), F.L("> the tracker shrugged it off", "white"), F.L("> run the hack again", "white"),
				F.L("# connection closing...", "pink") }, 0.3, 2.5)
		end
	elseif p.t >= p.again then
		p.again += 2.0
		F.tracker_remove(p.veh)
	end
end

local ROWS_HOME = { "hack tracker", "brute force car", "ai reformat", "fit test tracker", "defrag memory", "find tech shop", "hack car" }
local ROWS_TERM = { "./hack --tracker", "sudo ./brute can0", "mkfs.ram --cool", "insmod tracker.ko", "defrag /dev/mem", "route --techshop", "./autohack" }

-- The second game, played after the snake while the phone is low on power:
-- a marker runs along a bar, A has to be pressed while it is in the window,
-- three times. Two presses outside it, or running out of time, fail the hack.




-- The third game: three equations, each with four answers to pick from. One
-- wrong pick is forgiven; a second, or the clock, fails the hack. The equation
-- is set the way a textbook prints it: a fraction with its bar, a raised power.
type Tok = { t: string, s: string?, n: string?, d: string?, e: string? }







-- WAVE: the carrier. Two waves on a scope; left / right change the frequency
-- of yours, up / down its height. Lay it on the target's and hold it there
-- until the lock fills, twice. The target hops if you take too long.
local WAVE_NEED = 2 -- two locks since 2026-12-17 (was three)
local wave = { f = 1, a = 1, tf = 2, ta = 2, lock = 0.0, done = 0, left = 45.0, phase = 0.0, hop = 0.0 }

function F.wave_next()
	local fmax, amax = 4 + wave.done * 2, 3 + wave.done
	for _ = 1, 50 do
		wave.tf, wave.ta = math.random(1, fmax), math.random(1, amax)
		if wave.tf ~= wave.f or wave.ta ~= wave.a then
			break
		end
	end
	wave.lock, wave.hop = 0, 9
end

function F.wave_start()
	screen = "wave"
	wave.f, wave.a, wave.done, wave.left, wave.phase = math.random(1, 4), math.random(1, 3), 0, 45, 0
	F.wave_next()
end

function F.wave_tick(dt: number): (string, string)
	wave.left -= dt
	wave.phase += dt * 2.2
	if hit.left then
		wave.f = math.max(1, wave.f - 1)
	elseif hit.right then
		wave.f = math.min(8, wave.f + 1)
	elseif hit.up then
		wave.a = math.min(5, wave.a + 1)
	elseif hit.down then
		wave.a = math.max(1, wave.a - 1)
	end
	if wave.f == wave.tf and wave.a == wave.ta then
		wave.lock += dt
		if wave.lock >= 0.9 * F.link_mult() then
			wave.done += 1
			if wave.done >= WAVE_NEED then
				return "won", ""
			end
			F.wave_next()
		end
	else
		wave.lock = 0
		wave.hop -= dt
		if wave.hop <= 0 then
			F.wave_next() -- the signal hops
		end
	end
	if wave.left <= 0 then
		return "lost", "carrier lost"
	end
	return "play", ""
end

-- ROUTE: a board of nodes, each a piece of line: straight, bend or tee. The
-- flow comes in at the top left and has to leave at the bottom right. The
-- d-pad moves the cursor, R1 turns the node under it. A way through always
-- exists: the board is built from one and then scrambled.
local RW, RH = 4, 5
local route = { m = {} :: { number }, lit = {} :: { boolean }, cx = 1, cy = 1, left = 50.0, solved = false, hold = 0.0 }
-- an opening: its bit, the step it leads to, the bit facing back (north 1, east 2, south 4, west 8)
local DIRS = { { 1, 0, -1, 4 }, { 2, 1, 0, 8 }, { 4, 0, 1, 1 }, { 8, -1, 0, 2 } }

function F.rot(m: number): number -- a quarter turn clockwise
	return bit32.band(bit32.lshift(m, 1), 15) + bit32.rshift(m, 3)
end

function F.ridx(x: number, y: number): number
	return (y - 1) * RW + x
end

function F.route_flood()
	local lit: { boolean } = {}
	for i = 1, RW * RH do
		lit[i] = false
	end
	route.solved = false
	route.lit = lit
	if bit32.band(route.m[1], 8) == 0 then
		return
	end
	local stack = { { 1, 1 } }
	lit[1] = true
	while #stack > 0 do
		local c = table.remove(stack) :: { number }
		local m = route.m[F.ridx(c[1], c[2])]
		for _, d in ipairs(DIRS) do
			if bit32.band(m, d[1]) ~= 0 then
				local nx, ny = c[1] + d[2], c[2] + d[3]
				if nx >= 1 and nx <= RW and ny >= 1 and ny <= RH then
					local ni = F.ridx(nx, ny)
					if not lit[ni] and bit32.band(route.m[ni], d[4]) ~= 0 then
						lit[ni] = true
						table.insert(stack, { nx, ny })
					end
				end
			end
		end
	end
	route.solved = lit[RW * RH] and bit32.band(route.m[RW * RH], 2) ~= 0
end

function F.dir_bit(dx: number, dy: number): number
	return if dy < 0 then 1 elseif dx > 0 then 2 elseif dy > 0 then 4 else 8
end

function F.route_start()
	screen = "route"
	-- a way through: a walk that never crosses itself, tried again until it arrives
	local path: { { number } }? = nil
	for _ = 1, 200 do
		local seen: { [number]: boolean } = { [1] = true }
		local p = { { 1, 1 } }
		local x, y = 1, 1
		local stuck = false
		while not (x == RW and y == RH) and not stuck do
			local opts = {}
			for _, d in ipairs(DIRS) do
				local nx, ny = x + d[2], y + d[3]
				if nx >= 1 and nx <= RW and ny >= 1 and ny <= RH and not seen[F.ridx(nx, ny)] then
					table.insert(opts, d)
				end
			end
			if #opts == 0 then
				stuck = true
			else
				local d = opts[math.random(1, #opts)]
				x, y = x + d[2], y + d[3]
				seen[F.ridx(x, y)] = true
				table.insert(p, { x, y })
			end
		end
		if not stuck and #p >= 9 then
			path = p
			break
		end
	end
	if path == nil then
		path = {}
		for x = 1, RW do
			table.insert(path, { x, 1 })
		end
		for y = 2, RH do
			table.insert(path, { RW, y })
		end
	end
	local way = path :: { { number } }
	local BASES = { 5, 3, 7 } -- straight, bend, tee
	local m: { number } = {}
	for i = 1, RW * RH do
		local piece = BASES[math.random(1, 3)]
		for _ = 1, math.random(0, 3) do
			piece = F.rot(piece)
		end
		m[i] = piece
	end
	for i, c in ipairs(way) do
		local inb, outb = 8, 2 -- in from the west at the start, out to the east at the end
		if i > 1 then
			inb = F.dir_bit(way[i - 1][1] - c[1], way[i - 1][2] - c[2])
		end
		if i < #way then
			outb = F.dir_bit(way[i + 1][1] - c[1], way[i + 1][2] - c[2])
		end
		local piece = inb + outb
		for _ = 1, math.random(0, 2) do -- eased 2026-12-17: about a third of the way already lies right
			piece = F.rot(piece)
		end
		m[F.ridx(c[1], c[2])] = piece
	end
	route.m, route.cx, route.cy, route.left, route.hold = m, 1, 1, 90, 0 -- 50 s was too short (user, 2026-12-17)
	F.route_flood()
	if route.solved then
		route.m[1] = F.rot(route.m[1])
		F.route_flood()
	end
end

function F.route_tick(dt: number): (string, string)
	route.left -= dt
	if hit.up then
		route.cy = math.max(1, route.cy - 1)
	elseif hit.down then
		route.cy = math.min(RH, route.cy + 1)
	elseif hit.left then
		route.cx = math.max(1, route.cx - 1)
	elseif hit.right then
		route.cx = math.min(RW, route.cx + 1)
	elseif hit.act then
		local i = F.ridx(route.cx, route.cy)
		route.m[i] = F.rot(route.m[i])
		F.route_flood()
	end
	if route.solved then
		route.hold += dt
		if route.hold >= 0.6 * F.link_mult() then
			return "won", ""
		end
	else
		route.hold = 0
	end
	if route.left <= 0 then
		return "lost", "route timed out"
	end
	return "play", ""
end

-- CRACK: a four-key code out of six keys, none used twice. Left / right pick
-- a slot, up / down change its key, R1 tries the code. Each try answers how
-- many keys are right and in place, and how many are right but misplaced.
-- Nine tries.
local SYMS = { "1", "4", "7", "A", "C", "F" }
local CRACK_TRIES = 9 -- 7 until 2026-12-17
local crack = { code = {} :: { number }, guess = { 1, 2, 3, 4 }, slot = 1, hist = {} :: { { any } }, left = 90.0 }

function F.crack_start()
	screen = "crack"
	local pool = { 1, 2, 3, 4, 5, 6 }
	local code = {}
	for _ = 1, 4 do
		table.insert(code, table.remove(pool, math.random(1, #pool)))
	end
	crack.code, crack.guess, crack.slot, crack.hist, crack.left = code, { 1, 2, 3, 4 }, 1, {}, 120
end

function F.crack_tick(dt: number): (string, string)
	crack.left -= dt
	if hit.left then
		crack.slot = if crack.slot > 1 then crack.slot - 1 else 4
	elseif hit.right then
		crack.slot = if crack.slot < 4 then crack.slot + 1 else 1
	elseif hit.up then
		crack.guess[crack.slot] = crack.guess[crack.slot] % #SYMS + 1
	elseif hit.down then
		crack.guess[crack.slot] = (crack.guess[crack.slot] - 2) % #SYMS + 1
	elseif hit.act then
		local exact, near, word = 0, 0, ""
		for i = 1, 4 do
			local g = crack.guess[i]
			word ..= SYMS[g] .. (if i < 4 then " " else "")
			if g == crack.code[i] then
				exact += 1
			else
				-- near: the key is in the code elsewhere, that place is not
				-- already right, and the same key was not counted before
				local counted = false
				for k = 1, i - 1 do
					if crack.guess[k] == g and crack.code[k] ~= g then
						counted = true
					end
				end
				for j = 1, 4 do
					if not counted and crack.code[j] == g and crack.guess[j] ~= g then
						near += 1
						break
					end
				end
			end
		end
		table.insert(crack.hist, { word, exact, near })
		if exact == 4 then
			return "won", ""
		end
		if #crack.hist >= CRACK_TRIES then
			return "lost", string.format("locked out: %d bad codes", CRACK_TRIES)
		end
	end
	if crack.left <= 0 then
		return "lost", "crack timed out"
	end
	return "play", ""
end

-- AI CRACK: the second game of every hack. The bot loses its temper and
-- shouts shell commands at the tracker until it has root. One of four ways,
-- drawn at random, none of them hard:
--   auto   it does the work by itself; R1 only hurries it. Cannot be lost.
--   feed   a packet runs along a lane; R1 while it is in the gate.
--   pairs  two columns of addresses; the left stick (or d-pad up/down) moves
--          the left mark, the right stick (or d-pad left/right) the right
--          one, R1 links the two when they are the same address.
--   pick   a goal in plain words and three commands; up/down and R1 on the
--          one that does it.
-- Little power makes it slower, a weak signal too.
local ai = {
	ver = 1, t = 0.0, prog = 0.0, left = 0.0, spit = 0.0, mad = 0.0, flash = 0.0, rate = 1.0, won_in = 0.0,
	cmds = {} :: { any }, log = {} :: { string },
	pos = 0.0,
	la = {} :: { string }, ra = {} :: { string }, lc = 1, rc = 1, gone = {} :: { [string]: boolean }, sl = 0, sr = 0,
	goal = "", opts = {} :: { string }, right = 1, sel = 1,
	names = { "auto", "feed", "pairs", "pick" },
	subs = { "auto pilot", "feed the gate", "match the memory", "pick the command" },
	-- up/down of the left and right stick, as the game's own controls (all of
	-- them are in the game's input table): on foot, in a vehicle, menu, script
	sticks = { L = { 0xFDA83190, 0x8A81C00C, 0x091178D0, 0x5418D8AB }, R = { 0xD2047988, 0xEB4130DF, 0x27A5EBC0 } },
	goals = {
		{ "kill the tracker daemon", "kill -9 trackerd" }, { "stop the gps service", "systemctl stop gpsd" },
		{ "wipe the gps log", "rm -rf /var/log/gps" }, { "mute the beacon", "echo 0 > /sys/gps/tx" },
		{ "become root", "sudo -i" }, { "unload the tracker", "rmmod tracker" }, { "bring the car bus up", "ip link set can0 up" },
		{ "clear your tracks", "history -c" }, { "drop the firewall", "iptables -F" }, { "shred the trace", "shred -u trace.log" },
		{ "restart the ecu", "reboot -f ecu" }, { "listen on the bus", "candump can0" },
	},
	decoys = { "ls -la", "pwd", "whoami", "uptime", "date -u", "df -h", "free -m", "lsusb", "uname -a", "ps aux", "env", "lsmod" },
}

function F.ai_spit(s: string?)
	local line = string.sub(s or F.shell_line(), 1, 16)
	table.insert(ai.cmds, { s = line, p = 0, vy = (math.random() - 0.5) * 0.9 })
	while #ai.cmds > 3 do
		table.remove(ai.cmds, 1)
	end
	table.insert(ai.log, line)
	while #ai.log > 6 do
		table.remove(ai.log, 1)
	end
end

function F.ai_pick_next()
	local g = ai.goals[math.random(1, #ai.goals)]
	local d1 = math.random(1, #ai.decoys)
	local d2 = (d1 + math.random(1, #ai.decoys - 1) - 1) % #ai.decoys + 1
	ai.goal, ai.right, ai.sel = g[1], math.random(1, 3), 2
	ai.opts = { ai.decoys[d1], ai.decoys[d2] }
	table.insert(ai.opts, ai.right, g[2])
end

function F.ai_pairs_new()
	ai.la, ai.ra, ai.gone, ai.lc, ai.rc, ai.sl, ai.sr = {}, {}, {}, 1, 1, 0, 0
	for i = 1, 4 do
		local a = "0x" .. F.hx(4)
		ai.la[i] = a
		table.insert(ai.ra, math.random(1, #ai.ra + 1), a)
	end
end

-- up/down of a stick, -1..1, whichever of the game's controls carries it now
function F.stick_y(which: string): number
	local best = 0
	for _, h in ipairs(ai.sticks[which]) do
		for _, nat in ipairs({ "PAD::GET_CONTROL_UNBOUND_NORMAL", "PAD::GET_CONTROL_NORMAL" }) do
			local ok, v = pcall(vise.native.call, nat, "i32,u32->f32", 0, h)
			if ok and type(v) == "number" and math.abs(v) > math.abs(best) then
				best = v
			end
		end
	end
	if math.abs(best) > 0.6 then
		F.say_once("stick" .. which, "the " .. (if which == "L" then "left" else "right") .. " stick is read through the game's controls")
	end
	return best
end

-- one step of a mark in a column of four, past the rows already linked
function F.ai_move(list: { string }, at: number, by: number): number
	for _ = 1, 4 do
		at = (at - 1 + by) % 4 + 1
		if not ai.gone[list[at]] then
			break
		end
	end
	return at
end

function F.ai_start()
	screen = "ai"
	ai.ver = math.random(1, 4)
	ai.t, ai.prog, ai.spit, ai.mad, ai.flash, ai.pos, ai.won_in = 0, 0, 0, 0, 0, 0, 0
	ai.cmds, ai.log = {}, {}
	local slow = if F.low_power() then 0.6 else 1
	ai.rate = slow / F.link_mult()
	ai.left = (if ai.ver == 3 then 75 else 60) / slow
	if ai.ver == 3 then
		F.ai_pairs_new()
	elseif ai.ver == 4 then
		F.ai_pick_next()
	end
	vise.log(string.format("%sai crack: the %s way (rate %.2f)", TAG, ai.names[ai.ver], ai.rate))
end

function F.ai_tick(dt: number): (string, string)
	ai.t += dt
	ai.mad = math.max(0, ai.mad - dt)
	ai.flash = math.max(0, ai.flash - dt)
	for i = #ai.cmds, 1, -1 do
		ai.cmds[i].p += dt * 0.9
		if ai.cmds[i].p > 1 then
			table.remove(ai.cmds, i)
		end
	end
	if ai.prog >= 0.999 then
		ai.won_in += dt -- a moment at 100% before the next screen
		if ai.won_in >= 0.7 then
			return "won", ""
		end
		return "play", ""
	end
	ai.spit -= dt
	if ai.spit <= 0 then
		ai.spit = if ai.ver == 1 then 0.4 else 0.7
		F.ai_spit(nil)
	end
	if ai.ver == 1 then
		ai.prog += dt / 11 * ai.rate
		if hit.act then
			ai.prog += 0.025
			ai.flash = 0.2
			F.ai_spit(nil)
		end
	elseif ai.ver == 2 then
		ai.pos = (ai.pos + dt * 0.55) % 1
		ai.prog += dt * 0.012 * ai.rate
		if hit.act then
			if math.abs(ai.pos - 0.5) < 0.18 then
				ai.prog += 0.2
				ai.flash = 0.4
				F.ai_spit(nil)
			else
				ai.mad = 0.6
			end
		end
	elseif ai.ver == 3 then
		local dl, dr = 0, 0
		local ly, ry = F.stick_y("L"), F.stick_y("R")
		local nl = if ly > 0.6 then 1 elseif ly < -0.6 then -1 elseif math.abs(ly) < 0.3 then 0 else ai.sl
		local nr = if ry > 0.6 then 1 elseif ry < -0.6 then -1 elseif math.abs(ry) < 0.3 then 0 else ai.sr
		if nl ~= ai.sl then
			ai.sl, dl = nl, nl
		end
		if nr ~= ai.sr then
			ai.sr, dr = nr, nr
		end
		if hit.down then dl = 1 elseif hit.up then dl = -1 end
		if hit.right then dr = 1 elseif hit.left then dr = -1 end
		if dl ~= 0 then
			ai.lc = F.ai_move(ai.la, ai.lc, dl)
		end
		if dr ~= 0 then
			ai.rc = F.ai_move(ai.ra, ai.rc, dr)
		end
		if hit.act then
			local a = ai.la[ai.lc]
			if a == ai.ra[ai.rc] and not ai.gone[a] then
				ai.gone[a] = true
				ai.prog += 0.25
				ai.flash = 0.4
				F.ai_spit("link " .. a)
				if ai.prog < 0.999 then
					ai.lc, ai.rc = F.ai_move(ai.la, ai.lc, 1), F.ai_move(ai.ra, ai.rc, 1)
				end
			else
				ai.mad = 0.8
				ai.left -= 3
			end
		end
	else
		if hit.up then
			ai.sel = math.max(1, ai.sel - 1)
		elseif hit.down then
			ai.sel = math.min(3, ai.sel + 1)
		elseif hit.act then
			if ai.sel == ai.right then
				ai.prog += 0.25
				ai.flash = 0.4
				F.ai_spit(ai.opts[ai.sel])
				if ai.prog < 0.999 then
					F.ai_pick_next()
				end
			else
				ai.mad = 0.8
				ai.left -= 5
			end
		end
	end
	if ai.ver ~= 1 then
		ai.left -= dt
		if ai.left <= 0 then
			return "lost", "the ai lost the thread"
		end
	end
	return "play", ""
end

-- Camera tag: twelve feeds, people standing in some of them. One carries a
-- bag: that is the suspect. Move to that feed and tag it (R1) before the
-- suspect walks on; three tags win. Two wrong tags, or half a minute, lose.
F.cg = { sel = 1, at = 1, t = 0.0, hop = 1.6, tags = 0, miss = 0, left = 30.0, crowd = {} :: { [number]: boolean } }
F.CG_NEED = 3

function F.cams_move()
	local g = F.cg
	local to = math.random(1, 11)
	if to >= g.at then
		to += 1
	end
	g.at, g.t = to, 0.0
	g.crowd = {}
	for _ = 1, 5 do
		local c = math.random(1, 12)
		if c ~= g.at then
			g.crowd[c] = true
		end
	end
end

function F.cams_start()
	local g = F.cg
	screen = "cams"
	g.sel, g.tags, g.miss, g.left, g.hop, g.at = 1, 0, 0, 30.0, 1.7, math.random(1, 12)
	F.cams_move()
end

function F.cams_tick(dt: number): (string, string)
	local g = F.cg
	g.left -= dt
	g.t += dt
	if g.t >= g.hop * F.link_mult() then
		F.cams_move() -- the suspect walks to another feed
	end
	local col, row = (g.sel - 1) % 3, (g.sel - 1) // 3
	if hit.left then
		col = (col + 2) % 3
	elseif hit.right then
		col = (col + 1) % 3
	elseif hit.up then
		row = (row + 3) % 4
	elseif hit.down then
		row = (row + 1) % 4
	elseif hit.accept or hit.act then
		if g.sel == g.at then
			g.tags += 1
			if g.tags >= F.CG_NEED then
				return "won", ""
			end
			g.hop = math.max(0.9, g.hop * 0.85)
			F.cams_move()
		else
			g.miss += 1
			if g.miss >= 2 then
				return "lost", "wrong feed tagged"
			end
		end
	end
	g.sel = row * 3 + col + 1
	if g.left <= 0 then
		return "lost", "feeds timed out"
	end
	return "play", ""
end

local GAME_TICK: { [string]: (number) -> (string, string) } = { wave = F.wave_tick, route = F.route_tick, crack = F.crack_tick, ai = F.ai_tick, cams = F.cams_tick }

-- Which games a hack asks for: one, picked at random; two different ones
-- while the phone is low on power. The snake starts somewhere new each time.
local stages: { string } = {}
local stage_i = 0

function F.stage_begin()
	local g = stages[stage_i]
	if g == "route" then
		F.route_start()
	elseif g == "crack" then
		F.crack_start()
	elseif g == "ai" then
		F.ai_start()
	elseif g == "cams" then
		F.cams_start()
	else
		F.wave_start()
	end
	vise.log(string.format("%sgame %d of %d: %s (cpu %d, ram %d)", TAG, stage_i, #stages, tostring(g), cpu, ram))
end

function F.stage_done()
	stage_i += 1
	if stage_i > #stages then
		if F.job ~= nil then
			F.side_won()
		else
			F.hack_won()
		end
	else
		F.stage_begin()
	end
end

function F.hacking(): boolean
	return GAME_TICK[screen] ~= nil
end

-- Brute force: no snake, the tracker is cracked by trying keys for seven
-- seconds. It takes 75 of the processor and of the memory, and runs whenever
-- both hold that much. (Until v105: once a game day.) brute_day is still
-- stored, for the log only.
F.BRUTE_COST = 75
F.AUTO_COST = 50
local brute_day = F.stored("brute_day")
local brute_session = false -- used this session (counts where the game gives no date)
local brute_ok = true

function F.brute_refresh()
	F.res_refresh()
	brute_ok = math.min(cpu, ram) >= F.BRUTE_COST
end

function F.brute_force(veh: any, kind: string)
	local ok, how = F.tracker_remove(veh)
	local day = F.game_day()
	brute_session = true
	if day >= 0 then
		brute_day = day
		pcall(vise.storage.set, "brute_day", day)
	end
	local cpu0, ram0 = cpu, ram
	cpu, ram = math.min(cpu, math.max(DRAINED, cpu - F.BRUTE_COST)), math.min(ram, math.max(DRAINED, ram - F.BRUTE_COST)) -- a grown bot keeps what it has over 100
	F.res_save()
	brute_ok = math.min(cpu, ram) >= F.BRUTE_COST
	vise.log(string.format("%sbrute force on a %s tracker (game day %d): %s; cpu %d to %d, ram %d to %d", TAG, kind, day, how, cpu0, cpu, ram0, ram))
	-- about seventy lines in seven seconds, the console scrolling
	local lines = { F.L("$ ./bruteforce --all-cores", "term"), F.L(string.format("> cpu %d%%  ram %d%%", cpu0, ram0), "orange") }
	local N = 62
	for i = 1, N do
		if i % 6 == 0 then
			local part = i / N
			local c = cpu0 + (cpu - cpu0) * part + math.random(-2, 2)
			local r = ram0 + (ram - ram0) * math.min(1, part * 1.15) + math.random(-2, 2)
			table.insert(lines, F.L(string.format("> cpu %d%%  ram %d%%", math.floor(math.max(cpu, c)), math.floor(math.max(ram, r))), "orange"))
		elseif i % 6 == 3 then
			table.insert(lines, F.L("$ " .. F.shell_line(), "term"))
		else
			table.insert(lines, F.L("try 0x" .. F.hx(4) .. " ...... FAIL", "red"))
		end
	end
	if ok then
		F.car_record(veh).hacked = true
		total_kills += 1
		pcall(vise.storage.set, "kills", total_kills)
		table.insert(lines, F.L("try 0x" .. F.hx(4) .. " ...... HIT", "green"))
		table.insert(lines, F.L("ACCESS GRANTED", "green", true))
		table.insert(lines, F.L("> " .. kind .. " tracker: DEAD", "white"))
		if F.tracker_item(veh) ~= nil then
			pending = { veh = veh, t = 0.0, again = 1.0 }
		end
	else
		table.insert(lines, F.L("try 0x" .. F.hx(4) .. " ...... FAIL", "red"))
		table.insert(lines, F.L("NO ANSWER", "red", true))
		table.insert(lines, F.L("> the tracker did not answer", "white"))
	end
	table.insert(lines, F.L(string.format("!! cpu %d%%  ram %d%%", cpu, ram), "red"))
	table.insert(lines, F.L(if F.low_power() then "> drained: defrag or reformat" else "> the ai took the hit", "white"))
	table.insert(lines, F.L("# phone down", "pink"))
	target, target_kind = veh, kind
	F.show_console(ok, lines, 0.1 * F.link_mult(), 1.6) -- a weak signal makes it longer
end

-- Defrag: the player's own repair of the processor and the memory. The
-- screen fills with rows of code of the same kind, each a little different;
-- one has a gap of a single letter. Find it (D-pad up / down, R1). What comes
-- back depends on how fast: 5 points inside two seconds, then 4, 3, 2 and 1.
-- Four or five passes a run. A wrong row or a slow one ends the run; what was
-- won is kept.
function F.dfr_gain(t: number): number
	return 1 -- one point of each a block, however fast
end
F.dfr = { round = 0, rounds = 5, cols = 6, rws = 9, seed = 1, lo = 0.35, odd = 1, sel = 1, t = 0.0, limit = 15.0, won = 0, flash = 0.0, good = false, done_in = -1.0, note = "", why = "" }

function F.defrag_round()
	local d = F.dfr
	d.round += 1
	-- a wall of blocks filling the display, one of them missing; more and dimmer blocks each pass
	-- a different grid every pass: anything from a few big blocks to a wall of small ones
	repeat
		d.cols = math.random(3, 9)
		d.rws = math.random(4, 14)
	until d.cols ~= d.pc or d.rws ~= d.pr
	d.pc, d.pr = d.cols, d.rws
	d.seed = math.random(1, 9000)
	d.lo = if d.round <= 2 then 0.35 else 0.16
	local n = d.cols * d.rws
	d.odd = math.random(1, n)
	d.sel = ((d.odd - 1 + math.random(math.floor(n / 4), math.floor(n * 3 / 4))) % n) + 1
	d.limit = if F.oc() then 7.5 else 15.0
	d.t, d.flash = 0.0, 0.0
end
function F.defrag_end(why: string)
	local d = F.dfr
	d.note = string.format("defrag %s: +%d (cpu %d ram %d)", why, d.won, cpu, ram)
	d.done_in = 1.6
	vise.log(string.format("%sdefrag over (%s) after pass %d of %d: %d points back, cpu %d, ram %d", TAG, why, d.round, d.rounds, d.won, cpu, ram))
end

function F.defrag_start()
	F.res_refresh()
	if F.full() then
		home_note = "nothing to defrag: all clean"
		return
	end
	local d = F.dfr
	d.round, d.rounds, d.won, d.done_in, d.note = 0, math.random(4, 5), 0, -1.0, ""
	screen = "defrag"
	F.defrag_round()
	vise.log(string.format("%sdefrag started: %d passes, cpu %d, ram %d", TAG, d.rounds, cpu, ram))
end

function F.defrag_tick(dt: number)
	local d = F.dfr
	if d.done_in >= 0 then
		d.done_in -= dt
		if d.done_in <= 0 then
			d.done_in = -1.0
			screen = "home"
			home_note = d.note
		end
		return
	end
	if d.flash > 0 then
		d.flash -= dt
		if d.flash <= 0 then
			if not d.good then
				F.defrag_end(d.why)
			elseif F.full() then
				F.defrag_end("clean")
			elseif d.round >= d.rounds then
				F.defrag_end("done")
			else
				F.defrag_round()
			end
		end
		return
	end
	d.t += dt
	if hit.back then
		F.defrag_end("stopped")
	elseif hit.up or hit.down or hit.left or hit.right then
		local cx, cy = (d.sel - 1) % d.cols, math.floor((d.sel - 1) / d.cols)
		if hit.up then
			cy = (cy - 1) % d.rws
		elseif hit.down then
			cy = (cy + 1) % d.rws
		elseif hit.left then
			cx = (cx - 1) % d.cols
		else
			cx = (cx + 1) % d.cols
		end
		d.sel = cy * d.cols + cx + 1
	elseif hit.accept or hit.act then
		d.good = d.sel == d.odd
		d.flash = 0.9
		if d.good then
			local g = F.dfr_gain(d.t) * (if F.oc() then 2 else 1)
			d.last = g
			cpu, ram = math.min(F.cap(), cpu + g), math.min(F.cap(), ram + g)
			d.won += g
			F.res_save()
		else
			d.why = "wrong block"
		end
	elseif d.t >= d.limit then
		d.good, d.flash, d.why = false, 0.9, "too slow"
	end
end

-- Hack car: for a bot grown to 125 or more. One command kills the tracker
-- (if there is one) and clones the key: the car stops counting as stolen,
-- counts as the player's, needs no hot-wiring and its alarm is off. It takes
-- 50 of the processor and of the memory. (Until v105: once a game day, and no
-- tech shop service that day.) auto_day is still stored, for the log only.
F.auto_day = F.stored("auto_day")
F.auto_session = false -- used this session (counts where the game gives no date)

function F.auto_ok(): boolean
	return math.min(cpu, ram) >= F.AUTO_COST
end

-- Leonida Exchange takeover. When that mod's script runs beside this one (the
-- copy with the autopilot offers "leonida.autopilot"), the menu gains a last
-- command that hands the stock exchange to the bot: it trades on its own with
-- a quarter of the bank until told to stop. A grown bot trades harder:
-- x2 leverage, x5 from 150% and x10 at 200%.
F.lx = { has = false, on = false, at = -10.0, calls = 0 }

function F.lx_call(what: string, lev: number?, budget: number?): any
	local ex = (vise :: any).exports
	if type(ex) ~= "table" or type(ex.call) ~= "function" then
		return nil
	end
	local ok, st = pcall(ex.call, "leonida.autopilot", what, lev, budget)
	return if ok and type(st) == "table" then st else nil
end

function F.lx_here(): boolean
	-- asked again every 150 looks (a second or two with the menu up): this host has no clock
	F.lx.calls += 1
	local now = F.lx.calls / 75
	if now - F.lx.at >= 2 then
		F.lx.at = now
		local ex = (vise :: any).exports
		local ok, has = false, false
		if type(ex) == "table" and type(ex.has) == "function" then
			ok, has = pcall(ex.has, "leonida.autopilot")
		end
		F.lx.has = ok and has == true
		if F.lx.has then
			local st = F.lx_call("status")
			F.lx.on = st ~= nil and st.on == true
		end
	end
	return F.lx.has
end

-- The menu's commands in order: the six every bot has, hack car once it has
-- grown, the exchange takeover when that mod runs, then the ai and settings.
function F.row_ids(): { any }
	local ids: { any } = { 1, 2, 3, 4, 5, 6 }
	if F.cap() >= 125 then
		table.insert(ids, 7)
	end
	if F.lx_here() then
		table.insert(ids, "lx")
	end
	F.ram_poll()
	for _, r in ipairs(F.ram.rows) do
		if type(r) == "table" and type(r[1]) == "string" then
			F.ram.lab["ram:" .. r[1]] = tostring(r[2])
			table.insert(ids, "ram:" .. r[1])
		end
	end
	table.insert(ids, "cam")
	table.insert(ids, "dark")
	table.insert(ids, "ask")
	table.insert(ids, "set")
	return ids
end

function F.rows_n(): number
	return #F.row_ids()
end

-- The Larp RAM Addon (larp_ram_addon.luau, which documents the calls): this file is near
-- VISE's size limit, so new things live in a second script that offers "larpbot.ram".
F.ram = { at = -9.0, rows = {} :: { any }, lab = {} :: { [string]: string }, ops = nil :: any }

function F.ram_call(...: any): any
	local ex = (vise :: any).exports
	if type(ex) ~= "table" or type(ex.has) ~= "function" then
		return nil
	end
	local okh, has = pcall(ex.has, "larpbot.ram")
	if not okh or has ~= true then
		return nil
	end
	local ok, res = pcall(ex.call, "larpbot.ram", ...)
	if not ok then
		F.say_once("ram-addon", "ram addon: " .. tostring(res))
		return nil
	end
	return res
end

-- Every two seconds: its menu rows and its bots.
function F.ram_poll()
	if anim_t - F.ram.at < 2 then
		return
	end
	F.ram.at = anim_t
	local rows = F.ram_call("rows")
	F.ram.rows = if type(rows) == "table" then rows else {}
	local sk = F.ram_call("skins")
	for i = 4, 9 do
		local b = if type(sk) == "table" then sk[i - 3] else nil
		F.SET[11].names[i] = if b then b[1] else nil
		F.SKIN_BODY[i] = if b then { b[2], b[3], b[4], 1 } else nil
		F.ICON_FILES[i], F.ICON_NAMES[i] = b and b[5], b and b[6]
	end
	if sk and not F.ram.sk then
		F.ram.sk, F.tile_dirty = 1, F.set.val.skin > 3
	end
	-- its bot's perk: points of processor and memory given back
	local g = F.ram_call("perk", F.opt("skin") - 3, F.ram_info(), anim_t)
	if g then
		cpu, ram = math.min(F.cap(), cpu + g), math.min(F.cap(), ram + g)
		F.res_save()
	end
end

-- Its picture over a scene (k: which), for a bot of its own.
function F.ov(k: string, x: number, y: number, w: number, h: number, a: any, b: any, c: any)
	local sk = F.opt("skin")
	if sk > 3 then
		F.ops(F.ram_call("ov", sk - 3, k, anim_t, w / h, a, b, c), x, y, h, h, 1)
	end
end

function F.ram_info(): any
	return { cpu = cpu, ram = ram, cap = F.cap(), skin = F.opt("skin"), oc = F.oc(), eco = F.eco() }
end

F.ROW_WORDS = { cam = { "./cctv --wipe", "loop the cameras" }, dark = { "./lights --kill", "lights out" }, lx = { "./takeover", "takeover exchange" }, ask = { "./ask --ai", "ask the ai" }, set = { "./config", "settings" } }
F.menu = { top = 1, hint_t = 0.0 } -- the first command in view; how long the menu has been up

function F.row_label(rows: { string }, i: number): string
	local id = F.row_ids()[i]
	if type(id) == "number" then
		return rows[id]
	end
	local wd = F.ROW_WORDS[id]
	if wd == nil then
		return F.ram.lab[id] or "?"
	end
	local words = if rows == ROWS_TERM then wd[1] else wd[2]
	if id == "lx" and F.lx.on then
		words ..= " [on]"
	elseif id == "cam" and F.cam.left > 0 then
		words ..= string.format(" [%ds]", math.ceil(F.cam.left))
	elseif id == "dark" and F.dark.left > 0 then
		words ..= string.format(" [%ds]", math.ceil(F.dark.left))
	end
	return words
end

-- Seven commands are in view at a time; the list moves with the one picked.
function F.row_window(rows: number): (number, number)
	local top = F.menu.top
	if selected < top then
		top = selected
	elseif selected > top + 6 then
		top = selected - 6
	end
	top = math.clamp(top, 1, math.max(1, rows - 6))
	F.menu.top = top
	return top, math.min(rows, top + 6)
end

function F.lx_pick()
	local st = F.lx_call("status")
	local stake = F.BANK[F.opt("bank")] or 25
	if st == nil then
		home_note = "exchange not answering"
	elseif st.on == true then
		st = F.lx_call("off")
		home_note = string.format("bot out: $%d made in all", if st ~= nil and type(st.profit) == "number" then st.profit else 0)
	elseif st.ready ~= true then
		home_note = "no bank account to trade"
	elseif F.low_power() then
		home_note = "not enough cpu / ram" -- little memory, fewer tricks
	else
		local lev = if F.cap() >= 200 then 10 elseif F.cap() >= 150 then 5 else 2
		st = F.lx_call("on", lev, stake)
		home_note = if st ~= nil and st.on == true then string.format("bot trading: x%d, %d%% bank", lev, stake) else "exchange said no"
	end
	F.lx.at = -1e9
	vise.log(string.format("%sexchange takeover picked (ai %d): %s", TAG, F.cap(), home_note))
end

-- Settings, kept between sessions. Each: the stored name, the words on the
-- row, and what the choices are called.
F.SET = {
	{ key = "chat", label = "channel chatter", names = { "off", "normal", "busy" }, first = 2 },
	{ key = "log", label = "admin log", names = { "off", "on" }, first = 2 },
	{ key = "bank", label = "takeover stake", names = { "10%", "25%", "50%" }, first = 2 },
	{ key = "door", label = "hack car prompt", names = { "off", "on" }, first = 2 },
	{ key = "way", label = "auto waypoint", names = { "off", "on" }, first = 2 },
	{ key = "fight", label = "bot fight", names = { "off", "on" }, first = 2 },
	{ key = "hint", label = "menu button hints", names = { "off", "on" }, first = 1 }, -- (stored as "hints" until v106)
	{ key = "keys", label = "screen key panel", names = { "off", "on" }, first = 1 },
	{ key = "looks", label = "ai bot looks", names = { "changing", "classic" }, first = 1 },
	{ key = "eco", label = "low power mode", names = { "off", "on" }, first = 1 },
	{ key = "skin", label = "bot", names = { "classic", "wizard", "tree" }, first = 1 },
	{ key = "oc", label = "overclock", names = { "off", "on" }, first = 1 },
	-- the session readout window on the desktop (tools\hud.ps1): it reads this choice from the stored settings and hides itself
	{ key = "hud", label = "task hud", names = { "on", "off" }, first = 1 },
	-- on: the day's server flood is only a few lines in the admin log, not the fifteen-second scene
	{ key = "flood", label = "server flood fix", names = { "off", "on" }, first = 1 },
}
F.BANK = { 10, 25, 50 }
F.CHAT_ODDS = { 0, 0.25, 0.6 } -- the chance each minute that somebody is on the channel
F.set = { sel = 1, val = {} }
for _, st in ipairs(F.SET) do
	local v = F.stored("set_" .. st.key)
	F.set.val[st.key] = if v >= 1 and (v <= #st.names or st.key == "skin") then v else st.first
end

function F.opt(key: string): number
	local v = F.set.val[key] or 1
	return if key == "skin" and not (v < 4 or F.SKIN_BODY[v]) then 1 else v
end

-- Low power mode: everything the app charges its processor and memory is
-- halved, and in return the start-up and the answers come more slowly.
function F.eco(): boolean
	return F.set.val.eco == 2
end

-- Seconds a line of an answer takes to print.
function F.pace(): number
	return 0.25 * (if F.eco() then 2 else 1) * (if F.oc() then 0.5 else 1)
end

function F.set_tick(dt: number)
	local g = F.set
	-- open_t: how long the screen has been open this time (the hints go after five seconds)
	if anim_t - (g.seen or -9) > 1 then
		g.open_t, g.heat = 0, 0
	end
	g.seen = anim_t
	g.open_t = (g.open_t or 0) + dt
	-- keeping the settings open is not free: one point of processor and memory a second
	local every = (if F.eco() then 2 else 1) * (if F.oc() then 0.5 else 1)
	g.heat = math.min(6, (g.heat or 0) + dt)
	while g.heat >= every do
		g.heat -= every
		if cpu > DRAINED or ram > DRAINED then
			cpu, ram = math.max(DRAINED, cpu - 1), math.max(DRAINED, ram - 1)
			g.owed = (g.owed or 0) + 1
		end
	end
	if (g.owed or 0) >= 5 or (hit.back and (g.owed or 0) > 0) then
		g.owed = 0
		F.res_save()
	end
	if hit.back then
		screen = "home"
	elseif hit.up then
		g.sel = if g.sel > 1 then g.sel - 1 else #F.SET
	elseif hit.down then
		g.sel = if g.sel < #F.SET then g.sel + 1 else 1
	elseif (hit.left or hit.right or hit.accept or hit.act) and anim_t - (g.changed or -9) >= 0.3 then
		g.changed = anim_t
		local st = F.SET[g.sel]
		local v = g.val[st.key]
		if hit.left then
			v = if v > 1 then v - 1 else #st.names
		else
			v = if v < #st.names then v + 1 else 1
		end
		g.val[st.key] = v
		pcall(vise.storage.set, "set_" .. st.key, v)
		if st.key == "skin" then
			F.tile_dirty = true
		end
		if st.key == "bank" and F.lx.on then
			F.lx_call("on", nil, F.BANK[v]) -- a running takeover takes the new stake at once
		end
		vise.log(string.format("%ssetting %s: %s", TAG, st.key, st.names[v]))
	end
end

-- Ask the ai: three questions it answers from the map. Everything works from
-- the game's own list of places. If the Leonida Exchange mod happens to be
-- installed (optional, not part of this mod) its shop list (lib/lx_sites) is
-- read for finer answers, a fuel question and a stock tip. Every answer that
-- names a place puts the map waypoint on it.
F.ask = { sel = 1, out = nil, t = 0.0, turn = 0 }
-- kinds of the game's own places a "nearest" question asks for
F.ASK_NEAR = {
	pawn = { "pawn", "pawn shop" }, tech = { "electronics", "tech shop" }, store = { "convenience", "store" }, food = { "fastfood", "food" },
	court = { "basketball", "street court" }, stunt = { "stunts", "stunt spot" }, biz = { "enterprises", "business" },
}
F.CIPHER = "0123456789ABCDEF#=+/"
-- the game's own kinds a score is picked from when there is no shop list
F.SCORE_KINDS = {
	{ "pawn", "pawn shop", 2, "a gun on the owner" }, { "electronics", "electronics store", 2, "a gun, and a van helps" },
	{ "convenience", "convenience store", 2, "a gun on the clerk" }, { "shops", "shop", 1, "a gun on the clerk" },
}
-- what a listed shop is, how much is in it (1 to 3, the bot's guess) and what to bring
F.SITE_WORDS = {
	JWX = { "jewelry store", 3, "mask + something for the glass" }, ICE = { "icegem jewelry", 3, "mask + something for the glass" },
	PNX = { "pawn shop", 2, "a gun on the owner" }, TCX = { "electronics store", 2, "a gun, and a van helps" },
	CVX = { "convenience store", 2, "a gun on the clerk" }, TFS = { "24/7 till", 2, "a gun on the clerk" },
	RON = { "gas station till", 1, "a gun on the clerk" }, LTD = { "gas station till", 1, "a gun on the clerk" },
	XRO = { "gas station till", 1, "a gun on the clerk" }, GLO = { "gas station till", 1, "a gun on the clerk" },
	RTX = { "corner shop", 1, "a gun on the clerk" }, CLX = { "clothes shop", 1, "a gun on the clerk" },
	NOL = { "nola store", 1, "a gun on the clerk" }, FTU = { "tucci store", 2, "a gun on the clerk" },
	FDX = { "food counter", 1, "a gun on the clerk" }, SIP = { "sipster", 1, "a gun on the clerk" },
	POL = { "pollo diablo", 1, "a gun on the clerk" }, BSH = { "burger shot", 1, "a gun on the clerk" }, PWE = { "peewees", 1, "a gun on the clerk" },
}
F.TAKE = { 1, 2.2, 5 }
F.TAKE_WORDS = { "small", "decent", "big" }
F.FUEL = { FGX = "no-name fuel", XRO = "xero", MRX = "marina fuel", TFS = "24/7", RON = "ron", ARR = "arrow", GLO = "globe oil", LTD = "ltd" }
-- kinds of place in the game's own list, the rarest first
F.HIDDEN = { { "collectibles", "collectible" }, { "stunts", "stunt spot" }, { "stash", "stash" }, { "enterprises", "business" }, { "basketball", "street court" } }

-- The questions. The fuel question and the stock tip are only offered when
-- the optional exchange mod is there. The list is kept until that changes.
function F.ask_list(): { { string } }
	local a = F.ask
	local key = (if F.sites() then 1 else 0) + (if F.lx.has then 2 else 0)
	if a.list == nil or a.key ~= key then
		local q = {
			{ "best score near me?", "score" }, { "anything hidden near me?", "hidden" }, { "nearest cash machine?", "atm" },
			{ "nearest pawn shop?", "pawn" }, { "nearest tech shop?", "tech" }, { "nearest store?", "store" }, { "where do i eat?", "food" },
			{ "nearest street court?", "court" }, { "nearest stunt spot?", "stunt" }, { "nearest business?", "biz" },
			{ "how are you holding up?", "self" },
		}
		if key % 2 == 1 then
			table.insert(q, 3, { "where do i fuel up?", "fuel" })
			if key >= 2 then
				table.insert(q, 4, { "what stock do i short?", "short" })
			end
		end
		a.list, a.key = q, key
	end
	return a.list
end

-- A question as a piece of cipher: the first `shown` letters are plain, the
-- rest stand as code that flickers a little.
function F.cipher(q: string, shown: number, seed: number, tick: number): string
	if shown >= #q then
		return q
	end
	local out = table.create(#q)
	local n = #F.CIPHER
	for j = 1, #q do
		if j <= shown or string.byte(q, j) == 32 then
			out[j] = string.sub(q, j, j)
		else
			local k = (seed * 31 + j * 17 + (if (j + seed) % 3 == 0 then tick * 7 else 0)) % n + 1
			out[j] = string.sub(F.CIPHER, k, k)
		end
	end
	return table.concat(out)
end

function F.here(): (boolean, number, number, number)
	local ok, ped = call("PLAYER::PLAYER_PED_ID", "->h")
	if not ok or ped == NO_HANDLE then
		return false, 0, 0, 0
	end
	local okc, px, py, pz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, false)
	if not okc or type(px) ~= "number" or type(py) ~= "number" or type(pz) ~= "number" then
		return false, 0, 0, 0
	end
	return true, px, py, pz
end

function F.compass(dx: number, dy: number): string
	local a = math.deg(math.atan2(dx, dy)) % 360 -- 0 north, 90 east
	local names = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
	return names[math.floor((a + 22.5) % 360 / 45) + 1]
end

function F.mark(x: number, y: number, z: number): boolean
	local okw = call("HUD::_SET_NEW_WAYPOINT_AT_COORD", "f32,f32,f32,i32->", x, y, z, 0)
	return okw == true
end

function F.sites(): any
	if F.site_list == nil then
		local oks, list = pcall(require, "lx_sites")
		F.site_list = if oks and type(list) == "table" then list else false
	end
	return F.site_list
end

-- The nearest place of one of the game's kinds: its spot and how far, or nil.
function F.place(kind: string, px: number, py: number, pz: number, reach: number): (number?, number?, number?, number?)
	local okl, loc = call("MISC::_FIND_CLOSEST_LOCATION_OF_TYPE", "v3,f32,u32->u32", px, py, pz, reach, vise.joaat(kind))
	if not okl or type(loc) ~= "number" or loc == 0 then
		return nil
	end
	local okb, bx, by, bz = call("MISC::_GET_LOCATION_BLIP_COORDS", "u32,i32->v3", loc, 0)
	if not okb or type(bx) ~= "number" or type(by) ~= "number" or type(bz) ~= "number" or (bx == 0 and by == 0) then
		return nil
	end
	return bx, by, bz, math.sqrt((px - bx) ^ 2 + (py - by) ^ 2)
end

function F.ask_way(lines: { Line }, x: number, y: number, z: number)
	if F.opt("way") ~= 2 then
		table.insert(lines, F.L("> waypoint off (./config)", "term"))
		return
	end
	table.insert(lines, if F.mark(x, y, z) then F.L("> waypoint set", "green") else F.L("> gps would not take it", "red"))
end

-- The nearest place of one kind, named and marked.
function F.ask_near(lines: { Line }, kind: string, word: string, px: number, py: number, pz: number)
	local bx, by, bz, d = F.place(kind, px, py, pz, 5000.0)
	vise.log(string.format("%sask %s: %s", TAG, kind, if d ~= nil then tostring(math.floor(d)) .. " m" else "none"))
	if bx == nil or by == nil or bz == nil or d == nil then
		table.insert(lines, F.L("> no " .. word .. " in 5 km", "orange"))
		return
	end
	F.ask.d = d
	table.insert(lines, F.L(string.format("> %s %d m %s", word, math.floor(d), F.compass(bx - px, by - py)), "green"))
	F.ask_way(lines, bx, by, bz)
end

-- The best score from the game's own places: the nearest of each kind, weighed
-- by what is likely in it against how far it is.
function F.ask_score_game(lines: { Line }, px: number, py: number, pz: number)
	local best, bs, bd, bx, by, bz = nil, -1.0, 0.0, 0.0, 0.0, 0.0
	local seen = 0
	for _, k in ipairs(F.SCORE_KINDS) do
		local x, y, z, d = F.place(k[1], px, py, pz, 4000.0)
		if x ~= nil and y ~= nil and z ~= nil and d ~= nil then
			seen += 1
			local sc = F.TAKE[k[3]] / (1 + d / 600)
			if sc > bs then
				best, bs, bd, bx, by, bz = k, sc, d, x, y, z
			end
		end
	end
	table.insert(lines, F.L(string.format("> %d places weighed", seen), "term"))
	if best == nil then
		table.insert(lines, F.L("> nothing worth it within 4 km", "orange"))
		return
	end
	F.ask.d, F.ask.take = bd, best[3]
	table.insert(lines, F.L("> best: " .. best[2], "green"))
	table.insert(lines, F.L(string.format("> %d m %s", math.floor(bd), F.compass(bx - px, by - py)), "term"))
	table.insert(lines, F.L("> take: " .. F.TAKE_WORDS[best[3]] .. " (my guess)", "term"))
	table.insert(lines, F.L("> bring: " .. best[4], "term"))
	F.ask_way(lines, bx, by, bz)
	vise.log(string.format("%sask score: %s at %.0f, %.0f (%d m)", TAG, best[1], bx, by, math.floor(bd)))
end

function F.ask_score(lines: { Line }, px: number, py: number, pz: number)
	local sites = F.sites()
	if not sites then
		F.ask_score_game(lines, px, py, pz)
		return
	end
	local best, bs, bd = nil, -1.0, 0.0
	for _, st in ipairs(sites) do
		local wd = F.SITE_WORDS[st[3]]
		if wd ~= nil and st[4] ~= "pump" then
			local d = math.sqrt((st[1] - px) ^ 2 + (st[2] - py) ^ 2)
			if d <= 4000 then
				local sc = F.TAKE[wd[2]] * (if st[4] == "till" then 1.2 else 1) / (1 + d / 600)
				if sc > bs then
					best, bs, bd = st, sc, d
				end
			end
		end
	end
	table.insert(lines, F.L(string.format("> %d places weighed", #sites), "term"))
	if best == nil then
		table.insert(lines, F.L("> nothing worth it within 4 km", "orange"))
		return
	end
	local wd = F.SITE_WORDS[best[3]]
	F.ask.d, F.ask.take = bd, wd[2]
	table.insert(lines, F.L("> best: " .. wd[1], "green"))
	table.insert(lines, F.L(string.format("> %d m %s, %s", math.floor(bd), F.compass(best[1] - px, best[2] - py), string.lower(tostring(best[5]))), "term"))
	table.insert(lines, F.L("> take: " .. F.TAKE_WORDS[wd[2]] .. " (my guess)", "term"))
	table.insert(lines, F.L("> bring: " .. wd[3], "term"))
	if F.lx.has then
		table.insert(lines, F.L("> tip: short " .. tostring(best[3]) .. " first", "term"))
	end
	F.ask_way(lines, best[1], best[2], pz)
	vise.log(string.format("%sask score: %s %s at %.0f, %.0f (%d m)", TAG, tostring(best[3]), tostring(best[4]), best[1], best[2], math.floor(bd)))
end

function F.ask_fuel(lines: { Line }, px: number, py: number, pz: number)
	local sites = F.sites()
	local best, bd = nil, math.huge
	if sites then
		for _, st in ipairs(sites) do
			if st[4] == "pump" then
				local d = math.sqrt((st[1] - px) ^ 2 + (st[2] - py) ^ 2)
				if d < bd then
					best, bd = st, d
				end
			end
		end
	end
	if best == nil then
		table.insert(lines, F.L("> no pump map on this phone", "orange"))
		return
	end
	F.ask.d = bd
	table.insert(lines, F.L("> pump: " .. (F.FUEL[best[3]] or "fuel"), "green"))
	table.insert(lines, F.L(string.format("> %d m %s, %s", math.floor(bd), F.compass(best[1] - px, best[2] - py), string.lower(tostring(best[5]))), "term"))
	F.ask_way(lines, best[1], best[2], pz)
end

function F.ask_hidden(lines: { Line }, px: number, py: number, pz: number): boolean
	local seen = {}
	for _, kind in ipairs(F.HIDDEN) do
		local bx, by, bz, d = F.place(kind[1], px, py, pz, 3000.0)
		table.insert(seen, kind[1] .. "=" .. (if d ~= nil then tostring(math.floor(d)) else "none"))
		if bx ~= nil and by ~= nil and bz ~= nil and d ~= nil then
			F.ask.d = d
			table.insert(lines, F.L("> signal: " .. kind[2], "green"))
			table.insert(lines, F.L(string.format("> %d m %s", math.floor(d), F.compass(bx - px, by - py)), "term"))
			F.ask_way(lines, bx, by, bz)
			vise.log(TAG .. "ask hidden: " .. table.concat(seen, " "))
			return true
		end
	end
	vise.log(TAG .. "ask hidden: " .. table.concat(seen, " "))
	table.insert(lines, F.L("> nothing hidden within 3 km", "orange"))
	return false
end

function F.ask_atm(lines: { Line }, px: number, py: number, pz: number)
	local bx, by, bz, d = F.place("atms", px, py, pz, 5000.0)
	vise.log(string.format("%sask atm: %s", TAG, if d ~= nil then tostring(math.floor(d)) .. " m" else "none"))
	if bx == nil or by == nil or bz == nil or d == nil then
		table.insert(lines, F.L("> no cash machine in 5 km", "orange"))
		return
	end
	F.ask.d = d
	table.insert(lines, F.L(string.format("> atm %d m %s", math.floor(d), F.compass(bx - px, by - py)), "green"))
	F.ask_way(lines, bx, by, bz)
end

function F.ask_short(lines: { Line }, px: number, py: number)
	local sites = F.sites()
	if not sites or not F.lx.has then
		table.insert(lines, F.L("> no exchange on this phone", "orange"))
		return
	end
	local best, bd = nil, math.huge
	for _, st in ipairs(sites) do
		if F.SITE_WORDS[st[3]] ~= nil and st[4] ~= "pump" then
			local d = math.sqrt((st[1] - px) ^ 2 + (st[2] - py) ^ 2)
			if d < bd then
				best, bd = st, d
			end
		end
	end
	if best == nil then
		table.insert(lines, F.L("> nothing listed near you", "orange"))
		return
	end
	table.insert(lines, F.L(string.format("> %s, %d m: %s", F.SITE_WORDS[best[3]][1], math.floor(bd), tostring(best[3])), "green"))
	F.ask.d = bd
	table.insert(lines, F.L("> short " .. tostring(best[3]) .. ", then rob it", "term"))
	table.insert(lines, F.L("> the news drops it 5 to 20%", "term"))
	table.insert(lines, F.L("> close the short, keep both", "term"))
end

function F.ask_run(i: number)
	local a = F.ask
	local q = F.ask_list()[i]
	if q == nil then
		return
	end
	local lines: { Line } = { F.L("$ decrypt \"" .. q[1] .. "\"", "term") }
	F.res_refresh()
	if F.low_power() then
		-- little memory, fewer tricks
		table.insert(lines, F.L("> not enough cpu / ram to think", "orange"))
		table.insert(lines, F.L("> defrag, reformat or a tech shop", "term"))
	else
		local ok, px, py, pz = F.here()
		local id = q[2]
		a.d, a.take = 0, 0
		if id == "self" then
			table.insert(lines, F.L(string.format("> cpu %d ram %d of %d", cpu, ram, F.cap()), "green"))
			table.insert(lines, F.L("> thinking wears me down", "term"))
			table.insert(lines, F.L("> far and rich answers cost more", "term"))
		elseif not ok then
			table.insert(lines, F.L("> no gps fix", "red"))
		elseif id == "score" then
			F.ask_score(lines, px, py, pz)
		elseif id == "hidden" then
			if not F.ask_hidden(lines, px, py, pz) then
				table.insert(lines, F.L("> but while you are here:", "term"))
				if F.sites() then
					F.ask_fuel(lines, px, py, pz)
				else
					F.ask_atm(lines, px, py, pz)
				end
			end
		elseif id == "fuel" then
			F.ask_fuel(lines, px, py, pz)
		elseif id == "atm" then
			F.ask_atm(lines, px, py, pz)
		elseif id == "short" then
			F.ask_short(lines, px, py)
		else
			local k = F.ASK_NEAR[id]
			if k ~= nil then
				F.ask_near(lines, k[1], k[2], px, py, pz)
			end
		end
		if ok or id == "self" then
			-- thinking is not free: a random bite, bigger the farther the answer lies and the richer the score
			local far = math.min(6, math.floor((a.d or 0) / 400))
			local rich = (a.take or 0) * 2
			local c1, c2 = math.random(2, 5) + far + rich, math.random(2, 5) + far + rich
			if F.eco() then
				c1, c2 = math.ceil(c1 / 2), math.ceil(c2 / 2)
			end
			if F.oc() then
				c1, c2 = c1 * 2, c2 * 2
			end
			if F.opt("skin") == 3 and F.tree.grown then
				c1, c2 = math.max(1, c1 - 2), math.max(1, c2 - 2) -- the grown tree shades the chips
			end
			cpu, ram = math.max(0, cpu - c1), math.max(0, ram - c2)
			F.res_save()
			table.insert(lines, F.L(string.format("> -%d cpu -%d ram", c1, c2), "orange"))
			vise.log(string.format("%sask cost: cpu %d ram %d (far %d, rich %d)", TAG, c1, c2, far, rich))
		end
	end
	a.out, a.t = lines, 0.0
	vise.log(string.format("%sask %d (%s): %d lines", TAG, i, q[1], #lines))
end

function F.ask_tick(dt: number)
	local a = F.ask
	local n = #F.ask_list()
	if a.sel > n then
		a.sel = 1
	end
	if a.out ~= nil then
		a.t += dt
		if hit.back or hit.left or ((hit.accept or hit.right or hit.act) and a.t > #a.out * F.pace()) then
			a.out = nil
		end
	elseif hit.back or hit.left then -- (v107: left is back a page too)
		screen = "home"
	elseif hit.up then
		a.sel = if a.sel > 1 then a.sel - 1 else n
		a.sel_at = anim_t
	elseif hit.down then
		a.sel = if a.sel < n then a.sel + 1 else 1
		a.sel_at = anim_t
	elseif hit.accept or hit.right or hit.act then
		F.ask_run(a.sel)
	end
end

-- What hack car does to the car, for the menu command and the prompt alike.
-- Gives back the tracker's kind (nil: none), whether it went, and whether the
-- key calls were taken.
function F.auto_do(veh: any): (string?, boolean, boolean)
	local rec = F.car_record(veh)
	local kind = F.tracker_on(veh)
	local day = F.game_day()
	F.auto_session = true
	if day >= 0 then
		F.auto_day = day
		pcall(vise.storage.set, "auto_day", day)
	end
	cpu, ram = math.max(0, cpu - F.AUTO_COST), math.max(0, ram - F.AUTO_COST)
	F.res_save()
	local gone, how = false, "no tracker"
	if kind ~= nil then
		gone, how = F.tracker_remove(veh)
		if gone then
			rec.hacked = true
			total_kills += 1
			pcall(vise.storage.set, "kills", total_kills)
			if F.tracker_item(veh) ~= nil then
				pending = { veh = veh, t = 0.0, again = 1.0 }
			end
		end
	end
	local ol, lock0 = call("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS", "h->i32", veh)
	local o1, e1 = call("VEHICLE::SET_VEHICLE_IS_STOLEN", "h,b->", veh, false)
	local o2, e2 = call("VEHICLE::SET_VEHICLE_HAS_BEEN_OWNED_BY_PLAYER", "h,b->", veh, true)
	local o3, e3 = call("VEHICLE::SET_VEHICLE_NEEDS_TO_BE_HOTWIRED", "h,b->", veh, false)
	local o4, e4 = call("VEHICLE::SET_VEHICLE_ALARM", "h,b->", veh, false)
	local o5, e5 = call("VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", veh, 1) -- 1: unlocked
	local ol2, lock1 = call("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS", "h->i32", veh)
	local okk = o1 and o2 and o3
	rec.keyed = okk
	vise.log(string.format("%shack car (game day %d, ai %d): tracker %s; key: not stolen %s, owned %s, no hot-wire %s, alarm off %s, unlock %s; door lock %s to %s",
		TAG, day, F.cap(), how, tostring(o1 or e1), tostring(o2 or e2), tostring(o3 or e3), tostring(o4 or e4), tostring(o5 or e5),
		tostring(ol and lock0), tostring(ol2 and lock1)))
	return kind, gone, okk
end

function F.auto_hack(veh: any)
	F.res_refresh()
	if F.tracker_on(veh) == nil and F.car_record(veh).keyed then
		home_note = "clean, and you hold the key"
		return
	elseif not F.auto_ok() then
		home_note = string.format("needs %d cpu / ram", F.AUTO_COST)
		return
	elseif F.low_power() then
		home_note = "not enough cpu / ram"
		return
	end
	local lines = { F.L("$ ./autohack --clone", "term"), F.L(string.format("> ai at %d%%: no games", F.cap()), "orange") }
	local kind, gone, okk = F.auto_do(veh)
	if kind ~= nil then
		for _ = 1, 5 do
			table.insert(lines, F.L("$ " .. F.shell_line(), "term"))
		end
		table.insert(lines, if gone then F.L("> " .. kind .. " tracker: DEAD", "green") else F.L("> the tracker did not answer", "red"))
		target_kind = kind
	else
		table.insert(lines, F.L("> no tracker on this one", "white"))
	end
	table.insert(lines, F.L("> sniffing key fob 0x" .. F.hx(4), "term"))
	for _ = 1, 6 do
		table.insert(lines, F.L("rolling code 0x" .. F.hx(4) .. " .. ok", "term"))
	end
	if okk then
		table.insert(lines, F.L("KEY CLONED", "green", true))
		table.insert(lines, F.L("> this one is yours now", "white"))
	else
		table.insert(lines, F.L("NO KEY", "red", true))
		table.insert(lines, F.L("> the fob did not answer", "white"))
	end
	table.insert(lines, F.L(string.format("> -%d cpu -%d ram", F.AUTO_COST, F.AUTO_COST), "orange"))
	table.insert(lines, F.L("# phone down", "pink"))
	target = veh
	F.show_console(okk, lines, 0.22 * F.link_mult(), 1.6)
end

-- The same thing from outside the car: on foot beside a car a line of our
-- own is drawn just above the game's CLONE KEY / SMASH WINDOW lines: a
-- button, the app's picture, HACK CAR. (The game's own prompt was tried
-- first, v58 to v60: it came up as a dot on the car's roof, not with the door
-- lines, and takes no picture.) Only for a bot grown to 125, and only while
-- the phone can pay for it.
F.cp = { veh = nil, wait = 0.0, seen = nil, said = false, pic = nil, pic_tried = false, sx = buffer.create(8), sy = buffer.create(8),
	b_hit = nil, b_where = nil, b_normal = nil, b_ent = nil }
F.CP_TEXT = "HACK CAR"
F.CP_EDGE = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 }, { -0.7, -0.7 }, { 0.7, -0.7 }, { -0.7, 0.7 }, { 0.7, 0.7 } }
F.CP_TEXT_Y = -0.14 -- the words against the pictures, in line heights (less: higher)
F.CP_REACH = 3.0 -- metres: how far the rays look for a car
F.CP_BONE_L, F.CP_BONE_R = vise.joaat("handle_dside_f"), vise.joaat("handle_pside_f")
F.CP_NEAR = 1.4 -- metres from the door handle: nearer than this the line shows
F.CP_BUTTON = "btn_dpad_left" -- the picture shown; the press is the menu's "left" (D-pad left, or the left arrow key)
-- Where the line goes, in 1920 x 1080 units from the door handle's place on
-- the screen (one line above the game's first), and its height.
F.CP_DX, F.CP_DY, F.CP_H = -14, -56, 29
-- The handle, from the car's own place: metres to the side, forward and up.
F.CP_SIDE, F.CP_FWD, F.CP_UP = 0.86, -0.25, 0.42 -- set from a screenshot beside the game's lines, 2026-12-17

function F.cp_drop()
	F.cp.veh = nil
end

-- The car beside the player: eight rays out from the body, round the
-- compass; of the vehicles hit, the one whose door handle is nearest (and
-- near enough, and whose key is not held yet). (The game's own
-- closest-car search gave nothing for a parked car, whatever its flags.)
function F.car_near(ped: any, px: number, py: number, pz: number): any?
	local c = F.cp
	if c.b_hit == nil then
		c.b_hit, c.b_where, c.b_normal, c.b_ent = buffer.create(8), buffer.create(32), buffer.create(32), buffer.create(32)
	end
	local best, best_d = nil, math.huge
	local tried = {}
	for i = 0, 7 do
		local a = i * math.pi / 4
		local okr, ray = call("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE", "v3,v3,i32,h,i32->i32", px, py, pz, px + math.cos(a) * F.CP_REACH,
			py + math.sin(a) * F.CP_REACH, pz - 0.2, 511, ped, 7)
		if okr and type(ray) == "number" and ray ~= 0 then
			buffer.writei32(c.b_hit, 0, 0)
			local oks = call("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->u32", ray, c.b_hit, c.b_where, c.b_normal, c.b_ent, false)
			if oks and buffer.readi32(c.b_hit, 0) ~= 0 then
				local e = string.sub(buffer.tostring(c.b_ent), 1, 16)
				if e ~= NO_HANDLE then
					local okv, is = call("ENTITY::IS_ENTITY_A_VEHICLE", "h->b", e)
					local rec = cars[e]
					if okv and is == true and not (rec ~= nil and rec.keyed) and not tried[e] then
						tried[e] = true
						local ax, ay = F.cp_handle(e, px, py)
						if ax ~= nil then
							local d = (px - ax) ^ 2 + (py - ay) ^ 2
							if d <= F.CP_NEAR ^ 2 and d < best_d then
								best, best_d = e, d
							end
						end
					end
				end
			end
		elseif not okr and c.seen ~= "fault" then
			c.seen = "fault"
			vise.log(TAG .. "hack car prompt: the ray call failed: " .. tostring(ray))
		end
	end
	return best
end

-- The front door handle on the player's side, in the world: x, y, the car's
-- own height, and which side (1 right, -1 left); nil when the car is gone.
function F.cp_handle(veh: any, px: number, py: number): (number?, number, number, number)
	local okv, vx, vy, vz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", veh, false)
	local okh, hd = call("ENTITY::GET_ENTITY_HEADING", "h->f32", veh) -- radians
	if not okv or not okh or type(vx) ~= "number" or type(vy) ~= "number" or type(vz) ~= "number" or type(hd) ~= "number" then
		return nil, 0, 0, 0
	end
	local rx, ry = math.cos(hd), math.sin(hd) -- the car's right
	local side = if (px - vx) * rx + (py - vy) * ry >= 0 then 1 else -1
	-- the handle's own bone where the car has one (the driver's side is the left)
	local c = F.cp
	local okb, bone = call("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", "h,u32->i32", veh, if side < 0 then F.CP_BONE_L else F.CP_BONE_R)
	if okb and type(bone) == "number" and bone >= 0 then
		local okp, bx, by, bz = call("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", veh, bone)
		if okp and type(bx) == "number" and type(by) == "number" and type(bz) == "number" and (bx ~= 0 or by ~= 0) and (bx - vx) ^ 2 + (by - vy) ^ 2 < 25 then
			if c.how ~= "bone" then
				c.how = "bone"
				vise.log(string.format("%shack car prompt: on the door handle bone %d (side %d), %.2f m from the car's middle, %.2f up", TAG, bone, side,
					math.sqrt((bx - vx) ^ 2 + (by - vy) ^ 2), bz - vz))
			end
			return bx, by, bz, side
		end
	end
	if c.how ~= "guess" then
		c.how = "guess"
		vise.log(string.format("%shack car prompt: no door handle bone (%s %s): placed from the car's middle", TAG, tostring(okb), tostring(bone)))
	end
	return vx + rx * side * F.CP_SIDE - math.sin(hd) * F.CP_FWD, vy + ry * side * F.CP_SIDE + math.cos(hd) * F.CP_FWD, vz + F.CP_UP, side
end

function F.car_prompt(dt: number)
	local c = F.cp
	c.wait -= dt
	if c.wait <= 0 then
		c.wait = 0.2
		if not c.said then
			c.said = true
			vise.log(string.format("%shack car prompt: ai %d (needs 125), can pay %s, low power %s", TAG, F.cap(), tostring(F.auto_ok()), tostring(F.low_power())))
		end
		local want = nil
		if F.cap() >= 125 and F.opt("door") == 2 and F.auto_ok() and not F.low_power() and not visible and not F.phone_out and lock_left <= 0 and F.current_vehicle() == nil then
			local ok, ped = call("PLAYER::PLAYER_PED_ID", "->h")
			-- not in a cinematic camera, and not once the player is on the way in
			local o1, cine = call("CAMERA::IS_CINEMATIC_CAM_RENDERING", "->b")
			local o2, idle = call("CAMERA::IS_CINEMATIC_IDLE_CAM_RENDERING", "->b")
			local o3, cut = call("ANIMSCENE::_IS_CUTSCENE_PLAYING", "->b")
			local o4, going = false, false
			local o5, locked = false, false
			if ok and ped ~= NO_HANDLE then
				o4, going = call("PED::IS_PED_GETTING_INTO_A_VEHICLE", "h->b", ped)
				o5, locked = call("PED::IS_PED_TRYING_TO_ENTER_A_LOCKED_VEHICLE", "h->b", ped)
			end
			local away = (o1 and cine == true) or (o2 and idle == true) or (o3 and cut == true) or (o4 and going == true) or (o5 and locked == true)
			if away and c.seen ~= "away" then
				c.seen = "away"
				vise.log(string.format("%shack car prompt hidden: cinematic %s, idle camera %s, cutscene %s, getting in %s, at a locked door %s", TAG, tostring(cine),
					tostring(idle), tostring(cut), tostring(going), tostring(locked)))
			end
			if ok and ped ~= NO_HANDLE and not away then
				local okc, px, py, pz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, false)
				if okc and type(px) == "number" and type(py) == "number" and type(pz) == "number" then
					local veh = F.car_near(ped, px, py, pz)
					if veh ~= nil then
						want = veh -- car_near gives only a car whose handle is near enough
					end
				end
			end
		end
		if want ~= nil and c.seen ~= want then
			c.seen = want
			local ol, lock = call("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS", "h->i32", want)
			vise.log(string.format("%shack car prompt shown for a car (door lock %s)", TAG, tostring(ol and lock)))
		end
		c.veh = want
	end
	local veh = c.veh
	local was_drawn = c.drawn
	c.drawn = false
	if veh == nil or visible or F.phone_out or lock_left > 0 then
		return
	end
	if hit.left and was_drawn then -- only a line that was on the screen can be pressed
		c.veh = nil
		F.res_refresh()
		if F.auto_ok() and not F.low_power() then
			local kind, gone, okk = F.auto_do(veh)
			if type(vise.gameui) == "table" and type(vise.gameui.notice) == "function" then
				local body = (if kind == nil then "No tracker. " elseif gone then "Tracker dead. " else "Tracker did not answer. ")
					.. (if okk then "Key cloned: the car is yours" else "The key fob did not answer")
				pcall(vise.gameui.notice, "toast", "Larp Bot", body, nil, 6)
			end
		end
		return
	end
	-- where the player is on the screen, each frame (the camera moves)
	local ok, ped = call("PLAYER::PLAYER_PED_ID", "->h")
	if not ok or ped == NO_HANDLE then
		return
	end
	local okc, px, py, pz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, false)
	if not okc or type(px) ~= "number" or type(py) ~= "number" or type(pz) ~= "number" then
		return
	end
	-- the game hangs its lines on the front door handle of the player's side:
	-- about the middle of the car's length, on its flank
	local ax, ay, vz, side = F.cp_handle(veh, px, py)
	if ax == nil then
		return
	end
	buffer.writef32(c.sx, 0, -1)
	buffer.writef32(c.sy, 0, -1)
	local oks, on = call("GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD", "v3,buf,buf->b", ax, ay, vz, c.sx, c.sy)
	local nx, ny = buffer.readf32(c.sx, 0), buffer.readf32(c.sy, 0)
	if not oks or on ~= true or nx ~= nx or ny ~= ny or nx < 0 or nx > 1 or ny < 0 or ny > 1 then
		if not c.off then
			c.off = true
			vise.log(string.format("%shack car prompt: no place on the screen (%s %s %s %s)", TAG, tostring(oks), tostring(on), tostring(nx), tostring(ny)))
		end
		return
	end
	if not c.pic_tried and icon_key ~= nil then
		c.pic_tried = true
		-- the tile's picture, as the phone loaded it (a second load of the file is refused)
		c.pic = F.icon_pic()
		vise.log(string.format("%shack car prompt: door handle at %.3f, %.3f of the screen (side %d); picture %s", TAG, nx, ny, side, tostring(c.pic ~= nil)))
	end
	Draw.begin_frame(dt)
	local vw, vh = vise.ui.viewport_size()
	Draw.set_screen(vw, vh)
	F.set_tone(false)
	Draw.clip(nil)
	local u = Draw.height() / 1080
	local hh = F.CP_H * u
	local x, y = nx * Draw.width() + F.CP_DX * u, ny * Draw.height() + F.CP_DY * u
	local okb, drawn = pcall(Draw.icon, F.CP_BUTTON, x, y, hh, hh)
	x += hh * 1.3
	if c.pic ~= nil then
		pcall(Draw.image, c.pic, x, y, hh, hh)
		x += hh * 1.3
	end
	local size = hh * 0.92
	-- a black edge all round, as the game's own lines have
	local e = 1.3 * u
	local ty = y + hh * F.CP_TEXT_Y
	for _, o in ipairs(F.CP_EDGE) do
		Draw.text(F.CP_TEXT, x + o[1] * e, ty + o[2] * e, { size = size, color = { 0, 0, 0, 1 }, face = "condensed" })
	end
	Draw.text(F.CP_TEXT, x, ty, { size = size, color = { 255, 255, 255, 1 }, face = "condensed" })
	Draw.end_frame()
	c.drawn = true
end

-- The nearest tech shop: the game's own list of places is asked for the
-- closest electronics store (a pawn shop if there is none), the map waypoint
-- is put on it, and walking in there on foot services the phone: processor
-- and memory back to full.
F.SHOP_KINDS = { { "electronics", 0x049177FE }, { "pawn", 0xAE8A0040 } }
F.shop = nil
F.shop_in = 0.0

function F.shop_route()
	F.res_refresh()
	if F.full() then
		home_note = "nothing to fix: all clean"
		return
	end
	local ok, ped = call("PLAYER::PLAYER_PED_ID", "->h")
	if not ok or ped == NO_HANDLE then
		return
	end
	local okc, px, py, pz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, false)
	if not okc or type(px) ~= "number" or type(py) ~= "number" or type(pz) ~= "number" then
		home_note = "no gps fix"
		return
	end
	for _, kind in ipairs(F.SHOP_KINDS) do
		local okl, loc = call("MISC::_FIND_CLOSEST_LOCATION_OF_TYPE", "v3,f32,u32->u32", px, py, pz, 100000.0, kind[2])
		vise.log(string.format("%stech shop search '%s': %s %s", TAG, kind[1], tostring(okl), tostring(loc)))
		if okl and type(loc) == "number" and loc ~= 0 then
			local okb, bx, by, bz = call("MISC::_GET_LOCATION_BLIP_COORDS", "u32,i32->v3", loc, 0)
			if okb and type(bx) == "number" and type(by) == "number" and type(bz) == "number" and (bx ~= 0 or by ~= 0) then
				local dist = math.sqrt((px - bx) ^ 2 + (py - by) ^ 2)
				local okw, errw = call("HUD::_SET_NEW_WAYPOINT_AT_COORD", "f32,f32,f32,i32->", bx, by, bz, 0)
				F.shop = { x = bx, y = by, z = bz, kind = kind[1] }
				home_note = string.format("%s shop %d m: route set", kind[1], math.floor(dist))
				vise.log(string.format("%stech shop: %s place %08X at %.0f, %.0f, %.0f, %d m away; waypoint %s", TAG, kind[1], loc, bx, by, bz, math.floor(dist),
					tostring(okw and true or errw)))
				return
			end
			vise.log(string.format("%stech shop: place %08X gave no spot (%s %s %s)", TAG, loc, tostring(okb), tostring(bx), tostring(by)))
		end
	end
	home_note = "no tech shop on the map"
end

-- Runs whether the app is up or not: has the player walked into the shop?
function F.shop_watch(dt: number)
	local s = F.shop
	if s == nil then
		return
	end
	F.shop_in -= dt
	if F.shop_in > 0 then
		return
	end
	F.shop_in = 0.5
	local ok, ped = call("PLAYER::PLAYER_PED_ID", "->h")
	if not ok or ped == NO_HANDLE then
		return
	end
	local okc, px, py, pz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, false)
	if not okc or type(px) ~= "number" or type(py) ~= "number" or type(pz) ~= "number" then
		return
	end
	if (px - s.x) ^ 2 + (py - s.y) ^ 2 <= 12 ^ 2 and math.abs(pz - s.z) <= 6 and F.current_vehicle() == nil then
		F.shop = nil
		call("MAP::SET_WAYPOINT_OFF", "->")
		F.res_refresh()
		if F.full() then
			home_note = "tech shop: nothing to fix"
			vise.log(TAG .. "tech shop reached with everything full: no service counted")
			return
		end
		local c0, r0, cap0 = cpu, ram, F.cap()
		F.visits += 1
		pcall(vise.storage.set, "shop_visits", F.visits - F.GROW_TEST)
		local cap = F.cap()
		cpu, ram = cap, cap
		F.res_save()
		local grew = cap > cap0
		local nxt = 0
		for _, g in ipairs(F.GROW) do
			if F.visits < g[1] then
				nxt = g[1] - F.visits
			end
		end
		home_note = if grew then string.format("the ai grew: %d%% now", cap) else string.format("serviced: %d%% (visit %d)", cap, F.visits)
		vise.log(string.format("%stech shop reached on foot (service %d): cpu %d to %d, ram %d to %d%s", TAG, F.visits, c0, cap, r0, cap,
			if grew then string.format("; the ai grew from %d to %d", cap0, cap) else ""))
		if type(vise.gameui) == "table" and type(vise.gameui.notice) == "function" then
			local body = if grew
				then string.format("The AI grew: processor and memory now hold %d%%%s", cap, if cap0 < 125 then ". New command: hack car" else "")
				elseif nxt > 0 then string.format("Phone serviced: %d%%. %d more services until the AI grows", cap, nxt)
				else string.format("Phone serviced: processor and memory at %d%%", cap)
			pcall(vise.gameui.notice, "toast", "Larp Bot", body, nil, 6)
		end
	end
end

-- Two hacks that are not about a car. Both run one of the hack's games.
-- ./cctv --wipe: at a place the game treats as a robbery site (its cameras
-- are part of the site) the bot loops the feeds: for three minutes the
-- witnesses' and the record's memory of the player is cleared every two
-- seconds, the calls the game's own scripts use to un-identify the player.
-- A failure sets the site's alarm off.
-- ./lights --kill: for a minute and a half the cars around the player go dark
-- one after another and the distant city lights are off. (No call was found
-- that switches street lamps.) Everything is put back at the end.
F.job = nil
F.cam = { left = 0.0, cool = 0.0, t = 0.0, site = 0, wipes = 0 }
F.dark = { left = 0.0, cool = 0.0, t = 0.0, cars = {}, n = 0 }
F.SIDE_COST = 15
F.DARK_FLAGS = { 70, 0, 2, 4, 6, 7, 23, 127 }

function F.side_pick(id: string)
	F.res_refresh()
	local st = if id == "cam" then F.cam else F.dark
	if st.left > 0 then
		home_note = string.format("%s: %d s left", if id == "cam" then "feeds looped" else "lights out", math.ceil(st.left))
		return
	elseif st.cool > 0 then
		home_note = string.format("cooling down: %d s", math.ceil(st.cool))
		return
	elseif F.low_power() then
		home_note = "not enough cpu / ram"
		return
	end
	if id == "cam" then
		st.site = 0
		local ok, px, py, pz = F.here()
		if ok then
			-- (v106: 150 m, not 50: a shop's site point is not always at its door. When
			-- there is none, the log says how far the nearest one is, to learn the reach.)
			local oks, site = call("SCRIPT::_GET_NEAREST_ROBBERY_SITE", "v3,f32,b,b->u32", px, py, pz, 150.0, false, false)
			vise.log(string.format("%scctv: nearest robbery site within 150 m: %s (call ok %s)", TAG, tostring(site), tostring(oks)))
			if oks and type(site) == "number" then
				if site == 0 then
					local far = "none within 2 km"
					for _, reach in ipairs({ 300.0, 600.0, 2000.0 }) do
						local okf, s2 = call("SCRIPT::_GET_NEAREST_ROBBERY_SITE", "v3,f32,b,b->u32", px, py, pz, reach, false, false)
						if okf and type(s2) == "number" and s2 ~= 0 then
							far = string.format("nearest within %d m", reach)
							break
						end
					end
					vise.log(TAG .. "cctv: no site in reach; " .. far)
					home_note = "no cameras within 150 m"
					return
				end
				st.site = site
			end
		end
	end
	local cost = F.SIDE_COST * (if F.oc() then 2 else 1)
	cpu, ram = math.max(0, cpu - cost), math.max(0, ram - cost)
	F.res_save()
	F.job = id
	target, target_kind = nil, "advanced"
	stages = { if not r1_ok then "wave" elseif id == "cam" then "cams" elseif math.random() < 0.5 then "ai" else "wave" }
	stage_i = 1
	vise.log(string.format("%s%s hack started: game %s (cpu %d, ram %d)", TAG, id, stages[1], cpu, ram))
	F.stage_begin()
end

function F.side_won()
	local id = F.job
	F.job = nil
	game = "idle"
	local long = if F.oc() then 2 else 1
	if id == "cam" then
		F.cam.left, F.cam.t, F.cam.wipes = 180.0 * long, 0.0, 0
		vise.log(string.format("%scctv: feeds looped for %d s", TAG, 180 * long))
		F.show_console(true, {
			F.L("$ ./cctv --wipe", "term"), F.L("> feed spliced: loop running", "green"), F.L(string.format("> footage wiped for %d:00", 3 * long), "green"),
			F.L("> cloud cams: delayed only", "orange"), F.L("# do your thing. then leave.", "term"),
		}, 0.3, 2.5)
	else
		F.dark.left, F.dark.t, F.dark.cars, F.dark.n = 90.0 * long, 0.0, {}, 0
		F.dark.try, F.dark.flag, F.dark.said, F.dark.dry = 0, nil, false, 0
		local okl = call("GRAPHICS::DISABLE_LODLIGHTS", "b->", true)
		vise.log(TAG .. "lights: out for " .. tostring(90 * long) .. " s (distant lights call ok " .. tostring(okl) .. ")")
		F.show_console(true, {
			F.L("$ ./lights --kill", "term"), F.L("> breaker tripped: grid dark", "green"), F.L("> cars nearby going dark", "green"),
			F.L(if long == 2 then "> back on in 3:00" else "> back on in 1:30", "orange"), F.L("# move.", "term"),
		}, 0.3, 2.5)
	end
end

function F.side_failed(why: string)
	local id = F.job
	F.job = nil
	local st = if id == "cam" then F.cam else F.dark
	st.cool = 120.0
	local law = "none"
	if id == "cam" then
		local okp, ped = call("PLAYER::PLAYER_PED_ID", "->h")
		if st.site ~= 0 and okp and ped ~= NO_HANDLE then
			local oka = call("SCRIPT::_TRIGGER_ROBBERY_SITE_ALARM", "u32,h->", st.site, ped)
			law = "site alarm (call ok " .. tostring(oka) .. ")"
		else
			law = F.alert_police(1, false)
		end
	end
	vise.log(string.format("%s%s hack failed (%s); law: %s; cooling 120 s", TAG, tostring(id), why, law))
	F.show_console(false, {
		F.L(if id == "cam" then "!! SPLICE REJECTED" else "!! BREAKER HELD", "red", true), F.L("> " .. why, "white"),
		F.L(if id == "cam" then "> the site's alarm is ringing" else "> the grid stays lit", "orange"),
		F.L("> tool cooling 2:00", "white"), F.L("# connection closing...", "term"),
	}, 0.3, 2.5)
end

function F.dark_end()
	local d = F.dark
	local back = 0
	for veh in pairs(d.cars) do
		local oke, there = call("ENTITY::DOES_ENTITY_EXIST", "h->b", veh)
		if oke and there == true then
			call("VEHICLE::_SET_VEHICLE_LIGHTS_FORCED_OFF", "h,b->", veh, false)
			call("VEHICLE::SET_VEHICLE_LIGHTS", "h,i32->", veh, 0)
			back += 1
		end
	end
	call("GRAPHICS::DISABLE_LODLIGHTS", "b->", false)
	vise.log(string.format("%slights: back on (%d cars had gone dark, %d still there; %d looks for a car, search flag %s)", TAG, d.n, back, d.try or 0,
		tostring(d.flag)))
	d.left, d.cars, d.n, d.cool = 0.0, {}, 0, 240.0
end

-- Runs every tick, app open or not: the two effects while their time lasts.
function F.side_tick(dt: number)
	local c, d = F.cam, F.dark
	-- an overclocked chip burns while the app is up: a point of each every six seconds
	if visible and F.oc() and screen ~= "boot" then
		F.oc_t = (F.oc_t or 0) + dt
		if F.oc_t >= 6 then
			F.oc_t = 0
			if cpu > DRAINED or ram > DRAINED then
				cpu, ram = math.max(DRAINED, cpu - 1), math.max(DRAINED, ram - 1)
				F.res_save()
			end
		end
	end
	c.cool, d.cool = math.max(0, c.cool - dt), math.max(0, d.cool - dt)
	if c.left > 0 then
		c.left -= dt
		c.t -= dt
		if c.t <= 0 then
			-- (v101 cleared witnesses and the record every two seconds: the description still went out.)
			-- Twice a second, what took the face and clothes marks off for the plain star:
			-- witnesses dropped, the radio description cancelled, the law's hold on the ped cleared.
			c.t = 0.5
			local okp, ped = call("PLAYER::PLAYER_PED_ID", "->h")
			if okp and ped ~= NO_HANDLE then
				if c.wipes == 0 then
					c.first = F.law_known(ped)
				end
				call("LAW::_ABSOLVE_PED_FROM_WITNESSES", "h,u32,b->", ped, 0, true)
				call("AUDIO::CANCEL_ALL_POLICE_REPORTS", "->")
				call("LAW::_CLEAR_PED_LAW_JURISDICTION", "h,u32->", ped, LAW_FACTION)
				call("LAW::_CLEAR_PED_LAW_JURISDICTION", "h,u32->", ped, 0)
				call("LAW::_CLEAR_CRIME_RECORD_FOR_PED", "h,b->", ped, true)
				c.wipes += 1
				if c.wipes % 40 == 0 then
					vise.log(string.format("%scctv: %d s left; the law knows (%s)", TAG, math.ceil(c.left), F.law_known(ped)))
				end
			end
		end
		if c.left <= 0 then
			c.left, c.cool = 0.0, 300.0
			local okp, ped = call("PLAYER::PLAYER_PED_ID", "->h")
			vise.log(string.format("%scctv: feeds live again after %d wipes; the law knew (%s) at the start, (%s) at the end", TAG, c.wipes, tostring(c.first),
				if okp and ped ~= NO_HANDLE then F.law_known(ped) else "?"))
			if type(vise.gameui) == "table" and type(vise.gameui.notice) == "function" then
				pcall(vise.gameui.notice, "toast", "Larp Bot", "Camera feeds are live again", nil, 5)
			end
		end
	end
	if d.left > 0 then
		d.left -= dt
		d.t -= dt
		if d.t <= 0 and d.n < 40 then
			d.t = 0.2
			local ok, px, py, pz = F.here()
			if ok then
				-- (v105 asked with search flag 0 only and found no car in a whole run, seen
				-- 2026-12-17. The flag says which cars count; until one answers, each look
				-- tries the next, and the one that finds a car is kept and logged.)
				d.try = (d.try or 0) + 1
				local fl = d.flag or F.DARK_FLAGS[(d.try - 1) % #F.DARK_FLAGS + 1]
				local okv, veh = call("VEHICLE::GET_RANDOM_VEHICLE_IN_SPHERE", "v3,f32,u64,i32->h", px, py, pz, 60.0, 0, fl)
				local found = okv and veh ~= nil and veh ~= NO_HANDLE and veh ~= 0
				if found and d.flag == nil then
					d.flag = fl
					vise.log(string.format("%slights: a car answered search flag %d (look %d)", TAG, fl, d.try))
				end
				if found and not d.cars[veh] then
					d.cars[veh] = true
					d.n += 1
					local okf = call("VEHICLE::_SET_VEHICLE_LIGHTS_FORCED_OFF", "h,b->", veh, true)
					local okf2 = call("VEHICLE::SET_VEHICLE_LIGHTS", "h,i32->", veh, 1) -- 1: off whatever the driver wants
					if d.n == 1 then
						vise.log(string.format("%slights: first car dark (forced-off call ok %s, lights-off call ok %s)", TAG, tostring(okf), tostring(okf2)))
					end
					d.dry = 0
				elseif okv and d.flag ~= nil then
					d.dry = (d.dry or 0) + 1
					if d.dry >= 25 then
						d.flag, d.dry = nil, 0 -- nothing new from this flag: try the others again
					end
				elseif not okv and not d.said then
					d.said = true
					vise.log(TAG .. "lights: the nearby-car call failed: " .. tostring(veh))
				end
			end
		end
		if d.left <= 0 then
			F.dark_end()
			if type(vise.gameui) == "table" and type(vise.gameui.notice) == "function" then
				pcall(vise.gameui.notice, "toast", "Larp Bot", "The lights are back on", nil, 5)
			end
		end
	end
end

-- Overclock's mark: a yellow lightning bolt that runs on the spot, flickering,
-- with speed lines streaming off behind it. s: the bolt's width.
F.C_BOLT = { 255, 222, 40, 1 }

function F.draw_bolt(bx: number, by: number, s: number)
	local t = anim_t
	local lean = math.sin(t * 14) * s * 0.06 -- it shakes as it runs
	for i = 0, 2 do
		local k = (t * 2.6 + i * 0.37) % 1
		Draw.rect(bx - s * (0.25 + k * 0.9), by + s * (0.25 + i * 0.5), s * 0.45, s * 0.1, { F.C_BOLT[1], F.C_BOLT[2], F.C_BOLT[3], 0.75 * (1 - k) })
	end
	if math.floor(t * 8) % 8 == 7 then
		return -- a flicker: the bolt is out for an eighth of a second
	end
	local c = F.C_BOLT
	bx += lean
	Draw.rect(bx + s * 0.5, by, s * 0.45, s * 0.42, c)
	Draw.rect(bx + s * 0.3, by + s * 0.36, s * 0.45, s * 0.36, c)
	Draw.rect(bx + s * 0.05, by + s * 0.66, s * 0.9, s * 0.2, c)
	Draw.rect(bx + s * 0.4, by + s * 0.8, s * 0.42, s * 0.36, c)
	Draw.rect(bx + s * 0.25, by + s * 1.1, s * 0.36, s * 0.34, c)
	Draw.rect(bx + s * 0.12, by + s * 1.4, s * 0.24, s * 0.3, c)
end

-- The reformat can be hurried. Overclock halves it from the start. The wizard
-- casts haste every twelve seconds and takes six off the clock; the tree puts
-- out a leaf every fifteen and its shade takes three off, up to eight with a
-- grown garden. Both work whether the app is up or not.
F.fmt = { t = 0.0, flash = 0.0, cut = 0, n = 0, took = 0 }

function F.fmt_seconds(): number
	return FORMAT_SECONDS * (if F.oc() then 0.5 else 1)
end

function F.fmt_boost(dt: number)
	local f = F.fmt
	f.flash = math.max(0, f.flash - dt)
	local skin = F.opt("skin")
	local r = if skin > 3 then F.ram_call("fmt", skin - 3, dt, lock_left, lock_total) else nil
	if type(r) == "table" and lock_left > 8 then
		lock_left = math.max(1, lock_left - r[1])
		f.took += r[1]
		if r[2] then
			f.n += 1
			table.insert(fmt_buf, F.L(r[2], "term"))
			if #fmt_buf > 9 then
				table.remove(fmt_buf, 1)
			end
		end
	end
	if skin ~= 2 and skin ~= 3 then
		return
	end
	f.t += dt
	if f.t < (if skin == 2 then 12.0 else 15.0) or lock_left <= 8 then
		return
	end
	f.t = 0.0
	local cut = if skin == 2 then 6 else 3 + math.min(5, F.tree.growth // 3)
	lock_left = math.max(1, lock_left - cut)
	f.flash, f.cut = 1.6, cut
	f.n += 1
	f.took += cut
	table.insert(fmt_buf, F.L(if skin == 2 then string.format("wizard: cast haste.sh  -%ds", cut) else string.format("garden: new leaf, shade  -%ds", cut), "term"))
	while #fmt_buf > 9 do
		table.remove(fmt_buf, 1)
	end
end

function F.home_pick()
	home_note = ""
	local id = F.row_ids()[selected]
	if id == "cam" or id == "dark" then
		F.side_pick(id)
		return
	elseif type(id) == "string" and string.sub(id, 1, 4) == "ram:" then
		local res = F.ram_call("pick", string.sub(id, 5), F.ram_info())
		if res == true then
			F.ram.ops = nil
			screen = "ram"
		else
			home_note = if type(res) == "string" then res else "addon not answering"
		end
		return
	elseif id == "lx" then
		F.lx_pick()
		return
	elseif id == "ask" then
		F.ask.out, F.ask.sel = nil, 1
		screen = "ask"
		return
	elseif id == "set" then
		screen = "set"
		return
	elseif type(id) ~= "number" then
		return
	end
	if selected == 5 then
		F.defrag_start()
		return
	end
	if selected == 6 then
		F.shop_route()
		return
	end
	if selected == 3 then
		F.res_refresh()
		if F.full() then
			home_note = "chips cool, memory clean"
			return
		end
		local secs = F.fmt_seconds()
		lock_left, lock_total, lock_kind = secs, secs, "FMT"
		fmt_buf = { F.L("$ mkfs.ram --cool", "term"), F.L(string.format("> app locked %d:%02d", secs // 60, secs % 60), "term") }
		if F.oc() then
			table.insert(fmt_buf, F.L("> overclock: twice as fast", "term"))
		end
		F.fmt.t, F.fmt.flash, F.fmt.n, F.fmt.took = 0.0, 0.0, 0, 0
		screen = "locked"
		crash_in = 0
		vise.log(string.format("%sreformat started (cpu %d, ram %d): app shut for %d s (overclock %s, bot %d)", TAG, cpu, ram, secs, tostring(F.oc()),
			F.opt("skin")))
		return
	end
	local veh = F.current_vehicle()
	if veh == nil then
		home_note = "get in a vehicle first"
		return
	end
	if selected == 7 then
		F.auto_hack(veh)
		return
	end
	if selected == 2 then
		F.brute_refresh()
		local kind = F.tracker_on(veh)
		if kind == nil then
			home_note = if F.car_record(veh).hacked then "already clean: you hacked it" else "no tracker on this one"
		elseif not brute_ok then
			home_note = string.format("needs %d cpu / ram", F.BRUTE_COST)
		elseif F.low_power() then
			home_note = "not enough cpu / ram"
		else
			F.brute_force(veh, kind)
		end
		return
	end
	if selected == 4 then
		local ok, how = F.tracker_fit_for_test(veh)
		home_note = if ok then "advanced tracker fitted" else "could not fit one"
		if ok then
			F.car_record(veh).hacked = false
		end
		vise.log(TAG .. "test fit: " .. (if ok then "worked" else "did NOT work") .. " (" .. how .. ")")
		return
	end
	local kind = F.tracker_on(veh)
	if kind == nil then
		home_note = if F.car_record(veh).hacked then "already clean: you hacked it" else "no tracker on this one"
		return
	end
	target, target_kind = veh, kind
	-- the newer games need R1; until a press of it has been seen, the older ones stand in
	-- one game a hack, drawn at random: the carrier match, the ai crack in one of its
	-- four ways, or the camera tag. Until R1 has been seen, the carrier match (it needs no R1).
	stages = { if not r1_ok then "wave" else ({ "wave", "ai", "cams" })[math.random(1, 3)] }
	stage_i = 1
	do
		local okp, pp = call("PLAYER::PLAYER_PED_ID", "->h")
		if okp and pp ~= NO_HANDLE then
			vise.log(TAG .. "before the hack the law knew (" .. F.law_known(pp) .. ")")
		end
	end
	vise.log(string.format("%shack started: %s tracker, games %s, earlier fails on this car %d", TAG, kind, table.concat(stages, " then "),
		F.car_record(veh).fails))
	F.stage_begin()
end

-- While the app is up the phone's other apps are locked, so a press that
-- also reaches the home screen under the app cannot open one of them (seen
-- 2026-12-16: another app was open when the hack app closed). They are
-- unlocked again when the app closes. Switching the game's buttons off
-- instead was tried twice: it also cut the app off from the pad.
local locked_apps: { number } = {}

function F.apps_unlock()
	if #locked_apps == 0 or type(vise.gameui) ~= "table" or type(vise.gameui.phone) ~= "table" then
		locked_apps = {}
		return
	end
	local n = 0
	for _, id in ipairs(locked_apps) do
		local ok, res = pcall(vise.gameui.phone.app_lock, id, false)
		if ok and res == true then
			n += 1
		end
	end
	vise.log(string.format("%sphone apps unlocked again: %d of %d", TAG, n, #locked_apps))
	locked_apps = {}
end

function F.apps_lock()
	F.apps_unlock()
	if type(vise.gameui) ~= "table" or type(vise.gameui.phone) ~= "table" then
		return
	end
	local phone = vise.gameui.phone
	local ok, apps, why = pcall(phone.home_apps)
	if not ok or type(apps) ~= "table" then
		vise.log(TAG .. "phone apps not listed (" .. tostring(if ok then why else apps) .. "): other apps stay open to presses")
		return
	end
	local bad: string? = nil
	for _, a in ipairs(apps) do
		if type(a) == "table" and a.id ~= phone_tile and a.tile_id ~= phone_tile and a.display_name ~= "Larp Bot" and a.locked ~= true then
			local done = false
			for _, key in ipairs({ a.id, a.tile_id, a.label_hash }) do
				if not done and type(key) == "number" then
					local okl, res, err = pcall(phone.app_lock, key, true)
					if okl and res == true then
						table.insert(locked_apps, key)
						done = true
					else
						bad = tostring(if okl then err else res)
					end
				end
			end
			if not done then
				F.say_once("app-" .. tostring(a.slot), string.format("app not locked: id %s tile %s label %s slot %s custom %s name %s (%s)", tostring(a.id),
					tostring(a.tile_id), tostring(a.label_hash), tostring(a.slot), tostring(a.custom), tostring(a.display_name), tostring(bad)))
			end
		end
	end
	vise.log(string.format("%sphone apps locked while the app is up: %d of %d%s", TAG, #locked_apps, #apps, if bad ~= nil then ", refused: " .. bad else ""))
end

-- ------------------------------------------------ the phone's own hints --
-- The phone shows its own button words at the bottom right (REMINDERS,
-- SELECT, EXIT) and they stay there while this app is up. Nothing a script
-- can reach moves them (tried in play 2026-12-17: the phone side's
-- label_watch and label_show, the phone's mode, the game's prompt types;
-- VISE::_SET_TEXT_LABEL is not offered because larp itself holds the game's
-- text lookup). So larp does it: a larp with the text table shows the words
-- of larp-text.ini (beside larp.exe) in place of the game's while a script
-- has switched the table on. The switch is asking the game whether a text
-- key exists that larp takes as a command: 0x4C545801 on, 0x4C545800 off.
-- On a larp without the table the question is only answered "no".
local HINT = {
	up = false,
	phone_was = false,
	stock = false, -- the tile is tied to one of the phone's own apps
	stock_tried = false,
	by_tile = false,
	held = false,
	cool = 0.0,
	check_in = 0.0,
	said = {} :: { [string]: boolean },
}

-- On a build that leaves the game's text lookup to VISE (VODKA and the stock
-- larp builds: their vise.log says VISE::_SET_TEXT_LABEL is ready), the same
-- is done from here: the keys of larp-text.ini (every "Reminders" and every
-- "Select") are given a blank text while the table would be on, and handed
-- back when it goes off. On our own larp the call is not offered and fails
-- quietly; the switch below does the work there.
F.HINT_KEYS = { 0x1707082C, 0x243FDE89, 0x3C95E548, 0xA7AC69F8, 0x6DABC317, 0x6E43D321, 0xA581DCEC, 0xC71A773D, 0xD7ED7F0C, 0xDF9FDD6F, 0xEE2A6A67,
	0x6106A513, 0x63351E27, 0x6C5C105F }

function F.hints_labels(on: boolean)
	local done, err, empty = 0, nil, 0
	for _, key in ipairs(F.HINT_KEYS) do
		local ok, res
		if on then
			-- an empty text, as a buffer holding only its end mark (v111's empty string was refused for every key)
			ok, res = call("VISE::_SET_TEXT_LABEL", "u32,buf->b", key, buffer.create(1))
			if not (ok and res == true) then
				ok, res = call("VISE::_SET_TEXT_LABEL", "u32,str->b", key, "")
			end
			if ok and res == true then
				empty += 1
			else
				ok, res = call("VISE::_SET_TEXT_LABEL", "u32,str->b", key, " ")
			end
		else
			ok, res = call("VISE::_CLEAR_TEXT_LABEL", "u32->b", key)
		end
		if ok and res == true then
			done += 1
		elseif not ok then
			err = res
		end
	end
	local key = (if on then "blank " else "back ") .. tostring(done) .. "/" .. tostring(empty) .. (if err ~= nil then " " .. tostring(err) else "")
	if HINT.said[key] == nil then
		HINT.said[key] = true
		vise.log(string.format("%shints: the game's Reminders / Select words %s: %d of %d keys%s", TAG, if on then string.format("blanked through VISE (%d as an empty text)", empty) else "given back", done,
			#F.HINT_KEYS, if err ~= nil then " (" .. tostring(err) .. ")" else ""))
	end
end

function F.hints_put(on: boolean)
	if on == HINT.up then
		return
	end
	F.hints_labels(on)
	local ok, err = call("HUD::DOES_TEXT_LABEL_EXIST", "u32->b", if on then 0x4C545801 else 0x4C545800)
	local key = (if on then "on" else "off") .. (if ok then "" else " failed " .. tostring(err))
	if HINT.said[key] == nil then
		HINT.said[key] = true
		vise.log(TAG .. "hints: larp's text table asked " .. key)
	end
	HINT.up = on
end

function F.hints_free()
	if HINT.up then
		F.hints_put(false)
	end
end

function F.close_app(why: string)
	F.apps_unlock()
	if HINT.up then
		F.hints_put(false)
	end
	HINT.cool = 2.0
	visible = false
	screen = "home"
	game = "idle"
	off_phone = false
	hold_reading = false
	surface_release()
	vise.log(TAG .. "closed (" .. why .. "), presses read while open: " .. presses)
	presses = 0
end

-- ---------------------------------------------------------------- drawing --
-- UI units: the screen is 1080 high. Colours are r, g, b 0..255 and alpha 0..1.

local C_BG = { 4, 6, 8, 1 }
local C_PANEL = { 16, 30, 26, 0.95 }
local C_PINK = { 255, 56, 148, 1 }
local C_CYAN = { 64, 232, 224, 1 }
local C_ORANGE = { 255, 160, 48, 1 }
local C_WHITE = { 255, 255, 255, 1 }
local C_DIM = { 110, 170, 140, 1 }
local C_RED = { 255, 72, 64, 1 }
local C_GREEN = { 96, 240, 140, 1 }
local C_GRID = { 255, 255, 255, 0.045 }
local C_INK = { 20, 8, 24, 1 } -- text on a pink row
local C_TERM = { 80, 255, 150, 1 } -- terminal green

-- The phone's display takes colours as linear light and shows them brighter
-- than the screen does: what is drawn into it is darkened to match (measured
-- on a screenshot: a near-black backdrop came out mid purple without this).
local C_BODY = { 218, 119, 86, 1 } -- the mascot, the working line
local PALETTE = { C_BG, C_PANEL, C_PINK, C_CYAN, C_ORANGE, C_WHITE, C_DIM, C_RED, C_GREEN, C_INK, C_TERM, C_BODY, C_LEAF, F.C_BOLT }
local PALETTE_BASE: { { number } } = {}
for i, c in ipairs(PALETTE) do
	PALETTE_BASE[i] = { c[1], c[2], c[3] }
end
local toned: boolean? = nil

function F.set_tone(for_display: boolean)
	if toned == for_display then
		return
	end
	toned = for_display
	for i, c in ipairs(PALETTE) do
		local b = PALETTE_BASE[i]
		for k = 1, 3 do
			c[k] = if for_display then 255 * (b[k] / 255) ^ 2.2 * 0.8 else b[k]
		end
	end
end

-- Where the phone's screen sits when the phone is out, as parts of the screen
-- (measured on a 16:9 screenshot). VISE's own figure is used only when a
-- script or the user has set one that differs from its built-in guess.
local SCREEN = { x = 0.5708, y = 0.2241, w = 0.2010, h = 0.6315 }
-- The phone is held a little turned, so its screen is not square to ours: the
-- backdrop is laid in upright strips that follow the screen's top and bottom
-- edges. Left and right edge as parts of the width; top and bottom at the left
-- and at the right as parts of the height.
local GLASS = { left = 0.5664, right = 0.7800, top_l = 0.2167, top_r = 0.2000, bottom_l = 0.8611, bottom_r = 0.8667 }
local STRIPS = 24

function F.draw_glass(color: any)
	local W, H = Draw.width(), Draw.height()
	local x0, x1 = GLASS.left * W, GLASS.right * W
	local sw = (x1 - x0) / STRIPS
	for i = 0, STRIPS - 1 do
		local t = (i + 0.5) / STRIPS
		local top = (GLASS.top_l + (GLASS.top_r - GLASS.top_l) * t) * H
		local bottom = (GLASS.bottom_l + (GLASS.bottom_r - GLASS.bottom_l) * t) * H
		Draw.rect(x0 + i * sw, top, sw + 0.5, bottom - top, color)
	end
end

function F.phone_rect(): (number, number, number, number)
	local nx, ny, nw, nh = SCREEN.x, SCREEN.y, SCREEN.w, SCREEN.h
	if type(vise.gameui) == "table" and type(vise.gameui.phone) == "table" then
		local ok, rx, ry, rw, rh = pcall(vise.gameui.phone.screen_rect)
		if ok and type(rx) == "number" and type(ry) == "number" and type(rw) == "number" and type(rh) == "number"
			and math.abs(rx - 0.775) > 0.001 then
			nx, ny, nw, nh = rx, ry, rw, rh
		end
	end
	local W, H = Draw.width(), Draw.height()
	return nx * W, ny * H, nw * W, nh * H
end

-- ------------------------------------------------- the phone's own display --
-- The app is drawn into the phone's display itself, the way VICEHUSTLING's
-- TRAP app does it (thanks to that mod's source for showing how): a surface is
-- asked of the game, put on the phone in the player's hand, and everything is
-- drawn into it with the game's own sprite call. Where the phone cannot be
-- found, or the game gives no surface, the app is drawn over the phone instead.

local USE_SURFACE = true
local game_surface = -1 -- the game's own surface on the phone, once seen
local SURF_W, SURF_H = 690, 1206
local SURF = { id = -1, ent = nil :: any, fails = 0, back = 1, look_in = 0.0, found = nil :: any, check_in = 0.0, reputs = 0 }

function F.phone_entity(dt: number): any?
	if SURF.found ~= nil and vise.native.handle_valid(SURF.found) then
		return SURF.found
	end
	SURF.found = nil
	SURF.look_in -= dt
	if SURF.look_in > 0 then
		return nil
	end
	SURF.look_in = 0.3
	local okp, ped = call("PLAYER::PLAYER_PED_ID", "->h")
	if not okp or ped == NO_HANDLE then
		return nil
	end
	local okm, model = call("MOBILE::_GET_MOBILE_PHONE_MODEL_FOR_PED", "h->u64", ped)
	if not okm or model == nil or model == 0 then
		F.say_once("phone-model", "the game does not say which phone this is: drawn over the phone")
		return nil
	end
	for _, name in ipairs({ "ENTITY::_GET_ENTITY_ATTACHED_TO_PED_RIGHT_HAND", "ENTITY::_GET_ENTITY_ATTACHED_TO_PED_LEFT_HAND" }) do
		local ok, e = call(name, "h->h", ped)
		if ok and e ~= nil and e ~= NO_HANDLE and vise.native.handle_valid(e) then
			local ok2, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", e)
			if ok2 and m == model then
				SURF.found = e
				F.say_once("phone-hand", "phone found in a hand")
				return e
			end
		end
	end
	-- in a vehicle it is in neither hand: the nearest thing of the phone's model
	local okc, px, py, pz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, false)
	if okc and type(px) == "number" then
		for _, mission in ipairs({ false, true }) do
			local ok, e = call("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "v3,f32,u64,u64,b->h", px, py, pz, 3.0, model, 0, mission)
			if ok and e ~= nil and e ~= NO_HANDLE and vise.native.handle_valid(e) then
				SURF.found = e
				F.say_once("phone-near", "phone found as the nearest object of its model")
				return e
			end
		end
	end
	F.say_once("phone-none", "phone not found (model " .. tostring(model) .. "): drawn over the phone")
	return nil
end

function F.surface_put(ent: any, id: number)
	call("GRAPHICS::_UPDATE_RENDER_TARGET_ON_ENTITY", "h,i32,i32->i32", ent, 0, id)
end

function F.surface_on(ent: any): number
	local ok, id = call("HUD::_GET_ENTITY_RENDER_TARGET_ID", "h,i32->i32", ent, 0)
	return if ok and type(id) == "number" then id else -1
end

-- Gives the display back to the game. Our surface is KEPT for the next time
-- the app opens: letting it go and asking for a new one each time left the
-- display blank from the second opening on (seen 2026-12-16).
surface_release = function()
	if SURF.ent ~= nil then
		local back = game_surface > 0 and vise.native.handle_valid(SURF.ent)
		if back then
			F.surface_put(SURF.ent, game_surface)
		end
		vise.log(string.format("%sdisplay given back (the game's %d put back: %s; ours %d kept; put again %d times while open)", TAG, game_surface,
			tostring(back), SURF.id, SURF.reputs))
	end
	SURF.ent = nil
	SURF.found = nil -- the phone is looked for afresh next time
	SURF.look_in = 0
end

-- Only when the script is unloaded.
function F.surface_free()
	surface_release()
	if SURF.id >= 0 then
		call("GRAPHICS::_DEALLOCATE_RENDER_TARGET", "i32->", SURF.id)
		SURF.id = -1
	end
end

-- True when our surface is on the phone's display this tick.
function F.surface_step(dt: number): boolean
	if not USE_SURFACE or SURF.fails >= 3 then
		return false
	end
	local ent = F.phone_entity(dt)
	if ent == nil then
		surface_release()
		return false
	end
	if SURF.id < 0 then
		local ok, id = call("GRAPHICS::_ALLOCATE_RENDER_TARGET", "i32,i32,i32,b->i32", SURF_W, SURF_H, 28, false)
		if not ok or type(id) ~= "number" or id < 0 then
			SURF.fails += 1
			vise.log(TAG .. "no surface for the phone's display (" .. tostring(id) .. "): drawn over the phone")
			return false
		end
		SURF.id = id
		local okb, back = call("HUD::GET_DEFAULT_SCRIPT_RENDERTARGET_RENDER_ID", "->i32")
		SURF.back = if okb and type(back) == "number" then back else 1
	end
	if SURF.ent ~= ent then
		local was = F.surface_on(ent)
		if was > 0 and was ~= SURF.id then
			game_surface = was -- remembered: a later look can come back with ours
		end
		F.surface_put(ent, SURF.id)
		SURF.ent = ent
		SURF.check_in = 0.5
		SURF.reputs = 0
		vise.log(string.format("%ssurface %d put on the phone's display (it had %d, the game's own is %d, reads %d after, default target %d)", TAG,
			SURF.id, was, game_surface, F.surface_on(ent), SURF.back))
	else
		-- the game can put its own surface back (a new page, a notification):
		-- look twice a second and put ours on again
		SURF.check_in -= dt
		if SURF.check_in <= 0 then
			SURF.check_in = 0.5
			local now = F.surface_on(ent)
			if now ~= SURF.id then
				if now > 0 then
					game_surface = now
				end
				F.surface_put(ent, SURF.id)
				SURF.reputs += 1
				if SURF.reputs == 1 then
					vise.log(string.format("%sthe display had surface %d, not ours: put on again", TAG, now))
				end
			end
		end
	end
	return true
end

local function text(s: string, x: number, y: number, size: number, color: any, face: string?, align: string?, max_w: number?)
	Draw.text(s, x, y, { size = size, color = color, face = face, align = align, max_width = max_w })
end

-- A line of hints: words, and the game's own button pictures for the parts
-- named btn_... (btn_dpad_left, btn_b, btn_ls...), from the kit's atlas.
function F.hint(x: number, y: number, size: number, parts: { string }, color: any)
	local cx = x
	for _, part in ipairs(parts) do
		local arm = string.match(part, "^btn_dpad_(%a+)$")
		if arm ~= nil then
			-- (the game's own D-pad pictures are all white: which way to press did not show)
			local s = size * 1.15
			local t = s * 0.34
			local ox, oy = cx, y - size * 0.05
			local dim = { C_TERM[1], C_TERM[2], C_TERM[3], 0.28 }
			Draw.rect(ox + (s - t) / 2, oy, t, s, dim)
			Draw.rect(ox, oy + (s - t) / 2, s, t, dim)
			if arm == "up" then
				Draw.rect(ox + (s - t) / 2, oy, t, s * 0.4, C_TERM)
			elseif arm == "down" then
				Draw.rect(ox + (s - t) / 2, oy + s * 0.6, t, s * 0.4, C_TERM)
			elseif arm == "left" then
				Draw.rect(ox, oy + (s - t) / 2, s * 0.4, t, C_TERM)
			else
				Draw.rect(ox + s * 0.6, oy + (s - t) / 2, s * 0.4, t, C_TERM)
			end
			cx += size * 1.42
		elseif string.sub(part, 1, 4) == "btn_" then
			local ok, drawn = pcall(Draw.icon, part, cx, y - size * 0.12, size * 1.3, size * 1.3)
			if ok and drawn then
				cx += size * 1.42
			end
		else
			text(part, cx, y, size, color)
			cx += Draw.measure(part, size) + size * 0.45
		end
	end
end

function F.draw_frame_top(x: number, y: number, w: number, h: number, title: string, sub: string): number
	-- a shell prompt and a thin green rule: the window's title bar above says the rest
	local hh = h * 0.062
	local size = hh * 0.42
	local cmd = string.gsub(string.lower(title), " ", "_")
	text("root@ifruit:~# ./" .. cmd .. " --" .. string.gsub(string.lower(sub), " ", "-"), x + w * 0.05, y + hh * 0.2, size, C_TERM, nil, nil, w * 0.9)
	Draw.rect(x + w * 0.05, y + hh - 2, w * 0.9, 1, { C_TERM[1], C_TERM[2], C_TERM[3], 0.35 })
	return y + hh
end

local INK: { [string]: any } = { term = C_TERM, red = C_RED, pink = C_PINK, white = C_WHITE, dim = C_DIM, green = C_GREEN, orange = C_ORANGE, cyan = C_CYAN }

-- A console: the lines come one after another, the newest typed out. Returns
-- the y under the last line. Each letter is one of the 360 pieces a frame may
-- hold, so no more letters are shown than fit beside the bot. The shell is
-- green and nothing else; what a line means (its c) is shown by the bot.
function F.draw_console(x: number, y: number, w: number, h: number, lines: { Line }, t: number, every: number): number
	local pad = w * 0.05
	local size = h * 0.032
	local ly = y + h * 0.04
	local shown = math.min(#lines, 1 + math.floor(t / every))
	local first, letters = shown, 0
	while first > 1 and shown - first < 11 and letters + #lines[first - 1].s < 250 do
		first -= 1
		letters += #lines[first].s
	end
	for i = first, shown do
		local l = lines[i]
		local s = l.s
		if i == shown then
			local part = (t - (i - 1) * every) / (every * 0.6)
			if part < 1 then
				s = string.sub(s, 1, math.max(1, math.floor(#s * part)))
			end
		end
		if l.big then
			ly += size * 0.35
			text(s, x + pad, ly, size * 1.8, C_TERM, "condensed", nil, w - pad * 2)
			ly += size * 2.6
		else
			text(s, x + pad, ly, size, C_TERM, nil, nil, w - pad * 2)
			ly += size * 1.5
		end
	end
	if blink < 0.5 then
		Draw.rect(x + pad, ly + size * 0.15, size * 0.55, size * 0.9, C_TERM)
	end
	local c = if shown >= 1 then lines[shown].c else "term"
	local mood = if c == "red" then "fail" elseif c == "green" then "win" elseif c == "orange" then "warn" else "work"
	local col, P = F.mood(mood)
	local u = h * 0.011
	F.draw_mascot(x + w - pad - u * 9, y + h * 0.82, u, P, col)
	return ly
end

-- A window's title bar with the three buttons of a desktop window (for
-- show): the bar, the title, a dash, two stacked squares and a cross.
-- Returns its height.
function F.win_bar(x: number, ty: number, wdt: number, csize: number, title: string): number
	local th = csize * 1.3
	Draw.rect(x, ty, wdt, th, { C_TERM[1], C_TERM[2], C_TERM[3], 0.16 })
	text(title, x + csize * 0.5, ty + th * 0.16, csize * 0.82, C_TERM, nil, nil, wdt * 0.7)
	local bs = th * 0.5
	local bx = x + wdt - bs * 1.6
	local bcy = ty + th * 0.5
	local edge = { 235, 245, 240, 0.95 }
	text("x", bx, ty + th * 0.1, csize * 0.85, edge, nil, nil, bs * 2)
	bx -= bs * 2.2
	local sy = bcy - bs / 2
	local d = bs * 0.28 -- how far the back square stands out
	local fs = bs - d -- the front square
	Draw.rect(bx, sy + d, fs, 1.5, edge)
	Draw.rect(bx, sy + bs - 1.5, fs, 1.5, edge)
	Draw.rect(bx, sy + d, 1.5, fs, edge)
	Draw.rect(bx + fs - 1.5, sy + d, 1.5, fs, edge)
	Draw.rect(bx + d, sy, fs, 1.5, edge) -- the back square: only its top and right show
	Draw.rect(bx + bs - 1.5, sy, 1.5, fs, edge)
	bx -= bs * 2.2
	Draw.rect(bx, bcy - 0.75, bs, 1.5, edge)
	return th
end

-- The bot's own logo, small, at the start of a line: the app picture (orange
-- bot with its leaf on black); a drawn face in the same colours if that
-- fails. Returns the x where the words go on.
-- The picture of the bot that is chosen (./config, "bot"): the tile on the
-- phone's home screen and the small logo wear it. Each has its own file
-- beside icon.png, loaded the first time it is wanted.
F.ICON_FILES = { "tracker_hack/icon.png", "tracker_hack/icon_wizard.png", "tracker_hack/icon_tree.png" }
F.ICON_NAMES = { "icon", "icon_wizard", "icon_tree" }
F.icon_keys = {}

function F.tile_key(): string?
	local sk = F.opt("skin")
	if sk == 1 or F.ICON_FILES[sk] == nil then
		return icon_key
	end
	local k = F.icon_keys[sk]
	if k == nil then
		local ok, key, why = pcall(vise.gameui.picture_load, F.ICON_FILES[sk], F.ICON_NAMES[sk])
		k = if ok and type(key) == "string" then key else false
		F.icon_keys[sk] = k
		vise.log(string.format("%spicture %s: %s", TAG, F.ICON_FILES[sk], if k then "loaded" else "not loaded (" .. tostring(if ok then why else key) .. "), the classic one is used"))
	end
	return if k then k else icon_key
end

function F.icon_pic(): any
	local k = F.tile_key()
	if k == nil then
		return nil
	end
	return { key = k, name = if k == icon_key then "icon" else F.ICON_NAMES[F.opt("skin")] }
end

function F.bot_logo(cx: number, ly: number, csize: number): number
	local m = csize / 6
	local isz = csize * 1.7
	local shown = false
	local pic = F.icon_pic()
	if pic ~= nil then
		local okp, drawn = pcall(Draw.image, pic, cx - m * 1.2, ly + csize * 0.55 - isz / 2, isz, isz)
		shown = okp and drawn ~= false
	end
	if not shown then
		local fy = ly + m * 0.6
		Draw.rect(cx, fy + m * 1.4, m * 6, m * 3.8, F.skin_body())
		Draw.rect(cx + m * 1.2, fy + m * 2.4, m * 1.1, m * 1.3, C_INK)
		Draw.rect(cx + m * 3.7, fy + m * 2.4, m * 1.1, m * 1.3, C_INK)
		Draw.rect(cx + m * 2.9, fy, m * 2.2, m * 1.1, C_LEAF)
	end
	return cx + m * 9.5
end

function F.draw_boot(x: number, y: number, w: number, h: number)
	local pad = w * 0.05
	local size = h * 0.03
	local step = h * 0.047
	-- each line comes at its own time (F.boot_at): bursts, a walk, and slow loads
	local at = F.boot_at
	local shown = 1
	if at ~= nil then
		while shown < #boot_lines and (at[shown + 1] or math.huge) <= boot_t do
			shown += 1
		end
	else
		shown = math.min(#boot_lines, 1 + math.floor(boot_t / BOOT_LINE_EVERY))
	end
	-- the window it runs in, then the lines; a small light on each one done
	Draw.clip(nil) -- the whole display: the window on its top edge, the bar near its bottom
	local ly = F.edge[1]
	ly += F.win_bar(x, ly, w, size * 0.85, "admin boot log") + size * 0.9
	-- the log fills the display from here down to just above the bot on its bar
	local rows = math.max(6, math.floor((F.edge[2] - h * 0.165 - ly) / step))
	local first, letters = shown, 0
	while first > 1 and shown - first < rows - 1 and letters + #boot_lines[first - 1] < (if F.opt("skin") >= 3 then 212 else 235) do
		first -= 1
		letters += #boot_lines[first] + 2
	end
	for i = first, shown do
		local l = boot_lines[i]
		local c1 = string.sub(l, 1, 1)
		if string.sub(l, 1, 6) == "<you> " then
			text(string.sub(l, 7), F.bot_logo(x + pad, ly, size), ly, size, C_TERM, nil, nil, w - pad * 4)
		elseif c1 == "<" or c1 == "*" or c1 == "!" or string.sub(l, 1, 8) == "larpbot:" or string.sub(l, 1, 4) == "worm" then
			text(l, x + pad, ly, size, C_CYAN, nil, nil, w - pad * 2)
		else
			local tail = ""
			if F.boot_slow ~= nil and F.boot_slow[i] then
				-- a load counts up while it is the line being worked on
				if i == shown and at ~= nil and i < #boot_lines then
					local span = math.max(0.01, (at[i + 1] or BOOT_SECONDS) - at[i])
					tail = string.format(" %d%%", math.floor(math.clamp((boot_t - at[i]) / span, 0, 1) * 100))
				else
					tail = " ok"
				end
			end
			text((if i == shown then "# " else "$ ") .. l .. tail, x + pad, ly, size, if tail ~= "" and i == shown then C_ORANGE else C_TERM, nil, nil, w - pad * 3)
			if i < shown then
				Draw.rect(x + w - pad - size * 0.45, ly + size * 0.4, size * 0.4, size * 0.4, { C_TERM[1], C_TERM[2], C_TERM[3], 0.7 })
			end
		end
		ly += step
	end
	if blink < 0.5 then
		Draw.rect(x + pad, ly + size * 0.2, size * 0.55, size * 0.9, C_TERM)
	end
	-- a progress line along the bottom, the bot walking it: slow and grey on
	-- little memory
	local done = math.min(1, boot_t / BOOT_SECONDS)
	local spell = F.boot_spell == true
	if spell then
		-- a crawl, the cast, then the bar goes all the way in a blink
		done = if boot_t < 1.2 then boot_t / 1.2 * 0.18 elseif boot_t < 2.6 then 0.18 else math.min(1, 0.18 + (boot_t - 2.6) / 0.35 * 0.82)
	end
	local by = F.edge[2] - h * 0.065
	-- the bar in twenty-four blocks, lit one by one, and the count beside the memory
	local seg = (w - pad * 2) / 24
	local lit = math.floor(done * 24 + 0.001)
	for k = 1, 24 do
		Draw.rect(x + pad + (k - 1) * seg, by, seg - 2, h * 0.012, if k <= lit then C_TERM else { 255, 255, 255, 0.1 })
	end
	text(string.format("%d%%", math.floor(done * 100)), x + w - pad, by + h * 0.02, size * 0.85, C_TERM, nil, "right")
	-- why it takes as long as it does, where it stays in view
	text(string.format("mem %d%% free", math.floor(ram)), x + pad, by + h * 0.02, size * 0.85, C_DIM, nil, nil, w - pad * 2)
	local col, P = F.mood(if ram < LOW then "low" else "work")
	if ram >= LOW then
		-- a different bot each start-up: one of sixty-six faces and arm poses, in five shades
		local look = F.boot_look or 0
		P = F.pose_new()
		P.eyes = F.LOOK_EYES[look % #F.LOOK_EYES + 1]
		P.arms = F.LOOK_ARMS[look % #F.LOOK_ARMS + 1]
		P.limbs = look % 2 == 0
		P.mouth = if look % 3 == 0 then 0.5 + 0.5 * math.abs(math.sin(anim_t * 6)) else nil
		col = F.LOOK_TINTS[look % #F.LOOK_TINTS + 1]
	end
	local u = h * 0.009
	local walk = done
	local tr = F.tree
	local planting = tr.planting == true and F.opt("skin") == 3 and #tr.plants > 0
	local spot = if planting then tr.plants[#tr.plants].spot else 0
	if planting then
		-- out ahead of the bar to the bare spot, down to plant, then on to the end
		walk = if done < 0.35 then spot * done / 0.35 elseif done < 0.6 then spot else spot + (1 - spot) * (done - 0.6) / 0.4
	end
	local mx, my = x + pad + u + (w - pad * 2 - u * 9) * walk, by - u * 6
	F.ov("boot", x, y, w, h, done, (mx - x) / h, (by - y) / h)
	if F.opt("skin") == 3 and #tr.plants > 0 then
		-- the garden, behind the bot: each plant grows its stage while the bar fills
		local sw = math.sin(anim_t * 2.4) * u * 0.5
		local grow = math.clamp((done - 0.6) / 0.4, 0, 1)
		for _, pl in ipairs(tr.plants) do
			if not pl.fresh or done >= 0.5 then
				F.draw_plant(x + pad + (w - pad * 2) * pl.spot + u * 3, by, u, pl.from + (pl.stage - pl.from) * grow, sw)
			end
		end
	end
	if planting and done >= 0.35 and done < 0.6 then
		-- bent over the spot: the seed leaves its hand and drops into the ground
		local q = (done - 0.35) / 0.25
		P.sq, P.walk, P.eyes, P.arms = 0.72 + 0.1 * math.abs(math.sin(q * math.pi * 3)), false, "down", -1
		if q < 0.6 then
			Draw.rect(mx + u * 7.6, my + u * (2.0 + q / 0.6 * 3.2), u * 0.8, u * 0.7, { 92, 66, 40, 1 })
		end
	end
	if math.min(cpu, ram) <= DRAINED then
		-- at a quarter or less it carries a weight: one heave for each block of the bar
		local heave = math.abs(math.sin(done * 24 * math.pi))
		P.leaf, P.arms, P.limbs, P.walk = false, 1, false, false
		P.eyes = if heave > 0.6 then "closed" else "angry"
		P.sq = 0.72 + 0.1 * heave
		F.draw_mascot(mx, my, u, P, col)
		local topy = my + u * 4.4 * (1 - P.sq)
		Draw.rect(mx - u * 1.6, topy - u * 3.6, u * 10.2, u * 3.0, { 120, 126, 134, 1 }) -- the weight
		Draw.rect(mx - u * 1.6, topy - u * 3.6, u * 10.2, u * 0.6, { 170, 176, 184, 1 })
		Draw.rect(mx - u * 1.0, topy - u * 0.6, u, u * 1.6, col) -- arms under it
		Draw.rect(mx + u * 7.0, topy - u * 0.6, u, u * 1.6, col)
		text("1T", mx + u * 3.5, topy - u * 3.1, u * 2.0, C_INK, nil, "center")
		if heave < 0.35 then
			Draw.rect(mx + u * 9.4, topy + u * 0.6, u * 0.6, u * 1.0, { 120, 200, 255, 0.9 }) -- sweat
		end
	else
		if spell and boot_t >= 1.2 then
			P.arms, P.limbs = 1, false
			P.walk = boot_t >= 2.6
			P.eyes = if boot_t < 2.6 then "closed" else "happy"
		end
		F.draw_mascot(mx, my, u, P, col)
		if spell and boot_t >= 1.2 then
			local GLOW = { 160, 230, 255 }
			local cx, cy = mx + u * 3.5, my + u * 1.5
			if boot_t < 2.6 then
				-- the cast: sparks circle in, a light gathers over the hat
				local q = (boot_t - 1.2) / 1.4
				for k = 0, 5 do
					local ang = anim_t * 6 + k * 1.047
					local r = u * (10 - 7 * q)
					Draw.rect(cx + math.cos(ang) * r, cy + math.sin(ang) * r * 0.6, u * 0.6, u * 0.6, { GLOW[1], GLOW[2], GLOW[3], 0.5 + 0.5 * q })
				end
				Draw.rect(cx - u * (1 + q * 2), my - u * (7 + q * 3), u * (2 + q * 4), u * (1 + q * 2), { GLOW[1], GLOW[2], GLOW[3], 0.3 + 0.5 * q })
				text("haste", cx, my - u * (11 + q * 3), u * 2.2, C_CYAN, nil, "center")
			else
				-- the bolt down the bar, sparks thrown off it, and it fades
				local q = math.min(1, (boot_t - 2.6) / 0.35)
				local fade = math.clamp(1 - (boot_t - 2.95) / 0.5, 0, 1)
				Draw.rect(x + pad, by - h * 0.004, (w - pad * 2) * q, h * 0.02, { GLOW[1], GLOW[2], GLOW[3], 0.8 * fade })
				for k = 0, 5 do
					local f = (q * 0.9 + k * 0.17 + anim_t * 0.7) % 1
					Draw.rect(x + pad + (w - pad * 2) * f * q, by - u * (1.5 + (k % 3) * 1.4) - (1 - fade) * u * 3, u * 0.5, u * 0.5, { 255, 255, 255, fade })
				end
			end
		end
	end

end

-- The menu is a shell session too: what the tool printed, then the commands.
function F.draw_home_plain(x: number, y: number, w: number, h: number)
	local pad = w * 0.05
	local size = h * 0.032
	local step = size * 1.5
	local inner = w - pad * 2
	local veh = F.current_vehicle()
	local kind = if veh ~= nil then F.tracker_on(veh) else nil
	local rec = if veh ~= nil then cars[veh] else nil
	local ly = y + h * 0.04
	text("$ ./larpbot --run", x + pad, ly, size, C_TERM, nil, nil, inner)
	ly += step * 1.1
	text("LARP BOT", x + pad, ly, size * 2.1, C_PINK, "condensed", nil, inner * 0.8)
	text("v6.0", x + w - pad, ly + size * 0.9, size * 0.9, C_DIM, nil, "right")
	ly += size * 2.9
	Draw.rect(x + pad, ly, inner * 0.5, 2, C_PINK)
	Draw.rect(x + pad + inner * 0.5, ly, inner * 0.5, 2, C_ORANGE)
	ly += step * 0.6
	local line, colour = "not in a vehicle", C_DIM
	if veh ~= nil then
		if kind ~= nil then
			line, colour = kind .. " tracker LIVE", C_RED
		elseif rec ~= nil and rec.hacked then
			line, colour = "hacked: clean", C_GREEN
		else
			line, colour = "no tracker", C_GREEN
		end
	end
	text("> target: " .. line, x + pad, ly, size, colour, nil, nil, inner)
	ly += step
	local fails = if rec ~= nil then rec.fails else 0
	if fails == 0 then
		text("> fails on car: 0", x + pad, ly, size, C_DIM, nil, nil, inner)
	elseif fails == 1 then
		text("> fails on car: 1 next 3*", x + pad, ly, size, C_ORANGE, nil, nil, inner)
	else
		text("> fails on car: " .. fails .. " known", x + pad, ly, size, C_RED, nil, nil, inner)
	end
	ly += step
	text(string.format("> killed %d  traced %d", total_kills, total_fails), x + pad, ly, size, C_DIM, nil, nil, inner)
	ly += step
	text(string.format("> cpu %d%%  ram %d%%%s", cpu, ram, if F.low_power() then "  LOW" else ""), x + pad, ly, size, if F.low_power() then C_RED else C_DIM, nil,
		nil, inner)
	ly += step * 1.7
	-- the commands
	local rsize = size * 1.15
	local hrows = F.rows_n()
	local rstep = rsize * 1.75
	local htop, hbottom = F.row_window(hrows)
	for i = htop, hbottom do
		local label = F.row_label(ROWS_HOME, i)
		local on = i == selected
		if on then
			Draw.rect(x + pad * 0.5, ly - rsize * 0.3, w - pad, rsize * 1.6, C_PINK)
		end
		text(string.format("[%d] %s", i, label), x + pad, ly, rsize, if on then C_INK else C_TERM, nil, nil, inner * 0.74)
		if i == 1 and kind ~= nil then
			text(if F.low_power() and not r1_ok then "2 games" else "1 game", x + w - pad, ly, rsize, if on then C_INK else C_CYAN, nil, "right")
		elseif i == 3 then
			text(if F.oc() then "2:30" else "5:00", x + w - pad, ly, rsize, if on then C_INK else C_CYAN, nil, "right")
		elseif i == 2 then
			local can = math.min(cpu, ram) >= F.BRUTE_COST
			text(if can then "-" .. F.BRUTE_COST else "low", x + w - pad, ly, rsize, if on then C_INK elseif can then C_CYAN else C_RED, nil,
				"right")
		end
		ly += rstep
	end
	ly += step * 0.3
	if home_note ~= "" then
		text("! " .. home_note, x + pad, ly, size, C_ORANGE, nil, nil, inner)
		ly += step
	end
	text("root@ifruit:~# " .. (if blink < 0.5 then "_" else ""), x + pad, ly, size, C_TERM, nil, nil, inner)
	text("RIGHT / R1 run    B exit", x + pad, y + h * 0.93, size * 0.85, C_DIM, nil, nil, inner)
end




-- The little one that lives in the terminal: a blocky body, two eyes that
-- blink, feet that shuffle, a leaf on its head that sways. u is one block.
-- P is how it holds itself this frame (F.pose_new), col its body colour.
local BOT = { act = 0, t = 0.0, idle = 0.0, dt = 0.0, band = 0.0, maxx = 20.0 }

function F.pose_new(): any
	return { ox = 0, oy = 0, sq = 1, sc = 1, lx = 0, ly = 0, ls = 1, leaf = true, eyes = "auto", arms = 0, col = nil, a = 1, walk = true, props = {}, limbs = false, mouth = nil }
end

function F.hop(t: number, per: number, hgt: number): number
	return -math.abs(math.sin(t / per * math.pi)) * hgt
end

function F.tri(p: number): number -- 0 up to 1 and back to 0
	return 1 - math.abs(2 * math.clamp(p, 0, 1) - 1)
end

function F.prop(P: any, x: number, y: number, w: number, h: number, c: any)
	if #P.props < 8 then
		table.insert(P.props, { x, y, w, h, c })
	end
end

-- A colour of its own, darkened for the phone's display like the palette.
function F.tone(r: number, g: number, b: number, a: number?): any
	if toned then
		return { 255 * (r / 255) ^ 2.2 * 0.8, 255 * (g / 255) ^ 2.2 * 0.8, 255 * (b / 255) ^ 2.2 * 0.8, a or 1 }
	end
	return { r, g, b, a or 1 }
end

function F.hue(k: number): any
	local f = (k % 1) * 6
	local i = math.floor(f)
	local q = f - i
	local r, g, b = 1, q, 0
	if i == 1 then r, g, b = 1 - q, 1, 0
	elseif i == 2 then r, g, b = 0, 1, q
	elseif i == 3 then r, g, b = 0, 1 - q, 1
	elseif i == 4 then r, g, b = q, 0, 1
	elseif i == 5 then r, g, b = 1, 0, 1 - q
	end
	return F.tone(60 + r * 195, 60 + g * 195, 60 + b * 195)
end

function F.mix(c1: any, c2: any, k: number): any
	return { c1[1] + (c2[1] - c1[1]) * k, c1[2] + (c2[2] - c1[2]) * k, c1[3] + (c2[3] - c1[3]) * k, 1 }
end

local ARMS: { [number]: { number } } = { [0] = { 1.4, 1.4 }, [1] = { -0.4, -0.4 }, [-1] = { 2.4, 2.4 }, [2] = { -0.4, 2.4 }, [3] = { 2.4, -0.4 }, [4] = { 1.4, -0.4 } }

function F.draw_mascot(x: number, y: number, u0: number, P: any?, col: any?)
	P = P or F.pose_new()
	local u = u0 * P.sc
	local a = math.clamp(P.a, 0, 1)
	local bx = x + P.ox * u0
	local base = y + P.oy * u0
	for _, q in ipairs(P.props) do
		Draw.rect(bx + q[1] * u0, base + q[2] * u0, q[3] * u0, q[4] * u0, q[5])
	end
	if a < 0.03 then
		return
	end
	local c = P.col or col or C_BODY
	local skin = F.opt("skin")
	if skin ~= 1 and F.WARM ~= nil and F.WARM[c] and F.SKIN_BODY[skin] ~= nil then
		c = F.SKIN_BODY[skin]
	end
	-- a bot of the add-on's
	local X: any = if skin > 3 then F.ram_call("bot", skin - 3, anim_t, P.leaf ~= false, P.limbs == true, P.sq, c == C_TERM) else nil
	X = if type(X) == "table" then X else {}
	local leaf_c, ink = C_LEAF, C_INK
	if a < 1 then
		c = { c[1], c[2], c[3], a }
		leaf_c = { C_LEAF[1], C_LEAF[2], C_LEAF[3], a }
		ink = { C_INK[1], C_INK[2], C_INK[3], a }
	end
	local bob = if P.walk and math.floor(anim_t * 2) % 2 == 1 then u * 0.4 else 0
	local by = base + bob + (1 - P.sc) * u0 * 5.6 + (X.oy or 0) * u -- the feet stay where they were when it is smaller
	local bh = u * 4.4 * P.sq
	local top = by + u * 4.4 - bh
	local sway = math.sin(anim_t * 2.4) * u * 0.6
	if P.leaf and skin == 2 then
		-- the wizard's hat: a brim, a cone leaning with the sway, a gold band, and a leaf on the tip
		local hat, band = { 46, 76, 160, a }, { 235, 200, 90, a }
		Draw.rect(bx - u * 0.6, top - u * 0.9, u * 8.2, u * 0.9, hat)
		Draw.rect(bx + u * 1.0, top - u * 2.3, u * 5.0, u * 1.4, hat)
		Draw.rect(bx + u * 1.0, top - u * 1.4, u * 5.0, u * 0.4, band)
		Draw.rect(bx + u * 2.2 + sway * 0.3, top - u * 3.6, u * 2.8, u * 1.3, hat)
		Draw.rect(bx + u * 3.2 + sway * 0.6, top - u * 4.5, u * 1.2, u * 0.9, hat)
		Draw.rect(bx + u * 3.9 + sway, top - u * 5.2, u * 1.7 * P.ls, u * 0.8, leaf_c)
	elseif P.leaf and skin == 3 then
		-- the tree's crown: a trunk, two branches, three leaves in the wind
		local bark = { 92, 66, 40, a }
		Draw.rect(bx + u * 3.0, top - u * 1.2, u * 1.0, u * 1.2, bark)
		Draw.rect(bx + u * 1.0, top - u * 1.6, u * 2.2, u * 0.5, bark)
		Draw.rect(bx + u * 1.0, top - u * 2.6, u * 0.5, u * 1.0, bark)
		Draw.rect(bx + u * 3.8, top - u * 1.9, u * 2.6, u * 0.5, bark)
		Draw.rect(bx + u * 5.9, top - u * 3.0, u * 0.5, u * 1.1, bark)
		Draw.rect(bx + u * 0.2 + sway, top - u * 3.4, u * 1.9, u * 0.9, leaf_c)
		Draw.rect(bx + u * 2.6 + sway * 0.7, top - u * 2.5, u * 1.9 * P.ls, u * 1.0, leaf_c)
		Draw.rect(bx + u * 5.2 + sway, top - u * 3.9, u * 2.0, u * 0.9, leaf_c)
	elseif X.b then
		F.ops(X.b, bx, top, u, u, a)
	elseif P.leaf then
		local ls = P.ls
		if math.abs(P.lx) + math.abs(P.ly) < 0.6 then
			Draw.rect(bx + u * 3.2, top - u * 2, u * 0.6, u * 2, leaf_c) -- stem
		else
			Draw.rect(bx + u * 3.2, top - u * 0.8, u * 0.6, u * 0.8, leaf_c)
		end
		Draw.rect(bx + u * 3.4 + sway + P.lx * u, top - u * (2 + ls) + P.ly * u, u * 2.4 * ls, u * 1.1 * ls, leaf_c) -- leaf
		Draw.rect(bx + u * 2.2 + sway * 0.5 + P.lx * u, top - u * (1.6 + 0.8 * ls) + P.ly * u, u * 1.4 * ls, u * 0.8 * ls, leaf_c)
	else
		Draw.rect(bx + u * 3.2, top - u * 0.8, u * 0.6, u * 0.8, leaf_c)
	end
	Draw.rect(bx, top, u * 7, bh, c) -- body
	local arms = ARMS[P.arms] or ARMS[0]
	if P.limbs then -- long arms
		Draw.rect(bx - u * 2.4, top + u * arms[1] * P.sq, u * 2.4, u * 1.1, c)
		Draw.rect(bx + u * 7, top + u * arms[2] * P.sq, u * 2.4, u * 1.1, c)
	else
		Draw.rect(bx - u, top + u * arms[1] * P.sq, u, u * 1.4, c)
		Draw.rect(bx + u * 7, top + u * arms[2] * P.sq, u, u * 1.4, c)
	end
	-- eyes
	local e = P.eyes
	if e == "auto" then
		e = if anim_t % 3.2 > 3.0 then "closed" else X.e or e
	end
	local ew, eh, dx, dy = 1.0, 1.4, 0.0, 0.0
	if e == "closed" then eh = 0.3
	elseif e == "wide" then ew, eh = 1.2, 1.9
	elseif e == "left" then dx = -0.6
	elseif e == "right" then dx = 0.6
	elseif e == "up" then dy = -0.5
	elseif e == "down" then dy = 0.6
	elseif e == "happy" then eh, dy = 0.45, -0.3
	elseif e == "dead" then ew, eh = 1.4, 0.5
	elseif e == "sleepy" then eh, dy = 0.7, 0.3
	elseif e == "angry" then eh, dy = 0.9, 0.3
	end
	local ey = top + (u * 1.3 + (u * 1.4 - u * eh) / 2 + dy * u) * P.sq
	Draw.rect(bx + u * (1.5 + dx) - u * (ew - 1) / 2, ey, u * ew, u * eh * P.sq, ink)
	local eh2 = if e == "wink" then 0.3 else eh
	Draw.rect(bx + u * (4.5 + dx) - u * (ew - 1) / 2, ey + u * (eh - eh2) / 2, u * ew, u * eh2 * P.sq, ink)
	if e == "angry" then -- brows, low in the middle
		Draw.rect(bx + u * 1.0, ey - u * 0.95, u * 0.9, u * 0.4, ink)
		Draw.rect(bx + u * 1.8, ey - u * 0.6, u * 0.9, u * 0.4, ink)
		Draw.rect(bx + u * 5.1, ey - u * 0.95, u * 0.9, u * 0.4, ink)
		Draw.rect(bx + u * 4.3, ey - u * 0.6, u * 0.9, u * 0.4, ink)
	end
	if P.mouth ~= nil then
		Draw.rect(bx + u * 2.6, top + u * 3.2 * P.sq, u * 1.8, u * (0.25 + 0.75 * P.mouth) * P.sq, ink)
	end
	if skin == 2 then
		-- beard, and a staff whose light breathes, with a spark going round it
		Draw.rect(bx + u * 1.5, top + bh - u * 0.9, u * 4.0, u * 1.5, { 236, 240, 248, a })
		Draw.rect(bx + u * 2.5, top + bh + u * 0.6, u * 2.0, u * 0.8, { 236, 240, 248, a })
		local sx = bx + u * (if P.limbs then 9.7 else 8.5)
		Draw.rect(sx, top - u * 1.4, u * 0.5, u * 7.4, { 150, 110, 70, a })
		Draw.rect(sx - u * 0.4, top - u * 2.5, u * 1.3, u * 1.2, { 160, 230, 255, a * (0.55 + 0.45 * math.abs(math.sin(anim_t * 2.6))) })
		Draw.rect(sx + u * 0.1 + math.cos(anim_t * 3.4) * u * 1.6, top - u * 2.0 + math.sin(anim_t * 3.4) * u * 1.3, u * 0.4, u * 0.4, { 255, 255, 255, a * 0.9 })
	elseif skin == 3 then
		-- bark on the body, and now and then a leaf comes down
		local dark = { 60, 88, 44, a }
		Draw.rect(bx + u * 0.9, top + bh * 0.15, u * 0.4, bh * 0.5, dark)
		Draw.rect(bx + u * 5.8, top + bh * 0.4, u * 0.4, bh * 0.45, dark)
		local fall = anim_t % 4.5
		if fall < 2.6 and P.leaf then
			Draw.rect(bx + u * 8.0 + math.sin(fall * 3.2) * u, top - u * 3.0 + fall * u * 3.2, u * 0.9, u * 0.5, { C_LEAF[1], C_LEAF[2], C_LEAF[3], a * (1 - fall / 2.6) })
		end
	end
	F.ops(X.f, bx, top, u, u, a)
	if X.nf then
		return
	end
	local step = math.floor(anim_t * 4) % 2
	if P.limbs then -- two legs, stamping
		Draw.rect(bx + u * 1.2, top + bh, u * 1.1, if step == 0 then u * 2.4 else u * 1.7, c)
		Draw.rect(bx + u * 4.7, top + bh, u * 1.1, if step == 0 then u * 1.7 else u * 2.4, c)
		return
	end
	for i = 0, 3 do
		local lh = if not P.walk then u elseif (i + step) % 2 == 0 then u * 1.2 else u * 0.7
		Draw.rect(bx + u * (0.5 + i * 1.75), top + bh, u * 0.8, lh, c) -- feet
	end
end

-- How it looks while something is going on: its colour and how it stands.
function F.mood(m: string): (any, any)
	local P = F.pose_new()
	local c = C_BODY
	if m == "fail" then
		c = C_RED
		P.eyes, P.sq, P.ly, P.walk = "dead", 0.85, 0.8, false
	elseif m == "win" then
		c = C_GREEN
		P.eyes, P.arms, P.oy = "happy", 1, F.hop(anim_t, 0.5, 2.5)
	elseif m == "warn" then
		c = F.tone(255, 200, 70)
		P.eyes, P.ox = "wide", math.sin(anim_t * 30) * 0.15
	elseif m == "hot" then
		c = F.tone(255, 70 + (math.sin(anim_t * 5) + 1) * 30, 50)
		P.eyes, P.walk = "dead", false
		for i = 0, 2 do
			local q = (anim_t * 0.8 + i / 3) % 1
			F.prop(P, 0.5 + i * 2.8, -3 - q * 5, 0.5, 1.2, { 255, 255, 255, 0.35 * (1 - q) })
		end
	elseif m == "cool" then
		c = C_CYAN
		P.eyes, P.walk = "closed", false
		for i = 0, 2 do
			local q = (anim_t * 0.5 + i / 3) % 1
			F.prop(P, 8 + q * 2 + i * 0.6, -2 - q * 5, 0.9 + i * 0.3, 0.3, C_DIM)
		end
	elseif m == "low" then
		c = F.tone(150, 125, 115)
		P.eyes = "sleepy"
	elseif m == "glitch" then
		c = F.hue(math.random())
		P.ox, P.oy = (math.random() - 0.5) * 1.6, (math.random() - 0.5) * 1.2
		P.eyes = "wide"
	elseif m == "weak" then
		c = F.tone(120, 150, 205)
		P.eyes = "up"
	elseif m == "clean" then
		c = C_GREEN
		P.eyes = "happy"
	elseif m == "angry" then
		c = F.tone(235, 70, 55)
		P.eyes, P.limbs, P.mouth = "angry", true, 1
		P.arms = if math.floor(anim_t * 6) % 2 == 0 then 2 else 3
	else -- at work: tapping away
		P.arms = if math.floor(anim_t * 8) % 2 == 0 then 2 else 3
	end
	return c, P
end

-- What it does by itself when nobody has touched the phone for a while:
-- { seconds, roams, what }. A roaming one is played in the empty band under
-- the commands: it drops down there, does its thing across the width
-- (B.maxx blocks) and jumps back up. The first fifteen stay where it stands.
local ACTS: { any } = {
	{ 1.2, false, function(p, t, P, B) P.oy = F.hop(t, 0.6, 4) end }, -- a jump
	{ 1.6, false, function(p, t, P, B) P.oy = F.hop(t, 0.4, 3) end }, -- hops
	{ 1.4, false, function(p, t, P, B) P.oy = F.hop(t, 1.4, 8); P.arms = 1; P.eyes = "wide" end }, -- a big jump
	{ 2.4, false, function(p, t, P, B) P.ox = math.sin(t * 5) * 1.5; P.oy = F.hop(t, 0.3, 1.5) end }, -- side to side
	{ 2.0, false, function(p, t, P, B) P.sq = 1 + math.sin(t * 6) * 0.25 end }, -- squash and stretch
	{ 5.0, false, function(p, t, P, B) -- the wind takes the leaf, a new one grows
		if p < 0.5 then
			local q = p / 0.5
			P.lx, P.ly, P.eyes = q * q * 42, -math.sin(q * 9) * 3 - q * 6, "up"
			for i = 0, 2 do
				F.prop(P, ((t * 30 + i * 13) % 40) - 8, -6 + i * 1.2, 3, 0.3, C_DIM)
			end
		elseif p < 0.75 then
			P.leaf, P.eyes, P.sq = false, "down", 0.9
		else
			P.ls, P.eyes = (p - 0.75) / 0.25, "happy"
		end
	end },
	{ 3.0, false, function(p, t, P, B) -- the leaf flaps in a gust
		P.lx = 1.5 + math.sin(t * 14) * 1.6
		P.ox = math.sin(t * 14) * 0.2
		for i = 0, 2 do
			F.prop(P, ((t * 34 + i * 11) % 30) - 10, -7 + i * 1.3, 2.5, 0.3, C_DIM)
		end
	end },
	{ 6.0, false, function(p, t, P, B) -- a nap
		P.eyes, P.walk, P.sq = "closed", false, 0.95 + math.sin(t * 1.5) * 0.04
		for i = 0, 2 do
			local q = (t * 0.5 + i / 3) % 1
			F.prop(P, 6 + q * 2 + i * 0.6, -4 - q * 4, 0.9 + i * 0.3, 0.3, C_DIM)
		end
	end },
	{ 3.0, false, function(p, t, P, B) P.eyes = if p < 0.33 then "left" elseif p < 0.66 then "right" else "up"; P.walk = false end }, -- a look around
	{ 1.2, false, function(p, t, P, B) P.eyes = if p > 0.3 and p < 0.7 then "wink" else "auto" end }, -- a wink
	{ 2.4, false, function(p, t, P, B) P.arms = if math.floor(t * 6) % 2 == 0 then 4 else 0; P.eyes = "happy" end }, -- a wave
	{ 4.0, false, function(p, t, P, B) -- a dance
		P.ox, P.oy, P.eyes = math.sin(t * 8) * 1.2, F.hop(t, 0.25, 0.8), "happy"
		P.arms = if math.floor(t * 4) % 2 == 0 then 2 else 3
	end },
	{ 3.0, false, function(p, t, P, B) -- a shiver
		P.col, P.ox, P.eyes = F.tone(120, 170, 230), (math.random() - 0.5) * 0.5, "wide"
		for i = 0, 3 do
			local q = (t * 0.7 + i / 4) % 1
			F.prop(P, -1 + i * 2.6, -8 + q * 6, 0.4, 0.4, C_WHITE)
		end
	end },
	{ 3.5, false, function(p, t, P, B) -- too warm
		P.col, P.eyes = F.mix(C_BODY, C_RED, F.tri(p)), "wide"
		for i = 0, 2 do
			local q = (t * 0.8 + i / 3) % 1
			F.prop(P, 0.5 + i * 2.8, -3 - q * 5, 0.5, 1.2, { 255, 255, 255, 0.35 * (1 - q) })
		end
	end },
	{ 2.2, false, function(p, t, P, B) -- a sneeze
		if p < 0.5 then
			P.sq, P.eyes = 1 + p * 0.4, "closed"
		elseif p < 0.65 then
			P.sq, P.oy, P.ly, P.lx, P.eyes = 0.7, -2, -4, 2, "closed"
		else
			P.ly = -4 * (1 - (p - 0.65) / 0.35)
		end
	end },
	{ 2.5, false, function(p, t, P, B) P.sq = 1 + F.tri(p) * 0.5; P.arms = 1; P.eyes = "closed" end }, -- a stretch
	{ 3.0, false, function(p, t, P, B) -- hiccups
		if t % 1 < 0.15 then
			P.oy, P.sq, P.eyes = -1.5, 1.1, "wide"
		end
	end },
	{ 1.6, false, function(p, t, P, B) P.oy = F.hop(t, 1.6, 7); P.sq = 1 - F.tri(p) * 0.5; P.eyes = if p < 0.5 then "up" else "down" end }, -- a flip
	{ 4.0, false, function(p, t, P, B) -- gone and back
		if p < 0.3 then
			P.sc = 1 - p / 0.3 * 0.9
		elseif p < 0.6 then
			P.a = 0
		else
			P.sc, P.eyes = math.min(1, (p - 0.6) / 0.15), "wide"
		end
	end },
	{ 3.6, false, function(p, t, P, B) P.sq = 0.6 + 0.4 * math.abs(math.cos(t * 4)); P.arms = -1; P.walk = false end }, -- push-ups
	{ 3.0, false, function(p, t, P, B) -- dizzy
		P.eyes = if math.floor(t * 8) % 2 == 0 then "left" else "right"
		P.ox = math.sin(t * 6)
		for i = 0, 2 do
			local a = t * 6 + i * 2.1
			F.prop(P, 3.2 + math.cos(a) * 4, -5 + math.sin(a) * 1.2, 0.6, 0.6, C_WHITE)
		end
	end },
	{ 3.0, false, function(p, t, P, B) -- a heart
		local hy = -5 - p * 3
		P.eyes = "happy"
		F.prop(P, 2.5, hy, 1, 1, C_PINK)
		F.prop(P, 4.5, hy, 1, 1, C_PINK)
		F.prop(P, 2.5, hy + 1, 3, 1, C_PINK)
		F.prop(P, 3.5, hy + 2, 1, 1, C_PINK)
	end },
	{ 1.8, false, function(p, t, P, B) -- "!"
		P.eyes, P.oy = "wide", if p < 0.15 then -1.5 else 0
		F.prop(P, 3.1, -7.5, 0.8, 2.6, C_ORANGE)
		F.prop(P, 3.1, -4.4, 0.8, 0.8, C_ORANGE)
	end },
	{ 2.5, false, function(p, t, P, B) -- "?"
		P.eyes, P.ox = "up", math.sin(t * 3) * 0.6
		F.prop(P, 2.6, -8, 2, 0.7, C_CYAN)
		F.prop(P, 3.9, -7.3, 0.7, 1.4, C_CYAN)
		F.prop(P, 3.2, -6, 0.7, 1, C_CYAN)
		F.prop(P, 3.2, -4.4, 0.7, 0.7, C_CYAN)
	end },
	{ 4.0, false, function(p, t, P, B) -- typing
		P.arms, P.walk, P.eyes = (if math.floor(t * 10) % 2 == 0 then 2 else 3), false, "down"
		if t % 0.6 < 0.3 then
			F.prop(P, 2.9, -5.2, 1.2, 0.5, C_TERM)
		end
	end },
	{ 4.0, false, function(p, t, P, B) -- a cup of something
		local sip = math.floor(t) % 2 == 1
		P.arms, P.eyes = (if sip then 4 else 0), if sip then "closed" else "auto"
		F.prop(P, 8.2, if sip then 0.2 else 1.6, 1.4, 1.5, C_WHITE)
		local q = (t * 0.9) % 1
		F.prop(P, 8.7, (if sip then -0.6 else 0.8) - q * 2, 0.3, 0.8, { 255, 255, 255, 0.4 * (1 - q) })
	end },
	{ 2.0, false, function(p, t, P, B) -- a glitch
		P.col, P.ox, P.oy = F.hue(math.random()), (math.random() - 0.5) * 2, (math.random() - 0.5) * 1.5
		F.prop(P, -2 + math.random() * 6, math.random() * 5, 4 + math.random() * 5, 0.4, C_TERM)
	end },
	{ 4.0, false, function(p, t, P, B) P.col = F.hue(t * 0.6) end }, -- every colour
	{ 4.0, false, function(p, t, P, B) P.a = 1 - F.tri(p) * 0.9; P.oy = -F.tri(p) * 2; P.walk = false end }, -- a ghost
	{ 4.0, false, function(p, t, P, B) -- juggling
		for i = 0, 2 do
			local a = t * 5 + i * 2.1
			F.prop(P, 3.1 + math.cos(a) * 3.5, -6 + math.sin(a) * 2, 0.9, 0.9, if i == 0 then C_PINK elseif i == 1 then C_CYAN else C_ORANGE)
		end
		P.arms, P.eyes = (if math.floor(t * 5) % 2 == 0 then 2 else 3), "up"
	end },
	{ 4.0, false, function(p, t, P, B) local q = F.tri(p); P.lx = q * 7; P.ly = q * q * 8.5; P.eyes = if q > 0.5 then "down" else "right" end }, -- the leaf drops and comes back
	{ 3.0, false, function(p, t, P, B) P.arms = if math.floor(t * 3) % 2 == 0 then 1 else 0; P.eyes = "happy"; P.sq = 1.05 end }, -- flexing
	{ 4.0, false, function(p, t, P, B) -- a yawn
		if p < 0.5 then
			P.sq, P.arms, P.eyes = 1 + p * 0.4, 1, "closed"
		else
			P.sq, P.eyes, P.walk = 0.95, "sleepy", false
		end
	end },
	{ 1.4, false, function(p, t, P, B) -- a jump with a flash
		P.oy, P.arms = F.hop(t, 1.4, 6), 1
		if F.tri(p) > 0.8 then
			P.col = C_WHITE
		end
	end },
	{ 4.0, false, function(p, t, P, B) P.sc = 1 + math.sin(p * math.pi * 2) * 0.3 end }, -- bigger, smaller
	{ 3.2, false, function(p, t, P, B) -- three hops and off the top
		if p < 0.45 then
			P.oy = F.hop(t, 0.48, 1.5)
		else
			P.oy, P.arms, P.eyes = -F.tri((p - 0.45) / 0.55) * 40, 1, "wide"
		end
	end },
	{ 5.0, false, function(p, t, P, B) -- a firefly to watch
		local a = t * 2.2
		local fx, fy = 3.2 + math.cos(a) * 6, -4 + math.sin(a) * 3.5
		F.prop(P, fx, fy, 0.7, 0.7, F.tone(255, 240, 120))
		P.eyes, P.walk = (if fx < 1 then "left" elseif fx > 6 then "right" else "up"), false
	end },
	{ 5.0, false, function(p, t, P, B) -- rain, the leaf for a roof
		P.ls, P.eyes = 1.6, "up"
		for i = 0, 4 do
			local q = (t * 1.3 + i / 5) % 1
			F.prop(P, -2 + i * 2.8, -9 + q * 7, 0.25, 1.1, C_CYAN)
		end
	end },
	{ 4.0, false, function(p, t, P, B) P.ls = 1 + F.tri(p) * 1.2; P.eyes = "happy"; F.prop(P, -2.5, -8, 2.2, 2.2, F.tone(255, 220, 90)) end }, -- sun, the leaf grows
	{ 7.0, true, function(p, t, P, B) P.ox = F.tri(p) * B.maxx end }, -- a walk
	{ 3.5, true, function(p, t, P, B) P.ox = F.tri(p) * B.maxx; P.eyes = "wide"; P.lx = -1 end }, -- a run
	{ 6.0, true, function(p, t, P, B) P.ox = F.tri(p) * B.maxx; P.oy = F.hop(t, 0.45, 3) end }, -- hopping across
	{ 7.0, true, function(p, t, P, B) -- after a bug
		local bug = F.tri(p) * B.maxx
		P.ox = F.tri(math.max(0, p - 0.07)) * B.maxx
		P.eyes = if p < 0.5 then "right" else "left"
		F.prop(P, bug - P.ox + (if p < 0.5 then 10 else -3), 3.5 + math.sin(t * 20) * 0.6, 0.8, 0.8, C_TERM)
	end },
	{ 6.0, true, function(p, t, P, B) -- a bug after it
		P.ox, P.eyes = F.tri(p) * B.maxx, "wide"
		F.prop(P, if p < 0.5 then -4 else 11, 3.5 + math.sin(t * 20) * 0.6, 0.8, 0.8, C_RED)
	end },
	{ 6.0, true, function(p, t, P, B) P.ox = (1 - p) * B.maxx; P.eyes = "right"; P.arms = -1 end }, -- a moonwalk
	{ 5.0, true, function(p, t, P, B) -- here, there
		local k = math.min(4, math.floor(p * 5))
		local f = (p * 5) % 1
		P.ox = ({ 0.1, 0.8, 0.4, 0.95, 0.2 })[k + 1] * B.maxx
		P.a = if f < 0.15 then f / 0.15 elseif f > 0.85 then (1 - f) / 0.15 else 1
		P.eyes = "wide"
	end },
	{ 6.0, true, function(p, t, P, B) -- like a ball
		P.ox, P.oy = F.tri(p) * B.maxx, F.hop(t, 0.7, 7)
		P.sq = if P.oy > -0.8 then 0.75 else 1
	end },
	{ 5.0, true, function(p, t, P, B) -- into the wall
		if p < 0.45 then
			P.ox, P.eyes = p / 0.45 * B.maxx, "right"
		elseif p < 0.6 then
			P.ox, P.sq, P.eyes = B.maxx, 0.75, "dead"
			for i = 0, 2 do
				local a = t * 7 + i * 2.1
				F.prop(P, 3.2 + math.cos(a) * 4, -5 + math.sin(a) * 1.2, 0.6, 0.6, C_WHITE)
			end
		else
			P.ox, P.eyes = (1 - (p - 0.6) / 0.4) * B.maxx, "left"
		end
	end },
	{ 8.0, true, function(p, t, P, B) P.ox = F.tri(p) * B.maxx * 0.6; P.sq = 0.85; P.eyes = if math.floor(t * 2) % 2 == 0 then "left" else "right" end }, -- sneaking
	{ 6.0, true, function(p, t, P, B) P.sc = 0.6; P.ox = F.tri(p) * B.maxx; P.oy = F.hop(t, 0.3, 1) end }, -- small and quick
	{ 6.0, true, function(p, t, P, B) -- pushed by the wind
		P.ox, P.lx, P.eyes = B.maxx * 0.5 + math.sin(p * math.pi * 2) * B.maxx * 0.4, 3, "closed"
		for i = 0, 2 do
			F.prop(P, ((t * 34 + i * 11) % 30) - 10, -2 + i * 2, 2.5, 0.3, C_DIM)
		end
	end },
}

-- The pose for this frame: nothing special until it has been left alone for
-- `after` seconds, then one thing after another with a few seconds between.
function F.bot_pose(roam_ok: boolean, after: number): any
	local P = F.pose_new()
	BOT.idle += BOT.dt
	if BOT.act == 0 then
		if BOT.idle >= after then
			local pick = math.random(1, #ACTS)
			if ACTS[pick][2] and not roam_ok then
				pick = 1 + pick % 15
			end
			BOT.act, BOT.t = pick, 0
		end
		return P
	end
	local A = ACTS[BOT.act]
	BOT.t += BOT.dt
	if BOT.t >= A[1] then
		BOT.act = 0
		BOT.idle = after - math.random(3, 6)
		return P
	end
	local ok
	if A[2] then
		local e = 0.4
		local tt = math.clamp(BOT.t, e, A[1] - e) - e
		ok = pcall(A[3], tt / (A[1] - 2 * e), tt, P, BOT)
		local k = if BOT.t < e then BOT.t / e elseif BOT.t > A[1] - e then (A[1] - BOT.t) / e else 1
		P.ox *= k
		P.oy = P.oy * k + BOT.band * k * k
	else
		ok = pcall(A[3], BOT.t / A[1], BOT.t, P, BOT)
	end
	if not ok then
		BOT.act, BOT.idle = 0, 0
		return F.pose_new()
	end
	return P
end

local SPIN = { "Sniffing", "Spoofing", "Routing", "Brewing", "Leafing", "Tunnelling" }

-- The menu, as a coding tool's prompt: the mascot and the tool's name, a
-- working line, the link and the place, the target, then the commands. The
-- shell is green; the bot's colour says how things stand (grey on little
-- power, yellow after a failed try on this car, blue on a weak signal, green
-- on a clean car). Left alone for eight seconds it starts doing things.
-- Under the commands the shell never rests: short lines that look like the
-- bot keeping the police off the line. Once in a long while (about one chance
-- in twenty for each minute the menu is up) an officer breaks into the
-- channel, is told where to go, and logs off.
F.cop = { buf = {}, last = 0.0, next = 0.3, chat = nil, chat_i = 0, chat_in = 0.0, roll_in = 60.0 }
F.COP_LINES = {
	"drop vcpd:%d", "null route 10.%d.%d", "jam scanner ch %d", "deny badge %d", "spoof cell 0x%s", "ghost imei ..%s", "burn log %d",
	"reroute tower %d", "vcpd ping: lost", "fw: unit %d drop", "mask gps +%dm", "kill tap 0x%s", "trace #%d blocked", "scrub plate %s",
	"hop proxy %d/9", "vcpd auth: denied", "mute dispatch %d", "wipe cam %s", "block warrant %d", "loop feed cam %d",
}
-- What can come over the channel. kind: who it is (cop: an officer; user:
-- another Larp Bot user near by; hacker: a rival; virus: something the bot
-- eats). w: how likely against the others. In the lines {u} is the caller's
-- handle, {a} the area the player is in, {h} four hex digits.
F.CHATS = {
	{ kind = "cop", w = 1, lines = { "<{u}> got ur location", "<you> fuck off", "<you> thugs otw 2 ur wife+kids", "* {u} logged off" } },
	{ kind = "cop", w = 1, lines = { "<{u}> we see u. stay put", "<you> fuck off pig", "<you> my boys r at ur house", "* {u} logged off" } },
	{ kind = "cop", w = 1, lines = { "<{u}> trace done. got u", "<you> fuck off. i got ur addr", "<you> sending thugs 2 ur fam", "* {u} logged off" } },
	{ kind = "user", w = 3, lines = { "<{u}> any1 in {a}?", "<you> yeah. whats up", "<{u}> vcpd van by the bridge", "<you> ty. ghosting", "* {u} left" } },
	{ kind = "user", w = 3, lines = { "<{u}> gm {a}" } },
	{ kind = "user", w = 3, lines = { "<{u}> ur bot got the leaf 2?", "<you> they all do", "<{u}> lol" } },
	{ kind = "user", w = 3, lines = { "<{u}> {a} cams r down 2nite", "<you> noted" } },
	{ kind = "user", w = 3, lines = { "<{u}> how u beat freq match", "<you> hold it. dont chase", "<{u}> ty legend", "* {u} left" } },
	{ kind = "user", w = 3, lines = { "<{u}> brute or defrag 1st?", "<you> defrag. brute eats ram", "<{u}> rip my ram then" } },
	{ kind = "user", w = 3, lines = { "<{u}> tech shop in {a}?", "<you> route --techshop", "<{u}> oh. duh", "* {u} left" } },
	{ kind = "user", w = 3, lines = { "<{u}> 3 stars rn. pray 4 me", "<you> ditch the car", "<{u}> its my moms car", "<you> ...", "* {u} lost signal" } },
	{ kind = "user", w = 3, lines = { "<{u}> selling tracker keys", "<you> not buying", "* {u} left" } },
	{ kind = "hacker", w = 2, lines = { "<{u}> nice imei. mine now", "<you> try it", "larpbot: bounce {u}", "* {u} kicked" } },
	{ kind = "hacker", w = 2, lines = { "<{u}> {a} is my turf", "<you> cry about it", "<{u}> watch ur ports", "larpbot: ports sealed", "* {u} timed out" } },
	{ kind = "hacker", w = 2, lines = { "<{u}> race u. 1 tracker", "<you> im busy", "<{u}> scared", "* {u} left" } },
	{ kind = "hacker", w = 2, lines = { "<{u}> {a}: 3 hot cars", "<you> which lot", "<{u}> 500 first", "<you> no", "<{u}> 200", "<you> no", "* {u} left" } },
	{ kind = "hacker", w = 2, lines = { "<{u}> i c ur screen lol", "larpbot: no u dont", "larpbot: fed him static", "* {u} rage quit" } },
	{ kind = "virus", w = 2, lines = { "!! inbound: worm.vcpd.b", "!! /dev/mem infected 12%", "larpbot: nom", "larpbot: nom nom", "!! /dev/mem infected 4%",
		"larpbot: *burp*", "worm eaten. all clean" } },
	{ kind = "virus", w = 2, lines = { "!! trojan in sms cache", "larpbot: found it", "larpbot: chewing 0x{h}", "larpbot: swallowed", "threat gone. tasty" } },
	{ kind = "virus", w = 2, lines = { "!! ransom.exe wants $500", "larpbot: lol no", "larpbot: eating ransom.exe", "larpbot: 100% eaten", "larpbot: u owe me a leaf" } },
	{ kind = "virus", w = 2, lines = { "!! spyware on mic 0x{h}", "larpbot: bit its head off", "mic clean" } },
}
F.AREAS = { ["VICE CITY"] = "vice city", ["DOWNTOWN"] = "downtown", ["VICE BEACH"] = "the beach", ["VICE KEYS"] = "the keys", ["SOUTH COAST"] = "s.coast",
	["PORT GELLHORN"] = "gellhorn", ["RURAL LEONIDA"] = "the sticks" }
F.HANDLES = { user = { "lb_", "bot_", "leaf_", "ifruit_" }, hacker = { "n0va", "zer0day", "gh0stpkt", "r00tkid", "k1llsw", "nullb0y" }, cop = { "ofc_" } }

function F.cop_line(): string
	local t = F.COP_LINES[math.random(1, #F.COP_LINES)]
	if string.find(t, "%s", 1, true) then
		return string.format(t, F.hx(4))
	end
	return (string.format(t, math.random(2, 99), math.random(2, 254)))
end

-- Something comes over the channel, by chance from the stream.
function F.cop_chat(how: string)
	local c = F.cop
	if c.chat ~= nil then
		return
	end
	local pick = nil
	local total = 0
	for _, e in ipairs(F.CHATS) do
		total += e.w
	end
	local roll = math.random() * total
	for _, e in ipairs(F.CHATS) do
		roll -= e.w
		if roll <= 0 then
			pick = e
			break
		end
	end
	if pick == nil then
		return
	end
	local stems = F.HANDLES[pick.kind]
	local who = ""
	if stems ~= nil then
		who = stems[math.random(1, #stems)]
		who ..= if pick.kind == "hacker" then tostring(math.random(2, 99)) else tostring(math.random(1000, 9999))
	end
	local area = F.AREAS[net.name] or "leonida"
	c.chat = {}
	for _, l in ipairs(pick.lines) do
		l = string.gsub(l, "{u}", who)
		l = string.gsub(l, "{a}", area)
		l = string.gsub(l, "{h}", F.hx(4))
		table.insert(c.chat, l)
	end
	c.kind = pick.kind
	c.chat_i, c.chat_in = 0, 0.4
	home_note = "" -- the note would take the letters the chat needs
	vise.log(string.format("%schannel: %s %s (%s), %d lines", TAG, pick.kind, who, how, #c.chat))
end

function F.cop_step()
	local c = F.cop
	local dt = math.clamp(anim_t - c.last, 0, 0.5)
	c.last = anim_t
	if c.chat ~= nil then
		c.chat_in -= dt
		if c.chat_in <= 0 then
			c.chat_i += 1
			local line = c.chat[c.chat_i]
			if line == nil then
				c.chat = nil
				c.next = 0.6
			else
				table.insert(c.buf, line)
				c.chat_in = if c.chat_i == #c.chat then 2.6 elseif c.chat_i == 1 then 2.0 else 1.4
			end
		end
	else
		c.next -= dt
		if c.next <= 0 then
			c.next = 0.3 + math.random() * 0.5
			table.insert(c.buf, "$ " .. F.cop_line())
		end
		c.roll_in -= dt
		if c.roll_in <= 0 then
			c.roll_in = 60.0
			-- one chance in four a minute that somebody is on the channel;
			-- the officer is about one in sixteen of those
			if math.random() < (F.CHAT_ODDS[F.opt("chat")] or 0.25) then
				F.cop_chat("by chance")
			end
		end
	end
	while #c.buf > 3 do
		table.remove(c.buf, 1)
	end
end

-- The ai and settings screens use the whole display: the title bar sits on
-- its top edge and the button line near its bottom (F.edge, set per frame).
F.edge = { 0, 0 }
F.LOOK_EYES = { "auto", "wide", "left", "right", "up", "down", "happy", "sleepy", "angry", "wink", "closed" }
F.LOOK_ARMS = { 0, 1, -1, 2, 3, 4 }
F.LOOK_TINTS = { { 218, 119, 86, 1 }, { 232, 150, 70, 1 }, { 226, 96, 110, 1 }, { 240, 180, 90, 1 }, { 200, 110, 160, 1 } }

-- The bot's other shapes (./config, "bot"): 2 a blue wizard with a pointed
-- hat, a beard and a staff; 3 a green tree with branches and bark. Each keeps
-- a leaf. Only its everyday orange changes colour: red, grey and the other
-- moods stay as they are.
F.SKIN_BODY = { [2] = { 70, 130, 230, 1 }, [3] = { 104, 150, 72, 1 } }
-- (the happy green of a clean car or a win is a mood of the classic bot: the others keep their own colour and just smile)
F.WARM = { [C_BODY] = true, [C_GREEN] = true }
for _, t in ipairs(F.LOOK_TINTS) do
	F.WARM[t] = true
end

function F.skin_body(): any
	return F.SKIN_BODY[F.opt("skin")] or C_BODY
end

function F.draw_ask(x: number, y: number, w: number, h: number)
	local pad = w * 0.05
	local inner = w - pad * 2
	local size = h * 0.03
	local a = F.ask
	Draw.clip(nil)
	local top, bottom = F.edge[1], F.edge[2]
	local th = F.win_bar(x, top, w, size * 0.85, "larp ai")
	if a.out ~= nil then
		F.draw_console(x, top + th - h * 0.02, w, h, a.out, a.t, F.pace())
		F.hint(x + pad, bottom - size * 2.0, size * 0.85, { "btn_dpad_left", "btn_b", "back" }, C_DIM)
		return
	end
	-- the bot, big, and never the same for long: eleven faces by six arm
	-- poses is sixty-six looks, in five shades
	local low = F.low_power()
	local look = math.floor(anim_t / 2.2)
	local col, P = F.mood(if low then "low" else "idle")
	if not low and F.opt("looks") == 1 then
		P = F.pose_new()
		P.eyes = F.LOOK_EYES[look % #F.LOOK_EYES + 1]
		P.arms = F.LOOK_ARMS[look % #F.LOOK_ARMS + 1]
		P.limbs = look % 4 == 0
		P.mouth = if look % 3 == 0 then 0.5 + 0.5 * math.abs(math.sin(anim_t * 6)) else nil
		col = F.LOOK_TINTS[look % #F.LOOK_TINTS + 1]
	end
	-- big, in the middle of the display (its body is seven units wide)
	local u = h * 0.034
	local by = top + th + u * 4.0
	F.draw_mascot(x + w * 0.5 - u * 3.5, by, u, P, col)
	-- the questions stand as cipher; the one the mark is on is read out letter by letter
	local list = F.ask_list()
	local n = #list
	local rows = 5
	local first = math.clamp(a.sel - 2, 1, math.max(1, n - rows + 1))
	local last = math.min(n, first + rows - 1)
	local tick = math.floor(anim_t * 5)
	local ly = by + u * 8.0
	if first > 1 then
		text("^", x + w - pad, ly - size * 1.3, size * 0.8, C_DIM, nil, "right")
	end
	for i = first, last do
		local on = i == a.sel
		if on then
			Draw.rect(x + pad * 0.5, ly - size * 0.1, w - pad, size * 1.25, C_TERM)
		end
		local shown = if on then math.floor((anim_t - (a.sel_at or -9)) * 45) else 0
		local tag = string.format("%02X: ", (i * 53 + 17) % 256)
		text(tag .. F.cipher(list[i][1], shown, i, tick), x + pad, ly, size * 0.92, if on then C_INK else C_CYAN, nil, nil, inner)
		ly += size * 2.0
	end
	if last < n then
		text("v", x + w - pad, ly - size * 0.6, size * 0.8, C_DIM, nil, "right")
	end
	if low then
		text("! low cpu / ram: it cannot think", x + pad, ly + size * 0.3, size * 0.9, C_ORANGE, nil, nil, inner)
	end
	F.hint(x + pad, bottom - size * 2.0, size * 0.85, { "btn_dpad_right", "ask", "btn_dpad_left", "btn_b", "back" }, C_DIM)
end

-- Under the settings: the bot against its evil twin. Each has its own
-- shape: the good one orange with its leaf, a halo and a green blade; the
-- evil one purple with horns, red slit eyes, teeth, a dead leaf and a red
-- blade. They walk in, the blades meet in sparks, one is thrown back (they
-- in one of twelve ways), and each has four lives on a bar. All movement
-- runs on sines of the clock, so it stays smooth at any frame rate.
-- (twelve different rounds, see F.draw_duel)
F.duel = { round = -1, g = 4, e = 4 }
-- who loses a life in each kind of round: 1 the good one, 2 the evil one, 3 both, 0 nobody
F.DUEL_COST = { [0] = 2, 1, 0, 2, 0, 2, 0, 2, 2, 1, 3, 0 }

function F.duel_tint(c: any, a: number): any
	return if a >= 1 then c else { c[1], c[2], c[3], (c[4] or 1) * a }
end

-- The good one, facing right. bx, top: its body's top left when standing; sq
-- squashes it (the feet stay down), a fades it.
function F.duel_good(bx: number, top: number, u: number, sq: number, a: number, st: number, lift: number, reach: number, glow: number)
	local T = F.duel_tint
	local y = top + u * 4.4 * (1 - sq)
	Draw.rect(bx + u * (1.5 - glow), y - u * (3.6 + glow), u * (4 + glow * 2), u * 0.5, T({ 255, 236, 140, 0.9 }, a)) -- halo
	Draw.rect(bx + u * 3.2, y - u * 1.6, u * 0.6, u * 1.6, T(C_LEAF, a)) -- stem
	Draw.rect(bx + u * 3.6, y - u * 2.5, u * 2.3, u * 1.0, T(C_LEAF, a)) -- leaf
	local sk = F.opt("skin")
	if sk == 2 then
		Draw.rect(bx - u * 0.4, y - u * 0.8, u * 7.8, u * 0.8, T({ 46, 76, 160, 1 }, a))
		Draw.rect(bx + u * 1.4, y - u * 2.2, u * 4.2, u * 1.4, T({ 46, 76, 160, 1 }, a))
	elseif sk == 3 then
		Draw.rect(bx + u * 0.8, y - u * 1.3, u * 2.0, u * 0.5, T({ 92, 66, 40, 1 }, a))
		Draw.rect(bx + u * 0.2, y - u * 2.2, u * 1.7, u * 0.9, T(C_LEAF, a))
	else
		F.ov("duel", bx, y, u, u, a)
	end
	Draw.rect(bx, y, u * 7, u * 4.4 * sq, T(F.skin_body(), a))
	Draw.rect(bx + u * 2.4, y + u * 1.3 * sq, u, u * 1.4 * sq, T(C_INK, a))
	Draw.rect(bx + u * 5.1, y + u * 1.3 * sq, u, u * 1.4 * sq, T(C_INK, a))
	Draw.rect(bx + u * 3.2, y + u * 3.2 * sq, u * 1.9, u * 0.4, T(C_INK, a)) -- a calm mouth
	Draw.rect(bx + u * 1.2, top + u * 4.4, u * 1.1, u * (if st == 0 then 1.8 else 1.2), T(F.skin_body(), a))
	Draw.rect(bx + u * 4.7, top + u * 4.4, u * 1.1, u * (if st == 0 then 1.2 else 1.8), T(F.skin_body(), a))
	Draw.rect(bx + u * 7, y + u * 1.8 * sq - lift * 0.5, u * 1.2, u * 1.1, T(F.skin_body(), a)) -- arm
	Draw.rect(bx + u * 8.2, y + u * 2.0 * sq - lift, reach, u * 0.6, T({ 160, 255, 170, 1 }, a)) -- leaf blade
end

-- The evil one. face -1: blade to the left (the usual); 1: to the right.
-- flash turns it white for a moment (it was hit).
function F.duel_evil(bx: number, top: number, u: number, sq: number, a: number, st: number, lift: number, reach: number, flash: number, face: number)
	local T = F.duel_tint
	local EVIL = if flash > 0.5 then { 245, 235, 255, 1 } else { 104, 40, 150, 1 }
	local HOT = { 255, 60, 50, 1 }
	local DARK = { 26, 8, 36, 1 }
	local DEAD = { 84, 84, 84, 1 }
	local y = top + u * 4.4 * (1 - sq)
	Draw.rect(bx + u * 0.3, y - u * 1.5, u * 1.0, u * 1.5, T(EVIL, a)) -- horns
	Draw.rect(bx + u * 5.7, y - u * 1.5, u * 1.0, u * 1.5, T(EVIL, a))
	Draw.rect(bx - u * 0.1, y - u * 2.2, u * 0.8, u * 0.8, T(HOT, a)) -- their tips
	Draw.rect(bx + u * 6.3, y - u * 2.2, u * 0.8, u * 0.8, T(HOT, a))
	Draw.rect(bx + u * 3.2, y - u * 1.0, u * 0.6, u * 1.0, T(DEAD, a)) -- what is left of its leaf
	Draw.rect(bx + u * 1.6, y - u * 1.1, u * 1.8, u * 0.6, T(DEAD, a))
	Draw.rect(bx, y, u * 7, u * 4.4 * sq, T(EVIL, a))
	Draw.rect(bx + u * 0.7, y + u * 0.8 * sq, u * 1.9, u * 0.45, T(DARK, a)) -- brows
	Draw.rect(bx + u * 3.5, y + u * 0.8 * sq, u * 1.9, u * 0.45, T(DARK, a))
	Draw.rect(bx + u * 0.9, y + u * 1.4 * sq, u * 1.4, u * 0.8 * sq, T(HOT, a)) -- slit eyes
	Draw.rect(bx + u * 3.7, y + u * 1.4 * sq, u * 1.4, u * 0.8 * sq, T(HOT, a))
	Draw.rect(bx + u * 1.6, y + u * 2.9 * sq, u * 3.2, u * 1.0 * sq, T(DARK, a)) -- mouth
	Draw.rect(bx + u * 2.0, y + u * 2.9 * sq, u * 0.6, u * 0.5 * sq, T({ 240, 240, 240, 1 }, a)) -- teeth
	Draw.rect(bx + u * 3.2, y + u * 2.9 * sq, u * 0.6, u * 0.5 * sq, T({ 240, 240, 240, 1 }, a))
	Draw.rect(bx + u * 1.2, top + u * 4.4, u * 1.1, u * (if st == 0 then 1.2 else 1.8), T(EVIL, a))
	Draw.rect(bx + u * 4.7, top + u * 4.4, u * 1.1, u * (if st == 0 then 1.8 else 1.2), T(EVIL, a))
	if face < 0 then
		Draw.rect(bx - u * 1.2, y + u * 1.8 * sq - lift * 0.5, u * 1.2, u * 1.1, T(EVIL, a)) -- arm
		Draw.rect(bx - u * 1.2 - reach, y + u * 2.0 * sq - lift, reach, u * 0.6, T(HOT, a)) -- red blade
	else
		Draw.rect(bx + u * 7, y + u * 1.8 * sq - lift * 0.5, u * 1.2, u * 1.1, T(EVIL, a))
		Draw.rect(bx + u * 8.2, y + u * 2.0 * sq - lift, reach, u * 0.6, T(HOT, a))
	end
end

-- Where they fight, behind them; it changes every four rounds. 0: the city
-- at night (skyline, lit windows, a moon, stars); 1: a server room (racks
-- with blinking lights, a cable tray); 2: the beach at sunset (sun, sea,
-- two palms). The ground line runs under their feet.
function F.duel_scene(x: number, base: number, wdt: number, u: number, which: number)
	local floor_y = base + u * 6.3
	local sky = base - u * 6
	if which == 0 then
		local FAR = { 40, 60, 90, 0.55 }
		local heights = { 5, 8, 4, 9.5, 6, 3.5, 7.5, 5.5 }
		local bwd = wdt / #heights
		for i, hh in ipairs(heights) do
			Draw.rect(x + (i - 1) * bwd, floor_y - u * hh, bwd - u * 0.4, u * hh, FAR)
		end
		for i = 1, 6 do -- windows, a few of them going on and off
			local on = math.sin(anim_t * 0.7 + i * 2.1) > -0.3
			if on then
				local col = (i * 3) % #heights
				Draw.rect(x + col * bwd + bwd * 0.3, floor_y - u * (heights[col + 1] - 1.2 - (i % 2) * 1.4), u * 0.7, u * 0.7, { 255, 220, 120, 0.75 })
			end
		end
		Draw.rect(x + wdt * 0.78, sky - u * 1.5, u * 2.6, u * 2.6, { 240, 240, 210, 0.85 }) -- moon
		Draw.rect(x + wdt * 0.78 + u * 1.2, sky - u * 1.5, u * 1.4, u * 1.4, C_BG) -- its bite
		for i = 1, 4 do
			Draw.rect(x + wdt * (0.08 + i * 0.15), sky - u * (i % 3), u * 0.35, u * 0.35, { 255, 255, 255, 0.35 + 0.35 * math.sin(anim_t * 3 + i * 1.7) })
		end
	elseif which == 1 then
		local RACK = { 30, 70, 60, 0.6 }
		local n = 6
		local rw = wdt / n
		for i = 1, n do
			local rx = x + (i - 1) * rw
			Draw.rect(rx + u * 0.4, floor_y - u * 9, rw - u * 0.8, u * 9, RACK)
			for k = 0, 2 do
				local lit = math.sin(anim_t * (3 + i) + k * 2.2 + i) > 0
				Draw.rect(rx + u * 1.0, floor_y - u * (8 - k * 2.6), u * 0.6, u * 0.5, if lit then { 80, 255, 150, 0.9 } else { 255, 60, 50, 0.5 })
			end
		end
		Draw.rect(x, sky - u * 4, wdt, u * 0.5, { 110, 170, 140, 0.4 }) -- cable tray
	else
		Draw.rect(x, floor_y - u * 4.2, wdt, u * 4.2, { 30, 80, 120, 0.45 }) -- sea
		local sx = x + wdt * 0.5
		for k = 0, 3 do -- the sun going under, in bands
			local half = u * (4.2 - k * 0.9)
			Draw.rect(sx - half, floor_y - u * (4.2 + (k + 1) * 1.0), half * 2, u * 0.8, { 255, 140 + k * 25, 60, 0.8 })
		end
		for k = 0, 2 do -- light on the water
			local wob = math.sin(anim_t * 1.5 + k * 2) * u * 0.8
			Draw.rect(sx - u * (3 - k) + wob, floor_y - u * (3.4 - k * 1.2), u * (6 - k * 2), u * 0.3, { 255, 200, 120, 0.5 })
		end
		for i = 0, 1 do -- palms
			local px = x + wdt * (0.14 + i * 0.74)
			local sway = math.sin(anim_t * 1.2 + i * 2) * u * 0.5
			Draw.rect(px, floor_y - u * 9, u * 0.8, u * 9, { 20, 40, 30, 0.9 })
			Draw.rect(px - u * 2.6 + sway, floor_y - u * 9.6, u * 3, u * 0.8, { 30, 90, 50, 0.9 })
			Draw.rect(px + u * 0.4 + sway, floor_y - u * 9.6, u * 3, u * 0.8, { 30, 90, 50, 0.9 })
			Draw.rect(px - u * 1.4 + sway * 0.5, floor_y - u * 10.3, u * 3.6, u * 0.7, { 30, 90, 50, 0.9 })
		end
	end
	Draw.rect(x, floor_y, wdt, u * 0.4, { 255, 255, 255, 0.25 }) -- the ground
end

-- Twelve kinds of round, each seen once in every twelve: 0 blades meet, the
-- evil one is thrown; 1 the good one is thrown; 2 a draw, both bounce; 3 the
-- good one jumps and lands on the evil one; 4 the evil one fires a beam, the
-- good one ducks; 5 a thrown leaf hits; 6 a fireball, stopped by a shield;
-- 7 the evil one swells up and is popped; 8 a spinning blade sends it high;
-- 9 it vanishes and comes up behind; 10 both go down flat; 11 a rest: the
-- good one heals, the evil one shakes with rage.
function F.draw_duel(x: number, base: number, wdt: number, u: number)
	local T = 2.4
	local p = (anim_t % T) / T
	local round = math.floor(anim_t / T)
	local kind = (round * 7 + math.floor(round / 12) * 5) % 12
	local D = F.duel
	if round ~= D.round then
		-- the round before this one is over: take its lives
		if D.round >= 0 then
			local cost = F.DUEL_COST[D.kind or 0] or 0
			if cost == 1 or cost == 3 then
				D.g -= 1
			end
			if cost == 2 or cost == 3 then
				D.e -= 1
			end
			if D.kind == 11 then
				D.g = math.min(4, D.g + 1)
			end
			if D.g <= 0 or D.e <= 0 then
				D.g, D.e = 4, 4
			end
		end
		D.round, D.kind = round, kind
	end
	local function arc(from: number, to: number): number -- 0, up to 1, back to 0 between two points of the round
		return math.sin(math.clamp((p - from) / (to - from), 0, 1) * math.pi)
	end
	local function ramp(from: number, to: number): number -- 0 to 1 between two points of the round
		return math.clamp((p - from) / (to - from), 0, 1)
	end
	local s = 0.5 - 0.5 * math.cos(p * math.pi * 2) -- 0 apart, 1 blade to blade
	local far = kind == 4 or kind == 5 or kind == 6 or kind == 11 -- fought from a distance
	if far then
		s *= 0.25
	end
	local travel = (wdt - u * 23) / 2
	local clash = if far or kind == 3 or kind == 9 then 0 else math.max(0, (s - 0.82) / 0.18)
	local thrown = arc(0.5, 1.0)
	local walk = 1 - s
	local st = math.floor(anim_t * 6) % 2
	local gdx, gdy, gsq, ga, glow = 0.0, 0.0, 1.0, 1.0, 0.0
	local edx, edy, esq, ea, esc, eflash, eface = 0.0, 0.0, 1.0, 1.0, 1.0, 0.0, -1
	local glift, elift = u * 1.6 * clash, u * 1.6 * clash
	if kind == 0 then
		edx, edy = thrown * 2.5, thrown * 3
	elseif kind == 1 then
		gdx, gdy = -thrown * 2.5, thrown * 3
	elseif kind == 2 then
		gdx, gdy, edx, edy = -thrown * 1.6, thrown * 1.8, thrown * 1.6, thrown * 1.8
	elseif kind == 3 then
		local jump = arc(0.2, 0.62)
		gdy, gdx = jump * 7, ramp(0.2, 0.62) * 5.5 * (1 - ramp(0.8, 1.0))
		esq = 1 - 0.6 * arc(0.55, 0.95)
	elseif kind == 4 then
		gsq = 1 - 0.55 * arc(0.28, 0.75)
	elseif kind == 5 then
		eflash = arc(0.6, 0.8)
		edx = arc(0.6, 0.95) * 2
	elseif kind == 7 then
		esc = 1 + 0.7 * arc(0.1, 0.5) - 0.35 * arc(0.5, 0.9)
		edx = arc(0.5, 0.9) * 2
	elseif kind == 8 then
		glift = u * (1.2 + 2.2 * math.sin(p * math.pi * 10)) * ramp(0.25, 0.5) * (1 - ramp(0.7, 0.9))
		edx, edy = thrown * 3.5, thrown * 8
	elseif kind == 9 then
		ea = 1 - arc(0.25, 0.45) - arc(0.78, 0.94)
		gdy = arc(0.55, 0.75) * 2.5
	elseif kind == 10 then
		gsq, esq = 1 - 0.7 * arc(0.5, 0.95), 1 - 0.7 * arc(0.5, 0.95)
	elseif kind == 11 then
		glow = 0.5 + 0.5 * math.sin(anim_t * 8)
		edx = math.sin(anim_t * 40) * 0.35
	end
	local gx = x + s * travel + gdx * u
	local ex = x + wdt - u * 7 - s * travel + edx * u
	if kind == 9 and p > 0.35 and p < 0.86 then
		ex = gx - u * 12.5 -- behind the good one
		eface = 1
		elift = u * 1.2 * arc(0.5, 0.7)
	end
	local gy = base - math.abs(math.sin(anim_t * 9)) * u * 0.6 * walk - gdy * u
	local ue = u * esc
	local ey = base + u * 4.4 - ue * 4.4 - math.abs(math.sin(anim_t * 9 + 1.5)) * u * 0.6 * walk - edy * u
	local reach = u * (1.5 + 2.5 * s)

	F.duel_scene(x, base, wdt, u, math.floor(round / 4) % 3)

	-- lives
	local bw = u * 7
	Draw.rect(x, base - u * 7.5, bw, u * 0.6, { 255, 255, 255, 0.12 })
	Draw.rect(x, base - u * 7.5, bw * D.g / 4, u * 0.6, C_LEAF)
	Draw.rect(x + wdt - bw, base - u * 7.5, bw, u * 0.6, { 255, 255, 255, 0.12 })
	Draw.rect(x + wdt - bw * D.e / 4, base - u * 7.5, bw * D.e / 4, u * 0.6, { 255, 60, 50, 1 })

	F.duel_good(gx, gy, u, gsq, ga, st, glift, reach, glow)
	if ea > 0.03 then
		F.duel_evil(ex, ey, ue, esq, math.clamp(ea, 0, 1), st, elift, reach * esc, eflash, eface)
	end

	-- what flies between them
	local mid_y = base + u * 2.0
	if kind == 4 then
		local beam = arc(0.36, 0.66)
		if beam > 0.05 then
			Draw.rect(gx - u * 2, ey + u * 1.5, ex - gx + u * 2, u * 0.7, { 255, 60, 50, beam })
			Draw.rect(gx - u * 2, ey + u * 1.7, ex - gx + u * 2, u * 0.25, { 255, 230, 220, beam })
		end
	elseif kind == 5 and p > 0.25 and p < 0.62 then
		local k = ramp(0.25, 0.62)
		local lx = gx + u * 8 + (ex - gx - u * 8) * k
		Draw.rect(lx, mid_y - math.sin(k * math.pi) * u * 3, u * 1.8, u * 0.9, C_LEAF)
		Draw.rect(lx - u * 0.8, mid_y - math.sin(k * math.pi) * u * 3 + u * 0.3, u * 0.8, u * 0.3, C_LEAF)
	elseif kind == 6 then
		local up = arc(0.15, 0.85)
		if up > 0.05 then
			Draw.rect(gx + u * 9.5, base - u * 1.5, u * 0.8, u * 7.5, { 120, 255, 170, up * 0.9 }) -- the shield
		end
		if p > 0.25 and p < 0.6 then
			local k = ramp(0.25, 0.6)
			local fx = ex - u * 2 - (ex - gx - u * 13) * k
			Draw.rect(fx, mid_y - u * 0.6, u * 1.5, u * 1.5, { 255, 90, 40, 1 })
			Draw.rect(fx + u * 1.5, mid_y - u * 0.2, u * 1.4, u * 0.7, { 255, 190, 60, 0.8 })
		end
		clash = arc(0.58, 0.78) -- sparks on the shield
	elseif kind == 11 then
		for k = 0, 2 do
			local up = (anim_t * 0.9 + k / 3) % 1
			Draw.rect(gx + u * (0.5 + k * 2.6), gy - up * u * 5, u * 0.9, u * 0.3, { 120, 255, 150, 1 - up })
			Draw.rect(gx + u * (0.8 + k * 2.6), gy - up * u * 5 - u * 0.3, u * 0.3, u * 0.9, { 120, 255, 150, 1 - up })
		end
	end
	if kind == 3 then
		clash = arc(0.6, 0.75) -- dust where it lands
	elseif kind == 9 then
		clash = arc(0.5, 0.7)
	end
	-- sparks
	if clash > 0.02 then
		local mx = if kind == 6 then gx + u * 10 elseif kind == 9 then gx - u * 1 elseif kind == 3 then ex + u * 3.5 else (gx + u * 7 + ex) / 2
		local my = if kind == 3 then base + u * 5 else mid_y - u * 1.6 * clash
		local out = u * (0.8 + 2.4 * clash)
		local SPARK = { 255, 230, 120, math.min(1, clash) }
		Draw.rect(mx - out, my - out, u * 0.6, u * 0.6, SPARK)
		Draw.rect(mx + out, my - out * 0.7, u * 0.6, u * 0.6, SPARK)
		Draw.rect(mx - out * 0.6, my + out * 0.8, u * 0.5, u * 0.5, SPARK)
		Draw.rect(mx + out * 0.5, my + out, u * 0.5, u * 0.5, SPARK)
		Draw.rect(mx - u * 0.4, my - u * 0.4, u * 0.8, u * 0.8, { 255, 255, 255, math.min(1, clash) })
	end
end

function F.draw_set(x: number, y: number, w: number, h: number)
	local pad = w * 0.05
	local inner = w - pad * 2
	local size = h * 0.03
	Draw.clip(nil)
	local top, bottom = F.edge[1], F.edge[2]
	local ly = top + F.win_bar(x, top, w, size * 0.85, "larp bot config") + size * 1.6
	-- nine settings in view at a time, the list moving with the one picked (thirteen
	-- rows of letters and the fight under them would be more pieces than a frame holds)
	local n = #F.SET
	local first = math.clamp(F.set.top or 1, math.max(1, F.set.sel - 8), F.set.sel)
	first = math.clamp(first, 1, math.max(1, n - 8))
	F.set.top = first
	local last = math.min(n, first + 8)
	for i = first, last do
		local st = F.SET[i]
		local on = i == F.set.sel
		if on then
			Draw.rect(x + pad * 0.5, ly - size * 0.1, w - pad, size * 1.25, C_TERM)
		end
		text(st.label, x + pad, ly, size, if on then C_INK else C_TERM, nil, nil, inner * 0.62)
		text("< " .. st.names[F.opt(st.key)] .. " >", x + w - pad, ly, size, if on then C_INK else C_CYAN, nil, "right")
		ly += size * 2.0
	end
	if first > 1 then
		text("^", x + pad * 0.2, top + size * 2.9, size * 0.8, C_DIM)
	end
	if last < n then
		text("v", x + pad * 0.2, ly - size * 2.0, size * 0.8, C_DIM)
	end
	-- the button line goes after five seconds and the show moves down into its room
	local hint_y = bottom - size * 2.0
	if (F.set.open_t or 0) < 5 then
		F.hint(x + pad, hint_y, size * 0.85, { "btn_dpad_right", "change", "btn_b", "back" }, C_DIM)
	else
		hint_y = bottom - size * 0.6
	end
	if F.opt("fight") == 2 then
		local u = h * 0.011
		F.draw_duel(x + pad, hint_y - u * 9, inner, u)
	end
end

function F.draw_home_term(x: number, y: number, w: number, h: number)
	local pad = w * 0.05
	local inner = w - pad * 2
	local size = h * 0.03
	local step = size * 1.5
	local veh = F.current_vehicle()
	local kind = if veh ~= nil then F.tracker_on(veh) else nil
	local rec = if veh ~= nil then cars[veh] else nil
	local fails = if rec ~= nil then rec.fails else 0
	Draw.clip(nil) -- the whole display, from its top edge to near its bottom
	local ly = F.edge[1] + h * 0.035
	local u = h * 0.0085
	local home_y = ly + u * 2.4
	local mood = if F.low_power() then "low" elseif fails > 0 then "warn" elseif net.bars <= 1 then "weak"
		elseif veh ~= nil and kind == nil then "clean" else "idle"
	local eating = F.cop.chat ~= nil and F.cop.kind == "virus"
	if eating then
		mood = "angry" -- red, with arms and a mouth, while it eats what came in
	end
	local col, P = F.mood(mood)
	BOT.band = (F.edge[2] - h * 0.14 - home_y) / u
	BOT.maxx = inner / u - 10
	local acting = F.bot_pose(true, 8)
	if eating then
		BOT.idle, BOT.act = 0, 0
	elseif BOT.act ~= 0 then
		P = acting
	elseif mood == "idle" then
		P = F.pose_new() -- nothing to tap at on the menu
	end
	local tx = x + pad + u * 11
	text("larp bot 6.0", tx, ly, size * 1.3, C_TERM, "bold", nil, inner - u * 11)
	text("root@ifruit  tty0", tx, ly + size * 1.7, size * 0.9, C_DIM, nil, nil, inner - u * 11)
	if F.oc() then
		F.draw_bolt(x + w - pad - size * 1.3, ly, size * 1.2)
	end
	ly += size * 3.7
	local word = SPIN[math.floor(anim_t / 2.5) % #SPIN + 1]
	text(string.format("%s %s... (%ds)", if blink < 0.5 then "*" else "+", word, math.floor(open_for)), x + pad, ly, size, C_TERM, nil, nil, inner)
	ly += step * 1.1
	Draw.rect(x + pad, ly, inner, 2, { 255, 255, 255, 0.14 })
	ly += step * 0.4
	-- the link: bars, the network, the place
	text("net", x + pad, ly, size, C_DIM)
	local bx = x + pad + size * 2.3
	for i = 1, 4 do
		local bh = size * (0.2 + 0.2 * i)
		Draw.rect(bx + (i - 1) * size * 0.42, ly + size * 1.05 - bh, size * 0.3, bh, if i <= net.bars then C_TERM else { 255, 255, 255, 0.16 })
	end
	text(string.format("%s %s", F.NET_GEN[net.bars] or "LTE", net.name), bx + size * 2.0, ly, size, C_TERM, nil, nil, inner - size * 4.4)
	ly += step
	text(string.format("gps  %d, %d", math.floor(net.x), math.floor(net.y)), x + pad, ly, size, C_DIM, nil, nil, inner)
	ly += step
	local line = "none: not in a vehicle"
	if veh ~= nil then
		if kind ~= nil then
			line = kind .. " tracker LIVE"
		elseif rec ~= nil and rec.hacked then
			line = "hacked: clean"
		else
			line = "no tracker"
		end
	end
	text("tgt  " .. line, x + pad, ly, size, if veh ~= nil then C_TERM else C_DIM, nil, nil, inner)
	ly += step
	text(string.format("sys  cpu %d ram %d fails %d", cpu, ram, fails), x + pad, ly, size, C_DIM, nil, nil, inner)
	ly += step * 1.15
	Draw.rect(x + pad, ly, inner, 2, { 255, 255, 255, 0.14 })
	ly += step * 0.55
	-- the commands, nothing beside them
	local rows = F.rows_n()
	local rsize = size * 1.05
	local rstep = rsize * (if rows > 6 then 1.5 else 1.6) -- room for it now that the display's edges are used
	local top, bottom = F.row_window(rows)
	for i = top, bottom do
		local label = F.row_label(ROWS_TERM, i)
		local on = i == selected
		if on then
			Draw.rect(x + pad * 0.5, ly - rsize * 0.08, w - pad, rsize * 1.2, C_TERM) -- just the line's own height
		end
		text((if on then "> " else "  ") .. label, x + pad, ly, rsize, if on then C_INK else C_TERM, nil, nil, inner)
		-- more commands above or below the seven in view
		if i == top and top > 1 then
			text("^", x + w - pad, ly, rsize, if on then C_INK else C_DIM, nil, "right")
		elseif i == bottom and bottom < rows then
			text("v", x + w - pad, ly, rsize, if on then C_INK else C_DIM, nil, "right")
		end
		ly += rstep
	end
	ly += step * 0.2
	if home_note ~= "" then
		text("! " .. home_note, x + pad, ly, size, C_TERM, nil, nil, inner)
		ly += step
	end
	-- the button line shows for the menu's first seconds only; its letters then go to the log
	F.menu.hint_t += BOT.dt
	-- (v106: no button line on the menu any more unless the setting asks for it; the room goes to the log)
	local hint_on = F.opt("hint") == 2
	-- the stream: as many of the newest lines as the frame's letters allow.
	-- Off in the settings, and off while the low power mode setting is on.
	-- (Until v105 it also went off whenever the processor or memory was under
	-- 50, which read as "low power mode is still on" after it was switched off.)
	local log_on = F.opt("log") == 2 and not F.eco()
	if log_on then
		F.cop_step()
	end
	local cbuf = F.cop.buf
	local budget = (if screen == "flood" then 0 else 56) - (if home_note ~= "" then #home_note + 2 else 0) - (if rows > 6 then 12 else 0) + (if hint_on then 0 else 10) - (if F.oc() then 6 else 0)
	local take, used = 0, 0
	for i = #cbuf, 1, -1 do
		if take >= 3 or used + #cbuf[i] > budget then
			break
		end
		used += #cbuf[i]
		take += 1
	end
	-- drawn as a little terminal pane: a rule and a bar down the side, "$" on
	-- the bot's own commands, a cursor on the newest line, and the bot's face
	-- where it (or the player through it) answers somebody
	local csize = size * 0.85
	if not log_on then
		take = 0
		if F.opt("log") == 2 then
			text("log off: low power mode", x + pad, ly, csize, C_DIM, nil, nil, inner)
		end
	else
		ly += csize * 0.9 -- a little air under the commands
		ly += F.win_bar(x + pad, ly - csize * 0.35, inner, csize, "admin server log")
	end
	if take > 0 then
		Draw.rect(x + pad, ly - csize * 0.1, 2, csize * 1.4 * take, { C_TERM[1], C_TERM[2], C_TERM[3], 0.45 })
	end
	local cx = x + pad + csize * 0.6
	for i = #cbuf - take + 1, #cbuf do
		local line = cbuf[i]
		local newest = i == #cbuf
		local colr = if newest then C_TERM else C_DIM
		local said = nil
		if string.sub(line, 1, 6) == "<you> " then
			said = string.sub(line, 7)
		elseif string.sub(line, 1, 9) == "larpbot: " then
			said = string.sub(line, 10)
		elseif string.sub(line, 1, 2) == "$ " then -- the bot's own commands carry its logo too
			said = string.sub(line, 3)
		elseif newest and string.sub(line, 1, 2) == "!!" then
			colr = C_RED
		elseif newest and string.sub(line, 1, 1) == "<" then
			colr = C_CYAN
		end
		if newest and math.floor(anim_t * 2) % 2 == 0 then
			line ..= " _"
			if said ~= nil then
				said ..= " _"
			end
		end
		if said ~= nil then
			text(said, F.bot_logo(cx, ly, csize), ly, csize, colr, nil, nil, inner - csize * 2.3)
		else
			text(line, cx, ly, csize, colr, nil, nil, inner - csize * 0.6)
		end
		ly += csize * 1.4
	end
	if not r1_ok then
		text("press R1 once to arm it", x + pad, F.edge[2] - size * 2.0, size * 0.85, C_DIM, nil, nil, inner)
	elseif hint_on then
		F.hint(x + pad, F.edge[2] - size * 2.0, size * 0.85, { "btn_dpad_right", "/ R1 run", "btn_b", "exit" }, C_DIM)
	end
	-- the bot last, over whatever it walks across
	F.draw_mascot(x + pad + u, home_y, u, P, col)
end

function F.draw_defrag(x: number, y: number, w: number, h: number)
	local d = F.dfr
	local size = h * 0.026
	local m = w * 0.02
	-- one status line and the time bar on top, the button line at the bottom, blocks everywhere else
	local msg: string
	if d.done_in >= 0 then
		msg = "> " .. d.note
	elseif d.flash > 0 then
		msg = if d.good then string.format("> block moved  +%d", d.last or 1) else "> " .. d.why .. ": defrag stops"
	else
		msg = string.format("> pass %d/%d  +%d  cpu %d ram %d", d.round, d.rounds, F.dfr_gain(d.t) * (if F.oc() then 2 else 1), cpu, ram)
	end
	text(msg, x + m, y + size * 0.4, size, C_TERM, nil, nil, w - m * 2)
	local ty = y + size * 1.9
	Draw.rect(x + m, ty, w - m * 2, size * 0.22, { 255, 255, 255, 0.14 })
	Draw.rect(x + m, ty, (w - m * 2) * math.clamp(1 - d.t / d.limit, 0, 1), size * 0.22, C_TERM)
	local gy = ty + size * 0.6
	local gh = y + h * 0.955 - gy
	local gw = w - m * 2
	d.asp = gh / gw
	local cw, ch = gw / d.cols, gh / d.rws
	local gap = math.max(1, cw * 0.035)
	local shown = d.flash > 0 or d.done_in >= 0 -- the answer is up
	for i = 1, d.cols * d.rws do
		local cx = x + m + ((i - 1) % d.cols) * cw
		local cy = gy + math.floor((i - 1) / d.cols) * ch
		if i ~= d.odd then
			local a = d.lo + (1 - d.lo) * (((i * 7919 + d.seed) % 97) / 96)
			Draw.rect(cx + gap, cy + gap, cw - gap * 2, ch - gap * 2, { C_TERM[1], C_TERM[2], C_TERM[3], a })
		elseif shown then
			Draw.frame(cx + gap, cy + gap, cw - gap * 2, ch - gap * 2, 3, if d.good then C_GREEN else C_RED)
		end
		if i == d.sel and not shown then
			Draw.frame(cx, cy, cw, ch, math.max(3, cw * 0.06), F.C_HI)
		end
	end
	F.hint(x + m, y + h * 0.965, size * 0.85, { "btn_dpad_up", "btn_dpad_down", "btn_dpad_left", "btn_dpad_right", "move", "R1 pick", "btn_b", "stop" }, C_DIM)
end

function F.draw_wave(x: number, y: number, w: number, h: number)
	local top = F.draw_frame_top(x, y, w, h, "CARRIER", "match the signal")
	local pad = w * 0.06
	local inner = w - pad * 2
	local size = h * 0.03
	F.hint(x + pad, top + h * 0.025, size, { "btn_dpad_left", "btn_dpad_right", "freq", "btn_dpad_up", "btn_dpad_down", "height" }, C_DIM)
	local by = top + h * 0.09
	local bh = h * 0.36
	Draw.rect(x + pad, by, inner, bh, { 0, 0, 0, 0.55 })
	Draw.frame(x + pad - 2, by - 2, inner + 4, bh + 4, 2, C_TERM)
	local N = 30
	local cw = inner / N
	local mid = by + bh / 2
	local unit = bh * 0.085
	local matched = wave.f == wave.tf and wave.a == wave.ta
	for i = 0, N - 1 do
		local t = i / N
		local ty = mid + math.sin(t * wave.tf * math.pi + wave.phase) * wave.ta * unit
		local py = mid + math.sin(t * wave.f * math.pi + wave.phase) * wave.a * unit
		Draw.rect(x + pad + i * cw, ty - 2, cw * 0.7, 4, F.C_HI)
		Draw.rect(x + pad + i * cw + cw * 0.15, py - 3, cw * 0.4, 6, if matched then C_GREEN else F.C_HI)
	end
	local ry = by + bh + h * 0.035
	text(string.format("freq %d   height %d", wave.f, wave.a), x + pad, ry, size * 1.2, if matched then C_GREEN else F.C_HI, nil, nil, inner)
	ry += size * 2.2
	text("lock", x + pad, ry, size, C_DIM)
	Draw.rect(x + pad + size * 3, ry + size * 0.3, inner - size * 3, size * 0.6, { 255, 255, 255, 0.12 })
	Draw.rect(x + pad + size * 3, ry + size * 0.3, (inner - size * 3) * math.min(1, wave.lock / (0.9 * F.link_mult())), size * 0.6, C_GREEN)
	ry += size * 2
	local pw = inner / WAVE_NEED
	for i = 1, WAVE_NEED do
		Draw.rect(x + pad + (i - 1) * pw, ry, pw - 6, h * 0.014, if i <= wave.done then F.C_HI else { 255, 255, 255, 0.14 })
	end
	text(string.format("locks %d / %d", wave.done, WAVE_NEED), x + pad, ry + h * 0.035, size * 1.2, F.C_HI, "heavy")
	text(string.format("%d S", math.floor(math.max(0, wave.left))), x + w - pad, ry + h * 0.035, size * 1.2, if wave.left < 10 then C_RED else C_TERM, "heavy",
		"right")
	text("$ " .. ticker, x + w / 2, y + h * 0.965, h * 0.022, C_TERM, nil, "center", inner)
end

function F.draw_route(x: number, y: number, w: number, h: number)
	local top = F.draw_frame_top(x, y, w, h, "ROUTE", "bridge the nodes")
	local pad = w * 0.06
	local inner = w - pad * 2
	local size = h * 0.03
	text("> d-pad move    R1 turn", x + pad, top + h * 0.02, size, C_DIM, nil, nil, inner)
	local gy = top + h * 0.075
	local cell = math.min(inner * 0.9 / RW, (y + h * 0.88 - gy) / RH)
	local gx = x + (w - cell * RW) / 2
	local t = cell * 0.16
	-- where the flow comes in and where it has to leave
	Draw.rect(gx - cell * 0.22, gy + cell / 2 - t / 2, cell * 0.22, t, C_GREEN)
	Draw.rect(gx + cell * RW, gy + cell * (RH - 0.5) - t / 2, cell * 0.22, t, if route.solved then C_GREEN else C_TERM)
	for cy = 1, RH do
		for cx = 1, RW do
			local i = F.ridx(cx, cy)
			local m = route.m[i] or 0
			local px, py = gx + (cx - 1) * cell, gy + (cy - 1) * cell
			Draw.rect(px + 1, py + 1, cell - 2, cell - 2, { 0, 0, 0, 0.5 })
			local col = if route.solved then C_GREEN elseif route.lit[i] then F.C_HI else C_DIM
			Draw.rect(px + cell / 2 - t / 2, py + cell / 2 - t / 2, t, t, col)
			if bit32.band(m, 1) ~= 0 then
				Draw.rect(px + cell / 2 - t / 2, py, t, cell / 2, col)
			end
			if bit32.band(m, 2) ~= 0 then
				Draw.rect(px + cell / 2, py + cell / 2 - t / 2, cell / 2, t, col)
			end
			if bit32.band(m, 4) ~= 0 then
				Draw.rect(px + cell / 2 - t / 2, py + cell / 2, t, cell / 2, col)
			end
			if bit32.band(m, 8) ~= 0 then
				Draw.rect(px, py + cell / 2 - t / 2, cell / 2, t, col)
			end
		end
	end
	Draw.frame(gx + (route.cx - 1) * cell + 1, gy + (route.cy - 1) * cell + 1, cell - 2, cell - 2, 3, C_TERM)
	text(if route.solved then "LINK UP" else "no link", x + pad, y + h * 0.925, size * 1.1, if route.solved then C_GREEN else C_DIM, "heavy")
	text(string.format("%d S", math.floor(math.max(0, route.left))), x + w - pad, y + h * 0.925, size * 1.1, if route.left < 12 then C_RED else C_TERM, "heavy",
		"right")
end

function F.draw_crack(x: number, y: number, w: number, h: number)
	local top = F.draw_frame_top(x, y, w, h, "CRACK", "break the key")
	local pad = w * 0.06
	local inner = w - pad * 2
	local size = h * 0.03
	-- the code being set
	local by = top + h * 0.085
	local bw = inner / 4
	local bh = h * 0.11
	for i = 1, 4 do
		local on = i == crack.slot
		local px = x + pad + (i - 1) * bw
		Draw.rect(px + 4, by, bw - 8, bh, if on then C_TERM else { 0, 0, 0, 0.55 })
		if not on then
			Draw.frame(px + 4, by, bw - 8, bh, 2, C_DIM)
		end
		text(SYMS[crack.guess[i]] or "?", px + bw / 2, by + bh * 0.18, bh * 0.62, if on then C_INK else F.C_HI, "condensed", "center")
	end
	-- what the tries so far answered
	local ry = by + bh + h * 0.03
	local first = math.max(1, #crack.hist - 5)
	for i = first, #crack.hist do
		local row = crack.hist[i]
		text(tostring(row[1]), x + pad, ry, size * 1.05, C_TERM, nil, nil, inner * 0.45)
		text(string.format("%d ok  %d near", row[2], row[3]), x + w - pad, ry, size * 1.05, if row[2] >= 3 then C_GREEN else C_TERM, nil, "right")
		ry += size * 1.6
	end
	text("> L/R slot  U/D key  R1 try", x + pad, y + h * 0.87, size * 0.9, C_DIM, nil, nil, inner)
	text(string.format("tries %d / %d", #crack.hist, CRACK_TRIES), x + pad, y + h * 0.925, size * 1.1, F.C_HI, "heavy")
	text(string.format("%d S", math.floor(math.max(0, crack.left))), x + w - pad, y + h * 0.925, size * 1.1, if crack.left < 15 then C_RED else C_TERM, "heavy",
		"right")
end

-- AI CRACK: the bot, cross, with arms and legs, shouting commands that fly
-- out of its mouth across the display; under it what this way asks for.
function F.draw_ai(x: number, y: number, w: number, h: number)
	local top = F.draw_frame_top(x, y, w, h, "AI CRACK", ai.subs[ai.ver])
	local pad = w * 0.06
	local inner = w - pad * 2
	local size = h * 0.028
	local step = size * 1.55
	local u = h * 0.017
	local bx, by = x + pad + u * 2.8, top + h * 0.035 + u * 3.2
	local col, P = F.mood("angry")
	P.mouth = 0.3 + 0.7 * math.abs(math.sin(ai.t * 9))
	if ai.mad > 0 then
		P.ox, P.oy = (math.random() - 0.5) * 1.2, (math.random() - 0.5) * 0.8
		P.mouth = 1
	elseif ai.flash > 0 then
		P.col = C_GREEN
		P.eyes = "happy"
	end
	if ai.prog >= 0.999 then
		col, P = F.mood("win")
		P.limbs = true
	end
	F.draw_mascot(bx, by, u, P, col)
	local mx, my = bx + u * 4.8, by + u * 3.1
	for _, c in ipairs(ai.cmds) do
		text(c.s, mx + c.p * (x + w - mx), my + c.vy * c.p * h * 0.07 - size * 0.4, size * (0.75 + 0.45 * c.p), C_TERM)
	end
	local py = top + h * 0.285
	Draw.rect(x + pad, py - h * 0.012, inner, 2, { 255, 255, 255, 0.14 })
	if ai.ver == 1 then
		for _, l in ipairs(ai.log) do
			text("$ " .. l, x + pad, py, size, C_TERM, nil, nil, inner * 0.8)
			text("OK", x + w - pad, py, size, C_DIM, nil, "right")
			py += step
		end
		text("> R1 hurry", x + pad, y + h * 0.925, size * 0.85, C_DIM, nil, nil, inner)
	elseif ai.ver == 2 then
		local ly = py + h * 0.08
		local lh = h * 0.06
		Draw.rect(x + pad, ly, inner, lh, { 0, 0, 0, 0.5 })
		Draw.frame(x + pad, ly, inner, lh, 2, C_DIM)
		local inside = math.abs(ai.pos - 0.5) < 0.18
		Draw.rect(x + pad + inner * 0.32, ly, inner * 0.36, lh, { C_TERM[1], C_TERM[2], C_TERM[3], if inside then 0.45 else 0.18 })
		Draw.rect(x + pad + inner * 0.94 * ai.pos, ly + lh * 0.15, inner * 0.06, lh * 0.7, if inside then F.C_HI else C_TERM)
		text(if ai.mad > 0 then "missed" elseif ai.flash > 0 then "packet in" else "", x + pad, ly + lh + h * 0.03, size, C_TERM, nil, nil,
			inner)
		text("> R1 send", x + pad, y + h * 0.925, size * 0.85, C_DIM, nil, nil, inner)
	elseif ai.ver == 3 then
		py += step * 0.5
		local rx = x + w * 0.56
		for i = 1, 4 do
			local l, r = ai.la[i], ai.ra[i]
			if i == ai.lc and not ai.gone[l] then
				Draw.rect(x + pad * 0.6, py - size * 0.3, w * 0.36, size * 1.7, C_TERM)
			end
			if i == ai.rc and not ai.gone[r] then
				Draw.rect(rx - pad * 0.4, py - size * 0.3, w * 0.36, size * 1.7, C_TERM)
			end
			text(if ai.gone[l] then "  ok" else l, x + pad, py, size * 1.15, if ai.gone[l] then C_DIM elseif i == ai.lc then C_INK else C_TERM)
			text(if ai.gone[r] then "  ok" else r, rx, py, size * 1.15, if ai.gone[r] then C_DIM elseif i == ai.rc then C_INK else C_TERM)
			py += size * 2.1
		end
		F.hint(x + pad, y + h * 0.925, size * 0.85, { "btn_ls", "left", "btn_rs", "right", "R1 link" }, C_DIM)
	else
		text("goal: " .. ai.goal, x + pad, py, size, C_TERM, nil, nil, inner)
		py += step * 1.6
		for i = 1, 3 do
			local on = i == ai.sel
			if on then
				Draw.rect(x + pad * 0.6, py - size * 0.3, w - pad * 1.2, size * 1.7, C_TERM)
			end
			text((if on then "> " else "  ") .. ai.opts[i], x + pad, py, size * 1.1, if on then C_INK else C_TERM, nil, nil, inner)
			py += size * 2.1
		end
		F.hint(x + pad, y + h * 0.925, size * 0.85, { "btn_dpad_up", "btn_dpad_down", "choose", "R1 run" }, C_DIM)
	end
	-- how far it has got, and the time
	local bar = y + h * 0.86
	local done = math.clamp(ai.prog, 0, 1)
	text(string.format("root %d%%", math.floor(done * 100)), x + pad, bar - size * 1.6, size * 1.1, C_TERM, "heavy")
	text(if ai.ver == 1 then "auto" else string.format("%d S", math.floor(math.max(0, ai.left))), x + w - pad, bar - size * 1.6, size * 1.1, C_TERM, "heavy", "right")
	Draw.rect(x + pad, bar, inner, h * 0.012, { 255, 255, 255, 0.12 })
	Draw.rect(x + pad, bar, inner * done, h * 0.012, C_TERM)
end

function F.draw_cams(x: number, y: number, w: number, h: number)
	local g = F.cg
	local top = F.draw_frame_top(x, y, w, h, "CAMTAG", "find the bag")
	local pad = w * 0.06
	local inner = w - pad * 2
	local size = h * 0.03
	text(string.format("> tagged %d/%d   wrong %d/2", g.tags, F.CG_NEED, g.miss), x + pad, top + h * 0.02, size, C_TERM, nil, nil, inner)
	local gy = top + h * 0.085
	local cw, ch = inner / 3, h * 0.15
	local dim = { C_TERM[1], C_TERM[2], C_TERM[3], 0.4 }
	for i = 1, 12 do
		local cx, cy = x + pad + ((i - 1) % 3) * cw, gy + ((i - 1) // 3) * ch
		local on = i == g.sel
		Draw.frame(cx + 3, cy + 3, cw - 6, ch - 6, if on then 3 else 1, if on then F.C_HI else dim)
		text(string.format("cam%02d", i), cx + cw * 0.1, cy + ch * 0.1, size * 0.62, if on then F.C_HI else C_DIM)
		if i == g.at or g.crowd[i] then
			-- somebody in this feed: a head and a body; the suspect also carries a bag
			local px, py, u = cx + cw * 0.5, cy + ch * 0.4, ch * 0.09
			Draw.rect(px - u * 0.6, py, u * 1.2, u * 1.2, C_TERM)
			Draw.rect(px - u, py + u * 1.5, u * 2, u * 2.8, C_TERM)
			if i == g.at then
				Draw.rect(px + u * 1.2, py + u * 2.6, u * 1.1, u * 1.3, C_TERM)
			end
		end
	end
	local by = gy + ch * 4 + h * 0.02
	text(string.format("%d S", math.floor(math.max(0, g.left))), x + w - pad, by, size * 1.2, if g.left < 8 then C_RED else C_TERM, "heavy", "right")
	F.hint(x + pad, y + h * 0.93, size * 0.85, { "btn_dpad_left", "btn_dpad_right", "btn_dpad_up", "btn_dpad_down", "feed", "R1 tag", "btn_b", "stop" }, C_DIM)
end

local GAME_DRAW: { [string]: (number, number, number, number) -> () } = { wave = F.draw_wave, route = F.draw_route, crack = F.draw_crack, ai = F.draw_ai, cams = F.draw_cams }
local home_term_ok = true

function F.draw_result(x: number, y: number, w: number, h: number)
	F.draw_console(x, y, w, h, con, con_t, con_every)
end

-- The reformat, as its own shell: the work scrolls by, the bot walks the
-- progress line and cools as it goes (red, then orange, blue, green), and
-- does its things on the way.
function F.draw_format(x: number, y: number, w: number, h: number)
	local pad = w * 0.05
	local size = h * 0.032
	local step = size * 1.5
	local inner = w - pad * 2
	local done = math.clamp(1 - lock_left / lock_total, 0, 1)
	local ly = y + h * 0.04
	local first, letters = #fmt_buf, 0
	while first > 1 and letters + #fmt_buf[first - 1].s < 170 do
		first -= 1
		letters += #fmt_buf[first].s
	end
	for i = math.max(1, first), #fmt_buf do
		text(fmt_buf[i].s, x + pad, ly, size, C_TERM, nil, nil, inner)
		ly += step
	end
	if blink < 0.5 then
		Draw.rect(x + pad, ly + size * 0.15, size * 0.55, size * 0.9, C_TERM)
	end
	-- what is left, and how far the work has come
	local by = y + h * 0.60
	text(string.format("cpu %d%%  ram %d%%", math.floor(cpu + (F.cap() - cpu) * done), math.floor(ram + (F.cap() - ram) * done)), x + pad, by, size, C_TERM, nil,
		nil, inner)
	by += step
	text(string.format("%d%%", math.floor(done * 100)), x + pad, by, size * 2.2, C_TERM, "condensed")
	text(string.format("%d:%02d", math.floor(lock_left / 60), math.floor(lock_left % 60)), x + w - pad, by, size * 2.2, C_TERM, "condensed", "right")
	local bar = y + h * 0.88
	Draw.rect(x + pad, bar, inner, h * 0.012, { 255, 255, 255, 0.12 })
	Draw.rect(x + pad, bar, inner * done, h * 0.012, C_TERM)
	local col, P
	if done < 0.3 then
		col, P = F.mood("hot")
	elseif done < 0.6 then
		col, P = F.mood("work")
		col = F.mix(C_RED, C_BODY, (done - 0.3) / 0.3)
	elseif done < 0.9 then
		col, P = F.mood("cool")
		P.walk = true
		P.eyes = "auto"
		P.props = {}
		col = F.mix(C_BODY, C_CYAN, (done - 0.6) / 0.3)
	else
		col, P = F.mood("win")
	end
	BOT.band = 0
	local acting = F.bot_pose(false, 5)
	if BOT.act ~= 0 then
		P = acting
	end
	local u = h * 0.009
	local mx = x + pad + u + (inner - u * 9) * done
	local skin = F.opt("skin")
	if skin == 3 then
		-- the tree's garden comes up along the bar as the work goes: seed, sprout, sapling, tree
		for i = 1, 5 do
			local g = math.clamp(done * 5 - (i - 1), 0, 1) * 3
			local px = x + pad + inner * (i - 0.5) / 5
			if g > 0 and math.abs(px - (mx + u * 4)) > u * 7 then
				F.draw_plant(px, bar, u * 0.55, g, math.sin(anim_t * 2 + i) * u * 0.2)
			end
		end
	end
	F.draw_mascot(mx, bar - u * 6, u, P, col)
	F.ov("fmt", x, y, w, h, done, (mx - x) / h, (bar - y) / h)
	local f = F.fmt
	if f.flash > 0 then
		-- the hurry just now: the wizard's sparks or the tree's leaves fly out from the bot, and what came off the clock
		local k = f.flash / 1.6
		local spark = if skin == 3 then { C_LEAF[1], C_LEAF[2], C_LEAF[3], k } else { F.C_BOLT[1], F.C_BOLT[2], F.C_BOLT[3], k }
		local r = u * (4 + 7 * (1 - k))
		for i = 1, 6 do
			local a = i * 1.047 + anim_t * (if skin == 3 then 1.2 else 4)
			Draw.rect(mx + u * 4.5 + math.cos(a) * r, bar - u * 3 + math.sin(a) * r * 0.7 + (if skin == 3 then (1 - k) * u * 3 else 0), u * 0.8, u * 0.8, spark)
		end
		text(string.format("-%ds", f.cut), x + w - pad, by + size * 2.5, size * 1.3, if skin == 3 then C_LEAF else F.C_BOLT, nil, "right")
	end
	if F.oc() then
		F.draw_bolt(x + w - pad - size * 1.2, by - step - size * 0.5, size * 0.9)
	end
	F.hint(x + pad, y + h * 0.93, size * 0.85, { "btn_b", "exit" }, C_DIM)
end

function F.draw_locked(x: number, y: number, w: number, h: number)
	local pad = w * 0.05
	local size = h * 0.032
	local step = size * 1.5
	local inner = w - pad * 2
	local ly = y + h * 0.04
	if lock_kind == "FMT" then
		F.draw_format(x, y, w, h)
		return
	end
	text("$ ./larpbot --run", x + pad, ly, size, C_TERM, nil, nil, inner)
	ly += step * 1.3
	text(if lock_kind == "ALL" then "!! CPU + RAM DRAINED" else "!! " .. lock_kind .. " OVERHEATED", x + pad, ly, size * 1.8, C_TERM, "condensed", nil, inner)
	ly += size * 2.7
	if lock_kind == "ALL" then
		text("> brute force used it all", x + pad, ly, size, C_TERM, nil, nil, inner)
		ly += step
		text("> hack tool will not run", x + pad, ly, size, C_TERM, nil, nil, inner)
		ly += step * 2
	elseif lock_kind == "RAM" then
		text("> out of memory", x + pad, ly, size, C_TERM, nil, nil, inner)
		ly += step
		text("> app cannot stay open", x + pad, ly, size, C_TERM, nil, nil, inner)
		ly += step
		if crash_in < 1.4 then
			text("Segmentation fault", x + pad, ly, size, C_TERM, nil, nil, inner)
		end
		ly += step
	else
		text("> thermal shutdown", x + pad, ly, size, C_TERM, nil, nil, inner)
		ly += step
		text("> hack tool will not run", x + pad, ly, size, C_TERM, nil, nil, inner)
		ly += step * 2
	end
	ly += step * 0.5
	text("> cooling", x + pad, ly, size, C_DIM, nil, nil, inner)
	ly += step
	text(string.format("%d:%02d", math.floor(lock_left / 60), math.floor(lock_left % 60)), x + pad, ly, size * 3, C_TERM, "condensed")
	-- the bot beside the clock: red and steaming, or falling apart on no memory
	local col, P = F.mood(if lock_kind == "RAM" then "glitch" elseif lock_kind == "ALL" then "low" else "hot")
	local u = h * 0.011
	F.draw_mascot(x + w - pad - u * 9, ly + u * 2, u, P, col)
	ly += size * 4
	-- heat bar, draining as it cools
	Draw.rect(x + pad, ly, inner, h * 0.012, { 255, 255, 255, 0.12 })
	Draw.rect(x + pad, ly, inner * lock_left / lock_total, h * 0.012, C_TERM)
	F.hint(x + pad, y + h * 0.93, size * 0.85, { "btn_b", "exit" }, C_DIM)
end

-- ------------------------------------------------- the servers flood --
-- Once a game day, a few seconds after the menu comes up: "SERVERS FLOODED.
-- you're never home". The menu goes under, the display is an ocean, the bot
-- swims with something large under it, and after ten seconds jesus_bot comes
-- down the light and puts everything right. Twenty seconds; four sets of sea
-- life and four endings, drawn at random. B closes the app as always. With
-- "server flood fix" on in ./config there is no scene: somebody has dealt with
-- it already and says so in the admin log (ten people by five ways: fifty).
F.flood = { t = 0.0, asked = false, ft = 0.0, mon = 1, fin = 1, session = false }
F.FLOOD_WHO = { "ricardo, the neighbors kid", "ur grandma w/ a mop", "the mailman, somehow", "a raccoon w/ admin rights", "ur ex. dont ask",
	"the pizza guy. tip him", "ricardo again. good kid", "a very wet intern", "the landlords nephew", "some guy named dale" }
F.FLOOD_DID = { "deleted the cache like u asked", "bailed it out w/ a bucket", "unplugged it + plugged it in", "put the racks in rice", "ran rm -rf /tmp/ocean" }
F.FLOOD_END = { "servers restored. amen", "drained. mind the squid", "sea parted. path clear", "water is wifi now. 5 bars" }

function F.flood_check(dt: number)
	local f = F.flood
	if f.asked then
		return
	end
	f.t += dt
	if f.t < 5 or F.cop.chat ~= nil then
		return
	end
	f.asked = true
	local d = F.game_day()
	if (d < 0 and f.session) or (d >= 0 and d == F.stored("flood_day")) then
		return
	end
	f.session = true
	if d >= 0 then
		pcall(vise.storage.set, "flood_day", d)
	end
	if F.opt("flood") == 2 then
		local c = F.cop
		c.chat = { "!! servers flooded", F.FLOOD_WHO[math.random(1, #F.FLOOD_WHO)], F.FLOOD_DID[math.random(1, #F.FLOOD_DID)], "so everythings fine" }
		c.kind = "user"
		c.chat_i, c.chat_in = 0, 0.4
		if F.opt("log") ~= 2 or F.eco() then
			home_note = "servers flooded. all fine" -- no log on the menu to say it in
		end
		vise.log(string.format("%sserver flood (game day %d): fixed already, said in the log: %s / %s", TAG, d, c.chat[2], c.chat[3]))
		return
	end
	f.ft, f.mon, f.fin = 0.0, math.random(1, 4), math.random(1, 4)
	screen = "flood"
	vise.log(string.format("%sserver flood (game day %d): scene with sea life %d and ending %d", TAG, d, f.mon, f.fin))
end

function F.ops(o: any, x: number, y: number, w: number, h: number, a: number)
	local pal = { C_TERM, C_DIM, F.C_HI, C_RED, C_INK, C_CYAN, C_ORANGE, C_BG }
	local i = 1
	while type(o) == "table" and i + 6 <= #o do
		local n = o[i + 5]
		local c = if n > 8 then { n // 65536, n // 256 % 256, n % 256, 1 } else pal[n] or C_TERM
		if o[i] == "r" then
			Draw.rect(x + o[i + 1] * w, y + o[i + 2] * h, o[i + 3] * w, o[i + 4] * h, { c[1], c[2], c[3], o[i + 6] * a })
		else
			Draw.text(tostring(o[i + 1]), x + o[i + 2] * w, y + o[i + 3] * h, { size = o[i + 4] * h, color = c, align = if o[i + 6] == 1 then "right" else nil })
		end
		i += 7
	end
end

F.FLOOD_PAT = string.rep("~^~~-~^~-~", 4)

-- (v111: the whole scene in the shell's greens, the sea's surface a line of
-- characters that runs, one shell line on top that types itself, and the sea
-- life built the way the bot is: a block of a body, eyes that follow the bot
-- and blink, a mouth, and limbs that move in waves.)
function F.draw_flood(x: number, y: number, w: number, h: number)
	local f = F.flood
	local t, fin = f.ft, f.fin
	local R = Draw.rect
	local bottom, u, cx = y + h, h * 0.011, x + w * 0.5
	local te = t - 15.5 -- the ending's own clock
	local k = math.clamp((te - 1.8) / 1.6, 0, 1)
	k = k * k * (3 - 2 * k) -- eased: how far the ending's change has come
	-- (v112: it starts on the real menu. The water climbs it for five seconds; a strip
	-- ahead of the water is lost, its lines drop in and fade, and the bot comes in from the top.)
	local v, band = h * 0.136, h * 0.075
	local surf = math.max(bottom - h * 0.68, bottom - v * t)
	local cut = math.max(y - band, bottom - band - v * t)
	local ma = if fin == 1 then 1 else 1 - k -- the sea life fades as things are put right
	local gap = if fin == 3 then w * 0.34 * k else 0
	if fin == 2 then
		surf += (bottom - u * 3 - surf) * k
	elseif fin == 1 and te > 2.3 then
		surf, ma = bottom - u * 3, 0 -- behind the flash the sea has gone
	end
	local deep = bottom - surf
	local INK = { 2, 10, 6, 1 }
	-- the shell's green at brightness v (over 1: the pale green of a highlight)
	local function g(v: number, a: number?): any
		if v > 1 then
			return { 200, 255, 215, a or 1 }
		end
		return { 80 * v, 255 * v, 150 * v, a or 1 }
	end
	local function gm(v: number, a: number?): any
		return g(v, ma * (a or 1))
	end
	local botx = cx + math.sin(t * 0.7) * w * 0.28 * (if te > 0 then math.max(0, 1 - te / 1.5) else 1) - u * 3.5
	R(x, cut, w, bottom - cut, INK) -- over the menu drawn underneath, from the strip down
	local wk = if fin == 4 then 0.5 * k else 0 -- water to wifi: the sea brightens
	for i = 1, 4 do
		local c = g(0.3 - i * 0.055 + wk, 1)
		if gap > 0 then
			R(x, surf + (i - 1) * deep / 4, w / 2 - gap, deep / 4 + 1, c)
			R(cx + gap, surf + (i - 1) * deep / 4, w / 2 - gap, deep / 4 + 1, c)
		else
			R(x, surf + (i - 1) * deep / 4, w, deep / 4 + 1, c)
		end
	end
	local size = h * 0.028
	if t < 7 then
		-- the menu's own lines, where the menu has them: each lets go as the strip reaches it
		local hh = f.hh or h
		local hs, hx0 = hh * 0.03, (f.hx or x) + (f.hw or w) * 0.05
		local sysy = F.edge[1] + hh * 0.035 + hs * 10.45
		local L: { any } = { { "larp bot 6.0", sysy - hs * 10.45, 1.3, hx0 + hh * 0.0935 }, { "net  " .. net.name, sysy - hs * 4.5 },
			{ string.format("gps  %d, %d", math.floor(net.x), math.floor(net.y)), sysy - hs * 3 }, { string.format("sys  cpu %d ram %d", cpu, ram), sysy } }
		local r0, r1 = F.row_window(F.rows_n())
		for i = r0, r1 do
			table.insert(L, { "  " .. F.row_label(ROWS_TERM, i), sysy + hs * 2.55 + (i - r0) * hs * 1.575, 1.05 })
		end
		for _, l in ipairs(L) do
			local tf = t - (bottom - band - l[2] - hs * 0.6) / v
			if tf > 0 then
				local yy = l[2] + h * 1.5 * tf * tf
				local a = 1 - math.max(0, yy - surf) / (h * 0.07)
				if a > 0 then
					text(l[1], (l[4] or hx0) + math.sin(tf * 5 + l[2]) * u * 0.6, yy, hs * (l[3] or 1), g(1, a))
					if yy > surf - hs then
						R((l[4] or hx0), surf - u * 0.4, u * 8, u * 0.4, g(2, a * 0.7)) -- the ring where it went in
					end
				end
			end
		end
		for i = 0, 7 do
			R(x + w * i / 8, surf - h * 0.004 + math.sin(t * 3 + i * 1.3) * h * 0.005, w / 11, h * 0.006, g(1, 0.8))
		end
	elseif gap < u then
		-- the surface: a row of characters, running
		local cw = Draw.measure("~", size)
		local sh = t * 5
		local o = math.floor(sh) % 10
		text(string.sub(F.FLOOD_PAT, 1 + o, math.min(27, math.floor(w / cw) + 2) + o), x - (sh % 1) * cw, surf - size * 0.8 + math.sin(t * 1.7) * u * 0.4, size, g(1))
	end
	for i = 0, (if t < 7 then -1 else 6) do
		local p = (t * (0.1 + i * 0.012) + i * 0.19) % 1
		text(string.sub("o.01*o.", i + 1, i + 1), x + w * (0.08 + ((i * 37) % 84) / 100) + math.sin(t * 2 + i) * u, bottom - p * deep, size * 0.7, gm(0.55, 1 - p))
	end
	-- A body like the bot's. dir: which way it faces; id: its own blink.
	local function crit(bx: number, by: number, bw: number, bh: number, v: number, dir: number, teeth: boolean, id: number)
		R(bx, by, bw, bh, gm(v))
		R(bx, by + bh * 0.72, bw, bh * 0.28, gm(v * 0.6))
		local e = math.min(bw, bh) * 0.24
		local ex = if dir > 0 then bx + bw - e * 3.4 else bx + e * 0.6
		local look = math.clamp((botx - bx) / (w * 0.3), -1, 1) * e * 0.25
		local lid = if (t + id * 0.83) % 3.7 > 3.5 then 0.2 else 1
		for i = 0, 1 do
			R(ex + i * e * 1.7, by + bh * 0.2, e, e * lid, gm(2))
			R(ex + i * e * 1.7 + e * 0.28 + look, by + bh * 0.2 + e * 0.2 * lid, e * 0.45, e * 0.65 * lid, { 2, 10, 6, ma })
		end
		if teeth then
			local mx = if dir > 0 then bx + bw * 0.45 else bx + bw * 0.1
			local open = 0.5 + 0.5 * math.sin(t * 2.2 + id)
			R(mx, by + bh * 0.58, bw * 0.45, bh * (0.1 + 0.12 * open), { 2, 10, 6, ma })
			for i = 0, 2 do
				R(mx + bw * (0.04 + i * 0.15), by + bh * 0.58, bw * 0.06, bh * 0.08, gm(2))
			end
		end
	end
	local function shark(ph: number, depth: number, s: number)
		local p = (t * 0.14 + ph) % 2
		local dir = if p < 1 then 1 else -1
		local sx = if p < 1 then x - s * 9 + p * (w + s * 18) else x + w + s * 9 - (p - 1) * (w + s * 18)
		local sy = surf + deep * depth + math.sin(t * 1.3 + ph * 5) * u * 1.5
		local wag, c = math.sin(t * 7 + ph) * s * 0.5, gm(0.55)
		R(if dir > 0 then sx - s * 1.2 else sx + s * 6, sy + s * 0.7 + wag * 0.5, s * 1.2, s * 0.8, c)
		R(if dir > 0 then sx - s * 2 else sx + s * 7.2, sy - s * 0.3 + wag, s * 0.8, s * 2.6, c)
		R(sx + s * 2.4, sy - s * 1.1, s * 1.4, s * 1.1, c)
		R(sx + s * 2.8, sy - s * 1.7, s * 0.7, s * 0.6, c)
		crit(sx, sy, s * 6, s * 2.2, 0.55, dir, true, ph)
		R(sx + s * 2.6, sy + s * 2.2, s * 1.2, s * 0.7, gm(0.4))
	end
	if t > 7 and ma > 0.05 and deep > u * 12 then
		if f.mon == 1 then
			-- two sharks on patrol and a monster squid coming up from the dark
			shark(0.0, 0.3, u * 1.5)
			shark(1.1, 0.6, u * 2.0)
			local s, qx = u * 2.0, cx + math.sin(t * 0.5) * w * 0.2
			local qy = bottom - h * 0.12 - h * 0.2 * math.clamp((t - 7.5) / 7, 0, 1) + math.sin(t * 1.5) * u
			R(qx - s * 2, qy - s * 4.6, s * 4, s * 0.9, gm(0.6))
			crit(qx - s * 1.5, qy - s * 4, s * 3, s * 4, 0.7, 1, false, 7)
			for i = 0, 5 do
				for sg = 0, 2 do
					R(qx - s * 1.5 + i * s * 0.53 + math.sin(t * 2.6 + i * 0.9 + sg * 0.8) * s * 0.3 * (sg + 1), qy + sg * s * 1.2, s * 0.4, s * 1.3, gm(0.7 - sg * 0.13))
				end
			end
		elseif f.mon == 2 then
			-- the kraken: a head on the floor, four arms reaching up, and an angler with its lamp
			for a = 0, 3 do
				local kx = x + w * (0.12 + a * 0.25)
				local reach = math.clamp((t - 7.5 - a * 0.6) / 6, 0, 1) * (deep - u * 10)
				for sg = 0, 5 do
					R(kx + math.sin(t * 1.8 + a * 2 + sg * 0.7) * u * (1 + sg * 0.5), bottom - reach * sg / 5 - u * 2, u * (2.6 - sg * 0.3), reach / 5 + u, gm(0.5 - sg * 0.04))
				end
			end
			crit(cx - u * 8, bottom - u * 7 + math.sin(t) * u, u * 16, u * 9, 0.42, 1, true, 3)
			local ax, ay = x + w * (0.45 + 0.3 * math.sin(t * 0.5)), surf + deep * 0.36 + math.sin(t * 1.1) * u
			local ad = if math.cos(t * 0.5) > 0 then 1 else -1
			R(if ad > 0 then ax - u * 2 else ax + u * 6, ay + u + math.sin(t * 6) * u * 0.4, u * 2, u * 2, gm(0.45))
			crit(ax, ay, u * 6, u * 4.4, 0.45, ad, true, 5)
			local lx = if ad > 0 then ax + u * 6.4 else ax - u * 1.5
			R(ax + u * 3, ay - u * 2, u * 0.3, u * 2, gm(0.45))
			R(math.min(lx, ax + u * 3), ay - u * 2, math.abs(lx - ax - u * 3) + u * 0.3, u * 0.3, gm(0.45))
			R(lx - u * 0.4, ay - u * 2.5, u * 1.2, u * 1.2, gm(2, 0.45 + 0.55 * math.abs(math.sin(t * 3))))
		elseif f.mon == 3 then
			-- a giant eel winding across, and four jellyfish pulsing
			local hx, ey = x + ((t * 0.12) % 1.6 - 0.25) * w, surf + deep * 0.64
			for i = 1, 10 do
				R(hx - i * u * 2.2, ey + math.sin(t * 3 - i * 0.6) * u * 3, u * 2.4, u * (2.2 - i * 0.12), gm(0.6 - i * 0.025))
			end
			crit(hx, ey + math.sin(t * 3) * u * 3 - u * 0.5, u * 4.6, u * 3, 0.6, 1, true, 2)
			for j = 0, 3 do
				local pulse = 1 + 0.16 * math.sin(t * 4 + j)
				local jx = x + w * (0.15 + j * 0.23) + math.sin(t * 0.6 + j) * u * 3
				local jy = surf + deep * (0.2 + 0.1 * (j % 2)) + math.sin(t * 1.4 + j * 1.7) * u * 2
				crit(jx - u * 1.9 * pulse, jy, u * 3.8 * pulse, u * 2.4, 0.8, 1, false, j + 10)
				for q = 0, 2 do
					R(jx - u * 1.3 + q * u * 1.1 + math.sin(t * 3 + q + j) * u * 0.3, jy + u * 2.4, u * 0.35, u * (2.2 + math.sin(t * 4 + q + j)), gm(0.6, 0.8))
				end
			end
		else
			-- a whale going by underneath, a school of small fish, and one shark
			local wx, wy = x + w * 1.15 - (((t - 7) * 0.085) % 1.8) * w, surf + deep * 0.58 + math.sin(t * 0.9) * u
			local fl = math.sin(t * 2) * u * 1.2
			R(wx + u * 24, wy + u * 2.5 + fl * 0.4, u * 4, u * 2.5, gm(0.32))
			R(wx + u * 28, wy + fl, u * 1.6, u * 7, gm(0.32))
			crit(wx, wy, u * 24, u * 8, 0.32, -1, false, 9)
			R(wx + u * 7, wy + u * 8, u * 4, u * 1.4, gm(0.25))
			for i = 0, 7 do
				local fx, fy = x + ((t * 0.3 + i * 0.11) % 1.2 - 0.1) * w, surf + deep * (0.16 + 0.03 * (i % 4)) + math.sin(t * 5 + i) * u
				R(fx, fy, u * 1.3, u * 0.7, gm(0.9))
				R(fx - u * 0.6, fy - u * 0.2 + math.sin(t * 12 + i) * u * 0.2, u * 0.5, u * 1.1, gm(0.7))
			end
			shark(0.4, 0.34, u * 1.7)
		end
	end
	-- the bot: swimming for it, then safe
	if t > 6.2 then
		-- each bot takes to the water its own way: the classic one swims for it, the wizard
		-- keeps dry in a bubble and puts a spark down into the dark, the tree floats (wood does)
		local skin = F.opt("skin")
		local d = math.clamp((t - 6.2) / 0.7, 0, 1)
		local P = F.pose_new()
		P.col = C_TERM
		P.arms = if te > 2 or skin ~= 1 then 0 elseif math.floor(t * 4) % 2 == 0 then 1 else -1
		P.eyes = if te > 1 or skin == 2 then "happy" elseif t % 5 > 3.6 then "wide" else "auto"
		P.walk = skin == 1
		local by = surf - u * (if skin == 2 then 6.8 elseif skin == 3 then 4.6 else 3.6) + math.sin(t * 2.2) * u * (if skin == 3 then 0.25 else 0.5)
		if fin == 3 then
			by += (bottom - u * 6.4 - by) * k
		end
		by = y - u * 9 + (by - y + u * 9) * d * d -- in from the top
		F.draw_mascot(botx, by, u, P, C_TERM)
		F.ov("flood", x, y, w, h, t, (botx - x) / h, (by - y) / h)
		if skin == 2 then
			local c = g(2, 0.5)
			R(botx - u * 2.5, by - u * 6, u * 12.5, u * 0.4, c)
			R(botx - u * 2.5, by + u * 6.4, u * 12.5, u * 0.4, c)
			R(botx - u * 2.9, by - u * 5.6, u * 0.4, u * 12, c)
			R(botx + u * 10, by - u * 5.6, u * 0.4, u * 12, c)
			if t % 3 < 0.25 and te < 0 and d >= 1 then
				R(botx + u * 8.6, by + u * 6.8, u * 0.4, deep * 0.5, g(2, 0.8))
			end
		elseif skin == 3 then
			for i = 0, 2 do
				R(botx + u * 3.5 + ((t * 0.6 + i * 0.4) % 1.2 - 0.6) * w * 0.5, surf - u * 0.9 + math.sin(t * 3 + i) * u * 0.3, u * 1.1, u * 0.5, g(0.9, 0.8))
			end
		end
		if (fin ~= 3 or k < 0.15) and d >= 1 and skin ~= 2 then
			R(botx - u * 1.5, surf, u * 10, u * 2.6, g(0.25 + wk, 0.8))
			local sp = 0.5 + 0.5 * math.sin(t * 9)
			R(botx - u * 2.2 - sp * u, surf - u * (0.5 + sp * 0.5), u * 0.8, u * 0.6, g(2, 0.7))
			R(botx + u * 8.4 + (1 - sp) * u, surf - u * (1 - sp * 0.5), u * 0.8, u * 0.6, g(2, 0.7))
		end
	end
	local top = "$ wall \"your servers are flooding\""
	local typed = t * 22
	if te >= 0 then
		-- jesus_bot, down a shaft of light, standing on the water
		local jx = cx + u * 6
		local jt = surf - u * 6.6
		if fin == 3 then
			jt += (bottom - u * 7.6 - jt) * k
		end
		local d = math.clamp(te / 1.2, 0, 1)
		local jy = y - u * 10 + (jt - (y - u * 10)) * d * d * (3 - 2 * d) + math.sin(t * 2) * u * 0.3
		R(jx - u * 1.5, y, u * 10, jy - y + u * 5, g(2, 0.12))
		R(jx + u * 0.5, y, u * 6, jy - y + u * 5, g(2, 0.12))
		R(jx + u * 1.2, jy - u * 2.3, u * 4.6, u * 0.5, g(1))
		R(jx + u * 0.6, jy - u * 2.6, u * 5.8, u * 1.1, g(1, 0.25))
		R(jx, jy, u * 7, u * 4.4, g(2))
		R(jx, jy + u * 2.9, u * 7, u * 0.5, g(0.7))
		if te > 1.2 and te < 3.6 then
			R(jx - u, jy - u * 1.4, u, u * 2.6, g(2))
			R(jx + u * 7, jy - u * 1.4, u, u * 2.6, g(2))
		else
			R(jx - u * 2.4, jy + u * 1.3, u * 2.4, u * 1.0, g(2))
			R(jx + u * 7, jy + u * 1.3, u * 2.4, u * 1.0, g(2))
		end
		R(jx + u * 1.5, jy + u * 1.5, u, u * 0.45, INK)
		R(jx + u * 4.5, jy + u * 1.5, u, u * 0.45, INK)
		R(jx + u * 2.6, jy + u * 2.2, u * 1.8, u * 0.35, INK)
		R(jx + u * 1.2, jy + u * 4.4, u * 1.1, u * 1.2, g(2))
		R(jx + u * 4.7, jy + u * 4.4, u * 1.1, u * 1.2, g(2))
		if fin == 2 and k > 0 then
			-- the plug, pulled
			R(cx - u * 1.5, bottom - u * 2.4 - k * u * 9, u * 3, u * 1.2, g(0.8))
			R(cx - u * 0.2, bottom - u * 6.4 - k * u * 9, u * 0.4, u * 4, g(0.8))
		elseif fin == 4 and k > 0 then
			for i = 0, 3 do
				local bh = u * (1.5 + i * 1.8) * k
				R(x + w * 0.1 + i * u * 2.4, surf - bh, u * 1.7, bh, g(1))
			end
		elseif fin == 1 and te > 1.8 and te < 3.1 then
			R(x, y, w, h, g(2, if te < 2.3 then (te - 1.8) / 0.5 else (3.1 - te) / 0.8))
		end
		top = if k >= 1 then "> " .. F.FLOOD_END[fin] else "$ sudo jesus_bot --fix-all"
		typed = if k >= 1 then 99 else te * 22
	end
	-- one shell line on top, typing itself
	local n = math.min(#top, math.floor(typed))
	text(string.sub(top, 1, n) .. (if n < #top or math.floor(t * 2) % 2 == 0 then "_" else ""), x + w * 0.05, math.max(y + h * 0.035, cut + u), size * 0.95, g(1), nil, nil, w * 0.9)
	if t > 19.5 then
		R(x, y, w, h, g(2, math.clamp((t - 19.5) / 0.4, 0, 1))) -- and back to the menu in a flash
	end
end

F.C_HI = { 200, 255, 215, 1 } -- the bright green of the games (where they used white)


F.WIN_TITLES = { result = "tty0: shell", locked = "tty0: locked" }

function F.draw_app(dt: number)
	local on_phone = not off_phone and F.surface_step(dt)
	Draw.begin_frame(dt)
	local x, y, w, h
	if on_phone then
		-- the whole surface is the display: lay out for its shape
		Draw.set_screen(SURF_W, SURF_H)
		F.set_tone(true)
		call("HUD::SET_TEXT_RENDER_ID", "i32->", SURF.id)
		local W, H = Draw.width(), Draw.height()
		Draw.rect(0, 0, W, H, C_BG)
		x, y, w, h = W * 0.04, H * 0.065, W * 0.92, H * 0.87
		F.edge = { H * 0.012, H * 0.988 }
	else
		local vw, vh = vise.ui.viewport_size()
		Draw.set_screen(vw, vh)
		F.set_tone(false)
		x, y, w, h = F.phone_rect()
		F.edge = { y, y + h }
		F.draw_glass(C_BG)
	end
	Draw.clip({ x, y, w, h })
	blink = (blink + dt) % 1
	anim_t += dt
	BOT.dt = dt
	ticker_in -= dt
	if ticker_in <= 0 then
		ticker_in = 0.35
		ticker = F.shell_line()
		F.net_refresh()
		if screen == "locked" and lock_kind == "FMT" then
			local pick = math.random(1, 6)
			local line = if pick == 1 then F.L(string.format("mkfs /dev/ram0 blk %s", F.hx(4)), "term")
				elseif pick == 2 then F.L(string.format("cool chip %d: %d C", math.random(0, 7), math.random(41, 88)), "term")
				elseif pick == 3 then F.L("ai: rewrite sector " .. F.hx(3), "term")
				else F.L("$ " .. ticker, "term")
			table.insert(fmt_buf, line)
			while #fmt_buf > 9 do
				table.remove(fmt_buf, 1)
			end
		end
	end
	local win = F.WIN_TITLES[screen] or (if GAME_DRAW[screen] ~= nil then "tty2: hack" else nil)
	if win ~= nil then
		-- a title bar on the display's top edge, and the screen laid out in all the room under it
		Draw.clip(nil)
		local ny = F.edge[1] + F.win_bar(x, F.edge[1], w, h * 0.0255, win) + h * 0.012
		y, h = ny, F.edge[2] - ny
		Draw.clip({ x, y, w, h })
	end
	if screen == "boot" then
		F.draw_boot(x, y, w, h)
	elseif screen == "locked" then
		F.draw_locked(x, y, w, h)
	elseif screen == "result" then
		F.draw_result(x, y, w, h)
	elseif screen == "ram" then
		Draw.clip(nil)
		local okr, errr = pcall(F.ops, F.ram.ops, x, F.edge[1], w, F.edge[2] - F.edge[1], 1)
		if not okr then
			F.say_once("draw-ram", "ram addon draw: " .. tostring(errr))
			screen = "home"
		end
	elseif screen == "flood" then
		if F.flood.ft < 7 then
			-- the menu itself, for the water to climb
			F.flood.hx, F.flood.hw, F.flood.hh = x, w, h
			pcall(F.draw_home_term, x, y, w, h)
		end
		Draw.clip(nil)
		local okf, errf = pcall(F.draw_flood, if on_phone then 0 else x, F.edge[1], if on_phone then Draw.width() else w, F.edge[2] - F.edge[1])
		if not okf then
			F.say_once("draw-flood", "drawing the flood faulted: " .. tostring(errf))
			screen = "home"
		end
	elseif screen == "defrag" then
		-- defrag has the whole display, edge to edge
		Draw.clip(nil)
		local dx, dw = x, w
		if on_phone then
			dx, dw = 0, Draw.width()
		end
		local okd, errd = pcall(F.draw_defrag, dx, F.edge[1], dw, F.edge[2] - F.edge[1])
		if not okd then
			F.say_once("draw-defrag", "drawing defrag faulted: " .. tostring(errd))
		end
	elseif GAME_DRAW[screen] ~= nil then
		local okg, errg = pcall(GAME_DRAW[screen], x, y, w, h)
		if not okg then
			F.say_once("draw-" .. screen, "drawing " .. screen .. " faulted: " .. tostring(errg))
		end
	elseif screen == "ask" or screen == "set" then
		local oka, erra = pcall(if screen == "ask" then F.draw_ask else F.draw_set, x, y, w, h)
		if not oka then
			F.say_once("draw-" .. screen, "drawing " .. screen .. " faulted: " .. tostring(erra))
			screen = "home"
		end
	elseif home_term_ok then
		local okh, errh = pcall(F.draw_home_term, x, y, w, h)
		if not okh then
			home_term_ok = false -- the plain menu from now on
			vise.log(TAG .. "the terminal menu faulted: " .. tostring(errh))
		end
	else
		F.draw_home_plain(x, y, w, h)
	end
	Draw.clip(nil)
	Draw.end_frame()
	if on_phone then
		call("HUD::SET_TEXT_RENDER_ID", "i32->", SURF.back)
	end
end

-- ------------------------------------------------------------------- tick --

-- The game's up / down / left / right / accept actions are switched off each
-- tick the app is up, after this script has read them, so the phone's home
-- screen under the app does not act on the same presses. Back is left alone.
local hold = { on = false, proven = false, trips = 2, quiet = 0.0, tripped_at = -1.0 } -- off: it cut the pad off from the app (twice, 2026-12-16)
local HOLD_BACK = { "up", "down", "left", "right", "accept" }

-- The phone's own button hints (REMINDERS / SELECT / EXIT, bottom right) stay
-- on screen while the app is up, and the game offers no call to hide them.
-- They are covered instead: a small console panel with the app's own buttons,
-- drawn by the overlay, which sits above the game's HUD. Measured on a
-- 2560 x 1440 screenshot: the hints take x 0.885..0.99, y 0.845..0.985.
local COVER_HINTS = false -- off 2026-12-16: nothing is to be drawn there, not even a panel (v107: ./config "screen key panel" turns it on, for builds without the text table)
local cover_on = false
-- a console face at a readable size (any monospaced TTF, put under scripts/ because the
-- overlay loads fonts only from there; not to be shipped with the mod); without it the overlay's small own face
local cover_font: number? = nil
if type(vise.ui) == "table" and type(vise.ui.load_font) == "function" then
	local _, vh0 = vise.ui.viewport_size()
	local px = math.floor(math.max(14, (if type(vh0) == "number" and vh0 > 0 then vh0 else 1080) * 0.0185))
	for _, path in ipairs({ "tracker_hack/console.ttf" }) do
		if cover_font == nil then
			local okf, id = pcall(vise.ui.load_font, path, px)
			if okf and type(id) == "number" then
				cover_font = id
				vise.log(string.format("%scover panel font: %s at %d px", TAG, path, px))
			end
		end
	end
end
if type(vise.ui) == "table" and type(vise.ui.on_hud) == "function" then
	local okh, errh = pcall(vise.ui.on_hud, function()
		if not cover_on then
			return
		end
		local vw, vh = vise.ui.viewport_size()
		local x, y, w, h = vw * 0.878, vh * 0.838, vw * 0.117, vh * 0.152
		vise.ui.draw_rect(x, y, w, h, 0.016, 0.024, 0.03, 0.96, 6)
		vise.ui.draw_rect(x, y, w, 3, 0.31, 1.0, 0.59, 1, 0)
		local lx, ly, step = x + w * 0.06, y + h * 0.1, h * 0.215
		vise.ui.draw_text(lx, ly, "root@ifruit:~# keys", 0.31, 1.0, 0.59, 1, cover_font)
		vise.ui.draw_text(lx, ly + step, "> RIGHT/R1 run", 0.31, 1.0, 0.59, 0.95, cover_font)
		vise.ui.draw_text(lx, ly + step * 2, "> UP/DOWN  move", 0.31, 1.0, 0.59, 0.95, cover_font)
		vise.ui.draw_text(lx, ly + step * 3, "> LEFT/B   back", 0.31, 1.0, 0.59, 0.95, cover_font)
	end)
	if not okh then
		vise.log(TAG .. "no cover for the phone's button hints: " .. tostring(errh))
	end
end

vise.on_tick(function(dt: number)
	cover_on = (COVER_HINTS or F.opt("keys") == 2) and visible and with_phone
	local phone = if type(vise.gameui) == "table" then vise.gameui.phone else nil
	local phone_open = false
	if type(phone) == "table" then
		local ok, open = pcall(phone.is_open)
		phone_open = ok and open == true
		F.phone_out = phone_open
	end

	-- The phone's own button words. The phone asks for them only when it
	-- builds its hint bar (seen in larp's trace 2026-12-17: when it comes
	-- out, when an app is entered, when the home screen comes back), and
	-- nothing a script can do makes it build the bar again. So the tile is
	-- tied to one of the phone's own apps (Weather): choosing it makes the
	-- phone enter that app's page under this app's display, and the hint bar
	-- it builds for that page is built with larp's table on. The table goes
	-- on while the tile is the highlighted one, off as the app closes, and
	-- stays off for two seconds then, while the home screen builds its bar.
	-- Without the tie (v40's way) the table is on whenever the phone is out,
	-- which takes the words off the home screen as well.
	if F.mute > 0 then
		F.mute -= dt
	end
	if HINT.cool > 0 then
		HINT.cool -= dt
	end
	HINT.held = false
	if visible and with_phone and HINT.stock then
		local okp, ped = call("PLAYER::PLAYER_PED_ID", "->h")
		if okp and ped ~= NO_HANDLE then
			local oks, st = call("MOBILE::_GET_MOBILE_PHONE_STATE_FOR_PED", "h->i32", ped)
			HINT.held = oks and type(st) == "number" and st ~= -1
		end
	end
	if HINT.stock then
		local ours = false
		if phone_open and phone_tile ~= nil and not visible and type(phone) == "table" then
			local oks, sel = pcall(phone.selected_app)
			ours = oks and type(sel) == "table" and (sel.id == phone_tile or sel.tile_id == phone_tile)
		end
		F.hints_put((visible and with_phone) or (ours and HINT.cool <= 0))
	else
		F.hints_put(phone_open or (visible and with_phone))
	end
	-- tie the tile to Weather once its id is known (kept for later sessions)
	if phone_open and not visible and phone_tile ~= nil and not HINT.stock and not HINT.stock_tried and type(phone) == "table" then
		HINT.stock_tried = true
		local oka, apps = pcall(phone.home_apps)
		local found = nil
		if oka and type(apps) == "table" then
			for _, a in ipairs(apps) do
				if a.label_hash == 0x6D09E55D and not a.custom then
					found = a
				end
			end
		end
		if found == nil then
			vise.log(TAG .. "hints: Weather not found on the home screen, the tile stays untied")
		else
			for _, sid in ipairs({ found.id, found.tile_id }) do
				if not HINT.stock and type(sid) == "number" then
					pcall(phone.app_remove, phone_tile)
					local ok, id, why = pcall(phone.app_add, "tracker_hack", "Larp Bot", F.tile_key(), sid)
					if ok and type(id) == "number" then
						phone_tile = id
						HINT.stock = true
						pcall(vise.storage.set, "stock_id", sid)
						vise.log(string.format("%shints: tile tied to Weather (%d), id %d", TAG, sid, id))
					else
						vise.log(string.format("%shints: tile not tied to Weather by %d: %s", TAG, sid, tostring(if ok then why else id)))
						local ok2, id2 = pcall(phone.app_add, "tracker_hack", "Larp Bot", F.tile_key())
						phone_tile = if ok2 and type(id2) == "number" then id2 else nil
					end
				end
			end
		end
	end

	local okst, errst = pcall(F.side_tick, dt)
	if not okst then
		F.say_once("side-tick", "cctv / lights tick faulted: " .. tostring(errst))
	end
	if F.tile_dirty and phone_tile ~= nil and not visible and type(phone) == "table" then
		-- another bot was chosen: take the tile off and let it be placed again with that bot's picture
		F.tile_dirty = false
		pcall(phone.app_remove, phone_tile)
		phone_tile = nil
		tile_try_in = 0
		vise.log(TAG .. "tile taken off to change its picture")
	end
	-- the home-screen tile; the phone side keeps a request it cannot place yet
	tile_try_in -= dt
	if phone_tile == nil and tile_try_in <= 0 and type(phone) == "table" and vise.gameui.available() then
		tile_try_in = 20.0
		if icon_key == nil then
			local ok, key, why = pcall(vise.gameui.picture_load, "tracker_hack/icon.png")
			if ok and type(key) == "string" then
				icon_key = key
			else
				F.say_once("icon", "icon not loaded: " .. tostring(if ok then why else key))
			end
		end
		local sid = F.stored("stock_id")
		local ok, id, why = false, nil, nil
		if sid > 0 then
			ok, id, why = pcall(phone.app_add, "tracker_hack", "Larp Bot", F.tile_key(), sid)
			HINT.stock = ok and type(id) == "number"
		end
		if not HINT.stock then
			ok, id, why = pcall(phone.app_add, "tracker_hack", "Larp Bot", F.tile_key())
		end
		if ok and type(id) == "number" then
			phone_tile = id
			vise.log(TAG .. "tile placed on the phone home screen, id " .. id .. (if HINT.stock then ", tied to Weather" else ""))
		else
			F.say_once("tile", "tile asked for, not placed yet: " .. tostring(if ok then why else id))
		end
	end

	F.read_input()
	if hit.up or hit.down or hit.left or hit.right or hit.accept or hit.act or hit.back then
		BOT.idle, BOT.act = 0, 0
	end
	if hit.act and visible and not r1_ok then
		r1_ok = true
		pcall(vise.storage.set, "r1_ok", 1)
		vise.log(TAG .. "R1 seen: the route and crack games are in the draw from now on")
	end
	F.watch_pending(dt)
	F.shop_watch(dt)
	local okcp, errcp = pcall(F.car_prompt, dt)
	if not okcp and F.cp.seen ~= "err" then
		F.cp.seen = "err"
		vise.log(TAG .. "the hack car prompt faulted: " .. tostring(errcp))
	end
	if law_plain_left > 0 then
		law_plain_in -= dt
		if law_plain_in <= 0 then
			law_plain_in = 0.5
			law_plain_left -= 1
			F.law_plain(law_plain_left == 0)
		end
	end
	if law_report_in > 0 then
		law_report_in -= dt
		if law_report_in <= 0 then
			vise.log(TAG .. "police report: " .. F.law_describe())
		end
	end
	if lock_left > 0 then
		if lock_kind == "FMT" then
			F.fmt_boost(dt)
		end
		lock_left = math.max(0, lock_left - dt)
		if lock_left == 0 then
			if lock_kind == "FMT" then
				cpu, ram = F.cap(), F.cap()
				F.res_save()
				vise.log(string.format("%sreformat done: processor and memory back to %d (the bot hurried it %d times, %d s off)", TAG, F.cap(), F.fmt.n,
					F.fmt.took // 1))
			end
			vise.log(TAG .. "phone has cooled: app open again")
			if visible and screen == "locked" then
				screen = "home"
			end
		end
	end

	local open_now = false
	if phone_tile ~= nil and type(phone.app_poll) == "function" then
		local ok, opened = pcall(phone.app_poll, phone_tile)
		if ok and opened == phone_tile and not visible then
			open_now = true
			HINT.by_tile = true
		end
	end
	if vise.input.just_pressed(OPEN_KEY) then
		if visible and F.hacking() then
			F.hack_failed("you cut the link") -- its console shows, then the app closes
		elseif visible then
			F.close_app("key")
		else
			open_now = true
		end
	end
	if open_now then
		visible = true
		screen = if lock_left > 0 then "locked" else "boot"
		crash_in = if lock_left > 0 and lock_kind == "RAM" then 2.5 else 0
		if lock_left <= 0 then
			F.boot_start() -- not for the locked screen: no start-up is shown there, and the tree would grow at every look
		end
		game = "idle"
		selected = 1
		home_note = ""
		open_for = 0.0
		F.flood.t, F.flood.asked = 0.0, false
		with_phone = phone_open or HINT.by_tile
		HINT.by_tile = false
		off_phone = false
		hold.on = hold.proven or hold.trips < 2
		hold.quiet = 0
		hold.tripped_at = -1
		F.brute_refresh()
		SURF.found = nil -- the phone is looked for afresh each time
		SURF.look_in = 0
		local x, y, w, h = F.phone_rect()
		vise.log(string.format("%sopened: phone out %s, app at %.0f %.0f %.0f x %.0f of %.0f x %.0f units, drawing with %s, font %s", TAG,
			tostring(phone_open), x, y, w, h, Draw.width(), Draw.height(), tostring(Draw.backend()), Draw.font_source()))
		F.draw_app(dt)
		return -- the press that opened it is not also a pick
	end
	if not visible then
		return
	end
	open_for += dt
	if with_phone and not phone_open and not HINT.held and open_for > 0.5 and not off_phone and F.mute <= 0 then
		-- Putting the phone away during a hack is a failed hack; the app
		-- goes with the phone, no screen is played over the game.
		if F.hacking() then
			F.hack_failed("phone put away")
		end
		F.close_app("the phone was put away")
		return
	end
	local pressed = false
	for _, name in ipairs(HOLD_BACK) do
		if hit[name] then
			presses += 1
			pressed = true
		end
	end
	-- The phone's own home screen is held still while the app is up: its
	-- up / down / left / right / accept are switched off for the game (back is
	-- left alone: the phone can always be put away). While a console plays no
	-- press is needed, so this is always done. On the other screens the app
	-- needs the same buttons, read another way (see read_input); if no press
	-- arrives for six seconds the hold is let go, so the app is never dead.
	local shell = screen == "boot" or screen == "result"
	if not shell and hold.on and not hold.proven then
		if pressed then
			hold.proven = true
			vise.log(TAG .. "the phone's screen is held still and the buttons still reach the app")
		else
			hold.quiet += dt
			if hold.quiet > 6 then
				hold.on = false
				hold.trips += 1
				hold.tripped_at = open_for
				vise.log(TAG .. "no press in 6 s with the phone's screen held: hold let go (time " .. hold.trips .. ")")
			end
		end
	elseif not shell and not hold.on and pressed and hold.tripped_at >= 0 and open_for - hold.tripped_at < 6 then
		hold.trips = 2 -- presses came back as soon as it was let go: it was the hold
		hold.tripped_at = -1
		vise.log(TAG .. "presses came back once the hold was let go: not held again this session")
	end
	-- The phone's select button is switched off for the game for as long as
	-- the app is up, so nothing on the home screen under it can be opened;
	-- the app takes RIGHT as its own select instead (the phone's other apps
	-- cannot be locked: the game refuses that for its own apps).
	for _, h in ipairs(GAME_ACTIONS.accept) do
		pcall(vise.native.call, "PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, h, false)
	end
	local holding = shell or hold.on
	hold_reading = holding
	if holding then
		for _, name in ipairs(HOLD_BACK) do
			for _, h in ipairs(GAME_ACTIONS[name]) do
				pcall(vise.native.call, "PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, h, false)
			end
		end
	end

	if screen == "boot" then
		boot_t += dt
		if boot_t >= BOOT_SECONDS + 0.25 then -- no button skips it
			screen = "home"
			F.menu.hint_t = 0.0
		end
	elseif screen == "locked" then
		if crash_in > 0 then
			crash_in -= dt
			if crash_in <= 0 then
				F.close_app("out of memory")
				return
			end
		end
		if hit.back then
			F.close_app("back")
			return
		end
	elseif screen == "ram" then
		local r = F.ram_call("frame", dt, hit, F.ram_info())
		if type(r) ~= "table" or r.done == true then
			screen = "home"
			home_note = if type(r) == "table" and type(r.note) == "string" then r.note else ""
		else
			F.ram.ops = r.ops
		end
		if type(r) == "table" and type(r.cost) == "number" and r.cost ~= 0 then
			cpu, ram = math.clamp(cpu - r.cost, 0, F.cap()), math.clamp(ram - r.cost, 0, F.cap())
			F.res_save()
		end
	elseif screen == "flood" then
		F.flood.ft += dt
		if hit.back then
			F.close_app("back")
			return
		elseif F.flood.ft >= 20 then
			screen = "home"
			home_note = F.FLOOD_END[F.flood.fin] or ""
		end
	elseif screen == "defrag" then
		local okd, errd = pcall(F.defrag_tick, dt)
		if not okd then
			F.say_once("tick-defrag", "defrag faulted: " .. tostring(errd))
			screen = "home"
		end
	elseif GAME_TICK[screen] ~= nil then
		if hit.back then
			F.hack_failed("you cut the link")
		elseif F.job == nil and F.current_vehicle() ~= target then
			F.hack_failed("you left the vehicle")
		else
			local okt, state, why = pcall(GAME_TICK[screen], dt)
			if not okt then
				F.say_once("tick-" .. screen, "game " .. screen .. " faulted: " .. tostring(state))
				F.stage_done() -- a broken game is not held against the player
			elseif state == "won" then
				F.stage_done()
			elseif state == "lost" then
				F.hack_failed(why)
			end
		end
	elseif screen == "result" then
		-- the console plays, then the app closes by itself: after a win the
		-- phone is put down too, after a failure it has to be opened again
		con_t += dt
		local over = con_t >= #con * con_every + con_hold
		if over then -- no button skips a console
			local good, held = con_good, with_phone and not off_phone
			F.close_app(if good then "hack done" else "thrown out after a failed hack")
			if good and held then
				F.phone_down()
			end
			return
		end
	elseif screen == "ask" or screen == "set" then
		local oka, erra
		if screen == "ask" then
			oka, erra = pcall(F.ask_tick, dt)
		else
			oka, erra = pcall(F.set_tick, dt)
		end
		if not oka then
			F.say_once("tick-" .. screen, screen .. " faulted: " .. tostring(erra))
			screen = "home"
		end
	else
		selected = math.min(selected, F.rows_n())
		F.flood_check(dt)
		if hit.up then
			selected = if selected > 1 then selected - 1 else F.rows_n()
		elseif hit.down then
			selected = if selected < F.rows_n() then selected + 1 else 1
		elseif hit.accept or hit.right or hit.act then
			F.home_pick()
		elseif hit.back then
			F.close_app("back")
			return
		end
	end
	F.draw_app(dt)
end)

vise.on_unload(function()
	if F.dark.left > 0 then
		pcall(F.dark_end) -- never leave the lights off behind a reload
	end
	pcall(F.cp_drop)
	F.surface_free()
	F.hints_free()
	F.apps_unlock()
	if phone_tile ~= nil and type(vise.gameui) == "table" and type(vise.gameui.phone) == "table" then
		pcall(vise.gameui.phone.app_remove, phone_tile)
	end
end)

vise.log(TAG .. "ready (v114); the phone's Larp Bot tile opens it, or " .. OPEN_KEY)
