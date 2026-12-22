-- MageProcs: profiles on screen (switch, save as, rename, delete, export, import) and copying
-- one proc's look onto another. Database.lua keeps the data; this file asks before anything is
-- replaced, and puts every change on screen at once.
local _, ns = ...
local U, L = ns.U, ns.L

local floor = math.floor

local function deepcopy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = deepcopy(x) end
    return t
end

----------------------------------------------------------------------
-- Switching profile: the settings, then everything on screen
----------------------------------------------------------------------
local function ApplyEverything()
    ns.UpdateInfo()                                  -- each proc's icon, as this profile chose it
    ns.Alerts:Prepare()      -- procs/custom buffs on in this profile get their alert (all classes)
    ns.Alerts:ApplyAll()
    ns.Reminder.ApplyAll()
    ns.Reminder.Evaluate()
    ns.Sheep.SettingsChanged()
    ns.IceBlock.SettingsChanged()
    ns.Barrier.SettingsChanged()
    ns.Engine.SettingsChanged()
    ns.Engine.CheckTalents()
    ns.Options:Refresh()
end

function ns.SwitchProfile(name)
    if ns.Mover.active then ns.Mover:Stop() end
    ns.UseProfile(name)
    ApplyEverything()
    U.Print(L.PROFILE_NOW:format(ns.profileName))
end

-- The profile new characters start on
function ns.SetDefaultProfile(name)
    if type(ns.db.profiles[name]) ~= "table" then return end
    ns.db.defaultProfile = name
    ns.Options:Refresh()
end

----------------------------------------------------------------------
-- Copy from: another proc's look onto the chosen one. Only that proc changes; whether it is on
-- and its minimum stacks are its own.
----------------------------------------------------------------------
local LOOK = { "style", "color", "custom", "scale", "alpha", "showIcon", "showLabel", "showTimer",
    "showStacks", "edges", "edgesOnly", "sound", "x", "y", "spread", "warnAt", "sideCharge",
    "look2Style", "look2Color", "look3Style", "look3Color", "look4Style", "look4Color", "look5Style", "look5Color" }
-- (Not "icon": which of its own icons a proc shows is about that proc, not its look)
ns.LOOK_FIELDS = LOOK

function ns.CopyLook(from)
    local to = ns.Selected()
    if from == to or not ns.PROC_BY[from] then return end
    local src, dst = ns.Cfg(from), ns.Cfg(to)
    for _, field in ipairs(LOOK) do dst[field] = deepcopy(src[field]) end
    if ns.Mover.active and ns.Mover:Has(to) then ns.Mover:Stop() end
    ns.Alerts:Apply(to)
    U.Print(L.COPIED:format(ns.Info(from).name, ns.Info(to).name))
    ns.Options:Refresh()
end

----------------------------------------------------------------------
-- Profile text: one line to copy and paste. Inside: a version line, the name, then one line
-- per setting ("p" proc / "r" reminder / "t" timer, key, field, typed value), all in base64 so chat and
-- edit boxes never change it. Read back as plain data (never run), then cleaned like saved
-- settings: unknown entries and values out of range are dropped.
----------------------------------------------------------------------
local PREFIX = "MP1:"
local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local VALUE_OF = {}
for i = 1, 64 do VALUE_OF[ALPHABET:byte(i)] = i - 1 end

local function toBase64(s)
    local out = {}
    for i = 1, #s, 3 do
        local a, b, c = s:byte(i, i + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        local d1, d2, d3, d4 = floor(n / 262144), floor(n / 4096) % 64, floor(n / 64) % 64, n % 64
        out[#out + 1] = ALPHABET:sub(d1 + 1, d1 + 1) .. ALPHABET:sub(d2 + 1, d2 + 1)
            .. (b and ALPHABET:sub(d3 + 1, d3 + 1) or "=") .. (c and ALPHABET:sub(d4 + 1, d4 + 1) or "=")
    end
    return table.concat(out)
end

local function fromBase64(s)
    local out, char = {}, string.char
    for i = 1, #s, 4 do
        local v1, v2 = VALUE_OF[s:byte(i)], VALUE_OF[s:byte(i + 1) or 0]
        if not (v1 and v2) then return nil end
        local v3, v4 = VALUE_OF[s:byte(i + 2) or 0], VALUE_OF[s:byte(i + 3) or 0]
        local n = v1 * 262144 + v2 * 4096 + (v3 or 0) * 64 + (v4 or 0)
        out[#out + 1] = char(floor(n / 65536))
        if v3 then out[#out + 1] = char(floor(n / 256) % 256) end
        if v4 then out[#out + 1] = char(n % 256) end
    end
    return table.concat(out)
end

local function typed(v)
    local t = type(v)
    if t == "number" then return ("n%.6g"):format(v) end
    if t == "boolean" then return v and "t" or "f" end
    if t == "string" then return "s" .. v end
    if t == "table" then return ("c%.4f,%.4f,%.4f"):format(v[1], v[2], v[3]) end
end

local function untyped(s)
    local kind, rest = s:sub(1, 1), s:sub(2)
    if kind == "n" then return tonumber(rest) end
    if kind == "t" then return true end
    if kind == "f" then return false end
    if kind == "s" then return rest end
    if kind == "c" then
        local r, g, b = rest:match("^([%d%.]+),([%d%.]+),([%d%.]+)$")
        if r then return { tonumber(r), tonumber(g), tonumber(b) } end
    end
end

-- A profile name as typed: no line breaks, tabs or color codes; 32 letters at most
local function cleanName(t)
    t = tostring(t or ""):gsub("[%c|]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if t == "" then return nil end
    if #t > 32 then t = t:sub(1, 32):gsub("%s+$", "") end
    return t
end

local function addLines(out, tag, all, fields)
    for key, c in pairs(all or {}) do
        if type(key) == "string" and type(c) == "table" then
            for field in pairs(fields) do
                if c[field] ~= nil then out[#out + 1] = tag .. "\t" .. key .. "\t" .. field .. "\t" .. typed(c[field]) end
            end
            if type(c.custom) == "table" then out[#out + 1] = tag .. "\t" .. key .. "\tcustom\t" .. typed(c.custom) end
        end
    end
end

-- The profile in use as one line of text
function ns.ExportProfile()
    for _, p in ipairs(ns.PROCS) do ns.Cfg(p.key) end                 -- every proc, with its defaults
    for _, key in ipairs(ns.REMINDER_KEYS) do ns.RCfg(key) end
    for _, key in ipairs(ns.TIMER_KEYS) do ns.TCfg(key) end
    local prof = ns.CleanProfile(ns.profile)
    local out = { "v1", "name\t" .. ns.profileName }
    addLines(out, "p", prof.procs, ns.PROC_FIELDS)
    addLines(out, "r", prof.reminders, ns.REMINDER_FIELDS)
    addLines(out, "t", prof.timers, ns.TIMER_FIELDS)
    return PREFIX .. toBase64(table.concat(out, "\n"))
end

-- name, profile; or nil when the text is not a MageProcs profile
function ns.ReadProfile(text)
    if type(text) ~= "string" then return nil end
    text = text:gsub("%s", "")
    if text:sub(1, #PREFIX) ~= PREFIX or #text > 30000 then return nil end
    local raw = fromBase64(text:sub(#PREFIX + 1))
    if not raw or raw:sub(1, 3) ~= "v1\n" then return nil end
    local name, data, any = nil, { procs = {}, reminders = {}, timers = {} }, false
    local SET = { p = "procs", r = "reminders", t = "timers" }
    for line in raw:gmatch("[^\n]+") do
        local tag, key, field, value = line:match("^(%a)\t([%w_]+)\t([%w_]+)\t(.+)$")
        if SET[tag] then
            local all = data[SET[tag]]
            all[key] = all[key] or {}
            all[key][field] = untyped(value)
        elseif line:sub(1, 5) == "name\t" then
            name = cleanName(line:sub(6))
        end
    end
    local prof = ns.CleanProfile(data)
    for _ in pairs(prof.procs) do any = true end
    for _ in pairs(prof.reminders or {}) do any = true end
    for _ in pairs(prof.timers or {}) do any = true end
    if not any then return nil end
    return name, prof
end

----------------------------------------------------------------------
-- A small question window over the options: a title, a text, an optional text box, and OK /
-- Cancel. onOk(text) returns an error to show (the window stays) or nothing.
----------------------------------------------------------------------
local dlg

local function BuildDialog()
    local parent = ns.Options.frame or UIParent
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(440, 160)
    f:SetPoint("CENTER", parent, "CENTER", 0, 40)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:EnableMouse(true)
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(); bg:SetColorTexture(0.05, 0.04, 0.08, 0.97)
    local edge = {}
    for i = 1, 4 do
        edge[i] = f:CreateTexture(nil, "BORDER")
        edge[i]:SetColorTexture(0.72, 0.5, 1, 0.6)
    end
    edge[1]:SetPoint("TOPLEFT"); edge[1]:SetPoint("TOPRIGHT"); edge[1]:SetHeight(1)
    edge[2]:SetPoint("BOTTOMLEFT"); edge[2]:SetPoint("BOTTOMRIGHT"); edge[2]:SetHeight(1)
    edge[3]:SetPoint("TOPLEFT"); edge[3]:SetPoint("BOTTOMLEFT"); edge[3]:SetWidth(1)
    edge[4]:SetPoint("TOPRIGHT"); edge[4]:SetPoint("BOTTOMRIGHT"); edge[4]:SetWidth(1)
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOP", f, "TOP", 0, -14)
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.text:SetPoint("TOP", f.title, "BOTTOM", 0, -8)
    f.text:SetWidth(400)
    f.text:SetSpacing(2)
    local ok, eb = pcall(CreateFrame, "EditBox", nil, f, "InputBoxTemplate")
    if not (ok and eb) then
        eb = CreateFrame("EditBox", nil, f)
        eb:SetFontObject("GameFontHighlight")
        local ebg = eb:CreateTexture(nil, "BACKGROUND")
        ebg:SetAllPoints(); ebg:SetColorTexture(0, 0, 0, 0.6)
    end
    eb:SetSize(380, 22)
    eb:SetAutoFocus(false)
    f.edit = eb
    f.err = f:CreateFontString(nil, "OVERLAY", "GameFontRedSmall")
    f.err:SetWidth(400)
    f.ok = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.ok:SetSize(130, 22)
    f.cancel = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.cancel:SetSize(130, 22)
    f.cancel:SetPoint("BOTTOMLEFT", f, "BOTTOM", 6, 14)
    f.cancel:SetScript("OnClick", function() f:Hide() end)
    f.ok:SetScript("OnClick", function()
        local q = f.q
        if not q then f:Hide() return end
        local err = q.onOk and q.onOk(eb:GetText())
        if err then f.err:SetText(err); f.err:Show() return end
        if f.q == q then f:Hide() end                    -- unless it went on to another question
    end)
    eb:SetScript("OnEnterPressed", function() f.ok:Click() end)
    eb:SetScript("OnEscapePressed", function() f:Hide() end)
    eb:SetScript("OnTextChanged", function(self, byUser)
        local q = f.q
        if byUser and q and q.readOnly then self:SetText(q.value or ""); self:HighlightText() end
        if byUser and f.err:IsShown() then f.err:Hide() end
    end)
    eb:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    f:SetScript("OnHide", function() f.q = nil; eb:ClearFocus() end)
    f:Hide()
    return f
end

function ns.Ask(q)
    dlg = dlg or BuildDialog()
    local f, eb = dlg, dlg.edit
    f.q = q
    f.title:SetText(q.title or "MageProcs")
    f.text:SetText(q.text or "")
    f.err:Hide()
    f.err:ClearAllPoints()
    local h = 14 + 14 + 8 + (f.text:GetStringHeight() or 14)
    if q.edit then
        eb:ClearAllPoints()
        eb:SetPoint("TOP", f.text, "BOTTOM", 0, -10)
        eb:SetMaxLetters(q.maxLetters or 0)
        eb:SetText(q.value or "")
        eb:Show()
        f.err:SetPoint("TOP", eb, "BOTTOM", 0, -6)
        h = h + 10 + 22
    else
        eb:Hide()
        f.err:SetPoint("TOP", f.text, "BOTTOM", 0, -8)
    end
    f:SetHeight(h + 20 + 22 + 14 + 8)
    f.ok:SetText(q.okText or L.OK)
    f.ok:ClearAllPoints()
    if q.cancelText == false then
        f.cancel:Hide()
        f.ok:SetPoint("BOTTOM", f, "BOTTOM", 0, 14)
    else
        f.cancel:SetText(q.cancelText or L.CANCEL)
        f.cancel:Show()
        f.ok:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 14)
    end
    f:Show()
    f:Raise()
    if q.edit then
        eb:SetFocus()
        eb:HighlightText()
    end
    return f
end
ns.Dialog = function() return dlg end

----------------------------------------------------------------------
-- The profile buttons of the options
----------------------------------------------------------------------
-- base, else "base 2", "base 3"...: a name no profile has yet
local function freeName(base)
    base = cleanName(base) or L.PROFILE_DEFAULT
    if not ns.db.profiles[base] then return base end
    for i = 2, 99 do
        local n = cleanName(base:sub(1, 28)) .. " " .. i
        if not ns.db.profiles[n] then return n end
    end
    return base
end

-- Saves settings under a name and switches to it; asks first when that name is taken
local function saveNamed(name, prof)
    local function go()
        ns.db.profiles[name] = prof
        ns.SwitchProfile(name)
    end
    if ns.db.profiles[name] then
        ns.Ask({ title = L.REPLACE_TITLE, text = L.REPLACE_TEXT:format(name), okText = L.OK_REPLACE,
            onOk = function() go() end })
        return
    end
    go()
end

function ns.ProfileSaveAs()
    local cur = ns.profileName
    ns.Ask({ title = L.SAVE_AS_TITLE, text = L.SAVE_AS_TEXT:format(cur), edit = true, value = freeName(cur),
        maxLetters = 32, okText = L.OK_SAVE,
        onOk = function(t)
            local n = cleanName(t)
            if not n then return L.NAME_EMPTY end
            if n == cur then return L.NAME_SAME end
            saveNamed(n, deepcopy(ns.profile))
        end })
end

function ns.ProfileRename()
    local cur = ns.profileName
    ns.Ask({ title = L.RENAME_TITLE, text = L.RENAME_TEXT:format(cur), edit = true, value = cur,
        maxLetters = 32, okText = L.OK_RENAME,
        onOk = function(t)
            local n = cleanName(t)
            if not n then return L.NAME_EMPTY end
            if n == cur then return end
            if ns.db.profiles[n] then return L.NAME_TAKEN end
            local db = ns.db
            db.profiles[n], db.profiles[cur] = db.profiles[cur], nil
            for c, pn in pairs(db.chars) do if pn == cur then db.chars[c] = n end end
            if db.defaultProfile == cur then db.defaultProfile = n end
            ns.UseProfile(n)
            ns.Options:Refresh()
        end })
end

function ns.ProfileDelete()
    local cur, db = ns.profileName, ns.db
    local names = ns.ProfileNames()
    if #names < 2 then
        ns.Ask({ title = L.DELETE_TITLE, text = L.DELETE_LAST, cancelText = false })
        return
    end
    local nxt = (db.defaultProfile ~= cur) and db.defaultProfile or nil
    if not nxt then for _, n in ipairs(names) do if n ~= cur then nxt = n break end end end
    ns.Ask({ title = L.DELETE_TITLE, text = L.DELETE_TEXT:format(cur, nxt), okText = L.OK_DELETE,
        onOk = function()
            db.profiles[cur] = nil
            for c, pn in pairs(db.chars) do if pn == cur then db.chars[c] = nil end end
            if db.defaultProfile == cur then db.defaultProfile = nxt end
            ns.SwitchProfile(nxt)
        end })
end

function ns.ProfileExport()
    ns.Ask({ title = L.EXPORT_TITLE:format(ns.profileName), text = L.EXPORT_TEXT, edit = true,
        value = ns.ExportProfile(), readOnly = true, okText = L.CLOSE, cancelText = false })
end

function ns.ProfileImport()
    ns.Ask({ title = L.IMPORT_TITLE, text = L.IMPORT_TEXT, edit = true, value = "", okText = L.OK_IMPORT,
        onOk = function(t)
            local name, prof = ns.ReadProfile(t)
            if not prof then return L.IMPORT_BAD end
            ns.Ask({ title = L.IMPORT_NAME_TITLE, text = L.IMPORT_NAME_TEXT, edit = true,
                value = freeName(name or L.IMPORTED), maxLetters = 32, okText = L.OK_SAVE,
                onOk = function(t2)
                    local n = cleanName(t2)
                    if not n then return L.NAME_EMPTY end
                    saveNamed(n, prof)
                end })
        end })
end

-- How many characters use a profile (those that never chose one use the default)
function ns.ProfileUsers(name)
    local n = 0
    for _, pn in pairs(ns.db.chars) do if pn == name then n = n + 1 end end
    return n
end
