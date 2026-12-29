local ADDON_NAME, ns = ...

local L = ns.L
local Protocol = ns.Protocol
local Matches = ns.Matches

local DEFAULTS = {
    version = 4,
    settings = {
        shareProfile = true, -- opt-out, shared only privately one-to-one with nearby players
        debug = false,
        seenIntro = false,
    },
    profile = {
        bio = "",
        interests = "",
        lookingFor = "",
    },
    candidates = {},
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
    for key, like in pairs(saved.incomingLikes or {}) do
        if type(like) == "table" then
            db.state.incomingLikes[key] = { name = like.name or key, since = like.since or 0 }
        elseif like then
            -- Migration from older schema where incomingLikes stored booleans.
            db.state.incomingLikes[key] = { name = key, since = 0 }
        end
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
    OnNearbyChanged = function()
        ns.UI.Refresh()
    end,
    OnMatch = function(name)
        Print(string.format(L.MATCH_OPEN_CHAT, name))
        ns.UI.ShowMatches()
        ns.UI.OpenWhisper(name)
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
    elseif cmd == "estado" or cmd == "status" then
        local zone = ns.Comm.GetCurrentZone()
        local inZone = ns.Zone.FilterByZone(db.candidates, zone)
        local known = 0
        for _ in pairs(inZone) do known = known + 1 end
        Print(string.format(L.STATUS,
            zone ~= "" and zone or L.STATUS_UNKNOWN,
            db.settings.shareProfile and L.PUBLIC or L.PRIVATE,
            #ns.Comm.GetNearby(), #Matches.GetIncomingLikes(db.state),
            known, #Matches.GetMatches(db.state)))
    elseif cmd == "perfil" or cmd == "profile" then
        ns.UI.ShowProfile()
    elseif cmd == "likes" or cmd == "me-gustas" then
        ns.UI.ShowLikes()
    elseif cmd == "prueba" or cmd == "test" then
        local version = "?"
        if type(C_AddOns) == "table" and type(C_AddOns.GetAddOnMetadata) == "function" then
            version = tostring(C_AddOns.GetAddOnMetadata("Soulbound", "Version") or "?")
        end
        Print("Soulbound versión:", version, "· DB:", tostring(db.version))
        for _, line in ipairs(ns.UI.SelfTest()) do
            Print(line)
        end
        Print("Si NO ves una barra rosa con texto arriba al centro, la UI de Forever no está renderizando fuentes/texturas de esta forma: copia estas líneas y envíamelas.")
        Print("Si SÍ ves la barra rosa: cierra ese test con /reload y dime si la ventana de /sb sigue vacía.")
    elseif cmd == "demo" then
        ns.Comm.SetDemoMode(true)
        local name = "Prueba"
        local key = Protocol.NormalizeName(name)
        local zone = ns.Comm.GetCurrentZone()
        db.state.decisions[key] = nil
        db.state.matches[key] = nil
        db.state.incomingLikes[key] = nil
        ns.Comm.AddDemoNearby(name)
        db.candidates[key] = {
            name = name,
            profile = {
                name = name, level = 42, class = "Paladín", race = "Humano",
                faction = "Alianza", zone = zone ~= "" and zone or "Forjaz",
                guild = "Gremio de prueba", lookingFor = "Amigos, dungeons",
                interests = "Roleplay, explorar",
                bio = "Perfil de demostración local. No se envía nada a nadie.",
            },
            lastSeen = time(), source = "DEMO",
        }
        Matches.ReceiveLike(db.state, name, time())
        Print("Modo demo activo: sin envíos reales. Mira 'Cerca' y 'Me gustas (1)', devuelve el like para ver el match y el susurro.")
        ns.UI.Toggle("discover")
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
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
eventFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then
        db = InitDatabase()
        local ok, err = pcall(function()
            ns.Comm.Init(db, callbacks)
            ns.UI.Init(db)
        end)
        if not ok then
            Print("error al inicializar la interfaz:", tostring(err))
            return
        end

        if not db.settings.seenIntro then
            db.settings.seenIntro = true
            Print(L.INTRO)
            ns.UI.Toggle("discover")
        end

    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        if db then
            local zoneText = (type(GetZoneText) == "function") and GetZoneText() or ""
            ns.Comm.OnZoneChanged(zoneText)
        end
    end
end)
