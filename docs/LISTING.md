# Marketplace listing text (copy / paste)

**Name:** AKForeverBeastTraining
**Category:** Hunter (second: Warlock; third: Companions / Pets, if offered)
**Game version:** World of Warcraft: Forever (1.60.1)
**License:** MIT
**Summary (one line):** Every pet and demon ability, every rank, every beast that teaches it or grimoire that sells it - and which ranks you have. Beast Training shows what you own; this shows where the rest is.

## Description

*Part of a small family of addons built for the WoW: Forever game mode, with one mission: minimalistic UI additions that bring out the utility Blizzard's UI does not give - minimal in nature, no Lua errors, always smooth.*

In Forever, as in Classic, your pet learns Bite 4 from a beast that knows Bite 4: tame it, let it use the ability, and Beast Training teaches it to any pet afterwards. The pet trainer sells only Growl, Cower, Great Stamina, Natural Armor and the resistances - everything else lives in some beast somewhere. **This addon is the "somewhere".**

- **Abilities:** all 30 abilities with their icons and their families as icons, 145 ranks with pet level, training-point cost and what each does ("31 to 37 damage"), each coloured - known, your pet has it, a pet of yours has it, not learned, not seen yet, the pet trainer sells it, nobody known to teach it. A rank opens onto its words and the beasts that teach it: 300 entries, lowest level first, with zone and family icon; a beast above your level says so.
- **Beasts:** type a beast or a family, or press Target with a beast targeted - what it knows with your status beside each rank, and what its family can learn with the highest rank you have. 465 beasts in 19 families.
- **Warlocks:** the same window holds Imp, Voidwalker, Succubus and Felhunter - 16 abilities in 61 ranks with the level each grimoire needs (rank 1 of Firebolt, Torment, Lash of Pain and Devour Magic comes with the demon). A rank is known when a demon of yours carries it, comes with the demon, is sold by the Demon Trainer - with its listed price, exact once a Demon Trainer's window has shown it - or is above your level. The Demons view lists the four and what each can learn with the highest rank you have.
- **A button on Beast Training** - and on the Demon Trainer's window - opens the window beside it (`/abt auto on` opens it by itself).
- **What you have learned** is read from Beast Training each time it is open (the client keeps no list an addon can ask for) and kept per character: open it once after installing - and once with each family of pet out, since Beast Training lists only what the pet at your side can learn. The chat's "You have learned a new ability" counts too. Your pet's spellbook and the stable are read as they change.
- **The table learns:** the first time a pet is seen, what it knows is written down as what the beast knew when tamed. The new Forever abilities (Web, Swipe, Pinch, Savage Rend, Dust Cloud, Tendon Rip, Dismember, Lava Breath, Trickster's Dance) have no known teacher yet; the first tamed pet that carries one will say how they come.
- **Built not to break things:** it only reads - nothing of Blizzard's is hooked or hidden, no timer runs, secret values are left alone - no "action blocked" popups.

### Commands

- `/abt` - the window; `/abt show beasts` opens the Beasts view (the Demons view for a warlock)
- `/abt find <beast, family or demon>` - what it knows and what its family can learn, to chat
- `/abt target` - the Beasts view, asked about your target
- `/abt auto on|off` - the window opens beside Beast Training or the Demon Trainer by itself
- `/abt diag` - a report for bug reports

Table from Petopia Forever and ForeverChanges (beta data, October 2026); the grimoires from Forever's item database. Settings are saved per character.

Source and issues: https://github.com/ajkatz/AKForeverBeastTraining

## Logo and screenshots

Logo (400 x 400): `..\ForeverBranding\out\AKForeverBeastTraining\logo-400.png` (master: `logo-1024.png`).
Screenshot to take in game: the Abilities view with Bite opened onto its ranks and a rank onto its beasts.
