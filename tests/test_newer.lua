-- Newer.lua: parts held back by the EasyFind installed are said in one
-- chat line a login, for every extension together, and never after a
-- reload. The call site (Crafts.Start) through the whole toc.
local H = require("Harness")

local tests = {}

local TITLE = H.Toc().Title
local WORDING = "Update EasyFind to %s or later for the newest features of %s."
local PREFIX = "|cff66ccffEasyFind:|r "

-- One game for every copy of the file loaded into it.
local function Game(loggedIn)
    local g = { printed = {}, frames = {}, timers = {}, now = 100, loggedIn = loggedIn,
                titles = { [H.ADDON] = TITLE, EasyFind_Other = "EasyFind [Other]" } }
    g.env = setmetatable({
        print = function(s) g.printed[#g.printed + 1] = s end,
        IsLoggedIn = function() return g.loggedIn == true end,
        GetTime = function() return g.now end,
        C_Timer = { After = function(sec, fn) g.timers[#g.timers + 1] = { at = g.now + sec, sec = sec, fn = fn } end },
        C_AddOns = { GetAddOnMetadata = function(addon, field)
            if field == "Title" then return g.titles[addon] end
        end },
        CreateFrame = function()
            local f = { events = {} }
            function f:RegisterEvent(e) self.events[e] = true end
            function f:UnregisterAllEvents() self.events = {} end
            function f:SetScript(_, fn) self.onEvent = fn end
            g.frames[#g.frames + 1] = f
            return f
        end,
    }, { __index = _G })
    -- A copy of the file as the addon named loads it.
    function g:load(addon, own)
        own = own or {}
        assert(loadfile(H.ROOT .. "/Newer.lua", "t", self.env))(addon or H.ADDON, own)
        return own
    end
    -- The world entered: a login, or a reload.
    function g:enter(initialLogin)
        self.loggedIn = true
        for _, f in ipairs(self.frames) do
            if f.events.PLAYER_ENTERING_WORLD then f:onEvent("PLAYER_ENTERING_WORLD", initialLogin, not initialLogin) end
        end
    end
    function g:advance(seconds)
        local stop = self.now + seconds
        while true do
            local due
            for i, t in ipairs(self.timers) do
                if t.at <= stop and (not due or t.at < self.timers[due].at) then due = i end
            end
            if not due then break end
            local t = table.remove(self.timers, due)
            self.now = t.at
            t.fn()
        end
        self.now = stop
    end
    function g:listening()
        local n = 0
        for _, f in ipairs(self.frames) do
            if next(f.events) then n = n + 1 end
        end
        return n
    end
    return g
end

function tests.loadedAndNeverCalled_noLine_whateverTheEventSays()
    for _, initialLogin in ipairs({ true, false }) do
        local g = Game()
        g:load()
        g:enter(initialLogin)
        H.assertEq(#g.timers, 0, "no timer")
        g:advance(60)
        H.assertEq(#g.printed, 0, "nothing said")
    end
end

function tests.calledBeforeTheLogin_oneLineEightSecondsAfterIt()
    local g = Game()
    local own = g:load()
    own.NeedsNewer("5.17.0")
    H.assertEq(#g.timers, 0, "no timer before the world loads")
    g:enter(true)
    H.assertEq(g:listening(), 0, "the frame listens to nothing afterwards")
    H.assertEq(#g.timers, 1, "one timer")
    H.assertEq(g.timers[1].sec, 8, "of 8 seconds")
    g:advance(7.9)
    H.assertEq(#g.printed, 0, "not yet")
    g:advance(0.1)
    H.assertEq(#g.printed, 1, "exactly one line")
    H.assertEq(g.printed[1], PREFIX .. WORDING:format("5.17.0", TITLE), "the version and the addon's title")
    g:advance(600)
    H.assertEq(#g.printed, 1, "and never again")
end

function tests.aReload_calledBeforeIt_noLine()
    local g = Game()
    local own = g:load()
    own.NeedsNewer("5.17.0")
    g:enter(false)
    H.assertEq(g:listening(), 0, "the frame listens to nothing afterwards")
    H.assertEq(#g.timers, 0, "no timer left pending that would print")
    g:advance(60)
    H.assertEq(#g.printed, 0, "nothing said")
end

function tests.aReload_calledAfterIt_noLine()
    local g = Game()
    local own = g:load()
    g:enter(false)
    g:advance(3)
    own.NeedsNewer("5.17.0")
    H.assertEq(#g.timers, 0, "no timer left pending that would print")
    g:advance(60)
    H.assertEq(#g.printed, 0, "nothing said")
end

function tests.calledInsideTheEightSeconds_theLineAtTheEighth()
    local g = Game()
    local own = g:load()
    g:enter(true)
    g:advance(3)
    own.NeedsNewer("5.17.0")
    H.assertEq(g.timers[1].sec, 5, "the rest of the 8 seconds")
    g:advance(5)
    H.assertEq(#g.printed, 1, "one line")
end

function tests.calledTwentySecondsAfterTheLogin_oneLineAtOnce()
    local g = Game()
    local own = g:load()
    g:enter(true)
    g:advance(20)
    H.assertEq(#g.printed, 0, "nothing while no extension asked")
    own.NeedsNewer("5.17.0")
    H.assertEq(#g.timers, 1, "one timer")
    H.assertEq(g.timers[1].sec, 0, "of 0 seconds")
    g:advance(0)
    H.assertEq(#g.printed, 1, "one line")
    H.assertEq(g.printed[1], PREFIX .. WORDING:format("5.17.0", TITLE), "with that title")
end

function tests.aCallAfterTheLine_nothingMore()
    local g = Game()
    local own = g:load()
    own.NeedsNewer("5.17.0")
    g:enter(true)
    g:advance(8)
    H.assertEq(#g.printed, 1, "the line")
    own.NeedsNewer("5.18.0")
    H.assertEq(#g.timers, 0, "no timer")
    g:advance(600)
    H.assertEq(#g.printed, 1, "nothing more")
end

function tests.twoExtensions_oneFrame_oneLine_bothTitles_theHigherVersion()
    for _, versions in ipairs({ { "5.17.0", "5.18.0" }, { "5.18.0", "5.17.0" }, { "5.9.0", "5.18.0" } }) do
        local g = Game()
        local own, other = g:load(), g:load("EasyFind_Other")
        H.assertEq(#g.frames, 1, "one frame for both")
        own.NeedsNewer(versions[1])
        other.NeedsNewer(versions[2])
        g:enter(true)
        H.assertEq(#g.timers, 1, "one timer for both")
        g:advance(60)
        H.assertEq(#g.printed, 1, "one line")
        H.assertEq(g.printed[1], PREFIX .. WORDING:format("5.18.0", TITLE .. ", EasyFind [Other]"),
            "both titles, the higher version")
    end
end

function tests.twoExtensions_theSecondAskingAfterTheLine_isNotSaid()
    local g = Game()
    local own, other = g:load(), g:load("EasyFind_Other")
    own.NeedsNewer("5.17.0")
    g:enter(true)
    g:advance(8)
    H.assertEq(g.printed[1], PREFIX .. WORDING:format("5.17.0", TITLE), "the first title alone")
    other.NeedsNewer("5.18.0")
    g:advance(600)
    H.assertEq(#g.printed, 1, "no second line")
end

function tests.theSameExtensionTwice_itsTitleOnce()
    local g = Game()
    local own = g:load()
    own.NeedsNewer("5.17.0")
    own.NeedsNewer("5.17.0")
    g:enter(true)
    own.NeedsNewer("5.17.0")
    H.assertEq(#g.timers, 1, "one timer")
    g:advance(60)
    H.assertEq(#g.printed, 1, "one line")
    H.assertEq(g.printed[1], PREFIX .. WORDING:format("5.17.0", TITLE), "its title once")
end

function tests.loadedWhenAlreadyLoggedIn_noFrame_noLineOnAnyCall()
    local g = Game(true)
    local own = g:load()
    H.assertEq(#g.frames, 0, "no frame")
    own.NeedsNewer("5.17.0")
    H.assertEq(#g.timers, 0, "no timer")
    g:advance(60)
    own.NeedsNewer("5.18.0")
    g:advance(60)
    H.assertEq(#g.printed, 0, "it cannot know how the session began")
end

function tests.tooOld_definesNothing_makesNoGlobal()
    local g = Game()
    local own = g:load(H.ADDON, { tooOld = true })
    H.assertNil(own.NeedsNewer, "no function")
    H.assertNil(rawget(g.env, "EasyFindNewerNeeded"), "no global")
    H.assertEq(#g.frames, 0, "no frame")
end

function tests.theLine_isTheExtensionsOwnString_elseEnglish()
    local ns = {}
    assert(loadfile(H.ROOT .. "/Locales/enUS.lua", "t", setmetatable({}, { __index = _G })))(H.ADDON, ns)
    H.assertEq(rawget(ns.L, "NEWER_EASYFIND_FMT"), WORDING, "the locale file holds it")
    local bare = setmetatable({}, { __index = function(_, k) return k end })
    local own = setmetatable({ NEWER_EASYFIND_FMT = "EasyFind %s: %s." }, getmetatable(bare))
    for want, L in pairs({ ["EasyFind 5.17.0: " .. TITLE .. "."] = own, [WORDING:format("5.17.0", TITLE)] = bare }) do
        local g = Game()
        g:load(H.ADDON, { L = L }).NeedsNewer("5.17.0")
        g:enter(true)
        g:advance(8)
        H.assertEq(g.printed[1], PREFIX .. want)
    end
end

-- ==== the call site: craft cost on recipe rows ==============================
-- EasyFind's craft slot came in API MINOR 21 (EasyFind 5.17.0).

function tests.craftCost_heldBackByEasyFindAlone_oneLineALogin()
    local w = H.load({ minor = 20, schematics = true }):login(7)
    local names, lines = w:newer()
    H.assertEq(table.concat(names, ","), TITLE, "asked once, by its title")
    H.assertEq(#lines, 0, "not before the eighth second")
    w:advance(1)
    lines = select(2, w:newer())
    H.assertEq(#lines, 1, "one line")
    H.assertEq(lines[1], PREFIX .. WORDING:format("5.17.0", TITLE))
    w:fire("PLAYER_ENTERING_WORLD", false, false)
    w:advance(3600)
    H.assertEq(#select(2, w:newer()), 1, "a zone change later: nothing more")
end

function tests.craftCost_heldBack_afterAReload_noLine()
    local w = H.load({ minor = 20, schematics = true }):reload(3600)
    H.assertEq(#select(2, w:newer()), 0, "nothing after a reload")
end

-- TSM's data loading late: the start, and the call, come seconds after the login.
function tests.craftCost_heldBack_tsmReadyLate_stillOneLine()
    local data = H.TsmData()
    data.loaded = false
    local w = H.load({ minor = 20, schematics = true, tsmData = data }):login(19)
    H.assertEq(#(w:newer()), 0, "TSM not started: nothing asked")
    data.loaded = true
    w:advance(2)
    local names, lines = w:newer()
    H.assertEq(table.concat(names, ","), TITLE, "asked at the start")
    H.assertEq(#lines, 1, "one line, at once")
    w:advance(3600)
    H.assertEq(#select(2, w:newer()), 1, "and no more")
end

function tests.craftCost_notHeldBackByEasyFind_nothingAsked()
    local data = H.TsmData()
    data.loaded = false
    for what, opts in pairs({
        ["the craft slot is there"] = { minor = 21, schematics = true },
        ["a client without recipe schematics"] = { minor = 20 },
        ["TradeSkillMaster not loaded"] = { minor = 20, schematics = true, tsm = false },
        ["TradeSkillMaster without its API"] = { minor = 20, schematics = true, strip = { "CraftingQueueIterator" } },
        ["TradeSkillMaster's data never loading"] = { minor = 20, schematics = true, tsmData = data },
        ["the craft cost switched off"] = { minor = 20, schematics = true, saved = { craftCost = false } },
    }) do
        local w = H.load(opts):login(3600)
        local names, lines = w:newer()
        H.assertEq(#names, 0, what .. ": no call")
        H.assertEq(#lines, 0, what .. ": no line")
    end
end

return H.runSuite("Newer", tests)
