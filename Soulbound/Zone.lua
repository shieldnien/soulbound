-- Pure Lua zone helpers. No WoW API calls: unit-testable outside the client.
local ADDON_NAME, ns = ...

local Zone = {}

function Zone.Normalize(zone)
    if not zone then return "" end
    return (tostring(zone):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", ""):lower())
end

function Zone.Matches(a, b)
    local na, nb = Zone.Normalize(a), Zone.Normalize(b)
    return na ~= "" and na == nb
end

-- Keeps only candidates whose reported zone matches the current local zone.
function Zone.FilterByZone(candidates, currentZone)
    local result = {}
    if Zone.Normalize(currentZone) == "" then return result end
    for key, entry in pairs(candidates or {}) do
        local profile = entry and entry.profile or {}
        local zone = entry.zone or profile.zone
        if Zone.Matches(zone, currentZone) then
            result[key] = entry
        end
    end
    return result
end

if ns then ns.Zone = Zone end
return Zone
