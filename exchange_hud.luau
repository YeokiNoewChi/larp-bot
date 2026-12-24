-- Exchange amount on the HUD (Larp Bot extra, 2026-12-23): the Larp Bot's face and what Leonida
-- Exchange holds for the player (cash and open orders), as a third row under the game's own
-- BuckMe and cash. The game has no call that says whether its money is on the screen, so this
-- follows the game's own "reveal HUD" control, which fires for one frame when a tap of D-pad
-- down ends (holding it opens the wheel and never fires it). A second tap hides the money again.
-- The ring fills towards the most the exchange may hold, as the game's rings do.
-- Reads only; the exchange script answers "status".
local UI = require("ui_kit")
local Draw = UI.draw

local REVEAL_HUD = 0xCF8A4ECA -- joaat("INPUT_REVEAL_HUD")
local DELAY = 0.1 -- seconds from the signal until the game's money is on the screen
local SHOW = 11.1 -- and until the game takes it away
local FADE = 0.06
-- ring.png holds the bot in a grey ring with 0 to 128 parts filled. digits.png, when it is there,
-- holds the digits at the size they have on a 2560 x 1440 screen; without it the amount is drawn
-- in the game's font, taken from the player's own install. PX turns those pixels into the kit's
-- units (1080 high). Places were measured on the game's rows: 22 a digit, 11 a comma, the third
-- row 51 under the second.
local RING, RING_W, RING_H = "exchange_hud/ring.png", 1024, 512
local PICTURE, PIC_W, PIC_H = "exchange_hud/digits.png", 512, 64
local PX = 0.75
local CHARS = "$0123456789,"
local CELL, CELL_H, PAD, ABOVE = 32, 44, 6, 8
local DIGIT, COMMA, GLYPH = 22, 11, 19
local DIGITS_RIGHT, DIGITS_TOP = 102, 147 -- the last digit's right edge from the screen's, the digits' top
local BOT_RIGHT, BOT_TOP, BOT = 89, 138, 48
local RING_X, RING_Y, RING_CELL, RING_ROW, RINGS = 1, 1, 50, 20, 128 -- the bot with 0 to 128 parts of its ring filled

local was = false
local age: number? = nil -- seconds since the signal that brought the money up
local amount: number? = nil
local most = 0
local t, ask_at = 0, 0

local function ask(): (number?, number)
	local ex = vise.exports
	if type(ex) ~= "table" or type(ex.call) ~= "function" then return nil, 0 end
	local ok, st = pcall(ex.call, "leonida.autopilot", "status")
	if not ok or type(st) ~= "table" or type(st.total) ~= "number" then return nil, 0 end
	return st.total, if type(st.max) == "number" then st.max else 0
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

UI.hud(function(_dt)
	local a, v = age, amount
	if a == nil or v == nil or a < DELAY then return end
	local bot = Draw.picture(RING, "lx_hud_ring")
	if bot == nil then return end
	local pic = Draw.picture(PICTURE, "lx_hud_digits")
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
			Draw.image(pic, (x - PAD) * PX, (DIGITS_TOP - ABOVE) * PX, CELL * PX, CELL_H * PX, tint,
				{ n * CELL / PIC_W, 2 / PIC_H, (n + 1) * CELL / PIC_W, (2 + CELL_H) / PIC_H })
			x += if ch == "," then COMMA else DIGIT
		end
	else
		local a4 = tint[4]
		local o = { size = Draw.cap_size(20, "heavy"), face = "heavy", color = { 17, 17, 17, a4 }, capline = true, align = "right" }
		local rx, top = (right - DIGITS_RIGHT) * PX, DIGITS_TOP * PX
		for i = 0, 7 do
			local r = i * math.pi / 4
			Draw.text(words, rx + math.cos(r) * 1.5, top + math.sin(r) * 1.5, o)
		end
		o.color = { 249, 249, 249, a4 }
		Draw.text(words, rx, top, o)
	end
	-- the last part only when it is really full
	local part = if most <= 0 then 0 elseif v >= most then RINGS else math.clamp(math.ceil(v / most * RINGS), 0, RINGS - 1)
	local rx, ry = RING_X + part % RING_ROW * RING_CELL, RING_Y + part // RING_ROW * RING_CELL
	Draw.image(bot, (right - BOT_RIGHT) * PX, BOT_TOP * PX, BOT * PX, BOT * PX, tint,
		{ rx / RING_W, ry / RING_H, (rx + BOT) / RING_W, (ry + BOT) / RING_H })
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
	if age ~= nil and t >= ask_at then
		ask_at = t + 1
		amount, most = ask()
	end
	UI.tick(dt)
end)
vise.log("[exchange-hud] ready: D-pad down shows what the exchange holds")
