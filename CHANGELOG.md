# AKForeverHunterTraining

## 0.1.0 - first public release

For **World of Warcraft: Forever** (1.60.1, Interface 16001).

Every ability a hunter's pet can learn, rank by rank, with every beast that teaches it - and which ranks
you have. Beast Training shows what you own; this shows where the rest is.

- **Abilities**: 30 abilities with their families and 145 ranks (pet level, training-point cost), each
  coloured known / your pet has it / not learned / the pet trainer sells it / nobody known to teach it. A
  rank opens onto the beasts that teach it - 300 entries, lowest level first, with zone and family; a beast
  above your level says so.
- **Beasts**: a beast's name, a family, or your target - what it knows with your status beside each rank,
  and what its family can learn with the highest rank you have. 465 beasts in 19 families.
- **What you have learned** is read from Beast Training each time it is open (the client keeps no list an
  addon can ask for) and kept per character - open it once after installing. Your pet's spellbook and the
  stable's lists are read as they change.
- **The table learns**: the first time a pet is seen, what it knows is written down as what the beast knew
  when tamed, account-wide. The new Forever abilities (Web, Swipe, Pinch, Savage Rend, Dust Cloud, Tendon
  Rip, Dismember, Lava Breath, Trickster's Dance) have no known teacher yet; the first tamed pet that
  carries one will say how they come.
- The table is generated from Petopia Forever and ForeverChanges, beta data of October 2026.
- `/aht`, `/aht show beasts`, `/aht find <beast or family>`, `/aht target`, `/aht diag`.
