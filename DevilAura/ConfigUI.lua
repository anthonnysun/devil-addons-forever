local _, DA = ...

local C_BG = { 0.04, 0.06, 0.09, 0.96 }
local C_HEADER = { 0.06, 0.09, 0.14, 0.98 }
local C_CARD = { 0.07, 0.10, 0.16, 0.95 }
local C_INPUT = { 0.03, 0.05, 0.08, 0.98 }
local C_BORDER = { 0.18, 0.28, 0.42, 1.0 }
local C_ACCENT = { 0.29, 0.87, 0.50, 1.0 }
local C_ACCENT_BG = { 0.08, 0.24, 0.16, 0.95 }
local C_BAD = { 0.96, 0.30, 0.38, 1.0 }
local C_TEXT = { 0.95, 0.97, 0.99, 1.0 }
local C_MUTED = { 0.62, 0.70, 0.80, 1.0 }

local function createBtn(parent, w, h, text, onClick)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w, h)
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.label:SetPoint("CENTER")
    b.label:SetText(text or "")
    b.active = false
    DA:CreateBackdrop(b, C_CARD, C_BORDER, 1)
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(unpack(C_ACCENT))
    end)
    b:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(unpack(self.active and C_ACCENT or C_BORDER))
    end)
    return b
end

local function styleBtn(btn, active)
    btn.active = active and true or false
    if btn.active then
        DA:CreateBackdrop(btn, C_ACCENT_BG, C_ACCENT, 1)
        btn.label:SetTextColor(unpack(C_TEXT))
    else
        DA:CreateBackdrop(btn, C_CARD, C_BORDER, 1)
        btn.label:SetTextColor(unpack(C_MUTED))
    end
end

function DA:InitConfigUI()
    local f = CreateFrame("Frame", "DevilAuraConfigFrame", UIParent, "BackdropTemplate")
    f:SetSize(400, 585)
    f:SetPoint("CENTER", UIParent, "CENTER", 260, 0)
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:Hide()
    DA:CreateBackdrop(f, C_BG, C_ACCENT, 1)

    f:SetScript("OnShow", function()
        DA.configOpen = true
        DA:EnsureUpdaterRunning()
        if DA.RefreshConfigUI then DA:RefreshConfigUI() end
    end)
    f:SetScript("OnHide", function()
        DA.configOpen = false
        DA:EnsureUpdaterRunning()
    end)

    -- Header
    local header = CreateFrame("Frame", nil, f, "BackdropTemplate")
    header:SetHeight(36)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() f:StartMoving() end)
    header:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    DA:CreateBackdrop(header, C_HEADER, C_BORDER, 1)

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("LEFT", 12, 0)
    title:SetText("DevilAura")
    title:SetTextColor(unpack(C_ACCENT))

    local ver = header:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    ver:SetPoint("LEFT", title, "RIGHT", 6, -1)
    ver:SetText("v" .. DA.VERSION .. "  (estilo MageProcs)")
    ver:SetTextColor(unpack(C_MUTED))

    local closeBtn = createBtn(header, 24, 22, "X", function() f:Hide() end)
    closeBtn:SetPoint("RIGHT", -8, 0)

    -- Section 1: Posicao Independente
    local posTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    posTitle:SetPoint("TOPLEFT", 14, -46)
    posTitle:SetText("Posicao Independente")
    posTitle:SetTextColor(unpack(C_ACCENT))

    local unlockBtn = createBtn(f, 132, 26, "Destravar / Mover", function()
        DA.unlocked = not DA.unlocked
        DA:ApplyLayout()
        DA:RefreshConfigUI()
    end)
    unlockBtn:SetPoint("TOPLEFT", 14, -66)

    local testBtn = createBtn(f, 112, 26, "Preview 12s", function()
        DA.testUntil = GetTime() + 12
        DA:EnsureUpdaterRunning()
    end)
    testBtn:SetPoint("LEFT", unlockBtn, "RIGHT", 8, 0)

    local resetBtn = createBtn(f, 112, 26, "Resetar Pos.", function()
        DA:ResetAllPositions()
        DA:RefreshConfigUI()
    end)
    resetBtn:SetPoint("LEFT", testBtn, "RIGHT", 8, 0)

    -- Section 2: Skins MageProcs
    local stTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    stTitle:SetPoint("TOPLEFT", 14, -102)
    stTitle:SetText("Skin do Escudo (MageProcs)")
    stTitle:SetTextColor(unpack(C_ACCENT))

    local styleBtns = {}
    for i = 1, #DA.STYLE_DEFS do
        local sd = DA.STYLE_DEFS[i]
        local col = (i - 1) % 2
        local row = math.floor((i - 1) / 2)
        local w = (i == 5) and 372 or 182
        local btn = createBtn(f, w, 24, sd.label, function()
            DevilAuraDB.style = sd.id
            DA:ApplyLayout()
            DA:RefreshConfigUI()
        end)
        btn:SetPoint("TOPLEFT", 14 + col * 190, -122 - row * 28)
        styleBtns[sd.id] = btn
    end

    -- Section 3: Ajustes visuais
    local adjTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    adjTitle:SetPoint("TOPLEFT", 14, -214)
    adjTitle:SetText("Ajustes do Escudo")
    adjTitle:SetTextColor(unpack(C_ACCENT))

    local function makeStepper(y, labelText, getText, onMinus, onPlus)
        local lbl = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("TOPLEFT", 16, y - 4)
        lbl:SetText(labelText)
        lbl:SetTextColor(unpack(C_TEXT))

        local plus = createBtn(f, 26, 20, "+", function()
            onPlus()
            DA:ApplyLayout()
            DA:RefreshConfigUI()
        end)
        plus:SetPoint("TOPRIGHT", -14, y)

        local val = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        val:SetPoint("RIGHT", plus, "LEFT", -6, 0)
        val:SetWidth(58)
        val:SetJustifyH("CENTER")
        val:SetTextColor(unpack(C_ACCENT))

        local minus = createBtn(f, 26, 20, "-", function()
            onMinus()
            DA:ApplyLayout()
            DA:RefreshConfigUI()
        end)
        minus:SetPoint("RIGHT", val, "LEFT", -6, 0)

        return function()
            val:SetText(getText())
        end
    end

    local updaters = {}
    table.insert(updaters, makeStepper(-234, "Escala geral:", function()
        return string.format("%.1fx", DevilAuraDB.scale or 1.0)
    end, function()
        DevilAuraDB.scale = math.max(0.5, math.floor(((DevilAuraDB.scale or 1.0) - 0.1) * 10 + 0.5) / 10)
    end, function()
        DevilAuraDB.scale = math.min(2.2, math.floor(((DevilAuraDB.scale or 1.0) + 0.1) * 10 + 0.5) / 10)
    end))

    table.insert(updaters, makeStepper(-258, "Opacidade:", function()
        return string.format("%d%%", math.floor((DevilAuraDB.alpha or 0.94) * 100 + 0.5))
    end, function()
        DevilAuraDB.alpha = math.max(0.2, math.floor(((DevilAuraDB.alpha or 0.94) - 0.05) * 100 + 0.5) / 100)
    end, function()
        DevilAuraDB.alpha = math.min(1.0, math.floor(((DevilAuraDB.alpha or 0.94) + 0.05) * 100 + 0.5) / 100)
    end))

    table.insert(updaters, makeStepper(-282, "Distancia lateral:", function()
        return tostring(DevilAuraDB.spacing or 128) .. "px"
    end, function()
        DevilAuraDB.spacing = math.max(40, (DevilAuraDB.spacing or 128) - 10)
    end, function()
        DevilAuraDB.spacing = math.min(280, (DevilAuraDB.spacing or 128) + 10)
    end))

    table.insert(updaters, makeStepper(-306, "Alertar faltando:", function()
        return string.format("%.0fs", DevilAuraDB.warnAt or 3)
    end, function()
        DevilAuraDB.warnAt = math.max(1, (DevilAuraDB.warnAt or 3) - 1)
    end, function()
        DevilAuraDB.warnAt = math.min(8, (DevilAuraDB.warnAt or 3) + 1)
    end))

    -- Toggles de aparencia MageProcs
    local glowBtn = createBtn(f, 118, 22, "Brilho: ON", function()
        DevilAuraDB.showGlow = not (DevilAuraDB.showGlow ~= false)
        DA:ApplyLayout(); DA:RefreshConfigUI()
    end)
    glowBtn:SetPoint("TOPLEFT", 14, -334)

    local iconBtn = createBtn(f, 118, 22, "Icone: ON", function()
        DevilAuraDB.showIcon = not (DevilAuraDB.showIcon ~= false)
        DA:ApplyLayout(); DA:RefreshConfigUI()
    end)
    iconBtn:SetPoint("LEFT", glowBtn, "RIGHT", 9, 0)

    local textBtn = createBtn(f, 118, 22, "Tempo: ON", function()
        DevilAuraDB.showText = not (DevilAuraDB.showText ~= false)
        DA:ApplyLayout(); DA:RefreshConfigUI()
    end)
    textBtn:SetPoint("LEFT", iconBtn, "RIGHT", 9, 0)

    local gradBtn = createBtn(f, 118, 22, "Gradiente: ON", function()
        DevilAuraDB.gradient = not (DevilAuraDB.gradient ~= false)
        DA:ApplyLayout(); DA:RefreshConfigUI()
    end)
    gradBtn:SetPoint("TOPLEFT", 14, -360)

    local revBtn = createBtn(f, 118, 22, "Inverter: OFF", function()
        DevilAuraDB.reverse = not (DevilAuraDB.reverse == true)
        DA:ApplyLayout(); DA:RefreshConfigUI()
    end)
    revBtn:SetPoint("LEFT", gradBtn, "RIGHT", 9, 0)

    local mirBtn = createBtn(f, 118, 22, "Espelhar: ON", function()
        DevilAuraDB.autoMirror = not (DevilAuraDB.autoMirror ~= false)
        DA:ApplyLayout(); DA:RefreshConfigUI()
    end)
    mirBtn:SetPoint("LEFT", revBtn, "RIGHT", 9, 0)

    -- Section 4: Auras Padrao + cor
    local aurTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    aurTitle:SetPoint("TOPLEFT", 14, -392)
    aurTitle:SetText("Auras Padrao (quadrado = cor)")
    aurTitle:SetTextColor(unpack(C_ACCENT))

    local builtinDefs = {
        { id = "rejuv",    label = "Rejuv",    color = { 0.29, 0.87, 0.50 } },
        { id = "regrowth", label = "Regrowth", color = { 0.95, 0.83, 0.48 } },
        { id = "thorns",   label = "Thorns",   color = { 0.96, 0.62, 0.22 } },
        { id = "barkskin", label = "Barkskin", color = { 0.40, 0.91, 0.98 } },
    }
    local builtinBtns = {}
    local builtinSwatches = {}
    for i = 1, #builtinDefs do
        local info = builtinDefs[i]
        local btn = createBtn(f, 66, 24, info.label, function()
            DevilAuraDB.enabled[info.id] = not DevilAuraDB.enabled[info.id]
            DA:RefreshAll(); DA:RefreshConfigUI()
        end)
        btn:SetPoint("TOPLEFT", 14 + (i - 1) * 95, -412)
        builtinBtns[info.id] = btn

        local sw = CreateFrame("Button", nil, f, "BackdropTemplate")
        sw:SetSize(20, 24)
        sw:SetPoint("LEFT", btn, "RIGHT", 2, 0)
        DA:CreateBackdrop(sw, info.color, C_BORDER, 1)
        sw:SetScript("OnClick", function()
            DA:CycleAuraColor(info.id); DA:RefreshConfigUI()
        end)
        builtinSwatches[info.id] = sw
    end

    -- Section 5: Qualquer habilidade/buff de qualquer classe
    local custTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    custTitle:SetPoint("TOPLEFT", 14, -448)
    custTitle:SetText("Adicionar Habilidade (qualquer classe/buff)")
    custTitle:SetTextColor(unpack(C_ACCENT))

    local addInput = CreateFrame("EditBox", nil, f, "BackdropTemplate")
    addInput:SetSize(266, 24)
    addInput:SetPoint("TOPLEFT", 14, -468)
    addInput:SetAutoFocus(false)
    addInput:SetFontObject(GameFontHighlightSmall)
    addInput:SetTextInsets(6, 6, 0, 0)
    addInput:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    DA:CreateBackdrop(addInput, C_INPUT, C_BORDER, 1)

    local addBtn = createBtn(f, 98, 24, "+ Adicionar", function()
        local ok, msg = DA:AddCustomSpell(addInput:GetText())
        if ok then
            addInput:SetText(""); addInput:ClearFocus()
            DA:Print("Aura adicionada: |cFF4ADE80" .. tostring(msg) .. "|r")
        else
            DA:Print(tostring(msg))
        end
        DA:RefreshConfigUI()
    end)
    addBtn:SetPoint("LEFT", addInput, "RIGHT", 8, 0)
    styleBtn(addBtn, true)

    local custRows = {}
    for i = 1, 3 do
        local row = CreateFrame("Frame", nil, f, "BackdropTemplate")
        row:SetSize(372, 22)
        row:SetPoint("TOPLEFT", 14, -500 - (i - 1) * 26)
        DA:CreateBackdrop(row, C_CARD, C_BORDER, 1)

        local toggleBtn = createBtn(row, 314, 20, "", function(self)
            if self.spellId then
                DevilAuraDB.enabled[self.spellId] = not DevilAuraDB.enabled[self.spellId]
                DA:RefreshAll(); DA:RefreshConfigUI()
            end
        end)
        toggleBtn:SetPoint("LEFT", 1, 0)

        local sw = CreateFrame("Button", nil, row, "BackdropTemplate")
        sw:SetSize(22, 20)
        sw:SetPoint("LEFT", toggleBtn, "RIGHT", 2, 0)
        DA:CreateBackdrop(sw, { 0.5, 0.5, 0.5, 1 }, C_BORDER, 1)
        sw:SetScript("OnClick", function(self)
            if self.spellId then DA:CycleAuraColor(self.spellId); DA:RefreshConfigUI() end
        end)

        local delBtn = createBtn(row, 30, 20, "X", function(self)
            if self.spellId then DA:RemoveCustomSpell(self.spellId); DA:RefreshConfigUI() end
        end)
        delBtn:SetPoint("RIGHT", -1, 0)
        delBtn.label:SetTextColor(unpack(C_BAD))

        row:Hide()
        custRows[i] = { frame = row, toggleBtn = toggleBtn, sw = sw, delBtn = delBtn }
    end

    self.configFrame = f

    function DA:RefreshConfigUI()
        if not f:IsShown() then return end
        unlockBtn.label:SetText(DA.unlocked and "Travar Posicoes" or "Destravar / Mover")
        styleBtn(unlockBtn, DA.unlocked)

        for id, btn in pairs(styleBtns) do
            styleBtn(btn, DevilAuraDB.style == id)
        end
        for i = 1, #builtinDefs do
            local info = builtinDefs[i]
            styleBtn(builtinBtns[info.id], DevilAuraDB.enabled[info.id])
            local col = DevilAuraDB.colors[info.id] or info.color
            builtinSwatches[info.id]:SetBackdropColor(col[1], col[2], col[3], 1)
        end
        for i = 1, #updaters do
            updaters[i]()
        end

        local sg = (DevilAuraDB.showGlow ~= false)
        glowBtn.label:SetText(sg and "Brilho: ON" or "Brilho: OFF"); styleBtn(glowBtn, sg)
        local si = (DevilAuraDB.showIcon ~= false)
        iconBtn.label:SetText(si and "Icone: ON" or "Icone: OFF"); styleBtn(iconBtn, si)
        local st = (DevilAuraDB.showText ~= false)
        textBtn.label:SetText(st and "Tempo: ON" or "Tempo: OFF"); styleBtn(textBtn, st)
        local gr = (DevilAuraDB.gradient ~= false)
        gradBtn.label:SetText(gr and "Gradiente: ON" or "Gradiente: OFF"); styleBtn(gradBtn, gr)
        local rv = (DevilAuraDB.reverse == true)
        revBtn.label:SetText(rv and "Inverter: ON" or "Inverter: OFF"); styleBtn(revBtn, rv)
        local mr = (DevilAuraDB.autoMirror ~= false)
        mirBtn.label:SetText(mr and "Espelhar: ON" or "Espelhar: OFF"); styleBtn(mirBtn, mr)

        local list = DevilAuraDB.customSpells or {}
        for i = 1, 3 do
            local cs = list[i]
            local row = custRows[i]
            if cs then
                row.toggleBtn.spellId = cs.id
                row.toggleBtn.label:SetText(cs.label .. (DevilAuraDB.enabled[cs.id] and "  (ON)" or "  (OFF)"))
                styleBtn(row.toggleBtn, DevilAuraDB.enabled[cs.id])
                local col = DevilAuraDB.colors[cs.id] or cs.color or { 0.66, 0.55, 0.98 }
                row.sw.spellId = cs.id
                row.sw:SetBackdropColor(col[1], col[2], col[3], 1)
                row.delBtn.spellId = cs.id
                row.frame:Show()
            else
                row.frame:Hide()
            end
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
