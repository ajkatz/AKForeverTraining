-- Lookup: the indexes over Data.lua, and what the game itself has taught (db.beasts) folded in.
--
-- Two kinds of knowledge about a beast: what the data says it knows (Petopia's per-rank lists and
-- ForeverChanges' table), and what a pet of that name knew the moment it was tamed (Known.lua writes that
-- to db.beasts). Lookup.Knows(beast) answers with both.
local _, ns = ...

local Data = ns.Data
local Lookup = {}
ns.Lookup = Lookup

Lookup.byName = {}      -- [ability name] = ability (the hunter's and the warlock's alike)
Lookup.byKey = {}       -- [ability key] = ability
Lookup.families = {}    -- [family] = { ability names: the family's own first, then every family's }
Lookup.familyList = {}  -- the beast families, sorted
Lookup.beastsLower = {} -- [lower-cased beast name] = beast
Lookup.beastsById = {}  -- [creature id] = beast
Lookup.everyFamily = {} -- the abilities every beast family learns (Growl, Cower, Great Stamina, Natural Armor, the resistances)
Lookup.demonFamilies = {} -- [demon] = { ability names }
Lookup.grimoireItems = {} -- [grimoire item id] = { ability, rank }

------------------------------------------------------------------------
-- Build the indexes once
------------------------------------------------------------------------
local function build()
    local families = {}
    for _, ability in ipairs(Data.abilities) do
        ability.class = "HUNTER"
        Lookup.byName[ability.name] = ability
        Lookup.byKey[ability.key] = ability
        if ability.all then
            Lookup.everyFamily[#Lookup.everyFamily + 1] = ability.name
        else
            for _, family in ipairs(ability.families) do
                families[family] = families[family] or {}
                table.insert(families[family], ability.name)
            end
        end
    end
    for _, ability in ipairs(Data.demons or {}) do
        Lookup.byName[ability.name] = ability
        Lookup.byKey[ability.key] = ability
        for _, family in ipairs(ability.families) do
            Lookup.demonFamilies[family] = Lookup.demonFamilies[family] or {}
            table.insert(Lookup.demonFamilies[family], ability.name)
        end
        for _, r in ipairs(ability.ranks) do
            if r.item then
                Lookup.grimoireItems[r.item] = { ability = ability, rank = r.rank }
            end
        end
    end
    for _, list in pairs(Lookup.demonFamilies) do
        table.sort(list)
    end
    for _, beast in pairs(Data.beasts) do
        families[beast.family] = families[beast.family] or {}
    end
    for family, list in pairs(families) do
        table.sort(list)
        for _, name in ipairs(Lookup.everyFamily) do
            list[#list + 1] = name
        end
        Lookup.families[family] = list
        Lookup.familyList[#Lookup.familyList + 1] = family
    end
    table.sort(Lookup.familyList)

    for name, beast in pairs(Data.beasts) do
        beast.name = name
        Lookup.beastsLower[string.lower(name)] = beast
        if beast.id then
            Lookup.beastsById[beast.id] = beast
        end
    end
    -- the beasts of Petopia's per-rank lists that the beast table does not have (a Stranglethorn Tiger),
    -- and every rank a listed beast teaches, folded into its `knows`
    for _, ability in ipairs(Data.abilities) do
        for _, rank in ipairs(ability.ranks) do
            for _, entry in ipairs(rank.beasts or {}) do
                local name, family, lo, hi, zone = entry[1], entry[2], entry[3], entry[4], entry[5]
                local beast = Lookup.beastsLower[string.lower(name)]
                if not beast then
                    beast = { name = name, family = family, min = lo, max = hi, zones = zone, knows = {}, listed = true }
                    Data.beasts[name] = beast
                    Lookup.beastsLower[string.lower(name)] = beast
                end
                local has = false
                for _, known in ipairs(beast.knows) do
                    if known[1] == ability.name and known[2] == rank.rank then
                        has = true
                        break
                    end
                end
                if not has then
                    beast.knows[#beast.knows + 1] = { ability.name, rank.rank }
                end
            end
        end
    end
end

build()

------------------------------------------------------------------------
-- Questions
------------------------------------------------------------------------
function Lookup.Ability(name)
    return Lookup.byName[name] or Lookup.byKey[string.lower(string.gsub(tostring(name), "[^%a]", ""))]
end

function Lookup.Rank(ability, rank)
    ability = type(ability) == "table" and ability or Lookup.Ability(ability)
    if not ability then
        return nil
    end
    for _, r in ipairs(ability.ranks) do
        if r.rank == rank then
            return r, ability
        end
    end
    return nil
end

local function lowestFirst(a, b)
    if a.min ~= b.min then
        return a.min < b.min
    end
    return a.name < b.name
end

-- the beasts that teach a rank, lowest level first; each { name, family, min, max, zone }. The data's
-- beasts, and the ones a tame of yours showed to know it (db.beasts, account-wide): those say `learned`.
function Lookup.Teachers(ability, rank)
    local r, a = Lookup.Rank(ability, rank)
    local list, listed = {}, {}
    for _, entry in ipairs(r and r.beasts or {}) do
        list[#list + 1] = { name = entry[1], family = entry[2], min = entry[3], max = entry[4], zone = entry[5] }
        listed[string.lower(entry[1])] = true
    end
    local taught = r and not r.trainer and ns.db and ns.db.beasts
    for name, entry in pairs(type(taught) == "table" and taught or {}) do
        local ranks = type(name) == "string" and type(entry) == "table" and type(entry.knows) == "table" and entry.knows[a.name]
        if type(ranks) == "table" and ranks[rank] and not listed[string.lower(name)] then
            local beast = Lookup.Beast(name)
            local level = type(entry.level) == "number" and entry.level or nil
            list[#list + 1] = {
                name = name, family = (beast and beast.family) or (type(entry.family) == "string" and entry.family) or "?",
                min = (beast and beast.min) or level or r.level, max = (beast and beast.max) or level or r.level,
                zone = (beast and beast.zones) or (type(entry.zone) == "string" and entry.zone) or "", learned = true,
            }
        end
    end
    table.sort(list, lowestFirst)
    return list
end

-- For a rank nobody is known to teach: the beasts worth a try. A beast that knows an ability knows the rank
-- of its own level - in the data of 2026-11-17, 6 teachers of 200 sit outside "the rank's level up to the
-- next rank's", and about half of a family's beasts inside it teach the rank. So: the beasts of the
-- ability's families whose lowest level is in that band and that are not known to teach another rank of
-- it; lowest level first, each { name, family, min, max, zone }. Empty for a rank that has a teacher, for
-- the pet trainer's ranks and for the abilities every family learns.
function Lookup.Candidates(ability, rank)
    local r, a = Lookup.Rank(ability, rank)
    local list = {}
    if not r or r.trainer or a.all or a.class == "WARLOCK" or #Lookup.Teachers(a, rank) > 0 then
        return list
    end
    local upTo
    for _, other in ipairs(a.ranks) do
        if other.level > r.level and (not upTo or other.level < upTo) then
            upTo = other.level
        end
    end
    local families = {}
    for _, family in ipairs(a.families) do
        families[family] = true
    end
    for name, beast in pairs(Data.beasts) do
        if families[beast.family] and beast.min >= r.level and (not upTo or beast.min < upTo) then
            local other = false
            for _, known in ipairs(beast.knows or {}) do
                other = other or known[1] == a.name
            end
            if not other then
                list[#list + 1] = { name = name, family = beast.family, min = beast.min, max = beast.max, zone = beast.zones or "" }
            end
        end
    end
    table.sort(list, lowestFirst)
    return list
end

function Lookup.Beast(name)
    if type(name) ~= "string" then
        return nil
    end
    return Lookup.beastsLower[string.lower(name)]
end

function Lookup.BeastById(id)
    return id and Lookup.beastsById[id] or nil
end

-- the family a text names ("cat", "Birds of prey", "wind serpent", "imp"), or nil
function Lookup.Family(text)
    if type(text) ~= "string" or text == "" then
        return nil
    end
    local wanted = string.lower(string.gsub(text, "[^%a]", ""))
    local function try(list)
        for _, family in ipairs(list) do
            local plain = string.lower(string.gsub(family, "[^%a]", ""))
            if plain == wanted or plain .. "s" == wanted or plain .. "es" == wanted or (plain == "wolf" and wanted == "wolves") or (plain == "birdofprey" and wanted == "birdsofprey") then
                return family
            end
        end
        return nil
    end
    return try(Lookup.familyList) or try(Data.demonFamilies or {})
end

-- what a family - a beast's or a demon's - can learn
function Lookup.FamilyAbilities(family)
    return Lookup.families[family] or Lookup.demonFamilies[family]
end

-- the beasts whose name contains the text, lowest level first (at most `limit`)
function Lookup.FindBeasts(text, limit)
    local list = {}
    if type(text) ~= "string" or text == "" then
        return list
    end
    local wanted = string.lower(text)
    for lower, beast in pairs(Lookup.beastsLower) do
        if string.find(lower, wanted, 1, true) then
            list[#list + 1] = beast
        end
    end
    table.sort(list, function(a, b)
        if a.min ~= b.min then
            return a.min < b.min
        end
        return a.name < b.name
    end)
    while limit and #list > limit do
        table.remove(list)
    end
    return list
end

-- what a beast knows: the data's ranks and what a tamed one showed, as a sorted list of { ability, rank, learned = true|nil }
function Lookup.Knows(beast)
    local list, seen = {}, {}
    for _, known in ipairs(beast and beast.knows or {}) do
        local key = known[1] .. ":" .. known[2]
        if not seen[key] then
            seen[key] = true
            list[#list + 1] = { ability = known[1], rank = known[2] }
        end
    end
    local taught = beast and ns.db and ns.db.beasts and ns.db.beasts[beast.name]
    for ability, ranks in pairs(taught and taught.knows or {}) do
        for rank in pairs(ranks) do
            local key = ability .. ":" .. rank
            if not seen[key] then
                seen[key] = true
                list[#list + 1] = { ability = ability, rank = rank, learned = true }
            end
        end
    end
    table.sort(list, function(a, b)
        if a.ability ~= b.ability then
            return a.ability < b.ability
        end
        return a.rank < b.rank
    end)
    return list
end

-- the beasts the game itself taught about that the data does not list, as beasts
function Lookup.LearnedBeasts()
    local list = {}
    for name, entry in pairs(ns.db and ns.db.beasts or {}) do
        if not Lookup.Beast(name) then
            local knows = {}
            for ability, ranks in pairs(entry.knows or {}) do
                for rank in pairs(ranks) do
                    knows[#knows + 1] = { ability, rank }
                end
            end
            list[#list + 1] = { name = name, family = entry.family, min = entry.level, max = entry.level, zones = entry.zone or "", knows = knows, id = entry.id, learned = true }
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

------------------------------------------------------------------------
-- Icons: an ability's, as the client showed it (db.icons) or as the data names it; a family's, as the
-- stable draws them. IconText makes the inline texture a FontString can carry.
------------------------------------------------------------------------
function Lookup.Icon(ability)
    local a = type(ability) == "table" and ability or Lookup.Ability(ability)
    local name = a and a.name or ability
    local seen = ns.db and ns.db.icons and ns.db.icons[name]
    if seen then
        return seen
    end
    if a and a.icon and a.icon ~= "" then
        return "Interface\\Icons\\" .. a.icon
    end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

function Lookup.FamilyIcon(family)
    local icon = family and (Data.familyIcons[family] or (Data.demonIcons and Data.demonIcons[family]))
    return icon and ("Interface\\Icons\\" .. icon) or nil
end

-- the abilities of one class, in the data's order
function Lookup.AbilitiesOf(class)
    if class == "WARLOCK" then
        return Data.demons or {}
    end
    return Data.abilities
end

function Lookup.IsDemon(family)
    return Lookup.demonFamilies[family] ~= nil
end

-- a grimoire by its item id (Forever's, from the item database) or its name "Grimoire of Firebolt (Rank 3)"
-- -> the ability and the rank; nil for anything else
function Lookup.Grimoire(itemName, itemID)
    local known = type(itemID) == "number" and Lookup.grimoireItems[itemID]
    if known then
        return known.ability, known.rank
    end
    if type(itemName) ~= "string" then
        return nil
    end
    local name, rank = string.match(itemName, "^Grimoire of (.-)%s*%(Rank (%d+)%)%s*$")
    if not name then
        name = string.match(itemName, "^Grimoire of (.-)%s*$")
    end
    local ability = name and Lookup.byName[name]
    if ability and ability.class == "WARLOCK" then
        return ability, tonumber(rank) or 1
    end
    -- spelled some other way ("Firebolt (Rank 2) Grimoire", a colour code around it): a demon ability's
    -- name inside the text, with a rank in brackets if there is one
    local lower = string.lower(itemName)
    for _, demonAbility in ipairs(Data.demons or {}) do
        local at = string.find(lower, string.lower(demonAbility.name), 1, true)
        if at then
            local after = string.sub(itemName, at + #demonAbility.name)
            local r = string.match(after, "^%s*%(Rank (%d+)%)") or string.match(after, "^%s*(%d+)")
            return demonAbility, tonumber(r) or 1
        end
    end
    return nil
end

function Lookup.IconText(icon, size)
    if not icon then
        return ""
    end
    size = size or 16
    return "|T" .. tostring(icon) .. ":" .. size .. ":" .. size .. ":0:0:64:64:4:60:4:60|t "
end

-- the icons of a list of families in a row
function Lookup.FamilyIcons(families, size)
    local parts = {}
    for _, family in ipairs(families or {}) do
        parts[#parts + 1] = Lookup.IconText(Lookup.FamilyIcon(family), size or 14)
    end
    return table.concat(parts)
end

function Lookup.Counts()
    local abilities, ranks, teaching, beasts = #Data.abilities, 0, 0, 0
    for _, ability in ipairs(Data.abilities) do
        for _, r in ipairs(ability.ranks) do
            ranks = ranks + 1
            teaching = teaching + #(r.beasts or {})
        end
    end
    for _ in pairs(Data.beasts) do
        beasts = beasts + 1
    end
    return { abilities = abilities, ranks = ranks, teaching = teaching, beasts = beasts, families = #Lookup.familyList }
end
