-- lib/larp_simple.luau  (VISE Luau module; Larp Bot 1.7.0, script v126)
-- The simple look of Larp Bot, for ./config > "simple mode" (and the UI line of
-- the first-time install):
--   * the menu is a page of square tiles, three across, each with a small icon
--     and a short name; under them the picked tile's title and one line on
--     what it does. The bot stands at the top with the processor and memory.
--   * no hack has a game. Where the console look starts a game, a shell run
--     plays instead ("initializing"), for a set time, and then the hack goes
--     through as if the game had been won. Backing out of it counts as a fail,
--     as leaving a game does.
-- Everything else is as it was: what a hack costs, how long its effect lasts,
-- the reformat's five minutes, the tech shops, the lock after two fails.
--
-- The app calls:
--   M.nav(hit, selected, n) -> selected      the D-pad on the page of tiles
--   M.home(c, x, y, w, h, selected, note, clock)   draws the page (c as for lib/larp_install)
--   M.start(F), M.tick(F, dt), M.run(c, x, y, w, h)   the shell run
-- The game draws at most 360 pieces a frame for all scripts, a letter being one:
-- nine tiles are in view at a time and the words are kept short.

local M = {}

local COLS, ROWS = 3, 3
local RUN_SECONDS = 8.0 -- a hack's shell run, before the signal and overclock have their say
local DFR_SECONDS = 20.0 -- a defrag's (it gives 5 points of each, what a full run of the game gives)

local S = { t = 0.0, dur = 8.0, log = {} :: { string }, at = 0.0, top = 0, cmd = "" }

-- An icon is rectangles in a square of 10 by 10: x, y, w, h.
local ICONS: { [string]: { { number } } } = {
	tracker = { { 1, 1, 8, 1 }, { 1, 8, 8, 1 }, { 1, 1, 1, 8 }, { 8, 1, 1, 8 }, { 4, 4, 2, 2 }, { 4.5, 0, 1, 3 }, { 4.5, 7, 1, 3 } },
	brute = { { 1, 1, 6, 4 }, { 3, 5, 2, 5 }, { 8, 2, 1.5, 1 }, { 8, 5, 1.5, 1 } },
	cool = { { 1, 2.5, 7, 1 }, { 1, 6.5, 7, 1 }, { 1, 2.5, 1, 5 }, { 7, 2.5, 1, 5 }, { 8, 4, 1.2, 2 }, { 2.5, 4, 2.5, 2 } },
	fit = { { 4, 1, 2, 8 }, { 1, 4, 8, 2 } },
	defrag = { { 1, 1, 2.4, 2.4 }, { 3.8, 1, 2.4, 2.4 }, { 6.6, 1, 2.4, 2.4 }, { 1, 3.8, 2.4, 2.4 }, { 6.6, 3.8, 2.4, 2.4 }, { 1, 6.6, 2.4, 2.4 }, { 3.8, 6.6, 2.4, 2.4 } },
	shop = { { 0.5, 1.2, 9, 2 }, { 1.4, 3.2, 1.2, 5.8 }, { 7.4, 3.2, 1.2, 5.8 }, { 4.2, 5.4, 1.6, 3.6 }, { 0.5, 9, 9, 0.8 } },
	auto = { { 0.5, 4.5, 9, 2.6 }, { 2.5, 2.2, 4.5, 2.3 }, { 1.6, 7.1, 2, 2 }, { 6.4, 7.1, 2, 2 } },
	bank = { { 0.5, 1.5, 9, 1.6 }, { 1.5, 3.6, 1.4, 4 }, { 4.3, 3.6, 1.4, 4 }, { 7.1, 3.6, 1.4, 4 }, { 0.5, 8, 9, 1.4 } },
	cams = { { 1, 2.5, 6, 3.5 }, { 7, 3.4, 2.2, 1.7 }, { 3.5, 6, 1, 2.5 }, { 2, 8.5, 4, 0.9 } },
	tag = { { 1, 3, 6, 4 }, { 7, 4, 2, 2 }, { 2.2, 4.4, 1.2, 1.2 } },
	pilot = { { 4.3, 0.5, 1.4, 9 }, { 0.5, 3.4, 9, 1.7 }, { 3, 8.2, 4, 1.1 }, { 4.6, 0, 0.8, 0.6 } },
	wipe = { { 1, 1.5, 6, 3.5 }, { 7, 2.4, 2.2, 1.7 }, { 1, 7.4, 1.4, 1.4 }, { 4.3, 7.4, 1.4, 1.4 }, { 7.6, 7.4, 1.4, 1.4 } },
	dark = { { 3, 0.8, 4, 4.4 }, { 3.8, 5.2, 2.4, 1.2 }, { 3.8, 6.8, 2.4, 0.8 }, { 4.3, 8, 1.4, 0.8 }, { 0.6, 2.5, 1.4, 1 }, { 8, 2.5, 1.4, 1 } },
	towers = { { 4.5, 2, 1, 7.5 }, { 2.5, 3.6, 5, 0.9 }, { 3.3, 5.6, 3.4, 0.9 }, { 3, 9, 4, 0.8 }, { 1, 1, 1.2, 1.2 }, { 7.8, 1, 1.2, 1.2 } },
	ask = { { 1, 1, 8, 1 }, { 1, 5.8, 8, 1 }, { 1, 1, 1, 5.8 }, { 8, 1, 1, 5.8 }, { 2.4, 6.8, 1.8, 1.8 }, { 3.2, 3.3, 1.1, 1.1 }, { 5.7, 3.3, 1.1, 1.1 } },
	set = { { 1, 2, 8, 0.8 }, { 1, 4.6, 8, 0.8 }, { 1, 7.2, 8, 0.8 }, { 2.4, 1.2, 1.4, 2.4 }, { 6, 3.8, 1.4, 2.4 }, { 3.8, 6.4, 1.4, 2.4 } },
	plug = { { 3, 1, 1, 3 }, { 6, 1, 1, 3 }, { 2, 4, 6, 3 }, { 4.5, 7, 1, 2.5 } },
}

-- what a row of the menu is in this look: its icon, and the place of its words
local TILES: { [any]: { any } } = {
	[1] = { "tracker", 1 }, [2] = { "brute", 2 }, [3] = { "cool", 3 }, [4] = { "fit", 4 }, [5] = { "defrag", 5 }, [6] = { "shop", 6 }, [7] = { "auto", 7 },
	lx = { "bank", 8 }, ["ram:cctv"] = { "cams", 9 }, ["ram:tag"] = { "tag", 10 }, ["ram:pilot"] = { "pilot", 11 }, ["ram:about"] = { "plug", 12 },
	cam = { "wipe", 13 }, dark = { "dark", 14 }, sig = { "towers", 15 }, ask = { "ask", 16 }, set = { "set", 17 },
}

-- per language: the name under the tile, its title, what it does. Then the shell run's own words.
local WORDS: { [string]: any } = {
	en = {
		{ "TRACKER", "Kill tracker", "Removes the tracker from the car you are in." },
		{ "BRUTE", "Brute force", "Tracker off at once. Costs 75 CPU and RAM." },
		{ "REFORMAT", "Reformat", "App shut 5 minutes, then CPU and RAM full." },
		{ "FIT", "Fit tracker", "Test: puts a tracker on this car." },
		{ "DEFRAG", "Defrag", "A little CPU and RAM back." },
		{ "SHOP", "Tech shop", "Marks a tech shop. A visit refills the app." },
		{ "HACK CAR", "Hack car", "Tracker off and key cloned. Costs 50." },
		{ "TAKEOVER", "Takeover", "Take over the exchange." },
		{ "CAMERAS", "Live cameras", "Watch a shop's security cameras." },
		{ "TAG", "Camera tag", "Tag a camera to find it again." },
		{ "PILOT", "Autopilot", "The bot flies your plane or helicopter." },
		{ "ADDON", "RAM addon", "About the add-on." },
		{ "WIPE", "Loop cameras", "Store cameras see nothing for 3 minutes." },
		{ "LIGHTS", "Lights out", "The block goes dark for 90 seconds." },
		{ "TOWERS", "Scramble towers", "Wanted? Clears your stars." },
		{ "ASK", "Ask the AI", "Questions about the map around you." },
		{ "SETUP", "Settings", "Bot, language, simple mode and more." },
		run = { "initializing", "linking", "working", "cleaning up", "done", "B cancels: counts as a fail" },
	},
	pt_br = {
		{ "RASTREIO", "Matar rastreador", "Tira o rastreador do carro em que voce esta." },
		{ "BRUTO", "Forca bruta", "Rastreador fora na hora. Custa 75 CPU e RAM." },
		{ "FORMATAR", "Reformatar", "App fechado 5 minutos, depois tudo cheio." },
		{ "POR", "Por rastreador", "Teste: poe um rastreador neste carro." },
		{ "DEFRAG", "Defrag", "Um pouco de CPU e RAM de volta." },
		{ "LOJA", "Loja tech", "Marca uma loja. Uma visita recarrega o app." },
		{ "CARRO", "Hackear carro", "Sem rastreador e chave clonada. Custa 50." },
		{ "TOMAR", "Tomada", "Tome a bolsa." },
		{ "CAMERAS", "Cameras ao vivo", "Veja as cameras de uma loja." },
		{ "MARCA", "Marcar camera", "Marque uma camera para achar depois." },
		{ "PILOTO", "Piloto automatico", "O bot pilota seu aviao ou helicoptero." },
		{ "ADDON", "RAM addon", "Sobre o add-on." },
		{ "APAGAR", "Laco nas cameras", "As cameras da loja nao veem nada por 3 min." },
		{ "LUZES", "Luzes apagadas", "O quarteirao fica escuro por 90 segundos." },
		{ "TORRES", "Embaralhar torres", "Procurado? Limpa suas estrelas." },
		{ "IA", "Perguntar a IA", "Perguntas sobre o mapa ao redor." },
		{ "AJUSTES", "Ajustes", "Bot, idioma, modo simples e mais." },
		run = { "inicializando", "conectando", "trabalhando", "limpando", "pronto", "B cancela: conta como falha" },
	},
	es = {
		{ "RASTREO", "Matar rastreador", "Quita el rastreador del coche en que vas." },
		{ "BRUTA", "Fuerza bruta", "Rastreador fuera ya. Cuesta 75 CPU y RAM." },
		{ "FORMATO", "Reformatear", "App cerrada 5 minutos, luego todo lleno." },
		{ "PONER", "Poner rastreador", "Prueba: pone un rastreador en este coche." },
		{ "DEFRAG", "Defrag", "Un poco de CPU y RAM de vuelta." },
		{ "TIENDA", "Tienda tech", "Marca una tienda. Una visita recarga la app." },
		{ "COCHE", "Hackear coche", "Sin rastreador y llave clonada. Cuesta 50." },
		{ "TOMAR", "Toma", "Toma la bolsa." },
		{ "CAMARAS", "Camaras en vivo", "Mira las camaras de una tienda." },
		{ "MARCA", "Marcar camara", "Marca una camara para volver a ella." },
		{ "PILOTO", "Piloto automatico", "El bot pilota tu avion o helicoptero." },
		{ "ADDON", "RAM addon", "Sobre el add-on." },
		{ "BORRAR", "Bucle de camaras", "Las camaras no ven nada durante 3 minutos." },
		{ "LUCES", "Luces fuera", "La manzana queda a oscuras 90 segundos." },
		{ "TORRES", "Interferir torres", "Buscado? Borra tus estrellas." },
		{ "IA", "Preguntar a la IA", "Preguntas sobre el mapa cercano." },
		{ "AJUSTES", "Ajustes", "Bot, idioma, modo simple y mas." },
		run = { "inicializando", "conectando", "trabajando", "limpiando", "listo", "B cancela: cuenta como fallo" },
	},
	fr = {
		{ "TRACEUR", "Tuer le traceur", "Retire le traceur de ta voiture." },
		{ "BRUTE", "Force brute", "Traceur retire tout de suite. Coute 75." },
		{ "FORMAT", "Reformater", "App fermee 5 minutes, puis tout est plein." },
		{ "POSER", "Poser un traceur", "Test : pose un traceur sur cette voiture." },
		{ "DEFRAG", "Defrag", "Un peu de CPU et de RAM en retour." },
		{ "BOUTIQUE", "Boutique tech", "Marque une boutique. Une visite recharge." },
		{ "VOITURE", "Pirater la voiture", "Traceur retire, cle clonee. Coute 50." },
		{ "PRISE", "Prise de controle", "Prends la bourse." },
		{ "CAMERAS", "Cameras en direct", "Regarde les cameras d'une boutique." },
		{ "MARQUE", "Marquer une camera", "Marque une camera pour la retrouver." },
		{ "PILOTE", "Pilote automatique", "Le bot pilote ton avion ou helico." },
		{ "ADDON", "RAM addon", "A propos de l'add-on." },
		{ "EFFACER", "Boucle cameras", "Les cameras ne voient rien pendant 3 min." },
		{ "LUMIERES", "Extinction", "Le quartier est dans le noir 90 secondes." },
		{ "TOURS", "Brouiller les tours", "Recherche ? Efface tes etoiles." },
		{ "IA", "Demander a l'IA", "Questions sur la carte autour de toi." },
		{ "REGLAGES", "Reglages", "Bot, langue, mode simple et plus." },
		run = { "initialisation", "connexion", "travail", "nettoyage", "termine", "B annule : compte comme un echec" },
	},
	de = {
		{ "TRACKER", "Tracker toeten", "Entfernt den Tracker aus deinem Auto." },
		{ "BRUTE", "Brute Force", "Tracker sofort weg. Kostet 75 CPU und RAM." },
		{ "FORMAT", "Neu formatieren", "App 5 Minuten zu, dann alles voll." },
		{ "EINBAU", "Tracker einbauen", "Test: baut einen Tracker in dieses Auto." },
		{ "DEFRAG", "Defrag", "Etwas CPU und RAM zurueck." },
		{ "LADEN", "Technikladen", "Markiert einen Laden. Ein Besuch fuellt auf." },
		{ "AUTO", "Auto hacken", "Tracker weg, Schluessel geklont. Kostet 50." },
		{ "ZUGRIFF", "Uebernahme", "Uebernimm die Boerse." },
		{ "KAMERAS", "Live-Kameras", "Sieh durch die Kameras eines Ladens." },
		{ "MARKE", "Kamera markieren", "Markiere eine Kamera zum Wiederfinden." },
		{ "PILOT", "Autopilot", "Der Bot fliegt dein Flugzeug oder Heli." },
		{ "ADDON", "RAM addon", "Ueber das Add-on." },
		{ "LOESCHEN", "Kameraschleife", "Ladenkameras sehen 3 Minuten nichts." },
		{ "LICHT", "Licht aus", "Der Block ist 90 Sekunden dunkel." },
		{ "MASTEN", "Masten stoeren", "Gesucht? Loescht deine Sterne." },
		{ "KI", "KI fragen", "Fragen zur Karte um dich herum." },
		{ "SETUP", "Einstellungen", "Bot, Sprache, einfacher Modus und mehr." },
		run = { "initialisiere", "verbinde", "arbeite", "raeume auf", "fertig", "B bricht ab: zaehlt als Fehlschlag" },
	},
	it = {
		{ "TRACKER", "Uccidi il tracker", "Toglie il tracker dall'auto in cui sei." },
		{ "BRUTA", "Forza bruta", "Tracker via subito. Costa 75 CPU e RAM." },
		{ "FORMATTA", "Riformatta", "App chiusa 5 minuti, poi tutto pieno." },
		{ "METTI", "Metti un tracker", "Prova: mette un tracker su quest'auto." },
		{ "DEFRAG", "Defrag", "Un po' di CPU e RAM indietro." },
		{ "NEGOZIO", "Negozio tech", "Segna un negozio. Una visita ricarica l'app." },
		{ "AUTO", "Hackera l'auto", "Tracker via e chiave clonata. Costa 50." },
		{ "PRESA", "Presa", "Prendi la borsa." },
		{ "CAMERE", "Telecamere live", "Guarda le telecamere di un negozio." },
		{ "SEGNA", "Segna telecamera", "Segna una telecamera per ritrovarla." },
		{ "PILOTA", "Pilota automatico", "Il bot pilota il tuo aereo o elicottero." },
		{ "ADDON", "RAM addon", "Sull'add-on." },
		{ "CANCELLA", "Loop telecamere", "Le telecamere non vedono nulla per 3 min." },
		{ "LUCI", "Luci spente", "L'isolato resta al buio per 90 secondi." },
		{ "TORRI", "Disturba le torri", "Ricercato? Cancella le tue stelle." },
		{ "IA", "Chiedi all'IA", "Domande sulla mappa intorno a te." },
		{ "SETUP", "Impostazioni", "Bot, lingua, modo semplice e altro." },
		run = { "inizializzo", "collego", "lavoro", "pulisco", "fatto", "B annulla: conta come errore" },
	},
}

local function words(c: any): any
	local code = if type(c.code) == "function" then c.code() else "en"
	return WORDS[code] or WORDS.en
end

-- a row's icon, name, title and line
local function tile(c: any, id: any): (string, string, string, string)
	local t = TILES[id]
	if t == nil then
		-- a row this file does not know (a later add-on's): its own label, a plug for an icon
		local lab = tostring(c.F.ram.lab[id] or "?")
		local short = string.upper(string.gsub(string.gsub(lab, "^[%./]*", ""), "[ %-].*$", ""))
		return "plug", string.sub(short, 1, 8), lab, ""
	end
	local w = words(c)[t[2]]
	return t[1], w[1], w[2], w[3]
end

-- The D-pad on the tiles: left and right step, up and down go a row. A / R1 (and Enter)
-- open the picked one; right is a step here, so it is taken off the app's own reading.
function M.nav(hit: any, sel: number, n: number): number
	if hit.left then
		sel = if sel > 1 then sel - 1 else n
	elseif hit.right then
		sel = if sel < n then sel + 1 else 1
	elseif hit.up then
		sel = if sel > COLS then sel - COLS else sel
	elseif hit.down then
		sel = if sel + COLS <= n then sel + COLS elseif (sel - 1) // COLS < (n - 1) // COLS then n else sel
	end
	hit.up, hit.down, hit.right = false, false, false
	return sel
end

local function icon(D: any, name: string, x: number, y: number, s: number, col: any)
	local u = s / 10
	for _, r in ipairs(ICONS[name] or ICONS.plug) do
		D.rect(x + r[1] * u, y + r[2] * u, r[3] * u, r[4] * u, col)
	end
end

local function meter(c: any, label: string, v: number, cap: number, x: number, y: number, w: number, size: number)
	local D, K, text = c.Draw, c.col, c.text
	local col = if v <= 25 then K.RED elseif v <= 50 then K.ORANGE else K.TERM
	text(label, x, y, size, K.DIM)
	local bx = x + size * 2.4
	local bw = w - size * 4.6
	D.rect(bx, y + size * 0.3, bw, size * 0.5, { col[1], col[2], col[3], 0.22 })
	D.rect(bx, y + size * 0.3, bw * math.clamp(v / math.max(1, cap), 0, 1), size * 0.5, col)
	text(tostring(math.floor(v)), x + w, y, size, col, nil, "right")
end

function M.home(c: any, x: number, y: number, w: number, h: number, sel: number, note: string?, clock: number?)
	local D, K, text, F = c.Draw, c.col, c.text, c.F
	local t = clock or 0
	local ids = F.row_ids()
	local n = #ids
	local size = h * 0.03
	local pad = w * 0.04
	local inner = w - pad * 2
	D.clip(nil)
	local top = F.edge[1] + h * 0.02
	-- the head: the bot, the app's name, processor and memory
	local info = F.ram_info()
	local u = h * 0.0075
	local P = F.pose_new()
	P.limbs = true
	P.oy = F.hop(t, 0.9, 0.5)
	P.eyes = ({ "auto", "left", "auto", "right", "happy", "auto" })[math.floor(t / 1.7) % 6 + 1]
	F.draw_mascot(x + pad + u * 1.5, top + u * 2.2, u, P, nil)
	local hx = x + pad + u * 12
	text("LARP BOT", hx, top, size * 1.25, K.WHITE)
	local net = c.net or {}
	local bars = net.bars or 0
	for i = 1, 4 do
		local bh = size * (0.2 + i * 0.2)
		D.rect(x + w - pad - size * 2 + (i - 1) * size * 0.5, top + size - bh, size * 0.32, bh, if i <= bars then K.TERM else { K.TERM[1], K.TERM[2], K.TERM[3], 0.2 })
	end
	local hw = x + w - pad - hx
	meter(c, "CPU", info.cpu, info.cap, hx, top + size * 1.75, hw, size * 0.8)
	meter(c, "RAM", info.ram, info.cap, hx, top + size * 2.85, hw, size * 0.8)
	local gy = top + size * 4.6
	D.rect(x + pad, gy - size * 0.45, inner, 1.5, { K.TERM[1], K.TERM[2], K.TERM[3], 0.3 })
	-- the tiles: three across, three rows in view, the view following the picked one
	-- (under the tiles: the picked one's title and line, the admin log where it is on, the buttons)
	local log_on = F.opt("log") == 2 and not F.eco()
	local bottom = F.edge[2] - size * (if log_on then 10.4 else 6.2)
	local gap = size * 0.5
	local tw = (inner - gap * (COLS - 1)) / COLS
	local th = math.min(tw + size * 1.2, (bottom - gy - gap * (ROWS - 1)) / ROWS)
	local sq = math.min(tw, th - size * 1.2)
	local row = (sel - 1) // COLS
	local rows_all = (n - 1) // COLS + 1
	if row < S.top then
		S.top = row
	elseif row > S.top + ROWS - 1 then
		S.top = row - ROWS + 1
	end
	S.top = math.clamp(S.top, 0, math.max(0, rows_all - ROWS))
	local beat = 0.75 + 0.25 * math.sin(t * 6)
	for i = S.top * COLS + 1, math.min(n, (S.top + ROWS) * COLS) do
		local col_i, row_i = (i - 1) % COLS, (i - 1) // COLS - S.top
		local tx = x + pad + col_i * (tw + gap)
		local ty = gy + row_i * (th + gap)
		local ic, name = tile(c, ids[i])
		local on = i == sel
		local id = ids[i]
		local left = if id == "cam" then F.cam.left elseif id == "dark" then F.dark.left elseif id == "sig" then F.tw.left else 0
		local sx = tx + (tw - sq) / 2
		if on then
			D.rect(sx, ty, sq, sq, { K.TERM[1], K.TERM[2], K.TERM[3], beat })
		else
			D.rect(sx, ty, sq, sq, { K.TERM[1], K.TERM[2], K.TERM[3], 0.1 })
			D.rect(sx, ty, sq, 1.5, { K.TERM[1], K.TERM[2], K.TERM[3], 0.55 })
			D.rect(sx, ty + sq - 1.5, sq, 1.5, { K.TERM[1], K.TERM[2], K.TERM[3], 0.55 })
		end
		icon(D, ic, sx + sq * 0.2, ty + sq * 0.2, sq * 0.6, if on then K.INK elseif left > 0 then K.CYAN else K.TERM)
		if left > 0 then
			name = string.format("%ds", math.ceil(left))
		end
		text(name, tx + tw / 2, ty + sq + size * 0.2, size * 0.72, if on then K.WHITE elseif left > 0 then K.CYAN else K.DIM, nil, "center", tw)
	end
	-- more rows above or below: a mark at the side
	if rows_all > ROWS then
		local my = gy + (bottom - gy) * S.top / rows_all
		D.rect(x + w - pad * 0.45, my, 2, (bottom - gy) * ROWS / rows_all, { K.TERM[1], K.TERM[2], K.TERM[3], 0.6 })
	end
	-- under them, close up: the picked tile's title, and what it does (or what the app has to say)
	local _, _, title, line = tile(c, ids[sel])
	local by = gy + ROWS * (th + gap) + size * 0.1
	D.rect(x + pad, by - size * 0.3, inner, 1.5, { K.TERM[1], K.TERM[2], K.TERM[3], 0.3 })
	text("> " .. title, x + pad, by, size * 1.05, K.CYAN, nil, nil, inner)
	-- (what the app says stays up until another tile is picked)
	if note ~= S.note then
		S.note, S.note_sel = note, sel
	end
	local said = note ~= nil and note ~= "" and S.note_sel == sel
	local words_now = if said then tostring(note) else line
	text(words_now, x + pad, by + size * 1.45, size * 0.8, if said then K.ORANGE else K.WHITE)
	local ly = by + size * (if D.measure(words_now, size * 0.8) > inner then 3.5 else 2.6)
	-- the admin's server log, as on the console menu: its newest lines, as many as the frame's letters allow
	if log_on then
		F.cop_step()
		local buf = F.cop.buf
		local csize = size * 0.8
		ly += F.win_bar(x + pad, ly, inner, csize, c.T("win_server_log")) + csize * 0.35
		local take, used = 0, 0
		for i = #buf, 1, -1 do
			if take >= 2 or used + #buf[i] > 46 then
				break
			end
			used += #buf[i]
			take += 1
		end
		if take > 0 then
			D.rect(x + pad, ly - csize * 0.1, 2, csize * 1.4 * take, { K.TERM[1], K.TERM[2], K.TERM[3], 0.45 })
		end
		for i = #buf - take + 1, #buf do
			local l = buf[i]
			local newest = i == #buf
			local col = if not newest then K.DIM elseif string.sub(l, 1, 2) == "!!" then K.RED elseif string.sub(l, 1, 1) == "<" then K.CYAN else K.TERM
			text(if newest and math.floor(t * 2) % 2 == 0 then l .. " _" else l, x + pad + csize * 0.6, ly, csize, col, nil, nil, inner - csize * 0.6)
			ly += csize * 1.4
		end
	end
	-- the buttons, with the game's own pictures of them
	F.hint(x + pad, F.edge[2] - size * 1.5, size * 0.72, { "btn_dpad_right", c.T("hint_move"), c.T("hint_pick"), "btn_b", c.T("hint_back") }, K.DIM)
end

-- ------------------------------------------------------------ the shell run --
local CMD = { cam = "./cctv --wipe", dark = "./lights --kill", sig = "./towers --scramble", dfr = "defrag /dev/mem" }

function M.start(F: any)
	S.t, S.at, S.log = 0.0, 0.0, {}
	S.cmd = CMD[F.job] or "./hack --tracker"
	S.dur = (if F.job == "dfr" then DFR_SECONDS else RUN_SECONDS) * F.link_mult()
	vise.log(string.format("[tracker-hack] simple run: %s, %.1f s", S.cmd, S.dur))
end

function M.tick(F: any, dt: number): (string, string)
	S.t += dt
	S.at -= dt
	if S.at <= 0 then
		S.at = 0.3
		table.insert(S.log, F.shell_line())
		while #S.log > 4 do
			table.remove(S.log, 1)
		end
	end
	return if S.t >= S.dur then "won" else "run", ""
end

function M.run(c: any, x: number, y: number, w: number, h: number)
	local D, K, text, F = c.Draw, c.col, c.text, c.F
	local wd = words(c).run
	local size = h * 0.032
	local pad = w * 0.05
	local inner = w - pad * 2
	local p = math.clamp(S.t / math.max(0.1, S.dur), 0, 1)
	-- the bot, at work
	local u = h * 0.014
	local P = F.pose_new()
	P.limbs = true
	P.arms = if math.floor(S.t * 3) % 2 == 0 then 1 else 2
	P.oy = F.hop(S.t, 0.5, 0.6)
	F.draw_mascot(x + w / 2 - u * 3.5, y + h * 0.08, u, P, nil)
	local ly = y + h * 0.3
	text("$ " .. S.cmd, x + pad, ly, size, K.TERM, nil, nil, inner)
	ly += size * 1.6
	local stage = if p < 0.15 then wd[1] elseif p < 0.4 then wd[2] elseif p < 0.85 then wd[3] elseif p < 1 then wd[4] else wd[5]
	text(stage .. string.rep(".", math.floor(S.t * 3) % 4), x + pad, ly, size * 1.15, K.WHITE, nil, nil, inner * 0.75)
	text(string.format("%d%%", math.floor(p * 100)), x + w - pad, ly, size * 1.15, K.CYAN, nil, "right")
	ly += size * 1.9
	-- the bar, in blocks
	local nb = 20
	local seg = inner / nb
	local lit = math.floor(p * nb + 0.001)
	for k = 1, nb do
		D.rect(x + pad + (k - 1) * seg, ly, seg - 2, size * 0.7, if k <= lit then K.TERM else { K.TERM[1], K.TERM[2], K.TERM[3], 0.18 })
	end
	ly += size * 1.7
	for i, l in ipairs(S.log) do
		text("$ " .. l, x + pad, ly, size * 0.78, { K.TERM[1], K.TERM[2], K.TERM[3], 0.35 + 0.65 * i / #S.log }, nil, nil, inner)
		ly += size * 1.15
	end
	if (S.t * 2) % 1 < 0.5 then
		D.rect(x + pad, ly + size * 0.1, size * 0.5, size * 0.85, K.TERM)
	end
	text(wd[6], x + pad, y + h - size * 1.3, size * 0.7, K.DIM, nil, nil, inner)
end

return M
