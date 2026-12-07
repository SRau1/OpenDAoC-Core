using System;
using System.Collections.Generic;
using DOL.Database;
using DOL.GS.PacketHandler;
using DOL.Language;

namespace DOL.GS
{
    public static class AtlasROGManager
    {
        /// <summary>
        /// Equipment slots that ROG can generate items for (armor, jewelry, weapons; excludes horse).
        /// </summary>
        private static readonly eInventorySlot[] ROGEquipmentSlots =
        {
            eInventorySlot.RightHandWeapon, eInventorySlot.LeftHandWeapon, eInventorySlot.TwoHandWeapon, eInventorySlot.DistanceWeapon,
            eInventorySlot.HeadArmor, eInventorySlot.HandsArmor, eInventorySlot.FeetArmor, eInventorySlot.Jewelry,
            eInventorySlot.TorsoArmor, eInventorySlot.Cloak, eInventorySlot.LegsArmor, eInventorySlot.ArmsArmor,
            eInventorySlot.Neck, eInventorySlot.Waist, eInventorySlot.LeftBracer, eInventorySlot.RightBracer,
            eInventorySlot.LeftRing, eInventorySlot.RightRing, eInventorySlot.Mythical
        };

        /// <summary>
        /// Returns equipment slots that are empty and have no matching item in the player's inventory or vault.
        /// Only includes slots the character can actually equip (e.g. Wizard has no right/left/ranged, only two-hand for staff).
        /// </summary>
        public static List<eInventorySlot> GetNeededEquipmentSlots(GamePlayer player)
        {
            if (player?.Inventory == null)
                return new List<eInventorySlot>();

            var backpackAndVault = new List<DbInventoryItem>();
            ICollection<DbInventoryItem> backpack = player.Inventory.GetItemRange(eInventorySlot.FirstBackpack, eInventorySlot.LastBackpack);
            ICollection<DbInventoryItem> vault = player.Inventory.GetItemRange(eInventorySlot.FirstVault, eInventorySlot.LastVault);
            if (backpack != null) backpackAndVault.AddRange(backpack);
            if (vault != null) backpackAndVault.AddRange(vault);

            HashSet<int> equippableWeaponSlots = GeneratedUniqueItem.GetEquippableWeaponSlotsForClass(player.Realm, (eCharacterClass)player.CharacterClass.ID);

            var needed = new List<eInventorySlot>();
            foreach (eInventorySlot slot in ROGEquipmentSlots)
            {
                if (player.Inventory.GetItem(slot) != null)
                    continue;

                int slotId = (int)slot;
                // Only count weapon slots (10–13) if the class can actually equip that slot (e.g. Wizard only two-hand).
                if (slotId is 10 or 11 or 12 or 13 && !equippableWeaponSlots.Contains(slotId))
                    continue;

                bool hasMatching = false;
                foreach (DbInventoryItem item in backpackAndVault)
                {
                    if (item?.Template != null && item.Item_Type == slotId)
                    {
                        hasMatching = true;
                        break;
                    }
                }
                if (!hasMatching)
                    needed.Add(slot);
            }
            return needed;
        }

        /// <summary>
        /// Returns equipment slots where the currently equipped item has the lowest level among all equipped items.
        /// Used to bias ROG drops toward upgrading the player's weakest slot when they have no "needed" (empty) slots.
        /// Only includes slots the character can actually equip (same filter as GetNeededEquipmentSlots).
        /// </summary>
        public static List<eInventorySlot> GetSlotsWithLowestEquippedLevel(GamePlayer player)
        {
            if (player?.Inventory == null)
                return new List<eInventorySlot>();

            HashSet<int> equippableWeaponSlots = GeneratedUniqueItem.GetEquippableWeaponSlotsForClass(player.Realm, (eCharacterClass)player.CharacterClass.ID);
            int minLevel = int.MaxValue;
            var slotsByLevel = new List<(eInventorySlot slot, int level)>();

            foreach (eInventorySlot slot in ROGEquipmentSlots)
            {
                int slotId = (int)slot;
                if (slotId is 10 or 11 or 12 or 13 && !equippableWeaponSlots.Contains(slotId))
                    continue;

                DbInventoryItem item = player.Inventory.GetItem(slot);
                if (item?.Template == null)
                    continue;

                int level = item.Level;
                if (level < minLevel)
                    minLevel = level;
                slotsByLevel.Add((slot, level));
            }

            if (minLevel == int.MaxValue)
                return new List<eInventorySlot>();

            var result = new List<eInventorySlot>();
            foreach (var (slot, level) in slotsByLevel)
                if (level == minLevel)
                    result.Add(slot);
            return result;
        }

        public static void GenerateROG(GameLiving living)
        {
            GenerateROG(living, false, (byte)(living.Level + 3));
        }

        public static void GenerateROG(GameLiving living, byte itemLevel)
        {
            GenerateROG(living, false, itemLevel);
        }

        public static void GenerateROG(GameLiving living, bool useEventColor)
        {
            GenerateROG(living, useEventColor, (byte)(living.Level + 3));
        }

        public static void GenerateROG(GameLiving living, bool UseEventColors, byte itemLevel)
        {
            if (living != null && living is GamePlayer)
            {
                GamePlayer player = living as GamePlayer;
                eRealm realm = player.Realm;
                eCharacterClass charclass = (eCharacterClass)player.CharacterClass.ID;

                GeneratedUniqueItem item = null;
                item = new GeneratedUniqueItem(realm, charclass, itemLevel);
                item.AllowAdd = true;
                item.IsTradable = true;

                if (UseEventColors)
                {
                    eColor color = eColor.White;

                    switch (realm)
                    {
                        case eRealm.Hibernia:
                            color = eColor.Green_4;
                            break;
                        case eRealm.Albion:
                            color = eColor.Red_4;
                            break;
                        case eRealm.Midgard:
                            color = eColor.Blue_4;
                            break;
                    }

                    item.Color = (int)color;
                }
                
                DbInventoryItem invitem = GameInventoryItem.Create<DbItemUnique>(item);
                invitem.IsROG = true;
                player.Inventory.AddItem(eInventorySlot.FirstEmptyBackpack, invitem);
                player.Out.SendMessage(LanguageMgr.GetTranslation(player.Client.Account.Language, "GamePlayer.PickupObject.YouGet", invitem.Name), eChatType.CT_Loot, eChatLoc.CL_SystemWindow);
            }
        }

        public static void GenerateMinimumUtilityROG(GameLiving living, byte minimumUtility)
        {
            if (living != null && living is GamePlayer)
            {
                GamePlayer player = living as GamePlayer;
                eRealm realm = player.Realm;
                eCharacterClass charclass = (eCharacterClass)player.CharacterClass.ID;

                GeneratedUniqueItem item = null;
                item = new GeneratedUniqueItem(realm, charclass, (byte)(living.Level+1), minimumUtility);
                item.AllowAdd = true;
                item.IsTradable = true;

                DbInventoryItem invitem = GameInventoryItem.Create<DbItemUnique>(item);
                invitem.IsROG = true;
                player.Inventory.AddItem(eInventorySlot.FirstEmptyBackpack, invitem);
                player.Out.SendMessage(LanguageMgr.GetTranslation(player.Client.Account.Language, "GamePlayer.PickupObject.YouGet", invitem.Name), eChatType.CT_Loot, eChatLoc.CL_SystemWindow);
            }
        }


        public static void GenerateJewel(GameLiving living, byte itemLevel, int minimumUtility = 0)
        {
            if (living != null && living is GamePlayer)
            {
                GamePlayer player = living as GamePlayer;
                eRealm realm = player.Realm;
                eCharacterClass charclass = (eCharacterClass) player.CharacterClass.ID;

                GeneratedUniqueItem item = null;
                
                if(minimumUtility > 0)
                    item = new GeneratedUniqueItem(realm, charclass, itemLevel, eObjectType.Magical, minimumUtility);
                else
                    item = new GeneratedUniqueItem(realm, charclass, itemLevel, eObjectType.Magical);
                
                item.AllowAdd = true;
                item.IsTradable = true;

                DbInventoryItem invitem = GameInventoryItem.Create<DbItemUnique>(item);
                invitem.IsROG = true;
                player.Inventory.AddItem(eInventorySlot.FirstEmptyBackpack, invitem);
                player.Out.SendMessage(
                    LanguageMgr.GetTranslation(player.Client.Account.Language, "GamePlayer.PickupObject.YouGet",
                        invitem.Name), eChatType.CT_Loot, eChatLoc.CL_SystemWindow);
            }
        }

        public static void GenerateReward(GameLiving living, int amount)
        {
            if (GameServer.Instance.Configuration.ServerType == EGameServerType.GST_PvP)
                GenerateBPs(living, amount);
        }

        private static void GenerateBPs(GameLiving living, int amount)
        {
            if (amount == 0) return;

            if (living != null && living is GamePlayer)
            {
                var player = living as GamePlayer;
                double relicBonus = amount * (0.025 * RelicMgr.GetRelicCount(player.Realm));
                var totBPs = amount + Convert.ToInt32(relicBonus);
                player.GainBountyPoints(totBPs, false);

                if (relicBonus > 0)
                    player.Out.SendMessage($"You gained an additional {Convert.ToInt32(relicBonus)} BPs due to your realm's relic ownership!", eChatType.CT_Important, eChatLoc.CL_SystemWindow);
            }
        }

        public static void GenerateBattlegroundToken(GameLiving living, int amount)
        {
            if (living != null && living is GamePlayer)
            {
                var player = living as GamePlayer;

                DbItemTemplate token = null;
                if(living.Level > 19 && living.Level < 25) //level bracket 20-24
                    token = GameServer.Database.FindObjectByKey<DbItemTemplate>("L20RewardToken");
                if(living.Level > 33 && living.Level < 40) //level bracket 34-39
                    token = GameServer.Database.FindObjectByKey<DbItemTemplate>("L35RewardToken");

                if (token == null) return;

                DbInventoryItem item = GameInventoryItem.Create(token);
                item.OwnerID = player.InternalID;

                player.Out.SendMessage(LanguageMgr.GetTranslation(player.Client.Account.Language, "GamePlayer.PickupObject.YouGetAmount", amount ,item.Name), eChatType.CT_Loot, eChatLoc.CL_SystemWindow);

                if (!player.Inventory.AddCountToStack(item,amount))
                {
                    if(!player.Inventory.AddTemplate(item, amount, eInventorySlot.FirstBackpack, eInventorySlot.LastBackpack))
                    {
                        item.Count = amount;
                        player.CreateItemOnTheGround(item);
                        player.Out.SendMessage($"Your inventory is full, your {item.Name}s have been placed on the ground.", eChatType.CT_Important, eChatLoc.CL_SystemWindow);
                    }

                }
            }
        }

        public static GeneratedUniqueItem GenerateMonsterLootROG(eRealm realm, eCharacterClass charClass, byte level, bool isFrontierKill)
        {
            return GenerateMonsterLootROG(null, realm, charClass, level, isFrontierKill);
        }

        /// <summary>
        /// Generates a ROG item for monster loot. When player is not null and has empty equipment slots
        /// with no matching item in inventory or vault, the drop is biased toward those slots.
        /// </summary>
        public static GeneratedUniqueItem GenerateMonsterLootROG(GamePlayer player, eRealm realm, eCharacterClass charClass, byte level, bool isFrontierKill)
        {
            int minUtility = isFrontierKill ? level - Util.Random(-5, 10) : level - Util.Random(15, 20);
            GeneratedUniqueItem item;

            if (player != null)
            {
                List<eInventorySlot> preferred = GetNeededEquipmentSlots(player);
                foreach (eInventorySlot s in GetSlotsWithLowestEquippedLevel(player))
                    if (!preferred.Contains(s))
                        preferred.Add(s);

                if (preferred.Count > 0)
                    item = GeneratedUniqueItem.CreateForMobLoot(realm, charClass, level, minUtility, preferred);
                else
                    item = new GeneratedUniqueItem(realm, charClass, level, minUtility);
            }
            else
            {
                item = new GeneratedUniqueItem(realm, charClass, level, minUtility);
            }

            item.AllowAdd = true;
            item.IsTradable = true;
            return item;
        }
    }
}
