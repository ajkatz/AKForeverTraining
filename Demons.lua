-- Demons: the warlock's side of the same table. A demon's abilities come by rank from grimoires the Demon
-- Trainer sells for gold - rank 1 of Firebolt, Torment, Lash of Pain and Devour Magic comes with the demon
-- itself. Levels are the Classic grimoires' (Forever keeps the system: "pick up the Grimoire of Blood Pact at
-- level 4 from a Demon Trainer"), cut at 60; the prices and the trainers' names are learned from the Demon
-- Trainer's own window when you open it (Known.lua), since the beta's prices are not published.
-- Shapes as in Data.lua, with `class = "WARLOCK"`, `innate = true` for a rank the demon is born with and
-- `grimoire = "<item name>"` for a rank the trainer sells.
local _, ns = ...

local Data = ns.Data

Data.demonIcons = {
    ["Imp"] = "Spell_Shadow_SummonImp",
    ["Voidwalker"] = "Spell_Shadow_SummonVoidWalker",
    ["Succubus"] = "Spell_Shadow_SummonSuccubus",
    ["Felhunter"] = "Spell_Shadow_SummonFelHunter",
}

-- { name, text, icon, families = { demon }, class = "WARLOCK", ranks = { { rank, level, innate = true | grimoire = "..." } } }
local function demon(name, family, text, icon, ranks)
    local ability = { key = string.lower((string.gsub(name, "[^%a]", ""))), name = name, text = text, icon = icon, all = false, families = { family }, class = "WARLOCK", ranks = {} }
    for _, r in ipairs(ranks) do
        local rank, level, innate = r[1], r[2], r[3]
        local entry = { rank = rank, level = level, cost = 0, text = "" }
        if innate then
            entry.innate = true
        else
            entry.grimoire = "Grimoire of " .. name .. (#ranks > 1 and (" (Rank " .. rank .. ")") or "")
        end
        ability.ranks[#ability.ranks + 1] = entry
    end
    return ability
end

local INNATE = true

Data.demons = {
    -- Imp
    demon("Firebolt", "Imp", "Deals Fire damage to a target.", "Spell_Fire_FireBolt",
        { { 1, 1, INNATE }, { 2, 8 }, { 3, 18 }, { 4, 28 }, { 5, 38 }, { 6, 48 }, { 7, 58 } }),
    demon("Blood Pact", "Imp", "Increases party members' Stamina while the imp is nearby.", "Spell_Shadow_BloodBoil",
        { { 1, 4 }, { 2, 14 }, { 3, 26 }, { 4, 38 }, { 5, 50 } }),
    demon("Fire Shield", "Imp", "Surrounds a friendly target with flames that deal Fire damage to attackers.", "Spell_Fire_Immolation",
        { { 1, 14 }, { 2, 24 }, { 3, 34 }, { 4, 44 }, { 5, 54 } }),
    demon("Phase Shift", "Imp", "The imp shifts out of phase, unable to attack or be attacked.", "Spell_Shadow_ImpPhaseShift",
        { { 1, 12 } }),
    -- Voidwalker
    demon("Torment", "Voidwalker", "Taunts the target, increasing threat.", "Spell_Shadow_GatherShadows",
        { { 1, 1, INNATE }, { 2, 20 }, { 3, 30 }, { 4, 40 }, { 5, 50 }, { 6, 60 } }),
    demon("Sacrifice", "Voidwalker", "The voidwalker sacrifices itself to shield the warlock from damage.", "Spell_Shadow_SacrificialShield",
        { { 1, 16 }, { 2, 24 }, { 3, 32 }, { 4, 40 }, { 5, 48 }, { 6, 56 } }),
    demon("Consume Shadows", "Voidwalker", "The voidwalker channels to heal itself over time.", "Spell_Shadow_AntiShadow",
        { { 1, 18 }, { 2, 26 }, { 3, 34 }, { 4, 42 }, { 5, 50 }, { 6, 58 } }),
    demon("Suffering", "Voidwalker", "Taunts all enemies nearby for a short time.", "Spell_Shadow_BlackPlague",
        { { 1, 24 }, { 2, 36 }, { 3, 48 }, { 4, 60 } }),
    -- Succubus
    demon("Lash of Pain", "Succubus", "Deals Shadow damage to a target.", "Spell_Shadow_Curse",
        { { 1, 1, INNATE }, { 2, 28 }, { 3, 36 }, { 4, 44 }, { 5, 52 }, { 6, 60 } }),
    demon("Soothing Kiss", "Succubus", "Lowers the threat the succubus has on a target.", "Spell_Shadow_SoothingKiss",
        { { 1, 22 }, { 2, 34 }, { 3, 46 }, { 4, 58 } }),
    demon("Seduction", "Succubus", "Seduces a humanoid, preventing all action for a while.", "Spell_Shadow_MindSteal",
        { { 1, 26 } }),
    demon("Lesser Invisibility", "Succubus", "The succubus turns invisible.", "Spell_Magic_LesserInvisibilty",
        { { 1, 32 } }),
    -- Felhunter
    demon("Devour Magic", "Felhunter", "Purges a magic effect from a target; heals the felhunter when it was a harmful one.", "Spell_Nature_Purge",
        { { 1, 1, INNATE }, { 2, 38 }, { 3, 46 }, { 4, 54 } }),
    demon("Tainted Blood", "Felhunter", "Melee attackers of the felhunter have their attack power reduced.", "Spell_Shadow_LifeDrain",
        { { 1, 32 }, { 2, 40 }, { 3, 48 }, { 4, 56 } }),
    demon("Spell Lock", "Felhunter", "Silences a target and locks the school of the spell it was casting.", "Spell_Shadow_MindRot",
        { { 1, 36 }, { 2, 52 } }),
    demon("Paranoia", "Felhunter", "Increases the stealth detection of the felhunter and its master.", "Spell_Shadow_AuraOfDarkness",
        { { 1, 42 } }),
}

Data.demonFamilies = { "Imp", "Voidwalker", "Succubus", "Felhunter" }
