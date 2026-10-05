# AKForeverBeastTraining

## 0.1.0 - first public release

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
