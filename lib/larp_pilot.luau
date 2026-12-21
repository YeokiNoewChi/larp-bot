-- larp_pilot.luau  (a library of Larp RAM Addon; VISE Luau, game build 1.0.2.1)
-- ./pilot --engage : Larp Bot flies the plane or helicopter the player is flying.
--
-- How it flies: the game's own pilots are given a "mission" for their aircraft
-- (TASK::TASK_PLANE_MISSION / TASK::TASK_HELI_MISSION, mission 4 = go to a
-- point), and the game's story scripts give such missions to the player's own
-- character too. This library gives the player's character that mission and
-- keeps choosing the point:
--   hold     a point far ahead on the heading and height it was engaged at
--   marker   the map marker, at the height it was engaged at; on arrival: circle
--   circle   a point that runs round a ring ahead of the aircraft, never reached:
--            the aircraft chases it in one steady bank (the first version flew
--            eight fixed points and went straight, turn, straight: "stiff")
-- It never lands. Any push on the flying controls hands the aircraft back at
-- once (the mission is cleared). It also lets go when the player leaves the
-- aircraft. Nothing here costs anything while it is off: one check a tick.
--
-- cabin (experimental): in a plane, a bot pilot takes the seat and the mission, the
-- player is moved to the next seat and then gets up into the cabin. A tether puts
-- the player back in a seat if they end up outside the plane. See the cabin section.
--
-- The argument layout of both mission calls was read from their handlers in
-- the game's code (see the notes at fly_to), not guessed.
--
-- The add-on asks for commands(c) once (c = { rect, words, T, log }) and calls
-- tick(c, dt) every tick; the screen is drawn with c.rect and c.words.

local M = {}

local NO_HANDLE = string.rep("\0", 16)
local GOTO = 4 -- the mission number the game's scripts use for "fly to this point"

-- the flying controls (joaat of the game's INPUT_ names, all present in its input table)
local CONTROLS = {
	vise.joaat("INPUT_VEH_FLY_ROLL_LR"),
	vise.joaat("INPUT_VEH_FLY_PITCH_UD"),
	vise.joaat("INPUT_VEH_FLY_YAW_LEFT"),
	vise.joaat("INPUT_VEH_FLY_YAW_RIGHT"),
	vise.joaat("INPUT_VEH_FLY_THROTTLE_UP"),
	vise.joaat("INPUT_VEH_FLY_THROTTLE_DOWN"),
}
local PUSH = 0.4 -- how far a control must be pushed to take the aircraft back
local GRACE = 2.5 -- seconds after engaging in which the controls are not read (the press that chose the row)

-- per kind of aircraft: cruise speed limits (m/s), smallest ring radius, smallest and largest ring radius, how many
-- metres outside the ring the turn onto it begins (it curves in from there), lowest height above the ground
-- it is asked to keep, and how many metres up and down it drifts while circling
local KIND = {
	plane = { lo = 45.0, hi = 110.0, ring = 450.0, cap = 1300.0, near = 400.0, floor = 60, swell = 25.0 },
	heli = { lo = 12.0, hi = 45.0, ring = 160.0, cap = 400.0, near = 100.0, floor = 30, swell = 10.0 },
}
local LEAD = math.rad(40) -- how far round the ring, ahead of the aircraft, the chased point is kept
local LEAD0 = math.rad(20) -- ... at the start of a circle: it grows to LEAD over EASE seconds, so the bank comes on slowly
local EASE = 10.0
local SWELL = 70.0 -- circling: seconds for one slow rise and fall of the height it keeps (see KIND.swell)
local STEP = math.rad(8) -- the point is moved on when the aircraft has gone this far round
local BANK = 0.45 -- the ring is made wide enough for this much turn (tan of about 24 degrees of bank), up to KIND.cap
-- (0.30 and no cap gave a 2.8 km ring at 90 m/s, and "fly to marker" 3 km out turned into a circle at once)
local FAR = 25000.0 -- hold: how far ahead the point is put
local RENEW = 6000.0 -- hold: a new point when the old one is this near

local P: any = {
	on = false, mode = "off", kind = "plane", veh = NO_HANDLE,
	alt = 0.0, hdg = 0.0, speed = 0.0,
	cx = 0.0, cy = 0.0, r = 450.0, ca = 0.0, ct = 0.0, dz = 0.0, -- the ring: centre, radius, the angle of the chased point, seconds circling
	tx = 0.0, ty = 0.0, -- the point being flown to
	age = 0.0, poll = 0.0, said = 0.0,
	x = 0.0, y = 0.0, z = 0.0, v = 0.0, h = 0.0, agl = 0.0, dist = 0.0, -- last read, for the screen
	note = "", sel = 1, asked = 0,
}

local function call(name: string, sig: string, ...: any): ...any
	return pcall(vise.native.call, name, sig, ...)
end

local function player(): any
	local oka, avail = pcall(vise.native.available)
	if not oka or avail ~= true then
		return nil
	end
	local ok, ped = call("PLAYER::PLAYER_PED_ID", "->h")
	if not ok or ped == nil or ped == NO_HANDLE then
		return nil
	end
	return ped
end

-- the aircraft the player is flying: its handle and "plane" or "heli"; nil in
-- anything else, on foot, or as a passenger
local function aircraft(ped: any): (any, string?)
	local ok, veh = call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", ped, false)
	if not ok or veh == nil or veh == NO_HANDLE then
		return nil, nil
	end
	local okm, model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", veh)
	if not okm or model == nil then
		return nil, nil
	end
	local kind: string? = nil
	local okp, plane = call("VEHICLE::IS_THIS_MODEL_A_PLANE", "u64->b", model)
	if okp and (plane == true or plane == 1) then
		kind = "plane"
	else
		local okh, heli = call("VEHICLE::IS_THIS_MODEL_A_HELI", "u64->b", model)
		if okh and (heli == true or heli == 1) then
			kind = "heli"
		end
	end
	if kind == nil then
		return nil, nil
	end
	-- the pilot's seat is -1; if the game will not say, the player is taken to be flying
	local oks, seat = call("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", veh, -1)
	if oks and seat ~= nil and seat ~= NO_HANDLE and seat ~= ped then
		return nil, nil
	end
	return veh, kind
end

-- where the aircraft is: fills P.x .. P.agl; false when the game will not say
local function read(veh: any): boolean
	local ok, x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", veh, false)
	if not ok or type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then
		return false
	end
	P.x, P.y, P.z = x, y, z
	local okh, h = call("ENTITY::GET_ENTITY_HEADING", "h->f32", veh)
	if okh and type(h) == "number" then
		P.h = h
	end
	local okv, v = call("ENTITY::GET_ENTITY_SPEED", "h->f32", veh)
	if okv and type(v) == "number" then
		P.v = v
	end
	local okg, g = call("ENTITY::GET_ENTITY_HEIGHT_ABOVE_GROUND", "h,b->f32", veh, false)
	P.agl = if okg and type(g) == "number" then g else P.z
	return true
end

-- Give the mission: fly the aircraft to x, y at the kept height.
-- TASK_PLANE_MISSION, as its handler reads it (16 bytes for a handle or a point,
-- 8 for the rest): pilot, aircraft, target vehicle, target person, point,
-- mission, speed, reached-within, facing (-1: any), lowest height above the
-- ground, two more points (a box, unused by mission 4). The game's scripts:
-- (.., destination, 4, 50.0f, 10.0f, -1.0f, 80, zero, zero).
-- TASK_HELI_MISSION: the same first six, then speed, radius, facing, height
-- (whole), lowest height (-1: its own), flags, two points. The game's scripts:
-- (.., destination, 4, 25.0f, 5.0f, 0.0f, 100, -1.0f, 0, zero, zero).
local function fly_to(ped: any, x: number, y: number): boolean
	local k = KIND[P.kind]
	P.tx, P.ty = x, y
	P.asked += 1
	local who = if P.pilot ~= nil then P.pilot else ped -- the bot pilot while the player walks the cabin
	local ok, err
	if P.kind == "plane" then
		ok, err = call("TASK::TASK_PLANE_MISSION", "h,h,h,h,v3,i32,f32,f32,f32,i32,v3,v3->",
			who, P.veh, NO_HANDLE, NO_HANDLE, x, y, P.alt + P.dz, GOTO, P.speed, 10.0, -1.0, k.floor, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
	else
		ok, err = call("TASK::TASK_HELI_MISSION", "h,h,h,h,v3,i32,f32,f32,f32,i32,f32,i32,v3,v3->",
			who, P.veh, NO_HANDLE, NO_HANDLE, x, y, P.alt + P.dz, GOTO, P.speed, 5.0, -1.0, k.floor, -1.0, 0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
	end
	if not ok then
		P.note = "mission refused: " .. tostring(err)
	end
	return ok
end

-- the game's heading: 0 is north (+y), growing to the left, in RADIANS (the first
-- flights logged only 0, 5 and 6: the first version took it for degrees, so "hold
-- course" turned north and "circle here" put its ring in the wrong place)
local function ahead(h: number, far: number): (number, number)
	local r = h
	return P.x - math.sin(r) * far, P.y + math.cos(r) * far
end

-- the ring is as wide as the speed needs for a gentle, steady bank
local function ring_radius(): number
	local k = KIND[P.kind]
	return math.clamp(P.speed * P.speed / (9.8 * BANK), k.ring, k.cap)
end

-- where on the ring (an angle, growing to the left: the ring is flown turning left) the aircraft is
local function ring_angle(): number
	return math.atan2(P.y - P.cy, P.x - P.cx)
end

-- the lead grows smoothly from LEAD0 to LEAD over the first EASE seconds of a circle
local function ring_lead(): number
	local k = math.clamp(P.ct / EASE, 0, 1)
	return LEAD0 + (LEAD - LEAD0) * k * k * (3 - 2 * k)
end

local function ring_chase(ped: any)
	-- a slow swell in height so the circle feels alive: it starts level, eases in with
	-- the bank, and never asks for less than the floor above the ground below
	local k = KIND[P.kind]
	local ease = math.clamp(P.ct / EASE, 0, 1)
	P.dz = math.sin(P.ct / SWELL * 2 * math.pi) * k.swell * ease
	local lowest = (P.z - P.agl) + k.floor
	if P.alt + P.dz < lowest then
		P.dz = lowest - P.alt
	end
	if P.calm == true then
		P.dz = 0.0 -- someone is walking the cabin: no rise and fall
	end
	P.ca = ring_angle() + ring_lead()
	fly_to(ped, P.cx + math.cos(P.ca) * P.r, P.cy + math.sin(P.ca) * P.r)
end


-- ---------------------------------------------------------------- the cabin --
-- What the flights showed (2026-12-20). A bot pilot can be made and seated, and
-- AITRANSPORT::SET_PED_OFF_TRANSPORT_SEAT does take the player off the seat: but
-- a person standing in a plane that is moving is not carried by it. At 76 m/s
-- the player was 25 m behind and 12 m below within two seconds, outside. The
-- game's ordinary "leave the vehicle" does nothing in flight and leaves an order
-- waiting that keeps the phone away.
-- So the plane is held still in the air while the player is up: its position is
-- frozen (nothing can be left behind), the player is taken off the seat, and on
-- the way back the player is seated first, then the plane is let go at the speed
-- it had and the mission is given again. Leaving the hull by more than TETHER
-- puts the player back in the seat: there is no jumping out.
local TETHER = 30.0 -- metres from the plane's middle at which the player is put back
local DROP = 3.0 -- ... or this far below the seat they left
local SEATS = { "seat_dside_f", "seat_pside_f", "seat_dside_r", "seat_pside_r", "seat_dside_r1", "seat_pside_r1", "seat_dside_r2", "seat_pside_r2" }
local BEHIND = 1.5 -- with no second row: the player is stood this far behind the middle of the front seats
local RISE = 0.6 -- ... and this much above the seats' own points (a standing body is counted from higher up)
local CAB: any = { stage = "off", t = 0.0, busy = false, speed = 0.0, warps = 0, said = 0.0, tries = 0, why = "", sx = 0.0, sy = 0.0, sz = 0.0, h = 0.0, got = false, bot = nil, kind = nil, before = {}, x = 0.0, y = 0.0, z = 0.0, regive = 0.0 }
local HOLD = false -- this time in the cabin: true = the plane is held still, false = a bot pilot flies it on, straight and level
local FORCE_HOLD = false -- always hold the plane still
-- what the unattended flights of 2026-12-20 showed, by aircraft model (upper case, as the game gives it):
-- "hold" = the floor does not keep a walker while flying on, the plane is held still;
-- "none" = nowhere to stand. Others (the airliner "jet", nimbus) fly on.
local KNOWN: { [string]: string } = {
	["0XA12D0ADFB58E0BC1"] = "hold", -- vise-validate: model-hash (shamal)
	["0XC4B9356855245200"] = "hold", -- vise-validate: model-hash (jet2: lost after 10-28 s at the front, at once 8 m back)
	["0XAFBE251620DAF34D"] = "none", -- vise-validate: model-hash (dodo)
	["0XA44599A225B944EE"] = "none", -- vise-validate: model-hash (duster)
	["0X01707A893E970344"] = "none", -- vise-validate: model-hash (duster2)
	["0X6C0088BE0B1440A1"] = "none", -- vise-validate: model-hash (lazer)
	["0X67A1CBFE0ADDFD54"] = "none", -- vise-validate: model-hash (mammatus)
}
-- models where only the front spot keeps a walker while flying on ("farther back" stands them at the front)
local FRONT_ONLY: { [string]: boolean } = {
	["0XE083106878133705"] = true, -- vise-validate: model-hash (nimbus: 57 s at the front, lost after 7 s 2.5 m back)
}
local HELD_ONLY: { [string]: boolean } = {} -- aircraft models whose floor did not keep the walker while flying on (this session): held still from then on
-- 2026-12-20, unattended: flying on works in the airliner ("jet") once the wings are level: 45 s inside,
-- the game counts the walker as on a vehicle. In a turn (shamal) the walker slid out within 2-17 s.
local LEVEL = 0.35 -- metres off standing height at which the walker is set back on the floor
local REACH = 14.0 -- ... while within this of the plane's middle, flat
local BACK = 0.6 -- "farther back": this share of the way from the front seats to the plane's middle
local SETTLE = 30.0 -- the longest the plane is flown straight before the player is stood up
local FLAT = 0.03 -- radians: the wings count as level inside this (the nose inside twice this)
local LIMP = true -- false: the walker cannot go limp (ragdoll) while in the cabin
local CALM = 0.12 -- the bank (as a slope) the bot pilot flies its ring at while the player walks
local BOT_MODEL = "0x14D45C85EF35F23E" -- vise-validate: model-hash (a uniformed man)
local SEEN = 99.0 -- seconds since the pilot screen was last drawn: its rows are chosen with the stick

local function valid(h: any): boolean
	if type(h) ~= "string" or h == NO_HANDLE then
		return false
	end
	local ok, v = pcall(vise.native.handle_valid, h)
	return ok and v == true
end

-- the people within r of a point, by handle, with their models (upper case)
local function people(kind: number, x: number, y: number, z: number, r: number): { [string]: string }
	local found: { [string]: string } = {}
	local ok_set, set = call("ITEMSETS::CREATE_ITEMSET", "b->i32", true)
	if not ok_set then
		return found
	end
	if call("ENTITY::_GET_ENTITIES_NEAR_POINT", "v3,f32,i32,i32->i32", x, y, z, r, set, kind) then
		local ok_n, n = call("ITEMSETS::GET_ITEMSET_SIZE", "i32->i32", set)
		if ok_n and type(n) == "number" then
			for i = 0, n - 1 do
				local ok_i, item = call("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET", "i32,i32->i32", i, set)
				if ok_i then
					local ok_e, e = call("MISC::_GET_PED_FROM_INDEXED_ITEM", "i32->h", item)
					if ok_e and valid(e) then
						local ok_m, model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", e)
						found[e] = if ok_m and type(model) == "string" then string.upper(model) else "?"
					end
				end
			end
		end
	end
	call("ITEMSETS::DESTROY_ITEMSET", "i32->", set)
	return found
end

local function driver(): any
	local ok, who = call("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", P.veh, -1)
	return if ok then who else nil
end

local function limber(ped: any)
	if CAB.stiff == true and ped ~= nil then
		call("PED::SET_PED_CAN_RAGDOLL", "h,b->", ped, true)
		call("PED::_SET_PED_FALL_HEIGHT_THRESHOLD", "h,f32->", ped, if type(CAB.fall) == "number" and CAB.fall > 0 then CAB.fall else 8.0)
	end
	CAB.stiff = false
end

-- the bot pilot out of the way: beside the pilot's seat, or (away) out of the plane and let go
local function bot_aside(away: boolean)
	if not valid(CAB.bot) then
		CAB.bot = nil
		return
	end
	call("TASK::CLEAR_PED_TASKS", "h,b->", CAB.bot, false)
	if away then
		call("AITRANSPORT::SET_PED_OFF_TRANSPORT_SEAT", "h,i32->", CAB.bot, 0)
		call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", CAB.bot, P.x, P.y, P.z - 40.0, false, false, false, 0.0)
		local gone = CAB.bot
		pcall(function()
			call("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED", "buf->", buffer.fromstring(gone))
		end)
		CAB.bot = nil
	else
		call("PED::SET_PED_INTO_VEHICLE", "h,h,i32->", CAB.bot, P.veh, 0)
	end
end

local function refly(ped: any)
	if P.mode == "hold" then
		fly_to(ped, ahead(P.hdg, FAR))
	elseif P.mode == "marker" then
		fly_to(ped, P.cx, P.cy)
	elseif P.mode == "circle" then
		ring_chase(ped)
	end
end

local function seated(ped: any): boolean
	local okv, inside = call("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", ped, false, true, false)
	return okv and (inside == true or inside == 1)
end

-- let the plane go again, moving as it was
local function cab_thaw()
	if valid(P.veh) then
		call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", P.veh, false)
		call("VEHICLE::SET_VEHICLE_FORWARD_SPEED", "h,f32,b->", P.veh, CAB.speed, false)
	end
end

-- back to the controls: asked for here, done over the next steps (cab_tick, "return")
local function cab_sit(c: any, ped: any, why: string)
	if CAB.stage == "off" or CAB.stage == "return" then
		return
	end
	c.log("pilot: cabin: back to the controls (" .. why .. ")")
	CAB.stage, CAB.t, CAB.tries, CAB.why = "return", 0.0, 0, why
	if P.pilot ~= nil or valid(CAB.bot) then
		P.pilot = nil
		bot_aside(true)
	end
	P.calm = false
	limber(ped)
	if ped ~= nil then
		call("TASK::CLEAR_PED_TASKS", "h,b->", ped, false)
		call("PED::SET_PED_INTO_VEHICLE", "h,h,i32->", ped, P.veh, -1)
	end
end

-- at once, for when nothing ticks afterwards (the pilot goes off, the script stops)
local function cab_end(ped: any)
	if CAB.stage == "off" then
		return
	end
	P.pilot, P.calm = nil, false
	limber(ped)
	bot_aside(true)
	if ped ~= nil and valid(P.veh) then
		call("PED::SET_PED_INTO_VEHICLE", "h,h,i32->", ped, P.veh, -1)
	end
	if HOLD then
		cab_thaw()
	end
	CAB.stage, CAB.busy = "off", false
end

-- the flying-on cabin could not be set up: the player stays (or is put back) at the controls
local function cab_fail(c: any, ped: any, why: string)
	c.log("pilot: cabin: " .. why .. ": back to the controls")
	P.pilot = nil
	limber(ped)
	bot_aside(true)
	if aircraft(ped) ~= P.veh or driver() ~= ped then
		call("TASK::CLEAR_PED_TASKS", "h,b->", ped, false)
		call("PED::SET_PED_INTO_VEHICLE", "h,h,i32->", ped, P.veh, -1)
	end
	CAB.stage, CAB.busy = "off", false
	P.age = 0.0
	refly(ped)
	P.note = if type(c.T) == "function" then c.T("pilot_e_bot") else why
end

-- find the place to stand (in the instant it is used: the plane may be moving)
local function cab_place(c: any)
	-- where to stand: a seated person's own position reads as the plane's middle,
	-- so the plane's seat bones are asked. Between the two seats of the row behind
	-- the pilots is the aisle; with no such row, behind the middle of the front pair.
	CAB.got = false
	local at: { [string]: { number } } = {}
	for _, name in ipairs(SEATS) do
		local okb, bone = call("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", "h,u32->i32", P.veh, vise.joaat(name))
		if okb and type(bone) == "number" and bone >= 0 then
			local okw, bx, by, bz = call("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", P.veh, bone)
			if okw and type(bx) == "number" and type(by) == "number" and type(bz) == "number" and (bx ~= 0 or by ~= 0) then
				at[name] = { bx, by, bz }
				local fx, fy = -math.sin(P.h), math.cos(P.h)
				c.log(string.format("pilot: cabin: %s is %.1f m ahead, %.1f right, %.1f up of the plane's middle", name, (bx - P.x) * fx + (by - P.y) * fy, (bx - P.x) * fy - (by - P.y) * fx, bz - P.z))
			end
		end
	end
	local fx, fy = -math.sin(P.h), math.cos(P.h)
	local l, r = at.seat_dside_r, at.seat_pside_r
	if l ~= nil and r ~= nil then
		CAB.sx, CAB.sy, CAB.sz, CAB.got = (l[1] + r[1]) / 2, (l[2] + r[2]) / 2, (l[3] + r[3]) / 2 + RISE, true
	else
		l, r = at.seat_dside_f, at.seat_pside_f
		if l ~= nil and r ~= nil then
			CAB.sx, CAB.sy, CAB.sz, CAB.got = (l[1] + r[1]) / 2 - BEHIND * fx, (l[2] + r[2]) / 2 - BEHIND * fy, (l[3] + r[3]) / 2 + RISE, true
		end
	end
	if CAB.got and CAB.where == "back" then
		-- farther back: the same height, towards the tail by a share of the way from
		-- the front seats to the plane's middle (or by the metres asked for)
		local reach = math.sqrt((CAB.sx - P.x) ^ 2 + (CAB.sy - P.y) ^ 2)
		local back = if type(CAB.backm) == "number" then CAB.backm else math.clamp(reach * BACK, 3.0, 20.0)
		CAB.sx, CAB.sy = CAB.sx - back * fx, CAB.sy - back * fy
		c.log(string.format("pilot: cabin: farther back by %.1f m (front seats %.1f m from the middle)", back, reach))
	end
	c.log("pilot: cabin: a place to stand " .. (if CAB.got then string.format("found, %.1f up of the plane's middle", CAB.sz - P.z) else "not found: the game's own spot is used"))
end

local function cab_start(c: any, ped: any): string?
	if not P.on or P.kind ~= "plane" then
		return "pilot_e_plane"
	end
	if CAB.stage ~= "off" then
		return nil
	end
	CAB.t, CAB.warps, CAB.said, CAB.speed = 0.0, 0, 0.0, math.max(P.v, KIND.plane.lo)
	CAB.busy = true -- from here the stick is not read
	local okmo, model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", P.veh)
	CAB.model = if okmo then string.upper(tostring(model)) else "?"
	if KNOWN[CAB.model] == "none" then
		CAB.busy = false
		return "pilot_e_cabin"
	end
	HOLD = FORCE_HOLD or HELD_ONLY[CAB.model] == true or KNOWN[CAB.model] == "hold"
	if not HOLD and FRONT_ONLY[CAB.model] == true then
		CAB.where = "front"
	end
	if not HOLD then
		-- flying on: first straight and level, so the floor is flat when the player
		-- stands up (the turn and the rise and fall come back with the player)
		CAB.mode0 = P.mode
		P.mode, P.hdg, P.dz = "hold", P.h, 0.0
		fly_to(ped, ahead(P.hdg, FAR))
		CAB.stage = "level"
		c.log("pilot: cabin: asked for, the plane flies on (" .. CAB.stage .. ")")
		return nil
	end
	call("TASK::CLEAR_PED_TASKS", "h,b->", ped, false)
	call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", P.veh, true)
	CAB.stage = "held"
	c.log(string.format("pilot: cabin: plane held still at %.0f, %.0f height %.0f (it was doing %.0f m/s)", P.x, P.y, P.z, CAB.speed))
	return nil
end

-- one step of the cabin, four times a second, from the tick
local function cab_tick(c: any, ped: any)
	if CAB.stage == "off" then
		return
	end
	CAB.t += 0.25
	if CAB.stage == "level" then
		-- wings and nose flat (the game gives them in radians), for a second; or SETTLE at most
		local okr, nose, wings = call("ENTITY::GET_ENTITY_ROTATION", "h,i32->v3", P.veh, 2)
		if okr and type(nose) == "number" and type(wings) == "number" and math.abs(wings) < FLAT and math.abs(nose) < 2 * FLAT then
			CAB.flat = (CAB.flat or 0.0) + 0.25
		else
			CAB.flat = 0.0
		end
		if CAB.flat >= 1.0 or CAB.t >= SETTLE then
			c.log(string.format("pilot: cabin: flying level after %.1f s (nose %.3f, wings %.3f)", CAB.t, if okr then nose else -9, if okr then wings else -9))
			CAB.flat = 0.0
			-- a bot pilot is made (the player goes on flying meanwhile)
			CAB.t = 0.0
			if valid(CAB.bot) then
				CAB.stage = "swap"
			else
				call("STREAMING::REQUEST_MODEL", "u64->", BOT_MODEL)
				CAB.stage = "model"
			end
		end
	elseif CAB.stage == "model" then
		local ok, loaded = call("STREAMING::HAS_MODEL_LOADED", "u64->b", BOT_MODEL)
		if ok and (loaded == true or loaded == 1) then
			if CAB.kind == nil then
				local okp, px, py, pz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, false)
				for _, t in { 1, 3 } do
					if CAB.kind == nil and okp and people(t, px, py, pz, 80.0)[ped] ~= nil then
						CAB.kind = t
					end
				end
			end
			if CAB.kind == nil then
				cab_fail(c, ped, "the game's list of people was not found")
				return
			end
			CAB.x, CAB.y, CAB.z = P.x, P.y, P.z + 1.5
			CAB.before = people(CAB.kind, CAB.x, CAB.y, CAB.z, 150.0)
			local okc, r = call("VISE::_CREATE_PED", "u64,v3,f32->i32", BOT_MODEL, CAB.x, CAB.y, CAB.z, 0.0)
			c.log("pilot: cabin: bot pilot asked for: " .. tostring(okc) .. " " .. tostring(r))
			CAB.stage, CAB.t = "make", 0.0
		elseif CAB.t > 8 then
			cab_fail(c, ped, "the bot pilot's model did not load")
		end
	elseif CAB.stage == "make" then
		local want = string.upper(BOT_MODEL)
		for p, model in people(CAB.kind, CAB.x, CAB.y, CAB.z, 400.0) do
			if CAB.before[p] == nil and p ~= ped and model == want then
				CAB.bot = p
				break
			end
		end
		if CAB.bot ~= nil then
			call("ENTITY::SET_ENTITY_INVINCIBLE", "h,b->", CAB.bot, true)
			call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", CAB.bot, true)
			call("PED::_BLOCK_PED_CLEANUP_FOR_TIME", "h,f32->", CAB.bot, 3600.0)
			-- it waits beside the pilot's seat, so the change of pilots is one step
			call("PED::SET_PED_INTO_VEHICLE", "h,h,i32->", CAB.bot, P.veh, 0)
			c.log(string.format("pilot: cabin: bot pilot made after %.2f s", CAB.t))
			CAB.stage, CAB.t = "swap", 0.0
		elseif CAB.t > 6 then
			cab_fail(c, ped, "the bot pilot was not made")
		end
	elseif CAB.stage == "swap" then
		if CAB.t >= 0.5 then
			-- the player off the seat and stood inside, moving as the plane moves; the bot to the seat
			call("TASK::CLEAR_PED_TASKS", "h,b->", ped, false)
			-- high above the ground the game takes a standing person for someone falling
			-- (free fall: they stop being carried by the plane): the height at which it
			-- does so is put out of reach while they walk
			local okf, was = call("PED::_GET_PED_FALL_HEIGHT_THRESHOLD", "h->f32", ped)
			CAB.fall = if okf and type(was) == "number" then was else nil
			local okt, et = call("PED::_SET_PED_FALL_HEIGHT_THRESHOLD", "h,f32->", ped, 100000.0)
			c.log("pilot: cabin: fall height was " .. tostring(was) .. "; put out of reach: " .. tostring(okt) .. " " .. tostring(et))
			-- and someone standing on a fast vehicle is made to stumble (ragdoll) and slide off it
			if not LIMP then
				call("PED::SET_PED_CAN_RAGDOLL", "h,b->", ped, false)
			end
			CAB.stiff = true
			local ok1, e1 = call("AITRANSPORT::SET_PED_OFF_TRANSPORT_SEAT", "h,i32->", ped, 0)
			cab_place(c)
			if CAB.got then
				call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", ped, CAB.sx, CAB.sy, CAB.sz, false, false, false, 0.0)
				call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", ped, -math.sin(P.h) * P.v, math.cos(P.h) * P.v, 0.0)
			end
			local okz, _, _, vz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", P.veh, false)
			CAB.rz = nil -- the height keeper is off: it did not help, and a long plane's nose rises and falls by more than its limit
			CAB.fixes = 0
			call("PED::SET_PED_INTO_VEHICLE", "h,h,i32->", CAB.bot, P.veh, -1)
			c.log("pilot: cabin: off the seat: " .. tostring(ok1) .. " " .. tostring(e1) .. "; stood inside: " .. tostring(CAB.got))
			CAB.stage, CAB.t = "botin", 0.0
		end
	elseif CAB.stage == "botin" then
		if driver() == CAB.bot then
			P.pilot = CAB.bot
			call("PED::SET_PED_KEEP_TASK", "h,b->", CAB.bot, true)
			-- a wide, flat ring while someone walks: a steep bank slides them across the floor
			P.calm = true
			if P.mode == "circle" then
				P.r = math.max(P.r, P.v * P.v / (9.8 * CALM))
				P.cx, P.cy, P.ct = P.x - math.cos(P.h) * P.r, P.y - math.sin(P.h) * P.r, 0.0
			end
			refly(ped)
			c.log(string.format("pilot: cabin: the bot has the seat and the mission after %.2f s", CAB.t))
			CAB.stage, CAB.t, CAB.regive, CAB.said = "cabin", 0.0, 2.0, 0.0
		elseif CAB.t >= 2.0 then
			cab_fail(c, ped, "the bot did not get the pilot's seat")
		else
			call("PED::SET_PED_INTO_VEHICLE", "h,h,i32->", CAB.bot, P.veh, -1)
		end
	elseif CAB.stage == "held" then
		if CAB.t >= 0.75 then
			cab_place(c)
			local ok1, e1 = call("AITRANSPORT::SET_PED_OFF_TRANSPORT_SEAT", "h,i32->", ped, 0)
			c.log("pilot: cabin: asked off the seat: " .. tostring(ok1) .. " " .. tostring(e1))
			if not HOLD then
				-- flying on: stood inside in the same instant, moving as the plane moves
				cab_place(c)
				if CAB.got then
					call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", ped, CAB.sx, CAB.sy, CAB.sz, false, false, false, 0.0)
					local okv, e = call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", ped, -math.sin(P.h) * P.v, math.cos(P.h) * P.v, 0.0)
					c.log("pilot: cabin: stood inside the moving plane, speed given: " .. tostring(okv) .. " " .. tostring(e))
				end
			end
			CAB.stage, CAB.t = "up", 0.0
		end
	elseif CAB.stage == "up" then
		if not seated(ped) then
			c.log(string.format("pilot: cabin: out of the seat after %.2f s", CAB.t))
			-- the game's own call stands the player on the roof (flights of 2026-12-20):
			-- stand them inside instead, behind the seat they left, on the middle line
			if CAB.got and HOLD then
				local okp, ep = call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", ped, CAB.sx, CAB.sy, CAB.sz, false, false, false, 0.0)
				c.log("pilot: cabin: stood in the aisle: " .. tostring(okp) .. " " .. tostring(ep))
			end
			CAB.stage, CAB.t = "cabin", 0.0
		elseif CAB.t >= 3.0 then
			cab_sit(c, ped, "still in the seat")
			P.note = if type(c.T) == "function" then c.T("pilot_e_stand") else "cannot stand up"
		end
	elseif CAB.stage == "cabin" then
		local ok, px, py, pz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, false)
		if not ok or type(px) ~= "number" then
			return
		end
		local d = math.sqrt((px - P.x) ^ 2 + (py - P.y) ^ 2 + (pz - P.z) ^ 2)
		CAB.said -= 0.25
		if CAB.said <= 0 then
			CAB.said = if HOLD then 3.0 else 1.0
			local okr, riding = call("PED::_IS_PED_RIDING_ON_VEHICLE", "h->b", ped)
			local _, s1 = call("PED::IS_PED_RAGDOLL", "h->b", ped)
			local _, s2 = call("PED::IS_PED_FALLING", "h->b", ped)
			local _, s3 = call("PED::IS_PED_ON_VEHICLE", "h->b", ped)
			local _, s4 = call("PED::IS_PED_IN_PARACHUTE_FREE_FALL", "h->b", ped)
			c.log(string.format("pilot: cabin: state: ragdoll %s, falling %s, on a vehicle %s, free fall %s", tostring(s1), tostring(s2), tostring(s3), tostring(s4)))
			c.log(string.format("pilot: cabin: player %.1f m from the plane's middle (%.1f along, %.1f %s it; %.1f against the seat's height), riding %s; set level " .. tostring(CAB.fixes or 0) .. " times", d, math.sqrt((px - P.x) ^ 2 + (py - P.y) ^ 2), math.abs(pz - P.z), if pz < P.z then "below" else "above", pz - CAB.sz, if okr then tostring(riding) else "?"))
		end
		local low = P.z - (if HOLD then DROP else 6.0) -- against the plane as it is now: it may be moving
		if d > TETHER or pz < low then
			CAB.warps += 1
			c.log(string.format("pilot: cabin: outside the plane (%.0f m, %.0f below) after %.1f s", d, P.z - pz, CAB.t))
			if not HOLD and type(CAB.model) == "string" then
				HELD_ONLY[CAB.model] = true
				c.log("pilot: cabin: " .. CAB.model .. " did not keep the walker while flying on: held still from now on")
			end
			cab_sit(c, ped, "outside the plane")
			P.note = if type(c.T) == "function" then c.T("pilot_tether") else "tether"
		elseif seated(ped) then
			-- sat down again by themselves (the game's own enter)
			cab_sit(c, ped, "sat down")
		end
	elseif CAB.stage == "return" then
		-- the player must be the one flying before the plane is let go
		local veh = aircraft(ped)
		if veh ~= nil and veh == P.veh and (HOLD or driver() == ped) then
			if HOLD then
				cab_thaw()
			end
			CAB.stage, CAB.busy = "off", false
			P.age = 0.0 -- the stick is not read for a moment
			if not HOLD and CAB.mode0 == "circle" then
				-- back into a ring from where it is now
				P.mode, P.r, P.ct = "circle", ring_radius(), 0.0
				P.cx, P.cy = P.x - math.cos(P.h) * P.r, P.y - math.sin(P.h) * P.r
			elseif not HOLD and CAB.mode0 == "marker" then
				P.mode = "marker"
			end
			CAB.mode0 = nil
			refly(ped)
			c.log(string.format("pilot: cabin: at the controls again after %.2f s (%d tries), flying on", CAB.t, CAB.tries))
		elseif CAB.t >= 0.5 * (CAB.tries + 1) then
			CAB.tries += 1
			if CAB.tries >= 3 and valid(CAB.bot) and driver() == CAB.bot then
				bot_aside(true) -- it will not move over: out of the plane with it
			end
			call("TASK::CLEAR_PED_TASKS", "h,b->", ped, false)
			call("PED::SET_PED_INTO_VEHICLE", "h,h,i32->", ped, P.veh, -1)
			if CAB.tries >= 20 then
				-- ten seconds and still not seated: the plane is let go as it is
				c.log("pilot: cabin: the player could not be seated: the plane is let go")
				cab_thaw()
				CAB.stage, CAB.busy = "off", false
			end
		end
	end
end

local function release(c: any, ped: any, why: string)
	cab_end(ped or player())
	if P.on and ped ~= nil then
		call("TASK::CLEAR_PED_TASKS", "h,b->", ped, false)
	end
	if P.on then
		c.log(string.format("pilot: off (%s) after %.0f s, %d mission(s) given", why, P.age, P.asked))
	end
	P.on, P.mode, P.veh = false, "off", NO_HANDLE
	P.note = if type(c.T) == "function" and string.sub(why, 1, 6) == "pilot_" then c.T(why) else why
end

local function start_circle(ped: any, cx: number, cy: number)
	P.mode, P.cx, P.cy, P.ct, P.dz = "circle", cx, cy, 0.0, 0.0
	ring_chase(ped)
end

-- engage a mode on the aircraft the player is flying; a string when it cannot
local function engage(c: any, mode: string): string?
	local ped = player()
	if ped == nil then
		return "no pilot"
	end
	local veh, kind = aircraft(ped)
	if P.on and CAB.stage ~= "off" then
		veh, kind = P.veh, P.kind -- from the cabin: the same aircraft, the bot goes on flying
	end
	if veh == nil or kind == nil then
		return "pilot_e_air"
	end
	if not read(veh) then
		return "no position"
	end
	local k = KIND[kind]
	local wx, wy = 0.0, 0.0
	if mode == "marker" then
		local okw, act = call("MAP::IS_WAYPOINT_ACTIVE", "->b")
		local okc, x, y = call("MAP::_GET_WAYPOINT_COORDS", "->v3")
		if not (okw and (act == true or act == 1)) or not okc or type(x) ~= "number" or type(y) ~= "number" or (x == 0 and y == 0) then
			return "pilot_e_mark"
		end
		wx, wy = x, y
	end
	P.on, P.kind, P.veh, P.age, P.asked, P.poll, P.dz = true, kind, veh, 0.0, 0, 0.0, 0.0
	P.hdg = P.h
	-- keep the height it has, but never ask for less than its floor above the ground
	P.alt = P.z + math.max(0, k.floor - P.agl)
	P.speed = math.clamp(P.v, k.lo, k.hi)
	if mode == "hold" then
		P.mode = "hold"
		fly_to(ped, ahead(P.hdg, FAR))
	elseif mode == "marker" then
		P.mode, P.cx, P.cy = "marker", wx, wy
		P.r = ring_radius()
		fly_to(ped, wx, wy)
	else
		-- circle here: the centre is put one radius to the left, so the aircraft is
		-- already on the ring and flying along it: it only has to lean into the turn
		P.r = ring_radius()
		local hr = P.h
		start_circle(ped, P.x - math.cos(hr) * P.r, P.y - math.sin(hr) * P.r)
	end
	P.note = ""
	local okmo, model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", veh)
	c.log("pilot: aircraft model " .. (if okmo then tostring(model) else "?"))
	c.log(string.format("pilot: on, %s, %s, height %.0f m (%.0f above ground), heading %.0f, speed %.0f m/s", mode, kind, P.alt, P.agl, math.deg(P.hdg) % 360, P.speed))
	return nil
end

function M.hold(on: boolean, limp: boolean?)
	FORCE_HOLD = on
	if limp ~= nil then
		LIMP = limp
	end
end

function M.tick(c: any, dt: number)
	if not P.on then
		return
	end
	P.age += dt
	SEEN += dt
	local ped = player()
	if ped == nil then
		return
	end
	-- walking the cabin of a plane that flies on: the floor of a fast plane does not
	-- always hold a person (they sink, then are thrown out through the roof), so
	-- every tick their height against the plane is kept at standing height
	if CAB.stage == "cabin" and not HOLD and CAB.rz ~= nil then
		local ok1, px, py, pz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, false)
		local ok2, vx, vy, vz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", P.veh, false)
		if ok1 and ok2 and type(pz) == "number" and type(vz) == "number" then
			local off = pz - vz - CAB.rz
			local flat = math.sqrt((px - vx) ^ 2 + (py - vy) ^ 2)
			if math.abs(off) > LEVEL and math.abs(off) < 4.0 and flat < REACH then
				call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", ped, px, py, vz + CAB.rz, false, false, false, 0.0)
				local ok3, sx, sy, sz = call("ENTITY::GET_ENTITY_VELOCITY", "h->v3", P.veh)
				if ok3 and type(sx) == "number" then
					call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", ped, sx, sy, sz)
				end
				CAB.fixes += 1
			end
		end
	end
	-- the player takes it back: read every tick, so it is at once (not while a bot
	-- has the seat: the walking stick is the flying stick)
	local own = not CAB.busy
	if own and P.age > GRACE and SEEN > 1.0 then
		for i, key in ipairs(CONTROLS) do
			local ok, v = call("PAD::GET_CONTROL_NORMAL", "i32,u32->f32", 0, key)
			if ok and type(v) == "number" and math.abs(v) > PUSH then
				c.log("pilot: control " .. i .. " pushed")
				release(c, ped, "pilot_you")
				return
			end
		end
	end
	P.poll -= dt
	if P.poll > 0 then
		return
	end
	P.poll = 0.25
	local veh = P.veh
	if own then
		veh = aircraft(ped)
		if veh == nil or veh ~= P.veh then
			release(c, nil, "pilot_left")
			return
		end
	elseif not valid(P.veh) then
		CAB.stage, CAB.busy = "off", false
		release(c, nil, "pilot_left")
		return
	end
	if not read(veh) then
		return
	end
	if CAB.stage ~= "off" then
		local okcab, bad = pcall(cab_tick, c, ped)
		if not okcab then
			c.log("pilot: cabin: fault: " .. tostring(bad))
			cab_end(ped)
			CAB.busy = false
			refly(ped)
		end
		-- held, or between pilots: the flying waits. Otherwise someone has the seat
		-- (the player while the bot is made, the bot while the player walks)
		local st = CAB.stage
		if HOLD or not (st == "level" or st == "model" or st == "make" or (st == "cabin" and P.pilot ~= nil)) then
			return
		end
		if P.pilot ~= nil then
			if not valid(P.pilot) then
				P.pilot = nil
				cab_sit(c, ped, "the bot pilot is gone")
				return
			end
			-- the bot's mission is given again while the game shows none
			CAB.regive -= 0.25
			local okm, mission = call("TASK::GET_ACTIVE_VEHICLE_MISSION_TYPE", "h->i32", veh)
			if CAB.regive <= 0 and okm and mission ~= GOTO then
				CAB.regive = 2.0
				c.log("pilot: cabin: the bot's mission read " .. tostring(mission) .. ": given again")
				refly(ped)
			end
		end
	end
	local k = KIND[P.kind]
	-- the game dropped the mission (it reads none): given again, at most every two seconds
	P.watch = (P.watch or 0.0) - 0.25
	if P.watch <= 0 then
		local okw, now = call("TASK::GET_ACTIVE_VEHICLE_MISSION_TYPE", "h->i32", veh)
		if okw and now ~= GOTO and P.age > 1.0 then
			P.watch = 2.0
			c.log("pilot: the game's mission read " .. tostring(now) .. ": given again")
			refly(if P.pilot ~= nil then P.pilot else ped)
		end
	end
	P.dist = math.sqrt((P.tx - P.x) ^ 2 + (P.ty - P.y) ^ 2)
	if P.mode == "hold" then
		if P.dist < RENEW then
			fly_to(ped, ahead(P.hdg, FAR))
		end
	elseif P.mode == "marker" then
		if P.dist < k.near then
			-- over the marker: lean into a ring from where it is (centre one radius to
			-- the left), the same easy entry as "circle here"
			P.r = ring_radius()
			c.log(string.format("pilot: at the marker (%.0f m), circling at %.0f m", P.dist, P.r))
			start_circle(ped, P.x - math.cos(P.h) * P.r, P.y - math.sin(P.h) * P.r)
		end
	elseif P.mode == "circle" then
		-- how far round the aircraft has gone since the point was last moved
		P.ct += 0.25
		local gone = (ring_angle() + ring_lead() - P.ca + math.pi) % (2 * math.pi) - math.pi
		if gone >= STEP or gone < -LEAD then
			ring_chase(ped)
		end
	end
	-- a line in the log every ten seconds while it flies: what a check run reads
	P.said -= 0.25
	if P.said <= 0 then
		P.said = 10.0
		local okm, mission = call("TASK::GET_ACTIVE_VEHICLE_MISSION_TYPE", "h->i32", veh)
		c.log(string.format("pilot: %s %s at %.0f, %.0f height %.0f (asked %.0f%+.0f, %.0f above ground) heading %.0f speed %.0f to point %.0f m; game mission %s",
			P.mode, P.kind, P.x, P.y, P.z, P.alt, P.dz, P.agl, math.deg(P.h) % 360, P.v, P.dist, if okm then tostring(mission) else "?"))
	end
end

-- ------------------------------------------------------------- the screen --

local ROWS = {
	{ "hold", "pilot_m_hold" },
	{ "marker", "pilot_m_marker" },
	{ "circle", "pilot_m_circle" },
	{ "cabin", "pilot_m_cabin" },
	{ "cabin2", "pilot_m_cabin2" },
	{ "off", "pilot_m_off" },
}

local function frame(c: any, dt: number, keys: any, _info: any): (boolean, string?, number?)
	local rect, words, T = c.rect, c.words, c.T
	SEEN = 0.0
	rect(0, 0, 1, 0.045, 1, 1)
	words("tty4: pilot", 0.03, 0.008, 0.026, 5)
	words("$ pilot --status", 0.05, 0.08, 0.03, 1)
	local ped = player()
	local veh, kind = nil, nil
	if ped ~= nil then
		veh, kind = aircraft(ped)
	end
	if veh == nil and P.on and CAB.stage ~= "off" then
		veh, kind = P.veh, P.kind -- in the cabin
	end
	if veh == nil then
		words(T("pilot_none"), 0.05, 0.13, 0.03, 4)
	else
		if not P.on then
			read(veh)
		end
		words(string.format("%s  %s", kind or "?", if P.on then string.upper(T("pilot_m_" .. P.mode)) else T("pilot_manual")), 0.05, 0.13, 0.03, 3)
		words(string.format("hdg %03.0f   alt %.0f m", (360 - math.deg(P.h)) % 360, P.z), 0.05, 0.19, 0.03, 2)
		words(string.format("spd %.0f m/s   agl %.0f m", P.v, P.agl), 0.05, 0.24, 0.03, 2)
		if P.on then
			words(T("pilot_next", math.floor(P.dist)), 0.05, 0.29, 0.03, 2)
		end
	end
	words("$ pilot --mode", 0.05, 0.37, 0.03, 1)
	if keys.up == true then
		P.sel = (P.sel - 2) % #ROWS + 1
	elseif keys.down == true then
		P.sel = P.sel % #ROWS + 1
	end
	for i, row in ipairs(ROWS) do
		local y = 0.36 + i * 0.06
		local live = P.on and (P.mode == row[1] or ((row[1] == "cabin" or row[1] == "cabin2") and CAB.stage ~= "off"))
		local label = if (row[1] == "cabin" or row[1] == "cabin2") and CAB.stage ~= "off" then "pilot_m_seat" else row[2]
		if i == P.sel then
			rect(0.04, y - 0.004, 0.92, 0.05, 1, 0.22)
			words(">", 0.05, y, 0.03, 3)
		end
		words(T(label) .. (if live then "  *" else ""), 0.1, y, 0.03, if i == P.sel then 3 else 2)
	end
	if P.note ~= "" then
		words(P.note, 0.05, 0.79, 0.026, 4)
	end
	words(T("pilot_take"), 0.05, 0.86, 0.026, 2)
	words(T("pilot_back"), 0.05, 0.93, 0.026, 2)
	if keys.accept == true or keys.act == true then
		local what = ROWS[P.sel][1]
		if what == "off" then
			release(c, ped, "pilot_off")
		elseif what == "cabin" or what == "cabin2" then
			if CAB.stage ~= "off" then
				cab_sit(c, ped, "asked")
			else
				CAB.where, CAB.backm = if what == "cabin2" then "back" else "front", nil
				local err = cab_start(c, ped)
				P.note = if err ~= nil then T(err) else T("pilot_cabin_wait")
			end
		elseif CAB.stage ~= "off" then
			P.note = T("pilot_m_seat") -- the plane is held: back to the controls first
		else
			local err = engage(c, what)
			if err ~= nil then
				P.note = if string.sub(err, 1, 6) == "pilot_" then T(err) else err
			end
		end
	end
	local leave = keys.back == true or keys.left == true
	return leave, if P.on then "pilot: " .. T("pilot_m_" .. P.mode) else nil, nil
end

function M.commands(c: any): { any }
	return {
		{
			id = "pilot",
			label = "./pilot --engage",
			pick = function(_info: any): any
				P.note = ""
				return true
			end,
			frame = function(dt: number, keys: any, info: any): (boolean, string?, number?)
				return frame(c, dt, keys, info)
			end,
		},
	}
end

-- let go when the script is stopped or reloaded, so no mission is left running
function M.unload(c: any)
	if P.on then
		release(c, player(), "script stopped")
	end
end

-- for a check run: engage a mode without the phone ("hold", "marker", "circle")
function M.engage(c: any, mode: string): string?
	return engage(c, mode)
end

function M.state(): any
	return P
end

-- for a check run: the cabin without the phone (true: leave the seat, false: back to the controls)
function M.cabin(c: any, up: boolean, where: string?, metres: number?): string?
	local ped = player()
	if ped == nil then
		return "no pilot"
	end
	if up then
		if CAB.stage == "off" then
			CAB.where, CAB.backm = where or "front", metres
		end
		return cab_start(c, ped)
	end
	cab_sit(c, ped, "asked")
	return CAB.stage
end

function M.cabin_stage(): string
	return CAB.stage
end

return M
