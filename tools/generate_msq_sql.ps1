# Generates multistep_quests_setup.sql from dump data. Run from repo root.
$ErrorActionPreference = 'Stop'
$script:XpTable = @(0,34,115,304,736,1708,6028,16396,40588,95884,220300,415780,733732,1241980,2043772,3295708,5231068,8202877,12737149,19618639,30014287,43948649,60839943,86497287,121052832,167399088,229330608,311818238,421363829,566460533,758188537,1010986054,1350724678,1805521202,2412235389,3219114621,4194757677,5371513219,6787618723,8488236662,10526668406,12965775844,15917003816,19478723720,23767708558,28920411022,35099483454,42570946944,51536702768,62381223257,99999999999)

$script:ExcludedHubRegions = @(163, 249) + (238..252) + @(50, 51, 150, 151, 180, 181)
$script:MinAnchorSeparation = 40000
$script:StarterAnchor = @{ 1 = @{ X = 605438; Y = 293518 }; 100 = @{ X = 598000; Y = 582000 }; 200 = @{ X = 475755; Y = 342837 } }

function Get-HalfLevelXp([int]$Level) {
    if ($Level -ge 50) {
        return [math]::Floor(($script:XpTable[50] - $script:XpTable[49]) / 2)
    }
    return [math]::Floor(($script:XpTable[$Level + 1] - $script:XpTable[$Level]) / 2)
}

function Get-QuestGold([int]$Level) {
    [math]::Floor(2000 + [math]::Pow($Level, 2.2) * 80)
}

function Escape-Sql([string]$Text) {
    return $Text.Replace("'", "''")
}

function Get-QuestTitle([string]$RealmKey, [int]$Level, [string]$MobName) {
    $place = switch ($RealmKey) { 'alb' { 'Albion' } 'mid' { 'Midgard' } default { 'Hibernia' } }
    $short = if ($MobName.Length -gt 28) { $MobName.Substring(0, 28) } else { $MobName }
    return "$place L$Level - $short"
}

function Get-Distance2D([int]$X1, [int]$Y1, [int]$X2, [int]$Y2) {
    $dx = $X1 - $X2; $dy = $Y1 - $Y2
    return [math]::Sqrt($dx * $dx + $dy * $dy)
}

function Get-HubAnchor([int]$Region, [hashtable]$TownAnchors, [int]$PickIndex = 0) {
    if (-not $TownAnchors.ContainsKey($Region)) {
        throw "No anchor for hub region $Region"
    }
    $anchors = $TownAnchors[$Region]
    if ($PickIndex -ge $anchors.Count) {
        throw "Anchor pick $PickIndex not available for region $Region (have $($anchors.Count))"
    }
    return $anchors[$PickIndex]
}

$mobRe = [regex]"\((?:NULL|'(?:[^'\\]|\\.)*'),(?:NULL|'(?:[^'\\]|\\.)*'),'((?:[^'\\]|\\.)*)',(?:(?:NULL|'(?:[^'\\]|\\.)*'),){4}(-?\d+),(-?\d+),(-?\d+),-?\d+,(-?\d+),(-?\d+),(?:-?\d+,){10}(-?\d+),(-?\d+),(?:[^,]+,){5}(-?\d+),"
$regionRe = [regex]"\((\d+),'Region\d+','([^']*)'"
$dump = Join-Path $PSScriptRoot '..\dumps\dump-opendaoc-202601222228.sql'
$all = [IO.File]::ReadAllLines((Resolve-Path $dump))

$regionNames = @{}
foreach ($rm in $regionRe.Matches($all[3272])) {
    $regionNames[[int]$rm.Groups[1].Value] = $rm.Groups[2].Value
}

$townCandidates = @{}
$monsters = @{}
foreach ($lineNum in 2737..2760) {
    foreach ($mm in $mobRe.Matches($all[$lineNum - 1])) {
        $name = $mm.Groups[1].Value.Replace("\'", "'")
        $x = [int]$mm.Groups[2].Value; $y = [int]$mm.Groups[3].Value; $z = [int]$mm.Groups[4].Value; $h = [int]$mm.Groups[5].Value
        $reg = [int]$mm.Groups[6].Value; $lvl = [int]$mm.Groups[7].Value; $realm = [int]$mm.Groups[8].Value; $aggro = [int]$mm.Groups[9].Value
        if ($script:ExcludedHubRegions -contains $reg) { continue }
        if ($aggro -eq 0 -and $realm -in 1, 2, 3 -and $name -notmatch 'horse|boat|cart|wagon') {
            $score = 0
            if ($name -match 'master|trainer|guard|merchant|quarter|skald|chronicler|warden|captain|sergeant|jarl|lord|channeler|chieftess|envoy|druid|gothi|stor') { $score += 2 }
            if ($name -match 'elementalist|dyemaster|armorer|smith|healer|stable') { $score += 1 }
            if ($lvl -ge 40) { $score += 1 }
            if ($lvl -le 20) { $score += 1 }
            if (-not $townCandidates.ContainsKey($reg)) { $townCandidates[$reg] = @() }
            $townCandidates[$reg] += @{ X = $x; Y = $y; Z = $z; H = $h; Score = $score; Name = $name }
        }
        if ($aggro -gt 0 -and $realm -eq 0) {
            if (-not $monsters.ContainsKey($reg)) { $monsters[$reg] = @{} }
            $k = "$lvl|$name"
            if (-not $monsters[$reg].ContainsKey($k)) { $monsters[$reg][$k] = 0 }
            $monsters[$reg][$k]++
        }
    }
}

$town = @{}
foreach ($reg in $townCandidates.Keys) {
    $picked = @()
    $pool = $townCandidates[$reg]
    if ($script:StarterAnchor.ContainsKey($reg) -and $pool.Count -gt 1) {
        $sp = $script:StarterAnchor[$reg]
        $starter = $pool | Sort-Object { (Get-Distance2D $_.X $_.Y $sp.X $sp.Y) }, { -$_.Score } | Select-Object -First 1
        $picked += $starter
        $pool = $pool | Where-Object { $_.X -ne $starter.X -or $_.Y -ne $starter.Y }
    }
    foreach ($c in ($pool | Sort-Object { $_.Score } -Descending)) {
        $tooClose = $false
        foreach ($p in $picked) {
            if ((Get-Distance2D $c.X $c.Y $p.X $p.Y) -lt $script:MinAnchorSeparation) { $tooClose = $true; break }
        }
        if (-not $tooClose) { $picked += $c }
        if ($picked.Count -ge 4) { break }
    }
    if ($picked.Count -eq 0) { throw "No anchors for region $reg" }
    $town[$reg] = $picked
}

function Get-MobPair([int]$Region, [int]$TargetLevel) {
    if (-not $monsters.ContainsKey($Region)) {
        throw "No monster data for region $Region"
    }
    $candidates = $monsters[$Region].GetEnumerator() | ForEach-Object {
        $p = $_.Key.Split('|', 2)
        [pscustomobject]@{ Lvl = [int]$p[0]; Name = $p[1]; Count = $_.Value }
    } | Where-Object { $_.Lvl -ge ($TargetLevel - 2) -and $_.Lvl -le ($TargetLevel + 3) } | Sort-Object Count, Lvl -Descending
    if ($candidates.Count -lt 2) { throw "Not enough mobs for region $Region level $TargetLevel" }
    $first = $candidates[0]
    $second = $candidates | Where-Object { $_.Name -ne $first.Name } | Select-Object -First 1
    if (-not $second) { $second = $candidates[1] }
    return @($first, $second)
}

$realms = @(
    @{ Key = 'alb'; Name = 'Albion'; Realm = 1; Hubs = @(
        @{ Reg = 1; AnchorPick = 0; Giver = 'Quartermaster Aldwin'; Id = 'msq_alb_r1_giver'; Levels = @(5, 8, 11, 14, 17); MobReg = 1 }
        @{ Reg = 10; AnchorPick = 0; Giver = 'Sergeant Cynric'; Id = 'msq_alb_r10_giver'; Levels = @(20, 23, 26, 29, 32); MobReg = 1 }
        @{ Reg = 1; AnchorPick = 1; Giver = 'Captain Merrick'; Id = 'msq_alb_r1_out2_giver'; Levels = @(35, 38, 41, 44, 47); MobReg = 1 }
        @{ Reg = 1; AnchorPick = 2; Giver = 'Envoy Rowan'; Id = 'msq_alb_r1_out3_giver'; Levels = @(44, 45, 47, 49, 50); MobReg = 1 }
    ) }
    @{ Key = 'mid'; Name = 'Midgard'; Realm = 2; Hubs = @(
        @{ Reg = 100; AnchorPick = 0; Giver = 'Skald Runa'; Id = 'msq_mid_r100_giver'; Levels = @(5, 8, 11, 14, 17); MobReg = 100 }
        @{ Reg = 101; AnchorPick = 0; Giver = 'Huscarl Bjorn'; Id = 'msq_mid_r101_giver'; Levels = @(20, 23, 26, 29, 32); MobReg = 100 }
        @{ Reg = 100; AnchorPick = 1; Giver = 'Jarl Eirik'; Id = 'msq_mid_r100_out2_giver'; Levels = @(35, 38, 41, 44, 47); MobReg = 100 }
        @{ Reg = 100; AnchorPick = 2; Giver = 'Stor Gothi Helga'; Id = 'msq_mid_r100_out3_giver'; Levels = @(44, 45, 47, 49, 50); MobReg = 100 }
    ) }
    @{ Key = 'hib'; Name = 'Hibernia'; Realm = 3; Hubs = @(
        @{ Reg = 200; AnchorPick = 0; Giver = 'Chronicler Fael'; Id = 'msq_hib_r200_giver'; Levels = @(5, 8, 11, 14, 17); MobReg = 200 }
        @{ Reg = 201; AnchorPick = 0; Giver = 'Warden Brigid'; Id = 'msq_hib_r201_giver'; Levels = @(20, 23, 26, 29, 32); MobReg = 200 }
        @{ Reg = 200; AnchorPick = 1; Giver = 'Lord Caolan'; Id = 'msq_hib_r200_out2_giver'; Levels = @(35, 38, 41, 44, 47); MobReg = 200 }
        @{ Reg = 200; AnchorPick = 2; Giver = 'Druid Etain'; Id = 'msq_hib_r200_out3_giver'; Levels = @(44, 45, 47, 49, 50); MobReg = 200 }
    ) }
)

$keywords = @('patrol','hunt','clear','watch','skirmish','purge','order','task','commission','decree','march','cull','stalk','sweep','defense','charge','concern','war','duty','trail','ridge','ghosts','sprites','bloom','spirits','mammoth','griffon','willow','crab','wolf','imp','bear','dergan','fomorian','botonid','avalon','undead','algae','highland','stone','royal','city','jarl','frozen','einherjar','king','grove','crag','lunantishee','rowdy','parthanan','cluricaun','tingler','myling','morvalt','skadedjur','herdguard','venture','campaign','sortie','vigil','summons','errand','militia','pve','realm','contract','bounty','hazard','threat','menace')

$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine("-- =====================================================")
[void]$sb.AppendLine("-- Multi-Step Standard Quests (MSQ) Setup")
[void]$sb.AppendLine("-- 60 quests (4 classic PvE hubs x 5 quests x 3 realms), XP + gold rewards")
[void]$sb.AppendLine("-- Idempotent: safe to re-run")
[void]$sb.AppendLine("-- Generated by tools/generate_msq_sql.ps1")
[void]$sb.AppendLine("-- =====================================================")
[void]$sb.AppendLine("")
[void]$sb.AppendLine("DELETE FROM `dataquest` WHERE `Name` LIKE '[MSQ]%';")
[void]$sb.AppendLine("DELETE FROM `mob` WHERE `PackageID` = 'MSQ';")
[void]$sb.AppendLine("")

$questIndex = 0
$doc = @()
$hubDoc = @()
$usedKeywords = @{}

foreach ($realmDef in $realms) {
    foreach ($hub in $realmDef.Hubs) {
        if ($script:ExcludedHubRegions -contains $hub.Reg) {
            throw "Hub region $($hub.Reg) is in excluded list"
        }
        $pick = if ($hub.ContainsKey('AnchorPick')) { $hub.AnchorPick } else { 0 }
        $t = Get-HubAnchor $hub.Reg $town $pick
        $zoneName = if ($regionNames.ContainsKey($hub.Reg)) { $regionNames[$hub.Reg] } else { "region $($hub.Reg)" }
        $model = switch ($realmDef.Realm) { 1 { 40 } 2 { 153 } 3 { 343 } }
        [void]$sb.AppendLine("-- $($realmDef.Name) hub: $($hub.Giver) ($zoneName, region $($hub.Reg))")
        [void]$sb.AppendLine("INSERT INTO `mob` (`ClassType`,`Name`,`Mob_ID`,`X`,`Y`,`Z`,`Heading`,`Region`,`Model`,`Size`,`Level`,`Realm`,`Brain`,`AggroLevel`,`AggroRange`,`RespawnInterval`,`PackageID`,`OwnerID`,`LastTimeRowUpdated`) VALUES")
        [void]$sb.AppendLine("('DOL.GS.GameNPC','$(Escape-Sql $hub.Giver)','$(Escape-Sql $hub.Id)',$($t.X),$($t.Y),$($t.Z),$($t.H),$($hub.Reg),$model,50,50,$($realmDef.Realm),'',0,0,0,'MSQ','',NOW());")
        [void]$sb.AppendLine("")

        $hubDoc += [pscustomobject]@{
            Realm = $realmDef.Name
            Giver = $hub.Giver
            Region = $hub.Reg
            Area = $zoneName
        }

        foreach ($level in $hub.Levels) {
            $pair = Get-MobPair $hub.MobReg $level
            $mob1 = $pair[0].Name; $mob2 = $pair[1].Name
            $minLevel = [int]$level
            $maxLevel = [math]::Min(50, $minLevel + 2)
            $keyword = $keywords[$questIndex % $keywords.Count]
            while ($usedKeywords.ContainsKey("$($hub.Giver)|$keyword")) {
                $questIndex++
                $keyword = $keywords[$questIndex % $keywords.Count]
            }
            $usedKeywords["$($hub.Giver)|$keyword"] = $true

            $questName = "[MSQ] $(Get-QuestTitle $realmDef.Key $minLevel $mob1)"
            $rewardXp = Get-HalfLevelXp $minLevel
            $rewardGold = Get-QuestGold $minLevel
            $giverEsc = Escape-Sql $hub.Giver
            $desc = "Threats near $zoneName need attention: $mob1 and $mob2. Interact with me, then whisper [$keyword] to accept."
            $sourceText = "Slay the $mob1.|Now defeat the $mob2.|Return to me for your reward."
            $stepText = "Kill a $mob1.|Kill a $mob2.|Speak with $giverEsc to claim your reward."
            $targetName = "$(Escape-Sql $mob1);0|$(Escape-Sql $mob2);0|$giverEsc;$($hub.Reg)"
            $targetText = "You have slain a $mob1.|You have slain a $mob2.|"
            $finishText = "Well done. The realm owes you a debt."

            [void]$sb.AppendLine("INSERT INTO `dataquest` (`Name`,`StartType`,`StartName`,`StartRegionID`,`AcceptText`,`Description`,`SourceText`,`StepType`,`StepText`,`TargetName`,`TargetText`,`MaxCount`,`MinLevel`,`MaxLevel`,`RewardMoney`,`RewardXP`,`FinishText`,`AllowedClasses`,`LastTimeRowUpdated`) VALUES")
            [void]$sb.AppendLine("('$(Escape-Sql $questName)',0,'$giverEsc',$($hub.Reg),'$keyword','$(Escape-Sql $desc)','$(Escape-Sql $sourceText)','0|0|5','$(Escape-Sql $stepText)','$targetName','$(Escape-Sql $targetText)',1,$minLevel,$maxLevel,'0|0|$rewardGold','0|0|$rewardXp','$(Escape-Sql $finishText)','',NOW());")
            [void]$sb.AppendLine("")

            $doc += [pscustomobject]@{
                Realm = $realmDef.Name; Level = "$minLevel-$maxLevel"; Giver = $hub.Giver
                Region = $hub.Reg; Zone = $zoneName; Quest = $questName; Keyword = $keyword
                Targets = "$mob1 / $mob2"; XP = $rewardXp; Gold = $rewardGold
            }
            $questIndex++
        }
    }
}

$outSql = Join-Path $PSScriptRoot '..\multistep_quests_setup.sql'
$outMd = Join-Path $PSScriptRoot '..\MULTISTEP_QUESTS_SETUP.md'
[IO.File]::WriteAllText((Resolve-Path (Split-Path $outSql -Parent) | Join-Path -ChildPath 'multistep_quests_setup.sql'), $sb.ToString())

$md = @(
    '# Multi-Step Standard Quests (MSQ) Setup', '', 'This package adds **60** full multi-step Standard DataQuests (4 classic PvE hubs per realm) via [multistep_quests_setup.sql](multistep_quests_setup.sql).', '',
    '## Summary', '- **Quest type:** Standard (`StartType=0`) - interact for description, whisper keyword to accept',
    '- **Steps:** Kill mob A -> Kill mob B -> Interact with quest giver (`InteractFinish`)',
    '- **Rewards:** ~50% of a level in XP + scaled gold (no items)', '- **Repeatable:** No (`MaxCount=1` per character)',
    '- **Quest givers:** 12 new NPCs tagged `PackageID=MSQ` (classic PvE only - no Shrouded Isles)', '- **Kill targets:** Verified mob names from classic outdoor zones; `TargetRegion=0` (any region)', '',
    '## Apply (you run this - the agent never touches your live DB)', '```bash', 'mysql -h 127.0.0.1 -P 3307 -u root -p opendaoc < multistep_quests_setup.sql', '```', '',
    '## After applying', '1. **Restart the server** (required for new `mob` rows to spawn).',
    '2. Optional: GM-target each MSQ giver and run `/mob refreshquests` to reload quest cache.', '3. Verify with `/mob questinfo` on a giver.', '',
    '## How to play a quest', '1. Find the quest giver NPC (see hubs below).', '2. **Interact** - read the quest description popup.',
    '3. **Whisper the accept keyword** (exact match) to start.', '4. Kill the two listed monsters (names must match exactly).',
    '5. Return and **interact** with the giver to finish and receive XP + gold.', '', '## Quest giver hubs (classic PvE only)'
)
foreach ($h in $hubDoc) {
    $md += "- **$($h.Giver)** - $($h.Area) (region $($h.Region))"
}
$md += ''; $md += 'Each realm uses starter + capital + two outdoor hub areas (same region, different anchor points). Shrouded Isles and RvR zones are excluded.'
$md += ''; $md += '## Full quest list'
foreach ($realmName in @('Albion', 'Midgard', 'Hibernia')) {
    $md += "### $realmName"
    $md += '| Level | Quest | Giver | Zone | Keyword | Kill targets | XP | Gold |'
    $md += '|------:|-------|-------|------|---------|--------------|---:|-----:|'
    $doc | Where-Object { $_.Realm -eq $realmName } | Sort-Object { [int]($_.Level.Split('-')[0]) } | ForEach-Object {
        $md += "| $($_.Level) | $($_.Quest) | $($_.Giver) | $($_.Zone) | ``$($_.Keyword)`` | $($_.Targets) | $($_.XP) | $($_.Gold) |"
    }
    $md += ''
}
$md += @(
    '## Regenerating', '```powershell', 'powershell -File tools/generate_msq_sql.ps1', '```', '', '## Rollback', '```sql',
    "DELETE FROM dataquest WHERE Name LIKE '[MSQ]%';", "DELETE FROM mob WHERE PackageID = 'MSQ';", '```', 'Then restart the server.', '',
    '## Troubleshooting', '- **Giver not visible:** Server restart required after first install.',
    '- **Quest not offered:** Check level range; finished quests are blocked (`MaxCount=1`).',
    '- **Kill step stuck:** Mob name is case-sensitive. Use `/mob query` to confirm the name.',
    '- **Whisper does not start quest:** Keyword must match `AcceptText` exactly.',
    '- **Giver misplaced:** Adjust `AnchorPick` or `MinAnchorSeparation` in `tools/generate_msq_sql.ps1` and regenerate.'
)
[IO.File]::WriteAllText((Resolve-Path (Split-Path $outMd -Parent) | Join-Path -ChildPath 'MULTISTEP_QUESTS_SETUP.md'), ($md -join [Environment]::NewLine))

Write-Host "Generated $($doc.Count) quests, $($hubDoc.Count) hubs -> $outSql"
Write-Host "Generated documentation -> $outMd"
