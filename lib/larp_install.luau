-- lib/larp_install.luau  (VISE Luau module)
-- Larp Bot's first-time install screen: shown once, the first time the app
-- is opened. It asks for the bot, the language and (where the build has
-- that setting) the mode, then plays an install whose steps are the app's
-- real preloads, so the first start-up after it has nothing left to fetch.
--
-- The app hands over a table `c` once:
--   c.Draw, c.text, c.T, c.F          the kit's drawing, the app's text call, the catalog and the app's table
--   c.col                             colours: BG TERM DIM CYAN PINK INK WHITE GREEN ORANGE RED
--   c.net, c.codes                    the phone's signal ({ bars, name }) and the catalog's language codes
--   c.pic_install                     the install picture ({ key, name }) or nil
-- and calls M.tick(c, dt, hit) then M.draw(c, x, y, w, h) each frame.
-- M.tick returns nil while it runs, "back" to close the app, "done" when installed.

local M = {}

local GROW_SECONDS = 60.0 -- on the page this long, the bot has grown up and takes the display
local TAKE_SECONDS = 3.2
local STEP_SECONDS = 0.62
local DONE_SECONDS = 1.1
local RING = 12

local S = {
	stage = "pick", -- pick, take, inst, done
	sel = 1,
	t = 0.0, -- seconds on the page
	st = 0.0, -- seconds in the stage
	step = 0,
	ran = 0,
	changed = -9.0,
	clock = 0.0,
	rows = nil :: any,
	log = nil :: any, -- the install's shell log
	pre = 0, -- preload jobs done
	pre_log = nil :: any,
	flip_at = -9.0, -- when the bot was last changed, and which way
	flip_dir = 1,
	hex = nil :: any,
	auto = false,
}

local log_step: any = nil -- set further down, with the install's drawing

-- An optional extension of this page: lib/larp_install_x, its own file and not part of this
-- mod. Where it is there it adds a third line to the script (a "mode"), with its own words,
-- its own warning under the script and its own drawing over the page. Without it the page
-- asks for the bot and the language only.
local okx, xmod = pcall(require, "larp_install_x")
local X: any = if okx and type(xmod) == "table" then xmod else nil

local function find(F: any, key: string): any
	for _, st in ipairs(F.SET) do
		if st.key == key then
			return st
		end
	end
	return nil
end

-- the rows of the page, made once: a setting each, then the button
local function rows(c: any): { any }
	if S.rows == nil then
		local F = c.F
		local r = {}
		-- ("sm": the simple look, where lib/larp_simple is installed)
		for _, key in ipairs({ "skin", "lang", "sm", if X then X.key else "" }) do
			local st = find(F, key)
			if st ~= nil and F.set.val[key] ~= nil and (key ~= "sm" or type(F.SM) == "table") then
				table.insert(r, { key = key, st = st })
			end
		end
		table.insert(r, { key = "go" })
		S.rows = r
	end
	return S.rows
end

local function count(names: { any }): number
	local n = 0
	for i = 1, 16 do
		if names[i] == nil then
			break
		end
		n = i
	end
	return math.max(1, n)
end

-- is the extension's mode the one chosen?
local function ext_on(c: any): boolean
	return X ~= nil and X.on(c.F) == true
end

-- what a row shows for its choice
local function shown(c: any, row: any): string
	local F, T = c.F, c.T
	local v = F.set.val[row.key] or 1
	if X and row.key == X.key then
		return X.shown(c, v)
	elseif row.key == "sm" then
		return if v == 2 then "simple" else "console"
	end
	return tostring(row.st.names[v] or row.st.names[1])
end

local function label(c: any, row: any): string
	local T = c.T
	return if row.key == "skin" then T("inst_row_bot") else T("inst_row_lang")
end

-- The install's steps. Each one does a piece of the app's real loading, once,
-- as its line comes up: by the end the language, the pictures and the add-on's
-- link are all in, and the start-up after it only has its own show to play.
local STEPS: { { any } } = {
	{ "inst_step_unpack", function(c: any)
		c.F.res_refresh()
	end },
	{ "inst_step_lang", function(c: any)
		c.F.apply_lang()
	end },
	{ "inst_step_pics", function(c: any)
		c.F.tile_key()
	end },
	{ "inst_step_addon", function(c: any)
		c.F.ram_poll()
	end },
	{ "inst_step_boot", function(c: any)
		c.F.brute_refresh()
	end },
	{ "inst_step_finish", function(c: any)
		for _, row in ipairs(rows(c)) do
			if row.st ~= nil then
				pcall(vise.storage.set, "set_" .. row.key, c.F.set.val[row.key])
			end
		end
	end },
}

-- What is fetched while the page is up, a job every four tenths of a second once the editor
-- is open, each one named in the page's shell as it lands. The button to run the installation
-- stays locked until the list is through, so the install itself has nothing left to wait for.
local PRE_EVERY = 0.4
local PRE: { { any } } = {}
local function pre_list(c: any): { { any } }
	if #PRE == 0 then
		local F = c.F
		table.insert(PRE, { "lib/larp_lang.luau", function() end })
		local st = find(F, "lang")
		for i = 1, (if st then count(st.names) else 0) do
			local code = c.codes and c.codes[i]
			if code ~= nil then
				table.insert(PRE, { "lib/larp_lang_" .. code .. ".luau", function()
					require("larp_lang_" .. code)
				end })
			end
		end
		table.insert(PRE, { "tracker_hack/icon_install.png", function()
			F.tile_key()
		end })
		table.insert(PRE, { "larp_ram_addon.luau", function()
			F.ram_poll()
		end })
		table.insert(PRE, { "ask/places.db", function()
			F.ask_list()
		end })
		table.insert(PRE, { "boot/brute.sh", function()
			F.brute_refresh()
		end })
		table.insert(PRE, { "boot/shell.rc", function()
			F.res_refresh()
		end })
	end
	return PRE
end

local function ready(c: any): boolean
	return S.pre >= #pre_list(c)
end

function M.reset()
	S.stage, S.sel, S.t, S.st, S.step, S.ran, S.auto = "pick", 1, 0.0, 0.0, 0, 0, false
	S.log, S.hex, S.feed = nil, nil, nil
	S.pre, S.pre_log, S.preset, S.j = 0, nil, false, nil
end

-- Reinstall: everything kept between sessions goes back to new - the hacks counted, the shop
-- services (the bot's growth), the day's processor and memory, every setting - whatever is
-- running is stopped, and the page is ready to come up again. What the app has learned about
-- the pad and the phone (R1, the stock app's id, the hint style) is kept: that is not progress.
function M.wipe(F: any)
	for _, k in ipairs({ "kills", "fails", "shop_visits", "res_day", "brute_day", "auto_day", "flood_day", "set_inst" }) do
		pcall(vise.storage.set, k, 0)
	end
	pcall(vise.storage.set, "cpu", 100)
	pcall(vise.storage.set, "ram", 100)
	for _, st in ipairs(F.SET) do
		F.set.val[st.key] = st.first
		if st.key ~= "re" then
			pcall(vise.storage.set, "set_" .. st.key, st.first)
		end
	end
	F.visits, F.auto_day = F.GROW_TEST or 0, 0
	if F.lx.on then
		pcall(F.lx_call, "off")
	end
	if F.dark.left > 0 then
		pcall(F.dark_end)
	end
	F.cam.left, F.cam.cool, F.dark.cool = 0.0, 0.0, 0.0
	F.set.sel, F.set.top = 1, 1
	pcall(F.apply_lang)
	pcall(F.ram_poll)
	pcall(F.brute_refresh)
	F.inst_ok, F.tile_dirty = false, true
	M.reset()
end

function M.tick(c: any, dt: number, hit: any): string?
	local F = c.F
	S.clock += dt
	S.st += dt
	local r = rows(c)
	if not S.preset then
		-- a new install starts from the plain choices: the classic bot, English, the normal mode
		S.preset = true
		local was = F.set.val.lang
		for _, row in ipairs(r) do
			if row.st ~= nil then
				F.set.val[row.key] = 1
			end
		end
		if was ~= 1 then
			F.apply_lang()
			F.ram_poll()
		end
	end
	if S.stage == "pick" and S.t >= 2.4 then
		if ext_on(c) then
			X.tick(S, dt)
		else
			S.j = nil
		end
		-- the preload: a job each time its moment comes
		local list = pre_list(c)
		local due = math.min(#list, math.floor((S.t - 2.4) / PRE_EVERY))
		while S.pre < due do
			S.pre += 1
			local ok, err = pcall(list[S.pre][2])
			S.pre_log = S.pre_log or {}
			table.insert(S.pre_log, { list[S.pre][1], ok })
			if not ok then
				vise.log("[tracker-hack] install preload " .. list[S.pre][1] .. ": " .. tostring(err))
			end
		end
	end
	if S.stage == "pick" then
		S.t += dt
		if hit.back then
			return "back"
		elseif S.t < 2.4 then
			-- the session is still being typed: a press brings the editor up at once
			if hit.up or hit.down or hit.left or hit.right or hit.accept or hit.act then
				S.t = 2.4 + 0.5
			end
		elseif hit.up or hit.down then
			-- the run button is not to be reached until the preload is through
			local last = if ready(c) then #r else #r - 1
			if hit.up then
				S.sel = if S.sel > 1 then S.sel - 1 else last
			else
				S.sel = if S.sel < last then S.sel + 1 else 1
			end
		elseif (hit.left or hit.right or hit.accept or hit.act) and S.clock - S.changed >= 0.25 then
			S.changed = S.clock
			local row = r[S.sel]
			if row.key == "go" then
				if not hit.left and not hit.right and ready(c) then
					S.stage, S.st, S.step, S.ran = "inst", 0.0, 0, 0
				end
			else
				local n = count(row.st.names)
				local v = F.set.val[row.key] or 1
				if hit.left then
					v = if v > 1 then v - 1 else n
				else
					v = if v < n then v + 1 else 1
				end
				F.set.val[row.key] = v
				if row.key == "skin" then
					S.flip_at, S.flip_dir = S.clock, if hit.left then -1 else 1
				end
				if row.key == "lang" then
					F.apply_lang()
					F.ram_poll()
				end
			end
		end
		if S.stage == "pick" and S.t >= GROW_SECONDS and ready(c) then
			S.stage, S.st, S.auto = "take", 0.0, true
		end
	elseif S.stage == "take" then
		if S.st >= TAKE_SECONDS then
			S.stage, S.st, S.step, S.ran = "inst", 0.0, 0, 0
		end
	elseif S.stage == "inst" then
		S.step = math.min(#STEPS, math.floor(S.st / STEP_SECONDS) + 1)
		while S.ran < S.step do
			S.ran += 1
			pcall(log_step, c, S.ran)
			local ok, err = pcall(STEPS[S.ran][2], c)
			if not ok then
				vise.log("[tracker-hack] install step " .. S.ran .. " faulted: " .. tostring(err))
			end
		end
		if S.st >= #STEPS * STEP_SECONDS then
			S.stage, S.st = "done", 0.0
		end
	elseif S.stage == "done" then
		if S.st >= DONE_SECONDS then
			return "done"
		end
	end
	return nil
end

-- The app draws a bot from the top of its body: 7 units wide, 4.4 tall, its legs under that.
-- These place one by its middle instead.
local function bot(c: any, cx: number, cy: number, h: number, g: number, scale: number)
	local F = c.F
	local P = F.pose_new()
	P.leaf = g > 0.2
	P.limbs = g > 0.55
	P.oy = F.hop(S.clock, 0.9, 0.35 + g * 0.6)
	local u = h * (0.0055 + 0.0085 * g) * scale
	F.draw_mascot(cx - u * 3.5, cy - u * 2.6, u, P, nil)
end

-- the bot on show while it is being chosen, in its own colours: it hops, paces, looks about,
-- lifts its arms now and then, and slides in from the side it was flipped from
local SHOW_EYES = { "auto", "left", "auto", "right", "happy", "auto", "up", "wide" }
local function show_bot(c: any, cx: number, cy: number, u: number, span: number)
	local F = c.F
	local P = F.pose_new()
	local g = math.clamp(S.t / GROW_SECONDS, 0, 1)
	local beat = math.floor(S.clock / 1.6)
	P.limbs = g > 0.15
	P.eyes = SHOW_EYES[beat % #SHOW_EYES + 1]
	P.arms = if beat % 5 == 3 then 1 elseif beat % 5 == 1 then 2 else 0
	P.mouth = if beat % 5 == 3 then 0.7 else nil
	P.oy = F.hop(S.clock, 0.8, 0.5 + g * 0.5)
	P.ox = math.sin(S.clock * 0.9) * 1.4
	local f = math.clamp((S.clock - S.flip_at) / 0.28, 0, 1)
	local e = 1 - (1 - f) * (1 - f)
	P.a = e
	F.draw_mascot(cx - u * 3.5 + (1 - e) * span * 0.4 * S.flip_dir, cy - u * 2.6, u, P, nil)
end

local function bar(c: any, x: number, y: number, w: number, hgt: number, p: number, col: any)
	local D = c.Draw
	D.rect(x, y, w, hgt, { col[1], col[2], col[3], 0.22 })
	D.rect(x, y, w * math.clamp(p, 0, 1), hgt, col)
end

-- a shell line, typed out from the moment `at` (seconds into the stage); true once it is whole
local function typed(c: any, s: string, at: number, x: number, y: number, size: number, col: any, max_w: number): boolean
	local n = math.floor((S.t - at) * 46)
	if n <= 0 then
		return false
	end
	c.text(string.sub(s, 1, math.min(n, #s)), x, y, size, col, nil, nil, max_w)
	return n >= #s
end

-- the head of the session: what was typed to get here. `at` is when each line starts.
local HEAD: { { any } } = {
	{ 0.0, "$ ssh root@phone -p 2222", "TERM" },
	{ 0.7, "$ ./install larpbot.pkg --setup", "TERM" },
	{ 1.5, "$ nano setup.sh && ./preload --all", "TERM" },
}
local EDIT_AT = 2.4 -- the script opens in its editor
local VARS = { skin = "BOT", lang = "LANG", sm = "UI" }

-- the status line under the title bar: the phone's signal as bars, the network, the link's rate
local function status(c: any, x: number, y: number, w: number, size: number)
	local D, K, text, F = c.Draw, c.col, c.text, c.F
	local net = c.net or {}
	local bars = net.bars or 0
	local bw = size * 0.26
	for i = 1, 4 do
		local bh = size * (0.25 + i * 0.19)
		D.rect(x + (i - 1) * bw * 1.5, y + size - bh, bw, bh, if i <= bars then K.TERM else { K.TERM[1], K.TERM[2], K.TERM[3], 0.2 })
	end
	local gen = tostring(F.NET_GEN[bars] or "LTE")
	text(gen .. "  " .. string.lower(tostring(net.name or "")), x + bw * 7, y + size * 0.05, size * 0.82, K.TERM, nil, nil, w * 0.55)
	-- the link: a lamp that beats, and a rate that wanders
	local beat = (S.clock * 1.5) % 1
	D.rect(x + w - size * 0.5, y + size * 0.3, size * 0.42, size * 0.42, { K.GREEN[1], K.GREEN[2], K.GREEN[3], 1 - beat * 0.8 })
end

-- The game draws at most 360 pieces a frame for all scripts, and every letter is one. So the
-- page is spare with its words: about 300 pieces with everything up.
local function draw_pick(c: any, x: number, y: number, w: number, h: number)
	local D, T, F, K, text = c.Draw, c.T, c.F, c.col, c.text
	local pad = w * 0.045
	local size = h * 0.026
	local inner = w - pad * 2
	local ly = y + F.win_bar(x, y, w, size * 0.95, "root@phone") + size * 0.5
	status(c, x + pad, ly, inner, size)
	ly += size * 1.5
	D.rect(x + pad, ly, inner, 1.5, { K.TERM[1], K.TERM[2], K.TERM[3], 0.3 })
	ly += size * 0.45
	if S.t < EDIT_AT then
		-- the session being typed
		for _, hd in ipairs(HEAD) do
			typed(c, hd[2], hd[1], x + pad, ly, size * 0.9, K[hd[3]], inner)
			ly += size * 1.3
		end
		if (S.clock * 2) % 1 < 0.5 then
			D.rect(x + pad, ly + size * 0.15, size * 0.55, size * 0.9, K.TERM)
		end
		return
	end
	local r = rows(c)
	local g = math.clamp(S.t / GROW_SECONDS, 0, 1)
	local is_ext = ext_on(c)
	local on_bot = r[S.sel] ~= nil and r[S.sel].key == "skin"
	-- the stage: the bot itself, large, between the arrows, to be chosen by its look
	local sh = h * 0.25
	local sy = ly
	local edge = if is_ext then K.RED else K.TERM
	D.rect(x + pad, sy, inner, sh, { edge[1], edge[2], edge[3], if on_bot then 0.1 else 0.055 })
	for _, e in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do -- its corner marks
		D.rect(x + pad + e[1] * (inner - size), sy + e[2] * (sh - 1.5), size, 1.5, edge)
		D.rect(x + pad + e[1] * (inner - 1.5), sy + e[2] * (sh - size), 1.5, size, edge)
	end
	local cx = x + w * 0.5
	local mid = sy + sh * 0.5
	local bu = h * (0.0105 + 0.004 * g)
	local skin = find(F, "skin")
	local nb = if skin then count(skin.names) else 1
	local cur = F.set.val.skin or 1
	if not is_ext then -- (the extension draws the bot itself, where it likes)
		D.rect(cx - bu * 6, mid + bu * 3.6, bu * 12, 1.5, { K.TERM[1], K.TERM[2], K.TERM[3], 0.35 }) -- the floor under it
		show_bot(c, cx, mid, bu, inner)
	end
	if on_bot then
		local a = 0.5 + 0.5 * math.sin(S.clock * 7)
		text("<", cx - bu * 10, mid - size * 0.95, size * 1.9, { K.CYAN[1], K.CYAN[2], K.CYAN[3], a }, nil, "center")
		text(">", cx + bu * 10, mid - size * 0.95, size * 1.9, { K.CYAN[1], K.CYAN[2], K.CYAN[3], a }, nil, "center")
	end
	local dw = size * 0.55
	for i = 1, nb do
		D.rect(cx - nb * dw + (i - 1) * dw * 2 + dw * 0.5, sy + sh - size * 0.7, dw, dw * 0.45, if i == cur then K.CYAN else { K.TERM[1], K.TERM[2], K.TERM[3], 0.3 })
	end
	text(string.format("%d/%d", cur, nb), x + pad + size * 0.5, sy + size * 0.3, size * 0.8, K.DIM)
	ly = sy + sh + size * 0.5
	-- the editor: a bar with the file's name, the script with its line numbers, the picked line lit
	local bh = size * 1.25
	local top = ly
	D.rect(x + pad * 0.5, ly, w - pad, bh, { K.TERM[1], K.TERM[2], K.TERM[3], 0.85 })
	text("nano setup.sh", x + pad, ly + bh * 0.14, size * 0.8, K.INK)
	ly += bh + size * 0.4
	local num = size * 1.5
	for i, row in ipairs(r) do
		if row.key == "go" or S.t - EDIT_AT < i * 0.12 then
			break -- the lines come up one after another; the button is not part of the script
		end
		local on = i == S.sel
		text(tostring(i), x + pad + num * 0.62, ly, size * 0.8, { K.DIM[1], K.DIM[2], K.DIM[3], 0.6 }, nil, "right")
		if on then
			D.rect(x + pad + num - size * 0.3, ly - size * 0.12, inner - num + size * 0.3, size * 1.3, { K.TERM[1], K.TERM[2], K.TERM[3], 0.2 })
			D.rect(x + pad + num - size * 0.3, ly - size * 0.12, size * 0.14, size * 1.3, K.TERM)
		end
		local head = (VARS[row.key] or (X and X.var) or "X") .. "="
		text(head, x + pad + num, ly, size, if on then K.WHITE else K.TERM)
		local hot = is_ext and row.key == X.key
		text('"' .. shown(c, row) .. '"', x + pad + num + D.measure(head, size), ly, size, if hot then K.RED elseif on then K.CYAN else K.ORANGE, nil, nil, inner * 0.6)
		if on then
			local a = 0.55 + 0.45 * math.sin(S.clock * 7)
			text("<>", x + w - pad - size * 0.4, ly, size, { K.CYAN[1], K.CYAN[2], K.CYAN[3], a }, nil, "right")
		end
		ly += size * 1.42
	end
	-- under the script: a line about the plain install, or the extension's own warning
	if is_ext then
		X.warn(c, S, x + pad, ly, inner, size)
	else
		text("# " .. T("inst_note_normal"), x + pad, ly + size * 0.15, size * 0.8, K.DIM, nil, nil, inner)
	end
	local eb = ly + size * 2.65
	D.rect(x + pad * 0.5, top, 1.5, eb - top, { K.TERM[1], K.TERM[2], K.TERM[3], 0.5 })
	D.rect(x + w - pad * 0.5 - 1.5, top, 1.5, eb - top, { K.TERM[1], K.TERM[2], K.TERM[3], 0.5 })
	D.rect(x + pad * 0.5, eb, w - pad, 1.5, { K.TERM[1], K.TERM[2], K.TERM[3], 0.5 })
	-- the shell under the editor: the preload, the file that has just landed, a bar for all of them
	local hint_y = y + h - size * 1.4
	local btn_h = size * 2.1
	local btn_y = hint_y - btn_h - size * 0.8
	local list = pre_list(c)
	local ok_all = ready(c)
	local py = eb + size * 0.6
	text(string.format("$ ./preload %d/%d", S.pre, #list), x + pad, py, size * 0.8, K.TERM)
	bar(c, x + pad + inner * 0.55, py + size * 0.3, inner * 0.45, size * 0.35, S.pre / #list, K.TERM)
	py += size * 1.25
	local log = S.pre_log or {}
	if #log > 0 then
		local l = log[#log]
		text(if l[2] then "ok" else "!!", x + pad, py, size * 0.8, if l[2] then K.GREEN else K.RED)
		text(l[1], x + pad + size * 1.6, py, size * 0.8, K.DIM, nil, nil, inner - size * 1.6)
	end
	-- the button, apart from the script: locked while the preload runs, blinking once it is the one picked
	local on_go = r[S.sel] ~= nil and r[S.sel].key == "go"
	local main = K.GREEN
	if not ok_all then
		D.rect(x + pad, btn_y, inner, btn_h, { K.DIM[1], K.DIM[2], K.DIM[3], 0.14 })
		D.rect(x + pad, btn_y, inner * S.pre / #list, btn_h, { K.DIM[1], K.DIM[2], K.DIM[3], 0.2 })
		text(T("inst_wait"), x + w * 0.5, btn_y + btn_h * 0.24, size, { K.DIM[1], K.DIM[2], K.DIM[3], 0.8 }, nil, "center", inner)
	else
		local lit = on_go and (S.clock * 2.6) % 1 < 0.55
		D.rect(x + pad, btn_y, inner, btn_h, { main[1], main[2], main[3], if lit then 1 elseif on_go then 0.25 else 0.5 })
		D.rect(x + pad, btn_y, inner, 2, main)
		D.rect(x + pad, btn_y + btn_h - 2, inner, 2, main)
		text(T("inst_go"), x + w * 0.5, btn_y + btn_h * 0.22, size * 1.1, if lit then K.INK else K.WHITE, nil, "center", inner)
	end
	F.hint(x + pad, hint_y, size * 0.62, { "btn_dpad_right", T("hint_change"), T("hint_pick"), "btn_b", T("hint_back") }, K.DIM)
	-- last, over everything: whatever the extension draws
	if is_ext then
		X.draw(c, S, x, y, w, h)
	end
end

local function draw_take(c: any, x: number, y: number, w: number, h: number)
	local T, K, text = c.T, c.col, c.text
	local p = math.clamp(S.st / TAKE_SECONDS, 0, 1)
	local e = p * p * (3 - 2 * p)
	-- it steps up and fills the display
	bot(c, x + w * 0.5, y + h * 0.45, h, 1, 1 + e * 4.2)
	if p > 0.25 then
		local line = T("inst_take")
		local n = math.floor((p - 0.25) / 0.5 * #line)
		text(string.sub(line, 1, math.clamp(n, 0, #line)), x + w * 0.5, y + h * 0.88, h * 0.03, K.WHITE, nil, "center", w * 0.9)
	end
end

-- what the install types for each step, in the shell's own words
local CMDS = { "tar -xzf larpbot.pkg -C /opt", "locale-gen --pack %s", "fetch ./pics/*.png --cache", "insmod ram_addon.ko", "chmod +x boot/*.sh", "sync && ./larpbot --first-run" }

-- the log grows as the steps run: the command, what it printed, then the step's own line
log_step = function(c: any, i: number)
	local F = c.F
	S.log = S.log or {}
	local cmd = if i == 2 then string.format(CMDS[i], shown(c, { key = "lang", st = find(F, "lang") })) else CMDS[i]
	table.insert(S.log, { "$ " .. cmd, "TERM", S.st })
	for k = 1, 2 do
		table.insert(S.log, { string.format("  0x%s %s %s", F.hx(4), F.hx(4), if k == 1 then "write" else "verify"), "DIM", S.st + k * 0.12 })
	end
	table.insert(S.log, { i, "GREEN", S.st + STEP_SECONDS * 0.8 })
end

local function draw_inst(c: any, x: number, y: number, w: number, h: number)
	local D, T, F, K, text = c.Draw, c.T, c.F, c.col, c.text
	local pad = w * 0.05
	local size = h * 0.026
	local inner = w - pad * 2
	local total = #STEPS * STEP_SECONDS
	local done = S.stage == "done"
	local p = if done then 1 else math.clamp(S.st / total, 0, 1)
	local main = if done then K.GREEN elseif ext_on(c) then K.PINK else K.TERM
	local ly = y + F.win_bar(x, y, w, size * 0.95, "root@phone") + size * 0.9
	-- the head: the ring going round, the count beside it, the bar under both
	local rad = h * 0.045
	local cx, cy = x + pad + rad + size * 0.2, ly + rad + size * 0.2
	local m = h * 0.009
	local head = (S.clock * 1.4) % 1 * RING
	for i = 0, RING - 1 do
		local a = i / RING * math.pi * 2 - math.pi / 2
		local behind = (head - i) % RING
		local lit = if done then 1 elseif i / RING <= p then 0.55 + 0.45 * math.max(0, 1 - behind / 4) else 0.16 + 0.5 * math.max(0, 1 - behind / 3)
		D.rect(cx + math.cos(a) * rad - m / 2, cy + math.sin(a) * rad - m / 2, m, m, { main[1], main[2], main[3], lit })
	end
	if done then
		bot(c, cx, cy, h, 1, 0.34)
	else
		-- the arrow falling into its tray, in the ring
		local drop = (S.clock * 1.6) % 1
		local s = rad * 0.62
		local ay = cy - s * 0.75 + drop * s * 0.4
		D.rect(cx - s * 0.14, ay, s * 0.28, s * 0.7, main)
		D.rect(cx - s * 0.4, ay + s * 0.6, s * 0.8, s * 0.16, main)
		D.rect(cx - s * 0.22, ay + s * 0.76, s * 0.44, s * 0.14, main)
		D.rect(cx - s * 0.55, cy + s * 0.75, s * 1.1, s * 0.12, K.CYAN)
	end
	local tx = cx + rad + size * 1.2
	text(if done then T("inst_done") else T("inst_busy", math.floor(p * 100)), tx, cy - size * 1.3, size * 1.35, if done then K.GREEN else K.WHITE, nil, nil, x + w - pad - tx)
	text(if ext_on(c) then X.tag else "[stock]", tx, cy + size * 0.5, size * 0.8, K.DIM, nil, nil, x + w - pad - tx)
	ly = cy + rad + size * 1.2
	bar(c, x + pad, ly, inner, size * 0.55, p, main)
	ly += size * 1.5
	-- the log, the newest lines kept in view
	local log = S.log or {}
	local bottom = y + h - size * 3.4
	local fit = math.min(6, math.max(4, math.floor((bottom - ly) / (size * 1.32))))
	local shown_n = 0
	for _, l in ipairs(log) do
		if S.st >= l[3] or done then
			shown_n += 1
		end
	end
	local first = math.max(1, shown_n - fit + 1)
	local seen = 0
	for _, l in ipairs(log) do
		if S.st >= l[3] or done then
			seen += 1
			if seen >= first then
				if type(l[1]) == "number" then
					text("[ ok ]", x + pad, ly, size * 0.9, K.GREEN)
					text(T(STEPS[l[1]][1]), x + pad + size * 3.6, ly, size * 0.9, K.WHITE, nil, nil, inner - size * 3.6)
				elseif l[2] == "TERM" and not done then
					local n = math.floor((S.st - l[3]) * 60)
					text(string.sub(l[1], 1, math.clamp(n, 1, #l[1])), x + pad, ly, size * 0.9, K.TERM, nil, nil, inner)
				else
					text(l[1], x + pad, ly, size * 0.9, K[l[2]], nil, nil, inner)
				end
				ly += size * 1.32
			end
		end
	end
	if done then
		text("$ ./larpbot", x + pad, ly + size * 0.3, size, K.GREEN)
	end
	if (S.clock * 2) % 1 < 0.5 then
		D.rect(x + pad + (if done then size * 6.4 else 0), ly + size * (if done then 0.45 else 0.15), size * 0.55, size * 0.9, main)
	end
	if S.auto and not done then
		text("# " .. T("inst_auto"), x + pad, y + h - size * 1.9, size * 0.8, K.ORANGE, nil, nil, inner)
	end
end

function M.draw(c: any, x: number, y: number, w: number, h: number)
	c.Draw.rect(x, y, w, h, c.col.BG)
	if S.stage == "pick" then
		draw_pick(c, x, y, w, h)
	elseif S.stage == "take" then
		draw_take(c, x, y, w, h)
	else
		draw_inst(c, x, y, w, h)
	end
end

return M
