# AKForeverTraining

## 0.1.2 - 2026-12-23

- **An opened pet rank lists every beast that teaches it.** The card used to stop at six and point to the
  Beasts tab for the rest, where they were not easy to find. Now the whole list is there, the handiest
  first as before: beasts you can tame now, the ones in your zone, the world's before a dungeon's. The
  same for a rank no beast is recorded for: every beast worth a try is named.

## 0.1.1 - 2026-11-29

- **The prices are Forever's.** Checked against the game itself, the built-in prices turned out to be a
  mixture: Classic's where nobody had reported Forever's, and reports made 5% too high. A Forever class
  trainer asks one price per class and level - a hunter's level 60 ranks cost 4g 20s each (not Classic's
  5g), a warlock's level 46 ranks 2g (not 1g 30s), and a talent's ranks cost what the level costs, not
  Classic's few silver. 593 of the 1,316 rank prices changed: every hunter and warlock rank from level
  20 and every shaman rank from 36 as trainers' windows showed them, the other classes where a report
  for the class and level exists. Levels nobody has reported yet still carry Classic's price until a
  trainer's window corrects them. The sums - training up to your level, and everything - move with them.
  Demon grimoires are at the price the game's own item table lists (41 were 5% high: 50s, not 52s 63c).

- **A trainer's window no longer files a rank under rank 1.** The window names a rank a moment after it
  opens; a service read before that was taken for rank 1, and its level and price written over rank 1's
  - Corruption "rank 1" at level 54. A service without a rank is now told by its level, or not written
  down until the window names it. What was filed wrong before is put right at your next login.

- **The pet catalog, read again (2026-11-28).** 604 beasts (568) with 548 rank lessons (487), the new
  zones Riverglades and Mount Hyjal among them. Seven ranks are left that no beast is recorded for (24).
  Lava Breath is gone: it was the core hound's, a family the game does not let a hunter tame.

- **No error on a name the game keeps secret.** A name the game hides from addons was compared before it
  was asked whether it may be looked at, which the game answers with an error (seen once, at a merchant).
  It is asked first now.

- **One character, one profile - a surname is no realm.** Since 2026-11-23 the game names no realm at
  login for characters it named one for the day before. The addon then took the surname for the realm and
  began a second, empty profile ("Purr - Gola" beside "Purr Gola - Realm"): everything saved for that
  character looked reset. A character is now known by its first and last name and keeps the profile it
  has, whatever the game says about the realm that day. The profile begun in between is folded into it at
  that character's next login: the long-standing one keeps its values, what was only set since fills
  the gaps. The diag report says when the game named no realm.

## 0.1.0 - 2026-11-23

For **World of Warcraft: Forever** (1.60.1, Interface 16001).

- **Weapon skills are Forever's.** A druid can learn Polearms and a rogue One-Handed Axes. Polearms wait for
  level 20: the card says so and they are left out of "what you can train now" until then. Each weapon
  names the Weapon Masters of your side who teach it (Bixi Wobblebonk in Ironforge among them). A Weapon
  Master's window still wins: its price and level, and a weapon it offers your class that the list does
  not know is added.
- **Armor and Dual Wield are on the Spells tab.** What a class trainer teaches besides ranks of spells:
  Plate Mail at 40 (warrior, paladin), Mail at 40 (hunter, shaman) and Dual Wield (a rogue at 10, a warrior
  and a hunter at 20). Their price is not published anywhere: the card says so, and nothing is counted
  for them until a class trainer's window shows the price.
- **An X in the search box** empties it and lists everything again - also a search the Target button made.
- **Macros too:** the "Rank 8 at level 40 (2g)" and lower-rank lines now show on a macro button's tooltip
  (`#showtooltip`), not only on a spell's. A macro that casts a lower rank gets the "Lower rank - you know
  Rank 4" warning by the rank its tooltip shows (the spell itself is found by its name, which is always
  the highest rank you know).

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
- **A hunter's Pet tab, one card per rank**: "Bite 4" is a card of its own - its level, what it does, its
  training points, whether it is yours, and the handiest beast that teaches it; opened, every beast. The
  ranks go by your level, in level order. What the pet at your side can learn comes first, every other
  family's under a heading of its own. A rank below one you already know is covered by it and is listed
  under All only. A card says your pet's level only when the pet is too low for that rank.
- **What to tame next**, the Pet tab's first card: for each ability your pet can learn, the best rank
  your level allows that you have not learned, with up to three beasts that teach it - ones you can tame
  before ones above your level, ones in the zone you stand in first, then the nearest to your level. The
  pet trainer's ranks and the ranks that come with later levels are named apart. Abilities whose Beast
  Training was never read are counted, not guessed.
- **A bigger table of beasts** (Petopia Forever's and ForeverChanges' pages of 2026-11-17, both lists
  together): 487 teaching entries where there were 300, 568 beasts where there were 465, two more
  abilities (Mine! for birds of prey, Sonic Blast for bats). Ranks with no beast recorded: 24, down from
  48 - Web, Swipe, Pinch, Savage Rend, Tendon Rip, Dismember, Dust Cloud, Demoralizing Screech and
  Trickster's Dance have their teachers now.
- **A rank nobody is recorded for names the beasts worth a try**: the ability's family at that rank's
  level, the handiest first - on the rank's card and on "What to tame next". A beast you tame that knows
  a rank is listed as its teacher from then on, for all your characters ("a tame of yours showed it").
- **Dungeon and raid beasts come after the world's** wherever beasts are put in order.
- **Demon cards read like the spells'**: the next rank to get, at what level, for what grimoire price,
  sorted by that level; opened, every rank with its level and price.
- **Hovering a card shows its tooltip**: the game's own for a spell, weapon skill or riding, the next
  grimoire's for a demon ability, the rank's own words, level and training points for a pet ability.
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
