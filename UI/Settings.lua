-- Retail Raid Frames: settings window (flat "modern" style, side navigation, separate Raid / Party profiles)
local ADDON, ns = ...
local S = {}
ns.Settings = S
local W = ns.Widgets
local C = W.C
local Get, Set, L = ns.Get, ns.Set, ns.L

local WIDTH, HEIGHT, NAV_W, TOP_H = 820, 600, 196, 46
local COL_W, COL_GAP = 262, 22
local CONTENT_W = COL_W * 2 + COL_GAP
local frame, body, pageCache, navButtons, ctxButtons, navLabels, current
S.ctx = "raid"

local function pct(v) return math.floor(v * 100 + 0.5) .. "%" end
local function px(v) return v .. " px" end
local function ctxName(ctx) return ctx == "party" and L["Party"] or L["Raid"] end

---------------------------------------------------------------- row helpers
local ANCHORS = { "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }
local INFO_ANCHORS = { "BELOWNAME", "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }
local GROWS = { "LEFT", "RIGHT", "UP", "DOWN" }
local OUTLINES = { "none", "outline", "thick" }

local function header(text) return { type = "header", text = text } end
local function note(text) return { type = "note", text = text } end
local function check(key, label, tip) return { type = "check", key = key, label = label, tip = tip } end
local function slider(key, label, min, max, step, fmt) return { type = "slider", key = key, label = label, min = min, max = max, step = step, fmt = fmt } end
local function choice(key, label, options) return { type = "choice", key = key, label = label, options = options } end
local function color(key, label) return { type = "color", key = key, label = label } end
local function cycleOf(key, label, values, prefix)
	return { type = "cycle", key = key, label = label, list = function() return values end, labelOf = function(k) return L[prefix .. k] end }
end
local function fontCycle(key, label)
	return { type = "cycle", key = key, label = label, list = function() return ns.Frame.FontKeys() end, labelOf = function(k) return ns.Frame.FontLabel(k) end }
end

-- drops entries that are false (profile specific rows)
local function list(...)
	local out = {}
	for i = 1, select("#", ...) do
		local v = select(i, ...)
		if v then out[#out + 1] = v end
	end
	return out
end

local function auraGroup(prefix, title, extra)
	return list(
		header(title),
		slider(prefix .. "Max", L["Count"], 0, 6, 1),
		slider(prefix .. "Size", L["Icon size"], 8, 24, 1, px),
		cycleOf(prefix .. "Anchor", L["Anchor"], ANCHORS, "anchor_"),
		cycleOf(prefix .. "Grow", L["Grow direction"], GROWS, "grow_"),
		slider(prefix .. "X", L["Offset X"], -30, 30, 1, px),
		slider(prefix .. "Y", L["Offset Y"], -30, 30, 1, px),
		extra
	)
end

---------------------------------------------------------------- page definitions
local function Defs(ctx)
	local raid = ctx == "raid"
	return {
		{ id = "general", title = L["General"], icon = "nav_general", desc = L["Main switches shared by raid and party."], rows = {
			header(L["Frames"]),
			check("enabled", L["Enable raid frames"]),
			check("partyStyle", L["Party in raid style"], L["Shows your 5-man group with the same frames as a raid."]),
			check("hideBlizzParty", L["Hide default party frames"], L["Turning this off needs /reload to bring the default frames back."]),
			check("showSolo", L["Show frame while solo"]),
			check("showManager", L["Show side panel (raid manager)"]),
			slider("pullTime", L["Pull timer (seconds)"], 3, 30, 1),
			check("locked", L["Lock position"]),
			header(L["Profiles"]),
			note(L["Raid and party have separate settings. Pick the profile at the top right."]),
			{ type = "buttonrow", buttons = {
				{ label = L["Copy raid to party"], width = 200, onClick = function() ns.CopySettings("raid", "party") end },
				{ label = L["Copy party to raid"], width = 200, onClick = function() ns.CopySettings("party", "raid") end },
			} },
			{ type = "buttonrow", buttons = {
				{ label = L["Reset raid"], width = 130, onClick = function() ns.ResetSettings("raid") end },
				{ label = L["Reset party"], width = 130, onClick = function() ns.ResetSettings("party") end },
				{ label = L["Reset everything"], width = 170, onClick = function() ns.ResetSettings(nil) end },
			} },
			note(L["Tip: drag the small tab on the left edge of the frames to move them."]),
		} },
		{ id = "layout", title = L["Layout"], icon = "nav_layout", scoped = true, desc = L["How the frames are arranged and how big they are."], rows = list(
			raid and header(L["Arrangement"]),
			raid and choice("layout", L["Raid display"], { { "groups", L["Groups apart"] }, { "combined", L["All together"] } }),
			choice("orient", L["Orientation"], { { "vertical", L["Vertical"] }, { "horizontal", L["Horizontal"] } }),
			raid and choice("sortBy", L["Sorting (All together)"], { { "GROUP", L["Group"] }, { "CLASS", L["Class"] }, { "NAME", L["Name"] }, { "ROLE", L["Tanks first"] } }),
			not raid and choice("partySort", L["Party sorting"], { { "INDEX", L["You first"] }, { "ROLE", L["Tank, healer, damage"] }, { "NAME", L["Name"] } }),
			not raid and note(L["By role, then you first. Roles come from the group role assignment (dungeon finder / role check); players without a role go last."]),
			header(L["Size"]),
			slider("frameW", L["Width"], 40, 160, 1, px),
			slider("frameH", L["Height"], 20, 90, 1, px),
			slider("spacing", L["Spacing"], 0, 10, 1, px),
			raid and slider("perColumn", L["Units per column (All together)"], 1, 10, 1),
			slider("scale", L["Scale"], 0.5, 2, 0.05, pct),
			header(L["Container"]),
			check("showPanel", L["Panel behind frames"], L["Off: no panel and no padding, only the unit frames remain."]),
			slider("panelAlpha", L["Panel opacity"], 0, 1, 0.05, pct),
			check("showUnitBorder", L["Border around each frame"]),
			raid and check("showTitles", L["Group titles"]),
			{ type = "buttonrow", buttons = {
				{ label = L["Reset position"], width = 170, onClick = function()
					local d = ctx == "party" and ns.PARTY_DEFAULTS or {}
					Set("posX", d.posX or ns.DEFAULTS.posX, ctx)
					Set("posY", d.posY or ns.DEFAULTS.posY, ctx)
				end },
			} }
		) },
		{ id = "appearance", title = L["Appearance"], icon = "nav_appearance", scoped = true, desc = L["Bars, colours and transparency."], rows = {
			header(L["Style"]),
			{ type = "cycle", key = "style", label = L["Style"], list = function() return ns.StyleKeys() end, labelOf = function(k) return L["style_" .. k] end },
			note(L["DragonUI styles appear when DragonUI is installed. Choosing one also sets its font and bar texture; you can still change them below."]),
			header(L["Health bar"]),
			{ type = "cycle", key = "texture", label = L["Bar texture"], list = function() return ns.Frame.TextureKeys() end, labelOf = function(k) return ns.Frame.TextureLabel(k) end },
			choice("healthColor", L["Health colour"], { { "class", L["Class colour"] }, { "green", L["Green"] }, { "gradient", L["By health"] } }),
			slider("bgAlpha", L["Background opacity"], 0, 1, 0.05, pct),
			slider("fadeOut", L["Opacity when out of range"], 0.1, 1, 0.05, pct),
			choice("rangeMode", L["Range check"], { { "auto", L["Range auto"] }, { "distance", L["Range 28 yd"] }, { "both", L["Range both"] } }),
			header(L["Resource bar"]),
			choice("powerMode", L["Show resource bar"], { { "healer", L["Healers only"] }, { "all", L["Everyone"] }, { "none", L["Never"] } }),
			slider("powerH", L["Resource bar height"], 2, 10, 1, px),
		} },
		{ id = "text", title = L["Text and fonts"], icon = "nav_text", scoped = true, desc = L["Fonts, sizes, outline, colour and position of every text."], rows = list(
			header(L["Name"]),
			fontCycle("nameFont", L["Font"]),
			slider("nameSize", L["Size"], 7, 20, 1, px),
			choice("nameOutline", L["Outline"], { { "none", L["outline_none"] }, { "outline", L["outline_outline"] }, { "thick", L["outline_thick"] } }),
			check("nameShadow", L["Shadow"]),
			cycleOf("nameAnchor", L["Position"], ANCHORS, "anchor_"),
			slider("nameX", L["Offset X"], -40, 40, 1, px),
			slider("nameY", L["Offset Y"], -30, 30, 1, px),
			choice("nameColor", L["Colour"], { { "white", L["White"] }, { "class", L["Class colour"] }, { "custom", L["Custom"] } }),
			color("nameCustom", L["Custom colour"]),
			header(L["Health text"]),
			choice("healthText", L["Format"], { { "none", L["None"] }, { "percent", L["Percent"] }, { "deficit", L["Missing"] }, { "current", L["Current"] } }),
			check("healthFull", L["Full numbers (no k / m)"], L["Shows 45230 instead of 45k for the current and missing health."]),
			fontCycle("infoFont", L["Font"]),
			slider("textSize", L["Size"], 7, 20, 1, px),
			choice("infoOutline", L["Outline"], { { "none", L["outline_none"] }, { "outline", L["outline_outline"] }, { "thick", L["outline_thick"] } }),
			check("infoShadow", L["Shadow"]),
			cycleOf("infoAnchor", L["Position"], INFO_ANCHORS, "anchor_"),
			slider("infoX", L["Offset X"], -40, 40, 1, px),
			slider("infoY", L["Offset Y"], -30, 30, 1, px),
			color("infoColor", L["Colour"]),
			header(L["Status text (dead, offline)"]),
			fontCycle("statusFont", L["Font"]),
			slider("statusSize", L["Size"], 7, 20, 1, px),
			choice("statusOutline", L["Outline"], { { "none", L["outline_none"] }, { "outline", L["outline_outline"] }, { "thick", L["outline_thick"] } }),
			check("statusShadow", L["Shadow"]),
			cycleOf("statusAnchor", L["Position"], INFO_ANCHORS, "anchor_"),
			slider("statusX", L["Offset X"], -40, 40, 1, px),
			slider("statusY", L["Offset Y"], -30, 30, 1, px),
			color("statusColor", L["Colour"]),
			raid and header(L["Group titles"]),
			raid and slider("titleSize", L["Size"], 7, 20, 1, px),
			header(L["Aura stack numbers"]),
			slider("stackSize", L["Size (0 = automatic)"], 0, 20, 1, px)
		) },
		{ id = "auras", title = L["Auras"], icon = "nav_auras", scoped = true, desc = L["Buff and debuff icons: count, size and exact position."], rows = (function()
			local rows = {}
			local function add(t) for _, r in ipairs(t) do rows[#rows + 1] = r end end
			add({ header(L["General"]),
				check("auraAvoidPower", L["Keep icons above the resource bar"], L["Bottom icons are lifted so they never cover the resource bar."]),
				check("showCooldown", L["Cooldown spiral"]),
				check("showStacks", L["Stack count"]),
				check("dispelGlow", L["Highlight frame by debuff type"]) })
			add(auraGroup("buff", L["Buffs"], check("buffOnlyMine", L["Only my buffs"])))
			add(auraGroup("debuff", L["Debuffs"]))
			add(auraGroup("dispel", L["Dispellable debuffs"]))
			return rows
		end)() },
		{ id = "indicators", title = L["Indicators"], icon = "nav_indicators", scoped = true, desc = L["Icons and borders that show the state of a player."], rows = {
			header(L["Indicators"]),
			check("showRole", L["Role icon"]),
			check("showDps", L["Also for damage dealers"]),
			check("showMarkers", L["Raid markers"]),
			check("showLeader", L["Leader / assistant icon"]),
			check("showReady", L["Ready check"]),
			check("showAggro", L["Aggro border"]),
			check("showSelection", L["Target border"]),
			slider("iconSize", L["Indicator size"], 8, 24, 1, px),
		} },
		{ id = "test", title = L["Test players"], icon = "nav_test", desc = L["Fake players to tune the look without a group. Switches off by itself when combat starts."], rows = {
			header(L["Test players"]),
			{ type = "button", width = 280, dynamic = function() return Get("mockEnabled") and L["Hide test players"] or L["Show test players"] end,
				label = L["Show test players"], onClick = function() Set("mockEnabled", not Get("mockEnabled")) end },
			slider("mockCount", L["Number of players"], 1, 40, 1),
			{ type = "buttonrow", buttons = {
				{ label = "5", onClick = function() Set("mockCount", 5) end },
				{ label = "10", onClick = function() Set("mockCount", 10) end },
				{ label = "20", onClick = function() Set("mockCount", 20) end },
				{ label = "25", onClick = function() Set("mockCount", 25) end },
				{ label = "40", onClick = function() Set("mockCount", 40) end },
				{ label = L["Shuffle"], width = 100, onClick = function() Set("mockSeed", Get("mockSeed") + 1) end },
			} },
			header(L["States"]),
			slider("mockDead", L["Dead"], 0, 100, 1, function(v) return v .. "%" end),
			slider("mockOffline", L["Offline"], 0, 100, 1, function(v) return v .. "%" end),
			slider("mockRange", L["Out of range"], 0, 100, 1, function(v) return v .. "%" end),
			slider("mockAggro", L["With aggro"], 0, 100, 1, function(v) return v .. "%" end),
			header(L["Content"]),
			check("mockAuras", L["Buffs"]),
			check("mockDebuffs", L["Debuffs (with dispel types)"]),
			check("mockHeals", L["Incoming heals"]),
			check("mockMarkers", L["Raid markers"]),
			check("mockReady", L["Ready check states"]),
			check("mockSim", L["Simulate damage (live)"]),
			note(L["Left click a test player: target border. Right click: menu to change its state. Hover icons for tooltips."]),
		} },
		{ id = "experimental", title = L["Experimental"], icon = "nav_experimental", desc = L["Options that change how often the frames update. Off by default."], rows = {
			header(L["Performance"]),
			check("perfMode", L["Performance mode"], L["Updates the frames in bigger steps (up to 0.1 s later), checks the range less often and hides the cooldown spirals on the aura icons. Helps in raids of 25-40 players on a weak computer."]),
			note(L["Experimental: bars and icons react a little later. Turn it off if you notice it."]),
		} },
		{ id = "about", title = L["About"], icon = "nav_about", desc = "", rows = {
			header("Retail Raid Frames"),
			note(L["Raid frames from modern WoW for 3.3.5a."]),
			note(L["Author"] .. ": Rihard\n" .. L["Version"] .. ": " .. (ns.version or "?")),
			note(L["Commands: /rrf (settings), /rrf test (test players), /rrf lock, /rrf reset."]),
			note(L["Healing prediction and absorbs are shown only if the server provides UnitGetIncomingHeals."]),
		} },
	}
end

---------------------------------------------------------------- page building
local HALF = { check = true, slider = true, cycle = true, color = true }

local function BuildPage(def, ctx, name)
	local page = CreateFrame("Frame", nil, body)
	page:SetAllPoints(body)
	page:Hide()

	page.title = W.Text(page, 20)
	page.title:SetPoint("TOPLEFT", 0, 0)
	page.title:SetText(def.title .. (def.scoped and ("  |cff1fb8f5" .. ctxName(ctx) .. "|r") or ""))
	page.desc = W.Text(page, 11, C.dim)
	page.desc:SetPoint("TOPLEFT", page.title, "BOTTOMLEFT", 0, -4)
	page.desc:SetWidth(CONTENT_W)
	page.desc:SetText(def.desc or "")

	local scroll = W.Scroll(page, "RRFSettingsScroll" .. name, CONTENT_W)
	scroll:SetPoint("TOPLEFT", 0, -58)
	scroll:SetPoint("BOTTOMRIGHT", 0, 0)
	local content = scroll.content

	local widgets = {}
	local y, col, pendingY, firstH = -2, 1, 0, 0
	local function flush()
		if col == 2 then y = pendingY - firstH; col = 1 end
	end
	for _, row in ipairs(def.rows) do
		if row.key and ns.SCOPED[row.key] then row.ctx = ctx else row.ctx = nil end
		local w, h
		if row.type == "header" then w, h = W.Header(content, row.text)
		elseif row.type == "note" then w, h = W.Note(content, row.text, CONTENT_W - 14)
		elseif row.type == "check" then w, h = W.Toggle(content, row)
		elseif row.type == "slider" then w, h = W.Slider(content, row)
		elseif row.type == "choice" then w, h = W.Choice(content, row, CONTENT_W - 14)
		elseif row.type == "cycle" then w, h = W.Cycle(content, row)
		elseif row.type == "color" then w, h = W.Color(content, row)
		elseif row.type == "button" then w, h = W.Button(content, row)
		elseif row.type == "buttonrow" then w, h = W.ButtonRow(content, row) end
		if w then
			w:ClearAllPoints()
			if HALF[row.type] then
				w:SetWidth(COL_W)
				if col == 1 then
					pendingY, firstH = y, h
					w:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
					col = 2
				else
					w:SetPoint("TOPLEFT", content, "TOPLEFT", COL_W + COL_GAP, pendingY)
					y = pendingY - math.max(firstH, h)
					col = 1
				end
			else
				flush()
				w:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
				if row.type == "header" or row.type == "note" or row.type == "choice" or row.type == "buttonrow" then
					w:SetWidth(CONTENT_W - 14)
				end
				y = y - h
			end
			widgets[#widgets + 1] = w
		end
	end
	flush()
	content:SetHeight(-y + 16)
	scroll.UpdateRange()
	page.SyncAll = function()
		for _, w in ipairs(widgets) do if w.Sync then w:Sync() end end
		scroll.UpdateRange()
	end
	content.SyncAll = page.SyncAll
	return page
end

local defsByCtx = {}
local function GetPage(id)
	local def
	local isScoped = false
	for _, d in ipairs(defsByCtx.raid or Defs("raid")) do if d.id == id then isScoped = d.scoped end end
	local ctx = isScoped and S.ctx or "shared"
	local key = id .. ":" .. ctx
	if not pageCache[key] then
		local realCtx = ctx == "shared" and "raid" or ctx
		defsByCtx[realCtx] = defsByCtx[realCtx] or Defs(realCtx)
		for _, d in ipairs(defsByCtx[realCtx]) do
			if d.id == id then def = d end
		end
		pageCache[key] = BuildPage(def, ctx == "shared" and nil or ctx, id .. ctx)
	end
	return pageCache[key]
end

local function Highlight()
	for pid, b in pairs(navButtons) do
		if pid == current then b.sel:Show(); b.mark:Show() else b.sel:Hide(); b.mark:Hide() end
	end
	for c, b in pairs(ctxButtons) do b:SetSelected(c == S.ctx) end
	if navLabels.profile then navLabels.profile:SetText(W.Upper(L["Profile"] .. ": " .. ctxName(S.ctx))) end
end

function S.Show(id)
	if not frame then return end
	id = id or current or "general"
	current = id
	local page = GetPage(id)
	for _, p in pairs(pageCache) do if p ~= page then p:Hide() end end
	page:Show()
	page.SyncAll()
	Highlight()
end

function S.SetContext(ctx)
	S.ctx = ctx
	S.Show(current)
end

---------------------------------------------------------------- window
local NAV_GROUPS = {
	{ label = "common", items = { "general", "test", "experimental", "about" } },
	{ label = "profile", items = { "layout", "appearance", "text", "auras", "indicators" } },
}

local function Build()
	frame = CreateFrame("Frame", "RetailRaidFramesSettings", UIParent)
	frame:SetWidth(WIDTH); frame:SetHeight(HEIGHT)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("DIALOG")
	frame:SetMovable(true); frame:EnableMouse(true); frame:SetClampedToScreen(true)
	W.Box(frame, C.window, C.border)
	frame:Hide()
	table.insert(UISpecialFrames, "RetailRaidFramesSettings")

	-- top bar
	local top = CreateFrame("Frame", nil, frame)
	top:SetPoint("TOPLEFT", 1, -1); top:SetPoint("TOPRIGHT", -1, -1)
	top:SetHeight(TOP_H)
	top:EnableMouse(true)
	top:RegisterForDrag("LeftButton")
	top:SetScript("OnDragStart", function() frame:StartMoving() end)
	top:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
	local topBg = top:CreateTexture(nil, "BACKGROUND")
	topBg:SetAllPoints(); topBg:SetTexture("Interface\\Buttons\\WHITE8X8"); topBg:SetVertexColor(C.panel[1], C.panel[2], C.panel[3], 1)
	local dot = top:CreateTexture(nil, "ARTWORK")
	dot:SetTexture("Interface\\Buttons\\WHITE8X8"); dot:SetWidth(4); dot:SetHeight(22)
	dot:SetPoint("LEFT", 14, 0); dot:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1)
	local title = W.Text(top, 15)
	title:SetPoint("LEFT", dot, "RIGHT", 10, 0)
	title:SetText("Retail Raid Frames")
	local ver = W.Text(top, 11, C.dim)
	ver:SetPoint("LEFT", title, "RIGHT", 8, -1)
	ver:SetText("v" .. (ns.version or ""))

	local close = CreateFrame("Button", nil, top)
	close:SetWidth(28); close:SetHeight(28)
	close:SetPoint("RIGHT", -10, 0)
	local cx = close:CreateTexture(nil, "ARTWORK")
	cx:SetTexture(W.MEDIA .. "close.tga"); cx:SetWidth(16); cx:SetHeight(16); cx:SetPoint("CENTER")
	cx:SetVertexColor(C.dim[1], C.dim[2], C.dim[3], 1)
	local chl = close:CreateTexture(nil, "HIGHLIGHT")
	chl:SetAllPoints(); chl:SetTexture("Interface\\Buttons\\WHITE8X8"); chl:SetVertexColor(1, 1, 1, 0.08)
	close:SetScript("OnClick", function() frame:Hide() end)

	-- profile switch (Raid | Party)
	ctxButtons = {}
	local prev
	for i = 2, 1, -1 do
		local ctx = i == 1 and "raid" or "party"
		local b = W.FlatButton(top, ctxName(ctx), 84, 26)
		if prev then b:SetPoint("RIGHT", prev, "LEFT", -4, 0) else b:SetPoint("RIGHT", close, "LEFT", -12, 0) end
		b:SetScript("OnClick", function()
			S.SetContext(ctx)
			-- the test players mimic the profile that is being edited
			if Get("mockKind") ~= ctx then Set("mockKind", ctx) end
		end)
		ctxButtons[ctx] = b
		prev = b
	end
	local cap = W.Text(top, 11, C.dim)
	cap:SetPoint("RIGHT", prev, "LEFT", -10, 0)
	cap:SetText(L["Settings for"])

	-- navigation
	local nav = CreateFrame("Frame", nil, frame)
	nav:SetPoint("TOPLEFT", 1, -(TOP_H + 1)); nav:SetPoint("BOTTOMLEFT", 1, 1)
	nav:SetWidth(NAV_W)
	local navBg = nav:CreateTexture(nil, "BACKGROUND")
	navBg:SetAllPoints(); navBg:SetTexture("Interface\\Buttons\\WHITE8X8"); navBg:SetVertexColor(0.09, 0.10, 0.13, 1)
	local sep = nav:CreateTexture(nil, "ARTWORK")
	sep:SetTexture("Interface\\Buttons\\WHITE8X8"); sep:SetWidth(1)
	sep:SetPoint("TOPRIGHT", 0, 0); sep:SetPoint("BOTTOMRIGHT", 0, 0)
	sep:SetVertexColor(C.border[1], C.border[2], C.border[3], 1)

	body = CreateFrame("Frame", nil, frame)
	body:SetPoint("TOPLEFT", nav, "TOPRIGHT", 22, -18)
	body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -20, 16)

	pageCache, navButtons, navLabels = {}, {}, {}
	local titles = {}
	for _, d in ipairs(Defs("raid")) do titles[d.id] = d end

	local y = -14
	for _, group in ipairs(NAV_GROUPS) do
		local lab = W.Text(nav, 10, C.dim)
		lab:SetPoint("TOPLEFT", 16, y)
		if group.label == "common" then lab:SetText(W.Upper(L["Common"])) else navLabels.profile = lab end
		y = y - 20
		for _, id in ipairs(group.items) do
			local def = titles[id]
			local b = CreateFrame("Button", nil, nav)
			b:SetPoint("TOPLEFT", 6, y); b:SetPoint("TOPRIGHT", -8, y)
			b:SetHeight(32)
			y = y - 34
			b.sel = b:CreateTexture(nil, "BACKGROUND")
			b.sel:SetAllPoints(); b.sel:SetTexture("Interface\\Buttons\\WHITE8X8")
			b.sel:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.16)
			b.sel:Hide()
			local hl = b:CreateTexture(nil, "HIGHLIGHT")
			hl:SetAllPoints(); hl:SetTexture("Interface\\Buttons\\WHITE8X8"); hl:SetVertexColor(1, 1, 1, 0.06)
			b.mark = b:CreateTexture(nil, "ARTWORK")
			b.mark:SetTexture("Interface\\Buttons\\WHITE8X8"); b.mark:SetWidth(3)
			b.mark:SetPoint("TOPLEFT", 0, 0); b.mark:SetPoint("BOTTOMLEFT", 0, 0)
			b.mark:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1)
			b.mark:Hide()
			local icon = b:CreateTexture(nil, "ARTWORK")
			icon:SetTexture(W.MEDIA .. def.icon .. ".tga")
			icon:SetWidth(18); icon:SetHeight(18); icon:SetPoint("LEFT", 12, 0)
			icon:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1)
			local fs = W.Text(b, 13)
			fs:SetPoint("LEFT", icon, "RIGHT", 10, 0)
			fs:SetText(def.title)
			b:SetScript("OnClick", function() S.Show(id) end)
			navButtons[id] = b
		end
		y = y - 10
	end
end

function S.Open(id)
	if not frame then Build() end
	frame:Show()
	S.Show(id)
end
function S.Toggle()
	if frame and frame:IsShown() then frame:Hide() else S.Open() end
end
function ns.OpenSettings(id) S.Open(id) end

ns.On("SETTING_CHANGED", function()
	if frame and frame:IsShown() and current then
		local page = GetPage(current)
		if page then page.SyncAll() end
	end
end)

---------------------------------------------------------------- Interface Options entry
ns.On("INIT", function()
	if not InterfaceOptions_AddCategory then return end
	local panel = CreateFrame("Frame", "RetailRaidFramesOptions", UIParent)
	panel.name = "Retail Raid Frames"
	local t = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	t:SetPoint("TOPLEFT", 16, -16)
	t:SetText("Retail Raid Frames")
	local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	b:SetWidth(200); b:SetHeight(26); b:SetPoint("TOPLEFT", 16, -50)
	b:SetText(L["Open settings"])
	b:SetScript("OnClick", function()
		if InterfaceOptionsFrame then InterfaceOptionsFrame:Hide() end
		S.Open()
	end)
	InterfaceOptions_AddCategory(panel)
end)
