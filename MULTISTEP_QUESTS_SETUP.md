# Multi-Step Standard Quests (MSQ) Setup

This package adds **60** full multi-step Standard DataQuests (4 classic PvE hubs per realm) via [multistep_quests_setup.sql](multistep_quests_setup.sql).

## Summary
- **Quest type:** Standard (`StartType=0`) - interact for description, whisper keyword to accept
- **Steps:** Kill mob A -> Kill mob B -> Interact with quest giver (`InteractFinish`)
- **Rewards:** ~50% of a level in XP + scaled gold (no items)
- **Repeatable:** No (`MaxCount=1` per character)
- **Quest givers:** 12 new NPCs tagged `PackageID=MSQ` (classic PvE only - no Shrouded Isles)
- **Kill targets:** Verified mob names from classic outdoor zones; `TargetRegion=0` (any region)

## Apply (you run this - the agent never touches your live DB)
```bash
mysql -h 127.0.0.1 -P 3307 -u root -p opendaoc < multistep_quests_setup.sql
```

## After applying
1. **Restart the server** (required for new `mob` rows to spawn).
2. Optional: GM-target each MSQ giver and run `/mob refreshquests` to reload quest cache.
3. Verify with `/mob questinfo` on a giver.

## How to play a quest
1. Find the quest giver NPC (see hubs below).
2. **Interact** - read the quest description popup.
3. **Whisper the accept keyword** (exact match) to start.
4. Kill the two listed monsters (names must match exactly).
5. Return and **interact** with the giver to finish and receive XP + gold.

## Quest giver hubs (classic PvE only)
- **Quartermaster Aldwin** - Albion (region 1)
- **Sergeant Cynric** - Camelot City (region 10)
- **Captain Merrick** - Albion (region 1)
- **Envoy Rowan** - Albion (region 1)
- **Skald Runa** - Midgard (region 100)
- **Huscarl Bjorn** - Jordheim (region 101)
- **Jarl Eirik** - Midgard (region 100)
- **Stor Gothi Helga** - Midgard (region 100)
- **Chronicler Fael** - Hibernia (region 200)
- **Warden Brigid** - Tir na Nog (region 201)
- **Lord Caolan** - Hibernia (region 200)
- **Druid Etain** - Hibernia (region 200)

Each realm uses starter + capital + two outdoor hub areas (same region, different anchor points). Shrouded Isles and RvR zones are excluded.

## Full quest list
### Albion
| Level | Quest | Giver | Zone | Keyword | Kill targets | XP | Gold |
|------:|-------|-------|------|---------|--------------|---:|-----:|
| 5-7 | [MSQ] Albion L5 - death grip vines | Quartermaster Aldwin | Albion | `patrol` | death grip vines / large skeleton | 2160 | 4759 |
| 8-10 | [MSQ] Albion L8 - death grip vines | Quartermaster Aldwin | Albion | `hunt` | death grip vines / bandit henchman | 27648 | 9760 |
| 11-13 | [MSQ] Albion L11 - bandit henchman | Quartermaster Aldwin | Albion | `clear` | bandit henchman / shambler | 158976 | 17637 |
| 14-16 | [MSQ] Albion L14 - shambler | Quartermaster Aldwin | Albion | `watch` | shambler / forest ettin | 625968 | 28581 |
| 17-19 | [MSQ] Albion L17 - oaken fellwood | Quartermaster Aldwin | Albion | `skirmish` | oaken fellwood / death stalker | 2267136 | 42745 |
| 20-22 | [MSQ] Albion L20 - oaken fellwood | Sergeant Cynric | Camelot City | `purge` | oaken fellwood / death stalker | 6967181 | 60258 |
| 23-25 | [MSQ] Albion L23 - downy fellwood | Sergeant Cynric | Camelot City | `order` | downy fellwood / howling knifeman | 17277772 | 81230 |
| 26-28 | [MSQ] Albion L26 - downy fellwood | Sergeant Cynric | Camelot City | `task` | downy fellwood / elder beech | 41243815 | 105760 |
| 29-31 | [MSQ] Albion L29 - forester | Sergeant Cynric | Camelot City | `commission` | forester / elder beech | 95864002 | 133936 |
| 32-34 | [MSQ] Albion L32 - giant boar | Sergeant Cynric | Camelot City | `decree` | giant boar / forester | 227398262 | 165840 |
| 35-37 | [MSQ] Albion L35 - giant boar | Captain Merrick | Albion | `march` | giant boar / arawnite headhunter | 487821528 | 201544 |
| 38-40 | [MSQ] Albion L38 - vampiric spider | Captain Merrick | Albion | `cull` | vampiric spider / legionnaire | 850308969 | 241118 |
| 41-43 | [MSQ] Albion L41 - pygmy goblin | Captain Merrick | Albion | `stalk` | pygmy goblin / albion waylayer | 1475613986 | 284627 |
| 44-46 | [MSQ] Albion L44 - pygmy goblin | Envoy Rowan | Albion | `charge` | pygmy goblin / albion waylayer | 2576351232 | 332130 |
| 44-46 | [MSQ] Albion L44 - pygmy goblin | Captain Merrick | Albion | `sweep` | pygmy goblin / albion waylayer | 2576351232 | 332130 |
| 45-47 | [MSQ] Albion L45 - pygmy goblin | Envoy Rowan | Albion | `concern` | pygmy goblin / albion waylayer | 3089536216 | 348862 |
| 47-49 | [MSQ] Albion L47 - Tylwyth Teg ranger | Envoy Rowan | Albion | `war` | Tylwyth Teg ranger / large rock bounder | 4482877912 | 383685 |
| 47-49 | [MSQ] Albion L47 - Tylwyth Teg ranger | Captain Merrick | Albion | `defense` | Tylwyth Teg ranger / large rock bounder | 4482877912 | 383685 |
| 49-50 | [MSQ] Albion L49 - ravenclan giant | Envoy Rowan | Albion | `duty` | ravenclan giant / cyhraeth | 18809388371 | 420332 |
| 50-50 | [MSQ] Albion L50 - ravenclan giant | Envoy Rowan | Albion | `trail` | ravenclan giant / cyhraeth | 18809388371 | 439344 |

### Midgard
| Level | Quest | Giver | Zone | Keyword | Kill targets | XP | Gold |
|------:|-------|-------|------|---------|--------------|---:|-----:|
| 5-7 | [MSQ] Midgard L5 - small hill cat | Skald Runa | Midgard | `ridge` | small hill cat / pine imp | 2160 | 4759 |
| 8-10 | [MSQ] Midgard L8 - small hill cat | Skald Runa | Midgard | `ghosts` | small hill cat / pine imp | 27648 | 9760 |
| 11-13 | [MSQ] Midgard L11 - envy drakeling | Skald Runa | Midgard | `sprites` | envy drakeling / hill cat | 158976 | 17637 |
| 14-16 | [MSQ] Midgard L14 - spindly rock crab | Skald Runa | Midgard | `bloom` | spindly rock crab / vendo bone-collector | 625968 | 28581 |
| 17-19 | [MSQ] Midgard L17 - shrieking willow | Skald Runa | Midgard | `spirits` | shrieking willow / host of the wind | 2267136 | 42745 |
| 20-22 | [MSQ] Midgard L20 - shrieking willow | Huscarl Bjorn | Jordheim | `mammoth` | shrieking willow / tingler | 6967181 | 60258 |
| 23-25 | [MSQ] Midgard L23 - weeping willow | Huscarl Bjorn | Jordheim | `griffon` | weeping willow / tingler | 17277772 | 81230 |
| 26-28 | [MSQ] Midgard L26 - weeping willow | Huscarl Bjorn | Jordheim | `willow` | weeping willow / werewolf | 41243815 | 105760 |
| 29-31 | [MSQ] Midgard L29 - snowshoe bandit | Huscarl Bjorn | Jordheim | `crab` | snowshoe bandit / werewolf | 95864002 | 133936 |
| 32-34 | [MSQ] Midgard L32 - snowshoe bandit | Huscarl Bjorn | Jordheim | `wolf` | snowshoe bandit / mud frog | 227398262 | 165840 |
| 35-37 | [MSQ] Midgard L35 - mud frog | Jarl Eirik | Midgard | `imp` | mud frog / torpor worm | 487821528 | 201544 |
| 38-40 | [MSQ] Midgard L38 - hagbui shaman | Jarl Eirik | Midgard | `bear` | hagbui shaman / forest viper | 850308969 | 241118 |
| 41-43 | [MSQ] Midgard L41 - isalf forayer | Jarl Eirik | Midgard | `dergan` | isalf forayer / hagbui shaman | 1475613986 | 284627 |
| 44-46 | [MSQ] Midgard L44 - isalf forayer | Stor Gothi Helga | Midgard | `avalon` | isalf forayer / shard golem | 2576351232 | 332130 |
| 44-46 | [MSQ] Midgard L44 - isalf forayer | Jarl Eirik | Midgard | `fomorian` | isalf forayer / shard golem | 2576351232 | 332130 |
| 45-47 | [MSQ] Midgard L45 - isalf forayer | Stor Gothi Helga | Midgard | `undead` | isalf forayer / shard golem | 3089536216 | 348862 |
| 47-49 | [MSQ] Midgard L47 - icestrider interceptor | Stor Gothi Helga | Midgard | `algae` | icestrider interceptor / savage wyvern | 4482877912 | 383685 |
| 47-49 | [MSQ] Midgard L47 - icestrider interceptor | Jarl Eirik | Midgard | `botonid` | icestrider interceptor / savage wyvern | 4482877912 | 383685 |
| 49-50 | [MSQ] Midgard L49 - icestrider interceptor | Stor Gothi Helga | Midgard | `highland` | icestrider interceptor / large enslaved orm runner | 18809388371 | 420332 |
| 50-50 | [MSQ] Midgard L50 - icestrider interceptor | Stor Gothi Helga | Midgard | `stone` | icestrider interceptor / windswept wraith | 18809388371 | 439344 |

### Hibernia
| Level | Quest | Giver | Zone | Keyword | Kill targets | XP | Gold |
|------:|-------|-------|------|---------|--------------|---:|-----:|
| 5-7 | [MSQ] Hibernia L5 - lunantishee | Chronicler Fael | Hibernia | `royal` | lunantishee / rowdy | 2160 | 4759 |
| 8-10 | [MSQ] Hibernia L8 - lunantishee | Chronicler Fael | Hibernia | `city` | lunantishee / rowdy | 27648 | 9760 |
| 11-13 | [MSQ] Hibernia L11 - lunantishee | Chronicler Fael | Hibernia | `jarl` | lunantishee / dergan enchanter | 158976 | 17637 |
| 14-16 | [MSQ] Hibernia L14 - fishing bear forager | Chronicler Fael | Hibernia | `frozen` | fishing bear forager / dergan enchanter | 625968 | 28581 |
| 17-19 | [MSQ] Hibernia L17 - fishing bear forager | Chronicler Fael | Hibernia | `einherjar` | fishing bear forager / parthanan | 2267136 | 42745 |
| 20-22 | [MSQ] Hibernia L20 - parthanan | Warden Brigid | Tir na Nog | `king` | parthanan / cluricaun | 6967181 | 60258 |
| 23-25 | [MSQ] Hibernia L23 - walking rock | Warden Brigid | Tir na Nog | `grove` | walking rock / cluricaun | 17277772 | 81230 |
| 26-28 | [MSQ] Hibernia L26 - walking rock | Warden Brigid | Tir na Nog | `crag` | walking rock / eriu waylayer | 41243815 | 105760 |
| 29-31 | [MSQ] Hibernia L29 - irewood sapling | Warden Brigid | Tir na Nog | `lunantishee` | irewood sapling / sett dweller | 95864002 | 133936 |
| 32-34 | [MSQ] Hibernia L32 - irewood sapling | Warden Brigid | Tir na Nog | `rowdy` | irewood sapling / cruach imp | 227398262 | 165840 |
| 35-37 | [MSQ] Hibernia L35 - cliff dweller | Lord Caolan | Hibernia | `parthanan` | cliff dweller / curmudgeon wanter | 487821528 | 201544 |
| 38-40 | [MSQ] Hibernia L38 - cliff dweller | Lord Caolan | Hibernia | `cluricaun` | cliff dweller / curmudgeon wanter | 850308969 | 241118 |
| 41-43 | [MSQ] Hibernia L41 - siabra guardian | Lord Caolan | Hibernia | `tingler` | siabra guardian / irewood greenbark | 1475613986 | 284627 |
| 44-46 | [MSQ] Hibernia L44 - siabra guardian | Druid Etain | Hibernia | `skadedjur` | siabra guardian / corybantic skeleton | 2576351232 | 332130 |
| 44-46 | [MSQ] Hibernia L44 - siabra guardian | Lord Caolan | Hibernia | `myling` | siabra guardian / corybantic skeleton | 2576351232 | 332130 |
| 45-47 | [MSQ] Hibernia L45 - fomorian gehk | Druid Etain | Hibernia | `herdguard` | fomorian gehk / siabra guardian | 3089536216 | 348862 |
| 47-49 | [MSQ] Hibernia L47 - fomorian gehk | Druid Etain | Hibernia | `venture` | fomorian gehk / grogan | 4482877912 | 383685 |
| 47-49 | [MSQ] Hibernia L47 - fomorian gehk | Lord Caolan | Hibernia | `morvalt` | fomorian gehk / grogan | 4482877912 | 383685 |
| 49-50 | [MSQ] Hibernia L49 - fomorian gehk | Druid Etain | Hibernia | `campaign` | fomorian gehk / grogan | 18809388371 | 420332 |
| 50-50 | [MSQ] Hibernia L50 - savage fishing bear | Druid Etain | Hibernia | `sortie` | savage fishing bear / fomorian gehk | 18809388371 | 439344 |

## Regenerating
```powershell
powershell -File tools/generate_msq_sql.ps1
```

## Rollback
```sql
DELETE FROM dataquest WHERE Name LIKE '[MSQ]%';
DELETE FROM mob WHERE PackageID = 'MSQ';
```
Then restart the server.

## Troubleshooting
- **Giver not visible:** Server restart required after first install.
- **Quest not offered:** Check level range; finished quests are blocked (`MaxCount=1`).
- **Kill step stuck:** Mob name is case-sensitive. Use `/mob query` to confirm the name.
- **Whisper does not start quest:** Keyword must match `AcceptText` exactly.
- **Giver misplaced:** Adjust `AnchorPick` or `MinAnchorSeparation` in `tools/generate_msq_sql.ps1` and regenerate.