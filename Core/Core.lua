-- Retail Raid Frames: core (settings, events, error reporting)
local ADDON, ns = ...
_G.RetailRaidFrames = ns
ns.name = ADDON

---------------------------------------------------------------- errors
local reported, nreported = {}, 0
function ns.ReportError(where, err)
	local key = tostring(where) .. tostring(err)
	if not reported[key] and nreported < 5 then
		reported[key] = true
		nreported = nreported + 1
		DEFAULT_CHAT_FRAME:AddMessage("|cffff4040Retail Raid Frames error|r [" .. tostring(where) .. "]: " .. tostring(err))
	end
end

---------------------------------------------------------------- internal bus
local bus = {}
function ns.On(ev, fn)
	bus[ev] = bus[ev] or {}
	table.insert(bus[ev], fn)
end
function ns.Fire(ev, ...)
	local list = bus[ev]
	if not list then return end
	for i = 1, #list do
		local ok, err = pcall(list[i], ...)
		if not ok then ns.ReportError(ev, err) end
	end
end

---------------------------------------------------------------- game events
local ef = CreateFrame("Frame")
local registered = {}
function ns.Event(ev, fn)
	if not registered[ev] then
		registered[ev] = {}
		-- an unknown event name must never abort loading
		pcall(ef.RegisterEvent, ef, ev)
	end
	table.insert(registered[ev], fn)
end
ef:SetScript("OnEvent", function(_, ev, ...)
	local list = registered[ev]
	if not list then return end
	for i = 1, #list do
		local ok, err = pcall(list[i], ev, ...)
		if not ok then ns.ReportError(ev, err) end
	end
end)

---------------------------------------------------------------- settings
ns.DEFAULTS = {
	-- general
	enabled = true, partyStyle = true, hideBlizzParty = true, showSolo = false,
	perfMode = false, -- experimental: fewer, bigger update steps
	showManager = true, locked = false, pullTime = 10, hiddenGroups = "", scale = 1, posX = 60, posY = 520, showUnitBorder = true,
	-- layout
	layout = "combined", orient = "vertical", frameW = 102, frameH = 46, spacing = 1,
	perColumn = 10, sortBy = "ROLE", partySort = "ROLE", style = "default", showTitles = true, showPanel = false, panelAlpha = 0.6,
	-- appearance
	texture = "tex:Minimalist", healthColor = "class", bgAlpha = 1, powerMode = "all", powerH = 4,
	fadeOut = 0.4, showRole = true, showDps = false,
	-- text: name
	nameFont = "standard", nameSize = 12, nameOutline = "none", nameShadow = true, nameAnchor = "TOP",
	nameX = 0, nameY = -1, nameColor = "white", nameCustom = { 1, 1, 1 },
	-- text: health / status
	healthText = "current", healthFull = false, infoFont = "standard", textSize = 13, infoOutline = "none", infoShadow = true,
	infoAnchor = "BOTTOMLEFT", infoX = 33, infoY = 11, infoColor = { 0.85, 0.85, 0.85 }, titleSize = 11,
	-- text: status (dead / ghost / offline)
	statusFont = "standard", statusSize = 9, statusOutline = "none", statusShadow = true,
	statusAnchor = "CENTER", statusX = 0, statusY = 0, statusColor = { 0.85, 0.85, 0.85 },
	rangeMode = "auto",
	-- auras
	buffMax = 3, buffSize = 11, buffOnlyMine = true, debuffMax = 3, debuffSize = 19,
	dispelMax = 3, dispelSize = 19, showCooldown = true, showStacks = true, dispelGlow = true,
	stackSize = 0, auraAvoidPower = true,
	buffAnchor = "BOTTOMRIGHT", buffGrow = "LEFT", buffX = 0, buffY = 0,
	debuffAnchor = "BOTTOMLEFT", debuffGrow = "RIGHT", debuffX = 0, debuffY = 0,
	dispelAnchor = "TOPRIGHT", dispelGrow = "LEFT", dispelX = 0, dispelY = 0,
	-- indicators
	showMarkers = true, showLeader = true, showReady = true, showAggro = true, showSelection = true,
	iconSize = 14,
	-- mock (test data)
	mockEnabled = false, mockCount = 20, mockSeed = 1, mockDead = 8, mockOffline = 5, mockRange = 12,
	mockAggro = 8, mockAuras = true, mockDebuffs = true, mockHeals = true, mockMarkers = true,
	mockReady = false, mockSim = false, mockKind = "raid",
}

-- Settings that exist separately for the raid and the party profile.
-- Everything else (enabled, mock*, locked, ...) is shared.
ns.SCOPED = {}
for k in ([[scale posX posY layout orient frameW frameH spacing perColumn sortBy style showTitles showPanel panelAlpha showUnitBorder
	texture healthColor bgAlpha powerMode powerH fadeOut showRole showDps
	nameFont nameSize nameOutline nameShadow nameAnchor nameX nameY nameColor nameCustom
	healthText healthFull infoFont textSize infoOutline infoShadow infoAnchor infoX infoY infoColor titleSize
	statusFont statusSize statusOutline statusShadow statusAnchor statusX statusY statusColor
	stackSize auraAvoidPower buffAnchor buffGrow buffX buffY debuffAnchor debuffGrow debuffX debuffY dispelAnchor dispelGrow dispelX dispelY
	buffMax buffSize buffOnlyMine debuffMax debuffSize dispelMax dispelSize showCooldown showStacks dispelGlow
	showMarkers showLeader showReady showAggro showSelection iconSize]]):gmatch("%S+") do ns.SCOPED[k] = true end

-- where the party profile starts differently from the raid one
ns.PARTY_DEFAULTS = { buffSize = 17, debuffSize = 24, dispelSize = 20, fadeOut = 0.55, frameH = 49, frameW = 160, healthText = "percent", iconSize = 18, infoAnchor = "BELOWNAME", infoX = 0, infoY = 0, layout = "groups", nameColor = "custom", nameSize = 14, perColumn = 5, posY = 300, showDps = true, sortBy = "GROUP", textSize = 14 }

local DB
function ns.Get(k, ctx)
	if ctx == "party" and ns.SCOPED[k] then
		local t = DB and DB.party
		local v = t and t[k]
		if v ~= nil then return v end
		if ns.PARTY_DEFAULTS[k] ~= nil then return ns.PARTY_DEFAULTS[k] end
		return ns.DEFAULTS[k]
	end
	local v = DB and DB[k]
	if v == nil then return ns.DEFAULTS[k] end
	return v
end
function ns.Set(k, v, ctx)
	if DB then
		if ctx == "party" and ns.SCOPED[k] then DB.party[k] = v else DB[k] = v end
	end
	ns.Fire("SETTING_CHANGED", k, v, ctx)
end
-- ctx = "raid" / "party": only that profile; nil: everything
function ns.ResetSettings(ctx)
	if not DB then return end
	if ctx ~= "party" then
		for k in pairs(ns.DEFAULTS) do
			if ctx == nil or ns.SCOPED[k] then DB[k] = nil end
		end
	end
	if ctx == nil or ctx == "party" then DB.party = {} end
	ns.Fire("SETTING_CHANGED", "*", nil, ctx)
end
function ns.CopySettings(from, to)
	if not DB or from == to then return end
	local values = {}
	for k in pairs(ns.SCOPED) do values[k] = ns.Get(k, from) end
	-- keep each profile's own position
	values.posX, values.posY = nil, nil
	for k, v in pairs(values) do
		if to == "party" then DB.party[k] = v else DB[k] = v end
	end
	ns.Fire("SETTING_CHANGED", "*", nil, to)
end

ns.Event("ADDON_LOADED", function(_, addon)
	if addon ~= ADDON then return end
	RetailRaidFramesDB = RetailRaidFramesDB or {}
	DB = RetailRaidFramesDB
	DB.party = DB.party or {}
	DB.mockEnabled = nil -- test mode never survives a relog
	ns.Fire("DB_READY")
end)

ns.Event("PLAYER_LOGIN", function()
	ns.ready = true
	ns.Fire("INIT")
end)
