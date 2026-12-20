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
	elseif msg == "pull" or msg:match("^pull%s+%d+$") then
		ns.Manager.StartPull(tonumber(msg:match("%d+")))
	elseif msg == "reset" then
		ns.Set("posX", ns.DEFAULTS.posX, "raid"); ns.Set("posY", ns.DEFAULTS.posY, "raid")
		ns.Set("posX", ns.PARTY_DEFAULTS.posX or ns.DEFAULTS.posX, "party"); ns.Set("posY", ns.PARTY_DEFAULTS.posY or ns.DEFAULTS.posY, "party")
		say(L["Position reset."])
	elseif msg == "leader" then
		say(string.format("HasLFGRestrictions=%s  GetPartyLeaderIndex=%s  IsPartyLeader=%s  raid=%s",
			tostring(HasLFGRestrictions and HasLFGRestrictions()), tostring(GetPartyLeaderIndex and GetPartyLeaderIndex()),
			tostring(IsPartyLeader and IsPartyLeader()), tostring(GetNumRaidMembers and GetNumRaidMembers())))
		local units = { "player" }
		for i = 1, 4 do units[#units + 1] = "party" .. i end
		for i = 1, 40 do units[#units + 1] = "raid" .. i end
		for _, u in ipairs(units) do
			if UnitExists(u) then
				local idx = UnitInRaid and UnitInRaid(u)
				local rank = idx and select(2, GetRaidRosterInfo(idx + 1))
				say(string.format("%s %s: UnitIsPartyLeader=%s  raidRank=%s  role=%s", u, UnitName(u) or "?",
					tostring(UnitIsPartyLeader and UnitIsPartyLeader(u)), tostring(rank),
					tostring(UnitGroupRolesAssigned and UnitGroupRolesAssigned(u))))
			end
		end
	elseif msg == "range" then
		for _, u in ipairs({ "target", "party1", "raid1", "raid2", "raid3" }) do
			if UnitExists(u) then
				local a, b = UnitInRange and UnitInRange(u)
				say(string.format("%s %s: UnitInRange=%s,%s  CheckInteract(28yd)=%s  connected=%s", u, UnitName(u) or "?",
					tostring(a), tostring(b), tostring(CheckInteractDistance and CheckInteractDistance(u, 4)), tostring(UnitIsConnected(u))))
			end
		end
	else
		say("/rrf, /rrf test, /rrf lock, /rrf pull [s], /rrf reset")
	end
end
