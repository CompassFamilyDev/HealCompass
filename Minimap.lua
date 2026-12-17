-- HealCompass - minimap button (no library needed)
-- Copyright (c) 2026 CompassFamilyDev. All Rights Reserved.

local ADDON, ns = ...
local L = ns.L

local button
local RADIUS_PAD = 10

local function UpdatePosition()
	local angle = math.rad(ns.db.minimapAngle or 215)
	local r = (Minimap:GetWidth() / 2) + RADIUS_PAD
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function OnDragUpdate()
	local mx, my = Minimap:GetCenter()
	local scale = Minimap:GetEffectiveScale()
	local cx, cy = GetCursorPosition()
	cx, cy = cx / scale, cy / scale
	ns.db.minimapAngle = math.deg(math.atan2(cy - my, cx - mx)) % 360
	UpdatePosition()
end

local function Create()
	button = CreateFrame("Button", "HealCompassMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture(136477) -- Interface\Minimap\UI-Minimap-ZoomButton-Highlight

	local bg = button:CreateTexture(nil, "BACKGROUND")
	bg:SetSize(20, 20)
	bg:SetPoint("CENTER")
	bg:SetTexture(136467) -- Interface\Minimap\UI-Minimap-Background

	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetSize(20, 20)
	icon:SetPoint("CENTER")
	icon:SetTexture("Interface\\AddOns\\HealCompass\\Media\\Icon")

	local border = button:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")
	border:SetTexture(136430) -- Interface\Minimap\MiniMap-TrackingBorder

	button:SetScript("OnClick", function(_, mouse)
		if mouse == "RightButton" then
			ns.ToggleTestMode()
		else
			ns.ToggleOptions()
		end
	end)
	button:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", OnDragUpdate) end)
	button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine("|cff" .. ns.ACCENT_HEX .. "Heal|rCompass")
		GameTooltip:AddLine(L["Left-click: settings"], 1, 1, 1)
		GameTooltip:AddLine(L["Right-click: preview"], 1, 1, 1)
		GameTooltip:AddLine(L["Drag: move this button"], 0.6, 0.6, 0.6)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	UpdatePosition()
end

function ns.UpdateMinimapButton()
	if not ns.db then return end
	if ns.db.minimapButton then
		if not button then Create() end
		UpdatePosition()
		button:Show()
	elseif button then
		button:Hide()
	end
end
