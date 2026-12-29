-- Pure Lua protocol module. No WoW API calls: unit-testable outside the client.
local ADDON_NAME, ns = ...

local Protocol = {}

Protocol.PREFIX = "Soulbound" -- max 16 bytes
Protocol.VERSION = 1
Protocol.MAX_MESSAGE = 255    -- C_ChatInfo.SendAddonMessage hard limit
Protocol.FIELD_SEP = "|"

local TYPES = {
    HELLO = true,   -- "I'm here, here is my public profile"
    PROFILE = true, -- direct profile reply
    PING = true,    -- "Do you run Soulbound?"
    ACK = true,     -- "Yes, I run it" (payload: public | private)
    LIKE = true,
    PASS = true,
    MATCH = true,   -- confirmation of a mutual like
}

local PROFILE_FIELDS = {
    "name", "level", "class", "race", "faction",
    "zone", "guild", "lookingFor", "interests", "bio",
}

-- Optional 11th field appended for backward compatibility.
local PROFILE_EXTRA_FIELDS = { "classFile" }

-- Replaces control characters and protocol delimiters with spaces.
function Protocol.Sanitize(value, maxLen)
    if value == nil then return "" end
    local s = tostring(value)
    s = s:gsub("[%z\1-\31\127]", " ")
    s = s:gsub("[|~;]", " ")
    s = s:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if maxLen and #s > maxLen then
        s = s:sub(1, maxLen)
    end
    return s
end

function Protocol.NormalizeName(name)
    if not name then return nil end
    local cleaned = Protocol.Sanitize(name, 64)
    -- Sender arrives as "Name-Realm" in cross-realm contexts.
    cleaned = cleaned:gsub("%-.*$", "")
    if cleaned == "" then return nil end
    return cleaned:lower()
end

function Protocol.Encode(messageType, sender, payload)
    if not TYPES[messageType] then return nil, "invalid type" end
    local from = Protocol.Sanitize(sender, 64)
    if from == "" then return nil, "invalid sender" end
    local body = Protocol.Sanitize(payload or "", Protocol.MAX_MESSAGE)
    local msg = table.concat({ tostring(Protocol.VERSION), messageType, from, body }, Protocol.FIELD_SEP)
    if #msg > Protocol.MAX_MESSAGE then
        return nil, "message too long"
    end
    return msg
end

function Protocol.Decode(raw)
    if type(raw) ~= "string" or raw == "" then return nil, "empty message" end
    if raw:find("%z") then return nil, "null byte" end
    if #raw > Protocol.MAX_MESSAGE then return nil, "message too long" end

    local fields = {}
    local start = 1
    for i = 1, 3 do
        local sep = raw:find(Protocol.FIELD_SEP, start, true)
        if not sep then return nil, "malformed message" end
        fields[i] = raw:sub(start, sep - 1)
        start = sep + 1
    end
    fields[4] = raw:sub(start)

    local version = tonumber(fields[1])
    if version ~= Protocol.VERSION then return nil, "unsupported version" end
    if not TYPES[fields[2]] then return nil, "unknown type" end
    local sender = Protocol.Sanitize(fields[3], 64)
    if sender == "" then return nil, "invalid sender" end

    return {
        version = version,
        type = fields[2],
        sender = sender,
        payload = fields[4],
    }
end

function Protocol.SerializeProfile(profile)
    if type(profile) ~= "table" then return nil, "invalid profile" end
    local values = {}
    for i, key in ipairs(PROFILE_FIELDS) do
        local maxLen = (key == "bio") and 100 or (key == "interests" or key == "lookingFor") and 40 or 40
        values[i] = Protocol.Sanitize(profile[key], maxLen)
    end
    for i, key in ipairs(PROFILE_EXTRA_FIELDS) do
        values[#PROFILE_FIELDS + i] = Protocol.Sanitize(profile[key], 24)
    end
    local payload = table.concat(values, "~")
    if #payload > 200 then
        -- Shrink bio first, then interests, to fit within the addon message limit.
        values[10] = values[10]:sub(1, math.max(0, #values[10] - (#payload - 200)))
        payload = table.concat(values, "~")
    end
    return payload
end

function Protocol.DeserializeProfile(payload)
    if type(payload) ~= "string" then return nil, "invalid payload" end
    local parts = {}
    local start = 1
    while true do
        local sep = payload:find("~", start, true)
        if not sep then
            parts[#parts + 1] = payload:sub(start)
            break
        end
        parts[#parts + 1] = payload:sub(start, sep - 1)
        start = sep + 1
    end

    if #parts < #PROFILE_FIELDS then return nil, "malformed profile" end

    local profile = {}
    for i, key in ipairs(PROFILE_FIELDS) do
        profile[key] = Protocol.Sanitize(parts[i])
    end
    for i, key in ipairs(PROFILE_EXTRA_FIELDS) do
        profile[key] = Protocol.Sanitize(parts[#PROFILE_FIELDS + i])
    end
    profile.level = tonumber(profile.level) or 1
    if profile.name == "" then return nil, "missing name" end
    return profile
end

if ns then ns.Protocol = Protocol end
return Protocol
