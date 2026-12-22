-- MageProcs: the Polymorph timer ("the sheep"): the Polymorph icon, little Zzz rising from it,
-- and the time left.
--
-- In combat Forever hides every effect on other units from addons: MageProcs can't read whether
-- a sheep is there, nor for how long. It never guesses: a timer that stays up when the sheep was
-- resisted or broken is worse than none. Instead it hands the game's aura container
-- (Blizzard_AuraContainer, as Shadowflare's AuraShow does for buffs) one frame per unit that can
-- carry the sheep: the target, the focus and each nameplate. The filter lets through only the
-- player's own Polymorph. The game shows that frame while the Polymorph is really there, hides it
-- when it ends, breaks or never landed, and counts the real time left on a Cooldown widget it
-- drives. If the container is missing or refuses the filter, nothing ever shows.
--
-- The same sheep can be the target and have a nameplate: both frames then show, at the same
-- place, with the same look, animated from the clock (not from when each one appeared), so they
-- cover each other exactly. On Forever the game's frames run no OnUpdate of their own, and in
-- combat they take no change from addons (seen in game, 19 Oct 2026): the Zzz are the game's own
-- looping animations, set up out of combat (see NewZ); a change of look waits for the fight's end.
--
-- A unit that dies, or a nameplate that goes away, can't carry the sheep: the game's container
-- isn't told in combat (seen in game: the timer stayed on a killed sheep until the fight ended),
-- so MageProcs asks it again for that unit, and switches the frame off while the unit is dead
-- (a light check, all through combat and for as long as a sheep can last after a Polymorph).
--
-- Self-check, out of combat only (effects on units can be read then): what the player's
-- Polymorph on a unit really is is compared with whether the game's frame for that unit shows.
-- Whether a frame shows is only known when the game's frames run their OnUpdate; where they
-- don't, nothing is compared (/mp status says so). A disagreement that lasts turns the timer off
-- for this client build, with a chat line: nothing that could be wrong stays on screen. A
-- Polymorph ID the list doesn't know (seen out of combat or in the player's own casts) is added
-- rather than counted as a miss.
local _, ns = ...
local U, L = ns.U, ns.L

local GetTime, pcall, ipairs, pairs, type = GetTime, pcall, ipairs, pairs, type
local floor, ceil, max = math.floor, math.ceil, math.max

local S = {}
ns.Sheep = S

S.KEY = "sheep"
S.W, S.H = 160, 120                      -- the look's box, before its size setting
S.NAMEPLATES = 40
-- Polymorph (Classic ranks, which Forever keeps), and its Pig and Turtle forms
S.IDS = { 118, 12824, 12825, 12826, 28271, 28272 }
local FILTER = "HARMFUL|PLAYER"          -- the player's own effects only: never another mage's sheep
local ICON = "Interface\\Icons\\Spell_Nature_Polymorph"
local GLOW = ns.MEDIA .. "Textures\\glow"
local SEEN = 0.25                        -- seconds: a frame whose OnUpdate ran this recently is up
local CHECK_DELAY, CONFIRM = 0.5, 1.5    -- seconds: self-check after a change, then before a miss counts
local TEST_LEN = 20                      -- seconds a test sheep counts down from
local AWAKE = 70                         -- seconds after a Polymorph cast a sheep may still be up

S.LOOKS = { "dream", "clock", "compact" }

----------------------------------------------------------------------
-- The look: the same for the game's frames, the test sheep and the options' preview
----------------------------------------------------------------------
-- Where things go in each look (base units, the box's centre at 0, 0)
local LAYOUT = {
    dream   = { icon = 42, ix = 0, iy = 6, tx = 0, ty = -30, tsize = 17, zx = 14, zy = 14, rise = 30, zsize = 15 },
    clock   = { icon = 48, ix = 0, iy = 0, tx = 0, ty = 0, tsize = 19, zx = 16, zy = 16, rise = 30, zsize = 15, swipe = true },
    compact = { icon = 30, ix = -34, iy = 0, tx = -12, ty = 0, tsize = 24, zx = -24, zy = 10, rise = 22, zsize = 11, left = true },
}
local PERIOD = 2.4

local function SpellIcon()
    return (U.SpellIcon and U.SpellIcon(S.IDS[1])) or ICON
end

local function Font(parent, size)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(ns.Styles.FontFile(), size, "OUTLINE")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.8)
    return fs
end

-- The Zzz are the game's own animations (an animation group per Z, looping): made and started
-- out of combat, then played by the game itself. In combat the game refuses changes from addons
-- to anything inside its containers' frames (seen in game, 19 Oct 2026: moving the Zzz from Lua
-- raised an error every frame and they never moved), and it never needs one: nothing about them
-- changes. The test sheep and the options' preview have the same animations, so the three look
-- exactly alike. Each Z starts its loop when the clock says so (a third of a loop apart), so
-- every copy, wherever it was made, moves in step with the others.
local function NewZ(parent)
    local zf = CreateFrame("Frame", nil, parent)
    zf:SetSize(24, 24)
    zf.text = Font(zf, 15)
    zf.text:SetPoint("CENTER", zf, "CENTER", 0, 0)
    zf.text:SetText("Z")
    local ag = zf:CreateAnimationGroup()
    ag:SetLooping("REPEAT")
    local move = ag:CreateAnimation("Translation")
    move:SetDuration(PERIOD)
    move:SetOrder(1)
    local grow = ag:CreateAnimation("Scale")
    grow:SetDuration(PERIOD)
    grow:SetOrder(1)
    grow:SetScaleFrom(0.55, 0.55)
    grow:SetScaleTo(1.3, 1.3)
    local fadeIn = ag:CreateAnimation("Alpha")
    fadeIn:SetDuration(PERIOD * 0.15)
    fadeIn:SetOrder(1)
    fadeIn:SetFromAlpha(0)
    fadeIn:SetToAlpha(1)
    local fadeOut = ag:CreateAnimation("Alpha")
    fadeOut:SetStartDelay(PERIOD * 0.6)
    fadeOut:SetDuration(PERIOD * 0.4)
    fadeOut:SetOrder(1)
    fadeOut:SetFromAlpha(1)
    fadeOut:SetToAlpha(0)
    zf.ag, zf.move = ag, move
    return zf
end

-- live: the game's frame (the time comes from the game's Cooldown widget); else a test or
-- preview sheep that shows a made-up time
local function NewLook(parent, live)
    local v = { live = live, z = {} }
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(S.W, S.H)
    f:SetPoint("CENTER", parent, "CENTER", 0, 0)
    v.frame = f
    v.glow = f:CreateTexture(nil, "BACKGROUND")
    v.glow:SetTexture(GLOW)
    v.glow:SetBlendMode("ADD")
    v.back = f:CreateTexture(nil, "BORDER")
    v.back:SetColorTexture(0, 0, 0, 0.85)
    v.icon = f:CreateTexture(nil, "ARTWORK")
    v.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    v.icon:SetTexture(SpellIcon())
    for i = 1, 3 do v.z[i] = NewZ(f) end
    -- The time left: the game's Cooldown widget in its frames, a plain text otherwise. The
    -- clock look also draws the swipe over the icon.
    local ok, cd = pcall(CreateFrame, "Cooldown", nil, f, "CooldownFrameTemplate")
    if ok and cd then
        pcall(cd.SetDrawEdge, cd, false)
        pcall(cd.SetDrawBling, cd, false)
        pcall(cd.SetReverse, cd, true)
        v.cd = cd
    end
    v.time = Font(f, 17)
    v.time:SetShown(not live)
    return v
end

-- Starts each Z's loop when the clock is at the start of its third (never in combat in the
-- game's frames: those wait for the end of the fight)
local waiting = {}
local function PlayZ(zf, live)
    if live and U.InCombat() then
        waiting[zf] = true
        return
    end
    waiting[zf] = nil
    U.Guard("zzz", zf.ag.Play, zf.ag)
end
local function StartZzz(v)
    local now = GetTime()
    for i, zf in ipairs(v.z) do
        pcall(zf.ag.Stop, zf.ag)
        local t = (now / PERIOD + (i - 1) / 3) % 1
        local wait = (1 - t) * PERIOD
        if wait >= PERIOD - 0.01 then wait = 0 end
        local token = {}
        zf.token = token
        C_Timer.After(wait, function() if zf.token == token then PlayZ(zf, v.live) end end)
    end
end
function S.PlayWaiting()
    for zf in pairs(waiting) do PlayZ(zf, true) end
end

-- Puts the settings into a look (in the game's frames: out of combat only, see Place)
local function ApplyLook(v, cfg)
    local lay = LAYOUT[cfg.look] or LAYOUT.dream
    local r, g, b = ns.Alerts.Color(cfg)
    local lr, lg, lb = ns.Styles.Light(r, g, b, 0.55)
    local s = lay.icon
    v.icon:ClearAllPoints()
    v.icon:SetPoint("CENTER", v.frame, "CENTER", lay.ix, lay.iy)
    v.icon:SetSize(s, s)
    v.back:ClearAllPoints()
    v.back:SetPoint("TOPLEFT", v.icon, "TOPLEFT", -2, 2)
    v.back:SetPoint("BOTTOMRIGHT", v.icon, "BOTTOMRIGHT", 2, -2)
    v.glow:ClearAllPoints()
    v.glow:SetPoint("CENTER", v.icon, "CENTER", 0, 0)
    v.glow:SetSize(s * 2.2, s * 2.2)
    v.glow:SetVertexColor(r, g, b)
    v.glow:SetAlpha(0.45)
    -- The Zzz: from the icon's corner, up and to the side, a little bigger as they go
    for _, zf in ipairs(v.z) do
        zf.text:SetFont(ns.Styles.FontFile(), lay.zsize, "OUTLINE")
        zf.text:SetTextColor(lr, lg, lb)
        zf:ClearAllPoints()
        zf:SetPoint("CENTER", v.frame, "CENTER", lay.zx, lay.zy)
        zf.move:SetOffset(lay.rise * 0.9, lay.rise)
        zf:SetShown(cfg.showZzz and true or false)
    end
    if v.lay ~= lay or not v.started then
        v.started = true
        StartZzz(v)
    end
    v.lay = lay
    -- The time: on the icon (clock), under it (dream) or beside it (compact)
    local function place(region)
        region:ClearAllPoints()
        if lay.left then
            region:SetPoint("LEFT", v.frame, "CENTER", lay.tx, lay.ty)
        else
            region:SetPoint("CENTER", v.frame, "CENTER", lay.tx, lay.ty)
        end
    end
    v.time:SetFont(ns.Styles.FontFile(), lay.tsize, "OUTLINE")
    v.time:SetTextColor(lr, lg, lb)
    place(v.time)
    v.time:SetShown((not v.live) and cfg.showTime and true or false)
    local cd = v.cd
    if cd then
        cd:ClearAllPoints()
        if lay.swipe then
            cd:SetAllPoints(v.icon)
        else
            cd:SetSize(lay.tsize * 4, lay.tsize * 2)
            place(cd)
        end
        pcall(cd.SetDrawSwipe, cd, lay.swipe and true or false)
        -- The game's numbers show in its frames only; a test sheep has its own text
        pcall(cd.SetHideCountdownNumbers, cd, not (v.live and cfg.showTime))
        if cd.GetCountdownFontString then
            local okF, fs = pcall(cd.GetCountdownFontString, cd)
            if okF and fs then
                pcall(fs.SetFont, fs, ns.Styles.FontFile(), lay.tsize, "OUTLINE")
                pcall(fs.SetTextColor, fs, lr, lg, lb)
                if lay.left then pcall(fs.SetJustifyH, fs, "LEFT") end
            end
        end
        cd:SetShown(v.live or lay.swipe)
    end
end

-- How many of a look's Zzz the game is playing (for /mp status)
local function Playing(v)
    local n = 0
    for _, zf in ipairs(v.z) do
        local ok, on = pcall(zf.ag.IsPlaying, zf.ag)
        if ok and U.bool(on) == true then n = n + 1 end   -- inside the game's frame: maybe a secret
    end
    return n
end

-- A made-up time for a test or preview sheep (seconds left of total)
local function FakeTime(v, left, total)
    v.time:SetText(("%d"):format(max(0, ceil(left))))
    if v.cd and v.lay and v.lay.swipe and v.fakeStart ~= total then
        v.fakeStart = total
        pcall(v.cd.SetCooldown, v.cd, GetTime() - (total - left), total)
    end
end

-- For the options' preview: a sheep in a frame, its made-up time counting while it shows
function S.NewPreview(parent)
    local v = NewLook(parent, false)
    local loopAt = GetTime()
    v.frame:SetScript("OnUpdate", U.Safe("sheep", function()
        local left = TEST_LEN - (GetTime() - loopAt) % TEST_LEN
        if left > TEST_LEN - 0.05 then v.fakeStart = nil end
        FakeTime(v, left, TEST_LEN)
    end))
    function v.Apply(cfg) ApplyLook(v, cfg) end
    return v
end

----------------------------------------------------------------------
-- State: whether the game's frames can be used here, and why not
----------------------------------------------------------------------
local containers = {}          -- unit token -> { c = container, unit, kind, slot = { skey, button, content, seenAt } }
local gen = 0                  -- the slots' generation: a new one when the ID list grows
local broken                   -- "nocontainer" / "refused" when the game's frames can't be made
local pendingRebuild = false
S.containers = containers

local function Cfg() return ns.TCfg(S.KEY) end

local function Kinds()
    local cfg = Cfg()
    return { target = cfg.fromTarget, focus = cfg.fromFocus, nameplate = cfg.fromNameplates }
end

-- The IDs the filter lets through: the known ones, and any learned on this account
local function IdSet()
    local set = {}
    for _, id in ipairs(S.IDS) do set[id] = true end
    for _, id in ipairs(ns.db.sheepIds) do set[id] = true end
    return set
end

local function PolyName() return U.SpellName(S.IDS[1]) end

function S.OffForBuild() return ns.db.sheepOff == U.Build() end

-- Why it can't show now: nil when it can
function S.Why()
    if not ns.isMage then return "notmage" end
    if not Cfg().enabled then return "off" end
    if broken then return broken end
    if S.OffForBuild() then return "selfoff" end
    return nil
end

local function InCombat() return U.InCombat() end

----------------------------------------------------------------------
-- The game's frames
----------------------------------------------------------------------
local pendingApply = false
local function Place(slot)
    local b = slot.button
    if not (b and slot.content) then return end
    if InCombat() then
        pendingApply = true                    -- the game takes no change to its frames in combat
        return
    end
    local cfg = Cfg()
    pcall(b.SetSize, b, S.W * cfg.scale, S.H * cfg.scale)
    -- What MageProcs draws sits at the timer's place on the screen, whatever place the game's
    -- container gives its frame: the container lays its frames out itself, so the frame moved
    -- to the place didn't stay there and the timer showed where the game put it, not where it
    -- was placed (reported on 1.14.0: "is there any way to move the sheep ... it does not appear
    -- as adjustable"). Its offsets are in its own units, scaled
    local content = slot.content
    content:SetScale(cfg.scale)
    content:ClearAllPoints()
    content:SetPoint("CENTER", UIParent, "CENTER", cfg.x / cfg.scale, cfg.y / cfg.scale)
    content:SetAlpha(cfg.alpha)
    ApplyLook(slot.look, cfg)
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
    local content = CreateFrame("Frame", nil, b)
    content:SetSize(S.W, S.H)
    content:SetPoint("CENTER", b, "CENTER", 0, 0)
    slot.content = content
    local look = NewLook(content, true)
    slot.look = look
    if look.cd then
        local ok, err = pcall(b.SetDurationCooldown, b, look.cd)
        if not ok then U.Debug("sheepcd", "sheep time left: %s", tostring(err)) end
    end
    -- Where the game runs it (not on Forever, so far), only while it shows the frame: then it
    -- tells the self-check that the frame is up
    content:SetScript("OnUpdate", function()
        slot.seenAt = GetTime()
        S.scriptsSeen = true
    end)
    Place(slot)
end

local function SetSlotOn(e, on)
    local slot = e.slot
    if not slot or slot.on == on then return end
    slot.on = on
    pcall(e.c.SetAuraSlotEnabled, e.c, slot.skey, on)
end

-- Every slot on or off, as the settings and the state say (off while its unit is dead)
function S.Sync()
    local why, kinds = S.Why(), Kinds()
    for _, e in pairs(containers) do SetSlotOn(e, why == nil and kinds[e.kind] and not e.dead and true or false) end
end

local function NewContainer(unit, kind)
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, UIParent, "CustomAuraContainerTemplate")
    if not ok or not c or not c.AddAuraSlot then
        broken = "nocontainer"
        U.Debug("sheepc", "aura container: %s", tostring(c))
        return nil
    end
    pcall(c.SetAllPoints, c, UIParent)
    pcall(c.SetFrameStrata, c, "MEDIUM")
    pcall(c.SetUnit, c, unit)
    pcall(c.SetEnabled, c, true)
    local e = { c = c, unit = unit, kind = kind }
    containers[unit] = e
    return e
end

local function AddSlot(e, ids)
    local slot = { skey = "mageprocs_sheep_" .. gen }
    e.slot = slot
    local ok, res = pcall(e.c.AddAuraSlot, e.c, slot.skey, FILTER, {
        templateNames = { "MageProcsSheepTemplate" },
        initializeFrame = function(b) pcall(Build, slot, b) end,
        candidateFilters = { includeSpellIDs = ids },
    })
    if not ok then
        e.slot = nil
        broken = "refused"
        U.Debug("sheeps", "aura container slot: %s", tostring(res))
        return
    end
    if type(res) == "table" and not slot.content then pcall(Build, slot, res) end
end

-- The units to watch, and a frame for each one (out of combat: the game may not take new ones
-- in combat). Called again when the ID list grows: new slots, the old ones switched off.
function S.Setup()
    if not ns.isMage or broken or InCombat() then return end
    local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
    if load then pcall(load, "Blizzard_AuraContainer") end
    gen = gen + 1
    local ids = IdSet()
    local units = { { "target", "target" }, { "focus", "focus" } }
    for i = 1, S.NAMEPLATES do units[#units + 1] = { "nameplate" .. i, "nameplate" } end
    for _, u in ipairs(units) do
        local e = containers[u[1]] or NewContainer(u[1], u[2])
        if not e then break end
        if e.slot then
            SetSlotOn(e, false)
            if e.slot.button then pcall(e.slot.button.Hide, e.slot.button) end
        end
        AddSlot(e, ids)
        if broken then break end
    end
    if broken then
        for _, e in pairs(containers) do SetSlotOn(e, false) end
        return
    end
    pendingRebuild = false
    S.Sync()
    S.ApplyAll()
end

-- The look and place after a setting changes
function S.ApplyAll()
    for _, e in pairs(containers) do
        if e.slot then Place(e.slot) end
    end
    if S.demo then S.ApplyDemo() end
end

-- A unit token now names another unit, or none: the game's frame is asked again. The game's
-- container doesn't do it itself (its unit token is the same; only that unit's own aura changes
-- reach it), so without this the frame kept the last unit's sheep: on a new target, the old
-- sheep's icon and Zzz stayed (its time cleared once that sheep broke), or two copies counted
-- different times. UpdateAllAuras is what Blizzard exposes for this ("external events ... e.g.
-- target changes"). SetUnit with the same token does nothing and nil is refused, so the
-- fallback for a client without it goes through another token
local function Refresh(unit)
    local e = containers[unit]
    if not e then return end
    if type(e.c.UpdateAllAuras) == "function" then
        pcall(e.c.UpdateAllAuras, e.c)
    else
        pcall(e.c.SetUnit, e.c, "none")
        pcall(e.c.SetUnit, e.c, unit)
    end
    S.diag.refreshes = (S.diag.refreshes or 0) + 1
    if e.dead then
        e.dead = nil
        S.Sync()
    end
end

-- What the game answers, for /mp status: whether its answers came back plain or secret
S.diag = { wakes = 0 }

-- A yes/no from the game: true / false when it says so plainly, nil when it can't be read
local KEYS = {}
for _, f in ipairs({ "shown", "exists", "dead" }) do KEYS[f] = { f .. "Plain", f .. "Secret" } end
local function Plain(field, fn, a)
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, a)
    if not ok then return nil end
    local k = KEYS[field]
    if U.IsSecret(v) then
        S.diag[k[2]] = true
        return nil
    end
    if type(v) ~= "boolean" then return nil end
    S.diag[k[1]] = true
    return v
end

----------------------------------------------------------------------
-- While a sheep may be up: the Zzz move, and a dead unit's frame goes off
----------------------------------------------------------------------
local driver = CreateFrame("Frame")
driver:Hide()

-- A dead unit's frame goes within a tenth of a second. The Zzz are the game's own animations (NewZ):
-- nothing here moves them, so a tenth is enough (1.17.1: it ran 30 times a second over all 42 of
-- the game's frames, for nothing)
local STEP = 0.1
local since = STEP
local function Tick(_, elapsed)
    since = since + (elapsed or STEP)
    if since + 0.002 < STEP then return end
    since = 0
    local now = GetTime()
    if not InCombat() and not (S.awakeUntil and now < S.awakeUntil) then
        S.awakeUntil = nil
        driver:Hide()
        return
    end
    local changed = false
    for unit, e in pairs(containers) do
        local slot = e.slot
        local b = slot and slot.button
        -- A frame the game says plainly is hidden costs one question; only the others go on
        if b and slot.look and Plain("shown", b.IsShown, b) ~= false then
            local exists = Plain("exists", UnitExists, unit)
            if exists ~= false then
                -- A dead unit can't carry the sheep: its frame off until the unit changes
                if Plain("dead", UnitIsDead, unit) == true and not e.dead then
                    e.dead = true
                    changed = true
                end
            end
        end
    end
    if changed then S.Sync() end
end
S.Tick = Tick
driver:SetScript("OnUpdate", function(self, elapsed)
    if not U.Guard("sheep", Tick, self, elapsed) then
        S.driverBroken = true
        self:Hide()
    end
end)

-- Combat began, or a Polymorph was cast: dead units are watched for
function S.Wake(cast)
    if cast then
        S.awakeUntil = GetTime() + AWAKE
        S.diag.wakes = S.diag.wakes + 1
    end
    if next(containers) and not S.driverBroken then driver:Show() end
end
function S.Driving() return driver:IsShown() end

----------------------------------------------------------------------
-- Learning a Polymorph ID the list doesn't have
----------------------------------------------------------------------
local function Learn(id)
    if type(id) ~= "number" or IdSet()[id] then return end
    local list = ns.db.sheepIds
    if #list >= 20 then return end
    list[#list + 1] = id
    U.Debug("sheepid" .. id, "Polymorph %d learned", id)
    pendingRebuild = true
    if not InCombat() then S.Setup() end
end
S.Learn = Learn

----------------------------------------------------------------------
-- Self-check, out of combat
----------------------------------------------------------------------
-- Whether the player's own Polymorph is on a unit: true (and its ID), false, or nil when it
-- can't be read
local function Mine(unit)
    -- The game's answers may be secrets (another unit, in combat): never tested as they are
    if UnitExists then
        local okE, ex = pcall(UnitExists, unit)
        if okE and U.bool(ex) == false then return false end
    end
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not get then return nil end
    local set, name = IdSet(), PolyName()
    for i = 1, 40 do
        local ok, a = pcall(get, unit, i, FILTER)
        if not ok or U.IsSecret(a) then return nil end
        if not U.Has(a) then return false end
        if type(a) ~= "table" then return nil end
        local id, n = U.num(a.spellId), U.str(a.name)
        if not id and not n then return nil end
        if (id and set[id]) or (name and n == name) then return true, id end
    end
    return false
end
S.Mine = Mine

local checkQueued = false
local function Check()
    checkQueued = false
    if InCombat() or S.Why() or not next(containers) then return end
    -- With the interface hidden (Alt+Z) no frame draws, sheep or not: nothing to compare
    if UIParent and UIParent.IsVisible and not UIParent:IsVisible() then return end
    local now, kinds, again = GetTime(), Kinds(), false
    for unit, e in pairs(containers) do
        local slot = e.slot
        if slot and kinds[e.kind] then
            local real, id = Mine(unit)
            if real and id and not IdSet()[id] then
                Learn(id)                      -- not a miss: the filter didn't know this ID yet
                return
            end
            local shown = slot.seenAt ~= nil and now - slot.seenAt < SEEN
            -- Without the frames' OnUpdate there is no knowing whether one shows: no comparing
            if not S.scriptsSeen then real = nil end
            if real == nil then
                slot.missSince = nil
            elseif real == shown then
                slot.missSince = nil
                if real and not slot.agreed then
                    slot.agreed = true
                    ns.Verify(S.KEY, "container", true)
                end
                if not real then slot.agreed = nil end
            elseif not slot.missSince then
                slot.missSince = now
                again = true
            elseif now - slot.missSince >= CONFIRM - 0.05 then
                -- Lasting: the game's frame can't be trusted on this build
                ns.Verify(S.KEY, "container", false)
                ns.db.sheepOff = U.Build()
                S.Sync()
                U.Print(L.SHEEP_SELF_OFF)
                if ns.Options.Refresh then ns.Options:Refresh() end
                return
            else
                again = true
            end
        end
    end
    if again then
        checkQueued = true
        C_Timer.After(CONFIRM, S.SafeCheck)
    end
end
S.Check = Check
S.SafeCheck = U.Safe("sheep", function() checkQueued = false; Check() end)

function S.QueueCheck()
    if checkQueued or InCombat() then return end
    checkQueued = true
    C_Timer.After(CHECK_DELAY, S.SafeCheck)
end

-- After the self-check turned it off on this build: try again
function S.Retry()
    ns.db.sheepOff = nil
    S.Sync()
    S.QueueCheck()
    if ns.Options.Refresh then ns.Options:Refresh() end
end

----------------------------------------------------------------------
-- The test sheep (tests, placing): MageProcs's own frame, never the game's
----------------------------------------------------------------------
local function Demo()
    if S.demo then return S.demo end
    local anchor = CreateFrame("Frame", nil, UIParent)
    anchor:SetFrameStrata("MEDIUM")
    anchor:Hide()
    local look = NewLook(anchor, false)
    local d = { key = S.KEY, anchor = anchor, look = look, P = {} }
    function d:C() return Cfg() end
    function d:ApplyPosition() S.ApplyDemo(); S.ApplyAll() end
    function d:UpdateTarget()
        local on = (S.testUntil and GetTime() < S.testUntil) or (ns.Mover and ns.Mover.active and ns.Mover:Has(S.KEY))
        anchor:SetShown(on and true or false)
    end
    anchor:SetScript("OnUpdate", U.Safe("sheep", function()
        local now = GetTime()
        local placing = ns.Mover and ns.Mover.active and ns.Mover:Has(S.KEY)
        if S.testUntil and now >= S.testUntil and not placing then
            S.testUntil = nil
            anchor:Hide()
            return
        end
        if S.testUntil then FakeTime(look, S.testUntil - now, ns.db.testDuration) else FakeTime(look, TEST_LEN, TEST_LEN) end
    end))
    S.demo = d
    return d
end
-- What the placing mode moves
function S.Placer()
    S.ApplyDemo()
    return S.demo
end

function S.ApplyDemo()
    local d = Demo()
    local cfg = Cfg()
    d.P.name = S.Name()
    d.anchor:ClearAllPoints()
    d.anchor:SetPoint("CENTER", UIParent, "CENTER", cfg.x, cfg.y)
    d.anchor:SetSize(S.W * cfg.scale, S.H * cfg.scale)
    d.look.frame:SetScale(cfg.scale)
    d.anchor:SetAlpha(cfg.alpha)
    ApplyLook(d.look, cfg)
end

function S.Test()
    local d = Demo()
    S.ApplyDemo()
    S.testUntil = GetTime() + ns.db.testDuration
    d.look.fakeStart = nil
    d:UpdateTarget()
end

function S.StopTest()
    S.testUntil = nil
    if S.demo then S.demo:UpdateTarget() end
end

function S.Name() return PolyName() or L.SHEEP_NAME end
function S.Icon() return SpellIcon() end

----------------------------------------------------------------------
-- Events (Mages only)
----------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", U.Safe("sheep", function(_, event, unit, _, spellID)
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        -- The player's own cast is readable in combat: a Polymorph whose ID the list lacks
        local id = U.num(spellID)
        local name = id and U.SpellName(id)
        if id and (IdSet()[id] or (name and name == PolyName())) then
            Learn(id)
            S.Wake(true)
        end
        return
    end
    if event == "PLAYER_REGEN_DISABLED" then
        S.Wake()
        return
    end
    if event == "PLAYER_REGEN_ENABLED" then
        if InCombat() then return end          -- still locked: an encounter, a battleground
        -- An error stopped the watch for dead units: another chance now (the error is kept)
        S.driverBroken = nil
        if pendingRebuild or not next(containers) then S.Setup() end
        if pendingApply then
            pendingApply = false
            S.ApplyAll()
        end
        S.PlayWaiting()
        S.QueueCheck()
        return
    end
    if event == "PLAYER_TARGET_CHANGED" then Refresh("target")
    elseif event == "PLAYER_FOCUS_CHANGED" then Refresh("focus")
    elseif event == "NAME_PLATE_UNIT_ADDED" or event == "NAME_PLATE_UNIT_REMOVED" then Refresh(unit)
    elseif event == "UNIT_AURA" and (InCombat() or not containers[unit]) then return end
    S.QueueCheck()
end))

function S.Start()
    if not ns.isMage then return end
    for _, e in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED",
        "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UNIT_AURA" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    U.FollowLocks(ev)
    if not (ev.RegisterUnitEvent and pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_SUCCEEDED", "player")) then
        pcall(ev.RegisterEvent, ev, "UNIT_SPELLCAST_SUCCEEDED")
    end
    if Cfg().enabled then S.Setup() end     -- else made the first time it is switched on
end

-- A setting changed: switched on (and its frames made if needed), off, its look or place
function S.SettingsChanged()
    if ns.isMage and Cfg().enabled and not next(containers) and not broken then S.Setup() end
    S.Sync()
    S.ApplyAll()
end

----------------------------------------------------------------------
-- What the options and /mp status say about it
----------------------------------------------------------------------
function S.StateText()
    local why = S.Why()
    if why == nil then
        local v = ns.VerifyResult(S.KEY, "container")
        if v and v.agree > 0 then return "|cff40ff40" .. L.SHEEP_STATE_CHECKED:format(v.agree) .. "|r" end
        return "|cff40ff40" .. L.SHEEP_STATE_READY .. "|r"
    end
    local color = (why == "off" or why == "notmage") and "|cff9d9d9d" or "|cffff8040"
    return color .. L["SHEEP_STATE_" .. why] .. "|r"
end

function S.Status()
    local n = 0
    for _ in pairs(containers) do n = n + 1 end
    local v = ns.VerifyResult(S.KEY, "container")
    local check = v and ("[%d/%d]"):format(v.agree, v.agree + v.disagree) or "-"
    if not S.scriptsSeen then check = check .. " (" .. L.SHEEP_NO_SCRIPTS .. ")" end
    U.Print(L.SHEEP_STATUS:format(S.Name(), S.StateText(), n, check))
    -- What the game answered: helps tell why something doesn't move or go
    local d = S.diag
    local function word(f)
        if d[f .. "Secret"] and d[f .. "Plain"] then return L.SHEEP_DIAG_BOTH end
        if d[f .. "Secret"] then return L.SHEEP_DIAG_SECRET end
        if d[f .. "Plain"] then return L.SHEEP_DIAG_PLAIN end
        return "-"
    end
    local playing, all = 0, 0
    for _, e in pairs(containers) do
        if e.slot and e.slot.look then
            playing, all = playing + Playing(e.slot.look), all + 3
        end
    end
    U.Print(L.SHEEP_DIAG:format(d.wakes, playing, all, word("shown"), word("exists"), word("dead")))
end
