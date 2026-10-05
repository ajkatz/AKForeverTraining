# AKForeverHunterTraining

For **World of Warcraft: Forever** (1.60.1, Interface 16001). Every ability a hunter's pet can learn,
rank by rank, with every beast that teaches it - and which ranks you have. Beast Training shows what you
own; this shows where the rest is.

Status: **v0.1.0 (2026-10-04)** - the table is built from the beta's data; what the client answers
(Beast Training's service list, the pet's spellbook, the stable's lists) is modelled on the client's own
UI code and not yet seen in the game. `/aht diag` after the first visit to Beast Training says what came back.

Install: CurseForge, Wago, or the zip from the GitHub release into `Interface\AddOns\AKForeverHunterTraining`.

## What it does

In Forever, as in Classic, a pet learns Bite 4 from a beast that knows Bite 4: you tame it, let it use the
ability until the yellow line says you have learned it, and from then on Beast Training teaches it to any
pet for training points. The pet trainer sells only Growl, Cower, Great Stamina, Natural Armor and the
resistances; everything else lives in some beast somewhere. This addon is the "somewhere".

**`/aht`** opens the window.

- **Abilities** - every ability, its families, and its ranks with pet level and training-point cost, each
  coloured: known (Beast Training has listed it), your pet has it (and you have not learned it yet), not
  learned, the pet trainer sells it, nobody known to teach it. A rank opens onto the beasts that teach it,
  lowest level first, with zone and family; beasts above your level say so (Forever does not let you tame
  above your level). A beast's row jumps to the Beasts view.
- **Beasts** - type a beast's name or a family, or press **Target** with a beast targeted: what it knows,
  with your status beside each rank, and what its family can learn, with the highest rank you have of each.
  With nothing typed, the families and their own abilities. `/aht find <beast or family>` prints the same
  to chat; `/aht target` asks about the target.

## Where the knowledge comes from

- **What you have learned**: the client keeps no list an addon can ask for; it shows one in Beast Training,
  where every rank you know is a service. The addon reads that list each time the window is open and keeps
  it per character - so **open Beast Training once** after installing; until then every rank says so.
- **Your pet**: its spellbook, read at login and whenever it changes; the stable's lists when you are at a
  stable master. The first time a pet is seen on a character, what it knows is taken for what the beast
  knew when tamed and written to the beast table, account-wide - that is how "no beast is known to teach
  it" ends: tame one.
- **The table**: 30 abilities, 145 ranks, 300 teaching entries and 465 beasts in 19 families, generated
  from Petopia Forever and ForeverChanges (beta data of October 2026). The new Forever abilities - Web,
  Swipe, Pinch, Savage Rend, Dust Cloud, Tendon Rip, Dismember, Lava Breath, Trickster's Dance - have no
  known teacher yet and cost no points; the first tamed pet that carries one will say how they come.

## Commands

| | |
|---|---|
| `/aht` | the window; `/aht show beasts` opens the Beasts view |
| `/aht find <beast or family>` | what it knows and what its family can learn, printed to chat |
| `/aht target` | the Beasts view, asked about your target |
| `/aht diag` | a report into the settings file, then `/reload`: what the client offers, what was read of Beast Training, the pet and the stable, every error |

`/akforeverhuntertraining` is the long spelling. The window is dragged by its title and keeps its place.

## How it stays out of Blizzard's way

- It only reads: the trainer services while Beast Training is open, the pet spell bank, the stable's pet
  lists, the target's name, family and GUID. Nothing of Blizzard's is hooked, re-parented or hidden; the
  window is ours alone.
- Every value the client hands over is checked for secrecy before it is looked at; a service, a pet or a
  target with a secret in it is left alone.
- Nothing runs on a timer. Every entry point goes through a safe call, and every error is kept for the report.

## Tests

`lua tests/run.lua` from the addon's folder (Lua 5.4; the addon's files run in a 5.1-shaped environment).
The mock models the trainer window, the pet spellbook, the stable, units with families and GUIDs, and
secret values. The table itself is checked: ranks in order, every family named, every teacher of a known family.
