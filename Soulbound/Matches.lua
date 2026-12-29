-- Pure Lua match state machine. No WoW API calls: unit-testable outside the client.
local ADDON_NAME, ns = ...

local Matches = {}

local NormalizeName = function(name)
    if not name then return nil end
    return (tostring(name):gsub("%-.*$", ""):lower())
end

function Matches.NewState()
    return {
        decisions = {},     -- normalizedName -> "LIKE" | "PASS"
        incomingLikes = {}, -- normalizedName -> true
        matches = {},       -- normalizedName -> { name = displayName, since = timestamp }
    }
end

function Matches.IsMatched(state, name)
    local key = NormalizeName(name)
    return key ~= nil and state.matches[key] ~= nil
end

function Matches.GetMatches(state)
    local list = {}
    for _, match in pairs(state.matches) do
        list[#list + 1] = match
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

function Matches.GetDecision(state, name)
    local key = NormalizeName(name)
    return key and state.decisions[key] or nil
end

-- Called when the local player likes or passes on someone.
-- Returns { mutual = boolean, name = displayName }.
function Matches.Decide(state, name, decision, now)
    if decision ~= "LIKE" and decision ~= "PASS" then
        return nil, "invalid decision"
    end
    local key = NormalizeName(name)
    if not key then return nil, "invalid name" end

    state.decisions[key] = decision
    if decision == "PASS" then
        state.incomingLikes[key] = nil
        return { mutual = false, name = name }
    end

    if state.incomingLikes[key] then
        state.incomingLikes[key] = nil
        state.matches[key] = state.matches[key] or { name = name, since = now or os.time() }
        return { mutual = true, name = name }
    end

    return { mutual = false, name = name }
end

-- Called when a remote LIKE arrives. Returns { mutual = boolean, name = displayName }.
function Matches.ReceiveLike(state, name, now)
    local key = NormalizeName(name)
    if not key then return nil, "invalid name" end

    if state.decisions[key] == "LIKE" then
        state.incomingLikes[key] = nil
        state.matches[key] = state.matches[key] or { name = name, since = now or os.time() }
        return { mutual = true, name = name }
    end

    if state.decisions[key] ~= "PASS" then
        state.incomingLikes[key] = true
        return { mutual = false, name = name }
    end

    return { mutual = false, name = name, ignored = true }
end

function Matches.RecordMatch(state, name, now)
    local key = NormalizeName(name)
    if not key then return nil end
    state.matches[key] = state.matches[key] or { name = name, since = now or os.time() }
    state.decisions[key] = "LIKE"
    state.incomingLikes[key] = nil
    return state.matches[key]
end

function Matches.Reset(state)
    state.decisions = {}
    state.incomingLikes = {}
    state.matches = {}
end

if ns then ns.Matches = Matches end
return Matches
