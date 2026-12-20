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
local function PowerShown(btn, d)
	local mode = G(btn, "powerMode")
	if mode == "all" then return true end
	if mode == "healer" then return d and d.role == "HEALER" end
	return false
end

local GROW = { LEFT = { -1, 0 }, RIGHT = { 1, 0 }, UP = { 0, 1 }, DOWN = { 0, -1 } }
local AURA_GROUPS = {
	{ "buffs", "buff" }, { "debuffs", "debuff" }, { "dispels", "dispel" },
}

-- icons never need to cover the resource bar: bottom anchored groups are lifted above it
function F.LayoutAuras(btn)
	local avoid = G(btn, "auraAvoidPower") and btn.powerOn
	local lift = avoid and (G(btn, "powerH") + 1) or 0
	for _, def in ipairs(AURA_GROUPS) do
		local name, prefix = def[1], def[2]
		local size = G(btn, prefix .. "Size")
		local anchor = G(btn, prefix .. "Anchor")
		local grow = GROW[G(btn, prefix .. "Grow")] or GROW.LEFT
		local ox, oy = G(btn, prefix .. "X"), G(btn, prefix .. "Y")
		local ix = anchor:find("LEFT") and 2 or (anchor:find("RIGHT") and -2 or 0)
		local iy = anchor:find("TOP") and -2 or (anchor:find("BOTTOM") and 2 + lift or 0)
		local list = btn[name]
		local flags = "OUTLINE"
		local sz = G(btn, "stackSize")
		if sz <= 0 then sz = math.max(7, math.floor(size * 0.7)) end
		for i = 1, 6 do
			local a = list[i]
			if not a then a = NewAura(btn); list[i] = a end
			a:SetWidth(size)
			a:SetHeight(size)
			a:ClearAllPoints()
			a:SetPoint(anchor, btn, anchor, ix + ox + grow[1] * (i - 1) * (size + 1), iy + oy + grow[2] * (i - 1) * (size + 1))
			a.count:SetFont(F.FontPath(G(btn, "infoFont")), sz, flags)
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
end

---------------------------------------------------------------- painting
local function HealthColor(btn, d)
	local mode = G(btn, "healthColor")
	if mode == "class" then return ClassColor(d.class) end
	if mode == "gradient" then
		local p = d.hp / d.hpmax
		if p > 0.5 then return (1 - p) * 2, 1, 0 end
		return 1, p * 2, 0
	end
	return 0.1, 0.85, 0.2
end

function F.PaintHealth(btn, d)
	local off = not d.connected
	local cur = d.hp
	if d.dead then cur = 0 elseif off then cur = d.hpmax end
	btn.health:SetMinMaxValues(0, d.hpmax)
	btn.health:SetValue(cur)
	local r, g, b
	if off or d.dead then r, g, b = 0.35, 0.35, 0.35 else r, g, b = HealthColor(btn, d) end
	btn.health:SetStatusBarColor(r, g, b, 1)
	local ba = G(btn, "bgAlpha")
	btn.bg:SetVertexColor(0.08, 0.08, 0.08, ba)

	-- incoming heal
	local heal = (not off and not d.dead) and d.heal or 0
	if heal > 0 and cur < d.hpmax then
		local bw = (btn.health:GetWidth() or 0)
		if bw <= 0 then bw = G(btn, "frameW") - 2 end
		local width = math.max(1, math.min(heal, d.hpmax - cur) / d.hpmax * bw)
		btn.heal:ClearAllPoints()
		btn.heal:SetPoint("TOPLEFT", btn.health:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
		btn.heal:SetPoint("BOTTOMLEFT", btn.health:GetStatusBarTexture(), "BOTTOMRIGHT", 0, 0)
		btn.heal:SetWidth(width)
		btn.heal:Show()
	else
		btn.heal:Hide()
	end

	-- name colour
	if off or d.dead then
		btn.nameText:SetTextColor(0.6, 0.6, 0.6)
	elseif G(btn, "nameColor") == "class" then
		btn.nameText:SetTextColor(ClassColor(d.class))
	elseif G(btn, "nameColor") == "custom" then
		local c = G(btn, "nameCustom")
		btn.nameText:SetTextColor(c[1], c[2], c[3])
	else
		btn.nameText:SetTextColor(1, 1, 1)
	end

	-- status text (offline / ghost / dead) and health text are separate elements
	local status = ""
	if off then status = L["Offline"]
	elseif d.ghost then status = L["Ghost"]
	elseif d.dead then status = L["Dead"] end
	btn.statusText:SetText(status)
	local sc = G(btn, "statusColor")
	btn.statusText:SetTextColor(sc[1], sc[2], sc[3])

	local mode, text = G(btn, "healthText"), ""
	if status ~= "" or not d.hpmax or d.hpmax <= 0 then text = ""
	elseif mode == "percent" then text = math.floor(d.hp / d.hpmax * 100 + 0.5) .. "%"
	elseif mode == "deficit" then
		local def = d.hpmax - d.hp
		text = def > 0 and ("-" .. (G(btn, "healthFull") and tostring(def) or Abbrev(def))) or ""
	elseif mode == "current" then text = G(btn, "healthFull") and tostring(d.hp) or Abbrev(d.hp) end
	btn.hpText:SetText(text)
	local ic = G(btn, "infoColor")
	btn.hpText:SetTextColor(ic[1], ic[2], ic[3])
end

function F.PaintPower(btn, d)
	if btn.powerOn ~= PowerShown(btn, d) then F.LayoutBars(btn) end
	if not btn.powerOn then return end
	btn.power:SetMinMaxValues(0, math.max(d.powermax or 1, 1))
	btn.power:SetValue(d.power or 0)
	btn.power:SetStatusBarColor(d.pr or 0.2, d.pg or 0.4, d.pb or 0.9, 1)
end

function F.PaintName(btn, d)
	local maxw = G(btn, "frameW") - 6 - math.abs(G(btn, "nameX"))
	if G(btn, "nameAnchor"):find("LEFT") and G(btn, "showRole") then maxw = maxw - 12 end
	Fit(btn.nameText, d.name or "", maxw)
end

function F.PaintIcons(btn, d)
	-- role
	local role = d.role
	if G(btn, "showRole") and role and (role ~= "DAMAGER" or G(btn, "showDps")) then
		local c = ROLE_COORDS[role]
		btn.roleIcon:SetTexCoord(c[1], c[2], c[3], c[4])
		btn.roleIcon:Show()
	else
		btn.roleIcon:Hide()
	end
	-- raid marker
	if G(btn, "showMarkers") and d.marker then
		if SetRaidTargetIconTexture then SetRaidTargetIconTexture(btn.marker, d.marker) end
		btn.marker:Show()
	else
		btn.marker:Hide()
	end
	-- leader / assistant
	if G(btn, "showLeader") and (d.leader or d.guide or d.assist) then
		if d.guide and not d.leader then
			btn.leader:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
			btn.leader:SetTexCoord(0, 0.296875, 0.015625, 0.3125)
		else
			btn.leader:SetTexture(d.leader and "Interface\\GroupFrame\\UI-Group-LeaderIcon" or "Interface\\GroupFrame\\UI-GROUP-AssistantIcon")
			btn.leader:SetTexCoord(0, 1, 0, 1)
		end
		btn.leader:Show()
	else
		btn.leader:Hide()
	end
	-- ready check
	local rc = G(btn, "showReady") and d.ready and READY_TEX[d.ready]
	if rc then
		btn.readyIcon:SetTexture(rc)
		btn.readyIcon:Show()
	else
		btn.readyIcon:Hide()
	end
end

function F.PaintBorders(btn, d)
	if G(btn, "showSelection") and d.selected then btn.selEdge:Show() else btn.selEdge:Hide() end
	if G(btn, "showAggro") and (d.threat or 0) >= 2 then btn.aggroEdge:Show() else btn.aggroEdge:Hide() end
	local c = G(btn, "dispelGlow") and d.dispelType and DEBUFF_COLOR[d.dispelType]
	if c then
		btn.dispelEdge:SetBackdropBorderColor(c[1], c[2], c[3], 1)
		btn.dispelEdge:Show()
		btn.glow:SetGradientAlpha("HORIZONTAL", c[1], c[2], c[3], 0, c[1], c[2], c[3], 0.7)
		btn.glow:SetWidth(math.max(8, G(btn, "frameW") / 3))
		btn.glow:Show()
	else
		btn.dispelEdge:Hide()
		btn.glow:Hide()
	end
	btn:SetAlpha(d.inRange == false and G(btn, "fadeOut") or 1)
end

local function PaintAuraList(btn, name, list, maxKey)
	local frames = btn[name]
	local n = list and math.min(list.n, 6, G(btn, maxKey)) or 0
	local now = GetTime()
	local showCd, showStacks = G(btn, "showCooldown"), G(btn, "showStacks")
	for i = 1, 6 do
		local a = frames[i]
		if a then
			if i <= n then
				local e = list[i]
				a.icon:SetTexture(e.icon)
				a.helpful = (name == "buffs")
				a.auraIndex, a.auraName, a.auraType, a.auraExp, a.auraDur = e.index, e.name, e.btype, e.exp, e.dur
				if e.btype and DEBUFF_COLOR[e.btype] then
					local c = DEBUFF_COLOR[e.btype]
					a.border:SetVertexColor(c[1], c[2], c[3], 1)
				else
					a.border:SetVertexColor(0, 0, 0, 1)
				end
				if showStacks and e.count and e.count > 1 then a.count:SetText(e.count) else a.count:SetText("") end
				if a.cd then
					if showCd and e.dur and e.dur > 0 and e.exp and e.exp > 0 then
						a.cd:SetCooldown(e.exp - e.dur, e.dur)
						a.cd:Show()
					else
						a.cd:Hide()
					end
				end
				a:Show()
			else
				a:Hide()
			end
		end
	end
end

function F.PaintAuras(btn, d)
	PaintAuraList(btn, "buffs", d.buffs, "buffMax")
	PaintAuraList(btn, "debuffs", d.debuffs, "debuffMax")
	PaintAuraList(btn, "dispels", d.dispels, "dispelMax")
end

local function Clear(btn)
	btn.cur = nil
	btn.nameText:SetText("")
	btn.statusText:SetText("")
	btn.hpText:SetText("")
	btn.health:SetValue(0)
	btn.heal:Hide()
	btn.roleIcon:Hide(); btn.marker:Hide(); btn.leader:Hide(); btn.readyIcon:Hide()
	btn.selEdge:Hide(); btn.aggroEdge:Hide(); btn.dispelEdge:Hide(); btn.glow:Hide()
	for _, name in ipairs(AURA_LISTS) do
		for i = 1, 6 do if btn[name][i] then btn[name][i]:Hide() end end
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
	if not btn.mock then ns.Data.QueryAuras(btn.unit, d, btn.ctx) end
	F.PaintHealth(btn, d)
	F.PaintPower(btn, d)
	F.PaintName(btn, d)
	F.PaintIcons(btn, d)
	F.PaintBorders(btn, d)
	F.PaintAuras(btn, d)
end

function F.RefreshAll(reapply)
	for _, btn in ipairs(buttons) do
		if reapply then F.Apply(btn) end
		F.UpdateAll(btn)
	end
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
end

function RetailRaidFrames_UnitButton_OnAttributeChanged(self, name, value)
	if name == "unit" then
		self.unit = value
		if self.rrf then F.UpdateAll(self) end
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
local function ForUnit(unit, fn, ...)
	for _, b in ipairs(buttons) do
		if b.unit == unit and not b.mock then fn(b, ...) end
	end
end

local function WithData(unit, query, paint)
	ForUnit(unit, function(b)
		if not UnitExists(unit) then return end
		b.cur = b.cur or b.d
		local d = b.d
		if not d.exists then F.UpdateAll(b) return end
		query(unit, d)
		paint(b, d)
	end)
end

local function health(_, unit)
	WithData(unit, ns.Data.QueryHealth, function(b, d) F.PaintHealth(b, d) F.PaintBorders(b, d) end)
end
local function power(_, unit)
	WithData(unit, ns.Data.QueryPower, F.PaintPower)
end
local function aura(_, unit)
	ForUnit(unit, function(b)
		if not UnitExists(unit) then return end
		if not b.d.exists then F.UpdateAll(b) return end
		ns.Data.QueryAuras(unit, b.d, b.ctx)
		F.PaintAuras(b, b.d)
		F.PaintBorders(b, b.d)
	end)
end
local function full(_, unit)
	ForUnit(unit, F.UpdateAll)
end
local function everything() F.RefreshAll(false) end

for _, ev in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_FLAGS" }) do ns.Event(ev, health) end
for _, ev in ipairs({ "UNIT_MANA", "UNIT_RAGE", "UNIT_ENERGY", "UNIT_RUNIC_POWER", "UNIT_FOCUS", "UNIT_MAXMANA", "UNIT_MAXRAGE",
	"UNIT_MAXENERGY", "UNIT_MAXRUNIC_POWER", "UNIT_MAXFOCUS", "UNIT_DISPLAYPOWER" }) do ns.Event(ev, power) end
ns.Event("UNIT_AURA", aura)
ns.Event("UNIT_NAME_UPDATE", full)
ns.Event("UNIT_THREAT_SITUATION_UPDATE", function(_, unit)
	if unit then full(_, unit) else everything() end
end)
for _, ev in ipairs({ "PLAYER_TARGET_CHANGED", "RAID_TARGET_UPDATE", "READY_CHECK", "READY_CHECK_CONFIRM", "PARTY_LEADER_CHANGED",
	"PLAYER_ROLES_ASSIGNED", "RAID_ROSTER_UPDATE", "PARTY_MEMBERS_CHANGED", "PLAYER_ENTERING_WORLD", "PARTY_MEMBER_ENABLE",
	"PARTY_MEMBER_DISABLE" }) do ns.Event(ev, everything) end
ns.Event("READY_CHECK_FINISHED", function()
	everything()
	-- ready icons stay for a few seconds like in retail
	F.readyHideAt = GetTime() + 6
end)

-- range polling (no event exists for it in 3.3.5)
local acc = 0
local poll = CreateFrame("Frame")
poll:SetScript("OnUpdate", function(_, dt)
	acc = acc + dt
	if acc < 0.25 then return end
	acc = 0
	for _, b in ipairs(buttons) do
		if b.unit and not b.mock and b.cur and b.d.exists and UnitExists(b.unit) then
			local old = b.d.inRange
			ns.Data.QueryRange(b.unit, b.d)
			if old ~= b.d.inRange then F.PaintBorders(b, b.d) end
		end
	end
	if F.readyHideAt and GetTime() >= F.readyHideAt then
		F.readyHideAt = nil
		everything()
	end
end)

ns.On("SETTING_CHANGED", function(key)
	if key and key:sub(1, 4) == "mock" and key ~= "mockKind" then return end
	F.RefreshAll(true)
end)
