-- MageProcs: shared helpers.
-- Reads of game data go through here. WoW Forever runs the Midnight "secret values" rules:
-- in combat some API results are secrets that error when compared, added, tested or printed.
-- Every reader below checks for a secret *before* touching the value and returns nil when the
-- value can't be used, so callers only ever see plain numbers, strings and booleans.
local ADDON, ns = ...

local U = {}
ns.U = U
ns.ADDON = ADDON
ns.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"

local type, pcall, tostring, select = type, pcall, tostring, select
local floor = math.floor
local GetTime = GetTime

----------------------------------------------------------------------
-- Secret-safe values
----------------------------------------------------------------------
local isSecretValue = type(issecretvalue) == "function" and issecretvalue or nil
local isSecretTable = type(issecrettable) == "function" and issecrettable or nil

local function secret(v)
    if not isSecretValue then return false end
    local ok, s = pcall(isSecretValue, v)
    if not ok then return true end
    return s == true
end
U.IsSecret = secret

local function num(v)
    if secret(v) then return nil end
    if type(v) == "number" then return v end
    return nil
end
local function str(v)
    if secret(v) then return nil end
    if type(v) == "string" then return v end
    return nil
end
local function bool(v)
    if secret(v) then return nil end
    if type(v) == "boolean" then return v end
    return nil
end
-- A table that can be indexed: not a secret, not a secret table
local function tbl(v)
    if secret(v) or type(v) ~= "table" then return nil end
    if isSecretTable then
        local ok, s = pcall(isSecretTable, v)
        if not ok or s then return nil end
    end
    return v
end
U.num, U.str, U.bool, U.tbl = num, str, bool, tbl

-- Whether there is a value (a secret one too), without comparing it: on Forever `secret ~= nil`
-- is an error, while type() is allowed and gives the real type
function U.Has(v) return type(v) ~= "nil" end

-- For debug lines only: never hands a secret to tostring() (that errors on Forever)
function U.Describe(v)
    if v == nil then return "nil" end
    if secret(v) then return "secret" end
    local ok, t = pcall(tostring, v)
    return ok and t or "?"
end

----------------------------------------------------------------------
-- Chat output and the debug log
----------------------------------------------------------------------
local PREFIX = "|cffb48cffMageProcs|r "
function U.Print(msg)
    local frame = DEFAULT_CHAT_FRAME
    if frame then frame:AddMessage(PREFIX .. tostring(msg)) end
end

-- Debug lines are throttled twice: one line per key every 0.5 s, and at most 30 lines in
-- any 10 s window, so a long fight never floods the chat frame.
local lastByKey, windowStart, windowCount = {}, 0, 0
function U.Debug(key, fmt, ...)
    if not ns.debug then return end
    local now = GetTime()
    if key then
        local t = lastByKey[key]
        if t and now - t < 0.5 then return end
        lastByKey[key] = now
    end
    if now - windowStart > 10 then windowStart, windowCount = now, 0 end
    windowCount = windowCount + 1
    if windowCount > 30 then
        if windowCount == 31 then U.Print("|cff9d9d9d[debug]|r " .. ns.L.DEBUG_MUTED) end
        return
    end
    local ok, msg = pcall(string.format, fmt, ...)
    U.Print("|cff9d9d9d[debug]|r " .. (ok and msg or fmt))
end

----------------------------------------------------------------------
-- Errors in what runs every frame: caught, kept for a report, said once
----------------------------------------------------------------------
-- The game shows no Lua error unless asked, and keeps no log of them. What MageProcs runs every
-- frame inside the game's own frames (the Polymorph timer's Zzz, Fingers of Frost's x2) goes
-- through U.Guard: an error stops that part for the session (no flood of errors), one chat line
-- says so, and the error with where it happened is kept in the saved settings
-- (MageProcsDB.errors, in WTF\Account\<account>\SavedVariables\MageProcs.lua once the game
-- saves them: /reload or logging out). /mp errors prints them.
local MAX_ERRORS = 10
local saidPart = {}

local function Trace(err)
    local msg = tostring(err)
    if type(debugstack) == "function" then
        local ok, st = pcall(debugstack, 2, 10, 0)
        if ok and type(st) == "string" then msg = msg .. "\n" .. st end
    end
    return msg
end

-- goesOn: the part keeps running (U.Safe), rather than stopped for the session (U.Guard)
local function Keep(part, msg, goesOn)
    msg = (type(msg) == "string" and msg or U.Describe(msg)):sub(1, 2000)
    local first = msg:match("^[^\n]*") or msg
    local db = ns.db
    if db then
        if type(db.errors) ~= "table" then db.errors = {} end
        local found
        for _, e in ipairs(db.errors) do
            if e.part == part and type(e.msg) == "string" and e.msg:match("^[^\n]*") == first then found = e end
        end
        if found then
            found.count = (tonumber(found.count) or 0) + 1
        else
            if #db.errors >= MAX_ERRORS then table.remove(db.errors, 1) end
            db.errors[#db.errors + 1] = { part = part, msg = msg, count = 1, build = U.Build(),
                version = ns.version, at = (type(date) == "function" and date("%Y-%m-%d %H:%M")) or "?" }
        end
    end
    if not saidPart[part] then
        saidPart[part] = true
        local L = ns.L or {}
        local text = goesOn and L.ERROR_KEPT or L.ERROR_CAUGHT
        if text then U.Print(text:format(L["PART_" .. part] or part, first)) end
    end
end
function U.KeepError(part, msg, goesOn)
    pcall(Keep, part, msg, goesOn)       -- keeping it can never be an error of its own
end

-- Every script and callback the game calls (events, OnUpdate, timers, hooks) goes through here:
-- an error stays inside MageProcs, kept for /mp errors and said once in the chat, and never
-- reaches the game's error handler. 1.16.0 raised an error on every aura change of the player in
-- groups, dungeons and battlegrounds; each one went through the game's handler (and BugSack's,
-- with its stack and locals), many times a second: "LUA errors", and "Addon Profiler identifies
-- it as 2-3 orders of magnitude more CPU time than any other addon" (CurseForge, 3 Dec 2026). The
-- part keeps running: the next event or frame may well work. Costs one pcall when nothing fails
function U.Safe(part, fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok then U.KeepError(part, err, true) end
    end
end

-- fn(a, b); an error is kept (with where it happened) and said once. Whether it ran cleanly.
-- No closure on the way that works: it runs every frame.
function U.Guard(part, fn, a, b)
    local ok, err = pcall(fn, a, b)
    if ok then return true end
    -- Once more, to learn where it failed (it fails the same way)
    local _, trace = xpcall(function() fn(a, b) end, Trace)
    U.KeepError(part, trace or err)
    return false
end

----------------------------------------------------------------------
-- Spell data
----------------------------------------------------------------------
local C_Spell = C_Spell
local GetSpellInfoOld = GetSpellInfo        -- absent on Forever; kept as a fallback only
local GetSpellPowerCostOld = GetSpellPowerCost
local MANA = (Enum and Enum.PowerType and Enum.PowerType.Mana) or 0

-- A name once the client has it, kept (until the spellbook changes): the Cooldown Manager's icons
-- are matched by name on every check, each icon against each proc
local names = {}
function U.SpellName(id)
    if not id then return nil end
    local n = names[id]
    if n then return n end
    local ok
    if C_Spell and C_Spell.GetSpellName then ok, n = pcall(C_Spell.GetSpellName, id)
    elseif GetSpellInfoOld then ok, n = pcall(GetSpellInfoOld, id) end
    n = ok and str(n) or nil
    if n and n ~= "" then names[id] = n end
    return n
end

function U.SpellIcon(id)
    if not id then return nil end
    local ok, t
    if C_Spell and C_Spell.GetSpellTexture then ok, t = pcall(C_Spell.GetSpellTexture, id)
    elseif GetSpellTexture then ok, t = pcall(GetSpellTexture, id) end
    if not ok then return nil end
    return num(t) or str(t)
end

-- Asks the client to load a spell's data (names and icons may be missing right after login)
function U.RequestSpell(id)
    if id and C_Spell and C_Spell.RequestLoadSpellData then pcall(C_Spell.RequestLoadSpellData, id) end
end

-- Whether the player knows a spell. Forever has the Mainline functions; each is tried in turn.
local knownFns = {}
do
    local sb = C_SpellBook
    if sb and sb.IsSpellKnown then knownFns[#knownFns + 1] = sb.IsSpellKnown end
    if sb and sb.IsSpellInSpellBook then knownFns[#knownFns + 1] = sb.IsSpellInSpellBook end
    if IsPlayerSpell then knownFns[#knownFns + 1] = IsPlayerSpell end
    if IsSpellKnown then knownFns[#knownFns + 1] = IsSpellKnown end
end
function U.IsKnown(id)
    for i = 1, #knownFns do
        local ok, v = pcall(knownFns[i], id)
        if ok and bool(v) then return true end
    end
    return false
end

-- Highest known rank of a spell from a list of ranks (or alternatives), else the client's own
-- answer for the spell's name (covers a rank or ID that Forever added). Kept until the
-- spellbook changes: this runs on every check in combat.
local resolved = {}
function U.Resolve(list)
    local r = resolved[list]
    if r ~= nil then return r or nil end
    for i = #list, 1, -1 do
        if U.IsKnown(list[i]) then resolved[list] = list[i] return list[i] end
    end
    local name = U.SpellName(list[1])
    if name and C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, name)
        info = ok and tbl(info) or nil
        local id = info and num(info.spellID)
        if id and U.IsKnown(id) then resolved[list] = id return id end
    end
    resolved[list] = false
    return nil
end
function U.ForgetSpells()
    for k in pairs(resolved) do resolved[k] = nil end
    for k in pairs(names) do names[k] = nil end
end

-- Readings are kept for one detection pass, so a spell shared by several procs is read once
local pass = 0
local ctPass, ctVal, costPass, costVal = {}, {}, {}, {}
function U.NewPass() pass = pass + 1 end

-- Cast time in milliseconds (0 = instant), nil when it can't be read
function U.CastTime(id)
    if ctPass[id] == pass then return ctVal[id] or nil end
    local v
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, id)
        info = ok and tbl(info) or nil
        if info then v = num(info.castTime) end
    elseif GetSpellInfoOld then
        local ok, _, _, _, ct = pcall(GetSpellInfoOld, id)
        if ok then v = num(ct) end
    end
    ctPass[id], ctVal[id] = pass, v or false
    return v
end

-- Mana cost. A cost list without a mana entry means "free right now" (0); nil means the client
-- gave nothing usable (spell not loaded, or a secret).
local function readCost(id)
    local fn = (C_Spell and C_Spell.GetSpellPowerCost) or GetSpellPowerCostOld
    if not fn then return nil end
    local ok, costs = pcall(fn, id)
    if not ok then return nil end
    costs = tbl(costs)
    if not costs then return nil end
    local n = #costs
    for i = 1, n do
        local c = tbl(costs[i])
        if not c then return nil end
        local t = num(c.type)
        if t == nil then return nil end
        if t == MANA then
            local need = num(c.requiredAuraID)
            local has = bool(c.hasRequiredAura)
            if not need or need == 0 or has then
                return num(c.cost)
            end
        end
    end
    return 0
end
function U.ManaCost(id)
    if costPass[id] == pass then return costVal[id] or nil end
    local v = readCost(id)
    costPass[id], costVal[id] = pass, (v == nil) and false or v
    return v
end

-- Research probe: everything about one spell the client may show without secrets, into `out`
-- (reused, so a reading makes no garbage). Each field is a plain number or boolean, "secret"
-- when the client hid it, or nil when there is no such API or nothing came back. Not cached:
-- only the probe calls it, a few times a second at most, in combat.
local PROBE_FIELDS = { "castTime", "minRange", "maxRange", "icon", "cost", "overlayed", "usable", "noMana",
    "override", "castCount", "charges" }
U.PROBE_FIELDS = PROBE_FIELDS
local function plain(v)
    if secret(v) then return "secret" end       -- first: comparing a secret, even with nil, errors
    if v == nil then return nil end
    local t = type(v)
    if t == "number" or t == "boolean" then return v end
    return nil
end
local function call(fn, ...)
    if not fn then return false end
    return pcall(fn, ...)
end
local IsOverlayedFn = (C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed) or IsSpellOverlayed
function U.SpellProbe(id, out)
    for i = 1, #PROBE_FIELDS do out[PROBE_FIELDS[i]] = nil end
    local S = C_Spell or {}
    local ok, info = call(S.GetSpellInfo, id)
    if ok then
        if secret(info) then
            out.castTime = "secret"
        else
            info = tbl(info)
            if info then
                out.castTime, out.minRange, out.maxRange = plain(info.castTime), plain(info.minRange), plain(info.maxRange)
            end
        end
    end
    local tex
    ok, tex = call(S.GetSpellTexture, id)
    if ok then out.icon = plain(tex) end
    local cost = readCost(id)
    out.cost = cost
    local v, w
    ok, v = call(IsOverlayedFn, id)
    if ok then out.overlayed = plain(v) end
    ok, v, w = call(S.IsSpellUsable, id)
    if ok then out.usable, out.noMana = plain(v), plain(w) end
    ok, v = call(S.GetOverrideSpell, id)
    if ok then out.override = plain(v) end
    ok, v = call(S.GetSpellCastCount, id)
    if ok then out.castCount = plain(v) end
    ok, v = call(S.GetSpellCharges, id)
    if ok and v ~= nil then
        if secret(v) then out.charges = "secret"
        else
            v = tbl(v)
            if v then out.charges = plain(v.currentCharges) end
        end
    end
    return out
end

----------------------------------------------------------------------
-- Player state
----------------------------------------------------------------------
-- The game's addon restrictions (C_RestrictedActions, forever branch): besides combat, a dungeon
-- or raid encounter, a Mythic keystone, a PvP match (a battleground such as Alterac Valley) or a
-- map can put them on while the player is out of combat. While one is on, the game treats addons
-- as in combat: buffs are secret and nothing inside its aura containers' frames may be changed.
-- MageProcs read only the combat, so between pulls in a dungeon or anywhere in a battleground it
-- changed those frames, the game refused it with an error, and what the game drew of a proc
-- (Fingers of Frost) stopped until a reload (reported on 1.14.0: "can't see fingers of frost
-- procs in alterac valley", "sometimes it doesn't work in dungeons", "the fingers proc will error
-- and stop showing. just reload ui to fix"). Chat restrictions don't count: they lock nothing here.
local LOCKS = { "Combat", "Encounter", "ChallengeMode", "PvPMatch", "Map" }
function U.Restricted()
    local ra = C_RestrictedActions
    local active = ra and ra.IsAddOnRestrictionActive
    local types = Enum and Enum.AddOnRestrictionType
    if type(active) ~= "function" or type(types) ~= "table" then return false end
    for i = 1, #LOCKS do
        local t = types[LOCKS[i]]
        if t ~= nil then
            local ok, v = pcall(active, t)
            if ok and bool(v) then return true end
        end
    end
    return false
end

-- In combat, or under one of the game's addon restrictions: the game then hides the buffs and
-- refuses changes inside its frames, as in combat
function U.InCombat()
    if InCombatLockdown and InCombatLockdown() then return true end
    if UnitAffectingCombat then
        local ok, v = pcall(UnitAffectingCombat, "player")
        if ok and bool(v) then return true end
    end
    return U.Restricted()
end

-- A restriction coming on or going off is told to the frames that follow combat as if combat
-- began or ended (their PLAYER_REGEN_DISABLED / PLAYER_REGEN_ENABLED handlers), so whatever waits
-- for the end of a fight also waits for the end of an encounter or a battleground. Coming on:
-- during the game's event, when it still takes changes (as at PLAYER_REGEN_DISABLED). Going off:
-- a frame later (during the event the game says no restriction is on, whatever is), and only
-- when nothing else still locks
local lockFrames = {}
function U.FollowLocks(frame) lockFrames[#lockFrames + 1] = frame end
local function SendLock(event)
    for i = 1, #lockFrames do
        local f = lockFrames[i]
        local fn = f.GetScript and f:GetScript("OnEvent")
        if fn then
            local ok, err = pcall(fn, f, event)
            if not ok then U.KeepError("locks", err) end
        end
    end
end
U.SendLock = SendLock
local lockEv = CreateFrame("Frame")
pcall(lockEv.RegisterEvent, lockEv, "ADDON_RESTRICTION_STATE_CHANGED")
local SendUnlock = U.Safe("locks", function() if not U.InCombat() then SendLock("PLAYER_REGEN_ENABLED") end end)
lockEv:SetScript("OnEvent", U.Safe("locks", function(_, _, kind, state)
    local types = Enum and Enum.AddOnRestrictionType
    if types and kind == types.Chat then return end
    local states = Enum and Enum.AddOnRestrictionState
    local inactive = (states and states.Inactive) or 0
    if state ~= inactive then
        SendLock("PLAYER_REGEN_DISABLED")
    else
        C_Timer.After(0, SendUnlock)
    end
end))

-- A game setting that is on or off: true, false, or nil when it can't be read
local function CVarOn(name)
    local get = (C_CVar and C_CVar.GetCVar) or GetCVar
    if not get then return nil end
    local ok, v = pcall(get, name)
    if not ok or v == nil then return nil end
    return v == "1" or v == 1 or v == true
end

-- Switches a game setting on (out of combat only). true when the setting now says on
local function SwitchOn(name)
    local set = (C_CVar and C_CVar.SetCVar) or SetCVar
    if not set or U.InCombat() then return false end
    pcall(set, name, "1")
    return CVarOn(name) == true
end

-- Whether the game shows its own spell alerts (Interface > Combat). The procs only the game's
-- alert shows in combat need it on
function U.GameAlertsOn() return CVarOn("displaySpellActivationOverlays") end
function U.SwitchGameAlertsOn() return SwitchOn("displaySpellActivationOverlays") end

-- Whether the game's Cooldown Manager is on (Options > Gameplay Enhancements). Every proc's
-- buff is seen in combat through its Tracked Buffs (Detect.lua)
function U.CooldownManagerOn() return CVarOn("cooldownViewerEnabled") end
function U.SwitchCooldownManagerOn() return SwitchOn("cooldownViewerEnabled") end

-- The client build, the same all session (asked on every check: what was learned is per build)
local build
function U.Build()
    if build then return build end
    local _, b = GetBuildInfo()
    b = str(b)
    if b then build = b end
    return b or "?"
end

----------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------
function U.Clamp(v, lo, hi)
    if v < lo then return lo elseif v > hi then return hi end
    return v
end

function U.Round(v, step)
    step = step or 1
    return floor(v / step + 0.5) * step
end

-- "a, b, c" from the non-nil arguments, for debug lines
function U.Join(...)
    local out = ""
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if v ~= nil then out = (out == "") and tostring(v) or (out .. ", " .. tostring(v)) end
    end
    return out
end
