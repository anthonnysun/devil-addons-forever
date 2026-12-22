-- MageProcs: the alerts on screen, one per proc, each with its own place and look.
--   anchor : position and size (moves only when the player places it)
--   fader  : the fade and the small "pop" when an alert appears, times the opacity setting
--   label  : the proc's name and short line under the style
-- One shared driver runs the frame loop, only while an alert is on screen or fading out.
-- Alerts never take the mouse, so they never block clicks on the world or the interface.
-- What the game draws itself (GameAura.lua) has the say: while it shows a proc's real time left
-- or stack count, the alert writes none of its own, and a proc it draws whole shows no alert.
local _, ns = ...
local U, L, Styles = ns.U, ns.L, ns.Styles

local GetTime = GetTime
local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min

local FADE_IN, FADE_OUT = 0.18, 0.30   -- seconds
local POP = 0.22                       -- extra scale at the start of the fade-in

local Alerts = {}
ns.Alerts = Alerts

ns.COLORS = {
    { key = "arcane",     r = 0.78, g = 0.45, b = 1.00 },
    { key = "arcaneBlue", r = 0.45, g = 0.62, b = 1.00 },
    { key = "fire",       r = 1.00, g = 0.48, b = 0.12 },
    { key = "ember",      r = 1.00, g = 0.26, b = 0.10 },
    { key = "frost",      r = 0.36, g = 0.74, b = 1.00 },
    { key = "ice",        r = 0.70, g = 0.95, b = 1.00 },
    { key = "gold",       r = 1.00, g = 0.82, b = 0.25 },
    { key = "white",      r = 1.00, g = 1.00, b = 1.00 },
}
local COLOR_BY = {}
for _, c in ipairs(ns.COLORS) do COLOR_BY[c.key] = c end

function Alerts.Color(cfg)
    local cu = cfg.custom
    if cfg.color == "custom" and type(cu) == "table" and cu[1] then return cu[1], cu[2], cu[3] end
    local c = COLOR_BY[cfg.color] or ns.COLORS[1]
    return c.r, c.g, c.b
end
function Alerts.HasColor(key) return COLOR_BY[key] ~= nil end

----------------------------------------------------------------------
-- Time left. Each shown value ("7", "2.4") is written once and kept, so the frame loop builds
-- no text: it only changes the text when the shown value changes.
----------------------------------------------------------------------
local TEXT = {}
local function TimeKey(rem)
    if not rem then return false end
    if rem < 3 then return floor(rem * 10 + 0.5) end   -- tenths under 3 s
    return 1000 + ceil(rem)                             -- whole seconds above
end
local function TimeText(k)
    if not k then return "" end
    local t = TEXT[k]
    if not t then
        if k >= 1000 then t = tostring(k - 1000) else t = ("%.1f"):format(k / 10) end
        TEXT[k] = t
    end
    return t
end
local STACKS = {}
-- "x" and the game's secret count (a client that refuses joining them: the number alone)
local function GameCountText(v) return "x" .. v end

local function StackText(n)
    local t = STACKS[n]
    if not t then t = "x" .. n; STACKS[n] = t end
    return t
end

----------------------------------------------------------------------
-- Alert objects
----------------------------------------------------------------------
local driver = CreateFrame("Frame")
driver:Hide()
local alerts, order = {}, {}
Alerts.list = alerts
local PlaceGameCooldown        -- (below: a cooldown's time left, counted by the game)

local A = {}
A.__index = A

function A:C() return ns.Cfg(self.key) end

function Alerts:Get(key)
    local a = alerts[key]
    if a then return a end
    a = setmetatable({ key = key, frames = {}, vis = 0, target = 0, fade = 0 }, A)
    a.P = ns.Info(key)
    local an = CreateFrame("Frame", nil, UIParent)
    an:SetSize(Styles.BASE_W, Styles.BASE_H)
    an:SetFrameStrata("MEDIUM")
    an:SetClampedToScreen(true)
    an:EnableMouse(false)
    a.anchor = an
    local fader = CreateFrame("Frame", nil, an)
    fader:SetSize(Styles.BASE_W, Styles.BASE_H)
    fader:SetPoint("CENTER", an, "CENTER", 0, 0)
    fader:SetAlpha(0)
    fader:Hide()
    a.fader = fader
    -- Name and short line, and the stack count, above every style layer
    local text = CreateFrame("Frame", nil, fader)
    text:SetAllPoints(fader)
    text:SetFrameLevel(fader:GetFrameLevel() + 20)
    a.label = Styles.Font(text, 16)
    a.sub = Styles.Font(text, 12)
    a.sub:SetTextColor(0.92, 0.92, 0.92)
    a.stacksText = Styles.Font(text, 18)
    alerts[key] = a
    order[#order + 1] = a
    a:ApplyPosition()
    a:ApplyLook()
    return a
end

-- At login: the alerts that can show are built now, so a proc never waits for them
function Alerts:Prepare()
    for _, p in ipairs(ns.PROCS) do
        if ns.Cfg(p.key).enabled then self:Get(p.key) end
    end
end

function A:Edges()
    local e = self.edges
    if e then return e end
    e = CreateFrame("Frame", nil, UIParent)
    e:SetAllPoints(UIParent)
    e:SetFrameStrata("BACKGROUND")
    e:EnableMouse(false)
    e:Hide()
    local tex = ns.MEDIA .. "Textures\\edge"
    local l = e:CreateTexture(nil, "ARTWORK")
    l:SetTexture(tex); l:SetBlendMode("ADD")
    l:SetPoint("TOPLEFT"); l:SetPoint("BOTTOMLEFT"); l:SetWidth(180)
    local r = e:CreateTexture(nil, "ARTWORK")
    r:SetTexture(tex); r:SetBlendMode("ADD"); r:SetTexCoord(1, 0, 0, 1)
    r:SetPoint("TOPRIGHT"); r:SetPoint("BOTTOMRIGHT"); r:SetWidth(180)
    e.l, e.r = l, r
    self.edges = e
    local cr, cg, cb = Alerts.Color(self:C())
    l:SetVertexColor(cr, cg, cb); r:SetVertexColor(cr, cg, cb)
    return e
end

function A:ApplyPosition()
    local cfg = self:C()
    local an, sc = self.anchor, cfg.scale
    an:SetScale(sc)
    an:ClearAllPoints()
    an:SetPoint("CENTER", UIParent, "CENTER", cfg.x / sc, cfg.y / sc)
end

-- The look for a number of stacks (1.11.0, Appearance tab): the style and the color chosen for
-- the most stacks reached that has one of its own, else the proc's. Returns style, color keys
function Alerts.LookFor(cfg, stacks)
    local style, color = cfg.style, cfg.color
    if stacks and stacks >= 2 then
        local foundS, foundC
        for _, n in ipairs(ns.STACK_LOOKS) do
            if n <= stacks then
                local s, c = cfg["look" .. n .. "Style"], cfg["look" .. n .. "Color"]
                if s and s ~= "" then foundS = s end
                if c and c ~= "" then foundC = c end
            end
        end
        style, color = foundS or style, foundC or color
    end
    return style, color
end
-- Whether a proc has a look of its own for some number of stacks
function Alerts.HasStackLooks(cfg)
    for _, n in ipairs(ns.STACK_LOOKS) do
        local s, c = cfg["look" .. n .. "Style"], cfg["look" .. n .. "Color"]
        if (s and s ~= "") or (c and c ~= "") then return true end
    end
    return false
end

-- The stacks the look follows: the real ones (a test's, while testing), the most while placing
function A:LookStacks()
    if self:Placing() and not self.on then return ns.PROC_BY[self.key].maxStacks end
    return self.stacks
end

-- The style frame for the proc's chosen style (or its stacks' own), built the first time it is needed
function A:Style()
    local style = Alerts.LookFor(self:C(), self:LookStacks())
    local key = Styles.Resolve(style, self.key)
    local s = self.frames[key]
    if not s then
        local f = CreateFrame("Frame", nil, self.fader)
        f:SetSize(Styles.BASE_W, Styles.BASE_H)
        f:SetPoint("CENTER", self.fader, "CENTER", 0, 0)
        f:Hide()
        s = Styles.Build(f, key, self.P)
        self.frames[key] = s
    end
    return s
end

-- A style's colors, icon and name under it: the same for the alert and for the copy the game
-- draws (GameAura.lua). center: the frame the name is placed from. colorKey: a color of the
-- palette instead of the proc's own (a stack's look). Returns the color
function Alerts.Dress(s, label, sub, center, P, cfg, colorKey)
    s.Refresh()
    local r, g, b
    if colorKey and colorKey ~= cfg.color and COLOR_BY[colorKey] then
        local c = COLOR_BY[colorKey]
        r, g, b = c.r, c.g, c.b
    else
        r, g, b = Alerts.Color(cfg)
    end
    s.SetColor(r, g, b)
    Styles.SetIconShown(s, cfg.showIcon)
    -- How far apart its two sides are (styles that have two)
    Styles.SetSpread(s, cfg.spread)
    -- Name under the style (styles that write it themselves keep theirs)
    local showLabel = cfg.showLabel
    if s.SetLabelShown then s.SetLabelShown(showLabel) end
    label:SetText(P.name)
    sub:SetText(P.label)
    label:SetTextColor(Styles.Light(r, g, b, 0.45))
    label:ClearAllPoints()
    label:SetPoint("CENTER", center, "CENTER", 0, s.labelY)
    sub:ClearAllPoints()
    sub:SetPoint("TOP", label, "BOTTOM", 0, -2)
    local own = s.ownLabel
    label:SetShown(showLabel and not own)
    sub:SetShown(showLabel and not own and P.label ~= "")
    return r, g, b
end

function A:ApplyLook()
    local cfg = self:C()
    local s = self:Style()
    self.cur = s
    local _, colorKey = Alerts.LookFor(cfg, self:LookStacks())
    self.lookSig = s.key .. "|" .. tostring(colorKey)
    local r, g, b = Alerts.Dress(s, self.label, self.sub, self.fader, self.P, cfg, colorKey)
    self.stacksText:ClearAllPoints()
    self.stacksText:SetPoint("CENTER", self.fader, "CENTER", s.stackX or 30, s.stackY or -28)
    self.stackR, self.stackG, self.stackB = Styles.Light(r, g, b, 0.6)
    self.stacksText:SetTextColor(self.stackR, self.stackG, self.stackB)
    if cfg.edges then
        local e = self:Edges()
        e.l:SetVertexColor(r, g, b); e.r:SetVertexColor(r, g, b)
    end
    self.fader:SetAlpha(cfg.alpha * self.fade)
    self.expSet, self.timeKey, self.stackShown, self.timeRed, self.sides = nil, nil, nil, nil, nil
    Styles.SetTimeColor(s, false)
    if self.vis > 0 or self.target > 0 then self:ShowParts() end
    for _, o in pairs(self.frames) do if o ~= s then o.frame:Hide() end end
    -- What the game draws goes where this look writes its time and count
    ns.GameAura.Rearm(self.key)
    PlaceGameCooldown(self)
end

function A:ShowParts()
    local s, cfg = self.cur, self:C()
    for _, o in pairs(self.frames) do if o ~= s then o.frame:Hide() end end
    s.frame:Show()
    -- Only the screen edges: the alert itself stays hidden (shown while placing, to move it)
    self.fader:SetShown(not (cfg.edges and cfg.edgesOnly) or self:Placing())
    if cfg.edges then self:Edges():Show() elseif self.edges then self.edges:Hide() end
    self.timeKey, self.stackShown = nil, nil
end

function A:HideParts()
    self.fader:Hide()
    if self.edges then self.edges:Hide() end
end

-- Placing mode shows the alert as it will look: a demo timer and the most stacks
function A:Placing() return ns.Mover and ns.Mover.active and ns.Mover:Has(self.key) end

-- A real proc whose whole alert the game draws: MageProcs shows none
function A:GameDrawn() return self.on and not self.test and ns.GameAura.DrawsAll(self.key) end

-- The look follows the stacks (a look of their own chosen for some): made again when it changes
function A:CheckLook()
    local cfg = self:C()
    if not (Alerts.HasStackLooks(cfg) or self.lookSig) then return end
    local style, color = Alerts.LookFor(cfg, self:LookStacks())
    if Styles.Resolve(style, self.key) .. "|" .. tostring(color) ~= self.lookSig then self:ApplyLook() end
end

function A:UpdateTarget()
    self:CheckLook()
    local want = (self.on and not self:GameDrawn()) or self:Placing()
    local was = self.target
    self.target = want and 1 or 0
    if want then
        if self.vis == 0 then
            self:ShowParts()
            if was == 0 then self.appearAt = GetTime() end
            self:Tick(0)
        end
        self.running = true
        driver:Show()
    elseif self.vis > 0 then
        self.running = true
        driver:Show()
    else
        self:HideParts()
        self.running = false
    end
end

-- From the engine: whether this proc's alert shows, with its timer and stacks. estimated: the
-- timer is the engine's estimate, not the buff's own
function Alerts:Set(key, on, exp, dur, stacks, isTest, estimated, gameCount, sure)
    local a = alerts[key]
    if not a then
        if not on then return end
        a = self:Get(key)
    end
    -- Whether the time is the real one (Engine.lua): where MageProcs's own reading comes first
    -- (Arcane Blast), it then writes it instead of the game's
    a.timeSure = (on and not isTest and sure) and true or nil
    -- Gone: what the game draws of it is the game's again (GameAura.Yield)
    if not on and a.on then
        ns.GameAura.Yield(key, "time", false)
        ns.GameAura.Yield(key, "count", false)
    end
    -- The game's whole alert standing in (Arcane Blast) only while this one isn't up
    ns.GameAura.Yield(key, "body", on and true or false)
    -- The Cooldown Manager's own count, a secret (Engine.lua): kept as it is, never compared;
    -- written by Tick as each check hands it on (a secret can't be told from the last one, so it
    -- is written again then, not every frame)
    if U.IsSecret(gameCount) then
        a.gameCount, a.hasGameCount, a.gameCountNew = gameCount, true, true
    else
        a.gameCount, a.hasGameCount, a.gameCountNew = nil, nil, nil
    end
    if on == a.on and exp == a.exp and dur == a.dur and stacks == a.stacks and isTest == a.test
        and estimated == a.estimated then return end
    a.on, a.exp, a.dur, a.stacks, a.test, a.estimated = on, exp, dur, stacks, isTest, estimated
    a.expSet = nil
    a:UpdateTarget()
end

function A:Tick(elapsed)
    local now = GetTime()
    local cfg = self:C()
    local vis, target = self.vis, self.target
    if vis ~= target then
        if target > vis then vis = min(1, vis + elapsed / FADE_IN) else vis = max(0, vis - elapsed / FADE_OUT) end
        self.vis = vis
        local fade = vis * vis * (3 - 2 * vis)
        self.fade = fade
        self.fader:SetAlpha(cfg.alpha * fade)
        if target == 1 then self.fader:SetScale(1 + POP * (1 - fade)) else self.fader:SetScale(0.9 + 0.1 * fade) end
        if vis == 0 and target == 0 then
            self:HideParts()
            self.running = false
            ns.GameAura.SafeFollow(self.key)
            return
        end
    end
    local s = self.cur
    local rem, exp, dur, stacks = self.rem, nil, self.dur, self.stacks
    -- A real proc whose time left or stack count the game draws (GameAura.lua)
    local real = self.on and not self.test
    if real then
        -- What MageProcs knows itself comes first where the proc asks for it (Arcane Blast)
        ns.GameAura.Yield(self.key, "count", type(stacks) == "number" and stacks > 0)
        ns.GameAura.Yield(self.key, "time", self.timeSure and self.exp ~= nil)
    end
    local gameTime = real and (ns.GameAura.OwnsTime(self.key) or self.gcdShown)
    if target == 1 then          -- while fading out, the last values stay as they were
        if self.on then
            exp = self.exp
            -- The game shows the real time left: no estimate of MageProcs' own, not even in the look
            if gameTime and self.estimated then exp = nil end
            if exp then rem = max(0, exp - now) else rem = nil end
        else                     -- placing: a demo that loops
            local p = ns.PROC_BY[self.key]
            dur = ns.db.testDuration
            if p.kind == "buff" then
                rem = nil
            else
                local start = self.appearAt or now
                exp = start + (floor((now - start) / dur) + 1) * dur   -- the same value all cycle long
                rem = exp - now
            end
            stacks = p.maxStacks
        end
        self.rem, self.dispDur = rem, dur
        if s.SetExpiry and (exp or false) ~= self.expSet then
            self.expSet = exp or false
            s.SetExpiry(exp, dur)
        end
    end
    local p = Styles.Pulse(now, rem)
    if s.pulse then s.pulse:SetAlpha(s.pA + s.pB * p) end
    if s.Animate then s.Animate(now, rem, p, self.dispDur or dur, stacks) end

    local key = cfg.showTimer and not gameTime and TimeKey(rem) or false
    if key ~= self.timeKey then
        self.timeKey = key
        Styles.SetTime(s, TimeText(key))
    end
    -- Red for its last seconds, when asked (Display tab); the game's own time does it itself
    local warn = cfg.warnAt
    local red = (key and warn and warn > 0 and rem and rem <= warn) and true or false
    if red ~= self.timeRed then
        self.timeRed = red
        Styles.SetTimeColor(s, red)
    end
    local st = (cfg.showStacks and not (real and ns.GameAura.OwnsCount(self.key)) and stacks) or 0
    if st == 0 and real and cfg.showStacks and self.hasGameCount and not ns.GameAura.OwnsCount(self.key) then
        -- The count only the Cooldown Manager's icon knows (in combat, the casts hidden): the
        -- game's own text, 2 or more, handed on as it is
        if self.stackShown ~= "game" then
            self.stackShown = "game"
            if s.SetStacks then s.SetStacks(nil) end
            self.gameCountNew = true
        end
        if self.gameCountNew then
            self.gameCountNew = nil
            local okX, text = pcall(GameCountText, self.gameCount)
            if okX then self.stacksText:SetText(text) else pcall(self.stacksText.SetText, self.stacksText, self.gameCount) end
        end
    elseif st ~= self.stackShown then
        self.stackShown = st
        -- A count from 2 up, as the game writes it; a tracker (Arcane Blast) from x1, as it is
        -- built by your casts and its first stack already counts
        local from = (ns.PROC_BY[self.key].kind == "tracker") and 1 or 2
        if s.SetStacks then
            s.SetStacks(st > 0 and st or nil, from)
            self.stacksText:SetText("")
        else
            self.stacksText:SetText(st >= from and StackText(st) or "")
        end
    end
    -- A proc with charges (Fingers of Frost) with one left: one side of a two-sided style
    -- (Appearance tab). Only when the count is known: with it unknown, or 2 or more (the game's
    -- secret count), both sides. As up to 1.16.x: 1.17.0 had the game draw the right side over
    -- this alert, and in game it stayed after a charge was used (1.17.1)
    local sides = (cfg.sideCharge and ns.PROC_BY[self.key].gameStacks and stacks == 1) and 1 or 2
    if sides ~= self.sides then
        self.sides = sides
        Styles.SetSides(s, sides)
    end
    if cfg.edges and self.edges then self.edges:SetAlpha(cfg.alpha * self.fade * p * 0.8) end
    -- What the game draws over the alert follows it (out of combat)
    ns.GameAura.SafeFollow(self.key)
end

-- Every frame while an alert shows or fades: an error in one alert stays in it, kept for /mp errors
-- (U.Safe), never the game's, and the others go on
driver:SetScript("OnUpdate", function(self, elapsed)
    local any = false
    for i = 1, #order do
        local a = order[i]
        if a.running then
            local ok, err = pcall(a.Tick, a, elapsed)
            if not ok then U.KeepError("alerts", err, true) end
            if a.running then any = true end
        end
    end
    if not any then self:Hide() end
end)

----------------------------------------------------------------------
-- A cooldown's time left where the game hides it (in combat): the game's own Cooldown widget,
-- handed the spell's cooldown as the game keeps it (C_Spell.GetSpellCooldownDuration, a duration
-- object: nothing is read). Numbers only, where the style writes its time. If the client lacks it
-- or refuses it, nothing is shown, for the session: never a made-up time.
----------------------------------------------------------------------
local function GameCooldownFrame(a)
    local cd = a.gameCd
    if cd then return cd end
    local ok, f = pcall(CreateFrame, "Cooldown", nil, a.fader, "CooldownFrameTemplate")
    if not (ok and f) then return nil end
    f:SetSize(90, 36)
    pcall(f.SetDrawSwipe, f, false)
    pcall(f.SetDrawEdge, f, false)
    pcall(f.SetDrawBling, f, false)
    pcall(f.SetHideCountdownNumbers, f, false)
    f:SetFrameLevel(a.fader:GetFrameLevel() + 25)
    a.gameCd = f
    return f
end

function PlaceGameCooldown(a)
    local cd, s = a.gameCd, a.cur
    if not (cd and s) then return end
    cd:ClearAllPoints()
    if s.timer then cd:SetPoint("CENTER", s.timer, "CENTER", 0, 0) else cd:SetPoint("CENTER", a.fader, "CENTER", 0, -48) end
    if cd.GetCountdownFontString then
        local ok, fs = pcall(cd.GetCountdownFontString, cd)
        if ok and fs then
            local size = 20
            if s.timer and s.timer.GetFont then
                local okF, _, sz = pcall(s.timer.GetFont, s.timer)
                if okF and type(sz) == "number" and sz > 0 then size = sz end
            end
            pcall(fs.SetFont, fs, Styles.FontFile(), size, "OUTLINE")
        end
    end
end

-- id: the spell whose cooldown to count now, nil for none
function Alerts:SetGameCooldown(key, id)
    local a = alerts[key]
    if not a or a.gcdId == id then return end
    a.gcdId = id
    local get = C_Spell and C_Spell.GetSpellCooldownDuration
    local cd = a.gameCd
    if id and get and not Alerts.gameCdBroken and ns.Cfg(key).showTimer then
        cd = GameCooldownFrame(a)
        local ok, d = false, nil
        if cd then ok, d = pcall(get, id) end
        if ok and U.Has(d) and pcall(cd.SetCooldownFromDurationObject, cd, d, true) then
            PlaceGameCooldown(a)
            cd:Show()
            a.gcdShown = true
            a.timeKey = nil
            return
        end
        if cd then Alerts.gameCdBroken = true end
    end
    if cd then cd:Hide() end
    a.gcdShown = nil
    a.timeKey = nil
end

----------------------------------------------------------------------
-- Changes from the options
----------------------------------------------------------------------
function Alerts:Apply(key)
    local a = alerts[key]
    if a then a:ApplyPosition(); a:ApplyLook() end
end

function Alerts:ApplyAll()
    for _, a in ipairs(order) do a:ApplyPosition(); a:ApplyLook() end
end

-- Names and icons arrived from the client
function Alerts:RefreshInfo()
    for _, a in ipairs(order) do
        for _, s in pairs(a.frames) do s.Refresh() end
        a:ApplyLook()
    end
end

-- A buff of the player's own taken out (Procs.lua): its alert hidden and dropped for good
function Alerts:Forget(key)
    local a = alerts[key]
    if not a then return end
    a.on, a.target, a.vis, a.fade, a.running = false, 0, 0, 0, false
    a:HideParts()
    if a.edges then a.edges:Hide() end
    alerts[key] = nil
    for i = #order, 1, -1 do
        if order[i] == a then table.remove(order, i) end
    end
end

-- Everything hidden at once (no fade): leaving the world
function Alerts:HideAll()
    for _, a in ipairs(order) do
        a.on, a.target, a.vis, a.fade, a.running = false, 0, 0, 0, false
        a:HideParts()
    end
    driver:Hide()
end
