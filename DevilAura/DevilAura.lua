local ADDON_NAME, DA = ...
DA = DA or {}
_G.DevilAura = DA

DA.VERSION = "1.4.2"
DA.MEDIA = "Interface\\AddOns\\" .. (ADDON_NAME or "DevilAura") .. "\\Media\\Textures\\"
DA.unlocked = false
DA.testUntil = 0
DA.testOnlyId = nil
DA.configOpen = false

-- Nunca usar "TRILINEAR" no cliente Forever (evita crash do cliente)
local TEX = DA.MEDIA

local DEFAULTS = {
    style = "sidebars",  -- "sidebars" | "arc" | "ice" | "crystal" | "shield" | "bar" | ...
    scale = 1.0,
    alpha = 0.94,
    warnAt = 3.0,
    spacing = 128,
    showGlow = true,
    showIcon = true,
    showText = true,
    gradient = true,
    reverse = false,
    autoMirror = true,
    unit = "player",     -- "player" | "target" | "focus"
    mineOnly = true,     -- rastrear apenas buffs/curas lancados por voce
    enabled = {
        rejuv = true,
        regrowth = true,
        thorns = false,
        barkskin = false,
    },
    colors = {},
    positions = {},
    auraCfg = {},
    customSpells = {},
}

-- Todas as auras/skins (incluindo as barras finas verticais + todas as texturas do MageProcs)
DA.STYLE_DEFS = {
    -- Linha 1: Escudos & Barras drenando
    { id = "sidebars",  label = "Side bars",    kind = "vbar",    tex = "bar",           w = 10,  h = 112 },
    { id = "arc",       label = "Arcs",         kind = "shield",  tex = "shieldarc",     mirror = "shieldarcl",     w = 60,  h = 128 },
    { id = "ice",       label = "Ice arc",      kind = "shield",  tex = "shieldice",     mirror = "shieldicel",     w = 60,  h = 128 },
    { id = "crystal",   label = "Crystal",      kind = "shield",  tex = "shieldcrystal", mirror = "shieldcrystall", w = 72,  h = 152 },
    { id = "bar",       label = "Progress bar", kind = "hbar",    tex = "bar",           w = 156, h = 18 },
    -- Linha 2: Auras circulares & magicas
    { id = "shield",    label = "Shield",       kind = "shield",  tex = "shield",        w = 56,  h = 56 },
    { id = "crescent",  label = "Crescent",     kind = "aura",    tex = "crescent",      w = 120, h = 120 },
    { id = "ring",      label = "Ring",         kind = "aura",    tex = "ring",          w = 110, h = 110 },
    { id = "sigil",     label = "Sigil",        kind = "aura",    tex = "sigil",         w = 118, h = 118, spin = true },
    { id = "runes",     label = "Rune circle",  kind = "aura",    tex = "runes",         w = 118, h = 118, spin = true },
    -- Linha 3: Efeitos & Procs
    { id = "spark",     label = "Starburst",    kind = "aura",    tex = "spark",         w = 108, h = 108 },
    { id = "flame",     label = "Flames",       kind = "aura",    tex = "flame",         w = 108, h = 108 },
    { id = "frost",     label = "Frost",        kind = "aura",    tex = "snowflake",     w = 108, h = 108, spin = true },
    { id = "diamond",   label = "Diamond",      kind = "aura",    tex = "diamond",       w = 96,  h = 96 },
    { id = "orb",       label = "Orb",          kind = "aura",    tex = "orb",           w = 92,  h = 92 },
    -- Linha 4: Minimalistas & Molduras
    { id = "hexframe",  label = "Hex frame",    kind = "aura",    tex = "hexframe",      w = 94,  h = 94 },
    { id = "frame",     label = "Icon glow",    kind = "aura",    tex = "frame",         w = 84,  h = 84 },
    { id = "chevron",   label = "Chevrons",     kind = "aura",    tex = "chevron",       w = 92,  h = 92 },
    { id = "wave",      label = "Halo",         kind = "aura",    tex = "wave",          w = 118, h = 64 },
    { id = "beam",      label = "Beam",         kind = "aura",    tex = "beam",          w = 136, h = 42 },
    -- Linha 5: Restantes do MageProcs (100% das texturas!)
    { id = "arc_plain", label = "Glow arc",     kind = "aura",    tex = "arc",           w = 112, h = 112 },
    { id = "corner",    label = "Brackets",     kind = "aura",    tex = "corner",        w = 88,  h = 88 },
    { id = "edge",      label = "Edge",         kind = "aura",    tex = "edge",          w = 128, h = 38 },
    { id = "dot",       label = "Pulse dot",    kind = "aura",    tex = "dot",           w = 54,  h = 54 },
}

local SKINS = {}
for i = 1, #DA.STYLE_DEFS do
    local sd = DA.STYLE_DEFS[i]
    SKINS[sd.id] = {
        id = sd.id,
        label = sd.label,
        kind = sd.kind,
        fill = TEX .. sd.tex,
        mirror = sd.mirror and (TEX .. sd.mirror) or nil,
        w = sd.w,
        h = sd.h,
        vertical = (sd.kind == "shield" or sd.kind == "vbar"),
        text = (sd.kind == "hbar" or sd.id == "shield") and "center" or "below",
        tsize = (sd.kind == "hbar") and 12 or 15,
        track = (sd.kind == "aura") and 0.16 or 0.34,
        back = (sd.kind == "hbar" or sd.kind == "vbar"),
        glowMulW = (sd.kind == "hbar") and 1.35 or 2.2,
        glowMulH = (sd.kind == "hbar") and 2.4 or 1.6,
        glowA = (sd.kind == "aura") and 0.28 or 0.20,
        spin = sd.spin or false,
    }
end
DA.SKINS = SKINS

DA.COLOR_PRESETS = {
    { 0.29, 0.87, 0.50 }, -- Verde esmeralda
    { 0.95, 0.83, 0.48 }, -- Dourado
    { 0.40, 0.91, 0.98 }, -- Ciano / Gelo
    { 0.96, 0.25, 0.37 }, -- Crimson
    { 0.66, 0.55, 0.98 }, -- Arcano / Violeta
    { 0.98, 0.57, 0.24 }, -- Fogo / Laranja
    { 0.95, 0.97, 0.99 }, -- Branco
}

local BUILTIN_TRACKED = {
    {
        id = "rejuv",
        label = "Rejuvenation",
        sub = "Druid · HoT",
        names = { ["Rejuvenation"] = true, ["Rejuvenescimento"] = true },
        fallbackIcon = 136081,
        color = { 0.29, 0.87, 0.50 },
        fakeDur = 12,
        builtin = true,
    },
    {
        id = "regrowth",
        label = "Regrowth",
        sub = "Druid · HoT",
        names = { ["Regrowth"] = true, ["Recrescimento"] = true },
        fallbackIcon = 136085,
        color = { 0.95, 0.83, 0.48 },
        fakeDur = 21,
        builtin = true,
    },
    {
        id = "thorns",
        label = "Thorns",
        sub = "Druid · Buff",
        names = { ["Thorns"] = true, ["Espinhos"] = true },
        fallbackIcon = 136104,
        color = { 0.96, 0.62, 0.22 },
        fakeDur = 30,
        builtin = true,
    },
    {
        id = "barkskin",
        label = "Barkskin",
        sub = "Druid · Defensivo",
        names = { ["Barkskin"] = true, ["Pele de Arvore"] = true, ["Pele de Árvore"] = true },
        fallbackIcon = 136097,
        color = { 0.40, 0.91, 0.98 },
        fakeDur = 12,
        builtin = true,
    },
}

local function mergeDefaults(target, defaults)
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            if type(target[k]) ~= "table" then
                target[k] = {}
            end
            mergeDefaults(target[k], v)
        elseif target[k] == nil then
            target[k] = v
        end
    end
end

local function lightColor(r, g, b, k)
    k = k or 0.6
    return r + (1 - r) * k, g + (1 - g) * k, b + (1 - b) * k
end
DA.LightColor = lightColor

local function fontFile()
    if GameFontNormal and GameFontNormal.GetFont then
        local file = GameFontNormal:GetFont()
        if type(file) == "string" then return file end
    end
    return "Fonts\\FRIZQT__.TTF"
end
DA.FontFile = fontFile

local function trim(s)
    if not s then return "" end
    return (tostring(s):match("^%s*(.-)%s*$"))
end

function DA:Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cFFB880FF[DevilAura]|r " .. tostring(msg))
    end
end

function DA:CreateBackdrop(frame, bg, border, edgeSize)
    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = edgeSize or 1,
        insets = { left = 0, right = 0, top = 0, bottom = 0 },
    })
    if bg then frame:SetBackdropColor(unpack(bg)) end
    if border then frame:SetBackdropBorderColor(unpack(border)) end
end

function DA:GetAuraColor(tr)
    local ov = DevilAuraDB and DevilAuraDB.colors and DevilAuraDB.colors[tr.id]
    if ov and type(ov) == "table" then
        return ov[1], ov[2], ov[3]
    end
    return tr.color[1], tr.color[2], tr.color[3]
end

local function resolveBool(ov, key, fallback)
    if ov and ov[key] ~= nil then
        return ov[key] and true or false
    end
    return fallback and true or false
end

local cfgCache = {}

function DA:GetAuraCfg(id)
    local cached = cfgCache[id]
    if cached then return cached end
    local db = DevilAuraDB
    local ov = db and db.auraCfg and db.auraCfg[id]
    cached = {
        style      = (ov and ov.style)      or (db and db.style)      or "sidebars",
        scale      = (ov and ov.scale)      or (db and db.scale)      or 1.0,
        alpha      = (ov and ov.alpha)      or (db and db.alpha)      or 0.94,
        warnAt     = (ov and ov.warnAt)     or (db and db.warnAt)     or 3.0,
        unit       = (ov and ov.unit)       or (db and db.unit)       or "player",
        mineOnly   = resolveBool(ov, "mineOnly",   db and db.mineOnly   ~= false),
        showGlow   = resolveBool(ov, "showGlow",   db and db.showGlow   ~= false),
        showIcon   = resolveBool(ov, "showIcon",   db and db.showIcon   ~= false),
        showText   = resolveBool(ov, "showText",   db and db.showText   ~= false),
        gradient   = resolveBool(ov, "gradient",   db and db.gradient   ~= false),
        reverse    = resolveBool(ov, "reverse",    db and db.reverse    == true),
        autoMirror = resolveBool(ov, "autoMirror", db and db.autoMirror ~= false),
    }
    cfgCache[id] = cached
    return cached
end

function DA:SetAuraField(id, key, val)
    DevilAuraDB.auraCfg = DevilAuraDB.auraCfg or {}
    DevilAuraDB.auraCfg[id] = DevilAuraDB.auraCfg[id] or {}
    DevilAuraDB.auraCfg[id][key] = val
    cfgCache[id] = nil
    self:ApplyLayout()
end

function DA:ApplyAuraCfgToAll(srcId)
    local cfg = self:GetAuraCfg(srcId)
    DevilAuraDB.style      = cfg.style
    DevilAuraDB.scale      = cfg.scale
    DevilAuraDB.alpha      = cfg.alpha
    DevilAuraDB.warnAt     = cfg.warnAt
    DevilAuraDB.unit       = cfg.unit
    DevilAuraDB.mineOnly   = cfg.mineOnly
    DevilAuraDB.showGlow   = cfg.showGlow
    DevilAuraDB.showIcon   = cfg.showIcon
    DevilAuraDB.showText   = cfg.showText
    DevilAuraDB.gradient   = cfg.gradient
    DevilAuraDB.reverse    = cfg.reverse
    DevilAuraDB.autoMirror = cfg.autoMirror
    DevilAuraDB.auraCfg    = {}
    cfgCache = {}
    self:ApplyLayout()
    self:Print("Estilo aplicado em |cFF4ADE80todas as auras|r!")
end

function DA:CycleAuraColor(id)
    local cur = DevilAuraDB.colors[id]
    local nextIdx = 1
    if cur then
        for i = 1, #DA.COLOR_PRESETS do
            local p = DA.COLOR_PRESETS[i]
            if math.abs(p[1] - cur[1]) < 0.02 and math.abs(p[2] - cur[2]) < 0.02 and math.abs(p[3] - cur[3]) < 0.02 then
                nextIdx = (i % #DA.COLOR_PRESETS) + 1
                break
            end
        end
    end
    local p = DA.COLOR_PRESETS[nextIdx]
    DevilAuraDB.colors[id] = { p[1], p[2], p[3] }
    self:ApplyLayout()
end

DA.trackedList = {}
local nameToTrack = {}
local activeCache = {}
local widgets = {}
local hasAnyActive = false
local updaterFrame

local function rebuildTrackedIndex()
    local db = DevilAuraDB
    local list = {}
    nameToTrack = {}

    for i = 1, #BUILTIN_TRACKED do
        local tr = BUILTIN_TRACKED[i]
        table.insert(list, tr)
        for n in pairs(tr.names) do
            nameToTrack[n:lower()] = tr
        end
    end

    if db and type(db.customSpells) == "table" then
        for i = 1, #db.customSpells do
            local cs = db.customSpells[i]
            if cs and cs.id and cs.label and cs.label ~= "" then
                local tr = {
                    id = cs.id,
                    label = cs.label,
                    sub = "Custom · Buff",
                    names = { [cs.label] = true },
                    fallbackIcon = cs.icon or 134400,
                    color = cs.color or { 0.66, 0.55, 0.98 },
                    fakeDur = cs.fakeDur or 15,
                    builtin = false,
                }
                table.insert(list, tr)
                nameToTrack[cs.label:lower()] = tr
                if db.enabled[tr.id] == nil then
                    db.enabled[tr.id] = true
                end
            end
        end
    end

    DA.trackedList = list

    for i = 1, #list do
        local tr = list[i]
        if not activeCache[tr.id] then
            activeCache[tr.id] = {
                active = false,
                icon = tr.fallbackIcon,
                duration = 0,
                expirationTime = 0,
            }
        end
    end
end

local function getDefaultPos(idx, style, spacing)
    if style == "bar" then
        return 0, -40 - (idx - 1) * 28
    end
    local side = (idx % 2 == 1) and -1 or 1
    local rank = math.floor((idx - 1) / 2)
    return side * (spacing + rank * 76), -20
end

local function saveWidgetPos(id, frame)
    local eff = frame:GetEffectiveScale()
    local uEff = UIParent:GetEffectiveScale()
    local cx, cy = frame:GetCenter()
    local ux, uy = UIParent:GetCenter()
    if cx and cy and ux and uy and eff and eff > 0 and uEff and uEff > 0 then
        local x = cx - (ux * uEff / eff)
        local y = cy - (uy * uEff / eff)
        DevilAuraDB.positions[id] = {
            x = math.floor(x + 0.5),
            y = math.floor(y + 0.5),
        }
    end
end

local function buildAuraWidget(tr)
    local holder = CreateFrame("Frame", "DevilAuraWidget_" .. tr.id, UIParent, "BackdropTemplate")
    holder:SetSize(60, 128)
    holder:SetFrameStrata("MEDIUM")
    holder:SetClampedToScreen(true)
    holder:SetMovable(true)
    holder:RegisterForDrag("LeftButton")
    DA:CreateBackdrop(holder, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, 1)

    holder:SetScript("OnDragStart", function(self)
        if DA.unlocked then self:StartMoving() end
    end)
    holder:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self:SetUserPlaced(false)
        saveWidgetPos(tr.id, self)
        local saved = DevilAuraDB.positions[tr.id]
        if saved then
            self:ClearAllPoints()
            self:SetPoint("CENTER", UIParent, "CENTER", saved.x, saved.y)
        end
    end)

    local glow = holder:CreateTexture(nil, "BACKGROUND")
    glow:SetTexture(TEX .. "glow")
    glow:SetBlendMode("ADD")
    glow:SetPoint("CENTER", holder, "CENTER", 0, 0)

    local back = holder:CreateTexture(nil, "BACKGROUND")
    back:SetColorTexture(0, 0, 0, 0.58)
    back:SetPoint("TOPLEFT", holder, "TOPLEFT", -1, 1)
    back:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 1, -1)
    back:Hide()

    local track = holder:CreateTexture(nil, "BORDER")
    track:SetAllPoints(holder)

    local bar = CreateFrame("StatusBar", nil, holder)
    bar:SetAllPoints(holder)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(1)

    local auraTex = holder:CreateTexture(nil, "ARTWORK")
    auraTex:SetAllPoints(holder)
    auraTex:SetBlendMode("ADD")
    auraTex:Hide()

    -- Segunda camada brilhante branca/clara (core incandescente igual ao MageProcs!)
    local auraCore = holder:CreateTexture(nil, "OVERLAY")
    auraCore:SetPoint("CENTER", holder, "CENTER", 0, 0)
    auraCore:SetSize(72, 72)
    auraCore:SetBlendMode("ADD")
    auraCore:Hide()

    -- Animacao nativa de rotacao (sigil/runes/frost/starburst) - ZERO custo Lua por frame!
    local spinAG = auraTex:CreateAnimationGroup()
    spinAG:SetLooping("REPEAT")
    local rot = spinAG:CreateAnimation("Rotation")
    rot:SetDegrees(360)
    rot:SetDuration(12)

    -- Animacao nativa de respiracao/pulso (Swell + Fade) igual ao MageProcs!
    local pulseAG = auraCore:CreateAnimationGroup()
    pulseAG:SetLooping("BOUNCE")
    local pScale = pulseAG:CreateAnimation("Scale")
    pScale:SetScaleFrom(0.88, 0.88)
    pScale:SetScaleTo(1.18, 1.18)
    pScale:SetDuration(0.85)
    local pAlpha = pulseAG:CreateAnimation("Alpha")
    pAlpha:SetFromAlpha(0.55)
    pAlpha:SetToAlpha(1.0)
    pAlpha:SetDuration(0.85)

    local glowAG = glow:CreateAnimationGroup()
    glowAG:SetLooping("BOUNCE")
    local gScale = glowAG:CreateAnimation("Scale")
    gScale:SetScaleFrom(0.90, 0.90)
    gScale:SetScaleTo(1.16, 1.16)
    gScale:SetDuration(1.15)
    local gAlpha = glowAG:CreateAnimation("Alpha")
    gAlpha:SetFromAlpha(0.45)
    gAlpha:SetToAlpha(1.0)
    gAlpha:SetDuration(1.15)

    local top = CreateFrame("Frame", nil, holder)
    top:SetAllPoints(holder)
    top:SetFrameLevel(bar:GetFrameLevel() + 3)

    local icon = top:CreateTexture(nil, "ARTWORK")
    icon:SetSize(24, 24)
    icon:SetPoint("BOTTOM", holder, "TOP", 0, 4)
    icon:SetTexture(tr.fallbackIcon)
    local masked = pcall(function()
        local mask = top:CreateMaskTexture()
        mask:SetTexture(TEX .. "mask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(icon)
        icon:AddMaskTexture(mask)
    end)
    if not masked then
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end

    local timer = top:CreateFontString(nil, "OVERLAY")
    timer:SetFont(fontFile(), 15, "OUTLINE")
    timer:SetShadowOffset(1, -1)
    timer:SetShadowColor(0, 0, 0, 0.85)
    timer:SetText("0.0")

    local dragTag = top:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    dragTag:SetPoint("BOTTOM", icon, "TOP", 0, 3)
    dragTag:SetText(tr.label)
    dragTag:Hide()

    holder:Hide()

    return {
        meta = tr,
        holder = holder,
        glow = glow,
        back = back,
        track = track,
        bar = bar,
        auraTex = auraTex,
        auraCore = auraCore,
        spinAG = spinAG,
        pulseAG = pulseAG,
        glowAG = glowAG,
        icon = icon,
        timer = timer,
        dragTag = dragTag,
        lastIcon = nil,
        lastTimerText = nil,
        lastWarn = false,
        colorDirty = true,
    }
end

local function ensureWidgets()
    local valid = {}
    for i = 1, #DA.trackedList do
        local tr = DA.trackedList[i]
        valid[tr.id] = true
        if not widgets[tr.id] then
            widgets[tr.id] = buildAuraWidget(tr)
        end
    end
    for id, w in pairs(widgets) do
        if not valid[id] then
            w.holder:Hide()
            w.holder:EnableMouse(false)
        end
    end
end

local isSecret = issecretvalue or function() return false end

local function plain(v)
    if v == nil or isSecret(v) then return nil end
    return v
end

local function aurasHidden()
    local h
    if C_Secrets and C_Secrets.ShouldAurasBeSecret then
        pcall(function() h = plain(C_Secrets.ShouldAurasBeSecret()) end)
    end
    if h ~= nil then return h end
    return (InCombatLockdown and InCombatLockdown()) and true or false
end

local function resolveSpellName(spellID)
    local id = plain(spellID)
    if not id then return nil end
    local n
    if C_Spell and C_Spell.GetSpellName then
        pcall(function() n = plain(C_Spell.GetSpellName(id)) end)
    end
    if not n and GetSpellInfo then
        pcall(function() n = plain(GetSpellInfo(id)) end)
    end
    return n
end

local function findTrackedByName(name)
    name = plain(name)
    if type(name) ~= "string" then return nil end
    return nameToTrack[name:lower()]
end

local learnedDur = {}

local function scanUnitForMatchingAuras(unit, foundMap, anySoFar)
    if not UnitExists or not UnitExists(unit) then return anySoFar end
    local db = DevilAuraDB
    local any = anySoFar
    local now = GetTime()

    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        for i = 1, 40 do
            local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HELPFUL")
            if not ok or type(aura) ~= "table" then break end

            local aName = plain(aura.name)
            local tr = findTrackedByName(aName)
            if not tr then
                local spName = resolveSpellName(aura.spellId)
                tr = findTrackedByName(spName)
            end

            if tr and db.enabled[tr.id] then
                local cfg = DA:GetAuraCfg(tr.id)
                if cfg.unit == unit then
                    local src = plain(aura.sourceUnit)
                    local fromPlayer = plain(aura.isFromPlayerOrPlayerPet)
                    local isMine = (src == "player") or (fromPlayer == true)
                    if not cfg.mineOnly or isMine or src == nil then
                        local dur = plain(aura.duration)
                        local exp = plain(aura.expirationTime)
                        if dur and exp and dur > 0 and exp > now then
                            local c = activeCache[tr.id]
                            if not foundMap[tr.id] or exp > c.expirationTime then
                                c.active = true
                                c.icon = plain(aura.icon) or c.icon or tr.fallbackIcon
                                c.duration = dur
                                c.expirationTime = exp
                                learnedDur[tr.id] = dur
                                foundMap[tr.id] = true
                                any = true
                            end
                        end
                    end
                end
            end
        end
    elseif UnitBuff then
        for i = 1, 40 do
            local ok, name, icon, _, _, dur, exp, source = pcall(UnitBuff, unit, i)
            if not ok then break end
            name = plain(name)
            if not name then break end
            local tr = findTrackedByName(name)
            if tr and db.enabled[tr.id] then
                local cfg = DA:GetAuraCfg(tr.id)
                source = plain(source)
                if cfg.unit == unit and (not cfg.mineOnly or source == "player" or source == nil) then
                    dur = plain(dur)
                    exp = plain(exp)
                    if dur and exp and dur > 0 and exp > now then
                        local c = activeCache[tr.id]
                        if not foundMap[tr.id] or exp > c.expirationTime then
                            c.active = true
                            c.icon = plain(icon) or c.icon or tr.fallbackIcon
                            c.duration = dur
                            c.expirationTime = exp
                            learnedDur[tr.id] = dur
                            foundMap[tr.id] = true
                            any = true
                        end
                    end
                end
            end
        end
    end

    return any
end

local foundScratch = {}

local function refreshAuraCache()
    local hidden = aurasHidden()
    local now = GetTime()

    for k in pairs(foundScratch) do
        foundScratch[k] = nil
    end

    local any = false
    any = scanUnitForMatchingAuras("player", foundScratch, any)
    any = scanUnitForMatchingAuras("target", foundScratch, any)
    any = scanUnitForMatchingAuras("focus", foundScratch, any)

    for id, c in pairs(activeCache) do
        if not foundScratch[id] then
            if hidden and c.active and c.expirationTime > now then
                -- Em combate no Forever as auras ficam secretas; mantem o timer em memoria
                -- ate expirar ou sair de combate (onde sera re-sincronizado de verdade).
                any = true
            else
                c.active = false
                c.expirationTime = 0
                c.duration = 0
            end
        end
    end

    hasAnyActive = any
    DA:EnsureUpdaterRunning()
end

local pendingCastTarget = {}

local function shortUnitName(name)
    name = plain(name)
    if type(name) ~= "string" then return nil end
    local stripped = name:match("^([^%-]+)") or name
    return stripped:lower()
end

local function castMatchesConfiguredUnit(sentTarget, cfgUnit)
    if sentTarget ~= nil then
        local targetKey = shortUnitName(sentTarget)
        if cfgUnit == "player" then
            if targetKey == "" then return true end
            local myName = shortUnitName(UnitName and UnitName("player"))
            return myName ~= nil and targetKey == myName
        else
            if not UnitExists or not UnitExists(cfgUnit) then return false end
            local uName = shortUnitName(UnitName and UnitName(cfgUnit))
            return uName ~= nil and targetKey == uName
        end
    end

    -- Fallback se o cliente ocultar o nome do alvo no UNIT_SPELLCAST_SENT
    if cfgUnit == "player" then
        if UnitExists and UnitExists("target")
            and UnitIsUnit and not UnitIsUnit("target", "player")
            and UnitIsFriend and UnitIsFriend("player", "target") then
            return false
        end
        return true
    end
    return UnitExists and UnitExists(cfgUnit)
end

local function onPlayerSpellCast(spellID, castGUID)
    local guid = plain(castGUID)
    local sentTarget = guid and pendingCastTarget[guid] or nil
    if guid then pendingCastTarget[guid] = nil end

    if not DevilAuraDB then return end
    local name = resolveSpellName(spellID)
    local tr = findTrackedByName(name)
    if not tr or not DevilAuraDB.enabled[tr.id] then return end

    -- Só cria/renova o timer por cast quando as auras estao ocultas (em combate).
    -- Fora de combate o UNIT_AURA traz o tempo exato do servidor.
    if not aurasHidden() then return end

    local cfg = DA:GetAuraCfg(tr.id)
    local targetUnit = cfg.unit or "player"
    if not castMatchesConfiguredUnit(sentTarget, targetUnit) then
        return
    end

    local dur = learnedDur[tr.id] or tr.fakeDur or 12
    local c = activeCache[tr.id]
    if not c then
        c = { active = false, icon = tr.fallbackIcon, duration = 0, expirationTime = 0 }
        activeCache[tr.id] = c
    end
    c.active = true
    c.icon = c.icon or tr.fallbackIcon
    c.duration = dur
    c.expirationTime = GetTime() + dur
    hasAnyActive = true
    DA:EnsureUpdaterRunning()
end

local function applyBarColor(w, d, r, g, b, glowA, cfg)
    local lr, lg, lb = lightColor(r, g, b, 0.72)
    if d.kind == "aura" then
        w.auraTex:SetVertexColor(r, g, b, 0.95)
        w.auraCore:SetVertexColor(lr, lg, lb, 0.95)
    else
        local tex = w.bar:GetStatusBarTexture()
        local graded = false
        local useGrad
        if cfg and cfg.gradient ~= nil then
            useGrad = cfg.gradient
        else
            useGrad = (DevilAuraDB.gradient ~= false)
        end
        local useRev
        if cfg and cfg.reverse ~= nil then
            useRev = cfg.reverse
        else
            useRev = (DevilAuraDB.reverse == true)
        end
        if useGrad and CreateColor and tex and tex.SetGradient then
            local from, to = CreateColor(lr, lg, lb, 1), CreateColor(r, g, b, 1)
            if useRev then from, to = to, from end
            graded = pcall(tex.SetGradient, tex, d.vertical and "VERTICAL" or "HORIZONTAL", from, to)
        end
        if not graded and tex then
            tex:SetVertexColor(r, g, b)
        end
    end
    w.track:SetVertexColor(r * 0.55, g * 0.55, b * 0.55)
    w.glow:SetVertexColor(r, g, b)
    w.glow:SetAlpha(math.min(1, glowA * 1.9))
    w.timer:SetTextColor(lightColor(r, g, b, 0.75))
end

function DA:ApplyLayout()
    local db = DevilAuraDB
    local spacing = db.spacing or 128

    ensureWidgets()

    for i = 1, #DA.trackedList do
        local tr = DA.trackedList[i]
        local w = widgets[tr.id]
        local holder = w.holder
        local cfg = self:GetAuraCfg(tr.id)
        local style = cfg.style or "sidebars"
        local d = SKINS[style] or SKINS.sidebars
        local cr, cg, cb = self:GetAuraColor(tr)

        holder:SetScale(cfg.scale or 1.0)
        holder:SetAlpha(cfg.alpha or 0.94)
        holder:SetSize(d.w, d.h)
        holder:ClearAllPoints()

        local saved = db.positions[tr.id]
        local x, y
        if saved and saved.x and saved.y then
            x, y = saved.x, saved.y
        else
            x, y = getDefaultPos(i, style, spacing)
        end
        holder:SetPoint("CENTER", UIParent, "CENTER", x, y)

        local useMirror = cfg.autoMirror and (x < 0) and d.mirror ~= nil
        local art = useMirror and d.mirror or d.fill

        w.track:SetTexture(art)
        w.track:SetAlpha(d.track)
        w.back:SetShown(d.back and true or false)
        w.glow:SetSize(d.w * d.glowMulW, d.h * d.glowMulH)
        w.glow:SetShown(cfg.showGlow)

        if d.kind == "aura" then
            w.bar:Hide()
            w.track:SetShown(false)
            w.auraTex:SetTexture(art)
            w.auraTex:Show()
            w.auraCore:SetTexture(art)
            w.auraCore:SetSize(d.w * 0.78, d.h * 0.78)
            w.auraCore:Show()
            if not w.pulseAG:IsPlaying() then w.pulseAG:Play() end
            if cfg.showGlow then
                if not w.glowAG:IsPlaying() then w.glowAG:Play() end
            else
                w.glowAG:Stop()
            end
            if d.spin then
                if not w.spinAG:IsPlaying() then w.spinAG:Play() end
            else
                w.spinAG:Stop()
                w.auraTex:SetRotation(0)
            end
        else
            w.auraTex:Hide()
            w.auraCore:Hide()
            w.spinAG:Stop()
            w.pulseAG:Stop()
            if cfg.showGlow then
                if not w.glowAG:IsPlaying() then w.glowAG:Play() end
            else
                w.glowAG:Stop()
            end
            w.track:SetShown(true)
            w.bar:SetOrientation(d.vertical and "VERTICAL" or "HORIZONTAL")
            w.bar:SetStatusBarTexture(art)
            w.bar:SetStatusBarColor(1, 1, 1, 1)
            pcall(w.bar.SetReverseFill, w.bar, cfg.reverse)
            w.bar:Show()
        end

        applyBarColor(w, d, cr, cg, cb, d.glowA, cfg)
        w.lastWarn = false
        w.colorDirty = false

        w.icon:SetShown(cfg.showIcon)
        w.icon:ClearAllPoints()
        if style == "bar" then
            w.icon:SetSize(22, 22)
            w.icon:SetPoint("RIGHT", holder, "LEFT", -6, 0)
        elseif d.kind == "aura" then
            w.icon:SetSize(30, 30)
            w.icon:SetPoint("CENTER", holder, "CENTER", 0, 0)
        else
            w.icon:SetSize(26, 26)
            w.icon:SetPoint("BOTTOM", holder, "TOP", 0, 4)
        end

        w.timer:SetFont(fontFile(), d.tsize, "OUTLINE")
        w.timer:ClearAllPoints()
        if d.text == "below" then
            w.timer:SetPoint("TOP", holder, "BOTTOM", 0, -5)
        else
            w.timer:SetPoint("CENTER", holder, "CENTER", 0, 0)
        end
        w.timer:SetShown(cfg.showText)

        w.dragTag:SetTextColor(cr, cg, cb, 1)
        w.dragTag:ClearAllPoints()
        if cfg.showIcon and style ~= "bar" and d.kind ~= "aura" then
            w.dragTag:SetPoint("BOTTOM", w.icon, "TOP", 0, 3)
        else
            w.dragTag:SetPoint("BOTTOM", holder, "TOP", 0, 4)
        end

        if DA.unlocked and db.enabled[tr.id] then
            holder:EnableMouse(true)
            holder:SetBackdropColor(0.08, 0.22, 0.14, 0.25)
            holder:SetBackdropBorderColor(0.72, 0.50, 1.0, 0.85)
            w.dragTag:Show()
        else
            holder:EnableMouse(false)
            holder:SetBackdropColor(0, 0, 0, 0)
            holder:SetBackdropBorderColor(0, 0, 0, 0)
            w.dragTag:Hide()
        end
    end

    self:EnsureUpdaterRunning()
end

local function updateVisuals()
    local db = DevilAuraDB
    local now = GetTime()
    local inTest = DA.unlocked or DA.configOpen or (now < DA.testUntil)
    local pulse = 0.55 + 0.45 * math.sin(now * 9.0)
    local stillActive = false

    for i = 1, #DA.trackedList do
        local tr = DA.trackedList[i]
        local w = widgets[tr.id]
        if w then
            if not db.enabled[tr.id] then
                w.holder:Hide()
            else
                local cfg = DA:GetAuraCfg(tr.id)
                local d = SKINS[cfg.style or "sidebars"] or SKINS.sidebars
                local warnAt = cfg.warnAt or 3.0
                local c = activeCache[tr.id]
                local isReal = c and c.active and c.expirationTime > now
                local dur, exp, icon

                if isReal then
                    dur = c.duration
                    exp = c.expirationTime
                    icon = c.icon
                    stillActive = true
                elseif inTest and (not DA.testOnlyId or DA.testOnlyId == tr.id) then
                    dur = tr.fakeDur or 15
                    if DA.unlocked or DA.configOpen then
                        local cycle = (now * 0.85 + i * 2.4) % dur
                        exp = now + (dur - cycle)
                    else
                        local rem = DA.testUntil - now
                        if rem > dur then rem = dur end
                        exp = now + math.max(0.05, rem)
                    end
                    icon = tr.fallbackIcon
                    stillActive = true
                end

                if exp and exp > now then
                    local rem = exp - now
                    dur = math.max(dur or 1, 0.1)
                    local pct = rem / dur
                    if pct > 1 then pct = 1 elseif pct < 0 then pct = 0 end

                    if w.lastIcon ~= icon then
                        w.lastIcon = icon
                        w.icon:SetTexture(icon)
                    end

                    if d.kind == "aura" then
                        w.auraTex:SetAlpha(0.45 + 0.55 * pct)
                    else
                        w.bar:SetValue(pct)
                    end

                    local warn = rem <= warnAt
                    if warn then
                        local wr, wg, wb = 1.0, 0.32 + (pulse * 0.35), 0.18
                        if d.kind == "aura" then
                            w.auraTex:SetVertexColor(wr, wg, wb, 0.65 + 0.35 * pulse)
                            w.auraCore:SetVertexColor(1, 0.85, 0.72, 0.85 + 0.15 * pulse)
                        else
                            local tex = w.bar:GetStatusBarTexture()
                            if tex then tex:SetVertexColor(wr, wg, wb) end
                        end
                        w.track:SetVertexColor(wr * 0.5, wg * 0.5, wb * 0.5)
                        w.glow:SetVertexColor(wr, wg, wb)
                        w.glow:SetAlpha(d.glowA + 0.25 * pulse)
                        w.timer:SetTextColor(1, 0.72, 0.6)
                        w.lastWarn = true
                        w.colorDirty = true
                    elseif w.lastWarn or w.colorDirty then
                        local cr, cg, cb = DA:GetAuraColor(tr)
                        applyBarColor(w, d, cr, cg, cb, d.glowA, cfg)
                        w.lastWarn = false
                        w.colorDirty = false
                    end

                    local timerText = (rem >= 10) and string.format("%d", math.ceil(rem)) or string.format("%.1f", rem)
                    if w.lastTimerText ~= timerText then
                        w.lastTimerText = timerText
                        w.timer:SetText(timerText)
                    end

                    w.holder:Show()
                else
                    w.lastTimerText = nil
                    w.holder:Hide()
                end
            end
        end
    end

    if not stillActive then
        hasAnyActive = false
        updaterFrame:SetScript("OnUpdate", nil)
    end
end

local elapsedSum = 0
local function onUpdateTick(_, elapsed)
    elapsedSum = elapsedSum + elapsed
    if elapsedSum >= 0.04 then
        elapsedSum = 0
        updateVisuals()
    end
end

function DA:EnsureUpdaterRunning()
    if not updaterFrame then return end
    local needRun = hasAnyActive or DA.unlocked or DA.configOpen or (GetTime() < DA.testUntil)
    if needRun then
        if not updaterFrame:GetScript("OnUpdate") then
            elapsedSum = 0.04
            updaterFrame:SetScript("OnUpdate", onUpdateTick)
        end
    else
        updaterFrame:SetScript("OnUpdate", nil)
        -- FIX: limpa imediatamente qualquer aura de preview presa na tela ao fechar/parar!
        for i = 1, #DA.trackedList do
            local w = widgets[DA.trackedList[i].id]
            if w then
                w.lastTimerText = nil
                w.holder:Hide()
            end
        end
    end
end

function DA:AddCustomSpell(nameText)
    local name = trim(nameText)
    if name == "" then return false, "Digite o nome exato do buff." end

    for i = 1, #self.trackedList do
        if self.trackedList[i].label:lower() == name:lower() then
            return false, "Essa habilidade ja esta na lista."
        end
    end

    local icon
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, name)
        if ok and info and info.iconID then
            icon = info.iconID
        end
    elseif GetSpellInfo then
        local _, _, tex = GetSpellInfo(name)
        icon = tex
    end

    local idx = (#DevilAuraDB.customSpells % #DA.COLOR_PRESETS) + 1
    local id = "custom_" .. time() .. "_" .. (#DevilAuraDB.customSpells + 1)
    table.insert(DevilAuraDB.customSpells, {
        id = id,
        label = name,
        icon = icon or 134400,
        color = { DA.COLOR_PRESETS[idx][1], DA.COLOR_PRESETS[idx][2], DA.COLOR_PRESETS[idx][3] },
        fakeDur = 15,
    })
    DevilAuraDB.enabled[id] = true

    rebuildTrackedIndex()
    self:RefreshAll()
    return true, name
end

function DA:RemoveCustomSpell(id)
    for i = 1, #DevilAuraDB.customSpells do
        if DevilAuraDB.customSpells[i].id == id then
            table.remove(DevilAuraDB.customSpells, i)
            break
        end
    end
    DevilAuraDB.enabled[id] = nil
    DevilAuraDB.positions[id] = nil
    DevilAuraDB.colors[id] = nil
    DevilAuraDB.auraCfg[id] = nil
    cfgCache[id] = nil
    if widgets[id] then
        widgets[id].holder:Hide()
    end
    rebuildTrackedIndex()
    self:RefreshAll()
end

function DA:ResetAllPositions()
    DevilAuraDB.positions = {}
    DevilAuraDB.scale = DEFAULTS.scale
    DevilAuraDB.alpha = DEFAULTS.alpha
    DevilAuraDB.spacing = DEFAULTS.spacing
    cfgCache = {}
    self:ApplyLayout()
end

function DA:RefreshAll()
    rebuildTrackedIndex()
    refreshAuraCache()
    self:ApplyLayout()
    updateVisuals()
    self:EnsureUpdaterRunning()
end

local function initAddon()
    if type(_G.DevilAuraDB) ~= "table" then
        _G.DevilAuraDB = {}
    end
    mergeDefaults(_G.DevilAuraDB, DEFAULTS)

    updaterFrame = CreateFrame("Frame")

    rebuildTrackedIndex()
    DA:ApplyLayout()

    local auraEvt = CreateFrame("Frame")
    if auraEvt.RegisterUnitEvent then
        auraEvt:RegisterUnitEvent("UNIT_AURA", "player", "target", "focus")
        auraEvt:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
        auraEvt:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
        auraEvt:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
        auraEvt:RegisterUnitEvent("UNIT_SPELLCAST_INTERRUPTED", "player")
    else
        auraEvt:RegisterEvent("UNIT_AURA")
        auraEvt:RegisterEvent("UNIT_SPELLCAST_SENT")
        auraEvt:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
        auraEvt:RegisterEvent("UNIT_SPELLCAST_FAILED")
        auraEvt:RegisterEvent("UNIT_SPELLCAST_INTERRUPTED")
    end
    auraEvt:RegisterEvent("PLAYER_TARGET_CHANGED")
    auraEvt:RegisterEvent("PLAYER_FOCUS_CHANGED")
    auraEvt:RegisterEvent("PLAYER_ENTERING_WORLD")
    auraEvt:RegisterEvent("PLAYER_REGEN_DISABLED")
    auraEvt:RegisterEvent("PLAYER_REGEN_ENABLED")
    auraEvt:SetScript("OnEvent", function(_, event, arg1, arg2, arg3)
        if event == "UNIT_SPELLCAST_SENT" then
            if arg1 == "player" then
                local guid = plain(arg3)
                local target = plain(arg2)
                if guid and type(target) == "string" then
                    pendingCastTarget[guid] = target
                end
            end
            return
        elseif event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED" then
            if arg1 == "player" then
                local guid = plain(arg2)
                if guid then pendingCastTarget[guid] = nil end
            end
            return
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            if arg1 == "player" then
                onPlayerSpellCast(arg3, arg2)
                updateVisuals()
            end
            return
        end
        if event == "UNIT_AURA" and arg1 and arg1 ~= "player" and arg1 ~= "target" and arg1 ~= "focus" then return end
        refreshAuraCache()
        updateVisuals()
    end)

    refreshAuraCache()

    if DA.InitConfigUI then
        DA:InitConfigUI()
    end

    DA:Print("v" .. DA.VERSION .. " (MageProcs completo) carregado! Digite |cFFB880FF/da|r para abrir.")
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        initAddon()
    end
end)

SLASH_DEVILAURA1 = "/da"
SLASH_DEVILAURA2 = "/devilaura"
SlashCmdList["DEVILAURA"] = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(%S*)")
    if cmd == "unlock" then
        DA.unlocked = true
        DA:ApplyLayout()
        if DA.RefreshConfigUI then DA:RefreshConfigUI() end
        DA:Print("Auras |cFF4ADE80DESTRAVADAS|r! Arraste cada uma individualmente.")
    elseif cmd == "lock" then
        DA.unlocked = false
        DA:ApplyLayout()
        if DA.RefreshConfigUI then DA:RefreshConfigUI() end
        DA:Print("Posicoes |cFFF59E0BTRAVADAS|r e salvas.")
    elseif cmd == "test" then
        DA.testUntil = GetTime() + 12
        DA:EnsureUpdaterRunning()
        DA:Print("Preview 12s!")
    elseif cmd == "reset" then
        DA:ResetAllPositions()
        if DA.RefreshConfigUI then DA:RefreshConfigUI() end
        DA:Print("Posicoes resetadas.")
    else
        if DA.ToggleConfigUI then
            DA:ToggleConfigUI()
        end
    end
end
