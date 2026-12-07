#!/usr/bin/env python3
"""Debug why flagged characters fail creation decode."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from analyze_character_stats import (
    load_characters,
    decode_creation,
    race_base,
    auto_gains,
    OLD_LINES,
    CLASS_NAMES,
    STAT_NAMES,
)

dump = Path(r"C:\Users\Stephen\Desktop\OpenDAOC\db-dumps\dump-opendaoc-202606201343.sql")
chars = {c["name"]: c for c in load_characters(dump)}

for name in ["Fiaven", "Gringbold", "Gringdancer"]:
    ch = chars[name]
    cid = ch["class_id"]
    line = OLD_LINES[cid]
    rb = race_base(ch["race"])
    auto = auto_gains(ch["level"], *line)
    stats = ch["stats"]
    print("=" * 60)
    print(f"{name} | {CLASS_NAMES[cid]} L{ch['level']} race={ch['race']}")
    print(f"Line: {line[0]}/{line[1]}/{line[2]}")
    print(f"UsedLevelCommand={ch['used_level_cmd']} ConLostAtDeath={ch['con_lost']}")
    print(f"RAs: {ch['realm_abilities'] or '(none)'}")
    print()
    print("Stat   DB    Race  Auto  Race+Auto  Above  Cost")
    total_cost = 0
    for st in STAT_NAMES:
        above = stats[st] - rb[st] - auto[st]
        cost = above + max(0, above - 10) + max(0, above - 15) if above > 0 else 0
        total_cost += cost
        flag = " *** BELOW" if above < 0 else ""
        print(
            f"{st:4} {stats[st]:4}  {rb[st]:4}  {auto[st]:4}  "
            f"{rb[st]+auto[st]:4}      {above:+4}  {cost:4}{flag}"
        )
    print(f"Total creation cost: {total_cost}")
    _, _, _, _, issues = decode_creation(stats, ch["race"], ch["level"], *line, class_id=cid)
    print("Issues:", issues)
    print()
