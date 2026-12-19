-- HealCompass - settings window
-- Copyright (c) 2026 CompassFamilyDev. All Rights Reserved.

local ADDON, ns = ...
local L = ns.L

local WHITE = "Interface\\Buttons\\WHITE8X8"
local A = ns.ACCENT
local BG = { 0.055, 0.063, 0.075 }
local PANEL = { 0.085, 0.095, 0.11 }
local LINE = { 0.16, 0.18, 0.2 }

local win
local refreshers = {}
local pages, tabs = {}, {}
local startedPreview = false

local function OnRefresh(fn) refreshers[#refreshers + 1] = fn end

function ns.RefreshOptions()
	if not win or not win:IsShown() then return end
	for _, fn in ipairs(refreshers) do fn() end
end

-- what to do after a value changed
local function Changed(kind)
	if kind == "layout" then
		ns.UpdateLayout()
		if InCombatLockdown() then ns.Print(L["Change will apply after combat."]) end
	elseif kind == "cd" then
		ns.UpdateCooldownBar()
		return
	elseif kind == "menu" then
		ns.ShowPage(ns.currentPage or 1)
		return
	elseif kind == "anchor" then
		ns.UpdateAnchorBar()
		return
	elseif kind == "minimap" then
		ns.UpdateMinimapButton()
		return
	elseif kind == "bindings" then
		ns.ApplyBindings()
	else
		ns.UpdateAll()
	end
	if ns.testMode and ns.testMode > 5 and ns.testMode ~= ns.db.raidGroups * 5 then
		ns.SetTestMode(ns.db.raidGroups * 5)
	elseif ns.testMode then
		ns.RenderTest()
	end
end

------------------------------------------------------------------------
-- Widgets
------------------------------------------------------------------------
local function Fill(frame, c, a)
	local t = frame:CreateTexture(nil, "BACKGROUND")
	t:SetAllPoints()
	t:SetColorTexture(c[1], c[2], c[3], a or 1)
	return t
end

local function Text(parent, text, size, r, g, b)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	fs:SetFont(STANDARD_TEXT_FONT, size or 12, "")
	fs:SetTextColor(r or 0.9, g or 0.9, b or 0.9)
	fs:SetText(text or "")
	fs:SetJustifyH("LEFT")
	return fs
end

local function Tooltip(frame, text)
	if not text then return end
	frame:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(text, 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

local function Button(parent, text, w, h, onClick, accent)
	local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
	b:SetSize(w, h or 24)
	b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
	local function Paint(hover)
		if accent then
			b:SetBackdropColor(A[1] * (hover and 0.55 or 0.4), A[2] * (hover and 0.55 or 0.4), A[3] * (hover and 0.55 or 0.4), 1)
			b:SetBackdropBorderColor(A[1], A[2], A[3], 1)
		else
			b:SetBackdropColor(hover and 0.15 or 0.11, hover and 0.17 or 0.125, hover and 0.19 or 0.14, 1)
			b:SetBackdropBorderColor(LINE[1] + (hover and 0.1 or 0), LINE[2] + (hover and 0.1 or 0), LINE[3] + (hover and 0.1 or 0), 1)
		end
	end
	b.Paint = Paint
	Paint(false)
	b.text = Text(b, text, 12)
	b.text:SetPoint("CENTER")
	b.text:SetJustifyH("CENTER")
	b:SetScript("OnEnter", function() Paint(true) end)
	b:SetScript("OnLeave", function() Paint(false) end)
	b:SetScript("OnClick", onClick)
	return b
end

local function Section(page, text, x, y)
	local fs = Text(page, text, 13, A[1], A[2], A[3])
	fs:SetPoint("TOPLEFT", x, y)
	local line = page:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(LINE[1], LINE[2], LINE[3], 1)
	line:SetHeight(1)
	line:SetPoint("LEFT", fs, "RIGHT", 8, 0)
	line:SetWidth(math.max(10, 260 - fs:GetStringWidth()))
	return fs
end

local function CheckBox(page, x, y, text, key, kind, tip)
	local b = CreateFrame("Button", nil, page)
	b:SetSize(260, 22)
	b:SetPoint("TOPLEFT", x, y)
	local box = CreateFrame("Frame", nil, b, "BackdropTemplate")
	box:SetSize(16, 16)
	box:SetPoint("LEFT")
	box:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
	box:SetBackdropColor(0.04, 0.045, 0.05, 1)
	box:SetBackdropBorderColor(LINE[1] + 0.1, LINE[2] + 0.1, LINE[3] + 0.1, 1)
	local mark = box:CreateTexture(nil, "OVERLAY")
	mark:SetPoint("TOPLEFT", 3, -3)
	mark:SetPoint("BOTTOMRIGHT", -3, 3)
	mark:SetColorTexture(A[1], A[2], A[3], 1)
	local label = Text(b, text, 12)
	label:SetPoint("LEFT", box, "RIGHT", 8, 0)
	b:SetScript("OnClick", function()
		ns.dbRaw[key] = not ns.dbRaw[key]
		mark:SetShown(ns.dbRaw[key])
		Changed(kind)
		ns.RefreshOptions()
	end)
	b:SetScript("OnEnter", function() box:SetBackdropBorderColor(A[1], A[2], A[3], 1) end)
	b:SetScript("OnLeave", function() box:SetBackdropBorderColor(LINE[1] + 0.1, LINE[2] + 0.1, LINE[3] + 0.1, 1) end)
	Tooltip(b, tip)
	OnRefresh(function() mark:SetShown(ns.dbRaw[key] and true or false) end)
	return b
end

local function Slider(page, x, y, text, key, minV, maxV, step, kind, fmt)
	local f = CreateFrame("Frame", nil, page)
	f:SetSize(260, 40)
	f:SetPoint("TOPLEFT", x, y)
	local label = Text(f, text, 12)
	label:SetPoint("TOPLEFT")
	local val = Text(f, "", 12, A[1], A[2], A[3])
	val:SetPoint("TOPRIGHT", -4, 0)
	val:SetJustifyH("RIGHT")

	local s = CreateFrame("Slider", nil, f)
	s:SetOrientation("HORIZONTAL")
	s:SetPoint("TOPLEFT", 0, -20)
	s:SetPoint("TOPRIGHT", -4, -20)
	s:SetHeight(14)
	s:SetMinMaxValues(minV, maxV)
	s:SetValueStep(step)
	s:SetObeyStepOnDrag(true)
	local track = s:CreateTexture(nil, "BACKGROUND")
	track:SetColorTexture(LINE[1], LINE[2], LINE[3], 1)
	track:SetPoint("LEFT")
	track:SetPoint("RIGHT")
	track:SetHeight(4)
	local thumb = s:CreateTexture(nil, "OVERLAY")
	thumb:SetColorTexture(A[1], A[2], A[3], 1)
	thumb:SetSize(10, 14)
	s:SetThumbTexture(thumb)

	local function Show(v)
		val:SetText(fmt and fmt(v) or tostring(v))
	end
	local busy = false
	s:SetScript("OnValueChanged", function(_, v, user)
		if busy then return end
		v = math.floor(v / step + 0.5) * step
		if step < 1 then v = tonumber(string.format("%.2f", v)) end
		Show(v)
		if ns.dbRaw[key] ~= v then
			ns.dbRaw[key] = v
			Changed(kind)
		end
	end)
	s:EnableMouseWheel(true)
	s:SetScript("OnMouseWheel", function(self, d)
		local v = math.min(maxV, math.max(minV, ns.dbRaw[key] + d * step))
		if step < 1 then v = tonumber(string.format("%.2f", v)) end
		ns.dbRaw[key] = v
		busy = true; self:SetValue(v); busy = false
		Show(v)
		Changed(kind)
	end)
	OnRefresh(function()
		busy = true
		s:SetValue(ns.dbRaw[key])
		busy = false
		Show(ns.dbRaw[key])
	end)
	return f
end

-- options: { { value, label }, ... }
local function Segment(page, x, y, text, key, options, kind, width)
	width = width or 260
	local f = CreateFrame("Frame", nil, page)
	f:SetSize(width, 44)
	f:SetPoint("TOPLEFT", x, y)
	local label = Text(f, text, 12)
	label:SetPoint("TOPLEFT")
	local bw = (width - 4 - (#options - 1) * 2) / #options
	local btns = {}
	for i, opt in ipairs(options) do
		local b = CreateFrame("Button", nil, f, "BackdropTemplate")
		b:SetSize(bw, 22)
		b:SetPoint("TOPLEFT", (i - 1) * (bw + 2), -18)
		b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
		b.text = Text(b, opt[2], 11)
		b.text:SetPoint("CENTER")
		b.value = opt[1]
		b:SetScript("OnClick", function()
			ns.dbRaw[key] = opt[1]
			Changed(kind)
			ns.RefreshOptions()
		end)
		if opt[3] then Tooltip(b, opt[3]) end
		btns[i] = b
	end
	OnRefresh(function()
		for _, b in ipairs(btns) do
			local on = ns.dbRaw[key] == b.value
			b:SetBackdropColor(on and A[1] * 0.35 or 0.1, on and A[2] * 0.35 or 0.11, on and A[3] * 0.35 or 0.125, 1)
			b:SetBackdropBorderColor(on and A[1] or LINE[1], on and A[2] or LINE[2], on and A[3] or LINE[3], 1)
			b.text:SetTextColor(on and 1 or 0.7, on and 1 or 0.7, on and 1 or 0.7)
		end
	end)
	return f
end

local function Note(page, x, y, text, w)
	local fs = Text(page, text, 11, 0.62, 0.65, 0.68)
	fs:SetPoint("TOPLEFT", x, y)
	fs:SetWidth(w or 540)
	fs:SetWordWrap(true)
	return fs
end

------------------------------------------------------------------------
-- Page: Click-casting
------------------------------------------------------------------------
local picker, macroBox

local function CollectSpells()
	local list, seen = {}, {}
	local function Add(id)
		if not id or seen[id] then return end
		local name = ns.GetSpellNameSafe(id)
		if not name then return end
		local helpful = true
		if C_Spell and C_Spell.IsSpellHelpful then
			local ok, h = pcall(C_Spell.IsSpellHelpful, id)
			helpful = ok and h
		elseif IsHelpfulSpell then
			helpful = IsHelpfulSpell(name)
		end
		if helpful then
			seen[id] = true
			list[#list + 1] = { id = id, name = name, icon = ns.GetSpellIconSafe(id) }
		end
	end
	if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
		local bank = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
		for i = 1, C_SpellBook.GetNumSpellBookSkillLines() do
			local info = C_SpellBook.GetSpellBookSkillLineInfo(i)
			if info and not info.shouldHide and not (info.offSpecID and info.offSpecID ~= 0) then
				for j = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
					local item = C_SpellBook.GetSpellBookItemInfo(j, bank)
					if item and not item.isPassive and not item.isOffSpec
						and (item.itemType == Enum.SpellBookItemType.Spell) then
						Add(item.spellID or item.actionID)
					end
				end
			end
		end
	end
	table.sort(list, function(a, b) return a.name < b.name end)
	return list
end

local function ShowMacroBox(mod, btn)
	if not macroBox then
		local f = CreateFrame("Frame", "HealCompassMacroBox", UIParent, "BackdropTemplate")
		f:SetSize(380, 190)
		f:SetFrameStrata("DIALOG")
		f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
		f:SetBackdropColor(BG[1], BG[2], BG[3], 0.98)
		f:SetBackdropBorderColor(A[1], A[2], A[3], 1)
		f:EnableMouse(true)
		local t = Text(f, L["Macro text"], 13, A[1], A[2], A[3])
		t:SetPoint("TOPLEFT", 12, -10)
		local hint = Text(f, L["Use [@mouseover] to target the frame you click, e.g. /cast [@mouseover] Flash Heal"], 10, 0.6, 0.62, 0.65)
		hint:SetPoint("TOPLEFT", 12, -28)
		hint:SetWidth(356)
		local bgEdit = CreateFrame("Frame", nil, f, "BackdropTemplate")
		bgEdit:SetPoint("TOPLEFT", 12, -56)
		bgEdit:SetPoint("BOTTOMRIGHT", -12, 44)
		bgEdit:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
		bgEdit:SetBackdropColor(0.03, 0.035, 0.04, 1)
		bgEdit:SetBackdropBorderColor(LINE[1], LINE[2], LINE[3], 1)
		local e = CreateFrame("EditBox", nil, bgEdit)
		e:SetMultiLine(true)
		e:SetAutoFocus(true)
		e:SetFont(STANDARD_TEXT_FONT, 12, "")
		e:SetPoint("TOPLEFT", 6, -6)
		e:SetPoint("BOTTOMRIGHT", -6, 6)
		e:SetMaxLetters(255)
		e:SetScript("OnEscapePressed", function() f:Hide() end)
		f.edit = e
		Button(f, SAVE or "Save", 110, 24, function()
			ns.SetBinding(f.mod, f.btn, { type = "macro", text = e:GetText() })
			f:Hide()
			ns.RefreshOptions()
		end, true):SetPoint("BOTTOMRIGHT", -12, 12)
		Button(f, CANCEL or "Cancel", 110, 24, function() f:Hide() end):SetPoint("RIGHT", f, "BOTTOMRIGHT", -128, 24)
		macroBox = f
	end
	local b = ns.GetBindings()[ns.BindingKey(mod, btn)]
	macroBox.mod, macroBox.btn = mod, btn
	macroBox.edit:SetText((b and b.type == "macro" and b.text) or "")
	macroBox:ClearAllPoints()
	macroBox:SetPoint("CENTER", win, "CENTER")
	macroBox:Show()
end

local ROWS = 14
local function ShowPicker(cell)
	if not picker then
		local f = CreateFrame("Frame", "HealCompassSpellPicker", UIParent, "BackdropTemplate")
		f:SetSize(240, ROWS * 22 + 12)
		f:SetFrameStrata("DIALOG")
		f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
		f:SetBackdropColor(BG[1], BG[2], BG[3], 0.98)
		f:SetBackdropBorderColor(A[1], A[2], A[3], 1)
		f:EnableMouse(true)
		f:EnableMouseWheel(true)
		f.rows, f.offset = {}, 0
		for i = 1, ROWS do
			local r = CreateFrame("Button", nil, f)
			r:SetSize(228, 22)
			r:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 22)
			r.hl = r:CreateTexture(nil, "BACKGROUND")
			r.hl:SetAllPoints()
			r.hl:SetColorTexture(A[1], A[2], A[3], 0.18)
			r.hl:Hide()
			r.icon = r:CreateTexture(nil, "ARTWORK")
			r.icon:SetSize(18, 18)
			r.icon:SetPoint("LEFT", 2, 0)
			r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			r.text = Text(r, "", 12)
			r.text:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
			r.text:SetWidth(196)
			r.text:SetWordWrap(false)
			r:SetScript("OnEnter", function(self) self.hl:Show() end)
			r:SetScript("OnLeave", function(self) self.hl:Hide() end)
			r:SetScript("OnClick", function(self)
				local e = self.entry
				local c = f.cell
				f:Hide()
				if e.kind == "macro" then ShowMacroBox(c.mod, c.btn) return end
				if e.kind == "clear" then ns.SetBinding(c.mod, c.btn, nil)
				elseif e.kind == "spell" then ns.SetBinding(c.mod, c.btn, { type = "spell", spellID = e.id })
				else ns.SetBinding(c.mod, c.btn, { type = e.kind }) end
				ns.RefreshOptions()
			end)
			f.rows[i] = r
		end
		function f:Render()
			for i, r in ipairs(self.rows) do
				local e = self.entries[i + self.offset]
				r.entry = e
				if e then
					r.icon:SetTexture(e.icon)
					r.text:SetText(e.name)
					r.text:SetTextColor(e.kind == "spell" and 0.92 or A[1], e.kind == "spell" and 0.92 or A[2], e.kind == "spell" and 0.92 or A[3])
					r:Show()
				else
					r:Hide()
				end
			end
		end
		f:SetScript("OnMouseWheel", function(self, d)
			self.offset = math.max(0, math.min(#self.entries - ROWS, self.offset - d * 3))
			self:Render()
		end)
		f:SetScript("OnHide", function(self) self.cell = nil end)
		picker = f
	end
	local entries = {
		{ kind = "target", name = L["Target"], icon = 132212 },
		{ kind = "menu", name = L["Menu"], icon = 134400 },
		{ kind = "focus", name = L["Focus"], icon = 132212 },
		{ kind = "macro", name = L["Macro..."], icon = 136377 },
		{ kind = "clear", name = L["Clear"], icon = 136813 },
	}
	for _, s in ipairs(CollectSpells()) do
		entries[#entries + 1] = { kind = "spell", id = s.id, name = s.name, icon = s.icon }
	end
	picker.entries, picker.offset, picker.cell = entries, 0, cell
	picker:ClearAllPoints()
	picker:SetPoint("TOPLEFT", cell, "BOTTOMLEFT", 0, -2)
	picker:SetHeight(math.min(ROWS, #entries) * 22 + 12)
	picker:Render()
	picker:Show()
end

local function SpellFromCursor()
	local kind, a, b, c = GetCursorInfo()
	if kind == "spell" then
		-- returns "spell", index, bookType, spellID (or spellID in newer clients)
		local id = c or (type(a) == "number" and C_SpellBook and C_SpellBook.GetSpellBookItemInfo
			and (C_SpellBook.GetSpellBookItemInfo(a, Enum.SpellBookSpellBank.Player) or {}).spellID)
		return id
	end
end

local function BuildClickCast(page)
	local spec = Text(page, "", 14, 1, 1, 1)
	spec:SetPoint("TOPLEFT", 0, 0)
	OnRefresh(function() spec:SetText(L["Click-casting for"] .. " |cff" .. ns.ACCENT_HEX .. (ns.GetSpecName() or "") .. "|r") end)
	Note(page, 0, -22, L["Click a field to pick a spell, or drag a spell from your spellbook onto it. Right-click clears a field. Bindings are saved per specialization."])

	local labelW, cellW, cellH, gap = 100, 110, 30, 4
	local top = -66
	for ci, mod in ipairs(ns.MODIFIERS) do
		local h = Text(page, ns.MOD_NAMES[mod], 12, A[1], A[2], A[3])
		h:SetPoint("TOPLEFT", labelW + (ci - 1) * (cellW + gap) + 4, top)
	end
	for ri, btnNo in ipairs(ns.MOUSEBUTTONS) do
		local y = top - 20 - (ri - 1) * (cellH + gap)
		local rl = Text(page, ns.BUTTON_NAMES[btnNo], 12)
		rl:SetPoint("TOPLEFT", 0, y - 10)
		for ci, mod in ipairs(ns.MODIFIERS) do
			local cell = CreateFrame("Button", nil, page, "BackdropTemplate")
			cell:SetSize(cellW, cellH)
			cell:SetPoint("TOPLEFT", labelW + (ci - 1) * (cellW + gap), y)
			cell:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
			cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
			cell.mod, cell.btn = mod, btnNo
			cell.icon = cell:CreateTexture(nil, "ARTWORK")
			cell.icon:SetSize(24, 24)
			cell.icon:SetPoint("LEFT", 5, 0)
			cell.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			cell.text = Text(cell, "", 11)
			cell.text:SetPoint("LEFT", cell.icon, "RIGHT", 5, 0)
			cell.text:SetWidth(cellW - 40)
			cell.text:SetWordWrap(false)
			local function Paint(hover)
				local b = ns.GetBindings()[ns.BindingKey(mod, btnNo)]
				local set = b ~= nil
				cell:SetBackdropColor(set and 0.1 or 0.07, set and 0.12 or 0.075, set and 0.13 or 0.085, 1)
				if hover then cell:SetBackdropBorderColor(A[1], A[2], A[3], 1)
				else cell:SetBackdropBorderColor(LINE[1], LINE[2], LINE[3], 1) end
			end
			local function Receive()
				local id = SpellFromCursor()
				if id then
					ClearCursor()
					ns.SetBinding(mod, btnNo, { type = "spell", spellID = id })
					ns.RefreshOptions()
					return true
				end
			end
			cell:SetScript("OnClick", function(self, mouse)
				if Receive() then return end
				if mouse == "RightButton" then
					ns.SetBinding(mod, btnNo, nil)
					ns.RefreshOptions()
				elseif picker and picker:IsShown() and picker.cell == self then
					picker:Hide()
				else
					ShowPicker(self)
				end
			end)
			cell:SetScript("OnReceiveDrag", Receive)
			cell:SetScript("OnEnter", function() Paint(true) end)
			cell:SetScript("OnLeave", function() Paint(false) end)
			OnRefresh(function()
				local name, icon = ns.DescribeBinding(ns.GetBindings()[ns.BindingKey(mod, btnNo)])
				if name then
					cell.icon:SetTexture(icon)
					cell.icon:Show()
					cell.text:SetText(name)
					cell.text:SetTextColor(0.95, 0.95, 0.95)
				else
					cell.icon:Hide()
					cell.text:SetText("|cff5a6066" .. L["empty"] .. "|r")
				end
				Paint(false)
			end)
		end
	end

	local by = top - 20 - #ns.MOUSEBUTTONS * (cellH + gap) - 12
	Button(page, L["Load defaults"], 150, 24, function()
		ns.ResetBindings()
		ns.RefreshOptions()
	end):SetPoint("TOPLEFT", 0, by)
	CheckBox(page, 170, by - 1, L["Show bindings in tooltip"], "tooltipBindings", "visual")
	if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Clique") then
		CheckBox(page, 170, by - 25, L["Let Clique handle clicks"], "clique", "bindings", L["Your HealCompass bindings are ignored while this is on."])
	end
end

------------------------------------------------------------------------
-- Party and raid pages
------------------------------------------------------------------------
local function SortOptions()
	return { { "GROUP", L["Group"] }, { "ROLE", L["Role"], L["Tanks first, then healers, then damage."] },
		{ "CUSTOM", L["My order"], L["Main tanks first, then your order: /hc order Name1 Name2"] } }
end

local function PctFmt(v) return math.floor(v * 100 + 0.5) .. "%" end

-- style settings; the raid page uses the same block with "raid_" keys.
-- Rarely changed things sit under "Fine-tuning".
local function StyleContent(page, y, pre)
	local L1, R1 = 0, 300
	Segment(page, L1, y, L["Bar colour"], pre .. "colorMode", {
		{ "CLASS", L["Class"] }, { "DARK", L["Dark"] }, { "GREEN", L["Green"] }, { "GRADIENT", L["Health"], L["Red to green by health."] },
	}, "visual")
	Segment(page, L1, y - 48, L["Name position"], pre .. "namePos", { { "AUTO", L["Auto"] }, { "TOP", L["Top"] }, { "CENTER", L["Center"] }, { "BOTTOM", L["Bottom"] }, { "LEFT", L["Left"] } }, "layout", 260)
	Slider(page, R1, y, L["Scale"], pre .. "scale", 0.5, 2, 0.05, "layout", PctFmt)
	Slider(page, R1, y - 46, L["Font size"], pre .. "fontSize", 8, 16, 1, "visual")

	Section(page, L["Fine-tuning"], L1, y - 106)
	Segment(page, L1, y - 130, L["Texture"], pre .. "texture", { { "FLAT", L["Flat"] }, { "SMOOTH", L["Smooth"] }, { "BLIZZARD", "Blizzard" } }, "visual")
	Slider(page, R1, y - 130, L["Spacing"], pre .. "spacing", 0, 12, 1, "layout")
	local bgs = Slider(page, R1, y - 176, L["Background"], pre .. "bgAlpha", 0, 1, 0.05, "visual", PctFmt)
	bgs:EnableMouse(true)
	Tooltip(bgs, L["How strongly the empty part of the bar (missing health) is shown."])
end

local function BuildParty(page)
	local L1, R1 = 0, 300
	Section(page, L["Party (up to 5 players)"], L1, 0)
	Slider(page, L1, -24, L["Width"], "width", 50, 200, 1, "layout")
	Slider(page, L1, -70, L["Height"], "height", 20, 90, 1, "layout")
	Note(page, L1, -118, L["Used for up to 5 players. The preview shows a party."], 260)
	Section(page, L["Arrangement"], R1, 0)
	Segment(page, R1, -24, L["Growth"], "growth", { { "DOWN", L["Down"] }, { "RIGHT", L["Right"] } }, "layout")
	Segment(page, R1, -74, L["Sort by"], "groupBy", SortOptions(), "layout")
	CheckBox(page, R1, -124, L["Show myself"], "showPlayer", "layout")
	CheckBox(page, R1, -148, L["Show when solo"], "showSolo", "layout")
	Section(page, L["Style"], L1, -190)
	StyleContent(page, -214, "")
end

local function BuildRaid(page)
	local L1, R1 = 0, 300
	Section(page, L["Raid (2+ groups)"], L1, 0)
	CheckBox(page, L1, -24, L["Fixed raid size"], "autoSize", "layout", L["The bars resize automatically: 2 groups fill the same width as 8. Width and height of the party page are then only used in a party."])
	Slider(page, L1, -54, L["Total width"], "raidWidth", 200, 1600, 10, "layout")
	Slider(page, L1, -100, L["Total height"], "raidHeight", 100, 800, 10, "layout")
	local rg = Slider(page, L1, -146, L["Raid groups"], "raidGroups", 1, 8, 1, "layout", function(v) return "1 - " .. v end)
	rg:EnableMouse(true)
	Tooltip(rg, L["How many raid groups are shown, e.g. 4 for 20 players."])
	Section(page, L["Arrangement"], R1, 0)
	Segment(page, R1, -24, L["Growth"], "raid_growth", { { "DOWN", L["Down"] }, { "RIGHT", L["Right"] } }, "layout")
	Segment(page, R1, -74, L["Sort by"], "raid_groupBy", SortOptions(), "layout")
	Note(page, R1, -128, L["Used from 2 groups on. The preview shows a raid."], 260)
	Section(page, L["Style"], L1, -196)
	CheckBox(page, L1, -220, L["Style like party"], "raidStyleLikeParty", "layout")
	local hint = Note(page, L1, -248, L["Raid uses the style of the Party page."])
	local own = CreateFrame("Frame", nil, page)
	own:SetAllPoints()
	StyleContent(own, -250, "raid_")
	OnRefresh(function()
		local like = ns.dbRaw.raidStyleLikeParty and true or false
		own:SetShown(not like)
		hint:SetShown(like)
	end)
end

-- icon groups: own page with a live preview
local function BuildIcons(page)
	local L1, R1 = 0, 300
	local groups = {
		{ "hot", L["HoTs and shields"], L["My HoTs and shields"], 6 },
		{ "buff", L["Own buffs"], L["Own buffs"], 6 },
		{ "debuff", L["Debuffs"], L["Debuffs"], 5 },
		{ "def", L["Defensives"], L["Defensive cooldowns"], 4 },
	}
	local opts, frames = {}, {}
	for i, g in ipairs(groups) do opts[i] = { g[1], g[2] } end
	local sel = Segment(page, L1, 0, L["Icon group"], "iconGroup", opts, "menu", 420)
	for _, g in ipairs(groups) do
		local id = g[1]
		local fr = CreateFrame("Frame", nil, page)
		fr:SetPoint("TOPLEFT", 0, -56)
		fr:SetSize(556, 300)
		frames[id] = fr
		local show, max, size = id == "hot" and "showHots" or id == "buff" and "showBuffs" or id == "def" and "showDefs" or "showDebuffs",
			id == "hot" and "maxHots" or id == "buff" and "maxBuffs" or id == "def" and "maxDefs" or "maxDebuffs",
			id == "hot" and "hotSize" or id == "buff" and "buffSize" or id == "def" and "defSize" or "debuffSize"
		CheckBox(fr, L1, 0, g[3], show, "visual")
		Slider(fr, L1, -30, L["Count"], max, 1, g[4], 1, "visual")
		Slider(fr, L1, -76, L["Icon size"], size, 8, id == "def" and 40 or 30, 1, "visual")
		if id == "debuff" then
			CheckBox(fr, L1, -126, L["Only debuffs I can dispel"], "onlyDispellable", "visual")
			CheckBox(fr, L1, -150, L["Colour frame when I can dispel"], "dispelGlow", "visual")
		elseif id == "def" then
			Note(fr, L1, -126, L["Shows big and external defensive cooldowns (e.g. Shield Wall, Pain Suppression) of every group member, e.g. the tank, with the remaining time."], 260)
		elseif id == "buff" then
			Note(fr, L1, -126, L["Includes your HoTs and raid buffs such as Power Word: Fortitude."])
		end
		Segment(fr, R1, 0, L["Vertical position"], id .. "V", { { "TOP", L["Top"] }, { "BOTTOM", L["Bottom"] } }, "visual")
		Segment(fr, R1, -50, L["Horizontal position"], id .. "H", { { "LEFT", L["Left"] }, { "RIGHT", L["Right"] } }, "visual")
		Segment(fr, R1, -100, L["Grows towards"], id .. "Dir", { { "LEFT", L["Left"] }, { "RIGHT", L["Right"] }, { "UP", L["Up"] }, { "DOWN", L["Down"] } }, "visual")
		Slider(fr, R1, -150, L["Offset X"], id .. "X", -40, 40, 1, "visual")
		Slider(fr, R1, -196, L["Offset Y"], id .. "Y", -40, 40, 1, "visual")
	end
	OnRefresh(function()
		for id, fr in pairs(frames) do fr:SetShown(ns.dbRaw.iconGroup == id) end
	end)
end


------------------------------------------------------------------------
-- Page: Indicators
------------------------------------------------------------------------
local function BuildIndicators(page)
	local L1, R1 = 0, 300
	Section(page, L["Health"], L1, 0)
	Segment(page, L1, -24, L["Health text"], "healthText", { { "NONE", L["Off"] }, { "PERCENT", L["Percent"] }, { "DEFICIT", L["Missing"] } }, "visual")
	CheckBox(page, L1, -74, L["Incoming heals"], "showIncoming", "visual")
	CheckBox(page, L1, -98, L["Shields (absorbs)"], "showAbsorb", "visual")
	CheckBox(page, L1, -122, L["Heal absorbs"], "showHealAbsorb", "visual", L["Debuffs that eat your healing, shown as a dark red bar."])
	Segment(page, L1, -150, L["Mana bar"], "powerBar", { { "NONE", L["Off"] }, { "HEALER", L["Healers"] }, { "ALL", L["All"] } }, "visual")

	Section(page, L["Buffs & debuffs"], R1, 0)
	CheckBox(page, R1, -24, L["My HoTs and shields"], "showHots", "visual")
	CheckBox(page, R1, -48, L["Debuffs"], "showDebuffs", "visual")
	CheckBox(page, R1, -72, L["Colour frame when I can dispel"], "dispelGlow", "visual")
	CheckBox(page, R1, -96, L["Boss mechanics (private auras)"], "privateAuras", "visual", L["Raid and dungeon mechanics that only Blizzard can show, in the frame centre."])

	Note(page, R1, -190, L["Position, size and count of the icons: see the Icons page."], 260)

	Section(page, L["Other"], L1, -204)
	CheckBox(page, L1, -228, L["Role icon"], "showRole", "visual")
	CheckBox(page, L1, -252, L["Highlight my target"], "targetBorder", "visual")
	CheckBox(page, L1, -276, L["Tooltip"], "tooltip", "visual")
	CheckBox(page, L1, -300, L["Tooltip in combat"], "tooltipCombat", "visual")
	Slider(page, R1, -130, L["Out of range opacity"], "rangeAlpha", 0.1, 1, 0.05, "visual", PctFmt)
end

------------------------------------------------------------------------
-- Page: Profiles
------------------------------------------------------------------------
local CD_ROWS = 9

local function BuildCooldowns(page)
	local L1, R1 = 0, 300
	Section(page, L["Cooldown bar"], L1, 0)
	CheckBox(page, L1, -24, L["Show cooldown bar"], "cdEnabled", "cd", L["Your own heal cooldowns as a row of icons."])
	CheckBox(page, L1, -48, L["Only in a group"], "cdOnlyGroup", "cd")
	CheckBox(page, L1, -72, L["Show countdown numbers"], "cdNumbers", "cd")
	Slider(page, L1, -102, L["Scale"], "cdScale", 0.5, 2, 0.05, "cd", PctFmt)
	Slider(page, L1, -148, L["Icon size"], "cdSize", 20, 70, 1, "cd")
	Slider(page, L1, -194, L["Icons per row"], "cdPerRow", 1, 12, 1, "cd")
	Slider(page, L1, -240, L["Spacing"], "cdSpacing", 0, 12, 1, "cd")
	Segment(page, L1, -286, L["Grows towards"], "cdDir", { { "RIGHT", L["Right"] }, { "LEFT", L["Left"] }, { "DOWN", L["Down"] }, { "UP", L["Up"] } }, "cd")
	local resetPos = Button(page, L["Reset position"], 160, 24, function() ns.CD_ResetPosition() end)
	resetPos:SetPoint("TOPLEFT", L1, -340)
	Note(page, L1, -372, L["The bar in the preview can be dragged with the mouse."], 260)

	Section(page, L["Spells"], R1, 0)
	local spec = Text(page, "", 12, 1, 1, 1)
	spec:SetPoint("TOPLEFT", R1, -24)
	local rows = {}
	for i = 1, CD_ROWS do
		local row = CreateFrame("Frame", nil, page)
		row:SetSize(260, 22)
		row:SetPoint("TOPLEFT", R1, -46 - (i - 1) * 24)
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(20, 20)
		row.icon:SetPoint("LEFT")
		row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		row.name = Text(row, "", 12)
		row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
		row.name:SetWidth(200)
		row.del = Button(row, "x", 20, 20, function()
			if row.id then ns.CD_Remove(row.id) end
			ns.RefreshOptions()
		end)
		row.del:SetPoint("RIGHT")
		rows[i] = row
	end
	local more = Text(page, "", 11, 0.62, 0.65, 0.68)
	more:SetPoint("TOPLEFT", R1, -46 - CD_ROWS * 24)

	local msg = Text(page, "", 11, 0.62, 0.65, 0.68)
	msg:SetPoint("TOPLEFT", R1, -300)
	msg:SetWidth(260)
	local eb = CreateFrame("EditBox", nil, page, "BackdropTemplate")
	local function DoAdd(arg)
		local ok, text = ns.CD_Add(arg)
		msg:SetText(text or "")
		if ok then msg:SetTextColor(A[1], A[2], A[3]) else msg:SetTextColor(1, 0.45, 0.4) end
		eb:SetText("")
		eb:ClearFocus()
		ns.RefreshOptions()
	end
	eb:SetSize(180, 22)
	eb:SetPoint("TOPLEFT", R1, -274)
	eb:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
	eb:SetBackdropColor(0.04, 0.045, 0.05, 1)
	eb:SetBackdropBorderColor(LINE[1] + 0.1, LINE[2] + 0.1, LINE[3] + 0.1, 1)
	eb:SetFont(STANDARD_TEXT_FONT, 12, "")
	eb:SetTextColor(0.9, 0.9, 0.9)
	eb:SetTextInsets(6, 6, 0, 0)
	eb:SetAutoFocus(false)
	eb:SetScript("OnEscapePressed", eb.ClearFocus)
	eb:SetScript("OnEnterPressed", function(self) DoAdd(self:GetText()) end)
	local function FromCursor()
		local id = SpellFromCursor()
		if id then ClearCursor() DoAdd(id) end
	end
	eb:SetScript("OnReceiveDrag", FromCursor)
	eb:SetScript("OnMouseUp", function() if GetCursorInfo() then FromCursor() end end)
	Tooltip(eb, L["Drag a spell from your spellbook onto this box, or enter an ID or name."])
	local add = Button(page, L["Add"], 70, 22, function() DoAdd(eb:GetText()) end, true)
	add:SetPoint("LEFT", eb, "RIGHT", 10, 0)

	local resetList = Button(page, L["Reset spell list"], 200, 24, function()
		ns.CD_ResetList()
		msg:SetText("")
		ns.RefreshOptions()
	end)
	resetList:SetPoint("TOPLEFT", R1, -340)

	OnRefresh(function()
		spec:SetText(L["Spells for"] .. " |cff" .. ns.ACCENT_HEX .. (ns.GetSpecName() or "") .. "|r")
		local entries = ns.CD_Entries()
		for i, row in ipairs(rows) do
			local e = entries[i]
			if e then
				row.id = e.id
				row.icon:SetTexture((C_Spell.GetSpellTexture(e.id)))
				row.icon:SetDesaturated(not e.known)
				local name = (C_Spell.GetSpellName and C_Spell.GetSpellName(e.id)) or tostring(e.id)
				row.name:SetText(e.known and name or (name .. "  |cff888888(" .. L["not known"] .. ")|r"))
				row.name:SetTextColor(e.known and 0.9 or 0.5, e.known and 0.9 or 0.5, e.known and 0.9 or 0.5)
				row:Show()
			else
				row.id = nil
				row:Hide()
			end
		end
		more:SetText(#entries > CD_ROWS and ("+ " .. (#entries - CD_ROWS)) or "")
	end)
end

local PROFILE_ROWS = 8

local function BuildProfiles(page)
	local cur = Text(page, "", 14, 1, 1, 1)
	cur:SetPoint("TOPLEFT", 0, 0)
	OnRefresh(function() cur:SetText(L["Active profile:"] .. " |cff" .. ns.ACCENT_HEX .. ns.GetProfileName() .. "|r") end)
	Note(page, 0, -22, L["Click a profile to load it. Each profile saves all settings including the frame position."])

	-- list of profiles
	Section(page, L["Profiles"], 0, -54)
	local offset = 0
	local rows = {}
	local function Render()
		local names = ns.GetProfileNames()
		offset = math.max(0, math.min(offset, #names - PROFILE_ROWS))
		for i, r in ipairs(rows) do
			local name = names[i + offset]
			r.name = name
			if name then
				local active = name == ns.GetProfileName()
				r.text:SetText(name)
				r.text:SetTextColor(active and 1 or 0.8, active and 1 or 0.8, active and 1 or 0.8)
				r.tag:SetText(active and L["active"] or "")
				r:SetBackdropColor(active and A[1] * 0.3 or 0.1, active and A[2] * 0.3 or 0.11, active and A[3] * 0.3 or 0.125, 1)
				r:SetBackdropBorderColor(active and A[1] or LINE[1], active and A[2] or LINE[2], active and A[3] or LINE[3], 1)
				r.del:SetShown(name ~= ns.DEFAULT_PROFILE)
				r:Show()
			else
				r:Hide()
			end
		end
	end
	for i = 1, PROFILE_ROWS do
		local r = CreateFrame("Button", nil, page, "BackdropTemplate")
		r:SetSize(260, 26)
		r:SetPoint("TOPLEFT", 0, -78 - (i - 1) * 28)
		r:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
		r.text = Text(r, "", 12)
		r.text:SetPoint("LEFT", 10, 0)
		r.text:SetWidth(150)
		r.text:SetWordWrap(false)
		r.tag = Text(r, "", 10, A[1], A[2], A[3])
		r.tag:SetPoint("RIGHT", -34, 0)
		r.tag:SetJustifyH("RIGHT")
		r.del = Button(r, "x", 22, 20, function()
			if r.armed then
				r.armed = false
				ns.DeleteProfile(r.name)
			else
				r.armed = true
				r.del.text:SetText("?")
				C_Timer.After(3, function() r.armed = false; r.del.text:SetText("x") end)
			end
		end)
		r.del:SetPoint("RIGHT", -3, 0)
		Tooltip(r.del, L["Delete"] .. " (" .. L["Click again to confirm"] .. ")")
		r:SetScript("OnClick", function(self) if self.name then ns.SetProfile(self.name) end end)
		r:EnableMouseWheel(true)
		r:SetScript("OnMouseWheel", function(_, d) offset = offset - d; Render() end)
		rows[i] = r
	end
	OnRefresh(Render)

	-- new profile
	local R1 = 300
	Section(page, L["New profile"], R1, -54)
	local box = CreateFrame("Frame", nil, page, "BackdropTemplate")
	box:SetSize(260, 26)
	box:SetPoint("TOPLEFT", R1, -78)
	box:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
	box:SetBackdropColor(0.03, 0.035, 0.04, 1)
	box:SetBackdropBorderColor(LINE[1] + 0.05, LINE[2] + 0.05, LINE[3] + 0.05, 1)
	local edit = CreateFrame("EditBox", nil, box)
	edit:SetPoint("TOPLEFT", 8, 0)
	edit:SetPoint("BOTTOMRIGHT", -8, 0)
	edit:SetFont(STANDARD_TEXT_FONT, 12, "")
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(32)
	local hint = Text(box, L["Profile name"], 12, 0.4, 0.42, 0.45)
	hint:SetPoint("LEFT", 8, 0)
	edit:SetScript("OnTextChanged", function(self) hint:SetShown(self:GetText() == "") end)
	edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	local function Save()
		if ns.CreateProfile(edit:GetText()) then
			edit:SetText("")
			edit:ClearFocus()
		end
	end
	edit:SetScript("OnEnterPressed", Save)
	Button(page, L["Save as new profile"], 260, 24, Save, true):SetPoint("TOPLEFT", R1, -110)

	-- automatic switching
	Section(page, L["Switch automatically"], R1, -158)
	Note(page, R1, -180, L["Load your profile automatically when you enter a dungeon, a raid or the open world."], 260)
	local labels = { DUNGEON = L["Dungeon / M+"], RAID = L["Raid"], OTHER = L["Other (world, PvP)"] }
	for i, ctx in ipairs(ns.CONTEXTS) do
		local y = -222 - (i - 1) * 30
		local lbl = Text(page, labels[ctx], 11)
		lbl:SetPoint("LEFT", page, "TOPLEFT", R1, y - 12)
		lbl:SetWidth(124)
		lbl:SetWordWrap(true)
		local b = Button(page, "", 128, 24, nil)
		b:SetPoint("TOPLEFT", R1 + 132, y)
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		b:SetScript("OnClick", function(_, mouse)
			if mouse == "RightButton" then ns.SetAutoProfile(ctx, nil) ns.RefreshOptions() return end
			local names = ns.GetProfileNames()
			local current = ns.GetAutoProfile(ctx)
			local nextName = names[1]
			for idx, n in ipairs(names) do
				if n == current then nextName = names[idx + 1] break end -- nil after the last = no switch
			end
			ns.SetAutoProfile(ctx, nextName)
			ns.RefreshOptions()
		end)
		Tooltip(b, L["Left-click: next profile, right-click: no switch."])
		OnRefresh(function()
			local p = ns.GetAutoProfile(ctx)
			if p and ns.ProfileExists(p) then
				b.text:SetText(p)
				b.text:SetTextColor(1, 1, 1)
			else
				b.text:SetText(L["no switch"])
				b.text:SetTextColor(0.5, 0.52, 0.55)
			end
		end)
	end

	Note(page, 0, -330, L["Click bindings are saved per specialization and are the same in every profile."])
end

------------------------------------------------------------------------
-- Page: General
------------------------------------------------------------------------
local function BuildGeneral(page)
	Section(page, L["General"], 0, 0)
	CheckBox(page, 0, -24, L["Hide Blizzard party and raid frames"], "hideBlizzard", "visual", L["Turning this off needs a /reload."])
	OnRefresh(function() ns.ApplyBlizzardFrames() end)
	CheckBox(page, 0, -48, L["Minimap button"], "minimapButton", "minimap")
	CheckBox(page, 0, -72, L["Show anchor with lock"], "showAnchor", "anchor", L["Small bar above the frames: click the lock to unlock, then drag the bar."])

	local resetArmed = false
	local reset
	reset = Button(page, L["Reset this profile"], 200, 24, function()
		if not resetArmed then
			resetArmed = true
			reset.text:SetText(L["Click again to confirm"])
			C_Timer.After(4, function() resetArmed = false; reset.text:SetText(L["Reset this profile"]) end)
			return
		end
		resetArmed = false
		reset.text:SetText(L["Reset this profile"])
		ns.ResetProfile()
		Changed("layout")
		ns.ApplyBindings()
		ns.RefreshOptions()
	end)
	reset:SetPoint("TOPLEFT", 0, -176)

	Section(page, L["Unit menu"], 0, -108)
	Segment(page, 0, -128, L["Right click opens the unit menu (leader, invite, ...)"], "menuKey", {
		{ "AUTO", L["Auto"], L["Right click, or Shift + right click when a spell is bound to the right click."] },
		{ "NONE", L["Right"], L["Replaces the click binding on this key."] },
		{ "SHIFT", "Shift+" .. L["Right"], L["Replaces the click binding on this key."] },
		{ "CTRL", "Ctrl+" .. L["Right"], L["Replaces the click binding on this key."] },
		{ "ALT", "Alt+" .. L["Right"], L["Replaces the click binding on this key."] },
		{ "OFF", L["Off"], L["No unit menu on the frames (use the menu binding in Click-casting)."] },
	}, "bindings", 540)

	Section(page, L["Info"], 0, -216)
	Note(page, 0, -240, ("HealCompass %s  -  %s CompassFamilyDev"):format(ns.version, L["by"]))
	Note(page, 0, -260, "/hc  -  " .. L["open settings"])
	Note(page, 0, -278, "/hc test  -  " .. L["toggle preview"])
	Note(page, 0, -296, "/hc unlock  |  /hc lock  -  " .. L["move frames"])
	Note(page, 0, -314, "/hc reset  -  " .. L["Reset this profile"] .. "   |   /hc profile <Name>  -  " .. L["Profiles"])
	Note(page, 0, -346, L["Part of the Compass family: MetaCompass, KickCompass, TankCompass, BagCompass."])
end

------------------------------------------------------------------------
-- Window
------------------------------------------------------------------------
function ns.ShowPage(i)
	ns.currentPage = i
	if ns.CooldownPreview then ns.CooldownPreview(i == ns.CD_PAGE) end
	for idx, p in ipairs(pages) do p:SetShown(idx == i) end
	for idx, t in ipairs(tabs) do t:SetActive(idx == i) end
	-- the preview follows the page: party size on most pages, raid size on the raid page
	if ns.testMode and not InCombatLockdown() then
		local want = i == ns.RAID_PAGE and ns.db.raidGroups * 5 or 5
		if ns.testMode ~= want then ns.SetTestMode(want) end
	end
	if picker then picker:Hide() end
	ns.RefreshOptions()
end

local function CreateWindow()
	win = CreateFrame("Frame", "HealCompassOptions", UIParent, "BackdropTemplate")
	win:SetSize(780, 520)
	win:SetPoint("CENTER")
	win:SetFrameStrata("HIGH")
	win:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
	win:SetBackdropColor(BG[1], BG[2], BG[3], 0.97)
	win:SetBackdropBorderColor(LINE[1], LINE[2], LINE[3], 1)
	win:EnableMouse(true)
	win:SetMovable(true)
	win:SetClampedToScreen(true)
	win:RegisterForDrag("LeftButton")
	win:SetScript("OnDragStart", win.StartMoving)
	win:SetScript("OnDragStop", win.StopMovingOrSizing)
	tinsert(UISpecialFrames, "HealCompassOptions")

	local bar = win:CreateTexture(nil, "ARTWORK")
	bar:SetColorTexture(A[1], A[2], A[3], 1)
	bar:SetPoint("TOPLEFT")
	bar:SetPoint("TOPRIGHT")
	bar:SetHeight(2)

	local side = CreateFrame("Frame", nil, win)
	side:SetPoint("TOPLEFT", 1, -2)
	side:SetPoint("BOTTOMLEFT", 1, 1)
	side:SetWidth(170)
	Fill(side, PANEL, 1)

	local logo = side:CreateTexture(nil, "ARTWORK")
	logo:SetSize(28, 28)
	logo:SetPoint("TOPLEFT", 14, -14)
	logo:SetTexture("Interface\\AddOns\\HealCompass\\Media\\Icon")
	local title = Text(side, "|cff" .. ns.ACCENT_HEX .. "Heal|rCompass", 16, 1, 1, 1)
	title:SetPoint("LEFT", logo, "RIGHT", 8, 4)
	local sub = Text(side, L["Heal frames"], 10, 0.55, 0.58, 0.6)
	sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)

	local names = { L["Click-casting"], L["Party"], L["Raid"], L["Icons"], L["Indicators"], L["Cooldowns"], L["Profiles"], L["General"] }
	local builders = {
		BuildClickCast,
		BuildParty,
		BuildRaid,
		BuildIcons,
		BuildIndicators,
		BuildCooldowns,
		BuildProfiles,
		BuildGeneral,
	}
	ns.RAID_PAGE = 3
	ns.CD_PAGE = 6
	for i, name in ipairs(names) do
		local t = CreateFrame("Button", nil, side)
		t:SetSize(170, 34)
		t:SetPoint("TOPLEFT", 0, -64 - (i - 1) * 36)
		t.bg = t:CreateTexture(nil, "BACKGROUND")
		t.bg:SetAllPoints()
		t.mark = t:CreateTexture(nil, "ARTWORK")
		t.mark:SetColorTexture(A[1], A[2], A[3], 1)
		t.mark:SetPoint("TOPLEFT")
		t.mark:SetPoint("BOTTOMLEFT")
		t.mark:SetWidth(3)
		t.text = Text(t, name, 13)
		t.text:SetPoint("LEFT", 18, 0)
		function t:SetActive(on)
			self.active = on
			self.mark:SetShown(on)
			self.bg:SetColorTexture(1, 1, 1, on and 0.06 or 0)
			self.text:SetTextColor(on and 1 or 0.7, on and 1 or 0.7, on and 1 or 0.7)
		end
		t:SetScript("OnEnter", function(self) if not self.active then self.bg:SetColorTexture(1, 1, 1, 0.03) end end)
		t:SetScript("OnLeave", function(self) if not self.active then self.bg:SetColorTexture(1, 1, 1, 0) end end)
		t:SetScript("OnClick", function() ns.ShowPage(i) end)
		tabs[i] = t

		local p = CreateFrame("Frame", nil, win)
		p:SetPoint("TOPLEFT", side, "TOPRIGHT", 28, -24)
		p:SetPoint("BOTTOMRIGHT", -24, 20)
		p:Hide()
		builders[i](p)
		pages[i] = p
	end

	local close = Button(win, "x", 24, 24, function() win:Hide() end)
	close:SetPoint("TOPRIGHT", -8, -10)

	local combat = Text(win, L["In combat: changes apply after combat."], 11, 1, 0.6, 0.3)
	combat:SetPoint("BOTTOMRIGHT", -24, 8)
	combat:SetJustifyH("RIGHT")
	win:SetScript("OnUpdate", function() combat:SetShown(InCombatLockdown()) end)

	win:SetScript("OnShow", function()
		ns.ShowPage(1)
		if not ns.testMode and not IsInGroup() and not InCombatLockdown() then
			startedPreview = true
			ns.SetTestMode(5)
		end
	end)
	win:SetScript("OnHide", function()
		if picker then picker:Hide() end
		if macroBox then macroBox:Hide() end
		-- closing the settings always ends the preview (and locks the frames,
		-- otherwise the mover would start the preview again)
		startedPreview = false
		if ns.CooldownPreview then ns.CooldownPreview(false) end
		if not ns.db.locked then ns.SetLocked(true) end
		if ns.testMode then ns.SetTestMode(nil) end
	end)
	win:Hide()
end

function ns.ToggleOptions()
	if not win then CreateWindow() end
	win:SetShown(not win:IsShown())
end

-- Entry in the Blizzard settings list (Esc > Options > AddOns)
do
	local panel = CreateFrame("Frame")
	panel:Hide()
	local t = Text(panel, "|cff" .. ns.ACCENT_HEX .. "Heal|rCompass", 20, 1, 1, 1)
	t:SetPoint("TOPLEFT", 16, -16)
	local open = Button(panel, L["Open settings"], 200, 26, function()
		if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
		if not win then CreateWindow() end
		win:Show()
	end, true)
	open:SetPoint("TOPLEFT", 16, -56)
	if Settings and Settings.RegisterCanvasLayoutCategory then
		pcall(function()
			local cat = Settings.RegisterCanvasLayoutCategory(panel, "HealCompass")
			Settings.RegisterAddOnCategory(cat)
		end)
	end
end
