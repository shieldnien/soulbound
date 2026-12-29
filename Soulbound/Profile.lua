local ADDON_NAME, ns = ...

local Profile = {}

local CLASS_TOKEN = {
    -- enUS
    ["Warrior"] = "WARRIOR", ["Paladin"] = "PALADIN", ["Hunter"] = "HUNTER", ["Rogue"] = "ROGUE",
    ["Priest"] = "PRIEST", ["Death Knight"] = "DEATHKNIGHT", ["Shaman"] = "SHAMAN", ["Mage"] = "MAGE",
    ["Warlock"] = "WARLOCK", ["Druid"] = "DRUID", ["Monk"] = "MONK",
    -- esES/esMX (male/female)
    ["Guerrero"] = "WARRIOR", ["Guerrera"] = "WARRIOR",
    ["Paladín"] = "PALADIN", ["Paladina"] = "PALADIN",
    ["Cazador"] = "HUNTER", ["Cazadora"] = "HUNTER",
    ["Pícaro"] = "ROGUE", ["Pícara"] = "ROGUE",
    ["Sacerdote"] = "PRIEST", ["Sacerdotisa"] = "PRIEST",
    ["Caballero de la Muerte"] = "DEATHKNIGHT", ["Caballero de la muerte"] = "DEATHKNIGHT",
    ["Chamán"] = "SHAMAN", ["Chamana"] = "SHAMAN",
    ["Mago"] = "MAGE", ["Maga"] = "MAGE",
    ["Brujo"] = "WARLOCK", ["Bruja"] = "WARLOCK",
    ["Druida"] = "DRUID",
    ["Monje"] = "MONK",
}

function Profile.ClassToken(profile)
    if type(profile) ~= "table" then return nil end
    local token = profile.classToken
    if type(token) == "string" and token ~= "" then return token end
    local class = profile.class
    if type(class) == "string" and class ~= "" then
        return CLASS_TOKEN[class]
    end
    return nil
end

-- Reads public character facts from the Forever (mainline) client API.
function Profile.Snapshot()
    local name = (type(UnitName) == "function") and UnitName("player") or "Unknown"
    local level = (type(UnitLevel) == "function") and UnitLevel("player") or 1
    local class, classToken = "", ""
    local race = ""
    local faction = ""

    if type(UnitClass) == "function" then
        local n, t = UnitClass("player")
        class = n or ""
        classToken = t or ""
    end
    if type(UnitRace) == "function" then
        race = select(1, UnitRace("player")) or ""
    end
    if type(UnitFactionGroup) == "function" then
        faction = UnitFactionGroup("player") or ""
    end
    local sex = (type(UnitSex) == "function") and (UnitSex("player") or 0) or 0

    return {
        name = name or "Unknown",
        level = level or 1,
        class = class,
        classToken = classToken,
        race = race,
        faction = faction,
        sex = sex,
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
