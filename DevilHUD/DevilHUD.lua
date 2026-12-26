-- DevilHUD 2.0.2 (2026-09-28). One display that follows your form.
-- (c) 2026 LimJahey1337, all rights reserved (see NOTICE.txt).
-- NOTICE.txt credits all Blizzard art; the Clearcasting images are the game's own, drawn by file number.
--
--   Cat Form        energy bar and combo points; Rip, Rake and Faerie Fire on the target;
--                   Tiger's Fury or Shifting Power, and Clearcasting on you;
--                   Dash and Feral Charge cooldowns. Shifting Power turns blue when your
--                   mana can't pay for it.
--   Bear Form       rage bar; Enrage and Frenzied Regeneration on you; Primal Bite;
--                   Lacerate, Demoralizing Roar and Faerie Fire on the target;
--                   Bash, Growl, Feral Charge and Challenging Roar.
--   Resto           no form and a healing talent known (Swiftmend, Wild Growth): mana
--                   bar; Rejuvenation and Regrowth on
--                   the target; Wild Growth, Swiftmend, Nature's Swiftness and Innervate cooldowns.
--   Balance         Moonkin Form, or caster form with /devilhud balance on: mana bar;
--                   Moonfire, Insect Swarm, Faerie Fire and Entangling Roots on the target;
--                   Clearcasting and Eclipse charges; Hurricane, Innervate, Barkskin.
--   Leveling        no form otherwise (the caster pack, Balance and Resto both until a
--                   Moonkin mode exists): mana bar; Moonfire, Faerie Fire, Entangling Roots,
--                   Rejuvenation and Regrowth on the target; Clearcasting.
--
--   Every form      a buff row: Mark of the Wild, Thorns and Nature's Grasp. A buff that is
--                   up shows its time left; one that is missing glows red. Omen of
--                   Clarity's 10 s internal cooldown sits at its end.
--                   A mana bar under the form's own bar while shapeshifted, with the
--                   five-second rule and the regen tick drawn as a spark on it.
--                   Clearcasting brackets beside your character, as retail draws them:
--                   orange-red vines in cat and bear, green vines otherwise. The Plain
--                   theme shows a Clearcasting icon instead.
--
-- Your auras in combat (2.2.0): Forever hides them from addons, so Blizzard draws them. Each
-- buff, debuff and heal over time the HUD tracks has a mirror from Blizzard's AuraContainer
-- laid over its icon, showing the real aura with its real timer while it is there (see
-- "Mirrors" below). Out of combat the HUD reads the aura itself, as before. Where the client
-- has no AuraContainer, or with /devilhud mirrors off, a debuff in combat runs a timer started
-- by your own landed cast (see "Cast timers") and a buff runs on what was last seen.
--
-- Dash and Nature's Grasp are "active or cooldown" slots: while the buff is on you the
-- slot glows green and counts down what is left of it; afterwards it shows the cooldown.
--
-- Spells are looked up by name, so ranks and revised IDs do not matter, and a slot whose
-- spell this client does not know is simply not drawn. Values that the client keeps
-- secret (Midnight rules) are handed to Blizzard widgets untouched and never compared.
--
--   /devilhud               the menu (open / close)
--   /devilhud status        status in chat
--   /devilhud unlock|lock   drag it into place, then lock
--   /devilhud scale 1.2     size
--   /devilhud resto auto|on|off   (healer kept as the old name; 2.4.0, his: "they are called resto")
--   /devilhud balance auto|on|off   auto: Balance in Moonkin Form, and out of form with a point in
--                                   Eclipse; on: in caster form always; off: never
--   /devilhud overlay on|off   track Clearcasting procs: the brackets (or Plain's icon) and
--                              the Omen of Clarity icon
--   /devilhud theme wildshape|radiant|plain|smooth   the look: living trim that follows the form
--                           round Blizzard's bars (the default), bare bones, or a smoother finish
--   /devilhud gap 10        space between the icons, 2 to 16
--   /devilhud mirrors on|off   real auras in combat through Blizzard's mirrors (on), or the
--                           old cast timers and remembered buffs alone (off)
--   /devilhud showall       every icon of every form on screen, whether you know the spell
--                           or not, until /devilhud showall again (or a reload). Real
--                           tracking keeps running; a spell you lack just never changes.
--   /devilhud test          a pretend 15-second Clearcasting proc (shift forms to see it
--                           swap), a pretend Innervate on "Test Player", and in cat a
--                           pretend combo build, one point every 2 s, held at five; and
--                           (2.2.1) every slot of the display in use lit, as if each
--                           spell were running, for a showcase screenshot
--   /devilhud debug        the add-on's vitals in a copy box, for a bug report (DevilHUD_Debug.lua;
--                           /dhuddebug runs it even when this file failed to load)
--   /devilhud edit         edit mode straight away (again, or Done, closes it); not in combat
--   /devilhud always on|off   on: the HUD always shows; off: only in combat
--   /devilhud idlefade on|off|auto   fade the HUD when idle; auto (default): on while QuietHUD is on,
--                           using QuietHUD's opacity and timing (2.4.5)
--   /devilhud nametags on|off   the names under the icons
--   /devilhud namesize 7-10  the names' size in px (default 7)
--   /devilhud vertical 0-100  the space between the bars and rows in % (default 100; names hide where it runs out)
--   /devilhud compact on|off  Compact: names off, the rows drawn in for the theme (the menu's box)
--   /devilhud health on|off  the health bar on top of the bars (default on)
--   /devilhud pips on|off    the floating combo points over the mob (default on); the combo row in the bars is
--                           hidden per form in edit mode (Hide combo, beside the Bars box)
--   /devilhud hide|show
--   /devilhud reset         back to defaults

local ADDON = ...
local VERSION = "2.6.0"
local _, CLASS = UnitClass("player")
if CLASS ~= "DRUID" then return end

local defaults = { x = 0, y = -140, scale = 1.3, locked = true, healer = "auto", balance = "auto", shown = true, overlay = true, theme = "radiant", gap = 6, mirrors = true, showAlways = true, nametags = true, nameSize = 7, opacity = 1, pips = true }   -- scale 1.3 since 2.4.1, his call (2026-10-10); radiant is the default since 2.4.0, his call: the default matches the page's hero shot (wildshape from 2.1.0, smooth from 1.8.0)
local db

local menuQuiet = false   -- the menu runs slash commands without chat replies
local function say(msg) if menuQuiet then return end DEFAULT_CHAT_FRAME:AddMessage("|cffff7d0aDevilHUD:|r " .. msg) end

local secret = issecretvalue or function() return false end
-- The secret test must come first: comparing a secret value with anything, nil included,
-- is itself the error.
local function plain(v) if secret(v) or v == nil then return nil end return v end

local MANA = (Enum and Enum.PowerType and Enum.PowerType.Mana) or 0
local MEDIA = "Interface\\AddOns\\" .. (ADDON or "DevilHUD") .. "\\media\\"

---------------------------------------------------------------------------------------------
-- Spell knowledge, by name.
---------------------------------------------------------------------------------------------
---------------------------------------------------------------------------------------------
-- Every game language (2026-11-09). The HUD names spells in English, but a German (or any other) client's
-- spellbook, auras and spell functions use its own language, so nothing matched: a deDE player had 39 spells known
-- and no icons. LOC.ID holds one Forever spell ID per English name, baked from Forever's own spell table by
-- ClassHUD\dev\gen_spell_ids.py, and the client names each ID in its own language. Names coming in from the game
-- (spellbook, auras, casts) become English; names going out (cooldowns, costs, icons) become the client's.
-- An English client skips it all.
---------------------------------------------------------------------------------------------
local LOC = { toEN = {}, toLoc = {} }
-- 2.5.2: Berserk taken out of this table by hand (gone from Forever at launch); the rest is as generated, since a fresh
-- run would also add the racials' names, which reach the game by their own IDs (hud.RACIALS) and are tested that way.
-- @@SPELLIDS-BEGIN (generated by ClassHUD\dev\gen_spell_ids.py from Forever's SpellName, 1.60.1.70450; do not edit by hand)
LOC.ID = {
  ["Barkskin"] = 22812, ["Bash"] = 5211, ["Bear Form"] = 5487, ["Bite"] = 17253,
  ["Cat Form"] = 768, ["Challenging Roar"] = 5209, ["Charge"] = 100, ["Claw"] = 1082, ["Clearcasting"] = 16870,
  ["Dash"] = 1850, ["Demoralizing Roar"] = 99, ["Dire Bear Form"] = 9634, ["Eclipse"] = 408248, ["Enrage"] = 5229,
  ["Entangling Roots"] = 339, ["Faerie Fire"] = 770, ["Feral Charge"] = 19675, ["Feral Charge (Bear)"] = 16979,
  ["Feral Charge (Cat)"] = 414924, ["Ferocious Bite"] = 22568, ["Frenzied Regeneration"] = 22842,
  ["Gift of the Wild"] = 21849, ["Growl"] = 6795, ["Healing Touch"] = 5185, ["Hurricane"] = 16914,
  ["Innervate"] = 29166, ["Insect Swarm"] = 5570, ["Lacerate"] = 414644, ["Mana Potion"] = 3452,
  ["Mark of the Wild"] = 1126, ["Maul"] = 6807, ["Moonfire"] = 8921, ["Moonkin Form"] = 24858,
  ["Nature's Grace"] = 16880, ["Nature's Grasp"] = 16689, ["Nature's Swiftness"] = 17116,
  ["Omen of Clarity"] = 16864, ["Pounce"] = 9005, ["Primal Bite"] = 407995, ["Rage Potion"] = 6617, ["Rake"] = 1822,
  ["Ravage"] = 6785, ["Regrowth"] = 8936, ["Rejuvenation"] = 774, ["Rip"] = 1079, ["Shifting Power"] = 1322605,
  ["Shred"] = 5221, ["Starfire"] = 2912, ["Swiftmend"] = 18562, ["Swipe"] = 769, ["Thistle Tea"] = 9513,
  ["Thorns"] = 467, ["Tiger's Fury"] = 5217, ["Wild Growth"] = 408120, ["Wrath"] = 5176,
}
-- @@SPELLIDS-END
function LOC.build()
  if LOC.built then return end
  LOC.built = true
  wipe(LOC.toEN); wipe(LOC.toLoc)
  local lang = GetLocale and GetLocale() or "enUS"
  if lang == "enUS" or lang == "enGB" or not (C_Spell and C_Spell.GetSpellName) then return end
  for en, id in pairs(LOC.ID or {}) do
    local ok, n = pcall(C_Spell.GetSpellName, id)
    n = ok and plain(n) or nil
    if type(n) == "string" and n ~= "" and n ~= en then
      LOC.toLoc[en] = n
      if LOC.toEN[n] == nil then LOC.toEN[n] = en end
    end
  end
end
-- English -> the client's name, and back. Anything unknown, secret or not a string passes through unchanged.
function LOC.loc(en) if secret(en) or type(en) ~= "string" then return en end LOC.build(); return LOC.toLoc[en] or en end
function LOC.en(n) if secret(n) or type(n) ~= "string" then return n end LOC.build(); return LOC.toEN[n] or n end

---------------------------------------------------------------------------------------------
-- Languages (2.4.10, his: "integrate a language selection like chathush did", "have it auto set to the users
-- client language"). The HUD's own text is written in English here; Locales\<code>.lua maps it to each language
-- (ns.LOCALES.de = { ["Lock"] = "Sperren", ... }), and text with no entry stays English. The menu's Language box
-- (db.lang, nil = Auto) follows the game's language by default. Spell names in the HUD's text (nametags, warnings,
-- the Add list) are the game's own when the HUD speaks the game's language. The debug window stays English: it is
-- pasted into reports. Each language is named in itself; the names are byte escapes, so this file stays ASCII.
---------------------------------------------------------------------------------------------
LOC.LOCALES = (select(2, ...) or {}).LOCALES or {}
LOC.LANGS = { { "auto", "Auto (game language)" }, { "en", "English" }, { "de", "Deutsch" },
              { "fr", "Fran\195\167ais" }, { "es", "Espa\195\177ol" },
              { "ru", "\208\160\209\131\209\129\209\129\208\186\208\184\208\185" } }
LOC.GAME = { deDE = "de", frFR = "fr", esES = "es", esMX = "es", ruRU = "ru" }
LOC.lang = "en"
LOC.texts = setmetatable({}, { __mode = "k" })   -- labels that stay on screen, set again on a language change
function LOC.game() return LOC.GAME[GetLocale and GetLocale() or ""] or "en" end
function LOC.setLang(code)
  if code == nil or code == "auto" then code = LOC.game() end
  LOC.lang = LOC.LOCALES[code] and code or "en"
end
function LOC.T(s)
  local t = type(s) == "string" and LOC.LOCALES[LOC.lang]
  return t and t[s] or s
end
function LOC.fix(obj, s) LOC.texts[obj] = s; obj:SetText(LOC.T(s)); return obj end
function LOC.retext() for obj, s in pairs(LOC.texts) do obj:SetText(LOC.T(s)) end end
function LOC.spell(en) if LOC.lang ~= "en" and LOC.lang == LOC.game() then return LOC.loc(en) end return en end
function LOC.word(en) local t = LOC.LOCALES[LOC.lang]; return t and t[en] or LOC.spell(en) end   -- the HUD's word, else the game's name
local T = LOC.T

local known = {}
local function scanSpellbook()
  wipe(known)
  LOC.built = nil   -- the client's names again with each spellbook change
  local ok = pcall(function()
    local bank = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or "player"
    local lines = C_SpellBook.GetNumSpellBookSkillLines()
    for i = 1, lines do
      local li = C_SpellBook.GetSpellBookSkillLineInfo(i)
      if li and li.itemIndexOffset and li.numSpellBookItems then
        for j = li.itemIndexOffset + 1, li.itemIndexOffset + li.numSpellBookItems do
          local name = C_SpellBook.GetSpellBookItemName(j, bank)
          if name then known[name] = true end
        end
      end
    end
  end)
  if not ok then
    pcall(function()
      local i = 1
      while true do
        local name = GetSpellBookItemName(i, "spell")
        if not name then break end
        known[name] = true
        i = i + 1
      end
    end)
  end
  LOC.build()   -- a spell known by its own language's name is known by its English one too
  for en, n in pairs(LOC.toLoc) do if known[n] then known[en] = true end end
end

local function spellExists(name)
  if C_Spell and C_Spell.DoesSpellExist then
    local ok, r = pcall(C_Spell.DoesSpellExist, LOC.loc(name))
    if ok then return r end
  end
  return true
end

local function isHealer()
  if db.healer == "on" then return true end
  if db.healer == "off" then return false end
  -- 2.1.29: Forever's healing talents (Wowhead's Forever data, 2026-10-06: no Lifebloom or
  -- Tree of Life in Forever).
  return known["Swiftmend"] or known["Wild Growth"] or false
end

---------------------------------------------------------------------------------------------
-- What each mode shows. kind: buff (on you), debuff (yours on the target), hot (yours on
-- the target, helpful), cd (spell cooldown), active (buff on you while it lasts, the
-- spell's cooldown otherwise), debuffcd (the same three steps for a debuff on the target:
-- ready, on the target, cooling down). His rule: a move with a cooldown is one icon.
---------------------------------------------------------------------------------------------
local MODES = {
  -- 2.1.8, his rule (2026-10-05): "the way the hud should be sorted is short cooldowns and
  -- bleeds/debuffs, long cooldowns/buffs ... generally short cooldowns are classified as 10
  -- seconds or less but for us we can just include shifting power since its also integral to
  -- the dps rotation. defensives can be placed with mark of the wild and that row of
  -- trackers". slots = the top row; long = the bottom row, ahead of the shared BUFFROW, with
  -- defensives last so they sit beside Mark of the Wild. 2.1.10, his change: "lets change our
  -- rule to 1 minute instead of 10 seconds" - a cooldown of 60 s or less is short. Lengths are
  -- Classic's unless Forever's are known; a defensive stays beside Mark whatever its length.
  cat = {
    label = "Cat", color = { 1, 0.85, 0.2 }, combo = true, feral = true,
    -- 2.1.27, his rule: "Shared icons share the same screen location if possible, faerie fire
    -- first on all specs". Faerie Fire is first everywhere; cat and bear share Charge second;
    -- Clearcasting is sixth in cat, leveling and Balance; Moonfire and Roots follow Faerie Fire
    -- in leveling and Balance. Rows are centred, so a shorter row shifts by half an icon.
    slots = {
      -- Forever has no Feral version: plain Faerie Fire works in every form (his word,
      -- 2026-10-01). Classic's talent version takes the slot where it exists.
      { kind = "debuffcd", name = "Faerie Fire", short = "FF", unlessKnown = "Faerie Fire (Feral)" },
      { kind = "debuffcd", name = "Faerie Fire (Feral)", short = "FF", legacy = true },
      -- 2.1.4 (his picks, 2026-10-05). Feral Charge is one Forever talent with a cat and a
      -- bear version; the spellbook name is unconfirmed, so each slot takes the first of
      -- these names the spellbook has (alt).
      { kind = "cd", name = "Feral Charge (Cat)", alt = { "Feral Charge - Cat" }, short = "Charge" },
      { kind = "debuff", name = "Rip" }, { kind = "debuff", name = "Rake" },
      { kind = "active", name = "Tiger's Fury", legacy = true },
      -- Forever replaced Tiger's Fury with Shifting Power (+40 energy, no buff): a plain
      -- cooldown, ready or counting down (his ask, 2026-10-05: "shifting power only has 2
      -- states, on cooldown, or not on cooldown"). Unknown spells are not drawn, so each
      -- character shows whichever of the two it has.
      -- 2.1.7: blue when the mana isn't there (Blizzard's own out-of-mana look; the game's
      -- yes/no is the one mana reading an addon gets on Forever, where mana is secret even
      -- out of combat, measured 2026-10-05).
      { kind = "cd", name = "Shifting Power", short = "Shift", manaTint = true },   -- 2.4.0, his: "shifting can be changed to shift"
      -- A proc spent in the rotation, like Shifting Power: top row.
      { kind = "buff", name = "Clearcasting", fitOwn = true, ccIcon = true, icon = "Interface\\Icons\\Spell_Shadow_ManaBurn" },
    },
    long = {
      -- 2.1.23, his order for cat: "mark thorns dash berserk tea grasp omen" (2.1.22 had Dash
      -- and Berserk first). after = the shared-row buff these follow, in this order.
      -- 2.5.2 (2026-11-20 [C]), his "yes fix all of the hud addons according to the changes": Forever's launch took
      -- Berserk out of the Feral tree (Nov 3 notes; Primal Bite has its row 7 place), so its slot is gone here and in
      -- bear; it never drew in play (unlearned), so no icon moves and no Action bar key changes.
      { kind = "active", name = "Dash", after = "Thorns" },
      { kind = "item", ids = { 7676 }, short = "Tea", after = "Thorns" },   -- 2.1.15: Thistle Tea
    },
  },
  bear = {
    label = "Bear", color = { 0.9, 0.25, 0.2 }, feral = true,
    -- 2.1.25, his order for bear's top row: "FF Charge Growl Lacerate Bite Enrage Bash Demo".
    slots = {
      { kind = "debuffcd", name = "Faerie Fire", short = "FF", unlessKnown = "Faerie Fire (Feral)" },
      { kind = "debuffcd", name = "Faerie Fire (Feral)", short = "FF", legacy = true },
      { kind = "cd", name = "Feral Charge (Bear)", alt = { "Feral Charge - Bear", "Feral Charge" }, short = "Charge" },
      -- 2.1.21, his ask: "one last thing we havent tracked for bear is taunt". Growl: a short
      -- cooldown, so top row; its taunt shows when the tooltip or the aura gives a length.
      { kind = "debuffcd", name = "Growl" },
      -- 2.1.4: Primal Bite (Forever's bear Mangle, 6 s cooldown) and Lacerate as a plain
      -- bleed timer, no stack count (stacks are unreadable in combat; each landed cast
      -- restarts the timer).
      { kind = "debuff", name = "Lacerate" },
      { kind = "cd", name = "Primal Bite", short = "Bite" },
      { kind = "active", name = "Enrage" }, { kind = "debuffcd", name = "Bash" },
      { kind = "debuff", name = "Demoralizing Roar", short = "Demo" },   -- 2.1.20 labels: his picks
    },
    -- 2.1.24, his order for bear: "Mark Thorns AoE Regen Berserk Rage Grasp Omen".
    long = {
      { kind = "debuffcd", name = "Challenging Roar", short = "AoE", after = "Thorns" },
      { kind = "active", name = "Frenzied Regeneration", short = "Regen", after = "Thorns" },
      -- 2.1.15: rage potions, best first (Classic item IDs: Mighty, Great, plain). The count is
      -- all of them; the icon is the best one you carry.
      { kind = "item", ids = { 13442, 5633, 5631 }, short = "Rage", after = "Thorns" },
    },
  },
  -- 2.4.0 names, his (2026-10-09): "Clearcasting can be CC genuinely", "Regrow is Regrowth", "Natures
  -- grasp needs to be normalized to NG", "faerie fire feral and faerie fire , both can be FF".
  healer = {
    label = "Resto", color = { 0.3, 0.6, 1 }, mana = true,
    slots = {
      -- 2.4.0, his order (2026-10-09): "resto order: swiftmend wild regrowth rejuv ns clearcasting". Nature's
      -- Swiftness came up from the bottom row ("its pivotal to resto"); Clearcasting shows in Plain only.
      -- 2.1.30, his call: "wild growth should only be tracked as a cooldown anyways. thats too complicated to
      -- mimic a smart heal" (it heals the target's whole party). 2.1.32: HoT timers kept (his: "until it becomes
      -- an issue theres no reason to purge them"); the 2.1.31 no-HoT build is a variant .bak.
      { kind = "cd", name = "Swiftmend" },
      { kind = "cd", name = "Wild Growth" },
      { kind = "hot", name = "Regrowth" },
      { kind = "hot", name = "Rejuvenation", short = "Rejuv" },
      { kind = "active", name = "Nature's Swiftness", short = "NS" },   -- 2.1.28: his label (read as a second Swiftmend)
      { kind = "buff", name = "Clearcasting", fitOwn = true, ccIcon = true, icon = "Interface\\Icons\\Spell_Shadow_ManaBurn" },
    },
    long = {
      -- 2.4.0, his: "swap innervate with natures swiftness, then it has its space".
      { kind = "active", name = "Innervate", onTarget = true },
      -- 2.1.15: mana potions, best first (Classic IDs, Major to Minor); the count is every rank
      -- you carry, the icon the best one (2.1.16, his: "make the mana potions show your best too";
      -- Major's icon when you carry none).
      { kind = "item", ids = { 13444, 13443, 6149, 3827, 3385, 2455 }, short = "Mana" },
    },
  },
  level = {
    label = "Caster", color = { 0.5, 0.85, 0.4 }, mana = true,   -- 2026-10-17, his: "Caster is the proper term"
    slots = {
      -- 2.4.0, his order: "caster order: ff moonfire roots regrowth rejuv clearcasting".
      { kind = "debuff", name = "Faerie Fire", short = "FF" }, { kind = "debuff", name = "Moonfire" }, { kind = "debuff", name = "Entangling Roots", short = "Roots" },
      { kind = "hot", name = "Regrowth" }, { kind = "hot", name = "Rejuvenation", short = "Rejuv" },
      { kind = "buff", name = "Clearcasting", fitOwn = true, ccIcon = true, icon = "Interface\\Icons\\Spell_Shadow_ManaBurn" },
    },
    long = {
      { kind = "active", name = "Innervate", onTarget = true },
    },
  },
  -- 2.1.9 (his ask: "a command for me to enable balance's hud"). Same sort; his rule: "a
  -- bleed is a dot, any rule applying to a bleed applys to a dot". Spells from Forever's
  -- Balance tree (Wowhead's Forever calculator, read 2026-10-05).
  balance = {
    label = "Balance", color = { 0.6, 0.5, 1 }, mana = true,
    slots = {
      -- 2.4.0, his order (2026-10-09): "balance order: hurricane ff swarm moonfire grace eclipse roots
      -- clearcasting".
      { kind = "cd", name = "Hurricane" },
      { kind = "debuff", name = "Faerie Fire", short = "FF" }, { kind = "debuff", name = "Insect Swarm", short = "Swarm" },
      { kind = "debuff", name = "Moonfire" },
      -- 2.1.35, his ask: "the only other thing we want to track is natures grace procs". Forever's
      -- Nature's Grace: "All non-periodic spell criticals grace you with a blessing of nature,
      -- increasing your spellcasting speed and reducing your global cooldown by 10% for 3 sec."
      -- In combat the buff is hidden but Wrath's cast time is not (his probe: 1875 ms, plain, in
      -- and out of combat): Wrath at 95% of its usual time or less = the proc. Eclipse only touches
      -- Starfire, so Wrath stays a clean signal. Out of combat the real buff is read.
      { kind = "castproc", name = "Nature's Grace", short = "Grace", probe = "Wrath", factor = 0.95, dur = 3, iconSpell = 16880 },
      -- His placement: "eclipse stacks will be wherever clearcasting ends up". A passive
      -- talent (never in the spellbook): shown when the talents read say so or once the buff
      -- has been seen. Counted from casts in combat (buffs on you are hidden then): each Wrath
      -- adds 2 charges ("your next 2 Starfire spells", unconfirmed per cast), up to 4, and
      -- restarts 15 s; each Starfire spends one. Out of combat the real buff wins.
      { kind = "stacks", name = "Eclipse", iconSpell = 408248, iconFrom = "Starfire",   -- 2.1.36: Eclipse's own icon by spell ID (Forever's talent, Wowhead data); Starfire only as a fallback
         gain = "Wrath", gainN = 2, spend = "Starfire", max = 4, dur = 15 },
      { kind = "debuff", name = "Entangling Roots", short = "Roots" },
      -- Moonkin Form doubles Omen of Clarity's chance on Forever (its tooltip).
      { kind = "buff", name = "Clearcasting", fitOwn = true, ccIcon = true, icon = "Interface\\Icons\\Spell_Shadow_ManaBurn" },
    },
    long = {
      { kind = "active", name = "Innervate", onTarget = true },
      -- 2.1.15: mana potions, best first (Classic IDs, Major to Minor); the count is every rank
      -- you carry, the icon the best one (2.1.16, his: "make the mana potions show your best too";
      -- Major's icon when you carry none).
      { kind = "item", ids = { 13444, 13443, 6149, 3827, 3385, 2455 }, short = "Mana" },
      -- defensive
      { kind = "active", name = "Barkskin" },
    },
  },
}

-- The buff row, drawn in every form. alt: other buffs that count as this one.
-- warn: say so under the display when it is missing out of combat.
local BUFFROW = {
  { kind = "buff", name = "Mark of the Wild", alt = { "Gift of the Wild" }, short = "Mark", warn = true, selfBuff = true },
  { kind = "buff", name = "Thorns", short = "Thorns", warn = true, selfBuff = true },
  { kind = "active", name = "Nature's Grasp", short = "NG" },
  -- 2.1.4 (his pick, "tracked independant of form"): Omen of Clarity's 10 s internal
  -- cooldown (Forever's tooltip), started when a Clearcasting proc is seen. Bright: a proc
  -- can come; dimmed with a sweep: it cannot yet.
  { kind = "icd", name = "Omen of Clarity", short = "Omen-CD", icd = 10,   -- 2.4.0, his: "just put an arbitrary character inbetween omen and cd instead of a space"
    iconFrom = "Clearcasting",
    -- 2.4.0, his: "open the character limit up so that omen at 10px does not clip". Its name box alone is wider: it
    -- is always last in the bottom row (nothing to its right; "NG" to its left), so no name runs into it.
    labelBox = 64 },
}

---------------------------------------------------------------------------------------------
-- Frames.
---------------------------------------------------------------------------------------------
local hud = CreateFrame("Frame", "DevilHUDFrame", UIParent)
hud.LOC = LOC   -- the dry run's window on the language table
-- Racials (2.5.0, 2026-11-14 [C]), as Class HUD and the seven class HUDs have them since 2026-11-12 [B]. His:
-- "adding racial cooldowns to all of the huds would be privy", "for racials they should just show the race of that
-- character", "we want these on by default in all of the specs", and for this one, "we want racials on all 9". So
-- this character's race's learned racials are in every form's bottom row unless unticked (edit mode's Add box lists
-- them as a group of their own, ticked). In the bottom row they sit with the other added icons, before Nature's Grasp
-- and Omen-CD, which end every bottom row by his rule. Class HUD's table, unchanged (Forever's own racials, wago DB2
-- 1.60.1.70888): every race, so a druid of any race Forever allows gets its own. active: its aura on you while it
-- lasts, then the cooldown; cd: the cooldown alone. race: UnitRace's file name. Held on hud: no new locals here.
hud.RACIALS = {
  { race = "Human", kind = "active", name = "Perception", id = 20600, icon = 136090, dur = 20 },
  { race = "Human", kind = "cd", name = "Will to Survive", short = "Survive", id = 1259718, icon = 136129 },
  { race = "Orc", kind = "active", name = "Blood Fury", short = "Blood Fury", id = 20572, icon = 135726, dur = 15 },
  { race = "Orc", kind = "active", name = "Shatter Curse", short = "Shatter", id = 1299026, icon = 136082, dur = 8 },
  { race = "Dwarf", kind = "active", name = "Stoneform", id = 20594, icon = 136225, dur = 8 },
  { race = "NightElf", kind = "active", name = "Elune's Light", short = "Elune", id = 1259799, icon = 136057, dur = 15 },
  { race = "NightElf", kind = "cd", name = "Shadowmeld", id = 20580, icon = 132089 },
  { race = "Scourge", kind = "cd", name = "Will of the Forsaken", short = "Forsaken", id = 7744, icon = 136187 },
  { race = "Scourge", kind = "cd", name = "Cannibalize", short = "Cannibal", id = 20577, icon = 132278 },
  { race = "Tauren", kind = "cd", name = "War Stomp", short = "Stomp", id = 20549, icon = 132368 },
  { race = "Gnome", kind = "active", name = "Eureka!", short = "Eureka", id = 1259813, icon = 4226119, dur = 8 },
  { race = "Gnome", kind = "active", name = "Escape Artist", short = "Escape", id = 20589, icon = 132309, dur = 3 },
  { race = "Troll", kind = "active", name = "Berserking", id = 20554, icon = 135727, dur = 15 },
  { race = "Troll", kind = "active", name = "Rapid Regeneration", short = "Regen", id = 1260270, icon = 1850550, dur = 6 },
  { race = "Skyborne", kind = "active", name = "Walk on Air", short = "Walk", id = 1259416, icon = 132845, dur = 10 },
  { race = "Skyborne", kind = "cd", name = "Read Leyline", short = "Leyline", id = 1259705, icon = 236219, raceID = 95 },
  { race = "Skyborne", kind = "cd", name = "Skysight", id = 1259686, icon = 1029587, raceID = 96 },
}
-- This character's, as bottom-row entries: read once at load, since a race never changes. An unreadable race keeps
-- them all, and only the learned ones are then listed and shown (E.racialListed). The icon, the timer when no tooltip
-- says and the buff on you are filled in where those tables are made (hud.iconFile, FALLBACK_DURATION, SELF_ONLY).
function hud.racialSetup()
  hud.racial = {}
  local ok, _, race, raceID = pcall(UnitRace, "player")
  if not ok then race, raceID = nil, nil end
  race, raceID = plain(race), tonumber(plain(raceID))
  for _, r in ipairs(hud.RACIALS) do
    if type(race) ~= "string" or (r.race == race and not (r.raceID and raceID and r.raceID ~= raceID)) then
      hud.racial[#hud.racial + 1] = { kind = r.kind, name = r.name, short = r.short, racial = true, file = r.icon, dur = r.dur }
      if not LOC.ID[r.name] then LOC.ID[r.name] = r.id end   -- every game language
    end
  end
end
hud.racialSetup()
hud:SetSize(360, 182)   -- 2.0.2: 10 px more so the warning line clears the buff row; 2.2.1: +14, below
hud:SetMovable(true)
hud:SetClampedToScreen(true)
hud:RegisterForDrag("LeftButton")
hud:SetScript("OnDragStart", function(self) if not db.locked and not (hud.edit and hud.edit.on) then self:StartMoving() end end)
hud:SetScript("OnDragStop", function(self)
  self:StopMovingOrSizing()
  hud.storeDragged()
end)

local bg = hud:CreateTexture(nil, "BACKGROUND")
bg:SetAllPoints()
bg:SetColorTexture(0, 0, 0, 0.35)
bg:Hide()

local modeText = hud:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
modeText:SetPoint("TOP", hud, "TOP", 0, -2)

local function makeBar(height)
  local b = CreateFrame("StatusBar", nil, hud)
  b:SetSize(300, height)
  b:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  local back = b:CreateTexture(nil, "BACKGROUND")
  back:SetAllPoints()
  back:SetColorTexture(0, 0, 0, 0.6)
  b.back = back
  b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.text:SetPoint("CENTER")
  b.gain = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.gain:SetPoint("RIGHT", b, "RIGHT", -3, 0)
  b.gain:SetTextColor(0.6, 0.85, 1)
  return b
end

local bar = makeBar(14)
bar:SetPoint("TOP", hud, "TOP", 0, -16)

-- The mana bar under a form's energy or rage.
local manaBar = makeBar(11)
manaBar:SetPoint("TOP", bar, "BOTTOM", 0, -2)
manaBar:SetStatusBarColor(0.3, 0.55, 1)
manaBar.text:SetFontObject(_G.SystemFont_Tiny or GameFontHighlightSmall)
manaBar:Hide()

-- Health (2.4.6, the first player request on the CurseForge page, _fike: "Would love if you could add an HP bar in
-- it as well"): the top of the stack, the form's bar under it. hud.hpShift is how far it pushes everything below
-- down; off (/devilhud health off) it is 0 and the stack starts at the form's bar as before.
local HP_H = 11
local hpBar = makeBar(HP_H)
hpBar.text:SetFontObject(_G.SystemFont_Tiny or GameFontHighlightSmall)
hpBar:Hide()                                                -- hud.placeStack shows and anchors it
hud.hpShift, hud.rowShift, hud.stackBottom, hud.manaStep, hud.powerOn, hud.manaOn = 0, 0, 30, 13, true, true
-- Wildshape's top vine hung onto the health bar's numbers (his look, 2026-10-17: "the top trim kind of overlaps onto
-- the numbers, if we could nudge the bars down a smidge"), so in that theme the stack starts hud.hpNudge lower.
-- applyTheme sets it; only with health on top and the art shown, since without them the trim sat right.
hud.hpNudge = 0

-- Combo points (1.9.0, his pick): a row of five segments under the energy bar, above mana.
-- One StatusBar from 0 to 5 with four dividers laid over it, so a count the client hands
-- over secret still draws (a StatusBar takes secret values; comparing them is not allowed).
-- When the count is readable, the lit segments ramp yellow to red and the row glows gold,
-- faint at four and strong at five (1.9.1, his ask); when it is secret they stay one
-- orange, with no glow.
local COMBO_RAMP = { { 1, 0.85, 0.2 }, { 1, 0.68, 0.15 }, { 1, 0.52, 0.1 }, { 1, 0.36, 0.1 }, { 1, 0.2, 0.15 } }
local comboBar = makeBar(7)
comboBar:SetPoint("TOP", bar, "BOTTOM", 0, -4)
comboBar:SetMinMaxValues(0, 5)
comboBar:SetValue(0)
comboBar.dividers = {}
for i = 1, 4 do
  local t = comboBar:CreateTexture(nil, "OVERLAY", nil, 1)
  t:SetColorTexture(0, 0, 0, 1)
  t:SetWidth(3)
  t:SetPoint("TOP", comboBar, "TOPLEFT", i * 60, 0)
  t:SetPoint("BOTTOM", comboBar, "BOTTOMLEFT", i * 60, 0)
  comboBar.dividers[i] = t
end
comboBar.glow = comboBar:CreateTexture(nil, "BACKGROUND", nil, -4)
comboBar.glow:Hide()
-- The trim frames the whole bar block, energy down to mana (his call: "it can circle the
-- entire block of bars mana to energy for simplicity and cleanliness"). The outline art is
-- drawn for one thin bar, so it is nine-sliced (6 px margins, its line is 5 px) to keep the
-- line one thickness when stretched tall. anchorBlock() re-points it when mana comes or goes.
local trimLayer = CreateFrame("Frame", nil, comboBar)   -- above all three bars' frame art
trimLayer:SetAllPoints(hud)
trimLayer:SetFrameLevel((bar:GetFrameLevel() or 1) + 4)   -- 2026-12-08: was + 2; two up for the incoming heals (hud.healBuild)
comboBar.trim = trimLayer:CreateTexture(nil, "OVERLAY", nil, -6)
comboBar.trim:SetBlendMode("ADD")
comboBar.trim:Hide()
comboBar.trim2 = trimLayer:CreateTexture(nil, "OVERLAY", nil, -5)  -- a second pass: solid at five
comboBar.trim2:SetBlendMode("ADD")
comboBar.trim2:Hide()
-- The radiating aura (1.15.0, his ask: at four "a little more fanned out ... like its
-- radiating energy"): soft light fanning 20 px out from the trim line, breathing slowly,
-- fainter at four and brighter at five. media\Radiant_Aura is a ring made for nine-slicing.
local AURA_PAD, AURA_BREATH = 22, 1.8   -- px beyond the bars (line at 20 px in), s per breath
comboBar.aura = trimLayer:CreateTexture(nil, "OVERLAY", nil, -7)   -- under the trim line
comboBar.aura:SetTexture(MEDIA .. "Radiant_Aura")
comboBar.aura:SetBlendMode("ADD")
if comboBar.aura.SetTextureSliceMargins then pcall(comboBar.aura.SetTextureSliceMargins, comboBar.aura, 24, 24, 24, 24) end
comboBar.aura:Hide()
comboBar.auraLevel = 0
trimLayer:SetScript("OnUpdate", function()
  local a = comboBar.aura
  if not a:IsShown() then return end
  local base = comboBar.auraLevel >= 5 and 0.75 or 0.45
  local p = 0.5 + 0.5 * math.sin(GetTime() * 2 * math.pi / AURA_BREATH)
  a:SetVertexColor(1, 0.8, 0.35, base - 0.2 + 0.4 * p)
end)
comboBar:Hide()

-- The proc-style highlight at five points (1.10.0, his ask: "a highlighter type gold glow
-- like what you'd see around a new spell that floated to your hotbar"). Blizzard's proc art
-- is a square flipbook made for buttons and squashes on a 300x7 bar, so this is the same
-- idea drawn for the bar's shape, and a flash when the fifth point lands. 1.14.0, his ask
-- ("can we just go with a shimmer instead of racing though?"): no streaks lapping the rim;
-- a soft glint sweeps once along the top and bottom of the trim together, eased, then rests.
local ANTS, SHIMMER_CYCLE, SHIMMER_SWEEP, ANT_PAD = 2, 3.2, 1.6, 3   -- glints, s per cycle, s moving
local antLayer = CreateFrame("Frame", nil, comboBar)
antLayer:SetPoint("TOPLEFT", -ANT_PAD, ANT_PAD)
antLayer:SetPoint("BOTTOMRIGHT", ANT_PAD, -ANT_PAD)
antLayer:SetFrameLevel((comboBar:GetFrameLevel() or 1) + 5)   -- 2026-12-08: was + 3 (hud.healBuild); still under the spark (+ 6)
antLayer.ants = {}
for i = 1, ANTS do
  local t = antLayer:CreateTexture(nil, "OVERLAY")
  t:SetTexture(MEDIA .. "Smooth_Ant")
  t:SetBlendMode("ADD")
  t:SetVertexColor(1, 0.85, 0.35, 1)
  -- They move by fractions of a pixel every frame; snapped, they would shiver.
  if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
  if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
  antLayer.ants[i] = t
end
antLayer.flash = antLayer:CreateTexture(nil, "OVERLAY", nil, 1)
antLayer.flash:SetTexture(MEDIA .. "Smooth_Glow")
antLayer.flash:SetBlendMode("ADD")
antLayer.flash:SetPoint("TOPLEFT", -10, 10)
antLayer.flash:SetPoint("BOTTOMRIGHT", 10, -10)
antLayer.flash:Hide()
antLayer.phase = 0

local function placeAnts(self)
  local w, h = self:GetWidth(), self:GetHeight()
  local t = self.phase * SHIMMER_CYCLE            -- seconds into this cycle
  if t >= SHIMMER_SWEEP then
    for _, a in ipairs(self.ants) do a:Hide() end
    return
  end
  local u = t / SHIMMER_SWEEP
  local e = u * u * (3 - 2 * u)                   -- eased: slow in, slow out
  local x = -45 + e * (w + 90)
  local alpha = math.sin(math.pi * u)             -- fades in and out at the ends
  for i, a in ipairs(self.ants) do
    a:ClearAllPoints()
    a:SetPoint("CENTER", self, "TOPLEFT", x, i == 1 and 0 or -h)
    a:SetSize(90, 12)
    a:SetVertexColor(1, 0.88, 0.45, 0.9 * alpha)
    a:Show()
  end
end

antLayer:SetScript("OnUpdate", function(self, elapsed)
  self.phase = (self.phase + (elapsed or 0) / SHIMMER_CYCLE) % 1
  placeAnts(self)
  if self.flashAt then
    local t = GetTime() - self.flashAt
    if t < 0.45 then
      self.flash:SetVertexColor(1, 0.9, 0.5, 1 - t / 0.45); self.flash:Show()
    else
      self.flash:Hide(); self.flashAt = nil
    end
  end
end)
antLayer:Hide()

-- The bar stack (2.4.6, his: "make each bar hideable", per form in edit mode; "Show Health Bar" for all of them):
-- health, the form's power, combo, mana, each one that shows hung under the one before with the stock gaps (2 under
-- health and power, 4 round the combo row). hud.hpShift: what health on top adds (the Wildshape tails and race posts
-- answer to it). hud.rowShift: how far the stack's bottom moved from the stock one (health off, every bar shown, mana
-- counted), which the rows, the HUD's height and Wildshape's sill follow. Mana that a form doesn't show (its power is
-- mana) is counted as in the stock stack, so its rows stay where they always were.
local function barHidden(name) return hud.edit.pieceHidden and hud.edit.pieceHidden(name) or false end
hud.barHidden = barHidden
-- 2026-11-20 [C]: energy in Bear Form too. Forever changed Furor in the beta's 10-16 build: "Furor now allows the player
-- to retain the Energy they had when they were last in Cat Form even if they go into Bear or Dire Bear Form" (Bear
-- still stops it building). A player's ask on the CurseForge page (Nekodas: "would it be possible to see energy in bear
-- mode too - seeing that it doesnt deplete?"), and his call: "just a 'show always' option for the energy bar". So the
-- box that was there, Show energy in every form, now means every form. Bear's thin slot under rage is mana's, so
-- energy gets a thin bar of its own under mana there (hud.energyBar), and the rows below move down 13 px to make
-- room: only in Bear, only when ticked. hud.energyRead: the pool while the box is ticked and Cat Form known (ok, cur,
-- max; a pool the client reports empty shows full in edit mode and not at all in play). hud.energyPlace (from
-- hud.placeStack) hangs the bar under mana and says how much room it takes; hud.energyBear (from update) fills it.
function hud.energyRead(preview)
  if not (db and db.energyAll and known["Cat Form"]) then return false end
  local E = (Enum and Enum.PowerType and Enum.PowerType.Energy) or 3
  local ok, e, ex = pcall(function() return UnitPower("player", E), UnitPowerMax("player", E) end)
  if not ok then return false end
  if not secret(ex) and (ex or 0) <= 0 then
    if not preview then return false end
    e, ex = 100, 100                                         -- edit mode lights every tracker, as the power preview does
  end
  return true, e, ex
end
function hud.energyPlace(mode, mana)
  local eb = hud.energyBar
  eb:ClearAllPoints()
  eb:SetPoint("TOP", manaBar, "BOTTOM", 0, -2)
  hud.energyRoom = (mana and mode == MODES.bear and hud.energyRead((hud.edit and hud.edit.on and hud.edit.form) or hud.bmForce)) and true or false
  if not hud.energyRoom then eb:Hide() end
  return hud.energyRoom and 13 or 0
end
local anchorBlock
function hud.placeStack(mode)
  local hp = not barHidden("health")                         -- per form; the menu box sets every form
  local power, combo, mana = not barHidden("power"), hud.comboOn(mode), not barHidden("mana")
  hud.powerOn, hud.manaOn = power, mana
  local nudge = (hp and not barHidden("art")) and hud.hpNudge or 0
  hud.hpShift = hp and HP_H + 2 + nudge or 0
  hpBar:SetShown(hp)
  bar:SetShown(power)
  if not combo then comboBar:Hide() end
  if not mana or (plain(UnitPowerType("player")) == MANA and not (hud.edit and hud.edit.on)) then manaBar:Hide() end
  local prev, y = nil, 16 + nudge
  local function put(f, h, gap)
    f:ClearAllPoints()
    if prev then f:SetPoint("TOP", prev, "BOTTOM", 0, -gap); y = y + gap
    else f:SetPoint("TOP", hud, "TOP", 0, -(16 + nudge)) end
    y, prev = y + h, f
  end
  if hp then put(hpBar, HP_H, 0) end
  if power then put(bar, 14, 2) end
  if combo then put(comboBar, 7, 4) end
  local gap = prev == comboBar and 4 or 2
  manaBar:ClearAllPoints()
  if prev then manaBar:SetPoint("TOP", prev, "BOTTOM", 0, -gap)
  else manaBar:SetPoint("TOP", hud, "TOP", 0, -(16 + nudge)); gap = 0 end
  hud.stackBottom = y                                         -- without mana (the HUD adds it when mana shows)
  hud.manaStep = 11 + gap + hud.energyPlace(mode, mana)   -- 2026-11-20: and energy's own bar under mana in Bear Form
  local stock = 16 + 14 + (combo and 11 + 4 or 2) + 11
  hud.rowShift = y + (mana and hud.manaStep or 0) - stock
  if anchorBlock then anchorBlock() end
end

local BLOCK_PAD = 4
anchorBlock = function()
  local bottom = manaBar:IsShown() and manaBar or comboBar
  local top = hpBar:IsShown() and hpBar or (bar:IsShown() and bar or comboBar)   -- 2.4.6: the first bar that shows
  if comboBar.blockBottom == bottom and comboBar.blockTop == top then return end
  comboBar.blockBottom, comboBar.blockTop = bottom, top
  for _, t in ipairs({ comboBar.trim, comboBar.trim2, antLayer }) do
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", top, "TOPLEFT", -BLOCK_PAD, BLOCK_PAD)
    t:SetPoint("BOTTOMRIGHT", bottom, "BOTTOMRIGHT", BLOCK_PAD, -BLOCK_PAD)
  end
  comboBar.aura:ClearAllPoints()
  comboBar.aura:SetPoint("TOPLEFT", top, "TOPLEFT", -AURA_PAD, AURA_PAD)
  comboBar.aura:SetPoint("BOTTOMRIGHT", bottom, "BOTTOMRIGHT", AURA_PAD, -AURA_PAD)
end

local function setComboProc(on)
  if on then
    if not antLayer:IsShown() then antLayer.flashAt = GetTime(); antLayer.phase = 0; antLayer:Show() end
  else
    antLayer:Hide(); antLayer.flash:Hide(); antLayer.flashAt = nil
  end
end

-- The regen spark: orange while the five-second rule runs, white on the tick cycle.
-- Its own layer above both bars (1.4.2: drawn on the hud it sat under the bars' fill and
-- showed only past the blue, his report), a glow plus a solid core line so it reads on blue.
local sparkLayer = CreateFrame("Frame", nil, hud)
sparkLayer:SetAllPoints(hud)
sparkLayer:SetFrameLevel((bar:GetFrameLevel() or 1) + 6)   -- 2026-12-08: was + 5; two up with the rest (hud.healBuild)
local spark = sparkLayer:CreateTexture(nil, "OVERLAY")
spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
spark:SetBlendMode("ADD")
spark:SetSize(24, 32)
spark:Hide()
local sparkCore = sparkLayer:CreateTexture(nil, "OVERLAY", nil, 1)
sparkCore:SetColorTexture(1, 1, 1, 1)
sparkCore:SetWidth(2)
sparkCore:Hide()


local function makeSlot(size, parent)   -- parent: BUILD BAG's window (src\consumables.lua); the HUD otherwise
  local s = CreateFrame("Frame", nil, parent or hud)
  s:SetSize(size, size)
  s.size = size
  s.glow = s:CreateTexture(nil, "BACKGROUND")
  s.glow:SetPoint("TOPLEFT", -2, 2)
  s.glow:SetPoint("BOTTOMRIGHT", 2, -2)
  s.glow:SetColorTexture(1, 1, 1, 1)
  s.glow:Hide()
  s.icon = s:CreateTexture(nil, "ARTWORK")
  s.icon:SetAllPoints()
  s.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  s.cd = CreateFrame("Cooldown", nil, s, "CooldownFrameTemplate")
  s.cd:SetAllPoints()
  s.cd:SetDrawEdge(false)
  if s.cd.SetHideCountdownNumbers then s.cd:SetHideCountdownNumbers(false) end
  hud.fitCountdown(s.cd, size)
  s.count = s:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  s.count:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", -1, 1)
  s.label = s:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  s.label:SetPoint("TOP", s, "BOTTOM", 0, -1)
  s.labelW = size + 14
  s.label:SetWidth(s.labelW)
  s.label:SetWordWrap(false)
  s.note = s:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  s.note:SetPoint("BOTTOM", s, "TOP", 0, 2)
  s.note:SetTextColor(0.4, 1, 0.5)
  s:Hide()
  return s
end

local ICON, GAP, MAXSLOTS = 34, 6, 30   -- DevilHUD custom: expanded pool up to 30 slots per row
local MAXROW = 30
local function maxTop()
  local v = db and tonumber(db.maxTop)
  if not v then return 12 end
  return math.max(4, math.min(MAXSLOTS, math.floor(v + 0.5)))
end
local function maxBot()
  local v = db and tonumber(db.maxBot)
  if not v then return 14 end
  return math.max(4, math.min(MAXROW, math.floor(v + 0.5)))
end
local SMALL = 26
local SMALL_LABEL_GAP = 18   -- label width (SMALL + 14) plus 4 px between labels, less SMALL
-- 2.4.0, his catch on the hero shot: Blizzard draws the cooldown numbers at one size, so "56m"
-- on a small icon spilled past both edges. The numbers get a font sized to the icon: three
-- quarters of the stock size on the small row, never bigger than stock. Same face and outline.
-- 2.4.0, his (2026-10-09): "use innervates font for everything, boom theres our fix. unfortunately simple but it
-- works". Every name under an icon is drawn at one size: the size "Innervate" needs to fit a bottom-row name box
-- (SMALL + 14) at default spacing. Found once per font (face, stock size, outline) by measuring for real, stepping
-- down 0.2 at a time - the font snaps to whole pixel sizes, so width is not linear in size (his game: "Omen CD"
-- 52 at 10, 45 at 7.6, 39.7 at 7.4) - never below 70%. A name still too long ends in "...", and widening the
-- spacing gives it room. Measured on a string of our own anchored only to UIParent: on Forever a width read through
-- the HUD's anchor chain can come back secret (memory wow_secret_anchoring_geometry). The per-name shrinking it
-- replaces (a1b9b71) is in dev\DevilHUD.lua.pre-uniformlabel-2026-10-09.bak.
-- Then the hero shot showed "Omen..." still cut ("Omen CD" is wider than "Innervate" at one size); his: "we have
-- longer words that sounds like its shortened by mistake". So the one size is the smallest that fits EVERY default
-- name in its own box at default spacing (top row ICON + 14, bottom row SMALL + 14): no stock name ends in "...".
hud.labelSizes = {}
-- The largest whole-pixel size (WoW draws whole pixels: 7.5 drew as 8) at which `text` is not cut in a `box`-wide
-- name. His /run, 2026-10-09: the shared size came out 7.5, drawn at 8, where "Omen-CD" is 45.8 wide in its 40 box
-- ("box 40 true"): the old estimate-then-step skipped Omen-CD (its first guess fell under the floor) and its 2 px
-- margin only guessed at WoW's cut-off (his: "your scaling cut off measures the generated images, character limit
-- is on the text box"). So the ruler is given the name's own box and asked the box's own rule, IsTruncated, at
-- each whole size down to `floor` of stock. Not cut at any size: stock, and it ends in "...".
hud.labelSize = function(file, px, flags, text, box, floor)
  text, box, floor = text or "Innervate", box or SMALL + 14, floor or 0.6
  local key = table.concat({ tostring(file), tostring(px), tostring(flags), text, box, floor }, "|")
  if hud.labelSizes[key] then return hud.labelSizes[key] end
  local size = px
  pcall(function()
    local r = hud.labelRuler
    if not r then
      local h = CreateFrame("Frame", nil, UIParent)
      h:SetSize(1, 1); h:SetPoint("CENTER"); h:SetAlpha(0)
      r = h:CreateFontString(nil, "OVERLAY")
      r:SetPoint("CENTER", h, "CENTER")
      r:SetWordWrap(false)
      hud.labelRuler = r
    end
    r:SetWidth(box)
    local function cut(sz)
      r:SetFont(file, sz, flags)
      r:SetText(text)
      local t = r.IsTruncated and r:IsTruncated()
      if t ~= nil and not (issecretvalue and issecretvalue(t)) then return t end
      local w = r:GetStringWidth()   -- no IsTruncated: the drawn width, with a pixel to spare
      if w == nil or (issecretvalue and issecretvalue(w)) then return nil end
      return w > box - 1
    end
    local first = cut(px)
    if first ~= true then return end   -- fits at stock, or unreadable: keep stock
    for sz = math.floor(px + 0.5) - 1, math.ceil(px * floor - 0.001), -1 do
      local c = cut(sz)
      if c == nil then return end
      if not c then size = sz; return end
    end
  end)
  hud.labelSizes[key] = size
  return size
end
-- The name under an icon: its short label, or the spell's first word; Clearcasting (fitOwn) keeps its whole name.
hud.labelText = function(def)
  if def.user then return hud.userLabel(def) end   -- F step 2: an item's or macro's, the client's own words
  local en = def.fitOwn and def.name or def.short or (def.name:gsub(" %(Feral%)", ""):gsub("^(%w+).*", "%1"))
  -- 2.4.10: the names under the icons follow the game's language as a whole, since only the game can name its spells
  -- in its language: in English (his labels) unless the HUD speaks the game's own language. Then a spell takes the
  -- game's name and an item slot the HUD's word (his: "language breaks the spells": German picked on an English client
  -- mixed the two, and a short label that is also a menu word took the menu's translation, Arcane Shot's "Arcane").
  if LOC.lang == "en" or LOC.lang ~= LOC.game() then return en end
  if def.kind == "item" or not def.name then return T(en) end
  local n = LOC.loc(def.name)
  if n ~= def.name then return n end                      -- a name the game has
  return T(en)                                            -- else the HUD's word (a totem or poison slot's own)
end
-- 2.4.0, his (2026-10-09): "ok it was 10px how many is it now" / "then thats our adjuster, please add a font
-- dropdown with 7-10 px". The names' size is the player's pick (db.nameSize, 7-10, default 7: the size the
-- every-name fit found in his client, af52b29). A larger pick can end a long name in "..."; spacing widens
-- the boxes. The automatic every-name fit it replaces is in dev\DevilHUD.lua.pre-namesize-2026-10-09.bak.
hud.nameSize = function() return math.max(7, math.min(10, tonumber(db and db.nameSize) or 7)) end
hud.fitLabel = function(s)
  local fs = s.label
  pcall(function()
    local file, px, flags = fs:GetFont()
    if not file then return end
    if not s.labelStock then s.labelStock = { file, px } end
    file, px = s.labelStock[1], s.labelStock[2]
    -- 2.4.0, his: "could we just put clearcasting in smaller font, fuck it honestly. its probably still readable".
    -- Clearcasting (fitOwn) keeps its full name at its own size, fitted to its own box, down to half size.
    if s.fitOwn then fs:SetFont(file, math.min(hud.nameSize(), hud.labelSize(file, px, flags, fs:GetText() or "", s.labelW or (s.size or SMALL) + 14, 0.5)), flags)
    else fs:SetFont(file, hud.nameSize(), flags) end
  end)
end
hud.cdFonts = {}
hud.fitCountdown = function(cd, size)
  pcall(function()   -- all inside: a client without these methods just keeps the stock numbers
    if not (cd.SetCountdownFont and cd.GetCountdownFontString) then return end
    local name = "DevilHUDCountdown" .. size
    if not hud.cdFonts[size] then
      local file, px, flags = cd:GetCountdownFontString():GetFont()
      if not file or not px then return end
      CreateFont(name):SetFont(file, math.min(px, math.floor(px * 0.75 * size / SMALL + 0.5)), flags)
      hud.cdFonts[size] = true
    end
    cd:SetCountdownFont(name)
  end)
end
hud.makeSlot, hud.CLASS = makeSlot, "DRUID"
local slots, rowSlots = {}, {}
hud.rangeLists = { slots, rowSlots }   -- 2.5.3: the range ticker's
for i = 1, MAXSLOTS do slots[i] = makeSlot(ICON) end
for i = 1, 30 do rowSlots[i] = makeSlot(SMALL) end   -- DevilHUD custom: expanded bottom row pool up to 30
slots.piece, rowSlots.piece = "top", "bottom"   -- each row's edit-mode piece (2026-12-17: G and slots read it)

local warnText = hud:CreateFontString(nil, "OVERLAY", "GameFontNormal")
warnText:SetPoint("BOTTOM", hud, "BOTTOM", 0, 2)
warnText:SetTextColor(1, 0.35, 0.3)

---------------------------------------------------------------------------------------------
-- Themes (1.5.0). "plain" is the original bare-bones look. "smooth" keeps every size and
-- position and changes only the finish: satin bars with a glass sheen in a black-and-steel
-- rim, a bevelled steel frame on each icon (1.7.0, his ask: "nicer borders on the spell
-- boxes"), soft halos for icon glows, and outlined text. The feathered backing panel is off (his call: "not so much the tinting in
-- the background") but kept for a theme that wants it. Its textures ship in media\
-- (made by dev\make_theme_media.py). /devilhud theme plain|smooth switches live.
---------------------------------------------------------------------------------------------
local THEMES, theme = {
  plain = {
    barTex = "Interface\\TargetingFrame\\UI-StatusBar", barBack = { 0, 0, 0, 0.6 },
    reachFrame = 2, reachGlow = 2,   -- 2026-12-05 vertical spacing: no frame; a lit glow is a solid 2-unit border
    -- 2026-12-06 [B] Compact's icon spacing per row, his values ("smooth/radiant/forged are 5 top 5 bottom spacing, plain
    -- is top 0 bottom 2")
    compactRows = { top = 0, bottom = 2 },
  },
  smooth = {
    barTex = MEDIA .. "Smooth_BarFill", barBack = { 0.02, 0.02, 0.03, 0.8 }, barEdge = true,
    barGloss = MEDIA .. "Smooth_BarGloss",
    glowTex = MEDIA .. "Smooth_Glow", glowPad = 12, iconFrame = MEDIA .. "Smooth_IconBorder",
    outline = true, panel = false,
    comboAura = true,   -- 1.16.0, his call: the radiating aura at four and five in smooth too
    -- 2026-12-05 vertical spacing: what the theme draws past an icon (its frame; a lit glow) and past the bars (their
    -- rim), measured in the mock. At the tight end the frames stay 1 apart and a lit glow may run onto the next part
    -- (fitFrames: his pick T, 2026-12-02, "id say T. being some of the other huds use 3 rows of bars"). Radiant and
    -- Forged inherit it.
    reachFrame = 3, reachGlow = 8.5, reachBars = 2, fitFrames = true,
    -- 2026-12-06 [B] Compact's icon spacing per row, his values ("smooth/radiant/forged are 5 top 5 bottom spacing, plain
    -- is top 0 bottom 2"); Radiant and Forged inherit it
    compactRows = { top = 5, bottom = 5 },
  },
}
-- "radiant" (1.10.0) is smooth plus the proc-style gold highlight on the combo row at five
-- points. Smooth keeps its plain gold halo: his call, "it would be a shame to lose it".
-- 1.11.0, his ask ("use more blizzard art rather than just bare trim"): radiant's bars are
-- Blizzard's own. The frame and backing are Forever's cast bar (ui-castingbar-frame and
-- -background, anchored as CastingBarFrame.xml anchors them); the fills are the player
-- frame's own energy, rage and mana bars; the combo row fills with the cast bar's gold.
-- Every one is loaded by Forever's own UI (Mainline family files in the forever branch).
THEMES.radiant = setmetatable({
  comboProc = true, barEdge = false, barGloss = false,
  reachBars = 0,   -- 2026-12-05 vertical spacing: the cast bar frame draws nothing past the bars
  frameAtlas = "ui-castingbar-frame", backAtlas = "ui-castingbar-background",
  -- 2.4.6: the player frame's fills are off (kept here, unused, as fillAtlasOff). Their art has a dark bevel painted
  -- into its edges (1 of 10 px top and bottom, 2 of 124 at the ends), so on our bars the bright part sat inside its
  -- frame; his look, 2026-10-18: "the energy mana and rage bars are just slightly undersized for their frames". They
  -- now wear the theme's own fill, tinted by type, as the health bar does (his pick of the two ways: "lets do a").
  -- A StatusBar resizes its fill on every update, so the bevel could not be cropped off in place.
  fillAtlasOff = { [0] = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana", [1] = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Rage",
    [3] = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Energy" },
  -- mana keeps the art's blue (his: "can we use the same blue as before?"): its mean colour, (6, 84, 191), over the
  -- flat fill's 82% mean (dev: measured from Forever's copy of atlas file 4631591); rage likewise, (205, 39, 24) (his:
  -- "rage seems kind of pink too. can we do the old rage bar color?")
  -- then 15% darker, (0.98, 0.18, 0.12) -> (0.83, 0.15, 0.10) (his: "energy is fine. make the rage darker")
  -- energy: smooth's yellow 15% darker (his: "keep cat darker tho", "this looks good too")
  -- health: POWER_COLOR's red 15% darker, a look he asked for ("can we make the health bar darker... i just want to see")
  fillColor = { [0] = { 0.03, 0.40, 0.91 }, [1] = { 0.83, 0.15, 0.10 }, [3] = { 0.85, 0.72, 0.17 },
                health = { 0.64, 0.07, 0.07 }, healthGreen = { 0.085, 0.64, 0.085 } },   -- 2.4.9: the green, 15% darker as the red is
  comboAtlas = "ui-castingbar-filling-standard",
  -- 1.12.0, his ask: "an actual gold shimmer trim around the bar when you hit 4 combo
  -- points and 5 points, 4 points would be transparent, 5 would be solid". The trim is the
  -- gold outline Forever's cast bar flashes on a finished cast, laid over the frame.
  comboTrim = "ui-castingbar-full-glow-standard",
}, { __index = THEMES.smooth })
-- "wildshape" (2.1.0, his ask): radiant's bars inside living trim that follows the form.
-- It first wore smooth's bars; his call after seeing both: "Wild radiant is the new default,
-- plain and smooth remain options, radiant and wildshape go, wild radiant is renamed to
-- Wildshape". So radiant stayed only as wildshape's base. 2.4.0, his ask (2026-10-08): "i want to restore
-- radiant as a theme option" - radiant is a choice again (wildshape's bars and gold, without the trim).
-- Cat and bear wear their own sets, Moonkin Form the balance set, every other form and no
-- form the resto set. No mode label in this theme (his rule). Art from his Claude cloud
-- session, polished locally (WoWAddonDev branch wildshape-polish, dev\theme_wildshape\v4);
-- placement is hudkit.py's, shifted 2 px up because the top bar sits at 16 here, not 18.
-- 2026-12-06 [B]: his values from the HUD Tuner (dev), Wildshape: rows 3.5, warning line 0; then "Vertical slider is
-- good now". A theme's fit = { rows, warn, bars } sets that gap outright (hud.fitGap); unset ones are measured.
THEMES.wildshape = setmetatable({ wildshape = true, noLabel = true, fit = { rows = 3.5, warn = 0 } }, { __index = THEMES.radiant })
-- Every theme name ever saved, mapped to the one it means now. A player can pick a name that
-- maps to itself; retired names (radiant, wildradiant) land on wildshape. One table, not two:
-- the main chunk sits at WoW's (Lua 5.1) limit of 200 locals.
-- Forged Iron (2026-11-06), his pick of three mock-ups, thinned at his "too thick for boarders": smooth's sizes and
-- halos in riveted iron with ember seams; the bars sit in an iron housing (hud.forgeBuild), the icons in thin iron frames.
THEMES.forged = setmetatable({ barTex = MEDIA .. "Forged_BarFill", barGloss = false, forge = true, stackOut = 5, reachFrame = 2.5, reachBars = 5,   -- (the housing; 2026-12-05)
  iconFrame = MEDIA .. "Forged_IconBorder", iconOut = 2.5, rimColor = { 0.30, 0.13, 0.05, 1 }, edgeColor = { 0.02, 0.02, 0.02, 1 },
  barBack = { 0.04, 0.035, 0.03, 0.92 } }, { __index = THEMES.smooth })
local THEME_NAME = { plain = "plain", smooth = "smooth", wildshape = "wildshape",
  radiant = "radiant", wildradiant = "wildshape" }
THEME_NAME.forged = "forged"
theme = THEMES.plain   -- until the saved choice loads

local WS = MEDIA .. "wildshape\\"
local WS_TOP = 16                                          -- the top bar's top edge
local WS_MID = { cat = 22, bear = 13.5, resto = 7, balance = 7,     -- caps' centre below it
  nightelf = 7, tauren = 7, skyborne = 7 }                        -- the race trims: resto's geometry
local wsArt = {
  glowL = hud:CreateTexture(nil, "BACKGROUND", nil, 1),
  glowR = hud:CreateTexture(nil, "BACKGROUND", nil, 1),
  hang = hud:CreateTexture(nil, "BACKGROUND", nil, 3),
  capL = hud:CreateTexture(nil, "BORDER", nil, 0),
  capR = hud:CreateTexture(nil, "BORDER", nil, 0),
}
local wsEdges = {}
for i = 1, 4 do wsEdges[i] = hud:CreateTexture(nil, "BACKGROUND", nil, 2) end
wsArt.glowL:SetBlendMode("ADD"); wsArt.glowR:SetBlendMode("ADD")
hud.wsArt, hud.wsEdges = wsArt, wsEdges   -- 2.3.0: Wildshape_Anim.lua moves them
-- The top vine is drawn over the bars' fill and frames; its art is clear of the numbers.
local wsTop = CreateFrame("Frame", nil, hud)
wsTop:SetAllPoints(hud)
wsTop:SetFrameLevel((bar:GetFrameLevel() or 1) + 3)   -- 2026-12-08: was + 1; the incoming heals and the bar's top layer take + 1, + 2 (hud.healBuild)
wsArt.vine = wsTop:CreateTexture(nil, "ARTWORK")

local function wsPut(t, file, x, y, w, h)
  t:SetTexture(file); t:SetTexCoord(0, 1, 0, 1)
  t:ClearAllPoints(); t:SetPoint("TOPLEFT", hud, "TOPLEFT", x, -y); t:SetSize(w, h); t:Show()
end

-- /devilhud preview moonkin: the balance set without Moonkin Form (for screenshots, and to
-- see the look before the form is learned). Moonkin is no HUD mode of its own, so caster
-- mode with the balance trim is exactly what the form shows. Not saved. Kept on the hud
-- frame, not in a local: the main chunk is at WoW's (Lua 5.1) limit of 200 locals.
local function wsFormArt()
  if hud.wsPreview then return hud.wsPreview end
  if hud.modeKey == "balance" then return "balance" end   -- 2.1.9: balance on, in caster form
  local id = GetShapeshiftFormID and GetShapeshiftFormID() or 0
  if id == 1 then return "cat" end
  if id == 5 or id == 8 then return "bear" end
  if id == 31 then return "balance" end
  if hud.modeKey == "healer" then return "resto" end      -- healers keep the resto trim
  local pick = db.casterArt
  if pick and pick ~= "auto" then return pick end
  return hud.wsRaceArt() or "resto"
end

-- 2.4.0: caster form while leveling wears the player's race (his call, 2026-10-08: "either we go
-- with some default druid esque hud or race based huds, tauren nightelf and skybourne"). Static art,
-- no animation ("the racial huds wouldnt need to be animated per say"). Forever's Skyborne race
-- token is unverified, so it matches loosely; an unknown race keeps resto. Fields on hud, not
-- locals: the main chunk is at Lua 5.1's limit of 200.
function hud.wsRaceArt()
  local _, tok = UnitRace("player")
  tok = type(tok) == "string" and tok:lower() or ""
  if tok == "nightelf" then return "nightelf" end
  if tok == "tauren" then return "tauren" end
  if tok:find("sky", 1, true) or tok:find("highborn", 1, true) then return "skyborne" end
end
hud.wsPreviewArt = { moonkin = "balance", nightelf = "nightelf", tauren = "tauren", skyborne = "skyborne" }
-- His catch, 2026-10-08: "just the bottom bars leave that little air gap ... and correct it on the resto bar
-- after". The sill strip moves up by this much (UI units); the race caps' own sill ends are lifted to match
-- in their art (dev\theme_race, the 1.5x stretch with RACE_GAP 2.6).
hud.wsSillLift = { resto = 2.25, nightelf = 2.6, tauren = 2.6, skyborne = 2.6 }
-- 2.4.3: the forms whose trim is still files of ours. Cat, bear, resto and balance are drawn from the game's own
-- textures (Wildshape_Runtime.lua) and their baked pictures no longer ship (his principle, 2026-10-12).
hud.wsFiles = { nightelf = true, tauren = true, skyborne = true }

-- The art hangs the icon row 14 px under the stack (hudkit's icons_y). The other themes keep
-- the row fixed at 58 (70 with combo), which leaves caster and moonkin, one bar tall, with
-- the hang 14 px too high over the icons; hud.wsLift raises both rows to meet it there.
-- hud.wsRelayout, set once buildSlots exists, re-lays both rows for the given combo state.
-- (Fields on hud, not locals: the main chunk is at Lua 5.1's limit of 200.)
hud.wsLift = 0

-- Places (or hides) the art. Re-anchors only when the form or the bar stack changes.
local wsKey = false
local function wildshapeArt(combo, mana)
  -- 2.4.6, his: "make the arts hideable for each form" (edit mode's Art box)
  local form = theme.wildshape and not hud.barHidden("art") and wsFormArt() or nil
  hud.wsForm = form   -- 2026-12-06: the vertical spacing fits the bars to this form's rim (hud.barsReach)
  local key = form and (form .. (combo and "+c" or "") .. (mana and "+m" or "") .. "+h" .. hud.hpShift .. "+s" .. hud.stackBottom .. "+r" .. hud.rowShift) or nil
  if key == wsKey then return end
  wsKey = key
  if hud.placeWarn and hud.setups then hud.placeWarn() end
  -- 2.4.6: the stack's bottom edge from hud.placeStack (health, hidden bars), mana added when it shows
  local bottom = hud.stackBottom + (mana and hud.manaStep or 0)
  local lift = form and math.max(0, (combo and 70 or 58) + hud.rowShift - (bottom + 14)) or 0
  if lift ~= hud.wsLift then
    hud.wsLift = lift
    if hud.wsRelayout then hud.wsRelayout(combo) end
    if hud.setups and hud.setups.hold() then hud.applyLayout(true) end   -- (Centered UI: the icons stay, the bars move)
  end
  -- 2.5.0: Action bar mode's pass over every form wants only the rows' lift; the art is drawn for the form you're in
  if hud.bar and hud.bar.capturing then wsKey = false; return end
  if not form then
    for _, t in pairs(wsArt) do t:Hide() end
    for _, t in ipairs(wsEdges) do t:Hide() end
    if hud.wsRuntime then hud.wsRuntime(nil) end
    if hud.wsAnim then hud.wsAnim(nil) end
    return
  end
  local mid, f = WS_TOP + WS_MID[form], WS .. form .. "_"
  -- 2026-10-12: cat, bear, resto and balance are drawn from the game's own textures (Wildshape_Runtime.lua). They
  -- ship no files (2.4.3), so a build the client refused leaves no trim for that form, and no motion.
  if not hud.wsFiles[form] then
    local drawn = hud.wsRuntime and hud.wsRuntime(form, mid, WS_TOP - 35, bottom + 2 - (hud.wsSillLift[form] or 0), hud.hpShift)
    for _, t in pairs(wsArt) do t:Hide() end
    for _, t in ipairs(wsEdges) do t:Hide() end
    if hud.wsAnim then hud.wsAnim(drawn and form or nil, mid, f, WS_TOP - 35, bottom) end
    return
  end
  if hud.wsRuntime then hud.wsRuntime(nil) end              -- a race trim: put away the form drawn before
  wsPut(wsArt.glowL, f .. "glow", -66, mid - 64, 128, 128)
  wsPut(wsArt.glowR, f .. "glow", 298, mid - 64, 128, 128); wsArt.glowR:SetTexCoord(1, 0, 0, 1)
  -- 2.4.6: with the health bar the posts are 14 longer, so their feet stay on the lowered trim (dev\make_tail_masks.py,
  -- LENGTHEN; his: "small copy pastes and blending")
  local hp = hud.hpShift > 0 and "_hp" or ""
  wsPut(wsArt.capL, f .. "cap_left" .. hp, -66, mid - 64, 128, 128)
  wsPut(wsArt.capR, f .. "cap_right" .. hp, 298, mid - 64, 128, 128)
  wsPut(wsArt.vine, f .. "vine_top", 30, WS_TOP - 35, 300, 38)
  -- 2.1.13: no pendant. Each form's *_hang art hung from the bar's centre straight through the
  -- top row; 2.1.12 opened a gap to show them and his call after seeing it was "get rid of them
  -- for now. and remove the gap". The gap build is dev\DevilHUD.lua.2.1.12-hanggap-variant-2026-10-06.bak.
  wsArt.hang:Hide()
  for i = 1, 4 do                                          -- 96-wide tiles, flipped
    local w = math.min(96, 300 - (i - 1) * 96)
    wsPut(wsEdges[i], f .. "edge", 30 + (i - 1) * 96, bottom + 2 - (hud.wsSillLift[form] or 0), w, 12)
    wsEdges[i]:SetTexCoord(0, w / 96, 1, 0)
  end
  if hud.wsAnim then hud.wsAnim(form, mid, f, WS_TOP - 35, bottom) end   -- 2.3.0: the motion (Wildshape_Anim.lua)
end

-- A bar's fill for a power type in the current theme: Blizzard's own art where the theme
-- names one (drawn untinted), otherwise the theme's texture tinted by type.
local POWER_COLOR = { [3] = { 1, 0.85, 0.2 }, [1] = { 0.9, 0.25, 0.2 }, [0] = { 0.3, 0.55, 1 }, health = { 0.75, 0.08, 0.08 }, healthGreen = { 0.10, 0.75, 0.10 } }   -- 2.4.6, his: "Im used to a red health bar from classic. Lets try red"; deeper than rage so bear's two bars part
local function paintBar(b, ptype)
  -- 2.4.9: Korbraga's ask (2026-11-08): "is there any way of changing the color of the HP bar? Personally prefer the
  -- green and it contrasts better against the red rage bar when in Bear form" (/x healthcolor, the menu's Green box)
  if ptype == "health" and db and db.hpGreen then ptype = "healthGreen" end
  local atlas = theme and theme.fillAtlas and theme.fillAtlas[ptype]
  local tex = atlas or theme.barTex
  if b.fillKey ~= tex then b:SetStatusBarTexture(tex); b.fillKey = tex end
  if atlas then b:SetStatusBarColor(1, 1, 1)
  else local c = theme.fillColor and theme.fillColor[ptype] or POWER_COLOR[ptype] or POWER_COLOR[0]; b:SetStatusBarColor(c[1], c[2], c[3]) end
end

local panel = hud:CreateTexture(nil, "BACKGROUND", nil, -8)
panel:SetPoint("TOPLEFT", hud, "TOPLEFT", -14, 10)
panel:SetPoint("BOTTOMRIGHT", hud, "BOTTOMRIGHT", 14, -10)
panel:SetTexture(MEDIA .. "Smooth_Panel")
panel:SetVertexColor(0, 0, 0, 0.5)
panel:Hide()

-- 2026-11-20 [C]: energy's own thin bar, under mana in Bear Form (hud.energyPlace). Made after the other bars.
hud.energyBar = makeBar(11)
hud.energyBar.text:SetFontObject(_G.SystemFont_Tiny or GameFontHighlightSmall)
hud.energyBar:Hide()
for _, b in ipairs({ bar, manaBar, comboBar, hpBar, hud.energyBar }) do
  b.edge = b:CreateTexture(nil, "BACKGROUND", nil, -2)   -- black outline
  b.edge:SetPoint("TOPLEFT", -2, 2)
  b.edge:SetPoint("BOTTOMRIGHT", 2, -2)
  b.edge:SetColorTexture(0, 0, 0, 0.95)
  b.edge:Hide()
  b.rim = b:CreateTexture(nil, "BACKGROUND", nil, -1)    -- steel line inside it
  b.rim:SetPoint("TOPLEFT", -1, 1)
  b.rim:SetPoint("BOTTOMRIGHT", 1, -1)
  b.rim:SetColorTexture(0.42, 0.42, 0.45, 1)
  b.rim:Hide()
  b.gloss = b:CreateTexture(nil, "OVERLAY", nil, -8)     -- under the numbers
  b.gloss:SetAllPoints()
  b.gloss:Hide()
  b.frame = b:CreateTexture(nil, "OVERLAY", nil, -7)     -- a theme's bar frame art
  b.frame:SetPoint("TOPLEFT", -2, 2)
  b.frame:SetPoint("BOTTOMRIGHT", 2, -2)
  b.frame:Hide()
end

-- Forged Iron (2026-11-06): a riveted iron housing round the bar stack, cut into pieces (media\Forged_*) so it fits any
-- stack: corners, edges and a plate that shows, ember-lit, in the gaps between the bars. It follows the top and bottom
-- bar shown, so it re-fits whenever a bar shows or hides. Built in a function: the main chunk's local budget is spent.
hud.forgeBuild = function()
  local F = {}
  local function piece(path, sub)
    local t = hud:CreateTexture(nil, "BACKGROUND", nil, sub)
    t:SetTexture(path); t:Hide(); F[#F + 1] = t
    return t
  end
  local plate = piece(MEDIA .. "Forged_Plate", -7)
  local tl, tr, bl, br = piece(MEDIA .. "Forged_Corner_TL", -6), piece(MEDIA .. "Forged_Corner_TR", -6), piece(MEDIA .. "Forged_Corner_BL", -6), piece(MEDIA .. "Forged_Corner_BR", -6)
  local et, eb, el, er = piece(MEDIA .. "Forged_Edge_T", -6), piece(MEDIA .. "Forged_Edge_B", -6), piece(MEDIA .. "Forged_Edge_L", -6), piece(MEDIA .. "Forged_Edge_R", -6)
  local order = { hpBar, bar, comboBar, manaBar, hud.energyBar }   -- top to bottom, as placeStack stacks them
  hud.forgeFit = function()
    local top, bot
    if theme and theme.forge then
      for _, b in ipairs(order) do if b:IsShown() then top = top or b; bot = b end end
    end
    if not top then for _, t in ipairs(F) do t:Hide() end return end
    local o = theme.stackOut
    for _, t in ipairs(F) do t:ClearAllPoints() end
    plate:SetPoint("TOPLEFT", top, "TOPLEFT"); plate:SetPoint("BOTTOMRIGHT", bot, "BOTTOMRIGHT")
    tl:SetPoint("BOTTOMRIGHT", top, "TOPLEFT"); tl:SetSize(o, o)
    tr:SetPoint("BOTTOMLEFT", top, "TOPRIGHT"); tr:SetSize(o, o)
    bl:SetPoint("TOPRIGHT", bot, "BOTTOMLEFT"); bl:SetSize(o, o)
    br:SetPoint("TOPLEFT", bot, "BOTTOMRIGHT"); br:SetSize(o, o)
    et:SetPoint("BOTTOMLEFT", top, "TOPLEFT"); et:SetPoint("BOTTOMRIGHT", top, "TOPRIGHT"); et:SetHeight(o)
    eb:SetPoint("TOPLEFT", bot, "BOTTOMLEFT"); eb:SetPoint("TOPRIGHT", bot, "BOTTOMRIGHT"); eb:SetHeight(o)
    el:SetPoint("TOPRIGHT", top, "TOPLEFT"); el:SetPoint("BOTTOMRIGHT", bot, "BOTTOMLEFT"); el:SetWidth(o)
    er:SetPoint("TOPLEFT", top, "TOPRIGHT"); er:SetPoint("BOTTOMLEFT", bot, "BOTTOMRIGHT"); er:SetWidth(o)
    for _, t in ipairs(F) do t:Show() end
  end
  for _, b in ipairs(order) do b:HookScript("OnShow", hud.forgeFit); b:HookScript("OnHide", hud.forgeFit) end
end
hud.forgeBuild()

-- Incoming heals on the health bar (2026-12-08 [B]). A DevilHUD player's ask (2026-11-29): "its possible to see in
-- the health bar how much are you going to be healed equal to the basic UI?"; his "Add it to these packs". Forever
-- keeps the amount secret, in a fight and out of it, so the HUD never reads it: the client's heal-prediction calculator
-- clamps it to the missing health, and a second StatusBar, its left edge on the health fill's right edge, takes it as
-- its value (HealBot's route; dev\heal_probe proved it in his client 2026-12-07, in dungeons and solo: "yep green bar
-- is seeing the heals"). Its colour is the health bar's own, see-through (his: "incoming heals should just be a
-- transparent shade of the like color. not green incoming heals on a red health bar"). The bar's numbers move to a
-- layer above it with the bar's frame art and sheen, so the heal sits in the frame as the fill does (his: "mesh the
-- incoming heals into the bar frame, it was popping out"); the layers over the bars (the vine, the trim, the ants,
-- the spark, the aura mirrors) went two levels up for it, in the order they had. Built in a function: the main
-- chunk's local budget is spent.
hud.healBuild = function()
  if not (CreateUnitHealPredictionCalculator and UnitGetDetailedHealPrediction) then return end
  local ok, calc = pcall(CreateUnitHealPredictionCalculator)
  if not ok or not calc then return end
  local clamp = Enum and Enum.UnitIncomingHealClampMode and Enum.UnitIncomingHealClampMode.MissingHealth
  if clamp ~= nil and calc.SetIncomingHealClampMode then pcall(calc.SetIncomingHealClampMode, calc, clamp) end
  if calc.SetIncomingHealOverflowPercent then pcall(calc.SetIncomingHealOverflowPercent, calc, 1) end
  local heal = CreateFrame("StatusBar", nil, hpBar)
  heal:SetFrameLevel((hpBar:GetFrameLevel() or 1) + 1)
  heal:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  heal.alpha = 0.45                                        -- how see-through the shade is
  heal:SetSize(hpBar:GetWidth(), hpBar:GetHeight())
  heal:SetMinMaxValues(0, 1)
  heal:SetValue(0)
  local top = CreateFrame("Frame", nil, hpBar)             -- the numbers, the frame art and the sheen, over the heal
  top:SetAllPoints(hpBar)
  top:SetFrameLevel((hpBar:GetFrameLevel() or 1) + 2)
  hpBar.text:SetParent(top); hpBar.frame:SetParent(top); hpBar.gloss:SetParent(top)
  hpBar:HookScript("OnSizeChanged", function(_, w, h) heal:SetSize(w, h) end)   -- Compact's width
  hud.healBar, hud.healTop = heal, top
  -- the theme's fill (paintBar's choice for health), and the anchor on the health fill's end
  local function sync()
    local fill = hpBar:GetStatusBarTexture()
    if heal.anchor ~= fill then
      heal:ClearAllPoints(); heal:SetPoint("TOPLEFT", fill, "TOPRIGHT"); heal.anchor = fill
    end
    if heal.texKey ~= hpBar.fillKey and hpBar.fillKey then   -- texKey, not fillKey: the dry runs count bars by fillKey
      heal:SetStatusBarTexture(hpBar.fillKey); heal.texKey = hpBar.fillKey
      heal.r = nil                                         -- the colour again on the new texture
    end
    local r, g, b = hpBar:GetStatusBarColor()              -- the health bar's colour (red, green, the theme's)
    if r and (r ~= heal.r or g ~= heal.g or b ~= heal.b) then
      heal.r, heal.g, heal.b = r, g, b
      heal:SetStatusBarColor(r, g, b, heal.alpha)
    end
  end
  local function draw()
    UnitGetDetailedHealPrediction("player", "player", calc)
    heal:SetMinMaxValues(0, calc:GetMaximumHealth())
    heal:SetValue((calc:GetIncomingHeals()))
  end
  -- every health redraw and every UNIT_HEAL_PREDICTION; nothing here compares or reads the amount
  hud.healUpdate = function()
    if not hpBar:IsShown() then return end
    sync()
    if not pcall(draw) then pcall(heal.SetValue, heal, 0) end
  end
end
hud.healBuild()

-- Mana cost on the power bar while a cast is under way (2026-12-16 [B]). His: "how about anticipating mana usage",
-- then "same as anticipating heals yes / i cast a spell it shows how much is about to be used from my bar". The game's
-- own player frame does it (Forever's PlayerFrame ManaCostPredictionBar, UnitFrameManaCostPredictionBars_Update): the
-- cost of the spell being cast, from UNIT_SPELLCAST_START and C_Spell.GetSpellPowerCost (which takes a secret spell
-- ID), gone when that cast ends. Instants spend at once and never show. The cast is known by its castBarID, which
-- Forever's docs mark never secret. The HUD never reads your mana or the cost: a second StatusBar, filling from its
-- right end, its right edge on the power fill's end, takes the power's maximum and the cost as they come, so the
-- client sizes it while they are secret too. It darkens the end of the fill to a see-through shade of the bar's own
-- colour, the incoming heals' look (his: "same as anticipating heals"). Any power the bar shows (a warrior's Slam
-- marks its rage). The bar's numbers, sheen and frame art, and the druid's shift marks, move to a layer above it, as
-- the health bar's did. Built in a function: the main chunk's local budget is spent.
hud.costBuild = function()
  local cost = CreateFrame("StatusBar", nil, bar)
  cost:SetFrameLevel((bar:GetFrameLevel() or 1) + 1)
  cost:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
  cost.alpha = 0.55                                        -- the fill under it shows at 45%, the heal shade's strength
  cost:SetStatusBarColor(0, 0, 0, cost.alpha)
  cost:SetReverseFill(true)                                -- it fills from its right end, the power fill's end
  cost:SetSize(bar:GetWidth(), bar:GetHeight())
  cost:SetMinMaxValues(0, 1)
  cost:SetValue(0)
  cost:Hide()
  local top = CreateFrame("Frame", nil, bar)               -- the numbers, the frame art and the sheen, over the cost
  top:SetAllPoints(bar)
  top:SetFrameLevel((bar:GetFrameLevel() or 1) + 2)
  bar.text:SetParent(top); bar.gain:SetParent(top); bar.frame:SetParent(top); bar.gloss:SetParent(top)
  bar.costTop = top                                        -- hud.shiftMarks draws the druid's marks on it
  bar:HookScript("OnSizeChanged", function(_, w, h) cost:SetSize(w, h) end)   -- Compact's width
  hud.costBar, hud.costTop = cost, top
  local cast = {}                                          -- the cast under way: castBarID, power type, cost, start
  hud.costCast = cast
  hud.costUpdate = function()
    local pt = plain(UnitPowerType("player"))
    local preview = (hud.edit and hud.edit.on and hud.edit.form) or hud.bmForce
    if not cast.on or preview or not bar:IsShown() or pt == nil or pt ~= cast.ptype
      or GetTime() - cast.at > 30 then                     -- a stop never heard: no cast takes 30 s
      cost:Hide()
      return
    end
    local fill = bar:GetStatusBarTexture()
    if cost.anchor ~= fill then
      cost:ClearAllPoints(); cost:SetPoint("TOPRIGHT", fill, "TOPRIGHT"); cost.anchor = fill
    end
    local ok = pcall(function()
      local mx = UnitPowerMax("player", pt)
      if not secret(mx) and (mx or 0) <= 0 then error("no pool") end
      cost:SetMinMaxValues(0, mx)
      cost:SetValue(cast.cost)
    end)
    if ok then cost:Show() else cost:Hide() end
  end
  local function costOf(spellID, pt)                       -- the cost in the bar's power, as the client hands it over
    local on, found                                        -- a flag: the cost itself may be secret, never compared
    pcall(function()
      for _, c in ipairs(C_Spell.GetSpellPowerCost(spellID) or {}) do
        local need, has = plain(c.requiredAuraID), plain(c.hasRequiredAura)
        if plain(c.type) == pt and (not need or need == 0 or has) then on, found = true, c.cost; return end
      end
    end)
    return on, found
  end
  local ev = CreateFrame("Frame")
  for _, e in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_INTERRUPTED",
                       "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_SUCCEEDED" }) do
    pcall(ev.RegisterUnitEvent, ev, e, "player")
  end
  ev:SetScript("OnEvent", function(_, event, _, _, spellID, x, y)
    local id = x                                           -- the castBarID; INTERRUPTED has interruptedBy first
    if event == "UNIT_SPELLCAST_INTERRUPTED" then id = y end
    if event == "UNIT_SPELLCAST_START" then
      local pt = plain(UnitPowerType("player"))
      cast.id, cast.ptype, cast.at = id, pt, GetTime()
      cast.on, cast.cost = false, nil
      if pt then cast.on, cast.cost = costOf(spellID, pt) end
    elseif cast.on then
      local mine = id ~= nil and cast.id ~= nil and id == cast.id
      local ends = event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_INTERRUPTED"
      if not (mine or (ends and (id == nil or cast.id == nil))) then return end   -- another cast's news
      cast.on, cast.id, cast.ptype, cast.cost = false, nil, nil, nil
    else
      return
    end
    hud.costUpdate()
  end)
end
hud.costBuild()

local allSlots = {}
for _, s in ipairs(slots) do allSlots[#allSlots + 1] = s end
for _, s in ipairs(rowSlots) do allSlots[#allSlots + 1] = s end
function hud.dressSlot(s)   -- 2026-12-20: the consumables bag's slots too
  s.edge = s:CreateTexture(nil, "BACKGROUND", nil, 1)
  s.edge:SetPoint("TOPLEFT", -1, 1)
  s.edge:SetPoint("BOTTOMRIGHT", 1, -1)
  s.edge:SetColorTexture(0, 0, 0, 1)
  s.edge:Hide()
  -- 2.2.0: the icon frame sits on its own layer, above Blizzard's mirrors (containers at the
  -- hud's level + 6 and + 7), so a mirrored icon wears the same frame.
  s.top = CreateFrame("Frame", nil, s)
  s.top:SetAllPoints()
  s.top:SetFrameLevel((s:GetFrameLevel() or 1) + 8)
  s.frame = s.top:CreateTexture(nil, "OVERLAY", nil, -1)
  s.frame:SetPoint("TOPLEFT", -3, 3)
  s.frame:SetPoint("BOTTOMRIGHT", 3, -3)
  s.frame:Hide()
  -- 2.5.0: the key set for this icon in Action bar mode, top right as on the action bars, above the cooldown sweep
  s.hotkey = s.top:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
  s.hotkey:SetPoint("TOPRIGHT", s, "TOPRIGHT", -1, -2)
  s.hotkey:SetJustifyH("RIGHT")
  s.hotkey:Hide()
end
for _, s in ipairs(allSlots) do hud.dressSlot(s) end

-- Every font string the HUD owns, with its original font, so outlining can be undone.
local fontStrings = { modeText, warnText, bar.text, bar.gain, manaBar.text, manaBar.gain, hpBar.text, hud.energyBar.text }
for _, s in ipairs(allSlots) do
  fontStrings[#fontStrings + 1] = s.count; fontStrings[#fontStrings + 1] = s.label; fontStrings[#fontStrings + 1] = s.note
end
local origFont = {}

-- 2.4.9: Korbraga's ask (2026-11-08): "Is it possible to hide the "Caster/Bear/Cat" text?" The menu's Show form name
-- box (/x formname); Wildshape never shows it (his rule).
function hud.applyLabel() modeText:SetShown(not theme.noLabel and (not db or db.formName ~= false)) end

-- a slot in the theme's finish: its glow, edge and frame (the consumables bag's slots too, 2026-12-20)
function hud.themeSlot(s)
  s.glow:ClearAllPoints()
  if theme.glowTex then
    s.glow:SetTexture(theme.glowTex)
    s.glow:SetBlendMode("ADD")
    s.glow:SetPoint("TOPLEFT", -theme.glowPad, theme.glowPad)
    s.glow:SetPoint("BOTTOMRIGHT", theme.glowPad, -theme.glowPad)
  else
    s.glow:SetColorTexture(1, 1, 1, 1)
    s.glow:SetBlendMode("BLEND")
    s.glow:SetPoint("TOPLEFT", -2, 2)
    s.glow:SetPoint("BOTTOMRIGHT", 2, -2)
  end
  s.edge:SetShown(theme.iconEdge and true or false)
  if theme.iconFrame then s.frame:SetTexture(theme.iconFrame); s.frame:Show() else s.frame:Hide() end
  local io = theme.iconOut or 3
  s.frame:ClearAllPoints(); s.frame:SetPoint("TOPLEFT", -io, io); s.frame:SetPoint("BOTTOMRIGHT", io, -io)
  -- His catch, 2026-10-08: "the words under each icon are eaten a little by the silver trim ... the words are
  -- uniformly framed to the icon and not the optional trim". The steel frame overhangs the icon by 3 px and
  -- draws above the label, so with a frame the label hangs from the frame's bottom edge, not the icon's.
  s.label:ClearAllPoints(); s.label:SetPoint("TOP", s, "BOTTOM", 0, theme.iconFrame and -((theme.iconOut or 3) + 1) or -1)
end
local function applyTheme(name)
  theme = THEMES[name] or THEMES.plain
  hud.hpNudge = theme.wildshape and 1 or 0                  -- 2.4.6: room under the vine for the health bar (his: "literally 1px lower not 4. it was a hair adjustment")
  panel:SetShown(theme.panel and true or false)
  hud.applyLabel()
  modeText:ClearAllPoints(); modeText:SetPoint("TOP", hud, "TOP", 0, -2 + (theme.stackOut or 0))
  wsKey = false                                            -- the next update re-places the art
  for _, b in ipairs({ bar, manaBar, comboBar, hpBar, hud.energyBar }) do
    b.fillKey = nil
    b.back:ClearAllPoints()
    if theme.backAtlas then
      b.back:SetAtlas(theme.backAtlas); b.back:SetVertexColor(1, 1, 1, 1)
      b.back:SetPoint("TOPLEFT", -1, 1); b.back:SetPoint("BOTTOMRIGHT", 1, -1)
    else
      local c = theme.barBack; b.back:SetColorTexture(c[1], c[2], c[3], c[4]); b.back:SetAllPoints()
    end
    if theme.frameAtlas then b.frame:SetAtlas(theme.frameAtlas); b.frame:Show() else b.frame:Hide() end
    b.edge:SetShown(theme.barEdge and true or false)
    b.rim:SetShown(theme.barEdge and true or false)
    local rc, ec = theme.rimColor or { 0.42, 0.42, 0.45, 1 }, theme.edgeColor or { 0, 0, 0, 0.95 }
    b.rim:SetColorTexture(rc[1], rc[2], rc[3], rc[4]); b.edge:SetColorTexture(ec[1], ec[2], ec[3], ec[4])
    if theme.barGloss then b.gloss:SetTexture(theme.barGloss); b.gloss:Show() else b.gloss:Hide() end
  end
  paintBar(manaBar, 0)
  paintBar(hpBar, "health")
  if theme.comboTrim then
    for _, t in ipairs({ comboBar.trim, comboBar.trim2 }) do
      t:SetAtlas(theme.comboTrim)
      if t.SetTextureSliceMargins then pcall(t.SetTextureSliceMargins, t, 6, 6, 6, 6) end
    end
  end
  comboBar.trim:Hide(); comboBar.trim2:Hide(); comboBar.glow:Hide(); comboBar.aura:Hide()
  local ct = theme.comboAtlas or theme.barTex
  comboBar:SetStatusBarTexture(ct); comboBar.fillKey = ct
  local cg = comboBar.glow
  cg:ClearAllPoints()
  if theme.glowTex then
    cg:SetTexture(theme.glowTex); cg:SetBlendMode("ADD")
    cg:SetPoint("TOPLEFT", -10, 10); cg:SetPoint("BOTTOMRIGHT", 10, -10)
  else
    cg:SetColorTexture(1, 1, 1, 1); cg:SetBlendMode("BLEND")
    cg:SetPoint("TOPLEFT", -2, 2); cg:SetPoint("BOTTOMRIGHT", 2, -2)
  end
  for _, s in ipairs(allSlots) do hud.themeSlot(s) end
  if hud.cons then hud.cons.dress() end   -- the consumables bag's icons follow the theme
  if hud.tui then hud.tui.dress() end   -- UI Mode (overhaul E, 2026-12-21 [B]): src\totalui.lua, its bars' icons too
  if hud.forgeFit then hud.forgeFit() end
  if hud.mirTheme then hud.mirTheme() end   -- 2.2.0: the mirrors' green rims follow the theme
  for _, fs in ipairs(fontStrings) do
    local ok, file, size, flags = pcall(fs.GetFont, fs)
    if ok and file then
      if not origFont[fs] then origFont[fs] = { file, size, flags } end
      local o = origFont[fs]
      pcall(fs.SetFont, fs, o[1], o[2], theme.outline and "OUTLINE" or o[3])
    end
  end
  for _, s in ipairs(slots) do hud.fitLabel(s) end      -- the reset above put long labels back to full size
  for _, s in ipairs(rowSlots) do hud.fitLabel(s) end
end

-- 2026-11-26 [B]: each icon row has its own spacing. A player on DevilHUD's page: "Is it possible to adjust the spacing
-- between the icons on the middle and bottom bars individually?"; his pick, "One slider per row". db.gapTop and
-- gapBottom; a row with none set follows db.gap, the one setting before this (and what /dhud gap N still sets for
-- every row), so nothing moves on update. Class HUD's core has the same, with the utility row.
hud.ROWGAP = { top = "gapTop", bottom = "gapBottom" }
function hud.rowGap(piece)
  local k = hud.ROWGAP[piece]
  -- 2026-12-06 [B], his: Compact "should lock in the top/bottom row spacing": while it is on, each row's is the theme's
  -- (theme.compactRows); your own stay saved, and come back with Compact off
  local cr = hud.compactOn() and theme.compactRows
  if cr and cr[piece] then return cr[piece] end
  return (db and (k and db[k] or db.gap)) or GAP
end
-- "/dhud gap top 4", "gap bottom -2": the row's piece and the number, or nil
function hud.gapRow(msg)
  local w, n = (msg or ""):lower():match("^%s*%S+%s+(%a+)%s+(%S+)")
  if not (w and hud.ROWGAP[w] and tonumber(n)) then return end
  return w, tonumber(n)
end

-- 2026-11-30 [B]: vertical spacing, one slider for the whole HUD (Class HUD's too). A player: "maybe you could add a
-- setting for the vertical spacing to make it a little more compact". His design, first for grimjaur (2026-11-12): "a
-- diagonal slider to pull the hud in and condense it ... we would use our current layout as the "end point""; now
-- vertical only (the rows have their own sideways spacing), and the names "simply vanish when their space is occupied,
-- naturally integrating all outcomes into one system". db.squeeze 0..1 (nil: 1, today's layout). Each socket's height
-- (E.tops) slides from today's toward its tight end (hud.tightH); the frame shrinks round its centre by what they
-- gave up.
function hud.squeezeK()
  local v = db and tonumber(db.squeeze)
  return v and math.max(0, math.min(1, v)) or 1
end
-- 2026-12-05 [B], his look at 0%: "at 0% spacing there is a gap between the top row of icons and the resource bars",
-- "plain only has conflicts because fitting is limited to our trimmed variants, plain was not considered yet", and
-- Wildshape "has some overlap". The tight end was each part plus 6, the bars counted with the stock mana row even
-- where nothing is drawn there (the main bar is mana, or the class has none): 19-21 units of nothing under the bars.
-- Now each part ends at what it draws (hud.contentH: the bars down to the last that shows) plus the theme's own gap
-- to the part under it (hud.fitGap). Wildshape's bars keep their height: the art hangs the top row 14 under them.
function hud.contentH()
  local mana = hud.manaDrawn   -- settled by update, after the layout pass (see there)
  if mana == nil then mana = hud.manaOn end
  local bars = (hud.stackBottom or 43) + (mana and hud.manaStep or 0) - 16
  return { bars = bars, top = ICON, bottom = SMALL }
end
-- 2026-12-06 [B], his look in game at the fit: "the only one with a gap still between the top row of icons and the
-- resource bars is wildshape". Wildshape's bars kept the art's full hang (14, from the pendants cut in 2.1.13). What hangs
-- under the bars is only the trim strip (12 tall, its top 2 - wsSillLift under them); how far each form's strip visibly
-- reaches below its top (alpha over 40 of 255; dev\vspace_fix_tools\ws_rim.py) is its rim. His 12-05 clip of the Night
-- Elf trim agrees (the purple rim ends 6.15 under the bars). So the race trims' top row comes up 3-5; cat, bear, resto
-- and balance (rims 10.3-12.9) stay at the hang.
hud.wsRimDepth = { nightelf = 6.75, tauren = 6.94, skyborne = 5.63, cat = 10.12, bear = 8.25, balance = 10.88, resto = 10.88 }
function hud.barsReach()   -- how far the bars, or the art under them, draw past the bars' bottom
  local f = theme.wildshape and hud.wsForm
  local d = f and hud.wsRimDepth[f]
  if d then return 2 - (hud.wsSillLift[f] or 0) + d end
  return theme.reachBars or 0
end
-- the room between a part and the next: neither one's frame on the other's, nor a lit glow on the other's icon
-- (fitFrames: on its frame)
function hud.fitGap(p, nxt)
  local k = (p == "bars" or nxt == "bars") and "bars" or (nxt == nil or nxt == "warn") and "warn" or "rows"
  local set = theme.fit and theme.fit[k]   -- 2026-12-06: a theme's own gap, his tuned values (THEMES.wildshape)
  if set then return set end
  local fr, gl = theme.reachFrame or 3, theme.reachGlow or 8.5
  if theme.fitFrames then gl = fr end
  local function reach(q)   -- a part's frame and glow reach (the bars: their rim or housing)
    if q == "bars" then local b = hud.barsReach(); return b, b end
    if q == "top" or q == "bottom" then return fr, gl end
    return 0, 0   -- the warning line, or nothing under the last part
  end
  local pf, pg = reach(p)
  local nf, ng = reach(nxt)
  return math.max(pg + nf, pf + ng) + 1
end
function hud.tightH(order)
  local c, t = hud.contentH(), {}
  local hang = theme.wildshape and not hud.barHidden("art") and not hud.wsRimDepth[hud.wsForm or ""]   -- 2026-12-06: a known form fits its rim
  for i, p in ipairs(order) do
    -- 2026-12-06: Wildshape draws the rows hud.wsLift over their sockets (the hang's 14), so the bars' socket keeps it
    local lift = p == "bars" and hud.wsLift or 0
    if c[p] and not (p == "bars" and hang) then t[p] = math.ceil(c[p] + hud.fitGap(p, order[i + 1]) + lift) end
  end
  return t
end
-- 2026-12-01 [B]: Compact, one box on the menu. His: "a clever option to help people who are lazy and dont want to
-- use edit", "a compact mode thats just a fixed size". Names off and the rows drawn in, one fixed look per theme: one
-- value "would look roomy in Plain and cramped in the glow themes" (his: "Absolutely. Nail on the head"), so each gap
-- comes from what the theme draws past its content (measured in the mock, UI units): reachFrame, an icon's frame;
-- reachGlow, a lit glow; reachBars, the bars' rim or housing round them. His pick of three looks, B: a lit glow reaches
-- the next part's frame, never its icon. Edit mode's Vertical spacing and Nametags wait while it is on.
-- 2026-12-06 [B]: the slider fit (12-05) took those gaps over for the slider's tight end (hud.fitGap, with his T rule as
-- fitFrames); his words at that look: "Vertical slider is good now. Compact checks out also". So Compact is now that
-- end, held (E.tops), with no gap code of its own.
-- 2026-12-02, his: "Wildshape should just not offer compact mode. it can be scaled down if they wish. We would have to
-- readapt the bars. Future update for sure." So never in Wildshape; db.compact stays for the other themes.
function hud.compactOn() return db and db.compact and not theme.wildshape and true or false end
-- A row's names hide while its socket is shorter than its icons and a name: the next part sits where they were
function hud.namesCovered(piece)
  if hud.compactOn() then return true end   -- 2026-12-01: Compact has no names
  if not piece or hud.squeezeK() >= 1 then return false end
  local E = hud.edit
  if E.pieceFloat(piece) then return false end   -- an unsocketed row has nothing under it
  local _, h = E.tops(E.stack())
  return h[piece] < (piece == "top" and ICON or SMALL) + hud.nameSize() + 6   -- a name, 1 px under its icon, and the next row's glow
end
-- 2026-12-05: a friend's name (Innervate, Oath of Light) sits 2 over its icon, under the part above. It hides where
-- the slider leaves it no room there (that part's frame or rim, and its names while they show), as names do. His
-- 12-02 shot: Innervate's "Test Player" lay over the top row at 0%.
hud.NOTE_H = 10   -- GameFontHighlightSmall
function hud.noteCovered(piece)
  if hud.compactOn() then return true end   -- Compact has no friend's names either (its 2026-12-02 rule)
  if not piece or hud.squeezeK() >= 1 then return false end
  local E = hud.edit
  if E.pieceFloat(piece) then return false end
  local order, prev = E.stack(), nil
  for i, p in ipairs(order) do if p == piece then prev = order[i - 1] end end
  if not prev or prev == "warn" then return false end   -- the warning line's socket never tightens
  local _, h = E.tops(order)
  local room = h[prev] - (hud.contentH()[prev] or 0) - (prev == "bars" and hud.wsLift or 0)   -- (Wildshape's rows sit wsLift up)
  local reach = prev == "bars" and hud.barsReach() or (theme.reachFrame or 3)
  local names = prev ~= "bars" and db.nametags ~= false and not hud.namesCovered(prev)
  return room < reach + (names and 1 + hud.nameSize() or 0) + 2 + hud.NOTE_H + 1
end

-- 2026-12-02 [B]: Compact is a small rectangle (his: "normalize the health bar to the length of the rest of the hud.
-- Were trying to make compact a small rectangle"). The bars take the width of the widest row that is socketed and
-- shown (layoutRow keeps each row's), never under COMPACT_BARS_MIN so the numbers fit, and the combo row's dividers
-- follow. Compact off: 300, as always.
hud.COMPACT_BARS_MIN = 150
function hud.fitBars()
  local w = 300
  if hud.compactOn() then
    local widest
    for _, list in ipairs({ slots, rowSlots }) do
      local p = list.piece
      if list.compactW and not barHidden(p) and not (hud.edit.pieceFloat and hud.edit.pieceFloat(p)) then
        widest = math.max(widest or 0, list.compactW)
      end
    end
    if widest then w = math.max(hud.COMPACT_BARS_MIN, math.floor(widest + 0.5)) end
  end
  if hud.barsW == w then return end
  hud.barsW = w
  for _, b in ipairs({ hpBar, bar, manaBar, comboBar, hud.energyBar }) do b:SetWidth(w) end
  for i, t in ipairs(comboBar.dividers) do
    t:ClearAllPoints()
    t:SetPoint("TOP", comboBar, "TOPLEFT", i * w / 5, 0)
    t:SetPoint("BOTTOM", comboBar, "BOTTOMLEFT", i * w / 5, 0)
  end
  if hud.forgeFit then hud.forgeFit() end
end

local function layoutRow(list, n, size, y, minGap)
  -- 2.1.17: a labelled row (minGap, at the default spacing) moves with the spacing setting by the
  -- same amount as the top row. His report: "the icon spacing only works for the 1 minute
  -- cooldown abilitys not the long cd ones". 2.1.19: no floor; tight settings overlap the
  -- labels, the player's call (as Bartender4 allows negative spacing). 2026-11-26: the row's own spacing.
  local set = hud.rowGap(list == slots and "top" or "bottom")
  local extra = math.max(0, set - GAP)   -- spacing beyond the default, given to the labels
  local GAP = minGap and (minGap + set - GAP) or set
  -- 2026-12-02: Compact has no labels, so a labelled row gives up their room: its own number, never closer than
  -- touching (a number picked to sit 2 apart with labels would overlap without them)
  if minGap and hud.compactOn() then GAP = math.max(set, 0) end
  -- 2.4.1: an unsocketed icon sits where it was left (its centre, container units); the row closes up around it
  local float, socketed = hud.iconFloat, 0
  local covered = hud.namesCovered(list == slots and "top" or "bottom")   -- 2026-11-30: vertical spacing
  local noteHid = hud.noteCovered(list == slots and "top" or "bottom")   -- 2026-12-05: a friend's name
  for i = 1, n do if not (float and float(list[i].def)) then socketed = socketed + 1 end end
  -- BUILD SLOTS (2026-12-17 [B]), his: "yes just essentially new action bars with invisible sockets that are visible in
  -- edit mode". A row is its number of slots wide (list.count, hud.arrange), each icon at its own slot (s.pos), so an
  -- icon that is hidden, taken off or not learned yet leaves a gap and nothing shifts. Without a count (an older caller)
  -- the icons close up, as before.
  local count = list.count or socketed
  local width = count * size + (count - 1) * GAP
  list.compactW = count > 0 and width or nil   -- 2026-12-02: Compact's bars take the widest row's width
  local left = -width / 2
  local bx, by = 0, 0
  if hud.layoutOff then bx, by = hud.layoutOff("bars") end
  list.rowY, list.rowSize = y, size   -- 2.4.1: an empty row still has a box there in edit mode
  local ox0, oy0 = hud.layoutRel(list.piece)
  list.rowX0, list.rowY0, list.rowW = left + ox0, y + oy0, count > 0 and width or nil   -- the row's box (E.fit)
  local j, used, drag = 0, {}, hud.edit and hud.edit.dragIcon
  for i = 1, n do
    local ox, oy = hud.layoutRel(list == slots and "top" or "bottom")
    local f = float and float(list[i].def)
    if not f then j = j + 1 end
    local p = (not f) and (list.count and list[i].pos or j)
    if p and list[i] ~= drag then used[p] = true end
    if list[i] ~= drag then   -- 2.4.1: an icon pulled out stays on the cursor
      local s = list[i]
      -- F (DevilHUD 2.5.0): where it goes, kept on the icon for Action bar mode, which puts its slot's button there
      if f then s.bmA, s.bmX, s.bmY = "CENTER", f[1] - bx, f[2] - by
      else s.bmA, s.bmX, s.bmY = "TOPLEFT", left + (p - 1) * (size + GAP) + ox, y + oy end
      s:ClearAllPoints()
      -- in Action bar mode the icon sits on its slot's button, so the two move together when a form changes in combat
      local b = hud.bar and hud.bar.anchor(list.piece, i)
      if b then s:SetPoint("CENTER", b, "CENTER")
      else s:SetPoint(s.bmA, hud, "TOP", s.bmX, s.bmY) end
    end
    -- 2.4.0, his: "make the words actually respond to their available space like if they increase icon
    -- spacing it shows the full words". A label is its stock width at the default spacing and widens
    -- by every pixel of spacing added beyond it; tighter spacing keeps the stock width.
    local s = list[i]
    local w = math.max(size + 14 + extra, s.def and s.def.labelBox or 0)
    if s.labelW ~= w then s.labelW = w; s.label:SetWidth(w); hud.fitLabel(s) end
    s.namesCovered = covered
    s.label:SetShown(db.nametags ~= false and not covered)   -- the Nametags option, on every layout pass
    if s.note then s.note:SetShown(not noteHid) end
  end
  -- BUILD SLOTS: the empty slots, dark sockets in Edit mode (where a dragged icon can go), never drawn in play
  local holes, k = list.holes or {}, 0
  list.holes = holes
  if hud.edit and hud.edit.on and list.count then
    for p = 1, count do
      if not used[p] then
        k = k + 1
        local h = holes[k] or hud.socketFrame()
        holes[k] = h
        h.pos, h.row = p, list.piece
        h:SetSize(size, size)
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", hud, "TOP", left + (p - 1) * (size + GAP) + ox0, y + oy0)
        h:Show()
      end
    end
  end
  for i = k + 1, #holes do holes[i]:Hide() end
  hud.fitBars()
end

-- an empty slot's look in Edit mode: Blizzard's empty action button, a dark square in a grey edge (E.holeAt's)
function hud.socketFrame()
  local f = CreateFrame("Frame", nil, hud)
  f:SetFrameLevel(hud:GetFrameLevel() + 30)
  f.bg = f:CreateTexture(nil, "ARTWORK"); f.bg:SetAllPoints(); f.bg:SetColorTexture(0.05, 0.05, 0.07, 0.85)
  f.edge = f:CreateTexture(nil, "BORDER")
  f.edge:SetPoint("TOPLEFT", -1, 1); f.edge:SetPoint("BOTTOMRIGHT", 1, -1); f.edge:SetColorTexture(0.45, 0.45, 0.5, 0.9)
  return f
end

-- The screen the saved places were made on: db.screen = { width, height } in UIParent's units (2026-12-23 [A], his: "small visual bug upon
-- changing resolution and going from fullscreen to windowed"). Places are saved from the middle of the screen, so on a lower one Action
-- Bar 1 stood past the bottom edge, was pushed back in and lay on Action Bar 2. On a screen of another size a place in the outer part of
-- the old one (a quarter at the sides, a third at the top and bottom) keeps its distance from that edge; the rest keeps to the middle.
-- What is saved stays as it is, so the old screen gets the old places back to the pixel; only a move made on the new screen turns them
-- all into the new screen's (hud.settle, before anything is saved).
do
  local function size() return math.floor(UIParent:GetWidth() * 10 + 0.5) / 10, math.floor(UIParent:GetHeight() * 10 + 0.5) / 10 end
  hud.screenSize = size
  local function shift(v, was, is, part)
    if v < -was * part then return v + (was - is) / 2 elseif v > was * part then return v - (was - is) / 2 end
    return v
  end
  -- a saved place (its centre; k: how many screen units one of its own is) -> where it goes now, and how far that is to the right as seen
  -- from the screen's left edge. top: it hangs from its top edge, so it goes by the top of the screen wherever its middle is.
  function hud.onScreen(x, y, k, top)
    local s = db.screen
    if not (s and x and y) then return x, y, 0 end
    local w, h = size()
    if w == s[1] and h == s[2] then return x, y, 0 end
    k = k or 1
    local nx = shift(x, s[1] / k, w / k, 1 / 4)
    local ny = top and y - (s[2] - h) / k / 2 or shift(y, s[2] / k, h / k, 1 / 6)
    return nx, ny, nx - x + (w - s[1]) / k / 2
  end
  -- every saved place: each file's walk calls each(its table, the key of x, the key of y, k, top)
  hud.walks = { function(each)
    local k = db.scale or 1
    each(db, "x", "y", k)
    for _, S in pairs(db.sockets or {}) do
      if S.spot then each(S.spot, 1, 2, k) end
      for _, v in pairs(S.float or {}) do each(v, 1, 2, k) end
      for _, v in pairs(S.pfloat or {}) do each(v, 1, 2, k) end
    end
  end }
  local function all(each) for _, walk in ipairs(hud.walks) do walk(each) end end
  function hud.settle()
    local w, h = size()
    local s = db.screen
    if s and s[1] == w and s[2] == h then return end
    if s then
      all(function(t, a, b, k, top)
        local x, y, right = hud.onScreen(t[a], t[b], k, top)
        t[a], t[b] = x, y
        if top and t.left then t.left = t.left + right end
      end)
    end
    db.screen = { w, h }   -- (saved before the screen was: taken for this one)
  end
end
local function applyPosition()
  hud:ClearAllPoints()
  local bx, by = 0, 0
  if hud.layoutOff then bx, by = hud.layoutOff("bars") end
  local x, y = db.x, db.y
  if hud.spot then x, y = hud.spot() end   -- 2.4.1: this form's own container spot, when it has one
  hud.bmX, hud.bmY = x + bx, y + by        -- 2.5.0: Action bar mode's buttons are placed from it
  hud.bmRest = hud.bmY - (hud.held and hud.held() or 0)   -- without Centered UI's lift for this form: what tells whether the HUD was moved
  hud:SetPoint("CENTER", UIParent, "CENTER", hud.bmX, hud.bmY)
  hud:SetScale(db.scale)
  if hud.bar then hud.bar.moved() end
end

---------------------------------------------------------------------------------------------
-- Clearcasting brackets: two 102x205 panels either side of a 205 box at screen centre, the
-- right one mirrored, placed where Blizzard's SpellActivationOverlay puts them. They do not
-- pulse. They stand still and burn down: as the proc runs out, each panel is cropped from
-- both tips toward its middle, with the tips feathered, until nothing is left at expiry.
-- The images are the game's own, drawn by file number, so none of Blizzard's files ship:
-- feral is feral_omenofclarity (file 510823, orange-red), caster is natures_grace (file
-- 450929, green). Both are in Forever's client (his test, 2026-10-12).
---------------------------------------------------------------------------------------------
local CC_FERAL, CC_CASTER = 510823, 450929
local LONG, SHORT = 256 * 0.8, 128 * 0.8
local FEATHER = 0.3 -- share of the visible height given to each feathered tip
local overlay = CreateFrame("Frame", "DevilHUDClearcasting", UIParent)
overlay:SetSize(LONG, LONG)
overlay:SetPoint("CENTER")
overlay:Hide()

local function alphaGradient(tex, bottomAlpha, topAlpha)
  if CreateColor and tex.SetGradient then
    pcall(tex.SetGradient, tex, "VERTICAL", CreateColor(1, 1, 1, bottomAlpha), CreateColor(1, 1, 1, topAlpha))
  elseif tex.SetGradientAlpha then
    pcall(tex.SetGradientAlpha, tex, "VERTICAL", 1, 1, 1, bottomAlpha, 1, 1, 1, topAlpha)
  end
end

local function overlaySide(point, relPoint, mirrored)
  local f = CreateFrame("Frame", nil, overlay)
  f:SetSize(SHORT, LONG)
  f:SetPoint(point, overlay, relPoint, 0, 0)
  f.l, f.r = mirrored and 1 or 0, mirrored and 0 or 1
  f.tex = f:CreateTexture(nil, "ARTWORK")   -- the solid middle
  f.tex:SetPoint("CENTER")
  f.top = f:CreateTexture(nil, "ARTWORK")   -- feathered upper tip
  f.top:SetPoint("BOTTOM", f.tex, "TOP")
  alphaGradient(f.top, 1, 0)
  f.bot = f:CreateTexture(nil, "ARTWORK")   -- feathered lower tip
  f.bot:SetPoint("TOP", f.tex, "BOTTOM")
  alphaGradient(f.bot, 0, 1)
  for _, t in ipairs({ f.tex, f.top, f.bot }) do
    t:SetWidth(SHORT)
    -- The slice heights change by fractions of a pixel every frame; with snapping on, each
    -- edge rounds to the pixel grid on its own and the artwork shivers. Draw them unsnapped.
    if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
    if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
  end

  function f:SetImage(path)
    self.tex:SetTexture(path); self.top:SetTexture(path); self.bot:SetTexture(path)
  end

  -- frac: share of the proc left, 1 = whole image, 0 = gone. The visible part is always
  -- the image's own middle; texture rows 0 (top) to 1 (bottom).
  function f:SetFrac(frac)
    frac = math.max(0, math.min(1, frac))
    self.frac = frac
    local h = LONG * frac
    if h < 1 then self.tex:Hide(); self.top:Hide(); self.bot:Hide(); return end
    local band = h * FEATHER
    local v0, v1 = (1 - frac) / 2, (1 + frac) / 2
    local vb = band / LONG
    self.top:SetHeight(band); self.top:SetTexCoord(self.l, self.r, v0, v0 + vb)
    self.tex:SetHeight(h - 2 * band); self.tex:SetTexCoord(self.l, self.r, v0 + vb, v1 - vb)
    self.bot:SetHeight(band); self.bot:SetTexCoord(self.l, self.r, v1 - vb, v1)
    self.tex:Show(); self.top:Show(); self.bot:Show()
  end
  f:SetFrac(1)
  return f
end
local ccLeft = overlaySide("RIGHT", "LEFT", false)
local ccRight = overlaySide("LEFT", "RIGHT", true)

-- ccExp/ccDur: when the proc ends and how long it lasts; nil when unknown (secret), in which
-- case the image stays whole until the buff goes.
local ccShown, ccKind, ccExp, ccDur, blizzardOwnsCC, testUntil = false, nil, nil, nil, false, 0
local function drawBurn()
  local frac = 1
  if ccExp and ccDur and ccDur > 0 then frac = (ccExp - GetTime()) / ccDur end
  ccLeft:SetFrac(frac); ccRight:SetFrac(frac)
end
overlay:SetScript("OnUpdate", drawBurn)

local function showClearcasting(kind, expiration, duration)
  ccExp, ccDur = plain(expiration), plain(duration)
  if not ccShown or ccKind ~= kind then
    local tex = kind == "feral" and CC_FERAL or CC_CASTER
    ccLeft:SetImage(tex); ccRight:SetImage(tex)
  end
  if not ccShown then
    overlay:Show()
    if SOUNDKIT and SOUNDKIT.UI_POWER_AURA_GENERIC then pcall(PlaySound, SOUNDKIT.UI_POWER_AURA_GENERIC) end
  end
  ccShown, ccKind = true, kind
  drawBurn()
end
local function hideClearcasting()
  if not ccShown then return end
  overlay:Hide()
  ccShown, ccKind, ccExp, ccDur = false, nil, nil, nil
end

---------------------------------------------------------------------------------------------
-- Reading auras and cooldowns without tripping on secret values.
--
-- On Forever, in combat, most auras are secret to addons, and GetAuraDataBySpellName is
-- flagged RequiresNonSecretAura: for a secret aura it returns nothing at all, which looks
-- exactly like "not there". That is why debuffs on the target went dark in fights. So the
-- lookup tries three ways in turn:
--   1. by name (works whenever the aura is not secret, e.g. out of combat);
--   2. walking your own auras on the unit (GetUnitAuras) and matching the name, or the
--      spell ID's name, wherever those fields are readable;
--   3. by aura instance: when a new aura of yours lands on the target just after you cast a
--      spell, that instance is remembered as that spell (needs readable instance IDs).
-- Timers go through Blizzard's duration objects (GetAuraDuration, GetSpellCooldownDuration
-- into SetCooldownFromDurationObject), which the Cooldown widget accepts from addons even
-- when the numbers inside are secret; plain SetCooldown refuses secret numbers from addons.
---------------------------------------------------------------------------------------------
local tracked = {}      -- aura instance ID on the target -> spell name, from cast pairing
local lastCast = nil    -- { name =, t = } of your last successful cast

local function spellNameOf(id)
  id = plain(id)
  if not id then return nil end
  local n
  pcall(function() n = C_Spell.GetSpellName(id) end)
  return LOC.en(plain(n))
end

local function scanAuras(unit, filter, name)
  if not C_UnitAuras or not C_UnitAuras.GetUnitAuras then return nil end
  local ok, list = pcall(C_UnitAuras.GetUnitAuras, unit, filter)
  if not ok or type(list) ~= "table" then return nil end
  for _, aura in ipairs(list) do
    if type(aura) == "table" then
      if LOC.en(plain(aura.name)) == name or spellNameOf(aura.spellId) == name then return aura end
      local id = plain(aura.auraInstanceID)
      if id and unit == "target" and tracked[id] == name then return aura end
    end
  end
end

local function readAura(unit, filter, name)
  if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
    local ok, r = pcall(C_UnitAuras.GetAuraDataBySpellName, unit, LOC.loc(name), filter)
    if ok and r then hud.mirLearn(name, r); return r end   -- 2.2.0: its spell ID, for the mirrors
  end
  local a = scanAuras(unit, filter, name)
  if a then hud.mirLearn(name, a); return a end
  -- 2.4.4: no AuraUtil.ForEachAura fallback. While Edit Mode is open AuraUtil reads Blizzard's sample-aura
  -- provider, which builds its sample auras once, on first use (EditModeAuraDataProvider.lua:39). Opening Edit
  -- Mode fires UNIT_AURA at once, so the HUD built them under its own taint, and every party frame that read
  -- them was tainted until /reload. The C_UnitAuras reads above never touch that provider.
  return nil
end

---------------------------------------------------------------------------------------------
-- Buff memory: your own buffs through combat.
--
-- In combat Forever hides most of your own buffs from addons too (Mark of the Wild and
-- Thorns went dark, 2026-09-28; Clearcasting stays readable). Out of combat their real
-- timers can be read, so each read is remembered, and while auras are hidden a buff the
-- HUD last saw is carried on its remembered timer until that runs out. Casting one of them
-- on yourself in combat starts a fresh memory from the spell's tooltip. Out of combat the
-- real answer always replaces the memory, present or absent. Blind spot: a buff removed
-- early in combat (dispelled, clicked off, Nature's Grasp spent) counts on to its end.
---------------------------------------------------------------------------------------------
local buffMemory = {}   -- name -> { exp =, dur =, count = }

local function aurasHidden()
  local h
  if C_Secrets and C_Secrets.ShouldAurasBeSecret then pcall(function() h = plain(C_Secrets.ShouldAurasBeSecret()) end) end
  if h ~= nil then return h end
  return (InCombatLockdown and InCombatLockdown()) and true or false
end

local function remember(name, a)
  local dur, exp = plain(a.duration), plain(a.expirationTime)
  if dur == nil or exp == nil then return end
  if dur <= 0 or exp <= 0 then exp, dur = math.huge, 0 end
  buffMemory[name] = { exp = exp, dur = dur, count = plain(a.applications) }
end

---------------------------------------------------------------------------------------------
-- Clearcasting in combat. It procs mid-fight, so there is no earlier reading to remember,
-- and the aura is hidden. Spell costs are never secret (GetSpellPowerCost carries no
-- secret flag in Forever's docs), and Clearcasting makes your next ability free: when a
-- spell of your current form that normally costs something reads zero, Clearcasting is up.
-- It is timed 15 s from the moment it is first seen, and ends when the cost comes back.
---------------------------------------------------------------------------------------------
local CC_PROBES = {
  cat = { "Claw", "Shred", "Rake", "Rip", "Ferocious Bite", "Ravage" },
  bear = { "Maul", "Swipe", "Demoralizing Roar" },
  caster = { "Healing Touch", "Moonfire", "Rejuvenation", "Regrowth", "Starfire" },
}
local ccBaseCost = {}   -- spell -> its last nonzero cost
local ccSeenAt          -- when a free cost was first seen

-- A spell's mana, rage or energy cost (combo points, power type 4, are not part of it).
local COMBO = (Enum and Enum.PowerType and Enum.PowerType.ComboPoints) or 4
local function costOf(name)
  local list
  pcall(function() list = C_Spell.GetSpellPowerCost(LOC.loc(name)) end)
  if type(list) ~= "table" or secret(list) then return nil end
  local total
  for _, c in ipairs(list) do
    if type(c) == "table" and plain(c.type) ~= nil and plain(c.type) ~= COMBO then
      local n = plain(c.cost)
      if n then total = (total or 0) + n end
    end
  end
  return total
end

-- true: free costs seen (Clearcasting); false: normal costs; nil: nothing to go on.
-- Measured 2026-09-28: during a proc every probe spell in every form reads 0 except
-- Wrath, which Clearcasting does not touch on Forever and so is not a probe. All probes
-- are read whatever the form; Clearcasting needs every probe that has shown a real cost
-- to read 0 now, and at least one of them.
-- A zero only counts as Clearcasting when there is proof it is not simply a free spell:
-- that spell has been seen at a real cost (normal costs are collected in and out of
-- combat), or Clearcasting itself was read for real before auras went hidden (ccSeenAt).
local function clearcastingByCost()
  local zero, paid, proven = 0, 0, false
  for _, set in pairs(CC_PROBES) do
    for _, n in ipairs(set) do
      if known[n] then
        local c = costOf(n)
        if c and c > 0 then ccBaseCost[n] = c; paid = paid + 1
        elseif c == 0 then zero = zero + 1; if ccBaseCost[n] then proven = true end end
      end
    end
  end
  if paid > 0 then return false end
  if zero > 0 and (proven or ccSeenAt) then return true end
  return nil
end

local function clearcastingFromCost()
  local on = clearcastingByCost()
  if on then
    ccSeenAt = ccSeenAt or GetTime()
    if GetTime() - ccSeenAt < 15 then return { duration = 15, expirationTime = ccSeenAt + 15 } end
    return nil
  end
  if on == false then ccSeenAt = nil end
  return nil
end

local function findAura(unit, filter, name)
  local r = readAura(unit, filter, name)
  if unit ~= "player" or filter ~= "HELPFUL" then return r end
  if r then
    remember(name, r)
    -- A proc already running when combat starts keeps its real start time, so the burn
    -- does not restart from full when the cost check takes over.
    if name == "Clearcasting" then
      local d, e = plain(r.duration), plain(r.expirationTime)
      if d and e and d > 0 then ccSeenAt = e - d end
    end
    return r
  end
  if not aurasHidden() then
    buffMemory[name] = nil
    if name == "Clearcasting" then ccSeenAt = nil end
    return nil
  end
  if name == "Clearcasting" then return clearcastingFromCost() end
  local m = buffMemory[name]
  if not m then return nil end
  if GetTime() >= m.exp then buffMemory[name] = nil; return nil end
  if m.exp == math.huge then return { duration = 0, expirationTime = 0, applications = m.count } end
  return { duration = m.dur, expirationTime = m.exp, applications = m.count }
end

local function findAnyAura(unit, filter, def)
  local a = findAura(unit, filter, def.name)
  if a or not def.alt then return a end
  for _, n in ipairs(def.alt) do
    a = findAura(unit, filter, n)
    if a then return a end
  end
end

local function glow(s, r, g, b, a)
  if r then s.glow:SetVertexColor(r, g, b, a or 0.9); s.glow:Show() else s.glow:Hide() end
end

local function durationObjectCooldown(cd, obj)
  if obj and cd.SetCooldownFromDurationObject then
    return (pcall(cd.SetCooldownFromDurationObject, cd, obj))
  end
  return false
end

local function showAura(s, aura, unit)
  if aura then
    s.icon:SetDesaturated(false)
    s:SetAlpha(1)
    local duration, expiration = aura.duration, aura.expirationTime
    if secret(duration) or secret(expiration) then
      local done = false
      local id = plain(aura.auraInstanceID)
      if id and unit and C_UnitAuras and C_UnitAuras.GetAuraDuration then
        local ok, obj = pcall(C_UnitAuras.GetAuraDuration, unit, id)
        if ok then done = durationObjectCooldown(s.cd, obj) end
      end
      if not done and s.cd.SetCooldownFromExpirationTime then
        done = (pcall(s.cd.SetCooldownFromExpirationTime, s.cd, expiration, duration))
      end
      if not done then s.cd:Clear() end
    elseif duration and expiration and duration > 0 then
      s.cd:SetCooldown(expiration - duration, duration)
    else
      s.cd:Clear()
    end
    local n = plain(aura.applications)
    s.count:SetText((n and n > 1) and n or "")
  else
    s.icon:SetDesaturated(true)
    s:SetAlpha(0.35)
    s.cd:Clear()
    s.count:SetText("")
  end
end

local function showCooldown(s, name)   -- F: a spell ID too (what a macro casts), which LOC.loc passes through
  local info
  local ok = pcall(function() info = C_Spell.GetSpellCooldown(LOC.loc(name)) end)
  if not ok or not info then
    s:SetAlpha(0.35); s.cd:Clear(); return
  end
  local start, duration = info.startTime, info.duration
  local onCd = false
  if secret(start) or secret(duration) then
    -- Secret cooldown: hand Blizzard's duration object to the widget. Whether it is running
    -- is asked of the object; if even that is secret, leave the icon undimmed.
    local obj
    pcall(function() obj = C_Spell.GetSpellCooldownDuration(LOC.loc(name), true) end)
    if durationObjectCooldown(s.cd, obj) then
      local z
      pcall(function() z = obj:IsZero() end)
      onCd = (plain(z) == false)
    else
      s.cd:Clear()
    end
  elseif duration and duration > 1.5 then
    s.cd:SetCooldown(start, duration)
    onCd = true
  else
    s.cd:Clear()
  end
  s.icon:SetDesaturated(onCd)
  s:SetAlpha(onCd and 0.7 or 1)
  s.count:SetText("")
end

---------------------------------------------------------------------------------------------
-- Cast pairing: an aura of yours that lands on the target within a second of your cast is
-- remembered as that spell, by its instance ID (see the aura notes above).
---------------------------------------------------------------------------------------------
-- The aura can land a moment before or after the cast event, so arrivals of yours that
-- came first wait here briefly for the cast that explains them.
local pending = {}      -- aura instance ID -> arrival time, not yet paired

local function onCast(spellID)
  local name = spellNameOf(spellID)
  if not name then return end
  local now = GetTime()
  lastCast = { name = name, t = now }
  for id, t in pairs(pending) do
    if now - t < 1.0 and not tracked[id] then tracked[id] = name end
    pending[id] = nil
  end
end

local function onTargetAura(info)
  if type(info) ~= "table" or secret(info) then return end
  if plain(info.isFullUpdate) then wipe(tracked) end
  local removed = plain(info.removedAuraInstanceIDs)
  if type(removed) == "table" then
    for _, id in ipairs(removed) do id = plain(id); if id then tracked[id] = nil end end
  end
  local added = plain(info.addedAuras)
  if type(added) ~= "table" then return end
  for _, aura in ipairs(added) do
    if type(aura) == "table" then
      local id = plain(aura.auraInstanceID)
      local mine
      if id and C_UnitAuras and C_UnitAuras.IsAuraFilteredOutByInstanceID then
        pcall(function() mine = (plain(C_UnitAuras.IsAuraFilteredOutByInstanceID("target", id, "HARMFUL|PLAYER")) == false) end)
      end
      local recent = lastCast and (GetTime() - lastCast.t) < 1.0
      if id and mine and not tracked[id] then
        if recent then tracked[id] = lastCast.name else pending[id] = GetTime() end
      end
    end
  end
end

---------------------------------------------------------------------------------------------
-- Cast timers: what the HUD shows for your debuffs on an enemy while in combat.
--
-- In combat Forever refuses every aura query on the target from addon code ("Auras cannot
-- be accessed when secret while tainted", measured 2026-09-28), and even the UNIT_AURA
-- payload arrives secret. What stays readable is your own successful casts and your
-- target's GUID. So, as vanilla-era addons did before debuff timers existed: when you cast
-- a tracked debuff on your target and the target's auras change within half a second (the
-- sign it landed; a resist changes nothing), a timer starts for that spell on that mob,
-- running for the spell's own listed duration, read from its tooltip so ranks come out
-- right. Timers are kept per mob, so switching away and back keeps them. Blind spots: an
-- early break (Roots on damage), a dispel, or another druid's overwrite; the timer then
-- runs out on schedule. Out of combat the real aura is readable again and wins.
---------------------------------------------------------------------------------------------
local DEBUFFS = {}      -- names of every debuff slot, filled from MODES
for _, mode in pairs(MODES) do
  for _, list in ipairs({ mode.slots, mode.long or {} }) do
    for _, def in ipairs(list) do
      if def.kind == "debuff" or def.kind == "debuffcd" then DEBUFFS[def.name] = true end
    end
  end
end

-- Used only when a tooltip gives no duration (vanilla values).
local FALLBACK_DURATION = {
  ["Innervate"] = 20, ["Rejuvenation"] = 12, ["Regrowth"] = 21, ["Mark of the Wild"] = 1800, ["Thorns"] = 600, ["Tiger's Fury"] = 6,
  ["Dash"] = 15, ["Nature's Grasp"] = 45, ["Enrage"] = 10, ["Frenzied Regeneration"] = 10,
  ["Moonfire"] = 12, ["Faerie Fire"] = 40, ["Faerie Fire (Feral)"] = 40, ["Entangling Roots"] = 27,
  ["Rip"] = 12, ["Rake"] = 9, ["Demoralizing Roar"] = 30, ["Insect Swarm"] = 12,
  ["Rejuvenation"] = 12, ["Regrowth"] = 21,   -- Classic lengths; the tooltip wins when read
}
for _, d in ipairs(hud.racial) do   -- 2.5.0: this race's racials
  if d.dur and not FALLBACK_DURATION[d.name] then FALLBACK_DURATION[d.name] = d.dur end
end

local durationCache = {}
local function spellDuration(spellID, name)
  if durationCache[spellID] then return durationCache[spellID] end
  local d
  local desc
  pcall(function() desc = C_Spell.GetSpellDescription(spellID) end)
  desc = plain(desc)
  if type(desc) == "string" then
    -- The last "N sec" or "N min" in the text is the effect's length ("... over 12 sec.",
    -- "Lasts 40 sec.", "... up to 27 sec.").
    for n, unit in desc:gmatch("(%d+%.?%d*)%s*(%a+)") do
      local u = unit:lower()
      if u == "sec" or u == "seconds" or u == "second" or u == "sek" then d = tonumber(n)
      elseif u == "min" or u == "minutes" or u == "minute" then d = tonumber(n) * 60 end
    end
  end
  d = d or FALLBACK_DURATION[name]
  if d then durationCache[spellID] = d end
  return d
end

local castTimers = {}   -- target GUID -> spell name -> { start =, duration = }
local pendingCast       -- { name =, spellID =, guid =, t = } awaiting the landing sign
local lastTargetAuraAt = 0

local function startTimer(c)
  local d = spellDuration(c.spellID, c.name)
  if not d or not c.guid then return end
  castTimers[c.guid] = castTimers[c.guid] or {}
  castTimers[c.guid][c.name] = { start = c.t, duration = d }
end

local HOTS = {}         -- names of every heal-over-time slot
for _, mode in pairs(MODES) do
  for _, list in ipairs({ mode.slots, mode.long or {} }) do
    for _, def in ipairs(list) do
      if def.kind == "hot" then HOTS[def.name] = true end
    end
  end
end

local function onDebuffCast(spellID)
  local name = spellNameOf(spellID)
  if not name or not (DEBUFFS[name] or HOTS[name]) then return end
  local guid = plain(UnitGUID("target"))
  if not guid then return end
  -- Debuffs go on enemies, heals over time on friends; anything else went elsewhere.
  if DEBUFFS[name] and not plain(UnitCanAttack("player", "target")) then return end
  if HOTS[name] and not plain(UnitIsFriend("player", "target")) then return end
  local c = { name = name, spellID = plain(spellID), guid = guid, t = GetTime() }
  if c.t - lastTargetAuraAt < 0.3 then
    startTimer(c)          -- the aura change came first
  else
    pendingCast = c        -- wait up to half a second for it
  end
end

local function onTargetAuraChanged()
  local now = GetTime()
  lastTargetAuraAt = now
  if pendingCast and now - pendingCast.t < 0.5 then
    startTimer(pendingCast)
  end
  pendingCast = nil
end

local function castTimerFor(name)
  local guid = plain(UnitGUID("target"))
  local t = guid and castTimers[guid] and castTimers[guid][name]
  if not t then return nil end
  if GetTime() >= t.start + t.duration then castTimers[guid][name] = nil; return nil end
  return t
end

local function tidyCastTimers()
  local now = GetTime()
  if pendingCast and now - pendingCast.t >= 0.5 then pendingCast = nil end
  if plain(UnitIsDead("target")) then
    local guid = plain(UnitGUID("target"))
    if guid then castTimers[guid] = nil end
  end
  for guid, list in pairs(castTimers) do
    for name, t in pairs(list) do
      if now >= t.start + t.duration then list[name] = nil end
    end
    if next(list) == nil then castTimers[guid] = nil end
  end
end

-- Active or cooldown: the buff's time left while it is on you, the cooldown afterwards.
---------------------------------------------------------------------------------------------
-- Innervate's recipient (experimental until Forever ships). UNIT_SPELLCAST_SENT carries
-- the name you cast at; on success a 20 s (tooltip) timer starts with that name, shown
-- above the icon, since the recipient is usually not your target and their buffs cannot
-- be read. A self-cast shows no name: known either because the name is yours or empty, or,
-- when the name comes through secret and cannot be compared, because Innervate appears on
-- you.
---------------------------------------------------------------------------------------------
local sentTargets = {}   -- castGUID -> target name as sent (may be secret)
local innervateCast      -- { start =, duration =, name = (nil for self) }

local function isMyName(n)
  if n == nil or secret(n) then return false end
  if n == "" then return true end
  local base = n:match("^([^%-]+)") or n
  local mine = { plain(UnitName("player")) }
  pcall(function() local a, b = UnitNameUnmodified("player"); mine[#mine + 1] = plain(a); if plain(a) and plain(b) then mine[#mine + 1] = plain(a) .. " " .. plain(b) end end)
  for _, m in ipairs(mine) do if m == n or m == base then return true end end
  return false
end

local function onSpellSent(target, castGUID)
  local g = plain(castGUID)
  if g then sentTargets[g] = target == nil and "" or target end
end

local SELF_ONLY = { ["Tiger's Fury"] = true, ["Enrage"] = true, ["Frenzied Regeneration"] = true,
  ["Dash"] = true, ["Nature's Grasp"] = true, ["Nature's Swiftness"] = true }
local SELF_BUFFS = {}   -- every buff on you the HUD shows
for _, mode in pairs(MODES) do
  for _, list in ipairs({ mode.slots, mode.long or {} }) do
    for _, def in ipairs(list) do
      if def.kind == "buff" or def.kind == "active" then SELF_BUFFS[def.name] = true end
    end
  end
end
for _, def in ipairs(hud.racial) do   -- 2.5.0: this race's racials, their buff on you whatever the cast aimed at
  if def.kind == "active" then SELF_BUFFS[def.name] = true; SELF_ONLY[def.name] = true end
end
-- A heal over time on yourself is a buff on you like any other (1.4.1: he self-casts
-- while leveling, with no target or an enemy targeted).
for name in pairs(HOTS) do SELF_BUFFS[name] = true end
for _, def in ipairs(BUFFROW) do
  SELF_BUFFS[def.name] = true
  for _, n in ipairs(def.alt or {}) do SELF_BUFFS[n] = true end
end

local function onSelfBuffCast(castGUID, spellID)
  local name = spellNameOf(spellID)
  if not name then return end
  -- Nature's Swiftness is spent by your next cast.
  if name ~= "Nature's Swiftness" then buffMemory["Nature's Swiftness"] = nil end
  if not SELF_BUFFS[name] or not aurasHidden() then return end
  local g = plain(castGUID)
  local sent = g and sentTargets[g]
  if not SELF_ONLY[name] and not isMyName(sent) then return end
  local d = spellDuration(plain(spellID), name)
  if not d then return end
  buffMemory[name] = { exp = GetTime() + d, dur = d }
end

local function onInnervateCast(castGUID, spellID)
  local g = plain(castGUID)
  local name = g and sentTargets[g]
  if g then sentTargets[g] = nil end
  if spellNameOf(spellID) ~= "Innervate" then return end
  local d = spellDuration(plain(spellID), "Innervate") or 20
  innervateCast = { start = GetTime(), duration = d, name = (not isMyName(name)) and name or nil }
end

-- 2.1.9: talents by name and rank, read the way Forever's own talent window does
-- (Blizzard_PlayerSpells/Camelot): passive talents never reach the spellbook. nil if refused.
-- 2.1.15: consumables. A slot lists item IDs best first; the count is all of them in your bags,
-- the icon the best one carried (or iconItem, fixed), the sweep the item's own cooldown (potions
-- share one). Every call is guarded and secret values are only handed to the widget.
hud.charged = {}   -- 2026-12-19 [C]: items seen to have charges (their count is shown even at one)
hud.itemInfo = function(def)
  local total, best = 0, nil
  for _, id in ipairs(def.ids) do
    local ok, n = pcall(function() return C_Item.GetItemCount(id) end)
    n = ok and plain(n) or 0
    if n > 0 then   -- 2026-12-19 [C]: an item with charges counts them (all of its kind together); with none left it is none
      local ok2, u = pcall(function() return C_Item.GetItemCount(id, false, true) end)
      u = ok2 and plain(u)
      if type(u) == "number" and u ~= n then hud.charged[id] = true; n = u end
    end
    if n > 0 then total = total + n; best = best or id end
  end
  return total, best
end
hud.itemCooling = function(id)
  local ok, start, dur = pcall(function() return C_Container.GetItemCooldown(id) end)
  if not ok then return false end
  start, dur = plain(start), plain(dur)
  return (start and dur and dur > 1.5 and start + dur > GetTime()) and true or false, start, dur
end
hud.itemShown = function(def)
  if def.keep then return true end   -- 2026-12-20: an item you dropped in a slot stays, dimmed, at none (Class HUD's; it vanished here)
  local total, best = hud.itemInfo(def)
  return total > 0 or hud.itemCooling(best or def.ids[1])
end
-- 2026-12-19 [C], his reminder rule (04:53), every item slot, wherever it sits: its buff on you = lit,
-- the buff's time left, no count; ready = lit, its count (charges, where it has them); on cooldown = gray and the sweep;
-- none, or no charges = gray, no count. Which buff: an oil's or stone's own enchant on either weapon (hud.ITEM_ENCHANT;
-- never any enchant: on Forever a Spellstone, Firestone or a shaman's imbue sits beside an oil); a meal's own Well Fed
-- (hud.ITEM_BUFF); else the item's own spell (C_Item.GetItemSpell). By spell ID, not name: a tea's Well Fed is not a
-- food's. In combat the game hides your buffs, so one seen before the fight runs on from memory, and a use in the fight
-- starts it at the game data's own length (hud.ITEM_LEN, src\cons_sets.lua), as Mark of the Wild does (buffMemory).
hud.itemMem, hud.itemUses, hud.itemLen = {}, {}, {}   -- spell ID or "e<enchant>" -> { exp, dur }; item -> its spell; spell -> a length seen
function hud.itemUse(id)
  local sp = hud.itemUses[id]
  if not sp then   -- nothing until the client has the item's data; asked again then
    pcall(function() local _, x = C_Item.GetItemSpell(id); sp = plain(x) end)
    if type(sp) ~= "number" then return nil end
    hud.itemUses[id] = sp
  end
  return sp
end
local function itemMemory(k)
  local m = hud.itemMem[k]
  if m and GetTime() >= m.exp then hud.itemMem[k] = nil; m = nil end
  return m
end
function hud.buffOn(sp)
  local a
  pcall(function() a = C_UnitAuras.GetPlayerAuraBySpellID(sp) end)
  if not secret(a) and type(a) == "table" then
    local d, e = plain(a.duration), plain(a.expirationTime)
    if not (d and e) then return { aura = a } end   -- its times are the game's own: handed to the widget as they are
    if d > 0 and e > 0 then hud.itemLen[sp] = d else e, d = math.huge, 0 end
    hud.itemMem[sp] = { exp = e, dur = d }
    return hud.itemMem[sp]
  end
  if not aurasHidden() then hud.itemMem[sp] = nil; return nil end
  return itemMemory(sp)
end
-- an enchant on your weapons, the one that ends first (Forever lists each weapon's enchants with their IDs)
function hud.enchantOn(en)
  local left, unread = nil, false
  local ok = pcall(function()
    for _, slot in pairs(Enum.WeaponSlot) do
      local list = C_Item.GetWeaponEnchantInfo(slot)
      if secret(list) then unread = true
      else
        for _, e in ipairs(list or {}) do
          if secret(e.enchantID) or secret(e.hasEnchant) or secret(e.timeLeft) then unread = true
          elseif e.hasEnchant and e.enchantID == en then
            local t = (tonumber(e.timeLeft) or 0) / 1000
            if not left or t < left then left = t end
          end
        end
      end
    end
  end)
  local k = "e" .. en
  if left then
    local m, exp = hud.itemMem[k], GetTime() + left
    if m and math.abs(exp - m.exp) <= 5 then m.exp = exp
    else m = { exp = exp, dur = left }; hud.itemMem[k] = m end   -- put on fresh, or first seen
    return m
  end
  if ok and not unread then hud.itemMem[k] = nil; return nil end
  return itemMemory(k)
end
-- the buff up from a slot's items, and which item gives it; nil: none of them
function hud.itemBuff(def)
  if def.ammo then return nil end
  for _, id in ipairs(def.ids) do
    local en, m = hud.ITEM_ENCHANT[id], nil
    if en then m = hud.enchantOn(en)
    else
      local sp = hud.ITEM_BUFF[id] or hud.itemUse(id)
      if sp then m = hud.buffOn(sp) end
    end
    if m then return m, id end
  end
end
-- an item used in combat: its buff starts now, unless it went on a friend
function hud.onItemCast(castGUID, spellID)
  local sp = plain(spellID)
  if not sp or not aurasHidden() then return end
  local len = hud.ITEM_LEN[sp] or hud.itemLen[sp]
  if not len then return end
  if hud.ITEM_OTHER[sp] or not hud.ITEM_LEN[sp] then
    local g = plain(castGUID)
    local sent = g and sentTargets[g]
    if sent ~= nil and not isMyName(sent) then return end
  end
  hud.itemMem[sp] = { exp = GetTime() + len, dur = len }
end
-- what an item puts on you, and the bag's suggested sets: src\cons_sets.lua, put here by dev\build.py, each class's sets
-- in its own build
do
  local function consSets()
-- DevilHUD: the consumables bag's suggested sets. GENERATED by dev\consumables\gen_cons_sets.py from
-- sets_resolved.json (Forever's ItemSparse 1.60.1.71542): do not edit by hand; change sets_data.py and rerun.
-- His, 2026-12-19: Best in Slot = every best buff for its slots; Basic = Best in Slot minus every bind-on-pickup
-- item ("bind on pickup versus no bind condition"); a spec's bag first fills with Basic. A slot lists its
-- items best first (one buff, or can't stack); the slot counts them all and shows the one you carry.
local hud = _G["DevilHUDFrame"]
if not hud then return end
local S = {}
hud.CONS_SETS = S   -- [class token][spec key] = { bis = { slot, ... }, basic = { slot, ... } }
-- What an item puts on you, for the item slots' reminder (hud.itemBuff), from the same build's spell tables.
hud.ITEM_ENCHANT = {   -- item -> the enchant it puts on a weapon (oils, stones, poisons, imbues)
  [1254] = 1803, [2862] = 40, [2863] = 13, [2871] = 14, [2892] = 7, [2893] = 8, [2896] = 10, [2927] = 11, [3239] = 19,
  [3240] = 20, [3241] = 21, [3775] = 22, [3776] = 603, [3824] = 25, [3829] = 26, [5237] = 35, [5522] = 8059,
  [5654] = 42, [6529] = 263, [6530] = 264, [6532] = 265, [6533] = 266, [6811] = 264, [6947] = 323, [6949] = 324,
  [6950] = 325, [6951] = 23, [7307] = 265, [7964] = 483, [7965] = 484, [8926] = 623, [8927] = 624, [8928] = 625,
  [8984] = 626, [8985] = 627, [9186] = 643, [10918] = 703, [10920] = 704, [10921] = 705, [10922] = 706,
  [12404] = 1643, [12643] = 1703, [13602] = 8060, [13603] = 8061, [13699] = 1823, [13700] = 1824, [13701] = 1825,
  [18262] = 2506, [20744] = 2623, [20745] = 2624, [20746] = 2626, [20747] = 2625, [20748] = 2629, [20749] = 2628,
  [20750] = 2627, [20844] = 2630, [23122] = 2684, [23123] = 2685, [202316] = 22, [211845] = 7098, [217345] = 7254,
  [217346] = 7255, [217347] = 7256, [226374] = 7542, [228980] = 7602, [232611] = 7644, [234444] = 7651,
  [259846] = 263, [268880] = 263, [274947] = 8700, [275067] = 8698, [277485] = 8709, [277486] = 8708, [277487] = 8706,
  [277488] = 8710, [277489] = 8707, [277494] = 8711, [277495] = 8712, [277496] = 8714, [277497] = 8713,
  [277498] = 8715, [277500] = 8716, [277501] = 8717, [277502] = 8718, [277503] = 8700, [287978] = 40, [287979] = 2626,
  [287980] = 2506, [291005] = 8773,
}
hud.ITEM_BUFF = {   -- item -> the buff its meal leaves (each Well Fed is a spell of its own)
  [724] = 1248422, [733] = 1248688, [787] = 1249519, [1017] = 1248420, [1082] = 1248421, [2680] = 1248420,
  [2681] = 1248422, [2682] = 1248421, [2683] = 1248421, [2684] = 1248420, [2685] = 1248422, [2687] = 1248422,
  [2888] = 1248422, [3220] = 1248422, [3662] = 1248420, [3663] = 1248406, [3664] = 1248420, [3665] = 1248406,
  [3666] = 1248406, [3726] = 1248422, [3727] = 1248420, [3728] = 1248420, [3729] = 1248406, [4457] = 1248421,
  [4592] = 1249519, [4593] = 1249521, [4594] = 1249521, [5095] = 1249520, [5472] = 1248406, [5474] = 1248406,
  [5476] = 1249521, [5477] = 1248421, [5479] = 1248406, [5480] = 1248422, [5525] = 1248406, [5526] = 1248406,
  [5527] = 1248406, [6038] = 1248406, [6290] = 1249519, [6316] = 1249521, [6887] = 1249520, [6888] = 1248406,
  [6890] = 1248422, [7806] = 19705, [7807] = 19705, [7808] = 19705, [8364] = 1249519, [8957] = 1249521,
  [10841] = 1249907, [11584] = 19705, [12209] = 1248420, [12210] = 1248421, [12212] = 1248420, [12213] = 1248406,
  [12214] = 1248406, [12215] = 1248406, [12216] = 1248421, [12218] = 1248406, [12224] = 1248421, [13851] = 1248420,
  [13927] = 1249519, [13928] = 1249523, [13929] = 1249523, [13930] = 1249521, [13931] = 1249520, [13932] = 1249519,
  [13933] = 1249520, [13934] = 1249519, [13935] = 1249520, [16766] = 1248406, [16971] = 19710, [17197] = 19705,
  [17198] = 19705, [17222] = 1248406, [18045] = 1248420, [18254] = 1248421, [20074] = 1248420, [20452] = 1248422,
  [21023] = 25661, [21072] = 1249520, [21217] = 1249520, [206177] = 19705, [232436] = 470361, [232438] = 470367,
  [238637] = 1225778, [238638] = 1225779, [238639] = 1225780, [249865] = 1249927, [249866] = 1249927,
  [249867] = 1249927, [249868] = 1249927, [249869] = 1249927, [249870] = 1249927, [249871] = 1249926,
  [249872] = 1249926, [249873] = 1249926, [249874] = 1249926, [249875] = 1249926, [249876] = 1249926,
  [250065] = 1248422, [250066] = 1248421, [250067] = 1248421, [250068] = 1248406, [250069] = 1248420,
  [250070] = 1248422, [250071] = 1248422, [250072] = 1248420, [250073] = 1248421, [250074] = 1248422,
  [250075] = 1248421, [250076] = 1248421, [250077] = 1248421, [250078] = 1248406, [250079] = 1248421,
  [250080] = 1248406, [250081] = 1248406, [263509] = 1248406, [263512] = 1248421, [267341] = 1294007,
  [268912] = 1248406, [268913] = 1248406, [274971] = 1249520, [274976] = 1248422, [286152] = 1319310,
  [287973] = 1248420, [287974] = 1249523,
}
hud.ITEM_LEN = {   -- an item's own buff on you -> its seconds
  [47] = 10, [65] = 30, [673] = 3600, [706] = 1800, [746] = 6, [806] = 60, [834] = 3600, [905] = 600, [1138] = 60,
  [1159] = 6, [1459] = 3600, [2367] = 3600, [2374] = 3600, [2378] = 3600, [2379] = 15, [2380] = 180, [2381] = 600,
  [3160] = 3600, [3164] = 3600, [3166] = 3600, [3169] = 6, [3219] = 3600, [3220] = 3600, [3222] = 3600, [3223] = 3600,
  [3267] = 7, [3268] = 7, [3593] = 3600, [3680] = 15, [4057] = 60, [4077] = 60, [4079] = 10, [4318] = 1800,
  [4941] = 90, [5020] = 300, [5021] = 300, [5024] = 10, [5257] = 300, [5579] = 0.1, [5665] = 600, [5909] = 600,
  [6114] = 300, [6405] = 180, [6512] = 600, [6615] = 30, [6724] = 10, [6727] = 30, [6902] = 120, [7178] = 1800,
  [7233] = 120, [7239] = 120, [7242] = 120, [7245] = 120, [7254] = 120, [7291] = 30, [7396] = 30, [7840] = 20,
  [7844] = 3600, [7926] = 8, [7927] = 8, [8070] = 12, [8091] = 1800, [8094] = 1800, [8095] = 1800, [8096] = 1800,
  [8097] = 1800, [8098] = 1800, [8099] = 1800, [8100] = 1800, [8101] = 1800, [8112] = 1800, [8113] = 1800,
  [8114] = 1800, [8115] = 1800, [8116] = 1800, [8117] = 1800, [8118] = 1800, [8119] = 1800, [8120] = 1800,
  [8202] = 1200, [8212] = 120, [8213] = 3600, [8892] = 20, [8898] = 1200, [8899] = 1200, [8900] = 1200, [9095] = 600,
  [9175] = 15, [9774] = 5, [10618] = 120, [10667] = 3600, [10668] = 3600, [10669] = 3600, [10692] = 3600,
  [10693] = 3600, [10838] = 8, [10839] = 8, [11319] = 1800, [11328] = 3600, [11334] = 3600, [11348] = 3600,
  [11349] = 3600, [11350] = 15, [11359] = 30, [11364] = 180, [11371] = 3600, [11389] = 3600, [11390] = 3600,
  [11392] = 18, [11396] = 3600, [11403] = 120, [11405] = 3600, [11406] = 300, [11407] = 3600, [11474] = 3600,
  [12174] = 1800, [12175] = 1800, [12176] = 1800, [12177] = 1800, [12178] = 1800, [12179] = 1800, [12257] = 5,
  [12438] = 10, [12561] = 60, [12608] = 600, [12686] = 15, [12733] = 30, [13141] = 20, [13183] = 10, [13234] = 600,
  [13278] = 4, [14530] = 10, [15229] = 15, [15231] = 1800, [15233] = 1800, [15279] = 600, [15822] = 12, [15852] = 600,
  [16053] = 60, [16321] = 10, [16322] = 20, [16323] = 1800, [16325] = 600, [16326] = 600, [16327] = 1800,
  [16329] = 600, [17038] = 1800, [17275] = 300, [17368] = 3, [17528] = 20, [17535] = 3600, [17537] = 3600,
  [17538] = 3600, [17539] = 3600, [17540] = 120, [17543] = 120, [17544] = 120, [17545] = 120, [17546] = 120,
  [17548] = 120, [17549] = 120, [17624] = 60, [17626] = 7200, [17627] = 7200, [17628] = 7200, [17629] = 7200,
  [18364] = 15, [18608] = 8, [18610] = 8, [18956] = 30, [18957] = 30, [19634] = 15, [19690] = 900, [19937] = 900,
  [20631] = 10, [20707] = 1800, [20762] = 1800, [20763] = 1800, [20764] = 1800, [20765] = 1800, [20875] = 900,
  [21171] = 120, [21425] = 120, [21794] = 16, [21866] = 16, [21920] = 3600, [21955] = 10, [21956] = 10, [22736] = 600,
  [22789] = 900, [22790] = 900, [22807] = 3600, [23097] = 5, [23126] = 300, [23131] = 5, [23132] = 5, [23179] = 1200,
  [23271] = 15, [23273] = 0.1, [23274] = 0.1, [23276] = 0.1, [23277] = 0.1, [23506] = 20, [23567] = 8, [23568] = 8,
  [23569] = 8, [23696] = 8, [23721] = 10, [23723] = 20, [23724] = 20, [23726] = 20, [23733] = 20, [23734] = 20,
  [23780] = 20, [23991] = 15, [24005] = 25, [24355] = 30, [24360] = 12, [24361] = 3600, [24363] = 3600, [24364] = 5,
  [24382] = 7200, [24383] = 7200, [24412] = 8, [24413] = 8, [24414] = 8, [24417] = 7200, [24498] = 15, [24499] = 20,
  [24542] = 15, [24543] = 20, [24544] = 20, [24546] = 15, [24574] = 20, [24658] = 20, [24661] = 20, [24707] = 25,
  [24828] = 3, [24869] = 24, [24884] = 10, [24998] = 15, [25037] = 900, [25688] = 1800, [25722] = 900, [25746] = 15,
  [25747] = 15, [25750] = 15, [25804] = 900, [25891] = 20, [25990] = 20, [26166] = 30, [26168] = 30, [26263] = 25,
  [26400] = 20, [26463] = 60, [26467] = 30, [26480] = 30, [27571] = 120, [27616] = 600, [27652] = 3600,
  [27653] = 3600, [27720] = 3600, [27721] = 3600, [27722] = 3600, [27723] = 3600, [28200] = 20, [28773] = 20,
  [28777] = 20, [28778] = 20, [28779] = 20, [28780] = 30, [28862] = 20, [28866] = 15, [29006] = 1800, [29055] = 25,
  [29332] = 3600, [29333] = 3600, [29334] = 3600, [29335] = 3600, [29388] = 12, [29506] = 20, [29602] = 20,
  [30020] = 10, [30088] = 3600, [30089] = 3600, [30090] = 3600, [30167] = 600, [30297] = 1800, [30331] = 7200,
  [30336] = 7200, [30338] = 7200, [370303] = 1800, [370336] = 3600, [370831] = 3600, [370832] = 3600, [411622] = 600,
  [412179] = 900, [416861] = 600, [418236] = 600, [421262] = 10, [421311] = 600, [424472] = 300, [426019] = 900,
  [426606] = 7200, [430352] = 7200, [430948] = 1800, [430949] = 1800, [430950] = 1800, [430951] = 1800,
  [430952] = 1800, [433813] = 20, [434488] = 30, [434851] = 4, [435218] = 30, [435563] = 3600, [436432] = 12,
  [438273] = 0.1, [439155] = 1800, [439959] = 1800, [440505] = 30, [445181] = 1200, [446398] = 2, [446580] = 1200,
  [446581] = 1200, [446582] = 1200, [459613] = 240, [460332] = 2700, [461324] = 600, [463864] = 3600, [469647] = 3600,
  [470345] = 8, [1227022] = 300, [1231091] = 5, [1245244] = 3600, [1245249] = 3600, [1249110] = 15, [1249113] = 15,
  [1250889] = 90, [1250918] = 3600, [1250920] = 3600, [1250922] = 3600, [1250924] = 3600, [1250925] = 3600,
  [1250926] = 3600, [1250928] = 3600, [1250931] = 3600, [1250932] = 3600, [1250940] = 3600, [1250941] = 3600,
  [1250942] = 3600, [1250944] = 3600, [1250948] = 3600, [1250971] = 3600, [1250972] = 3600, [1250974] = 3600,
  [1250976] = 3600, [1250978] = 3600, [1250979] = 3600, [1250981] = 3600, [1250984] = 3600, [1250985] = 3600,
  [1250986] = 3600, [1250988] = 3600, [1250989] = 3600, [1251919] = 30, [1251922] = 30, [1251923] = 30,
  [1251924] = 30, [1251931] = 30, [1251932] = 30, [1251933] = 30, [1251935] = 30, [1251936] = 30, [1251937] = 30,
  [1251938] = 30, [1251940] = 30, [1251942] = 30, [1251944] = 30, [1251945] = 30, [1251946] = 30, [1251947] = 30,
  [1251948] = 30, [1251986] = 20, [1252558] = 300, [1252559] = 300, [1252576] = 3600, [1265304] = 60, [1271266] = 60,
  [1282149] = 120, [1286814] = 1200, [1287571] = 15, [1289654] = 1296000, [1289714] = 60, [1290863] = 8,
  [1290865] = 8, [1290867] = 8, [1291097] = 15, [1291101] = 20, [1291103] = 15, [1291105] = 15, [1293740] = 7200,
  [1293741] = 7200, [1293742] = 7200, [1293743] = 7200, [1293820] = 20, [1296202] = 3600, [1297109] = 10,
  [1297448] = 10, [1297762] = 15, [1299351] = 300, [1299440] = 6, [1301167] = 5, [1302112] = 300, [1302285] = 3600,
  [1302303] = 3600, [1302833] = 10, [1302874] = 8, [1310077] = 3600, [1310655] = 600, [1312719] = 20, [1319421] = 30,
  [1326475] = 8, [1327736] = 3600, [1327737] = 3600, [1327738] = 3600, [1327751] = 3600, [1327753] = 3600,
  [1327754] = 3600, [1328032] = 3600, [1328118] = 600, [1328119] = 30, [1328127] = 3600,
}
hud.ITEM_OTHER = {   -- those a friend can be given
  [746] = true, [1159] = true, [1459] = true, [3267] = true, [3268] = true, [7926] = true, [7927] = true,
  [8070] = true, [8091] = true, [8094] = true, [8095] = true, [8096] = true, [8097] = true, [8098] = true,
  [8099] = true, [8100] = true, [8101] = true, [8112] = true, [8113] = true, [8114] = true, [8115] = true,
  [8116] = true, [8117] = true, [8118] = true, [8119] = true, [8120] = true, [9095] = true, [10838] = true,
  [10839] = true, [12174] = true, [12175] = true, [12176] = true, [12177] = true, [12178] = true, [12179] = true,
  [15229] = true, [15231] = true, [15233] = true, [15279] = true, [16322] = true, [16323] = true, [16325] = true,
  [16326] = true, [16327] = true, [16329] = true, [17368] = true, [18608] = true, [18610] = true, [20707] = true,
  [20762] = true, [20763] = true, [20764] = true, [20765] = true, [21794] = true, [21866] = true, [23567] = true,
  [23568] = true, [23569] = true, [23696] = true, [24412] = true, [24413] = true, [24414] = true, [27571] = true,
  [29006] = true, [30020] = true, [470345] = true, [1289714] = true, [1290863] = true, [1290865] = true,
  [1290867] = true, [1297109] = true, [1299440] = true, [1319421] = true, [1327754] = true, [1328119] = true,
}
S.DRUID = {}
-- Healer: Flask of Distilled Wisdom | Greater Mageblood Elixir | Lesser Mana Oil | Gizzard Gum / Cerebral Cortex Compound | Kreeg's Stout Beatdown / Rumsey Rum Black Label / Gordok Green Grog | Sage's Tea / Wicked Smoothie | Greater Cleric's Elixir | Elixir of Sages / Elixir of the Whale | Elixir of the Phalanx | Troll's Blood Elixir
S.DRUID.healer = { bis = { { 13511 }, { 250341 }, { 20747 }, { 8424, 8423 }, { 18284, 21151, 18269 }, { 249870, 249876 }, { 250333 }, { 250338, 250348 }, { 250329 }, { 3826 } }, basic = { { 13511 }, { 250341 }, { 20747 }, { 21151 }, { 249870, 249876 }, { 250333 }, { 250338, 250348 }, { 250329 }, { 3826 } } }
-- Cat: Flask of the Titans / Flask of Natural Precision | Elixir of the Mongoose / Elixir of Greater Agility | Juju Power / Elixir of Greater Strength | Juju Might / Winterfall Firewater | Greater Mageblood Elixir | Elixir of the Phalanx / Elixir of Greater Fortitude | Swiftstrike Steak / Flank au Poivre | Kreeg's Stout Beatdown / Rumsey Rum Black Label | Dense Weightstone / Dense Sharpening Stone
S.DRUID.cat = { bis = { { 13510, 274275 }, { 13452, 9187 }, { 12451, 9206 }, { 12460, 12820 }, { 250341 }, { 250329, 250335 }, { 250072, 250069 }, { 18284, 21151 }, { 12643, 12404 } }, basic = { { 13510, 274275 }, { 13452, 9187 }, { 9206 }, { 12820 }, { 250341 }, { 250329, 250335 }, { 250072, 250069 }, { 21151 }, { 12643, 12404 } } }
-- Bear: Flask of the Titans / Flask of Natural Precision | Juju Power / Elixir of Greater Strength | Elixir of the Mongoose | Juju Might / Winterfall Firewater | Elixir of the Phalanx | Gift of Arthas | Greater Mageblood Elixir | Clam Linguine / Savory Turtle Stew / Bear Bruscitti / Steaming Stag Steak | Dragonbreath Chili | Rumsey Rum Black Label | Lung Juice Cocktail | Dense Weightstone / Dense Sharpening Stone
S.DRUID.bear = { bis = { { 13510, 274275 }, { 12451, 9206 }, { 13452 }, { 12460, 12820 }, { 250329 }, { 9088 }, { 250341 }, { 250081, 250068, 250070, 250071 }, { 12217 }, { 21151 }, { 8411 }, { 12643, 12404 } }, basic = { { 13510, 274275 }, { 9206 }, { 13452 }, { 12820 }, { 250329 }, { 9088 }, { 250341 }, { 250081, 250068, 250070, 250071 }, { 12217 }, { 21151 }, { 12643, 12404 } } }
-- Balance: Flask of Supreme Power | Greater Arcane Elixir | Elixir of Nature Power | Elixir of the Owl | Greater Mageblood Elixir | Baked Salmon / Lobster Stew | Wizard Oil
S.DRUID.balance = { bis = { { 13512 }, { 13454 }, { 250343 }, { 250337 }, { 250341 }, { 13935, 13933 }, { 20750 } }, basic = { { 13512 }, { 13454 }, { 250343 }, { 250337 }, { 250341 }, { 13935, 13933 }, { 20750 } } }
  end
  consSets()
end
hud.showItem = function(s, def)
  local total, best = hud.itemInfo(def)
  local buff, from = hud.itemBuff(def)
  local id = def.iconItem or best or from or def.ids[1]
  local tex
  pcall(function() tex = C_Item.GetItemIconByID(id) end)
  tex = tex or 134400
  if s.itemTex ~= tex then s.icon:SetTexture(tex); s.itemTex = tex end
  glow(s)
  s.count:SetText(total > 0 and total or "")
  if def.user and not hud.countable(id) and not hud.charged[id] then s.count:SetText("") end   -- F: a trinket you put there shows no "1"
  if buff then   -- lit, its time left, no count
    if buff.aura then showAura(s, buff.aura, "player")
    else
      s.icon:SetDesaturated(false); s:SetAlpha(1)
      if buff.dur > 0 then s.cd:SetCooldown(buff.exp - buff.dur, buff.dur) else s.cd:Clear() end
    end
    s.count:SetText("")
    return true   -- (for the consumables bag)
  end
  local cooling, start, dur = hud.itemCooling(best or def.ids[1])
  if cooling then   -- step 7: gray (it kept its colour, at 60%, before)
    s.cd:SetCooldown(start, dur); s.icon:SetDesaturated(true); s:SetAlpha(0.6)
  else
    s.cd:Clear(); s.icon:SetDesaturated(total == 0); s:SetAlpha(total > 0 and 1 or 0.35)
  end
end

-- F step 2 (2026-12-18 [B]), his ask (12-16 21:5x): Action bar mode's slots take what the game's bars take, so an item
-- (from the bags or a bar) or a macro (the macro page) can go in a slot, dropped there in Edit mode (E.takeCursor).
-- An item is an item slot of one ID, kept even at none (dimmed with no count, as Blizzard's bar keeps it), its count
-- shown only for what stacks or is used up. A macro is known by its name (a new macro moves the others' indexes); it
-- shows the macro's picture, or, where that is the question mark (#showtooltip), what it casts now, and that spell's
-- or item's cooldown. A macro deleted or renamed shows nothing; made again under the name, it is back. In Action bar
-- mode they cast (the bar file: an item "/use item:<ID>", a macro its own text); otherwise they only show. Neither
-- goes in a share code (a code carries 2-character name hashes, and a macro is the character's own).
hud.countable = function(id)
  local c, n
  pcall(function() c = C_Item.IsConsumableItem(id) end)
  if plain(c) then return true end
  pcall(function() n = C_Item.GetItemMaxStackSizeByID(id) end)
  n = plain(n)
  return type(n) == "number" and n > 1
end
hud.macroIndex = function(def)
  local i
  pcall(function() i = GetMacroIndexByName(def.macro) end)
  i = plain(i)
  return (type(i) == "number" and i > 0) and i or nil
end
-- the macro's index, then what it casts now: a spell's ID, or else an item's ID (from its link)
hud.macroAction = function(def)
  local i = hud.macroIndex(def)
  if not i then return nil end
  local sid, iid
  pcall(function()
    local a, _, c = GetMacroSpell(i)   -- Forever: the spell's ID (the old client: name, rank, ID)
    a, c = plain(a), plain(c)
    sid = type(a) == "number" and a or (type(c) == "number" and c) or nil
  end)
  if not sid then
    pcall(function()
      local _, link = GetMacroItem(i)
      link = plain(link)
      iid = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
    end)
  end
  return i, sid, iid
end
hud.macroShown = function(def) return hud.macroIndex(def) ~= nil end
hud.macroTexture = function(def, i, sid, iid)
  if not i then i, sid, iid = hud.macroAction(def) end
  if not i then return nil end
  local tex
  pcall(function() local _, t = GetMacroInfo(i); tex = plain(t) end)
  if tex == 134400 or (type(tex) == "string" and tex:lower():find("questionmark")) then tex = nil end
  if not tex and sid then pcall(function() tex = plain(C_Spell.GetSpellTexture(sid)) end) end
  if not tex and iid then pcall(function() tex = plain(C_Item.GetItemIconByID(iid)) end) end
  return tex
end
hud.macroBody = function(def)
  local i, body = hud.macroIndex(def), nil
  if i then pcall(function() body = plain((select(3, GetMacroInfo(i)))) end) end
  return (type(body) == "string" and body ~= "") and body or nil
end
hud.showMacro = function(s, def)
  local i, sid, iid = hud.macroAction(def)
  local tex = hud.macroTexture(def, i, sid, iid) or 134400
  if s.itemTex ~= tex then s.icon:SetTexture(tex); s.itemTex = tex end
  glow(s); s.icon:SetDesaturated(false); s:SetAlpha(1); s.count:SetText("")
  if sid then
    showCooldown(s, sid)
  elseif iid then
    local n
    pcall(function() n = C_Item.GetItemCount(iid) end)
    n = plain(n) or 0
    if hud.countable(iid) then s.count:SetText(n) end
    local cooling, start, dur = hud.itemCooling(iid)
    if cooling then s.cd:SetCooldown(start, dur); s:SetAlpha(0.6)
    else s.cd:Clear(); s.icon:SetDesaturated(n == 0); s:SetAlpha(n > 0 and 1 or 0.35) end
  else
    s.cd:Clear()
  end
end
-- an item's or macro's name (the Add list), and its label: a macro's own name, as Blizzard's bar writes it; an item's
-- first word, as a spell's (the client names it; an item not in its cache yet has none until GET_ITEM_INFO_RECEIVED)
hud.userName = function(def)
  if def.kind == "macro" then return def.macro end
  local n
  pcall(function() n = C_Item.GetItemNameByID(def.ids[1]) end)
  n = plain(n)
  return type(n) == "string" and n or nil
end
hud.userLabel = function(def)
  local n = hud.userName(def) or ""
  if def.kind == "item" then n = n:match("^(%S+)") or n end
  return n
end

-- 2.1.35: a haste proc read from a probe spell's cast time (Nature's Grace from Wrath). hud.cpBase
-- is the probe's usual time: taken out of combat without the buff, and raised whenever a longer
-- time is seen (gear changes). A proc's 3 s start from the first fast reading; a reading still fast
-- after 3 s is taken as a fresh proc.
hud.showCastProc = function(s, def)
  local ct
  pcall(function() local i = C_Spell.GetSpellInfo(LOC.loc(def.probe)); ct = i and plain(i.castTime) end)
  local hidden = aurasHidden()
  local real = (not hidden) and readAura("player", "HELPFUL", def.name) or nil
  if ct and ct > 0 then
    if (not hidden and not real) or not hud.cpBase or ct > hud.cpBase then hud.cpBase = ct end
  end
  local now, exp = GetTime(), nil
  if real then
    exp = plain(real.expirationTime)
  elseif hidden and ct and hud.cpBase and ct <= hud.cpBase * def.factor then
    if not hud.cpAt or now - hud.cpAt >= def.dur then hud.cpAt = now end
    exp = hud.cpAt + def.dur
  else
    hud.cpAt = nil
  end
  glow(s); s.count:SetText("")
  if exp and exp > now then
    s.icon:SetDesaturated(false); s:SetAlpha(1); s.cd:SetCooldown(exp - def.dur, def.dur)
  else
    s.icon:SetDesaturated(true); s:SetAlpha(1); s.cd:Clear()
  end
end

hud.readTalents = function()
  local found = {}
  local ok = pcall(function()
    local sg = C_SpecializationInfo.GetActiveSpecGroup()
    local cfg = plain(C_SpecializationInfo.GetCombatConfigIDForSpecGroup(sg))
    local info = cfg and C_Traits.GetConfigInfo(cfg)
    if not (info and info.treeIDs) then error("no talent config") end
    for _, tree in ipairs(info.treeIDs) do
      for _, node in ipairs(C_Traits.GetTreeNodes(tree) or {}) do
        local n = C_Traits.GetNodeInfo(cfg, node)
        local rank = n and plain(n.currentRank)
        if rank and rank > 0 and n.activeEntry then
          local e = C_Traits.GetEntryInfo(cfg, n.activeEntry.entryID)
          local d = e and C_Traits.GetDefinitionInfo(e.definitionID)
          local name = d and (LOC.en(plain(d.overrideName)) or spellNameOf(d.spellID))
          if name then found[name] = rank end
        end
      end
    end
  end)
  hud.talents = ok and found or nil
end

-- 2.1.9: charge counters kept from your casts (Eclipse): gain on one spell, spend on another.
hud.stacks = {}
hud.onStackCast = function(spellID)
  local name = spellNameOf(spellID)
  if not name then return end
  for _, mode in pairs(MODES) do
    for _, def in ipairs(mode.slots) do
      if def.kind == "stacks" and (name == def.gain or name == def.spend) then
        local st = hud.stacks[def.name] or { n = 0, exp = 0 }
        hud.stacks[def.name] = st
        if GetTime() >= st.exp then st.n = 0 end
        if name == def.gain then
          st.n = math.min(def.max, st.n + def.gainN); st.exp = GetTime() + def.dur
        elseif st.n > 0 then
          st.n = st.n - 1
        end
      end
    end
  end
end

local function innervateActive()
  if innervateCast and GetTime() >= innervateCast.start + innervateCast.duration then innervateCast = nil end
  return innervateCast
end

---------------------------------------------------------------------------------------------
-- Mirrors (2.2.0): the real aura in combat, drawn by Blizzard.
--
-- In combat Forever hides auras from addon code, which is why debuffs ran on cast timers and
-- buffs on memory. Blizzard's AuraContainer (CustomAuraContainerTemplate, Forever 1.60.1) still
-- draws them: the addon hands it a spell-ID filter and a Texture, Cooldown and FontString of
-- its own, and Blizzard fills them in. Nothing can be read back, and while auras are secret
-- the drawn button refuses all addon access, so:
--   * each tracked aura has one mirror, pinned out of combat to an anchor frame of ours; the
--     anchor follows whichever slot shows that aura in the current form;
--   * in combat the slot underneath draws the "not up" picture (grey, or the cooldown); the
--     mirror covers it while the aura is there and vanishes when it is not;
--   * the green "up" glow of active and debuffcd slots is the mirror's own child texture, so it
--     shows exactly while the aura does; the slot never draws it under a mirror.
-- Built from Blizzard's own source (Blizzard_AuraContainer). Tested on Forever with ACProbe
-- 0.1.0/0.1.1 (2026-10-06): real auras drawn in combat, the buttons refused to addon code,
-- slots switched on and off in combat. Spell IDs: every rank in the spellbook (Forever lists
-- them all), the highest rank by name, and any ID read off a readable aura (kept in
-- DevilHUDDB.auraIDs: another druid's Mark rank), and for the procs, which no spellbook lists,
-- their buff IDs from game data (hud.procIDs). Where the client has no AuraContainer, or with
-- /devilhud mirrors off, the old timers run as before.
-- Everything lives on hud: the main chunk is at Lua 5.1's 200-local limit.
---------------------------------------------------------------------------------------------
hud.mir = { list = {}, byKey = {}, book = {} }

-- The procs' buff IDs, which no spellbook lists: from Forever's own game data (wago DB2,
-- wow_cn_beta 1.60.1.70235, SpellEffect). Omen of Clarity (16864) triggers Clearcasting 16870;
-- Nature's Grace the talent (16880) triggers the buff 16886. Eclipse's buff, not the talent
-- (408248): 408255, the one his own game recorded (auraIDs, 2026-10-06). IDs read in game join them.
hud.procIDs = { ["Clearcasting"] = { 16870 }, ["Nature's Grace"] = { 16886 }, ["Eclipse"] = { 408255 } }

-- Which auras get a mirror, as { unit, filter } pairs. 2.2.0: the procs too (Plain's Clearcasting
-- icon, Eclipse, Nature's Grace); the Clearcasting brackets stay the HUD's own drawing.
hud.mirSpecs = function(def)
  local k = def.kind
  if k == "buff" or k == "stacks" or k == "castproc" then return { { "player", "HELPFUL" } } end
  if k == "debuff" then return { { "target", "HARMFUL|PLAYER" } } end
  if k == "debuffcd" then return { { "target", "HARMFUL|PLAYER", rim = true } } end
  -- A heal over time: on a friendly target, else on you (as the slot reads it).
  if k == "hot" then return { { "target", "HELPFUL|PLAYER" }, { "player", "HELPFUL", own = true } } end
  if k == "active" then
    local t = { { "player", "HELPFUL", rim = true } }
    if def.onTarget then t[2] = { "target", "HELPFUL|PLAYER", rim = true } end
    return t
  end
end

hud.mirScanBook = function()
  local book = {}
  pcall(function()
    local bank = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or "player"
    for i = 1, C_SpellBook.GetNumSpellBookSkillLines() do
      local li = C_SpellBook.GetSpellBookSkillLineInfo(i)
      if li and li.itemIndexOffset and li.numSpellBookItems then
        for j = li.itemIndexOffset + 1, li.itemIndexOffset + li.numSpellBookItems do
          local info = C_SpellBook.GetSpellBookItemInfo(j, bank)
          local n, id = info and LOC.en(plain(info.name)), info and plain(info.spellID)
          if n and id then book[n] = book[n] or {}; book[n][id] = true end
        end
      end
    end
  end)
  hud.mir.book, hud.mir.scanned, hud.mir.dirty = book, true, true
end

-- An aura read while readable carries its spell ID: keep it, so a rank the spellbook lacks
-- (another druid's Mark) joins the filter at the next chance out of combat.
hud.mirLearn = function(name, aura)
  if not db or secret(aura) or type(aura) ~= "table" then return end
  local id = plain(aura.spellId)
  if not id then return end
  db.auraIDs = db.auraIDs or {}
  local t = db.auraIDs[name]
  if t and t[id] then return end
  if not t then t = {}; db.auraIDs[name] = t end
  t[id] = true
  hud.mir.dirty = true
end

hud.mirIDs = function(m)
  local ids, n, sig = {}, 0, {}
  local function put(id) if id and not ids[id] then ids[id] = true; n = n + 1; sig[#sig + 1] = id end end
  for _, name in ipairs(m.names) do
    for id in pairs(hud.mir.book[name] or {}) do put(id) end
    local id
    pcall(function() id = plain(C_Spell.GetSpellInfo(LOC.loc(name)).spellID) end)
    put(id)
    for id2 in pairs(db.auraIDs and db.auraIDs[name] or {}) do put(id2) end
    for _, id3 in ipairs(hud.procIDs[name] or {}) do put(id3) end
  end
  table.sort(sig)
  return ids, n, table.concat(sig, ",")
end

-- The theme's touches: the stack count outlined where the slots' numbers are, and the green
-- "up" glow drawn as glow(s, 0.2, 1, 0.3) draws it on a slot.
hud.mirRim = function(m)
  local fs = m.countFS
  if fs then
    if not m.countFont then local file, size, flags = fs:GetFont(); m.countFont = { file, size, flags } end
    local o = m.countFont
    if o[1] then fs:SetFont(o[1], o[2], theme.outline and "OUTLINE" or o[3]) end
  end
  local t = m.rimTex
  if not t then return end
  t:ClearAllPoints()
  if theme.glowTex then
    t:SetTexture(theme.glowTex); t:SetBlendMode("ADD")
    t:SetPoint("TOPLEFT", -theme.glowPad, theme.glowPad); t:SetPoint("BOTTOMRIGHT", theme.glowPad, -theme.glowPad)
  else
    t:SetColorTexture(1, 1, 1, 1); t:SetBlendMode("BLEND")
    t:SetPoint("TOPLEFT", -2, 2); t:SetPoint("BOTTOMRIGHT", 2, -2)
  end
  t:SetVertexColor(0.2, 1, 0.3, 0.9)
end

-- The regions Blizzard fills. They must be children of the button.
hud.mirInit = function(m, b)
  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints()
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b:SetIcon(icon)
  local cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
  cd:SetAllPoints()
  cd:SetDrawEdge(false)
  cd.noCooldownCount = true   -- OmniCC: Blizzard draws this one's numbers
  if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false) end
  hud.fitCountdown(cd, SMALL)   -- the mirrors carry buffs, mostly on the small row; mirPlace refits
  m.cd = cd
  b:SetDurationCooldown(cd)
  local count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  count:SetPoint("BOTTOMRIGHT", -1, 1)
  b:SetApplicationCount(count)
  m.countFS = count
  if m.rim then m.rimTex = b:CreateTexture(nil, "BACKGROUND") end
  pcall(hud.mirRim, m)
end

-- Built once, out of combat, after the spellbook is read: two containers (you, your target)
-- and one mirror per tracked aura across every form, all switched off until placed.
hud.mirBuild = function()
  local M = hud.mir
  if M.built or M.failed or not M.scanned or not db or db.mirrors == false or InCombatLockdown() then return false end
  M.built = true
  local ok, err = pcall(function()
    M.c = {}
    for i, unit in ipairs({ "player", "target" }) do
      local c = CreateFrame("AuraContainer", nil, hud, "CustomAuraContainerTemplate")
      assert(c and c.AddAuraSlot, "no AuraContainer")
      c:SetPoint("TOPLEFT")
      c:SetSize(1, 1)
      c:SetFrameLevel((hud:GetFrameLevel() or 1) + 6 + i)   -- over the slots, under their frames (+8); 2026-12-08: was + 5 + i, over the ants (hud.healBuild)
      c:SetUnit(unit)
      M.c[unit] = c
    end
  end)
  if not ok then M.failed, M.c = tostring(err), nil; return false end
  local function add(def)
    local specs = hud.mirSpecs(def)
    if not specs then return end
    def.mirrors = {}
    for _, sp in ipairs(specs) do
      local key = def.kind .. "|" .. sp[1] .. "|" .. sp[2] .. "|" .. def.name
      if not M.byKey[key] then
        local m = { key = key, unit = sp[1], filter = sp[2], rim = sp.rim, own = sp.own, names = { def.name } }
        for _, a in ipairs(def.alt or {}) do m.names[#m.names + 1] = a end
        m.anchor = CreateFrame("Frame", nil, hud)
        m.anchor:SetSize(1, 1)
        local ids
        ids, m.n, m.sig = hud.mirIDs(m)
        local c = M.c[m.unit]
        local okA, btn = pcall(c.AddAuraSlot, c, key, m.filter,
          { candidateFilters = { includeSpellIDs = ids }, initializeFrame = function(b) hud.mirInit(m, b) end })
        if okA and btn then
          m.btn = btn
          pcall(function() btn:ClearAllPoints(); btn:SetAllPoints(m.anchor); btn:EnableMouse(false) end)
          pcall(c.SetAuraSlotEnabled, c, key, false)
          M.byKey[key] = m
          M.list[#M.list + 1] = m
        else
          M.errors = (M.errors or 0) + 1
        end
      end
      if M.byKey[key] then def.mirrors[#def.mirrors + 1] = M.byKey[key] end
    end
  end
  for _, mode in pairs(MODES) do
    for _, d in ipairs(mode.slots) do add(d) end
    for _, d in ipairs(mode.long or {}) do add(d) end
  end
  for _, d in ipairs(BUFFROW) do add(d) end
  for _, d in ipairs(hud.racial) do add(d) end   -- 2.5.0: this race's racials
  for _, c in pairs(M.c) do pcall(c.SetEnabled, c, true) end
  M.dirty = false
  return true
end

-- A slot whose aura Blizzard is drawing: mirrors built, on, and with IDs to match.
hud.mirLive = function(def)
  local ms = hud.mir.c and db.mirrors ~= false and def.mirrors
  return (ms and ms[1] and ms[1].n > 0) and true or false
end

-- Placement, by buildSlots: every mirror off, then each shown slot's mirrors on its slot.
hud.mirClearWants = function() for _, m in ipairs(hud.mir.list) do m.want = false end end
hud.mirPlace = function(def, s)
  for _, m in ipairs(def.mirrors or {}) do
    m.anchor:ClearAllPoints()
    m.anchor:SetAllPoints(s)
    if m.cd and s.size then hud.fitCountdown(m.cd, s.size) end
    m.want = true
  end
end
-- A heal over time on you counts only while no friendly target is selected.
hud.mirOwn = function(def, wanted)
  for _, m in ipairs(def.mirrors or {}) do if m.own then m.off = not wanted end end
end
-- Switch mirrors on and off: container calls, allowed in combat (measured).
hud.mirApply = function()
  local M = hud.mir
  if not M.c then return end
  local on = db.mirrors ~= false
  for _, m in ipairs(M.list) do
    local want = (on and m.want and not m.off and m.n > 0) and true or false
    if want ~= (m.on or false) then
      local c = M.c[m.unit]
      if pcall(c.SetAuraSlotEnabled, c, m.key, want) then m.on = want end
    end
  end
end
-- New spell IDs (a rank learned, an aura seen) reach the filters out of combat.
hud.mirRefresh = function()
  local M = hud.mir
  if not M.c or InCombatLockdown() then return end
  if M.themeDirty then M.themeDirty = nil; for _, m in ipairs(M.list) do pcall(hud.mirRim, m) end end
  if not M.dirty then return end
  M.dirty = false
  for _, m in ipairs(M.list) do
    local ids, n, sig = hud.mirIDs(m)
    if sig ~= m.sig then
      local c = M.c[m.unit]
      if pcall(c.SetAuraSlotCandidateFilters, c, m.key, { includeSpellIDs = ids }) then m.n, m.sig = n, sig end
    end
  end
end
-- The target container does not follow target changes by itself.
hud.mirTarget = function()
  local c = hud.mir.c and hud.mir.c.target
  if c then pcall(c.UpdateAllAuras, c) end
end
hud.mirTheme = function() hud.mir.themeDirty = true; hud.mirRefresh() end
-- The slot under a live mirror, in combat: not up. Only the icon dims, so a label stays as
-- bright as the aura Blizzard may be drawing over it.
hud.mirUnder = function(s)
  s:SetAlpha(1)
  s.icon:SetDesaturated(true)
  s.icon:SetAlpha(0.35)
  s.cd:Clear()
  s.count:SetText("")
end
hud.mirStatus = function()
  local M = hud.mir
  if db.mirrors == false then return T("off") end
  if M.failed then return T("unavailable on this client") end
  if not M.c then return T("not built yet (out of combat, after the spellbook loads)") end
  local live = 0
  for _, m in ipairs(M.list) do if m.on then live = live + 1 end end
  return T("on, %d built, %d showing in this form%s"):format(#M.list, live, M.errors and T(", %s failed"):format(tostring(M.errors)) or "")
end

local function showActive(s, def)
  -- 2.2.0: under a live mirror in combat, the cooldown (Innervate's cast timer still shows,
  -- it may sit on someone the mirror cannot see); the mirror draws the buff and its glow.
  local mirrored = hud.mirLive(def)
  if mirrored and aurasHidden() then
    local cast = def.name == "Innervate" and innervateActive() or nil
    if s.note then
      if cast and cast.name then pcall(s.note.SetText, s.note, cast.name) else s.note:SetText("") end
    end
    if cast then
      s.icon:SetDesaturated(false); s:SetAlpha(1); s.count:SetText("")
      s.cd:SetCooldown(cast.start, cast.duration)
      glow(s, 0.2, 1, 0.3)
    else
      glow(s)
      showCooldown(s, def.name)
    end
    return
  end
  local aura, unit = findAura("player", "HELPFUL", def.name), "player"
  if not aura and def.onTarget and plain(UnitExists("target")) and plain(UnitIsFriend("player", "target")) then
    aura, unit = findAura("target", "HELPFUL|PLAYER", def.name), "target"
  end
  local cast = def.name == "Innervate" and innervateActive() or nil
  -- On you means a self-cast, whatever the sent name said.
  if cast and unit == "player" and aura then cast.name = nil end
  if s.note then
    if cast and cast.name then pcall(s.note.SetText, s.note, cast.name) else s.note:SetText("") end
  end
  if aura then
    showAura(s, aura, unit)
    if mirrored then glow(s) else glow(s, 0.2, 1, 0.3) end   -- 2.2.0: the mirror's own rim glows
  elseif cast then
    s.icon:SetDesaturated(false); s:SetAlpha(1); s.count:SetText("")
    s.cd:SetCooldown(cast.start, cast.duration)
    glow(s, 0.2, 1, 0.3)
  else
    glow(s)
    showCooldown(s, def.name)
  end
end

-- 2.2.1, his ask (2026-10-06): "We need the test to populate all of the icons for each
-- respective form im in, or balance/resto/leveling depending on what im set to." For the
-- Test's 15 seconds every slot of the display in use is drawn lit, as if each spell were up:
-- a running timer on spells, buffs and debuffs (Mark and Thorns long ones), a count on
-- consumables (what you carry, or 5), Eclipse at full stacks, Omen of Clarity ready. Timers
-- are staggered by slot so the row doesn't read as one sweep. Nothing real is touched.
hud.testLen = { debuff = 18, hot = 15, debuffcd = 20, active = 15, buff = 15, cd = 24, castproc = 15 }
hud.showTest = function(s, def, i)
  glow(s); s.icon:SetDesaturated(false); s.icon:SetAlpha(1); s.icon:SetVertexColor(1, 1, 1)
  s:SetAlpha(1); s.count:SetText("")
  if s.note then s.note:SetText(def.name == "Innervate" and T("Test Player") or "") end
  if def.kind == "item" then
    local total, best = hud.itemInfo(def)
    local tex
    pcall(function() tex = C_Item.GetItemIconByID(def.iconItem or best or def.ids[1]) end)
    tex = tex or 134400
    if s.itemTex ~= tex then s.icon:SetTexture(tex); s.itemTex = tex end
    s.count:SetText(total > 0 and total or 5); s.cd:Clear()
    return true
  end
  if def.kind == "macro" then   -- F: its picture, no timer
    local tex = hud.macroTexture(def) or 134400
    if s.itemTex ~= tex then s.icon:SetTexture(tex); s.itemTex = tex end
    s.cd:Clear()
    return true
  end
  if def.kind == "icd" then s.cd:Clear(); return true end
  local len
  if def.selfBuff then len = def.name == "Thorns" and 600 or 1800
  elseif def.kind == "stacks" then len = def.dur; s.count:SetText(def.max)
  else len = hud.testLen[def.kind] or 15 end
  local into = ((i or 1) % 4) * 0.15 * len   -- how far each timer has already run
  s.cd:SetCooldown(testUntil - 15 - into, len)
  if def.kind == "active" or def.kind == "debuffcd" then glow(s, 0.2, 1, 0.3) end
  return true
end

function hud.showSlotKind(s, def, hasTarget, i)   -- 2.5.3: was showSlot, now wrapped by it (range, below)
  if hud.testing then return hud.showTest(s, def, i) end
  -- 2.2.0: with a live mirror, in combat the slot draws "not up" and Blizzard's mirror covers
  -- it while the aura is there (see Mirrors above). Out of combat the real read runs as before.
  local mirrored = hud.mirLive(def)
  local under = mirrored and aurasHidden()
  if not under then s.icon:SetAlpha(1) end
  if def.kind == "buff" then
    if under then glow(s); hud.mirUnder(s); return nil end
    local aura = findAnyAura("player", "HELPFUL", def)
    -- 2.1.14: the menu's Test lights Plain's Clearcasting icon, as it does the brackets.
    if not aura and def.ccIcon and GetTime() < testUntil then aura = { duration = 15, expirationTime = testUntil } end
    showAura(s, aura, "player")
    if def.warn then
      -- Missing: a red glow at half strength (1.7.1, his ask: "a little less pronounced").
      if aura then glow(s) else glow(s, 1, 0.15, 0.1, 0.5); s:SetAlpha(0.8) end
    end
    return aura
  elseif def.kind == "debuff" then
    if under then hud.mirUnder(s); return end
    local aura = hasTarget and findAura("target", "HARMFUL|PLAYER", def.name) or nil
    local timer = (hasTarget and not aura and aurasHidden()) and castTimerFor(def.name) or nil   -- 2.1.33: memory only while hidden
    if timer then
      -- Estimated from your cast; the real aura is unreadable in combat.
      s.icon:SetDesaturated(false); s:SetAlpha(1); s.count:SetText("")
      s.cd:SetCooldown(timer.start, timer.duration)
    else
      showAura(s, aura, "target")
    end
  elseif def.kind == "hot" then
    -- On a friendly target, the target's; otherwise the heal went on you (self-cast with
    -- no target or an enemy targeted), so yours.
    local friend = hasTarget and plain(UnitIsFriend("player", "target"))
    if mirrored then hud.mirOwn(def, not friend) end
    if under then hud.mirUnder(s); return end
    if not friend then showAura(s, findAura("player", "HELPFUL", def.name), "player"); return end
    local aura = friend and findAura("target", "HELPFUL|PLAYER", def.name) or nil
    local timer = (friend and not aura and aurasHidden()) and castTimerFor(def.name) or nil   -- 2.1.33
    if timer then
      s.icon:SetDesaturated(false); s:SetAlpha(1); s.count:SetText("")
      s.cd:SetCooldown(timer.start, timer.duration)
    else
      showAura(s, aura, "target")
    end
  elseif def.kind == "debuffcd" then
    -- Ready / on the target / cooling down.
    if under then glow(s); showCooldown(s, def.name); return end
    local aura = hasTarget and findAura("target", "HARMFUL|PLAYER", def.name) or nil
    local timer = (hasTarget and not aura and aurasHidden()) and castTimerFor(def.name) or nil   -- 2.1.33: memory only while hidden
    if aura then
      showAura(s, aura, "target")
      if mirrored then glow(s) else glow(s, 0.2, 1, 0.3) end   -- 2.2.0: the mirror's own rim glows
    elseif timer then
      s.icon:SetDesaturated(false); s:SetAlpha(1); s.count:SetText("")
      s.cd:SetCooldown(timer.start, timer.duration); glow(s, 0.2, 1, 0.3)
    else
      glow(s); showCooldown(s, def.name)
    end
  elseif def.kind == "active" then
    showActive(s, def)
  elseif def.kind == "item" then
    hud.showItem(s, def)
  elseif def.kind == "macro" then   -- F step 2
    hud.showMacro(s, def)
  elseif def.kind == "castproc" then
    if under then glow(s); hud.mirUnder(s); return end   -- 2.2.0: the real proc, no cast-time guess
    hud.showCastProc(s, def)
  elseif def.kind == "stacks" then
    local st = hud.stacks[def.name] or { n = 0, exp = 0 }
    hud.stacks[def.name] = st
    if under then glow(s); hud.mirUnder(s); return end   -- 2.2.0: Blizzard's count over the real buff
    if not aurasHidden() then          -- the real buff, whenever it can be read
      local a = findAura("player", "HELPFUL", def.name)
      if a then
        st.n = plain(a.applications) or 1
        if st.n == 0 then st.n = 1 end
        st.exp = plain(a.expirationTime) or 0
        if db and not db.eclipseSeen then db.eclipseSeen = true end
      else
        st.n = 0
      end
    end
    glow(s)
    if st.n > 0 and GetTime() < st.exp then
      s.icon:SetDesaturated(false); s:SetAlpha(1); s.count:SetText(st.n)
      s.cd:SetCooldown(st.exp - def.dur, def.dur)
    else
      st.n = 0
      s.icon:SetDesaturated(true); s:SetAlpha(1); s.count:SetText(""); s.cd:Clear()
    end
  elseif def.kind == "icd" then
    glow(s); s.count:SetText("")
    local at = hud.omenAt
    if at and GetTime() < at + def.icd then
      s.icon:SetDesaturated(true); s:SetAlpha(1)
      s.cd:SetCooldown(at, def.icd)
    else
      s.icon:SetDesaturated(false); s:SetAlpha(1); s.cd:Clear()
    end
  else
    showCooldown(s, def.name)
    if def.manaTint then
      local ok, _, noMana = pcall(C_Spell.IsSpellUsable, LOC.loc(def.name))
      if ok and plain(noMana) then s.icon:SetVertexColor(0.4, 0.5, 1) else s.icon:SetVertexColor(1, 1, 1) end
    end
  end
end

-- 2.5.3 (Class HUD 0.1.9's, the same code in every HUD): a player's ask on Class HUD's page, "Any way to have the
-- skill icons detect range?"; his "yes go for it", then "we want all of our addons to be homoginized". Red, as
-- on Blizzard's bars, when the game says your target is out of the slot's spell's range. Forever answers
-- C_Spell.IsSpellInRange in a fight, in the open world and in dungeons (his readings, 2026-11-22, the dungeon one on
-- a druid's Moonfire). No target, a spell with no range or the wrong kind of target (a heal on an enemy), an unknown
-- spell or a hidden answer all say nil: no red. Slots that read you (buffs) or no spell (items, the proc timer)
-- never ask. Range's red covers Shifting Power's blue.
hud.noRange = { buff = true, item = true, imbue = true, totem = true, icd = true, macro = true }   -- F: a macro, no name to ask by
hud.outOfRange = function(def)
  if hud.noRange[def.kind] then return false end
  local f = (C_Spell and C_Spell.IsSpellInRange) or IsSpellInRange
  if not f then return false end
  local ok, r = pcall(f, LOC.loc(def.name), "target")
  if not ok then return false end
  r = plain(r)
  return r == false or r == 0   -- the old global answers 1/0
end
local function showSlot(s, def, hasTarget, i)
  if s.rangeRed then s.icon:SetVertexColor(1, 1, 1); s.rangeRed = nil end   -- only the red this drew, before the kind's own
  local aura = hud.showSlotKind(s, def, hasTarget, i)
  s.rangeDef = (hasTarget and not hud.testing) and def or nil   -- what the range ticker asks about
  if s.rangeDef and hud.outOfRange(def) then s.icon:SetVertexColor(1, 0.3, 0.3); s.rangeRed = true end
  return aura
end

-- 2.2.1: icons by file ID, for spells this character hasn't learned: the client gives a
-- spell's texture by name only once it is known, so the Test (which shows every slot) drew
-- "?" for them (his report, 2026-10-06). Each is the druid skill line's copy of the spell in
-- Forever's own tables (SpellName, SkillLineAbility, SpellMisc on wago.tools, build
-- 1.60.1.70245). Used only when the name gives nothing.
hud.iconFile = {
  ["Barkskin"] = 136097, ["Bash"] = 132114, ["Challenging Roar"] = 132117,
  ["Dash"] = 132120, ["Demoralizing Roar"] = 132121, ["Enrage"] = 132126,
  ["Entangling Roots"] = 136100, ["Faerie Fire"] = 136033, ["Feral Charge"] = 132183,
  ["Feral Charge (Bear)"] = 132183, ["Frenzied Regeneration"] = 132091,
  ["Gift of the Wild"] = 136078, ["Growl"] = 132270, ["Hurricane"] = 136018,
  ["Innervate"] = 136048, ["Insect Swarm"] = 136045, ["Lacerate"] = 132131,
  ["Mark of the Wild"] = 136078, ["Moonfire"] = 136096, ["Nature's Grace"] = 136062,
  ["Nature's Grasp"] = 136063, ["Nature's Swiftness"] = 136076, ["Omen of Clarity"] = 136017,
  ["Primal Bite"] = 132278, ["Rake"] = 132122, ["Regrowth"] = 136085, ["Rejuvenation"] = 136081,
  ["Rip"] = 132152, ["Shifting Power"] = 538514, ["Swiftmend"] = 134914, ["Thorns"] = 136104,
  ["Tiger's Fury"] = 132242, ["Wild Growth"] = 236153,
}
for _, d in ipairs(hud.racial) do hud.iconFile[d.name] = hud.iconFile[d.name] or d.file end   -- 2.5.0: racials

-- A spell entry's picture: for its slot, and (2.4.7) for edit mode's list of the other forms' icons.
function hud.defTexture(def)
  if def.kind == "macro" then return hud.macroTexture(def) end   -- F step 2
  local tex = def.icon   -- 2.1.14: a fixed icon for buffs that are no spell of yours
  if not tex and def.iconSpell then pcall(function() tex = C_Spell.GetSpellTexture(LOC.loc(def.iconSpell)) end) end   -- 2.1.35
  if not tex then pcall(function() tex = C_Spell.GetSpellTexture(LOC.loc(def.name)) end) end
  if not tex and def.iconFrom then pcall(function() tex = C_Spell.GetSpellTexture(LOC.loc(def.iconFrom)) end) end
  -- 2.2.1: the client may answer an unlearned name with its own question mark; that is no icon.
  local t = plain(tex)   -- never compare a secret
  if t == 134400 or (type(t) == "string" and t:lower():find("questionmark")) then tex = nil end
  if not tex then tex = hud.iconFile[def.name] or (def.base and hud.iconFile[def.base]) end   -- 2.2.1
  return tex
end

local function iconFor(s, def)
  s.itemTex = nil         -- 2.1.15: item slots repaint their icon in showItem
  s.icon:SetTexture(hud.defTexture(def) or 134400)
  s.icon:SetVertexColor(1, 1, 1)   -- slots are reused across forms: no tint carried over
  s.icon:SetAlpha(1)               -- 2.2.0: nor a mirror's dimmed icon
  glow(s)
  if s.note then s.note:SetText("") end
  s.fitOwn = def.fitOwn
  s.label:SetText(hud.labelText(def))
  s.label:SetShown(db.nametags ~= false and not s.namesCovered)   -- 2.4.0, his: an option to turn nametags off, "Nametags"
  hud.fitLabel(s)
end

---------------------------------------------------------------------------------------------
-- Mana regen: the five-second rule and the tick.
--
-- When mana goes down, spirit regen stops for five seconds; the spark sweeps the mana bar
-- in orange over those five seconds. Afterwards, if mana has been arriving in steps two
-- seconds apart (vanilla ticks), a white spark sweeps once per tick so you can see the
-- next one coming, and the last tick's size shows at the bar's right end. If mana arrives
-- continuously instead (the modern engine's regen), there is no tick to draw and only the
-- five-second sweep is shown. Readable only while the client lets addons see mana; while
-- it is secret the five-second rule is started from mana-costing casts instead.
---------------------------------------------------------------------------------------------
local regen = { last = nil, fsrAt = nil, gainAt = nil, gain = nil, ticking = false, fast = 0 }

local function readMana()
  local ok, m, mx = pcall(function() return UnitPower("player", MANA), UnitPowerMax("player", MANA) end)
  if not ok then return nil, nil end
  return m, mx
end

local function onManaChanged()
  local m = plain((readMana()))
  if not m then regen.last = nil; return end
  local now = GetTime()
  if regen.last then
    if m < regen.last then
      regen.fsrAt = now
    elseif m > regen.last then
      if regen.gainAt then
        local dt = now - regen.gainAt
        if dt > 1.7 and dt < 2.4 then
          regen.ticking, regen.fast = true, 0
        elseif dt < 1.2 then
          regen.fast = regen.fast + 1
          if regen.fast >= 3 then regen.ticking = false end
        end
      end
      regen.gainAt, regen.gain = now, m - regen.last
    end
  end
  regen.last = m
end

local function onSpellcast(spellID)
  -- Only needed when mana itself cannot be read.
  if plain((readMana())) then return end
  local id = plain(spellID)
  if not id or not C_Spell or not C_Spell.GetSpellPowerCost then return end
  local ok, costs = pcall(C_Spell.GetSpellPowerCost, id)
  if not ok or type(costs) ~= "table" then return end
  for _, c in ipairs(costs) do
    local t, n = plain(c.type), plain(c.cost)
    if t == MANA and n and n > 0 then regen.fsrAt = GetTime(); return end
  end
end

local manaHost -- the bar currently showing mana, or nil
local function hideSpark() spark:Hide(); sparkCore:Hide() end
local function drawSpark()
  if not manaHost or not manaHost:IsShown() then hideSpark(); return end
  local now = GetTime()
  local frac, r, g, b
  if regen.fsrAt and now - regen.fsrAt < 5 then
    frac, r, g, b = (now - regen.fsrAt) / 5, 1, 0.6, 0.2
  elseif regen.ticking and regen.gainAt and now - regen.gainAt < 10 then
    local m, mx = readMana()
    m, mx = plain(m), plain(mx)
    if m and mx and m >= mx then hideSpark(); return end
    frac, r, g, b = ((now - regen.gainAt) % 2) / 2, 1, 1, 1
  else
    hideSpark(); return
  end
  spark:ClearAllPoints()
  spark:SetPoint("CENTER", manaHost, "LEFT", frac * manaHost:GetWidth(), 0)
  spark:SetHeight(manaHost:GetHeight() * 2)
  spark:SetVertexColor(r, g, b)
  spark:Show()
  sparkCore:ClearAllPoints()
  sparkCore:SetPoint("CENTER", manaHost, "LEFT", frac * manaHost:GetWidth(), 0)
  sparkCore:SetHeight(manaHost:GetHeight())
  sparkCore:SetVertexColor(r, g, b)
  sparkCore:Show()
end

local function drawGain(host)
  if regen.gain and regen.gainAt and GetTime() - regen.gainAt < 10 and regen.ticking then
    host.gain:SetText("+" .. regen.gain)
  else
    host.gain:SetText("")
  end
end

---------------------------------------------------------------------------------------------
-- The update.
---------------------------------------------------------------------------------------------
local currentMode
local activeSlots, activeRow = {}, {}

-- 2.5.0: the mode for any form ID, not only the one you're in (Action bar mode sets every form's buttons ahead).
function hud.formMode(id)
  id = id or 0
  if id == 1 then return "cat" end
  if id == 5 or id == 8 then return "bear" end
  -- 2.1.9: Balance in Moonkin Form, or in caster form with /devilhud balance on.
  if db and db.balance ~= "off" and (id == 31 or (db.balance == "on" and id == 0)) then return "balance" end
  -- 2.1.34, his rule: "balance mode triggers off having at least 1 point in eclipse" (auto, no form).
  if db and db.balance == "auto" and id == 0 and hud.talents and (hud.talents["Eclipse"] or 0) > 0 then return "balance" end
  if isHealer() then return "healer" end
  return "level"
end
local function currentModeKey() return hud.formMode(GetShapeshiftFormID and GetShapeshiftFormID() or 0) end

local function usable(def)
  -- Several possible spellbook names (alt): take the first one known; with nothing known,
  -- the first the client has at all.
  if def.alt then
    def.base = def.base or def.name
    local pick
    for i = 0, #def.alt do
      local n = i == 0 and def.base or def.alt[i]
      if known[n] then pick = n; break end
    end
    if not pick then
      for i = 0, #def.alt do
        local n = i == 0 and def.base or def.alt[i]
        if spellExists(n) then pick = n; break end
      end
    end
    def.name = pick or def.base
  end
  if def.unlessKnown and known[def.unlessKnown] then return false end
  -- /devilhud showall: everything, known or not (his ask: not timed; it stays until off).
  -- legacy: Classic-only spells Forever replaced (Feral FF by plain Faerie Fire, Tiger's Fury
  -- by Shifting Power); shown only when known, or showall doubles them up (his screenshots,
  -- 2026-10-05: "some duplicate entries").
  -- 2.1.11: Clearcasting is shown once. His call: the wings in Wildshape and Smooth, the icon
  -- in Plain ("plain can use the clearcasting icon instead of the wings for a more vanilla
  -- style hud"). "Track Clearcasting procs" (db.overlay) switches all of it off, Omen of
  -- Clarity's icon included - before showall, so showall keeps his choice.
  if (def.ccIcon or def.kind == "icd") and not (db and db.overlay) then return false end
  if def.ccIcon and db.theme ~= "plain" then return false end
  -- 2.1.14: Clearcasting is a buff, never a spellbook spell, so the spell checks below always
  -- hid it. Shown like Omen of Clarity's icon: once Omen is known or a proc has been seen.
  if def.ccIcon then return hud.showAll or hud.testing or known["Omen of Clarity"] or (db and db.omenSeen) or false end
  -- 2.2.1: the Test shows every slot too, for its 15 seconds (see hud.showTest).
  if hud.showAll or hud.testing then return (not def.legacy) or known[def.name] or false end
  if def.kind == "item" then return hud.itemShown(def) end
  if def.kind == "macro" then return hud.macroShown(def) end   -- F step 2: while the macro exists
  if def.kind == "icd" then return known[def.name] or (db and db.omenSeen) or false end
  if def.kind == "stacks" then
    return (hud.talents and (hud.talents[def.name] or 0) > 0) or (db and db.eclipseSeen) or false
  end
  if def.kind == "castproc" then return (hud.talents and (hud.talents[def.name] or 0) > 0) or false end
  if not spellExists(def.name) then return false end
  if next(known) == nil then return true end
  if def.unlessKnown and known[def.unlessKnown] then return false end
  if def.kind == "cd" or def.kind == "active" or def.kind == "debuffcd" or def.selfBuff then return known[def.name] or false end
  return true
end

-- BUILD SLOTS (2026-12-17 [B]): which icons a row keeps a slot for: every one the Test lights (hud.showAll's rule),
-- learned or not, so a slot waits for its spell while levelling and a row never changes size. An alternative that
-- isn't in use (unlessKnown, a legacy spell, Clearcasting in a theme that draws it elsewhere) keeps none.
function hud.reserves(def)
  local was = hud.showAll
  hud.showAll = true
  local ok = usable(def)
  hud.showAll = was
  return ok and true or false
end
-- 2.2.1, his report: "our bars need a little more spacing between the first and second row,
-- innervate clips on "test player"". The bottom row is 14 px lower (top -122, or -134 under the
-- combo row): the name over an Innervate (BOTTOM to the icon's TOP, +2) used to sit in the top
-- row's label band. The frame grew by the same 14 px.
local function buildSlots(mode)
  hud.mirClearWants()
  -- BUILD SLOTS (2026-12-17 [B], from Class HUD): the rows are built in their usual order from every icon they keep a
  -- slot for (hud.reserves), learned or not; then hud.arrange gives each its slot and shows the learned ones
  -- (activeSlots / activeRow, with .pos and .count)
  local ok, top, row = usable, {}, {}   -- DevilHUD custom: pack learned icons with no empty gaps
  -- 2.4.7: icons added from other forms (edit mode) keep the row they have there, after this form's own. One that
  -- finds its row full goes in the other row, so a ticked icon is drawn while either row has room.
  local added, over = hud.added(hud.layoutForm()), {}
  local capTop, capBot = maxTop(), maxBot()
  for _, def in ipairs(mode.slots) do
    if #top < capTop and ok(def) then top[#top + 1] = def end
  end
  for _, e in ipairs(added) do
    if e.row == "top" and ok(e.def) then
      if #top < capTop then top[#top + 1] = e.def else over[#over + 1] = e.def end
    end
  end
  -- 2.1.26, his rule: "Mark thorns, grasp omen, each bottom row ends this way". A mode's own
  -- bottom-row slots go after Thorns (or after the shared buff its after names), in order.
  local spill = over
  over = {}
  for _, def in ipairs(BUFFROW) do
    if #row < capBot and ok(def) then row[#row + 1] = def end
    for _, d in ipairs(mode.long or {}) do
      if (d.after or "Thorns") == def.name and #row < capBot and ok(d) then row[#row + 1] = d end
    end
    for _, e in ipairs(added) do
      local d = e.def
      if e.row == "bottom" and (d.after or "Thorns") == def.name and ok(d) then
        if #row < capBot then row[#row + 1] = d else over[#over + 1] = d end
      end
    end
    if def.name == "Thorns" then
      for _, d in ipairs(spill) do if #row < capBot then row[#row + 1] = d end end
    end
  end
  for _, d in ipairs(over) do if #top < capTop then top[#top + 1] = d end end
  -- 2.4.0 (2026-10-08 [A]): hidden icons and rows (editmode.lua); freehand spots are laid in layoutRow.
  hud.arrange(activeSlots, activeRow, { top = top, bottom = row })
  -- 2.5.0: Action bar mode keeps each form's icons as its buttons were set (DevilHUD_Bar.lua), each with its
  -- slot (.pos) and its row's slots (.count); DevilHUD has no utility row
  if hud.bar then hud.bar.lists(hud.modeKey, activeSlots, activeRow) end
  for i = 1, MAXSLOTS do
    local s, def = slots[i], activeSlots[i]
    s.def, s.pos = def, activeSlots.pos and activeSlots.pos[i]
    if def then iconFor(s, def); s:Show(); hud.mirPlace(def, s); if hud.hideInPlay(def) then s:Hide() end else s:Hide(); glow(s) end
  end
  for i = 1, #rowSlots do
    local s, def = rowSlots[i], activeRow[i]
    s.def, s.pos = def, activeRow.pos and activeRow.pos[i]
    if def then iconFor(s, def); s:Show(); hud.mirPlace(def, s); if hud.hideInPlay(def) then s:Hide() end else s:Hide() end
  end
  slots.count, rowSlots.count = activeSlots.count, activeRow.count
  layoutRow(slots, #activeSlots, ICON, (hud.comboOn(mode) and -70 or -58) + hud.wsLift - hud.rowShift)
  -- The buff row's labels are wider than its 26 px icons (2.0.1: his screenshots read
  -- "MarkThornsGrasp"), so that row keeps at least 18 px between icons, room for each label.
  layoutRow(rowSlots, #activeRow, SMALL, (hud.comboOn(mode) and -134 or -122) + hud.wsLift - hud.rowShift, SMALL_LABEL_GAP)
  hud.mirApply()
end

hud.wsRelayout = function(combo)
  layoutRow(slots, #activeSlots, ICON, (combo and -70 or -58) + hud.wsLift - hud.rowShift)
  layoutRow(rowSlots, #activeRow, SMALL, (combo and -134 or -122) + hud.wsLift - hud.rowShift, SMALL_LABEL_GAP)
end

-- Mana as 0-100 through Blizzard's own curve, which also works while mana is secret.
local function manaPercent()
  local curve = CurveConstants and CurveConstants.ScaleTo100
  if not UnitPowerPercent or not curve then return nil end
  local ok, v = pcall(UnitPowerPercent, "player", MANA, false, curve)
  if ok then return v end
end

-- Whether this form's combo row shows (2.4.6, a player's ask, Vryllak: "hide/remove combo points ... from other
-- add-ons"; his call, "allow the bar to be turned off in /edit since thats a deeper level edit request"). Hidden, the
-- stack closes up as in a form without one. Edit mode's Hide combo box, stored with the form's hidden pieces.
function hud.comboOn(mode)
  return (mode and mode.combo and not (hud.edit.pieceHidden and hud.edit.pieceHidden("combo"))) and true or false
end

-- Health as 0-100 the same way (2.4.6, his: "can it show health as a % value as well though like mana").
local function healthPercent()
  local curve = CurveConstants and CurveConstants.ScaleTo100
  if not UnitHealthPercent or not curve then return nil end
  local ok, v = pcall(UnitHealthPercent, "player", false, curve)
  if ok then return v end
end

-- Numbers on every bar, and the percentage on mana and health. Secret values cannot be compared or
-- formatted in Lua, but FontString:SetFormattedText takes them (AllowedWhenTainted on this
-- client), so they are handed over as they are.
local function setBar(b, cur, max, percent)   -- percent: manaPercent or healthPercent, for the (n%)
  if secret(cur) or secret(max) then
    pcall(b.SetMinMaxValues, b, 0, max)
    pcall(b.SetValue, b, cur)
    local ok = false
    if percent then
      local p = percent()
      if p ~= nil then ok = pcall(b.text.SetFormattedText, b.text, "%d / %d  (%.0f%%)", cur, max, p) end
    end
    if not ok then ok = pcall(b.text.SetFormattedText, b.text, "%d / %d", cur, max) end
    if not ok then ok = pcall(b.text.SetText, b.text, cur) end
    if not ok then b.text:SetText("") end
    return nil, nil
  end
  cur, max = cur or 0, max or 0
  b:SetMinMaxValues(0, max > 0 and max or 1)
  b:SetValue(cur)
  if max <= 0 then
    b.text:SetText("")
  elseif percent then
    b.text:SetFormattedText("%d / %d  (%d%%)", cur, max, math.floor(cur / max * 100 + 0.5))
  else
    b.text:SetFormattedText("%d / %d", cur, max)
  end
  return cur, max
end

-- 2.4.9: Korbraga's asks on DevilHUD's CurseForge page (2026-11-08), built at his go-ahead ("lets go with a and get it
-- worked up so i can see it in wow forever"). These two are the druid's: energy in every form and the shift marks.
-- Both are off until ticked.
-- Energy: "can it be made so the energy bar is always visible? The new talents let you retain energy when you shift".
-- A form whose own bar is mana shows energy in the thin slot under it, the slot Cat and Bear give to mana, so nothing
-- moves. Bear Form, which emptied energy until Forever changed Furor, has a bar of its own since 2026-11-20 (see
-- hud.energyRead). The client's numbers go to the bar as they come, secret or not; a pool it reports empty (max 0)
-- hides the bar rather than draw a guess.
function hud.energyUnder(preview)
  if not (db and db.energyAll and hud.manaOn and known["Cat Form"]) then return false end
  local E = (Enum and Enum.PowerType and Enum.PowerType.Energy) or 3
  local ok, e, ex = pcall(function() return UnitPower("player", E), UnitPowerMax("player", E) end)
  if not ok then return false end
  if not secret(ex) and (ex or 0) <= 0 then
    if not preview then return false end
    e, ex = 100, 100                                         -- edit mode lights every tracker, as the power preview does
  end
  paintBar(manaBar, E)
  manaBar.gain:SetText("")
  manaBar:Show()
  setBar(manaBar, e, ex, nil)
  return true
end
-- 2026-11-20 [C]: Bear Form's energy bar, under mana (see hud.energyRead above hud.placeStack). Hidden in every other
-- form, and whenever mana isn't drawn (it hangs from the mana bar).
function hud.energyBear(preview, under)
  local eb = hud.energyBar
  local ok, e, ex
  if under and hud.energyRoom then ok, e, ex = hud.energyRead(preview) end
  if not ok then eb:Hide(); return end
  paintBar(eb, (Enum and Enum.PowerType and Enum.PowerType.Energy) or 3)
  eb:Show()
  setBar(eb, e, ex, nil)
end

-- Shift marks: "Marks on the mana bar that show the cost of shifting" (his pick of two, "a"). One mark per combat form
-- you know, at the mana it costs to shift into it, in the colour of the form's name; forms that cost the same share
-- the mark, split top to bottom. The cost is the game's (GetSpellPowerCost, never secret), so a talent that cuts it
-- counts, and a free shift (Clearcasting) draws none. Each mark rides an invisible bar of its own, filled as far as
-- the cost is of your mana: the client lays the fill out, so a secret mana pool still places it.
hud.SHIFT_FORMS = { { "Cat Form", mode = "cat" }, { "Dire Bear Form", "Bear Form", mode = "bear" }, { "Moonkin Form", mode = "balance" } }
function hud.shiftCost(names)
  for _, n in ipairs(names) do
    if known[n] then
      local cost
      pcall(function()
        for _, c in ipairs(C_Spell.GetSpellPowerCost(LOC.loc(n)) or {}) do
          if plain(c.type) == MANA then cost = plain(c.cost) end
        end
      end)
      return cost
    end
  end
end
function hud.shiftMarks(host)
  local on = db and db.shiftMarks and host and host:IsShown()
  for _, b in ipairs({ bar, manaBar }) do
    if b.shiftLines and (b ~= host or not on) then for _, t in ipairs(b.shiftLines) do t:Hide() end end
  end
  if not on then
    if hud.shiftBars then for _, sb in ipairs(hud.shiftBars) do sb:Hide() end end
    return
  end
  local F = hud.SHIFT_FORMS
  if not hud.shiftBars then
    hud.shiftBars = {}
    for i = 1, #F do
      local sb = CreateFrame("StatusBar", nil, hud)
      sb:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
      sb:SetStatusBarColor(0, 0, 0, 0)                       -- never seen: only its fill's right edge is used
      hud.shiftBars[i] = sb
    end
  end
  if not host.shiftLines then
    host.shiftLines = {}
    for i = 1, #F do
      local edge = (host.costTop or host):CreateTexture(nil, "OVERLAY", nil, -6)   -- over the fill, gloss and frame art, under the numbers
      edge:SetColorTexture(0, 0, 0, 0.85)
      local line = (host.costTop or host):CreateTexture(nil, "OVERLAY", nil, -5)   -- 2026-12-16: over the cost shade
      local c = MODES[F[i].mode].color
      line:SetColorTexture(c[1], c[2], c[3], 1)
      host.shiftLines[2 * i - 1], host.shiftLines[2 * i] = edge, line
    end
  end
  local _, mx = readMana()
  local costs = {}
  for i = 1, #F do
    local c = hud.shiftCost(F[i])
    if c and c > 0 and (secret(mx) or (mx and c < mx)) then costs[i] = c end
  end
  local h = host:GetHeight()
  for i = 1, #F do
    local sb, edge, line, c = hud.shiftBars[i], host.shiftLines[2 * i - 1], host.shiftLines[2 * i], costs[i]
    if c then
      local k, r = 0, 0                                        -- the forms on this mark, and this one's place (top first)
      for j = 1, #F do if costs[j] == c then k = k + 1; if j < i then r = r + 1 end end end
      if sb.host ~= host then sb:ClearAllPoints(); sb:SetAllPoints(host); sb.host = host end
      pcall(sb.SetMinMaxValues, sb, 0, mx)
      sb:SetValue(c)
      sb:Show()
      local key = k .. "/" .. r .. "/" .. h
      if line.key ~= key then
        line.key = key
        local fill = sb:GetStatusBarTexture()
        edge:ClearAllPoints(); edge:SetPoint("CENTER", fill, "RIGHT", 0, 0); edge:SetSize(4, h)
        line:ClearAllPoints(); line:SetPoint("TOP", fill, "TOPRIGHT", 0, -h * r / k); line:SetSize(2, h / k)
      end
      edge:SetShown(r == 0); line:Show()
    else
      sb:Hide(); edge:Hide(); line:Hide()
    end
  end
end

local function update()
  if not db or not db.shown then return end
  if hud.mirBuild() then currentMode = nil end   -- 2.2.0: once, out of combat; re-place the slots
  hud.mirRefresh()
  tidyCastTimers()
  if not aurasHidden() then clearcastingByCost() end
  -- 2.2.1: the Test's start and end rebuild the slots (it shows every one while it runs).
  local testing = (hud.edit and hud.edit.on) or GetTime() < testUntil
  if testing ~= (hud.testing or false) then hud.testing = testing; currentMode = nil end
  if hud.applyShown then hud.applyShown(testing) end
  -- 2.5.0: hud.bmForce, Action bar mode's out-of-combat pass that lays out each form in turn
  local key = (hud.edit and hud.edit.on and hud.edit.form) or hud.bmForce or currentModeKey()
  hud.modeKey = key
  local mode = MODES[key]
  if key ~= currentMode then
    if currentMode == nil and hud.bar then hud.bar.changed() end   -- a rebuild asked for, not a form change
    currentMode = key
    modeText:SetText(T(mode.label))
    modeText:SetTextColor(mode.color[1], mode.color[2], mode.color[3])
    hud.placeStack(mode)                                   -- 2.4.6: health and the hidden bars
    hud.nativeH = (hud.comboOn(mode) and 194 or 182) + hud.rowShift   -- F (2026-12-18 [B]): Class HUD's name (was hud.bmH), which the bar file reads
    hud:SetHeight(hud.nativeH)   -- warning line sits 10 px clear of the buff labels (2026-11-30: less what the vertical spacing takes in, hud.applyLayout)
    buildSlots(mode)
    hud.applyLayout()
    if hud.edit.on then hud.edit.fit() end
  end

  -- Health (2.4.6) on top; secret health draws like secret power, through setBar.
  if hpBar:IsShown() then
    paintBar(hpBar, "health")
    setBar(hpBar, UnitHealth("player"), UnitHealthMax("player"), healthPercent)
    if hud.healUpdate then hud.healUpdate() end            -- 2026-12-08: incoming heals (hud.healBuild)
  end

  -- Power: the form's own bar, and mana under it while shapeshifted.
  local ptype = plain(UnitPowerType("player"))
  -- 2.4.6, his: "when i select form profiles energy and rage dont show up. i have to actually be in the form". Edit
  -- mode previewing a form shows that form's power (and mana under it), read by type; a pool the client reports
  -- empty out of form (max 0) shows full, as edit mode lights every tracker.
  local preview = (hud.edit and hud.edit.on and hud.edit.form) or hud.bmForce
  local cur, max
  if preview then
    ptype = ({ cat = 3, bear = 1 })[preview] or MANA
    local p, px = UnitPower("player", ptype), UnitPowerMax("player", ptype)
    if (plain(px) or 0) <= 0 then p, px = 100, 100 end
    paintBar(bar, ptype)
    cur, max = setBar(bar, p, px, ptype == MANA and manaPercent or nil)
  else
    -- Evita flash/sobreposicao ao voltar de Cat/Bear para Caster enquanto UnitPowerType ainda esta atrasado em 1 frame
    if (key == "level" or key == "balance" or key == "resto") and ptype ~= MANA then
      ptype = MANA
      paintBar(bar, MANA)
      cur, max = setBar(bar, UnitPower("player", MANA), UnitPowerMax("player", MANA), manaPercent)
    else
      paintBar(bar, ptype)
      cur, max = setBar(bar, UnitPower("player"), UnitPowerMax("player"), ptype == MANA and manaPercent or nil)
    end
  end
  local mcur, mmax
  if ptype == MANA then
    if not hud.energyUnder(preview) then manaBar:Hide() end   -- 2.4.9: energy in the empty slot, when ticked
    manaHost = bar
    mcur, mmax = cur, max
  elseif ptype ~= nil then
    local m, mx = readMana()
    if m ~= nil and mx ~= nil and hud.manaOn then         -- 2.4.6: unless hidden in edit mode
      paintBar(manaBar, MANA)                                -- 2.4.9: the slot may have held energy
      manaBar:Show()
      mcur, mmax = setBar(manaBar, m, mx, manaPercent)
      manaHost = manaBar
    else
      manaBar:Hide(); manaHost = nil
    end
    bar.gain:SetText("")
  else
    -- Power type unreadable: no way to know which bar is mana.
    manaBar:Hide(); manaHost = nil
    bar.gain:SetText("")
  end
  if manaHost then drawGain(manaHost) end
  if hud.costUpdate then hud.costUpdate() end              -- 2026-12-16: the cast's cost (hud.costBuild)
  hud.shiftMarks(manaHost)                                   -- 2.4.9
  hud.energyBear(preview, manaHost == manaBar)              -- 2026-11-20: energy under mana in Bear Form, when ticked

  -- Combo points.
  if hud.comboOn(mode) then
    local cp = 0
    -- The points you can spend on THIS target (2.1.0; his report on the Feral Helper, which
    -- read the same way: "the combo tracker does not read based off of its target"). The pool
    -- first could show points built on another mob; the target's count is the spendable one,
    -- the pool only a fallback when GetComboPoints is missing.
    pcall(function()
      if GetComboPoints then cp = GetComboPoints("player", "target") or 0
      elseif Enum and Enum.PowerType and Enum.PowerType.ComboPoints then
        cp = UnitPower("player", Enum.PowerType.ComboPoints)
      end
    end)
    if not secret(cp) and cp == nil then cp = 0 end
    -- /devilhud test (1.13.0, his ask: quicker results): one pretend point every 2 s from
    -- the start, held at five to the end, so the ramp, the trim at four and five, the
    -- shimmer and the flash all show in one run.
    if GetTime() < testUntil then
      cp = math.min(5, math.floor((GetTime() - (testUntil - 15)) / 2) + 1)
    end
    comboBar:Show()
    comboBar:SetValue(cp)          -- a secret count goes straight to the widget
    local n = plain(cp)
    if n then
      local c = COMBO_RAMP[math.max(1, math.min(5, n))]
      comboBar:SetStatusBarColor(c[1], c[2], c[3])
      if theme.comboAura then
        -- Smooth and radiant: the radiating aura round the bar block at four and five.
        -- Radiant adds Blizzard's gold trim, see-through at four, solid (two passes) at five.
        comboBar.glow:Hide()
        anchorBlock()
        comboBar.aura:SetShown(n >= 4); comboBar.auraLevel = n
        local trim = theme.comboTrim ~= nil
        comboBar.trim:SetShown(trim and n >= 4); comboBar.trim:SetVertexColor(1, 0.82, 0.4, n >= 5 and 1 or 0.45)   -- warmed from lemon to gold
        comboBar.trim2:SetShown(trim and n >= 5); comboBar.trim2:SetVertexColor(1, 0.82, 0.4, 0.8)
      elseif n >= 4 then comboBar.glow:SetVertexColor(1, 0.8, 0.25, n >= 5 and 0.8 or 0.4); comboBar.glow:Show() else comboBar.glow:Hide() end
      setComboProc(n >= 5 and theme.comboProc)
    else
      comboBar:SetStatusBarColor(1, 0.45, 0.12); comboBar.glow:Hide(); setComboProc(false)
      comboBar.trim:Hide(); comboBar.trim2:Hide(); comboBar.aura:Hide()
    end
  else
    comboBar:Hide(); setComboProc(false)
  end
  wildshapeArt(hud.comboOn(mode), manaBar:IsShown())
  -- 2026-12-05: the slider's tight end (and Compact's, the same since 2026-12-06) counts the mana row only while it
  -- shows, which is settled only here, after the layout pass, so a change lays the HUD out again
  hud.manaDrawn = manaBar:IsShown()
  local vsKey = tostring(hud.manaDrawn) .. (hud.wsForm or "")   -- 2026-12-06: and Wildshape's form (its rim)
  if hud.squeezeK() >= 1 and not hud.compactOn() then hud.vsKey = nil
  elseif hud.vsKey ~= vsKey then
    hud.vsKey = vsKey
    hud.applyLayout()
  end

  -- Slots and the buff row.
  local hasTarget = plain(UnitExists("target"))
  for i, def in ipairs(activeSlots) do showSlot(slots[i], def, hasTarget, i) end
  local warnings = {}
  local inCombat = InCombatLockdown and InCombatLockdown()
  for i, def in ipairs(activeRow) do
    local aura = showSlot(rowSlots[i], def, hasTarget, i + 1)
    if def.warn and not aura and not inCombat then warnings[#warnings + 1] = T("%s missing"):format(LOC.spell(def.name)) end
  end
  hud.mirRefresh()   -- an ID learned by this update's reads joins its filter now
  hud.mirApply()     -- a heal over time's own-or-target choice follows the target

  -- Omen of Clarity's internal cooldown: a new proc (ccSeenAt moves) starts it, in any form.
  findAura("player", "HELPFUL", "Clearcasting")
  if ccSeenAt and ccSeenAt ~= hud.omenLast then
    hud.omenLast, hud.omenAt = ccSeenAt, ccSeenAt
    if not db.omenSeen then db.omenSeen = true; currentMode = nil end
  end

  -- Clearcasting brackets.
  -- /devilhud test stands in for a real proc, so it follows form changes the same way.
  local kind = mode.feral and "feral" or "caster"
  local wings = db.overlay and db.theme ~= "plain"   -- 2.1.11: Plain uses the icon instead
  local cc = (wings and not blizzardOwnsCC) and findAura("player", "HELPFUL", "Clearcasting") or nil
  if not wings then
    hideClearcasting()
  elseif GetTime() < testUntil then
    showClearcasting(kind, testUntil, 15)
  elseif cc then
    showClearcasting(kind, cc.expirationTime, cc.duration)
  else
    hideClearcasting()
  end

  -- 2.4.0: the low-mana warning is gone. Forever hides mana from add-ons in combat, so it could only
  -- fire out of combat, under a mana bar already showing the percentage. His: "setting a command for
  -- something that does nothing doesnt need to be honored" - its command went with it.
  warnText:SetText(table.concat(warnings, "   "))
end

---------------------------------------------------------------------------------------------
-- Commands and events.
---------------------------------------------------------------------------------------------
local function setLocked(locked)
  db.locked = locked
  if hud.edit and hud.edit.on then bg:Hide(); hud:EnableMouse(false); return end
  if locked then bg:Hide(); hud:EnableMouse(false)
  else bg:Show(); hud:EnableMouse(true) end
  if hud.bar then hud.bar.sync() end   -- 2.5.0: unlocked, Action bar mode's buttons stand aside for the drag
end

---------------------------------------------------------------------------------------------
-- The menu (1.6.0): /devilhud with nothing after it opens and closes it. Every control runs
-- the same slash command you could type, quietly, so the menu and the commands can never
-- disagree. Built on first open; Escape closes it.
---------------------------------------------------------------------------------------------
-- the menu's Theme list. 2.4.1, his: "'animate wildshape' becomes a checkbox like before. i liked this button and it
-- advertises the effect rather than passing it off as another hud skin" - the 2026-10-09 "Wildshape (animated)" pick
-- is gone again; the animation is the menu's Animate Wildshape box (= /devilhud anim on|off).
local THEME_ORDER = { { "wildshape", "Wildshape" }, { "radiant", "Radiant" }, { "plain", "Plain" }, { "smooth", "Smooth" } }
THEME_ORDER[#THEME_ORDER + 1] = { "forged", "Forged Iron" }
local menu
local refreshMenu = function() end

local function quietly(line)
  menuQuiet = true
  local ok, err = pcall(SlashCmdList.DEVILHUD, line)
  menuQuiet = false
  if not ok then error(err) end
  refreshMenu()
end

-- 2.4.1 (2026-10-10 [A]): edit mode is sockets, his design: "the icons socket into the bars, the bars socket into
-- the container. all behave like typical sockets in wow. you left click (with or without a modifier) and pull. it
-- snaps out and drags almost immediately after." Unlock rows and Freehand are gone (his: someone "makes freehand
-- edits or unlocks rows and then unlocks outside the edit menu, it breaks").
--   The container (green) - the whole HUD; drag it to move the HUD.
--   The bars (blue)       - power bars, top row, bottom row, warnings: four sockets stacked top to bottom. Pull one
--                           out and drop it in the container: it takes the nearest socket, the others close up.
--                           Drop it outside: it is unsocketed and stays where it was let go (his, 2026-10-10:
--                           "holding shift only lets you resort not unsocket").
--   The icons             - Shift + drag pulls one out of its row; drop it on a row, between the icons where it
--                           goes, or anywhere else and it stays there, unsocketed. A plain drag on an icon drags its
--                           row; a click hides or shows it.
-- Each form has its own (the form boxes on the edit bar). Saved per form:
--   db.sockets[form] = { order = { piece x4 }, top = { icon, ... }, bottom = { icon, ... },   (only when changed)
--                        pfloat = { [piece] = { x, y } },   an unsocketed piece: its offset from its stock place
--                        float = { [icon] = { x, y } } }    an unsocketed icon: its centre, container units
--   Both are stored from the screen's centre, not the container's spot: an unsocketed part belongs to the screen,
--   so moving the container leaves it where it is (his, 2026-10-10: "the container still owns them when theyre
--   unsocketed so moving it moves them").
--   db.pieceHidden[form][piece] = true      a hidden bar or row (its socket stays, empty in play)
--   db.ghost[form][icon] = true             2026-12-17: hidden out of Edit only (a right-click); in Edit, greyed
--   db.hidden[form][icon] = true            a hidden icon (taken off: back from the Add list, or Reset)
-- Snap is a grid for the container drag (his: "grid snapping").
hud.edit = { GRID = 20 }   -- the grid's boxes until its slider is moved, UIParent units (E.gridSize)
local E = hud.edit
E.PIECES = { { "bars", "Bars" }, { "top", "Top row" }, { "bottom", "Bottom row" }, { "warn", "Warnings" } }
E.DEFAULT_ORDER = { "bars", "top", "bottom", "warn" }
E.FORMS = { { "level", "Caster" }, { "healer", "Resto" }, { "cat", "Cat" }, { "bear", "Bear" }, { "balance", "Moonkin" } }

-- an icon's key: its spell name, or for an item slot (Tea, Rage, Mana) its short label
function hud.iconKey(d) return d and (d.key or d.name or d.short) end   -- F: an item's or macro's own key (E.userEntry)

-- Saved data older layouts left: the 2.4.0 arrange order, row offsets (Unlock rows) and freehand spots. Sockets
-- replace all three, so they are dropped rather than half-applied.
local migratedOnce = false
function E.migrate()
  if migratedOnce or not db then return end
  migratedOnce = true
  db.order, db.layout, db.free, db.editUnlock = nil, nil, nil, nil
end

function hud.layoutForm() return hud.modeKey or "level" end
-- this form's table in db[k]; made when asked to (make), tidied away again when empty (E.tidy)
function E.mine(k, make)
  local f = hud.layoutForm()
  local t = db and db[k] and db[k][f]
  if not t and make then db[k] = db[k] or {}; t = {}; db[k][f] = t end
  return t
end
function E.tidy(k)
  local f = hud.layoutForm()
  if db[k] and db[k][f] and not next(db[k][f]) then db[k][f] = nil end
  if db[k] and not next(db[k]) then db[k] = nil end
end

-- 2.4.7 (2026-10-20 [B]): icons from other forms. A player's ask on CurseForge: "move abilities from other forms into
-- the other bars ... track insect swarm in caster or resto for a more restokin build, and monitoring hot durations is
-- pretty nice for all forms in pvp". His call: a list in edit mode, not more profiles ("no one form would need many
-- additions so this works fine. hes not asking for a remodel"). An added icon is the other form's own entry, so it
-- tracks the same way (mirrors and cast timers are built for every form's entries at load) and sits in the row it has
-- there: a top-row icon at the end of the top row, a bottom-row one with this form's own, before Nature's Grasp and
-- Omen. From there it moves and hides like any other icon.
--   db.added[form][key] = true      key: the entry's spell name (its first, before an alt is picked) or item label
--                       = false     a racial unticked (2.5.0: racials are on in every form unless unticked)
-- The list holds every entry of every form once, under the form it comes from. Resto's and Moonkin's are read first, so
-- Rejuvenation counts as Resto's and Moonfire as Moonkin's. Classic-only entries Forever replaced are left out.
E.ADD_FROM = { "healer", "balance", "cat", "bear", "level" }
function hud.addKey(d) return d.base or d.name or d.short end
function E.catalogue()
  if E.addList then return E.addList end
  local C = { list = {}, byKey = {}, native = {} }
  for _, f in ipairs(E.ADD_FROM) do
    local mode, own = MODES[f], {}
    C.native[f] = own
    for _, r in ipairs({ { mode.slots, "top" }, { mode.long or {}, "bottom" } }) do
      for _, d in ipairs(r[1]) do
        local k = hud.addKey(d)
        own[k] = true
        if not C.byKey[k] and not d.legacy then
          local e = { key = k, def = d, home = f, row = r[2] }
          C.byKey[k] = e
          C.list[#C.list + 1] = e
        end
      end
    end
  end
  -- 2.5.0: this race's racials, a group after the forms (home "racial"); no form has one of its own, so every form
  -- lists them, and they join the bottom row
  for _, d in ipairs(hud.racial) do
    local k = hud.addKey(d)
    if not C.byKey[k] then
      local e = { key = k, def = d, home = "racial", row = "bottom" }
      C.byKey[k] = e
      C.list[#C.list + 1] = e
    end
  end
  E.addList = C
  return C
end
-- the racial group lists only what this character has learned, once the spellbook is read (the Skyborne's two races
-- share a file name; a racial is never learned late, so an unlearned one is another race's)
function E.racialListed(d) return next(known) == nil or known[d.name] or false end
-- 2.5.0: a racial is in unless unticked (saved false), so every form starts with it; anything else only when ticked
function E.addedOn(A, e)
  if e.home == "racial" then return not (A and A[e.key] == false) and E.racialListed(e.def) end
  return A and A[e.key] or false
end
-- 2.5.0 (2026-11-13 [C]): the rest of the druid's spells, under the forms' lists in the Add box. His: "make a separate
-- tab with the rest of the class spells on devilhud. this player wanted the ability to add common spells to the hud.
-- just add these tertiary entries below the current set of toggleable icons." Read from the spellbook's class tabs,
-- less passives and every spell some form (or the racials) already has. Each is a plain cooldown icon (lit when ready,
-- the sweep while it cools down) that goes at the end of the top row, and in Action bar mode it casts. Keyed by the
-- name the client gives it, which a new rank keeps. D (2026-12-18 [B], as Class HUD's): the first tab (General:
-- Attack, professions) is read too, as general: those are listed only once added, by a drop from the spellbook
-- (E.takeCursor).
E.extraDefs, E.extraList = {}, {}
E.customDefs, E.customList = {}, {}

local CUSTOM_KINDS = {
  { id = "cd", label = "CD" },
  { id = "buff", label = "Buff" },
  { id = "debuff", label = "Debuff" },
  { id = "hot", label = "HoT" },
  { id = "item", label = "Item" },
}
E.CUSTOM_KINDS = CUSTOM_KINDS

function E.rebuildCustom()
  local list = {}
  local raw = db and db.customSkills
  if type(raw) == "table" then
    for _, cs in ipairs(raw) do
      if cs and cs.key and cs.name and cs.name ~= "" then
        local d = E.customDefs[cs.key]
        if not d then
          if cs.kind == "item" then
            local iid = tonumber(cs.name) or cs.id
            d = { kind = "item", ids = { iid }, short = cs.label or ("#" .. tostring(iid)), custom = true }
          else
            d = { kind = cs.kind or "cd", name = cs.name, short = cs.label, custom = true }
          end
          E.customDefs[cs.key] = d
        else
          if cs.kind == "item" then
            local iid = tonumber(cs.name) or cs.id
            d.kind, d.ids, d.name = "item", { iid }, nil
            d.short = cs.label or ("#" .. tostring(iid))
          else
            d.kind, d.name, d.ids = cs.kind or "cd", cs.name, nil
            d.short = cs.label
          end
        end
        list[#list + 1] = { key = cs.key, def = d, home = "custom", row = cs.row or "top", custom = true, cs = cs }
      end
    end
  end
  E.customList = list
end

function E.addCustomSkill(text, kind, row)
  local name = (tostring(text or ""):match("^%s*(.-)%s*$"))
  if name == "" then say(T("Type a spell/buff name or Item ID.")); return false end
  kind = kind or "cd"
  row = (row == "bottom") and "bottom" or "top"
  if kind == "item" and not tonumber(name) then
    say(T("For Item, enter the numeric Item ID.")); return false
  end
  db.customSkills = db.customSkills or {}
  local key = "custom_" .. kind .. "_" .. name:lower():gsub("%s+", "_")
  for _, cs in ipairs(db.customSkills) do
    if cs.key == key then say(T("Already in custom list.")); return false end
  end
  table.insert(db.customSkills, { key = key, name = name, kind = kind, row = row, label = (kind == "item") and nil or name })
  E.rebuildCustom()
  local t = E.mine("added", true)
  t[key] = true
  E.tidy("added")
  currentMode = nil; update(); if hud.applyLayout then hud.applyLayout() end
  if E.addFrame and E.addFrame:IsShown() then E.paintAdd() end
  say(T("Custom skill added: %s (%s, %s)"):format(name, kind, row))
  return true
end

function E.removeCustomSkill(key)
  if db and type(db.customSkills) == "table" then
    for i = #db.customSkills, 1, -1 do
      if db.customSkills[i].key == key then table.remove(db.customSkills, i) end
    end
  end
  if db and type(db.added) == "table" then
    for _, A in pairs(db.added) do if type(A) == "table" then A[key] = nil end end
  end
  E.customDefs[key] = nil
  E.rebuildCustom()
  currentMode = nil; update(); if hud.applyLayout then hud.applyLayout() end
  if E.addFrame and E.addFrame:IsShown() then E.paintAdd() end
end
function E.scanExtras()
  local skip, list = {}, {}
  local function mark(n) if type(n) == "string" then skip[n] = true; skip[LOC.loc(n)] = true end end
  local function markDef(d)
    mark(d.name); mark(d.base)
    for _, a in ipairs(d.alt or {}) do mark(a) end
    for _, a in ipairs(d.totems or {}) do mark(a) end
  end
  for _, m in pairs(MODES) do
    for _, g in ipairs({ m.slots or {}, m.util or {}, m.long or {} }) do for _, d in ipairs(g) do markDef(d) end end
  end
  for _, d in ipairs(BUFFROW) do markDef(d) end
  for _, d in ipairs(hud.racial or {}) do markDef(d) end
  pcall(function()
    local bank = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or "player"
    local SPELL = Enum.SpellBookItemType and Enum.SpellBookItemType.Spell or 1
    for i = 1, C_SpellBook.GetNumSpellBookSkillLines() do   -- 1 is General: Attack, racials, professions
      local li = C_SpellBook.GetSpellBookSkillLineInfo(i)
      if li and li.itemIndexOffset and li.numSpellBookItems and not li.shouldHide then
        for j = li.itemIndexOffset + 1, li.itemIndexOffset + li.numSpellBookItems do
          local info = C_SpellBook.GetSpellBookItemInfo(j, bank)
          local name, id = info and plain(info.name), info and plain(info.spellID)
          local passive = info and plain(info.isPassive)
          if passive == nil and id then pcall(function() passive = plain(C_Spell.IsSpellPassive(id)) end) end
          if name and id and info.itemType == SPELL and not passive and not skip[name] and not skip[LOC.en(name)] then
            skip[name] = true
            local d = E.extraDefs[name] or { kind = "cd", name = name, extra = true }   -- one table for good: slots
            d.iconSpell = id                                                           -- know an icon by its entry
            E.extraDefs[name] = d
            list[#list + 1] = { key = name, def = d, home = "other", row = "top", general = i == 1 or nil }
          end
        end
      end
    end
  end)
  table.sort(list, function(a, b) return a.key < b.key end)
  E.extraList = list
end
function E.extraEntry(key) for _, e in ipairs(E.extraList) do if e.key == key then return e end end end

-- F step 2 (2026-12-18 [B]): an item or a macro put in a slot (hud.showMacro's note). Saved in db.added under its own
-- key, "item:<ID>" or "macro:<name>", so no new table: on in the spec it was put in, as a ticked other spell is. One
-- def per key for good (slots know an icon by its entry). Its key is its iconKey and addKey too, so it never meets a
-- spell's or a label's name.
E.userDefs, E.userEntries = {}, {}
function E.isUserKey(k) return type(k) == "string" and (k:find("^item:%d+$") or k:find("^macro:.")) and true or false end
function E.userEntry(key)
  if not E.isUserKey(key) then return nil end
  local e = E.userEntries[key]
  if e then return e end
  local kind, rest = key:match("^(%a+):(.+)$")
  local d
  if kind == "item" then d = { kind = "item", ids = { tonumber(rest) }, keep = true }
  else d = { kind = "macro", macro = rest } end
  d.user, d.key, d.addKey = kind, key, key
  E.userDefs[key] = d
  e = { key = key, def = d, home = "user", row = "top" }
  E.userEntries[key] = e
  return e
end

-- the icons added to a form, in the list's order (never one the form has of its own); then the other spells ticked
function hud.added(form)
  local A, out = db and db.added and db.added[form], {}
  local C = E.catalogue()
  for _, e in ipairs(C.list) do
    if E.addedOn(A, e) and C.native[form] and not C.native[form][e.key] then out[#out + 1] = e end
  end
  if A then for _, e in ipairs(E.extraList) do if A[e.key] then out[#out + 1] = e end end end
  if A then
    if #E.customList == 0 and db and db.customSkills and #db.customSkills > 0 then E.rebuildCustom() end
    for _, e in ipairs(E.customList) do if A[e.key] then out[#out + 1] = e end end
  end
  if A then   -- F step 2: items and macros put in this spec's slots, in a fixed order
    local u = {}
    for k, v in pairs(A) do if v == true and E.isUserKey(k) then u[#u + 1] = k end end
    table.sort(u)
    for _, k in ipairs(u) do out[#out + 1] = E.userEntry(k) end
  end
  return out
end
function E.isAdded(key)
  local A, e = E.mine("added"), E.catalogue().byKey[key]
  if e and e.home == "racial" then return not (A and A[key] == false) end
  return A and A[key] or false
end
function E.setAdded(key, v)
  local e = E.catalogue().byKey[key]
  local t = E.mine("added", true)
  if e and e.home == "racial" then   -- 2.5.0: on is the default, so only an unticked racial is saved
    if v then t[key] = nil else t[key] = false end
  else
    t[key] = v and true or nil
  end
  E.tidy("added")
  currentMode = nil; update(); hud.applyLayout()
  if E.addFrame and E.addFrame:IsShown() then E.paintAdd() end
end

-- Health has one switch underneath, each form's (2.4.6, his: the menu's Show Health Bar "is just supposed to be the
-- shorthand of edit", so edit mode can show it again too). The menu box and /devilhud health set every form at once;
-- the box is ticked while every form shows it.
-- 2026-11-29 [B]: the resource bar the same way, key "power" (a player's ask on Rogue HUD's page: "add an option to
-- also hide the resource bar, like with the health bar"; his: "add a show resource bar toggle to every hud"). The
-- menu's Show Resource Bar and /devilhud power hide the form's own bar (mana, energy or rage) in every form; the mana
-- under Cat and Bear keeps its own Show box in edit mode.
function hud.setBarAll(key, on)
  for _, f in ipairs(E.FORMS) do
    local k = f[1]
    if on then
      local t = db.pieceHidden and db.pieceHidden[k]
      if t then t[key] = nil; if not next(t) then db.pieceHidden[k] = nil end end
    else
      db.pieceHidden = db.pieceHidden or {}
      db.pieceHidden[k] = db.pieceHidden[k] or {}
      db.pieceHidden[k][key] = true
    end
  end
  if db.pieceHidden and not next(db.pieceHidden) then db.pieceHidden = nil end
end
function hud.barAll(key)
  for _, f in ipairs(E.FORMS) do
    local t = db.pieceHidden and db.pieceHidden[f[1]]
    if t and t[key] then return false end
  end
  return true
end
function hud.setHealthAll(on) hud.setBarAll("health", on) end
function hud.healthAll() return hud.barAll("health") end

-- The four sockets, top to bottom, for this form.
function E.order()
  local S = E.mine("sockets")
  local o = S and S.order
  if o and #o == 4 then return o end
  return E.DEFAULT_ORDER
end

-- the socketed pieces, in order (an unsocketed one is out of the stack, and the rest close up); play: as play stacks
-- them, while editing too (hud.applyLayout's frame)
function E.stack(play)
  local S, out = E.mine("sockets"), {}
  for _, p in ipairs(E.order()) do if not (S and S.pfloat and S.pfloat[p]) then out[#out + 1] = p end end
  return out
end
-- The container's spot, per form (his catch, 2026-10-10: edits in bear, then Reset in cat, and "the container resets
-- on bear ... its just the container thats hearing outside calls"). A form moved in edit mode keeps its own spot in
-- db.sockets[form].spot; a form without one uses the shared spot, db.x / db.y (the menu's Unlock drag, the stock
-- place after Reset all).
function hud.spot()
  local S = E.mine("sockets")
  local s = S and S.spot
  local x, y = hud.onScreen(s and s[1] or db.x, s and s[2] or db.y, db.scale)
  return x, y + hud.held()
end
-- Centered UI: this form's rows held where every other form's are (src\setups.lua, ST.hold). In the spot as read, not as saved.
function hud.held() return hud.setups and hud.setups.up[hud.layoutForm()] or 0 end
-- 2.4.1, his design: once any form has an Edit mode layout (its own container spot, a socket order, a row order, an
-- unsocketed part), the menu's Unlock greys out: those forms ignore Unlock's drag. Show ticks and hidden icons do not
-- count; they move nothing.
hud.EDIT_LAYOUT_MSG = "Your layout is set in Edit mode. Move the HUD there, or use Reset all to use Lock again."   -- T() where shown
function hud.hasEditLayout()
  for _, S in pairs(db and db.sockets or {}) do
    if S.spot or S.order or S.top or S.bottom or S.slots or (S.float and next(S.float)) or (S.pfloat and next(S.pfloat)) then
      return true
    end
  end
  return false
end
function E.setSpot(x, y)
  hud.settle()
  local S = E.mine("sockets", true)
  S.spot = { x, y - hud.held() }
end

-- an unsocketed piece's or icon's place, turned from the screen's centre into the container's current spot
function E.pieceFloat(piece)
  local S = E.mine("sockets")
  local f = S and S.pfloat and S.pfloat[piece]
  if f then local x, y = hud.spot(); local fx, fy = hud.onScreen(f[1], f[2], db.scale); return { fx - x, fy - y } end
end
function hud.iconFloat(def)
  local S = E.mine("sockets")
  local f = def and S and S.float and S.float[hud.iconKey(def)]
  if f then local x, y = hud.spot(); local fx, fy = hud.onScreen(f[1], f[2], db.scale); return { fx - x, fy - y } end
end

-- Each socket's top edge (from the HUD frame's top) when the pieces stack in this order. Heights: the bars 42 (54
-- with the combo row) and the top row 64 are the stock layout's own steps; the bottom row 48 is its icons and names.
-- Offsets are measured against the stock order stacked the same way, so the stock order is never moved.
function E.tops(order, native)
  local mode = MODES[hud.layoutForm()]
  local h = { bars = (hud.comboOn(mode) and 54 or 42) + hud.rowShift, top = 64, bottom = 48, warn = 18 }   -- 2.4.6: + health and hidden bars
  -- 2026-11-30: the vertical spacing slides each height toward what the part holds (native: today's, always)
  local k = native and 1 or hud.squeezeK()
  -- 2026-12-06: Compact is the slider's tight end, held (the fit took over its gaps, hud.fitGap)
  if not native and hud.compactOn() then k = 0 end
  if k < 1 then
    for p, v in pairs(hud.tightH(order)) do
      if v < h[p] then h[p] = math.floor(v + k * (h[p] - v) + 0.5) end
    end
  end
  local y, t = -16, {}
  for _, p in ipairs(order) do t[p] = y; y = y - h[p] end
  return t, h
end

-- A piece's offset from its stock place: where its socket puts it (or where it was left, unsocketed), plus the drag
-- while one is held.
function hud.layoutOff(piece)
  local dx, dy = 0, 0
  local f = E.pieceFloat(piece)
  if f then dx, dy = f[1], f[2]
  else
    local a, b = E.tops(E.stack()), E.tops(E.DEFAULT_ORDER, true)   -- 2026-11-30: from today's stock place
    dy = (a[piece] or 0) - (b[piece] or 0)
  end
  local d = E.drag
  if d and d.piece == piece then return dx + d.dx, dy + d.dy end
  return dx, dy
end
-- a row's or the warnings' offset inside the HUD frame: its own, less the bars' (the frame carries the bars and the
-- theme's art around them, so the bars move by moving the frame)
function hud.layoutRel(piece)
  local bx, by = hud.layoutOff("bars")
  local x, y = hud.layoutOff(piece)
  return x - bx, y - by
end

hud.defaults = defaults   -- (src\setups.lua: is the HUD where and as large as it first came?)
-- The reminder line: in its socket, on the frame's bottom; in Centered UI and UI Mode over the bars (his, 2026-12-24: "Move warnings above the resource
-- bars"; src\setups.lua). Again when Wildshape's art changes with the form: how high it reaches does too.
function hud.placeWarn(wx, wy)
  if not wx then wx, wy = hud.layoutRel("warn") end
  warnText:ClearAllPoints()
  warnText:SetPoint("BOTTOM", hud, "BOTTOM", wx, 2 + wy - (hud.squeezeGive or 0) + (hud.setups and hud.setups.warnUp() or 0))
end
-- how far over the frame's top a line clears what is drawn over the bars: the form's or spec's name, or Wildshape's vines and leaves (over the
-- middle of the bars: resto's 28 over their top edge, the other trims' 9 to 14; measured in his pictures and in the race trims' files)
function hud.overBars()
  if hud.wsForm then return (hud.wsForm == "resto" and 28 or 15) - 16 end
  if modeText:IsShown() then return (theme.stackOut or 0) + 1 end
  return (theme.reachBars or 2) + 2 - 16
end

function hud.applyLayout(again)
  E.migrate()
  applyPosition()
  local wx, wy = hud.layoutRel("warn")
  -- 2026-11-30: the frame is shorter by what the vertical spacing took in, round its centre; the warning line sits
  -- on the frame's bottom, which rose by that much, so it comes back down by it
  -- 2026-12-19 [C]: by what play's parts took in, while editing too. The greyed sockets of the rows switched
  -- off (the utility row) counted as well, so opening Edit mode moved the whole HUD (measured: 5 px at 40%, 8.5 at
  -- 0% and in Compact), and a part let go on its own sat that far off after Done
  local give = 0
  if hud.squeezeK() < 1 or hud.compactOn() then
    local st = E.stack(true)
    local _, hn = E.tops(st, true)
    local _, hk = E.tops(st)
    for _, p in ipairs(st) do give = give + (hn[p] - hk[p]) end
  end
  hud.squeezeGive = give
  if hud.nativeH then hud:SetHeight(hud.nativeH - give) end
  hud.placeWarn(wx, wy)
  local mode = MODES[hud.layoutForm()]
  hud.wsRelayout(hud.comboOn(mode))
  hud.applyShown(hud.testing)
  -- hidden pieces: gone in play, greyed while editing (the rows are emptied in hud.arrange instead)
  local function a(piece) return E.pieceHidden(piece) and (E.on and 0.35 or 0) or 1 end
  for _, f in ipairs({ bar, manaBar, comboBar, hpBar, hud.energyBar, sparkLayer, modeText }) do f:SetAlpha(a("bars")) end
  warnText:SetAlpha(a("warn"))
  if E.on then
    E.fit()
    if not (E.drag or E.dragIcon or (E.allGrip and E.allGrip.from)) then E.paintSettings() end
  end
  if not again and hud.setups and hud.setups.hold() then hud.applyLayout(true) end
end

-- Whether the HUD shows: "Show in" (a form unticked hides it there) and "Show HUD always" (2.4.0, his ask,
-- 2026-10-09: unticked, "only loads it in combat"). Edit mode and the Test always show it. Alpha, not Hide:
-- the HUD holds Blizzard's aura mirrors, and alpha is safe to change in combat.
hud.inCombat = (InCombatLockdown and InCombatLockdown()) and true or false
function hud.applyShown(testing)
  testing = testing or hud.showMe   -- the How-to's Show me: the HUD in full while its parts are named
  local off = db.formShown and db.formShown[hud.modeKey or "level"] == false
  if db.showAlways == false and not hud.inCombat and not testing then off = true end
  -- 2.4.1, his: an opacity slider that "just controls opacity of the entire apparatus": the HUD (and everything on
  -- it), the Clearcasting vines and the combo points on the nameplate
  local op = (db.opacity or 1) * hud.fade.alpha(testing)
  hud:SetAlpha((off and not E.on) and 0 or op)
  overlay:SetAlpha(op)
  if _G.DevilHUDComboPips then _G.DevilHUDComboPips:SetAlpha(op) end
end

-- 2.4.5, his ask 2026-10-16: an idle fade of the HUD's own, switched on when QuietHUD (an add-on that fades the rest
-- of his HUD when he is idle) is enabled, so a player with both sees them agree. His rules: "we arent handing control
-- of devilhud to quiethud. just devilhud can recognize its enabled and behaves accordingly", "make it recognize
-- quiethuds opacity as well", "the point is compatibility if users have both". So the HUD runs its own fade and only
-- READS QuietHUD: whether it is loaded and switched on, and its opacity and timing settings (QuietHUDDB, its saved
-- table; nothing is ever written to it). Any value missing or not a number falls back to QuietHUD's own default.
-- db.idleFade: nil = auto (on while QuietHUD is on), true or false = his pick (menu box, /devilhud idlefade).
-- Awake: in combat, a target, or moving. "linger" seconds after the last of those the HUD (vines and pips too) fades
-- from "Opacity when active" down to the idle opacity, and comes back as soon as one is true again. Edit mode and the
-- Test stay solid. With the fade on and no QuietHUD: full when awake, gone when idle, the same timing.
hud.fade = { k = 1, last = 0, moving = false, IN = 0.15 }
function hud.fade.quiet()
  local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
  if not (loaded and loaded("QuietHUD")) then return nil end
  return type(QuietHUDDB) == "table" and QuietHUDDB or {}
end
-- One QuietHUD setting, or its default (QuietHUD 1.4.0's FIELDS) when unreadable.
function hud.fade.qnum(key, def, lo, hi)
  local Q = hud.fade.quiet()
  local v = Q and Q[key]
  if type(v) ~= "number" or secret(v) then return def end
  return math.max(lo, math.min(hi, v))
end
function hud.fade.wanted()
  if db and db.idleFade ~= nil then return db.idleFade end
  local Q = hud.fade.quiet()
  return Q ~= nil and Q.enabled ~= false
end
function hud.fade.alpha(testing)
  local F = hud.fade
  if not F.on or E.on or testing then return 1 end
  local peak, floor = 1, 0
  if F.quiet() then peak, floor = F.qnum("base", 0.6, 0, 1), F.qnum("idle", 0, 0, 1) end
  floor = math.min(floor, peak)
  return floor + (peak - floor) * F.k
end
hud.fade.f = CreateFrame("Frame")
hud.fade.f:RegisterEvent("PLAYER_LOGIN")
hud.fade.f:RegisterEvent("PLAYER_STARTED_MOVING")
hud.fade.f:RegisterEvent("PLAYER_STOPPED_MOVING")
local function fadeTick(self, dt)
  local F, now = hud.fade, GetTime()
  -- QuietHUD can be switched on or off while playing; auto follows it at once
  local on = F.wanted()
  if on ~= F.on then F.on, F.k, F.last = on, 1, now; if db then hud.applyShown(hud.testing) end end
  if not on then return end
  if hud.inCombat or F.moving or UnitExists("target") then F.last = now end
  local want = (now - F.last < F.qnum("linger", 4, 0, 60)) and 1 or 0
  if F.k ~= want then
    local step = dt / (want > F.k and F.IN or F.qnum("fadeOutSeconds", 0.35, 0.05, 10))
    F.k = want > F.k and math.min(1, F.k + step) or math.max(0, F.k - step)
  end
  -- also when only QuietHUD's opacities changed (he moved its slider while the HUD sat still)
  local a = F.alpha(hud.testing)
  if a ~= F.applied and db then F.applied = a; hud.applyShown(hud.testing) end
end
-- On or off by the setting (and by QuietHUD in auto). From login the ticker runs every frame; while the fade is off
-- it only asks whether it should be on.
function hud.fade.refresh()
  local F = hud.fade
  F.on = F.wanted()
  F.k, F.last = 1, GetTime()
  F.f:SetScript("OnUpdate", fadeTick)
  if db then hud.applyShown(hud.testing) end
end
function hud.fade.event(_, event)
  if event == "PLAYER_LOGIN" then
    hud.fade.moving = IsPlayerMoving and IsPlayerMoving() and true or false
    hud.fade.refresh()
  else
    hud.fade.moving = event == "PLAYER_STARTED_MOVING"
  end
end
hud.fade.f:SetScript("OnEvent", hud.fade.event)
hud.combatWatch = CreateFrame("Frame")
hud.combatWatch:RegisterEvent("PLAYER_REGEN_DISABLED")
hud.combatWatch:RegisterEvent("PLAYER_REGEN_ENABLED")
hud.combatWatch:SetScript("OnEvent", function(_, event)
  hud.inCombat = event == "PLAYER_REGEN_DISABLED"
  if db then hud.applyShown(hud.testing) end
end)

function E.pieceHidden(piece)
  if piece == "cons" then return not hud.cons.on() end
  if hud.tui and hud.tui.owns(piece) then return hud.tui.hidden(piece) end   -- UI Mode (overhaul E, 2026-12-21 [B]): src\totalui.lua
  local P = E.mine("pieceHidden")
  return P and P[piece] or false
end

function E.hidePiece(piece, v)
  E.mine("pieceHidden", true)[piece] = v and true or nil
  E.tidy("pieceHidden")
  currentMode = nil; update(); hud.applyLayout()
end

-- G (2026-12-16 [B]): Show grid and Snap are two boxes, as Blizzard's. db.editGrid: the lines shown (2.4.0, his: "grid
-- is off by default in edit"); db.editSnap: snapping on, the default (false: off). The old box was both in one: E.start
-- splits it once (db.editG).
-- 2026-12-22 [A], his: "grid scaling, like how big the grid boxes are. thats something the default edit has and its handy":
-- db.editGridSize, Blizzard's slider (20 to 300 by 10), and Blizzard's snapping with it: a held box's edge or middle goes to a
-- grid line within 8 px (E.magnet), the game's frames too. Before, a drop went to the nearest 8 units, whatever was drawn.
function E.gridOn() return db.editGrid == true end
function E.snapOn() return db.editSnap ~= false end
function E.snap(v) return math.floor(v + 0.5) end   -- a drop that met no line: whole units
E.GRID_LO, E.GRID_HI, E.GRID_STEP = 10, 300, 10   -- (from 10: his, 2026-12-23, "id set its minimum value to 10 instead of 20")
function E.gridSize()
  local v = tonumber(db.editGridSize) or E.GRID
  return math.max(E.GRID_LO, math.min(E.GRID_HI, v))
end
function E.setGridSize(v)
  db.editGridSize = v ~= E.GRID and v or nil
  E.drawGrid()
end

-- The container: the HUD's own spot (hud.spot: this form's, or the shared db.x / db.y), which every socket hangs off. The frame itself sits at the spot
-- plus the bars' offset, so take that back out of a drag.
-- Read the spot from the frame's centre, never GetPoint: a drag re-anchors the frame to the nearest screen edge or
-- corner (BOTTOM in the lower third), so GetPoint's offsets are not from the centre. (His catch: dragged low, it
-- "snaps back to the default position".)
function hud.storeDragged()
  hud.settle()
  local hx, hy = hud:GetCenter()
  local ux, uy = UIParent:GetCenter()
  local k = UIParent:GetEffectiveScale() / hud:GetEffectiveScale()
  local bx, by = hud.layoutOff("bars")
  local x, y = hx - ux * k - bx, hy - uy * k - by
  local S = E.mine("sockets")
  if E.on then E.setSpot(E.snap(x), E.snap(y))
  elseif S and S.spot then E.setSpot(math.floor(x + 0.5), math.floor(y + 0.5))
  else db.x, db.y = math.floor(x + 0.5), math.floor(y - hud.held() + 0.5) end
  applyPosition()
  if E.on then E.drawGrid(); E.fit() end
end

-- The cursor in container units: the HUD's own scale, x from the spot's centre line, y from the stock top edge.
-- Measured from the spot (hud.spot), never the frame: the frame moves while the bars are held.
function E.cursor()
  local x, y = GetCursorPosition()
  local s = hud:GetEffectiveScale()
  local ux, uy = UIParent:GetCenter()
  local k = UIParent:GetEffectiveScale() / s
  local px, py = hud.spot()
  return x / s - ux * k - px, y / s - uy * k - py - hud:GetHeight() / 2
end

-- Drop a piece into socket i (1 = top): it leaves its place and the others close up around it.
function E.dropPiece(piece, i)
  local S = E.mine("sockets", true)
  if S.pfloat then S.pfloat[piece] = nil; if not next(S.pfloat) then S.pfloat = nil end end
  local o = {}
  for _, p in ipairs(E.stack()) do if p ~= piece then o[#o + 1] = p end end
  i = math.max(1, math.min(#o + 1, i))
  table.insert(o, i, piece)
  for _, p in ipairs(E.order()) do   -- the unsocketed ones keep a place in the list, after the stack
    local there = false
    for _, q in ipairs(o) do if q == p then there = true end end
    if not there then o[#o + 1] = p end
  end
  local same = true
  for k = 1, 4 do if o[k] ~= E.DEFAULT_ORDER[k] then same = false end end
  S.order = (not same) and o or nil
  E.tidy("sockets")
  currentMode = nil; update(); hud.applyLayout()
end

-- Unsocket a piece: it stays where it was let go (its offset from its stock place, on the grid with Snap on). G: an
-- axis that snapped to a line (E.magnet: keepX / keepY) keeps that place, to the pixel.
function E.floatPiece(piece, x, y, keepX, keepY)
  hud.settle()
  local S = E.mine("sockets", true)
  S.pfloat = S.pfloat or {}
  local px, py = hud.spot()
  S.pfloat[piece] = { keepX and math.floor(x + px + 0.5) or E.snap(x + px),
                      keepY and math.floor(y + py + 0.5) or E.snap(y + py) }   -- from the screen's centre
  currentMode = nil; update(); hud.applyLayout()
end

-- Which socket a piece held at frame height y would land in: the one whose middle is nearest, counting the others
-- as they close up without it.
function E.socketAt(piece, y)
  local o = {}
  for _, p in ipairs(E.stack()) do if p ~= piece then o[#o + 1] = p end end
  local best, bestD = 1, math.huge
  for i = 1, #o + 1 do
    local try = {}
    for k = 1, #o do try[k] = o[k] end
    table.insert(try, i, piece)
    local t, h = E.tops(try)
    local d = math.abs((t[piece] - h[piece] / 2) - y)
    if d < bestD then best, bestD = i, d end
  end
  return best
end

-- The icons as they stand in this form's two rows (every icon, hidden ones too, while editing).
function E.rowList(row) return row == "top" and activeSlots or activeRow end
function E.rowFrames(row) return row == "top" and slots or rowSlots end
function E.rowKeys(row)
  local list, out = E.rowList(row), {}
  for i = 1, #list do out[i] = hud.iconKey(list[i]) end
  return out
end

-- BUILD SLOTS (2026-12-17 [B]): drop an icon on slot pos of a row (1 to the row's count). Every row's slots are saved
-- then, empty ones as false.
-- D (2026-12-18 [B]), his rule: "No we dont want any icons swapping around, it only gets dropped into an empty socket
-- just like blizzard. if u drop it in a full socket it swaps places and the icon you swapped with is now held". So an
-- empty slot takes it; on an icon, it takes that slot and the icon that was there is held (E.carry), as Blizzard's
-- cursor takes the action a drop replaces. The slot the dropped one left stays empty: nothing moves on its own. (12-17's
-- trade, the other icon going to the slot the dropped one left, is gone.) A slot that looks empty in Edit mode (the
-- icon saved there is hidden, not learned or standing alone) is empty to a drop: that icon leaves the slot and takes
-- the first empty one when it shows again.
function E.dropIcon(key, row, pos)
  local map = E.map
  if not (map and E.cand and E.cand[key]) or not row then return false end
  if not pos or pos < 1 then pos = 1 end

  -- 1. Lista ordenada dos icones atualmente visiveis na barra destino (sem buracos)
  local visKeys = {}
  local curList = E.rowList(row)
  for i = 1, #curList do
    local d = curList[i]
    local k = d and hud.iconKey(d)
    if k and not hud.iconFloat(d) then
      visKeys[#visKeys + 1] = k
    end
  end

  -- 2. Remove a skill arrastada da barra de origem (pode ser a mesma ou outra barra)
  for _, r in ipairs(E.ROW3) do
    for p, k in pairs(map[r]) do
      if k == key then map[r][p] = nil end
    end
  end
  for i = #visKeys, 1, -1 do
    if visKeys[i] == key then table.remove(visKeys, i) end
  end

  -- 3. Insere exatamente na posicao visual onde voce soltou (1..#visKeys+1)
  local insertAt = math.max(1, math.min(#visKeys + 1, pos))
  table.insert(visKeys, insertAt, key)

  -- 4. Regrava map[row] compacto na nova ordem (e preserva quaisquer skills ocultas no final)
  local extras = {}
  local seen = {}
  for i = 1, #visKeys do seen[visKeys[i]] = true end
  for p = 1, hud.cap(row) do
    local k = map[row][p]
    if k and not seen[k] then
      extras[#extras + 1] = k
      seen[k] = true
    end
  end
  local newMap = {}
  for i = 1, #visKeys do newMap[i] = visKeys[i] end
  for i = 1, #extras do newMap[#visKeys + i] = extras[i] end
  map[row] = newMap

  E.savePlaces()
  local S = E.mine("sockets", true)
  if S.float then S.float[key] = nil; if not next(S.float) then S.float = nil end end
  E.tidy("sockets")
  currentMode = nil; update(); hud.applyLayout()
  say(string.format("Moved %s -> slot %d.", tostring(key), insertAt))
  return true
end
-- the key of the icon drawn in a row's slot pos while editing (never one standing alone), or nil
function E.shownAt(row, pos)
  local list = E.rowList(row)
  for i = 1, #list do
    local d = list[i]
    if list.pos and list.pos[i] == pos and not hud.iconFloat(d) then return hud.iconKey(d) end
  end
end

-- D (2026-12-18 [B]): an icon held with no mouse button down (E.carry): the one a drop replaced ("click": the next
-- left click puts it down, wherever it is; a full-screen catcher takes that click, so the world and the windows under
-- it don't), or an entry dragged out of the Add icons list ("drag": let go to put it down). It follows the pointer, a
-- yellow box round the slot it would go to. Put down on a slot it goes there by E.dropIcon's rule (on an icon, that
-- one is held next); on the trash can it is taken off; anywhere else a held icon stands alone, as a dragged one does,
-- and an Add list entry goes back. Done or combat with an icon held: it is taken off (back in the Add icons list).
--   e: { key, def, own (this spec's own icon), held (already on the HUD, out of every row) }
function E.carryStart(e, mode)
  E.carry = { key = hud.iconKey(e.def), def = e.def, entry = e, mode = mode }
  local f = E.carryFrame
  if not f then
    f = CreateFrame("Frame", nil, hud)
    f.tex = f:CreateTexture(nil, "ARTWORK"); f.tex:SetAllPoints()
    E.carryFrame = f
  end
  f:SetFrameLevel(hud:GetFrameLevel() + 48)
  f:SetSize(ICON, ICON)
  local d, tex = e.def, nil
  if d.kind == "item" then pcall(function() tex = C_Item.GetItemIconByID(d.ids[1]) end) else tex = hud.defTexture(d) end
  f.tex:SetTexture(tex or 134400)
  f:SetAlpha(1)
  f:Show()
  local c = E.catcher
  if not c then
    c = CreateFrame("Frame", "DevilHUDEditCatcher", UIParent)
    c:SetAllPoints(UIParent)
    c:SetFrameStrata("FULLSCREEN_DIALOG")
    c:SetScript("OnMouseDown", function(_, btn) if btn == "LeftButton" and E.carry and E.carry.mode == "click" then E.putDown() end end)
    E.catcher = c
  end
  c:EnableMouse(mode == "click")
  c:Show()
  c:SetScript("OnUpdate", function() E.carryMove() end)
  if GameTooltip then GameTooltip:Hide() end
  E.carryMove()
  E.fit()
  E.paintHint()
end
function E.carryMove()
  local c, f = E.carry, E.carryFrame
  if not (c and f) then return end
  local cx, cy = E.cursor()
  local bx, by = hud.layoutOff("bars")
  f:ClearAllPoints(); f:SetPoint("CENTER", hud, "TOP", cx - bx, cy - by)
  E.dropMark(c.key)
  local click = c.mode == "click"
  local over = click and E.overTrash()
  E.paintTrash(click, over); f:SetAlpha(over and 0.5 or 1)
  if not click or over or E.rowUnder() then E.lines(nil, nil) else local _, _, ax, ay = E.magnet(f, f); E.lines(ax, ay) end
end
function E.carryEnd()
  E.carry = nil
  if E.carryFrame then E.carryFrame:Hide() end
  if E.catcher then E.catcher:SetScript("OnUpdate", nil); E.catcher:EnableMouse(false); E.catcher:Hide() end
  E.hideGuides()
end
-- the cursor over one of Edit mode's own windows (a click there with an icon held keeps holding it)
function E.overWindow()
  local x, y = GetCursorPosition()
  for _, w in ipairs({ E.tool, E.setFrame, E.addFrame }) do
    if w and w:IsVisible() then
      local s = w:GetEffectiveScale()
      local l, r, b, t = w:GetLeft(), w:GetRight(), w:GetBottom(), w:GetTop()
      if l and x / s >= l and x / s <= r and y / s >= b and y / s <= t then return true end
    end
  end
  return false
end
function E.putDown()
  local c = E.carry
  if not c then return end
  local click = c.mode == "click"
  local trash = click and E.overTrash()
  local row = not trash and E.rowUnder()
  local pos = row and E.slotUnder(row)
  if click and not trash and not row and E.overWindow() then return end   -- on the Edit window: still held
  local cx, cy = E.cursor()
  local dx, dy, ax, ay = 0, 0, nil, nil
  if click and not trash and not row then dx, dy, ax, ay = E.magnet(E.carryFrame, E.carryFrame) end
  E.carryEnd()
  if trash then
    E.takeOff(c.key)
  elseif pos then
    if not E.place(c.entry, row, pos) and click then E.takeOff(c.key) end
  elseif click then
    E.floatIcon(c.key, cx + dx, cy + dy, ax ~= nil, ay ~= nil)   -- off every row it stands alone
  else
    currentMode = nil; update(); hud.applyLayout()   -- an Add list entry let go off every row: nothing changes
  end
  E.paintHint()
  if E.addFrame and E.addFrame:IsShown() then E.paintAdd() end
end
-- Done or combat (E.stop) or another spec (E.show) with an icon held: it is taken off, back in the Add icons list
function E.carryDrop()
  local c = E.carry
  if not c then return end
  E.carryEnd()
  if c.mode == "click" then E.takeOff(c.key) end
end

-- D: an entry (this spec's own icon, another spec's, a racial, an other spell) put on slot pos of a row: shown again
-- or ticked first, then dropped there (E.dropIcon). False, with nothing changed, when no slot can take it (every row's
-- frames already hold an icon).
function E.place(e, row, pos)
  local key = hud.iconKey(e.def)
  local undo
  if e.held then
    -- already on the HUD
  elseif e.own then
    if E.isHidden(e.def) then E.setHidden(key, false); undo = function() E.setHidden(key, true) end end
  elseif e.key and not E.isAdded(e.key) then
    E.setAdded(e.key, true); undo = function() E.setAdded(e.key, false) end
  end
  if E.dropIcon(key, row, pos) then return true end
  if undo then undo() end
  say(T("No room for it: take an icon off first."))
  currentMode = nil; update(); hud.applyLayout()
  return false
end

-- D (2026-12-18 [B]): a spell let go on a slot from the game's cursor: the spellbook, or picked off an action bar
-- (Blizzard empties that bar slot when it is picked up). While a spell is held, every row's box shows (E.fit), whatever
-- is selected. Called from every Edit mode box and icon (OnReceiveDrag, and a press while the cursor holds something).
-- True when the cursor held anything (so the press starts no drag); the spell is taken (ClearCursor) only when it went
-- on. F step 2: an item or a macro the same way (E.itemEntry, E.macroEntry); anything else (a mount, a pet, money) is
-- refused with a line.
function E.spellName(id)
  local n
  pcall(function() n = C_Spell.GetSpellName(id) end)
  if not n then pcall(function() local i = C_Spell.GetSpellInfo(id); n = i and i.name end) end
  return plain(n)
end
function E.spellEntry(name)
  local en = LOC.en(name)
  local function same(n) return type(n) == "string" and (n == name or n == en or LOC.loc(n) == name) end
  local function is(d)
    if not d or d.kind == "item" then return false end
    if same(d.name) or same(d.base) then return true end
    for _, a in ipairs(d.alt or {}) do if same(a) then return true end end
    for _, a in ipairs(d.totems or {}) do if same(a) then return true end end
    return false
  end
  local f, cat = hud.layoutForm(), E.catalogue()
  local added = {}
  for _, e in ipairs(hud.added(f)) do added[e.def] = e end
  for k, c in pairs(E.cand or {}) do   -- on this spec's HUD already: shown, hidden, standing alone, or added
    if is(c.def) then return added[c.def] or { key = k, def = c.def, own = true } end
  end
  for _, e in ipairs(cat.list) do   -- another spec's, or this race's racial
    if is(e.def) and not (cat.native[f] and cat.native[f][e.key]) and (e.home ~= "racial" or E.racialListed(e.def)) then return e end
  end
  return E.extraEntry(name)   -- an other spell (the General tab's too)
end
-- F step 2: an item off the cursor: a slot of the HUD's own that counts it (a class's potion slot, this spec's or
-- another's, as a dropped spell finds its icon), else an item slot of its own (E.userEntry)
function E.itemEntry(id)
  if type(id) ~= "number" then return nil end
  local function has(d)
    if not d or d.kind ~= "item" or d.ammo then return false end
    for _, x in ipairs(d.ids or {}) do if x == id then return true end end
    return false
  end
  local f, cat = hud.layoutForm(), E.catalogue()
  local added = {}
  for _, e in ipairs(hud.added(f)) do added[e.def] = e end
  for k, c in pairs(E.cand or {}) do
    if has(c.def) then return added[c.def] or { key = k, def = c.def, own = true } end
  end
  for _, e in ipairs(cat.list) do
    if has(e.def) and not (cat.native[f] and cat.native[f][e.key]) then return e end
  end
  return E.userEntry("item:" .. id)
end
-- a macro off the cursor (its index on the macro page), by its name
function E.macroEntry(index)
  local name
  pcall(function() name = GetMacroInfo(index) end)
  name = plain(name)
  if type(name) ~= "string" or name == "" then return nil end
  return E.userEntry("macro:" .. name)
end
function E.takeCursor()
  if not E.on or E.carry then return false end
  local kind, a, b, id = GetCursorInfo()
  if not kind then return false end
  if InCombatLockdown and InCombatLockdown() then return true end
  if kind ~= "spell" and kind ~= "item" and kind ~= "macro" then say(T("Only spells, items and macros can go on the HUD.")); return true end
  local row = E.rowUnder()
  local pos = row and E.slotUnder(row)
  if not pos then return true end
  if kind ~= "spell" then
    local e = kind == "item" and E.itemEntry(plain(a)) or (kind == "macro" and E.macroEntry(plain(a)))
    if not e then say(T("Only spells, items and macros can go on the HUD.")); return true end
    ClearCursor()
    E.place(e, row, pos)
    return true
  end
  id = plain(id)
  if type(id) ~= "number" and type(a) == "number" then   -- (a spellbook slot, should the client give no ID)
    pcall(function()
      local bank = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or "player"
      local i = C_SpellBook.GetSpellBookItemInfo(a, bank)
      id = i and plain(i.spellID)
    end)
  end
  local name = type(id) == "number" and E.spellName(id)
  local e = name and E.spellEntry(name)
  if not e then say(T("That spell can't go on the HUD.")); return true end
  ClearCursor()
  E.place(e, row, pos)
  return true
end
-- the game's cursor, watched while Edit mode is open (the Edit window's OnUpdate): a spell on it shows every row's box
-- and the slot it would go to
function E.watchCursor()
  local k = GetCursorInfo and GetCursorInfo()
  local spell = (k == "spell" or k == "item" or k == "macro") or nil   -- F step 2: an item or a macro too
  if spell ~= E.cursorSpell then
    E.cursorSpell = spell
    E.fit()
    if not spell and not E.carry then E.hideGuides() end
  end
  if spell and not E.carry then E.dropMark() end
end
function E.taking() return (E.carry or E.cursorSpell) and true or false end
-- every row's slots as they stand (E.map), into this spec's saved layout: a key per slot, false for an empty one,
-- nothing after the last icon
function E.savePlaces()
  local S = E.mine("sockets", true)
  for _, r in ipairs(E.ROW3) do
    local m, t, last = E.map[r], {}, 0
    for p in pairs(m) do if p > last then last = p end end
    for p = 1, last do t[p] = m[p] or false end
    S[r] = last > 0 and t or nil
  end
end
-- BUILD SLOTS: a row's Slots setting (1 to its frames), this spec only. The icons stay in their slots: past a smaller
-- count they wait, unseen, and come back when it grows.
function E.setSlots(row, n)
  local S = E.mine("sockets", true)
  S.slots = S.slots or {}
  S.slots[row] = math.max(1, math.min(hud.cap(row), math.floor(tonumber(n) or 1)))
  currentMode = nil; update(); hud.applyLayout()
  if E.addFrame and E.addFrame:IsShown() then E.paintAdd() end
end

-- Unsocket an icon: it stays where it was let go (its centre, container units; on the grid with Snap on). It keeps
-- its slot in its row's list, so it is still drawn; BUILD SLOTS: its slot stays, empty (a socket in Edit mode).
-- keepX / keepY: that axis lined up with something (E.magnet), so the grid leaves it be (as E.floatPiece).
function E.floatIcon(key, x, y, keepX, keepY)
  hud.settle()
  local S = E.mine("sockets", true)
  S.float = S.float or {}
  local px, py = hud.spot()
  S.float[key] = { keepX and math.floor(x + px + 0.5) or E.snap(x + px),
                   keepY and math.floor(y + py + 0.5) or E.snap(y + py) }   -- from the screen's centre
  currentMode = nil; update(); hud.applyLayout()
end

-- BUILD SLOTS (2026-12-17 [B], from Class HUD): every row is a fixed number of slots, his "new action bars with
-- invisible sockets that are visible in edit mode" (23:1x, 12-16). stock: the icons each row keeps a slot for
-- (buildSlots), in its usual order. Each icon gets one slot:
--   1. its saved one: db.sockets[form].top / bottom hold a key or false (an empty slot) per slot. A list saved before
--      slots has no false, so it reads packed from slot 1;
--   2. else, in a row with nothing saved, its place in the row's usual order (an icon that starts hidden after the rest,
--      so a row looks as it always has);
--   3. else the first empty slot in its row, then in the other (top -> bottom, bottom -> top).
-- A row has S.slots[row] slots (its Slots setting), or by default as many as its usual icons that don't start hidden,
-- grown to the last one shown (an added icon, one ticked back on), never more than its frames. An icon past a smaller
-- count keeps its slot and comes back when the count grows (Blizzard's own). The slot of an icon not learned, hidden or
-- taken off stays empty: in play nothing is drawn there and nothing shifts; in Edit mode it is a dark socket (layoutRow).
-- Out: top / bottom hold the icons shown, in slot order, with .pos (each one's slot) and .count (the row's slots). In
-- play a hidden row shows nothing (count 0); while editing it keeps its icons, greyed, so it can be shown.
-- DevilHUD has two rows (Class HUD's utility row isn't in it), so E.ROW3 lists two; the name is Class HUD's.
E.ROW3 = { "top", "bottom" }
E.SPILL = { top = { "top", "bottom" }, bottom = { "bottom", "top" } }
function hud.cap(r) return r == "top" and maxTop() or maxBot() end
function hud.arrange(top, bottom, stock)
  local S = E.mine("sockets")
  local out, cand, order = { top = top, bottom = bottom }, {}, {}
  stock = stock or { top = { unpack(top) }, bottom = { unpack(bottom) } }
  for _, r in ipairs(E.ROW3) do
    order[r] = {}
    for pass = 1, 2 do   -- the icons that start hidden after the rest
      for _, d in ipairs(stock[r]) do
        local k = hud.iconKey(d)
        if k and not cand[k] and (pass == 2) == (d.off and true or false) then
          order[r][#order[r] + 1] = k
          cand[k] = { def = d, row = r, at = #order[r] }
        end
      end
    end
  end
  local map, count, saved, placed = {}, {}, {}, {}
  local carried = E.carry and E.carry.key   -- D: an icon held (E.carry) is out of every row until it is put down
  if carried and cand[carried] then placed[carried] = true end
  for _, r in ipairs(E.ROW3) do
    map[r] = {}
    local n = S and S.slots and tonumber(S.slots[r])
    count[r] = n and math.max(1, math.min(hud.cap(r), math.floor(n))) or nil
    saved[r] = S and type(S[r]) == "table" and S[r] or nil
    for p, k in pairs(saved[r] or {}) do   -- 1. saved slots
      if type(p) == "number" and p >= 1 and p <= hud.cap(r) and cand[k] and not placed[k] and not map[r][p] then
        map[r][p] = k; placed[k] = true
      end
    end
  end
  for _, r in ipairs(E.ROW3) do   -- 2. a row with nothing saved: its usual order
    if not saved[r] then
      for _, k in ipairs(order[r]) do
        local at = cand[k].at
        if not placed[k] and at <= hud.cap(r) and not map[r][at] then map[r][at] = k; placed[k] = true end
      end
    end
  end
  local function free(r)
    for p = 1, count[r] or hud.cap(r) do if not map[r][p] then return p end end
  end
  for _, r in ipairs(E.ROW3) do   -- 3. the rest: the first empty slot, its own row first
    for _, k in ipairs(order[r]) do
      if not placed[k] then
        for _, r2 in ipairs(E.SPILL[r]) do
          local p = free(r2)
          if p then map[r2][p] = k; placed[k] = true; break end
        end
      end
    end
  end
  E.room = {}   -- whether a row has an empty slot left for one more (the Add icons list's "full")
  for _, r in ipairs(E.ROW3) do E.room[r] = free(r) ~= nil end
  for _, r in ipairs(E.ROW3) do
    local base, last = 0, 0
    for _, k in ipairs(order[r]) do if not cand[k].def.off then base = base + 1 end end
    for p, k in pairs(map[r]) do if p > last and not E.isHidden(cand[k].def) then last = p end end
    count[r] = count[r] or math.min(hud.cap(r), math.max(base, last))
    local l, off = out[r], not E.on and E.pieceHidden(r)
    wipe(l)
    l.pos, l.count = {}, off and 0 or count[r]
    if not off then
      for p = 1, count[r] do
        local k = map[r][p]
        local d = k and cand[k].def
        -- DevilHUD custom: compacta icones sem buracos; no Edit Mode mostra apenas +1 slot vazio para arrastar!
        if d and usable(d) and not E.isHidden(d) and (E.on or not E.isGhost(d)) then
          l[#l + 1] = d
          l.pos[#l] = #l
        end
      end
      if not E.on then
        l.count = #l
      else
        l.count = math.min(hud.cap(r), #l + 1)
      end
    end
  end
  E.map, E.cand, E.count = map, cand, count
end

-- buildSlots asks this of each icon after showing it (a freehand leftover; a hidden icon is now out of its row)
function hud.hideInPlay() return false end

-- G (2026-12-16 [B]): Edit mode the Blizzard way, in place of the sockets' green and blue boxes and Shift + drag (his:
-- "our socket system is clever by design but a little clunky in practice"; the mock-up approved 21:5x: "mock up looks
-- good lets proceed with it and see how it feels"). Every piece wears Blizzard's own Edit Mode box: the nine-slice
-- layout of EditModeSystemTemplates.lua with the atlases editmode-actionbar-highlight (blue) and -selected (yellow).
--   Nothing selected  the HUD's stack is one box (E.grip); a piece pulled out of it has a box of its own. A press and
--                     drag moves the HUD; a click selects it.
--   The HUD selected  (E.sel = "hud") each part shows its box. A click on one selects it; a drag pulls it out: let go
--                     over the stack and it takes that place (a red line marks where), anywhere else and it stands
--                     alone, snapped on the drop to the screen's centre and edges and the other pieces' edges.
--   A part selected   (E.sel = "top" ...) a row's icons are action-bar slots: drag one onto another and that one is held (D),
--                     onto an empty slot to go there, off every row to stand it alone (2026-12-17); a right-click
--                     takes it off the HUD (back to the Add icons list).
-- The selection's settings are in one window at Blizzard's spot (E.settings). The saved data is the sockets' own
-- (db.sockets order / pfloat / float / spot, hidden, pieceHidden, added), so every layout and share code carries over.
E.NINE = {
  TopRightCorner = { atlas = "%s-NineSlice-Corner", mirrorLayout = true, x = 8, y = 8 },
  TopLeftCorner = { atlas = "%s-NineSlice-Corner", mirrorLayout = true, x = -8, y = 8 },
  BottomLeftCorner = { atlas = "%s-NineSlice-Corner", mirrorLayout = true, x = -8, y = -8 },
  BottomRightCorner = { atlas = "%s-NineSlice-Corner", mirrorLayout = true, x = 8, y = -8 },
  TopEdge = { atlas = "_%s-NineSlice-EdgeTop" },
  BottomEdge = { atlas = "_%s-NineSlice-EdgeBottom" },
  LeftEdge = { atlas = "!%s-NineSlice-EdgeLeft" },
  RightEdge = { atlas = "!%s-NineSlice-EdgeRight" },
  Center = { atlas = "%s-NineSlice-Center", x = -8, y = 8, x1 = 8, y1 = -8 },
}
E.ROWS = { top = true, bottom = true }   -- DevilHUD: two rows
E.NAMES = {}
for _, p in ipairs(E.PIECES) do E.NAMES[p[1]] = p[2] end
E.NAMES.cons = "Consumables"   -- 2026-12-20: the consumables bag, a window of its own, has a box and settings here too
function E.nameOf(k) if k == "hud" then return "DevilHUD" end return T(E.NAMES[k] or k) end

-- A box's look: selected (yellow) or not (blue). noCenter leaves only its frame: the HUD's round its parts, a selected
-- row's round its icons (they stay in reach).
function E.paintBox(f, selected, noCenter)
  local kit = selected and "editmode-actionbar-selected" or "editmode-actionbar-highlight"
  if f.kit ~= kit then
    f.kit = kit
    if NineSliceUtil and NineSliceUtil.ApplyLayout then
      NineSliceUtil.ApplyLayout(f, E.NINE, kit)
    else   -- no NineSliceUtil (the dry tests): a flat fill in the atlases' colours
      f.flat = f.flat or f:CreateTexture(nil, "BACKGROUND")
      f.flat:SetAllPoints()
      if selected then f.flat:SetColorTexture(1, 0.82, 0, 0.25) else f.flat:SetColorTexture(0.25, 0.6, 1, 0.28) end
    end
  end
  f.noCenter = noCenter and true or false
  if type(f.Center) == "table" then f.Center:SetShown(not noCenter) end
  if f.flat then f.flat:SetShown(not noCenter) end
end

-- Hover, as Blizzard's: the box brightens and the tooltip names it, "Click to edit" while it isn't selected.
function E.hover(m, on)
  if on and not m.glow and NineSliceUtil and NineSliceUtil.ApplyLayout then
    m.glow = CreateFrame("Frame", nil, m)
    m.glow:SetAllPoints(); m.glow:SetAlpha(0.4)
    NineSliceUtil.ApplyLayout(m.glow, E.NINE, "editmode-actionbar-highlight")
  end
  local busy = E.drag or E.dragIcon or E.carry or (E.allGrip and E.allGrip.moved)
  if m.glow then
    if type(m.glow.Center) == "table" then m.glow.Center:SetShown(not m.noCenter) end
    m.glow:SetShown(on and not busy and true or false)
  end
  if not GameTooltip then return end
  if on and not busy then
    GameTooltip:SetOwner(m, "ANCHOR_CURSOR")
    GameTooltip:SetText(E.nameOf(m.key))
    if E.sel ~= m.key then GameTooltip:AddLine(T("Click to edit"), 1, 1, 1) end
    GameTooltip:Show()
  else
    GameTooltip:Hide()
  end
end

-- A box's words: the selected part's name left of it (yellow), the selected HUD's above it; a hidden part says so
-- inside its box, dimmed.
function E.labelBox(m)
  local k, t = m.key, m.label
  local hidden = k ~= "hud" and E.pieceHidden(k)
  m:SetAlpha((hidden and E.sel ~= k) and 0.55 or 1)
  t:ClearAllPoints()
  if E.sel == k then
    t:SetFontObject("GameFontHighlightLarge")
    if k == "hud" then t:SetPoint("BOTTOM", m, "TOP", 0, 10); t:SetTextColor(1, 1, 1)
    else t:SetPoint("RIGHT", m, "LEFT", -14, 0); t:SetTextColor(1, 0.82, 0) end
    t:SetText(hidden and T("%s (hidden)"):format(E.nameOf(k)) or E.nameOf(k))
    t:Show()
  elseif hidden then
    t:SetFontObject("GameFontHighlight"); t:SetTextColor(1, 1, 1)
    t:SetPoint("CENTER", m, "CENTER", 0, 0)
    t:SetText(T("Hidden"))
    t:Show()
  else
    t:Hide()
  end
end

-- One box per piece. A press pulls it once the cursor has moved 4 px; a click selects it.
local function moverFor(key)
  local m = CreateFrame("Frame", nil, hud)
  m:SetFrameLevel(hud:GetFrameLevel() + 40)
  m.key = key
  m.label = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
  m.label:Hide()
  E.paintBox(m, false)
  m:EnableMouse(true)
  m:SetScript("OnMouseDown", function(_, btn) if btn == "LeftButton" and not E.takeCursor() then E.grabPiece(key) end end)
  m:SetScript("OnMouseUp", function() E.release() end)
  m:SetScript("OnReceiveDrag", function() E.takeCursor() end)   -- D: a spell from the spellbook
  m:SetScript("OnEnter", function(self) E.hover(self, true) end)
  m:SetScript("OnLeave", function(self) E.hover(self, false) end)
  return m
end

-- What is selected: nil, "hud" or a piece. The boxes, the icons in reach, the settings window and the hint follow it.
function E.select(sel)
  if sel ~= nil and sel ~= "hud" and not E.NAMES[sel] then sel = nil end
  E.sel = sel
  E.fit()
  E.paintSettings()
end

-- Press on a piece's box: it pulls out once the cursor has moved 4 px.
function E.grabPiece(piece)
  local x, y = E.cursor()
  E.held = { piece = piece, x = x, y = y }
  if GameTooltip then GameTooltip:Hide() end
  local m = E.movers[piece]
  m:SetScript("OnUpdate", function()
    local h = E.held
    if not h then return end
    local cx, cy = E.cursor()
    if not E.drag and math.abs(cx - h.x) + math.abs(cy - h.y) <= 4 then return end
    E.drag = { piece = piece, dx = cx - h.x, dy = cy - h.y }
    hud.applyLayout()
    E.guide(piece)
  end)
end

-- Press on an icon in reach (any row's once something is selected, or one standing alone): it pulls out once the cursor
-- has moved 4 px; a press that never pulls selects its row.
-- Its empty slot stays while it is held; a yellow box round a slot marks where it would go, and off every row red lines
-- show what it would line up with: let go there and it stands alone (2026-12-17; it used to come off the HUD).
function E.grabIcon(s)
  local x, y = E.cursor()
  E.held = { icon = s, x = x, y = y, key = hud.iconKey(s.def) }
  if GameTooltip then GameTooltip:Hide() end
  s:SetScript("OnUpdate", function(self)
    local h = E.held
    if not h then return end
    local cx, cy = E.cursor()
    if not h.moved and math.abs(cx - h.x) + math.abs(cy - h.y) <= 4 then return end
    -- the empty slot it leaves, drawn while it is held; an icon standing alone left no slot there, so nothing is drawn
    -- (2026-12-17 [B], his: "it leaves behind its socket box until its found its new location")
    if not h.moved then
      h.moved = true
      if not hud.iconFloat(self.def) then E.holeAt(self) end
      E.dragIcon = self; E.fit()
    end
    local bx, by = hud.layoutOff("bars")   -- container units to the frame's own
    -- 2026-12-17 [B], his: "when i drag the icon its not centered on the cursor. its kind of diagonally up and to the
    -- right of the cursor": held centred on the pointer. The arrow stays (his: "its ok if the cursor is visible"; a
    -- SetCursor to Blizzard's blank texture didn't hide it in Forever, 02:08). The yellow box round the target slot
    -- draws above it (E.dropMark).
    self:ClearAllPoints()
    self:SetPoint("CENTER", hud, "TOP", cx - bx, cy - by)
    E.dropMark(h.key)
    -- 2026-12-17: off every row it would stand alone: the red lines show what it would line up with
    local over = E.overTrash()   -- 2026-12-17: the trash can lit while an icon is held, red with it over the can
    E.paintTrash(true, over); self:SetAlpha(over and 0.5 or 1)
    if over or E.rowUnder() then E.lines(nil, nil) else local _, _, ax, ay = E.magnet(self, self); E.lines(ax, ay) end
  end)
end

-- A held piece's middle, container units, from where it is now (the drag included)
function E.heldMid(piece)
  local _, oy = hud.layoutOff(piece)
  local tops = E.tops(E.DEFAULT_ORDER, true)   -- 2026-11-30: oy is from today's stock place
  local _, hgt = E.tops(E.DEFAULT_ORDER)
  return (tops[piece] or 0) + oy - (hgt[piece] or 0) / 2
end

-- Let go. A pulled piece over the stack takes the socket nearest its middle; anywhere else it stands alone, snapped
-- (E.magnet). A pulled icon goes onto the slot under the cursor (D: an icon there is held next, E.dropIcon); off every row
-- it stands alone, lined up the same way (2026-12-17). A press that never pulled is a click: on
-- a box it selects that piece; on an icon it selects the icon's row (2026-12-18; G: a click no longer hides an icon).
function E.release()
  local h = E.held
  E.held = nil
  if not h then return end
  E.hideGuides()
  if h.piece then
    local m = E.movers[h.piece]
    m:SetScript("OnUpdate", nil)
    if E.drag then
      local mid, inside = E.heldMid(h.piece), E.inContainer(E.cursor())
      local ox, oy = hud.layoutOff(h.piece)   -- where it is now, drag included
      local dx, dy, ax, ay = 0, 0, nil, nil
      if not inside then dx, dy, ax, ay = E.magnet(m, h.piece) end
      E.drag = nil
      if inside then E.dropPiece(h.piece, E.socketAt(h.piece, mid))
      else E.floatPiece(h.piece, ox + dx, oy + dy, ax ~= nil, ay ~= nil) end
    else
      E.select(h.piece)
    end
    return
  end
  local s = h.icon
  s:SetScript("OnUpdate", nil)
  s:SetAlpha(1)
  E.dragIcon = nil
  if not h.moved then E.select(s.row); return end   -- 2026-12-18: a click on an icon selects its row (its settings)
  local row = E.rowUnder()
  if E.overTrash() then
    E.takeOff(h.key)   -- 2026-12-17: the trash can
  elseif row then
    if not E.dropIcon(h.key, row, (E.slotUnder(row))) then
      currentMode = nil; update(); hud.applyLayout()
    end
  else
    -- 2026-12-17 [B], his look at the slots: "we want the icons to live on their own if people want that level of
    -- customization" ("when i drag one out it disappears"). Off every row it stands alone where it is drawn (centred
    -- on the pointer), lined up as a part is (E.magnet). Its row keeps its slot, empty. Right-click takes an icon off
    -- now (E.hookIcon).
    local cx, cy = E.cursor()
    local dx, dy, ax, ay = E.magnet(s, s)
    E.floatIcon(h.key, cx + dx, cy + dy, ax ~= nil, ay ~= nil)
  end
end

-- G: an icon taken off the HUD (a right-click in Edit mode since 2026-12-17; before, a drop off every row): an icon
-- added from another spec (or a racial) is unticked, one of this spec's own is hidden in this spec, and neither stands
-- alone any more. It waits in the Add icons list.
function E.takeOff(key)
  local S = E.mine("sockets")
  if S and S.float and S.float[key] then S.float[key] = nil; if not next(S.float) then S.float = nil end; E.tidy("sockets") end
  local G = E.mine("ghost")   -- 2026-12-17: brought back, it shows
  if G and G[key] then G[key] = nil; E.tidy("ghost") end
  local def
  for _, l in ipairs({ activeSlots, activeRow }) do
    for _, d in ipairs(l) do if hud.iconKey(d) == key then def = d end end
  end
  if not def and E.cand and E.cand[key] then def = E.cand[key].def end   -- D: one held, out of every row
  local cat, f = E.catalogue(), hud.layoutForm()
  local ak = def and hud.addKey(def)
  if ak and cat.byKey[ak] and not (cat.native[f] and cat.native[f][ak]) and E.isAdded(ak) then E.setAdded(ak, false)
  elseif def and (def.extra or def.user) then E.setAdded(key, false)   -- D: an other spell is unticked (hidden, it stayed ticked); F: an item or macro too
  else E.setHidden(key, true) end
end
-- this spec's icon shown or hidden (saved only when it differs from how the icon starts, 0.3.8)
function E.setHidden(key, v)
  v = v and true or false
  local H = E.mine("hidden", true)
  if v == E.offByDefault(key) then H[key] = nil else H[key] = v end
  E.tidy("hidden")
  currentMode = nil; update(); hud.applyLayout()
  if E.addFrame and E.addFrame:IsShown() then E.paintAdd() end
end

-- The container's box, container units: the HUD's width and the socketed stack's height, a little margin round it.
function E.box()
  local tops, h = E.tops(E.stack())
  local bottom = -16
  for _, p in ipairs(E.stack()) do bottom = math.min(bottom, tops[p] - h[p]) end
  local half = hud:GetWidth() / 2
  return -half - 10, half + 10, 0, bottom - 6
end
function E.inContainer(x, y)
  local l, r, t, b = E.box()
  return x >= l and x <= r and y <= t and y >= b
end

-- the row whose box the cursor is over, or nil (an empty row keeps a box, see E.fit)
function E.rowUnder()
  local x, cy = GetCursorPosition()
  for _, row in ipairs({ "top", "bottom" }) do
    local m = E.movers[row]
    if m and m:IsShown() then
      local s = m:GetEffectiveScale()
      local l, r, b, t = m:GetLeft(), m:GetRight(), m:GetBottom(), m:GetTop()
      if l and x / s >= l and x / s <= r and cy / s >= b and cy / s <= t then return row end
    end
  end
end

-- BUILD SLOTS: the slot a drop lands on, the nearest middle to the cursor among the row's slots (its icons, its empty
-- sockets, and the held icon's own slot); and the frame drawn there, for the yellow box round it (E.dropMark).
function E.slotUnder(row)
  local x = GetCursorPosition()
  local m = E.movers and E.movers[row]
  if m and m:IsShown() then
    local sc = m:GetEffectiveScale()
    local l, r = m:GetLeft(), m:GetRight()
    local cur = E.rowList(row)
    local total = (cur and cur.count) or (cur and #cur) or 1
    if sc and sc > 0 and l and r and r > l and total >= 1 then
      local pct = ((x / sc) - l) / (r - l)
      local idx = math.floor(pct * total) + 1
      if idx < 1 then idx = 1 elseif idx > total then idx = total end
      local frames = E.rowFrames(row)
      local fr = frames and frames[idx]
      return idx, fr
    end
  end
  local best, far, frame
  local function try(f, p)
    if not (f and p and f:IsShown()) then return end
    local cx = f:GetCenter()
    local d = cx and math.abs(cx * f:GetEffectiveScale() - x)
    if d and (not far or d < far) then best, far, frame = p, d, f end
  end
  local list = E.rowFrames(row)
  for k = 1, #E.rowList(row) do
    local s = list[k]
    if s ~= E.dragIcon and s.def and not hud.iconFloat(s.def) then try(s, s.pos) end
  end
  for _, h in ipairs(list.holes or {}) do try(h, h.pos) end
  if E.hole and E.hole.row == row then try(E.hole, E.hole.pos) end
  return best, frame
end

-- G: the held icon's empty slot, a dark square where it was (Blizzard's empty action button)
function E.holeAt(s)
  local f = E.hole
  if not f then
    f = CreateFrame("Frame", nil, hud)
    f.bg = f:CreateTexture(nil, "ARTWORK"); f.bg:SetAllPoints(); f.bg:SetColorTexture(0.05, 0.05, 0.07, 0.85)
    f.edge = f:CreateTexture(nil, "BORDER")
    f.edge:SetPoint("TOPLEFT", -1, 1); f.edge:SetPoint("BOTTOMRIGHT", 1, -1); f.edge:SetColorTexture(0.45, 0.45, 0.5, 0.9)
    E.hole = f
  end
  f:SetFrameLevel(hud:GetFrameLevel() + 44)
  f.pos, f.row = s.pos, s.row   -- BUILD SLOTS: a drop back on it puts the icon back
  f:SetSize(s:GetWidth(), s:GetHeight())
  f:ClearAllPoints()
  local p1, rel, p2, px, py = s:GetPoint(1)
  if p1 then f:SetPoint(p1, rel, p2, px, py) end
  f:Show()
end

-- G: where the held icon would go: a yellow box round the slot it would land on (BUILD SLOTS: the line between two
-- icons went with the fixed slots). Off every row it stands alone; over the trash can it dims (E.grabIcon).
function E.dropMark(key)
  local line, box = E.markLine, E.markBox
  if not line then
    line = CreateFrame("Frame", nil, hud)
    line.t = line:CreateTexture(nil, "OVERLAY"); line.t:SetAllPoints(); line.t:SetColorTexture(1, 0.82, 0, 1)
    box = CreateFrame("Frame", nil, hud)
    box.e = {}
    for i = 1, 4 do box.e[i] = box:CreateTexture(nil, "OVERLAY"); box.e[i]:SetColorTexture(1, 0.82, 0, 1) end
    box.e[1]:SetPoint("TOPLEFT"); box.e[1]:SetPoint("TOPRIGHT"); box.e[1]:SetHeight(2)
    box.e[2]:SetPoint("BOTTOMLEFT"); box.e[2]:SetPoint("BOTTOMRIGHT"); box.e[2]:SetHeight(2)
    box.e[3]:SetPoint("TOPLEFT"); box.e[3]:SetPoint("BOTTOMLEFT"); box.e[3]:SetWidth(2)
    box.e[4]:SetPoint("TOPRIGHT"); box.e[4]:SetPoint("BOTTOMRIGHT"); box.e[4]:SetWidth(2)
    E.markLine, E.markBox = line, box
  end
  line:Hide(); box:Hide()
  local row = E.rowUnder()
  if not row then return end   -- 2026-12-17: off every row it stands alone, so it no longer dims there
  -- BUILD SLOTS: a yellow box round the slot it would land on, empty or an icon it would take the place of (D)
  local _, f = E.slotUnder(row)
  if not f then return end
  box:SetFrameLevel(hud:GetFrameLevel() + 49); box:ClearAllPoints()   -- above the held icon (+48), centred over it
  box:SetPoint("TOPLEFT", f, "TOPLEFT", -3, 3); box:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 3, -3)
  box:Show()
end

-- A frame's edges in UIParent units
function E.rectOf(f)
  local l, r, b, t = f:GetLeft(), f:GetRight(), f:GetBottom(), f:GetTop()
  if not (l and r and b and t) then return end
  local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
  return l * k, r * k, b * k, t * k
end
-- the boxes a dropped one can line up with: the HUD's (unless it is the one held), and each piece standing alone
function E.others(skip)
  local out = {}
  if skip ~= "hud" and E.allGrip and E.allGrip:IsShown() then out[#out + 1] = E.allGrip end
  if hud.tui then hud.tui.others(out, skip) end   -- UI Mode (overhaul E, 2026-12-21 [B]): src\totalui.lua: its boxes line up too
  for k, m in pairs(E.movers or {}) do
    if k ~= skip and m:IsShown() and E.pieceFloat(k) then out[#out + 1] = m end
  end
  -- 2026-12-17: and each icon standing alone (skip: the icon held), so lone icons line up with each other
  for _, list in ipairs({ slots, rowSlots }) do
    for _, s in ipairs(list) do
      if s ~= skip and s:IsShown() and s.def and hud.iconFloat(s.def) then out[#out + 1] = s end
    end
  end
  return out
end
-- G: snapping on the drop, Blizzard's magnetism (EditModeUtil): within 8 px of the screen's centre lines (its middle or
-- an edge) or edges, or of another box's edges (side by side, or lined up), the box lines up with it. Returns the move,
-- HUD units, and the lines it met (UIParent units, nil where none), for the red guides.
-- With the grid shown, its lines too, where nothing else is in reach: a neighbour comes first, so two bars still rest edge to
-- edge with a grid line between them.
function E.magnet(box, skip)
  if not E.snapOn() or not box then return 0, 0 end
  local l, r, b, t = E.rectOf(box)
  if not l then return 0, 0 end
  local W, H = UIParent:GetWidth(), UIParent:GetHeight()
  local xs, ys = { { W / 2, true }, { 0 }, { W } }, { { H / 2, true }, { 0 }, { H } }
  for _, o in ipairs(E.others(skip)) do
    local ol, orr, ob, ot = E.rectOf(o)
    if ol then xs[#xs + 1] = { ol }; xs[#xs + 1] = { orr }; ys[#ys + 1] = { ob }; ys[#ys + 1] = { ot } end
  end
  local G = E.gridOn() and E.gridSize()
  local function near(lines, a, z, c)
    local best, shift, at
    for _, L in ipairs(lines) do
      for _, v in ipairs(L[2] and { a, z, (a + z) / 2 } or { a, z }) do
        local d = L[1] - v
        if math.abs(d) <= 8 and (not best or math.abs(d) < best) then best, shift, at = math.abs(d), d, L[1] end
      end
    end
    if G and not at then
      for _, v in ipairs({ a, z, (a + z) / 2 }) do
        local line = c + math.floor((v - c) / G + 0.5) * G
        local d = line - v
        if math.abs(d) <= 8 and (not best or math.abs(d) < best) then best, shift, at = math.abs(d), d, line end
      end
    end
    return shift or 0, at
  end
  local sx, ax = near(xs, l, r, W / 2)
  local sy, ay = near(ys, b, t, H / 2)
  local k = UIParent:GetEffectiveScale() / hud:GetEffectiveScale()
  return sx * k, sy * k, ax, ay
end

-- G: the guides while a box is held. Over the stack (a piece): a red line where it would go in. Anywhere else: Blizzard's
-- red lines across the screen where it would snap.
function E.guide(key)
  local box = key == "hud" and E.allGrip or E.movers[key]
  local inside = key ~= "hud" and E.inContainer(E.cursor())
  E.sockLine(inside and key or nil)
  local ax, ay
  if not inside then local _, _, x, y = E.magnet(box, key); ax, ay = x, y end
  E.lines(ax, ay)
end
function E.lines(ax, ay)
  local g = E.guideF
  if not g then
    if not (ax or ay) then return end
    g = CreateFrame("Frame", nil, UIParent)
    g:SetAllPoints(UIParent); g:SetFrameStrata("FULLSCREEN_DIALOG")
    g.v = g:CreateTexture(nil, "OVERLAY"); g.v:SetColorTexture(1, 0.15, 0.1, 0.9)
    g.h = g:CreateTexture(nil, "OVERLAY"); g.h:SetColorTexture(1, 0.15, 0.1, 0.9)
    E.guideF = g
  end
  g.v:ClearAllPoints(); g.h:ClearAllPoints()
  if ax then g.v:SetPoint("BOTTOMLEFT", g, "BOTTOMLEFT", ax - 1, 0); g.v:SetSize(2, UIParent:GetHeight()); g.v:Show() else g.v:Hide() end
  if ay then g.h:SetPoint("BOTTOMLEFT", g, "BOTTOMLEFT", 0, ay - 1); g.h:SetSize(UIParent:GetWidth(), 2); g.h:Show() else g.h:Hide() end
  g:SetShown((ax or ay) and true or false)
end
-- the stack drop's line: between the two pieces it would go between, as they stand now
function E.sockLine(piece)
  local f = E.sockF
  if not piece then if f then f:Hide() end; return end
  if not f then
    f = CreateFrame("Frame", nil, hud)
    f.t = f:CreateTexture(nil, "OVERLAY"); f.t:SetAllPoints(); f.t:SetColorTexture(1, 0.15, 0.1, 1)
    E.sockF = f
  end
  local o = {}
  for _, p in ipairs(E.stack()) do if p ~= piece then o[#o + 1] = p end end
  local i = E.socketAt(piece, E.heldMid(piece))
  local tops, h = E.tops(E.stack())
  local y
  if #o == 0 then y = -16
  elseif i <= 1 then y = tops[o[1]] + 2
  elseif i > #o then y = tops[o[#o]] - h[o[#o]] - 2
  else y = ((tops[o[i - 1]] - h[o[i - 1]]) + tops[o[i]]) / 2 end
  local l, r = E.box()
  local bx, by = hud.layoutOff("bars")
  f:SetFrameLevel(hud:GetFrameLevel() + 47)
  f:ClearAllPoints()
  f:SetPoint("LEFT", hud, "TOP", l - bx, y - by)
  f:SetSize(r - l, 2)
  f:Show()
end
function E.hideGuides()
  E.lines(nil, nil); E.sockLine(nil)
  E.paintTrash(false, false)
  if E.hole then E.hole:Hide() end
  if E.markLine then E.markLine:Hide(); E.markBox:Hide() end
end

-- The HUD's box, over the whole stack. A press and drag moves the HUD; a click selects it. Works locked or not; the
-- lock is for play.
function E.grip()
  if E.allGrip then return E.allGrip end
  local g = CreateFrame("Frame", nil, hud)
  g:SetFrameLevel(hud:GetFrameLevel() + 38)
  g.key = "hud"
  g.label = g:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
  g.label:Hide()
  E.paintBox(g, false)
  -- The HUD drags itself rather than through StartMoving: each frame it moves the HUD's spot and lays the HUD out
  -- again, so pieces standing alone (they belong to the screen) stay put, the bars among them, though the frame is
  -- theirs. Let go: snapped (E.magnet), else on whole units.
  g:EnableMouse(true)
  g:SetScript("OnEnter", function(self) E.hover(self, true) end)
  g:SetScript("OnLeave", function(self) E.hover(self, false) end)
  g:SetScript("OnReceiveDrag", function() E.takeCursor() end)   -- D: a spell from the spellbook
  g:SetScript("OnMouseDown", function(self, btn)
    if btn ~= "LeftButton" or E.takeCursor() then return end
    local x, y = GetCursorPosition()
    local px, py = hud.spot()
    self.from = { x, y, px, py }
    self.moved = nil
    if GameTooltip then GameTooltip:Hide() end
    self:SetScript("OnUpdate", function()
      local cx, cy = GetCursorPosition()
      local s, f = hud:GetEffectiveScale(), self.from
      if not self.moved and (math.abs(cx - f[1]) + math.abs(cy - f[2])) / s <= 4 then return end
      self.moved = true
      E.setSpot(f[3] + (cx - f[1]) / s, f[4] + (cy - f[2]) / s)
      hud.applyLayout()
      E.guide("hud")
    end)
  end)
  g:SetScript("OnMouseUp", function(self)
    if not self.from then return end
    self:SetScript("OnUpdate", nil)
    local moved = self.moved
    self.from, self.moved = nil, nil
    E.hideGuides()
    if not moved then E.select("hud"); return end
    local px, py = hud.spot()
    local dx, dy, ax, ay = E.magnet(self, "hud")
    E.setSpot(ax and math.floor(px + dx + 0.5) or E.snap(px), ay and math.floor(py + dy + 0.5) or E.snap(py))
    hud.applyLayout(); E.drawGrid()
  end)
  E.allGrip = g
  return g
end

-- Draws Edit mode over the HUD for the selection: the HUD's box, a box per part (with something selected, or a part
-- standing alone), the icons in reach.
function E.fit()
  if not E.on then return end
  local M, sel = E.movers, E.sel
  if sel == "cons" then sel = nil end   -- the bag selected: the HUD is its one box
  -- 2.4.6: round the bars that show (any can be hidden); all hidden, the box keeps the power bar's place
  local shown = {}
  for _, b in ipairs({ hpBar, bar, comboBar, manaBar, hud.energyBar }) do if b:IsShown() then shown[#shown + 1] = b end end
  local first, low = shown[1] or bar, shown[#shown] or bar
  M.bars:ClearAllPoints()
  M.bars:SetPoint("TOPLEFT", first, "TOPLEFT", -4, 4); M.bars:SetPoint("BOTTOMRIGHT", low, "BOTTOMRIGHT", 4, -4)
  -- A row's box covers its icons, never the one being pulled (his catch, 2026-10-10: anchored to it, the box stretched
  -- after the cursor, so every drop landed back in the row). Empty, the row keeps a box of its own, one icon wide, where
  -- its icons would be, so icons can be dropped back in (his: "bar has no identity of its own").
  -- BUILD SLOTS: a row's box covers all its slots, empty ones too, so it never changes size while icons are dragged
  local function row(m, list, n, piece)
    m:ClearAllPoints()
    local a, z
    for i = 1, n do
      local s = list[i]
      if s ~= E.dragIcon and not hud.iconFloat(s.def) then a = a or s; z = s end
    end
    if list.count and list.count > 0 and list.rowW then
      m:SetPoint("TOPLEFT", hud, "TOP", list.rowX0 - 6, list.rowY0 + 6)
      m:SetSize(list.rowW + 12, (list.rowSize or ICON) + 22)
    elseif a then
      m:SetPoint("TOPLEFT", a, "TOPLEFT", -6, 6); m:SetPoint("BOTTOMRIGHT", z, "BOTTOMRIGHT", 6, -16)
    else
      local ox, oy = hud.layoutRel(piece)
      local sz = list.rowSize or ICON
      m:SetPoint("TOPLEFT", hud, "TOP", ox - sz / 2 - 6, (list.rowY or -58) + oy + 6)
      m:SetSize(sz + 12, sz + 22)
    end
  end
  row(M.top, slots, #activeSlots, "top")
  row(M.bottom, rowSlots, #activeRow, "bottom")
  M.warn:ClearAllPoints()
  M.warn:SetPoint("BOTTOM", warnText, "BOTTOM", 0, -3); M.warn:SetSize(170, 20)
  -- each part's box: shown with something selected, or while it stands alone; yellow while selected or held
  local held = E.drag and E.drag.piece
  for _, p in ipairs(E.PIECES) do
    local m = M[p[1]]
    if m then
      local k = p[1]
      local on = sel ~= nil or E.pieceFloat(k) ~= nil or held == k or (E.ROWS[k] and E.taking())   -- D: something to drop
      m:SetShown(on)
      if on then
        E.paintBox(m, sel == k or held == k, sel == k and E.ROWS[k])
        E.labelBox(m)
      end
    end
  end
  -- the HUD's box is its own spot, so it stays put when the bars (which carry the frame) change sockets
  local g = E.grip()
  local bx, by = hud.layoutOff("bars")
  local l, r, top, bottom = E.box()
  g:ClearAllPoints()
  g:SetPoint("TOPLEFT", hud, "TOP", l - bx, top - by)
  g:SetPoint("BOTTOMRIGHT", hud, "TOP", r - bx, bottom - by)
  E.paintBox(g, sel == "hud", sel ~= nil)
  E.labelBox(g)
  g:Show()
  -- the icons in reach: every row's once anything is selected (2026-12-18 [B], his: "clicking the action bars shouldnt
  -- be necessary to move their icons. to reset that bar or pull its settings up absolutely"), and any standing alone;
  -- with nothing selected they are under the HUD's one box ("the initial clicking the container is fine")
  for _, list in ipairs({ slots, rowSlots }) do
    for _, s in ipairs(list) do
      E.hookIcon(s)
      s.baseLevel = s.baseLevel or s:GetFrameLevel()
      local live = s.def and (sel ~= nil or hud.iconFloat(s.def)) and true or false
      s:SetFrameLevel(live and hud:GetFrameLevel() + 45 or s.baseLevel)
      s:EnableMouse(live)
    end
  end
  if E.dragIcon then E.dragIcon:SetFrameLevel(hud:GetFrameLevel() + 48) end
  if hud.cons then hud.cons.fit() end
  if hud.tui then hud.tui.fit() end   -- UI Mode (overhaul E, 2026-12-21 [B]): src\totalui.lua
  E.paintHint()
end

---------------------------------------------------------------------------------------------
-- Hidden icons, per form. A hidden icon drops out of its row and the row closes up (G: in
-- Edit mode too; it waits in the Add icons list, under "Taken off").
---------------------------------------------------------------------------------------------
function E.isHidden(def)
  local H = E.mine("hidden")
  local v = H and H[hud.iconKey(def)]
  if v == nil then return def.off or false end   -- 0.3.8: off = starts hidden; its saved false means shown
  return v
end
-- 2026-12-17 [B], his: "yes right click to make it invisible out of edit. make a trash can for the icons if someone
-- just wants it removed from edit (it can be brought back with the add spells window or reset if it was stock)".
-- Two states: hidden (E.isHidden, db.hidden) is taken off, out of Edit too, back from the Add icons list or a Reset
-- (the trash can, E.takeOff); a ghost (db.ghost[form][icon] = true) is only invisible out of Edit: in Edit it stays
-- in its slot, greyed, and a right-click shows it again.
function E.isGhost(def)
  local G = def and E.mine("ghost")
  return G and G[hud.iconKey(def)] and true or false
end
function E.setGhost(key, v)
  local G = E.mine("ghost", true)
  G[key] = v and true or nil
  E.tidy("ghost")
  currentMode = nil; update(); hud.applyLayout()
end
-- 0.3.8: whether the icon of this name starts hidden in the form being edited
function E.offByDefault(name)
  local mode = MODES[hud.layoutForm()]
  if not mode then return false end
  for _, list in ipairs({ mode.slots, mode.long or {} }) do
    for _, d in ipairs(list) do if hud.iconKey(d) == name then return d.off or false end end
  end
  for _, e in ipairs(hud.added(hud.layoutForm())) do   -- 0.3.17: an added icon keeps its start
    if hud.iconKey(e.def) == name then return e.def.off or false end
  end
  return false
end

-- Greyed while hidden: the Test's drawing, then dimmed. (hud.showTest is looked up per call.)
E.showTest = hud.showTest
hud.showTest = function(s, def, i)
  local r = E.showTest(s, def, i)
  if E.on and (E.isHidden(def) or E.isGhost(def) or E.pieceHidden(s.row)) then
    s.icon:SetDesaturated(true); s:SetAlpha(0.35); s.cd:Clear(); glow(s)
  end
  return r
end

for _, s in ipairs(slots) do s.row = "top" end
for _, s in ipairs(rowSlots) do s.row = "bottom" end

function E.toggleHide(name)
  local H = E.mine("hidden", true)
  H[name] = not H[name] or nil
  E.tidy("hidden")
  currentMode = nil; update(); E.fit()
  if E.addFrame and E.addFrame:IsShown() then E.paintAdd() end
end

-- Faint grid lines while editing with Show grid on (G; before, with Snap on), a box every E.gridSize(), out from the
-- screen's centre.
function E.drawGrid()
  local g = E.gridFrame
  if not g then
    g = CreateFrame("Frame", nil, UIParent)
    g:SetAllPoints(UIParent); g:SetFrameStrata("BACKGROUND")
    g.lines = {}
    E.gridFrame = g
  end
  local w, h = UIParent:GetWidth(), UIParent:GetHeight()
  -- fixed to the screen's centre, never the HUD: lines to line up against must not move (his catch, 2026-10-09:
  -- "a grid that moves is just a visual obstruction")
  local cx, cy = w / 2, h / 2
  local G, n = E.gridSize(), 0
  local function line(vertical, at, centre)
    n = n + 1
    local t = g.lines[n] or g:CreateTexture(nil, "BACKGROUND")
    g.lines[n] = t
    t:ClearAllPoints()
    t:SetColorTexture(1, 1, 1, centre and 0.22 or 0.07)
    if vertical then t:SetPoint("BOTTOMLEFT", g, "BOTTOMLEFT", at, 0); t:SetSize(1, h)
    else t:SetPoint("BOTTOMLEFT", g, "BOTTOMLEFT", 0, at); t:SetSize(w, 1) end
    t:Show()
  end
  for k = -math.floor(cx / G), math.floor((w - cx) / G) do line(true, cx + k * G, k == 0) end
  for k = -math.floor(cy / G), math.floor((h - cy) / G) do line(false, cy + k * G, k == 0) end
  for i = n + 1, #g.lines do g.lines[i]:Hide() end
  g:SetShown(E.gridOn())
end

-- G: an icon in reach (any row's once something is selected, or one standing alone: E.fit) is held on a press and
-- dragged; with nothing selected they are under the HUD's box, which takes the press.
function E.hookIcon(s)
  if s.editHooked then return end
  s.editHooked = true
  s:SetScript("OnMouseDown", function(self, btn)
    if not E.on or not self.def then return end
    -- 2026-12-17 [B], his: "right click to make it invisible out of edit": a right-click hides it in play (it stays
    -- here, greyed) or shows it again. The trash can takes one off (E.trash).
    if btn == "RightButton" and not E.held then E.setGhost(hud.iconKey(self.def), not E.isGhost(self.def)); return end
    if btn ~= "LeftButton" or E.takeCursor() then return end
    E.grabIcon(self)
  end)
  s:SetScript("OnMouseUp", function() if E.on then E.release() end end)
  s:SetScript("OnReceiveDrag", function() if E.on then E.takeCursor() end end)   -- D: a spell from the spellbook
end

-- Back to the default, this form only: stock sockets, stock rows, nothing hidden, and no container spot of its own,
-- so it sits where Lock has the HUD (the middle, unless Lock moved it). Reset undoes Edit completely, so once every
-- form is back Lock is usable again (his catch, 2026-10-10: moved the container, hit Reset, and Lock still greyed).
-- The other forms keep theirs (his catch, 2026-10-10: the container "hearing outside calls").
function E.reset()
  E.carryEnd()   -- D: an icon held goes back with the rest
  for _, k in ipairs({ "sockets", "pieceHidden", "hidden", "added", "ghost" }) do
    if db[k] then db[k][hud.layoutForm()] = nil; E.tidy(k) end
  end
  currentMode = nil; update(); hud.applyLayout()
  if E.addFrame and E.addFrame:IsShown() then E.paintAdd() end
end

-- G: the Edit mode window, Blizzard's manager made smaller: one box per spec (2.4.1, his: "1 click edits are very user
-- friendly, a dropdown is two"), Show grid, Snap, a line saying what a press does now, Add icons..., Done. It saves as
-- you go, as before (no Save or Revert all). Done and the X go back to the menu (2.4.1, his: "when i close edit it does
-- not return to the dhud menu"); combat just closes it (E.watch). The rest of the old bar (Show in, Scale, the
-- spacings, Nametags, Copy, Reset) is in the settings window, under the HUD or the part it belongs to.
function E.bar()
  if E.tool then return E.tool end
  local t = CreateFrame("Frame", "DevilHUDEditBar", UIParent)
  t:SetSize(420, 238)   -- 2026-12-22: Snap on its own line, 32 more. 2026-12-17: 190, and room for the trash can under a three-line hint
  t:SetPoint("TOP", UIParent, "TOP", 0, -100)
  t:SetFrameStrata("DIALOG")
  t:EnableMouse(true)
  t.border = CreateFrame("Frame", nil, t, "DialogBorderTranslucentTemplate")
  t.border:SetAllPoints()
  t.title = t:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
  t.title:SetPoint("TOP", 0, -16)
  LOC.fix(t.title, "DevilHUD - Edit mode")
  function E.toMenu()
    E.stop()
    if not (menu and menu:IsShown()) then SlashCmdList.DEVILHUD("") end
  end
  t.CloseButton = CreateFrame("Button", nil, t, "UIPanelCloseButton")
  t.CloseButton:SetPoint("TOPRIGHT", -4, -4)
  t.CloseButton:SetScript("OnClick", function() E.toMenu() end)
  local function box(label, x, y, anchor, onClick)
    local c = CreateFrame("CheckButton", nil, t, "UICheckButtonTemplate")
    c:SetSize(28, 28)
    if anchor then c:SetPoint("LEFT", anchor, "RIGHT", x, 0) else c:SetPoint("TOPLEFT", x, y) end
    c.label = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    c.label:SetPoint("LEFT", c, "RIGHT", 2, 0)
    LOC.fix(c.label, label)
    c:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
    return c
  end
  -- a click loads that spec's HUD to edit; only the one being edited is ticked
  t.forms = {}
  local prev
  for _, f in ipairs(E.FORMS) do
    local c = box(f[2], prev and 18 or 24, -46, prev and prev.label, function() E.show(f[1]) end)
    t.forms[f[1]] = c
    prev = c
  end
  -- in place of the boxes while something every form or spec shares is selected (E.paintHint)
  t.same = t:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  t.same:SetPoint("LEFT", t, "TOPLEFT", 28, -60)
  LOC.fix(t.same, "Same in every form")
  t.same:Hide()
  t.grid = box("Show grid", 24, -78, nil, function(v) db.editGrid = v; E.drawGrid(); t.gridSize:SetEnabled(v) end)
  -- 2026-12-22 [A]: the grid's size beside it, Snap below, as on Blizzard's own window; greyed while the grid is off, as theirs
  do
    local s = CreateFrame("Frame", nil, t, "MinimalSliderWithSteppersTemplate")
    s:SetSize(190, 20); s:SetPoint("LEFT", t.grid.label, "RIGHT", 14, 0)
    local M, lo, hi, step = MinimalSliderWithSteppersMixin, E.GRID_LO, E.GRID_HI, E.GRID_STEP
    local function whole(v) return math.max(lo, math.min(hi, math.floor(v / step + 0.5) * step)) end
    local fm = M and M.Label and CreateMinimalSliderFormatter
      and { [M.Label.Right] = CreateMinimalSliderFormatter(M.Label.Right, function(v) return ("%d"):format(whole(v)) end) }
    s:Init(E.gridSize(), lo, hi, (hi - lo) / step, fm)
    if M and M.Event then
      s:RegisterCallback(M.Event.OnValueChanged, function(_, v)
        v = whole(v)
        if not E.painting and v ~= E.gridSize() then E.setGridSize(v) end
      end, s)
    end
    t.gridSize = s
  end
  t.snap = box("Snap", 24, -110, nil, function(v) db.editSnap = v end)
  -- 2026-12-24 [A]: Set keys... on a line of its own under Snap (src\setups.lua), in the place of "Use my action bar keys".
  -- The window grows 32.
  local kb = hud.setups and 32 or 0
  if kb > 0 then
    t:SetHeight(238 + kb)
    E.tool = t
    hud.setups.editRow(t, -144)
  end
  t.hint = t:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  t.hint:SetPoint("TOPLEFT", 28, -146 - kb)
  t.hint:SetWidth(364)
  t.hint:SetJustifyH("LEFT")
  t.add = CreateFrame("Button", nil, t, "UIPanelButtonTemplate")
  t.add:SetSize(150, 26); t.add:SetPoint("BOTTOMLEFT", 20, 16); LOC.fix(t.add, "Add icons...")
  t.add:SetScript("OnClick", function() E.toggleAdd() end)
  t.done = CreateFrame("Button", nil, t, "UIPanelButtonTemplate")
  t.done:SetSize(150, 26); t.done:SetPoint("BOTTOMRIGHT", -20, 16); LOC.fix(t.done, "Done")
  t.done:SetScript("OnClick", function() E.toMenu() end)
  E.trashCan(t)
  t:SetScript("OnUpdate", function() E.watchCursor() end)   -- D: a spell picked up from the spellbook
  E.tool = t
  return t
end

-- 2026-12-17 [B], his: "make a trash can for the icons if someone just wants it removed from edit (it can be brought
-- back with the add spells window or reset if it was stock)". Between Add icons... and Done: let a held icon go on it
-- and it is taken off (E.takeOff). Drawn from plain shapes, no game art: a handle, a lid, a body with three ribs. Grey;
-- yellow while an icon is held (somewhere to drop it); red with the icon over it.
function E.trashCan(t)
  local tr = CreateFrame("Frame", nil, t)
  tr:SetSize(40, 38); tr:SetPoint("BOTTOM", 0, 12)
  tr.bg = tr:CreateTexture(nil, "BACKGROUND"); tr.bg:SetAllPoints(); tr.bg:SetColorTexture(0.05, 0.05, 0.07, 0.6)
  tr.parts = {}
  local function bit(x, y, w, h)
    local q = tr:CreateTexture(nil, "ARTWORK")
    q:SetPoint("TOPLEFT", tr, "TOPLEFT", x, -y); q:SetSize(w, h)
    tr.parts[#tr.parts + 1] = q
  end
  bit(16, 4, 8, 2); bit(16, 5, 2, 3); bit(22, 5, 2, 3)   -- the handle
  bit(8, 8, 24, 3)                                         -- the lid
  bit(10, 13, 2, 21); bit(28, 13, 2, 21); bit(10, 32, 20, 2)   -- the body
  bit(14, 16, 2, 14); bit(19, 16, 2, 14); bit(24, 16, 2, 14)   -- its ribs
  tr:EnableMouse(true)
  tr:SetScript("OnEnter", function(self)
    if not GameTooltip or E.dragIcon then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(T("Drop an icon here to take it off the HUD."), 1, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  tr:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  E.trash = tr
  E.paintTrash(false, false)
end
function E.paintTrash(held, over)
  local tr = E.trash
  if not tr then return end
  local r, g, b = 0.7, 0.7, 0.74
  if over then r, g, b = 1, 0.25, 0.2 elseif held then r, g, b = 1, 0.82, 0 end
  for _, q in ipairs(tr.parts) do q:SetColorTexture(r, g, b, 1) end
end
-- the cursor over the trash can (a held icon doesn't let the mouse reach it, so by its edges, as E.rowUnder)
function E.overTrash()
  local tr = E.trash
  if not (tr and tr:IsVisible()) then return false end
  local x, y = GetCursorPosition()
  local s = tr:GetEffectiveScale()
  local l, r, b, t = tr:GetLeft(), tr:GetRight(), tr:GetBottom(), tr:GetTop()
  return (l and x / s >= l and x / s <= r and y / s >= b and y / s <= t) and true or false
end

-- what a press does now, for the selection
function E.paintHint()
  local t, s = E.tool, E.sel
  if not t then return end
  -- 2026-12-22 [A], his: "I dont think its a good idea to have such disection to customization where there could be 5 bar
  -- placements for the xp and rep for caster resto bear cat etc.", "less clicks to edit/set up is better", and "yes thats
  -- perfect" to this: a bar or a game frame (one place for all) selected, the form boxes go, so it doesn't read as only this form's
  local shared = s == "cons" or hud.tui and hud.tui.owns(s) and true or false   -- (the consumables: by talents, not form)
  for _, c in pairs(t.forms) do c:SetShown(not shared) end
  t.same:SetShown(shared)
  t.hint:SetText(T(E.carry and E.carry.mode == "click" and "Click a slot to put the held icon there, or anywhere else to place it on its own. The trash can takes it off."
    or s == nil and "Click the HUD to edit it. Drag it to move it."
    or s == "cons" and "Drag an item onto it, or click an icon to replace it or take it out. Drag its title to move it."
    or hud.tui and hud.tui.owns(s) and "Drag it to move it."
    or s == "hud" and "Click a part to edit it. Drag an icon onto a slot, or a part out of the HUD to place it on its own."
    or E.ROWS[s] and "Drag an icon onto a slot, or anywhere else to place it on its own. Right-click hides it outside Edit mode. The trash can takes it off; Add icons... brings it back."
    or "Drag it to move it: onto the HUD to stack it, anywhere else to place it on its own."))
end

-- G: the settings window, Blizzard's (EditModeSystemSettingsDialog): one, retitled for the selection, at a fixed spot
-- on the right (BOTTOMRIGHT -30, 210: Blizzard's own, 250 in, would sit on the HUD on a 1366 wide screen), draggable,
-- its place kept (db.editSetAt). Escape or its X lets the selection go.
function E.settings()
  local d = E.setFrame
  if d then return d end
  d = CreateFrame("Frame", "DevilHUDEditSettings", UIParent)
  d:SetSize(380, 200)
  d:SetFrameStrata("DIALOG")
  d:SetClampedToScreen(true)
  d:EnableMouse(true)
  d:SetMovable(true)
  d:RegisterForDrag("LeftButton")
  d:SetScript("OnDragStart", function(self) self:StartMoving() end)
  d:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local r, b = self:GetRight(), self:GetBottom()
    if r and b then db.editSetAt = { math.floor(r - UIParent:GetRight() + 0.5), math.floor(b + 0.5) } end
    E.placeSettings()
  end)
  d:SetScript("OnHide", function() if E.on and E.sel ~= nil and not E.quiet then E.select(nil) end end)
  d.border = CreateFrame("Frame", nil, d, "DialogBorderTranslucentTemplate")
  d.border:SetAllPoints()
  d.close = CreateFrame("Button", nil, d, "UIPanelCloseButton")
  d.close:SetPoint("TOPRIGHT", -4, -4)
  d.title = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
  d.title:SetPoint("TOP", 0, -16)
  if UISpecialFrames then table.insert(UISpecialFrames, "DevilHUDEditSettings") end
  local function check(label, onClick)
    local c = CreateFrame("CheckButton", nil, d, "UICheckButtonTemplate")
    c:SetSize(28, 28)
    c.label = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    c.label:SetPoint("LEFT", c, "RIGHT", 2, 0)
    if label then LOC.fix(c.label, label) end
    c:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
    return c
  end
  local function button(label, onClick)
    local b = CreateFrame("Button", nil, d, "UIPanelButtonTemplate")
    b:SetSize(300, 26)
    if label then LOC.fix(b, label) end
    b:SetScript("OnClick", onClick)
    return b
  end
  -- a slider row, Blizzard's: its name, MinimalSliderWithSteppersTemplate, the value on its right. A value set from the
  -- saved settings (r.set) never runs the command again (E.painting).
  local function slideRow(label, lo, hi, step, fmt, onChange)
    local r = CreateFrame("Frame", nil, d)
    r:SetSize(340, 32)
    r.label = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.label:SetPoint("LEFT", 0, 0); r.label:SetWidth(126); r.label:SetJustifyH("LEFT")
    LOC.fix(r.label, label)
    local s = CreateFrame("Frame", nil, r, "MinimalSliderWithSteppersTemplate")
    s:SetSize(170, 20)
    s:SetPoint("LEFT", r, "LEFT", 130, 0)
    r.slider, r.lo, r.hi = s, lo, hi
    local M = MinimalSliderWithSteppersMixin
    local fm = M and M.Label and CreateMinimalSliderFormatter
      and { [M.Label.Right] = CreateMinimalSliderFormatter(M.Label.Right, function(v) return fmt:format(math.floor(v / step + 0.5) * step) end) }
    s:Init(lo, lo, hi, math.floor((hi - lo) / step + 0.5), fm)
    function r.change(v)
      v = math.max(lo, math.min(hi, math.floor(v / step + 0.5) * step))
      r.value = v
      if not E.painting then onChange(v) end
    end
    if M and M.Event then s:RegisterCallback(M.Event.OnValueChanged, function(_, v) r.change(v) end, r) end
    function r.set(v)
      E.painting = true
      r.value = v
      s:SetValue(v)
      E.painting = false
    end
    function r.enable(on)
      r.enabled = on and true or false
      s:SetEnabled(r.enabled)
      r.label:SetFontObject(on and "GameFontHighlight" or "GameFontDisable")
    end
    function r.range(a, b)   -- BUILD SLOTS: Slots runs to the selected row's own frames
      if a == lo and b == hi then return end
      lo, hi = a, b
      r.lo, r.hi = a, b
      E.painting = true
      s:Init(a, a, b, math.floor((b - a) / step + 0.5), fm)
      E.painting = false
    end
    return r
  end
  -- the HUD
  d.show = check(nil, function(v) E.setShow(v) end)
  d.scale = slideRow("Scale", 50, 250, 5, "%d%%", function(v) quietly(("scale %.2f"):format(v / 100)) end)
  -- 2026-12-22 [A]: the menu's Opacity (db.opacity), here too: "size scaling, positioning, Opacity, hide/show"
  d.opacity = slideRow("Opacity", 10, 100, 5, "%d%%", function(v) quietly("opacity " .. v) end)
  d.vspace = slideRow("Vertical spacing", 0, 100, 5, "%d%%", function(v) quietly("vertical " .. v) end)
  d.compact = check("Compact", function(v) quietly("compact " .. (v and "on" or "off")) end)
  d.nametags = check("Nametags", function(v) quietly("nametags " .. (v and "on" or "off")) end)
  -- 2.4.0, his: "a font dropdown with 7-10 px variable put it on the same row as the nametags check. it and "nametags"
  -- become gray when nametags is unchecked"
  d.sizeLabel = d:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  LOC.fix(d.sizeLabel, "Size")
  d.nameSize = CreateFrame("DropdownButton", nil, d, "WowStyle1DropdownTemplate")
  d.nameSize:SetWidth(90)
  d.nameSize:SetupMenu(function(_, root)
    for px = 7, 10 do
      root:CreateRadio(px .. " px", function(v) return hud.nameSize() == v end, function(v) quietly("namesize " .. v) end, px)
    end
  end)
  do
    -- 2.4.1: Caster art, the Wildshape trim out of form (the race's, or a form's)
    d.casterLabel = d:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    LOC.fix(d.casterLabel, "Caster art")
    d.casterArt = CreateFrame("DropdownButton", nil, d, "WowStyle1DropdownTemplate")
    d.casterArt:SetWidth(150)
    d.casterArt:SetupMenu(function(_, root)
      for _, c in ipairs({ { "auto", "Auto (race)" }, { "nightelf", "Night Elf" }, { "tauren", "Tauren" },
          { "skyborne", "Skyborne" }, { "balance", "Balance" }, { "resto", "Resto" } }) do
        root:CreateRadio(T(c[2]), function(v) return (db.casterArt or "auto") == v end,
          function(v) db.casterArt = v; wsKey = false; update(); refreshMenu() end, c[1])
      end
    end)
  end
  d.copy = button("Copy to all forms", function() E.copyAll() end)
  -- the bars: one box per bar this form has (2.4.6, his: "make each bar hideable", "switch these buttons to say show
  -- and be checked")
  d.bars, d.barBox = {}, {}
  for _, b in ipairs({ { "health", "Health" }, { "power", "Power" }, { "combo", "Combo" }, { "mana", "Mana" }, { "art", "Art" } }) do
    do   -- 2.4.6: the art too, "make the arts hideable for each form"
      local c = check(b[2], function(v) E.hidePiece(b[1], not v) end)
      c.key = b[1]
      d.bars[#d.bars + 1] = c
      d.barBox[b[1]] = c
    end
  end
  -- a row (2026-11-26 [B]: each row's own icon spacing)
  d.gap = slideRow("Icon spacing", -10, 16, 1, "%d", function(v) if E.ROWS[E.sel] then quietly("gap " .. E.sel .. " " .. v) end end)
  -- BUILD SLOTS (2026-12-17 [B]): the row's number of slots, Blizzard's "# of Icons" (its range set per row)
  d.slots = slideRow("Slots", 1, MAXSLOTS, 1, "%d", function(v) if E.ROWS[E.sel] then E.setSlots(E.sel, v) end end)
  d.add = button("Add icons...", function() E.toggleAdd() end)
  -- 2.5.7 (2026-12-09 [B]), his: "a "Keybinds" button that directs you to the dhud keybinds page". G: in a row's
  -- settings. A click closes Edit (the game's Settings panel draws under these windows, and the keys show on the icons
  -- only outside Edit) and opens Options > Keybindings at the keys' own section (hud.openKeys). Greyed out, with a
  -- note, until Action bar mode is on (hud.barModeOn).
  d.keys = button("Keybinds...", function()
    E.stop()
    if not hud.openKeys() then say(T("Set keys in %s."):format(hud.keysPath())) end   -- a client without the page call
  end)
  d.keys:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText(T("Opens %s, where you give each icon a key."):format(hud.keysPath()), 1, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  d.keys:SetScript("OnLeave", function() GameTooltip:Hide() end)
  d.keysNote = d:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  LOC.fix(d.keysNote, "Keybinds: turn on Action bar mode first.")
  d.reset = button(nil, function()
    if E.sel == "hud" then E.reset() elseif E.sel then E.resetPiece(E.sel) end
  end)
  if hud.cons then hud.cons.settings(d, slideRow, button) end
  if hud.tui then hud.tui.settings(d, slideRow, button, check) end   -- UI Mode (overhaul E, 2026-12-21 [B]): src\totalui.lua
  E.setFrame = d
  return d
end
function E.placeSettings()
  local d, at = E.setFrame, db.editSetAt
  if not d then return end
  d:ClearAllPoints()
  d:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", at and at[1] or -30, at and at[2] or 210)
end

-- the Show box: the HUD in this spec (the old bar's "Show in <spec>"), or a part
function E.setShow(v)
  local s = E.sel
  if s == "cons" then hud.cons.show(v); return end
  if hud.tui and hud.tui.owns(s) then hud.tui.show(s, v); return end   -- UI Mode (overhaul E, 2026-12-21 [B]): src\totalui.lua
  if s == "hud" then
    db.formShown = db.formShown or {}
    db.formShown[E.form] = v and true or false
    currentMode = nil; update()
  elseif s then
    E.hidePiece(s, not v)
  end
end

-- The settings window for the selection, its rows top to bottom, each following the saved settings.
function E.paintSettings()
  if hud.setups then hud.setups.paintRow() end   -- the Edit window's Set keys... line (refreshLook and E.show come through here)
  local s = E.sel
  if not E.on or s == nil then
    if E.setFrame and E.setFrame:IsShown() then E.quiet = true; E.setFrame:Hide(); E.quiet = false end
    return
  end
  local d = E.settings()
  for _, c in pairs({ d.show, d.scale, d.opacity, d.vspace, d.compact, d.nametags, d.sizeLabel, d.nameSize, d.casterLabel,
      d.casterArt, d.copy, d.gap, d.slots, d.add, d.keys, d.keysNote, d.reset }) do c:Hide() end
  for _, c in ipairs(d.bars) do c:Hide() end
  for _, c in ipairs(d.cons or {}) do c:Hide() end
  for _, c in ipairs(d.tu or {}) do c:Hide() end   -- UI Mode (overhaul E, 2026-12-21 [B]): src\totalui.lua
  local y = -48
  local function put(c, h, x)
    c:ClearAllPoints(); c:SetPoint("TOPLEFT", d, "TOPLEFT", x or 20, y); c:Show()
    y = y - h
  end
  local function putMid(c, h)
    c:ClearAllPoints(); c:SetPoint("TOP", d, "TOP", 0, y); c:Show()
    y = y - h
  end
  local formName = ""
  for _, f in ipairs(E.FORMS) do if f[1] == E.form then formName = T(f[2]) end end
  local cp = hud.compactOn()
  d.title:SetText(E.nameOf(s))
  if s == "hud" then
    d.show.label:SetText(T("Show in %s"):format(formName))
    d.show:SetChecked(not (db.formShown and db.formShown[E.form] == false))
    put(d.show, 34)
    put(d.scale, 34, 24); d.scale.set(math.floor((db.scale or 1) * 100 + 0.5))
    put(d.opacity, 34, 24); d.opacity.set(math.floor((db.opacity or 1) * 100 + 0.5))
    -- 2026-12-01: while Compact is on, its spacing and no names stand; these wait, greyed and unchanged
    put(d.vspace, 34, 24); d.vspace.set(math.floor(hud.squeezeK() * 100 + 0.5)); d.vspace.enable(not cp)
    put(d.compact, 32)
    d.compact:SetChecked(cp)
    d.compact:SetEnabled(not theme.wildshape)   -- 2026-12-02: not offered in Wildshape
    d.compact.label:SetFontObject(theme.wildshape and "GameFontDisable" or "GameFontHighlight")
    put(d.nametags, 34)
    local on = db.nametags ~= false and not cp
    d.nametags:SetChecked(on); d.nametags:SetEnabled(not cp)
    d.nametags.label:SetFontObject(on and "GameFontHighlight" or "GameFontDisable")
    d.sizeLabel:ClearAllPoints(); d.sizeLabel:SetPoint("LEFT", d.nametags.label, "RIGHT", 28, 0); d.sizeLabel:Show()
    d.sizeLabel:SetFontObject(on and "GameFontHighlight" or "GameFontDisable")
    d.nameSize:ClearAllPoints(); d.nameSize:SetPoint("LEFT", d.sizeLabel, "RIGHT", 8, 0); d.nameSize:Show()
    if d.nameSize.GenerateMenu then d.nameSize:GenerateMenu() end
    d.nameSize:SetEnabled(on)
    if d.casterArt then   -- Class HUD 0.1.0 (DevilHUD): Caster art, live in the Wildshape theme only
      local ws = db.theme == "wildshape"
      put(d.casterLabel, 34, 24)
      d.casterArt:ClearAllPoints(); d.casterArt:SetPoint("LEFT", d.casterLabel, "RIGHT", 8, 0); d.casterArt:Show()
      if d.casterArt.GenerateMenu then d.casterArt:GenerateMenu() end
      d.casterArt:SetEnabled(ws)
      d.casterLabel:SetFontObject(ws and "GameFontHighlight" or "GameFontDisable")
    end
    y = y - 10
    putMid(d.copy, 32)
    d.reset:SetText(T("Reset %s to default"):format(formName))
  else
    if not (hud.tui and hud.tui.noShow and hud.tui.noShow(s)) then   -- UI Mode: a game frame with no Hide box has no Show box (2026-12-21 [B])
      d.show.label:SetText(T("Show"))
      d.show:SetChecked(not E.pieceHidden(s))
      put(d.show, 34)
    end
    if s == "cons" then
      hud.cons.paintSettings(d, put, putMid)
    elseif hud.tui and hud.tui.owns(s) then   -- UI Mode (overhaul E, 2026-12-21 [B]): src\totalui.lua
      hud.tui.paintSettings(d, put, putMid)
    elseif s == "bars" then
      -- which this form has: combo in cat; a mana bar under the form's own in cat and bear; art in Wildshape
      local f = hud.layoutForm()
      local mode = MODES[f]
      local has = { health = true, power = true, combo = mode and mode.combo, mana = f == "cat" or f == "bear",
                    art = db.theme == "wildshape" }
      for _, c in ipairs(d.bars) do
        if has[c.key] then
          -- the form's own bar by its name (his: "cat should have energy. bear has rage. the other forms are just mana and
          -- health"); the key stays "power", so saved layouts and share codes are unchanged
          c.label:SetText(c.key == "power" and T(({ cat = "Energy", bear = "Rage" })[f] or "Mana") or c.label:GetText())
          c:SetChecked(not E.pieceHidden(c.key))
          put(c, 30, 44)
        end
      end
    elseif E.ROWS[s] then
      put(d.gap, 34, 24); d.gap.set(hud.rowGap(s)); d.gap.enable(not cp)   -- 2026-12-06: Compact holds the theme's
      put(d.slots, 34, 24); d.slots.range(1, hud.cap(s)); d.slots.set(E.count and E.count[s] or 1)
      y = y - 6
      putMid(d.add, 32)
      if hud.openKeys then   -- Action bar mode's keys (2.5.7)
        putMid(d.keys, 26)
        local ab = hud.barModeOn and hud.barModeOn()
        d.keys:SetEnabled(ab and true or false)
        if not ab then putMid(d.keysNote, 18) end
        y = y - 6
      end
    end
    d.reset:SetText(hud.tui and hud.tui.owns(s) and hud.tui.resetLabel or T("Reset to default"))
  end
  y = y - 4
  putMid(d.reset, 32)
  d:SetHeight(-y + 14)
  E.placeSettings()
  d:Show()
end

-- Edit a spec: update() treats it as the current one and keeps the Test lighting on.
function E.show(form)
  E.carryDrop()   -- D: an icon held is taken off before another spec is drawn
  E.form = form
  currentMode = nil; update()
  local t = E.bar()
  for k, c in pairs(t.forms) do c:SetChecked(k == form) end
  -- 0.1.0, his: "the done button is getting pushed off the screen slightly due to the check box "show in
  -- assassination"". G: the window is as wide as its row of spec boxes (Hunter HUD's "Beast Mastery"), never under 420.
  local w = 24 - 18
  for _, f in ipairs(E.FORMS) do w = w + 18 + 30 + (plain(t.forms[f[1]].label:GetStringWidth()) or 60) end
  w = math.max(420, math.ceil(w + 30))
  t:SetWidth(w)
  t.hint:SetWidth(w - 56)
  t.grid:SetChecked(E.gridOn())
  E.painting = true; t.gridSize:SetValue(E.gridSize()); E.painting = false
  t.gridSize:SetEnabled(E.gridOn())
  t.snap:SetChecked(E.snapOn())
  E.fit()
  E.drawGrid()
  E.paintSettings()
  if E.addFrame and E.addFrame:IsShown() then E.paintAdd() end
end

-- the settings window follows the saved settings (also after a command or Reset all)
function E.refreshLook() E.paintSettings() end

-- G: a part's Reset to default, this spec only: back in the stack and shown; a row's icons as the spec has them (its
-- own order, none standing alone, its own icons shown again, the icons added to it taken off); the bars all shown.
function E.resetPiece(piece)
  if piece == "cons" then hud.cons.reset(); return end
  if hud.tui and hud.tui.owns(piece) then hud.tui.reset(piece); return end   -- UI Mode (overhaul E, 2026-12-21 [B]): src\totalui.lua
  local S, f = E.mine("sockets"), hud.layoutForm()
  local mode = MODES[f]
  if S and S.pfloat then S.pfloat[piece] = nil; if not next(S.pfloat) then S.pfloat = nil end end
  if E.ROWS[piece] then
    local keys = {}
    for _, k in pairs(S and S[piece] or {}) do if k then keys[k] = true end end
    for _, k in ipairs(E.rowKeys(piece)) do keys[k] = true end
    local stock, own = piece == "top" and mode.slots or (mode.long or {}), {}
    for _, d in ipairs(stock) do keys[hud.iconKey(d)] = true; own[hud.iconKey(d)] = true end
    if piece == "bottom" then for _, d in ipairs(BUFFROW) do keys[hud.iconKey(d)] = true; own[hud.iconKey(d)] = true end end
    if S then
      S[piece] = nil
      -- BUILD SLOTS: its number of slots back to the default, and its own icons back from the other rows (their slots
      -- there left empty)
      if S.slots then S.slots[piece] = nil; if not next(S.slots) then S.slots = nil end end
      for _, r in ipairs(E.ROW3) do
        for p, k in pairs(r ~= piece and S[r] or {}) do if k and own[k] then S[r][p] = false end end
      end
      if S.float then for k in pairs(keys) do S.float[k] = nil end; if not next(S.float) then S.float = nil end end
    end
    local H = E.mine("hidden")
    if H then for k in pairs(keys) do H[k] = nil end; E.tidy("hidden") end
    local G = E.mine("ghost")   -- 2026-12-17: hidden out of Edit, shown again
    if G then for k in pairs(keys) do G[k] = nil end; E.tidy("ghost") end
    local A, cat = E.mine("added"), E.catalogue()
    if A then
      for k in pairs(A) do local e = cat.byKey[k]; if e and e.row == piece then A[k] = nil end end
      E.tidy("added")
    end
  end
  if S then E.tidy("sockets") end
  local P = E.mine("pieceHidden")
  if P then
    P[piece] = nil
    if piece == "bars" then for _, k in ipairs({ "health", "power", "combo", "mana", "art" }) do P[k] = nil end end
    E.tidy("pieceHidden")
  end
  currentMode = nil; update(); hud.applyLayout()
  E.paintSettings()
  if E.addFrame and E.addFrame:IsShown() then E.paintAdd() end
end

-- Copy the edited form's layout to every form (was the menu's "Copy this form's layout to all").
function E.copyAll()
  local f = E.form or hud.modeKey or "level"
  local function copy(v)
    if type(v) ~= "table" then return v end
    local c = {}
    for k, x in pairs(v) do c[k] = copy(x) end
    return c
  end
  for _, k in ipairs({ "sockets", "pieceHidden", "hidden", "added", "ghost" }) do
    local mine = db[k] and db[k][f]
    db[k] = nil
    if mine then
      db[k] = {}
      for _, g in ipairs(E.FORMS) do db[k][g[1]] = copy(mine) end
    end
  end
  currentMode = nil; update()
  if E.on then E.show(f) end
end

-- 2.4.7: the other forms' icons, in a box beside the edit bar ("Add from other forms"). One click ticks an icon and the
-- form being edited shows it; untick and it goes. Grouped under the form each comes from, in two columns. A spell
-- this character hasn't learned is greyed: ticked, it shows once learned, as the form's own icons do.
E.ADD_NAMES = { Tea = "Thistle Tea", Rage = "Rage Potion", Mana = "Mana Potion" }
function E.addLearned(d)
  if d.kind == "item" or d.user or next(known) == nil then return true end   -- F: an item or a macro of yours
  if d.kind == "stacks" then return (hud.talents and (hud.talents[d.name] or 0) > 0) or (db and db.eclipseSeen) or false end
  if d.kind == "castproc" then return (hud.talents and (hud.talents[d.name] or 0) > 0) or false end
  if d.ccIcon then return known["Omen of Clarity"] or (db and db.omenSeen) or false end
  if known[hud.addKey(d)] or known[d.name] then return true end
  for _, a in ipairs(d.alt or {}) do if known[a] then return true end end
  return false
end
function E.addPanel()
  local p = E.addFrame
  if p then return p end
  local t = E.bar()
  p = CreateFrame("Frame", "DevilHUDAddIcons", t, "BasicFrameTemplateWithInset")
  p:SetPoint("TOPLEFT", t, "TOPRIGHT", 4, 0)
  p:SetClampedToScreen(true)
  p.title = p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  p.title:SetPoint("TOP", 0, -5)
  if type(p.CloseButton) == "table" then p.CloseButton:SetScript("OnClick", function() p:Hide() end) end
  p.note = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.note:SetPoint("BOTTOMLEFT", 14, 10)
  p.note:SetText(T("Grey: not learned yet. It shows once learned."))
  -- D (2026-12-18 [B]): how to put one on, above the note
  p.how = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.how:SetPoint("BOTTOMLEFT", 14, 24)
  p.how:SetWidth(336); p.how:SetJustifyH("LEFT")
  LOC.fix(p.how, "Drag one onto a slot, or tick it. A spell, an item or a macro can be dragged onto a slot too.")
  p.heads, p.boxes, p.customDelBtns = {}, {}, {}

  -- DevilHUD custom: creator bar for any spell/buff/debuff/HoT/Item ID
  p.custKindIdx = 1
  p.custRow = "top"

  local cBox = CreateFrame("EditBox", nil, p, "InputBoxTemplate")
  cBox:SetSize(166, 20)
  cBox:SetPoint("BOTTOMLEFT", 16, 48)
  cBox:SetAutoFocus(false)
  cBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  p.custInput = cBox

  local kBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
  kBtn:SetSize(56, 22)
  kBtn:SetPoint("LEFT", cBox, "RIGHT", 4, 0)
  kBtn:SetText(CUSTOM_KINDS[1].label)
  kBtn:SetScript("OnClick", function(self)
    p.custKindIdx = (p.custKindIdx % #CUSTOM_KINDS) + 1
    self:SetText(CUSTOM_KINDS[p.custKindIdx].label)
  end)
  p.custKindBtn = kBtn

  local rBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
  rBtn:SetSize(44, 22)
  rBtn:SetPoint("LEFT", kBtn, "RIGHT", 2, 0)
  rBtn:SetText("Top")
  rBtn:SetScript("OnClick", function(self)
    p.custRow = (p.custRow == "top") and "bottom" or "top"
    self:SetText(p.custRow == "top" and "Top" or "Bot")
  end)
  p.custRowBtn = rBtn

  local aBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
  aBtn:SetSize(56, 22)
  aBtn:SetPoint("LEFT", rBtn, "RIGHT", 2, 0)
  aBtn:SetText("+ Add")
  aBtn:SetScript("OnClick", function()
    local kind = CUSTOM_KINDS[p.custKindIdx].id
    if E.addCustomSkill(cBox:GetText(), kind, p.custRow) then
      cBox:SetText(""); cBox:ClearFocus()
    end
  end)
  p.custAddBtn = aBtn

  local cLbl = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  cLbl:SetPoint("BOTTOMLEFT", 14, 72)
  cLbl:SetText(T("Add custom spell / buff / Item ID:"))
  p.custLabel = cLbl

  p:Hide()
  E.addFrame = p
  return p
end
function E.toggleAdd()
  local p = E.addPanel()
  if p:IsShown() then p:Hide() else p:Show(); E.paintAdd() end
end
-- The list for the form being edited. Each form's group stays whole; the biggest groups are placed first, each into
-- the shorter column, then each column reads in the usual form order.
function E.paintAdd()
  local p = E.addPanel()
  local f, C = hud.layoutForm(), E.catalogue()
  local names = {}
  for _, g in ipairs(E.FORMS) do names[g[1]] = T(g[2]) end
  p.title:SetText(T("Add to %s"):format(names[f] or ""))
  local groups = {}
  for i, h in ipairs(E.ADD_FROM) do
    local items = {}
    for _, e in ipairs(C.list) do if e.home == h and not C.native[f][e.key] then items[#items + 1] = e end end
    if #items > 0 then groups[#groups + 1] = { home = h, items = items, at = i } end
  end
  local racial = {}   -- 2.5.0: this race's racials, last
  for _, e in ipairs(C.list) do if e.home == "racial" and E.racialListed(e.def) then racial[#racial + 1] = e end end
  if #racial > 0 then groups[#groups + 1] = { home = "racial", items = racial, at = #E.ADD_FROM + 1 } end
  names.racial = T("Racials")
  -- G (2026-12-16 [B], Class HUD; DevilHUD 2026-12-17): this form's own icons taken off the HUD (hidden), first: tick
  -- one to bring it back. A hidden icon has left its row in Edit mode too, so this is where it is found again.
  local off, seen, mode = {}, {}, MODES[f]
  for _, l in ipairs({ mode.slots, mode.long or {}, BUFFROW }) do
    for _, d in ipairs(l) do
      local k = hud.iconKey(d)
      if k and not seen[k] and not d.legacy and usable(d) and E.isHidden(d) then
        seen[k] = true
        off[#off + 1] = { key = k, def = d, own = true }
      end
    end
  end
  if #off > 0 then groups[#groups + 1] = { home = "off", items = off, at = 0 } end
  names.off = T("Taken off")
  local bySize = {}
  for i, g in ipairs(groups) do bySize[i] = g end
  table.sort(bySize, function(a, b) if #a.items ~= #b.items then return #a.items > #b.items end return a.at < b.at end)
  local cols, n = { {}, {} }, { 0, 0 }
  for _, g in ipairs(bySize) do
    local c = n[1] <= n[2] and 1 or 2
    cols[c][#cols[c] + 1] = g
    n[c] = n[c] + 1 + #g.items
  end
  local LINE, COLW, TOP = 20, 170, -30
  local nh, nb = 0, 0
  -- what the two rows hold now: a ticked icon left out of them is red, and once both rows are full the unticked
  -- ones wait
  local placed, lost = {}, false
  for _, d in ipairs(activeSlots) do placed[d] = true end
  for _, d in ipairs(activeRow) do placed[d] = true end
  -- BUILD SLOTS: full = no row has an empty slot left (a row's Slots setting is its limit; without one, its frames)
  local R = E.room or {}
  local full = not (R.top or R.bottom)
  -- D (2026-12-18 [B]): a box per entry; each can also be dragged onto a slot (E.carryStart), by its picture and name
  -- (the tick box itself greys out once every row is full, and a drag onto an icon still works then: Blizzard's swap)
  local function box(e, x, line)
    nb = nb + 1
    local b = p.boxes[nb]
    if not b then
      b = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
      b:SetSize(20, 20)
      b.pic = b:CreateTexture(nil, "ARTWORK")
      b.pic:SetSize(16, 16); b.pic:SetPoint("LEFT", b, "RIGHT", 1, 0)
      b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      b.label:SetPoint("LEFT", b.pic, "RIGHT", 4, 0)
      b:SetScript("OnClick", function(self)
        if self.own then E.setHidden(self.key, not self:GetChecked()) else E.setAdded(self.key, self:GetChecked()) end
      end)
      b.grab = CreateFrame("Frame", nil, b)
      b.grab:SetPoint("TOPLEFT", b.pic, "TOPLEFT", -1, 2)
      b.grab:SetSize(COLW - 26, 20)
      b.grab:EnableMouse(true)
      b.grab:RegisterForDrag("LeftButton")
      b.grab:SetScript("OnDragStart", function(self) local o = self:GetParent(); if o.entry then E.carryStart(o.entry, "drag") end end)
      b.grab:SetScript("OnDragStop", function() if E.carry and E.carry.mode == "drag" then E.putDown() end end)
      p.boxes[nb] = b
    end
    local d = e.def
    b.key, b.own, b.entry = e.key, e.own, e
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, TOP - line * LINE)
    local tex
    if d.kind == "item" then pcall(function() tex = C_Item.GetItemIconByID(d.ids[1]) end) else tex = hud.defTexture(d) end
    b.pic:SetTexture(tex or 134400)
    if d.user then b.label:SetText(hud.userName(d) or d.key)   -- F step 2: an item's or macro's whole name
    else b.label:SetText(E.ADD_NAMES[d.short] and LOC.word(E.ADD_NAMES[d.short]) or d.name and LOC.spell(d.name) or d.short) end
    local on = (e.own and not E.isHidden(d)) or (not e.own and E.isAdded(e.key))
    b.label:SetFontObject((E.addLearned(d) and (on or not full)) and "GameFontHighlightSmall" or "GameFontDisableSmall")
    b.noRoom = on and not placed[d] and usable(d) or false
    if b.noRoom then b.label:SetTextColor(1, 0.3, 0.25); lost = true end
    b:SetChecked(on)
    b:SetEnabled(on or not full)
    b:Show()
  end
  local function head(text, x, line)
    nh = nh + 1
    local hd = p.heads[nh] or p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    p.heads[nh] = hd
    hd:ClearAllPoints(); hd:SetPoint("TOPLEFT", x + 2, TOP - line * LINE - 4)
    hd:SetText(text)
    hd:Show()
  end
  for c = 1, 2 do
    table.sort(cols[c], function(a, b) return a.at < b.at end)
    local x, line = 14 + (c - 1) * COLW, 0
    for _, g in ipairs(cols[c]) do
      head(names[g.home] or g.home, x, line)
      line = line + 1
      for _, e in ipairs(g.items) do box(e, x, line); line = line + 1 end
    end
  end
  -- D (DevilHUD 2.5.0): the other spells this character knows, below both columns, read down the left column and on
  -- down the right. A General one (Attack, a profession) only once added, by a drop from the spellbook.
  local rows = math.max(n[1], n[2])
  local ex = {}
  for _, e in ipairs(E.extraList) do if not e.general or E.isAdded(e.key) then ex[#ex + 1] = e end end
  if #ex > 0 then
    head(T("Other spells"), 14, rows)
    local half = math.ceil(#ex / 2)
    for i, e in ipairs(ex) do
      if i <= half then box(e, 14, rows + i) else box(e, 14 + COLW, rows + i - half) end
    end
    rows = rows + 1 + half
  end
  -- F step 2: the items and macros put in this spec's slots, under the other spells: untick one to take it off
  local us = {}
  for _, e in ipairs(hud.added(f)) do if e.home == "user" then us[#us + 1] = e end end
  if #us > 0 then
    head(T("Items and macros"), 14, rows)
    local half = math.ceil(#us / 2)
    for i, e in ipairs(us) do
      if i <= half then box(e, 14, rows + i) else box(e, 14 + COLW, rows + i - half) end
    end
    rows = rows + 1 + half
  end
  -- DevilHUD custom: player-added custom skills (with X remove button)
  if #E.customList == 0 and db and db.customSkills and #db.customSkills > 0 then E.rebuildCustom() end
  local cl = E.customList
  local nd = 0
  if #cl > 0 then
    head(T("Custom skills"), 14, rows)
    local half = math.ceil(#cl / 2)
    for i, e in ipairs(cl) do
      local bx = (i <= half) and 14 or (14 + COLW)
      local bl = (i <= half) and (rows + i) or (rows + i - half)
      box(e, bx, bl)
      nd = nd + 1
      local del = p.customDelBtns[nd]
      if not del then
        del = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
        del:SetSize(18, 18)
        del:SetText("X")
        del:SetScript("OnClick", function(self) if self.key then E.removeCustomSkill(self.key) end end)
        p.customDelBtns[nd] = del
      end
      del.key = e.key
      del:ClearAllPoints(); del:SetPoint("TOPLEFT", bx + COLW - 26, TOP - bl * LINE - 1)
      del:Show()
    end
    rows = rows + 1 + half
  end
  for i = nd + 1, #p.customDelBtns do p.customDelBtns[i]:Hide() end
  for i = nh + 1, #p.heads do p.heads[i]:Hide() end
  for i = nb + 1, #p.boxes do p.boxes[i]:Hide() end
  p.note:SetText(T(lost and "Red: no room in the rows. Untick one to make room."
    or full and "Both rows are full. Untick one to add another."
    or "Grey: not learned yet. It shows once learned."))
  p:SetSize(14 + 2 * COLW + 10, -TOP + rows * LINE + 98)   -- DevilHUD custom: + custom creator bar
end

function E.start()
  if InCombatLockdown and InCombatLockdown() then say(T("not in combat.")); return end
  if not db.editG then   -- G: the old Snap box was the grid and snapping in one; ticked, it meant the grid
    if db.editSnap == true then db.editGrid = true end
    db.editSnap, db.editG = nil, true
  end
  E.movers = E.movers or {}
  for _, p in ipairs(E.PIECES) do E.movers[p[1]] = E.movers[p[1]] or moverFor(p[1]) end
  E.on = true
  E.sel = nil   -- G: it opens with nothing selected, the HUD one box
  -- edit mode owns moving: the legacy /devilhud unlock drag is off while it is open (his rule: keep lock and
  -- unlock for legacy users, edit mode takes priority); Done puts the lock back as it was
  bg:Hide(); hud:EnableMouse(false)
  testUntil = GetTime() + 3600
  if menu then menu:Hide() end
  E.bar():Show()
  E.keysState()
  -- 2026-12-17 [B]: Action bar mode's secure buttons stop taking the mouse at once (B.sync: "mouse" is off while
  -- editing), not on its next tick, so a click or a right-click on an icon in Edit mode never casts
  if hud.bar then hud.bar.sync() end
  if hud.cons then hud.cons.edit(true) end
  if hud.tui then hud.tui.edit(true) end   -- UI Mode (overhaul E, 2026-12-21 [B]): src\totalui.lua
  E.show(currentModeKey())   -- the live form, never the last one drawn
end

-- 2.5.7: the Keybinds button is live only with Action bar mode on (turning it on or off reloads the UI)
-- G (2026-12-17): it sits in a row's settings, which read hud.barModeOn each time they are drawn
function E.keysState()
  if E.setFrame and E.setFrame:IsShown() and E.ROWS[E.sel] then E.paintSettings() end
end

function E.stop()
  E.carryDrop()   -- D: an icon held is taken off
  E.cursorSpell = nil
  E.on = false
  testUntil = 0
  for _, list in ipairs({ slots, rowSlots }) do
    for _, s in ipairs(list) do
      s:EnableMouse(false); s:SetScript("OnUpdate", nil)
      if s.baseLevel then s:SetFrameLevel(s.baseLevel) end
    end
  end
  for _, m in pairs(E.movers or {}) do m:Hide(); m:SetScript("OnUpdate", nil) end
  if E.allGrip and E.allGrip.from then   -- closed mid-drag (combat): keep the spot
    E.allGrip:SetScript("OnUpdate", nil); E.allGrip.from, E.allGrip.moved = nil, nil
    local px, py = hud.spot()
    E.setSpot(E.snap(px), E.snap(py))
  end
  E.held, E.drag, E.dragIcon, E.sel = nil, nil, nil, nil
  E.hideGuides()
  if GameTooltip then GameTooltip:Hide() end
  if E.allGrip then E.allGrip:Hide() end
  if E.tool then E.tool:Hide() end
  if E.setFrame then E.setFrame:Hide() end   -- (E.on is off, so its OnHide selects nothing)
  if E.addFrame then E.addFrame:Hide() end
  if E.gridFrame then E.gridFrame:Hide() end
  if hud.cons then hud.cons.edit(false) end
  if hud.tui then hud.tui.edit(false) end   -- UI Mode (overhaul E, 2026-12-21 [B]): src\totalui.lua
  if hud.hasEditLayout() then db.locked = true end   -- Unlock is out while an Edit layout is in use
  setLocked(db.locked)
  currentMode = nil; update()
end

-- Combat closes every window that is not for combat (his rule, 2026-10-10: "enter combat should always close any
-- addon thats not combat related"): edit mode (never left half-open), the menu, the share window, the Reset all popup.
E.watch = CreateFrame("Frame")
E.watch:RegisterEvent("PLAYER_REGEN_DISABLED")
E.watch:SetScript("OnEvent", function()
  if E.on then E.stop() end
  if menu and menu:IsShown() then menu:Hide() end
  if hud.share and hud.share.frame and hud.share.frame:IsShown() then hud.share.frame:Hide() end
  if StaticPopup_Hide then StaticPopup_Hide("DEVILHUD_RESET_ALL") end
end)

-- read-outs for the dry-run tests (dev\proto_menu\edit_test.py)
function E.dbgTop() local t = {} for i = 1, #activeSlots do t[i] = activeSlots[i] end return t end
function E.dbgBottom() local t = {} for i = 1, #activeRow do t[i] = activeRow[i] end return t end
function E.dbgSlot(row, i) return (row == "top" and slots or rowSlots)[i] end
function E.rowW(row) return (row == "top" and slots or rowSlots).compactW end   -- 2026-12-02: a row's width
function E.dbgWarnAlpha() return warnText:GetAlpha() end
function E.dbgArt() return wsFormArt() end

-- 2.4.0 (2026-10-08 [A]): layout share codes. His ask: "an export/import code system for people to share
-- their layouts". A code carries exactly what edit mode edits, nothing else (his rule, 2026-10-09: "every
-- variable you can edit in dhud edit"): the HUD's spot (Move all) and, per form, the bars' socket order, the
-- icons' order in each row, hidden bars and hidden icons (2.4.1 sockets; a 2.4.0 code's row offsets and freehand
-- spots are skipped, the rest of it still applies). The look (theme, caster art, animation, scale, spacing),
-- Show in, the warnings and the healer/balance detection stay the player's own.
-- Format: "DHUD1:" .. "k=v;k=v;..." .. "." .. checksum - plain short text (no base64, so the whole code stays
-- small enough to show at once: his "for me i like to see the whole import string"). Import reads only the
-- keys below, clamps every number, and applies nothing unless the whole code is good.
-- Everything hangs on hud (the main chunk's Lua 5.1 local budget).
hud.share = {}
local S = hud.share
S.PREFIX = "DHUD1:"
S.FORMS = { "level", "healer", "cat", "bear", "balance" }
S.PIECES = { "bars", "top", "bottom", "warn" }

function S.sum(s)
  local h = 0
  for i = 1, #s do h = (h * 31 + s:byte(i)) % 65521 end
  return ("%04x"):format(h)
end

-- Keys: t theme, a caster art, n animate, s scale, g spacing, v the five forms shown (1/0 in S.FORMS order);
-- then per form, its letter (l h c b m) and: q = the bars' sockets, top to bottom (four piece letters);
-- k = the top row's icons in order; j = the bottom row's; h = hidden pieces (piece letters); x = hidden icons;
-- e = unsocketed pieces (piece letter, x, y); y = unsocketed icons (icon, x, y); numbers two characters (S.n2);
-- a = icons added from other forms (2.4.7; an older version skips the key, as it skips any it doesn't know).
-- r = racials unticked (2.5.0: they are on unless unticked, so a code names only the ones turned off; another
-- race's code leaves this race's on, and an older version skips the key).
-- An icon is two characters, a hash of its name, so a code means the same icons whatever spells a later
-- version adds.
S.T = { wildshape = "w", radiant = "r", plain = "p", smooth = "s" }
S.A = { auto = "a", nightelf = "n", tauren = "t", skyborne = "k", resto = "r", balance = "b" }
S.F = { level = "l", healer = "h", cat = "c", bear = "b", balance = "m" }
S.P = { bars = "b", top = "t", bottom = "o", warn = "w", combo = "c", health = "l", power = "p", mana = "m", art = "a" }
S.CH = "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
function S.back(map, short) for long, s in pairs(map) do if s == short then return long end end end

-- 2.5.0: a racial is hashed as "Racial " .. its name, as in Class HUD, so no racial can take a druid icon's hash
-- (under their own names two did among the classes) and a code means the same icon in every HUD.
S.RACIAL = {}
for _, r in ipairs(hud.RACIALS) do S.RACIAL[r.name] = true end
function S.hk(name)
  if S.RACIAL[name] then name = "Racial " .. name end
  local h = 0
  for i = 1, #name do h = (h * 131 + name:byte(i)) % 3844 end
  local a, b = math.floor(h / 62) + 1, h % 62 + 1
  return S.CH:sub(a, a) .. S.CH:sub(b, b)
end
-- A freehand number in two characters: -1900..1900 (screen offsets, well past any monitor at the smallest scale).
function S.n2(v)
  v = math.max(-1900, math.min(1900, math.floor(v + 0.5))) + 1900
  local a, b = math.floor(v / 62) + 1, v % 62 + 1
  return S.CH:sub(a, a) .. S.CH:sub(b, b)
end
function S.n2back(c)
  local a, b = S.CH:find(c:sub(1, 1), 1, true), S.CH:find(c:sub(2, 2), 1, true)
  if not a or not b then return nil end
  local v = (a - 1) * 62 + (b - 1) - 1900
  if v > 1900 then return nil end
  return v
end

-- the icons a form can show (a copied layout can hold another form's; a code carries only the form's own and, 2.4.7,
-- the ones added to it)
function S.canon(form)
  local mode, t = MODES[form], {}
  if not mode then return t end
  for _, group in ipairs({ mode.slots or {}, BUFFROW, mode.long or {} }) do
    for _, d in ipairs(group) do local k = hud.iconKey(d); if k then t[k] = true end end
  end
  for _, e in ipairs(hud.added(form)) do   -- F step 2: never an item or a macro (a code can't carry one: "--" there)
    local k = e.home ~= "user" and hud.iconKey(e.def)
    if k then t[k] = true end
  end
  return t
end

-- 2.4.7: an added icon's hash -> its key in db.added
function S.addKnown()
  local t = {}
  for _, e in ipairs(E.catalogue().list) do t[S.hk(e.key)] = e.key end
  for _, e in ipairs(E.extraList) do t[S.hk(e.key)] = e.key end   -- 2.5.0: other spells this character knows
  return t
end

-- every icon any form can show, by its hash (and how many different icons there are, for the tests)
function S.known()
  local t, names, n = {}, {}, 0
  for _, f in ipairs(S.FORMS) do
    local mode = MODES[f]
    if mode then
      for _, group in ipairs({ mode.slots or {}, BUFFROW, mode.long or {} }) do
        for _, d in ipairs(group) do
          local k = hud.iconKey(d)
          if k then
            t[S.hk(k)] = k
            if not names[k] then names[k] = true; n = n + 1 end
          end
        end
      end
    end
  end
  for _, d in ipairs(hud.racial) do   -- 2.5.0: this race's racials, so their place, hidden state and spot carry too
    local k = hud.iconKey(d)
    t[S.hk(k)] = k
    if not names[k] then names[k] = true; n = n + 1 end
  end
  return t, n
end

function S.export()
  local kv = {}
  local function put(k, v) kv[#kv + 1] = k .. "=" .. v end
  put("p", ("%d,%d"):format(db.x or 0, db.y or 0))   -- the HUD's spot (Move all)
  for _, f in ipairs(S.FORMS) do
    local F = S.F[f]
    local own = S.canon(f)
    local SK = db.sockets and db.sockets[f]
    if SK and SK.spot then put(F .. "p", ("%d,%d"):format(SK.spot[1], SK.spot[2])) end
    if SK and SK.order then
      local o = {}
      for _, pc in ipairs(SK.order) do o[#o + 1] = S.P[pc] end
      put(F .. "q", table.concat(o))
    end
    for _, r in ipairs({ { "top", "k" }, { "bottom", "j" } }) do
      local list = SK and SK[r[1]]
      if list then
        -- BUILD SLOTS: a slot per two characters, "--" for an empty one (an older version skips it: the row closes up)
        local n, last = {}, 0
        for p in pairs(list) do if type(p) == "number" and p > last then last = p end end
        for p = 1, last do local name = list[p]; n[p] = name and own[name] and S.hk(name) or "--" end
        while #n > 0 and n[#n] == "--" do n[#n] = nil end
        put(F .. r[2], table.concat(n))
      end
    end
    if SK and SK.slots then   -- BUILD SLOTS: each row's Slots setting, a piece letter and a count character
      local n = {}
      for _, r in ipairs({ "top", "bottom" }) do
        local c = tonumber(SK.slots[r])
        if c and c >= 1 and c <= 61 then n[#n + 1] = S.P[r] .. S.CH:sub(c + 1, c + 1) end
      end
      if #n > 0 then put(F .. "z", table.concat(n)) end
    end
    if SK and SK.pfloat then
      local n = {}
      for _, pc in ipairs(S.PIECES) do
        local v = SK.pfloat[pc]
        if v then n[#n + 1] = S.P[pc] .. S.n2(v[1]) .. S.n2(v[2]) end
      end
      if #n > 0 then put(F .. "e", table.concat(n)) end
    end
    if SK and SK.float then
      local n = {}
      for name, v in pairs(SK.float) do if own[name] then n[#n + 1] = S.hk(name) .. S.n2(v[1]) .. S.n2(v[2]) end end
      table.sort(n)
      if #n > 0 then put(F .. "y", table.concat(n)) end
    end
    local PH = db.pieceHidden and db.pieceHidden[f]
    if PH then
      local h = {}
      for _, p in ipairs(S.PIECES) do if PH[p] then h[#h + 1] = S.P[p] end end
      -- 2.4.6: the bars and the art hidden one by one (not socketed pieces)
      for _, p in ipairs({ "combo", "health", "power", "mana", "art" }) do if PH[p] then h[#h + 1] = S.P[p] end end
      put(F .. "h", table.concat(h))
    end
    local H = db.hidden and db.hidden[f]
    if H then
      local n = {}
      for name in pairs(H) do if own[name] then n[#n + 1] = S.hk(name) end end
      table.sort(n)
      if #n > 0 then put(F .. "x", table.concat(n)) end
    end
    local GH = db.ghost and db.ghost[f]   -- 2026-12-17: hidden out of Edit only (older versions skip "g")
    if GH then
      local n = {}
      for name in pairs(GH) do if own[name] then n[#n + 1] = S.hk(name) end end
      table.sort(n)
      if #n > 0 then put(F .. "g", table.concat(n)) end
    end
    local n = {}
    for _, e in ipairs(hud.added(f)) do if e.home ~= "racial" and e.home ~= "user" then n[#n + 1] = S.hk(e.key) end end
    table.sort(n)
    if #n > 0 then put(F .. "a", table.concat(n)) end
    local A, r = db.added and db.added[f], {}
    if A then
      for _, e in ipairs(E.catalogue().list) do if e.home == "racial" and A[e.key] == false then r[#r + 1] = S.hk(e.key) end end
    end
    table.sort(r)
    if #r > 0 then put(F .. "r", table.concat(r)) end   -- 2.5.0: racials unticked
  end
  local body = table.concat(kv, ";")
  return S.PREFIX .. body .. "." .. S.sum(body)
end

-- Returns a fresh settings table, or nil and the reason. Touches nothing.
function S.parse(code)
  code = type(code) == "string" and code:gsub("%s", "") or ""
  if code:sub(1, #S.PREFIX) ~= S.PREFIX then
    if code:match("^DHUD%d+:") then return nil, "made by a newer DevilHUD: update the add-on" end
    return nil, "not a DevilHUD code"
  end
  local body, sum = code:sub(#S.PREFIX + 1):match("^(.+)%.(%x%x%x%x)$")
  if not body or S.sum(body) ~= sum then return nil, "the code is cut off or damaged" end
  local function clamp(v, lo, hi) v = tonumber(v); if not v then return nil end; return math.max(lo, math.min(hi, v)) end
  local known, addable = S.known(), S.addKnown()
  local out = { sockets = {}, hidden = {}, pieceHidden = {}, added = {}, ghost = {} }
  for k, v in body:gmatch("([^=;]+)=([^;]*)") do
    local px, py = v:match("^(%-?%d+),(%-?%d+)$")
    if k == "p" and px then out.pos = { clamp(px, -4000, 4000), clamp(py, -4000, 4000) }
    elseif #k == 2 and S.back(S.F, k:sub(1, 1)) then
      local f, what = S.back(S.F, k:sub(1, 1)), k:sub(2)
      local function mine(t) out[t][f] = out[t][f] or {}; return out[t][f] end
      local sx, sy = v:match("^(%-?%d+),(%-?%d+)$")
      if what == "p" and sx then mine("sockets").spot = { clamp(sx, -4000, 4000), clamp(sy, -4000, 4000) }
      elseif what == "q" then
        local o, seen = {}, {}
        for c in v:gmatch(".") do
          local pc = S.back(S.P, c)
          if pc and not seen[pc] then seen[pc] = true; o[#o + 1] = pc end
        end
        if #o == 4 then mine("sockets").order = o end
      elseif what == "k" or what == "j" then
        -- BUILD SLOTS: one slot per two characters; "--", or an icon this version doesn't know, is an empty slot (a
        -- code from before slots has none: its icons read packed from slot 1)
        local list = {}
        for c in v:gmatch("..") do list[#list + 1] = known[c] or false end
        while #list > 0 and list[#list] == false do list[#list] = nil end
        mine("sockets")[what == "k" and "top" or "bottom"] = list
      elseif what == "z" then   -- BUILD SLOTS: the rows' Slots settings
        for c, n in v:gmatch("(%w)(%w)") do
          local r, at = S.back(S.P, c), S.CH:find(n, 1, true)
          if E.ROWS[r] and at and at > 1 then
            local SK = mine("sockets")
            SK.slots = SK.slots or {}
            SK.slots[r] = math.min(at - 1, hud.cap(r))
          end
        end
      elseif what == "e" then
        for c, x2, y2 in v:gmatch("(%w)(%w%w)(%w%w)") do
          local pc = S.back(S.P, c)
          x2, y2 = S.n2back(x2), S.n2back(y2)
          if pc and x2 and y2 then local SK = mine("sockets"); SK.pfloat = SK.pfloat or {}; SK.pfloat[pc] = { x2, y2 } end
        end
      elseif what == "y" then
        for c, x2, y2 in v:gmatch("(%w%w)(%w%w)(%w%w)") do
          x2, y2 = S.n2back(x2), S.n2back(y2)
          if known[c] and x2 and y2 then local SK = mine("sockets"); SK.float = SK.float or {}; SK.float[known[c]] = { x2, y2 } end
        end
      elseif what == "h" then
        for c in v:gmatch(".") do local pc = S.back(S.P, c); if pc then mine("pieceHidden")[pc] = true end end
      elseif what == "x" then
        for c in v:gmatch("..") do if known[c] then mine("hidden")[known[c]] = true end end
      elseif what == "g" then   -- 2026-12-17: hidden out of Edit only
        for c in v:gmatch("..") do if known[c] then mine("ghost")[known[c]] = true end end
      elseif what == "a" then
        for c in v:gmatch("..") do if addable[c] then mine("added")[addable[c]] = true end end
      elseif what == "r" then   -- 2.5.0: a racial unticked (another race's are not in this list, so skipped)
        for c in v:gmatch("..") do
          local e = addable[c] and E.catalogue().byKey[addable[c]]
          if e and e.home == "racial" then mine("added")[e.key] = false end
        end
      end
    end
    -- anything else (a later version's extra keys, an icon this version lacks) is skipped, never applied
  end
  if not out.pos then return nil, "the code has no HUD position in it" end
  for _, k in ipairs({ "sockets", "hidden", "pieceHidden", "added", "ghost" }) do
    for f, t in pairs(out[k]) do if not next(t) then out[k][f] = nil end end
    if not next(out[k]) then out[k] = nil end
  end
  return out
end

function S.import(code)
  local t, why = S.parse(code)
  if not t then return false, why end
  hud.settle()
  db.x, db.y = t.pos[1], t.pos[2]
  -- F step 2: this character's items and macros stay on (no code carries them); they take free slots in the new layout
  local mine = {}
  for f, A in pairs(db.added or {}) do
    for k, v in pairs(A) do if v == true and E.isUserKey(k) then mine[f] = mine[f] or {}; mine[f][k] = true end end
  end
  db.sockets, db.hidden, db.pieceHidden, db.added, db.ghost = t.sockets, t.hidden, t.pieceHidden, t.added, t.ghost
  for f, K in pairs(mine) do
    db.added = db.added or {}
    db.added[f] = db.added[f] or {}
    for k in pairs(K) do db.added[f][k] = true end
  end
  db.layout, db.free = nil, nil
  if hud.hasEditLayout() then setLocked(true) end
  currentMode = nil; wsKey = false
  applyPosition(); update()
  return true
end

-- The box shows the whole code, wrapped, already selected, so Ctrl+C / Ctrl+V is the whole job. Sized for the
-- largest code there can be (every form freehand, every icon placed and hidden, every part moved): 1000 characters, about 18 lines of chat font, in a 20-line well.
-- 2.4.0 (2026-10-09 [A]): facts only this file's locals hold, for DevilHUD_Debug.lua's vitals (/devilhud debug,
-- /dhuddebug). The vitals live in that file, loaded first, so a broken main file cannot take them with it.
function hud.debugFacts()
  local n = 0
  for _ in pairs(known) do n = n + 1 end
  return {
    version = VERSION,
    mirrors = hud.mirStatus(),
    detection = ("resto %s, %d spells known, mana regen %s"):format(isHealer() and "yes" or "no", n,
      regen.ticking and "in 2-second ticks" or (regen.gainAt and "continuous" or "not seen yet")),
  }
end

function S.dialog(mode)
  local d = S.frame
  if not d then
    d = CreateFrame("Frame", "DevilHUDShare", UIParent, "BasicFrameTemplateWithInset")
    d:SetSize(400, 424)
    d:SetPoint("CENTER", UIParent, "CENTER", 0, 160)
    d:SetFrameStrata("FULLSCREEN_DIALOG")
    d:EnableMouse(true)
    d.title = d:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    d.title:SetPoint("TOP", d, "TOP", 0, -5)
    d.hint = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    d.hint:SetPoint("TOPLEFT", d, "TOPLEFT", 18, -34)
    d.hint:SetWidth(364); d.hint:SetJustifyH("LEFT")
    -- a dark well with a thin edge, the text box filling it
    d.well = CreateFrame("Frame", nil, d)
    d.well:SetPoint("TOPLEFT", d, "TOPLEFT", 16, -64)
    d.well:SetPoint("TOPRIGHT", d, "TOPRIGHT", -16, -64)
    d.well:SetHeight(300)
    local edge = d.well:CreateTexture(nil, "BACKGROUND")
    edge:SetAllPoints(); edge:SetColorTexture(0.45, 0.4, 0.3, 0.9)
    local bg = d.well:CreateTexture(nil, "BORDER")
    bg:SetPoint("TOPLEFT", 1, -1); bg:SetPoint("BOTTOMRIGHT", -1, 1); bg:SetColorTexture(0, 0, 0, 0.85)
    d.box = CreateFrame("EditBox", nil, d.well)
    d.box:SetMultiLine(true)
    d.box:SetFontObject("ChatFontNormal")
    d.box:SetPoint("TOPLEFT", d.well, "TOPLEFT", 8, -6)
    d.box:SetPoint("BOTTOMRIGHT", d.well, "BOTTOMRIGHT", -8, 6)
    d.box:SetAutoFocus(false)
    d.box:SetScript("OnEscapePressed", function() d:Hide() end)
    d.box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    d.well:EnableMouse(true)
    d.well:SetScript("OnMouseDown", function() d.box:SetFocus() end)
    d.msg = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    d.msg:SetPoint("TOPLEFT", d.well, "BOTTOMLEFT", 2, -8)
    d.msg:SetWidth(240); d.msg:SetJustifyH("LEFT")
    d.ok = CreateFrame("Button", nil, d, "UIPanelButtonTemplate")
    d.ok:SetSize(100, 22)
    d.ok:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", -16, 12)
    d.ok:SetScript("OnClick", function()
      if d.mode ~= "import" then d:Hide(); return end
      local ok, why = S.import(d.box:GetText())
      if ok then d:Hide(); refreshMenu() else d.msg:SetText("|cffff5050" .. T("Not imported: %s."):format(T(why)) .. "|r") end
    end)
    if UISpecialFrames then table.insert(UISpecialFrames, "DevilHUDShare") end
    S.frame = d
  end
  d.mode = mode
  d.msg:SetText("")
  if mode == "import" then
    LOC.fix(d.title, "Import a layout")
    LOC.fix(d.hint, "Paste a DevilHUD code (Ctrl+V). It sets the layout only; your look and settings stay as they are.")
    d.box:SetText("")
    LOC.fix(d.ok, "Import")
  else
    LOC.fix(d.title, "Export your layout")
    LOC.fix(d.hint, "Copy the code (Ctrl+C) and share it. It holds every form's layout, as set in edit mode.")
    d.box:SetText(S.export())
    LOC.fix(d.ok, "Done")
  end
  d:Show()
  d.box:SetFocus()
  d.box:HighlightText()
end

-- 2.4.0 (2026-10-08 [A]): the tabbed menu. Its settings: db.formShown, db.casterArt.

-- Overhaul A (2026-12-21 [B]): basic = the short menu, the same boxes with the rest left out (src\guide.lua picks which
-- one opens); a button at the bottom of each opens the other.
hud.menus = {}
local function buildMenu(basic)
  local m = CreateFrame("Frame", basic and "DevilHUDMenuBasic" or "DevilHUDMenu", UIParent, "BasicFrameTemplateWithInset")
  m:SetSize(290, 804)   -- DevilHUD: +50 for Max top / Max bottom sliders
  m:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
  m:SetFrameStrata("DIALOG")
  m:SetMovable(true); m:EnableMouse(true); m:SetClampedToScreen(true)
  m:RegisterForDrag("LeftButton")
  m:SetScript("OnDragStart", m.StartMoving)
  m:SetScript("OnDragStop", m.StopMovingOrSizing)
  if UISpecialFrames then table.insert(UISpecialFrames, m:GetName()) end
  m.title = m:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  m.title:SetPoint("TOP", m, "TOP", 0, -5)
  m.title:SetText("DevilHUD " .. VERSION)

  local page, y   -- the page being built and its cursor
  local function heading(text)
    local h = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h:SetPoint("TOPLEFT", page, "TOPLEFT", 18, y)
    LOC.fix(h, text)
    y = y - 20
    return h
  end
  local function check(text, onClick, x)
    local c = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
    c:SetSize(24, 24)
    c:SetPoint("TOPLEFT", page, "TOPLEFT", x or 16, y)
    c.label = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    c.label:SetPoint("LEFT", c, "RIGHT", 4, 0)
    LOC.fix(c.label, text)
    c:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
    if not x then y = y - 24 end   -- 2026-11-29 [B], his pick "A: rows closer": 24 (was 26), so Show Resource Bar fits a 768-tall screen
    return c
  end
  -- A label on the left, Blizzard's dropdown on the right (Gold Ledger's pattern, proven on Forever).
  local function dropdown(text, list, get, set)
    local l = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    l:SetPoint("TOPLEFT", page, "TOPLEFT", 18, y - 6)
    LOC.fix(l, text)
    local dd = CreateFrame("DropdownButton", nil, page, "WowStyle1DropdownTemplate")
    dd:SetWidth(150)
    dd:SetPoint("TOPRIGHT", page, "TOPRIGHT", -18, y)
    dd:SetupMenu(function(_, root)
      for _, c in ipairs(list) do
        root:CreateRadio(T(c[2]), function(v) return get() == v end, function(v) set(v); refreshMenu() end, c[1])
      end
    end)
    dd.label = l
    y = y - 32
    return dd
  end
  local function button(text, w, onClick)
    local b = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    b:SetSize(w, 22)
    b:SetPoint("TOP", page, "TOP", 0, y)
    LOC.fix(b, text)
    b:SetScript("OnClick", onClick)
    y = y - 28
    return b
  end
  local function newPage()
    page = CreateFrame("Frame", nil, m)
    page:SetPoint("TOPLEFT", m, "TOPLEFT", 0, 0)
    page:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", 0, 58)
    y = -34
    m.pages[#m.pages + 1] = page
    return page
  end
  m.pages = {}

  newPage()
  m.always = check("Show HUD always (off: only in combat)", function(v) quietly("always " .. (v and "on" or "off")) end)
  m.idleFade = check("Fade when idle (auto with QuietHUD)", function(v) quietly("idlefade " .. (v and "on" or "off")) end)
  m.overlay = check("Track Clearcasting procs", function(v) quietly("overlay " .. (v and "on" or "off")) end)
  -- 2.4.6, a player's ask (Vryllak, to use another add-on's): his call, "let the floating combo points be a toggle"
  m.pips = check("Floating combo points", function(v) quietly("pips " .. (v and "on" or "off")) end)
  -- 2.4.6, his: a "Show Health Bar" check box (the same /devilhud health; edit mode hides it in one form)
  -- 2.4.9, Korbraga's asks (2026-11-08): Green on the health row; the name; the druid's energy and shift marks
  m.hpGreen = check("Green", function(v) quietly("healthcolor " .. (v and "green" or "red")) end, 170)
  m.health = check("Show Health Bar", function(v) quietly("health " .. (v and "on" or "off")) end)
  -- 2026-12-01 [B]: Compact beside Show Resource Bar, as Green sits beside Show Health Bar (the menu is no taller;
  -- the longest label on that line, English, ends at 159). The same /devilhud compact.
  m.compact = check("Compact", function(v) quietly("compact " .. (v and "on" or "off")) end, 170)
  m.compact:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(theme.wildshape and T("Compact isn't offered in the Wildshape theme: Scale makes the HUD smaller.")
      or T("Names off and the rows drawn in, spaced for your theme. Vertical spacing, Icon spacing and Nametags wait while it's on."), 1, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  m.compact:SetScript("OnLeave", function() GameTooltip:Hide() end)
  -- 2026-11-29 [B]: the form's resource bar in every form (the same /devilhud power; edit mode hides it in one form)
  m.power = check("Show Resource Bar", function(v) quietly("power " .. (v and "on" or "off")) end)
  if not basic then m.formName = check("Show form name", function(v) quietly("formname " .. (v and "on" or "off")) end) end
  m.energyAll = check("Show energy in every form", function(v) quietly("energy " .. (v and "on" or "off")) end)
  m.energyAll:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(T("Energy under the mana bar out of Cat Form, Bear Form included."), 1, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  m.energyAll:SetScript("OnLeave", function() GameTooltip:Hide() end)
  if not basic then m.shiftMarks = check("Shift cost marks on mana", function(v) quietly("shiftmarks " .. (v and "on" or "off")) end) end
  if basic then m.cons = check("Show Consumables", function(v) quietly("consumables " .. (v and "on" or "off")) end) end   -- (the full menu has no room for it)
  -- 2.4.1, his: "'Unlock' is a check button on the main menu. edit is the advanced mode." (the same /devilhud
  -- unlock and lock)
  -- 2.4.1, his: "lets invert unlock to lock. so its checked by default". Unticked = drag the HUD.
  m.lockBox = check("Lock", function(v) quietly(v and "lock" or "unlock") end)
  if m.lockBox.SetMotionScriptsWhileDisabled then m.lockBox:SetMotionScriptsWhileDisabled(true) end   -- tooltip on the greyed box
  m.lockBox:SetScript("OnEnter", function(self)
    if not hud.hasEditLayout() then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(T(hud.EDIT_LAYOUT_MSG), 1, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  m.lockBox:SetScript("OnLeave", function() GameTooltip:Hide() end)
  -- 2.5.0: Action bar mode (a player's ask for keys "like in the normal bars"; his: "a 1 button click to switch it
  -- over with a confirmation window"). The box asks first, then reloads (DevilHUD_Bar.lua).
  if not basic then
  m.barMode = check("Action bar mode", function(v) quietly("bars " .. (v and "on" or "off")) end)
  m.barMode:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(T("The icons become buttons: click them, or set keys in %s. Turning it on or off reloads your UI."):format(hud.keysPath()), 1, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  m.barMode:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  y = y - 6
  -- 2.4.0, his: "the balance/resto display boxes could at the least be merged into one dropdown". Which HUD
  -- caster form shows. Moonkin Form keeps Balance in every choice ("moonkin": Balance in Moonkin Form only);
  -- the resto and balance commands still set the two fields one at a time.
  m.casterHud = dropdown("Caster HUD", { { "auto", "Auto" }, { "level", "Caster" }, { "healer", "Resto" }, { "balance", "Balance" } },
    function()
      if db.balance == "on" then return "balance" end
      if db.healer == "on" then return "healer" end
      if db.healer == "off" then return "level" end
      return "auto"
    end,
    function(v)
      local set = ({ auto = { "auto", "auto" }, level = { "off", "moonkin" }, healer = { "on", "moonkin" }, balance = { "auto", "on" } })[v]
      db.healer, db.balance = set[1], set[2]
      currentMode = nil; update()
    end)
  -- 2.4.10, his: "integrate a language selection like chathush did", "have it auto set to the users client language".
  -- Each language named in itself; only those this build has words for (the Locales folder).
  local langs = {}
  for _, l in ipairs(LOC.LANGS) do if l[1] == "auto" or l[1] == "en" or LOC.LOCALES[l[1]] then langs[#langs + 1] = l end end
  m.lang = dropdown("Language", langs, function() return db.lang or "auto" end, function(v) LOC.apply(v) end)
  m.lang:SetWidth(180)   -- "Auto (game language)" whole (150 cut it)

  -- 2.4.1, his: "we mirror the scale and icon spacing in the main /dhud menu and the edit feature". The same
  -- commands as edit mode's sliders, so either one moves the other (refreshMenu reads both back).
  -- 2026-11-26: col 0 or 1 is a half-width slider in that column of the line, which the caller moves past
  local function slider(lo, hi, step, cmd, fmt, cap, col)
    local c = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    c:SetPoint("TOPLEFT", page, "TOPLEFT", col == 1 and 152 or 18, y)
    local s = CreateFrame("Slider", nil, page, "UISliderTemplateWithLabels")
    s:SetPoint("TOPLEFT", page, "TOPLEFT", col == 1 and 160 or 30, y - 18)
    s:SetSize(col and 100 or 230, 16)
    s:SetMinMaxValues(lo, hi)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    if type(s.Text) == "table" then s.Text:SetText("") end
    if type(s.Low) == "table" then s.Low:SetText(fmt:format(lo)) end
    if type(s.High) == "table" then s.High:SetText(fmt:format(hi)) end
    s.cap, s.capFmt = c, cap
    s:SetScript("OnValueChanged", function(_, value, userInput)
      if not userInput then return end
      quietly(cmd .. " " .. math.floor(value / step + 0.5) * step)
    end)
    if not col then y = y - 50 end
    return s
  end
  -- 2.4.1, his: "theme moves to the menu from edit"
  m.theme = dropdown("Theme", THEME_ORDER, function() return db.theme end, function(v) quietly("theme " .. v) end)
  -- greyed unless the theme is Wildshape (refreshMenu)
  m.anim = check("Animate Wildshape", function(v) quietly("anim " .. (v and "on" or "off")) end)
  y = y - 4
  -- 2026-12-06 [B]: Vertical spacing in the menu too, his: "we can add the vertical slider to the menu since the other
  -- two sliders are present in both menu and edit as well". The same /dhud vertical as edit mode's slider, greyed in
  -- Compact; in the right column, as in edit mode, beside Scale: the row line is full and the menu 754 tall on his
  -- 768-tall screen, so no new line. (On Opacity's line, Russian "Opacity: 100%" ran past half a line.)
  if basic then
    m.scale = slider(0.5, 2.5, 0.05, "scale", "%.2f", "Scale: %.2f")
    m.opacity = slider(10, 100, 5, "opacity", "%d%%", "Opacity: %d%%")
  else
  m.scale = slider(0.5, 2.5, 0.05, "scale", "%.2f", "Scale: %.2f", 0)
  m.squeeze = slider(0, 100, 5, "vertical", "%d%%", "Vertical: %d%%", 1)
  y = y - 50
  -- 2026-11-26 [B]: one slider per icon row (his pick), side by side under an "Icon spacing" caption: the menu is 732
  -- tall and his UI scale is 1 (a 768-tall screen), so a second full-width slider would run it off the screen
  m.gapHead = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  m.gapHead:SetPoint("TOPLEFT", page, "TOPLEFT", 18, y); LOC.fix(m.gapHead, "Icon spacing")
  y = y - 20
  m.gapTop = slider(-10, 16, 1, "gap top", "%d", "Top row: %d", 0)
  m.gapBottom = slider(-10, 16, 1, "gap bottom", "%d", "Bottom row: %d", 1)
  y = y - 50
  m.maxTop = slider(6, 30, 1, "maxtop", "%d", "Max top: %d", 0)
  m.maxBot = slider(6, 30, 1, "maxbot", "%d", "Max bottom: %d", 1)
  y = y - 50
  m.opacity = slider(10, 100, 5, "opacity", "%d%%", "Opacity: %d%%")
  end

  -- 2.4.0, his: "couldnt we just put layout in general and look in edit" and "edit just needs to be a tiny bar
  -- that says edit". One page, no tabs: the Look settings live in edit mode's bar now.
  y = y - 4
  if basic then
    if hud.tui then m.totalui = button("UI Mode...", 122, function() hud.tui.window() end) end
  else
  m.edit = button("Edit mode", 100, function() hud.edit.start() end)
  if hud.tui then   -- UI Mode (overhaul E, 2026-12-21 [B]): src\totalui.lua: Edit and UI Mode... share Edit's line (the A mock-up's)
    m.edit:SetWidth(122); m.edit:ClearAllPoints(); m.edit:SetPoint("TOPLEFT", page, "TOPLEFT", 18, y + 28)
    m.totalui = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    m.totalui:SetSize(122, 22); m.totalui:SetPoint("TOPRIGHT", page, "TOPRIGHT", -18, y + 28)
    LOC.fix(m.totalui, "UI Mode...")
    m.totalui:SetScript("OnClick", function() hud.tui.window() end)
  end
  y = y - 6
  heading("Share")
  m.export = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
  m.export:SetSize(122, 22)
  m.export:SetPoint("TOPLEFT", page, "TOPLEFT", 18, y)
  LOC.fix(m.export, "Export")
  m.export:SetScript("OnClick", function() hud.share.dialog("export") end)
  m.import = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
  m.import:SetSize(122, 22)
  m.import:SetPoint("TOPRIGHT", page, "TOPRIGHT", -18, y)
  LOC.fix(m.import, "Import")
  m.import:SetScript("OnClick", function() hud.share.dialog("import") end)
  y = y - 28
  end
  if basic then m:SetHeight(62 - y) end   -- its own lines and the bottom's
  if hud.guide then   -- src\guide.lua: the other menu, and the How-to on the title bar
    m.other = CreateFrame("Button", nil, m, "UIPanelButtonTemplate")
    m.other:SetSize(122, 22); m.other:SetPoint("BOTTOMLEFT", m, "BOTTOMLEFT", 18, 30)
    LOC.fix(m.other, basic and "Advanced menu" or "Basic menu")
    m.other:SetScript("OnClick", function() hud.pickMenu(not basic) end)
    m.help = CreateFrame("Button", nil, m, "UIPanelButtonTemplate")
    m.help:SetSize(22, 20); m.help:SetPoint("TOPRIGHT", m, "TOPRIGHT", -24, -1); m.help:SetText("?")
    m.help:SetScript("OnClick", function() hud.guide.howto() end)
    m.help:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(T("How-to"), 1, 1, 1); GameTooltip:Show()
    end)
    m.help:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end

  -- 2.4.0, his: "the test feature is also accomplished in edit so that button can be removed. the command
  -- stays" (edit mode lights every tracker; /devilhud test is unchanged).
  local reset = CreateFrame("Button", nil, m, "UIPanelButtonTemplate")
  reset:SetSize(122, 22)
  reset:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -18, 30)
  LOC.fix(reset, "Reset all")
  -- 2.4.1, his: "reset all needs to be the chief ... it gives you a second yes/no button". Blizzard's own popup.
  StaticPopupDialogs["DEVILHUD_RESET_ALL"] = {
    text = "Reset everything in DevilHUD?", button1 = YES or "Yes", button2 = NO or "No",
    OnAccept = function() quietly("reset") end,
    -- above the menu (both would be DIALOG); the popup frames are shared, so put the strata back after
    OnShow = function(self) self:SetFrameStrata("FULLSCREEN_DIALOG") end,
    OnHide = function(self) self:SetFrameStrata("DIALOG") end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  }
  reset:SetScript("OnClick", function()
    StaticPopupDialogs["DEVILHUD_RESET_ALL"].text = T("Reset everything in DevilHUD?")   -- 2.4.10: in the language of the moment
    StaticPopup_Show("DEVILHUD_RESET_ALL")
  end)
  m.reset = reset

  m.status = m:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  m.status:SetPoint("BOTTOM", m, "BOTTOM", 0, 12)

  m:SetScript("OnShow", function() refreshMenu() end)
  m:Hide()
  return m
end

refreshMenu = function()
  if hud.edit and hud.edit.refreshLook then hud.edit.refreshLook() end
  if hud.guide then hud.guide.refresh() end   -- the setup window and the How-to
  if not menu or not menu:IsShown() then return end
  for _, d in ipairs({ menu.casterHud, menu.theme, menu.lang }) do if d.GenerateMenu then d:GenerateMenu() end end
  menu.always:SetChecked(db.showAlways ~= false)
  menu.idleFade:SetChecked(hud.fade.on and true or false)
  menu.overlay:SetChecked(db.overlay and true or false)
  menu.pips:SetChecked(db.pips ~= false)
  menu.health:SetChecked(hud.healthAll())
  menu.power:SetChecked(hud.barAll("power"))              -- 2026-11-29 [B]
  menu.compact:SetChecked(hud.compactOn())                -- 2026-12-01 [B]
  menu.compact:SetEnabled(not theme.wildshape)            -- 2026-12-02: not offered in Wildshape
  menu.compact.label:SetFontObject(theme.wildshape and "GameFontDisable" or "GameFontHighlight")
  menu.hpGreen:SetChecked(db.hpGreen and true or false)   -- 2.4.9
  if menu.formName then
  menu.formName:SetChecked(db.formName ~= false)
  menu.formName:SetEnabled(not theme.noLabel)             -- Wildshape never shows it
  menu.formName.label:SetFontObject(theme.noLabel and "GameFontDisable" or "GameFontHighlight")
  end
  if menu.energyAll then menu.energyAll:SetChecked(db.energyAll and true or false) end
  if menu.shiftMarks then menu.shiftMarks:SetChecked(db.shiftMarks and true or false) end
  if menu.cons then menu.cons:SetChecked(hud.cons and hud.cons.on() or false) end
  local edited = hud.hasEditLayout()
  menu.lockBox:SetChecked(db.locked ~= false or edited)
  menu.lockBox:SetEnabled(not edited)
  menu.lockBox.label:SetText(T(edited and "Lock (Edit layout in use)" or "Lock"))
  menu.lockBox.label:SetFontObject(edited and "GameFontDisable" or "GameFontHighlight")
  if menu.barMode then menu.barMode:SetChecked(db.barMode and true or false) end   -- 2.5.0
  local ws = db.theme == "wildshape"
  menu.anim:SetChecked(db.anim ~= false)
  menu.anim:SetEnabled(ws)
  menu.anim.label:SetFontObject(ws and "GameFontHighlight" or "GameFontDisable")
  for _, s in ipairs({ { menu.scale, db.scale }, { menu.gapTop, hud.rowGap("top") }, { menu.gapBottom, hud.rowGap("bottom") },
      { menu.maxTop, maxTop() }, { menu.maxBot, maxBot() },
      { menu.opacity, math.floor((db.opacity or 1) * 100 + 0.5) }, { menu.squeeze, math.floor(hud.squeezeK() * 100 + 0.5) } }) do
    if s[1] then   -- the Basic menu has two of them
      s[1]:SetValue(s[2])
      s[1].cap:SetText(T(s[1].capFmt):format(s[2]))
    end
  end
  -- 2026-12-06: the menu's Vertical waits in Compact, greyed and captioned so, as edit mode's does
  local cp = hud.compactOn()
  if menu.squeeze then
  if cp then menu.squeeze.cap:SetText(T("Vertical: Compact")) end
  menu.squeeze.cap:SetFontObject(cp and "GameFontDisable" or "GameFontHighlight")
  if cp then menu.squeeze:Disable() else menu.squeeze:Enable() end
  end
  for _, sl in pairs({ top = menu.gapTop, bottom = menu.gapBottom }) do   -- and the rows', held
    sl.cap:SetFontObject(cp and "GameFontDisable" or "GameFontHighlight")
    if cp then sl:Disable() else sl:Enable() end
  end
  menu.status:SetText(T("Mode: %s"):format(T(currentMode and MODES[currentMode] and MODES[currentMode].label or "none")))
end


-- 2.4.10: a new language takes effect at once (the menu's Language box, /devilhud language): the labels that stay,
-- then the HUD and edit mode drawn again.
function LOC.apply(code)
  db.lang = (code ~= "auto") and code or nil
  LOC.setLang(db.lang)
  LOC.retext()
  currentMode = nil; update()
  for _, s in ipairs(slots) do hud.fitLabel(s) end
  for _, s in ipairs(rowSlots) do hud.fitLabel(s) end
  if E.on and E.form then E.show(E.form) end
  refreshMenu()
end

local function toggleMenu()
  if menu and menu:IsShown() then menu:Hide(); return end
  local basic = hud.guide and hud.guide.basic() or false
  hud.menus[basic] = hud.menus[basic] or buildMenu(basic)
  menu = hud.menus[basic]
  menu:Show(); refreshMenu()
end
function hud.pickMenu(basic)   -- the button at the bottom of a menu: the other one, in the same place
  local x, y
  if menu and menu:IsShown() then x, y = menu:GetLeft(), menu:GetTop(); menu:Hide() end
  hud.guide.setBasic(basic)
  toggleMenu()
  if x and y then menu:ClearAllPoints(); menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y) end
end

SLASH_DEVILHUD1 = "/devilhud"
SLASH_DEVILHUD2 = "/dhud"
SlashCmdList["DEVILHUD"] = function(msg)
  local cmd, arg = msg:match("^%s*(%S*)%s*(%S*)")
  cmd = (cmd or ""):lower()
  arg = (arg or ""):lower()
  if cmd == "" then
    toggleMenu()
  elseif cmd == "debug" then
    if DevilHUD_Debug then DevilHUD_Debug.show() else say(T("the debug file did not load.")) end
  elseif (cmd == "uimode" or cmd == "totalui") and hud.tui then   -- UI Mode (overhaul E, 2026-12-21 [B]): src\totalui.lua
    if arg == "on" or arg == "off" then hud.tui.ask(arg == "on") else hud.tui.window() end
  elseif cmd == "setup" and hud.guide then hud.guide.openSetup()   -- overhaul A and C (2026-12-21 [B]): src\guide.lua
  elseif cmd == "help" and hud.guide then hud.guide.howto()
  elseif cmd == "edit" then
    -- 2.4.0, his ask: a quick way into edit mode without the menu
    if hud.edit.on then hud.edit.stop() else hud.edit.start() end
  elseif cmd == "unlock" and hud.hasEditLayout() then
    say(T(hud.EDIT_LAYOUT_MSG))   -- the command stays; it just does nothing while an Edit layout is in use
  elseif cmd == "unlock" then
    setLocked(false)
    if hud.edit and hud.edit.on then say(T("unlocked: edit mode is open and moves the HUD; the drag works after Done."))
    else say(T("unlocked: drag the display, then /devilhud lock.")) end
  elseif cmd == "lock" then
    setLocked(true); say(T("locked."))
  elseif cmd == "bars" and (arg == "on" or arg == "off") then
    -- 2.5.0: Action bar mode, his: "a 1 button click to switch it over with a confirmation window" (DevilHUD_Bar.lua)
    if hud.bar then hud.bar.ask(arg == "on") end
  elseif cmd == "scale" and tonumber(arg) then
    db.scale = math.max(0.5, math.min(2.5, tonumber(arg))); applyPosition(); say(T("scale %.2f."):format(db.scale))
  elseif cmd == "balance" and (arg == "auto" or arg == "on" or arg == "off") then
    db.balance = arg; currentMode = nil; wsKey = false; update()
    say(T(arg == "on" and "balance: on (the Balance HUD in caster form too)." or arg == "auto" and "balance: auto (in Moonkin Form)." or "balance: off (never)."))
  elseif (cmd == "resto" or cmd == "healer") and (arg == "auto" or arg == "on" or arg == "off") then
    db.healer = arg; currentMode = nil; update(); say(T("resto detection: %s."):format(arg))
  elseif cmd == "pips" and (arg == "on" or arg == "off") then
    db.pips = arg == "on"; update()
    say(T(arg == "on" and "floating combo points on." or "floating combo points off."))
  elseif cmd == "overlay" and (arg == "on" or arg == "off") then
    db.overlay = (arg == "on"); if not db.overlay then hideClearcasting() end; currentMode = nil; update()
    say(T(arg == "on" and "Clearcasting tracking on." or "Clearcasting tracking off."))
  elseif cmd == "maxtop" and tonumber(arg) then
    db.maxTop = math.max(6, math.min(MAXSLOTS, math.floor(tonumber(arg) + 0.5)))
    currentMode = nil; update()
    say(T("max top slots: %d."):format(db.maxTop))
  elseif cmd == "maxbot" and tonumber(arg) then
    db.maxBot = math.max(6, math.min(MAXROW, math.floor(tonumber(arg) + 0.5)))
    currentMode = nil; update()
    say(T("max bottom slots: %d."):format(db.maxBot))
  elseif cmd == "opacity" and tonumber(arg) then
    db.opacity = math.max(10, math.min(100, math.floor(tonumber(arg) + 0.5))) / 100
    hud.applyShown(hud.testing)
    say(T("opacity %d%%."):format(math.floor(db.opacity * 100 + 0.5)))
  elseif cmd == "gap" and tonumber(arg) then
    -- 2026-11-26: every row, as before the row spacings (each row's own is cleared, so both follow this)
    db.gap = math.max(-10, math.min(16, math.floor(tonumber(arg) + 0.5)))
    for _, k in pairs(hud.ROWGAP) do db[k] = nil end
    currentMode = nil; update()
    say(T("icon spacing %d."):format(db.gap))
  elseif cmd == "gap" and hud.gapRow(msg) then
    local piece, v = hud.gapRow(msg)
    local k = hud.ROWGAP[piece]
    db[k] = math.max(-10, math.min(16, math.floor(v + 0.5))); currentMode = nil; update()
    say(T(({ top = "top row spacing %d.", bottom = "bottom row spacing %d." })[piece]):format(db[k]))
  elseif (cmd == "vertical" or cmd == "squeeze") and tonumber(arg) then
    -- 2026-11-30 [B]: vertical spacing in %, 100 = today's layout (stored as nil), 0 = the tightest
    local v = math.max(0, math.min(100, math.floor(tonumber(arg) + 0.5)))
    db.squeeze = v < 100 and v / 100 or nil
    currentMode = nil; update()
    say(T("vertical spacing %d%%."):format(v))
  elseif cmd == "compact" and (arg == "on" or arg == "off") then
    -- 2026-12-01 [B]: Compact (the menu's box): names off, the rows drawn in for the theme; off gives back your own
    if arg == "on" and theme.wildshape then say(T("Compact isn't offered in the Wildshape theme: Scale makes the HUD smaller.")) return end
    db.compact = arg == "on" or nil
    currentMode = nil; update()
    say(T(arg == "on" and "compact on: names off and the rows drawn in, spaced for your theme." or "compact off: your own spacing and names."))
  elseif cmd == "theme" and THEME_NAME[arg] == arg then
    db.theme = arg; applyTheme(arg); currentMode = nil; update(); say(T("theme: %s."):format(arg))
  elseif cmd == "preview" and (hud.wsPreviewArt[arg] or arg == "off") then
    hud.wsPreview = hud.wsPreviewArt[arg]; wsKey = false; update()
    local _, tok = UnitRace("player")
    say(arg == "off" and T("preview off.")
      or (T("previewing the %s trim (Wildshape theme, caster form). /devilhud preview off ends it."):format(arg)
        .. (arg ~= "moonkin" and T(" Your race reads as \"%s\"."):format(tostring(tok)) or "")))
  elseif cmd == "mirrors" and (arg == "on" or arg == "off") then
    -- 2.2.0: Blizzard's mirrors of the real auras in combat, or the old timers alone.
    db.mirrors = (arg == "on"); currentMode = nil; update()
    say(T("real auras in combat (Blizzard's mirrors): %s."):format(hud.mirStatus()))
  elseif cmd == "showall" then
    hud.showAll = not hud.showAll; currentMode = nil; update()
    say(T(hud.showAll and "showing every icon of every form, known or not; shift forms to see each. /devilhud showall again ends it."
      or "showall off: only spells you know."))
  elseif cmd == "test" then
    -- A pretend Clearcasting proc, 15 seconds like the real one, and a pretend Innervate
    -- on another player over the same 15 seconds (shown in healer and leveling).
    testUntil = GetTime() + 15
    innervateCast = { start = GetTime(), duration = 15, name = T("Test Player"), test = true }
    update()
    C_Timer.After(15.1, update)
    say(T("pretend Clearcasting and Innervate for 15 seconds. Clearcasting: orange in cat or bear, green otherwise; shift forms to see it swap. Innervate shows \"Test Player\" out of form. In cat, combo points build one every 2 s and hold at five. Every icon of this display is lit for the 15 seconds."))
  elseif cmd == "anim" then
    -- 2.3.0: the Wildshape theme's motion, all of it or one part (Wildshape_Anim.lua).
    say(hud.wsAnimCmd and hud.wsAnimCmd(arg) or T("the animation file did not load."))
  elseif cmd == "hide" then
    db.shown = false; hud:Hide(); hideClearcasting(); say(T("hidden. /devilhud show brings it back."))
  elseif cmd == "health" and (arg == "on" or arg == "off") then
    hud.setHealthAll(arg == "on"); currentMode = nil; update()
    say(T(arg == "on" and "health on: the health bar sits on top of the bars." or "health off: no health bar."))
  elseif (cmd == "power" or cmd == "resource") and (arg == "on" or arg == "off") then   -- 2026-11-29 [B]
    hud.setBarAll("power", arg == "on"); currentMode = nil; update()
    say(T(arg == "on" and "power on: the resource bar shows." or "power off: no resource bar."))
  elseif (cmd == "healthcolor" or cmd == "hpcolor") and (arg == "red" or arg == "green") then   -- 2.4.9
    db.hpGreen = arg == "green" or nil; update()
    say(T(arg == "green" and "health bar: green." or "health bar: red."))
  elseif cmd == "formname" and (arg == "on" or arg == "off") then
    if arg == "off" then db.formName = false else db.formName = nil end
    hud.applyLabel()
    say(T(arg == "on" and "the form name shows over the bars." or "the form name is hidden."))
  elseif cmd == "energy" and (arg == "on" or arg == "off") then
    db.energyAll = arg == "on" or nil; currentMode = nil; update()
    say(T(arg == "on" and "energy shows under the mana bar out of Cat Form, Bear Form included." or "energy shows in Cat Form only."))
  elseif cmd == "shiftmarks" and (arg == "on" or arg == "off") then
    db.shiftMarks = arg == "on" or nil; update()
    say(T(arg == "on" and "shift-cost marks on the mana bar: one per form you know, in its colour." or "shift-cost marks off."))
  elseif (cmd == "consumables" or cmd == "cons") and (arg == "on" or arg == "off") then   -- BUILD BAG: src\consumables.lua
    if hud.cons and hud.cons.show(arg == "on") == false then return end
    say(T(arg == "on" and "Consumables on: your potions, elixirs, food and the like in a small bag of their own, one for each spec (first filled with its suggested Basic set)." or "Consumables off."))
  elseif cmd == "nametags" and (arg == "on" or arg == "off") then
    db.nametags = arg == "on"; currentMode = nil; update()
    say(T(arg == "on" and "nametags on: each icon's name shows under it." or "nametags off: icons only."))
  elseif cmd == "namesize" and tonumber(arg) and tonumber(arg) >= 7 and tonumber(arg) <= 10 then
    db.nameSize = math.floor(tonumber(arg)); currentMode = nil; update()
    for _, s in ipairs(slots) do hud.fitLabel(s) end
    for _, s in ipairs(rowSlots) do hud.fitLabel(s) end
    say(T("nametag size %d px."):format(db.nameSize))
  elseif cmd == "always" and (arg == "on" or arg == "off") then
    db.showAlways = arg == "on"; hud.applyShown(hud.testing)
    say(T(arg == "on" and "shown always." or "shown in combat only (edit mode and Test still show it)."))
  elseif cmd == "idlefade" and (arg == "on" or arg == "off" or arg == "auto") then
    if arg == "auto" then db.idleFade = nil else db.idleFade = arg == "on" end
    hud.fade.refresh()
    local q = hud.fade.on and hud.fade.quiet()
    say(T(arg == "auto" and (hud.fade.on and (q and "idle fade: auto, on, with QuietHUD's opacity and timing." or "idle fade: auto, on.") or "idle fade: auto, off.")
      or hud.fade.on and (q and "idle fade: on, with QuietHUD's opacity and timing." or "idle fade: on.") or "idle fade: off."))
  elseif cmd == "language" or cmd == "lang" then
    -- 2.4.10: the menu's Language box. auto follows the game's language.
    local codes = { "auto", "en" }
    for _, l in ipairs(LOC.LANGS) do if LOC.LOCALES[l[1]] then codes[#codes + 1] = l[1] end end
    if arg == "auto" or arg == "en" or LOC.LOCALES[arg] then LOC.apply(arg) end
    say(T("language: %s (%s). Choices: %s."):format(db.lang or "auto", LOC.lang, table.concat(codes, ", ")))
  elseif cmd == "show" then
    db.shown = true; hud:Show(); currentMode = nil; update()
  elseif cmd == "reset" then
    -- 2.4.1, his: "reset all needs to be the chief" - it "didnt rein over all settings" (every form's layout,
    -- freehand, hidden icons and Show ticks survived it). Now everything goes; kept are only facts the HUD has
    -- learned about the client (aura IDs seen, Omen/Eclipse seen), which no setting chose.
    if hud.edit and hud.edit.on then hud.edit.stop() end
    local bars = hud.tui and hud.tui.on()
    local keep = { guide = db.guide, auraIDs = db.auraIDs, omenSeen = db.omenSeen, eclipseSeen = db.eclipseSeen }
    keep.cons = db.cons and db.cons.loadouts and { loadouts = db.cons.loadouts }   -- (2026-12-23: saved by name, deleted by name)
    wipe(db)
    for k, v in pairs(keep) do db[k] = v end
    for k, v in pairs(defaults) do db[k] = v end
    hud.settle()
    applyPosition(); applyTheme(db.theme); setLocked(true); hud:Show(); currentMode = nil; update()
    for _, s in ipairs(slots) do hud.fitLabel(s) end
    for _, s in ipairs(rowSlots) do hud.fitLabel(s) end
    LOC.setLang(db.lang); LOC.retext()   -- 2.4.10: the language is a setting too (back to Auto)
    if hud.cons then hud.cons.sync() end   -- BUILD BAG: closed, its spot and what you put in it forgotten
    say(T("everything reset."))
    if bars then ReloadUI() end   -- UI Mode is off with it: the game's bars come back
  else
    local n = 0
    for _ in pairs(known) do n = n + 1 end
    say(T("v%s: mode %s; theme %s; resto detection %s (%s); %d spells known; scale %.2f; %s; Clearcasting tracking %s; mana regen %s."):format(
      VERSION, currentMode or "none", db.theme, db.healer, T(isHealer() and "resto" or "not resto"), n, db.scale,
      T(db.locked and "locked" or "unlocked"), T(db.overlay and "on" or "off"),
      T(regen.ticking and "in 2-second ticks" or (regen.gainAt and "continuous" or "not seen yet"))))
    say(T("real auras in combat (Blizzard's mirrors): %s."):format(hud.mirStatus()))
    if hud.bar then say(hud.bar.status()) end   -- 2.5.0: Action bar mode, and /devilhud bars on/off
    if hud.tui then say(hud.tui.status()) end   -- UI Mode (overhaul E, 2026-12-21 [B]): on or off, /devilhud uimode
    if hud.guide then say(hud.guide.status()) end   -- the How-to and the setup window
    say(T("/devilhud alone opens the menu. Commands: status, debug, edit, language auto/en/de/fr/es/ru, always on/off, health on/off, healthcolor red/green, power on/off, formname on/off, energy on/off, shiftmarks on/off, pips on/off, consumables on/off, nametags on/off, namesize 7-10, unlock, lock, scale N, gap N, vertical 0-100, compact on/off, opacity 10-100, theme wildshape/radiant/plain/smooth/forged, anim on/off (or glow/shift/shimmer/particles), preview moonkin/nightelf/tauren/skyborne/off, resto auto/on/off, balance auto/on/off, overlay on/off, mirrors on/off, test, showall, hide, show, reset."))
  end
  refreshMenu()
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("SPELLS_CHANGED")
pcall(f.RegisterEvent, f, "BAG_UPDATE_DELAYED")   -- 2.1.15: consumables
pcall(f.RegisterEvent, f, "WEAPON_ENCHANT_CHANGED")   -- 2026-12-19 [C]: an oil or stone put on, or worn off
pcall(f.RegisterEvent, f, "UPDATE_MACROS")   -- F step 2: a macro made, changed or deleted
pcall(f.RegisterEvent, f, "GET_ITEM_INFO_RECEIVED")   -- F step 2: an item's name, for its label, once the client has it
pcall(f.RegisterEvent, f, "TRAIT_CONFIG_UPDATED")   -- 2.1.9: talent changes (unknown events error)
f:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
pcall(f.RegisterUnitEvent, f, "UNIT_DISPLAYPOWER", "player")   -- the form's power, which can come after the form: the mana bar shows with it
f:RegisterEvent("PLAYER_TARGET_CHANGED")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:RegisterEvent("PLAYER_REGEN_DISABLED")
f:RegisterEvent("PLAYER_DEAD")
f:RegisterEvent("SPELL_UPDATE_COOLDOWN")
f:RegisterEvent("SPELL_ACTIVATION_OVERLAY_SHOW")
f:RegisterEvent("SPELL_ACTIVATION_OVERLAY_HIDE")
f:RegisterUnitEvent("UNIT_POWER_FREQUENT", "player")
pcall(f.RegisterUnitEvent, f, "UNIT_HEALTH", "player")      -- 2.4.6: the health bar
pcall(f.RegisterUnitEvent, f, "UNIT_MAXHEALTH", "player")
if hud.healUpdate then pcall(f.RegisterUnitEvent, f, "UNIT_HEAL_PREDICTION", "player") end   -- 2026-12-08: incoming heals
f:RegisterUnitEvent("UNIT_AURA", "player", "target")
f:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
f:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
f:SetScript("OnEvent", function(self, event, a1, a2, a3, a4)
  if event == "ADDON_LOADED" then
    if a1 ~= ADDON then return end
    DevilHUDDB = DevilHUDDB or {}
    hud.fresh, hud.account = next(DevilHUDDB) == nil, DevilHUDDB   -- DevilHUD_Guide.lua: a new player, and what is saved once an account
    db = DevilHUDDB
    for k, v in pairs(defaults) do if db[k] == nil then db[k] = v end end
    -- 2.4.6 dev builds kept health as one switch (db.health); it is per form now, so an off carries to every form
    if db.health == false then hud.setHealthAll(false) end
    db.health = nil
    db.theme = THEME_NAME[db.theme] or defaults.theme
    db.probe, db.diagnostics = nil, nil   -- 2.2.3: the debug recorders are gone; clear what older versions kept
    -- BUILD BAG (2026-12-20 [B]): the consumables were a row of the HUD for a day (installed for his look, never released):
    -- its place in the stack, its switch, its slots and what sat in it go, or an order naming it would reset the stack
    for f, S in pairs(db.sockets or {}) do
      if S.cons then
        local A = db.added and db.added[f]
        for _, k in pairs(S.cons) do if A and type(k) == "string" and k:find("^item:") then A[k] = nil end end
      end
      S.cons, S.consFill = nil, nil
      for _, k in ipairs({ "slots", "pfloat" }) do if S[k] then S[k].cons = nil; if not next(S[k]) then S[k] = nil end end end
      for i = #(S.order or {}), 1, -1 do if S.order[i] == "cons" then table.remove(S.order, i) end end
      if not next(S) then db.sockets[f] = nil end
    end
    for _, k in ipairs({ "added", "hidden", "ghost", "pieceHidden" }) do
      for f, A in pairs(db[k] or {}) do
        for key in pairs(A) do if key == "cons" or type(key) == "string" and key:find("^set:") then A[key] = nil end end
        if not next(A) then db[k][f] = nil end
      end
    end
    for _, k in ipairs({ "sockets", "added", "hidden", "ghost", "pieceHidden" }) do if db[k] and not next(db[k]) then db[k] = nil end end
    db.consSeen, db.gapCons = nil, nil
    LOC.setLang(db.lang); LOC.retext()   -- 2.4.10: the language (nil: the game's)
    self:UnregisterEvent("ADDON_LOADED")
    db.pipProbe = nil   -- (what the test builds logged)
    if type(db.tui) == "table" then for _, k in ipairs({ "leaveLog", "fightLog", "boxLog", "dropLog", "screened" }) do db.tui[k] = nil end end
    applyPosition()
    applyTheme(db.theme)
    if hud.hasEditLayout() then db.locked = true end   -- Unlock is out while an Edit layout is in use
    setLocked(db.locked)
    if not db.shown then hud:Hide() end
    return
  end
  if not db then return end
  if event == "UNIT_POWER_FREQUENT" then
    onManaChanged()
  elseif event == "UNIT_HEAL_PREDICTION" then
    hud.healUpdate()                                         -- 2026-12-08: the heal bar alone, no full redraw
    return
  elseif event == "UPDATE_SHAPESHIFT_FORM" or event == "UNIT_DISPLAYPOWER" then
    -- Troca imediata da barra e dos icones no mesmo frame do evento
    update()
    return
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    onCast(a3)
    onDebuffCast(a3)
    onSelfBuffCast(a2, a3)
    hud.onItemCast(a2, a3)   -- 2026-12-19 [C] (before the next line, which forgets who the cast was for)
    onInnervateCast(a2, a3)
    onSpellcast(a3)
    hud.onStackCast(a3)
    -- Responsividade de shapeshift: se a forma ja virou neste frame, atualiza a barra na hora
    if currentModeKey() ~= currentMode then update() end
    return
  elseif event == "UNIT_SPELLCAST_SENT" then
    onSpellSent(a2, a3)
    return
  elseif event == "UNIT_AURA" and a1 == "target" then
    onTargetAuraChanged()
    onTargetAura(a2)
  elseif event == "PLAYER_TARGET_CHANGED" then
    wipe(tracked); wipe(pending)
    hud.mirTarget()
  elseif event == "PLAYER_DEAD" then
    wipe(buffMemory)
    wipe(hud.itemMem)   -- 2026-12-19 [C]: what stays through a death (a flask, an oil) is read again
    wipe(castTimers)   -- 2.1.33, his: "a death ends combat so the timers should decay upon death"
    pendingCast = nil
  elseif event == "SPELL_ACTIVATION_OVERLAY_SHOW" or event == "SPELL_ACTIVATION_OVERLAY_HIDE" then
    -- If the client ever draws its own Clearcasting overlay, stand aside rather than
    -- drawing a second pair.
    local id = plain(a1)
    local name
    if id then pcall(function() name = C_Spell.GetSpellName(id) end) end
    if LOC.en(plain(name)) == "Clearcasting" then
      blizzardOwnsCC = (event == "SPELL_ACTIVATION_OVERLAY_SHOW")
      if blizzardOwnsCC then hideClearcasting() end
    end
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    if not E.userDefs["item:" .. tostring(plain(a1))] then return end   -- only an item of yours in a slot
    currentMode = nil
  elseif event == "UPDATE_MACROS" then
    currentMode = nil   -- F step 2: shown or not, its picture and name; Action bar mode lays out again (its text)
  elseif event == "BAG_UPDATE_DELAYED" then
    currentMode = nil   -- 2.1.15: a consumable gained or used up can add or drop its slot
  elseif event == "TRAIT_CONFIG_UPDATED" then
    hud.readTalents(); currentMode = nil
  elseif event == "PLAYER_ENTERING_WORLD" or event == "SPELLS_CHANGED" then
    scanSpellbook()
    hud.edit.scanExtras()   -- 2.5.0: the other spells the Add box offers
    hud.mirScanBook()
    hud.readTalents()
    currentMode = nil
    regen.last = nil
    if event == "PLAYER_ENTERING_WORLD" and not f.greeted then
      f.greeted = true
      say(T("v%s loaded. /devilhud unlock to move it, /devilhud test to see the Clearcasting brackets."):format(VERSION))
    end
  end
  update()
end)

-- 2.5.0: what Action bar mode (DevilHUD_Bar.lua, loaded after this file) reads and calls
-- 2.5.1 (2026-11-14 [C]): where its keys are set, in the game's own words for its menus (GlobalStrings), so a German
-- client reads its own menu names; the rest of the sentence is in Locales. His: "when i say bring things current i
-- meant this as well" (2.5.0 shipped Action bar mode's words in English).
hud.keysPath = function()
  -- 2.5.7: the keys' own section, titled by BINDING_HEADER_DEVILHUD (DevilHUD_Bar.lua; his "no i dont" on finding them)
  return ("%s > %s > %s"):format(GAMEMENU_OPTIONS or "Options", SETTINGS_KEYBINDINGS_LABEL or "Keybindings",
    BINDING_HEADER_DEVILHUD or "DevilHUD")
end
-- 2026-12-17 [B]: whether Action bar mode is on (a row's settings in Edit mode grey Keybinds... without it)
hud.barModeOn = function() return hud.bar and hud.bar.on() or false end

-- 2.5.7 (2026-12-09 [B]): Keybinds... (a row's settings in Edit mode). The game's own Keybindings page, scrolled to the keys'
-- section: Settings.OpenToCategory scrolls to the element of that name, and the section is named by
-- BINDING_HEADER_DEVILHUD (Blizzard_SettingsDefinitions_Frame\Keybindings.lua). The panel opens through the game's
-- own event (C_SettingsUtil.OpenSettingsPanel); not in combat, where the game refuses it.
hud.openKeys = function()
  if InCombatLockdown() then return false end
  local id = Settings and Settings.KEYBINDINGS_CATEGORY_ID
  if not (id and Settings.OpenToCategory) then return false end
  return (pcall(Settings.OpenToCategory, id, BINDING_HEADER_DEVILHUD))
end
hud.getDB = function() return db end
hud.WORD = "form"   -- DevilHUD_Guide.lua, built for every HUD: this one's displays are forms
hud.isKnown = function(n) return known[n] or false end
hud.rebuild = function() currentMode = nil; update() end
hud.slotFrames = function() return slots, rowSlots end
hud.relayRows = function()   -- the rows laid again where they stand (a form change reaching the buttons)
  local mode = MODES[hud.modeKey or "level"]
  if mode then hud.wsRelayout(hud.comboOn(mode)) end
end
hud.refreshMenu = function() refreshMenu() end
hud.quietly, hud.THEME_ORDER = quietly, THEME_ORDER   -- src\guide.lua: the setup window works by the menu's own commands
hud.BARS, hud.warnText = { hpBar, bar, manaBar, comboBar, hud.energyBar }, warnText   -- its Show me: what it draws round
hud.say = say
-- F (2026-12-18 [B], Class HUD's bar file): the form in now (its key), the pages (the forms, by hud.formMode
-- above), no utility row, and every form's key, for the pass that lays out each form ahead
hud.liveMode = function() return currentModeKey() end
-- another resolution, a window instead of the full screen, another UI scale: everything to its place on it (see hud.onScreen). A frame
-- after the event, when the screen has its new size; what the game locks in a fight goes at its end.
do
  local was, soon
  local function changed()
    soon = nil
    if not db then return end
    if not db.screen then hud.settle() end
    local w, h = hud.screenSize()
    local is = w .. "x" .. h
    if was == is then return end
    local first = was == nil
    was = is
    if first and (not db.screen or db.screen[1] == w and db.screen[2] == h) then return end   -- drawn for this one already
    currentMode = nil; update(); hud.applyLayout()
    if hud.tui and hud.tui.screen then hud.tui.screen() end
    if hud.cons and hud.cons.screen then hud.cons.screen() end
    local E = hud.edit
    if E and E.on then E.drawGrid(); E.fit() end
  end
  local w = CreateFrame("Frame")
  for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }) do pcall(w.RegisterEvent, w, e) end
  w:SetScript("OnEvent", function() if not soon then soon = true; C_Timer.After(0, changed) end end)
end
hud.barPaged = true
hud.noUtil = true
hud.modeList = function()
  if not hud.modeKeys then
    hud.modeKeys = {}
    for k in pairs(MODES) do hud.modeKeys[#hud.modeKeys + 1] = k end
    table.sort(hud.modeKeys)
  end
  return hud.modeKeys
end

hud:SetScript("OnUpdate", drawSpark)
C_Timer.NewTicker(0.5, update)
-- 2.5.3: range changes as you move and no event says so. Five times a second (Blizzard's bars' pace) each shown slot
-- asks again; only a change redraws.
C_Timer.NewTicker(0.2, function()
  if not hud:IsShown() then return end
  for i = 1, #activeSlots do
    local s = slots[i]
    if s and s.rangeDef and s:IsShown() and (hud.outOfRange(s.rangeDef) or nil) ~= s.rangeRed then update(); return end
  end
  for i = 1, #activeRow do
    local s = rowSlots[i]
    if s and s.rangeDef and s:IsShown() and (hud.outOfRange(s.rangeDef) or nil) ~= s.rangeRed then update(); return end
  end
end)

---------------------------------------------------------------------------------------------
-- Combo pips over the mob that holds your points (2.1.0). Built and signed off in the Feral
-- Helper 0.2.6-0.2.12 (2026-10-01, his "combo point visuals are vetted"), then moved here at
-- his ask: "the combo points tracker should be baked into devilhud as combo points are just
-- a part of the feral class and this has nothing to do with a rotation".
--   * the mob is the target of your last builder, by GUID; an empty pool clears it (not
--     within 1 s of a builder: the cast event arrives before the combo update). A finisher
--     does not clear it by itself: its cast succeeds even when the hit misses, is dodged or
--     parried, and then the points stay on the mob (his report, 2026-10-02: a missed Rip
--     wiped the pips); the pool reading 0 is what says they were spent
--   * 2.4.2: in dungeons the game hides every GUID (UnitGUID of the target and of each nameplate is
--     SECRET there: PipProbe, his party run 2026-10-10), so the mob is held as the nameplate
--     unit it had at the builder and let go when that nameplate is removed; plate tokens,
--     GetNamePlateForUnit("target") and UnitIsUnit all stayed plain in that run
--   * drawn on that mob's base nameplate (enemy nameplates on); Plater and ThreatPlates hang
--     their frames on the same base plate, and nothing here touches theirs
--   * a redrawn HD socket and jewel (media\CP_socket, CP_gem; WoWAddonDev\DevilHUD_Feral\dev\
--     art\make_combo_hd.py) after Blizzard's Interface\ComboFrame\ComboPoint (file 130973)
--   * the jewel ramps like the combo row, yellow at 1 to red at 5, step 5 Forever's deep red
--   * searched only while you hold points
---------------------------------------------------------------------------------------------
do
  -- 2026-12-18 [B], his: "we should move the floating combo points up a bit since its overlapping with icons above the
  -- mobs head ... about 20% of the floating combo points touch the buffs/debuffs of enemy mobs": 20% of the 23 px pips
  -- is ~5 px, so 10 -> 18 (8 up, a few px clear). His look at 18 (05:4x): "its still just barely clipping on the
  -- numbers above the icons now": 18 -> 26. Then his (05:5x): "can we make the pips recognize the icons underneath so
  -- they arent floating abnormally high otherwise?": the height is measured on every pass (P.place, below)
  local CP_K, CP_STEP = 1.95, 30
  local P = { BASE = 10, CLEAR = 8, FALLBACK = 26 }   -- the pips' height over the nameplate (P.place)
  local CP_SIZE = 12 * CP_K
  local PIP_RAMP = { { 1, 0.85, 0.2 }, { 1, 0.68, 0.15 }, { 1, 0.52, 0.1 }, { 1, 0.36, 0.1 }, { 0.9, 0.07, 0.07 } }
  local BUILDERS = { ["Claw"] = true, ["Shred"] = true, ["Rake"] = true, ["Ravage"] = true, ["Pounce"] = true }

  local pips = CreateFrame("Frame", "DevilHUDComboPips", UIParent)
  pips:SetSize(4 * CP_STEP + CP_SIZE, CP_SIZE)
  pips:SetFrameStrata("HIGH")
  pips.gems = {}
  for i = 1, 5 do
    local s = pips:CreateTexture(nil, "BACKGROUND")
    s:SetTexture(MEDIA .. "CP_socket")
    s:SetSize(CP_SIZE, CP_SIZE)
    s:SetPoint("TOPLEFT", (i - 1) * CP_STEP, 0)
    local g = pips:CreateTexture(nil, "ARTWORK")
    g:SetTexture(MEDIA .. "CP_gem")
    g:SetAllPoints(s)
    g:Hide()
    pips.gems[i] = g
    for _, t in ipairs({ s, g }) do   -- smooth when scaled, as Blizzard's own combo art
      if t.SetTexelSnappingBias then pcall(t.SetTexelSnappingBias, t, 0) end
      if t.SetSnapToPixelGrid then pcall(t.SetSnapToPixelGrid, t, false) end
    end
  end
  pips:Hide()

  -- 2026-12-18 [B], his (05:5x): "can we make the pips recognize the icons underneath so they arent floating abnormally
  -- high otherwise?". So the pips sit P.BASE (10, their height until 12-18) over a bare nameplate, and P.CLEAR over the
  -- highest auras on it. Where a nameplate draws its auras: Threat Plates' AuraContainers (plate.TPFrame.widgets.Auras:
  -- Buffs, Debuffs, CrowdControl; the game sizes each to its icons, an empty one to its few px of padding; his
  -- nameplates) and Blizzard's own lists (plate.UnitFrame.AurasFrame, an icon per child). P.CLEAR is 8: Threat Plates'
  -- duration numbers stand 6 px over their icon (its default: TOPRIGHT, +6), +2 clear.
  -- A read the game answers with a secret, or refuses (a hostile mob's auras can be secret), makes the pass blind: the
  -- pips then hang P.CLEAR over the aura frame that was highest at the last plain read (the game keeps it sized in
  -- combat too, so they follow its icons); with none yet, P.FALLBACK (26, the fixed height that cleared his at 05:4x).
  P.TP = { "BuffsAuraContainer", "DebuffsAuraContainer", "CrowdControlAuraContainer" }
  P.BZ = { "DebuffListFrame", "BuffListFrame" }
  -- a region's top (screen pixels) and height (its own units); false while it isn't drawn; nil when the game won't say
  function P.read(f)
    local v, t, h, s
    local ok = pcall(function()
      v = f:IsVisible()
      if v then t, h, s = f:GetTop(), f:GetHeight(), f:GetEffectiveScale() end
    end)
    if not ok or secret(v) then return nil end
    if not v then return false end
    t, h, s = plain(t), plain(h), plain(s)
    if not (t and h and s) then return nil end
    return t * s, h
  end
  -- what to measure on a plate, each { region, key }: a Threat Plates container itself (its icons are the game's own
  -- buttons, closed to add-ons while auras are secret), a Blizzard list by its icons (an empty list keeps its height)
  function P.frames(plate)
    local out = {}
    pcall(function()
      local w = plate.TPFrame and plate.TPFrame.widgets and plate.TPFrame.widgets.Auras
      for _, k in ipairs(w and P.TP or {}) do if w[k] then out[#out + 1] = { w[k], "tp " .. k } end end
      local a = plate.UnitFrame and plate.UnitFrame.AurasFrame
      for _, k in ipairs(a and P.BZ or {}) do
        local list = a[k]
        for _, c in ipairs(list and { list:GetChildren() } or {}) do out[#out + 1] = { c, "bz " .. k } end
      end
    end)
    return out
  end
  -- a key's frame on this plate (a Blizzard list for any of its icons)
  function P.byKey(plate, key)
    local f
    pcall(function()
      local src, k = key:match("^(%a+) (%a+)$")
      if src == "tp" then f = plate.TPFrame.widgets.Auras[k] else f = plate.UnitFrame.AurasFrame[k] end
    end)
    return f
  end
  function P.place(plate)
    pips:ClearAllPoints()
    local top = P.read(plate)
    local high, key, blind = nil, nil, (not top) and "plate unread" or nil
    if not blind then
      for _, e in ipairs(P.frames(plate)) do
        local t, h = P.read(e[1])
        if t == nil then blind = "auras unread"; break end
        if t and h > 10 and (not high or t > high) then high, key = t, e[2] end   -- 10: over an empty one's padding
      end
    end
    if not blind then
      if key then P.last = key end
      local s = 1
      pcall(function() s = plain(pips:GetEffectiveScale()) or 1 end)
      local rise = P.BASE
      if high then rise = math.max(rise, (high - top) / s + P.CLEAR) end
      pips:SetPoint("BOTTOM", plate, "TOP", 0, rise)
      return
    end
    local f = P.last and P.byKey(plate, P.last)
    if f and pcall(pips.SetPoint, pips, "BOTTOM", f, "TOP", 0, P.CLEAR) then return end
    pips:ClearAllPoints()
    pips:SetPoint("BOTTOM", plate, "TOP", 0, P.FALLBACK)
  end

  local owner, ownerToken, ownerAt   -- the mob's GUID, or its nameplate unit where GUIDs are secret
  local function targetGUID()
    local g
    pcall(function() g = UnitGUID("target") end)
    return plain(g)
  end
  local function targetPlateToken()
    local t
    pcall(function()
      local plate = C_NamePlate.GetNamePlateForUnit("target")
      t = plate and (plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit))
    end)
    return plain(t)
  end
  local function targetIsOwner()
    if owner then return targetGUID() == owner end
    local same
    if ownerToken then pcall(function() same = UnitIsUnit("target", ownerToken) end) end
    return plain(same) == true
  end
  local function pool()
    local a, b
    pcall(function() a = UnitPower("player", COMBO) end)
    pcall(function() if GetComboPoints then b = GetComboPoints("player", "target") end end)
    a, b = plain(a), plain(b)
    if a then return a end
    if b and targetIsOwner() then return b end
    return nil
  end
  local function ownerPlate()
    local found
    pcall(function()
      if not owner then found = C_NamePlate.GetNamePlateForUnit(ownerToken); return end
      for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
        local u = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
        if u and plain(UnitGUID(u)) == owner then found = plate; return end
      end
    end)
    return found
  end

  local function updatePips()
    if db and db.pips == false then pips:Hide(); return end   -- 2.4.6: the Floating combo points box
    if not owner and not ownerToken then pips:Hide(); return end
    local n = pool()
    if n == 0 and GetTime() - (ownerAt or 0) > 1.0 then owner, ownerToken = nil, nil end
    if not n or n <= 0 then pips:Hide(); return end
    local plate = ownerPlate()
    if not plate then pips:Hide(); return end
    P.place(plate)
    local c = PIP_RAMP[math.min(5, n)]
    for i = 1, 5 do
      local g = pips.gems[i]
      if i <= n then g:SetVertexColor(c[1], c[2], c[3]); g:Show() else g:Hide() end
    end
    pips:Show()
  end

  local ev = CreateFrame("Frame")
  ev:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
  ev:RegisterEvent("NAME_PLATE_UNIT_REMOVED")   -- the plate a dungeon mob was held by is gone
  ev:SetScript("OnEvent", function(_, event, unit, _, spellID)
    if event == "NAME_PLATE_UNIT_REMOVED" then
      if ownerToken and plain(unit) == ownerToken then ownerToken = nil; updatePips() end
      return
    end
    local name = spellNameOf(spellID)
    if name and BUILDERS[name] then
      owner, ownerAt = targetGUID(), GetTime()
      ownerToken = not owner and targetPlateToken() or nil
    end
    updatePips()
  end)
  C_Timer.NewTicker(0.1, function() if owner or ownerToken then updatePips() end end)
end
