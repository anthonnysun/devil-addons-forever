local ADDON_NAME = ...
local DLT = {}
_G.DevilLootToast = DLT

DLT.VERSION = "1.0.1"

local CARD_W, CARD_H, CARD_GAP = 252, 44, 6
local MAX_POOL = 10

local anchorFrame
local configFrame
local pool = {}
local activeList = {}
local unlocked = false

local isSecret = issecretvalue or function() return false end
local function plain(v)
    if v == nil or isSecret(v) then return nil end
    return v
end

local DEFAULTS = {
    priceMode = "best",   -- "vendor" | "ah" | "de" | "best"
    showTag = true,       -- mostra tag V / AH / DE ao lado do preco
    maxCards = 5,         -- 3 .. 10
    duration = 4.0,       -- 2.0 .. 10.0 segundos
    growUp = false,       -- false = cresce pra baixo, true = cresce pra cima
    scale = 1.0,          -- 0.70 .. 1.50
    minQuality = 0,       -- 0 = cinza+, 1 = branco+, 2 = verde+, 3 = azul+
    pos = nil,            -- { x, y }
}

local QUALITY_COLORS = {
    [0] = { 0.62, 0.62, 0.62 }, -- Poor (Cinza)
    [1] = { 0.96, 0.96, 0.96 }, -- Common (Branco)
    [2] = { 0.12, 0.95, 0.18 }, -- Uncommon (Verde)
    [3] = { 0.00, 0.48, 0.98 }, -- Rare (Azul)
    [4] = { 0.68, 0.22, 0.96 }, -- Epic (Roxo)
    [5] = { 1.00, 0.50, 0.00 }, -- Legendary (Laranja)
}
local QUALITY_LABELS = {
    [0] = "Cinza+",
    [1] = "Branco+",
    [2] = "Verde+",
    [3] = "Azul+",
}
local PRICE_MODE_LABELS = {
    vendor = "Vendor (NPC)",
    ah     = "Auction House",
    de     = "Desencantar (DE)",
    best   = "Melhor (AH/DE/V)",
}

local function mergeDefaults(target, defaults)
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            if type(target[k]) ~= "table" then target[k] = {} end
            mergeDefaults(target[k], v)
        elseif target[k] == nil then
            target[k] = v
        end
    end
end

local function say(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cFFB880FF[DevilLootToast]|r " .. tostring(msg))
    end
end

local function fontPath()
    if GameFontNormal and GameFontNormal.GetFont then
        local ok, f = pcall(GameFontNormal.GetFont, GameFontNormal)
        if ok and type(f) == "string" then return f end
    end
    return "Fonts\\FRIZQT__.TTF"
end

local function formatMoney(copper)
    if not copper or copper <= 0 then
        return "|cff8888880c|r"
    end
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = math.floor(copper % 100)
    if g > 0 then
        return string.format("|cffffd700%dg|r |cffc7c7cf%ds|r", g, s)
    elseif s > 0 then
        return string.format("|cffc7c7cf%ds|r |cffeda55f%dc|r", s, c)
    else
        return string.format("|cffeda55f%dc|r", c)
    end
end

local function createBackdrop(frame, bg, border)
    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
        insets = { left = 0, right = 0, top = 0, bottom = 0 },
    })
    if bg then frame:SetBackdropColor(unpack(bg)) end
    if border then frame:SetBackdropBorderColor(unpack(border)) end
end

-------------------------------------------------------------------------------
--  Consulta de preco (Auctionator.API.v1 + fallback sellPrice)
-------------------------------------------------------------------------------
local function getItemIcon(link, itemID, cachedTex)
    if cachedTex and cachedTex ~= 134400 then return cachedTex end
    local target = itemID or link
    if target then
        if C_Item and C_Item.GetItemIconByID then
            local ok, ic = pcall(C_Item.GetItemIconByID, target)
            if ok and ic and ic ~= 134400 then return ic end
        end
        if GetItemIcon then
            local ok, ic = pcall(GetItemIcon, target)
            if ok and ic and ic ~= 134400 then return ic end
        end
        if C_Item and C_Item.GetItemInfoInstant then
            local ok, _, _, _, _, ic = pcall(C_Item.GetItemInfoInstant, target)
            if ok and ic and ic ~= 134400 then return ic end
        elseif GetItemInfoInstant then
            local ok, _, _, _, _, ic = pcall(GetItemInfoInstant, target)
            if ok and ic and ic ~= 134400 then return ic end
        end
    end
    return 134400
end

local function queryAuctionator(fnLink, fnID, link, itemID)
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if not api then return nil end
    if link and api[fnLink] then
        local ok, price = pcall(api[fnLink], "DevilLootToast", link)
        if ok and type(price) == "number" and price > 0 then return price end
    end
    if itemID and api[fnID] then
        local ok, price = pcall(api[fnID], "DevilLootToast", itemID)
        if ok and type(price) == "number" and price > 0 then return price end
    end
    return nil
end

local function resolvePrice(link, itemID, sellPrice, count)
    local mode = (DevilLootToastDB and DevilLootToastDB.priceMode) or "best"
    local qty = count or 1

    local vUnit = queryAuctionator("GetVendorPriceByItemLink", "GetVendorPriceByItemID", link, itemID)
        or ((type(sellPrice) == "number" and sellPrice > 0) and sellPrice or 0)
    local vTotal = vUnit * qty

    if mode == "vendor" then
        return vTotal, "|cfffbbf24V|r"
    end

    local ahUnit = queryAuctionator("GetAuctionPriceByItemLink", "GetAuctionPriceByItemID", link, itemID) or 0
    local ahTotal = ahUnit * qty
    if mode == "ah" then
        return ahTotal, "|cff60a5faAH|r"
    end

    local deUnit = queryAuctionator("GetDisenchantPriceByItemLink", "GetDisenchantPriceByItemID", link, itemID) or 0
    local deTotal = deUnit * qty
    if mode == "de" then
        return deTotal, "|cffc084fcDE|r"
    end

    -- mode == "best"
    local best, tag = vTotal, "|cfffbbf24V|r"
    if ahTotal > best then best, tag = ahTotal, "|cff60a5faAH|r" end
    if deTotal > best then best, tag = deTotal, "|cffc084fcDE|r" end
    return best, tag
end

-------------------------------------------------------------------------------
--  Layout & Pool de cards com AnimationGroup nativo (ZERO custo OnUpdate!)
-------------------------------------------------------------------------------
local function layoutCards()
    if not anchorFrame then return end
    local growUp = DevilLootToastDB and DevilLootToastDB.growUp
    for i = 1, #activeList do
        local card = activeList[i]
        card:ClearAllPoints()
        if growUp then
            card:SetPoint("BOTTOMLEFT", anchorFrame, "BOTTOMLEFT", 0, (i - 1) * (CARD_H + CARD_GAP))
        else
            card:SetPoint("TOPLEFT", anchorFrame, "TOPLEFT", 0, -(i - 1) * (CARD_H + CARD_GAP))
        end
    end
end

local function releaseCard(card)
    for i = #activeList, 1, -1 do
        if activeList[i] == card then
            table.remove(activeList, i)
            break
        end
    end
    card:Hide()
    card:SetAlpha(1)
    card.link = nil
    card.itemID = nil
    card.qty = nil
    layoutCards()
end

local function createCard()
    local fp = fontPath()
    local card = CreateFrame("Frame", nil, anchorFrame, "BackdropTemplate")
    card:SetSize(CARD_W, CARD_H)
    createBackdrop(card, { 0.04, 0.04, 0.06, 0.92 }, { 0.24, 0.24, 0.28, 0.95 })
    card:Hide()

    -- Barrinha lateral vertical na cor da raridade (igual ao print!)
    local stripe = card:CreateTexture(nil, "ARTWORK")
    stripe:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
    stripe:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 1, 1)
    stripe:SetWidth(4)
    stripe:SetColorTexture(0.96, 0.96, 0.96, 1)
    card.stripe = stripe

    -- Icone quadrado limpo
    local icon = card:CreateTexture(nil, "ARTWORK")
    icon:SetSize(30, 30)
    icon:SetPoint("LEFT", stripe, "RIGHT", 6, 0)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    card.icon = icon

    -- Nome do item
    local name = card:CreateFontString(nil, "OVERLAY")
    name:SetFont(fp, 12, "OUTLINE")
    name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 8, -1)
    name:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, -1)
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    card.name = name

    -- Preco (ouro/prata/cobre)
    local price = card:CreateFontString(nil, "OVERLAY")
    price:SetFont(fp, 11, "OUTLINE")
    price:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 8, 2)
    price:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -8, 2)
    price:SetJustifyH("LEFT")
    card.price = price

    -- AnimationGroup nativo (fade-in -> hold -> fade-out) ZERO OnUpdate!
    local ag = card:CreateAnimationGroup()
    local fadeIn = ag:CreateAnimation("Alpha")
    fadeIn:SetOrder(1)
    fadeIn:SetFromAlpha(0)
    fadeIn:SetToAlpha(1)
    fadeIn:SetDuration(0.18)

    local fadeOut = ag:CreateAnimation("Alpha")
    fadeOut:SetOrder(2)
    fadeOut:SetFromAlpha(1)
    fadeOut:SetToAlpha(0)
    fadeOut:SetDuration(0.65)
    fadeOut:SetStartDelay(4.0)

    ag:SetScript("OnFinished", function()
        releaseCard(card)
    end)

    card.ag = ag
    card.fadeOut = fadeOut
    return card
end

local function acquireCard()
    -- Procura um card livre no pool
    for i = 1, #pool do
        if not pool[i]:IsShown() then
            return pool[i]
        end
    end
    if #pool < MAX_POOL then
        local c = createCard()
        pool[#pool + 1] = c
        return c
    end
    -- Se o pool esta cheio, reaproveita o card mais antigo (final da lista)
    local oldest = activeList[#activeList]
    if oldest then
        oldest.ag:Stop()
        releaseCard(oldest)
        return oldest
    end
    return pool[1]
end

local function enforceMaxCards()
    local maxC = (DevilLootToastDB and DevilLootToastDB.maxCards) or 5
    while #activeList > maxC do
        local oldest = activeList[#activeList]
        if oldest then
            oldest.ag:Stop()
            releaseCard(oldest)
        else
            break
        end
    end
end

function DLT:ShowToast(nameText, iconTex, quality, totalCopper, srcTag, count, link, itemID)
    if not anchorFrame or not DevilLootToastDB then return end
    local q = quality or 1
    local qc = QUALITY_COLORS[q] or QUALITY_COLORS[1]

    local card = acquireCard()
    card.link = link
    card.itemID = itemID
    card.qty = count or 1
    card.stripe:SetColorTexture(qc[1], qc[2], qc[3], 1)
    card.icon:SetTexture(getItemIcon(link, itemID, iconTex))

    local displayName = nameText or "Item"
    if count and count > 1 then
        displayName = displayName .. " |cffccccccx" .. count .. "|r"
    end
    card.name:SetText(displayName)
    card.name:SetTextColor(qc[1], qc[2], qc[3])

    local moneyStr = formatMoney(totalCopper)
    if DevilLootToastDB.showTag and srcTag then
        card.price:SetText(moneyStr .. "  " .. srcTag)
    else
        card.price:SetText(moneyStr)
    end

    local dur = DevilLootToastDB.duration or 4.0
    card.fadeOut:SetStartDelay(dur)

    -- Insere no topo (indice 1) ou final conforme preferencia
    table.insert(activeList, 1, card)
    enforceMaxCards()
    layoutCards()

    card:SetAlpha(0)
    card:Show()
    card.ag:Stop()
    card.ag:Play()
end

-------------------------------------------------------------------------------
--  Parser de CHAT_MSG_LOOT (seguro contra secret values no WoW: Forever)
-------------------------------------------------------------------------------
local function handleLootMessage(msg)
    msg = plain(msg)
    if type(msg) ~= "string" then return end

    -- Extrai o itemLink e a quantidade looteada
    local link = msg:match("(|c%x+|Hitem:.-|h%[.-%]|h|r)") or msg:match("(|Hitem:.-|h%[.-%]|h)")
    if not link then return end

    -- Ignora loot de outros membros do grupo (em ptBR e enUS)
    if msg:find("^You receive loot:") or msg:find("^You receive item:")
        or msg:find("^Você recebe o saque:") or msg:find("^Você recebe o item:")
        or msg:find("^You create:") or msg:find("^Você cria:") then
        -- e nosso!
    else
        -- Fallback: se nao tiver "receives/recebe" de outro nome, aceita apenas se tiver "You"/"Você"
        if not msg:find("^You ") and not msg:find("^Você ") then
            return
        end
    end

    local qty = tonumber(msg:match("x(%d+)")) or 1
    local itemID = tonumber(link:match("item:(%d+)"))
    local name, _, quality, _, _, _, _, _, _, tex, sellPrice =
        (C_Item and C_Item.GetItemInfo) and C_Item.GetItemInfo(link) or GetItemInfo(link)

    -- Busca icone imediatamente mesmo quando GetItemInfo ainda nao esta em cache
    tex = getItemIcon(link, itemID, tex)
    if not name and itemID and C_Item and C_Item.RequestLoadItemDataByID then
        pcall(C_Item.RequestLoadItemDataByID, itemID)
    end

    local q = quality or 1
    if q < (DevilLootToastDB.minQuality or 0) then return end

    local itemName = name or link:match("%[(.-)%]") or (itemID and ("Item " .. itemID)) or "Item"
    local total, tag = resolvePrice(link, itemID, sellPrice, qty)
    DLT:ShowToast(itemName, tex, q, total, tag, qty, link, itemID)
end

local function refreshCardOnItemData(itemID)
    if #activeList == 0 then return end
    itemID = plain(itemID)
    if not itemID then return end
    for i = 1, #activeList do
        local card = activeList[i]
        if card and card.itemID == itemID and card:IsShown() then
            local name, _, quality, _, _, _, _, _, _, tex, sellPrice =
                (C_Item and C_Item.GetItemInfo) and C_Item.GetItemInfo(card.link or itemID) or GetItemInfo(card.link or itemID)
            local icon = getItemIcon(card.link, itemID, tex)
            if icon then card.icon:SetTexture(icon) end
            if quality then
                local qc = QUALITY_COLORS[quality] or QUALITY_COLORS[1]
                card.stripe:SetColorTexture(qc[1], qc[2], qc[3], 1)
                card.name:SetTextColor(qc[1], qc[2], qc[3])
            end
            if name then
                card.name:SetText((card.qty and card.qty > 1) and (name .. " |cffccccccx" .. card.qty .. "|r") or name)
            end
            if sellPrice then
                local total, tag = resolvePrice(card.link, itemID, sellPrice, card.qty or 1)
                local moneyStr = formatMoney(total)
                card.price:SetText((DevilLootToastDB.showTag and tag) and (moneyStr .. "  " .. tag) or moneyStr)
            end
        end
    end
end

-------------------------------------------------------------------------------
--  Anchor arrastavel
-------------------------------------------------------------------------------
local function saveAnchorPos()
    if not anchorFrame then return end
    local eff = anchorFrame:GetEffectiveScale()
    local uEff = UIParent:GetEffectiveScale()
    local cx, cy = anchorFrame:GetCenter()
    local ux, uy = UIParent:GetCenter()
    if cx and cy and ux and uy and eff and eff > 0 and uEff and uEff > 0 then
        DevilLootToastDB.pos = {
            x = math.floor((cx - (ux * uEff / eff)) + 0.5),
            y = math.floor((cy - (uy * uEff / eff)) + 0.5),
        }
    end
end

local function createAnchor()
    if anchorFrame then return anchorFrame end
    local f = CreateFrame("Frame", "DevilLootToastAnchor", UIParent, "BackdropTemplate")
    f:SetSize(CARD_W, CARD_H)
    f:SetFrameStrata("MEDIUM")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    createBackdrop(f, { 0.08, 0.08, 0.12, 0.0 }, { 0.68, 0.46, 0.96, 0.0 })

    local tag = f:CreateFontString(nil, "OVERLAY")
    tag:SetFont(fontPath(), 11, "OUTLINE")
    tag:SetPoint("CENTER")
    tag:SetText("|cFFB880FFDevilLootToast|r — Arraste aqui")
    tag:Hide()
    f.tag = tag

    f:SetScript("OnDragStart", function(self)
        if unlocked then self:StartMoving() end
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        saveAnchorPos()
    end)

    local pos = DevilLootToastDB and DevilLootToastDB.pos
    if pos and pos.x and pos.y then
        f:SetPoint("CENTER", UIParent, "CENTER", pos.x, pos.y)
    else
        f:SetPoint("LEFT", UIParent, "LEFT", 36, 40)
    end
    f:SetScale((DevilLootToastDB and DevilLootToastDB.scale) or 1.0)

    anchorFrame = f
    return f
end

local function setUnlocked(state)
    unlocked = state and true or false
    if not anchorFrame then createAnchor() end
    anchorFrame:EnableMouse(unlocked)
    if unlocked then
        anchorFrame:SetBackdropColor(0.10, 0.08, 0.16, 0.55)
        anchorFrame:SetBackdropBorderColor(0.68, 0.46, 0.96, 0.95)
        anchorFrame.tag:Show()
    else
        anchorFrame:SetBackdropColor(0, 0, 0, 0)
        anchorFrame:SetBackdropBorderColor(0, 0, 0, 0)
        anchorFrame.tag:Hide()
    end
end

function DLT:TestToasts()
    self:ShowToast("Heavy Junkbox",   getItemIcon(nil, 16885), 0, 787,    "|cfffbbf24V|r",  1, nil, 16885)
    self:ShowToast("Tiger Meat",      getItemIcon(nil, 12202), 1, 715,    "|cfffbbf24V|r",  1, nil, 12202)
    self:ShowToast("Frostsaber E'ko", getItemIcon(nil, 12430), 2, 1919,   "|cff60a5faAH|r", 2, nil, 12430)
    self:ShowToast("Black Lotus",     getItemIcon(nil, 13468), 3, 450000, "|cff60a5faAH|r", 1, nil, 13468)
end

-------------------------------------------------------------------------------
--  Janela de Configuracoes (/dlt)
-------------------------------------------------------------------------------
local function makeBtn(parent, text, w, h, onClick)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w, h)
    createBackdrop(b, { 0.13, 0.13, 0.18, 0.96 }, { 0.36, 0.34, 0.48, 0.92 })
    local fs = b:CreateFontString(nil, "OVERLAY")
    fs:SetFont(fontPath(), 11, "OUTLINE")
    fs:SetPoint("CENTER")
    fs:SetText(text)
    b.label = fs
    b:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(0.72, 0.50, 1.0, 1) end)
    b:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(0.36, 0.34, 0.48, 0.92) end)
    b:SetScript("OnClick", onClick)
    return b
end

local function toggleConfig()
    if not configFrame then
        local f = CreateFrame("Frame", "DevilLootToastConfig", UIParent, "BackdropTemplate")
        f:SetSize(300, 290)
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        f:SetFrameStrata("DIALOG")
        f:SetMovable(true)
        f:SetClampedToScreen(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        createBackdrop(f, { 0.05, 0.05, 0.07, 0.96 }, { 0.42, 0.36, 0.56, 0.95 })

        local title = f:CreateFontString(nil, "OVERLAY")
        title:SetFont(fontPath(), 14, "OUTLINE")
        title:SetPoint("TOPLEFT", 14, -12)
        title:SetText("|cFFB880FFDevilLootToast|r |cff888888v" .. DLT.VERSION .. "|r")

        local close = makeBtn(f, "X", 22, 20, function() f:Hide() end)
        close:SetPoint("TOPRIGHT", -8, -8)

        local modeOrder = { "best", "ah", "vendor", "de" }
        local modeBtn = makeBtn(f, "", 272, 24, function(self)
            local cur = DevilLootToastDB.priceMode or "best"
            local nextMode = modeOrder[1]
            for i = 1, #modeOrder do
                if modeOrder[i] == cur then
                    nextMode = modeOrder[(i % #modeOrder) + 1]
                    break
                end
            end
            DevilLootToastDB.priceMode = nextMode
            self.label:SetText("Preco: |cFFB880FF" .. PRICE_MODE_LABELS[nextMode] .. "|r")
        end)
        modeBtn:SetPoint("TOPLEFT", 14, -44)

        local tagBtn = makeBtn(f, "", 272, 22, function(self)
            DevilLootToastDB.showTag = not DevilLootToastDB.showTag
            self.label:SetText("Mostrar tag (V/AH/DE): " .. (DevilLootToastDB.showTag and "|cff4ade80ON|r" or "|cfff59e0bOFF|r"))
        end)
        tagBtn:SetPoint("TOPLEFT", 14, -74)

        local qBtn = makeBtn(f, "", 272, 22, function(self)
            local q = ((DevilLootToastDB.minQuality or 0) + 1) % 4
            DevilLootToastDB.minQuality = q
            self.label:SetText("Raridade minima: |cFFB880FF" .. (QUALITY_LABELS[q] or "Cinza+") .. "|r")
        end)
        qBtn:SetPoint("TOPLEFT", 14, -102)

        local durBtn = makeBtn(f, "", 132, 22, function(self)
            local d = (DevilLootToastDB.duration or 4.0) + 1.0
            if d > 8.0 then d = 2.0 end
            DevilLootToastDB.duration = d
            self.label:SetText(string.format("Tempo: |cFFB880FF%.0fs|r", d))
        end)
        durBtn:SetPoint("TOPLEFT", 14, -130)

        local maxBtn = makeBtn(f, "", 134, 22, function(self)
            local m = (DevilLootToastDB.maxCards or 5) + 1
            if m > 10 then m = 3 end
            DevilLootToastDB.maxCards = m
            self.label:SetText("Max cards: |cFFB880FF" .. m .. "|r")
        end)
        maxBtn:SetPoint("LEFT", durBtn, "RIGHT", 6, 0)

        local growBtn = makeBtn(f, "", 132, 22, function(self)
            DevilLootToastDB.growUp = not DevilLootToastDB.growUp
            layoutCards()
            self.label:SetText("Direcao: |cFFB880FF" .. (DevilLootToastDB.growUp and "Cima" or "Baixo") .. "|r")
        end)
        growBtn:SetPoint("TOPLEFT", 14, -158)

        local scaleBtn = makeBtn(f, "", 134, 22, function(self)
            local sc = (DevilLootToastDB.scale or 1.0) + 0.1
            if sc > 1.51 then sc = 0.8 end
            DevilLootToastDB.scale = math.floor(sc * 10 + 0.5) / 10
            if anchorFrame then anchorFrame:SetScale(DevilLootToastDB.scale) end
            self.label:SetText(string.format("Escala: |cFFB880FF%d%%|r", math.floor(DevilLootToastDB.scale * 100 + 0.5)))
        end)
        scaleBtn:SetPoint("LEFT", growBtn, "RIGHT", 6, 0)

        local moveBtn = makeBtn(f, "Destravar / Mover", 272, 26, function(self)
            setUnlocked(not unlocked)
            self.label:SetText(unlocked and "|cff4ade80Travar Posicao|r" or "Destravar / Mover")
        end)
        moveBtn:SetPoint("TOPLEFT", 14, -196)

        local testBtn = makeBtn(f, "Testar Toasts", 132, 26, function()
            DLT:TestToasts()
        end)
        testBtn:SetPoint("TOPLEFT", 14, -230)

        local closeBottom = makeBtn(f, "Fechar", 134, 26, function() f:Hide() end)
        closeBottom:SetPoint("LEFT", testBtn, "RIGHT", 6, 0)

        f.sync = function()
            modeBtn.label:SetText("Preco: |cFFB880FF" .. (PRICE_MODE_LABELS[DevilLootToastDB.priceMode] or PRICE_MODE_LABELS.best) .. "|r")
            tagBtn.label:SetText("Mostrar tag (V/AH/DE): " .. (DevilLootToastDB.showTag and "|cff4ade80ON|r" or "|cfff59e0bOFF|r"))
            qBtn.label:SetText("Raridade minima: |cFFB880FF" .. (QUALITY_LABELS[DevilLootToastDB.minQuality or 0] or "Cinza+") .. "|r")
            durBtn.label:SetText(string.format("Tempo: |cFFB880FF%.0fs|r", DevilLootToastDB.duration or 4.0))
            maxBtn.label:SetText("Max cards: |cFFB880FF" .. (DevilLootToastDB.maxCards or 5) .. "|r")
            growBtn.label:SetText("Direcao: |cFFB880FF" .. (DevilLootToastDB.growUp and "Cima" or "Baixo") .. "|r")
            scaleBtn.label:SetText(string.format("Escala: |cFFB880FF%d%%|r", math.floor((DevilLootToastDB.scale or 1.0) * 100 + 0.5)))
            moveBtn.label:SetText(unlocked and "|cff4ade80Travar Posicao|r" or "Destravar / Mover")
        end

        f:Hide()
        configFrame = f
    end

    if configFrame:IsShown() then
        configFrame:Hide()
    else
        configFrame.sync()
        configFrame:Show()
    end
end

-------------------------------------------------------------------------------
--  Boot & Comandos
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("CHAT_MSG_LOOT")
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        if type(_G.DevilLootToastDB) ~= "table" then
            _G.DevilLootToastDB = {}
        end
        mergeDefaults(_G.DevilLootToastDB, DEFAULTS)
    elseif event == "PLAYER_LOGIN" then
        createAnchor()
        say("v" .. DLT.VERSION .. " carregado! Digite |cFFB880FF/dlt|r para configurar ou testar.")
    elseif event == "CHAT_MSG_LOOT" then
        handleLootMessage(arg1)
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        refreshCardOnItemData(arg1)
    end
end)

SLASH_DEVILLOOTTOAST1 = "/dlt"
SLASH_DEVILLOOTTOAST2 = "/devilloot"
SlashCmdList["DEVILLOOTTOAST"] = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(%S*)")
    if cmd == "test" then
        DLT:TestToasts()
    elseif cmd == "unlock" then
        setUnlocked(true)
        say("Posicao |cff4ade80destravada|r! Arraste para onde quiser.")
    elseif cmd == "lock" then
        setUnlocked(false)
        say("Posicao |cfffbbf24travada|r e salva.")
    else
        toggleConfig()
    end
end
