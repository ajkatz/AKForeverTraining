-- Demons: the warlock's side of the same table. A demon's abilities come by rank from grimoires the Demon
-- Trainer sells for gold - rank 1 of Firebolt, Torment, Lash of Pain and Devour Magic comes with the demon
-- itself. Levels and listed prices are the Forever client's own item table's (ItemSparse of build
-- 1.60.1.71091, read 2026-11-28: RequiredLevel and BuyPrice, in copper) - the 59 grimoires the 14 Demon
-- Trainers sell. Wowhead's Forever pages had 41 of the prices 5% too high (52s 63c for 50s: the site takes
-- every reported price for one paid with a discount). A Demon Trainer's own window, when you open it, gives
-- the price you pay - reputation and all - and the trainer's name (Known.lua); that replaces the listed one.
-- Shapes as in Data.lua, with `class = "WARLOCK"`, `innate = true` for a rank the demon is born with and
-- `grimoire = "<item name>"`, `price = <copper>` for a rank the trainer sells.
local _, ns = ...

local Data = ns.Data

Data.demonIcons = {
    ["Imp"] = "Spell_Shadow_SummonImp",
    ["Voidwalker"] = "Spell_Shadow_SummonVoidWalker",
    ["Succubus"] = "Spell_Shadow_SummonSuccubus",
    ["Felhunter"] = "Spell_Shadow_SummonFelHunter",
}

-- { name, text, icon, families = { demon }, class = "WARLOCK", ranks = { { rank, level, innate = true | grimoire = "...", price = copper, item = item id } } }
-- each rank given as { rank, level, INNATE } or { rank, level, listed price in copper, the grimoire's item id }
local function demon(name, family, text, icon, ranks)
    local ability = { key = string.lower((string.gsub(name, "[^%a]", ""))), name = name, text = text, icon = icon, all = false, families = { family }, class = "WARLOCK", ranks = {} }
    for _, r in ipairs(ranks) do
        local rank, level, third, item = r[1], r[2], r[3], r[4]
        local entry = { rank = rank, level = level, cost = 0, text = "" }
        if third == true then
            entry.innate = true
        else
            entry.grimoire = "Grimoire of " .. name .. (#ranks > 1 and (" (Rank " .. rank .. ")") or "")
            entry.price = type(third) == "number" and third or nil
            entry.item = item
        end
        ability.ranks[#ability.ranks + 1] = entry
    end
    return ability
end

local INNATE = true

Data.demons = {
    -- Imp
    demon("Firebolt", "Imp", "Deals Fire damage to a target.", "Spell_Fire_FireBolt",
        { { 1, 1, INNATE }, { 2, 8, 100, 16302 }, { 3, 18, 1500, 16316 }, { 4, 28, 5000, 16317 }, { 5, 38, 10000, 16318 }, { 6, 48, 14000, 16319 }, { 7, 58, 24000, 16320 } }),
    demon("Blood Pact", "Imp", "Increases party members' Stamina while the imp is nearby.", "Spell_Shadow_BloodBoil",
        { { 1, 4, 100, 16321 }, { 2, 14, 900, 16322 }, { 3, 26, 4000, 16323 }, { 4, 38, 10000, 16324 }, { 5, 50, 15000, 16325 } }),
    demon("Fire Shield", "Imp", "Surrounds a friendly target with flames that deal Fire damage to attackers.", "Spell_Fire_Immolation",
        { { 1, 14, 900, 16326 }, { 2, 24, 3000, 16327 }, { 3, 34, 8000, 16328 }, { 4, 44, 12000, 16329 }, { 5, 54, 20000, 16330 } }),
    demon("Phase Shift", "Imp", "The imp shifts out of phase, unable to attack or be attacked.", "Spell_Shadow_ImpPhaseShift",
        { { 1, 12, 600, 16331 } }),
    -- Voidwalker
    demon("Torment", "Voidwalker", "Taunts the target, increasing threat.", "Spell_Shadow_GatherShadows",
        { { 1, 1, INNATE }, { 2, 20, 2000, 16346 }, { 3, 30, 6000, 16347 }, { 4, 40, 11000, 16348 }, { 5, 50, 15000, 16349 }, { 6, 60, 26000, 16350 } }),
    demon("Sacrifice", "Voidwalker", "The voidwalker sacrifices itself to shield the warlock from damage.", "Spell_Shadow_SacrificialShield",
        { { 1, 16, 1200, 16351 }, { 2, 24, 3000, 16352 }, { 3, 32, 7000, 16353 }, { 4, 40, 11000, 16354 }, { 5, 48, 14000, 16355 }, { 6, 56, 22000, 16356 } }),
    demon("Consume Shadows", "Voidwalker", "The voidwalker channels to heal itself over time.", "Spell_Shadow_AntiShadow",
        { { 1, 18, 1500, 16357 }, { 2, 26, 4000, 16358 }, { 3, 34, 8000, 16359 }, { 4, 42, 11000, 16360 }, { 5, 50, 15000, 16361 }, { 6, 58, 24000, 16362 } }),
    demon("Suffering", "Voidwalker", "Taunts all enemies nearby for a short time.", "Spell_Shadow_BlackPlague",
        { { 1, 24, 3000, 16363 }, { 2, 36, 9000, 16364 }, { 3, 48, 14000, 16365 }, { 4, 60, 26000, 16366 } }),
    -- Succubus
    demon("Lash of Pain", "Succubus", "Deals Shadow damage to a target.", "Spell_Shadow_Curse",
        { { 1, 1, INNATE }, { 2, 28, 5000, 16368 }, { 3, 36, 9000, 16371 }, { 4, 44, 12000, 16372 }, { 5, 52, 18000, 16373 }, { 6, 60, 26000, 16374 } }),
    demon("Soothing Kiss", "Succubus", "Lowers the threat the succubus has on a target.", "Spell_Shadow_SoothingKiss",
        { { 1, 22, 2500, 16375 }, { 2, 34, 8000, 16376 }, { 3, 46, 13000, 16377 }, { 4, 58, 24000, 16378 } }),
    demon("Seduction", "Succubus", "Seduces a humanoid, preventing all action for a while.", "Spell_Shadow_MindSteal",
        { { 1, 26, 4000, 16379 } }),
    demon("Lesser Invisibility", "Succubus", "The succubus turns invisible.", "Spell_Magic_LesserInvisibilty",
        { { 1, 32, 7000, 16380 } }),
    -- Felhunter
    demon("Devour Magic", "Felhunter", "Purges a magic effect from a target; heals the felhunter when it was a harmful one.", "Spell_Nature_Purge",
        { { 1, 1, INNATE }, { 2, 38, 10000, 16381 }, { 3, 46, 13000, 16382 }, { 4, 54, 20000, 16383 } }),
    demon("Tainted Blood", "Felhunter", "Melee attackers of the felhunter have their attack power reduced.", "Spell_Shadow_LifeDrain",
        { { 1, 32, 7000, 16384 }, { 2, 40, 11000, 16385 }, { 3, 48, 14000, 16386 }, { 4, 56, 22000, 16387 } }),
    demon("Spell Lock", "Felhunter", "Silences a target and locks the school of the spell it was casting.", "Spell_Shadow_MindRot",
        { { 1, 36, 9000, 16388 }, { 2, 52, 18000, 16389 } }),
    demon("Paranoia", "Felhunter", "Increases the stealth detection of the felhunter and its master.", "Spell_Shadow_AuraOfDarkness",
        { { 1, 42, 11000, 16390 } }),
}

Data.demonFamilies = { "Imp", "Voidwalker", "Succubus", "Felhunter" }
