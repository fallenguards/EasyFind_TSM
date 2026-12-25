-- Guard.lua: an EasyFind older than the one it names gets one chat line,
-- and every code file stops before it touches anything.
local H = require("Harness")

local tests = {}

local TITLE = H.Toc().Title
local OLDEST, OLDER = "4.2.0", "4.1.0"
local WORDING = "Needs EasyFind %s or later: update EasyFind."

local function Read(path)
    return (assert(H.Read(H.ROOT .. "/" .. path), path):gsub("\r\n", "\n"))
end

-- The extension's strings as its locale file sets them.
local function Locale()
    local ns = {}
    assert(loadfile(H.ROOT .. "/Locales/enUS.lua", "t", setmetatable({}, { __index = _G })))(H.ADDON, ns)
    return ns.L
end

-- own: the addon's table as the files before the guard left it.
local function RunGuard(version, loggedIn, own)
    local printed, frames = {}, {}
    local env = setmetatable({
        C_AddOns = { GetAddOnMetadata = function(addon, field)
            if addon == "EasyFind" and field == "Version" then return version end
            if addon == H.ADDON and field == "Title" then return TITLE end
        end },
        IsLoggedIn = function() return loggedIn end,
        print = function(s) printed[#printed + 1] = s end,
        CreateFrame = function()
            local f = { events = {} }
            function f:Hide() end
            function f:RegisterEvent(e) self.events[e] = true end
            function f:UnregisterAllEvents() self.events = {} end
            function f:SetScript(_, fn) self.onEvent = fn end
            frames[#frames + 1] = f
            return f
        end,
    }, { __index = _G })
    own = own or { L = Locale() }
    assert(loadfile(H.ROOT .. "/Guard.lua", "t", env))(H.ADDON, own)
    return own, printed, frames
end

local function CodeFiles()
    local out = {}
    local _, files = H.Toc()
    for _, file in ipairs(files) do
        if not (file:find("^Locales/") or file == "Guard.lua") then out[#out + 1] = file end
    end
    return out
end

function tests.anOlderEasyFind_oneLineNamingTheOldest()
    local own, printed, frames = RunGuard(OLDER, true)
    H.assertTrue(own.tooOld, "the files are told to stop")
    H.assertEq(#printed, 1, "logged in: the line at once")
    H.assertEq(printed[1], "|cff66ccff" .. TITLE .. ":|r " .. WORDING:format(OLDEST), "the addon and the version it needs")
    H.assertEq(#frames, 0, "nothing left waiting")
end

function tests.anOlderEasyFind_beforeTheLogin_theLineWaitsForIt()
    local own, printed, frames = RunGuard(OLDER, false)
    H.assertTrue(own.tooOld, "the files are told to stop")
    H.assertEq(#printed, 0, "no chat frame to print to yet")
    H.assertEq(#frames, 1, "one frame")
    H.assertTrue(frames[1].events.PLAYER_LOGIN, "waiting for the login")
    frames[1]:onEvent("PLAYER_LOGIN")
    H.assertEq(#printed, 1, "the line once")
    H.assertTrue(printed[1]:find(OLDEST, 1, true) ~= nil, printed[1])
    H.assertNil(next(frames[1].events), "and it listens no more")
end

function tests.anEasyFindWithNoApiTable_isToldToo()
    local own, printed = RunGuard("3.4.4", true)
    H.assertTrue(own.tooOld, "3.4.4")
    H.assertEq(#printed, 1, "the line")
end

function tests.theOldestAndNewer_runAsIs()
    for _, v in ipairs({ OLDEST, "4.3.0", "5.0.0", "5.16.2", "10.0.0", "@project-version@" }) do
        local own, printed, frames = RunGuard(v, true)
        H.assertNil(own.tooOld, v)
        H.assertEq(#printed, 0, v)
        H.assertEq(#frames, 0, v)
    end
    H.assertNil(RunGuard(nil, true).tooOld, "a version it cannot read never stops anything")
end

function tests.theLine_isTheExtensionsOwnString()
    H.assertEq(rawget(Locale(), "NEEDS_EASYFIND_FMT"), WORDING, "the locale file holds it")
    local L = setmetatable({ NEEDS_EASYFIND_FMT = "EasyFind %s, bitte." }, { __index = function(_, k) return k end })
    local _, printed = RunGuard(OLDER, true, { L = L })
    H.assertTrue(printed[1]:find("EasyFind " .. OLDEST .. ", bitte.", 1, true) ~= nil, "a locale's own words: " .. printed[1])
end

function tests.theLine_inEnglish_whenTheLocaleFileDidNotLoad()
    local _, printed = RunGuard(OLDER, true, {})
    H.assertTrue(printed[1]:find(WORDING:format(OLDEST), 1, true) ~= nil, "no table: " .. printed[1])
    local bare = setmetatable({}, { __index = function(_, k) return k end })
    _, printed = RunGuard(OLDER, true, { L = bare })
    H.assertTrue(printed[1]:find(WORDING:format(OLDEST), 1, true) ~= nil, "no key: " .. printed[1])
end

function tests.theOldestIsALineCIReads()
    H.assertTrue(Read("Guard.lua"):find('\nlocal MIN_EASYFIND = "' .. OLDEST:gsub("%.", "%%.") .. '"\n') ~= nil,
        "ci.yml reads the version from this line")
end

function tests.theGuardLoadsAfterTheLocales_beforeEveryCodeFile()
    local order = {}
    local _, files = H.Toc()
    for i, file in ipairs(files) do order[file] = i end
    H.assertTrue(order["Guard.lua"] ~= nil, "listed in the toc")
    for file, i in pairs(order) do
        if file:find("^Locales/") then H.assertTrue(i < order["Guard.lua"], file .. " before the guard") end
    end
    for _, file in ipairs(CodeFiles()) do
        H.assertTrue(order[file] > order["Guard.lua"], file .. " after the guard")
    end
end

-- A game where each file would run: EasyFind's API answers every name,
-- the host addon is loaded, the files before it left their tables.
local function Load(file, tooOld)
    local touched = {}
    local function Touch(what) touched[#touched + 1] = what end
    local api = setmetatable({ VERSION = 1, MINOR = 99 }, { __index = function(_, k)
        Touch("API." .. k)
        return function() end
    end })
    local env = setmetatable({
        EasyFind = { API = api },
        C_AddOns = { IsAddOnLoaded = function() return true end, GetAddOnMetadata = function() return TITLE end },
        IsLoggedIn = function() return false end,
        C_Item = {}, C_Timer = {}, SlashCmdList = {},
        CreateFrame = function()
            Touch("CreateFrame")
            return setmetatable({}, { __index = function() return function() end end })
        end,
    }, { __index = _G, __newindex = function(t, k, v)
        Touch("global " .. tostring(k))
        rawset(t, k, v)
    end })
    local own = { tooOld = tooOld, L = Locale(), Host = {} }
    local before = {}
    for k, v in pairs(own) do before[k] = v end
    local ok, err = pcall(assert(loadfile(H.ROOT .. "/" .. file, "t", env)), H.ADDON, own)
    H.assertTrue(ok, file .. ": " .. tostring(err))
    for k, v in pairs(own) do
        if before[k] ~= v then Touch("own." .. tostring(k)) end
    end
    return touched
end

function tests.everyCodeFile_stopsBeforeTouchingAnything()
    local files = CodeFiles()
    H.assertTrue(#files >= 2, "the code files: " .. #files)
    for _, file in ipairs(files) do
        H.assertTrue(#Load(file) > 0, file .. " runs in this game when EasyFind is new enough")
        H.assertEq(table.concat(Load(file, true), ", "), "", file .. " on an EasyFind too old")
    end
end

return H.runSuite("Guard", tests)
