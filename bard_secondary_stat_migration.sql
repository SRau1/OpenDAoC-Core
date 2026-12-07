-- =====================================================
-- Bard Secondary Stat Migration (Empathy -> Strength)
-- =====================================================
-- SUPERSEDED for new deploys: use bard_stat_migration.sql instead, which
-- moves bards directly to CHR/CON/DEX. Only run this script if you are on
-- an intermediate deploy that still uses CHR/STR/CON before bard_stat_migration.
--
-- Code change: ClassBard m_secondaryStat is now STR instead of EMP.
--
-- Existing bards received +1 Empathy every 2 levels from level 6 (old secondary).
-- This script moves those automatic level-up points from Empathy to Strength.
--
-- Does NOT touch:
--   - Race base stats or creation bonus points (only the secondary level-up gains)
--   - Primary (Charisma) or tertiary (Constitution) level-up gains
--
-- Class ID: Bard = 48
-- Secondary gains at level L (L > 5): FLOOR((L - 6) / 2) + 1
--
-- IMPORTANT:
--   1. Back up DOLCharacters before running.
--   2. RUN THIS SCRIPT ONLY ONCE. Re-running will move the same points again.
--   3. Bards must relog after the server code change + this script.
--
-- 1343 BASELINE: Already applied on dump-opendaoc-202606201343.sql — do NOT re-run.
-- Proceed directly to stat_rebalance_migration.sql for the full rebalance.
-- =====================================================

-- Preview affected characters (run before applying)
-- SELECT
--     `Name`,
--     `Level`,
--     `Race`,
--     `Strength`,
--     `Empathy`,
--     CASE
--         WHEN `Level` <= 5 THEN 0
--         ELSE FLOOR((`Level` - 6) / 2) + 1
--     END AS `SecondaryGainsToMove`
-- FROM `DOLCharacters`
-- WHERE `Class` = 48
--   AND `Level` > 5
-- ORDER BY `Level` DESC, `Name`;

UPDATE `DOLCharacters` AS c
SET
    c.`Strength` = c.`Strength` + CASE
        WHEN c.`Level` <= 5 THEN 0
        ELSE FLOOR((c.`Level` - 6) / 2) + 1
    END,
    c.`Empathy` = GREATEST(
        CASE c.`Race`
            WHEN 10 THEN 70  -- Firbolg
            ELSE 60          -- Celt and any unexpected race
        END,
        c.`Empathy` - CASE
            WHEN c.`Level` <= 5 THEN 0
            ELSE FLOOR((c.`Level` - 6) / 2) + 1
        END
    )
WHERE c.`Class` = 48
  AND c.`Level` > 5;

-- Verification (run after applying)
-- SELECT
--     `Name`,
--     `Level`,
--     `Race`,
--     `Strength`,
--     `Empathy`,
--     CASE
--         WHEN `Level` <= 5 THEN 0
--         ELSE FLOOR((`Level` - 6) / 2) + 1
--     END AS `ExpectedSecondaryGainsNowOnSTR`
-- FROM `DOLCharacters`
-- WHERE `Class` = 48
-- ORDER BY `Level` DESC, `Name`;
