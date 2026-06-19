local api = require("api")

local crosshair = {
    name = "TrackedTargetMarker",
    version = "5.0",
    author = "Kraken & Cydaphex",
    desc = "Overhead markers for the targets you track and the targets they're targeting."
}

-- Game UI frames
local watchFrame

-- Overhead markers
local watchMarkerCanvas, watchMarkerArrow
local targetMarkerCanvas, targetMarkerArrow
local prevWatchPos = ""
local prevTargetPos = ""
local ttmUpdateFrame  -- widget that drives the per-frame OnUpdate loop

-- Settings panel (opened from the ESC menu's "Addon Options" list)
local settingsPanel
local settingsOpen = false

-- Settings persistence
local SETTINGS_ID = "TrackedTargetMarker"

local SYMBOL_PRESETS = { "▼", "●", "◆", "★", "♥", "×", "◎", "▲", "○", "■" }

local COLOR_PRESETS = {
    {name = "Red",     r = 1,   g = 0,   b = 0},
    {name = "Green",   r = 0,   g = 1,   b = 0},
    {name = "Blue",    r = 0.3, g = 0.5, b = 1},
    {name = "Yellow",  r = 1,   g = 1,   b = 0},
    {name = "White",   r = 1,   g = 1,   b = 1},
    {name = "Cyan",    r = 0,   g = 1,   b = 1},
    {name = "Magenta", r = 1,   g = 0,   b = 1},
    {name = "Orange",  r = 1,   g = 0.5, b = 0},
}

local defaultSettings = {
    showWatchMarker = true,
    showTargetMarker = true,
    watchColorIdx = 2,
    watchSymbolIdx = 1,
    targetColorIdx = 1,
    targetSymbolIdx = 1,
    watchSize = 30,
    targetSize = 30,
    watchOffset = 75,
    targetOffset = 75,
}

local settings = {}

local uiRefs = {}

-- ============================================================================
--  HELPERS
-- ============================================================================

local function CreateBackdrop(parent, r, g, b, a)
    local bg = parent:CreateColorDrawable(r or 0, g or 0, b or 0, a or 1, "background")
    bg:AddAnchor("TOPLEFT", parent, 0, 0)
    bg:AddAnchor("BOTTOMRIGHT", parent, 0, 0)
    return bg
end

local function CreateBorder(parent, r, g, b, a)
    local t = parent:CreateColorDrawable(r, g, b, a, "overlay")
    t:AddAnchor("TOPLEFT", parent, 0, 0)
    t:AddAnchor("TOPRIGHT", parent, 0, 1)
    local bo = parent:CreateColorDrawable(r, g, b, a, "overlay")
    bo:AddAnchor("BOTTOMLEFT", parent, 0, 0)
    bo:AddAnchor("BOTTOMRIGHT", parent, 0, 1)
    local l = parent:CreateColorDrawable(r, g, b, a, "overlay")
    l:AddAnchor("TOPLEFT", parent, 0, 0)
    l:AddAnchor("BOTTOMLEFT", parent, 1, 0)
    local ri = parent:CreateColorDrawable(r, g, b, a, "overlay")
    ri:AddAnchor("TOPRIGHT", parent, 0, 0)
    ri:AddAnchor("BOTTOMRIGHT", parent, -1, 0)
end

-- Forces buttons to ignore the default white hover/click highlight
local function SetSolidTextColor(btn, r, g, b, a)
    if not btn then return end
    r = r or 1; g = g or 1; b = b or 1; a = a or 1
    if btn.SetTextColor then btn:SetTextColor(r, g, b, a) end
    if btn.SetHighlightTextColor then btn:SetHighlightTextColor(r, g, b, a) end
    if btn.SetPushedTextColor then btn:SetPushedTextColor(r, g, b, a) end
end

local function MakeDraggable(handle, window, onStop)
    handle:EnableDrag(true)
    handle:SetHandler("OnDragStart", function(self)
        window:StartMoving()
        api.Cursor:ClearCursor()
        if CURSOR_PATH and CURSOR_PATH.MOVE then
            api.Cursor:SetCursorImage(CURSOR_PATH.MOVE, 0, 0)
        end
    end)
    handle:SetHandler("OnDragStop", function(self)
        window:StopMovingOrSizing()
        api.Cursor:ClearCursor()
        if onStop then onStop() end
    end)
end

local function SaveSettings()
    api.SaveSettings()
end

local function LoadSettings()
    local saved = api.GetSettings(SETTINGS_ID) or {}
    for k, v in pairs(defaultSettings) do
        if saved[k] == nil then saved[k] = v end
    end
    settings = saved
end

local function GetColor(idx)
    return COLOR_PRESETS[idx] or COLOR_PRESETS[1]
end

local function GetSymbol(idx)
    return SYMBOL_PRESETS[idx] or SYMBOL_PRESETS[1]
end

local function ApplyMarkerStyles()
    if watchMarkerArrow then
        watchMarkerArrow:SetText(GetSymbol(settings.watchSymbolIdx))
        local c = GetColor(settings.watchColorIdx)
        watchMarkerArrow.style:SetFontSize(settings.watchSize)
        watchMarkerArrow.style:SetColor(c.r, c.g, c.b, 1)
    end
    if targetMarkerArrow then
        targetMarkerArrow:SetText(GetSymbol(settings.targetSymbolIdx))
        local c = GetColor(settings.targetColorIdx)
        targetMarkerArrow.style:SetFontSize(settings.targetSize)
        targetMarkerArrow.style:SetColor(c.r, c.g, c.b, 1)
    end
end

local function RefreshSettingsUI()
    if not settingsPanel then return end

    if uiRefs["wShow"] then 
        uiRefs["wShow"]:SetText(settings.showWatchMarker and "ON" or "OFF")
        SetSolidTextColor(uiRefs["wShow"], 1, 1, 1, 1)
    end

    if uiRefs["wCol"] then
        local c = GetColor(settings.watchColorIdx)
        uiRefs["wCol"]:SetText(c.name)
        SetSolidTextColor(uiRefs["wCol"], c.r, c.g, c.b, 1)
    end

    if uiRefs["wSym"] then
        uiRefs["wSym"]:SetText(GetSymbol(settings.watchSymbolIdx))
        SetSolidTextColor(uiRefs["wSym"], 1, 1, 1, 1)
    end
    if uiRefs["wSzV"] then uiRefs["wSzV"]:SetText(tostring(settings.watchSize)) end
    if uiRefs["wOfV"] then uiRefs["wOfV"]:SetText(tostring(settings.watchOffset)) end

    if uiRefs["tShow"] then 
        uiRefs["tShow"]:SetText(settings.showTargetMarker and "ON" or "OFF")
        SetSolidTextColor(uiRefs["tShow"], 1, 1, 1, 1)
    end

    if uiRefs["tCol"] then
        local c = GetColor(settings.targetColorIdx)
        uiRefs["tCol"]:SetText(c.name)
        SetSolidTextColor(uiRefs["tCol"], c.r, c.g, c.b, 1)
    end

    if uiRefs["tSym"] then
        uiRefs["tSym"]:SetText(GetSymbol(settings.targetSymbolIdx))
        SetSolidTextColor(uiRefs["tSym"], 1, 1, 1, 1)
    end
    if uiRefs["tSzV"] then uiRefs["tSzV"]:SetText(tostring(settings.targetSize)) end
    if uiRefs["tOfV"] then uiRefs["tOfV"]:SetText(tostring(settings.targetOffset)) end
end

-- ============================================================================
--  ON UPDATE
-- ============================================================================

-- The 2026-06-18 API lockdown can make GetUnitScreenPosition() THROW (not just
-- return nil) on now-restricted tokens like the watchtarget chain. Route every
-- position read through this wrapper so a throw degrades to "no position this
-- frame" (the marker hides, the loop survives) instead of killing the loop.
local function SafeScreenPos(token)
    local ok, x, y, z = pcall(function() return api.Unit:GetUnitScreenPosition(token) end)
    if ok then return x, y, z end
    return nil
end

local function RunMarkers(dt)
    -- Markers logic
    if settings.showWatchMarker and watchMarkerCanvas then
        if watchFrame and watchFrame:IsVisible() then
            local x, y, z = SafeScreenPos("watchtarget")
            if x and y and x ~= 0 then
                local pos = x .. "," .. y .. "," .. z
                if pos ~= prevWatchPos then
                    watchMarkerCanvas:RemoveAllAnchors()
                    watchMarkerCanvas:AddAnchor("BOTTOM", "UIParent", "TOPLEFT", x, y - settings.watchOffset)
                    prevWatchPos = pos
                end
                watchMarkerCanvas:Show(true)
            else
                watchMarkerCanvas:Show(false)
                prevWatchPos = ""
            end
        else
            watchMarkerCanvas:Show(false)
            prevWatchPos = ""
        end
    elseif watchMarkerCanvas then
        watchMarkerCanvas:Show(false)
        prevWatchPos = ""
    end

    if settings.showTargetMarker and targetMarkerCanvas then
        local shown = false
        if watchFrame and watchFrame:IsVisible() then
            -- The watched unit's target. The 2026-06-18 API lockdown blocks
            -- GetUnitId() resolution on watchtarget chains, so the old id-based
            -- validity gate always failed and this marker stopped drawing. But
            -- GetUnitScreenPosition() on the chain tokens STILL works, so drive
            -- the marker straight off the screen position instead.
            local x, y, z = SafeScreenPos("watchtargettarget")
            if not x or x == 0 then
                x, y, z = SafeScreenPos("watchtarget_target")
            end
            if x and y and x ~= 0 then
                -- Skip when the chain collapses onto the watched unit itself
                -- (no target / self-target) — the position matches the watch
                -- marker and would just stack on top of it. We can't compare
                -- ids anymore, so compare screen positions: distinct units
                -- differ in depth (z); the same unit reads identically.
                local wx, wy, wz = SafeScreenPos("watchtarget")
                local sameUnit = wx and math.abs(x - wx) < 2 and math.abs(y - wy) < 2
                    and math.abs((z or 0) - (wz or 0)) < 0.5
                if not sameUnit then
                    local pos = x .. "," .. y .. "," .. z
                    if pos ~= prevTargetPos then
                        targetMarkerCanvas:RemoveAllAnchors()
                        targetMarkerCanvas:AddAnchor("BOTTOM", "UIParent", "TOPLEFT", x, y - settings.targetOffset)
                        prevTargetPos = pos
                    end
                    shown = true
                end
            end
        end
        if shown then targetMarkerCanvas:Show(true) else targetMarkerCanvas:Show(false); prevTargetPos = "" end
    elseif targetMarkerCanvas then
        targetMarkerCanvas:Show(false)
        prevTargetPos = ""
    end
end

-- Guarded entry point: if anything in RunMarkers throws (e.g. a restricted API
-- on a now-blocked token), the pcall keeps the per-frame handler alive instead
-- of letting one bad frame kill the loop and freeze the markers.
local function OnUpdate(self, dt)
    pcall(RunMarkers, dt)
end

-- Register this addon in the ESC menu's shared "Addon Options" list. This is a
-- community convention ("michaelClient"): the first addon to load builds the
-- panel on the system config frame, the rest append their button. Mirrored from
-- iykyk verbatim so TrackedTargetMarker shows up in the same list. Clicking the
-- entry runs openFn (which toggles the settings panel).
local function CreateEscMenuLauncher(openFn)
    local ok, configMenu = pcall(function() return ADDON:GetContent(UIC.SYSTEM_CONFIG_FRAME) end)
    if not ok or not configMenu then return end

    if configMenu.michaelClient == nil then
        local mc = configMenu:CreateChildWidget("label", "michaelClient", 0, true)
        mc:AddAnchor("TOPLEFT", configMenu, -110, 5)
        mc:SetExtent(110, 28)
        mc:SetText("Addon Options")
        configMenu.michaelClient = mc
        configMenu.michaelClient.addons = {}
        mc.bg = mc:CreateNinePartDrawable("ui/common/tab_list.dds", "background")
        mc.bg:SetTextureInfo("bg_quest")
        mc.bg:SetColor(0, 0, 0, 0.5)
        mc.bg:AddAnchor("TOPLEFT", mc, 0, 0)
        mc.bg:AddAnchor("BOTTOMRIGHT", mc, 0, 0)
        mc.addonCount = 0
        function configMenu.michaelClient:AddAddon(title, callback)
            self.addonCount = self.addonCount + 1
            if not self.addons[title] then
                local btn = self:CreateChildWidget("button", title, 0, true)
                btn:SetText(title)
                btn:AddAnchor("TOPLEFT", self, 5, self.addonCount * 30)
                btn:SetExtent(100, 28)
                btn:SetHandler("OnClick", function() callback() end)
                btn.bg = btn:CreateNinePartDrawable("ui/common/tab_list.dds", "background")
                btn.bg:SetTextureInfo("bg_quest")
                btn.bg:SetColor(0, 0, 0, 0.5)
                btn.bg:AddAnchor("TOPLEFT", btn, 0, 0)
                btn.bg:AddAnchor("BOTTOMRIGHT", btn, 0, 0)
                self.addons[title] = btn
            end
            self.bg:SetExtent(self.bg:GetWidth(), self.addonCount * 30)
            self.bg:RemoveAllAnchors()
            self.bg:AddAnchor("TOPLEFT", self, 0, 0)
            self.bg:AddAnchor("BOTTOMRIGHT", self, 0, self.addonCount * 30 + 10)
        end
    end

    configMenu.michaelClient:AddAddon("Track Target", openFn)
end

-- ============================================================================
--  SETTINGS PANEL (Grid Aligned & Hover Fixed)
-- ============================================================================

local function CreateSettingsPanel()
    local PW, PH = 300, 400
    settingsPanel = api.Interface:CreateEmptyWindow("trackTargetSettings")
    settingsPanel:SetExtent(PW, PH)
    settingsPanel:AddAnchor("CENTER", "UIParent", "CENTER", 0, 0)
    settingsPanel:Show(false)

    CreateBackdrop(settingsPanel, 0.05, 0.05, 0.05, 0.95)
    CreateBorder(settingsPanel, 0.35, 0.35, 0.35, 1)

    local titleBar = settingsPanel:CreateChildWidget("emptywidget", "ttTBar", 0, true)
    titleBar:AddAnchor("TOPLEFT", settingsPanel, 0, 0)
    titleBar:AddAnchor("TOPRIGHT", settingsPanel, 0, 0)
    titleBar:SetHeight(26)
    local tbBg = titleBar:CreateColorDrawable(0.15, 0.15, 0.15, 1, "background")
    tbBg:AddAnchor("TOPLEFT", titleBar, 0, 0)
    tbBg:AddAnchor("BOTTOMRIGHT", titleBar, 0, 0)
    MakeDraggable(titleBar, settingsPanel)

    local title = titleBar:CreateChildWidget("label", "ttTL", 0, true)
    title:SetText("TrackedTargetMarker Settings")
    title:AddAnchor("CENTER", titleBar, 0, 0)
    if title.style then title.style:SetFontSize(13); title.style:SetColor(1, 0.85, 0, 1) end

    local closeBtn = settingsPanel:CreateChildWidget("button", "ttX", 0, true)
    closeBtn:SetText("X"); closeBtn:SetExtent(26, 22)
    closeBtn:AddAnchor("TOPRIGHT", settingsPanel, -2, 2)
    SetSolidTextColor(closeBtn, 0.7, 0.7, 0.7, 1)
    closeBtn:SetHandler("OnClick", function() settingsPanel:Show(false); settingsOpen = false end)

    -- GRID SYSTEM: X-coordinate for the left edge of buttons
    local CX = 140 

    -- ==================================
    -- Section 1: Tracked Player
    -- ==================================
    local y = 35
    local s1 = settingsPanel:CreateChildWidget("label", "s1t", 0, true)
    s1:SetText("Tracked Player Marker"); s1:AddAnchor("TOP", settingsPanel, 0, y)
    if s1.style then s1.style:SetFontSize(13); s1.style:SetColor(0.5, 1, 0.5, 1); s1.style:SetAlign(ALIGN_CENTER) end

    -- Show
    y = y + 26
    uiRefs["wShow"] = settingsPanel:CreateChildWidget("button", "wSh", 0, true)
    uiRefs["wShow"]:SetExtent(80, 22)
    uiRefs["wShow"]:AddAnchor("TOPLEFT", settingsPanel, CX, y)
    uiRefs["wShow"]:SetHandler("OnClick", function() settings.showWatchMarker = not settings.showWatchMarker; RefreshSettingsUI(); SaveSettings() end)

    local wShowL = settingsPanel:CreateChildWidget("label", "wSL", 0, true)
    wShowL:SetText("Show:")
    wShowL:AddAnchor("RIGHT", settingsPanel, "TOPLEFT", CX - 10, y + 11)
    if wShowL.style then wShowL.style:SetColor(0.7, 0.7, 0.7, 1) end

    -- Color
    y = y + 26
    uiRefs["wCol"] = settingsPanel:CreateChildWidget("button", "wCo", 0, true)
    uiRefs["wCol"]:SetExtent(80, 22)
    uiRefs["wCol"]:AddAnchor("TOPLEFT", settingsPanel, CX, y)
    uiRefs["wCol"]:SetHandler("OnClick", function() settings.watchColorIdx = (settings.watchColorIdx % #COLOR_PRESETS) + 1; ApplyMarkerStyles(); RefreshSettingsUI(); SaveSettings() end)

    local wColL = settingsPanel:CreateChildWidget("label", "wCL", 0, true)
    wColL:SetText("Color:")
    wColL:AddAnchor("RIGHT", settingsPanel, "TOPLEFT", CX - 10, y + 11)
    if wColL.style then wColL.style:SetColor(0.7, 0.7, 0.7, 1) end

    -- Icon
    y = y + 26
    uiRefs["wSym"] = settingsPanel:CreateChildWidget("button", "wSy", 0, true)
    uiRefs["wSym"]:SetExtent(80, 22)
    uiRefs["wSym"]:AddAnchor("TOPLEFT", settingsPanel, CX, y)
    uiRefs["wSym"]:SetHandler("OnClick", function()
        settings.watchSymbolIdx = (settings.watchSymbolIdx % #SYMBOL_PRESETS) + 1
        ApplyMarkerStyles(); RefreshSettingsUI(); SaveSettings()
    end)

    local wSymL = settingsPanel:CreateChildWidget("label", "wSyL", 0, true)
    wSymL:SetText("Icon:")
    wSymL:AddAnchor("RIGHT", settingsPanel, "TOPLEFT", CX - 10, y + 11)
    if wSymL.style then wSymL.style:SetColor(0.7, 0.7, 0.7, 1) end

    -- Size
    y = y + 26
    local wSzDn = settingsPanel:CreateChildWidget("button", "wZD", 0, true)
    wSzDn:SetText("-"); wSzDn:SetExtent(22, 22)
    wSzDn:AddAnchor("TOPLEFT", settingsPanel, CX, y)
    SetSolidTextColor(wSzDn, 1, 1, 1, 1)
    wSzDn:SetHandler("OnClick", function() settings.watchSize = math.max(12, settings.watchSize - 4); ApplyMarkerStyles(); RefreshSettingsUI(); SaveSettings() end)

    uiRefs["wSzV"] = settingsPanel:CreateChildWidget("label", "wZV", 0, true)
    uiRefs["wSzV"]:SetExtent(36, 22)
    uiRefs["wSzV"]:AddAnchor("LEFT", wSzDn, "RIGHT", 0, 0)
    if uiRefs["wSzV"].style then uiRefs["wSzV"].style:SetAlign(ALIGN_CENTER) end

    local wSzUp = settingsPanel:CreateChildWidget("button", "wZU", 0, true)
    wSzUp:SetText("+"); wSzUp:SetExtent(22, 22)
    wSzUp:AddAnchor("LEFT", uiRefs["wSzV"], "RIGHT", 0, 0)
    SetSolidTextColor(wSzUp, 1, 1, 1, 1)
    wSzUp:SetHandler("OnClick", function() settings.watchSize = math.min(120, settings.watchSize + 4); ApplyMarkerStyles(); RefreshSettingsUI(); SaveSettings() end)

    local wSzL = settingsPanel:CreateChildWidget("label", "wZL", 0, true)
    wSzL:SetText("Size:")
    wSzL:AddAnchor("RIGHT", settingsPanel, "TOPLEFT", CX - 10, y + 11)
    if wSzL.style then wSzL.style:SetColor(0.7, 0.7, 0.7, 1) end

    -- Offset
    y = y + 26
    local wOfDn = settingsPanel:CreateChildWidget("button", "wOD", 0, true)
    wOfDn:SetText("-"); wOfDn:SetExtent(22, 22)
    wOfDn:AddAnchor("TOPLEFT", settingsPanel, CX, y)
    SetSolidTextColor(wOfDn, 1, 1, 1, 1)
    wOfDn:SetHandler("OnClick", function() settings.watchOffset = math.max(0, settings.watchOffset - 10); prevWatchPos = ""; RefreshSettingsUI(); SaveSettings() end)

    uiRefs["wOfV"] = settingsPanel:CreateChildWidget("label", "wOV", 0, true)
    uiRefs["wOfV"]:SetExtent(36, 22)
    uiRefs["wOfV"]:AddAnchor("LEFT", wOfDn, "RIGHT", 0, 0)
    if uiRefs["wOfV"].style then uiRefs["wOfV"].style:SetAlign(ALIGN_CENTER) end

    local wOfUp = settingsPanel:CreateChildWidget("button", "wOU", 0, true)
    wOfUp:SetText("+"); wOfUp:SetExtent(22, 22)
    wOfUp:AddAnchor("LEFT", uiRefs["wOfV"], "RIGHT", 0, 0)
    SetSolidTextColor(wOfUp, 1, 1, 1, 1)
    wOfUp:SetHandler("OnClick", function() settings.watchOffset = settings.watchOffset + 10; prevWatchPos = ""; RefreshSettingsUI(); SaveSettings() end)

    local wOfL = settingsPanel:CreateChildWidget("label", "wOL", 0, true)
    wOfL:SetText("Offset:")
    wOfL:AddAnchor("RIGHT", settingsPanel, "TOPLEFT", CX - 10, y + 11)
    if wOfL.style then wOfL.style:SetColor(0.7, 0.7, 0.7, 1) end

    -- ==================================
    -- Section 2: Target's Target
    -- ==================================
    y = y + 36
    local s2 = settingsPanel:CreateChildWidget("label", "s2t", 0, true)
    s2:SetText("Target's Target Marker"); s2:AddAnchor("TOP", settingsPanel, 0, y)
    if s2.style then s2.style:SetFontSize(13); s2.style:SetColor(1, 0.5, 0.5, 1); s2.style:SetAlign(ALIGN_CENTER) end

    -- Show
    y = y + 26
    uiRefs["tShow"] = settingsPanel:CreateChildWidget("button", "tSh", 0, true)
    uiRefs["tShow"]:SetExtent(80, 22)
    uiRefs["tShow"]:AddAnchor("TOPLEFT", settingsPanel, CX, y)
    uiRefs["tShow"]:SetHandler("OnClick", function() settings.showTargetMarker = not settings.showTargetMarker; RefreshSettingsUI(); SaveSettings() end)

    local tShowL = settingsPanel:CreateChildWidget("label", "tSL", 0, true)
    tShowL:SetText("Show:")
    tShowL:AddAnchor("RIGHT", settingsPanel, "TOPLEFT", CX - 10, y + 11)
    if tShowL.style then tShowL.style:SetColor(0.7, 0.7, 0.7, 1) end

    -- Color
    y = y + 26
    uiRefs["tCol"] = settingsPanel:CreateChildWidget("button", "tCo", 0, true)
    uiRefs["tCol"]:SetExtent(80, 22)
    uiRefs["tCol"]:AddAnchor("TOPLEFT", settingsPanel, CX, y)
    uiRefs["tCol"]:SetHandler("OnClick", function() settings.targetColorIdx = (settings.targetColorIdx % #COLOR_PRESETS) + 1; ApplyMarkerStyles(); RefreshSettingsUI(); SaveSettings() end)

    local tColL = settingsPanel:CreateChildWidget("label", "tCL", 0, true)
    tColL:SetText("Color:")
    tColL:AddAnchor("RIGHT", settingsPanel, "TOPLEFT", CX - 10, y + 11)
    if tColL.style then tColL.style:SetColor(0.7, 0.7, 0.7, 1) end

    -- Icon
    y = y + 26
    uiRefs["tSym"] = settingsPanel:CreateChildWidget("button", "tSy", 0, true)
    uiRefs["tSym"]:SetExtent(80, 22)
    uiRefs["tSym"]:AddAnchor("TOPLEFT", settingsPanel, CX, y)
    uiRefs["tSym"]:SetHandler("OnClick", function()
        settings.targetSymbolIdx = (settings.targetSymbolIdx % #SYMBOL_PRESETS) + 1
        ApplyMarkerStyles(); RefreshSettingsUI(); SaveSettings()
    end)

    local tSymL = settingsPanel:CreateChildWidget("label", "tSyL", 0, true)
    tSymL:SetText("Icon:")
    tSymL:AddAnchor("RIGHT", settingsPanel, "TOPLEFT", CX - 10, y + 11)
    if tSymL.style then tSymL.style:SetColor(0.7, 0.7, 0.7, 1) end

    -- Size
    y = y + 26
    local tSzDn = settingsPanel:CreateChildWidget("button", "tZD", 0, true)
    tSzDn:SetText("-"); tSzDn:SetExtent(22, 22)
    tSzDn:AddAnchor("TOPLEFT", settingsPanel, CX, y)
    SetSolidTextColor(tSzDn, 1, 1, 1, 1)
    tSzDn:SetHandler("OnClick", function() settings.targetSize = math.max(12, settings.targetSize - 4); ApplyMarkerStyles(); RefreshSettingsUI(); SaveSettings() end)

    uiRefs["tSzV"] = settingsPanel:CreateChildWidget("label", "tZV", 0, true)
    uiRefs["tSzV"]:SetExtent(36, 22)
    uiRefs["tSzV"]:AddAnchor("LEFT", tSzDn, "RIGHT", 0, 0)
    if uiRefs["tSzV"].style then uiRefs["tSzV"].style:SetAlign(ALIGN_CENTER) end

    local tSzUp = settingsPanel:CreateChildWidget("button", "tZU", 0, true)
    tSzUp:SetText("+"); tSzUp:SetExtent(22, 22)
    tSzUp:AddAnchor("LEFT", uiRefs["tSzV"], "RIGHT", 0, 0)
    SetSolidTextColor(tSzUp, 1, 1, 1, 1)
    tSzUp:SetHandler("OnClick", function() settings.targetSize = math.min(120, settings.targetSize + 4); ApplyMarkerStyles(); RefreshSettingsUI(); SaveSettings() end)

    local tSzL = settingsPanel:CreateChildWidget("label", "tZL", 0, true)
    tSzL:SetText("Size:")
    tSzL:AddAnchor("RIGHT", settingsPanel, "TOPLEFT", CX - 10, y + 11)
    if tSzL.style then tSzL.style:SetColor(0.7, 0.7, 0.7, 1) end

    -- Offset
    y = y + 26
    local tOfDn = settingsPanel:CreateChildWidget("button", "tOD", 0, true)
    tOfDn:SetText("-"); tOfDn:SetExtent(22, 22)
    tOfDn:AddAnchor("TOPLEFT", settingsPanel, CX, y)
    SetSolidTextColor(tOfDn, 1, 1, 1, 1)
    tOfDn:SetHandler("OnClick", function() settings.targetOffset = math.max(0, settings.targetOffset - 10); prevTargetPos = ""; RefreshSettingsUI(); SaveSettings() end)

    uiRefs["tOfV"] = settingsPanel:CreateChildWidget("label", "tOV", 0, true)
    uiRefs["tOfV"]:SetExtent(36, 22)
    uiRefs["tOfV"]:AddAnchor("LEFT", tOfDn, "RIGHT", 0, 0)
    if uiRefs["tOfV"].style then uiRefs["tOfV"].style:SetAlign(ALIGN_CENTER) end

    local tOfUp = settingsPanel:CreateChildWidget("button", "tOU", 0, true)
    tOfUp:SetText("+"); tOfUp:SetExtent(22, 22)
    tOfUp:AddAnchor("LEFT", uiRefs["tOfV"], "RIGHT", 0, 0)
    SetSolidTextColor(tOfUp, 1, 1, 1, 1)
    tOfUp:SetHandler("OnClick", function() settings.targetOffset = settings.targetOffset + 10; prevTargetPos = ""; RefreshSettingsUI(); SaveSettings() end)

    local tOfL = settingsPanel:CreateChildWidget("label", "tOL", 0, true)
    tOfL:SetText("Offset:")
    tOfL:AddAnchor("RIGHT", settingsPanel, "TOPLEFT", CX - 10, y + 11)
    if tOfL.style then tOfL.style:SetColor(0.7, 0.7, 0.7, 1) end

    local doneBtn = settingsPanel:CreateChildWidget("button", "ttDone", 0, true)
    doneBtn:SetText("Done"); doneBtn:SetExtent(80, 24); doneBtn:AddAnchor("BOTTOM", settingsPanel, 0, -10)
    SetSolidTextColor(doneBtn, 1, 1, 1, 1)
    doneBtn:SetHandler("OnClick", function() settingsPanel:Show(false); settingsOpen = false end)

    RefreshSettingsUI()
end

-- ============================================================================
--  LOAD / UNLOAD
-- ============================================================================

local function Load()
    LoadSettings()
    watchFrame = ADDON:GetContent(UIC.WATCH_TARGET_FRAME)

    watchMarkerCanvas = api.Interface:CreateEmptyWindow("trackWatchMarker")
    watchMarkerCanvas:Show(false)
    watchMarkerArrow = watchMarkerCanvas:CreateChildWidget("label", "trackWatchArrow", 0, true)
    watchMarkerArrow:SetText(GetSymbol(settings.watchSymbolIdx)); watchMarkerArrow:AddAnchor("CENTER", watchMarkerCanvas, "CENTER", 0, 0)
    watchMarkerArrow.style:SetAlign(ALIGN_CENTER); watchMarkerArrow.style:SetShadow(true)
    local wc = GetColor(settings.watchColorIdx)
    watchMarkerArrow.style:SetFontSize(settings.watchSize); watchMarkerArrow.style:SetColor(wc.r, wc.g, wc.b, 1)

    targetMarkerCanvas = api.Interface:CreateEmptyWindow("trackTargetMarker")
    targetMarkerCanvas:Show(false)
    targetMarkerArrow = targetMarkerCanvas:CreateChildWidget("label", "trackTargetArrow", 0, true)
    targetMarkerArrow:SetText(GetSymbol(settings.targetSymbolIdx)); targetMarkerArrow:AddAnchor("CENTER", targetMarkerCanvas, "CENTER", 0, 0)
    targetMarkerArrow.style:SetAlign(ALIGN_CENTER); targetMarkerArrow.style:SetShadow(true)
    local tc = GetColor(settings.targetColorIdx)
    targetMarkerArrow.style:SetFontSize(settings.targetSize); targetMarkerArrow.style:SetColor(tc.r, tc.g, tc.b, 1)

    CreateSettingsPanel()

    -- Open settings from the ESC menu's "Addon Options" list instead of a floating button.
    CreateEscMenuLauncher(function()
        settingsOpen = not settingsOpen
        settingsPanel:Show(settingsOpen)
        if settingsOpen then RefreshSettingsUI() end
    end)

    -- Drive the per-frame loop off a widget OnUpdate handler instead of
    -- api.On("UPDATE"). The api.On UPDATE callback starves to ~1fps while a
    -- target is held, which froze the markers; CombatLogPro uses this
    -- widget-OnUpdate pattern and never stalls. The driver is a 1x1 shown window
    -- with no drawables: it ticks every frame yet draws nothing.
    ttmUpdateFrame = api.Interface:CreateEmptyWindow("ttmUpdate")
    ttmUpdateFrame:SetExtent(1, 1)
    ttmUpdateFrame:AddAnchor("TOPLEFT", "UIParent", "TOPLEFT", 0, 0)
    ttmUpdateFrame:Show(true)
    ttmUpdateFrame:SetHandler("OnUpdate", OnUpdate)
    api.Log:Info("TrackedTargetMarker v5.0 loaded.")
end

local function Unload()
    if ttmUpdateFrame then
        ttmUpdateFrame:SetHandler("OnUpdate", function() return end)
        ttmUpdateFrame:Show(false)
        ttmUpdateFrame = nil
    end
    if settingsPanel then settingsPanel:Show(false); settingsPanel = nil end
    if watchMarkerCanvas then watchMarkerCanvas:Show(false); watchMarkerCanvas = nil end
    if targetMarkerCanvas then targetMarkerCanvas:Show(false); targetMarkerCanvas = nil end
end

crosshair.OnLoad = Load
crosshair.OnUnload = Unload
return crosshair