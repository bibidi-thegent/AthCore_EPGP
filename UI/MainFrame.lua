-- UI/MainFrame.lua
-- Standalone window with sub-tabs: Standings | History

local A = AthEPGP
A.MainFrame = {}
local MF = A.MainFrame

local frame     = nil
local subTabs   = {}
local activeTab = "standings"
local panels    = {}

local SUB_TAB_H = 28

local function T() return A.GetTheme() end
local function S() return A.GetShared() end
local function U() return A.GetUtils() or A._fallbackUtils end

-- ── Sub-tab switcher ─────────────────────────────────────────────────────────

local function ShowSubTab(key)
    activeTab = key
    local t = T()

    for k, data in pairs(subTabs) do
        if k == key then
            data.fs:SetTextColor(t.textPri.r, t.textPri.g, t.textPri.b)
            data.btn:SetBackdropColor(t.tabActive.r, t.tabActive.g, t.tabActive.b, t.tabActive.a)
        else
            data.fs:SetTextColor(t.textMuted.r, t.textMuted.g, t.textMuted.b)
            data.btn:SetBackdropColor(t.tabInact.r, t.tabInact.g, t.tabInact.b, t.tabInact.a)
        end
    end

    for k, p in pairs(panels) do
        p:SetShown(k == key)
    end

    -- Refresh active panel
    if key == "standings" and A.Standings and A.Standings.Refresh then
        A.Standings.Refresh()
    elseif key == "history" and A.History and A.History.Refresh then
        A.History.Refresh()
    end
end

-- ── Build ────────────────────────────────────────────────────────────────────

function MF.Build()
    if frame then return end

    local s = S()
    local t = T()
    local u = U()

    -- Use AthCore's MakeModuleWindow if available
    if s and s.MakeModuleWindow then
        frame = s.MakeModuleWindow("AthEPGPMainFrame", "EPGP", A.DB.window.width, A.DB.window.height, A.DB.window)
    else
        -- Standalone fallback
        frame = CreateFrame("Frame", "AthEPGPMainFrame", UIParent, "BackdropTemplate")
        frame:SetSize(A.DB.window.width or 620, A.DB.window.height or 580)
        frame:SetPoint("CENTER")
        frame:SetMovable(true)
        frame:EnableMouse(true)
        frame:SetClampedToScreen(true)
        frame:SetFrameStrata("MEDIUM")
        if frame.SetBackdrop then
            frame:SetBackdrop({
                bgFile = "Interface\\Buttons\\WHITE8X8",
                edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2,
            })
            frame:SetBackdropColor(t.bg.r, t.bg.g, t.bg.b, t.bg.a)
            frame:SetBackdropBorderColor(t.border.r, t.border.g, t.border.b, t.border.a)
        end
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", frame.StartMoving)
        frame:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            local p, _, rp, x, y = self:GetPoint()
            A.DB.window.point    = p
            A.DB.window.relPoint = rp
            A.DB.window.xOfs     = math.floor(x)
            A.DB.window.yOfs     = math.floor(y)
        end)
        tinsert(UISpecialFrames, "AthEPGPMainFrame")

        -- Title bar
        local titleBar = CreateFrame("Frame", nil, frame, "BackdropTemplate")
        titleBar:SetPoint("TOPLEFT", frame, 0, 0)
        titleBar:SetPoint("TOPRIGHT", frame, 0, 0)
        titleBar:SetHeight(32)
        u.SetBackdrop(titleBar, t.bgHeader, t.borderDim)

        local titleFS = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        titleFS:SetPoint("LEFT", titleBar, "LEFT", 10, 0)
        titleFS:SetText("|cffFFD100Ath|rEPGP")
        titleFS:SetTextColor(t.accent.r, t.accent.g, t.accent.b)

        -- Close button
        local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -2, -2)
        close:SetSize(28, 28)

        frame:Hide()
    end

    -- Resize grip
    if s and s.MakeResizeGrip then
        s.MakeResizeGrip(frame, 500, 400, A.DB.window)
    end

    -- Sub-tab bar (below header)
    local subTabBar = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    subTabBar:SetPoint("TOPLEFT",  frame, 4, -36)
    subTabBar:SetPoint("TOPRIGHT", frame, -4, -36)
    subTabBar:SetHeight(SUB_TAB_H)
    if s then s.SetBackdrop(subTabBar, t.bgHeader, t.borderDim)
    else u.SetBackdrop(subTabBar, t.bgHeader, t.borderDim) end

    local tabDefs = {
        { key = "standings", label = "Standings" },
        { key = "history",   label = "History" },
    }
    local tabW = math.floor((frame:GetWidth() - 8) / #tabDefs)
    for ti, def in ipairs(tabDefs) do
        local tb = CreateFrame("Button", nil, subTabBar, "BackdropTemplate")
        tb:SetSize(tabW, SUB_TAB_H)
        tb:SetPoint("LEFT", subTabBar, "LEFT", (ti - 1) * tabW, 0)
        if s then s.SetBackdrop(tb, t.tabInact, nil)
        else u.SetBackdrop(tb, t.tabInact, nil) end

        local fs = tb:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetAllPoints()
        fs:SetJustifyH("CENTER")
        fs:SetText(def.label)
        fs:SetTextColor(t.textMuted.r, t.textMuted.g, t.textMuted.b)

        local capturedKey = def.key
        tb:SetScript("OnClick", function() ShowSubTab(capturedKey) end)
        tb:SetScript("OnEnter", function(self)
            if activeTab ~= capturedKey then self:SetBackdropColor(t.rowHover.r, t.rowHover.g, t.rowHover.b, t.rowHover.a) end
        end)
        tb:SetScript("OnLeave", function(self)
            if activeTab ~= capturedKey then self:SetBackdropColor(t.tabInact.r, t.tabInact.g, t.tabInact.b, t.tabInact.a) end
        end)

        subTabs[def.key] = { btn = tb, fs = fs }
    end

    -- Content area
    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT",     frame, 0, -(36 + SUB_TAB_H + 4))
    content:SetPoint("BOTTOMRIGHT", frame, 0, 0)

    -- Build sub-panels
    panels.standings = A.Standings.Build(content)
    panels.history   = A.History.Build(content)

    -- Default tab
    ShowSubTab("standings")
end

-- ── Public API ───────────────────────────────────────────────────────────────

function MF.GetFrame()
    return frame
end

function MF.Show()
    if not frame then MF.Build() end
    frame:Show()
end

function MF.Hide()
    if frame then frame:Hide() end
end

function MF.Toggle()
    if not frame then MF.Build() end
    if frame:IsShown() then
        frame:Hide()
    else
        frame:Show()
    end
end

function MF.IsShown()
    return frame and frame:IsShown()
end
