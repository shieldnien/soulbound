local ADDON_NAME, ns = ...

local Profile = {}

-- Reads public character facts from the Forever (mainline) client API.
function Profile.Snapshot()
    local name = (type(UnitName) == "function") and UnitName("player") or "Unknown"
    local level = (type(UnitLevel) == "function") and UnitLevel("player") or 1
    local class = ""
    local classFile = ""
    local race = ""
    local faction = ""

    if type(UnitClass) == "function" then
        local localized, file = UnitClass("player")
        class = localized or ""
        classFile = file or ""
    end
    if type(UnitRace) == "function" then
        race = select(1, UnitRace("player")) or ""
    end
    if type(UnitFactionGroup) == "function" then
        faction = UnitFactionGroup("player") or ""
    end

    return {
        name = name or "Unknown",
        level = level or 1,
        class = class,
        classFile = classFile,
        race = race,
        faction = faction,
        zone = (type(GetZoneText) == "function") and (GetZoneText() or "") or "",
        guild = (type(GetGuildInfo) == "function") and (GetGuildInfo("player") or "") or "",
        lookingFor = "",
        interests = "",
        bio = "",
    }
end

-- Merges the player's saved opt-in fields over the live character facts.
function Profile.Build(db)
    local profile = Profile.Snapshot()
    local custom = (type(db) == "table" and type(db.profile) == "table") and db.profile or {}
    profile.bio = custom.bio or ""
    profile.interests = custom.interests or ""
    profile.lookingFor = custom.lookingFor or ""
    return profile
end

if ns then ns.Profile = Profile end
return Profile
