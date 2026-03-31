-- UI/History.lua
-- Timestamped log of all EP/GP transactions.

local A = AthEPGP
A.History = {}
local H = A.History

local function T() return A.GetTheme() end
local function S() return A.GetShared() end
local function U() return A.GetUtils() or A._fallbackUtils end

local panel       = nil
local scrollFrame = nil
local scrollChild = nil
local rows        = {}

local ROW_H    = 24
local HEADER_H = 20

-- ── Data helpers ────────────────────────────────────────────────────────────

local function GetHistory()
    return A.DB and A.DB.epgp and A.DB.epgp.history or {}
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

        local timeFS = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        timeFS:SetPoint("LEFT", f, "LEFT", 8, 0)
        timeFS:SetWidth(50)
        timeFS:SetJustifyH("LEFT")

        local actionFS = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        actionFS:SetPoint("LEFT", f, "LEFT", 62, 0)
        actionFS:SetWidth(60)
        actionFS:SetJustifyH("LEFT")

        local playerFS = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        playerFS:SetPoint("LEFT", f, "LEFT", 128, 0)
        playerFS:SetWidth(120)
        playerFS:SetJustifyH("LEFT")

        local amountFS = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        amountFS:SetPoint("LEFT", f, "LEFT", 254, 0)
        amountFS:SetWidth(60)
        amountFS:SetJustifyH("RIGHT")

        local noteFS = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        noteFS:SetPoint("LEFT", f, "LEFT", 322, 0)
        noteFS:SetPoint("RIGHT", f, "RIGHT", -8, 0)
        noteFS:SetJustifyH("LEFT")
        noteFS:SetWordWrap(false)

        f:EnableMouse(true)
        f:SetScript("OnEnter", function(self) self:SetBackdropColor(u.RGBA(t.rowHover)) end)
        f:SetScript("OnLeave", function(self)
            local bgC = (self._idx % 2 == 0) and t.rowEven or t.rowOdd
            self:SetBackdropColor(u.RGBA(bgC))
        end)

        row = { frame = f, timeFS = timeFS, actionFS = actionFS, playerFS = playerFS, amountFS = amountFS, noteFS = noteFS }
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

    -- Time
    row.timeFS:SetText(u.FormatTimestamp(entry.ts))
    row.timeFS:SetTextColor(u.RGBA(t.textMuted))

    -- Action
    local actionColor = t.textPri
    local actionLabel = entry.action or "?"
    if actionLabel == "EP" or actionLabel == "MASS_EP" or actionLabel == "RAID_EP" then
        actionColor = t.green
        actionLabel = "+EP"
    elseif actionLabel == "GP" then
        actionColor = t.red
        actionLabel = "+GP"
    elseif actionLabel == "DECAY" then
        actionColor = t.gold
        actionLabel = "Decay"
    end
    row.actionFS:SetText(actionLabel)
    row.actionFS:SetTextColor(u.RGBA(actionColor))

    -- Player
    row.playerFS:SetText(entry.player or "")
    row.playerFS:SetTextColor(u.RGBA(t.textPri))

    -- Amount
    local amtStr = tostring(entry.amount or 0)
    if actionLabel == "Decay" then amtStr = amtStr .. "%" end
    row.amountFS:SetText(amtStr)
    row.amountFS:SetTextColor(u.RGBA(t.textPri))

    -- Note (with item link prepended if present)
    local note = entry.note or ""
    if entry.item and entry.item ~= "" then
        note = entry.item .. (note ~= "" and (" — " .. note) or "")
    end
    row.noteFS:SetText(note)
    row.noteFS:SetTextColor(u.RGBA(t.textMuted))

    row.frame:Show()
end

-- ── Build ───────────────────────────────────────────────────────────────────

function H.Build(parent)
    local t = T()
    local u = U()
    local sb = S()

    panel = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    panel:SetAllPoints(parent)
    if sb then sb.SetBackdrop(panel, t.bg, nil)
    else u.SetBackdrop(panel, t.bg, nil) end

    -- Column headers
    local colY = -6

    local function MakeColHeader(xOfs, width, text, justify)
        local fs = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("TOPLEFT", panel, "TOPLEFT", xOfs, colY)
        fs:SetWidth(width)
        fs:SetJustifyH(justify or "LEFT")
        fs:SetTextColor(u.RGBA(t.accent))
        fs:SetText(text)
        return fs
    end

    MakeColHeader(8,   50,  "Time",   "LEFT")
    MakeColHeader(62,  60,  "Action", "LEFT")
    MakeColHeader(128, 120, "Player", "LEFT")
    MakeColHeader(254, 60,  "Amount", "RIGHT")
    MakeColHeader(322, 200, "Note",   "LEFT")

    -- Divider under headers
    local div = panel:CreateTexture(nil, "OVERLAY")
    div:SetHeight(1)
    div:SetPoint("TOPLEFT",  panel, 8, colY - HEADER_H)
    div:SetPoint("TOPRIGHT", panel, -8, colY - HEADER_H)
    div:SetColorTexture(u.RGBA(t.borderDim))

    -- Scroll frame
    local scrollY = colY - HEADER_H - 4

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

    -- Anchor properly to fill available space
    scrollFrame:ClearAllPoints()
    scrollFrame:SetPoint("TOPLEFT", panel, 4, scrollY)
    scrollFrame:SetPoint("BOTTOMRIGHT", panel, -4, 6)

    panel:Hide()
    return panel
end

-- ── Refresh ─────────────────────────────────────────────────────────────────

function H.Refresh()
    if not panel or not panel:IsShown() then return end

    -- Hide old rows
    for _, r in ipairs(rows) do r.frame:Hide() end

    local history = GetHistory()
    local yOfs = 0
    for i, entry in ipairs(history) do
        BuildRow(scrollChild, i, entry, yOfs)
        yOfs = yOfs - ROW_H
    end
    scrollChild:SetHeight(math.max(1, #history * ROW_H))
end
