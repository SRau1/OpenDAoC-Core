#!/usr/bin/env python3
"""Spot-check key characters in a dump."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from analyze_character_stats import load_characters, decode_creation, NEW_LINES, CLASS_NAMES, STAT_NAMES

dump = Path(r"C:\Users\Stephen\Desktop\OpenDAOC\db-dumps\dump-opendaoc-202606201836.sql")
chars = {c["name"]: c for c in load_characters(dump)}

checks = [
    ("Grorken", {"CHR": 115, "CON": 83, "DEX": 90, "STR": 60, "EMP": 60}),
    ("Tagnus", {"PIE": 106, "STR": 88, "CON": 102, "DEX": 50}),
    ("Gringbold", {"PIE": 83, "DEX": 92, "CON": 55, "QUI": 70, "INT": 60}),
    ("Fiaven", {"PIE": 72, "DEX": 86, "CON": 51, "QUI": 70}),
]

for name, expected in checks:
    ch = chars.get(name)
    if not ch:
        print(f"{name}: NOT FOUND")
        continue
    stats = ch["stats"]
    line = NEW_LINES.get(ch["class_id"])
    _, _, cost, valid, issues = decode_creation(
        stats, ch["race"], ch["level"], *line, class_id=ch["class_id"]
    )
    mism = [f"{k}={stats[k]} (expected {v})" for k, v in expected.items() if stats[k] != v]
    print(f"{name} ({CLASS_NAMES.get(ch['class_id'])} L{ch['level']}) NEW line {line[0]}/{line[1]}/{line[2]}")
    print(f"  creation cost={cost} valid={valid}")
    if mism:
        print(f"  MISMATCH: {', '.join(mism)}")
    else:
        print(f"  stats OK")
    if issues:
        print(f"  issues: {issues}")
    print()
