# AKForeverTraining

## 0.1.0 - unreleased (was AKForeverBeastTraining)

For **World of Warcraft: Forever** (1.60.1, Interface 16001).

- **Macros too:** the "Rank 8 at level 40 (2g)" and lower-rank lines now show on a macro button's tooltip
  (`#showtooltip`), not only on a spell's.

Everything your character can be trained in, in the AKForeverRecipes look: a card per thing, green when
you have it, gold when you can train it now, grey when it waits for a level; a card opens onto every rank.

- **Spells**: every class trainer spell of all nine classes, rank by rank, with the level and the price
  (Wowhead's WoW Forever trainer pages, read 2026-11-12: about 1,300 ranks) - what you have (asked of the
  client by spell id; a higher rank covers the ones below), the next rank and when, each rank's level and
  price. Talents' ranks are tagged and count once you have the talent; Forever's racial priest spells are
  shown to their race only; New / Changed in Forever are tagged.
- **The training card** on top: what training everything up to your level costs and what everything to
  level 60 costs, by class spells, talent ranks, weapon skills, riding and (a warlock's) demon grimoires.
  `/aktr cost` prints it.
- **Weapons**: the weapon skills your class can learn, which you have, the price (Classic's 10s until a
  Weapon Master's window says otherwise) and which Weapon Master teaches it.
- **Riding**: Apprentice (level 40) and Journeyman (60), with the guides' Forever prices (100g, 1000g).
- **A trainer's window corrects the table**: a class trainer's, Weapon Master's or riding trainer's
  prices and levels win over the built-in ones, and what it calls "used" is known for good. Every class
  trainer gets an "All training" button that opens the window beside it.
- **Pet** (hunters) and **Beasts**, **Demons** (warlocks): the old AKForeverBeastTraining, now as cards -
  every pet ability by rank with training points, what each does and the beasts that teach it; every beast
  and family; a warlock's demon abilities with their grimoires and prices.
- **Pet and demon cards read like the spells'**: the next rank to get, at what (pet) level, for how many
  training points or what grimoire price, sorted by that level; opened, every rank with its level and cost.
- **Hovering a card shows its tooltip**: the game's own for a spell, weapon skill or riding, the next
  grimoire's for a demon ability, the ability's words and next rank for a pet ability.
- **Paladins and warlocks**: each riding card names the class mount from the class trainer that gives the
  same skill (Warhorse / Charger, Felsteed / Dreadsteed); once the trainer's window shows its price, the
  training card counts that instead of the riding trainer's.
- **Any class's training, from any character**: the class dropdown (bottom right) lists the nine classes,
  yours marked; `/aktr class <class>` does the same. Another class's ranks
  are none of yours, every race's spells are listed, its tabs (Pet, Beasts, Demons) come with it, and
  prices a trainer showed any of your characters of that class still count.
- **Money with the coin icons**: 16 and the silver coin, as the game shows it, instead of "16s".
- **Spell tooltips** (spellbook, action bars) get a line when a higher rank can be trained: "Rank 3 can
  be trained now (60s)", or "Rank 5 at level 40 (2g 20s)" - and a lower rank than you know says so
  ("Lower rank - you know Rank 4"), so an old action bar button is no accidental downrank. `/aktr tooltip off`
  turns them off.
- `/aktr` (also `/training`, `/abt`, `/aht`, `/akforevertraining`).

## 0.0.x - AKForeverBeastTraining (never released)

### (the BeastTraining notes)

For **World of Warcraft: Forever** (1.60.1, Interface 16001).

Every ability a hunter's pet - or a warlock's demon - can learn, rank by rank, with every beast that
teaches it or every grimoire that sells it, and which ranks you have. Beast Training shows what you own;
this shows where the rest is.

- **Abilities**: 30 abilities with their icons and their families as icons, 145 ranks with pet level,
  training-point cost and what each does ("31 to 37 damage"), each coloured known / your pet has it / a pet
  of yours has it / not learned / not seen yet / the pet trainer sells it / nobody known to teach it. An
  ability opens onto its words; a rank onto its full text and the beasts that teach it - 300 entries,
  lowest level first, with zone and family icon; a beast above your level says so.
- **Beasts**: a beast's name, a family, or your target - what it knows with your status beside each rank,
  and what its family can learn with the highest rank you have. 465 beasts in 19 families.
- **Warlocks**: the same window holds Imp, Voidwalker, Succubus and Felhunter - 16 abilities in 61 ranks,
  with the level each grimoire needs; rank 1 of Firebolt, Torment, Lash of Pain and Devour Magic comes with
  the demon. A rank is known when a demon of yours carries it (a demon keeps what it learned; its spellbook
  holds only the highest rank, so the ranks below count), comes with the demon, is sold by the Demon Trainer
  (with its listed price from Forever's item database, exact once a Demon Trainer's window has shown it) or
  is above your level. The Demons view lists the four and what each can learn with the highest rank you have.
- **A button on Beast Training** - and on the Demon Trainer's window for a warlock - opens the window
  beside it; `/abt auto on` opens it by itself.
- **What you have learned** is read from Beast Training each time it is open (the client keeps no list an
  addon can ask for) and kept per character - open it once after installing. Beast Training lists only
  what the pet at your side can learn, so a rank of a family you have never opened it with says "not seen
  yet". The chat's "You have learned a new ability" line counts too. Your pet's spellbook and the stable's
  lists are read as they change; the icons the client shows replace the data's.
- **The table learns**: a pet first seen more than a minute after the addon's first login was tamed with
  it running, and what it knows is written down as what the beast knew, account-wide. The new Forever
  abilities (Web, Swipe, Pinch, Savage Rend, Dust Cloud, Tendon Rip, Dismember, Lava Breath, Trickster's
  Dance) have no known teacher yet; the first tamed pet that carries one will say how they come.
- The table is generated from Petopia Forever and ForeverChanges, beta data of October 2026.
- `/abt`, `/abt show beasts`, `/abt find <beast, family or demon>`, `/abt target`, `/abt auto on|off`,
  `/abt diag`; `/aht` still works.
