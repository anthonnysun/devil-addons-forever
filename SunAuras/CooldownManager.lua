-- MageProcs: keeps the game's Cooldown Manager's buff icons invisible, as other proc addons do
-- (ProcDoc).
--
-- In combat MageProcs sees your procs through the Cooldown Manager's buff icons (Detect.lua), so
-- it has to stay on, with its rows on screen: a row the game doesn't show stops following the
-- buffs. A player who never used it would see its icons appear when MageProcs turns it on, and
-- Edit Mode's Opacity goes no lower than 50%. So its two buff rows stay on screen at opacity 0,
-- and their icons don't take the mouse (no tooltips over nothing). Decided once (db.cdmHide): on
-- when MageProcs is the one that turned the Cooldown Manager on, off when the player already used
-- it; a checkbox in General changes it.
--
-- Its two cooldown rows (Essential, Utility) show nothing MageProcs shows: they are the player's,
-- shown as the game has them (1.10.0: a player missed them, hidden with the rest since 1.5.0).
-- A checkbox of their own in General (db.cdmHideCooldowns, off by default) hides them too.
--
-- Nothing of Blizzard's code is replaced or called to change it: hooksecurefunc runs after its
-- functions, and only the frames' own alpha and mouse are set (frame methods, no Lua fields), so
-- the Cooldown Manager's code stays untainted. While Edit Mode edits a row it shows, at the
-- player's opacity, so it can still be placed.
local _, ns = ...
local U = ns.U

local C = {}
ns.CooldownManager = C

local ROWS = { "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer" }
local COOLDOWN_ROWS = { EssentialCooldownViewer = true, UtilityCooldownViewer = true }
C.COOLDOWN_ROWS = COOLDOWN_ROWS
local names = {}         -- row -> its global name
local hooked = {}        -- row -> true once its hooks are in
local opacity = {}       -- row -> the alpha the game gave it (Edit Mode's Opacity)
local hidden = {}        -- row -> true while MageProcs keeps it invisible

-- Whether MageProcs keeps a row invisible (row: a row's name; none: any row at all)
function C.Wanted(name)
    if not (ns.db ~= nil and ns.isMage) then return false end
    if name == nil then return ns.db.cdmHide == true or ns.db.cdmHideCooldowns == true end
    if COOLDOWN_ROWS[name] then return ns.db.cdmHideCooldowns == true end
    return ns.db.cdmHide == true
end

local function Editing(row) return rawget(row, "isEditing") == true end

-- The icons' mouse: none while hidden, else as the row's Show Tooltips setting says
local function ItemMouse(row, item)
    local on = not hidden[row] and rawget(row, "tooltipsShown") ~= false
    if type(item) == "table" and type(item.SetMouseMotionEnabled) == "function" then
        pcall(item.SetMouseMotionEnabled, item, on)
    end
end

local function Items(row)
    if type(row.GetItemFrames) ~= "function" then return {} end
    local ok, items = pcall(row.GetItemFrames, row)
    return ok and type(items) == "table" and items or {}
end

local function ApplyRow(row)
    local hide = C.Wanted(names[row]) and not Editing(row)
    if hide == (hidden[row] or false) then return end
    if hide then
        if opacity[row] == nil then
            local ok, a = pcall(row.GetAlpha, row)
            opacity[row] = ok and type(a) == "number" and a > 0 and a or 1
        end
        hidden[row] = true
        pcall(row.SetAlpha, row, 0)
    else
        hidden[row] = nil
        pcall(row.SetAlpha, row, opacity[row] or 1)
    end
    for _, item in ipairs(Items(row)) do ItemMouse(row, item) end
end

local function Hook(row)
    if hooked[row] or type(hooksecurefunc) ~= "function" then return end
    hooked[row] = true
    -- Edit Mode sets the opacity (at login, or when the player moves the slider): kept, then hidden again
    if type(row.UpdateSystemSettingOpacity) == "function" then
        hooksecurefunc(row, "UpdateSystemSettingOpacity", U.Safe("cdm", function(self)
            local ok, a = pcall(self.GetAlpha, self)
            if ok and type(a) == "number" then opacity[self] = a end
            if hidden[self] then pcall(self.SetAlpha, self, 0) end
        end))
    end
    if type(row.SetIsEditing) == "function" then
        hooksecurefunc(row, "SetIsEditing", U.Safe("cdm", function(self) ApplyRow(self) end))
    end
    -- New icons (a layout change) and the Show Tooltips setting give the icons the mouse back
    if type(row.OnAcquireItemFrame) == "function" then
        hooksecurefunc(row, "OnAcquireItemFrame", U.Safe("cdm", function(self, item) if hidden[self] then ItemMouse(self, item) end end))
    end
    if type(row.SetTooltipsShown) == "function" then
        hooksecurefunc(row, "SetTooltipsShown", U.Safe("cdm", function(self)
            if hidden[self] then
                for _, item in ipairs(Items(self)) do ItemMouse(self, item) end
            end
        end))
    end
end

-- The buff rows' Visibility changed in Edit Mode (1.13.0: players set them to Hidden to get them
-- out of sight, and MageProcs stopped seeing their procs in combat: "it stopped working again").
-- Watched on every Mage, whatever MageProcs keeps invisible: the engine tells the player at once
local watched = {}
local function Watch(row)
    if watched[row] or COOLDOWN_ROWS[names[row]] or type(hooksecurefunc) ~= "function" then return end
    if type(row.UpdateSystemSettingVisibleSetting) ~= "function" then return end
    watched[row] = true
    hooksecurefunc(row, "UpdateSystemSettingVisibleSetting", U.Safe("cdm", function()
        if ns.Engine and ns.Engine.CdmVisibilityChanged then ns.Engine.CdmVisibilityChanged() end
    end))
end

-- Every row as the setting says (at login, when the setting changes, when it is switched on)
function C.Apply()
    for _, name in ipairs(ROWS) do
        local row = _G[name]
        if type(row) == "table" and type(row.SetAlpha) == "function" then
            names[row] = name
            if C.Wanted(name) then Hook(row) end
            if ns.isMage then Watch(row) end
            ApplyRow(row)
        end
    end
end

-- Whether MageProcs keeps any row invisible right now (/mp status)
function C.IsHiding()
    for _ in pairs(hidden) do return true end
    return false
end

-- Once, for a player whose Cooldown Manager MageProcs kept invisible before 1.10.0: its cooldown
-- rows show again, and where to hide them
function C.TellCooldowns()
    local db = ns.db
    if not (db and ns.isMage) or db.cdmCooldownsTold then return end
    db.cdmCooldownsTold = true
    if ns.freshInstall or db.cdmHide ~= true or db.cdmHideCooldowns then return end
    if ns.U.CooldownManagerOn() ~= true then return end
    ns.U.Print(ns.L.CDM_COOLDOWNS_BACK)
end
