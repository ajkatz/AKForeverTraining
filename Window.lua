-- Window: '/aht' - the list of every pet ability with its ranks, coloured by what you have, each rank
-- opening onto the beasts that teach it; and a Beasts view that answers for any beast - typed, or your
-- target - what it knows and what its family can learn.
--
-- The window is ours alone: a plain frame with Blizzard's tooltip backdrop, dragged by its title, its
-- place remembered; rows are plain buttons in a scroll frame. Nothing protected, nothing of Blizzard's touched.
local _, ns = ...

local Window = {}
ns.Window = Window

local Lookup, Known = ns.Lookup, ns.Known

local WIDTH, HEIGHT, PAD, ROW = 600, 460, 12, 16
local DEFAULT_POSITION = { point = "CENTER", relativePoint = "CENTER", x = 0, y = 60 }
local BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}
local COLOUR = {
    known = "|cff60ff60", pet = "|cff80d0ff", trainer = "|cffffd100", nobody = "|cff9d9d9d", missing = "|cffff8080", open = "|cff9d9d9d",
    dim = "|cff808080", head = "|cffffd100", text = "|cffffffff", note = "|cffabd473",
}
local WORD = {
    known = "known", pet = "your pet has it", trainer = "the pet trainer sells it", nobody = "nobody known to teach it",
    missing = "not learned", open = "open Beast Training once",
}

local window, widgets, rows = nil, {}, {}
Window.view = "abilities"
Window.expanded = {}  -- [ability name] = true
Window.openRanks = {} -- [ability name .. ":" .. rank] = true
Window.openBeasts = {} -- [beast name] = true
Window.query = ""

------------------------------------------------------------------------
-- Building the frame
------------------------------------------------------------------------
local function savePosition()
    local point, _, relativePoint, x, y = window:GetPoint(1)
    if type(point) == "string" and type(x) == "number" and type(y) == "number" and ns.cdb then
        ns.cdb.options.window = { point = point, relativePoint = relativePoint or point, x = x, y = y }
    end
end

local function place()
    local saved = ns.cdb and ns.cdb.options and ns.cdb.options.window
    local position = (type(saved) == "table" and type(saved.x) == "number" and type(saved.y) == "number") and saved or DEFAULT_POSITION
    window:ClearAllPoints()
    window:SetPoint(position.point or "CENTER", UIParent, position.relativePoint or position.point or "CENTER", position.x, position.y)
end

local function button(parent, label, width, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetText(label)
    b:SetScript("OnClick", function()
        ns.SafeCall(onClick)
    end)
    return b
end

local function text(parent, font, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", font)
    fs:SetJustifyH(justify or "LEFT")
    return fs
end

local function build()
    if window then
        return
    end
    local template = (type(BackdropTemplateMixin) == "table") and "BackdropTemplate" or nil
    window = CreateFrame("Frame", "AKForeverHunterTrainingWindow", UIParent, template)
    window:SetSize(WIDTH, HEIGHT)
    window:SetFrameStrata("MEDIUM")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", function(self)
        self:StartMoving()
    end)
    window:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        ns.SafeCall(savePosition)
    end)
    if type(window.SetBackdrop) == "function" then
        window:SetBackdrop(BACKDROP)
        local c = TOOLTIP_DEFAULT_BACKGROUND_COLOR
        if c and type(c.r) == "number" then
            window:SetBackdropColor(c.r, c.g, c.b, 0.95)
        else
            window:SetBackdropColor(0.09, 0.09, 0.19, 0.95)
        end
    end
    place()

    local w = widgets
    w.title = text(window, "GameFontNormal")
    w.title:SetPoint("TOPLEFT", window, "TOPLEFT", PAD, -10)
    w.title:SetText("AKForeverHunterTraining")
    w.info = text(window, "GameFontHighlightSmall")
    w.info:SetPoint("TOPLEFT", window, "TOPLEFT", PAD, -28)
    w.info:SetPoint("RIGHT", window, "RIGHT", -30, 0)
    w.close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
    w.close:SetPoint("TOPRIGHT", window, "TOPRIGHT", -2, -2)
    w.close:SetScript("OnClick", function()
        ns.SafeCall(Window.Close, Window)
    end)

    w.scroll = CreateFrame("ScrollFrame", "AKForeverHunterTrainingScroll", window, "UIPanelScrollFrameTemplate")
    w.scroll:SetPoint("TOPLEFT", window, "TOPLEFT", PAD, -48)
    w.scroll:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -PAD - 20, 44)
    w.content = CreateFrame("Frame", nil, w.scroll)
    w.content:SetSize(WIDTH - 2 * PAD - 24, ROW)
    w.scroll:SetScrollChild(w.content)

    w.abilities = button(window, "Abilities", 80, function()
        Window:Show("abilities")
    end)
    w.abilities:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", PAD, 12)
    w.beasts = button(window, "Beasts", 70, function()
        Window:Show("beasts")
    end)
    w.beasts:SetPoint("LEFT", w.abilities, "RIGHT", 4, 0)
    w.refresh = button(window, "Refresh", 70, function()
        Window:Refresh(true)
    end)
    w.refresh:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -PAD, 12)

    w.search = CreateFrame("EditBox", "AKForeverHunterTrainingSearch", window, "InputBoxTemplate")
    w.search:SetSize(180, 20)
    w.search:SetPoint("LEFT", w.beasts, "RIGHT", 14, 0)
    w.search:SetAutoFocus(false)
    w.search:SetScript("OnTextChanged", function(self)
        ns.SafeCall(function()
            local typed = self:GetText()
            if type(typed) == "string" and typed ~= Window.query then
                Window.query = typed
                if Window.view == "beasts" then
                    Window:Render()
                end
            end
        end)
    end)
    w.search:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
    end)
    w.search:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    w.target = button(window, "Target", 60, function()
        Window:UseTarget()
    end)
    w.target:SetPoint("LEFT", w.search, "RIGHT", 6, 0)

    Window.window, Window.widgets = window, widgets
end

local function row(index)
    local r = rows[index]
    if r then
        return r
    end
    r = CreateFrame("Button", nil, widgets.content)
    r:SetSize(WIDTH - 2 * PAD - 24, ROW)
    r:SetPoint("TOPLEFT", widgets.content, "TOPLEFT", 0, -(index - 1) * ROW)
    if type(r.SetHighlightTexture) == "function" then
        r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    end
    r.left = text(r, "GameFontHighlightSmall")
    r.left:SetPoint("LEFT", r, "LEFT", 0, 0)
    r.left:SetPoint("RIGHT", r, "RIGHT", -150, 0)
    r.right = text(r, "GameFontHighlightSmall", "RIGHT")
    r.right:SetPoint("RIGHT", r, "RIGHT", -4, 0)
    r.right:SetWidth(146)
    r:SetScript("OnClick", function(self)
        if self.click then
            ns.SafeCall(self.click)
        end
    end)
    rows[index] = r
    return r
end

------------------------------------------------------------------------
-- The lines of each view
------------------------------------------------------------------------
local function line(lines, textValue, indent, right, click)
    lines[#lines + 1] = { text = string.rep("    ", indent or 0) .. textValue, right = right or "", click = click }
end

local function statusText(status)
    return (COLOUR[status] or COLOUR.text) .. (WORD[status] or status) .. "|r"
end

local function levelsText(beast)
    if beast.min == beast.max then
        return tostring(beast.min)
    end
    return beast.min .. "-" .. beast.max
end

local function sortedAbilities()
    local list = {}
    for _, ability in ipairs(ns.Data.abilities) do
        list[#list + 1] = ability
    end
    table.sort(list, function(a, b)
        if a.all ~= b.all then
            return not a.all -- the families' own abilities first, the ones every family learns last
        end
        return a.name < b.name
    end)
    return list
end

function Window:AbilityLines()
    local lines = {}
    local playerLevel = Known:PlayerLevel()
    for _, ability in ipairs(sortedAbilities()) do
        local known, total = 0, #ability.ranks
        for _, r in ipairs(ability.ranks) do
            if Known:Learned(ability.name, r.rank) then
                known = known + 1
            end
        end
        local open = Window.expanded[ability.name]
        local summary
        if not Known:EverRead() then
            summary = COLOUR.dim .. total .. " rank" .. (total == 1 and "" or "s") .. "|r"
        elseif known == total then
            summary = COLOUR.known .. "all " .. total .. " known|r"
        elseif known == 0 then
            summary = COLOUR.missing .. "none of " .. total .. "|r"
        else
            summary = COLOUR.known .. known .. "|r of " .. total .. " known"
        end
        local head = (open and "- " or "+ ") .. COLOUR.head .. ability.name .. "|r"
        if ability.all then
            head = head .. COLOUR.dim .. "  (every family)|r"
        else
            head = head .. COLOUR.dim .. "  (" .. table.concat(ability.families, ", ") .. ")|r"
        end
        local name = ability.name
        line(lines, head, 0, summary, function()
            Window.expanded[name] = not Window.expanded[name] or nil
            Window:Render()
        end)
        if open then
            for _, r in ipairs(ability.ranks) do
                local status = Known:Status(ability.name, r.rank)
                local key = name .. ":" .. r.rank
                local rankOpen = Window.openRanks[key]
                local cost = r.cost > 0 and (r.cost .. " TP") or "free"
                local label = (rankOpen and "- " or "+ ") .. "Rank " .. r.rank .. COLOUR.dim .. "  pet level " .. r.level .. ", " .. cost .. "|r"
                local rank = r.rank
                line(lines, label, 1, statusText(status), function()
                    Window.openRanks[key] = not Window.openRanks[key] or nil
                    Window:Render()
                end)
                if rankOpen then
                    if r.text and r.text ~= "" then
                        line(lines, COLOUR.dim .. r.text .. "|r", 2)
                    end
                    if r.trainer then
                        line(lines, COLOUR.trainer .. "The pet trainer teaches it.|r", 2)
                    else
                        local teachers = Lookup.Teachers(ability, rank)
                        if #teachers == 0 then
                            line(lines, COLOUR.nobody .. (r.cost == 0 and "No beast is known to teach it - it may come with the family at that level; the first one you tame will tell."
                                or "No beast is known to teach it yet - the first one you tame will tell.") .. "|r", 2)
                        end
                        for _, beast in ipairs(teachers) do
                            local above = playerLevel and beast.min > playerLevel
                            local colour = above and COLOUR.dim or COLOUR.text
                            local beastName = beast.name
                            line(lines, colour .. beast.name .. "|r" .. COLOUR.dim .. "  " .. levelsText(beast) .. ", " .. beast.zone .. "  (" .. beast.family .. ")" .. (above and "  - above your level" or "") .. "|r", 2, "", function()
                                Window.query = beastName
                                Window:Show("beasts")
                            end)
                        end
                    end
                end
            end
        end
    end
    return lines
end

-- what a family can learn, each ability with the highest rank you have
local function familyLines(lines, family)
    line(lines, COLOUR.head .. family .. "|r" .. COLOUR.dim .. "  can learn:|r", 0)
    for _, name in ipairs(Lookup.families[family] or {}) do
        local ability = Lookup.Ability(name)
        local total = ability and #ability.ranks or 0
        local highest = Known:HighestLearned(name)
        local right
        if not Known:EverRead() then
            right = COLOUR.dim .. total .. " rank" .. (total == 1 and "" or "s") .. "|r"
        elseif highest == 0 then
            right = COLOUR.missing .. "none of " .. total .. "|r"
        elseif highest >= total then
            right = COLOUR.known .. "all " .. total .. "|r"
        else
            right = COLOUR.known .. "rank " .. highest .. "|r of " .. total
        end
        line(lines, name .. (ability and ability.all and (COLOUR.dim .. "  (every family)|r") or ""), 1, right, function()
            Window.expanded[name] = true
            Window:Show("abilities")
        end)
    end
end

local function beastLines(lines, beast, note)
    local open = Window.openBeasts[beast.name]
    local where = beast.zones or beast.zone or ""
    local head = (open and "- " or "+ ") .. COLOUR.head .. beast.name .. "|r" .. COLOUR.dim .. "  " .. (beast.family or "?") .. " " .. levelsText(beast) .. (where ~= "" and (", " .. where) or "") .. (beast.learned and "  - seen on a tamed one" or "") .. "|r"
    local name = beast.name
    local knows = Lookup.Knows(beast)
    line(lines, head, 0, note or (COLOUR.dim .. #knows .. " to teach|r"), function()
        Window.openBeasts[name] = not Window.openBeasts[name] or nil
        Window:Render()
    end)
    if open then
        if #knows == 0 then
            line(lines, COLOUR.dim .. "Nothing known of what it knows - tame it and the addon will note it.|r", 1)
        end
        for _, known in ipairs(knows) do
            local status = Known:Status(known.ability, known.rank)
            line(lines, known.ability .. " " .. known.rank .. (known.learned and (COLOUR.dim .. "  (a tamed one had it)|r") or ""), 1, statusText(status), function()
                Window.expanded[known.ability] = true
                Window.openRanks[known.ability .. ":" .. known.rank] = true
                Window:Show("abilities")
            end)
        end
        if beast.family and Lookup.families[beast.family] then
            line(lines, COLOUR.dim .. "Its family, " .. beast.family .. ", can learn: " .. table.concat(Lookup.families[beast.family], ", ") .. "|r", 1, "", function()
                Window.query = beast.family
                Window:Render()
            end)
        end
    end
end

function Window:BeastLines()
    local lines = {}
    local query = Window.query or ""
    local trimmed = string.gsub(query, "^%s+", "")
    trimmed = string.gsub(trimmed, "%s+$", "")
    if trimmed == "" then
        line(lines, COLOUR.dim .. "Type a beast's name or a family, or press Target with a beast targeted.|r", 0)
        line(lines, COLOUR.head .. "Families|r", 0)
        for _, family in ipairs(Lookup.familyList) do
            local list = Lookup.families[family]
            local own = {}
            for _, name in ipairs(list) do
                local ability = Lookup.Ability(name)
                if ability and not ability.all then
                    own[#own + 1] = name
                end
            end
            line(lines, family .. COLOUR.dim .. "  " .. table.concat(own, ", ") .. "|r", 1, "", function()
                Window.query = family
                Window:Render()
            end)
        end
        return lines
    end
    local family = Lookup.Family(trimmed)
    if family then
        familyLines(lines, family)
    end
    local matches = Lookup.FindBeasts(trimmed, 40)
    for _, beast in ipairs(Lookup.LearnedBeasts()) do
        if string.find(string.lower(beast.name), string.lower(trimmed), 1, true) then
            matches[#matches + 1] = beast
        end
    end
    if #matches > 0 then
        line(lines, COLOUR.head .. "Beasts|r" .. COLOUR.dim .. "  matching \"" .. trimmed .. "\": " .. #matches .. (#matches == 40 and " (the first forty)" or "") .. "|r", 0)
        for _, beast in ipairs(matches) do
            beastLines(lines, beast)
        end
    elseif not family then
        line(lines, COLOUR.dim .. "No beast or family by that name in the table.|r", 0)
    end
    local target = Window.target
    if target and target.name and string.lower(target.name) == string.lower(trimmed) and not target.beast then
        line(lines, COLOUR.note .. "Your target, " .. target.name .. (target.family and (" (" .. target.family .. ")") or "") .. ", is not in the table - tame it and the addon will note what it knows.|r", 0)
        if target.family and Lookup.families[target.family] then
            familyLines(lines, target.family)
        end
    end
    return lines
end

------------------------------------------------------------------------
-- Rendering
------------------------------------------------------------------------
local function infoText()
    local parts = {}
    local pet = Known.pet
    if pet then
        parts[#parts + 1] = "Pet: " .. COLOUR.head .. pet.name .. "|r" .. (pet.family and (" (" .. pet.family .. (pet.level and (" " .. pet.level) or "") .. ")") or "")
    else
        parts[#parts + 1] = COLOUR.dim .. "No pet at your side|r"
    end
    local total, used = Known:Points()
    if total then
        parts[#parts + 1] = COLOUR.head .. (total - used) .. "|r of " .. total .. " training points free"
    end
    if Known:EverRead() then
        local at = ns.cdb.trainerAt
        local when = (type(date) == "function" and type(at) == "number") and date("%b %d %H:%M", at) or "?"
        parts[#parts + 1] = "Beast Training read " .. when
    else
        parts[#parts + 1] = COLOUR.missing .. "Open Beast Training once: that is where what you have learned is read|r"
    end
    return table.concat(parts, COLOUR.dim .. "  |  |r")
end

function Window:Render()
    if not window or not window:IsShown() then
        return
    end
    local lines = Window.view == "beasts" and self:BeastLines() or self:AbilityLines()
    for index, entry in ipairs(lines) do
        local r = row(index)
        r.left:SetText(entry.text)
        r.right:SetText(entry.right or "")
        r.click = entry.click
        r:Show()
    end
    for index = #lines + 1, #rows do
        rows[index]:Hide()
        rows[index].click = nil
    end
    widgets.content:SetHeight(math.max(ROW, #lines * ROW))
    widgets.info:SetText(infoText())
    local beasts = Window.view == "beasts"
    widgets.search:SetShown(beasts)
    widgets.target:SetShown(beasts)
    if beasts and widgets.search:GetText() ~= Window.query then
        widgets.search:SetText(Window.query or "")
    end
    Window.lines = lines
end

function Window:Show(view)
    build()
    if view then
        Window.view = view
    end
    window:Show()
    self:Render()
end

function Window:Close()
    if window then
        window:Hide()
    end
end

function Window:Toggle()
    if window and window:IsShown() then
        self:Close()
    else
        self:Show()
    end
end

function Window:Refresh(readAgain)
    if readAgain then
        Known:ReadPet()
    end
    self:Render()
end

-- the Beasts view, asked about the target
function Window:UseTarget()
    local target = Known:Target()
    Window.target = target
    if not target then
        ns:Print("no target.")
        return
    end
    Window.query = target.beast and target.beast.name or target.name
    if target.beast then
        Window.openBeasts[target.beast.name] = true
    end
    self:Show("beasts")
end

function Window:Describe()
    return { built = window ~= nil, shown = window and window:IsShown() or false, view = Window.view, lines = Window.lines and #Window.lines or 0, query = Window.query }
end

ns:Listen("KNOWN_CHANGED", function()
    if window and window:IsShown() then
        Window:Render()
    end
end)

------------------------------------------------------------------------
-- Commands
------------------------------------------------------------------------
ns:RegisterCommand("show", "open the window ('/aht' alone does too); '/aht show beasts' opens the Beasts view", function(rest)
    Window:Show(string.lower(rest or "") == "beasts" and "beasts" or "abilities")
end)

ns:RegisterCommand("find", "'/aht find <beast or family>': what it knows and what its family can learn, printed to chat", function(rest)
    local wanted = string.gsub(rest or "", "^%s+", "")
    wanted = string.gsub(wanted, "%s+$", "")
    if wanted == "" then
        ns:Print("usage: /aht find <beast or family>")
        return
    end
    local family = Lookup.Family(wanted)
    if family then
        ns:Print(family .. " can learn: " .. table.concat(Lookup.families[family], ", ") .. ".")
    end
    local matches = Lookup.FindBeasts(wanted, 8)
    for _, beast in ipairs(matches) do
        local parts = {}
        for _, known in ipairs(Lookup.Knows(beast)) do
            parts[#parts + 1] = known.ability .. " " .. known.rank .. " (" .. (WORD[Known:Status(known.ability, known.rank)] or "?") .. ")"
        end
        ns:Print(beast.name .. " - " .. (beast.family or "?") .. " " .. levelsText(beast) .. ", " .. (beast.zones or beast.zone or "?") .. ": " .. (#parts > 0 and table.concat(parts, ", ") or "nothing known of what it knows") .. ".")
    end
    if not family and #matches == 0 then
        ns:Print("nothing in the table by that name.")
    end
end)

ns:RegisterCommand("target", "what your target knows and what its family can learn", function()
    Window:UseTarget()
end)
