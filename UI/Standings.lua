-- UI/Standings.lua
-- PR-sorted standings table (Priority Ratio = EP / (baseGP + GP)).

local A = AthEPGP
A.Standings = {}
local ST = A.Standings

local function T() return A.GetTheme() end
local function S() return A.GetShared() end
local function U() return A.GetUtils() or A._fallbackUtils end

local panel        = nil
local scrollFrame  = nil
local scrollChild  = nil
local rows         = {}

local ROW_H = 24

local MEDAL_HEX = { "FFD700", "C0C0C0", "CD7F32" }

-- ── Data helpers ────────────────────────────────────────────────────────────

local function GetStandings()
    local db     = A.DB and A.DB.epgp and A.DB.epgp.standings or {}
    local baseGP = (A.DB and A.DB.baseGP) or A.EPGP.BASE_GP
    local list   = {}
    for name, data in pairs(db) do
        local ep = data.ep or 0
        local gp = data.gp or 0
        local effectiveGP = baseGP + gp
        local pr = ep / effectiveGP
        table.insert(list, {
            name = name,
            ep   = ep,
            gp   = gp,
            pr   = pr,
        })
    end
    table.sort(list, function(a, b) return a.pr > b.pr end)
    return list
end

-- ── Row builder (with recycling) ────────────────────────────────────────────

local function BuildRow(parent, index, entry, yOfs)
    local u = U()
    local t = T()
    local row

    if rows[index] then
        row = rows[index]
        row.frame:Show()
    else
        local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
        f:SetHeight(ROW_H)

        local rankFS = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        rankFS:SetPoint("LEFT", f, "LEFT", 8, 0)
        rankFS:SetWidth(30)
        rankFS:SetJustifyH("LEFT")

        local nameFS = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        nameFS:SetPoint("LEFT", f, "LEFT", 44, 0)
        nameFS:SetWidth(180)
        nameFS:SetJustifyH("LEFT")

        local epFS = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        epFS:SetPoint("LEFT", f, "LEFT", 230, 0)
        epFS:SetWidth(80)
        epFS:SetJustifyH("RIGHT")

        local gpFS = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        gpFS:SetPoint("LEFT", f, "LEFT", 320, 0)
        gpFS:SetWidth(80)
        gpFS:SetJustifyH("RIGHT")

        local prFS = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        prFS:SetPoint("LEFT", f, "LEFT", 410, 0)
        prFS:SetWidth(80)
        prFS:SetJustifyH("RIGHT")

        f:EnableMouse(true)
        f:SetScript("OnEnter", function(self) self:SetBackdropColor(u.RGBA(t.rowHover)) end)
        f:SetScript("OnLeave", function(self)
            local bgC = (self._idx % 2 == 0) and t.rowEven or t.rowOdd
            self:SetBackdropColor(u.RGBA(bgC))
        end)

        row = { frame = f, rankFS = rankFS, nameFS = nameFS, epFS = epFS, gpFS = gpFS, prFS = prFS }
        rows[index] = row
    end

    row.frame._idx = index
    local bgC = (index % 2 == 0) and t.rowEven or t.rowOdd
    local sb = S()
    if sb then sb.SetBackdrop(row.frame, bgC, nil)
    else u.SetBackdrop(row.frame, bgC, nil) end

    row.frame:ClearAllPoints()
    row.frame:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, yOfs)
    row.frame:SetPoint("RIGHT", parent, "RIGHT", 0, 0)

    -- Rank
    row.rankFS:SetText("#" .. index)
    if index <= 3 then
        local hex = MEDAL_HEX[index]
        local mr = tonumber(hex:sub(1,2), 16) / 255
        local mg = tonumber(hex:sub(3,4), 16) / 255
        local mb = tonumber(hex:sub(5,6), 16) / 255
        row.rankFS:SetTextColor(mr, mg, mb)
    else
        row.rankFS:SetTextColor(u.RGBA(t.textMuted))
    end

    -- Player name
    local myName = UnitName("player") or ""
    if entry.name == myName then
        row.nameFS:SetTextColor(u.RGBA(t.accent))
    else
        row.nameFS:SetTextColor(u.RGBA(t.textPri))
    end
    row.nameFS:SetText(entry.name)

    -- EP (green)
    row.epFS:SetText(u.FormatNumber(entry.ep))
    row.epFS:SetTextColor(u.RGBA(t.green))

    -- GP (red)
    row.gpFS:SetText(u.FormatNumber(entry.gp))
    row.gpFS:SetTextColor(u.RGBA(t.red))

    -- PR (gold)
    row.prFS:SetText(string.format("%.2f", entry.pr))
    row.prFS:SetTextColor(u.RGBA(t.gold))

    row.frame:Show()
end

-- ── Build ───────────────────────────────────────────────────────────────────

function ST.Build(parent)
    local t = T()
    local u = U()
    local sb = S()

    panel = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    panel:SetAllPoints(parent)
    if sb then sb.SetBackdrop(panel, t.bg, nil)
    else u.SetBackdrop(panel, t.bg, nil) end

    -- Config summary (top line)
    local cfgFS = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cfgFS:SetPoint("TOPLEFT", panel, 10, -6)
    cfgFS:SetTextColor(u.RGBA(t.textMuted))
    cfgFS:SetText(string.format("Base GP: %d  |  Decay: %d%%  |  Min EP: %d",
        A.DB.baseGP or A.EPGP.BASE_GP,
        A.DB.decayPercent or A.EPGP.DEFAULT_DECAY,
        A.DB.minEP or A.EPGP.MIN_EP))

    -- Column headers (below config summary)
    local colY = -24

    local function MakeColHeader(xOfs, width, text, justify)
        local fs = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("TOPLEFT", panel, "TOPLEFT", xOfs, colY)
        fs:SetWidth(width)
        fs:SetJustifyH(justify or "LEFT")
        fs:SetTextColor(u.RGBA(t.accent))
        fs:SetText(text)
        return fs
    end

    MakeColHeader(8,   30,  "#",      "LEFT")
    MakeColHeader(44,  180, "Player", "LEFT")
    MakeColHeader(230, 80,  "EP",     "RIGHT")
    MakeColHeader(320, 80,  "GP",     "RIGHT")
    MakeColHeader(410, 80,  "PR",     "RIGHT")

    -- Divider under headers
    local div = panel:CreateTexture(nil, "OVERLAY")
    div:SetHeight(1)
    div:SetPoint("TOPLEFT",  panel, 8, colY - 18)
    div:SetPoint("TOPRIGHT", panel, -8, colY - 18)
    div:SetColorTexture(u.RGBA(t.borderDim))

    -- Officer controls are built lazily on first Refresh (after PLAYER_LOGIN)
    -- Reserve space at the bottom for them
    local bottomOffset = 6  -- updated to 124 when officer controls are built

    -- Scroll frame - use OnShow to properly size since parent may be 0 height at build
    local scrollY = colY - 22

    if sb and sb.MakeScrollFrame then
        scrollFrame, scrollChild = sb.MakeScrollFrame(panel, 4, scrollY, 580, 300, 0.15)
    else
        scrollFrame = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
        scrollFrame:SetPoint("TOPLEFT", 4, scrollY)
        scrollFrame:SetSize(580, 300)
        scrollFrame:SetClipsChildren(true)

        local bg = scrollFrame:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0, 0, 0, 0.15)

        scrollChild = CreateFrame("Frame", nil, scrollFrame)
        scrollChild:SetSize(560, 1)
        scrollFrame:SetScrollChild(scrollChild)
    end

    -- Anchor scroll frame bottom to leave room for officer controls
    scrollFrame:ClearAllPoints()
    scrollFrame:SetPoint("TOPLEFT", panel, 4, scrollY)
    scrollFrame:SetPoint("BOTTOMRIGHT", panel, -4, bottomOffset)

    panel._officerBuilt = false

    panel:Hide()
    return panel
end

-- ── Refresh ─────────────────────────────────────────────────────────────────

function ST.Refresh()
    if not panel or not panel:IsShown() then return end

    -- Lazy-build officer controls (officer status not available at ADDON_LOADED)
    local u = U()
    if not panel._officerBuilt and u.IsOfficer() then
        panel._officerBuilt = true
        A.Controls.Build(panel)
        -- Resize scroll frame to make room
        if scrollFrame then
            scrollFrame:SetPoint("BOTTOMRIGHT", panel, -4, 124)
        end
    end

    for _, r in ipairs(rows) do r.frame:Hide() end

    local standings = GetStandings()
    local yOfs = 0
    for i, entry in ipairs(standings) do
        BuildRow(scrollChild, i, entry, yOfs)
        yOfs = yOfs - ROW_H
    end
    scrollChild:SetHeight(math.max(1, #standings * ROW_H))
end
