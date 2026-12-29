-- Crafts.lua against a stand-in recipe API and price table: a recipe row's
-- reagent cost and the made item's price after the cut.
local source = debug.getinfo(1, "S").source:sub(2)
local ROOT = source:match("^(.-)tests[/\\]") or "./"

local market = { [2589] = 10, [2996] = 300, [2320] = 50, [4305] = 900 }
local vendor = { [2320] = 10 }
local recipes = {
    -- Bolt of Linen Cloth: 2 Linen Cloth, makes one.
    [2963] = { outputItemID = 2996, quantityMin = 1, reagentSlotSchematics = {
        { required = true, quantityRequired = 2, reagents = { { itemID = 2589 } } } } },
    -- Two choices in a slot, an optional slot, a vendor thread; makes two.
    [100] = { outputItemID = 4305, quantityMin = 2, reagentSlotSchematics = {
        { required = true, quantityRequired = 3, reagents = { { itemID = 2996 }, { itemID = 2589 } } },
        { required = true, quantityRequired = 1, reagents = { { itemID = 2320 } } },
        { required = false, quantityRequired = 1, reagents = { { itemID = 4305 } } } } },
    -- An enchant: no made item.
    [200] = { reagentSlotSchematics = { { required = true, quantityRequired = 1, reagents = { { itemID = 2589 } } } } },
    -- A reagent with no price.
    [300] = { outputItemID = 2996, reagentSlotSchematics = {
        { required = true, quantityRequired = 1, reagents = { { itemID = 2589 } } },
        { required = true, quantityRequired = 1, reagents = { { itemID = 9999 } } } } },
}
local env = setmetatable({}, { __index = _G })
local asked = 0
env.C_TradeSkillUI = { GetRecipeSchematic = function(id)
    asked = asked + 1
    local r = recipes[id]
    if not r then error("no recipe") end
    return r
end }
env.C_Item = { GetItemNameByID = function(id) return "item" .. id end, RequestLoadItemDataByID = function() end }
env.CreateFrame = function() return { SetScript = function() end, RegisterEvent = function() end, UnregisterEvent = function() end } end
env.C_Timer = { After = function(_, fn) fn() end }
env.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end

local decorators, db, ready = {}, {}, true
env.EasyFind = { API = { VERSION = 1, MINOR = 21, RegisterRowDecorator = function(def) decorators[#decorators + 1] = def end } }
local ns = { L = setmetatable({}, { __index = function(_, k) return k end }) }
ns.Host = { KEY = "tsm", DB = function() return db end, Coins = function(c) return tostring(c) end,
            Ready = function() return ready end,
            UnitPrice = function(id)
                local a, v = market[id], vendor[id]
                if a and v then return math.min(a, v) end
                return a or v
            end,
            MadePrice = function(id) return market[id] end }
assert(loadfile(ROOT .. "Crafts.lua", "t", env))("EasyFind_TSM", ns)
local Crafts = ns.Crafts

-- Another copy of the module: its own strings, EasyFind, client or saved
-- settings; with what it registered and the newer EasyFind it asked for.
local function Fresh(over)
    local made, newer = {}, {}
    local world = setmetatable({}, { __index = env })
    world.EasyFind = { API = { VERSION = 1, MINOR = over.minor or 21,
                               RegisterRowDecorator = function(def) made[#made + 1] = def end } }
    if over.noSchematics then world.C_TradeSkillUI = {} end
    local host = setmetatable({ DB = function() return over.db or {} end }, { __index = ns.Host })
    local space = { L = over.L or ns.L, Host = host, NeedsNewer = function(version) newer[#newer + 1] = version end }
    assert(loadfile(ROOT .. "Crafts.lua", "t", world))("EasyFind_TSM", space)
    return space.Crafts, made, newer
end

local pass, fail, failures = 0, 0, {}
local function check(name, fn)
    local ok, err = pcall(fn)
    if ok then
        pass = pass + 1
        print("  ok   " .. name)
    else
        fail = fail + 1
        failures[#failures + 1] = { name = name, err = err }
        print("  FAIL " .. name .. "\n       " .. tostring(err))
    end
end
local function eq(a, b, what) if a ~= b then error((what or "") .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end

print("== Crafts ==")

check("oneSlot_costAndProfitAfterTheCut", function()
    local c = Crafts.Cost(2963)
    eq(c.total, 20, "2 x 10")
    eq(c.made, math.floor(300 * 0.95), "one made, less 5%")
    eq(Crafts.Subtext({ professionRecipeID = 2963 }), "CRAFT_PROFIT_FMT", "a profit")
end)

check("slotChoices_theCheapest_vendorWhenLower_optionalLeftOut", function()
    local c = Crafts.Cost(100)
    eq(#c.parts, 2, "the optional slot is not a cost")
    eq(c.parts[1].itemID, 2589, "the cheaper choice")
    eq(c.total, 3 * 10 + 10, "3 x 10 and the vendor's 10 over the market's 50")
    eq(c.made, math.floor(900 * 2 * 0.95), "two made")
end)

check("noMadeItem_matsOnly", function()
    eq(Crafts.Cost(200).made, nil, "an enchant makes no item")
    eq(Crafts.Subtext({ professionRecipeID = 200 }), "CRAFT_MATS_FMT", "mats alone")
end)

check("unpricedReagent_saysHowMany", function()
    eq(Crafts.Cost(300).missing, 1, "one without a price")
    eq(Crafts.Subtext({ professionRecipeID = 300 }), "CRAFT_PARTIAL_FMT", "partial")
end)

check("noPricesAtAll_saysNothing", function()
    local kept = market[2589]
    market[2589] = nil
    Crafts.Forget()
    eq(Crafts.Subtext({ professionRecipeID = 200 }), nil, "a realm with no market data")
    market[2589] = kept
    Crafts.Forget()
end)

check("aLoss_saysLoss", function()
    market[2996] = 1
    Crafts.Forget()
    eq(Crafts.Subtext({ professionRecipeID = 2963 }), "CRAFT_LOSS_FMT", "sells under its mats")
    market[2996] = 300
    Crafts.Forget()
end)

check("cached_untilForgotten_schematicReadOnce", function()
    local before = asked
    Crafts.Cost(2963)
    Crafts.Cost(2963)
    eq(asked, before, "cost and schematic both kept")
    market[2589] = 20
    Crafts.Forget()
    eq(Crafts.Cost(2963).total, 40, "new prices read after Forget")
    eq(asked, before, "the schematic is never asked again")
    market[2589] = 10
    Crafts.Forget()
end)

check("unknownRecipe_nothing", function()
    eq(Crafts.Cost(424242), nil, "no recipe")
    eq(Crafts.Subtext({ professionRecipeID = 424242 }), nil, "no subtext")
end)

check("applies_recipeRowsOnly_theSwitch_andTheHostReady", function()
    eq(Crafts.Applies({ professionRecipeID = 2963 }), true, "a recipe row")
    eq(Crafts.Applies({ itemID = 2589 }), false, "an item row")
    db.craftCost = false
    eq(Crafts.Applies({ professionRecipeID = 2963 }), false, "switched off")
    db.craftCost = nil
    ready = false
    eq(Crafts.Applies({ professionRecipeID = 2963 }), false, "its prices not up yet")
    ready = true
end)

check("tooltip_eachPartAndTheSale", function()
    local lines = {}
    local tip = { AddLine = function(_, t) lines[#lines + 1] = t end,
                  AddDoubleLine = function(_, l, r) lines[#lines + 1] = l .. "=" .. r end }
    Crafts.Tooltip({ professionRecipeID = 100 }, nil, tip)
    eq(#lines, 5, "a gap, the title, two parts, the sale")
    eq(lines[5], "CRAFT_SELLS_MANY_FMT=" .. math.floor(900 * 2 * 0.95), "two made")
end)

check("noPriceOfItsOwn_leavesTheRowToAnotherExtension", function()
    local kept = market[2589]
    market[2589] = nil
    Crafts.Forget()
    eq(Crafts.Applies({ professionRecipeID = 200 }), false, "no reagent priced here")
    eq(Crafts.Applies({ professionRecipeID = 300 }), false, "nor on a recipe of two")
    market[2589] = kept
    Crafts.Forget()
    eq(Crafts.Applies({ professionRecipeID = 300 }), true, "one reagent priced: it speaks")
    eq(Crafts.Applies({ professionRecipeID = 424242 }), false, "no such recipe")
end)

check("shippedStrings_formatWithTheirArguments", function()
    local shipped = {}
    assert(loadfile(ROOT .. "Locales/enUS.lua", "t", env))("EasyFind_TSM", shipped)
    for key, text in pairs(shipped.L) do
        if key:find("_FMT$") then
            eq(text:gsub("%%[ds%%]", ""):find("%", 1, true), nil, key .. " has a bare percent sign")
        end
    end
    local C = Fresh({ L = shipped.L })
    local lines = {}
    local tip = { AddLine = function(_, t) lines[#lines + 1] = t end,
                  AddDoubleLine = function(_, l, r) lines[#lines + 1] = l .. "=" .. r end }
    C.Tooltip({ professionRecipeID = 100 }, nil, tip)
    eq(lines[3], "3 x item2589=30", "a part")
    eq(lines[5], "2 made sell for, after the 5% cut=" .. math.floor(900 * 2 * 0.95), "two made")
    eq(C.Subtext({ professionRecipeID = 2963 }), "Mats 20, profit 265", "a profit")
    eq(C.Subtext({ professionRecipeID = 200 }), "Mats 10", "mats alone")
    eq(C.Subtext({ professionRecipeID = 300 }), "Mats 10, 1 without a price", "partial")
end)

check("olderEasyFind_noCraftCost_asksForTheNewerOne", function()
    local C, made, newer = Fresh({ minor = 20 })
    eq(C.Available(), false, "the craft slot came in MINOR 21")
    eq(#newer, 0, "nothing asked before the start")
    C.Start()
    eq(#made, 0, "no decorator: two price extensions would both speak")
    eq(table.concat(newer, ","), "5.17.0", "the EasyFind with the craft slot, asked for once")
end)

check("olderEasyFind_craftCostSwitchedOff_asksNothing", function()
    local C, made, newer = Fresh({ minor = 20, db = { craftCost = false } })
    C.Start()
    eq(#made, 0, "no decorator")
    eq(#newer, 0, "a part the player turned off is not missed")
end)

check("clientWithoutSchematics_noCraftCost_asksNothing", function()
    for _, minor in ipairs({ 20, 21 }) do
        local C, made, newer = Fresh({ noSchematics = true, minor = minor })
        eq(C.Available(), false, "Classic Era, TBC and Mists have no recipe schematics")
        C.Start()
        eq(#made, 0, "no decorator")
        eq(#newer, 0, "no EasyFind brings the part to this client")
    end
end)

check("start_oneDecorator_inTheCraftSlot", function()
    local _, made, newer = Fresh({})
    eq(#made + #newer, 0, "nothing registered or asked at file load")
    eq(Crafts.Available(), true, "MINOR 21 and the client's schematics")
    Crafts.Start()
    eq(#decorators, 2, "the cost and the @profit list")
    eq(decorators[1].extension, "tsm", "under the extension")
    eq(decorators[1].id, "tsmCraft", "its own id beside the price slot")
    eq(decorators[1].slot, "craft", "one extension's cost shows")
    local profit = decorators[2]
    eq(profit.id, "profit", "the scope's id, shared by the price extensions")
    eq(profit.extension, "tsm", "under the extension")
    eq(profit.aliases[1], "profit", "@profit")
    eq(profit.slot, nil, "no slot: it paints nothing of its own")
    eq(profit.browse == Crafts.Profitable and profit.sortKey == Crafts.Profit, true, "lists what gains, the most first")
end)

check("profit_isTheGainAfterTheCut_andOnlyGainsAreListed", function()
    local C = Fresh({})
    local gain = C.Profit({ professionRecipeID = 2963 })
    eq(type(gain) == "number" and gain > 0, true, "a recipe that sells over its mats")
    eq(C.Profitable({ professionRecipeID = 2963 }), true, "listed")
    eq(C.Profitable({ professionRecipeID = 2963, otherProfession = true }), false, "another character's recipe is not")
    eq(C.Profit({ professionRecipeID = 200 }), nil, "no price for what it makes: no gain to rank")
    eq(C.Profitable({ professionRecipeID = 200 }), false, "not listed")
    eq(C.Profit({ professionRecipeID = 424242 }), nil, "a recipe with no schematic")
end)

print(string.format("%d passed, %d failed", pass, fail))
return { pass = pass, fail = fail, failures = failures }
