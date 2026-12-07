using System;
using System.Collections.Generic;
using System.Linq;
using DOL.Database;
using DOL.GS.PacketHandler;

namespace DOL.GS
{
    public static class InventorySorter
    {
        private static readonly eInventorySlot[] EquipSlotOrder =
        [
            eInventorySlot.RightHandWeapon,
            eInventorySlot.LeftHandWeapon,
            eInventorySlot.TwoHandWeapon,
            eInventorySlot.DistanceWeapon,
            eInventorySlot.HeadArmor,
            eInventorySlot.TorsoArmor,
            eInventorySlot.LegsArmor,
            eInventorySlot.ArmsArmor,
            eInventorySlot.HandsArmor,
            eInventorySlot.FeetArmor,
            eInventorySlot.Cloak,
            eInventorySlot.Neck,
            eInventorySlot.Waist,
            eInventorySlot.LeftBracer,
            eInventorySlot.RightBracer,
            eInventorySlot.LeftRing,
            eInventorySlot.RightRing,
            eInventorySlot.Jewelry,
            eInventorySlot.Mythical,
            eInventorySlot.FirstQuiver,
            eInventorySlot.SecondQuiver,
            eInventorySlot.ThirdQuiver,
            eInventorySlot.FourthQuiver,
        ];

        private static readonly Dictionary<eInventorySlot, int> EquipSlotRank = EquipSlotOrder
            .Select((slot, index) => (slot, index))
            .ToDictionary(pair => pair.slot, pair => pair.index);

        private const int NonEquipmentSlotRank = 1000;

        public static bool SortPlayerContainer(GamePlayer player, eInventorySlot firstSlot, eInventorySlot lastSlot, eInventoryWindowType windowType)
        {
            if (player?.Inventory is not GamePlayerInventory inventory)
                return false;

            if (!player.IsAlive)
                return false;

            ICollection<DbInventoryItem> itemCollection = inventory.GetItemRange(firstSlot, lastSlot);

            if (itemCollection == null || itemCollection.Count == 0)
                return false;

            List<DbInventoryItem> originalItems = [.. itemCollection];
            List<DbInventoryItem> itemsToDelete = [];
            List<DbInventoryItem> items = ConsolidateStacks(originalItems, itemsToDelete);

            items.Sort(InventoryItemSortComparer.Instance);

            inventory.BeginChanges();

            try
            {
                foreach (DbInventoryItem item in itemsToDelete)
                    inventory.RemoveItem(item);

                foreach (DbInventoryItem item in originalItems)
                {
                    if (itemsToDelete.Contains(item))
                        continue;

                    inventory.RemoveItemWithoutDbDeletion(item);
                }

                eInventorySlot targetSlot = firstSlot;

                foreach (DbInventoryItem item in items)
                {
                    if (!inventory.AddItemWithoutDbAddition(targetSlot, item))
                        return false;

                    targetSlot++;
                }

                inventory.SaveIntoDatabase(player.InternalID);
            }
            finally
            {
                inventory.CommitChanges();
            }

            ICollection<DbInventoryItem> updatedItems = inventory.GetItemRange(firstSlot, lastSlot);
            player.Out.SendInventoryItemsUpdate(windowType, updatedItems.Count > 0 ? updatedItems : null);
            return true;
        }

        public static bool SortExternalVault(GamePlayer player, IGameInventoryObject vault)
        {
            if (player == null || vault == null)
                return false;

            if (!player.IsAlive)
                return false;

            if (vault is GameVault gameVault && (!gameVault.CanAddItems(player) || !gameVault.CanRemoveItems(player)))
                return false;

            lock (vault.Lock)
            {
                Dictionary<int, DbInventoryItem> currentItems = vault.GetClientInventory(player);

                if (currentItems == null || currentItems.Count == 0)
                    return false;

                List<DbInventoryItem> items = [.. currentItems.Values];
                List<DbInventoryItem> itemsToDelete = [];
                items = ConsolidateStacks(items, itemsToDelete);

                if (items.Count == 0)
                    return false;

                items.Sort(InventoryItemSortComparer.Instance);

                foreach (DbInventoryItem item in itemsToDelete)
                {
                    if (!GameInventoryObjectExtensions.DeleteItem(item))
                        return false;

                    vault.OnRemoveItem(player, item, item.SlotPosition);
                }

                var updatedItems = new Dictionary<int, DbInventoryItem>(items.Count);

                for (int i = 0; i < items.Count; i++)
                {
                    DbInventoryItem item = items[i];
                    int clientSlot = (int) vault.FirstClientSlot + i;
                    int newDbSlot = clientSlot - (int) vault.FirstClientSlot + vault.FirstDbSlot;

                    item.SlotPosition = newDbSlot;
                    item.OwnerID = vault.GetOwner(player);

                    if (!GameInventoryObjectExtensions.SaveItem(item))
                        return false;

                    updatedItems[clientSlot] = item;
                }

                if (vault is GameVault vaultObject)
                    vaultObject.OnItemManipulationError(player);

                player.Out.SendInventoryItemsUpdate(updatedItems, eInventoryWindowType.HouseVault);
            }

            return true;
        }

        private static List<DbInventoryItem> ConsolidateStacks(List<DbInventoryItem> items, List<DbInventoryItem> itemsToDelete)
        {
            var working = new List<DbInventoryItem>(items);

            for (int i = 0; i < working.Count; i++)
            {
                DbInventoryItem item = working[i];

                if (item == null || !item.IsStackable || item.Count <= 0)
                    continue;

                for (int j = i + 1; j < working.Count; j++)
                {
                    DbInventoryItem other = working[j];

                    if (other == null || !other.IsStackable || other.Count <= 0)
                        continue;

                    if (!string.Equals(item.Id_nb, other.Id_nb, StringComparison.Ordinal) ||
                        !string.Equals(item.Name, other.Name, StringComparison.Ordinal))
                        continue;

                    int space = item.MaxCount - item.Count;

                    if (space <= 0)
                        break;

                    int transfer = Math.Min(space, other.Count);
                    item.Count += transfer;
                    other.Count -= transfer;

                    if (other.Count <= 0)
                    {
                        itemsToDelete.Add(other);
                        working[j] = null;
                    }
                }
            }

            working.RemoveAll(item => item == null);
            return working;
        }

        private sealed class InventoryItemSortComparer : IComparer<DbInventoryItem>
        {
            public static readonly InventoryItemSortComparer Instance = new();

            public int Compare(DbInventoryItem x, DbInventoryItem y)
            {
                if (ReferenceEquals(x, y))
                    return 0;

                if (x == null)
                    return -1;

                if (y == null)
                    return 1;

                int slotCompare = GetEquipSlotSortKey(x).CompareTo(GetEquipSlotSortKey(y));

                if (slotCompare != 0)
                    return slotCompare;

                int subtypeCompare = CompareSubtype(x, y);

                if (subtypeCompare != 0)
                    return subtypeCompare;

                return string.Compare(x.Name, y.Name, StringComparison.OrdinalIgnoreCase);
            }

            private static int GetEquipSlotSortKey(DbInventoryItem item)
            {
                if (EquipSlotRank.TryGetValue((eInventorySlot) item.Item_Type, out int rank))
                    return rank;

                return NonEquipmentSlotRank;
            }

            private static int CompareSubtype(DbInventoryItem x, DbInventoryItem y)
            {
                bool xIsWeapon = GlobalConstants.IsWeapon(x.Object_Type);
                bool yIsWeapon = GlobalConstants.IsWeapon(y.Object_Type);
                bool xIsArmor = IsArmorType((eObjectType) x.Object_Type);
                bool yIsArmor = IsArmorType((eObjectType) y.Object_Type);

                if (xIsWeapon && yIsWeapon)
                {
                    int handCompare = GetWeaponHandPriority(x).CompareTo(GetWeaponHandPriority(y));

                    if (handCompare != 0)
                        return handCompare;

                    return x.Object_Type.CompareTo(y.Object_Type);
                }

                if (xIsArmor && yIsArmor)
                    return GetArmorMaterialSortKey((eObjectType) x.Object_Type).CompareTo(GetArmorMaterialSortKey((eObjectType) y.Object_Type));

                int objectTypeCompare = x.Object_Type.CompareTo(y.Object_Type);

                if (objectTypeCompare != 0)
                    return objectTypeCompare;

                return x.Hand.CompareTo(y.Hand);
            }

            private static bool IsArmorType(eObjectType type)
            {
                return type is >= eObjectType._FirstArmor and <= eObjectType._LastArmor or eObjectType.Shield;
            }

            private static int GetArmorMaterialSortKey(eObjectType type)
            {
                return type switch
                {
                    eObjectType.Cloth => 0,
                    eObjectType.Leather => 1,
                    eObjectType.Studded => 2,
                    eObjectType.Chain => 3,
                    eObjectType.Plate => 4,
                    eObjectType.Reinforced => 5,
                    eObjectType.Scale => 6,
                    eObjectType.GenericArmor => 7,
                    eObjectType.Shield => 8,
                    _ => 99,
                };
            }

            private static int GetWeaponHandPriority(DbInventoryItem item)
            {
                var slot = (eInventorySlot) item.Item_Type;

                if (slot == eInventorySlot.TwoHandWeapon || item.Hand == 1)
                    return 1;

                if (slot == eInventorySlot.LeftHandWeapon || item.Hand == 2)
                    return 2;

                return 0;
            }
        }
    }
}
