-- Scenario tests for AKForeverBeastTraining: lua tests/run.lua  (from the addon's folder)
package.path = "tests/?.lua;" .. package.path
local Mock = require("wowmock")

local passed, failures = 0, {}

local function check(condition, message)
    if not condition then
        error(message or "check failed", 2)
    end
end

local function equal(actual, expected, message)
    if actual ~= expected then
        error((message and (message .. ": ") or "") .. "expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end

local function scenario(name, fn)
    local ok, err = xpcall(fn, debug.traceback)
    if ok and #Mock.errors > 0 then
        ok, err = false, "the addon raised an error: " .. tostring(Mock.errors[1])
    end
    if ok then
        passed = passed + 1
        Mock.realPrint("  ok    " .. name)
    else
        failures[#failures + 1] = name
        Mock.realPrint("  FAIL  " .. name .. "\n          " .. tostring(err):gsub("\n", "\n          "))
    end
end

local function start(options)
    local ns, state = Mock.install(options)
    Mock.login()
    return ns, state
end

local function printed(text)
    for _, line in ipairs(Mock.printed) do
        if line:find(text, 1, true) then
            return true
        end
    end
    return false
end

local function has(list, text)
    for _, line in ipairs(list) do
        if line:find(text, 1, true) then
            return true
        end
    end
    return false
end

-- a Beast Training as a level 30 hunter with a few ranks would see it
local TRAINING = {
    { name = "Bite", sub = "Rank 1", type = "used", cost = 1, level = 1 },
    { name = "Bite", sub = "Rank 2", type = "used", cost = 4, level = 8 },
    { name = "Bite", sub = "Rank 3", type = "available", cost = 7, level = 16 },
    { name = "Growl", sub = "Rank 1", type = "used", cost = 0, level = 1 },
    { name = "Growl", sub = "Rank 3", type = "available", cost = 0, level = 20 },
    { name = "Claw", sub = "", type = "unavailable", cost = 1, level = 1 },
    { name = "Great Stamina", sub = "Rank 2", type = "available", cost = 10, level = 12 },
}

------------------------------------------------------------------------
Mock.realPrint("AKForeverBeastTraining scenarios")

scenario("the data: thirty abilities, ranks in order, every family named, every teacher of a known family", function()
    local ns = start()
    local Data, Lookup = ns.Data, ns.Lookup
    local counts = Lookup.Counts()
    equal(counts.abilities, 30); equal(counts.ranks, 145); check(counts.teaching >= 290, "teaching entries: " .. counts.teaching)
    check(counts.beasts >= 465, "beasts: " .. counts.beasts); equal(counts.families, 19, "nineteen families: the seventeen with beasts, foxes and core hounds")
    local families = {}
    for _, family in ipairs(Lookup.familyList) do
        families[family] = true
    end
    for _, ability in ipairs(Data.abilities) do
        check(ability.name ~= "" and ability.key ~= "", "an ability has a name")
        local last = 0
        for _, r in ipairs(ability.ranks) do
            check(r.rank > last, ability.name .. ": ranks in order"); last = r.rank
            check(type(r.level) == "number" and type(r.cost) == "number", ability.name .. " " .. r.rank .. ": level and cost")
            check(r.trainer or r.unknown or r.beasts, ability.name .. " " .. r.rank .. ": a source")
            for _, beast in ipairs(r.beasts or {}) do
                check(families[beast[2]], ability.name .. " " .. r.rank .. ": " .. beast[1] .. " is a " .. tostring(beast[2]))
                check(beast[3] <= beast[4], beast[1] .. ": levels in order")
            end
        end
        if not ability.all then
            check(#ability.families > 0, ability.name .. " names its families")
            for _, family in ipairs(ability.families) do
                check(families[family], ability.name .. ": family " .. family)
            end
        end
    end
    for name, beast in pairs(Data.beasts) do
        check(families[beast.family], name .. " is a " .. tostring(beast.family))
    end
    -- the indexes
    local teachers = Lookup.Teachers("Bite", 1)
    equal(teachers[1].name, "Ragged Scavenger", "the lowest-level teacher first"); equal(teachers[1].min, 2); equal(teachers[1].zone, "Tirisfal Glades")
    equal(#teachers, 12)
    equal(Lookup.Family("wolves"), "Wolf"); equal(Lookup.Family("Cat"), "Cat"); equal(Lookup.Family("birds of prey"), "Bird of Prey"); equal(Lookup.Family("gnome"), nil)
    equal(Lookup.Beast("ragged scavenger").family, "Wolf"); check(type(Lookup.Beast("Ragged Scavenger").id) == "number", "a creature id")
    equal(Lookup.BeastById(Lookup.Beast("Ragged Scavenger").id).name, "Ragged Scavenger")
    check(Lookup.Beast("Stranglethorn Tiger"), "a beast only Petopia's rank lists know is in the table too")
    check(has(Lookup.families.Wolf, "Furious Howl") and has(Lookup.families.Wolf, "Growl") and has(Lookup.families.Wolf, "Bite"), "wolves: their own and everybody's")
    check(has(Lookup.families.Cat, "Prowl") and not has(Lookup.families.Cat, "Furious Howl"), "cats prowl, cats do not howl")
    equal(Lookup.families.Wolf[1], "Bite", "the family's own first, sorted")
    local knows = Lookup.Knows(Lookup.Beast("Ragged Scavenger"))
    equal(knows[1].ability, "Bite"); equal(knows[1].rank, 1)
    equal(#Lookup.FindBeasts("ragged", 10) >= 2, true); equal(Lookup.FindBeasts("", 10)[1], nil)
    equal(Lookup.Ability("greatstamina").name, "Great Stamina", "an ability by its key"); equal(Lookup.Ability("Bite").key, "bite")
end)

scenario("before Beast Training has been read, every rank says so", function()
    local ns = start()
    equal(ns.Known:EverRead(), false)
    equal(ns.Known:Status("Bite", 1), "open"); equal(ns.Known:Status("Growl", 1), "open")
    Mock.slash("")
    check(ns.Window.window:IsShown(), "the window opens on '/abt' alone")
    check(ns.Window.widgets.info:GetText():find("Open Beast Training once", 1, true), ns.Window.widgets.info:GetText())
    check(has(Mock.rows(), "+ Bite") and has(Mock.rows(), "8 ranks"), "the abilities are listed with their rank counts")
end)

scenario("Beast Training read: the ranks it lists are what you have learned - kept, with the points; it lists only the family at your side", function()
    local ns = start()
    local Known = ns.Known
    Mock.pet({ name = "Raptor", level = 30, family = "Raptor", spells = {} })
    Mock.trainer({}, { total = 21, used = 5 })
    equal(Known:EverRead(), false, "the window before its list arrived is not a read"); equal(Known.counts.emptyTrainerReads, 1)
    Mock.trainer(TRAINING, { total = 21, used = 5 })
    equal(Known:EverRead(), true)
    equal(Known:Learned("Bite", 1), true); equal(Known:Learned("Bite", 3), true, "available or used, it is learned"); equal(Known:Learned("Bite", 4), false)
    equal(Known:Learned("Claw", 1), true, "no rank text: rank one"); equal(Known:Learned("Growl", 3), true); equal(Known:Learned("Growl", 2), false)
    equal(Known:Status("Bite", 3), "known"); equal(Known:Status("Bite", 4), "missing", "a beast teaches it, you have not learned it")
    equal(Known:Status("Growl", 2), "trainer", "the pet trainer sells it")
    equal(Known:Status("Web", 1), "unseen", "a spider's ability: no spider's list has been seen"); equal(Known:Status("Thunderstomp", 4), "unseen")
    equal(Known:Status("Lightning Breath", 3), "unseen", "the user's case: a raptor's Beast Training never names Lightning Breath")
    equal(Known:FamilySeen("Bite"), true, "a raptor learns Bite: its list said"); equal(Known:FamilySeen("Growl"), true, "every family's")
    equal(ns.cdb.seenFamilies.Raptor ~= nil, true); equal(Known.lastTrainer.family, "Raptor")
    equal(Known:HighestLearned("Bite"), 3); equal(Known:HighestLearned("Prowl"), 0)
    local total, used = Known:Points()
    equal(total, 21); equal(used, 5)
    equal(ns.cdb.learned.Bite[3].cost, 7); equal(ns.cdb.learned.Bite[3].level, 16); equal(ns.cdb.learned.Bite[3].status, "available")
    equal(Known.lastTrainer.services[1].rank, 1); equal(#Known.lastTrainer.services, 7)
    -- a later visit adds; nothing is forgotten
    Mock.leaveTrainer()
    Mock.trainer({ { name = "Bite", sub = "Rank 4", type = "available", cost = 10, level = 24 } }, { total = 30, used = 12 })
    equal(Known:Learned("Bite", 4), true); equal(Known:Learned("Bite", 3), true); equal(Known.counts.trainerReads, 2)
    -- a trainer that is not the pet trainer is not read
    Mock.leaveTrainer()
    Mock.state.trainerType = 0
    Mock.state.services = { { name = "Aspect of the Hawk", sub = "Rank 9" } }
    Mock.fire("TRAINER_SHOW")
    equal(Known:Learned("Aspect of the Hawk", 9), false); equal(Known.counts.trainerReads, 2)
    Mock.leaveTrainer()
    -- with the wind serpent out, its list shows up - and Lightning Breath 3 with it
    Mock.pet({ name = "Zappy", level = 30, family = "Wind Serpent", spells = {} })
    Mock.trainer({ { name = "Lightning Breath", sub = "Rank 3", type = "available", cost = 10, level = 24 }, { name = "Growl", sub = "Rank 1", type = "used", cost = 0, level = 1 } })
    equal(Known:Status("Lightning Breath", 3), "known"); equal(Known:Status("Lightning Breath", 4), "missing", "the family seen now: not learned, and a beast teaches it")
    equal(Known:Status("Lightning Breath", 6), "nobody", "nobody known to teach rank 6")
    Mock.leaveTrainer()
    Mock.pet({ name = "Legs", level = 20, family = "Spider", spells = {} })
    Mock.trainer({ { name = "Growl", sub = "Rank 1", type = "used", cost = 0, level = 1 } })
    equal(Known:Status("Web", 1), "nobody", "a spider's list seen, Web not in it, no beast known to teach it")
    Mock.leaveTrainer()
    Mock.pet({ name = "Raptor", level = 30, family = "Raptor", spells = {} })
    -- the window colours the ranks
    Mock.slash("")
    check(has(Mock.rows(), "+ Bite") and has(Mock.rows(), "4 of 8 known"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "+ Growl") and has(Mock.rows(), "2 of 7 known"))
    check(has(Mock.rows(), "+ Web") and has(Mock.rows(), "none of 5"))
    check(has(Mock.rows(), "+ Prowl") and has(Mock.rows(), "not seen yet, 3 ranks"), "a cat's ability, no cat's list seen: " .. table.concat(Mock.rows(), "\n"))
    check(ns.Window.widgets.info:GetText():find("18", 1, true) and ns.Window.widgets.info:GetText():find("Beast Training read", 1, true), ns.Window.widgets.info:GetText())
    -- and the learned ranks are the character's, kept in the saved file
    local db = AKForeverBeastTrainingDB
    equal(db.chars["Purr Gola - ClassicBetaPvE"].learned.Bite[4].cost, 10)
    ns = start({ db = db })
    equal(ns.Known:Learned("Bite", 4), true, "kept"); equal(ns.Known:EverRead(), true); equal(ns.Known:FamilySeen("Lightning Breath"), true, "the families seen are kept too")
    -- the first build's beast table came from pets that were not freshly tamed: forgotten on the way to schema 2
    equal(db.schema, 2)
    db.schema = 1
    db.beasts = { Raptor = { knows = { Growl = { [3] = true } } } }
    ns = start({ db = db })
    equal(db.beasts.Raptor, nil, "forgotten"); equal(db.schema, 2)
end)

scenario("the pet at your side: its spellbook; a pet first seen well after the addon arrived was freshly tamed, and what it knows the beast knew", function()
    local ns, state = start()
    local Known = ns.Known
    -- a pet from before the addon: seen at once, it teaches nothing (it may carry what you taught it)
    Mock.pet({ name = "Oldie", level = 30, family = "Raptor", spells = { { name = "Bite", sub = "Rank 4", id = 17256 }, { name = "Growl", sub = "Rank 4", id = 14917 } } })
    equal(Known.pet.knows.Bite[4], true); equal(AKForeverBeastTrainingDB.beasts.Oldie, nil, "not taken for a beast's own knowledge")
    equal(ns.cdb.pets.Oldie.fresh, nil)
    Mock.advance(120)
    Mock.pet({ name = "Ragged Scavenger", level = 3, family = "Wolf", guid = "Pet-0-1-2-3-1509-00AA",
        spells = { { name = "Bite", sub = "Rank 1", id = 17253 }, { name = "Growl", sub = "Rank 1", id = 2649 }, { name = "Attack", sub = "", id = 6603 } } })
    equal(Known.pet.name, "Ragged Scavenger"); equal(Known.pet.family, "Wolf"); equal(Known.pet.id, 1509)
    equal(Known.pet.knows.Bite[1], true); equal(Known.pet.knows.Growl[1], true); equal(Known.pet.knows.Attack, nil, "only the trainable abilities")
    equal(Known:PetHas("Bite", 1), true); equal(Known:Status("Bite", 1), "pet", "your pet has it; you have not learned it (no Beast Training read)")
    equal(Known:Status("Bite", 4), "owned", "Oldie has it"); equal(Known:OwnedBy("Bite", 4), "Oldie")
    equal(ns.cdb.pets["Ragged Scavenger"].knows.Bite[1], true); equal(ns.cdb.pets["Ragged Scavenger"].fresh, true)
    local taught = AKForeverBeastTrainingDB.beasts["Ragged Scavenger"]
    check(taught and taught.knows.Bite[1], "the beast table learned from the tame")
    equal(taught.knows.Growl, nil, "the pet trainer's abilities are never a beast's own")
    equal(taught.listed, true, "a beast the data lists"); equal(taught.id, 1509)
    -- a rank whose text the client has not loaded yet: asked for, and read when it comes
    Mock.pet({ name = "Zappy", level = 24, family = "Wind Serpent", guid = "Pet-0-1-2-3-5000-00AC", spells = { { name = "Lightning Breath", sub = "", id = 25010 } } })
    equal(Known.pet.knows["Lightning Breath"], nil, "no rank to go by yet"); equal(Known.pendingSpellText, true); equal(state.requested[1], 25010)
    equal(AKForeverBeastTrainingDB.beasts.Zappy, nil, "nothing written down while the rank is unknown")
    state.spells[25010] = { name = "Lightning Breath", sub = "Rank 3" }
    Mock.fire("SPELL_TEXT_UPDATE")
    equal(Known.pet.knows["Lightning Breath"][3], true); equal(Known.pendingSpellText, false)
    check(AKForeverBeastTrainingDB.beasts.Zappy and AKForeverBeastTrainingDB.beasts.Zappy.knows["Lightning Breath"][3], "and then written down")
    equal(Known:Status("Lightning Breath", 3), "pet")
    -- a beast the data does not know, tamed in Mulgore
    Mock.pet({ name = "Fluffy", level = 12, family = "Spider", guid = "Pet-0-1-2-3-424242-00AB", spells = { { name = "Web", sub = "Rank 1", id = 99001 }, { name = "Bite", sub = "Rank 2", id = 17255 } } })
    local fluffy = AKForeverBeastTrainingDB.beasts.Fluffy
    check(fluffy and fluffy.knows.Web[1] and fluffy.knows.Bite[2], "written down"); equal(fluffy.zone, "Mulgore"); equal(fluffy.family, "Spider"); equal(fluffy.id, 424242)
    equal(ns.Lookup.LearnedBeasts()[1].name, "Fluffy"); equal(ns.Lookup.LearnedBeasts()[1].learned, true)
    -- taught later: a second sight does not pass for the beast's own knowledge
    Mock.pet({ name = "Fluffy", level = 14, family = "Spider", guid = "Pet-0-1-2-3-424242-00AB", spells = { { name = "Web", sub = "Rank 1", id = 99001 }, { name = "Bite", sub = "Rank 2", id = 17255 }, { name = "Bite", sub = "Rank 3", id = 17256 } } })
    equal(AKForeverBeastTrainingDB.beasts.Fluffy.knows.Bite[3], nil, "Bite 3 was taught, not the beast's")
    equal(ns.cdb.pets.Fluffy.knows.Bite[3], true, "but the pet has it"); equal(ns.cdb.pets.Fluffy.fresh, true)
    equal(Known:Status("Web", 1), "pet")
    -- no pet at your side: Fluffy still has it
    Mock.pet(nil)
    equal(Known.pet, nil); equal(Known:Status("Web", 1), "owned"); equal(Known:OwnedBy("Web", 1), "Fluffy")
    equal(Known:Status("Bite", 5), "open", "nobody of yours has it, and Beast Training was never read")
end)

scenario("the stable: every pet you own, by the spell ids the stable gives", function()
    local ns, state = start()
    state.spells[17254] = { name = "Bite", sub = "Rank 2", icon = 136006 }
    state.spells[2649] = { name = "Growl", sub = "Rank 1" }
    state.spells[16827] = { name = "Claw", sub = "Rank 1" }
    state.spells[6603] = { name = "Attack", sub = "" }
    Mock.advance(120)
    Mock.stable({ { name = "Growly", level = 20, familyName = "Bear", petAbilities = { 17254, 2649, 6603 } } }, { { name = "Scratchy", level = 8, familyName = "Cat", petAbilities = { 16827 } } })
    equal(ns.cdb.pets.Growly.knows.Bite[2], true); equal(ns.cdb.pets.Growly.knows.Growl[1], true); equal(ns.cdb.pets.Growly.family, "Bear"); equal(ns.cdb.pets.Growly.stabled, true)
    equal(ns.cdb.pets.Scratchy.knows.Claw[1], true)
    equal(AKForeverBeastTrainingDB.beasts.Growly.knows.Bite[2], true, "first sight: the beast's own")
    equal(AKForeverBeastTrainingDB.icons.Bite, 136006, "the texture the client showed is the icon from now on")
    equal(ns.Lookup.Icon("Bite"), 136006); check(ns.Lookup.Icon("Claw"):find("Interface\\Icons\\", 1, true), "the data's icon otherwise")
    equal(ns.Known.counts.stableReads, 1)
    equal(ns.Known:Status("Bite", 2), "owned"); equal(ns.Known:OwnedBy("Bite", 2), "Growly")
end)

scenario("the window: abilities open onto ranks, ranks onto beasts, with icons and words; the Beasts view answers for a family, a beast, your target", function()
    local ns = start()
    Mock.pet({ name = "Raptor", level = 30, family = "Raptor", spells = {} })
    Mock.trainer(TRAINING, { total = 21, used = 5 })
    Mock.leaveTrainer()
    Mock.slash("")
    local Window = ns.Window
    local bite = Mock.rowIndex("+ Bite")
    check(bite, "a Bite row")
    check(Mock.rawRows()[bite]:find("|TInterface\\Icons\\ability_racial_cannibalize:16:16", 1, true), "the ability's icon leads the row: " .. Mock.rawRows()[bite])
    check(Mock.rawRows()[bite]:find("Ability_Hunter_Pet_Wolf:14:14", 1, true) and Mock.rawRows()[bite]:find("Ability_Hunter_Pet_Bear:14:14", 1, true), "its families as icons")
    check(ns.Window.widgets.info:GetText():find("Ability_Hunter_Pet_Raptor", 1, true), "the pet's family icon in the header")
    Mock.clickRow(bite)
    check(has(Mock.rows(), "- Bite") and has(Mock.rows(), "+ Rank 1") and has(Mock.rows(), "+ Rank 8"), "Bite opened onto its ranks: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Bite the enemy, causing damage."), "the ability's own words")
    check(has(Mock.rows(), "Learned by: Bat, Bear"), "and its families in words")
    check(has(Mock.rows(), "+ Rank 4  pet level 24, 10 TP  -  31 to 37 damage"), "a rank says what it does: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "+ Rank 1  pet level 1, 1 TP  -  7 to 9 damage"))
    check(has(Mock.rows(), "Rank 4") and has(Mock.rows(), "| not learned"), "rank 4 is not learned")
    check(has(Mock.rows(), "Rank 3") and has(Mock.rows(), "| known"))
    local rank4 = Mock.rowIndex("+ Rank 4")
    Mock.clickRow(rank4)
    check(has(Mock.rows(), "Black Ravager"), "rank 4 opened onto its teachers: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Duskwood") and has(Mock.rows(), "(Wolf)"))
    check(Mock.rawRows()[Mock.rowIndex("Black Ravager")]:find("Ability_Hunter_Pet_Wolf", 1, true), "a teacher leads with its family's icon")
    check(has(Mock.rows(), "Bite the enemy, causing 31 to 37 damage."), "the rank's full words when open")
    check(Window.Effect(ns.Lookup.Ability("Great Stamina"), 2):find("^increased by %d+$"), "a bare number takes the words before it: " .. Window.Effect(ns.Lookup.Ability("Great Stamina"), 2))
    equal(Window.Effect(ns.Lookup.Ability("Growl"), 2), "", "no numbers, nothing to say")
    equal(Window.Effect(ns.Lookup.Ability("Shell Shield"), 1) ~= "", true, "one rank: its text")
    -- a teacher above your level is said to be
    check(has(Mock.rows(), "Cranky Benj") and has(Mock.rows(), "above your level"), "level 30: a level-32 teacher is said to be above you")
    Mock.clickRow(Mock.rowIndex("+ Rank 8"))
    check(has(Mock.rows(), "No beast is known to teach it yet"), "Bite 8: nobody known, and it costs points - so not 'comes with the family'")
    -- the trainer's rank, and one nobody teaches
    Mock.clickRow(Mock.rowIndex("- Bite")) -- close it
    Mock.clickRow(Mock.rowIndex("+ Growl"))
    Mock.clickRow(Mock.rowIndex("+ Rank 2"))
    check(has(Mock.rows(), "The pet trainer teaches it"))
    Mock.clickRow(Mock.rowIndex("- Growl"))
    Mock.clickRow(Mock.rowIndex("+ Web"))
    Mock.clickRow(Mock.rowIndex("+ Rank 1"))
    check(has(Mock.rows(), "| not seen yet (Spider)"), "no spider's list has been read: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Beast Training lists only what the pet at your side can learn: open it with a Spider out"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "No beast is known to teach it - it may come with the family"), "and nobody is known to teach it")
    -- a teacher's row leads to the Beasts view
    Mock.clickRow(Mock.rowIndex("- Web"))
    Mock.clickRow(Mock.rowIndex("+ Bite"))
    Mock.clickRow(Mock.rowIndex("+ Rank 1"))
    Mock.clickRow(Mock.rowIndex("Ragged Scavenger"))
    equal(Window.view, "beasts"); equal(Window.query, "Ragged Scavenger")
    check(has(Mock.rows(), "- Ragged Scavenger") and has(Mock.rows(), "Wolf 2-3, Tirisfal Glades"), "the beast arrives open: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Bite 1  -  7 to 9 damage | known"), "what it knows, with your status: " .. table.concat(Mock.rows(), "\n"))
    check(Mock.rawRows()[Mock.rowIndex("Bite 1  -")]:find("ability_racial_cannibalize:14:14", 1, true), "with the ability's icon")
    Mock.clickRow(Mock.rowIndex("- Ragged Scavenger"))
    check(not has(Mock.rows(), "Bite 1  -"), "closed again")
    Mock.clickRow(Mock.rowIndex("+ Ragged Scavenger"))
    check(has(Mock.rows(), "Its family, Wolf, can learn"))
    -- the Beasts view with nothing typed: the families
    Window.query = ""
    Window:Render()
    check(has(Mock.rows(), "Families") and has(Mock.rows(), "Wolf") and has(Mock.rows(), "Bird of Prey"))
    Mock.clickRow(Mock.rowIndex("Wolf"))
    equal(Window.query, "Wolf")
    check(has(Mock.rows(), "Wolf | can learn:") or has(Mock.rows(), "Wolf  can learn:"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Bite  Bite the enemy, causing damage. | rank 3 of 8") and has(Mock.rows(), "Furious Howl") and has(Mock.rows(), "| not seen yet"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Prairie Wolf"), "and the wolves themselves")
    -- typing into the box
    Window.widgets.search:SetText("tiger")
    equal(Window.query, "tiger")
    check(has(Mock.rows(), "Stranglethorn Tiger"), table.concat(Mock.rows(), "\n"))
    -- the target: a beast in the table, by its creature id
    local id = ns.Lookup.Beast("Night Web Spider").id
    Mock.target({ name = "Night Web Spider", level = 3, family = "Spider", guid = "Creature-0-1-2-3-" .. id .. "-0001" })
    Mock.slash("target")
    equal(Window.query, "Night Web Spider")
    check(has(Mock.rows(), "- Night Web Spider") and has(Mock.rows(), "Bite 1  -  7 to 9 damage | known"), table.concat(Mock.rows(), "\n"))
    -- a target the table does not know: its family still answers
    Mock.target({ name = "Mystery Cat", level = 30, family = "Cat", guid = "Creature-0-1-2-3-777777-0001" })
    Mock.slash("target")
    check(has(Mock.rows(), "is not in the table") and has(Mock.rows(), "Prowl"), table.concat(Mock.rows(), "\n"))
    Mock.target(nil)
    Mock.slash("target")
    check(printed("no target"))
    -- to chat
    Mock.slash("find cats")
    check(printed("Cat can learn:") and printed("Prowl"), table.concat(Mock.printed, "\n"))
    Mock.slash("find ragged scav")
    check(printed("Ragged Scavenger - Wolf 2-3, Tirisfal Glades: Bite 1 (known)"), table.concat(Mock.printed, "\n"))
    Mock.slash("find nobodyhome")
    check(printed("nothing in the table by that name"))
    Mock.slash("find")
    check(printed("usage: /abt find"))
    -- the window's place is remembered, the close button closes
    Window.window.__points = { { "TOPLEFT", UIParent, "TOPLEFT", 100, -200 } }
    Window.window:GetScript("OnDragStop")(Window.window)
    equal(ns.cdb.options.window.x, 100)
    Window.widgets.close:Click()
    equal(Window.window:IsShown(), false)
    Mock.slash("show beasts")
    equal(Window.view, "beasts"); check(Window.window:IsShown())
end)

scenario("secret values everywhere: nothing is compared, nothing breaks, nothing is written down", function()
    local ns, state = start()
    Mock.trainer({ { name = Mock.SECRET, sub = "Rank 1" }, { name = "Bite", sub = Mock.SECRET, type = Mock.SECRET, cost = Mock.SECRET, level = Mock.SECRET } })
    equal(ns.Known:Learned("Bite", 1), false, "a service with a secret in it is left alone: its rank cannot be known")
    equal(ns.cdb.learned.Bite, nil); equal(ns.Known:EverRead(), true, "the visit itself counts")
    Mock.leaveTrainer()
    Mock.pet({ name = "Shadow", nameSecret = true, level = 10, family = "Cat", spells = { { name = "Claw", sub = "Rank 1" } } })
    equal(ns.Known.pet, nil, "a pet whose name is secret is not read")
    Mock.pet({ name = "Shadow", level = 10, family = "Cat", familySecret = true, spells = { { secret = true }, { name = "Claw", sub = "Rank 1" } } })
    equal(ns.Known.pet.family, nil); equal(ns.Known.pet.knows.Claw[1], true)
    equal(AKForeverBeastTrainingDB.beasts.Shadow, nil, "a pet of the first minute teaches nothing")
    Mock.target({ name = "Thing", level = 5, family = "Cat", familySecret = true, nameSecret = true })
    Mock.slash("target")
    check(printed("no target"), "a target whose name is secret is no target to us - and nothing broke")
    state.points = { total = Mock.SECRET, used = Mock.SECRET }
    Mock.trainer({ { name = "Bite", sub = "Rank 2" } })
    equal(ns.cdb.points.total, 0, "secret points: the earlier reading stands"); equal(ns.Known:Learned("Bite", 2), true)
    Mock.slash("")
    check(#Mock.rows() > 0)
end)

scenario("Beast Training gets a button that opens the window beside it; '/abt auto on' opens it by itself; the chat's 'learned a new ability' counts", function()
    local ns, state = start()
    Mock.pet({ name = "Raptor", level = 30, family = "Raptor", spells = {} })
    equal(AKForeverBeastTrainingTrainerButton, nil, "no button before Beast Training")
    Mock.trainer(TRAINING, { total = 21, used = 5 })
    local button = AKForeverBeastTrainingTrainerButton
    check(button and button:IsShown(), "the button is on Beast Training")
    local point, relativeTo, relativePoint = button:GetPoint(1)
    equal(relativeTo, ClassTrainerFrame.FilterDropdown, "inside Blizzard's trainer window, left of its Filters dropdown"); equal(point, "RIGHT"); equal(relativePoint, "LEFT")
    check(not (ns.Window.window and ns.Window.window:IsShown()), "the window waits for the click")
    button:Click()
    check(ns.Window.window:IsShown(), "the click opens it"); equal(ns.Window.docked, true)
    local _, beside = ns.Window.window:GetPoint(1)
    equal(beside, ClassTrainerFrame, "beside it")
    equal(ns.Window:Describe().trainerButton, true)
    Mock.leaveTrainer()
    equal(button:IsShown(), false, "gone with Beast Training")
    -- the macro screen (any panel) hides Blizzard's trainer window without a TRAINER_CLOSED: the button goes with it
    Mock.trainer(TRAINING, { total = 21, used = 5 })
    check(button:IsShown()); equal(button:GetParent(), ClassTrainerFrame, "a child of Blizzard's window, hidden with it")
    ClassTrainerFrame:Hide()
    equal(button:IsShown(), false, "hidden with the window, TRAINER_CLOSED or not")
    Mock.leaveTrainer()
    check(ns.Window.window:IsShown(), "the window stays - you opened it")
    ns.Window:Close()
    equal(ns.Window.docked, nil, "back to its own place")
    -- by itself
    Mock.slash("auto on")
    check(printed("opens by itself"))
    Mock.trainer(TRAINING, { total = 21, used = 5 })
    check(ns.Window.window:IsShown() and ns.Window.autoOpened, "opened by itself")
    Mock.leaveTrainer()
    equal(ns.Window.window:IsShown(), false, "and closed with Beast Training")
    Mock.slash("auto off")
    Mock.slash("auto sideways")
    check(printed("usage: /abt auto on | off"))
    -- Blizzard's trainer window is loaded on demand: when it is not there at the event, a moment later it is
    _G.ClassTrainerFrame = nil
    state.trainerType = 3
    state.services = TRAINING
    Mock.fire("TRAINER_SHOW")
    equal(button:IsShown(), false, "nothing to hang on yet")
    CreateFrame("Frame", "ClassTrainerFrame", UIParent)
    Mock.advance(0)
    equal(button:IsShown(), true, "placed when the frame appeared")
    Mock.leaveTrainer()
    -- the chat says you learned: for good, whatever pet is out afterwards
    equal(ns.Known:Learned("Lightning Breath", 3), false)
    Mock.system("You have learned a new ability: Lightning Breath (Rank 3).")
    equal(ns.Known:Learned("Lightning Breath", 3), true); equal(ns.cdb.learned["Lightning Breath"][3].source, "chat")
    state.spells[25010] = { name = "Lightning Breath", sub = "Rank 4" }
    Mock.system("You have learned a new ability: |cff71d5ff|Hspell:25010|h[Lightning Breath]|h|r.")
    equal(ns.Known:Learned("Lightning Breath", 4), true, "a link: the spell's own subtext says the rank")
    equal(AKForeverBeastTrainingDB.spellRanks[25010].rank, 4, "and the id is remembered with its rank")
    Mock.system("You have learned a new spell: Aspect of the Monkey.")
    equal(ns.cdb.learned["Aspect of the Monkey"], nil, "not a pet ability")
    Mock.system("Your pet has learned a new ability: Bite (Rank 2).")
    equal(ns.Known:Learned("Bite", 2), true)
    Mock.system(Mock.SECRET)
    Mock.system("Welcome to Orgrimmar.")
    equal(ns.Known.counts.chatLearned, 3); equal(ns.Known.counts.heardSecret, 1); equal(ns.Known.counts.heard, 4)
    equal(ns.Known:Status("Lightning Breath", 3), "known", "known, whatever Beast Training has shown")
    -- the user's case: "You have learned a new spell: [Furious Howl]" with a link, the wolf dismissed right after
    state.spells[24605] = { name = "Furious Howl", sub = "" } -- the client has not loaded the spell's text yet
    Mock.pet({ name = "Howler", level = 24, family = "Wolf", spells = { { name = "Furious Howl", sub = "Rank 2", id = 24605 } } })
    Mock.system("You have learned a new spell: |cff71d5ff|Hspell:24605|h[Furious Howl]|h|r.")
    equal(ns.Known:Learned("Furious Howl", 2), true, "the pet's spellbook had taught the id its rank already")
    Mock.pet(nil)
    equal(ns.Known:Status("Furious Howl", 2), "known", "for good, pet or no pet")
    -- the same with nothing to go by until the client loads the text: asked for, settled when it comes
    state.spells[24606] = { name = "Furious Howl", sub = "" }
    Mock.screen("You have learned a new spell: |cff71d5ff|Hspell:24606|h[Furious Howl]|h|r.")
    equal(ns.Known:Learned("Furious Howl", 3), false); equal(ns.Known.pendingLearn[24606], "screen"); equal(state.requested[#state.requested], 24606)
    state.spells[24606].sub = "Rank 3"
    Mock.spellLoaded(24606)
    equal(ns.Known:Learned("Furious Howl", 3), true, "settled"); equal(ns.cdb.learned["Furious Howl"][3].source, "screen"); equal(next(ns.Known.pendingLearn), nil)
    -- a single-rank ability needs no text
    state.spells[26064] = { name = "Shell Shield", sub = "" }
    Mock.screen("You have learned a new spell: |cff71d5ff|Hspell:26064|h[Shell Shield]|h|r.")
    equal(ns.Known:Learned("Shell Shield", 1), true)
end)

scenario("a warlock: the demons' abilities by rank, what the demon knows, the Demon Trainer's grimoires and prices, the button on its window", function()
    local ns = start({ class = "WARLOCK" })
    equal(ns.class, "WARLOCK")
    local Known, Window, Lookup = ns.Known, ns.Window, ns.Lookup
    equal(#Lookup.AbilitiesOf("WARLOCK"), 16); equal(Lookup.Ability("Firebolt").families[1], "Imp"); equal(Lookup.Ability("Firebolt").class, "WARLOCK"); equal(Lookup.Ability("Bite").class, "HUNTER")
    local ability, rank = Lookup.Grimoire("Grimoire of Firebolt (Rank 3)")
    equal(ability.name, "Firebolt"); equal(rank, 3)
    ability, rank = Lookup.Grimoire("Grimoire of Phase Shift")
    equal(ability.name, "Phase Shift"); equal(rank, 1)
    equal(Lookup.Grimoire("Grimoire of Doom"), nil, "a warlock's own spell is not a demon's"); equal(Lookup.Grimoire("Soul Shard"), nil)
    equal(Lookup.Family("imp"), "Imp"); equal(Lookup.FamilyIcon("Voidwalker"), "Interface\\Icons\\Spell_Shadow_SummonVoidWalker")
    equal(table.concat(Lookup.FamilyAbilities("Felhunter"), ", "), "Devour Magic, Paranoia, Spell Lock, Tainted Blood")
    equal(Window.Money(2500), "25s"); equal(Window.Money(12345), "1g 23s 45c"); equal(Window.Money(0), "0c")
    -- nothing summoned yet: the ranks every demon is born with, and the rest by level (you are 30)
    equal(Known:Status("Firebolt", 1), "innate"); equal(Known:Status("Torment", 1), "innate")
    equal(Known:Status("Firebolt", 4), "buy", "level 28: the Demon Trainer sells it"); equal(Known:Status("Firebolt", 5), "later", "level 38")
    -- grimoire names spelled some other way still resolve
    local spelled, spelledRank = Lookup.Grimoire("Firebolt (Rank 3) Grimoire")
    equal(spelled.name, "Firebolt"); equal(spelledRank, 3)
    spelled, spelledRank = Lookup.Grimoire("|cff1eff00Grimoire of Torment (Rank 2)|r")
    equal(spelled.name, "Torment"); equal(spelledRank, 2)
    -- a demon just summoned is "Unknown" until the client fetches its name: live, but not written down as that
    Mock.pet({ name = "Unknown", level = 30, family = "Imp", spells = { { name = "Firebolt", sub = "Rank 1", id = 3110 } } })
    equal(Known.pet and Known.pet.name, "Unknown"); equal(ns.cdb.pets["Unknown"], nil, "no pet called Unknown is kept")
    -- the imp at your side: its spellbook shows the highest rank of each, and that is known - the lower ones with it
    Mock.pet({ name = "Pipquiz", level = 30, family = "Imp", spells = { { name = "Firebolt", sub = "Rank 4", id = 11762 }, { name = "Blood Pact", sub = "Rank 3", id = 11767 }, { name = "Fire Shield", sub = "Rank 1", id = 2947 } } })
    equal(Known:Status("Firebolt", 4), "known"); equal(Known:Status("Firebolt", 2), "known", "rank 4 on the imp: 2 was bought on the way"); equal(Known:Status("Firebolt", 1), "known")
    equal(Known:Status("Fire Shield", 2), "buy"); equal(Known:Status("Phase Shift", 1), "buy"); equal(Known:Status("Torment", 2), "buy"); equal(Known:Status("Devour Magic", 4), "later")
    -- the Demon Trainer's window: prices, the trainer, the button
    Mock.merchant({ { name = "Grimoire of Fire Shield (Rank 2)", price = 2500, texture = 136100 }, { name = "Grimoire of Phase Shift", price = 600 }, { name = "Grimoire of Torment (Rank 2)", price = 1200 }, { name = "Soul Shard", price = 0 },
        { name = "Grimorio de Firebolt (Rango 5)", price = 10526, id = 16318 } }, "Kurgul")
    equal(Known.atDemonTrainer, true); equal(Known:Price("Fire Shield", 2), 2500); equal(Known:Price("Phase Shift", 1), 600)
    equal(Known:Price("Firebolt", 5), 10526, "a grimoire known by Forever's item id when its name is not ours"); equal(Known:Price("Firebolt", 6), nil)
    local a, r = Lookup.Grimoire(nil, 16390)
    equal(a.name, "Paranoia"); equal(r, 1); equal(Lookup.Grimoire(nil, 4213), nil, "Grimoire of Doom is the warlock's own")
    equal(AKForeverBeastTrainingDB.demonTrainers.Kurgul, "Mulgore"); equal(AKForeverBeastTrainingDB.icons["Fire Shield"], 136100); equal(Known.counts.merchantReads, 1)
    local button = AKForeverBeastTrainingTrainerButton
    check(button and button:IsShown(), "the button is on the Demon Trainer's window")
    local _, rel = button:GetPoint(1)
    equal(rel, MerchantFrame)
    button:Click()
    check(Window.window:IsShown())
    local _, beside = Window.window:GetPoint(1)
    equal(beside, MerchantFrame, "beside the merchant")
    -- the rows
    check(has(Mock.rows(), "+ Firebolt") and has(Mock.rows(), "4 of 7 known"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "+ Blood Pact") and has(Mock.rows(), "3 of 5 known"))
    check(Mock.rawRows()[Mock.rowIndex("+ Firebolt")]:find("Spell_Fire_FireBolt:16:16", 1, true) and Mock.rawRows()[Mock.rowIndex("+ Firebolt")]:find("Spell_Shadow_SummonImp:14:14", 1, true), "the ability's icon and the imp's")
    Mock.clickRow(Mock.rowIndex("+ Fire Shield"))
    check(has(Mock.rows(), "+ Rank 2  level 24, 25s | the Demon Trainer sells it"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "+ Rank 1  level 14, ~9s | known"), "rank 1 is known; its price is the listed one, with a ~: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "+ Rank 5  level 54, ~2g 10s 52c | at level 54"))
    Mock.clickRow(Mock.rowIndex("+ Rank 2"))
    check(has(Mock.rows(), "Grimoire of Fire Shield (Rank 2) - sold by the Demon Trainer: Kurgul (Mulgore) for 25s"), table.concat(Mock.rows(), "\n"))
    Mock.clickRow(Mock.rowIndex("+ Rank 5"))
    check(has(Mock.rows(), "It needs level 54; you are 30."))
    check(has(Mock.rows(), "Grimoire of Fire Shield (Rank 5) - sold by the Demon Trainer: Kurgul (Mulgore) for about 2g 10s 52c (Forever's database lists it"), table.concat(Mock.rows(), "\n"))
    Mock.clickRow(Mock.rowIndex("- Fire Shield"))
    Mock.clickRow(Mock.rowIndex("+ Torment"))
    check(has(Mock.rows(), "+ Rank 1  level 1, with the demon | comes with the demon"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "+ Rank 2  level 20, 12s | the Demon Trainer sells it"))
    Mock.clickRow(Mock.rowIndex("+ Rank 1"))
    check(has(Mock.rows(), "It comes with the Voidwalker."))
    Mock.clickRow(Mock.rowIndex("- Torment"))
    -- the Demons view: the four, what each can learn, the highest rank you have
    Window:Show("beasts")
    check(has(Mock.rows(), "Imp  can learn:") and has(Mock.rows(), "| rank 4 of 7"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Felhunter  can learn:") and has(Mock.rows(), "Spell Lock"))
    equal(Window.widgets.search:IsShown(), false, "nothing to search: demons are not tamed"); equal(Window.widgets.beasts:GetText(), "Demons")
    check(Window.widgets.info:GetText():find("Demon: ", 1, true) and Window.widgets.info:GetText():find("Pipquiz", 1, true) and Window.widgets.info:GetText():find("Demon Trainer read", 1, true), Window.widgets.info:GetText())
    check(not Window.widgets.info:GetText():find("Beast Training", 1, true), "no Beast Training talk for a warlock")
    Mock.leaveMerchant()
    equal(button:IsShown(), false)
    -- a grimoire used: the imp's spellbook grows, and the rank is known from then on, demon out or not
    Mock.pet({ name = "Pipquiz", level = 30, family = "Imp", spells = { { name = "Firebolt", sub = "Rank 4", id = 11762 }, { name = "Blood Pact", sub = "Rank 3", id = 11767 }, { name = "Fire Shield", sub = "Rank 2", id = 8316 } } })
    equal(Known:Status("Fire Shield", 2), "known")
    Mock.pet(nil)
    equal(Known:Status("Fire Shield", 2), "known", "the imp keeps what it learned"); equal(Known:Status("Firebolt", 4), "known")
    Mock.slash("find imp")
    check(printed("Imp can learn: Blood Pact, Fire Shield, Firebolt, Phase Shift"), table.concat(Mock.printed, "\n"))
    -- the merchant that is no Demon Trainer gets no button
    Mock.merchant({ { name = "Soul Shard", price = 0 }, { name = "Refreshing Spring Water", price = 25 } }, "Innkeeper")
    equal(Known.atDemonTrainer, false); equal(button:IsShown(), false)
    Mock.leaveMerchant()
    -- Forever's Demon Trainer as it really answers: secret names, the ids plain - and once, a secret price too
    Mock.merchant({ { name = Mock.SECRET, price = 13684, texture = 136100, id = 16382 }, { name = Mock.SECRET, price = Mock.SECRET, id = 16383 }, { name = Mock.SECRET, price = 100, id = 6265 } }, Mock.SECRET)
    equal(Known.atDemonTrainer, true, "the grimoires are known by their ids although the names are secret"); equal(button:IsShown(), true)
    equal(Known:Price("Devour Magic", 3), 13684); equal(Known:Price("Devour Magic", 4), nil, "a secret price is no price")
    equal(Known.lastMerchant.grimoires, 2); equal(Known.lastMerchant.items, 3); equal(Known.lastMerchant.vendor, nil, "a secret vendor name is not kept")
    check(Known.lastMerchant.first[1] == "<secret name> #16382 13684c" and Known.lastMerchant.first[2] == "<secret name> #16383 <no price>", table.concat(Known.lastMerchant.first, " | "))
    equal(#Mock.errors, 0, Mock.errors[1])
    Mock.leaveMerchant()
    -- a hunter sees none of this
    ns = start()
    equal(ns.class, "HUNTER")
    Mock.slash("")
    check(not has(Mock.rows(), "Firebolt") and has(Mock.rows(), "+ Bite"), "a hunter's window has the beasts' abilities only")
    equal(ns.Window.widgets.beasts:GetText(), "Beasts")
end)

scenario("diagnostics and logout run; the report is SavedVariables-safe and holds no frame", function()
    local ns = start()
    Mock.trainer(TRAINING, { total = 21, used = 5 })
    Mock.leaveTrainer()
    Mock.pet({ name = "Ragged Scavenger", level = 3, family = "Wolf", spells = { { name = "Bite", sub = "Rank 1", id = 17253 } } })
    Mock.slash("")
    Mock.slash("diag")
    check(printed("report saved"))
    Mock.fire("PLAYER_LOGOUT")
    local report = AKForeverBeastTrainingDB.diag
    equal(report.asked, true); check(AKForeverBeastTrainingDB.diagAtLogout, "the logout's report goes beside it")
    equal(report.addonVersion, "0.1.0-test"); equal(report.build.build, "70205"); equal(report.character, "Purr Gola - ClassicBetaPvE")
    equal(report.client.trainer.petType, 3); equal(report.client.spellBook.petBank, 1); equal(report.client.units.petFamilyNow, "Wolf")
    equal(report.data.abilities, 30); equal(report.known.learned.Bite[3], 3); equal(report.known.pet.name, "Ragged Scavenger")
    equal(report.window.shown, true); check(report.window.lines > 0)
    equal(#report.errors, 0)
    local function walk(value, path)
        local kind = type(value)
        check(kind == "table" or kind == "string" or kind == "number" or kind == "boolean", path .. " holds a " .. kind)
        if kind == "table" then
            check(rawget(value, "__kind") == nil, path .. " is a frame")
            for k, v in pairs(value) do
                walk(v, path .. "." .. tostring(k))
            end
        end
    end
    walk(AKForeverBeastTrainingDB, "AKForeverBeastTrainingDB")
end)

scenario("one profile per character; the version: the packager's stamp, a working copy, a release tag", function()
    local ns = start()
    equal(ns.characterKey, "Purr Gola - ClassicBetaPvE")
    equal(ns.version, "0.1.0-test")
    ns = start({ version = "@project-version@" })
    equal(ns.version, "dev")
    ns = start({ version = "v0.1.0" })
    equal(ns.version, "0.1.0")
    Mock.slash("help")
    check(printed("commands:") and printed("/abt find"))
end)

------------------------------------------------------------------------
Mock.realPrint("")
Mock.realPrint(passed .. " passed, " .. #failures .. " failed")
if #failures > 0 then
    os.exit(1)
end
