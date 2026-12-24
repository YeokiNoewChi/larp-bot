-- Exchange amount on the HUD (Larp Bot extra, 2026-12-23): the Larp Bot's face and what Leonida
-- Exchange holds for the player (cash and open orders), as a third row under the game's own
-- BuckMe and cash. The game has no call that says whether its money is on the screen, so this
-- follows the game's own "reveal HUD" control, which fires for one frame when a tap of D-pad
-- down ends (holding it opens the wheel and never fires it). A second tap hides the money again.
-- The ring fills towards the most the exchange may hold, as the game's rings do.
-- The game stacks that corner from the top: the wanted stars, the ammo, the weapon, then the money. So the
-- row goes down by what stands above it; the heights were measured for every weapon the game would hand out.
-- Reads only; the exchange script answers "status".
local UI = require("ui_kit")
local Draw = UI.draw

local REVEAL_HUD = 0xCF8A4ECA -- joaat("INPUT_REVEAL_HUD")
local DELAY = 0.1 -- seconds from the signal until the game's money is on the screen
local SHOW = 11.1 -- and until the game takes it away
local FADE = 0.06
-- bots.png holds a white ring with 0 to 128 parts filled, drawn in the bot's colour, and the fourteen bots on
-- their dark discs; the one picked in Larp Bot is shown (its script answers "larpbot.bot"). numbers.png holds
-- digits drawn for this mod, as wide and as high as the game's money on a 2560 x 1440 screen (saved
-- at twice that size); without it the amount is drawn in the game's text font. PX turns those pixels into the kit's
-- units (1080 high). Places were measured on the game's rows: 22 a digit, 11 a comma, the third
-- row 51 under the second.
local RING, RING_W, RING_H = "exchange_hud/bots.png", 1024, 512
local PICTURE, PIC_W, PIC_H = "exchange_hud/numbers.png", 512, 64
local PX = 0.75
local CHARS = "$0123456789,"
local CELL, CELL_H, PAD, ABOVE = 32, 44, 6, 8
local DIGIT, COMMA, GLYPH = 22, 11, 19
local DIGITS_RIGHT, DIGITS_TOP = 102, 147 -- the last digit's right edge from the screen's, the digits' top
local BOT_RIGHT, BOT_TOP, BOT = 89, 138, 48
local RING_X, RING_Y, RING_CELL, RING_ROW, RINGS = 1, 1, 50, 20, 128 -- the ring with 0 to 128 parts filled
local BOTS = 139 -- the bots' places in the picture come after this one
local COLORS: { { number } } = { -- of the ring, in the app's order of bots
	{ 218, 118, 86 }, { 70, 130, 230 }, { 116, 172, 80 }, -- classic, wizard, tree
	{ 214, 44, 50 }, { 250, 206, 40 }, { 190, 228, 248 }, { 146, 98, 218 }, -- brute, flyer, yeti, shadow
	{ 255, 60, 170 }, { 34, 186, 174 }, { 208, 216, 228 }, { 60, 200, 255 }, -- glitch, diver, chrome, volt
	{ 222, 186, 112 }, { 150, 240, 60 }, { 255, 150, 130 }, -- miner, alien, cat
}
-- how far the game moves its money down, in the same 1440p pixels
local STARS, KNOWN = 56, 99 -- the stars alone; the stars and the row of what the police know
local GUN, TOOL = 126, 42 -- most weapons with ammo; most without
local MELEE, KIT = 0xD49321D4, 0xC715F939 -- the two weapon groups without ammo
local FISTS = 0x5595784F
local DOWN: { [number]: number } = {
	[0] = 0, [FISTS] = 0,
	[0xE9578D10] = 74, [0x3BB4EDF6] = 74, [0xF59F9D17] = 74, [0x573FE73A] = 74, -- brass knuckles, claw hammers
	[0xD5B28DE0] = 74, [0x92B24A47] = 74, [0xD39BACD9] = 74, [0x72E7B75C] = 74, -- cleaver, club hammer, crowbar, mallet
	[0xFB1F3128] = 74, [0x57DF654F] = 74, [0xCD41EFD4] = 74, [0x027DF103] = 74, [0x44B3E022] = 74, -- shovels, sledgehammer, spade
	[0xA120AF7B] = 74, [0xA6023444] = 74, [0xCCCA787D] = 74, -- the better binoculars, camera, fishing rod
	[0x300AEA9F] = 74, [0xB77A8708] = 74, [0x9BFBEA47] = 74, -- footballs, easter egg
	[0x0208AC5F] = 126, [0x2B14D923] = 126, [0x1D1EABBB] = 126, [0x6D3C24F6] = 126, [0x74FBF8D2] = 126, -- golf clubs
	[0x665A20B5] = 138, [0xC35C9BF1] = 138, [0x48281305] = 138, -- basketball, volleyball, disc
	[0x7B806ACE] = 190, [0x82ACE2D4] = 190, [0x517AB3F0] = 190, -- tennis racket, flash grenade, molotov
}

-- three plain weapons have no picture; the game then keeps the height of the picture before
local BARE: { [number]: boolean } = { [0xA13BCF8E] = true, [0xE33BF980] = true, [0x7F0243FE] = true }
local AMMO = 62 -- the ammo row alone
-- after a chase the wanted level is 0 again, but the stars stay up in red while the police still have the crimes on
-- record and the player is near the place; the game answers for both at once. The marks under the stars say
-- what the police know: the clothes, the face, the car. The game answers 3 for known and 1 for not, with the
-- first flag for a chase that is on and with the third for one that is over; red stars keep the marks they had.
local LAW = 0x11CA4541 -- joaat("law")
local MARKS = { "APPEARANCE", "IDENTITY", "VEHICLE" }
local MOVE = 0.3 -- seconds the game may take to move its rows: the row is not drawn then

local was = false
local down = 0 -- where the row stands now
local picture = 64 -- height of the last weapon picture
local moving = 0 -- seconds left of a move
local marks = false -- the police know something of the player
local stars_down = 0 -- how far the stars, white or red, move the money
local look_at = 0
local age: number? = nil -- seconds since the signal that brought the money up
local amount: number? = nil
local most = 0
local who = 1 -- the bot picked in Larp Bot
local t, ask_at = 0, 0

local function ask(): (number?, number)
	local ex = vise.exports
	if type(ex) ~= "table" or type(ex.call) ~= "function" then return nil, 0 end
	local ok, st = pcall(ex.call, "leonida.autopilot", "status")
	if not ok or type(st) ~= "table" or type(st.total) ~= "number" then return nil, 0 end
	return st.total, if type(st.max) == "number" then st.max else 0
end

-- the bot picked in Larp Bot; an older Larp Bot does not say, and then it is the classic one
local function picked(): number
	local ex = vise.exports
	if type(ex) ~= "table" or type(ex.call) ~= "function" then return 1 end
	local ok, n = pcall(ex.call, "larpbot.bot")
	return if ok and type(n) == "number" and COLORS[n] ~= nil then n else 1
end

local function money(v: number): string
	local s = string.reverse(tostring(math.floor(v)))
	s = string.reverse((string.gsub(s, "(%d%d%d)", "%1,")))
	return "$" .. (string.gsub(s, "^,", ""))
end

local function signal(): boolean
	local ok, r = pcall(vise.native.call, "PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, REVEAL_HUD)
	local now = ok and r == true
	local fresh = now and not was
	was = now
	return fresh
end

local function call(name: string, sig: string, ...): any
	local ok, r = pcall(vise.native.call, name, sig, ...)
	return if ok then r else nil
end

local held_buf = buffer.create(16)
local function above(): number
	local me = call("PLAYER::PLAYER_PED_ID", "->h")
	if me == nil then return down end
	buffer.writeu32(held_buf, 0, 0)
	call("WEAPON::GET_CURRENT_PED_WEAPON", "h,buf,i32,b->b", me, held_buf, 0, false)
	local w = buffer.readu32(held_buf, 0)
	local d = DOWN[w]
	if BARE[w] then
		d = AMMO + picture
	elseif d == nil then
		local g = call("WEAPON::GET_WEAPONTYPE_GROUP", "u32->u32", w)
		d = if g == MELEE or g == KIT then TOOL else GUN
	end
	if d > 0 then picture = if d % 64 == 10 or d == TOOL then d - 10 else d - AMMO end
	return d + stars_down
end

local function known(me: any, on: boolean): boolean
	for _, mark in MARKS do
		local v = call("LAW::_GET_RECOGNITION_STATE_FOR_PED_" .. mark, "h,u32,b,b,b,b->i32", me, LAW, on, false, not on, false)
		if type(v) == "number" and v > 1 then return true end
	end
	return false
end

-- the stars, five times a second; the money goes away when the screen turns black, and with the player
local function chase()
	if t < look_at then return end
	look_at = t + 0.2
	if call("CAM::IS_SCREEN_FADED_OUT", "->b") == true then age = nil end
	local me = call("PLAYER::PLAYER_PED_ID", "->h")
	if me == nil then return end
	if call("ENTITY::IS_ENTITY_DEAD", "h->b", me) == true or call("PLAYER::IS_PLAYER_BEING_ARRESTED", "h,b->b", me, true) == true then
		marks, stars_down, age = false, 0, nil
		return
	end
	local stars = call("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", me)
	if type(stars) ~= "number" then return end
	if stars > 0 then
		marks = known(me, true)
	elseif call("LAW::_HAS_ENTITY_CRIMES_FOR_FACTION", "h,u32,b->b", me, LAW, true) == true then
		marks = marks or known(me, false)
	else
		marks, stars_down = false, 0
		return
	end
	stars_down = if marks then KNOWN else STARS
end

UI.hud(function(_dt)
	local a, v = age, amount
	if a == nil or v == nil or a < DELAY or moving > 0 then return end
	local bot = Draw.picture(RING, "lx_hud_ring")
	if bot == nil then return end
	local pic = Draw.picture(PICTURE, "lx_hud_numbers")
	local tint = { 255, 255, 255, math.clamp(math.min((a - DELAY) / FADE, (SHOW - a) / FADE), 0, 1) }
	local right, words = Draw.width() / PX, money(v)
	if pic ~= nil then
		local x = right - DIGITS_RIGHT - GLYPH
		for i = #words, 2, -1 do -- back from the last digit to where the first sign stands
			x -= if string.sub(words, i - 1, i - 1) == "," then COMMA else DIGIT
		end
		for i = 1, #words do
			local ch = string.sub(words, i, i)
			local n = (string.find(CHARS, ch, 1, true) or 1) - 1
			Draw.image(pic, (x - PAD) * PX, (DIGITS_TOP + down - ABOVE) * PX, CELL * PX, CELL_H * PX, tint,
				{ n * CELL / PIC_W, 2 / PIC_H, (n + 1) * CELL / PIC_W, (2 + CELL_H) / PIC_H })
			x += if ch == "," then COMMA else DIGIT
		end
	else
		local a4 = tint[4]
		local o = { size = Draw.cap_size(20, "heavy"), face = "heavy", color = { 17, 17, 17, a4 }, capline = true, align = "right" }
		local rx, top = (right - DIGITS_RIGHT) * PX, (DIGITS_TOP + down) * PX
		for i = 0, 7 do
			local r = i * math.pi / 4
			Draw.text(words, rx + math.cos(r) * 1.5, top + math.sin(r) * 1.5, o)
		end
		o.color = { 249, 249, 249, a4 }
		Draw.text(words, rx, top, o)
	end
	-- the last part only when it is really full
	local part = if most <= 0 then 0 elseif v >= most then RINGS else math.clamp(math.ceil(v / most * RINGS), 0, RINGS - 1)
	local function badge(n: number, c: { number })
		local bx, by = RING_X + n % RING_ROW * RING_CELL, RING_Y + n // RING_ROW * RING_CELL
		Draw.image(bot, (right - BOT_RIGHT) * PX, (BOT_TOP + down) * PX, BOT * PX, BOT * PX, c,
			{ bx / RING_W, by / RING_H, (bx + BOT) / RING_W, (by + BOT) / RING_H })
	end
	badge(BOTS + who, tint)
	if part > 0 then
		local c = COLORS[who]
		badge(part, { c[1], c[2], c[3], tint[4] })
	end
end)

vise.on_tick(function(dt)
	local d = math.clamp(dt or 0, 0, 0.25)
	t += d
	if age ~= nil then
		age += d
		if age > SHOW then age = nil end
	end
	if signal() then
		local open = false
		pcall(function() open = vise.gameui.phone.is_open() == true end)
		age = if open then nil elseif age ~= nil then math.max(age, SHOW - 0.2) else 0
		ask_at = 0
	end
	chase()
	moving = math.max(0, moving - d)
	if age ~= nil then
		local to = above()
		if to ~= down and age > DELAY then moving = MOVE end
		down = to
	end
	if age ~= nil and t >= ask_at then
		ask_at = t + 1
		amount, most = ask()
		who = picked()
	end
	UI.tick(dt)
end)
vise.log("[exchange-hud] ready: D-pad down shows what the exchange holds")
