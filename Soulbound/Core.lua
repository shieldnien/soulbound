local ADDON_NAME, ns = ...

local L = ns.L
local Protocol = ns.Protocol
local Matches = ns.Matches

local DEFAULTS = {
    version = 1,
    settings = {
        shareProfile = false, -- privacy first: nothing is broadcast until opted in
        broadcastInterval = 300,
        debug = false,
        seenIntro = false,
    },
    profile = {
        bio = "",
        interests = "",
        lookingFor = "",
    },
    candidates = {},
    discovered = {},
    state = nil,
    blocked = {},
}

local function Print(...)
    print("|cffFF6B9DSoulbound:|r", ...)
end

local function InitDatabase()
    SoulboundDB = SoulboundDB or {}
    local db = SoulboundDB
    db.settings = db.settings or {}
    db.profile = db.profile or {}
    db.candidates = db.candidates or {}
    db.discovered = db.discovered or {}
    db.blocked = db.blocked or {}

    for key, value in pairs(DEFAULTS.settings) do
        if db.settings[key] == nil then db.settings[key] = value end
    end
    for key, value in pairs(DEFAULTS.profile) do
        if db.profile[key] == nil then db.profile[key] = value end
    end

    -- Rebuild the state machine from saved data (forward-compatible with schema changes).
    local saved = db.state or {}
    db.state = Matches.NewState()
    for key, decision in pairs(saved.decisions or {}) do
        db.state.decisions[key] = decision
    end
    for key in pairs(saved.incomingLikes or {}) do
        db.state.incomingLikes[key] = true
    end
    for key, match in pairs(saved.matches or {}) do
        db.state.matches[key] = match
    end
    db.version = DEFAULTS.version
    return db
end

local db

local callbacks = {
    OnCandidatesChanged = function()
        ns.UI.Refresh()
    end,
    OnMatch = function(name)
        Print(string.format(L.MATCH_FOUND, name, name))
        ns.UI.ShowMatches()
    end,
    OnIncomingLike = function(name)
        Print(string.format(L.INCOMING_LIKE, name, name))
        ns.UI.Refresh()
    end,
}

local function HandleCommand(input)
    local args = {}
    for word in tostring(input or ""):gmatch("%S+") do
        args[#args + 1] = word
    end
    local cmd = (args[1] or ""):lower()
    local target = args[2]

    if cmd == "" or cmd == "abrir" then
        ns.UI.Toggle()
    elseif cmd == "buscar" or cmd == "search" then
        local sent = ns.Comm.Discover()
        if sent > 0 then
            Print(L.SEARCH_STARTED)
        else
            Print(L.SEARCH_NONE)
        end
    elseif cmd == "estado" or cmd == "status" then
        local known = 0
        for _ in pairs(db.candidates) do known = known + 1 end
        local discovered = 0
        for _ in pairs(db.discovered) do discovered = discovered + 1 end
        Print(string.format(L.STATUS,
            db.settings.shareProfile and L.PUBLIC or L.PRIVATE,
            known, discovered, #Matches.GetMatches(db.state)))
    elseif cmd == "perfil" or cmd == "profile" then
        ns.UI.ShowProfile()
    elseif cmd == "matches" then
        ns.UI.ShowMatches()
    elseif cmd == "like" or cmd == "me-gusta" then
        if not target then Print(L.HELP); return end
        if Protocol.NormalizeName(target) == Protocol.NormalizeName(UnitName("player")) then
            Print(L.SELF_LIKE); return
        end
        local ok, result = ns.Comm.SendDecision(target, "LIKE")
        if not ok then
            Print(tostring(result))
        elseif result and result.mutual then
            ns.UI.ShowMatches()
        end
    elseif cmd == "pasar" or cmd == "pass" then
        if not target then Print(L.HELP); return end
        local ok, result = ns.Comm.SendDecision(target, "PASS")
        if not ok then Print(tostring(result)) end
    elseif cmd == "limpiar" then
        Matches.Reset(db.state)
        Print(L.CLEARED)
        ns.UI.Refresh()
    elseif cmd == "debug" then
        db.settings.debug = not db.settings.debug
        Print("debug:", tostring(db.settings.debug))
    elseif cmd == "ayuda" or cmd == "help" then
        Print(L.HELP)
    else
        Print(L.HELP)
    end
end

SLASH_SOULBOUND1 = "/soulbound"
SLASH_SOULBOUND2 = "/sb"
SlashCmdList["SOULBOUND"] = HandleCommand

local eventFrame = CreateFrame("Frame", "SoulboundCoreFrame")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
eventFrame:RegisterEvent("GUILD_ROSTER_UPDATE")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
eventFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then
        db = InitDatabase()
        ns.Comm.Init(db, callbacks)
        ns.UI.Init(db)

        if type(C_Timer) == "table" and type(C_Timer.NewTicker) == "function" then
            C_Timer.NewTicker(db.settings.broadcastInterval or 300, function()
                ns.Comm.BroadcastProfile(false)
            end)
        end

        -- First run: make the addon visible and explain the opt-in flow.
        if not db.settings.seenIntro then
            db.settings.seenIntro = true
            Print(L.INTRO)
            ns.UI.Toggle("discover")
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        if db then ns.Comm.BroadcastProfile(false) end
    elseif event == "GROUP_ROSTER_UPDATE" or event == "GUILD_ROSTER_UPDATE"
        or event == "ZONE_CHANGED_NEW_AREA" then
        if db then ns.Comm.BroadcastProfile(false) end
    end
end)
