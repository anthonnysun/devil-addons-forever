-- MageProcs: the Mage effects it knows, as data.
-- Each entry says how to recognise one effect; Detect.lua and Engine.lua read these fields,
-- so a new proc is added here (plus its texts in Locale.lua) without touching the engine.
-- Mechanics and IDs: see docs/RESEARCH.md (datamined from Forever build 1.60.1.70338; IDs marked
-- "candidate" come from Wowhead Forever on 2026-10-16, for the 15 Oct 2026 beta build, and are
-- not confirmed in game).
--
--   key         unique id, also the settings key
--   spec        "arcane" | "fire" | "frost" (the talent tree)
--   kind        "proc" | "buff" (player-activated, no timer) | "tracker" (built by your own casts) |
--               "cooldown" (a spell's cooldown: ready, or the time until it is; settings cdShow,
--               combatOnly) | "debuff" (an effect on your target, drawn by the game: aura.unit)
--   nameSpells  spells whose localized name is the display name (first one the client knows)
--   iconSpells  the spell to press: its icon is shown (highest known rank)
--   procIcon    the proc's own icon (its talent), when it differs from the spell to press:
--               the player may show that one instead (Display tab, setting "icon")
--   detect      the in-combat path (Detect.lua):
--                 castRatio    target's cast time / a reference's drops (stacks from the drop);
--                              the target instant while a reference still has its cast time
--                              counts as the most stacks (an instant Pyroblast: "Hot Streak")
--                 zeroCast     every checked spell turns instant
--                 zeroCost     every checked damage spell turns free
--                 freeTarget   one spell turns free while the others still cost mana
--                 castStacks   counted from your own casts of the spells: each adds a stack; they
--                              end the duration after the last cast (or the first, as the buff
--                              read out of combat shows), or as soon as the Cooldown Manager
--                              says the buff is gone. With cost = { refs, step }: the stacks are
--                              read from the spell's own mana cost, which each stack raises by
--                              step (1 = +100 %), against reference spells the stacks don't touch
--                              (Detect.CostStacks); the casts only fill in while it can't tell
--                 ready        a cooldown (kind "cooldown"): the spell is known and off its
--                              cooldown (the game says so plainly, in combat too)
--               nil = no in-combat path besides the game's own spell alert
--               blindWith      another proc's key: while that proc is up this path can't tell
--                              (Missile Barrage under Clearcasting: every spell free). For a
--                              character with that proc's talent, the path alone is no full
--                              sight in combat: unless the Cooldown Manager tracks the proc, the
--                              game draws its whole alert (GameAura.lua)
--   aura        out-of-combat check: buff IDs, and spells whose name the buff carries.
--               exclude = the talent itself (a passive aura with the same name)
--               unit = "target": an effect on your target (kind "debuff"), which only the game
--               can show (in combat and out of it): MageProcs never reads it, the game draws the
--               whole alert from the real debuff (GameAura.lua)
--               game = { filter, maxDuration, noIds }: how the game's aura container looks for
--               it (GameAura.lua), when not by the IDs among the player's buffs ("HELPFUL"). An
--               effect on the player that is a debuff can't be matched by its ID there (Blizzard
--               allows that only for buffs on friendly units and debuffs on enemies): noIds, and
--               the filter and the longest duration narrow it down instead
--   countFrom   the fewest stacks the count is written from: 2 (the game's way, the default) or 1
--               (a tracker or a debuff whose first stack already counts)
--   talent      the talent's spell IDs (a character that has it gets the proc switched on once,
--               see value)
--   value       what the proc is worth at the beta's level 30: "main" | "optional" | "reminder"
--               (shown in the options). A proc with a talent and a value other than "reminder"
--               is switched on once per character when the client says it has the talent,
--               unless the player switched it on or off by hand, or the proc says noAutoEnable
--   probe       research only: the spells read silently in combat (with the talent), to find
--               out whether anything readable changes with the proc (/mp status shows the result)
--   alertIds    more spell IDs that mean this effect when the game's spell alert carries them
--               (not for the buff check: a talent's passive aura has the same name)
--   cdm         also read from the game's Cooldown Manager, whose Tracked Buffs see the buff in
--               combat. Forever's client data (CooldownSetSpell, build 70450) lists every proc
--               here by its talent with the buff linked to it, which confirms the buff IDs
--   glow        action spells whose game proc glow means this effect
--   consumers   casts that use the effect up (a later reading tells a fresh proc)
--   keptWith    another proc's key: a consumer cast while that proc is up doesn't use this one
--   duration    documented duration in seconds, the estimated timer until the real duration
--               was read from the aura out of combat (nil = no timer until then). It also caps an
--               answer the in-combat path keeps while it can't tell ("hold")
--   maxStacks   stacking procs only
--   gameStacks  the most stacks of a buff MageProcs can't count in combat (a stacking proc
--               without maxStacks). The game itself writes the real count of every stacking proc,
--               from 2 up, and the real time left of every proc (GameAura.lua)
--   defaultOn   enabled on a fresh install
--   styleFallback  the style shown when the default one (the game's art) isn't in the client
local _, ns = ...

local S = {
    FIREBALL         = { 133, 143, 145, 3140, 8400, 8401, 8402, 10148, 10149, 10150, 10151, 25306 },
    FROSTBOLT        = { 116, 205, 837, 7322, 8406, 8407, 8408, 10179, 10180, 10181, 25304 },
    PYROBLAST        = { 11366, 12505, 12522, 12523, 12524, 12525, 12526, 18809 },
    ARCANE_MISSILES  = { 5143, 5144, 5145, 8416, 8417, 10211, 10212, 25345 },
    ARCANE_EXPLOSION = { 1449, 8437, 8438, 8439, 10201, 10202 },
    FIRE_BLAST       = { 2136, 2137, 2138, 8412, 8413, 10197, 10199 },
    SCORCH           = { 2948, 8444, 8445, 8446, 10205, 10206, 10207 },
    POLYMORPH        = { 118, 12824, 12825, 12826 },
    -- Arcane Blast's five ranks in Forever's client data (build 1.60.1.71037, SpellLevels): learned at
    -- levels 20, 30, 40, 50 and 60. Up to 1.15.1 only the first was here, so from level 30 on no
    -- cast was counted (reported on 1.15.0/1.15.1: "doesn't go past 1 stack"; Arcane Blast Bar's
    -- combat logs list the same five)
    ARCANE_BLAST     = { 400574, 1239696, 1239697, 1239699, 1239700 },
    ICE_LANCE        = { 400640, 1312002 },   -- Season of Discovery ID first: Forever's own wins when both are known
    CONE_OF_COLD     = { 120, 8492, 10159, 10160, 10161 },
    FROST_NOVA       = { 122, 865, 6131, 10230 },
    BLIZZARD         = { 10, 6141, 8427, 10185, 10186, 10187 },
    FLAMESTRIKE      = { 2120, 2121, 8422, 8423, 10215, 10216 },
    -- New on the 15 Oct 2026 beta build (candidate IDs, Wowhead Forever 2026-10-16). Frost Blast:
    -- base spell from level 24, 1.5 s cast, counts as Frostbolt for talents (no other rank found
    -- next to these). Arcane Wrath: the 16-point Arcane milestone, 3.5 s cast, 6 s cooldown.
    PRESENCE_OF_MIND = { 12043 },
    ARCANE_POWER     = { 12042 },
    COUNTERSPELL     = { 2139 },
    FROST_BLAST      = { 1326053, 1326054, 1326055 },
    ARCANE_WRATH     = { 1326079, 1326080, 1326081, 1326082 },
}
ns.SPELLS = S

-- Damage spells: what Clearcasting makes free, and what uses it up
local DAMAGE = { S.FIREBALL, S.FROSTBOLT, S.FIRE_BLAST, S.ARCANE_EXPLOSION, S.SCORCH, S.PYROBLAST,
    S.ARCANE_MISSILES, S.ARCANE_BLAST, S.ICE_LANCE, S.CONE_OF_COLD, S.FROST_NOVA, S.BLIZZARD, S.FLAMESTRIKE,
    S.FROST_BLAST, S.ARCANE_WRATH }
-- Anything with a cast time: what Presence of Mind makes instant, and what uses it up
local CAST_TIME = { S.FIREBALL, S.FROSTBOLT, S.PYROBLAST, S.POLYMORPH, S.SCORCH, S.ARCANE_BLAST, S.FLAMESTRIKE,
    S.FROST_BLAST, S.ARCANE_WRATH }

ns.PROCS = {
    {
        key = "heatingUp", spec = "fire", kind = "proc",
        nameSpells = { 400624 }, iconSpells = S.PYROBLAST, procIcon = { 400624 },
        fallbackIcon = "Interface\\Icons\\Spell_Fire_Fireball02",
        -- Frost Blast is no reference: it shares Frostbolt's talents, so it would say nothing
        -- Frostbolt doesn't, and it isn't known before level 24
        detect = { type = "castRatio", target = S.PYROBLAST, refs = { S.FIREBALL, S.FROSTBOLT },
                   threshold = 0.9, step = 0.25 },
        -- 400625: the buff (client data: 25% faster Pyroblast, 3 stacks, 20 s). 48108: the "Hot
        -- Streak" buff (instant Pyroblast) in other versions, looked up by name only, so a passive
        -- aura of that name can never count
        aura = { ids = { 400625, 48107 }, nameSpells = { 400624, 48108 }, exclude = { 400624 } },
        glow = S.PYROBLAST,
        cdm = true,
        consumers = { S.PYROBLAST },
        -- 15 Oct 2026 build: a Pyroblast cast with Presence of Mind up no longer uses Heating Up
        keptWith = "presenceOfMind",
        talent = { 400624 }, value = "main",
        duration = 20, maxStacks = 3,
        defaultOn = true,
        defaults = { style = "flames", color = "fire", x = 0, y = 190 },
    },
    {
        key = "clearcasting", spec = "arcane", kind = "proc",
        nameSpells = { 12536 }, iconSpells = { 12536 },
        fallbackIcon = "Interface\\Icons\\Spell_Shadow_ManaBurn",
        detect = { type = "zeroCost", spells = { S.FIREBALL, S.FROSTBOLT, S.FIRE_BLAST, S.ARCANE_EXPLOSION, S.SCORCH },
                   need = 2, check = 3 },
        aura = { ids = { 12536 }, nameSpells = { 12536 }, exclude = { 11213, 12574, 12575, 12576, 12577 } },
        cdm = true,
        consumers = DAMAGE,
        talent = { 11213, 12574, 12575, 12576, 12577 }, value = "optional",
        duration = 15,   -- Wowhead Forever, buff 12536 (2026-10-16)
        defaultOn = false,
        defaults = { style = "runes", color = "arcane", x = -210, y = 110 },
    },
    {
        key = "missileBarrage", spec = "arcane", kind = "proc",
        nameSpells = { 400588 }, iconSpells = S.ARCANE_MISSILES, procIcon = { 400588 },
        fallbackIcon = "Interface\\Icons\\Spell_Nature_StarFall",
        -- With Clearcasting up every spell is free: this path can't tell then (reported on
        -- CurseForge, 1.8.0: both up together, only the game's time showed, no alert)
        detect = { type = "freeTarget", target = S.ARCANE_MISSILES,
                   refs = { S.FIREBALL, S.FROSTBOLT, S.FIRE_BLAST, S.ARCANE_EXPLOSION },
                   blindWith = "clearcasting" },
        -- 15 Oct 2026 build: a row-1, 2-point talent any tree can take (no longer the 16-point
        -- milestone). 400589: the buff (client data: Arcane Missiles 50% shorter, a missile every
        -- 0.5 s, no mana cost; 15 s). 1326083 carries the same numbers with no effect of its own
        aura = { ids = { 400589, 1326083, 44401 }, nameSpells = { 400588 }, exclude = { 400588 } },
        glow = S.ARCANE_MISSILES,
        cdm = true,
        -- Arcane Missiles uses it when cast. Its own hits may bring it back (10 % each, datamined;
        -- not seen yet on the beta): still up after the cast reads as a new proc, as for any proc
        consumers = { S.ARCANE_MISSILES },
        talent = { 400588, 1326083 }, value = "main",
        duration = 15,   -- Wowhead Forever, buffs 400589 / 1326083 (2026-10-16)
        defaultOn = false,
        defaults = { style = "arcs", color = "arcaneBlue", x = 210, y = 110 },
    },
    {
        key = "presenceOfMind", spec = "arcane", kind = "buff",
        nameSpells = { 12043 }, iconSpells = { 12043 },
        fallbackIcon = "Interface\\Icons\\Spell_Nature_EnchantArmor",
        detect = { type = "zeroCast", spells = { S.FROSTBOLT, S.FIREBALL, S.POLYMORPH, S.PYROBLAST },
                   need = 1, check = 3 },
        aura = { ids = { 12043 }, noDuration = true },
        cdm = true,           -- listed there, but hidden by default: the player has to add it
        consumers = CAST_TIME,
        talent = { 12043 }, value = "reminder",
        defaultOn = false,
        defaults = { style = "iconGlow", color = "gold", x = 0, y = 300 },
    },
    {
        key = "fingersOfFrost", spec = "frost", kind = "proc",
        nameSpells = { 400647 }, iconSpells = S.ICE_LANCE, procIcon = { 400647 },
        fallbackIcon = "Interface\\Icons\\Spell_Frost_FrostBlast",
        -- 400670: the buff (client data: 2 stacks, 15 s). 44544 and 74396: other versions' IDs,
        -- not in Forever's data. Its game alert may carry the buff or the talent, so the talent
        -- counts for the alert only
        aura = { ids = { 400670, 44544, 74396 }, nameSpells = { 400647 }, exclude = { 400647 } },
        alertIds = { 400647 },
        glow = S.ICE_LANCE,
        -- Ice Lance also glows on a frozen target (Frostbite, Frost Nova): its glow alone never
        -- shows this alert (reported on 1.12.0: "it shows when the target gets Frostbite")
        glowShared = true,
        cdm = true,
        consumers = DAMAGE,
        talent = { 400647 }, value = "main",
        probe = S.ICE_LANCE,
        duration = 15,
        -- Rank 2: the next 2 spells. The game writes the "x2" (GameAura.lua)
        gameStacks = 2,
        defaultOn = false,
        -- The game's own Fingers of Frost art; Frost where the client doesn't have the file
        defaults = { style = "blz449489", color = "frost", x = 0, y = 190 },
        styleFallback = "frost",
    },
    {
        -- 15 Oct 2026 build: each Arcane Blast gives 15 % of Intellect as spell damage, up to 4
        -- times (the patch notes: for 15 s from the first one; players saw it outlast that, and
        -- the buff lasts 18 s in game, seen by the author after 1.9.0).
        -- Self-built, so it is counted from your own casts, corrected by the buff out of combat and
        -- ended by the Cooldown Manager in combat (Detect.SyncStacks, Engine.lua).
        -- Off unless switched on by hand (its talent never switches it on).
        key = "arcaneBlast", spec = "arcane", kind = "tracker",
        nameSpells = S.ARCANE_BLAST, iconSpells = S.ARCANE_BLAST,
        fallbackIcon = "Interface\\Icons\\Spell_Arcane_Blast",
        -- 1.11.0 (players: "the stack count is not displayed in combat"): Forever's client data
        -- (build 1.60.1.70938) has the debuff raise Arcane Blast's own mana cost by 100 % per stack
        -- (SpellEffect 400573: SPELLMOD_COST, Arcane Blast's class mask; it was 175 % on 70450),
        -- and that cost is readable in combat: the stacks are read from it. Arcane Explosion and
        -- the other references aren't touched by the stacks (only effects on every spell, such as
        -- Arcane Power, which the references cancel). Arcane Missiles is no reference: Missile
        -- Barrage makes it free
        -- 1.15.0 (a player on 1.14.0: "the cooldown is incorrectly resetting after each addition
        -- to the stack ... it starts at 18 seconds as soon as the initial arcane blast is cast and
        -- it dies on schedule no matter if additional casts occur"; its tooltip says so too): its
        -- time runs from the first cast until the debuff, read out of combat, shows otherwise.
        -- The 1.9.0 "players saw it outlast 15 s" was its 18 s, not a renewal
        -- 1.16.0 (players on 1.15.x: "the timer resets to 15 s if you delay a second stack", "stuck
        -- on 1"): measured by Arcane Blast Bar over 244 casts in combat logs, the debuff lasts 18 s
        -- from the FIRST stack, and on the 3rd and 4th stack the game re-stamps its duration as the
        -- time left (its end doesn't move). Read as a renewal, that taught MageProcs a short
        -- duration and "from the last cast", both kept for the build. fixed: always 18 s from the
        -- first cast; the debuff's end puts the start right, its duration is never learned
        detect = { type = "castStacks", spells = S.ARCANE_BLAST, from = "first", fixed = true,
                   cost = { refs = { S.ARCANE_EXPLOSION, S.FIREBALL, S.FROSTBOLT, S.FIRE_BLAST, S.SCORCH }, step = 1 } },
        -- 400573: its debuff (client data: a debuff, 12 % of Intellect as spell damage and +100 %
        -- Arcane Blast mana cost per stack, 4 stacks, 18 s). The game draws its real time and
        -- stacks: a debuff on the player can't be matched by its ID, so the game's container looks
        -- for the debuffs the player put on themselves (a Mage has no other) that last 30 s at
        -- most
        -- 1.13.0 (players on 1.12.0: the stacks still didn't show): MageProcs's own count comes first, read
        -- from your casts (as Arcane Blast Counter Fix and Forever Arcane Blast Tracker do), the
        -- mana cost or the debuff; the game's frames only stand in when it knows nothing (yield)
        aura = { ids = { 400573 }, nameSpells = S.ARCANE_BLAST, harmful = true,
                 game = { filter = "HARMFUL|PLAYER", maxDuration = 30, noIds = true, yield = true } },
        -- Seen only by the Cooldown Manager (no stacks, no time): no time is made up for it
        noEstimate = true,
        cdm = true,
        talent = { 400574 }, value = "optional", noAutoEnable = true,
        duration = 18, maxStacks = 4, countFrom = 1,
        defaultOn = false,
        defaults = { style = "orbit", color = "arcane", x = -210, y = 260 },
    },
    {
        -- Asked for on CurseForge (1.11.0): "a tracker for Improved Scorch's Fire Vulnerability
        -- debuff ... stacks (1-5) on my target, remaining duration, a warning when it is about to
        -- expire". Forever's client data (build 70938): Improved Scorch 11095 puts Fire
        -- Vulnerability 22959 on the target, +3 % Fire damage from the caster per stack, 5 stacks,
        -- 30 s. An effect on another unit is secret in combat, so MageProcs never reads it: the
        -- game's aura container on your target draws the whole alert from the real debuff, its
        -- stacks from 1 and its time left, red for its last seconds (Display tab). Off unless
        -- switched on by hand.
        key = "fireVulnerability", spec = "fire", kind = "debuff",
        nameSpells = { 22959 }, iconSpells = { 22959 }, procIcon = { 11095 },
        fallbackIcon = "Interface\\Icons\\Spell_Fire_SoulBurn",
        aura = { ids = { 22959 }, unit = "target", game = { filter = "HARMFUL|PLAYER" } },
        talent = { 11095, 12872, 12873 }, value = "optional", noAutoEnable = true,
        duration = 30, maxStacks = 5, countFrom = 1,
        defaultOn = false,
        defaults = { style = "iconGlow", color = "ember", x = 210, y = 260, scale = 0.7, warnAt = 5 },
    },
    {
        -- Asked for on CurseForge (1.12.0): "adding a Winter's Chill tracker would also be
        -- amazing". Forever's client data (build 1.60.1.70938): the talent 11180 (ranks 28592-28595
        -- in its Talent row) puts Winter's Chill 12579 on the target, 5 stacks, 15 s; an Ice Lance
        -- that Fingers of Frost empowers applies it too. Like Fire Vulnerability: an effect on
        -- another unit, so the game's aura container on your target draws the whole alert from the
        -- real debuff, its stacks from 1 and its time left. Off unless switched on by hand.
        key = "wintersChill", spec = "frost", kind = "debuff",
        nameSpells = { 12579 }, iconSpells = { 12579 }, procIcon = { 11180 },
        fallbackIcon = "Interface\\Icons\\Spell_Frost_ChillingBlast",
        aura = { ids = { 12579 }, unit = "target", game = { filter = "HARMFUL|PLAYER" } },
        talent = { 11180, 28592, 28593, 28594, 28595 }, value = "optional", noAutoEnable = true,
        duration = 15, maxStacks = 5, countFrom = 1,
        defaultOn = false,
        defaults = { style = "iconGlow", color = "frost", x = 210, y = 330, scale = 0.7, warnAt = 4 },
    },
    -- Cooldowns (asked for on CurseForge, 1.8.0: "Presence of Mind, Arcane Power and Counterspell
    -- cooldowns ... in the same style as the procs"). An alert like a proc's, from the spell's own
    -- cooldown as the game tells it, in combat too (whether a spell is on its cooldown is never
    -- hidden from addons; how long it has left is, in combat, so the game's own Cooldown widget
    -- counts it then, Alerts.lua). Shown when the spell is ready, or while it is on its cooldown;
    -- in combat only by default. Off until switched on; never by the talents.
    {
        key = "cdPresenceOfMind", spec = "arcane", kind = "cooldown",
        nameSpells = S.PRESENCE_OF_MIND, iconSpells = S.PRESENCE_OF_MIND,
        fallbackIcon = "Interface\\Icons\\Spell_Nature_EnchantArmor",
        detect = { type = "ready", spells = S.PRESENCE_OF_MIND },
        value = "cooldown",
        defaultOn = false,
        defaults = { style = "iconGlow", color = "gold", x = -110, y = -90, scale = 0.6 },
    },
    {
        key = "cdArcanePower", spec = "arcane", kind = "cooldown",
        nameSpells = S.ARCANE_POWER, iconSpells = S.ARCANE_POWER,
        fallbackIcon = "Interface\\Icons\\Spell_Nature_Lightning",
        detect = { type = "ready", spells = S.ARCANE_POWER },
        value = "cooldown",
        defaultOn = false,
        defaults = { style = "iconGlow", color = "arcane", x = 0, y = -90, scale = 0.6 },
    },
    {
        key = "cdCounterspell", spec = "arcane", kind = "cooldown",
        nameSpells = S.COUNTERSPELL, iconSpells = S.COUNTERSPELL,
        fallbackIcon = "Interface\\Icons\\Spell_Frost_IceShock",
        detect = { type = "ready", spells = S.COUNTERSPELL },
        value = "cooldown",
        defaultOn = false,
        defaults = { style = "iconGlow", color = "arcaneBlue", x = 110, y = -90, scale = 0.6 },
    },
}

ns.PROC_BY = {}
ns.SPECS = { "arcane", "fire", "frost" }
local function Index(p)
    ns.PROC_BY[p.key] = p
    -- Look-up sets built once: an event's spell ID is checked with one table read
    if p.detect and p.detect.type == "castStacks" then
        p.castSet = {}
        for _, id in ipairs(p.detect.spells) do p.castSet[id] = true end
        -- A rank the list lacks (a later game build) still counts: the cast's spell carries the
        -- same name as the first one in the list (Engine.lua, looked up once per spell ID)
        p.castName = p.detect.spells[1]
    end
    if p.consumers then
        p.consumerSet = {}
        for _, list in ipairs(p.consumers) do
            for _, id in ipairs(list) do p.consumerSet[id] = true end
        end
    end
    if p.alertIds then
        p.alertSet = {}
        for _, id in ipairs(p.alertIds) do p.alertSet[id] = true end
    end
    if p.glow then
        p.glowSet = {}
        for _, id in ipairs(p.glow) do p.glowSet[id] = true end
    end
    if p.aura then
        p.aura.idSet, p.aura.excludeSet = {}, {}
        for _, id in ipairs(p.aura.ids or {}) do p.aura.idSet[id] = true end
        for _, id in ipairs(p.aura.exclude or {}) do p.aura.excludeSet[id] = true end
    end
end
for i, p in ipairs(ns.PROCS) do
    p.order = i
    Index(p)
end

----------------------------------------------------------------------
-- The player's own buffs (1.10.0, asked for on CurseForge: "I would love to see the Revelation
-- weapon enchant buff or ... add custom buff/spell"). Each one is a proc like the others, with
-- the same pages and looks, recognised by its buff alone: by its spell ID, or by its name. Out of
-- combat MageProcs reads the buff (its real time and stacks); in combat the game hides the
-- player's buffs, so the game itself draws the whole alert from the real buff (GameAura.lua,
-- "full"); a buff known only by its name has its ID learned out of combat first. Nothing is
-- estimated: with no buff read yet there is no timer, and with no ID known nothing shows in
-- combat. The list is the account's (db.customs, Database.lua); each one's settings live in the
-- profiles under its key, "custom" and a number never reused.
----------------------------------------------------------------------
ns.CUSTOM_MAX = 10
ns.CUSTOM_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

-- Buffs the game gives under several spell IDs, from Forever's client data (build 1.60.1.71037).
-- Reported on 1.13.0: "Revelation buff isn't showing even after adding it under the custom
-- spells". The weapon enchant Revelation (8217) puts a passive on you (1248806, the ID its
-- tooltip shows; "Enchant Weapon - Revelation" is 1248805) that gives the buff itself, "Critical
-- Strike chance of your next non-periodic spell", under seven IDs. Added by any of these IDs or by
-- the buff's name, the player's own buff looks for all seven: in combat the game matches the
-- buff by its ID, and one used up by the next spell is hardly ever seen out of combat for
-- MageProcs to learn it.
ns.BUFF_FAMILIES = {
    { buffs = { 1248808, 1323377, 1323392, 1323400, 1323410, 1323418, 1323419 }, also = { 1248805, 1248806 } },
}

-- The buff IDs a player's own buff stands for: its family's, else its own ID (nil: by name only)
local function CustomIds(c)
    for _, fam in ipairs(ns.BUFF_FAMILIES) do
        local hit = false
        if c.id then
            for _, id in ipairs(fam.buffs) do if id == c.id then hit = true end end
            for _, id in ipairs(fam.also) do if id == c.id then hit = true end end
        elseif c.name then
            hit = c.name == ns.U.SpellName(fam.buffs[1])
        end
        if hit then
            local ids = {}
            for i, id in ipairs(fam.buffs) do ids[i] = id end
            return ids
        end
    end
    return c.id and { c.id } or nil
end
ns.CustomIds = CustomIds

-- c: { n = number, id = spell ID or nil, name = buff name or nil }
local function MakeCustom(c)
    local key = "custom" .. c.n
    local known = CustomIds(c)
    local ids = known or {}
    return {
        key = key, spec = "custom", kind = "proc", custom = true, customName = c.name, customId = c.id,
        nameSpells = ids, iconSpells = ids,
        fallbackIcon = ns.CUSTOM_ICON,
        aura = { ids = ids, nameSpells = known and ids or nil, names = (not known and c.name) and { c.name } or nil },
        value = "custom",
        defaultOn = true,
        -- Stacks the game counts (it writes them from 2 up, GameAura.lua): a buff may stack
        gameStacks = 10,
        defaults = { style = "iconGlow", color = "gold", x = 0, y = 240 },
    }
end

-- Adds one to the procs (at load, or from the options)
function ns.RegisterCustom(c)
    local p = MakeCustom(c)
    if ns.PROC_BY[p.key] then return ns.PROC_BY[p.key] end
    ns.PROCS[#ns.PROCS + 1] = p
    p.order = #ns.PROCS
    Index(p)
    return p
end

-- Takes one out of the procs
function ns.UnregisterCustom(key)
    local p = ns.PROC_BY[key]
    if not (p and p.custom) then return end
    ns.PROC_BY[key] = nil
    ns.INFO[key] = nil
    for i = #ns.PROCS, 1, -1 do
        if ns.PROCS[i] == p then table.remove(ns.PROCS, i) end
    end
    for i, q in ipairs(ns.PROCS) do q.order = i end
end

-- The player's own buffs, in the order they were added
function ns.Customs()
    local list = {}
    for _, p in ipairs(ns.PROCS) do if p.custom then list[#list + 1] = p end end
    return list
end

-- Whether the player can choose between the spell's icon and the proc's own (they differ)
function ns.HasProcIcon(key)
    local p, i = ns.PROC_BY[key], ns.Info(key)
    return p ~= nil and p.procIcon ~= nil and i.procIcon ~= nil and i.procIcon ~= i.spellIcon
end

-- Themes: one click sets a style and a color that belong together
ns.THEMES = {
    { key = "arcane", style = "sigil", color = "arcane" },
    { key = "fire", style = "flames", color = "fire" },
    { key = "frost", style = "frost", color = "frost" },
}

-- What the alerts show for a proc: icon, name and a short line. Names come from the game,
-- in the player's language, once the client has the spell data.
local L = ns.L
ns.INFO = {}
function ns.Info(key)
    local i = ns.INFO[key]
    if not i then
        local p = ns.PROC_BY[key]
        i = { key = key, icon = p.fallbackIcon, name = p.customName or L["P_" .. key] or key, label = L["LBL_" .. key] or "",
              maxStacks = p.maxStacks }
        ns.INFO[key] = i
    end
    return i
end

-- Fills names and icons from the client. Returns true when something changed.
function ns.UpdateInfo()
    local U, changed = ns.U, false
    for _, p in ipairs(ns.PROCS) do
        local i = ns.Info(p.key)
        for _, id in ipairs(p.nameSpells) do
            local n = U.SpellName(id)
            if n then
                if n ~= i.name then i.name, changed = n, true end
                break
            else
                U.RequestSpell(id)
            end
        end
        -- The spell to press, or the proc's own icon when the player chose it (and the client has it).
        -- A buff of the player's own known by its name: the icon of the ID learned for it, OR live lookup by spell name!
        local iconId = (#p.iconSpells > 0) and (U.Resolve(p.iconSpells) or p.iconSpells[#p.iconSpells]) or nil
        if not iconId and p.custom and ns.db and type(ns.db.stackIds[p.key]) == "table" then iconId = ns.db.stackIds[p.key][1] end
        local spellIcon = U.SpellIcon(iconId)
        if not spellIcon and p.custom and p.customName then
            if C_Spell and C_Spell.GetSpellInfo then
                local ok, info = pcall(C_Spell.GetSpellInfo, p.customName)
                if ok and info then
                    if info.iconID then spellIcon = info.iconID end
                    if info.spellID and ns.db and type(ns.db.stackIds) == "table" and not ns.db.stackIds[p.key] then
                        ns.db.stackIds[p.key] = { info.spellID }
                    end
                end
            elseif C_Spell and C_Spell.GetSpellTexture then
                local ok, tex = pcall(C_Spell.GetSpellTexture, p.customName)
                if ok and tex then spellIcon = tex end
            elseif GetSpellInfo then
                local _, _, tex = GetSpellInfo(p.customName)
                if tex then spellIcon = tex end
            end
        end
        local procIcon = p.procIcon and U.SpellIcon(p.procIcon[1])
        if p.procIcon and not procIcon then U.RequestSpell(p.procIcon[1]) end
        i.spellIcon, i.procIcon = spellIcon or i.spellIcon, procIcon or i.procIcon
        local icon = spellIcon
        if procIcon and ns.profile and ns.Cfg(p.key).icon == "proc" then icon = procIcon end
        if icon and icon ~= i.icon then i.icon, changed = icon, true end
        -- A cooldown's short line says what its alert means: ready, or on its cooldown
        if p.kind == "cooldown" and ns.profile then
            local label = (ns.Cfg(p.key).cdShow == "cooldown") and L.CD_LABEL_ON or L.CD_LABEL_READY
            if label ~= i.label then i.label, changed = label, true end
        end
        -- A buff of the player's own shown while it is missing says so (1.13.0)
        if p.custom and ns.profile then
            local label = (ns.Cfg(p.key).buffShow == "missing") and L.LBL_custom_missing or L.LBL_custom
            if label ~= i.label then i.label, changed = label, true end
        end
    end
    -- Names the out-of-combat aura check looks for (localized)
    for _, p in ipairs(ns.PROCS) do
        local a = p.aura
        if a and a.nameSpells then
            a.names = a.names or {}
            for n, id in ipairs(a.nameSpells) do a.names[n] = U.SpellName(id) or a.names[n] end
        end
    end
    return changed
end
