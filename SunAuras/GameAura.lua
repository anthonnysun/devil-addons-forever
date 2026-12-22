-- MageProcs: what the game itself draws of a proc, from the real buff.
--
-- In combat Forever hides the player's buffs from addons: MageProcs can tell that a proc is up
-- (its in-combat paths, the Cooldown Manager) but not how long it has left nor, for some, how
-- many stacks it has. It never guesses what it shows: a timer that keeps counting after the proc
-- was refreshed, or an "x2" left up after one charge was used, is worse than none. Instead it
-- hands the game's aura container (Blizzard_AuraContainer, as Sheep.lua does for the Polymorph
-- timer) up to two frames per proc for the player's buff:
--   * "time": the buff's real time left, written by the game: a text the game keeps up to date
--     (SetDurationText, 1.11.0: MageProcs's own font, size and place for it, the same in every
--     style, and red for the last seconds when the proc asks for it), or where the client lacks
--     that, a Cooldown widget's numbers (SetDurationCooldown). When MageProcs can't see the proc
--     in combat at all (no in-combat path, not in the Cooldown Manager's Tracked Buffs, or an
--     effect on the target), this frame also holds the whole alert: its style at rest, its name,
--     its screen-edge glow, and a breathing that is the game's own animation;
--   * "count" (stacking procs only): a text the game writes the real stack count into
--     (SetApplicationCount), after an "x"; from 2 up, or from 1 for a tracker or a debuff whose
--     first stack already counts (a formatter of the game's writes the 1).
-- Each one sits inside the game's stack filter (SetApplicationBar), which shows it while the buff
-- has at least that many stacks (Blizzard_CustomAuraButton.lua, ApplyApplicationBar:
-- applications >= minApplications): the time from the proc's "Show from N stacks", the count
-- from where it counts. So what the game draws is right by construction. If the container, the
-- filter or a widget is missing, that part never shows, and /mp status says why.
--
-- One container per unit: the player's (procs, Arcane Blast's debuff, the shields' times in
-- Barrier.lua) and the target's (Fire Vulnerability), told when the target changes.
--
-- While the game's frames are ready they own what they draw, in and out of combat: the alert
-- writes no time left and no count of its own for a real proc (it still does for tests and
-- placing), and a proc the game draws whole shows no alert of MageProcs. So nothing has to change
-- as combat starts, which matters: in combat the game's frames are forbidden and MageProcs can't
-- change anything inside them (seen in game, 20 Oct 2026: "calling 'SetScale' on bad self",
-- though IsForbidden still says no). They are readied out of combat at rest: over the alert's own
-- time and count, or at the alert's place for the whole alert. Out of combat they also follow the
-- alert's pop and fade (Alerts.lua calls Follow every frame while the alert shows): on Forever the
-- game's frames run no OnUpdate of their own (seen with the Polymorph timer, 19 Oct 2026).
--
-- Self-check, out of combat (the buff can be read then): whether the buff has enough stacks for
-- a frame is compared with whether the game shows it. That is known where the game's frames run
-- their OnUpdate, and for a proc found without its IDs (Arcane Blast's debuff) where the game
-- answers plainly whether its frame shows; elsewhere nothing is compared (/mp status says so). A
-- disagreement that lasts turns the game's frames off for that proc on this client build. A buff
-- ID the filter doesn't know yet (the buff found by its name) is learned rather than counted as a
-- miss.
--
-- Settings (General): db.gameData, the time and the count over MageProcs' own alert;
-- db.gameAlert, the whole alert for a proc MageProcs can't see in combat (an effect on the target
-- is always drawn by the game: there is no other way to show it).
local _, ns = ...
local U, L, Styles = ns.U, ns.L, ns.Styles

local GetTime, pcall, ipairs, pairs, type, max = GetTime, pcall, ipairs, pairs, type, math.max

local G = {}
ns.GameAura = G

G.PATH = "game-aura"                    -- its name in the self-check (/mp status)
local SEEN = 0.25                        -- seconds: a frame whose OnUpdate ran this recently is up
local CONFIRM = 1.5                      -- seconds a disagreement lasts before it counts as a miss
local MAX_IDS = 10                       -- buff IDs learned per proc, at most
local TIME_W, TIME_H = 90, 36            -- the game's time left (Cooldown widget)
local TIME_Y = -48                       -- where it goes for a style that writes no timer of its own
local BREATH = 0.9                       -- seconds of the game-drawn alert's breathing, each way
local EDGE_W = 180                       -- the screen-edge glow's width (as Alerts.lua's)
-- "body" (1.13.0, a proc whose own reading comes first: Arcane Blast) is the whole alert at
-- rest, drawn by the game while MageProcs's own alert isn't up: with the time and the count it is
-- the game's whole alert, never their numbers floating without it (reported on 1.12.0: "if your
-- first Arcane Blast also triggers Clearcasting, the tracker has no icon")
local KINDS = { "time", "count", "body" }
-- "stackN" (1.15.0): a part of the whole alert the game draws that follows the stacks, in a frame
-- of its own the game's stack filter shows from N stacks: the Nth light of Stack pips, the right
-- side of a two-sided style for a proc with charges (reported on 1.14.0: "Stack Pips for Winter's
-- Chill always show all the pips even though I have 1 stack"; "1 stack of fingers of frost
-- animation should drop off when a stack is consumed"). Made out of combat when the look needs them
local function Each(list) return list.kinds or KINDS end

local containers = {}                    -- unit (or a proc's own key) -> the game's aura container
local holders = {}                       -- a proc's own key -> MageProcs's frame its container sits in
local broken                             -- "nocontainer" / "refused" / "nofilter": can't be used here
local slots = {}                         -- proc key -> { time = slot, count = slot }
local modes = {}                         -- proc key -> "overlay" / "full" / "hidden", as last readied
local gen = 0                            -- the slots' generation: a new one when the ID list grows
local pending = false                    -- a change waits for the end of combat
local arming = {}                        -- proc key -> true while it is being readied
G.slots, G.modes = slots, modes

-- The most stacks a proc's buff can have (nil: it doesn't stack)
local function StackMax(p) return p.maxStacks or p.gameStacks end
G.StackMax = StackMax

-- The unit a proc's effect is on: the player, or the target (Fire Vulnerability)
local function UnitOf(p) return (p.aura and p.aura.unit) or "player" end
G.UnitOf = UnitOf
-- An effect on another unit: only the game shows it
local function OnOther(p) return UnitOf(p) ~= "player" end
G.OnOther = OnOther

local function Learned(key)
    local t = ns.db.stackIds[key]
    return type(t) == "table" and t or nil
end

-- The buff IDs that mean this proc: the known ones, and any learned on this account
function G.Ids(p)
    local list, seen = {}, {}
    local function add(id)
        if not seen[id] then seen[id] = true; list[#list + 1] = id end
    end
    for _, id in ipairs(p.aura and p.aura.ids or {}) do add(id) end
    for _, id in ipairs(Learned(p.key) or {}) do add(id) end
    return list
end
local function IdSet(p)
    local set = {}
    for _, id in ipairs(G.Ids(p)) do set[id] = true end
    return set
end
-- A proc the game's container looks for without its IDs (Arcane Blast's debuff on the player)
local function NoIds(p) return p.aura ~= nil and p.aura.game ~= nil and p.aura.game.noIds == true end
-- A proc whose own reading comes first (Arcane Blast): the game's time and count only stand in
-- when MageProcs has none of its own (G.Yield)
local function Yields(p) return p.aura ~= nil and p.aura.game ~= nil and p.aura.game.yield == true end

function G.OffForBuild(key) return ns.db.stacksOff[key] == U.Build() end

local function Wanted() return ns.db.gameData or ns.db.gameAlert end

-- Why the game can't draw anything of this proc now: nil when it can
function G.Why(p)
    if not (ns.isMage or p.custom) then return "notmage" end
    if not ns.Cfg(p.key).enabled then return "off" end
    if not Wanted() and not OnOther(p) then return "setting" end
    if broken then return broken end
    if G.OffForBuild(p.key) then return "selfoff" end
    if not slots[p.key] then return "notyet" end
    return nil
end

-- Whether the game would draw the whole alert of a proc MageProcs can't see (Engine.lua: no
-- chat hint about the Cooldown Manager then)
function G.CanDrawAll(p)
    return (ns.db.gameAlert or OnOther(p)) and not broken and not G.OffForBuild(p.key) and p.aura ~= nil
end

-- Whether another proc can blind this one's in-combat path for this character (it has that
-- proc's talent): Missile Barrage under Clearcasting
local function Blinded(p)
    local other = p.detect and p.detect.blindWith and ns.PROC_BY[p.detect.blindWith]
    return other ~= nil and ns.Engine.HasTalent(other)
end
G.Blinded = Blinded

-- Whether MageProcs itself sees the proc in combat: an in-combat path that hasn't missed the
-- buff and that no other proc can blind, or the Cooldown Manager tracking it (looked for now:
-- out of combat only). A path that can be blinded isn't enough on its own: with both procs up
-- MageProcs showed no alert while the game showed the buff's time over the empty place (1.8.0)
local function SeenInCombat(p)
    if OnOther(p) then return false end
    local m = ns.Engine.mem[p.key]
    if p.detect and not (m and m.broken) and not Blinded(p) then return true end
    if p.cdm and not (m and m.cdmBad) and ns.Detect.CooldownManagerState(p, nil, true) == "tracked" then return true end
    return false
end

-- What the game draws of this proc: the time and the count over the alert ("overlay"), the
-- whole alert ("full"), or nothing. An effect on the target: always the whole alert
local function Mode(p)
    if G.Why(p) then return "hidden" end
    -- A buff of the player's own shown while it is missing (Engine.lua): the game's frames show
    -- the buff when it is there, the opposite. Nothing of theirs is seen
    if ns.Engine.Missing(p.key) then return "hidden" end
    if OnOther(p) then return "full" end
    if SeenInCombat(p) then return ns.db.gameData and "overlay" or "hidden" end
    return ns.db.gameAlert and "full" or "hidden"
end

----------------------------------------------------------------------
-- The game's frames
----------------------------------------------------------------------
-- One container per unit (also Barrier.lua's, for the player's shields)
-- own: a container of its own (Arcane Blast's time, its count) inside a frame of MageProcs's
-- ("holder"), whose opacity MageProcs may change in combat (as Barrier.lua does): nothing inside
-- the game's frames is touched
local function Container(unit, own)
    unit = unit or "player"
    local key = own or unit
    if containers[key] or broken then return containers[key], holders[key] end
    local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
    if load then pcall(load, "Blizzard_AuraContainer") end
    local parent = UIParent
    if own then
        parent = CreateFrame("Frame", nil, UIParent)
        parent:SetAllPoints(UIParent)
    end
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, parent, "CustomAuraContainerTemplate")
    if not ok or not c or not c.AddAuraSlot then
        broken = "nocontainer"
        U.Debug("gac", "aura container (procs): %s", tostring(c))
        return nil
    end
    pcall(c.SetAllPoints, c, UIParent)
    pcall(c.SetUnit, c, unit)
    pcall(c.SetEnabled, c, true)
    containers[key] = c
    if own then holders[key] = parent end
    return c, holders[key]
end
G.Container = Container
function G.Broken() return broken end

-- The game's own formatters (C_StringUtil), made once: nil where the client has none
local timeFormatter, countFormatter, formattersTried
local function Formatters()
    if formattersTried then return end
    formattersTried = true
    local make = C_StringUtil and C_StringUtil.CreateNumericRuleFormatter
    if not make then return end
    local up = Enum and Enum.NumericRuleFormatRounding and Enum.NumericRuleFormatRounding.Up
    -- The time left as MageProcs writes its own: tenths under 3 s, whole seconds (rounded up) above
    local ok, f = pcall(make)
    if ok and f and pcall(f.SetBreakpoints, f, {
            { threshold = 0, format = "" },
            { threshold = 0.05, step = 0.1, format = "%.1f" },
            { threshold = 3, step = 1, rounding = up, format = "%.0f" } }) then
        timeFormatter = f
    end
    -- A count from 1 (the "x" is MageProcs's own text)
    ok, f = pcall(make)
    if ok and f and pcall(f.SetBreakpoints, f, { { threshold = 0, format = "" }, { threshold = 1, format = "%.0f" } }) then
        countFormatter = f
    end
end

-- A color curve for the time left: red from warnAt seconds down, white above (nil: none)
local curves = {}
local function WarnCurve(warn)
    if curves[warn] ~= nil then return curves[warn] or nil end
    curves[warn] = false
    local make = C_CurveUtil and C_CurveUtil.CreateColorCurve
    if not (make and CreateColor) then return nil end
    local ok, c = pcall(make)
    if not (ok and c) then return nil end
    if c.SetType and Enum and Enum.LuaCurveType then pcall(c.SetType, c, Enum.LuaCurveType.Step) end
    local red, white = CreateColor(1, 0.25, 0.2, 1), CreateColor(1, 1, 1, 1)
    if not (pcall(c.AddPoint, c, 0, red) and pcall(c.AddPoint, c, warn, red)
        and pcall(c.AddPoint, c, warn + 0.05, white)) then
        return nil
    end
    curves[warn] = c
    return c
end

-- The fewest stacks a frame shows from: the time from "Show from N stacks", the count from 2 (or
-- from 1, for a proc whose first stack counts, where the game's formatter can write it)
local function Gate(p, slot)
    local cfg = ns.Cfg(p.key)
    local from = (StackMax(p) and cfg.minStacks > 1) and cfg.minStacks or 0
    if slot.kind == "count" then return max(slot.countFrom or 2, from) end
    if slot.kind == "stack" then return max(slot.n, from) end
    -- A look of its own for a band of stacks: shown by the game from its first to its last
    -- (the gate's top, one stack over its last: the bar full there, see GateLook)
    if slot.kind == "look" then return max(slot.from or slot.n, from), (slot.to or StackMax(p) or 1) + 1 end
    return from
end

-- The game's stack filter, set again when the setting changed (out of combat)
local function SetGate(slot)
    local p = ns.PROC_BY[slot.key]
    local from, upto = Gate(p, slot)
    local most = max(from, upto or StackMax(p) or 1)
    if slot.gate == from and slot.gateTo == most then return true end
    local b = slot.button
    local ok, err = pcall(b.SetApplicationBar, b, slot.bar,
        { minApplications = from, maxApplications = most })
    if not ok then return false, err end
    slot.gate, slot.gateTo = from, most
    return true
end

-- The count: an "x", and the number the game writes (nothing below 2 stacks, or below 1 with the
-- game's formatter for a proc whose first stack counts)
local function NewCount(slot)
    local content = slot.content
    local text = Styles.Font(content, 18)
    text:ClearAllPoints()
    text:SetPoint("LEFT", content, "CENTER", 0, 0)
    text:SetJustifyH("LEFT")
    text:SetText("")
    local x = Styles.Font(content, 18)
    x:ClearAllPoints()
    x:SetPoint("RIGHT", content, "CENTER", 0, 0)
    x:SetJustifyH("RIGHT")
    x:SetText("x")
    slot.text, slot.x = text, x
    local b = slot.button
    local p = ns.PROC_BY[slot.key]
    local opts
    slot.countFrom = 2
    if p.countFrom == 1 then
        Formatters()
        if countFormatter then opts = { formatter = countFormatter } end
    end
    local ok, err = false, "no count widget"
    if type(b.SetApplicationCount) == "function" then
        ok, err = pcall(b.SetApplicationCount, b, text, opts)
        if not ok and opts then
            opts = nil
            ok, err = pcall(b.SetApplicationCount, b, text)
        end
    end
    if ok and opts then slot.countFrom = 1 end
    if not ok then
        slot.noWidget = true
        U.Debug("gacount", "the game's stack count: %s", tostring(err))
    end
end

-- The time left as a text the game keeps up to date (its options: the formatter, and the red for
-- the last seconds); false when the client refuses it
local function SetTimeText(slot)
    local b, fs = slot.button, slot.timeText
    local warn = ns.Cfg(slot.key).warnAt or 0
    Formatters()
    local opts = {}
    if timeFormatter then opts.textFormatter = timeFormatter end
    local curve = warn > 0 and WarnCurve(warn) or nil
    local prop = Enum and Enum.DurationTextBindingProperty and Enum.DurationTextBindingProperty.RemainingDuration
    if curve and prop then opts.textColor = { curve = curve, property = prop } end
    local ok, err = pcall(b.SetDurationText, b, fs, opts)
    if not ok then ok, err = pcall(b.SetDurationText, b, fs) end
    if not ok then
        U.Debug("gatext", "the game's time text: %s", tostring(err))
        return false
    end
    slot.warnSet = warn
    return true
end

-- The time left: the game's text (MageProcs's font and place), else its Cooldown widget's numbers
local function NewTime(slot)
    slot.arts = {}
    local b = slot.button
    if type(b.SetDurationText) == "function" then
        slot.timeText = Styles.Font(slot.content, 20)
        slot.timeText:SetText("")
        if SetTimeText(slot) then return end
        slot.timeText:Hide()
        slot.timeText = nil
    end
    local ok, cd = pcall(CreateFrame, "Cooldown", nil, slot.content, "CooldownFrameTemplate")
    if not ok or not cd then return end
    cd:SetSize(TIME_W, TIME_H)
    pcall(cd.SetDrawSwipe, cd, false)
    pcall(cd.SetDrawEdge, cd, false)
    pcall(cd.SetDrawBling, cd, false)
    pcall(cd.SetHideCountdownNumbers, cd, false)
    local okD, err = pcall(b.SetDurationCooldown, b, cd)
    if okD then
        slot.cd = cd
    else
        cd:Hide()
        U.Debug("gatime", "the game's time left: %s", tostring(err))
    end
end

-- What MageProcs draws inside the game's frame, once
local function Build(slot, b)
    if slot.button == b and slot.content then return end
    slot.button = b
    pcall(b.EnableMouse, b, false)
    if type(b.GetIcon) == "function" then
        local ok, icon = pcall(b.GetIcon, b)
        if ok and icon and icon.Hide then pcall(icon.Hide, icon) end
    end
    -- The game's stack filter. Without it a frame would show from the first stack whatever the
    -- settings say: nothing of the game's is used, and nothing shows
    slot.bar = b.bar
    local function refuse(err)
        slot.refused = true
        broken = "nofilter"
        U.Debug("gaf", "stack filter: %s", tostring(err))
        if slot.c then pcall(slot.c.SetAuraSlotEnabled, slot.c, slot.skey, false) end
    end
    if not (slot.bar and type(b.SetApplicationBar) == "function") then return refuse("no bar") end
    local parent = slot.bar
    if slot.kind == "look" then
        -- A look's band: its art in a frame clipped by the game's own stack bar (GateLook). The
        -- game shows the bar from the band's first stack and fills it with the real count: from
        -- the stack after its last the bar is full and the clip 0 pixels wide. Without the bar's
        -- fill the band isn't used (two looks would show at once): MageProcs's look as before
        local bar = slot.bar
        local okT = pcall(bar.SetStatusBarTexture, bar, "Interface\\Buttons\\WHITE8X8")
        local fill = okT and bar.GetStatusBarTexture and bar:GetStatusBarTexture()
        if not fill then
            slot.noGate = true
            return
        end
        pcall(bar.SetStatusBarColor, bar, 0, 0, 0, 0)
        local clip = CreateFrame("Frame", nil, bar)
        clip:SetClipsChildren(true)
        clip:SetPoint("TOPLEFT", fill, "TOPRIGHT", 0, 0)
        clip:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
        slot.clip = clip
        parent = clip
    end
    local content = CreateFrame("Frame", nil, parent)
    if slot.kind == "count" then content:SetSize(60, 30) else content:SetSize(Styles.BASE_W, Styles.BASE_H) end
    pcall(content.SetFrameStrata, content, "HIGH")
    content:SetAlpha(0)
    slot.content = content
    -- The count's widget first: where it counts from (the game's formatter) sets its filter
    if slot.kind == "count" then NewCount(slot) end
    local ok, err = SetGate(slot)
    if not ok then
        slot.content = nil
        content:Hide()
        return refuse(err)
    end
    if slot.kind == "time" then NewTime(slot) end
    if slot.kind == "body" or slot.kind == "stack" or slot.kind == "look" then slot.arts = {} end
    -- Where the game runs it (not on Forever, so far), only while it shows the frame: it tells
    -- the self-check that the frame is up
    content:SetScript("OnUpdate", function()
        slot.seenAt = GetTime()
        G.scriptsSeen = true
    end)
end

-- The glow on the screen edges, for a whole alert the game draws: inside its frame, so the game
-- shows and hides it with the alert; it breathes with the game's own animation
local function Edges(art, content)
    local e = art.edges
    if e then return e end
    e = CreateFrame("Frame", nil, content)
    e:SetAllPoints(UIParent)
    pcall(e.SetFrameStrata, e, "BACKGROUND")
    local tex = ns.MEDIA .. "Textures\\edge"
    local l = e:CreateTexture(nil, "ARTWORK")
    l:SetTexture(tex); l:SetBlendMode("ADD")
    l:SetPoint("TOPLEFT"); l:SetPoint("BOTTOMLEFT"); l:SetWidth(EDGE_W)
    local r = e:CreateTexture(nil, "ARTWORK")
    r:SetTexture(tex); r:SetBlendMode("ADD"); r:SetTexCoord(1, 0, 0, 1)
    r:SetPoint("TOPRIGHT"); r:SetPoint("BOTTOMRIGHT"); r:SetWidth(EDGE_W)
    e.l, e.r = l, r
    local ag = e:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    local fade = ag:CreateAnimation("Alpha")
    fade:SetDuration(BREATH)
    fade:SetFromAlpha(0.8)
    fade:SetToAlpha(0.45)
    e.ag = ag
    art.edges = e
    return e
end

-- Its breathing, the game's own animation: it plays in combat too, untouched
local function Breathe(s)
    if not s.pulse then return nil end
    local ag = s.pulse:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    local fade = ag:CreateAnimation("Alpha")
    fade:SetDuration(BREATH)
    fade:SetFromAlpha(s.pA + s.pB)
    fade:SetToAlpha(s.pA + s.pB * 0.6)
    return ag
end

-- The whole alert, at rest, for the game to show (one per style, made the first time). plan: the
-- parts that follow the stacks are drawn by frames of their own ("pips": every light dim here;
-- "sides": the left side only here), nil: all of it
local function Art(slot, a, cfg, plan, look)
    local key = Styles.Resolve(look and look.style or cfg.style, slot.key)
    local art = slot.arts[key]
    if not art then
        local f = CreateFrame("Frame", nil, slot.content)
        f:SetSize(Styles.BASE_W, Styles.BASE_H)
        f:SetPoint("CENTER", slot.content, "CENTER", 0, 0)
        local s = Styles.Build(f, key, a.P)
        local text = CreateFrame("Frame", nil, f)
        text:SetAllPoints(f)
        text:SetFrameLevel(f:GetFrameLevel() + 20)
        art = { frame = f, s = s, label = Styles.Font(text, 16), sub = Styles.Font(text, 12) }
        art.sub:SetTextColor(0.92, 0.92, 0.92)
        art.ag = Breathe(s)
        slot.arts[key] = art
    end
    local s = art.s
    local r, g, b = ns.Alerts.Dress(s, art.label, art.sub, art.frame, a.P, cfg, look and look.color)
    Styles.SetTime(s, "")
    if s.SetStacks then s.SetStacks(plan == "pips" and 0 or nil) end
    Styles.SetSides(s, plan == "sides" and 1 or 2)
    if s.pulse then s.pulse:SetAlpha(s.pA + s.pB) end
    if s.Animate then pcall(s.Animate, 0, nil, 1, nil, nil) end
    if art.ag and not art.ag:IsPlaying() then pcall(art.ag.Play, art.ag) end
    -- Bind Side bars' StatusBar natively to Blizzard's duration bar so it drains even in combat!
    if s.sideBars and s.sideBars[1] and slot.bar and type(slot.bar.SetDurationBar) == "function" then
        local dir = Enum and Enum.StatusBarTimerDirection and Enum.StatusBarTimerDirection.RemainingTime or 1
        local okBar = pcall(slot.bar.SetDurationBar, slot.bar, s.sideBars[1], { direction = dir })
        if okBar then s.gameDrivenBar = true end
    end
    -- Its moving parts too (the diamond, the sparks, the runes...): run by the game, they keep
    -- moving in combat (reported on 1.12.0: "the diamonds stay frozen")
    pcall(Styles.PlayLoops, s)
    -- The screen edges, with the alert or (only the edges) instead of it (the time's frame's)
    if cfg.edges and not look then
        local e = Edges(art, slot.content)
        e.l:SetVertexColor(r, g, b); e.r:SetVertexColor(r, g, b)
        e:SetScale(1 / max(0.1, cfg.scale))
        e:Show()
        if not e.ag:IsPlaying() then pcall(e.ag.Play, e.ag) end
    elseif art.edges then
        art.edges:Hide()
    end
    art.frame:SetShown(not (cfg.edges and cfg.edgesOnly))
    return art
end

-- Whether a frame is to be seen: never in a test or while placing, nor where it would be on its
-- own (an alert that shows only the screen edges, a part switched off)
local function Visible(cfg, a, mode, kind, plan)
    if mode == "hidden" or a.test or a:Placing() then return false end
    -- The lights say the count: no "x3" over them
    if kind == "count" and mode == "full" and plan == "pips" then return false end
    -- The whole alert standing in: over MageProcs's own place only (the game's whole alert, in
    -- "full", is the time's frame)
    if kind == "body" then return mode == "overlay" end
    if cfg.edges and cfg.edgesOnly and (mode == "overlay" or kind == "count") then return false end
    if kind == "count" then return cfg.showStacks and true or false end
    if mode == "overlay" then return cfg.showTimer and true or false end
    return true
end

-- The time's font: the style's own timer's, white (the game turns it red near the end if asked)
local function TimeFont(fs, anchor)
    if not fs then return end
    local size = 20
    if anchor and anchor.GetFont then
        local okF, _, sz = pcall(anchor.GetFont, anchor)
        if okF and type(sz) == "number" and sz > 0 then size = sz end
    end
    pcall(fs.SetFont, fs, Styles.FontFile(), size, "OUTLINE")
    pcall(fs.SetTextColor, fs, 1, 1, 1)
end

local function PlaceTime(slot, cfg, a, mode, vis, plan, bands)
    local content, cd, tt = slot.content, slot.cd, slot.timeText
    local art = mode == "full" and Art(slot, a, cfg, plan) or nil
    slot.art = art
    -- A look of its own per band of stacks (GameAura's "look" frames): the whole alert is theirs,
    -- this one's art only places the time and the count, over them
    for _, o in pairs(slot.arts) do
        o.frame:SetShown(o == art and not bands and not (cfg.edges and cfg.edgesOnly))
        if o.edges and o ~= art then o.edges:Hide() end
    end
    content:ClearAllPoints()
    content:SetPoint("CENTER", art and a.anchor or a.fader, "CENTER", 0, 0)
    content:SetScale(cfg.scale)
    pcall(content.SetFrameStrata, content, (art and not bands) and "MEDIUM" or "HIGH")
    local s = art and art.s or a.cur
    local anchor = s and s.timer
    local showTime = cfg.showTimer and not (cfg.edges and cfg.edgesOnly)
    -- The red for the last seconds changed: the game told again (out of combat)
    if tt and slot.warnSet ~= (cfg.warnAt or 0) then SetTimeText(slot) end
    for _, w in ipairs({ tt or false, cd or false }) do
        if w then
            w:ClearAllPoints()
            if anchor then
                w:SetPoint("CENTER", anchor, "CENTER", 0, 0)
            else
                w:SetPoint("CENTER", art and art.frame or a.fader, "CENTER", 0, TIME_Y)
            end
            w:SetShown(showTime and true or false)
        end
    end
    if tt then TimeFont(tt, anchor) end
    if cd and cd.GetCountdownFontString then
        local ok, fs = pcall(cd.GetCountdownFontString, cd)
        if ok and fs then TimeFont(fs, anchor) end
    end
    content:SetAlpha(vis and cfg.alpha or 0)
end

local function PlaceCount(slot, cfg, a, mode, vis)
    local content = slot.content
    content:ClearAllPoints()
    if mode == "full" then
        local t = slots[slot.key] and slots[slot.key].time
        local s = (t and t.art and t.art.s) or a.cur
        content:SetPoint("CENTER", a.anchor, "CENTER", s.stackX or 30, s.stackY or -28)
    else
        content:SetPoint("CENTER", a.stacksText, "CENTER", 0, 0)
    end
    content:SetScale(cfg.scale)
    if a.stackR then
        slot.text:SetTextColor(a.stackR, a.stackG, a.stackB)
        slot.x:SetTextColor(a.stackR, a.stackG, a.stackB)
    end
    content:SetAlpha(vis and cfg.alpha or 0)
end

-- The whole alert at rest, where MageProcs's own shows (its time and count go over it)
local function PlaceBody(slot, cfg, a, mode, vis)
    local content = slot.content
    local art = vis and Art(slot, a, cfg) or nil
    slot.art = art
    for _, o in pairs(slot.arts) do
        o.frame:SetShown(o == art and not (cfg.edges and cfg.edgesOnly))
        if o.edges and o ~= art then o.edges:Hide() end
    end
    content:ClearAllPoints()
    content:SetPoint("CENTER", a.anchor, "CENTER", 0, 0)
    content:SetScale(cfg.scale)
    pcall(content.SetFrameStrata, content, "MEDIUM")
    content:SetAlpha(vis and cfg.alpha or 0)
end

-- Which parts of a proc's whole alert follow the stacks in frames of their own, and from how
-- many stacks each one shows: "pips" (Stack pips, one light per stack, 1 to the most), "sides"
-- (a two-sided style for a proc with charges, "One side per charge": the right side from 2)
local function StackPlan(p, cfg)
    local style = Styles.Resolve(cfg.style, p.key)
    if style == "pips" and p.maxStacks and p.maxStacks > 1 then return "pips", 1, p.maxStacks end
    if cfg.sideCharge and p.gameStacks and Styles.HasSides(style, p.key) then return "sides", 2, 2 end
    return nil
end
G.StackPlan = StackPlan

-- A stack part's art: the style once more, with only that part left (the Nth light, lit; or the
-- right side), every other part hidden, so it adds just that over the whole alert
local function StackArt(slot, a, cfg, plan)
    local key = Styles.Resolve(cfg.style, slot.key)
    local art = slot.arts[key]
    if not art then
        local f = CreateFrame("Frame", nil, slot.content)
        f:SetSize(Styles.BASE_W, Styles.BASE_H)
        f:SetPoint("CENTER", slot.content, "CENTER", 0, 0)
        local s = Styles.Build(f, key, a.P)
        local unseen = CreateFrame("Frame", nil, slot.content)
        unseen:Hide()
        art = { frame = f, s = s, label = Styles.Font(unseen, 16), sub = Styles.Font(unseen, 12), ag = Breathe(s) }
        slot.arts[key] = art
    end
    local s = art.s
    ns.Alerts.Dress(s, art.label, art.sub, art.frame, a.P, cfg)
    Styles.SetTime(s, "")
    local keep = {}
    if plan == "pips" then
        if s.SetStacks then s.SetStacks(slot.n) end
        if s.pips and s.pips[slot.n] then keep[s.pips[slot.n]] = true end
    elseif plan == "sides" then
        Styles.SetSides(s, 2)
        for _, r in ipairs(s.right or {}) do keep[r] = true end
    end
    if s.pulse then s.pulse:SetAlpha(s.pA + s.pB) end
    if s.Animate then pcall(s.Animate, 0, nil, 1, nil, nil) end
    if art.ag and not art.ag:IsPlaying() then pcall(art.ag.Play, art.ag) end
    pcall(Styles.PlayLoops, s)
    Styles.Isolate(s, keep)
    return art
end

-- A stack part, where the whole alert the game draws is: shown while that part is in the look
local function PlaceStack(slot, cfg, a, mode, plan, from, to)
    local content = slot.content
    local wanted = plan ~= nil and slot.n >= from and slot.n <= to
    slot.idle = not wanted
    local vis = wanted and mode == "full" and not a.test and not a:Placing() and not (cfg.edges and cfg.edgesOnly)
    local art = vis and StackArt(slot, a, cfg, plan) or nil
    slot.art = art
    for _, o in pairs(slot.arts) do o.frame:SetShown(o == art) end
    content:ClearAllPoints()
    content:SetPoint("CENTER", a.anchor, "CENTER", 0, 0)
    content:SetScale(cfg.scale)
    pcall(content.SetFrameStrata, content, "MEDIUM")
    content:SetAlpha(vis and cfg.alpha or 0)
    return vis and true or false
end

-- A look of its own from a number of stacks (Appearance tab, 1.11.0) where the game draws the
-- whole alert (1.16.1, reported on 1.15.0: "I can't change the color per stack of Winter's
-- Chill"): MageProcs never knows the count there, so the alert kept its own look. The stacks
-- are cut into bands with one look each, and each band is a frame of the game's, shown by the
-- game only from its first stack to its last (its stack filter's min and max): the real count
-- picks the look. nil when the proc has no look of its own for any stacks
local function LookBands(p, cfg)
    local most = p.maxStacks
    if not (most and most > 1) or not ns.Alerts.HasStackLooks(cfg) then return nil end
    local bands = {}
    for n = 1, most do
        local st, co = ns.Alerts.LookFor(cfg, n)
        local sk = Styles.Resolve(st, p.key)
        local last = bands[#bands]
        if last and last.style == sk and last.color == co then
            last.to = n
        else
            bands[#bands + 1] = { from = n, to = n, style = sk, color = co }
        end
    end
    if #bands < 2 then return nil end
    return bands
end
G.LookBands = LookBands

-- A band's frame: its look, at rest, where the whole alert is, while that band is in use
local function PlaceLook(slot, cfg, a, mode, bands)
    local content = slot.content
    local band = bands and bands[slot.n]
    -- A band wholly under "Show from N stacks": never shown
    if band and (slot.gateTo or 0) <= (slot.gate or 0) then band = nil end
    slot.idle = band == nil
    local vis = band ~= nil and mode == "full" and not a.test and not a:Placing() and not (cfg.edges and cfg.edgesOnly)
    local art = vis and Art(slot, a, cfg, nil, band) or nil
    slot.art = art
    for _, o in pairs(slot.arts) do o.frame:SetShown(o == art) end
    -- The gate: the bar n steps long (its first stack to one over its last), so that one step is
    -- the alert's whole width; its right end past the alert's. Up to its last stack the part not
    -- filled covers the alert, one stack more and nothing is left
    local bar = slot.bar
    local steps = max(1, (slot.gateTo or 2) - (slot.gate or 1))
    local ext = max(Styles.BASE_W, Styles.BASE_H) * 2 * cfg.scale
    bar:ClearAllPoints()
    bar:SetSize(steps * ext, ext)
    bar:SetPoint("RIGHT", a.anchor, "CENTER", ext / 2, 0)
    content:ClearAllPoints()
    content:SetPoint("CENTER", a.anchor, "CENTER", 0, 0)
    content:SetScale(cfg.scale)
    pcall(content.SetFrameStrata, content, "MEDIUM")
    content:SetAlpha(vis and cfg.alpha or 0)
    return vis and true or false
end

-- The stack parts a look needs, made now (out of combat; the game may not take new frames in
-- combat). Each one more of the game's frames, made once per proc and kept
local NewSlot                            -- (below: one more frame of the game's for a proc)
local function Kinds(list)
    local kinds = {}
    for i, k in ipairs(KINDS) do kinds[i] = k end
    for n = 1, 10 do if list["stack" .. n] then kinds[#kinds + 1] = "stack" .. n end end
    for n = 1, 10 do if list["look" .. n] then kinds[#kinds + 1] = "look" .. n end end
    list.kinds = kinds
end
local looksRefused = false               -- the client gave no bar fill: no look per band, for the session
local function EnsureLooks(p, list, count)
    if looksRefused then return end
    local made = false
    for n = 1, count do
        local kind = "look" .. n
        if not list[kind] then
            local slot = NewSlot(p, "look", n)
            if not slot then return end
            if slot.noGate or not slot.content then
                if slot.c then pcall(slot.c.SetAuraSlotEnabled, slot.c, slot.skey, false) end
                looksRefused = true
                return
            end
            list[kind] = slot
            made = true
        end
    end
    if made or not list.kinds then Kinds(list) end
end
local function EnsureStacks(p, list, from, to)
    local made = false
    for n = from, to do
        local kind = "stack" .. n
        if not list[kind] then
            local slot = NewSlot(p, "stack", n)
            if not slot then return end
            list[kind] = slot
            made = true
        end
    end
    if made or not list.kinds then Kinds(list) end
end

-- Readies a proc's frames, at rest (out of combat; as combat starts, when the game may still
-- take it: trying, called through pcall). The alert hides or shows itself again when what the
-- game draws changes
local function Arm(key, trying)
    local list = slots[key]
    if not list or arming[key] then return end
    if not trying and U.InCombat() then
        pending = true
        return
    end
    arming[key] = true
    local p, cfg = ns.PROC_BY[key], ns.Cfg(key)
    local a = ns.Alerts:Get(key)
    local mode = Mode(p)
    local before = modes[key]
    modes[key] = mode
    -- The parts that follow the stacks, in frames of their own, for the whole alert the game
    -- draws. Over MageProcs's own alert the alert hides its right side itself, as up to 1.16.x
    -- (1.17.0 had the game draw it there, and in game it stayed after a charge was used)
    local plan, from, to = StackPlan(p, cfg)
    if mode ~= "full" then plan = nil end
    if plan and not trying and not U.InCombat() and not broken then EnsureStacks(p, list, from, to) end
    if plan and not list["stack" .. to] then plan = nil end   -- not made: the whole alert as before
    -- A look of its own per band of stacks, where the game draws the whole alert
    local bands = (mode == "full" and not plan) and LookBands(p, cfg) or nil
    if bands and not trying and not U.InCombat() and not broken then EnsureLooks(p, list, #bands) end
    if bands and not list["look" .. #bands] then bands = nil end
    local idleBefore = {}
    for _, kind in ipairs(Each(list)) do
        local s = list[kind]
        if s and (s.kind == "stack" or s.kind == "look") then idleBefore[kind] = s.idle and true or false end
    end
    -- The time first: the whole alert's art places the count
    for _, kind in ipairs(Each(list)) do
        local slot = list[kind]
        if slot and slot.content then
            if slot.kind == "stack" then
                SetGate(slot)
                slot.armed = PlaceStack(slot, cfg, a, mode, plan, from, to)
            elseif slot.kind == "look" then
                local band = bands and bands[slot.n]
                if band then slot.from, slot.to = band.from, band.to end
                SetGate(slot)
                slot.armed = PlaceLook(slot, cfg, a, mode, bands)
            else
                local vis = Visible(cfg, a, mode, kind, plan)
                SetGate(slot)
                if kind == "time" then
                    PlaceTime(slot, cfg, a, mode, vis, plan, bands)
                elseif kind == "count" then
                    PlaceCount(slot, cfg, a, mode, vis)
                else
                    PlaceBody(slot, cfg, a, mode, vis)
                end
                slot.armed = vis
            end
        end
    end
    local idleChanged = false
    for kind, was in pairs(idleBefore) do
        if (list[kind].idle and true or false) ~= was then idleChanged = true end
    end
    list.following, list.dimmed = nil, nil
    -- Only over MageProcs's own alert does its own reading come first
    if mode ~= "overlay" then
        for _, kind in ipairs(KINDS) do G.Yield(key, kind, false) end
    end
    arming[key] = nil
    if before ~= mode then
        G.Sync()
        a:UpdateTarget()
    elseif idleChanged then
        G.Sync()
    end
end

-- A buff of the player's own taken out (out of combat): its frames switched off and dropped
function G.Forget(key)
    local list = slots[key]
    if list then
        for _, kind in ipairs(Each(list)) do
            local s = list[kind]
            if s then
                if s.c then pcall(s.c.SetAuraSlotEnabled, s.c, s.skey, false) end
                if s.content then s.content:SetAlpha(0) end
                s.on = false
            end
        end
    end
    slots[key], modes[key], arming[key] = nil, nil, nil
end

-- A proc's frames readied again (its look or place changed, it entered or left the Cooldown
-- Manager): now out of combat, after the fight in it
function G.Rearm(key)
    if not slots[key] then return end
    if U.InCombat() then pending = true return end
    Arm(key)
end

local function ArmAll()
    pending = false
    for key in pairs(slots) do Arm(key) end
end

----------------------------------------------------------------------
-- What the alert asks (Alerts.lua)
----------------------------------------------------------------------
local function Ready(slot) return slot ~= nil and slot.on and slot.armed and slot.content ~= nil end

-- The game shows this proc's real time left: the alert writes none of its own
function G.OwnsTime(key)
    local list = slots[key]
    local s = list and list.time
    return Ready(s) and not s.yielded and (s.cd ~= nil or s.timeText ~= nil)
end
-- The game writes this proc's real stack count: the alert writes none of its own
function G.OwnsCount(key)
    local list = slots[key]
    local s = list and list.count
    return Ready(s) and not s.yielded and not s.noWidget
end

-- A proc whose own reading comes first (Arcane Blast, reported on 1.12.0: "the stacks still don't
-- show"): while MageProcs knows the count (its casts, its mana cost, the debuff) or the time,
-- it writes them itself and the game's frame for that part is hidden through its holder, a
-- frame of MageProcs's, so this works in combat too. The game's stand in only when MageProcs
-- knows nothing of it. In combat the game's container may not find a debuff on the player at
-- all (no match by ID is allowed for it, and its duration is secret), so the count never waits
-- on it. Called by the alert every frame; mine = MageProcs writes its own. For "body", the whole
-- alert at rest: mine = MageProcs's own alert is up
function G.Yield(key, kind, mine)
    local list = slots[key]
    local s = list and list[kind]
    if not (s and s.holder) then return end
    mine = (mine and modes[key] == "overlay") and true or false
    if s.yielded == mine then return end
    if pcall(s.holder.SetAlpha, s.holder, mine and 0 or 1) then s.yielded = mine end
end
-- The game draws this proc's whole alert: MageProcs shows none of its own
function G.DrawsAll(key)
    local list = slots[key]
    return modes[key] == "full" and Ready(list and list.time)
end

-- Out of combat, every frame while the alert shows: the game's time and count follow its pop
-- and fade; once it is gone they are readied for the next one
function G.Follow(key)
    local list = slots[key]
    if not list or modes[key] ~= "overlay" or U.InCombat() then return end
    local a = ns.Alerts.list[key]
    if not a then return end
    if not a.fader:IsShown() or a.vis == 0 then
        if list.following then Arm(key) end
        return
    end
    list.following = true
    local test = a.test or a:Placing()
    list.dimmed = test or nil             -- hidden for a test: readied again as combat starts
    local cfg = ns.Cfg(key)
    local sc = cfg.scale * (a.fader:GetScale() or 1)
    for _, kind in ipairs(Each(list)) do
        local s = list[kind]
        if s and s.content and s.armed then
            s.content:SetScale(sc)
            s.content:SetAlpha(test and 0 or cfg.alpha * a.fade)
        end
    end
end

-- The same, from the alert's frame loop: an error stops it for the session (the game's frames
-- stay hidden), once
function G.SafeFollow(key)
    if G.followBroken or not slots[key] then return end
    if not U.Guard("gameaura", G.Follow, key) then
        G.followBroken = true
        for _, list in pairs(slots) do
            for _, kind in ipairs(Each(list)) do
                local s = list[kind]
                if s then
                    s.armed = false
                    if s.content then pcall(s.content.SetAlpha, s.content, 0) end
                    if s.c then pcall(s.c.SetAuraSlotEnabled, s.c, s.skey, false) end
                    s.on = false
                end
            end
        end
    end
end

----------------------------------------------------------------------
-- Making the frames, switching them
----------------------------------------------------------------------
-- Each slot on or off, as the settings, the self-check and what it draws say
function G.Sync()
    for key, list in pairs(slots) do
        local on = G.Why(ns.PROC_BY[key]) == nil and modes[key] ~= "hidden" and not G.followBroken
        for _, kind in ipairs(Each(list)) do
            local s = list[kind]
            local want = on and not (s and s.idle)
            if s and s.c and not s.refused and s.on ~= want then
                s.on = want
                pcall(s.c.SetAuraSlotEnabled, s.c, s.skey, want and true or false)
            end
        end
    end
end

-- How the game's container looks for a proc's buff: its filter and candidates
local function Filters(p)
    local game = p.aura.game or {}
    local cand = {}
    if not game.noIds then cand.includeSpellIDs = IdSet(p) end
    if game.maxDuration then cand.maxDuration = game.maxDuration end
    return game.filter or "HELPFUL", cand
end

-- One frame of the game's for a proc (out of combat), of a kind; for "stack", n: how many stacks
-- it shows from. A proc whose own reading comes first has a holder of MageProcs's own per kind
-- (G.Yield); its stack parts need none. nil when the game refused it
NewSlot = function(p, kind, n)
    local c, holder = Container(UnitOf(p), (Yields(p) and kind ~= "stack" and kind ~= "look") and (p.key .. "_" .. kind) or nil)
    if not c then return nil end
    if holder then pcall(holder.SetAlpha, holder, 1) end   -- a new slot starts shown
    local slot = { key = p.key, kind = kind, n = n, c = c, holder = holder,
                   skey = ("mageprocs_%s_%s%s_%d"):format(p.key, kind, n and tostring(n) or "", gen) }
    local filter, cand = Filters(p)
    local ok, res = pcall(c.AddAuraSlot, c, slot.skey, filter, {
        templateNames = { "MageProcsAuraTemplate" },
        initializeFrame = function(b) pcall(Build, slot, b) end,
        candidateFilters = cand,
    })
    if not ok then
        broken = "refused"
        U.Debug("gas", "aura container slot (procs): %s", tostring(res))
        return nil
    end
    if type(res) == "table" and not slot.content then pcall(Build, slot, res) end
    if broken then return nil end
    return slot
end

-- A proc's frames (out of combat: the game may not take new ones in combat). Made again when
-- its ID list grows: new slots, the old ones switched off.
local function Setup(p)
    if not ((ns.isMage or p.custom) and p.aura and (Wanted() or OnOther(p)) and ns.Cfg(p.key).enabled) or broken or U.InCombat() then
        return
    end
    if not Container(UnitOf(p)) then return end
    gen = gen + 1
    local old = slots[p.key]
    if old then
        for _, kind in ipairs(Each(old)) do
            local s = old[kind]
            if s then
                if s.c then pcall(s.c.SetAuraSlotEnabled, s.c, s.skey, false) end
                if s.content then s.content:SetAlpha(0) end
            end
        end
    end
    slots[p.key] = nil
    local list = {}
    for _, kind in ipairs(KINDS) do
        if kind == "time" or (kind == "count" and StackMax(p)) or (kind == "body" and Yields(p)) then
            local slot = NewSlot(p, kind)
            if not slot then return end
            list[kind] = slot
        end
    end
    slots[p.key] = list
    G.Sync()
    Arm(p.key)
end
G.Setup = Setup

local function SetupAll()
    for _, p in ipairs(ns.PROCS) do
        if ns.Cfg(p.key).enabled and not slots[p.key] then Setup(p) end
    end
end

-- A buff ID the filter didn't know, found by the buff's name out of combat
local function Learn(p, id)
    if type(id) ~= "number" or NoIds(p) or IdSet(p)[id] then return end
    local list = Learned(p.key) or {}
    if #list >= MAX_IDS then return end
    list[#list + 1] = id
    ns.db.stackIds[p.key] = list
    U.Debug("gaid" .. id, "%s: buff %d learned for what the game draws", ns.Info(p.key).name, id)
    Setup(p)
    ns.Sound.SyncNative()
end
G.Learn = Learn

----------------------------------------------------------------------
-- Self-check, out of combat (from the engine's checks)
----------------------------------------------------------------------
-- Whether the game shows a slot's frame, as far as can be told: its OnUpdate ran just now (a
-- client whose container frames run scripts), or, for a proc found without its IDs, the game's
-- own plain answer (nil when it gives none, or a secret)
local function Showing(p, s, now)
    if G.scriptsSeen then return s.seenAt ~= nil and now - s.seenAt < SEEN end
    if not NoIds(p) then return nil end
    local function plain(f)
        if not (f and f.IsShown) then return nil end
        local ok, v = pcall(f.IsShown, f)
        if not ok or U.IsSecret(v) or type(v) ~= "boolean" then return nil end
        return v
    end
    local b, bar = plain(s.button), plain(s.bar)
    if b == nil or bar == nil then return nil end
    return b and bar
end

-- The buff as the client shows it (m.auraState, m.auraStacks, m.auraId) against whether the
-- game's frames show. Returns true while a disagreement waits to be confirmed.
function G.Check(p, m, now)
    local list = slots[p.key]
    if not list or G.Why(p) or OnOther(p) then return false end
    local A = m.auraState
    -- In combat, or the buff unreadable: nothing to compare. With the interface hidden (Alt+Z)
    -- no frame draws at all
    if A == nil or U.InCombat() or (UIParent and UIParent.IsVisible and not UIParent:IsVisible()) then
        for _, kind in ipairs(Each(list)) do if list[kind] then list[kind].missSince = nil end end
        return false
    end
    if A == true and m.auraId and not NoIds(p) and not IdSet(p)[m.auraId] then
        Learn(p, m.auraId)                     -- not a miss: the filter didn't know this ID yet
        return false
    end
    local waiting = false
    for _, kind in ipairs(Each(list)) do
        local s = list[kind]
        local shown = s and not s.idle and s.content and s.gate and Showing(p, s, now)
        -- Without a way to know whether one shows: no comparing
        if shown ~= nil then
            local real = A == true and (m.auraStacks or 0) >= s.gate
            if real == shown then
                s.missSince = nil
                if real and not s.agreed then
                    s.agreed = true
                    ns.Verify(p.key, G.PATH, true)
                end
                if not real then s.agreed = nil end
            elseif not s.missSince then
                s.missSince, waiting = now, true
            elseif now - s.missSince >= CONFIRM then
                -- Lasting: what the game draws can't be trusted on this build
                ns.Verify(p.key, G.PATH, false)
                ns.db.stacksOff[p.key] = U.Build()
                for _, o in pairs(list) do
                    if type(o) == "table" then o.missSince = nil end
                end
                G.Sync()
                Arm(p.key)
                U.Debug(nil, "%s: what the game draws disagreed with the buff (off on this build, see /mp status)",
                    ns.Info(p.key).name)
                return false
            else
                waiting = true
            end
        end
    end
    return waiting
end

----------------------------------------------------------------------
-- Start, settings, /mp status, the options
----------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", U.Safe("gameaura", function(_, event)
    if event == "PLAYER_TARGET_CHANGED" then
        -- Another unit behind the same token: the target's container looks again (the call
        -- Blizzard exposes for "external events ... e.g. target changes"), in combat too
        local c = containers.target
        if c and type(c.UpdateAllAuras) == "function" then pcall(c.UpdateAllAuras, c) end
        return
    end
    if event == "PLAYER_REGEN_DISABLED" then
        -- A change that came late, or frames hidden for a test still on screen: ready them now,
        -- if the game still takes it. If it doesn't, they may be left unseen: the alert then
        -- writes its own time and count this fight, rather than nothing
        for key, list in pairs(slots) do
            if pending or list.dimmed then
                if not pcall(Arm, key, true) then
                    arming[key] = nil
                    for _, kind in ipairs(Each(list)) do
                        if list[kind] then list[kind].armed = false end
                    end
                end
            end
        end
        return
    end
    -- Out of combat again: everything readied as it should be now (late changes, frames the
    -- game wouldn't take as combat started). Still locked (an encounter, a battleground): the
    -- end of the lock is told later (U.FollowLocks)
    if U.InCombat() then return end
    -- An error out of combat stopped what the game draws (G.SafeFollow): it is given another
    -- chance now, once per lock, rather than nothing until a reload (reported on 1.14.0: "the
    -- fingers proc will error and stop showing. just reload ui to fix"). The error is kept for
    -- /mp errors either way
    if G.followBroken then
        G.followBroken = nil
        for _, list in pairs(slots) do
            for _, s in pairs(list) do
                if type(s) == "table" then s.on = nil end
            end
        end
    end
    SetupAll()
    G.Sync()
    ArmAll()
end))

function G.Start()
    pcall(ev.RegisterEvent, ev, "PLAYER_REGEN_ENABLED")   -- a login, a switch-on or a change in combat
    pcall(ev.RegisterEvent, ev, "PLAYER_REGEN_DISABLED")
    pcall(ev.RegisterEvent, ev, "PLAYER_TARGET_CHANGED")
    U.FollowLocks(ev)
    SetupAll()
end

-- The talents changed: a proc that another one can blind (Blinded) may now need the game to draw
-- its whole alert, or no longer
local blindSeen = {}                     -- proc key -> Blinded(p), as last readied
function G.TalentsChanged()
    for key in pairs(slots) do
        local b = Blinded(ns.PROC_BY[key])
        if blindSeen[key] ~= b then
            blindSeen[key] = b
            if U.InCombat() then pending = true else Arm(key) end
        end
    end
end

-- A proc switched on (its frames made if needed) or off, a profile, a General setting changed
function G.SettingsChanged()
    SetupAll()
    G.Sync()
    if U.InCombat() then pending = true else ArmAll() end
end

-- What the game draws of a proc, in words (/mp status, the Info tab)
function G.StateText(p)
    local why = G.Why(p)
    if why then return L["GA_STATE_" .. why] end
    return L["GA_MODE_" .. (modes[p.key] or "hidden")]
end

-- The Info tab's line: only when the game draws the whole alert
function G.InfoLine(key)
    local p = ns.PROC_BY[key]
    if modes[key] == "full" and G.Why(p) == nil then return OnOther(p) and L.GA_INFO_TARGET or L.GA_INFO_FULL end
    return nil
end

function G.Status()
    for _, p in ipairs(ns.PROCS) do
        if p.aura and (ns.Cfg(p.key).enabled or slots[p.key]) then
            local v = ns.VerifyResult(p.key, G.PATH)
            local check = v and ("[%d/%d]"):format(v.agree, v.agree + v.disagree) or "-"
            if not G.scriptsSeen and not NoIds(p) then check = check .. " (" .. L.SHEEP_NO_SCRIPTS .. ")" end
            U.Print(L.GA_STATUS:format(ns.Info(p.key).name, G.StateText(p), check))
        end
    end
end
