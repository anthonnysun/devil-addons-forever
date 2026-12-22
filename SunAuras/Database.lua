-- MageProcs: saved settings (MageProcsDB, shared by every character of the account),
-- their defaults, version migrations, and a repair pass that puts any damaged or out-of-range
-- value back to its default instead of letting it break the addon.
--
-- Profiles: the procs', the buff reminders' and the timers' settings live in named profiles
-- (db.profiles[name] = { procs, reminders, timers }). Each character uses one (db.chars, by GUID); a
-- character that never chose one uses the default profile (db.defaultProfile, the first one
-- unless changed). The settings for the whole addon (General) are the account's, outside them.
local _, ns = ...
local U = ns.U

ns.DB_VERSION = 9

-- Settings for the whole addon
local GLOBAL_DEFAULTS = {
    selected = "heatingUp",   -- the proc the options page shows
    testDuration = 8,         -- seconds a test preview lasts
    gridSize = 32,
    snap = true,
    windowSounds = true,      -- the game's open/close sounds for the options window
    optionsTab = "style",     -- the tab the options window opens on (a proc's tabs)
    section = "procs",        -- what the options page shows: "general", "procs", "reminders" or "timers"
    selectedReminder = "intellect",
    reminderTab = "rcheck",   -- the tab a reminder's page opens on
    timerTab = "tcheck",      -- the tab the Polymorph timer's page opens on
    iceTab = "icheck",        -- the tab the Ice Block timer's page opens on (1.15.0)
    barrierTab = "bcheck",    -- the tab a shield bar's page opens on
    selectedShield = "barrier", -- the shield bar the options page shows (Barrier.lua KEYS)
    autoEnable = true,        -- switch on, once per character, the procs its talents give
    gameAlerts = true,        -- switch the game's spell alerts on when a proc needs them
    cdmAuto = true,           -- switch the game's Cooldown Manager on when a proc needs it
    cdmHideCooldowns = false, -- also keep its cooldown rows (Essential, Utility) invisible (CooldownManager.lua)
    gameData = true,          -- the game draws the real time left and stacks over the alerts (GameAura.lua)
    gameAlert = true,         -- the game draws the whole alert of a proc MageProcs can't see in combat
    soundChannel = "Master",  -- the game's sound channel the alerts' sounds play on
    soundGame = true,         -- the game plays the alerts' sounds itself, as the buff appears (Sounds.lua)
    customSoundNext = 1,      -- the number the next sound of the player's own gets
    customNext = 1,           -- the number the next buff of the player's own gets (its key: "custom" .. n)
}

-- Settings of one proc; each proc's own defaults (Procs.lua) come first
local PROC_DEFAULTS = {
    enabled = false,
    style = "arcs", color = "arcane",
    scale = 0.9, alpha = 1,
    showIcon = true, showLabel = true, showTimer = true, showStacks = true,
    icon = "spell",           -- "spell": the spell to press; "proc": the proc's own icon (Procs.lua procIcon)
    edges = false,
    edgesOnly = false,        -- only the glow on the screen edges, not the alert (with edges on)
    sound = "none",           -- played when the alert appears (Sounds.lua)
    minStacks = 1,
    -- Cooldowns only (Procs.lua kind "cooldown"): shown when the spell is "ready", while it is
    -- on its "cooldown", or for cdFlash seconds once it is ready again ("flash", 1.13.0); in
    -- combat only
    cdShow = "ready", combatOnly = true, cdFlash = 3,
    -- 1.13.0, buffs of the player's own only: shown while the buff is "up", or while it is
    -- "missing" (out of combat; asked for on CurseForge: "a popup only when the buff is missing")
    buffShow = "up",
    -- 1.11.0: how far apart a style's two sides are (1 = as drawn; asked for on CurseForge: "adjust
    -- the distance between them"), and the time left in red for its last seconds (0 = never)
    spread = 1, warnAt = 0,
    -- 1.13.0, procs with charges (Fingers of Frost): a two-sided style shows one side while one
    -- charge is left (asked for on CurseForge: "one side disappears after the first charge")
    sideCharge = true,
    -- 1.11.0: a look of its own from a number of stacks on ("" = the proc's own), asked for on
    -- CurseForge: "1 stack of Heating Up looks like x, 2 stacks look like y, 3 like z"
    look2Style = "", look2Color = "", look3Style = "", look3Color = "",
    look4Style = "", look4Color = "", look5Style = "", look5Color = "",
    x = 0, y = 160,
}
-- The stack counts a look of its own can be chosen for (from 2: one stack is the proc's own look)
ns.STACK_LOOKS = { 2, 3, 4, 5 }


-- How each setting is checked: a type, and a range for numbers
local RULES = {
    enabled = "boolean", showIcon = "boolean", showLabel = "boolean", showTimer = "boolean",
    showStacks = "boolean", edges = "boolean", edgesOnly = "boolean",
    touched = "boolean",      -- switched on or off by hand: never switched by the talents (no default)
    style = "string", color = "string", sound = "string", icon = "string", cdShow = "string",
    combatOnly = "boolean", cdFlash = { 1, 15 }, buffShow = "string",
    scale = { 0.4, 3 }, alpha = { 0.1, 1 }, minStacks = { 1, 10 },
    spread = { 0.5, 3 }, warnAt = { 0, 30 }, sideCharge = "boolean",
    look2Style = "string", look2Color = "string", look3Style = "string", look3Color = "string",
    look4Style = "string", look4Color = "string", look5Style = "string", look5Color = "string",
    x = { -3000, 3000 }, y = { -3000, 3000 },
}

-- The buff reminders (Reminder.lua), each one on its own: when it shows, its look and place
ns.REMINDER_KEYS = { "intellect", "food", "armor", "gem" }
local REMINDER_DEFAULTS = {
    enabled = true,
    hideResting = false,
    color = "gold", scale = 1, alpha = 1,
    showIcon = true, glow = false,
    edges = false,            -- the glow on the screen edges while it shows (1.11.0)
    x = 0,
}
-- What one reminder has of its own (it comes first)
local REMINDER_OWN = {
    intellect = { y = -144 },
    food = { y = -176, foodMin = 1 },   -- conjured food and drink, together
    -- A Mage armor: "any", "mage" (Mage Armor) or "frost" (Frost or Ice Armor). Off by default:
    -- asked for by a player (1.8.0), after the armor line had been taken out of the reminder
    armor = { y = -208, enabled = false, armor = "any" },
    -- A mana gem of the best rank known, in the bags (asked for, 1.10.1)
    gem = { y = -240 },
}
local REMINDER_RULES = {
    enabled = "boolean", hideResting = "boolean", showIcon = "boolean", glow = "boolean", edges = "boolean", color = "string",
    armor = "string", foodMin = { 1, 40 }, scale = { 0.4, 3 }, alpha = { 0.1, 1 }, x = { -3000, 3000 }, y = { -3000, 3000 },
}
-- The timers (Sheep.lua): the Polymorph timer, shown by the game itself; the Ice Block timer
-- (IceBlock.lua, 1.15.0), the same way; and the shield bars (Barrier.lua), kept with them (one
-- place, one size, one look each)
ns.TIMER_KEYS = { "sheep", "iceBlock", "barrier", "mana", "fireWard", "frostWard" }
local TIMER_DEFAULTS = {
    sheep = {
        enabled = true,
        look = "dream",           -- "dream" (icon, Zzz, time under it), "clock" or "compact"
        showZzz = true, showTime = true,
        color = "arcane", scale = 1, alpha = 1,
        fromTarget = true, fromFocus = true, fromNameplates = true,
        x = -260, y = 40,
    },
    -- 1.15.0, asked for by Pedro: the time Ice Block has left, as the Polymorph timer
    iceBlock = {
        enabled = true,
        look = "frozen",          -- "frozen" (icon, shards round it, time under it), "clock" or "compact"
        showShards = true, showTime = true,
        color = "ice", scale = 1, alpha = 1,
        x = 260, y = 40,
    },
    -- The shield bars (1.12.0: one per shield, each with its own look and place)
    barrier = {
        enabled = true,
        skin = "ice",             -- "arc", "ice", "crystal", "shield" or "bar" (Barrier.lua)
        gradient = true, showText = true, mirror = false, reverse = false,
        timeAbove = false,        -- 1.13.0: its real time left above the bar (the game writes it)
        color = "ice", scale = 1, alpha = 1,
        x = 130, y = -30,
    },
    mana = {
        enabled = true,
        skin = "arc", gradient = true, showText = true, mirror = true, reverse = false, timeAbove = false,
        color = "arcane", scale = 1, alpha = 1,
        x = -130, y = -30,
    },
    fireWard = {
        enabled = true,
        skin = "shield", gradient = true, showText = true, mirror = false, reverse = false, timeAbove = false,
        color = "fire", scale = 1, alpha = 1,
        x = 130, y = -150,
    },
    frostWard = {
        enabled = true,
        skin = "shield", gradient = true, showText = true, mirror = false, reverse = false, timeAbove = false,
        color = "frost", scale = 1, alpha = 1,
        x = -130, y = -150,
    },
}
ns.SHIELD_KEYS = { "barrier", "mana", "fireWard", "frostWard" }
local SHIELD_SET = {}
for _, k in ipairs(ns.SHIELD_KEYS) do SHIELD_SET[k] = true end
local TIMER_RULES = {
    enabled = "boolean", look = "string", showZzz = "boolean", showShards = "boolean", showTime = "boolean", color = "string",
    fromTarget = "boolean", fromFocus = "boolean", fromNameplates = "boolean",
    skin = "string", gradient = "boolean", showText = "boolean", mirror = "boolean", reverse = "boolean",
    timeAbove = "boolean",
    scale = { 0.4, 3 }, alpha = { 0.1, 1 }, x = { -3000, 3000 }, y = { -3000, 3000 },
}
-- Each timer's looks (a shield bar has skins instead)
local LOOKS = { sheep = { dream = true, clock = true, compact = true },
                iceBlock = { frozen = true, clock = true, compact = true } }
local SKINS = { arc = true, ice = true, crystal = true, shield = true, bar = true }

local function reminderDefault(key, field)
    local own = REMINDER_OWN[key]
    if own and own[field] ~= nil then return own[field] end
    return REMINDER_DEFAULTS[field]
end
local GLOBAL_RULES = {
    selected = "string", snap = "boolean", windowSounds = "boolean", autoEnable = "boolean", gameAlerts = "boolean",
    cdmAuto = "boolean", cdmHideCooldowns = "boolean", gameData = "boolean", gameAlert = "boolean", soundGame = "boolean",
    optionsTab = "string",
    section = "string", selectedReminder = "string", reminderTab = "string", timerTab = "string", barrierTab = "string",
    iceTab = "string",
    selectedShield = "string",
    testDuration = { 2, 30 }, gridSize = { 8, 128 }, customSoundNext = { 1, 1e9 }, customNext = { 1, 1e9 },
    soundChannel = "string",
}

local function valid(rule, v)
    if type(rule) == "string" then return type(v) == rule end
    return type(v) == "number" and v == v and v >= rule[1] and v <= rule[2]
end

local function procDefault(key, field)
    local p = ns.PROC_BY[key]
    if p and p.defaults and p.defaults[field] ~= nil then return p.defaults[field] end
    if field == "enabled" and p then return p.defaultOn and true or false end
    return PROC_DEFAULTS[field]
end
ns.ProcDefault = procDefault

-- Older layouts of the saved table are brought up to date one version at a time.
-- Version 1 is the first released layout; later versions add a function here.
local MIGRATIONS = {
    -- 2: the one buff reminder (two lines in one frame, one set of settings) becomes two
    -- reminders with their own settings, each one where its line was
    [2] = function(db)
        local old = db.reminder
        db.reminder = nil
        if type(old) ~= "table" or db.reminders ~= nil then return end
        local function copy(on)
            local c = {}
            for _, f in ipairs({ "hideResting", "color", "custom", "scale", "alpha", "glow", "x" }) do c[f] = old[f] end
            c.showIcon = old.showIcons
            if old.enabled == false or on == false then c.enabled = false end
            return c
        end
        local intellect, food = copy(old.intellect), copy(old.food)
        food.foodMin = old.foodMin
        if type(old.y) == "number" and type(old.scale) == "number" then
            intellect.y, food.y = old.y + 16 * old.scale, old.y - 16 * old.scale
        end
        db.reminders = { intellect = intellect, food = food }
    end,
    -- 3: procs are switched on by the talents unless switched by hand. The saved "enabled" was
    -- written even when never touched, so only a value other than the default counts as by hand
    [3] = function(db)
        if type(db.procs) ~= "table" then return end
        for key, c in pairs(db.procs) do
            if type(c) == "table" and ns.PROC_BY[key] and type(c.enabled) == "boolean"
                and c.enabled ~= procDefault(key, "enabled") then
                c.touched = true
            end
        end
    end,
    -- 4: profiles. The settings so far become the first profile, which every character uses
    [4] = function(db)
        if type(db.profiles) == "table" then return end
        local name = ns.L.PROFILE_DEFAULT
        db.profiles = { [name] = { procs = db.procs, reminders = db.reminders } }
        db.defaultProfile = name
        db.procs, db.reminders = nil, nil
    end,
    -- 5: Wake of Fire is gone (15 Oct 2026 beta build: the talent became Improved Fire Blast).
    -- Its settings leave every profile, and everything learned about it goes too; the kill
    -- trigger's per-character record (seenOn) served only it
    -- 6: one shield bar per shield (1.12.0). The single bar's choices become each bar's own: a
    -- shield it left out is switched off, Mana Shield's color is its bar's color
    [6] = function(db)
        for _, prof in pairs(type(db.profiles) == "table" and db.profiles or {}) do
            local t = type(prof) == "table" and prof.timers
            local b = type(t) == "table" and t.barrier
            if type(b) == "table" then
                local function own(key)
                    if type(t[key]) ~= "table" then t[key] = {} end
                    return t[key]
                end
                if b.manaShield == false then own("mana").enabled = false end
                if b.wards == false then own("fireWard").enabled = false; own("frostWard").enabled = false end
                if type(b.manaColor) == "string" then
                    if b.manaColor == "same" then
                        own("mana").color = b.color
                        if b.color == "custom" then own("mana").custom = b.custom end
                    else
                        own("mana").color = b.manaColor
                    end
                end
                if b.iceBarrier == false then b.enabled = false end
                b.iceBarrier, b.manaShield, b.wards, b.manaColor, b.showTime = nil, nil, nil, nil, nil
            end
        end
    end,
    [5] = function(db)
        local gone = "wakeOfFire"
        for _, prof in pairs(type(db.profiles) == "table" and db.profiles or {}) do
            if type(prof) == "table" and type(prof.procs) == "table" then prof.procs[gone] = nil end
        end
        if db.selected == gone then db.selected = "heatingUp" end
        for _, field in ipairs({ "learned", "verify", "gameArt", "alertSeen", "probe" }) do
            if type(db[field]) == "table" then db[field][gone] = nil end
        end
        for _, t in pairs(type(db.autoOn) == "table" and db.autoOn or {}) do
            if type(t) == "table" then t[gone] = nil end
        end
        db.seenOn = nil
    end,
    -- 7 (1.13.0): Arcane Blast's mana cost given another chance. Up to 1.12.0 a reload with its
    -- stacks up took the cost then as the usual one, so the count read 0 against the debuff and
    -- the cost was switched off for the build ("the stacks only show out of combat")
    [7] = function(db)
        for key, r in pairs(type(db.costInfo) == "table" and db.costInfo or {}) do
            if key ~= "build" and type(r) == "table" then r.off = nil end
        end
    end,
    -- 8 (1.16.0): what was learned wrongly about Arcane Blast goes. Its debuff, re-stamped by the
    -- game on the 3rd and 4th stack, taught a short duration and "from the last cast"; a reading
    -- under Clearcasting (everything free) could teach a wrong cost step or switch the cost off
    [8] = function(db)
        if type(db.learned) == "table" then db.learned.arcaneBlast = nil end
        if type(db.castModel) == "table" then db.castModel.arcaneBlast = nil end
        if type(db.costInfo) == "table" then db.costInfo.arcaneBlast = nil end
    end,
    -- 9 (2.0.0): a fresh start for what earlier versions' errors may have caused. Their errors
    -- (/mp errors) go, and so do the self-checks' switch-offs for a game build (the Polymorph
    -- timer, what the game draws of a proc): up to 1.17.1 a secret compared in combat (the shield
    -- bars, the aura events in groups) could stop parts of MageProcs and make a self-check
    -- disagree. Each self-check runs again and switches off again only if it still disagrees
    [9] = function(db)
        db.errors = nil
        db.sheepOff = nil
        db.stacksOff = nil
    end,
}

-- A color picked with the color picker: three numbers from 0 to 1
local function badCustom(c)
    local cu = c.custom
    if cu ~= nil and not (type(cu) == "table" and valid({ 0, 1 }, cu[1]) and valid({ 0, 1 }, cu[2]) and valid({ 0, 1 }, cu[3])) then
        c.custom = nil
        if c.color == "custom" then c.color = nil end
    end
end

-- One profile's procs and reminders; unknown keys (a newer version's) are left alone
local function RepairProfile(prof)
    if type(prof.procs) ~= "table" then prof.procs = {} end
    if prof.reminders ~= nil and type(prof.reminders) ~= "table" then prof.reminders = nil end
    for key, c in pairs(prof.reminders or {}) do
        if type(c) ~= "table" then
            prof.reminders[key] = nil
        elseif REMINDER_OWN[key] then
            for field, rule in pairs(REMINDER_RULES) do
                if c[field] ~= nil and not valid(rule, c[field]) then c[field] = nil end
            end
            badCustom(c)
            if c.foodMin then c.foodMin = math.floor(c.foodMin) end
            if c.armor ~= nil and c.armor ~= "any" and c.armor ~= "mage" and c.armor ~= "frost" then c.armor = nil end
        end
    end
    if prof.timers ~= nil and type(prof.timers) ~= "table" then prof.timers = nil end
    for key, c in pairs(prof.timers or {}) do
        if type(c) ~= "table" then
            prof.timers[key] = nil
        elseif TIMER_DEFAULTS[key] then
            for field, rule in pairs(TIMER_RULES) do
                if c[field] ~= nil and not valid(rule, c[field]) then c[field] = nil end
            end
            if c.look ~= nil and not (LOOKS[key] and LOOKS[key][c.look]) then c.look = nil end
            if c.skin ~= nil and not SKINS[c.skin] then c.skin = nil end
            badCustom(c)
        end
    end
    for key, c in pairs(prof.procs) do
        if type(c) ~= "table" then
            prof.procs[key] = nil
        elseif ns.PROC_BY[key] then
            for field, rule in pairs(RULES) do
                if c[field] ~= nil and not valid(rule, c[field]) then c[field] = nil end
            end
            badCustom(c)
            if c.icon ~= nil and c.icon ~= "spell" and c.icon ~= "proc" then c.icon = nil end
            if c.cdShow ~= nil and c.cdShow ~= "ready" and c.cdShow ~= "cooldown" and c.cdShow ~= "flash" then c.cdShow = nil end
            if c.buffShow ~= nil and c.buffShow ~= "up" and c.buffShow ~= "missing" then c.buffShow = nil end
            if c.minStacks and ns.PROC_BY[key].maxStacks then
                c.minStacks = U.Clamp(math.floor(c.minStacks), 1, ns.PROC_BY[key].maxStacks)
            end
            -- A look of its own per stack: a style or a color the addon has, or "" (the proc's own)
            for _, n in ipairs(ns.STACK_LOOKS) do
                local s, col = c["look" .. n .. "Style"], c["look" .. n .. "Color"]
                if s ~= nil and s ~= "" and not (ns.STYLE_BY and ns.STYLE_BY[s]) then c["look" .. n .. "Style"] = nil end
                if col ~= nil and col ~= "" and not (ns.Alerts and ns.Alerts.HasColor(col)) then c["look" .. n .. "Color"] = nil end
            end
        end
    end
end

local function ProfileNames(db)
    local t = {}
    for n, v in pairs(db.profiles) do
        if type(n) == "string" and type(v) == "table" then t[#t + 1] = n end
    end
    table.sort(t, function(a, b) return a:lower() < b:lower() end)
    return t
end

local function RepairProfiles(db)
    if type(db.profiles) ~= "table" then db.profiles = {} end
    for name, prof in pairs(db.profiles) do
        if type(name) ~= "string" or name == "" or type(prof) ~= "table" then
            db.profiles[name] = nil
        else
            RepairProfile(prof)
        end
    end
    local names = ProfileNames(db)
    if #names == 0 then
        names[1] = ns.L.PROFILE_DEFAULT
        db.profiles[names[1]] = { procs = {} }
    end
    if type(db.defaultProfile) ~= "string" or not db.profiles[db.defaultProfile] then
        db.defaultProfile = names[1]
    end
    if type(db.chars) ~= "table" then db.chars = {} end
    for c, name in pairs(db.chars) do
        if type(name) ~= "string" or not db.profiles[name] then db.chars[c] = nil end
    end
end

-- The player's own sounds (Sounds.lua): a number, a name and a file each; numbers never reused
local function RepairSounds(db)
    local okChannel = false
    for _, c in ipairs(ns.Sound.CHANNELS) do if db.soundChannel == c then okChannel = true end end
    if not okChannel then db.soundChannel = GLOBAL_DEFAULTS.soundChannel end
    local list, seen, top = {}, {}, 0
    for _, c in ipairs(type(db.customSounds) == "table" and db.customSounds or {}) do
        if type(c) == "table" and valid({ 1, 1e9 }, c.id) and c.id % 1 == 0 and not seen[c.id]
            and type(c.name) == "string" and c.name ~= "" and #c.name <= 40
            and type(c.file) == "string" and ns.Sound.CleanFile(c.file) == c.file and #list < ns.Sound.MAX_CUSTOM then
            seen[c.id] = true
            list[#list + 1] = c
            top = math.max(top, c.id)
        end
    end
    db.customSounds = list
    if db.customSoundNext <= top then db.customSoundNext = top + 1 end
end

local function Repair(db)
    RepairProfiles(db)
    if type(db.learned) ~= "table" then db.learned = {} end
    if type(db.verify) ~= "table" then db.verify = {} end
    if type(db.gameArt) ~= "table" then db.gameArt = {} end
    if type(db.autoOn) ~= "table" then db.autoOn = {} end
    if type(db.alertSeen) ~= "table" then db.alertSeen = {} end
    if type(db.probe) ~= "table" then db.probe = {} end
    if type(db.castModel) ~= "table" then db.castModel = {} end
    for key, v in pairs(db.castModel) do
        if key ~= "build" and v ~= "first" and v ~= "last" then db.castModel[key] = nil end
    end
    -- What a stack does to the cost, as seen on this build (Detect.CostStacks): its step, and
    -- whether the cost was ever seen to follow the stacks (ok) or to miss them (off)
    if type(db.costInfo) ~= "table" then db.costInfo = {} end
    for key, v in pairs(db.costInfo) do
        if key ~= "build" and not (type(v) == "table" and (v.step == nil or valid({ 0.2, 4 }, v.step))
            and (v.ok == nil or v.ok == true) and (v.off == nil or v.off == true)) then
            db.costInfo[key] = nil
        end
    end
    for key, r in pairs(db.probe) do
        if key ~= "build" and not (type(r) == "table" and valid({ 0, 1e9 }, r.reads) and type(r.changes) == "table") then
            db.probe[key] = nil
        end
    end
    for k, rule in pairs(GLOBAL_RULES) do
        if not valid(rule, db[k]) then db[k] = GLOBAL_DEFAULTS[k] end
    end
    -- Whether the Cooldown Manager's icons stay invisible: nil until decided (CooldownManager.lua),
    -- and kept by "Reset all" (it follows who turned the Cooldown Manager on)
    if db.cdmHide ~= nil and type(db.cdmHide) ~= "boolean" then db.cdmHide = nil end
    -- Told once that the cooldown rows show again (1.10.0)
    if db.cdmCooldownsTold ~= nil and db.cdmCooldownsTold ~= true then db.cdmCooldownsTold = nil end
    if not ns.PROC_BY[db.selected] then db.selected = GLOBAL_DEFAULTS.selected end
    if not REMINDER_OWN[db.selectedReminder] then db.selectedReminder = GLOBAL_DEFAULTS.selectedReminder end
    if not SHIELD_SET[db.selectedShield] then db.selectedShield = GLOBAL_DEFAULTS.selectedShield end
    if db.section ~= "reminders" and db.section ~= "general" and db.section ~= "timers" and db.section ~= "barrier"
        and db.section ~= "iceblock" then
        db.section = "procs"
    end
    -- The Polymorph IDs learned on this account (Sheep.lua), and the build the self-check
    -- turned the timer off on
    local ids, seen = {}, {}
    for _, id in ipairs(type(db.sheepIds) == "table" and db.sheepIds or {}) do
        if valid({ 1, 1e9 }, id) and id % 1 == 0 and not seen[id] and #ids < 20 then
            seen[id] = true
            ids[#ids + 1] = id
        end
    end
    db.sheepIds = ids
    if type(db.sheepOff) ~= "string" then db.sheepOff = nil end
    -- Errors kept for a report (Util.lua): each with where, what and how often
    local errs = {}
    for _, e in ipairs(type(db.errors) == "table" and db.errors or {}) do
        if type(e) == "table" and type(e.part) == "string" and type(e.msg) == "string" and valid({ 1, 1e9 }, e.count) then
            errs[#errs + 1] = e
        end
    end
    db.errors = errs
    -- The buff IDs learned for what the game draws and plays (GameAura.lua, Sounds.lua), and the
    -- build its self-check turned the game's frames off on, per proc
    local stackIds, stacksOff = {}, {}
    for key, list in pairs(type(db.stackIds) == "table" and db.stackIds or {}) do
        if ns.PROC_BY[key] and type(list) == "table" then
            local out, seenId = {}, {}
            for _, id in ipairs(list) do
                if valid({ 1, 1e9 }, id) and id % 1 == 0 and not seenId[id] and #out < 10 then
                    seenId[id] = true
                    out[#out + 1] = id
                end
            end
            if #out > 0 then stackIds[key] = out end
        end
    end
    for key, build in pairs(type(db.stacksOff) == "table" and db.stacksOff or {}) do
        if ns.PROC_BY[key] and type(build) == "string" then stacksOff[key] = build end
    end
    db.stackIds, db.stacksOff = stackIds, stacksOff
    RepairSounds(db)
    for key, l in pairs(db.learned) do
        if type(l) ~= "table" or not valid({ 0.5, 600 }, l.dur) then db.learned[key] = nil end
    end
    -- The options window: its anchor, offsets and size, or nothing (default place)
    local w = db.window
    if w ~= nil and not (type(w) == "table" and type(w.point) == "string" and type(w.relPoint) == "string"
        and valid({ -5000, 5000 }, w.x) and valid({ -5000, 5000 }, w.y)
        and valid({ 200, 4000 }, w.w) and valid({ 200, 4000 }, w.h)) then
        db.window = nil
    end
end

-- The player's own buffs (Procs.lua): a number, and a spell ID or a buff name, each; numbers never
-- reused (their settings in the profiles keep their key). Made procs here, before the repair,
-- which keeps only the settings of procs it knows
local function LoadCustoms(db)
    local list, seen, top = {}, {}, 0
    for _, c in ipairs(type(db.customs) == "table" and db.customs or {}) do
        if type(c) == "table" and valid({ 1, 1e9 }, c.n) and c.n % 1 == 0 and not seen[c.n] and #list < ns.CUSTOM_MAX then
            local id = (valid({ 1, 1e9 }, c.id) and c.id % 1 == 0) and c.id or nil
            local name = (type(c.name) == "string" and c.name ~= "" and #c.name <= 60) and c.name or nil
            if id or name then
                seen[c.n] = true
                list[#list + 1] = { n = c.n, id = id, name = name }
                top = math.max(top, c.n)
            end
        end
    end
    db.customs = list
    if not valid(GLOBAL_RULES.customNext, db.customNext) or db.customNext <= top then db.customNext = top + 1 end
    for _, c in ipairs(list) do ns.RegisterCustom(c) end
end

-- A buff of the player's own added: by spell ID (a number) or by its name. Returns its key, or
-- nil and why not ("full", "known": already in the list)
function ns.AddCustom(id, name)
    local db = ns.db
    if #db.customs >= ns.CUSTOM_MAX then return nil, "full" end
    for _, c in ipairs(db.customs) do
        if (id and c.id == id) or (not id and name and c.name and c.name:lower() == name:lower()) then
            return nil, "known", "custom" .. c.n
        end
    end
    local c = { n = db.customNext, id = id, name = name }
    db.customNext = db.customNext + 1
    db.customs[#db.customs + 1] = c
    ns.RegisterCustom(c)
    return "custom" .. c.n
end

-- One taken out: from the list, every profile and what was learned about it
function ns.RemoveCustom(key)
    local db = ns.db
    for i = #db.customs, 1, -1 do
        if "custom" .. db.customs[i].n == key then table.remove(db.customs, i) end
    end
    for _, prof in pairs(db.profiles) do
        if type(prof) == "table" and type(prof.procs) == "table" then prof.procs[key] = nil end
    end
    for _, field in ipairs({ "learned", "verify", "gameArt", "alertSeen", "stackIds", "stacksOff" }) do
        if type(db[field]) == "table" then db[field][key] = nil end
    end
    ns.UnregisterCustom(key)
    if db.selected == key then db.selected = GLOBAL_DEFAULTS.selected end
end

function ns.LoadDB()
    ns.freshInstall = (type(SunAurasDB) ~= "table")
    local db = ns.freshInstall and {} or SunAurasDB
    SunAurasDB = db
    local from = tonumber(db.version) or (ns.freshInstall and ns.DB_VERSION or 1)
    for v = from + 1, ns.DB_VERSION do
        local fn = MIGRATIONS[v]
        if fn then
            local ok, err = pcall(fn, db)
            if not ok then U.Print(ns.L.MIGRATION_FAILED:format(v, tostring(err))) end
        end
    end
    db.version = ns.DB_VERSION
    for k, v in pairs(GLOBAL_DEFAULTS) do
        if db[k] == nil then db[k] = v end
    end
    LoadCustoms(db)
    Repair(db)
    ns.db = db
    ns.UseProfile(ns.CharProfile())
end

-- One proc's settings, with any missing value filled from the defaults (once per session:
-- the mark lives outside the saved table, so a setting added later is still filled in)
local filled = setmetatable({}, { __mode = "k" })
function ns.Cfg(key)
    local procs = ns.profile.procs
    local c = procs[key]
    if not c then
        c = {}
        procs[key] = c
    end
    if not filled[c] then
        for field in pairs(PROC_DEFAULTS) do
            if c[field] == nil then c[field] = procDefault(key, field) end
        end
        filled[c] = true
    end
    return c
end

-- One buff reminder's settings (the one chosen in the options when no key is given), filled
-- the same way
function ns.RCfg(key)
    key = key or ns.SelectedReminder()
    local all = ns.profile.reminders
    if not all then
        all = {}
        ns.profile.reminders = all
    end
    local c = all[key]
    if not c then
        c = {}
        all[key] = c
    end
    if not filled[c] then
        for field in pairs(REMINDER_DEFAULTS) do
            if c[field] == nil then c[field] = reminderDefault(key, field) end
        end
        for field, v in pairs(REMINDER_OWN[key] or {}) do
            if c[field] == nil then c[field] = v end
        end
        filled[c] = true
    end
    return c
end

-- One timer's settings, filled the same way
function ns.TCfg(key)
    local all = ns.profile.timers
    if not all then
        all = {}
        ns.profile.timers = all
    end
    local c = all[key]
    if not c then
        c = {}
        all[key] = c
    end
    if not filled[c] then
        for field, v in pairs(TIMER_DEFAULTS[key] or {}) do
            if c[field] == nil then c[field] = v end
        end
        filled[c] = true
    end
    return c
end
function ns.TimerDefault(key, field) return TIMER_DEFAULTS[key] and TIMER_DEFAULTS[key][field] end

-- The proc the options page shows
function ns.Selected() return ns.PROC_BY[ns.db.selected] and ns.db.selected or GLOBAL_DEFAULTS.selected end
function ns.Cur() return ns.Cfg(ns.Selected()) end

-- The shield bar the options page shows when a shield is chosen
function ns.SelectedShield()
    local k = ns.db.selectedShield
    return SHIELD_SET[k] and k or GLOBAL_DEFAULTS.selectedShield
end

-- The buff reminder the options page shows when the reminders are chosen
function ns.SelectedReminder()
    return REMINDER_OWN[ns.db.selectedReminder] and ns.db.selectedReminder or GLOBAL_DEFAULTS.selectedReminder
end

-- Back to the default place and size (one proc, one reminder, or all of them)
function ns.ResetLayout(key)
    for _, p in ipairs(ns.PROCS) do
        if not key or p.key == key then
            local c = ns.Cfg(p.key)
            c.x, c.y, c.scale = procDefault(p.key, "x"), procDefault(p.key, "y"), procDefault(p.key, "scale")
        end
    end
    for _, rk in ipairs(ns.REMINDER_KEYS) do
        if not key or rk == key then
            local c = ns.RCfg(rk)
            c.x, c.y, c.scale = reminderDefault(rk, "x"), reminderDefault(rk, "y"), reminderDefault(rk, "scale")
        end
    end
    for _, tk in ipairs(ns.TIMER_KEYS) do
        if not key or tk == key then
            local c, d = ns.TCfg(tk), TIMER_DEFAULTS[tk]
            c.x, c.y, c.scale = d.x, d.y, d.scale
        end
    end
end

-- Every setting back to its default: the profile in use and the whole addon's. Other profiles
-- and what was learned about the client are kept. The talents switch their procs on again, as
-- on a fresh install.
function ns.ResetAll()
    local db = ns.db
    ns.profile.procs = {}
    ns.profile.reminders = nil
    ns.profile.timers = nil
    db.autoOn = {}
    for k, v in pairs(GLOBAL_DEFAULTS) do db[k] = v end
end

-- Things known per character, by the player's GUID: the procs its talents already switched on
-- once (autoOn)
local function CharKey()
    local guid = UnitGUID and U.str(UnitGUID("player"))
    return guid
end
local function markHere(field, key)
    local c = CharKey()
    if not c then return end
    local t = ns.db[field][c]
    if type(t) ~= "table" then t = {}; ns.db[field][c] = t end
    t[key] = true
end
local function here(field, key)
    local c = CharKey()
    local t = c and ns.db[field][c]
    return type(t) == "table" and t[key] == true
end
function ns.MarkAutoDone(key) markHere("autoOn", key) end
function ns.AutoDone(key) return here("autoOn", key) end

----------------------------------------------------------------------
-- Profiles (the data only; Profiles.lua puts a change on screen)
----------------------------------------------------------------------
function ns.ProfileNames() return ProfileNames(ns.db) end

-- The profile this character uses: the one it chose, else the default one
function ns.CharProfile()
    local db, c = ns.db, CharKey()
    local name = c and db.chars[c]
    if type(name) == "string" and type(db.profiles[name]) == "table" then return name end
    return db.defaultProfile
end

-- Points the settings at a profile, and this character at it
function ns.UseProfile(name)
    local db = ns.db
    if type(name) ~= "string" or type(db.profiles[name]) ~= "table" then
        RepairProfiles(db)
        name = db.defaultProfile
    end
    ns.profileName, ns.profile = name, db.profiles[name]
    local c = CharKey()
    if c then db.chars[c] = name end
end

-- A copy of some saved settings with only known entries and valid values: what an imported
-- text may bring in. A value out of range is left out (its default fills in).
local function cleanCopy(src, rules, known)
    local out = {}
    if type(src) ~= "table" then return out end
    for key, c in pairs(src) do
        if type(key) == "string" and known(key) and type(c) == "table" then
            local t = {}
            for field, rule in pairs(rules) do
                local v = c[field]
                if v ~= nil and valid(rule, v) and (type(v) ~= "string" or (#v <= 40 and v:match("^[%w_]+$"))) then
                    t[field] = v
                end
            end
            local cu = c.custom
            if type(cu) == "table" and valid({ 0, 1 }, cu[1]) and valid({ 0, 1 }, cu[2]) and valid({ 0, 1 }, cu[3]) then
                t.custom = { cu[1], cu[2], cu[3] }
            end
            out[key] = t
        end
    end
    return out
end
function ns.CleanProfile(prof)
    if type(prof) ~= "table" then prof = {} end
    local p = { procs = cleanCopy(prof.procs, RULES, function(k) return ns.PROC_BY[k] ~= nil end),
                reminders = cleanCopy(prof.reminders, REMINDER_RULES, function(k) return REMINDER_OWN[k] ~= nil end),
                timers = cleanCopy(prof.timers, TIMER_RULES, function(k) return TIMER_DEFAULTS[k] ~= nil end) }
    RepairProfile(p)
    return p
end
-- What a profile text carries for each proc, reminder and timer (besides a custom color)
ns.PROC_FIELDS, ns.REMINDER_FIELDS, ns.TIMER_FIELDS = RULES, REMINDER_RULES, TIMER_RULES

-- Tables kept for one client build only (emptied when the build changes)
local function perBuild(t)
    local build = U.Build()
    if t.build ~= build then
        for k in pairs(t) do t[k] = nil end
        t.build = build
    end
    return t
end

-- Whether the game's own spell alert for a proc was ever seen on this client build
function ns.MarkAlertSeen(key) perBuild(ns.db.alertSeen)[key] = true end
function ns.AlertSeen(key)
    local t = ns.db.alertSeen
    return t.build == U.Build() and t[key] == true
end

-- The research probe's record on this client build: how many readings, and for each field that
-- changed between two readings, how often and the first few values seen (plain values only)
function ns.ProbeRecord(key)
    local t = perBuild(ns.db.probe)
    local r = t[key]
    if not r then r = { reads = 0, changes = {} }; t[key] = r end
    return r
end
function ns.ProbeResult(key)
    local t = ns.db.probe
    return t.build == U.Build() and t[key] or nil
end

-- A buff built by your own casts (Detect.SyncStacks): whether its time runs from the "last" cast
-- (renewed by each one) or the "first", as the buff read out of combat showed on this client
-- build; nil until seen (the last, then)
function ns.LearnCastModel(key, model)
    local p = ns.PROC_BY[key]
    if p and p.detect and p.detect.fixed then return end   -- always from the first cast
    local t = perBuild(ns.db.castModel)
    if t[key] == model then return end
    t[key] = model
    U.Debug("castmodel" .. key, "%s: the time runs from the %s cast (seen on the buff)", key, model)
end
function ns.CastModel(key)
    local t = ns.db.castModel
    return t.build == U.Build() and t[key] or nil
end

-- Stacks read from the cost (Detect.CostStacks), per client build: the step one stack adds, as the
-- debuff showed out of combat (nil: the client data's), and whether the cost was seen to follow
-- the debuff ("ok": it may then end the stacks in combat) or to miss it ("off": not used)
local function CostRecord(key)
    local t = perBuild(ns.db.costInfo)
    local r = t[key]
    if not r then r = {}; t[key] = r end
    return r
end
function ns.CostInfo(key)
    local t = ns.db.costInfo
    return t.build == U.Build() and t[key] or nil
end
function ns.CostStep(key)
    local r = ns.CostInfo(key)
    return r and r.step or nil
end
function ns.LearnCostStep(key, step)
    if not (step and step >= 0.2 and step <= 4) then return end
    step = U.Round(step, 0.05)
    local r = CostRecord(key)
    if r.step == step then return end
    r.step = step
    U.Debug("coststep" .. key, "%s: one stack adds %.2f to the cost (seen on the debuff)", key, step)
end
function ns.MarkCost(key, agree)
    local r = CostRecord(key)
    if agree then
        if not r.ok then r.ok = true end
        if r.off then
            r.off = nil
            U.Debug(nil, "%s: the mana cost follows the stacks again (used again)", key)
        end
    elseif not r.off then
        r.off = true
        U.Debug(nil, "%s: the mana cost doesn't follow the stacks on this build (not used, see /mp status)", key)
    end
end

-- Durations read from the aura out of combat (the only time the client shows them)
function ns.LearnDuration(key, dur)
    local p = ns.PROC_BY[key]
    if p and p.detect and p.detect.fixed then return end   -- its own, never learned (Arcane Blast)
    dur = U.Round(dur, 0.1)
    if dur < 0.5 or dur > 600 then return end
    local l = ns.db.learned[key]
    if l and l.dur == dur then return end
    ns.db.learned[key] = { dur = dur, build = U.Build() }
    U.Debug("learn" .. key, "%s: duration %.1f s learned from the aura", key, dur)
end

function ns.Duration(key)
    local p = ns.PROC_BY[key]
    if p and p.detect and p.detect.fixed and p.duration then return p.duration, "documented" end
    local l = ns.db.learned[key]
    if l and l.dur then return l.dur, "aura" end
    if p and p.duration then return p.duration, "documented" end
    return nil
end

-- Self-check, per client build: did the in-combat path agree with the aura when both could be read?
function ns.Verify(key, path, agree)
    local v = perBuild(ns.db.verify)
    local r = v[key]
    if not r then r = {}; v[key] = r end
    local e = r[path]
    if not e then e = { agree = 0, disagree = 0 }; r[path] = e end
    if agree then e.agree = e.agree + 1 else e.disagree = e.disagree + 1 end
end

function ns.VerifyResult(key, path)
    local v = ns.db.verify
    if v.build ~= U.Build() then return nil end
    return v[key] and v[key][path]
end
