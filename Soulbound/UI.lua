local ADDON_NAME, ns = ...

local L = ns.L
local Protocol = ns.Protocol
local Matches = ns.Matches

local UI = {}

local db
local mainFrame
local tabButtons = {}
local panels = {}
local activeTab = "discover"
local currentCandidate = nil
local candidateOrder = {}

local COLORS = {
    bg = { 0.07, 0.05, 0.10, 0.94 },
    panel = { 0.13, 0.09, 0.17, 0.95 },
    accent = { 1.00, 0.42, 0.61, 1.00 },
    muted = { 0.68, 0.62, 0.72, 1.00 },
    like = { 0.92, 0.28, 0.50, 1.00 },
    pass = { 0.30, 0.28, 0.36, 1.00 },
}

local function Solid(parent, layer, color)
    local tex = parent:CreateTexture(nil, layer)
    tex:SetColorTexture(color[1], color[2], color[3], color[4])
    tex:SetAllPoints()
    return tex
end

local function MakePanel(parent, width, height, color)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(width, height)
    Solid(f, "BACKGROUND", color or COLORS.panel)
    return f
end

local function MakeText(parent, text, size, color)
    local fs = parent:CreateFontString(nil, "ARTWORK")
    if GameFontNormal ~= nil then
        fs:SetFontObject(GameFontNormal)
    end
    if size then
        local fontPath = fs:GetFont()
        fs:SetFont(fontPath or "Fonts\\FRIZQT__.TTF", size)
    end
    fs:SetText(text or "")
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    if color then fs:SetTextColor(color[1], color[2], color[3], color[4] or 1) end
    return fs
end

local function MakeButton(parent, label, width, height, color, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, height)
    Solid(b, "BACKGROUND", color or COLORS.pass)
    local fs = MakeText(b, label, 13, { 1, 1, 1, 1 })
    fs:SetJustifyH("CENTER")
    fs:SetJustifyV("MIDDLE")
    fs:SetPoint("CENTER")
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function() b:SetAlpha(0.85) end)
    b:SetScript("OnLeave", function() b:SetAlpha(1) end)
    b.label = fs
    return b
end

local function MakeEditBox(parent, label, width, hint)
    local container = CreateFrame("Frame", nil, parent)
    container:SetSize(width, 52)

    local caption = MakeText(container, label, 12, COLORS.muted)
    caption:SetPoint("TOPLEFT", 0, 0)

    local box = CreateFrame("EditBox", nil, container)
    box:SetSize(width, 24)
    box:SetPoint("TOPLEFT", 0, -18)
    box:SetAutoFocus(false)
    box:SetMaxLetters(100)
    box:SetTextInsets(6, 6, 4, 4)
    Solid(box, "BACKGROUND", { 0.05, 0.04, 0.08, 0.95 })
    if hint then box:SetHintText(hint) end
    box:SetScript("OnEscapePressed", function() box:ClearFocus() end)
    box:SetScript("OnEnterPressed", function() box:ClearFocus() end)
    return box
end

local function IsBlocked(key)
    return key and db.blocked[key]
end

local function BeaconLabel(mode)
    if mode == "channel" then return L.BEACON_CHANNEL
    elseif mode == "say" then return L.BEACON_SAY
    elseif mode == "restricted" then return L.BEACON_RESTRICTED
    elseif mode == "unavailable" then return L.BEACON_OFF
    else return L.BEACON_UNKNOWN end
end

local function BuildCandidateOrder()
    local me = Protocol.NormalizeName((type(UnitName) == "function") and UnitName("player") or "")
    local nearby = ns.Comm.NearbyPlayers()
    local zoneCandidates = ns.Zone.FilterByZone(db.candidates, ns.Comm.GetCurrentZone())
    local list = {}
    for key, entry in pairs(zoneCandidates) do
        if not IsBlocked(key) and key ~= me
            and not Matches.IsMatched(db.state, entry.name)
            and not Matches.GetDecision(db.state, entry.name) then
            list[#list + 1] = { key = key, entry = entry, nearby = nearby[key] ~= nil }
        end
    end
    table.sort(list, function(a, b)
        if a.nearby ~= b.nearby then return a.nearby end
        if a.entry.lastSeen ~= b.entry.lastSeen then
            return a.entry.lastSeen > b.entry.lastSeen
        end
        return a.entry.name < b.entry.name
    end)
    candidateOrder = list
end

local function RefreshDiscover()
    BuildCandidateOrder()
    local panel = panels.discover

    local nearby = ns.Comm.NearbyPlayers()
    local nearbyCount = 0
    for _ in pairs(nearby) do nearbyCount = nearbyCount + 1 end
    local mode = ns.Comm.GetBeaconStatus()
    local zone = ns.Comm.GetCurrentZone()
    panel.status:SetText(string.format(L.ZONE_STATUS,
        zone ~= "" and zone or "-", BeaconLabel(mode), nearbyCount))

    if #candidateOrder == 0 then
        currentCandidate = nil
        panel.empty:Show()
        panel.card:Hide()
        return
    end

    currentCandidate = candidateOrder[1]
    local p = currentCandidate.entry.profile or {}
    panel.empty:Hide()
    panel.card:Show()

    local level = p.level and tostring(p.level) or "?"
    local title = string.format("%s  ·  %s %d", p.name or "?", L.LEVEL, level)
    panel.title:SetText(title)
    local details = { p.race, p.class, p.faction, p.zone }
    local detailLine = ""
    for _, part in ipairs(details) do
        if part and part ~= "" then
            detailLine = detailLine == "" and part or (detailLine .. " · " .. part)
        end
    end
    if p.guild and p.guild ~= "" then
        detailLine = detailLine .. "\n<" .. p.guild .. ">"
    end
    panel.details:SetText(detailLine)
    panel.looking:SetText(L.LOOKING_FOR .. ": " .. ((p.lookingFor ~= "") and p.lookingFor or "—"))
    panel.interests:SetText(L.INTERESTS .. ": " .. ((p.interests ~= "") and p.interests or "—"))
    panel.bio:SetText(p.bio or "")
end

local function RefreshMatches()
    local panel = panels.matches
    for _, child in ipairs(panel.rows) do
        child:Hide()
    end
    panel.rows = {}

    local matches = Matches.GetMatches(db.state)
    if #matches == 0 then
        panel.empty:Show()
        return
    end
    panel.empty:Hide()

    local y = -12
    for i, match in ipairs(matches) do
        if i > 16 then break end
        local row = MakePanel(panel, 340, 34, { 0.18, 0.13, 0.23, 0.95 })
        row:SetPoint("TOPLEFT", 20, y)
        local name = MakeText(row, match.name, 13, { 1, 1, 1, 1 })
        name:SetPoint("LEFT", 10, 0)
        name:SetJustifyV("MIDDLE")
        MakeButton(row, L.WHISPER, 84, 24, COLORS.accent, function()
            if type(ChatFrame_OpenChat) == "function" then
                ChatFrame_OpenChat("/w " .. match.name .. " ")
            else
                print("|cffFF6B9DSoulbound:|r", match.name)
            end
        end):SetPoint("RIGHT", -6, 0)
        panel.rows[#panel.rows + 1] = row
        y = y - 40
    end
end

local function RefreshProfile()
    local panel = panels.profile
    panel.toggle.label:SetText((db.settings.shareProfile and "[X] " or "[ ] ") .. L.SHARE_PROFILE)
    panel.bio:SetText(db.profile.bio or "")
    panel.interests:SetText(db.profile.interests or "")
    panel.lookingFor:SetText(db.profile.lookingFor or "")
end

local function SelectTab(tab)
    activeTab = tab
    for name, button in pairs(tabButtons) do
        button.label:SetTextColor(unpack(name == tab and COLORS.accent or COLORS.muted))
    end
    for name, panel in pairs(panels) do
        panel:SetShown(name == tab)
    end
    if tab == "discover" then RefreshDiscover()
    elseif tab == "matches" then RefreshMatches()
    elseif tab == "profile" then RefreshProfile() end
end

local function BuildUI()
    mainFrame = CreateFrame("Frame", "SoulboundFrame", UIParent)
    mainFrame:SetSize(380, 480)
    mainFrame:SetPoint("CENTER")
    mainFrame:SetFrameStrata("DIALOG")
    mainFrame:SetMovable(true)
    mainFrame:EnableMouse(true)
    mainFrame:RegisterForDrag("LeftButton")
    mainFrame:SetScript("OnDragStart", mainFrame.StartMoving)
    mainFrame:SetScript("OnDragStop", mainFrame.StopMovingOrSizing)
    Solid(mainFrame, "BACKGROUND", COLORS.bg)

    local title = MakeText(mainFrame, L.ADDON_TITLE, 18, COLORS.accent)
    title:SetPoint("TOPLEFT", 18, -14)

    MakeButton(mainFrame, "X", 24, 24, COLORS.pass, function() mainFrame:Hide() end):SetPoint("TOPRIGHT", -12, -10)

    local tabs = {
        { key = "discover", label = L.TAB_DISCOVER, x = 18 },
        { key = "matches", label = L.TAB_MATCHES, x = 132 },
        { key = "profile", label = L.TAB_PROFILE, x = 244 },
    }
    for _, t in ipairs(tabs) do
        local b = MakeButton(mainFrame, t.label, 108, 26, { 0.20, 0.15, 0.25, 0.95 }, function()
            SelectTab(t.key)
        end)
        b:SetPoint("TOPLEFT", t.x, -46)
        tabButtons[t.key] = b
    end

    local content = CreateFrame("Frame", nil, mainFrame)
    content:SetSize(344, 390)
    content:SetPoint("TOPLEFT", 18, -84)

    -- Discover tab
    local discover = MakePanel(content, 344, 390, { 0, 0, 0, 0 })
    discover:SetAllPoints()
    discover.status = MakeText(discover, "", 11, COLORS.muted)
    discover.status:SetPoint("TOPLEFT", 12, -6)
    discover.status:SetPoint("TOPRIGHT", -12, -6)
    discover.status:SetJustifyH("CENTER")
    discover.empty = MakeText(discover, L.NO_CANDIDATES, 13, COLORS.muted)
    discover.empty:SetPoint("TOPLEFT", 20, -60)
    discover.empty:SetPoint("TOPRIGHT", -20, -60)
    discover.empty:SetJustifyH("CENTER")

    local card = MakePanel(discover, 320, 248, COLORS.panel)
    card:SetPoint("TOPLEFT", 12, -34)
    discover.title = MakeText(card, "", 16, COLORS.accent)
    discover.title:SetPoint("TOPLEFT", 16, -14)
    discover.title:SetPoint("TOPRIGHT", -16, -14)
    discover.details = MakeText(card, "", 12, COLORS.muted)
    discover.details:SetPoint("TOPLEFT", 16, -42)
    discover.details:SetPoint("TOPRIGHT", -16, -42)
    discover.looking = MakeText(card, "", 13, { 1, 1, 1, 1 })
    discover.looking:SetPoint("TOPLEFT", 16, -94)
    discover.looking:SetPoint("TOPRIGHT", -16, -94)
    discover.interests = MakeText(card, "", 13, { 1, 1, 1, 1 })
    discover.interests:SetPoint("TOPLEFT", 16, -122)
    discover.interests:SetPoint("TOPRIGHT", -16, -122)
    discover.bio = MakeText(card, "", 13, { 0.9, 0.88, 0.92, 1 })
    discover.bio:SetPoint("TOPLEFT", 16, -154)
    discover.bio:SetPoint("BOTTOMRIGHT", -16, 12)
    discover.card = card

    MakeButton(discover, L.LIKE, 100, 32, COLORS.like, function()
        if currentCandidate then
            ns.Comm.SendDecision(currentCandidate.entry.name, "LIKE")
            RefreshDiscover()
        end
    end):SetPoint("TOPLEFT", 70, -296)
    MakeButton(discover, L.PASS, 100, 32, COLORS.pass, function()
        if currentCandidate then
            ns.Comm.SendDecision(currentCandidate.entry.name, "PASS")
            RefreshDiscover()
        end
    end):SetPoint("TOPLEFT", 184, -296)
    MakeButton(discover, L.BLOCK, 80, 22, { 0.24, 0.10, 0.12, 1 }, function()
        if currentCandidate then
            db.blocked[currentCandidate.key] = true
            print("|cffFF6B9DSoulbound:|r", string.format(L.BLOCKED, currentCandidate.entry.name))
            RefreshDiscover()
        end
    end):SetPoint("TOPLEFT", 132, -344)
    panels.discover = discover

    -- Matches tab
    local matches = MakePanel(content, 344, 390, { 0, 0, 0, 0 })
    matches:SetAllPoints()
    matches.empty = MakeText(matches, L.NO_MATCHES, 13, COLORS.muted)
    matches.empty:SetPoint("TOPLEFT", 20, -30)
    matches.empty:SetPoint("TOPRIGHT", -20, -30)
    matches.empty:SetJustifyH("CENTER")
    matches.rows = {}
    panels.matches = matches

    -- Profile tab
    local profile = MakePanel(content, 344, 390, { 0, 0, 0, 0 })
    profile:SetAllPoints()
    profile.toggle = MakeButton(profile, "", 320, 28, COLORS.panel, function()
        db.settings.shareProfile = not db.settings.shareProfile
        RefreshProfile()
        if db.settings.shareProfile then
            print("|cffFF6B9DSoulbound:|r", L.PROFILE_ENABLED)
            ns.Comm.SendLocalHello(true)
        else
            print("|cffFF6B9DSoulbound:|r", L.PROFILE_DISABLED)
        end
    end)
    profile.toggle.label:SetJustifyH("LEFT")
    profile.toggle:SetPoint("TOPLEFT", 12, -12)

    profile.lookingFor = MakeEditBox(profile, L.LOOKING_FOR_LABEL, 320, L.LOOKING_FOR_LABEL)
    profile.lookingFor:SetPoint("TOPLEFT", 12, -56)
    profile.interests = MakeEditBox(profile, L.INTERESTS_LABEL, 320, L.INTERESTS_LABEL)
    profile.interests:SetPoint("TOPLEFT", 12, -120)
    profile.bio = MakeEditBox(profile, L.BIO_LABEL, 320, L.BIO_LABEL)
    profile.bio:SetPoint("TOPLEFT", 12, -184)

    MakeButton(profile, L.SAVE, 120, 30, COLORS.accent, function()
        db.profile.lookingFor = Protocol.Sanitize(profile.lookingFor:GetText(), 40)
        db.profile.interests = Protocol.Sanitize(profile.interests:GetText(), 40)
        db.profile.bio = Protocol.Sanitize(profile.bio:GetText(), 100)
        print("|cffFF6B9DSoulbound:|r", L.PROFILE_SAVED)
        ns.Comm.SendLocalHello(true)
    end):SetPoint("TOPLEFT", 12, -260)
    panels.profile = profile

    mainFrame:Hide()
    SelectTab("discover")
end

function UI.Init(database)
    db = database
    BuildUI()
end

function UI.Toggle(tab)
    if not mainFrame then return end
    if mainFrame:IsShown() and not tab then
        mainFrame:Hide()
    else
        mainFrame:Show()
        SelectTab(tab or activeTab)
    end
end

function UI.Refresh()
    if not mainFrame then return end
    SelectTab(activeTab)
end

function UI.ShowMatches()
    UI.Toggle("matches")
end

function UI.ShowProfile()
    UI.Toggle("profile")
end

if ns then ns.UI = UI end
return UI
