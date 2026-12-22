-- MageProcs: the buff reminders.
-- Out of combat, a line of text says what the Mage is missing, the spell that fixes it, with its
-- icon, in the look of the "Large text" style but small. Each reminder is on its own: its own
-- settings, look and place on screen.
--   * intellect: Arcane Intellect (or Arcane Brilliance, from anyone)
--   * food: conjured food or drink in the bags, at least N of them together
--   * armor: a Mage armor (asked for on CurseForge, 1.8.0): any of them, or Mage Armor, or Frost
--     / Ice Armor, as set. Off until switched on
--   * gem: a mana gem in the bags, of the best rank the Mage can conjure (asked for, 1.10.1)
-- Only spells the character knows are checked. They hide in combat (the client hides buffs from
-- addons then), while dead, and when nothing is missing; a check that can't be read shows nothing.
-- Checks run on the game's events only (buffs, bags, spells, combat), never on a timer.
local _, ns = ...
local U, L, Styles, Detect = ns.U, ns.L, ns.Styles, ns.Detect

local GetTime, ipairs, pcall, select = GetTime, ipairs, pcall, select
local min, max = math.min, math.max

local R = { list = {}, BY = {}, states = {} }
ns.Reminder = R

local FADE_IN, FADE_OUT = 0.18, 0.30   -- seconds
local SETTLE = 2                        -- seconds after login before the first check (bags, buffs)
local RETRIES = 5                       -- rechecks, 1 s apart, while buffs can't be read out of combat
local FONT_SIZE, ICON, GAP, LINE_H = 15, 18, 6, 22

----------------------------------------------------------------------
-- What is checked (Classic ranks, which Forever keeps; see docs/RESEARCH.md)
----------------------------------------------------------------------
local INTELLECT     = { 1459, 1460, 1461, 10156, 10157 }
local BRILLIANCE    = { 23028 }
local CONJURE_WATER = { 5504, 5505, 5506, 6127, 10138, 10139, 10140 }
local CONJURE_FOOD  = { 587, 597, 990, 6129, 10144, 10145, 28612 }
local FROST_ARMOR   = { 168, 7300, 7301 }
local ICE_ARMOR     = { 7302, 7320, 10219, 10220 }
local MAGE_ARMOR    = { 6117, 22782, 22783 }
-- Conjure Mana Agate, Jade, Citrine, Ruby, and the gem each one makes (wago.tools, build 70450)
local CONJURE_GEM   = { 759, 3552, 10053, 10054 }
local GEM_ITEM      = { [759] = 5514, [3552] = 5513, [10053] = 8007, [10054] = 8008 }
-- Conjured water (rank 1 to 7), then conjured food (rank 1 to 7). Mana gems are not food.
local CONJURED = { 5350, 2288, 2136, 3772, 8077, 8078, 8079,
                   5349, 1113, 1114, 1487, 8075, 8076, 22895 }

-- A buff as Detect.Aura reads it: by the IDs of every rank, then by the spells' localized names
local function AuraDef(...)
    local ids, nameIds = {}, {}
    for i = 1, select("#", ...) do
        local list = select(i, ...)
        nameIds[#nameIds + 1] = list[1]
        for _, id in ipairs(list) do ids[#ids + 1] = id end
    end
    return { aura = { ids = ids, nameIds = nameIds, names = {}, excludeSet = {} } }
end

local function Names(def)
    local a = def.aura
    local n = 0
    for _, id in ipairs(a.nameIds) do
        local name = U.SpellName(id)
        if name then n = n + 1; a.names[n] = name end
    end
    for i = #a.names, n + 1, -1 do a.names[i] = nil end
end

local intellectDef = AuraDef(INTELLECT, BRILLIANCE)
-- The armors each setting accepts
local armorDefs = { any = AuraDef(MAGE_ARMOR, ICE_ARMOR, FROST_ARMOR), mage = AuraDef(MAGE_ARMOR),
                    frost = AuraDef(ICE_ARMOR, FROST_ARMOR) }

-- The armor to cast: the one set, else the best one known (Mage Armor, then Ice, then Frost)
local function ArmorSpell(cfg)
    local which = cfg and cfg.armor
    if which == "mage" then return U.Resolve(MAGE_ARMOR) end
    if which == "frost" then return U.Resolve(ICE_ARMOR) or U.Resolve(FROST_ARMOR) end
    return U.Resolve(MAGE_ARMOR) or U.Resolve(ICE_ARMOR) or U.Resolve(FROST_ARMOR)
end

local function HasBuff(def, readable)
    Names(def)
    return (Detect.Aura(def, readable))
end

local GetItemCount = (C_Item and C_Item.GetItemCount) or GetItemCount

-- Conjured food and drink in the bags (nil when the client won't say)
local function FoodCount()
    if not GetItemCount then return nil end
    local n = 0
    for i = 1, #CONJURED do
        local ok, c = pcall(GetItemCount, CONJURED[i])
        c = ok and U.num(c) or nil
        if not c then return nil end
        n = n + c
    end
    return n
end

-- The best gem the Mage can conjure is in the bags (nil when the client won't say)
local function HasGem()
    local spell = U.Resolve(CONJURE_GEM)
    local item = spell and GEM_ITEM[spell]
    if not (item and GetItemCount) then return nil end
    local ok, c = pcall(GetItemCount, item)
    c = ok and U.num(c) or nil
    if c == nil then return nil end
    return c > 0
end

local function HasFood(cfg)
    local n = FoodCount()
    if n == nil then return nil end
    if n >= cfg.foodMin then return true end
    return false, (cfg.foodMin > 1) and ("  " .. n .. "/" .. cfg.foodMin) or nil
end

-- Each reminder: the spell that fixes it (nil = not known here; its settings given), whether it
-- is there, and how it is named before the client has the spell's data
local CHECKS = {
    { key = "intellect", default = INTELLECT[1], name = L.REM_INTELLECT, about = L.R_ABOUT_INTELLECT,
      fallbackName = L.RN_INTELLECT, fallbackIcon = "Interface\\Icons\\Spell_Holy_MagicalSentry",
      Spell = function() return U.Resolve(INTELLECT) or U.Resolve(BRILLIANCE) end,
      Has = function(_, readable) return HasBuff(intellectDef, readable) end },
    { key = "food", default = CONJURE_WATER[1], name = L.REM_FOOD, about = L.R_ABOUT_FOOD,
      fallbackName = L.RN_FOOD, fallbackIcon = "Interface\\Icons\\INV_Drink_18",
      Spell = function() return U.Resolve(CONJURE_WATER) or U.Resolve(CONJURE_FOOD) end,
      Has = HasFood },
    { key = "armor", default = MAGE_ARMOR[1], name = L.REM_ARMOR, about = L.R_ABOUT_ARMOR,
      fallbackName = L.RN_ARMOR, fallbackIcon = "Interface\\Icons\\Spell_MageArmor",
      Default = function(cfg) return (cfg and cfg.armor == "frost") and FROST_ARMOR[1] or MAGE_ARMOR[1] end,
      Spell = ArmorSpell,
      Has = function(cfg, readable) return HasBuff(armorDefs[cfg.armor] or armorDefs.any, readable) end },
    { key = "gem", default = CONJURE_GEM[#CONJURE_GEM], name = L.REM_GEM, about = L.R_ABOUT_GEM,
      fallbackName = L.RN_GEM, fallbackIcon = "Interface\\Icons\\INV_Misc_Gem_Ruby_01",
      Spell = function() return U.Resolve(CONJURE_GEM) end,
      Has = HasGem },
}
R.CHECKS = CHECKS
for _, c in ipairs(CHECKS) do c.line, c.demo, c.demoList = {}, {}, {} end

-- A line: the spell's name in capitals (as "Large text" writes it), its icon, and a count
local function Fill(line, c, spell, extra)
    local name = U.SpellName(spell)
    if not name then U.RequestSpell(spell) end      -- named once the client has it
    line.text = (name or c.fallbackName):upper() .. (extra or "")
    line.icon = U.SpellIcon(spell) or c.fallbackIcon
    return line
end

-- One reminder read once: "ok" | "missing" | "unreadable" | "unknown" (spell not learned) |
-- "off", and for a missing one the spell and what follows its name
local function Read(c, cfg, readable)
    if not cfg.enabled then return "off" end
    local spell = c.Spell(cfg)
    if not spell then return "unknown" end
    local found, extra = c.Has(cfg, readable)
    if found == true then return "ok" end
    if found == false then return "missing", spell, extra end
    return "unreadable"
end

-- A reminder's line as placing, tests and the options' preview show it
function R.DemoLines(key)
    local c = R.BY[key].check
    local cfg = ns.RCfg(key)
    local extra = (c.key == "food" and cfg.foodMin and cfg.foodMin > 1) and ("  0/" .. cfg.foodMin) or nil
    c.demoList[1] = Fill(c.demo, c, c.Spell(cfg) or (c.Default and c.Default(cfg)) or c.default, extra)
    return c.demoList
end

-- Its name, icon and description for the options (the spell's icon once the client has it)
function R.Name(key) return R.BY[key].check.name end
function R.About(key) return R.BY[key].check.about end
function R.Icon(key)
    local c = R.BY[key].check
    local cfg = ns.RCfg(key)
    return U.SpellIcon(c.Spell(cfg) or (c.Default and c.Default(cfg)) or c.default) or c.fallbackIcon
end

----------------------------------------------------------------------
-- The lines on screen (also used by the preview in the options)
----------------------------------------------------------------------
local View = {}
View.__index = View

function R.NewView(parent)
    local v = setmetatable({ parent = parent, rows = {}, n = 0, textW = 0, icons = true, w = 0, h = 0 }, View)
    -- A soft glow behind the lines (1.11.0: it was a thin beam that a player couldn't see, "the
    -- glow effect doesn't work for me"): the round glow, stretched over the text
    local glow = parent:CreateTexture(nil, "BACKGROUND")
    glow:SetTexture(ns.MEDIA .. "Textures\\glow")
    glow:SetBlendMode("ADD")
    glow:SetPoint("CENTER", parent, "CENTER", 0, 0)
    glow:SetAlpha(0.75)
    glow:Hide()
    v.glow = glow
    v.color = { 1, 1, 1 }
    return v
end

function View:Row(i)
    local r = self.rows[i]
    if not r then
        local text = Styles.Font(self.parent, FONT_SIZE)
        text:SetTextColor(self.color[1], self.color[2], self.color[3])
        local icon = self.parent:CreateTexture(nil, "ARTWORK")
        icon:SetSize(ICON, ICON)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:SetPoint("RIGHT", text, "LEFT", -GAP, 0)
        r = { text = text, icon = icon }
        self.rows[i] = r
    end
    return r
end

-- Lines one under the other, each centred with its icon on its left
function View:Layout()
    local n, icons = self.n, self.icons
    local shift = icons and (ICON + GAP) / 2 or 0
    for i = 1, #self.rows do
        local r = self.rows[i]
        local on = i <= n
        if on then
            r.text:ClearAllPoints()
            r.text:SetPoint("CENTER", self.parent, "CENTER", shift, ((n + 1) / 2 - i) * LINE_H)
        end
        r.text:SetShown(on)
        r.icon:SetShown(on and icons)
    end
    self.w = self.textW + (icons and (ICON + GAP) or 0)
    self.h = n * LINE_H
    self.glow:SetSize(self.w * 1.5 + 80, self.h * 2 + 44)
    self.glow:SetShown(self.glowOn == true and n > 0)
end

function View:SetLines(lines)
    local width = 0
    for i = 1, #lines do
        local r = self:Row(i)
        r.text:SetText(lines[i].text)
        r.icon:SetTexture(lines[i].icon)
        width = max(width, r.text:GetStringWidth() or 0)
    end
    self.n, self.textW = #lines, width
    self:Layout()
end

function View:ApplyLook(cfg)
    local r, g, b = ns.Alerts.Color(cfg)
    local lr, lg, lb = Styles.Light(r, g, b, 0.45)
    self.color[1], self.color[2], self.color[3] = lr, lg, lb
    for i = 1, #self.rows do self.rows[i].text:SetTextColor(lr, lg, lb) end
    self.glow:SetVertexColor(r, g, b)
    self.icons, self.glowOn = cfg.showIcon, cfg.glow
    self:Layout()
end

----------------------------------------------------------------------
-- A reminder on screen: its place (anchor) and its fade (fader)
----------------------------------------------------------------------
local Rem = {}
Rem.__index = Rem

local function Smooth(v) return v * v * (3 - 2 * v) end

local function NewReminder(c)
    local r = setmetatable({ key = c.key, check = c, vis = 0, target = 0, lines = {},
        P = { name = c.name } }, Rem)        -- P: what placing mode writes over it
    local driver = CreateFrame("Frame")
    driver:Hide()
    driver:SetScript("OnUpdate", U.Safe("reminder", function(self, elapsed)
        local vis, target = r.vis, r.target
        if target > vis then vis = min(1, vis + elapsed / FADE_IN) else vis = max(0, vis - elapsed / FADE_OUT) end
        r.vis = vis
        r.fader:SetAlpha(r:C().alpha * Smooth(vis))
        if r.edges then r.edges:SetAlpha(r:C().alpha * Smooth(vis) * 0.7) end
        if vis == target then
            self:Hide()
            if vis == 0 then
                r.fader:Hide()
                if r.edges then r.edges:Hide() end
            end
        end
    end))
    r.driver = driver
    R.list[#R.list + 1] = r
    R.BY[c.key] = r
    return r
end

function Rem:C() return ns.RCfg(self.key) end

-- Built the first time it shows (or is placed); never for a character that never needs it
function Rem:Frame()
    if self.anchor then return self end
    local an = CreateFrame("Frame", nil, UIParent)
    an:SetSize(60, 24)
    an:SetFrameStrata("MEDIUM")
    an:SetClampedToScreen(true)
    an:EnableMouse(false)
    local fader = CreateFrame("Frame", nil, an)
    fader:SetAllPoints(an)
    fader:SetAlpha(0)
    fader:Hide()
    self.anchor, self.fader = an, fader
    self.view = R.NewView(fader)
    self:ApplyPosition()
    self:ApplyLook()
    return self
end

function Rem:ApplyPosition()
    if not self.anchor then return end
    local cfg = self:C()
    local an, sc = self.anchor, cfg.scale
    an:SetScale(sc)
    an:ClearAllPoints()
    an:SetPoint("CENTER", UIParent, "CENTER", cfg.x / sc, cfg.y / sc)
end

local function Fit(self)
    local v = self.view
    self.anchor:SetSize(max(60, v.w + 16), max(24, v.h + 8))
end

-- The glow on the screen edges while the line shows (1.11.0), in its color, as the alerts'
function Rem:Edges()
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
    l:SetPoint("TOPLEFT"); l:SetPoint("BOTTOMLEFT"); l:SetWidth(150)
    local r = e:CreateTexture(nil, "ARTWORK")
    r:SetTexture(tex); r:SetBlendMode("ADD"); r:SetTexCoord(1, 0, 0, 1)
    r:SetPoint("TOPRIGHT"); r:SetPoint("BOTTOMRIGHT"); r:SetWidth(150)
    e.l, e.r = l, r
    local cr, cg, cb = ns.Alerts.Color(self:C())
    l:SetVertexColor(cr, cg, cb); r:SetVertexColor(cr, cg, cb)
    e:SetAlpha(0)
    self.edges = e
    return e
end

function Rem:ApplyLook()
    if not self.anchor then return end
    local cfg = self:C()
    self.view:ApplyLook(cfg)
    Fit(self)
    self.fader:SetAlpha(cfg.alpha * Smooth(self.vis))
    if cfg.edges then
        local e = self:Edges()
        local r, g, b = ns.Alerts.Color(cfg)
        e.l:SetVertexColor(r, g, b); e.r:SetVertexColor(r, g, b)
        e:SetAlpha(cfg.alpha * Smooth(self.vis) * 0.7)
        e:SetShown(self.shown and true or false)
    elseif self.edges then
        self.edges:Hide()
    end
end

function Rem:Placing() return ns.Mover and ns.Mover.active and ns.Mover:Has(self.key) end
function Rem:Testing() return self.testUntil ~= nil and GetTime() < self.testUntil end

-- Shows its line when it is missing (always while placing or testing), or fades out
function Rem:UpdateTarget()
    local lines = (self:Placing() or self:Testing()) and R.DemoLines(self.key) or self.lines
    local want = #lines > 0
    if not (want or self.anchor) then return end
    self:Frame()
    if want then
        self.view:SetLines(lines)
        Fit(self)
        self.fader:Show()
        if self:C().edges then self:Edges():Show() end
    end
    self.shown = want
    self.target = want and 1 or 0
    if self.vis ~= self.target then
        self.driver:Show()
    elseif not want then
        self.fader:Hide()
    end
end

-- Gone at once (no fade): leaving the world
function Rem:HideNow()
    self.vis, self.target, self.shown, self.testUntil = 0, 0, false, nil
    self.driver:Hide()
    if self.fader then self.fader:SetAlpha(0); self.fader:Hide() end
end

function Rem:Test()
    self.testUntil = GetTime() + ns.db.testDuration
    C_Timer.After(ns.db.testDuration + 0.05, U.Safe("reminder", function() self:UpdateTarget() end))
    self:UpdateTarget()
end

function Rem:StopTest()
    self.testUntil = nil
    self:UpdateTarget()
end

for _, c in ipairs(CHECKS) do NewReminder(c) end

-- All of them at once
function R.ApplyAll()
    for _, r in ipairs(R.list) do r:ApplyPosition(); r:ApplyLook() end
end

function R.HideNow()
    for _, r in ipairs(R.list) do r:HideNow() end
end

-- Every reminder that is on; false when none is
function R.TestAll()
    local any = false
    for _, r in ipairs(R.list) do
        if r:C().enabled then r:Test(); any = true end
    end
    return any
end

function R.StopTests()
    for _, r in ipairs(R.list) do r:StopTest() end
end

-- The texts on screen now, every reminder in order (for the tests)
function R.Texts()
    local out = {}
    for _, r in ipairs(R.list) do
        if r.shown then
            for i = 1, r.view.n do out[#out + 1] = r.view.rows[i].text:GetText() end
        end
    end
    return out
end

----------------------------------------------------------------------
-- Checks
----------------------------------------------------------------------
local inCombat, settled, retries = false, false, 0

local function Dead()
    if not UnitIsDeadOrGhost then return false end
    local ok, v = pcall(UnitIsDeadOrGhost, "player")
    return ok and U.bool(v) == true
end

local function Resting()
    if not IsResting then return false end
    local ok, v = pcall(IsResting)
    return ok and U.bool(v) == true
end

function R.Evaluate()
    if not ns.db then return end
    local active = ns.isMage and settled and not inCombat and not Dead()
    local readable = active and Detect.AurasReadable(false)
    local unreadable = false
    for _, r in ipairs(R.list) do
        local cfg = r:C()
        local state, spell, extra = "off", nil, nil
        r.lines[1] = nil
        if active and cfg.enabled and not (cfg.hideResting and Resting()) then
            state, spell, extra = Read(r.check, cfg, readable)
            if state == "missing" then
                r.lines[1] = Fill(r.check.line, r.check, spell, extra)
            elseif state == "unreadable" then
                unreadable = true
            end
        end
        R.states[r.key] = state
    end
    -- Buffs that can't be read out of combat (a moment after it, or a restriction): looked at
    -- again a few times, then only on the next event
    if unreadable and retries < RETRIES then
        retries = retries + 1
        C_Timer.After(1, R.Request)
    elseif not unreadable then
        retries = 0
    end
    for _, r in ipairs(R.list) do r:UpdateTarget() end
end

local runner = CreateFrame("Frame")
runner:Hide()
runner:SetScript("OnUpdate", U.Safe("reminder", function(self)
    self:Hide()
    R.Evaluate()
end))
-- On the next frame (several events in one frame make one check)
function R.Request() runner:Show() end

----------------------------------------------------------------------
-- Game events (registered for Mages only)
----------------------------------------------------------------------
local ev = CreateFrame("Frame")
local EVENTS = {
    "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "BAG_UPDATE_DELAYED", "SPELLS_CHANGED", "SPELL_DATA_LOAD_RESULT",
    "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_UPDATE_RESTING",
}

function R.Start()
    for _, e in ipairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end
    U.FollowLocks(ev)
    if not (ev.RegisterUnitEvent and pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player")) then
        pcall(ev.RegisterEvent, ev, "UNIT_AURA")
    end
    inCombat = U.InCombat()
    C_Timer.After(SETTLE, function() settled = true; R.Request() end)
end

ev:SetScript("OnEvent", U.Safe("reminder", function(_, event, unit)
    if event == "PLAYER_REGEN_DISABLED" then
        inCombat = true
        R.Evaluate()                    -- gone as the fight starts
        return
    elseif event == "PLAYER_REGEN_ENABLED" then
        inCombat, retries = U.InCombat(), 0
        if inCombat then return end             -- still locked (an encounter, a battleground)
    elseif event == "PLAYER_ENTERING_WORLD" then
        inCombat = U.InCombat()
    elseif event == "UNIT_AURA" and unit ~= "player" then
        return
    elseif inCombat then
        return                          -- everything is read again when the fight ends
    end
    R.Request()
end))

----------------------------------------------------------------------
-- /mp status
----------------------------------------------------------------------
local STATE_TEXT = { ok = "R_OK", missing = "R_MISSING", unreadable = "UNAVAILABLE", unknown = "R_NOT_KNOWN", off = "OFF" }
function R.Status()
    if not ns.isMage then return end
    local readable = Detect.AurasReadable(inCombat)
    local parts = {}
    for _, r in ipairs(R.list) do
        local state = Read(r.check, r:C(), readable)
        parts[#parts + 1] = r.check.name .. " " .. L[STATE_TEXT[state]]
    end
    U.Print(L.STATUS_REMINDER:format(table.concat(parts, ", ")))
end
