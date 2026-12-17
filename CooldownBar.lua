-- HealCompass - Cooldown bar (your own heal cooldowns)
-- Copyright (c) 2026 CompassFamilyDev. All Rights Reserved.
--
-- Shows a row of icons with the cooldowns of YOUR OWN important spells.
-- No tracking of other players. Settings: HealCompass menu > Cooldowns.

local ADDON, ns = ...
local L = ns.L

------------------------------------------------------------------------
-- Settings (stored in the active profile)
------------------------------------------------------------------------
local D = ns.defaults
D.cdEnabled   = true
D.cdLocked    = true
D.cdSize      = 36
D.cdScale     = 1
D.cdSpacing   = 3
D.cdPerRow    = 8
D.cdDir       = "RIGHT"   -- RIGHT | LEFT | DOWN | UP
D.cdNumbers   = true
D.cdOnlyGroup = false
D.cdPoint     = { "CENTER", "CENTER", 0, -180 }

------------------------------------------------------------------------
-- Default spells per specialization (spec ID -> spell IDs).
-- Spells you do not know (talent not taken) are skipped automatically.
------------------------------------------------------------------------
local DEFAULT_SPELLS = {
	[105]  = { 740, 33891, 197721, 102342, 391528, 132158 },   -- Restoration Druid
	[264]  = { 98008, 108280, 114052, 16191, 198838 },         -- Restoration Shaman
	[257]  = { 64843, 200183, 47788, 64901, 265202 },          -- Holy Priest
	[256]  = { 62618, 33206, 47536, 421453, 10060 },           -- Discipline Priest
	[65]   = { 31884, 31821, 633, 6940, 375576 },              -- Holy Paladin
	[270]  = { 115310, 388615, 116849, 116680 },               -- Mistweaver Monk
	[1468] = { 363534, 359816, 370960, 357170, 370537 },       -- Preservation Evoker
}
-- shown in the preview when you know none of your spells (e.g. on a non-healer)
local SAMPLE_SPELLS = { 740, 98008, 64843, 62618, 31821, 115310 }

local GCD_LIMIT = 1.5

------------------------------------------------------------------------
-- State
------------------------------------------------------------------------
local bar
local icons = {}
local preview = false

local function Texture(id)
	return (C_Spell.GetSpellTexture(id)) -- first value only
end

local function IsKnown(id)
	if IsPlayerSpell and IsPlayerSpell(id) then return true end
	if C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(id) then return true end
	return false
end

local function GetList()
	local key = ns.GetSpecKey()
	local user = ns.cdb and ns.cdb.cd and ns.cdb.cd[key]
	return user or DEFAULT_SPELLS[key] or {}, key
end

local function EditableList()
	local list, key = GetList()
	ns.cdb.cd = ns.cdb.cd or {}
	if not ns.cdb.cd[key] then
		local copy = {}
		for i, v in ipairs(list) do copy[i] = v end
		ns.cdb.cd[key] = copy
	end
	return ns.cdb.cd[key], key
end

------------------------------------------------------------------------
-- Icons
------------------------------------------------------------------------
local function CreateIcon(i)
	local f = CreateFrame("Frame", nil, bar)
	f.tex = f:CreateTexture(nil, "ARTWORK")
	f.tex:SetAllPoints()
	f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	f.cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
	f.cd:SetAllPoints()
	f.cd:SetDrawEdge(false)

	f.count = f:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	f.count:SetPoint("BOTTOMRIGHT", -2, 2)

	f:EnableMouse(true)
	f:SetScript("OnEnter", function(self)
		if not self.spellID then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetSpellByID(self.spellID)
		GameTooltip:Show()
	end)
	f:SetScript("OnLeave", function() GameTooltip:Hide() end)
	icons[i] = f
	return f
end

-- Reads the cooldown of one spell. Normal values are drawn with SetCooldown.
-- In restricted content they may be secret: then the duration object is passed
-- straight to the cooldown frame (no comparing, no maths on secret values).
local function UpdateIcon(f)
	local id, cd = f.spellID, f.cd
	if not id or f.fake then return end

	local ch = C_Spell.GetSpellCharges and C_Spell.GetSpellCharges(id)
	if ch and not ns.IsSecret(ch.maxCharges) and ch.maxCharges and ch.maxCharges > 1
		and not ns.IsSecret(ch.currentCharges) and not ns.IsSecret(ch.cooldownStartTime) then
		f.count:SetText(ch.currentCharges)
		if ch.currentCharges < ch.maxCharges then
			cd:SetCooldown(ch.cooldownStartTime, ch.cooldownDuration, ch.chargeModRate)
		else
			cd:Clear()
		end
		f.tex:SetDesaturated(ch.currentCharges == 0)
		return
	end
	f.count:SetText("")

	local info = C_Spell.GetSpellCooldown(id)
	if not info then cd:Clear() f.tex:SetDesaturated(false) return end

	if not ns.IsSecret(info.startTime) and not ns.IsSecret(info.duration) then
		local dur = info.duration or 0
		if dur > GCD_LIMIT then
			cd:SetCooldown(info.startTime, dur, info.modRate)
			f.tex:SetDesaturated(true)
		else
			cd:Clear() -- ready, or only the global cooldown
			f.tex:SetDesaturated(false)
		end
	elseif C_Spell.GetSpellCooldownDuration and cd.SetCooldownFromDurationObject then
		local dur = C_Spell.GetSpellCooldownDuration(id)
		if dur then cd:SetCooldownFromDurationObject(dur, true) else cd:Clear() end
	end
end

local function UpdateCooldowns()
	if not bar or not bar:IsShown() then return end
	for _, f in ipairs(icons) do
		if f:IsShown() then pcall(UpdateIcon, f) end
	end
end

-- preview: sample cooldowns so size, scale and position can be judged
local function FakeCooldowns()
	local now = GetTime()
	for i, f in ipairs(icons) do
		if f:IsShown() and f.fake then
			f.cd:SetCooldown(now - i * 7, 60 + i * 15)
			f.tex:SetDesaturated(i % 2 == 0)
			f.count:SetText("")
		end
	end
end

------------------------------------------------------------------------
-- Layout
------------------------------------------------------------------------
local ANCHOR = { RIGHT = "TOPLEFT", LEFT = "TOPRIGHT", DOWN = "TOPLEFT", UP = "BOTTOMLEFT" }

local function ApplyPoint()
	local p = ns.db.cdPoint or D.cdPoint
	bar:ClearAllPoints()
	bar:SetPoint(p[1], UIParent, p[2], p[3], p[4])
end

local function Rebuild()
	if not bar or not ns.db then return end
	ApplyPoint()
	bar:SetScale(ns.db.cdScale or 1)

	local size, gap = ns.db.cdSize, ns.db.cdSpacing
	local perRow = math.max(1, ns.db.cdPerRow)
	local dir = ANCHOR[ns.db.cdDir] and ns.db.cdDir or "RIGHT"
	local corner = ANCHOR[dir]
	local step = size + gap

	-- which spells: yours that you know; in the preview samples if you know none
	local ids = {}
	for _, id in ipairs((GetList())) do
		if IsKnown(id) then ids[#ids + 1] = id end
	end
	local sample = false
	if preview and #ids == 0 then
		ids = SAMPLE_SPELLS
		sample = true
	end

	local n = 0
	for _, id in ipairs(ids) do
		n = n + 1
		local f = icons[n] or CreateIcon(n)
		f.spellID = id
		f.fake = preview
		f.tex:SetTexture(Texture(id))
		f.cd:SetHideCountdownNumbers(not ns.db.cdNumbers)
		f:SetSize(size, size)
		local p, s = (n - 1) % perRow, math.floor((n - 1) / perRow)
		local x, y
		if dir == "RIGHT" then x, y = p * step, -s * step
		elseif dir == "LEFT" then x, y = -p * step, -s * step
		elseif dir == "DOWN" then x, y = s * step, -p * step
		else x, y = s * step, p * step end
		f:ClearAllPoints()
		f:SetPoint(corner, bar, corner, x, y)
		f:Show()
		if not preview then f.tex:SetDesaturated(false) end
	end
	for i = n + 1, #icons do
		icons[i].spellID = nil
		icons[i].fake = false
		icons[i]:Hide()
	end

	local pc, sc = math.min(math.max(n, 1), perRow), math.ceil(math.max(n, 1) / perRow)
	local long, cross = pc * size + (pc - 1) * gap, sc * size + (sc - 1) * gap
	if dir == "RIGHT" or dir == "LEFT" then bar:SetSize(long, cross) else bar:SetSize(cross, long) end

	local unlocked = preview or not ns.db.cdLocked
	local show = ns.db.cdEnabled and (n > 0 or unlocked)
	if show and ns.db.cdOnlyGroup and not unlocked and not IsInGroup() then show = false end
	if preview and n > 0 then show = true end
	bar:SetShown(show)
	bar.mover:SetShown(unlocked)
	bar:EnableMouse(unlocked)

	if preview then FakeCooldowns() else UpdateCooldowns() end
end
ns.UpdateCooldownBar = Rebuild

local function CreateBar()
	bar = CreateFrame("Frame", "HealCompassCooldownBar", UIParent)
	bar:SetFrameStrata("MEDIUM")
	bar:SetClampedToScreen(true)
	bar:SetMovable(true)
	bar:RegisterForDrag("LeftButton")

	bar.mover = bar:CreateTexture(nil, "BACKGROUND")
	bar.mover:SetPoint("TOPLEFT", -3, 3)
	bar.mover:SetPoint("BOTTOMRIGHT", 3, -3)
	bar.mover:SetColorTexture(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.35)
	bar.mover:Hide()

	bar:SetScript("OnDragStart", function(self)
		if preview or not ns.db.cdLocked then self:StartMoving() end
	end)
	bar:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local p, _, rp, x, y = self:GetPoint()
		ns.db.cdPoint = { p, rp, math.floor(x + 0.5), math.floor(y + 0.5) }
		ApplyPoint()
		if ns.RefreshOptions then ns.RefreshOptions() end
	end)

	-- keep the preview cooldowns running
	local t = 0
	bar:SetScript("OnUpdate", function(_, elapsed)
		if not preview then return end
		t = t + elapsed
		if t > 20 then t = 0 FakeCooldowns() end
	end)
end

------------------------------------------------------------------------
-- Functions used by the menu
------------------------------------------------------------------------
function ns.CooldownPreview(on)
	on = on and true or false
	if preview == on then return end
	preview = on
	Rebuild()
end

-- list of { id, known } for the current specialization
function ns.CD_Entries()
	local out = {}
	for _, id in ipairs((GetList())) do out[#out + 1] = { id = id, known = IsKnown(id) } end
	return out
end

function ns.CD_SpellLabel(id)
	local name = C_Spell.GetSpellName and C_Spell.GetSpellName(id)
	return (name or "?") .. " (" .. id .. ")"
end

local function ParseSpell(arg)
	arg = strtrim(arg or "")
	local id = tonumber(arg) or tonumber(arg:match("spell:(%d+)"))
	if not id and arg ~= "" and C_Spell.GetSpellInfo then
		local info = C_Spell.GetSpellInfo(arg)
		id = info and info.spellID
	end
	return id
end

-- returns true, or false + message
function ns.CD_Add(arg)
	local id = type(arg) == "number" and arg or ParseSpell(arg)
	if not id or not (C_Spell.GetSpellName and C_Spell.GetSpellName(id)) then
		return false, L["Unknown spell."]
	end
	local list = EditableList()
	for _, v in ipairs(list) do
		if v == id then return false, L["Already in the list."] end
	end
	list[#list + 1] = id
	Rebuild()
	return true, L["Added:"] .. " " .. ns.CD_SpellLabel(id)
end

function ns.CD_Remove(arg)
	local id = type(arg) == "number" and arg or ParseSpell(arg)
	local list = EditableList()
	for i, v in ipairs(list) do
		if v == id then
			table.remove(list, i)
			Rebuild()
			return true, L["Removed:"] .. " " .. ns.CD_SpellLabel(id)
		end
	end
	return false, L["Not in the list."]
end

function ns.CD_ResetList()
	local _, key = GetList()
	if ns.cdb.cd then ns.cdb.cd[key] = nil end
	Rebuild()
end

function ns.CD_ResetPosition()
	ns.db.cdPoint = { unpack(D.cdPoint) }
	Rebuild()
end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(self, event)
	if event == "PLAYER_LOGIN" then
		CreateBar()
		-- profile switch / layout refresh also redraws the bar
		if ns.UpdateLayout then hooksecurefunc(ns, "UpdateLayout", Rebuild) end
		self:RegisterEvent("SPELL_UPDATE_COOLDOWN")
		self:RegisterEvent("SPELL_UPDATE_CHARGES")
		self:RegisterEvent("SPELLS_CHANGED")
		self:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
		self:RegisterEvent("PLAYER_ENTERING_WORLD")
		self:RegisterEvent("GROUP_ROSTER_UPDATE")
		Rebuild()
	elseif event == "SPELL_UPDATE_COOLDOWN" or event == "SPELL_UPDATE_CHARGES" then
		if not preview then UpdateCooldowns() end
	else
		Rebuild()
	end
end)

------------------------------------------------------------------------
-- Slash command  /hccd  (everything is also in the menu)
------------------------------------------------------------------------
SLASH_HEALCOMPASSCD1 = "/hccd"
SlashCmdList.HEALCOMPASSCD = function(msg)
	local cmd, arg = strmatch(strtrim(msg or ""), "^(%S*)%s*(.-)$")
	cmd = strlower(cmd)

	if cmd == "" then
		if not (HealCompassOptions and HealCompassOptions:IsShown()) then ns.ToggleOptions() end
		ns.ShowPage(ns.CD_PAGE)
	elseif cmd == "on" or cmd == "off" then
		ns.db.cdEnabled = (cmd == "on")
		Rebuild()
	elseif cmd == "unlock" or cmd == "lock" then
		ns.db.cdLocked = (cmd == "lock")
		ns.Print(ns.db.cdLocked and L["Cooldown bar locked."] or L["Cooldown bar unlocked - drag it to move."])
		Rebuild()
	elseif cmd == "add" or cmd == "remove" then
		local _, msgText = (cmd == "add" and ns.CD_Add or ns.CD_Remove)(arg)
		ns.Print(msgText)
		if ns.RefreshOptions then ns.RefreshOptions() end
	elseif cmd == "list" then
		for _, e in ipairs(ns.CD_Entries()) do
			ns.Print(ns.CD_SpellLabel(e.id) .. (e.known and "" or "  |cff888888(" .. L["not known"] .. ")|r"))
		end
	elseif cmd == "reset" then
		ns.CD_ResetList()
		ns.Print(L["Spell list reset to default for this specialization."])
		if ns.RefreshOptions then ns.RefreshOptions() end
	else
		ns.Print("/hccd  -  " .. L["open settings"])
		ns.Print("/hccd on|off  lock|unlock  add <id|name>  remove <id|name>  list  reset")
	end
end
