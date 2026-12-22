-- MageProcs: the signals each proc can be read from.
--
-- On Forever the player's buffs are secret in combat and the combat log is closed to addons,
-- so a proc is read from what it changes in data the client still shows:
--   * the cast time of the spell it speeds up   (C_Spell.GetSpellInfo .castTime)
--   * the mana cost of the spell it makes free  (C_Spell.GetSpellPowerCost)
--   * the game's own spell alert, when Blizzard defined one (overlay events / IsSpellOverlayed)
--   * the game's Cooldown Manager, whose Tracked Buffs see the buff in combat
--   * the buff itself, out of combat only (C_UnitAuras)
--
-- In-combat detectors return  state, stacks, detail
--   state  true = active · false = not active · "hold" = can't tell right now, keep the last
--          answer · nil = this path can't work here (spells unknown or unreadable)
--   detail a text for the debug log, only built when asked
local _, ns = ...
local U = ns.U

local Detect = {}
ns.Detect = Detect

local floor = math.floor
local pcall = pcall
local Resolve, CastTime, ManaCost = U.Resolve, U.CastTime, U.ManaCost
local num, str, bool, tbl, IsSecret = U.num, U.str, U.bool, U.tbl, U.IsSecret

----------------------------------------------------------------------
-- In-combat paths
----------------------------------------------------------------------

-- How many stacks a cast-time ratio means, each stack taking "step" off. The game may add the
-- stacks up (3 x 25 % = 0.25) or multiply them (0.75 ^ 3 = 0.42): both are tried, and the one
-- whose whole number of stacks lands closer to the reading wins (0.42 is 3 stacks, not 2)
local function StacksFromRatio(rel, step)
    local nAdd = floor((1 - rel) / step + 0.5)
    if rel <= 0 or step >= 1 then return nAdd end
    local nMul = floor(math.log(rel) / math.log(1 - step) + 0.5)
    local errAdd = math.abs((1 - nAdd * step) - rel)
    local errMul = math.abs((1 - step) ^ nMul - rel)
    return errMul < errAdd and nMul or nAdd
end
Detect.StacksFromRatio = StacksFromRatio

-- The target spell casts faster than usual, compared with spells the proc doesn't touch, so
-- that haste (which speeds up all of them) never counts. The usual ratio to each reference is
-- the highest one seen (the proc only lowers it), learned again when ranks or talents change.
-- With two references both must agree: something that changes one reference alone (an item
-- that speeds up Fireball only, then comes off) can't pass for the proc.
function Detect.castRatio(p, m, wantDetail)
    local d = p.detect
    local tId = Resolve(d.target)
    if not tId then return nil end
    local tct = CastTime(tId)
    if not tct then return nil end
    if m.target ~= tId then m.target = tId; m.base = {} end
    if tct <= 0 then
        -- The target instant. With every reference instant too it is Presence of Mind: keep
        -- the last answer. With a reference still slow, only the proc can do it ("Hot Streak":
        -- an instant Pyroblast), once the target's usual speed has been seen.
        if not next(m.base) then return "hold" end
        for i = 1, #d.refs do
            local id = Resolve(d.refs[i])
            local rct = id and CastTime(id)
            if rct and rct > 0 then
                return true, p.maxStacks or 1, wantDetail and ("instant, spell %d still %d ms"):format(id, rct) or nil
            end
        end
        return "hold"
    end
    local used, topRel, below, detail = 0, nil, true, nil
    for i = 1, #d.refs do
        local id = Resolve(d.refs[i])
        local rct = id and CastTime(id)
        if rct and rct > 0 then
            local ratio = tct / rct
            local base = m.base[id]
            if not base or ratio > base then base = ratio; m.base[id] = ratio end
            local rel = ratio / base
            used = used + 1
            -- An item that once sped up a reference alone left its usual ratio too high, which
            -- only lowers the reading: the stacks come from the highest one
            if not topRel or rel > topRel then topRel = rel end
            if rel >= d.threshold then below = false end
            if wantDetail then
                detail = (detail and detail .. "; " or "") .. ("cast-time %d/%d ms = %.2f, usual %.2f"):format(tct, rct, ratio, base)
            end
            if used >= 2 then break end
        end
    end
    if used == 0 then return "hold" end         -- nothing to compare with (every cast instant)
    if below then
        local stacks = StacksFromRatio(topRel, d.step)
        if p.maxStacks then stacks = U.Clamp(stacks, 1, p.maxStacks) elseif stacks < 1 then stacks = 1 end
        return true, stacks, detail
    end
    return false, nil, detail
end

-- Every checked spell reads 0 (read with reader), after each was seen above 0. Every checked
-- spell is read each time, so each one's usual value is known before the proc comes.
local function allZero(d, m, reader, wantDetail, what)
    local count, zero, positive = 0, 0, nil
    for i = 1, #d.spells do
        local id = Resolve(d.spells[i])
        local v = id and reader(id)
        if v then
            count = count + 1
            if v > 0 then
                m.seen[id] = true
                positive = positive or id
            elseif m.seen[id] then
                zero = zero + 1
            end
            if count >= d.check then break end
        end
    end
    if count == 0 then return nil end
    if positive then
        return false, nil, wantDetail and ("%s > 0 (spell %d)"):format(what, positive) or nil
    end
    if zero >= d.need then
        return true, nil, wantDetail and ("%s 0 on %d spells"):format(what, zero) or nil
    end
    return "hold"
end

-- Every checked spell is instant (Presence of Mind)
function Detect.zeroCast(p, m, wantDetail)
    return allZero(p.detect, m, CastTime, wantDetail, "cast time")
end

-- Every checked damage spell is free (Clearcasting)
function Detect.zeroCost(p, m, wantDetail)
    return allZero(p.detect, m, ManaCost, wantDetail, "mana cost")
end

-- The target spell is free while other damage spells still cost mana. When everything is
-- free (Clearcasting) this path can't tell, and keeps its last answer.
function Detect.freeTarget(p, m, wantDetail)
    local d = p.detect
    local tId = Resolve(d.target)
    local tc = tId and ManaCost(tId)
    if not tc then return nil end
    if tc > 0 then
        m.seen[tId] = true
        return false, nil, wantDetail and ("mana cost %d"):format(tc) or nil
    end
    if not m.seen[tId] then return "hold" end
    for i = 1, #d.refs do
        local id = Resolve(d.refs[i])
        local c = id and ManaCost(id)
        if c and c > 0 then
            return true, nil, wantDetail and ("free, spell %d still costs %d"):format(id, c) or nil
        end
    end
    return "hold"
end

-- Stacks built by your own casts (Arcane Blast on the 15 Oct 2026 build): every cast adds one,
-- up to maxStacks. Nothing about them is readable in combat, so the casts are counted as they
-- happen (Detect.OnStackCast). When they end is a model: the patch notes said "15 s from the
-- first one", players saw the buff outlast that (CurseForge, 1.8.0: "the timer is not in sync"),
-- as most stacking buffs renew their time with each stack. So the time runs from the last cast,
-- unless the buff read out of combat showed, on this client build, that it runs from the first
-- (Detect.SyncStacks, ns.CastModel). The buff (out of combat) and the Cooldown Manager correct
-- the count and end it (Engine.lua).
local CAST_LEARN = 0.6     -- seconds after a cast before the buff is trusted to show it

-- Where the time runs from: as the buff showed on this build, else as the proc says (Arcane
-- Blast: "first", 1.15.0), else the last cast
local function Model(p)
    if p.detect and p.detect.fixed then return "first" end
    return ns.CastModel(p.key) or (p.detect and p.detect.from) or "last"
end
Detect.CastFrom = Model

-- When the stacks end: the duration after the last cast, or after the first one
function Detect.StackEnd(p, m, d)
    local from = (Model(p) == "first") and m.castStart or (m.castLast or m.castStart)
    return from + d
end

function Detect.ResetStacks(m)
    m.castStart, m.castLast, m.castCount, m.castSeq, m.pathExp, m.pathDur = nil, nil, nil, nil, nil, nil
end

-- A cast at the very end of the window can't be told from the count alone: in combat logs
-- (Arcane Blast Bar, 256 windows) the debuff's lifetime as the client saw it ran 17.90 to 18.13 s,
-- so a cast there may add a stack to the ending debuff or start a new one. The debuff is hidden in
-- combat, but which kinds of change the player's UNIT_AURA payloads carry in the cast's frame are
-- not: a stack added shows as an aura updated, a new debuff as one added with nothing updated.
-- Only casts this close to the end are judged, so another aura changing in that very frame is rare
local EDGE = 0.25
Detect.EDGE = EDGE

-- The kinds of change the player's UNIT_AURA payloads carried in this frame (they add up)
local shape = { at = -1, added = false, updated = false, full = false }
Detect.auraShape = shape
local function Present(v)
    if IsSecret(v) then return true end            -- there, though its contents are hidden (asked first:
    if v == nil then return false end              -- a secret compared, even with nil, is an error)
    if type(v) == "table" then return next(v) ~= nil end
    return v ~= false
end
-- In a group, a dungeon or a battleground the payload's fields may be secrets (isFullUpdate a
-- secret boolean): a secret is never compared, only asked about with IsSecret first. Whatever the
-- payload holds, nothing here may stop the UNIT_AURA handler that calls it (1.16.0 did: the
-- alerts stopped following the auras there)
local function ReadShape(info)
    local added, updated = Present(info.addedAuras), Present(info.updatedAuraInstanceIDs)
    local full = info.isFullUpdate
    if IsSecret(full) then full = true else full = (full == true) end
    return added, updated, full
end
function Detect.OnAuraShape(info)
    if type(info) ~= "table" or IsSecret(info) then return end
    local now = GetTime()
    if shape.at ~= now then shape.at, shape.added, shape.updated, shape.full = now, false, false, false end
    local ok, added, updated, full = pcall(ReadShape, info)
    if not ok then shape.full = true return end
    if added then shape.added = true end
    if updated then shape.updated = true end
    if full then shape.full = true end
end

function Detect.OnStackCast(p, m, now)
    local d = ns.Duration(p.key)
    if not d then return end
    m.edge = nil
    local ending = m.castStart and Detect.StackEnd(p, m, d)
    if ending and now >= ending then m.endedAt = ending end
    if p.detect.fixed then
        if ending and now < ending and ending - now <= EDGE then
            m.edge = { at = now, fresh = false }       -- counted onto the ending window
        elseif (not ending or now >= ending) and m.endedAt and now - m.endedAt <= EDGE then
            m.edge = { at = now, fresh = true }        -- counted as a new window
        end
    end
    if not m.castStart or now >= ending then
        m.castStart, m.castCount, m.castSeq = now, 0, true   -- castSeq: every time here is a cast seen
    end
    m.castCount = math.min(m.castCount + 1, p.maxStacks or 1)
    m.castLast = now
end

-- On the frame after an edge cast: its frame's aura payloads, taken as a whole, settle it. Only
-- while the debuff can't be read (out of combat it is the truth, Detect.SyncStacks). Returns what
-- it decided (for the debug log and the tests), or nil when nothing was waiting
function Detect.SettleEdge(p, m)
    local e = m.edge
    if not e then return nil end
    m.edge = nil
    if Detect.AurasReadable(ns.inCombat) then return "the debuff can be read: it decides" end
    if shape.at ~= e.at or shape.full then return "no aura change seen in the cast's frame: kept" end
    local decided = "kept"
    if e.fresh and shape.updated then
        -- It stacked onto the debuff that was ending: the stacks go with it
        Detect.ResetStacks(m)
        decided = "stacked on an ending debuff: cleared"
    elseif not e.fresh and shape.added and not shape.updated then
        -- A new debuff: one stack, a new 18 s from this cast
        m.castStart, m.castLast, m.castCount, m.castSeq = e.at, e.at, 1, true
        decided = "a new debuff: 1 stack, its 18 s from this cast"
    end
    if ns.debug then U.Debug(nil, "%s: a cast at the end of the window: %s", ns.Info(p.key).name, decided) end
    return decided
end

function Detect.castStacks(p, m, wantDetail)
    if not Resolve(p.detect.spells) then return nil end
    local d = ns.Duration(p.key)
    if not (d and m.castStart) then
        Detect.ResetStacks(m)
        return false
    end
    local e = Detect.StackEnd(p, m, d)
    if GetTime() >= e then
        m.endedAt = e
        Detect.ResetStacks(m)
        return false
    end
    m.pathExp, m.pathDur = e, d
    return true, m.castCount, wantDetail and ("%d cast(s), %.1f s left"):format(m.castCount, e - GetTime()) or nil
end

-- A spell's cooldown (kind "cooldown"). Whether the spell is on its cooldown is never secret
-- (C_Spell.GetSpellCooldown: isActive and isOnGCD are NeverSecret on Forever), so it is read in
-- combat too; the global cooldown alone doesn't count. When it ends is readable out of combat
-- only: m.cdExp then, else nil (the game's own Cooldown widget counts it, Alerts.lua). Returns
-- whether the alert is to show: the spell ready, ("cooldown") on its cooldown, or ("flash") for
-- a few seconds once it is ready again (asked for on CurseForge, 1.12.0: "momentarily after the
-- cooldown ends"): only when it was seen on its cooldown and then not, so never at login.
local GetCooldown = C_Spell and C_Spell.GetSpellCooldown
function Detect.ready(p, m, wantDetail)
    local id = Resolve(p.detect.spells)
    if not (id and GetCooldown) then m.cdId = nil return nil end
    local ok, info = pcall(GetCooldown, id)
    info = ok and tbl(info) or nil
    if not info then return nil end
    local active, gcd = bool(info.isActive), bool(info.isOnGCD)
    local start, dur = num(info.startTime), num(info.duration)
    if active == nil then          -- a client without isActive: from the numbers, when readable
        if not (start and dur) then return nil end
        active = start > 0 and dur > 0
        if gcd == nil then gcd = dur <= 1.5 end
    end
    local onCd = active and not gcd
    -- Ready again: seen on its cooldown before, not now
    if onCd then m.readyAt = nil elseif m.onCd then m.readyAt = GetTime() end
    m.cdId, m.onCd = id, onCd
    if onCd and start and dur and start > 0 and dur > 0 then m.cdExp, m.cdDur = start + dur, dur else m.cdExp, m.cdDur = nil, nil end
    local detail = wantDetail and (onCd and ("on its cooldown%s"):format(m.cdExp and (", %.1f s left"):format(m.cdExp - GetTime()) or "") or "ready") or nil
    local cfg = ns.Cfg(p.key)
    if cfg.cdShow == "cooldown" then
        m.pathExp, m.pathDur = m.cdExp, m.cdDur
        return onCd, nil, detail
    end
    m.pathExp, m.pathDur = nil, nil
    if cfg.cdShow == "flash" then
        -- Its end: Engine.lua wakes a check then (out of combat; in combat checks run anyway)
        m.flashUntil = m.readyAt and (m.readyAt + cfg.cdFlash) or nil
        return m.flashUntil ~= nil and GetTime() < m.flashUntil, nil, detail
    end
    m.flashUntil = nil
    return not onCd, nil, detail
end

----------------------------------------------------------------------
-- Stacks read from what they do (1.11.0, Arcane Blast). Forever's client data (build 70938) has
-- Arcane Blast's debuff raise Arcane Blast's own mana cost, step per stack (100 %), and spell
-- costs are readable in combat (GetSpellPowerCost has no secret returns; Shadowflare's author
-- checked costs in combat on 14 Oct 2026). So the count is read, not counted from casts the game
-- may hide. Each spell's usual cost is the lowest one seen (the stacks only raise it), set to the
-- reading itself whenever the debuff is seen to be gone out of combat, and learned again when the
-- spells or the level change. A reference spell the stacks don't touch cancels what changes
-- every spell's cost (Arcane Power). Whether that other effect adds to the stacks' or multiplies
-- them isn't known: both are tried and the closer whole number wins, as for Heating Up.
-- Returns the stacks (0 to the most), "free" when everything costs nothing (Clearcasting: it
-- can't tell), or nil when the cost can't be read.
----------------------------------------------------------------------
local function CostRef(d)
    for i = 1, #d.refs do
        local id = Resolve(d.refs[i])
        local c = id and ManaCost(id)
        if c and c > 0 then return id, c end
    end
    return nil
end

local function Usual(m, id, c)
    local base = m.costBase[id]
    if not base or c < base then base = c; m.costBase[id] = c end
    return base
end

function Detect.CostStacks(p, m, wantDetail)
    local d = p.detect.cost
    if not d then return nil end
    local id = Resolve(p.detect.spells)
    local c = id and ManaCost(id)
    if not c then return nil end
    if c <= 0 then return "free" end
    m.costBase = m.costBase or {}
    local rel = c / Usual(m, id, c)
    local g, rid, rc = 1, CostRef(d)
    if rid then g = rc / Usual(m, rid, rc) end
    local step = ns.CostStep(p.key) or d.step
    local nMul, nAdd = (rel / g - 1) / step, (rel - g) / step
    local rMul, rAdd = floor(nMul + 0.5), floor(nAdd + 0.5)
    local n = (math.abs(nMul - rMul) <= math.abs(nAdd - rAdd)) and rMul or rAdd
    n = U.Clamp(n, 0, p.maxStacks or 1)
    m.costRel = rel / g
    return n, wantDetail and ("mana cost %d, %.2f of usual (others %.2f): %d stack(s)"):format(c, rel, g, n) or nil
end

-- The debuff seen gone out of combat: the costs read now are the usual ones
function Detect.CostAnchor(p, m)
    local d = p.detect.cost
    if not d then return end
    m.costBase = m.costBase or {}
    local id = Resolve(p.detect.spells)
    local c = id and ManaCost(id)
    if c and c > 0 then m.costBase[id] = c; m.costAnchored = true end
    local rid, rc = CostRef(d)
    if rid then m.costBase[rid] = rc end
end

-- The debuff seen with n stacks out of combat, while the usual cost was never seen this session
-- (a reload with the stacks up: the lowest cost seen then is a stacked one, and the count read 0
-- against the debuff). The usual cost is worked out from the debuff's count with the step known
-- (reported on 1.12.0: "the stacks only show out of combat ... fixed by reloading")
function Detect.CostAnchorFrom(p, m, n)
    local d = p.detect.cost
    if not (d and n and n >= 1) then return end
    m.costBase = m.costBase or {}
    local id = Resolve(p.detect.spells)
    local c = id and ManaCost(id)
    if not (c and c > 0) then return end
    local g, rid, rc = 1, CostRef(d)
    if rid then g = rc / Usual(m, rid, rc) end
    local step = ns.CostStep(p.key) or d.step
    m.costBase[id] = c / (g * (1 + step * n))
end

-- The buff, read out of combat (exp, dur, stacks), against the casts counted: what it shows of
-- the casts seen tells whether a cast renews its time (learned per build), then the count and
-- the end follow the buff, so a fight that starts now goes on from the real ones
function Detect.SyncStacks(p, m, exp, dur, stacks, now)
    if not (exp and exp > 0 and dur and dur > 0) then return end
    -- Arcane Blast (fixed): its end is the truth, its duration isn't (the game re-stamps it as the
    -- time left on the 3rd and 4th stack); the start is its end less its own 18 s
    local fixed = p.detect.fixed and ns.Duration(p.key)
    if fixed then dur = fixed end
    if not fixed and m.castSeq and m.castStart and m.castLast and m.castLast - m.castStart > 1 and now - m.castLast >= CAST_LEARN then
        if math.abs(exp - (m.castLast + dur)) < 0.5 then
            ns.LearnCastModel(p.key, "last")
        elseif math.abs(exp - (m.castStart + dur)) < 0.5 then
            ns.LearnCastModel(p.key, "first")
        end
    end
    if m.castLast and now - m.castLast < CAST_LEARN then return end   -- the buff may not show the cast yet
    local start = exp - dur
    if Model(p) == "first" then
        m.castStart = start
        if not m.castLast or m.castLast < start then m.castLast = start end
    else
        m.castLast = start
        if not m.castStart or m.castStart > start then m.castStart = start end
    end
    m.castSeq = nil
    local n = (stacks and stacks > 0) and stacks or 1
    m.castCount = math.min(n, p.maxStacks or n)
end
Detect.CAST_LEARN = CAST_LEARN

----------------------------------------------------------------------
-- The game's own spell alert
----------------------------------------------------------------------
local shown, glowing = {}, {}      -- proc key -> true while the game shows its art / glow
local glowId = {}                  -- proc key -> the spell ID the game said it glows
Detect.shown, Detect.glowing = shown, glowing
local seenOverlay = {}             -- spell IDs already reported in the debug log

local IsOverlayed = (C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed) or IsSpellOverlayed

local function MatchesAura(p, id)
    local a = p.aura
    if not (a and id) then return false end
    if a.idSet[id] then return true end
    if a.excludeSet[id] or not a.names then return false end
    local n = U.SpellName(id)
    if not n then return false end
    for i = 1, #a.names do if a.names[i] == n then return true end end
    return false
end

-- The game's spell alert may carry the buff, or another ID for the same effect (the talent)
local function MatchesAlert(p, id)
    return MatchesAura(p, id) or (p.alertSet ~= nil and p.alertSet[id] == true)
end

function Detect.OnOverlayShow(spellID, fileID)
    local id = num(spellID)
    if not id then return end
    if ns.debug and not seenOverlay[id] then
        seenOverlay[id] = true
        U.Debug(nil, "game spell alert: spell %d (%s), art %s", id, U.SpellName(id) or "?", U.Describe(fileID))
    end
    for _, p in ipairs(ns.PROCS) do
        if MatchesAlert(p, id) then
            shown[p.key] = true
            if ns.db then ns.MarkAlertSeen(p.key) end
            local art = num(fileID)
            if art and ns.db then ns.db.gameArt[p.key] = art end
        end
    end
end

function Detect.OnOverlayHide(spellID)
    local id = num(spellID)
    for _, p in ipairs(ns.PROCS) do
        if id == nil or MatchesAlert(p, id) then shown[p.key] = nil end
    end
end

-- Whether the game glows one of this proc's spells: by the IDs MageProcs knows, or by the
-- spell's name (Forever may use another ID for the same spell)
local function IsGlowSpell(p, id)
    if p.glowSet[id] then return true end
    local n = U.SpellName(id)
    if not n then return false end
    if not p.glowName then
        -- the name of the rank the player knows, else of any rank the client has loaded
        p.glowName = U.SpellName(Resolve(p.glow) or p.glow[#p.glow])
        for i = 1, #p.glow do
            if p.glowName then break end
            p.glowName = U.SpellName(p.glow[i])
        end
    end
    return n == p.glowName
end

function Detect.OnGlow(spellID, on)
    local id = num(spellID)
    if on and ns.debug and id and not seenOverlay[-id] then
        seenOverlay[-id] = true
        U.Debug(nil, "game proc glow on spell %d (%s)", id, U.SpellName(id) or "?")
    end
    for _, p in ipairs(ns.PROCS) do
        if p.glowSet then
            if id == nil then
                if not on then glowing[p.key], glowId[p.key] = nil, nil end
            elseif IsGlowSpell(p, id) then
                glowing[p.key] = on or nil
                glowId[p.key] = on and id or nil
                if on and ns.db and not p.glowShared then ns.MarkAlertSeen(p.key) end
            end
        end
    end
end

function Detect.ClearOverlay(key)
    if key then shown[key], glowing[key], glowId[key] = nil, nil, nil return end
    for k in pairs(shown) do shown[k] = nil end
    for k in pairs(glowing) do glowing[k] = nil end
    for k in pairs(glowId) do glowId[k] = nil end
end

-- true while the game alerts for this proc. The glow is asked again on every check, with the
-- spell ID the game itself used (so a hide event lost during a loading screen can't leave it
-- stuck, and asking with another ID of the same spell can't switch off a glow the game reported).
-- A glow the game also shows for something else (glowShared: Ice Lance on a frozen target) never
-- counts: only the game's own art for the proc does.
function Detect.Overlay(p)
    local key = p.key
    if p.glowShared then
        glowing[key], glowId[key] = nil, nil
        return shown[key] and true or false
    end
    if p.glow and IsOverlayed then
        local id = glowId[key] or Resolve(p.glow)
        if id then
            local ok, v = pcall(IsOverlayed, id)
            local b = ok and bool(v)
            if b == true then
                if not glowing[key] and ns.db then ns.MarkAlertSeen(key) end
                glowing[key], glowId[key] = true, id
            elseif b == false then
                glowing[key], glowId[key] = nil, nil
            end
        end
    end
    return (shown[key] or glowing[key]) and true or false
end

----------------------------------------------------------------------
-- The game's Cooldown Manager (its Tracked Buffs). Each of its buff icons keeps the instance ID
-- of the aura it shows: secret in combat, but whether the icon holds one at all can still be
-- read, so a buff it tracks can be seen in combat. Forever's client data (build 70450) lists
-- every MageProcs proc there, all in Tracked Buffs by default but Presence of Mind; it needs the
-- Cooldown Manager on (Options > Gameplay Enhancements). Only the two buff rows are read: the
-- cooldown rows show spells, not buffs. A row the game doesn't show (the Cooldown Manager off,
-- Visibility "Hidden" in Edit Mode) stops following the buffs, so its icons are never used then.
----------------------------------------------------------------------
local VIEWERS = { "BuffIconCooldownViewer", "BuffBarCooldownViewer" }
local RESCAN = 1.0                 -- seconds between two searches for an icon that isn't there
local cdmItem, cdmScanAt = {}, {}  -- proc key -> the icon last found for it / when it was looked for
local cdmRow = {}                  -- proc key -> the row that icon is in

-- Whether a row is on screen, and so follows the buffs (UNIT_AURA is only listened to then).
-- Its opacity doesn't matter
local function RowShown(v)
    if type(v) ~= "table" then return false end
    if type(v.IsVisible) ~= "function" then return true end
    local ok, vis = pcall(v.IsVisible, v)
    return ok and bool(vis) == true
end

-- Edit Mode's Visibility for a row (Blizzard_CooldownViewer, forever branch: the row's own
-- visibleSetting): "always", "combat", "hidden", or nil when it can't be read
local function RowVisibility(v)
    local vis = Enum and Enum.CooldownViewerVisibleSetting
    local set = type(v) == "table" and rawget(v, "visibleSetting") or nil
    if type(set) ~= "number" or type(vis) ~= "table" then return nil end
    if set == vis.Hidden then return "hidden" end
    if set == vis.InCombat then return "combat" end
    if set == vis.Always then return "always" end
    return nil
end
Detect.RowVisibility = RowVisibility

-- Whether a row follows the buffs in combat: on screen now, or set to show in combat (out of
-- combat it is off screen then, and comes back, following the buffs again, as a fight starts)
local function RowFollows(v)
    if RowShown(v) then return true end
    return RowVisibility(v) == "combat" and U.CooldownManagerOn() ~= false
end

-- Whether one of the Cooldown Manager's icons is for this proc (its spell, override or linked spells)
local function ItemMatches(p, item)
    local info = tbl(rawget(item, "cooldownInfo"))
    if not info then return false end
    if MatchesAlert(p, num(info.spellID)) or MatchesAlert(p, num(info.overrideSpellID))
        or MatchesAlert(p, num(info.linkedSpellID)) or MatchesAlert(p, num(info.overrideTooltipSpellID)) then
        return true
    end
    local linked = tbl(info.linkedSpellIDs)
    if linked then
        for i = 1, #linked do
            if MatchesAlert(p, num(linked[i])) then return true end
        end
    end
    return false
end

local function FindItem(p)
    for _, name in ipairs(VIEWERS) do
        local v = _G[name]
        local items
        if type(v) == "table" and type(v.GetItemFrames) == "function" then
            local ok, t = pcall(v.GetItemFrames, v)
            items = ok and tbl(t)
        end
        for i = 1, items and #items or 0 do
            local item = tbl(items[i])
            if item and ItemMatches(p, item) then return item, name, v end
        end
    end
    return nil
end

-- The proc's icon in the Cooldown Manager, or nil when the player doesn't track it there. force:
-- looked for now, however recently it was (out of combat only)
function Detect.CooldownManagerItem(p, now, force)
    local key = p.key
    local item = cdmItem[key]
    if item and ItemMatches(p, item) then return item end
    cdmItem[key] = nil
    -- What the game draws of the proc (GameAura.lua) depends on whether the alert can be seen in combat
    if item and ns.GameAura then ns.GameAura.Rearm(key) end
    now = now or GetTime()
    if not force and cdmScanAt[key] and now - cdmScanAt[key] < RESCAN then return nil end
    cdmScanAt[key] = now
    local where, row
    item, where, row = FindItem(p)
    if item then
        cdmItem[key], cdmRow[key] = item, row
        U.Debug(nil, "%s: found in the Cooldown Manager (%s)", ns.Info(key).name, where)
        if ns.GameAura then ns.GameAura.Rearm(key) end
    end
    return item
end

-- What the Cooldown Manager can say about this proc: "tracked" (read in combat), "hidden" (its
-- row isn't on screen, so it doesn't follow the buff), "untracked" (not in its Tracked Buffs or
-- Bars), "off" (the Cooldown Manager is switched off). force: as for CooldownManagerItem
function Detect.CooldownManagerState(p, now, force)
    if U.CooldownManagerOn() == false then return "off" end
    if Detect.CooldownManagerItem(p, now, force) then
        return RowFollows(cdmRow[p.key]) and "tracked" or "hidden"
    end
    local any, shownRow = false, false
    for _, name in ipairs(VIEWERS) do
        local v = _G[name]
        if type(v) == "table" then
            any = true
            if RowFollows(v) then shownRow = true end
        end
    end
    return (any and not shownRow) and "hidden" or "untracked"
end

-- true while the Cooldown Manager's icon holds the buff, false when it doesn't, nil when it
-- can't tell (not tracked there, or its row isn't following the buffs)
function Detect.CooldownManager(p, now)
    local item = Detect.CooldownManagerItem(p, now)
    if not item or not RowShown(cdmRow[p.key]) then return nil end
    local inst = rawget(item, "auraInstanceID")
    if IsSecret(inst) then return true end      -- in combat: there, though unreadable
    return inst ~= nil
end

-- The stack count the Cooldown Manager's icon writes, for a proc it holds (call only while
-- Detect.CooldownManager says true). Blizzard_CooldownViewer (forever branch) writes the buff's
-- applications when over 1, else "": in combat the number is a secret, while "" is written as it
-- is (one stack). Returns a number, a secret (2 stacks or more), or nil when it can't be read
function Detect.CooldownManagerCount(p)
    local item = cdmItem[p.key]
    if not item or not RowShown(cdmRow[p.key]) then return nil end
    local fs
    if type(item.GetApplicationsFontString) == "function" then
        local ok, r = pcall(item.GetApplicationsFontString, item)
        if ok then fs = r end
    end
    if type(fs) ~= "table" or type(fs.GetText) ~= "function" then return nil end
    local ok, t = pcall(fs.GetText, fs)
    if not ok then return nil end
    if IsSecret(t) then return t end
    if t == nil or t == "" then return 1 end
    return tonumber(t)
end

----------------------------------------------------------------------
-- Research probe (Fingers of Frost): nothing it changes is known to be readable in combat, so
-- while the player has the talent and is in combat, the spell it is for is read a few times a
-- second and every field that changes between two readings is recorded per client build
-- (/mp status). It never decides anything and writes to the chat only with the debug log on.
----------------------------------------------------------------------
local PROBE_EVERY = 0.25
local FIELDS = U.PROBE_FIELDS
local function addValue(values, v)
    if v == nil then v = "nil" end
    for i = 1, #values do if values[i] == v then return end end
    if #values < 4 then values[#values + 1] = v end
end
-- One change of a field, from a to b: counted, and both values kept (the first few only)
local function remember(rec, field, a, b)
    local c = rec.changes[field]
    if type(c) ~= "table" or type(c.values) ~= "table" then c = { n = 0, values = {} }; rec.changes[field] = c end
    c.n = (tonumber(c.n) or 0) + 1
    addValue(c.values, a)
    addValue(c.values, b)
end

function Detect.Probe(p, m, now)
    if m.probeAt and now - m.probeAt < PROBE_EVERY then return end
    m.probeAt = now
    local id = Resolve(p.probe)
    if not id then return end
    local cur, last = m.probeCur, m.probeLast
    if not cur then cur, last = {}, {} end
    U.SpellProbe(id, cur)
    local rec = ns.ProbeRecord(p.key)
    rec.reads = rec.reads + 1
    m.probeReads = (m.probeReads or 0) + 1
    local changed
    if m.probeHas and m.probeId == id then
        for i = 1, #FIELDS do
            local f = FIELDS[i]
            local a, b = last[f], cur[f]
            if a ~= b then
                remember(rec, f, a, b)
                if ns.debug then
                    changed = (changed and changed .. ", " or "") .. ("%s %s>%s"):format(f, U.Describe(a), U.Describe(b))
                end
            end
        end
    end
    m.probeHas, m.probeId = true, id
    m.probeCur, m.probeLast = last, cur        -- the next reading goes into the older table
    if changed then U.Debug("probe" .. p.key, "probe %s (%d): %s", U.SpellName(id) or "?", id, changed) end
end

-- Combat over: the probe starts afresh next fight (and says what it saw, in the debug log)
function Detect.ProbeEnd(p, m)
    if not m.probeReads then return end
    if ns.debug then
        local rec = ns.ProbeResult(p.key)
        local list
        for f in pairs(rec and rec.changes or {}) do list = (list and list .. ", " or "") .. f end
        U.Debug(nil, "probe %s: %d readings this fight; changed this build: %s",
            ns.Info(p.key).name, m.probeReads, list or "nothing")
    end
    m.probeReads, m.probeHas, m.probeAt = nil, nil, nil
end

----------------------------------------------------------------------
-- The buff itself (out of combat; in combat only an aura the client chooses to show)
----------------------------------------------------------------------
local AU = C_UnitAuras
local GetByID = AU and AU.GetPlayerAuraBySpellID
local GetByName = AU and AU.GetAuraDataBySpellName
local GetByIndex = AU and AU.GetAuraDataByIndex

-- How the client hides a buff from addons (C_Secrets, on Forever since build 70450): "never"
-- (readable in combat too), "always", "contextual" (hidden in combat), nil when it can't say
local SECRECY = { [0] = "never", [1] = "always", [2] = "contextual" }
function Detect.AuraSecrecy(id)
    local fn = C_Secrets and C_Secrets.GetSpellAuraSecrecy
    if not fn then return nil end
    local ok, v = pcall(fn, id)
    v = ok and num(v) or nil
    return v and SECRECY[v] or nil
end

-- Whether the player's buffs can be read right now: never in combat; out of combat the first
-- buff is read as a probe (PvP and other restrictions can hide them too).
function Detect.AurasReadable(inCombat)
    if inCombat then return false end
    if not GetByIndex then return GetByID ~= nil end
    local ok, a = pcall(GetByIndex, "player", 1, "HELPFUL")
    if not ok or IsSecret(a) then return false end
    if not U.Has(a) then return true end
    a = tbl(a)
    return a ~= nil and num(a.spellId) ~= nil
end

-- /mp buffs: the player's buffs as the client gives them (out of combat), one line each:
-- spell ID, name, duration, stacks, and the proc it counts as. nil when they can't be read
function Detect.ListBuffs(inCombat)
    if not GetByIndex or not Detect.AurasReadable(inCombat) then return nil end
    local out = {}
    for i = 1, 40 do
        local ok, a = pcall(GetByIndex, "player", i, "HELPFUL")
        if not ok or IsSecret(a) then break end
        a = tbl(a)
        if not a then break end
        local id, name = num(a.spellId), str(a.name)
        local dur, apps = num(a.duration), num(a.applications)
        local procs
        for _, p in ipairs(ns.PROCS) do
            if id and MatchesAura(p, id) then procs = (procs and procs .. ", " or "") .. ns.Info(p.key).name end
        end
        out[#out + 1] = { id = id, name = name, dur = dur, stacks = apps, procs = procs }
    end
    return out
end

-- found, expirationTime, duration, stacks, instance, spell ID; found = nil when the data can't be read
local function Check(p, a, byName)
    a = tbl(a)
    if not a then return nil end
    local sid = num(a.spellId)
    if not sid then return nil end
    local cfg = p.aura
    if cfg.excludeSet[sid] then return false end
    local dur, exp = num(a.duration), num(a.expirationTime)
    -- A passive aura carries the talent's name but no duration: never the proc
    if byName and not cfg.noDuration and not (dur and dur > 0) then return false end
    return true, exp, dur, num(a.applications), num(a.auraInstanceID), sid
end

-- The filters a proc's buff is looked for under: the player's buffs, and for an effect the game
-- may list among the debuffs (Arcane Blast's stacks, called a debuff by a player) those too
local HELPFUL_ONLY, BOTH = { "HELPFUL" }, { "HELPFUL", "HARMFUL" }

local function ByNameFilter(p, names, filter)
    if GetByName then
        local rejected = false
        for i = 1, #names do
            local ok, a = pcall(GetByName, "player", names[i], filter)
            if ok and not IsSecret(a) and a ~= nil then
                local found, exp, dur, stacks, inst, sid = Check(p, a, true)
                if found then return true, exp, dur, stacks, inst, sid end
                rejected = true
            end
        end
        if not rejected then return false end
    end
    -- One by one (no lookup by name, or it returned the passive talent)
    if not GetByIndex then return false end
    for idx = 1, 40 do
        local ok, a = pcall(GetByIndex, "player", idx, filter)
        if not ok or IsSecret(a) then return nil end
        if not U.Has(a) then return false end
        local t = tbl(a)
        local n = t and str(t.name)
        if n then
            for i = 1, #names do
                if n == names[i] then
                    local found, exp, dur, stacks, inst, sid = Check(p, t, true)
                    if found then return true, exp, dur, stacks, inst, sid end
                end
            end
        end
    end
    return false
end

local function ByName(p, names)
    local result = false
    for _, filter in ipairs(p.aura.harmful and BOTH or HELPFUL_ONLY) do
        local found, exp, dur, stacks, inst, sid = ByNameFilter(p, names, filter)
        if found then return true, exp, dur, stacks, inst, sid end
        if found == nil then result = nil end
    end
    return result
end

-- found (true / false / nil = can't tell), expirationTime, duration, stacks, aura instance ID, spell ID
function Detect.Aura(p, readable)
    local cfg = p.aura
    -- An effect on another unit (Fire Vulnerability on the target) is never read: the game shows it
    if not cfg or cfg.unit then return nil end
    if GetByID then
        for i = 1, #cfg.ids do
            local ok, a = pcall(GetByID, cfg.ids[i])
            if ok and not IsSecret(a) and a ~= nil then
                local found, exp, dur, stacks, inst, sid = Check(p, a, false)
                if found then return true, exp, dur, stacks, inst, sid end
            end
        end
    end
    -- In combat "nothing found" means nothing: the client simply doesn't say
    if not readable then return nil end
    local names = cfg.names
    if names and #names > 0 then return ByName(p, names) end
    return false
end
