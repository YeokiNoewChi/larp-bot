-- lib/larp_lang.luau  (VISE Luau module)
-- Multilingual catalog loader for Larp Bot and Larp RAM Addon.
--
-- Adding a language:
--   1. Copy lib/larp_lang_en.luau to lib/larp_lang_<code>.luau and translate it.
--      Keep strings in plain ASCII (codes 32..126) so every glyph renders in
--      VISE's font atlas and byte-sliced animations (cipher / typewriter).
--   2. Add the code and display name to CODES and NAMES below.

local M = {}

M.CODES = { "en", "pt_br", "es", "fr", "de", "it" }
M.NAMES = { "english", "pt-br", "espanol", "francais", "deutsch", "italiano" }

local cache: { [string]: { [string]: any } } = {}
local active_code = "en"

local function load_pack(code: string): { [string]: any }?
	if cache[code] ~= nil then
		return cache[code]
	end
	local ok, tbl = pcall(require, "larp_lang_" .. code)
	if ok and type(tbl) == "table" then
		cache[code] = tbl
		return tbl
	end
	return nil
end

local en_pack: { [string]: any } = load_pack("en") or {}
local cur_pack: { [string]: any } = en_pack

function M.code(): string
	return active_code
end

function M.index(code: string): number
	for i, c in ipairs(M.CODES) do
		if c == code then
			return i
		end
	end
	return 1
end

function M.set(code: string?): string
	local want = if type(code) == "string" and code ~= "" then code else "en"
	local pack = load_pack(want)
	if pack ~= nil then
		active_code = want
		cur_pack = pack
	else
		active_code = "en"
		cur_pack = en_pack
	end
	return active_code
end

function M.t(key: string, ...: any): string
	local s = cur_pack[key]
	if type(s) ~= "string" then
		s = en_pack[key]
	end
	if type(s) ~= "string" then
		return key
	end
	if select("#", ...) == 0 then
		return s
	end
	local ok, out = pcall(string.format, s, ...)
	if ok then
		return out
	end
	local fb = en_pack[key]
	if type(fb) == "string" and fb ~= s then
		local ok2, out2 = pcall(string.format, fb, ...)
		if ok2 then
			return out2
		end
	end
	return s
end

function M.tbl(key: string): any
	local v = cur_pack[key]
	if v ~= nil then
		return v
	end
	return en_pack[key]
end

return M
