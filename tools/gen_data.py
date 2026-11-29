# Writes Data.lua: every pet ability, rank by rank, with the beasts that teach each rank, and the tameable beasts.
#
# Two saved pages are read (save them first; they are not kept in the repository):
#   tools/sources/petopia_abilities.html   https://www.wow-petopia.com/forever/abilities.php
#   tools/sources/foreverchanges.html      https://foreverchanges.pro/hunter-pets
#
#   curl -L -A "Mozilla/5.0" -o tools/sources/petopia_abilities.html https://www.wow-petopia.com/forever/abilities.php
#   curl -L -A "Mozilla/5.0" -o tools/sources/foreverchanges.html https://foreverchanges.pro/hunter-pets
#   python -I tools/gen_data.py tools/sources Data.lua <date of the pages, 2026-11-17>
#   lua tests/run.lua
#
# Petopia gives the abilities, the ranks (pet level, training points, words) and, per rank, the beasts that
# teach it, each with its creature id. ForeverChanges gives the table of tameable beasts with what each
# knows. A rank's teachers are both lists together: Petopia's first, then the beasts only ForeverChanges
# names for that rank - unless Petopia has that beast under another rank of the same ability (a beast knows
# one rank; Petopia's is taken). tools/extra.json holds what neither page has (seen in game, read elsewhere).
import io
import json
import os
import re
import sys

FAMILY = {
    "bats": "Bat", "bears": "Bear", "birds of prey": "Bird of Prey", "boars": "Boar", "carrion birds": "Carrion Bird",
    "cats": "Cat", "core hounds": "Core Hound", "crabs": "Crab", "crocolisks": "Crocolisk", "foxes": "Fox",
    "gorillas": "Gorilla", "hyenas": "Hyena", "raptors": "Raptor", "scorpids": "Scorpid", "spiders": "Spider",
    "tallstriders": "Tallstrider", "turtles": "Turtle", "wind serpents": "Wind Serpent", "wolves": "Wolf",
}
SINGULAR = {name.lower(): name for name in FAMILY.values()}
SINGULAR.update({name.lower().replace(" ", "-"): name for name in FAMILY.values()})
FAMILY_ICONS = [
    ("Bat", "Ability_Hunter_Pet_Bat"), ("Bear", "Ability_Hunter_Pet_Bear"), ("Bird of Prey", "Ability_Hunter_Pet_Owl"),
    ("Boar", "Ability_Hunter_Pet_Boar"), ("Carrion Bird", "Ability_Hunter_Pet_Vulture"), ("Cat", "Ability_Hunter_Pet_Cat"),
    ("Core Hound", "Ability_Hunter_Pet_CoreHound"), ("Crab", "Ability_Hunter_Pet_Crab"), ("Crocolisk", "Ability_Hunter_Pet_Crocolisk"),
    ("Fox", "Ability_Hunter_Pet_Fox"), ("Gorilla", "Ability_Hunter_Pet_Gorilla"), ("Hyena", "Ability_Hunter_Pet_Hyena"),
    ("Raptor", "Ability_Hunter_Pet_Raptor"), ("Scorpid", "Ability_Hunter_Pet_Scorpid"), ("Spider", "Ability_Hunter_Pet_Spider"),
    ("Tallstrider", "Ability_Hunter_Pet_TallStrider"), ("Turtle", "Ability_Hunter_Pet_Turtle"),
    ("Wind Serpent", "Ability_Hunter_Pet_WindSerpent"), ("Wolf", "Ability_Hunter_Pet_Wolf"),
]


def family_name(text):
    key = text.strip().lower()
    name = FAMILY.get(key) or SINGULAR.get(key)
    if not name:
        raise SystemExit("a family this script does not know: %r" % text)
    return name


def plain(html):
    text = re.sub(r"<[^>]+>", " ", html)
    for entity, char in (("&nbsp;", " "), ("&amp;", "&"), ("&#39;", "'"), ("&#039;", "'"), ("&quot;", '"'), ("&apos;", "'"), ("&lt;", "<"), ("&gt;", ">")):
        text = text.replace(entity, char)
    return re.sub(r"\s+", " ", text).strip()


def levels(text):
    found = re.match(r"^(\d+)(?:\s*-\s*(\d+))?$", text.strip())
    if not found:
        raise SystemExit("levels this script cannot read: %r" % text)
    low = int(found.group(1))
    return low, int(found.group(2) or low)


# ---------------------------------------------------------------------------------------------------------
# Petopia: the abilities page
# ---------------------------------------------------------------------------------------------------------
def read_petopia(path):
    html = io.open(path, encoding="utf-8", errors="replace").read()
    abilities = []
    heads = list(re.finditer(r"<h3 class='guide_heading[^']*' id='([^']+)'>(.*?)</h3>", html, flags=re.S))
    for at, head in enumerate(heads):
        block = html[head.end():heads[at + 1].start() if at + 1 < len(heads) else len(html)]
        if "abilityranklist" not in block:
            continue
        name = plain(head.group(2))
        icon = re.search(r"/images/icons/([^'\"]+)\.png", head.group(2))
        desc = re.search(r"<p class='abilitymaindesc[^']*'>(.*?)</p>", block, flags=re.S)
        fams = re.search(r"<span class='ability_family_list [^']*'>(.*?)</span>", block, flags=re.S)
        fam_text = plain(fams.group(1)) if fams else ""
        every = "all families" in fam_text.lower()
        families = [] if every else sorted(family_name(part) for part in re.split(r"\s*,\s*", fam_text) if part.strip())
        ability = {
            "key": re.sub(r"[^a-z]", "", head.group(1).lower()), "name": name, "text": plain(desc.group(1)) if desc else "",
            "icon": icon.group(1) if icon else "", "all": every, "families": families, "ranks": [],
        }
        ranks = list(re.finditer(r"<li id='[^']*' class='abilityrank [^']*'>", block))
        for rat, rank_head in enumerate(ranks):
            rank_block = block[rank_head.end():ranks[rat + 1].start() if rat + 1 < len(ranks) else len(block)]
            title = re.search(r"<span class='abilityrankname[^']*'>(.*?)</span>\s*:\s*Pet Level (\d+), Cost (-?\d+) TP\.", rank_block, flags=re.S)
            if not title:
                raise SystemExit("a rank of %s this script cannot read: %r" % (name, rank_block[:200]))
            number = re.search(r"(\d+)\s*$", plain(title.group(1)))
            words_at = rank_block.find("<span class='abilityrankdesc")
            source_at = rank_block.find("<span class='abilitysourceheading")
            if source_at < 0:
                source_at = len(rank_block)
            words = plain(rank_block[words_at:source_at]) if words_at >= 0 else ""
            source = plain(re.search(r"<span class='abilitysourceheading[^']*'>(.*?)</span>", rank_block, flags=re.S).group(1)) if source_at < len(rank_block) else ""
            rank = {"rank": int(number.group(1)) if number else 1, "level": int(title.group(2)), "cost": int(title.group(3)), "text": words, "beasts": []}
            if "trainer" in source.lower():
                rank["trainer"] = True
            for npc in re.finditer(r"<li class='abilityranknpc[^']*'>\s*<a class='npclink[^']*' href='[^']*npc=(\d+)[^']*'>(.*?)</a>\s*\((.*?)\)\s*</li>", rank_block, flags=re.S):
                parts = plain(npc.group(3)).split(", ", 2)
                if len(parts) != 3:
                    raise SystemExit("a beast of %s %d this script cannot read: %r" % (name, rank["rank"], npc.group(0)))
                low, high = levels(parts[1])
                rank["beasts"].append({"name": plain(npc.group(2)), "id": int(npc.group(1)), "family": family_name(parts[0]), "min": low, "max": high, "zone": parts[2].replace("; ", ", ")})
            ability["ranks"].append(rank)
        if not every and not families:
            # no family can learn it: Lava Breath, once the core hound's - a family Petopia's Forever page
            # dropped (2026-11-28; core hounds were Season of Discovery's pets). Not Forever's: left out.
            print("left out, no family learns it:", name)
            continue
        abilities.append(ability)
    return abilities


# ---------------------------------------------------------------------------------------------------------
# ForeverChanges: the beasts, as JSON inside the page's script payload
# ---------------------------------------------------------------------------------------------------------
def read_foreverchanges(path):
    html = io.open(path, encoding="utf-8", errors="replace").read()
    chunks = []
    for found in re.finditer(r'self\.__next_f\.push\(\[1,("(?:[^"\\]|\\.)*")\]\)', html):
        try:
            chunks.append(json.loads(found.group(1)))
        except ValueError:
            pass
    payload = "".join(chunks) if chunks else html.replace('\\"', '"')
    decoder = json.JSONDecoder()
    beasts, icons = {}, {}
    for found in re.finditer(r'\{"key":"c\d+","id":\d+,"name":', payload):
        try:
            entry, _ = decoder.raw_decode(payload, found.start())
        except ValueError:
            continue
        if not isinstance(entry.get("level"), list) or not entry.get("family"):
            continue
        knows = []
        for known in entry.get("knows") or []:
            knows.append((known["name"], int(known["rank"])))
            if known.get("icon"):
                icons[known["name"]] = known["icon"]
        beasts[entry["name"]] = {
            "name": entry["name"], "id": int(entry["id"]), "family": family_name(entry["family"]), "min": int(entry["level"][0]),
            "max": int(entry["level"][1]), "zones": entry.get("zones") or "", "knows": knows, "tag": entry.get("tag"),
        }
    return beasts, icons


# ---------------------------------------------------------------------------------------------------------
# Together
# ---------------------------------------------------------------------------------------------------------
def build(abilities, beasts, icons, extra, log):
    by_name = {ability["name"]: ability for ability in abilities}
    for ability in abilities:
        if icons.get(ability["name"]):
            ability["icon"] = icons[ability["name"]]
    # where Petopia has each beast, per ability
    petopia_rank = {}
    for ability in abilities:
        for rank in ability["ranks"]:
            for beast in rank["beasts"]:
                petopia_rank[(ability["name"], beast["name"].lower())] = rank["rank"]
    # ForeverChanges' own teachers
    added = conflicts = 0
    for name in sorted(beasts):
        beast = beasts[name]
        for ability_name, number in beast["knows"]:
            ability = by_name.get(ability_name)
            rank = ability and next((r for r in ability["ranks"] if r["rank"] == number), None)
            if not rank:
                log.append("ForeverChanges: %s knows %s %d, a rank Petopia does not have" % (name, ability_name, number))
                continue
            if rank.get("trainer"):
                continue
            listed = petopia_rank.get((ability_name, name.lower()))
            if listed == number:
                continue
            if listed is not None:
                conflicts += 1
                theirs = next(r for r in ability["ranks"] if r["rank"] == listed)
                # a beast below the level of the rank Petopia gives it, at the level of ForeverChanges' rank: theirs is taken
                if theirs["level"] > beast["max"] and rank["level"] <= beast["max"]:
                    theirs["beasts"] = [b for b in theirs["beasts"] if b["name"].lower() != name.lower()]
                    log.append("two answers: %s - Petopia %s %d (level %d, the beast is %d-%d), ForeverChanges %s %d (ForeverChanges' taken)" % (
                        name, ability_name, listed, theirs["level"], beast["min"], beast["max"], ability_name, number))
                else:
                    log.append("two answers: %s - Petopia %s %d, ForeverChanges %s %d (Petopia's taken)" % (name, ability_name, listed, ability_name, number))
                    continue
            rank["beasts"].append({"name": name, "id": beast["id"], "family": beast["family"], "min": beast["min"], "max": beast["max"], "zone": beast["zones"], "from": "fc"})
            added += 1
    # what neither page has
    extras = 0
    for item in extra.get("teachers", []):
        ability = by_name[item["ability"]]
        rank = next(r for r in ability["ranks"] if r["rank"] == item["rank"])
        if not any(b["name"].lower() == item["name"].lower() for b in rank["beasts"]):
            rank["beasts"].append({"name": item["name"], "id": item.get("id"), "family": item["family"], "min": item["min"], "max": item["max"], "zone": item["zone"], "from": "extra"})
            extras += 1
    for ability in abilities:
        for rank in ability["ranks"]:
            rank["beasts"].sort(key=lambda b: (b["min"], b["max"]))  # stable: a page's own order within a level
    # the beasts only the rank lists name
    listed_only = 0
    for ability in abilities:
        for rank in ability["ranks"]:
            for beast in rank["beasts"]:
                if beast["name"] not in beasts:
                    beasts[beast["name"]] = {"name": beast["name"], "id": beast.get("id"), "family": beast["family"], "min": beast["min"], "max": beast["max"], "zones": beast["zone"], "knows": [], "tag": None}
                    listed_only += 1
    log.append("teachers added from ForeverChanges: %d; two-answer beasts: %d; from extra.json: %d; beasts only the rank lists name: %d" % (added, conflicts, extras, listed_only))
    return abilities, beasts


def quote(text):
    return '"' + str(text).replace("\\", "\\\\").replace('"', '\\"') + '"'


def write(abilities, beasts, date, out):
    lines = [
        "-- Data: every ability a hunter's pet can learn in WoW: Forever, rank by rank, and every beast that teaches",
        "-- each rank - and the tameable beasts with what they know. GENERATED by tools/gen_data.py",
        "-- from Petopia Forever (wow-petopia.com/forever/abilities.php) and ForeverChanges (foreverchanges.pro/hunter-pets),",
        "-- pages of %s. Do not edit by hand; the game itself corrects it (Known.lua learns from your tames)." % date,
        "local _, ns = ...",
        "",
        "local Data = {}",
        "ns.Data = Data",
        "",
        "-- The icon of each family, as the client's stable and pet frames draw them (Interface\\Icons\\...)",
        "Data.familyIcons = {",
    ]
    for family, icon in FAMILY_ICONS:
        lines.append("    [%s] = %s," % (quote(family), quote(icon)))
    lines += [
        "}",
        "",
        "-- { key, name, text (its own words), icon (Interface\\Icons\\<icon>), all (every family) or families, ranks = { { rank, level,",
        "--   cost (training points), text, trainer = true (the pet trainer teaches it) | unknown = true (nobody known yet) | beasts = { { name, family, min, max, zone } } } } }",
        "Data.abilities = {",
    ]
    for ability in abilities:
        lines.append("    { key = %s, name = %s, text = %s, icon = %s, all = %s, families = { %s }," % (
            quote(ability["key"]), quote(ability["name"]), quote(ability["text"]), quote(ability["icon"]),
            "true" if ability["all"] else "false", ", ".join(quote(f) for f in ability["families"])))
        lines.append("      ranks = {")
        for rank in ability["ranks"]:
            head = "        { rank = %d, level = %d, cost = %d, text = %s, " % (rank["rank"], rank["level"], rank["cost"], quote(rank["text"]))
            if rank.get("trainer"):
                lines.append(head + "trainer = true },")
            elif not rank["beasts"]:
                lines.append(head + "unknown = true },")
            else:
                lines.append(head + "beasts = {")
                for beast in rank["beasts"]:
                    lines.append("          { %s, %s, %d, %d, %s }," % (quote(beast["name"]), quote(beast["family"]), beast["min"], beast["max"], quote(beast["zone"])))
                lines.append("        } },")
        lines.append("      } },")
    lines += [
        "}",
        "",
        "-- [name] = { id (creature id), family, min, max, zones, knows = { { ability, rank } ... }, tag }",
        "Data.beasts = {",
    ]
    for name in sorted(beasts):
        beast = beasts[name]
        knows = ", ".join("{ %s, %d }" % (quote(a), r) for a, r in beast["knows"])
        line = "    [%s] = { %sfamily = %s, min = %d, max = %d, zones = %s, knows = { %s }" % (
            quote(name), ("id = %d, " % beast["id"]) if beast.get("id") else "", quote(beast["family"]), beast["min"], beast["max"], quote(beast["zones"]), knows)
        if beast.get("tag"):
            line += ", tag = %s" % quote(beast["tag"])
        lines.append(line + " },")
    lines += ["}", ""]
    io.open(out, "w", encoding="utf-8", newline="\n").write("\n".join(lines))


def main():
    if len(sys.argv) < 4:
        raise SystemExit("usage: python -I tools/gen_data.py <folder of the saved pages> <Data.lua> <date of the pages>")
    folder, out, date = sys.argv[1], sys.argv[2], sys.argv[3]
    here = os.path.dirname(os.path.abspath(__file__))
    extra_path = os.path.join(here, "extra.json")
    extra = json.load(io.open(extra_path, encoding="utf-8")) if os.path.exists(extra_path) else {}
    abilities = read_petopia(os.path.join(folder, "petopia_abilities.html"))
    beasts, icons = read_foreverchanges(os.path.join(folder, "foreverchanges.html"))
    log = []
    abilities, beasts = build(abilities, beasts, icons, extra, log)
    write(abilities, beasts, date, out)
    ranks = sum(len(a["ranks"]) for a in abilities)
    unknown = [(a["name"], r["rank"]) for a in abilities for r in a["ranks"] if not r.get("trainer") and not r["beasts"]]
    teaching = sum(len(r["beasts"]) for a in abilities for r in a["ranks"])
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    for line in log:
        print(line)
    print("%d abilities, %d ranks, %d teaching entries, %d beasts; %d ranks with nobody known:" % (len(abilities), ranks, teaching, len(beasts), len(unknown)))
    print("  " + ", ".join("%s %d" % item for item in unknown))


main()
