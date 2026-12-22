-- DevilAura: Options window modeled after MageProcs/Options.lua
--   +-------------+--------------------------------------------------+
--   | Geral       | Header: icon, name, ON/OFF     | Live Preview    |
--   | Auras       +--------------------------------------------------+
--   |  (lista)    | Tabs: Estilo | Aparencia | Posicao               |
--   | + Nova Aura | Pagina da aba selecionada                        |
--   +-------------+--------------------------------------------------+
local _, DA = ...

local WIN_W, WIN_H = 780, 560
local SIDE_W, HEAD_H, TAB_H = 186, 152, 26
local ROW_H, LABEL_X, CX, CW = 30, 14, 210, 210

-- Paleta exata do MageProcs
local ACCENT = { 0.72, 0.50, 1.00, 1.00 }
local BG_MAIN = { 0.06, 0.06, 0.09, 0.97 }
local BG_SIDE = { 0.04, 0.04, 0.07, 0.98 }
local BG_HEAD = { 0.07, 0.07, 0.11, 0.98 }
local BG_ROW  = { 0.11, 0.10, 0.16, 0.92 }
local BG_SEL  = { 0.22, 0.14, 0.34, 0.96 }
local BORDER  = { 0.22, 0.20, 0.30, 1.00 }
local BAD     = { 0.96, 0.30, 0.38, 1.00 }
local GOOD    = { 0.29, 0.87, 0.50, 1.00 }
local TXT     = { 0.95, 0.96, 0.99, 1.00 }
local MUTED   = { 0.65, 0.66, 0.76, 1.00 }

local function makeSection(parent, text, curY)
    curY = curY - 10
    local bar = parent:CreateTexture(nil, "ARTWORK")
    bar:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
    bar:SetSize(3, 14)
    bar:SetPoint("TOPLEFT", parent, "TOPLEFT", LABEL_X, curY - 1)

    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetPoint("LEFT", bar, "RIGHT", 7, 0)
    fs:SetText(text)
    fs:SetTextColor(unpack(TXT))

    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("LEFT", fs, "RIGHT", 10, 0)
    line:SetPoint("RIGHT", parent, "RIGHT", -14, 0)
    line:SetColorTexture(1, 1, 1, 0.10)

    return curY - 26
end

local function makeRow(parent, label, curY)
    local r = CreateFrame("Frame", nil, parent)
    r:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, curY)
    r:SetPoint("RIGHT", parent, "RIGHT", -14, 0)
    r:SetHeight(ROW_H)

    local fs = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetPoint("LEFT", r, "LEFT", LABEL_X + 10, 0)
    fs:SetPoint("RIGHT", r, "LEFT", CX - 10, 0)
    fs:SetJustifyH("LEFT")
    fs:SetText(label)
    fs:SetTextColor(unpack(TXT))
    r.label = fs

    return r, curY - ROW_H
end

local function makeCheck(parent, label, curY, onClick)
    local r, nextY = makeRow(parent, label, curY)
    local cb = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate")
    cb:SetSize(26, 26)
    cb:SetPoint("LEFT", r, "LEFT", CX, 0)
    cb:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
    return cb, nextY
end

local function makeBtn(parent, label, curY, text, onClick)
    local r, nextY = makeRow(parent, label, curY)
    local b = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
    b:SetSize(CW, 24)
    b:SetPoint("LEFT", r, "LEFT", CX, 0)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return b, nextY
end

local function makeSlider(parent, label, curY, minV, maxV, step, fmt, onChange)
    local r, nextY = makeRow(parent, label, curY)
    local s = CreateFrame("Slider", nil, r, "UISliderTemplateWithLabels")
    s:SetSize(156, 16)
    s:SetPoint("LEFT", r, "LEFT", CX, 0)
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    if type(s.Text) == "table" then s.Text:SetText("") end
    if type(s.Low) == "table" then s.Low:SetText(fmt:format(minV)) end
    if type(s.High) == "table" then s.High:SetText(fmt:format(maxV)) end

    local valFS = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    valFS:SetPoint("LEFT", s, "RIGHT", 10, 0)
    valFS:SetTextColor(unpack(ACCENT))

    s:SetScript("OnValueChanged", function(_, value, userInput)
        local snapped = math.floor(value / step + 0.5) * step
        valFS:SetText(fmt:format(snapped))
        if userInput then onChange(snapped) end
    end)

    return s, valFS, fmt, nextY
end

local function makeFlatBtn(parent, w, h, text, onClick)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w, h)
    DA:CreateBackdrop(b, BG_ROW, BORDER, 1)
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.label:SetPoint("CENTER")
    b.label:SetText(text or "")
    b:SetScript("OnClick", onClick)
    b.selected = false
    b:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(unpack(ACCENT)) end)
    b:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(unpack(self.selected and ACCENT or BORDER)) end)
    return b
end

local function setFlatActive(btn, active)
    btn.selected = active and true or false
    if btn.selected then
        DA:CreateBackdrop(btn, BG_SEL, ACCENT, 1)
        btn.label:SetTextColor(unpack(TXT))
    else
        DA:CreateBackdrop(btn, BG_ROW, BORDER, 1)
        btn.label:SetTextColor(unpack(MUTED))
    end
end

function DA:InitConfigUI()
    local f = CreateFrame("Frame", "DevilAuraOptionsFrame", UIParent, "BackdropTemplate")
    f:SetSize(WIN_W, WIN_H)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:Hide()
    DA:CreateBackdrop(f, BG_MAIN, BORDER, 1)
    if UISpecialFrames then table.insert(UISpecialFrames, "DevilAuraOptionsFrame") end

    f:SetScript("OnShow", function()
        DA.configOpen = true
        DA:EnsureUpdaterRunning()
        if DA.RefreshConfigUI then DA:RefreshConfigUI() end
    end)
    f:SetScript("OnHide", function()
        DA.configOpen = false
        DA:EnsureUpdaterRunning()
    end)

    -- Title Bar (arrastavel)
    local titleBar = CreateFrame("Frame", nil, f, "BackdropTemplate")
    titleBar:SetHeight(30)
    titleBar:SetPoint("TOPLEFT", 1, -1)
    titleBar:SetPoint("TOPRIGHT", -1, -1)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function() f:StartMoving() end)
    titleBar:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    DA:CreateBackdrop(titleBar, BG_SIDE, BORDER, 1)

    local tTitle = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tTitle:SetPoint("LEFT", 12, 0)
    tTitle:SetText("|cFFB880FFDevilAura|r  v" .. DA.VERSION .. "  —  Auras de Escudo & Buffs")

    local closeBtn = makeFlatBtn(titleBar, 24, 20, "X", function() f:Hide() end)
    closeBtn:SetPoint("RIGHT", -6, 0)

    -- Left Sidebar (exatamente como MageProcs)
    local side = CreateFrame("Frame", nil, f, "BackdropTemplate")
    side:SetPoint("TOPLEFT", titleBar, "BOTTOMLEFT", 0, 0)
    side:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 1)
    side:SetWidth(SIDE_W)
    DA:CreateBackdrop(side, BG_SIDE, BORDER, 1)

    -- Content Root (right of sidebar)
    local content = CreateFrame("Frame", nil, f)
    content:SetPoint("TOPLEFT", side, "TOPRIGHT", 1, 0)
    content:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)

    -- Header (icon, nome, ON/OFF + Live Preview!)
    local head = CreateFrame("Frame", nil, content, "BackdropTemplate")
    head:SetPoint("TOPLEFT", 0, 0)
    head:SetPoint("TOPRIGHT", 0, 0)
    head:SetHeight(HEAD_H)
    DA:CreateBackdrop(head, BG_HEAD, BORDER, 1)

    local headIcon = head:CreateTexture(nil, "ARTWORK")
    headIcon:SetSize(46, 46)
    headIcon:SetPoint("TOPLEFT", 20, -24)
    headIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    headIcon:SetTexture(136081)

    local headTitle = head:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    headTitle:SetPoint("TOPLEFT", headIcon, "TOPRIGHT", 14, -4)
    headTitle:SetText("Rejuvenation")
    headTitle:SetTextColor(unpack(TXT))

    local headSub = head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    headSub:SetPoint("TOPLEFT", headTitle, "BOTTOMLEFT", 0, -4)
    headSub:SetText("Ajuste ao vivo — preview à direita")
    headSub:SetTextColor(unpack(MUTED))

    local headToggle = CreateFrame("CheckButton", nil, head, "UICheckButtonTemplate")
    headToggle:SetSize(26, 26)
    headToggle:SetPoint("BOTTOMLEFT", 18, 22)
    local headToggleLbl = head:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    headToggleLbl:SetPoint("LEFT", headToggle, "RIGHT", 4, 0)
    headToggleLbl:SetText("Ativada")

    local headMoveBtn = makeFlatBtn(head, 130, 24, "Destravar / Mover", function()
        DA.unlocked = not DA.unlocked
        DA:ApplyLayout()
        DA:RefreshConfigUI()
    end)
    headMoveBtn:SetPoint("LEFT", headToggleLbl, "RIGHT", 18, 0)

    local headTestBtn = makeFlatBtn(head, 92, 24, "Preview 12s", function()
        DA.testUntil = GetTime() + 12
        DA:EnsureUpdaterRunning()
    end)
    headTestBtn:SetPoint("LEFT", headMoveBtn, "RIGHT", 8, 0)

    -- Live Preview Box (canto direito do header, igual MageProcs!)
    local pvBox = CreateFrame("Frame", nil, head, "BackdropTemplate")
    pvBox:SetSize(166, HEAD_H - 16)
    pvBox:SetPoint("RIGHT", -12, 0)
    DA:CreateBackdrop(pvBox, { 0.03, 0.03, 0.05, 0.95 }, BORDER, 1)

    local pvTag = pvBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    pvTag:SetPoint("TOP", 0, -5)
    pvTag:SetText("PREVIEW")

    local pvGlow = pvBox:CreateTexture(nil, "BACKGROUND")
    pvGlow:SetTexture(DA.MEDIA .. "glow")
    pvGlow:SetBlendMode("ADD")
    pvGlow:SetPoint("CENTER", pvBox, "CENTER", 0, -4)

    local pvTrack = pvBox:CreateTexture(nil, "BORDER")
    pvTrack:SetPoint("CENTER", pvBox, "CENTER", 0, -4)

    local pvBar = CreateFrame("StatusBar", nil, pvBox)
    pvBar:SetPoint("CENTER", pvBox, "CENTER", 0, -4)
    pvBar:SetMinMaxValues(0, 1)
    pvBar:SetValue(0.68)

    local pvTimer = pvBox:CreateFontString(nil, "OVERLAY")
    pvTimer:SetFont(DA.FontFile(), 14, "OUTLINE")
    pvTimer:SetText("8.4")

    local pvIcon = pvBox:CreateTexture(nil, "ARTWORK")
    pvIcon:SetSize(22, 22)
    pvIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    -- Tabs bar
    local tabBar = CreateFrame("Frame", nil, content, "BackdropTemplate")
    tabBar:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, 0)
    tabBar:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT", 0, 0)
    tabBar:SetHeight(TAB_H)
    DA:CreateBackdrop(tabBar, BG_SIDE, BORDER, 1)

    -- Pages container
    local pagesArea = CreateFrame("Frame", nil, content)
    pagesArea:SetPoint("TOPLEFT", tabBar, "BOTTOMLEFT", 0, 0)
    pagesArea:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", 0, 0)

    local selected = "rejuv" -- "general" | <auraID>
    local activeTab = "style" -- "style" | "look" | "pos" | "gen_main" | "gen_add"

    local tabDefsAura = {
        { id = "style", label = "Estilo" },
        { id = "look",  label = "Aparencia" },
        { id = "pos",   label = "Posicao" },
    }
    local tabDefsGen = {
        { id = "gen_main", label = "Geral" },
        { id = "gen_add",  label = "Adicionar Aura" },
    }

    local tabBtns = {}
    local pages = {}
    for _, list in ipairs({ tabDefsAura, tabDefsGen }) do
        for _, td in ipairs(list) do
            local p = CreateFrame("Frame", nil, pagesArea)
            p:SetAllPoints()
            p:Hide()
            pages[td.id] = p

            local b = makeFlatBtn(tabBar, 120, TAB_H - 4, td.label, function()
                activeTab = td.id
                DA:RefreshConfigUI()
            end)
            b:Hide()
            tabBtns[td.id] = b
        end
    end

    -- Helper para saber se esta editando aura especifica
    local function curTracked()
        for i = 1, #DA.trackedList do
            if DA.trackedList[i].id == selected then return DA.trackedList[i] end
        end
        return DA.trackedList[1]
    end

    ----------------------------------------------------------------------
    -- AURA TAB 1: ESTILO
    ----------------------------------------------------------------------
    local pStyle = pages.style
    local y = -8
    y = makeSection(pStyle, "Skin da Aura (MageProcs)", y)

    local skinBtns = {}
    for i = 1, #DA.STYLE_DEFS do
        local sd = DA.STYLE_DEFS[i]
        local b = makeFlatBtn(pStyle, 170, 26, sd.label, function()
            if selected ~= "general" then
                DA:SetAuraField(selected, "style", sd.id)
                DA:RefreshConfigUI()
            end
        end)
        local col = (i - 1) % 2
        local rowIdx = math.floor((i - 1) / 2)
        b:SetPoint("TOPLEFT", 24 + col * 180, y - rowIdx * 32)
        skinBtns[sd.id] = b
    end
    y = y - 104

    y = makeSection(pStyle, "Cor da Aura", y)
    local colorSwatches = {}
    for i = 1, #DA.COLOR_PRESETS do
        local rgb = DA.COLOR_PRESETS[i]
        local sw = CreateFrame("Button", nil, pStyle, "BackdropTemplate")
        sw:SetSize(38, 26)
        sw:SetPoint("TOPLEFT", 24 + (i - 1) * 44, y)
        DA:CreateBackdrop(sw, { rgb[1], rgb[2], rgb[3], 1 }, BORDER, 1)
        sw:SetScript("OnClick", function()
            if selected ~= "general" then
                DevilAuraDB.colors[selected] = { rgb[1], rgb[2], rgb[3] }
                DA:ApplyLayout()
                DA:RefreshConfigUI()
            end
        end)
        colorSwatches[i] = sw
    end
    y = y - 42

    y = makeSection(pStyle, "Aplicar em Lote", y)
    local _, nextY1 = makeBtn(pStyle, "Copiar para todas", y, "Aplicar em todas as auras", function()
        if selected ~= "general" then
            DA:ApplyAuraCfgToAll(selected)
            DA:RefreshConfigUI()
        end
    end)
    y = nextY1

    local delRow, delBtn
    delBtn, y = makeBtn(pStyle, "Remover aura custom", y, "Remover esta aura", function()
        if selected ~= "general" then
            DA:RemoveCustomSpell(selected)
            selected = "general"
            activeTab = "gen_main"
            DA:RefreshConfigUI()
        end
    end)
    delRow = delBtn:GetParent()

    ----------------------------------------------------------------------
    -- AURA TAB 2: APARENCIA
    ----------------------------------------------------------------------
    local pLook = pages.look
    y = -8
    y = makeSection(pLook, "Tamanho e Opacidade", y)

    local slScale, _, fmtScale
    slScale, _, fmtScale, y = makeSlider(pLook, "Escala", y, 0.5, 2.2, 0.1, "%.1fx", function(v)
        if selected ~= "general" then DA:SetAuraField(selected, "scale", v); DA:RefreshConfigUI() end
    end)

    local slAlpha, _, fmtAlpha
    slAlpha, _, fmtAlpha, y = makeSlider(pLook, "Opacidade", y, 20, 100, 5, "%d%%", function(v)
        if selected ~= "general" then DA:SetAuraField(selected, "alpha", v / 100); DA:RefreshConfigUI() end
    end)

    local slWarn, _, fmtWarn
    slWarn, _, fmtWarn, y = makeSlider(pLook, "Alertar faltando (s)", y, 1, 8, 1, "%ds", function(v)
        if selected ~= "general" then DA:SetAuraField(selected, "warnAt", v); DA:RefreshConfigUI() end
    end)

    y = makeSection(pLook, "Detalhes Visuais", y)
    local cbGlow, cbIcon, cbText, cbGrad, cbRev, cbMir
    cbGlow, y = makeCheck(pLook, "Mostrar brilho (glow)", y, function(v)
        if selected ~= "general" then DA:SetAuraField(selected, "showGlow", v); DA:RefreshConfigUI() end
    end)
    cbIcon, y = makeCheck(pLook, "Mostrar icone da skill", y, function(v)
        if selected ~= "general" then DA:SetAuraField(selected, "showIcon", v); DA:RefreshConfigUI() end
    end)
    cbText, y = makeCheck(pLook, "Mostrar cronometro", y, function(v)
        if selected ~= "general" then DA:SetAuraField(selected, "showText", v); DA:RefreshConfigUI() end
    end)
    cbGrad, y = makeCheck(pLook, "Gradiente na barra", y, function(v)
        if selected ~= "general" then DA:SetAuraField(selected, "gradient", v); DA:RefreshConfigUI() end
    end)
    cbRev, y = makeCheck(pLook, "Inverter direcao", y, function(v)
        if selected ~= "general" then DA:SetAuraField(selected, "reverse", v); DA:RefreshConfigUI() end
    end)
    cbMir, y = makeCheck(pLook, "Espelhar esquerda/direita", y, function(v)
        if selected ~= "general" then DA:SetAuraField(selected, "autoMirror", v); DA:RefreshConfigUI() end
    end)

    ----------------------------------------------------------------------
    -- AURA TAB 3: POSICAO
    ----------------------------------------------------------------------
    local pPos = pages.pos
    y = -8
    y = makeSection(pPos, "Movimento Independente", y)
    local posUnlockBtn
    posUnlockBtn, y = makeBtn(pPos, "Posicionar na tela", y, "Destravar / Mover", function()
        DA.unlocked = not DA.unlocked
        DA:ApplyLayout()
        DA:RefreshConfigUI()
    end)
    local _, nextYp = makeBtn(pPos, "Centralizar esta aura", y, "Resetar posicao desta aura", function()
        if selected ~= "general" then
            DevilAuraDB.positions[selected] = nil
            DA:ApplyLayout()
            DA:RefreshConfigUI()
        end
    end)
    y = nextYp

    local posInfo = pPos:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    posInfo:SetPoint("TOPLEFT", 24, y - 10)
    posInfo:SetTextColor(unpack(MUTED))

    ----------------------------------------------------------------------
    -- GENERAL TAB 1: GERAL
    ----------------------------------------------------------------------
    local pGen = pages.gen_main
    y = -8
    y = makeSection(pGen, "Controles Globais", y)
    local gUnlockBtn
    gUnlockBtn, y = makeBtn(pGen, "Destravar todas", y, "Destravar / Mover", function()
        DA.unlocked = not DA.unlocked
        DA:ApplyLayout()
        DA:RefreshConfigUI()
    end)
    local _, gY2 = makeBtn(pGen, "Resetar tudo", y, "Resetar posicoes e escala", function()
        DA:ResetAllPositions()
        DA:RefreshConfigUI()
    end)
    y = gY2

    local slSpacing
    slSpacing, _, _, y = makeSlider(pGen, "Distancia padrao", y, 40, 280, 10, "%dpx", function(v)
        DevilAuraDB.spacing = v
        DA:ApplyLayout()
        DA:RefreshConfigUI()
    end)

    y = makeSection(pGen, "Sobre o DevilAura", y)
    local about = pGen:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    about:SetPoint("TOPLEFT", 24, y)
    about:SetWidth(520)
    about:SetJustifyH("LEFT")
    about:SetTextColor(unpack(MUTED))
    about:SetText("Rastreador leve de buffs e HoTs com os escudos curvos do MageProcs — funciona em qualquer classe (Druid, Mage, Paladin, Rogue, Warrior...).\n\nCada aura tem sua propria skin, cor, escala e posicao independente na tela.")

    ----------------------------------------------------------------------
    -- GENERAL TAB 2: ADICIONAR AURA
    ----------------------------------------------------------------------
    local pAdd = pages.gen_add
    y = -8
    y = makeSection(pAdd, "Adicionar Nova Habilidade / Buff", y)

    local addHint = pAdd:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    addHint:SetPoint("TOPLEFT", 24, y)
    addHint:SetWidth(500)
    addHint:SetJustifyH("LEFT")
    addHint:SetTextColor(unpack(MUTED))
    addHint:SetText("Digite o nome exato do buff ou magia (ex.: Mark of the Wild, Innervate, Enrage, Savage Roar, Prowl, Shield Wall, Power Word: Shield).")
    y = y - 40

    local addInput = CreateFrame("EditBox", nil, pAdd, "InputBoxTemplate")
    addInput:SetSize(280, 26)
    addInput:SetPoint("TOPLEFT", 28, y)
    addInput:SetAutoFocus(false)
    addInput:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    local addBtn = CreateFrame("Button", nil, pAdd, "UIPanelButtonTemplate")
    addBtn:SetSize(120, 26)
    addBtn:SetPoint("LEFT", addInput, "RIGHT", 10, 0)
    addBtn:SetText("+ Adicionar")
    addBtn:SetScript("OnClick", function()
        local ok, msg = DA:AddCustomSpell(addInput:GetText())
        if ok then
            addInput:SetText(""); addInput:ClearFocus()
            DA:Print("Aura adicionada: |cFF4ADE80" .. tostring(msg) .. "|r")
            selected = DA.trackedList[#DA.trackedList].id
            activeTab = "style"
        else
            DA:Print(tostring(msg))
        end
        DA:RefreshConfigUI()
    end)

    ----------------------------------------------------------------------
    -- SIDEBAR LIST (dinamica, reutiliza botoes!)
    ----------------------------------------------------------------------
    local sideBtns = {}
    local function getSideBtn(idx)
        if not sideBtns[idx] then
            local b = makeFlatBtn(side, SIDE_W - 16, 26, "", function(self)
                if self.selId == "new_aura" then
                    selected = "general"
                    activeTab = "gen_add"
                else
                    local wasGen = (selected == "general")
                    selected = self.selId
                    if selected == "general" then
                        activeTab = "gen_main"
                    elseif wasGen or activeTab == "gen_main" or activeTab == "gen_add" then
                        activeTab = "style"
                    end
                end
                DA:RefreshConfigUI()
            end)
            b.label:ClearAllPoints()
            b.label:SetPoint("LEFT", 10, 0)
            b.dot = b:CreateTexture(nil, "OVERLAY")
            b.dot:SetSize(8, 8)
            b.dot:SetPoint("RIGHT", -8, 0)
            sideBtns[idx] = b
        end
        return sideBtns[idx]
    end

    headToggle:SetScript("OnClick", function(self)
        if selected ~= "general" then
            DevilAuraDB.enabled[selected] = self:GetChecked() and true or false
            DA:RefreshAll()
            DA:RefreshConfigUI()
        end
    end)

    self.configFrame = f

    local function updatePreview(tr, cfg, r, g, b)
        local d = DA.SKINS[cfg.style] or DA.SKINS.arc
        local scale = (d.h > 100) and 0.62 or 0.78
        local art = (cfg.autoMirror and d.mirror) or d.fill
        pvGlow:SetSize(d.w * scale * 1.9, d.h * scale * 1.35)
        pvGlow:SetVertexColor(r, g, b)
        pvGlow:SetAlpha(cfg.showGlow and d.glowA or 0)
        pvTrack:SetSize(d.w * scale, d.h * scale)
        pvTrack:SetTexture(art)
        pvTrack:SetVertexColor(r * 0.55, g * 0.55, b * 0.55)
        pvTrack:SetAlpha(d.track)
        pvBar:SetSize(d.w * scale, d.h * scale)
        pvBar:SetOrientation(d.vertical and "VERTICAL" or "HORIZONTAL")
        pvBar:SetStatusBarTexture(art)
        pvBar:SetValue(0.68)
        pcall(pvBar.SetReverseFill, pvBar, cfg.reverse)
        local tex = pvBar:GetStatusBarTexture()
        if tex then tex:SetVertexColor(r, g, b) end

        pvTimer:ClearAllPoints()
        if d.text == "below" then
            pvTimer:SetPoint("TOP", pvBar, "BOTTOM", 0, -4)
        else
            pvTimer:SetPoint("CENTER", pvBar, "CENTER", 0, 0)
        end
        pvTimer:SetTextColor(DA.LightColor(r, g, b, 0.72))
        pvTimer:SetShown(cfg.showText)

        pvIcon:SetTexture(tr.fallbackIcon)
        pvIcon:ClearAllPoints()
        if cfg.style == "bar" then
            pvIcon:SetPoint("RIGHT", pvBar, "LEFT", -6, 0)
        else
            pvIcon:SetPoint("BOTTOM", pvBar, "TOP", 0, 4)
        end
        pvIcon:SetShown(cfg.showIcon)
    end

    function DA:RefreshConfigUI()
        if not f:IsShown() then return end

        -- Sidebar: Geral + Auras + Nova Aura
        local sy = -10
        local idx = 1

        local gb = getSideBtn(idx); idx = idx + 1
        gb.selId = "general"
        gb.label:SetText("Geral")
        gb.dot:Hide()
        gb:ClearAllPoints(); gb:SetPoint("TOPLEFT", 8, sy); sy = sy - 34
        setFlatActive(gb, selected == "general")
        gb:Show()

        for i = 1, #DA.trackedList do
            local tr = DA.trackedList[i]
            local b = getSideBtn(idx); idx = idx + 1
            b.selId = tr.id
            b.label:SetText(tr.label)
            local r, g, bl = DA:GetAuraColor(tr)
            b.dot:SetColorTexture(r, g, bl, DevilAuraDB.enabled[tr.id] and 1 or 0.28)
            b.dot:Show()
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", 8, sy); sy = sy - 28
            setFlatActive(b, selected == tr.id)
            b:Show()
        end

        local nb = getSideBtn(idx); idx = idx + 1
        nb.selId = "new_aura"
        nb.label:SetText("+ Nova Aura")
        nb.dot:Hide()
        nb:ClearAllPoints(); nb:SetPoint("BOTTOMLEFT", 8, 10)
        setFlatActive(nb, selected == "general" and activeTab == "gen_add")
        nb:Show()

        for i = idx, #sideBtns do sideBtns[i]:Hide() end

        -- Tabs
        local isGen = (selected == "general")
        for _, b in pairs(tabBtns) do b:Hide() end
        for _, p in pairs(pages) do p:Hide() end

        local defs = isGen and tabDefsGen or tabDefsAura
        for i, td in ipairs(defs) do
            local b = tabBtns[td.id]
            b:ClearAllPoints()
            b:SetPoint("LEFT", tabBar, "LEFT", 6 + (i - 1) * 124, 0)
            setFlatActive(b, activeTab == td.id)
            b:Show()
        end
        if pages[activeTab] then pages[activeTab]:Show() end

        -- Header + controles
        local unlockText = DA.unlocked and "Travar Posicoes" or "Destravar / Mover"
        headMoveBtn.label:SetText(unlockText); setFlatActive(headMoveBtn, DA.unlocked)
        posUnlockBtn:SetText(unlockText)
        gUnlockBtn:SetText(unlockText)

        if isGen then
            headIcon:SetTexture(136081)
            headTitle:SetText("Configuracoes Gerais")
            headSub:SetText(#DA.trackedList .. " auras cadastradas  |  /da")
            headToggle:Hide(); headToggleLbl:Hide()
            slSpacing:SetValue(DevilAuraDB.spacing or 128)
            updatePreview(DA.trackedList[1], DA:GetAuraCfg(DA.trackedList[1].id), DA:GetAuraColor(DA.trackedList[1]))
        else
            local tr = curTracked()
            local cfg = DA:GetAuraCfg(tr.id)
            local r, g, bl = DA:GetAuraColor(tr)
            headIcon:SetTexture(tr.fallbackIcon)
            headTitle:SetText(tr.label)
            headSub:SetText(DevilAuraDB.enabled[tr.id] and "Rastreando buff no player" or "Desativada")
            headToggle:Show(); headToggleLbl:Show()
            headToggle:SetChecked(DevilAuraDB.enabled[tr.id] and true or false)

            for id, b in pairs(skinBtns) do setFlatActive(b, cfg.style == id) end
            delRow:SetShown(not tr.builtin)

            slScale:SetValue(cfg.scale)
            slAlpha:SetValue(math.floor(cfg.alpha * 100 + 0.5))
            slWarn:SetValue(cfg.warnAt)
            cbGlow:SetChecked(cfg.showGlow)
            cbIcon:SetChecked(cfg.showIcon)
            cbText:SetChecked(cfg.showText)
            cbGrad:SetChecked(cfg.gradient)
            cbRev:SetChecked(cfg.reverse)
            cbMir:SetChecked(cfg.autoMirror)

            local sv = DevilAuraDB.positions[tr.id]
            posInfo:SetText(sv and ("Posicao salva: X = " .. sv.x .. ", Y = " .. sv.y) or "Posicao: padrao (arraste destravada para salvar)")
            updatePreview(tr, cfg, r, g, bl)
        end
    end
end

function DA:ToggleConfigUI()
    if not self.configFrame then return end
    if self.configFrame:IsShown() then
        self.configFrame:Hide()
    else
        self.configFrame:Show()
    end
end
