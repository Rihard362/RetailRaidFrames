-- Retail Raid Frames: unit data queries (real units). Mock data lives in Mock.lua
local ADDON, ns = ...
local D = {}
ns.Data = D
local Get = ns.Get

local DEFAULT_POWER = { r = 0.2, g = 0.4, b = 0.9 }

-- Some clients/servers answer role queries about a unit token that is not (yet) in the group with a
-- chat line like "party3 is not in your group". Only ask about confirmed members and hide such lines.
local function InGroup(unit)
	if UnitIsUnit(unit, "player") then return true end
	return (UnitInParty and UnitInParty(unit)) or (UnitInRaid and UnitInRaid(unit) ~= nil) or false
end

if ChatFrame_AddMessageEventFilter then
	ChatFrame_AddMessageEventFilter("CHAT_MSG_SYSTEM", function(_, _, msg)
		if type(msg) == "string" and (msg:find("^party%d ") or msg:find("^raid%d+ ")) then
			return true
		end
	end)
end

local function Role(unit)
	if not InGroup(unit) then return nil end
	if UnitGroupRolesAssigned then
		local ok, tank, healer, dps = pcall(UnitGroupRolesAssigned, unit)
		if ok then
			if tank then return "TANK" elseif healer then return "HEALER" elseif dps then return "DAMAGER" end
		end
	end
	-- GetPartyAssignment prints "<unit> is not in your group" for non-raid units
	if GetPartyAssignment and UnitInRaid and UnitInRaid(unit) then
		local ok, mt = pcall(GetPartyAssignment, "MAINTANK", unit)
		if ok and mt then return "TANK" end
	end
	return nil
end

D.Role = Role

function D.QueryHealth(unit, d)
	d.hp = UnitHealth(unit) or 0
	d.hpmax = math.max(UnitHealthMax(unit) or 1, 1)
	d.dead = UnitIsDeadOrGhost(unit) and true or false
	d.ghost = UnitIsGhost(unit) and true or false
	d.connected = UnitIsConnected(unit) and true or false
	d.heal = (UnitGetIncomingHeals and UnitGetIncomingHeals(unit)) or 0
end

function D.QueryPower(unit, d)
	local ptype, token = UnitPowerType(unit)
	d.power = UnitPower(unit) or 0
	d.powermax = UnitPowerMax(unit) or 0
	local c = PowerBarColor and (PowerBarColor[token] or PowerBarColor[ptype]) or DEFAULT_POWER
	d.pr, d.pg, d.pb = c.r or 0.2, c.g or 0.4, c.b or 0.9
end

function D.QueryRange(unit, d)
	if UnitIsUnit(unit, "player") then
		d.inRange = true
	else
		-- 3.3.5a: UnitInRange returns ONE value (true/false, nil for units outside the group);
		-- later clients add a second "checked" value. Support both.
		if not UnitIsConnected(unit) then
			d.inRange = true
			return
		end
		local mode = ns.Get and ns.Get("rangeMode") or "auto"
		local ok = true
		if mode ~= "distance" and UnitInRange then
			local inRange, checked = UnitInRange(unit)
			if checked ~= nil then
				ok = not (checked and not inRange)
			elseif inRange then
				ok = true
			else
				-- 3.3.5a returns nil (not false) for group members that are out of range;
				-- units outside the group (target, ...) are never faded
				ok = not (UnitInParty(unit) or UnitInRaid(unit))
			end
		end
		if ok and mode ~= "auto" and CheckInteractDistance then
			-- 28 yards (follow distance); only meaningful for visible units
			ok = CheckInteractDistance(unit, 4) and true or false
		end
		d.inRange = ok
	end
end

-- small queries: events that change one thing ask for that thing only
function D.QueryThreat(unit, d)
	d.threat = UnitThreatSituation and UnitThreatSituation(unit) or 0
end

function D.QueryFlags(unit, d)
	d.role = Role(unit)
	D.QueryThreat(unit, d)
	d.selected = UnitIsUnit(unit, "target") and true or false
	d.marker = GetRaidTargetIndex(unit)
	local status = GetReadyCheckStatus and GetReadyCheckStatus(unit)
	d.ready = status
	d.leader, d.assist = false, false
	local idx = UnitInRaid(unit)
	if idx then
		local _, rank = GetRaidRosterInfo(idx + 1)
		d.leader = rank == 2
		d.assist = rank == 1
		d.guide = false
	else
		-- Party: the real leader is the one GetPartyLeaderIndex() points at (0 = player).
		-- Some servers also report UnitIsPartyLeader for a second player (the "guide" flag
		-- of a Dungeon Finder group): that one gets the green flag, and only if he is not the leader.
		local pidx = (unit == "player") and 0 or tonumber(unit:match("^party(%d)$") or "")
		local real = pidx ~= nil and GetPartyLeaderIndex and GetPartyLeaderIndex() == pidx
		if pidx == nil then real = UnitIsPartyLeader(unit) and true or false end
		d.leader = real and true or false
		d.guide = (not d.leader) and UnitIsPartyLeader(unit) and HasLFGRestrictions and HasLFGRestrictions() and true or false
	end
end

---------------------------------------------------------------- auras
local function slot(list, n)
	local e = list[n]
	if not e then e = {}; list[n] = e end
	return e
end

-- d.buffs / d.dispels / d.debuffs: arrays with .n = number of valid entries
-- cfg: the settings cache of the button (buffMax, buffOnlyMine, debuffMax, dispelMax, dispelGlow)
function D.QueryAuras(unit, d, cfg)
	d.buffs = d.buffs or { n = 0 }
	d.dispels = d.dispels or { n = 0 }
	d.debuffs = d.debuffs or { n = 0 }
	local buffs, dispels, debuffs = d.buffs, d.dispels, d.debuffs
	buffs.n, dispels.n, debuffs.n = 0, 0, 0
	d.dispelType = nil

	local maxB, onlyMine = cfg.buffMax, cfg.buffOnlyMine
	if maxB > 0 then
		for i = 1, 40 do
			local name, _, icon, count, _, dur, exp, caster = UnitBuff(unit, i)
			if not name then break end
			if not onlyMine or caster == "player" then
				local n = buffs.n + 1
				local e = slot(buffs, n)
				e.icon, e.count, e.dur, e.exp, e.index, e.btype = icon, count, dur, exp, i, nil
				buffs.n = n
				if n >= maxB then break end
			end
		end
	end

	local maxD, maxX = cfg.debuffMax, cfg.dispelMax
	local wantType = cfg.dispelGlow
	-- nothing is shown from the debuffs: no need to walk through them
	for i = 1, ((maxD > 0 or maxX > 0 or wantType) and 40 or 0) do
		local name, _, icon, count, btype, dur, exp = UnitDebuff(unit, i)
		if not name then break end
		if btype and not d.dispelType then d.dispelType = btype end
		local list, cap
		if btype then list, cap = dispels, maxX else list, cap = debuffs, maxD end
		if list.n < cap then
			local n = list.n + 1
			local e = slot(list, n)
			e.icon, e.count, e.dur, e.exp, e.btype, e.index = icon, count, dur, exp, btype, i
			list.n = n
		end
		if dispels.n >= maxX and debuffs.n >= maxD and (d.dispelType or not wantType) then break end
	end
end

function D.Query(unit, d)
	if not unit or not UnitExists(unit) then
		d.exists = false
		return d
	end
	d.exists = true
	d.name = UnitName(unit) or UNKNOWN
	local _, class = UnitClass(unit)
	d.class = class
	D.QueryHealth(unit, d)
	D.QueryPower(unit, d)
	D.QueryRange(unit, d)
	D.QueryFlags(unit, d)
	return d
end

---------------------------------------------------------------- spell icons for mock auras (taken from the player's spellbook, nothing hardcoded)
function D.SpellIcons()
	if D._icons then return D._icons end
	local list, seen = {}, {}
	if GetSpellTexture then
		for i = 1, 300 do
			local tex = GetSpellTexture(i, BOOKTYPE_SPELL or "spell")
			if not tex then break end
			if not seen[tex] then
				seen[tex] = true
				list[#list + 1] = { icon = tex, name = GetSpellName and GetSpellName(i, BOOKTYPE_SPELL or "spell") or "?" }
				if #list >= 40 then break end
			end
		end
	end
	if #list == 0 then list[1] = { icon = "Interface\\Icons\\INV_Misc_QuestionMark", name = "?" } end
	D._icons = list
	return list
end
ns.On("SPELLS_CHANGED", function() D._icons = nil end)
ns.Event("SPELLS_CHANGED", function() D._icons = nil end)
