-- Retail Raid Frames: container, secure group headers, mock layer, manager tab
local ADDON, ns = ...
local Lo = {}
ns.Layout = Lo
local Get, Set, L = ns.Get, ns.Set, ns.L

local GROUP_GAP, TITLE_H = 4, 14
local root, panel, realHolder, mockHolder, tab, mgr
local framesHidden, ApplyHidden = false, nil
local headers = { groups = {}, combined = nil, party = nil }
local titles = {}
local mockButtons = {}
local pending = false
local activeScope = "raid"
local WHITE = "Interface\\Buttons\\WHITE8X8"

local function InCombat() return InCombatLockdown and InCombatLockdown() end
local function raidSize() return GetNumRaidMembers and GetNumRaidMembers() or 0 end
local function partySize() return GetNumPartyMembers and GetNumPartyMembers() or 0 end

---------------------------------------------------------------- geometry
local function Metrics(scope)
	return Get("frameW", scope), Get("frameH", scope), Get("spacing", scope), Get("orient", scope) == "vertical"
end

-- padding between the container edge and the frames; none when there is no panel
local function Pad(scope)
	return Get("showPanel", scope) and 3 or 0
end

---------------------------------------------------------------- group filter (raid manager buttons 1-8)
-- hiddenGroups is a string of the hidden group numbers, for example "38"
function Lo.GroupShown(g)
	local hidden = Get("hiddenGroups") or ""
	return not hidden:find(tostring(g), 1, true)
end
local function SetHiddenGroups(hidden)
	local t = {}
	for g = 1, 8 do if hidden[g] then t[#t + 1] = g end end
	Set("hiddenGroups", table.concat(t))
end
function Lo.ToggleGroup(g)
	local hidden = {}
	for k = 1, 8 do hidden[k] = not Lo.GroupShown(k) end
	hidden[g] = not hidden[g]
	SetHiddenGroups(hidden)
end
-- only this group; the same click again shows everything
function Lo.OnlyGroup(g)
	local only = true
	for k = 1, 8 do
		if (k == g) ~= Lo.GroupShown(k) then only = false end
	end
	local hidden = {}
	for k = 1, 8 do hidden[k] = (not only) and k ~= g end
	SetHiddenGroups(hidden)
end
-- display position of a group: hidden groups do not leave a gap
local function Slot(g)
	local n = 0
	for k = 1, g do if Lo.GroupShown(k) then n = n + 1 end end
	return n
end
local function AnyGroupShown()
	for k = 1, 8 do if Lo.GroupShown(k) then return true end end
	return false
end

-- position (relative to content top-left) of unit slot i in a flowing grid
local function SlotCombined(i, per, vertical, w, h, sp)
	local col, row
	if vertical then col = math.floor((i - 1) / per); row = (i - 1) % per
	else row = math.floor((i - 1) / per); col = (i - 1) % per end
	return col * (w + sp), -row * (h + sp)
end

local function GroupOrigin(g, vertical, w, h, sp, titleH)
	g = Slot(g)
	if vertical then return (g - 1) * (w + sp + GROUP_GAP), -titleH end
	return 0, -((g - 1) * (titleH + h + GROUP_GAP) + titleH)
end

-- what the layout has to show right now: kind, counts
local function Context()
	local mock = Get("mockEnabled") and ns.Mock.list and #ns.Mock.list > 0
	if mock then
		local n = #ns.Mock.list
		if Get("mockKind") == "party" then return { kind = "party", scope = "party", n = math.min(n, 5), mock = true } end
		if Get("layout", "raid") == "groups" then
			local counts = {}
			for _, e in ipairs(ns.Mock.list) do
				if Lo.GroupShown(e.group) then counts[e.group] = (counts[e.group] or 0) + 1 end
			end
			return { kind = "groups", scope = "raid", counts = counts, mock = true }
		end
		local shown = 0
		for _, e in ipairs(ns.Mock.list) do if Lo.GroupShown(e.group) then shown = shown + 1 end end
		return { kind = "combined", scope = "raid", n = shown, mock = true }
	end
	if raidSize() > 0 then
		if Get("layout", "raid") == "groups" then
			local counts = {}
			for i = 1, raidSize() do
				local _, _, sub = GetRaidRosterInfo(i)
				if sub and Lo.GroupShown(sub) then counts[sub] = (counts[sub] or 0) + 1 end
			end
			return { kind = "groups", scope = "raid", counts = counts }
		end
		local shown = 0
		for i = 1, raidSize() do
			local _, _, sub = GetRaidRosterInfo(i)
			if not sub or Lo.GroupShown(sub) then shown = shown + 1 end
		end
		return { kind = "combined", scope = "raid", n = shown }
	end
	if Get("partyStyle") and (partySize() > 0 or Get("showSolo")) then
		return { kind = "party", scope = "party", n = partySize() + 1 }
	end
	return { kind = "none", scope = activeScope }
end

local function Extent(ctx)
	local w, h, sp, vertical = Metrics(ctx.scope)
	if ctx.kind == "groups" then
		local titleH = Get("showTitles", "raid") and TITLE_H or 0
		local maxG, maxC = 1, 1
		for g, c in pairs(ctx.counts) do
			if c > 0 then maxG = math.max(maxG, Slot(g)); maxC = math.max(maxC, c) end
		end
		if vertical then
			return maxG * w + (maxG - 1) * (sp + GROUP_GAP), titleH + maxC * h + (maxC - 1) * sp
		end
		return maxC * w + (maxC - 1) * sp, maxG * (titleH + h) + (maxG - 1) * GROUP_GAP
	end
	local per = ctx.kind == "party" and 5 or Get("perColumn", "raid")
	local n = math.max(1, ctx.n or 1)
	local major = math.min(n, per)
	local minor = math.ceil(n / per)
	if vertical then
		return minor * w + (minor - 1) * sp, major * h + (major - 1) * sp
	end
	return major * w + (major - 1) * sp, minor * h + (minor - 1) * sp
end

---------------------------------------------------------------- container
local function PlaceRoot(scope)
	scope = scope or activeScope
	local s = Get("scale", scope)
	root:SetScale(s)
	root:ClearAllPoints()
	root:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", Get("posX", scope) / s, Get("posY", scope) / s)
end

local function SavePosition()
	local s = root:GetScale()
	-- read both values first: every Set re-places the frame
	local x, y = root:GetLeft() * s, root:GetTop() * s
	local scope = activeScope
	Set("posX", x, scope)
	Set("posY", y, scope)
end

local function BuildRoot()
	root = CreateFrame("Frame", "RetailRaidFramesContainer", UIParent)
	root:SetFrameStrata("MEDIUM")
	root:SetClampedToScreen(true)
	root:SetMovable(true)
	root:SetWidth(100)
	root:SetHeight(100)

	panel = CreateFrame("Frame", nil, root)
	panel:SetAllPoints(root)
	panel:SetFrameLevel(root:GetFrameLevel())
	panel:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })

	realHolder = CreateFrame("Frame", nil, root)
	realHolder:SetAllPoints(root)
	realHolder:SetFrameLevel(root:GetFrameLevel() + 1)

	mockHolder = CreateFrame("Frame", nil, root)
	mockHolder:SetAllPoints(root)
	mockHolder:SetFrameLevel(root:GetFrameLevel() + 20)
	mockHolder:Hide()

	for g = 1, 8 do
		local fs = root:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		fs:SetText((GROUP or "Group") .. " " .. g)
		fs:Hide()
		titles[g] = fs
	end
	PlaceRoot()
end

---------------------------------------------------------------- real headers
local function NewHeader(name, scope)
	local h = CreateFrame("Frame", name, realHolder, "SecureGroupHeaderTemplate")
	h.rrfCtx = scope
	h:SetAttribute("template", "RRFUnitButtonTemplate")
	h:SetAttribute("templateType", "Button")
	h.initialConfigFunction = function(self)
		self:SetWidth(Get("frameW", scope))
		self:SetHeight(Get("frameH", scope))
	end
	-- SecureGroupHeaderTemplate is hidden by default
	h:Show()
	return h
end

local function BuildHeaders()
	for g = 1, 8 do headers.groups[g] = NewHeader("RRFGroupHeader" .. g, "raid") end
	headers.combined = NewHeader("RRFCombinedHeader", "raid")
	headers.party = NewHeader("RRFPartyHeader", "party")
end

local function FlowAttrs(h, vertical, sp)
	if vertical then
		h:SetAttribute("point", "TOP"); h:SetAttribute("xOffset", 0); h:SetAttribute("yOffset", -sp)
		h:SetAttribute("columnAnchorPoint", "LEFT")
	else
		h:SetAttribute("point", "LEFT"); h:SetAttribute("xOffset", sp); h:SetAttribute("yOffset", 0)
		h:SetAttribute("columnAnchorPoint", "TOP")
	end
	h:SetAttribute("columnSpacing", sp)
end

local function ResizeChildren(h, w, hh)
	for i = 1, 40 do
		local c = h:GetAttribute("child" .. i)
		if type(c) ~= "table" or not c.SetWidth then break end
		c:SetWidth(w)
		c:SetHeight(hh)
	end
end

local function SortAttrs(h)
	local by = Get("sortBy", "raid")
	local shown = {}
	for g = 1, 8 do if Lo.GroupShown(g) then shown[#shown + 1] = g end end
	h:SetAttribute("groupFilter", #shown > 0 and table.concat(shown, ",") or "1,2,3,4,5,6,7,8")
	if by == "CLASS" then
		h:SetAttribute("groupBy", "CLASS")
		h:SetAttribute("groupingOrder", table.concat(CLASS_SORT_ORDER or {}, ","))
		h:SetAttribute("sortMethod", "NAME")
	elseif by == "NAME" then
		h:SetAttribute("groupBy", nil)
		h:SetAttribute("sortMethod", "NAME")
	elseif by == "ROLE" then
		h:SetAttribute("groupBy", "ROLE")
		h:SetAttribute("groupingOrder", "MAINTANK,MAINASSIST")
		h:SetAttribute("sortMethod", "INDEX")
	else
		h:SetAttribute("groupBy", "GROUP")
		h:SetAttribute("groupingOrder", "1,2,3,4,5,6,7,8")
		h:SetAttribute("sortMethod", "INDEX")
	end
end

-- party order: the secure header can only sort by index / name / explicit name list
local ROLE_RANK = { TANK = 1, HEALER = 2, DAMAGER = 3 }
local function PartySortAttrs(pt)
	local by = Get("partySort")
	if by == "ROLE" and not (GetNumRaidMembers and GetNumRaidMembers() > 0) then
		local list = {}
		local units = { "player", "party1", "party2", "party3", "party4" }
		for i, u in ipairs(units) do
			if UnitExists(u) then
				local name = UnitName(u)
				if name then
					list[#list + 1] = { name = name, rank = ROLE_RANK[ns.Data.Role(u) or ""] or 4, i = i }
				end
			end
		end
		table.sort(list, function(a, b)
			if a.rank ~= b.rank then return a.rank < b.rank end
			return a.i < b.i
		end)
		local names = {}
		for i, e in ipairs(list) do names[i] = e.name end
		pt:SetAttribute("nameList", table.concat(names, ","))
		pt:SetAttribute("sortMethod", "NAMELIST")
	elseif by == "NAME" then
		pt:SetAttribute("nameList", nil)
		pt:SetAttribute("sortMethod", "NAME")
	else
		pt:SetAttribute("nameList", nil)
		pt:SetAttribute("sortMethod", "INDEX")
	end
end
Lo.PartySortAttrs = PartySortAttrs

function Lo.ApplyReal()
	if not root then return end
	if InCombat() then pending = true return end
	local enabled = Get("enabled")

	-- raid profile
	do
		local w, h, sp, vertical = Metrics("raid")
		local pad = Pad("raid")
		local titleH = Get("showTitles", "raid") and TITLE_H or 0
		local mode = Get("layout", "raid")
		for g = 1, 8 do
			local hd = headers.groups[g]
			FlowAttrs(hd, vertical, sp)
			hd:SetAttribute("groupFilter", tostring(g))
			hd:SetAttribute("sortMethod", "INDEX")
			hd:SetAttribute("unitsPerColumn", 5)
			hd:SetAttribute("maxColumns", 1)
			hd:SetAttribute("showRaid", enabled and mode == "groups" and Lo.GroupShown(g) or false)
			local gx, gy = GroupOrigin(g, vertical, w, h, sp, titleH)
			hd:ClearAllPoints()
			hd:SetPoint("TOPLEFT", root, "TOPLEFT", pad + gx, -pad + gy)
			ResizeChildren(hd, w, h)
		end
		local per = Get("perColumn", "raid")
		local cb = headers.combined
		FlowAttrs(cb, vertical, sp)
		SortAttrs(cb)
		cb:SetAttribute("unitsPerColumn", per)
		cb:SetAttribute("maxColumns", math.ceil(40 / per))
		cb:SetAttribute("showRaid", enabled and mode == "combined" and AnyGroupShown() or false)
		cb:ClearAllPoints()
		cb:SetPoint("TOPLEFT", root, "TOPLEFT", pad, -pad)
		ResizeChildren(cb, w, h)
	end

	-- party profile
	do
		local w, h, sp, vertical = Metrics("party")
		local pad = Pad("party")
		local pt = headers.party
		FlowAttrs(pt, vertical, sp)
		PartySortAttrs(pt)
		pt:SetAttribute("unitsPerColumn", 5)
		pt:SetAttribute("maxColumns", 1)
		pt:SetAttribute("showParty", enabled and Get("partyStyle") or false)
		pt:SetAttribute("showPlayer", true)
		pt:SetAttribute("showSolo", enabled and Get("partyStyle") and Get("showSolo") or false)
		pt:ClearAllPoints()
		pt:SetPoint("TOPLEFT", root, "TOPLEFT", pad, -pad)
		ResizeChildren(pt, w, h)
		-- the party header must never show while we are in a raid
		if RegisterStateDriver then
			RegisterStateDriver(pt, "visibility", "[group:raid] hide; show")
		end
	end
end

---------------------------------------------------------------- mock layer
local mockMenu
local function RefreshMock() Lo.ApplyMock() end

-- right click on a test player: actions to check how each state looks
local function MockMenuInit(self, level)
	local b = self.rrfButton
	local d = b and b.mock
	if not d then return end
	local function add(text, func, checked, isTitle)
		local info = {}
		info.text = text
		info.notCheckable = not checked and true or nil
		info.checked = checked
		info.isTitle = isTitle
		info.func = func
		UIDropDownMenu_AddButton(info, level)
	end
	add(d.name, nil, nil, true)
	add(L["Set as target"], function() ns.Mock.Select(b.index); RefreshMock() end)
	add(L["Dead"], function() d.dead = not d.dead; d.hp = d.dead and 0 or d.hpmax; RefreshMock() end, d.dead)
	add(L["Offline"], function() d.connected = not d.connected; RefreshMock() end, not d.connected)
	add(L["Out of range"], function() d.inRange = not d.inRange; RefreshMock() end, not d.inRange)
	add(L["With aggro"], function() d.threat = (d.threat or 0) >= 2 and 0 or 3; RefreshMock() end, (d.threat or 0) >= 2)
	add(L["Raid markers"], function() d.marker = d.marker and nil or (1 + (b.index % 8)); RefreshMock() end, d.marker ~= nil)
	add(L["Close"], function() end)
end

local function ShowMockMenu(btn)
	if not mockMenu then
		mockMenu = CreateFrame("Frame", "RetailRaidFramesMockMenu", UIParent, "UIDropDownMenuTemplate")
		UIDropDownMenu_Initialize(mockMenu, MockMenuInit, "MENU")
	end
	mockMenu.rrfButton = btn
	ToggleDropDownMenu(1, nil, mockMenu, "cursor", 0, 0)
end

local function MockButton(i)
	local b = mockButtons[i]
	if b then return b end
	b = CreateFrame("Button", "RRFMockButton" .. i, mockHolder)
	b.isMockBtn = true
	b.ctx = activeScope
	b:SetWidth(Get("frameW", activeScope))
	b:SetHeight(Get("frameH", activeScope))
	ns.Frame.Setup(b)
	ns.Frame.Register(b)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnClick", function(self, button)
		if button == "RightButton" then
			ShowMockMenu(self)
		else
			ns.Mock.Select(self.index)
			Lo.ApplyMock()
		end
	end)
	b:SetScript("OnEnter", function(self) RetailRaidFrames_UnitButton_OnEnter(self) end)
	b:SetScript("OnLeave", function(self) RetailRaidFrames_UnitButton_OnLeave(self) end)
	mockButtons[i] = b
	return b
end

function Lo.ApplyMock()
	if not root then return end
	if not Get("mockEnabled") then
		mockHolder:Hide()
		for _, b in pairs(mockButtons) do b.mock = nil; b:Hide() end
		realHolder:SetAlpha(1)
		return
	end
	local list = ns.Mock.list
	if #list == 0 then list = ns.Mock.Generate() end
	local ctx = Context()
	local scope = ctx.scope
	local w, h, sp, vertical = Metrics(scope)
	local pad = Pad(scope)
	local titleH = Get("showTitles", "raid") and TITLE_H or 0
	local perGroup = {}
	mockHolder:Show()
	realHolder:SetAlpha(0)
	-- players of hidden groups are not drawn (raid only)
	local vis = {}
	for idx, data in ipairs(list) do
		if ctx.kind == "party" or Lo.GroupShown(data.group) then vis[#vis + 1] = { data = data, idx = idx } end
	end
	for i, v in ipairs(vis) do
		local data = v.data
		local b = MockButton(i)
		b.index = v.idx
		b.mock = data
		b.ctx = scope
		local x, y
		if ctx.kind == "groups" then
			local g = data.group
			perGroup[g] = (perGroup[g] or 0) + 1
			local gx, gy = GroupOrigin(g, vertical, w, h, sp, titleH)
			if vertical then x, y = gx, gy - (perGroup[g] - 1) * (h + sp)
			else x, y = gx + (perGroup[g] - 1) * (w + sp), gy end
		else
			x, y = SlotCombined(i, ctx.kind == "party" and 5 or Get("perColumn", "raid"), vertical, w, h, sp)
		end
		b:SetWidth(w)
		b:SetHeight(h)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", mockHolder, "TOPLEFT", pad + x, -pad + y)
		ns.Frame.Apply(b)
		ns.Frame.UpdateAll(b)
		b:Show()
	end
	for i = #vis + 1, #mockButtons do
		mockButtons[i].mock = nil
		mockButtons[i]:Hide()
	end
end

---------------------------------------------------------------- sizing, titles, visibility
function Lo.UpdateSize()
	if not root then return end
	local ctx = Context()
	local scope = ctx.scope
	if scope ~= activeScope then activeScope = scope; PlaceRoot(scope) end
	if not Get("enabled") then root:Hide() return end
	-- The container must stay shown even without a group: the secure headers ignore roster events
	-- while they are not visible, so a hidden container would never pick up a party invite.
	root:Show()
	if ctx.kind == "none" then
		root:SetWidth(1)
		root:SetHeight(1)
		panel:Hide()
		for g = 1, 8 do titles[g]:Hide() end
		if tab then tab:Hide(); mgr:Hide(); tab.arrow:SetText(">") end
		return
	end
	if tab then Lo.UpdateManager(); if tab.rrfRestyle then tab.rrfRestyle() end end
	local pad = Pad(scope)
	local ew, eh = Extent(ctx)
	root:SetWidth(ew + pad * 2)
	root:SetHeight(eh + pad * 2)
	if Get("showPanel", scope) then
		panel:Show()
		local st = ns.StyleOf(scope)
		panel:SetBackdropColor(st.panelBg[1], st.panelBg[2], st.panelBg[3], Get("panelAlpha", scope))
		panel:SetBackdropBorderColor(st.panelEdge[1], st.panelEdge[2], st.panelEdge[3], st.panelEdge[4])
	else
		panel:Hide()
	end

	local w, h, sp, vertical = Metrics(scope)
	local showTitles = Get("showTitles", "raid")
	local titleH = showTitles and TITLE_H or 0
	for g = 1, 8 do
		local fs = titles[g]
		local c = ctx.kind == "groups" and showTitles and ctx.counts[g]
		if c and c > 0 then
			local gx, gy = GroupOrigin(g, vertical, w, h, sp, titleH)
			fs:SetFont(ns.Frame.FontPath(Get("nameFont", "raid")), Get("titleSize", "raid"), "")
			fs:ClearAllPoints()
			fs:SetPoint("BOTTOM", root, "TOPLEFT", pad + gx + (vertical and w or (w * 5 + sp * 4)) / 2, -pad + gy + 1)
			fs:Show()
		else
			fs:Hide()
		end
	end
	if ApplyHidden then ApplyHidden() end
end

function Lo.ApplyAll()
	if not root then return end
	activeScope = Context().scope
	PlaceRoot(activeScope)
	Lo.ApplyReal()
	Lo.UpdateSize()
	Lo.ApplyMock()
	Lo.UpdateManager()
	if ApplyHidden then ApplyHidden() end
end

---------------------------------------------------------------- state used by the manager panel
function Lo.Scope() return activeScope end
function Lo.IsRaidContext()
	local k = Context().kind
	return k == "groups" or k == "combined"
end
function Lo.FramesHidden() return framesHidden end
ApplyHidden = function()
	if not root then return end
	if framesHidden then
		panel:Hide()
		for g = 1, 8 do titles[g]:Hide() end
	end
	if InCombat() then pending = true return end
	if framesHidden then
		realHolder:Hide(); mockHolder:Hide()
	else
		realHolder:Show()
		if Get("mockEnabled") and #ns.Mock.list > 0 then mockHolder:Show() end
	end
end
function Lo.ToggleFramesHidden()
	framesHidden = not framesHidden
	ApplyHidden()
	if ns.Manager.Frame() then ns.Manager.Update() end
end

---------------------------------------------------------------- manager tab (left edge, like the retail raid manager)
local function BuildManager()
	tab = CreateFrame("Button", "RetailRaidFramesTab", root)
	tab:SetWidth(14); tab:SetHeight(60)
	tab:SetPoint("TOPRIGHT", root, "TOPLEFT", 0, -6)
	tab:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
	tab:SetBackdropColor(0.1, 0.1, 0.12, 0.9)
	tab:SetBackdropBorderColor(0, 0, 0, 1)
	tab.rrfRestyle = function()
		local st = ns.StyleOf(activeScope or "raid")
		tab:SetBackdropColor(st.mgrBg[1], st.mgrBg[2], st.mgrBg[3], 0.95)
		tab:SetBackdropBorderColor(st.mgrEdge[1], st.mgrEdge[2], st.mgrEdge[3], st.mgrEdge[4])
		local c = st.mgrTitle or { 0.12, 0.72, 0.96 }
		tab.arrow:SetTextColor(c[1], c[2], c[3])
		if mgr then ns.Manager.Restyle() end
	end
	tab.arrow = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	tab.arrow:SetPoint("CENTER", 0, 0)
	tab.arrow:SetText(">")
	tab:RegisterForDrag("LeftButton")
	tab:RegisterForClicks("LeftButtonUp")
	tab:SetScript("OnDragStart", function()
		if Get("locked") or InCombat() then return end
		root:StartMoving()
	end)
	tab:SetScript("OnDragStop", function()
		root:StopMovingOrSizing()
		SavePosition()
		PlaceRoot(activeScope)
	end)
	tab:SetScript("OnClick", function()
		if mgr:IsShown() then mgr:Hide(); tab.arrow:SetText(">") return end
		tab.rrfRestyle()
		-- open to the left of the tab, or to the right of the frames if there is no room on screen
		mgr:ClearAllPoints()
		local left = tab:GetLeft() or 0
		local scale = (root:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
		if left * scale < 150 then
			mgr:SetPoint("TOPLEFT", root, "TOPRIGHT", 4, -6)
		else
			mgr:SetPoint("TOPRIGHT", tab, "TOPLEFT", -1, 0)
		end
		mgr:Show(); tab.arrow:SetText("<")
	end)
	tab:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(L["Raid frames"])
		GameTooltip:AddLine(L["Drag to move, click to open the panel"], 0.8, 0.8, 0.8)
		GameTooltip:Show()
	end)
	tab:SetScript("OnLeave", function() GameTooltip:Hide() end)

	mgr = ns.Manager.Create(root)
	mgr:SetPoint("TOPRIGHT", tab, "TOPLEFT", -1, 0)
	tab.rrfRestyle()
end

function Lo.UpdateManager()
	if not tab then return end
	-- no group and no test players: nothing to manage, keep the tab hidden
	if Get("showManager") and Context().kind ~= "none" and Get("enabled") then tab:Show() else tab:Hide(); mgr:Hide(); tab.arrow:SetText(">") end
	if mgr:IsShown() then ns.Manager.Update() end
end

---------------------------------------------------------------- hide Blizzard party frames
local blizzDone
function Lo.HideBlizzard()
	if blizzDone or not Get("hideBlizzParty") or not Get("enabled") then return end
	if InCombat() then pending = true return end
	blizzDone = true
	for i = 1, 4 do
		local f = _G["PartyMemberFrame" .. i]
		if f then
			f:UnregisterAllEvents()
			f.Show = function() end
			f:Hide()
		end
	end
end

---------------------------------------------------------------- init & events
local function Init()
	BuildRoot()
	BuildHeaders()
	BuildManager()
	Lo.ApplyAll()
	Lo.HideBlizzard()
	if ns.Frame then ns.Frame.RefreshAll(true) end
end
ns.On("INIT", Init)

ns.On("SETTING_CHANGED", function(key)
	if not root then return end
	if key == "mockEnabled" or key:sub(1, 4) == "mock" and key ~= "mockSim" then
		if key ~= "mockEnabled" or Get("mockEnabled") then ns.Mock.Generate() end
	end
	if key == "hideBlizzParty" then Lo.HideBlizzard() end
	Lo.ApplyAll()
end)

-- the secure headers only react to PARTY_MEMBERS_CHANGED; nudge them ourselves (out of combat only)
local function RefreshHeaders()
	if InCombat() then pending = true return end
	if not SecureGroupHeader_Update then return end
	local function nudge(h)
		if h and h:IsVisible() then pcall(SecureGroupHeader_Update, h) end
	end
	for g = 1, 8 do nudge(headers.groups[g]) end
	nudge(headers.combined)
	nudge(headers.party)
end

local delayed
local applyRoster
local delayFrame = CreateFrame("Frame")
delayFrame:SetScript("OnUpdate", function(self, dt)
	if not delayed then return end
	delayed = delayed - dt
	if delayed <= 0 then
		delayed = nil
		if root then applyRoster() end
	end
end)

local lastRoster = 0
applyRoster = function()
	if not InCombat() and headers.party then PartySortAttrs(headers.party) end
	Lo.UpdateSize()
	RefreshHeaders()
	lastRoster = GetTime()
end

-- A raid that forms (or a zone change) sends dozens of roster events in a row. The first one is handled
-- at once; the others only restart a short timer, so the secure headers are rebuilt once at the end.
local function rosterChanged()
	if not root then return end
	if GetTime() - lastRoster >= 0.3 then applyRoster() end
	-- counts are sometimes not final during the first event of an invite: check again shortly
	delayed = 0.5
end
ns.Event("RAID_ROSTER_UPDATE", rosterChanged)
ns.Event("PARTY_MEMBERS_CHANGED", rosterChanged)
ns.Event("PLAYER_ENTERING_WORLD", rosterChanged)
ns.Event("PLAYER_ROLES_ASSIGNED", rosterChanged)
-- a name that arrives late only matters for the sorting by name; the frames repaint the name themselves
ns.Event("UNIT_NAME_UPDATE", function(_, unit)
	if not root or not unit then return end
	if not (unit == "player" or unit:find("^raid%d") or unit:find("^party%d")) then return end
	local by = Get("sortBy", "raid")
	if by == "NAME" or by == "CLASS" or Get("partySort", "party") == "NAME" then
		delayed = delayed or 0.5
	end
end)
ns.Event("PLAYER_REGEN_ENABLED", function()
	if pending then pending = false; Lo.ApplyAll(); Lo.HideBlizzard(); RefreshHeaders() end
end)
ns.Event("PLAYER_REGEN_DISABLED", function()
	if Get("mockEnabled") then
		-- test data must not hide the real (secure) frames during combat
		ns.Set("mockEnabled", false)
		DEFAULT_CHAT_FRAME:AddMessage("|cff1fb8f5Retail Raid Frames:|r " .. L["Test mode switched off because of combat"])
	end
end)

-- live simulation
local acc = 0
local sim = CreateFrame("Frame")
sim:SetScript("OnUpdate", function(_, dt)
	if not Get("mockEnabled") or not Get("mockSim") then return end
	acc = acc + dt
	if acc < 0.7 then return end
	acc = 0
	if ns.Mock.Tick() then
		for _, b in pairs(mockButtons) do
			if b.mock and b:IsShown() then ns.Frame.UpdateAll(b) end
		end
	end
end)
