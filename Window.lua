-- Window: '/aktr' - everything a character can be trained in, one tab at a time, each thing a card like an
-- achievement's (the AKForeverRecipes look): icon, name, what it is and where it stands, the level it
-- needs at the right - green when you have it, gold when you can train it now, grey when it waits for a
-- level. A card opens downwards onto every rank: its level and price, or for a pet ability its training
-- points and the beasts that teach it.
--
-- Tabs: Spells (the class trainer's, with the training card on top: what training everything up to your
-- level costs, and everything there is, by class spells, talent ranks, weapon skills, riding and a
-- warlock's grimoires), Weapons (the Weapon Masters'), Riding, and for a hunter Pet (every pet ability)
-- and Beasts (who teaches what - typed or your target), for a warlock Demons (every demon ability).
-- Missing / All / Known choose what is listed, the box searches names.
--
-- Beast Training, the Demon Trainer's window and every class trainer get a button that opens this window
-- beside it ('/aktr auto on' opens it by itself).
--
-- The window is ours alone: a plain frame with Blizzard's tooltip backdrop, dragged by its title, its
-- place remembered; cards are plain buttons in a scroll frame. The button on a trainer is our own frame
-- anchored to Blizzard's - nothing of Blizzard's is hooked, re-parented or hidden.
local _, ns = ...

local Window = {}
ns.Window = Window

local Lookup, Known, Class = ns.Lookup, ns.Known, ns.Class

local WIDTH, HEIGHT, PAD = 640, 560, 12
local DEFAULT_POSITION = { point = "CENTER", relativePoint = "CENTER", x = 0, y = 60 }
local BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}
local COLOUR = {
    known = "|cff60ff60", now = "|cffffd100", later = "|cff9d9d9d", plain = "|cffffffff", unknown = "|cffff8080",
    pet = "|cff80d0ff", owned = "|cff80d0ff", trainer = "|cffffd100", nobody = "|cff9d9d9d", missing = "|cffff8080",
    open = "|cff9d9d9d", unseen = "|cffc0c0c0", innate = "|cff60ff60", buy = "|cffffd100",
    dim = "|cff808080", head = "|cffffd100", text = "|cffffffff", note = "|cffabd473",
}
local WORD = {
    known = "known", pet = "your pet has it", owned = "a pet of yours has it", trainer = "the pet trainer sells it", nobody = "nobody known to teach it",
    missing = "not learned", open = "open Beast Training once", unseen = "not seen yet",
    innate = "comes with the demon", buy = "the Demon Trainer sells it", later = "above your level",
}
local TAG = {
    talent = "|cffc79cffTalent|r", new = "|cff40e0d0New|r", changed = "|cffe6cc80Changed|r", race = "|cffff9d5c%s|r",
    every = "|cff808080every family|r",
}
local FILTERS = { "missing", "all", "known" }
local FILTER_LABEL = { missing = "Missing", all = "All", known = "Known" }

-- copper as the game shows it, with the coin icons (the user, 2026-11-13: "instead of 16s can you show
-- 16(silver symbol)"). The icons are the game's own MoneyFrame textures, the ones its money strings use.
-- Window.coinIcons = false writes letters instead (1g 2s 50c): the tests read those.
local COIN = {
    gold = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t",
    silver = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t",
    copper = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t",
}
local LETTER = { gold = "g", silver = "s", copper = "c" }
Window.coinIcons = true

local function money(copper)
    if type(copper) ~= "number" then
        return nil
    end
    local mark = Window.coinIcons and COIN or LETTER
    local gold, silver, bronze = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local parts = {}
    if gold > 0 then parts[#parts + 1] = gold .. mark.gold end
    if silver > 0 then parts[#parts + 1] = silver .. mark.silver end
    if bronze > 0 or #parts == 0 then parts[#parts + 1] = bronze .. mark.copper end
    return table.concat(parts, " ")
end
Window.Money = money
local EFFECT_MAX = 52 -- characters of a rank's effect on its line

local window, widgets, rows = nil, {}, {}
local trainerButton
Window.tab = "spells"
Window.filter = nil     -- nil: the saved option
Window.open = {}        -- [tab .. ":" .. name] = true: the cards opened
Window.openSummary = true
Window.openTame = true
Window.query = ""

local function tabs()
    local list = { "spells", "weapons", "riding" }
    local class = Class:Viewing()
    if class == "HUNTER" then
        list[#list + 1] = "pet"
        list[#list + 1] = "beasts"
    elseif class == "WARLOCK" then
        list[#list + 1] = "pet"
    end
    return list
end
local function tabLabel(key)
    if key == "pet" then
        return Class:Viewing() == "WARLOCK" and "Demons" or "Pet"
    end
    return ({ spells = "Spells", weapons = "Weapons", riding = "Riding", beasts = "Beasts" })[key] or key
end

------------------------------------------------------------------------
-- Building the frame
------------------------------------------------------------------------
local function savePosition()
    if Window.docked then
        return -- beside a trainer for now; the remembered place is for the next time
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
    window = CreateFrame("Frame", "AKForeverTrainingWindow", UIParent, template)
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
    w.title:SetText("AKForeverTraining")
    w.info = text(window, "GameFontHighlightSmall")
    w.info:SetPoint("TOPLEFT", window, "TOPLEFT", PAD, -28)
    w.info:SetPoint("RIGHT", window, "RIGHT", -30, 0)
    w.close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
    w.close:SetPoint("TOPRIGHT", window, "TOPRIGHT", -2, -2)
    w.close:SetScript("OnClick", function()
        ns.SafeCall(Window.Close, Window)
    end)

    -- the tabs under the title; Render lays out the ones this class has
    w.tabs = {}
    for _, key in ipairs({ "spells", "weapons", "riding", "pet", "beasts" }) do
        w.tabs[key] = button(window, tabLabel(key), 100, function()
            Window:SetTab(key)
        end)
        w.tabs[key]:Hide()
    end

    w.scroll = CreateFrame("ScrollFrame", "AKForeverTrainingScroll", window, "UIPanelScrollFrameTemplate")
    w.scroll:SetPoint("TOPLEFT", window, "TOPLEFT", PAD, -74)
    w.scroll:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -PAD - 20, 44)
    w.content = CreateFrame("Frame", nil, w.scroll)
    w.content:SetSize(WIDTH - 2 * PAD - 24, 58)
    w.scroll:SetScrollChild(w.content)

    w.filters = {}
    local previous
    for _, filter in ipairs(FILTERS) do
        local b = button(window, FILTER_LABEL[filter], 58, function()
            Window:SetFilter(filter)
        end)
        if previous then
            b:SetPoint("LEFT", previous, "RIGHT", 2, 0)
        else
            b:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", PAD, 12)
        end
        w.filters[filter] = b
        previous = b
    end

    w.search = CreateFrame("EditBox", "AKForeverTrainingSearch", window, "InputBoxTemplate")
    w.search:SetSize(140, 20)
    w.search:SetPoint("LEFT", previous, "RIGHT", 14, 0)
    w.search:SetAutoFocus(false)
    w.search:SetScript("OnTextChanged", function(self)
        ns.SafeCall(function()
            local typed = self:GetText()
            if type(typed) == "string" and typed ~= Window.query then
                Window.query = typed
                Window:Render()
            end
        end)
    end)
    w.search:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
    end)
    w.search:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    -- an X at the box's right end empties it (the user, 2026-11-18: "can we also add an X to cancel/clear
    -- search on training/recipes"): the window's own close button, small; Render shows it only while
    -- something is searched for - typed, or put there by the Target button
    w.clear = CreateFrame("Button", nil, w.search, "UIPanelCloseButton")
    w.clear:SetSize(20, 20)
    w.clear:SetPoint("RIGHT", w.search, "RIGHT", 3, 0)
    w.clear:SetScript("OnClick", function()
        ns.SafeCall(Window.ClearSearch, Window)
    end)
    w.clear:Hide()
    if type(w.search.SetTextInsets) == "function" then
        w.search:SetTextInsets(0, 16, 0, 0) -- what is typed stops short of the X
    end
    w.target = button(window, "Target", 60, function()
        Window:UseTarget()
    end)
    w.target:SetPoint("LEFT", w.search, "RIGHT", 6, 0)

    w.refresh = button(window, "Refresh", 70, function()
        Window:Refresh(true)
    end)
    w.refresh:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -PAD, 12)
    -- whose training: a dropdown of the nine classes (the user, 2026-11-12: "the toggle between classes is
    -- funky- it should be a drop down") - Blizzard's own dropdown, as its trainer window's Filters uses;
    -- a client without it gets a button that walks through them (a right-click: back to your own)
    local made, dropdown = pcall(CreateFrame, "DropdownButton", "AKForeverTrainingClassDropdown", window, "WowStyle1DropdownTemplate")
    if made and type(dropdown) == "table" and type(dropdown.SetupMenu) == "function" then
        dropdown:SetWidth(130)
        dropdown:SetPoint("RIGHT", w.refresh, "LEFT", -6, 0)
        dropdown:SetupMenu(function(_, root)
            for _, class in ipairs(Class.CLASSES) do
                local label = Class.ClassName(class) .. (class == ns.class and "  (yours)" or "")
                local colour = type(RAID_CLASS_COLORS) == "table" and RAID_CLASS_COLORS[class]
                if type(colour) == "table" and type(colour.WrapTextInColorCode) == "function" then
                    label = colour:WrapTextInColorCode(label)
                end
                root:CreateRadio(label, function()
                    return Class:Viewing() == class
                end, function()
                    ns.SafeCall(Window.SetClass, Window, class)
                end)
            end
        end)
        w.class, w.classMenu = dropdown, true
    else
        w.class = button(window, "", 110, function()
            Window:NextClass()
        end)
        w.class:SetPoint("RIGHT", w.refresh, "LEFT", -4, 0)
        if type(w.class.RegisterForClicks) == "function" then
            w.class:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        end
        w.class:SetScript("OnClick", function(_, mouseButton)
            ns.SafeCall(function()
                if mouseButton == "RightButton" then
                    Window:SetClass(nil)
                else
                    Window:NextClass()
                end
            end)
        end)
    end

    Window.window, Window.widgets = window, widgets
end

------------------------------------------------------------------------
-- A card, as AKForeverRecipes draws one
------------------------------------------------------------------------
local CARD_W, CARD_H, CARD_GAP = WIDTH - 2 * PAD - 24, 58, 2
local TEXT_X, SKILL_W, DETAIL_ROW, DETAIL_RIGHT = 58, 64, 14, 170
local DETAIL_MARGIN = SKILL_W + 12
local CARD_BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
-- [state] = { background r, g, b, border r, g, b, the colour of its words }
local CARD_LOOK = {
    known = { 0.04, 0.17, 0.05, 0.30, 0.85, 0.30, COLOUR.known },
    now = { 0.13, 0.10, 0.02, 1.00, 0.82, 0.00, COLOUR.now },
    later = { 0.06, 0.06, 0.08, 0.45, 0.45, 0.45, COLOUR.later },
    plain = { 0.06, 0.06, 0.08, 0.60, 0.60, 0.60, COLOUR.plain },
    unknown = { 0.10, 0.05, 0.05, 0.80, 0.35, 0.35, COLOUR.unknown },
    summary = { 0.05, 0.08, 0.14, 0.40, 0.65, 1.00, COLOUR.head },
}

local function row(index)
    local r = rows[index]
    if r then
        return r
    end
    local template = (type(BackdropTemplateMixin) == "table") and "BackdropTemplate" or nil
    r = CreateFrame("Button", nil, widgets.content, template)
    r:SetSize(CARD_W, CARD_H)
    if type(r.SetBackdrop) == "function" then
        r:SetBackdrop(CARD_BACKDROP)
    end
    if type(r.SetHighlightTexture) == "function" then
        r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    end
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(40, 40)
    r.icon:SetPoint("TOPLEFT", r, "TOPLEFT", 9, -9)
    if type(r.icon.SetTexCoord) == "function" then
        r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    end
    r.title = text(r, "GameFontNormal")
    r.title:SetPoint("TOPLEFT", r, "TOPLEFT", TEXT_X, -9)
    r.tags = text(r, "GameFontHighlightSmall", "RIGHT")
    r.tags:SetPoint("TOPRIGHT", r, "TOPRIGHT", -(SKILL_W + 12), -10)
    r.title:SetPoint("RIGHT", r.tags, "LEFT", -8, 0)
    r.effect = text(r, "GameFontHighlightSmall")
    r.effect:SetPoint("TOPLEFT", r, "TOPLEFT", TEXT_X, -26)
    r.effect:SetPoint("RIGHT", r, "RIGHT", -(SKILL_W + 12), 0)
    r.source = text(r, "GameFontHighlightSmall")
    r.source:SetPoint("TOPLEFT", r, "TOPLEFT", TEXT_X, -40)
    r.source:SetPoint("RIGHT", r, "RIGHT", -(SKILL_W + 12), 0)
    r.skill = text(r, "GameFontNormalLarge", "CENTER")
    r.skill:SetPoint("TOPRIGHT", r, "TOPRIGHT", -10, -12)
    r.skill:SetWidth(SKILL_W)
    r.skillLabel = text(r, "GameFontDisableSmall", "CENTER")
    r.skillLabel:SetPoint("TOPRIGHT", r, "TOPRIGHT", -10, -32)
    r.skillLabel:SetWidth(SKILL_W)
    r.details = {}
    r:SetScript("OnClick", function(self)
        if self.click then
            ns.SafeCall(self.click)
        end
    end)
    r:SetScript("OnEnter", function(self)
        ns.SafeCall(Window.ShowTooltip, Window, self)
    end)
    r:SetScript("OnLeave", function()
        ns.SafeCall(Window.HideTooltip, Window)
    end)
    rows[index] = r
    return r
end

local function detailRow(r, index)
    local d = r.details[index]
    if d then
        return d
    end
    d = { left = text(r, "GameFontHighlightSmall"), right = text(r, "GameFontHighlightSmall", "RIGHT") }
    d.left:SetWidth(CARD_W - TEXT_X - DETAIL_RIGHT - DETAIL_MARGIN - 8)
    d.right:SetWidth(DETAIL_RIGHT)
    if type(d.left.SetJustifyV) == "function" then
        d.left:SetJustifyV("TOP")
    end
    r.details[index] = d
    return d
end

local function fillCard(r, entry)
    local look = CARD_LOOK[entry.state] or CARD_LOOK.plain
    if type(r.SetBackdropColor) == "function" then
        r:SetBackdropColor(look[1], look[2], look[3], 0.92)
    end
    if type(r.SetBackdropBorderColor) == "function" then
        r:SetBackdropBorderColor(look[4], look[5], look[6], 1)
    end
    local icon = entry.icon
    if type(icon) == "string" and not string.find(icon, "\\", 1, true) then
        icon = "Interface\\Icons\\" .. icon
    end
    r.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    r.title:SetText(entry.text)
    r.tags:SetText(entry.tags or "")
    r.effect:SetText(entry.desc or "")
    r.source:SetText(entry.right or "")
    r.skill:SetText(look[7] .. (entry.skill or "") .. "|r")
    r.skillLabel:SetText(entry.skillLabel or "")
    r.click = entry.click
    r.entry = entry

    local height = CARD_H
    local used = 0
    r.effect:SetShown(entry.details == nil)
    r.source:SetShown(entry.details == nil)
    if entry.details then
        local y = 26
        for index, detail in ipairs(entry.details) do
            local d = detailRow(r, index)
            used = index
            if type(d.left.SetWordWrap) == "function" then
                d.left:SetWordWrap(detail.wrap and true or false)
            end
            d.left:SetText(detail.text)
            d.right:SetText(detail.right or "")
            d.left:ClearAllPoints()
            d.left:SetPoint("TOPLEFT", r, "TOPLEFT", TEXT_X, -y)
            d.right:ClearAllPoints()
            d.right:SetPoint("TOPRIGHT", r, "TOPRIGHT", -DETAIL_MARGIN, -y)
            d.left:Show()
            d.right:Show()
            local lineHeight = DETAIL_ROW
            if detail.wrap and type(d.left.GetStringHeight) == "function" then
                local measured = d.left:GetStringHeight()
                if type(measured) == "number" and not ns.IsSecret(measured) and measured > lineHeight then
                    lineHeight = math.ceil(measured) + 2
                end
            end
            y = y + lineHeight
        end
        height = math.max(CARD_H, y + 8)
    end
    for index = used + 1, #r.details do
        r.details[index].left:Hide()
        r.details[index].right:Hide()
    end
    r:SetHeight(height)
    return height
end

------------------------------------------------------------------------
-- Words
------------------------------------------------------------------------
local function detail(details, textValue, right, wrap)
    details[#details + 1] = { text = textValue, right = right or "", wrap = wrap }
end

local icon = Lookup.IconText

local function matches(name)
    local query = string.lower(string.gsub(Window.query or "", "^%s*(.-)%s*$", "%1"))
    return query == "" or string.find(string.lower(name or ""), query, 1, true) ~= nil
end

function Window:Filter()
    return Window.filter or ns:GetOption("filter") or "missing"
end

local function toggler(key)
    return function()
        Window.open[key] = not Window.open[key] or nil
        Window:Render()
    end
end

local function spellIcon(id)
    local texture = C_Spell and ns.Readable(C_Spell.GetSpellTexture, id)
    texture = texture and texture[1]
    if (type(texture) == "number" or type(texture) == "string") and not ns.IsSecret(texture) then
        return texture
    end
    return nil
end

local function spellText(id)
    local words = C_Spell and ns.Readable(C_Spell.GetSpellDescription, id)
    words = words and ns.ReadableString(words[1])
    if words and words ~= "" then
        return words
    end
    if C_Spell and type(C_Spell.RequestLoadSpellData) == "function" then
        pcall(C_Spell.RequestLoadSpellData, id)
    end
    return nil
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
            suffix = string.sub(suffix, #prefix + #suffix - #own + 1)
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

local function unseenWords(ability)
    local families = ability and not ability.all and table.concat(ability.families, ", ") or "its family"
    return "Beast Training lists only what the pet at your side can learn: open it with a " .. families .. " out to see whether you have this."
end

local function levelsText(beast)
    if beast.min == beast.max then
        return tostring(beast.min)
    end
    return beast.min .. "-" .. beast.max
end

local function emptyNote(cards, shown, what)
    if shown > 0 then
        return
    end
    local filter = Window:Filter()
    local words = (Window.query or "") ~= "" and ("Nothing matches \"" .. Window.query .. "\".")
        or filter == "missing" and ("Nothing left to train here - every " .. what .. " is yours.")
        or filter == "known" and ("No " .. what .. " learned yet.")
        or "Nothing here."
    cards[#cards + 1] = { note = COLOUR.dim .. words .. "|r" }
end

-- listed under the filter: missing = something left to train, known = all of it trained
local function listed(done)
    local filter = Window:Filter()
    return filter == "all" or (filter == "known" and done) or (filter == "missing" and not done)
end

------------------------------------------------------------------------
-- The training card: what it all costs
------------------------------------------------------------------------
local SUM_ROWS = {
    { "class", "Class spells" }, { "talent", "Talent ranks" }, { "weapon", "Weapon skills" }, { "riding", "Riding" }, { "grimoire", "Demon grimoires" },
}

local function summaryCard()
    local totals = Class:Totals()
    local level = Class:PlayerLevel()
    local key = "summary"
    local open = Window.openSummary
    local entry = {
        state = "summary", icon = "INV_Misc_Book_11", key = key,
        text = (Class:Own() and "Training" or (Class.ClassName(Class:Viewing()) .. " training")) .. (level and (" at level " .. level) or ""),
        tags = COLOUR.dim .. totals.known .. " of " .. totals.total .. " spell ranks known|r",
        desc = "Up to your level: " .. COLOUR.now .. money(totals.now.total) .. "|r" .. COLOUR.dim .. " (" .. totals.count.now .. " to train)|r",
        right = "Everything, to level " .. Class.MAX_LEVEL .. ": " .. COLOUR.text .. money(totals.all.total) .. "|r" .. COLOUR.dim .. " (" .. totals.count.all .. ")|r",
        skill = money(totals.now.total), skillLabel = "train now",
        click = function()
            Window.openSummary = not Window.openSummary
            Window:Render()
        end,
    }
    if open then
        local details = {}
        detail(details, COLOUR.head .. "What it costs" .. "|r", COLOUR.dim .. "up to level " .. (level or "?") .. "   /   everything|r")
        for _, sum in ipairs(SUM_ROWS) do
            local kind, label = sum[1], sum[2]
            if kind == "riding" and ns.Data.classMounts[Class:Viewing()] then
                label = "Riding or class mount"
            end
            if kind ~= "grimoire" or Class:Viewing() == "WARLOCK" then
                local nowCost, allCost = totals.now[kind], totals.all[kind]
                detail(details, label, (nowCost > 0 and COLOUR.now or COLOUR.dim) .. money(nowCost) .. "|r" .. COLOUR.dim .. "   /   |r" .. money(allCost))
            end
        end
        detail(details, COLOUR.head .. "Total|r", COLOUR.now .. money(totals.now.total) .. "|r" .. COLOUR.dim .. "   /   |r" .. COLOUR.text .. money(totals.all.total) .. "|r")
        local trainerAt = ns.cdb and ns.cdb.classTrainerAt
        detail(details, COLOUR.dim .. (trainerAt and "Prices of the ranks a trainer's window showed are its own; the rest are Wowhead's Forever table."
            or "Prices are Wowhead's Forever table until a class trainer's window is opened - its own numbers win.") .. " Talent ranks count once you have the talent; riding is the guides' Forever price.|r", "", true)
        entry.details = details
    end
    return entry
end

------------------------------------------------------------------------
-- Spells
------------------------------------------------------------------------
local function spellTags(spell)
    local tags = {}
    if spell.talent then tags[#tags + 1] = TAG.talent end
    if spell.race then tags[#tags + 1] = string.format(TAG.race, spell.race) end
    if spell.new then tags[#tags + 1] = TAG.new elseif spell.changed then tags[#tags + 1] = TAG.changed end
    if spell.tab then tags[#tags + 1] = COLOUR.dim .. spell.tab .. "|r" end
    return table.concat(tags, "  ")
end

-- one spell's card: { entry, sort key }
local function spellCard(spell, level)
    local hasTalent = Class:HasTalent(spell)
    local highest = Class:HighestKnown(spell)
    local nextRank
    for _, r in ipairs(spell.ranks) do
        if not Class:RankKnown(r) then
            nextRank = r
            break
        end
    end
    local done = nextRank == nil
    local total = spell.ranks[#spell.ranks].rank
    local state, desc, right, skill, label
    if done then
        state, skill, label = "known", tostring(total), "ranks"
        desc = COLOUR.known .. "Every rank known (" .. total .. ")|r"
        right = COLOUR.dim .. "Nothing left to train.|r"
    else
        local needs = Class:Level(nextRank)
        local cost, priced = Class:Cost(nextRank)
        state = (not hasTalent) and "plain" or ((not level or needs <= level) and "now" or "later")
        skill, label = tostring(needs), "level"
        if spell.proficiency then
            -- an armor type or Dual Wield: one thing to learn, no ranks, and no price until a window shows it
            desc = COLOUR.unknown .. "Not learned|r" .. COLOUR.dim .. " - the class trainer teaches it|r"
        elseif highest > 0 then
            desc = "Rank " .. highest .. " of " .. total .. " known"
        elseif spell.ranks[1].rank > 1 then
            desc = "Rank " .. (spell.ranks[1].rank - 1) .. " of " .. total .. " (it comes free)"
        else
            desc = COLOUR.unknown .. "Not learned|r" .. COLOUR.dim .. " - " .. total .. " rank" .. (total == 1 and "" or "s") .. "|r"
        end
        if not hasTalent then
            desc = COLOUR.dim .. "A talent's ranks - they count once you have the talent|r"
        end
        if spell.proficiency then
            right = "At level " .. needs .. " - " .. (priced and (COLOUR.text .. money(cost) .. "|r")
                or (COLOUR.dim .. "price not known until a class trainer's window shows it|r"))
        else
            right = "Next: Rank " .. nextRank.rank .. " at level " .. needs .. " - " .. COLOUR.text .. money(cost) .. "|r"
        end
        right = right .. (state == "later" and (COLOUR.dim .. "  (you are " .. (level or "?") .. ")|r") or "")
    end
    if done and spell.proficiency then
        skill, label, desc = "", "known", COLOUR.known .. "Known|r"
    end
    local key = "spells:" .. spell.name
    local entry = {
        state = state, icon = spellIcon(spell.ranks[#spell.ranks].id), key = key,
        text = spell.name, tags = spellTags(spell), desc = desc, right = right, skill = skill, skillLabel = label,
        click = toggler(key), done = done, spell = (nextRank or spell.ranks[#spell.ranks]).id,
    }
    if Window.open[key] then
        local details = {}
        local words = spellText((nextRank or spell.ranks[#spell.ranks]).id)
        if words then
            detail(details, COLOUR.dim .. words .. "|r", "", true)
        end
        if spell.ranks[1].rank > 1 then
            detail(details, COLOUR.dim .. (spell.talent and "Rank 1 comes with the talent." or "Rank 1 comes without a trainer.") .. "|r")
        end
        for _, r in ipairs(spell.ranks) do
            local needs = Class:Level(r)
            local cost, priced = Class:Cost(r)
            local known = Class:RankKnown(r)
            local colour = known and COLOUR.known or ((not level or needs <= level) and COLOUR.now or COLOUR.later)
            if spell.proficiency then
                detail(details, colour .. "From the class trainer|r" .. COLOUR.dim .. "  level " .. needs .. "|r",
                    colour .. (known and "known" or priced and money(cost) or "?") .. "|r")
            else
                detail(details, colour .. "Rank " .. r.rank .. "|r" .. COLOUR.dim .. "  level " .. needs .. "|r",
                    colour .. (known and "known" or money(cost)) .. "|r")
            end
        end
        entry.details = details
    end
    local sortLevel = done and 1000 or Class:Level(nextRank)
    return entry, sortLevel
end

function Window:SpellCards()
    local cards = { summaryCard() }
    local level = Class:PlayerLevel()
    local list = {}
    for _, spell in ipairs(Class.Spells()) do
        if Class:ForMe(spell) and matches(spell.name) then
            local entry, sortLevel = spellCard(spell, level)
            if listed(entry.done) and (entry.state ~= "plain" or Window:Filter() == "all") then
                list[#list + 1] = { entry = entry, level = sortLevel, name = spell.name }
            end
        end
    end
    table.sort(list, function(a, b)
        if a.level ~= b.level then
            return a.level < b.level
        end
        return a.name < b.name
    end)
    for _, item in ipairs(list) do
        cards[#cards + 1] = item.entry
    end
    emptyNote(cards, #list, "spell rank")
    return cards
end

------------------------------------------------------------------------
-- Weapons and riding
------------------------------------------------------------------------
function Window:WeaponCards()
    local cards = {}
    local faction = Class:Faction()
    local level = Class:PlayerLevel()
    local shown = 0
    for _, weapon in ipairs(Class.Weapons()) do
        local known = Class:WeaponKnown(weapon)
        if matches(weapon.name) and listed(known) then
            local cost, read = Class:WeaponCost(weapon)
            local needs = Class:WeaponLevel(weapon)
            local waits = not known and needs > 1 and level ~= nil and level < needs -- Polearms: from level 20
            local teachers = Class:WeaponTeachers(weapon)
            local where = #teachers > 0 and ("Taught by " .. table.concat(teachers, ", "))
                or ("A Weapon Master: " .. table.concat(Class:WeaponMasters(weapon, faction), ", "))
            local key = "weapons:" .. weapon.name
            local entry = {
                state = known and "known" or waits and "later" or "now", icon = spellIcon(weapon.spell), key = key, text = weapon.name,
                desc = known and (COLOUR.known .. "Known|r") or ("Not learned - " .. COLOUR.text .. money(cost) .. "|r" .. (read and "" or COLOUR.dim .. " (Classic's price)|r")
                    .. (needs > 1 and (COLOUR.dim .. ", from level " .. needs .. "|r") or "")),
                right = COLOUR.dim .. where .. "|r", skill = known and "" or waits and tostring(needs) or money(cost),
                skillLabel = known and "known" or waits and "level" or "cost",
                click = toggler(key), spell = weapon.spell,
            }
            if Window.open[key] then
                local details = {}
                detail(details, known and (COLOUR.known .. "You have this weapon skill.|r") or ("Costs " .. money(cost) .. (read and " (a Weapon Master's window said so)." or " - Classic's price; a Weapon Master's window tells Forever's.")))
                if not known and needs > 1 then
                    detail(details, (waits and COLOUR.note or COLOUR.dim) .. "A Weapon Master teaches it from level " .. needs .. ".|r")
                end
                detail(details, COLOUR.dim .. where .. "|r", "", true)
                entry.details = details
            end
            cards[#cards + 1] = entry
            shown = shown + 1
        end
    end
    emptyNote(cards, shown, "weapon skill")
    return cards
end

local RIDING_WORDS = { [75] = "riding skill 75 - a 60% mount, the first one comes with it", [150] = "riding skill 150 - a 100% mount" }

function Window:RidingCards()
    local cards = {}
    local level = Class:PlayerLevel()
    local shown = 0
    for _, riding in ipairs(ns.Data.riding) do
        local known = Class:RidingKnown(riding)
        if matches(riding.name) and listed(known) then
            local cost, read = Class:RidingCost(riding)
            local needs = Class:RidingLevel(riding)
            local key = "riding:" .. riding.name
            local state = known and "known" or ((level and needs <= level) and "now" or "later")
            -- a paladin's or warlock's class mount, from the class trainer, stands in for the skill
            local mount = Class:ClassMount(riding)
            local mountCost = mount and Class:MountCost(mount)
            local mountWords = mount and (COLOUR.note .. "Or " .. mount.name .. " from your class trainer at level " .. mount.level
                .. (mountCost and (" for " .. money(mountCost)) or "") .. " - it gives the riding skill|r") or nil
            local right = known and (COLOUR.known .. "Known|r")
                or (COLOUR.text .. money(cost) .. "|r" .. COLOUR.dim .. (read and " (the riding trainer's price)" or " (the guides' Forever price)") .. "|r")
            local entry = {
                state = state, icon = spellIcon(riding.spell) or "Spell_Nature_Swiftness", key = key, text = riding.name,
                tags = mount and (COLOUR.note .. "Class mount|r") or nil,
                desc = RIDING_WORDS[riding.skill] or "",
                right = (mountWords and not known) and mountWords or right,
                skill = tostring(needs), skillLabel = "level", click = toggler(key), spell = riding.spell,
            }
            if Window.open[key] then
                local details = {}
                detail(details, RIDING_WORDS[riding.skill] or "")
                detail(details, known and (COLOUR.known .. "You have it.|r") or ("Level " .. needs .. ", " .. money(cost) .. (read and "" or " - a riding trainer's window tells the exact price; honored with your city takes 10% off.")), "", true)
                if mountWords then
                    detail(details, mountWords, "", true)
                    detail(details, COLOUR.dim .. (mountCost and "The training card counts the class mount's price instead of the riding trainer's."
                        or "The training card counts the riding trainer's price until your class trainer's window shows the mount's.") .. "|r", "", true)
                end
                entry.details = details
            end
            cards[#cards + 1] = entry
            shown = shown + 1
        end
    end
    emptyNote(cards, shown, "riding skill")
    return cards
end

------------------------------------------------------------------------
-- Pet abilities (a hunter's) and demon abilities (a warlock's)
------------------------------------------------------------------------
local TEACHERS_SHOWN = 6
local TAME_RANKS = 8     -- the ranks spelled out on the "What to tame next" card
local TAME_TEACHERS = 3  -- the beasts named under each of them
local TAME_LATER = 5     -- the ranks named on its "Later" line

-- the cost of a rank as its line says it: training points, or a grimoire's price
local function rankCost(ability, r)
    if ability.class == "WARLOCK" then
        local live, listed = Known:Price(ability, r.rank), r.price
        return r.innate and "with the demon" or (live and money(live)) or (listed and ("~" .. money(listed))) or "Demon Trainer"
    end
    return r.cost > 0 and (r.cost .. " TP") or "free"
end

-- a rank is had: learned (a hunter's), or the demon carries it or is born with it (a warlock's)
local function rankHad(ability, r)
    if ability.class == "WARLOCK" then
        local status = Known:Status(ability.name, r.rank)
        return status == "known" or status == "innate"
    end
    return Known:Learned(ability.name, r.rank) and true or false
end

-- "Bite 4"; an ability of one rank goes by its name alone
local function rankName(ability, r)
    return #ability.ranks > 1 and (ability.name .. " " .. r.rank) or ability.name
end

-- the zone you stand in, or nil
local function playerZone()
    local zone = type(GetZoneText) == "function" and ns.Readable(GetZoneText)
    zone = zone and ns.ReadableString(zone[1])
    return (zone and zone ~= "") and zone or nil
end

-- A list of beasts, the handiest first: one you can tame (its lowest level is not above yours) before one
-- you cannot, one in the zone you stand in before the rest, one out in the world before one inside a
-- dungeon or raid, then the nearest to your level. Each beast also says `above` (not tameable yet), `here`
-- (in your zone) and `inside` (a dungeon's or raid's).
local function handiest(list, playerLevel)
    local zone = playerZone()
    for _, beast in ipairs(list) do
        beast.above = playerLevel ~= nil and beast.min > playerLevel
        beast.here = zone ~= nil and type(beast.zone) == "string" and string.find(beast.zone, zone, 1, true) ~= nil
        beast.inside = type(beast.zone) == "string" and (string.find(beast.zone, "(Dungeon)", 1, true) or string.find(beast.zone, "(Raid)", 1, true)) ~= nil
        if not playerLevel then
            beast.away = beast.min
        elseif beast.above then
            beast.away = beast.min - playerLevel
        else
            beast.away = math.max(0, playerLevel - beast.max)
        end
    end
    table.sort(list, function(a, b)
        if a.above ~= b.above then
            return b.above
        end
        if a.here ~= b.here then
            return a.here
        end
        if a.inside ~= b.inside then
            return b.inside
        end
        if a.away ~= b.away then
            return a.away < b.away
        end
        return a.name < b.name
    end)
    return list
end

-- the beasts that teach a rank, the handiest first
local function nearestTeachers(ability, rank, playerLevel)
    return handiest(Lookup.Teachers(ability, rank), playerLevel)
end

-- for a rank nobody is known to teach: the beasts worth a try (Lookup.Candidates), the handiest first
local function nearestCandidates(ability, rank, playerLevel)
    return handiest(Lookup.Candidates(ability, rank), playerLevel)
end

local function teacherLine(beast, indent)
    return indent .. icon(Lookup.FamilyIcon(beast.family), 12) .. (beast.above and COLOUR.dim or COLOUR.text) .. beast.name .. "|r"
        .. COLOUR.dim .. "  " .. levelsText(beast) .. (beast.zone ~= "" and (", " .. beast.zone) or "") .. "  (" .. beast.family .. ")"
        .. (beast.above and "  - above your level" or (beast.here and "  - in this zone" or ""))
        .. (beast.learned and "  - a tame of yours showed it" or "") .. "|r"
end

-- "Ironfur Bear  41-42, Feralas", for a line that names one beast
local function beastWords(beast)
    return beast.name .. "  " .. levelsText(beast) .. (beast.zone ~= "" and (", " .. beast.zone) or "")
end

-- the lines under a pet ability's rank you do not have yet: where it is learned
local function whereLines(details, ability, r, playerLevel)
    local status = Known:Status(ability.name, r.rank)
    if status == "unseen" then
        detail(details, COLOUR.unseen .. "    " .. unseenWords(ability) .. "|r", "", true)
    elseif status == "pet" then
        detail(details, COLOUR.pet .. "    Fight beside your pet: you learn it from the pet as it uses it.|r", "", true)
    elseif status == "owned" then
        detail(details, COLOUR.owned .. "    " .. Known:OwnedBy(ability.name, r.rank) .. " has it: take that pet out and fight beside it to learn it.|r", "", true)
    end
    if r.trainer then
        detail(details, COLOUR.trainer .. "    The pet trainer teaches it.|r")
        return
    end
    local teachers = nearestTeachers(ability, r.rank, playerLevel)
    if #teachers == 0 then
        local tries = nearestCandidates(ability, r.rank, playerLevel)
        if #tries == 0 then
            detail(details, COLOUR.nobody .. "    No beast is recorded for it yet, and no beast of its family is known at that level.|r", "", true)
        else
            detail(details, COLOUR.nobody .. "    No beast is recorded for it yet. Worth a try - its family, at this rank's level:|r", "", true)
            for index, beast in ipairs(tries) do
                if index > TEACHERS_SHOWN then
                    detail(details, COLOUR.dim .. "    and " .. (#tries - TEACHERS_SHOWN) .. " more|r")
                    break
                end
                detail(details, teacherLine(beast, "    "))
            end
            detail(details, COLOUR.dim .. "    A beast you tame that knows it is remembered here, for all your characters.|r", "", true)
        end
    end
    for index, beast in ipairs(teachers) do
        if index > TEACHERS_SHOWN then
            detail(details, COLOUR.dim .. "    and " .. (#teachers - TEACHERS_SHOWN) .. " more - the Beasts tab finds them|r")
            break
        end
        detail(details, teacherLine(beast, "    "))
    end
end

-- One rank of a hunter's pet ability as a card of its own (the user, 2026-11-17: "One card per rank"):
-- "Bite 4", its level at the right, what it does and costs, whether it is yours and the handiest beast that
-- teaches it; opened, every beast. A rank below one you have learned is covered by it - nothing to go and
-- tame for - and is listed under All only. Levels are measured against YOUR level (the user, 2026-11-13).
local function rankCard(ability, r, playerLevel)
    local have = rankHad(ability, r)
    local highest = Known:HighestLearned(ability.name)
    local covered = not have and highest > r.rank
    local status = Known:Status(ability.name, r.rank)
    local reachable = not playerLevel or r.level <= playerLevel
    local state, desc
    if have then
        state, desc = "known", COLOUR.known .. "Known|r"
    elseif covered then
        state, desc = "plain", COLOUR.dim .. "Not learned - Rank " .. highest .. ", which you know, covers it|r"
    elseif status == "open" then
        state, desc = "plain", COLOUR.dim .. "Open Beast Training once|r"
    elseif status == "unseen" then
        state, desc = "plain", statusText(status, ability)
    else
        state = reachable and "now" or "later"
        if status == "pet" then
            desc = COLOUR.pet .. "Your pet has it - fight beside it until you learn it|r"
        elseif status == "owned" then
            desc = COLOUR.owned .. Known:OwnedBy(ability.name, r.rank) .. " has it - fight beside that pet until you learn it|r"
        elseif status == "trainer" then
            desc = COLOUR.trainer .. "The pet trainer teaches it|r"
        elseif status == "nobody" then
            local tries = nearestCandidates(ability, r.rank, playerLevel)
            desc = COLOUR.nobody .. "No beast recorded yet" .. (tries[1] and (" - worth a try: " .. beastWords(tries[1])
                .. (#tries > 1 and ("  (+" .. (#tries - 1) .. " more)") or "")) or "") .. "|r"
        else
            local teachers = nearestTeachers(ability, r.rank, playerLevel)
            local first = teachers[1]
            desc = COLOUR.unknown .. "Not learned|r" .. COLOUR.dim .. (first.above and " - nearest: " or " - tame: ") .. "|r" .. (first.above and COLOUR.dim or COLOUR.text) .. first.name .. "|r"
                .. COLOUR.dim .. "  " .. levelsText(first) .. (first.zone ~= "" and (", " .. first.zone) or "") .. (#teachers > 1 and ("  (+" .. (#teachers - 1) .. " more)") or "") .. "|r"
        end
    end
    local effect = effectOf(ability, r.rank)
    local cost = rankCost(ability, r)
    local right = (effect ~= "" and (effect .. " - ") or "") .. COLOUR.text .. cost .. "|r"
        .. ((state == "later" and playerLevel) and (COLOUR.dim .. "  (you are " .. playerLevel .. ")|r") or "")
    local key = "pet:" .. ability.name .. ":" .. r.rank
    local entry = {
        state = state, icon = Lookup.Icon(ability), key = key, text = rankName(ability, r),
        tags = ability.all and TAG.every or Lookup.FamilyIcons(ability.families, 14),
        desc = desc, right = right, skill = tostring(r.level), skillLabel = "level", click = toggler(key),
        have = have, covered = covered, ability = ability, rank = r,
    }
    if Window.open[key] then
        local details = {}
        if ability.text and ability.text ~= "" then
            detail(details, COLOUR.dim .. ability.text .. "|r", "", true)
        end
        if not ability.all then
            detail(details, COLOUR.dim .. "Learned by: " .. table.concat(ability.families, ", ") .. "|r", "", true)
        end
        local colour = have and COLOUR.known or (reachable and COLOUR.now or COLOUR.later)
        detail(details, colour .. "Rank " .. r.rank .. "|r" .. COLOUR.dim .. "  level " .. r.level .. (effect ~= "" and ("  -  " .. effect) or "") .. "|r",
            colour .. (have and "known" or cost) .. "|r")
        local pet = Known.pet
        if not have and pet and type(pet.level) == "number" and pet.level < r.level then
            detail(details, COLOUR.dim .. "    Your pet is level " .. pet.level .. ": it can be taught this at level " .. r.level .. ".|r", "", true)
        end
        if covered then
            detail(details, COLOUR.dim .. "    Rank " .. highest .. ", which you know, covers it.|r")
        elseif not have then
            if status ~= "missing" and status ~= "nobody" then
                detail(details, "    " .. statusText(status, ability))
            end
            whereLines(details, ability, r, playerLevel)
        end
        entry.details = details
    end
    return entry
end

-- the family of the pet at your side, when the table knows it
local function petFamily()
    local family = Known.pet and Known.pet.family
    return (type(family) == "string" and Lookup.families[family]) and family or nil
end

-- What to go and tame, worked out (the user, 2026-11-17: "What to tame next"). For each ability - the pet at
-- your side's family's, or every one without a pet - the highest rank your level allows that you have not
-- learned and that has a source: `wanted` (a beast teaches it, or a pet of yours carries it), `trainer`
-- (the pet trainer's), `later` (the first rank above your level, per ability), `open` (a rank your level
-- allows, above the one proposed, that no beast is recorded for - with the beasts worth a try) and `unseen`
-- (abilities whose family's Beast Training was never read, so what you know of them is not known).
function Window:TameNext()
    local playerLevel = Known:PlayerLevel()
    local family = petFamily()
    local mine = {}
    for _, name in ipairs(family and Lookup.families[family] or {}) do
        mine[name] = true
    end
    local plan = { family = family, wanted = {}, trainer = {}, later = {}, open = {}, unseen = 0 }
    for _, ability in ipairs(Lookup.AbilitiesOf("HUNTER")) do
        if not family or mine[ability.name] then
            local highest = Known:HighestLearned(ability.name)
            if highest == 0 and not Known:FamilySeen(ability) then
                plan.unseen = plan.unseen + 1
            else
                local best, bestStatus, coming, open
                for _, r in ipairs(ability.ranks) do
                    if r.rank > highest then
                        local status = Known:Status(ability.name, r.rank)
                        local source = status == "missing" or status == "pet" or status == "owned" or status == "trainer"
                        local reachable = not playerLevel or r.level <= playerLevel
                        if source and reachable then
                            best, bestStatus, open = r, status, nil
                        elseif source and not coming then
                            coming = r
                        elseif status == "nobody" and reachable then
                            open = r
                        end
                    end
                end
                if open then
                    plan.open[#plan.open + 1] = { ability = ability, rank = open, tries = nearestCandidates(ability, open.rank, playerLevel) }
                end
                if best and bestStatus == "trainer" then
                    plan.trainer[#plan.trainer + 1] = { ability = ability, rank = best }
                elseif best then
                    local item = { ability = ability, rank = best, status = bestStatus, teachers = {} }
                    if bestStatus == "missing" then
                        item.teachers = nearestTeachers(ability, best.rank, playerLevel)
                    end
                    local first = item.teachers[1]
                    item.above = first ~= nil and first.above
                    item.here = first ~= nil and first.here
                    plan.wanted[#plan.wanted + 1] = item
                end
                if coming then
                    plan.later[#plan.later + 1] = { ability = ability, rank = coming }
                end
            end
        end
    end
    -- what can be had today first, what is in this zone before the rest, then the newest rank
    table.sort(plan.wanted, function(a, b)
        if a.above ~= b.above then
            return b.above
        end
        if a.here ~= b.here then
            return a.here
        end
        if a.rank.level ~= b.rank.level then
            return a.rank.level > b.rank.level
        end
        return a.ability.name < b.ability.name
    end)
    local function byLevel(a, b)
        if a.rank.level ~= b.rank.level then
            return a.rank.level < b.rank.level
        end
        return a.ability.name < b.ability.name
    end
    table.sort(plan.trainer, byLevel)
    table.sort(plan.later, byLevel)
    table.sort(plan.open, byLevel)
    return plan
end

local function tameCard()
    local plan = Window:TameNext()
    local wanted = plan.wanted
    local first = wanted[1]
    local desc, right
    if first then
        desc = #wanted .. (#wanted == 1 and " rank" or " ranks") .. " to pick up at your level"
        local beast = first.teachers[1]
        right = "First: " .. COLOUR.text .. rankName(first.ability, first.rank) .. "|r" .. COLOUR.dim
            .. (beast and (" - " .. beastWords(beast)) or " - a pet of yours has it") .. "|r"
    else
        desc = plan.unseen > 0 and (COLOUR.dim .. "Not known yet - open Beast Training" .. "|r") or (COLOUR.known .. "Nothing to tame at your level|r")
        right = COLOUR.dim .. (plan.later[1] and ("Next: " .. rankName(plan.later[1].ability, plan.later[1].rank) .. " at level " .. plan.later[1].rank.level) or "") .. "|r"
    end
    local entry = {
        state = "summary", icon = "Ability_Hunter_BeastTaming", key = "tame", text = "What to tame next",
        tags = COLOUR.dim .. (plan.family and ("for your " .. plan.family) or "every family") .. "|r",
        desc = desc, right = right, skill = tostring(#wanted), skillLabel = #wanted == 1 and "rank" or "ranks",
        click = function()
            Window.openTame = not Window.openTame
            Window:Render()
        end,
    }
    if Window.openTame then
        local details = {}
        for index, item in ipairs(wanted) do
            if index > TAME_RANKS then
                detail(details, COLOUR.dim .. "and " .. (#wanted - TAME_RANKS) .. " more - the cards below have them|r")
                break
            end
            local effect = effectOf(item.ability, item.rank.rank)
            detail(details, icon(Lookup.Icon(item.ability), 12) .. COLOUR.now .. rankName(item.ability, item.rank) .. "|r" .. COLOUR.dim .. "  level " .. item.rank.level
                .. (effect ~= "" and ("  -  " .. effect) or "") .. "|r", COLOUR.text .. rankCost(item.ability, item.rank) .. "|r")
            if item.status == "pet" then
                detail(details, COLOUR.pet .. "    Your pet has it - fight beside it until you learn it.|r")
            elseif item.status == "owned" then
                detail(details, COLOUR.owned .. "    " .. Known:OwnedBy(item.ability.name, item.rank.rank) .. " has it - fight beside that pet until you learn it.|r")
            end
            for at, beast in ipairs(item.teachers) do
                if at > TAME_TEACHERS then
                    detail(details, COLOUR.dim .. "    and " .. (#item.teachers - TAME_TEACHERS) .. " more|r")
                    break
                end
                detail(details, teacherLine(beast, "    "))
            end
        end
        if #wanted == 0 and plan.unseen == 0 then
            detail(details, COLOUR.known .. "Nothing to tame at your level" .. (plan.family and (" for a " .. plan.family) or "") .. ".|r")
        end
        if #plan.trainer > 0 then
            local names = {}
            for _, item in ipairs(plan.trainer) do
                names[#names + 1] = rankName(item.ability, item.rank) .. " (" .. rankCost(item.ability, item.rank) .. ")"
            end
            detail(details, COLOUR.trainer .. "The pet trainer teaches: |r" .. table.concat(names, ", "), "", true)
        end
        if #plan.later > 0 then
            local names = {}
            for index, item in ipairs(plan.later) do
                if index > TAME_LATER then
                    break
                end
                names[#names + 1] = rankName(item.ability, item.rank) .. " at " .. item.rank.level
            end
            detail(details, COLOUR.dim .. "Later: " .. table.concat(names, ", ") .. "|r", "", true)
        end
        if #plan.open > 0 then
            local names = {}
            for _, item in ipairs(plan.open) do
                local try = item.tries[1]
                names[#names + 1] = rankName(item.ability, item.rank) .. (try and (" (worth a try: " .. beastWords(try) .. ")") or "")
            end
            detail(details, COLOUR.nobody .. "No beast recorded yet: " .. table.concat(names, ", ") .. "|r", "", true)
        end
        if plan.unseen > 0 then
            detail(details, COLOUR.unseen .. plan.unseen .. (plan.unseen == 1 and " ability is" or " abilities are") .. " not checked yet: open Beast Training with "
                .. (plan.family and ("your " .. plan.family) or "a pet of each family") .. " out - it tells what you already know.|r", "", true)
        end
        entry.details = details
    end
    return entry
end

-- one demon ability as a spell's card: the next rank to get, at what level, for what; opened, every rank
-- with its level and price - and under the ones you lack, the grimoire. Gives the entry and the level it sorts by.
local function demonCard(ability, playerLevel)
    local had, nextRank = 0, nil
    for _, r in ipairs(ability.ranks) do
        if rankHad(ability, r) then
            had = math.max(had, r.rank)
        elseif not nextRank then
            nextRank = r
        end
    end
    local total = #ability.ranks
    local done = nextRank == nil
    local state, desc, right, skill, label
    if done then
        state, skill, label = "known", tostring(total), "ranks"
        desc = COLOUR.known .. "Every rank known (" .. total .. ")|r"
        right = COLOUR.dim .. "Nothing left to train.|r"
    else
        skill, label = tostring(nextRank.level), "level"
        state = (not playerLevel or nextRank.level <= playerLevel) and "now" or "later"
        desc = had > 0 and ("Rank " .. had .. " of " .. total .. " known")
            or (COLOUR.unknown .. "Not learned|r" .. COLOUR.dim .. " - " .. total .. " rank" .. (total == 1 and "" or "s") .. "|r")
        right = "Next: Rank " .. nextRank.rank .. " at level " .. nextRank.level .. " - " .. COLOUR.text .. rankCost(ability, nextRank) .. "|r"
            .. ((state == "later" and playerLevel) and (COLOUR.dim .. "  (you are " .. playerLevel .. ")|r") or "")
    end
    local key = "pet:" .. ability.name
    local entry = {
        state = state, icon = Lookup.Icon(ability), key = key, text = ability.name,
        tags = icon(Lookup.FamilyIcon(ability.families[1]), 14) .. COLOUR.dim .. (ability.families[1] or "") .. "|r",
        desc = desc, right = right, skill = skill, skillLabel = label, click = toggler(key), done = done,
        ability = ability, nextRank = nextRank,
    }
    if Window.open[key] then
        local details = {}
        if ability.text and ability.text ~= "" then
            detail(details, COLOUR.dim .. ability.text .. "|r", "", true)
        end
        local trainers = {}
        for _, t in ipairs(Known:DemonTrainers()) do
            trainers[#trainers + 1] = t.name .. (t.zone and (" (" .. t.zone .. ")") or "")
        end
        for _, r in ipairs(ability.ranks) do
            local have = rankHad(ability, r)
            local status = Known:Status(ability.name, r.rank)
            local colour = have and COLOUR.known or ((not playerLevel or r.level <= playerLevel) and COLOUR.now or COLOUR.later)
            local effect = effectOf(ability, r.rank)
            local rightWords = have and (status == "innate" and "with the demon" or "known") or rankCost(ability, r)
            detail(details, colour .. "Rank " .. r.rank .. "|r" .. COLOUR.dim .. "  level " .. r.level
                .. (effect ~= "" and ("  -  " .. effect) or "") .. "|r", colour .. rightWords .. "|r")
            if not have then
                detail(details, COLOUR.dim .. "    " .. (r.grimoire or ("Grimoire of " .. ability.name)) .. " - the Demon Trainer"
                    .. (#trainers > 0 and (": " .. table.concat(trainers, ", ")) or "") .. "|r")
            end
        end
        entry.details = details
    end
    return entry, done and 1000 or nextRank.level
end

local function demonCards()
    local cards = {}
    local playerLevel = Known:PlayerLevel()
    local list = {}
    for _, ability in ipairs(Lookup.AbilitiesOf("WARLOCK")) do
        local entry, sortLevel = demonCard(ability, playerLevel)
        if (matches(ability.name) or matches(table.concat(ability.families, " "))) and listed(entry.done) then
            list[#list + 1] = { entry = entry, level = sortLevel, name = ability.name }
        end
    end
    -- by the level of the next rank, as the spells are; what is complete at the end
    table.sort(list, function(a, b)
        if a.level ~= b.level then
            return a.level < b.level
        end
        return a.name < b.name
    end)
    for _, item in ipairs(list) do
        cards[#cards + 1] = item.entry
    end
    emptyNote(cards, #list, "demon ability")
    return cards
end

-- A hunter's Pet tab: the tame-next card, then one card per rank in level order - what the pet at your side
-- can learn first, every other family's under a heading of its own (the user, 2026-11-17: "My pet's first").
function Window:PetCards()
    if Class:Viewing() == "WARLOCK" then
        return demonCards()
    end
    local cards = {}
    local playerLevel = Known:PlayerLevel()
    local filter = Window:Filter()
    local family = petFamily()
    local mine = {}
    for _, name in ipairs(family and Lookup.families[family] or {}) do
        mine[name] = true
    end
    local own, others = {}, {}
    for _, ability in ipairs(Lookup.AbilitiesOf("HUNTER")) do
        local named = matches(ability.name) or (not ability.all and matches(table.concat(ability.families, " ")))
        for _, r in ipairs(ability.ranks) do
            if named or matches(rankName(ability, r)) then
                local entry = rankCard(ability, r, playerLevel)
                if filter == "all" or (filter == "known" and entry.have) or (filter == "missing" and not entry.have and not entry.covered) then
                    local list = mine[ability.name] and own or others
                    list[#list + 1] = { entry = entry, level = r.level, name = ability.name, rank = r.rank }
                end
            end
        end
    end
    local function inOrder(a, b)
        if a.level ~= b.level then
            return a.level < b.level
        end
        if a.name ~= b.name then
            return a.name < b.name
        end
        return a.rank < b.rank
    end
    table.sort(own, inOrder)
    table.sort(others, inOrder)
    local searching = string.gsub(Window.query or "", "%s", "") ~= ""
    if Class:Own() and filter ~= "known" and not searching then
        cards[#cards + 1] = tameCard()
    end
    if family and #own > 0 then
        cards[#cards + 1] = { note = COLOUR.head .. "Your " .. family .. " can learn|r" .. COLOUR.dim .. " - " .. #own .. (#own == 1 and " rank" or " ranks") .. " listed|r" }
    end
    for _, item in ipairs(own) do
        cards[#cards + 1] = item.entry
    end
    if family and #others > 0 then
        cards[#cards + 1] = { note = COLOUR.head .. "Other families|r" .. COLOUR.dim .. " - " .. #others .. (#others == 1 and " rank" or " ranks") .. " your " .. family .. " cannot learn|r" }
    end
    for _, item in ipairs(others) do
        cards[#cards + 1] = item.entry
    end
    emptyNote(cards, #own + #others, "pet ability")
    return cards
end

------------------------------------------------------------------------
-- Beasts: who teaches what
------------------------------------------------------------------------
local function familyCard(family)
    local key = "family:" .. family
    local names = Lookup.FamilyAbilities(family) or {}
    local own, ownIcons = {}, {}
    for _, name in ipairs(names) do
        local ability = Lookup.Ability(name)
        if ability and not ability.all then
            own[#own + 1] = name
            ownIcons[#ownIcons + 1] = icon(Lookup.Icon(ability), 14)
        end
    end
    local entry = {
        state = "plain", icon = Lookup.FamilyIcon(family), key = key, text = family, tags = table.concat(ownIcons),
        desc = COLOUR.dim .. "Its own: " .. (#own > 0 and table.concat(own, ", ") or "nothing but what every family learns") .. "|r",
        right = COLOUR.dim .. "Click: what it can learn and what you have of it|r", skill = tostring(#names), skillLabel = "abilities",
        click = toggler(key),
    }
    if Window.open[key] then
        local details = {}
        for _, name in ipairs(names) do
            local ability = Lookup.Ability(name)
            local total = ability and #ability.ranks or 0
            local highest = Known:HighestLearned(name)
            local right
            if not Known:EverRead() then
                right = COLOUR.dim .. total .. " rank" .. (total == 1 and "" or "s") .. "|r"
            elseif highest == 0 and ability and not Known:FamilySeen(ability) then
                right = COLOUR.unseen .. "not seen yet|r"
            elseif highest == 0 then
                right = COLOUR.missing .. "none of " .. total .. "|r"
            elseif highest >= total then
                right = COLOUR.known .. "all " .. total .. "|r"
            else
                right = COLOUR.known .. "rank " .. highest .. "|r of " .. total
            end
            detail(details, icon(Lookup.Icon(ability or name), 12) .. name .. (ability and ability.all and (COLOUR.dim .. "  (every family)|r") or ""), right)
        end
        entry.details = details
    end
    return entry
end

local function beastCard(beast)
    local key = "beast:" .. beast.name
    local where = beast.zones or beast.zone or ""
    local knows = Lookup.Knows(beast)
    local list = {}
    for _, k in ipairs(knows) do
        list[#list + 1] = k.ability .. " " .. k.rank
    end
    local entry = {
        state = "plain", icon = Lookup.FamilyIcon(beast.family), key = key, text = beast.name,
        tags = COLOUR.dim .. (beast.family or "?") .. (beast.learned and "  - seen on a tamed one" or "") .. "|r",
        desc = COLOUR.dim .. "Level " .. levelsText(beast) .. (where ~= "" and (", " .. where) or "") .. "|r",
        right = #list > 0 and ("Teaches " .. table.concat(list, ", ")) or (COLOUR.dim .. "Nothing known of what it knows|r"),
        skill = levelsText(beast), skillLabel = "level", click = toggler(key),
    }
    if Window.open[key] then
        local details = {}
        detail(details, COLOUR.dim .. "Level " .. levelsText(beast) .. (where ~= "" and (", " .. where) or "") .. "|r", "", true)
        if #knows == 0 then
            detail(details, COLOUR.dim .. "Nothing known of what it knows - tame it and the addon will note it.|r")
        end
        for _, k in ipairs(knows) do
            local ability = Lookup.Ability(k.ability)
            local effect = ability and effectOf(ability, k.rank) or ""
            detail(details, icon(Lookup.Icon(k.ability), 12) .. k.ability .. " " .. k.rank .. COLOUR.dim .. (effect ~= "" and ("  -  " .. effect) or "")
                .. (k.learned and "  (a tamed one had it)" or "") .. "|r", statusText(Known:Status(k.ability, k.rank), k.ability))
        end
        if beast.family and Lookup.FamilyAbilities(beast.family) then
            detail(details, COLOUR.dim .. "Its family, " .. beast.family .. ", can learn: " .. table.concat(Lookup.FamilyAbilities(beast.family), ", ") .. "|r", "", true)
        end
        entry.details = details
    end
    return entry
end

function Window:BeastCards()
    local cards = {}
    local trimmed = string.gsub(Window.query or "", "^%s*(.-)%s*$", "%1")
    if trimmed == "" then
        cards[#cards + 1] = { note = COLOUR.dim .. "Type a beast's name or a family below, or press Target with a beast targeted.|r" }
        for _, family in ipairs(Lookup.familyList) do
            cards[#cards + 1] = familyCard(family)
        end
        return cards
    end
    local family = Lookup.Family(trimmed)
    if family then
        Window.open["family:" .. family] = Window.open["family:" .. family] == nil and true or Window.open["family:" .. family]
        cards[#cards + 1] = familyCard(family)
    end
    local found = Lookup.FindBeasts(trimmed, 40)
    for _, beast in ipairs(Lookup.LearnedBeasts()) do
        if string.find(string.lower(beast.name), string.lower(trimmed), 1, true) then
            found[#found + 1] = beast
        end
    end
    for _, beast in ipairs(found) do
        cards[#cards + 1] = beastCard(beast)
    end
    if #found == 40 then
        cards[#cards + 1] = { note = COLOUR.dim .. "The first forty - type more of the name.|r" }
    end
    if #found == 0 and not family then
        cards[#cards + 1] = { note = COLOUR.dim .. "No beast or family by that name in the table.|r" }
    end
    local target = Window.target
    if target and target.name and string.lower(target.name) == string.lower(trimmed) and not target.beast then
        cards[#cards + 1] = { note = COLOUR.note .. "Your target, " .. target.name .. (target.family and (" (" .. target.family .. ")") or "") .. ", is not in the table - tame it and the addon will note what it knows.|r" }
        if target.family and Lookup.FamilyAbilities(target.family) then
            cards[#cards + 1] = familyCard(target.family)
        end
    end
    return cards
end

------------------------------------------------------------------------
-- Rendering
------------------------------------------------------------------------
local function when(at)
    return (type(date) == "function" and type(at) == "number") and date("%b %d %H:%M", at) or "?"
end

local function infoText()
    local parts = {}
    if Window.tab == "pet" or Window.tab == "beasts" then
        local pet = Known.pet
        local warlock = Class:Viewing() == "WARLOCK"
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
        else
            local total, used = Known:Points()
            if total then
                parts[#parts + 1] = COLOUR.head .. (total - used) .. "|r of " .. total .. " training points free"
            end
            if Known:EverRead() then
                parts[#parts + 1] = "Beast Training read " .. when(ns.cdb.trainerAt)
            else
                parts[#parts + 1] = COLOUR.missing .. "Open Beast Training once: that is where what you have learned is read|r"
            end
        end
        return table.concat(parts, COLOUR.dim .. "  |  |r")
    end
    local totals = Class:Totals()
    local level = Class:PlayerLevel()
    if Class:Own() then
        parts[#parts + 1] = COLOUR.head .. (ns.className or ns.class or "?") .. "|r" .. (level and (" " .. level) or "")
    else
        parts[#parts + 1] = COLOUR.note .. "Looking at " .. Class.ClassName(Class:Viewing()) .. "|r" .. COLOUR.dim .. " (as a level " .. (level or "?") .. ")|r"
    end
    parts[#parts + 1] = "Train now " .. COLOUR.now .. money(totals.now.total) .. "|r"
    parts[#parts + 1] = "Everything " .. COLOUR.text .. money(totals.all.total) .. "|r"
    return table.concat(parts, COLOUR.dim .. "  |  |r")
end

function Window:Cards()
    local tab = Window.tab
    if tab == "weapons" then
        return self:WeaponCards()
    elseif tab == "riding" then
        return self:RidingCards()
    elseif tab == "pet" then
        return self:PetCards()
    elseif tab == "beasts" then
        return self:BeastCards()
    end
    return self:SpellCards()
end

-- the cards as plain lines (the tests read these; '/aktr diag' counts them)
local function flatten(cards)
    local lines = {}
    for _, entry in ipairs(cards) do
        if entry.note then
            lines[#lines + 1] = { text = entry.note }
        else
            local head = (entry.details and "- " or "+ ") .. entry.text .. ((entry.tags and entry.tags ~= "") and ("  " .. entry.tags) or "")
            lines[#lines + 1] = { text = head, right = (entry.skill or "") .. " " .. (entry.skillLabel or ""), click = entry.click }
            if entry.details then
                for _, d in ipairs(entry.details) do
                    lines[#lines + 1] = { text = "    " .. d.text, right = d.right, click = entry.click }
                end
            else
                lines[#lines + 1] = { text = "    " .. (entry.desc or ""), click = entry.click }
                lines[#lines + 1] = { text = "    " .. (entry.right or ""), click = entry.click }
            end
        end
    end
    return lines
end

function Window:Render()
    if not window or not window:IsShown() then
        return
    end
    local available = tabs()
    local ok = false
    for _, key in ipairs(available) do
        ok = ok or key == Window.tab
    end
    if not ok then
        Window.tab = "spells"
    end
    local cards = self:Cards()
    local y, index = 0, 0
    for _, entry in ipairs(cards) do
        index = index + 1
        local r = row(index)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", widgets.content, "TOPLEFT", 0, -y)
        if entry.note then
            fillCard(r, { state = "plain", text = entry.note, icon = "INV_Misc_Note_01" })
            r:SetHeight(CARD_H)
            y = y + CARD_H + CARD_GAP
        else
            y = y + fillCard(r, entry) + CARD_GAP
        end
        r:Show()
    end
    for i = index + 1, #rows do
        rows[i]:Hide()
        rows[i].click = nil
    end
    widgets.content:SetHeight(math.max(CARD_H, y))
    widgets.info:SetText(infoText())

    -- the tabs in a row under the title
    local tabWidth = math.floor((WIDTH - 2 * PAD - 4 * (#available - 1)) / #available)
    tabWidth = math.min(tabWidth, 110)
    for _, key in ipairs({ "spells", "weapons", "riding", "pet", "beasts" }) do
        widgets.tabs[key]:Hide()
    end
    local previous
    for _, key in ipairs(available) do
        local tab = widgets.tabs[key]
        tab:SetWidth(tabWidth)
        tab:SetText(key == Window.tab and (COLOUR.head .. tabLabel(key) .. "|r") or tabLabel(key))
        tab:ClearAllPoints()
        if previous then
            tab:SetPoint("LEFT", previous, "RIGHT", 4, 0)
        else
            tab:SetPoint("TOPLEFT", window, "TOPLEFT", PAD, -46)
        end
        tab:Show()
        previous = tab
    end
    local filter = Window:Filter()
    for key, b in pairs(widgets.filters) do
        b:SetText(key == filter and (COLOUR.head .. FILTER_LABEL[key] .. "|r") or FILTER_LABEL[key])
        b:SetShown(Window.tab ~= "beasts")
    end
    widgets.target:SetShown(Window.tab == "beasts")
    if widgets.classMenu then
        if type(widgets.class.GenerateMenu) == "function" then
            widgets.class:GenerateMenu() -- the dropdown's text: the class looked at
        end
    else
        widgets.class:SetText(Class:Own() and Class.ClassName(ns.class) or (COLOUR.note .. Class.ClassName(Class:Viewing()) .. "|r"))
    end
    if widgets.search:GetText() ~= Window.query then
        widgets.search:SetText(Window.query or "")
    end
    widgets.clear:SetShown((Window.query or "") ~= "") -- the X that empties the search box
    Window.cards = cards
    Window.lines = flatten(cards)
end

function Window:Show(tab)
    build()
    if tab then
        Window.tab = tab
    end
    window:Show()
    self:Render()
end

-- the X in the search box: nothing searched for, everything listed again
function Window:ClearSearch()
    Window.query = ""
    widgets.search:SetText("")
    widgets.search:ClearFocus()
    self:Render()
end

function Window:SetTab(tab)
    if Window.tab ~= tab then
        Window.query = ""
    end
    Window.tab = tab
    self:Render()
end

local tooltip

-- the lines of our own for a card the game has no tooltip for (a pet ability: the data has no spell ids)
local function abilityLines(entry)
    local ability, nextRank = entry.ability, entry.nextRank
    local lines = { { ability.name, 1, 0.82, 0 } }
    if ability.text and ability.text ~= "" then
        lines[#lines + 1] = { ability.text, 1, 1, 1, true }
    end
    local r = entry.rank or nextRank or ability.ranks[#ability.ranks]
    if r and r.text and r.text ~= "" and r.text ~= ability.text then
        lines[#lines + 1] = { "Rank " .. r.rank .. ": " .. r.text, 1, 1, 1, true }
    end
    if entry.rank then
        lines[#lines + 1] = { "Rank " .. r.rank .. " at level " .. r.level .. " - " .. (r.cost > 0 and (r.cost .. " TP") or "free"), 0.6, 0.6, 0.6 }
    elseif nextRank then
        lines[#lines + 1] = { "Next: Rank " .. nextRank.rank .. " at level " .. nextRank.level, 0.6, 0.6, 0.6 }
    else
        lines[#lines + 1] = { "Every rank known", 0.38, 1, 0.38 }
    end
    return lines
end

function Window:ShowTooltip(card)
    local entry = card.entry
    if not entry or entry.note then
        return
    end
    local item = entry.nextRank and entry.nextRank.item
    local spell = entry.spell
    if not (spell or item or entry.ability) then
        return
    end
    if not tooltip then
        tooltip = CreateFrame("GameTooltip", "AKForeverTrainingTooltip", UIParent, "GameTooltipTemplate")
        Window.tooltip = tooltip
    end
    if type(tooltip.SetOwner) ~= "function" then
        return
    end
    tooltip:SetOwner(card, "ANCHOR_RIGHT")
    local shown = false
    if spell and type(tooltip.SetSpellByID) == "function" then
        shown = pcall(tooltip.SetSpellByID, tooltip, spell)
    elseif item and type(tooltip.SetItemByID) == "function" then
        shown = pcall(tooltip.SetItemByID, tooltip, item) -- a demon's next rank: its grimoire
    elseif entry.ability and type(tooltip.AddLine) == "function" then
        for _, line in ipairs(abilityLines(entry)) do
            tooltip:AddLine(line[1], line[2], line[3], line[4], line[5])
        end
        shown = true
    end
    if shown then
        tooltip:Show()
    else
        tooltip:Hide()
    end
end

function Window:HideTooltip()
    if tooltip then
        tooltip:Hide()
    end
end

-- another class's training (nil: your own)
function Window:SetClass(class)
    Class:SetView(class)
    Window.open = {}
    self:Render()
end

function Window:NextClass()
    Class:NextView()
    Window.open = {}
    self:Render()
end

function Window:SetFilter(filter)
    Window.filter = filter
    ns:SetOption("filter", filter)
    self:Render()
end

-- the window beside a frame of Blizzard's (a trainer's), for as long as it is there
function Window:Dock(frame, tab)
    build()
    if frame then
        window:ClearAllPoints()
        window:SetPoint("TOPLEFT", frame, "TOPRIGHT", 8, 0)
        Window.docked = true
    end
    self:Show(tab)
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
        Class:ReadBook()
        Class:ReadSkills()
    end
    self:Render()
end

-- the Beasts tab, asked about the target
function Window:UseTarget()
    local target = Known:Target()
    Window.target = target
    if not target then
        ns:Print("no target.")
        return
    end
    build()
    Window.tab = "beasts"
    Window.query = target.beast and target.beast.name or target.name
    if target.beast then
        Window.open["beast:" .. target.beast.name] = true
    end
    self:Show("beasts")
end

------------------------------------------------------------------------
-- The button on a trainer's window - and on the Demon Trainer's
------------------------------------------------------------------------
local function blizzardFrame(name)
    local frame = _G[name]
    if type(frame) == "table" and type(frame.IsShown) == "function" then
        return frame
    end
    return nil
end

local hideButton, watchFrame

-- the one button, hung on whichever window is open - as a CHILD of it, so that it goes wherever the
-- window goes: the macro screen (any panel) hides Blizzard's trainer window without a TRAINER_CLOSED, and
-- a button of UIParent's would stay behind on the screen
local function placeButton(frame, label, tab)
    if not trainerButton then
        trainerButton = CreateFrame("Button", "AKForeverTrainingTrainerButton", frame, "UIPanelButtonTemplate")
        trainerButton:SetSize(118, 22)
        trainerButton:SetScript("OnClick", function()
            ns.SafeCall(function()
                Window:Dock(Window.buttonFrame, Window.buttonTab)
            end)
        end)
        Window.trainerButton = trainerButton
    end
    trainerButton:SetText(label)
    Window.buttonFrame, Window.buttonTab = frame, tab
    trainerButton:SetParent(frame)
    if type(frame.GetFrameLevel) == "function" and type(trainerButton.SetFrameLevel) == "function" then
        trainerButton:SetFrameLevel((frame:GetFrameLevel() or 1) + 10)
    end
    watchFrame(frame)
    trainerButton:ClearAllPoints()
    -- a trainer's window: inside it, left of its Filters dropdown; the Demon Trainer's merchant window has a
    -- wider dropdown there: the button stays at its right edge
    local filter = frame == ClassTrainerFrame and type(frame.FilterDropdown) == "table" and frame.FilterDropdown or nil
    if filter then
        trainerButton:SetPoint("RIGHT", filter, "LEFT", -6, 0)
    else
        trainerButton:SetPoint("TOPLEFT", frame, "TOPRIGHT", -2, -34)
    end
    trainerButton:Show()
    if ns:GetOption("auto") and not (window and window:IsShown()) then
        Window.autoOpened = true
        Window:Dock(frame, tab)
    end
end

local function placeTrainerButton()
    local frame = blizzardFrame("ClassTrainerFrame")
    if not frame then
        return
    end
    if Known.AtPetTrainer() then
        placeButton(frame, "Where to learn", "pet")
    else
        placeButton(frame, "All training", "spells")
    end
end

local function placeMerchantButton()
    if not Known.atDemonTrainer then
        return
    end
    local frame = blizzardFrame("MerchantFrame")
    if frame then
        placeButton(frame, "Where to learn", "pet")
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

-- Blizzard's window hidden by any means: the button and the window that opened by itself go with it.
-- HookScript adds to the frame's script, nothing of Blizzard's is replaced.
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
    if not (trainerButton and trainerButton:IsShown()) then
        placeTrainerButton()
    end
end)
ns:On("TRAINER_CLOSED", hideButton)
for _, event in ipairs({ "MERCHANT_SHOW", "MERCHANT_UPDATE" }) do
    ns:On(event, function()
        if Known.atDemonTrainer and not (trainerButton and trainerButton:IsShown()) then
            placeMerchantButton()
        end
    end)
end
ns:Listen("MERCHANT_GONE", hideButton)

function Window:Describe()
    return { built = window ~= nil, shown = window and window:IsShown() or false, tab = Window.tab, cards = Window.cards and #Window.cards or 0, query = Window.query,
        filter = Window:Filter(), docked = Window.docked or false, trainerButton = trainerButton and trainerButton:IsShown() or false, class = ns.class, view = Class.view }
end

ns:Listen("KNOWN_CHANGED", function()
    if window and window:IsShown() then
        Window:Render()
    end
end)

------------------------------------------------------------------------
-- Commands
------------------------------------------------------------------------
ns:RegisterCommand("show", "open the window ('/aktr' alone does too); '/aktr show spells|weapons|riding|pet|beasts' opens that tab", function(rest)
    local word = string.lower(rest or "")
    local wanted = ({ spells = "spells", weapons = "weapons", riding = "riding", pet = "pet", demons = "pet", beasts = "beasts" })[word]
    Window:Show(wanted)
end)

ns:RegisterCommand("find", "'/aktr find <beast, family or demon>': what it knows and what its family can learn, printed to chat", function(rest)
    local wanted = string.gsub(rest or "", "^%s+", "")
    wanted = string.gsub(wanted, "%s+$", "")
    if wanted == "" then
        ns:Print("usage: /aktr find <beast, family or demon>")
        return
    end
    local family = Lookup.Family(wanted)
    if family then
        ns:Print(family .. " can learn: " .. table.concat(Lookup.FamilyAbilities(family) or {}, ", ") .. ".")
    end
    local found = Lookup.FindBeasts(wanted, 8)
    for _, beast in ipairs(found) do
        local parts = {}
        for _, k in ipairs(Lookup.Knows(beast)) do
            parts[#parts + 1] = k.ability .. " " .. k.rank .. " (" .. (WORD[Known:Status(k.ability, k.rank)] or "?") .. ")"
        end
        ns:Print(beast.name .. " - " .. (beast.family or "?") .. " " .. levelsText(beast) .. ", " .. (beast.zones or beast.zone or "?") .. ": " .. (#parts > 0 and table.concat(parts, ", ") or "nothing known of what it knows") .. ".")
    end
    if not family and #found == 0 then
        ns:Print("nothing in the table by that name.")
    end
end)

ns:RegisterCommand("target", "what your target knows and what its family can learn", function()
    Window:UseTarget()
end)

ns:RegisterCommand("class", "'/aktr class <class>': look at another class's training ('/aktr class' alone: your own)", function(rest)
    local wanted = string.upper(string.gsub(rest or "", "%s+", ""))
    if wanted ~= "" and not Class.ClassName(wanted):find("^%u%l") then
        ns:Print("usage: /aktr class warrior | paladin | hunter | rogue | priest | shaman | mage | warlock | druid")
        return
    end
    build()
    if not window:IsShown() then
        window:Show()
    end
    Window:SetClass(wanted ~= "" and wanted or nil)
end)

ns:RegisterCommand("cost", "what training costs: up to your level and everything, printed to chat", function()
    local totals = Class:Totals()
    ns:Print("up to your level: " .. money(totals.now.total) .. " (" .. totals.count.now .. " to train); everything: " .. money(totals.all.total) .. " (" .. totals.count.all .. ").")
end)

ns:RegisterCommand("auto", "'on': the window opens beside a trainer by itself; 'off' (default): the button on the trainer opens it", function(rest)
    local word = string.lower(rest or "")
    if word ~= "on" and word ~= "off" then
        ns:Print("usage: /aktr auto on | off   (now: " .. (ns:GetOption("auto") and "on" or "off") .. ")")
        return
    end
    ns:SetOption("auto", word == "on")
    ns:Print("beside a trainer: " .. (word == "on" and "opens by itself." or "the button opens it."))
end)
