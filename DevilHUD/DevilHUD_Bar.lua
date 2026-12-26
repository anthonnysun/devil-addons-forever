-- DevilHUD: Action bar mode. Built by ClassHUD\dev\build.py from src\bar.lua as DevilHUD_Bar.lua.
--
-- F (2026-12-18 [B]), his: "yes we should just have action bar mode be available across all versions. its just an
-- option" (12-16), then "yes lets see F as you propose" (12-18). DevilHUD 2.5.0's DevilHUD_Bar.lua, ported into Class
-- HUD's source so every HUD built from it has it: off by default, the menu's box or /devilhud bars on|off (reloads).
-- DevilHUD's own story (a player's ask for keys "like in the normal bars", his "a 1 button click to switch it over
-- with a confirmation window") is in DevilHUD_Bar.lua; this file is that one with three changes:
--   1. Every row is buttons, the utility row too: DevilHUDBarT1.., DevilHUDBarB1.., DevilHUDBarU1.. (Bindings.xml, written
--      by build.py, lists them in Options > Keybindings > DevilHUD).
--   2. A key belongs to a SLOT, Blizzard's way (F's pick, approved with the plan): "Top row, slot 3" casts whatever
--      sits in slot 3, and an empty slot does nothing. DevilHUD's went by the icon's place in its row's list, which
--      since BUILD SLOTS (2026-12-17) isn't always its slot. An icon standing alone (S.float) keeps its slot in its
--      row, so its slot's button stands where it does.
--   3. Only the druid pages (by form, as DevilHUD). The other classes' HUD follows the spec, which the game won't let
--      change in combat: one page, the spec you're in, laid out again whenever it changes out of combat.
--   4. (12-18 to 12-24 it could borrow the main bar's keys for the top row; out, never released. His, 2026-12-24: "we can make them
--      clickable or make those slots defined and keybindable but thats the extent".) A slot's keys are its own.
--
-- How it works (DevilHUD's): the game lets no add-on move, show, hide or re-arm a cast button in combat. So out of
-- combat this file lays the HUD out once for every page it can show (the HUD's own update, with hud.bmForce naming the
-- page), keeps each page's icons and places, and writes them on the buttons. In combat a state driver run by the game
-- hands each button its page's macro, place and size (APPLY). The HUD's icons sit on their buttons (layoutRow anchors
-- each icon to its slot's button), so a page change in combat moves both together, and each page's icons are kept as
-- they were set (one that would drop out, a potion used up, stays in its place, dimmed). Anything that changes the
-- layout out of combat lays it all out again a moment later.

local hud = _G["DevilHUDFrame"]
if not hud then return end   -- Class HUD stepped aside (the class's own HUD is loaded), or no file for this class

local B = { snap = {}, dirty = true, dirtyAt = 0 }
hud.bar = B

-- The rows, in button order: piece, the letter in the buttons' names, the most slots any class has there (the names
-- the Keybindings page shows; Bindings.xml lists this add-on's own counts). A class with fewer frames makes fewer
-- buttons.
local ROWS = { { "top", "T", 16 }, { "bottom", "B", 14 }, { "util", "U", 14 } }
-- Druid forms by the form's spell (Forever's SpellEffect, aura 36, build 1.60.1.70888). A form whose spell isn't here
-- is learned the first time you're in it (B.learnForm).
local FORM_ID = { [768] = 1, [5487] = 5, [426694] = 5, [9634] = 8, [24858] = 31, [783] = 3, [1066] = 4, [775] = 2, [439733] = 2 }
-- Nothing to cast: Omen's cooldown, Eclipse and the other stack counters, Nature's Grace, a shaman's totem slot (it
-- shows whichever totem of its element is down)
local NOCAST = { icd = true, stacks = true, castproc = true, totem = true }

local function T(s) return hud.LOC.T(s) end

-- The restricted snippet: run by the game on a page change or combat change (and by this file out of combat). It
-- hands every button its macro, place and size for the page you're on. A button shows (and takes the mouse) when the
-- HUD is locked, not in Edit mode, shown on this page, and in combat or with Show HUD always on.
local APPLY = [[
  local m = self:GetAttribute("state-hudform") or "none"
  local vis = self:GetAttribute("mouse") and self:GetAttribute("show-" .. m)
    and (self:GetAttribute("state-hudcombat") == "1" or self:GetAttribute("always"))
  for i = 1, self:GetAttribute("nbtn") or 0 do
    local b = self:GetFrameRef("b" .. i)
    local x = b:GetAttribute("x-" .. m)
    b:SetAttribute("macrotext", b:GetAttribute("m-" .. m))
    if x then
      local s = b:GetAttribute("s-" .. m)
      b:ClearAllPoints()
      b:SetPoint("CENTER", self, "CENTER", x, b:GetAttribute("y-" .. m))
      b:SetWidth(s)
      b:SetHeight(s)
      if vis then b:Show() else b:Hide() end
    else
      b:Hide()
    end
  end
]]
B.APPLY = APPLY

local function keyOf(d) return hud.iconKey and hud.iconKey(d) or d end
-- a row's list carries each icon's slot (.pos) and the row's number of slots (.count): kept, compared and put back with
-- the icons, so a kept page lays its icons out where its buttons were placed, and an icon moved to another slot counts
-- as a change
local function copy(t)
  local c = {}
  for i, v in ipairs(t or {}) do c[i] = v end
  if t and t.pos then c.pos = {} for i, v in pairs(t.pos) do c.pos[i] = v end end
  c.count = t and t.count
  return c
end
local function same(a, b)
  if #a ~= #b or a.count ~= b.count then return false end
  for i = 1, #a do
    if keyOf(a[i]) ~= keyOf(b[i]) or (a.pos and a.pos[i]) ~= (b.pos and b.pos[i]) then return false end
  end
  return true
end
local function putBack(dst, src)
  wipe(dst)
  for i, d in ipairs(src) do dst[i] = d end
  if src.pos then dst.pos = {} for i, v in pairs(src.pos) do dst.pos[i] = v end end
  dst.count = src.count
end
-- the place in a row's list of the icon at a slot (a list without slots: the slot is the place)
local function at(list, slot)
  if not list then return nil end
  if not list.pos then return list[slot] and slot or nil end
  for i = 1, #list do if list.pos[i] == slot then return i end end
  return nil
end
local function frames(row)
  local s, r, u = hud.slotFrames()
  if row == "top" then return s end
  if row == "bottom" then return r end
  return u or {}
end

function B.on()
  local db = hud.getDB and hud.getDB()
  return db and db.barMode and true or false
end
-- the buttons exist and have been laid out at least once
function B.active() return B.on() and B.built and B.captured or false end
-- Edit mode, the Test and showall draw the HUD their own way; the buttons stand aside meanwhile
function B.normal() return (hud.edit and hud.edit.on) or hud.testing or hud.showAll or false end

function B.mark()
  if not B.dirty then B.dirty, B.dirtyAt = true, GetTime() + 0.3 end
end

---------------------------------------------------------------------------------------------
-- The buttons: one per slot, the top row's first, then the bottom row's, then the utility row's.
---------------------------------------------------------------------------------------------
function B.build()
  if B.built or InCombatLockdown() then return end
  local h = CreateFrame("Frame", "DevilHUDBarHeader", UIParent, "SecureHandlerStateTemplate")
  h:SetSize(1, 1)
  h:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  h:SetFrameStrata(hud:GetFrameStrata() or "MEDIUM")
  h:SetFrameLevel((hud:GetFrameLevel() or 1) + 30)   -- above the icons and their frames, so the mouse finds the buttons
  B.header, B.buttons, B.index = h, {}, {}
  for _, r in ipairs(ROWS) do
    local list = (r[1] ~= "util" or not hud.noUtil) and frames(r[1]) or {}   -- the druid has no utility row
    for slot = 1, math.min(#list, r[3]) do
      local size = list[slot].size or 26
      local b = CreateFrame("Button", "DevilHUDBar" .. r[2] .. slot, h, "SecureActionButtonTemplate")
      b:SetSize(size, size)
      b:SetAttribute("type", "macro")
      -- both halves: the client runs the action on the half its ActionButtonUseKeyDown setting picks (Easy Disenchant)
      -- the right button too, 2026-12-22: "action bar mode makes the hud icons behave like an action bar" (the game's own line)
      b:RegisterForClicks("AnyUp", "LeftButtonDown", "RightButtonDown")
      b.hl = b:CreateTexture(nil, "HIGHLIGHT")
      b.hl:SetAllPoints()
      b.hl:SetColorTexture(1, 1, 1, 0.18)
      b:SetScript("OnEnter", B.tip)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      b.row, b.slot = r[1], slot
      b:Hide()
      local n = #B.buttons + 1
      if h.SetFrameRef then h:SetFrameRef("b" .. n, b) else SecureHandlerSetFrameRef(h, "b" .. n, b) end
      B.buttons[n] = b
      B.index[r[1] .. slot] = n
    end
  end
  h:SetAttribute("nbtn", #B.buttons)
  h:SetAttribute("_onstate-hudform", APPLY)
  h:SetAttribute("_onstate-hudcombat", APPLY)
  RegisterStateDriver(h, "hudcombat", "[combat] 1; 0")
  -- A page change reaching the buttons: the HUD's icons go back onto them (the HUD may have laid its rows first).
  -- Watched from a plain frame of our own, not hooked on the header: a hook would run inside the game's state
  -- driver pass, which also pages Blizzard's own bars in combat.
  B.watcher = CreateFrame("Frame")
  B.watcher:SetScript("OnUpdate", function()
    local st = h:GetAttribute("state-hudform")
    if st ~= B.lastState then
      B.lastState = st
      if hud.relayRows then hud.relayRows() end
    end
    B.follow()   -- DevilHUD 2.5.7: the buttons follow the HUD while it is dragged
  end)
  B.built = true
  B.mark()
end

-- DevilHUD 2.5.7 (2026-12-08 [B]): the rows follow a drag. The buttons sit on the header at the places the last
-- capture worked out from the HUD's position (the snapshot's hx, hy), and the HUD's icons hang on the buttons. So
-- wherever the HUD stands now, the header is moved by the difference, out of combat, and the buttons and icons go with
-- it; the capture at the new place brings the difference back to 0. In combat the rows wait for the capture after.
function B.hudXY()
  local cx, cy = hud:GetCenter()
  local ux, uy = UIParent:GetCenter()
  local hs, us = hud:GetEffectiveScale(), UIParent:GetEffectiveScale()
  if not (cx and ux and hs and us) or hs == 0 then return nil end
  return cx - ux * us / hs, cy - uy * us / hs
end
function B.follow()
  local h = B.header
  if not h or InCombatLockdown() then return end
  local db = hud.getDB and hud.getDB()
  local e = B.active() and db and B.snap[hud.modeKey]
  local ox, oy = 0, 0
  if e and e.hx and e.hy and e.scale == db.scale then
    local x, y = B.hudXY()
    if x then ox, oy = x - e.hx, y - (hud.held and hud.held() or 0) - e.hy end   -- (Centered UI's lift for a form isn't a move)
  end
  if math.abs(ox) < 0.01 then ox = 0 end                    -- at rest the two agree but for rounding
  if math.abs(oy) < 0.01 then oy = 0 end
  if ox == (B.ox or 0) and oy == (B.oy or 0) then return end
  B.ox, B.oy = ox, oy
  h:ClearAllPoints()
  h:SetPoint("CENTER", UIParent, "CENTER", ox, oy)
end

-- out of combat: the snippet run now, for the page you're on
function B.apply()
  local h = B.header
  if not h or InCombatLockdown() then return end
  if h.Execute then h:Execute(APPLY) else SecureHandlerExecute(h, APPLY) end
end

---------------------------------------------------------------------------------------------
-- What a button casts. A spell from your spellbook by its name in the game's language (the highest rank, as a
-- macro's /cast does); a consumable by the best one you carry; nothing for the trackers that aren't spells. F step 2:
-- an item put in a slot is a consumable slot of one ID ("/use item:<ID>"); a macro runs its own text, as read when the
-- page was laid out (a macro changed out of combat lays it out again: UPDATE_MACROS).
---------------------------------------------------------------------------------------------
function B.macro(def)
  if not def or NOCAST[def.kind] or def.ccIcon then return nil end
  if def.kind == "macro" then return hud.macroBody(def) end
  if def.kind == "item" then
    local best
    pcall(function() local _, b = hud.itemInfo(def); best = b end)
    best = best or (def.ids and def.ids[1])
    return best and ("/use item:" .. best) or nil
  end
  if not (def.name and hud.isKnown(def.name)) then return nil end
  return "/cast " .. hud.LOC.loc(def.name)
end

---------------------------------------------------------------------------------------------
-- Pages. The druid's: the HUD mode of each form you know, by its place on the stance bar ([form:N]). Everyone
-- else's: the one page, the spec you're in.
---------------------------------------------------------------------------------------------
local function formSpell(i)
  local sid
  pcall(function() sid = select(4, GetShapeshiftFormInfo(i)) end)
  if type(sid) ~= "number" then return nil end
  return sid
end

function B.formDriver()
  if not hud.barPaged then
    local m = hud.liveMode()
    return m, { m }, { [0] = m }
  end
  local db = hud.getDB()
  local parts, modes, seen, byIndex = {}, {}, {}, {}
  local function add(m) if not seen[m] then seen[m] = true; modes[#modes + 1] = m end end
  local n = 0
  pcall(function() n = GetNumShapeshiftForms() or 0 end)
  for i = 1, n do
    local sid = formSpell(i)
    local id = sid and ((db.barForms and db.barForms[sid]) or FORM_ID[sid]) or 0
    local m = hud.formMode(id)
    byIndex[i] = m
    add(m)
    parts[#parts + 1] = "[form:" .. i .. "] " .. m
  end
  local m0 = hud.formMode(0)
  byIndex[0] = m0
  add(m0)
  parts[#parts + 1] = m0
  return table.concat(parts, "; "), modes, byIndex
end

-- In a form whose spell this file didn't know (or knew wrong): remember its ID for the driver.
function B.learnForm()
  if not hud.barPaged then return end
  pcall(function()
    local i = GetShapeshiftForm and GetShapeshiftForm() or 0
    if not i or i == 0 then return end
    local sid, id = formSpell(i), GetShapeshiftFormID and GetShapeshiftFormID()
    if not sid or type(id) ~= "number" then return end
    local db = hud.getDB()
    if ((db.barForms and db.barForms[sid]) or FORM_ID[sid]) ~= id then
      db.barForms = db.barForms or {}
      db.barForms[sid] = id
      B.mark()
    end
  end)
end

---------------------------------------------------------------------------------------------
-- Laying it out: every page in turn, out of combat, then the buttons armed and the HUD put back on its own page.
---------------------------------------------------------------------------------------------
function B.capture()
  local db = hud.getDB()
  if not (db and db.barMode and db.shown ~= false and B.built) or InCombatLockdown() or B.normal() then return false end
  local driver, modes, byIndex = B.formDriver()
  local snap = {}
  B.capturing, B.snapNew = true, {}
  local ok, err = pcall(function()
    for _, m in ipairs(modes) do
      hud.bmForce = m
      hud.rebuild()
      local e = B.snapNew[m]
      if e then
        -- the HUD's top as drawn: Compact and Vertical spacing shrink it round its centre by squeezeGive
        local cx, top = hud.bmX or 0, (hud.bmY or 0) + ((hud.nativeH or 0) - (hud.squeezeGive or 0)) / 2   -- the rows hang from the HUD's top
        e.pts, e.defs, e.hx, e.hy, e.scale = {}, {}, hud.bmX, hud.bmRest, db.scale
        for n, b in ipairs(B.buttons) do
          local list = e[b.row]
          local i = at(list, b.slot)
          local s = i and frames(b.row)[i]
          if s and s.bmA then
            local size = s.size
            local x, y = cx + s.bmX, top + s.bmY
            if s.bmA == "TOPLEFT" then x, y = x + size / 2, y - size / 2 end
            e.pts[n], e.defs[n] = { x, y, size }, list[i]
          end
        end
        e.box = hud.setups and hud.setups.measure()   -- the rows' own places on this page (src\setups.lua)
        snap[m] = e
      end
    end
  end)
  hud.bmForce = nil
  B.capturing, B.snapNew = false, nil
  if not ok then
    -- the HUD back on its own page; no retry until something changes again (an error here would repeat)
    B.final = true
    hud.rebuild()
    B.final = false
    B.dirty = false
    geterrorhandler()(err)
    return false
  end
  B.snap = snap
  local all = hud.modeList()
  for n, b in ipairs(B.buttons) do
    for _, m in ipairs(all) do
      local e = snap[m]
      local p = e and e.pts[n]
      b:SetAttribute("x-" .. m, p and p[1] or nil)
      b:SetAttribute("y-" .. m, p and p[2] or nil)
      b:SetAttribute("s-" .. m, p and p[3] or nil)
      b:SetAttribute("m-" .. m, p and B.macro(e.defs[n]) or nil)
    end
  end
  if driver ~= B.driver then
    if B.driver then UnregisterStateDriver(B.header, "hudform") end
    RegisterStateDriver(B.header, "hudform", driver)
    B.driver = driver
  end
  B.indexMode = byIndex
  B.captured = true
  B.dirty = false
  B.follow()   -- the header back on the centre with the new places, before they are applied
  B.sync(true)
  -- the HUD back on its own page, its icons now on their buttons
  B.final = true
  hud.rebuild()
  B.final = false
  B.keys()
  if hud.setups then hud.setups.follow() end   -- Centered UI: the bars around the rows go where the rows are now
  return true
end

---------------------------------------------------------------------------------------------
-- Hooks from the main file.
---------------------------------------------------------------------------------------------
-- buildSlots, once a page's icons are known: kept while laying out; otherwise swapped for the kept list, and a
-- difference out of combat lays everything out again. A page not laid out yet (the spec just changed) asks for it.
function B.lists(m, top, bot, util)
  if B.capturing then
    B.snapNew[m] = { top = copy(top), bottom = copy(bot), util = copy(util) }
    return
  end
  if hud.setups then hud.setups.lists(m, top, bot, util) end
  if not B.active() or B.normal() then return end
  local e = B.snap[m]
  if not e then
    if not hud.barPaged then B.mark() end   -- the druid's pages are every form's, laid out together
    return
  end
  if not (same(top, e.top) and same(bot, e.bottom) and same(util or {}, e.util)) then B.mark() end
  putBack(top, e.top)
  putBack(bot, e.bottom)
  if util then putBack(util, e.util) end
end

-- layoutRow: the button the icon at place i of a row sits on, when this page's buttons are armed and the game's
-- driver agrees
function B.anchor(row, i)
  if B.capturing or not B.active() or B.normal() then return nil end
  local m = hud.modeKey
  local e = B.snap[m]
  if not e or B.header:GetAttribute("state-hudform") ~= m then return nil end
  local list = e[row]
  if not (list and list[i]) then return nil end
  local slot = list.pos and list.pos[i] or i
  local n = B.index[row .. slot]
  if not (n and e.pts[n]) then return nil end
  return B.buttons[n]
end

-- update: a rebuild that was asked for (a setting, a bag, the spellbook), not a page change
function B.changed()
  if B.capturing or B.final then return end
  if hud.setups then hud.setups.changed() end
  if not B.on() then return end
  B.mark()
end

-- applyPosition: the HUD moved or scaled since the buttons were placed
function B.moved()
  if B.capturing or B.final then return end
  if hud.setups then hud.setups.moved() end
  if not B.active() then return end
  local e, db = B.snap[hud.modeKey], hud.getDB()
  if e and (e.hx ~= hud.bmX or e.hy ~= hud.bmRest or e.scale ~= db.scale) then B.mark() end
end

-- out of combat: whether the buttons take the mouse, the HUD's scale, then the snippet run if anything changed
function B.sync(force)
  if not B.built or InCombatLockdown() then return end
  local db = hud.getDB()
  if not db then return end
  local h = B.header
  local changed = force
  local function set(k, v) if h:GetAttribute(k) ~= v then h:SetAttribute(k, v); changed = true end end
  set("mouse", (db.locked ~= false and db.shown ~= false and B.active() and not B.normal()) and true or false)
  set("always", db.showAlways ~= false)
  for _, m in ipairs(hud.modeList()) do set("show-" .. m, not (db.formShown and db.formShown[m] == false)) end
  if B.scale ~= db.scale then B.scale = db.scale; h:SetScale(db.scale); changed = true end
  if changed then B.apply(); B.keys() end
end

---------------------------------------------------------------------------------------------
-- What the icons show: the key of each one's slot, top right; the spell's tooltip over its button.
---------------------------------------------------------------------------------------------
local function shortKey(k)
  k = k:gsub("SHIFT%-", "s"):gsub("CTRL%-", "c"):gsub("ALT%-", "a"):gsub("META%-", "m")
  k = k:gsub("MOUSEWHEELUP", "WU"):gsub("MOUSEWHEELDOWN", "WD"):gsub("BUTTON", "M"):gsub("NUMPAD", "N")
  return k
end
B.shortKey = shortKey

-- the key a slot's button has: its own binding, as saved (GetBindingAction leaves a lent key out, whatever GetBindingKey counts)
function B.keyOf(b)
  local cmd = "CLICK " .. b:GetName() .. ":LeftButton"
  for _, k in ipairs(GetBindingKey and { GetBindingKey(cmd) } or {}) do
    if not GetBindingAction or GetBindingAction(k) == cmd then return k end
  end
end
function B.keys()
  local on = B.active() and not B.normal()
  for _, r in ipairs(ROWS) do
    for _, s in ipairs(frames(r[1])) do
      local n = on and s.def and s.pos and B.index and B.index[r[1] .. s.pos]
      local k = n and B.keyOf(B.buttons[n]) or nil
      if s.hotkey then
        s.hotkey:SetText(k and shortKey(k) or "")
        s.hotkey:SetShown(k ~= nil)
      end
    end
  end
end

function B.tip(self)
  local def
  for _, s in ipairs(frames(self.row)) do if s.def and s.pos == self.slot then def = s.def end end
  if not def then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  local ok = pcall(function()
    if def.kind == "item" then
      local _, best = hud.itemInfo(def)
      GameTooltip:SetItemByID(best or def.ids[1])
    elseif def.kind == "macro" then   -- F step 2: what it casts now, else its name
      local _, sid, iid = hud.macroAction(def)
      if sid then GameTooltip:SetSpellByID(sid)
      elseif iid then GameTooltip:SetItemByID(iid)
      else GameTooltip:SetText(def.macro, 1, 1, 1) end
    else
      local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(hud.LOC.loc(def.name))
      if info and info.spellID then GameTooltip:SetSpellByID(info.spellID)
      else GameTooltip:SetText(hud.LOC.spell(def.name), 1, 1, 1) end
    end
  end)
  if ok then GameTooltip:Show() else GameTooltip:Hide() end
end

---------------------------------------------------------------------------------------------
-- The switch: the menu's Action bar mode box or /devilhud bars on|off asks, then reloads.
---------------------------------------------------------------------------------------------
StaticPopupDialogs["DEVILHUD_BAR_MODE"] = {
  text = "%s", button1 = ACCEPT or "Accept", button2 = CANCEL or "Cancel",
  OnAccept = function(_, data)
    local db = hud.getDB()
    if db then db.barMode = data and true or nil end
    ReloadUI()
  end,
  OnCancel = function() if hud.refreshMenu then hud.refreshMenu() end end,
  -- above the menu (both would be DIALOG); the popup frames are shared, so put the strata back after
  OnShow = function(self) self:SetFrameStrata("FULLSCREEN_DIALOG") end,
  OnHide = function(self) self:SetFrameStrata("DIALOG") end,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

function B.ask(on)
  local db = hud.getDB()
  if not db then return end
  if InCombatLockdown() then hud.say(T("not in combat.")); if hud.refreshMenu then hud.refreshMenu() end; return end
  if (db.barMode and true or false) == on then
    hud.say(T(on and "Action bar mode is already on." or "Action bar mode is already off."))
    if hud.refreshMenu then hud.refreshMenu() end
    return
  end
  local text = on
    and T("Turn on Action bar mode?\n\nThe HUD's icons become buttons: click them, or set keys for them in %s.\n\nYour UI reloads."):format(hud.keysPath())
    or T("Turn off Action bar mode?\n\nThe HUD goes back to only showing, and lets clicks through again.\n\nYour UI reloads.")
  StaticPopup_Show("DEVILHUD_BAR_MODE", text, nil, on)
end

function B.status()
  if not B.on() then return T("Action bar mode: off (/devilhud bars on).") end
  local n = 0
  for _, b in ipairs(B.buttons or {}) do
    if B.keyOf(b) then n = n + 1 end
  end
  return T("Action bar mode: on, %d keys set (/devilhud bars off)."):format(n)
end

-- Options > Keybindings > DevilHUD. Named in the HUD's language once the settings have loaded.
local function nameKeys()
  BINDING_HEADER_DEVILHUD = T("DevilHUD (Action bar mode)")
  local name = { top = T("Top row, slot %d"), bottom = T("Bottom row, slot %d"), util = T("Utility row, slot %d") }
  for _, r in ipairs(ROWS) do
    for i = 1, r[3] do _G["BINDING_NAME_CLICK DevilHUDBar" .. r[2] .. i .. ":LeftButton"] = name[r[1]]:format(i) end
  end
end
nameKeys()

---------------------------------------------------------------------------------------------
-- Events and the clock.
---------------------------------------------------------------------------------------------
function B.tick()
  if not B.on() or InCombatLockdown() then return end
  if not B.built then B.build(); if not B.built then return end end
  if B.held and IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then B.held = false end   -- a drop we missed
  if B.dirty and GetTime() >= (B.dirtyAt or 0) and not B.normal() and not B.held then B.capture() end
  B.sync()
end

-- DevilHUD 2.5.7 (2026-12-09 [B]): no layout pass while the HUD is held (his "micro stutter" when it was dropped and
-- grabbed again): the pass waits while the HUD is held (the header keeps following it, B.follow), and each drop starts
-- the 0.3 s again. The HUD's own OnDragStart/OnDragStop run first and decide whether it moves.
hud:HookScript("OnDragStart", function()
  local db = hud.getDB and hud.getDB()
  if db and not db.locked and not (hud.edit and hud.edit.on) then B.held = true end
end)
hud:HookScript("OnDragStop", function()
  B.held = false
  if B.dirty then B.dirtyAt = GetTime() + 0.3 end
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("UPDATE_BINDINGS")
ev:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
ev:RegisterEvent("UPDATE_SHAPESHIFT_FORMS")
ev:SetScript("OnEvent", function(_, event, a1)
  if event == "ADDON_LOADED" then
    if a1 ~= "DevilHUD" then return end
    ev:UnregisterEvent("ADDON_LOADED")
    nameKeys()
    if B.on() then B.build() end
  elseif not B.on() then
    return
  elseif event == "PLAYER_REGEN_DISABLED" then
    -- the last moment before combat locks the buttons: lay out anything still waiting
    if B.built and B.dirty and not InCombatLockdown() and not B.normal() then B.capture() end
    B.sync()
  elseif event == "UPDATE_BINDINGS" then
    B.keys()
  elseif event == "UPDATE_SHAPESHIFT_FORM" then
    B.learnForm()
  elseif event == "UPDATE_SHAPESHIFT_FORMS" then
    if hud.barPaged then B.mark() end
  end
end)
C_Timer.NewTicker(0.25, B.tick)
