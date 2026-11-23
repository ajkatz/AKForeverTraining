# AKForeverTraining

For **World of Warcraft: Forever** (1.60.1, Interface 16001). Everything your character can be trained
in: every class spell rank by rank with its level and price, what you have and what you lack, what
training up to your level costs and what everything costs - class spells, talent ranks, weapon skills,
riding (and a warlock's grimoires). For a hunter, every pet ability and the beasts that teach it; for a
warlock, every demon ability and its grimoire. `/aktr` opens it.

Both sides have run in the game. `/aktr diag` saves a report of what the client answered, for bug reports.

Install: CurseForge, Wago, or the zip from the GitHub release into `Interface\AddOns\AKForeverTraining`.

## The class side

A tab per kind of training - Spells, Weapons, Riding, and Pet + Beasts (hunter) or Demons (warlock) -
each a list of cards in the AKForeverRecipes look. Missing / All / Known choose what is listed; the box
searches names, and its X empties it. The Spells tab opens with the training card: up to your level / everything, by kind.

The spell table comes from Wowhead's WoW Forever trainer pages (one Alliance and one Horde trainer per
class); what you know is asked of the client by each rank's spell id. Open a class trainer once: its
prices win over the table's and what it calls "used" is kept. Weapon skill prices are Classic's 10s and
riding is the guides' Forever price until a Weapon Master's or riding trainer's window says otherwise.
The Spells tab also has what a class trainer teaches besides ranks: Plate Mail and Mail at 40 and Dual
Wield (10 for a rogue, 20 for a warrior and a hunter) - without a price until a trainer's window shows one.
The weapon lists are Forever's: a druid learns Polearms (from level 20, like everyone) and a rogue
One-Handed Axes; each weapon names the Weapon Masters of your side who teach it, and a Weapon Master's
window that offers your class a weapon the list does not know adds it.

## The pet side (hunters, warlocks)


In Forever, as in Classic, a pet learns Bite 4 from a beast that knows Bite 4: you tame it, let it use the
ability until the yellow line says you have learned it, and from then on Beast Training teaches it to any
pet for training points. The pet trainer sells only Growl, Cower, Great Stamina, Natural Armor and the
resistances; everything else lives in some beast somewhere. This addon is the "somewhere".

For a warlock the same window holds the demons. Imp, Voidwalker, Succubus and Felhunter learn their
abilities - Firebolt, Blood Pact, Torment, Sacrifice, Lash of Pain, Seduction, Devour Magic, Spell Lock and
the rest, 16 in all - from the grimoires the Demon Trainer sells for gold, rank by rank at your level; rank 1
of Firebolt, Torment, Lash of Pain and Devour Magic comes with the demon. The addon says which rank each
demon of yours carries and what the next one costs.

**`/aktr`** opens the window; so does the **Where to learn** button that appears inside Beast Training, left
of its Filters dropdown - and at the right edge of the Demon Trainer's window for a warlock (`/aktr auto on`
opens the window beside either by itself).

- **Pet** - one card per rank ("Bite 4"): its icon, its families as icons, its level, training-point cost
  and what the rank does ("31 to 37 damage", "increased by 50"), coloured green when it is yours, gold when
  your level allows it, grey when it waits for a level. Each says where it stands: known (Beast Training
  has listed it), your pet has it (and you have not learned it yet), a pet of yours has it, not learned
  (with the handiest beast that teaches it), not seen yet, the pet trainer teaches it, nobody known to teach
  it. What the pet at your side can learn is listed first, the other families' ranks under their own
  heading. A card opens onto the ability's words and the beasts that teach the rank, with zone and family
  icon: ones you can tame first, ones in the zone you stand in before the rest, then the nearest to your
  level; beasts above your level say so (Forever does not let you tame above your level). A rank below one
  you already know is covered by it and shows under All only.
- **What to tame next** - the Pet tab's first card: for each ability your pet can learn, the best rank your
  level allows that you lack, with up to three beasts to tame for it; the pet trainer's ranks and the ranks
  that come with later levels are named apart.
- **Beasts** - type a beast's name or a family, or press **Target** with a beast targeted: what it knows,
  with your status beside each rank, and what its family can learn, with the highest rank you have of each.
  With nothing typed, the families with their icons and their own abilities. `/aktr find <beast or family>`
  prints the same to chat; `/aktr target` asks about the target.
- **Demons** (a warlock's second view) - the four demons with their icons and what each can learn, with the
  highest rank you have. In the Abilities view a demon's rank is coloured known (a demon of yours carries
  it - a demon keeps what it learned, summoned or not, and its spellbook holds only its highest rank of a
  spell, so the ranks below count as known), comes with the demon, the Demon Trainer sells it (with the
  price once a Demon Trainer's window has shown it), or above your level. A rank opens onto its grimoire's
  name, price and the Demon Trainers you have met, with their zones.

## Where the knowledge comes from

- **What you have learned**: the client keeps no list an addon can ask for; it shows one in Beast Training,
  where every rank you know is a service. The addon reads that list each time the window is open and keeps
  it per character - so **open Beast Training once** after installing; until then every rank says so.
  **Beast Training lists only what the pet at your side can learn** (measured: a raptor's list never names
  Lightning Breath), so a rank of a family you have never opened it with says "not seen yet" rather than
  "not learned" - open Beast Training with such a pet out, and it is read. The chat's "You have learned a
  new ability" line counts as well, the moment it is said.
- **Your pet**: its spellbook, read at login and whenever it changes; the stable's lists when you are at a
  stable master. A pet first seen more than a minute after the addon's first login on a character was tamed
  with the addon running: what it knows at that first sight is what the beast knew, and goes into the beast
  table, account-wide - that is how "no beast is known to teach it" ends: tame one. Pets from before the
  addon may carry what you taught them and teach the table nothing. The icons the client shows for the
  abilities (in Beast Training, in the spellbook) replace the data's from then on.
- **The table**: 32 abilities, 155 ranks, 487 teaching entries and 568 beasts in 19 families, generated
  by `tools/gen_data.py` from Petopia Forever and ForeverChanges (their pages of 2026-11-17; both lists
  of teachers together). 24 ranks still have no beast recorded anywhere - mostly the top ranks of
  Forever's new family abilities (the beta stopped at level 30). For those the card names the beasts
  worth a try: the ability's family, at that rank's level (a beast that knows an ability knows the rank
  of its own level). A beast you tame that turns out to know a rank is its teacher from then on, for all
  your characters.
- **The demons**: 16 abilities in 61 ranks with the level each grimoire needs and its listed price, from
  Forever's item database (wowhead's Forever data, October 2026: every grimoire "Unchanged" from Classic,
  sold by the 14 Demon Trainers). A Demon Trainer's window, when you open it, gives the exact price -
  reputation and all - with the trainer's name and zone, kept account-wide; until then a price wears a ~.
  What a demon knows comes from its spellbook, read at login and whenever it changes, and from the
  "learned a new spell" lines.

## Commands

| | |
|---|---|
| `/aktr` | the window; `/aktr show beasts` opens the Beasts view (the Demons view for a warlock) |
| `/aktr cost` | what training costs, up to your level and in all, printed to chat |
| `/aktr class <class>` | look at another class's training (`/aktr class` alone: your own) |
| `/aktr tooltip on\|off` | the rank lines on spell and macro tooltips (default on) |
| `/aktr find <beast, family or demon>` | what it knows and what its family can learn, printed to chat |
| `/aktr target` | the Beasts view, asked about your target |
| `/aktr auto on\|off` | the window opens beside Beast Training or the Demon Trainer by itself (default off: the button opens it) |
| `/aktr diag` | a report into the settings file, then `/reload`: what the client offers, what was read of Beast Training, the Demon Trainer, the pet and the stable, every error |

`/akforevertraining` is the long spelling and `/aht` the old one. The window is dragged by its title and keeps its place.

## How it stays out of Blizzard's way

- It only reads: the trainer services while Beast Training is open, a merchant's wares while its window is
  open (a Demon Trainer is known by its grimoires), the pet spell bank, the stable's pet lists, the target's
  name, family and GUID. Nothing of Blizzard's is hooked, re-parented or hidden; the window is ours alone,
  and the button on Beast Training or the merchant window is our own frame anchored to Blizzard's.
- Every value the client hands over is checked for secrecy before it is looked at; a service, a pet or a
  target with a secret in it is left alone.
- Nothing runs on a timer. Every entry point goes through a safe call, and every error is kept for the report.

## Tests

`lua tests/run.lua` from the addon's folder (Lua 5.4; the addon's files run in a 5.1-shaped environment).
The mock models the trainer window, a merchant's window, the pet spellbook, the stable, units with families
and GUIDs, the player's class, and secret values. The table itself is checked: ranks in order, every family
named, every teacher of a known family.
