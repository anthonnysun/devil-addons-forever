-- MageProcs: start-up, the changes the options make, and the slash command.
local ADDON, ns = ...
local U, L = ns.U, ns.L

-- The addon's own version (1.0.3...), apart from the game version it runs on. It is written in
-- one place only, the "## Version" line of MageProcs.toc, and read from there.
local function TocVersion()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    if not get then return "?" end
    local ok, v = pcall(get, ADDON, "Version")
    return (ok and U.str(v)) or "?"
end
ns.version = TocVersion()

----------------------------------------------------------------------
-- Settings changes (from the options page, the placing mode and the slash command)
----------------------------------------------------------------------
-- A setting of the proc chosen in the options
function ns.SetOption(field, value)
    local key = ns.Selected()
    local cfg = ns.Cfg(key)
    cfg[field] = value
    -- Switched by hand: the talents never switch it again (on any character using this profile)
    if field == "enabled" then cfg.touched = true end
    -- Another icon: every look that shows it (the alert, what the game draws, the options)
    if (field == "icon" or field == "cdShow" or field == "buffShow") and ns.UpdateInfo() then ns.Alerts:RefreshInfo() end
    ns.Alerts:Apply(key)
    if field == "enabled" or field == "minStacks" or field == "cdShow" or field == "combatOnly"
        or field == "cdFlash" or field == "buffShow" then
        ns.Engine.SettingsChanged()
    elseif field == "sound" then ns.Sound.SyncNative() end
    ns.Options:Refresh()
end

-- A setting of one buff reminder (the one chosen in the options when no key is given)
function ns.SetReminderOption(field, value, key)
    key = key or ns.SelectedReminder()
    local r = ns.Reminder.BY[key]
    if not r then return end
    ns.RCfg(key)[field] = value
    r:ApplyPosition()
    r:ApplyLook()
    ns.Reminder.Evaluate()
    ns.Options:Refresh()
end

-- A setting of the Polymorph timer
function ns.SetTimerOption(field, value)
    ns.TCfg(ns.Sheep.KEY)[field] = value
    ns.Sheep.SettingsChanged()
    ns.Options:Refresh()
end

-- The options page now shows another proc
function ns.Select(key)
    if not ns.PROC_BY[key] then return end
    ns.db.selected = key
    ns.db.section = "procs"
    ns.Options:Refresh()
end

-- The options page now shows the settings for the whole addon
function ns.SelectGeneral()
    ns.db.section = "general"
    ns.Options:Refresh()
end

-- The options page now shows the Polymorph timer
function ns.SelectTimer()
    ns.db.section = "timers"
    ns.Options:Refresh()
end

-- A setting of the Ice Block timer (1.15.0)
function ns.SetIceOption(field, value)
    ns.TCfg(ns.IceBlock.KEY)[field] = value
    ns.IceBlock.SettingsChanged()
    ns.Options:Refresh()
end

-- The options page now shows the Ice Block timer
function ns.SelectIceBlock()
    ns.db.section = "iceblock"
    ns.Options:Refresh()
end

-- A setting of a shield bar (the one chosen in the options when no key is given)
function ns.SetBarrierOption(field, value, key)
    ns.TCfg(key or ns.SelectedShield())[field] = value
    ns.Barrier.SettingsChanged()
    ns.Options:Refresh()
end

-- The options page now shows a shield bar (Ice Barrier's when no key is given)
function ns.SelectBarrier(key)
    if key and ns.Barrier.Is(key) then ns.db.selectedShield = key end
    ns.db.section = "barrier"
    ns.Options:Refresh()
end

-- The options page now shows a buff reminder
function ns.SelectReminder(key)
    if not ns.Reminder.BY[key] then return end
    ns.db.selectedReminder = key
    ns.db.section = "reminders"
    ns.Options:Refresh()
end

----------------------------------------------------------------------
-- The player's own buffs (Procs.lua)
----------------------------------------------------------------------
-- What the player typed: a spell ID (also from a spell link or a Wowhead address), or a name
local function ParseBuff(text)
    text = (text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return nil end
    local id = text:match("|Hspell:(%d+)") or text:match("spell=(%d+)") or text:match("^#?(%d+)$")
    if id then return tonumber(id), nil end
    local linked = text:match("|h%[(.-)%]|h")
    return nil, linked or text
end
ns.ParseBuff = ParseBuff

-- Adds one; returns an error to show, or nothing
function ns.AddCustomBuff(text)
    local id, name = ParseBuff(text)
    if not id and not name then return L.CUSTOM_ERR_EMPTY end
    if id and (id < 1 or id > 1e9) then return L.CUSTOM_ERR_ID end
    if name and #name > 60 then return L.CUSTOM_ERR_LONG end
    local key, why, other = ns.AddCustom(id, name)
    if not key then
        if why == "known" then
            ns.Select(other)
            return L.CUSTOM_ERR_KNOWN
        end
        return L.CUSTOM_ERR_FULL:format(ns.CUSTOM_MAX)
    end
    if id then U.RequestSpell(id) end
    ns.UpdateInfo()
    ns.Alerts:Get(key)
    ns.Alerts:Apply(key)
    ns.Engine.SettingsChanged()
    ns.Select(key)
    U.Print(L.CUSTOM_ADDED:format(ns.Info(key).name))
    return nil
end

function ns.AskCustomBuff()
    ns.Ask({ title = L.CUSTOM_ADD_TITLE, text = L.CUSTOM_ADD_TEXT, edit = true, maxLetters = 200,
             okText = L.CUSTOM_ADD_OK, onOk = ns.AddCustomBuff })
end

-- Takes one out, for good (out of combat: the game's frames can't be changed in combat)
function ns.RemoveCustomBuff(key)
    local p = ns.PROC_BY[key]
    if not (p and p.custom) then return end
    if U.InCombat() then
        U.Print(L.CUSTOM_NOT_IN_COMBAT)
        return
    end
    local name = ns.Info(key).name
    if ns.Mover and ns.Mover.active then ns.Mover:Stop() end
    ns.Alerts:Forget(key)
    ns.GameAura.Forget(key)
    ns.Sound.Forget(key)
    ns.Engine.Forget(key)
    ns.RemoveCustom(key)
    ns.Engine.SettingsChanged()
    U.Print(L.CUSTOM_REMOVED:format(name))
    ns.Options:Refresh()
end

function ns.AskRemoveCustomBuff(key)
    local p = ns.PROC_BY[key]
    if not (p and p.custom) then return end
    ns.Ask({ title = L.CUSTOM_REMOVE_TITLE, text = L.CUSTOM_REMOVE_TEXT:format(ns.Info(key).name),
             okText = L.CUSTOM_REMOVE_OK, onOk = function() ns.RemoveCustomBuff(key) end })
end

-- A theme: a style and a color that belong together, for the chosen proc
function ns.ApplyTheme(themeKey)
    for _, t in ipairs(ns.THEMES) do
        if t.key == themeKey then
            local cfg = ns.Cur()
            cfg.style, cfg.color = t.style, t.color
            ns.Alerts:Apply(ns.Selected())
            ns.Options:Refresh()
            return
        end
    end
end

-- The theme the chosen proc's style and color match (nil when they match none)
function ns.CurrentTheme()
    local cfg = ns.Cur()
    for _, t in ipairs(ns.THEMES) do
        if cfg.style == t.style and cfg.color == t.color then return t.key end
    end
    return nil
end

function ns.SetDebug(on)
    ns.debug = on and true or false
    U.Print(ns.debug and L.DEBUG_ON or L.DEBUG_OFF)
    if ns.debug then ns.Engine.Status() end
    ns.Engine.Request()
    ns.Options:Refresh()
end

function ns.ResetAllSettings()
    ns.ResetAll()
    ns.Alerts:ApplyAll()
    ns.Reminder.ApplyAll()
    ns.Reminder.Evaluate()
    ns.Sheep.SettingsChanged()
    ns.IceBlock.SettingsChanged()
    ns.Barrier.SettingsChanged()
    ns.Engine.SettingsChanged()
    ns.Options:Refresh()
    U.Print(L.RESET_ALL_DONE)
    ns.Engine.CheckTalents()
end

-- The talents switch their procs on (once per character)
function ns.SetAutoEnable(on)
    ns.db.autoEnable = on and true or false
    if on then ns.Engine.CheckTalents() end
    ns.Options:Refresh()
end

-- The game's spell alerts switched on when a proc needs them (Fingers of Frost)
function ns.SetGameAlerts(on)
    ns.db.gameAlerts = on and true or false
    if on then ns.Engine.CheckGameAlerts() end
    ns.Options:Refresh()
end

-- The game's Cooldown Manager switched on when a proc needs it (every proc, in combat)
function ns.SetCdmAuto(on)
    ns.db.cdmAuto = on and true or false
    if on then ns.Engine.CheckCooldownManagerOn() end
    ns.Options:Refresh()
end

-- What the game draws itself (GameAura.lua): the time and stacks over the alerts, and the
-- whole alert of a proc MageProcs can't see in combat
function ns.SetGameData(on)
    ns.db.gameData = on and true or false
    ns.Engine.SettingsChanged()
    ns.Options:Refresh()
end
function ns.SetGameAlert(on)
    ns.db.gameAlert = on and true or false
    ns.Engine.SettingsChanged()
    ns.Options:Refresh()
end

-- The alerts' sounds played by the game itself, as the buff appears (Sounds.lua)
function ns.SetSoundGame(on)
    ns.db.soundGame = on and true or false
    ns.Sound.SyncNative()
    ns.Options:Refresh()
end

-- The Cooldown Manager's icons kept invisible (CooldownManager.lua)
function ns.SetCdmHide(on)
    ns.db.cdmHide = on and true or false
    ns.CooldownManager.Apply()
    ns.Options:Refresh()
end

-- Its cooldown rows (Essential, Utility) kept invisible too
function ns.SetCdmHideCooldowns(on)
    ns.db.cdmHideCooldowns = on and true or false
    ns.CooldownManager.Apply()
    ns.Options:Refresh()
end

----------------------------------------------------------------------
-- Start-up
----------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_LOGOUT")
f:SetScript("OnEvent", U.Safe("login", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        f:UnregisterEvent("ADDON_LOADED")
        ns.LoadDB()
        ns.Options:Init()
    elseif event == "PLAYER_LOGIN" then
        local _, class = UnitClass("player")
        ns.playerClass = class
        ns.isMage = (class == "MAGE")
        -- This character's profile (the client may not know who it is when the settings load)
        ns.UseProfile(ns.CharProfile())
        ns.UpdateInfo()
        -- SunAuras: motor de alertas e auras customizadas ativo para TODAS as classes!
        ns.Alerts:Prepare()
        ns.Engine.Start()
        ns.GameAura.Start()
        if ns.isMage then
            -- Modulos exclusivos de mago rodam somente em magos
            ns.Reminder.Start()
            ns.Sheep.Start()
            ns.IceBlock.Start()
            ns.Barrier.Start()
            ns.CooldownManager.Apply()
            ns.CooldownManager.TellCooldowns()
            ns.Engine.CheckGameAlerts()
            C_Timer.After(10, U.Safe("cdm", ns.Engine.CheckCooldownManager))
        end
        if ns.freshInstall then
            U.Print("|cFFFFB347SunAuras|r carregado! Digite |cFFB880FF/sa|r ou |cFFB880FF/sunauras|r para abrir e adicionar suas auras.")
        end
        ns.Engine.Request()
    elseif event == "PLAYER_LOGOUT" then
        ns.Alerts:HideAll()
        ns.Reminder.HideNow()
    end
end))

----------------------------------------------------------------------
-- Slash command: /mp (and /mageprocs, always free of conflicts)
----------------------------------------------------------------------
local function Help()
    U.Print(L.HELP_HEAD)
    for _, line in ipairs({ L.HELP_OPEN, L.HELP_TEST, L.HELP_MOVE, L.HELP_RESET, L.HELP_DEBUG, L.HELP_STATUS, L.HELP_BUFFS, L.HELP_ERRORS }) do
        U.Print("  " .. line)
    end
end

SLASH_SUNAURAS1 = "/sa"
SLASH_SUNAURAS2 = "/sunauras"
SlashCmdList.SUNAURAS = U.Safe("command", function(msg)
    if not ns.db then return end
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local cmd, rest = msg:match("^(%S*)%s*(.-)$")
    if cmd == "" or cmd == "options" or cmd == "config" then
        ns.Options:Toggle()
    elseif cmd == "test" then
        local secs = tonumber(rest)
        if secs then ns.db.testDuration = U.Clamp(math.floor(secs), 2, 30) end
        if rest == "stop" then ns.Engine.StopTests() else ns.Engine.Test() end
    elseif cmd == "move" or cmd == "lock" or cmd == "unlock" then
        ns.Mover:Toggle()
    elseif cmd == "reset" then
        ns.ResetLayout()
        ns.Alerts:ApplyAll()
        ns.Reminder.ApplyAll()
        ns.Sheep.ApplyAll()
        ns.IceBlock.ApplyAll()
        ns.Barrier.SettingsChanged()
        ns.Options:Refresh()
        U.Print(L.RESET_DONE)
    elseif cmd == "debug" then
        ns.SetDebug(not ns.debug)
    elseif cmd == "status" then
        ns.Engine.Status()
    elseif cmd == "errors" then
        local list = ns.db.errors
        if rest == "clear" then
            ns.db.errors = {}
            U.Print(L.ERRORS_CLEARED)
        elseif type(list) ~= "table" or #list == 0 then
            U.Print(L.ERRORS_NONE)
        else
            U.Print(L.ERRORS_HEAD)
            for i, e in ipairs(list) do
                U.Print(("%d. [%s] %s, MageProcs %s, build %s, x%d"):format(i, L["PART_" .. e.part] or e.part,
                    e.at, e.version or "?", e.build or "?", e.count))
                for line in e.msg:gmatch("[^\n]+") do U.Print("    " .. line) end
            end
        end
    elseif cmd == "buffs" then
        local list = ns.Detect.ListBuffs(ns.inCombat)
        if not list then
            U.Print(L.BUFFS_UNREADABLE)
        elseif #list == 0 then
            U.Print(L.BUFFS_NONE)
        else
            U.Print(L.BUFFS_HEAD:format(U.Build()))
            for _, b in ipairs(list) do
                local d = b.dur and b.dur > 0 and ("%g s"):format(math.floor(b.dur * 10 + 0.5) / 10) or "-"
                U.Print(("  %s - %s - %s - x%s%s"):format(tostring(b.id or "?"), b.name or "?", d,
                    tostring(b.stacks or 0), b.procs and ("  |cff40ff40= " .. b.procs .. "|r") or ""))
            end
        end
    else
        Help()
    end
end)
