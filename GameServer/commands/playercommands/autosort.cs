using DOL.GS.PacketHandler;
using DOL.Language;

namespace DOL.GS.Commands
{
    [CmdAttribute(
        "&autosort",
        ePrivLevel.Player,
        "Sort items in a container by equipment slot, item type, and name.",
        "/autosort backpack - Sort your backpack (default)",
        "/autosort vault - Sort your personal vault",
        "/autosort house - Sort the housing vault you currently have open",
        "/autosort account - Sort the account vault page you currently have open")]
    public class AutosortCommandHandler : AbstractCommandHandler, ICommandHandler
    {
        public void OnCommand(GameClient client, string[] args)
        {
            if (ServerProperties.Properties.DISABLED_COMMANDS.Contains("/autosort"))
                return;

            GamePlayer player = client.Player;

            if (player == null)
                return;

            if (IsSpammingCommand(player, "autosort"))
                return;

            if (!player.IsAlive)
            {
                client.Out.SendMessage(
                    LanguageMgr.GetTranslation(client.Account.Language, "Scripts.Players.Autosort.Dead"),
                    eChatType.CT_System,
                    eChatLoc.CL_SystemWindow);
                return;
            }

            string target = args.Length < 2 ? "backpack" : args[1].ToLower();
            bool sorted;

            switch (target)
            {
                case "backpack":
                case "pack":
                case "inv":
                case "inventory":
                    sorted = SortBackpack(player);
                    break;
                case "vault":
                case "pvault":
                    sorted = SortPersonalVault(player);
                    break;
                case "house":
                case "housing":
                case "hvault":
                    if (!TrySortHouseVault(client, player, out sorted))
                        return;
                    break;
                case "account":
                case "avault":
                    if (!TrySortAccountVault(client, player, out sorted))
                        return;
                    break;
                default:
                    DisplaySyntax(client);
                    return;
            }

            string messageKey = sorted
                ? "Scripts.Players.Autosort.Success"
                : "Scripts.Players.Autosort.NothingToSort";

            client.Out.SendMessage(
                LanguageMgr.GetTranslation(client.Account.Language, messageKey),
                eChatType.CT_System,
                eChatLoc.CL_SystemWindow);
        }

        private static bool SortBackpack(GamePlayer player)
        {
            return InventorySorter.SortPlayerContainer(
                player,
                eInventorySlot.FirstBackpack,
                eInventorySlot.LastBackpack,
                eInventoryWindowType.Inventory);
        }

        private static bool SortPersonalVault(GamePlayer player)
        {
            return InventorySorter.SortPlayerContainer(
                player,
                eInventorySlot.FirstVault,
                eInventorySlot.LastVault,
                eInventoryWindowType.PlayerVault);
        }

        private static bool TrySortHouseVault(GameClient client, GamePlayer player, out bool sorted)
        {
            if (player.ActiveInventoryObject is not GameHouseVault vault || vault is AccountVault)
            {
                client.Out.SendMessage(
                    LanguageMgr.GetTranslation(client.Account.Language, "Scripts.Players.Autosort.NoHouseVault"),
                    eChatType.CT_System,
                    eChatLoc.CL_SystemWindow);
                sorted = false;
                return false;
            }

            if (!vault.CanView(player))
            {
                client.Out.SendMessage(
                    LanguageMgr.GetTranslation(client.Account.Language, "Scripts.Players.Autosort.NoPermission"),
                    eChatType.CT_System,
                    eChatLoc.CL_SystemWindow);
                sorted = false;
                return false;
            }

            sorted = InventorySorter.SortExternalVault(player, vault);
            return true;
        }

        private static bool TrySortAccountVault(GameClient client, GamePlayer player, out bool sorted)
        {
            if (player.ActiveInventoryObject is not AccountVault vault)
            {
                client.Out.SendMessage(
                    LanguageMgr.GetTranslation(client.Account.Language, "Scripts.Players.Autosort.NoAccountVault"),
                    eChatType.CT_System,
                    eChatLoc.CL_SystemWindow);
                sorted = false;
                return false;
            }

            sorted = InventorySorter.SortExternalVault(player, vault);
            return true;
        }
    }
}
