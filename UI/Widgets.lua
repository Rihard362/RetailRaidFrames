-- Retail Raid Frames: flat, modern settings widgets (same palette as the Wotlk Messenger "modern" theme)
local ADDON, ns = ...
local W = {}
ns.Widgets = W
local Get, Set, L = ns.Get, ns.Set, ns.L

local WHITE = "Interface\\Buttons\\WHITE8X8"
local MEDIA = "Interface\\AddOns\\RetailRaidFrames\\Media\\"
W.MEDIA = MEDIA
local C = {
	window = { 0.07, 0.07, 0.10, 0.98 },
	panel = { 0.11, 0.12, 0.16, 1 },
	control = { 0.15, 0.17, 0.23, 1 },
	border = { 0.20, 0.23, 0.31, 1 },
	accent = { 0.12, 0.72, 0.96 },
	text = { 0.95, 0.96, 0.99 },
	dim = { 0.60, 0.65, 0.76 },
}
W.C = C
W.ACCENT = C.accent

-- string.upper does not know Cyrillic (UTF-8): leave such texts alone
function W.Upper(s)
	if s:find("[\128-\255]") then return s end
	return s:upper()
end

local function color(tex, c, a) tex:SetVertexColor(c[1], c[2], c[3], a or c[4] or 1) end

local function Text(parent, size, c, layer)
	local fs = parent:CreateFontString(nil, layer or "OVERLAY", "GameFontHighlight")
	local font, _, flags = fs:GetFont()
	fs:SetFont(font or STANDARD_TEXT_FONT, size or 12, flags)
	fs:SetTextColor((c or C.text)[1], (c or C.text)[2], (c or C.text)[3])
	fs:SetJustifyH("LEFT")
	return fs
end
W.Text = Text

local function Box(f, bg, border)
	f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
	f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
	f:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
end
W.Box = Box

local function Tip(frame, title, text)
	if not text then return end
	frame:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(title, 1, 1, 1)
		GameTooltip:AddLine(text, 0.75, 0.8, 0.9, 1)
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- flat button used everywhere (chips, prev/next, actions)
function W.FlatButton(parent, label, width, height)
	local b = CreateFrame("Button", nil, parent)
	b:SetWidth(width); b:SetHeight(height or 24)
	Box(b, C.control, C.border)
	b.label = Text(b, 12)
	b.label:SetPoint("CENTER", 0, 0)
	b.label:SetText(label or "")
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1)
	hl:SetTexture(WHITE)
	hl:SetVertexColor(1, 1, 1, 0.07)
	b.SetSelected = function(self, on)
		if on then
			self:SetBackdropColor(C.accent[1], C.accent[2], C.accent[3], 0.22)
			self:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1)
			self.label:SetTextColor(1, 1, 1)
		else
			self:SetBackdropColor(C.control[1], C.control[2], C.control[3], 1)
			self:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], 1)
			self.label:SetTextColor(C.text[1], C.text[2], C.text[3])
		end
	end
	return b
end

---------------------------------------------------------------- static rows
function W.Header(parent, text)
	local f = CreateFrame("Frame", nil, parent)
	f:SetHeight(22)
	f.text = Text(f, 11, C.accent)
	f.text:SetPoint("BOTTOMLEFT", 0, 5)
	f.text:SetText(W.Upper(text or ""))
	f.line = f:CreateTexture(nil, "ARTWORK")
	f.line:SetTexture(WHITE)
	f.line:SetHeight(1)
	f.line:SetPoint("BOTTOMLEFT", 0, 0)
	f.line:SetPoint("BOTTOMRIGHT", 0, 0)
	color(f.line, C.border)
	f.Sync = function() end
	return f, 30
end

function W.Note(parent, text, width)
	local f = CreateFrame("Frame", nil, parent)
	f.text = Text(f, 11, C.dim)
	f.text:SetPoint("TOPLEFT", 0, 0)
	f.text:SetWidth(width)
	f.text:SetText(text)
	local h = math.max(14, f.text:GetHeight() or 14)
	f:SetHeight(h)
	f.Sync = function() end
	return f, h + 8
end

---------------------------------------------------------------- controls
-- switch
function W.Toggle(parent, o)
	local f = CreateFrame("Button", nil, parent)
	f:SetHeight(24)
	f.track = CreateFrame("Frame", nil, f)
	f.track:SetWidth(32); f.track:SetHeight(16)
	f.track:SetPoint("LEFT", 0, 0)
	f.knob = f.track:CreateTexture(nil, "OVERLAY")
	f.knob:SetTexture(WHITE)
	f.knob:SetWidth(12); f.knob:SetHeight(12)
	f.label = Text(f, 12)
	f.label:SetPoint("LEFT", f.track, "RIGHT", 8, 0)
	f.label:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	f.label:SetText(o.label)
	Tip(f, o.label, o.tip)
	f.Sync = function(self)
		local on = Get(o.key, o.ctx) and true or false
		self.on = on
		self.knob:ClearAllPoints()
		if on then
			Box(self.track, { C.accent[1], C.accent[2], C.accent[3], 0.35 }, C.accent)
			self.knob:SetPoint("RIGHT", self.track, "RIGHT", -2, 0)
			self.knob:SetVertexColor(1, 1, 1, 1)
		else
			Box(self.track, C.control, C.border)
			self.knob:SetPoint("LEFT", self.track, "LEFT", 2, 0)
			self.knob:SetVertexColor(0.6, 0.65, 0.76, 1)
		end
	end
	f:SetScript("OnClick", function(self)
		Set(o.key, not self.on, o.ctx)
		self:Sync()
	end)
	return f, 28
end

function W.Slider(parent, o)
	local f = CreateFrame("Frame", nil, parent)
	f:SetHeight(38)
	f.label = Text(f, 12)
	f.label:SetPoint("TOPLEFT", 0, 0)
	f.label:SetText(o.label)
	f.value = Text(f, 12, C.accent)
	f.value:SetPoint("TOPRIGHT", 0, 0)
	f.value:SetJustifyH("RIGHT")
	local fmt = o.fmt or function(v) return tostring(v) end
	local s = CreateFrame("Slider", nil, f)
	s:SetOrientation("HORIZONTAL")
	s:SetPoint("BOTTOMLEFT", 0, 4); s:SetPoint("BOTTOMRIGHT", 0, 4)
	s:SetHeight(14)
	s:SetMinMaxValues(o.min, o.max)
	s:SetValueStep(o.step or 1)
	local track = s:CreateTexture(nil, "BACKGROUND")
	track:SetTexture(WHITE)
	track:SetHeight(4)
	track:SetPoint("LEFT", 0, 0); track:SetPoint("RIGHT", 0, 0)
	color(track, C.control)
	local fill = s:CreateTexture(nil, "ARTWORK")
	fill:SetTexture(WHITE)
	fill:SetHeight(4)
	fill:SetPoint("LEFT", 0, 0)
	color(fill, C.accent)
	s:SetThumbTexture(WHITE)
	local thumb = s:GetThumbTexture()
	thumb:SetWidth(8); thumb:SetHeight(14)
	thumb:SetVertexColor(1, 1, 1, 1)
	f.slider = s
	local function show(v)
		f.value:SetText(fmt(v))
		local width = s:GetWidth()
		if not width or width <= 0 then width = 200 end
		local frac = (v - o.min) / math.max(o.max - o.min, 0.0001)
		fill:SetWidth(math.max(1, width * frac))
	end
	s:SetScript("OnValueChanged", function(self, v)
		if self.syncing then return end
		local step = o.step or 1
		v = math.floor(v / step + 0.5) * step
		show(v)
		if v ~= Get(o.key, o.ctx) then Set(o.key, v, o.ctx) end
	end)
	f:EnableMouseWheel(true)
	f:SetScript("OnMouseWheel", function(_, delta)
		local v = math.max(o.min, math.min(o.max, Get(o.key, o.ctx) + delta * (o.step or 1)))
		Set(o.key, v, o.ctx)
		f:Sync()
	end)
	Tip(f, o.label, o.tip)
	s:SetScript("OnSizeChanged", function() if f.Sync then f:Sync() end end)
	f.Sync = function(self)
		s.syncing = true
		local v = Get(o.key, o.ctx)
		s:SetValue(v)
		show(v)
		s.syncing = false
	end
	return f, 44
end

-- chips: o.options = { {value, label}, ... }
function W.Choice(parent, o, width)
	local f = CreateFrame("Frame", nil, parent)
	f.title = Text(f, 11, C.dim)
	f.title:SetPoint("TOPLEFT", 0, 0)
	f.title:SetText(o.label)
	f.chips = {}
	local x, y = 0, -16
	for i, opt in ipairs(o.options) do
		local chars = 0
		for _ in opt[2]:gmatch("[%z\1-\127\194-\244]") do chars = chars + 1 end
		local w = math.max(58, 20 + chars * 7)
		if x + w > width and x > 0 then x = 0; y = y - 26 end
		local b = W.FlatButton(f, opt[2], w, 22)
		b:SetPoint("TOPLEFT", x, y)
		b:SetScript("OnClick", function() Set(o.key, opt[1], o.ctx); f:Sync() end)
		b.value = opt[1]
		f.chips[i] = b
		x = x + w + 4
	end
	f:SetHeight(-y + 24)
	f.Sync = function(self)
		local cur = Get(o.key, o.ctx)
		for _, b in ipairs(self.chips) do b:SetSelected(b.value == cur) end
	end
	return f, -y + 30
end

-- "‹ value ›" selector for long lists (fonts, textures, anchors)
function W.Cycle(parent, o)
	local f = CreateFrame("Frame", nil, parent)
	f:SetHeight(44)
	f.title = Text(f, 11, C.dim)
	f.title:SetPoint("TOPLEFT", 0, 0)
	f.title:SetText(o.label)
	local function step(dir)
		local keys = o.list()
		local cur, idx = Get(o.key, o.ctx), 1
		for i, k in ipairs(keys) do if k == cur then idx = i end end
		idx = idx + dir
		if idx < 1 then idx = #keys elseif idx > #keys then idx = 1 end
		Set(o.key, keys[idx], o.ctx)
		f:Sync()
	end
	f.prev = W.FlatButton(f, "<", 24, 22)
	f.prev:SetPoint("TOPLEFT", 0, -16)
	f.prev:SetScript("OnClick", function() step(-1) end)
	f.next = W.FlatButton(f, ">", 24, 22)
	f.next:SetPoint("TOPRIGHT", 0, -16)
	f.next:SetScript("OnClick", function() step(1) end)
	f.box = CreateFrame("Frame", nil, f)
	f.box:SetPoint("TOPLEFT", f.prev, "TOPRIGHT", 3, 0)
	f.box:SetPoint("BOTTOMRIGHT", f.next, "BOTTOMLEFT", -3, 0)
	Box(f.box, C.panel, C.border)
	f.value = Text(f.box, 12)
	f.value:SetPoint("CENTER", 0, 0)
	f.Sync = function(self) self.value:SetText(o.labelOf(Get(o.key, o.ctx))) end
	f:EnableMouseWheel(true)
	f:SetScript("OnMouseWheel", function(_, delta) step(-delta) end)
	return f, 50
end

function W.Button(parent, o)
	local b = W.FlatButton(parent, o.label, o.width or 200, 26)
	b:SetSelected(false)
	b.label:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
	b:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 0.7)
	b:SetScript("OnClick", function() o.onClick(b); local p = b:GetParent(); if p and p.SyncAll then p.SyncAll() end end)
	b.Sync = function(self) if o.dynamic then self.label:SetText(o.dynamic()) end end
	return b, 34
end

function W.ButtonRow(parent, o)
	local f = CreateFrame("Frame", nil, parent)
	f:SetHeight(26)
	local x = 0
	for _, def in ipairs(o.buttons) do
		local b = W.FlatButton(f, def.label, def.width or 54, 24)
		b:SetPoint("TOPLEFT", x, 0)
		b:SetScript("OnClick", function()
			def.onClick()
			local p = f:GetParent()
			if p and p.SyncAll then p.SyncAll() end
		end)
		x = x + (def.width or 54) + 6
	end
	f.Sync = function() end
	return f, 34
end

-- colour swatch (opens the stock colour picker); the value is stored as { r, g, b }
function W.Color(parent, o)
	local f = CreateFrame("Frame", nil, parent)
	f:SetHeight(26)
	f.label = Text(f, 12)
	f.label:SetPoint("LEFT", 0, 0)
	f.label:SetText(o.label)
	local sw = CreateFrame("Button", nil, f)
	sw:SetWidth(34); sw:SetHeight(18)
	sw:SetPoint("RIGHT", 0, 0)
	Box(sw, { 1, 1, 1, 1 }, C.border)
	f.swatch = sw
	local function apply(r, g, b)
		Set(o.key, { r, g, b }, o.ctx)
		f:Sync()
	end
	sw:SetScript("OnClick", function()
		local cur = Get(o.key, o.ctx)
		local r, g, b = cur[1], cur[2], cur[3]
		ColorPickerFrame:Hide()
		ColorPickerFrame.hasOpacity = false
		ColorPickerFrame.opacityFunc = nil
		ColorPickerFrame.previousValues = { r = r, g = g, b = b }
		ColorPickerFrame.func = function() apply(ColorPickerFrame:GetColorRGB()) end
		ColorPickerFrame.cancelFunc = function(prev) apply(prev.r, prev.g, prev.b) end
		ColorPickerFrame:SetColorRGB(r, g, b)
		ColorPickerFrame:Show()
	end)
	f.Sync = function(self)
		local c = Get(o.key, o.ctx)
		self.swatch:SetBackdropColor(c[1], c[2], c[3], 1)
	end
	return f, 30
end

---------------------------------------------------------------- scrolling page with a thin scrollbar
function W.Scroll(parent, name, contentWidth)
	local sf = CreateFrame("ScrollFrame", name, parent)
	local content = CreateFrame("Frame", nil, sf)
	content:SetWidth(contentWidth)
	content:SetHeight(10)
	sf:SetScrollChild(content)
	sf.content = content

	local bar = CreateFrame("Slider", nil, sf)
	bar:SetOrientation("VERTICAL")
	bar:SetWidth(6)
	bar:SetPoint("TOPRIGHT", sf, "TOPRIGHT", 0, 0)
	bar:SetPoint("BOTTOMRIGHT", sf, "BOTTOMRIGHT", 0, 0)
	local track = bar:CreateTexture(nil, "BACKGROUND")
	track:SetAllPoints()
	track:SetTexture(WHITE)
	color(track, C.panel)
	bar:SetThumbTexture(WHITE)
	local thumb = bar:GetThumbTexture()
	thumb:SetWidth(6); thumb:SetHeight(48)
	thumb:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.6)
	bar:SetMinMaxValues(0, 0)
	bar:SetValue(0)
	bar:SetScript("OnValueChanged", function(self, v) sf:SetVerticalScroll(v) end)
	sf.bar = bar

	function sf.UpdateRange()
		local range = math.max(0, (content:GetHeight() or 0) - (sf:GetHeight() or 0))
		bar:SetMinMaxValues(0, range)
		if range <= 0 then bar:Hide(); bar:SetValue(0) else bar:Show() end
	end
	sf:EnableMouseWheel(true)
	sf:SetScript("OnMouseWheel", function(_, delta)
		local _, max = bar:GetMinMaxValues()
		bar:SetValue(math.max(0, math.min(max, bar:GetValue() - delta * 48)))
	end)
	sf:SetScript("OnSizeChanged", function() sf.UpdateRange() end)
	return sf
end
