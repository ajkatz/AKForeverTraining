# Marketplace listing text (copy / paste)

**Name:** AKForeverHunterTraining
**Category:** Hunter (second: Companions / Pets, if offered)
**Game version:** World of Warcraft: Forever (1.60.1)
**License:** MIT
**Summary (one line):** Every pet ability, every rank, every beast that teaches it - and which ranks you have. Beast Training shows what you own; this shows where the rest is.

## Description

*Part of a small family of addons built for the WoW: Forever game mode, with one mission: minimalistic UI additions that bring out the utility Blizzard's UI does not give - minimal in nature, no Lua errors, always smooth.*

In Forever, as in Classic, your pet learns Bite 4 from a beast that knows Bite 4: tame it, let it use the ability, and Beast Training teaches it to any pet afterwards. The pet trainer sells only Growl, Cower, Great Stamina, Natural Armor and the resistances - everything else lives in some beast somewhere. **This addon is the "somewhere".**

- **Abilities:** all 30 abilities with their icons and their families as icons, 145 ranks with pet level, training-point cost and what each does ("31 to 37 damage"), each coloured - known, your pet has it, a pet of yours has it, not learned, not seen yet, the pet trainer sells it, nobody known to teach it. A rank opens onto its words and the beasts that teach it: 300 entries, lowest level first, with zone and family icon; a beast above your level says so.
- **Beasts:** type a beast or a family, or press Target with a beast targeted - what it knows with your status beside each rank, and what its family can learn with the highest rank you have. 465 beasts in 19 families.
- **A button on Beast Training** opens the window beside it (`/aht auto on` opens it by itself).
- **What you have learned** is read from Beast Training each time it is open (the client keeps no list an addon can ask for) and kept per character: open it once after installing - and once with each family of pet out, since Beast Training lists only what the pet at your side can learn. The chat's "You have learned a new ability" counts too. Your pet's spellbook and the stable are read as they change.
- **The table learns:** the first time a pet is seen, what it knows is written down as what the beast knew when tamed. The new Forever abilities (Web, Swipe, Pinch, Savage Rend, Dust Cloud, Tendon Rip, Dismember, Lava Breath, Trickster's Dance) have no known teacher yet; the first tamed pet that carries one will say how they come.
- **Built not to break things:** it only reads - nothing of Blizzard's is hooked or hidden, no timer runs, secret values are left alone - no "action blocked" popups.

### Commands

- `/aht` - the window; `/aht show beasts` opens the Beasts view
- `/aht find <beast or family>` - what it knows and what its family can learn, to chat
- `/aht target` - the Beasts view, asked about your target
- `/aht auto on|off` - the window opens beside Beast Training by itself
- `/aht diag` - a report for bug reports

Table from Petopia Forever and ForeverChanges (beta data, October 2026). Settings are saved per character.

Source and issues: https://github.com/ajkatz/AKForeverHunterTraining

## Logo and screenshots

Logo (400 x 400): `..\ForeverBranding\out\AKForeverHunterTraining\logo-400.png` (master: `logo-1024.png`).
Screenshot to take in game: the Abilities view with Bite opened onto its ranks and a rank onto its beasts.
