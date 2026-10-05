-- Scenario tests for AKForeverHunterTraining: lua tests/run.lua  (from the addon's folder)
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
Mock.realPrint("AKForeverHunterTraining scenarios")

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
    check(ns.Window.window:IsShown(), "the window opens on '/aht' alone")
    check(ns.Window.widgets.info:GetText():find("Open Beast Training once", 1, true), ns.Window.widgets.info:GetText())
    check(has(Mock.rows(), "+ Bite") and has(Mock.rows(), "8 ranks"), "the abilities are listed with their rank counts")
end)

scenario("Beast Training read: the ranks it lists are what you have learned - kept, with the points", function()
    local ns = start()
    Mock.trainer(TRAINING, { total = 21, used = 5 })
    local Known = ns.Known
    equal(Known:EverRead(), true)
    equal(Known:Learned("Bite", 1), true); equal(Known:Learned("Bite", 3), true, "available or used, it is learned"); equal(Known:Learned("Bite", 4), false)
    equal(Known:Learned("Claw", 1), true, "no rank text: rank one"); equal(Known:Learned("Growl", 3), true); equal(Known:Learned("Growl", 2), false)
    equal(Known:Status("Bite", 3), "known"); equal(Known:Status("Bite", 4), "missing", "a beast teaches it, you have not learned it")
    equal(Known:Status("Growl", 2), "trainer", "the pet trainer sells it"); equal(Known:Status("Web", 1), "nobody", "no beast known to teach it")
    equal(Known:Status("Thunderstomp", 4), "nobody")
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
    -- the window colours the ranks
    Mock.slash("")
    check(has(Mock.rows(), "+ Bite") and has(Mock.rows(), "4 of 8 known"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "+ Growl") and has(Mock.rows(), "2 of 7 known"))
    check(has(Mock.rows(), "+ Web") and has(Mock.rows(), "none of 5"))
    check(ns.Window.widgets.info:GetText():find("18", 1, true) and ns.Window.widgets.info:GetText():find("Beast Training read", 1, true), ns.Window.widgets.info:GetText())
    -- and the learned ranks are the character's, kept in the saved file
    local db = AKForeverHunterTrainingDB
    equal(db.chars["Purr Gola - ClassicBetaPvE"].learned.Bite[4].cost, 10)
    ns = start({ db = db })
    equal(ns.Known:Learned("Bite", 4), true, "kept"); equal(ns.Known:EverRead(), true)
end)

scenario("the pet at your side: its spellbook; the first sight of a pet is what the beast knew", function()
    local ns = start()
    local Known = ns.Known
    Mock.pet({ name = "Ragged Scavenger", level = 3, family = "Wolf", guid = "Pet-0-1-2-3-1509-00AA",
        spells = { { name = "Bite", sub = "Rank 1", id = 17253 }, { name = "Growl", sub = "", id = 2649 }, { name = "Attack", sub = "", id = 6603 } } })
    equal(Known.pet.name, "Ragged Scavenger"); equal(Known.pet.family, "Wolf"); equal(Known.pet.id, 1509)
    equal(Known.pet.knows.Bite[1], true); equal(Known.pet.knows.Growl[1], true); equal(Known.pet.knows.Attack, nil, "only the trainable abilities")
    equal(Known:PetHas("Bite", 1), true); equal(Known:Status("Bite", 1), "pet", "your pet has it; you have not learned it (no Beast Training read)")
    equal(ns.cdb.pets["Ragged Scavenger"].knows.Bite[1], true)
    local taught = AKForeverHunterTrainingDB.beasts["Ragged Scavenger"]
    check(taught and taught.knows.Bite[1] and taught.knows.Growl[1], "the beast table learned from the tame")
    equal(taught.listed, true, "a beast the data lists"); equal(taught.id, 1509)
    -- a beast the data does not know, tamed in Mulgore
    Mock.pet({ name = "Fluffy", level = 12, family = "Spider", guid = "Pet-0-1-2-3-424242-00AB", spells = { { name = "Web", sub = "Rank 1", id = 99001 }, { name = "Bite", sub = "Rank 2", id = 17255 } } })
    local fluffy = AKForeverHunterTrainingDB.beasts.Fluffy
    check(fluffy and fluffy.knows.Web[1] and fluffy.knows.Bite[2], "written down"); equal(fluffy.zone, "Mulgore"); equal(fluffy.family, "Spider"); equal(fluffy.id, 424242)
    equal(ns.Lookup.LearnedBeasts()[1].name, "Fluffy"); equal(ns.Lookup.LearnedBeasts()[1].learned, true)
    -- taught later: a second sight does not pass for the beast's own knowledge
    Mock.pet({ name = "Fluffy", level = 14, family = "Spider", guid = "Pet-0-1-2-3-424242-00AB", spells = { { name = "Web", sub = "Rank 1", id = 99001 }, { name = "Bite", sub = "Rank 2", id = 17255 }, { name = "Bite", sub = "Rank 3", id = 17256 } } })
    equal(AKForeverHunterTrainingDB.beasts.Fluffy.knows.Bite[3], nil, "Bite 3 was taught, not the beast's")
    equal(ns.cdb.pets.Fluffy.knows.Bite[3], true, "but the pet has it"); equal(ns.cdb.pets.Fluffy.firstKnows.Bite[3], nil)
    equal(Known:Status("Web", 1), "pet")
    -- no pet
    Mock.pet(nil)
    equal(Known.pet, nil); equal(Known:Status("Web", 1), "open")
end)

scenario("the stable: every pet you own, by the spell ids the stable gives", function()
    local ns, state = start()
    state.spells[17254] = { name = "Bite", sub = "Rank 2" }
    state.spells[2649] = { name = "Growl", sub = "" }
    state.spells[16827] = { name = "Claw", sub = "Rank 1" }
    state.spells[6603] = { name = "Attack", sub = "" }
    Mock.stable({ { name = "Growly", level = 20, familyName = "Bear", petAbilities = { 17254, 2649, 6603 } } }, { { name = "Scratchy", level = 8, familyName = "Cat", petAbilities = { 16827 } } })
    equal(ns.cdb.pets.Growly.knows.Bite[2], true); equal(ns.cdb.pets.Growly.knows.Growl[1], true); equal(ns.cdb.pets.Growly.family, "Bear"); equal(ns.cdb.pets.Growly.stabled, true)
    equal(ns.cdb.pets.Scratchy.knows.Claw[1], true)
    equal(AKForeverHunterTrainingDB.beasts.Growly.knows.Bite[2], true, "first sight: the beast's own")
    equal(ns.Known.counts.stableReads, 1)
end)

scenario("the window: abilities open onto ranks, ranks onto beasts; the Beasts view answers for a family, a beast, your target", function()
    local ns = start()
    Mock.trainer(TRAINING, { total = 21, used = 5 })
    Mock.leaveTrainer()
    Mock.slash("")
    local Window = ns.Window
    local bite = Mock.rowIndex("+ Bite")
    check(bite, "a Bite row")
    Mock.clickRow(bite)
    check(has(Mock.rows(), "- Bite") and has(Mock.rows(), "+ Rank 1") and has(Mock.rows(), "+ Rank 8"), "Bite opened onto its ranks: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Rank 4") and has(Mock.rows(), "| not learned"), "rank 4 is not learned")
    check(has(Mock.rows(), "Rank 3") and has(Mock.rows(), "| known"))
    local rank4 = Mock.rowIndex("+ Rank 4")
    Mock.clickRow(rank4)
    check(has(Mock.rows(), "Black Ravager"), "rank 4 opened onto its teachers: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Duskwood") and has(Mock.rows(), "(Wolf)"))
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
    check(has(Mock.rows(), "No beast is known to teach it"), table.concat(Mock.rows(), "\n"))
    -- a teacher's row leads to the Beasts view
    Mock.clickRow(Mock.rowIndex("- Web"))
    Mock.clickRow(Mock.rowIndex("+ Bite"))
    Mock.clickRow(Mock.rowIndex("+ Rank 1"))
    Mock.clickRow(Mock.rowIndex("Ragged Scavenger"))
    equal(Window.view, "beasts"); equal(Window.query, "Ragged Scavenger")
    check(has(Mock.rows(), "+ Ragged Scavenger") and has(Mock.rows(), "Wolf 2-3, Tirisfal Glades"), table.concat(Mock.rows(), "\n"))
    Mock.clickRow(Mock.rowIndex("+ Ragged Scavenger"))
    check(has(Mock.rows(), "Bite 1 | known"), "what it knows, with your status: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Its family, Wolf, can learn"))
    -- the Beasts view with nothing typed: the families
    Window.query = ""
    Window:Render()
    check(has(Mock.rows(), "Families") and has(Mock.rows(), "Wolf") and has(Mock.rows(), "Bird of Prey"))
    Mock.clickRow(Mock.rowIndex("Wolf"))
    equal(Window.query, "Wolf")
    check(has(Mock.rows(), "Wolf | can learn:") or has(Mock.rows(), "Wolf  can learn:"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Bite | rank 3 of 8") and has(Mock.rows(), "Furious Howl | none of 4"), table.concat(Mock.rows(), "\n"))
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
    check(has(Mock.rows(), "- Night Web Spider") and has(Mock.rows(), "Bite 1 | known"), table.concat(Mock.rows(), "\n"))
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
    check(printed("usage: /aht find"))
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
    equal(AKForeverHunterTrainingDB.beasts.Shadow.family, nil)
    Mock.target({ name = "Thing", level = 5, family = "Cat", familySecret = true, nameSecret = true })
    Mock.slash("target")
    check(printed("no target"), "a target whose name is secret is no target to us - and nothing broke")
    state.points = { total = Mock.SECRET, used = Mock.SECRET }
    Mock.trainer({ { name = "Bite", sub = "Rank 2" } })
    equal(ns.cdb.points.total, 0, "secret points: the earlier reading stands"); equal(ns.Known:Learned("Bite", 2), true)
    Mock.slash("")
    check(#Mock.rows() > 0)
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
    local report = AKForeverHunterTrainingDB.diag
    equal(report.asked, true); check(AKForeverHunterTrainingDB.diagAtLogout, "the logout's report goes beside it")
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
    walk(AKForeverHunterTrainingDB, "AKForeverHunterTrainingDB")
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
    check(printed("commands:") and printed("/aht find"))
end)

------------------------------------------------------------------------
Mock.realPrint("")
Mock.realPrint(passed .. " passed, " .. #failures .. " failed")
if #failures > 0 then
    os.exit(1)
end
