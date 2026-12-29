-- Retail Raid Frames: compact unit frame (retail look), works for real units and mock data
local ADDON, ns = ...
local L = ns.L
local F = {}
ns.Frame = F
local function G(btn, key) return ns.Get(key, btn.ctx) end

local WHITE = "Interface\\Buttons\\WHITE8X8"
local ROLE_ICON = "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES"
local ROLE_COORDS = {
	TANK = { 0, 19 / 64, 22 / 64, 41 / 64 },
	HEALER = { 20 / 64, 39 / 64, 1 / 64, 20 / 64 },
	DAMAGER = { 20 / 64, 39 / 64, 22 / 64, 41 / 64 },
}
local READY_TEX = {
	ready = "Interface\\RaidFrame\\ReadyCheck-Ready",
	notready = "Interface\\RaidFrame\\ReadyCheck-NotReady",
	waiting = "Interface\\RaidFrame\\ReadyCheck-Waiting",
}
local DEBUFF_COLOR = { Magic = { 0.2, 0.6, 1 }, Curse = { 0.6, 0, 1 }, Disease = { 0.6, 0.4, 0 }, Poison = { 0, 0.6, 0 } }

ns.buttons = {}
local buttons = ns.buttons

---------------------------------------------------------------- textures
local BUILTIN = {
	flat = WHITE,
	blizzard = "Interface\\TargetingFrame\\UI-StatusBar",
	raid = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill",
	skill = "Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar",
}
local BUILTIN_ORDER = { "flat", "blizzard", "raid", "skill" }

local function LSM()
	return LibStub and LibStub("LibSharedMedia-3.0", true)
end

-- statusbar textures shipped with the addon (Media\\Textures): usable without LibSharedMedia
local BUNDLED = {
	Aluminium = "tga", Armory = "tga", BantoBar = "tga", Flat = "tga", Gloss = "tga", Graphite = "tga", Grid = "tga",
	Healbot = "tga", LiteStep = "tga", Minimalist = "tga", Otravi = "tga", Outline = "tga", Round = "tga",
	Serenity = "tga", Smooth = "tga", TukTex = "tga", TWWBar = "blp",
}
local BUNDLED_ORDER = { "Minimalist", "Aluminium", "Armory", "BantoBar", "Flat", "Gloss", "Graphite", "Grid", "Healbot",
	"LiteStep", "Otravi", "Outline", "Round", "Serenity", "Smooth", "TukTex", "TWWBar" }
local function bundledPath(name)
	local ext = BUNDLED[name]
	return ext and ("Interface\\AddOns\\" .. ADDON .. "\\Media\\Textures\\" .. name .. "." .. ext)
end

function F.TextureKeys()
	local keys, seen = {}, {}
	for _, k in ipairs(BUILTIN_ORDER) do keys[#keys + 1] = k end
	for _, name in ipairs(BUNDLED_ORDER) do keys[#keys + 1] = "tex:" .. name; seen[name] = true end
	local lsm = LSM()
	if lsm then
		for _, name in ipairs(lsm:List("statusbar")) do
			if not seen[name] then keys[#keys + 1] = "lsm:" .. name end
		end
	end
	return keys
end
function F.TextureLabel(key)
	if key:sub(1, 4) == "lsm:" or key:sub(1, 4) == "tex:" then return key:sub(5) end
	return ns.L["tex_" .. key]
end
function F.TexturePath(key)
	if BUILTIN[key] then return BUILTIN[key] end
	if key and (key:sub(1, 4) == "lsm:" or key:sub(1, 4) == "tex:") then
		local name = key:sub(5)
		if key:sub(1, 4) == "lsm:" then
			local lsm = LSM()
			local p = lsm and lsm:Fetch("statusbar", name, true)
			if p then return p end
		end
		return bundledPath(name) or WHITE
	end
	return WHITE
end

---------------------------------------------------------------- fonts (taken from the game's own locale-aware globals, so Cyrillic always works)
local function chatFontPath()
	local f = ChatFontNormal and ChatFontNormal.GetFont and ChatFontNormal:GetFont()
	return f
end
local function builtinFonts()
	local out = {
		{ "standard", STANDARD_TEXT_FONT },
		{ "unit", UNIT_NAME_FONT },
		{ "damage", DAMAGE_TEXT_FONT },
		{ "chat", chatFontPath() },
	}
	if ns.HasDragonUI then
		out[#out + 1] = { "dragonui", "Interface\\AddOns\\DragonUI\\Fonts\\expressway.ttf" }
	end
	return out
end

function F.FontKeys()
	local keys, seen = {}, {}
	for _, f in ipairs(builtinFonts()) do
		if f[2] and not seen[f[2]:lower()] then seen[f[2]:lower()] = true; keys[#keys + 1] = f[1] end
	end
	local lsm = LSM()
	if lsm then
		for _, name in ipairs(lsm:List("font")) do keys[#keys + 1] = "lsm:" .. name end
	end
	return keys
end
function F.FontLabel(key)
	if key:sub(1, 4) == "lsm:" then return key:sub(5) end
	return ns.L["font_" .. key]
end
function F.FontPath(key)
	for _, f in ipairs(builtinFonts()) do
		if f[1] == key and f[2] then return f[2] end
	end
	if key and key:sub(1, 4) == "lsm:" then
		local lsm = LSM()
		local p = lsm and lsm:Fetch("font", key:sub(5), true)
		if p then return p end
	end
	return STANDARD_TEXT_FONT
end

---------------------------------------------------------------- helpers
local function ClassColor(class)
	local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	if c then return c.r, c.g, c.b end
	return 0.5, 0.5, 0.5
end

local function Text(parent, layer)
	-- always with a font object: a FontString without a font raises "Font not set"
	local fs = parent:CreateFontString(nil, layer or "OVERLAY", "GameFontHighlightSmall")
	fs:SetShadowOffset(1, -1)
	fs:SetShadowColor(0, 0, 0, 1)
	return fs
end

local function Abbrev(n)
	if n >= 1000000 then return string.format("%.1fm", n / 1000000) end
	if n >= 1000 then return string.format("%.0fk", n / 1000) end
	return tostring(n)
end

-- cuts a UTF-8 string until it fits (Cyrillic safe)
local function Fit(fs, text, maxw)
	fs:SetText(text)
	if maxw <= 0 or fs:GetStringWidth() <= maxw then return end
	local t = text
	while #t > 1 do
		local i = #t
		while i > 1 and t:byte(i) >= 0x80 and t:byte(i) < 0xC0 do i = i - 1 end
		t = t:sub(1, i - 1)
		fs:SetText(t .. "...")
		if fs:GetStringWidth() <= maxw then return end
	end
end

local function Edge(parent, size, level)
	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints(parent)
	f:SetFrameLevel(parent:GetFrameLevel() + level)
	f:SetBackdrop({ edgeFile = WHITE, edgeSize = size })
	f:Hide()
	return f
end

---------------------------------------------------------------- build
local AURA_LISTS = { "buffs", "debuffs", "dispels" }

local function NewAura(btn)
	local a = CreateFrame("Frame", nil, btn)
	a:SetFrameLevel(btn:GetFrameLevel() + 5)
	a.border = a:CreateTexture(nil, "BACKGROUND")
	a.border:SetAllPoints()
	a.border:SetTexture(WHITE)
	a.border:SetVertexColor(0, 0, 0, 1)
	a.icon = a:CreateTexture(nil, "ARTWORK")
	a.icon:SetPoint("TOPLEFT", 1, -1)
	a.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	a.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local ok, cd = pcall(CreateFrame, "Cooldown", nil, a)
	if ok and cd then
		cd:SetAllPoints(a.icon)
		a.cd = cd
	end
	a.count = Text(a, "OVERLAY")
	a.count:SetPoint("BOTTOMRIGHT", 1, 0)
	a:Hide()
	return a
end

function F.Setup(btn)
	if btn.rrf then return end
	btn.rrf = true
	btn.ctx = btn.ctx or "raid"
	btn.d = btn.d or {}
	local lvl = btn:GetFrameLevel()

	btn.bg = btn:CreateTexture(nil, "BACKGROUND")
	btn.bg:SetAllPoints()
	btn.bg:SetTexture(WHITE)

	btn.health = CreateFrame("StatusBar", nil, btn)
	btn.health:SetFrameLevel(lvl + 1)
	btn.health:SetMinMaxValues(0, 1)
	btn.health:SetValue(1)
	btn.health:SetStatusBarTexture(WHITE)

	btn.heal = btn.health:CreateTexture(nil, "ARTWORK")
	btn.heal:SetTexture(WHITE)
	btn.heal:SetVertexColor(0.2, 1, 0.5, 0.45)
	btn.heal:Hide()

	btn.power = CreateFrame("StatusBar", nil, btn)
	btn.power:SetFrameLevel(lvl + 1)
	btn.power:SetMinMaxValues(0, 1)
	btn.power:SetValue(1)
	btn.power:SetStatusBarTexture(WHITE)
	btn.powerBg = btn.power:CreateTexture(nil, "BACKGROUND")
	btn.powerBg:SetAllPoints()
	btn.powerBg:SetTexture(WHITE)
	btn.powerBg:SetVertexColor(0, 0, 0, 0.6)
	btn.power:Hide()

	btn.edge = CreateFrame("Frame", nil, btn)
	btn.edge:SetAllPoints()
	btn.edge:SetFrameLevel(lvl + 6)
	btn.edge:SetBackdrop({ edgeFile = WHITE, edgeSize = 1 })
	btn.edge:SetBackdropBorderColor(0, 0, 0, 1)

	btn.glow = btn.health:CreateTexture(nil, "OVERLAY")
	btn.glow:SetTexture(WHITE)
	btn.glow:SetPoint("TOPRIGHT", btn, "TOPRIGHT", -1, -1)
	btn.glow:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
	btn.glow:Hide()

	btn.dispelEdge = Edge(btn, 1, 7)
	btn.aggroEdge = Edge(btn, 2, 8)
	btn.aggroEdge:SetBackdropBorderColor(1, 0.1, 0.1, 1)
	btn.selEdge = Edge(btn, 2, 9)
	btn.selEdge:SetBackdropBorderColor(1, 1, 1, 1)

	btn.fg = CreateFrame("Frame", nil, btn)
	btn.fg:SetAllPoints()
	btn.fg:SetFrameLevel(lvl + 4)

	btn.nameText = Text(btn.fg, "OVERLAY")
	btn.hpText = Text(btn.fg, "OVERLAY")
	btn.statusText = Text(btn.fg, "OVERLAY")
	btn.roleIcon = btn.fg:CreateTexture(nil, "OVERLAY")
	btn.roleIcon:SetTexture(ROLE_ICON)
	btn.roleIcon:Hide()
	btn.marker = btn.fg:CreateTexture(nil, "OVERLAY")
	btn.marker:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
	btn.marker:Hide()
	btn.leader = btn.fg:CreateTexture(nil, "OVERLAY")
	btn.leader:Hide()
	btn.readyIcon = btn.fg:CreateTexture(nil, "OVERLAY")
	btn.readyIcon:SetPoint("CENTER", btn, "CENTER", 0, 0)
	btn.readyIcon:Hide()

	for _, list in ipairs(AURA_LISTS) do btn[list] = {} end

	F.Apply(btn)
end

---------------------------------------------------------------- geometry / skin
-- the settings a button reads while painting are copied once (on Apply) instead of being looked up on every event
local CFG_KEYS = {
	"healthColor", "bgAlpha", "nameColor", "nameCustom", "statusColor", "healthText", "healthFull", "infoColor",
	"frameW", "nameX", "nameAnchor", "showRole", "showDps", "showMarkers", "showLeader", "showReady", "showAggro",
	"showSelection", "dispelGlow", "fadeOut", "showCooldown", "showStacks", "buffMax", "buffOnlyMine", "debuffMax",
	"dispelMax", "powerMode",
}

function F.CacheCfg(btn)
	local c = btn.cfg
	if not c then c = {}; btn.cfg = c end
	for i = 1, #CFG_KEYS do
		local k = CFG_KEYS[i]
		c[k] = G(btn, k)
	end
	if ns.Get("perfMode") then c.showCooldown = false end
	return c
end

local function PowerShown(btn, d)
	local mode = btn.cfg.powerMode
	if mode == "all" then return true end
	if mode == "healer" then return d and d.role == "HEALER" end
	return false
end

local GROW = { LEFT = { -1, 0 }, RIGHT = { 1, 0 }, UP = { 0, 1 }, DOWN = { 0, -1 } }
local AURA_GROUPS = {
	{ "buffs", "buff" }, { "debuffs", "debuff" }, { "dispels", "dispel" },
}

-- icons never need to cover the resource bar: bottom anchored groups are lifted above it.
-- The aura frames themselves are created the first time an aura is shown (a raid has 40 buttons and
-- most of them never need all 18 icons); the geometry is kept here for the frames that are made later.
local function PlaceAura(btn, name, i, a)
	local g = btn.geo[name]
	a:SetWidth(g.size)
	a:SetHeight(g.size)
	a:ClearAllPoints()
	a:SetPoint(g.anchor, btn, g.anchor, g.ix + g.ox + g.gx * (i - 1) * (g.size + 1), g.iy + g.oy + g.gy * (i - 1) * (g.size + 1))
	a.count:SetFont(g.font, g.sz, "OUTLINE")
end

local function GetAura(btn, name, i)
	local a = btn[name][i]
	if not a then
		a = NewAura(btn)
		btn[name][i] = a
		if btn.geo then PlaceAura(btn, name, i, a) end
	end
	return a
end

function F.LayoutAuras(btn)
	local avoid = G(btn, "auraAvoidPower") and btn.powerOn
	local lift = avoid and (G(btn, "powerH") + 1) or 0
	local geo = btn.geo
	if not geo then geo = {}; btn.geo = geo end
	for _, def in ipairs(AURA_GROUPS) do
		local name, prefix = def[1], def[2]
		local size = G(btn, prefix .. "Size")
		local anchor = G(btn, prefix .. "Anchor")
		local grow = GROW[G(btn, prefix .. "Grow")] or GROW.LEFT
		local sz = G(btn, "stackSize")
		if sz <= 0 then sz = math.max(7, math.floor(size * 0.7)) end
		local g = geo[name]
		if not g then g = {}; geo[name] = g end
		g.size, g.anchor, g.gx, g.gy, g.sz = size, anchor, grow[1], grow[2], sz
		g.ox, g.oy = G(btn, prefix .. "X"), G(btn, prefix .. "Y")
		g.ix = anchor:find("LEFT") and 2 or (anchor:find("RIGHT") and -2 or 0)
		g.iy = anchor:find("TOP") and -2 or (anchor:find("BOTTOM") and 2 + lift or 0)
		g.font = F.FontPath(G(btn, "infoFont"))
		local list = btn[name]
		for i = 1, 6 do
			if list[i] then PlaceAura(btn, name, i, list[i]) end
		end
	end
end

function F.LayoutBars(btn)
	local d = btn.cur
	local ph = G(btn, "powerH")
	local showPower = PowerShown(btn, d) and true or false
	btn.powerOn = showPower
	btn.health:ClearAllPoints()
	btn.health:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
	btn.health:SetPoint("TOPRIGHT", btn, "TOPRIGHT", -1, -1)
	btn.health:SetPoint("BOTTOM", btn, "BOTTOM", 0, 1 + (showPower and (ph + 1) or 0))
	btn.power:ClearAllPoints()
	if showPower then
		btn.power:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 1, 1)
		btn.power:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
		btn.power:SetHeight(ph)
		btn.power:Show()
	else
		btn.power:Hide()
	end
	F.LayoutAuras(btn)
end

local OUTLINE = { none = "", outline = "OUTLINE", thick = "THICKOUTLINE" }

local function StyleText(btn, fs, prefix)
	local sizeKey = (prefix == "name" and "nameSize") or (prefix == "status" and "statusSize") or "textSize"
	fs:SetFont(F.FontPath(G(btn, prefix .. "Font")), G(btn, sizeKey), OUTLINE[G(btn, prefix .. "Outline")] or "")
	if G(btn, prefix .. "Shadow") then fs:SetShadowOffset(1, -1) else fs:SetShadowOffset(0, 0) end
end

-- places a text at one of the nine anchors (with a small inset); "BELOWNAME" hangs it under the name
local function PlaceText(fs, btn, anchor, x, y, nameFs)
	fs:ClearAllPoints()
	if anchor == "BELOWNAME" and nameFs then
		fs:SetPoint("TOP", nameFs, "BOTTOM", x, y - 1)
		fs:SetJustifyH("CENTER")
		return
	end
	if anchor == "BELOWNAME" then anchor = "CENTER" end
	local ix = anchor:find("LEFT") and 4 or (anchor:find("RIGHT") and -4 or 0)
	local iy = anchor:find("TOP") and -3 or (anchor:find("BOTTOM") and 3 or 0)
	fs:SetPoint(anchor, btn, anchor, ix + x, iy + y)
	fs:SetJustifyH(anchor:find("LEFT") and "LEFT" or (anchor:find("RIGHT") and "RIGHT" or "CENTER"))
end

function F.Apply(btn)
	if not btn.rrf then return end
	local c = F.CacheCfg(btn)
	btn.last = {} -- everything on screen is painted again with the new look
	local w, h = G(btn, "frameW"), G(btn, "frameH")
	if btn.isMockBtn then
		btn:SetWidth(w)
		btn:SetHeight(h)
	end
	local tex = F.TexturePath(G(btn, "texture"))
	btn.health:SetStatusBarTexture(tex)
	btn.power:SetStatusBarTexture(tex)
	StyleText(btn, btn.nameText, "name")
	StyleText(btn, btn.hpText, "info")
	StyleText(btn, btn.statusText, "status")
	local nameAnchor = G(btn, "nameAnchor")
	local roleShift = (G(btn, "showRole") and nameAnchor:find("LEFT")) and 12 or 0
	PlaceText(btn.nameText, btn, nameAnchor, G(btn, "nameX") + roleShift, G(btn, "nameY"))
	PlaceText(btn.hpText, btn, G(btn, "infoAnchor"), G(btn, "infoX"), G(btn, "infoY"), btn.nameText)
	PlaceText(btn.statusText, btn, G(btn, "statusAnchor"), G(btn, "statusX"), G(btn, "statusY"), btn.nameText)
	local isz = G(btn, "iconSize")
	btn.roleIcon:SetWidth(isz - 2); btn.roleIcon:SetHeight(isz - 2)
	btn.roleIcon:ClearAllPoints(); btn.roleIcon:SetPoint("TOPLEFT", btn, "TOPLEFT", 3, -3)
	btn.marker:SetWidth(isz); btn.marker:SetHeight(isz)
	btn.marker:ClearAllPoints(); btn.marker:SetPoint("TOP", btn, "TOP", 0, -2)
	btn.leader:SetWidth(isz - 2); btn.leader:SetHeight(isz - 2)
	btn.leader:ClearAllPoints(); btn.leader:SetPoint("TOPLEFT", btn, "TOPLEFT", G(btn, "showRole") and 3 + isz or 3, -3)
	btn.readyIcon:SetWidth(isz + 6); btn.readyIcon:SetHeight(isz + 6)
	F.LayoutBars(btn) -- also lays out the auras
	if G(btn, "showUnitBorder") then btn.edge:Show() else btn.edge:Hide() end
	local st = ns.StyleOf(btn.ctx)
	btn.edge:SetBackdropBorderColor(st.edge[1], st.edge[2], st.edge[3], st.edge[4])
	btn.selEdge:SetBackdropBorderColor(st.sel[1], st.sel[2], st.sel[3], st.sel[4])
	-- values that do not change while painting
	btn.bg:SetVertexColor(0.08, 0.08, 0.08, c.bgAlpha)
	btn.statusText:SetTextColor(c.statusColor[1], c.statusColor[2], c.statusColor[3])
	btn.hpText:SetTextColor(c.infoColor[1], c.infoColor[2], c.infoColor[3])
	btn.heal:ClearAllPoints()
	btn.heal:SetPoint("TOPLEFT", btn.health:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
	btn.heal:SetPoint("BOTTOMLEFT", btn.health:GetStatusBarTexture(), "BOTTOMRIGHT", 0, 0)
end

---------------------------------------------------------------- painting
-- Every Paint function compares the new value with the one that is already on screen (btn.last) and only
-- calls the (slow) widget API when something changed. Settings come from btn.cfg.
local function HealthColor(c, d)
	local mode = c.healthColor
	if mode == "class" then return ClassColor(d.class) end
	if mode == "gradient" then
		local p = d.hp / d.hpmax
		if p > 0.5 then return (1 - p) * 2, 1, 0 end
		return 1, p * 2, 0
	end
	return 0.1, 0.85, 0.2
end

local STATUS_KEY = { off = "Offline", ghost = "Ghost", dead = "Dead" }

function F.PaintHealth(btn, d)
	local c, last = btn.cfg, btn.last
	local off = not d.connected
	local dead = d.dead
	local gray = off or dead
	local hpmax = d.hpmax
	local cur = d.hp
	if dead then cur = 0 elseif off then cur = hpmax end
	if last.hpmax ~= hpmax then
		btn.health:SetMinMaxValues(0, hpmax)
		last.hpmax = hpmax
	end
	if last.cur ~= cur then
		btn.health:SetValue(cur)
		last.cur = cur
	end
	local r, g, b
	if gray then r, g, b = 0.35, 0.35, 0.35 else r, g, b = HealthColor(c, d) end
	if last.r ~= r or last.g ~= g or last.b ~= b then
		btn.health:SetStatusBarColor(r, g, b, 1)
		last.r, last.g, last.b = r, g, b
	end

	-- incoming heal
	local heal = (not gray) and d.heal or 0
	if heal > 0 and cur < hpmax then
		local bw = (btn.health:GetWidth() or 0)
		if bw <= 0 then bw = c.frameW - 2 end
		local width = math.max(1, math.min(heal, hpmax - cur) / hpmax * bw)
		if last.healW ~= width then
			btn.heal:SetWidth(width)
			last.healW = width
		end
		if not last.healOn then
			btn.heal:Show()
			last.healOn = true
		end
	elseif last.healOn ~= false then
		btn.heal:Hide()
		last.healOn = false
		last.healW = nil
	end

	-- name colour
	local nr, ng, nb
	if gray then
		nr, ng, nb = 0.6, 0.6, 0.6
	elseif c.nameColor == "class" then
		nr, ng, nb = ClassColor(d.class)
	elseif c.nameColor == "custom" then
		local cc = c.nameCustom
		nr, ng, nb = cc[1], cc[2], cc[3]
	else
		nr, ng, nb = 1, 1, 1
	end
	if last.nr ~= nr or last.ng ~= ng or last.nb ~= nb then
		btn.nameText:SetTextColor(nr, ng, nb)
		last.nr, last.ng, last.nb = nr, ng, nb
	end

	-- status text (offline / ghost / dead) and health text are separate elements
	local status = (off and "off") or (d.ghost and "ghost") or (dead and "dead") or false
	if last.status ~= status then
		btn.statusText:SetText(status and L[STATUS_KEY[status]] or "")
		last.status = status
	end

	-- the text depends on one number only: skip the string work when it did not change
	local mode = c.healthText
	local key = -1
	if not status and hpmax and hpmax > 0 then
		if mode == "percent" then key = math.floor(d.hp / hpmax * 100 + 0.5)
		elseif mode == "deficit" then key = hpmax - d.hp
		elseif mode == "current" then key = d.hp
		else key = -2 end
	end
	if last.htKey ~= key then
		last.htKey = key
		local text = ""
		if key >= 0 then
			if mode == "percent" then text = key .. "%"
			elseif mode == "deficit" then
				text = key > 0 and ("-" .. (c.healthFull and tostring(key) or Abbrev(key))) or ""
			else text = c.healthFull and tostring(key) or Abbrev(key) end
		end
		btn.hpText:SetText(text)
	end
end

function F.PaintPower(btn, d)
	if btn.powerOn ~= PowerShown(btn, d) then F.LayoutBars(btn) end
	if not btn.powerOn then return end
	local last = btn.last
	local pm = math.max(d.powermax or 1, 1)
	if last.pm ~= pm then
		btn.power:SetMinMaxValues(0, pm)
		last.pm = pm
	end
	local p = d.power or 0
	if last.p ~= p then
		btn.power:SetValue(p)
		last.p = p
	end
	local r, g, b = d.pr or 0.2, d.pg or 0.4, d.pb or 0.9
	if last.pr ~= r or last.pg ~= g or last.pb ~= b then
		btn.power:SetStatusBarColor(r, g, b, 1)
		last.pr, last.pg, last.pb = r, g, b
	end
end

function F.PaintName(btn, d)
	local c, last = btn.cfg, btn.last
	local maxw = c.frameW - 6 - math.abs(c.nameX)
	if c.nameAnchor:find("LEFT") and c.showRole then maxw = maxw - 12 end
	local name = d.name or ""
	if last.name == name and last.maxw == maxw then return end
	last.name, last.maxw = name, maxw
	Fit(btn.nameText, name, maxw)
end

function F.PaintIcons(btn, d)
	local c, last = btn.cfg, btn.last
	-- role
	local role = (c.showRole and d.role and (d.role ~= "DAMAGER" or c.showDps)) and d.role or false
	if last.role ~= role then
		if role then
			local co = ROLE_COORDS[role]
			btn.roleIcon:SetTexCoord(co[1], co[2], co[3], co[4])
			btn.roleIcon:Show()
		else
			btn.roleIcon:Hide()
		end
		last.role = role
	end
	-- raid marker
	local marker = (c.showMarkers and d.marker) or false
	if last.marker ~= marker then
		if marker then
			if SetRaidTargetIconTexture then SetRaidTargetIconTexture(btn.marker, marker) end
			btn.marker:Show()
		else
			btn.marker:Hide()
		end
		last.marker = marker
	end
	-- leader / assistant
	local lk = false
	if c.showLeader and (d.leader or d.guide or d.assist) then
		lk = (d.guide and not d.leader) and "guide" or (d.leader and "leader" or "assist")
	end
	if last.lk ~= lk then
		if lk == "guide" then
			btn.leader:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
			btn.leader:SetTexCoord(0, 0.296875, 0.015625, 0.3125)
			btn.leader:Show()
		elseif lk then
			btn.leader:SetTexture(lk == "leader" and "Interface\\GroupFrame\\UI-Group-LeaderIcon" or "Interface\\GroupFrame\\UI-GROUP-AssistantIcon")
			btn.leader:SetTexCoord(0, 1, 0, 1)
			btn.leader:Show()
		else
			btn.leader:Hide()
		end
		last.lk = lk
	end
	-- ready check
	local rc = (c.showReady and d.ready and READY_TEX[d.ready]) or false
	if last.rc ~= rc then
		if rc then
			btn.readyIcon:SetTexture(rc)
			btn.readyIcon:Show()
		else
			btn.readyIcon:Hide()
		end
		last.rc = rc
	end
end

function F.PaintBorders(btn, d)
	local c, last = btn.cfg, btn.last
	local sel = (c.showSelection and d.selected) and true or false
	if last.sel ~= sel then
		if sel then btn.selEdge:Show() else btn.selEdge:Hide() end
		last.sel = sel
	end
	local agg = (c.showAggro and (d.threat or 0) >= 2) and true or false
	if last.agg ~= agg then
		if agg then btn.aggroEdge:Show() else btn.aggroEdge:Hide() end
		last.agg = agg
	end
	local dt = (c.dispelGlow and d.dispelType and DEBUFF_COLOR[d.dispelType]) and d.dispelType or false
	if last.dt ~= dt then
		if dt then
			local col = DEBUFF_COLOR[dt]
			btn.dispelEdge:SetBackdropBorderColor(col[1], col[2], col[3], 1)
			btn.dispelEdge:Show()
			btn.glow:SetGradientAlpha("HORIZONTAL", col[1], col[2], col[3], 0, col[1], col[2], col[3], 0.7)
			btn.glow:SetWidth(math.max(8, c.frameW / 3))
			btn.glow:Show()
		else
			btn.dispelEdge:Hide()
			btn.glow:Hide()
		end
		last.dt = dt
	end
	local alpha = (d.inRange == false) and c.fadeOut or 1
	if last.alpha ~= alpha then
		btn:SetAlpha(alpha)
		last.alpha = alpha
	end
end

local function HideAura(a)
	a:Hide()
	a.on = false
	a.pIcon, a.pExp, a.pDur, a.pCnt, a.pType = nil, nil, nil, nil, nil
end

local function PaintAuraList(btn, name, list, maxKey)
	local frames = btn[name]
	local c = btn.cfg
	local n = list and math.min(list.n, 6, c[maxKey]) or 0
	local showCd, showStacks = c.showCooldown, c.showStacks
	for i = 1, n do
		local e = list[i]
		local a = GetAura(btn, name, i)
		a.helpful = (name == "buffs")
		a.auraIndex, a.auraName, a.auraType, a.auraExp, a.auraDur = e.index, e.name, e.btype, e.exp, e.dur
		if a.pIcon ~= e.icon then
			a.icon:SetTexture(e.icon)
			a.pIcon = e.icon
		end
		local bt = e.btype or false
		if a.pType ~= bt then
			local col = bt and DEBUFF_COLOR[bt]
			if col then a.border:SetVertexColor(col[1], col[2], col[3], 1) else a.border:SetVertexColor(0, 0, 0, 1) end
			a.pType = bt
		end
		local cnt = (showStacks and e.count and e.count > 1) and e.count or 0
		if a.pCnt ~= cnt then
			a.count:SetText(cnt > 0 and cnt or "")
			a.pCnt = cnt
		end
		if a.cd then
			if showCd and e.dur and e.dur > 0 and e.exp and e.exp > 0 then
				-- restarting a cooldown resets its animation: only when the aura was really refreshed
				if a.pExp ~= e.exp or a.pDur ~= e.dur or not a.cdOn then
					a.cd:SetCooldown(e.exp - e.dur, e.dur)
					a.cd:Show()
					a.cdOn = true
					a.pExp, a.pDur = e.exp, e.dur
				end
			elseif a.cdOn then
				a.cd:Hide()
				a.cdOn = false
				a.pExp, a.pDur = nil, nil
			end
		end
		if not a.on then
			a:Show()
			a.on = true
		end
	end
	for i = n + 1, 6 do
		local a = frames[i]
		if a and a.on then HideAura(a) end
	end
end

function F.PaintAuras(btn, d)
	PaintAuraList(btn, "buffs", d.buffs, "buffMax")
	PaintAuraList(btn, "debuffs", d.debuffs, "debuffMax")
	PaintAuraList(btn, "dispels", d.dispels, "dispelMax")
end

local function Clear(btn)
	btn.cur = nil
	btn.last = {}
	btn.nameText:SetText("")
	btn.statusText:SetText("")
	btn.hpText:SetText("")
	btn.health:SetValue(0)
	btn.heal:Hide()
	btn.roleIcon:Hide(); btn.marker:Hide(); btn.leader:Hide(); btn.readyIcon:Hide()
	btn.selEdge:Hide(); btn.aggroEdge:Hide(); btn.dispelEdge:Hide(); btn.glow:Hide()
	for _, name in ipairs(AURA_LISTS) do
		for i = 1, 6 do
			local a = btn[name][i]
			if a then HideAura(a) end
		end
	end
end

function F.Data(btn)
	if btn.mock then return btn.mock end
	if not btn.unit then return nil end
	return ns.Data.Query(btn.unit, btn.d)
end

function F.UpdateAll(btn)
	if not btn.rrf then return end
	local d = F.Data(btn)
	if not d or not d.exists then Clear(btn) return end
	btn.cur = d
	if not btn.mock then ns.Data.QueryAuras(btn.unit, d, btn.cfg) end
	F.PaintHealth(btn, d)
	F.PaintPower(btn, d)
	F.PaintName(btn, d)
	F.PaintIcons(btn, d)
	F.PaintBorders(btn, d)
	F.PaintAuras(btn, d)
end

---------------------------------------------------------------- click menu (right click)
local dropdown
local function MenuInit(self)
	local btn = self.rrfButton
	local unit = btn and btn.unit
	if not unit then return end
	local menu, name, id
	if UnitIsUnit(unit, "player") then
		menu = "SELF"
	elseif UnitIsPlayer(unit) then
		id = UnitInRaid(unit)
		if id then
			menu = "RAID_PLAYER"
			name = GetRaidRosterInfo(id + 1)
		elseif UnitInParty(unit) then
			menu = "PARTY"
		else
			menu = "PLAYER"
		end
	end
	if menu then UnitPopup_ShowMenu(self, menu, unit, name, id) end
end

function F.Menu(btn)
	if not dropdown then
		dropdown = CreateFrame("Frame", "RetailRaidFramesDropDown", UIParent, "UIDropDownMenuTemplate")
		UIDropDownMenu_Initialize(dropdown, MenuInit, "MENU")
	end
	dropdown.rrfButton = btn
	ToggleDropDownMenu(1, nil, dropdown, "cursor", 0, 0)
end

---------------------------------------------------------------- secure template hooks (called from Template.xml)
local function Register(btn)
	for _, b in ipairs(buttons) do if b == btn then return end end
	buttons[#buttons + 1] = btn
end
F.Register = Register

function RetailRaidFrames_UnitButton_OnLoad(self)
	local header = self:GetParent()
	self.ctx = header and header.rrfCtx or "raid"
	F.Setup(self)
	Register(self)
	self:RegisterForClicks("AnyUp")
	self.menu = F.Menu
	if ClickCastFrames then ClickCastFrames[self] = true end
	-- buttons that are hidden are not repainted by events: bring them up to date when they appear
	self:HookScript("OnShow", function(b) F.Mark(b, "dF") end)
end

function RetailRaidFrames_UnitButton_OnAttributeChanged(self, name, value)
	if name == "unit" then
		F.SetUnit(self, value)
	end
end

-- Aura frames stay mouse-transparent (clicks must reach the unit button), so the tooltip is found by
-- hit-testing the icons while the cursor is over the unit button.
local hover

local function ShowUnitTip(btn)
	if btn.mock then
		GameTooltip_SetDefaultAnchor(GameTooltip, btn)
		GameTooltip:SetText(btn.mock.name or "?")
		GameTooltip:AddLine(ns.L["Test player"], 0.6, 0.8, 1)
		GameTooltip:Show()
	elseif btn.unit and UnitExists(btn.unit) then
		GameTooltip_SetDefaultAnchor(GameTooltip, btn)
		GameTooltip:SetUnit(btn.unit)
		GameTooltip:Show()
	end
end

local function ShowAuraTip(btn, a)
	GameTooltip:SetOwner(a, "ANCHOR_BOTTOMRIGHT")
	if btn.mock then
		GameTooltip:SetText(a.auraName or "?", 1, 1, 1)
		GameTooltip:AddLine(a.auraType or (a.helpful and ns.L["Buff"] or ns.L["Debuff"]), 0.7, 0.8, 1)
		if a.auraExp and a.auraDur and a.auraDur > 0 then
			local left = math.max(0, a.auraExp - GetTime())
			GameTooltip:AddLine(string.format(ns.L["%d sec remaining"], left), 1, 0.82, 0)
		end
		GameTooltip:AddLine(ns.L["Test player"], 0.5, 0.5, 0.5)
	elseif btn.unit and a.auraIndex then
		if a.helpful then GameTooltip:SetUnitBuff(btn.unit, a.auraIndex) else GameTooltip:SetUnitDebuff(btn.unit, a.auraIndex) end
	end
	GameTooltip:Show()
end

local function AuraUnderCursor(btn)
	for _, name in ipairs(AURA_LISTS) do
		local frames = btn[name]
		for i = 1, 6 do
			local a = frames[i]
			if a and a:IsShown() and MouseIsOver(a) then return a end
		end
	end
end

function RetailRaidFrames_UnitButton_OnEnter(self)
	hover = self
	self.hoverAura = nil
	ShowUnitTip(self)
end

function RetailRaidFrames_UnitButton_OnLeave(self)
	if hover == self then hover = nil end
	self.hoverAura = nil
	GameTooltip:Hide()
end

local hoverAcc = 0
local hoverFrame = CreateFrame("Frame")
hoverFrame:SetScript("OnUpdate", function(_, dt)
	if not hover then return end
	hoverAcc = hoverAcc + dt
	if hoverAcc < 0.05 then return end
	hoverAcc = 0
	local btn = hover
	if not btn:IsShown() then hover = nil return end
	local a = AuraUnderCursor(btn)
	if a ~= btn.hoverAura then
		btn.hoverAura = a
		if a then ShowAuraTip(btn, a) else ShowUnitTip(btn) end
	end
end)

---------------------------------------------------------------- events
-- Events only mark what is out of date on the affected buttons; one small update loop repaints the
-- marked buttons (so ten UNIT_HEALTH events in one frame cost one repaint, not ten).
-- Flags on a button: dF everything, dH health, dP power, dT threat, dA auras, dB borders, dI icons.
local Tune = { flush = 0.05, aura = 0.1, slices = 5 }
local function RefreshTune()
	if ns.Get("perfMode") then
		Tune.flush, Tune.aura, Tune.slices = 0.1, 0.3, 10
	else
		Tune.flush, Tune.aura, Tune.slices = 0.05, 0.1, 5
	end
end
F.Tune = Tune
ns.On("DB_READY", RefreshTune)

-- unit token -> the buttons that show it (kept up to date by the "unit" attribute)
local byUnit = {}

local function SetButtonUnit(btn, unit)
	local old = btn.unit
	if old and byUnit[old] then
		local list = byUnit[old]
		for i = #list, 1, -1 do
			if list[i] == btn then table.remove(list, i) end
		end
	end
	btn.unit = unit
	if unit and not btn.mock then
		local list = byUnit[unit]
		if not list then list = {}; byUnit[unit] = list end
		list[#list + 1] = btn
	end
end

local queue, queued = {}, 0
local flusher = CreateFrame("Frame")
flusher:Hide()

local function Mark(btn, flag)
	btn[flag] = true
	if not btn.queued then
		btn.queued = true
		queued = queued + 1
		queue[queued] = btn
		flusher:Show()
	end
end
F.Mark = Mark

local function MarkUnit(unit, flag)
	local list = unit and byUnit[unit]
	if not list then return end
	for i = 1, #list do Mark(list[i], flag) end
end

local function ClearFlags(b)
	b.dF, b.dH, b.dP, b.dT, b.dA, b.dB, b.dI = nil, nil, nil, nil, nil, nil, nil
end

-- repaints one marked button; returns true when the auras still have to wait for their turn
local function Process(b, now)
	local unit = b.unit
	if not unit or b.mock or not b:IsVisible() then
		ClearFlags(b) -- a hidden button is fully repainted when it is shown again (OnShow)
		return false
	end
	if b.dF then
		ClearFlags(b)
		F.UpdateAll(b)
		return false
	end
	if not UnitExists(unit) then
		ClearFlags(b)
		return false
	end
	local d = b.d
	if not d.exists then
		ClearFlags(b)
		F.UpdateAll(b)
		return false
	end
	b.cur = b.cur or d
	local Data = ns.Data
	if b.dH then
		b.dH = nil
		Data.QueryHealth(unit, d)
		F.PaintHealth(b, d)
	end
	if b.dP then
		b.dP = nil
		Data.QueryPower(unit, d)
		F.PaintPower(b, d)
	end
	if b.dT then
		b.dT = nil
		Data.QueryThreat(unit, d)
		b.dB = true
	end
	local wait = false
	if b.dA then
		if now >= (b.auraDue or 0) then
			b.dA = nil
			b.auraDue = now + Tune.aura
			Data.QueryAuras(unit, d, b.cfg)
			F.PaintAuras(b, d)
			b.dB = true
		else
			wait = true -- too soon after the last aura update: the next flush takes it
		end
	end
	if b.dB then
		b.dB = nil
		F.PaintBorders(b, d)
	end
	if b.dI then
		b.dI = nil
		F.PaintIcons(b, d)
	end
	return wait
end

function F.Flush()
	local now = GetTime()
	local n, keep = queued, 0
	for i = 1, n do
		local b = queue[i]
		queue[i] = nil
		b.queued = false
		if Process(b, now) then
			keep = keep + 1
			queue[keep] = b
			b.queued = true
		end
	end
	queued = keep
	if keep == 0 then flusher:Hide() end
end

local flushAcc = 0
flusher:SetScript("OnUpdate", function(_, dt)
	flushAcc = flushAcc + dt
	if flushAcc < Tune.flush then return end
	flushAcc = 0
	F.Flush()
end)

local function health(_, unit) MarkUnit(unit, "dH") end
local function power(_, unit) MarkUnit(unit, "dP") end

local function MarkAll(flag)
	for _, b in ipairs(buttons) do
		if b.unit and not b.mock and b:IsVisible() then Mark(b, flag) end
	end
end
local function everything() MarkAll("dF") end

for _, ev in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_FLAGS" }) do ns.Event(ev, health) end
for _, ev in ipairs({ "UNIT_MANA", "UNIT_RAGE", "UNIT_ENERGY", "UNIT_RUNIC_POWER", "UNIT_FOCUS", "UNIT_MAXMANA", "UNIT_MAXRAGE",
	"UNIT_MAXENERGY", "UNIT_MAXRUNIC_POWER", "UNIT_MAXFOCUS", "UNIT_DISPLAYPOWER" }) do ns.Event(ev, power) end
ns.Event("UNIT_AURA", function(_, unit) MarkUnit(unit, "dA") end)
ns.Event("UNIT_NAME_UPDATE", function(_, unit) MarkUnit(unit, "dF") end)
ns.Event("UNIT_THREAT_SITUATION_UPDATE", function(_, unit)
	if unit then MarkUnit(unit, "dT") else MarkAll("dT") end
end)

-- target / marker / ready check: look at the one value that can have changed and mark only what differs
local function Rescan(field, query, flag)
	for _, b in ipairs(buttons) do
		if b.unit and not b.mock and b.cur and b.d.exists and b:IsVisible() then
			local v = query(b.unit)
			if v ~= b.d[field] then
				b.d[field] = v
				Mark(b, flag)
			end
		end
	end
end
local function targetOf(unit) return UnitIsUnit(unit, "target") and true or false end
local function markerOf(unit) return GetRaidTargetIndex(unit) end
local function readyOf(unit) return GetReadyCheckStatus and GetReadyCheckStatus(unit) or nil end
local function rescanTarget() Rescan("selected", targetOf, "dB") end
local function rescanMarkers() Rescan("marker", markerOf, "dI") end
local function rescanReady() Rescan("ready", readyOf, "dI") end

ns.Event("PLAYER_TARGET_CHANGED", rescanTarget)
ns.Event("RAID_TARGET_UPDATE", rescanMarkers)
ns.Event("READY_CHECK", rescanReady)
ns.Event("READY_CHECK_CONFIRM", rescanReady)
for _, ev in ipairs({ "PARTY_LEADER_CHANGED", "PLAYER_ROLES_ASSIGNED", "RAID_ROSTER_UPDATE", "PARTY_MEMBERS_CHANGED",
	"PLAYER_ENTERING_WORLD", "PARTY_MEMBER_ENABLE", "PARTY_MEMBER_DISABLE" }) do ns.Event(ev, everything) end
ns.Event("READY_CHECK_FINISHED", function()
	rescanReady()
	-- ready icons stay for a few seconds like in retail
	F.readyHideAt = GetTime() + 6
end)

function F.RefreshAll(reapply)
	for _, btn in ipairs(buttons) do
		if reapply then F.Apply(btn) end
		F.UpdateAll(btn)
	end
end

-- range polling (no event exists for it in 3.3.5): every step a slice of the buttons is checked,
-- a full round takes about a quarter of a second (half a second in the performance mode)
local STEP = 0.05
local acc, cursor = 0, 0
local poll = CreateFrame("Frame")
poll:SetScript("OnUpdate", function(_, dt)
	acc = acc + dt
	if acc < STEP then return end
	acc = 0
	local n = #buttons
	if n > 0 then
		local per = math.max(1, math.ceil(n / Tune.slices))
		for _ = 1, per do
			cursor = cursor % n + 1
			local b = buttons[cursor]
			if b.unit and not b.mock and b.cur and b.d.exists and b:IsVisible() and UnitExists(b.unit) then
				local old = b.d.inRange
				ns.Data.QueryRange(b.unit, b.d)
				if old ~= b.d.inRange then Mark(b, "dB") end
			end
		end
	end
	if F.readyHideAt and GetTime() >= F.readyHideAt then
		F.readyHideAt = nil
		rescanReady()
	end
end)

ns.On("SETTING_CHANGED", function(key)
	if key and key:sub(1, 4) == "mock" and key ~= "mockKind" then return end
	if key == "perfMode" or key == "*" then RefreshTune() end
	F.RefreshAll(true)
end)

-- called from the secure template
function F.SetUnit(btn, unit)
	SetButtonUnit(btn, unit)
	if btn.rrf then F.UpdateAll(btn) end
end
