-- Stand-in for the WoW client, enough to run AKForeverTraining under a plain Lua interpreter. Same
-- design as the other addons' mocks. What it models of Blizzard's side:
--
--  * widgets: frames, buttons, a scroll frame, an edit box, font strings - only the methods the addon uses;
--  * the trainer window: a type (Enum.TrainerType), its services (name, type, rank text, level, cost) and the
--    pet's training points;
--  * units (player, pet, target) with a name, level, creature family, type and GUID; the pet's spellbook;
--    the stable's pet lists with spell ids; the spell name/subtext lookups;
--  * events, the slash command table, saved variables, the clock, secret values.
--
-- The addon's files run in an environment with the game's Lua 5.1 table library (no table.unpack, a
-- global unpack), so that a 5.4-only call fails here before it fails in the game.
-- Not loaded by the game (not in the .toc).
local Mock = {}

local REAL_PRINT = print
local ADDON = "AKForeverTraining"
local FILES = { "Core.lua", "Data.lua", "Demons.lua", "Spells.lua", "Lookup.lua", "Known.lua", "Class.lua", "Window.lua", "Diagnostics.lua" }

Mock.SECRET = setmetatable({}, { __tostring = function() return "<SECRET>" end })

-- How often the addon asked whether a value is secret: a test can tell that it asked BEFORE comparing.
Mock.secretAsked = 0

local function isSecret(value)
    Mock.secretAsked = Mock.secretAsked + 1
    return value == Mock.SECRET
end

------------------------------------------------------------------------
-- Widgets
------------------------------------------------------------------------
local methods = {}
local newWidget

function methods.GetObjectType(self) return self.__kind end
function methods.SetSize(self, w, h) self.__width, self.__height = w, h end
function methods.SetWidth(self, w) self.__width = w end
function methods.SetHeight(self, h) self.__height = h end
function methods.GetWidth(self) return self.__width or 0 end
function methods.GetHeight(self) return self.__height or 0 end
function methods.SetPoint(self, point, rel, relPoint, x, y) self.__points[#self.__points + 1] = { point, rel, relPoint, x, y } end
function methods.GetPoint(self, index)
    local p = self.__points[index or 1]
    if not p then return nil end
    return p[1], p[2], p[3], p[4], p[5]
end
function methods.ClearAllPoints(self) self.__points = {} end
local function runHooks(self, name)
    for _, fn in ipairs(self.__hooks and self.__hooks[name] or {}) do
        fn(self)
    end
end
function methods.Show(self) local was = self.__shown; self.__shown = true; if not was then runHooks(self, "OnShow") end end
function methods.Hide(self) local was = self.__shown; self.__shown = false; if was then runHooks(self, "OnHide") end end
function methods.HookScript(self, name, fn) self.__hooks = self.__hooks or {}; self.__hooks[name] = self.__hooks[name] or {}; table.insert(self.__hooks[name], fn) end
function methods.SetFrameLevel(self, level) self.__level = level end
function methods.GetFrameLevel(self) return self.__level or 1 end
function methods.SetShown(self, shown) self.__shown = shown and true or false end
function methods.IsShown(self) return self.__shown end
function methods.SetFrameStrata(self, s) self.__strata = s end
function methods.SetClampedToScreen(self) end
function methods.SetMovable(self) end
function methods.EnableMouse(self) end
function methods.RegisterForDrag(self) end
function methods.StartMoving(self) end
function methods.StopMovingOrSizing(self) end
function methods.SetBackdrop(self, b) self.__backdrop = b end
function methods.SetBackdropColor(self) end
function methods.SetHighlightTexture(self) end
-- Blizzard's dropdown: the generator, its radios, the selected one's text on the button
local function menuEntries(self)
    local entries = {}
    local root = { CreateRadio = function(_, text, isSelected, setSelected)
        entries[#entries + 1] = { text = text, isSelected = isSelected, setSelected = setSelected }
    end }
    if self.__menu then self.__menu(self, root) end
    return entries
end
function methods.SetupMenu(self, fn) self.__menu = fn; methods.GenerateMenu(self) end
function methods.GenerateMenu(self)
    for _, entry in ipairs(menuEntries(self)) do
        if entry.isSelected() then self.__text = entry.text end
    end
end
methods.MenuEntries = menuEntries
-- a tooltip frame: what it was asked to show
function methods.SetOwner(self, owner, anchor) self.__owner, self.__anchor, self.__tip, self.__lines = owner, anchor, nil, {} end
function methods.SetItemByID(self, id) self.__tip = "item:" .. tostring(id) end
function methods.SetSpellByID(self, id) self.__tip = "spell:" .. tostring(id) end
function methods.AddLine(self, text) self.__lines = self.__lines or {}; self.__lines[#self.__lines + 1] = text end
-- the mouse over a frame, and off it
function methods.Enter(self) if self.__scripts.OnEnter then self.__scripts.OnEnter(self) end end
function methods.Leave(self) if self.__scripts.OnLeave then self.__scripts.OnLeave(self) end end
function methods.SetJustifyV(self) end
function methods.SetBackdropBorderColor(self, r, g, b) self.__border = { r, g, b } end
function methods.SetTexCoord(self) end
function methods.SetTexture(self, t) self.__texture = t end
function methods.GetStringHeight(self) local _, n = tostring(self.__text or ""):gsub("\n", ""); return 12 * (n + 1) end
function methods.CreateTexture(self, name) return newWidget("Texture", name, self) end
function methods.SetAutoFocus(self) end
function methods.ClearFocus(self) end
function methods.SetJustifyH(self) end
function methods.SetTextColor(self) end
function methods.SetFontObject(self) end
function methods.SetWordWrap(self) end
function methods.SetNonSpaceWrap(self) end
function methods.SetParent(self, parent) self.__parent = parent end
function methods.GetParent(self) return self.__parent end
function methods.SetScrollChild(self, child) self.__child = child end
function methods.SetScript(self, name, fn) self.__scripts[name] = fn end
function methods.GetScript(self, name) return self.__scripts[name] end
function methods.SetText(self, t)
    self.__text = t
    if self.__kind == "EditBox" and self.__scripts.OnTextChanged then
        self.__scripts.OnTextChanged(self)
    end
end
function methods.GetText(self) return self.__text or "" end
function methods.CreateFontString(self, name, layer, font)
    local fs = newWidget("FontString", name, self)
    fs.__font = font
    return fs
end
function methods.RegisterEvent(self, event) self.__events[event] = true end
function methods.Click(self, mouseButton)
    if self.__scripts.OnClick then
        self.__scripts.OnClick(self, mouseButton or "LeftButton")
    end
end

function newWidget(kind, name, parent)
    local w = setmetatable({
        __kind = kind, __name = name, __parent = parent, __points = {}, __scripts = {}, __events = {}, __shown = true,
    }, { __index = methods })
    if name then
        _G[name] = w
        Mock.named[name] = true
    end
    Mock.frames[#Mock.frames + 1] = w
    return w
end

------------------------------------------------------------------------
-- Install: a fresh client
------------------------------------------------------------------------
function Mock.install(options)
    options = options or {}
    for name in pairs(Mock.named or {}) do
        _G[name] = nil
    end
    Mock.named = {}
    Mock.frames, Mock.printed, Mock.errors, Mock.timers = {}, {}, {}, {}
    Mock.state = {
        now = 1000, clock = 1700000000,
        trainerType = nil, services = {}, points = { total = 0, used = 0 },
        units = { player = { name = "Purr Gola", first = "Purr", last = "Gola", level = options.level or 30, guid = "Player-1-000000A1" } },
        petSpells = {}, stable = { active = {}, stabled = {} }, spells = {}, zone = "Mulgore", realm = "ClassicBetaPvE", requested = {},
        class = options.class or "HUNTER", merchant = {},
    }
    local state = Mock.state

    for name in pairs(Mock.globals or {}) do
        _G[name] = nil
    end
    local G = {}
    local function global(name, value)
        G[name] = value
        _G[name] = value
    end
    Mock.globals = G

    global("print", function(...)
        local parts = {}
        for i = 1, select("#", ...) do
            parts[i] = tostring((select(i, ...)))
        end
        Mock.printed[#Mock.printed + 1] = table.concat(parts, " ")
    end)
    global("issecretvalue", isSecret)
    global("GetTime", function() return state.now end)
    global("time", function() return state.clock + state.now end)
    global("date", function(fmt, t)
        if fmt == "%Y-%m-%d %H:%M:%S" then return "2026-10-04 12:34:56" end
        return "Oct 04 12:34"
    end)
    global("geterrorhandler", function() return function(err) Mock.errors[#Mock.errors + 1] = err end end)
    global("C_AddOns", { GetAddOnMetadata = function() return options.version or "0.1.0-test" end })
    global("GetBuildInfo", function() return "1.60.1", "70205", "Oct  3 2026", 16001 end)
    global("SlashCmdList", {})
    global("CreateFrame", function(kind, name, parent) return newWidget(kind, name, parent) end)
    global("UIParent", newWidget("Frame", "UIParent"))
    global("TOOLTIP_DEFAULT_BACKGROUND_COLOR", { r = 0.09, g = 0.09, b = 0.19 })
    global("GetZoneText", function() return state.zone end)
    state.noRealm = options.noRealm -- the client names no realm at all (seen from 2026-11-23)
    global("GetNormalizedRealmName", function() if state.noRealm then return nil end return state.realm end)
    global("GetRealmName", function() if state.noRealm then return "" end return "Classic Beta PvE" end)

    -- units
    local function unit(token) return state.units[token] end
    global("UnitExists", function(token) return unit(token) ~= nil end)
    global("UnitName", function(token) local u = unit(token); if not u then return nil end; return u.nameSecret and Mock.SECRET or u.name end)
    global("UnitFullName", function(token) local u = unit(token); if not u then return nil end; return u.first or u.name, u.last end)
    global("UnitLevel", function(token) local u = unit(token); return u and u.level or 0 end)
    global("UnitGUID", function(token) local u = unit(token); return u and u.guid or nil end)
    global("UnitCreatureFamily", function(token) local u = unit(token); if not u then return nil end; return u.familySecret and Mock.SECRET or u.family end)
    global("UnitCreatureType", function(token) local u = unit(token); return u and (u.creatureType or (u.family and "Beast") or "Humanoid") or nil end)
    global("UnitClass", function(token) if token ~= "player" then return nil end; return state.class == "WARLOCK" and "Warlock" or "Hunter", state.class end)
    -- a merchant's wares: { { name, price (copper), texture } }
    global("GetMerchantNumItems", function() return #state.merchant end)
    global("GetMerchantItemInfo", function(index)
        local item = state.merchant[index]
        if not item then return nil end
        return item.name, item.texture, item.price or 0, 1, -1, true, true, nil
    end)
    global("GetMerchantItemID", function(index)
        local item = state.merchant[index]
        return item and item.id or nil
    end)

    global("Enum", {
        TrainerType = { General = 0, TalentsObsolete = 1, Tradeskills = 2, Pet = 3 },
        SpellBookSpellBank = { Player = 0, Pet = 1 },
    })
    -- the trainer window
    global("C_Trainer", { GetTrainerType = function() return state.trainerType or 0 end })
    global("GetNumTrainerServices", function() return #state.services end)
    global("GetTrainerServiceInfo", function(index)
        local s = state.services[index]
        if not s then return nil end
        return s.name, s.type or "available", s.icon, s.level or 1, s.sub or "", s.category or ""
    end)
    global("GetTrainerServiceCost", function(index)
        local s = state.services[index]
        return s and (s.cost or 0) or 0, false
    end)
    global("C_PetInfo", { GetPetTrainingPoints = function() return state.points.total, state.points.used end })
    -- the pet's spellbook
    global("C_SpellBook", {
        HasPetSpells = function()
            if not state.units.pet then return nil end
            return #state.petSpells, "PET"
        end,
        -- the character's own spellbook: options.book = { spell names } in one skill line
        GetNumSpellBookSkillLines = function() return #state.book > 0 and 1 or 0 end,
        GetSpellBookSkillLineInfo = function(line) return { name = "General", itemIndexOffset = 0, numSpellBookItems = #state.book } end,
        GetSpellBookItemInfo = function(index, bank)
            if bank == 0 then
                local name = state.book[index]
                return name and { name = name, spellID = index, itemType = 1 } or nil
            end
            if bank ~= 1 then return nil end
            local s = state.petSpells[index]
            if not s then return nil end
            if s.secret then return Mock.SECRET end
            return { actionID = s.id or index, spellID = s.id or index, itemType = 1, name = s.name, subName = s.sub or "", iconID = s.icon, isPassive = s.passive or false }
        end,
    })
    global("C_Spell", {
        GetSpellName = function(id) local s = state.spells[id]; return s and s.name or nil end,
        GetSpellSubtext = function(id) local s = state.spells[id]; return s and (s.sub or "") or nil end,
        GetSpellTexture = function(id) local s = state.spells[id]; return s and s.icon or nil end,
        RequestLoadSpellData = function(id) state.requested[#state.requested + 1] = id end,
        GetSpellDescription = function(id) return state.spellText[id] or "" end,
        -- by name, as the client answers: the highest rank you know (state.spellByName[name] = spell id)
        GetSpellInfo = function(name)
            local id = (state.spellByName or {})[name]
            return id and { spellID = id, name = name } or nil
        end,
    })
    -- the class side: spells the character has (by id), its race and faction, its skill lines
    state.playerSpells, state.book, state.spellText = {}, options.book or {}, options.spellText or {}
    for _, id in ipairs(options.playerSpells or {}) do state.playerSpells[id] = true end
    state.race, state.faction, state.skills = options.race or "Dwarf", options.faction or "Alliance", options.skills or {}
    global("IsPlayerSpell", function(id) if state.secretSpells then return Mock.SECRET end return state.playerSpells[id] == true end)
    -- TooltipDataProcessor: Mock.spellTooltip(id) builds GameTooltip for a spell and runs the post calls
    local postCalls = {}
    global("TooltipDataProcessor", { AddTooltipPostCall = function(kind, fn)
        postCalls[kind] = postCalls[kind] or {}
        table.insert(postCalls[kind], fn)
    end })
    G.Enum.TooltipDataType = { Item = 0, Spell = 1, Unit = 2, Macro = 25 }
    global("GameTooltip", newWidget("GameTooltip", nil, nil))
    GameTooltip.GetOwner = function(self) return self.__owner end
    function Mock.spellTooltip(id)
        GameTooltip.__lines = {}
        for _, fn in ipairs(postCalls[1] or {}) do
            fn(GameTooltip, { type = 1, id = id })
        end
        return GameTooltip.__lines
    end
    -- a macro button's tooltip (#showtooltip): data.id is the macro's index, the lines are the spell's;
    -- state.macros[index] = spell id (GetMacroSpell), state.actions[slot] = { kind, id, subType } (GetActionInfo)
    state.macros, state.actions = {}, {}
    global("GetMacroSpell", function(index) return state.macros[index] end)
    global("GetActionInfo", function(slot) local a = state.actions[slot]; if a then return a[1], a[2], a[3] end end)
    function Mock.macroTooltip(index, texts, owner)
        GameTooltip.__lines = {}
        GameTooltip.__owner = owner
        local lines = {}
        for i, t in ipairs(texts or {}) do lines[i] = { leftText = t } end
        for _, fn in ipairs(postCalls[25] or {}) do
            fn(GameTooltip, { type = 25, id = index, lines = lines })
        end
        return GameTooltip.__lines
    end
    global("UnitRace", function(unit) return state.race, (string.gsub(state.race, " ", "")), 1 end)
    global("UnitFactionGroup", function(unit) return state.faction, state.faction end)
    global("GetNumSkillLines", function() return #state.skills end)
    global("GetSkillLineInfo", function(i) local k = state.skills[i]; if not k then return nil end return k.name, false, false, k.rank, 0, 0, k.max or 300 end)
    global("C_Timer", { After = function(seconds, fn) Mock.timers[#Mock.timers + 1] = { at = state.now + seconds, fn = fn } end })
    global("C_StableInfo", {
        GetActivePetList = function() return state.stable.active end,
        GetStabledPetList = function() return state.stable.stabled end,
    })

    if options.db then
        global("AKForeverTrainingDB", options.db)
    else
        global("AKForeverTrainingDB", nil)
    end

    -- the addon's files, in the TOC's order, in a 5.1-shaped environment
    local ns = {}
    local root = options.root or "."
    local gameTable = {}
    for key, value in pairs(table) do
        gameTable[key] = value
    end
    gameTable.unpack, gameTable.pack = nil, nil
    local gameEnv = setmetatable({ table = gameTable, unpack = table.unpack }, {
        __index = _G,
        __newindex = function(_, key, value)
            _G[key] = value
        end,
    })
    for _, file in ipairs(FILES) do
        local chunk, err = loadfile(root .. "/" .. file, "t", gameEnv)
        if not chunk then
            error(err)
        end
        chunk(ADDON, ns)
    end
    Mock.ns = ns
    return ns, state
end

------------------------------------------------------------------------
-- Events and the world
------------------------------------------------------------------------
function Mock.fire(event, ...)
    for _, frame in ipairs(Mock.frames) do
        if frame.__events[event] and frame.__scripts.OnEvent then
            frame.__scripts.OnEvent(frame, event, ...)
        end
    end
end

function Mock.login()
    Mock.fire("ADDON_LOADED", ADDON)
    Mock.fire("PLAYER_LOGIN")
end

-- the one-shot timers that are due
function Mock.runTimers()
    local due = {}
    for index = #Mock.timers, 1, -1 do
        if Mock.timers[index].at <= Mock.state.now then
            table.insert(due, 1, table.remove(Mock.timers, index))
        end
    end
    for _, timer in ipairs(due) do
        timer.fn()
    end
end

function Mock.advance(seconds)
    Mock.state.now = Mock.state.now + seconds
    Mock.runTimers()
end

-- a class trainer (or a Weapon Master, a riding trainer) opens with these services:
-- { { name, sub = "Rank 2", type = "used"|"available"|"unavailable", cost, level } }
function Mock.classTrainer(services, npc)
    local state = Mock.state
    state.trainerType = 0
    state.services = services
    state.units.npc = npc and { name = npc, level = 30 } or state.units.npc
    if not _G.ClassTrainerFrame then
        newWidget("Frame", "ClassTrainerFrame", UIParent)
    end
    ClassTrainerFrame.FilterDropdown = ClassTrainerFrame.FilterDropdown or CreateFrame("Button", nil, ClassTrainerFrame)
    ClassTrainerFrame:Show()
    Mock.fire("TRAINER_SHOW")
    Mock.runTimers()
end

-- a spell learned (or forgotten): IsPlayerSpell answers so, and SPELLS_CHANGED fires
function Mock.learnSpell(id, known)
    Mock.state.playerSpells[id] = known ~= false or nil
    Mock.fire("SPELLS_CHANGED")
end

-- Beast Training opens with these services: { { name, sub = "Rank 2", type = "used"|"available"|"unavailable", cost, level } };
-- Blizzard's trainer window (ClassTrainerFrame) is there by the time the event fires
function Mock.trainer(services, points)
    local state = Mock.state
    state.trainerType = 3
    state.services = services
    if points then
        state.points = points
    end
    if not _G.ClassTrainerFrame then
        newWidget("Frame", "ClassTrainerFrame", UIParent)
    end
    -- Forever's trainer window is retail's: a Filters dropdown at its top right (TOPRIGHT -13, -35)
    ClassTrainerFrame.FilterDropdown = ClassTrainerFrame.FilterDropdown or CreateFrame("Button", nil, ClassTrainerFrame)
    ClassTrainerFrame:Show()
    Mock.fire("TRAINER_SHOW")
    Mock.runTimers()
end

-- a merchant's window opens with these wares; a Demon Trainer's are grimoires: { { name = "Grimoire of Firebolt (Rank 2)", price = 2500 } }
function Mock.merchant(items, npcName)
    local state = Mock.state
    state.merchant = items or {}
    state.units.npc = { name = npcName or "Kurgul", level = 30 }
    if not _G.MerchantFrame then
        newWidget("Frame", "MerchantFrame", UIParent)
    end
    MerchantFrame:Show()
    Mock.fire("MERCHANT_SHOW")
    Mock.runTimers()
end

function Mock.leaveMerchant()
    Mock.state.merchant = {}
    Mock.state.units.npc = nil
    if _G.MerchantFrame then
        MerchantFrame:Hide()
    end
    Mock.fire("MERCHANT_CLOSED")
end

-- a line of the system chat ("You have learned a new ability: Bite (Rank 2).")
function Mock.system(text)
    Mock.fire("CHAT_MSG_SYSTEM", text)
end

-- the same words across the middle of the screen (UI_INFO_MESSAGE: a message type, then the text)
function Mock.screen(text)
    Mock.fire("UI_INFO_MESSAGE", 42, text)
end

-- the client has loaded a spell's text
function Mock.spellLoaded(id)
    Mock.fire("SPELL_DATA_LOAD_RESULT", id, true)
end

function Mock.leaveTrainer()
    Mock.state.trainerType = nil
    Mock.state.services = {}
    if _G.ClassTrainerFrame then
        ClassTrainerFrame:Hide()
    end
    Mock.fire("TRAINER_CLOSED")
end

-- a pet at your side: { name, level, family, guid, spells = { { name, sub, id } } }
function Mock.pet(info)
    local state = Mock.state
    if info then
        state.units.pet = { name = info.name, level = info.level, family = info.family, guid = info.guid or "Pet-0-1-2-3-9999-0000", nameSecret = info.nameSecret, familySecret = info.familySecret }
        state.petSpells = info.spells or {}
    else
        state.units.pet = nil
        state.petSpells = {}
    end
    Mock.fire("UNIT_PET", "player")
end

-- the stable shows these lists of PetInfo: { name, level, familyName, petAbilities = { ids } }
function Mock.stable(active, stabled)
    Mock.state.stable = { active = active or {}, stabled = stabled or {} }
    Mock.fire("PET_STABLE_SHOW")
end

function Mock.target(info)
    if info then
        Mock.state.units.target = { name = info.name, level = info.level, family = info.family, guid = info.guid or "Creature-0-1-2-3-9999-0000", creatureType = info.creatureType, familySecret = info.familySecret, nameSecret = info.nameSecret }
    else
        Mock.state.units.target = nil
    end
    Mock.fire("PLAYER_TARGET_CHANGED")
end

function Mock.slash(text)
    SlashCmdList.AKFOREVERTRAINING(text)
end

-- the window's rows as plain text ("left | right"), colours and inline icons stripped
local function plain(text)
    return (tostring(text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T[^|]*|t ?", ""))
end
Mock.plain = plain

function Mock.rows()
    local list = {}
    for _, entry in ipairs(Mock.ns.Window.lines or {}) do
        local left, right = plain(entry.text), plain(entry.right or "")
        list[#list + 1] = left .. (right ~= "" and (" | " .. right) or "")
    end
    return list
end

-- the rows as the font strings get them, icons and colours included
function Mock.rawRows()
    local list = {}
    for _, entry in ipairs(Mock.ns.Window.lines or {}) do
        list[#list + 1] = tostring(entry.text) .. " | " .. tostring(entry.right or "")
    end
    return list
end

-- the index of the first row whose text contains the words, or nil
function Mock.rowIndex(text)
    for index, line in ipairs(Mock.rows()) do
        if line:find(text, 1, true) then
            return index
        end
    end
    return nil
end

function Mock.clickRow(index)
    local entry = Mock.ns.Window.lines and Mock.ns.Window.lines[index]
    assert(entry and entry.click, "no clickable row " .. tostring(index))
    entry.click()
end

-- the card frame showing the entry with this title (to hover it)
function Mock.cardFor(title)
    for _, frame in ipairs(Mock.frames) do
        if frame.entry and frame.entry.text == title and frame.__shown then
            return frame
        end
    end
    error("no card " .. title)
end

Mock.realPrint = REAL_PRINT

return Mock
