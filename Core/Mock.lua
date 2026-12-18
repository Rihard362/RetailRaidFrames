-- Retail Raid Frames: mock players for visual setup
local ADDON, ns = ...
local M = { list = {}, selected = nil }
ns.Mock = M
local Get = ns.Get

local PREFIX = { "Ar", "Bel", "Cor", "Dra", "El", "Fen", "Gor", "Hal", "Il", "Jar", "Kal", "Lor", "Mor", "Nar", "Or", "Pyr", "Qui", "Ryn", "Sar", "Tor", "Ul", "Vor", "Wyn", "Xan", "Yar", "Zul" }
local MIDDLE = { "a", "e", "i", "o", "u", "an", "en", "or", "il", "ar", "ul" }
local SUFFIX = { "ion", "dar", "mar", "nis", "thor", "gas", "wen", "rak", "lis", "dor", "mir", "vyn", "tas", "rel" }
local DEBUFF_TYPES = { "Magic", "Curse", "Disease", "Poison" } -- engine-level dispel categories
local READY = { "ready", "notready", "waiting" }
local ROLES = { "TANK", "HEALER", "DAMAGER" }

-- deterministic generator: never touches the global math.random state
local state = 1
local function seed(s) state = (tonumber(s) or 1) * 2654435761 % 4294967296; if state == 0 then state = 1 end end
local function rnd(n)
	state = (state * 1664525 + 1013904223) % 4294967296
	return math.floor(state / 4294967296 * n) + 1
end
local function chance(percent) return rnd(100) <= percent end
local function pick(t) return t[rnd(#t)] end

local function classList()
	local out = {}
	if CLASS_SORT_ORDER then
		for _, c in ipairs(CLASS_SORT_ORDER) do out[#out + 1] = c end
	elseif RAID_CLASS_COLORS then
		for c in pairs(RAID_CLASS_COLORS) do out[#out + 1] = c end
		table.sort(out)
	end
	if #out == 0 then out[1] = "WARRIOR" end
	return out
end

local function makeName()
	local n = pick(PREFIX)
	if chance(50) then n = n .. pick(MIDDLE) end
	return n .. pick(SUFFIX)
end

local function fillAuras(list, count, icons, withType, now)
	list.n = count
	for i = 1, count do
		local e = list[i] or {}
		list[i] = e
		local it = pick(icons)
		e.icon, e.name = it.icon, it.name
		e.count = chance(30) and rnd(5) or 0
		e.dur = 6 + rnd(24)
		e.exp = now + rnd(e.dur)
		e.btype = withType and pick(DEBUFF_TYPES) or nil
	end
end

function M.Generate()
	local classes = classList()
	local icons = ns.Data.SpellIcons()
	seed(Get("mockSeed"))
	local count = math.max(1, math.min(Get("mockKind") == "party" and 5 or 40, Get("mockCount")))
	local now = GetTime and GetTime() or 0
	local list = {}
	local tanks = count >= 10 and 2 or (count >= 3 and 1 or 0)
	local healers = math.max(count >= 5 and 1 or 0, math.floor(count / 5))
	for i = 1, count do
		local e = { exists = true, group = math.floor((i - 1) / 5) + 1 }
		e.name = makeName()
		e.class = pick(classes)
		if i <= tanks then e.role = "TANK" elseif i <= tanks + healers then e.role = "HEALER" else e.role = "DAMAGER" end
		e.connected = not chance(Get("mockOffline"))
		e.dead = e.connected and chance(Get("mockDead"))
		e.ghost = e.dead and chance(30)
		e.hpmax = (40 + rnd(60)) * 1000
		e.hp = e.dead and 0 or math.floor(e.hpmax * (chance(55) and 1 or (20 + rnd(80)) / 100))
		e.heal = (Get("mockHeals") and not e.dead and e.hp < e.hpmax and chance(50)) and math.floor((e.hpmax - e.hp) * (rnd(100) / 100)) or 0
		e.powermax = 10000
		e.power = rnd(10000)
		local pc = pick({ { 0.1, 0.3, 0.95 }, { 0.9, 0.2, 0.2 }, { 1, 0.85, 0.2 } })
		e.pr, e.pg, e.pb = pc[1], pc[2], pc[3]
		e.inRange = not chance(Get("mockRange"))
		e.threat = chance(Get("mockAggro")) and 3 or 0
		e.marker = (Get("mockMarkers") and chance(18)) and rnd(8) or nil
		e.leader = (i == 1)
		e.assist = (i == 2)
		e.ready = Get("mockReady") and pick(READY) or nil
		e.buffs, e.dispels, e.debuffs = { n = 0 }, { n = 0 }, { n = 0 }
		if Get("mockAuras") and not e.dead then
			fillAuras(e.buffs, rnd(4) - 1, icons, false, now)
		end
		if Get("mockDebuffs") and not e.dead then
			fillAuras(e.dispels, chance(45) and rnd(2) or 0, icons, true, now)
			fillAuras(e.debuffs, chance(35) and rnd(3) or 0, icons, false, now)
		end
		e.dispelType = e.dispels.n > 0 and e.dispels[1].btype or nil
		list[i] = e
	end
	M.list = list
	if M.selected and not list[M.selected] then M.selected = nil end
	for i, e in ipairs(list) do e.selected = (M.selected == i) end
	return list
end

function M.Select(i)
	M.selected = i
	for j, e in ipairs(M.list) do e.selected = (j == i) end
end

-- random-walk health so animations (health, heals, aura timers) can be judged live
function M.Tick()
	if not Get("mockSim") then return false end
	for _, e in ipairs(M.list) do
		if e.connected and not e.dead then
			local delta = (rnd(21) - 11) / 100 * e.hpmax
			e.hp = math.max(1, math.min(e.hpmax, math.floor(e.hp + delta)))
			e.power = math.max(0, math.min(e.powermax, e.power + (rnd(21) - 11) * 100))
			if Get("mockHeals") then
				e.heal = (e.hp < e.hpmax and chance(40)) and math.floor((e.hpmax - e.hp) * rnd(100) / 100) or 0
			end
		end
	end
	return true
end
