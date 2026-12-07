-- =====================================================
-- Nightshade Magic Specialization Setup SQL Script
-- =====================================================
-- This script sets up the Nightshade Magic specialization
-- and creates spells matching ONLY the 4 poison types:
-- - Lethal Poison (DoT)
-- - Weakening Poison (strength debuff)
-- - Infectious Serum (disease debuff)
-- - Crippling Poison (snare)
-- 
-- IMPORTANT: This script is idempotent - it can be run multiple times safely
-- =====================================================

-- Step 1: Make the existing 'Nightshade Magic' specialization TRAINABLE
-- The baseline 'Nightshade Magic' spec ships with Implementation = 'DOL.GS.LiveCareerSpecialization',
-- which is hardcoded untrainable (Trainable => false) AND auto-grants its spell lines up to the
-- player's level. That is why the spec never appeared in the trainer and the new spells showed up
-- without training. Setting Implementation to NULL makes LoadSpecializations() instantiate the base
-- Specialization class (Trainable = true, level = trained level), which fixes both problems.
UPDATE `specialization` SET `Implementation` = NULL WHERE `KeyName` = 'Nightshade Magic';

-- Step 2: ClassXSpecialization Link
-- Nightshade class ID is 49. This link usually already exists (LevelAcquired = -4).
-- NOTE: classxspecialization has NO unique key on (ClassID, SpecKeyName), so INSERT IGNORE would
-- NOT dedupe - it would append a duplicate row on every run. Use an insert-if-not-exists guard so
-- this is correct whether or not the link already exists.
INSERT INTO `classxspecialization` (`ClassID`, `SpecKeyName`, `LevelAcquired`, `LastTimeRowUpdated`)
SELECT 49, 'Nightshade Magic', -4, NOW()
FROM DUAL
WHERE NOT EXISTS (
    SELECT 1 FROM `classxspecialization` WHERE `ClassID` = 49 AND `SpecKeyName` = 'Nightshade Magic'
);

-- Step 3: Create Spell Line for Nightshade Magic Spec
-- This creates a NEW spell line that uses the existing 'Nightshade Magic' specialization
-- IMPORTANT: IsBaseLine = 0 (false) means this is a SPEC LINE requiring training
-- The baseline "Nightshade" spells remain on their own baseline line and are NOT affected
-- Column order: KeyName, Name, Spec, IsBaseLine, PackageID, ClassIDHint, LastTimeRowUpdated
INSERT IGNORE INTO `spellline` (`KeyName`, `Name`, `Spec`, `IsBaseLine`, `PackageID`, `ClassIDHint`, `LastTimeRowUpdated`)
VALUES ('Nightshade Magic Spec', 'Nightshade Magic Spec', 'Nightshade Magic', 0, NULL, 49, NOW());

-- Step 4: Create Nightshade Magic spells based on ONLY the 4 poison types
-- Filter by spell name containing: "Lethal", "Weakening", "Infectious", or "Crippling"
-- We'll use SpellID = PoisonSpellID + 40000 to avoid conflicts
-- (Poisons are in the 30000 range, so new spells land at 70000+. This window was verified empty;
--  +20000 was NOT safe because 50000/50001 already exist as unrelated spells.)
-- NOTE: The spell table has Spell_ID (VARCHAR, PRIMARY KEY) as the first column
-- Spell_ID must be a non-empty string version of SpellID
-- The NOT IN guard still protects against any future collision: a colliding poison would simply be
-- skipped here, and Step 5 only links SpellIDs that exist as 'NS'-prefixed rows created here.
INSERT IGNORE INTO `spell` (
    `Spell_ID`, `SpellID`, `ClientEffect`, `Icon`, `Name`, `Description`, `Target`, `Range`,
    `Power`, `CastTime`, `Damage`, `DamageType`, `Type`, `Duration`, `Frequency`, `Pulse`, `PulsePower`,
    `Radius`, `RecastDelay`, `ResurrectHealth`, `ResurrectMana`, `Value`,
    `Concentration`, `LifeDrainReturn`, `AmnesiaChance`, `Message1`, `Message2`, `Message3`, `Message4`,
    `InstrumentRequirement`, `SpellGroup`, `EffectGroup`, `SubSpellID`,
    `MoveCast`, `Uninterruptible`, `IsPrimary`, `IsSecondary`, `AllowBolt`,
    `SharedTimerGroup`, `PackageID`, `IsFocus`, `TooltipId`, `LastTimeRowUpdated`
)
SELECT DISTINCT
    CONCAT('NS', (lxs.SpellID + 40000)) AS Spell_ID,
    (lxs.SpellID + 40000) AS SpellID,
    COALESCE(s.ClientEffect, 0) AS ClientEffect,
    COALESCE(s.Icon, 0) AS Icon,
    COALESCE(s.Name, 'Unknown') AS Name,
    COALESCE(s.Description, '') AS Description,
    'Enemy' AS Target,
    700 AS `Range`,
    CASE 
        WHEN MIN(lxs.Level) <= 10 THEN 5
        WHEN MIN(lxs.Level) <= 20 THEN 10
        WHEN MIN(lxs.Level) <= 30 THEN 15
        WHEN MIN(lxs.Level) <= 40 THEN 20
        ELSE 25
    END AS Power,
    0 AS CastTime,
    COALESCE(s.Damage, 0) AS Damage,
    COALESCE(s.DamageType, 0) AS DamageType,
    COALESCE(s.Type, '') AS Type,
    COALESCE(s.Duration, 0) AS Duration,
    COALESCE(s.Frequency, 0) AS Frequency,
    COALESCE(s.Pulse, 0) AS Pulse,
    COALESCE(s.PulsePower, 0) AS PulsePower,
    0 AS Radius,
    20 AS RecastDelay, -- 20s cooldown (DB column is seconds; multiplied by 1000 in Spell.cs) so these instant 700-range spells can't be spammed
    1 AS ResurrectHealth,
    0 AS ResurrectMana,
    COALESCE(s.Value, 0) AS Value,
    COALESCE(s.Concentration, 0) AS Concentration,
    COALESCE(s.LifeDrainReturn, 0) AS LifeDrainReturn,
    COALESCE(s.AmnesiaChance, 0) AS AmnesiaChance,
    COALESCE(s.Message1, '') AS Message1,
    COALESCE(s.Message2, '') AS Message2,
    '' AS Message3,
    '' AS Message4,
    0 AS InstrumentRequirement,
    COALESCE(s.SpellGroup, 0) AS SpellGroup,
    COALESCE(s.EffectGroup, 0) AS EffectGroup,
    COALESCE(s.SubSpellID, 0) AS SubSpellID,
    1 AS MoveCast,
    0 AS Uninterruptible,
    COALESCE(s.IsPrimary, 0) AS IsPrimary,
    COALESCE(s.IsSecondary, 0) AS IsSecondary,
    COALESCE(s.AllowBolt, 0) AS AllowBolt,
    COALESCE(s.SharedTimerGroup, 0) AS SharedTimerGroup,
    '' AS PackageID,
    0 AS IsFocus,
    COALESCE(s.TooltipId, 0) AS TooltipId,
    NOW() AS LastTimeRowUpdated
FROM `linexspell` lxs
INNER JOIN `spell` s ON lxs.SpellID = s.SpellID
WHERE lxs.LineName = 'Mundane Poisons'
  AND lxs.SpellID IS NOT NULL
  AND lxs.SpellID > 0
  AND s.SpellID IS NOT NULL
  AND s.SpellID > 0
  AND s.SpellID = lxs.SpellID
  AND lxs.Level IS NOT NULL
  AND lxs.Level > 0
  -- Filter to ONLY the 4 poison types the user specified
  AND (
    s.Name LIKE '%Lethal%' OR
    s.Name LIKE '%Weakening%' OR
    s.Name LIKE '%Infectious%' OR
    s.Name LIKE '%Crippling%'
  )
  AND (lxs.SpellID + 40000) > 0
  AND (lxs.SpellID + 40000) NOT IN (
    SELECT SpellID FROM `spell` WHERE SpellID IS NOT NULL AND SpellID > 0
  )
  AND (lxs.SpellID + 40000) IS NOT NULL
  AND CONCAT('NS', (lxs.SpellID + 40000)) IS NOT NULL
  AND CONCAT('NS', (lxs.SpellID + 40000)) != ''
  AND LENGTH(CONCAT('NS', (lxs.SpellID + 40000))) > 0
GROUP BY lxs.SpellID, s.SpellID, s.Name, s.Description, s.Icon, s.ClientEffect, s.TooltipId,
         s.Type, s.Damage, s.DamageType, s.Value, s.Duration, s.Frequency, s.Pulse, s.PulsePower,
         s.Message1, s.Message2, s.Concentration, s.LifeDrainReturn, s.AmnesiaChance,
         s.SpellGroup, s.EffectGroup, s.SubSpellID, s.SharedTimerGroup, s.IsPrimary, s.IsSecondary, s.AllowBolt;

-- Step 5: Link spells to Nightshade Magic Spec spell line
-- Link each spell to ALL levels where the corresponding poison appears
-- Only link spells that were successfully created
-- NOTE: linexspell requires LineXSpell_ID (UUID, PRIMARY KEY) as the first column
INSERT IGNORE INTO `linexspell` (`LineXSpell_ID`, `LineName`, `SpellID`, `Level`, `PackageID`, `LastTimeRowUpdated`)
SELECT DISTINCT
    UUID() AS LineXSpell_ID,
    'Nightshade Magic Spec' AS LineName,
    (lxs.SpellID + 40000) AS SpellID,
    lxs.Level AS Level,
    NULL AS PackageID,
    NOW() AS LastTimeRowUpdated
FROM `linexspell` lxs
INNER JOIN `spell` s ON lxs.SpellID = s.SpellID
WHERE lxs.LineName = 'Mundane Poisons'
  AND lxs.SpellID IS NOT NULL
  AND lxs.SpellID > 0
  AND s.SpellID IS NOT NULL
  AND s.SpellID > 0
  AND s.SpellID = lxs.SpellID
  AND lxs.Level IS NOT NULL
  AND lxs.Level > 0
  -- Filter to ONLY the 4 poison types the user specified
  AND (
    s.Name LIKE '%Lethal%' OR
    s.Name LIKE '%Weakening%' OR
    s.Name LIKE '%Infectious%' OR
    s.Name LIKE '%Crippling%'
  )
  AND (lxs.SpellID + 40000) > 0
  -- Only link spells THIS script created (Spell_ID = 'NS' + id), not unrelated spells that happen
  -- to share the numeric SpellID. This keeps linking correct even if an offset collision occurs.
  AND CONCAT('NS', (lxs.SpellID + 40000)) IN (
    SELECT `Spell_ID` FROM `spell`
  )
  AND (lxs.SpellID + 40000, lxs.Level) NOT IN (
    SELECT SpellID, Level FROM `linexspell` WHERE LineName = 'Nightshade Magic Spec'
  );

-- =====================================================
-- Summary
-- =====================================================
-- This script will:
-- 1. Skip creating the Nightshade Magic specialization (already exists as baseline)
-- 2. Link it to the Nightshade class (ID: 49) if not already linked
-- 3. Create a spell line for Nightshade Magic Spec (spec line, requires training)
-- 5. Find ONLY the 4 poison types (Lethal, Weakening, Infectious, Crippling) from the Mundane Poisons line
-- 6. Create corresponding instant-cast spells with 700 range (one per poison spell)
-- 7. Link the new spells to the Nightshade Magic Spec spell line at all relevant levels
--
-- The new spells will have:
-- - Instant cast (CastTime = 0)
-- - 700 range
-- - 20 second recast cooldown (RecastDelay = 20; column is in seconds)
-- - Same effects as the corresponding poison
-- - Standard power costs based on spell level
-- - Spell IDs = PoisonSpellID + 40000 (to avoid conflicts; e.g. 30009 -> 70009)
--
-- =====================================================
-- Verification Queries (run these to check the setup)
-- =====================================================

-- Check specialization exists
-- SELECT * FROM `specialization` WHERE `KeyName` = 'Nightshade Magic';

-- =====================================================
-- CRITICAL: After running this script, you MUST reload specializations!
-- =====================================================
-- The specialization exists in both tables, but the server must reload FIRST:
--
-- STEP 1: SERVER RELOAD (REQUIRED - do this first!)
--    - Type: /reload specs (as admin in-game)
--    - OR restart the server completely
--    This loads the specialization into SkillBase.m_specsByClass
--
-- STEP 2: PLAYER RELOAD (one of these):
--    - Relog the character (logout and login) - RECOMMENDED
--    - OR open a trainer window (calls RefreshSpecDependantSkills which reloads)
--    - OR create a NEW character (new characters will see it immediately)
--
-- IMPORTANT: The server reload (STEP 1) is REQUIRED. Without it, relogging won't help
-- because GetSpecializationCareer() reads from server memory, not the database directly.
-- =====================================================
--
-- TROUBLESHOOTING: If the specialization still doesn't appear:
-- 1. Verify it exists: SELECT * FROM `specialization` WHERE `KeyName` = 'Nightshade Magic';
-- 2. Verify class link: SELECT * FROM `classxspecialization` WHERE `ClassID` = 49 AND `SpecKeyName` = 'Nightshade Magic';
-- 3. Check server logs for errors when loading specializations
-- 4. Make sure you typed /reload specs (not /reload spec)

-- Check class link exists
-- SELECT * FROM `classxspecialization` WHERE `ClassID` = 49 AND `SpecKeyName` = 'Nightshade Magic';

-- Check spell line exists and is NOT baseline
-- SELECT * FROM `spellline` WHERE `KeyName` = 'Nightshade Magic Spec';
-- Should show IsBaseLine = 0

-- Check how many spells were created (should only be the 4 poison types)
-- SELECT COUNT(*) as SpellCount FROM `spell` WHERE `Spell_ID` LIKE 'NS%';

-- List all Nightshade Magic Spec spells with their levels and names
-- SELECT lxs.Level, s.SpellID, s.Name, s.Damage, s.Type 
-- FROM `linexspell` lxs
-- INNER JOIN `spell` s ON lxs.SpellID = s.SpellID
-- WHERE lxs.LineName = 'Nightshade Magic Spec'
-- ORDER BY lxs.Level, s.Name;

-- =====================================================
-- DIAGNOSTIC QUERIES - Run these to verify setup
-- =====================================================

-- 1. Check if specialization exists in specialization table (MUST return 1 row)
-- SELECT * FROM `specialization` WHERE `KeyName` = 'Nightshade Magic';
-- If this returns 0 rows, GetSpecialization() will return null and the spec will be silently skipped!

-- 2. Check if specialization is linked to class (should return 1 row)
-- SELECT * FROM `classxspecialization` WHERE `ClassID` = 49 AND `SpecKeyName` = 'Nightshade Magic';
-- If this returns 0 rows, the specialization won't appear as trainable!
-- Step 2 above adds it only if missing (classxspecialization has no unique key, so plain INSERT IGNORE would duplicate).

-- 3. Verify KeyName matches exactly (case-sensitive!)
-- SELECT s.KeyName as SpecTable, c.SpecKeyName as ClassXTable 
-- FROM `specialization` s
-- CROSS JOIN `classxspecialization` c
-- WHERE s.KeyName = 'Nightshade Magic' AND c.ClassID = 49 AND c.SpecKeyName = 'Nightshade Magic';
-- Both values should be exactly 'Nightshade Magic' (case-sensitive match required)

-- 2. Check spell line exists and is NOT baseline (IsBaseLine should be 0)
-- SELECT `KeyName`, `Name`, `Spec`, `IsBaseLine`, `ClassIDHint` FROM `spellline` WHERE `KeyName` = 'Nightshade Magic Spec';
-- If IsBaseLine = 1, that's the problem! It should be 0.

-- 3. Check for any baseline Nightshade lines that might be interfering
-- SELECT `KeyName`, `Name`, `Spec`, `IsBaseLine` FROM `spellline` WHERE `Spec` = 'Nightshade Magic';
-- Should only see 'Nightshade Magic Spec' with IsBaseLine = 0

-- 4. Count spells created (should only be the 4 poison types)
-- SELECT COUNT(*) as SpellCount FROM `spell` WHERE `Spell_ID` LIKE 'NS%';

-- 5. Verify spells are linked to the spec line, not baseline
-- SELECT lxs.LineName, sl.IsBaseLine, COUNT(*) as SpellCount
-- FROM `linexspell` lxs
-- INNER JOIN `spellline` sl ON lxs.LineName = sl.KeyName
-- WHERE lxs.LineName = 'Nightshade Magic Spec'
-- GROUP BY lxs.LineName, sl.IsBaseLine;
-- IsBaseLine should be 0, not 1
