# Listing text - AKForeverTraining

**Name:** AKForeverTraining
**Category:** Class (second: Hunter; third: Warlock, if offered)
**Game version:** World of Warcraft: Forever (1.60.1)
**License:** MIT
**Summary (one line):** Everything your character can train: every class spell rank by rank with its level and price, what you have and what you lack, what training costs - plus weapon skills, riding, a hunter's pet abilities and the beasts that teach them, a warlock's demon grimoires.

## Description

**Training** - for WoW: Forever.

*Part of a small family of addons built for the WoW: Forever game mode, with one mission: minimalistic UI additions that bring out the utility Blizzard's UI does not give - minimal in nature, no Lua errors, always smooth.*

A trainer's window lists what that trainer sells, to the character standing in front of it. This is the
whole of it, anywhere: every rank of every class spell of all nine classes - about 1,300 ranks - with the
level it comes at and what it costs, which you have, which you can train now, and what is still ahead.

- **A card per spell**, in the AKForeverRecipes look: green when you have it, gold when you can train it
  now, grey when it waits for a level. Click a card and it opens onto every rank with its level and price.
- **What training costs.** The first card adds it up: everything up to your level, and everything to level
  60 - by class spells, talent ranks, weapon skills, riding, and a warlock's grimoires. `/aktr cost` prints it.
- **Tooltip lines.** A spell's tooltip - and a `#showtooltip` macro's - says "Rank 8 can be trained now" or
  "Rank 8 at level 40 (2g)", and warns when a button casts a lower rank than the one you know
  (`/aktr tooltip off` takes the lines away).
- **Weapons**: the weapon skills your class can learn in Forever (a druid's Polearms and a rogue's One-Handed
  Axes among them), which you have, and the Weapon Masters of your side who teach each.
- **Riding**: Apprentice and Journeyman with their prices; a paladin's and a warlock's class mount in its place.
- **Armor and Dual Wield**: Plate Mail and Mail at 40, Dual Wield at 10 or 20, on the Spells tab with the rest.
- **A trainer's window corrects the table.** Open a class trainer, a Weapon Master or a riding trainer once:
  its prices and levels win over the built-in ones. Every class trainer gets an **All training** button that
  opens the window beside it.
- **Look at any class**: a dropdown shows another class's training, for the alt you have not rolled yet.
- **Missing / All / Known** lists and a search box, with an X that empties it.

### Hunters: the Pet and Beasts tabs

A pet learns Bite 4 from a beast that knows Bite 4: tame it, and Beast Training teaches the rank to any pet
afterwards. The pet trainer sells only a handful; everything else lives in some beast somewhere.

- **One card per rank** ("Bite 4"): its level, training points, what it does, whether it is yours, and the
  handiest beast that teaches it - ones you can tame first, ones in your zone before the rest.
- **What to tame next**: for each ability the pet at your side can learn, the best rank your level allows
  that you lack, with up to three beasts to tame for it.
- **Beasts**: type a beast or a family, or press Target with a beast targeted - what it knows and what its
  family can learn. 32 abilities, 155 ranks and 568 beasts in 19 families.
- A rank no beast is recorded for names the beasts **worth a try**; a beast you tame that knows it is its
  teacher from then on, for all your characters.
- A **Where to learn** button inside Beast Training opens the window beside it.

### Warlocks: the Demons tab

Imp, Voidwalker, Succubus and Felhunter: 16 abilities in 61 ranks, the level each grimoire needs and its
price - exact once a Demon Trainer's window has shown it - and which rank each demon of yours carries.

### Built not to break things

It only reads: nothing of Blizzard's is hooked or hidden, values the game keeps secret in a fight are left
alone - no Lua errors, no "action blocked" popups.

### Commands

- `/aktr` (or `/training`) - the window; `/aktr show spells|weapons|riding|pet|beasts` opens that tab
- `/aktr cost` - what training costs, up to your level and in all
- `/aktr class <class>` - look at another class's training
- `/aktr tooltip on|off` - the rank lines on spell tooltips
- `/aktr find <beast, family or demon>` - what it knows and what its family can learn, to chat
- `/aktr target` - the Beasts view, asked about your target
- `/aktr auto on|off` - the window opens beside a trainer by itself
- `/aktr diag` - a report for bug reports

The spell table is from Wowhead's WoW Forever trainer pages; the beasts from Petopia Forever and
ForeverChanges; the grimoires from Forever's item database. Not in it yet: a mage's teleports and portals,
abilities learned from quests, and Parry.

Source and issues: https://github.com/ajkatz/AKForeverTraining

### Community

Questions, bugs, ideas: the AK Addons Discord - https://discord.gg/cFvvvHVm4J - or the comments here.

## Logo and screenshots

Logo (400 x 400): `..\ForeverBranding\out\AKForeverTraining\logo-400.png` (master: `logo-1024.png`).
Screenshots to take in game: the Spells tab with the training card on top and one spell opened onto its
ranks; a hunter's Pet tab with "What to tame next".
