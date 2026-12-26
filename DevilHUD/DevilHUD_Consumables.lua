-- DevilHUD: the consumables bag. Built by ClassHUD\dev\build.py from src\consumables.lua as DevilHUD_Consumables.lua.
--
-- BUILD BAG (2026-12-20 [B]), his, at the row this replaces: "Consumable container should be a 3 wide 4 high container
-- more akin to a bag than a bar." and "It would be removed from the hud as well since this is tertiary not a mana potion
-- or something used in combat typically. Its more of an inventory monitor". The look is his pick of two drawn side by side
-- (dev\cons_bag\consumables_bag_looks.png): the game's own window.
--   - A window of its own, off until you turn it on (the menu's Show Consumables, /devilhud consumables on|off; its X
--     turns it off), at one place on screen for every spec and form. It doesn't move, scale, fade or hide with the HUD.
--   - As big as what is in it, 3 wide and up to 4 high, its title bar staying where it is (his, at the first build: "Make the
--     bag dynamically scale to the number of icons (no empty boxes)").
--   - Its icons wear the HUD's frame, the theme's (his: "Smooth the icons out (currently they look jagged and out of place)").
--   - A monitor: its buff on you = the picture and the time left; some in your bags = in colour, a cooldown's sweep over it;
--     none = gray and see-through (C.draw; the HUD's own item slots keep hud.showItem's rule). How many you have is at its bottom right, but for a buff's time (his: "We should have a counter next to the
--     items on the bottom right"): "Make 0 red. 2 or less is yellow 3+ is white", where the HUD's own slots leave none and a running buff bare. 
--   - Click an icon: what can take its place, the strongest first, and Remove (his, 2026-12-23: "a savvy system would be having the
--     alternatives tiered. like i can right click winterfall firewater with its respective replacements or remove it"; right-click was
--     taken by using it, so it is the left click, which did nothing; in Edit mode, where nothing is used, the right one too). See C.alts.
--   - The "+" after the last icon adds one: a click lists the consumables you carry, what was in here before and the spec's suggestions that
--     aren't in it (his, 2026-12-24: "we should make the slots clickable and thats how you add new icons in addition to dragging from the
--     inventory"). It shows while the mouse is on the window, so the bag still has no empty boxes otherwise; not in a fight; in a bag with
--     nothing in it, always. See C.offer.
--   - Right-click an icon uses it, Shift-click takes it out (his, 2026-12-23: "add right click use to the consumable icons. shift left
--     click to remove an icon. ... this is an inventory display so behaving like the inventory is ok"). See "Using what is in it".
--   - Each spec has its own contents, first its suggested Basic set: the druid's too, by talents, whatever form (his, 2026-12-23:
--     "Consumables container should be a bit more permemant. Using your actual spec. Druid is the nuance in this situation"). Drag an item from your bags onto the window, or
--     onto an icon to put it there; Shift-click an icon to take it out; drag an icon onto another and the two trade
--     places. Right-click the title: the suggested sets, your saved loadouts (see C.loadouts), and the consumables you carry or had in here before.
--   - On its title bar, the lowest durability of what you wear, in percent (his: "lowest durability of equipped items? have it
--     live as a % tracker in the header of consumables"). From 10% down a soft light breathes
--     behind it, and round a repair bot in here that you could use now (his: "at 10% make it have a faint glow/shimmer so its
--     more obvious and if they have a repair bot in the container highlight it as well").
--   - Edit mode shows it, on or off, with a box to click (his: "Lets make the container interactable in the edit menu where
--     you can adjust its transparency"): Show, Opacity, the two Fill buttons, Reset. Opacity is the whole window's, its
--     icons and number with it, as Size is. His, 2026-12-22: "Opacity sliders on things like consumables or the action bar should
--     affect the opacity of anything that resides within them ie icons. when an icon is in that container it inherits the
--     containers properties same with size". (Before, only the window behind the icons faded.)
--   - It stays up in a fight. (It closed for one until 2026-12-22, by the rule for windows that aren't for combat; his: "the
--     consumables container disappears in combat". It is a part of the HUD he places, not a menu.)
--
-- Saved: db.cons = { on = true, left =, top = (its top left corner from the screen's centre), alpha = the
-- window's (nil: solid), spec = (a druid's, last read), items = { [spec] =
-- { { item IDs, best first }, ... } }, seen = { [item ID] = true } }

local hud = _G["DevilHUDFrame"]
if not hud then return end   -- Class HUD stepped aside (the class's own HUD is loaded), or no file for this class

local SLOTS, COLS, SIZE, GAP = 12, 3, 42, 5   -- GAP: 1 between two icons' frames, as round them. 42: three across leave the title bar room for the title in every language and "100%"
-- From the window's edges to the icons. Its own frame ends 1 in from the left, 3 from the right, 21 from the top (the title bar) and 2
-- from the bottom (measured on his screen), so these leave 1 between it and the icons' frames (2 out) on each side (his: "we want a
-- tight fit. 1 unit above no buffer space").
local LEFT, RIGHT, HEAD, PAD = 4, 6, 24, 5
local LOW, BREATH = 10, 1.8   -- the percent it glows from; seconds a breath, the combo bar's
-- what calls a repairer (Forever 1.60.1.71542, by use spell): Field Repair Bot 74A, Repair Bot (by a campfire), Portable Repair Bot
local REPAIRS = { [18232] = true, [279949] = true, [287961] = true }
local C = {}
hud.cons = C
local E, LOC = hud.edit, hud.LOC
local function T(s) return LOC.T(s) end
local secret = issecretvalue or function() return false end
local function plain(v) if secret(v) or v == nil then return nil end return v end

local function saved()
  local db = hud.getDB()
  if not db then return {} end
  db.cons = db.cons or {}
  return db.cons
end
-- In a fight the use buttons are as they were set when it began (the game's rule), and what they hold is what is shown (U.set), so an
-- icon never uses something else than it shows. Nothing goes in or out until it ends.
local U = {}
C.use = U
local function locked() return InCombatLockdown() and U.h ~= nil and U.h:IsShown() end
local function refused() if locked() then hud.say(T("not in combat.")); return true end end
-- The druid's spec, by where the talent points are: Forever's druid tree has Balance, Feral and Restoration side by side (posX 1020-2820,
-- 5020-6820, 9080-10880 in 1.60.1.71309), as hud.specFromTrees has it for the other classes. (The HUD itself goes by the form.) Not
-- read yet, or no point spent (between two talent sets): the last one known; a druid with none ever, Feral.
local druidSpec, unread, spec = nil, true, nil
do
  local SPECS = { "balance", "feral", "healer" }
  function druidSpec()
    local db = hud.getDB()
    local kept = db and db.cons
    spec = spec or kept and kept.spec
    if unread and not InCombatLockdown() then
      local big
      unread = not pcall(function()
        local cfg = plain(C_SpecializationInfo.GetCombatConfigIDForSpecGroup(C_SpecializationInfo.GetActiveSpecGroup()))
        for _, tree in ipairs(C_Traits.GetConfigInfo(cfg).treeIDs) do
          local t = { n = 0, spent = {} }
          for _, node in ipairs(C_Traits.GetTreeNodes(tree)) do
            local i = C_Traits.GetNodeInfo(cfg, node)
            local x, rank = i and plain(i.posX), i and plain(i.currentRank)
            if x then
              t.n, t.lo, t.hi = t.n + 1, math.min(t.lo or x, x), math.max(t.hi or x, x)
              if rank and rank > 0 then t.spent[#t.spent + 1] = { x, rank } end
            end
          end
          if t.lo and (not big or t.n > big.n) then big = t end
        end
      end)
      if big then
        local pts = { balance = 0, feral = 0, healer = 0 }
        for _, r in ipairs(big.spent) do
          local k = SPECS[math.min(3, math.floor((r[1] - big.lo) * 3 / (big.hi - big.lo + 1)) + 1)]
          pts[k] = pts[k] + r[2]
        end
        for _, k in ipairs(SPECS) do if pts[k] > (pts[spec] or 0) then spec = k end end   -- (a tie: as it was)
      end
      if kept then kept.spec = spec end
    end
    return spec or "feral"
  end
  if hud.CLASS ~= "DRUID" then druidSpec = nil end
end
-- whose contents: your spec's, or the one Edit mode shows (not a druid's: it shows forms)
local function live()
  if druidSpec then return druidSpec() end
  return hud.liveMode()
end
local function drawn()
  if druidSpec then return live() end
  return E.on and E.form or live()
end
C.spec = live
function C.on()
  local db = hud.getDB()
  return db and db.cons and db.cons.on or false
end

---------------------------------------------------------------------------------------------
-- What is in it.
---------------------------------------------------------------------------------------------
local defs = setmetatable({}, { __mode = "k" })   -- a slot's saved list -> the item slot hud.showItem draws
local function defOf(ids)
  if not defs[ids] then defs[ids] = { kind = "item", ids = ids, user = "bag" } end
  return defs[ids]
end
-- a spec's suggested set, "basic" or "bis" (Best in Slot); nil where there is none (the druid's "level")
function C.set(form, which)
  if form == "feral" then form = "cat" end
  local c = hud.CONS_SETS and hud.CONS_SETS[hud.CLASS]
  return c and c[form] and c[form][which]
end
-- what it holds in the spec you're in. One never filled gets its Basic set (his, 2026-12-19: "just start filled
-- with spec suggestions"); one you emptied stays empty.
function C.items()
  if locked() then return U.set end
  local s, form = saved(), drawn()
  s.items = s.items or {}
  if not s.items[form] then
    s.items[form] = {}
    C.fill("basic")
  end
  return s.items[form]
end
function C.fill(which, form)   -- form: a feral druid's, "cat" or "bear"
  if refused() then return end
  local t, set = C.items(), C.set(form or drawn(), which)
  if not set then return end
  for i = 1, SLOTS do
    C.saw(t[i])
    t[i] = set[i] and { unpack(set[i]) } or nil
  end
  U.dirty = true
  C.paint()
end
-- the suggested sets to fill it with: { the button's words, "basic" or "bis", whose }
C.FILLS = { { "Fill with Basic", "basic" }, { "Fill with Best in Slot", "bis" } }
C.FERAL = { { "Cat: Basic", "basic", "cat" }, { "Cat: Best in Slot", "bis", "cat" }, { "Bear: Basic", "basic", "bear" }, { "Bear: Best in Slot", "bis", "bear" } }
function C.fills()
  if drawn() == "feral" then return C.FERAL end
  return C.set(drawn(), "basic") and C.FILLS or {}
end
---------------------------------------------------------------------------------------------
-- Loadouts (his, 2026-12-23: "We should allow people to save their loadouts though if they so desire"): what is in the bag, kept under a
-- name, one list for all the class's specs: { { name =, items = }, ... } in the order they were saved. Loading one puts a copy in the
-- bag of the spec you are in; what you change after that is not saved until you save it again (the same name: over the old one).
---------------------------------------------------------------------------------------------
function C.loadouts() return saved().loadouts or {} end
local function copyOf(t)
  local out = {}
  for i, ids in ipairs(t) do out[i] = { unpack(ids) } end
  return out
end
local function written(t)
  local s = {}
  for i, ids in ipairs(t) do s[i] = table.concat(ids, ",") end
  return table.concat(s, ";")
end
-- the one that is in the bag now, as it was saved
function C.loaded()
  local now = written(C.items())
  for i, l in ipairs(C.loadouts()) do if written(l.items) == now then return i, l.name end end
end
function C.save(name)   -- false: no name
  name = strtrim((name or ""):gsub("|", ""))
  if name == "" then return false end
  local s, l = saved(), nil
  s.loadouts = s.loadouts or {}
  for _, o in ipairs(s.loadouts) do if o.name:lower() == name:lower() then l = o end end
  if not l then l = {}; s.loadouts[#s.loadouts + 1] = l end
  l.name, l.items = name, copyOf(C.items())
  hud.say(T("Loadout \"%s\" saved."):format(name))
  return true
end
function C.load(l)
  if refused() then return end
  local t = C.items()
  for i = SLOTS, 1, -1 do C.saw(t[i]); t[i] = nil end
  for i, ids in ipairs(copyOf(l.items)) do t[i] = ids end
  U.dirty = true
  C.paint()
end
function C.delete(l)
  local s = saved()
  for i, o in ipairs(s.loadouts or {}) do if o == l then table.remove(s.loadouts, i); break end end
  if s.loadouts and #s.loadouts == 0 then s.loadouts = nil end
end
-- his, 2026-12-23: "give an "are you sure" when deleting a loadout y/n"
local SURE = "DEVILHUD_LOADOUT_DELETE"
function C.askDelete(l)
  StaticPopupDialogs[SURE] = StaticPopupDialogs[SURE] or {
    button1 = YES or "Yes", button2 = NO or "No",
    OnAccept = function(_, which) C.delete(which) end,
    OnShow = function(self) self:SetFrameStrata("FULLSCREEN_DIALOG") end,   -- (as the name's popup, below)
    OnHide = function(self) self:SetFrameStrata("DIALOG") end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  }
  StaticPopupDialogs[SURE].text = T("Delete the loadout \"%s\"?")
  StaticPopup_Show(SURE, l.name, nil, l)
end
-- the name, asked for in the game's own popup; the one that is loaded is offered
local ASK = "DEVILHUD_LOADOUT"
function C.saveAs()
  if refused() then return end
  local function box(d) return d.GetEditBox and d:GetEditBox() or d.EditBox or d.editBox end
  StaticPopupDialogs[ASK] = StaticPopupDialogs[ASK] or {
    button1 = SAVE or "Save", button2 = CANCEL or "Cancel", hasEditBox = true, maxLetters = 24, editBoxWidth = 200,
    OnAccept = function(self) return not C.save(box(self):GetText()) end,   -- (true: it stays open)
    EditBoxOnEnterPressed = function(self) if C.save(self:GetText()) then self:GetParent():Hide() end end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    -- over Edit mode's window; the popup frames are shared, so the strata goes back after
    OnShow = function(self)
      self:SetFrameStrata("FULLSCREEN_DIALOG")
      local b, _, name = box(self), C.loaded()
      b:SetText(name or ""); b:HighlightText(); b:SetFocus()
    end,
    OnHide = function(self) self:SetFrameStrata("DIALOG") end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  }
  StaticPopupDialogs[ASK].text = T("Name this loadout:")
  StaticPopup_Show(ASK)
end

---------------------------------------------------------------------------------------------
-- What can take an icon's place: first the ones his approved sets put in one slot with it ("one buff, or can't stack", best first), then
-- everything that raises the same thing, the most first (C.ALTS, from the client's own tables).
---------------------------------------------------------------------------------------------
-- ALTS{ written by dev\consumables\gen_cons_alts.py
C.ALTS = {
  "13452:46 250328:55 9187:38 250350:55* 10309:55 8949:27 4425:40 4546:0 1477:25 3390:18 3012:10 2457:2",   -- agility
  "250329:55* 13445:43 8951:29 10305:45 4421:30 3389:16 1478:15 3013:1 1177:0 5997:1",   -- armor
  "12460:0 12820:45 246948:45",   -- attack
  "8410:0 8411:0 8412:0 8423:0 8424:0",   -- cocktail
  "18284:0 227286:0 21151:0 17048:0 18269:0",   -- drink
  "13510:50 13511:50 13512:50 13513:50 274273:55 274274:55 274275:55 274276:55 13506:50",   -- flask
  "250069:45 250072:45 12212:35 18045:35 3728:25 13851:25 20074:25 1017:15 3664:15 3727:15 12209:15 2684:5 3662:5 2680:1",   -- food agility
  "13934:45 13927:35 13932:35 8364:25 4592:5 787:1 6290:1",   -- food attack
  "13928:35 13929:35",   -- food crit
  "249870:45 249869:35 249868:25 249867:15 249866:5 249865:1",   -- food healing
  "250066:45 250067:45 250075:45 18254:35 250076:35 4457:25 12216:25 250073:25 12210:15 1082:5 2683:5 250077:5 263512:5 2682:1 5477:1 12224:1 250079:1",   -- food intellect
  "13933:45 13935:45 6887:35 13931:35 21217:30 274971:25 21072:10 5095:5",   -- food spell
  "249876:45 249875:35 249874:25 249873:15 249872:5 249871:1",   -- food spirit
  "21023:45 250068:45 250081:45 16971:40 12218:35 16766:35 17222:35 6038:25 12215:25 250078:25 3665:15 3666:15 3729:15 5527:15 12214:15 5479:5 5526:5 12213:5 250080:5 263509:5 17197:1 17198:1 7806:1 7807:1 7808:1 3663:1 5472:1 5474:1 5525:1 6888:1 11584:0",   -- food stamina
  "20452:45 250070:45 250071:45 250065:35 250074:25 274976:25 2685:15 5480:15 724:5 2687:5 3220:5 3726:5 2681:1 2888:1 6890:1",   -- food strength
  "9421:48 15723:50 5510:36 18839:35 14894:0 5509:24 11952:45* 5511:12 5512:1 5205:5 255663:0*",   -- heal
  "22239:0 23211:1 250333:55 250332:45 250331:25 250330:5",   -- healing
  "250329:55 250335:55 250334:45 3825:25 4953:0 2458:2",   -- health
  "20004:53 3826:26 250336:55 3388:15 3382:1",   -- health5
  "277500:46 277501:46 277502:46 277503:46 277494:25 277495:25 277496:25 277497:25 277498:25 277485:16 277486:16 277487:16 277488:16 277489:16 274947:5 275067:5",   -- imbue
  "250328:55* 250337:55 9179:37 13447:38 10308:50 4419:35 277493:25 250354:45 2290:20 250353:25 277483:16 955:5 3383:10 275069:5",   -- intellect
  "15723:50* 14894:0* 20520:0 18841:41 12662:0 8008:58 8007:48 5513:38 11952:45 5514:23 255663:0",   -- mana
  "250341:55 20007:40 250336:55* 250340:25 250339:5",   -- mana5
  "20748:45 20747:40 20745:20",   -- manaoil
  "20749:45 23123:50 20750:40 3829:30 20746:30 3824:24 20744:5",   -- oil
  "8928:60 20844:60 10922:56 8985:54 8927:52 9186:52 3776:50 10921:48 8984:46 8926:44 10920:40 2893:38 6951:38 6950:36 10918:32 2892:30 6949:28 5237:24 3775:20 6947:20",   -- poison
  "13456:48 6050:28",   -- potion absorb16
  "13460:48 6051:10",   -- potion absorb2
  "13459:48 6048:17",   -- potion absorb32
  "13457:48 6049:23",   -- potion absorb4
  "13458:48 6052:28",   -- potion absorb8
  "13455:46 4623:33",   -- potion armor
  "250943:55 250942:45 250941:35 250940:25 250939:15 250938:5",   -- potion attack
  "13446:45 17348:45 3928:35 9144:35 17349:35 1710:21 929:12 4596:5 858:3 118:1",   -- potion heal
  "250949:55 250948:45 250947:35 250946:25 250945:15 250944:5",   -- potion healing
  "13444:49 18253:50 13443:41 17351:45 274935:35 6149:31 17352:35 3827:22 3385:14 2455:5 3087:0 2456:5",   -- potion mana
  "13442:46 5633:25 5631:4",   -- potion power1
  "250937:55 250936:45 250935:35 250934:25 250933:15 250932:5",   -- potion spell
  "13454:47 22238:0 23326:1 9155:37 250342:25",   -- spell
  "250338:55 250348:55 13447:38* 250347:55 10306:45 4424:30 250346:45 1712:15 250345:25 1181:1 250344:5",   -- spirit
  "13453:45* 10307:50 4422:35 23164:0 1711:20 1180:5 23196:1 1262:0 23195:1 23194:1",   -- stamina
  "18262:50 23122:50 12404:35 12643:35 7964:25 7965:25 2871:15 3241:15 2863:5 3240:5 2862:1 3239:1",   -- stone
  "12451:0 250351:55 9206:48 13453:45 250350:55 10310:55 4426:40 250349:45 2289:25 3391:20 6662:8 954:10 4952:0 2454:1",   -- strength
  "20079:55 20080:55 20081:55",   -- zanza
}
-- ALTS}
local groupOf   -- item -> the group it is mainly for, as { { id, level }, ... }; read from the lines above at the first need
local function group(id)
  if not groupOf then
    groupOf = {}
    for _, line in ipairs(C.ALTS) do
      local g = {}
      for item, level, also in line:gmatch("(%d+):(%d+)(%*?)") do
        g[#g + 1] = { tonumber(item), tonumber(level) }
        if also == "" then groupOf[tonumber(item)] = g end
      end
    end
  end
  return groupOf[id]
end
local function levelOf(id) for _, e in ipairs(group(id) or {}) do if e[1] == id then return e[2] end end return 0 end   -- to use it
local MOST = 8   -- as many as are listed, but for what you carry
-- icon i's list: { { id =, have = how many you carry, now = it is the one shown }, ... }. Not what another icon holds already, nor what your
-- level can't use yet, unless you carry it.
function C.alts(i)
  local ids, out, seen = C.items()[i], {}, {}
  if not ids then return out end
  local level = plain(UnitLevel("player")) or 60
  local _, now = hud.itemInfo(defOf(ids))
  now = now or ids[1]
  for j, other in ipairs(C.items()) do if j ~= i then for _, id in ipairs(other) do seen[id] = true end end end
  local function put(id, needs)
    if seen[id] then return end
    local have = hud.itemInfo({ ids = { id } })
    if id ~= now and have == 0 and (#out >= MOST or needs > level) then return end
    seen[id] = true
    out[#out + 1] = { id = id, have = have, now = id == now }
  end
  if not group(now) then put(now, 0) end   -- one of your own the tables have nothing like
  local form = drawn()
  for _, set in ipairs({ C.set(form, "bis") or {}, C.set(form, "basic") or {}, form == "feral" and C.set("bear", "bis") or {} }) do
    for _, slot in ipairs(set) do
      local with
      for _, id in ipairs(slot) do for _, mine in ipairs(ids) do with = with or id == mine end end
      if with then for _, id in ipairs(slot) do put(id, levelOf(id)) end end
    end
  end
  for _, id in ipairs(ids) do for _, e in ipairs(group(id) or {}) do put(e[1], e[2]) end end
  return out
end
-- item id alone in icon i's place
function C.replace(i, id)
  if refused() then return end
  local t = C.items()
  if not t[i] or C.find(id) and C.find(id) ~= i then return end
  C.saw(t[i])
  t[i] = { id }
  C.saw(t[i])
  U.dirty = true
  C.paint()
end
local function named(id) return plain(C_Item.GetItemNameByID(id)) end
-- a name the client hasn't loaded yet is asked for (at the tooltip already: tip) and waited for once: false, and retry a moment later
local function gotNames(list, again, retry)
  local all = true
  for _, e in ipairs(again and {} or list) do if not named(e.id) then C_Item.RequestLoadItemDataByID(e.id); all = false end end
  if not all then C_Timer.After(0.25, retry) end
  return all
end
-- a menu's line for an item: its picture, its name and how many you carry (none: gray)
local function row(root, e, tail, fn)
  local name = named(e.id)
  if not name then return end
  local s = ("|T%s:16:16:0:0:64:64:5:59:5:59|t %s"):format(tostring(plain(C_Item.GetItemIconByID(e.id)) or 134400),
    e.have > 0 and ("%s (%d)"):format(name, e.have) or "|cff909090" .. name .. "|r")
  local b = root:CreateButton(s .. tail, fn)
  if b and b.SetTooltip then b:SetTooltip(function(tt) tt:SetItemByID(e.id) end) end
end
-- the menu of icon c
function C.pick(c, again)
  local ids = C.items()[c.i]
  if refused() or not ids or not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  local list = C.alts(c.i)
  if not gotNames(list, again, function() C.pick(c, true) end) then return end
  GameTooltip:Hide()
  MenuUtil.CreateContextMenu(c, function(_, root)
    for _, e in ipairs(list) do
      row(root, e, e.now and " |TInterface\\Buttons\\UI-CheckBox-Check:16:16|t" or "", function()
        if C.items()[c.i] == ids and not (e.now and #ids == 1) then C.replace(c.i, e.id) end
      end)
    end
    if root.CreateDivider then root:CreateDivider() end
    root:CreateButton(type(_G.REMOVE) == "string" and _G.REMOVE or "Remove", function() if C.items()[c.i] == ids then C.take(c.i) end end)
  end)
end
-- a consumable that was in here once stays on the title's list and the "+"'s, used up or not
function C.saw(ids)
  local s = saved()
  for _, id in ipairs(ids or {}) do s.seen = s.seen or {}; s.seen[id] = true end
end
-- put in at place i (the end without one), the rest moving up one; an item that is in here already moves there
function C.add(id, i, like)   -- like: the suggested set's slot it is from, all the items that count there
  if refused() then return end
  local t, at = C.items(), C.find(id)
  local ids = at and table.remove(t, at) or like and { unpack(like) } or { id }
  if #t >= SLOTS then hud.say(T("The Consumables bag is full. Shift-click an icon to take it out.")); return end
  table.insert(t, math.min(i or SLOTS, #t + 1), ids)
  C.saw(ids)
  U.dirty = true
  C.paint()
  return true
end
function C.take(i)
  if refused() then return end
  C.saw(table.remove(C.items(), i))
  U.dirty = true
  C.paint()
end
function C.swap(a, b)
  local t = C.items()
  t[a], t[b] = t[b], t[a]
  U.dirty = true
  C.paint()
end
function C.find(id)
  for i, ids in pairs(C.items()) do
    for _, x in ipairs(ids) do if x == id then return i end end
  end
end
-- The picture as the HUD's rule has it, for a small slot: the art smoothed as it shrinks (the client's own way skips every other dot
-- of it: rough; his: "kind of scuffed"). Its three looks are his, 2026-12-23: "transparent gray = 0 items like normal, count can stay
-- red, items in the inventory then color the icon. if its active its solid with its buff timer on it or overtaking it since they
-- wouldnt need to click another one sooner". So gray says one thing here, none left (the whole slot see-through, frame and all); one on
-- cooldown keeps its colour under the sweep; a buff on you is the plain picture and its time, no sweep over it and no count (the
-- two ran into each other at this size), some left or not.
local NONE = 0.25   -- (0.35, the HUD's own for none, hardly showed as a change here; at 0.2 the picture is hard to make out)
function C.draw(c)
  local s = c.slot
  local active = hud.showItem(s, s.def)
  if c.tex ~= s.itemTex then c.tex = s.itemTex; s.icon:SetTexture(c.tex, nil, nil, "LINEAR") end
  local n = hud.itemInfo(s.def)
  local a = (active or n > 0) and 1 or NONE
  s.icon:SetDesaturated(a < 1)
  s.icon:SetAlpha(a); s:SetAlpha(1)
  s.back:SetAlpha(a); s.edge:SetAlpha(a); s.frame:SetAlpha(a)
  s.cd:SetDrawSwipe(not active)
  s.count:SetText(active and "" or n)
  if n == 0 then s.count:SetTextColor(1, 0.25, 0.25)   -- the durability number's red
  elseif n <= 2 then s.count:SetTextColor(1, 0.85, 0.1)
  else s.count:SetTextColor(1, 1, 1) end
end
-- what the cursor holds, let go on icon i or elsewhere on the window
function C.drop(i)
  local kind, id = GetCursorInfo()
  if not kind then return end
  id = plain(id)
  if kind ~= "item" or type(id) ~= "number" then hud.say(T("Only items go in the Consumables bag.")); return end
  if C.add(id, i) then ClearCursor() end
end
-- a consumable: of that class to the game, or in the replacements' tables (the Jujus are quest items to the game, Mana Agate armor). What a
-- player drags in may be anything; the lists offer only these (his, 2026-12-24: 'For some reason "gem of the fifth khan" is on there').
local function consumable(id)
  local ok, _, _, _, _, _, class = pcall(C_Item.GetItemInfoInstant, id)
  class = ok and plain(class) or nil
  return class == nil or class == 0 or group(id) ~= nil
end
-- the consumables in your bags and those that were in here before, less what is in here now, by name
function C.candidates()
  local ids, out = {}, {}
  for bag = 0, tonumber(NUM_BAG_SLOTS) or 4 do
    for slot = 1, plain(C_Container.GetContainerNumSlots(bag)) or 0 do
      local id = plain(C_Container.GetContainerItemID(bag, slot))
      if id and plain(C_Item.IsConsumableItem(id)) then ids[id] = true end
    end
  end
  for id in pairs(saved().seen or {}) do ids[id] = true end
  for id in pairs(ids) do
    local name = not C.find(id) and consumable(id) and plain(C_Item.GetItemNameByID(id))
    if name then out[#out + 1] = { id = id, name = name } end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end
-- what can go in: the consumables you carry, then what was in here before (each { id =, name =, have = }); and the suggested sets' slots with
-- nothing of theirs in here or among those, less what your level can't use yet ({ id =, like = the slot's items, have = })
function C.offers()
  local mine, old, more, seen = {}, {}, {}, {}
  for _, e in ipairs(C.candidates()) do
    e.have = hud.itemInfo({ ids = { e.id } })
    table.insert(e.have > 0 and mine or old, e)
    seen[e.id] = true
  end
  for _, e in ipairs(old) do mine[#mine + 1] = e end
  local form, level = drawn(), plain(UnitLevel("player")) or 60
  local bear = form == "feral" and "bear" or nil   -- (the druid's Feral: the cat's sets, then the bear's)
  for _, set in ipairs({ C.set(form, "basic") or {}, C.set(form, "bis") or {}, bear and C.set(bear, "basic") or {}, bear and C.set(bear, "bis") or {} }) do
    for _, like in ipairs(set) do
      local held, id
      for _, x in ipairs(like) do
        held = held or seen[x] or C.find(x)
        if not id and levelOf(x) <= level then id = x end
      end
      if id and not held then
        local n, best = hud.itemInfo({ ids = like })
        more[#more + 1] = { id = n > 0 and best or id, like = like, have = n }
        for _, x in ipairs(like) do seen[x] = true end
      end
    end
  end
  return mine, more
end
function C.offer(again)
  if refused() or #C.items() >= SLOTS or not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  local mine, more = C.offers()
  if not gotNames(more, again, function() C.offer(true) end) then return end
  GameTooltip:Hide()
  MenuUtil.CreateContextMenu(C.frame, function(_, root)
    root:CreateTitle(#mine + #more > 0 and T("Add to the bag") or T("Drag an item here from your bags."))
    for _, e in ipairs(mine) do row(root, e, "", function() C.add(e.id) end) end
    if #more > 0 then root:CreateTitle(T("Suggested")) end
    for _, e in ipairs(more) do row(root, e, "", function() C.add(e.id, nil, e.like) end) end
    if root.SetScrollMode then root:SetScrollMode(400) end
  end)
end

---------------------------------------------------------------------------------------------
-- The window.
---------------------------------------------------------------------------------------------
-- the most worn thing you wear: its durability in percent (1 for less, 0 is broken) and its slot; nil: nothing on wears out
local function worn()
  local low, at
  for slot = 1, 18 do
    local cur, max = GetInventoryItemDurability(slot)
    cur, max = plain(cur), plain(max)
    if cur and max and max > 0 and (not low or cur * 100 / max < low) then low, at = cur * 100 / max, slot end
  end
  if low then return low > 0 and math.max(1, math.floor(low)) or 0, at end
end
local function paintWorn(f)
  local pct, name = worn(), T("Consumables")
  if pct == f.pct and name == f.named then return end
  f.pct, f.named = pct, name
  f.title:SetText(name)
  f.low = pct ~= nil and pct <= LOW
  f.wornGlow:SetShown(f.low)
  -- the title in what the X and the widest number leave it, smaller if the game would cut it
  f.worn:SetText(pct and "100%" or "")
  f.title:SetWidth(f:GetWidth() - 34 - (pct and (plain(f.worn:GetStringWidth()) or 29) + 2 or 0))
  for k = 20, 14, -1 do
    f.title:SetTextScale(k / 20)
    if not f.title:IsTruncated() then break end
  end
  f.worn:SetText(pct and pct .. "%" or "")
  if f.low then f.worn:SetTextColor(1, 0.7, 0.6)   -- paler than the light behind it
  elseif pct and pct <= 20 then f.worn:SetTextColor(1, 0.25, 0.25)
  elseif pct and pct <= 50 then f.worn:SetTextColor(1, 0.6, 0.1)
  else f.worn:SetTextColor(1, 1, 1) end
end
-- Edit mode's Opacity, 0.1 to 1 (as the HUD's own: never quite gone)
function C.opacity() return math.max(0.1, math.min(1, tonumber(saved().alpha) or 1)) end
-- a soft light in the HUD's own art: Smooth_Glow round an icon, Smooth_Ant (an oval) behind the number
local function light(parent, art, layer, sub)
  local t = parent:CreateTexture(nil, layer, nil, sub)
  t:SetTexture("Interface\\AddOns\\DevilHUD\\media\\" .. art)
  t:SetBlendMode("ADD"); t:SetVertexColor(1, 0.35, 0.2); t:Hide()
  return t
end
local function breathe(f)
  local a = 0.55 + 0.3 * math.sin(GetTime() * 2 * math.pi / BREATH)
  f.wornGlow:SetAlpha(a * 0.8 * C.opacity())   -- the digits stay the brighter
  for _, c in ipairs(f.cells) do c.light:SetAlpha(a) end
end
-- a repair bot you carry, not on cooldown
local function canRepair(def)
  local total, best = hud.itemInfo(def)
  return best and REPAIRS[best] and total > 0 and not hud.itemCooling(best) or false
end
-- where icon i is, from the window's top left corner
local function at(i) return LEFT + (i - 1) % COLS * (SIZE + GAP), -HEAD - math.floor((i - 1) / COLS) * (SIZE + GAP) end
-- the "+" is up: while the mouse is on the window, out of a fight; in a bag with nothing in it, always
local function plusOn()
  local n = #C.items()
  return n == 0 or n < SLOTS and C.frame.over and not (C.fight or InCombatLockdown()) or false
end
local function height() return HEAD + PAD + math.ceil((#C.items() + (plusOn() and 1 or 0)) / COLS) * (SIZE + GAP) - GAP end
function C.paint()
  local f = C.frame
  if not (f and f:IsShown()) then return end
  f.waited, f.soon = 0, nil
  paintWorn(f)
  local t = C.items()
  local tall, plus = height(), plusOn()
  if U.dirty or U.live ~= live() or f.tall ~= tall then U.arm() end   -- (at the screen's edge another height moves the window)
  local use = U.h ~= nil and U.h:IsShown()   -- the use buttons take the mouse, or the icons do
  if f.tall ~= tall then f.tall = tall; f:SetHeight(tall) end
  f.plus:SetShown(plus)
  if plus then f.plus:ClearAllPoints(); f.plus:SetPoint("TOPLEFT", at(#t + 1)) end
  for i, c in ipairs(f.cells) do
    local s = c.slot
    s.def = t[i] and defOf(t[i]) or nil
    c:SetShown(s.def ~= nil)
    if s.def then C.draw(c); s:SetShown(C.held ~= i) end
    if c.use ~= use then c.use = use; c:EnableMouse(not use) end
    local lit = f.low and s.def ~= nil and C.held ~= i and canRepair(s.def) or false
    if lit ~= c.lit then   -- over the icons beside it, or they would cover its light
      c.lit = lit
      c.light:SetShown(lit)
      c:SetFrameLevel(f:GetFrameLevel() + (lit and 15 or 5))
    end
  end
end
-- the window and all in it as see-through as Edit mode's Opacity has it; the title and the X are back while the mouse is on it.
-- (Each part, not the frame's own alpha: a child can't be clearer than its frame.)
function C.fade()
  local f, a = C.frame, C.opacity()
  for _, r in ipairs(f.art) do r:SetAlpha(a) end
  for _, c in ipairs(f.cells) do c:SetAlpha(a) end   -- the slot, its picture's own dimming, count, cooldown and light with it
  f.worn:SetAlpha(a); f.plus:SetAlpha(a)
  local top = f.over and 1 or a
  f.title:SetAlpha(top); f.CloseButton:SetAlpha(top)
end
-- the icons in the HUD's finish, the theme's; Plain, whose icons have no frame, gets Smooth's here
function C.dress()
  local f = C.frame
  if not f then return end
  local function dress(s)
    hud.themeSlot(s)
    if not s.frame:IsShown() then s.frame:SetTexture("Interface\\AddOns\\DevilHUD\\media\\Smooth_IconBorder"); s.frame:Show() end
  end
  for _, c in ipairs(f.cells) do dress(c.slot) end
  dress(f.plus.slot)
end

function C.menu(owner)
  if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  MenuUtil.CreateContextMenu(owner, function(_, root)
    local sets = C.fills()
    if #sets > 0 then
      root:CreateTitle(T("Suggested"))
      for _, e in ipairs(sets) do root:CreateButton(T(e[1]), function() C.fill(e[2], e[3]) end) end
    end
    local mine, now = C.loadouts(), C.loaded()
    if #mine > 0 or #C.items() > 0 then root:CreateTitle(T("Loadouts")) end
    for i, l in ipairs(mine) do
      root:CreateButton(l.name .. (i == now and " |TInterface\\Buttons\\UI-CheckBox-Check:16:16|t" or ""), function() C.load(l) end)
    end
    if #C.items() > 0 then root:CreateButton(T("Save as..."), C.saveAs) end
    if #mine > 0 then
      local del = root:CreateButton(type(_G.DELETE) == "string" and _G.DELETE or "Delete")
      for _, l in ipairs(mine) do del:CreateButton(l.name, function() C.askDelete(l) end) end
    end
    if #mine > 10 and root.SetScrollMode then root:SetScrollMode(400) end
    local list = #C.items() < SLOTS and C.candidates() or {}
    if #list > 0 then
      root:CreateTitle(T("Add to the bag"))
      for _, e in ipairs(list) do root:CreateButton(e.name, function() C.add(e.id) end) end
      if root.SetScrollMode then root:SetScrollMode(400) end
    end
  end)
end

local function tip(c)
  local def = c.slot.def
  if not def then return end
  GameTooltip:SetOwner(c, "ANCHOR_RIGHT")
  local _, best = hud.itemInfo(def)
  best = best or def.ids[1]
  GameTooltip:SetItemByID(best)
  local also = {}
  for _, id in ipairs(def.ids) do
    local name = id ~= best and plain(C_Item.GetItemNameByID(id))
    if name then also[#also + 1] = name end
  end
  if #also > 0 then GameTooltip:AddLine(T("Also counts: %s"):format(table.concat(also, ", ")), 1, 1, 1, true) end
  for _, e in ipairs(C.alts(c.i)) do if not plain(C_Item.GetItemNameByID(e.id)) then C_Item.RequestLoadItemDataByID(e.id) end end   -- for the menu
  GameTooltip:AddLine(T("Click for what can replace it."), 0.5, 0.5, 0.5, true)
  if c.use then GameTooltip:AddLine(T("Right-click to use it."), 0.5, 0.5, 0.5, true) end
  GameTooltip:AddLine(T("Shift-click to take it out."), 0.5, 0.5, 0.5, true)
  GameTooltip:Show()
end

-- a slot dragged onto another: its picture follows the cursor; let go anywhere else, it stays where it was
local function letGo()
  local from = C.held
  C.held = nil
  if C.ghost then C.ghost:Hide() end
  return from
end
local function pickUp(c)
  if refused() then return end
  C.held = c.i
  local g = C.ghost
  if not g then
    g = CreateFrame("Frame", nil, UIParent)
    g:SetSize(SIZE, SIZE); g:SetFrameStrata("TOOLTIP")
    g.icon = g:CreateTexture(nil, "ARTWORK")
    g.icon:SetAllPoints(); g.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    g:SetScript("OnUpdate", function()
      local x, y = GetCursorPosition()
      local k = UIParent:GetEffectiveScale() * g:GetScale()
      g:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / k, y / k)
    end)
    C.ghost = g
  end
  g.icon:SetTexture(c.slot.itemTex, nil, nil, "LINEAR")
  g:SetScale(C.frame:GetScale())   -- as big as in the window
  g:Show()
  GameTooltip:Hide()
  C.paint()
end

-- first shown left of the HUD, as in the drawing he picked; after that where you leave it
-- Its Size (his, 2026-12-22: "we should add size sliders for every ui element"): saved().size in percent, 50-200, none = 100.
-- Its top left stays put as it grows, as a bag does. s.left / s.top stay in the screen's units at any size; the frame's own
-- offsets are those divided by its scale.
local function scaleOf() local v = saved().size; return (v and math.max(50, math.min(200, v)) or 100) / 100 end
local function middle(s)   -- the window's middle, from the screen's
  local k, f = scaleOf(), C.frame
  return s.left + (f and f:GetWidth() or 0) * k / 2, s.top - (f and f:GetHeight() or 0) * k / 2
end
hud.walks[#hud.walks + 1] = function(each)
  local s = saved()
  if not (s.left and s.top) then return end
  local x, y = middle(s)
  local at = { x, y }
  each(at, 1, 2, 1)
  s.left, s.top = s.left + at[1] - x, s.top + at[2] - y
end
-- Centered UI (setups.lua), until you move it: right of the bars around the HUD, over the corner's bag bar and micro menu if they reach it, with
-- room for all its rows; over the block where the screen is too narrow. Not saved: it goes along with them (C.follow).
local function byBlock(f, k)
  local b = hud.setups and hud.setups.block()
  local ux, uy = UIParent:GetCenter()
  if not (b and ux) then return end
  local w, h = f:GetWidth() * k, (HEAD + PAD + math.ceil(SLOTS / COLS) * (SIZE + GAP) - GAP) * k
  local x, low = b.r + 12, 8
  if x + w > 2 * ux - 4 then x, low = 2 * ux - 4 - w, b.t + 8 end
  local top, left = hud.tui.cornerTop()
  if left < x + w then low = math.max(low, top + 8) end
  return { left = math.floor(x - ux + 0.5), top = math.floor(math.min(low + h, 2 * uy - 4) - uy + 0.5) }
end
local function place(f)
  local s, k = saved(), scaleOf()
  if f:GetScale() ~= k then f:SetScale(k) end
  if not (s.left and s.top) then
    hud.settle()
    local hk = hud:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local left, top = hud:GetLeft(), hud:GetTop()
    local ux, uy = UIParent:GetCenter()
    U.at = byBlock(f, k)
    if U.at then
      s = U.at
    elseif left and top and ux then
      s.left, s.top = math.floor(left * hk - 45 - f:GetWidth() * k - ux + 0.5), math.floor(top * hk - uy + 0.5)
    else
      s.left, s.top = -370, -40
    end
  end
  local mx, my = middle(s)
  local nx, ny = hud.onScreen(mx, my)
  local x, y = (s.left + nx - mx) / k, (s.top + ny - my) / k
  U.x, U.y, U.dirty = x, y, true
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", UIParent, "CENTER", x, y)
  -- onto whole screen pixels (the middle of a screen an odd number of pixels high is half a pixel off, and every edge with it)
  local left, top = plain(f:GetLeft()), plain(f:GetTop())
  if left and top and PixelUtil then
    local px = PixelUtil.GetPixelToUIUnitFactor() / f:GetEffectiveScale()
    U.x, U.y = x + math.floor(left / px + 0.5) * px - left, y + math.floor(top / px + 0.5) * px - top
    f:SetPoint("TOPLEFT", UIParent, "CENTER", U.x, U.y)
  end
end
local function startMove()
  if refused() then return end
  C.moving = true
  C.frame:StartMoving()
end
local function stopMove()
  if not C.moving then return end
  C.moving = nil
  local f, s = C.frame, saved()
  f:StopMovingOrSizing()
  f:SetUserPlaced(false)   -- its place is in our own saved settings
  hud.settle()
  local ux, uy = UIParent:GetCenter()
  local k = f:GetScale()   -- GetLeft / GetTop are in the frame's own units
  s.left, s.top = math.floor(f:GetLeft() * k - ux + 0.5), math.floor(f:GetTop() * k - uy + 0.5)
  place(f)
  U.arm()
end

-- what the mouse does on icon c, through w: the icon itself, or the use button over it
local function wire(w, c)
  w:RegisterForDrag("LeftButton")
  w:SetScript("OnReceiveDrag", function() C.drop(c.i) end)
  w:SetScript("OnDragStart", function() pickUp(c) end)
  w:SetScript("OnDragStop", function()
    local from = letGo()
    for _, o in ipairs(C.frame.cells) do if from and o:IsShown() and o:IsMouseOver() then C.swap(from, o.i); return end end
    C.paint()
  end)
  w:SetScript("OnEnter", function() tip(c) end)
  w:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
local function leftClick(c)
  if GetCursorInfo() then C.drop(c.i)
  elseif IsShiftKeyDown() then GameTooltip:Hide(); C.take(c.i); if c:IsMouseOver() then tip(c) end
  else C.pick(c) end
end

---------------------------------------------------------------------------------------------
-- Using what is in it (2026-12-23 [A]). Only a button of the game's secure kind may use an item, and the game lets no add-on move, show,
-- hide or re-arm one in a fight; whatever holds one, or has one anchored to it, is locked too. So the use buttons are no part of the
-- window (it goes on painting in a fight): they stand on a frame of their own over the icons, see-through, set out of combat (U.arm).
-- Off while Edit mode is open: the icons take the mouse themselves then, and nothing is used.
-- The item is the best of the icon's you carried when it was last set: run out of that one in a fight, the next best waits for its end.
---------------------------------------------------------------------------------------------
local function makeUse(f)
  local h = CreateFrame("Frame", "DevilHUDConsumablesUse", UIParent, "SecureHandlerStateTemplate")
  h:SetSize(1, 1)
  h:SetPoint("TOPLEFT", UIParent, "CENTER", 0, 0)
  h:Hide()
  U.h, U.buttons = h, {}
  for i, c in ipairs(f.cells) do
    local b = CreateFrame("Button", "DevilHUDConsumablesUse" .. i, h, "SecureActionButtonTemplate")
    b:SetSize(SIZE, SIZE)
    b:SetAttribute("type2", "macro")   -- a plain right-click only
    b:RegisterForClicks("AnyUp", "RightButtonDown")   -- the right button's both halves: the client picks one (its ActionButtonUseKeyDown)
    b:SetScript("PostClick", function(_, btn, down) if btn == "LeftButton" and not down then leftClick(c) end end)
    wire(b, c)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.18)   -- as Action bar mode's icons
    U.buttons[i] = b
  end
  -- the X, over the window's own: in a fight only the game's secure code can put the use buttons away with the window
  local x, cb = CreateFrame("Button", nil, h, "SecureHandlerClickTemplate"), f.CloseButton
  x:SetSize(22, 22)
  x:SetAttribute("_onclick", [[ self:GetFrameRef("use"):Hide() ]])
  if x.SetFrameRef then x:SetFrameRef("use", h) else SecureHandlerSetFrameRef(x, "use", h) end
  x:SetScript("PostClick", function() C.show(false); hud.refreshMenu() end)
  x:SetScript("OnEnter", function() cb:LockHighlight() end)
  x:SetScript("OnLeave", function() cb:UnlockHighlight(); cb:SetButtonState("NORMAL") end)
  x:SetScript("OnMouseDown", function() cb:SetButtonState("PUSHED") end)
  x:SetScript("OnMouseUp", function() cb:SetButtonState("NORMAL") end)
  U.close = x
end
function U.arm()
  local f = C.frame
  if not f or InCombatLockdown() then return end
  U.dirty, U.live = nil, live()
  if not f:IsShown() or E.on or C.moving then if U.h then U.h:Hide() end return end
  if not U.h then makeUse(f) end
  local h, k, cb, set = U.h, f:GetScale(), f.CloseButton, { unpack(C.items(), 1, SLOTS) }
  h:SetScale(k); h:SetFrameStrata(f:GetFrameStrata())
  local left, top, cl, ct = plain(f:GetLeft()), plain(f:GetTop()), plain(cb:GetLeft()), plain(cb:GetTop())
  local dx, dy = f:GetWidth() - 23, -1
  if left and top and cl and ct then dx, dy = cl - left, ct - top; U.close:SetSize(cb:GetWidth(), cb:GetHeight()) end
  -- where the window is: held on the screen by the game (SetClampedToScreen), at the height C.paint is about to give it
  local hw, hh = UIParent:GetWidth() / 2 / k, UIParent:GetHeight() / 2 / k
  local x = math.max(-hw, math.min(hw - f:GetWidth(), U.x))
  local y = math.min(hh, math.max(U.y, height() - hh))
  local function stand(b, bx, by, level)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", h, "TOPLEFT", x + bx, y + by); b:SetFrameLevel(level)
  end
  local level = f:GetFrameLevel() + 6   -- no higher than the icons: a window in front of them is in front of these
  for i = 1, SLOTS do
    local b, ids, best = U.buttons[i], set[i], nil
    if ids then
      local _, id = hud.itemInfo(defOf(ids))
      best = id
      local bx, by = at(i)
      stand(b, bx, by, level)
    end
    b:SetAttribute("macrotext2", best and "/use item:" .. best or nil)
    b:SetShown(ids ~= nil)
  end
  stand(U.close, dx, dy, math.max(level, plain(cb:GetFrameLevel()) or 0) + 1)
  U.set = set
  h:Show()
end

local function cell(f, i)
  local c = CreateFrame("Button", nil, f)
  c.i = i
  c:SetSize(SIZE, SIZE)
  c:SetAlpha(C.opacity())
  c:SetPoint("TOPLEFT", at(i))
  c:SetFrameLevel(f:GetFrameLevel() + 5)
  c.light = light(c, "Smooth_Glow", "BACKGROUND")   -- behind the icon, showing round it
  c.light:SetPoint("TOPLEFT", -12, 12); c.light:SetPoint("BOTTOMRIGHT", 12, -12)
  c.slot = hud.makeSlot(SIZE, c)
  c.slot:SetAllPoints(c)
  hud.dressSlot(c.slot)
  c.slot.back = c.slot:CreateTexture(nil, "BACKGROUND", nil, 1)
  c.slot.back:SetAllPoints(); c.slot.back:SetColorTexture(0, 0, 0)
  c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  c:SetScript("OnClick", function(_, btn) if btn == "RightButton" then C.pick(c) else leftClick(c) end end)
  wire(c, c)
  return c
end

local function plusSlot(f)   -- the "+" after the last icon: a dark slot in the icons' frame
  local c = CreateFrame("Button", nil, f)
  c:Hide()
  c:SetSize(SIZE, SIZE)
  c:SetFrameLevel(f:GetFrameLevel() + 5)
  local s = hud.makeSlot(SIZE, c)
  c.slot = s
  s:SetAllPoints(c)
  hud.dressSlot(s)
  s:Show()
  s.icon:SetColorTexture(0.06, 0.06, 0.07)
  for _, wh in ipairs({ { 16, 2 }, { 2, 16 } }) do
    local t = s:CreateTexture(nil, "OVERLAY")
    t:SetColorTexture(0.75, 0.75, 0.75); t:SetSize(wh[1], wh[2]); t:SetPoint("CENTER")
  end
  local hl = c:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.18)   -- as the icons' use buttons
  c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  c:SetScript("OnClick", function() if GetCursorInfo() then C.drop() else C.offer() end end)
  c:SetScript("OnReceiveDrag", function() C.drop() end)
  c:SetScript("OnEnter", function()
    GameTooltip:SetOwner(c, "ANCHOR_RIGHT")
    GameTooltip:SetText(T("Click to add an item."), 1, 1, 1, 1, true)
    GameTooltip:AddLine(T("Drag an item here from your bags."), 0.5, 0.5, 0.5, true)
    GameTooltip:Show()
  end)
  c:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return c
end

local function build()
  local f = CreateFrame("Frame", "DevilHUDConsumables", UIParent, "BasicFrameTemplateWithInset")
  C.frame = f
  f:Hide()
  f.art = { f:GetRegions() }   -- the template's own pieces, before ours
  for _, c in ipairs({ f:GetChildren() }) do if c ~= f.CloseButton then f.art[#f.art + 1] = c end end
  -- no second ring inside the window's frame (his: "get rid of that little trim ring in the window"); its dark ground goes up to the frame
  for _, k in ipairs({ "TopLeft", "TopRight", "BottomLeft", "BottomRight", "Top", "Bottom", "Left", "Right" }) do
    local t = f["InsetBorder" .. k]
    if type(t) == "table" then t:Hide() end
  end
  if type(f.InsetBg) == "table" then f.InsetBg:ClearAllPoints(); f.InsetBg:SetPoint("TOPLEFT", 2, -21); f.InsetBg:SetPoint("BOTTOMRIGHT", -2, 2) end
  f:SetSize(COLS * (SIZE + GAP) - GAP + LEFT + RIGHT, 100)   -- its height: C.paint
  f:SetFrameStrata("MEDIUM")
  f:SetToplevel(false)   -- (raised by a click, it would rise over its use buttons)
  f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
  -- the title bar is a part of its own, so it can say what the window takes
  local head = CreateFrame("Frame", nil, f)
  head:SetPoint("TOPLEFT"); head:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -24, -22)
  head:EnableMouse(true)
  head:SetScript("OnEnter", function()
    GameTooltip:SetOwner(head, "ANCHOR_TOPLEFT")
    GameTooltip:SetText(T("Drag an item here from your bags."), 1, 1, 1, 1, true)
    GameTooltip:AddLine(T("Right-click for the suggested sets, your loadouts and your consumables."), 0.5, 0.5, 0.5, true)
    local pct, at = worn()
    local name = at and plain(C_Item.GetItemNameByID(plain(GetInventoryItemID("player", at)) or 0))
    if name then GameTooltip:AddLine(T("Lowest durability: %s, %d%%"):format(name, pct), 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  head:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.head = head
  for _, w in ipairs({ f, head }) do
    w:RegisterForDrag("LeftButton")
    w:SetScript("OnDragStart", startMove)
    w:SetScript("OnDragStop", stopMove)
    w:SetScript("OnReceiveDrag", function() C.drop() end)
    w:SetScript("OnMouseUp", function(_, btn)
      if btn == "RightButton" then GameTooltip:Hide(); C.menu(f) else C.drop() end
    end)
  end
  f:SetScript("OnHide", letGo)
  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  f.title:SetPoint("TOPLEFT", 7, -6)
  f.worn = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.worn:SetPoint("TOPRIGHT", -27, -6)
  f.pct = false   -- nothing written yet (paintWorn)
  f.wornGlow = light(f, "Smooth_Ant", "OVERLAY", -1)
  f.wornGlow:SetPoint("TOPLEFT", f.worn, "TOPLEFT", -16, 9); f.wornGlow:SetPoint("BOTTOMRIGHT", f.worn, "BOTTOMRIGHT", 16, -9)
  f.title:SetJustifyH("LEFT"); f.title:SetWordWrap(false)
  f.CloseButton:SetScript("OnClick", function() C.show(false); hud.refreshMenu() end)   -- the template's own is refused in combat
  for id in pairs(saved().seen or {}) do C_Item.RequestLoadItemDataByID(id) end   -- their names, for the right-click list
  f.cells = {}
  for i = 1, SLOTS do f.cells[i] = cell(f, i) end
  f.plus = plusSlot(f)
  C.dress()
  if f.SetRoundLayoutToNearestPixel and PixelUtil then PixelUtil.SetRoundLayoutToNearestPixelRecursively(f, true) end   -- every edge on a whole pixel
  -- Drawn again twice a second while it is up (a timer ran out, you changed form or spec), and at most a tenth of a
  -- second after an event below; in a fight, where they come by the dozen, three tenths.
  f.waited, f.over = 0, false
  f:SetScript("OnUpdate", function(_, dt)
    local over = f:IsMouseOver()
    if over ~= f.over then f.over = over; C.fade(); C.paint() end
    if f.low then breathe(f) end
    f.waited = f.waited + dt
    if f.waited >= (f.soon and (hud.inCombat and 0.3 or 0.1) or 0.5) then C.paint() end
  end)
  place(f)
  C.fade()
end

local function up()
  if not C.frame then build() end
  C.frame:Show()
  C.paint()
end
function C.show(on)   -- false: refused (the command, in a fight; the X can)
  if not on and refused() then return false end
  saved().on = on or nil
  U.dirty = true
  if on or E.on then up() elseif C.frame then C.frame:Hide(); U.arm() end
  if E.on then E.fit(); E.paintSettings() end
end
-- as the saved settings have it: at login, after Edit mode, after Reset (which forgets its spot too)
function C.sync()
  if locked() then U.later = true; return end
  if C.frame then C.frame:Hide(); place(C.frame); C.fade() end
  if C.on() then up() else U.arm() end
end

---------------------------------------------------------------------------------------------
-- Edit mode (the core's, hud.edit, calls these). Its box as the HUD's parts have: blue, a click selects the bag, a drag moves it;
-- selected, only the frame of the box is left, so the window under it works as in play.
---------------------------------------------------------------------------------------------
function C.edit(on)
  if not on then
    if C.box then C.box:Hide() end
    C.sync()
    return
  end
  U.dirty = true
  up()
  local m = C.box
  if not m then
    m = CreateFrame("Frame", nil, C.frame)
    m:SetAllPoints()
    m:SetFrameLevel(C.frame:GetFrameLevel() + 40)
    m.key = "cons"
    m.label = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    m:RegisterForDrag("LeftButton")
    m:SetScript("OnDragStart", function() m.pulled = true; GameTooltip:Hide(); startMove() end)
    m:SetScript("OnDragStop", stopMove)
    m:SetScript("OnReceiveDrag", function() C.drop() end)
    m:SetScript("OnMouseDown", function() m.pulled = nil end)
    m:SetScript("OnMouseUp", function()
      if GetCursorInfo() then C.drop()
      elseif not m.pulled then E.hover(m, false); E.select("cons") end
    end)
    m:SetScript("OnEnter", function() E.hover(m, true) end)
    m:SetScript("OnLeave", function() E.hover(m, false) end)
    C.box = m
  end
  m:Show()
end
function C.fit()
  local m, sel = C.box, E.sel == "cons"
  E.paintBox(m, sel, sel)
  m:EnableMouse(not sel)
  E.labelBox(m)
  C.frame.soon = true   -- another spec or form picked there: its own contents
end
function C.settings(d, slideRow, button)
  d.consOpacity = slideRow("Opacity", 10, 100, 5, "%d%%", function(v) saved().alpha = v < 100 and v / 100 or nil; C.fade() end)
  d.consSize = slideRow("Size", 50, 200, 5, "%d%%", function(v)
    saved().size = v ~= 100 and v or nil
    if C.frame then place(C.frame) end
  end)
  d.cons, d.consFill = { d.consOpacity, d.consSize }, {}
  local function fill(e)
    local b = button(e[1], function() C.fill(e[2], e[3]) end)
    d.consFill[e], d.cons[#d.cons + 1] = b, b
    return b
  end
  d.consBasic, d.consBis = fill(C.FILLS[1]), fill(C.FILLS[2])
  if druidSpec then for _, e in ipairs(C.FERAL) do fill(e) end end
end
function C.paintSettings(d, put, putMid)
  put(d.consOpacity, 38, 24)
  d.consOpacity.set(math.floor(C.opacity() * 100 + 0.5))
  put(d.consSize, 38, 24)
  d.consSize.set(math.floor(scaleOf() * 100 + 0.5))
  local sets = C.fills()
  for _, b in pairs(d.consFill) do b:Hide() end
  for _, e in ipairs(sets) do putMid(d.consFill[e], 28) end
end
-- Reset to default: its spot, its opacity, its size, and this spec's Basic set
function C.reset()
  local s = saved()
  s.left, s.top, s.alpha, s.size = nil, nil, nil, nil
  place(C.frame); C.fade(); C.fill("basic")
  E.paintSettings()
end

function C.follow()   -- the bars around the HUD have moved (Centered UI)
  local f, s = C.frame, saved()
  if not f or s.left and s.top or C.moving then return end
  local at, was = byBlock(f, scaleOf()), U.at
  if not at or was and was.left == at.left and was.top == at.top then return end
  if locked() then U.later = true return end
  place(f)
  if f:IsShown() then U.arm() end
end
function C.screen()   -- the screen has another size, or another scale
  if not C.frame then return end
  if locked() then U.later = true else place(C.frame) end
  C.frame.soon = true
end
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "BAG_UPDATE_DELAYED",
    "SPELL_UPDATE_COOLDOWN", "BAG_UPDATE_COOLDOWN", "WEAPON_ENCHANT_CHANGED", "UPDATE_SHAPESHIFT_FORM",
    "UPDATE_INVENTORY_DURABILITY", "PLAYER_EQUIPMENT_CHANGED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:RegisterUnitEvent("UNIT_AURA", "player")
ev:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_ENTERING_WORLD" then
    if C.on() then C.sync() end
  elseif C.frame then
    if e == "PLAYER_REGEN_DISABLED" then   -- (comes just before the lock)
      C.fight = true
      stopMove(); letGo(); U.arm(); C.paint()
      for _, k in ipairs({ ASK, SURE }) do if StaticPopupDialogs and StaticPopupDialogs[k] then StaticPopup_Hide(k) end end   -- his rule: a window not for combat closes
    elseif e == "PLAYER_REGEN_ENABLED" then
      U.dirty, C.fight = true, nil
      if U.later then U.later = nil; C.sync() end
    elseif e == "BAG_UPDATE_DELAYED" then U.dirty = true
    elseif e == "UI_SCALE_CHANGED" or e == "DISPLAY_SIZE_CHANGED" then C.screen()
    end
    C.frame.soon = true
  end
end)
if druidSpec then
  local tal = CreateFrame("Frame")   -- the points moved, or can be read now
  for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "TRAIT_CONFIG_UPDATED", "TRAIT_CONFIG_LIST_UPDATED", "PLAYER_TALENT_UPDATE",
      "ACTIVE_TALENT_GROUP_CHANGED", "CHARACTER_POINTS_CHANGED" }) do
    pcall(tal.RegisterEvent, tal, e)
  end
  tal:SetScript("OnEvent", function() unread = true; if C.frame then C.frame.soon = true end end)
end
