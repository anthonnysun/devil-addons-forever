-- MageProcs: the Ice Block timer (1.15.0, asked for by Pedro: "like the Polymorph timer, with the
-- time Ice Block has left"). While your Ice Block is up: its icon, snowflakes turning round it,
-- and the time left.
--
-- Real data only, as the Polymorph timer: in combat Forever hides your buffs from addons, so
-- MageProcs never counts the time itself. It hands the game's aura container (Blizzard_AuraContainer)
-- one frame for your own buffs, filtered to Ice Block's spell IDs: the game shows that frame while
-- Ice Block is really on you, hides it as soon as it ends or is cancelled, and writes the real time
-- left (its duration text, else the numbers of a Cooldown widget it drives). Out of combat the same:
-- nothing is read, nothing is guessed. If the container is missing or refuses the filter, nothing
-- ever shows.
--
-- Forever's client data (build 1.60.1.71139): Ice Block 11958 (and 27619, the same spell under
-- another ID), an aura on yourself, 10 s.
--
-- In combat, and under the game's other addon restrictions (U.InCombat), nothing inside the game's
-- frames can be changed (seen with the Polymorph timer, 19 Oct 2026): the shards turn with the
-- game's own animations, started out of combat, and a change of look or place waits for the end of
-- the fight. What MageProcs draws sits at the timer's place on the screen, whatever place the
-- container gives its frame.
local _, ns = ...
local U, L = ns.U, ns.L

local GetTime, pcall, ipairs, pairs, type = GetTime, pcall, ipairs, pairs, type
local ceil, max, cos, sin, pi = math.ceil, math.max, math.cos, math.sin, math.pi

local I = {}
ns.IceBlock = I

I.KEY = "iceBlock"
I.W, I.H = 160, 120                      -- the look's box, before its size setting
I.IDS = { 11958, 27619 }
local FILTER = "HELPFUL"                 -- your buffs (Ice Block is only ever your own)
local ICON = "Interface\\Icons\\Spell_Frost_Frost"
local TEX = ns.MEDIA .. "Textures\\"
local TEST_LEN = 10                      -- seconds a preview counts down from (Ice Block's own)
local SPIN = 7                           -- seconds the shards take to go round once
local SHARDS = 3

I.LOOKS = { "frozen", "clock", "compact" }

----------------------------------------------------------------------
-- The look: the same for the game's frame, the test timer and the options' preview
----------------------------------------------------------------------
-- Where things go in each look (base units, the box's centre at 0, 0); r: the shards' circle
local LAYOUT = {
    frozen  = { icon = 42, ix = 0, iy = 8, tx = 0, ty = -32, tsize = 18, r = 38, shard = 18 },
    clock   = { icon = 48, ix = 0, iy = 0, tx = 0, ty = 0, tsize = 20, r = 42, shard = 18, swipe = true },
    compact = { icon = 30, ix = -34, iy = 0, tx = -12, ty = 0, tsize = 24, r = 26, shard = 12, left = true },
}

local function SpellIcon() return (U.SpellIcon and U.SpellIcon(I.IDS[1])) or ICON end

local function Font(parent, size)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(ns.Styles.FontFile(), size, "OUTLINE")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.8)
    return fs
end

-- The game's formatter for the time: tenths under 3 s, whole seconds (rounded up) above
local formatter, formatterTried
local function Formatter()
    if formatterTried then return formatter end
    formatterTried = true
    local make = C_StringUtil and C_StringUtil.CreateNumericRuleFormatter
    if not make then return nil end
    local up = Enum and Enum.NumericRuleFormatRounding and Enum.NumericRuleFormatRounding.Up
    local ok, f = pcall(make)
    if ok and f and pcall(f.SetBreakpoints, f, {
            { threshold = 0, format = "" },
            { threshold = 0.05, step = 0.1, format = "%.1f" },
            { threshold = 3, step = 1, rounding = up, format = "%.0f" } }) then
        formatter = f
    end
    return formatter
end

-- live: the game's frame (the time comes from the game); else a test or preview timer that shows
-- a made-up time
local function NewLook(parent, live)
    local v = { live = live, shards = {}, spins = {} }
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(I.W, I.H)
    f:SetPoint("CENTER", parent, "CENTER", 0, 0)
    v.frame = f
    v.glow = f:CreateTexture(nil, "BACKGROUND")
    v.glow:SetTexture(TEX .. "glow")
    v.glow:SetBlendMode("ADD")
    v.back = f:CreateTexture(nil, "BORDER")
    v.back:SetColorTexture(0, 0, 0, 0.85)
    v.icon = f:CreateTexture(nil, "ARTWORK")
    v.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    v.icon:SetTexture(SpellIcon())
    for i = 1, SHARDS do
        local t = f:CreateTexture(nil, "OVERLAY")
        t:SetTexture(TEX .. "snowflake")
        t:SetBlendMode("ADD")
        v.shards[i] = t
    end
    -- The glow breathes: the game's own animation, untouched in combat
    local ag = v.glow:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    local fade = ag:CreateAnimation("Alpha")
    fade:SetDuration(1.4)
    fade:SetFromAlpha(0.6)
    fade:SetToAlpha(0.3)
    v.breath = ag
    -- The time left: the game's text in its frame, a plain text otherwise. A Cooldown widget for
    -- the clock look's sweep (and the game's numbers on a client without its text)
    local ok, cd = pcall(CreateFrame, "Cooldown", nil, f, "CooldownFrameTemplate")
    if ok and cd then
        pcall(cd.SetDrawEdge, cd, false)
        pcall(cd.SetDrawBling, cd, false)
        pcall(cd.SetReverse, cd, true)
        v.cd = cd
    end
    v.time = Font(f, 18)
    return v
end

-- The shards' turning, for one look's circle: each shard turns round the icon's centre (a
-- rotation around a point away from its own centre), a third of a turn apart. Made once per look
local function Spins(v, key, lay)
    local list = v.spins[key]
    if list then return list end
    list = {}
    for i, t in ipairs(v.shards) do
        local a = pi / 2 + (i - 1) * 2 * pi / SHARDS
        local x, y = cos(a) * lay.r, sin(a) * lay.r
        local ag = t:CreateAnimationGroup()
        ag:SetLooping("REPEAT")
        local r = ag:CreateAnimation("Rotation")
        r:SetDegrees(-360)
        r:SetDuration(SPIN)
        r:SetOrigin("CENTER", -x, -y)
        list[i] = { ag = ag, x = x, y = y }
    end
    v.spins[key] = list
    return list
end

-- Starts what the game plays (never inside the game's frame in combat: then after the fight)
local waiting = {}
local function Play(v)
    if v.live and U.InCombat() then
        waiting[v] = true
        return
    end
    waiting[v] = nil
    local list = v.spins[v.layKey]
    for _, s in pairs(v.spins) do
        if s ~= list then for _, o in ipairs(s) do pcall(o.ag.Stop, o.ag) end end
    end
    if v.shardsOn and list then
        for _, o in ipairs(list) do
            if not o.ag:IsPlaying() then pcall(o.ag.Play, o.ag) end
        end
    elseif list then
        for _, o in ipairs(list) do pcall(o.ag.Stop, o.ag) end
    end
    if not v.breath:IsPlaying() then pcall(v.breath.Play, v.breath) end
end
function I.PlayWaiting()
    for v in pairs(waiting) do Play(v) end
end

-- Puts the settings into a look (in the game's frame: out of combat only, see Place)
local function ApplyLook(v, cfg)
    local key = LAYOUT[cfg.look] and cfg.look or "frozen"
    local lay = LAYOUT[key]
    local r, g, b = ns.Alerts.Color(cfg)
    local lr, lg, lb = ns.Styles.Light(r, g, b, 0.55)
    local s = lay.icon
    v.icon:ClearAllPoints()
    v.icon:SetPoint("CENTER", v.frame, "CENTER", lay.ix, lay.iy)
    v.icon:SetSize(s, s)
    v.icon:SetTexture(SpellIcon())
    v.back:ClearAllPoints()
    v.back:SetPoint("TOPLEFT", v.icon, "TOPLEFT", -2, 2)
    v.back:SetPoint("BOTTOMRIGHT", v.icon, "BOTTOMRIGHT", 2, -2)
    v.glow:ClearAllPoints()
    v.glow:SetPoint("CENTER", v.icon, "CENTER", 0, 0)
    v.glow:SetSize(s * 2.3, s * 2.3)
    v.glow:SetVertexColor(r, g, b)
    v.glow:SetAlpha(0.6)
    -- The shards on their circle round the icon, at rest (the game turns them)
    local list = Spins(v, key, lay)
    for i, t in ipairs(v.shards) do
        t:ClearAllPoints()
        t:SetPoint("CENTER", v.frame, "CENTER", lay.ix + list[i].x, lay.iy + list[i].y)
        t:SetSize(lay.shard, lay.shard)
        t:SetVertexColor(lr, lg, lb)
        t:SetShown(cfg.showShards and true or false)
    end
    v.layKey, v.shardsOn = key, cfg.showShards and true or false
    Play(v)
    -- The time: under the icon (frozen), on it (clock) or beside it (compact)
    local function place(region)
        region:ClearAllPoints()
        if lay.left then
            region:SetPoint("LEFT", v.frame, "CENTER", lay.tx, lay.ty)
        else
            region:SetPoint("CENTER", v.frame, "CENTER", lay.tx, lay.ty)
        end
    end
    v.time:SetFont(ns.Styles.FontFile(), lay.tsize, "OUTLINE")
    pcall(v.time.SetTextColor, v.time, lr, lg, lb)
    if lay.left then pcall(v.time.SetJustifyH, v.time, "LEFT") end
    place(v.time)
    -- The game's own text where it writes the time; its Cooldown's numbers where it can't
    local textOn = cfg.showTime and (not v.live or v.gameText) and true or false
    v.time:SetShown(textOn)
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
        local numbers = v.live and not v.gameText and cfg.showTime
        pcall(cd.SetHideCountdownNumbers, cd, not numbers)
        if cd.GetCountdownFontString then
            local okF, fs = pcall(cd.GetCountdownFontString, cd)
            if okF and fs then
                pcall(fs.SetFont, fs, ns.Styles.FontFile(), lay.tsize, "OUTLINE")
                pcall(fs.SetTextColor, fs, lr, lg, lb)
            end
        end
        cd:SetShown((lay.swipe or numbers) and (v.live and v.gameCd or not v.live) and true or false)
    end
end

-- A made-up time for a test or preview timer (seconds left of total)
local function FakeTime(v, left, total)
    if left < 3 then v.time:SetText(("%.1f"):format(max(0, left))) else v.time:SetText(("%d"):format(ceil(left))) end
    if v.cd and v.layKey == "clock" and v.fakeStart ~= total then
        v.fakeStart = total
        pcall(v.cd.SetCooldown, v.cd, GetTime() - (total - left), total)
    end
end

-- For the options' preview: a timer in a frame, its made-up time counting while it shows
function I.NewPreview(parent)
    local v = NewLook(parent, false)
    local loopAt = GetTime()
    v.frame:SetScript("OnUpdate", U.Safe("iceblock", function()
        local left = TEST_LEN - (GetTime() - loopAt) % TEST_LEN
        if left > TEST_LEN - 0.05 then v.fakeStart = nil end
        FakeTime(v, left, TEST_LEN)
    end))
    function v.Apply(cfg) ApplyLook(v, cfg) end
    return v
end

----------------------------------------------------------------------
-- The game's frame
----------------------------------------------------------------------
local slot = {}                          -- { c = container, skey, button, content, look, on }
local broken                             -- "nocontainer" / "refused": can't be used here
local pendingApply = false
I.slot = slot

local function Cfg() return ns.TCfg(I.KEY) end

local function IdSet()
    local set = {}
    for _, id in ipairs(I.IDS) do set[id] = true end
    return set
end

-- Why it can't show now: nil when it can
function I.Why()
    if not ns.isMage then return "notmage" end
    if not Cfg().enabled then return "off" end
    if broken then return broken end
    return nil
end

local function Place()
    local b = slot.button
    if not (b and slot.content) then return end
    if U.InCombat() then
        pendingApply = true                    -- the game takes no change to its frames in combat
        return
    end
    local cfg = Cfg()
    pcall(b.SetSize, b, I.W * cfg.scale, I.H * cfg.scale)
    local content = slot.content
    content:SetScale(cfg.scale)
    content:ClearAllPoints()
    content:SetPoint("CENTER", UIParent, "CENTER", cfg.x / cfg.scale, cfg.y / cfg.scale)
    content:SetAlpha(cfg.alpha)
    ApplyLook(slot.look, cfg)
end

-- What MageProcs draws inside the game's frame, once
local function Build(b)
    if slot.button == b and slot.content then return end
    slot.button = b
    pcall(b.EnableMouse, b, false)
    if type(b.GetIcon) == "function" then
        local ok, icon = pcall(b.GetIcon, b)
        if ok and icon and icon.Hide then pcall(icon.Hide, icon) end
    end
    local content = CreateFrame("Frame", nil, b)
    content:SetSize(I.W, I.H)
    slot.content = content
    local look = NewLook(content, true)
    slot.look = look
    look.time:SetText("")
    -- The time left: the game's text, in MageProcs's font and place
    if type(b.SetDurationText) == "function" then
        local f = Formatter()
        local ok = pcall(b.SetDurationText, b, look.time, f and { textFormatter = f } or nil)
        if not ok then ok = pcall(b.SetDurationText, b, look.time) end
        look.gameText = ok or nil
    end
    -- The clock look's sweep, and the numbers where the game can't write its text
    if look.cd and type(b.SetDurationCooldown) == "function" then
        local ok, err = pcall(b.SetDurationCooldown, b, look.cd)
        look.gameCd = ok or nil
        if not ok then U.Debug("icecd", "Ice Block time left: %s", tostring(err)) end
    end
    Place()
end

function I.Sync()
    local on = I.Why() == nil
    if slot.c and slot.skey and slot.on ~= on then
        slot.on = on
        pcall(slot.c.SetAuraSlotEnabled, slot.c, slot.skey, on)
    end
end

-- The game's container for your buffs and the frame in it (out of combat: the game may not take
-- new ones in combat)
function I.Setup()
    if not ns.isMage or broken or slot.c or U.InCombat() then return end
    local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
    if load then pcall(load, "Blizzard_AuraContainer") end
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, UIParent, "CustomAuraContainerTemplate")
    if not ok or not c or not c.AddAuraSlot then
        broken = "nocontainer"
        U.Debug("icec", "aura container (Ice Block): %s", tostring(c))
        return
    end
    pcall(c.SetAllPoints, c, UIParent)
    pcall(c.SetFrameStrata, c, "MEDIUM")
    pcall(c.SetUnit, c, "player")
    pcall(c.SetEnabled, c, true)
    slot.skey = "mageprocs_iceblock"
    local okS, res = pcall(c.AddAuraSlot, c, slot.skey, FILTER, {
        templateNames = { "MageProcsSheepTemplate" },
        initializeFrame = function(b) pcall(Build, b) end,
        candidateFilters = { includeSpellIDs = IdSet() },
    })
    if not okS then
        broken = "refused"
        U.Debug("ices", "aura container slot (Ice Block): %s", tostring(res))
        return
    end
    slot.c, slot.on = c, true
    if type(res) == "table" and not slot.content then pcall(Build, res) end
    I.Sync()
    I.ApplyAll()
end

-- The look and place after a setting changes
function I.ApplyAll()
    Place()
    if I.demo then I.ApplyDemo() end
end

----------------------------------------------------------------------
-- The test timer (tests, placing): MageProcs's own frame, never the game's
----------------------------------------------------------------------
local function Demo()
    if I.demo then return I.demo end
    local anchor = CreateFrame("Frame", nil, UIParent)
    anchor:SetFrameStrata("MEDIUM")
    anchor:Hide()
    local look = NewLook(anchor, false)
    local d = { key = I.KEY, anchor = anchor, look = look, P = {} }
    function d:C() return Cfg() end
    function d:ApplyPosition() I.ApplyDemo(); I.ApplyAll() end
    function d:UpdateTarget()
        local on = (I.testUntil and GetTime() < I.testUntil) or (ns.Mover and ns.Mover.active and ns.Mover:Has(I.KEY))
        anchor:SetShown(on and true or false)
    end
    anchor:SetScript("OnUpdate", U.Safe("iceblock", function()
        local now = GetTime()
        local placing = ns.Mover and ns.Mover.active and ns.Mover:Has(I.KEY)
        if I.testUntil and now >= I.testUntil and not placing then
            I.testUntil = nil
            anchor:Hide()
            return
        end
        if I.testUntil then FakeTime(look, I.testUntil - now, ns.db.testDuration) else FakeTime(look, TEST_LEN, TEST_LEN) end
    end))
    I.demo = d
    return d
end
function I.Placer()
    I.ApplyDemo()
    return I.demo
end

function I.ApplyDemo()
    local d = Demo()
    local cfg = Cfg()
    d.P.name = I.Name()
    d.anchor:ClearAllPoints()
    d.anchor:SetPoint("CENTER", UIParent, "CENTER", cfg.x, cfg.y)
    d.anchor:SetSize(I.W * cfg.scale, I.H * cfg.scale)
    d.look.frame:SetScale(cfg.scale)
    d.anchor:SetAlpha(cfg.alpha)
    ApplyLook(d.look, cfg)
end

function I.Test()
    local d = Demo()
    I.ApplyDemo()
    I.testUntil = GetTime() + ns.db.testDuration
    d.look.fakeStart = nil
    d:UpdateTarget()
end

function I.StopTest()
    I.testUntil = nil
    if I.demo then I.demo:UpdateTarget() end
end

function I.Name() return U.SpellName(I.IDS[1]) or L.ICEBLOCK_NAME end
function I.Icon() return SpellIcon() end

----------------------------------------------------------------------
-- Events (Mages only)
----------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", U.Safe("iceblock", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then
        if U.InCombat() then return end      -- still locked: an encounter, a battleground
        if not slot.c and Cfg().enabled then I.Setup() end
        if pendingApply then
            pendingApply = false
            I.ApplyAll()
        end
        I.PlayWaiting()
    end
end))

function I.Start()
    if not ns.isMage then return end
    pcall(ev.RegisterEvent, ev, "PLAYER_REGEN_ENABLED")
    U.FollowLocks(ev)
    if Cfg().enabled then I.Setup() end      -- else made the first time it is switched on
end

-- A setting changed: switched on (and its frame made if needed), off, its look or place
function I.SettingsChanged()
    if ns.isMage and Cfg().enabled and not slot.c and not broken then I.Setup() end
    I.Sync()
    I.ApplyAll()
end

----------------------------------------------------------------------
-- What the options and /mp status say about it
----------------------------------------------------------------------
function I.StateText()
    local why = I.Why()
    if why == nil then return "|cff40ff40" .. L.ICEBLOCK_STATE_READY .. "|r" end
    local color = (why == "off" or why == "notmage") and "|cff9d9d9d" or "|cffff8040"
    return color .. L["ICEBLOCK_STATE_" .. why] .. "|r"
end

function I.Status()
    local look = slot.look
    local time = not look and "-" or (look.gameText and L.ICEBLOCK_TIME_TEXT or (look.gameCd and L.ICEBLOCK_TIME_CD or L.ICEBLOCK_TIME_NONE))
    U.Print(L.ICEBLOCK_STATUS:format(I.Name(), I.StateText(), time))
end
