-- UI/Controls.lua
-- Officer-only controls panel for EP/GP management.

local A = AthEPGP
A.Controls = {}
local CT = A.Controls

local function T() return A.GetTheme() end
local function S() return A.GetShared() end
local function U() return A.GetUtils() or A._fallbackUtils end

local officerFrame = nil
local targetInput  = nil
local amountInput  = nil
local noteInput    = nil

-- ── Data helpers (shared with Comms) ────────────────────────────────────────

local function EnsurePlayer(name)
    if not A.DB or not A.DB.epgp then return end
    if not A.DB.epgp.standings then A.DB.epgp.standings = {} end
    if not A.DB.epgp.standings[name] then
        A.DB.epgp.standings[name] = { ep = 0, gp = 0 }
    end
end

function A.AddHistory(action, playerName, amount, item, note)
    if not A.DB or not A.DB.epgp then return end
    if not A.DB.epgp.history then A.DB.epgp.history = {} end
    table.insert(A.DB.epgp.history, 1, {
        ts     = time(),
        action = action,
        player = playerName,
        amount = amount,
        item   = item or "",
        note   = note or "",
        by     = UnitName("player") or "",
    })
    -- Cap at 500 entries
    while #A.DB.epgp.history > 500 do
        table.remove(A.DB.epgp.history)
    end
end

-- ── Officer actions ─────────────────────────────────────────────────────────

function CT.AwardEP(playerName, amount, note)
    local u = U()
    if not u.IsOfficer() then return end
    EnsurePlayer(playerName)
    A.DB.epgp.standings[playerName].ep = A.DB.epgp.standings[playerName].ep + amount
    A.AddHistory("EP", playerName, amount, nil, note)
    A.Comms.BroadcastEPGPAward("EP", playerName, amount, nil, note)
    if A.Standings and A.Standings.Refresh then A.Standings.Refresh() end
    if A.History   and A.History.Refresh   then A.History.Refresh() end
end

function CT.AwardGP(playerName, amount, itemLink, note)
    local u = U()
    if not u.IsOfficer() then return end
    EnsurePlayer(playerName)
    A.DB.epgp.standings[playerName].gp = A.DB.epgp.standings[playerName].gp + amount
    A.AddHistory("GP", playerName, amount, itemLink, note)
    A.Comms.BroadcastEPGPAward("GP", playerName, amount, itemLink, note)
    if A.Standings and A.Standings.Refresh then A.Standings.Refresh() end
    if A.History   and A.History.Refresh   then A.History.Refresh() end
end

function CT.MassAwardEP(amount, note)
    local u = U()
    if not u.IsOfficer() then return end
    local members = u.GetOnlineMembers()
    for _, m in ipairs(members) do
        EnsurePlayer(m.name)
        A.DB.epgp.standings[m.name].ep = A.DB.epgp.standings[m.name].ep + amount
    end
    A.AddHistory("MASS_EP", "All Online (" .. #members .. ")", amount, nil, note)
    A.Comms.BroadcastEPGPAward("EP", "ALL_ONLINE", amount, nil, note)
    if A.Standings and A.Standings.Refresh then A.Standings.Refresh() end
    if A.History   and A.History.Refresh   then A.History.Refresh() end
end

function CT.MassAwardRaidEP(amount, note)
    local u = U()
    if not u.IsOfficer() then return end
    if not IsInRaid() then return end
    local count = 0
    for i = 1, GetNumGroupMembers() do
        local name = GetRaidRosterInfo(i)
        if name then
            local short = u.ShortName(name)
            EnsurePlayer(short)
            A.DB.epgp.standings[short].ep = A.DB.epgp.standings[short].ep + amount
            count = count + 1
        end
    end
    A.AddHistory("RAID_EP", "Raid (" .. count .. ")", amount, nil, note)
    A.Comms.BroadcastEPGPAward("EP", "RAID", amount, nil, note)
    if A.Standings and A.Standings.Refresh then A.Standings.Refresh() end
    if A.History   and A.History.Refresh   then A.History.Refresh() end
end

function CT.ApplyDecay()
    local u = U()
    if not u.IsOfficer() then return end
    local pct  = A.DB.decayPercent or A.EPGP.DEFAULT_DECAY
    local mult = 1 - (pct / 100)
    local standings = A.DB.epgp and A.DB.epgp.standings or {}
    for _, data in pairs(standings) do
        data.ep = math.floor(data.ep * mult)
        data.gp = math.floor(data.gp * mult)
    end
    A.AddHistory("DECAY", "All", pct, nil, pct .. "% decay applied")
    A.Comms.BroadcastEPGPDecay(pct)
    if A.Standings and A.Standings.Refresh then A.Standings.Refresh() end
    if A.History   and A.History.Refresh   then A.History.Refresh() end
end

function CT.ResetAll()
    local u = U()
    if not u.IsOfficer() then return end
    if A.DB and A.DB.epgp then
        A.DB.epgp.standings = {}
        A.DB.epgp.history   = {}
    end
    if A.Standings and A.Standings.Refresh then A.Standings.Refresh() end
    if A.History   and A.History.Refresh   then A.History.Refresh() end
end

-- ── Confirmation dialogs ────────────────────────────────────────────────────

StaticPopupDialogs["ATHEPGP_DECAY"] = {
    text = "Apply weekly decay to all EP and GP values?",
    button1 = "Apply",
    button2 = "Cancel",
    OnAccept = function() CT.ApplyDecay() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["ATHEPGP_RESET"] = {
    text = "Reset ALL EPGP standings and history? This cannot be undone.",
    button1 = "Reset",
    button2 = "Cancel",
    OnAccept = function() CT.ResetAll() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

-- ── Build ───────────────────────────────────────────────────────────────────

function CT.Build(parent)
    local t = T()
    local u = U()
    local sb = S()

    officerFrame = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    officerFrame:SetPoint("BOTTOMLEFT",  parent, "BOTTOMLEFT",  0, 0)
    officerFrame:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
    officerFrame:SetHeight(114)
    if sb then sb.SetBackdrop(officerFrame, t.bgPanel, t.borderDim)
    else u.SetBackdrop(officerFrame, t.bgPanel, t.borderDim) end

    -- Title
    local titleFS = officerFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    titleFS:SetPoint("TOPLEFT", officerFrame, 10, -8)
    titleFS:SetTextColor(u.RGBA(t.accent))
    titleFS:SetText("Officer Controls")

    -- Row 1: Target + Amount + Note inputs
    local targetLbl = officerFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    targetLbl:SetPoint("TOPLEFT", officerFrame, 10, -28)
    targetLbl:SetText("Player:")
    targetLbl:SetTextColor(u.RGBA(t.textMuted))

    targetInput = CreateFrame("EditBox", nil, officerFrame, "BackdropTemplate")
    targetInput:SetPoint("LEFT", targetLbl, "RIGHT", 4, 0)
    targetInput:SetSize(100, 20)
    targetInput:SetAutoFocus(false)
    targetInput:SetMaxLetters(50)
    targetInput:SetFontObject("ChatFontNormal")
    if sb then sb.SetBackdrop(targetInput, t.bgInput, t.border)
    else u.SetBackdrop(targetInput, t.bgInput, t.border) end
    targetInput:SetTextInsets(4, 4, 2, 2)
    targetInput:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    local amountLbl = officerFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    amountLbl:SetPoint("LEFT", targetInput, "RIGHT", 10, 0)
    amountLbl:SetText("Amount:")
    amountLbl:SetTextColor(u.RGBA(t.textMuted))

    amountInput = CreateFrame("EditBox", nil, officerFrame, "BackdropTemplate")
    amountInput:SetPoint("LEFT", amountLbl, "RIGHT", 4, 0)
    amountInput:SetSize(60, 20)
    amountInput:SetAutoFocus(false)
    amountInput:SetMaxLetters(10)
    amountInput:SetNumeric(true)
    amountInput:SetFontObject("ChatFontNormal")
    if sb then sb.SetBackdrop(amountInput, t.bgInput, t.border)
    else u.SetBackdrop(amountInput, t.bgInput, t.border) end
    amountInput:SetTextInsets(4, 4, 2, 2)
    amountInput:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    local noteLbl = officerFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    noteLbl:SetPoint("LEFT", amountInput, "RIGHT", 10, 0)
    noteLbl:SetText("Note:")
    noteLbl:SetTextColor(u.RGBA(t.textMuted))

    noteInput = CreateFrame("EditBox", nil, officerFrame, "BackdropTemplate")
    noteInput:SetPoint("LEFT", noteLbl, "RIGHT", 4, 0)
    noteInput:SetSize(120, 20)
    noteInput:SetAutoFocus(false)
    noteInput:SetMaxLetters(100)
    noteInput:SetFontObject("ChatFontNormal")
    if sb then sb.SetBackdrop(noteInput, t.bgInput, t.border)
    else u.SetBackdrop(noteInput, t.bgInput, t.border) end
    noteInput:SetTextInsets(4, 4, 2, 2)
    noteInput:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    -- Row 2: Award buttons
    local btnY  = -54
    local btnW  = 90
    local btnH  = 22
    local btnGap = 6

    local awardEPBtn = CreateFrame("Button", nil, officerFrame, "UIPanelButtonTemplate")
    awardEPBtn:SetSize(btnW, btnH)
    awardEPBtn:SetPoint("TOPLEFT", officerFrame, 10, btnY)
    awardEPBtn:SetText("Award EP")
    awardEPBtn:SetScript("OnClick", function()
        local name = strtrim(targetInput:GetText())
        local amt  = tonumber(amountInput:GetText()) or 0
        local note = strtrim(noteInput:GetText())
        if name == "" or amt <= 0 then return end
        CT.AwardEP(name, amt, note)
        targetInput:SetText(""); amountInput:SetText(""); noteInput:SetText("")
    end)

    local awardGPBtn = CreateFrame("Button", nil, officerFrame, "UIPanelButtonTemplate")
    awardGPBtn:SetSize(btnW, btnH)
    awardGPBtn:SetPoint("LEFT", awardEPBtn, "RIGHT", btnGap, 0)
    awardGPBtn:SetText("Award GP")
    awardGPBtn:SetScript("OnClick", function()
        local name = strtrim(targetInput:GetText())
        local amt  = tonumber(amountInput:GetText()) or 0
        local note = strtrim(noteInput:GetText())
        if name == "" or amt <= 0 then return end
        CT.AwardGP(name, amt, nil, note)
        targetInput:SetText(""); amountInput:SetText(""); noteInput:SetText("")
    end)

    local raidEPBtn = CreateFrame("Button", nil, officerFrame, "UIPanelButtonTemplate")
    raidEPBtn:SetSize(btnW + 10, btnH)
    raidEPBtn:SetPoint("LEFT", awardGPBtn, "RIGHT", btnGap, 0)
    raidEPBtn:SetText("Raid +EP")
    raidEPBtn:SetScript("OnClick", function()
        local amt  = tonumber(amountInput:GetText()) or 0
        local note = strtrim(noteInput:GetText())
        if amt <= 0 then return end
        CT.MassAwardRaidEP(amt, note)
        amountInput:SetText(""); noteInput:SetText("")
    end)
    raidEPBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Award EP to all current raid members")
        GameTooltip:Show()
    end)
    raidEPBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local guildEPBtn = CreateFrame("Button", nil, officerFrame, "UIPanelButtonTemplate")
    guildEPBtn:SetSize(btnW + 10, btnH)
    guildEPBtn:SetPoint("LEFT", raidEPBtn, "RIGHT", btnGap, 0)
    guildEPBtn:SetText("Guild +EP")
    guildEPBtn:SetScript("OnClick", function()
        local amt  = tonumber(amountInput:GetText()) or 0
        local note = strtrim(noteInput:GetText())
        if amt <= 0 then return end
        CT.MassAwardEP(amt, note)
        amountInput:SetText(""); noteInput:SetText("")
    end)
    guildEPBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Award EP to all online guild members")
        GameTooltip:Show()
    end)
    guildEPBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Row 3: Decay + Reset + Sync
    local decayBtn = CreateFrame("Button", nil, officerFrame, "UIPanelButtonTemplate")
    decayBtn:SetSize(btnW + 10, btnH)
    decayBtn:SetPoint("TOPLEFT", officerFrame, 10, btnY - btnH - 6)
    local decayPct = A.DB.decayPercent or A.EPGP.DEFAULT_DECAY
    decayBtn:SetText("Decay " .. decayPct .. "%")
    decayBtn:SetScript("OnClick", function()
        StaticPopup_Show("ATHEPGP_DECAY")
    end)

    local resetBtn = CreateFrame("Button", nil, officerFrame, "UIPanelButtonTemplate")
    resetBtn:SetSize(btnW, btnH)
    resetBtn:SetPoint("LEFT", decayBtn, "RIGHT", btnGap, 0)
    resetBtn:SetText("Reset All")
    resetBtn:SetScript("OnClick", function()
        StaticPopup_Show("ATHEPGP_RESET")
    end)

    local syncBtn = CreateFrame("Button", nil, officerFrame, "UIPanelButtonTemplate")
    syncBtn:SetSize(btnW, btnH)
    syncBtn:SetPoint("LEFT", resetBtn, "RIGHT", btnGap, 0)
    syncBtn:SetText("Sync")
    syncBtn:SetScript("OnClick", function()
        A.Comms.BroadcastEPGPSync()
        print("|cffFFD100[AthEPGP]|r EPGP standings broadcast to guild.")
    end)
    syncBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Broadcast your standings to guild members")
        GameTooltip:Show()
    end)
    syncBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    officerFrame:SetShown(u.IsOfficer())
end

-- ── Visibility update ───────────────────────────────────────────────────────

function CT.UpdateVisibility()
    if officerFrame then
        local u = U()
        officerFrame:SetShown(u.IsOfficer())
    end
end
