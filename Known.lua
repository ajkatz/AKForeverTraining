-- Known: what the game says you have - read, never written.
--
-- WHAT YOU HAVE LEARNED. The client keeps no list an addon can ask for; it shows one in Beast Training (a
-- trainer window of the Pet kind), where every rank you have learned is a service: "available" for the pet
-- at your side, "unavailable" (its level or your points are short) or "used" (it has it). So while that
-- window is open the services are read - name, rank, cost in training points - and kept per character
-- (cdb.learned). MEASURED 2026-10-04: the list holds only what the pet AT YOUR SIDE can learn - a raptor's
-- Beast Training never names Lightning Breath - so the families whose lists have been seen are kept too
-- (cdb.seenFamilies), and a rank of a family never seen is "unseen", not "not learned". The chat's "You have
-- learned a new ability" line is the other source.
--
-- YOUR PET. Its spellbook (the Pet spell bank) names what it knows, rank by rank; the stable's list gives
-- the same for every pet you own (petAbilities, spell ids). A pet first seen more than a minute after the
-- addon's first login on the character was tamed with the addon running, and what it knows at that first
-- sight is what the beast knew - that is written to db.beasts, account-wide, and is how the data table grows
-- and corrects itself. Pets from before the addon may carry taught ranks and teach nothing.
local _, ns = ...

local Known = {}
ns.Known = Known

local Lookup = ns.Lookup

local FRESH_AFTER = 60 -- seconds after the character's first login before a new pet counts as freshly tamed

Known.counts = { trainerReads = 0, emptyTrainerReads = 0, petReads = 0, stableReads = 0, chatLearned = 0, heard = 0, heardSecret = 0, merchantReads = 0 }
Known.lastMerchant = nil   -- the last merchant window read: { vendor, grimoires, items }
Known.atDemonTrainer = false
Known.lastTrainer = nil -- the last Beast Training read, for the report: { at, family, services = { {name, rank, type, cost, level} } }
Known.pet = nil         -- the pet at your side: { name, family, level, id, knows = { [ability] = { [rank] = true } } }
Known.pendingSpellText = false
Known.pendingLearn = {} -- [spell id] = true: "you have learned" said a spell whose rank text the client had not loaded yet

local function now()
    return type(time) == "function" and time() or 0
end

local function readableNumber(value)
    if type(value) ~= "number" or ns.IsSecret(value) then
        return nil
    end
    return value
end

-- "Rank 3" -> 3; nothing -> nil
local function rankIn(subText)
    local text = ns.ReadableString(subText)
    if not text then
        return nil
    end
    return tonumber(string.match(text, "(%d+)"))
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

-- a texture the client showed for an ability is remembered: it is the icon the window uses
local function recordIcon(name, texture)
    if ns.IsSecret(texture) or (type(texture) ~= "string" and type(texture) ~= "number") or texture == "" or texture == 0 then
        return
    end
    if ns.db and ns.db.icons and ns.db.icons[name] ~= texture then
        ns.db.icons[name] = texture
    end
end

local function describeUnit(unit)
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

------------------------------------------------------------------------
-- Beast Training
------------------------------------------------------------------------
local function atPetTrainer()
    local kind = ns.Readable(C_Trainer and C_Trainer.GetTrainerType)
    local pet = Enum and Enum.TrainerType and Enum.TrainerType.Pet
    return kind ~= nil and pet ~= nil and kind[1] == pet
end
Known.AtPetTrainer = atPetTrainer

local function markLearned(name, rank, entry)
    local learned = ns.cdb.learned
    learned[name] = learned[name] or {}
    local existing = learned[name][rank] or {}
    for field, value in pairs(entry) do
        existing[field] = value
    end
    existing.at = now()
    learned[name][rank] = existing
end

function Known:ReadTrainer()
    if not atPetTrainer() then
        return false
    end
    local count = ns.Readable(GetNumTrainerServices)
    count = count and readableNumber(count[1]) or 0
    if count == 0 then
        Known.counts.emptyTrainerReads = Known.counts.emptyTrainerReads + 1 -- the window before its list arrived
        return false
    end
    local services = {}
    for index = 1, count do
        local info = ns.Readable(GetTrainerServiceInfo, index)
        local name = info and ns.ReadableString(info[1])
        if name then
            local serviceType = ns.ReadableString(info[2])
            local rank = rankIn(info[5]) or 1
            local cost = ns.Readable(GetTrainerServiceCost, index)
            cost = cost and readableNumber(cost[1]) or nil
            local level = readableNumber(info[4])
            markLearned(name, rank, { cost = cost, level = level, status = serviceType, source = "trainer" })
            recordIcon(name, info[3])
            services[#services + 1] = { name = name, rank = rank, type = serviceType, cost = cost, level = level }
        end
    end
    local points = ns.Readable(C_PetInfo and C_PetInfo.GetPetTrainingPoints)
    if points and readableNumber(points[1]) then
        ns.cdb.points = { total = points[1], used = readableNumber(points[2]) or 0, at = now() }
    end
    local pet = describeUnit("pet")
    local family = pet and pet.family or nil
    ns.cdb.trainerAt = now()
    if family then
        ns.cdb.seenFamilies[family] = ns.cdb.trainerAt
    end
    Known.counts.trainerReads = Known.counts.trainerReads + 1
    Known.lastTrainer = { at = ns.cdb.trainerAt, family = family, services = services }
    ns:Log("trainer", { services = #services, family = family })
    ns:Fire("KNOWN_CHANGED")
    return true
end

------------------------------------------------------------------------
-- The pet at your side, and the pets in the stable
------------------------------------------------------------------------
-- every pet ability spell seen with its rank is remembered by its id: a link in chat then names its rank at once
local function rememberSpellRank(spellID, name, rank)
    if type(spellID) == "number" and not ns.IsSecret(spellID) and name and rank and ns.db and ns.db.spellRanks then
        local known = ns.db.spellRanks[spellID]
        if not known or known.rank ~= rank then
            ns.db.spellRanks[spellID] = { name = name, rank = rank }
        end
    end
end

local function askForSpellText(spellID)
    if C_Spell and type(C_Spell.RequestLoadSpellData) == "function" then
        pcall(C_Spell.RequestLoadSpellData, spellID)
    end
end

-- the rank of a spellbook item: its rank text, or the spell's subtext; nothing when the client has not
-- loaded the spell's text yet (then the data is asked for, and the pet read again when it arrives)
local function rankOfSpell(subName, spellID, ability)
    local rank = rankIn(subName)
    if rank then
        rememberSpellRank(spellID, ability and ability.name, rank)
        return rank
    end
    if type(spellID) == "number" and not ns.IsSecret(spellID) then
        local known = ns.db and ns.db.spellRanks and ns.db.spellRanks[spellID]
        if known and known.rank then
            return known.rank
        end
        local sub = ns.Readable(C_Spell and C_Spell.GetSpellSubtext, spellID)
        rank = rankIn(sub and sub[1])
        if rank then
            rememberSpellRank(spellID, ability and ability.name, rank)
            return rank
        end
        if ability and #ability.ranks > 1 then
            askForSpellText(spellID)
            Known.pendingSpellText = true
            return nil
        end
    end
    return 1 -- an ability with one rank, or nothing better to go by
end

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
            local ability = name and Lookup.Ability(name)
            if ability then
                local rank = rankOfSpell(item.subName, item.spellID, ability)
                if rank then
                    knows[ability.name] = knows[ability.name] or {}
                    knows[ability.name][rank] = true
                end
                recordIcon(ability.name, item.iconID)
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
            local ability = name and Lookup.Ability(name)
            if ability then
                local rank = rankOfSpell(nil, id, ability)
                if rank then
                    knows[ability.name] = knows[ability.name] or {}
                    knows[ability.name][rank] = true
                end
                local texture = ns.Readable(C_Spell and C_Spell.GetSpellTexture, id)
                recordIcon(ability.name, texture and texture[1])
            end
        end
    end
    return knows
end

-- a pet first seen well after the character's first login was tamed with the addon running: what it knows
-- at that first sight, the beast knew. The pet trainer's abilities are never a beast's own.
local function freshlyTamed()
    local first = ns.cdb and ns.cdb.firstLogin
    return type(first) == "number" and now() - first > FRESH_AFTER
end

local function learnBeast(name, family, level, id, knows)
    if not name or not knows then
        return
    end
    local innate, any = {}, false
    for ability, ranks in pairs(knows) do
        for rank in pairs(ranks) do
            local r = Lookup.Rank(ability, rank)
            if not (r and r.trainer) then
                innate[ability] = innate[ability] or {}
                innate[ability][rank] = true
                any = true
            end
        end
    end
    if not any then
        return
    end
    local beasts = ns.db.beasts
    local entry = beasts[name]
    if not entry then
        entry = { family = family, level = level, id = id, knows = {}, first = now() }
        if Lookup.Beast(name) then
            entry.listed = true
        else
            local zone = ns.Readable(GetZoneText)
            entry.zone = zone and ns.ReadableString(zone[1]) or nil
        end
        beasts[name] = entry
    end
    local added = 0
    for ability, ranks in pairs(innate) do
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

function Known:ReadPet()
    local exists = ns.Readable(UnitExists, "pet")
    if not exists or exists[1] ~= true then
        Known.pet = nil
        ns:Fire("KNOWN_CHANGED")
        return nil
    end
    local pet = describeUnit("pet")
    if not pet then
        return nil
    end
    Known.pendingSpellText = false
    pet.knows = readPetSpellbook() or {}
    Known.pet = pet
    Known.counts.petReads = Known.counts.petReads + 1
    if pet.name == (UNKNOWNOBJECT or "Unknown") then
        -- the client has not fetched the name yet (a demon just summoned): the pet is live, but it is not
        -- written down under that name - UNIT_PET comes again with the real one
        ns:Fire("KNOWN_CHANGED")
        return pet
    end
    local pets = ns.cdb.pets
    local record = pets[pet.name]
    local first = record == nil
    local fresh = (first and freshlyTamed()) or (record and record.fresh) or nil
    -- a freshly tamed pet teaches the beast table at its first sight - or at the first sight with every
    -- rank's text loaded, if the client was still fetching some
    local owed = (first and fresh) or (record and record.owed) or nil
    pets[pet.name] = { family = pet.family, level = pet.level, id = pet.id, knows = pet.knows, seen = now(), fresh = fresh }
    if owed then
        if Known.pendingSpellText then
            pets[pet.name].owed = true
        else
            learnBeast(pet.name, pet.family, pet.level, pet.id, pet.knows)
        end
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
                    pets[name] = { family = ns.ReadableString(info.familyName), level = readableNumber(info.level), knows = knows, seen = now(), stabled = true, fresh = first and freshlyTamed() or (pets[name] and pets[name].fresh) or nil }
                    if first and freshlyTamed() then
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
-- The Demon Trainer: a merchant whose wares are grimoires. Its window gives each grimoire's price - the
-- beta's prices are not published - and the trainer's name and zone are kept for the window's words.
------------------------------------------------------------------------
function Known:ReadMerchant()
    local count = ns.Readable(GetMerchantNumItems)
    count = count and readableNumber(count[1]) or 0
    local seen, firstWares = 0, {}
    for index = 1, count do
        -- Forever keeps a merchant's item names secret (measured 2026-10-04: the name is a secret value, the
        -- id is not), so each return is looked at on its own: a secret name does not cost us the price
        local ok, rawName, texture, rawPrice = pcall(GetMerchantItemInfo, index)
        if not ok then
            rawName, texture, rawPrice = nil, nil, nil
        end
        local name = ns.ReadableString(rawName)
        local price = readableNumber(rawPrice)
        if ns.IsSecret(texture) then
            texture = nil
        end
        -- the item id first (the names are secret, and could be in another language); the name when there is one
        local idInfo = type(GetMerchantItemID) == "function" and ns.Readable(GetMerchantItemID, index) or nil
        local id = idInfo and readableNumber(idInfo[1]) or nil
        local ability, rank = Lookup.Grimoire(name, id)
        if ability then
            ns.db.grimoires[ability.name] = ns.db.grimoires[ability.name] or {}
            local known = ns.db.grimoires[ability.name][rank]
            ns.db.grimoires[ability.name][rank] = { price = price or (known and known.price) or nil, at = now() }
            if texture then
                recordIcon(ability.name, texture)
            end
            seen = seen + 1
        end
        if index <= 3 then
            firstWares[index] = (name or (rawName ~= nil and "<secret name>" or "<no name>")) .. " #" .. tostring(id) .. (price and (" " .. price .. "c") or " <no price>")
        end
    end
    local npc = ns.Readable(UnitName, "npc")
    local vendor = npc and ns.ReadableString(npc[1])
    if seen > 0 then
        if vendor then
            local zone = ns.Readable(GetZoneText)
            ns.db.demonTrainers[vendor] = (zone and ns.ReadableString(zone[1])) or ns.db.demonTrainers[vendor] or true
        end
        ns.cdb.merchantAt = now()
        Known.counts.merchantReads = Known.counts.merchantReads + 1
    end
    if count > 0 then
        -- every stocked window once, for the report: a Demon Trainer whose wares we did not know would show here
        ns:Log("merchant", { vendor = vendor, grimoires = seen, items = count, first = firstWares })
    end
    Known.atDemonTrainer = seen > 0
    Known.lastMerchant = { vendor = vendor, grimoires = seen, items = count, first = firstWares }
    ns:Fire("KNOWN_CHANGED")
    return seen
end

-- the price of a grimoire, in copper, when a Demon Trainer's window has shown it
function Known:Price(ability, rank)
    local a = type(ability) == "table" and ability or Lookup.Ability(ability)
    local entry = a and ns.db and ns.db.grimoires[a.name] and ns.db.grimoires[a.name][rank]
    return entry and entry.price or nil
end

-- the Demon Trainers met: { { name, zone } }, by name
function Known:DemonTrainers()
    local list = {}
    for name, zone in pairs(ns.db and ns.db.demonTrainers or {}) do
        list[#list + 1] = { name = name, zone = type(zone) == "string" and zone or nil }
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

-- "You have learned a new spell: [Furious Howl]." - the line that means you have it for good, with a
-- link or in words, from the system chat or the on-screen text. With a link, the spell's own rank text
-- names the rank; until the client has loaded it, the spell is asked for and settled when it arrives.
local function learnedWas(ability, rank, source, spellID)
    markLearned(ability.name, rank, { status = "learned", source = source })
    rememberSpellRank(spellID, ability.name, rank)
    Known.counts.chatLearned = Known.counts.chatLearned + 1
    ns:Log("learned", { ability = ability.name, rank = rank, source = source })
    ns:Fire("KNOWN_CHANGED")
end

local function onLearnedMessage(text, source)
    if ns.IsSecret(text) then
        Known.counts.heardSecret = Known.counts.heardSecret + 1
        ns:Log("heard", { source = source, secret = true })
        return
    end
    text = ns.ReadableString(text)
    if not text or not string.find(text, "learned a new", 1, true) then
        return
    end
    Known.counts.heard = Known.counts.heard + 1
    ns:Log("heard", { source = source, text = text })
    local what = string.match(text, "learned a new %a+: (.-)%.?$")
    if not what then
        return
    end
    local spellID = tonumber(string.match(what, "|Hspell:(%d+)"))
    local name, rank
    if spellID then
        local got = ns.Readable(C_Spell and C_Spell.GetSpellName, spellID)
        name = got and ns.ReadableString(got[1])
        local known = ns.db and ns.db.spellRanks and ns.db.spellRanks[spellID]
        if known and known.rank then
            name, rank = known.name or name, known.rank
        else
            local sub = ns.Readable(C_Spell and C_Spell.GetSpellSubtext, spellID)
            rank = rankIn(sub and sub[1])
        end
    end
    if not name then
        local plain = string.gsub(what, "|c%x%x%x%x%x%x%x%x", "")
        plain = string.gsub(plain, "|H[^|]*|h%[?", "")
        plain = string.gsub(plain, "%]?|h", "")
        plain = string.gsub(plain, "|r", "")
        name, rank = string.match(plain, "^(.-)%s*%(Rank (%d+)%)%s*$")
        name = name or plain
        rank = tonumber(rank)
    end
    local ability = name and Lookup.Ability((string.gsub(name, "^%s+", ""):gsub("%s+$", "")))
    if not ability then
        return
    end
    if not rank then
        if spellID and #ability.ranks > 1 then
            -- the rank is in the spell's text, not loaded yet: asked for, settled when it comes
            Known.pendingLearn[spellID] = source
            askForSpellText(spellID)
            ns:Log("learned-pending", { ability = ability.name, spell = spellID })
            return
        end
        rank = 1
    end
    learnedWas(ability, rank, source, spellID)
end

local function settlePendingLearn()
    for spellID, source in pairs(Known.pendingLearn) do
        local got = ns.Readable(C_Spell and C_Spell.GetSpellName, spellID)
        local name = got and ns.ReadableString(got[1])
        local sub = ns.Readable(C_Spell and C_Spell.GetSpellSubtext, spellID)
        local rank = rankIn(sub and sub[1])
        local ability = name and Lookup.Ability(name)
        if ability and rank then
            Known.pendingLearn[spellID] = nil
            learnedWas(ability, rank, source, spellID)
        end
    end
end

------------------------------------------------------------------------
-- The answers the window wants
------------------------------------------------------------------------
function Known:Learned(ability, rank)
    local learned = ns.cdb and ns.cdb.learned and ns.cdb.learned[ability]
    return learned ~= nil and learned[rank] ~= nil
end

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

-- another of your pets (the stable, a pet seen earlier) has it: its name, or nil
function Known:OwnedBy(ability, rank)
    for name, pet in pairs(ns.cdb and ns.cdb.pets or {}) do
        if pet.knows and pet.knows[ability] and pet.knows[ability][rank] and not (Known.pet and Known.pet.name == name) then
            return name
        end
    end
    return nil
end

function Known:EverRead()
    return ns.cdb ~= nil and ns.cdb.trainerAt ~= nil
end

-- has Beast Training been read with a pet of one of these families out? (every family: any read)
function Known:FamilySeen(ability)
    local a = type(ability) == "table" and ability or Lookup.Ability(ability)
    if not a or a.all then
        return Known:EverRead()
    end
    local seen = ns.cdb and ns.cdb.seenFamilies or {}
    for _, family in ipairs(a.families) do
        if seen[family] then
            return true
        end
    end
    return false
end

-- the highest rank any pet of yours carries, the one at your side included, or 0
function Known:HighestKnownByPets(ability)
    local highest = 0
    for _, pet in pairs(ns.cdb and ns.cdb.pets or {}) do
        for rank in pairs(pet.knows and pet.knows[ability] or {}) do
            if rank > highest then
                highest = rank
            end
        end
    end
    local pet = Known.pet
    for rank in pairs(pet and pet.knows and pet.knows[ability] or {}) do
        if rank > highest then
            highest = rank
        end
    end
    return highest
end

-- A warlock's rank: "known" (the demon knows it - at your side or any demon of yours; a demon keeps what it
-- learned), "innate" (it comes with the demon), "buy" (the Demon Trainer sells it at your level) or
-- "later" (above your level)
function Known:DemonStatus(ability, r, rank)
    -- a demon's spellbook carries only its highest rank of a spell: the ranks below that are behind you
    if Known:HighestLearned(ability.name) >= rank or Known:HighestKnownByPets(ability.name) >= rank then
        return "known"
    end
    if r and r.innate then
        return "innate"
    end
    local level = Known:PlayerLevel()
    if level and r and r.level and level < r.level then
        return "later"
    end
    return "buy"
end

-- "known" (learned), "pet" (your pet has it, not yet learned), "owned" (another pet of yours has it),
-- "open" (Beast Training never read), "unseen" (never read with a pet of its family out), "trainer" (the
-- pet trainer sells it), "nobody" (no beast known to teach it) or "missing" (a beast teaches it; you have not learned it)
function Known:Status(ability, rank)
    local r, a = Lookup.Rank(ability, rank)
    local name = a and a.name or ability
    if a and a.class == "WARLOCK" then
        return Known:DemonStatus(a, r, rank)
    end
    if Known:Learned(name, rank) then
        return "known"
    end
    if Known:PetHas(name, rank) then
        return "pet"
    end
    if Known:OwnedBy(name, rank) then
        return "owned"
    end
    if not Known:EverRead() then
        return "open"
    end
    if r and r.trainer then
        return "trainer"
    end
    if not Known:FamilySeen(a or name) then
        return "unseen"
    end
    if r and #Lookup.Teachers(a or name, rank) == 0 then
        return "nobody"
    end
    return "missing"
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

-- the target, if there is one: { name, family, level, id, beast = <data entry or nil> }
function Known:Target()
    local exists = ns.Readable(UnitExists, "target")
    if not exists or exists[1] ~= true then
        return nil
    end
    local target = describeUnit("target")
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
        seenFamilies = ns.cdb and ns.cdb.seenFamilies, firstLogin = ns.cdb and ns.cdb.firstLogin,
        pet = Known.pet, pets = ns.cdb and ns.cdb.pets, beastsLearned = beastsLearned, lastTrainer = Known.lastTrainer,
        pendingSpellText = Known.pendingSpellText, pendingLearn = Known.pendingLearn, icons = ns.db and ns.db.icons, spellRanks = ns.db and ns.db.spellRanks,
        class = ns.class, lastMerchant = Known.lastMerchant, merchantAt = ns.cdb and ns.cdb.merchantAt, grimoires = ns.db and ns.db.grimoires, demonTrainers = ns.db and ns.db.demonTrainers,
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
for _, event in ipairs({ "SPELL_TEXT_UPDATE", "SPELL_DATA_LOAD_RESULT" }) do
    ns:On(event, function()
        if next(Known.pendingLearn) then
            settlePendingLearn()
        end
        if Known.pendingSpellText then
            Known:ReadPet()
        end
    end)
end
for _, event in ipairs({ "PET_STABLE_SHOW", "PET_STABLE_UPDATE" }) do
    ns:On(event, function()
        Known:ReadStable()
    end)
end
ns:On("CHAT_MSG_SYSTEM", function(_, text)
    onLearnedMessage(text, "chat")
end)
for _, event in ipairs({ "MERCHANT_SHOW", "MERCHANT_UPDATE" }) do
    ns:On(event, function()
        Known:ReadMerchant()
    end)
end
ns:On("MERCHANT_CLOSED", function()
    Known.atDemonTrainer = false
    ns:Fire("MERCHANT_GONE")
end)
ns:On("UI_INFO_MESSAGE", function(_, _, text)
    onLearnedMessage(text, "screen")
end)
ns:On("PLAYER_TARGET_CHANGED", function()
    ns:Fire("TARGET_CHANGED")
end)
