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
	showManager = true, locked = false, scale = 1, posX = 60, posY = 520, showUnitBorder = true,
	-- layout
	layout = "groups", orient = "vertical", frameW = 72, frameH = 36, spacing = 1,
	perColumn = 5, sortBy = "GROUP", partySort = "INDEX", style = "default", showTitles = true, showPanel = true, panelAlpha = 0.6,
	-- appearance
	texture = "flat", healthColor = "class", bgAlpha = 0.6, powerMode = "healer", powerH = 4,
	fadeOut = 0.55, showRole = true, showDps = false,
	-- text: name
	nameFont = "standard", nameSize = 10, nameOutline = "none", nameShadow = true, nameAnchor = "CENTER",
	nameX = 0, nameY = 3, nameColor = "white", nameCustom = { 1, 1, 1 },
	-- text: health / status
	healthText = "none", infoFont = "standard", textSize = 9, infoOutline = "none", infoShadow = true,
	infoAnchor = "BELOWNAME", infoX = 0, infoY = 0, infoColor = { 0.85, 0.85, 0.85 }, titleSize = 11,
	-- text: status (dead / ghost / offline)
	statusFont = "standard", statusSize = 9, statusOutline = "none", statusShadow = true,
	statusAnchor = "CENTER", statusX = 0, statusY = 0, statusColor = { 0.85, 0.85, 0.85 },
	rangeMode = "auto",
	-- auras
	buffMax = 3, buffSize = 11, buffOnlyMine = true, debuffMax = 3, debuffSize = 11,
	dispelMax = 3, dispelSize = 12, showCooldown = true, showStacks = true, dispelGlow = true,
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
	healthText infoFont textSize infoOutline infoShadow infoAnchor infoX infoY infoColor titleSize
	statusFont statusSize statusOutline statusShadow statusAnchor statusX statusY statusColor
	stackSize auraAvoidPower buffAnchor buffGrow buffX buffY debuffAnchor debuffGrow debuffX debuffY dispelAnchor dispelGrow dispelX dispelY
	buffMax buffSize buffOnlyMine debuffMax debuffSize dispelMax dispelSize showCooldown showStacks dispelGlow
	showMarkers showLeader showReady showAggro showSelection iconSize]]):gmatch("%S+") do ns.SCOPED[k] = true end

-- where the party profile starts differently from the raid one
ns.PARTY_DEFAULTS = { posY = 300, powerMode = "all" }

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
