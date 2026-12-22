-- MageProcs: a sound when an alert appears. Each proc chooses its own (none by default): one of
-- MageProcs's own (Media/Sounds, made by tools/generate_sounds.py), one of the game's, or one of
-- the player's own files.
--
-- The player's own files go in a folder of their own next to MageProcs's
-- (Interface\AddOns\MageProcs_Sounds), never inside it: an update of MageProcs replaces its whole
-- folder and would delete them. An addon can't list a folder, so each file is added by its name
-- (General > Sounds); the list is the account's, and a proc keeps the sound's number ("c3"),
-- so removing one never points a proc at another. The game only finds a
-- file that was there when it started: a file copied with the game open needs a restart.
--
-- Played by the game itself (General > Sounds, on by default): a proc whose sound is a file
-- (MageProcs's own or the player's) hands it to the game with C_UnitAuras.AddAuraSound, for each
-- of its buff IDs (GameAura.Ids), so the game plays it the moment the buff appears, in combat too,
-- whether or not MageProcs can see the proc then (SpellActivationOverlay does the same on Forever,
-- 2.8.6). The game cuts a sound after 5 seconds. MageProcs then doesn't play that proc's sound
-- itself, except for tests. Not for the game's own sound kits (the game takes a sound file, not a
-- kit) nor for a proc that waits for more stacks ("Show from N stacks": the game would sound at
-- the first one): those MageProcs plays, as the alert appears. Registered out of combat only; if
-- the game refuses, MageProcs plays every sound itself (/mp status says why).
local _, ns = ...
local U, L = ns.U, ns.L

local S = {}
ns.Sound = S

S.FOLDER = "Interface\\AddOns\\MageProcs_Sounds\\"
local OWN = "Interface\\AddOns\\SunAuras\\Media\\Sounds\\"
S.MAX_CUSTOM = 20
local GAP = 0.3           -- seconds: alerts that appear together play one sound, not a pile of them

-- The choices besides the player's own, in the order the options list them
ns.SOUNDS = {
    { key = "none" },
    { key = "chime", file = "chime" },
    { key = "arcane", file = "arcane" },
    { key = "fire", file = "fire" },
    { key = "frost", file = "frost" },
    { key = "pulse", file = "pulse" },
    { key = "g_power", kit = "UI_POWER_AURA_GENERIC", id = 23287 },   -- the game's proc alert sound
    { key = "g_raid", kit = "RAID_WARNING", id = 8959 },
    { key = "g_ready", kit = "READY_CHECK", id = 8960 },
    { key = "g_alarm", kit = "ALARM_CLOCK_WARNING_3", id = 12889 },
}
local BY = {}
for _, s in ipairs(ns.SOUNDS) do BY[s.key] = s end
S.BY = BY

-- The channels a sound can play on (the game's sound options set each one's volume)
S.CHANNELS = { "Master", "SFX", "Music", "Ambience", "Dialog" }

----------------------------------------------------------------------
-- The player's own sounds
----------------------------------------------------------------------
local function Custom(key)
    local id = type(key) == "string" and tonumber(key:match("^c(%d+)$"))
    if not id then return nil end
    for _, c in ipairs(ns.db.customSounds) do
        if c.id == id then return c end
    end
end

-- A file name as typed, made into a path: inside MageProcs_Sounds, or a full path from
-- Interface\ (sounds already kept by another addon). nil and the reason when it can't be one.
function S.CleanFile(text)
    local f = U.str(text) and text:match("^%s*(.-)%s*$") or ""
    f = f:gsub("/", "\\"):gsub("\\+", "\\"):gsub("^\\", "")
    if f == "" then return nil, L.SOUND_FILE_EMPTY end
    if #f > 200 or f:find("%.%.") or f:find(":") or f:find("[%c\"|]") then return nil, L.SOUND_FILE_BAD end
    local ext = f:match("%.(%w+)$")
    ext = ext and ext:lower()
    if ext ~= "ogg" and ext ~= "mp3" then return nil, L.SOUND_FILE_EXT end
    return f
end

function S.Path(file)
    if file:lower():find("^interface\\") then return file end
    return S.FOLDER .. file
end

-- Adds a file to the list; the new sound's key, or nil and why not
function S.Add(text)
    local file, err = S.CleanFile(text)
    if not file then return nil, err end
    local list = ns.db.customSounds
    for _, c in ipairs(list) do
        if c.file:lower() == file:lower() then return nil, L.SOUND_FILE_TWICE end
    end
    if #list >= S.MAX_CUSTOM then return nil, L.SOUND_FULL:format(S.MAX_CUSTOM) end
    local id = ns.db.customSoundNext
    ns.db.customSoundNext = id + 1
    local name = file:match("([^\\]+)%.%w+$") or file
    list[#list + 1] = { id = id, name = name:sub(1, 40), file = file }
    return "c" .. id
end

-- Removes one; the procs that played it, in every profile, go back to none
function S.Remove(key)
    local list = ns.db.customSounds
    for i, c in ipairs(list) do
        if "c" .. c.id == key then table.remove(list, i) break end
    end
    for _, prof in pairs(ns.db.profiles) do
        for _, c in pairs(type(prof.procs) == "table" and prof.procs or {}) do
            if type(c) == "table" and c.sound == key then c.sound = "none" end
        end
    end
    S.SyncNative()           -- the game no longer plays that file
end

----------------------------------------------------------------------
-- Names and choices
----------------------------------------------------------------------
function S.Name(key)
    if BY[key] then return L["SND_" .. key] end
    local c = Custom(key)
    return c and c.name or L.SND_none
end

-- The options' list: none, MageProcs's, the game's, the player's (each group under a title)
function S.Choices()
    local out = { { value = "none", text = L.SND_none } }
    local group
    for _, s in ipairs(ns.SOUNDS) do
        local g = s.file and "own" or s.kit and "game"
        if g and g ~= group then
            group = g
            out[#out + 1] = { title = true, text = g == "own" and L.SOUNDS_OWN or L.SOUNDS_GAME }
        end
        if g then out[#out + 1] = { value = s.key, text = L["SND_" .. s.key] } end
    end
    if #ns.db.customSounds > 0 then
        out[#out + 1] = { title = true, text = L.SOUNDS_YOURS }
        for _, c in ipairs(ns.db.customSounds) do out[#out + 1] = { value = "c" .. c.id, text = c.name } end
    end
    return out
end

----------------------------------------------------------------------
-- Playing
----------------------------------------------------------------------
local lastAt = -math.huge

-- Plays a sound. byHand: a Play button (no gap; says in the chat when a file can't be played).
-- Whether it played.
function S.Play(key, byHand)
    if not ns.db or key == nil or key == "none" then return false end
    local now = GetTime()
    if not byHand and now - lastAt < GAP then return false end
    local channel = ns.db.soundChannel
    local s, played = BY[key], false
    if s and s.kit then
        local id = (SOUNDKIT and SOUNDKIT[s.kit]) or s.id
        played = pcall(PlaySound, id, channel) and true or false
    else
        local path
        if s and s.file then
            path = OWN .. s.file .. ".ogg"
        else
            local c = Custom(key)
            path = c and S.Path(c.file)
        end
        if path then
            local ok, willPlay = pcall(PlaySoundFile, path, channel)
            played = ok and willPlay and true or false
            if not played then
                if byHand then U.Print(L.SOUND_MISSING:format(path))
                else U.Debug("snd" .. key, "sound %s can't be played (%s)", key, path) end
            end
        end
    end
    if played then lastAt = now end
    return played
end

----------------------------------------------------------------------
-- Played by the game itself
----------------------------------------------------------------------
local native = {}         -- proc key -> { sig = what was registered, handles = { auraSoundID } }
S.native = native
local nativeBroken        -- "noapi" / "refused": the game's sounds can't be used here
local nativePending = false
local nativeRefusedFor = {} -- proc key -> what the game refused to play for an effect on another unit
local ADDED = Enum and Enum.UnitAuraSoundTrigger and Enum.UnitAuraSoundTrigger.Added or 0

-- The file the game plays for a sound, or nil (none, or one of the game's own kits)
local function NativeFile(key)
    if key == nil or key == "none" then return nil end
    local s = BY[key]
    if s then return s.file and (OWN .. s.file .. ".ogg") or nil end
    local c = Custom(key)
    return c and S.Path(c.file) or nil
end

-- What the game is to play for a proc now: its file, or nil when MageProcs plays it
local function Wanted(p)
    local cfg = ns.Cfg(p.key)
    if not ((ns.isMage or p.custom) and ns.db.soundGame and cfg.enabled and p.aura) then return nil end
    if p.maxStacks and cfg.minStacks > 1 then return nil end
    return NativeFile(cfg.sound)
end

local function Unregister(key)
    local n = native[key]
    if not n then return end
    local remove = C_UnitAuras and C_UnitAuras.RemoveAuraSound
    for _, h in ipairs(n.handles) do if remove then pcall(remove, h) end end
    native[key] = nil
end

-- A buff of the player's own taken out: its sound taken back from the game
function S.Forget(key) Unregister(key) end

-- Every proc's sound handed to the game, or taken back, as the settings say (out of combat: after
-- the fight in it)
function S.SyncNative()
    if not ns.db then return end
    if U.InCombat() then nativePending = true return end
    nativePending = false
    local add = C_UnitAuras and C_UnitAuras.AddAuraSound
    if not (add and C_UnitAuras.RemoveAuraSound) then nativeBroken = "noapi" end
    for _, p in ipairs(ns.PROCS) do
        local file = not nativeBroken and Wanted(p) or nil
        local ids = file and ns.GameAura.Ids(p) or {}
        local sig = file and (file .. "|" .. ns.db.soundChannel .. "|" .. table.concat(ids, ","))
        if native[p.key] and native[p.key].sig ~= sig then Unregister(p.key) end
        local unit = ns.GameAura.UnitOf(p)
        if sig and not native[p.key] and #ids > 0 and not (unit ~= "player" and nativeRefusedFor[p.key] == sig) then
            local handles = {}
            for _, id in ipairs(ids) do
                local ok, h = pcall(add, ADDED, { unitToken = unit, spellID = id, soundFileName = file,
                    outputChannel = ns.db.soundChannel, throttleSeconds = GAP })
                if not ok or type(h) ~= "number" then
                    U.Debug("sndnative", "the game's aura sound: %s", tostring(h))
                    if unit ~= "player" then
                        -- An effect on another unit the game won't play a sound for: only that one
                        -- goes without (the player's own procs keep theirs)
                        local remove = C_UnitAuras.RemoveAuraSound
                        for _, done in ipairs(handles) do pcall(remove, done) end
                        handles, nativeRefusedFor[p.key] = nil, sig
                    else
                        nativeBroken = "refused"
                    end
                    break
                end
                handles[#handles + 1] = h
            end
            if handles then native[p.key] = { sig = sig, handles = handles } end
            if nativeBroken then break end
        end
    end
    if nativeBroken then
        for key in pairs(native) do Unregister(key) end
    end
end

-- Whether the game plays this proc's sound itself
function S.NativeFor(key) return native[key] ~= nil end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
U.FollowLocks(ev)
ev:SetScript("OnEvent", U.Safe("sounds", function() if nativePending then S.SyncNative() end end))

-- /mp status: which procs' sounds the game plays
function S.Status()
    if not ns.db.soundGame then return U.Print(L.SOUND_NATIVE_STATUS:format(L.SOUND_NATIVE_OFF)) end
    if nativeBroken then return U.Print(L.SOUND_NATIVE_STATUS:format(L["SOUND_NATIVE_" .. nativeBroken])) end
    local names
    for _, p in ipairs(ns.PROCS) do
        if native[p.key] then names = (names and names .. ", " or "") .. ns.Info(p.key).name end
    end
    U.Print(L.SOUND_NATIVE_STATUS:format(names or L.NONE))
end

-- An alert appeared (a proc, or its test preview). real: a proc, not a test: its sound may be
-- the game's to play
function S.ProcStarted(procKey, real)
    if real and native[procKey] then return end
    S.Play(ns.Cfg(procKey).sound)
end
