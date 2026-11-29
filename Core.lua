-- AKForeverTraining core: namespace, safe calls, event dispatch, message bus, saved variables,
-- session log and slash commands.
--
-- The mission of this addon family, built for the WoW: Forever game mode: minimalistic UI additions that
-- bring out the utility Blizzard's UI does not give - minimal in nature, no Lua errors, always smooth. So:
-- nothing runs on a timer, every entry point goes through ns.SafeCall, and every error is kept for /aktr diag.
--
-- What this addon is for: a hunter's pet learns its abilities from the beasts of the world - a rank at a
-- time, from a beast that knows it - and Blizzard's Beast Training shows only what you already have. This
-- addon knows every ability, every rank, every beast that teaches it, and which of them you know.
--
-- House rules: it only READS - Beast Training while it is open, the pet's spellbook, the stable, the
-- target. Nothing of Blizzard's is hooked, re-parented or hidden; the window is ours alone; whatever the
-- client hands over may be a secret value and is checked before it is looked at.
local ADDON_NAME, ns = ...

ns.name = ADDON_NAME

local getMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
ns.version = (getMetadata and getMetadata(ADDON_NAME, "Version")) or "dev"
if string.find(ns.version, "@", 1, true) then
    ns.version = "dev" -- a working copy: the packager has not replaced the @project-version@ token
end
ns.version = (string.gsub(ns.version, "^v", ""))

local PRINT_PREFIX = "|cffabd473AKForeverTraining|r: "

function ns:Print(...)
    local parts = {}
    for i = 1, select("#", ...) do
        parts[i] = tostring((select(i, ...)))
    end
    print(PRINT_PREFIX .. table.concat(parts, " "))
end

------------------------------------------------------------------------
-- Secret values. WoW: Forever runs the Midnight-era API, where some values handed to addons may be
-- held but not inspected.
------------------------------------------------------------------------
local issecret = type(issecretvalue) == "function" and issecretvalue or nil

function ns.IsSecret(value)
    if issecret then
        return issecret(value) and true or false
    end
    return false
end

function ns.AnySecret(...)
    for i = 1, select("#", ...) do
        if ns.IsSecret((select(i, ...))) then
            return true
        end
    end
    return false
end

-- The results of a getter as a list - or nil when the call failed or any result is secret.
function ns.Readable(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, a, b, c, d, e, f = pcall(fn, ...)
    if not ok or ns.AnySecret(a, b, c, d, e, f) then
        return nil
    end
    return { a, b, c, d, e, f }
end

-- A string the addon may look at: not nil, not empty, not a secret value. The secret check comes FIRST: a
-- secret string is still of type "string", and comparing it with anything - even "" - is an error.
function ns.ReadableString(value)
    if ns.IsSecret(value) or type(value) ~= "string" or value == "" then
        return nil
    end
    return value
end

------------------------------------------------------------------------
-- Safe calls: every distinct error is kept for /aktr diag.
------------------------------------------------------------------------
ns.errors = {}

local function onError(err)
    err = tostring(err)
    local seen = ns.errors[err]
    ns.errors[err] = (seen or 0) + 1
    if not seen then
        local handler = geterrorhandler and geterrorhandler()
        if handler then
            handler(err)
        end
    end
    return err
end

function ns.SafeCall(fn, ...)
    return xpcall(fn, onError, ...)
end

------------------------------------------------------------------------
-- Session log (ring buffer), saved with /aktr diag and on logout
------------------------------------------------------------------------
local LOG_MAX = 80
ns.sessionLog = {}

function ns:Log(kind, data)
    local log = ns.sessionLog
    log[#log + 1] = {
        t = math.floor(GetTime() * 1000) / 1000,
        k = kind,
        d = data,
    }
    if #log > LOG_MAX then
        table.remove(log, 1)
    end
end

------------------------------------------------------------------------
-- Internal message bus
------------------------------------------------------------------------
local listeners = {}

function ns:Listen(message, fn)
    listeners[message] = listeners[message] or {}
    table.insert(listeners[message], fn)
end

function ns:Fire(message, ...)
    local list = listeners[message]
    if not list then
        return
    end
    for i = 1, #list do
        ns.SafeCall(list[i], ...)
    end
end

------------------------------------------------------------------------
-- Game events: one frame, handlers per event, every handler in a SafeCall
------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
local eventHandlers = {}
ns.unknownEvents = {}

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local list = eventHandlers[event]
    if not list then
        return
    end
    for i = 1, #list do
        ns.SafeCall(list[i], event, ...)
    end
end)

function ns:On(event, fn)
    if not eventHandlers[event] then
        eventHandlers[event] = {}
        if not pcall(eventFrame.RegisterEvent, eventFrame, event) then
            ns.unknownEvents[event] = true
        end
    end
    table.insert(eventHandlers[event], fn)
end

------------------------------------------------------------------------
-- Saved variables: ONE account-wide table. What a character has learned, its pets and its stable live
-- under db.chars["First Last - Realm"]; what the game taught about beasts (a tamed pet's abilities) is
-- account-wide: a beast knows what it knows for every hunter. The account-wide part is bound at
-- ADDON_LOADED, the character's profile at PLAYER_LOGIN, when the client knows the name (bindProfile).
------------------------------------------------------------------------
local OPTION_DEFAULTS = {
    enabled = true,
    tooltip = true, -- a spell's tooltip says when a higher rank can be trained ('/aktr tooltip off')
    auto = false, -- open the window beside Beast Training / the Demon Trainer whenever that opens ('/aktr auto on'); the button on it is always there
}

-- Realm names are squeezed ("Classic Beta PvE" -> "ClassicBetaPvE"): GetRealmName() gives the spaced
-- display name, GetNormalizedRealmName() the squeezed one.
local function squeezeRealm(realm)
    return (string.gsub(realm, "[%s%-]", ""))
end

local readable = ns.ReadableString

local function realmName()
    local realm = GetNormalizedRealmName and readable(GetNormalizedRealmName())
    if not realm and GetRealmName then
        realm = readable(GetRealmName())
        realm = realm and squeezeRealm(realm)
    end
    return realm
end

-- The character's full name ("First Last") and the realm - each nil while the client does not give it (a
-- cold login's ADDON_LOADED knows no name). WoW: Forever puts the SURNAME where other clients put the
-- realm: UnitFullName("player") answers "Purrdee", "Bubson", so whatever sits in the second slot and is
-- not the realm is the surname. The realm is not part of who a character is here: since 2026-11-23 the
-- client names none at login for characters it named one for the day before - and the surname, taken for
-- the realm then, began a second profile ("Purr - Gola" beside "Purr Gola - Realm").
local function characterName()
    local name, slot
    if UnitFullName then
        name, slot = UnitFullName("player")
    end
    name = readable(name) or (UnitName and readable((UnitName("player"))))
    if not name then
        return nil
    end
    local realm = realmName()
    slot = readable(slot)
    if slot and not (realm and squeezeRealm(slot) == realm) then
        name = name .. " " .. slot
    end
    return name, realm
end

-- The key of the character's profile: "First Last - Realm" while the client names a realm; without one,
-- the profile the name already has - under no realm, or under whatever realm it was saved with - and
-- "First Last" for a name never seen. One name, one profile: olderSpellings folds the rest into it.
local function profileKey(chars, name, realm)
    if realm then
        return name .. " - " .. realm
    end
    if type(chars[name]) == "table" then
        return name
    end
    local found
    for key, profile in pairs(chars) do
        if type(profile) == "table" and string.match(key, "^(.-) %- ") == name and (not found or key < found) then
            found = key
        end
    end
    return found or name
end

-- Missing values in `target` are filled from `source`, down into nested tables. Nothing that is already
-- in `target` is overwritten.
local function fillGaps(target, source)
    for field, value in pairs(source) do
        local existing = target[field]
        if existing == nil then
            target[field] = value
        elseif type(existing) == "table" and type(value) == "table" then
            fillGaps(existing, value)
        end
    end
end

-- The spellings the same character was saved under, best first:
--   "First - Last"               the surname taken for the realm: build 70170 before the full key, and again
--                                from 2026-11-23, when the client stopped naming a realm at login;
--   "First Last", "First Last - Any Realm"
--                                the same name under no realm, an unsqueezed realm or another realm: the
--                                game knows a character by its first and last name alone;
--   "Unknown - Realm"            a cold login, the name not known yet when the addon loaded. Every character
--                                that logged in cold shares it, so it goes to the first one to log in after
--                                the update, to fill gaps only.
local function olderSpellings(chars, key, name, realm)
    local found, taken = {}, { [key] = true }
    local function take(other)
        if not taken[other] and type(chars[other]) == "table" then
            taken[other] = true
            found[#found + 1] = other
        end
    end
    local first, last = string.match(name, "^(%S+) (.+)$")
    if first then
        take(first .. " - " .. last)
        take(first .. " - " .. squeezeRealm(last))
    end
    local same = {}
    for other in pairs(chars) do
        if other == name or string.match(other, "^(.-) %- ") == name then
            same[#same + 1] = other
        end
    end
    table.sort(same)
    for _, other in ipairs(same) do
        take(other)
    end
    if realm then
        take("Unknown - " .. realm)
    end
    return found
end

-- The profile of the character logging in, bound at PLAYER_LOGIN: at ADDON_LOADED a cold login does not
-- know the name yet. Until then the stand-in from initDB takes any early write; it is folded in here.
local function bindProfile()
    local name, realm = characterName()
    local key = name and profileKey(ns.db.chars, name, realm)
    if not key then
        ns:Log("profile", { key = false, note = "the client did not give the character's name at login" })
        return
    end
    local chars = ns.db.chars
    local adopted = olderSpellings(chars, key, name, realm)
    local cdb = chars[key]
    if type(cdb) ~= "table" then
        cdb = {}
        chars[key] = cdb
    end
    for _, old in ipairs(adopted) do
        fillGaps(cdb, chars[old])
        chars[old] = nil
    end
    if ns.cdb and ns.cdb ~= cdb then
        fillGaps(cdb, ns.cdb)
    end
    cdb.options = cdb.options or {}
    cdb.learned = cdb.learned or {}             -- [ability name] = { [rank] = { at, cost, level, status } } - what Beast Training listed, or chat said
    cdb.pets = cdb.pets or {}                   -- [pet name] = { family, level, knows = { [ability] = { [rank] = true } }, seen }
    cdb.pets[UNKNOWNOBJECT or "Unknown"] = nil  -- a pet seen before the client knew its name (an early build kept it)
    cdb.seenFamilies = cdb.seenFamilies or {}   -- [family] = when Beast Training was read with a pet of that family out
    cdb.trained = cdb.trained or {}             -- [spell id] = true: a class trainer's window called it "used" (Class.lua)
    cdb.firstLogin = cdb.firstLogin or (type(time) == "function" and time() or 0) -- pets from before the addon do not teach the beast table
    ns.characterKey, ns.cdb = key, cdb
    if #adopted > 0 or not realm then
        ns:Log("profile", { key = key, adopted = adopted, realm = realm or false })
    end
end

local function initDB()
    if type(AKForeverTrainingDB) ~= "table" then
        AKForeverTrainingDB = {}
        ns.savedStateSource = "none (first run, or the client did not load it)"
    else
        ns.savedStateSource = "client"
    end
    local db = AKForeverTrainingDB

    db.schema = db.schema or 1
    db.loads = (db.loads or 0) + 1
    db.chars = db.chars or {}
    if db.schema < 2 then
        db.beasts = {} -- the first build took pets from before the addon for freshly tamed beasts: forgotten
        db.schema = 2
    end
    db.beasts = db.beasts or {} -- what tamed pets taught about beasts: [creature name] = { family, level, zone, knows = { [ability] = { [rank] = true } }, id }
    db.icons = db.icons or {}   -- [ability name] = the texture the client showed for it (Beast Training, the spellbook)
    db.spellRanks = db.spellRanks or {} -- [spell id] = { name, rank }: every pet ability spell seen with its rank, so a link in chat names its rank at once
    db.grimoires = db.grimoires or {}   -- [ability name] = { [rank] = { price, at } }: the Demon Trainer's prices, read from its window
    db.demonTrainers = db.demonTrainers or {} -- [npc name] = zone: the Demon Trainers met
    db.trainer = db.trainer or {}       -- [CLASS] = { ["Spell:rank"] = { level, cost, at } }: a trainer's window, over the built-in table (Class.lua)
    db.weaponMasters = db.weaponMasters or {} -- [npc name] = { [weapon skill] = true }: what each Weapon Master was seen to teach

    ns.db = db
    ns.cdb = { options = {}, learned = {}, pets = {}, seenFamilies = {}, trained = {} } -- a stand-in until bindProfile, at PLAYER_LOGIN
end

function ns:GetOption(key)
    local options = ns.cdb and ns.cdb.options
    local value = options and options[key]
    if value == nil then
        return OPTION_DEFAULTS[key]
    end
    return value
end

function ns:SetOption(key, value)
    ns.cdb.options[key] = value
    ns:Fire("OPTION_CHANGED", key, value)
end

------------------------------------------------------------------------
-- Slash commands: modules register their own sub-commands; '/aktr' alone opens the window ('/aht' is the old spelling)
------------------------------------------------------------------------
local commands, commandOrder = {}, {}

function ns:RegisterCommand(name, help, fn)
    commands[name] = { help = help, fn = fn }
    commandOrder[#commandOrder + 1] = name
end

SLASH_AKFOREVERTRAINING1 = "/aktr"
SLASH_AKFOREVERTRAINING2 = "/akforevertraining"
SLASH_AKFOREVERTRAINING3 = "/abt"
SLASH_AKFOREVERTRAINING4 = "/aht"
SLASH_AKFOREVERTRAINING5 = "/training"
SlashCmdList["AKFOREVERTRAINING"] = function(message)
    local name, rest = string.match(message or "", "^%s*(%S*)%s*(.-)%s*$")
    local command = commands[string.lower(name or "")]
    if command then
        ns.SafeCall(command.fn, rest or "")
        return
    end
    if (name or "") == "" and ns.Window then
        ns.SafeCall(ns.Window.Toggle, ns.Window)
        return
    end
    ns:Print("v" .. ns.version .. " commands:")
    for _, commandName in ipairs(commandOrder) do
        print("   |cffffd100/aktr " .. commandName .. "|r - " .. commands[commandName].help)
    end
end

------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------
ns:On("ADDON_LOADED", function(_, addonName)
    if addonName ~= ADDON_NAME then
        return
    end
    initDB()
end)

-- the class decides which half of the table is yours: a hunter's beasts, or a warlock's demons
local function readClass()
    local class
    if UnitClass then
        local name, token = UnitClass("player")
        class = readable(token)
        ns.className = readable(name)
    end
    ns.class = class or "HUNTER"
end

ns:On("PLAYER_LOGIN", function()
    bindProfile()
    readClass()
    ns:Log("login", {
        class = ns.class,
        version = ns.version,
        character = ns.characterKey,
        loads = ns.db and ns.db.loads,
        savedState = ns.savedStateSource,
    })
    ns:Fire("LOGIN")
end)
