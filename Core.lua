-- Core.lua
-- AthEPGP namespace, config, EPGP constants, and fallback theme.

AthEPGP = {}
local A = AthEPGP

A.VERSION    = "1.1.0"
A.ADDON_NAME = "AthEPGP"

-- ── Fallback theme (used when AthCore is not loaded) ──────────────────────────
A.T = {
    bg         = { r=0.08, g=0.08, b=0.09, a=0.97 },
    bgPanel    = { r=0.10, g=0.10, b=0.11, a=0.95 },
    bgHeader   = { r=0.12, g=0.12, b=0.13, a=1.00 },
    bgInput    = { r=0.06, g=0.06, b=0.07, a=1.00 },
    bgRow      = { r=0.11, g=0.11, b=0.12, a=0.90 },
    border     = { r=0.76, g=0.60, b=0.13, a=1.00 },
    borderDim  = { r=0.50, g=0.40, b=0.10, a=0.60 },
    accent     = { r=1.00, g=0.82, b=0.00, a=1.00 },
    accentDim  = { r=0.70, g=0.57, b=0.00, a=1.00 },
    gold       = { r=1.00, g=0.82, b=0.00, a=1.00 },
    green      = { r=0.20, g=0.95, b=0.40, a=1.00 },
    red        = { r=1.00, g=0.30, b=0.30, a=1.00 },
    teal       = { r=0.20, g=0.85, b=0.85, a=1.00 },
    textPri    = { r=0.95, g=0.95, b=0.95, a=1.00 },
    textMuted  = { r=0.55, g=0.55, b=0.55, a=1.00 },
    rowEven    = { r=0.10, g=0.10, b=0.11, a=0.92 },
    rowOdd     = { r=0.08, g=0.08, b=0.09, a=0.92 },
    rowHover   = { r=0.18, g=0.16, b=0.10, a=0.85 },
    tabActive  = { r=1.00, g=0.82, b=0.00, a=0.18 },
    tabInact   = { r=0.00, g=0.00, b=0.00, a=0.00 },
}

-- ── Resolve shared references ─────────────────────────────────────────────────

function A.GetTheme()
    if _G["AthCore"] and AthCore.T then return AthCore.T end
    return A.T
end

function A.GetShared()
    if _G["AthCore"] and AthCore.Shared then return AthCore.Shared end
    return nil -- modules must guard against nil
end

function A.GetUtils()
    if _G["AthCore"] and AthCore.Utils then return AthCore.Utils end
    return nil
end

-- ── EPGP constants ───────────────────────────────────────────────────────────

A.EPGP = {
    BASE_GP          = 500,
    STANDARD_ILVL    = 639,
    ILVL_DENOMINATOR = 13,
    DEFAULT_DECAY    = 15,
    MIN_EP           = 0,
    SLOT_MULTIPLIER  = {
        INVTYPE_HEAD           = 1.00,
        INVTYPE_CHEST          = 1.00,
        INVTYPE_ROBE           = 1.00,
        INVTYPE_LEGS           = 1.00,
        INVTYPE_SHOULDER       = 0.75,
        INVTYPE_HAND           = 0.75,
        INVTYPE_WAIST          = 0.75,
        INVTYPE_FEET           = 0.75,
        INVTYPE_CLOAK          = 0.56,
        INVTYPE_WRIST          = 0.56,
        INVTYPE_NECK           = 0.56,
        INVTYPE_FINGER         = 0.56,
        INVTYPE_TRINKET        = 1.25,
        INVTYPE_2HWEAPON       = 2.00,
        INVTYPE_WEAPONMAINHAND = 1.50,
        INVTYPE_WEAPON         = 1.50,
        INVTYPE_WEAPONOFFHAND  = 1.00,
        INVTYPE_HOLDABLE       = 1.00,
        INVTYPE_SHIELD         = 1.00,
        INVTYPE_RANGED         = 1.50,
        INVTYPE_RANGEDRIGHT    = 1.50,
    },
}

-- ── Config defaults ───────────────────────────────────────────────────────────

local DEFAULTS = {
    epgp = {
        standings = {},
        history   = {},
    },
    decayPercent   = 15,
    baseGP         = 500,
    minEP          = 0,
    autoAwardBoss  = true,
    bossEPAmount   = 300,
    window = {
        point    = "CENTER",
        relPoint = "CENTER",
        xOfs     = 0,
        yOfs     = 0,
        width    = 620,
        height   = 580,
    },
}

local function ApplyDefaults(target, defaults)
    for k, v in pairs(defaults) do
        if target[k] == nil then
            if type(v) == "table" then
                target[k] = {}
                ApplyDefaults(target[k], v)
            else
                target[k] = v
            end
        elseif type(v) == "table" and type(target[k]) == "table" then
            ApplyDefaults(target[k], v)
        end
    end
end

function A.ConfigInit()
    if not AthEPGPDB then AthEPGPDB = {} end
    ApplyDefaults(AthEPGPDB, DEFAULTS)
    A.DB = AthEPGPDB
end

-- ── GP calculation ───────────────────────────────────────────────────────────

function A.CalculateGP(itemLink)
    if not itemLink then return 0 end
    local _, _, _, ilvl, _, _, _, _, equipLoc = C_Item.GetItemInfo(itemLink)
    if not ilvl or not equipLoc or equipLoc == "" then return 0 end

    local baseGP  = A.DB and A.DB.baseGP or A.EPGP.BASE_GP
    local stdIlvl = A.EPGP.STANDARD_ILVL
    local denom   = A.EPGP.ILVL_DENOMINATOR
    local mult    = A.EPGP.SLOT_MULTIPLIER[equipLoc] or 1.0

    local gp = baseGP * math.pow(2, (ilvl - stdIlvl) / denom) * mult
    return math.max(1, math.floor(gp + 0.5))
end

-- ── Fallback utility functions (when AthCore is not loaded) ──────────────────

A._fallbackUtils = {}

function A._fallbackUtils.RGBA(c, a)
    return c.r, c.g, c.b, a ~= nil and a or (c.a or 1)
end

function A._fallbackUtils.ShortName(fullName)
    if not fullName then return "Unknown" end
    local ok, result = pcall(string.match, fullName, "^([^%-]+)")
    if ok and result then return result end
    return "Unknown"
end

function A._fallbackUtils.FormatTimestamp(ts)
    return date("%H:%M", ts or time())
end

function A._fallbackUtils.FormatNumber(n)
    if not n then return "0" end
    if n >= 1000000 then
        return string.format("%.1fM", n / 1000000)
    elseif n >= 1000 then
        return string.format("%.1fK", n / 1000)
    end
    return tostring(n)
end

function A._fallbackUtils.IsOfficer()
    if not IsInGuild() then return false end
    local myName = UnitName("player")
    local total  = GetNumGuildMembers()
    for i = 1, total do
        local name, _, rankIndex = GetGuildRosterInfo(i)
        if name and A._fallbackUtils.ShortName(name) == myName then
            return rankIndex <= 1
        end
    end
    return false
end

function A._fallbackUtils.GetOnlineMembers()
    local members = {}
    local total = GetNumGuildMembers()
    for i = 1, total do
        local name, rank, rankIndex, level, _, zone, note, _, online, status, class =
            GetGuildRosterInfo(i)
        if online and name then
            table.insert(members, {
                name      = A._fallbackUtils.ShortName(name),
                fullName  = name,
                rank      = rank,
                rankIndex = rankIndex,
                level     = level,
                zone      = zone or "",
                class     = class or "WARRIOR",
                status    = status,
            })
        end
    end
    return members
end

-- Fallback SetBackdrop
function A._fallbackUtils.SetBackdrop(frame, bgColor, borderColor, edgeSize)
    if not frame.SetBackdrop then return end
    frame:SetBackdrop({
        bgFile   = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = edgeSize or 1,
    })
    if bgColor     then frame:SetBackdropColor(A._fallbackUtils.RGBA(bgColor)) end
    if borderColor then frame:SetBackdropBorderColor(A._fallbackUtils.RGBA(borderColor)) end
end
