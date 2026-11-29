-- Class: the class trainer's side - every spell of the character's class rank by rank (Spells.lua), which
-- ranks it has, what a rank needs and costs, the weapon skills a Weapon Master teaches and riding, and the
-- sums: what training everything up to your level costs, and everything there is.
--
-- What is known is asked of the client (IsPlayerSpell / IsSpellKnown by the rank's spell id, the
-- spellbook's names for talents); a class trainer's, Weapon Master's or riding trainer's window corrects
-- the table - its levels and prices win over the built-in ones (db.trainer, account-wide, per class) and
-- what it calls "used" is known for good. Nothing here writes to the game.
local _, ns = ...

local Class = {}
ns.Class = Class

local Data = ns.Data

local WEAPON_COST = 1000 -- 10s a skill at a Weapon Master, as in Classic (a Weapon Master's window corrects it)
-- The weapon skills a Weapon Master teaches, each with its spell and the classes that can learn it:
-- Classic's lists with Forever's two changes (the user, 2026-11-18: "looks like druids can use polearms now
-- in wow forever" - scanned that day): a DRUID learns Polearms and a ROGUE One-Handed Axes. Sources:
-- Warcraft Tavern's Forever class guides (all nine; "Polearms are a new weapon type for Druids", a rogue
-- "can now use" axes; Polearms "can only be learned starting at level 20") and the client's own table
-- (SkillLineAbility, build 1.60.1.70959: spell 196's class mask gained the rogue; spell 200's has the
-- druid). level: the level a Weapon Master asks for. A Weapon Master's window corrects all of it: its
-- price and level win, and a weapon it offers your class that is not listed here is added
-- (db.weaponClasses).
Data.weapons = {
    { name = "One-Handed Axes", spell = 196, classes = "WARRIOR PALADIN HUNTER ROGUE SHAMAN" },
    { name = "Two-Handed Axes", spell = 197, classes = "WARRIOR PALADIN HUNTER SHAMAN" },
    { name = "One-Handed Maces", spell = 198, classes = "WARRIOR PALADIN ROGUE PRIEST SHAMAN DRUID" },
    { name = "Two-Handed Maces", spell = 199, classes = "WARRIOR PALADIN SHAMAN DRUID" },
    { name = "Polearms", spell = 200, level = 20, classes = "WARRIOR PALADIN HUNTER DRUID" },
    { name = "One-Handed Swords", spell = 201, classes = "WARRIOR PALADIN HUNTER ROGUE MAGE WARLOCK" },
    { name = "Two-Handed Swords", spell = 202, classes = "WARRIOR PALADIN HUNTER" },
    { name = "Staves", spell = 227, classes = "WARRIOR HUNTER PRIEST SHAMAN MAGE WARLOCK DRUID" },
    { name = "Daggers", spell = 1180, classes = "WARRIOR HUNTER ROGUE PRIEST SHAMAN MAGE WARLOCK DRUID" },
    { name = "Fist Weapons", spell = 15590, classes = "WARRIOR HUNTER ROGUE SHAMAN DRUID" },
    { name = "Bows", spell = 264, classes = "WARRIOR HUNTER ROGUE" },
    { name = "Guns", spell = 266, classes = "WARRIOR HUNTER ROGUE" },
    { name = "Crossbows", spell = 5011, classes = "WARRIOR HUNTER ROGUE" },
    { name = "Thrown", spell = 2567, classes = "WARRIOR HUNTER ROGUE" },
}
-- Who teaches what: { name, city, the weapons }. Classic's Weapon Masters, and the same in Forever's class
-- guides (Warcraft Tavern, read 2026-11-18). One seen teaching a weapon in its own window wins over this.
Data.weaponMasters = {
    Alliance = {
        { "Woo Ping", "Stormwind", "One-Handed Swords|Two-Handed Swords|Polearms|Staves|Daggers|Crossbows" },
        { "Buliwyf Stonehand", "Ironforge", "One-Handed Axes|Two-Handed Axes|One-Handed Maces|Two-Handed Maces|Fist Weapons|Guns" },
        { "Bixi Wobblebonk", "Ironforge", "Daggers|Crossbows|Thrown" },
        { "Ilyenia Moonfire", "Darnassus", "Bows|Daggers|Fist Weapons|Staves|Thrown" },
    },
    Horde = {
        { "Hanashi", "Orgrimmar", "Bows|One-Handed Axes|Two-Handed Axes|Staves|Thrown" },
        { "Sayoc", "Orgrimmar", "Bows|Daggers|Fist Weapons|One-Handed Axes|Two-Handed Axes|Staves|Thrown" },
        { "Ansekhwa", "Thunder Bluff", "Guns|One-Handed Maces|Two-Handed Maces|Staves" },
        { "Archibald", "Undercity", "Crossbows|Daggers|One-Handed Swords|Two-Handed Swords|Polearms" },
    },
}
-- What a class trainer teaches besides ranks of spells: an armor type, and Dual Wield (the user,
-- 2026-11-18, after the scan of Forever's training: "Armor and Dual Wield"). { name, spell, level, tag }.
-- Wowhead's Forever class trainer pages list them (read 2026-11-12: the warrior's Dual Wield and Plate
-- Mail, the paladin's Plate Mail, the hunter's Dual Wield and Mail, the rogue's Dual Wield, the shaman's
-- Mail) without a level or a price. The levels are the client's own (SkillRaceClassInfo's MinLevel, build
-- 1.60.1.70959) and the class guides' ("Plate: learned from the class trainer at level 40"). The PRICE is
-- not known: none is shown or counted until a class trainer's window gives one. A shaman's Dual Wield is
-- no trainer's. The same pages list Parry (warrior, paladin, hunter, rogue) - left out: no level is known.
Data.proficiencies = {
    WARRIOR = { { "Dual Wield", 674, 20, "Weapons" }, { "Plate Mail", 750, 40, "Armor" } },
    PALADIN = { { "Plate Mail", 750, 40, "Armor" } },
    HUNTER = { { "Dual Wield", 674, 20, "Weapons" }, { "Mail", 8737, 40, "Armor" } },
    ROGUE = { { "Dual Wield", 674, 10, "Weapons" } },
    SHAMAN = { { "Mail", 8737, 40, "Armor" } },
}
-- riding: the guides' Forever prices (a mount comes with the skill); a riding trainer's window corrects them
Data.riding = {
    { name = "Apprentice Riding", spell = 33388, level = 40, cost = 1000000, skill = 75 },
    { name = "Journeyman Riding", spell = 33391, level = 60, cost = 10000000, skill = 150 },
}
-- The user, 2026-11-12: "for warlock/pally the riding skill should be shown that it can be replaced by
-- getting the skill from the trainer". Their class mounts (ForeverChanges' Mounts tab: the Forever spell ids)
-- come from the class trainer and stand in for the riding trainer's skill of the same speed.
Data.classMounts = {
    PALADIN = { [75] = { name = "Summon Warhorse", spells = { 13819, 1279399 }, level = 40 }, [150] = { name = "Summon Charger", spells = { 23214 }, level = 60 } },
    WARLOCK = { [75] = { name = "Summon Felsteed", spells = { 5784 }, level = 40 }, [150] = { name = "Summon Dreadsteed", spells = { 23161 }, level = 60 } },
}
Class.MAX_LEVEL = 60

-- The user, 2026-11-12: "make it so i can see other classes as another class". The window can look at any
-- class's training: Class.view is that class (nil: your own). Another class's ranks are none of them yours,
-- every race's are listed and its talents' ranks count (it is everything there is to train); prices a
-- trainer's window showed to any of your characters of that class still win (db.trainer is account-wide).
Class.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local CLASS_NAMES = { WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
    SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid" }
Class.view = nil

function Class:Viewing()
    return Class.view or ns.class
end

-- looking at your own class
function Class:Own()
    return Class.view == nil or Class.view == ns.class
end

function Class.ClassName(class)
    local names = type(LOCALIZED_CLASS_NAMES_MALE) == "table" and LOCALIZED_CLASS_NAMES_MALE or nil
    local name = names and ns.ReadableString(names[class])
    return name or CLASS_NAMES[class] or tostring(class)
end

-- the class after the one looked at, in the class list's order
function Class:NextView()
    Class.Forget()
    local current = self:Viewing()
    for index, class in ipairs(Class.CLASSES) do
        if class == current then
            local nextClass = Class.CLASSES[index % #Class.CLASSES + 1]
            Class.view = nextClass ~= ns.class and nextClass or nil
            return self:Viewing()
        end
    end
    Class.view = nil
    return self:Viewing()
end

function Class:SetView(class)
    Class.Forget()
    Class.view = (class and class ~= ns.class and CLASS_NAMES[class]) and class or nil
end

local function readableNumber(value)
    if type(value) ~= "number" or ns.IsSecret(value) then
        return nil
    end
    return value
end

local function now()
    return type(time) == "function" and time() or 0
end

------------------------------------------------------------------------
-- The table, as spells with ranks
------------------------------------------------------------------------
local built = {}

-- a class's spells: { name, tab, talent, new, changed, side, race, ranks = { { rank, id, level, cost } } }
function Class.Spells(class)
    class = class or Class:Viewing()
    if built[class] then
        return built[class]
    end
    local list = {}
    for _, raw in ipairs(Data.classSpells and Data.classSpells[class] or {}) do
        local flags = raw[3] or ""
        local spell = { name = raw[1], tab = raw[2], ranks = {}, class = class }
        for flag in string.gmatch(flags, "%S+") do
            if flag == "T" then spell.talent = true
            elseif flag == "N" then spell.new = true
            elseif flag == "C" then spell.changed = true
            elseif flag == "A" then spell.side = "Alliance"
            elseif flag == "H" then spell.side = "Horde"
            elseif string.sub(flag, 1, 2) == "R:" then spell.race = string.sub(flag, 3)
            end
        end
        local flat = raw[4]
        for i = 1, #flat, 4 do
            spell.ranks[#spell.ranks + 1] = { rank = flat[i], id = flat[i + 1], level = flat[i + 2], cost = flat[i + 3], spell = spell }
        end
        list[#list + 1] = spell
    end
    for _, raw in ipairs(Data.proficiencies[class] or {}) do
        local spell = { name = raw[1], tab = raw[4], ranks = {}, class = class, proficiency = true }
        spell.ranks[1] = { rank = 1, id = raw[2], level = raw[3], cost = 0, spell = spell }
        list[#list + 1] = spell
    end
    built[class] = list
    return list
end

function Class.Spell(name, class)
    for _, spell in ipairs(Class.Spells(class)) do
        if spell.name == name then
            return spell
        end
    end
    return nil
end

------------------------------------------------------------------------
-- The character
------------------------------------------------------------------------
function Class:PlayerLevel()
    local level = ns.Readable(UnitLevel, "player")
    return level and readableNumber(level[1]) or nil
end

function Class:Faction()
    local faction = ns.Readable(UnitFactionGroup, "player")
    return faction and ns.ReadableString(faction[1]) or nil
end

function Class:Race()
    local race = ns.Readable(UnitRace, "player")
    if not race then
        return nil, nil
    end
    return ns.ReadableString(race[1]), ns.ReadableString(race[2])
end

-- whether this character's race and faction get the spell at all (Forever's racial priest spells, a
-- faction's portals)
function Class:ForMe(spell)
    if not self:Own() then
        return true -- another class: every race's spells, each tagged with its race
    end
    if spell.race then
        local name, file = self:Race()
        if not name and not file then
            return true -- not known: shown
        end
        local wanted = string.gsub(spell.race, "%s+", "")
        return name == spell.race or file == wanted or (file and string.gsub(file, "%s+", "") == wanted) or false
    end
    if spell.side then
        local faction = self:Faction()
        return not faction or faction == spell.side
    end
    return true
end

------------------------------------------------------------------------
-- What is known
------------------------------------------------------------------------
-- the names in the character's spellbook (talents are found by name: a talent's first rank is not in the
-- trainer's table)
Class.book = nil

function Class:ReadBook()
    local names = {}
    local api = C_SpellBook
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    local lines = api and ns.Readable(api.GetNumSpellBookSkillLines)
    lines = lines and readableNumber(lines[1]) or 0
    local count = 0
    for line = 1, lines do
        local info = ns.Readable(api.GetSpellBookSkillLineInfo, line)
        info = info and info[1]
        if type(info) == "table" then
            local offset, items = readableNumber(info.itemIndexOffset) or 0, readableNumber(info.numSpellBookItems) or 0
            for index = offset + 1, offset + items do
                local item = ns.Readable(api.GetSpellBookItemInfo, index, bank)
                item = item and item[1]
                local name = type(item) == "table" and ns.ReadableString(item.name) or nil
                if name then
                    names[name] = true
                    count = count + 1
                end
            end
        end
    end
    if count > 0 then
        Class.book = names
    end
    return count
end

local function playerSpell(id, mine)
    if type(id) ~= "number" or (not mine and not Class:Own()) then
        return false -- another class's spells are none of this character's
    end
    for _, fn in ipairs({ IsPlayerSpell, IsSpellKnown }) do
        if type(fn) == "function" then
            local answer = ns.Readable(fn, id)
            if answer and answer[1] == true then
                return true
            end
        end
    end
    return ns.cdb and ns.cdb.trained and ns.cdb.trained[id] and true or false
end
Class.PlayerSpell = playerSpell

-- the rank is known, or a higher one is (the trainer never asks for the ranks below again)
-- the highest rank of a spell the character has, asked once a frame: a render sums every rank of every
-- spell twice, and each question is a call into the client
local highestMemo, memoAt = {}, nil
function Class.Forget()
    highestMemo, memoAt = {}, nil
end

function Class:HighestKnown(spell)
    local at = type(GetTime) == "function" and GetTime() or nil
    if at ~= memoAt or at == nil then
        highestMemo, memoAt = {}, at
    end
    local known = highestMemo[spell]
    if known then
        return known
    end
    local highest = 0
    for _, r in ipairs(spell.ranks) do
        if r.rank > highest and playerSpell(r.id) then
            highest = r.rank
        end
    end
    highestMemo[spell] = highest
    return highest
end

function Class:RankKnown(rank)
    return self:HighestKnown(rank.spell) >= rank.rank
end

-- a talent's ranks count once you have the talent: any of its ranks, or its name in your spellbook
function Class:HasTalent(spell)
    if not spell.talent or not self:Own() then
        return true
    end
    if self:HighestKnown(spell) > 0 then
        return true
    end
    if Class.book and Class.book[spell.name] then
        return true
    end
    local info = C_Spell and ns.Readable(C_Spell.GetSpellInfo, spell.name)
    info = info and info[1]
    return type(info) == "table" and readableNumber(info.spellID) ~= nil
end

------------------------------------------------------------------------
-- Levels and prices: the trainer's window wins
------------------------------------------------------------------------
local function corrected(name, rank)
    local byClass = ns.db and ns.db.trainer and ns.db.trainer[Class:Viewing()]
    local entry = byClass and byClass[name .. ":" .. (rank or 1)]
    return type(entry) == "table" and entry or nil
end

function Class:Level(rank)
    local entry = corrected(rank.spell.name, rank.rank)
    return entry and entry.level or rank.level
end

function Class:Cost(rank)
    local entry = corrected(rank.spell.name, rank.rank)
    return entry and entry.cost or rank.cost, entry ~= nil
end

------------------------------------------------------------------------
-- Weapon skills and riding
------------------------------------------------------------------------
function Class.Weapons(class)
    class = class or Class:Viewing()
    local list = {}
    local seen = ns.db and type(ns.db.weaponClasses) == "table" and ns.db.weaponClasses or {}
    for _, weapon in ipairs(Data.weapons) do
        if string.find(" " .. weapon.classes .. " ", " " .. tostring(class) .. " ", 1, true)
            or (type(seen[weapon.name]) == "table" and seen[weapon.name][class] == true) then -- a Weapon Master offered it to that class
            list[#list + 1] = weapon
        end
    end
    return list
end

function Class:WeaponKnown(weapon)
    return playerSpell(weapon.spell)
end

function Class:WeaponCost(weapon)
    local entry = corrected(weapon.name, 1)
    return entry and entry.cost or WEAPON_COST, entry ~= nil
end

-- the level a Weapon Master asks for (Polearms: 20) - its window's, once seen
function Class:WeaponLevel(weapon)
    local entry = corrected(weapon.name, 1)
    return entry and entry.level or weapon.level or 1
end

-- the Weapon Masters the table has teaching it, "Name (City)": your side's, or both sides' when the
-- side is not known
function Class:WeaponMasters(weapon, faction)
    local list = {}
    for _, side in ipairs({ "Alliance", "Horde" }) do
        if not Data.weaponMasters[faction] or side == faction then
            for _, master in ipairs(Data.weaponMasters[side]) do
                if string.find("|" .. master[3] .. "|", "|" .. weapon.name .. "|", 1, true) then
                    list[#list + 1] = master[1] .. " (" .. master[2] .. ")"
                end
            end
        end
    end
    return list
end

-- the Weapon Masters known to teach it (read from their windows), else nil
function Class:WeaponTeachers(weapon)
    local list = {}
    for npc, skills in pairs(ns.db and ns.db.weaponMasters or {}) do
        if type(skills) == "table" and skills[weapon.name] then
            list[#list + 1] = npc
        end
    end
    table.sort(list)
    return list
end

-- the class mount that stands in for a riding skill (a paladin's, a warlock's), or nil
function Class:ClassMount(riding, class)
    local mounts = Data.classMounts[class or Class:Viewing()]
    return mounts and mounts[riding.skill] or nil
end

function Class:MountKnown(mount)
    for _, id in ipairs(mount.spells) do
        if playerSpell(id) then
            return true
        end
    end
    return false
end

-- the class mount's price, once a class trainer's window has shown it (nil before)
function Class:MountCost(mount)
    local entry = corrected(mount.name, 1)
    return entry and entry.cost or nil
end

function Class:RidingKnown(riding)
    if playerSpell(riding.spell) then
        return true
    end
    local mount = self:ClassMount(riding)
    if mount and self:MountKnown(mount) then
        return true
    end
    local skill = self:Own() and ns.cdb and ns.cdb.ridingSkill
    return type(skill) == "number" and skill >= riding.skill
end

function Class:RidingCost(riding)
    local entry = corrected(riding.name, 1)
    return entry and entry.cost or riding.cost, entry ~= nil
end

function Class:RidingLevel(riding)
    local entry = corrected(riding.name, 1)
    return entry and entry.level or riding.level
end

-- the Riding skill line, where the client has one (Classic's way of keeping it)
function Class:ReadSkills()
    local count = ns.Readable(GetNumSkillLines)
    count = count and readableNumber(count[1]) or 0
    for index = 1, count do
        local info = ns.Readable(GetSkillLineInfo, index)
        local name = info and ns.ReadableString(info[1])
        if name == "Riding" then
            local rank = readableNumber(info[4])
            if rank and ns.cdb then
                ns.cdb.ridingSkill = rank
            end
        end
    end
end

------------------------------------------------------------------------
-- The sums
------------------------------------------------------------------------
-- { now = { class, talent, weapon, riding, grimoire, total }, all = { ... }, ranks = { now = n, all = n } }:
-- "now" = what can be trained at your level and is not yet; "all" = everything not yet trained, to level 60
function Class:Totals()
    local level = self:PlayerLevel() or 1
    local sums = { now = { class = 0, talent = 0, weapon = 0, riding = 0, grimoire = 0 }, all = { class = 0, talent = 0, weapon = 0, riding = 0, grimoire = 0 },
        count = { now = 0, all = 0 }, known = 0, total = 0 }
    local function add(kind, cost, needs)
        cost = cost or 0
        sums.all[kind] = sums.all[kind] + cost
        sums.count.all = sums.count.all + 1
        if needs <= level then
            sums.now[kind] = sums.now[kind] + cost
            sums.count.now = sums.count.now + 1
        end
    end
    for _, spell in ipairs(Class.Spells()) do
        if self:ForMe(spell) and self:HasTalent(spell) then
            for _, rank in ipairs(spell.ranks) do
                sums.total = sums.total + 1
                if self:RankKnown(rank) then
                    sums.known = sums.known + 1
                else
                    add(spell.talent and "talent" or "class", (self:Cost(rank)), self:Level(rank))
                end
            end
        end
    end
    for _, weapon in ipairs(Class.Weapons()) do
        if not self:WeaponKnown(weapon) then
            add("weapon", (self:WeaponCost(weapon)), self:WeaponLevel(weapon))
        end
    end
    for _, riding in ipairs(Data.riding) do
        if not self:RidingKnown(riding) then
            -- a paladin's or warlock's class mount stands in for it: its price once a trainer has shown it
            local mount = self:ClassMount(riding)
            local mountCost = mount and self:MountCost(mount)
            if mountCost then
                add("riding", mountCost, mount.level)
            else
                add("riding", (self:RidingCost(riding)), self:RidingLevel(riding))
            end
        end
    end
    -- a warlock's grimoires are bought with gold too
    if Class:Viewing() == "WARLOCK" and ns.Lookup and ns.Known then
        for _, ability in ipairs(ns.Lookup.AbilitiesOf("WARLOCK")) do
            for _, r in ipairs(ability.ranks) do
                if not r.innate and ns.Known:Status(ability.name, r.rank) ~= "known" then
                    add("grimoire", ns.Known:Price(ability, r.rank) or r.price or 0, r.level or 1)
                end
            end
        end
    end
    for _, key in ipairs({ "now", "all" }) do
        local t = sums[key]
        t.total = t.class + t.talent + t.weapon + t.riding + t.grimoire
    end
    return sums
end

------------------------------------------------------------------------
-- A trainer's window (not Beast Training): its levels, prices and what it calls used
------------------------------------------------------------------------
local TYPES = { available = true, unavailable = true, used = true }

-- name, rank, type out of a service's returns, whichever order the client gives them in
local function service(index)
    local info = ns.Readable(GetTrainerServiceInfo, index)
    local name = info and ns.ReadableString(info[1])
    if not name then
        return nil
    end
    local rank, kind
    for i = 2, 6 do
        local value = ns.ReadableString(info[i])
        if value then
            if TYPES[value] then
                kind = kind or value
            elseif not rank then
                rank = tonumber(string.match(value, "^%a+ (%d+)$") or "")
            end
        end
    end
    local level = type(GetTrainerServiceLevelReq) == "function" and ns.Readable(GetTrainerServiceLevelReq, index)
    level = level and readableNumber(level[1]) or readableNumber(info[4])
    local cost = ns.Readable(GetTrainerServiceCost, index)
    cost = cost and readableNumber(cost[1]) or nil
    return { name = name, rank = rank, type = kind, level = level, cost = cost }
end

-- The rank a service is. The window names it ("Rank 4") - but not at once: the rank's text arrives a
-- moment after the window opens, and until then the service has none. Such a service was once taken for
-- rank 1 and its level and price written over rank 1's (his saved file, 2026-11-28: Corruption "rank 1"
-- at level 54, 46 such entries over three classes). So a service without a rank text is told by its
-- level - the one rank of that spell the table has at that level - and when that does not settle it,
-- it is not written down at all; the window's next update brings the text.
local function rankOf(name, rankNumber, level)
    local spell = Class.Spell(name, ns.class)
    if not spell then
        return nil
    end
    if rankNumber then
        for _, r in ipairs(spell.ranks) do
            if r.rank == rankNumber then
                return r
            end
        end
        return nil
    end
    if #spell.ranks == 1 then
        return spell.ranks[1]
    end
    local found
    for _, r in ipairs(spell.ranks) do
        if r.level == level then
            if found then
                return nil, spell -- two ranks at one level: it cannot be told
            end
            found = r
        end
    end
    return found, spell
end

-- What the reader above left in the saved file before it knew better: an entry whose level is not its
-- rank's but exactly another rank's of the same spell was that other rank's service. It goes to the
-- rank it belongs to, unless that rank has an entry of its own. Every class's entries, once, at login.
function Class.RepairTrainer(db)
    local moved, dropped = 0, 0
    for class, seen in pairs(type(db) == "table" and type(db.trainer) == "table" and db.trainer or {}) do
        if type(seen) == "table" and Data.classSpells and Data.classSpells[class] then
            local fixes = {}
            for key, entry in pairs(seen) do
                local name, rankNumber = string.match(tostring(key), "^(.*):(%d+)$")
                rankNumber = tonumber(rankNumber)
                local spell = name and Class.Spell(name, class)
                local level = type(entry) == "table" and entry.level or nil
                if spell and level then
                    local mine, other, several
                    for _, r in ipairs(spell.ranks) do
                        if r.rank == rankNumber then
                            mine = r
                        end
                        if r.level == level then
                            several = other ~= nil
                            other = r
                        end
                    end
                    if mine and mine.level ~= level and other and not several then
                        fixes[#fixes + 1] = { from = key, to = name .. ":" .. other.rank, entry = entry }
                    end
                end
            end
            for _, fix in ipairs(fixes) do
                seen[fix.from] = nil
                if seen[fix.to] == nil then
                    seen[fix.to] = fix.entry
                    moved = moved + 1
                else
                    dropped = dropped + 1
                end
            end
        end
    end
    return moved, dropped
end

local function weaponNamed(name)
    for _, weapon in ipairs(Data.weapons) do
        if weapon.name == name then
            return weapon
        end
    end
    return nil
end

local function ridingNamed(name)
    for _, riding in ipairs(Data.riding) do
        if riding.name == name then
            return riding
        end
    end
    for _, mounts in pairs(Data.classMounts) do
        for _, mount in pairs(mounts) do
            if mount.name == name then
                return { name = name, spell = mount.spells[1] }
            end
        end
    end
    return nil
end

function Class:ReadTrainer()
    if ns.Known and ns.Known.AtPetTrainer and ns.Known.AtPetTrainer() then
        return false -- Beast Training: Known.lua's
    end
    local count = ns.Readable(GetNumTrainerServices)
    count = count and readableNumber(count[1]) or 0
    if count == 0 then
        return false
    end
    local db, cdb = ns.db, ns.cdb
    db.trainer[ns.class] = db.trainer[ns.class] or {}
    local mine = db.trainer[ns.class]
    local npc = ns.Readable(UnitName, "npc")
    npc = npc and ns.ReadableString(npc[1]) or "a trainer"
    local read = { spells = 0, weapons = 0, riding = 0, used = 0, unranked = 0 }
    for index = 1, count do
        local s = service(index)
        if s then
            local rank, spell = rankOf(s.name, s.rank, s.level)
            local weapon, riding = weaponNamed(s.name), ridingNamed(s.name)
            if not rank and spell then
                read.unranked = read.unranked + 1 -- a spell of ours whose rank could not be told (yet)
            end
            local key = s.name .. ":" .. (rank and rank.rank or s.rank or 1)
            if rank or weapon or riding then
                local entry = mine[key] or {}
                if s.cost then entry.cost = s.cost end
                if s.level and s.level > 0 then entry.level = s.level end
                entry.at = now()
                mine[key] = entry
                if s.type == "used" then
                    local id = rank and rank.id or weapon and weapon.spell or riding and riding.spell
                    cdb.trained[id] = true
                    read.used = read.used + 1
                end
            end
            if rank then
                read.spells = read.spells + 1
            elseif weapon then
                read.weapons = read.weapons + 1
                db.weaponMasters[npc] = db.weaponMasters[npc] or {}
                db.weaponMasters[npc][weapon.name] = true
                -- offered to a class the table does not give it to: the window knows better (Forever
                -- changed two of these lists already)
                if not string.find(" " .. weapon.classes .. " ", " " .. tostring(ns.class) .. " ", 1, true) then
                    db.weaponClasses = type(db.weaponClasses) == "table" and db.weaponClasses or {}
                    db.weaponClasses[weapon.name] = type(db.weaponClasses[weapon.name]) == "table" and db.weaponClasses[weapon.name] or {}
                    db.weaponClasses[weapon.name][ns.class] = true
                end
            elseif riding then
                read.riding = read.riding + 1
            end
        end
    end
    if read.spells + read.weapons + read.riding == 0 then
        return false
    end
    Class.Forget()
    cdb.classTrainerAt = now()
    Class.lastTrainer = { at = cdb.classTrainerAt, npc = npc, read = read, services = count }
    ns:Log("class trainer", { npc = npc, services = count, spells = read.spells, weapons = read.weapons, riding = read.riding, used = read.used, unranked = read.unranked })
    ns:Fire("KNOWN_CHANGED")
    return true
end

function Class:Describe()
    local totals = self:Totals()
    return {
        class = ns.class, view = Class.view, spells = #Class.Spells(), level = self:PlayerLevel(), faction = self:Faction(), race = (self:Race()),
        book = Class.book and true or false, known = totals.known, ranks = totals.total,
        trainNow = totals.now.total, trainAll = totals.all.total, lastTrainer = Class.lastTrainer,
        tooltipHooked = hooked, tooltip = Class.tipStats,
    }
end

------------------------------------------------------------------------
-- The game's spell tooltip: a line when a higher rank can be trained
------------------------------------------------------------------------
-- The user, 2026-11-12: "also add something to the tooltip of a spell if you can train a higher version".
-- TooltipDataProcessor.AddTooltipPostCall is Blizzard's hook for addons (AKForeverTooltip adds its spell
-- line the same way): it runs after Blizzard built the tooltip; we only AddLine plain strings to
-- GameTooltip - never SetOwner, Show, Hide or ClearLines. A secret spell id is no spell to us.
-- '/aktr tooltip off' turns it off.
local byId -- [spell id] = rank of the character's own class

local function ownRank(id)
    if not byId or byId.class ~= ns.class then
        byId = { class = ns.class }
        for _, spell in ipairs(Class.Spells(ns.class)) do
            for _, r in ipairs(spell.ranks) do
                byId[r.id] = r
            end
        end
    end
    return byId[id]
end

-- the spell of a tooltip: by its rank's id, else by its name (a talent's first rank is in no trainer list)
local function spellOf(id)
    local rank = ownRank(id)
    if rank then
        return rank.spell
    end
    local name = C_Spell and ns.Readable(C_Spell.GetSpellName, id)
    name = name and ns.ReadableString(name[1])
    return name and Class.Spell(name, ns.class) or nil
end

Class.tipStats = { seen = 0, lines = 0 }

-- the line for a spell id, or nil: { text, r, g, b }
function Class.TipLine(id)
    local spell = spellOf(id)
    if not spell then
        return nil
    end
    local highest = 0
    for _, r in ipairs(spell.ranks) do
        if r.rank > highest and playerSpell(r.id, true) then
            highest = r.rank
        end
    end
    if highest == 0 then
        if ownRank(id) then
            return nil -- a rank this character does not have (a trainer's list, a link): nothing to add
        end
        -- a free first rank, or a talent's: the tooltip's spell is the rank below the trainer's first
        highest = (spell.ranks[1].rank > 1) and (spell.ranks[1].rank - 1) or 0
        if highest == 0 then
            return nil -- not a spell this character has: the tooltip is someone else's business
        end
    end
    local nextRank
    for _, r in ipairs(spell.ranks) do
        if r.rank > highest then
            nextRank = r
            break
        end
    end
    if not nextRank then
        return nil
    end
    local entry = ns.db and ns.db.trainer and ns.db.trainer[ns.class] and ns.db.trainer[ns.class][spell.name .. ":" .. nextRank.rank]
    local level = type(entry) == "table" and entry.level or nextRank.level
    local cost = type(entry) == "table" and entry.cost or nextRank.cost
    local money = ns.Window and ns.Window.Money and ns.Window.Money(cost) or tostring(cost)
    local playerLevel = Class:PlayerLevel()
    if not playerLevel or level <= playerLevel then
        return { "Rank " .. nextRank.rank .. " can be trained now (" .. money .. ")", 1, 0.82, 0 }
    end
    return { "Rank " .. nextRank.rank .. " at level " .. level .. " (" .. money .. ")", 0.6, 0.6, 0.6 }
end

-- The user, 2026-11-12: "also have something in the tooltip if you have a higher trained version (so you
-- aren't accidentally downranking)". The line for a rank below the highest one known, or nil.
-- `shown`: the rank number the tooltip itself names, when the id is not that rank's (a macro's tooltip).
function Class.DownrankLine(id, shown)
    local spell = spellOf(id)
    if not spell then
        return nil
    end
    local tipRank = ownRank(id)
    -- an id in no trainer list but of a spell by its name: the free first rank (or a talent's), below the trainer's first
    local rankNumber = shown or (tipRank and tipRank.rank) or (spell.ranks[1].rank - 1)
    if rankNumber < 1 then
        return nil
    end
    local highest = 0
    for _, r in ipairs(spell.ranks) do
        if r.rank > highest and playerSpell(r.id, true) then
            highest = r.rank
        end
    end
    if highest <= rankNumber then
        return nil
    end
    return { "Lower rank - you know Rank " .. highest, 1, 0.5, 0.25 }
end

-- every line for a spell id, in order: the lower-rank warning, then what can be trained
function Class.TipLines(id, shown)
    local lines = {}
    lines[#lines + 1] = Class.DownrankLine(id, shown)
    lines[#lines + 1] = Class.TipLine(id)
    return lines
end

-- `shown` (a macro's tooltip only): the rank number the tooltip names - see A LOWER RANK below
function Class.AddToTooltip(tooltip, data, shown)
    if tooltip ~= GameTooltip or not ns:GetOption("tooltip") then
        return
    end
    local id = type(data) == "table" and data.id or nil
    if ns.IsSecret(id) or type(id) ~= "number" then
        return
    end
    Class.tipStats.seen = Class.tipStats.seen + 1
    for _, line in ipairs(Class.TipLines(id, type(shown) == "number" and shown or nil)) do
        tooltip:AddLine(line[1], line[2], line[3], line[4])
        Class.tipStats.lines = Class.tipStats.lines + 1
    end
end

-- A MACRO on an action button (#showtooltip) is its own kind of tooltip, not a spell one (the user,
-- 2026-11-13: "i'm not seeing the 'rank 8 at xxxx' when the tooltip is on a macro #showtooltip").
-- AKForeverTooltip met this first (2026-11-07) and found the way, ported here: the data's id is a small
-- number - a macro index or an action slot - so every route offers a candidate spell and the first one the
-- tooltip's own lines name wins:
--   * the button's action (GetActionInfo: a "spell" subtype carries the spell's id, else the macro's index
--     for GetMacroSpell);
--   * the data's id as a macro index (GetMacroSpell), and as an action slot (GetActionInfo);
--   * a line that is a spell's name (C_Spell.GetSpellInfo).
-- When the lines say nothing readable, the first candidate stands. Every answer through the secret check.
--
-- A LOWER RANK (the user, 2026-11-15: "when i have a macro for a downranked spell i'm still seeing the
-- tooltip information for the highest rank available"). AKForeverTooltip's report of that evening: the
-- macro's tooltip read "Chain Heal", "Rank 1", "255 Mana" - the client shows the rank the macro casts - but
-- no button slot and no macro index answered, so the spell came by its name, and a name finds the highest
-- rank you know: no "Lower rank" warning on the very macro that downranks. So the rank the tooltip itself
-- names ("Rank 1", on a line of its own or beside the name) is the rank the warning goes by.
local function first(fn, ...)
    local answer = type(fn) == "function" and ns.Readable(fn, ...)
    return answer and answer[1], answer and answer[2], answer and answer[3]
end

local function spellOfSlot(slot)
    local kind, actionID, subType = first(GetActionInfo, slot)
    if kind == "macro" and type(actionID) == "number" then
        if subType == "spell" then
            return actionID
        end
        local spellID = first(GetMacroSpell, actionID)
        return type(spellID) == "number" and spellID or nil
    elseif kind == "spell" and type(actionID) == "number" then
        return actionID
    end
    return nil
end

local function textsOf(lines)
    local out = {}
    for _, line in ipairs(type(lines) == "table" and lines or {}) do
        if type(line) == "table" then
            for _, t in ipairs({ line.leftText, line.rightText }) do
                t = ns.ReadableString(t)
                if t and t ~= "" then
                    out[#out + 1] = t
                end
            end
        end
    end
    return out
end

function Class.MacroSpell(tooltip, data)
    local id = type(data) == "table" and data.id or nil
    id = not ns.IsSecret(id) and type(id) == "number" and id or nil
    local texts = textsOf(type(data) == "table" and data.lines or nil)
    local candidates = {}
    local function offer(spellID)
        if type(spellID) == "number" then
            candidates[#candidates + 1] = spellID
        end
    end
    local owner = first(tooltip.GetOwner, tooltip)
    local slot = type(owner) == "table" and rawget(owner, "action") or nil
    if type(slot) ~= "number" and type(owner) == "table" and type(owner.GetAttribute) == "function" then
        slot = tonumber((first(owner.GetAttribute, owner, "action")))
    end
    if type(slot) == "number" then
        offer(spellOfSlot(slot))
    end
    if id then
        offer((first(GetMacroSpell, id)))
        offer(spellOfSlot(id))
    end
    local getInfo = C_Spell and C_Spell.GetSpellInfo
    for _, t in ipairs(texts) do
        local info = #t <= 40 and first(getInfo, t)
        if type(info) == "table" and type(info.spellID) == "number" then
            offer(info.spellID)
            break
        end
    end
    local getName = C_Spell and C_Spell.GetSpellName
    for _, spellID in ipairs(candidates) do
        local name = ns.ReadableString((first(getName, spellID)))
        for _, t in ipairs(texts) do
            if name and t == name then
                return spellID
            end
        end
    end
    if #texts == 0 then
        return candidates[1]
    end
    return nil
end

function Class.AddToMacroTooltip(tooltip, data)
    if tooltip ~= GameTooltip or not ns:GetOption("tooltip") then
        return
    end
    local spellID = Class.MacroSpell(tooltip, data)
    if spellID then
        Class.tipStats.macros = (Class.tipStats.macros or 0) + 1
        local shown
        for _, t in ipairs(textsOf(type(data) == "table" and data.lines or nil)) do
            shown = tonumber(string.match(t, "^Rank (%d+)$"))
            if shown then
                break
            end
        end
        Class.tipStats.macroRank = shown -- the last macro's rank, for the report
        Class.AddToTooltip(tooltip, { id = spellID }, shown)
    end
end

local hooked = false
local function hookTooltip()
    local kinds = Enum and Enum.TooltipDataType
    if hooked or not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and kinds and kinds.Spell ~= nil) then
        return
    end
    TooltipDataProcessor.AddTooltipPostCall(kinds.Spell, function(tooltip, data)
        ns.SafeCall(Class.AddToTooltip, tooltip, data)
    end)
    if kinds.Macro ~= nil then
        TooltipDataProcessor.AddTooltipPostCall(kinds.Macro, function(tooltip, data)
            ns.SafeCall(Class.AddToMacroTooltip, tooltip, data)
        end)
    end
    hooked = true
end

ns:RegisterCommand("tooltip", "'on' (default): a spell's tooltip says when a higher rank can be trained; 'off': it does not", function(rest)
    local word = string.lower(rest or "")
    if word ~= "on" and word ~= "off" then
        ns:Print("usage: /aktr tooltip on | off   (now: " .. (ns:GetOption("tooltip") and "on" or "off") .. ")")
        return
    end
    ns:SetOption("tooltip", word == "on")
    ns:Print("spell tooltips: " .. (word == "on" and "say when a higher rank can be trained." or "left alone."))
end)

local function readAll()
    Class.Forget()
    Class:ReadBook()
    Class:ReadSkills()
end

ns:Listen("LOGIN", function()
    hookTooltip()
    local moved, dropped = Class.RepairTrainer(ns.db)
    if moved + dropped > 0 then
        Class.repaired = { moved = moved, dropped = dropped }
        ns:Log("trainer entries put right", { moved = moved, dropped = dropped })
    end
    readAll()
end)
for _, event in ipairs({ "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED" }) do
    ns:On(event, function()
        readAll()
        ns:Fire("KNOWN_CHANGED")
    end)
end
for _, event in ipairs({ "TRAINER_SHOW", "TRAINER_UPDATE" }) do
    ns:On(event, function()
        Class:ReadTrainer()
    end)
end
