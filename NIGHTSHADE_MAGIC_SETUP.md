# Nightshade Magic Specialization Setup Guide

This guide explains how to create a new **trainable** specialization from scratch and give it a
spell line, using "Nightshade Magic" for the Nightshade class (ClassID 49) as the worked example.
The spells in the line mirror the Nightshade's poisons as instant-cast, 700-range spells.

## What makes a spec trainable

A specialization's row in the `specialization` table has an `Implementation` column:

- Leave it `NULL`/empty -> the server uses the base `Specialization` class, which is **trainable**
  and reports the player's trained level.
- Set it to a career type such as `DOL.GS.LiveCareerSpecialization` -> the spec is **not** trainable
  (it never shows in the trainer) and its spell lines are auto-granted up to the character's level.

For a trainable spec, keep `Implementation` empty.

## Step 1: Create the specialization

```sql
INSERT INTO `specialization` (`Specialization_ID`, `KeyName`, `Name`, `Icon`, `Description`, `Implementation`, `LastTimeRowUpdated`)
VALUES ('', 'Nightshade Magic', 'Nightshade Magic', 0, 'The art of channeling poison effects through magical means.', NULL, NOW());
```

Notes:
- `KeyName` must be unique (`U_Specialization_KeyName`). It is the identifier the rest of the setup references.
- `SpecializationID` is auto-increment, so it is omitted. `Specialization_ID` is a separate varchar column that defaults to `''`.
- `Implementation = NULL` makes it trainable.
- `Icon = 0` is fine; set a real icon ID if you want one.

## Step 2: Link the spec to the class

```sql
INSERT INTO `classxspecialization` (`ClassID`, `SpecKeyName`, `LevelAcquired`, `LastTimeRowUpdated`)
VALUES (49, 'Nightshade Magic', 1, NOW());
```

- `ClassID = 49` is the Nightshade.
- `SpecKeyName` must match the spec's `KeyName` exactly (case-sensitive).
- `LevelAcquired` is the level the spec becomes available (1 = from the start).

## Step 3: Create the spell line

```sql
INSERT INTO `spellline` (`KeyName`, `Name`, `Spec`, `IsBaseLine`, `PackageID`, `ClassIDHint`, `LastTimeRowUpdated`)
VALUES ('Nightshade Magic Spec', 'Nightshade Magic Spec', 'Nightshade Magic', 0, NULL, 49, NOW());
```

- `KeyName` must be unique in `spellline`. Use a name that is not already taken - in particular it
  must differ from any existing baseline line. (The class's baseline magic line already uses some
  names, so a distinct `Nightshade Magic Spec` avoids a `U_SpellLine_KeyName` collision.)
- `Spec = 'Nightshade Magic'` ties the line to the specialization.
- `IsBaseLine = 0` makes it a specialization line: its spells unlock only as the spec is trained.
  (`IsBaseLine = 1` would auto-grant by character level instead.)
- `ClassIDHint = 49` scopes the line to the Nightshade.

## Step 4: Create the spells

Create one spell per poison you want to mirror. Copying directly from the source poison keeps the
effect identical; only `CastTime`, `Range`, `Power`, and the IDs change.

Key columns in the `spell` table:
- `Spell_ID` - **varchar PRIMARY KEY**, must be unique and non-empty (e.g. `'NS50009'`).
- `SpellID` - **int UNIQUE KEY**, must be unique (e.g. source `+ 20000`).
- `CastTime = 0` (instant), `Range = 700`.
- `ResurrectHealth` / `ResurrectMana` are the resurrection columns (not `ResHealth`/`ResMana`).

Example - copy "Lethal Poison" (source `SpellID` 30009) into a new instant-cast spell, into
`SpellID` 50009 / `Spell_ID` `'NS50009'`:

```sql
INSERT INTO `spell` (
    `Spell_ID`, `SpellID`, `ClientEffect`, `Icon`, `Name`, `Description`, `Target`, `Range`,
    `Power`, `CastTime`, `Damage`, `DamageType`, `Type`, `Duration`, `Frequency`, `Pulse`, `PulsePower`,
    `Radius`, `RecastDelay`, `ResurrectHealth`, `ResurrectMana`, `Value`,
    `Concentration`, `LifeDrainReturn`, `AmnesiaChance`, `Message1`, `Message2`, `Message3`, `Message4`,
    `InstrumentRequirement`, `SpellGroup`, `EffectGroup`, `SubSpellID`,
    `MoveCast`, `Uninterruptible`, `IsPrimary`, `IsSecondary`, `AllowBolt`,
    `SharedTimerGroup`, `PackageID`, `IsFocus`, `TooltipId`, `LastTimeRowUpdated`
)
SELECT
    'NS50009', 50009, s.ClientEffect, s.Icon, s.Name, s.Description, 'Enemy', 700,
    10, 0, s.Damage, s.DamageType, s.Type, s.Duration, s.Frequency, s.Pulse, s.PulsePower,
    0, 0, 1, 0, s.Value,
    s.Concentration, s.LifeDrainReturn, s.AmnesiaChance, s.Message1, s.Message2, '', '',
    0, s.SpellGroup, s.EffectGroup, s.SubSpellID,
    1, 0, s.IsPrimary, s.IsSecondary, s.AllowBolt,
    s.SharedTimerGroup, '', 0, s.TooltipId, NOW()
FROM `spell` s
WHERE s.SpellID = 30009;
```

Repeat for each poison family you want (e.g. Lethal Poison, Weakening Poison, Infectious Serum,
Crippling Poison), choosing a `Power` appropriate to the spell's level.

## Step 5: Link the spells to the line

```sql
INSERT INTO `linexspell` (`LineXSpell_ID`, `LineName`, `SpellID`, `Level`, `PackageID`, `LastTimeRowUpdated`)
VALUES (UUID(), 'Nightshade Magic Spec', 50009, 10, NULL, NOW());
```

- `LineXSpell_ID` is the PRIMARY KEY; generate one with `UUID()`.
- `LineName` must match the spell line `KeyName` from Step 3 exactly.
- `Level` is the spec level at which the spell unlocks (match the source poison's level).

## Applying the changes

1. Run the SQL above against the database.
2. Reload the server data. Either:
   - **Restart the server** (simplest), or
   - As admin in-game: `/reload spells` (loads the new spells and spell line) then `/reload specs`
     (rebuilds the spec -> spell line mapping). Valid subcommands: `/reload mob|object|specs|spells|teleports`.
3. Relog the character so it reloads its class specializations.

## Verifying

- The spec appears as trainable in the trainer window.
- Spells appear in the spellbook only as points are spent in the spec (not auto-granted to character level).
- Casting scales correctly (see below).

## Code behavior

For the Nightshade example, `SpellHandler` already scales these spells with the specialization,
keyed on `m_spellLine.Spec == Specs.Nightshade_Magic`:

- Damage base (`CalculateDamageBase`, `case eCharacterClass.Nightshade`): `spec = GetModifiedSpecLevel(m_spellLine.Spec)`.
- Variance (`CalculateDamageVariance`, `case GlobalSpellsLines.Nightshade`): `min = CalculateLowerVarianceBound(GetModifiedSpecLevel(m_spellLine.Spec), target.Level)`.

Any spell line whose `Spec` is `Nightshade Magic` therefore scales its damage and variance with the
trained spec level, the same way other casters do. A line that lands in the `default` variance
branch (any normal spec line) also gets spec-based variance automatically. `Mob_Spells` keeps a
fixed `0.6` because it has a different `Spec`.

If you create a spec for a different class/name, no special handling exists for it; it will use the
generic spec-based variance via the `default` branch, and damage will use that class's branch in
`CalculateDamageBase`.

## Troubleshooting

- **`Duplicate entry '...' for key 'U_Specialization_KeyName'`:** a spec with this `KeyName` already
  exists in your database - pick a different `KeyName`, or if the existing one is a non-trainable
  career spec (`Implementation = 'DOL.GS.LiveCareerSpecialization'`), convert it to trainable by
  setting its `Implementation` to `NULL` instead of inserting a new row.
- **`Duplicate entry '...' for key 'U_SpellLine_KeyName'`:** choose a different `spellline.KeyName`.
- **`Duplicate entry '' for key 'PRIMARY'` (spell):** `Spell_ID` (varchar PK) must be unique and non-empty.
- **Spec not in trainer:** confirm `Implementation` is NULL/empty, the server reloaded specs, and you relogged.
- **Spells appear without training:** the spec is still a career type - fix its `Implementation`.
- **Spells don't appear when training:** verify the `linexspell` rows use the exact `LineName` and the line's `IsBaseLine = 0`.
