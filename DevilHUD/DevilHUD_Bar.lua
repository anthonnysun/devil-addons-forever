-- DevilHUD: Action bar mode (2.5.0).
--
-- A player's ask (2026-11-12): "is it possible to add keybindings to the addon like in the normal bars?" His idea:
-- "would it be possible to integrate it as a bartender mode? it would be a 1 button click to switch it over with a
-- confirmation window", then "yes build it". Off by default: the HUD stays a display that lets clicks through.
--
-- How it works. Each icon place on the HUD gets a secure cast button: 12 on the top row (DevilHUDBarT1..12), 14 on
-- the bottom row (DevilHUDBarB1..14). Bindings.xml lists them in Options > Keybindings > DevilHUD, as Easy
-- Disenchant 1.4.0 does on Forever; a key reaches its button even while the button is hidden. A button casts
-- whatever icon sits in its place in the form you're in, the way a druid's action bar pages with the form.
--
-- The game lets no add-on move, show, hide or re-arm a cast button in combat. So out of combat this file lays the
-- HUD out once for every form it can be in (the HUD's own update, with hud.bmForce naming the form), keeps each
-- form's icons and places, and writes them on the buttons. In combat a state driver on the form, run by the game,
-- hands each button its form's spell, place and size (the APPLY snippet below). The HUD's icons sit on their
-- buttons (layoutRow anchors icon i to button i), so a form change in combat moves both together, and each form's
-- icon list is kept as it was set (an icon that would drop out, a potion used up, stays in its place, dimmed).
-- Anything that changes the layout out of combat lays it all out again a moment later.

local hud = _G.DevilHUDFrame
if not hud then return end

local B = { snap = {}, dirty = true, dirtyAt = 0 }
hud.bar = B

local NTOP, NBOT = 12, 14   -- MAXSLOTS and #rowSlots in DevilHUD.lua; Bindings.xml lists the same 26
local MODE_KEYS = { "cat", "bear", "healer", "level", "balance" }
-- Form IDs by the form's spell (Forever's SpellEffect, aura 36, build 1.60.1.70888). A form whose spell isn't here
-- is learned the first time you're in it (B.learnForm).
local FORM_ID = { [768] = 1, [5487] = 5, [426694] = 5, [9634] = 8, [24858] = 31, [783] = 3, [1066] = 4, [775] = 2, [439733] = 2 }
local NOCAST = { icd = true, stacks = true, castproc = true }   -- Omen's cooldown, Eclipse, Nature's Grace: nothing to cast

local function T(s) return hud.LOC.T(s) end

-- The restricted snippet: run by the game on a form change or combat change (and by this file out of combat). It
-- hands every button its spell, place and size for the HUD mode of the form you're in. A button shows (and takes
-- the mouse) when the HUD is locked, not in Edit mode, shown in this form, and in combat or with Show HUD always on.
local APPLY = [[
  local m = self:GetAttribute("state-hudform") or "level"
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
local function copy(t) local c = {} for i, v in ipairs(t) do c[i] = v end return c end
local function same(a, b)
  if #a ~= #b then return false end
  for i = 1, #a do if keyOf(a[i]) ~= keyOf(b[i]) then return false end end
  return true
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
-- The buttons.
---------------------------------------------------------------------------------------------
function B.build()
  if B.built or InCombatLockdown() then return end
  local h = CreateFrame("Frame", "DevilHUDBarHeader", UIParent, "SecureHandlerStateTemplate")
  h:SetSize(1, 1)
  h:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  h:SetFrameStrata(hud:GetFrameStrata() or "MEDIUM")
  h:SetFrameLevel((hud:GetFrameLevel() or 1) + 30)   -- above the icons and their frames, so the mouse finds the buttons
  B.header, B.buttons = h, {}
  for i = 1, NTOP + NBOT do
    local top = i <= NTOP
    local idx = top and i or i - NTOP
    local b = CreateFrame("Button", (top and "DevilHUDBarT" or "DevilHUDBarB") .. idx, h, "SecureActionButtonTemplate")
    b:SetSize(top and 34 or 26, top and 34 or 26)
    b:SetAttribute("type", "macro")
    -- both halves: the client runs the action on the half its ActionButtonUseKeyDown setting picks (Easy Disenchant)
    b:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 1, 1, 0.18)
    b:SetScript("OnEnter", B.tip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b.top, b.idx = top, idx
    b:Hide()
    if h.SetFrameRef then h:SetFrameRef("b" .. i, b) else SecureHandlerSetFrameRef(h, "b" .. i, b) end
    B.buttons[i] = b
  end
  h:SetAttribute("nbtn", NTOP + NBOT)
  h:SetAttribute("_onstate-hudform", APPLY)
  h:SetAttribute("_onstate-hudcombat", APPLY)
  RegisterStateDriver(h, "hudcombat", "[combat] 1; 0")
  -- A form change reaching the buttons: the HUD's icons go back onto them (the HUD may have laid its rows first).
  -- Watched from a plain frame of our own, not hooked on the header: a hook would run inside the game's state
  -- driver pass, which also pages Blizzard's own bars in combat.
  B.watcher = CreateFrame("Frame")
  B.watcher:SetScript("OnUpdate", function()
    local st = h:GetAttribute("state-hudform")
    if st ~= B.lastState then
      B.lastState = st
      if hud.relayRows then hud.relayRows() end
    end
    B.follow()   -- 2.5.7: the buttons follow the HUD while it is dragged
  end)
  B.built = true
  B.mark()
end

-- 2.5.7 (2026-12-08 [B]): the rows follow a drag. His report, Action bar mode with the HUD unlocked: "the action bars
-- (top and bottom rows of icons) do not move with the container until the container is placed ... the bars are
-- sticky". The buttons sit on the header at the places the last capture worked out from the HUD's position (the
-- snapshot's hx, hy), and the HUD's icons hang on the buttons. So wherever the HUD stands now (dragged, or dropped and
-- waiting for the capture at its new place), the header is moved by the difference, out of combat, and the buttons and
-- icons go with it; the capture at the new place brings the difference back to 0. The game lets nothing move the
-- header in combat: there the rows wait for the capture after the fight, as before.
-- The HUD's centre from the screen's centre, in the HUD's own units (applyPosition's hud.bmX, hud.bmY at rest).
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
    if x then ox, oy = x - e.hx, y - e.hy end
  end
  if math.abs(ox) < 0.01 then ox = 0 end                    -- at rest the two agree but for rounding
  if math.abs(oy) < 0.01 then oy = 0 end
  if ox == (B.ox or 0) and oy == (B.oy or 0) then return end
  B.ox, B.oy = ox, oy
  h:ClearAllPoints()
  h:SetPoint("CENTER", UIParent, "CENTER", ox, oy)
end

-- out of combat: the snippet run now, for the form you're in
function B.apply()
  local h = B.header
  if not h or InCombatLockdown() then return end
  if h.Execute then h:Execute(APPLY) else SecureHandlerExecute(h, APPLY) end
end

---------------------------------------------------------------------------------------------
-- What a button casts. A spell from your spellbook by its name in the game's language (the highest rank, as a
-- macro's /cast does); a consumable by the best one you carry; nothing for the trackers that aren't spells.
---------------------------------------------------------------------------------------------
function B.macro(def)
  if not def or NOCAST[def.kind] or def.ccIcon then return nil end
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
-- Forms. The state driver names the HUD mode of each form you know, by its place on the stance bar ([form:N]).
---------------------------------------------------------------------------------------------
local function formSpell(i)
  local sid
  pcall(function() sid = select(4, GetShapeshiftFormInfo(i)) end)
  if type(sid) ~= "number" then return nil end
  return sid
end

function B.formDriver()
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
-- Laying it out: every form in turn, out of combat, then the buttons armed and the HUD put back on its own form.
---------------------------------------------------------------------------------------------
function B.capture()
  local db = hud.getDB()
  if not (db and db.barMode and db.shown ~= false and B.built) or InCombatLockdown() or B.normal() then return false end
  local driver, modes, byIndex = B.formDriver()
  local slots, rowSlots = hud.slotFrames()
  local snap = {}
  B.capturing, B.snapNew = true, {}
  local ok, err = pcall(function()
    for _, m in ipairs(modes) do
      hud.bmForce = m
      hud.rebuild()
      local e = B.snapNew[m]
      if e then
        -- 2026-12-07 [B]: the HUD's top as drawn: Compact and Vertical spacing shrink it round its centre by
        -- squeezeGive (his: "a double compact" in Action bar mode, with Compact on)
        local cx, top = hud.bmX or 0, (hud.bmY or 0) + ((hud.bmH or 0) - (hud.squeezeGive or 0)) / 2   -- the rows hang from the HUD's top
        e.pts, e.hx, e.hy, e.scale = {}, hud.bmX, hud.bmY, db.scale
        for i, b in ipairs(B.buttons) do
          local s = b.top and slots[b.idx] or rowSlots[b.idx]
          local list = b.top and e.top or e.bot
          if list[b.idx] and s and s.bmA then
            local size = s.size
            local x, y = cx + s.bmX, top + s.bmY
            if s.bmA == "TOPLEFT" then x, y = x + size / 2, y - size / 2 end
            e.pts[i] = { x, y, size }
          end
        end
        snap[m] = e
      end
    end
  end)
  hud.bmForce = nil
  B.capturing, B.snapNew = false, nil
  if not ok then
    -- the HUD back on its own form; no retry until something changes again (an error here would repeat)
    B.final = true
    hud.rebuild()
    B.final = false
    B.dirty = false
    geterrorhandler()(err)
    return false
  end
  B.snap = snap
  for i, b in ipairs(B.buttons) do
    for _, m in ipairs(MODE_KEYS) do
      local e = snap[m]
      local p = e and e.pts[i]
      b:SetAttribute("x-" .. m, p and p[1] or nil)
      b:SetAttribute("y-" .. m, p and p[2] or nil)
      b:SetAttribute("s-" .. m, p and p[3] or nil)
      b:SetAttribute("m-" .. m, p and B.macro((b.top and e.top or e.bot)[b.idx]) or nil)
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
  B.follow()   -- 2.5.7: the header back on the centre with the new places, before they are applied
  B.sync(true)
  -- the HUD back on its own form, its icons now on their buttons
  B.final = true
  hud.rebuild()
  B.final = false
  B.keys()
  return true
end

---------------------------------------------------------------------------------------------
-- Hooks from DevilHUD.lua.
---------------------------------------------------------------------------------------------
-- buildSlots, once a form's icons are known: kept while laying out; otherwise swapped for the kept list, and a
-- difference out of combat lays everything out again.
function B.lists(m, top, bot)
  if B.capturing then
    B.snapNew[m] = { top = copy(top), bot = copy(bot) }
    return
  end
  local e = B.active() and not B.normal() and B.snap[m]
  if not e then return end
  if not (same(top, e.top) and same(bot, e.bot)) then B.mark() end
  wipe(top)
  for i, d in ipairs(e.top) do top[i] = d end
  wipe(bot)
  for i, d in ipairs(e.bot) do bot[i] = d end
end

-- layoutRow: the button icon i sits on, when this form's buttons are armed and the game's driver agrees
function B.anchor(top, i)
  if B.capturing or not B.active() or B.normal() then return nil end
  local m = hud.modeKey
  local e = B.snap[m]
  if not e or B.header:GetAttribute("state-hudform") ~= m then return nil end
  local n = top and i or NTOP + i
  if not ((top and e.top or e.bot)[i] and e.pts[n]) then return nil end
  return B.buttons[n]
end

-- update: a rebuild that was asked for (a setting, a bag, the spellbook), not a form change
function B.changed()
  if B.capturing or B.final or not B.on() then return end
  B.mark()
end

-- applyPosition: the HUD moved or scaled since the buttons were placed
function B.moved()
  if B.capturing or B.final or not B.active() then return end
  local e, db = B.snap[hud.modeKey], hud.getDB()
  if e and (e.hx ~= hud.bmX or e.hy ~= hud.bmY or e.scale ~= db.scale) then B.mark() end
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
  for _, m in ipairs(MODE_KEYS) do set("show-" .. m, not (db.formShown and db.formShown[m] == false)) end
  if B.scale ~= db.scale then B.scale = db.scale; h:SetScale(db.scale); changed = true end
  if changed then B.apply(); B.keys() end
end

---------------------------------------------------------------------------------------------
-- What the icons show: each one's key, top right; the spell's tooltip over its button.
---------------------------------------------------------------------------------------------
local function shortKey(k)
  k = k:gsub("SHIFT%-", "s"):gsub("CTRL%-", "c"):gsub("ALT%-", "a"):gsub("META%-", "m")
  k = k:gsub("MOUSEWHEELUP", "WU"):gsub("MOUSEWHEELDOWN", "WD"):gsub("BUTTON", "M"):gsub("NUMPAD", "N")
  return k
end
B.shortKey = shortKey

function B.keys()
  local slots, rowSlots = hud.slotFrames()
  local on = B.active() and not B.normal()
  for _, b in ipairs(B.buttons or {}) do
    local s = b.top and slots[b.idx] or rowSlots[b.idx]
    local k = on and GetBindingKey and GetBindingKey("CLICK " .. b:GetName() .. ":LeftButton") or nil
    if s and s.hotkey then
      s.hotkey:SetText(k and shortKey(k) or "")
      s.hotkey:SetShown(k ~= nil)
    end
  end
end

function B.tip(self)
  local slots, rowSlots = hud.slotFrames()
  local s = self.top and slots[self.idx] or rowSlots[self.idx]
  local def = s and s.def
  if not def then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  local ok = pcall(function()
    if def.kind == "item" then
      local _, best = hud.itemInfo(def)
      GameTooltip:SetItemByID(best or def.ids[1])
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
    if GetBindingKey and GetBindingKey("CLICK " .. b:GetName() .. ":LeftButton") then n = n + 1 end
  end
  return T("Action bar mode: on, %d keys set (/devilhud bars off)."):format(n)
end

-- Options > Keybindings > DevilHUD. Named in the HUD's language once the settings have loaded.
local function nameKeys()
  BINDING_HEADER_DEVILHUD = T("DevilHUD (Action bar mode)")
  for i = 1, NTOP do _G["BINDING_NAME_CLICK DevilHUDBarT" .. i .. ":LeftButton"] = T("Top row, icon %d"):format(i) end
  for i = 1, NBOT do _G["BINDING_NAME_CLICK DevilHUDBarB" .. i .. ":LeftButton"] = T("Bottom row, icon %d"):format(i) end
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

-- 2.5.7 (2026-12-09 [B]): no layout pass while the HUD is held. His look at the drag fix: "theres only a micro stutter
-- for a second when you drag it drop it then quickly grab and drag it again". A drop asks for a pass 0.3 s later, and
-- the pass lays the HUD out in every form and puts it back on its saved place: with the HUD grabbed again, that lands
-- under the drag. So the pass waits while the HUD is held (the header keeps following it, B.follow), and each drop
-- starts the 0.3 s again. The HUD's own OnDragStart/OnDragStop run first and decide whether it moves.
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
    B.mark()
  end
end)
C_Timer.NewTicker(0.25, B.tick)
