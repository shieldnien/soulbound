local ADDON_NAME, ns = ...

local Protocol = ns.Protocol
local Matches = ns.Matches
local Zone = ns.Zone

local Comm = {}

local PREFIX = Protocol.PREFIX
local GROUP_CHANNELS = {
    GUILD = true, OFFICER = true, PARTY = true, RAID = true,
    INSTANCE_CHAT = true, BATTLEGROUND = true,
}

local db
local callbacks = {}
local frame
local lastReply = {}
local lastBeacon = 0
local lastZoneChange = 0
local currentZone = ""

local beacon = {
    mode = "unknown",   -- "channel" | "say" | "unavailable" | "restricted" | "unknown"
    detail = "",
}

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

local function SendPayload(messageType, payload, chatType, target, plain)
    if IsRestricted() then return false, "lockdown" end
    if type(C_ChatInfo) ~= "table" then return false, "missing C_ChatInfo" end

    local player = (type(UnitName) == "function") and UnitName("player") or "Unknown"
    local msg, err = Protocol.Encode(messageType, player, payload)
    if not msg then return false, err end

    local useLogged = (plain == true) and type(C_ChatInfo.SendAddonMessageLogged) == "function"
    local send = useLogged and C_ChatInfo.SendAddonMessageLogged or C_ChatInfo.SendAddonMessage
    if type(send) ~= "function" then return false, "missing send API" end

    local result = send(PREFIX, msg, chatType, target)
    local ok = (result == nil) or (result == 0)
        or (type(Enum) == "table" and type(Enum.SendAddonMessageResult) == "table"
            and result == Enum.SendAddonMessageResult.Success)
    if not ok then
        Debug("send failed", messageType, chatType, tostring(target), tostring(result))
    end
    return ok, result
end

-- Built-in zone channels are always IDs 1 (General) and 2 (Trade in cities).
-- Using numeric IDs avoids locale-dependent channel names; the zone filter on
-- incoming profiles guarantees that only people in the same area are shown.
local function GetLocalChannelIds()
    if type(GetChannelName) ~= "function" then return {} end
    local ids = {}
    for i = 1, 3 do
        local id, name, _, isCommunity = GetChannelName(i)
        if id == i and type(name) == "string" and name ~= "" and not isCommunity then
            ids[#ids + 1] = i
        end
    end
    return ids
end

-- Sends one silent, opt-in presence beacon scoped to the current zone.
-- Never touches GUILD, PARTY, RAID or custom channels, and never sends PINGs.
function Comm.SendLocalHello(force)
    if not db.settings.shareProfile then return false, "not opted in" end
    if IsRestricted() then
        beacon.mode = "restricted"
        beacon.detail = "C_ChatInfo restringe los mensajes de addon en este reino/contexto"
        return false, beacon.detail
    end

    local now = time()
    local interval = db.settings.beaconInterval or 180
    if not force and Zone.ShouldBeacon(currentZone, currentZone, now, lastBeacon, interval) == false then
        return false, "throttled"
    end

    local payload = Protocol.SerializeProfile(ns.Profile.Build(db))

    -- Preferred: built-in local channels (General / Trade of the current zone).
    local ids = GetLocalChannelIds()
    if #ids > 0 then
        local sent, lastResult
        for _, id in ipairs(ids) do
            local ok, result = SendPayload("HELLO", payload, "CHANNEL", id, true)
            lastResult = result
            if ok then sent = true end
        end
        if sent then
            lastBeacon = now
            beacon.mode = "channel"
            beacon.detail = "canal local de zona (IDs " .. table.concat(ids, ",") .. ")"
            return true
        end
        beacon.detail = "CHANNEL devolvió " .. tostring(lastResult)
        Debug("local channel unavailable:", beacon.detail)
    else
        beacon.detail = "sin canales locales activos"
    end

    -- Fallback: /say-range addon message (proximity ~10 yards) if the client allows it.
    local ok, result = SendPayload("HELLO", payload, "SAY", nil, true)
    if ok then
        lastBeacon = now
        beacon.mode = "say"
        beacon.detail = "alcance /say (~10 yardas)"
        return true
    end

    beacon.mode = "unavailable"
    beacon.detail = (beacon.detail ~= "" and (beacon.detail .. "; ") or "")
        .. "SAY devolvió " .. tostring(result)
    return false, beacon.detail
end

function Comm.GetBeaconStatus()
    return beacon.mode, beacon.detail
end

function Comm.GetCurrentZone()
    return currentZone
end

-- Passive list of players whose nameplates are currently visible nearby.
-- Sends nothing; used only to show who is around and prioritise in-zone cards.
function Comm.NearbyPlayers()
    local names = {}
    if type(C_NamePlate) ~= "table" or type(C_NamePlate.GetNamePlates) ~= "function" then
        return names
    end
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    if not ok or type(plates) ~= "table" then return names end
    for _, plate in ipairs(plates) do
        local token = plate and plate.namePlateUnitToken
        if token and type(UnitIsPlayer) == "function" then
            local isPlayer = UnitIsPlayer(token)
            if isPlayer and not IsSecret(isPlayer) then
                local name = UnitName(token)
                if name and not IsSecret(name) and not IsSelf(name) then
                    local key = NormalizeSender(name)
                    if key then names[key] = name end
                end
            end
        end
    end
    return names
end

-- Called when the player enters another zone: forget out-of-zone profiles and
-- announce once in the new local area (never on guild/party channels).
function Comm.OnZoneChanged(zoneText)
    local newZone = zoneText or ((type(GetZoneText) == "function") and GetZoneText() or "")
    local changed = not Zone.Matches(currentZone, newZone)
    currentZone = newZone
    if changed then
        lastReply = {}
        local now = time()
        if (now - lastZoneChange) >= 15 then
            lastZoneChange = now
            lastBeacon = 0
        end
        for key, entry in pairs(db.candidates or {}) do
            local profileZone = (entry.profile and entry.profile.zone) or entry.zone
            if not Zone.Matches(profileZone, newZone) then
                db.candidates[key] = nil
            end
        end
        if callbacks.OnCandidatesChanged then callbacks.OnCandidatesChanged() end
    end
    if db.settings.shareProfile then
        Comm.SendLocalHello(false)
    end
end

local function SendProfile(chatType, target)
    if not db.settings.shareProfile then return false, "not opted in" end
    local payload = Protocol.SerializeProfile(ns.Profile.Build(db))
    return SendPayload("PROFILE", payload, chatType, target, true)
end

function Comm.SendDecision(target, decision)
    local key = Protocol.NormalizeName(target)
    if not key then return false, "invalid target" end
    if IsSelf(key) then return false, "self" end

    -- Private, one-to-one whisper only; no group/guild broadcast.
    local ok = SendPayload(decision, "", "WHISPER", target, false)
    if not ok then return false, "send failed" end

    local result = Matches.Decide(db.state, target, decision, time())
    if result and result.mutual then
        SendPayload("MATCH", "", "WHISPER", target, false)
        if callbacks.OnMatch then callbacks.OnMatch(result.name) end
    end
    return true, result
end

local function OnAddonMessage(prefix, text, channel, sender)
    if prefix ~= PREFIX then return end
    if IsSecret(text) then return end
    if IsSelf(sender) then return end

    local key = NormalizeSender(sender)
    if not key or db.blocked[key] then return end

    -- Never process group or guild addon traffic: discovery is strictly local.
    if GROUP_CHANNELS[channel] then return end

    local msg, err = Protocol.Decode(text)
    if not msg then
        Debug("ignored message from", sender, err)
        return
    end

    local now = time()
    if msg.type == "HELLO" or msg.type == "PROFILE" then
        local profile, perr = Protocol.DeserializeProfile(msg.payload)
        if not profile then
            Debug("bad profile from", sender, perr)
            return
        end
        -- Hard locality rule: only people reporting the same local zone.
        if not Zone.Matches(profile.zone, currentZone) then
            Debug("ignored out-of-zone profile from", sender, profile.zone)
            return
        end
        profile.name = profile.name ~= "" and profile.name or msg.sender
        db.candidates[key] = {
            name = msg.sender,
            profile = profile,
            lastSeen = now,
            source = channel,
        }
        if callbacks.OnCandidatesChanged then callbacks.OnCandidatesChanged() end

        if msg.type == "HELLO" and db.settings.shareProfile
            and (now - (lastReply[key] or 0)) >= 60 then
            lastReply[key] = now
            SendProfile("WHISPER", sender)
        end

    elseif msg.type == "LIKE" then
        -- Only accept likes from in-zone candidates or people we already liked.
        if not db.candidates[key] and Matches.GetDecision(db.state, msg.sender) ~= "LIKE" then
            Debug("ignored unsolicited LIKE from", sender)
            return
        end
        local result = Matches.ReceiveLike(db.state, msg.sender, now)
        if result and result.mutual then
            SendPayload("MATCH", "", "WHISPER", sender, false)
            if callbacks.OnMatch then callbacks.OnMatch(result.name) end
        elseif result and not result.ignored then
            if callbacks.OnIncomingLike then callbacks.OnIncomingLike(result.name) end
        end

    elseif msg.type == "MATCH" then
        if not db.candidates[key] and Matches.GetDecision(db.state, msg.sender) ~= "LIKE" then
            return
        end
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
    frame:SetScript("OnEvent", function(_, event, ...)
        if event == "CHAT_MSG_ADDON" then
            OnAddonMessage(...)
        end
    end)
end

if ns then ns.Comm = Comm end
return Comm
