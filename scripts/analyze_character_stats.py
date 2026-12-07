#!/usr/bin/env python3
"""
Analyze DOLCharacters base stats from SQL dumps and generate safe recompute migrations.

Base stat budget per character:
  DB_value[stat] = race_base[stat] + auto_level_gains[stat] + creation_bonus[stat]

Creation validation matches CharacterCreateRequestHandler.IsCustomPointsDistributionValid:
  above = value - race - auto  (must be >= 0)
  cost  = above + max(0, above-10) + max(0, above-15)
  sum(cost) must equal 30

Realm ability aug stats are NOT stored in DOLCharacters columns (runtime only).

Usage:
  python scripts/analyze_character_stats.py analyze path/to/dump.sql [--bard-secondary-applied]
  python scripts/analyze_character_stats.py generate-sql path/to/dump.sql -o stat_rebalance_migration.sql [--bard-secondary-applied]
  python scripts/analyze_character_stats.py verify path/to/dump.sql [--bard-secondary-applied]
  python scripts/analyze_character_stats.py simulate-verify path/to/dump.sql [--bard-secondary-applied]

1343 baseline (post bard_secondary, pre-rebalance):
  Always pass --bard-secondary-applied when using dump-opendaoc-202606201343.sql
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

STAT_NAMES = ("STR", "CON", "DEX", "QUI", "INT", "PIE", "EMP", "CHR")
STAT_COLS = {
    "CON": 2,
    "DEX": 3,
    "STR": 4,
    "QUI": 5,
    "INT": 6,
    "PIE": 7,
    "EMP": 8,
    "CHR": 9,
}

# Race ID -> base stats (from GlobalConstants.STARTING_STATS_DICT / RaceStats.cs)
RACE_BASES: dict[int, dict[str, int]] = {
    0: {s: 30 for s in STAT_NAMES},
    1: {s: 60 for s in STAT_NAMES},
    2: dict(STR=45, CON=45, DEX=60, QUI=70, INT=80, PIE=60, EMP=60, CHR=60),
    3: dict(STR=70, CON=70, DEX=50, QUI=50, INT=60, PIE=60, EMP=60, CHR=60),
    4: dict(STR=50, CON=50, DEX=80, QUI=60, INT=60, PIE=60, EMP=60, CHR=60),
    5: dict(STR=70, CON=70, DEX=50, QUI=50, INT=60, PIE=60, EMP=60, CHR=60),
    6: dict(STR=100, CON=70, DEX=35, QUI=35, INT=60, PIE=60, EMP=60, CHR=60),
    7: dict(STR=60, CON=80, DEX=50, QUI=50, INT=60, PIE=60, EMP=60, CHR=60),
    8: dict(STR=50, CON=50, DEX=70, QUI=70, INT=60, PIE=60, EMP=60, CHR=60),
    9: {s: 60 for s in STAT_NAMES},
    10: dict(STR=90, CON=60, DEX=40, QUI=40, INT=60, PIE=60, EMP=70, CHR=60),
    11: dict(STR=40, CON=40, DEX=75, QUI=75, INT=70, PIE=60, EMP=60, CHR=60),
    12: dict(STR=40, CON=40, DEX=80, QUI=80, INT=60, PIE=60, EMP=60, CHR=60),
    13: dict(STR=50, CON=60, DEX=70, QUI=50, INT=70, PIE=60, EMP=60, CHR=60),
    14: dict(STR=55, CON=45, DEX=65, QUI=75, INT=60, PIE=60, EMP=60, CHR=60),
    15: dict(STR=70, CON=60, DEX=55, QUI=45, INT=70, PIE=60, EMP=60, CHR=60),
    16: dict(STR=90, CON=70, DEX=40, QUI=40, INT=60, PIE=60, EMP=60, CHR=60),
    17: dict(STR=55, CON=55, DEX=55, QUI=60, INT=60, PIE=75, EMP=60, CHR=60),
    18: dict(STR=60, CON=80, DEX=50, QUI=50, INT=60, PIE=60, EMP=60, CHR=60),
    19: dict(STR=80, CON=70, DEX=50, QUI=40, INT=60, PIE=60, EMP=60, CHR=60),
    20: dict(STR=80, CON=70, DEX=50, QUI=40, INT=60, PIE=60, EMP=60, CHR=60),
    21: dict(STR=80, CON=70, DEX=50, QUI=40, INT=60, PIE=60, EMP=60, CHR=60),
}

CLASS_NAMES: dict[int, str] = {
    5: "Theurgist", 7: "Wizard", 8: "Sorcerer", 12: "Necromancer", 13: "Cabalist",
    27: "Spiritmaster", 29: "Runemaster", 30: "Bonedancer", 40: "Eldritch",
    41: "Enchanter", 42: "Mentalist", 6: "Cleric", 26: "Healer", 28: "Shaman",
    47: "Druid", 10: "Friar", 55: "Animist", 45: "Champion", 49: "Nightshade",
    11: "Mercenary", 31: "Berserker", 43: "Blademaster", 32: "Savage", 21: "Thane",
    48: "Bard",
}

# Old stat lines (pre-rebalance). Bard original: CHR / EMP / CON
# Alb/Hib cloth casters: INT / DEX / QUI
# Mid cloth casters (Spiritmaster, Runemaster, Bonedancer): PIE / DEX / QUI on 1343 baseline
OLD_LINES: dict[int, tuple[str, str, str]] = {
    5: ("INT", "DEX", "QUI"), 7: ("INT", "DEX", "QUI"), 8: ("INT", "DEX", "QUI"),
    12: ("INT", "DEX", "QUI"), 13: ("INT", "DEX", "QUI"), 40: ("INT", "DEX", "QUI"),
    41: ("INT", "DEX", "QUI"), 42: ("INT", "DEX", "QUI"),
    27: ("PIE", "DEX", "QUI"), 29: ("PIE", "DEX", "QUI"), 30: ("PIE", "DEX", "QUI"),
    6: ("PIE", "CON", "STR"), 26: ("PIE", "CON", "STR"), 28: ("PIE", "CON", "STR"),
    47: ("EMP", "CON", "STR"), 10: ("PIE", "CON", "STR"),
    55: ("INT", "CON", "DEX"), 45: ("STR", "INT", "DEX"), 49: ("DEX", "QUI", "STR"),
    11: ("STR", "DEX", "CON"), 31: ("STR", "DEX", "CON"), 43: ("STR", "DEX", "CON"),
    32: ("DEX", "QUI", "STR"), 21: ("STR", "PIE", "CON"), 48: ("CHR", "EMP", "CON"),
}

# New stat lines (post-rebalance code)
NEW_LINES: dict[int, tuple[str, str, str]] = {
    5: ("INT", "DEX", "CON"), 7: ("INT", "DEX", "CON"), 8: ("INT", "DEX", "CON"),
    12: ("INT", "DEX", "CON"), 13: ("INT", "DEX", "CON"), 40: ("INT", "DEX", "CON"),
    41: ("INT", "DEX", "CON"), 42: ("INT", "DEX", "CON"),
    27: ("PIE", "DEX", "CON"), 29: ("PIE", "DEX", "CON"), 30: ("PIE", "DEX", "CON"),
    6: ("PIE", "CON", "DEX"), 26: ("PIE", "CON", "DEX"), 28: ("PIE", "CON", "DEX"),
    47: ("EMP", "CON", "DEX"), 10: ("PIE", "DEX", "CON"),
    55: ("INT", "DEX", "CON"), 45: ("STR", "INT", "CON"), 49: ("DEX", "STR", "QUI"),
    11: ("STR", "CON", "DEX"), 31: ("STR", "CON", "DEX"), 43: ("STR", "CON", "DEX"),
    32: ("STR", "DEX", "QUI"), 21: ("PIE", "STR", "CON"), 48: ("CHR", "CON", "DEX"),
}


def split_sql_tuples(values_part: str) -> list[list[str]]:
    rows: list[list[str]] = []
    i, n = 0, len(values_part)
    while i < n:
        if values_part[i] != "(":
            i += 1
            continue
        i += 1
        fields: list[str] = []
        cur: list[str] = []
        in_quote = False
        while i < n:
            ch = values_part[i]
            if in_quote:
                if ch == "'" and i + 1 < n and values_part[i + 1] == "'":
                    cur.append("'")
                    i += 2
                    continue
                if ch == "'":
                    in_quote = False
                    i += 1
                    continue
                cur.append(ch)
                i += 1
                continue
            if ch == "'":
                in_quote = True
                i += 1
                continue
            if ch == ",":
                fields.append("".join(cur))
                cur = []
                i += 1
                continue
            if ch == ")":
                fields.append("".join(cur))
                rows.append(fields)
                i += 1
                break
            cur.append(ch)
            i += 1
    return rows


def load_characters(dump_path: Path) -> list[dict]:
    content = dump_path.read_text(encoding="utf-8", errors="replace")
    match = re.search(
        r"INSERT INTO `dolcharacters` VALUES (.+?);\r?\n/\*!40000",
        content,
        re.DOTALL,
    )
    if not match:
        raise SystemExit(f"No dolcharacters INSERT found in {dump_path}")

    chars = []
    for row in split_sql_tuples(match.group(1)):
        if len(row) < 30:
            continue
        stats = {name: int(row[STAT_COLS[name]]) for name in STAT_NAMES}
        chars.append({
            "name": row[23],
            "race": int(row[27]),
            "level": int(row[28]),
            "class_id": int(row[29]),
            "stats": stats,
            "con_lost": int(row[49]) if len(row) > 49 else 0,
            "used_level_cmd": int(row[111]) if len(row) > 111 else 0,
            "realm_abilities": row[77] if len(row) > 77 else "",
        })
    return chars


def race_base(race_id: int) -> dict[str, int]:
    return dict(RACE_BASES.get(race_id, RACE_BASES[1]))


def auto_gains(level: int, primary: str, secondary: str, tertiary: str) -> dict[str, int]:
    gains = {s: 0 for s in STAT_NAMES}
    if level <= 5:
        return gains
    gains[primary] += level - 5
    gains[secondary] += (level - 6) // 2 + 1
    gains[tertiary] += (level - 6) // 3 + 1
    return gains


def creation_cost(above: int) -> int:
    if above <= 0:
        return 0
    return above + max(0, above - 10) + max(0, above - 15)


def decode_creation(
    stats: dict[str, int],
    race_id: int,
    level: int,
    primary: str,
    secondary: str,
    tertiary: str,
    *,
    bard_secondary_applied: bool = False,
    class_id: int = 0,
) -> tuple[dict[str, int], dict[str, int], int, bool, list[str]]:
    """Returns (auto, creation_bonus, total_cost, valid, issues)."""
    rb = race_base(race_id)
    auto = auto_gains(level, primary, secondary, tertiary)

    if bard_secondary_applied and class_id == 48:
        auto["STR"] += auto["EMP"]
        auto["EMP"] = 0

    creation: dict[str, int] = {s: 0 for s in STAT_NAMES}
    total_cost = 0
    issues: list[str] = []

    for st in STAT_NAMES:
        above = stats[st] - rb[st] - auto[st]
        creation[st] = above
        if above < 0:
            issues.append(f"{st} below race+auto by {-above} (val={stats[st]} expected>={rb[st]+auto[st]})")
        total_cost += creation_cost(above)

    valid = total_cost == 30 and not issues
    if total_cost != 30:
        issues.append(f"creation cost {total_cost} != 30")

    return auto, creation, total_cost, valid, issues


def recompute_stats(
    race_id: int,
    level: int,
    creation: dict[str, int],
    primary: str,
    secondary: str,
    tertiary: str,
) -> dict[str, int]:
    rb = race_base(race_id)
    auto = auto_gains(level, primary, secondary, tertiary)
    return {st: rb[st] + auto[st] + creation[st] for st in STAT_NAMES}


def format_line(p: str, s: str, t: str) -> str:
    return f"{p}/{s}/{t}"


def analyze_character(ch: dict, *, bard_secondary_applied: bool) -> dict:
    cid = ch["class_id"]
    old_line = OLD_LINES.get(cid)
    new_line = NEW_LINES.get(cid)
    result = {
        "name": ch["name"],
        "class_id": cid,
        "class_name": CLASS_NAMES.get(cid, str(cid)),
        "level": ch["level"],
        "race": ch["race"],
        "migrates": new_line is not None,
        "stats": ch["stats"],
        "con_lost": ch["con_lost"],
        "used_level_cmd": ch["used_level_cmd"],
        "realm_abilities": ch["realm_abilities"],
    }

    if old_line:
        auto, creation, cost, valid, issues = decode_creation(
            ch["stats"], ch["race"], ch["level"], *old_line,
            bard_secondary_applied=bard_secondary_applied,
            class_id=cid,
        )
        result["old_line"] = format_line(*old_line)
        result["auto_old"] = auto
        result["creation"] = creation
        result["creation_cost"] = cost
        result["creation_valid"] = valid
        result["creation_issues"] = issues
    else:
        result["creation_valid"] = None

    if new_line:
        if old_line and result.get("creation_valid"):
            result["new_stats"] = recompute_stats(
                ch["race"], ch["level"], result["creation"], *new_line
            )
        elif old_line:
            result["new_stats"] = None
        else:
            result["new_stats"] = None
        result["new_line"] = format_line(*new_line)

        if result.get("new_stats"):
            _, _, new_cost, new_valid, new_issues = decode_creation(
                result["new_stats"], ch["race"], ch["level"], *new_line, class_id=cid
            )
            result["new_creation_cost"] = new_cost
            result["new_creation_valid"] = new_valid
            result["new_creation_issues"] = new_issues
    return result


def print_creation_detail(creation: dict[str, int]) -> str:
    parts = [f"+{creation[s]} {s}" for s in STAT_NAMES if creation[s] > 0]
    return ", ".join(parts) if parts else "(none)"


def cmd_analyze(chars: list[dict], bard_secondary_applied: bool) -> int:
    migration = []
    invalid = []
    skipped = []

    for ch in chars:
        r = analyze_character(ch, bard_secondary_applied=bard_secondary_applied)
        if not r["migrates"]:
            continue
        if r["level"] <= 5:
            skipped.append(r)
            continue
        migration.append(r)
        if not r.get("creation_valid"):
            invalid.append(r)

    print(f"Characters in dump: {len(chars)}")
    print(f"Migration-relevant (level > 5): {len(migration)}")
    print(f"Invalid creation decode on OLD line: {len(invalid)}")
    print(f"Skipped (level <= 5): {len(skipped)}")
    print()
    print(f"{'Name':<18} {'Class':<12} {'Lv':>3} {'Old':<14} {'Cost':>4} {'OK':>4}  Creation")
    print("-" * 90)

    for r in sorted(migration, key=lambda x: (x["class_id"], x["name"].lower())):
        ok = "yes" if r.get("creation_valid") else "NO"
        create = print_creation_detail(r.get("creation", {}))
        new_preview = ""
        if r.get("new_stats"):
            ns = r["new_stats"]
            new_preview = f" -> NEW STR={ns['STR']} CON={ns['CON']} DEX={ns['DEX']} PIE={ns['PIE']} EMP={ns['EMP']} CHR={ns['CHR']}"
        print(
            f"{r['name']:<18} {r['class_name']:<12} {r['level']:>3} "
            f"{r.get('old_line','?'):<14} {r.get('creation_cost',0):>4} {ok:>4}  {create}{new_preview}"
        )

    if invalid:
        print("\n=== MANUAL REVIEW REQUIRED ===")
        for r in invalid:
            print(f"\n{r['name']} ({r['class_name']} L{r['level']})")
            for issue in r.get("creation_issues", []):
                print(f"  - {issue}")
            if r.get("con_lost"):
                print(f"  - ConLostAtDeath={r['con_lost']} (runtime debuff only)")
            if r.get("used_level_cmd"):
                print(f"  - UsedLevelCommand=1")
            if r.get("realm_abilities"):
                print(f"  - RAs: {r['realm_abilities']}")

    return 1 if invalid else 0


def sql_escape(name: str) -> str:
    return name.replace("'", "''")


def cmd_generate_sql(chars: list[dict], output: Path, bard_secondary_applied: bool) -> int:
    updates: list[str] = []
    skipped_invalid: list[str] = []
    skipped_low: list[str] = []

    header = """-- =====================================================
-- Stat Rebalance Migration (RECOMPUTE — preserves creation bonuses)
-- =====================================================
-- Generated by scripts/analyze_character_stats.py
-- DO NOT hand-edit. Re-generate from your DB dump after any changes.
--
-- Formula per stat:
--   new_value = race_base + auto_gains(NEW class line) + creation_bonus
-- where creation_bonus is decoded from current DB using OLD class line.
--
-- PREREQUISITES:
--   1. bard_secondary_stat_migration.sql already applied (if migrating bards from EMP secondary)
--   2. Deploy rebalance CODE (class files) before running this script
--   3. Back up DOLCharacters
--   4. RUN ONCE ONLY
--   5. Players relog after deploy
-- =====================================================

"""

    for ch in chars:
        r = analyze_character(ch, bard_secondary_applied=bard_secondary_applied)
        if not r["migrates"] or r["level"] <= 5:
            if r["migrates"] and r["level"] <= 5:
                skipped_low.append(r["name"])
            continue
        if not r.get("creation_valid") or not r.get("new_stats"):
            skipped_invalid.append(
                f"{r['name']} ({r['class_name']} L{r['level']}): "
                + "; ".join(r.get("creation_issues", []))
            )
            continue

        ns = r["new_stats"]
        name = sql_escape(r["name"])
        cid = r["class_id"]
        comment = (
            f"-- {r['name']}: {r['old_line']} -> {r['new_line']} | "
            f"creation {print_creation_detail(r['creation'])}"
        )
        sql = f"""{comment}
UPDATE `DOLCharacters` SET
    `Constitution` = {ns['CON']},
    `Dexterity` = {ns['DEX']},
    `Strength` = {ns['STR']},
    `Quickness` = {ns['QUI']},
    `Intelligence` = {ns['INT']},
    `Piety` = {ns['PIE']},
    `Empathy` = {ns['EMP']},
    `Charisma` = {ns['CHR']}
WHERE `Name` = '{name}' AND `Class` = {cid};
"""
        updates.append(sql)

    footer = f"""
-- Generated {len(updates)} character UPDATE(s).
-- Skipped level <= 5: {len(skipped_low)}
-- Skipped invalid creation decode: {len(skipped_invalid)}
"""
    if skipped_invalid:
        footer += "-- INVALID (manual fix required):\n"
        for line in skipped_invalid:
            footer += f"--   {line}\n"

    output.write_text(header + "\n".join(updates) + footer, encoding="utf-8")
    print(f"Wrote {len(updates)} UPDATE(s) to {output}")
    if skipped_invalid:
        print(f"WARNING: {len(skipped_invalid)} character(s) skipped — see SQL footer comments")
        return 1
    return 0


def cmd_verify(chars: list[dict], bard_secondary_applied: bool) -> int:
    """Verify dump already reflects NEW lines (post-migration)."""
    bad = []
    checked = 0
    for ch in chars:
        cid = ch["class_id"]
        new_line = NEW_LINES.get(cid)
        if not new_line or ch["level"] <= 5:
            continue
        checked += 1
        _, _, cost, valid, issues = decode_creation(
            ch["stats"], ch["race"], ch["level"], *new_line, class_id=cid
        )
        if not valid:
            bad.append((ch["name"], CLASS_NAMES.get(cid, str(cid)), cost, issues))

    print(f"Verified {checked} migration-relevant character(s) on NEW stat lines")
    if bad:
        print(f"FAILED: {len(bad)} character(s) do not decode to 30 creation points on NEW line:")
        for name, cname, cost, issues in bad:
            print(f"  {name} ({cname}) cost={cost}: {'; '.join(issues)}")
        return 1
    print("All migration-relevant characters pass NEW-line creation validation.")
    return 0


def cmd_simulate_verify(chars: list[dict], bard_secondary_applied: bool) -> int:
    """Apply recompute migration in memory, then verify NEW-line creation decode."""
    migrated = []
    skipped = []
    for ch in chars:
        r = analyze_character(ch, bard_secondary_applied=bard_secondary_applied)
        if not r["migrates"] or r["level"] <= 5:
            continue
        if not r.get("creation_valid") or not r.get("new_stats"):
            skipped.append(r["name"])
            continue
        migrated.append({**ch, "stats": r["new_stats"]})

    print(f"Simulated migration for {len(migrated)} character(s)")
    if skipped:
        print(f"Skipped (invalid OLD-line decode): {', '.join(skipped)}")
    return cmd_verify(migrated, bard_secondary_applied)


def main() -> int:
    parser = argparse.ArgumentParser(description="Analyze and migrate DOL character base stats")
    sub = parser.add_subparsers(dest="command", required=True)

    analyze_p = sub.add_parser("analyze")
    gen_p = sub.add_parser("generate-sql")
    verify_p = sub.add_parser("verify")
    sim_p = sub.add_parser(
        "simulate-verify",
        help="Apply recompute in memory and verify NEW-line creation decode",
    )

    for p in (analyze_p, gen_p, verify_p, sim_p):
        p.add_argument("dump", type=Path, help="Path to SQL dump containing dolcharacters")
        p.add_argument(
            "--bard-secondary-applied",
            action="store_true",
            help="Bard secondary gains are on STR (after bard_secondary_stat_migration.sql)",
        )

    gen_p.add_argument("-o", "--output", type=Path, default=Path("stat_rebalance_migration.sql"))

    args = parser.parse_args()
    chars = load_characters(args.dump)
    bard = args.bard_secondary_applied

    if args.command == "analyze":
        return cmd_analyze(chars, bard)
    if args.command == "generate-sql":
        return cmd_generate_sql(chars, args.output, bard)
    if args.command == "verify":
        return cmd_verify(chars, bard)
    if args.command == "simulate-verify":
        return cmd_simulate_verify(chars, bard)
    return 1


if __name__ == "__main__":
    sys.exit(main())
