-- Window: '/abt' - the list of every pet ability with its ranks, coloured by what you have, each rank
-- opening onto the beasts that teach it; and a Beasts view that answers for any beast - typed, or your
-- target - what it knows and what its family can learn. Every row leads with its icon: the ability's as
-- the client draws it, the family's as the stable does.
--
-- Beast Training gets a button that opens this window beside it ('/abt auto on' opens it by itself); for a
-- warlock the abilities are the demons', the Beasts view is a Demons view, and the button sits on the Demon
-- Trainer's merchant window.
--
-- The window is ours alone: a plain frame with Blizzard's tooltip backdrop, dragged by its title, its
-- place remembered; rows are plain buttons in a scroll frame. The button on Beast Training is our own
-- frame anchored to Blizzard's - nothing of Blizzard's is hooked, re-parented or hidden.
local _, ns = ...

local Window = {}
ns.Window = Window

local Lookup, Known = ns.Lookup, ns.Known

local WIDTH, HEIGHT, PAD, ROW = 640, 480, 12, 18
local DEFAULT_POSITION = { point = "CENTER", relativePoint = "CENTER", x = 0, y = 60 }
local BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}
local COLOUR = {
    known = "|cff60ff60", pet = "|cff80d0ff", owned = "|cff80d0ff", trainer = "|cffffd100", nobody = "|cff9d9d9d", missing = "|cffff8080",
    open = "|cff9d9d9d", unseen = "|cffc0c0c0", innate = "|cff60ff60", buy = "|cffffd100", later = "|cff9d9d9d",
    dim = "|cff808080", head = "|cffffd100", text = "|cffffffff", note = "|cffabd473",
}
local WORD = {
    known = "known", pet = "your pet has it", owned = "a pet of yours has it", trainer = "the pet trainer sells it", nobody = "nobody known to teach it",
    missing = "not learned", open = "open Beast Training once", unseen = "not seen yet",
    innate = "comes with the demon", buy = "the Demon Trainer sells it", later = "above your level",
}

-- copper as the game writes it: 1g 2s 50c
local function money(copper)
    if type(copper) ~= "number" then
        return nil
    end
    local gold, silver, bronze = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local parts = {}
    if gold > 0 then parts[#parts + 1] = gold .. "g" end
    if silver > 0 then parts[#parts + 1] = silver .. "s" end
    if bronze > 0 or #parts == 0 then parts[#parts + 1] = bronze .. "c" end
    return table.concat(parts, " ")
end
Window.Money = money
local EFFECT_MAX = 52 -- characters of a rank's effect on its row

local window, widgets, rows = nil, {}, {}
local trainerButton
Window.view = "abilities"
Window.expanded = {}   -- [ability name] = true
Window.openRanks = {}  -- [ability name .. ":" .. rank] = true
Window.openBeasts = {} -- [beast name] = true
Window.query = ""

------------------------------------------------------------------------
-- Building the frame
------------------------------------------------------------------------
local function savePosition()
    if Window.docked then
        return -- beside Beast Training for now; the remembered place is for the next time
    end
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
    Window.docked = nil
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
    if type(fs.SetWordWrap) == "function" then
        fs:SetWordWrap(false)
    end
    return fs
end

local function build()
    if window then
        return
    end
    local template = (type(BackdropTemplateMixin) == "table") and "BackdropTemplate" or nil
    window = CreateFrame("Frame", "AKForeverBeastTrainingWindow", UIParent, template)
    window:SetSize(WIDTH, HEIGHT)
    window:SetFrameStrata("MEDIUM")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", function(self)
        Window.docked = nil -- dragged: it is yours to place again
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
    w.title:SetText("AKForeverBeastTraining")
    w.info = text(window, "GameFontHighlightSmall")
    w.info:SetPoint("TOPLEFT", window, "TOPLEFT", PAD, -28)
    w.info:SetPoint("RIGHT", window, "RIGHT", -30, 0)
    w.close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
    w.close:SetPoint("TOPRIGHT", window, "TOPRIGHT", -2, -2)
    w.close:SetScript("OnClick", function()
        ns.SafeCall(Window.Close, Window)
    end)

    w.scroll = CreateFrame("ScrollFrame", "AKForeverBeastTrainingScroll", window, "UIPanelScrollFrameTemplate")
    w.scroll:SetPoint("TOPLEFT", window, "TOPLEFT", PAD, -48)
    w.scroll:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -PAD - 20, 44)
    w.content = CreateFrame("Frame", nil, w.scroll)
    w.content:SetSize(WIDTH - 2 * PAD - 24, ROW)
    w.scroll:SetScrollChild(w.content)

    w.abilities = button(window, "Abilities", 80, function()
        Window:Show("abilities")
    end)
    w.abilities:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", PAD, 12)
    w.beasts = button(window, ns.class == "WARLOCK" and "Demons" or "Beasts", 70, function()
        Window:Show("beasts")
    end)
    w.beasts:SetPoint("LEFT", w.abilities, "RIGHT", 4, 0)
    w.refresh = button(window, "Refresh", 70, function()
        Window:Refresh(true)
    end)
    w.refresh:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -PAD, 12)

    w.search = CreateFrame("EditBox", "AKForeverBeastTrainingSearch", window, "InputBoxTemplate")
    w.search:SetSize(200, 20)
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
    r.left:SetPoint("RIGHT", r, "RIGHT", -156, 0)
    r.right = text(r, "GameFontHighlightSmall", "RIGHT")
    r.right:SetPoint("RIGHT", r, "RIGHT", -4, 0)
    r.right:SetWidth(150)
    r:SetScript("OnClick", function(self)
        if self.click then
            ns.SafeCall(self.click)
        end
    end)
    rows[index] = r
    return r
end

------------------------------------------------------------------------
-- Words
------------------------------------------------------------------------
local function line(lines, textValue, indent, right, click)
    lines[#lines + 1] = { text = string.rep("    ", indent or 0) .. textValue, right = right or "", click = click }
end

local icon = Lookup.IconText

-- the status of a rank as the right-hand column shows it
local function statusText(status, ability)
    local word = WORD[status] or status
    if status == "unseen" then
        local a = type(ability) == "table" and ability or Lookup.Ability(ability)
        if a and not a.all and a.families[1] then
            word = word .. " (" .. a.families[1] .. (#a.families > 1 and " ..." or "") .. ")"
        end
    end
    return (COLOUR[status] or COLOUR.text) .. word .. "|r"
end

-- the words for an unseen rank, in full
local function unseenWords(ability)
    local a = type(ability) == "table" and ability or Lookup.Ability(ability)
    local families = a and not a.all and table.concat(a.families, ", ") or "its family"
    return "Beast Training lists only what the pet at your side can learn: open it with a " .. families .. " out to see whether you have this."
end

local function levelsText(beast)
    if beast.min == beast.max then
        return tostring(beast.min)
    end
    return beast.min .. "-" .. beast.max
end

-- What a rank does, in a few words: the part of its text that changes from rank to rank (the numbers)
-- with the words around them - "31 to 37 damage", "increased by 50". One rank only: the text itself.
local effects = {}
local function effectOf(ability, rank)
    local key = ability.name .. ":" .. rank
    if effects[key] ~= nil then
        return effects[key]
    end
    local texts = {}
    for _, r in ipairs(ability.ranks) do
        texts[#texts + 1] = r.text or ""
    end
    local mine = Lookup.Rank(ability, rank)
    local own = mine and mine.text or ""
    local effect
    if #texts <= 1 or own == "" then
        effect = own
    else
        -- the common beginning and end of all the ranks' texts, cut back to whole words
        local prefix, suffix = texts[1], texts[1]
        for i = 2, #texts do
            local other = texts[i]
            local p = 0
            while p < #prefix and p < #other and string.sub(prefix, p + 1, p + 1) == string.sub(other, p + 1, p + 1) do
                p = p + 1
            end
            prefix = string.sub(prefix, 1, p)
            local s = 0
            while s < #suffix and s < #other and string.sub(suffix, -s - 1, -s - 1) == string.sub(other, -s - 1, -s - 1) do
                s = s + 1
            end
            suffix = s > 0 and string.sub(suffix, -s) or ""
        end
        prefix = string.gsub(prefix, "%S*$", "")
        suffix = string.gsub(suffix, "^%S*", "")
        if #prefix + #suffix > #own then
            suffix = string.sub(suffix, #prefix + #suffix - #own + 1) -- identical texts: nothing changes from rank to rank
        end
        if #own >= #prefix + #suffix then
            local middle = string.sub(own, #prefix + 1, #own - #suffix)
            middle = string.gsub(middle, "^%s+", "")
            middle = string.gsub(middle, "%s+$", "")
            if middle == "" then
                effect = ""
            else
                local tail = string.match(suffix, "^%s*([^%.;]*)") or ""
                tail = string.gsub(tail, "%s+$", "")
                if string.find(middle, "^[%d%s%p]+$") then
                    local lead = string.match(prefix, "(%S+%s+%S+)%s*$") or string.match(prefix, "(%S+)%s*$") or ""
                    middle = lead .. " " .. middle
                end
                effect = middle .. (tail ~= "" and (" " .. tail) or "")
            end
        else
            effect = own
        end
    end
    effect = string.gsub(effect, "%.$", "")
    if #effect > EFFECT_MAX then
        effect = string.sub(effect, 1, EFFECT_MAX - 3) .. "..."
    end
    effects[key] = effect
    return effect
end
Window.Effect = effectOf

local function sortedAbilities()
    local list = {}
    for _, ability in ipairs(Lookup.AbilitiesOf(ns.class)) do
        list[#list + 1] = ability
    end
    if ns.class == "WARLOCK" then
        return list -- demon by demon, as the data has them
    end
    table.sort(list, function(a, b)
        if a.all ~= b.all then
            return not a.all -- the families' own abilities first, the ones every family learns last
        end
        return a.name < b.name
    end)
    return list
end

------------------------------------------------------------------------
-- The Abilities view
------------------------------------------------------------------------
function Window:AbilityLines()
    local lines = {}
    local playerLevel = Known:PlayerLevel()
    for _, ability in ipairs(sortedAbilities()) do
        local isDemon = ability.class == "WARLOCK"
        local known, total = 0, #ability.ranks
        for _, r in ipairs(ability.ranks) do
            if (isDemon and Known:Status(ability.name, r.rank) == "known") or (not isDemon and Known:Learned(ability.name, r.rank)) then
                known = known + 1
            end
        end
        local open = Window.expanded[ability.name]
        local summary
        if not isDemon and not Known:EverRead() then
            summary = COLOUR.dim .. total .. " rank" .. (total == 1 and "" or "s") .. "|r"
        elseif known == total then
            summary = COLOUR.known .. "all " .. total .. " known|r"
        elseif known == 0 and not isDemon and not Known:FamilySeen(ability) then
            summary = COLOUR.unseen .. "not seen yet|r" .. COLOUR.dim .. ", " .. total .. " rank" .. (total == 1 and "" or "s") .. "|r"
        elseif known == 0 then
            summary = COLOUR.missing .. "none of " .. total .. "|r"
        else
            summary = COLOUR.known .. known .. "|r of " .. total .. " known"
        end
        local head = (open and "- " or "+ ") .. icon(Lookup.Icon(ability), 16) .. COLOUR.head .. ability.name .. "|r  "
        if ability.all then
            head = head .. COLOUR.dim .. "(every family)|r"
        else
            head = head .. Lookup.FamilyIcons(ability.families, 14)
        end
        local name = ability.name
        line(lines, head, 0, summary, function()
            Window.expanded[name] = not Window.expanded[name] or nil
            Window:Render()
        end)
        if open then
            if ability.text and ability.text ~= "" then
                line(lines, COLOUR.dim .. ability.text .. "|r", 1)
            end
            if not ability.all then
                line(lines, COLOUR.dim .. "Learned by: " .. table.concat(ability.families, ", ") .. "|r", 1)
            end
            for _, r in ipairs(ability.ranks) do
                local status = Known:Status(ability.name, r.rank)
                local key = name .. ":" .. r.rank
                local rankOpen = Window.openRanks[key]
                local cost, levelWord
                if isDemon then
                    levelWord = "level"
                    -- the price a Demon Trainer's window showed, else the listed one with a ~
                    local live, listed = Known:Price(ability, r.rank), r.price
                    cost = r.innate and "with the demon" or (live and money(live)) or (listed and ("~" .. money(listed))) or "Demon Trainer"
                else
                    levelWord = "pet level"
                    cost = r.cost > 0 and (r.cost .. " TP") or "free"
                end
                local effect = effectOf(ability, r.rank)
                local label = (rankOpen and "- " or "+ ") .. "Rank " .. r.rank .. COLOUR.dim .. "  " .. levelWord .. " " .. r.level .. ", " .. cost .. (effect ~= "" and ("  -  " .. effect) or "") .. "|r"
                local rank = r.rank
                local right = statusText(status, ability)
                if status == "later" then
                    right = COLOUR.later .. "at level " .. r.level .. "|r"
                end
                line(lines, label, 1, right, function()
                    Window.openRanks[key] = not Window.openRanks[key] or nil
                    Window:Render()
                end)
                if rankOpen then
                    if r.text and r.text ~= "" then
                        line(lines, COLOUR.dim .. r.text .. "|r", 2)
                    end
                    if status == "unseen" then
                        line(lines, COLOUR.unseen .. unseenWords(ability) .. "|r", 2)
                    elseif status == "owned" then
                        line(lines, COLOUR.owned .. Known:OwnedBy(ability.name, rank) .. " has it.|r", 2)
                    end
                    if isDemon then
                        if r.innate then
                            line(lines, COLOUR.innate .. "It comes with the " .. (ability.families[1] or "demon") .. ".|r", 2)
                        else
                            local trainers = {}
                            for _, t in ipairs(Known:DemonTrainers()) do
                                trainers[#trainers + 1] = t.name .. (t.zone and (" (" .. t.zone .. ")") or "")
                            end
                            local live, listed = money(Known:Price(ability, rank)), money(r.price)
                            local priceWords = live and (" for " .. live)
                                or (listed and (" for about " .. listed .. " (Forever's database lists it; a Demon Trainer's window tells it exactly)"))
                                or " - a Demon Trainer's window tells the price"
                            line(lines, icon(Lookup.Icon(ability), 14) .. COLOUR.buy .. (r.grimoire or ("Grimoire of " .. ability.name)) .. "|r" .. COLOUR.dim .. " - sold by the Demon Trainer"
                                .. (#trainers > 0 and (": " .. table.concat(trainers, ", ")) or "") .. priceWords .. "|r", 2)
                            if status == "later" then
                                local level = Known:PlayerLevel()
                                line(lines, COLOUR.later .. "It needs level " .. r.level .. (level and ("; you are " .. level) or "") .. ".|r", 2)
                            end
                        end
                    elseif r.trainer then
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
                            line(lines, icon(Lookup.FamilyIcon(beast.family), 14) .. colour .. beast.name .. "|r" .. COLOUR.dim .. "  " .. levelsText(beast) .. ", " .. beast.zone .. "  (" .. beast.family .. ")" .. (above and "  - above your level" or "") .. "|r", 2, "", function()
                                Window.query = beastName
                                Window.openBeasts[beastName] = true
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

------------------------------------------------------------------------
-- The Beasts view
------------------------------------------------------------------------
-- what a family can learn, each ability with the highest rank you have
local function familyLines(lines, family)
    line(lines, icon(Lookup.FamilyIcon(family), 16) .. COLOUR.head .. family .. "|r" .. COLOUR.dim .. "  can learn:|r", 0)
    for _, name in ipairs(Lookup.FamilyAbilities(family) or {}) do
        local ability = Lookup.Ability(name)
        local isDemon = ability and ability.class == "WARLOCK"
        local total = ability and #ability.ranks or 0
        local highest = isDemon and math.max(Known:HighestLearned(name), Known:HighestKnownByPets(name)) or Known:HighestLearned(name)
        local right
        if not isDemon and not Known:EverRead() then
            right = COLOUR.dim .. total .. " rank" .. (total == 1 and "" or "s") .. "|r"
        elseif highest == 0 and ability and not isDemon and not Known:FamilySeen(ability) then
            right = COLOUR.unseen .. "not seen yet|r"
        elseif highest == 0 then
            right = COLOUR.missing .. "none of " .. total .. "|r"
        elseif highest >= total then
            right = COLOUR.known .. "all " .. total .. "|r"
        else
            right = COLOUR.known .. "rank " .. highest .. "|r of " .. total
        end
        line(lines, icon(Lookup.Icon(ability or name), 14) .. name .. (ability and ability.all and (COLOUR.dim .. "  (every family)|r") or "") .. (ability and ability.text and ability.text ~= "" and (COLOUR.dim .. "  " .. ability.text .. "|r") or ""), 1, right, function()
            Window.expanded[name] = true
            Window:Show("abilities")
        end)
    end
end

local function beastLines(lines, beast, note)
    local open = Window.openBeasts[beast.name]
    local where = beast.zones or beast.zone or ""
    local head = (open and "- " or "+ ") .. icon(Lookup.FamilyIcon(beast.family), 16) .. COLOUR.head .. beast.name .. "|r" .. COLOUR.dim .. "  " .. (beast.family or "?") .. " " .. levelsText(beast) .. (where ~= "" and (", " .. where) or "") .. (beast.learned and "  - seen on a tamed one" or "") .. "|r"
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
            local ability = Lookup.Ability(known.ability)
            local effect = ability and effectOf(ability, known.rank) or ""
            line(lines, icon(Lookup.Icon(known.ability), 14) .. known.ability .. " " .. known.rank .. COLOUR.dim .. (effect ~= "" and ("  -  " .. effect) or "") .. (known.learned and "  (a tamed one had it)" or "") .. "|r", 1, statusText(status, known.ability), function()
                Window.expanded[known.ability] = true
                Window.openRanks[known.ability .. ":" .. known.rank] = true
                Window:Show("abilities")
            end)
        end
        if beast.family and Lookup.FamilyAbilities(beast.family) then
            line(lines, COLOUR.dim .. "Its family, " .. beast.family .. ", can learn: " .. table.concat(Lookup.FamilyAbilities(beast.family), ", ") .. "|r", 1, "", function()
                Window.query = beast.family
                Window:Render()
            end)
        end
    end
end

function Window:BeastLines()
    local lines = {}
    if ns.class == "WARLOCK" then
        -- the demons: not tamed, not searched for - the four of them and what each can learn
        for _, demon in ipairs(ns.Data.demonFamilies or {}) do
            familyLines(lines, demon)
        end
        return lines
    end
    local query = Window.query or ""
    local trimmed = string.gsub(query, "^%s+", "")
    trimmed = string.gsub(trimmed, "%s+$", "")
    if trimmed == "" then
        line(lines, COLOUR.dim .. "Type a beast's name or a family, or press Target with a beast targeted.|r", 0)
        line(lines, COLOUR.head .. "Families|r", 0)
        for _, family in ipairs(Lookup.familyList) do
            local list = Lookup.families[family]
            local own, ownIcons = {}, {}
            for _, name in ipairs(list) do
                local ability = Lookup.Ability(name)
                if ability and not ability.all then
                    own[#own + 1] = name
                    ownIcons[#ownIcons + 1] = icon(Lookup.Icon(ability), 14)
                end
            end
            line(lines, icon(Lookup.FamilyIcon(family), 16) .. family .. "  " .. table.concat(ownIcons) .. COLOUR.dim .. table.concat(own, ", ") .. "|r", 1, "", function()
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
        if target.family and Lookup.FamilyAbilities(target.family) then
            familyLines(lines, target.family)
        end
    end
    return lines
end

------------------------------------------------------------------------
-- Rendering
------------------------------------------------------------------------
local function when(at)
    return (type(date) == "function" and type(at) == "number") and date("%b %d %H:%M", at) or "?"
end

local function infoText()
    local parts = {}
    local pet = Known.pet
    local warlock = ns.class == "WARLOCK"
    local word = warlock and "Demon" or "Pet"
    if pet then
        parts[#parts + 1] = word .. ": " .. icon(Lookup.FamilyIcon(pet.family), 14) .. COLOUR.head .. pet.name .. "|r" .. (pet.family and (" (" .. pet.family .. (pet.level and (" " .. pet.level) or "") .. ")") or "")
    else
        parts[#parts + 1] = COLOUR.dim .. "No " .. string.lower(word) .. " at your side|r"
    end
    if warlock then
        if ns.cdb and ns.cdb.merchantAt then
            parts[#parts + 1] = "Demon Trainer read " .. when(ns.cdb.merchantAt)
        else
            parts[#parts + 1] = COLOUR.dim .. "Open a Demon Trainer's window once: it confirms the listed prices|r"
        end
        return table.concat(parts, COLOUR.dim .. "  |  |r")
    end
    local total, used = Known:Points()
    if total then
        parts[#parts + 1] = COLOUR.head .. (total - used) .. "|r of " .. total .. " training points free"
    end
    if Known:EverRead() then
        parts[#parts + 1] = "Beast Training read " .. when(ns.cdb.trainerAt)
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
    local beasts = Window.view == "beasts" and ns.class ~= "WARLOCK"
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

-- the window beside a frame of Blizzard's (Beast Training), for as long as it is there
function Window:Dock(frame)
    build()
    if frame then
        window:ClearAllPoints()
        window:SetPoint("TOPLEFT", frame, "TOPRIGHT", 8, 0)
        Window.docked = true
    end
    self:Show()
end

function Window:Close()
    if window then
        window:Hide()
    end
    Window.autoOpened = nil
    if Window.docked then
        place()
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

------------------------------------------------------------------------
-- The button on Beast Training - and on the Demon Trainer's window
------------------------------------------------------------------------
local function blizzardFrame(name)
    local frame = _G[name]
    if type(frame) == "table" and type(frame.IsShown) == "function" then
        return frame
    end
    return nil
end

local hideButton, watchFrame

-- the one button, hung on whichever of the two windows is open - as a CHILD of it, so that it goes
-- wherever the window goes: the macro screen (any panel) hides Blizzard's trainer window without a
-- TRAINER_CLOSED, and a button of UIParent's would stay behind on the screen
local function placeButton(frame)
    if not trainerButton then
        trainerButton = CreateFrame("Button", "AKForeverBeastTrainingTrainerButton", frame, "UIPanelButtonTemplate")
        trainerButton:SetSize(118, 22)
        trainerButton:SetText("Where to learn")
        trainerButton:SetScript("OnClick", function()
            ns.SafeCall(function()
                Window:Dock(Window.buttonFrame)
            end)
        end)
        Window.trainerButton = trainerButton
    end
    Window.buttonFrame = frame
    trainerButton:SetParent(frame)
    if type(frame.GetFrameLevel) == "function" and type(trainerButton.SetFrameLevel) == "function" then
        trainerButton:SetFrameLevel((frame:GetFrameLevel() or 1) + 10)
    end
    watchFrame(frame)
    trainerButton:ClearAllPoints()
    -- Beast Training: inside the window, left of its Filters dropdown - a pet trainer shows no skill bar in
    -- that row, so it is free. The Demon Trainer's merchant window has a wider dropdown there: the button
    -- stays at its right edge.
    local filter = frame == ClassTrainerFrame and type(frame.FilterDropdown) == "table" and frame.FilterDropdown or nil
    if filter then
        trainerButton:SetPoint("RIGHT", filter, "LEFT", -6, 0)
    else
        trainerButton:SetPoint("TOPLEFT", frame, "TOPRIGHT", -2, -34)
    end
    trainerButton:Show()
    if ns:GetOption("auto") and not (window and window:IsShown()) then
        Window.autoOpened = true
        Window:Dock(frame)
    end
end

local function placeTrainerButton()
    if not Known.AtPetTrainer() then
        return
    end
    local frame = blizzardFrame("ClassTrainerFrame")
    if frame then
        placeButton(frame)
    end
end

local function placeMerchantButton()
    if not Known.atDemonTrainer then
        return
    end
    local frame = blizzardFrame("MerchantFrame")
    if frame then
        placeButton(frame)
    end
end

hideButton = function()
    if trainerButton then
        trainerButton:Hide()
    end
    Window.buttonFrame = nil
    if Window.autoOpened then
        Window:Close()
    end
end

-- Blizzard's window hidden by any means (a panel taking its place, Escape, the trainer walked away from):
-- the button and the window that opened by itself go with it. HookScript adds to the frame's script,
-- nothing of Blizzard's is replaced.
local watched = {}
watchFrame = function(frame)
    if watched[frame] or type(frame.HookScript) ~= "function" then
        return
    end
    watched[frame] = true
    frame:HookScript("OnHide", function()
        ns.SafeCall(function()
            if Window.buttonFrame == frame then
                hideButton()
            end
        end)
    end)
end

ns:On("TRAINER_SHOW", function()
    placeTrainerButton()
    -- Blizzard's trainer window is loaded on demand: a moment later it is there
    if not blizzardFrame("ClassTrainerFrame") and C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(0, function()
            ns.SafeCall(placeTrainerButton)
        end)
    end
end)
ns:On("TRAINER_UPDATE", function()
    if trainerButton and not trainerButton:IsShown() then
        placeTrainerButton()
    end
end)
ns:On("TRAINER_CLOSED", hideButton)
-- the Demon Trainer: known for one by its wares, which Known reads on the same event first
for _, event in ipairs({ "MERCHANT_SHOW", "MERCHANT_UPDATE" }) do
    ns:On(event, function()
        if Known.atDemonTrainer and not (trainerButton and trainerButton:IsShown()) then
            placeMerchantButton()
        end
    end)
end
ns:Listen("MERCHANT_GONE", hideButton)

function Window:Describe()
    return { built = window ~= nil, shown = window and window:IsShown() or false, view = Window.view, lines = Window.lines and #Window.lines or 0, query = Window.query,
        docked = Window.docked or false, trainerButton = trainerButton and trainerButton:IsShown() or false, class = ns.class }
end

ns:Listen("KNOWN_CHANGED", function()
    if window and window:IsShown() then
        Window:Render()
    end
end)

------------------------------------------------------------------------
-- Commands
------------------------------------------------------------------------
ns:RegisterCommand("show", "open the window ('/abt' alone does too); '/abt show beasts' opens the Beasts view (a warlock's Demons view)", function(rest)
    Window:Show(string.lower(rest or "") == "beasts" and "beasts" or "abilities")
end)

ns:RegisterCommand("find", "'/abt find <beast, family or demon>': what it knows and what its family can learn, printed to chat", function(rest)
    local wanted = string.gsub(rest or "", "^%s+", "")
    wanted = string.gsub(wanted, "%s+$", "")
    if wanted == "" then
        ns:Print("usage: /abt find <beast, family or demon>")
        return
    end
    local family = Lookup.Family(wanted)
    if family then
        ns:Print(family .. " can learn: " .. table.concat(Lookup.FamilyAbilities(family) or {}, ", ") .. ".")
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

ns:RegisterCommand("auto", "'on': the window opens beside Beast Training by itself; 'off' (default): the button on Beast Training opens it", function(rest)
    local word = string.lower(rest or "")
    if word ~= "on" and word ~= "off" then
        ns:Print("usage: /abt auto on | off   (now: " .. (ns:GetOption("auto") and "on" or "off") .. ")")
        return
    end
    ns:SetOption("auto", word == "on")
    ns:Print("beside " .. (ns.class == "WARLOCK" and "the Demon Trainer" or "Beast Training") .. ": " .. (word == "on" and "opens by itself." or "the button opens it."))
end)
