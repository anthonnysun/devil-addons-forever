local ADDON_NAME, DA = ...
DA = DA or {}
_G.DevilAura = DA

DA.VERSION = "1.1.0"
DA.MEDIA = "Interface\\AddOns\\" .. (ADDON_NAME or "DevilAura") .. "\\Media\\Textures\\"
DA.unlocked = false
DA.testUntil = 0
DA.configOpen = false

-- Nunca usar "TRILINEAR" no cliente Forever (evita crash do cliente)
local TEX = DA.MEDIA

local DEFAULTS = {
    style = "arc",       -- "arc" | "ice" | "crystal" | "shield" | "bar"
    scale = 1.0,
    alpha = 0.94,
    warnAt = 3.0,
    spacing = 128,
    showGlow = true,
    showIcon = true,
    showText = true,
    gradient = true,
    reverse = false,
    autoMirror = true,   -- espelha automaticamente esquerda/direita nos arcos
    enabled = {
        rejuv = true,
        regrowth = true,
        thorns = false,
        barkskin = false,
    },
    colors = {},
    positions = {},
    auraCfg = {},        -- [id] = overrides opcionais por aura (skin, scale, alpha, etc.)
    customSpells = {},
}

-- Skins exatas do MageProcs Barrier.lua (adaptadas para qualquer classe/buff)
DA.STYLE_DEFS = {
    { id = "arc",     label = "Arco Curvo" },
    { id = "ice",     label = "Arco Gelo" },
    { id = "crystal", label = "Arco Cristal" },
    { id = "shield",  label = "Escudo Emblema" },
    { id = "bar",     label = "Barra Fina" },
}

local SKINS = {
    arc     = { w = 60,  h = 128, fill = TEX .. "shieldarc",     mirror = TEX .. "shieldarcl",     vertical = true,  text = "below",  tsize = 15, track = 0.35, glowMulW = 2.4, glowMulH = 1.5, glowA = 0.16 },
    ice     = { w = 60,  h = 128, fill = TEX .. "shieldice",     mirror = TEX .. "shieldicel",     vertical = true,  text = "below",  tsize = 15, track = 0.32, glowMulW = 2.4, glowMulH = 1.5, glowA = 0.28 },
    crystal = { w = 72,  h = 152, fill = TEX .. "shieldcrystal", mirror = TEX .. "shieldcrystall", vertical = true,  text = "below",  tsize = 16, track = 0.30, glowMulW = 2.5, glowMulH = 1.5, glowA = 0.28 },
    shield  = { w = 56,  h = 56,  fill = TEX .. "shield",        mirror = nil,                     vertical = true,  text = "center", tsize = 15, track = 0.35, glowMulW = 2.1, glowMulH = 2.1, glowA = 0.22 },
    bar     = { w = 156, h = 18,  fill = TEX .. "bar",           mirror = nil,                     vertical = false, text = "center", tsize = 12, track = 0.30, back = true, glowMulW = 1.35, glowMulH = 2.5, glowA = 0.18 },
}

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
        names = { ["Rejuvenation"] = true, ["Rejuvenescimento"] = true },
        fallbackIcon = 136081,
        color = { 0.29, 0.87, 0.50 },
        fakeDur = 12,
        builtin = true,
    },
    {
        id = "regrowth",
        label = "Regrowth",
        names = { ["Regrowth"] = true, ["Recrescimento"] = true },
        fallbackIcon = 136085,
        color = { 0.95, 0.83, 0.48 },
        fakeDur = 21,
        builtin = true,
    },
    {
        id = "thorns",
        label = "Thorns",
        names = { ["Thorns"] = true, ["Espinhos"] = true },
        fallbackIcon = 136104,
        color = { 0.96, 0.62, 0.22 },
        fakeDur = 30,
        builtin = true,
    },
    {
        id = "barkskin",
        label = "Barkskin",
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

local function fontFile()
    if GameFontNormal and GameFontNormal.GetFont then
        local file = GameFontNormal:GetFont()
        if type(file) == "string" then return file end
    end
    return "Fonts\\FRIZQT__.TTF"
end

local function trim(s)
    if not s then return "" end
    return (tostring(s):match("^%s*(.-)%s*$"))
end

function DA:Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cFF4ADE80[DevilAura]|r " .. tostring(msg))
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

function DA:GetAuraCfg(id)
    local db = DevilAuraDB
    local ov = db and db.auraCfg and db.auraCfg[id]
    return {
        style      = (ov and ov.style)      or (db and db.style)      or "arc",
        scale      = (ov and ov.scale)      or (db and db.scale)      or 1.0,
        alpha      = (ov and ov.alpha)      or (db and db.alpha)      or 0.94,
        warnAt     = (ov and ov.warnAt)     or (db and db.warnAt)     or 3.0,
        showGlow   = (ov and ov.showGlow   ~= nil) and ov.showGlow   or (db and db.showGlow   ~= false),
        showIcon   = (ov and ov.showIcon   ~= nil) and ov.showIcon   or (db and db.showIcon   ~= false),
        showText   = (ov and ov.showText   ~= nil) and ov.showText   or (db and db.showText   ~= false),
        gradient   = (ov and ov.gradient   ~= nil) and ov.gradient   or (db and db.gradient   ~= false),
        reverse    = (ov and ov.reverse    ~= nil) and ov.reverse    or (db and db.reverse    == true),
        autoMirror = (ov and ov.autoMirror ~= nil) and ov.autoMirror or (db and db.autoMirror ~= false),
    }
end

function DA:SetAuraField(id, key, val)
    DevilAuraDB.auraCfg = DevilAuraDB.auraCfg or {}
    DevilAuraDB.auraCfg[id] = DevilAuraDB.auraCfg[id] or {}
    DevilAuraDB.auraCfg[id][key] = val
    self:ApplyLayout()
end

function DA:ApplyAuraCfgToAll(srcId)
    local cfg = self:GetAuraCfg(srcId)
    DevilAuraDB.style      = cfg.style
    DevilAuraDB.scale      = cfg.scale
    DevilAuraDB.alpha      = cfg.alpha
    DevilAuraDB.warnAt     = cfg.warnAt
    DevilAuraDB.showGlow   = cfg.showGlow
    DevilAuraDB.showIcon   = cfg.showIcon
    DevilAuraDB.showText   = cfg.showText
    DevilAuraDB.gradient   = cfg.gradient
    DevilAuraDB.reverse    = cfg.reverse
    DevilAuraDB.autoMirror = cfg.autoMirror
    DevilAuraDB.auraCfg    = {}
    self:ApplyLayout()
    self:Print("Estilo aplicado em |cFF4ADE80todas as auras|r!")
end

DA.SKINS = SKINS
DA.FontFile = fontFile
DA.LightColor = lightColor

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

-- Conversao exata com effectiveScale: nunca pula ao travar/destravar!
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

-- Constroi um widget fiel ao Barrier.lua do MageProcs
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

    -- Glow atras da textura (ADD)
    local glow = holder:CreateTexture(nil, "BACKGROUND")
    glow:SetTexture(TEX .. "glow")
    glow:SetBlendMode("ADD")
    glow:SetPoint("CENTER", holder, "CENTER", 0, 0)

    -- Fundo escuro apenas no estilo "bar"
    local back = holder:CreateTexture(nil, "BACKGROUND")
    back:SetColorTexture(0, 0, 0, 0.62)
    back:SetPoint("TOPLEFT", holder, "TOPLEFT", -1, 1)
    back:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 1, -1)
    back:Hide()

    -- Trilha esmaecida da parte ja consumida
    local track = holder:CreateTexture(nil, "BORDER")
    track:SetAllPoints(holder)

    -- StatusBar com a arte curva/emblema/barra real do MageProcs
    local bar = CreateFrame("StatusBar", nil, holder)
    bar:SetAllPoints(holder)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(1)

    -- Layer superior para texto e icone
    local top = CreateFrame("Frame", nil, holder)
    top:SetAllPoints(holder)
    top:SetFrameLevel(bar:GetFrameLevel() + 3)

    -- Icone circular com mascara do MageProcs (ou fallback quadrado limpo)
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

    -- Tempo restante (OUTLINE nitido, estilo MageProcs)
    local timer = top:CreateFontString(nil, "OVERLAY")
    timer:SetFont(fontFile(), 15, "OUTLINE")
    timer:SetShadowOffset(1, -1)
    timer:SetShadowColor(0, 0, 0, 0.85)
    timer:SetText("0.0")

    -- Tag visivel somente quando destravado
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

local function refreshAuraCache()
    local db = DevilAuraDB
    for _, c in pairs(activeCache) do
        c.active = false
        c.expirationTime = 0
        c.duration = 0
    end

    local any = false
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        for i = 1, 40 do
            local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
            if not ok or not aura then break end
            local tr = aura.name and nameToTrack[aura.name:lower()]
            if tr and db.enabled[tr.id] then
                local dur = aura.duration or 0
                local exp = aura.expirationTime or 0
                if dur > 0 and exp > 0 then
                    local c = activeCache[tr.id]
                    if not c.active or exp > c.expirationTime then
                        c.active = true
                        c.icon = aura.icon or tr.fallbackIcon
                        c.duration = dur
                        c.expirationTime = exp
                        any = true
                    end
                end
            end
        end
    elseif UnitBuff then
        for i = 1, 40 do
            local name, icon, _, _, dur, exp = UnitBuff("player", i)
            if not name then break end
            local tr = nameToTrack[name:lower()]
            if tr and db.enabled[tr.id] and dur and dur > 0 and exp and exp > 0 then
                local c = activeCache[tr.id]
                if not c.active or exp > c.expirationTime then
                    c.active = true
                    c.icon = icon or tr.fallbackIcon
                    c.duration = dur
                    c.expirationTime = exp
                    any = true
                end
            end
        end
    end

    hasAnyActive = any
    DA:EnsureUpdaterRunning()
end

local function applyBarColor(w, d, r, g, b, glowA, cfg)
    local lr, lg, lb = lightColor(r, g, b, 0.6)
    local tex = w.bar:GetStatusBarTexture()
    local graded = false
    local useGrad = cfg and cfg.gradient or (DevilAuraDB.gradient ~= false)
    local useRev = cfg and cfg.reverse or (DevilAuraDB.reverse == true)
    if useGrad and CreateColor and tex and tex.SetGradient then
        local from, to = CreateColor(lr, lg, lb, 1), CreateColor(r, g, b, 1)
        if useRev then from, to = to, from end
        graded = pcall(tex.SetGradient, tex, d.vertical and "VERTICAL" or "HORIZONTAL", from, to)
    end
    if not graded and tex then
        tex:SetVertexColor(r, g, b)
    end
    w.track:SetVertexColor(r * 0.55, g * 0.55, b * 0.55)
    w.glow:SetVertexColor(r, g, b)
    w.glow:SetAlpha(glowA)
    w.timer:SetTextColor(lightColor(r, g, b, 0.72))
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
        local style = cfg.style or "arc"
        local d = SKINS[style] or SKINS.arc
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

        -- Espelhamento automatico esquerda/direita (como os arcos do MageProcs!)
        local useMirror = cfg.autoMirror and (x < 0) and d.mirror ~= nil
        local art = useMirror and d.mirror or d.fill

        w.track:SetTexture(art)
        w.track:SetAlpha(d.track)
        w.back:SetShown(d.back and true or false)
        w.glow:SetSize(d.w * d.glowMulW, d.h * d.glowMulH)
        w.glow:SetShown(cfg.showGlow)

        w.bar:SetOrientation(d.vertical and "VERTICAL" or "HORIZONTAL")
        w.bar:SetStatusBarTexture(art)
        w.bar:SetStatusBarColor(1, 1, 1, 1)
        pcall(w.bar.SetReverseFill, w.bar, cfg.reverse)

        applyBarColor(w, d, cr, cg, cb, d.glowA, cfg)
        w.lastWarn = false
        w.colorDirty = false

        w.icon:SetShown(cfg.showIcon)
        w.icon:ClearAllPoints()
        if style == "bar" then
            w.icon:SetSize(22, 22)
            w.icon:SetPoint("RIGHT", holder, "LEFT", -6, 0)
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
        if cfg.showIcon and style ~= "bar" then
            w.dragTag:SetPoint("BOTTOM", w.icon, "TOP", 0, 3)
        else
            w.dragTag:SetPoint("BOTTOM", holder, "TOP", 0, 4)
        end

        if DA.unlocked and db.enabled[tr.id] then
            holder:EnableMouse(true)
            holder:SetBackdropColor(0.08, 0.22, 0.14, 0.25)
            holder:SetBackdropBorderColor(0.29, 0.87, 0.50, 0.85)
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
                local d = SKINS[cfg.style or "arc"] or SKINS.arc
                local warnAt = cfg.warnAt or 3.0
                local c = activeCache[tr.id]
                local isReal = c and c.active and c.expirationTime > now
                local dur, exp, icon

                if isReal then
                    dur = c.duration
                    exp = c.expirationTime
                    icon = c.icon
                    stillActive = true
                elseif inTest then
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

                    w.bar:SetValue(pct)

                    local warn = rem <= warnAt
                    if warn then
                        -- Durante pulso de alerta: usa SetVertexColor/SetAlpha direto (ZERO CreateColor/pcall no loop!)
                        local wr, wg, wb = 1.0, 0.32 + (pulse * 0.35), 0.18
                        local tex = w.bar:GetStatusBarTexture()
                        if tex then tex:SetVertexColor(wr, wg, wb) end
                        w.track:SetVertexColor(wr * 0.5, wg * 0.5, wb * 0.5)
                        w.glow:SetVertexColor(wr, wg, wb)
                        w.glow:SetAlpha(d.glowA + 0.25 * pulse)
                        w.timer:SetTextColor(1, 0.72, 0.6)
                        w.lastWarn = true
                        w.colorDirty = true
                    elseif w.lastWarn or w.colorDirty then
                        -- Restaura gradiente/cor normal apenas UMA vez ao sair do alerta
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
    if elapsedSum >= 0.04 then -- 25 FPS suave e ultra leve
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
        auraEvt:RegisterUnitEvent("UNIT_AURA", "player")
    else
        auraEvt:RegisterEvent("UNIT_AURA")
    end
    auraEvt:RegisterEvent("PLAYER_ENTERING_WORLD")
    auraEvt:SetScript("OnEvent", function(_, event, unit)
        if event == "UNIT_AURA" and unit and unit ~= "player" then return end
        refreshAuraCache()
        updateVisuals()
    end)

    refreshAuraCache()

    if DA.InitConfigUI then
        DA:InitConfigUI()
    end

    DA:Print("v" .. DA.VERSION .. " (layout MageProcs) carregado! Digite |cFF67E8F9/da|r para configurar.")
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
