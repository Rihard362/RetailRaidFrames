local ADDON, ns = ...

-- Visual styles. "default" is the plain look; the two DragonUI styles exist only while DragonUI is
-- loaded and borrow its fonts and colours (its files are referenced by path, never copied).
ns.HasDragonUI = (IsAddOnLoaded and IsAddOnLoaded("DragonUI")) and true or false

local S = {}
ns.Styles = S

S.default = {
	edge = { 0, 0, 0, 1 }, sel = { 1, 1, 1, 1 },
	panelBg = { 0, 0, 0 }, panelEdge = { 0, 0, 0, 0.9 },
	mgrBg = { 0.07, 0.07, 0.1, 0.95 }, mgrEdge = { 0, 0, 0, 1 },
	mgrBtn = { 0.15, 0.17, 0.23, 1 }, mgrBtnHover = { 0.22, 0.26, 0.35, 1 }, mgrBtnOn = { 0.12, 0.72, 0.96, 1 },
	mgrText = { 0.95, 0.96, 0.99 }, mgrDim = { 0.60, 0.65, 0.76 }, mgrTitle = { 0.12, 0.72, 0.96 },
}
S.dragonui_retail = {
	edge = { 0.30, 0.30, 0.34, 1 }, sel = { 1, 0.82, 0, 1 },
	panelBg = { 0.06, 0.06, 0.07 }, panelEdge = { 0.45, 0.45, 0.50, 1 },
	mgrBg = { 0.09, 0.09, 0.10, 0.96 }, mgrEdge = { 0.45, 0.45, 0.50, 1 },
	mgrBtn = { 0.17, 0.17, 0.19, 1 }, mgrBtnHover = { 0.27, 0.27, 0.30, 1 }, mgrBtnOn = { 1, 0.82, 0, 1 },
	mgrText = { 0.92, 0.92, 0.92 }, mgrDim = { 0.62, 0.62, 0.65 }, mgrTitle = { 1, 0.82, 0 }, mgrFont = "dragonui",
	preset = { texture = "raid", nameFont = "dragonui", infoFont = "dragonui", nameOutline = "none", nameShadow = true },
}
S.dragonui_forever = {
	edge = { 0.62, 0.47, 0.18, 1 }, sel = { 1, 0.9, 0.4, 1 },
	panelBg = { 0.12, 0.118, 0.13 }, panelEdge = { 0.62, 0.47, 0.18, 1 },
	mgrBg = { 0.1216, 0.1176, 0.1294, 0.96 }, mgrEdge = { 0.62, 0.47, 0.18, 1 },
	mgrBtn = { 0.20, 0.18, 0.16, 1 }, mgrBtnHover = { 0.32, 0.27, 0.19, 1 }, mgrBtnOn = { 0.85, 0.66, 0.25, 1 },
	mgrText = { 0.96, 0.93, 0.84 }, mgrDim = { 0.70, 0.63, 0.48 }, mgrTitle = { 1, 0.9, 0.4 }, mgrFont = "dragonui",
	preset = { texture = "blizzard", nameFont = "dragonui", infoFont = "dragonui", nameOutline = "none", nameShadow = true },
}

local ORDER = { "default", "dragonui_retail", "dragonui_forever" }

function ns.StyleKeys()
	local out = { "default" }
	if ns.HasDragonUI then
		out[2], out[3] = "dragonui_retail", "dragonui_forever"
	end
	return out
end

-- tokens of the active style of a profile (falls back to default when DragonUI is gone)
function ns.StyleOf(ctx)
	local id = ns.Get("style", ctx)
	if id ~= "default" and not (ns.HasDragonUI and S[id]) then id = "default" end
	return S[id]
end

-- choosing a style also applies its recommended font and bar texture (they stay editable)
ns.On("SETTING_CHANGED", function(key, value, ctx)
	if key ~= "style" then return end
	local st = S[value]
	if not st or not st.preset then return end
	for k, v in pairs(st.preset) do
		ns.Set(k, v, ctx)
	end
end)
