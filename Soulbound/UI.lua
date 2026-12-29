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
    bg = { 0.12, 0.08, 0.18, 0.97 },
    panel = { 0.20, 0.14, 0.28, 0.97 },
    accent = { 1.00, 0.42, 0.61, 1.00 },
    muted = { 0.80, 0.75, 0.85, 1.00 },
    like = { 0.92, 0.28, 0.50, 1.00 },
    pass = { 0.36, 0.32, 0.44, 1.00 },
}

local function Solid(parent, layer, color)
    local tex = parent:CreateTexture(nil, layer or "BACKGROUND")
    tex:SetColorTexture(color[1], color[2], color[3], color[4])
    tex:SetAllPoints()
    return tex
end

local function MakePanel(parent, width, height, color)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(width, height)
    if color and color[4] and color[4] > 0 then
        Solid(f, "BACKGROUND", color)
    end
    return f
end

-- Uses Blizzard's own font objects via CreateFontString's template argument.
-- No SetFont / SetFontObject / GetFont calls: those can fail silently on Forever.
local function MakeText(parent, text, size, color)
    local template = "GameFontNormal"
    if type(size) == "number" then
        if size >= 16 then template = "GameFontNormalLarge"
        elseif size <= 12 then template = "GameFontNormalSmall" end
    end
    local fs = parent:CreateFontString(nil, "ARTWORK", template)
    fs:SetText(text or "")
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    if color then fs:SetTextColor(color[1], color[2], color[3], color[4] or 1) end
    return fs
end

local function MakeButton(parent, label, width, height, color, onClick, small)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, height)
    Solid(b, "BACKGROUND", color or COLORS.pass)
    local fs = MakeText(b, label, small and 11 or 13, { 1, 1, 1, 1 })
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

local function BuildCandidateOrder()
    local me = Protocol.NormalizeName((type(UnitName) == "function") and UnitName("player") or "")
    local nearby = ns.Comm.GetNearby()
    local zoneCandidates = ns.Zone.FilterByZone(db.candidates, ns.Comm.GetCurrentZone())
    local list = {}
    local seen = {}

    local function Add(key, name, profile, lastSeen, isNearby)
        if seen[key] or IsBlocked(key) or key == me then return end
        if Matches.IsMatched(db.state, name) or Matches.GetDecision(db.state, name) then return end
        seen[key] = true
        list[#list + 1] = {
            key = key,
            name = name,
            profile = profile,
            lastSeen = lastSeen or 0,
            nearby = isNearby,
        }
    end

    for _, entry in ipairs(nearby) do
        local candidate = zoneCandidates[entry.key]
        Add(entry.key, entry.name, candidate and candidate.profile, candidate and candidate.lastSeen, true)
    end
    for key, entry in pairs(zoneCandidates) do
        Add(key, entry.name, entry.profile, entry.lastSeen, ns.Comm.IsNearby(entry.name))
    end

    table.sort(list, function(a, b)
        local ap = a.profile ~= nil
        local bp = b.profile ~= nil
        if a.nearby ~= b.nearby then return a.nearby end
        if ap ~= bp then return ap end
        if a.lastSeen ~= b.lastSeen then return a.lastSeen > b.lastSeen end
        return a.name < b.name
    end)
    candidateOrder = list
end

local function RefreshDiscover()
    BuildCandidateOrder()
    local panel = panels.discover

    local nearby = ns.Comm.GetNearby()
    local zone = ns.Comm.GetCurrentZone()
    panel.status:SetText(string.format(L.ZONE_STATUS,
        zone ~= "" and zone or "-", #nearby))

    if #candidateOrder == 0 then
        currentCandidate = nil
        panel.likeBadge:SetShown(false)
        panel.empty:Show()
        panel.card:Hide()
        return
    end

    currentCandidate = candidateOrder[1]
    local p = currentCandidate.profile
    panel.empty:Hide()
    panel.card:Show()

    panel.likeBadge:SetShown(Matches.HasIncomingLike(db.state, currentCandidate.name))
    if p then
        panel.title:SetText(string.format("%s  ·  %s %s", p.name or currentCandidate.name, L.LEVEL, tostring(p.level or "?")))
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
    else
        panel.title:SetText(string.format(L.PROFILE_UNKNOWN, currentCandidate.name))
        panel.details:SetText("")
        panel.looking:SetText("")
        panel.interests:SetText(L.NAMEPLATE_HINT)
        panel.bio:SetText("")
    end
end

local lastLikesCount = -1

local function UpdateLikesBadge()
    if not tabButtons.likes then return false end
    local count = #Matches.GetIncomingLikes(db.state)
    tabButtons.likes.label:SetText(string.format(L.LIKES_BADGE, count))
    local changed = count ~= lastLikesCount
    lastLikesCount = count
    return changed
end

local function RefreshLikes()
    local panel = panels.likes
    for _, child in ipairs(panel.rows) do
        child:Hide()
    end
    panel.rows = {}
    UpdateLikesBadge()

    local likes = Matches.GetIncomingLikes(db.state)
    if #likes == 0 then
        panel.empty:Show()
        return
    end
    panel.empty:Hide()

    local y = -12
    for i, like in ipairs(likes) do
        if i > 12 then break end
        local row = MakePanel(panel, 340, 48, { 0.18, 0.13, 0.23, 0.95 })
        row:SetPoint("TOPLEFT", 20, y)
        local name = MakeText(row, like.name, 14, { 1, 1, 1, 1 })
        name:SetPoint("TOPLEFT", 10, -6)
        MakeButton(row, L.LIKE_BACK, 96, 22, COLORS.like, function()
            ns.Comm.SendDecision(like.name, "LIKE")
            SelectTab(activeTab)
        end):SetPoint("BOTTOMLEFT", 10, 4)
        MakeButton(row, L.DISMISS_LIKE, 72, 22, COLORS.pass, function()
            Matches.DismissIncomingLike(db.state, like.name)
            SelectTab(activeTab)
        end):SetPoint("BOTTOMLEFT", 114, 4)
        panel.rows[#panel.rows + 1] = row
        y = y - 56
    end
end

local function OpenWhisper(name)
    if not name or name == "" then return end
    if type(ChatFrame_OpenChat) == "function" then
        ChatFrame_OpenChat("/w " .. name .. " ")
    else
        print("|cffFF6B9DSoulbound:|r", string.format(L.MATCH_FOUND, name, name))
    end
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
            OpenWhisper(match.name)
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
    UpdateLikesBadge()
    for name, button in pairs(tabButtons) do
        button.label:SetTextColor(unpack(name == tab and COLORS.accent or COLORS.muted))
    end
    for name, panel in pairs(panels) do
        panel:SetShown(name == tab)
    end
    if tab == "discover" then RefreshDiscover()
    elseif tab == "likes" then RefreshLikes()
    elseif tab == "matches" then RefreshMatches()
    elseif tab == "profile" then RefreshProfile() end
end

local function BuildUI()
    mainFrame = CreateFrame("Frame", "SoulboundFrame", UIParent)
    mainFrame:Hide() -- hidden until fully built, so a failure never leaves a blank window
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
        { key = "discover", label = L.TAB_DISCOVER, x = 12, width = 78 },
        { key = "likes", label = L.LIKES_BADGE:format(0), x = 94, width = 104 },
        { key = "matches", label = L.TAB_MATCHES, x = 202, width = 78 },
        { key = "profile", label = L.TAB_PROFILE, x = 284, width = 84 },
    }
    for _, t in ipairs(tabs) do
        local b = MakeButton(mainFrame, t.label, t.width, 26, { 0.20, 0.15, 0.25, 0.95 }, function()
            SelectTab(t.key)
        end, 11)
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

    local card = MakePanel(discover, 320, 216, COLORS.panel)
    card:SetPoint("TOPLEFT", 12, -34)
    discover.title = MakeText(card, "", 16, COLORS.accent)
    discover.title:SetPoint("TOPLEFT", 16, -14)
    discover.title:SetPoint("TOPRIGHT", -110, -14)
    discover.likeBadge = MakeText(card, L.LIKE_BACK .. "!", 11, COLORS.accent)
    discover.likeBadge:SetPoint("TOPRIGHT", -14, -14)
    discover.likeBadge:SetJustifyH("RIGHT")
    discover.likeBadge:Hide()
    discover.details = MakeText(card, "", 12, COLORS.muted)
    discover.details:SetPoint("TOPLEFT", 16, -42)
    discover.details:SetPoint("TOPRIGHT", -16, -42)
    discover.looking = MakeText(card, "", 13, { 1, 1, 1, 1 })
    discover.looking:SetPoint("TOPLEFT", 16, -88)
    discover.looking:SetPoint("TOPRIGHT", -16, -88)
    discover.interests = MakeText(card, "", 13, { 1, 1, 1, 1 })
    discover.interests:SetPoint("TOPLEFT", 16, -116)
    discover.interests:SetPoint("TOPRIGHT", -16, -116)
    discover.bio = MakeText(card, "", 13, { 0.9, 0.88, 0.92, 1 })
    discover.bio:SetPoint("TOPLEFT", 16, -146)
    discover.bio:SetPoint("BOTTOMRIGHT", -16, 12)
    discover.card = card

    MakeButton(discover, L.LIKE, 100, 30, COLORS.like, function()
        if currentCandidate then
            ns.Comm.SendDecision(currentCandidate.name, "LIKE")
            RefreshDiscover()
        end
    end):SetPoint("TOPLEFT", 70, -264)
    MakeButton(discover, L.PASS, 100, 30, COLORS.pass, function()
        if currentCandidate then
            ns.Comm.SendDecision(currentCandidate.name, "PASS")
            RefreshDiscover()
        end
    end):SetPoint("TOPLEFT", 184, -264)
    MakeButton(discover, L.SEND_PROFILE, 224, 26, COLORS.accent, function()
        if currentCandidate then
            local ok = ns.Comm.SendProfile(currentCandidate.name)
            if ok then
                print("|cffFF6B9DSoulbound:|r", string.format(L.PROFILE_SENT, currentCandidate.name))
            end
        end
    end):SetPoint("TOPLEFT", 60, -304)
    MakeButton(discover, L.BLOCK, 80, 22, { 0.24, 0.10, 0.12, 1 }, function()
        if currentCandidate then
            db.blocked[currentCandidate.key] = true
            print("|cffFF6B9DSoulbound:|r", string.format(L.BLOCKED, currentCandidate.name))
            RefreshDiscover()
        end
    end):SetPoint("TOPLEFT", 132, -336)
    panels.discover = discover

    -- Likes tab (incoming likes stack here until returned or passed)
    local likes = MakePanel(content, 344, 390, { 0, 0, 0, 0 })
    likes:SetAllPoints()
    likes.empty = MakeText(likes, L.NO_INCOMING_LIKES, 13, COLORS.muted)
    likes.empty:SetPoint("TOPLEFT", 20, -30)
    likes.empty:SetPoint("TOPRIGHT", -20, -30)
    likes.empty:SetJustifyH("CENTER")
    likes.rows = {}
    panels.likes = likes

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
        print("|cffFF6B9DSoulbound:|r",
            db.settings.shareProfile and L.PROFILE_ENABLED or L.PROFILE_DISABLED)
        RefreshProfile()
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
    local likesChanged = UpdateLikesBadge()
    if activeTab == "discover" then
        RefreshDiscover()
    elseif activeTab == "likes" and likesChanged then
        RefreshLikes()
    end
end

function UI.ShowLikes()
    UI.Toggle("likes")
end

function UI.ShowMatches()
    UI.Toggle("matches")
end

function UI.OpenWhisper(name)
    OpenWhisper(name)
end

function UI.ShowProfile()
    UI.Toggle("profile")
end

-- Diagnostic shown by /sb prueba: verifies basic widget rendering without other players.
function UI.SelfTest()
    local lines = {}
    local function Add(key, value)
        lines[#lines + 1] = key .. ": " .. tostring(value)
    end
    Add("mainFrame", mainFrame and "creado" or "nil")
    if mainFrame then
        Add("visible", mainFrame:IsShown())
        local w, h = mainFrame:GetSize()
        Add("tamaño", tostring(w) .. "x" .. tostring(h))
        Add("alpha", mainFrame:GetAlpha())
        Add("escala", mainFrame:GetScale())
        Add("regiones", mainFrame:GetNumRegions())
        Add("hijos", mainFrame:GetNumChildren())
    end
    Add("pestañas", (tabButtons.discover and tabButtons.likes and tabButtons.matches and tabButtons.profile) and "sí" or "no")
    Add("L.ADDON_TITLE", tostring(L.ADDON_TITLE))
    Add("GameFontNormal", type(GameFontNormal))
    Add("STANDARD_TEXT_FONT", type(STANDARD_TEXT_FONT))
    Add("CreateFontString", type((mainFrame or UIParent or {}).CreateFontString))

    local test = _G.SoulboundTestFrame
    if not test then
        local ok, err = pcall(function()
            test = CreateFrame("Frame", "SoulboundTestFrame", UIParent)
            test:SetFrameStrata("FULLSCREEN_DIALOG")
            test:SetSize(360, 90)
            test:SetPoint("CENTER", 0, 140)
            local bg = test:CreateTexture(nil, "BACKGROUND")
            bg:SetColorTexture(1, 0.2, 0.45, 1)
            bg:SetAllPoints()
            local label = test:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
            label:SetPoint("CENTER")
            label:SetText("SOULBOUND: PRUEBA VISUAL")
            test.label = label
        end)
        if not ok then Add("error prueba visual", err) end
    end
    if test then
        test:Show()
        local sample = (test.label and test.label.GetText) and test.label:GetText() or ""
        Add("prueba visual", "mostrada (barra rosa); texto=" .. tostring(sample))
    end
    return lines
end

if ns then ns.UI = UI end
return UI
