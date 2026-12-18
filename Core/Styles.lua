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
}
S.dragonui_retail = {
	edge = { 0.30, 0.30, 0.34, 1 }, sel = { 1, 0.82, 0, 1 },
	panelBg = { 0.06, 0.06, 0.07 }, panelEdge = { 0.45, 0.45, 0.50, 1 },
	mgrBg = { 0.09, 0.09, 0.10, 0.96 }, mgrEdge = { 0.45, 0.45, 0.50, 1 },
	preset = { texture = "raid", nameFont = "dragonui", infoFont = "dragonui", nameOutline = "none", nameShadow = true },
}
S.dragonui_forever = {
	edge = { 0.62, 0.47, 0.18, 1 }, sel = { 1, 0.9, 0.4, 1 },
	panelBg = { 0.12, 0.118, 0.13 }, panelEdge = { 0.62, 0.47, 0.18, 1 },
	mgrBg = { 0.1216, 0.1176, 0.1294, 0.96 }, mgrEdge = { 0.62, 0.47, 0.18, 1 },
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
