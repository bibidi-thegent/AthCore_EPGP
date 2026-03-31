-- Comms.lua
-- EPGP-specific communication handlers for AthEPGP.

local A = AthEPGP

A.Comms = {}
local C = A.Comms

local PREFIX = "Athenaeum"

-- ── Fallback serialiser (used when AthCore is not loaded) ────────────────────

local function Serialize(t)
    local parts = {}
    for k, v in pairs(t) do
        table.insert(parts, tostring(k) .. "=" .. tostring(v))
    end
    return table.concat(parts, "|")
end

local function Deserialize(str)
    local t = {}
    for pair in str:gmatch("[^|]+") do
        local k, v = pair:match("^(.-)=(.+)$")
        if k then t[k] = v end
    end
    return t
end

local function Encode(msgType, payload)
    return msgType .. ":" .. Serialize(payload)
end

local function Decode(raw)
    local msgType, rest = raw:match("^([^:]+):(.+)$")
    if not msgType then return nil, nil end
    return msgType, Deserialize(rest)
end

local function Send(channel, msgType, payload, target)
    if _G["AthCore"] and AthCore.Comms and AthCore.Comms.Send then
        AthCore.Comms.Send(channel, msgType, payload, target)
        return
    end
    -- Standalone fallback
    local packet = Encode(msgType, payload)
    if channel == "WHISPER" then
        C_ChatInfo.SendAddonMessage(PREFIX, packet, "WHISPER", target)
    else
        C_ChatInfo.SendAddonMessage(PREFIX, packet, channel)
    end
end

-- ── Message type constants ──────────────────────────────────────────────────

local MSG_SYNC  = "EP"   -- EPGP_SYNC
local MSG_AWARD = "EA"   -- EPGP_AWARD
local MSG_DECAY = "ED"   -- EPGP_DECAY

-- ── Broadcast functions ─────────────────────────────────────────────────────

function C.BroadcastEPGPSync()
    if not IsInGuild() then return end
    local standings = A.DB and A.DB.epgp and A.DB.epgp.standings or {}
    for name, data in pairs(standings) do
        Send("GUILD", MSG_SYNC, {
            name = name,
            ep   = data.ep or 0,
            gp   = data.gp or 0,
            ts   = time(),
        })
    end
end

function C.BroadcastEPGPAward(action, playerName, amount, itemLink, note)
    if not IsInGuild() then return end
    Send("GUILD", MSG_AWARD, {
        action = action or "EP",
        player = playerName or "",
        amount = amount or 0,
        item   = itemLink or "",
        note   = note or "",
        by     = UnitName("player"),
        ts     = time(),
    })
end

function C.BroadcastEPGPDecay(percent)
    if not IsInGuild() then return end
    Send("GUILD", MSG_DECAY, {
        pct = percent or 0,
        by  = UnitName("player"),
        ts  = time(),
    })
end

-- ── Incoming message handlers ───────────────────────────────────────────────

local function OnSyncReceived(data, senderShort, myName)
    if senderShort == myName then return end
    if not A.DB or not A.DB.epgp then return end
    if not A.DB.epgp.standings then A.DB.epgp.standings = {} end
    A.DB.epgp.standings[data.name or ""] = {
        ep = tonumber(data.ep) or 0,
        gp = tonumber(data.gp) or 0,
    }
    if A.Standings and A.Standings.Refresh then
        A.Standings.Refresh()
    end
end

local function OnAwardReceived(data, senderShort, myName)
    if senderShort == myName then return end
    if not A.DB or not A.DB.epgp then return end

    local action = data.action or "EP"
    local player = data.player or ""
    local amount = tonumber(data.amount) or 0
    local item   = data.item or ""
    local note   = data.note or ""

    -- Apply if it's a specific player award
    if player ~= "ALL_ONLINE" and player ~= "RAID" and player ~= "" then
        if not A.DB.epgp.standings then A.DB.epgp.standings = {} end
        if not A.DB.epgp.standings[player] then
            A.DB.epgp.standings[player] = { ep = 0, gp = 0 }
        end
        if action == "EP" then
            A.DB.epgp.standings[player].ep = A.DB.epgp.standings[player].ep + amount
        elseif action == "GP" then
            A.DB.epgp.standings[player].gp = A.DB.epgp.standings[player].gp + amount
        end
    end

    -- Record in history
    A.AddHistory(action, player, amount, item ~= "" and item or nil, note)

    if A.Standings and A.Standings.Refresh then A.Standings.Refresh() end
    if A.History   and A.History.Refresh   then A.History.Refresh() end
end

local function OnDecayReceived(data, senderShort, myName)
    if senderShort == myName then return end
    if not A.DB or not A.DB.epgp then return end

    local pct  = tonumber(data.pct) or 0
    local by   = data.by or ""
    local mult = 1 - (pct / 100)
    local standings = A.DB.epgp.standings or {}
    for _, d in pairs(standings) do
        d.ep = math.floor(d.ep * mult)
        d.gp = math.floor(d.gp * mult)
    end

    A.AddHistory("DECAY", "All", pct, nil, pct .. "% decay by " .. by)

    if A.Standings and A.Standings.Refresh then A.Standings.Refresh() end
    if A.History   and A.History.Refresh   then A.History.Refresh() end
end

-- ── Standalone message dispatcher (when AthCore is not loaded) ──────────────

function C.HandleAddonMessage(prefix, message, distribution, sender)
    if prefix ~= PREFIX then return end
    local msgType, data = Decode(message)
    if not msgType or not data then return end

    local U = A.GetUtils() or A._fallbackUtils
    local senderShort = U.ShortName(sender)
    local myName = UnitName("player") or ""

    if msgType == MSG_SYNC then
        OnSyncReceived(data, senderShort, myName)
    elseif msgType == MSG_AWARD then
        OnAwardReceived(data, senderShort, myName)
    elseif msgType == MSG_DECAY then
        OnDecayReceived(data, senderShort, myName)
    end
end

-- ── Init ────────────────────────────────────────────────────────────────────

function C.Init()
    -- Register handlers with AthCore if available
    if _G["AthCore"] and AthCore.Comms then
        AthCore.Comms.RegisterHandler(MSG_SYNC,  OnSyncReceived)
        AthCore.Comms.RegisterHandler(MSG_AWARD, OnAwardReceived)
        AthCore.Comms.RegisterHandler(MSG_DECAY, OnDecayReceived)
    else
        -- Standalone: register prefix ourselves
        C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    end
end
