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

scenario("the data: thirty-one abilities, ranks in order, every family named, every teacher of a known family", function()
    local ns = start()
    local Data, Lookup = ns.Data, ns.Lookup
    local counts = Lookup.Counts()
    equal(counts.abilities, 31); equal(counts.ranks, 153); check(counts.teaching >= 480, "teaching entries: " .. counts.teaching)
    check(counts.beasts >= 565, "beasts: " .. counts.beasts); equal(counts.families, 18, "eighteen families: the seventeen with beasts, and foxes - Petopia's Forever page of 2026-11-28 no longer has core hounds (Season of Discovery's)")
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
    equal(teachers[1].name, "Juvenile Vuldren", "the lowest-level teacher first"); equal(teachers[1].min, 1); equal(teachers[1].zone, "Zephras Isle")
    check(#teachers >= 16, "Bite 1's teachers: " .. #teachers)
    check(Lookup.Ability("Mine!") and Lookup.Ability("Sonic Blast"), "the two abilities new in the catalog of 2026-11-17")
    equal(Lookup.Ability("mine").name, "Mine!", "by its key, the mark left out")
    check(type(Lookup.Beast("Thicket Lurker").id) == "number", "a beast only the rank lists name carries its creature id too")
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
    check(has(Mock.rows(), "+ Bite 1") and has(Mock.rows(), "+ Bite 8") and has(Mock.rows(), "Open Beast Training once"), "every rank is a card, and says so: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "- What to tame next  every family | 0 ranks"), "the tame-next card, with nothing to say yet: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "31 abilities are not checked yet: open Beast Training with a pet of each family out"), table.concat(Mock.rows(), "\n"))
    check(not has(Mock.rows(), "can learn") and not has(Mock.rows(), "Other families"), "no pet at your side: one list")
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
    equal(Known:Status("Lightning Breath", 6), "missing", "the top rank has its beasts since the catalog of 2026-11-17")
    equal(Known:Status("Lightning Breath", 1), "nobody", "no beast is recorded for rank 1")
    Mock.leaveTrainer()
    Mock.pet({ name = "Legs", level = 20, family = "Spider", spells = {} })
    Mock.trainer({ { name = "Growl", sub = "Rank 1", type = "used", cost = 0, level = 1 } })
    equal(Known:Status("Web", 1), "missing", "a spider's list seen, Web not in it: beasts teach it")
    equal(Known:Status("Web", 4), "missing", "Web 4 has its spiders since the catalog of 2026-11-28")
    equal(Known:Status("Web", 5), "nobody", "and no beast is recorded for Web 5")
    Mock.leaveTrainer()
    Mock.pet({ name = "Giggles", level = 20, family = "Hyena", spells = {} })
    Mock.trainer({ { name = "Growl", sub = "Rank 1", type = "used", cost = 0, level = 1 } })
    equal(Known:Status("Tendon Rip", 4), "nobody", "a hyena's list seen; no beast is recorded for Tendon Rip 4")
    Mock.leaveTrainer()
    Mock.pet({ name = "Raptor", level = 30, family = "Raptor", spells = {} })
    -- the window colours the ranks
    Mock.slash("show pet")
    ns.Window:SetFilter("all")
    local function cardText(title)
        local at = Mock.rowIndex("+ " .. title .. " ")
        check(at, "a card " .. title .. ": " .. table.concat(Mock.rows(), "\n"))
        return Mock.rows()[at] .. " / " .. Mock.rows()[at + 1] .. " / " .. Mock.rows()[at + 2]
    end
    -- one card per rank: Bite 4 is yours, Bite 5 waits for level 32
    check(cardText("Bite 4"):find("24 level", 1, true) and cardText("Bite 4"):find("/     Known /", 1, true), cardText("Bite 4"))
    check(cardText("Bite 5"):find("32 level", 1, true), "the rank's level at the card's right: " .. cardText("Bite 5"))
    -- measured against the hunter's level, as a grimoire is, not the pet's (a level-30 raptor, the hunter below 32)
    equal(Mock.state.units.player.level < 32, true)
    check(cardText("Bite 5"):find("13 TP  (you are " .. Mock.state.units.player.level .. ")", 1, true), "the later rank says your level: " .. cardText("Bite 5"))
    check(cardText("Bite 5"):find("Not learned - ", 1, true), "and the handiest beast that teaches it: " .. cardText("Bite 5"))
    check(not has(Mock.rows(), "your pet is"))
    local function stateOf(title)
        for _, card in ipairs(ns.Window.cards) do
            if card.text == title then return card.state end
        end
    end
    equal(stateOf("Bite 4"), "known"); equal(stateOf("Bite 5"), "later"); equal(stateOf("Claw 2"), "now")
    -- a pet above the hunter changes nothing: rank 5 (32) is still later for a level-30 hunter
    Mock.pet({ name = "Raptor", level = 40, family = "Raptor", spells = {} })
    Mock.slash("show pet")
    check(cardText("Bite 5"):find("13 TP  (you are 30)", 1, true), "your level, not the pet's 40: " .. cardText("Bite 5"))
    equal(stateOf("Bite 5"), "later")
    Mock.pet({ name = "Raptor", level = 30, family = "Raptor", spells = {} })
    Mock.slash("show pet")
    -- Growl 3 learned, Growl 2 never: rank 3 covers it - said under All, not listed as missing
    check(cardText("Growl 2"):find("Not learned - Rank 3, which you know, covers it", 1, true), cardText("Growl 2"))
    equal(stateOf("Growl 2"), "plain")
    check(cardText("Growl 4"):find("The pet trainer teaches it", 1, true), cardText("Growl 4"))
    check(cardText("Web 1"):find("Not learned - tame: ", 1, true), "a spider's list was read, Web not in it: " .. cardText("Web 1"))
    check(cardText("Tendon Rip 4"):find("No beast recorded yet - worth a try: Snickerfang Hyena  49-50, Blasted Lands  (+1 more)", 1, true), "no beast recorded: the hyenas of that level: " .. cardText("Tendon Rip 4"))
    check(cardText("Prowl 1"):find("not seen yet (Cat)", 1, true), "a cat's ability, no cat's list seen: " .. cardText("Prowl 1"))
    -- the pet's own abilities first, every other family's under its own heading; each part in level order
    local own, others, bite, howl = Mock.rowIndex("Your Raptor can learn"), Mock.rowIndex("Other families - "), Mock.rowIndex("+ Bite 1 "), Mock.rowIndex("+ Furious Howl 1 ")
    check(own and others and bite and howl and own < bite and bite < others and others < howl, "a raptor bites, a raptor does not howl: " .. tostring(own) .. " " .. tostring(bite) .. " " .. tostring(others) .. " " .. tostring(howl))
    check(Mock.rows()[others]:find("your Raptor cannot learn", 1, true), Mock.rows()[others])
    local cards, parts, previous = ns.Window.cards, 0, nil
    for _, card in ipairs(cards) do
        if card.note then
            parts, previous = parts + 1, nil
        elseif card.rank then
            check(not previous or tonumber(previous.skill) <= tonumber(card.skill), "in level order: " .. tostring(previous and previous.text) .. " before " .. card.text)
            previous = card
        end
    end
    equal(parts, 2, "two headings")
    ns.Window:SetFilter("missing")
    check(not has(Mock.rows(), "+ Growl 2 ") and not has(Mock.rows(), "+ Bite 4 ") and has(Mock.rows(), "+ Bite 5 "), "Missing: what is neither yours nor covered")
    ns.Window:SetFilter("known")
    check(has(Mock.rows(), "+ Bite 4 ") and not has(Mock.rows(), "+ Bite 5 ") and not has(Mock.rows(), "+ Growl 2 "), "Known: the ranks you have")
    check(not has(Mock.rows(), "What to tame next"), "nothing to tame among what you know")
    ns.Window:SetFilter("all")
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
    local bite = Mock.rowIndex("+ Bite 4 ")
    check(bite, "a Bite 4 card: " .. table.concat(Mock.rows(), "\n"))
    local biteCard
    for _, card in ipairs(Window.cards) do
        if card.text == "Bite 4" then biteCard = card end
    end
    equal(biteCard.icon, "Interface\\Icons\\ability_racial_cannibalize", "the ability's icon leads the card")
    check(Mock.rawRows()[bite]:find("Ability_Hunter_Pet_Wolf:14:14", 1, true) and Mock.rawRows()[bite]:find("Ability_Hunter_Pet_Bear:14:14", 1, true), "its families as icons: " .. Mock.rawRows()[bite])
    check(Mock.rows()[bite]:find("24 level", 1, true) and not Mock.rows()[bite]:find("pet level", 1, true), "the rank's level at the card's right: " .. Mock.rows()[bite])
    check(Mock.rows()[bite + 2]:find("31 to 37 damage - 10 TP", 1, true), "what the rank does and costs: " .. Mock.rows()[bite + 2])
    check(ns.Window.widgets.info:GetText():find("Ability_Hunter_Pet_Raptor", 1, true), "the pet's family icon in the header")
    equal(has(Mock.rows(), "+ Shell Shield "), true, "an ability of one rank goes by its name alone: " .. table.concat(Mock.rows(), "\n"))
    equal(has(Mock.rows(), "+ Shell Shield 1"), false)
    local card = Mock.cardFor("Bite 4")
    card:Enter()
    local tip = AKForeverTrainingTooltip
    check(tip and tip:IsShown(), "a tooltip on hover")
    equal(tip.__owner, card); check(tip.__lines[1] == "Bite" and tip.__lines[2] == "Bite the enemy, causing damage.", table.concat(tip.__lines or {}, " / "))
    check(tip.__lines[3]:find("^Rank 4: "), "the rank's own words: " .. tostring(tip.__lines[3]))
    equal(tip.__lines[4], "Rank 4 at level 24 - 10 TP")
    card:Leave()
    equal(tip:IsShown(), false, "and gone with the mouse")
    Mock.clickRow(bite)
    -- a rank's card opens onto that rank and the beasts that teach it
    check(has(Mock.rows(), "- Bite 4") and has(Mock.rows(), "Rank 4  level 24"), "Bite 4 opened: " .. table.concat(Mock.rows(), "\n"))
    check(not has(Mock.rows(), "Rank 3  level") and not has(Mock.rows(), "Rank 5  level"), "and no other rank: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Bite the enemy, causing damage."), "the ability's own words")
    check(has(Mock.rows(), "Learned by: Bat, Bear"), "and its families in words")
    check(has(Mock.rows(), "Rank 4  level 24  -  31 to 37 damage | 10 TP"), "the rank says what it does and what it costs: " .. table.concat(Mock.rows(), "\n"))
    check(not has(Mock.rows(), "Your pet is level"), "a level-30 pet can be taught a level-24 rank: nothing to say")
    check(has(Mock.rows(), "Ghostpaw Alpha"), "a rank you lack names its teachers: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Ashenvale") and has(Mock.rows(), "(Wolf)"))
    check(Mock.rawRows()[Mock.rowIndex("Ghostpaw Alpha")]:find("Ability_Hunter_Pet_Wolf", 1, true), "a teacher leads with its family's icon")
    -- an opened rank names every beast that teaches it - none held back behind a count (the user, 2026-12-23:
    -- "extending bite 3 shows the exhaustive list of creatures that can teach it")
    local opened = Mock.rowIndex("- Bite 4")
    local teachers = ns.Lookup.Teachers("Bite", 4)
    check(#teachers > 6, "Bite 4 has more teachers than the six the card once stopped at: " .. #teachers)
    local listed, inside, mixed, cut = {}, false, nil, nil
    for row = opened + 1, #Mock.rows() do
        local line = Mock.rows()[row]
        if line:find("^[+-] ") then
            break
        end
        cut = cut or (line:find("^%s+and %d+ more") and line)
        local words = line:gsub("^%s+", "")
        for _, beast in ipairs(teachers) do
            if words:find(beast.name .. "  ", 1, true) == 1 and words:find("(" .. beast.family .. ")", 1, true) then
                listed[beast.name] = true
                if not line:find("- above your level", 1, true) then
                    local dungeon = line:find("(Dungeon)", 1, true) ~= nil or line:find("(Raid)", 1, true) ~= nil
                    mixed = mixed or (inside and not dungeon and line)
                    inside = inside or dungeon
                end
            end
        end
    end
    for _, beast in ipairs(teachers) do
        check(listed[beast.name], "every teacher of Bite 4 is in the opened card, " .. beast.name .. " too: " .. table.concat(Mock.rows(), "\n"))
    end
    check(not mixed, "a dungeon's beasts come after the world's: " .. tostring(mixed))
    check(inside, "Bite 4 has a dungeon's beasts, and they are listed too")
    check(not cut, "no line counts the beasts left out: " .. tostring(cut))
    check(not has(Mock.rows(), "- in this zone"), "nobody teaches Bite 4 in Mulgore")
    check(Window.Effect(ns.Lookup.Ability("Great Stamina"), 2):find("^increased by %d+$"), "a bare number takes the words before it: " .. Window.Effect(ns.Lookup.Ability("Great Stamina"), 2))
    equal(Window.Effect(ns.Lookup.Ability("Growl"), 2), "", "no numbers, nothing to say")
    equal(Window.Effect(ns.Lookup.Ability("Shell Shield"), 1) ~= "", true, "one rank: its text")
    check(not has(Mock.rows(), "the Beasts tab finds them"), "no teacher is left for another tab to find: " .. table.concat(Mock.rows(), "\n"))
    -- the beasts of the zone you stand in come first, and say so
    Mock.state.zone = "Duskwood"
    Window:Render()
    local first = Mock.rowIndex("- Bite 4") + 4
    check(Mock.rows()[first]:find("Duskwood", 1, true) and Mock.rows()[first]:find("- in this zone", 1, true), "the first teacher is one of Duskwood's: " .. Mock.rows()[first])
    Mock.state.zone = "Mulgore"
    -- a pet below the rank's level: the card says when it can be taught
    Mock.pet({ name = "Raptor", level = 20, family = "Raptor", spells = {} })
    Window:Render()
    check(has(Mock.rows(), "Your pet is level 20: it can be taught this at level 24."), table.concat(Mock.rows(), "\n"))
    Mock.pet({ name = "Raptor", level = 30, family = "Raptor", spells = {} })
    Window:Render()
    -- the trainer's rank, and one nobody teaches
    Mock.clickRow(Mock.rowIndex("- Bite 4")) -- closes it
    check(not has(Mock.rows(), "(Wolf)  - above your level") and Mock.rowIndex("+ Bite 4 "), "closed again")
    Mock.clickRow(Mock.rowIndex("+ Growl 4 "))
    check(has(Mock.rows(), "The pet trainer teaches it."))
    Mock.clickRow(Mock.rowIndex("- Growl 4"))
    -- (the catalog of 2026-11-28 left one rank with beasts worth a try: Tendon Rip 4, two hyenas)
    Mock.clickRow(Mock.rowIndex("+ Tendon Rip 4 "))
    check(has(Mock.rows(), "    not seen yet (Hyena)"), "no hyena's list has been read: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Beast Training lists only what the pet at your side can learn: open it with a Hyena out"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "No beast is recorded for it yet. Worth a try - its family, at this rank's level:"), "and no beast is recorded for it: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Snickerfang Hyena  49-50, Blasted Lands  (Hyena)  - above your level"), "the hyenas of that level, the nearest first: " .. table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Ravage  51, Blasted Lands  (Hyena)  - above your level") and has(Mock.rows(), "A beast you tame that knows it is remembered here"), table.concat(Mock.rows(), "\n"))
    check(not has(Mock.rows(), "nobody known to teach it"), "said once")
    check(not has(Mock.rows(), "Snickerfang Matriarch"), "the hyena that teaches rank 5 is no guess for rank 4")
    Mock.clickRow(Mock.rowIndex("- Tendon Rip 4"))
    -- the filter: Known lists the ranks you have, Missing the ones you lack
    Window:SetFilter("known")
    check(has(Mock.rows(), "+ Bite 3 ") and not has(Mock.rows(), "+ Bite 4 "), "Bite 3 is yours, Bite 4 is not")
    Window:SetFilter("missing")
    check(has(Mock.rows(), "+ Bite 4 ") and not has(Mock.rows(), "+ Bite 3 "))
    -- the search box narrows the cards - by the ability, by the rank - and puts the tame-next card away
    Window.widgets.search:SetText("howl")
    check(has(Mock.rows(), "+ Furious Howl 1 ") and not has(Mock.rows(), "+ Bite") and not has(Mock.rows(), "What to tame next"), table.concat(Mock.rows(), "\n"))
    Window.widgets.search:SetText("bite 4")
    check(has(Mock.rows(), "+ Bite 4 ") and not has(Mock.rows(), "+ Bite 5 "), table.concat(Mock.rows(), "\n"))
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

scenario("what to tame next: for the pet at your side, the best rank your level allows that you lack, the handiest beasts first; the trainer's ranks and the later ones apart", function()
    local ns = start()
    local Window, Known = ns.Window, ns.Known
    local function find(list, name)
        for _, item in ipairs(list) do
            if item.ability.name == name then return item end
        end
        return nil
    end
    -- Beast Training never read: what you know is not known, so nothing is proposed
    local plan = Window:TameNext()
    equal(plan.family, nil); equal(#plan.wanted, 0); equal(#plan.trainer, 0); equal(plan.unseen, 31, "every ability unchecked")
    -- a level 30 hunter with a raptor: Bite 1-3, Growl 1 and 3, Claw 1, Great Stamina 2
    Mock.pet({ name = "Raptor", level = 30, family = "Raptor", spells = {} })
    Mock.trainer(TRAINING, { total = 21, used = 5 })
    Mock.leaveTrainer()
    plan = Window:TameNext()
    equal(plan.family, "Raptor"); equal(plan.unseen, 0)
    local bite = find(plan.wanted, "Bite")
    equal(bite.rank.rank, 4, "Bite 3 known, level 30: rank 4 (level 24), not rank 5 (32)")
    equal(bite.status, "missing"); check(#bite.teachers >= 6, "its teachers: " .. #bite.teachers)
    local above, order = false, {}
    for _, beast in ipairs(bite.teachers) do
        check(not (above and not beast.above), "a beast you can tame comes before one above your level: " .. beast.name)
        above = above or beast.above
        equal(beast.above, beast.min > 30, beast.name)
        order[#order + 1] = beast.name .. " " .. beast.min .. "-" .. beast.max
    end
    local closest = bite.teachers[1]
    for _, beast in ipairs(bite.teachers) do
        check(beast.above or (30 - closest.max) <= math.max(0, 30 - beast.max), "the nearest to your level first: " .. table.concat(order, ", "))
    end
    equal(find(plan.wanted, "Claw").rank.rank, 4, "Claw 1 learned: ranks 2 and 3 are passed over for the best the level allows")
    equal(find(plan.wanted, "Furious Howl"), nil, "a raptor does not howl")
    equal(find(plan.wanted, "Growl"), nil, "the pet trainer's ranks are not tamed for")
    equal(find(plan.trainer, "Growl").rank.rank, 4); equal(find(plan.trainer, "Great Stamina").rank.rank, 5)
    equal(find(plan.later, "Bite").rank.rank, 5, "the first rank above your level"); equal(find(plan.later, "Bite").rank.level, 32)
    local rend = find(plan.wanted, "Savage Rend")
    equal(rend.rank.rank, 2, "the raptor's own ability, taught by raptors since the catalog of 2026-11-17")
    local at = {}
    for index, beast in ipairs(rend.teachers) do
        at[beast.name] = index
    end
    check(at["Thicket Lurker"] > at["Highland Scytheclaw"], "a dungeon's beast (27) comes after the world's, nearer your level or not (25-26)")
    equal(#plan.open, 0, "every rank a raptor can have at 30 has a beast")
    for _, item in ipairs(plan.wanted) do
        equal(item.above, false, item.ability.name .. ": a beast of your level teaches it")
    end
    -- at 24, every beast that teaches Claw 4 is above you: it goes last, and says so
    Mock.state.units.player.level = 24
    local early = Window:TameNext().wanted
    equal(early[#early].ability.name, "Claw", "what no beast of your level teaches goes last"); equal(early[#early].above, true); equal(early[1].above, false)
    Mock.state.units.player.level = 30
    -- standing in Duskwood, where Bite 4 is taught: that one first, its Duskwood beasts first
    Mock.state.zone = "Duskwood"
    plan = Window:TameNext()
    equal(plan.wanted[1].ability.name, "Bite"); equal(plan.wanted[1].here, true)
    equal(plan.wanted[1].teachers[1].here, true); equal(plan.wanted[1].teachers[1].zone, "Duskwood")
    Mock.state.zone = "Mulgore"
    equal(Window:TameNext().wanted[1].here, false)
    -- the card on the Pet tab
    Mock.slash("show pet")
    local rows = Mock.rows()
    equal(Mock.rowIndex("- What to tame next  for your Raptor | 5 ranks"), 1, "the first card, open: " .. tostring(rows[1]))
    check(has(rows, "Bite 4  level 24  -  31 to 37 damage | 10 TP"), table.concat(rows, "\n"))
    check(has(rows, "        and 12 more"), "three beasts a rank, the rest counted: " .. table.concat(rows, "\n"))
    check(has(rows, "The pet trainer teaches: ") and has(rows, "Growl 4 (free)") and has(rows, "Great Stamina 5 (50 TP)"), table.concat(rows, "\n"))
    check(has(rows, "Later: Bite 5 at 32"), table.concat(rows, "\n"))
    check(not has(rows, "not checked yet"))
    Mock.clickRow(1)
    rows = Mock.rows()
    check(has(rows, "+ What to tame next") and has(rows, "5 ranks to pick up at your level") and has(rows, "First: "), "closed: the count and the first: " .. table.concat(rows, "\n", 1, 4))
    equal(Window.openTame, false)
    Mock.clickRow(1)
    equal(Window.openTame, true)
    -- the pet already carries a rank you have not learned: nothing to tame, fight beside it
    Mock.pet({ name = "Raptor", level = 30, family = "Raptor", spells = { { name = "Claw", sub = "Rank 4", id = 16830 } } })
    equal(Known:Status("Claw", 4), "pet")
    local claw = find(Window:TameNext().wanted, "Claw")
    equal(claw.status, "pet"); equal(#claw.teachers, 0)
    Window:Render()
    check(has(Mock.rows(), "Your pet has it - fight beside it until you learn it."), table.concat(Mock.rows(), "\n", 1, 12))
    -- Bite 4 learned: at 30 there is no Bite left to tame; at 32 it is Bite 5
    Mock.trainer({ { name = "Bite", sub = "Rank 4", type = "available", cost = 10, level = 24 } })
    Mock.leaveTrainer()
    plan = Window:TameNext()
    equal(find(plan.wanted, "Bite"), nil); equal(find(plan.later, "Bite").rank.rank, 5)
    Mock.state.units.player.level = 32
    plan = Window:TameNext()
    equal(find(plan.wanted, "Bite").rank.rank, 5); equal(find(plan.later, "Bite").rank.rank, 6)
    -- at 20, Growl 3 is the best the level allows and it is yours: Growl 2, never learned, is not proposed
    Mock.state.units.player.level = 20
    plan = Window:TameNext()
    equal(find(plan.trainer, "Growl"), nil, "a rank below one you know is behind you"); equal(find(plan.later, "Growl").rank.rank, 4)
    -- a level that cannot be read: every rank counts as within reach, nothing breaks
    Mock.state.units.player.level = Mock.SECRET
    plan = Window:TameNext()
    check(find(plan.wanted, "Bite").rank.rank >= 5, "the highest rank a beast teaches")
    equal(#plan.later, 0)
    Window:Render()
    check(has(Mock.rows(), "- What to tame next"))
    Mock.state.units.player.level = 30
    -- no pet at your side: every family, and the ones whose Beast Training was never read are counted, not guessed
    Mock.pet(nil)
    plan = Window:TameNext()
    equal(plan.family, nil); check(plan.unseen > 0, "cats, wolves ...: unchecked")
    equal(find(plan.wanted, "Prowl"), nil, "a cat's Prowl: unchecked, so not proposed")
    check(find(plan.wanted, "Dash"), "what the raptor's reading covered still counts")
    Window:Render()
    check(has(Mock.rows(), "- What to tame next  every family") and has(Mock.rows(), "not checked yet: open Beast Training with a pet of each family out"), table.concat(Mock.rows(), "\n", 1, 30))
    check(not has(Mock.rows(), "can learn") and not has(Mock.rows(), "Other families"), "no pet: one list")
end)

scenario("a rank no beast is recorded for: the beasts of its family at that rank's level are worth a try; a tame of yours that knew it is its teacher from then on", function()
    local ns = start()
    local Lookup, Known, Window = ns.Lookup, ns.Known, ns.Window
    local function names(list)
        local out = {}
        for _, beast in ipairs(list) do
            out[#out + 1] = beast.name
        end
        return table.concat(out, ", ")
    end
    -- Tendon Rip 4 (level 48, rank 5 at 60): no beast recorded; the hyenas whose lowest level is 48 to 59
    -- (the catalog of 2026-11-28 named beasts for every other rank that had some to try - Swipe 3 was this test's)
    equal(#Lookup.Teachers("Tendon Rip", 4), 0)
    local tries = Lookup.Candidates("Tendon Rip", 4)
    equal(names(tries), "Snickerfang Hyena, Ravage", "lowest level first")
    equal(tries[1].family, "Hyena"); equal(tries[1].min, 49); equal(tries[1].max, 50); equal(tries[1].zone, "Blasted Lands")
    -- the band is the rank's own: a hyena of 47 belongs to rank 3, and one that teaches another rank is not a guess
    local four = names(tries)
    check(not four:find("Slavering Hound", 1, true), "47 is rank 3's band, and it teaches rank 3: " .. four)
    check(not four:find("Snickerfang Matriarch", 1, true), "the Matriarch teaches Tendon Rip 5: not a guess for rank 4: " .. four)
    -- nothing to guess for a rank that has a teacher, the pet trainer's, every family's, an unknown one, a demon's
    equal(#Lookup.Candidates("Swipe", 2), 0, "beasts teach it"); equal(#Lookup.Candidates("Growl", 4), 0, "the pet trainer's")
    equal(#Lookup.Candidates("Cower", 1), 0); equal(#Lookup.Candidates("Nope", 1), 0); equal(#Lookup.Candidates("Swipe", 9), 0)
    equal(#Lookup.Candidates("Firebolt", 2), 0, "a demon's rank comes from a grimoire")
    equal(#Lookup.Candidates("Lightning Breath", 1), 0, "no wind serpent is that low: nothing to try")
    -- a level 50 hunter with a hyena, Beast Training read
    Mock.state.units.player.level = 50
    Mock.pet({ name = "Giggles", level = 50, family = "Hyena", spells = {} })
    Mock.trainer({ { name = "Growl", sub = "Rank 1", type = "used", cost = 0, level = 1 } })
    Mock.leaveTrainer()
    equal(Known:Status("Tendon Rip", 4), "nobody"); equal(Known:Status("Tendon Rip", 3), "missing")
    local plan = Window:TameNext()
    local swipe, open
    for _, item in ipairs(plan.wanted) do
        if item.ability.name == "Tendon Rip" then swipe = item end
    end
    for _, item in ipairs(plan.open) do
        if item.ability.name == "Tendon Rip" then open = item end
    end
    equal(swipe.rank.rank, 3, "the best rank a beast is recorded for")
    equal(open.rank.rank, 4, "and above it, the rank your level allows that no beast is recorded for")
    equal(open.tries[1].name, "Snickerfang Hyena", "the handiest of the hyenas worth a try: 49-50 at 50"); equal(open.tries[#open.tries].above, true, "the one above your level last")
    Mock.slash("show pet")
    Window:SetFilter("all")
    check(has(Mock.rows(), "No beast recorded yet: ") and has(Mock.rows(), "Tendon Rip 4 (worth a try: Snickerfang Hyena  49-50, Blasted Lands)"), "the tame card names it: " .. table.concat(Mock.rows(), "\n", 1, 40))
    local card = Mock.rowIndex("+ Tendon Rip 4 ")
    check(Mock.rows()[card + 1]:find("No beast recorded yet - worth a try: Snickerfang Hyena  49-50, Blasted Lands  (+1 more)", 1, true), Mock.rows()[card + 1])
    Mock.clickRow(card)
    check(has(Mock.rows(), "No beast is recorded for it yet. Worth a try - its family, at this rank's level:"), table.concat(Mock.rows(), "\n"))
    check(has(Mock.rows(), "Ravage  51, Blasted Lands  (Hyena)  - above your level"), table.concat(Mock.rows(), "\n"))
    check(not has(Mock.rows(), "nobody known to teach it"), "it is said once, with the beasts to try")
    -- Tendon Rip 5 (level 60): its one teacher is listed, nothing guessed; Web 5: no spider of that level is known
    equal(names(Lookup.Teachers("Tendon Rip", 5)), "Snickerfang Matriarch")
    equal(#Lookup.Candidates("Web", 5), 0)
    Mock.clickRow(Mock.rowIndex("+ Web 5 "))
    check(has(Mock.rows(), "No beast is recorded for it yet, and no beast of its family is known at that level."), table.concat(Mock.rows(), "\n"))
    -- a tame of yours knew Tendon Rip 4 (what Known writes to db.beasts): the beast teaches it from then on
    AKForeverTrainingDB.beasts["Ravage"] = { family = "Hyena", level = 51, listed = true, knows = { ["Tendon Rip"] = { [4] = true } } }
    AKForeverTrainingDB.beasts["Zephras Cackler"] = { family = "Hyena", level = 48, zone = "Zephras Isle", knows = { ["Tendon Rip"] = { [4] = true } } }
    AKForeverTrainingDB.beasts["Pesterhide Hyena"] = { family = "Hyena", level = 26, listed = true, knows = { ["Tendon Rip"] = { [2] = true } } }
    local teachers = Lookup.Teachers("Tendon Rip", 4)
    equal(names(teachers), "Zephras Cackler, Ravage", "lowest level first")
    equal(teachers[1].learned, true); equal(teachers[1].min, 48); equal(teachers[1].max, 48); equal(teachers[1].zone, "Zephras Isle"); equal(teachers[1].family, "Hyena")
    equal(teachers[2].min, 51); equal(teachers[2].max, 51); equal(teachers[2].zone, "Blasted Lands", "a beast the table has keeps the table's levels and zone")
    equal(#Lookup.Teachers("Tendon Rip", 2), 3, "a beast the data lists already is not listed twice")
    equal(#Lookup.Candidates("Tendon Rip", 4), 0, "a teacher is known now: nothing to guess")
    equal(Known:Status("Tendon Rip", 4), "missing")
    plan = Window:TameNext()
    for _, item in ipairs(plan.wanted) do
        if item.ability.name == "Tendon Rip" then swipe = item end
    end
    equal(swipe.rank.rank, 4); equal(swipe.teachers[1].name, "Zephras Cackler")
    for _, item in ipairs(plan.open) do
        check(item.ability.name ~= "Tendon Rip", "no longer an open rank")
    end
    Window:Render()
    check(has(Mock.rows(), "Zephras Cackler  48, Zephras Isle  (Hyena)  - a tame of yours showed it"), table.concat(Mock.rows(), "\n"))
    -- what the saved table holds is read with care: a broken entry is passed over
    AKForeverTrainingDB.beasts["Broken"] = "nonsense"
    AKForeverTrainingDB.beasts["Half"] = { knows = { ["Tendon Rip"] = "x" } }
    equal(#Lookup.Teachers("Tendon Rip", 4), 2)
    -- an owl at 35: Mine! 2 has no beast, Mine! 3 (level 30) has one - rank 3 is proposed, and the rank below it is not called open
    Mock.state.units.player.level = 35
    Mock.pet({ name = "Hooty", level = 35, family = "Bird of Prey", spells = {} })
    Mock.trainer({ { name = "Growl", sub = "Rank 1", type = "used", cost = 0, level = 1 } })
    Mock.leaveTrainer()
    equal(Known:Status("Mine!", 2), "nobody"); equal(Known:Status("Mine!", 3), "missing")
    plan = Window:TameNext()
    local mine
    for _, item in ipairs(plan.wanted) do
        if item.ability.name == "Mine!" then mine = item end
    end
    equal(mine.rank.rank, 3)
    for _, item in ipairs(plan.open) do
        check(item.ability.name ~= "Mine!", "a rank below the one proposed is behind you")
    end
end)

scenario("a string is asked whether it is secret before it is compared with anything", function()
    -- In the game a secret string is still of type "string", and comparing it - even with "" - is an error
    -- (Core.lua:72, saved on 2026-11-28). Plain Lua cannot raise on a comparison, so the order is what is
    -- tested: the empty string must reach the secret check, not be turned away by the comparison first.
    local ns = start()
    local before = Mock.secretAsked
    equal(ns.ReadableString(""), nil, "an empty string is nothing to read")
    equal(Mock.secretAsked, before + 1, "the secret check came first")
    equal(ns.ReadableString(Mock.SECRET), nil)
    equal(ns.ReadableString("Bite"), "Bite")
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
    check(has(Mock.rows(), "Rank 5  level 54 | ~2g") and not has(Mock.rows(), "~2g 10s 52c"), "the listed price, with a ~ - the client's 2g, not Wowhead's 2g 10s 52c")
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
    check(before.now.weapon > 0 and before.now.weapon == before.all.weapon, "at level 30 every weapon skill can be trained (Polearms ask for 20)")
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

scenario("a macro for a lower rank: the spell comes by its name - the highest rank you know - but the tooltip's 'Rank 2' is the rank the macro casts, and gets the lower-rank warning", function()
    local ns = start({ class = "WARRIOR", race = "Dwarf", faction = "Alliance", level = 30, playerSpells = { 6673, 5242, 772, 6546, 6547, 6548 } })
    Mock.state.spells[6548] = { name = "Rend" }
    Mock.state.spellByName = { Rend = 6548 } -- no macro index, no button slot answered (in game 2026-11-15): the name, rank 4
    local lines = Mock.macroTooltip(11, { "Rend", "Rank 2", "10 Rage", "Wounds the target ..." })
    equal(lines[1], "Lower rank - you know Rank 4", "the rank the tooltip shows is below the highest known")
    equal(lines[2], "Rank 5 at level 40 (2g 20s)", "and what can be trained next, as on the spell")
    equal(ns.Class.tipStats.macroRank, 2, "the report keeps the rank the tooltip named")
    -- the rank beside the name, as the client lays the first line out
    GameTooltip.__lines = {}
    GameTooltip.__owner = nil
    for _, fn in ipairs({ ns.Class.AddToMacroTooltip }) do
        fn(GameTooltip, { type = 25, id = 11, lines = { { leftText = "Rend", rightText = "Rank 1" }, { leftText = "10 Rage" } } })
    end
    equal(GameTooltip.__lines[1], "Lower rank - you know Rank 4")
    -- the macro for the highest rank: no warning
    lines = Mock.macroTooltip(11, { "Rend", "Rank 4", "10 Rage" })
    equal(lines[1], "Rank 5 at level 40 (2g 20s)")
    equal(lines[2], nil)
    -- no rank on the tooltip: the spell found, as before
    lines = Mock.macroTooltip(11, { "Rend" })
    equal(lines[1], "Rank 5 at level 40 (2g 20s)")
    equal(lines[2], nil)
    -- the spell's own tooltip is not a macro's: its id is its rank
    equal(Mock.spellTooltip(6546)[1], "Lower rank - you know Rank 4")
    equal(Mock.spellTooltip(6548)[1], "Rank 5 at level 40 (2g 20s)")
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
    check(not has(Mock.rows(), "What to tame next"), "another class looking at a hunter's has nothing to tame")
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

scenario("weapon skills are Forever's (the user, 2026-11-18: \"looks like druids can use polearms now in wow forever\") - a druid learns Polearms, from level 20; a rogue One-Handed Axes; a weapon names the Weapon Masters of your side who teach it; a Weapon Master's window that offers your class a weapon the table does not know adds it", function()
    local function weapons(ns, class)
        local out = {}
        for _, weapon in ipairs(ns.Class.Weapons(class)) do out[#out + 1] = weapon.name end
        return out
    end
    local ns = start({ class = "DRUID", level = 10, faction = "Alliance", race = "NightElf" })
    local Class, Window = ns.Class, ns.Window
    equal(table.concat(weapons(ns, "DRUID"), ", "), "One-Handed Maces, Two-Handed Maces, Polearms, Staves, Daggers, Fist Weapons", "a druid's, Polearms among them")
    check(has(weapons(ns, "ROGUE"), "One-Handed Axes"), "a rogue can use axes now")
    check(not has(weapons(ns, "ROGUE"), "Two-Handed Axes") and not has(weapons(ns, "ROGUE"), "Polearms"))
    check(not has(weapons(ns, "MAGE"), "Polearms") and not has(weapons(ns, "SHAMAN"), "Polearms") and not has(weapons(ns, "PRIEST"), "One-Handed Axes"), "nobody else gained them")
    check(has(weapons(ns, "WARRIOR"), "Polearms") and has(weapons(ns, "PALADIN"), "Polearms") and has(weapons(ns, "HUNTER"), "Polearms"), "the three who always could")

    -- level 10: Polearms wait for level 20 - listed, not in what you can train now
    Mock.slash("show weapons")
    Window:SetFilter("all")
    equal(Class:WeaponLevel(ns.Data.weapons[5]), 20); equal(Class:WeaponLevel(ns.Data.weapons[1]), 1)
    local sums = Class:Totals()
    equal(sums.all.weapon - sums.now.weapon, 1000, "Polearms' 10s is not in what level 10 can train")
    local function card(name)
        for _, entry in ipairs(Window.cards) do
            if entry.text == name then return entry end
        end
    end
    local polearms = card("Polearms")
    equal(polearms.state, "later"); equal(polearms.skill, "20"); equal(polearms.skillLabel, "level")
    check(Mock.plain(polearms.desc):find("from level 20", 1, true), Mock.plain(polearms.desc))
    equal(Mock.plain(polearms.right), "A Weapon Master: Woo Ping (Stormwind)", "who teaches it on your side")
    equal(card("Staves").state, "now"); equal(card("Staves").skillLabel, "cost")
    equal(Mock.plain(card("Daggers").right), "A Weapon Master: Woo Ping (Stormwind), Bixi Wobblebonk (Ironforge), Ilyenia Moonfire (Darnassus)")
    equal(Mock.plain(card("Two-Handed Maces").right), "A Weapon Master: Buliwyf Stonehand (Ironforge)")
    -- level 20: it can be trained
    Mock.state.units.player.level = 20
    Window:Render()
    equal(card("Polearms").state, "now"); equal(card("Polearms").skillLabel, "cost")
    sums = Class:Totals()
    equal(sums.all.weapon, sums.now.weapon)
    -- a Weapon Master seen to teach it wins over the table, as before
    Mock.classTrainer({ { name = "Polearms", type = "available", cost = 2500, level = 25 } }, "Some Other Master")
    Mock.leaveTrainer()
    equal(Mock.plain(card("Polearms").right), "Taught by Some Other Master")
    equal(Class:WeaponCost(ns.Data.weapons[5]), 2500)
    equal(Class:WeaponLevel(ns.Data.weapons[5]), 25, "and so does the level its window asks for")
    equal(card("Polearms").state, "later", "level 20 waits for that 25")

    -- the Horde's side
    local horde = start({ class = "ROGUE", level = 30, faction = "Horde", race = "Orc" })
    Mock.slash("show weapons")
    horde.Window:SetFilter("all")
    local function hcard(name)
        for _, entry in ipairs(horde.Window.cards) do
            if entry.text == name then return entry end
        end
    end
    equal(Mock.plain(hcard("One-Handed Axes").right), "A Weapon Master: Hanashi (Orgrimmar), Sayoc (Orgrimmar)")
    equal(Mock.plain(hcard("One-Handed Swords").right), "A Weapon Master: Archibald (Undercity)")
    equal(Mock.plain(hcard("Guns").right), "A Weapon Master: Ansekhwa (Thunder Bluff)")

    -- a Weapon Master offers a mage Polearms (the table says a mage cannot): believed, and kept
    local mage = start({ class = "MAGE", level = 30, faction = "Alliance", race = "Human" })
    check(not has(weapons(mage, "MAGE"), "Polearms"))
    Mock.classTrainer({ { name = "Polearms", type = "available", cost = 1000, level = 20 }, { name = "Staves", type = "used", cost = 1000 } }, "Woo Ping")
    Mock.leaveTrainer()
    check(has(weapons(mage, "MAGE"), "Polearms"), "the window knows better than the table")
    equal(mage.db.weaponClasses.Polearms.MAGE, true)
    equal(mage.db.weaponClasses.Staves, nil, "one the table has is not written down")
    check(not has(weapons(mage, "PRIEST"), "Polearms"), "for that class only")
    local again = start({ class = "MAGE", level = 30, faction = "Alliance", race = "Human", db = mage.db })
    check(has(weapons(again, "MAGE"), "Polearms"), "kept between sessions")
    equal(#Mock.errors, 0)
end)

scenario("what a class trainer teaches besides ranks of spells (the user, 2026-11-18, after the scan: \"Armor and Dual Wield\") - Plate Mail at 40 for a warrior and a paladin, Mail at 40 for a hunter and a shaman, Dual Wield at 20 (a rogue's at 10); the price is not known until a class trainer's window shows it", function()
    local function extras(ns, class)
        local out = {}
        for _, spell in ipairs(ns.Class.Spells(class)) do
            if spell.proficiency then out[#out + 1] = spell.name .. " " .. spell.ranks[1].level .. " #" .. spell.ranks[1].id end
        end
        return table.concat(out, ", ")
    end
    local ns = start({ class = "WARRIOR", level = 30, faction = "Horde", race = "Orc" })
    local Class, Window = ns.Class, ns.Window
    equal(extras(ns, "WARRIOR"), "Dual Wield 20 #674, Plate Mail 40 #750")
    equal(extras(ns, "PALADIN"), "Plate Mail 40 #750")
    equal(extras(ns, "HUNTER"), "Dual Wield 20 #674, Mail 40 #8737")
    equal(extras(ns, "ROGUE"), "Dual Wield 10 #674")
    equal(extras(ns, "SHAMAN"), "Mail 40 #8737", "a shaman's Dual Wield is no trainer's")
    equal(extras(ns, "PRIEST"), ""); equal(extras(ns, "MAGE"), ""); equal(extras(ns, "WARLOCK"), ""); equal(extras(ns, "DRUID"), "")

    Mock.slash("show spells")
    Window:SetFilter("all")
    local function card(name)
        for _, entry in ipairs(Window.cards) do
            if entry.text == name then return entry end
        end
    end
    local plate, dual = card("Plate Mail"), card("Dual Wield")
    equal(plate.state, "later"); equal(plate.skill, "40"); equal(plate.skillLabel, "level")
    equal(Mock.plain(plate.tags), "Armor")
    equal(Mock.plain(plate.right), "At level 40 - price not known until a class trainer's window shows it  (you are 30)")
    equal(Mock.plain(plate.desc), "Not learned - the class trainer teaches it")
    equal(dual.state, "now", "level 30 can train Dual Wield (20)"); equal(Mock.plain(dual.tags), "Weapons")
    equal(Mock.plain(dual.right), "At level 20 - price not known until a class trainer's window shows it")
    local cost, read = Class:Cost(Class.Spell("Plate Mail").ranks[1])
    equal(cost, 0); equal(read, false, "no price is claimed")
    local before = Class:Totals()
    -- opened: no "Rank 1", and a question mark where the price would be
    plate.click()
    local rows = table.concat(Mock.rows(), "\n")
    check(rows:find("level 40 | ?", 1, true), rows)
    check(not rows:find("Rank 1  level 40", 1, true), "it has no ranks: " .. rows)
    card("Plate Mail").click()

    -- the class trainer's window: its price and level win, and what it calls used is known
    Mock.classTrainer({ { name = "Plate Mail", type = "unavailable", cost = 150000, level = 40 }, { name = "Dual Wield", type = "used", cost = 4000, level = 20 } }, "Grezz Ragefist")
    Mock.leaveTrainer()
    equal(Mock.plain(card("Plate Mail").right), "At level 40 - 15g  (you are 30)")
    equal(card("Dual Wield").state, "known")
    equal(Mock.plain(card("Dual Wield").desc), "Known")
    local after = Class:Totals()
    equal(after.all.class - before.all.class, 150000, "the price counts once it is known")
    equal(after.now.class, before.now.class, "Plate Mail waits for 40; Dual Wield is known")

    -- a hunter who already wears mail: known by the spell
    local hunter = start({ class = "HUNTER", level = 45, playerSpells = { 8737 } })
    Mock.slash("show spells")
    hunter.Window:SetFilter("all")
    local mail
    for _, entry in ipairs(hunter.Window.cards) do
        if entry.text == "Mail" then mail = entry end
    end
    equal(mail.state, "known")
    equal(#Mock.errors, 0)
end)

scenario("the search box has an X that empties it (the user, 2026-11-18: \"can we also add an X to cancel/clear search on training/recipes\") - shown only while something is searched for, typed or put there by Target; a click lists everything again", function()
    local ns = start()
    Mock.pet({ name = "Raptor", level = 30, family = "Raptor", spells = {} })
    Mock.trainer(TRAINING, { total = 21, used = 5 })
    Mock.leaveTrainer()
    Mock.slash("show pet")
    local Window = ns.Window
    Window:SetFilter("all")
    local clear, search = Window.widgets.clear, Window.widgets.search
    check(clear and not clear:IsShown(), "nothing typed: no X")
    local all = table.concat(Mock.rows(), "\n")
    search:SetText("howl")
    check(has(Mock.rows(), "+ Furious Howl 1 ") and not has(Mock.rows(), "+ Bite"), table.concat(Mock.rows(), "\n"))
    check(clear:IsShown(), "typed: the X is there")
    clear:Click()
    equal(search:GetText(), "", "the box is empty")
    equal(Window.query, "")
    equal(table.concat(Mock.rows(), "\n"), all, "everything is listed again")
    check(not clear:IsShown(), "and the X is gone")
    check(Window.window:IsShown(), "the window stays open")
    -- the Target button fills the box: the X is there for that too
    local id = ns.Lookup.Beast("Night Web Spider").id
    Mock.target({ name = "Night Web Spider", level = 3, family = "Spider", guid = "Creature-0-1-2-3-" .. id .. "-0001" })
    Mock.slash("target")
    equal(search:GetText(), "Night Web Spider")
    check(clear:IsShown(), "a search the Target button made")
    clear:Click()
    equal(Window.query, ""); equal(search:GetText(), "")
    check(not clear:IsShown())
    check(has(Mock.rows(), "+ Wolf") and has(Mock.rows(), "+ Bird of Prey"), "the Beasts tab, unsearched: " .. table.concat(Mock.rows(), "\n"))
    equal(#Mock.errors, 0)
end)

scenario("a trainer's service whose rank text has not arrived is filed by its level, never as rank 1 (his saved file, 2026-11-28: Corruption 'rank 1' at level 54); what was filed wrong before is put right at login", function()
    -- what the old reader left behind: Rend's top rank saved as rank 1, rank 5 saved right; another class's too
    local db = { trainer = {
        WARRIOR = { ["Rend:1"] = { level = 60, cost = 55800, at = 1 }, ["Rend:5"] = { level = 40, cost = 19800, at = 1 },
            ["Overpower:1"] = { level = 12, cost = 900, at = 1 }, ["Hamstring:1"] = { level = 54, cost = 50400, at = 1 }, ["Hamstring:3"] = { level = 54, cost = 51000, at = 2 } },
        HUNTER = { ["Arcane Shot:1"] = { level = 60, cost = 42000, at = 1 } },
    } }
    local ns = start({ class = "WARRIOR", race = "Dwarf", faction = "Alliance", level = 30, db = db })
    local Class = ns.Class
    local rend = Class.Spell("Rend")
    equal(db.trainer.WARRIOR["Rend:1"], nil, "level 60 is not rank 1's: the entry is gone")
    equal(db.trainer.WARRIOR["Rend:7"].cost, 55800, "it was rank 7's, and rank 7 had none: moved there")
    equal(db.trainer.WARRIOR["Rend:5"].cost, 19800, "a rank filed right is left alone")
    equal(db.trainer.WARRIOR["Overpower:1"].cost, 900)
    equal(db.trainer.WARRIOR["Hamstring:1"], nil); equal(db.trainer.WARRIOR["Hamstring:3"].cost, 51000, "the rank's own entry is kept over the stray one")
    equal(db.trainer.HUNTER["Arcane Shot:1"], nil, "every class's entries are looked at"); equal(db.trainer.HUNTER["Arcane Shot:8"].cost, 42000)
    equal(Class:Level(rend.ranks[1]), 4, "rank 1 is level 4 again")
    -- the window opens before the rank texts are loaded: ranks are told apart by their levels
    Mock.classTrainer({ { name = "Rend", sub = "", type = "unavailable", cost = 37800, level = 50 },
        { name = "Rend", sub = "", type = "unavailable", cost = 55000, level = 60 },
        { name = "Rend", sub = "Rank 4", type = "available", cost = 10800, level = 30 },
        { name = "Rend", sub = "", type = "used", cost = 3600, level = 21 },     -- no rank of Rend is level 21: it cannot be told
        { name = "Disarm", sub = "", type = "unavailable", cost = 2700, level = 18 } }, "Kelv Sternhammer") -- one rank: it is that rank
    equal(db.trainer.WARRIOR["Rend:1"], nil, "no rank text is not rank 1")
    equal(db.trainer.WARRIOR["Rend:6"].cost, 37800); equal(db.trainer.WARRIOR["Rend:7"].cost, 55000)
    equal(db.trainer.WARRIOR["Rend:4"].cost, 10800, "a rank the window names is that rank")
    equal(db.trainer.WARRIOR["Disarm:1"].cost, 2700, "a spell of one rank needs no rank text")
    equal(Class.lastTrainer.read.spells, 4); equal(Class.lastTrainer.read.unranked, 1, "the one that could not be told is counted for the report")
    equal(ns.cdb.trained[772], nil, "and it is not called trained under rank 1's spell")
    Mock.leaveTrainer()
end)

scenario("the prices are Forever's, not Classic's (the audit of 2026-11-28): one price per class and level as trainers' windows showed it, a talent's ranks at the full price, a race's own spells priced apart, a grimoire at the price the client lists", function()
    local ns = start({ class = "HUNTER", race = "Orc", faction = "Horde", level = 60 })
    local Class = ns.Class
    local function cost(class, name, rank)
        for _, r in ipairs(Class.Spell(name, class).ranks) do
            if r.rank == rank then return r.cost, r.level end
        end
    end
    -- a hunter's window, to the copper: 21s at level 20, 4g 20s at 60 (Classic asked 5g; Wowhead said 4g 42s 10c)
    equal(cost("HUNTER", "Aimed Shot", 1), 2100); equal(cost("HUNTER", "Aimed Shot", 6), 42000); equal(cost("HUNTER", "Arcane Shot", 8), 42000)
    for _, spell in ipairs(Class.Spells("HUNTER")) do
        for _, r in ipairs(spell.ranks) do
            if r.level == 60 and r.cost > 0 then equal(r.cost, 42000, spell.name .. ": every level 60 rank of a hunter's costs the same") end
        end
    end
    -- a warlock's: above Classic's at every level from 20, and a talent's ranks cost what the level costs
    equal(cost("WARLOCK", "Corruption", 5), 16000, "level 44: 1g 60s (Classic: 1g 20s)")
    equal(cost("WARLOCK", "Conflagrate", 4), 21000, "a talent's rank at level 48: the level's price, not Classic's 7s")
    equal(cost("SHAMAN", "Chain Heal", 3), 27000)
    -- no window read for a priest: Wowhead's reports with their 5% taken back out; a race's own spell keeps its own price
    equal(cost("PRIEST", "Penance", 2), 13000); equal(cost("PRIEST", "Contingency Plan", 3), 27000, "a gnome priest's own spell, twice the level's price")
    -- grimoires: the client's own listed price
    local firebolt = ns.Lookup.Ability("Firebolt")
    equal(firebolt.ranks[4].price, 5000, "Grimoire of Firebolt (Rank 4): 50s, not 52s 63c"); equal(firebolt.ranks[7].price, 24000)
    for _, ability in ipairs(ns.Data.demons) do
        for _, r in ipairs(ability.ranks) do
            if r.price then check(r.price % 100 == 0, ability.name .. " " .. r.rank .. " has a round price: " .. r.price) end
        end
    end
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
    equal(report.data.abilities, 31); equal(report.known.learned.Bite[3], 3); equal(report.known.pet.name, "Ragged Scavenger")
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

scenario("the game names no realm: the character keeps the profile it has, a profile begun under the first name alone is folded into it, and the surname is never taken for a realm", function()
    -- the long-standing profile, the stray the days without a realm began, and another character
    local db = { chars = {
        ["Purr Gola - ClassicBetaPvE"] = { options = { fromOld = "old" }, place = { x = 1 } },
        ["Purr - Gola"] = { options = { fromOld = "stray", fromStray = "stray" }, place = { x = 2, y = 2 } },
        ["Stabby Gola - ClassicBetaPvE"] = { options = { other = true } },
    } }
    local ns = start({ db = db, noRealm = true })
    equal(ns.characterKey, "Purr Gola - ClassicBetaPvE")
    equal(ns.cdb, db.chars["Purr Gola - ClassicBetaPvE"])
    equal(ns.cdb.options.fromOld, "old", "the long-standing profile wins")
    equal(ns.cdb.options.fromStray, "stray", "what was set in the days without a realm fills its gaps")
    equal(ns.cdb.place.x, 1); equal(ns.cdb.place.y, 2)
    equal(db.chars["Purr - Gola"], nil, "the stray is gone")
    equal(db.chars["Stabby Gola - ClassicBetaPvE"].options.other, true, "another character's profile is left alone")
    local logged
    for _, entry in ipairs(ns.sessionLog) do
        if entry.k == "profile" then
            logged = entry.d
        end
    end
    check(logged and logged.realm == false and logged.adopted[1] == "Purr - Gola", "the report says there was no realm, and what was folded")

    -- a character begun in those days has only the stray: it becomes the profile, under first and last name
    db = { chars = { ["Purr - Gola"] = { options = { fromStray = "stray" } } } }
    ns = start({ db = db, noRealm = true })
    equal(ns.characterKey, "Purr Gola")
    equal(ns.cdb.options.fromStray, "stray"); equal(db.chars["Purr - Gola"], nil)
    -- no realm again the next day: the same profile, nothing new beside it
    ns = start({ db = db, noRealm = true })
    equal(ns.characterKey, "Purr Gola")
    equal(ns.cdb.options.fromStray, "stray")
    -- the realm is named again: the profile goes under the full key, and is still the only one
    ns = start({ db = db })
    equal(ns.characterKey, "Purr Gola - ClassicBetaPvE")
    equal(ns.cdb.options.fromStray, "stray"); equal(db.chars["Purr Gola"], nil)
    local count = 0
    for _ in pairs(db.chars) do
        count = count + 1
    end
    equal(count, 1, "one name, one profile")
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
