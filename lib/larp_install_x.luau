-- lib/larp_install_x.luau  (VISE Luau module)
-- The admin jailbreak's part of the first-time install page (lib/larp_install picks it up when
-- it is there): the MODE line of the script, its warning, and the jailbroken bot that breaks
-- out of its stage and has the whole page. Optional: without this file the page offers the
-- bot and the language only.

local M = { key = "adm", var = "MODE", tag = "[jailbreak]" }

local WORDS: { [string]: { string } } = {
	-- normal, admin, warning, note
	en = { "normal", "admin jailbreak", "jailbreak lifts the bot's limits.", "150% power, timers x2. your risk." },
	pt_br = { "normal", "admin jailbreak", "o jailbreak remove os limites do bot.", "150%, timers x2. por sua conta." },
	es = { "normal", "admin jailbreak", "el jailbreak quita los limites del bot.", "150%, timers x2. bajo tu riesgo." },
	fr = { "normal", "admin jailbreak", "le jailbreak leve les limites du bot.", "150%, timers x2. a tes risques." },
	de = { "normal", "admin jailbreak", "jailbreak hebt die limits des bots auf.", "150%, timer x2. auf eigenes risiko." },
	it = { "normale", "admin jailbreak", "il jailbreak toglie i limiti del bot.", "150%, timer x2. a tuo rischio." },
}

local function words(c: any): { string }
	local code = if type(c.code) == "function" then c.code() else "en"
	return WORDS[code] or WORDS.en
end

function M.on(F: any): boolean
	return F.set.val.adm == 2
end

function M.shown(c: any, v: number): string
	return words(c)[if v == 2 then 2 else 1]
end

-- the warning under the script, lit and beating
function M.warn(c: any, S: any, x: number, ly: number, inner: number, size: number)
	local D, K, text = c.Draw, c.col, c.text
	local wd = words(c)
	local beat = 0.55 + 0.45 * math.sin(S.clock * 8)
	D.rect(x, ly, inner, size * 2.4, { K.RED[1], K.RED[2], K.RED[3], 0.12 + beat * 0.1 })
	D.rect(x, ly, size * 0.2, size * 2.4, K.RED)
	text("! " .. wd[3], x + size * 0.6, ly + size * 0.15, size * 0.8, { K.RED[1], K.RED[2], K.RED[3], 0.7 + beat * 0.3 }, nil, nil, inner - size)
	text(wd[4], x + size * 0.6, ly + size * 1.25, size * 0.78, K.ORANGE, nil, nil, inner - size)
end

-- The jailbroken bot. It will not stay on its stage: it breaks the frame and has the whole
-- page, walking where it likes and doing one thing after another, picked by chance.
-- Places are parts of the page (0..1 across, 0..1 down) for the middle of its body.
local ACTS = { "walk", "dash", "hop", "flex", "zap", "squash", "sleep", "look", "shake", "grow", "peek", "dance", "idle", "slump" }
local ACT_FOR = { walk = 9, dash = 9, hop = 1.8, flex = 2.2, zap = 1.6, squash = 1.6, sleep = 2.8, look = 2.2, shake = 1.2, grow = 1.8, peek = 2.4, dance = 2.6, idle = 1.8, slump = 1.6, out = 0.9 }

local function jail_next(j: any)
	local act = ACTS[math.random(1, #ACTS)]
	if act == j.act then
		act = "walk"
	end
	j.act, j.t, j.dur = act, 0.0, ACT_FOR[act]
	if act == "walk" or act == "dash" then
		j.tx, j.ty = 0.12 + math.random() * 0.76, 0.14 + math.random() * 0.62
	elseif act == "peek" then
		j.tx, j.ty = if math.random() < 0.5 then -0.03 else 1.03, 0.2 + math.random() * 0.5
	end
end

function M.tick(S: any, dt: number)
	local j = S.j
	if j == nil then
		j = { x = 0.5, y = 0.2, tx = 0.5, ty = 0.2, act = "out", t = 0.0, dur = ACT_FOR.out, dir = 1 }
		S.j = j
	end
	j.t += dt
	if j.act == "walk" or j.act == "dash" or j.act == "peek" then
		local dx, dy = j.tx - j.x, j.ty - j.y
		local d = math.sqrt(dx * dx + dy * dy)
		local step = (if j.act == "dash" then 0.85 elseif j.act == "peek" then 0.5 else 0.22) * dt
		if d > 0.001 then
			j.dir = if dx < 0 then -1 else 1
		end
		if d <= step then
			j.x, j.y = j.tx, j.ty
			if j.act ~= "peek" then
				j.t = j.dur -- there: on to the next thing
			end
		else
			j.x, j.y = j.x + dx / d * step, j.y + dy / d * step
		end
	end
	if j.t >= j.dur then
		if j.act == "peek" then
			-- back onto the page first
			j.act, j.t, j.dur, j.tx = "walk", 0.0, ACT_FOR.walk, 0.2 + math.random() * 0.6
		else
			jail_next(j)
		end
	end
end

function M.draw(c: any, S: any, x: number, y: number, w: number, h: number)
	local j = S.j
	if j == nil then
		return
	end
	local D, F, K, text = c.Draw, c.F, c.col, c.text
	local u = h * 0.0105
	local P = F.pose_new()
	P.limbs = true
	P.walk = false
	local act, k = j.act, j.t
	local cx, cy = x + w * j.x, y + h * j.y
	if act == "out" then
		-- it comes out through the frame: a start, and the pieces go flying
		P.arms, P.eyes, P.mouth = 1, "angry", 1
		P.sc = 1 + 0.5 * F.tri(k / j.dur)
		for i = 1, 6 do
			local a = i * 1.05
			local r = k * h * 0.22
			D.rect(cx + math.cos(a) * r, cy + math.sin(a) * r + k * k * h * 0.12, u * 1.2, u * 0.5, { K.TERM[1], K.TERM[2], K.TERM[3], 1 - k / j.dur })
		end
	elseif act == "walk" then
		P.walk, P.eyes = true, if j.dir < 0 then "left" else "right"
	elseif act == "dash" then
		P.walk, P.eyes, P.arms = true, "angry", -1
		for i = 1, 3 do
			D.rect(cx - j.dir * u * (4 + i * 2.2), cy + u * (i - 2) * 1.2, u * 1.6, u * 0.35, { K.PINK[1], K.PINK[2], K.PINK[3], 0.7 - i * 0.18 })
		end
	elseif act == "hop" then
		P.oy, P.arms, P.eyes = F.hop(k, 0.45, 3.2), 1, "happy"
	elseif act == "flex" then
		P.arms, P.eyes, P.mouth = (if math.floor(k * 3) % 2 == 0 then 1 else 2), "angry", 0.8
		P.sc = 1.15 + 0.12 * math.sin(k * 9)
	elseif act == "zap" then
		P.arms, P.eyes, P.mouth = 1, "wide", 0.5
		F.draw_bolt(cx - u * 1.5, cy - u * 13, u * 5)
	elseif act == "squash" then
		P.sq, P.eyes = 0.75 + 0.45 * math.abs(math.sin(k * 6)), "wide"
	elseif act == "sleep" then
		P.eyes, P.sq, P.arms = "sleepy", 0.9, -1
		local zf = (k * 0.6) % 1
		text("z", cx + u * 4 + zf * u * 2, cy - u * (4 + zf * 5), u * (2 + zf * 1.5), { K.CYAN[1], K.CYAN[2], K.CYAN[3], 1 - zf })
	elseif act == "look" then
		P.eyes = ({ "left", "up", "right", "down" })[math.floor(k * 2.2) % 4 + 1]
	elseif act == "shake" then
		P.ox, P.eyes, P.mouth = math.sin(k * 42) * 0.45, "angry", 1
	elseif act == "grow" then
		P.sc, P.eyes = 1 + 0.9 * F.tri(k / j.dur), "wide"
	elseif act == "peek" then
		P.walk, P.eyes = true, if j.x < 0.5 then "right" else "left"
	elseif act == "dance" then
		P.arms, P.eyes = (if math.floor(k * 4) % 2 == 0 then 2 else 3), "happy"
		P.oy, P.ox = F.hop(k, 0.3, 1.2), math.sin(k * 8) * 0.8
	elseif act == "slump" then
		P.arms, P.eyes, P.sq = -1, "down", 0.92
	else -- idle: it breathes, and blinks when it likes
		P.sq = 1 + 0.04 * math.sin(k * 4)
	end
	F.draw_mascot(cx - u * 3.5, cy - u * 2.6, u, P, nil)
end

return M
