-- Init.lua
-- Event wiring and AthCore registration for AthEPGP.

local A = AthEPGP

-- ── Slash commands ────────────────────────────────────────────────────────────

SLASH_ATHEPGP1 = "/athepgp"
SLASH_ATHEPGP2 = "/epgp"
SLASH_ATHEPGP3 = "/ep"

SlashCmdList["ATHEPGP"] = function(input)
    A.MainFrame.Toggle()
end

-- ── Event frame ───────────────────────────────────────────────────────────────

local eventFrame = CreateFrame("Frame", "AthEPGPEventFrame")

eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("CHAT_MSG_ADDON")
eventFrame:RegisterEvent("ENCOUNTER_END")

eventFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        local name = ...
        if name == "AthCore_EPGP" then
            A.ConfigInit()
            A.Comms.Init()
            A.MainFrame.Build()

            -- Register with AthCore if available
            if _G["AthCore"] and AthCore.Registry then
                AthCore.Registry.RegisterModule({
                    id     = "AthEPGP",
                    label  = "EPGP",
                    icon   = "Interface\\Icons\\INV_Misc_Coin_02",
                    toggle = function() A.MainFrame.Toggle() end,
                    show   = function() A.MainFrame.Show() end,
                    hide   = function() A.MainFrame.Hide() end,
                    frame  = A.MainFrame.GetFrame(),
                    slash  = { "epgp", "ep" },
                    order  = 60,
                })
            end

            print("|cffFFD100[AthEPGP]|r v" .. A.VERSION .. " loaded. |cffFFD700/athepgp|r to open.")
        end

    elseif event == "PLAYER_LOGIN" then
        -- Officer status requires guild roster data which loads after PLAYER_LOGIN.
        -- Delay the check so the standings panel can build officer controls on next refresh.
        C_Timer.After(4, function()
            if A.Standings and A.Standings.Refresh then
                A.Standings.Refresh()
            end
        end)

    elseif event == "CHAT_MSG_ADDON" then
        -- Only handle if AthCore is NOT loaded (otherwise AthCore dispatches)
        if not (_G["AthCore"] and AthCore.Comms) then
            local prefix, message, distribution, sender = ...
            A.Comms.HandleAddonMessage(prefix, message, distribution, sender)
        end

    elseif event == "ENCOUNTER_END" then
        local encounterID, encounterName, difficultyID, groupSize, success = ...
        if success == 1 then
            A.OnBossKill(encounterID, encounterName)
        end
    end
end)

-- ── Boss kill auto-EP ───────────────────────────────────────────────────────

function A.OnBossKill(encounterID, encounterName)
    if not A.DB or not A.DB.autoAwardBoss then return end
    local u = A.GetUtils() or A._fallbackUtils
    if not u.IsOfficer() then return end
    if not IsInRaid() then return end

    local amount = A.DB.bossEPAmount or 300
    A.Controls.MassAwardRaidEP(amount, "Boss kill: " .. (encounterName or "Unknown"))
end
