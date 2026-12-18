local ADDON, ns = ...
local L = ns.L

local function say(msg) DEFAULT_CHAT_FRAME:AddMessage("|cff1fb8f5Retail Raid Frames:|r " .. msg) end

SLASH_RETAILRAIDFRAMES1 = "/rrf"
SLASH_RETAILRAIDFRAMES2 = "/retailraidframes"
SlashCmdList["RETAILRAIDFRAMES"] = function(msg)
	msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	if msg == "" then
		ns.Settings.Toggle()
	elseif msg == "test" then
		ns.Set("mockEnabled", not ns.Get("mockEnabled"))
		say(ns.Get("mockEnabled") and L["Test players shown."] or L["Test players hidden."])
	elseif msg == "lock" then
		ns.Set("locked", not ns.Get("locked"))
		say(ns.Get("locked") and L["Frames locked."] or L["Frames unlocked."])
	elseif msg == "reset" then
		ns.Set("posX", ns.DEFAULTS.posX, "raid"); ns.Set("posY", ns.DEFAULTS.posY, "raid")
		ns.Set("posX", ns.PARTY_DEFAULTS.posX or ns.DEFAULTS.posX, "party"); ns.Set("posY", ns.PARTY_DEFAULTS.posY or ns.DEFAULTS.posY, "party")
		say(L["Position reset."])
	elseif msg == "range" then
		for _, u in ipairs({ "target", "party1", "raid1", "raid2", "raid3" }) do
			if UnitExists(u) then
				local a, b = UnitInRange and UnitInRange(u)
				say(string.format("%s %s: UnitInRange=%s,%s  CheckInteract(28yd)=%s  connected=%s", u, UnitName(u) or "?",
					tostring(a), tostring(b), tostring(CheckInteractDistance and CheckInteractDistance(u, 4)), tostring(UnitIsConnected(u))))
			end
		end
	else
		say("/rrf, /rrf test, /rrf lock, /rrf reset")
	end
end
