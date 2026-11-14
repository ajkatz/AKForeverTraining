-- Scenario tests for AKForeverTraining: lua tests/run.lua  (from the addon's folder)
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
    ns.Window.coinIcons = false -- money as letters (60s), easier to read in a test; one scenario checks the icons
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
Mock.realPrint("AKForeverTraining scenarios")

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
    check(ns.Window.window:IsShown(), "the window opens on '/aktr' alone")
    equal(ns.Window.tab, "spells", "on the class's spells")
    Mock.slash("show pet")
    equal(ns.Window.tab, "pet")
    check(ns.Window.widgets.info:GetText():find("Open Beast Training once", 1, true), ns.Window.widgets.info:GetText())
    check(has(Mock.rows(), "+ Bite") and has(Mock.rows(), "8 ranks - open Beast Training once"), "the abilities are listed with their rank counts: " .. table.concat(Mock.rows(), "\n"))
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
    Mock.slash("show pet")
    ns.Window:SetFilter("all")
    check(has(Mock.rows(), "+ Bite") and has(Mock.rows(), "Rank 4 of 8 known"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Next: Rank 5 at pet level 32 - "), "the next rank, its pet level and points: " .. table.concat(Mock.rows(), "\n"))
    check(Mock.rows()[Mock.rowIndex("+ Bite")]:find("32 pet level", 1, true), "the next rank's pet level at the card's right: " .. Mock.rows()[Mock.rowIndex("+ Bite")])
    check(has(Mock.rows(), "+ Growl") and has(Mock.rows(), "Rank 3 of 7 known"), "Growl 3 learned: the highest rank had")
    check(has(Mock.rows(), "+ Web") and has(Mock.rows(), "Not learned - 5 ranks"))
    -- sorted by the level of the next rank, as the spells are
    local cards = ns.Window.cards
    for i = 2, #cards do
        local a, b = tonumber(cards[i - 1].skill) or 0, tonumber(cards[i].skill) or 0
        check(cards[i - 1].done or cards[i].done or a <= b, "in level order: " .. cards[i - 1].text .. " " .. a .. " before " .. cards[i].text .. " " .. b)
    end
    check(has(Mock.rows(), "+ Prowl") and has(Mock.rows(), "not seen yet, 3 ranks"), "a cat's ability, no cat's list seen: " .. table.concat(Mock.rows(), "\n"))
    check(ns.Window.widgets.info:GetText():find("18", 1, true) and ns.Window.widgets.info:GetText():find("Beast Training read", 1, true), ns.Window.widgets.info:GetText())
    -- and the learned ranks are the character's, kept in the saved file
    local db = AKForeverTrainingDB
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
    equal(Known.pet.knows.Bite[4], true); equal(AKForeverTrainingDB.beasts.Oldie, nil, "not taken for a beast's own knowledge")
    equal(ns.cdb.pets.Oldie.fresh, nil)
    Mock.advance(120)
    Mock.pet({ name = "Ragged Scavenger", level = 3, family = "Wolf", guid = "Pet-0-1-2-3-1509-00AA",
        spells = { { name = "Bite", sub = "Rank 1", id = 17253 }, { name = "Growl", sub = "Rank 1", id = 2649 }, { name = "Attack", sub = "", id = 6603 } } })
    equal(Known.pet.name, "Ragged Scavenger"); equal(Known.pet.family, "Wolf"); equal(Known.pet.id, 1509)
    equal(Known.pet.knows.Bite[1], true); equal(Known.pet.knows.Growl[1], true); equal(Known.pet.knows.Attack, nil, "only the trainable abilities")
    equal(Known:PetHas("Bite", 1), true); equal(Known:Status("Bite", 1), "pet", "your pet has it; you have not learned it (no Beast Training read)")
    equal(Known:Status("Bite", 4), "owned", "Oldie has it"); equal(Known:OwnedBy("Bite", 4), "Oldie")
    equal(ns.cdb.pets["Ragged Scavenger"].knows.Bite[1], true); equal(ns.cdb.pets["Ragged Scavenger"].fresh, true)
    local taught = AKForeverTrainingDB.beasts["Ragged Scavenger"]
    check(taught and taught.knows.Bite[1], "the beast table learned from the tame")
    equal(taught.knows.Growl, nil, "the pet trainer's abilities are never a beast's own")
    equal(taught.listed, true, "a beast the data lists"); equal(taught.id, 1509)
    -- a rank whose text the client has not loaded yet: asked for, and read when it comes
    Mock.pet({ name = "Zappy", level = 24, family = "Wind Serpent", guid = "Pet-0-1-2-3-5000-00AC", spells = { { name = "Lightning Breath", sub = "", id = 25010 } } })
    equal(Known.pet.knows["Lightning Breath"], nil, "no rank to go by yet"); equal(Known.pendingSpellText, true); equal(state.requested[1], 25010)
    equal(AKForeverTrainingDB.beasts.Zappy, nil, "nothing written down while the rank is unknown")
    state.spells[25010] = { name = "Lightning Breath", sub = "Rank 3" }
    Mock.fire("SPELL_TEXT_UPDATE")
    equal(Known.pet.knows["Lightning Breath"][3], true); equal(Known.pendingSpellText, false)
    check(AKForeverTrainingDB.beasts.Zappy and AKForeverTrainingDB.beasts.Zappy.knows["Lightning Breath"][3], "and then written down")
    equal(Known:Status("Lightning Breath", 3), "pet")
    -- a beast the data does not know, tamed in Mulgore
    Mock.pet({ name = "Fluffy", level = 12, family = "Spider", guid = "Pet-0-1-2-3-424242-00AB", spells = { { name = "Web", sub = "Rank 1", id = 99001 }, { name = "Bite", sub = "Rank 2", id = 17255 } } })
    local fluffy = AKForeverTrainingDB.beasts.Fluffy
    check(fluffy and fluffy.knows.Web[1] and fluffy.knows.Bite[2], "written down"); equal(fluffy.zone, "Mulgore"); equal(fluffy.family, "Spider"); equal(fluffy.id, 424242)
    equal(ns.Lookup.LearnedBeasts()[1].name, "Fluffy"); equal(ns.Lookup.LearnedBeasts()[1].learned, true)
    -- taught later: a second sight does not pass for the beast's own knowledge
    Mock.pet({ name = "Fluffy", level = 14, family = "Spider", guid = "Pet-0-1-2-3-424242-00AB", spells = { { name = "Web", sub = "Rank 1", id = 99001 }, { name = "Bite", sub = "Rank 2", id = 17255 }, { name = "Bite", sub = "Rank 3", id = 17256 } } })
    equal(AKForeverTrainingDB.beasts.Fluffy.knows.Bite[3], nil, "Bite 3 was taught, not the beast's")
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
    equal(AKForeverTrainingDB.beasts.Growly.knows.Bite[2], true, "first sight: the beast's own")
    equal(AKForeverTrainingDB.icons.Bite, 136006, "the texture the client showed is the icon from now on")
    equal(ns.Lookup.Icon("Bite"), 136006); check(ns.Lookup.Icon("Claw"):find("Interface\\Icons\\", 1, true), "the data's icon otherwise")
    equal(ns.Known.counts.stableReads, 1)
    equal(ns.Known:Status("Bite", 2), "owned"); equal(ns.Known:OwnedBy("Bite", 2), "Growly")
end)

scenario("the window: abilities open onto ranks, ranks onto beasts, with icons and words; the Beasts view answers for a family, a beast, your target", function()
    local ns = start()
    Mock.pet({ name = "Raptor", level = 30, family = "Raptor", spells = {} })
    Mock.trainer(TRAINING, { total = 21, used = 5 })
    Mock.leaveTrainer()
    Mock.slash("show pet")
    local Window = ns.Window
    Window:SetFilter("all")
    local bite = Mock.rowIndex("+ Bite")
    check(bite, "a Bite card")
    local biteCard
    for _, card in ipairs(Window.cards) do
        if card.text == "Bite" then biteCard = card end
    end
    equal(biteCard.icon, "Interface\\Icons\\ability_racial_cannibalize", "the ability's icon leads the card")
    check(Mock.rawRows()[bite]:find("Ability_Hunter_Pet_Wolf:14:14", 1, true) and Mock.rawRows()[bite]:find("Ability_Hunter_Pet_Bear:14:14", 1, true), "its families as icons: " .. Mock.rawRows()[bite])
    check(Mock.rows()[bite]:find("pet level", 1, true), "the next rank's pet level at the card's right: " .. Mock.rows()[bite])
    check(ns.Window.widgets.info:GetText():find("Ability_Hunter_Pet_Raptor", 1, true), "the pet's family icon in the header")
    local card = Mock.cardFor("Bite")
    card:Enter()
    local tip = AKForeverTrainingTooltip
    check(tip and tip:IsShown(), "a tooltip on hover")
    equal(tip.__owner, card); check(tip.__lines[1] == "Bite" and tip.__lines[2] == "Bite the enemy, causing damage.", table.concat(tip.__lines or {}, " / "))
    check(tip.__lines[3]:find("^Rank 4: "), "the next rank's own words: " .. tostring(tip.__lines[3]))
    card:Leave()
    equal(tip:IsShown(), false, "and gone with the mouse")
    Mock.clickRow(bite)
    check(has(Mock.rows(), "- Bite") and has(Mock.rows(), "Rank 1  pet level 1") and has(Mock.rows(), "Rank 8  pet level"), "Bite opened onto its ranks: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Bite the enemy, causing damage."), "the ability's own words")
    check(has(Mock.rows(), "Learned by: Bat, Bear"), "and its families in words")
    check(has(Mock.rows(), "Rank 4  pet level 24  -  31 to 37 damage | 10 TP"), "a rank says what it does and what it costs: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Rank 1  pet level 1  -  7 to 9 damage | known"))
    check(has(Mock.rows(), "Black Ravager"), "a rank you lack names its teachers: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Duskwood") and has(Mock.rows(), "(Wolf)"))
    check(Mock.rawRows()[Mock.rowIndex("Black Ravager")]:find("Ability_Hunter_Pet_Wolf", 1, true), "a teacher leads with its family's icon")
    check(Window.Effect(ns.Lookup.Ability("Great Stamina"), 2):find("^increased by %d+$"), "a bare number takes the words before it: " .. Window.Effect(ns.Lookup.Ability("Great Stamina"), 2))
    equal(Window.Effect(ns.Lookup.Ability("Growl"), 2), "", "no numbers, nothing to say")
    equal(Window.Effect(ns.Lookup.Ability("Shell Shield"), 1) ~= "", true, "one rank: its text")
    check(has(Mock.rows(), "more - the Beasts tab finds them"), "a long list of teachers is cut to the nearest six: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "No beast is known to teach it yet"), "Bite 8: nobody known, and it costs points - so not 'comes with the family'")
    -- the trainer's rank, and one nobody teaches
    Mock.clickRow(Mock.rowIndex("- Bite")) -- closes it
    check(not has(Mock.rows(), "Black Ravager"), "closed again")
    Mock.clickRow(Mock.rowIndex("+ Growl"))
    check(has(Mock.rows(), "The pet trainer teaches it"))
    Mock.clickRow(Mock.rowIndex("- Growl"))
    Mock.clickRow(Mock.rowIndex("+ Web"))
    check(has(Mock.rows(), "    not seen yet (Spider)"), "no spider's list has been read: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Beast Training lists only what the pet at your side can learn: open it with a Spider out"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "No beast is known to teach it - it may come with the family"), "and nobody is known to teach it")
    -- the filter: Known lists only what is complete, Missing what is not
    Window:SetFilter("known")
    check(not has(Mock.rows(), "+ Bite"), "Bite is not complete")
    Window:SetFilter("missing")
    check(has(Mock.rows(), "+ Bite"))
    -- the search box narrows the cards
    Window.widgets.search:SetText("howl")
    check(has(Mock.rows(), "+ Furious Howl") and not has(Mock.rows(), "+ Bite"), table.concat(Mock.rows(), "\n"))
    -- the Beasts tab: a beast typed
    Window:SetTab("beasts")
    equal(Window.query, "", "a new tab starts with an empty box")
    check(has(Mock.rows(), "+ Wolf") and has(Mock.rows(), "+ Bird of Prey"), "nothing typed: the families")
    Window.widgets.search:SetText("Ragged Scavenger")
    check(has(Mock.rows(), "+ Ragged Scavenger") and has(Mock.rows(), "Level 2-3, Tirisfal Glades"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Teaches Bite 1"), table.concat(Mock.rows(), "\n"))
    Mock.clickRow(Mock.rowIndex("+ Ragged Scavenger"))
    check(has(Mock.rows(), "Bite 1  -  7 to 9 damage | known"), "what it knows, with your status: " .. table.concat(Mock.rows(), "\n"))
    check(Mock.rawRows()[Mock.rowIndex("Bite 1  -")]:find("ability_racial_cannibalize:12:12", 1, true), "with the ability's icon")
    check(has(Mock.rows(), "Its family, Wolf, can learn"))
    -- a family typed: its card arrives open, with what you have of each
    Window.widgets.search:SetText("Wolf")
    check(has(Mock.rows(), "- Wolf"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Bite | rank 3 of 8") and has(Mock.rows(), "Furious Howl") and has(Mock.rows(), "| not seen yet"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Prairie Wolf"), "and the wolves themselves")
    Window.widgets.search:SetText("tiger")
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
    check(printed("usage: /aktr find"))
    -- the window's place is remembered, the close button closes
    Window.window.__points = { { "TOPLEFT", UIParent, "TOPLEFT", 100, -200 } }
    Window.window:GetScript("OnDragStop")(Window.window)
    equal(ns.cdb.options.window.x, 100)
    Window.widgets.close:Click()
    equal(Window.window:IsShown(), false)
    Mock.slash("show beasts")
    equal(Window.tab, "beasts"); check(Window.window:IsShown())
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
    equal(AKForeverTrainingDB.beasts.Shadow, nil, "a pet of the first minute teaches nothing")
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
    equal(AKForeverTrainingTrainerButton, nil, "no button before Beast Training")
    Mock.trainer(TRAINING, { total = 21, used = 5 })
    local button = AKForeverTrainingTrainerButton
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
    check(printed("usage: /aktr auto on | off"))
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
    equal(AKForeverTrainingDB.spellRanks[25010].rank, 4, "and the id is remembered with its rank")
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
    equal(AKForeverTrainingDB.demonTrainers.Kurgul, "Mulgore"); equal(AKForeverTrainingDB.icons["Fire Shield"], 136100); equal(Known.counts.merchantReads, 1)
    local button = AKForeverTrainingTrainerButton
    check(button and button:IsShown(), "the button is on the Demon Trainer's window")
    local _, rel = button:GetPoint(1)
    equal(rel, MerchantFrame)
    button:Click()
    check(Window.window:IsShown())
    local _, beside = Window.window:GetPoint(1)
    equal(beside, MerchantFrame, "beside the merchant")
    -- the cards: the Demons tab
    equal(Window.tab, "pet", "the button opens the Demons tab")
    check(has(Mock.rows(), "+ Firebolt") and has(Mock.rows(), "Rank 4 of 7 known") and has(Mock.rows(), "Next: Rank 5 at level 38 - 1g 5s 26c"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "+ Blood Pact") and has(Mock.rows(), "Rank 3 of 5 known"))
    -- a demon ability's tooltip is its next grimoire's
    Mock.cardFor("Firebolt"):Enter()
    equal(AKForeverTrainingTooltip.__tip, "item:16318", "Grimoire of Firebolt (Rank 5)")
    check(Mock.rawRows()[Mock.rowIndex("+ Firebolt")]:find("Spell_Shadow_SummonImp:14:14", 1, true) and has(Mock.rows(), "+ Firebolt  Imp"), "the imp's icon and name at the right: " .. Mock.rawRows()[Mock.rowIndex("+ Firebolt")])
    local firebolt
    for _, card in ipairs(Window.cards) do
        if card.text == "Firebolt" then firebolt = card end
    end
    check(tostring(firebolt.icon):find("Spell_Fire_FireBolt", 1, true), "the ability's own icon leads its card")
    Mock.clickRow(Mock.rowIndex("+ Fire Shield"))
    check(has(Mock.rows(), "Rank 2  level 24 | 25s"), "the Demon Trainer's price: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Rank 1  level 14 | known"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Rank 5  level 54 | ~2g 10s 52c"), "the listed price, with a ~")
    check(has(Mock.rows(), "Grimoire of Fire Shield (Rank 2) - the Demon Trainer: Kurgul (Mulgore)"), table.concat(Mock.rows(), "\n"))
    Mock.clickRow(Mock.rowIndex("- Fire Shield"))
    Mock.clickRow(Mock.rowIndex("+ Torment"))
    check(has(Mock.rows(), "Rank 1  level 1 | with the demon"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Rank 2  level 20 | 12s"))
    Mock.clickRow(Mock.rowIndex("- Torment"))
    -- the grimoires are gold: they count in the warlock's training costs
    local totals = ns.Class:Totals()
    check(totals.all.grimoire > 0 and totals.now.grimoire > 0 and totals.now.grimoire < totals.all.grimoire, "grimoires now " .. totals.now.grimoire .. ", all " .. totals.all.grimoire)
    Window:SetTab("spells")
    check(has(Mock.rows(), "Demon grimoires"), "the training card names them: " .. table.concat(Mock.rows(), "\n"))
    -- no Beasts tab for a warlock: demons are not tamed; the Demons tab says who is out
    Window:Show("beasts")
    equal(Window.tab, "spells", "a warlock has no Beasts tab")
    Window:SetTab("pet")
    equal(Window.widgets.target:IsShown(), false); equal(Window.widgets.tabs.pet:GetText():find("Demons", 1, true) ~= nil, true)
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
    Mock.slash("show pet")
    ns.Window:SetFilter("all")
    check(not has(Mock.rows(), "Firebolt") and has(Mock.rows(), "+ Bite"), "a hunter's window has the beasts' abilities only")
    check(ns.Window.widgets.tabs.beasts:IsShown() and ns.Window.widgets.tabs.pet:GetText():find("Pet", 1, true), "a hunter's tabs: Pet and Beasts")
end)

scenario("the class trainer's side: every spell by rank, what you have, what it costs up to your level and in all; a trainer's window corrects it", function()
    local ns = start({ class = "WARRIOR", race = "Dwarf", faction = "Alliance", level = 30, playerSpells = { 6673, 5242 },
        spellText = { [6192] = "The warrior shouts, increasing attack power of all party members by 35." } })
    local Class, Window = ns.Class, ns.Window
    equal(ns.class, "WARRIOR")
    local shout = Class.Spell("Battle Shout")
    check(shout and #shout.ranks >= 6, "the warrior's spells are in the table")
    equal(shout.ranks[3].level, 22); equal(shout.ranks[3].cost, 6000, "rank 3: level 22, 60s (Wowhead's Forever trainer)")
    equal(Class:RankKnown(shout.ranks[2]), true); equal(Class:RankKnown(shout.ranks[1]), true); equal(Class:RankKnown(shout.ranks[3]), false)
    equal(Class:HighestKnown(shout), 2)
    -- the spellbook keeps only a spell's highest rank: the ones below it are not to be paid for again
    Mock.state.playerSpells[6547] = true -- Rend 3
    local rend = Class.Spell("Rend")
    equal(Class:RankKnown(rend.ranks[1]), true, "Rend 1 is covered by Rend 3"); equal(Class:RankKnown(rend.ranks[4]), false)
    -- a talent's ranks count only once you have the talent
    local mortal = Class.Spell("Mortal Strike")
    equal(mortal.talent, true); equal(Class:HasTalent(mortal), false)
    local before = Class:Totals()
    equal(before.all.talent, 0, "no talent, no talent ranks to pay for")
    check(before.now.class > 0 and before.now.class < before.all.class, "up to level 30 is less than everything")
    -- the sum up to your level is every rank not known at or below it
    local expect = 0
    for _, spell in ipairs(Class.Spells()) do
        if not spell.talent and Class:ForMe(spell) then
            for _, r in ipairs(spell.ranks) do
                if r.level <= 30 and not Class:RankKnown(r) then expect = expect + r.cost end
            end
        end
    end
    equal(before.now.class, expect)
    equal(before.now.riding, 0, "riding waits for level 40"); equal(before.all.riding, 11000000, "100g + 1000g, the guides' Forever prices")
    check(before.now.weapon > 0 and before.now.weapon == before.all.weapon, "weapon skills need no level")
    Mock.state.book = { "Mortal Strike" }
    Mock.fire("SPELLS_CHANGED")
    equal(Class:HasTalent(mortal), true, "the talent's name in the spellbook")
    local after = Class:Totals()
    check(after.all.talent > 0 and after.now.talent == 0, "its ranks are level 48 and up: in everything, not yet now")
    -- the window: the training card on top, then the spells by the level of their next rank
    Mock.slash("")
    equal(Window.tab, "spells")
    equal(Window.cards[1].state, "summary")
    check(has(Mock.rows(), "- Training at level 30"), "the training card, open: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Class spells | ") and has(Mock.rows(), "Talent ranks | ") and has(Mock.rows(), "Weapon skills | ") and has(Mock.rows(), "Riding | 0c   /   1100g"), table.concat(Mock.rows(), "\n"))
    check(not has(Mock.rows(), "Demon grimoires"), "a warrior buys no grimoires")
    check(Window.widgets.info:GetText():find("Train now", 1, true) and Window.widgets.info:GetText():find("Everything", 1, true), Window.widgets.info:GetText())
    local row = Mock.rowIndex("+ Battle Shout")
    check(row, "Battle Shout's card")
    check(Mock.rows()[row]:find("22 level", 1, true), "its next rank's level at the right: " .. Mock.rows()[row])
    check(has(Mock.rows(), "Rank 2 of 6 known") and has(Mock.rows(), "Next: Rank 3 at level 22 - 60s"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "+ Mortal Strike  Talent"), "a talent is tagged")
    Mock.cardFor("Battle Shout"):Enter()
    equal(AKForeverTrainingTooltip.__tip, "spell:6192", "the next rank's spell tooltip")
    Mock.clickRow(row)
    check(has(Mock.rows(), "increasing attack power of all party members by 35"), "the next rank's own words")
    check(has(Mock.rows(), "Rank 1  level 1 | known") and has(Mock.rows(), "Rank 3  level 22 | 60s") and has(Mock.rows(), "Rank 4  level 32 | 1g 40s"), table.concat(Mock.rows(), "\n"))
    -- sorted by the next rank's level
    local function at(name) return Mock.rowIndex("+ " .. name) or Mock.rowIndex("- " .. name) end
    check(at("Battle Shout") < at("Mortal Strike"), "level 22 before level 48")
    -- the filter: a spell with every rank known is under Known, not Missing
    for _, r in ipairs(shout.ranks) do Mock.state.playerSpells[r.id] = true end
    Mock.fire("SPELLS_CHANGED")
    check(not at("Battle Shout"), "all known: gone from Missing")
    Window:SetFilter("known")
    check(at("Battle Shout") and has(Mock.rows(), "Rank 6  level 52 | known"), table.concat(Mock.rows(), "\n"))
    Window:SetFilter("missing")
    -- a class trainer's window: its prices win, what it calls used is known, the button opens the window
    Mock.classTrainer({ { name = "Heroic Strike", sub = "Rank 3", type = "available", cost = 1500, level = 16 },
        { name = "Heroic Strike", sub = "Rank 2", type = "used", cost = 200, level = 8 }, { name = "Mana Burn", sub = "Rank 1", type = "available", cost = 5 } }, "Kelv Sternhammer")
    local heroic = Class.Spell("Heroic Strike")
    equal(Class:Cost(heroic.ranks[2]), 1500, "the trainer's price over the table's"); equal(Class:RankKnown(heroic.ranks[1]), true, "rank 2 'used': known")
    equal(ns.db.trainer.WARRIOR["Heroic Strike:3"].level, 16); equal(ns.db.trainer.WARRIOR["Mana Burn:1"], nil, "not a warrior's: not written down")
    equal(Class.lastTrainer.npc, "Kelv Sternhammer"); equal(Class.lastTrainer.read.spells, 2)
    local button = AKForeverTrainingTrainerButton
    check(button and button:IsShown(), "the button is on the class trainer's window"); equal(button:GetText(), "All training")
    Window:Close()
    button:Click()
    check(Window.window:IsShown()); equal(Window.tab, "spells")
    local _, beside = Window.window:GetPoint(1)
    equal(beside, ClassTrainerFrame, "beside the trainer")
    check(has(Mock.rows(), "Prices of the ranks a trainer's window showed are its own"), "the card says whose prices they are")
    Mock.leaveTrainer()
    equal(button:IsShown(), false)
    -- a Weapon Master: what it teaches, at what price, and what you have
    Mock.classTrainer({ { name = "Polearms", type = "available", cost = 1000 }, { name = "Two-Handed Swords", type = "used", cost = 1000 } }, "Woo Ping")
    Mock.leaveTrainer()
    equal(Class:WeaponKnown(ns.Data.weapons[7]), true, "two-handed swords: used, so known")
    Window:SetTab("weapons")
    check(has(Mock.rows(), "+ Polearms") and has(Mock.rows(), "Taught by Woo Ping"), table.concat(Mock.rows(), "\n"))
    check(not has(Mock.rows(), "+ Two-Handed Swords"), "known: not under Missing")
    check(has(Mock.rows(), "+ Bows") and has(Mock.rows(), "A Weapon Master: Woo Ping (Stormwind)"), "one nobody has been seen to teach: the faction's Weapon Masters")
    check(not has(Mock.rows(), "Wands"), "a warrior learns no wands")
    -- riding: level 40, and known by the skill line
    Window:SetTab("riding")
    check(has(Mock.rows(), "+ Apprentice Riding") and has(Mock.rows(), "40 level") and has(Mock.rows(), "100g"), table.concat(Mock.rows(), "\n"))
    equal(Window.cards[1].state, "later", "level 30: it waits")
    Mock.state.skills = { { name = "Riding", rank = 75 } }
    Mock.fire("SKILL_LINES_CHANGED")
    check(not has(Mock.rows(), "+ Apprentice Riding") and has(Mock.rows(), "+ Journeyman Riding"), table.concat(Mock.rows(), "\n"))
    -- to chat
    Mock.slash("cost")
    check(printed("up to your level:") and printed("everything:"), table.concat(Mock.printed, "\n"))
    -- a warrior has no Pet tab
    Mock.slash("show pet")
    equal(Window.tab, "spells"); equal(Window.widgets.tabs.pet:IsShown(), false)
end)

scenario("a paladin's or warlock's class mount stands in for the riding trainer's skill", function()
    local ns = start({ class = "PALADIN", race = "Human", faction = "Alliance", level = 40 })
    local Class, Window = ns.Class, ns.Window
    Mock.slash("show riding")
    check(has(Mock.rows(), "+ Apprentice Riding  Class mount") and has(Mock.rows(), "Or Summon Warhorse from your class trainer at level 40 - it gives the riding skill"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Or Summon Charger from your class trainer at level 60"), table.concat(Mock.rows(), "\n"))
    equal(Class:Totals().all.riding, 11000000, "until the class trainer shows the mount's price, the riding trainer's counts")
    Mock.classTrainer({ { name = "Summon Warhorse", type = "available", cost = 350000, level = 40 } }, "Lord Grayson Shadowbreaker")
    Mock.leaveTrainer()
    equal(Class:Totals().all.riding, 350000 + 10000000, "the warhorse's 35g instead of the apprentice skill's 100g")
    Window:Render()
    check(has(Mock.rows(), "at level 40 for 35g - it gives the riding skill"), table.concat(Mock.rows(), "\n"))
    -- the warhorse learned: the apprentice skill is had
    Mock.learnSpell(1279399)
    equal(Class:RidingKnown(ns.Data.riding[1]), true); equal(Class:RidingKnown(ns.Data.riding[2]), false)
    -- a warrior has no class mount
    local ns2 = start({ class = "WARRIOR", level = 40 })
    Mock.slash("show riding")
    check(not has(Mock.rows(), "Class mount") and not has(Mock.rows(), "Summon"), table.concat(Mock.rows(), "\n"))
end)

scenario("a macro's tooltip (#showtooltip) says it too - by the macro, by the button's slot, or by the spell's name in its lines", function()
    local ns = start({ class = "WARRIOR", race = "Dwarf", faction = "Alliance", level = 30, playerSpells = { 6673, 5242, 772, 6546, 6547, 6548 } })
    Mock.state.spells[6548] = { name = "Rend" }
    Mock.state.spells[5242] = { name = "Battle Shout" }
    -- the macro's index: GetMacroSpell names Rend
    Mock.state.macros[3] = 6548
    equal(Mock.macroTooltip(3, { "Rend", "Wounds the target ..." })[1], "Rank 5 at level 40 (2g 20s)")
    -- a macro whose spell is not the one the lines speak of: nothing guessed
    equal(Mock.macroTooltip(3, { "Battle Shout", "The warrior shouts ..." })[1], nil, "the lines do not confirm it")
    -- the button's slot: a macro there, whose spell is Battle Shout
    Mock.state.actions[61] = { "macro", 7, nil }
    Mock.state.macros[7] = 5242
    equal(Mock.macroTooltip(99, { "Battle Shout" }, { action = 61 })[1], "Rank 3 can be trained now (60s)", "by the button")
    -- no lines to confirm with: the first route stands
    equal(Mock.macroTooltip(3, {})[1], "Rank 5 at level 40 (2g 20s)")
    -- off: nothing
    Mock.slash("tooltip off")
    equal(Mock.macroTooltip(3, { "Rend" })[1], nil, "turned off")
    Mock.slash("tooltip on")
    equal(ns.Class.tipStats.macros, 3)
end)

scenario("a spell's tooltip says when a higher rank can be trained, and at what level", function()
    local ns = start({ class = "WARRIOR", race = "Dwarf", faction = "Alliance", level = 30, playerSpells = { 6673, 5242, 772, 6546, 6547, 6548 } })
    -- Battle Shout 2 known, rank 3 is level 22: trainable now
    local lines = Mock.spellTooltip(5242)
    equal(lines[1], "Rank 3 can be trained now (60s)")
    -- the tooltip of rank 1 (an old action bar button): a lower rank, said first, then the same line
    local low = Mock.spellTooltip(6673)
    equal(low[1], "Lower rank - you know Rank 2", "a downrank is warned of")
    equal(low[2], "Rank 3 can be trained now (60s)")
    equal(#Mock.spellTooltip(5242), 1, "the highest rank known: no warning")
    -- Rend 1 with Rend 4 known
    equal(Mock.spellTooltip(772)[1], "Lower rank - you know Rank 4")
    -- Rend 4 known (level 30), rank 5 is level 40: when, not now
    equal(Mock.spellTooltip(6548)[1], "Rank 5 at level 40 (2g 20s)")
    -- a rank not had (Battle Shout 4 in the trainer's list): nothing
    equal(Mock.spellTooltip(11549)[1], "Rank 3 can be trained now (60s)", "a higher rank's tooltip of a spell you have: still your next rank")
    equal(Mock.spellTooltip(21551)[1], nil, "Mortal Strike, never learned: nothing")
    -- Heroic Strike's free first rank (not in the trainer's list; looked up by name): rank 2 is level 8
    Mock.state.spells[78] = { name = "Heroic Strike" }
    equal(Mock.spellTooltip(78)[1], "Rank 2 can be trained now (2s)")
    -- every rank known: nothing said
    for _, r in ipairs(ns.Class.Spell("Battle Shout").ranks) do Mock.state.playerSpells[r.id] = true end
    equal(Mock.spellTooltip(5242)[1], "Lower rank - you know Rank " .. ns.Class.Spell("Battle Shout").ranks[#ns.Class.Spell("Battle Shout").ranks].rank, "rank 2 with every rank known: only the warning")
    local top = ns.Class.Spell("Battle Shout").ranks
    equal(Mock.spellTooltip(top[#top].id)[1], nil, "the top rank: nothing to say")
    -- a spell not of this class, a secret id, the option off: nothing
    equal(Mock.spellTooltip(465)[1], nil, "a paladin's aura on a warrior's tooltip: none of ours")
    equal(Mock.spellTooltip(Mock.SECRET)[1], nil)
    Mock.slash("tooltip off")
    equal(Mock.spellTooltip(6548)[1], nil, "turned off")
    Mock.slash("tooltip on")
    equal(Mock.spellTooltip(6548)[1], "Rank 5 at level 40 (2g 20s)")
    -- a trainer's price wins here too
    Mock.classTrainer({ { name = "Rend", sub = "Rank 5", type = "unavailable", cost = 20000, level = 40 } }, "Kelv Sternhammer")
    Mock.leaveTrainer()
    equal(Mock.spellTooltip(6548)[1], "Rank 5 at level 40 (2g)")
    equal(ns.Class.tipStats.lines > 0, true); equal(#Mock.errors, 0, Mock.errors[1])
    -- in the game the money is the number and the coin's icon: 16 and the silver coin, not 16s
    ns.Window.coinIcons = true
    equal(ns.Window.Money(1600), "16|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t")
    equal(ns.Window.Money(22005), "2|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t 20|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t 5|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t")
    equal(ns.Window.Money(0), "0|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t")
    check(Mock.spellTooltip(6548)[1]:find("UI-GoldIcon", 1, true), "the tooltip line too")
end)

scenario("another class's training, looked at from this character: none of it known, every race's spells, its tabs", function()
    local ns = start({ class = "WARRIOR", race = "Dwarf", faction = "Alliance", level = 30, playerSpells = { 6673, 5242 } })
    local Class, Window = ns.Class, ns.Window
    Mock.slash("")
    equal(Window.widgets.classMenu, true, "a dropdown")
    equal(Window.widgets.class:GetText(), "Warrior  (yours)", "the dropdown names your own class")
    local own = Class:Totals()
    local entries = Window.widgets.class:MenuEntries()
    equal(#entries, 9, "the nine classes")
    equal(entries[1].text, "Warrior  (yours)"); equal(entries[2].text, "Paladin")
    -- choosing Paladin
    entries[2].setSelected()
    equal(Class:Viewing(), "PALADIN"); equal(Class:Own(), false)
    equal(Window.widgets.class:GetText(), "Paladin", "the dropdown shows the class looked at")
    equal(Window.widgets.class:MenuEntries()[2].isSelected(), true)
    check(Window.widgets.info:GetText():find("Looking at Paladin", 1, true), Window.widgets.info:GetText())
    -- the spell tooltip is the character's own, whichever class the window looks at
    check(Mock.spellTooltip(5242)[1], "Battle Shout 2's tooltip still speaks while a paladin is looked at")
    check(has(Mock.rows(), "- Paladin training at level 30"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "+ Holy Light") or has(Mock.rows(), "+ Seal of Righteousness"), "the paladin's spells: " .. table.concat(Mock.rows(), "\n"))
    check(not has(Mock.rows(), "+ Battle Shout"), "not the warrior's")
    check(has(Mock.rows(), "Riding or class mount"), "a paladin's riding")
    Mock.state.playerSpells[465] = true -- a spell id the client says yes to (a paladin's Devotion Aura): still not this warrior's
    Mock.fire("SPELLS_CHANGED")
    local paladin = Class:Totals()
    equal(paladin.known, 0, "none of a paladin's ranks are this warrior's")
    check(paladin.all.class ~= own.all.class)
    -- the class names in its slash command; a priest's race spells all listed
    Mock.slash("class priest")
    equal(Class:Viewing(), "PRIEST")
    Window:SetFilter("all")
    check(has(Mock.rows(), "+ Desperate Prayer  Dwarf") and has(Mock.rows(), "+ Feedback  Human") and has(Mock.rows(), "+ Shadowguard  Troll"), "every race's, each tagged: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "+ Holy Nova  Talent"), "a talent's ranks are listed")
    -- a hunter's tabs, with the pets; a warlock's, with the demons
    Mock.slash("class hunter")
    check(Window.widgets.tabs.pet:IsShown() and Window.widgets.tabs.beasts:IsShown(), "the hunter's Pet and Beasts tabs")
    Window:SetTab("pet")
    check(has(Mock.rows(), "+ Bite"), table.concat(Mock.rows(), "\n"))
    Mock.slash("class warlock")
    equal(Window.tab, "pet", "the Pet tab is the Demons tab now"); check(Window.widgets.tabs.pet:GetText():find("Demons", 1, true))
    Window:SetTab("pet")
    check(has(Mock.rows(), "+ Firebolt"), table.concat(Mock.rows(), "\n"))
    check(ns.Class:Totals().all.grimoire > 0, "a warlock's grimoires in its sum")
    -- a trainer read while another class is looked at is still the character's own
    Mock.classTrainer({ { name = "Battle Shout", sub = "Rank 3", type = "available", cost = 5000, level = 22 } }, "Kelv Sternhammer")
    Mock.leaveTrainer()
    equal(ns.db.trainer.WARRIOR["Battle Shout:3"].cost, 5000); equal(ns.db.trainer.WARLOCK, nil)
    -- choosing your own class again
    Window.widgets.class:MenuEntries()[1].setSelected()
    equal(Class:Viewing(), "WARRIOR"); equal(Class:Own(), true); equal(Class.view, nil)
    equal(Window.widgets.class:GetText(), "Warrior  (yours)")
    equal(Class:RankKnown(Class.Spell("Battle Shout").ranks[2]), true, "your own ranks again")
    -- a client without Blizzard's dropdown: a button that walks through the classes
    Class.view = nil
    Class:NextView(); equal(Class:Viewing(), "PALADIN")
    for _ = 1, 8 do Class:NextView() end
    equal(Class.view, nil, "nine steps: your own class again")
    Mock.slash("class nonsense")
    check(printed("usage: /aktr class"))
end)

scenario("race and secrets: a race's own spells are that race's; a secret answer is no answer", function()
    local ns = start({ class = "PRIEST", race = "Human", faction = "Alliance", level = 40 })
    local Class = ns.Class
    equal(Class:ForMe(Class.Spell("Feedback")), true); equal(Class:ForMe(Class.Spell("Desperate Prayer")), false, "a dwarf's")
    Mock.slash("")
    check(has(Mock.rows(), "+ Feedback  Human") and not has(Mock.rows(), "Desperate Prayer"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "(it comes free)") or has(Mock.rows(), "Not learned"), "nothing known: said so")
    local totals = Class:Totals()
    local dwarf = 0
    for _, r in ipairs(Class.Spell("Desperate Prayer").ranks) do dwarf = dwarf + r.cost end
    check(dwarf > 0, "the dwarf's ranks cost something")
    local ns2 = start({ class = "PRIEST", race = "Dwarf", faction = "Alliance", level = 40 })
    check(ns2.Class:Totals().all.class ~= totals.all.class, "a dwarf priest's sum is not a human's")
    -- IsPlayerSpell answers a secret: nothing is known, nothing breaks
    Mock.state.secretSpells = true
    equal(ns2.Class.PlayerSpell(6673), false)
    Mock.slash("")
    check(#Mock.rows() > 0)
    equal(#Mock.errors, 0, Mock.errors[1])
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
    local report = AKForeverTrainingDB.diag
    equal(report.asked, true); check(AKForeverTrainingDB.diagAtLogout, "the logout's report goes beside it")
    equal(report.addonVersion, "0.1.0-test"); equal(report.build.build, "70205"); equal(report.character, "Purr Gola - ClassicBetaPvE")
    equal(report.client.trainer.petType, 3); equal(report.client.spellBook.petBank, 1); equal(report.client.units.petFamilyNow, "Wolf")
    equal(report.data.abilities, 30); equal(report.known.learned.Bite[3], 3); equal(report.known.pet.name, "Ragged Scavenger")
    equal(report.window.shown, true); check(report.window.cards > 0)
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
    walk(AKForeverTrainingDB, "AKForeverTrainingDB")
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
    check(printed("commands:") and printed("/aktr find"))
end)

------------------------------------------------------------------------
Mock.realPrint("")
Mock.realPrint(passed .. " passed, " .. #failures .. " failed")
if #failures > 0 then
    os.exit(1)
end
