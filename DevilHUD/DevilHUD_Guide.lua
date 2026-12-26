-- DevilHUD: the setup window, the Basic / Advanced pick and the How-to. Built by ClassHUD\dev\build.py from src\guide.lua
-- as DevilHUD_Guide.lua.
--
-- Overhaul A and C (2026-12-21 [B]), built as drawn (dev\ace_mock\), his: "this looks good you can proceed".
--   - The setup window opens once per account (Class HUD: once, not once per class). A new player starts on the Basic menu,
--     an updating one on the menu they know, with their settings as they are. /devilhud setup brings it back.
--   - 2026-12-24 [A]: it asks how you want to play, one of three setups (src\setups.lua): HUD only, UI Mode, Centered UI.
--     Approved as drawn (dev\setup3_mock\): "Yes this is good lets check it out". Nothing changes until the button is pressed;
--     Basic and Advanced are its Menu line.
--   - Basic or Advanced only picks which menu /devilhud opens (core.lua's buildMenu makes both, so they can't disagree);
--     the HUD, Edit mode and every command are the same.
--   - The How-to: "?" on either menu, the setup window's button, /devilhud help. "Show me" names each part on the live HUD.
--   - A fight closes all of it (his rule for every window that isn't for combat).
--
-- Saved for the account: DevilHUDDB.guide = { seen = the setup window has opened, menu = "basic" | "advanced",
-- open = it was open at a reload (UI Mode reloads the UI from here), page = the How-to's }

local hud = _G["DevilHUDFrame"]
if not hud then return end   -- Class HUD stepped aside (the class's own HUD is loaded), or no file for this class

local E, LOC = hud.edit, hud.LOC
local function T(s) return LOC.T(s) end
local secret = issecretvalue or function() return false end
local FORMS = hud.WORD == "form"   -- the druid: forms where the others have specs
local max, min, floor, ceil = math.max, math.min, math.floor, math.ceil

local G = {}
hud.guide = G

local function saved()
  local a = hud.account
  if not a then return {} end
  a.guide = a.guide or {}
  return a.guide
end
function G.basic() return saved().menu == "basic" end   -- (nobody has picked: the menu as it always was)
function G.setBasic(v) saved().menu = v and "basic" or "advanced"; G.refresh() end

---------------------------------------------------------------------------------------------
-- The pieces both windows are made of
---------------------------------------------------------------------------------------------
local function window(name, w, h, title)
  local f = CreateFrame("Frame", "DevilHUD" .. name, UIParent, "BasicFrameTemplateWithInset")
  f:SetSize(w, h)
  f:SetFrameStrata("DIALOG")
  f:SetToplevel(true); f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  f:Hide()
  if UISpecialFrames then table.insert(UISpecialFrames, "DevilHUD" .. name) end
  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f.title:SetPoint("TOP", f, "TOP", 0, -5)
  LOC.fix(f.title, title)
  return f
end
local function text(p, s, w, font)
  local t = p:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
  t:SetWidth(w); t:SetJustifyH("LEFT"); t:SetJustifyV("TOP")
  if s then LOC.fix(t, s) end
  return t
end
local function button(p, s, w, onClick)
  local b = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
  b:SetSize(w, 22)
  LOC.fix(b, s)
  b:SetScript("OnClick", onClick)
  return b
end
local function check(p, s, onClick)
  local c = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
  c:SetSize(24, 24)
  c.label = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  c.label:SetPoint("LEFT", c, "RIGHT", 4, 0)
  LOC.fix(c.label, s)
  c:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
  return c
end
local function edges(f, r, g, b, t)   -- a one-colour frame, t thick; painted again for a change of colour
  if not f.edge then
    f.edge = {}
    for i, e in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
      local x = f:CreateTexture(nil, "BORDER")
      x:SetPoint(e[1]); x:SetPoint(e[2])
      f.edge[i] = x
    end
  end
  for i, x in ipairs(f.edge) do
    x:SetColorTexture(r, g, b, 1)
    if i < 3 then x:SetHeight(t) else x:SetWidth(t) end
  end
end
local function put(o, p, x, y) o:ClearAllPoints(); o:SetPoint("TOPLEFT", p, "TOPLEFT", x, y) end
local function tall(t) return ceil(t:GetStringHeight() or 12) end
G.ui = { window = window, text = text, button = button, edges = edges, put = put }   -- for src\setups.lua's windows

---------------------------------------------------------------------------------------------
-- The setup window
---------------------------------------------------------------------------------------------
local TILE, PIC = 196, 84
local GREY, OURS, RED = { 0.55, 0.56, 0.6 }, { 1, 0.82, 0 }, { 0.75, 0.15, 0.12 }   -- grey: the game's; gold: the HUD's own
-- a setup's small drawing of the screen: draw(box, row, hudAt), all from the middle of its bottom edge
local function picture(t, draw)
  local f = CreateFrame("Frame", nil, t)
  f:SetSize(TILE - 24, PIC); f:SetPoint("TOPLEFT", t, "TOPLEFT", 12, -34)
  local bg = f:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.1, 0.12, 0.15, 1)
  edges(f, 0.3, 0.32, 0.36, 1)
  local function box(x, y, w, h, c)
    local q = f:CreateTexture(nil, "ARTWORK")
    q:SetColorTexture(c[1], c[2], c[3], 1); q:SetSize(w, h); q:SetPoint("BOTTOMLEFT", f, "BOTTOM", x, y)
  end
  local function row(x, y, n, c, size, gap) for i = 0, n - 1 do box(x + i * (size + gap), y, size, size, c) end end
  local function hudAt(y)
    box(-28, y + 25, 56, 3, RED); box(-28, y + 21, 38, 3, RED)
    row(-28, y + 11, 8, OURS, 6, 1); row(-24, y + 3, 7, OURS, 5, 2)
  end
  draw(box, row, hudAt)
end
local SETUPS = {
  { id = "hud", title = "HUD only", body = "The game's bars stay as they are. The HUD shows your spells.",
    draw = function(_, row, hudAt) hudAt(26); for r = 0, 2 do row(-36, 3 + r * 6, 12, GREY, 5, 1) end end },
  { id = "total", title = "UI Mode", body = "Our bars in place of the game's, on the same slots and keys.",
    draw = function(_, row, hudAt) hudAt(26); for r = 0, 2 do row(-36, 3 + r * 6, 12, OURS, 5, 1) end end },
  { id = "center", title = "Centered UI", body = "UI Mode, with your bars gathered around the HUD.",
    draw = function(box, row, hudAt)
      hudAt(10); row(-47, 3, 12, OURS, 7, 1); box(-36, PIC - 5, 72, 2, GREY)
      for r = 0, 3 do row(-47, 12 + r * 6, 3, OURS, 5, 1); row(31, 12 + r * 6, 3, OURS, 5, 1) end
    end },
}
local function tile(p, d)
  local b = CreateFrame("Button", nil, p)
  b.id = d.id
  b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
  b.title = text(b, d.title, TILE - 44, "GameFontNormalLarge"); b.title:SetPoint("TOPLEFT", 12, -10)
  b.title:SetWordWrap(false)
  picture(b, d.draw)
  b.body = text(b, d.body, TILE - 24, "GameFontHighlightSmall"); b.body:SetPoint("TOPLEFT", 12, -34 - PIC - 8)
  b.tick = b:CreateTexture(nil, "OVERLAY")
  b.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
  b.tick:SetSize(24, 24); b.tick:SetPoint("TOPRIGHT", -6, -6)
  b.over = b:CreateTexture(nil, "HIGHLIGHT"); b.over:SetAllPoints(); b.over:SetColorTexture(1, 1, 1, 0.06)
  b:SetScript("OnClick", function() G.pick = d.id; G.paintSetup() end)
  return b
end
local function paintTile(b, on)
  if on then b.bg:SetColorTexture(0.35, 0.27, 0.05, 0.45); edges(b, 1, 0.82, 0, 2); b.title:SetTextColor(1, 0.82, 0)
  else b.bg:SetColorTexture(0, 0, 0, 0.4); edges(b, 0.42, 0.42, 0.46, 1); b.title:SetTextColor(0.85, 0.85, 0.85) end
  b.tick:SetShown(on)
end
local function current() return hud.setups and hud.setups.now() or "hud" end

local function buildSetup()
  local s = window("Setup", 648, 432, "DevilHUD setup")
  s:SetPoint("TOP", UIParent, "TOP", 0, -4 - max(0, UIParent:GetHeight() - 768) / 3)   -- over the HUD, which shows each pick at once
  s.intro = text(s, "DevilHUD shows your health, your power and your spells under your character: what's ready, what's cooling down and what you're missing.", 608)
  s.ask = text(s, "How do you want to play with it?", 608, "GameFontNormal")
  s.tiles = {}
  for i, d in ipairs(SETUPS) do s.tiles[i] = tile(s, d); s.tiles[d.id] = s.tiles[i] end
  s.note = text(s, "Gold: the HUD's own. Grey: the game's. Changing this later puts everything back where it was.", 608, "GameFontDisableSmall")
  s.start = text(s, "Start with", 300, "GameFontNormal")
  s.always = check(s, "Show HUD always (off: only in combat)", function(v) hud.quietly("always " .. (v and "on" or "off")) end)
  s.compact = check(s, "Compact", function(v) hud.quietly("compact " .. (v and "on" or "off")) end)
  local function drop(label, menu)
    local d = CreateFrame("DropdownButton", nil, s, "WowStyle1DropdownTemplate")
    d:SetWidth(214)   -- ("Advanced (every setting)" and its translations whole)
    d:SetupMenu(menu)
    d.label = text(s, label, 110)
    return d
  end
  s.theme = drop("Theme", function(_, root)
    for _, c in ipairs(hud.THEME_ORDER) do
      root:CreateRadio(T(c[2]), function(v) return hud.getDB().theme == v end, function(v) hud.quietly("theme " .. v) end, c[1])
    end
  end)
  s.menu = drop("Menu", function(_, root)
    root:CreateRadio(T("Basic (short)"), function() return G.basic() end, function() G.setBasic(true) end)
    root:CreateRadio(T("Advanced (every setting)"), function() return not G.basic() end, function() G.setBasic(false) end)
  end)
  s.once = text(s, "This window opens once. /dhud setup brings it back.", 608, "GameFontDisableSmall")
  s.howto = button(s, "How-to", 122, function() G.howto() end)
  s.howto:SetPoint("BOTTOMLEFT", s, "BOTTOMLEFT", 18, 14)
  s.done = button(s, "Done", 122, function() if (G.pick or current()) == current() then s:Hide() else hud.setups.apply(G.pick) end end)
  s.done:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", -18, 14)
  s:SetScript("OnHide", function() saved().open = nil; G.pick = nil end)
  G.setup = s
  return s
end

-- laid out by the height each text takes, which a language changes
function G.paintSetup()
  local s = G.setup
  if not (s and s:IsShown()) then return end
  local db = hud.getDB()
  local pick = G.pick or current()
  local y = -36
  local function line(t, gap, x) put(t, s, x or 20, y); y = y - tall(t) - gap end
  line(s.intro, 12)
  line(s.ask, 8)
  local h = 0
  for _, b in ipairs(s.tiles) do h = max(h, 34 + PIC + 8 + tall(b.body) + 10) end
  for i, b in ipairs(s.tiles) do b:SetSize(TILE, h); put(b, s, 20 + (i - 1) * (TILE + 10), y); paintTile(b, b.id == pick) end
  y = y - h - 8
  line(s.note, 14)
  local top = y
  line(s.start, 4)
  put(s.always, s, 16, y); y = y - 26
  put(s.compact, s, 16, y); y = y - 30
  for i, d in ipairs({ s.theme, s.menu }) do   -- beside them
    local at = top - 14 - (i - 1) * 32
    put(d.label, s, 340, at - 6)
    d:ClearAllPoints(); d:SetPoint("TOPRIGHT", s, "TOPRIGHT", -18, at)
    if d.GenerateMenu then d:GenerateMenu() end
  end
  y = min(y, top - 14 - 64 - 4)
  line(s.once, 0)
  s:SetHeight(-y + 14 + 22 + 14)
  s.always:SetChecked(db.showAlways ~= false)
  local wild = db.theme == "wildshape"   -- Compact isn't offered there, as on the menu
  s.compact:SetChecked(hud.compactOn()); s.compact:SetEnabled(not wild)
  s.compact.label:SetFontObject(wild and "GameFontDisable" or "GameFontHighlight")
  local change = pick ~= current()
  LOC.fix(s.done, change and "Use this setup (reloads your UI)" or "Done")
  s.done:SetWidth(change and 260 or 122)
end

function G.openSetup()
  if InCombatLockdown() then hud.say(T("not in combat.")); return end
  local s = G.setup or buildSetup()
  if s:IsShown() then s:Hide(); return end
  s:Show()
  saved().open = true
  G.paintSetup()
end

-- The first login with it: a new player gets the Basic menu, an updating one keeps theirs. Also after a reload it was
-- open for. In a fight it waits for the end.
function G.first()
  local g = saved()
  if g.seen and not g.open then return end
  if InCombatLockdown() then G.wait = true; return end
  if not g.menu then g.menu = hud.fresh and "basic" or "advanced" end
  g.seen = true
  if not (G.setup and G.setup:IsShown()) then G.openSetup() end
end

---------------------------------------------------------------------------------------------
-- The How-to: its pages. Every sentence is what the code does; one that stops being true is a bug.
---------------------------------------------------------------------------------------------
local GOLD = "ffffd100"
local function K(a, b, colour) return "|c" .. (colour or GOLD) .. a .. "|r  " .. b end
local function cmd(c, b) return K("/dhud " .. c, b) end

local PAGES = {
  { title = function() return T("Getting started") end, body = function() return {
    FORMS and T("DevilHUD sits under your character and changes with your form. Your spells appear on it as you learn them, and potions while you carry them.")
      or T("DevilHUD sits under your character and follows your spec. Your spells appear on it as you learn them, and potions while you carry them."),
    K("/dhud", T("opens the menu. Escape closes it.")),
    K(T("Move it"), T("untick Lock in the menu, drag the HUD where you want it, then tick Lock again.")),
    K(T("Too big or too small?"), T("Scale, in the menu.")),
    K(T("Too much on it?"), FORMS and T("Compact draws it in and takes the names off (every theme but Wildshape).") or T("Compact draws it in and takes the names off.")),
    T("Basic is a short menu, Advanced has every setting. The button at the bottom of each opens the other."),
    T("These windows close when a fight starts. The HUD stays."),
  } end },
  { title = function() return T("Reading the HUD") end, show = true, body = function()
    local t = {
      K(T("Bars"), T("your health, then your mana, rage or energy.")),
      K(T("Top row"), FORMS and T("the moves you use most in this form.") or T("the moves you use most in this spec.")),
    }
    if not hud.noUtil then t[#t + 1] = K(T("Utility row"), T("more moves. Off at first: Show Utility Row, in the Advanced menu.")) end
    t[#t + 1] = K(T("Bottom row"), T("longer cooldowns, your buffs, your potion and your racial."))
    t[#t + 1] = K(T("Warnings"), T("out of combat, when a buff you should have is missing."))
    t[#t + 1] = T("Click Show me to see each part named on your own HUD. Click it again to hide the names.")
    return t
  end },
  { title = function() return T("What the colours mean") end, body = function()
    local t = {
      K(T("Gold glow"), T("use it now: a proc is up, or a move you can only use at certain moments is ready."), "ffffd133"),
      K(T("Green glow"), T("it's working: the time left is on the icon."), "ff33ff4d"),
      K(T("Red glow"), T("a buff you should have is missing."), "ffff4033"),
      K(T("Blue icon"), T("not enough mana, rage or energy."), "ff8099ff"),
      K(T("Red icon"), hud.CLASS == "WARRIOR" and T("your target is out of range, you're in the wrong stance, or it needs a shield.")
        or T("your target is out of range."), "ffff6060"),
      K(T("Grey with a timer"), T("cooling down."), "ffb0b0b0"),
      K(T("Grey without one"), T("not up, or you can't use it right now."), "ffb0b0b0"),
      T("The small number on an icon is its stacks, its charges, or how many you carry."),
    }
    return t
  end },
  { title = function() return T("Edit mode") end, body = function() return {
    T("Open it with Edit mode in the Advanced menu, or /dhud edit. Not in a fight."),
    K(T("Move it all"), T("drag the HUD.")),
    K(T("Move a part"), T("click the HUD, then drag one of its boxes. On the HUD it stacks with the others; anywhere else it stands on its own.")),
    K(T("Move an icon"), T("drag it onto another slot, or anywhere on your screen.")),
    K(T("Hide an icon"), T("right-click it. Right-click it again to bring it back.")),
    K(T("Remove an icon"), T("drag it to the trash can.")),
    K(T("Settings"), T("click a part to see its own.")),
    FORMS and T("Each form keeps its own layout: pick the form in the Edit mode window. It saves as you go.")
      or T("Each spec keeps its own layout: pick the spec in the Edit mode window. It saves as you go."),
  } end },
  { title = function() return T("Adding spells, items, macros") end, body = function() return {
    T("Open Edit mode and click Add icons..."),
    FORMS and T("The list has the spells of your other forms and your race's racials. Tick one, or drag it onto a slot.")
      or T("The list has the spells of your other specs and your race's racials. Tick one, or drag it onto a slot."),
    T("A spell from your spellbook, an item from your bags or a macro can be dragged onto a slot too."),
    T("Grey in the list: not learned yet. It shows once you learn it."),
    T("To take one off, drag it to the trash can. Add icons... brings it back."),
  } end },
  { title = function() return T("Action bar mode and keys") end, body = function() return {
    T("The HUD only shows, and lets your clicks through. With Action bar mode on, its icons are buttons you can click or press."),
    T("Turn it on in the Advanced menu. Your UI reloads."),
    K(T("Set your own"), T("Set keys... in Edit mode: point at a slot and press a key. Escape clears it.")),
    T("Set keys... works for UI Mode's bars too."),
  } end },
  { title = function() return T("Consumables") end, body = function() return {
    FORMS and T("A small bag for your potions, elixirs, food and the like, one for each spec. Tick Show Consumables in the Basic menu, or type /dhud consumables on.")
      or T("A small bag for your potions, elixirs, food and the like, one for each spec. Tick Show Consumables in the menu."),
    T("It starts with a suggested Basic set."),
    K(T("Add one"), T("point at the bag and click the +, or drag it in from your bags.")),
    K(T("Use one"), T("right-click it.")),
    K(T("Change one"), T("click it for what can replace it.")),
    K(T("Take one out"), T("Shift-click it.")),
    K(T("More"), T("right-click the bag's title for the suggested sets and what you carry.")),
  } end },
  { title = function() return T("UI Mode") end, body = function() return {
    T("The HUD's own action bars take the place of the game's, on the same slots: your spells, macros and keys stay as they are."),
    T("Turn it on with /dhud setup, or UI Mode... in the menu. Your UI reloads."),
    K(T("Centered UI"), T("in the same window, puts Action Bar 1 under the HUD, 2 and 3 beside it, and XP and reputation at the top of the screen.")),
    K(T("Place them"), T("in Edit mode, with the micro menu and the bag bar. Click a bar for its rows, size and spacing.")),
    K(T("Move a spell"), T("hold Shift and drag it to another slot.")),
    K(T("Hide"), T("tick what you don't want on your screen. Hidden parts still show in Edit mode.")),
    T("Turn it off and the game's bars come back as they were."),
  } end },
  { title = function() return T("Share codes") end, body = function() return {
    K(T("Export"), T("in the Advanced menu, gives a code for your layout. Copy it and send it to anyone with the same HUD.")),
    K(T("Import"), T("takes a code and puts that layout on your HUD. Your theme, scale and other settings stay yours.")),
  } end },
  { title = function() return T("Commands") end, body = function()
    local t = {
      K("/dhud", T("the menu.")),
      cmd("setup", T("the setup window.")),
      cmd("help", T("this window.")),
      cmd("edit", T("Edit mode.")),
      cmd("uimode", T("UI Mode.")),
      cmd("always on/off", T("off shows the HUD in combat only.")),
      cmd("scale 1.3", T("its size, 0.5 to 2.5.")),
      cmd("lock", T("and unlock: drag the HUD.")),
      cmd("hide", T("and show: the whole HUD.")),
      cmd("test", T("lights every icon for 15 seconds.")),
      cmd("showall", T("every icon, learned or not. Again to end it.")),
      cmd("status", T("the full list, in your chat.")),
      cmd("debug", T("what to send me when something is wrong.")),
      cmd("reset", T("everything back to how it came.")),
    }
    if not FORMS then table.insert(t, 6, cmd("spec auto", T("follows your talent points. Or a spec's name."))) end
    return t
  end, tight = true },
  { title = function() return T("Something missing?") end, body = function() return {
    K(T("A spell"), T("it shows once you've learned it. /dhud showall shows every one.")),
    K(T("An icon you had"), T("open Edit mode. A hidden one is grey there: right-click it. One you took off is in Add icons...")),
    K(T("The whole HUD"), T("tick Show HUD always in the menu, or type /dhud show.")),
    FORMS and K(T("The wrong display"), T("out of form, Caster HUD in the menu picks which one you see."))
      or K(T("The wrong spec"), T("pick yours in the menu, or Auto to follow your talent points.")),
    K(T("Still stuck?"), T("type /dhud debug and paste what it shows into a comment on the add-on's CurseForge page.")),
  } end },
}
G.PAGES = PAGES

local function bodyOf(p) return table.concat(p.body(), p.tight and "\n" or "\n\n") end

---------------------------------------------------------------------------------------------
-- Show me: the game's Edit Mode highlight round each part of the live HUD, its name beside it
---------------------------------------------------------------------------------------------
local SHOW = {}
-- the box round the shown frames of a list, in the screen's units; nil with none shown, or a place the game hides
local function bounds(list)
  local ui, l, b, r, t = UIParent:GetEffectiveScale(), nil, nil, nil, nil
  for _, f in ipairs(list) do
    if f:IsVisible() and not (f.def and hud.iconFloat and hud.iconFloat(f.def)) then
      local x, y, w, h = f:GetRect()
      if x and not (secret(x) or secret(y) or secret(w) or secret(h)) then
        local k = f:GetEffectiveScale() / ui
        x, y, w, h = x * k, y * k, w * k, h * k
        l, b = l and math.min(l, x) or x, b and math.min(b, y) or y
        r, t = r and max(r, x + w) or x + w, t and max(t, y + h) or y + h
      end
    end
  end
  if l then return l, b, r, t end
end
local function parts()
  local top, bottom, util = hud.slotFrames()
  local db = hud.getDB()
  local names = db.nametags ~= false and not hud.compactOn() and 14 or 4   -- the names under a row are part of it
  local t = { { "Bars", hud.BARS, 3 }, { "Top row", top, names }, { "Bottom row", bottom, names }, { "Warnings", { hud.warnText }, 3 } }
  if not hud.noUtil then table.insert(t, 3, { "Utility row", util, names }) end
  return t
end
function SHOW.paint()
  if not hud:IsVisible() or E.on then G.showMe(false); return end
  SHOW.boxes = SHOW.boxes or {}
  for _, p in ipairs(parts()) do
    local m = SHOW.boxes[p[1]]
    local l, b, r, t = bounds(p[2])
    if p[1] == "Warnings" and (hud.warnText:GetText() or "") == "" then l = nil end
    if l and not m then
      m = CreateFrame("Frame", nil, SHOW.holder)
      E.paintBox(m, false)
      if type(m.Center) == "table" then m.Center:SetAlpha(0.35) end
      m.label = m:CreateFontString(nil, "OVERLAY", "GameFontNormal")
      m.label:SetPoint("RIGHT", m, "LEFT", -12, 0)
      SHOW.boxes[p[1]] = m
    end
    if m then
      m:SetShown(l ~= nil)
      if l then
        m:ClearAllPoints()
        m:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l - 8, b - p[3]); m:SetSize(r - l + 16, t - b + p[3] + 4)
        m.label:SetText(T(p[1]))
      end
    end
  end
end
function G.showMe(on)
  if on and E.on then hud.say(T("Not while Edit mode is open.")); return end
  if on and not hud:IsShown() then hud.say(T("The HUD is hidden. /dhud show brings it back.")); return end
  if not SHOW.holder then
    if not on then return end
    SHOW.holder = CreateFrame("Frame", "DevilHUDShowMe", UIParent)
    SHOW.holder:SetAllPoints(); SHOW.holder:SetFrameStrata("HIGH"); SHOW.holder:Hide()
    SHOW.holder:SetScript("OnUpdate", function(self, dt)
      self.t = (self.t or 0) + dt
      if self.t > 0.25 then self.t = 0; SHOW.paint() end
    end)
  end
  hud.showMe = on or nil   -- hud.applyShown: the HUD in full, also where it shows only in combat or fades when idle
  SHOW.holder:SetShown(on)
  hud.applyShown(hud.testing)
  if on then SHOW.paint() end
  local h = G.how
  if h then if on and SHOW.holder:IsShown() then h.show:LockHighlight() else h.show:UnlockHighlight() end end
end
function G.showing() return SHOW.holder and SHOW.holder:IsShown() or false end

---------------------------------------------------------------------------------------------
-- The How-to window
---------------------------------------------------------------------------------------------
local BODY = 370
local function buildHowto()
  local h = window("HowTo", 636, 420, "DevilHUD how-to")
  h:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
  h.topics = {}
  for i in ipairs(PAGES) do
    local r = CreateFrame("Button", nil, h)
    r:SetSize(212, 26); r:SetPoint("TOPLEFT", h, "TOPLEFT", 12, -32 - (i - 1) * 27)
    r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(); r.bg:SetColorTexture(1, 0.82, 0, 0.22)
    r.over = r:CreateTexture(nil, "HIGHLIGHT"); r.over:SetAllPoints(); r.over:SetColorTexture(1, 1, 1, 0.06)
    r.label = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.label:SetPoint("LEFT", 10, 0); r.label:SetPoint("RIGHT", -4, 0)
    r.label:SetJustifyH("LEFT"); r.label:SetWordWrap(false)
    r:SetScript("OnClick", function() G.turn(i) end)
    h.topics[i] = r
  end
  local d = h:CreateTexture(nil, "ARTWORK")
  d:SetColorTexture(0.45, 0.42, 0.35, 0.8); d:SetWidth(1)
  d:SetPoint("TOPLEFT", h, "TOPLEFT", 234, -30); d:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 234, 10)
  h.head = text(h, nil, BODY, "GameFontNormalLarge"); h.head:SetPoint("TOPLEFT", h, "TOPLEFT", 250, -36)
  h.body = text(h, nil, BODY); h.body:SetPoint("TOPLEFT", h, "TOPLEFT", 250, -64)
  h.show = button(h, "Show me", 122, function() G.showMe(not G.showing()) end)
  h.show:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 250, 16)
  h.next = button(h, "Next", 100, function() G.turn((saved().page or 1) + 1) end)
  h.next:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", -18, 16)
  h.back = button(h, "Back", 100, function() G.turn((saved().page or 1) - 1) end)
  h.back:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", -124, 16)
  h:SetScript("OnHide", function() G.showMe(false) end)
  G.how = h
  return h
end

function G.paintHowto()
  local h = G.how
  if not (h and h:IsShown()) then return end
  local n = max(1, math.min(#PAGES, floor(tonumber(saved().page) or 1)))
  if h.lang ~= LOC.lang then   -- the same height for every page, the longest one's in this language
    h.lang = LOC.lang
    local most = 0
    for _, p in ipairs(PAGES) do h.body:SetSpacing(p.tight and 5 or 0); h.body:SetText(bodyOf(p)); most = max(most, tall(h.body)) end
    h:SetHeight(max(420, 64 + most + 54))
  end
  local p = PAGES[n]
  h.head:SetText(p.title())
  h.body:SetSpacing(p.tight and 5 or 0)
  h.body:SetText(bodyOf(p))
  for i, r in ipairs(h.topics) do
    r.label:SetText(PAGES[i].title())
    r.label:SetFontObject(i == n and "GameFontHighlight" or "GameFontNormal")
    r.bg:SetShown(i == n)
  end
  h.show:SetShown(p.show or false)
  h.back:SetEnabled(n > 1); h.next:SetEnabled(n < #PAGES)
end
function G.turn(n)
  if G.showing() then G.showMe(false) end
  saved().page = max(1, math.min(#PAGES, n))
  G.paintHowto()
end
function G.howto(page)
  local h = G.how or buildHowto()
  if h:IsShown() and not page then h:Hide(); return end
  if InCombatLockdown() then hud.say(T("not in combat.")); return end
  if page then saved().page = page end
  h:Show()
  G.paintHowto()
end

-- a setting or the language changed somewhere (core.lua's refreshMenu)
function G.refresh() G.paintSetup(); G.paintHowto() end
function G.status() return T("How-to: /dhud help. Setup window: /dhud setup.") end

---------------------------------------------------------------------------------------------
local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_ENTERING_WORLD")
boot:RegisterEvent("PLAYER_REGEN_DISABLED")
boot:RegisterEvent("PLAYER_REGEN_ENABLED")
boot:SetScript("OnEvent", function(self, e)
  if e == "PLAYER_ENTERING_WORLD" then
    self:UnregisterEvent(e)
    C_Timer.After(2, G.first)
  elseif e == "PLAYER_REGEN_DISABLED" then
    if G.setup and G.setup:IsShown() then G.setup:Hide() end
    if G.how and G.how:IsShown() then G.how:Hide() end
  elseif G.wait then
    G.wait = nil
    G.first()
  end
end)
