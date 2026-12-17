-- HealCompass - Core
-- Copyright (c) 2026 CompassFamilyDev. All Rights Reserved.

local ADDON, ns = ...
local L = ns.L

local HC = CreateFrame("Frame", "HealCompassCore")
ns.HC = HC

local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
ns.version = (GetMeta and GetMeta(ADDON, "Version")) or "1.0.0"

ns.ACCENT = { 0.24, 0.86, 0.59 }       -- #3DDC97 heal green
ns.ACCENT_HEX = "3ddc97"

------------------------------------------------------------------------
-- Defaults
------------------------------------------------------------------------
ns.defaults = {
	point        = { "LEFT", "LEFT", 280, 60 },
	locked       = true,
	scale        = 1,

	width        = 96,
	height       = 44,
	spacing      = 3,
	growth       = "DOWN",    -- DOWN = members top->bottom, groups left->right | RIGHT = the other way
	groupBy      = "GROUP",   -- GROUP | ROLE | CUSTOM
	order        = "",        -- own order for CUSTOM
	namePos      = "AUTO",    -- AUTO | TOP | CENTER | BOTTOM | LEFT
	showPlayer   = true,
	showSolo     = false,
	raidGroups   = 8,
	autoSize     = true,      -- raid: fit all columns into raidWidth x raidHeight
	raidWidth    = 600,
	raidHeight   = 240,
	showAnchor   = true,
	raidStyleLikeParty = true, -- raid uses the party style (bar colour, name, scale ...)

	texture      = "SMOOTH",  -- FLAT | SMOOTH | BLIZZARD
	colorMode    = "CLASS",   -- CLASS | DARK | GREEN
	bgAlpha      = 0.85,
	fontSize     = 11,
	healthText   = "PERCENT", -- NONE | PERCENT | DEFICIT
	showRole     = true,
	powerBar     = "HEALER",  -- NONE | HEALER | ALL
	rangeAlpha   = 0.35,
	targetBorder = true,
	tooltip      = true,
	tooltipCombat= false,
	tooltipBindings = true,

	showIncoming   = true,
	showAbsorb     = true,
	showHealAbsorb = true,

	showHots       = true,
	maxHots        = 4,
	hotSize        = 14,
	-- defensive cooldowns (big and external defensives) on the frames
	showDefs       = true,
	maxDefs        = 2,
	defSize        = 18,
	defV = "TOP",       defH = "LEFT",    defDir = "RIGHT",  defX = 2,   defY = -2,
	menuKey        = "AUTO",  -- AUTO | NONE | SHIFT | CTRL | ALT | OFF: which right click opens the unit menu

	showDebuffs    = true,
	maxDebuffs     = 3,
	debuffSize     = 16,
	showBuffs      = false,
	maxBuffs       = 3,
	buffSize       = 14,
	-- icon groups: V = TOP|BOTTOM, H = LEFT|RIGHT (corner), Dir = growth, X/Y = offset
	hotV = "BOTTOM",    hotH = "RIGHT",   hotDir = "LEFT",   hotX = -2,  hotY = 2,
	buffV = "BOTTOM",   buffH = "LEFT",   buffDir = "RIGHT", buffX = 2,  buffY = 2,
	debuffV = "TOP",    debuffH = "RIGHT", debuffDir = "LEFT", debuffX = -2, debuffY = -2,
	iconGroup      = "hot",
	onlyDispellable= false,
	dispelGlow     = true,
	privateAuras   = true,

	hideBlizzard   = true,
	minimapButton  = true,
	minimapAngle   = 215,
	clique         = false,   -- let Clique handle clicks instead of our bindings
	firstRun       = true,
}

local function CopyDefaults(src, dst)
	if type(dst) ~= "table" then dst = {} end
	for k, v in pairs(src) do
		if type(v) == "table" then
			if type(dst[k]) ~= "table" then dst[k] = {} end
			for i, x in pairs(v) do if dst[k][i] == nil then dst[k][i] = x end end
		elseif dst[k] == nil then
			dst[k] = v
		end
	end
	return dst
end

ns.CopyDefaults = CopyDefaults

------------------------------------------------------------------------
-- Helpers shared by all modules
------------------------------------------------------------------------
-- Midnight hands out "secret values" in restricted content. They can be passed
-- to widgets (StatusBar:SetValue, FontString:SetText ...) but never compared.
function ns.IsSecret(v)
	return issecretvalue ~= nil and issecretvalue(v) or false
end

-- Show/hide a region from a boolean that may be secret.
function ns.SetShownSafe(region, flag, alphaOn)
	alphaOn = alphaOn or 1
	if ns.IsSecret(flag) then
		if region.SetAlphaFromBoolean then
			region:Show()
			region:SetAlphaFromBoolean(flag, alphaOn, 0)
		else
			region:Hide()
		end
	else
		region:SetShown(flag and true or false)
		region:SetAlpha(alphaOn)
	end
end

function ns.Print(msg)
	print("|cff" .. ns.ACCENT_HEX .. "HealCompass|r: " .. tostring(msg))
end

-- Things that touch protected frames must wait for combat to end.
local queue = {}
function ns.RunOutOfCombat(key, fn)
	if InCombatLockdown() then
		queue[key] = fn
		return false
	end
	fn()
	return true
end

function ns.CancelQueued(key)
	queue[key] = nil
end

------------------------------------------------------------------------
-- Hide Blizzard's own party/raid frames.
-- They are NOT re-parented: those frames belong to Edit Mode, and moving
-- them broke Edit Mode's layout loading (the Cooldown Manager vanished).
-- A secure visibility driver keeps them hidden instead, also in combat.
------------------------------------------------------------------------
local BLIZZ_FRAMES = { "CompactPartyFrame", "CompactRaidFrameContainer", "PartyFrame" }
local blizzHidden = false

function ns.ApplyBlizzardFrames()
	local want = ns.db.hideBlizzard and true or false
	if want == blizzHidden then return end
	ns.RunOutOfCombat("blizz", function()
		for _, name in ipairs(BLIZZ_FRAMES) do
			local f = _G[name]
			if f then
				if want then
					pcall(RegisterStateDriver, f, "visibility", "hide")
				else
					pcall(UnregisterStateDriver, f, "visibility")
				end
			end
		end
		blizzHidden = want
	end)
end

------------------------------------------------------------------------
-- Spec key for per-spec click bindings
------------------------------------------------------------------------
function ns.GetSpecKey()
	local idx = GetSpecialization and GetSpecialization()
	local id = idx and GetSpecializationInfo and GetSpecializationInfo(idx)
	if id and id > 0 then return id end
	local _, class = UnitClass("player")
	return class or "DEFAULT"
end

function ns.GetSpecName()
	local idx = GetSpecialization and GetSpecialization()
	if idx and GetSpecializationInfo then
		local _, name = GetSpecializationInfo(idx)
		if name then return name end
	end
	return UnitClass("player")
end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------
HC:RegisterEvent("ADDON_LOADED")
HC:RegisterEvent("PLAYER_LOGIN")
HC:RegisterEvent("PLAYER_REGEN_ENABLED")
HC:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")

HC:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" and arg1 == ADDON then
		HealCompassDB = HealCompassDB or {}
		HealCompassCharDB = HealCompassCharDB or {}
		HealCompassCharDB.bindings = HealCompassCharDB.bindings or {}
		ns.cdb = HealCompassCharDB
		ns.InitProfiles()
		self:UnregisterEvent("ADDON_LOADED")

	elseif event == "PLAYER_LOGIN" then
		ns.InitFrames()
		ns.ApplyBindings()
		ns.ApplyBlizzardFrames()
		ns.UpdateMinimapButton()
		if ns.db.firstRun then
			ns.db.firstRun = false
			ns.Print(L["Welcome! Type /hc to open the settings."])
		end

	elseif event == "PLAYER_SPECIALIZATION_CHANGED" then
		if arg1 == "player" or arg1 == nil then
			ns.ApplyBindings()
			if ns.RefreshOptions then ns.RefreshOptions() end
		end

	elseif event == "PLAYER_REGEN_ENABLED" then
		for key, fn in pairs(queue) do
			queue[key] = nil
			fn()
		end
	end
end)

------------------------------------------------------------------------
-- Slash commands & addon compartment
------------------------------------------------------------------------
SLASH_HEALCOMPASS1 = "/hc"
SLASH_HEALCOMPASS2 = "/healcompass"
SlashCmdList.HEALCOMPASS = function(msg)
	local raw = strtrim(msg or "")
	msg = strlower(raw)
	if msg == "order" or msg:match("^order ") then
		local arg = strtrim(raw:sub(7))
		if arg == "" then
			ns.Print("/hc order Name1 Name2 ... | /hc order clear  (" .. (ns.db.order or "") .. ")")
		else
			ns.db.order = arg:lower() == "clear" and "" or arg
			ns.dbRaw.groupBy = "CUSTOM"
			ns.dbRaw.raid_groupBy = "CUSTOM"
			ns.RunOutOfCombat("order", ns.UpdateLayout)
			ns.Print(L["Order saved."])
		end
	elseif msg:match("^profile ") then
		local want = strtrim(raw:sub(9)):lower()
		for _, name in ipairs(ns.GetProfileNames()) do
			if name:lower() == want then ns.SetProfile(name) return end
		end
		ns.Print(table.concat(ns.GetProfileNames(), ", "))
	elseif msg == "lock" or msg == "unlock" then
		ns.SetLocked(msg == "lock")
	elseif msg == "auras" then
		ns.DebugAuras()
	elseif msg == "test" then
		ns.ToggleTestMode()
	elseif msg == "reset" then
		ns.RunOutOfCombat("reset", function()
			ns.ResetProfile()
			ns.UpdateLayout()
			ns.ApplyBindings()
			ns.Print(L["Settings reset."])
		end)
	else
		ns.ToggleOptions()
	end
end

function HealCompass_OnCompartmentClick()
	ns.ToggleOptions()
end

function HealCompass_OnCompartmentEnter(_, button)
	GameTooltip:SetOwner(button, "ANCHOR_LEFT")
	GameTooltip:AddLine("|cff" .. ns.ACCENT_HEX .. "HealCompass|r")
	GameTooltip:AddLine(L["Click to open the settings."], 1, 1, 1)
	GameTooltip:Show()
end

function HealCompass_OnCompartmentLeave()
	GameTooltip:Hide()
end
