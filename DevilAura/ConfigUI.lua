-- DevilAura: Options window modeled after MageProcs v2.0.0 screenshot
--   Left sidebar: skill icons on the left + 2-line text + green/purple status dot + green "+ Add a buff"
--   Header: icon, title, Show checkbox, Move/Preview, Live preview box
--   Style tab: 5-column visual thumbnail grid with real .tga aura textures!
local _, DA = ...

local WIN_W, WIN_H = 820, 640
local SIDE_W, HEAD_H, TAB_H = 196, 152, 26
local ROW_H, LABEL_X, CX, CW = 30, 14, 210, 210

local ACCENT  = { 0.72, 0.50, 1.00, 1.00 }
local BG_MAIN = { 0.05, 0.05, 0.08, 0.97 }
local BG_SIDE = { 0.04, 0.04, 0.06, 0.99 }
local BG_HEAD = { 0.06, 0.06, 0.10, 0.98 }
local BG_CARD = { 0.05, 0.05, 0.09, 0.96 }
local BG_SEL  = { 0.18, 0.12, 0.28, 0.98 }
local BORDER  = { 0.19, 0.18, 0.26, 1.00 }
local GOOD    = { 0.29, 0.87, 0.50, 1.00 }
local TXT     = { 0.95, 0.96, 0.99, 1.00 }
local MUTED   = { 0.58, 0.60, 0.70, 1.00 }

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
    local TRACK_W, TRACK_H = 180, 12

    local track = CreateFrame("Frame", nil, r, "BackdropTemplate")
    track:SetSize(TRACK_W, TRACK_H)
    track:SetPoint("LEFT", r, "LEFT", CX, 0)
    track:EnableMouse(true)
    DA:CreateBackdrop(track, { 0.08, 0.08, 0.12, 0.98 }, BORDER, 1)

    local fill = track:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMLEFT", 1, 1)
    fill:SetWidth(1)
    fill:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.85)

    local thumb = track:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(12, 18)
    thumb:SetColorTexture(0.95, 0.96, 1.0, 0.98)

    local valFS = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    valFS:SetPoint("LEFT", track, "RIGHT", 12, 0)
    valFS:SetWidth(54)
    valFS:SetJustifyH("LEFT")
    valFS:SetTextColor(unpack(ACCENT))

    local curVal = minV
    local dragging = false

    local function applyVisual(v)
        v = math.max(minV, math.min(maxV, v))
        v = math.floor((v - minV) / step + 0.5) * step + minV
        v = math.max(minV, math.min(maxV, v))
        curVal = v
        local pct = (maxV > minV) and ((v - minV) / (maxV - minV)) or 0
        local fillW = math.max(1, (TRACK_W - 2) * pct)
        fill:SetWidth(fillW)
        thumb:ClearAllPoints()
        thumb:SetPoint("CENTER", track, "LEFT", 1 + (TRACK_W - 2) * pct, 0)
        valFS:SetText(fmt:format(v))
        return v
    end

    local function updateFromCursor()
        local scale = track:GetEffectiveScale()
        local cx = GetCursorPosition() / ((scale and scale > 0) and scale or 1)
        local left = track:GetLeft()
        if not left then return end
        local pct = (cx - left) / TRACK_W
        if pct < 0 then pct = 0 elseif pct > 1 then pct = 1 end
        local newV = applyVisual(minV + pct * (maxV - minV))
        onChange(newV)
    end

    track:SetScript("OnMouseDown", function(self, btn)
        if btn == "LeftButton" then
            dragging = true
            updateFromCursor()
            self:SetScript("OnUpdate", function()
                if dragging and IsMouseButtonDown("LeftButton") then
                    updateFromCursor()
                else
                    dragging = false
                    self:SetScript("OnUpdate", nil)
                end
            end)
        end
    end)
    track:SetScript("OnMouseUp", function(self)
        dragging = false
        self:SetScript("OnUpdate", nil)
    end)

    applyVisual(minV)

    local api = {
        SetValue = function(_, v)
            if not dragging then applyVisual(v) end
        end,
        GetValue = function() return curVal end,
    }
    return api, nextY
end

local function makeFlatBtn(parent, w, h, text, onClick)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w, h)
    DA:CreateBackdrop(b, BG_CARD, BORDER, 1)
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
        DA:CreateBackdrop(btn, BG_CARD, BORDER, 1)
        btn.label:SetTextColor(unpack(MUTED))
    end
end

function DA:InitConfigUI()
    local f = CreateFrame("Frame", "DevilAuraOptionsFrame", UIParent, "BackdropTemplate")
    f:SetSize(WIN_W, WIN_H)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 18)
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
        DA.unlocked = false
        DA.testUntil = 0
        DA.testOnlyId = nil
        DA:ApplyLayout()
        DA:RefreshAll()
    end)

    -- Title Bar (dourado estilo MageProcs)
    local titleBar = CreateFrame("Frame", nil, f, "BackdropTemplate")
    titleBar:SetHeight(28)
    titleBar:SetPoint("TOPLEFT", 1, -1)
    titleBar:SetPoint("TOPRIGHT", -1, -1)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function() f:StartMoving() end)
    titleBar:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    DA:CreateBackdrop(titleBar, { 0.08, 0.06, 0.04, 0.98 }, { 0.35, 0.28, 0.16, 1.0 }, 1)

    local tTitle = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tTitle:SetPoint("CENTER", 0, 0)
    tTitle:SetText("|cFFF3D37ADevilAura|r  Version " .. DA.VERSION)

    local closeBtn = makeFlatBtn(titleBar, 22, 18, "X", function() f:Hide() end)
    closeBtn:SetPoint("RIGHT", -5, 0)

    -- Left Sidebar (com icones das skills do lado esquerdo!)
    local side = CreateFrame("Frame", nil, f, "BackdropTemplate")
    side:SetPoint("TOPLEFT", titleBar, "BOTTOMLEFT", 0, 0)
    side:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 1)
    side:SetWidth(SIDE_W)
    DA:CreateBackdrop(side, BG_SIDE, BORDER, 1)

    -- Content Area
    local content = CreateFrame("Frame", nil, f)
    content:SetPoint("TOPLEFT", side, "TOPRIGHT", 1, 0)
    content:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)

    -- Header (icon + nome + subtitulo + Show checkbox + Live Preview!)
    local head = CreateFrame("Frame", nil, content, "BackdropTemplate")
    head:SetPoint("TOPLEFT", 0, 0)
    head:SetPoint("TOPRIGHT", 0, 0)
    head:SetHeight(HEAD_H)
    DA:CreateBackdrop(head, BG_HEAD, BORDER, 1)

    local headIcon = head:CreateTexture(nil, "ARTWORK")
    headIcon:SetSize(44, 44)
    headIcon:SetPoint("TOPLEFT", 18, -16)
    headIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    headIcon:SetTexture(136081)

    local headTitle = head:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    headTitle:SetPoint("TOPLEFT", headIcon, "TOPRIGHT", 12, -2)
    headTitle:SetTextColor(1, 0.85, 0.35)

    local headSub = head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    headSub:SetPoint("TOPLEFT", headTitle, "BOTTOMLEFT", 0, -3)
    headSub:SetTextColor(unpack(MUTED))

    local headToggle = CreateFrame("CheckButton", nil, head, "UICheckButtonTemplate")
    headToggle:SetSize(24, 24)
    headToggle:SetPoint("TOPLEFT", 16, -70)
    local headToggleLbl = head:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    headToggleLbl:SetPoint("LEFT", headToggle, "RIGHT", 4, 0)
    headToggleLbl:SetText("Show this alert")

    local headMoveBtn = makeFlatBtn(head, 130, 24, "Destravar / Mover", function()
        DA.unlocked = not DA.unlocked
        DA:ApplyLayout()
        DA:RefreshConfigUI()
    end)
    headMoveBtn:SetPoint("TOPLEFT", 18, -104)

    local headTestBtn = makeFlatBtn(head, 96, 24, "Preview 12s", function()
        DA.testUntil = GetTime() + 12
        DA:EnsureUpdaterRunning()
    end)
    headTestBtn:SetPoint("LEFT", headMoveBtn, "RIGHT", 8, 0)

    local headHint = head:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    headHint:SetPoint("BOTTOMLEFT", 18, 6)
    headHint:SetText("The preview shows this aura as it is set now.")

    -- Live Preview Box (canto direito igual ao print!)
    local pvBox = CreateFrame("Frame", nil, head, "BackdropTemplate")
    pvBox:SetSize(166, HEAD_H - 14)
    pvBox:SetPoint("RIGHT", -12, 0)
    DA:CreateBackdrop(pvBox, { 0.02, 0.02, 0.05, 0.98 }, BORDER, 1)

    local pvGlow = pvBox:CreateTexture(nil, "BACKGROUND")
    pvGlow:SetTexture(DA.MEDIA .. "glow")
    pvGlow:SetBlendMode("ADD")
    pvGlow:SetPoint("CENTER", pvBox, "CENTER", 0, 6)

    local pvTrack = pvBox:CreateTexture(nil, "BORDER")
    pvTrack:SetPoint("CENTER", pvBox, "CENTER", 0, 6)

    local pvBar = CreateFrame("StatusBar", nil, pvBox)
    pvBar:SetPoint("CENTER", pvBox, "CENTER", 0, 6)
    pvBar:SetMinMaxValues(0, 1)
    pvBar:SetValue(0.72)

    local pvAura = pvBox:CreateTexture(nil, "ARTWORK")
    pvAura:SetPoint("CENTER", pvBox, "CENTER", 0, 6)
    pvAura:SetBlendMode("ADD")
    pvAura:Hide()

    local pvCore = pvBox:CreateTexture(nil, "OVERLAY")
    pvCore:SetPoint("CENTER", pvBox, "CENTER", 0, 6)
    pvCore:SetBlendMode("ADD")
    pvCore:Hide()

    local pvIcon = pvBox:CreateTexture(nil, "ARTWORK")
    pvIcon:SetSize(24, 24)
    pvIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local pvTimer = pvBox:CreateFontString(nil, "OVERLAY")
    pvTimer:SetFont(DA.FontFile(), 13, "OUTLINE")
    pvTimer:SetText("8.4")

    local pvCaption = pvBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    pvCaption:SetPoint("BOTTOM", 0, 5)
    pvCaption:SetText("Live preview")

    -- Tabs Bar
    local tabBar = CreateFrame("Frame", nil, content, "BackdropTemplate")
    tabBar:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, 0)
    tabBar:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT", 0, 0)
    tabBar:SetHeight(TAB_H)
    DA:CreateBackdrop(tabBar, BG_SIDE, BORDER, 1)

    local pagesArea = CreateFrame("Frame", nil, content)
    pagesArea:SetPoint("TOPLEFT", tabBar, "BOTTOMLEFT", 0, 0)
    pagesArea:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", 0, 0)

    local selected = "rejuv"
    local activeTab = "style"

    local tabDefsAura = {
        { id = "style", label = "Style" },
        { id = "look",  label = "Appearance" },
        { id = "pos",   label = "Position" },
    }
    local tabDefsGen = {
        { id = "gen_main", label = "General" },
        { id = "gen_add",  label = "Add a buff" },
    }

    local tabBtns = {}
    local pages = {}
    for _, list in ipairs({ tabDefsAura, tabDefsGen }) do
        for _, td in ipairs(list) do
            local p = CreateFrame("Frame", nil, pagesArea)
            p:SetAllPoints()
            p:Hide()
            pages[td.id] = p

            local b = makeFlatBtn(tabBar, 108, TAB_H - 2, td.label, function()
                activeTab = td.id
                DA:RefreshConfigUI()
            end)
            b:Hide()
            tabBtns[td.id] = b
        end
    end

    local function curTracked()
        for i = 1, #DA.trackedList do
            if DA.trackedList[i].id == selected then return DA.trackedList[i] end
        end
        return DA.trackedList[1]
    end

    ----------------------------------------------------------------------
    -- TAB: STYLE (GRADE 5 COLUNAS COM TODAS AS 20 TEXTURAS DO MAGEPROCS!)
    ----------------------------------------------------------------------
    local pStyle = pages.style
    local y = -6
    y = makeSection(pStyle, "Styles", y)

    local gridBtns = {}
    local CARD_W, CARD_H, GAP_X, GAP_Y = 108, 60, 8, 19
    local START_X, START_Y = 18, y

    for i = 1, #DA.STYLE_DEFS do
        local sd = DA.STYLE_DEFS[i]
        local col = (i - 1) % 5
        local rowIdx = math.floor((i - 1) / 5)

        local card = CreateFrame("Button", nil, pStyle, "BackdropTemplate")
        card:SetSize(CARD_W, CARD_H)
        card:SetPoint("TOPLEFT", START_X + col * (CARD_W + GAP_X), START_Y - rowIdx * (CARD_H + GAP_Y))
        DA:CreateBackdrop(card, BG_CARD, BORDER, 1)
        card.selected = false

        -- Miniatura real da aura dentro do card!
        local thumb = card:CreateTexture(nil, "ARTWORK")
        thumb:SetBlendMode("ADD")
        thumb:SetPoint("CENTER", 0, 0)
        thumb:SetTexture(DA.MEDIA .. sd.tex)
        if sd.kind == "vbar" then
            thumb:SetSize(6, 48)
        elseif sd.kind == "hbar" then
            thumb:SetSize(82, 12)
        elseif sd.kind == "shield" and sd.id ~= "shield" then
            thumb:SetSize(28, 56)
        elseif sd.id == "wave" then
            thumb:SetSize(74, 38)
        elseif sd.id == "beam" then
            thumb:SetSize(82, 24)
        else
            thumb:SetSize(52, 52)
        end
        card.thumb = thumb

        -- Segunda barra fina espelhada no card "Side bars" igual ao print!
        if sd.id == "sidebars" then
            thumb:ClearAllPoints()
            thumb:SetPoint("LEFT", 16, 0)
            local thumbR = card:CreateTexture(nil, "ARTWORK")
            thumbR:SetBlendMode("ADD")
            thumbR:SetTexture(DA.MEDIA .. "bar")
            thumbR:SetSize(6, 48)
            thumbR:SetPoint("RIGHT", -16, 0)
            card.thumbR = thumbR
        elseif sd.mirror then
            thumb:ClearAllPoints()
            thumb:SetPoint("RIGHT", -16, 0)
            local thumbL = card:CreateTexture(nil, "ARTWORK")
            thumbL:SetBlendMode("ADD")
            thumbL:SetTexture(DA.MEDIA .. sd.mirror)
            thumbL:SetSize(26, 54)
            thumbL:SetPoint("LEFT", 16, 0)
            card.thumbR = thumbL
        end

        local lbl = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("TOP", card, "BOTTOM", 0, -4)
        lbl:SetText(sd.label)
        lbl:SetTextColor(unpack(MUTED))
        card.lbl = lbl

        card:SetScript("OnClick", function()
            if selected ~= "general" then
                DA:SetAuraField(selected, "style", sd.id)
                DA:RefreshConfigUI()
            end
        end)
        card:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(unpack(ACCENT)) end)
        card:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(unpack(self.selected and ACCENT or BORDER)) end)

        gridBtns[sd.id] = card
    end

    ----------------------------------------------------------------------
    -- TAB: APPEARANCE
    ----------------------------------------------------------------------
    local pLook = pages.look
    y = -6
    y = makeSection(pLook, "Color & Size", y)

    local colorSwatches = {}
    local colRow
    colRow, y = makeRow(pLook, "Aura color", y)
    for i = 1, #DA.COLOR_PRESETS do
        local rgb = DA.COLOR_PRESETS[i]
        local sw = CreateFrame("Button", nil, colRow, "BackdropTemplate")
        sw:SetSize(24, 20)
        sw:SetPoint("LEFT", CX + (i - 1) * 28, 0)
        DA:CreateBackdrop(sw, { rgb[1], rgb[2], rgb[3], 1 }, BORDER, 1)
        sw:SetScript("OnClick", function()
            if selected ~= "general" then
                DevilAuraDB.colors[selected] = { rgb[1], rgb[2], rgb[3] }
                DA:ApplyLayout(); DA:RefreshConfigUI()
            end
        end)
        colorSwatches[i] = sw
    end

    local slScale, slAlpha, slWarn
    slScale, y = makeSlider(pLook, "Scale", y, 0.5, 2.2, 0.1, "%.1fx", function(v)
        if selected ~= "general" then DA:SetAuraField(selected, "scale", v); DA:RefreshConfigUI() end
    end)
    slAlpha, y = makeSlider(pLook, "Opacity", y, 20, 100, 5, "%d%%", function(v)
        if selected ~= "general" then DA:SetAuraField(selected, "alpha", v / 100); DA:RefreshConfigUI() end
    end)
    slWarn, y = makeSlider(pLook, "Warn at (sec)", y, 1, 8, 1, "%ds", function(v)
        if selected ~= "general" then DA:SetAuraField(selected, "warnAt", v); DA:RefreshConfigUI() end
    end)

    y = makeSection(pLook, "Display", y)
    local cbGlow, cbIcon, cbText, cbGrad, cbRev, cbMir, cbMine
    local unitRow, unitBtns = nil, {}
    unitRow, y = makeRow(pLook, "Track on unit", y)
    local unitDefs = {
        { id = "player", label = "Player" },
        { id = "target", label = "Target" },
        { id = "focus",  label = "Focus (Tank)" },
    }
    for i = 1, #unitDefs do
        local ud = unitDefs[i]
        local ub = makeFlatBtn(unitRow, (i == 3) and 86 or 60, 22, ud.label, function()
            if selected ~= "general" then
                DA:SetAuraField(selected, "unit", ud.id)
                DA:RefreshAll()
                DA:RefreshConfigUI()
            end
        end)
        ub:SetPoint("LEFT", CX + (i - 1) * 66, 0)
        unitBtns[ud.id] = ub
    end
    cbMine, y = makeCheck(pLook, "Only my buffs/HoTs", y, function(v)
        if selected ~= "general" then DA:SetAuraField(selected, "mineOnly", v); DA:RefreshAll(); DA:RefreshConfigUI() end
    end)

    cbGlow, y = makeCheck(pLook, "Show glow", y, function(v)
        if selected ~= "general" then DA:SetAuraField(selected, "showGlow", v); DA:RefreshConfigUI() end
    end)
    cbIcon, y = makeCheck(pLook, "Show skill icon", y, function(v)
        if selected ~= "general" then DA:SetAuraField(selected, "showIcon", v); DA:RefreshConfigUI() end
    end)
    cbText, y = makeCheck(pLook, "Show timer text", y, function(v)
        if selected ~= "general" then DA:SetAuraField(selected, "showText", v); DA:RefreshConfigUI() end
    end)
    cbGrad, y = makeCheck(pLook, "Color gradient", y, function(v)
        if selected ~= "general" then DA:SetAuraField(selected, "gradient", v); DA:RefreshConfigUI() end
    end)
    cbRev, y = makeCheck(pLook, "Reverse fill", y, function(v)
        if selected ~= "general" then DA:SetAuraField(selected, "reverse", v); DA:RefreshConfigUI() end
    end)
    cbMir, y = makeCheck(pLook, "Auto mirror left/right", y, function(v)
        if selected ~= "general" then DA:SetAuraField(selected, "autoMirror", v); DA:RefreshConfigUI() end
    end)

    local _, lookEndY = makeBtn(pLook, "Copy to all", y, "Apply style to all auras", function()
        if selected ~= "general" then DA:ApplyAuraCfgToAll(selected); DA:RefreshConfigUI() end
    end)
    y = lookEndY

    ----------------------------------------------------------------------
    -- TAB: POSITION (1:1 com o print do MageProcs!)
    ----------------------------------------------------------------------
    local pPos = pages.pos
    y = -6
    y = makeSection(pPos, "Place", y)
    local posUnlockBtn
    posUnlockBtn, y = makeBtn(pPos, "On screen", y, "Place the alerts", function()
        DA.unlocked = not DA.unlocked; DA:ApplyLayout(); DA:RefreshConfigUI()
    end)

    local slPosX, slPosY
    slPosX, y = makeSlider(pPos, "Across", y, -500, 500, 1, "%d", function(v)
        if selected ~= "general" then
            local cur = DevilAuraDB.positions[selected] or { x = 0, y = -20 }
            DevilAuraDB.positions[selected] = { x = v, y = cur.y }
            DA:ApplyLayout()
        end
    end)
    slPosY, y = makeSlider(pPos, "Up and down", y, -400, 400, 1, "%d", function(v)
        if selected ~= "general" then
            local cur = DevilAuraDB.positions[selected] or { x = 0, y = -20 }
            DevilAuraDB.positions[selected] = { x = cur.x, y = v }
            DA:ApplyLayout()
        end
    end)

    local _, nextYp = makeBtn(pPos, "", y, "Default place for this alert", function()
        if selected ~= "general" then DevilAuraDB.positions[selected] = nil; DA:ApplyLayout(); DA:RefreshConfigUI() end
    end)
    y = nextYp

    y = makeSection(pPos, "Try it", y)
    local _, tryY1 = makeBtn(pPos, "Preview", y, "Test this alert", function()
        if selected ~= "general" then
            DA.testOnlyId = selected
            DA.testUntil = GetTime() + 12
            DA:EnsureUpdaterRunning()
            DA:Print("Testando alerta por 12s.")
        end
    end)
    local _, tryY2 = makeBtn(pPos, "", tryY1, "Test every alert that is on", function()
        DA.testOnlyId = nil
        DA.testUntil = GetTime() + 12
        DA:EnsureUpdaterRunning()
        DA:Print("Testando todas as auras ativas por 12s.")
    end)
    local _, tryY3 = makeBtn(pPos, "", tryY2, "Stop test", function()
        DA.testOnlyId = nil
        DA.testUntil = 0
        DA.unlocked = false
        DA:ApplyLayout()
        DA:EnsureUpdaterRunning()
        DA:RefreshConfigUI()
        DA:Print("Preview parado.")
    end)
    y = tryY3

    local delBtn
    delBtn, y = makeBtn(pPos, "Remove custom aura", y, "Delete aura", function()
        if selected ~= "general" then
            DA:RemoveCustomSpell(selected)
            selected = "general"; activeTab = "gen_main"
            DA:RefreshConfigUI()
        end
    end)
    local delRow = delBtn:GetParent()

    local posInfo = pPos:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    posInfo:SetPoint("TOPLEFT", 24, y - 6)
    posInfo:SetTextColor(unpack(MUTED))

    ----------------------------------------------------------------------
    -- TAB: GENERAL
    ----------------------------------------------------------------------
    local pGen = pages.gen_main
    y = -6
    y = makeSection(pGen, "Global Controls", y)
    local gUnlockBtn
    gUnlockBtn, y = makeBtn(pGen, "Unlock all auras", y, "Destravar / Mover", function()
        DA.unlocked = not DA.unlocked; DA:ApplyLayout(); DA:RefreshConfigUI()
    end)
    local _, gY2 = makeBtn(pGen, "Reset all positions", y, "Reset all", function()
        DA:ResetAllPositions(); DA:RefreshConfigUI()
    end)
    y = gY2
    local slSpacing
    slSpacing, y = makeSlider(pGen, "Default spacing", y, 40, 280, 10, "%dpx", function(v)
        DevilAuraDB.spacing = v; DA:ApplyLayout(); DA:RefreshConfigUI()
    end)

    ----------------------------------------------------------------------
    -- TAB: ADD A BUFF
    ----------------------------------------------------------------------
    local pAdd = pages.gen_add
    y = -6
    y = makeSection(pAdd, "Add a custom buff (any class)", y)

    local addHint = pAdd:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    addHint:SetPoint("TOPLEFT", 24, y)
    addHint:SetWidth(520)
    addHint:SetJustifyH("LEFT")
    addHint:SetTextColor(unpack(MUTED))
    addHint:SetText("Type the exact spell or buff name (ex.: Mark of the Wild, Innervate, Enrage, Savage Roar, Prowl, Shield Wall, Power Word: Shield).")
    y = y - 40

    local addInput = CreateFrame("EditBox", nil, pAdd, "InputBoxTemplate")
    addInput:SetSize(290, 26)
    addInput:SetPoint("TOPLEFT", 28, y)
    addInput:SetAutoFocus(false)
    addInput:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    local addBtn = CreateFrame("Button", nil, pAdd, "UIPanelButtonTemplate")
    addBtn:SetSize(120, 26)
    addBtn:SetPoint("LEFT", addInput, "RIGHT", 10, 0)
    addBtn:SetText("+ Add buff")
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
    -- SIDEBAR ITEMS (icone esquerdo + 2 linhas + dot status!)
    ----------------------------------------------------------------------
    local sideBtns = {}
    local function getSideBtn(idx)
        if not sideBtns[idx] then
            local b = CreateFrame("Button", nil, side, "BackdropTemplate")
            b:SetSize(SIDE_W - 10, 38)
            DA:CreateBackdrop(b, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, 1)

            b.icon = b:CreateTexture(nil, "ARTWORK")
            b.icon:SetSize(28, 28)
            b.icon:SetPoint("LEFT", 6, 0)
            b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

            b.name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            b.name:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 8, -2)
            b.name:SetWidth(120)
            b.name:SetJustifyH("LEFT")

            b.sub = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            b.sub:SetPoint("BOTTOMLEFT", b.icon, "BOTTOMRIGHT", 8, 2)
            b.sub:SetWidth(120)
            b.sub:SetJustifyH("LEFT")

            b.dot = b:CreateTexture(nil, "OVERLAY")
            b.dot:SetSize(7, 7)
            b.dot:SetPoint("RIGHT", -8, 0)

            b.accentBar = b:CreateTexture(nil, "OVERLAY")
            b.accentBar:SetSize(3, 34)
            b.accentBar:SetPoint("LEFT", 0, 0)
            b.accentBar:SetColorTexture(unpack(ACCENT))
            b.accentBar:Hide()

            b:SetScript("OnClick", function(self)
                if self.selId == "new_aura" then
                    selected = "general"; activeTab = "gen_add"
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
            sideBtns[idx] = b
        end
        return sideBtns[idx]
    end

    local function styleSideBtn(b, isSelected)
        if isSelected then
            DA:CreateBackdrop(b, BG_SEL, { ACCENT[1], ACCENT[2], ACCENT[3], 0.55 }, 1)
            b.accentBar:Show()
            b.name:SetTextColor(unpack(TXT))
        else
            DA:CreateBackdrop(b, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, 1)
            b.accentBar:Hide()
            b.name:SetTextColor(0.88, 0.88, 0.94)
        end
    end

    headToggle:SetScript("OnClick", function(self)
        if selected ~= "general" then
            DevilAuraDB.enabled[selected] = self:GetChecked() and true or false
            DA:RefreshAll(); DA:RefreshConfigUI()
        end
    end)

    self.configFrame = f

    local function updatePreview(tr, cfg, r, g, b)
        local d = DA.SKINS[cfg.style] or DA.SKINS.sidebars
        local scale = (d.h > 100) and 0.62 or 0.78
        local art = (cfg.autoMirror and d.mirror) or d.fill

        pvGlow:SetSize(d.w * scale * 1.9, d.h * scale * 1.35)
        pvGlow:SetVertexColor(r, g, b)
        pvGlow:SetAlpha(cfg.showGlow and d.glowA or 0)

        if d.kind == "aura" then
            pvBar:Hide(); pvTrack:Hide()
            pvAura:SetSize(d.w * scale, d.h * scale)
            pvAura:SetTexture(art)
            pvAura:SetVertexColor(r, g, b, 0.95)
            pvAura:Show()
            pvCore:SetSize(d.w * scale * 0.78, d.h * scale * 0.78)
            pvCore:SetTexture(art)
            local lr, lg, lb = DA.LightColor(r, g, b, 0.72)
            pvCore:SetVertexColor(lr, lg, lb, 0.95)
            pvCore:Show()
        else
            pvAura:Hide()
            pvCore:Hide()
            pvTrack:SetSize(d.w * scale, d.h * scale)
            pvTrack:SetTexture(art)
            pvTrack:SetVertexColor(r * 0.55, g * 0.55, b * 0.55)
            pvTrack:SetAlpha(d.track)
            pvTrack:Show()

            pvBar:SetSize(d.w * scale, d.h * scale)
            pvBar:SetOrientation(d.vertical and "VERTICAL" or "HORIZONTAL")
            pvBar:SetStatusBarTexture(art)
            pvBar:SetValue(0.72)
            pcall(pvBar.SetReverseFill, pvBar, cfg.reverse)
            local tex = pvBar:GetStatusBarTexture()
            if tex then tex:SetVertexColor(r, g, b) end
            pvBar:Show()
        end

        pvTimer:ClearAllPoints()
        if d.text == "below" then
            pvTimer:SetPoint("TOP", pvBox, "CENTER", 0, -(d.h * scale) * 0.5 - 2)
        else
            pvTimer:SetPoint("CENTER", pvBox, "CENTER", 0, 6)
        end
        pvTimer:SetTextColor(DA.LightColor(r, g, b, 0.72))
        pvTimer:SetShown(cfg.showText)

        pvIcon:SetTexture(tr.fallbackIcon)
        pvIcon:ClearAllPoints()
        if cfg.style == "bar" then
            pvIcon:SetPoint("RIGHT", pvBar, "LEFT", -6, 0)
        elseif d.kind == "aura" then
            pvIcon:SetPoint("CENTER", pvAura, "CENTER", 0, 0)
        else
            pvIcon:SetPoint("BOTTOM", pvBar, "TOP", 0, 4)
        end
        pvIcon:SetShown(cfg.showIcon)
    end

    function DA:RefreshConfigUI()
        if not f:IsShown() then return end

        local sy = -8
        local idx = 1

        -- General item
        local gb = getSideBtn(idx); idx = idx + 1
        gb.selId = "general"
        gb.icon:SetTexture(134400)
        gb.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        gb.name:SetText("General")
        gb.sub:SetText("Whole addon")
        gb.dot:Hide()
        gb:ClearAllPoints(); gb:SetPoint("TOPLEFT", 5, sy); sy = sy - 44
        styleSideBtn(gb, selected == "general")
        gb:Show()

        -- Section header
        if not side.auraHdr then
            side.auraHdr = side:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            side.auraHdr:SetPoint("TOPLEFT", 10, -54)
            side.auraHdr:SetText("Tracked Auras")
        end
        sy = -68

        for i = 1, #DA.trackedList do
            local tr = DA.trackedList[i]
            local b = getSideBtn(idx); idx = idx + 1
            b.selId = tr.id
            b.icon:SetTexture(tr.fallbackIcon)
            b.name:SetText(tr.label)
            local uCfg = DA:GetAuraCfg(tr.id)
            local uTag = (uCfg.unit == "focus" and "Focus") or (uCfg.unit == "target" and "Target") or "Player"
            b.sub:SetText((tr.sub or "Buff") .. " · " .. uTag)
            local r, g, bl = DA:GetAuraColor(tr)
            if DevilAuraDB.enabled[tr.id] then
                b.dot:SetColorTexture(GOOD[1], GOOD[2], GOOD[3], 1)
            else
                b.dot:SetColorTexture(0.4, 0.4, 0.45, 0.6)
            end
            b.dot:Show()
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", 5, sy); sy = sy - 40
            styleSideBtn(b, selected == tr.id)
            b:Show()
        end

        -- Bottom "+ Add a buff" button (exatamente como no print!)
        local nb = getSideBtn(idx); idx = idx + 1
        nb.selId = "new_aura"
        nb.icon:SetTexture("Interface\\PaperDollInfoFrame\\Character-Plus")
        nb.name:SetText("Add a buff")
        local nCustom = DevilAuraDB.customSpells and #DevilAuraDB.customSpells or 0
        nb.sub:SetText("Your own alerts: " .. nCustom)
        nb.dot:Hide()
        nb:ClearAllPoints(); nb:SetPoint("BOTTOMLEFT", 5, 8)
        styleSideBtn(nb, selected == "general" and activeTab == "gen_add")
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
            b:SetPoint("LEFT", tabBar, "LEFT", 6 + (i - 1) * 112, 0)
            setFlatActive(b, activeTab == td.id)
            b:Show()
        end
        if pages[activeTab] then pages[activeTab]:Show() end

        -- Header controls
        local unlockText = DA.unlocked and "Lock positions" or "Destravar / Mover"
        headMoveBtn.label:SetText(unlockText); setFlatActive(headMoveBtn, DA.unlocked)
        posUnlockBtn:SetText(unlockText)
        gUnlockBtn:SetText(unlockText)

        if isGen then
            headIcon:SetTexture(136081)
            headTitle:SetText("General")
            headSub:SetText(#DA.trackedList .. " tracked auras  ·  /da")
            headToggle:Hide(); headToggleLbl:Hide()
            slSpacing:SetValue(DevilAuraDB.spacing or 128)
            updatePreview(DA.trackedList[1], DA:GetAuraCfg(DA.trackedList[1].id), DA:GetAuraColor(DA.trackedList[1]))
        else
            local tr = curTracked()
            local cfg = DA:GetAuraCfg(tr.id)
            local r, g, bl = DA:GetAuraColor(tr)
            headIcon:SetTexture(tr.fallbackIcon)
            headTitle:SetText(tr.label)
            headSub:SetText(tr.sub or "Buff tracker")
            headToggle:Show(); headToggleLbl:Show()
            headToggle:SetChecked(DevilAuraDB.enabled[tr.id] and true or false)

            -- Atualiza miniaturas dos 20 cards com a cor atual da aura!
            for id, card in pairs(gridBtns) do
                local isSel = (cfg.style == id)
                card.selected = isSel
                if isSel then
                    DA:CreateBackdrop(card, BG_SEL, ACCENT, 2)
                    card.lbl:SetTextColor(unpack(TXT))
                else
                    DA:CreateBackdrop(card, BG_CARD, BORDER, 1)
                    card.lbl:SetTextColor(unpack(MUTED))
                end
                card.thumb:SetVertexColor(r, g, bl, 0.92)
                if card.thumbR then card.thumbR:SetVertexColor(r, g, bl, 0.92) end
            end

            delRow:SetShown(not tr.builtin)
            for uid, ub in pairs(unitBtns) do setFlatActive(ub, cfg.unit == uid) end
            cbMine:SetChecked(cfg.mineOnly)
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
            slPosX:SetValue(sv and sv.x or 0)
            slPosY:SetValue(sv and sv.y or -20)
            posInfo:SetText(sv and ("Saved position: X = " .. sv.x .. ", Y = " .. sv.y) or "Position: default (drag or use sliders)")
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
