-- Retail Raid Frames: raid manager panel (opens from the tab on the left edge of the frames).
-- Member count, roles, group filter, raid markers, ready / role check, pull timer, "everyone is
-- assistant", settings and lock. Everything is drawn with the colours and font of the active style.
local ADDON, ns = ...
local M = {}
ns.Manager = M
local Get, Set, L = ns.Get, ns.Set, ns.L

local WHITE = "Interface\\Buttons\\WHITE8X8"
local ROLE_ICON = "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES"
local ROLE_COORDS = {
	TANK = { 0, 19 / 64, 22 / 64, 41 / 64 },
	HEALER = { 20 / 64, 39 / 64, 1 / 64, 20 / 64 },
	DAMAGER = { 20 / 64, 39 / 64, 22 / 64, 41 / 64 },
}
local WIDTH, PAD, INNER = 200, 8, 184
local GAP = 6

local frame, registry, sections = nil, {}, {}
local lo -- ns.Layout (resolved lazily)

local function say(msg) DEFAULT_CHAT_FRAME:AddMessage("|cff1fb8f5Retail Raid Frames:|r " .. msg) end
local function InCombat() return InCombatLockdown and InCombatLockdown() end

---------------------------------------------------------------- group rights
local function InRaid() return GetNumRaidMembers and GetNumRaidMembers() > 0 end
local function InParty() return GetNumPartyMembers and GetNumPartyMembers() > 0 end
local function IsMock() return Get("mockEnabled") and ns.Mock and ns.Mock.list and #ns.Mock.list > 0 end

-- ready check, role check, pull timer
local function CanLead()
	if IsMock() then return true end
	if InRaid() then
		return (IsRaidLeader and IsRaidLeader()) or (IsRaidOfficer and IsRaidOfficer()) or false
	end
	if InParty() then return (IsPartyLeader and IsPartyLeader()) and true or false end
	return false
end
-- raid markers: leader / assistant in a raid, anybody in a 5-man group
local function CanMark()
	if IsMock() then return true end
	if InRaid() then return CanLead() end
	return InParty()
end
local function IsLeader()
	if IsMock() then return true end
	return (InRaid() and IsRaidLeader and IsRaidLeader()) and true or false
end

---------------------------------------------------------------- style
local FALLBACK = {
	mgrBtn = { 0.15, 0.17, 0.23, 1 }, mgrBtnHover = { 0.22, 0.26, 0.35, 1 }, mgrBtnOn = { 0.12, 0.72, 0.96, 1 },
	mgrText = { 0.95, 0.96, 0.99 }, mgrDim = { 0.60, 0.65, 0.76 }, mgrTitle = { 0.12, 0.72, 0.96 },
}
local function Scope() return lo and lo.Scope and lo.Scope() or "raid" end
local function Tok(name)
	local st = ns.StyleOf(Scope())
	return st[name] or FALLBACK[name]
end
local function FontPath()
	local st = ns.StyleOf(Scope())
	if st.mgrFont and ns.Frame and ns.Frame.FontPath then return ns.Frame.FontPath(st.mgrFont) end
	return STANDARD_TEXT_FONT
end

-- shrink the text until it fits the width (never wider than the button)
local function Fit(fs, text, maxW, size, minSize)
	local path = FontPath()
	fs:SetFont(path, size, "")
	fs:SetText(text or "")
	while size > (minSize or 8) and fs:GetStringWidth() > maxW do
		size = size - 1
		fs:SetFont(path, size, "")
	end
end

local function Register(entry) registry[#registry + 1] = entry; return entry end

local function Label(parent, size, kind, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	fs:SetJustifyH(justify or "LEFT")
	local e = Register({ type = "label", fs = fs, size = size, kind = kind or "mgrText", width = nil })
	e.set = function(text, maxW)
		e.text, e.maxW = text, maxW or e.maxW
		local c = Tok(e.kind)
		fs:SetTextColor(c[1], c[2], c[3])
		if e.maxW then Fit(fs, text, e.maxW, e.size) else fs:SetFont(FontPath(), e.size, ""); fs:SetText(text or "") end
	end
	return e
end

local function Tip(b, title, text)
	b.tipTitle, b.tipText = title, text
end

local function BtnPaint(b)
	local bg
	if b.on then bg = Tok("mgrBtnOn") elseif b.hover and b:IsEnabled() then bg = Tok("mgrBtnHover") else bg = Tok("mgrBtn") end
	local st = ns.StyleOf(Scope())
	local edge = st.mgrEdge
	b:SetBackdropColor(bg[1], bg[2], bg[3], 1)
	b:SetBackdropBorderColor(edge[1], edge[2], edge[3], edge[4] or 1)
	local enabled = b:IsEnabled() and true or false
	if b.icon then b.icon:SetAlpha(enabled and 1 or 0.35) end
	if b.label then
		local c = Tok("mgrText")
		if b.on then c = { 0.05, 0.05, 0.05 } end
		if not enabled then c = Tok("mgrDim") end
		b.label:SetTextColor(c[1], c[2], c[3])
		Fit(b.label, b.text or "", b.fitW or (b:GetWidth() - 8), b.size or 11)
	end
end

local function Button(parent, w, h, text, onClick, opts)
	opts = opts or {}
	local b = CreateFrame("Button", nil, parent)
	b:SetWidth(w); b:SetHeight(h)
	b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	if opts.icon then
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetWidth(opts.iconSize or (h - 6)); b.icon:SetHeight(opts.iconSize or (h - 6))
		b.icon:SetPoint("CENTER", 0, 0)
	else
		b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		b.label:SetPoint("LEFT", b, "LEFT", 4, 0)
		b.label:SetPoint("RIGHT", b, "RIGHT", -4, 0)
		b.label:SetJustifyH("CENTER")
		b.fitW = w - 10
		b.size = opts.size or 11
	end
	b.text = text
	b.onClick = onClick
	b:SetScript("OnClick", function(self, mouse)
		if self.onClick then self.onClick(self, mouse) end
	end)
	b:SetScript("OnEnter", function(self)
		self.hover = true
		BtnPaint(self)
		if self.tipTitle then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(self.tipTitle, 1, 1, 1)
			if self.tipText then GameTooltip:AddLine(self.tipText, 0.8, 0.8, 0.8, 1) end
			GameTooltip:Show()
		end
	end)
	b:SetScript("OnLeave", function(self)
		self.hover = false
		BtnPaint(self)
		GameTooltip:Hide()
	end)
	b.paint = function() BtnPaint(b) end
	b.setText = function(self, t) self.text = t; BtnPaint(self) end
	b.setEnabled = function(self, v)
		if v then self:Enable() else self:Disable() end
		BtnPaint(self)
	end
	Register({ type = "button", f = b })
	return b
end

---------------------------------------------------------------- sections
-- a section is a container frame with a fixed height; Relayout stacks the visible ones
local function Section(height)
	local s = CreateFrame("Frame", nil, frame)
	s:SetWidth(INNER); s:SetHeight(height)
	s.h = height
	sections[#sections + 1] = s
	return s
end

local function Header(sec, text)
	local e = Label(sec, 10, "mgrDim")
	e.fs:SetPoint("TOPLEFT", sec, "TOPLEFT", 0, 0)
	e.set(text, INNER)
	return e
end

---------------------------------------------------------------- pull timer
local pull = { endTime = nil, last = nil, dbm = false }
local pullFrame = CreateFrame("Frame")
pullFrame:Hide()

local function Announce(msg)
	local chan
	if InRaid() then
		chan = CanLead() and "RAID_WARNING" or "RAID"
	elseif InParty() then
		chan = "PARTY"
	end
	if chan and SendChatMessage then SendChatMessage(msg, chan) else say(msg) end
end

local function PullActive() return pull.endTime ~= nil and GetTime() < pull.endTime end

local function PullStop(silent)
	local was = pull.endTime ~= nil
	pull.endTime, pull.last = nil, nil
	pullFrame:Hide()
	if was and not silent and not pull.dbm then Announce(L["Pull cancelled"]) end
	if was and pull.dbm and not silent and SlashCmdList and SlashCmdList.DEADLYBOSSMODS then
		pcall(SlashCmdList.DEADLYBOSSMODS, "pull 0")
	end
	pull.dbm = false
	M.Update()
end

pullFrame:SetScript("OnUpdate", function()
	if not pull.endTime then pullFrame:Hide() return end
	local rem = math.ceil(pull.endTime - GetTime())
	if rem ~= pull.last then
		pull.last = rem
		if rem <= 0 then
			if not pull.dbm then Announce(L["Pull!"]) end
			pull.endTime, pull.last, pull.dbm = nil, nil, false
			pullFrame:Hide()
		elseif not pull.dbm and (rem == 10 or rem == 15 or rem == 20 or rem == 30 or rem <= 5) then
			Announce(string.format(L["Pull in %d"], rem))
		end
		M.Update()
	end
end)

function M.StartPull(sec)
	if not CanLead() then say(L["Only the leader or an assistant can start the timer."]) return end
	sec = math.floor(tonumber(sec) or Get("pullTime") or 10)
	if sec < 1 then sec = 1 end
	-- a boss mod already has a countdown with sound and a bar: let it do the work
	pull.dbm = false
	if DBM and SlashCmdList and SlashCmdList.DEADLYBOSSMODS then
		local ok = pcall(SlashCmdList.DEADLYBOSSMODS, "pull " .. sec)
		pull.dbm = ok and true or false
	end
	pull.endTime, pull.last = GetTime() + sec, nil
	if not pull.dbm then Announce(string.format(L["Pull in %d"], sec)) end
	pullFrame:Show()
	M.Update()
end
function M.PullActive() return PullActive() end
function M.StopPull() PullStop() end

---------------------------------------------------------------- actions
local function RaidInfo()
	if ToggleFriendsFrame then pcall(ToggleFriendsFrame, 5) end
	if RaidInfoFrame and RaidInfoFrame.Show then pcall(RaidInfoFrame.Show, RaidInfoFrame) end
end

local function SetMarker(index)
	if not UnitExists("target") and not IsMock() then say(L["Select a target first."]) return end
	if IsMock() then
		-- test mode: the selected test player gets the marker
		local sel = ns.Mock.selected and ns.Mock.list[ns.Mock.selected]
		if sel then sel.marker = (index ~= 0) and index or nil; ns.Layout.ApplyMock() end
		return
	end
	if SetRaidTarget then SetRaidTarget("target", index) end
end

local function EveryoneAssist(value)
	if SetEveryoneIsAssistant then pcall(SetEveryoneIsAssistant, value and true or false) end
end
local function EveryoneAssistValue()
	local getter = IsEveryoneAssistant or GetEveryoneIsAssistant
	if getter then
		local ok, v = pcall(getter)
		return ok and v and true or false
	end
	return false
end

---------------------------------------------------------------- building
local w = {} -- named widgets

local function BuildHead()
	local s = Section(18)
	w.members = Label(s, 12, "mgrTitle")
	w.members.fs:SetPoint("LEFT", s, "LEFT", 0, 0)
	w.count = Label(s, 12, "mgrText", "RIGHT")
	w.info = Button(s, 18, 18, "i", function() RaidInfo() end, { size = 11 })
	w.info:SetPoint("RIGHT", s, "RIGHT", 0, 0)
	Tip(w.info, L["Raid info"], L["Saved instances and the raid lockout list."])
	w.count.fs:SetPoint("RIGHT", w.info, "LEFT", -6, 0)
	return s
end

local function BuildRoles()
	local s = Section(22)
	w.roles = {}
	local tw = (INNER - 2 * 5) / 3
	for i, role in ipairs({ "TANK", "HEALER", "DAMAGER" }) do
		local t = CreateFrame("Frame", nil, s)
		t:SetWidth(tw); t:SetHeight(22)
		t:SetPoint("TOPLEFT", s, "TOPLEFT", (i - 1) * (tw + 5), 0)
		t:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
		t:EnableMouse(true)
		t.icon = t:CreateTexture(nil, "ARTWORK")
		t.icon:SetTexture(ROLE_ICON)
		local c = ROLE_COORDS[role]
		t.icon:SetTexCoord(c[1], c[2], c[3], c[4])
		t.icon:SetWidth(16); t.icon:SetHeight(16)
		t.icon:SetPoint("LEFT", t, "LEFT", 5, 0)
		t.text = Label(t, 11, "mgrText", "RIGHT")
		t.text.fs:SetPoint("RIGHT", t, "RIGHT", -5, 0)
		t.role = role
		t:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(L["role_" .. self.role], 1, 1, 1)
			GameTooltip:AddLine(L["Online / total with this role"], 0.8, 0.8, 0.8)
			GameTooltip:Show()
		end)
		t:SetScript("OnLeave", function() GameTooltip:Hide() end)
		Register({ type = "box", f = t })
		w.roles[role] = t
	end
	return s
end

local function BuildGroups()
	local s = Section(12 + 2 * 20 + 4)
	Header(s, L["Groups"])
	w.groups = {}
	local bw = (INNER - 3 * 4) / 4
	for g = 1, 8 do
		local b = Button(s, bw, 20, tostring(g), function(self)
			if InCombat() then say(L["Not available in combat."]) return end
			if IsShiftKeyDown() then lo.OnlyGroup(g) else lo.ToggleGroup(g) end
		end, { size = 11 })
		local col, row = (g - 1) % 4, math.floor((g - 1) / 4)
		b:SetPoint("TOPLEFT", s, "TOPLEFT", col * (bw + 4), -(12 + row * 24))
		Tip(b, string.format(L["Group %d"], g), L["Click: show or hide the group. Shift+click: only this group (again: all groups)."])
		w.groups[g] = b
	end
	return s
end

local function BuildMarks()
	local s = Section(12 + 2 * 26)
	Header(s, L["Raid markers"])
	w.marks = {}
	local bw = (INNER - 4 * 4) / 5
	for i = 1, 9 do
		local index = i == 9 and 0 or i
		local b = Button(s, bw, 24, "", function() SetMarker(index) end, { icon = true, iconSize = 18 })
		local col, row = (i - 1) % 5, math.floor((i - 1) / 5)
		b:SetPoint("TOPLEFT", s, "TOPLEFT", col * (bw + 4), -(12 + row * 28))
		if index == 0 then
			b.icon:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
			Tip(b, L["Clear marker"], L["Removes the marker from your target."])
		else
			b.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
			if SetRaidTargetIconTexture then SetRaidTargetIconTexture(b.icon, index) end
			Tip(b, L["Mark target"], L["Puts this marker on your current target."])
		end
		w.marks[i] = b
	end
	return s
end

local function BuildActions()
	local s = Section(3 * 24 + 2 * 4)
	w.ready = Button(s, INNER, 24, L["Ready check"], function() if DoReadyCheck then DoReadyCheck() end end)
	w.ready:SetPoint("TOPLEFT", s, "TOPLEFT", 0, 0)
	Tip(w.ready, L["Ready check"], L["Asks every player to confirm they are ready."])
	w.role = Button(s, INNER, 24, L["Role check"], function() if InitiateRolePoll then InitiateRolePoll() end end)
	w.role:SetPoint("TOPLEFT", s, "TOPLEFT", 0, -28)
	Tip(w.role, L["Role check"], L["Asks every player to pick a role."])
	w.pull = Button(s, INNER, 24, L["Pull timer"], function(self, mouse)
		if PullActive() or mouse == "RightButton" then PullStop() else M.StartPull() end
	end)
	w.pull:SetPoint("TOPLEFT", s, "TOPLEFT", 0, -56)
	return s
end

local function BuildAssist()
	local s = Section(20)
	local b = Button(s, 18, 18, "", function(self)
		self.on = not self.on
		EveryoneAssist(self.on)
		self:paint()
	end, { icon = true })
	b:SetPoint("LEFT", s, "LEFT", 0, 0)
	b.icon:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
	b.icon:SetWidth(18); b.icon:SetHeight(18)
	w.assist = b
	w.assistLabel = Label(s, 11, "mgrText")
	w.assistLabel.fs:SetPoint("LEFT", b, "RIGHT", 6, 0)
	w.assistLabel.set(L["Everyone is an assistant"], INNER - 26)
	Tip(b, L["Everyone is an assistant"], L["Every raid member can use the leader tools."])
	return s
end

local function BuildFoot()
	local s = Section(24 + 4 + 24 + 4 + 24)
	local half = (INNER - 4) / 2
	w.settings = Button(s, half, 24, L["Settings"], function() ns.OpenSettings() end)
	w.settings:SetPoint("TOPLEFT", s, "TOPLEFT", 0, 0)
	w.lock = Button(s, half, 24, "", function() Set("locked", not Get("locked")) end)
	w.lock:SetPoint("TOPLEFT", s, "TOPLEFT", half + 4, 0)
	w.hide = Button(s, INNER, 24, "", function()
		if InCombat() then say(L["Not available in combat."]) return end
		lo.ToggleFramesHidden()
	end)
	w.hide:SetPoint("TOPLEFT", s, "TOPLEFT", 0, -28)
	Tip(w.hide, L["Hide frames"], L["Hides the unit frames. The tab stays, so they can be shown again."])
	w.reset = Button(s, INNER, 24, L["Reset position"], function()
		local scope = Scope()
		local d = scope == "party" and ns.PARTY_DEFAULTS or {}
		Set("posX", d.posX or ns.DEFAULTS.posX, scope)
		Set("posY", d.posY or ns.DEFAULTS.posY, scope)
	end)
	w.reset:SetPoint("TOPLEFT", s, "TOPLEFT", 0, -56)
	return s
end

function M.Create(parent)
	lo = ns.Layout
	frame = CreateFrame("Frame", "RetailRaidFramesManager", parent)
	frame:SetWidth(WIDTH)
	frame:SetHeight(300)
	frame:SetFrameStrata("MEDIUM")
	frame:SetFrameLevel((parent:GetFrameLevel() or 1) + 30)
	frame:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
	frame:EnableMouse(true)
	frame:Hide()

	w.secHead = BuildHead()
	w.secRoles = BuildRoles()
	w.secGroups = BuildGroups()
	w.secMarks = BuildMarks()
	w.secActions = BuildActions()
	w.secAssist = BuildAssist()
	w.secFoot = BuildFoot()

	local acc = 0
	frame:SetScript("OnShow", function() M.Update() end)
	frame:SetScript("OnUpdate", function(_, dt)
		acc = acc + dt
		if acc >= 1 then acc = 0; M.Update() end
	end)
	return frame
end

function M.Frame() return frame end

---------------------------------------------------------------- content
local function Units()
	local out = {}
	if IsMock() then
		for _, e in ipairs(ns.Mock.list) do out[#out + 1] = { role = e.role, online = e.connected ~= false } end
		return out, (Get("mockKind") == "party") and 5 or 40
	end
	if InRaid() then
		for i = 1, GetNumRaidMembers() do
			local u = "raid" .. i
			if UnitExists(u) then
				out[#out + 1] = { role = ns.Data.Role(u), online = UnitIsConnected(u) and true or false }
			end
		end
		return out, 40
	end
	local units = { "player", "party1", "party2", "party3", "party4" }
	for _, u in ipairs(units) do
		if UnitExists(u) then out[#out + 1] = { role = ns.Data.Role(u), online = UnitIsConnected(u) and true or false } end
	end
	return out, 5
end

local function Relayout()
	local raid = lo.IsRaidContext()
	local show = {
		[w.secHead] = true, [w.secRoles] = true, [w.secGroups] = raid, [w.secMarks] = true,
		[w.secActions] = true, [w.secAssist] = IsLeader() and InRaid() and SetEveryoneIsAssistant ~= nil, [w.secFoot] = true,
	}
	local y = -PAD
	for _, s in ipairs(sections) do
		if show[s] then
			s:ClearAllPoints()
			s:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, y)
			s:Show()
			y = y - s.h - GAP
		else
			s:Hide()
		end
	end
	frame:SetHeight(-y - GAP + PAD)
end

function M.Update()
	if not frame or not frame:IsShown() then return end
	-- members and roles
	local units, cap = Units()
	local total = #units
	w.members.set(L["Members"], 110)
	w.count.set(string.format("%d/%d", total, cap), 60)
	local online, all = { TANK = 0, HEALER = 0, DAMAGER = 0 }, { TANK = 0, HEALER = 0, DAMAGER = 0 }
	for _, u in ipairs(units) do
		if u.role and all[u.role] then
			all[u.role] = all[u.role] + 1
			if u.online then online[u.role] = online[u.role] + 1 end
		end
	end
	for role, t in pairs(w.roles) do
		t.text.set(string.format("%d/%d", online[role], all[role]), 34)
	end

	-- groups
	if lo.IsRaidContext() then
		for g, b in ipairs(w.groups) do
			b.on = lo.GroupShown(g)
			b:setEnabled(not InCombat())
		end
	end

	-- markers
	local canMark = CanMark()
	for _, b in ipairs(w.marks) do b:setEnabled(canMark) end

	-- ready / role / pull
	local lead = CanLead()
	w.ready:setEnabled(lead)
	w.role:setEnabled(lead and (InitiateRolePoll ~= nil))
	w.pull:setEnabled(lead or PullActive())
	if PullActive() then
		w.pull:setText(string.format(L["Cancel (%d)"], math.max(0, math.ceil(pull.endTime - GetTime()))))
		w.pull.tipTitle, w.pull.tipText = L["Pull timer"], L["Click to cancel the countdown."]
	else
		w.pull:setText(string.format(L["Pull timer: %d s"], Get("pullTime") or 10))
		w.pull.tipTitle, w.pull.tipText = L["Pull timer"], L["Starts a countdown in the raid chat (or the boss mod timer). Right click cancels."]
	end

	-- everyone is an assistant
	if w.secAssist:IsShown() or (IsLeader() and InRaid() and SetEveryoneIsAssistant) then
		w.assist.on = EveryoneAssistValue()
		w.assist:paint()
	end

	-- bottom row
	w.lock:setText(Get("locked") and L["Unlock frames"] or L["Lock frames"])
	w.hide:setText(lo.FramesHidden() and L["Show frames"] or L["Hide frames"])

	Relayout()
end

function M.Restyle()
	if not frame then return end
	local st = ns.StyleOf(Scope())
	frame:SetBackdropColor(st.mgrBg[1], st.mgrBg[2], st.mgrBg[3], st.mgrBg[4])
	frame:SetBackdropBorderColor(st.mgrEdge[1], st.mgrEdge[2], st.mgrEdge[3], st.mgrEdge[4])
	for _, e in ipairs(registry) do
		if e.type == "button" then
			e.f:paint()
		elseif e.type == "box" then
			local bg = Tok("mgrBtn")
			e.f:SetBackdropColor(bg[1], bg[2], bg[3], 1)
			e.f:SetBackdropBorderColor(st.mgrEdge[1], st.mgrEdge[2], st.mgrEdge[3], st.mgrEdge[4] or 1)
		elseif e.type == "label" and e.text then
			e.set(e.text, e.maxW)
		end
	end
	if frame:IsShown() then M.Update() end
end

ns.On("SETTING_CHANGED", function(key)
	if key == "style" or key == "*" or key == "locked" or key == "pullTime" or key == "hiddenGroups"
		or key == "mockEnabled" or key:sub(1, 4) == "mock" then
		M.Restyle()
	end
end)
ns.Event("RAID_ROSTER_UPDATE", function() M.Update() end)
ns.Event("PARTY_MEMBERS_CHANGED", function() M.Update() end)
ns.Event("PARTY_LEADER_CHANGED", function() M.Update() end)
ns.Event("PLAYER_ROLES_ASSIGNED", function() M.Update() end)
ns.Event("PLAYER_TARGET_CHANGED", function() M.Update() end)
ns.Event("PLAYER_REGEN_ENABLED", function() M.Update() end)
ns.Event("PLAYER_REGEN_DISABLED", function() M.Update() end)
