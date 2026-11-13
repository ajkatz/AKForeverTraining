-- Diagnostics: '/aktr diag' writes a report into the saved file - what the client offers (the trainer,
-- pet, stable and spellbook APIs), what was read of Beast Training, the pet and the stable, what the
-- data holds, every error. Nothing in it is a frame; every value is checked before it is copied so that a
-- secret cannot poison the file.
local _, ns = ...

local Diagnostics = {}
ns.Diagnostics = Diagnostics

local function sanitize(value, depth)
    depth = depth or 0
    if ns.IsSecret(value) then
        return "<secret>"
    end
    local kind = type(value)
    if kind == "table" then
        if depth >= 7 then
            return "<too deep>"
        end
        if type(value.GetObjectType) == "function" then
            return "<frame>"
        end
        local copy = {}
        for k, v in pairs(value) do
            local key = k
            if ns.IsSecret(k) then
                key = "<secret key>"
            elseif type(k) ~= "string" and type(k) ~= "number" then
                key = tostring(k)
            end
            copy[key] = sanitize(v, depth + 1)
        end
        return copy
    elseif kind == "string" or kind == "number" or kind == "boolean" then
        return value
    elseif kind == "nil" then
        return nil
    end
    return "<" .. kind .. ">"
end

local function has(fn)
    return type(fn) == "function"
end

-- what the client offers
function Diagnostics:Client()
    local trainerType = ns.Readable(C_Trainer and C_Trainer.GetTrainerType)
    local petSpells = ns.Readable(C_SpellBook and C_SpellBook.HasPetSpells)
    local family = ns.Readable(UnitCreatureFamily, "pet")
    return {
        trainer = { getTrainerType = has(C_Trainer and C_Trainer.GetTrainerType), petType = Enum and Enum.TrainerType and Enum.TrainerType.Pet, nowType = trainerType and trainerType[1],
            services = has(GetNumTrainerServices) and has(GetTrainerServiceInfo), cost = has(GetTrainerServiceCost) },
        petInfo = { trainingPoints = has(C_PetInfo and C_PetInfo.GetPetTrainingPoints), loyalty = has(C_PetInfo and C_PetInfo.GetPetLoyalty), happiness = has(C_PetInfo and C_PetInfo.GetPetHappiness) },
        spellBook = { hasPetSpells = has(C_SpellBook and C_SpellBook.HasPetSpells), petSpellsNow = petSpells and petSpells[1], petBank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet, itemInfo = has(C_SpellBook and C_SpellBook.GetSpellBookItemInfo) },
        stable = { activeList = has(C_StableInfo and C_StableInfo.GetActivePetList), stabledList = has(C_StableInfo and C_StableInfo.GetStabledPetList), info = has(C_StableInfo and C_StableInfo.GetStablePetInfo) },
        units = { creatureFamily = has(UnitCreatureFamily), petFamilyNow = family and family[1], creatureType = has(UnitCreatureType) },
        spell = { name = has(C_Spell and C_Spell.GetSpellName), subtext = has(C_Spell and C_Spell.GetSpellSubtext) },
    }
end

function Diagnostics:Collect()
    local db = ns.db or {}
    local report = {
        capturedAt = date and date("%Y-%m-%d %H:%M:%S") or "?",
        addonVersion = ns.version,
        character = ns.characterKey,
        savedStateSource = ns.savedStateSource,
        savedVariableLoads = db.loads,
        client = self:Client(),
        data = ns.Lookup.Counts(),
        known = ns.Known:Describe(),
        class = ns.Class:Describe(),
        window = ns.Window:Describe(),
        beastsLearned = db.beasts,
        errors = {},
        unknownEvents = ns.unknownEvents,
        session = ns.sessionLog,
    }
    if GetBuildInfo then
        local version, build, buildDate, toc = GetBuildInfo()
        report.build = { version = version, build = build, date = buildDate, toc = toc }
    end
    for message, count in pairs(ns.errors) do
        report.errors[#report.errors + 1] = { message = message, count = count }
    end
    return sanitize(report)
end

-- A report asked for with '/aktr diag' is kept; the one taken at logout goes beside it.
function Diagnostics:Save(asked)
    if not ns.db then
        return
    end
    local report = self:Collect()
    if asked then
        report.asked = true
        ns.db.diag = report
        Diagnostics.asked = true
    elseif Diagnostics.asked then
        ns.db.diagAtLogout = report
    else
        ns.db.diag = report
        ns.db.diagAtLogout = nil
    end
end

ns:RegisterCommand("diag", "save a report into the settings file (then /reload, so that it is written to disk)", function()
    Diagnostics:Save(true)
    ns:Print("report saved - /reload (or log out) writes it to disk.")
end)

ns:On("PLAYER_LOGOUT", function()
    Diagnostics:Save()
end)
