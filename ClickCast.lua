-- HealCompass - click-casting (per specialization)
-- Copyright (c) 2026 CompassFamilyDev. All Rights Reserved.

local ADDON, ns = ...
local L = ns.L

ns.MODIFIERS = { "", "shift", "ctrl", "alt" }
ns.MOUSEBUTTONS = { 1, 2, 3, 4, 5, "wheelup", "wheeldown" }
ns.WHEEL_KEYS = { wheelup = "MOUSEWHEELUP", wheeldown = "MOUSEWHEELDOWN" }

-- attribute suffix: 1..5 for mouse buttons, "-wheelup" for virtual wheel clicks
local function Suffix(btn)
	if type(btn) == "number" then return tostring(btn) end
	return "-" .. btn
end

-- override binding key for a modifier + wheel direction, e.g. SHIFT-MOUSEWHEELUP
function ns.WheelBindingKey(mod, btn)
	local key = ns.WHEEL_KEYS[btn]
	if not key then return nil end
	if mod == "" then return key end
	return mod:upper() .. "-" .. key
end

function ns.BindingKey(mod, btn)
	if mod == "" then return tostring(btn) end
	return mod .. "-" .. btn
end

------------------------------------------------------------------------
-- Spell helpers
------------------------------------------------------------------------
function ns.GetSpellNameSafe(id)
	if not id then return nil end
	if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
	return GetSpellInfo and (GetSpellInfo(id))
end

function ns.GetSpellIconSafe(id)
	if not id then return nil end
	if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
	return GetSpellTexture and GetSpellTexture(id)
end

local function Knows(id)
	local ok, known = pcall(function()
		if C_SpellBook and C_SpellBook.IsSpellKnown then
			if C_SpellBook.IsSpellKnown(id) then return true end
		end
		return IsPlayerSpell and IsPlayerSpell(id)
	end)
	return ok and known
end

------------------------------------------------------------------------
-- Sensible defaults: the first spell of each list the character knows
------------------------------------------------------------------------
local CANDIDATES = {
	-- main heal
	["1"] = { 2061, 8936, 19750, 8004, 116670, 361469 },
	-- second heal / HoT / shield
	["2"] = { 139, 17, 774, 20473, 61295, 115151, 366155 },
	-- dispel
	["3"] = { 527, 88423, 4987, 77130, 115450, 360823, 213634, 2782, 213644, 51886, 218164, 365585, 475 },
	-- external defensive
	["ctrl-1"] = { 33206, 47788, 102342, 6940, 116849, 357170 },
	-- extra helpful spell
	["ctrl-2"] = { 33763, 974, 124682, 1044, 355913 },
}

function ns.BuildDefaultBindings()
	local b = {
		["shift-1"] = { type = "target" },
		["shift-2"] = { type = "menu" },
	}
	local any = false
	for key, list in pairs(CANDIDATES) do
		for _, id in ipairs(list) do
			if Knows(id) then
				b[key] = { type = "spell", spellID = id }
				any = true
				break
			end
		end
	end
	if not any then
		-- not a healer: plain target / menu like Blizzard
		b = { ["1"] = { type = "target" }, ["2"] = { type = "menu" } }
	end
	return b
end

-- The unit menu (promote to leader, invite, ...) on a right click.
-- AUTO: plain right click, unless a spell or macro sits there - then Shift + right click.
local MENU_MOD = { NONE = "", SHIFT = "shift", CTRL = "ctrl", ALT = "alt" }

function ns.MenuModifier(bindings)
	local key = ns.db.menuKey or "AUTO"
	if key == "OFF" then return nil end
	if key == "AUTO" then
		local plain = bindings["2"]
		if plain and (plain.type == "spell" or plain.type == "macro") then return "shift" end
		return ""
	end
	return MENU_MOD[key]
end

-- the binding that really applies (menu choice wins over a stored binding)
function ns.EffectiveBinding(mod, btn, bindings)
	bindings = bindings or ns.GetBindings()
	if btn == 2 and mod == ns.MenuModifier(bindings) then return { type = "menu" } end
	return bindings[ns.BindingKey(mod, btn)]
end

-- Open the unit menu (leader, invite, ...) for a unit button. Called from PostClick.
function ns.OpenUnitMenu(btn)
	local unit = btn:GetAttribute("unit") or btn.unit
	if not unit or not UnitExists(unit) then return end
	local which
	if UnitIsUnit(unit, "player") then which = "SELF"
	elseif UnitInRaid(unit) then which = "RAID_PLAYER"
	elseif UnitInParty(unit) then which = "PARTY"
	else which = "PLAYER" end
	local name, server = UnitName(unit)
	local ok = false
	if UnitPopup_OpenMenu then
		ok = pcall(UnitPopup_OpenMenu, which, {
			unit = unit, name = name, server = server, which = which,
			guid = UnitGUID(unit), isRaidPlayer = UnitInRaid(unit) and true or nil,
			isPlayer = UnitIsPlayer(unit), frame = btn,
		})
	end
	if not ok and FriendsDropDown and ToggleDropDownMenu then
		FriendsDropDown.displayMode = "MENU"
		FriendsDropDown.initialize = function() UnitPopup_ShowMenu(FriendsDropDown, which, unit, name) end
		pcall(ToggleDropDownMenu, 1, nil, FriendsDropDown, "cursor")
	end
end

-- called after every click on a unit button
function ns.HandleMenuClick(btn, mouseButton)
	local n = tonumber((tostring(mouseButton):match("Button(%d)")))
	if mouseButton == "LeftButton" then n = 1 elseif mouseButton == "RightButton" then n = 2 elseif mouseButton == "MiddleButton" then n = 3 end
	if not n then return end
	local mod = ""
	if IsShiftKeyDown() then mod = "shift" elseif IsControlKeyDown() then mod = "ctrl" elseif IsAltKeyDown() then mod = "alt" end
	if ns.db.clique and ClickCastFrames then return end
	local b = ns.EffectiveBinding(mod, n)
	if b and b.type == "menu" then ns.OpenUnitMenu(btn) end
end

function ns.GetBindings()
	local key = ns.GetSpecKey()
	local all = ns.cdb.bindings
	if not all[key] then
		all[key] = ns.BuildDefaultBindings()
	end
	return all[key]
end

function ns.SetBinding(mod, btn, binding)
	ns.GetBindings()[ns.BindingKey(mod, btn)] = binding
	ns.ApplyBindings()
end

function ns.ResetBindings()
	ns.cdb.bindings[ns.GetSpecKey()] = ns.BuildDefaultBindings()
	ns.ApplyBindings()
end

------------------------------------------------------------------------
-- Binding -> secure attributes
------------------------------------------------------------------------
-- Returns a list of { attributeName, value } (value may be nil = clear)
function ns.BuildAttributeList()
	local list = {}
	local bindings = ns.GetBindings()
	local useOwn = not (ns.db.clique and ClickCastFrames)
	for _, mod in ipairs(ns.MODIFIERS) do
		local prefix = (mod == "") and "" or (mod .. "-")
		for _, btn in ipairs(ns.MOUSEBUTTONS) do
			local b = useOwn and ns.EffectiveBinding(mod, btn, bindings) or nil
			local sfx = Suffix(btn)
			local tAttr, tVal = prefix .. "type" .. sfx, nil
			local sAttr, sVal = prefix .. "spell" .. sfx, nil
			local mAttr, mVal = prefix .. "macrotext" .. sfx, nil
			if b then
				if b.type == "target" then
					tVal = "target"
				elseif b.type == "focus" then
					tVal = "focus"
				elseif b.type == "menu" then
					-- no secure action: the unit menu is opened in PostClick (ns.OpenUnitMenu),
					-- which also works with modifiers where "togglemenu" did nothing
					tVal = nil
				elseif b.type == "spell" then
					local name = ns.GetSpellNameSafe(b.spellID)
					if name then tVal, sVal = "spell", name end
				elseif b.type == "macro" and b.text and b.text ~= "" then
					tVal, mVal = "macro", b.text
				end
			end
			local wheelKey = ns.WheelBindingKey(mod, btn)
			if wheelKey then
				list[#list + 1] = { "hc-bind-" .. wheelKey, tVal and true or nil }
			end
			list[#list + 1] = { tAttr, tVal }
			list[#list + 1] = { sAttr, sVal }
			list[#list + 1] = { mAttr, mVal }
		end
	end
	return list
end

-- Restricted snippet (runs for buttons the header creates in combat too)
function ns.BuildAttributeSnippet()
	local out = {}
	for _, pair in ipairs(ns.BuildAttributeList()) do
		if pair[2] == nil then
			out[#out + 1] = ("self:SetAttribute(%q, nil)"):format(pair[1])
		elseif type(pair[2]) == "boolean" then
			out[#out + 1] = ("self:SetAttribute(%q, %s)"):format(pair[1], tostring(pair[2]))
		else
			out[#out + 1] = ("self:SetAttribute(%q, %q)"):format(pair[1], pair[2])
		end
	end
	return table.concat(out, "\n")
end

function ns.ApplyAttributesTo(button, list)
	list = list or ns.BuildAttributeList()
	for _, pair in ipairs(list) do
		button:SetAttribute(pair[1], pair[2])
	end
	if ClickCastFrames then
		ClickCastFrames[button] = ns.db.clique and true or nil
	end
end

function ns.ApplyBindings()
	if not ns.db then return end
	ns.RunOutOfCombat("bindings", function()
		local list = ns.BuildAttributeList()
		if ns.ForEachUnitButton then
			ns.ForEachUnitButton(function(button) ns.ApplyAttributesTo(button, list) end)
		end
		if ns.UpdateHeaderConfig then ns.UpdateHeaderConfig() end
	end)
end

------------------------------------------------------------------------
-- Text for a binding (used by the options and the hover tooltip)
------------------------------------------------------------------------
function ns.DescribeBinding(b)
	if not b then return nil end
	if b.type == "target" then return L["Target"], 132212 end
	if b.type == "focus" then return L["Focus"], 132212 end
	if b.type == "menu" then return L["Menu"], 134400 end
	if b.type == "macro" then return L["Macro"], 136377 end
	if b.type == "spell" then
		return ns.GetSpellNameSafe(b.spellID) or ("#" .. tostring(b.spellID)), ns.GetSpellIconSafe(b.spellID)
	end
end

ns.BUTTON_NAMES = {
	[1] = L["Left"], [2] = L["Right"], [3] = L["Middle"], [4] = L["Button 4"], [5] = L["Button 5"],
	wheelup = L["Wheel up"], wheeldown = L["Wheel down"],
}
ns.MOD_NAMES = {
	[""] = L["Click"], shift = SHIFT_KEY_TEXT or "Shift", ctrl = CTRL_KEY_TEXT or "Ctrl", alt = ALT_KEY_TEXT or "Alt",
}
