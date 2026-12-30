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
    bg = { 0.05, 0.04, 0.06, 0.95 },
    panel = { 0.10, 0.09, 0.12, 0.92 },
    inset = { 0.08, 0.07, 0.10, 0.85 },
    accent = { 1.00, 0.82, 0.20, 1.00 }, -- WoW gold
    rose = { 1.00, 0.42, 0.61, 1.00 },
    muted = { 0.78, 0.74, 0.68, 1.00 },
    like = { 0.72, 0.20, 0.36, 1.00 },
    pass = { 0.28, 0.27, 0.30, 1.00 },
    text = { 0.95, 0.93, 0.88, 1.00 },
}

local function Solid(parent, layer, color)
    local tex = parent:CreateTexture(nil, layer or "BACKGROUND")
    tex:SetColorTexture(color[1], color[2], color[3], color[4])
    tex:SetAllPoints()
    return tex
end

local function SetTextureSafe(tex, path)
    if not tex or not path then return false end
    local ok = pcall(function() tex:SetTexture(path) end)
    return ok
end

local function MakePanel(parent, width, height, color)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(width, height)
    if color and color[4] and color[4] > 0 then
        Solid(f, "BACKGROUND", color)
    end
    return f
end

local function MakeInset(parent)
    local inset = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    if inset.SetBackdrop then
        pcall(function()
            inset:SetBackdrop({
                bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                tile = true, tileSize = 16, edgeSize = 14,
                insets = { left = 3, right = 3, top = 3, bottom = 3 },
            })
            inset:SetBackdropColor(0.04, 0.04, 0.05, 0.85)
            inset:SetBackdropBorderColor(0.6, 0.58, 0.52, 0.9)
        end)
    else
        Solid(inset, "BACKGROUND", COLORS.inset)
    end
    return inset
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
    if fs.SetWordWrap then fs:SetWordWrap(true) end
    if fs.SetNonSpaceWrap then fs:SetNonSpaceWrap(false) end
    if color then fs:SetTextColor(color[1], color[2], color[3], color[4] or 1) end
    return fs
end

local function MakeButton(parent, label, width, height, _color, onClick, small)
    local b = nil
    pcall(function() b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate") end)
    if not b then b = CreateFrame("Button", nil, parent) end
    b:SetSize(width, height)
    local fontString = type(b.GetFontString) == "function" and b:GetFontString() or nil
    if fontString then
        b.label = fontString
        if b.SetText then
            b:SetText(label or "")
        else
            b.label:SetText(label or "")
        end
        if small and b.label.SetFontObject then
            pcall(function() b.label:SetFontObject(GameFontNormalSmall) end)
        end
    else
        Solid(b, "BACKGROUND", COLORS.pass)
        local fs = MakeText(b, label, small and 11 or 13, { 1, 1, 1, 1 })
        fs:SetJustifyH("CENTER")
        fs:SetJustifyV("MIDDLE")
        fs:SetPoint("CENTER")
        b.label = fs
    end
    b:SetScript("OnClick", onClick)
    return b
end

-- Alias: keep old name but use WoW-style buttons everywhere.
local function MakeFlatButton(parent, label, width, height, color, onClick, small)
    return MakeButton(parent, label, width, height, color, onClick, small)
end

local function MakeEditBox(parent, label, width, hint, maxLen, height)
    local boxHeight = height or 24
    local container = CreateFrame("Frame", nil, parent)
    container:SetSize(width, boxHeight + 28)

    local caption = MakeText(container, label, 12, COLORS.muted)
    caption:SetPoint("TOPLEFT", 0, 0)

    local box = CreateFrame("EditBox", nil, container)
    box:SetSize(width, boxHeight)
    box:SetPoint("TOPLEFT", 0, -18)
    box:SetAutoFocus(false)
    box:SetMaxLetters(maxLen or 100)
    box:SetTextInsets(6, 6, 4, 4)
    if box.SetMultiLine then box:SetMultiLine(boxHeight > 30) end
    Solid(box, "BACKGROUND", { 0.05, 0.04, 0.08, 0.95 })
    if hint and type(box.SetHintText) == "function" then
        box:SetHintText(hint)
    end
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self) if not self:IsMultiLine() then self:ClearFocus() end end)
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

    local function Add(key, name, profile, lastSeen, isNearby, source)
        if seen[key] or IsBlocked(key) or key == me then return end
        if Matches.IsMatched(db.state, name) or Matches.GetDecision(db.state, name) then return end
        seen[key] = true
        list[#list + 1] = {
            key = key,
            name = name,
            profile = profile,
            lastSeen = lastSeen or 0,
            nearby = isNearby,
            source = source,
        }
    end

    for _, entry in ipairs(nearby) do
        local candidate = zoneCandidates[entry.key]
        Add(entry.key, entry.name, candidate and candidate.profile, candidate and candidate.lastSeen, true, candidate and candidate.source)
    end
    for key, entry in pairs(zoneCandidates) do
        Add(key, entry.name, entry.profile, entry.lastSeen, ns.Comm.IsNearby(entry.name), entry.source)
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

local function TrySetPortrait(texture, unit)
    if not texture or not unit then return false end
    if type(UnitExists) ~= "function" or type(SetPortraitTexture) ~= "function" then return false end
    local exists = false
    pcall(function() exists = UnitExists(unit) end)
    if not exists then return false end
    local ok = false
    pcall(function()
        texture:SetTexCoord(0, 1, 0, 1)
        SetPortraitTexture(texture, unit)
        ok = true
    end)
    if ok and texture.Show then texture:Show() end
    return ok
end

local function SetFactionIcon(texture, faction)
    if not texture then return end
    local f = type(faction) == "string" and faction:lower() or ""
    local path = nil
    if f:find("alliance") or f:find("alianza") then
        path = "Interface\\TargetingFrame\\UI-PVP-Alliance"
    elseif f:find("horde") or f:find("horda") then
        path = "Interface\\TargetingFrame\\UI-PVP-Horde"
    end
    if path then
        local ok = pcall(function()
            if texture.SetTexCoord then texture:SetTexCoord(0, 1, 0, 1) end
            texture:SetTexture(path)
            if texture.Show then texture:Show() end
        end)
        if not ok and texture.Hide then texture:Hide() end
    else
        if texture.Hide then texture:Hide() end
    end
end

local function SetClassIconTexture(texture, profile)
    if not texture then return end
    local token = (ns.Profile and ns.Profile.ClassToken and ns.Profile.ClassToken(profile)) or nil
    local coords = token and _G.CLASS_ICON_TCOORDS and _G.CLASS_ICON_TCOORDS[token]
    if coords then
        local ok = pcall(function()
            texture:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
            texture:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
            texture:Show()
        end)
        if not ok and texture.Hide then texture:Hide() end
    else
        if texture.Hide then texture:Hide() end
    end
end

local function SetClassIcon(texture, profile)
    if not texture then return false end
    local token = (ns.Profile and ns.Profile.ClassToken and ns.Profile.ClassToken(profile)) or nil
    local coords = token and _G.CLASS_ICON_TCOORDS and _G.CLASS_ICON_TCOORDS[token]
    if coords then
        local ok = pcall(function()
            texture:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
            texture:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
            texture:Show()
        end)
        return ok
    end
    -- Generic fallback
    local ok = pcall(function()
        texture:SetTexCoord(0, 1, 0, 1)
        local set = SetTextureSafe(texture, "Interface\\Icons\\INV_Misc_QuestionMark")
        if not set then texture:SetTexture(nil) end
        texture:Show()
    end)
    return ok
end

local function ShowCardModel(panel, candidate)
    local texture = panel.model
    if not texture then return end

    local name = candidate and candidate.name
    local isDemo = candidate and (candidate.source == "DEMO" or candidate.source == "demo")
    local desiredUnit = nil

    if candidate and candidate.visible == false then
        desiredUnit = nil
    elseif isDemo then
        desiredUnit = "player"
    elseif name and type(UnitIsUnit) == "function" then
        local sameTarget, sameMouseover = false, false
        pcall(function() sameTarget = UnitIsUnit("target", name) end)
        pcall(function() sameMouseover = UnitIsUnit("mouseover", name) end)
        if sameTarget then desiredUnit = "target"
        elseif sameMouseover then desiredUnit = "mouseover" end
    end

    local key = (candidate and candidate.key or "") .. ":" .. (desiredUnit or "") .. ":" .. ((candidate and candidate.profile and (candidate.profile.classToken or candidate.profile.class)) or "")
    if panel.modelKey == key then
        if texture.IsShown and not texture:IsShown() then texture:Show() end
        return
    end
    panel.modelKey = key

    if desiredUnit and TrySetPortrait(texture, desiredUnit) then
        return
    end
    -- Fallback: class icon (always available when profile has class)
    local profile = candidate and candidate.profile
    SetClassIcon(texture, profile)
end

local function PositionTitleIcons(panel)
    local title = panel and panel.title
    if not title then return end
    local w = 0
    if title.GetStringWidth then
        pcall(function() w = title:GetStringWidth() or 0 end)
    end
    local half = (w / 2) + 6
    if panel.factionIcon and panel.factionIcon.ClearAllPoints then
        panel.factionIcon:ClearAllPoints()
        panel.factionIcon:SetPoint("RIGHT", title, "CENTER", -half, 0)
    end
    if panel.classIcon and panel.classIcon.ClearAllPoints then
        panel.classIcon:ClearAllPoints()
        panel.classIcon:SetPoint("LEFT", title, "CENTER", half, 0)
    end
end

local function RefreshDiscover()
    BuildCandidateOrder()
    local panel = panels.discover

    local zone = ns.Comm.GetCurrentZone()
    panel.status:SetText(zone ~= "" and zone or "-")

    if #candidateOrder == 0 then
        currentCandidate = nil
        panel.empty:Show()
        panel.card:Hide()
        for _, s in ipairs(panel.stack or {}) do s:Hide() end
        return
    end

    currentCandidate = candidateOrder[1]
    local p = currentCandidate.profile
    panel.empty:Hide()
    panel.card:Show()
    if panel.ResetCardPosition then panel.ResetCardPosition() end
    if panel.stack then
        local hasNext = #candidateOrder >= 2
        panel.stack[1]:SetShown(hasNext)
        panel.stack[2]:SetShown(#candidateOrder >= 3)
        local s1 = panel.stack[1]
        if hasNext and s1 and s1.title then
            local nextC = candidateOrder[2]
            local np = nextC.profile
            ShowCardModel(s1, nextC)
            if np then
                s1.title:SetText(string.format("%s  ·  %s %s", np.name or nextC.name, L.LEVEL, tostring(np.level or "?")))
                local details = { np.race, np.class, np.faction }
                local line = ""
                for _, part in ipairs(details) do
                    if part and part ~= "" then line = line == "" and part or (line .. " · " .. part) end
                end
                if np.guild and np.guild ~= "" then line = line .. "\n<" .. np.guild .. ">" end
                s1.details:SetText(line)
                s1.looking:SetText(L.LOOKING_FOR .. ": " .. ((np.lookingFor and np.lookingFor ~= "") and np.lookingFor or "—"))
                s1.interests:SetText(L.INTERESTS .. ": " .. ((np.interests and np.interests ~= "") and np.interests or "—"))
                s1.bio:SetText(np.bio or "")
            else
                s1.title:SetText(nextC.name)
                s1.details:SetText("")
                s1.looking:SetText("")
                s1.interests:SetText("")
                s1.bio:SetText("")
            end
        elseif s1 and s1.title then
            if s1.model then s1.model:Hide() end
            s1.modelKey = nil
            s1.title:SetText("")
            s1.details:SetText("")
            s1.looking:SetText("")
            s1.interests:SetText("")
            s1.bio:SetText("")
        end
    end

    ShowCardModel(panel, currentCandidate)
    local front = panel.front or panel
    if p then
        panel.title:SetText(string.format("%s  · %s %s", p.name or currentCandidate.name, L.LEVEL, tostring(p.level or "?")))
        if SetClassIconTexture then SetClassIconTexture(panel.classIcon, p) end
        if SetFactionIcon then SetFactionIcon(panel.factionIcon, p.faction) end
        PositionTitleIcons(panel)
        local lines = {}
        if p.race and p.race ~= "" then lines[#lines+1] = p.race end
        if p.zone and p.zone ~= "" then lines[#lines+1] = p.zone end
        if p.guild and p.guild ~= "" then lines[#lines+1] = "<" .. p.guild .. ">" end
        front._detailsText = table.concat(lines, "\n")
        front._lookingText = L.LOOKING_FOR .. ": " .. ((p.lookingFor and p.lookingFor ~= "") and p.lookingFor or "—")
        front._interestsText = L.INTERESTS .. ": " .. ((p.interests and p.interests ~= "") and p.interests or "—")
        front._bioText = p.bio or ""
    else
        panel.title:SetText(currentCandidate.name)
        if panel.classIcon and panel.classIcon.Hide then panel.classIcon:Hide() end
        if panel.factionIcon and panel.factionIcon.Hide then panel.factionIcon:Hide() end
        front._detailsText = L.PROFILE_UNKNOWN_NOADDON or L.NAMEPLATE_HINT
        front._lookingText = ""
        front._interestsText = ""
        front._bioText = L.NAMEPLATE_HINT
    end
    if front.LayoutText then front:LayoutText() end
    if panel.scroll and panel.scroll.Reset then panel.scroll:Reset() end

    if panel.stack then
        local hasNext = #candidateOrder >= 2
        panel.stack[1]:SetShown(hasNext)
        panel.stack[2]:SetShown(#candidateOrder >= 3)
        local s1 = panel.stack[1]
        if hasNext and s1 and s1.title then
            local nextC = candidateOrder[2]
            local np = nextC.profile
            ShowCardModel(s1, nextC)
            if np then
                s1.title:SetText(string.format("%s  · %s %s", np.name or nextC.name, L.LEVEL, tostring(np.level or "?")))
                if SetClassIconTexture then SetClassIconTexture(s1.classIcon, np) end
                if SetFactionIcon then SetFactionIcon(s1.factionIcon, np.faction) end
                PositionTitleIcons(s1)
                local lines = {}
                if np.race and np.race ~= "" then lines[#lines+1] = np.race end
                if np.zone and np.zone ~= "" then lines[#lines+1] = np.zone end
                if np.guild and np.guild ~= "" then lines[#lines+1] = "<" .. np.guild .. ">" end
                s1._detailsText = table.concat(lines, "\n")
                s1._lookingText = L.LOOKING_FOR .. ": " .. ((np.lookingFor and np.lookingFor ~= "") and np.lookingFor or "—")
                s1._interestsText = L.INTERESTS .. ": " .. ((np.interests and np.interests ~= "") and np.interests or "—")
                s1._bioText = np.bio or ""
            else
                s1.title:SetText(nextC.name)
                if s1.classIcon and s1.classIcon.Hide then s1.classIcon:Hide() end
                if s1.factionIcon and s1.factionIcon.Hide then s1.factionIcon:Hide() end
                s1._detailsText = ""
                s1._lookingText = ""
                s1._interestsText = ""
                s1._bioText = ""
            end
            if s1.LayoutText then s1:LayoutText() end
            if s1.scroll and s1.scroll.Reset then s1.scroll:Reset() end
        elseif s1 and s1.title then
            if s1.model then s1.model:Hide() end
            s1.modelKey = nil
            if s1.classIcon and s1.classIcon.Hide then s1.classIcon:Hide() end
            if s1.factionIcon and s1.factionIcon.Hide then s1.factionIcon:Hide() end
            s1.title:SetText("")
            s1._detailsText = ""
            s1._lookingText = ""
            s1._interestsText = ""
            s1._bioText = ""
            if s1.LayoutText then s1:LayoutText() end
        end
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
        local row = MakePanel(panel, 292, 48, { 0.18, 0.13, 0.23, 0.95 })
        row:SetPoint("TOPLEFT", 14, y)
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
        local row = MakePanel(panel, 292, 34, { 0.18, 0.13, 0.23, 0.95 })
        row:SetPoint("TOPLEFT", 14, y)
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
    local on = db.settings.shareProfile
    panel.toggle.label:SetText((on and "[X] " or "[ ] ") .. L.SHARE_PROFILE)
    panel.toggle.label:SetTextColor(on and 0.45 or 0.75, on and 1 or 0.45, on and 0.55 or 0.45, 1)

    local function parseSelected(str)
        local set = {}
        for part in tostring(str or ""):gmatch("[^,]+") do
            local v = part:gsub("^%s+", ""):gsub("%s+$", "")
            if v ~= "" then set[v] = true end
        end
        return set
    end

    local lookingSet = parseSelected(db.profile.lookingFor)
    if panel.lookingForChips then
        for opt, chip in pairs(panel.lookingForChips) do
            if chip.SetSelected then chip:SetSelected(lookingSet[opt] == true) end
        end
    end
    local interestsSet = parseSelected(db.profile.interests)
    if panel.interestsChips then
        for opt, chip in pairs(panel.interestsChips) do
            if chip.SetSelected then chip:SetSelected(interestsSet[opt] == true) end
        end
    end
    if panel.bio and panel.bio.SetText then
        panel.bio:SetText(db.profile.bio or "")
    end

    local preview = panel.preview
    if not preview then return end
    local p = (ns.Profile and ns.Profile.Build and ns.Profile.Build(db)) or db.profile or {}
    local myName = (p and p.name) or (UnitName and UnitName("player")) or ""
    preview.title:SetText(string.format("%s  · %s %s", myName, L.LEVEL, tostring(p.level or "?")))
    if SetClassIconTexture then SetClassIconTexture(preview.classIcon, p) end
    if SetFactionIcon then SetFactionIcon(preview.factionIcon, p.faction) end
    PositionTitleIcons(preview)

    local lines = {}
    if p.race and p.race ~= "" then lines[#lines+1] = p.race end
    if p.zone and p.zone ~= "" then lines[#lines+1] = p.zone end
    if p.guild and p.guild ~= "" then lines[#lines+1] = "<" .. p.guild .. ">" end
    preview._detailsText = table.concat(lines, "\n")
    preview._lookingText = L.LOOKING_FOR .. ": " .. ((p.lookingFor and p.lookingFor ~= "") and p.lookingFor or "—")
    preview._interestsText = L.INTERESTS .. ": " .. ((p.interests and p.interests ~= "") and p.interests or "—")
    preview._bioText = (db.profile and db.profile.bio) or p.bio or ""
    if preview.LayoutText then preview:LayoutText() end
    if preview.scroll and preview.scroll.Reset then preview.scroll:Reset() end

    -- portrait: show player
    local fakeCandidate = { key = "player", name = myName, profile = p, source = "DEMO" }
    if ShowCardModel then ShowCardModel(preview, fakeCandidate) end

    if panel.LayoutProfile then panel.LayoutProfile() end
end

local function SelectTab(tab)
    activeTab = tab
    UpdateLikesBadge()
    for name, button in pairs(tabButtons) do
        local active = name == tab
        if button.label and button.label.SetTextColor then
            button.label:SetTextColor(1, active and 0.82 or 0.75, active and 0.1 or 0.75, 1)
        end
        if button.bg and button.bg.SetColorTexture then
            if active then button.bg:SetColorTexture(0.34, 0.28, 0.16, 1)
            else button.bg:SetColorTexture(0.18, 0.16, 0.14, 1) end
        end
        if button.SetEnabled then
            -- Keep clickable but give a subtle selected feel.
            pcall(function() button:SetEnabled(true) end)
        end
        button:SetAlpha(active and 1 or 0.85)
    end
    for name, panel in pairs(panels) do
        panel:SetShown(name == tab)
    end
    if panels.discover and panels.discover.status and panels.discover.status.SetShown then
        panels.discover.status:SetShown(true)
    end
    if tab == "discover" then RefreshDiscover()
    elseif tab == "likes" then RefreshLikes()
    elseif tab == "matches" then RefreshMatches()
    elseif tab == "profile" then RefreshProfile() end
end

local function BuildUI()
    mainFrame = CreateFrame("Frame", "SoulboundFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    mainFrame:Hide() -- hidden until fully built, so a failure never leaves a blank window
    mainFrame:SetSize(360, 500)
    mainFrame:SetPoint("CENTER")
    mainFrame:SetFrameStrata("DIALOG")
    mainFrame:SetMovable(true)
    mainFrame:EnableMouse(true)

    if mainFrame.SetBackdrop then
        pcall(function()
            mainFrame:SetBackdrop({
                bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
                edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
                tile = true, tileSize = 32, edgeSize = 32,
                insets = { left = 11, right = 12, top = 12, bottom = 11 },
            })
            mainFrame:SetBackdropColor(1, 1, 1, 1)
            mainFrame:SetBackdropBorderColor(1, 1, 1, 1)
        end)
    else
        Solid(mainFrame, "BACKGROUND", COLORS.bg)
    end

    -- Header art (WoW-like title strip)
    local header = mainFrame:CreateTexture(nil, "ARTWORK")
    SetTextureSafe(header, "Interface\\DialogFrame\\UI-DialogBox-Header")
    header:SetSize(280, 64)
    header:SetPoint("TOP", 0, 12)

    local title = MakeText(mainFrame, L.ADDON_TITLE, 13, { 1, 0.82, 0, 1 })
    title:SetPoint("TOP", header, "TOP", 0, -14)
    title:SetJustifyH("CENTER")

    local zoneText = MakeText(mainFrame, "", 13, { 1, 0.82, 0, 1 })
    zoneText:SetPoint("TOP", 0, -34)
    zoneText:SetJustifyH("CENTER")

    -- Drag handle: only the title area moves the window (keeps card drag free).
    local titleDrag = CreateFrame("Frame", nil, mainFrame)
    titleDrag:SetSize(180, 28)
    titleDrag:SetPoint("TOP", header, "TOP", 0, -2)
    titleDrag:EnableMouse(true)
    titleDrag:RegisterForDrag("LeftButton")
    titleDrag:SetScript("OnDragStart", function()
        mainFrame:StartMoving()
    end)
    titleDrag:SetScript("OnDragStop", function()
        mainFrame:StopMovingOrSizing()
    end)

    local close = CreateFrame("Button", nil, mainFrame, "UIPanelCloseButton")
    if close then
        close:SetPoint("TOPRIGHT", -4, -4)
        close:SetScript("OnClick", function() mainFrame:Hide() end)
    else
        MakeButton(mainFrame, "X", 24, 24, COLORS.pass, function() mainFrame:Hide() end):SetPoint("TOPRIGHT", -12, -10)
    end

    local tabs = {
        { key = "discover", label = L.TAB_DISCOVER, x = 14, width = 78 },
        { key = "likes", label = L.LIKES_BADGE:format(0), x = 96, width = 96 },
        { key = "matches", label = L.TAB_MATCHES, x = 196, width = 72 },
        { key = "profile", label = L.TAB_PROFILE, x = 272, width = 74 },
    }
    for _, t in ipairs(tabs) do
        local b = MakeFlatButton(mainFrame, t.label, t.width, 22, { 0.20, 0.18, 0.16, 1 }, function()
            SelectTab(t.key)
        end, 11)
        b:SetPoint("BOTTOMLEFT", t.x, 16)
        tabButtons[t.key] = b
    end

    local content = MakeInset(mainFrame)
    content:SetPoint("TOPLEFT", 14, -56)
    content:SetPoint("BOTTOMRIGHT", -14, 46)

    -- Discover tab
    local discover = MakePanel(content, 304, 390, { 0, 0, 0, 0 })
    discover:SetAllPoints()
    discover:Hide()
    panels.discover = discover
    discover.status = zoneText
    discover.empty = MakeText(discover, L.NO_CANDIDATES, 13, COLORS.muted)
    discover.empty:SetPoint("LEFT", 24, 0)
    discover.empty:SetPoint("RIGHT", -24, 0)
    discover.empty:SetJustifyH("CENTER")
    discover.empty:SetJustifyV("MIDDLE")

    -- Next-candidate card behind: fully occluded by the front card until swipe/decision.
    local CARD_Y = -32
    local CARD_H = 320
    local CARD_W = 300
    local PORTRAIT = 128

    local function MakeScrollArea(parent, top, bottom, opts)
        opts = opts or {}
        local rightInset = opts.withBar and 28 or 10
        local scroll = CreateFrame("ScrollFrame", nil, parent)
        scroll:SetPoint("TOPLEFT", 10, top)
        scroll:SetPoint("BOTTOMRIGHT", -rightInset, bottom)
        local child = CreateFrame("Frame", nil, scroll)
        local w = (parent.GetWidth and parent:GetWidth()) or CARD_W
        if child.SetSize then child:SetSize(w - (10 + rightInset), 200) end
        if scroll.SetScrollChild then scroll:SetScrollChild(child) end
        if scroll.EnableMouseWheel then scroll:EnableMouseWheel(true) end

        local bar, upBtn, downBtn, thumb
        local function GetMaxScroll()
            local viewH = (scroll.GetHeight and scroll:GetHeight()) or 0
            local contentH = (child.GetHeight and child:GetHeight()) or 0
            return math.max(0, contentH - viewH)
        end
        local function UpdateBar()
            if not bar then return end
            local maxScroll = GetMaxScroll()
            if maxScroll <= 0 then
                if bar.Hide then bar:Hide() end
                return
            end
            if bar.Show then bar:Show() end
            local barH = (bar.GetHeight and bar:GetHeight()) or 0
            local trackH = math.max(1, barH - 32)
            local viewH = (scroll.GetHeight and scroll:GetHeight()) or 1
            local contentH = (child.GetHeight and child:GetHeight()) or 1
            local thumbH = math.max(18, math.floor(trackH * (viewH / math.max(contentH, 1))))
            if thumb and thumb.SetHeight then thumb:SetHeight(thumbH) end
            local cur = (scroll.GetVerticalScroll and scroll:GetVerticalScroll()) or 0
            local ratio = (maxScroll > 0) and (cur / maxScroll) or 0
            local maxOffset = math.max(0, trackH - thumbH)
            if thumb and thumb.ClearAllPoints then
                thumb:ClearAllPoints()
                thumb:SetPoint("TOP", bar, "TOP", 0, -(16 + (maxOffset * ratio)))
            end
        end

        if opts.withBar then
            bar = CreateFrame("Frame", nil, parent)
            bar:SetWidth(16)
            bar:SetPoint("TOPRIGHT", -6, top)
            bar:SetPoint("BOTTOMRIGHT", -6, bottom)
            local track = bar:CreateTexture(nil, "BACKGROUND")
            track:SetPoint("TOPLEFT", 3, -16)
            track:SetPoint("BOTTOMRIGHT", -3, 16)
            track:SetColorTexture(0.10, 0.10, 0.10, 0.7)

            upBtn = CreateFrame("Button", nil, bar)
            upBtn:SetSize(16, 16)
            upBtn:SetPoint("TOP", bar, "TOP", 0, 0)
            local upTex = upBtn:CreateTexture(nil, "ARTWORK")
            upTex:SetAllPoints()
            if not SetTextureSafe(upTex, "Interface\\Buttons\\UI-ScrollBar-ScrollUpButton-Up") then
                upTex:SetColorTexture(0.6, 0.55, 0.3, 0.9)
            end
            upBtn:SetScript("OnClick", function()
                local cur = (scroll.GetVerticalScroll and scroll:GetVerticalScroll()) or 0
                local next = math.max(0, cur - 24)
                if scroll.SetVerticalScroll then scroll:SetVerticalScroll(next) end
                UpdateBar()
            end)

            downBtn = CreateFrame("Button", nil, bar)
            downBtn:SetSize(16, 16)
            downBtn:SetPoint("BOTTOM", bar, "BOTTOM", 0, 0)
            local downTex = downBtn:CreateTexture(nil, "ARTWORK")
            downTex:SetAllPoints()
            if not SetTextureSafe(downTex, "Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up") then
                downTex:SetColorTexture(0.6, 0.55, 0.3, 0.9)
            end
            downBtn:SetScript("OnClick", function()
                local cur = (scroll.GetVerticalScroll and scroll:GetVerticalScroll()) or 0
                local next = math.min(GetMaxScroll(), cur + 24)
                if scroll.SetVerticalScroll then scroll:SetVerticalScroll(next) end
                UpdateBar()
            end)

            thumb = CreateFrame("Button", nil, bar)
            thumb:SetSize(16, 24)
            thumb:SetPoint("TOP", bar, "TOP", 0, -16)
            local thumbTex = thumb:CreateTexture(nil, "ARTWORK")
            thumbTex:SetPoint("TOPLEFT", 2, 0)
            thumbTex:SetPoint("BOTTOMRIGHT", -2, 0)
            if not SetTextureSafe(thumbTex, "Interface\\Buttons\\UI-ScrollBar-Knob") then
                thumbTex:SetColorTexture(0.85, 0.72, 0.25, 0.85)
            end
            thumb:EnableMouse(true)
            thumb:RegisterForDrag("LeftButton")
            thumb:SetScript("OnDragStart", function(self)
                local _, startY = 0, 0
                if type(GetCursorPosition) == "function" then _, startY = GetCursorPosition() end
                local scale = (self.GetEffectiveScale and self:GetEffectiveScale()) or (UIParent and UIParent:GetEffectiveScale()) or 1
                startY = startY / scale
                local startScroll = (scroll.GetVerticalScroll and scroll:GetVerticalScroll()) or 0
                self:SetScript("OnUpdate", function()
                    local _, y = 0, 0
                    if type(GetCursorPosition) == "function" then _, y = GetCursorPosition() end
                    local s = (self.GetEffectiveScale and self:GetEffectiveScale()) or (UIParent and UIParent:GetEffectiveScale()) or 1
                    y = y / s
                    local deltaY = startY - y
                    local barH = (bar.GetHeight and bar:GetHeight()) or 1
                    local trackH = math.max(1, barH - 32 - ((thumb.GetHeight and thumb:GetHeight()) or 24))
                    local maxScroll = GetMaxScroll()
                    if maxScroll <= 0 or trackH <= 0 then return end
                    local newScroll = startScroll + (deltaY / trackH) * maxScroll
                    if newScroll < 0 then newScroll = 0 end
                    if newScroll > maxScroll then newScroll = maxScroll end
                    if scroll.SetVerticalScroll then scroll:SetVerticalScroll(newScroll) end
                    UpdateBar()
                end)
            end)
            thumb:SetScript("OnDragStop", function(self)
                self:SetScript("OnUpdate", nil)
            end)
            scroll._bar = bar
        end

        scroll:SetScript("OnMouseWheel", function(self, delta)
            local cur = (self.GetVerticalScroll and self:GetVerticalScroll()) or 0
            local maxH = GetMaxScroll()
            local next = cur - (delta * 24)
            if next < 0 then next = 0 end
            if next > maxH then next = maxH end
            if self.SetVerticalScroll then self:SetVerticalScroll(next) end
            UpdateBar()
        end)
        scroll.child = child
        scroll.UpdateBar = UpdateBar
        scroll.Reset = function(self)
            if self.SetVerticalScroll then self:SetVerticalScroll(0) end
            UpdateBar()
        end
        UpdateBar()
        return scroll
    end

    local function SetupCardContent(card, opts)
        opts = opts or {}
        local portrait = card:CreateTexture(nil, "ARTWORK")
        portrait:SetSize(128, 128)
        portrait:SetPoint("TOP", 0, -8)
        portrait:Hide()
        card.model = portrait

        local modelBg = card:CreateTexture(nil, "BORDER")
        modelBg:SetPoint("TOP", 0, -8)
        modelBg:SetSize(128, 128)
        modelBg:SetColorTexture(0, 0, 0, 1)
        card.modelBg = modelBg

        local portraitFrame = CreateFrame("Frame", nil, card, BackdropTemplateMixin and "BackdropTemplate" or nil)
        portraitFrame:SetPoint("TOPLEFT", modelBg, "TOPLEFT", -2, 2)
        portraitFrame:SetPoint("BOTTOMRIGHT", modelBg, "BOTTOMRIGHT", 2, -2)
        if portraitFrame.SetBackdrop then
            pcall(function()
                portraitFrame:SetBackdrop({
                    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                    edgeSize = 14,
                    insets = { left = 3, right = 3, top = 3, bottom = 3 },
                })
                portraitFrame:SetBackdropBorderColor(0.85, 0.72, 0.25, 0.9)
            end)
        end

        card.title = MakeText(card, "", 16, { 1, 0.88, 0.45, 1 })
        card.title:SetPoint("TOPLEFT", 10, -(8 + 128 + 14))
        card.title:SetPoint("TOPRIGHT", -10, -(8 + 128 + 14))
        card.title:SetJustifyH("CENTER")

        -- faction left of name, class right of level (repositioned after title text is set)
        card.factionIcon = card:CreateTexture(nil, "ARTWORK")
        card.factionIcon:SetSize(20, 20)
        card.factionIcon:SetPoint("RIGHT", card.title, "CENTER", -40, 0)
        card.factionIcon:Hide()
        card.classIcon = card:CreateTexture(nil, "ARTWORK")
        card.classIcon:SetSize(20, 20)
        card.classIcon:SetPoint("LEFT", card.title, "CENTER", 40, 0)
        card.classIcon:Hide()

        card.details = MakeText(card, "", 11, COLORS.muted)
        card.details:SetPoint("TOPLEFT", 10, -(8 + 128 + 38))
        card.details:SetPoint("TOPRIGHT", -10, -(8 + 128 + 38))
        card.details:SetJustifyH("CENTER")

        local divider = card:CreateTexture(nil, "ARTWORK")
        divider:SetPoint("TOPLEFT", 18, -(8 + 128 + 78))
        divider:SetPoint("TOPRIGHT", -18, -(8 + 128 + 78))
        if divider.SetHeight then divider:SetHeight(1) end
        divider:SetColorTexture(0.85, 0.72, 0.25, 0.18)
        card.divider = divider

        local bodyTop = -(8 + 128 + 86)
        local contentParent = card
        local scroll = nil
        if not opts.stretch then
            scroll = MakeScrollArea(card, bodyTop, 8, { withBar = true })
            contentParent = scroll.child
            card.scroll = scroll
        else
            local body = CreateFrame("Frame", nil, card)
            body:SetPoint("TOPLEFT", 10, bodyTop)
            body:SetPoint("TOPRIGHT", -10, bodyTop)
            body:SetHeight(200)
            contentParent = body
            card.body = body
            card.scroll = nil
        end

        local function MakeSectionLabel(text)
            local fs = MakeText(contentParent, text, 10, { 0.95, 0.78, 0.30, 1 })
            fs:SetJustifyH("LEFT")
            return fs
        end

        card.lookingLabel = MakeSectionLabel(L.LOOKING_FOR)
        card.looking = MakeText(contentParent, "", 12, { 0.95, 0.93, 0.88, 1 })
        card.looking:SetJustifyH("LEFT")
        card.interestsLabel = MakeSectionLabel(L.INTERESTS)
        card.interests = MakeText(contentParent, "", 12, { 0.95, 0.93, 0.88, 1 })
        card.interests:SetJustifyH("LEFT")
        card.bioLabel = MakeSectionLabel(L.BIO_LABEL)
        card.bio = MakeText(contentParent, "", 12, { 0.88, 0.85, 0.80, 1 })
        card.bio:SetJustifyH("LEFT")

        card.LayoutText = function(self)
            -- details is outside the scroll/body (meta line)
            if self.details then
                self.details:SetText(self._detailsText or "")
            end
            local y = 0
            local function place(label, fs, text)
                local has = text and text ~= ""
                if has then
                    if label then
                        label:ClearAllPoints()
                        label:SetPoint("TOPLEFT", 0, -y)
                        label:SetPoint("TOPRIGHT", 0, -y)
                        label:Show()
                        y = y + 14
                    end
                    fs:ClearAllPoints()
                    fs:SetPoint("TOPLEFT", 0, -y)
                    fs:SetPoint("TOPRIGHT", 0, -y)
                    fs:SetText(text)
                    fs:Show()
                    local h = 14
                    if fs.GetStringHeight then pcall(function() h = fs:GetStringHeight() or 14 end) end
                    if h < 14 then h = 14 end
                    y = y + h + 10
                else
                    if label then label:Hide() end
                    fs:Hide()
                    fs:SetText("")
                end
            end
            place(self.lookingLabel, self.looking, self._lookingText)
            place(self.interestsLabel, self.interests, self._interestsText)
            place(self.bioLabel, self.bio, self._bioText)
            if y < 1 then y = 1 end
            if self.scroll and self.scroll.child and self.scroll.child.SetHeight then
                self.scroll.child:SetHeight(y + 8)
                if self.scroll.UpdateBar then self.scroll:UpdateBar() end
            end
            if self.body then
                if self.body.SetHeight then self.body:SetHeight(y + 8) end
                local total = math.abs(bodyTop) + y + 18
                if total < 260 then total = 260 end
                if self.SetHeight then self:SetHeight(total) end
            end
            if self.scroll and self.scroll.Reset then self.scroll:Reset() end
        end
    end

    discover.stack = {}
    local stack2 = MakePanel(discover, CARD_W, CARD_H, { 0.10, 0.09, 0.12, 1 })
    stack2:SetPoint("TOP", 0, CARD_Y)
    if stack2.SetAlpha then stack2:SetAlpha(1) end

    local stack1 = MakePanel(discover, CARD_W, CARD_H, { 0.10, 0.09, 0.12, 1 })
    stack1:SetPoint("TOP", 0, CARD_Y)
    if stack1.SetAlpha then stack1:SetAlpha(1) end
    SetupCardContent(stack1)

    discover.stack[1] = stack1
    discover.stack[2] = stack2

    local card = MakePanel(discover, CARD_W, CARD_H, { 0.10, 0.09, 0.12, 1 })
    card:SetPoint("TOP", 0, CARD_Y)

    local baseLevel = (discover.GetFrameLevel and discover:GetFrameLevel()) or 0
    if stack2.SetFrameLevel then stack2:SetFrameLevel(baseLevel + 1) end
    if stack1.SetFrameLevel then stack1:SetFrameLevel(baseLevel + 2) end
    if card.SetFrameLevel then card:SetFrameLevel(baseLevel + 5) end

    SetupCardContent(card)

    -- Expose front card fields for RefreshDiscover
    discover.model = card.model
    discover.modelBg = card.modelBg
    discover.title = card.title
    discover.details = card.details
    discover.looking = card.looking
    discover.interests = card.interests
    discover.bio = card.bio
    discover.scroll = card.scroll
    discover.card = card
    discover.front = card
    discover.classIcon = card.classIcon
    discover.factionIcon = card.factionIcon

    discover.swipeHint = MakeText(card, "", 16, COLORS.accent)
    discover.swipeHint:SetPoint("TOP", 0, -2)
    discover.swipeHint:SetJustifyH("CENTER")
    discover.swipeHint:Hide()

    local function ResetCardPosition()
        if card.ClearAllPoints then card:ClearAllPoints() end
        card:SetPoint("TOP", 0, CARD_Y)
        if card.SetAlpha then card:SetAlpha(1) end
        if discover.swipeHint then discover.swipeHint:Hide() end
    end
    discover.ResetCardPosition = ResetCardPosition

    local function DoLike()
        if currentCandidate then
            ns.Comm.SendDecision(currentCandidate.name, "LIKE")
            RefreshDiscover()
        end
    end
    local function DoPass()
        if currentCandidate then
            ns.Comm.SendDecision(currentCandidate.name, "PASS")
            RefreshDiscover()
        end
    end

    -- Swipe gesture: drag card left = PASS, right = LIKE.
    card:EnableMouse(true)
    card:SetMovable(true)

    local function SwipeBegin(self)
        if not currentCandidate then return end
        local startX, startY = 0, 0
        if type(GetCursorPosition) == "function" then startX, startY = GetCursorPosition() end
        local scale = (self.GetEffectiveScale and self:GetEffectiveScale()) or (UIParent and UIParent:GetEffectiveScale()) or 1
        startX = startX / scale
        startY = startY / scale
        self._swipeStartX = startX
        self._swipeStartY = startY
        self._swipeDX = 0
        self._swipeDY = 0
        self._swiping = true
        self:SetScript("OnUpdate", function()
            if self._swiping and type(IsMouseButtonDown) == "function" then
                local down = false
                pcall(function() down = IsMouseButtonDown("LeftButton") end)
                if not down then
                    -- Safety: release if mouse up was missed.
                    if self._swipeEnd then self._swipeEnd(self) end
                    return
                end
            end
            local x, y = 0, 0
            if type(GetCursorPosition) == "function" then x, y = GetCursorPosition() end
            local s = (self.GetEffectiveScale and self:GetEffectiveScale()) or (UIParent and UIParent:GetEffectiveScale()) or 1
            local dx = (x / s) - (self._swipeStartX or (x / s))
            local dy = (y / s) - (self._swipeStartY or (y / s))
            self._swipeDX = dx
            self._swipeDY = dy
            if self.ClearAllPoints then self:ClearAllPoints() end
            self:SetPoint("TOP", dx, CARD_Y + dy)
            local hint = discover.swipeHint
            if hint then
                if dx <= -60 then
                    hint:SetText("< " .. L.PASS .. "!")
                    if hint.SetTextColor then hint:SetTextColor(0.85, 0.82, 0.75, 1) end
                    hint:Show()
                elseif dx >= 60 then
                    hint:SetText(L.LIKE .. "! >")
                    if hint.SetTextColor then hint:SetTextColor(0.95, 0.35, 0.55, 1) end
                    hint:Show()
                elseif dx <= -25 then
                    hint:SetText("< " .. L.PASS)
                    if hint.SetTextColor then hint:SetTextColor(0.75, 0.72, 0.68, 0.8) end
                    hint:Show()
                elseif dx >= 25 then
                    hint:SetText(L.LIKE .. " >")
                    if hint.SetTextColor then hint:SetTextColor(0.75, 0.35, 0.50, 0.8) end
                    hint:Show()
                else
                    hint:Hide()
                end
            end
        end)
    end

    local function SwipeEnd(self)
        if not self._swiping then return end
        self._swiping = false
        self:SetScript("OnUpdate", nil)
        local dx = self._swipeDX or 0
        self._swipeDX = 0
        self._swipeDY = 0
        self._swipeStartX = nil
        self._swipeStartY = nil
        if dx <= -60 then
            DoPass()
        elseif dx >= 60 then
            DoLike()
        else
            ResetCardPosition()
        end
    end
    card._swipeEnd = SwipeEnd

    card:RegisterForDrag("LeftButton")
    card:SetScript("OnDragStart", SwipeBegin)
    card:SetScript("OnDragStop", SwipeEnd)
    card:SetScript("OnMouseDown", function(self, button)
        button = button or arg1
        if button == "LeftButton" then SwipeBegin(self) end
    end)
    card:SetScript("OnMouseUp", function(self, button)
        button = button or arg1
        if button == "LeftButton" then SwipeEnd(self) end
    end)

    MakeFlatButton(discover, "X", 120, 32, COLORS.pass, function()
        DoPass()
    end):SetPoint("TOP", -66, -366)
    MakeFlatButton(discover, "+", 120, 32, COLORS.like, function()
        DoLike()
    end):SetPoint("TOP", 66, -366)

    -- Likes tab (incoming likes stack here until returned or passed)
    local likes = MakePanel(content, 304, 390, { 0, 0, 0, 0 })
    likes:SetAllPoints()
    likes:Hide()
    panels.likes = likes
    likes.empty = MakeText(likes, L.NO_INCOMING_LIKES, 13, COLORS.muted)
    likes.empty:SetPoint("TOPLEFT", 20, -30)
    likes.empty:SetPoint("TOPRIGHT", -20, -30)
    likes.empty:SetJustifyH("CENTER")
    likes.rows = {}
    panels.likes = likes

    -- Matches tab
    local matches = MakePanel(content, 304, 390, { 0, 0, 0, 0 })
    matches:SetAllPoints()
    matches:Hide()
    panels.matches = matches
    matches.empty = MakeText(matches, L.NO_MATCHES, 13, COLORS.muted)
    matches.empty:SetPoint("TOPLEFT", 20, -30)
    matches.empty:SetPoint("TOPRIGHT", -20, -30)
    matches.empty:SetJustifyH("CENTER")
    matches.rows = {}
    panels.matches = matches

    -- Profile tab
    local profile = MakePanel(content, 304, 390, { 0, 0, 0, 0 })
    profile:SetAllPoints()
    profile:Hide()
    panels.profile = profile

    local pScroll = CreateFrame("ScrollFrame", nil, profile)
    pScroll:SetPoint("TOPLEFT", 0, 0)
    pScroll:SetPoint("BOTTOMRIGHT", -20, 0)
    local pChild = CreateFrame("Frame", nil, pScroll)
    pChild:SetSize(280, 1000)
    if pScroll.SetScrollChild then pScroll:SetScrollChild(pChild) end
    if pScroll.EnableMouseWheel then pScroll:EnableMouseWheel(true) end

    local pBar = CreateFrame("Frame", nil, profile)
    pBar:SetWidth(16)
    pBar:SetPoint("TOPRIGHT", -2, -2)
    pBar:SetPoint("BOTTOMRIGHT", -2, 2)
    local pTrack = pBar:CreateTexture(nil, "BACKGROUND")
    pTrack:SetPoint("TOPLEFT", 3, -16)
    pTrack:SetPoint("BOTTOMRIGHT", -3, 16)
    pTrack:SetColorTexture(0.10, 0.10, 0.10, 0.7)

    local pUp = CreateFrame("Button", nil, pBar)
    pUp:SetSize(16, 16)
    pUp:SetPoint("TOP", pBar, "TOP", 0, 0)
    local pUpTex = pUp:CreateTexture(nil, "ARTWORK")
    pUpTex:SetAllPoints()
    if not SetTextureSafe(pUpTex, "Interface\\Buttons\\UI-ScrollBar-ScrollUpButton-Up") then
        pUpTex:SetColorTexture(0.6, 0.55, 0.3, 0.9)
    end

    local pDown = CreateFrame("Button", nil, pBar)
    pDown:SetSize(16, 16)
    pDown:SetPoint("BOTTOM", pBar, "BOTTOM", 0, 0)
    local pDownTex = pDown:CreateTexture(nil, "ARTWORK")
    pDownTex:SetAllPoints()
    if not SetTextureSafe(pDownTex, "Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up") then
        pDownTex:SetColorTexture(0.6, 0.55, 0.3, 0.9)
    end

    local pThumb = CreateFrame("Button", nil, pBar)
    pThumb:SetSize(16, 24)
    pThumb:SetPoint("TOP", pBar, "TOP", 0, -16)
    local pThumbTex = pThumb:CreateTexture(nil, "ARTWORK")
    pThumbTex:SetPoint("TOPLEFT", 2, 0)
    pThumbTex:SetPoint("BOTTOMRIGHT", -2, 0)
    if not SetTextureSafe(pThumbTex, "Interface\\Buttons\\UI-ScrollBar-Knob") then
        pThumbTex:SetColorTexture(0.85, 0.72, 0.25, 0.85)
    end

    local function GetProfileMaxScroll()
        local viewH = (pScroll.GetHeight and pScroll:GetHeight()) or 0
        local contentH = (pChild.GetHeight and pChild:GetHeight()) or 0
        return math.max(0, contentH - viewH)
    end

    local function UpdateProfileScrollBar()
        local maxScroll = GetProfileMaxScroll()
        if maxScroll <= 0 then
            if pBar.Hide then pBar:Hide() end
            return
        end
        if pBar.Show then pBar:Show() end
        local barH = (pBar.GetHeight and pBar:GetHeight()) or 1
        local trackH = math.max(1, barH - 32)
        local viewH = (pScroll.GetHeight and pScroll:GetHeight()) or 1
        local contentH = (pChild.GetHeight and pChild:GetHeight()) or 1
        local thumbH = math.max(18, math.floor(trackH * (viewH / math.max(contentH, 1))))
        if pThumb.SetHeight then pThumb:SetHeight(thumbH) end
        local cur = (pScroll.GetVerticalScroll and pScroll:GetVerticalScroll()) or 0
        local ratio = cur / maxScroll
        local maxOffset = math.max(0, trackH - thumbH)
        if pThumb.ClearAllPoints then pThumb:ClearAllPoints() end
        pThumb:SetPoint("TOP", pBar, "TOP", 0, -(16 + (maxOffset * ratio)))
    end

    pUp:SetScript("OnClick", function()
        local cur = (pScroll.GetVerticalScroll and pScroll:GetVerticalScroll()) or 0
        local next = math.max(0, cur - 28)
        if pScroll.SetVerticalScroll then pScroll:SetVerticalScroll(next) end
        UpdateProfileScrollBar()
    end)
    pDown:SetScript("OnClick", function()
        local cur = (pScroll.GetVerticalScroll and pScroll:GetVerticalScroll()) or 0
        local next = math.min(GetProfileMaxScroll(), cur + 28)
        if pScroll.SetVerticalScroll then pScroll:SetVerticalScroll(next) end
        UpdateProfileScrollBar()
    end)
    pThumb:EnableMouse(true)
    pThumb:RegisterForDrag("LeftButton")
    pThumb:SetScript("OnDragStart", function(self)
        local _, startY = 0, 0
        if type(GetCursorPosition) == "function" then _, startY = GetCursorPosition() end
        local scale = (self.GetEffectiveScale and self:GetEffectiveScale()) or (UIParent and UIParent:GetEffectiveScale()) or 1
        startY = startY / scale
        local startScroll = (pScroll.GetVerticalScroll and pScroll:GetVerticalScroll()) or 0
        self:SetScript("OnUpdate", function()
            local _, y = 0, 0
            if type(GetCursorPosition) == "function" then _, y = GetCursorPosition() end
            local s = (self.GetEffectiveScale and self:GetEffectiveScale()) or (UIParent and UIParent:GetEffectiveScale()) or 1
            y = y / s
            local deltaY = startY - y
            local barH = (pBar.GetHeight and pBar:GetHeight()) or 1
            local trackH = math.max(1, barH - 32 - ((pThumb.GetHeight and pThumb:GetHeight()) or 24))
            local maxScroll = GetProfileMaxScroll()
            if maxScroll <= 0 or trackH <= 0 then return end
            local newScroll = startScroll + (deltaY / trackH) * maxScroll
            if newScroll < 0 then newScroll = 0 end
            if newScroll > maxScroll then newScroll = maxScroll end
            if pScroll.SetVerticalScroll then pScroll:SetVerticalScroll(newScroll) end
            UpdateProfileScrollBar()
        end)
    end)
    pThumb:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)

    pScroll:SetScript("OnMouseWheel", function(self, delta)
        local cur = (self.GetVerticalScroll and self:GetVerticalScroll()) or 0
        local maxH = math.max(0, ((pChild.GetHeight and pChild:GetHeight()) or 0) - ((self.GetHeight and self:GetHeight()) or 0))
        local next = cur - (delta * 28)
        if next < 0 then next = 0 end
        if next > maxH then next = maxH end
        if self.SetVerticalScroll then self:SetVerticalScroll(next) end
        UpdateProfileScrollBar()
    end)
    if pScroll.HookScript then
        pScroll:HookScript("OnSizeChanged", function() UpdateProfileScrollBar() end)
    end
    profile.scroll = pScroll
    profile.scrollChild = pChild
    profile.UpdateScrollBar = UpdateProfileScrollBar

    profile.toggle = MakeFlatButton(pChild, "", 280, 30, { 0.16, 0.14, 0.12, 1 }, function()
        db.settings.shareProfile = not db.settings.shareProfile
        RefreshProfile()
    end)
    profile.toggle.label:SetJustifyH("CENTER")
    profile.toggle.label:ClearAllPoints()
    profile.toggle.label:SetPoint("CENTER", 0, 0)
    profile.toggle:SetPoint("TOP", 0, -8)

    -- Player preview card (same as discover, stretches)
    local pCard = MakePanel(pChild, 280, CARD_H, { 0.10, 0.09, 0.12, 1 })
    pCard:SetPoint("TOP", 0, -44)
    SetupCardContent(pCard, { stretch = true })
    profile.preview = pCard

    local editFrame = CreateFrame("Frame", nil, pChild)
    editFrame:SetSize(280, 320)
    editFrame:SetPoint("TOP", 0, -44 - CARD_H - 16)
    profile.editFrame = editFrame

    local function MakeChip(parent, label, width)
        local b = MakeButton(parent, label, width, 24, nil, function() end, 11)
        b._selected = false
        b.SetSelected = function(self, on)
            self._selected = on and true or false
            if self.label and self.label.SetTextColor then
                if self._selected then
                    self.label:SetTextColor(1, 0.88, 0.35, 1)
                else
                    self.label:SetTextColor(0.8, 0.8, 0.8, 1)
                end
            end
        end
        b:SetScript("OnClick", function(self)
            self:SetSelected(not self._selected)
        end)
        b:SetSelected(false)
        return b
    end

    local y = 0
    local lookingLabel = MakeText(editFrame, L.LOOKING_FOR, 12, { 1, 0.82, 0, 1 })
    lookingLabel:SetPoint("TOP", 0, y)
    lookingLabel:SetJustifyH("CENTER")
    y = y - 22
    profile.lookingForChips = {}
    local lookingOptions = { "Mazmorras", "Amigos", "Amor" }
    local lookingWidths = { ["Mazmorras"] = 96, ["Amigos"] = 84, ["Amor"] = 84 }
    local totalL = 0
    for _, opt in ipairs(lookingOptions) do totalL = totalL + (lookingWidths[opt] or 84) end
    totalL = totalL + 8 * (#lookingOptions - 1)
    local lx = (280 - totalL) / 2
    for _, opt in ipairs(lookingOptions) do
        local w = lookingWidths[opt] or 84
        local chip = MakeChip(editFrame, opt, w)
        chip:SetPoint("TOPLEFT", lx, y)
        profile.lookingForChips[opt] = chip
        lx = lx + w + 8
    end
    y = y - 36

    local interestsLabel = MakeText(editFrame, L.INTERESTS, 12, { 1, 0.82, 0, 1 })
    interestsLabel:SetPoint("TOP", 0, y)
    interestsLabel:SetJustifyH("CENTER")
    y = y - 22
    profile.interestsChips = {}
    local interestsOptions = { "Explorar", "Fashion", "RP", "PVP", "PVE", "Descanso" }
    local rowW = 86 * 3 + 8 * 2
    local ix, iy = (280 - rowW) / 2, y
    for i, opt in ipairs(interestsOptions) do
        local w = 86
        local chip = MakeChip(editFrame, opt, w)
        chip:SetPoint("TOPLEFT", ix, iy)
        profile.interestsChips[opt] = chip
        ix = ix + w + 8
        if i == 3 then
            ix = (280 - rowW) / 2
            iy = iy - 30
        end
    end
    y = iy - 40

    local bioLabel = MakeText(editFrame, L.BIO_LABEL, 12, { 1, 0.82, 0, 1 })
    bioLabel:SetPoint("TOP", 0, y)
    bioLabel:SetJustifyH("CENTER")
    y = y - 4

    local bioBox = CreateFrame("EditBox", nil, editFrame, BackdropTemplateMixin and "BackdropTemplate" or nil)
    bioBox:SetSize(280, 72)
    bioBox:SetPoint("TOP", 0, y - 16)
    bioBox:SetAutoFocus(false)
    if bioBox.SetMultiLine then bioBox:SetMultiLine(true) end
    if bioBox.SetMaxLetters then bioBox:SetMaxLetters(240) end
    if bioBox.SetTextInsets then bioBox:SetTextInsets(8, 8, 8, 8) end
    if bioBox.SetFontObject then bioBox:SetFontObject(GameFontHighlightSmall) end
    if bioBox.SetBackdrop then
        pcall(function()
            bioBox:SetBackdrop({
                bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                tile = true, tileSize = 16, edgeSize = 12,
                insets = { left = 3, right = 3, top = 3, bottom = 3 },
            })
            bioBox:SetBackdropColor(0.05, 0.04, 0.08, 0.95)
            bioBox:SetBackdropBorderColor(0.6, 0.58, 0.52, 0.9)
        end)
    else
        Solid(bioBox, "BACKGROUND", { 0.05, 0.04, 0.08, 0.95 })
    end
    bioBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    profile.bio = bioBox

    y = y - 16 - 72 - 16
    profile.save = MakeFlatButton(editFrame, L.SAVE, 160, 30, { 0.45, 0.16, 0.26, 1 }, function()
        local selectedLooking = {}
        for _, opt in ipairs(lookingOptions) do
            local chip = profile.lookingForChips and profile.lookingForChips[opt]
            if chip and chip._selected then selectedLooking[#selectedLooking + 1] = opt end
        end
        local selectedInterests = {}
        for _, opt in ipairs(interestsOptions) do
            local chip = profile.interestsChips and profile.interestsChips[opt]
            if chip and chip._selected then selectedInterests[#selectedInterests + 1] = opt end
        end
        db.profile.lookingFor = Protocol.Sanitize(table.concat(selectedLooking, ", "), 40)
        db.profile.interests = Protocol.Sanitize(table.concat(selectedInterests, ", "), 40)
        db.profile.bio = Protocol.Sanitize(profile.bio:GetText() or "", 240)
        if RefreshProfile then RefreshProfile() end
        print("|cffFF6B9DSoulbound:|r", L.PROFILE_SAVED)
    end)
    profile.save:SetPoint("TOP", 0, y)

    local editHeight = math.abs(y) + 50
    editFrame:SetHeight(editHeight)
    profile.LayoutProfile = function()
        local cardH = (pCard.GetHeight and pCard:GetHeight()) or CARD_H
        if editFrame.ClearAllPoints then editFrame:ClearAllPoints() end
        editFrame:SetPoint("TOP", 0, -44 - cardH - 16)
        local totalHeight = 44 + cardH + 16 + editHeight + 20
        if pChild.SetHeight then pChild:SetHeight(totalHeight) end
        if profile.UpdateScrollBar then profile.UpdateScrollBar() end
    end
    profile.LayoutProfile()

    mainFrame:Hide()
    SelectTab("discover")
end

local function UpdateMinimapButtonPosition(button, angle)
    local radius = ((Minimap and (Minimap:GetWidth() or 140)) or 140) / 2 + 10
    local rad = math.rad(angle or 220)
    local x = math.cos(rad) * radius
    local y = math.sin(rad) * radius
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function CreateMinimapButton()
    if _G.SoulboundMinimapButton or type(Minimap) ~= "table" then return end
    local b = CreateFrame("Button", "SoulboundMinimapButton", Minimap)
    b:SetSize(32, 32)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel((Minimap:GetFrameLevel() or 0) + 10)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetMovable(true)

    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(22, 22)
    bg:SetPoint("CENTER", 0, 0)
    SetTextureSafe(bg, "Interface\\Minimap\\UI-Minimap-Background")

    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetPoint("CENTER", 0, 1)
    if not SetTextureSafe(icon, "Interface\\Icons\\INV_ValentinesCandy") then
        icon:SetColorTexture(1, 0.42, 0.61, 1)
    end
    b.icon = icon

    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetSize(54, 54)
    border:SetPoint("TOPLEFT", 0, 0)
    SetTextureSafe(border, "Interface\\Minimap\\MiniMap-TrackingBorder")

    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetSize(24, 24)
    hl:SetPoint("CENTER", 0, 0)
    SetTextureSafe(hl, "Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local angle = (db and db.settings and db.settings.minimapAngle) or 220
    UpdateMinimapButtonPosition(b, angle)

    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            cx, cy = cx / scale, cy / scale
            local a = math.deg(math.atan2(cy - my, cx - mx))
            if db and db.settings then db.settings.minimapAngle = a end
            UpdateMinimapButtonPosition(self, a)
        end)
    end)
    b:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)
    b:SetScript("OnClick", function()
        UI.Toggle()
    end)
    b:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(L.ADDON_TITLE, 1, 0.82, 0)
        GameTooltip:AddLine("Click: abrir/cerrar", 1, 1, 1)
        GameTooltip:AddLine("Arrastrar: mover", 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
end

function UI.Init(database)
    db = database
    if _G.SoulboundTestFrame and type(_G.SoulboundTestFrame.Hide) == "function" then
        _G.SoulboundTestFrame:Hide()
    end
    BuildUI()
    CreateMinimapButton()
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

if ns then ns.UI = UI end
return UI
