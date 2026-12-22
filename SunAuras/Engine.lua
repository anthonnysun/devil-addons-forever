-- MageProcs: works out which alerts show, and until when.
--
-- Decision for each enabled proc, on every check: the alert shows while any of these says so
--   * its in-combat path (Detect.lua): true / false, or "hold" = keep the last answer (never
--     longer than the proc's known duration);
--   * the game's own spell alert (its glow is asked again on every check, so it can't go stale;
--     the overlay art flag is dropped as soon as the path sees the effect leave);
--   * the game's Cooldown Manager, whose Tracked Buffs see every proc's buff in combat (it has
--     to be on: MageProcs switches it on when a proc needs it); it is checked against the buff
--     out of combat and dropped for the session if they disagree;
--   * the buff itself, read out of combat (never in combat: the client hides it).
-- When the buff is readable and the path disagrees with it for over a second, the miss is
-- recorded per client build (/mp status): that is how the experimental paths get confirmed.
-- A timer the engine only estimates (in combat: from when the proc was seen) is marked so; where
-- the game draws the real time left (GameAura.lua) the alert shows that instead.
--
-- Checks run on the game's events (buff changes, own casts, spell alerts), a moment after them
-- (the spell data changes just after the event), and every 0.1 s only while in combat or while an
-- alert is up. Out of combat with nothing showing, nothing runs.
local _, ns = ...
local U, Detect, L = ns.U, ns.Detect, ns.L
local GetTime, pairs, ipairs = GetTime, pairs, ipairs

local E = {}
ns.Engine = E
ns.testUntil = {}

local DISAGREE = 1.0      -- seconds of disagreement with the buff before it counts as a miss
local REPROC = 0.45       -- seconds after a consuming cast: still active means a new proc
local UNREADABLE = 2.0    -- seconds a path that stops being readable keeps its last answer
local HOLD_GRACE = 1.0    -- seconds a kept answer may outlast the proc's known duration
local CDM = "cooldown-manager"   -- the Cooldown Manager's name in the self-check and the debug log

local mem = {}
E.mem = mem
E.probeOn = {}            -- proc key -> true while the character has the talent of a proc with a probe
E.keepers = {}            -- proc key -> true when another proc names it in keptWith
for _, p in ipairs(ns.PROCS) do
    if p.keptWith then E.keepers[p.keptWith] = true end
end

-- Whether the client says the character has the proc's talent
local function HasTalent(p)
    for _, id in ipairs(p.talent or {}) do if U.IsKnown(id) then return true end end
    return false
end
E.HasTalent = HasTalent
local function Mem(key)
    local m = mem[key]
    if not m then
        m = { base = {}, seen = {}, active = false, shown = false, startedAt = 0 }
        mem[key] = m
    end
    return m
end
E.Mem = Mem

----------------------------------------------------------------------
-- Reading one proc
----------------------------------------------------------------------
local function Read(p, m, now, readable)
    local key = p.key
    local wantDetail = ns.debug

    -- 1. In-combat path
    local P, pStacks, detail
    local held = false
    if p.detect then
        P, pStacks, detail = Detect[p.detect.type](p, m, wantDetail)
        m.pathState = P
        if P == "hold" or (P == nil and m.lastP ~= nil and now - m.lastReadAt < UNREADABLE) then
            P, pStacks = m.lastP, m.lastPStacks   -- can't tell right now: keep the last answer
            held = P == true
            -- ...but never longer than the proc itself lasts: by then it is over
            local d = (P == true and m.active) and ns.Duration(key)
            if d and now - m.startedAt > d + HOLD_GRACE then
                P, pStacks = false, nil
                m.lastP, m.lastPStacks = false, nil
            end
            -- ...nor past a cast that uses it: still unclear once the spell data has changed
            -- (Missile Barrage under Clearcasting, everything free), the cast used it
            if P == true and m.consumeAt and now - m.consumeAt >= REPROC then
                P, pStacks = false, nil
                m.lastP, m.lastPStacks = false, nil
                m.consumeAt = nil
            end
        elseif P ~= nil then
            if m.lastP == true and P == false then
                Detect.ClearOverlay(key)          -- the effect left the spell data: flags are stale
            end
            m.lastP, m.lastPStacks, m.lastReadAt = P, pStacks, now
        end
    end

    -- 2. The game's spell alert, 3. the Cooldown Manager, 4. the buff
    local O = Detect.Overlay(p)
    local C = nil                             -- (not "and/or": its false, gone, counts)
    if p.cdm then C = Detect.CooldownManager(p, now) end
    local A, aExp, aDur, aStacks, _, aId = Detect.Aura(p, readable)
    m.auraState, m.auraStacks, m.auraId = A, aStacks, aId

    -- The Cooldown Manager is checked against the buff whenever the buff can be read: one that
    -- shows the buff for over a second while the client shows none is not used again this
    -- session. Missing a buff (an icon not refreshed yet) only costs an alert, so it doesn't count
    if C ~= nil and A ~= nil then
        if C == A then
            m.cdmDisagreeAt = nil
            if A and not m.cdmChecked then m.cdmChecked = true; ns.Verify(key, CDM, true) end
        elseif m.cdmBad or C == false then
            m.cdmDisagreeAt = nil
        else
            m.cdmDisagreeAt = m.cdmDisagreeAt or now      -- checks keep running until settled
            if now - m.cdmDisagreeAt > DISAGREE then
                m.cdmBad = true
                ns.Verify(key, CDM, false)
                U.Debug(nil, "%s: the Cooldown Manager disagrees with the buff the client shows (not used, see /mp status)",
                    ns.Info(key).name)
            end
        end
        if A == false then m.cdmChecked = nil end
    else
        m.cdmDisagreeAt = nil
    end
    if m.cdmBad then C = nil end
    -- A kept answer is only a guess: the Cooldown Manager or the buff saying no has the say
    if held and P == true and (C == false or A == false) then
        P, pStacks = false, nil
        m.lastP, m.lastPStacks = false, nil
    end
    -- A count of your own casts (Arcane Blast) is a model too. The buff, out of combat, puts the
    -- count and the end right; the Cooldown Manager (in combat) or the buff saying it is gone ends
    -- it, once they had time to show the last cast, and only after they were seen to show it
    -- at all (a buff looked for under the wrong name never ends it)
    if p.detect and p.detect.type == "castStacks" then
        if A == true then m.auraSaw = true end
        if C == true then m.cdmSaw = true end
        -- The stacks read from the mana cost (Detect.CostStacks), unless this build showed the cost
        -- doesn't follow them. Out of combat the debuff, when it can be read, checks it: the step
        -- one stack adds is learned from it, and whether the cost followed it is kept per build
        local info = ns.CostInfo(key)
        local off = info and info.off
        local cn, cdetail
        local free = false        -- the number below comes from "free" (Clearcasting), not a reading
        -- Switched off on this build, the cost is still read whenever the debuff can be read too,
        -- and checked against it: a switch-off taken from one bad reading doesn't last for good
        -- (reported on 1.15.0: "the counter doesn't go past 1 stack ... yesterday it was fine";
        -- nothing but a new game build cleared it). It is only used again once it agrees
        if p.detect.cost and not (off and A == nil) then cn, cdetail = Detect.CostStacks(p, m, wantDetail) end
        if type(cn) == "number" then
            m.costN = cn
            if cn >= 1 then m.costAt = now end
        elseif cn == "free" then
            -- Everything free (Clearcasting): the cost can't tell. The last reading is kept, at
            -- most as long as the debuff lasts, or the casts counted since when they are more
            -- (reported on 1.12.0: "the stacks show 1 while I have 2, 3 or 4")
            local last = (m.costN and m.costN >= 1 and now - (m.costAt or 0) < (ns.Duration(key) or 18)) and m.costN or 0
            local counted = (P == true and type(pStacks) == "number") and pStacks or 0
            local n = math.max(last, counted)
            if n >= 1 then cn = n end
            free = true
        end
        local settled = now - (m.castLast or 0) >= Detect.CAST_LEARN
        if type(cn) == "number" and A ~= nil and settled then
            local real = (A == true) and (aStacks or 0) or 0
            if A == false then
                Detect.CostAnchor(p, m)          -- no debuff: these costs are the usual ones
                cn = 0
            elseif free then
                -- Nothing to check under Clearcasting: the number is a kept one, not a reading
                -- (reported on 1.15.1: "when you have clearcasting the addon can't read the
                -- manacost of arcane blast so it gets confused"). It taught a wrong step or switched
                -- the cost off, both kept for the build
                m.costMissAt = nil
            elseif real >= 1 and cn ~= real and not m.costAnchored then
                -- The usual cost never seen this session (a reload with the stacks up): never taken
                -- for a miss. On a build where the cost was seen to follow the stacks, worked out
                -- from the debuff's count; elsewhere it waits for the debuff to be gone
                if info and info.ok then
                    Detect.CostAnchorFrom(p, m, real)
                    cn = Detect.CostStacks(p, m)
                else
                    cn = nil
                end
            elseif real >= 1 and cn ~= real and m.costRel and m.costRel > 1 then
                ns.LearnCostStep(key, (m.costRel - 1) / real)
                cn = Detect.CostStacks(p, m)
            end
            if not free and A == true and real >= 1 and not m.costAnchored and cn ~= real then
                -- Still apart with a usual cost worked out (not seen): nothing is judged yet
                m.costMissAt = nil
                cn = nil
            elseif not free and A == true and real >= 1 then
                if cn == real then
                    m.costMissAt = nil
                    if not m.costChecked or off then m.costChecked = true; ns.MarkCost(key, true); ns.Verify(key, "cost", true) end
                else
                    m.costMissAt = m.costMissAt or now
                    if now - m.costMissAt > DISAGREE then
                        m.costMissAt, m.costChecked = nil, nil
                        ns.MarkCost(key, false); ns.Verify(key, "cost", false)
                        cn = nil
                    end
                end
            end
        end
        -- Still switched off: read only to be checked, never used
        if off and ns.CostInfo(key).off then cn = nil end
        if A == true then
            Detect.SyncStacks(p, m, aExp, aDur, aStacks, now)
        elseif type(cn) == "number" and cn >= 1 then
            -- The cost shows the stacks: the count is the game's own (a cast just seen may not
            -- show in the cost yet: the counted one, then). With the casts hidden the time is the
            -- game's to draw (GameAura.lua), never made up here
            m.costSaw = true
            local n = cn
            if not settled and m.castCount and m.castCount > n then n = m.castCount end
            if P ~= true then P, m.pathExp, m.pathDur = true, nil, nil end
            pStacks = n
            m.castCount = n
            m.lastP, m.lastPStacks, m.lastReadAt = true, n, now
            if wantDetail then detail = cdetail end
        elseif P == true and settled and ((cn == 0 and (m.costSaw or (info and info.ok)))
            or (C == false and m.cdmSaw) or (A == false and m.auraSaw)) then
            -- Gone: the cost is back to the usual (once it was seen to show the stacks at all), or
            -- the Cooldown Manager or the debuff says so
            Detect.ResetStacks(m)
            P, pStacks = false, nil
            m.lastP, m.lastPStacks = false, nil
            if wantDetail then detail = (cn == 0) and "ended: the mana cost is back to the usual" or "ended: the buff is gone" end
        end
    end

    -- Self-check against the buff when it can be read (once per proc it sees)
    if A == true and p.detect and P ~= nil then
        if P == true then
            if not m.checked then m.checked = true; ns.Verify(key, p.detect.type, true) end
            m.disagreeAt = nil
        elseif not m.checked then
            m.disagreeAt = m.disagreeAt or now
            if now - m.disagreeAt > DISAGREE then
                m.checked, m.broken = true, true
                ns.Verify(key, p.detect.type, false)
                U.Debug(nil, "%s: the %s path missed a buff the client shows (recorded, see /mp status)",
                    ns.Info(key).name, p.detect.type)
            end
        end
    else
        m.disagreeAt = nil
        if A == false then m.checked = nil end
    end

    local active, src = false, nil
    if P == true then
        active, src = true, p.detect.type
    elseif O then
        active, src = true, "game-alert"
    elseif C == true and A == nil then        -- when the buff can be read, it has the say
        active, src = true, CDM
    elseif A == true then
        active, src = true, "aura"
    end

    local stacks = (A == true and aStacks and aStacks > 0) and aStacks or pStacks
    -- The count still unknown (in combat, the casts hidden): the Cooldown Manager's icon writes
    -- the real one. A number when it can be read; else the game's secret (2 or more), handed on
    -- to the alert as it is
    -- A proc with charges too (Fingers of Frost, 1.13.0): its icon writes nothing with one charge
    -- left, so one charge is known for sure (one side of its alert, Alerts.lua)
    local gameCount
    local most = p.maxStacks or p.gameStacks
    if active and stacks == nil and C == true and most then
        local n = Detect.CooldownManagerCount(p)
        if U.IsSecret(n) then
            gameCount = n
        elseif n then
            stacks = math.min(n, most)
        end
    end
    local exp, dur
    -- sure: the time is the real one (the buff's own, or from casts whose model this build showed,
    -- or one cast, where both models agree): it may then come before the game's (GameAura.Yield)
    local sure = false
    local fixed = p.detect and p.detect.fixed and ns.Duration(key)
    if active and A == true and aExp and aExp > 0 and aDur and aDur > 0 then
        -- A fixed length (Arcane Blast): the debuff's end, with its own 18 s, never the duration
        -- the game re-stamps on its 3rd and 4th stack (the bar would jump back to full)
        exp, dur, sure = aExp, fixed or aDur, true
        if not p.aura.noDuration then ns.LearnDuration(key, aDur) end
    elseif active and P == true and m.pathExp then
        exp, dur = m.pathExp, m.pathDur          -- a path that knows its own end (castStacks)
        -- Sure: a fixed length from the first cast, a model this build showed, or one cast
        sure = (fixed and true) or ns.CastModel(key) ~= nil or (m.castStart ~= nil and m.castStart == m.castLast)
    end
    if wantDetail and active then
        local timing = exp and (A == true and "timer from the buff" or "timer from the casts") or "timer estimated"
        detail = (detail and detail .. ", " or "") .. timing
    end
    return active, stacks, exp, dur, src, detail, gameCount, sure
end

-- A buff of the player's own set to show while it is missing (asked for on CurseForge, 1.12.0:
-- "a reminder for the Well Rested buff, a popup only when the buff is missing"). Only where the
-- client says plainly that it isn't there: out of combat (in combat the game hides the player's
-- buffs from addons), alive, with the buffs readable. Nothing is guessed in combat: it hides
-- then, as the buff reminders do. Read() has run first (m.auraState: true, false, or nil when it
-- can't be told), so a buff added by its name still has its ID learned
local function Dead()
    if not UnitIsDeadOrGhost then return false end
    local ok, v = pcall(UnitIsDeadOrGhost, "player")
    return ok and U.bool(v) == true
end
local function Missing(m, readable)
    if ns.inCombat or not readable or m.auraState ~= false or Dead() then return false end
    return true, nil, nil, nil, "missing"
end
function E.Missing(key)
    local p = ns.PROC_BY[key]
    return p ~= nil and p.custom == true and ns.Cfg(key).buffShow == "missing"
end

----------------------------------------------------------------------
-- One pass over every proc
----------------------------------------------------------------------
local function Show(p, m, cfg, now, active, stacks, exp, dur, src, detail, gameCount, sure)
    local key = p.key
    -- A cooldown set to show in combat only: nothing out of combat (it appears as a fight starts)
    if active and p.kind == "cooldown" and cfg.combatOnly and not ns.inCombat then
        active, exp, dur = false, nil, nil
    end
    local shown = active
    -- "Show from N stacks": with the stacks unknown (only the Cooldown Manager saw it), nothing
    -- (the Cooldown Manager's secret count means 2 or more)
    local least = stacks or (U.IsSecret(gameCount) and 2) or nil
    if active and p.maxStacks and cfg.minStacks > 1 and (not least or least < cfg.minStacks) then shown = false end

    local fresh = false
    if active then
        if not m.active then
            m.startedAt, fresh = now, true
            m.charges = p.gameStacks
        elseif stacks and m.stacks and stacks > m.stacks then
            m.startedAt = now                      -- a new stack refreshes the duration
        elseif m.consumeAt and now - m.consumeAt >= REPROC then
            if p.gameStacks and (m.charges or p.gameStacks) > 1 then
                -- A proc with charges (Fingers of Frost): the cast used one, the others keep the
                -- buff's time. Not a new proc: the time left goes on (reported on 1.9.1: it
                -- started again at 15 s after the first Ice Lance), no second sound
                m.charges = (m.charges or p.gameStacks) - 1
                if ns.debug then U.Debug(nil, "%s: one charge used, %d left", ns.Info(key).name, m.charges) end
            else
                m.startedAt, fresh = now, true     -- used up, and right back: a new proc
                m.charges = p.gameStacks
                if ns.debug then U.Debug(nil, "%s: new proc right after it was used", ns.Info(key).name) end
            end
            m.consumeAt = nil
        end
        -- The buff's own count, where it can be read, says how many charges are left
        if p.gameStacks and stacks then m.charges = stacks end
    else
        m.consumeAt = nil
        m.charges = nil
    end
    if m.consumeAt and now - m.consumeAt > 3 then m.consumeAt = nil end

    if shown and (not m.shown or fresh) then
        ns.Sound.ProcStarted(key, true)
        if ns.debug then
            U.Debug(nil, "%s", L.DEBUG_ON_LINE:format(ns.Info(key).name, src or "?", detail or ""))
        end
    elseif not shown and m.shown and ns.debug then
        U.Debug(nil, "%s", L.DEBUG_OFF_LINE:format(ns.Info(key).name))
    end

    m.active, m.shown, m.stacks, m.source = active, shown, active and stacks or nil, src
    -- A secret is never compared nor tested: only stored, or cleared
    if active then m.gameCount = gameCount else m.gameCount = nil end
    m.estimated, m.timeSure = nil, nil
    if active then
        if exp then
            m.exp, m.dur, m.timeSure = exp, dur, sure or nil
        else
            -- Estimated from when the change was seen (at most one check late); never for a proc
            -- that says no (seen only as there, its time unknown)
            local d = not p.noEstimate and src ~= "missing" and ns.Duration(key)
            if d then m.exp, m.dur, m.estimated = m.startedAt + d, d, true else m.exp, m.dur = nil, nil end
        end
    else
        m.exp, m.dur = nil, nil
    end
end

-- One proc on one check. Returns whether it is up, in a test, and waiting on a self-check
local function EvaluateOne(p, db, now, readable)
    local anyActive, anyTest, anyPending = false, false, false
    do
        local key = p.key
        local cfg = ns.Cfg(key)
        local m = Mem(key)
        if (ns.isMage or p.custom) and cfg.enabled then
            if p.custom and cfg.buffShow == "missing" then
                Read(p, m, now, readable)
                Show(p, m, cfg, now, Missing(m, readable))
            else
                Show(p, m, cfg, now, Read(p, m, now, readable))
            end
            if ns.GameAura.slots[key] and ns.GameAura.Check(p, m, now) then anyPending = true end
        elseif m.active then
            Show(p, m, cfg, now, false)
        end
        if p.kind == "cooldown" then
            -- The time until it is ready, where the game hides it (in combat): the game's own
            -- Cooldown widget counts it. Out of combat a check runs as it ends (no ticker then)
            ns.Alerts:SetGameCooldown(key, (m.shown and cfg.cdShow == "cooldown" and not m.exp) and m.cdId or nil)
            if m.cdExp and not ns.inCombat and cfg.enabled then E.WakeAt(key, m.cdExp) end
            -- Shown for a moment once ready ("flash"): a check as that moment ends
            if m.flashUntil and m.flashUntil > now and cfg.enabled then E.WakeAt(key, m.flashUntil) end
        end
        if E.keepers[key] and ns.isMage and not cfg.enabled and p.detect then
            m.pathState = Detect[p.detect.type](p, m, false)   -- read for another proc (keptWith)
        end
        -- A cooldown's alert changes on the game's events and the wake-ups above, not on a ticker
        if m.active and p.kind ~= "cooldown" then anyActive = true end
        if m.cdmDisagreeAt then anyPending = true end
        if E.probeOn[key] and ns.inCombat and ns.isMage then Detect.Probe(p, m, now) end

        local alert = ns.Alerts
        local tu = ns.testUntil[key]
        if m.shown then
            -- A real proc: the timer only when its length is known (buff, learned or documented)
            local exp = m.exp
            if exp and exp <= now then exp = nil end   -- longer than expected: keep it, drop the timer
            alert:Set(key, true, exp, m.dur, m.stacks, nil, exp ~= nil and m.estimated, m.gameCount,
                exp ~= nil and m.timeSure)
        elseif tu and now < tu then
            anyTest = true
            local tdur = db.testDuration
            -- A stacking proc goes through its stacks, one after the other, so each stack's own
            -- look (Appearance tab) is seen; the last part of the test at the most stacks
            local st = p.maxStacks
            if st and st > 1 then
                st = math.min(st, 1 + math.floor(math.max(0, now - (tu - tdur)) / (tdur / st)))
            elseif p.gameStacks and cfg.sideCharge then
                -- A proc with charges: all of them, then one left (one side, Alerts.lua)
                st = (now - (tu - tdur) < tdur / 2) and p.gameStacks or 1
            end
            alert:Set(key, true, (p.kind ~= "buff") and tu or nil, tdur, st, true)
        else
            if tu then ns.testUntil[key] = nil end
            alert:Set(key, false)
        end
    end
    return anyActive, anyTest, anyPending
end

function E.Evaluate()
    local db = ns.db
    if not db then return end
    local now = GetTime()
    U.NewPass()
    local readable = Detect.AurasReadable(ns.inCombat)
    local anyActive, anyTest, anyPending = false, false, false
    -- Each proc on its own: an error in one proc's reading is kept (/mp errors) and the others
    -- are still checked (until 1.17.0 it stopped every proc after it in the list)
    for i = 1, #ns.PROCS do
        local ok, act, tst, pend = pcall(EvaluateOne, ns.PROCS[i], db, now, readable)
        if ok then
            anyActive, anyTest, anyPending = anyActive or act, anyTest or tst, anyPending or pend
        else
            U.KeepError("engine", act, true)
        end
    end
    ns.anyActive, ns.anyTest, ns.anyPending = anyActive, anyTest, anyPending
    E.UpdateTicker()
end

----------------------------------------------------------------------
-- When checks run
----------------------------------------------------------------------
-- A check, from the game (a frame, a timer): an error in it is kept, never the game's (U.Safe)
local function SafeEvaluate()
    local ok, err = pcall(E.Evaluate)
    if not ok then U.KeepError("engine", err, true) end
end
E.SafeEvaluate = SafeEvaluate

local runner = CreateFrame("Frame")
runner:Hide()
runner:SetScript("OnUpdate", function(self)
    self:Hide()
    SafeEvaluate()
end)

-- On the next frame (several requests in one frame make one check)
function E.Request() runner:Show() end
-- Now, and again once the spell data has caught up with the event. A burst of events shares
-- the follow-up checks already waiting instead of stacking up timers.
local soonA, soonB = false, false
local function followA() soonA = false; runner:Show() end
local function followB() soonB = false; runner:Show() end
function E.RequestSoon()
    runner:Show()
    if not soonA then soonA = true; C_Timer.After(0.1, followA) end
    if not soonB then soonB = true; C_Timer.After(REPROC + 0.05, followB) end
end

-- A check when a cooldown ends (out of combat: nothing else would look then)
local wakes = {}
function E.WakeAt(key, at)
    if wakes[key] == at then return end
    wakes[key] = at
    C_Timer.After(math.max(0, at - GetTime()) + 0.05, function()
        if wakes[key] == at then wakes[key] = nil; E.Request() end
    end)
end

local ticker
function E.UpdateTicker()
    local need = ns.anyActive or ns.anyTest or ns.anyPending or (ns.inCombat and (E.anyEnabled or E.probing))
    if need and not ticker then
        ticker = C_Timer.NewTicker(0.1, SafeEvaluate)
    elseif not need and ticker then
        ticker:Cancel()
        ticker = nil
    end
end

-- Whether any proc is switched on (no checks in combat otherwise)
-- A buff of the player's own taken out: what the engine knew of it goes
function E.Forget(key)
    mem[key] = nil
    ns.testUntil[key] = nil
end

function E.SettingsChanged()
    local any, cd = false, false
    for _, p in ipairs(ns.PROCS) do
        if ns.Cfg(p.key).enabled then
            any = true
            if p.kind == "cooldown" then cd = true end
        end
    end
    E.anyEnabled, E.anyCooldown = any, cd
    ns.GameAura.SettingsChanged()
    ns.Sound.SyncNative()
    E.CheckGameAlerts(true)
    E.CheckCooldownManagerOn()
    E.Request()
end

-- Everything off: death, loading screens, logout
function E.Clear()
    Detect.ClearOverlay()
    for _, m in pairs(mem) do
        m.lastP, m.lastPStacks, m.lastReadAt, m.consumeAt, m.disagreeAt = nil, nil, nil, nil, nil
        m.costN, m.costAt, m.costSaw = nil, nil, nil
        Detect.ResetStacks(m)
    end
end

-- Learned values that depend on talents and ranks
function E.Relearn()
    U.ForgetSpells()
    for _, m in pairs(mem) do
        m.base, m.seen, m.target, m.broken, m.costBase, m.costAnchored = {}, {}, nil, nil, nil, nil
    end
end

----------------------------------------------------------------------
-- Talents: the procs they give are switched on once per character
----------------------------------------------------------------------
-- "A", "A and B", "A, B and C" (localized)
local function JoinNames(list)
    if #list == 1 then return list[1] end
    return table.concat(list, ", ", 1, #list - 1) .. L.LIST_AND .. list[#list]
end

-- Runs on every spell or talent change (and after "Reset all"). A proc whose talent the client
-- says the character has is switched on, once per character, unless switched on or off by hand
-- (on any character that uses the same profile). Unlearning a talent changes nothing.
-- Also tells which procs the research probe follows.
function E.CheckTalents()
    if not (ns.db and ns.isMage) then return end
    local probing = false
    for _, p in ipairs(ns.PROCS) do
        if p.probe then
            E.probeOn[p.key] = HasTalent(p) or nil
            if E.probeOn[p.key] then probing = true end
        end
    end
    E.probing = probing
    ns.GameAura.TalentsChanged()
    if not ns.db.autoEnable then return end
    local names
    for _, p in ipairs(ns.PROCS) do
        if p.talent and p.value ~= "reminder" and not p.noAutoEnable and not ns.AutoDone(p.key) and HasTalent(p) then
            ns.MarkAutoDone(p.key)
            local c = ns.Cfg(p.key)
            if not c.touched and not c.enabled then
                c.enabled = true
                ns.Alerts:Get(p.key)
                ns.Alerts:Apply(p.key)
                names = names or {}
                names[#names + 1] = ns.Info(p.key).name
            end
        end
    end
    if names then
        U.Print((#names == 1 and L.AUTO_ENABLED_ONE or L.AUTO_ENABLED_MANY):format(JoinNames(names)))
        E.SettingsChanged()
        ns.Options:Refresh()
    else
        E.UpdateTicker()
    end
end

----------------------------------------------------------------------
-- Test previews
----------------------------------------------------------------------
function E.Test(key)
    local until_ = GetTime() + ns.db.testDuration
    if key then
        ns.testUntil[key] = until_
        ns.Sound.ProcStarted(key)
    else
        local any = false
        for _, p in ipairs(ns.PROCS) do
            if ns.Cfg(p.key).enabled then
                ns.testUntil[p.key] = until_
                ns.Sound.ProcStarted(p.key)      -- the first one with a sound: they appear together
                any = true
            end
        end
        if ns.Reminder.TestAll() then any = true end
        if ns.isMage and ns.TCfg(ns.Sheep.KEY).enabled then
            ns.Sheep.Test()
            any = true
        end
        if ns.isMage and ns.TCfg(ns.IceBlock.KEY).enabled then
            ns.IceBlock.Test()
            any = true
        end
        if ns.isMage and ns.Barrier.TestAll() then any = true end
        if not any then
            ns.testUntil[ns.Selected()] = until_
            ns.Sound.ProcStarted(ns.Selected())
        end
    end
    E.Evaluate()
end

function E.StopTests()
    for k in pairs(ns.testUntil) do ns.testUntil[k] = nil end
    ns.Reminder.StopTests()
    ns.Sheep.StopTest()
    ns.IceBlock.StopTest()
    ns.Barrier.StopTest()
    E.Evaluate()
end

----------------------------------------------------------------------
-- Game events (registered for Mages only)
----------------------------------------------------------------------
local f = CreateFrame("Frame")
E.frame = f
local casts = CreateFrame("Frame")
local EVENTS = {
    "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "SPELLS_CHANGED",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
    "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED", "ACTIVE_TALENT_GROUP_CHANGED",
    "SPELL_ACTIVATION_OVERLAY_SHOW", "SPELL_ACTIVATION_OVERLAY_HIDE",
    "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE",
    "SPELL_DATA_LOAD_RESULT", "SPELL_UPDATE_COOLDOWN", "PLAYER_LEVEL_UP",
}

function E.Start()
    for _, e in ipairs(EVENTS) do pcall(f.RegisterEvent, f, e) end
    U.FollowLocks(f)
    -- The player's own buffs and casts only
    if not (f.RegisterUnitEvent and pcall(f.RegisterUnitEvent, f, "UNIT_AURA", "player")) then
        pcall(f.RegisterEvent, f, "UNIT_AURA")
    end
    if not (casts.RegisterUnitEvent and pcall(casts.RegisterUnitEvent, casts, "UNIT_SPELLCAST_SUCCEEDED", "player")) then
        pcall(casts.RegisterEvent, casts, "UNIT_SPELLCAST_SUCCEEDED")
    end
    ns.inCombat = U.InCombat()
    E.SettingsChanged()
    E.CheckTalents()
end

-- Whether the proc named by keptWith is up: its last answer, from before this cast changed the
-- spell data (Presence of Mind made the cast instant, so it was up on the check before)
local function KeptBy(p)
    local m = p.keptWith and mem[p.keptWith]
    return m ~= nil and (m.active or m.pathState == true)
end
E.KeptBy = KeptBy

-- A cast of a counted spell: one of its IDs, or another spell of the same name (a rank the list
-- lacks). Names are looked up once per spell ID (false: not that spell)
local castNames = {}
local function IsCountedCast(p, id)
    if p.castSet[id] then return true end
    if not p.castName then return false end
    local hit = castNames[id]
    if hit == nil then
        local want, name = U.SpellName(p.castName), U.SpellName(id)
        if want == nil or name == nil then return false end   -- not loaded yet: asked again next time
        hit = (name == want) and p.key or false
        castNames[id] = hit
    end
    return hit == p.key
end
E.IsCountedCast = IsCountedCast

-- A cast that uses a proc up: look again once the spell data has changed
casts:SetScript("OnEvent", U.Safe("engine", function(_, _, unit, _, spellID)
    if unit ~= "player" then return end
    local id = U.num(spellID)
    if not id then
        -- The game may hide which spell was cast (SecretWhenUnitSpellCastRestricted): nothing is
        -- counted then; /mp status says so (a report for the research)
        if U.IsSecret(spellID) then E.castSecret = true end
        return
    end
    local now, any = GetTime(), false
    for _, p in ipairs(ns.PROCS) do
        local m = mem[p.key]
        if p.consumerSet and p.consumerSet[id] and m and m.active and not KeptBy(p) then
            m.consumeAt, any = now, true
        end
        if p.castSet and IsCountedCast(p, id) then
            local m = Mem(p.key)
            Detect.OnStackCast(p, m, now)
            -- A cast at the very end of the window: the game's aura events of this frame tell a
            -- new stack from a new debuff, once the frame is over (Detect.SettleEdge)
            if m.edge then C_Timer.After(0, function() pcall(Detect.SettleEdge, p, m) end) end
            any = true
        end
    end
    if any or ns.inCombat then E.RequestSoon() end
end))

f:SetScript("OnEvent", U.Safe("engine", function(_, event, a1, a2)
    if event == "UNIT_AURA" then
        if a1 ~= "player" then return end
        E.RequestSoon()                          -- first: the alerts follow the auras whatever comes next
        pcall(Detect.OnAuraShape, a2)
    elseif event == "SPELL_ACTIVATION_OVERLAY_SHOW" then
        Detect.OnOverlayShow(a1, a2)
        E.RequestSoon()
    elseif event == "SPELL_ACTIVATION_OVERLAY_HIDE" then
        Detect.OnOverlayHide(a1)
        E.RequestSoon()
    elseif event == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" then
        Detect.OnGlow(a1, true)
        E.RequestSoon()
    elseif event == "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE" then
        Detect.OnGlow(a1, false)
        E.RequestSoon()
    elseif event == "PLAYER_REGEN_DISABLED" then
        ns.inCombat = true
        if ns.Mover and ns.Mover.active then
            ns.Mover:Stop()
            U.Print(L.MOVE_COMBAT)
        end
        E.Request()
    elseif event == "PLAYER_REGEN_ENABLED" then
        -- An encounter or a battleground may still lock (U.InCombat): its end is told later
        ns.inCombat = U.InCombat()
        if ns.inCombat then return end
        for _, p in ipairs(ns.PROCS) do
            if p.probe and mem[p.key] then Detect.ProbeEnd(p, mem[p.key]) end
        end
        if E.gameAlertsLater then E.CheckGameAlerts(true) end
        if E.cdmLater then E.CheckCooldownManagerOn() end
        E.RequestSoon()                          -- the buffs can be read again
    elseif event == "SPELLS_CHANGED" then
        U.ForgetSpells()
        if ns.UpdateInfo() then ns.Alerts:RefreshInfo() end
        E.CheckTalents()
        E.Request()
    elseif event == "SPELL_DATA_LOAD_RESULT" then
        if ns.UpdateInfo() then ns.Alerts:RefreshInfo() end
    elseif event == "SPELL_UPDATE_COOLDOWN" then
        if E.anyCooldown then E.Request() end
    elseif event == "CHARACTER_POINTS_CHANGED" or event == "PLAYER_TALENT_UPDATE"
        or event == "TRAIT_CONFIG_UPDATED" or event == "ACTIVE_TALENT_GROUP_CHANGED" or event == "PLAYER_LEVEL_UP" then
        E.Relearn()
        if ns.UpdateInfo() then ns.Alerts:RefreshInfo() end
        E.CheckTalents()
        E.Request()
    elseif event == "PLAYER_DEAD" then
        E.Clear()
        E.Evaluate()
    elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
        E.Request()
    elseif event == "PLAYER_ENTERING_WORLD" then
        ns.inCombat = U.InCombat()
        E.Clear()
        U.ForgetSpells()
        if ns.UpdateInfo() then ns.Alerts:RefreshInfo() end
        E.RequestSoon()
    elseif event == "PLAYER_LEAVING_WORLD" then
        E.Clear()
        E.Evaluate()
    end
end))

----------------------------------------------------------------------
-- /mp status: what each proc can be read from on this client, right now
----------------------------------------------------------------------
-- The research probe's result on this build, in one line (to paste in a bug report)
function E.ProbeText(p)
    local id = U.Resolve(p.probe) or p.probe[#p.probe]
    local spell = U.SpellName(id) or tostring(id)
    local r = ns.ProbeResult(p.key)
    local reads = r and U.num(r.reads)
    if not reads or reads == 0 then return L.PROBE_NONE:format(spell, U.Build(), ns.Info(p.key).name) end
    local changed
    for _, f in ipairs(U.PROBE_FIELDS) do
        local c = U.tbl(r.changes[f])
        if c and type(c.values) == "table" then
            local vals = {}
            for i = 1, #c.values do vals[i] = U.Describe(c.values[i]) end
            changed = (changed and changed .. "; " or "") .. ("%s x%d (%s)"):format(f, U.num(c.n) or 0, table.concat(vals, ", "))
        end
    end
    return L.PROBE_LINE:format(spell, U.Build(), reads, changed or L.PROBE_NOTHING)
end

-- A proc switched on that only the game's alert can show in combat, with the game's spell
-- alerts off: MageProcs switches them on (out of combat, so after the fight when needed) and
-- says so, unless the player unticked that in General; then it only warns (not when quiet).
-- Runs at login and whenever the settings change (a proc switched on, a profile, a reset).
function E.CheckGameAlerts(quiet)
    E.gameAlertsLater = nil
    if not (ns.db and ns.isMage) or U.GameAlertsOn() ~= false then return end
    local need = false
    for _, p in ipairs(ns.PROCS) do
        if not p.detect and p.glow and ns.Cfg(p.key).enabled then need = true end
    end
    if not need then return end
    if ns.db.gameAlerts then
        if U.InCombat() then E.gameAlertsLater = true return end
        if U.SwitchGameAlertsOn() then
            U.Print(L.GAME_ALERTS_SWITCHED)
            ns.Options:Refresh()
            return
        end
    end
    if not quiet then U.Print(L.GAME_ALERTS_OFF) end
end

-- The procs switched on, with their talent, that the Cooldown Manager shows in combat. Not
-- Presence of Mind: the game hides it there by default, and its cast times show it anyway
local function CdmNeeded()
    local list
    for _, p in ipairs(ns.PROCS) do
        if p.cdm and p.value ~= "reminder" and ns.Cfg(p.key).enabled and HasTalent(p) then
            list = list or {}
            list[#list + 1] = p
        end
    end
    return list
end

-- The Cooldown Manager switched off while a proc needs it: MageProcs switches it on (out of
-- combat, so after the fight when needed) and says so, unless the player unticked that in
-- General. Runs at login and whenever the settings change (a proc switched on, a profile).
-- Whether its icons stay invisible is decided here, once: yes when MageProcs turns it on, no when
-- the player already had it on (their own cooldown rows); the General checkbox changes it.
function E.CheckCooldownManagerOn()
    E.cdmLater = nil
    if not (ns.db and ns.isMage and ns.db.cdmAuto) or not CdmNeeded() then return end
    local on = U.CooldownManagerOn()
    if on == true and ns.db.cdmHide == nil then ns.db.cdmHide = false end
    if on ~= false then return end
    if U.InCombat() then E.cdmLater = true return end
    if U.SwitchCooldownManagerOn() then
        if ns.db.cdmHide == nil then ns.db.cdmHide = true end
        ns.CooldownManager.Apply()
        U.Print(ns.db.cdmHide and L.CDM_SWITCHED_HIDDEN or L.CDM_SWITCHED)
        ns.db.cdmCooldownsTold = true      -- that line says it all
        ns.Options:Refresh()
    end
end

-- A while after login (the Cooldown Manager lays out its icons late), once: why a proc switched
-- on can't be seen in combat, when the Cooldown Manager can't show it
-- onlyHidden: only the buff icons set to Hidden (just changed in Edit Mode)
function E.CheckCooldownManager(onlyHidden)
    if E.cdmHinted or not (ns.db and ns.isMage) then return end
    local names, hidden, off
    for _, p in ipairs(CdmNeeded() or {}) do
        local state = Detect.CooldownManagerState(p)
        if state == "off" then
            off = true
        elseif state == "hidden" then
            hidden = true
        elseif state == "untracked" and not ns.AlertSeen(p.key) and not ns.GameAura.CanDrawAll(p) then
            names = names or {}
            names[#names + 1] = ns.Info(p.key).name
        end
    end
    if onlyHidden and not hidden then return end
    if off and not onlyHidden then
        U.Print(L.CDM_OFF_HINT)
    elseif hidden then
        U.Print(L.CDM_HIDDEN_HINT)
    elseif names then
        U.Print(L.CDM_HINT:format(JoinNames(names)))
    else
        return
    end
    E.cdmHinted = true
end

-- The Cooldown Manager's buff icons set to another Visibility in Edit Mode (CooldownManager.lua):
-- set to Hidden, the player is told now, not at the next login; what the game draws of each
-- proc is readied again (a proc it no longer shows is then drawn whole by the game)
function E.CdmVisibilityChanged()
    if not (ns.db and ns.isMage) then return end
    E.cdmHinted = nil
    for key in pairs(ns.GameAura.slots) do ns.GameAura.Rearm(key) end
    local check = U.Safe("cdm", function() E.CheckCooldownManager(true) end)
    if C_Timer and C_Timer.After then C_Timer.After(1, check) else check() end
end

local PATH_TEXT = { [true] = "active", [false] = "ready" }
function E.Status()
    U.Print(L.STATUS_HEAD:format(U.Build(), ns.isMage and "MAGE" or tostring(ns.playerClass),
        ns.inCombat and L.YES or L.NO, Detect.AurasReadable(ns.inCombat) and L.YES or L.NO))
    U.NewPass()
    for _, p in ipairs(ns.PROCS) do
        local cfg, m = ns.Cfg(p.key), Mem(p.key)
        local path = "-"
        if p.detect then
            local st = m.pathState
            if ns.isMage and st == nil then st = Detect[p.detect.type](p, m, false) end
            path = p.detect.type .. "=" .. (st == "hold" and "hold" or PATH_TEXT[st] or L.UNAVAILABLE)
            if p.kind == "cooldown" then
                path = (m.onCd == nil or st == nil) and L.UNAVAILABLE or (m.onCd and L.CD_STATE_ON or L.CD_STATE_READY)
            end
            if m.broken then path = path .. " (" .. L.MISSED_BUFF .. ")" end
            local v = ns.VerifyResult(p.key, p.detect.type)
            if v then path = path .. (" [%d/%d]"):format(v.agree, v.agree + v.disagree) end
        end
        local d, from = ns.Duration(p.key)
        U.Print(("  %s%s|r: %s, %s, %s=%s, %s"):format(
            cfg.enabled and "|cff40ff40" or "|cff9d9d9d", ns.Info(p.key).name,
            cfg.enabled and L.ON or L.OFF, path,
            L.TIMER_WORD, d and ("%gs (%s)"):format(d, from) or "-",
            (Detect.shown[p.key] or Detect.glowing[p.key]) and L.GAME_ALERT_SEEN or ""))
    end
    -- The talents the client says this character has: the switching-on and the probe rely on it
    local talents
    for _, p in ipairs(ns.PROCS) do
        if p.talent and HasTalent(p) then talents = (talents and talents .. ", " or "") .. ns.Info(p.key).name end
    end
    U.Print(L.STATUS_TALENTS:format(talents or L.NONE))
    -- A count of your own casts: whether a cast renews its time (as the buff showed on this
    -- build), and whether the game hid which spell was cast
    for _, p in ipairs(ns.PROCS) do
        if p.detect and p.detect.type == "castStacks" then
            local model = p.detect.fixed and "fixed" or ns.CastModel(p.key) or ("unknown_" .. Detect.CastFrom(p))
            local d = ns.Duration(p.key)
            U.Print(L.STATUS_CAST_MODEL:format(ns.Info(p.key).name, d and ("%g"):format(d) or "?",
                L["CAST_FROM_" .. model]))
            -- Its stacks read from the mana cost: whether the cost followed the debuff on this build
            if p.detect.cost then
                local info = ns.CostInfo(p.key)
                local state = (info and info.off) and L.COST_OFF or ((info and info.ok) and L.COST_OK or L.COST_UNSEEN)
                local m = Mem(p.key)
                local n = ns.isMage and Detect.CostStacks(p, m) or nil
                U.Print(L.STATUS_COST:format(ns.Info(p.key).name, state,
                    ("%g"):format(ns.CostStep(p.key) or p.detect.cost.step), U.Describe(n)))
            end
        end
    end
    if E.castSecret then U.Print(L.STATUS_CAST_SECRET) end
    -- Procs only the game's own alert can show in combat: was it ever seen on this build?
    for _, p in ipairs(ns.PROCS) do
        if not p.detect and p.glow then
            U.Print(L.STATUS_GAME_ALERT:format(ns.Info(p.key).name, U.Build(),
                ns.AlertSeen(p.key) and L.GAME_ALERT_EVER or L.GAME_ALERT_NEVER))
        end
    end
    if U.GameAlertsOn() == false then U.Print(L.GAME_ALERTS_OFF) end
    -- The Cooldown Manager itself, then the procs it can show in combat: can it, for each?
    local cdmOn = U.CooldownManagerOn()
    U.Print(L.STATUS_CDM_HEAD:format(cdmOn == true and L.ON or cdmOn == false and L.OFF or "?",
        ns.CooldownManager.IsHiding() and L.CDM_INVISIBLE or L.CDM_VISIBLE))
    for _, p in ipairs(ns.PROCS) do
        if p.cdm then
            local m = Mem(p.key)
            local state = L["CDM_STATE_" .. Detect.CooldownManagerState(p)]
            if m.cdmBad then state = L.CDM_BAD end
            local v = ns.VerifyResult(p.key, CDM)
            if v then state = state .. (" [%d/%d]"):format(v.agree, v.agree + v.disagree) end
            U.Print(L.STATUS_CDM:format(ns.Info(p.key).name, state))
        end
    end
    -- Whether the client hides each buff in combat, by its first ID (a report for the research)
    local secrecy
    for _, p in ipairs(ns.PROCS) do
        local id = p.aura and p.aura.ids[1]
        local s = id and Detect.AuraSecrecy(id)
        if s then secrecy = (secrecy and secrecy .. ", " or "") .. ("%s %d=%s"):format(ns.Info(p.key).name, id, s) end
    end
    if secrecy then U.Print(L.STATUS_SECRECY:format(U.Build(), secrecy)) end
    ns.GameAura.Status()
    ns.Sound.Status()
    for _, p in ipairs(ns.PROCS) do
        if p.probe then U.Print(E.ProbeText(p)) end
    end
    ns.Reminder.Status()
    ns.Sheep.Status()
    ns.IceBlock.Status()
    ns.Barrier.Status()
    local get = (C_AddOns and C_AddOns.GetAddOnMemoryUsage) or GetAddOnMemoryUsage
    if get and UpdateAddOnMemoryUsage and pcall(UpdateAddOnMemoryUsage) then
        local ok, kb = pcall(get, ns.ADDON)
        kb = ok and U.num(kb)
        if kb then U.Print(L.MEMORY:format(kb)) end
    end
end
