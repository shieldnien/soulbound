local ADDON_NAME, ns = ...

local Protocol = ns.Protocol
local Matches = ns.Matches

local Comm = {}

local PREFIX = Protocol.PREFIX
local db
local callbacks = {}
local lastBroadcast = 0
local lastReply = {}
local lastPing = {}
local frame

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

local function NormalizeSender(sender)
    local name = sender or ""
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

-- Sends a player-authored profile as logged plain text (reportable).
local function SendProfile(chatType, target)
    if not db.settings.shareProfile then return false, "not opted in" end
    local payload = Protocol.SerializeProfile(ns.Profile.Build(db))
    return SendPayload("PROFILE", payload, chatType, target, true)
end

function Comm.BroadcastProfile(force)
    if not db.settings.shareProfile then return false, "not opted in" end
    local now = time()
    local interval = db.settings.broadcastInterval or 300
    if not force and (now - lastBroadcast) < interval then return false, "throttled" end

    local payload = Protocol.SerializeProfile(ns.Profile.Build(db))
    local channels = {}

    if type(IsInGuild) == "function" and IsInGuild() then
        channels[#channels + 1] = "GUILD"
    end
    if type(IsInRaid) == "function" and IsInRaid() then
        channels[#channels + 1] = "INSTANCE_CHAT"
    elseif type(IsInGroup) == "function" and IsInGroup() then
        channels[#channels + 1] = "PARTY"
    end

    if #channels == 0 then return false, "no channel" end
    local sent = false
    for _, channel in ipairs(channels) do
        if SendPayload("HELLO", payload, channel, nil, true) then sent = true end
    end
    if sent then lastBroadcast = now end
    return sent
end

function Comm.SendDecision(target, decision)
    local key = Protocol.NormalizeName(target)
    if not key then return false, "invalid target" end
    if IsSelf(key) then return false, "self" end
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
    if type(issecretvalue) == "function" and issecretvalue(text) then return end
    if IsSelf(sender) then return end

    local key = NormalizeSender(sender)
    if not key or db.blocked[key] then return end

    local msg, err = Protocol.Decode(text)
    if not msg then
        Debug("ignored message from", sender, err)
        return
    end

    local now = time()
    db.discovered = db.discovered or {}
    db.discovered[key] = {
        name = msg.sender,
        lastSeen = now,
        hasAddon = true,
        shared = false,
    }

    if msg.type == "HELLO" or msg.type == "PROFILE" then
        local profile, perr = Protocol.DeserializeProfile(msg.payload)
        if not profile then
            Debug("bad profile from", sender, perr)
            return
        end
        profile.name = profile.name ~= "" and profile.name or msg.sender
        db.candidates[key] = {
            name = msg.sender,
            profile = profile,
            lastSeen = now,
            source = channel,
        }
        db.discovered[key].shared = true
        if callbacks.OnCandidatesChanged then callbacks.OnCandidatesChanged() end

        -- Answer HELLO with our own profile so both sides get a card.
        if msg.type == "HELLO" and db.settings.shareProfile
            and (now - (lastReply[key] or 0)) >= 60 then
            lastReply[key] = now
            SendProfile("WHISPER", sender)
        end

    elseif msg.type == "PING" then
        -- Reply without leaking any personal data unless the player opted in.
        if db.settings.shareProfile and (now - (lastReply[key] or 0)) >= 60 then
            lastReply[key] = now
            SendProfile("WHISPER", sender)
        elseif (now - (lastReply[key] or 0)) >= 60 then
            lastReply[key] = now
            SendPayload("ACK", "private", "WHISPER", sender, false)
        end
        if callbacks.OnCandidatesChanged then callbacks.OnCandidatesChanged() end

    elseif msg.type == "ACK" then
        db.discovered[key].shared = (msg.payload == "public")
        if callbacks.OnCandidatesChanged then callbacks.OnCandidatesChanged() end

    elseif msg.type == "LIKE" then
        local result = Matches.ReceiveLike(db.state, msg.sender, now)
        if result and result.mutual then
            SendPayload("MATCH", "", "WHISPER", sender, false)
            if callbacks.OnMatch then callbacks.OnMatch(result.name) end
        elseif result and not result.ignored then
            if callbacks.OnIncomingLike then callbacks.OnIncomingLike(result.name) end
        end

    elseif msg.type == "MATCH" then
        local match = Matches.RecordMatch(db.state, msg.sender, now)
        if match and callbacks.OnMatch then callbacks.OnMatch(match.name) end

    elseif msg.type == "PASS" then
        Debug("received PASS from", sender)
    end
end

local function CollectGroupNames(names)
    if type(GetNumGroupMembers) ~= "function" then return end
    local count = GetNumGroupMembers() or 0
    if type(IsInRaid) == "function" and IsInRaid() then
        for i = 1, count do
            if type(GetRaidRosterInfo) == "function" then
                local name, _, _, _, _, _, _, online = GetRaidRosterInfo(i)
                if name and online then names[name] = true end
            end
        end
    else
        for i = 1, count - 1 do
            local name = (type(UnitName) == "function") and UnitName("party" .. i) or nil
            if name then names[name] = true end
        end
    end
end

local function CollectGuildNames(names)
    if type(GetNumGuildMembers) ~= "function" or type(GetGuildRosterInfo) ~= "function" then return end
    if type(C_GuildInfo) == "table" and type(C_GuildInfo.GuildRoster) == "function" then
        C_GuildInfo.GuildRoster()
    end
    local count = GetNumGuildMembers() or 0
    for i = 1, math.min(count, 200) do
        local name, _, _, _, _, _, _, online = GetGuildRosterInfo(i)
        if name and online then names[name] = true end
    end
end

-- Actively asks guild/party/raid members whether they run Soulbound.
-- Respects privacy: opted-out players answer ACK (no profile data), never PROFILE.
function Comm.Discover()
    local names = {}
    CollectGroupNames(names)
    CollectGuildNames(names)

    local now = time()
    local queue = {}
    for name in pairs(names) do
        local key = Protocol.NormalizeName(name)
        if key and not IsSelf(key) and not (db.blocked and db.blocked[key])
            and (now - (lastPing[key] or 0)) >= 600 then
            lastPing[key] = now
            queue[#queue + 1] = name
            if #queue >= 40 then break end
        end
    end

    if db.settings.shareProfile then
        Comm.BroadcastProfile(true)
    end
    if #queue == 0 then return 0 end

    local function Flush(index)
        for i = index, math.min(index + 3, #queue) do
            SendPayload("PING", "", "WHISPER", queue[i], false)
        end
        local nextIndex = index + 4
        if nextIndex <= #queue and type(C_Timer) == "table" and type(C_Timer.NewTimer) == "function" then
            C_Timer.NewTimer(0.4, function() Flush(nextIndex) end)
        elseif nextIndex <= #queue then
            for i = nextIndex, #queue do
                SendPayload("PING", "", "WHISPER", queue[i], false)
            end
        end
    end
    Flush(1)
    return #queue
end

function Comm.Init(database, hooks)
    db = database
    callbacks = hooks or {}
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
