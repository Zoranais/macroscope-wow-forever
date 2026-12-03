-- Minimap button: left click toggles MacroScope, right click opens the standard macro window.
-- Drag it around the minimap edge; "/ms minimap" hides or shows it. Layout follows LibDBIcon.
local _, ns = ...
local Api, L = ns.Api, ns.L

local ICON = "Interface\\AddOns\\MacroScope\\media\\icon"

local b = CreateFrame("Button", "MacroScopeMinimapButton", Minimap)
b:SetSize(31, 31)
b:SetFrameStrata("MEDIUM")
b:SetFrameLevel(8)
b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
b:RegisterForDrag("LeftButton")
b:SetHighlightTexture(136477) -- Interface\Minimap\UI-Minimap-ZoomButton-Highlight
b:Hide()

local bg = b:CreateTexture(nil, "BACKGROUND")
bg:SetSize(24, 24)
bg:SetTexture(136467) -- Interface\Minimap\UI-Minimap-Background
bg:SetPoint("CENTER")

local icon = b:CreateTexture(nil, "ARTWORK")
icon:SetSize(22, 22)
icon:SetTexture(ICON)
icon:SetPoint("CENTER")

local border = b:CreateTexture(nil, "OVERLAY")
border:SetSize(50, 50)
border:SetTexture(136430) -- Interface\Minimap\MiniMap-TrackingBorder
border:SetPoint("TOPLEFT")

local settings -- MacroScopeDB.minimap = { angle = degrees, hide = bool }

local function place()
    local a = math.rad(settings.angle)
    local r = Minimap:GetWidth() / 2 + 5
    b:ClearAllPoints()
    b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function follow()
    local mx, my = Minimap:GetCenter()
    local scale = Minimap:GetEffectiveScale()
    local cx, cy = GetCursorPosition()
    settings.angle = math.deg(math.atan2(cy / scale - my, cx / scale - mx)) % 360
    place()
end

b:SetScript("OnDragStart", function(self)
    self:LockHighlight()
    self:SetScript("OnUpdate", follow)
    GameTooltip:Hide()
end)
b:SetScript("OnDragStop", function(self)
    self:SetScript("OnUpdate", nil)
    self:UnlockHighlight()
end)

b:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
        if MacroScopeFrame:IsShown() then MacroScopeFrame:Hide() end
        Api.showMacroFrame()
    else
        SlashCmdList.MACROSCOPE("")
    end
end)

b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("MacroScope", 1, 1, 1)
    GameTooltip:AddLine(L.minimapLeft, 1, 0.82, 0)
    GameTooltip:AddLine(L.minimapRight, 1, 0.82, 0)
    GameTooltip:AddLine(L.minimapDrag, 0.6, 0.6, 0.6)
    GameTooltip:Show()
end)
b:SetScript("OnLeave", GameTooltip_Hide)

ns.Minimap = {}

function ns.Minimap.toggle()
    settings.hide = not settings.hide
    b:SetShown(not settings.hide)
    print("|cff00ccffMacroScope:|r " .. (settings.hide and L.minimapHidden or L.minimapShown))
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function()
    MacroScopeDB.minimap = MacroScopeDB.minimap or { angle = 225 }
    settings = MacroScopeDB.minimap
    place()
    b:SetShown(not settings.hide)
end)
