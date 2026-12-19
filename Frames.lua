-- HealCompass - group frames
-- Copyright (c) 2026 CompassFamilyDev. All Rights Reserved.

local ADDON, ns = ...
local L = ns.L
local IsSecret, SetShownSafe = ns.IsSecret, ns.SetShownSafe

local FONT = STANDARD_TEXT_FONT
local WHITE = "Interface\\Buttons\\WHITE8X8"

ns.TEXTURES = {
	FLAT     = WHITE,
	SMOOTH   = "Interface\\TargetingFrame\\UI-StatusBar",
	BLIZZARD = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill",
}

local DISPEL_COLORS = {
	Magic   = { 0.20, 0.60, 1.00 },
	Curse   = { 0.64, 0.19, 0.79 },
	Disease = { 0.60, 0.40, 0.00 },
	Poison  = { 0.00, 0.60, 0.00 },
	Bleed   = { 0.80, 0.00, 0.00 },
	Enrage  = { 1.00, 0.45, 0.00 },
}
local DISPEL_DEFAULT = { 0.85, 0.25, 0.85 }

local ROLE_ATLAS = {
	TANK    = "roleicon-tiny-tank",
	HEALER  = "roleicon-tiny-healer",
	DAMAGER = "roleicon-tiny-dps",
}

-- Debuffs the player can remove ("RAID" = dispellable by me)
local DISPEL_FILTER = "HARMFUL|RAID"
if AuraUtil and AuraUtil.AuraFilters and AuraUtil.AuraFilters.RaidPlayerDispellable then
	DISPEL_FILTER = "HARMFUL|" .. AuraUtil.AuraFilters.RaidPlayerDispellable
end

-- Own HoTs and shields only: RAID_IN_COMBAT = auras Blizzard flags for raid
-- frames in combat, which leaves out long buffs such as raid buffs.
local HOT_FILTER = "HELPFUL|PLAYER"
if AuraUtil and AuraUtil.AuraFilters and AuraUtil.AuraFilters.RaidInCombat then
	HOT_FILTER = HOT_FILTER .. "|" .. AuraUtil.AuraFilters.RaidInCombat
end

-- Defensive cooldowns: Blizzard flags big defensives (Shield Wall ...) and external
-- ones (Pain Suppression ...). Shown with their remaining time.
local AF = (AuraUtil and AuraUtil.AuraFilters) or {}
local DEF_FILTERS = {
	"HELPFUL|" .. (AF.BigDefensive or "BIG_DEFENSIVE"),
	"HELPFUL|" .. (AF.ExternalDefensive or "EXTERNAL_DEFENSIVE"),
}

local buttons, unitMap = {}, {}
local anchor
local auraDirty = {}

function ns.ForEachUnitButton(fn)
	for _, b in ipairs(buttons) do fn(b) end
end

-- Returns 0 for nil without ever boolean-testing a (possibly secret) number
local function Num(v)
	if type(v) == "nil" then return 0 end
	return v
end

------------------------------------------------------------------------
-- Curves (secret-safe colour lookups evaluated by the game client)
------------------------------------------------------------------------
local curves = {}

local function MakeColorCurve(points)
	if not (C_CurveUtil and C_CurveUtil.CreateColorCurve) then return nil end
	local ok, curve = pcall(function()
		local c = C_CurveUtil.CreateColorCurve()
		if Enum.LuaCurveType and c.SetType then c:SetType(Enum.LuaCurveType.Linear) end
		for _, p in ipairs(points) do
			c:AddPoint(p[1], CreateColor(p[2], p[3], p[4], p[5] or 1))
		end
		return c
	end)
	return ok and curve or nil
end

local function GetCurve(name)
	if curves[name] == nil then
		local c
		if name == "gradient" then
			c = MakeColorCurve({ { 0, 0.85, 0.15, 0.15 }, { 0.5, 0.95, 0.80, 0.20 }, { 1, 0.24, 0.86, 0.59 } })
		elseif name == "hideFull" then
			-- text visible below 99.5 % health, invisible at full health
			c = MakeColorCurve({ { 0, 1, 1, 1, 1 }, { 0.995, 1, 1, 1, 1 }, { 1, 1, 1, 1, 0 } })
		elseif name == "dispel" and C_UnitAuras and C_UnitAuras.GetAuraDispelTypeColor then
			local ok, c2 = pcall(function()
				local cc = C_CurveUtil.CreateColorCurve()
				if Enum.LuaCurveType and cc.SetType then cc:SetType(Enum.LuaCurveType.Step) end
				cc:AddPoint(0, CreateColor(unpack(DISPEL_DEFAULT)))
				cc:AddPoint(1, CreateColor(unpack(DISPEL_COLORS.Magic)))
				cc:AddPoint(2, CreateColor(unpack(DISPEL_COLORS.Curse)))
				cc:AddPoint(3, CreateColor(unpack(DISPEL_COLORS.Disease)))
				cc:AddPoint(4, CreateColor(unpack(DISPEL_COLORS.Poison)))
				cc:AddPoint(9, CreateColor(unpack(DISPEL_COLORS.Enrage)))
				cc:AddPoint(11, CreateColor(unpack(DISPEL_COLORS.Bleed)))
				return cc
			end)
			c = ok and c2 or nil
		end
		curves[name] = c or false
	end
	return curves[name] or nil
end

------------------------------------------------------------------------
-- Building blocks
------------------------------------------------------------------------
local function MakeBorder(parent, size, layer)
	local b = {}
	for i = 1, 4 do
		local t = parent:CreateTexture(nil, layer or "OVERLAY")
		t:SetTexture(WHITE)
		b[i] = t
	end
	b[1]:SetPoint("TOPLEFT"); b[1]:SetPoint("TOPRIGHT"); b[1]:SetHeight(size)
	b[2]:SetPoint("BOTTOMLEFT"); b[2]:SetPoint("BOTTOMRIGHT"); b[2]:SetHeight(size)
	b[3]:SetPoint("TOPLEFT"); b[3]:SetPoint("BOTTOMLEFT"); b[3]:SetWidth(size)
	b[4]:SetPoint("TOPRIGHT"); b[4]:SetPoint("BOTTOMRIGHT"); b[4]:SetWidth(size)
	function b:SetColor(r, g, bl, a) for i = 1, 4 do self[i]:SetVertexColor(r, g, bl, a or 1) end end
	function b:SetShown(v) for i = 1, 4 do self[i]:SetShown(v); self[i]:SetAlpha(1) end end
	function b:SetSize(s)
		self[1]:SetHeight(s); self[2]:SetHeight(s); self[3]:SetWidth(s); self[4]:SetWidth(s)
	end
	return b
end

-- icon groups: settings keys per group
local GROUP = {
	hot    = { show = "showHots",    max = "maxHots",    size = "hotSize",    v = "hotV",    h = "hotH",    dir = "hotDir",    x = "hotX",    y = "hotY" },
	buff   = { show = "showBuffs",   max = "maxBuffs",   size = "buffSize",   v = "buffV",   h = "buffH",   dir = "buffDir",   x = "buffX",   y = "buffY" },
	debuff = { show = "showDebuffs", max = "maxDebuffs", size = "debuffSize", v = "debuffV", h = "debuffH", dir = "debuffDir", x = "debuffX", y = "debuffY" },
	def    = { show = "showDefs",    max = "maxDefs",    size = "defSize",    v = "defV",    h = "defH",    dir = "defDir",    x = "defX",    y = "defY" },
}

local function GroupCfg(g, powerH)
	local k, db = GROUP[g], ns.db
	local v, h = db[k.v] or "BOTTOM", db[k.h] or "RIGHT"
	local y = (db[k.y] or 0) + (v == "BOTTOM" and powerH or 0)
	return v .. h, db[k.dir] or "LEFT", db[k.x] or 0, y, db[k.size], db[k.max], db[k.show], v, h
end

local function CreateIcon(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:EnableMouse(false)
	f.border = f:CreateTexture(nil, "BACKGROUND")
	f.border:SetPoint("TOPLEFT", -1, 1)
	f.border:SetPoint("BOTTOMRIGHT", 1, -1)
	f.border:SetColorTexture(0, 0, 0, 1)
	f.tex = f:CreateTexture(nil, "ARTWORK")
	f.tex:SetAllPoints()
	f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	f.cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
	f.cd:SetAllPoints()
	f.cd:SetDrawEdge(false)
	f.cd:SetReverse(true)
	f.cd:SetHideCountdownNumbers(true)
	f.cd:EnableMouse(false)
	f.count = f:CreateFontString(nil, "OVERLAY")
	f.count:SetFont(FONT, 9, "OUTLINE")
	f.count:SetPoint("BOTTOMRIGHT", 2, -1)
	f:Hide()
	return f
end

-- Builds all visuals on a frame (secure unit button or test frame)
function ns.BuildVisuals(btn)
	local c = CreateFrame("Frame", nil, btn)
	c:SetAllPoints()
	c:EnableMouse(false)
	btn.content = c

	c.bg = c:CreateTexture(nil, "BACKGROUND")
	c.bg:SetAllPoints()

	local hp = CreateFrame("StatusBar", nil, c)
	hp:SetClipsChildren(true)
	hp:SetStatusBarTexture(WHITE)
	hp:SetMinMaxValues(0, 1)
	hp:SetValue(1)
	c.hp = hp

	c.missing = hp:CreateTexture(nil, "BACKGROUND")
	c.missing:SetAllPoints()

	local inc = CreateFrame("StatusBar", nil, hp)
	inc:SetStatusBarTexture(WHITE)
	inc:SetPoint("TOPLEFT", hp:GetStatusBarTexture(), "TOPRIGHT")
	inc:SetPoint("BOTTOMLEFT", hp:GetStatusBarTexture(), "BOTTOMRIGHT")
	inc:SetStatusBarColor(0.35, 0.95, 0.55, 0.45)
	c.inc = inc

	local abs = CreateFrame("StatusBar", nil, hp)
	abs:SetStatusBarTexture(WHITE)
	abs:SetPoint("TOPLEFT", inc:GetStatusBarTexture(), "TOPRIGHT")
	abs:SetPoint("BOTTOMLEFT", inc:GetStatusBarTexture(), "BOTTOMRIGHT")
	abs:SetStatusBarColor(0.85, 0.95, 1, 0.45)
	c.abs = abs

	local habs = CreateFrame("StatusBar", nil, hp)
	habs:SetStatusBarTexture(WHITE)
	habs:SetReverseFill(true)
	habs:SetPoint("TOPRIGHT", hp:GetStatusBarTexture(), "TOPRIGHT")
	habs:SetPoint("BOTTOMRIGHT", hp:GetStatusBarTexture(), "BOTTOMRIGHT")
	habs:SetStatusBarColor(0.55, 0.05, 0.25, 0.65)
	c.habs = habs

	hp:SetScript("OnSizeChanged", function(self, w)
		c.inc:SetWidth(w); c.abs:SetWidth(w); c.habs:SetWidth(w)
	end)

	local pw = CreateFrame("StatusBar", nil, c)
	pw:SetStatusBarTexture(WHITE)
	pw:SetPoint("BOTTOMLEFT", 1, 1)
	pw:SetPoint("BOTTOMRIGHT", -1, 1)
	c.power = pw

	-- overlay layer for text and icons
	local o = CreateFrame("Frame", nil, c)
	o:SetAllPoints()
	o:SetFrameLevel(hp:GetFrameLevel() + 5)
	o:EnableMouse(false)
	c.overlay = o

	c.name = o:CreateFontString(nil, "OVERLAY")
	c.name:SetWordWrap(false)
	c.name:SetJustifyH("CENTER")
	c.hpText = o:CreateFontString(nil, "OVERLAY")
	c.hpText:SetJustifyH("CENTER")

	c.role = o:CreateTexture(nil, "OVERLAY")
	c.role:SetPoint("TOPLEFT", 2, -2)
	c.role:SetSize(11, 11)

	c.raidIcon = o:CreateTexture(nil, "OVERLAY")
	c.raidIcon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
	c.raidIcon:SetPoint("TOP", 0, 6)
	c.raidIcon:SetSize(12, 12)
	c.raidIcon:Hide()

	c.ready = o:CreateTexture(nil, "OVERLAY")
	c.ready:SetPoint("CENTER")
	c.ready:SetSize(18, 18)
	c.ready:Hide()

	c.rez = o:CreateTexture(nil, "OVERLAY")
	c.rez:SetPoint("CENTER")
	c.rez:SetSize(20, 20)
	pcall(c.rez.SetAtlas, c.rez, "RaidFrame-Icon-Rez")
	c.rez:Hide()

	c.aggro = o:CreateTexture(nil, "OVERLAY")
	c.aggro:SetTexture(WHITE)
	c.aggro:SetPoint("TOPLEFT", 1, -1)
	c.aggro:SetPoint("TOPRIGHT", -1, -1)
	c.aggro:SetHeight(2)
	c.aggro:SetVertexColor(1, 0.15, 0.1, 1)
	c.aggro:Hide()

	c.edge = MakeBorder(c, 1, "BORDER")
	c.edge:SetColor(0, 0, 0, 1)

	c.target = MakeBorder(o, 2, "OVERLAY")
	c.target:SetColor(1, 1, 1, 0.95)
	c.target:SetShown(false)

	c.dispel = MakeBorder(o, 2, "OVERLAY")
	c.dispel:SetShown(false)
	c.dispelTint = hp:CreateTexture(nil, "OVERLAY")
	c.dispelTint:SetAllPoints()
	c.dispelTint:SetTexture(WHITE)
	c.dispelTint:SetAlpha(0.22)
	c.dispelTint:Hide()

	c.hots, c.buffs, c.debuffs, c.defs = {}, {}, {}, {}
	for i = 1, 6 do c.hots[i] = CreateIcon(o) end
	for i = 1, 6 do c.buffs[i] = CreateIcon(o) end
	for i = 1, 5 do c.debuffs[i] = CreateIcon(o) end
	for i = 1, 4 do c.defs[i] = CreateIcon(o) end

	c.paHolder = CreateFrame("Frame", nil, o)
	c.paHolder:SetPoint("CENTER", 0, 0)
	c.paHolder:SetSize(1, 1)

	ns.ApplyVisualLayout(btn)
end

-- Applies size-independent look (safe in combat; no protected calls)
-- preview icons: same corner, direction and offset as the real aura containers
local ICONS = { hot = "hots", buff = "buffs", debuff = "debuffs", def = "defs" }
function ns.PlaceIcons(c)
	local overlay = c.hots[1]:GetParent()
	local powerH = c.power:IsShown() and (c.power:GetHeight() + 1) or 0
	for g, key in pairs(ICONS) do
		local point, dir, x, y, size, _, _, v, h = GroupCfg(g, powerH)
		local icons = c[key]
		for i, icon in ipairs(icons) do
			icon:SetSize(size, size)
			icon:ClearAllPoints()
			if i == 1 then icon:SetPoint(point, overlay, point, x, y)
			elseif dir == "LEFT" then icon:SetPoint(v .. "RIGHT", icons[i - 1], v .. "LEFT", -1, 0)
			elseif dir == "RIGHT" then icon:SetPoint(v .. "LEFT", icons[i - 1], v .. "RIGHT", 1, 0)
			elseif dir == "UP" then icon:SetPoint("BOTTOM" .. h, icons[i - 1], "TOP" .. h, 0, 1)
			else icon:SetPoint("TOP" .. h, icons[i - 1], "BOTTOM" .. h, 0, -1) end
		end
	end
end

function ns.ApplyVisualLayout(btn)
	local db, c = ns.db, btn.content
	if not c then return end
	local tex = ns.TEXTURES[db.texture] or ns.TEXTURES.SMOOTH
	c.hp:SetStatusBarTexture(tex)
	c.hp:GetStatusBarTexture():SetDrawLayer("ARTWORK", 0)
	c.inc:SetStatusBarTexture(tex)
	c.abs:SetStatusBarTexture(tex)
	c.habs:SetStatusBarTexture(tex)
	c.power:SetStatusBarTexture(tex)
	c.bg:SetColorTexture(0.05, 0.06, 0.07, db.bgAlpha)
	c.missing:SetTexture(tex)

	local h = ns.unitH
	local fs = db.fontSize
	c.name:SetFont(FONT, fs, "OUTLINE")
	c.hpText:SetFont(FONT, math.max(fs - 1, 8), "OUTLINE")
	c.name:ClearAllPoints()
	c.hpText:ClearAllPoints()
	local pos = db.namePos or "AUTO"
	if h >= 34 then
		c.hpText:SetPoint("CENTER", 0, -fs * 0.6)
	else
		c.hpText:SetPoint("RIGHT", -4, 0)
	end
	if pos == "TOP" then c.name:SetPoint("TOP", 0, -3)
	elseif pos == "CENTER" then c.name:SetPoint("CENTER")
	elseif pos == "BOTTOM" then c.name:SetPoint("BOTTOM", 0, 5)
	elseif pos == "LEFT" then c.name:SetPoint("LEFT", 14, 0)
	elseif h >= 34 then c.name:SetPoint("CENTER", 0, fs * 0.55)
	else c.name:SetPoint("LEFT", 14, 0) end
	c.name:SetJustifyH(pos == "LEFT" and "LEFT" or "CENTER")
	c.name:SetWidth(math.max(10, ns.unitW - 18))

	ns.PlaceIcons(c)
end

local function LayoutBars(btn, showPower)
	local c = btn.content
	local ph = showPower and math.max(3, math.floor(ns.unitH / 10)) or 0
	c.power:SetHeight(math.max(ph, 1))
	c.power:SetShown(showPower)
	c.hp:ClearAllPoints()
	c.hp:SetPoint("TOPLEFT", 1, -1)
	c.hp:SetPoint("BOTTOMRIGHT", -1, 1 + (showPower and (ph + 1) or 0))
	ns.PlaceIcons(c)
end

------------------------------------------------------------------------
-- Updates for real units
------------------------------------------------------------------------
local function ClassColor(unit)
	local _, class = UnitClass(unit)
	if class and not IsSecret(class) then
		local col = (C_ClassColor and C_ClassColor.GetClassColor(class)) or RAID_CLASS_COLORS[class]
		if col then return col.r, col.g, col.b end
	end
	return 0.5, 0.5, 0.5
end

local function UpdateColors(btn)
	local c, unit, mode = btn.content, btn.unit, ns.db.colorMode
	local r, g, b = ClassColor(unit)
	c.name:SetTextColor(1, 1, 1)
	if mode == "CLASS" then
		c.hp:SetStatusBarColor(r, g, b)
		c.missing:SetVertexColor(r * 0.25, g * 0.25, b * 0.25, ns.db.bgAlpha)
	elseif mode == "DARK" then
		c.hp:SetStatusBarColor(0.16, 0.17, 0.19)
		c.missing:SetVertexColor(r * 0.7, g * 0.7, b * 0.7, ns.db.bgAlpha)
		c.name:SetTextColor(r, g, b)
	elseif mode == "GREEN" then
		c.hp:SetStatusBarColor(0.24, 0.86, 0.59)
		c.missing:SetVertexColor(0.25, 0.07, 0.07, ns.db.bgAlpha)
		c.name:SetTextColor(r, g, b)
	elseif mode == "GRADIENT" then
		c.missing:SetVertexColor(0.12, 0.05, 0.05, ns.db.bgAlpha)
		c.name:SetTextColor(r, g, b)
		local curve = GetCurve("gradient")
		local ok = curve and UnitHealthPercent and pcall(function()
			local col = UnitHealthPercent(unit, true, curve)
			c.hp:SetStatusBarColor(col:GetRGB())
		end)
		if not ok then c.hp:SetStatusBarColor(r, g, b) end
	end
end

local function UpdateName(btn)
	local name = UnitName(btn.unit)
	btn.content.name:SetText(name)
end

local function UpdateRole(btn)
	local c = btn.content
	if not ns.db.showRole then c.role:Hide() return end
	local role = UnitGroupRolesAssigned(btn.unit)
	if role and not IsSecret(role) and ROLE_ATLAS[role] then
		c.role:SetAtlas(ROLE_ATLAS[role])
		c.role:Show()
	else
		c.role:Hide()
	end
end

local function GetBool(v)
	if IsSecret(v) then return nil end
	return v and true or false
end

local function UpdatePower(btn)
	local db, c, unit = ns.db, btn.content, btn.unit
	local show = false
	if db.powerBar == "ALL" then
		show = true
	elseif db.powerBar == "HEALER" then
		local role = UnitGroupRolesAssigned(unit)
		show = (not IsSecret(role)) and role == "HEALER"
	end
	if btn.powerShown ~= show then
		btn.powerShown = show
		LayoutBars(btn, show)
	end
	if not show then return end
	pcall(function()
		c.power:SetMinMaxValues(0, UnitPowerMax(unit))
		c.power:SetValue(UnitPower(unit))
	end)
	local _, token = UnitPowerType(unit)
	local col = token and not IsSecret(token) and PowerBarColor and PowerBarColor[token]
	if col then c.power:SetStatusBarColor(col.r, col.g, col.b) else c.power:SetStatusBarColor(0.2, 0.45, 1) end
end

local function UpdateHealthText(btn, dead, offline)
	local db, c, unit = ns.db, btn.content, btn.unit
	local t = c.hpText
	t:SetTextColor(0.85, 0.85, 0.85, 1)
	if offline then t:SetText(L["Offline"]); t:SetTextColor(0.6, 0.6, 0.6) return end
	if dead then t:SetText(L["Dead"]); t:SetTextColor(1, 0.3, 0.3) return end
	if db.healthText == "NONE" then t:SetText("") return end

	local hideCurve = GetCurve("hideFull")
	local ok = pcall(function()
		if db.healthText == "PERCENT" then
			t:SetFormattedText("%.0f%%", UnitHealthPercent(unit, true, CurveConstants.ScaleTo100))
		else
			local missing = UnitHealthMissing(unit, true)
			local okA = pcall(function() t:SetFormattedText("-%s", AbbreviateNumbers(missing)) end)
			if not okA then t:SetFormattedText("-%d", missing) end
		end
	end)
	if ok then
		if hideCurve then
			pcall(function()
				local col = UnitHealthPercent(unit, true, hideCurve)
				t:SetTextColor(col:GetRGBA())
			end)
		end
		return
	end

	-- fallback for clients without the new API (non-secret values only)
	local cur, max = UnitHealth(unit), UnitHealthMax(unit)
	if IsSecret(cur) or IsSecret(max) or max <= 0 or cur >= max then t:SetText("") return end
	if db.healthText == "PERCENT" then
		t:SetFormattedText("%d%%", cur / max * 100)
	else
		t:SetText("-" .. (AbbreviateLargeNumbers and AbbreviateLargeNumbers(max - cur) or (max - cur)))
	end
end

local function UpdateHealth(btn)
	local db, c, unit = ns.db, btn.content, btn.unit
	local dead = GetBool(UnitIsDeadOrGhost(unit))
	local connected = GetBool(UnitIsConnected(unit))
	local offline = connected == false

	local max = UnitHealthMax(unit)
	pcall(function()
		c.hp:SetMinMaxValues(0, max)
		if dead or offline then c.hp:SetValue(0) else c.hp:SetValue(UnitHealth(unit)) end
	end)

	if db.showIncoming and not dead then
		pcall(function()
			c.inc:SetMinMaxValues(0, max)
			c.inc:SetValue(Num(UnitGetIncomingHeals(unit)))
		end)
		c.inc:Show()
	else
		c.inc:Hide()
	end
	if db.showAbsorb and not dead then
		pcall(function()
			c.abs:SetMinMaxValues(0, max)
			c.abs:SetValue(Num(UnitGetTotalAbsorbs(unit)))
		end)
		c.abs:Show()
	else
		c.abs:Hide()
	end
	if db.showHealAbsorb and not dead then
		pcall(function()
			c.habs:SetMinMaxValues(0, max)
			c.habs:SetValue(Num(UnitGetTotalHealAbsorbs(unit)))
		end)
		c.habs:Show()
	else
		c.habs:Hide()
	end

	if db.colorMode == "GRADIENT" then UpdateColors(btn) end
	if offline then c.hp:SetStatusBarColor(0.3, 0.3, 0.3) end
	UpdateHealthText(btn, dead, offline)

	local rez = UnitHasIncomingResurrection and UnitHasIncomingResurrection(unit)
	SetShownSafe(c.rez, rez)
end

-- Auras are secret in combat and instances: addons must not read them. Blizzard's
-- AuraContainer draws them for us; we only describe size, filter and position.
local auraWarned

local function IconInit(size)
	return function(b)
		b:SetSize(size, size)
		b:EnableMouse(false) -- clicks must reach the unit button
		local tex = b:CreateTexture(nil, "ARTWORK")
		tex:SetAllPoints()
		tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		b:SetIcon(tex)
		local cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
		cd:SetAllPoints()
		cd:SetDrawEdge(false)
		cd:SetReverse(true)
		cd:SetHideCountdownNumbers(true)
		cd:EnableMouse(false)
		b:SetDurationCooldown(cd)
		local top = CreateFrame("Frame", nil, b)
		top:SetAllPoints()
		top:SetFrameLevel(cd:GetFrameLevel() + 1)
		local count = top:CreateFontString(nil, "OVERLAY")
		count:SetFont(FONT, 9, "OUTLINE")
		count:SetPoint("BOTTOMRIGHT", 2, -1)
		b:SetApplicationCount(count, {})
	end
end

local function DispelInit(holder)
	return function(b)
		b:SetAllPoints(holder)
		b:EnableMouse(false)
		local function Add(p1, p2, w, h, alpha)
			local t = b:CreateTexture(nil, "OVERLAY")
			t:SetTexture("Interface\\Buttons\\WHITE8X8")
			t:SetPoint(p1)
			t:SetPoint(p2)
			if w then t:SetWidth(w) end
			if h then t:SetHeight(h) end
			local holderTex = t
			if alpha then
				local f = CreateFrame("Frame", nil, b)
				f:SetAllPoints()
				f:SetAlpha(alpha)
				holderTex:SetParent(f)
			end
			b:AddDispelTypeTexture(t, {
				style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset,
				customDispelColorCurve = GetCurve("dispel"),
			})
		end
		Add("TOPLEFT", "TOPRIGHT", nil, 2)
		Add("BOTTOMLEFT", "BOTTOMRIGHT", nil, 2)
		Add("TOPLEFT", "BOTTOMLEFT", 2)
		Add("TOPRIGHT", "BOTTOMRIGHT", 2)
		Add("TOPLEFT", "BOTTOMRIGHT", nil, nil, 0.25)
	end
end

local function SetAuraBox(btn, key, sig, build)
	btn.auraBoxes = btn.auraBoxes or {}
	local box = btn.auraBoxes[key] or { cache = {} }
	btn.auraBoxes[key] = box
	local new = sig and box.cache[sig]
	if sig and not new then
		local ok, res = pcall(build)
		if ok then
			new = res
			box.cache[sig] = res
		elseif not auraWarned then
			auraWarned = true
			ns.Print("Aura display failed: " .. tostring(res))
		end
	end
	if box.current and box.current ~= new then box.current:Hide() end
	box.current = new
	if new then
		new:Show()
		new:SetUnit(btn.unit)
		new:SetEnabled(true)
	end
end

local function Cap(s) return s:sub(1, 1):upper() .. s:sub(2):lower() end

local function IconBox(btn, g)
	local c, db = btn.content, ns.db
	local key = ICONS[g]
	local overlay = c.hots[1]:GetParent()
	local powerH = btn.powerShown and (c.power:GetHeight() + 1) or 0
	local point, dir, x, y, size, max, show, v, h = GroupCfg(g, powerH)
	local holder = c[key .. "Holder"]
	if not holder then
		holder = CreateFrame("Frame", nil, overlay)
		holder:SetSize(1, 1)
		c[key .. "Holder"] = holder
	end
	holder:ClearAllPoints()
	holder:SetPoint(point, overlay, point, x, y)
	local start = point -- corner of the holder where the first icon sits
	if g == "def" then
		-- Defensives are two aura groups (externals + big defensives). The count
		-- is the total: the holder is exactly "count" icons long, starts at the
		-- chosen corner and cuts off anything the container would put into a
		-- second row.
		local horizontal = dir == "LEFT" or dir == "RIGHT"
		if horizontal then
			start = v .. (dir == "RIGHT" and "LEFT" or "RIGHT")
		else
			start = (dir == "DOWN" and "TOP" or "BOTTOM") .. h
		end
		local long = math.max(1, (max or 1) * (size + 1) - 1)
		holder:ClearAllPoints()
		holder:SetPoint(start, overlay, point, x, y)
		holder:SetSize(horizontal and long or size, horizontal and size or long)
		holder:SetClipsChildren(true)
	end
	local filter = g == "hot" and HOT_FILTER or g == "buff" and "HELPFUL|PLAYER"
		or g == "def" and DEF_FILTERS[2]
		or (db.onlyDispellable and DISPEL_FILTER or "HARMFUL")
	local sig = (show and max > 0) and table.concat({ filter, max, size, point, dir }, ":") or nil
	SetAuraBox(btn, key, sig, function()
		local horizontal = dir == "LEFT" or dir == "RIGHT"
		local hDir = horizontal and Cap(dir) or (h == "LEFT" and "Right" or "Left")
		local vDir = horizontal and (v == "TOP" and "Down" or "Up") or Cap(dir)
		local box = CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate")
		box:SetPoint(start, holder, start)
		box:SetSize(size, size)
		box:SetFlowLayoutAxis(horizontal and AnchorUtil.FlowLayoutAxis.Horizontal or AnchorUtil.FlowLayoutAxis.Vertical)
		box:SetFlowLayoutAnchorPoint(start)
		box:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection[hDir], AnchorUtil.FlowDirection[vDir])
		local opts = { maxFrameCount = max, initializeFrame = IconInit(size), layout = { elementSpacing = 1 } }
		-- defensives: externals first (most useful for healers), then big defensives
		box:AddAuraGroup(key, filter, opts)
		if g == "def" then box:AddAuraGroup(key .. "Big", DEF_FILTERS[1], opts) end
		-- one line only: icons must not wrap into extra rows across other frames
		-- (for defensives the extra row is cut off by the holder, see above)
		if box.SetFlowLayoutMaximumLineSize then
			pcall(box.SetFlowLayoutMaximumLineSize, box, max * (size + 1))
		end
		return box
	end)
end

local function UpdateAuras(btn)
	local db, c = ns.db, btn.content
	for _, icon in ipairs(c.hots) do icon:Hide() end
	for _, icon in ipairs(c.debuffs) do icon:Hide() end
	c.dispel:SetShown(false)
	c.dispelTint:Hide()
	for _, icon in ipairs(c.buffs) do icon:Hide() end
	for _, icon in ipairs(c.defs) do icon:Hide() end
	IconBox(btn, "hot")
	IconBox(btn, "buff")
	IconBox(btn, "debuff")
	IconBox(btn, "def")
	local overlay = c.hots[1]:GetParent()
	SetAuraBox(btn, "dispel", db.dispelGlow and "on" or nil, function()
		local box = CreateFrame("AuraContainer", nil, overlay, "CustomAuraContainerTemplate")
		box:SetAllPoints(overlay)
		box:AddAuraSlot("dispel", DISPEL_FILTER, { initializeFrame = DispelInit(overlay) })
		return box
	end)
end

local function UpdateTarget(btn)
	local c = btn.content
	if not ns.db.targetBorder then c.target:SetShown(false) return end
	local is = UnitIsUnit(btn.unit, "target")
	if IsSecret(is) then
		for i = 1, 4 do SetShownSafe(c.target[i], is) end
	else
		c.target:SetShown(is and true or false)
	end
end

local function UpdateThreat(btn)
	local s = UnitThreatSituation(btn.unit)
	if s and not IsSecret(s) then
		btn.content.aggro:SetShown(s >= 2)
	else
		btn.content.aggro:Hide()
	end
end

local function UpdateRaidIcon(btn)
	local c = btn.content
	local idx = GetRaidTargetIndex(btn.unit)
	if idx and not IsSecret(idx) and SetRaidTargetIconTexture then
		SetRaidTargetIconTexture(c.raidIcon, idx)
		c.raidIcon:Show()
	else
		c.raidIcon:Hide()
	end
end

local READY_TEX = {
	ready    = READY_CHECK_READY_TEXTURE or "Interface\\RaidFrame\\ReadyCheck-Ready",
	notready = READY_CHECK_NOT_READY_TEXTURE or "Interface\\RaidFrame\\ReadyCheck-NotReady",
	waiting  = READY_CHECK_WAITING_TEXTURE or "Interface\\RaidFrame\\ReadyCheck-Waiting",
}
local function UpdateReady(btn, finished)
	local c = btn.content
	local status = GetReadyCheckStatus and GetReadyCheckStatus(btn.unit)
	if status and not IsSecret(status) and READY_TEX[status] then
		c.ready:SetTexture(READY_TEX[status])
		c.ready:Show()
	elseif not finished then
		c.ready:Hide()
	end
end

local function UpdateRange(btn)
	local c, unit = btn.content, btn.unit
	if unit == "player" then c:SetAlpha(1) return end
	local inRange, checked = UnitInRange(unit)
	if IsSecret(inRange) then
		if c.SetAlphaFromBoolean then c:SetAlphaFromBoolean(inRange, 1, ns.db.rangeAlpha) end
		return
	end
	if not IsSecret(checked) and not checked then c:SetAlpha(1) return end
	c:SetAlpha(inRange and 1 or ns.db.rangeAlpha)
end

local function UpdatePrivateAuras(btn)
	if btn.paAnchors then
		for _, id in ipairs(btn.paAnchors) do pcall(C_UnitAuras.RemovePrivateAuraAnchor, id) end
	end
	btn.paAnchors = {}
	if not (ns.db.privateAuras and btn.unit and C_UnitAuras.AddPrivateAuraAnchor) then return end
	local size = math.floor(ns.unitH * 0.55)
	local holder = btn.content.paHolder
	for i = 1, 2 do
		local ok, id = pcall(C_UnitAuras.AddPrivateAuraAnchor, {
			unitToken = btn.unit,
			auraIndex = i,
			parent = holder,
			showCountdownFrame = true,
			showCountdownNumbers = false,
			iconInfo = {
				iconWidth = size, iconHeight = size,
				iconAnchor = { point = "CENTER", relativeTo = holder, relativePoint = "CENTER", offsetX = (i - 1.5) * (size + 2), offsetY = 0 },
			},
		})
		if ok and id then btn.paAnchors[#btn.paAnchors + 1] = id end
	end
end

-- /hc auras: what the aura containers of the visible frames contain
function ns.DebugAuras()
	local shown = 0
	for _, b in ipairs(buttons) do
		if b.unit and b:IsVisible() and shown < 3 then
			shown = shown + 1
			local w, h = b:GetSize()
			ns.Print(("%s frame %dx%d"):format(b.unit, w, h))
			for key, box in pairs(b.auraBoxes or {}) do
				local cur = box.current
				local cached = 0
				for _ in pairs(box.cache) do cached = cached + 1 end
				if cur then
					local ok, n, cw, ch = pcall(function()
						local kids = { cur:GetChildren() }
						local first = kids[1]
						return #kids, first and first:GetWidth() or 0, first and first:GetHeight() or 0
					end)
					local bw, bh = cur:GetSize()
					ns.Print(("  %s: shown=%s box %dx%d, children=%s, first %sx%s, cached=%d"):format(
						key, tostring(cur:IsShown()), bw, bh, ok and tostring(n) or "?",
						ok and tostring(math.floor(cw)) or "?", ok and tostring(math.floor(ch)) or "?", cached))
				else
					ns.Print(("  %s: off, cached=%d"):format(key, cached))
				end
			end
		end
	end
	if shown == 0 then ns.Print("no visible frames") end
end

local function FullUpdate(btn)
	if not btn.unit or not UnitExists(btn.unit) then return end
	UpdateColors(btn)
	UpdateName(btn)
	UpdateRole(btn)
	UpdatePower(btn)
	UpdateHealth(btn)
	UpdateAuras(btn)
	UpdateTarget(btn)
	UpdateThreat(btn)
	UpdateRaidIcon(btn)
	UpdateRange(btn)
end
ns.FullUpdate = FullUpdate

function ns.UpdateAll()
	-- private aura anchors depend on the option and the frame size
	ns.RunOutOfCombat("privateauras", function()
		for _, b in ipairs(buttons) do UpdatePrivateAuras(b) end
	end)
	for _, b in ipairs(buttons) do
		ns.ApplyVisualLayout(b)
		LayoutBars(b, b.powerShown)
		if b.unit then FullUpdate(b) end
	end
	ns.RenderTest() -- also hides the preview frames once the preview has ended
end

local function SetButtonUnit(btn, unit)
	if btn.unit == unit then FullUpdate(btn) return end
	if btn.unit and unitMap[btn.unit] then unitMap[btn.unit][btn] = nil end
	btn.unit = unit
	if unit then
		unitMap[unit] = unitMap[unit] or {}
		unitMap[unit][btn] = true
		FullUpdate(btn)
	end
	UpdatePrivateAuras(btn)
end

------------------------------------------------------------------------
-- Button init (called from the secure header via CallMethod)
------------------------------------------------------------------------
local function OnEnter(self)
	if not self.unit or not ns.db.tooltip then return end
	if InCombatLockdown() and not ns.db.tooltipCombat then return end
	GameTooltip_SetDefaultAnchor(GameTooltip, self)
	pcall(GameTooltip.SetUnit, GameTooltip, self.unit)
	if ns.db.tooltipBindings and not ns.db.clique then
		local bindings = ns.GetBindings()
		local first = true
		for _, mod in ipairs(ns.MODIFIERS) do
			for _, b in ipairs(ns.MOUSEBUTTONS) do
				local text = ns.DescribeBinding(ns.EffectiveBinding(mod, b, bindings))
				if text then
					if first then GameTooltip:AddLine(" "); first = false end
					local key = (mod ~= "" and (ns.MOD_NAMES[mod] .. " + ") or "") .. ns.BUTTON_NAMES[b]
					GameTooltip:AddDoubleLine(key, text, 0.6, 0.6, 0.6, ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3])
				end
			end
		end
	end
	GameTooltip:Show()
end

-- Mouse wheel: while the cursor is over a frame, the wheel keys are bound
-- (securely) to a virtual click "wheelup"/"wheeldown" on that frame.
local wheelHandler = CreateFrame("Frame", "HealCompassWheelHandler", UIParent, "SecureHandlerBaseTemplate")
local WHEEL_ENTER = { "self:ClearBindings()" }
for _, mod in ipairs({ "", "SHIFT-", "CTRL-", "ALT-" }) do
	for dir, key in pairs({ wheelup = "MOUSEWHEELUP", wheeldown = "MOUSEWHEELDOWN" }) do
		WHEEL_ENTER[#WHEEL_ENTER + 1] = ('if self:GetAttribute("hc-bind-%s%s") then self:SetBindingClick(true, "%s%s", self, "%s") end')
			:format(mod, key, mod, key, dir)
	end
end
WHEEL_ENTER = table.concat(WHEEL_ENTER, "\n")

local function SetupWheel(btn)
	if btn.hcWheel then return end
	ns.RunOutOfCombat("wheel" .. tostring(btn:GetName()), function()
		if btn.hcWheel then return end
		btn.hcWheel = true
		SecureHandlerWrapScript(btn, "OnEnter", wheelHandler, WHEEL_ENTER)
		SecureHandlerWrapScript(btn, "OnLeave", wheelHandler, "self:ClearBindings()")
		SecureHandlerWrapScript(btn, "OnHide", wheelHandler, "self:ClearBindings()")
	end)
end

function ns.InitButton(btn)
	if btn.hcInit then return end
	btn.hcInit = true
	buttons[#buttons + 1] = btn
	ns.BuildVisuals(btn)
	LayoutBars(btn, false)
	btn.powerShown = false
	btn:HookScript("OnAttributeChanged", function(self, name, value)
		if name == "unit" then SetButtonUnit(self, value) end
	end)
	btn:HookScript("OnShow", function(self) if self.unit then FullUpdate(self) end end)
	btn:HookScript("OnEnter", OnEnter)
	btn:HookScript("OnLeave", function() GameTooltip:Hide() end)
	btn:HookScript("PostClick", function(self, mouseButton) ns.HandleMenuClick(self, mouseButton) end)
	if not InCombatLockdown() then
		btn:RegisterForClicks("AnyUp")
		ns.ApplyAttributesTo(btn)
	end
	SetupWheel(btn)
	local unit = btn:GetAttribute("unit")
	if unit then SetButtonUnit(btn, unit) end
end

------------------------------------------------------------------------
-- Unit size: fixed, or fitted into a total raid area
------------------------------------------------------------------------
ns.unitW, ns.unitH = ns.defaults.width, ns.defaults.height
local headers = {}   -- [0] = party / role sorting, [1..8] = one header per raid group

local function MaxGroups()
	return math.max(1, math.min(8, ns.db.raidGroups or 8))
end

local function IsRaidLayout()
	if ns.testMode then return ns.testMode > 5 end
	return IsInRaid()
end

-- raid groups that currently have members, in order (e.g. {1, 8})
local function RaidGroupsPresent()
	local list = {}
	if ns.testMode then
		for g = 1, math.min(MaxGroups(), math.floor(ns.testMode / 5)) do list[#list + 1] = g end
		return list
	end
	local present = {}
	for i = 1, GetNumGroupMembers() do
		local _, _, sg = GetRaidRosterInfo(i)
		if sg and sg <= MaxGroups() then present[sg] = true end
	end
	for g = 1, 8 do if present[g] then list[#list + 1] = g end end
	return list
end

local function RaidColumnCount()
	if ns.db.groupBy ~= "GROUP" then
		local n = 0
		if ns.testMode then
			n = ns.testMode
		else
			for i = 1, GetNumGroupMembers() do
				local _, _, sg = GetRaidRosterInfo(i)
				if sg and sg <= MaxGroups() then n = n + 1 end
			end
		end
		return math.max(1, math.ceil(n / 5))
	end
	return math.max(1, #RaidGroupsPresent())
end

function ns.ComputeUnitSize()
	local db = ns.db
	-- raid settings apply from 2 groups on (same rule as the raid size)
	ns.useRaidStyle = IsRaidLayout()
	local cols = ns.useRaidStyle and RaidColumnCount() or 1
	if cols <= 1 then ns.useRaidStyle = false end
	local w, h = db.width, db.height
	-- a raid with only one group (e.g. a party converted to raid) keeps the
	-- normal party size instead of stretching one column over the whole width
	if db.autoSize and cols > 1 then
		local sp = db.spacing
		if db.growth == "RIGHT" then
			w = (db.raidWidth - sp * 4) / 5
			h = (db.raidHeight - sp * (cols - 1)) / cols
		else
			w = (db.raidWidth - sp * (cols - 1)) / cols
			h = (db.raidHeight - sp * 4) / 5
		end
		w, h = math.max(24, math.floor(w)), math.max(14, math.floor(h))
	end
	ns.unitW, ns.unitH = w, h
end

------------------------------------------------------------------------
-- Headers
------------------------------------------------------------------------
function ns.UpdateHeaderConfig()
	if not headers[0] or InCombatLockdown() then return end
	local snippet = ([[
		self:SetWidth(%d)
		self:SetHeight(%d)
		self:SetAttribute("toggleForVehicle", true)
		%s
		self:GetParent():CallMethod("initButton", self:GetName())
	]]):format(ns.unitW, ns.unitH, ns.BuildAttributeSnippet())
	for i = 0, 8 do headers[i]:SetAttribute("initialConfigFunction", snippet) end
end

-- main tanks, then your own order (/hc order), then tanks, healers, damage
local function BuildNameList()
	local wanted, n = {}, 0
	for name in (ns.db.order or ""):gmatch("[^%s,]+") do
		n = n + 1
		wanted[name:lower()] = n
	end
	local list = {}
	local function Add(unit, name, mainTank)
		if not name or (issecretvalue and issecretvalue(name)) then return end
		local role = UnitGroupRolesAssigned(unit)
		local own = wanted[name:lower()] or wanted[(name:match("^[^-]+") or name):lower()]
		local rank = mainTank and 1 or own and (100 + own) or role == "TANK" and 200 or role == "HEALER" and 300 or 400
		list[#list + 1] = { name = name, rank = rank, i = #list }
	end
	if IsInRaid() then
		for i = 1, GetNumGroupMembers() do
			local name, _, group, _, _, _, _, _, _, role = GetRaidRosterInfo(i)
			if group <= MaxGroups() then Add("raid" .. i, name, role == "MAINTANK") end
		end
	else
		for i = 0, 4 do
			local unit = i == 0 and "player" or "party" .. i
			if UnitExists(unit) then
				local name, realm = UnitName(unit)
				if name and realm and realm ~= "" then name = name .. "-" .. realm end
				Add(unit, name, GetPartyAssignment and GetPartyAssignment("MAINTANK", unit))
			end
		end
	end
	table.sort(list, function(a, b) if a.rank ~= b.rank then return a.rank < b.rank end return a.i < b.i end)
	for i, v in ipairs(list) do list[i] = v.name end
	return table.concat(list, ",")
end

function ns.RefreshOrder()
	if ns.db.groupBy ~= "CUSTOM" or not ns.header then return end
	ns.RunOutOfCombat("namelist", function()
		if ns.db.groupBy == "CUSTOM" then ns.header:SetAttribute("nameList", BuildNameList()) end
	end)
end

local function SetHeaderAttributes(i)
	local db, hd = ns.db, headers[i]
	hd:SetAttribute("showRaid", true)
	hd:SetAttribute("showParty", i == 0)
	hd:SetAttribute("showPlayer", db.showPlayer)
	hd:SetAttribute("showSolo", i == 0 and db.showSolo)
	if db.growth == "RIGHT" then
		hd:SetAttribute("point", "LEFT")
		hd:SetAttribute("xOffset", db.spacing)
		hd:SetAttribute("yOffset", 0)
		hd:SetAttribute("columnAnchorPoint", "TOP")
	else
		hd:SetAttribute("point", "TOP")
		hd:SetAttribute("xOffset", 0)
		hd:SetAttribute("yOffset", -db.spacing)
		hd:SetAttribute("columnAnchorPoint", "LEFT")
	end
	hd:SetAttribute("columnSpacing", db.spacing)
	hd:SetAttribute("unitsPerColumn", 5)
	hd:SetAttribute("sortMethod", "INDEX")
	if i == 0 then
		local groups = {}
		for g = 1, MaxGroups() do groups[#groups + 1] = g end
		hd:SetAttribute("maxColumns", 8)
		hd:SetAttribute("groupFilter", table.concat(groups, ","))
		if db.groupBy == "CUSTOM" then
			-- a nameList only works without groupFilter and groupBy
			hd:SetAttribute("groupFilter", nil)
			hd:SetAttribute("groupBy", nil)
			hd:SetAttribute("groupingOrder", nil)
			hd:SetAttribute("nameList", BuildNameList())
			hd:SetAttribute("sortMethod", "NAMELIST")
		elseif db.groupBy == "ROLE" then
			hd:SetAttribute("groupBy", "ASSIGNEDROLE")
			hd:SetAttribute("groupingOrder", "TANK,HEALER,DAMAGER,NONE")
		else
			hd:SetAttribute("groupBy", "GROUP")
			hd:SetAttribute("groupingOrder", "1,2,3,4,5,6,7,8")
		end
	else
		hd:SetAttribute("maxColumns", 1)
		hd:SetAttribute("groupFilter", tostring(i))
		hd:SetAttribute("groupBy", nil)
		hd:SetAttribute("groupingOrder", nil)
	end
end

-- The secure header only adds anchors to its buttons. When the growth direction
-- changes (e.g. another profile loads in a dungeon), old TOP and new LEFT anchors
-- would mix and the frames form a staircase. So: hide the header (no half-done
-- re-layouts while attributes change) and drop all old anchors. Showing the
-- header again in LayoutHeaders positions the buttons from scratch.
local function ResetHeader(hd)
	hd:Hide()
	local i = 1
	local child = hd:GetAttribute("child" .. i)
	while child do
		child:ClearAllPoints()
		i = i + 1
		child = hd:GetAttribute("child" .. i)
	end
end

local layoutSig
local function LayoutSignature()
	return table.concat({ tostring(IsInRaid()), tostring(ns.testMode), table.concat(RaidGroupsPresent(), ","), RaidColumnCount() }, "|")
end

-- party / role sort: one header. Raid by group: one column per group that has
-- members, packed side by side, so the total size stays the same.
local function LayoutHeaders()
	local db = ns.db
	for i = 0, 8 do headers[i]:Hide() end
	if ns.testMode then return end
	if not (IsInRaid() and db.groupBy == "GROUP") then
		headers[0]:Show()
		return
	end
	-- Empty groups get a shown header too (in the slots after the used ones):
	-- headers cannot be shown in combat, so someone moved into an empty group
	-- would otherwise have no frame until combat ends.
	local order, used = {}, {}
	for _, g in ipairs(RaidGroupsPresent()) do
		order[#order + 1] = g
		used[g] = true
	end
	for g = 1, MaxGroups() do
		if not used[g] then order[#order + 1] = g end
	end
	for k, g in ipairs(order) do
		local hd = headers[g]
		hd:ClearAllPoints()
		if db.growth == "RIGHT" then
			hd:SetPoint("TOPLEFT", anchor, "TOPLEFT", 0, -(k - 1) * (ns.unitH + db.spacing))
		else
			hd:SetPoint("TOPLEFT", anchor, "TOPLEFT", (k - 1) * (ns.unitW + db.spacing), 0)
		end
		hd:Show()
	end
end

------------------------------------------------------------------------
-- Mover: a big green box over the frames while unlocked.
-- It moves itself (not the secure frames) and the anchor follows on drop.
------------------------------------------------------------------------
local mover, bar
local moverPreview = false

local function FrameBounds()
	local db = ns.db
	local cols, rows
	if IsRaidLayout() then
		cols, rows = RaidColumnCount(), 5
	else
		local count = ns.testMode or math.max(GetNumGroupMembers() or 0, 1)
		cols, rows = 1, math.min(count, 5)
	end
	local w = cols * (ns.unitW + db.spacing) - db.spacing
	local h = rows * (ns.unitH + db.spacing) - db.spacing
	if db.growth == "RIGHT" then
		w = rows * (ns.unitW + db.spacing) - db.spacing
		h = cols * (ns.unitH + db.spacing) - db.spacing
	end
	return w * db.scale, h * db.scale
end

-- The position is stored in screen (UIParent) units, so party and raid can
-- use different scales and the frames still start at the same spot.
local function ApplyPosition()
	local db = ns.db
	if not db.pointAbs then
		-- older versions stored it in frame units of the party scale
		local p, s = db.point, ns.dbRaw.scale or 1
		db.point = { p[1], p[2], p[3] * s, p[4] * s }
		db.pointAbs = true
	end
	local p, s = db.point, db.scale
	anchor:ClearAllPoints()
	anchor:SetPoint(p[1], UIParent, p[2], p[3] / s, p[4] / s)
end

-- new top-left corner of the frames in UIParent coordinates
local function MoveTo(left, top)
	ns.db.point = { "TOPLEFT", "BOTTOMLEFT", left, top }
	ns.db.pointAbs = true
	ns.RunOutOfCombat("position", function()
		ApplyPosition()
		ns.UpdateMover()
		ns.UpdateAnchorBar()
	end)
end

function ns.CreateMover()
	mover = CreateFrame("Frame", "HealCompassMover", UIParent, "BackdropTemplate")
	mover:SetFrameStrata("DIALOG")
	mover:SetMovable(true)
	mover:SetClampedToScreen(true)
	mover:EnableMouse(true)
	mover:RegisterForDrag("LeftButton")
	mover:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 2 })
	mover:SetBackdropColor(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.18)
	mover:SetBackdropBorderColor(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 1)
	mover.text = mover:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	mover.text:SetPoint("CENTER")
	mover.text:SetWidth(200)
	mover.text:SetText("|cff" .. ns.ACCENT_HEX .. "HealCompass|r\n" .. L["Drag to move - right-click to lock"])
	mover:SetScript("OnDragStart", function(self)
		if InCombatLockdown() then return end
		self:StartMoving()
	end)
	mover:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		MoveTo(self:GetLeft(), self:GetTop())
	end)
	mover:SetScript("OnMouseUp", function(_, button)
		if button == "RightButton" then ns.SetLocked(true) end
	end)
	mover:Hide()
end

------------------------------------------------------------------------
-- Anchor bar: small handle above the frames with a lock button
------------------------------------------------------------------------
local LOCKED_TEX = "Interface\\Buttons\\LockButton-Locked-Up"
local UNLOCKED_TEX = "Interface\\Buttons\\LockButton-Unlocked-Up"

function ns.CreateAnchorBar()
	bar = CreateFrame("Frame", "HealCompassAnchorBar", UIParent, "BackdropTemplate")
	bar:SetSize(132, 20)
	bar:SetFrameStrata("MEDIUM")
	bar:SetMovable(true)
	bar:SetClampedToScreen(true)
	bar:EnableMouse(true)
	bar:RegisterForDrag("LeftButton")
	bar:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
	bar:SetBackdropColor(0.05, 0.06, 0.07, 0.9)
	bar:SetBackdropBorderColor(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3], 0.9)
	bar.title = bar:CreateFontString(nil, "OVERLAY")
	bar.title:SetFont(FONT, 11, "")
	bar.title:SetPoint("LEFT", 7, 0)
	bar.title:SetText("|cff" .. ns.ACCENT_HEX .. "Heal|rCompass")

	local lock = CreateFrame("Button", nil, bar)
	lock:SetSize(18, 18)
	lock:SetPoint("RIGHT", -2, 0)
	lock.icon = lock:CreateTexture(nil, "ARTWORK")
	lock.icon:SetAllPoints()
	lock:SetScript("OnClick", function() ns.SetLocked(not ns.db.locked) end)
	lock:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(ns.db.locked and L["Unlock frames"] or L["Lock frames"], 1, 1, 1)
		GameTooltip:Show()
	end)
	lock:SetScript("OnLeave", function() GameTooltip:Hide() end)
	bar.lock = lock

	bar:SetScript("OnDragStart", function(self)
		if (ns.db.locked and not IsShiftKeyDown()) or InCombatLockdown() then return end
		self:StartMoving()
	end)
	bar:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		MoveTo(self:GetLeft(), self:GetBottom() - 2)
	end)
	bar:SetScript("OnMouseUp", function(_, button)
		if button == "RightButton" then ns.ToggleOptions() end
	end)
	bar:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine("|cff" .. ns.ACCENT_HEX .. "HealCompass|r")
		GameTooltip:AddLine(ns.db.locked and L["Shift+drag to move"] or L["Drag to move - right-click to lock"], 1, 1, 1, true)
		GameTooltip:AddLine(L["Right-click: settings"], 0.6, 0.6, 0.6)
		GameTooltip:Show()
	end)
	bar:SetScript("OnLeave", function() GameTooltip:Hide() end)
	bar:Hide()
end

function ns.UpdateAnchorBar()
	if not bar or not anchor then return end
	local db = ns.db
	local show = db.showAnchor and (not db.locked or ns.testMode or IsInGroup() or db.showSolo)
	if not show then bar:Hide() return end
	local s = db.scale
	bar:ClearAllPoints()
	bar:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", (anchor:GetLeft() or 0) * s, (anchor:GetTop() or 0) * s + 2)
	bar.lock.icon:SetTexture(db.locked and LOCKED_TEX or UNLOCKED_TEX)
	if db.locked then bar.lock.icon:SetVertexColor(0.8, 0.8, 0.8) else bar.lock.icon:SetVertexColor(ns.ACCENT[1], ns.ACCENT[2], ns.ACCENT[3]) end
	bar:Show()
end

function ns.UpdateMover()
	if not mover or not anchor then return end
	ns.UpdateAnchorBar()
	if ns.db.locked then
		mover:Hide()
		if moverPreview and ns.testMode and not InCombatLockdown() then
			moverPreview = false
			ns.SetTestMode(nil)
		end
		return
	end
	-- something to see while placing the frames
	if not ns.testMode and not IsInGroup() and not InCombatLockdown() then
		moverPreview = true
		ns.SetTestMode(5)
		return -- SetTestMode lays everything out and calls back here
	end
	local w, h = FrameBounds()
	local s = ns.db.scale
	mover:ClearAllPoints()
	mover:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (anchor:GetLeft() or 0) * s, (anchor:GetTop() or 0) * s)
	w, h = math.max(w, 140), math.max(h, 50)
	mover:SetSize(w, h)
	-- small frames: smaller text so it covers less of the names
	mover.text:SetFontObject(h < 80 and "GameFontHighlightSmall" or "GameFontHighlight")
	mover.text:SetWidth(w - 8)
	mover:Show()
end

function ns.SetLocked(locked)
	ns.db.locked = locked
	if anchor then ns.UpdateMover() end
	if ns.RefreshOptions then ns.RefreshOptions() end
end

function ns.UpdateLayout()
	if not headers[0] then return end
	ns.RunOutOfCombat("layout", function()
		local db = ns.db
		ns.ComputeUnitSize()
		anchor:SetScale(db.scale)
		ApplyPosition()
		for i = 0, 8 do
			ResetHeader(headers[i])
			SetHeaderAttributes(i)
		end
		ns.UpdateHeaderConfig()
		for _, b in ipairs(buttons) do b:SetSize(ns.unitW, ns.unitH) end
		LayoutHeaders()
		layoutSig = LayoutSignature()
		ns.UpdateAll()
		ns.UpdateMover()
	end)
end

-- called on roster changes: only rebuild when groups or sizes really changed
function ns.RefreshRaidLayout()
	if not headers[0] then return end
	ns.RunOutOfCombat("raidlayout", function()
		if LayoutSignature() ~= layoutSig then ns.UpdateLayout() else ns.UpdateAnchorBar() end
	end)
end

function ns.InitFrames()
	anchor = CreateFrame("Frame", "HealCompassAnchor", UIParent)
	anchor:SetSize(10, 10)
	anchor:SetMovable(true)
	anchor:SetClampedToScreen(true)
	ns.anchor = anchor

	ns.CreateMover()
	ns.CreateAnchorBar()

	for i = 0, 8 do
		local hd = CreateFrame("Frame", i == 0 and "HealCompassHeader" or ("HealCompassGroup" .. i), anchor, "SecureGroupHeaderTemplate")
		hd:SetPoint("TOPLEFT", anchor, "TOPLEFT")
		hd.initButton = function(_, name)
			local b = _G[name]
			if b then ns.InitButton(b) end
		end
		hd:SetAttribute("template", "HealCompassUnitButtonTemplate")
		hd:SetAttribute("templateType", "Button")
		headers[i] = hd
	end
	ns.header = headers[0]
	ns.UpdateLayout()
end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------
local ev = CreateFrame("Frame")
local UNIT_EVENTS = {
	UNIT_HEALTH = UpdateHealth,
	UNIT_MAXHEALTH = UpdateHealth,
	UNIT_HEAL_PREDICTION = UpdateHealth,
	UNIT_ABSORB_AMOUNT_CHANGED = UpdateHealth,
	UNIT_HEAL_ABSORB_AMOUNT_CHANGED = UpdateHealth,
	UNIT_CONNECTION = FullUpdate,
	UNIT_FLAGS = UpdateHealth,
	INCOMING_RESURRECT_CHANGED = UpdateHealth,
	UNIT_NAME_UPDATE = function(b) UpdateName(b); UpdateColors(b) end,
	UNIT_POWER_UPDATE = UpdatePower,
	UNIT_MAXPOWER = UpdatePower,
	UNIT_DISPLAYPOWER = UpdatePower,
	UNIT_THREAT_SITUATION_UPDATE = UpdateThreat,
	UNIT_AURA = function(b) auraDirty[b] = true end,
}
for event in pairs(UNIT_EVENTS) do pcall(ev.RegisterEvent, ev, event) end
for _, event in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED", "PLAYER_TARGET_CHANGED", "READY_CHECK",
	"READY_CHECK_CONFIRM", "READY_CHECK_FINISHED", "RAID_TARGET_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED" }) do
	pcall(ev.RegisterEvent, ev, event)
end

local readyRound = 0 -- so an old hide timer cannot clear a newer ready check

ev:SetScript("OnEvent", function(_, event, unit)
	if event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ROLES_ASSIGNED" then ns.RefreshOrder() end
	local fn = UNIT_EVENTS[event]
	if fn then
		local set = unit and unitMap[unit]
		if set then for b in pairs(set) do if b.unit == unit then fn(b) end end end
		return
	end
	if event == "PLAYER_TARGET_CHANGED" then
		for _, b in ipairs(buttons) do if b.unit then UpdateTarget(b) end end
	elseif event == "RAID_TARGET_UPDATE" then
		for _, b in ipairs(buttons) do if b.unit then UpdateRaidIcon(b) end end
	elseif event == "READY_CHECK" or event == "READY_CHECK_CONFIRM" then
		if event == "READY_CHECK" then readyRound = readyRound + 1 end
		for _, b in ipairs(buttons) do if b.unit then UpdateReady(b) end end
	elseif event == "READY_CHECK_FINISHED" then
		for _, b in ipairs(buttons) do if b.unit then UpdateReady(b, true) end end
		local round = readyRound
		C_Timer.After(6, function()
			if round ~= readyRound then return end
			for _, b in ipairs(buttons) do b.content.ready:Hide() end
		end)
	elseif event == "PLAYER_REGEN_DISABLED" then
		if not ns.db.locked then ns.SetLocked(true) end
		if ns.testMode then ns.SetTestMode(nil) end
	else
		if event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then ns.RefreshRaidLayout() end
		for _, b in ipairs(buttons) do if b.unit and b:IsShown() then FullUpdate(b) end end
	end
end)

local tAura, tRange = 0, 0
ev:SetScript("OnUpdate", function(_, elapsed)
	tAura, tRange = tAura + elapsed, tRange + elapsed
	if tAura > 0.1 then
		tAura = 0
		for b in pairs(auraDirty) do
			auraDirty[b] = nil
			if b.unit and b:IsShown() then UpdateAuras(b) end
		end
	end
	if tRange > 0.25 then
		tRange = 0
		for _, b in ipairs(buttons) do
			if b.unit and b:IsShown() then UpdateRange(b) end
		end
	end
end)

------------------------------------------------------------------------
-- Test mode (preview with invented players, out of combat only)
------------------------------------------------------------------------
local testFrames = {}
ns.testMode = nil

local FAKE = {
	{ "Lunara", "PRIEST", "HEALER", 1.00 }, { "Brakkor", "WARRIOR", "TANK", 0.42, inc = 0.25, abs = 0.15 },
	{ "Thessaly", "MAGE", "DAMAGER", 0.78, dispel = "Magic", debuff = true }, { "Morwen", "ROGUE", "DAMAGER", 0.0, dead = true },
	{ "Kaelith", "DRUID", "DAMAGER", 0.63, hots = 2 }, { "Durgan", "PALADIN", "TANK", 0.88, hots = 1 },
	{ "Sylvra", "SHAMAN", "HEALER", 0.95 }, { "Vorek", "DEATHKNIGHT", "DAMAGER", 0.31, inc = 0.4, debuff = true },
	{ "Elandra", "HUNTER", "DAMAGER", 0.71, dispel = "Poison" }, { "Grimbo", "WARLOCK", "DAMAGER", 0.55, habs = 0.2, debuff = true },
	{ "Nythra", "DEMONHUNTER", "DAMAGER", 1.00 }, { "Orrin", "MONK", "HEALER", 0.84, hots = 3 },
	{ "Talvo", "EVOKER", "DAMAGER", 0.47, abs = 0.3 }, { "Quenna", "PRIEST", "DAMAGER", 0.92 },
	{ "Harrik", "WARRIOR", "DAMAGER", 0.66 }, { "Feyla", "DRUID", "HEALER", 0.89 },
	{ "Bastok", "PALADIN", "DAMAGER", 0.0, offline = true }, { "Ryssa", "MAGE", "DAMAGER", 0.74, dispel = "Curse" },
	{ "Zandor", "SHAMAN", "DAMAGER", 0.58 }, { "Ilvie", "ROGUE", "DAMAGER", 0.99 },
}
local FAKE_HOTS = { "Interface\\Icons\\Spell_Holy_Renew", "Interface\\Icons\\Spell_Nature_Rejuvenation", "Interface\\Icons\\Spell_Holy_PowerWordShield" }
local FAKE_BUFFS = { "Interface\\Icons\\Spell_Holy_WordFortitude", "Interface\\Icons\\Spell_Holy_MagicalSentry", "Interface\\Icons\\Spell_Nature_Regeneration" }
local FAKE_DEBUFF = "Interface\\Icons\\Ability_Warrior_Trauma"
local FAKE_DISPEL = {
	Magic  = "Interface\\Icons\\Spell_Shadow_ShadowWordPain",
	Poison = "Interface\\Icons\\Ability_Creature_Poison_06",
	Curse  = "Interface\\Icons\\Spell_Shadow_CurseOfTounges",
}

local function RenderFake(f, d)
	local db, c = ns.db, f.content
	ns.ApplyVisualLayout(f)
	local showPower = db.powerBar == "ALL" or (db.powerBar == "HEALER" and d[3] == "HEALER")
	LayoutBars(f, showPower)
	c.power:SetMinMaxValues(0, 1); c.power:SetValue(0.7); c.power:SetStatusBarColor(0.2, 0.45, 1)

	local col = (C_ClassColor and C_ClassColor.GetClassColor(d[2])) or RAID_CLASS_COLORS[d[2]] or { r = 0.5, g = 0.5, b = 0.5 }
	local r, g, b = col.r, col.g, col.b
	c.name:SetText(d[1])
	c.name:SetTextColor(1, 1, 1)
	local mode = db.colorMode
	if mode == "CLASS" then
		c.hp:SetStatusBarColor(r, g, b); c.missing:SetVertexColor(r * 0.25, g * 0.25, b * 0.25, ns.db.bgAlpha)
	elseif mode == "DARK" then
		c.hp:SetStatusBarColor(0.16, 0.17, 0.19); c.missing:SetVertexColor(r * 0.7, g * 0.7, b * 0.7, ns.db.bgAlpha); c.name:SetTextColor(r, g, b)
	elseif mode == "GREEN" then
		c.hp:SetStatusBarColor(0.24, 0.86, 0.59); c.missing:SetVertexColor(0.25, 0.07, 0.07, ns.db.bgAlpha); c.name:SetTextColor(r, g, b)
	else
		local p = d[4]
		local gr = p < 0.5 and { 0.85 + 0.1 * p * 2, 0.15 + 0.65 * p * 2, 0.15 } or { 0.95 - 0.71 * (p - 0.5) * 2, 0.80 + 0.06 * (p - 0.5) * 2, 0.20 + 0.39 * (p - 0.5) * 2 }
		c.hp:SetStatusBarColor(gr[1], gr[2], gr[3]); c.missing:SetVertexColor(0.12, 0.05, 0.05, ns.db.bgAlpha); c.name:SetTextColor(r, g, b)
	end
	c.hp:SetMinMaxValues(0, 1); c.hp:SetValue(d[4])
	for _, bar in ipairs({ c.inc, c.abs, c.habs }) do bar:SetMinMaxValues(0, 1) end
	c.inc:SetValue(d.inc or 0); c.inc:SetShown(db.showIncoming)
	c.abs:SetValue(d.abs or 0); c.abs:SetShown(db.showAbsorb)
	c.habs:SetValue(d.habs or 0); c.habs:SetShown(db.showHealAbsorb)

	local t = c.hpText
	t:SetTextColor(0.85, 0.85, 0.85, 1)
	if d.offline then t:SetText(L["Offline"]); t:SetTextColor(0.6, 0.6, 0.6); c.hp:SetStatusBarColor(0.3, 0.3, 0.3)
	elseif d.dead then t:SetText(L["Dead"]); t:SetTextColor(1, 0.3, 0.3)
	elseif db.healthText == "NONE" or d[4] >= 1 then t:SetText("")
	elseif db.healthText == "PERCENT" then t:SetFormattedText("%d%%", d[4] * 100)
	else t:SetFormattedText("-%.1fK", (1 - d[4]) * 520) end

	if db.showRole and ROLE_ATLAS[d[3]] then c.role:SetAtlas(ROLE_ATLAS[d[3]]); c.role:Show() else c.role:Hide() end

	-- the preview always fills every slot so size, count and position are visible
	local function Fill(icons, textures, n)
		for i, icon in ipairs(icons) do
			if i <= n then
				icon.tex:SetTexture(textures[(i - 1) % #textures + 1])
				icon.cd:SetCooldown(GetTime() - 2 * i, 15)
				icon.count:SetText("")
				icon:Show()
			else
				icon:Hide()
			end
		end
	end
	Fill(c.hots, FAKE_HOTS, db.showHots and db.maxHots or 0)
	Fill(c.buffs, FAKE_BUFFS, db.showBuffs and db.maxBuffs or 0)
	-- defensives: shown on tanks in the preview
	local defTex = { (C_Spell.GetSpellTexture(871)), (C_Spell.GetSpellTexture(33206)), (C_Spell.GetSpellTexture(102342)), (C_Spell.GetSpellTexture(47788)) }
	Fill(c.defs, defTex, (db.showDefs and d[3] == "TANK") and db.maxDefs or 0)
	local debuffs = { FAKE_DEBUFF }
	local nd = db.showDebuffs and db.maxDebuffs or 0
	if d.dispel then debuffs = { FAKE_DISPEL[d.dispel], FAKE_DEBUFF } end
	if db.onlyDispellable then
		debuffs, nd = { FAKE_DISPEL[d.dispel or "Magic"] }, math.min(nd, d.dispel and 1 or 0)
	end
	Fill(c.debuffs, debuffs, nd)
	if d.dispel and db.dispelGlow then
		local dc = DISPEL_COLORS[d.dispel]
		c.dispel:SetColor(dc[1], dc[2], dc[3]); c.dispel:SetShown(true)
		c.dispelTint:SetVertexColor(dc[1], dc[2], dc[3]); c.dispelTint:Show()
	else
		c.dispel:SetShown(false); c.dispelTint:Hide()
	end
	c.target:SetShown(db.targetBorder and d[1] == "Brakkor")
	c.aggro:SetShown(d[1] == "Brakkor")
	c:SetAlpha(d[1] == "Ilvie" and db.rangeAlpha or 1)
end

function ns.RenderTest()
	local db = ns.db
	local count = ns.testMode or 0
	for i = 1, count do
		local f = testFrames[i]
		if not f then
			f = CreateFrame("Frame", nil, anchor)
			ns.BuildVisuals(f)
			testFrames[i] = f
		end
		local uw, uh = ns.unitW, ns.unitH
		f:SetSize(uw, uh)
		f:ClearAllPoints()
		local col, row = math.floor((i - 1) / 5), (i - 1) % 5
		if db.growth == "RIGHT" then
			f:SetPoint("TOPLEFT", anchor, "TOPLEFT", row * (uw + db.spacing), -col * (uh + db.spacing))
		else
			f:SetPoint("TOPLEFT", anchor, "TOPLEFT", col * (uw + db.spacing), -row * (uh + db.spacing))
		end
		RenderFake(f, FAKE[(i - 1) % #FAKE + 1])
		f:Show()
	end
	for i = count + 1, #testFrames do testFrames[i]:Hide() end
end

-- count: nil (off), 5 (party) or 20 (raid)
function ns.SetTestMode(count)
	if InCombatLockdown() and count then return end
	ns.testMode = count
	ns.UpdateLayout() -- recomputes sizes, hides/shows headers, renders the preview
	if ns.RefreshOptions then ns.RefreshOptions() end
end

function ns.ToggleTestMode()
	ns.SetTestMode((not ns.testMode) and (IsInRaid() and ns.db.raidGroups * 5 or 5) or nil)
end
