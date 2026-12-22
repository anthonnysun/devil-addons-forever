-- MageProcs: placing the alerts.
-- Shows every alert that is switched on (or the one chosen in the options), and the buff
-- reminders that are on, over a grid drawn from the screen centre. Drag an alert to move it: it snaps to the centre lines first, then
-- to the grid by its middle or its edges. Mouse wheel: size. Right click: back to its default
-- place. The options window closes while placing, so nothing covers the screen; Done (or
-- Escape) ends it and brings the window back if it was open. Placing stops if combat starts.
local _, ns = ...
local U, L, Alerts = ns.U, ns.L, ns.Alerts

local floor, abs, max, min = math.floor, math.abs, math.max, math.min

local Mover = { active = false, set = {} }
ns.Mover = Mover

local CENTER_SNAP, GRID_SNAP = 10, 6   -- pixels
local GRID_SIZES = { 16, 24, 32, 48, 64 }

function Mover:Has(key) return self.set[key] == true end

-- What is placed: a proc's alert, a buff reminder or the Polymorph timer's test sheep (each
-- has an anchor, C(), ApplyPosition and UpdateTarget)
local function Target(key)
    if key == ns.Sheep.KEY then return ns.Sheep.Placer() end
    if key == ns.IceBlock.KEY then return ns.IceBlock.Placer() end
    if ns.Barrier.Is(key) then return ns.Barrier.Placer(key) end
    local r = ns.Reminder.BY[key]
    if r then return r:Frame() end
    return Alerts:Get(key)
end
local function Placed(key)
    if key == ns.Sheep.KEY then return ns.Sheep.demo end
    if key == ns.IceBlock.KEY then return ns.IceBlock.demo end
    if ns.Barrier.Is(key) then return ns.Barrier.Demo(key) end
    local r = ns.Reminder.BY[key]
    if r then return r.anchor and r end
    return Alerts.list[key]
end

----------------------------------------------------------------------
-- Grid
----------------------------------------------------------------------
local grid, lines, gridBuiltFor
local function BuildGrid()
    if not grid then
        grid = CreateFrame("Frame", nil, UIParent)
        grid:SetAllPoints(UIParent)
        grid:SetFrameStrata("FULLSCREEN_DIALOG")
        grid:SetFrameLevel(1)
        grid:EnableMouse(false)
        grid:Hide()
        lines = {}
        grid.hv = grid:CreateTexture(nil, "ARTWORK"); grid.hv:SetColorTexture(1, 0.82, 0, 0.9); grid.hv:SetWidth(2); grid.hv:Hide()
        grid.hh = grid:CreateTexture(nil, "ARTWORK"); grid.hh:SetColorTexture(1, 0.82, 0, 0.9); grid.hh:SetHeight(2); grid.hh:Hide()
    end
    local size = ns.db.gridSize
    if gridBuiltFor == size then return end
    gridBuiltFor = size
    for _, t in ipairs(lines) do t:Hide() end
    local n = 0
    local function line(vertical, off)
        n = n + 1
        local t = lines[n]
        if not t then t = grid:CreateTexture(nil, "BACKGROUND"); lines[n] = t end
        t:ClearAllPoints()
        if off == 0 then t:SetColorTexture(1, 0.82, 0, 0.5) else t:SetColorTexture(1, 1, 1, 0.1) end
        if vertical then
            t:SetWidth(1); t:SetPoint("TOP", grid, "TOP", off, 0); t:SetPoint("BOTTOM", grid, "BOTTOM", off, 0)
        else
            t:SetHeight(1); t:SetPoint("LEFT", grid, "LEFT", 0, off); t:SetPoint("RIGHT", grid, "RIGHT", 0, off)
        end
        t:Show()
    end
    local w, h = UIParent:GetWidth() or 1920, UIParent:GetHeight() or 1080
    for x = 0, w / 2 + size, size do line(true, x); if x > 0 then line(true, -x) end end
    for y = 0, h / 2 + size, size do line(false, y); if y > 0 then line(false, -y) end end
end

local function MarkSnap(xLine, yLine)
    if not grid then return end
    grid.hv:ClearAllPoints(); grid.hh:ClearAllPoints()
    if xLine then grid.hv:SetPoint("TOP", grid, "TOP", xLine, 0); grid.hv:SetPoint("BOTTOM", grid, "BOTTOM", xLine, 0) end
    if yLine then grid.hh:SetPoint("LEFT", grid, "LEFT", 0, yLine); grid.hh:SetPoint("RIGHT", grid, "RIGHT", 0, yLine) end
    grid.hv:SetShown(xLine ~= nil); grid.hh:SetShown(yLine ~= nil)
end

-- A position along one axis, snapped: returns the new centre and the line it holds on to
local function SnapAxis(c, half)
    if not ns.db.snap then return c, nil end
    if abs(c) <= CENTER_SNAP then return 0, 0 end
    local size = ns.db.gridSize
    local l0 = floor(c / size + 0.5) * size
    if abs(c - l0) <= GRID_SNAP then return l0, l0 end
    local best, bestD, at
    for _, edge in ipairs({ -half, half }) do
        local v = c + edge
        local l = floor(v / size + 0.5) * size
        local d = abs(v - l)
        if d <= GRID_SNAP and (not bestD or d < bestD) then best, bestD, at = l - edge, d, l end
    end
    if best then return best, at end
    return c, nil
end
Mover.SnapAxis = SnapAxis

local function CursorUI()
    local x, y = GetCursorPosition()
    local s = UIParent:GetEffectiveScale()
    local ux, uy = UIParent:GetCenter()
    return x / s - ux, y / s - uy
end

local function CenterUI(f)
    local cx, cy = f:GetCenter()
    local ux, uy = UIParent:GetCenter()
    local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return cx * k - ux, cy * k - uy
end

----------------------------------------------------------------------
-- The gold frame over each alert while placing
----------------------------------------------------------------------
local function MakeMover(a)
    local target = a.anchor
    local m = CreateFrame("Frame", nil, target)
    m:SetAllPoints(target)
    m:SetFrameLevel(target:GetFrameLevel() + 40)
    local fill = m:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints(m); fill:SetColorTexture(0, 0, 0, 0.25)
    local edges = {}
    for i = 1, 4 do
        local t = m:CreateTexture(nil, "BORDER")
        t:SetColorTexture(1, 0.82, 0, 0.9)
        edges[i] = t
    end
    edges[1]:SetPoint("TOPLEFT"); edges[1]:SetPoint("TOPRIGHT"); edges[1]:SetHeight(2)
    edges[2]:SetPoint("BOTTOMLEFT"); edges[2]:SetPoint("BOTTOMRIGHT"); edges[2]:SetHeight(2)
    edges[3]:SetPoint("TOPLEFT"); edges[3]:SetPoint("BOTTOMLEFT"); edges[3]:SetWidth(2)
    edges[4]:SetPoint("TOPRIGHT"); edges[4]:SetPoint("BOTTOMRIGHT"); edges[4]:SetWidth(2)
    local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("BOTTOM", m, "TOP", 0, 4)
    m.title = title
    local hint = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOP", m, "BOTTOM", 0, -4)
    hint:SetText(L.DRAG)
    m:EnableMouse(true)
    m:EnableMouseWheel(true)
    local key = a.key
    local dx, dy
    local drag = U.Safe("mover", function()
        local mx, my = CursorUI()
        local k = target:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local x, lx = SnapAxis(mx + dx, target:GetWidth() * k / 2)
        local y, ly = SnapAxis(my + dy, target:GetHeight() * k / 2)
        local cfg = a:C()
        cfg.x, cfg.y = floor(x + 0.5), floor(y + 0.5)
        a:ApplyPosition()
        MarkSnap(lx, ly)
    end)
    local function stop()
        m:SetScript("OnUpdate", nil)
        MarkSnap(nil, nil)
    end
    m:SetScript("OnMouseDown", function(_, button)
        if button == "RightButton" then
            ns.ResetLayout(key)
            a:ApplyPosition()
            return
        end
        if button ~= "LeftButton" then return end
        local cx, cy = CenterUI(target)
        local mx, my = CursorUI()
        dx, dy = cx - mx, cy - my
        m:SetScript("OnUpdate", drag)
    end)
    m:SetScript("OnMouseUp", stop)
    m:SetScript("OnHide", stop)
    m:SetScript("OnMouseWheel", function(_, delta)
        local cfg = a:C()
        cfg.scale = U.Clamp(floor((cfg.scale + delta * 0.05) * 100 + 0.5) / 100, 0.4, 3)
        a:ApplyPosition()
        if ns.Options.Refresh then ns.Options:Refresh() end
    end)
    m:Hide()
    return m
end

----------------------------------------------------------------------
-- The small window at the top while placing
----------------------------------------------------------------------
local function OptionsShown()
    return ns.Options:IsShown() or (SettingsPanel and SettingsPanel:IsShown()) or false
end

local function CloseOptions()
    ns.Options:Hide()
    if SettingsPanel and SettingsPanel:IsShown() then pcall(HideUIPanel, SettingsPanel) end
end

local dialog
local function BuildDialog()
    local f = CreateFrame("Frame", "MageProcsMoverDialog", UIParent)
    f:SetSize(420, 118)
    f:SetPoint("TOP", UIParent, "TOP", 0, -90)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetFrameLevel(200)
    f:SetClampedToScreen(true)
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(f); bg:SetColorTexture(0.04, 0.03, 0.08, 0.92)
    local line = f:CreateTexture(nil, "BORDER")
    line:SetPoint("TOPLEFT"); line:SetPoint("TOPRIGHT"); line:SetHeight(2)
    line:SetColorTexture(0.72, 0.5, 1, 0.9)
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -12)
    title:SetText(L.MOVE_TITLE)
    local help = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    help:SetPoint("TOP", title, "BOTTOM", 0, -6)
    help:SetWidth(390)
    help:SetText(L.MOVE_HELP)

    local function button(text, w, x, onClick)
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(w, 22)
        b:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", x, 12)
        b:SetText(text)
        b:SetScript("OnClick", onClick)
        return b
    end
    local gridBtn
    gridBtn = button("", 96, 12, function()
        local cur, nxt = ns.db.gridSize, GRID_SIZES[1]
        for i, v in ipairs(GRID_SIZES) do if v == cur then nxt = GRID_SIZES[i % #GRID_SIZES + 1] end end
        ns.db.gridSize = nxt
        BuildGrid()
        gridBtn:SetText(L.GRID:format(nxt))
    end)
    f.gridBtn = gridBtn
    local snapBtn
    snapBtn = button("", 96, 114, function()
        ns.db.snap = not ns.db.snap
        snapBtn:SetText(ns.db.snap and L.SNAP_ON or L.SNAP_OFF)
    end)
    f.snapBtn = snapBtn
    button(L.RESET_POSITIONS, 96, 216, function()
        for key in pairs(Mover.set) do ns.ResetLayout(key) end
        Alerts:ApplyAll()
        ns.Reminder.ApplyAll()
        ns.Sheep.ApplyAll()
        ns.IceBlock.ApplyAll()
        ns.Barrier.SettingsChanged()
    end)
    button(DONE or L.DONE, 86, 318, function() f:Hide() end)
    f:SetScript("OnHide", function() if Mover.active then Mover:Stop() end end)
    table.insert(UISpecialFrames, "MageProcsMoverDialog")   -- Escape ends placing
    f:Hide()
    dialog = f
end

----------------------------------------------------------------------
-- Start and stop
----------------------------------------------------------------------
-- Every enabled alert, every reminder that is on and the Polymorph timer when on (and the
-- reminder or timer named, even when off), else the proc chosen in the options
function Mover.DefaultKeys(withReminder)
    local keys = {}
    for _, p in ipairs(ns.PROCS) do if ns.Cfg(p.key).enabled then keys[#keys + 1] = p.key end end
    for _, r in ipairs(ns.Reminder.list) do
        if r.key == withReminder or r:C().enabled then keys[#keys + 1] = r.key end
    end
    for _, sk in ipairs({ ns.Sheep.KEY, ns.IceBlock.KEY }) do
        if withReminder == sk or (ns.isMage and ns.TCfg(sk).enabled) then keys[#keys + 1] = sk end
    end
    for _, bk in ipairs(ns.Barrier.KEYS) do
        if withReminder == bk or (ns.isMage and ns.TCfg(bk).enabled) then keys[#keys + 1] = bk end
    end
    if #keys == 0 then keys[1] = ns.Selected() end
    return keys
end

-- keys: the procs and reminders to place (nil = Mover.DefaultKeys())
function Mover:Start(keys)
    if U.InCombat() then U.Print(L.MOVE_NOT_IN_COMBAT) return end
    if self.active then self:Stop() end
    keys = keys or Mover.DefaultKeys()
    self.reopen = OptionsShown()
    CloseOptions()
    if not dialog then BuildDialog() end
    BuildGrid()
    grid:Show()
    dialog.gridBtn:SetText(L.GRID:format(ns.db.gridSize))
    dialog.snapBtn:SetText(ns.db.snap and L.SNAP_ON or L.SNAP_OFF)
    self.active = true
    for _, key in ipairs(keys) do
        self.set[key] = true
        local a = Target(key)
        a.mover = a.mover or MakeMover(a)
        a.mover.title:SetText(a.P.name)
        a.mover:Show()
        a.anchor:SetFrameStrata("FULLSCREEN_DIALOG")
        a.anchor:SetFrameLevel(20)
        a:UpdateTarget()
    end
    dialog:Show()
end

function Mover:Stop()
    if not self.active then return end
    self.active = false
    for key in pairs(self.set) do
        self.set[key] = nil
        local a = Placed(key)
        if a then
            if a.mover then a.mover:Hide() end
            a.anchor:SetFrameStrata("MEDIUM")
            a:UpdateTarget()
        end
    end
    if grid then grid:Hide() end
    MarkSnap(nil, nil)
    if dialog and dialog:IsShown() then dialog:Hide() end
    if self.reopen then
        self.reopen = false
        C_Timer.After(0, function() ns.Options:Open() end)
    end
    if ns.Options.Refresh then ns.Options:Refresh() end
end

function Mover:Toggle(keys)
    if self.active then self:Stop() else self:Start(keys) end
end
