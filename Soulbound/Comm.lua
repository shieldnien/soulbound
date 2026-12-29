local ADDON_NAME, ns = ...

local Protocol = ns.Protocol
local Matches = ns.Matches
local Zone = ns.Zone

local Comm = {}

local PREFIX = Protocol.PREFIX
local NEARBY_TTL = 15 -- seconds before a seen player stops counting as nearby

local db
local callbacks = {}
local frame
local lastReply = {}
local currentZone = ""
local nearby = {} -- normalizedName -> { name, lastSeen, demo? }
local demoMode = false -- solo testing: never sends real addon messages

local function Debug(...)
    if db and db.settings and db.settings.debug then
        print("|cffFF6B9DSoulbound [debug]:|r", ...)
    end
end

local function IsRestricted()
    if type(C_ChatInfo) ~= "table" then return true end
    if type(C_ChatInfo.InChatMessagingLockdown) == "function" and C_ChatInfo.InChatMessagingLockdown() then
        return true
    end
    if type(C_ChatInfo.AreOutgoingAddonChatMessagesRestricted) == "function"
        and C_ChatInfo.AreOutgoingAddonChatMessagesRestricted() then
        return true
    end
    return false
end

local function IsSecret(value)
    return type(issecretvalue) == "function" and issecretvalue(value)
end

local function NormalizeSender(sender)
    local name = sender or ""
    if IsSecret(name) then return nil end
    if type(Ambiguate) == "function" then
        name = Ambiguate(name, "none")
    end
    return Protocol.NormalizeName(name)
end

local function IsSelf(name)
    local player = (type(UnitName) == "function") and UnitName("player") or ""
    return NormalizeSender(name) == Protocol.NormalizeName(player)
end

function Comm.SetDemoMode(enabled)
    demoMode = enabled and true or false
end

local function SendPayload(messageType, payload, target, plain)
    if demoMode then
        Debug("[demo] sin envío real:", messageType, tostring(target))
        return true, 0
    end
    if IsRestricted() then return false, "lockdown" end
    if type(C_ChatInfo) ~= "table" then return false, "missing C_ChatInfo" end

    local player = (type(UnitName) == "function") and UnitName("player") or "Unknown"
    local msg, err = Protocol.Encode(messageType, player, payload)
    if not msg then return false, err end

    local useLogged = (plain == true) and type(C_ChatInfo.SendAddonMessageLogged) == "function"
    local send = useLogged and C_ChatInfo.SendAddonMessageLogged or C_ChatInfo.SendAddonMessage
    if type(send) ~= "function" then return false, "missing send API" end

    -- Only private whispers are ever sent: no channel, guild, party or /say traffic.
    local result = send(PREFIX, msg, "WHISPER", target)
    local ok = (result == nil) or (result == 0)
        or (type(Enum) == "table" and type(Enum.SendAddonMessageResult) == "table"
            and result == Enum.SendAddonMessageResult.Success)
    if not ok then
        Debug("whisper failed", messageType, tostring(target), tostring(result))
    end
    return ok, result
end

local function NoteNearby(name, now)
    if not name or IsSecret(name) then return end
    if type(UnitIsPlayer) == "function" then
        local isPlayer = UnitIsPlayer(name)
        if IsSecret(isPlayer) or not isPlayer then return end
    end
    if IsSelf(name) then return end
    local key = NormalizeSender(name)
    if not key or (db.blocked and db.blocked[key]) then return end
    nearby[key] = { name = (type(Ambiguate) == "function") and Ambiguate(name, "none") or name, lastSeen = now }
end

-- Passively reads who is physically around: visible nameplates, target and mouseover.
-- Sends nothing at all.
function Comm.ScanNearby()
    local now = time()
    if type(C_NamePlate) == "table" and type(C_NamePlate.GetNamePlates) == "function" then
        local ok, plates = pcall(C_NamePlate.GetNamePlates)
        if ok and type(plates) == "table" then
            for _, plate in ipairs(plates) do
                local token = plate and plate.namePlateUnitToken
                if token then
                    local unitName = UnitName(token)
                    if unitName and not IsSecret(unitName) then
                        NoteNearby(unitName, now)
                    end
                end
            end
        end
    end
    for _, token in ipairs({ "target", "mouseover" }) do
        if type(UnitExists) == "function" and UnitExists(token) then
            local unitName = UnitName(token)
            if unitName and not IsSecret(unitName) then
                NoteNearby(unitName, now)
            end
        end
    end
    for key, entry in pairs(nearby) do
        if not entry.demo and (now - entry.lastSeen) > NEARBY_TTL then
            nearby[key] = nil
        end
    end
    if callbacks.OnNearbyChanged then callbacks.OnNearbyChanged() end
end

-- Injects a fake nearby player for /sb demo (no addon messages are sent).
function Comm.AddDemoNearby(name)
    local key = Protocol.NormalizeName(name)
    if not key then return end
    nearby[key] = { name = name, lastSeen = time(), demo = true }
    if callbacks.OnNearbyChanged then callbacks.OnNearbyChanged() end
end

function Comm.GetNearby()
    local list = {}
    for key, entry in pairs(nearby) do
        list[#list + 1] = { key = key, name = entry.name, lastSeen = entry.lastSeen }
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

function Comm.IsNearby(name)
    local key = Protocol.NormalizeName(name)
    return key ~= nil and nearby[key] ~= nil
end

function Comm.GetCurrentZone()
    return currentZone
end

-- Called on zone change: forget out-of-zone profiles and nearby players. Sends nothing.
function Comm.OnZoneChanged(zoneText)
    local newZone = zoneText or ((type(GetZoneText) == "function") and GetZoneText() or "")
    if not Zone.Matches(currentZone, newZone) then
        currentZone = newZone
        nearby = {}
        lastReply = {}
        for key, entry in pairs(db.candidates or {}) do
            local profileZone = (entry.profile and entry.profile.zone) or entry.zone
            if not Zone.Matches(profileZone, newZone) then
                db.candidates[key] = nil
            end
        end
        if callbacks.OnCandidatesChanged then callbacks.OnCandidatesChanged() end
    end
end

-- One-to-one private profile share, triggered only by an explicit user action.
function Comm.SendProfile(target)
    if not db.settings.shareProfile then return false, "not opted in" end
    local key = Protocol.NormalizeName(target)
    if not key or IsSelf(key) then return false, "invalid target" end
    local payload = Protocol.SerializeProfile(ns.Profile.Build(db))
    return SendPayload("PROFILE", payload, target, true)
end

function Comm.SendDecision(target, decision)
    local key = Protocol.NormalizeName(target)
    if not key then return false, "invalid target" end
    if IsSelf(key) then return false, "self" end

    -- Like carries our profile so the other player gets a card with the like.
    if decision == "LIKE" and db.settings.shareProfile then
        Comm.SendProfile(target)
    end
    local ok = SendPayload(decision, "", target, false)
    if not ok then return false, "send failed" end

    local result = Matches.Decide(db.state, target, decision, time())
    if result and result.mutual then
        SendPayload("MATCH", "", target, false)
        if callbacks.OnMatch then callbacks.OnMatch(result.name) end
    end
    return true, result
end

local function IsKnownContact(key, sender)
    return nearby[key] ~= nil
        or db.candidates[key] ~= nil
        or Matches.GetDecision(db.state, sender) ~= nil
        or Matches.HasIncomingLike(db.state, sender)
end

local function OnAddonMessage(prefix, text, channel, sender)
    -- Strict: private whispers only. Never read or answer channel/group/guild traffic.
    if prefix ~= PREFIX or channel ~= "WHISPER" then return end
    if IsSecret(text) then return end
    if IsSelf(sender) then return end

    local key = NormalizeSender(sender)
    if not key or db.blocked[key] then return end

    local msg, err = Protocol.Decode(text)
    if not msg then
        Debug("ignored message from", sender, err)
        return
    end

    local now = time()
    if msg.type == "PROFILE" or msg.type == "HELLO" then
        if not IsKnownContact(key, msg.sender) then
            Debug("ignored profile from non-nearby player", sender)
            return
        end
        local profile, perr = Protocol.DeserializeProfile(msg.payload)
        if not profile then
            Debug("bad profile from", sender, perr)
            return
        end
        if not Zone.Matches(profile.zone, currentZone) then
            Debug("ignored out-of-zone profile from", sender, profile.zone)
            return
        end
        profile.name = profile.name ~= "" and profile.name or msg.sender
        db.candidates[key] = {
            name = msg.sender,
            profile = profile,
            lastSeen = now,
            source = "WHISPER",
        }
        if callbacks.OnCandidatesChanged then callbacks.OnCandidatesChanged() end

        -- Reply privately once so both sides have a card; no broadcast.
        if db.settings.shareProfile and (now - (lastReply[key] or 0)) >= 60 then
            lastReply[key] = now
            Comm.SendProfile(sender)
        end

    elseif msg.type == "LIKE" then
        if not IsKnownContact(key, msg.sender) then
            Debug("ignored unsolicited LIKE from", sender)
            return
        end
        local result = Matches.ReceiveLike(db.state, msg.sender, now)
        if result and result.mutual then
            SendPayload("MATCH", "", msg.sender, false)
            if callbacks.OnMatch then callbacks.OnMatch(result.name) end
        elseif result and not result.ignored then
            if callbacks.OnIncomingLike then callbacks.OnIncomingLike(result.name) end
        end

    elseif msg.type == "MATCH" then
        if not IsKnownContact(key, msg.sender) then return end
        local match = Matches.RecordMatch(db.state, msg.sender, now)
        if match and callbacks.OnMatch then callbacks.OnMatch(match.name) end

    elseif msg.type == "PASS" then
        Debug("received PASS from", sender)
    end
end

function Comm.Init(database, hooks)
    db = database
    callbacks = hooks or {}
    currentZone = (type(GetZoneText) == "function") and (GetZoneText() or "") or ""

    if type(C_ChatInfo) == "table" and type(C_ChatInfo.RegisterAddonMessagePrefix) == "function" then
        C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    end

    frame = frame or CreateFrame("Frame", "SoulboundCommFrame")
    frame:RegisterEvent("CHAT_MSG_ADDON")
    frame:RegisterEvent("PLAYER_TARGET_CHANGED")
    frame:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
    frame:SetScript("OnEvent", function(_, event, ...)
        if event == "CHAT_MSG_ADDON" then
            OnAddonMessage(...)
        elseif event == "PLAYER_TARGET_CHANGED" or event == "UPDATE_MOUSEOVER_UNIT" then
            Comm.ScanNearby()
        end
    end)

    if type(C_Timer) == "table" and type(C_Timer.NewTicker) == "function" then
        C_Timer.NewTicker(1, Comm.ScanNearby)
    end
end

if ns then ns.Comm = Comm end
return Comm
