# Forever's class trainer prices, put into Spells.lua in place of the mixture it was built with.
#
#   python -I tools/prices.py            rewrite Spells.lua (run from the addon's folder)
#   python -I tools/prices.py --check    say what would change, write nothing
#
# WHY (the audit of 2026-11-28, the user: "making sure that it is actually a feature/standard of the FOREVER
# version and not just a regular classic/sod other type"). Spells.lua's prices came from Wowhead's Forever
# trainer pages. Those pages hold two kinds of number: Classic's price where nobody had reported Forever's,
# and, where somebody had, the reported price divided by 0.95 (2210 for 2100, 7894 for 7500 - the site
# takes every report for one made with a 5% discount; some are cut short: 1157 for 1100). Neither is what a
# Forever trainer asks.
#
# WHAT IS KNOWN, and from where:
#   * A Forever class trainer asks ONE price per class and level - every rank a class learns at level 40
#     costs the same, a talent's ranks included (Classic's cheap talent ranks are gone). Seen in three
#     trainer windows saved by the addon itself (a hunter's 119 services, a warlock's 140, a shaman's 96:
#     not one level with two prices once a 10% reputation discount is set aside).
#   * GAME below: those windows' prices. The hunter paid full price (its low levels equal Classic's to the
#     copper); the warlock from level 20 and the shaman paid nine tenths (their prices are 0.9 times a round
#     number at every level, and that round number is Wowhead's report times 0.95 wherever both exist).
#   * A Wowhead number of the "divided by 0.95" shape, times 0.95, is Forever's price for that class and
#     level: it agrees with GAME at all 18 class-levels that have both.
#
# WHAT THIS DOES. For every rank: its class and level's price from GAME, else from the Wowhead-shaped
# prices at that class and level when they all give the same one - for the six classes no window was read
# for, that second step is an inference from the three that were. A race's own spells (R:<race>) are
# priced apart - a priest's cost up to twice the level's price - so they are only put right by their own
# number (times 0.95) and never speak for their level; so is a Wowhead-shaped price at a level where the
# reports disagree. A free rank stays free. Everything else is left as it is - Classic's price, not
# confirmed for Forever; a class trainer's own window still corrects it in game (Class.lua).
# Running it twice changes nothing more. Not shipped to players.
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SPELLS = os.path.join(HERE, "..", "Spells.lua")

# the full (undiscounted) price a class trainer's window showed, by level - saved game data of 2026-11-28
GAME = {
    "HUNTER": {6: 100, 8: 200, 10: 400, 12: 600, 14: 1200, 16: 1500, 18: 1600, 20: 2100, 22: 7000, 24: 7200, 26: 7400, 28: 7500, 30: 7600, 32: 10000,
               34: 11000, 36: 13000, 38: 15000, 40: 16000, 42: 22000, 44: 23000, 46: 28000, 48: 29000, 50: 30000, 52: 36000, 54: 37000, 56: 38000,
               58: 39000, 60: 42000},
    "WARLOCK": {20: 2500, 22: 3800, 24: 4800, 26: 5000, 28: 6000, 30: 7000, 32: 8000, 34: 9000, 36: 10000, 38: 11000, 40: 14000, 42: 15000, 44: 16000,
                46: 20000, 48: 21000, 50: 22000, 52: 23000, 54: 24000, 56: 25000, 58: 26000, 60: 27000},
    "SHAMAN": {36: 9000, 38: 10000, 40: 12000, 42: 18000, 44: 19000, 46: 20000, 48: 21000, 50: 25000, 52: 26000, 54: 27000, 56: 28000, 58: 32000,
               60: 33000},
}


# a spell's line: { "Name", "Tab" | nil, "flags", { rank, id, level, cost, ... } },
ROW = re.compile(r'(    \{ "[^"]+", (?:"[^"]*"|nil), "([^"]*)", \{ )([\d, ]+)( \} \},)')


def step(price):
    """the steps trainer prices come in at that size"""
    if price >= 1000:
        return 100
    if price >= 100:
        return 50
    if price >= 10:
        return 5
    return 1


def reported(cost):
    """the round price a Wowhead number was made from (cost = price / 0.95, rounded or cut), or None"""
    if cost <= 0 or cost % step(cost) == 0:
        return None
    for price in (round(cost * 0.95), int(cost * 0.95) + 1, int(cost * 0.95)):
        if price > 0 and price % step(price) == 0 and cost in (round(price / 0.95), int(price / 0.95)):
            return price
    return None


def main():
    check = "--check" in sys.argv
    text = open(SPELLS, encoding="utf-8").read()
    out, klass = [], None
    # pass 1: what the Wowhead-shaped prices say, per class and level
    said = {}
    for line in text.split("\n"):
        m = re.match(r"Data\.classSpells\.(\w+) = \{", line)
        if m:
            klass = m.group(1)
        m = ROW.match(line)
        if m and klass and "R:" not in m.group(2):  # a race's own spells are priced apart (a priest's cost up to double)
            flat = [int(x) for x in m.group(3).split(",")]
            for i in range(0, len(flat), 4):
                price = reported(flat[i + 3])
                if price:
                    said.setdefault((klass, flat[i + 2]), set()).add(price)
    known = {}
    for (k, level), prices in said.items():
        if len(prices) == 1:
            known[(k, level)] = next(iter(prices))
    clashes = []
    for k, levels in GAME.items():
        for level, price in levels.items():
            if (k, level) in said and said[(k, level)] != {price}:
                clashes.append("%s level %d: the game %d, Wowhead x 0.95 %s" % (k, level, price, sorted(said[(k, level)])))
            known[(k, level)] = price
    # pass 2: rewrite
    klass = None
    stats = {}
    for line in text.split("\n"):
        m = re.match(r"Data\.classSpells\.(\w+) = \{", line)
        if m:
            klass = m.group(1)
            stats[klass] = {"ranks": 0, "known": 0, "changed": 0, "own": 0, "left": 0}
        m = ROW.match(line)
        if m and klass:
            flat = [int(x) for x in m.group(3).split(",")]
            race = "R:" in m.group(2)
            s = stats[klass]
            for i in range(0, len(flat), 4):
                level, cost = flat[i + 2], flat[i + 3]
                s["ranks"] += 1
                new = None if race or cost == 0 else known.get((klass, level))  # a free rank stays free
                if new is not None:
                    s["known"] += 1
                else:
                    new = reported(cost)
                    if new is not None:
                        s["own"] += 1
                    else:
                        new = cost
                        s["left"] += 1
                if new != cost:
                    s["changed"] += 1
                flat[i + 3] = new
            line = m.group(1) + ", ".join(str(x) for x in flat) + m.group(4)
        out.append(line)
    result = "\n".join(out)
    note = ("-- PRICES: tools/prices.py (2026-11-28) put Forever's own in - one price per class and level, as class\n"
            "-- trainers' windows showed it in game and as Wowhead's reports give it once their 5% is taken back out.\n"
            "-- A level nobody has reported yet still carries Classic's price; the trainer's window corrects it.\n")
    if "tools/prices.py" not in result:
        result = result.replace("local _, ns = ...\n", note + "local _, ns = ...\n", 1)
    for k in stats:
        s = stats[k]
        print("%-8s %3d ranks | Forever's price known for %3d | put right by its own number %2d | left as Classic's %3d | changed now %3d"
              % (k, s["ranks"], s["known"], s["own"], s["left"], s["changed"]))
    print("class-levels with a known price:", len(known), "| clashes between the game and Wowhead:", len(clashes))
    for c in clashes:
        print("   " + c)
    multi = sorted((k, level, sorted(p)) for (k, level), p in said.items() if len(p) > 1)
    for k, level, p in multi:
        print("   two reports at one level, left alone: %s level %d %s" % (k, level, p))
    if not check:
        open(SPELLS, "w", encoding="utf-8", newline="\n").write(result)
        print("Spells.lua written")


main()
