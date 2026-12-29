local _, ns = ...

-- Every string the player sees. Other locales override keys in files of
-- their own; a missing key falls back to this one.
local L = setmetatable({}, { __index = function(t, k) return k end })
ns.L = L

L["EXT_NAME"] = "TSM"
L["EXT_DESC"] = "TradeSkillMaster's groups, prices and crafting queue."
L["PROVIDER_LABEL"] = "TSM"
L["CATEGORY"] = "TSM"
L["DECOR_LABEL"] = "TSM price"
L["SETTINGS_HINT"] = "Which TSM price the rows show. Type @tsm in EasyFind for your groups."

L["OPT_SOURCE"] = "Price source"
L["OPT_SOURCE_TIP"] = "Any TSM custom price works too: /eftsm source <price>."
L["OPT_PRICES"] = "Prices on item rows"
L["OPT_PRICES_TIP"] = "On every item in EasyFind's results, not only TSM's."
L["OPT_QUEUE"] = "Crafting queue rows"
L["OPT_QUEUE_TIP"] = "The crafts queued in TSM, found by typing craft."

L["GROUP_ITEMS_FMT"] = "%d items"
L["GROUP_ITEM_FMT"] = "%d item"
L["QUEUE_FMT"] = "Craft x%d"
L["MATERIALS"] = "Materials"
L["LIST_TITLE"] = "Crafting materials"
L["LIST_ONE"] = "1 material for TSM's crafting queue"
L["LIST_FMT"] = "%d materials for TSM's crafting queue"
L["NOTE_CATEGORY"] = "TSM crafting"
L["FALLBACK_FMT"] = "No %s here, so the row shows the %s."
L["GROUP_SUBTEXT_FMT"] = "TSM: %s"
L["SOURCE_LISTED_FMT"] = "%d auctions listed"
L["SOURCE_FROM_FMT"] = "From %s"
L["SOURCE_MARKET_FMT"] = "Market value %s"

L["HINT_LIST_ITEMS"] = "List its items"
L["HINT_OPEN_LIST"] = "Open in Notes"
L["HINT_LINK"] = "Link in chat"
L["HINT_DRESS"] = "Try on"
L["HINT_GROUP"] = "Its group"
L["MENU_SHOW_GROUP"] = "Show its TSM group"
L["MENU_BANK_GET"] = "Get from the bank"
L["MENU_BANK_PUT"] = "Put in the bank"

L["SOURCE_SET_FMT"] = "Price source: %s."
L["SOURCE_BAD_FMT"] = "TSM rejects that price: %s"
L["STATUS_FMT"] = "Price source %s. %d groups, %d crafts queued."
L["USAGE"] = "/eftsm source <TSM price string>"
L["NEEDS_EASYFIND_FMT"] = "Needs EasyFind %s or later: update EasyFind."
L["NEWER_EASYFIND_FMT"] = "Update EasyFind to %s or later for the newest features of %s."
L["NOT_READY"] = "TSM's data is not available in this version, so its groups and prices are off."

L["OPT_CRAFT"] = "Craft cost on recipe rows"
L["CRAFT_MATS_FMT"] = "Mats %s"
L["CRAFT_PROFIT_FMT"] = "Mats %s, profit %s"
L["PROFIT_LABEL"] = "Profitable crafts"
L["CRAFT_LOSS_FMT"] = "Mats %s, loss %s"
L["CRAFT_PARTIAL_FMT"] = "Mats %s, %d without a price"
L["CRAFT_TOOLTIP_TITLE"] = "TSM: one craft"
L["CRAFT_PART_FMT"] = "%d x %s"
L["CRAFT_NO_PRICE"] = "no price"
L["CRAFT_SELLS"] = "Sells for, after the 5% cut"
L["CRAFT_SELLS_MANY_FMT"] = "%d made sell for, after the 5%% cut"
L["CRAFT_UNKNOWN_ITEM"] = "an item"
