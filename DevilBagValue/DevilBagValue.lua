local ADDON_NAME = ...
local DBV = {}
_G.DevilBagValue = DBV

DBV.VERSION = "1.2.0"

local mainFrame
local miniBtn
local rows = {}
local activeBagAnchor = nil
local hookedBagFrames = {}
local bankIsOpen = false

local DEFAULTS = {
    attached = true,     -- prende ao lado esquerdo da bag quando possivel
    autoShow = true,     -- abre/fecha junto com a bag quando presa
    showMiniBtn = true,  -- botao flutuante $ Bag
    mode = "bag",        -- "bag" | "bank" | "both"
    priceMode = "ah",    -- "ah" | "vendor" | "de" | "best"
    scale = 1.15,        -- 0.75 .. 1.60
    uncheckedByChar = {}, -- [charKey] = { [itemID] = true }
    bankByChar = {},      -- [charKey] = { [itemID] = { ... } }
    pos = nil,            -- { x, y } quando solta
    btnPos = nil,         -- { x, y } do botao flutuante
}

local function charKey()
    local name = (UnitName and UnitName("player")) or "Unknown"
    local realm = (GetRealmName and GetRealmName()) or "Realm"
    return name .. "-" .. realm
end

local function getCharUnchecked()
    DevilBagValueDB.uncheckedByChar = DevilBagValueDB.uncheckedByChar or {}
    local k = charKey()
    if type(DevilBagValueDB.uncheckedByChar[k]) ~= "table" then
        DevilBagValueDB.uncheckedByChar[k] = {}
    end
    return DevilBagValueDB.uncheckedByChar[k]
end

local function getCharBankCache()
    DevilBagValueDB.bankByChar = DevilBagValueDB.bankByChar or {}
    local k = charKey()
    if type(DevilBagValueDB.bankByChar[k]) ~= "table" then
        DevilBagValueDB.bankByChar[k] = {}
    end
    return DevilBagValueDB.bankByChar[k]
end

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
        DEFAULT_CHAT_FRAME:AddMessage("|cFFB880FF[DevilBagValue]|r " .. tostring(msg))
    end
end

local function fontPath()
    if GameFontNormal and GameFontNormal.GetFont then
        local f = GameFontNormal:GetFont()
        if type(f) == "string" then return f end
    end
    return "Fonts\\FRIZQT__.TTF"
end

local function formatGold(copper)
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

local function makeButton(parent, text, w, h, onClick)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w, h)
    createBackdrop(b, { 0.12, 0.12, 0.16, 0.96 }, { 0.36, 0.34, 0.46, 0.92 })

    local fs = b:CreateFontString(nil, "OVERLAY")
    fs:SetFont(fontPath(), 11, "OUTLINE")
    fs:SetPoint("CENTER")
    fs:SetText(text)
    b.label = fs

    b:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(0.72, 0.50, 1.0, 1)
    end)
    b:SetScript("OnLeave", function(self)
        if self.active then
            self:SetBackdropBorderColor(0.72, 0.50, 1.0, 1)
        else
            self:SetBackdropBorderColor(0.36, 0.34, 0.46, 0.92)
        end
    end)
    b:SetScript("OnClick", onClick)
    return b
end

-------------------------------------------------------------------------------
--  Leitura de precos (Auctionator + Vendor) e itens da Bag / Banco
-------------------------------------------------------------------------------
local DEFAULT_QUALITY_COLOR = { r = 1, g = 1, b = 1 }
local PRICE_MODE_LABELS = {
    ah     = "TOTAL SELECIONADO (AUCTION HOUSE)",
    vendor = "TOTAL SELECIONADO (VENDEDOR)",
    de     = "TOTAL SELECIONADO (DESENCANTAR)",
    best   = "TOTAL SELECIONADO (MELHOR OPCAO)",
}

local function getAuctionatorPrice(fnLink, fnID, link, itemID)
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if not api then return nil end
    if link and api[fnLink] then
        local ok, price = pcall(api[fnLink], "DevilBagValue", link)
        if ok and type(price) == "number" and price > 0 then
            return price
        end
    end
    if itemID and api[fnID] then
        local ok, price = pcall(api[fnID], "DevilBagValue", itemID)
        if ok and type(price) == "number" and price > 0 then
            return price
        end
    end
    return nil
end

local function getAuctionPrice(link, itemID)
    return getAuctionatorPrice("GetAuctionPriceByItemLink", "GetAuctionPriceByItemID", link, itemID)
end

local function getDisenchantPrice(link, itemID)
    return getAuctionatorPrice("GetDisenchantPriceByItemLink", "GetDisenchantPriceByItemID", link, itemID)
end

local function getVendorPrice(link, itemID, sellPrice)
    local apiPrice = getAuctionatorPrice("GetVendorPriceByItemLink", "GetVendorPriceByItemID", link, itemID)
    if apiPrice then return apiPrice end
    if type(sellPrice) == "number" and sellPrice > 0 then return sellPrice end
    return 0
end

local function itemDisplayValue(entry, priceMode)
    if priceMode == "vendor" then
        return entry.vendorTotal, entry.vendorUnit, (entry.vendorUnit > 0), "|cfffbbf24V|r"
    elseif priceMode == "de" then
        return entry.deTotal, entry.deUnit, entry.hasDE, "|cffc084fcDE|r"
    elseif priceMode == "best" then
        local best, unit, ok, tag = entry.vendorTotal, entry.vendorUnit, (entry.vendorUnit > 0), "|cfffbbf24V|r"
        if entry.hasAH and entry.ahTotal > best then
            best, unit, ok, tag = entry.ahTotal, entry.ahUnit, true, "|cff60a5faAH|r"
        end
        if entry.hasDE and entry.deTotal > best then
            best, unit, ok, tag = entry.deTotal, entry.deUnit, true, "|cffc084fcDE|r"
        end
        return best, unit, ok, tag
    else
        return entry.ahTotal, entry.ahUnit, entry.hasAH, "|cff60a5faAH|r"
    end
end

local function getBagSlots(bagID)
    if C_Container and C_Container.GetContainerNumSlots then
        local ok, n = pcall(C_Container.GetContainerNumSlots, bagID)
        return (ok and type(n) == "number") and n or 0
    elseif GetContainerNumSlots then
        local ok, n = pcall(GetContainerNumSlots, bagID)
        return (ok and type(n) == "number") and n or 0
    end
    return 0
end

local function getBagItem(bagID, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        local ok, info = pcall(C_Container.GetContainerItemInfo, bagID, slot)
        if not ok or not info or not info.hyperlink then return nil end
        return info.hyperlink, info.itemID, info.iconFileID, (info.stackCount or 1)
    elseif GetContainerItemLink then
        local ok, link = pcall(GetContainerItemLink, bagID, slot)
        if not ok or not link then return nil end
        local icon, count = GetContainerItemInfo(bagID, slot)
        local itemID = tonumber(link:match("item:(%d+)"))
        return link, itemID, icon, (count or 1)
    end
    return nil
end

local function addItemsFromContainers(byID, containerIDs)
    local foundAny = false
    for i = 1, #containerIDs do
        local bagID = containerIDs[i]
        local slots = getBagSlots(bagID)
        for slot = 1, slots do
            local link, itemID, icon, count = getBagItem(bagID, slot)
            if link and itemID then
                foundAny = true
                local entry = byID[itemID]
                if not entry then
                    local name, _, quality, _, _, _, _, _, _, tex, sellPrice =
                        (C_Item and C_Item.GetItemInfo) and C_Item.GetItemInfo(link) or GetItemInfo(link)
                    entry = {
                        itemID = itemID,
                        link = link,
                        name = name or link:match("%[(.-)%]") or ("Item " .. itemID),
                        quality = quality or 1,
                        icon = icon or tex or 134400,
                        count = 0,
                        vendorUnit = (type(sellPrice) == "number" and sellPrice > 0) and sellPrice or 0,
                    }
                    byID[itemID] = entry
                end
                entry.count = entry.count + count
            end
        end
    end
    return foundAny
end

local function getBankContainerIDs()
    local ids = { -1 } -- BANK_CONTAINER
    if Enum and Enum.BagIndex and Enum.BagIndex.Reagentbank then
        table.insert(ids, Enum.BagIndex.Reagentbank)
    else
        table.insert(ids, -3)
    end
    local numBank = (NUM_BANKBAGSLOTS or 7)
    local firstBag = (NUM_BAG_SLOTS or 4) + 1
    for i = firstBag, firstBag + numBank - 1 do
        table.insert(ids, i)
    end
    if Enum and Enum.BagIndex and Enum.BagIndex.CharacterBankTab_1 then
        for i = 0, 5 do
            table.insert(ids, Enum.BagIndex.CharacterBankTab_1 + i)
        end
    end
    return ids
end

local function captureBankCache()
    local cache = {}
    local found = addItemsFromContainers(cache, getBankContainerIDs())
    if found or bankIsOpen then
        DevilBagValueDB.bankByChar = DevilBagValueDB.bankByChar or {}
        DevilBagValueDB.bankByChar[charKey()] = cache
    end
end

local lastList = {}

local function scanItems(mode)
    local byID = {}

    local function mergeEntry(src)
        if not src or not src.itemID then return end
        local e = byID[src.itemID]
        if not e then
            local ahPrice = getAuctionPrice(src.link, src.itemID)
            local dePrice = getDisenchantPrice(src.link, src.itemID)
            local vPrice = getVendorPrice(src.link, src.itemID, src.vendorUnit)
            e = {
                itemID = src.itemID,
                link = src.link,
                name = src.name or ("Item " .. src.itemID),
                quality = src.quality or 1,
                icon = src.icon or 134400,
                count = 0,
                ahUnit = ahPrice or 0,
                hasAH = (ahPrice ~= nil),
                deUnit = dePrice or 0,
                hasDE = (dePrice ~= nil),
                vendorUnit = vPrice,
            }
            byID[src.itemID] = e
        end
        e.count = e.count + (src.count or 0)
    end

    if mode == "bag" or mode == "both" then
        local bagTemp = {}
        addItemsFromContainers(bagTemp, { 0, 1, 2, 3, 4, 5 })
        for _, v in pairs(bagTemp) do mergeEntry(v) end
    end

    if mode == "bank" or mode == "both" then
        if bankIsOpen then
            captureBankCache()
        end
        local cache = getCharBankCache()
        for _, v in pairs(cache) do mergeEntry(v) end
    end

    local priceMode = DevilBagValueDB.priceMode or "ah"
    local list = {}
    for _, entry in pairs(byID) do
        entry.ahTotal = entry.ahUnit * entry.count
        entry.deTotal = entry.deUnit * entry.count
        entry.vendorTotal = entry.vendorUnit * entry.count
        entry.sortVal = itemDisplayValue(entry, priceMode)
        table.insert(list, entry)
    end

    table.sort(list, function(a, b)
        if a.sortVal ~= b.sortVal then return a.sortVal > b.sortVal end
        if a.vendorTotal ~= b.vendorTotal then return a.vendorTotal > b.vendorTotal end
        return (a.name or "") < (b.name or "")
    end)

    lastList = list
    return list
end

local function computeTotals(list)
    local totalAH, totalDE, totalVendor, totalActive = 0, 0, 0, 0
    local selectedCount = 0
    local unchecked = getCharUnchecked()
    local priceMode = DevilBagValueDB.priceMode or "ah"

    for i = 1, #list do
        local entry = list[i]
        if not unchecked[entry.itemID] then
            selectedCount = selectedCount + 1
            if entry.hasAH then totalAH = totalAH + entry.ahTotal end
            if entry.hasDE then totalDE = totalDE + entry.deTotal end
            totalVendor = totalVendor + entry.vendorTotal
            local val = itemDisplayValue(entry, priceMode)
            totalActive = totalActive + val
        end
    end

    return totalActive, totalAH, totalDE, totalVendor, selectedCount
end

-------------------------------------------------------------------------------
--  Posicao & Escala
-------------------------------------------------------------------------------
local function applyScale()
    if not mainFrame then return end
    local sc = DevilBagValueDB.scale or 1.15
    if sc < 0.75 then sc = 0.75 elseif sc > 1.60 then sc = 1.60 end
    DevilBagValueDB.scale = sc
    mainFrame:SetScale(sc)
    if mainFrame.scaleLbl then
        mainFrame.scaleLbl:SetText(string.format("%d%%", math.floor(sc * 100 + 0.5)))
    end
end

local function applyAnchor()
    if not mainFrame then return end
    applyScale()
    mainFrame:ClearAllPoints()
    if DevilBagValueDB.attached and activeBagAnchor and activeBagAnchor:IsShown() then
        local left = activeBagAnchor:GetLeft()
        if left and left < 420 then
            mainFrame:SetPoint("TOPLEFT", activeBagAnchor, "TOPRIGHT", 6, 0)
        else
            mainFrame:SetPoint("TOPRIGHT", activeBagAnchor, "TOPLEFT", -6, 0)
        end
    elseif DevilBagValueDB.pos and DevilBagValueDB.pos.x and DevilBagValueDB.pos.y then
        mainFrame:SetPoint("CENTER", UIParent, "CENTER", DevilBagValueDB.pos.x, DevilBagValueDB.pos.y)
    else
        mainFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end

    if mainFrame.pinBtn then
        mainFrame.pinBtn.label:SetText(DevilBagValueDB.attached and "|cff4ade80Presa|r" or "|cfffbbf24Solta|r")
    end
end

local function updateModeButtons()
    if not mainFrame or not mainFrame.modeBtns then return end
    local cur = DevilBagValueDB.mode or "bag"
    for key, btn in pairs(mainFrame.modeBtns) do
        btn.active = (key == cur)
        if btn.active then
            btn:SetBackdropColor(0.28, 0.19, 0.44, 0.98)
            btn:SetBackdropBorderColor(0.72, 0.50, 1.0, 1)
        else
            btn:SetBackdropColor(0.11, 0.11, 0.15, 0.95)
            btn:SetBackdropBorderColor(0.32, 0.30, 0.42, 0.9)
        end
    end
    if mainFrame.priceBtns then
        local curP = DevilBagValueDB.priceMode or "ah"
        for key, btn in pairs(mainFrame.priceBtns) do
            btn.active = (key == curP)
            if btn.active then
                btn:SetBackdropColor(0.18, 0.32, 0.46, 0.98)
                btn:SetBackdropBorderColor(0.42, 0.78, 1.0, 1)
            else
                btn:SetBackdropColor(0.10, 0.10, 0.14, 0.95)
                btn:SetBackdropBorderColor(0.30, 0.30, 0.40, 0.9)
            end
        end
    end
end

-------------------------------------------------------------------------------
--  Linhas com Checkbox individual
-------------------------------------------------------------------------------
local function updateSummaryOnly()
    if not mainFrame then return end
    local priceMode = DevilBagValueDB.priceMode or "ah"
    local totalActive, totalAH, totalDE, totalVendor, selectedCount = computeTotals(lastList)
    mainFrame.summaryLabel:SetText("|cffaaaaaa" .. (PRICE_MODE_LABELS[priceMode] or PRICE_MODE_LABELS.ah) .. "|r")
    mainFrame.totalAHText:SetText(formatGold(totalActive))
    mainFrame.totalVendorText:SetText(
        "AH: " .. formatGold(totalAH) ..
        "  |  DE: " .. formatGold(totalDE) ..
        "  |  V: " .. formatGold(totalVendor) ..
        "  |cff888888(" .. selectedCount .. "/" .. #lastList .. ")|r"
    )
end

local function makeRow(parent, idx)
    local row = CreateFrame("Button", nil, parent, "BackdropTemplate")
    row:SetHeight(28)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -(idx - 1) * 30)
    row:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, -(idx - 1) * 30)
    createBackdrop(row, { 0.08, 0.08, 0.11, 0.92 }, { 0.22, 0.22, 0.28, 0.65 })

    local cb = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    cb:SetSize(21, 21)
    cb:SetPoint("LEFT", row, "LEFT", 2, 0)
    cb:SetScript("OnClick", function(self)
        if not row.itemID then return end
        if self:GetChecked() then
            getCharUnchecked()[row.itemID] = nil
            row:SetAlpha(1.0)
        else
            getCharUnchecked()[row.itemID] = true
            row:SetAlpha(0.42)
        end
        updateSummaryOnly()
    end)
    row.cb = cb

    local icon = row:CreateTexture(nil, "ARTWORK")
    icon:SetSize(21, 21)
    icon:SetPoint("LEFT", cb, "RIGHT", 3, 0)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.icon = icon

    local fp = fontPath()

    local name = row:CreateFontString(nil, "OVERLAY")
    name:SetFont(fp, 13, "OUTLINE")
    name:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    name:SetPoint("RIGHT", row, "RIGHT", -144, 0)
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    row.name = name

    local qty = row:CreateFontString(nil, "OVERLAY")
    qty:SetFont(fp, 12, "OUTLINE")
    qty:SetPoint("RIGHT", row, "RIGHT", -102, 0)
    qty:SetWidth(40)
    qty:SetJustifyH("RIGHT")
    row.qty = qty

    local total = row:CreateFontString(nil, "OVERLAY")
    total:SetFont(fp, 12, "OUTLINE")
    total:SetPoint("RIGHT", row, "RIGHT", -6, 0)
    total:SetWidth(94)
    total:SetJustifyH("RIGHT")
    row.total = total

    row:SetScript("OnClick", function(self)
        if not self.itemID then return end
        self.cb:Click()
    end)

    row:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(0.72, 0.50, 1.0, 0.95)
        if self.link and GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(self.link)
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(0.22, 0.22, 0.28, 0.65)
        if GameTooltip then GameTooltip:Hide() end
    end)

    return row
end

function DBV:Refresh()
    if not mainFrame then return end

    local mode = DevilBagValueDB.mode or "bag"
    updateModeButtons()

    local list = scanItems(mode)
    local content = mainFrame.content
    content:SetHeight(math.max(1, #list * 30))

    local unchecked = getCharUnchecked()
    local hasAuctionator = (Auctionator and Auctionator.API and Auctionator.API.v1) and true or false
    local anyAH = false

    for i = 1, #list do
        local entry = list[i]
        if entry.hasAH then anyAH = true end

        local row = rows[i]
        if not row then
            row = makeRow(content, i)
            rows[i] = row
        end

        row.itemID = entry.itemID
        row.link = entry.link
        row.icon:SetTexture(entry.icon)

        local qColor = (ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[entry.quality]) or DEFAULT_QUALITY_COLOR
        local priceMode = DevilBagValueDB.priceMode or "ah"
        local val, _, hasVal, srcTag = itemDisplayValue(entry, priceMode)
        row.name:SetText(entry.name)
        row.name:SetTextColor(qColor.r, qColor.g, qColor.b)
        row.qty:SetText("|cffccccccx" .. entry.count .. "|r")

        if hasVal and val > 0 then
            if priceMode == "best" then
                row.total:SetText(srcTag .. " " .. formatGold(val))
            else
                row.total:SetText(formatGold(val))
            end
        else
            row.total:SetText("|cff666666—|r")
        end

        local checked = not unchecked[entry.itemID]
        row.cb:SetChecked(checked)
        row:SetAlpha(checked and 1.0 or 0.42)
        row:Show()
    end

    for i = #list + 1, #rows do
        rows[i]:Hide()
    end

    updateSummaryOnly()

    local hasBankCache = next(getCharBankCache()) ~= nil
    if not hasAuctionator then
        mainFrame.statusText:SetText("|cfff59e0bAuctionator nao detectado.|r")
    elseif (mode == "bank" or mode == "both") and not bankIsOpen and not hasBankCache then
        mainFrame.statusText:SetText("|cfff59e0bAbra o banco uma vez para escanear.|r")
    elseif mode == "bank" and not bankIsOpen then
        mainFrame.statusText:SetText("|cff4ade80Usando banco salvo (ultimo acesso).|r")
    elseif not anyAH then
        mainFrame.statusText:SetText("|cfff59e0bSem precos. Faca um scan na AH.|r")
    else
        mainFrame.statusText:SetText("|cff4ade80Clique nos itens para marcar/desmarcar.|r")
    end
end

-------------------------------------------------------------------------------
--  Janela Principal
-------------------------------------------------------------------------------
local function createMainFrame()
    if mainFrame then return mainFrame end

    local fp = fontPath()
    local f = CreateFrame("Frame", "DevilBagValueFrame", UIParent, "BackdropTemplate")
    f:SetSize(385, 475)
    f:SetFrameStrata("HIGH")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    createBackdrop(f, { 0.04, 0.04, 0.06, 0.96 }, { 0.42, 0.36, 0.56, 0.95 })

    f:SetScript("OnDragStart", function(self)
        if not DevilBagValueDB.attached then
            self:StartMoving()
        end
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local cx, cy = self:GetCenter()
        local ux, uy = UIParent:GetCenter()
        if cx and cy and ux and uy then
            DevilBagValueDB.pos = {
                x = math.floor(cx - ux + 0.5),
                y = math.floor(cy - uy + 0.5),
            }
        end
    end)

    -- Header
    local header = CreateFrame("Frame", nil, f, "BackdropTemplate")
    header:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
    header:SetHeight(32)
    createBackdrop(header, { 0.09, 0.09, 0.13, 1 }, { 0.28, 0.25, 0.36, 1 })

    local title = header:CreateFontString(nil, "OVERLAY")
    title:SetFont(fp, 14, "OUTLINE")
    title:SetPoint("LEFT", header, "LEFT", 10, 0)
    title:SetText("|cFFB880FFDevilBagValue|r")

    local closeBtn = makeButton(header, "X", 22, 20, function() f:Hide() end)
    closeBtn:SetPoint("RIGHT", header, "RIGHT", -6, 0)

    local pinBtn = makeButton(header, "Presa", 50, 20, function()
        DevilBagValueDB.attached = not DevilBagValueDB.attached
        applyAnchor()
        say(DevilBagValueDB.attached and "Janela |cff4ade80presa na bag|r." or "Janela |cfffbbf24solta|r! Arraste para onde quiser.")
    end)
    pinBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
    f.pinBtn = pinBtn

    -- Botoes de tamanho da UI (- 115% +)
    local plusBtn = makeButton(header, "+", 20, 20, function()
        DevilBagValueDB.scale = math.min(1.60, (DevilBagValueDB.scale or 1.15) + 0.10)
        applyScale()
    end)
    plusBtn:SetPoint("RIGHT", pinBtn, "LEFT", -6, 0)

    local scaleLbl = header:CreateFontString(nil, "OVERLAY")
    scaleLbl:SetFont(fp, 11, "OUTLINE")
    scaleLbl:SetPoint("RIGHT", plusBtn, "LEFT", -4, 0)
    scaleLbl:SetWidth(36)
    scaleLbl:SetJustifyH("CENTER")
    f.scaleLbl = scaleLbl

    local minusBtn = makeButton(header, "-", 20, 20, function()
        DevilBagValueDB.scale = math.max(0.75, (DevilBagValueDB.scale or 1.15) - 0.10)
        applyScale()
    end)
    minusBtn:SetPoint("RIGHT", scaleLbl, "LEFT", -4, 0)

    -- Abas de origem: Bag | Banco | Tudo
    f.modeBtns = {}
    local tabs = {
        { key = "bag",  label = "Bag",   w = 116 },
        { key = "bank", label = "Banco", w = 116 },
        { key = "both", label = "Tudo",  w = 119 },
    }
    local tx = 10
    for i = 1, #tabs do
        local t = tabs[i]
        local tb = makeButton(f, t.label, t.w, 22, function()
            DevilBagValueDB.mode = t.key
            DBV:Refresh()
        end)
        tb:SetPoint("TOPLEFT", f, "TOPLEFT", tx, -38)
        f.modeBtns[t.key] = tb
        tx = tx + t.w + 6
    end

    -- Abas de preco: AH | Vendor | DE | Melhor
    f.priceBtns = {}
    local pTabs = {
        { key = "ah",     label = "AH",     w = 86 },
        { key = "vendor", label = "Vendor", w = 86 },
        { key = "de",     label = "DE",     w = 86 },
        { key = "best",   label = "Melhor", w = 89 },
    }
    local px = 10
    for i = 1, #pTabs do
        local pt = pTabs[i]
        local pb = makeButton(f, pt.label, pt.w, 20, function()
            DevilBagValueDB.priceMode = pt.key
            DBV:Refresh()
        end)
        pb:SetPoint("TOPLEFT", f, "TOPLEFT", px, -64)
        f.priceBtns[pt.key] = pb
        px = px + pt.w + 6
    end

    -- Card de Resumo
    local summary = CreateFrame("Frame", nil, f, "BackdropTemplate")
    summary:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -89)
    summary:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -89)
    summary:SetHeight(58)
    createBackdrop(summary, { 0.08, 0.08, 0.11, 0.96 }, { 0.26, 0.26, 0.34, 0.9 })

    local lbl = summary:CreateFontString(nil, "OVERLAY")
    lbl:SetFont(fp, 10, "OUTLINE")
    lbl:SetPoint("TOPLEFT", summary, "TOPLEFT", 10, -7)
    lbl:SetText("|cffaaaaaaTOTAL SELECIONADO (AUCTION HOUSE)|r")
    f.summaryLabel = lbl

    local totAH = summary:CreateFontString(nil, "OVERLAY")
    totAH:SetFont(fp, 20, "OUTLINE")
    totAH:SetPoint("TOPLEFT", summary, "TOPLEFT", 10, -22)
    f.totalAHText = totAH

    local totV = summary:CreateFontString(nil, "OVERLAY")
    totV:SetFont(fp, 10, "OUTLINE")
    totV:SetPoint("BOTTOMLEFT", summary, "BOTTOMLEFT", 10, 6)
    f.totalVendorText = totV

    local refreshBtn = makeButton(summary, "Atualizar", 70, 22, function()
        DBV:Refresh()
    end)
    refreshBtn:SetPoint("TOPRIGHT", summary, "TOPRIGHT", -8, -8)

    -- Barra de acoes rapidas
    local allBtn = makeButton(f, "Marcar Todos", 110, 22, function()
        local uc = getCharUnchecked()
        for i = 1, #lastList do
            uc[lastList[i].itemID] = nil
        end
        DBV:Refresh()
    end)
    allBtn:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -153)

    local noneBtn = makeButton(f, "Desmarcar Todos", 122, 22, function()
        local uc = getCharUnchecked()
        for i = 1, #lastList do
            uc[lastList[i].itemID] = true
        end
        DBV:Refresh()
    end)
    noneBtn:SetPoint("LEFT", allBtn, "RIGHT", 6, 0)

    local col = f:CreateFontString(nil, "OVERLAY")
    col:SetFont(fp, 11, "OUTLINE")
    col:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -181)
    col:SetText("|cff888888ITEM|r")

    local colR = f:CreateFontString(nil, "OVERLAY")
    colR:SetFont(fp, 11, "OUTLINE")
    colR:SetPoint("TOPRIGHT", f, "TOPRIGHT", -34, -181)
    colR:SetText("|cff888888QTD         TOTAL|r")

    -- ScrollFrame
    local scroll = CreateFrame("ScrollFrame", "DevilBagValueScroll", f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -197)
    scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -30, 30)

    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(341, 1)
    scroll:SetScrollChild(content)
    f.content = content

    local status = f:CreateFontString(nil, "OVERLAY")
    status:SetFont(fp, 11, "OUTLINE")
    status:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 10)
    f.statusText = status

    f:RegisterEvent("BAG_UPDATE_DELAYED")
    f:RegisterEvent("BANKFRAME_OPENED")
    f:RegisterEvent("BANKFRAME_CLOSED")
    f:SetScript("OnEvent", function(self, event)
        if event == "BANKFRAME_OPENED" then
            bankIsOpen = true
            captureBankCache()
            if self:IsShown() then DBV:Refresh() end
        elseif event == "BANKFRAME_CLOSED" then
            bankIsOpen = false
            if self:IsShown() then DBV:Refresh() end
        elseif event == "BAG_UPDATE_DELAYED" then
            if bankIsOpen then captureBankCache() end
            if self:IsShown() then DBV:Refresh() end
        end
    end)

    f:Hide()
    mainFrame = f
    applyAnchor()
    updateModeButtons()
    return f
end

-------------------------------------------------------------------------------
--  Acoplamento automatico na Bag (Baganator + Blizzard)
-------------------------------------------------------------------------------
local function hookBagFrame(frame)
    if not frame or type(frame) ~= "table" or hookedBagFrames[frame] then return end
    if not frame.HookScript then return end
    hookedBagFrames[frame] = true

    pcall(frame.HookScript, frame, "OnShow", function(self)
        activeBagAnchor = self
        if DevilBagValueDB.attached and DevilBagValueDB.autoShow then
            local f = createMainFrame()
            applyAnchor()
            DBV:Refresh()
            f:Show()
        end
    end)

    pcall(frame.HookScript, frame, "OnHide", function(self)
        if activeBagAnchor == self and DevilBagValueDB.attached and DevilBagValueDB.autoShow then
            if mainFrame then mainFrame:Hide() end
        end
    end)
end

local function scanBagFrames()
    if ContainerFrameCombinedBags then
        hookBagFrame(ContainerFrameCombinedBags)
    end
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local cf = _G["ContainerFrame" .. i]
        if cf then hookBagFrame(cf) end
    end
    for name, obj in pairs(_G) do
        if type(name) == "string" and name:find("^Baganator") and name:lower():find("backpack")
            and not name:find("Button") and type(obj) == "table" and obj.GetObjectType then
            hookBagFrame(obj)
        end
    end
end

local function registerBaganatorListener()
    local skins = Baganator and Baganator.API and Baganator.API.Skins
    if not (skins and skins.RegisterListener) then return end
    pcall(skins.RegisterListener, function(details)
        if type(details) ~= "table" or details.regionType ~= "ButtonFrame" then return end
        local region = details.region
        if not region then return end
        local name = (region.GetName and region:GetName() or ""):lower()
        local tags = ""
        if type(details.tags) == "table" then
            for k, v in pairs(details.tags) do
                tags = tags .. " " .. tostring(k):lower() .. " " .. tostring(v):lower()
            end
        end
        if (name .. " " .. tags):find("backpack", 1, true) then
            hookBagFrame(region)
        end
    end)
end

-------------------------------------------------------------------------------
--  Mini-botao flutuante $ Bag (opcional, arrastavel)
-------------------------------------------------------------------------------
local function ensureMiniBtn()
    if miniBtn then
        miniBtn:SetShown(DevilBagValueDB.showMiniBtn ~= false)
        return miniBtn
    end

    local btn = CreateFrame("Button", "DevilBagValueMiniBtn", UIParent, "BackdropTemplate")
    btn:SetSize(72, 24)
    btn:SetFrameStrata("MEDIUM")
    btn:SetMovable(true)
    btn:SetClampedToScreen(true)
    btn:RegisterForDrag("LeftButton")
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    createBackdrop(btn, { 0.05, 0.05, 0.08, 0.94 }, { 0.45, 0.38, 0.62, 0.95 })

    local p = DevilBagValueDB.btnPos
    if p and p.x and p.y then
        btn:SetPoint("CENTER", UIParent, "CENTER", p.x, p.y)
    else
        btn:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -24, -250)
    end

    local fs = btn:CreateFontString(nil, "OVERLAY")
    fs:SetFont(fontPath(), 12, "OUTLINE")
    fs:SetPoint("CENTER")
    fs:SetText("|cffffd700$|r Bag")

    btn:SetScript("OnDragStart", function(self) self:StartMoving() end)
    btn:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local cx, cy = self:GetCenter()
        local ux, uy = UIParent:GetCenter()
        if cx and cy and ux and uy then
            DevilBagValueDB.btnPos = {
                x = math.floor(cx - ux + 0.5),
                y = math.floor(cy - uy + 0.5),
            }
        end
    end)
    btn:SetScript("OnClick", function(_, mb)
        if mb == "RightButton" then
            DevilBagValueDB.attached = not DevilBagValueDB.attached
            applyAnchor()
            say(DevilBagValueDB.attached and "Janela presa na bag." or "Janela solta!")
        else
            DBV:Toggle()
        end
    end)
    btn:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(0.72, 0.50, 1.0, 1)
        if GameTooltip then
            local list = scanItems(DevilBagValueDB.mode or "bag")
            local tActive, tAH, tDE, tV, sel = computeTotals(list)
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:AddLine("|cFFB880FFDevilBagValue|r", 1, 1, 1)
            GameTooltip:AddDoubleLine("Total selecionado:", formatGold(tActive), 0.92, 0.92, 0.95)
            GameTooltip:AddDoubleLine("AH:", formatGold(tAH), 0.60, 0.78, 0.98)
            GameTooltip:AddDoubleLine("Desencantar (DE):", formatGold(tDE), 0.78, 0.60, 0.98)
            GameTooltip:AddDoubleLine("Vendor:", formatGold(tV), 0.92, 0.80, 0.45)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("|cff4ade80Clique esq.:|r Lista (" .. sel .. "/" .. #list .. " itens)", 1, 1, 1)
            GameTooltip:AddLine("|cffaaaaaaClique dir.:|r Prender/Soltar  •  Arraste para mover", 1, 1, 1)
            GameTooltip:Show()
        end
    end)
    btn:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(0.45, 0.38, 0.62, 0.95)
        if GameTooltip then GameTooltip:Hide() end
    end)

    btn:SetShown(DevilBagValueDB.showMiniBtn ~= false)
    miniBtn = btn
    return btn
end

function DBV:Toggle()
    local f = createMainFrame()
    if f:IsShown() then
        f:Hide()
    else
        applyAnchor()
        self:Refresh()
        f:Show()
    end
end

-------------------------------------------------------------------------------
--  Boot & Comandos
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        if type(_G.DevilBagValueDB) ~= "table" then
            _G.DevilBagValueDB = {}
        end
        mergeDefaults(_G.DevilBagValueDB, DEFAULTS)
        -- Limpa cache global antigo que misturava personagens
        _G.DevilBagValueDB.bankCache = nil
        _G.DevilBagValueDB.unchecked = nil
    elseif event == "PLAYER_LOGIN" then
        createMainFrame()
        scanBagFrames()
        registerBaganatorListener()
        ensureMiniBtn()
        if hooksecurefunc then
            local function lateScan()
                if C_Timer and C_Timer.After then
                    C_Timer.After(0.05, scanBagFrames)
                end
            end
            if ToggleAllBags then pcall(hooksecurefunc, "ToggleAllBags", lateScan) end
            if OpenAllBags then pcall(hooksecurefunc, "OpenAllBags", lateScan) end
            if ToggleBackpack then pcall(hooksecurefunc, "ToggleBackpack", lateScan) end
        end
        say("v" .. DBV.VERSION .. " carregado! Abra a bag ou digite |cFFB880FF/dbv|r.")
    end
end)

SLASH_DEVILBAGVALUE1 = "/dbv"
SLASH_DEVILBAGVALUE2 = "/bagvalue"
SlashCmdList["DEVILBAGVALUE"] = function(msg)
    local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(%S*)")
    if cmd == "attach" or cmd == "pin" then
        DevilBagValueDB.attached = not DevilBagValueDB.attached
        applyAnchor()
        say(DevilBagValueDB.attached and "Janela |cff4ade80presa na bag|r." or "Janela |cfffbbf24solta|r.")
    elseif cmd == "scale" then
        local v = tonumber(arg)
        if v then
            DevilBagValueDB.scale = v
            applyScale()
            say("Escala definida para |cff4ade80" .. math.floor((DevilBagValueDB.scale or 1) * 100 + 0.5) .. "%|r.")
        else
            say("Use: /dbv scale 1.2 (entre 0.75 e 1.60)")
        end
    elseif cmd == "btn" then
        DevilBagValueDB.showMiniBtn = not (DevilBagValueDB.showMiniBtn ~= false)
        ensureMiniBtn()
        say("Botao flutuante $ Bag: " .. (DevilBagValueDB.showMiniBtn and "|cff4ade80ON|r" or "|cfff59e0bOFF|r"))
    elseif cmd == "auto" then
        DevilBagValueDB.autoShow = not DevilBagValueDB.autoShow
        say("Abrir/fechar junto com a bag: " .. (DevilBagValueDB.autoShow and "|cff4ade80ON|r" or "|cfff59e0bOFF|r"))
    elseif cmd == "reset" then
        DevilBagValueDB = {}
        mergeDefaults(DevilBagValueDB, DEFAULTS)
        applyAnchor()
        DBV:Refresh()
        say("Configuracoes resetadas!")
    else
        DBV:Toggle()
    end
end
