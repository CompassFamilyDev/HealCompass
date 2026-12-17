-- HealCompass - profiles (all settings incl. frame position) + automatic switching
-- Copyright (c) 2026 CompassFamilyDev. All Rights Reserved.

local ADDON, ns = ...
local L = ns.L

ns.DEFAULT_PROFILE = "Default"
ns.CONTEXTS = { "DUNGEON", "RAID", "OTHER" }

-- settings that belong to the account, not to a profile
local GLOBAL_KEYS = { minimapButton = true, minimapAngle = true, firstRun = true, hideBlizzard = true }

local DB, CDB

local function DeepCopy(t)
	local c = {}
	for k, v in pairs(t) do
		c[k] = (type(v) == "table") and DeepCopy(v) or v
	end
	return c
end

-- settings that exist twice: once for party, once for raid ("raid_" + key).
-- "arrange" keys are always separate, "style" keys only when the raid page's
-- "Style like party" switch is off.
ns.RAID_KEYS = { growth = "arrange", groupBy = "arrange", spacing = "style", scale = "style", colorMode = "style",
	texture = "style", namePos = "style", bgAlpha = "style", fontSize = "style" }

local function Prepare(p)
	ns.CopyDefaults(ns.defaults, p)
	for k in pairs(GLOBAL_KEYS) do p[k] = nil end
	-- first start with separate raid settings: raid starts like the party
	for k in pairs(ns.RAID_KEYS) do
		if p["raid_" .. k] == nil then p["raid_" .. k] = p[k] end
	end
	return p
end

local function Fresh()
	return Prepare(DeepCopy(ns.defaults))
end

function ns.InitProfiles()
	DB, CDB = HealCompassDB, HealCompassCharDB
	DB.global = DB.global or {}
	DB.profiles = DB.profiles or {}

	-- migrate 1.x (single profile)
	if DB.profile then
		if not DB.profiles[ns.DEFAULT_PROFILE] then DB.profiles[ns.DEFAULT_PROFILE] = DB.profile end
		for k in pairs(GLOBAL_KEYS) do
			if DB.global[k] == nil then DB.global[k] = DB.profile[k] end
		end
		DB.profile = nil
	end
	for k in pairs(GLOBAL_KEYS) do
		if DB.global[k] == nil then DB.global[k] = ns.defaults[k] end
	end
	DB.profiles[ns.DEFAULT_PROFILE] = DB.profiles[ns.DEFAULT_PROFILE] or {}
	for _, p in pairs(DB.profiles) do Prepare(p) end

	if not (CDB.profile and DB.profiles[CDB.profile]) then CDB.profile = ns.DEFAULT_PROFILE end
	CDB.auto = CDB.auto or {}

	-- ns.dbRaw: the active profile exactly as stored (used by the settings window)
	ns.dbRaw = setmetatable({}, {
		__index = function(_, k)
			if GLOBAL_KEYS[k] then return DB.global[k] end
			return DB.profiles[CDB.profile][k]
		end,
		__newindex = function(_, k, v)
			if GLOBAL_KEYS[k] then DB.global[k] = v else DB.profiles[CDB.profile][k] = v end
		end,
	})
	-- ns.db: what the frames use. While the raid layout is active, the split
	-- keys (ns.RAID_KEYS) return their raid value.
	ns.db = setmetatable({}, {
		__index = function(_, k)
			if GLOBAL_KEYS[k] then return DB.global[k] end
			local prof = DB.profiles[CDB.profile]
			local kind = ns.useRaidStyle and ns.RAID_KEYS[k]
			if kind and (kind == "arrange" or not prof.raidStyleLikeParty) then
				local v = prof["raid_" .. k]
				if v ~= nil then return v end
			end
			return prof[k]
		end,
		__newindex = function(_, k, v)
			if GLOBAL_KEYS[k] then DB.global[k] = v else DB.profiles[CDB.profile][k] = v end
		end,
	})
end

function ns.GetProfileName()
	return CDB.profile
end

function ns.GetProfileNames()
	local list = {}
	for name in pairs(DB.profiles) do
		if name ~= ns.DEFAULT_PROFILE then list[#list + 1] = name end
	end
	table.sort(list, function(a, b) return a:lower() < b:lower() end)
	table.insert(list, 1, ns.DEFAULT_PROFILE)
	return list
end

function ns.ProfileExists(name)
	return name and DB.profiles[name] ~= nil
end

local function Activate(name, silent)
	CDB.profile = name
	if ns.UpdateLayout then ns.UpdateLayout() end
	if ns.ApplyBindings then ns.ApplyBindings() end -- e.g. Clique on/off per profile
	if ns.RefreshOptions then ns.RefreshOptions() end
	if not silent then ns.Print(L["Profile loaded:"] .. " |cffffffff" .. name .. "|r") end
end

local queuedByAuto = false  -- the waiting profile switch came from auto switching
local lastContext

function ns.SetProfile(name, silent)
	if not DB.profiles[name] then return end
	queuedByAuto = false
	if name == CDB.profile then
		ns.CancelQueued("profile") -- drop a switch still waiting for combat to end
		return
	end
	if InCombatLockdown() then ns.Print(L["Profile will load after combat."]) end
	ns.RunOutOfCombat("profile", function()
		if DB.profiles[name] then Activate(name, silent) end
	end)
end

-- saves the current settings (incl. position) under a new name and loads it
function ns.CreateProfile(name)
	name = strtrim(name or "")
	if name == "" then return false end
	if DB.profiles[name] then
		ns.Print(L["A profile with this name already exists."])
		return false
	end
	DB.profiles[name] = Prepare(DeepCopy(DB.profiles[CDB.profile]))
	ns.SetProfile(name)
	return true
end

function ns.DeleteProfile(name)
	if name == ns.DEFAULT_PROFILE or not DB.profiles[name] then return end
	if name == CDB.profile then
		if InCombatLockdown() then return end
		Activate(ns.DEFAULT_PROFILE, true)
	end
	DB.profiles[name] = nil
	for ctx, p in pairs(CDB.auto) do
		if p == name then CDB.auto[ctx] = nil end
	end
	if ns.RefreshOptions then ns.RefreshOptions() end
end

-- resets only the active profile
function ns.ResetProfile()
	DB.profiles[CDB.profile] = Fresh()
end

------------------------------------------------------------------------
-- Automatic switching by content
------------------------------------------------------------------------
function ns.GetAutoProfile(ctx) return CDB.auto[ctx] end

function ns.SetAutoProfile(ctx, name)
	CDB.auto[ctx] = name
	-- only the current content type applies at once, others must not override a manual pick
	if ctx == ns.GetContext() then ns.CheckAutoProfile(true) end
end

function ns.GetContext()
	local _, t = IsInInstance()
	if t == "pvp" or t == "arena" then return "OTHER" end
	-- a raid group counts as raid everywhere, also when the leader converts
	-- the party to a raid inside a dungeon or in the open world
	if t == "raid" or IsInRaid() then return "RAID" end
	if t == "party" or t == "scenario" then return "DUNGEON" end
	return "OTHER"
end

-- Switches only when the content type changes, so a profile picked by hand
-- stays active while people join, leave or change roles.
function ns.CheckAutoProfile(force)
	if not ns.header then return end
	local context = ns.GetContext()
	if context == lastContext and not force then return end
	lastContext = context
	if queuedByAuto then
		ns.CancelQueued("profile")
		queuedByAuto = false
	end
	local target = CDB.auto[context]
	if target and DB.profiles[target] then
		ns.SetProfile(target)
		queuedByAuto = InCombatLockdown() and target ~= CDB.profile
	end
end

local pending = false
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
ev:SetScript("OnEvent", function()
	if pending then return end
	pending = true
	C_Timer.After(0.5, function()
		pending = false
		ns.CheckAutoProfile()
	end)
end)
