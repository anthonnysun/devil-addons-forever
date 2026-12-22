-- MageProcs: the shield bars. One bar per shield, each with its own entry in the options, its
-- own look and its own place (1.12.0, asked for by Pedro: "each shield its own option ... its
-- own design and its own position"): Ice Barrier, Mana Shield, Fire Ward and Frost Ward. A bar
-- shows how much its shield still absorbs and drains as you are hit, with the number.
--
-- Where a shield's amount comes from, real data only:
--   * its own aura's amount left (its points[1]): out of combat a plain number, read by spell ID
--     with the aura's instance kept; in combat by that instance (GetAuraDataByAuraInstanceID
--     takes a plain ID from addon code), its amount a secret handed to the bar as it is. A shield
--     put up during a fight has an instance nobody can read (Blizzard's CooldownViewerSecure.lua:
--     "Aura instance IDs are secret"), unless the game doesn't hide that aura in combat
--     (C_Secrets secrecy "never"): then its aura by spell ID, in combat too (1.14.0);
--   * for Ice Barrier, Fire Ward and Frost Ward (SCHOOL_ABSORB auras), the game's own absorb amount
--     (UnitGetTotalAbsorbs), while that shield is the only one of them up: the game gives one total
--     for all of them (and another player's shield on you). Mana Shield's aura is MANA_SHIELD
--     (Forever's client data, build 1.60.1.70938): the game leaves it out of that total.
-- Each shield is on its own (Pedro, 1.14.0, on a report that Ice Barrier's bar turned into a
-- timer with Fire Ward up: "completely independent, each with its own time and absorption"):
-- never another shield's amount, never the shared total while another absorb shield is up.
-- When neither can tell (a Mana Shield put up in combat; two of the absorb shields put up in one
-- fight, their auras hidden), the amount is unknown: the bar is then drawn by the game itself and drains with the
-- shield's real time left, the number in seconds (Pedro chose it, 1.12.0). That copy of the bar
-- lives in a frame of the game's aura container (its own, one per shield), shown by the game
-- while the shield's buff is on you: its StatusBar is the game's duration bar (SetDurationBar,
-- remaining time) and its number the game's duration text. MageProcs can't change anything inside
-- it in combat, but it sits under a frame of MageProcs's own whose opacity MageProcs sets, in
-- combat too: seen while the amount is unknown, invisible while MageProcs's own bar shows the
-- real amount. Never a made-up number.
--
-- In combat Forever hands the amounts back as secrets: MageProcs can't read, compare or count
-- with them, but the game's bars and texts take them as they are (StatusBar:SetValue /
-- SetMinMaxValues and FontString:SetText accept secrets from addons). The bar's top is the shield
-- as it was put up: the amount read right after the player's own cast (a cast is readable in
-- combat), then kept. In combat MageProcs can't tell when the amount reaches 0, so the whole look
-- sits in a frame clipped by a "gate": a second, invisible bar from -1 to 1, twice the look's
-- height, given the same amount; at 0 the clip frame is 0 pixels high and nothing shows. The game
-- does it all: no secret is read. A shield lasting at most its duration, its bar goes then anyway.
--
-- Its time left above the bar (1.13.0, asked for on CurseForge: "a timer for Ice Barrier on top of
-- the bar"), when switched on: written by the game itself from the shield's buff (a text of the
-- game's aura container, as for the drain by time), in a frame of MageProcs's own whose opacity
-- shows it while the bar shows the amount. When the bar drains with the time, its number is the
-- time already. Never a time of MageProcs's own making.
local _, ns = ...
local U, L = ns.U, ns.L

local GetTime, pcall, ipairs, pairs, type, tostring = GetTime, pcall, ipairs, pairs, type, tostring
local floor = math.floor

local B = {}
ns.Barrier = B

B.KEY = "barrier"                        -- Ice Barrier's (the first shield, and its old settings)
B.KEYS = { "barrier", "mana", "fireWard", "frostWard" }
-- Ice Barrier (Classic ranks, which Forever keeps, and Forever's own 1213278)
B.IDS = { 11426, 13031, 13032, 13033, 1213278 }
-- Mana Shield (Classic ranks; 412116-412123: Advanced Warding's, by Wowhead Forever and the client data)
B.MANA_IDS = { 1463, 8494, 8495, 10191, 10192, 10193, 412116, 412118, 412120, 412121, 412122, 412123 }
B.FIRE_WARD_IDS = { 543, 8457, 8458, 10223, 10225, 412214, 412218, 412230, 412231, 412232 }
B.FROST_WARD_IDS = { 6143, 8461, 8462, 10177, 28609, 412202, 412205, 412207, 412209, 412210 }
-- Each shield: its spells, where the game's total counts it ("total": an absorb aura), the spells
-- whose names it goes by (a rank MageProcs doesn't list), its icon and its duration until read
B.DEFS = {
    barrier = { ids = B.IDS, total = true, names = { 11426 }, icon = "Interface\\Icons\\Spell_Ice_Lament", dur = 60,
                fallback = "BARRIER_NAME" },
    mana = { ids = B.MANA_IDS, total = false, names = { 1463 }, icon = "Interface\\Icons\\Spell_Shadow_DetectLesserInvisibility",
             dur = 60, fallback = "MANA_SHIELD_NAME" },
    fireWard = { ids = B.FIRE_WARD_IDS, total = true, names = { 543 }, icon = "Interface\\Icons\\Spell_Fire_FireArmor", dur = 30,
                 fallback = "FIRE_WARD_NAME" },
    frostWard = { ids = B.FROST_WARD_IDS, total = true, names = { 6143 }, icon = "Interface\\Icons\\Spell_Frost_FrostWard", dur = 30,
                  fallback = "FROST_WARD_NAME" },
}
local CAPTURE = 0.4                      -- seconds after the cast in which the amount is the full shield
local TEX = ns.MEDIA .. "Textures\\"
local DEMO_MAX = 1200                    -- what a test or preview shield holds

-- The looks. w, h: the art; text: the number under the art or on it; track: how much of the
-- spent part still shows; mirror: the art turned the other way (for the left of the screen)
B.SKINS = { "arc", "ice", "crystal", "shield", "bar" }
local SKIN = {
    arc    = { w = 60, h = 128, fill = TEX .. "shieldarc", mirror = TEX .. "shieldarcl", vertical = true, text = "below",
               tsize = 15, track = 0.35 },
    ice    = { w = 60, h = 128, fill = TEX .. "shieldice", mirror = TEX .. "shieldicel", vertical = true, text = "below",
               tsize = 15, track = 0.32, frost = true },
    crystal = { w = 72, h = 152, fill = TEX .. "shieldcrystal", mirror = TEX .. "shieldcrystall", vertical = true,
               text = "below", tsize = 17, track = 0.3, frost = true },
    shield = { w = 56, h = 56, fill = TEX .. "shield", vertical = true, text = "center", tsize = 15, track = 0.35 },
    bar    = { w = 150, h = 16, fill = TEX .. "bar", vertical = false, text = "center", tsize = 12, track = 0.3, back = true },
}
B.SKIN = SKIN
local MARGIN = 26                        -- room around the art for the glow and the number

local function Smooth() return Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut end

local function Font(parent, size)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(ns.Styles.FontFile(), size, "OUTLINE")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.8)
    return fs
end

-- A plain amount as the number shows it: 1234 -> "1,234" where the client groups digits
local function Plain(v)
    local n = floor(v + 0.5)
    if BreakUpLargeNumbers then
        local ok, s = pcall(BreakUpLargeNumbers, n)
        if ok and type(s) == "string" then return s end
    end
    return tostring(n)
end

----------------------------------------------------------------------
-- The look: the same for a shield's bar, the game's copy, the test bar and the options' preview
----------------------------------------------------------------------
local function NewView(parent)
    local v = {}
    local f = CreateFrame("Frame", nil, parent)
    f:SetPoint("CENTER", parent, "CENTER", 0, 0)
    v.frame = f
    -- Everything the look draws, the number included
    local box = CreateFrame("Frame", nil, f)
    v.box = box
    -- The gate (see the top of the file)
    local gate = CreateFrame("StatusBar", nil, f)
    gate:SetStatusBarTexture(TEX .. "bar")
    gate:SetStatusBarColor(0, 0, 0, 0)
    gate:SetOrientation("VERTICAL")
    gate:SetMinMaxValues(-1, 1)
    gate:SetValue(1)
    v.gate = gate
    local clip = CreateFrame("Frame", nil, f)
    clip:SetClipsChildren(true)
    clip:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 0, 0)
    clip:SetPoint("TOPRIGHT", gate:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
    v.clip = clip
    v.glow = clip:CreateTexture(nil, "BACKGROUND")
    v.glow:SetTexture(TEX .. "glow")
    v.glow:SetBlendMode("ADD")
    v.back = clip:CreateTexture(nil, "BACKGROUND")
    v.back:SetColorTexture(0, 0, 0, 0.6)
    v.track = clip:CreateTexture(nil, "BORDER")
    local bar = CreateFrame("StatusBar", nil, clip)
    bar:SetAllPoints(f)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(1)
    v.bar = bar
    local top = CreateFrame("Frame", nil, clip)
    top:SetAllPoints(box)
    top:SetFrameLevel(bar:GetFrameLevel() + 2)
    v.text = Font(top, 15)
    -- The time left above the bar, for the options' preview and the tests only (a shield's own
    -- time is the game's text, Shield:SetupTime)
    v.time = Font(top, 14)
    v.time:Hide()
    return v
end

-- Where the time left goes: above the art, whatever its skin
local TIME_GAP = 6
local function PlaceTimeText(fs, f, d)
    fs:SetFont(ns.Styles.FontFile(), d.tsize, "OUTLINE")
    fs:ClearAllPoints()
    fs:SetPoint("BOTTOM", f, "TOP", 0, TIME_GAP)
end

-- Puts a shield's settings into a look
local function ApplyLook(v, cfg)
    local d = SKIN[cfg.skin] or SKIN.arc
    local r, g, b = ns.Alerts.Color(cfg)
    local lr, lg, lb = ns.Styles.Light(r, g, b, 0.6)
    local f = v.frame
    f:SetSize(d.w, d.h)
    -- The box: the art, the room around it and the number under it
    local below = (d.text == "below" and cfg.showText) and (d.tsize + 8) or 0
    v.box:ClearAllPoints()
    v.box:SetPoint("TOPLEFT", f, "TOPLEFT", -MARGIN, MARGIN)
    v.box:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", MARGIN, -MARGIN - below)
    local boxH = d.h + 2 * MARGIN + below
    v.gate:ClearAllPoints()
    v.gate:SetPoint("TOPLEFT", v.box, "TOPLEFT", 0, 0)
    v.gate:SetPoint("BOTTOMRIGHT", v.box, "BOTTOMRIGHT", 0, -boxH)
    local art = (cfg.mirror and d.mirror) or d.fill
    -- The spent part, dim
    v.track:ClearAllPoints()
    v.track:SetAllPoints(f)
    v.track:SetTexture(art)
    v.track:SetVertexColor(r * 0.6, g * 0.6, b * 0.6)
    v.track:SetAlpha(d.track)
    v.back:ClearAllPoints()
    v.back:SetPoint("TOPLEFT", f, "TOPLEFT", -1, 1)
    v.back:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 1, -1)
    v.back:SetShown(d.back and true or false)
    v.glow:ClearAllPoints()
    v.glow:SetPoint("CENTER", f, "CENTER", 0, 0)
    v.glow:SetSize(d.w * 2.4, d.h * 1.5)
    v.glow:SetVertexColor(r, g, b)
    v.glow:SetAlpha(d.frost and 0.3 or 0.12)
    -- What is left: the art in the color, lighter towards where it empties last
    local bar = v.bar
    bar:SetOrientation(d.vertical and "VERTICAL" or "HORIZONTAL")
    bar:SetStatusBarTexture(art)
    bar:SetStatusBarColor(1, 1, 1, 1)
    pcall(bar.SetReverseFill, bar, cfg.reverse and true or false)
    local tex = bar:GetStatusBarTexture()
    local graded = false
    if cfg.gradient and CreateColor and tex.SetGradient then
        local from, to = CreateColor(lr, lg, lb, 1), CreateColor(r, g, b, 1)
        if cfg.reverse then from, to = to, from end
        graded = pcall(tex.SetGradient, tex, d.vertical and "VERTICAL" or "HORIZONTAL", from, to)
    end
    if not graded then tex:SetVertexColor(r, g, b) end
    -- The number
    local t = v.text
    t:SetFont(ns.Styles.FontFile(), d.tsize, "OUTLINE")
    pcall(t.SetTextColor, t, ns.Styles.Light(r, g, b, 0.75))
    t:ClearAllPoints()
    if d.text == "below" then t:SetPoint("TOP", f, "BOTTOM", 0, -5) else t:SetPoint("CENTER", f, "CENTER", 0, 0) end
    t:SetShown(cfg.showText and true or false)
    -- The time above: only a demo's (the preview, a test, placing)
    PlaceTimeText(v.time, f, d)
    pcall(v.time.SetTextColor, v.time, 1, 1, 1)
    v.time:SetText("42s")
    v.time:SetShown((v.demoTime and cfg.timeAbove) and true or false)
end

-- The amount left and the shield's full amount: plain numbers or the game's secrets, as they come
local function SetAmount(v, amount, full)
    pcall(v.gate.SetValue, v.gate, amount)
    pcall(v.bar.SetMinMaxValues, v.bar, 0, full)
    local smooth = Smooth()
    if not (smooth and pcall(v.bar.SetValue, v.bar, amount, smooth)) then pcall(v.bar.SetValue, v.bar, amount) end
    if U.IsSecret(amount) then pcall(v.text.SetText, v.text, amount) else v.text:SetText(Plain(amount)) end
end
B.SetAmount = SetAmount

-- The options' preview: a shield used up to a little over half
function B.NewPreview(parent)
    local v = NewView(parent)
    v.demoTime = true
    function v.Apply(cfg)
        ApplyLook(v, cfg)
        SetAmount(v, DEMO_MAX * 0.62, DEMO_MAX)
    end
    return v
end

----------------------------------------------------------------------
-- The shields
----------------------------------------------------------------------
local Shield = {}
Shield.__index = Shield
local list = {}                          -- key -> its shield
B.list = list

function B.Get(key) return list[key or B.KEY] end
function B.Is(key) return B.DEFS[key] ~= nil end

function Shield:C() return ns.TCfg(self.key) end
function Shield:Enabled() return ns.isMage and self:C().enabled end
local function Placing(key) return ns.Mover and ns.Mover.active and ns.Mover:Has(key) end

-- The game's absorb amount: plain, a secret, or nil
local function ReadTotal()
    if not UnitGetTotalAbsorbs then return nil end
    local ok, v = pcall(UnitGetTotalAbsorbs, "player")
    if not ok then return nil end
    if U.IsSecret(v) then B.diag.secret = true return v end
    v = U.num(v)
    if v then B.diag.plain = true end
    return v
end

-- An aura's amount left (its first point): plain or a secret, nil when it carries none
local function PointsOf(a)
    if U.IsSecret(a) then return nil end
    local t = U.tbl(a)
    if not t then return nil end
    local ok, pts = pcall(function() return t.points end)
    if not ok or U.IsSecret(pts) or type(pts) ~= "table" then return nil end
    local okV, v = pcall(function() return pts[1] end)
    if not okV then return nil end
    if U.IsSecret(v) then return v end          -- the amount, hidden: handed on as it is
    if type(v) ~= "number" then return nil end
    return v
end

-- Its spell IDs: the rank last cast first when MageProcs doesn't list it
function Shield:IdList()
    local ids = self.def.ids
    if self.castId and not self.idSet[self.castId] then
        ids = { self.castId }
        for _, id in ipairs(self.def.ids) do ids[#ids + 1] = id end
    end
    return ids
end

-- The shield's buff, out of combat: true with when it ends and the aura, false, or nil when unreadable
function Shield:Buff()
    local get = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
    if not get then return nil end
    for _, id in ipairs(self:IdList()) do
        local ok, a = pcall(get, id)
        if not ok or U.IsSecret(a) then return nil end
        a = U.tbl(a)
        if a then
            local exp, dur = U.num(a.expirationTime), U.num(a.duration)
            if dur and dur > 0 then self.dur = dur end
            return true, (exp and exp > 0) and exp or nil, a
        end
    end
    return false
end

-- How many of the absorb shields (the game's total counts them) are up: the total is this one's
-- only when it is the only one
local function TotalShieldsUp()
    local n = 0
    for _, s in pairs(list) do if s.def.total and s.upUntil then n = n + 1 end end
    return n
end

-- Its own aura in combat, by its spell ID: the game gives it only for an aura it doesn't hide
-- from addons in combat (C_Secrets: secrecy "never"). Its amount (plain or a secret) and its
-- instance, kept for the reads after
function Shield:CombatAura()
    local get = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
    if not get then return nil end
    for _, id in ipairs(self:IdList()) do
        local ok, a = pcall(get, id)
        local t = ok and U.tbl(a) or nil
        if t then
            local okI, inst = pcall(function() return t.auraInstanceID end)
            inst = okI and U.num(inst) or nil
            if inst then self.inst = inst end
            local v = PointsOf(t)
            if U.Has(v) then return v end      -- a secret in combat: never compared
        end
    end
    return nil
end

-- How the game hides this shield's aura (C_Secrets): 0 never, 1 always, 2 in combat; nil unknown
function Shield:Secrecy()
    local get = C_Secrets and C_Secrets.GetSpellAuraSecrecy
    if not get then return nil end
    local ok, v = pcall(get, self.castId or self.def.ids[1])
    return ok and U.num(v) or nil
end

-- Its amount now: plain or a secret, nil when it can't be known. Each shield on its own (Pedro,
-- 1.14.0: "each one independent, with its own time and its own absorption"): first its own
-- aura (out of combat by its spell ID; in combat by its instance, read before the fight or given
-- in it, then by its spell ID where the game doesn't hide it), then the game's total while it is
-- the only absorb shield up. Never another shield's amount: two absorb shields up and neither's
-- own aura given, the total can't be split and the bar drains with its own real time.
-- self.src says where the amount came from: "aura", "total" or nil
function Shield:Amount(total)
    self.src = nil
    if not U.InCombat() then
        local up, _, a = self:Buff()
        if up then
            self.inst = U.num(a.auraInstanceID) or self.inst
            local v = U.num(PointsOf(a))
            if v then
                if self.key == "mana" then B.diag.manaOut = v end
                self.src = "aura"
                return v
            end
        end
    else
        local v
        local get = C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID
        if self.inst and get then
            local ok, a = pcall(get, "player", self.inst)
            v = ok and U.Has(a) and PointsOf(a) or nil
        end
        -- Not given by its instance (a shield put up in the fight has a new one): by its spell ID.
        -- v is the game's secret in combat: asked about with U.Has, never compared (2.0.0: these
        -- lines compared it with nil, an error on Forever, and the bars stopped in a fight)
        if not U.Has(v) then v = self:CombatAura() end
        self.inCombat = (not U.Has(v)) and "none" or (U.IsSecret(v) and "secret" or "plain")
        if self.key == "mana" then B.diag.manaIn = self.inCombat end
        if U.Has(v) then
            self.src = "aura"
            return v
        end
    end
    if self.def.total and U.Has(total) and TotalShieldsUp() == 1 then
        self.src = "total"
        return total
    end
    return nil
end

----------------------------------------------------------------------
-- The game's copy of the bar, draining with the real time left (an amount it can't tell)
----------------------------------------------------------------------
local function SecondsFormatter()
    if B.secondsFormatter ~= nil then return B.secondsFormatter or nil end
    B.secondsFormatter = false
    local make = C_StringUtil and C_StringUtil.CreateNumericRuleFormatter
    if not make then return nil end
    local up = Enum and Enum.NumericRuleFormatRounding and Enum.NumericRuleFormatRounding.Up
    local ok, f = pcall(make)
    if ok and f and pcall(f.SetBreakpoints, f, {
            { threshold = 0, format = "" },
            { threshold = 0.05, step = 0.1, format = "%.1fs" },
            { threshold = 3, step = 1, rounding = up, format = "%.0fs" } }) then
        B.secondsFormatter = f
    end
    return B.secondsFormatter or nil
end

-- Its look inside the game's frame (once): the bar the game drives with the time left, the
-- number the game writes in seconds
local function BuildGame(s, b)
    local g = s.game
    if g.button == b and g.view then return end
    g.button = b
    pcall(b.EnableMouse, b, false)
    if type(b.GetIcon) == "function" then
        local ok, icon = pcall(b.GetIcon, b)
        if ok and icon and icon.Hide then pcall(icon.Hide, icon) end
    end
    local content = CreateFrame("Frame", nil, b)
    content:SetSize(10, 10)
    pcall(content.SetFrameStrata, content, "MEDIUM")
    g.content = content
    local v = NewView(content)
    g.view = v
    local dir = Enum and Enum.StatusBarTimerDirection and Enum.StatusBarTimerDirection.RemainingTime or 1
    local okBar, err = false, "no duration bar"
    if type(b.SetDurationBar) == "function" then okBar, err = pcall(b.SetDurationBar, b, v.bar, { direction = dir }) end
    if not okBar then
        g.broken = "nobar"
        U.Debug("shieldbar", "the game's duration bar: %s", tostring(err))
        return
    end
    local f = SecondsFormatter()
    local okText = type(b.SetDurationText) == "function" and pcall(b.SetDurationText, b, v.text, f and { textFormatter = f } or nil)
    if not okText then v.text:Hide() end
    g.ready = true
end

-- Its frames (out of combat): a frame of MageProcs's own (whose opacity says whether the game's
-- copy is seen), the game's aura container for the player in it, one slot for this shield
function Shield:SetupGame()
    if self.game.tried or U.InCombat() or not ns.isMage then return end
    self.game.tried = true
    local g = self.game
    local holder = CreateFrame("Frame", nil, UIParent)
    holder:SetAllPoints(UIParent)
    holder:SetFrameStrata("MEDIUM")
    holder:EnableMouse(false)
    holder:SetAlpha(0)
    g.holder = holder
    local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
    if load then pcall(load, "Blizzard_AuraContainer") end
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, holder, "CustomAuraContainerTemplate")
    if not ok or not c or not c.AddAuraSlot then
        g.broken = "nocontainer"
        return
    end
    pcall(c.SetAllPoints, c, holder)
    pcall(c.SetUnit, c, "player")
    pcall(c.SetEnabled, c, true)
    g.c = c
    local okS, res = pcall(c.AddAuraSlot, c, "mageprocs_shield_" .. self.key, "HELPFUL", {
        templateNames = { "MageProcsAuraTemplate" },
        initializeFrame = function(b) pcall(BuildGame, self, b) end,
        candidateFilters = { includeSpellIDs = self.idSet },
    })
    if not okS then
        g.broken = "refused"
        U.Debug("shieldslot", "shield slot: %s", tostring(res))
        return
    end
    if type(res) == "table" and not g.view then pcall(BuildGame, self, res) end
    self:PlaceGame()
end

-- The time left above the bar, written by the game (1.13.0): a frame of MageProcs's own (whose
-- opacity says whether it is seen), the game's aura container in it, one slot for this shield
local function BuildTime(s, b)
    local t = s.tgame
    if t.button == b and t.text then return end
    t.button = b
    pcall(b.EnableMouse, b, false)
    if type(b.GetIcon) == "function" then
        local ok, icon = pcall(b.GetIcon, b)
        if ok and icon and icon.Hide then pcall(icon.Hide, icon) end
    end
    local content = CreateFrame("Frame", nil, b)
    content:SetSize(10, 10)
    pcall(content.SetFrameStrata, content, "MEDIUM")
    t.content = content
    t.text = Font(content, 14)
    local f = SecondsFormatter()
    local ok, err = false, "no duration text"
    if type(b.SetDurationText) == "function" then ok, err = pcall(b.SetDurationText, b, t.text, f and { textFormatter = f } or nil) end
    if not ok then
        t.broken = "notext"
        t.text:Hide()
        U.Debug("shieldtime", "the game's time text (shield): %s", tostring(err))
        return
    end
    t.ready = true
end

function Shield:SetupTime()
    local t = self.tgame
    if t.tried or not ns.isMage or not self:C().timeAbove then return end
    if U.InCombat() then B.gamePending = true return end
    t.tried = true
    local holder = CreateFrame("Frame", nil, UIParent)
    holder:SetAllPoints(UIParent)
    holder:SetFrameStrata("MEDIUM")
    holder:EnableMouse(false)
    holder:SetAlpha(0)
    t.holder = holder
    local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
    if load then pcall(load, "Blizzard_AuraContainer") end
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, holder, "CustomAuraContainerTemplate")
    if not ok or not c or not c.AddAuraSlot then
        t.broken = "nocontainer"
        return
    end
    pcall(c.SetAllPoints, c, holder)
    pcall(c.SetUnit, c, "player")
    pcall(c.SetEnabled, c, true)
    t.c = c
    local okS, res = pcall(c.AddAuraSlot, c, "mageprocs_shieldtime_" .. self.key, "HELPFUL", {
        templateNames = { "MageProcsAuraTemplate" },
        initializeFrame = function(b) pcall(BuildTime, self, b) end,
        candidateFilters = { includeSpellIDs = self.idSet },
    })
    if not okS then
        t.broken = "refused"
        U.Debug("shieldtimeslot", "shield time slot: %s", tostring(res))
        return
    end
    if type(res) == "table" and not t.text then pcall(BuildTime, self, res) end
    self:PlaceTime()
end

-- Its place and font (out of combat): above the art, at the bar's size
function Shield:PlaceTime()
    local t = self.tgame
    if not t.text then return end
    if U.InCombat() then B.gamePending = true return end
    local cfg = self:C()
    local d = SKIN[cfg.skin] or SKIN.arc
    -- A frame the size of the art, scaled with the bar: its place is in its own (scaled) units
    t.content:SetSize(d.w, d.h)
    t.content:SetScale(cfg.scale)
    t.content:ClearAllPoints()
    t.content:SetPoint("CENTER", UIParent, "CENTER", cfg.x / cfg.scale, cfg.y / cfg.scale)
    PlaceTimeText(t.text, t.content, d)
    pcall(t.text.SetTextColor, t.text, 1, 1, 1)
    t.content:SetAlpha(cfg.alpha)
end

-- Whether the game's time above the bar is seen (its holder's opacity, which may change in combat)
function Shield:ShowTime(on)
    local t = self.tgame
    on = (on and t.ready) and true or false
    if t.shown == on or not t.holder then return end
    if pcall(t.holder.SetAlpha, t.holder, on and 1 or 0) then
        t.shown = on
    else
        t.broken = "alpha"
    end
end

-- Its look and place (out of combat: nothing inside the game's frame changes in combat)
function Shield:PlaceGame()
    local g = self.game
    if not g.view then return end
    if U.InCombat() then B.gamePending = true return end
    local cfg = self:C()
    local d = SKIN[cfg.skin] or SKIN.arc
    ApplyLook(g.view, cfg)
    -- The look is scaled inside its frame, which is not: the frame sits at the place itself, as
    -- the bar's own anchor does (1.12.0 put it at the place divided by the size: reported, "the
    -- position isn't right when it is resized")
    g.view.frame:SetScale(cfg.scale)
    g.content:ClearAllPoints()
    g.content:SetPoint("CENTER", UIParent, "CENTER", cfg.x, cfg.y)
    g.content:SetSize(d.w, d.h)
    g.content:SetAlpha(cfg.alpha)
end

-- Whether the game's copy is seen: MageProcs's own frame's opacity, which it may set in combat
function Shield:ShowGame(on)
    local g = self.game
    on = (on and g.ready) and true or false
    if g.shown == on or not g.holder then return end
    if pcall(g.holder.SetAlpha, g.holder, on and 1 or 0) then
        g.shown = on
    else
        g.broken = "alpha"
    end
end

----------------------------------------------------------------------
-- A shield's own bar (the real amount)
----------------------------------------------------------------------
function Shield:Anchor()
    if self.anchor then return self.anchor end
    local a = CreateFrame("Frame", nil, UIParent)
    a:SetFrameStrata("MEDIUM")
    a:Hide()
    self.anchor = a
    self.view = NewView(a)
    -- Its time over: down, whatever the amount says (only while its bar shows; B.Tick otherwise)
    a:SetScript("OnUpdate", U.Safe("shields", function()
        if self.upUntil and GetTime() >= self.upUntil then B.Update() end
    end))
    if self.key == B.KEY then B.view = self.view end
    return a
end

function Shield:Apply()
    local a = self:Anchor()
    local cfg = self:C()
    local d = SKIN[cfg.skin] or SKIN.arc
    a:ClearAllPoints()
    a:SetPoint("CENTER", UIParent, "CENTER", cfg.x, cfg.y)
    a:SetSize(d.w * cfg.scale, d.h * cfg.scale)
    self.view.frame:SetScale(cfg.scale)
    a:SetAlpha(cfg.alpha)
    ApplyLook(self.view, cfg)
    self:PlaceGame()
    self:PlaceTime()
end

function Shield:Down()
    self.upUntil, self.full, self.capture, self.mode = nil, nil, nil, nil
    if self.anchor then self.anchor:Hide() end
end

-- What it shows now: its own bar with the amount, the game's copy draining with the time, or nothing
function Shield:Show(amount)
    local testing = (self.testUntil and GetTime() < self.testUntil) or Placing(self.key)
    local on = self:Enabled() and not testing
    if not on then
        self:ShowGame(false)
        self:ShowTime(false)
        if self.anchor then self.anchor:Hide() end
        self.mode = nil
        return
    end
    if self.upUntil and U.Has(amount) then      -- the amount is the game's secret in combat
        self.mode = "amount"
        local a = self:Anchor()
        local cap = self.capNow
        if U.IsSecret(amount) then
            -- In combat: the top is the amount read at the cast, or the first change after it
            if cap or not self.full then self.full = amount end
        else
            if not self.full or U.IsSecret(self.full) or amount > self.full then self.full = amount end
            if not cap then self.capture = nil end
        end
        SetAmount(self.view, amount, self.full or amount)
        a:Show()
        self:ShowGame(false)
        -- Its real time left above it, when asked for (the game writes it while the buff is on)
        self:ShowTime(self:C().timeAbove)
    else
        -- Its amount unknown (or not up): the game's copy, which the game shows only while the
        -- shield's buff is on you
        self.mode = self.upUntil and "time" or nil
        if self.anchor then self.anchor:Hide() end
        self:ShowGame(true)
        self:ShowTime(false)             -- the bar's own number is the time then
    end
end

-- The player put this shield up: its full amount is the next one read
function Shield:OnCast(id)
    self.castId = id
    self.casts = self.casts + 1
    local now = GetTime()
    self.upUntil = now + (self.dur or self.def.dur)
    self.capture = now + CAPTURE
    self.full = nil
    -- A shield put up in combat: its aura is a new one (its instance unknown), unless the game
    -- renews the one it had; asked for by the old one, an answer of nothing is "unknown"
end

----------------------------------------------------------------------
-- Every shield read again
----------------------------------------------------------------------
B.diag = { secret = false, plain = false }

function B.Update(fromEvent)
    local now = GetTime()
    local inCombat = U.InCombat()
    local total = ReadTotal()
    -- A secret is asked about before anything else: comparing it, even with nil, is an error on
    -- Forever (2.0.0: this line compared the game's secret amount in combat)
    local plainTotal = U.Has(total) and not U.IsSecret(total)
    for _, key in ipairs(B.KEYS) do
        local s = list[key]
        local capturing = s.capture ~= nil and now <= s.capture
        -- Right after its cast, until the first change the game reports (the shield going up),
        -- an amount read is the full shield
        s.capNow = capturing
        if fromEvent and s.def.total then s.capture = nil end
        if s.upUntil and now >= s.upUntil then s:Down() end
        if not inCombat then
            -- Out of combat the buffs have the say (a shield MageProcs didn't see cast: a reload)
            local up, e = s:Buff()
            if up then
                s.upUntil = e or s.upUntil or (now + (s.dur or s.def.dur))
            elseif up == false and s.upUntil and not capturing then
                s:Down()
                s.inst = nil
            end
        end
    end
    -- The game's absorb amount used up: no absorb shield is left (not right at a cast, before the
    -- shield is there)
    if plainTotal and total <= 0 then
        for _, s in pairs(list) do
            local capturing = s.capture ~= nil and now <= s.capture
            if s.def.total and s.upUntil and not (capturing and not fromEvent) then s:Down() end
        end
    end
    for _, key in ipairs(B.KEYS) do
        local s = list[key]
        local amount = s.upUntil and s:Amount(total) or nil
        if U.Has(amount) and not U.IsSecret(amount) and amount <= 0 and not inCombat then
            local capturing = s.capture ~= nil and now <= s.capture
            if not capturing then s:Down() end
            amount = nil
        end
        s:Show(amount)
    end
    B.CheckTicker()
end

-- While a shield is up with no bar of its own on screen (the game's copy, or hidden), something
-- has to notice its time running out: a light ticker, only then
local ticker
function B.CheckTicker()
    local need = false
    for _, s in pairs(list) do
        if s.upUntil and not (s.anchor and s.anchor:IsShown()) then need = true end
    end
    if need and not ticker then
        ticker = C_Timer.NewTicker(0.5, U.Safe("shields", function()
            local now, any = GetTime(), false
            for _, s in pairs(list) do if s.upUntil and now >= s.upUntil then any = true end end
            if any then B.Update() end
        end))
    elseif not need and ticker then
        ticker:Cancel()
        ticker = nil
    end
end

-- The shield shown now for a key, as /mp status and the tests see it: "amount", "time" or nil
function B.Mode(key) local s = list[key or B.KEY]; return s and s.mode end
-- The shield shown on the old single bar (tests, status): the last one up
function B.Current()
    for _, key in ipairs(B.KEYS) do if list[key].mode == "amount" then return key end end
    return nil
end
function B.IsUp(key) local s = list[key or B.KEY]; return s ~= nil and s.upUntil ~= nil end
function B.Full(key) local s = list[key or B.KEY]; return s and s.full end

-- Out of combat: what the buffs and the amounts say win
function B.Check() B.Update() end

----------------------------------------------------------------------
-- The test bar (tests, placing): drains from full to empty
----------------------------------------------------------------------
function Shield:Demo()
    if self.demo then return self.demo end
    local s = self
    local a = CreateFrame("Frame", nil, UIParent)
    a:SetFrameStrata("MEDIUM")
    a:Hide()
    local look = NewView(a)
    look.demoTime = true
    local d = { key = s.key, anchor = a, look = look, P = {} }
    function d:C() return s:C() end
    function d:ApplyPosition() s:ApplyDemo(); s:Apply(); B.Update() end
    function d:UpdateTarget()
        local on = (s.testUntil and GetTime() < s.testUntil) or Placing(s.key)
        a:SetShown(on and true or false)
        B.Update()
    end
    a:SetScript("OnUpdate", U.Safe("shields", function()
        local now = GetTime()
        if s.testUntil and now >= s.testUntil and not Placing(s.key) then
            s.testUntil = nil
            a:Hide()
            B.Update()
            return
        end
        local left = 1
        if s.testUntil then left = (s.testUntil - now) / ns.db.testDuration end
        SetAmount(look, DEMO_MAX * U.Clamp(left, 0.04, 1), DEMO_MAX)
    end))
    self.demo = d
    if self.key == B.KEY then B.demo = d end
    return d
end

function Shield:ApplyDemo()
    local d = self:Demo()
    local cfg = self:C()
    local sk = SKIN[cfg.skin] or SKIN.arc
    d.P.name = B.Name(self.key)
    d.anchor:ClearAllPoints()
    d.anchor:SetPoint("CENTER", UIParent, "CENTER", cfg.x, cfg.y)
    d.anchor:SetSize(sk.w * cfg.scale, sk.h * cfg.scale)
    d.look.frame:SetScale(cfg.scale)
    d.anchor:SetAlpha(cfg.alpha)
    ApplyLook(d.look, cfg)
    SetAmount(d.look, DEMO_MAX, DEMO_MAX)
end

-- Placing mode's object for a shield
function B.Placer(key)
    local s = list[key or B.KEY]
    s:ApplyDemo()
    return s.demo
end
function B.Demo(key) local s = list[key or B.KEY]; return s and s.demo end

-- One shield's test (the chosen one when no key)
function B.Test(key)
    local s = list[key or B.KEY]
    s:ApplyDemo()
    s.testUntil = GetTime() + ns.db.testDuration
    s.demo:UpdateTarget()
end

-- Every shield that is on (Test all, /mp test): whether any was
function B.TestAll()
    local any = false
    for _, key in ipairs(B.KEYS) do
        if ns.isMage and ns.TCfg(key).enabled then B.Test(key); any = true end
    end
    return any
end

function B.StopTest()
    for _, s in pairs(list) do
        s.testUntil = nil
        if s.demo then s.demo:UpdateTarget() end
    end
end

----------------------------------------------------------------------
-- Names and icons, for the options' list
----------------------------------------------------------------------
function B.Name(key)
    local def = B.DEFS[key or B.KEY]
    return U.SpellName(def.names[1]) or L[def.fallback]
end
function B.Icon(key)
    local def = B.DEFS[key or B.KEY]
    return (U.SpellIcon and U.SpellIcon(def.names[1])) or def.icon
end
B.ShieldName, B.ShieldIcon = B.Name, B.Icon

----------------------------------------------------------------------
-- Events (Mages only)
----------------------------------------------------------------------
local IDSET = {}                         -- spell ID -> its shield
for _, key in ipairs(B.KEYS) do
    local def = B.DEFS[key]
    local s = setmetatable({ key = key, def = def, idSet = {}, casts = 0, game = {}, tgame = {} }, Shield)
    for _, id in ipairs(def.ids) do IDSET[id] = key; s.idSet[id] = true end
    list[key] = s
end
-- The shield a cast puts up: by its ID, or by its name (a rank MageProcs doesn't list)
local function CastShield(id)
    if IDSET[id] then return IDSET[id] end
    local name = U.SpellName(id)
    if not name then return nil end
    for _, key in ipairs(B.KEYS) do
        if name == U.SpellName(B.DEFS[key].names[1]) then return key end
    end
    return nil
end

local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", U.Safe("shields", function(_, event, unit, _, spellID)
    if event == "PLAYER_REGEN_ENABLED" and B.gamePending and not U.InCombat() then
        B.gamePending = false
        for _, s in pairs(list) do
            s:PlaceGame()
            s:SetupTime()
            s:PlaceTime()
        end
    end
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        -- The player's own cast is readable in combat
        local id = U.num(spellID)
        local key = id and CastShield(id)
        if key then
            list[key]:OnCast(id)
            B.Update()
        end
    elseif event == "UNIT_ABSORB_AMOUNT_CHANGED" then
        if unit == nil or unit == "player" then B.Update(true) end
    elseif event == "UNIT_AURA" then
        if unit ~= nil and unit ~= "player" then return end
        B.Update()
    else
        B.Update()
    end
end))

function B.Start()
    if not ns.isMage then return end
    for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD" }) do pcall(ev.RegisterEvent, ev, e) end
    U.FollowLocks(ev)
    for _, e in ipairs({ "UNIT_SPELLCAST_SUCCEEDED", "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_AURA" }) do
        if not (ev.RegisterUnitEvent and pcall(ev.RegisterUnitEvent, ev, e, "player")) then
            pcall(ev.RegisterEvent, ev, e)
        end
    end
    for _, s in pairs(list) do
        s:Apply()
        s:SetupGame()
        s:SetupTime()
    end
    B.Update()
end

-- A setting changed (one shield's, or every one's: a profile, Reset all, placing done)
function B.SettingsChanged()
    for _, s in pairs(list) do
        s:Apply()
        if s.demo then s:ApplyDemo() end
        s:SetupGame()
        s:SetupTime()
    end
    B.Update()
end
B.Apply = B.SettingsChanged

----------------------------------------------------------------------
-- What /mp status says about them
----------------------------------------------------------------------
function B.Status()
    local d = B.diag
    local amount
    if d.secret and d.plain then amount = L.SHEEP_DIAG_BOTH
    elseif d.secret then amount = L.SHEEP_DIAG_SECRET
    elseif d.plain then amount = L.SHEEP_DIAG_PLAIN
    else amount = "-" end
    for _, key in ipairs(B.KEYS) do
        local s = list[key]
        local state = not s:C().enabled and L.OFF or L["SHIELD_MODE_" .. (s.mode or (s.upUntil and "time" or "down"))]
        U.Print(L.BARRIER_STATUS:format(B.Name(key), state, s.casts, amount))
        -- Where its amount comes from, and whether the game gives its own aura in combat
        if s.upUntil or s.casts > 0 or s.inCombat then
            local sec = s:Secrecy()
            U.Print(L.SHIELD_SOURCE:format(L["SHIELD_SRC_" .. (s.src or "none")],
                s.inCombat and L["SHIELD_IN_" .. s.inCombat] or "-", sec and L["SHIELD_SECRECY_" .. sec] or "-"))
        end
        if s.game.broken then U.Print(L.SHIELD_GAME_BROKEN:format(L["SHIELD_BROKEN_" .. s.game.broken])) end
    end
    -- Mana Shield's own amount: what its aura gave out of combat, and in combat
    if list.mana.casts > 0 or d.manaOut or d.manaIn then
        U.Print(L.MANA_STATUS:format(d.manaOut and Plain(d.manaOut) or "-", d.manaIn and L["MANA_IN_" .. d.manaIn] or "-"))
    end
end
