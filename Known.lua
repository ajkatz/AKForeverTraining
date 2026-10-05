-- Known: what the game says you have - read, never written.
--
-- WHAT YOU HAVE LEARNED. The client keeps no list an addon can ask for; it shows one in Beast Training (a
-- trainer window of the Pet kind), where every rank you have learned is a service: "available" for the pet
-- at your side, "unavailable" (its level or your points are short) or "used" (it has it). So while that
-- window is open the services are read - name, rank, cost in training points - and kept per character
-- (cdb.learned). Until the first time, the addon can only say "open Beast Training once".
--
-- YOUR PET. Its spellbook (the Pet spell bank) names what it knows, rank by rank; the stable's list gives
-- the same for every pet you own (petAbilities, spell ids). What a pet knows the first time it is seen is
-- what the beast knew when it was tamed - that is written to db.beasts, account-wide, and is how the data
-- table grows and corrects itself: "No known training source" ends the day you tame one.
local _, ns = ...

local Known = {}
ns.Known = Known

local Lookup = ns.Lookup

Known.counts = { trainerReads = 0, petReads = 0, stableReads = 0 }
Known.lastTrainer = nil -- the last Beast Training read, for the report: { at, services = { {name, rank, type, cost, level} } }
Known.pet = nil         -- the pet at your side: { name, family, level, id, knows = { [ability] = { [rank] = true } } }

local function now()
    return type(time) == "function" and time() or 0
end

local function readableNumber(value)
    if type(value) ~= "number" or ns.IsSecret(value) then
        return nil
    end
    return value
end

-- "Rank 3" -> 3; "" -> 1 (an ability with one rank has no rank text)
local function rankOf(subText)
    local text = ns.ReadableString(subText)
    if not text then
        return 1
    end
    return tonumber(string.match(text, "(%d+)")) or 1
end

-- the creature id out of a unit GUID: "Creature-0-1465-0-2105-6749-0000F1A3B5" and "Pet-0-...-<id>-..." carry it fifth
local function creatureId(guid)
    local text = ns.ReadableString(guid)
    if not text then
        return nil
    end
    local kind, id = string.match(text, "^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if kind == "Creature" or kind == "Pet" or kind == "Vehicle" then
        return tonumber(id)
    end
    return nil
end
Known.CreatureId = creatureId

------------------------------------------------------------------------
-- Beast Training
------------------------------------------------------------------------
local function atPetTrainer()
    local kind = ns.Readable(C_Trainer and C_Trainer.GetTrainerType)
    local pet = Enum and Enum.TrainerType and Enum.TrainerType.Pet
    return kind ~= nil and pet ~= nil and kind[1] == pet
end

function Known:ReadTrainer()
    if not atPetTrainer() then
        return false
    end
    local count = ns.Readable(GetNumTrainerServices)
    count = count and readableNumber(count[1]) or 0
    local services = {}
    local learned = ns.cdb.learned
    for index = 1, count do
        local info = ns.Readable(GetTrainerServiceInfo, index)
        local name = info and ns.ReadableString(info[1])
        if name then
            local serviceType = ns.ReadableString(info[2])
            local rank = rankOf(info[5])
            local cost = ns.Readable(GetTrainerServiceCost, index)
            cost = cost and readableNumber(cost[1]) or nil
            local level = readableNumber(info[4])
            learned[name] = learned[name] or {}
            local entry = learned[name][rank] or {}
            entry.cost, entry.level, entry.status, entry.at = cost, level, serviceType, now()
            learned[name][rank] = entry
            services[#services + 1] = { name = name, rank = rank, type = serviceType, cost = cost, level = level }
        end
    end
    local points = ns.Readable(C_PetInfo and C_PetInfo.GetPetTrainingPoints)
    if points and readableNumber(points[1]) then
        ns.cdb.points = { total = points[1], used = readableNumber(points[2]) or 0, at = now() }
    end
    ns.cdb.trainerAt = now()
    Known.counts.trainerReads = Known.counts.trainerReads + 1
    Known.lastTrainer = { at = ns.cdb.trainerAt, services = services }
    ns:Log("trainer", { services = #services })
    ns:Fire("KNOWN_CHANGED")
    return true
end

------------------------------------------------------------------------
-- The pet at your side, and the pets in the stable
------------------------------------------------------------------------
-- what a pet knows, from its spellbook: { [ability] = { [rank] = true } }, or nil without a pet
local function readPetSpellbook()
    local has = ns.Readable(C_SpellBook and C_SpellBook.HasPetSpells)
    local count = has and readableNumber(has[1])
    if not count or count == 0 then
        return nil
    end
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet
    if bank == nil then
        return nil
    end
    local knows = {}
    for index = 1, count do
        local info = ns.Readable(C_SpellBook.GetSpellBookItemInfo, index, bank)
        local item = info and info[1]
        if type(item) == "table" and not ns.IsSecret(item) then
            local name = ns.ReadableString(item.name)
            if name and Lookup.Ability(name) then
                local rank = rankOf(item.subName)
                knows[name] = knows[name] or {}
                knows[name][rank] = true
            end
        end
    end
    return knows
end

-- a pet's abilities as the stable lists them: spell ids -> { [ability] = { [rank] = true } }
local function knowsFromSpellIds(ids)
    local knows = {}
    for _, id in ipairs(type(ids) == "table" and ids or {}) do
        if type(id) == "number" and not ns.IsSecret(id) then
            local name = ns.Readable(C_Spell and C_Spell.GetSpellName, id)
            name = name and ns.ReadableString(name[1])
            if name and Lookup.Ability(name) then
                local sub = ns.Readable(C_Spell and C_Spell.GetSpellSubtext, id)
                local rank = rankOf(sub and sub[1])
                knows[name] = knows[name] or {}
                knows[name][rank] = true
            end
        end
    end
    return knows
end

-- the first sight of a pet is what the beast knew when it was tamed: written to db.beasts, account-wide
local function learnBeast(name, family, level, id, knows)
    if not name or not knows or not next(knows) then
        return
    end
    local beasts = ns.db.beasts
    local known = Lookup.Beast(name)
    local entry = beasts[name]
    if not entry then
        entry = { family = family, level = level, id = id, knows = {}, first = now() }
        if known then
            entry.listed = true
        else
            local zone = ns.Readable(GetZoneText)
            entry.zone = zone and ns.ReadableString(zone[1]) or nil
        end
        beasts[name] = entry
    end
    local added = 0
    for ability, ranks in pairs(knows) do
        entry.knows[ability] = entry.knows[ability] or {}
        for rank in pairs(ranks) do
            if not entry.knows[ability][rank] then
                entry.knows[ability][rank] = true
                added = added + 1
            end
        end
    end
    if added > 0 then
        ns:Log("beast", { name = name, family = family, added = added })
    end
end

local function describePet(unit)
    local name = ns.Readable(UnitName, unit)
    name = name and ns.ReadableString(name[1])
    if not name then
        return nil
    end
    local family = ns.Readable(UnitCreatureFamily, unit)
    local level = ns.Readable(UnitLevel, unit)
    local guid = ns.Readable(UnitGUID, unit)
    return {
        name = name,
        family = family and ns.ReadableString(family[1]) or nil,
        level = level and readableNumber(level[1]) or nil,
        id = creatureId(guid and guid[1]),
    }
end

function Known:ReadPet()
    local exists = ns.Readable(UnitExists, "pet")
    if not exists or exists[1] ~= true then
        Known.pet = nil
        ns:Fire("KNOWN_CHANGED")
        return nil
    end
    local pet = describePet("pet")
    if not pet then
        return nil
    end
    pet.knows = readPetSpellbook() or {}
    Known.pet = pet
    Known.counts.petReads = Known.counts.petReads + 1
    local pets = ns.cdb.pets
    local first = pets[pet.name] == nil
    pets[pet.name] = { family = pet.family, level = pet.level, id = pet.id, knows = pet.knows, seen = now(), firstKnows = first and pet.knows or (pets[pet.name] and pets[pet.name].firstKnows) }
    if first then
        -- a pet seen for the first time on this character: what it knows, it knew as a beast
        learnBeast(pet.name, pet.family, pet.level, pet.id, pet.knows)
    end
    ns:Fire("KNOWN_CHANGED")
    return pet
end

function Known:ReadStable()
    local lists = {}
    for _, getter in ipairs({ C_StableInfo and C_StableInfo.GetActivePetList, C_StableInfo and C_StableInfo.GetStabledPetList }) do
        local result = ns.Readable(getter)
        if result and type(result[1]) == "table" then
            lists[#lists + 1] = result[1]
        end
    end
    if #lists == 0 then
        return 0
    end
    local pets, read = ns.cdb.pets, 0
    for _, list in ipairs(lists) do
        for _, info in ipairs(list) do
            if type(info) == "table" and not ns.IsSecret(info) then
                local name = ns.ReadableString(info.name)
                if name then
                    local knows = knowsFromSpellIds(info.petAbilities)
                    local first = pets[name] == nil
                    pets[name] = { family = ns.ReadableString(info.familyName), level = readableNumber(info.level), knows = knows, seen = now(), stabled = true, firstKnows = first and knows or (pets[name] and pets[name].firstKnows) }
                    if first then
                        learnBeast(name, pets[name].family, pets[name].level, nil, knows)
                    end
                    read = read + 1
                end
            end
        end
    end
    Known.counts.stableReads = Known.counts.stableReads + 1
    ns:Log("stable", { pets = read })
    ns:Fire("KNOWN_CHANGED")
    return read
end

------------------------------------------------------------------------
-- The answers the window wants
------------------------------------------------------------------------
-- have you learned this rank? (Beast Training listed it)
function Known:Learned(ability, rank)
    local learned = ns.cdb and ns.cdb.learned and ns.cdb.learned[ability]
    return learned ~= nil and learned[rank] ~= nil
end

-- the highest rank you have learned, or 0
function Known:HighestLearned(ability)
    local highest = 0
    for rank in pairs(ns.cdb and ns.cdb.learned and ns.cdb.learned[ability] or {}) do
        if rank > highest then
            highest = rank
        end
    end
    return highest
end

function Known:PetHas(ability, rank)
    local pet = Known.pet
    return pet ~= nil and pet.knows[ability] ~= nil and pet.knows[ability][rank] == true
end

-- "known" (learned), "pet" (your pet has it, not yet learned by you), "trainer" (the pet trainer sells it),
-- "nobody" (no beast known to teach it), "open" (you have never opened Beast Training: unknown) or "missing"
function Known:Status(ability, rank)
    local r, a = Lookup.Rank(ability, rank)
    local name = a and a.name or ability
    if Known:Learned(name, rank) then
        return "known"
    end
    if Known:PetHas(name, rank) then
        return "pet"
    end
    if not Known:EverRead() then
        return "open"
    end
    if r and r.trainer then
        return "trainer"
    end
    if r and (r.unknown or #(r.beasts or {}) == 0) then
        return "nobody"
    end
    return "missing"
end

function Known:EverRead()
    return ns.cdb ~= nil and ns.cdb.trainerAt ~= nil
end

function Known:Points()
    local points = ns.cdb and ns.cdb.points
    if type(points) ~= "table" then
        return nil
    end
    return points.total, points.used
end

function Known:PlayerLevel()
    local level = ns.Readable(UnitLevel, "player")
    return level and readableNumber(level[1]) or nil
end

-- the target, if it is a beast: { name, family, level, id, beast = <data entry or nil> }
function Known:Target()
    local exists = ns.Readable(UnitExists, "target")
    if not exists or exists[1] ~= true then
        return nil
    end
    local target = describePet("target")
    if not target then
        return nil
    end
    local kind = ns.Readable(UnitCreatureType, "target")
    target.creatureType = kind and ns.ReadableString(kind[1]) or nil
    target.beast = Lookup.BeastById(target.id) or Lookup.Beast(target.name)
    return target
end

function Known:Describe()
    local learned = {}
    for ability, ranks in pairs(ns.cdb and ns.cdb.learned or {}) do
        local list = {}
        for rank in pairs(ranks) do
            list[#list + 1] = rank
        end
        table.sort(list)
        learned[ability] = list
    end
    local beastsLearned = 0
    for _ in pairs(ns.db and ns.db.beasts or {}) do
        beastsLearned = beastsLearned + 1
    end
    return {
        counts = Known.counts, learned = learned, trainerAt = ns.cdb and ns.cdb.trainerAt, points = ns.cdb and ns.cdb.points,
        pet = Known.pet, pets = ns.cdb and ns.cdb.pets, beastsLearned = beastsLearned, lastTrainer = Known.lastTrainer,
    }
end

------------------------------------------------------------------------
-- When to read
------------------------------------------------------------------------
ns:Listen("LOGIN", function()
    Known:ReadPet()
end)
for _, event in ipairs({ "TRAINER_SHOW", "TRAINER_UPDATE" }) do
    ns:On(event, function()
        Known:ReadTrainer()
    end)
end
ns:On("UNIT_PET", function(_, unit)
    if ns.IsSecret(unit) or unit == "player" then
        Known:ReadPet()
    end
end)
for _, event in ipairs({ "SPELLS_CHANGED", "PET_UI_UPDATE", "PLAYER_ENTERING_WORLD" }) do
    ns:On(event, function()
        Known:ReadPet()
    end)
end
for _, event in ipairs({ "PET_STABLE_SHOW", "PET_STABLE_UPDATE" }) do
    ns:On(event, function()
        Known:ReadStable()
    end)
end
ns:On("PLAYER_TARGET_CHANGED", function()
    ns:Fire("TARGET_CHANGED")
end)
