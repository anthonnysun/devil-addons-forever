-- MageProcs: the options window.
--
--   +-----------+------------------------------------------------+
--   | General   | header: icon, name, on/off, theme, | preview  |
--   | procs     |         copy from                  |          |
--   |  (list)   +------------------------------------------------+
--   | reminders | tabs: Style  Appearance ...  Info              |
--   |  (list)   | the chosen tab's page (scrolls)                |
--   | timers    |                                                |
--   +-----------+------------------------------------------------+
--
-- Choosing a buff reminder, or the Polymorph timer, in the list shows its own header (icon,
-- name, on/off, preview) and its own tabs instead; General (what is not one proc's or one reminder's, in one place only)
-- shows its own header and two tabs: General and Profiles. The lists, the header and the live preview never scroll, so every change can be watched
-- while it is made. MageProcs's own window: it moves by its title bar, resizes from its
-- bottom-right corner, remembers both, closes with Escape, opens in combat too, and plays the
-- game's usual window sounds. The game's Options window (AddOns tab) only holds a button that
-- opens it. Pages are built the first time the window opens; Blizzard templates first, plain
-- widgets when a template is missing.
local _, ns = ...
local U, L, Styles, Alerts = ns.U, ns.L, ns.Styles, ns.Alerts

local O = {}
ns.Options = O

local floor, min, max = math.floor, math.min, math.max
local WIN_W, WIN_H = 820, 640                        -- default window size
local MIN_W, MIN_H, MAX_W, MAX_H = 800, 560, 1400, 1400
local SIDE_W, HEAD_H, TAB_H = 184, 168, 26
local ROW_H, LABEL_X = 30, 12
local PREVIEW_SCALE = 0.66
local ACCENT_R, ACCENT_G, ACCENT_B = 0.72, 0.5, 1
local PROC_TABS = { "style", "look", "display", "position", "info" }
local REM_TABS = { "rcheck", "rlook", "rposition" }
local TIMER_TABS = { "tcheck", "tlook", "tposition" }
local ICE_TABS = { "icheck", "ilook", "iposition" }
local BARRIER_TABS = { "bcheck", "blook", "bposition" }
local GEN_TABS = { "general", "sounds", "profiles" }
local TABS = { "style", "look", "display", "position", "info", "rcheck", "rlook", "rposition", "tcheck", "tlook",
    "tposition", "icheck", "ilook", "iposition", "bcheck", "blook", "bposition", "general", "sounds", "profiles" }

-- Where the row helpers build: the frame, the next row's height, the controls' column
local box, y
local cx, cw = 210, 200
local refreshers = {}

local function refresh()
    for i = 1, #refreshers do
        local ok, err = pcall(refreshers[i])
        if not ok then U.Debug("opt" .. i, "options refresh error: %s", tostring(err)) end
    end
end

local function tooltip(owner, title, text)
    owner:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        GameTooltip:SetText(title, 1, 1, 1)
        if text then GameTooltip:AddLine(text, nil, nil, nil, true) end
        GameTooltip:Show()
    end)
    owner:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- A small section title: an accent bar, the title, a faint line to the right
local function section(text)
    y = y - 10
    local bar = box:CreateTexture(nil, "ARTWORK")
    bar:SetColorTexture(ACCENT_R, ACCENT_G, ACCENT_B, 1)
    bar:SetSize(3, 14)
    bar:SetPoint("TOPLEFT", box, "TOPLEFT", LABEL_X, y - 1)
    local fs = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetPoint("LEFT", bar, "RIGHT", 7, 0)
    fs:SetText(text)
    local line = box:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("LEFT", fs, "RIGHT", 10, 0)
    line:SetPoint("RIGHT", box, "RIGHT", -12, 0)
    line:SetColorTexture(1, 1, 1, 0.08)
    y = y - 26
end

local function row(label, tip)
    local r = CreateFrame("Frame", nil, box)
    r:SetPoint("TOPLEFT", box, "TOPLEFT", 0, y)
    r:SetPoint("RIGHT", box, "RIGHT", -12, 0)
    r:SetHeight(ROW_H)
    local fs = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetPoint("LEFT", r, "LEFT", LABEL_X + 10, 0)
    fs:SetPoint("RIGHT", r, "LEFT", cx - 8, 0)
    fs:SetJustifyH("LEFT")
    fs:SetText(label)
    r.label = fs
    if tip then
        local hit = CreateFrame("Frame", nil, r)
        hit:SetPoint("LEFT", fs, "LEFT", -2, 0)
        hit:SetSize(min(fs:GetStringWidth() + 6, cx - LABEL_X - 20), 22)
        hit:EnableMouse(true)
        tooltip(hit, label, tip)
    end
    y = y - ROW_H
    return r
end

----------------------------------------------------------------------
-- Controls
----------------------------------------------------------------------
local function checkbox(label, tip, get, set)
    local r = row(label, tip)
    local ok, cb = pcall(CreateFrame, "CheckButton", nil, r, "UICheckButtonTemplate")
    if not (ok and cb) then
        cb = CreateFrame("CheckButton", nil, r)
        cb:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
        cb:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
        cb:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight", "ADD")
        cb:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
    end
    cb:SetSize(26, 26)
    cb:SetPoint("LEFT", r, "LEFT", cx, 0)
    cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
    refreshers[#refreshers + 1] = function() cb:SetChecked(get() and true or false) end
    return r, cb
end

local function button(label, tip, text, onClick)
    local r = row(label, tip)
    local b = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
    b:SetSize(cw, 24)
    b:SetPoint("LEFT", r, "LEFT", cx, 0)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return r, b
end

-- Dropdown (the game's current menu); a button that steps through the choices otherwise.
-- defaultText shows when no choice matches. A choice { title = true, text } is a group's title.
local function choicesOnly(list)
    local out = {}
    for _, o in ipairs(list) do if not o.title then out[#out + 1] = o end end
    return out
end
local function dropdown(label, tip, options, get, set, defaultText)
    local r = row(label, tip)
    local ok, dd = pcall(CreateFrame, "DropdownButton", nil, r, "WowStyle1DropdownTemplate")
    if ok and dd and dd.SetupMenu then
        dd:SetPoint("LEFT", r, "LEFT", cx, 0)
        dd:SetWidth(cw)
        if defaultText and dd.SetDefaultText then pcall(dd.SetDefaultText, dd, defaultText) end
        dd:SetupMenu(function(_, root)
            for _, o in ipairs(options()) do
                if not o.title then
                    root:CreateRadio(o.text, function(v) return get() == v end, function(v) set(v) end, o.value)
                elseif root.CreateTitle then
                    root:CreateTitle(o.text)
                end
            end
        end)
        refreshers[#refreshers + 1] = function() if dd.GenerateMenu then dd:GenerateMenu() end end
        return r, dd
    end
    local b = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
    b:SetSize(cw, 24)
    b:SetPoint("LEFT", r, "LEFT", cx, 0)
    local function show()
        local text = defaultText or ""
        for _, o in ipairs(choicesOnly(options())) do if o.value == get() then text = o.text end end
        b:SetText(text)
    end
    b:SetScript("OnClick", function()
        local list, cur = choicesOnly(options()), 0
        for i, o in ipairs(list) do if o.value == get() then cur = i end end
        local nxt = list[cur % #list + 1]
        if nxt then set(nxt.value) end
        show()
    end)
    refreshers[#refreshers + 1] = show
    return r, b
end

-- Slider (the game's current one, a plain one otherwise). fmt turns the value into its text.
local function slider(label, tip, minV, maxV, step, get, set, fmt)
    local r = row(label, tip)
    local value = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    value:SetPoint("LEFT", r, "LEFT", cx + cw + 10, 0)
    local function change(v)
        v = U.Clamp(U.Round(v, step), minV, maxV)
        value:SetText(fmt(v))
        if math.abs((get() or 0) - v) < step / 10 then return end
        set(v)
    end
    local ok, sl = pcall(CreateFrame, "Frame", nil, r, "MinimalSliderWithSteppersTemplate")
    if ok and sl and sl.Init then
        sl:SetSize(cw, 20)
        sl:SetPoint("LEFT", r, "LEFT", cx, 0)
        sl:Init(get(), minV, maxV, floor((maxV - minV) / step + 0.5))
        if sl.RegisterCallback and MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Event then
            sl:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, v) change(v) end, sl)
        end
        refreshers[#refreshers + 1] = function()
            if sl.SetValue then sl:SetValue(get()) end
            value:SetText(fmt(get()))
        end
        return r
    end
    sl = CreateFrame("Slider", nil, r)
    sl:SetOrientation("HORIZONTAL")
    sl:SetSize(cw - 10, 16)
    sl:SetPoint("LEFT", r, "LEFT", cx + 4, 0)
    sl:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    local track = sl:CreateTexture(nil, "BACKGROUND")
    track:SetColorTexture(0.2, 0.2, 0.2, 0.9)
    track:SetPoint("LEFT"); track:SetPoint("RIGHT"); track:SetHeight(4)
    sl:SetMinMaxValues(minV, maxV)
    sl:SetValueStep(step)
    if sl.SetObeyStepOnDrag then sl:SetObeyStepOnDrag(true) end
    sl:SetScript("OnValueChanged", function(_, v) change(v) end)
    refreshers[#refreshers + 1] = function() sl:SetValue(get()); value:SetText(fmt(get())) end
    return r
end

local function pct(v) return ("%d%%"):format(floor(v * 100 + 0.5)) end

-- A paragraph of text across the page. Its width is set, not anchored to both sides: a width
-- from anchors isn't known yet while the page is built, so the height (and the rows after it)
-- would come out wrong and the lines would pile up. The page's width now is its narrowest, so
-- the room kept is for the most lines.
local function paragraph(text, font)
    local fs = box:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", box, "TOPLEFT", LABEL_X + 10, y)
    fs:SetWidth(box:GetWidth() - LABEL_X - 26)
    fs:SetJustifyH("LEFT")
    fs:SetSpacing(3)
    fs:SetText(text)
    y = y - (fs:GetStringHeight() or 14) - 8
    return fs
end

----------------------------------------------------------------------
-- Color: presets in a dropdown, "Other..." opens the game's color picker. getCfg gives the
-- settings it belongs to (the chosen proc's, or the reminder's), set(colorKey) applies one.
----------------------------------------------------------------------
local function openPicker(getCfg, set)
    local cfg = getCfg()
    local r0, g0, b0 = Alerts.Color(cfg)
    local prevColor, prevCustom = cfg.color, cfg.custom
    local function now()
        local cr, cg, cb = ColorPickerFrame:GetColorRGB()
        cfg.custom = { cr, cg, cb }
        set("custom")
    end
    local function cancel()
        cfg.custom = prevCustom
        set(prevColor)
    end
    if ColorPickerFrame.SetupColorPickerAndShow then
        ColorPickerFrame:SetupColorPickerAndShow({ r = r0, g = g0, b = b0, hasOpacity = false,
            swatchFunc = now, cancelFunc = cancel })
    else
        ColorPickerFrame.hasOpacity = false
        ColorPickerFrame.func, ColorPickerFrame.cancelFunc = now, cancel
        ColorPickerFrame.previousValues = { r0, g0, b0 }
        ColorPickerFrame:SetColorRGB(r0, g0, b0)
        ColorPickerFrame:Hide(); ColorPickerFrame:Show()
    end
end

local function colorRow(getCfg, set)
    local function opts()
        local list = {}
        for _, c in ipairs(ns.COLORS) do
            list[#list + 1] = { value = c.key, text = ("|cff%02x%02x%02x%s|r"):format(
                floor(c.r * 255), floor(c.g * 255), floor(c.b * 255), L["C_" .. c.key]) }
        end
        list[#list + 1] = { value = "custom", text = L.C_custom }
        return list
    end
    local r, ctrl = dropdown(L.COLOR, L.COLOR_TIP, opts, function() return getCfg().color end,
        function(v) if v == "custom" then openPicker(getCfg, set) else set(v) end end)
    local b = CreateFrame("Button", nil, r)
    b:SetSize(22, 22)
    b:SetPoint("LEFT", ctrl, "RIGHT", 10, 0)
    local edge = b:CreateTexture(nil, "BACKGROUND")
    edge:SetAllPoints(); edge:SetColorTexture(1, 1, 1, 0.8)
    local sw = b:CreateTexture(nil, "ARTWORK")
    sw:SetPoint("TOPLEFT", 2, -2); sw:SetPoint("BOTTOMRIGHT", -2, 2)
    b:SetScript("OnClick", function() openPicker(getCfg, set) end)
    tooltip(b, L.C_custom, L.COLOR_PICK_TIP)
    refreshers[#refreshers + 1] = function() sw:SetColorTexture(Alerts.Color(getCfg())) end
end

----------------------------------------------------------------------
-- Live preview of the chosen proc's alert, as it is set up now
----------------------------------------------------------------------
local preview = {}
local function buildPreview(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(Styles.BASE_W * PREVIEW_SCALE + 12, Styles.BASE_H * PREVIEW_SCALE + 30)
    frame:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -2, -2)
    pcall(frame.SetClipsChildren, frame, true)
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(); bg:SetColorTexture(0.02, 0.01, 0.05, 0.95)
    local edgeTex = {}
    for i = 1, 4 do
        edgeTex[i] = frame:CreateTexture(nil, "BORDER")
        edgeTex[i]:SetColorTexture(ACCENT_R, ACCENT_G, ACCENT_B, 0.35)
    end
    edgeTex[1]:SetPoint("TOPLEFT"); edgeTex[1]:SetPoint("TOPRIGHT"); edgeTex[1]:SetHeight(1)
    edgeTex[2]:SetPoint("BOTTOMLEFT"); edgeTex[2]:SetPoint("BOTTOMRIGHT"); edgeTex[2]:SetHeight(1)
    edgeTex[3]:SetPoint("TOPLEFT"); edgeTex[3]:SetPoint("BOTTOMLEFT"); edgeTex[3]:SetWidth(1)
    edgeTex[4]:SetPoint("TOPRIGHT"); edgeTex[4]:SetPoint("BOTTOMRIGHT"); edgeTex[4]:SetWidth(1)
    local cap = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    cap:SetPoint("BOTTOM", frame, "BOTTOM", 0, 5)
    cap:SetText(L.LIVE_PREVIEW)
    local holder = CreateFrame("Frame", nil, frame)
    holder:SetSize(Styles.BASE_W, Styles.BASE_H)
    holder:SetScale(PREVIEW_SCALE)
    holder:SetPoint("CENTER", frame, "CENTER", 0, 8 / PREVIEW_SCALE)
    local labels = CreateFrame("Frame", nil, holder)
    labels:SetAllPoints(holder)
    labels:SetFrameLevel(holder:GetFrameLevel() + 20)
    preview.label = Styles.Font(labels, 16)
    preview.stacks = Styles.Font(labels, 18)
    preview.frame, preview.holder, preview.built = frame, holder, {}

    local start = GetTime()
    frame:SetScript("OnUpdate", function()
        local s = preview.s
        if not s then return end
        local now = GetTime()
        local p = ns.PROC_BY[ns.Selected()]
        local dur = 10
        local rem = (p.kind == "buff") and nil or (dur - ((now - start) % dur))
        local pulse = Styles.Pulse(now, rem)
        if s.pulse then s.pulse:SetAlpha(s.pA + s.pB * pulse) end
        if s.Animate then s.Animate(now, rem, pulse, dur, p.maxStacks) end
        local cfg = ns.Cur()
        local t = (cfg.showTimer and rem) and (rem < 3 and ("%.1f"):format(rem) or tostring(math.ceil(rem))) or ""
        if t ~= preview.time then preview.time = t; Styles.SetTime(s, t) end
    end)
end

-- Previews are built once per style and shown for any proc by swapping its icon and name;
-- only these styles draw something that depends on the proc itself, so they get one per proc
local PER_PROC = { pips = true, game = true }
local function previewKey(styleKey, procKey)
    return PER_PROC[styleKey] and (styleKey .. ":" .. procKey) or styleKey
end

local function refreshPreview()
    local key = ns.Selected()
    local cfg = ns.Cfg(key)
    local P = ns.Info(key)
    local styleKey = Styles.Resolve(cfg.style, key)
    local id = previewKey(styleKey, key)
    for k, s in pairs(preview.built) do s.frame:SetShown(k == id) end
    local s = preview.built[id]
    if not s then
        local f = CreateFrame("Frame", nil, preview.holder)
        f:SetAllPoints(preview.holder)
        s = Styles.Build(f, styleKey, P)
        preview.built[id] = s
    end
    preview.s = s
    s.frame:Show()
    s.P = P
    s.Refresh()
    local r, g, b = Alerts.Color(cfg)
    s.SetColor(r, g, b)
    Styles.SetIconShown(s, cfg.showIcon)
    Styles.SetSpread(s, cfg.spread)
    if s.SetLabelShown then s.SetLabelShown(cfg.showLabel) end
    preview.holder:SetAlpha(cfg.alpha)
    preview.label:SetText(P.name)
    preview.label:SetTextColor(Styles.Light(r, g, b, 0.45))
    preview.label:ClearAllPoints()
    preview.label:SetPoint("CENTER", preview.holder, "CENTER", 0, s.labelY)
    preview.label:SetShown(cfg.showLabel and not s.ownLabel)
    local stacks = cfg.showStacks and P.maxStacks or nil
    if s.SetStacks then s.SetStacks(stacks); preview.stacks:SetText("")
    else preview.stacks:SetText((stacks and stacks > 1) and ("x" .. stacks) or "") end
    preview.stacks:ClearAllPoints()
    preview.stacks:SetPoint("CENTER", preview.holder, "CENTER", s.stackX or 30, s.stackY or -28)
    preview.time = nil
    Styles.Preview(s, GetTime(), true, P.maxStacks)
end

----------------------------------------------------------------------
-- Style gallery: one tile per style with a small live preview of the chosen proc; a click
-- picks it. Only the chosen tile and the one under the mouse move. Previews are built a few
-- per frame once the Style tab is open, so opening it never stalls.
----------------------------------------------------------------------
local CARD_W, CARD_H, GAP, COLS, CARD_SCALE = 100, 84, 8, 5, 0.31
local cards, queue = {}, {}

local function drain(self)
    for _ = 1, 4 do
        local job = table.remove(queue, 1)
        if not job then self:SetScript("OnUpdate", nil) return end
        pcall(job)
    end
end

local function card(def, x, cy)
    local page = box
    local b = CreateFrame("Button", nil, page)
    b:SetSize(CARD_W, CARD_H)
    b:SetPoint("TOPLEFT", page, "TOPLEFT", x, cy)
    pcall(b.SetClipsChildren, b, true)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(); bg:SetColorTexture(0.03, 0.02, 0.06, 0.95)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.05)
    local chosen = {}                                 -- an accent frame around the chosen style
    for i = 1, 4 do
        chosen[i] = b:CreateTexture(nil, "OVERLAY")
        chosen[i]:SetColorTexture(ACCENT_R, ACCENT_G, ACCENT_B, 1)
    end
    chosen[1]:SetPoint("TOPLEFT"); chosen[1]:SetPoint("TOPRIGHT"); chosen[1]:SetHeight(2)
    chosen[2]:SetPoint("BOTTOMLEFT"); chosen[2]:SetPoint("BOTTOMRIGHT"); chosen[2]:SetHeight(2)
    chosen[3]:SetPoint("TOPLEFT"); chosen[3]:SetPoint("BOTTOMLEFT"); chosen[3]:SetWidth(2)
    chosen[4]:SetPoint("TOPRIGHT"); chosen[4]:SetPoint("BOTTOMRIGHT"); chosen[4]:SetWidth(2)
    local nameBg = b:CreateTexture(nil, "ARTWORK")
    nameBg:SetPoint("BOTTOMLEFT"); nameBg:SetPoint("BOTTOMRIGHT"); nameBg:SetHeight(16)
    nameBg:SetColorTexture(0, 0, 0, 0.55)
    local name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    name:SetPoint("BOTTOMLEFT", 4, 3); name:SetPoint("BOTTOMRIGHT", -4, 3)
    name:SetWordWrap(false)
    name:SetText(Styles.Name(def))
    local previews, pending = {}, {}
    local s, hovered, usable
    local function move() Styles.Preview(s, GetTime(), true) end
    local function animate()
        local on = s and usable and (hovered or ns.Cur().style == def.key)
        b:SetScript("OnUpdate", on and move or nil)
        if s and not on then Styles.Preview(s, 0, false) end
    end
    b:SetScript("OnEnter", function()
        hovered = true; animate()
        if not usable then
            GameTooltip:SetOwner(b, "ANCHOR_TOP")
            GameTooltip:SetText(Styles.Name(def), 1, 1, 1)
            GameTooltip:AddLine(L.GAME_ART_TIP, nil, nil, nil, true)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function() hovered = false; animate(); GameTooltip:Hide() end)
    b:SetScript("OnClick", function() if usable then ns.SetOption("style", def.key) end end)
    b.refresh = function()
        local key, cfg = ns.Selected(), ns.Cur()
        usable = Styles.Available(def, key)
        name:SetTextColor(usable and 1 or 0.45, usable and 1 or 0.45, usable and 1 or 0.45)
        local id = previewKey(def.key, key)
        s = usable and previews[id] or nil
        for k, o in pairs(previews) do o.frame:SetShown(usable and k == id) end
        if usable and not s and not pending[id] then
            pending[id] = true
            local function buildCard()
                local holder = CreateFrame("Frame", nil, b)
                holder:SetSize(Styles.BASE_W, Styles.BASE_H)
                holder:SetScale(CARD_SCALE)
                holder:SetFrameLevel(b:GetFrameLevel() + 2)
                holder:SetPoint("CENTER", b, "CENTER", 0, 6 / CARD_SCALE)
                local ok, built = pcall(Styles.Build, holder, def.key, ns.Info(key))
                if ok and built then
                    previews[id] = built
                    local r, g, bl = Alerts.Color(cfg)
                    built.SetColor(r, g, bl)
                    built.P = ns.Info(key)
                    built.Refresh()
                    Styles.SetIconShown(built, cfg.showIcon)
                    Styles.SetSpread(built, cfg.spread)
                    Styles.Preview(built, 0, false)
                    holder:Show()
                else
                    holder:Hide()
                    U.Debug("stylecard", "Style preview failed (%s): %s", tostring(def.key), tostring(built))
                end
                b.refresh()
            end
            buildCard()
        end
        if s then
            local r, g, bl = Alerts.Color(cfg)
            s.SetColor(r, g, bl)
            s.P = ns.Info(key)
            s.Refresh()
            Styles.SetIconShown(s, cfg.showIcon)
            Styles.SetSpread(s, cfg.spread)
        end
        local on = cfg.style == def.key
        for i = 1, 4 do chosen[i]:SetShown(on) end
        animate()
    end
    cards[#cards + 1] = b
    return b
end

local function gallery(family, title)
    local list = {}
    for _, def in ipairs(ns.CATALOG) do
        if def.family == family and (def.perProc or Styles.Available(def)) then list[#list + 1] = def end
    end
    section(title)
    for i, def in ipairs(list) do
        local col, rowN = (i - 1) % COLS, floor((i - 1) / COLS)
        card(def, LABEL_X + 10 + col * (CARD_W + GAP), y - rowN * (CARD_H + GAP))
    end
    y = y - math.ceil(#list / COLS) * (CARD_H + GAP) - 4
end

----------------------------------------------------------------------
-- What a proc does, how it is read, and what to expect
----------------------------------------------------------------------
-- What a proc is worth at the beta's level 30 (Procs.lua "value"), colored
local VALUE_COLOR = { main = "|cffffd100", optional = "|cffe6e6e6", reminder = "|cff9d9d9d", custom = "|cff80c0ff" }
local function valueWord(p) return (VALUE_COLOR[p.value] or "") .. L["VALUE_" .. p.value] .. "|r" end

-- forceAll: every line that can appear (to measure the space they need)
local function infoText(key, forceAll)
    local p = ns.PROC_BY[key]
    local lines = { "|cffc8a0ff" .. L.VALUE_WORD .. "|r " .. valueWord(p) .. " - " .. L["VH_" .. key], "",
        L["D_" .. key], "", "|cffc8a0ff" .. L.DETECTION .. "|r " .. L["M_" .. key] }
    local d, from = ns.Duration(key)
    lines[#lines + 1] = "|cffc8a0ff" .. L.TIMER_WORD .. ":|r " .. ((p.kind == "cooldown" and L.DURATION_COOLDOWN)
        or (d and L.DURATION_KNOWN:format(d, L["DUR_" .. from]) or (p.kind == "buff" and L.DURATION_NONE or L.DURATION_UNKNOWN)))
    lines[#lines + 1] = "|cffc8a0ff" .. L.LIMITS .. "|r " .. L["X_" .. key]
    if p.detect then
        local v = ns.VerifyResult(key, p.detect.type)
        if v then lines[#lines + 1] = "|cffc8a0ff" .. L.SELF_CHECK:format(v.agree, v.agree + v.disagree) .. "|r" end
    elseif p.glow and (forceAll or U.GameAlertsOn() == false) then
        lines[#lines + 1] = "|cffff8040" .. L.GAME_ALERTS_OFF_INFO .. "|r"
    end
    -- The game draws the whole alert, when MageProcs can't see it in combat
    local full = forceAll and L.GA_INFO_FULL or (ns.isMage and ns.GameAura.InfoLine(key))
    -- Why the Cooldown Manager can't show it in combat, when it can't and the game doesn't draw
    -- it (the longest text when measuring). Not for Presence of Mind: hidden there by default,
    -- its cast times show it
    if p.cdm and p.value ~= "reminder" and not (full and not forceAll) then
        local text
        if forceAll then
            for _, state in ipairs({ "off", "hidden", "untracked" }) do
                local t = L["CDM_INFO_" .. state]
                if not text or #t > #text then text = t end
            end
        elseif ns.isMage then
            local state = ns.Detect.CooldownManagerState(p)
            if state ~= "tracked" then text = L["CDM_INFO_" .. state] end
        end
        if text then lines[#lines + 1] = "|cffff8040" .. text .. "|r" end
    end
    if full then lines[#lines + 1] = "|cffc8a0ff" .. full .. "|r" end
    return table.concat(lines, "\n")
end

----------------------------------------------------------------------
-- The pages (one per tab)
----------------------------------------------------------------------
local BUILD = {}

function BUILD.style()
    gallery("modern", L.MODERN)
    gallery("classic", L.CLASSIC)
    refreshers[#refreshers + 1] = function() for _, c in ipairs(cards) do c.refresh() end end
end

-- The palette's colors as dropdown choices, with "the proc's own" first
local function stackColorChoices()
    local list = { { value = "", text = L.LOOK_SAME } }
    for _, c in ipairs(ns.COLORS) do
        list[#list + 1] = { value = c.key, text = ("|cff%02x%02x%02x%s|r"):format(
            floor(c.r * 255), floor(c.g * 255), floor(c.b * 255), L["C_" .. c.key]) }
    end
    return list
end
-- Every style the chosen proc can use, with "the proc's own" first
local function stackStyleChoices()
    local key = ns.Selected()
    local list = { { value = "", text = L.LOOK_SAME } }
    for _, def in ipairs(ns.CATALOG) do
        if Styles.Available(def, key) then list[#list + 1] = { value = def.key, text = Styles.Name(def) } end
    end
    return list
end

function BUILD.look()
    section(L.H_LOOK)
    colorRow(ns.Cur, function(v) ns.SetOption("color", v) end)
    slider(L.SIZE, L.SIZE_TIP, 0.4, 3, 0.05, function() return ns.Cur().scale end, function(v) ns.SetOption("scale", v) end, pct)
    slider(L.OPACITY, nil, 0.1, 1, 0.05, function() return ns.Cur().alpha end, function(v) ns.SetOption("alpha", v) end, pct)
    -- How far apart a style's two sides are (only styles that have two)
    local spreadRow = slider(L.SPREAD, L.SPREAD_TIP, 0.5, 3, 0.05, function() return ns.Cur().spread end,
        function(v) ns.SetOption("spread", v) end, pct)
    -- One side while one charge is left (procs with charges: Fingers of Frost)
    local chargeRow = checkbox(L.SIDE_CHARGE, L.SIDE_CHARGE_TIP, function() return ns.Cur().sideCharge end,
        function(v) ns.SetOption("sideCharge", v) end)
    refreshers[#refreshers + 1] = function()
        local sides = Styles.HasSides(ns.Cur().style, ns.Selected())
        spreadRow:SetAlpha(sides and 1 or 0.4)
        chargeRow:SetAlpha((sides and ns.PROC_BY[ns.Selected()].gameStacks ~= nil) and 1 or 0.4)
    end
    -- A look of its own from a number of stacks on (stacking procs only), in a frame of its own
    -- that hides for the others
    local holder = CreateFrame("Frame", nil, box)
    holder:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
    holder:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
    local page = box
    box = holder
    section(L.H_STACK_LOOKS)
    paragraph(L.STACK_LOOKS_ABOUT)
    local rows = {}
    for _, n in ipairs(ns.STACK_LOOKS) do
        local sr = dropdown(L.LOOK_STACK_STYLE:format(n), nil, stackStyleChoices,
            function() return ns.Cur()["look" .. n .. "Style"] end, function(v) ns.SetOption("look" .. n .. "Style", v) end,
            L.LOOK_SAME)
        local cr = dropdown(L.LOOK_STACK_COLOR:format(n), nil, stackColorChoices,
            function() return ns.Cur()["look" .. n .. "Color"] end, function(v) ns.SetOption("look" .. n .. "Color", v) end,
            L.LOOK_SAME)
        rows[#rows + 1] = { n = n, sr, cr }
    end
    box = page
    O.stackLookRows = holder
    refreshers[#refreshers + 1] = function()
        local most = ns.PROC_BY[ns.Selected()].maxStacks
        holder:SetShown(most ~= nil and most > 1)
        for _, r in ipairs(rows) do
            local on = most ~= nil and r.n <= most
            r[1]:SetShown(on); r[2]:SetShown(on)
        end
    end
end

function BUILD.display()
    section(L.H_SHOW)
    checkbox(L.SHOW_ICON, nil, function() return ns.Cur().showIcon end, function(v) ns.SetOption("showIcon", v) end)
    -- Which icon: the spell to press, or the proc's own (a proc that has one apart, e.g. Missile
    -- Barrage's talent instead of Arcane Missiles)
    local iconRow = dropdown(L.ICON_FROM, L.ICON_FROM_TIP, function()
        local key = ns.Selected()
        local P, p = ns.Info(key), ns.PROC_BY[key]
        local spell = U.SpellName(U.Resolve(p.iconSpells) or p.iconSpells[#p.iconSpells]) or ""
        return { { value = "spell", text = L.ICON_FROM_spell:format(spell) },
                 { value = "proc", text = L.ICON_FROM_proc:format(P.name) } }
    end, function() return ns.Cur().icon end, function(v) ns.SetOption("icon", v) end)
    refreshers[#refreshers + 1] = function() iconRow:SetAlpha(ns.HasProcIcon(ns.Selected()) and 1 or 0.4) end
    checkbox(L.SHOW_LABEL, L.SHOW_LABEL_TIP, function() return ns.Cur().showLabel end, function(v) ns.SetOption("showLabel", v) end)
    checkbox(L.SHOW_TIMER, L.SHOW_TIMER_TIP, function() return ns.Cur().showTimer end, function(v) ns.SetOption("showTimer", v) end)
    -- The time left in red for its last seconds (0: never)
    slider(L.WARN_AT, L.WARN_AT_TIP, 0, 15, 1, function() return ns.Cur().warnAt end, function(v) ns.SetOption("warnAt", v) end,
        function(v) v = floor(v + 0.5); return v == 0 and L.WARN_NEVER or ("%d s"):format(v) end)
    local stackRow = checkbox(L.SHOW_STACKS, nil, function() return ns.Cur().showStacks end, function(v) ns.SetOption("showStacks", v) end)
    local minRow = slider(L.MIN_STACKS, L.MIN_STACKS_TIP, 1, 5, 1,
        function() return ns.Cur().minStacks end,
        function(v) ns.SetOption("minStacks", math.min(v, ns.PROC_BY[ns.Selected()].maxStacks or 1)) end,
        function(v) return tostring(floor(v + 0.5)) end)
    refreshers[#refreshers + 1] = function()
        local stackable = ns.PROC_BY[ns.Selected()].maxStacks ~= nil
        stackRow:SetAlpha(stackable and 1 or 0.4)
        minRow:SetAlpha(stackable and 1 or 0.4)
    end
    section(L.H_SCREEN)
    checkbox(L.EDGES, L.EDGES_TIP, function() return ns.Cur().edges end, function(v) ns.SetOption("edges", v) end)
    local onlyRow = checkbox(L.EDGES_ONLY, L.EDGES_ONLY_TIP, function() return ns.Cur().edgesOnly end,
        function(v) ns.SetOption("edgesOnly", v) end)
    refreshers[#refreshers + 1] = function() onlyRow:SetAlpha(ns.Cur().edges and 1 or 0.4) end
    section(L.H_SOUND)
    dropdown(L.SOUND, L.SOUND_TIP, ns.Sound.Choices, function() return ns.Cur().sound end,
        function(v) ns.SetOption("sound", v); ns.Sound.Play(v, true) end, L.SND_none)
    local _, play = button("", nil, L.PLAY, function() ns.Sound.Play(ns.Cur().sound, true) end)
    refreshers[#refreshers + 1] = function() play:SetEnabled(ns.Cur().sound ~= "none") end
    -- A cooldown's own settings: when its alert shows. Last on the page, in a frame of their
    -- own that hides for the procs, so they leave no gap
    local holder = CreateFrame("Frame", nil, box)
    holder:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
    holder:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
    local page = box
    local lastY = y
    box = holder
    section(L.H_CD_WHEN)
    dropdown(L.CD_SHOW, L.CD_SHOW_TIP, function()
        return { { value = "ready", text = L.CD_SHOW_ready }, { value = "cooldown", text = L.CD_SHOW_cooldown },
                 { value = "flash", text = L.CD_SHOW_flash } }
    end, function() return ns.Cur().cdShow end, function(v) ns.SetOption("cdShow", v) end)
    checkbox(L.CD_COMBAT, L.CD_COMBAT_TIP, function() return ns.Cur().combatOnly end, function(v) ns.SetOption("combatOnly", v) end)
    -- How long "for a moment once it is ready" lasts (1.13.0)
    local flashRow = slider(L.CD_FLASH, L.CD_FLASH_TIP, 1, 15, 1, function() return ns.Cur().cdFlash end,
        function(v) ns.SetOption("cdFlash", v) end, function(v) return ("%d s"):format(floor(v + 0.5)) end)
    refreshers[#refreshers + 1] = function() flashRow:SetAlpha(ns.Cur().cdShow == "flash" and 1 or 0.4) end
    box = page
    O.cooldownRows = holder
    refreshers[#refreshers + 1] = function() holder:SetShown(ns.PROC_BY[ns.Selected()].kind == "cooldown") end
    -- A buff of the player's own: shown while it is up, or while it is missing (1.13.0). In the
    -- same place as the cooldown's settings (a proc is never both), in a frame of its own
    y = lastY
    local own = CreateFrame("Frame", nil, box)
    own:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
    own:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
    box = own
    section(L.H_BUFF_WHEN)
    dropdown(L.BUFF_SHOW, L.BUFF_SHOW_TIP, function()
        return { { value = "up", text = L.BUFF_SHOW_up }, { value = "missing", text = L.BUFF_SHOW_missing } }
    end, function() return ns.Cur().buffShow end, function(v) ns.SetOption("buffShow", v) end)
    box = page
    O.buffRows = own
    refreshers[#refreshers + 1] = function() own:SetShown(ns.PROC_BY[ns.Selected()].custom == true) end
end

function BUILD.position()
    section(L.H_POSITION)
    button(L.PLACE, L.PLACE_TIP, L.PLACE_BTN, function() ns.Mover:Start() end)
    -- Exact places from the middle of the screen (1.11.0: "adjust the distance between them"):
    -- the alerts left and right of the character moved apart to the pixel
    local function px(v) return ("%d"):format(floor(v + 0.5)) end
    slider(L.POS_X, L.POS_X_TIP, -1200, 1200, 1, function() return ns.Cur().x end, function(v) ns.SetOption("x", v) end, px)
    slider(L.POS_Y, L.POS_Y_TIP, -800, 800, 1, function() return ns.Cur().y end, function(v) ns.SetOption("y", v) end, px)
    button("", nil, L.RESET_POSITION, function() ns.ResetLayout(ns.Selected()); Alerts:Apply(ns.Selected()); refresh() end)
    section(L.H_TRY)
    button(L.PREVIEW, L.PREVIEW_TIP, L.TEST, function() ns.Engine.Test(ns.Selected()) end)
    button("", nil, L.TEST_ALL, function() ns.Engine.Test() end)
end

function BUILD.info()
    section(L.H_ABOUT_PROC)
    -- The space kept is the tallest of all the procs' texts, so nothing moves when the proc changes
    local info = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    info:SetPoint("TOPLEFT", box, "TOPLEFT", LABEL_X + 10, y)
    info:SetWidth(MIN_W - SIDE_W - 110)
    info:SetJustifyH("LEFT")
    info:SetSpacing(4)
    local tallest = 0
    for _, p in ipairs(ns.PROCS) do
        info:SetText(infoText(p.key, true))
        tallest = max(tallest, info:GetStringHeight() or 0)
    end
    refreshers[#refreshers + 1] = function() info:SetText(infoText(ns.Selected())) end
    y = y - tallest - 30          -- room for the self-check line when it appears
    -- A buff of the player's own: taken out from here
    local holder = CreateFrame("Frame", nil, box)
    holder:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
    holder:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
    local page = box
    box = holder
    section(L.H_CUSTOM)
    button(L.CUSTOM_REMOVE, L.CUSTOM_REMOVE_TIP, L.CUSTOM_REMOVE_OK, function() ns.AskRemoveCustomBuff(ns.Selected()) end)
    box = page
    O.customRows = holder
    refreshers[#refreshers + 1] = function() holder:SetShown(ns.PROC_BY[ns.Selected()].custom == true) end
end

-- A buff reminder's pages: always the one chosen in the list
local function rget(field) return function() return ns.RCfg()[field] end end
local function rset(field) return function(v) ns.SetReminderOption(field, v) end end

function BUILD.rcheck()
    section(L.H_R_ABOUT)
    -- The space kept is the tallest of the reminders' texts, so nothing moves when it changes
    local about = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    about:SetPoint("TOPLEFT", box, "TOPLEFT", LABEL_X + 10, y)
    about:SetWidth(MIN_W - SIDE_W - 110)
    about:SetJustifyH("LEFT")
    about:SetSpacing(4)
    local function text(key) return ns.Reminder.About(key) .. "\n\n" .. L.R_ABOUT end
    local tallest = 0
    for _, key in ipairs(ns.REMINDER_KEYS) do
        about:SetText(text(key))
        tallest = max(tallest, about:GetStringHeight() or 0)
    end
    refreshers[#refreshers + 1] = function() about:SetText(text(ns.SelectedReminder())) end
    y = y - tallest - 12
    section(L.H_R_WHEN)
    checkbox(L.R_RESTING, L.R_RESTING_TIP, rget("hideResting"), rset("hideResting"))
    -- Food only, and armor only: the last row, one over the other, so hiding them leaves no gap
    local rowY = y
    local minRow = slider(L.R_FOOD_MIN, L.R_FOOD_MIN_TIP, 1, 20, 1,
        function() return ns.RCfg("food").foodMin end, function(v) ns.SetReminderOption("foodMin", v, "food") end,
        function(v) return tostring(floor(v + 0.5)) end)
    local afterFood = y
    y = rowY
    local armorRow = dropdown(L.R_ARMOR_WHICH, L.R_ARMOR_WHICH_TIP, function()
        return { { value = "any", text = L.R_ARMOR_any }, { value = "mage", text = L.R_ARMOR_mage },
                 { value = "frost", text = L.R_ARMOR_frost } }
    end, function() return ns.RCfg("armor").armor end, function(v) ns.SetReminderOption("armor", v, "armor") end)
    y = min(y, afterFood)
    refreshers[#refreshers + 1] = function()
        minRow:SetShown(ns.SelectedReminder() == "food")
        armorRow:SetShown(ns.SelectedReminder() == "armor")
    end
end

function BUILD.rlook()
    section(L.H_LOOK)
    colorRow(ns.RCfg, rset("color"))
    slider(L.SIZE, L.SIZE_TIP, 0.4, 3, 0.05, rget("scale"), rset("scale"), pct)
    slider(L.OPACITY, nil, 0.1, 1, 0.05, rget("alpha"), rset("alpha"), pct)
    checkbox(L.SHOW_ICON, nil, rget("showIcon"), rset("showIcon"))
    checkbox(L.R_GLOW, L.R_GLOW_TIP, rget("glow"), rset("glow"))
    checkbox(L.EDGES, L.R_EDGES_TIP, rget("edges"), rset("edges"))
end

function BUILD.rposition()
    section(L.H_POSITION)
    button(L.PLACE, L.R_PLACE_TIP, L.PLACE_BTN, function() ns.Mover:Start(ns.Mover.DefaultKeys(ns.SelectedReminder())) end)
    button("", nil, L.R_RESET_PLACE, function()
        local key = ns.SelectedReminder()
        ns.ResetLayout(key)
        ns.Reminder.BY[key]:ApplyPosition()
        refresh()
    end)
    section(L.H_TRY)
    button(L.PREVIEW, L.R_TEST_TIP, L.R_TEST, function() ns.Reminder.BY[ns.SelectedReminder()]:Test() end)
    button("", nil, L.TEST_ALL, function() ns.Engine.Test() end)
end

-- The Polymorph timer's pages
local function tget(field) return function() return ns.TCfg(ns.Sheep.KEY)[field] end end
local function tset(field) return function(v) ns.SetTimerOption(field, v) end end

function BUILD.tcheck()
    section(L.H_SHEEP_ABOUT)
    paragraph(L.SHEEP_ABOUT, "GameFontHighlight")
    local state = paragraph(L.SHEEP_STATE_READY, "GameFontHighlight")
    refreshers[#refreshers + 1] = function() state:SetText(L.SHEEP_STATE:format(ns.Sheep.StateText())) end
    local retry = button("", nil, L.SHEEP_RETRY, function() ns.Sheep.Retry() end)
    refreshers[#refreshers + 1] = function() retry:SetShown(ns.Sheep.Why() == "selfoff") end
    section(L.H_SHEEP_WHERE)
    checkbox(L.SHEEP_NAMEPLATES, L.SHEEP_NAMEPLATES_TIP, tget("fromNameplates"), tset("fromNameplates"))
    checkbox(L.SHEEP_TARGET, L.SHEEP_TARGET_TIP, tget("fromTarget"), tset("fromTarget"))
    checkbox(L.SHEEP_FOCUS, L.SHEEP_FOCUS_TIP, tget("fromFocus"), tset("fromFocus"))
end

function BUILD.tlook()
    section(L.H_LOOK)
    dropdown(L.SHEEP_LOOK, L.SHEEP_LOOK_TIP, function()
        local list = {}
        for _, k in ipairs(ns.Sheep.LOOKS) do list[#list + 1] = { value = k, text = L["SHEEP_LOOK_" .. k] } end
        return list
    end, tget("look"), tset("look"))
    colorRow(function() return ns.TCfg(ns.Sheep.KEY) end, tset("color"))
    slider(L.SIZE, L.SIZE_TIP, 0.4, 3, 0.05, tget("scale"), tset("scale"), pct)
    slider(L.OPACITY, nil, 0.1, 1, 0.05, tget("alpha"), tset("alpha"), pct)
    section(L.H_SHOW)
    checkbox(L.SHEEP_ZZZ, nil, tget("showZzz"), tset("showZzz"))
    checkbox(L.SHEEP_TIME, L.SHEEP_TIME_TIP, tget("showTime"), tset("showTime"))
end

function BUILD.tposition()
    local key = ns.Sheep.KEY
    section(L.H_POSITION)
    button(L.PLACE, L.SHEEP_PLACE_TIP, L.PLACE_BTN, function() ns.Mover:Start(ns.Mover.DefaultKeys(key)) end)
    button("", nil, L.SHEEP_RESET_PLACE, function()
        ns.ResetLayout(key)
        ns.Sheep.ApplyAll()
        refresh()
    end)
    section(L.H_TRY)
    button(L.PREVIEW, L.SHEEP_TEST_TIP, L.SHEEP_TEST, function() ns.Sheep.Test() end)
    button("", nil, L.TEST_ALL, function() ns.Engine.Test() end)
end

-- The Ice Block timer's pages (1.15.0)
local function iget(field) return function() return ns.TCfg(ns.IceBlock.KEY)[field] end end
local function iset(field) return function(v) ns.SetIceOption(field, v) end end

function BUILD.icheck()
    section(L.H_ICEBLOCK_ABOUT)
    paragraph(L.ICEBLOCK_ABOUT, "GameFontHighlight")
    local state = paragraph(L.ICEBLOCK_STATE_READY, "GameFontHighlight")
    refreshers[#refreshers + 1] = function() state:SetText(L.SHEEP_STATE:format(ns.IceBlock.StateText())) end
end

function BUILD.ilook()
    section(L.H_LOOK)
    dropdown(L.SHEEP_LOOK, L.ICEBLOCK_LOOK_TIP, function()
        local list = {}
        for _, k in ipairs(ns.IceBlock.LOOKS) do list[#list + 1] = { value = k, text = L["ICEBLOCK_LOOK_" .. k] } end
        return list
    end, iget("look"), iset("look"))
    colorRow(function() return ns.TCfg(ns.IceBlock.KEY) end, iset("color"))
    slider(L.SIZE, L.SIZE_TIP, 0.4, 3, 0.05, iget("scale"), iset("scale"), pct)
    slider(L.OPACITY, nil, 0.1, 1, 0.05, iget("alpha"), iset("alpha"), pct)
    section(L.H_SHOW)
    checkbox(L.ICEBLOCK_SHARDS, nil, iget("showShards"), iset("showShards"))
    checkbox(L.SHEEP_TIME, L.SHEEP_TIME_TIP, iget("showTime"), iset("showTime"))
end

function BUILD.iposition()
    local key = ns.IceBlock.KEY
    section(L.H_POSITION)
    button(L.PLACE, L.ICEBLOCK_PLACE_TIP, L.PLACE_BTN, function() ns.Mover:Start(ns.Mover.DefaultKeys(key)) end)
    button("", nil, L.SHEEP_RESET_PLACE, function()
        ns.ResetLayout(key)
        ns.IceBlock.ApplyAll()
        refresh()
    end)
    section(L.H_TRY)
    button(L.PREVIEW, L.ICEBLOCK_TEST_TIP, L.SHEEP_TEST, function() ns.IceBlock.Test() end)
    button("", nil, L.TEST_ALL, function() ns.Engine.Test() end)
end

-- A shield bar's pages: always the one chosen in the list
local function bcfg() return ns.TCfg(ns.SelectedShield()) end
local function bget(field) return function() return bcfg()[field] end end
local function bset(field) return function(v) ns.SetBarrierOption(field, v) end end

function BUILD.bcheck()
    section(L.H_BARRIER_ABOUT)
    -- The space kept is the tallest of the shields' texts, so nothing moves when it changes
    local about = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    about:SetPoint("TOPLEFT", box, "TOPLEFT", LABEL_X + 10, y)
    about:SetWidth(MIN_W - SIDE_W - 110)
    about:SetJustifyH("LEFT")
    about:SetSpacing(4)
    local function text(key) return L["SHIELD_ABOUT_" .. key] .. "\n\n" .. L.BARRIER_ABOUT end
    local tallest = 0
    for _, key in ipairs(ns.Barrier.KEYS) do
        about:SetText(text(key))
        tallest = max(tallest, about:GetStringHeight() or 0)
    end
    refreshers[#refreshers + 1] = function() about:SetText(text(ns.SelectedShield())) end
    y = y - tallest - 12
end

function BUILD.blook()
    section(L.H_LOOK)
    dropdown(L.BARRIER_SKIN, L.BARRIER_SKIN_TIP, function()
        local list = {}
        for _, k in ipairs(ns.Barrier.SKINS) do list[#list + 1] = { value = k, text = L["BARRIER_SKIN_" .. k] } end
        return list
    end, bget("skin"), bset("skin"))
    colorRow(bcfg, bset("color"))
    checkbox(L.BARRIER_GRADIENT, nil, bget("gradient"), bset("gradient"))
    slider(L.SIZE, L.SIZE_TIP, 0.4, 3, 0.05, bget("scale"), bset("scale"), pct)
    slider(L.OPACITY, nil, 0.1, 1, 0.05, bget("alpha"), bset("alpha"), pct)
    section(L.H_BARRIER_SHOW)
    checkbox(L.BARRIER_TEXT, L.BARRIER_TEXT_TIP, bget("showText"), bset("showText"))
    checkbox(L.BARRIER_TIME, L.BARRIER_TIME_TIP, bget("timeAbove"), bset("timeAbove"))
    checkbox(L.BARRIER_MIRROR, L.BARRIER_MIRROR_TIP, bget("mirror"), bset("mirror"))
    checkbox(L.BARRIER_REVERSE, L.BARRIER_REVERSE_TIP, bget("reverse"), bset("reverse"))
end

function BUILD.bposition()
    section(L.H_POSITION)
    button(L.PLACE, L.BARRIER_PLACE_TIP, L.PLACE_BTN, function() ns.Mover:Start(ns.Mover.DefaultKeys(ns.SelectedShield())) end)
    local function px(v) return ("%d"):format(floor(v + 0.5)) end
    slider(L.POS_X, L.POS_X_TIP, -1200, 1200, 1, bget("x"), bset("x"), px)
    slider(L.POS_Y, L.POS_Y_TIP, -800, 800, 1, bget("y"), bset("y"), px)
    button("", nil, L.BARRIER_RESET_PLACE, function()
        ns.ResetLayout(ns.SelectedShield())
        ns.Barrier.SettingsChanged()
        refresh()
    end)
    section(L.H_TRY)
    button(L.PREVIEW, L.BARRIER_TEST_TIP, L.BARRIER_TEST, function() ns.Barrier.Test(ns.SelectedShield()) end)
    button("", nil, L.TEST_ALL, function() ns.Engine.Test() end)
end

function BUILD.general()
    section(L.H_GENERAL)
    slider(L.TEST_DURATION, nil, 2, 30, 1, function() return ns.db.testDuration end,
        function(v) ns.db.testDuration = v end, function(v) return ("%d s"):format(v) end)
    checkbox(L.AUTO_ENABLE, L.AUTO_ENABLE_TIP, function() return ns.db.autoEnable end,
        function(v) ns.SetAutoEnable(v) end)
    checkbox(L.CDM_AUTO, L.CDM_AUTO_TIP, function() return ns.db.cdmAuto end,
        function(v) ns.SetCdmAuto(v) end)
    checkbox(L.CDM_HIDE, L.CDM_HIDE_TIP, function() return ns.db.cdmHide == true end,
        function(v) ns.SetCdmHide(v) end)
    checkbox(L.CDM_HIDE_COOLDOWNS, L.CDM_HIDE_COOLDOWNS_TIP, function() return ns.db.cdmHideCooldowns == true end,
        function(v) ns.SetCdmHideCooldowns(v) end)
    checkbox(L.GAME_ALERTS, L.GAME_ALERTS_TIP, function() return ns.db.gameAlerts end,
        function(v) ns.SetGameAlerts(v) end)
    checkbox(L.GAME_DATA, L.GAME_DATA_TIP, function() return ns.db.gameData end,
        function(v) ns.SetGameData(v) end)
    checkbox(L.GAME_ALERT, L.GAME_ALERT_TIP, function() return ns.db.gameAlert end,
        function(v) ns.SetGameAlert(v) end)
    checkbox(L.WINDOW_SOUNDS, L.WINDOW_SOUNDS_TIP, function() return ns.db.windowSounds end,
        function(v) ns.db.windowSounds = v end)
    checkbox(L.DEBUG, L.DEBUG_TIP, function() return ns.debug end, function(v) ns.SetDebug(v) end)
    section(L.H_RESET)
    button("", nil, L.RESET_WINDOW, function() O:ResetWindow() end)
    button("", nil, L.RESET_ALL, function() StaticPopup_Show("MAGEPROCS_RESET_ALL") end)
    section(L.H_COMMANDS)
    paragraph(table.concat({ L.HELP_OPEN, L.HELP_TEST, L.HELP_MOVE, L.HELP_RESET, L.HELP_DEBUG, L.HELP_STATUS, L.HELP_ERRORS }, "\n"))
end

-- Sounds: the channel they play on, and the player's own files (each proc picks its sound in
-- its Display tab)
local function addSound()
    ns.Ask({ title = L.SOUND_ADD_TITLE, text = L.SOUND_ADD_TEXT:format(ns.Sound.FOLDER), edit = true, value = "",
        maxLetters = 200, okText = L.SOUND_ADD_OK,
        onOk = function(t)
            local key, err = ns.Sound.Add(t)
            if not key then return err end
            ns.Sound.Play(key, true)       -- heard now, or a chat line says why not
            O:Refresh()
        end })
end

local function removeSound(key)
    ns.Ask({ title = L.SOUND_REMOVE_TITLE, text = L.SOUND_REMOVE_TEXT:format(ns.Sound.Name(key)),
        okText = L.SOUND_REMOVE,
        onOk = function()
            ns.Sound.Remove(key)
            O:Refresh()
        end })
end

function BUILD.sounds()
    section(L.H_SOUND_PLAY)
    dropdown(L.SOUND_CHANNEL, L.SOUND_CHANNEL_TIP, function()
        local list = {}
        for _, c in ipairs(ns.Sound.CHANNELS) do list[#list + 1] = { value = c, text = L["CH_" .. c] } end
        return list
    end, function() return ns.db.soundChannel end, function(v) ns.db.soundChannel = v; ns.Sound.SyncNative() end)
    checkbox(L.SOUND_GAME, L.SOUND_GAME_TIP, function() return ns.db.soundGame end,
        function(v) ns.SetSoundGame(v) end)
    section(L.H_SOUND_YOURS)
    paragraph(L.SOUNDS_HOWTO)
    button(L.SOUND_FOLDER, L.SOUND_FOLDER_TIP, L.SHOW_FOLDER, function()
        ns.Ask({ title = L.SOUND_FOLDER, text = L.SOUND_FOLDER_TEXT, edit = true, readOnly = true,
            value = ns.Sound.FOLDER, okText = L.CLOSE, cancelText = false })
    end)
    button(L.SOUND_FILES, L.SOUND_FILES_TIP, L.SOUND_ADD_BTN, addSound)
    -- The list: one row per sound (rows made for the most there can be, the unused ones
    -- hidden), and a line in their place when there are none. The page is as tall as the list.
    local pg, top = box, y
    local none = paragraph(L.SOUNDS_NONE)
    y = top
    local rows = {}
    for i = 1, ns.Sound.MAX_CUSTOM do
        local r = CreateFrame("Frame", nil, box)
        r:SetPoint("TOPLEFT", box, "TOPLEFT", 0, y)
        r:SetPoint("RIGHT", box, "RIGHT", -12, 0)
        r:SetHeight(ROW_H)
        local name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        name:SetPoint("TOPLEFT", r, "TOPLEFT", LABEL_X + 10, -2)
        name:SetPoint("RIGHT", r, "LEFT", cx - 8, 0)
        name:SetJustifyH("LEFT")
        local file = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        file:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -1)
        file:SetPoint("RIGHT", r, "LEFT", cx - 8, 0)
        file:SetJustifyH("LEFT")
        local play = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
        play:SetSize(floor(cw / 2) - 3, 22)
        play:SetPoint("LEFT", r, "LEFT", cx, 0)
        play:SetText(L.PLAY)
        play:SetScript("OnClick", function() ns.Sound.Play(r.key, true) end)
        local remove = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
        remove:SetSize(floor(cw / 2) - 3, 22)
        remove:SetPoint("LEFT", play, "RIGHT", 6, 0)
        remove:SetText(L.SOUND_REMOVE)
        remove:SetScript("OnClick", function() removeSound(r.key) end)
        r.name, r.file = name, file
        rows[i] = r
        y = y - ROW_H
    end
    refreshers[#refreshers + 1] = function()
        local list = ns.db.customSounds
        for i, r in ipairs(rows) do
            local c = list[i]
            r:SetShown(c ~= nil)
            if c then
                r.key = "c" .. c.id
                r.name:SetText(c.name)
                r.file:SetText(c.file)
            end
        end
        none:SetShown(#list == 0)
        pg:SetHeight(-top + max(#list, 1) * ROW_H + 24)
    end
end

-- Profiles: every proc's and every reminder's settings under a name, one per character
function BUILD.profiles()
    local function names()
        local list = {}
        for _, n in ipairs(ns.ProfileNames()) do list[#list + 1] = { value = n, text = n } end
        return list
    end
    section(L.H_PROFILE_THIS)
    dropdown(L.PROFILE, L.PROFILE_TIP, names, function() return ns.profileName end,
        function(v) if v ~= ns.profileName then ns.SwitchProfile(v) end end)
    dropdown(L.PROFILE_NEW, L.PROFILE_NEW_TIP, names, function() return ns.db.defaultProfile end,
        function(v) ns.SetDefaultProfile(v) end)
    section(L.H_PROFILE_MANAGE)
    button(L.P_MANAGE, L.P_MANAGE_TIP, L.SAVE_AS, function() ns.ProfileSaveAs() end)
    button("", nil, L.RENAME, function() ns.ProfileRename() end)
    button("", nil, L.DELETE, function() ns.ProfileDelete() end)
    section(L.H_PROFILE_SHARE)
    button(L.P_SHARE, L.P_SHARE_TIP, L.EXPORT, function() ns.ProfileExport() end)
    button("", nil, L.IMPORT, function() ns.ProfileImport() end)
    section(L.H_PROFILE_ABOUT)
    paragraph(L.PROFILES_ABOUT)
end

----------------------------------------------------------------------
-- Proc list (left), header (top), tabs
----------------------------------------------------------------------
local DOT = ns.MEDIA .. "Textures\\dot"

-- What the options page shows: the settings for the whole addon ("general"), a proc ("procs")
-- or a buff reminder ("reminders")
local SECTIONS = { general = true, procs = true, reminders = true, timers = true, barrier = true, iceblock = true }
local function Section() return SECTIONS[ns.db.section] and ns.db.section or "procs" end

-- One entry of a list: icon, name, a small line under it, and an on/off dot
local ENTRY_H, ENTRY_STEP = 34, 38
local function Entry(side, top, onClick)
    local b = CreateFrame("Button", nil, side)
    b:SetSize(SIDE_W - 12, ENTRY_H)
    b:SetPoint("TOPLEFT", side, "TOPLEFT", 6, top)
    local e = { button = b }
    e.bg = b:CreateTexture(nil, "BACKGROUND")
    e.bg:SetAllPoints()
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.06)
    e.mark = b:CreateTexture(nil, "ARTWORK")
    e.mark:SetPoint("TOPLEFT"); e.mark:SetPoint("BOTTOMLEFT"); e.mark:SetWidth(3)
    e.mark:SetColorTexture(ACCENT_R, ACCENT_G, ACCENT_B, 1)
    e.icon = b:CreateTexture(nil, "ARTWORK")
    e.icon:SetSize(28, 28)
    e.icon:SetPoint("LEFT", b, "LEFT", 9, 0)
    e.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    e.name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    e.name:SetPoint("TOPLEFT", e.icon, "TOPRIGHT", 8, -1)
    e.name:SetPoint("RIGHT", b, "RIGHT", -20, 0)
    e.name:SetJustifyH("LEFT")
    e.name:SetWordWrap(false)
    e.spec = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    e.spec:SetPoint("BOTTOMLEFT", e.icon, "BOTTOMRIGHT", 8, 1)
    e.spec:SetWidth(SIDE_W - 12 - 45 - 20)           -- from after the icon to before the dot
    e.spec:SetJustifyH("LEFT")
    e.spec:SetWordWrap(false)
    e.dot = b:CreateTexture(nil, "OVERLAY")
    e.dot:SetTexture(DOT)
    e.dot:SetSize(12, 12)
    e.dot:SetPoint("RIGHT", b, "RIGHT", -7, 0)
    b:SetScript("OnClick", onClick)
    return e
end

-- on = nil: an entry with no switch (General). noState: the small line says something else
-- (a proc's value), the dot alone tells on or off
local function Paint(e, sel, on, icon, name, spec, noState)
    e.icon:SetTexture(icon)
    e.name:SetText(name)
    e.spec:SetText((on == nil or noState) and spec or (spec .. "  -  " .. (on and L.ON or L.OFF)))
    if sel then e.bg:SetColorTexture(ACCENT_R * 0.3, ACCENT_G * 0.3, ACCENT_B * 0.35, 0.95)
    else e.bg:SetColorTexture(1, 1, 1, 0.03) end
    e.mark:SetShown(sel)
    e.dot:SetShown(on ~= nil)
    if on then e.dot:SetVertexColor(0.3, 1, 0.4) else e.dot:SetVertexColor(0.35, 0.35, 0.35) end
end

local function BuildProcList(side)
    O.procButtons, O.reminderButtons = {}, {}
    -- The list scrolls with the mouse wheel when it is taller than the window
    local sf = CreateFrame("ScrollFrame", nil, side)
    sf:SetPoint("TOPLEFT", side, "TOPLEFT", 0, 0)
    sf:SetPoint("BOTTOMRIGHT", side, "BOTTOMRIGHT", 0, 0)
    local list = CreateFrame("Frame", nil, sf)
    list:SetSize(SIDE_W, 100)
    sf:SetScrollChild(list)
    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(self, delta)
        local maxV = max(0, (list:GetHeight() or 0) - (self:GetHeight() or 0))
        self:SetVerticalScroll(U.Clamp((self:GetVerticalScroll() or 0) - delta * ENTRY_STEP, 0, maxV))
    end)
    O.sideScroll, O.sideList = sf, list
    side = list
    -- General: what applies to the whole addon, once, at the top
    local general = Entry(side, -6, function() ns.SelectGeneral() end)
    general.icon:SetTexCoord(0, 1, 0, 1)
    refreshers[#refreshers + 1] = function()
        Paint(general, Section() == "general", nil, ns.MEDIA .. "icon", L.H_GENERAL, L.GENERAL_SUB)
    end
    O.generalButton = general.button
    local cap = side:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    cap:SetPoint("TOPLEFT", side, "TOPLEFT", 10, -6 - ENTRY_H - 10)
    cap:SetText(L.SIDEBAR_TITLE)
    local top = -6 - ENTRY_H - 26
    -- The procs, then the cooldowns under a title of their own (the same pages)
    local order = {}
    for _, p in ipairs(ns.PROCS) do if p.kind ~= "cooldown" and not p.custom then order[#order + 1] = p end end
    local firstCooldown = #order + 1
    for _, p in ipairs(ns.PROCS) do if p.kind == "cooldown" then order[#order + 1] = p end end
    for i, p in ipairs(order) do
        local key = p.key
        if i == firstCooldown then
            local ccap = side:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            ccap:SetPoint("TOPLEFT", side, "TOPLEFT", 10, top - 10)
            ccap:SetText(L.SIDEBAR_COOLDOWNS)
            top = top - 26
        end
        local e = Entry(side, top, function() ns.Select(key) end)
        top = top - ENTRY_STEP
        refreshers[#refreshers + 1] = function()
            local P = ns.Info(key)
            Paint(e, Section() == "procs" and ns.Selected() == key, ns.Cfg(key).enabled,
                P.icon, P.name, L["SPEC_" .. p.spec] .. " - " .. valueWord(p), true)
        end
        -- What the proc is worth, and whether it is on
        e.button:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(ns.Info(key).name, 1, 1, 1)
            GameTooltip:AddLine(valueWord(p) .. " - " .. L["VH_" .. key], nil, nil, nil, true)
            GameTooltip:AddLine(ns.Cfg(key).enabled and L.ON or L.OFF, 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end)
        e.button:SetScript("OnLeave", function() GameTooltip:Hide() end)
        O.procButtons[key] = e.button
    end
    -- The buff reminders, under the procs
    local rcap = side:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    rcap:SetPoint("TOPLEFT", side, "TOPLEFT", 10, top - 10)
    rcap:SetText(L.SIDEBAR_REMINDERS)
    top = top - 26
    for _, key in ipairs(ns.REMINDER_KEYS) do
        local e = Entry(side, top, function() ns.SelectReminder(key) end)
        top = top - ENTRY_STEP
        refreshers[#refreshers + 1] = function()
            Paint(e, Section() == "reminders" and ns.SelectedReminder() == key, ns.RCfg(key).enabled,
                ns.Reminder.Icon(key), ns.Reminder.Name(key), L.REM_KIND)
        end
        O.reminderButtons[key] = e.button
    end
    -- The Polymorph timer, under the reminders
    local tcap = side:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    tcap:SetPoint("TOPLEFT", side, "TOPLEFT", 10, top - 10)
    tcap:SetText(L.SIDEBAR_TIMERS)
    top = top - 26
    local sheep = Entry(side, top, function() ns.SelectTimer() end)
    refreshers[#refreshers + 1] = function()
        Paint(sheep, Section() == "timers", ns.TCfg(ns.Sheep.KEY).enabled, ns.Sheep.Icon(), ns.Sheep.Name(), L.SHEEP_KIND)
    end
    O.timerButton = sheep.button
    top = top - ENTRY_STEP
    -- The Ice Block timer under it (1.15.0)
    local ice = Entry(side, top, function() ns.SelectIceBlock() end)
    refreshers[#refreshers + 1] = function()
        Paint(ice, Section() == "iceblock", ns.TCfg(ns.IceBlock.KEY).enabled, ns.IceBlock.Icon(), ns.IceBlock.Name(),
            L.ICEBLOCK_KIND)
    end
    O.iceButton = ice.button
    top = top - ENTRY_STEP
    -- The shield bars under it, one entry each (1.12.0)
    O.shieldButtons = {}
    for _, key in ipairs(ns.Barrier.KEYS) do
        local e = Entry(side, top, function() ns.SelectBarrier(key) end)
        refreshers[#refreshers + 1] = function()
            Paint(e, Section() == "barrier" and ns.SelectedShield() == key, ns.TCfg(key).enabled, ns.Barrier.Icon(key),
                ns.Barrier.Name(key), L.BARRIER_KIND)
        end
        O.shieldButtons[key] = e.button
        top = top - ENTRY_STEP
    end
    O.barrierButton = O.shieldButtons[ns.Barrier.KEY]
    -- The player's own buffs, at the end (the list changes: the entries are laid out again on
    -- every refresh), and the entry that adds one
    local ycap = side:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    ycap:SetPoint("TOPLEFT", side, "TOPLEFT", 10, top - 10)
    ycap:SetText(L.SIDEBAR_CUSTOM)
    top = top - 26
    local customTop = top
    O.customButtons = {}
    local entries = {}
    O.customRemoveButtons = {}
    for i = 1, ns.CUSTOM_MAX do
        -- A click opens its pages; a right-click asks to remove it
        local e = Entry(side, top, function(_, mouse)
            local p = ns.Customs()[i]
            if not p then return end
            if mouse == "RightButton" then ns.AskRemoveCustomBuff(p.key) else ns.Select(p.key) end
        end)
        e.button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        e.button:SetScript("OnEnter", function(self)
            local p = ns.Customs()[i]
            if not p then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(ns.Info(p.key).name, 1, 1, 1)
            GameTooltip:AddLine(L.VH_custom, nil, nil, nil, true)
            if p.customId then GameTooltip:AddLine(L.CUSTOM_ID:format(p.customId), 0.6, 0.6, 0.6) end
            GameTooltip:AddLine(ns.Cfg(p.key).enabled and L.ON or L.OFF, 0.6, 0.6, 0.6)
            GameTooltip:AddLine(L.CUSTOM_REMOVE_HINT, 0.6, 0.6, 0.6, true)
            GameTooltip:Show()
        end)
        e.button:SetScript("OnLeave", function() GameTooltip:Hide() end)
        -- Removed from the list itself (reported on 1.12.0: "I can't delete the one I added": the
        -- button was only on its Info tab): a small cross left of its dot
        local x = CreateFrame("Button", nil, e.button)
        x:SetSize(14, 14)
        x:SetPoint("RIGHT", e.dot, "LEFT", -5, 0)
        x:SetNormalTexture("Interface\\Buttons\\UI-StopButton")
        x:SetHighlightTexture("Interface\\Buttons\\UI-StopButton", "ADD")
        x:SetScript("OnClick", function()
            local p = ns.Customs()[i]
            if p then ns.AskRemoveCustomBuff(p.key) end
        end)
        tooltip(x, L.CUSTOM_REMOVE_OK, L.CUSTOM_REMOVE_TIP)
        e.name:SetPoint("RIGHT", e.button, "RIGHT", -38, 0)
        entries[i] = e
        O.customButtons[i] = e.button
        O.customRemoveButtons[i] = x
    end
    local add = Entry(side, top, function() ns.AskCustomBuff() end)
    add.icon:SetTexCoord(0, 1, 0, 1)
    O.addCustomButton = add.button
    tooltip(add.button, L.CUSTOM_ADD, L.CUSTOM_ADD_TIP)
    refreshers[#refreshers + 1] = function()
        local list, t = ns.Customs(), customTop
        for i, e in ipairs(entries) do
            local p = list[i]
            e.button:SetShown(p ~= nil)
            if p then
                e.button:SetPoint("TOPLEFT", side, "TOPLEFT", 6, t)
                t = t - ENTRY_STEP
                local P = ns.Info(p.key)
                Paint(e, Section() == "procs" and ns.Selected() == p.key, ns.Cfg(p.key).enabled, P.icon, P.name, L.SPEC_custom)
            end
        end
        add.button:SetPoint("TOPLEFT", side, "TOPLEFT", 6, t)
        add.button:SetShown(#list < ns.CUSTOM_MAX)
        Paint(add, false, nil, "Interface\\PaperDollInfoFrame\\Character-Plus", L.CUSTOM_ADD,
            L.CUSTOM_ADD_SUB:format(#list, ns.CUSTOM_MAX))
        side:SetHeight(-(t - ENTRY_STEP) + 6)
    end
    side:SetHeight(-(top - ENTRY_STEP) + 6)
end

local function BuildHeader(head)
    box, y, cx, cw = head, -4, 150, 190
    local icon = head:CreateTexture(nil, "ARTWORK")
    icon:SetSize(36, 36)
    icon:SetPoint("TOPLEFT", head, "TOPLEFT", LABEL_X + 2, -6)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local name = head:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -1)
    local sub = head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)
    sub:SetTextColor(0.78, 0.78, 0.78)
    refreshers[#refreshers + 1] = function()
        local key = ns.Selected()
        local P = ns.Info(key)
        icon:SetTexture(P.icon)
        name:SetText(P.name)
        sub:SetText(L["SPEC_" .. ns.PROC_BY[key].spec] .. "  -  " .. P.label)
    end
    y = -52
    checkbox(L.ENABLED, L.ENABLED_TIP, function() return ns.Cur().enabled end, function(v) ns.SetOption("enabled", v) end)
    dropdown(L.THEME, L.THEME_TIP, function()
        local list = {}
        for _, t in ipairs(ns.THEMES) do list[#list + 1] = { value = t.key, text = L["THEME_" .. t.key] } end
        return list
    end, ns.CurrentTheme, function(v) ns.ApplyTheme(v) end, L.THEME_CUSTOM)
    -- Another proc's whole look onto this one, in one click (a choice, not a setting: it shows
    -- no proc once done)
    dropdown(L.COPY_FROM, L.COPY_FROM_TIP, function()
        local list, cur = {}, ns.Selected()
        for _, p in ipairs(ns.PROCS) do
            if p.key ~= cur then list[#list + 1] = { value = p.key, text = ns.Info(p.key).name } end
        end
        return list
    end, function() return nil end, function(v) ns.CopyLook(v) end, L.COPY_FROM_PICK)
    local hint = head:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", head, "TOPLEFT", LABEL_X + 2, y - 10)
    hint:SetWidth(cx + cw - LABEL_X)
    hint:SetJustifyH("LEFT")
    hint:SetText(L.HEADER_HINT)
    buildPreview(head)
    refreshers[#refreshers + 1] = refreshPreview
end

-- General's header: the addon's icon, name and version, and what this page is for
local function BuildGeneralHeader(head)
    local icon = head:CreateTexture(nil, "ARTWORK")
    icon:SetSize(36, 36)
    icon:SetPoint("TOPLEFT", head, "TOPLEFT", LABEL_X + 2, -6)
    icon:SetTexture(ns.MEDIA .. "icon")
    local name = head:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -1)
    name:SetText(L.H_GENERAL)
    local sub = head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)
    sub:SetTextColor(0.78, 0.78, 0.78)
    refreshers[#refreshers + 1] = function()
        sub:SetText("SunAuras  -  " .. L.VERSION:format(ns.version) .. "  -  " .. L.PROFILE_IN_USE:format(ns.profileName))
    end
    local hint = head:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    hint:SetPoint("TOPLEFT", head, "TOPLEFT", LABEL_X + 2, -62)
    hint:SetPoint("RIGHT", head, "RIGHT", -16, 0)
    hint:SetJustifyH("LEFT")
    hint:SetSpacing(3)
    hint:SetText(L.GENERAL_HINT)
end

-- The preview box at the top right of a reminder's or the timer's header, the same size and
-- place as a proc's; what it shows goes in the holder at its centre
local function previewBox(head)
    local frame = CreateFrame("Frame", nil, head)
    frame:SetSize(Styles.BASE_W * PREVIEW_SCALE + 12, Styles.BASE_H * PREVIEW_SCALE + 30)
    frame:SetPoint("TOPRIGHT", head, "TOPRIGHT", -2, -2)
    pcall(frame.SetClipsChildren, frame, true)
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(); bg:SetColorTexture(0.02, 0.01, 0.05, 0.95)
    local edgeTex = {}
    for i = 1, 4 do
        edgeTex[i] = frame:CreateTexture(nil, "BORDER")
        edgeTex[i]:SetColorTexture(ACCENT_R, ACCENT_G, ACCENT_B, 0.35)
    end
    edgeTex[1]:SetPoint("TOPLEFT"); edgeTex[1]:SetPoint("TOPRIGHT"); edgeTex[1]:SetHeight(1)
    edgeTex[2]:SetPoint("BOTTOMLEFT"); edgeTex[2]:SetPoint("BOTTOMRIGHT"); edgeTex[2]:SetHeight(1)
    edgeTex[3]:SetPoint("TOPLEFT"); edgeTex[3]:SetPoint("BOTTOMLEFT"); edgeTex[3]:SetWidth(1)
    edgeTex[4]:SetPoint("TOPRIGHT"); edgeTex[4]:SetPoint("BOTTOMRIGHT"); edgeTex[4]:SetWidth(1)
    local cap = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    cap:SetPoint("BOTTOM", frame, "BOTTOM", 0, 5)
    cap:SetText(L.LIVE_PREVIEW)
    local holder = CreateFrame("Frame", nil, frame)
    holder:SetSize(10, 10)
    holder:SetPoint("CENTER", frame, "CENTER", 0, 8)
    return holder
end

-- A buff reminder's header: icon, name, on/off, and its line as it is set up now
local function BuildReminderHeader(head)
    box, y, cx, cw = head, -4, 150, 190
    local icon = head:CreateTexture(nil, "ARTWORK")
    icon:SetSize(36, 36)
    icon:SetPoint("TOPLEFT", head, "TOPLEFT", LABEL_X + 2, -6)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local name = head:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -1)
    local sub = head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)
    sub:SetTextColor(0.78, 0.78, 0.78)
    sub:SetText(L.H_REMINDER)
    refreshers[#refreshers + 1] = function()
        local key = ns.SelectedReminder()
        icon:SetTexture(ns.Reminder.Icon(key))
        name:SetText(ns.Reminder.Name(key))
    end
    y = -52
    checkbox(L.R_ENABLED, L.R_ENABLED_TIP, rget("enabled"), rset("enabled"))
    local hint = head:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", head, "TOPLEFT", LABEL_X + 2, y - 10)
    hint:SetWidth(cx + cw - LABEL_X)
    hint:SetJustifyH("LEFT")
    hint:SetText(L.R_HEADER_HINT)
    local holder = previewBox(head)
    local view = ns.Reminder.NewView(holder)
    O.reminderPreview = view
    refreshers[#refreshers + 1] = function()
        local key = ns.SelectedReminder()
        local cfg = ns.RCfg(key)
        view:ApplyLook(cfg)
        view:SetLines(ns.Reminder.DemoLines(key))
        holder:SetAlpha(cfg.alpha)
    end
end

-- The Polymorph timer's header: icon, name, on/off, and the sheep as it is set up now
local function BuildTimerHeader(head)
    box, y, cx, cw = head, -4, 150, 190
    local icon = head:CreateTexture(nil, "ARTWORK")
    icon:SetSize(36, 36)
    icon:SetPoint("TOPLEFT", head, "TOPLEFT", LABEL_X + 2, -6)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local name = head:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -1)
    local sub = head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)
    sub:SetTextColor(0.78, 0.78, 0.78)
    sub:SetText(L.SHEEP_KIND)
    refreshers[#refreshers + 1] = function()
        icon:SetTexture(ns.Sheep.Icon())
        name:SetText(ns.Sheep.Name())
    end
    y = -52
    checkbox(L.SHEEP_ENABLED, L.SHEEP_ENABLED_TIP, tget("enabled"), tset("enabled"))
    local hint = head:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", head, "TOPLEFT", LABEL_X + 2, y - 10)
    hint:SetWidth(cx + cw - LABEL_X)
    hint:SetJustifyH("LEFT")
    hint:SetText(L.SHEEP_HEADER_HINT)
    local holder = previewBox(head)
    local view = ns.Sheep.NewPreview(holder)
    view.frame:SetScale(PREVIEW_SCALE * 1.4)
    O.timerPreview = view
    refreshers[#refreshers + 1] = function()
        local cfg = ns.TCfg(ns.Sheep.KEY)
        view.Apply(cfg)
        holder:SetAlpha(cfg.alpha)
    end
end

-- The Ice Block timer's header: icon, name, on/off, and the timer as it is set up now
local function BuildIceHeader(head)
    box, y, cx, cw = head, -4, 150, 190
    local icon = head:CreateTexture(nil, "ARTWORK")
    icon:SetSize(36, 36)
    icon:SetPoint("TOPLEFT", head, "TOPLEFT", LABEL_X + 2, -6)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local name = head:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -1)
    local sub = head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)
    sub:SetTextColor(0.78, 0.78, 0.78)
    sub:SetText(L.ICEBLOCK_KIND)
    refreshers[#refreshers + 1] = function()
        icon:SetTexture(ns.IceBlock.Icon())
        name:SetText(ns.IceBlock.Name())
    end
    y = -52
    checkbox(L.SHEEP_ENABLED, L.ICEBLOCK_ENABLED_TIP, iget("enabled"), iset("enabled"))
    local hint = head:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", head, "TOPLEFT", LABEL_X + 2, y - 10)
    hint:SetWidth(cx + cw - LABEL_X)
    hint:SetJustifyH("LEFT")
    hint:SetText(L.ICEBLOCK_HEADER_HINT)
    local holder = previewBox(head)
    local view = ns.IceBlock.NewPreview(holder)
    view.frame:SetScale(PREVIEW_SCALE * 1.4)
    O.icePreview = view
    refreshers[#refreshers + 1] = function()
        local cfg = ns.TCfg(ns.IceBlock.KEY)
        view.Apply(cfg)
        holder:SetAlpha(cfg.alpha)
    end
end

-- The shield bar's header: icon, name, on/off, and the bar as it is set up now
local function BuildBarrierHeader(head)
    box, y, cx, cw = head, -4, 150, 190
    local icon = head:CreateTexture(nil, "ARTWORK")
    icon:SetSize(36, 36)
    icon:SetPoint("TOPLEFT", head, "TOPLEFT", LABEL_X + 2, -6)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local name = head:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -1)
    local sub = head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)
    sub:SetTextColor(0.78, 0.78, 0.78)
    sub:SetText(L.BARRIER_KIND)
    refreshers[#refreshers + 1] = function()
        icon:SetTexture(ns.Barrier.Icon(ns.SelectedShield()))
        name:SetText(ns.Barrier.Name(ns.SelectedShield()))
    end
    y = -52
    checkbox(L.BARRIER_ENABLED, L.BARRIER_ENABLED_TIP, bget("enabled"), bset("enabled"))
    local hint = head:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", head, "TOPLEFT", LABEL_X + 2, y - 10)
    hint:SetWidth(cx + cw - LABEL_X)
    hint:SetJustifyH("LEFT")
    hint:SetText(L.BARRIER_HEADER_HINT)
    local holder = previewBox(head)
    local view = ns.Barrier.NewPreview(holder)
    view.frame:SetScale(PREVIEW_SCALE * 1.1)
    O.barrierPreview = view
    refreshers[#refreshers + 1] = function()
        local cfg = bcfg()
        view.Apply(cfg)
        holder:SetAlpha(cfg.alpha)
    end
end

local tabs, pages = {}, {}
O.tabs, O.pages = tabs, pages

local function BuildTabs(bar)
    -- Every tab's name, then the room around each one: less when the names are long (Spanish),
    -- so all of a proc's tabs (the most) fit the window at its narrowest
    local texts, total = {}, 0
    for i, key in ipairs(TABS) do
        local b = CreateFrame("Button", nil, bar)
        local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        fs:SetPoint("CENTER", b, "CENTER", 0, 1)
        fs:SetText(L["TAB_" .. key])
        texts[key] = fs
    end
    for _, key in ipairs(PROC_TABS) do total = total + (texts[key]:GetStringWidth() or 60) end
    local pad = U.Clamp(floor((MIN_W - SIDE_W - 40 - total) / #PROC_TABS) - 2, 10, 22)
    for _, key in ipairs(TABS) do
        local fs = texts[key]
        local b = fs:GetParent()
        b:SetSize((fs:GetStringWidth() or 60) + pad, TAB_H)
        local bg = b:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(); bg:SetColorTexture(1, 1, 1, 0.04)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.06)
        local under = b:CreateTexture(nil, "ARTWORK")
        under:SetHeight(2)
        under:SetPoint("BOTTOMLEFT"); under:SetPoint("BOTTOMRIGHT")
        under:SetColorTexture(ACCENT_R, ACCENT_G, ACCENT_B, 1)
        b:SetScript("OnClick", function() O:ShowTab(key) end)
        tabs[key] = { button = b, text = fs, under = under, bg = bg }
    end
    local line = bar:CreateTexture(nil, "BACKGROUND")
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT"); line:SetPoint("BOTTOMRIGHT")
    line:SetColorTexture(ACCENT_R, ACCENT_G, ACCENT_B, 0.3)
end

-- The tabs of what is shown (General's, a proc's or a reminder's), one after the other
local TAB_LISTS = { general = GEN_TABS, procs = PROC_TABS, reminders = REM_TABS, timers = TIMER_TABS, barrier = BARRIER_TABS,
    iceblock = ICE_TABS }
local function TabList() return TAB_LISTS[Section()] end

local function LayoutTabs()
    for _, t in pairs(tabs) do t.button:Hide() end
    local x = 4
    for _, key in ipairs(TabList()) do
        local b = tabs[key].button
        b:ClearAllPoints()
        b:SetPoint("BOTTOMLEFT", O.bar, "BOTTOMLEFT", x, 0)
        b:Show()
        x = x + b:GetWidth() + 2
    end
end

function O:ShowTab(key)
    local list, found = TabList(), false
    for _, k in ipairs(list) do if k == key then found = true end end
    if not (found and pages[key]) then key = list[1] end
    for k, t in pairs(tabs) do
        local on = k == key
        t.under:SetShown(on)
        t.bg:SetColorTexture(1, 1, 1, on and 0.1 or 0.04)
        if on then t.text:SetTextColor(1, 1, 1) else t.text:SetTextColor(0.75, 0.68, 0.85) end
    end
    for k, pg in pairs(pages) do pg:SetShown(k == key) end
    self.scroll:SetScrollChild(pages[key])
    if self.scroll.SetVerticalScroll then self.scroll:SetVerticalScroll(0) end
    self.tab = key
    local s = Section()
    if s == "reminders" then ns.db.reminderTab = key
    elseif s == "procs" then ns.db.optionsTab = key
    elseif s == "timers" then ns.db.timerTab = key
    elseif s == "iceblock" then ns.db.iceTab = key
    elseif s == "barrier" then ns.db.barrierTab = key end
end

-- General's header and page, a proc's, a reminder's or the timer's, as the choice in the list says
function O:ApplySection()
    local s = Section()
    if self.section == s then return end
    self.section = s
    self.genHead:SetShown(s == "general")
    self.procHead:SetShown(s == "procs")
    self.remHead:SetShown(s == "reminders")
    self.timerHead:SetShown(s == "timers")
    self.iceHead:SetShown(s == "iceblock")
    self.barrierHead:SetShown(s == "barrier")
    LayoutTabs()
    self:ShowTab((s == "reminders" and ns.db.reminderTab) or (s == "procs" and ns.db.optionsTab)
        or (s == "timers" and ns.db.timerTab) or (s == "iceblock" and ns.db.iceTab)
        or (s == "barrier" and ns.db.barrierTab) or "general")
end

----------------------------------------------------------------------
-- The window
----------------------------------------------------------------------
local WIN_NAME = "MageProcsOptions"

local function SavePlace(f)
    local point, _, relPoint, x, yy = f:GetPoint(1)
    if not point then return end
    local w = ns.db.window or {}
    ns.db.window = w
    w.point, w.relPoint, w.x, w.y = point, relPoint or point, floor(x + 0.5), floor(yy + 0.5)
    w.w, w.h = floor(f:GetWidth() + 0.5), floor(f:GetHeight() + 0.5)
end

-- Where the window goes: its saved place and size (kept inside the screen), or the default
local function Place(f)
    local w = ns.db.window
    local sw = UIParent:GetWidth() or 1920
    local sh = UIParent:GetHeight() or 1080
    local width = U.Clamp((w and w.w) or WIN_W, MIN_W, max(MIN_W, min(MAX_W, sw)))
    local height = U.Clamp((w and w.h) or WIN_H, MIN_H, max(MIN_H, min(MAX_H, sh - 40)))
    f:SetSize(width, height)
    f:ClearAllPoints()
    if w and w.point then
        f:SetPoint(w.point, UIParent, w.relPoint, w.x, w.y)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
    end
end

-- The game's usual sounds when a window opens or closes (on the effects channel, as its own
-- panels play them, so they follow the game's sound settings)
local function WindowSound(open)
    if not (ns.db and ns.db.windowSounds) then return end
    local kits = SOUNDKIT
    local id
    if open then id = (kits and kits.IG_CHARACTER_INFO_OPEN) or 839
    else id = (kits and kits.IG_CHARACTER_INFO_CLOSE) or 840 end
    pcall(PlaySound, id)
end

-- The window frame: the game's framed window, an older template, or a plain one
local function Frame()
    local ok, f = pcall(CreateFrame, "Frame", WIN_NAME, UIParent, "ButtonFrameTemplate")
    if ok and f then
        if ButtonFrameTemplate_HidePortrait then pcall(ButtonFrameTemplate_HidePortrait, f) end
        if ButtonFrameTemplate_HideButtonBar then pcall(ButtonFrameTemplate_HideButtonBar, f) end
        return f
    end
    ok, f = pcall(CreateFrame, "Frame", WIN_NAME, UIParent, "BasicFrameTemplateWithInset")
    if ok and f then return f end
    f = CreateFrame("Frame", WIN_NAME, UIParent)
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(f); bg:SetColorTexture(0.05, 0.04, 0.08, 0.95)
    local bar = f:CreateTexture(nil, "BORDER")
    bar:SetPoint("TOPLEFT"); bar:SetPoint("TOPRIGHT"); bar:SetHeight(24)
    bar:SetColorTexture(0.18, 0.12, 0.28, 1)
    local okClose, close = pcall(CreateFrame, "Button", nil, f, "UIPanelCloseButton")
    if not (okClose and close) then
        close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        close:SetSize(24, 20)
        close:SetText("X")
    end
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
    close:SetScript("OnClick", function() f:Hide() end)
    f.plain = true
    return f
end

function O:BuildWindow()
    local f = Frame()
    self.frame = f
    f:SetFrameStrata("HIGH")          -- under the color picker and the game's confirmation popups
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetResizable(true)
    if f.SetResizeBounds then pcall(f.SetResizeBounds, f, MIN_W, MIN_H, MAX_W, MAX_H)
    elseif f.SetMinResize then pcall(f.SetMinResize, f, MIN_W, MIN_H) end
    if f.SetDontSavePosition then pcall(f.SetDontSavePosition, f, true) end   -- MageProcs saves it
    Place(f)
    f:Hide()
    table.insert(UISpecialFrames, WIN_NAME)   -- Escape closes it

    local title = "SunAuras  |cff9d9d9d" .. L.VERSION:format(ns.version) .. "|r"
    if f.SetTitle and pcall(f.SetTitle, f, title) then
        -- the template's own title
    elseif f.TitleContainer and f.TitleContainer.TitleText then
        f.TitleContainer.TitleText:SetText(title)
    elseif f.TitleText then
        f.TitleText:SetText(title)
    else
        local fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        fs:SetPoint("TOP", f, "TOP", 0, -6)
        fs:SetText(title)
    end

    -- Moved by its title bar
    local drag = CreateFrame("Frame", nil, f)
    drag:SetPoint("TOPLEFT", f, "TOPLEFT", 4, 0)
    drag:SetPoint("TOPRIGHT", f, "TOPRIGHT", -28, 0)
    drag:SetHeight(24)
    drag:EnableMouse(true)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function() f:StartMoving() end)
    drag:SetScript("OnDragStop", function() f:StopMovingOrSizing(); SavePlace(f) end)
    tooltip(drag, "SunAuras", L.MOVE_WINDOW_TIP)
    self.dragBar = drag

    -- Resized from its bottom-right corner
    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -3, 3)
    grip:SetFrameLevel(f:GetFrameLevel() + 20)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function() f:StopMovingOrSizing(); SavePlace(f) end)
    tooltip(grip, L.RESIZE, L.RESIZE_TIP)
    self.grip = grip

    -- The regions, inside the template's inset when it has one
    local area = (not f.plain) and (f.Inset or f.InsetBg) or nil
    local top, bottom = area and -4 or -30, area and 4 or 22
    area = area or f
    local side = CreateFrame("Frame", nil, f)
    side:SetPoint("TOPLEFT", area, "TOPLEFT", 4, top)
    side:SetPoint("BOTTOMLEFT", area, "BOTTOMLEFT", 4, bottom)
    side:SetWidth(SIDE_W)
    local sideBg = side:CreateTexture(nil, "BACKGROUND")
    sideBg:SetAllPoints(); sideBg:SetColorTexture(0, 0, 0, 0.3)
    local head = CreateFrame("Frame", nil, f)
    head:SetPoint("TOPLEFT", side, "TOPRIGHT", 8, 0)
    head:SetPoint("TOPRIGHT", area, "TOPRIGHT", -4, top)
    head:SetHeight(HEAD_H)
    local bar = CreateFrame("Frame", nil, f)
    bar:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -6)
    bar:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT", 0, -6)
    bar:SetHeight(TAB_H)
    local ok, scroll = pcall(CreateFrame, "ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    if not (ok and scroll) then
        scroll = CreateFrame("ScrollFrame", nil, f)
        scroll:EnableMouseWheel(true)
        scroll:SetScript("OnMouseWheel", function(sf, delta)
            local maxV = sf:GetVerticalScrollRange()
            sf:SetVerticalScroll(U.Clamp(sf:GetVerticalScroll() - delta * 40, 0, maxV))
        end)
    end
    scroll:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -6)
    scroll:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", -26, bottom + 14)
    self.side, self.head, self.bar, self.scroll = side, head, bar, scroll

    BuildProcList(side)
    local procHead = CreateFrame("Frame", nil, head)
    procHead:SetAllPoints(head)
    local remHead = CreateFrame("Frame", nil, head)
    remHead:SetAllPoints(head)
    remHead:Hide()
    local genHead = CreateFrame("Frame", nil, head)
    genHead:SetAllPoints(head)
    genHead:Hide()
    local timerHead = CreateFrame("Frame", nil, head)
    timerHead:SetAllPoints(head)
    timerHead:Hide()
    local barrierHead = CreateFrame("Frame", nil, head)
    barrierHead:SetAllPoints(head)
    barrierHead:Hide()
    local iceHead = CreateFrame("Frame", nil, head)
    iceHead:SetAllPoints(head)
    iceHead:Hide()
    self.procHead, self.remHead, self.genHead, self.timerHead = procHead, remHead, genHead, timerHead
    self.barrierHead, self.iceHead = barrierHead, iceHead
    BuildHeader(procHead)
    BuildReminderHeader(remHead)
    BuildGeneralHeader(genHead)
    BuildTimerHeader(timerHead)
    BuildIceHeader(iceHead)
    BuildBarrierHeader(barrierHead)
    BuildTabs(bar)
    for _, key in ipairs(TABS) do
        local pg = CreateFrame("Frame", nil, scroll)
        pg:SetSize(MIN_W - SIDE_W - 60, 400)
        pg:Hide()
        box, y, cx, cw = pg, -2, 210, 200
        BUILD[key]()
        pg:SetHeight(-y + 24)
        pages[key] = pg
    end
    -- The pages follow the window's width
    local function fit()
        local w = max(MIN_W, f:GetWidth()) - SIDE_W - 60
        for _, pg in pairs(pages) do pg:SetWidth(w) end
    end
    f:SetScript("OnSizeChanged", fit)
    fit()
    refreshers[#refreshers + 1] = function() O:ApplySection() end
    self:ApplySection()

    -- The game's open and close sounds. Hiding the whole interface (Alt+Z) also hides and shows
    -- the window: that is not opening or closing it, so it stays silent.
    f:SetScript("OnShow", function()
        if not f.isOpen and UIParent:IsShown() then
            f.isOpen = true
            WindowSound(true)
        end
        refresh()
    end)
    f:SetScript("OnHide", function()
        if f.isOpen and UIParent:IsShown() then
            f.isOpen = nil
            WindowSound(false)
        end
        GameTooltip:Hide()
        f:StopMovingOrSizing()
    end)
end

-- A small page in the game's Options window (AddOns tab) that opens the MageProcs window
local function BuildLauncher()
    local canvas = CreateFrame("Frame")
    canvas.name = "SunAuras"
    canvas:Hide()
    local title = canvas:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    title:SetPoint("TOPLEFT", canvas, "TOPLEFT", 16, -16)
    title:SetText("SunAuras")
    local text = canvas:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
    text:SetWidth(520)
    text:SetJustifyH("LEFT")
    text:SetText(L.LAUNCHER_TEXT)
    local b = CreateFrame("Button", nil, canvas, "UIPanelButtonTemplate")
    b:SetSize(240, 26)
    b:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -16)
    b:SetText(L.OPEN_OPTIONS)
    b:SetScript("OnClick", function()
        -- The game's Options window closes so the two windows don't sit on top of each other
        if SettingsPanel and SettingsPanel:IsShown() then pcall(HideUIPanel, SettingsPanel) end
        O:Open()
    end)
    canvas.button = b
    return canvas
end

function O:Init()
    self.canvas = BuildLauncher()
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local ok, cat = pcall(Settings.RegisterCanvasLayoutCategory, self.canvas, self.canvas.name)
        if ok and cat then
            pcall(Settings.RegisterAddOnCategory, cat)
            self.category = cat
        end
    end
    StaticPopupDialogs["MAGEPROCS_RESET_ALL"] = {
        text = L.RESET_ALL_CONFIRM, button1 = YES or L.YES, button2 = NO or L.NO,
        OnAccept = function() ns.ResetAllSettings() end,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
end

function O:Refresh()
    if self.frame and self.frame:IsVisible() then refresh() end
end

-- Our own window: it opens anywhere, in combat too
function O:Open()
    if not self.frame then self:BuildWindow() end
    self.frame:Show()
    self.frame:Raise()
end

function O:Hide()
    if self.frame then self.frame:Hide() end
end

function O:IsShown()
    return self.frame ~= nil and self.frame:IsShown()
end

function O:Toggle()
    if self:IsShown() then self:Hide() else self:Open() end
end

-- Back to the default place and size
function O:ResetWindow()
    ns.db.window = nil
    if self.frame then Place(self.frame) end
end
