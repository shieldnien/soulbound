-- Smoke test: loads every addon file against a minimal WoW API stub and builds the UI.
-- Catches regressions such as Locale.lua exposing a function where UI/Core expect a table.
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
SlashCmdList = {}
C_ChatInfo = {}
C_NamePlate = {}
GetLocale = function() return "esES" end
GetZoneText = function() return "Forjaz" end
UnitName = function(u) return u == "player" and "Nien" or nil end
UnitExists = function() return false end
UnitIsPlayer = function() return false end

local regions = {}
local frames = {}
local function newRegion()
    local r = {
        SetColorTexture = function() end,
        SetAllPoints = function() end,
        SetJustifyH = function() end,
        SetJustifyV = function() end,
        SetPoint = function() end,
        SetSize = function() end,
        SetShown = function(self, s) self.shown = s end,
        Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end,
        IsShown = function(self) return self.shown end,
        SetAlpha = function() end,
        SetFontObject = function() end,
        SetFont = function() end,
        GetFont = function() return nil end,
        SetHintText = function() end,
        SetMaxLetters = function() end,
        SetAutoFocus = function() end,
        SetTextInsets = function() end,
        SetTextColor = function() end,
        SetScript = function(self, script, fn)
            if script == "OnEvent" then self._OnEvent = fn end
        end,
        RegisterEvent = function() end,
        EnableMouse = function() end,
        RegisterForDrag = function() end,
        SetFrameStrata = function() end,
        SetMovable = function() end,
        StartMoving = function() end,
        StopMovingOrSizing = function() end,
        SetText = function(self, t) self.text = t end,
        GetText = function(self) return self.text or "" end,
    }
    regions[#regions + 1] = r
    return r
end

CreateFrame = function(kind, name, parent)
    local f = newRegion()
    f.CreateTexture = function() return newRegion() end
    f.CreateFontString = function() return newRegion() end
    if name then frames[name] = f end
    return f
end

CreateFont = function(name)
    local font = newRegion()
    _G[name] = font
    return font
end

local ns = {}
local files = {
    "Soulbound/Locale.lua", "Soulbound/Protocol.lua", "Soulbound/Matches.lua",
    "Soulbound/Zone.lua", "Soulbound/Profile.lua", "Soulbound/Comm.lua",
    "Soulbound/UI.lua", "Soulbound/Core.lua",
}
for _, path in ipairs(files) do
    local chunk = assert(loadfile(path), "missing " .. path)
    local ok, err = pcall(chunk, "Soulbound", ns)
    assert(ok, path .. ": " .. tostring(err))
end

-- Locale must be a table with real strings (not a function returning nil on L.KEY)
assert(type(ns.L) == "table", "ns.L must be a table")
for _, key in ipairs({
    "ADDON_TITLE", "TAB_DISCOVER", "TAB_LIKES", "TAB_MATCHES", "TAB_PROFILE",
    "NO_CANDIDATES", "NO_INCOMING_LIKES", "NO_MATCHES", "STATUS", "LIKES_BADGE",
    "INTRO", "HELP", "SHARE_PROFILE", "ZONE_STATUS",
}) do
    assert(type(ns.L[key]) == "string" and ns.L[key] ~= "", "missing locale key " .. key)
end

-- Trigger PLAYER_LOGIN and exercise every tab
local core = frames.SoulboundCoreFrame
assert(core and core._OnEvent, "core frame registered OnEvent")
core._OnEvent(core, "PLAYER_LOGIN")
local main = frames.SoulboundFrame
assert(main, "main frame built")
assert(main.shown == true, "window opens on first login")

local texts = 0
for _, region in ipairs(regions) do
    if type(region.text) == "string" and region.text ~= "" then
        texts = texts + 1
    end
end
assert(texts >= 10, "UI created visible text (" .. texts .. " strings)")

ns.UI.Toggle()
assert(main.shown == false, "/sb closes window")
ns.UI.Toggle("discover")
assert(main.shown == true, "/sb opens window")
ns.UI.ShowLikes()
ns.UI.ShowMatches()
ns.UI.ShowProfile()
ns.UI.Refresh()
ns.UI.Toggle()
print("PASS tests/smoke_test.lua")
