-- DevilHUD: the three setups and Set keys. Built by ClassHUD\dev\build.py from src\setups.lua as DevilHUD_Setups.lua.
--
-- The setup window (src\guide.lua) asks for one of:
--   "hud"     HUD only: the game's bars, the HUD shows.
--   "total"   UI Mode: the HUD's own bars in place of the game's (src\totalui.lua), where the game's stood.
--   "center"  Centered UI: UI Mode's bars in a layout of ours. The HUD at the bottom of the screen, Action Bar 1 under it, 2 and 3 beside
--             it as two blocks level with its rows, the XP and reputation bars at the top.
-- 2026-12-24 [A]. The third was the HUD in Action Bar 1's place for a night. His, once he had it in game: "huds have always been for info
-- not for clickability ... we provide the layouts. they choose where spells go", and "the way we salvage this is just leaving action bar 1
-- underneath the hud and moving the xp/rep bars to the top. bars 2 and 3 on the left and right are totally fine".
-- Going into "center" keeps what it is about to change (ST.apply) and going out puts it back; how "center" was left is kept too.
-- The bars and the HUD's place are worked out from where the rows really are (scale, theme, spacing, class, spec and form all move them),
-- again whenever the HUD is laid out anew (ST.changed, ST.scan, ST.follow). A bar or the HUD moved by hand is the player's from then on;
-- Reset To Default Position puts it back.
--
-- Saved: db.setup = { center = true while in it, home = { x, y } (the HUD's spot as set here; another one in db.x / db.y = moved by
-- hand), rows = the top row's height every page is held at (ST.hold), back = what it changed, kept = "center" as it was left }; in a bar of db.tui.bars: beside = "under" | "left" | "right",
-- ownSize = true (its Icon Size picked by hand).

local hud = _G["DevilHUDFrame"]
if not hud then return end   -- Class HUD stepped aside (the class's own HUD is loaded), or no file for this class

local E, LOC, TU, B, G = hud.edit, hud.LOC, hud.tui, hud.bar, hud.guide
local function T(s) return LOC.T(s) end
local max, min, floor, abs = math.max, math.min, math.floor, math.abs

local ST = { at = {}, pages = {}, up = {} }   -- at[n]: where bar n goes, from the screen's centre; pages[mode]: that page's rows (ST.scan);
                                             -- up[mode]: how far that page is raised so its rows stand where the others' do (ST.hold)
hud.setups = ST

local EDGE = 4      -- Action Bar 1 this far from the bottom of the screen
local UNDER = 4     -- and this far under the HUD's lowest line
local GAP = 4       -- between it and the bars beside it, as between a bar's own icons
local SMALL, SNUG, LARGE, MOST = 23, 30, 58, 90   -- the icons' size: 50 %, 67 %, 130 % and 200 %
local ARRIVE = 1   -- the HUD's scale as this setup comes in (his, 2026-12-24: "our presets should be a bit smaller")
local LINE = 14     -- the reminder line's height
local PERCH = 6     -- the HUD over UI Mode's bars

local function kept()   -- for reading (none is made)
  local db = hud.getDB and hud.getDB()
  return db and type(db.setup) == "table" and db.setup or {}
end
local function box()
  local db = hud.getDB()
  db.setup = type(db.setup) == "table" and db.setup or {}
  return db.setup
end
function ST.now()
  local db = hud.getDB and hud.getDB()
  if not (db and type(db.tui) == "table" and db.tui.on) then return "hud" end
  return kept().center and "center" or "total"
end

---------------------------------------------------------------------------------------------
-- What "center" changes, kept and put back: the HUD's place (every spec's or form's own too) and its scale, the eight bars, and the game's
-- bottom stack (XP, reputation, stance, pet, totem and leave-vehicle bars). Action bar mode and Show HUD always are the player's own,
-- untouched (his, 2026-12-24: "you dont need to remove clickable icons").
---------------------------------------------------------------------------------------------
local PARTS = { "turep", "tuxp", "tustance", "tupetbar", "tutotem", "tuleave" }
local function copy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = copy(x) end
  return t
end
local function clearSpots()
  local db = hud.getDB()
  for f, S in pairs(db.sockets or {}) do
    S.spot = nil
    if not next(S) then db.sockets[f] = nil end
  end
  if db.sockets and not next(db.sockets) then db.sockets = nil end
end
local function setParts(place, size)
  local s = TU.saved()
  for field, from in pairs({ place = place, size = size }) do
    local t = type(s[field]) == "table" and s[field] or {}
    for _, key in ipairs(PARTS) do t[key] = copy(from[key]) end
    s[field] = next(t) and t or nil
  end
end
local function take()
  local db, s = hud.getDB(), TU.saved()
  local t = { x = db.x, y = db.y, scale = db.scale, home = copy(kept().home), bars = copy(s.bars or {}),
    spots = {}, place = {}, size = {},
    bag = type(db.cons) == "table" and { db.cons.left, db.cons.top } or nil }   -- (the consumables bag's place)
  for f, S in pairs(db.sockets or {}) do t.spots[f] = copy(S.spot) end
  for _, key in ipairs(PARTS) do
    t.place[key] = type(s.place) == "table" and copy(s.place[key]) or nil
    t.size[key] = type(s.size) == "table" and s.size[key] or nil
  end
  return t
end
local function put(t)
  local db, s = hud.getDB(), TU.saved()
  db.x, db.y, db.scale = t.x, t.y, t.scale
  box().home = copy(t.home)
  s.bars = copy(t.bars)
  clearSpots()
  for f, at in pairs(t.spots) do
    db.sockets = db.sockets or {}
    db.sockets[f] = db.sockets[f] or {}
    db.sockets[f].spot = copy(at)
  end
  setParts(t.place, t.size)
  if type(db.cons) == "table" and t.bag then db.cons.left, db.cons.top = t.bag[1], t.bag[2] end
end
-- the kept places go with the rest when the screen changes size (hud.settle)
hud.walks[#hud.walks + 1] = function(each)
  local b = kept()
  if type(b.home) == "table" then each(b.home, 1, 2, hud.getDB().scale or 1) end
  if type(b.perch) == "table" then each(b.perch, 1, 2, hud.getDB().scale or 1) end
  for _, name in ipairs({ "back", "kept", "big", "small" }) do
    local t = b[name]
    if type(t) == "table" then
      local k = t.scale or 1
      each(t, "x", "y", k)
      if t.home then each(t.home, 1, 2, k) end
      for _, at in pairs(t.spots or {}) do each(at, 1, 2, k) end
      for _, c in pairs(t.bars or {}) do if c.x and c.y then each(c, "x", "y", 1) end end
      for _, at in pairs(t.place or {}) do each(at, 1, 2, 1) end
      if t.bag and t.bag[1] and t.bag[2] then each(t.bag, 1, 2, 1) end
    end
  end
end

---------------------------------------------------------------------------------------------
-- Where the HUD's rows are
---------------------------------------------------------------------------------------------
-- The page laid out now, HUD units from the screen's centre: l, r, b, t round its rows (every slot, the empty ones too; not a row or an
-- icon standing on its own), top (the bars above them) and low (the reminder line under them).
local ROW = { "top", "bottom", "util" }
function ST.measure()
  local db = hud.getDB()
  local mid, H, give = hud.bmY or 0, hud.nativeH or hud:GetHeight(), hud.squeezeGive or 0
  local top = mid + (H - give) / 2   -- the rows hang from the HUD's top
  local S = db.sockets and db.sockets[hud.layoutForm()]
  local alone = S and S.pfloat or {}
  local lists, o, last = { hud.slotFrames() }, nil, nil
  for i, row in ipairs(ROW) do
    local list = lists[i]
    if list and list.rowW and not alone[row] then
      local l, t = (hud.bmX or 0) + list.rowX0, top + list.rowY0
      local r, b = l + list.rowW, t - list.rowSize
      if not o or b < o.b then last = row end
      if o then o.l, o.r, o.b, o.t = min(o.l, l), max(o.r, r), min(o.b, b), max(o.t, t) else o = { l = l, r = r, b = b, t = t } end
    end
  end
  if not o then return end
  o.top = max(top, o.t)
  local bars = E.pieceHidden("bars") and 0 or (hud.barsW or 300) / 2   -- how wide the health and power bars are
  o.bl, o.br = min(o.l, (hud.bmX or 0) - bars), max(o.r, (hud.bmX or 0) + bars)
  -- the names under the last row's icons, or its frames; the health and power bars, stacked last
  o.low = min(o.b - (db.nametags ~= false and not hud.namesCovered(last) and hud.nameSize() + 5 or 4), top + (hud.wsLift or 0) - 70 - (hud.rowShift or 0))
  if not (alone.warn or E.pieceHidden("warn")) then
    local over = ST.warnOver()
    if over then o.top = max(o.top, top + over + LINE)
    else
      local _, wy = hud.layoutRel("warn")
      o.low = min(o.low, mid - (H - give) / 2 + 2 + wy - give + ST.warnUp())
    end
  end
  o.top = o.top + (hud.wsLift or 0)   -- (Wildshape: room for the mana bar a form shows, which isn't up as its page is measured from another)
  return o
end
-- The top row at one height on every page (his, 2026-12-24: "when i shift into cat/bear form the bars drop just an inkling of distance"). The
-- HUD hangs from its middle and the forms are of different heights: combo pips, mana under rage and energy, and Wildshape's pull on the rows
-- while one bar shows. So the page is raised or lowered by the difference, and the bars over the icons grow upward. Which height doesn't
-- matter (home sees to where the HUD stands): the first page's. True when it changed: the core lays out again (hud.applyLayout).
function ST.hold()
  local m = hud.layoutForm()
  local list, up = hud.slotFrames(), 0
  local S = hud.getDB().sockets
  S = S and S[m]
  if ST.now() ~= "hud" and list and list.rowW and not (S and S.pfloat and S.pfloat.top) then
    local rel = ((hud.nativeH or hud:GetHeight()) - (hud.squeezeGive or 0)) / 2 + list.rowY0
    local b = box()
    b.rows = b.rows or rel
    up = b.rows - rel
  end
  if abs(up - (ST.up[m] or 0)) < 0.01 then return false end
  ST.up[m] = up
  return true
end
-- The reminder line over the bars (his, 2026-12-24: "Move warnings above the resource bars"), so the HUD stands right on Action Bar 1: how far over
-- the frame's top. nil where the player gave it another place: on its own, or anywhere but last in the HUD's order.
function ST.warnOver()
  if ST.now() == "hud" then return end
  local S = hud.getDB().sockets
  S = S and S[hud.layoutForm()]
  if S and (S.pfloat and S.pfloat.warn or S.order and S.order[#S.order] ~= "warn") then return end
  local over = hud.overBars()
  if ST.sideTop then   -- and clear of the bars beside it: the line can be wider than the HUD
    over = max(over, (ST.sideTop + GAP) / (hud.getDB().scale or 1) - (hud.bmY or 0) - ((hud.nativeH or hud:GetHeight()) - (hud.squeezeGive or 0)) / 2)
  end
  return over
end
function ST.warnUp()   -- from its place on the frame's bottom
  if ST.now() == "hud" then return 0 end
  local over = ST.warnOver()
  if over then
    local held = E.drag   -- (a drag in Edit mode comes on top)
    E.drag = nil
    local _, wy = hud.layoutRel("warn")
    E.drag = held
    return hud:GetHeight() + over - 2 - wy + (hud.squeezeGive or 0)
  end
  local S = hud.getDB().sockets
  S = S and S[hud.layoutForm()]
  return S and S.pfloat and S.pfloat.warn and 0 or hud.wsLift or 0   -- as far under the rows in every form: Wildshape's pull takes it up too
end
-- Every page's rows: the druid's every form, laid out in turn (the HUD's own update, with hud.bmForce naming the page, as Action bar mode
-- does it, src\bar.lua B.capture, which measures them itself while it is on); the others' one, the spec you're in. In Edit mode the page
-- on show. Out of combat, a moment after the HUD was laid out anew.
local function pageOf() return { box = ST.measure(), hx = hud.bmX, hy = hud.bmRest, scale = hud.getDB().scale } end
function ST.scan()
  if E.on or hud.testing then ST.pages[hud.modeKey] = pageOf(); return end
  if not hud.barPaged then ST.pages = { [hud.modeKey] = pageOf() }; return end   -- (another spec's may be of another width)
  if B.on() then return end
  local pages, _, modes = {}, B.formDriver()
  ST.scanning = true
  local ok, err = pcall(function()
    for _, m in ipairs(modes) do
      hud.bmForce = m
      hud.rebuild()
      pages[m] = pageOf()
    end
  end)
  hud.bmForce = nil
  hud.rebuild()
  ST.scanning = false
  if ok then ST.pages = pages else geterrorhandler()(err) end
end
-- whether the page on show stands where it was measured
local function still()
  local db = hud.getDB()
  local e = (B.on() and B.captured and B.snap or ST.pages)[hud.modeKey]
  local o = e and e.box and ST.measure()
  if not o or e.hx ~= hud.bmX or e.hy ~= hud.bmRest or e.scale ~= db.scale then return false end
  for f, v in pairs(o) do if abs(v - (e.box[f] or 0)) > 0.1 then return false end end
  return true
end
local function late()
  if InCombatLockdown() then ST.wait = true; return end   -- (after the fight: the events, below)
  if not TU.built then C_Timer.After(0.5, late); return end
  ST.due = nil
  local anew = ST.anew
  ST.anew = nil
  if not anew and still() then return end   -- (another form, and nothing else)
  ST.scan()
  ST.follow()
end
-- Centered UI, or UI Mode with the HUD standing over its bars (ST.perch)
local function live()
  local now = ST.now()
  return now == "center" or now == "total" and kept().perch ~= nil
end
-- the HUD is laid out anew: a setting, a bag, the spellbook, another spec (src\bar.lua, B.changed)
function ST.changed()
  if ST.scanning or not live() then return end
  ST.anew = true
  if not ST.due then ST.due = true; C_Timer.After(0.3, late) end
end
-- a page's icons, each time they are picked: more than were measured, or a page not seen yet, and the bars make room
local sizes = {}
function ST.lists(m, top, bot, util)
  if ST.scanning or not live() then return end
  local n = { #top, #bot, util and #util or 0 }
  local was = ST.pages[m] and sizes[m]
  if was and n[1] <= was[1] and n[2] <= was[2] and n[3] <= was[3] then return end
  sizes[m] = n
  ST.changed()
end
-- the HUD moved or scaled: at once while it is dragged in Edit mode
function ST.moved()
  if ST.scanning or not live() then return end
  if E.on then ST.follow(true)
  elseif not ST.due then ST.due = true; C_Timer.After(0.3, late) end
end
-- Every page's together, screen units from the centre: the druid's rows are not equally wide in every form, and no bar may move in a
-- fight, so the blocks stand clear of the widest. A form with a place of its own is left out while any stands at the shared one.
function ST.box()
  local db, snap = hud.getDB(), B.on() and B.captured and B.snap or ST.pages
  local k, o, shared = db.scale or 1, nil, true
  for pass = 1, 2 do
    local dx, dy = 0, 0
    for m, e in pairs(snap) do
      local own = db.sockets and db.sockets[m] and db.sockets[m].spot
      if e.box and (pass == 1 and not own or pass == 2 and m == hud.modeKey) then
        local q = e.box
        if o then
          o.l, o.r, o.b, o.t, o.top, o.low = min(o.l, q.l), max(o.r, q.r), min(o.b, q.b), max(o.t, q.t), max(o.top, q.top), min(o.low, q.low)
          o.bl, o.br = min(o.bl, q.bl), max(o.br, q.br)
        else o = copy(q) end
        if m == hud.modeKey then dx, dy = (hud.bmX or 0) - e.hx, (hud.bmRest or 0) - e.hy end   -- moved since (a drag in Edit mode; not ST.hold's lift)
      end
    end
    if o then
      o.l, o.r, o.b, o.t, o.top, o.low = o.l + dx, o.r + dx, o.b + dy, o.t + dy, o.top + dy, o.low + dy
      o.bl, o.br = o.bl + dx, o.br + dx
      shared = pass == 1
      break
    end
  end
  if not o then
    o = ST.measure()
    if not o then return end
    local S = db.sockets and db.sockets[hud.layoutForm()]
    shared = not (S and S.spot)
  end
  for f, v in pairs(o) do o[f] = v * k end
  o.shared = shared
  return o
end

---------------------------------------------------------------------------------------------
-- The layout: the HUD, Action Bar 1 under it, 2 on its left, 3 on its right
---------------------------------------------------------------------------------------------
local function tenth(v) return floor(v * 10 + 0.5) / 10 end
local BESIDE = { "under", "left", "right" }
local function preset(n)   -- a bar as it first comes; its place and size are worked out by ST.sides
  local c = TU.barDB(n)
  c.icons, c.rows, c.pad, c.vertical, c.up, c.alpha, c.visible, c.ownSize = 12, n == 1 and 1 or 4, 2, nil, nil, nil, nil, nil
  c.right, c.shown, c.grid, c.beside = true, true, true, BESIDE[n]
end
function ST.sides(o)
  local db = hud.getDB()
  local w, h = hud.screenSize()
  local same = db.screen and db.screen[1] == w and db.screen[2] == h
  local moved
  local ground = EDGE - UIParent:GetHeight() / 2
  -- Two shapes, both his (2026-12-24). Wildshape: 2 and 3 level with Action Bar 1 and against its ends ("Yes B", as he had arranged his own; the
  -- vines and claws hang over them). Every other theme: 2 and 3 on top of 1, flush with its ends, the HUD between them ("snug in the action bars
  -- 2 and 3 on top of 1 at its ends"). The icons are of one size where that is enough; for a wide HUD 1's grow until it reaches under all of it.
  -- near: the frames of the icons and the HUD's meet (3 outside each, the HUD's at its scale; Plain has none).
  local one, was = TU.barDB(1), {}
  local near = db.theme == "plain" and 4 or 3 + 3 * (db.scale or 1)
  local function across(c) local d = TU.dims(c); return c.vertical and d.rows or d.per, d.gap end
  local n1, g1 = across(one)
  local n2, g2 = 0, GAP
  for n = 2, 3 do
    local c = TU.barDB(n)
    if c.beside and c.shown then local a, g = across(c); if a > n2 then n2, g2 = a, g end end
  end
  local room = UIParent:GetWidth() - 2 * EDGE
  local under = one.beside and one.shown
  local px1, px2
  local on = under and n2 > 0 and db.theme ~= "wildshape"
  local width = (on and o.br - o.bl or o.r - o.l) + 2 * near
  if on then
    local same = n1 > 2 * n2 and (width + 2 * (n2 - 1) * g2 - (n1 - 1) * g1) / (n1 - 2 * n2) or 999
    if same <= SNUG then px2 = max(SMALL, math.ceil(same - 0.001)); px1 = px2
    else px2 = SNUG; px1 = math.ceil((width + 2 * (n2 * (px2 + g2) - g2) - (n1 - 1) * g1) / n1 - 0.001) end
    if px1 > MOST or n1 * (px1 + g1) - g1 > room then on, width = false, o.r - o.l + 2 * near end   -- (a HUD too wide for it: level)
  end
  if not on then
    px1 = math.ceil((width - 2 * GAP - (n1 - 1) * g1) / n1 - 0.001)
    px1 = max(SMALL, floor(min(n1 == 12 and LARGE or 45, (room - 2 * GAP - (n1 - 1) * g1 - 2 * (n2 - 1) * g2) / (n1 + 2 * n2), px1)))
    px2 = px1
  end
  ST.on = on   -- (for the tests)
  for n = 1, 3 do
    local c = TU.barDB(n)
    was[n] = c.size
    if c.beside and not c.ownSize then c.size = (n == 1 and px1 or px2) / 45 * 100 end
  end
  local d1 = TU.dims(one)
  local foot = one.beside and max(o.low - UNDER - d1.h, ground) or max(o.low, ground)
  for _, n in ipairs({ 2, 3, 1 }) do
    local c = TU.barDB(n)
    if c.beside then
      local d = TU.dims(c)
      local x, y
      x, y = (o.l + o.r) / 2, foot + d.h / 2
      if n > 1 then
        local off = on and max(d1.w / 2 - d.w / 2, width / 2 + d.w / 2) or max(under and d1.w / 2 + GAP or 0, width / 2) + d.w / 2
        x = x + (c.beside == "left" and -off or off)
        if on then y = y + d1.h + GAP end
      end
      x, y = tenth(x), tenth(y)
      local at = ST.at[n]
      if not at or abs(at[1] - x) > 0.05 or abs(at[2] - y) > 0.05 or was[n] ~= c.size then
        ST.at[n] = { x, y }
        moved = moved or {}
        moved[#moved + 1] = n
      end
      if same then c.x, c.y = x, y end   -- (on another screen what is saved stays the first one's: hud.onScreen)
    end
  end
  return moved
end
-- where bar n of the block goes now; nil for any other bar, and before the rows are known (its saved place, the last one, then)
function ST.place(n)
  if ST.now() ~= "center" or not TU.barDB(n).beside then return end
  local at = ST.at[n]
  if at then return at[1], at[2] end
end

-- how far up the HUD's lowest line goes: over Action Bar 1
local function floorOf() return EDGE + TU.dims(TU.barDB(1)).h + UNDER end
-- The HUD's spot, moved so that Action Bar 1 fits under it. It stays the player's once they move it, or that bar.
local function home(o)
  local db, b = hud.getDB(), box()
  if not (b.home and o.shared and TU.barDB(1).beside) or E.on then return end
  if db.x ~= b.home[1] or db.y ~= b.home[2] then b.home = nil; return end
  local dy = floorOf() - UIParent:GetHeight() / 2 - o.low
  if abs(dy) <= 1 then ST.tried = nil; return end
  if ST.tried == tenth(dy) then return end   -- (tried: a move that changed nothing isn't made again; one that worked is forgotten above, or
                                             -- a second change needing the same lift was skipped: scale 1.6, 2.0, 2.5. 2026-12-24)
  ST.tried = tenth(dy)
  hud.settle()
  db.y = tenth(db.y + dy / (db.scale or 1))
  b.home = { db.x, db.y }
  hud.applyLayout()
  ST.changed()   -- laid out again there, then back here
  if B.on() then B.mark() end
  return true
end
-- After each layout, and as the HUD is moved in Edit mode. drag: only the bars, the rest a moment later.
function ST.follow(drag)
  if ST.now() == "total" then ST.perch(drag); return end
  if InCombatLockdown() or ST.now() ~= "center" or not TU.built then return end
  local o = ST.box()
  if not o then return end
  local moved = ST.sides(o)   -- (Action Bar 1's size first: the HUD stands over it)
  local top
  for n = 2, 3 do
    local c, at = TU.barDB(n), ST.at[n]
    if c.beside and c.shown and at then top = max(top or -9999, at[2] + TU.dims(c).h / 2) end
  end
  if top ~= ST.sideTop then
    ST.sideTop = top
    hud.placeWarn()
    if not drag then ST.changed() end   -- (the line's height is part of a page's: the cast bar stands over it)
  end
  for _, n in ipairs(moved or {}) do TU.layout(n); if not drag then TU.drawBar(n) end end
  local seen = ("%.1f %.1f %.1f %.1f"):format(o.l, o.r, o.top, o.low)   -- (the bars may stay on the bottom row while the HUD over them changes)
  if moved or seen ~= ST.seen then ST.seen, ST.unplaced = seen, true end
  if not drag and home(o) then return end   -- (it comes back here from its new place, where the bars may already stand)
  if drag then if ST.unplaced then TU.placeSoon() end return end
  if ST.unplaced then ST.unplaced = nil; TU.place() end
end

-- UI Mode: the HUD right over the bars and what stands on them, until the player moves it (his, 2026-12-25: "UI mode still needs to be adjusted")
local function placed()   -- (a form or spec with a place of its own)
  for _, S in pairs(hud.getDB().sockets or {}) do if S.spot then return true end end
end
local function perched()
  local db, p = hud.getDB(), kept().perch
  return ST.now() == "total" and p and db.x == p[1] and db.y == p[2] and not placed()
end
function ST.perch(drag)
  if drag or not kept().perch or InCombatLockdown() or not TU.built then return end
  if not perched() then box().perch = nil; TU.place(); return end   -- theirs now
  local o = not E.on and ST.box()
  if not o then return end
  local db, cx = hud.getDB(), UIParent:GetWidth() / 2
  ST.span = { min(o.l, o.bl) + cx, max(o.r, o.br) + cx }
  ST.heap = tenth(TU.heap(ST.span[1], ST.span[2]))
  local dy = ST.heap + PERCH - UIParent:GetHeight() / 2 - o.low
  if abs(dy) > 1 and ST.tried ~= tenth(dy) then
    ST.tried = tenth(dy)
    hud.settle()
    db.y = tenth(db.y + dy / (db.scale or 1))
    box().perch = { db.x, db.y }
    hud.applyLayout()
    ST.changed()   -- measured again there, then back here
    return
  end
  if abs(dy) <= 1 then ST.tried = nil end
  local seen = ("%.1f %.1f %.1f"):format(o.l, o.r, o.top)
  if seen ~= ST.seen then ST.seen = seen; TU.place() end   -- (the cast bar over it)
end
function ST.heaped()   -- the bars under it, placed anew: higher or lower than they were?
  if ST.scanning or not ST.span or not perched() then return end
  if abs(TU.heap(ST.span[1], ST.span[2]) - ST.heap) > 0.6 then ST.changed() end
end
-- where the game's cast bar goes while the HUD stands on the bars: over it
function ST.over()
  if ST.now() == "center" then return ST.block() end
  local o = perched() and ST.box()
  if not o then return end
  local cx = UIParent:GetWidth() / 2
  return { hl = o.l + cx, hr = o.r + cx, htop = o.top + UIParent:GetHeight() / 2 }
end

-- The whole of it as TU.stack and the corner need it, screen units from the bottom left: its sides, the blocks' top, the HUD's own, or nil
function ST.block()
  if ST.now() ~= "center" then return end
  local o = ST.box()
  if not o then return end
  local cx, cy = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
  local b = { l = o.l + cx, r = o.r + cx, t = o.t + cy, hl = o.l + cx, hr = o.r + cx, htop = o.top + cy, low = o.low + cy }
  for n = 1, 3 do
    local c = TU.barDB(n)
    local at = ST.at[n] or { c.x, c.y }
    if c.beside and c.shown and at[1] and at[2] then
      local d = TU.dims(c)
      b.l, b.r, b.t = min(b.l, at[1] - d.w / 2 + cx), max(b.r, at[1] + d.w / 2 + cx), max(b.t, at[2] + d.h / 2 + cy)
    end
  end
  return b
end
-- The left end of the bars around the HUD and their foot, from the screen's bottom left: the stance bar stands there (TU.stanceSpot)
function ST.foot()
  if ST.now() ~= "center" then return end
  local l, b
  for n = 1, 2 do
    local c = TU.barDB(n)
    local at = ST.at[n] or { c.x, c.y }
    if c.beside and c.shown and at[1] and at[2] then
      local d = TU.dims(c)
      l, b = min(l or 9999, at[1] - d.w / 2 + UIParent:GetWidth() / 2), min(b or 9999, at[2] - d.h / 2 + UIParent:GetHeight() / 2)
    end
  end
  return l, b
end
-- the XP and reputation bars' size while nobody picked one: what fits at the top between the unit frames on the left and the buffs and the
-- minimap on the right, where the game has them (527 from either side)
function ST.size(key, f)
  if key ~= "tuxp" and key ~= "turep" or ST.now() == "hud" then return end
  local w = f and f:GetWidth() or 0
  if w > 0 then return max(50, min(75, floor((UIParent:GetWidth() - 1054) / w * 20) * 5)) end
end

-- Reset To Default Position on a bar of the block
function ST.reset(n)
  if ST.now() ~= "center" or n > 3 then return false end
  local shown = TU.barDB(n).shown
  preset(n)
  TU.barDB(n).shown = shown
  ST.at[n] = nil
  local o = ST.box()
  for _, m in ipairs(o and ST.sides(o) or {}) do   -- (the others change with it: TU.reset draws only its own)
    if m ~= n then TU.layout(m); TU.drawBar(m) end
  end
  ST.changed()   -- and the HUD over them
  return true
end

-- the first time in: from the rows as they stand now, before the reload
local function build()
  local db, b = hud.getDB(), box()
  db.scale = min(db.scale or 1, ARRIVE)   -- (their own is in b.back, and comes back with it)
  local k = db.scale
  local x, y = hud.spot()
  local o = ST.measure()
  for n = 1, 3 do preset(n) end
  setParts({}, {})
  clearSpots()
  if o then
    for f, v in pairs(o) do o[f] = v * k end
    for _ = 1, 2 do   -- (Action Bar 1's size, then the HUD over it)
      ST.sides(o)
      db.x, db.y = 0, tenth(y + (floorOf() - UIParent:GetHeight() / 2 - o.low) / k)
      local dx, dy = (db.x - x) * k, (db.y - y) * k
      o.l, o.r, o.b, o.t, o.top, o.low = o.l + dx, o.r + dx, o.b + dy, o.t + dy, o.top + dy, o.low + dy
      o.bl, o.br = o.bl + dx, o.br + dx
      x, y = db.x, db.y
    end
    ST.sides(o)
    -- the consumables bag there: to its place in this setup (consumables.lua); another bar there: up, clear of it
    local up = o.top + 8
    local l, r = o.l - 200, o.r + 200
    local c, f = db.cons, hud.cons and hud.cons.frame
    if type(c) == "table" and c.left and c.top then   -- (not opened yet: about the size it will have)
      local bw, bh = (f and f:GetWidth() or 146) * (c.size or 100) / 100, (f and f:GetHeight() or 212) * (c.size or 100) / 100
      if c.left < r and c.left + bw > l and c.top - bh < up then c.left, c.top = nil, nil end
    end
    for n = 4, 8 do
      local c = TU.barDB(n)
      if c.shown and c.x and c.y then
        local d = TU.dims(c)
        if c.x - d.w / 2 < r and c.x + d.w / 2 > l and c.y - d.h / 2 < up then
          c.y = tenth(up + d.h / 2)
          up = up + d.h + 4
        end
      end
    end
  end
  b.home = { db.x, db.y }
end

---------------------------------------------------------------------------------------------
-- The switch. Out of combat, and the UI reloads: the game's bars and ours change places.
---------------------------------------------------------------------------------------------
local function own()   -- the HUD's place and scale
  local db = hud.getDB()
  local t = { x = db.x, y = db.y, scale = db.scale, spots = {}, perch = copy(kept().perch) }
  for f, S in pairs(db.sockets or {}) do t.spots[f] = copy(S.spot) end
  return t
end
local function putOwn(t)
  local db = hud.getDB()
  db.x, db.y, db.scale = t.x, t.y, t.scale
  clearSpots()
  for f, at in pairs(t.spots) do
    db.sockets = db.sockets or {}
    db.sockets[f] = db.sockets[f] or {}
    db.sockets[f].spot = copy(at)
  end
  box().perch = copy(t.perch)
end
-- UI Mode in and out: HUD only has its own place and scale (b.big), UI Mode another (b.small, while it's off). The first time in: smaller where
-- it was as large as it first comes, over the bars where it stood as it first comes; what the player set stays.
local function total(on)
  local db, b, d = hud.getDB(), box(), hud.defaults
  if on == (b.big ~= nil) then return end
  if not on then
    b.small = own()
    putOwn(b.big)
    b.big, b.perch = nil, nil
    return
  end
  b.big = own()
  if b.small then putOwn(b.small); b.small = nil; return end
  local fresh = db.x == d.x and db.y == d.y and not placed()
  if db.scale == d.scale then
    db.scale = ARRIVE
    if not fresh then   -- (theirs: it stays on its spot)
      local r = d.scale / ARRIVE
      db.x, db.y = tenth(db.x * r), tenth(db.y * r)
      for _, S in pairs(db.sockets or {}) do if S.spot then S.spot[1], S.spot[2] = tenth(S.spot[1] * r), tenth(S.spot[2] * r) end end
    end
  end
  if fresh then b.perch = { db.x, db.y } end
end
function ST.apply(id)
  if InCombatLockdown() then hud.say(T("not in combat.")); return end
  local was = ST.now()
  if id == was then return end
  if E.on then E.stop() end
  hud.settle()
  local db, s, b = hud.getDB(), TU.saved(), box()
  if not s.on then TU.copyGame() end   -- (the game's bars are on the screen: ours start as they stand)
  if was == "center" then
    b.kept = take()
    if b.back then put(b.back) end
    b.center, b.back = nil, nil
  end
  if id ~= "center" then total(id == "total") end
  if id == "center" then
    b.back = take()
    if b.kept then put(b.kept) else build() end
    b.center, b.kept = true, nil
  end
  s.on = id ~= "hud" and true or nil
  local a = hud.account
  if a and a.guide then a.guide.open = nil end   -- (the setup window has done its work)
  ReloadUI()
end
-- UI Mode switched off by its own box while in "center": the way back, the same as the setup window's
function ST.leaving() return ST.now() == "center" end
function ST.leaveText()
  return T("Leave Centered UI?\n\nYour bars and the HUD go back to where they were.\n\nYour UI reloads.")
end

---------------------------------------------------------------------------------------------
-- Set keys (Keybinds... in Edit mode), as Blizzard's Quick Keybind Mode: point at a slot, press a key. The HUD's slots (Action bar
-- mode's) and every bar of UI Mode's, by the game's own keybindings. Out of combat, in Edit mode, where the empty slots show.
---------------------------------------------------------------------------------------------
local K = { undo = {}, marks = {} }
ST.K = K
local MODKEY = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, LMETA = true, RMETA = true, UNKNOWN = true,
  PRINTSCREEN = true }
local function save()
  local set = GetCurrentBindingSet and GetCurrentBindingSet() or 1
  local fn = SaveBindings or AttemptToSaveBindings
  if fn then pcall(fn, set) end
end
local function chord(key)
  if CreateKeyChordStringUsingMetaKeyState then
    local ok, s = pcall(CreateKeyChordStringUsingMetaKeyState, key)
    if ok and type(s) == "string" and s ~= "" then return s end
  end
  return (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "") .. key
end
-- the keys the saved bindings give a command
local function keysOf(cmd)
  local t = {}
  for _, k in ipairs({ GetBindingKey(cmd) }) do
    if type(k) == "string" and k ~= "" and (not GetBindingAction or GetBindingAction(k) == cmd) then t[#t + 1] = k end
  end
  return t
end
local function keyName(k) return GetBindingText and GetBindingText(k) or k end
local function actionName(a)
  local n = _G["BINDING_NAME_" .. a]
  return type(n) == "string" and n ~= "" and n or a
end
local function gold(s) return "|cffffd100" .. s .. "|r" end

-- what can take a key now: { frame to stand on, binding command, its name }
local function targets()
  local out = {}
  if B.on() then
    local lists = { hud.slotFrames() }
    for i, letter in ipairs({ "T", "B", "U" }) do
      local list = lists[i]
      local function add(f, slot)
        if not (f:IsShown() and slot and B.index and B.index[ROW[i] .. slot]) then return end
        local cmd = "CLICK DevilHUDBar" .. letter .. slot .. ":LeftButton"
        out[#out + 1] = { f, cmd, actionName(cmd) }
      end
      for _, s in ipairs(list or {}) do if s.def then add(s, s.pos) end end
      for _, h in ipairs(list and list.holes or {}) do add(h, h.pos) end
    end
  end
  if TU.built then TU.keyTargets(out) end
  return out
end
local function mark(i)
  local m = CreateFrame("Frame", nil, K.shade)
  m:SetFrameStrata("HIGH"); m:SetFrameLevel(300)
  m.tint = m:CreateTexture(nil, "BACKGROUND"); m.tint:SetAllPoints(); m.tint:SetColorTexture(1, 0.82, 0, 0.18); m.tint:Hide()
  G.ui.edges(m, 0.62, 0.62, 0.66, 1)
  m.key = m:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  m.key:SetPoint("TOPRIGHT", -4, -5)
  m:EnableMouse(true); m:EnableMouseWheel(true)
  m:SetScript("OnEnter", function(self) K.point(self) end)
  m:SetScript("OnLeave", function(self) if K.on == self then K.point(nil) end end)
  m:SetScript("OnMouseDown", function(self, btn)
    local n = btn == "MiddleButton" and 3 or tonumber(type(btn) == "string" and btn:match("^Button(%d+)$") or nil)
    if n then K.press("BUTTON" .. n) end
  end)
  m:SetScript("OnMouseWheel", function(_, d) K.press(d > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end)
  K.marks[i] = m
  return m
end
function K.paint()
  if not (K.win and K.win:IsShown()) then return end
  local list = targets()
  for i = 1, max(#list, #K.marks) do
    local t, m = list[i], K.marks[i] or mark(i)
    if t then
      m.t = t
      m:ClearAllPoints()
      m:SetPoint("TOPLEFT", t[1], "TOPLEFT", -2, 2); m:SetPoint("BOTTOMRIGHT", t[1], "BOTTOMRIGHT", 2, -2)
      local own = keysOf(t[2])[1]
      m.key:SetText(own and B.shortKey(own) or "")
      m.key:SetTextColor(1, 0.82, 0)
    elseif K.on == m then K.point(nil) end
    m:SetShown(t ~= nil)
  end
  K.win.undo:SetEnabled(#K.undo > 0)
end
function K.point(m)
  local was = K.on
  K.on = m
  if was and was ~= m then was.tint:Hide(); G.ui.edges(was, 0.62, 0.62, 0.66, 1) end
  if m then m.tint:Show(); G.ui.edges(m, 1, 0.82, 0, 2); if not K.said then K.win.line:SetText(gold(m.t[3])) end end
  if K.win.kb then K.win.kb:SetShown(m ~= nil) end   -- (a frame with OnKeyDown takes the whole keyboard: up only over a slot)
end
local function say(s) K.said = true; K.win.line:SetText(s) end
-- Edit mode's own things out of the way meanwhile: its window (this one stands in its place) and every box, under a shade that takes the
-- mouse, so nothing is dragged by a click beside a slot
local function clear(on)
  local boxes = { E.allGrip or nil }
  for _, m in pairs(E.movers or {}) do boxes[#boxes + 1] = m end
  for _, m in pairs(TU.boxes) do boxes[#boxes + 1] = m end
  for _, m in ipairs(boxes) do m:SetAlpha(on and 0 or 1) end
  K.shade:SetShown(on)
  if E.tool then E.tool:SetShown(not on and E.on and true or false) end
  if not on and E.on then E.fit() end   -- (a hidden part's box is paler)
end
function K.press(key)
  local m = K.on
  if not m or InCombatLockdown() or MODKEY[key] then return end
  local cmd, name = m.t[2], m.t[3]
  local rec = { cmd = cmd, keys = keysOf(cmd) }
  if key == "ESCAPE" then
    if #rec.keys == 0 then say(T("%s has no key of its own."):format(gold(name))); return end
    for _, k in ipairs(rec.keys) do SetBinding(k) end
    say(T("%s has no key of its own now."):format(gold(name)))
  else
    key = chord(key)
    local old = GetBindingAction(key) or ""
    if old == cmd then say(T("%s already works: %s."):format(gold(keyName(key)), name)); return end
    for _, k in ipairs(rec.keys) do SetBinding(k) end
    if not SetBinding(key, cmd) then
      for _, k in ipairs(rec.keys) do SetBinding(k, cmd) end
      say(T("%s can't be set."):format(gold(keyName(key))))
      return
    end
    rec.key, rec.old = key, old
    local s = T("%s now works: %s."):format(gold(keyName(key)), name)
    if old ~= "" then s = s .. " " .. T("It was: %s."):format(actionName(old)) end
    say(s)
  end
  K.undo[#K.undo + 1] = rec
  save()
  K.paint()
end
function K.back()
  local rec = table.remove(K.undo)
  if not rec or InCombatLockdown() then return end
  if rec.key then if rec.old ~= "" then SetBinding(rec.key, rec.old) else SetBinding(rec.key) end end
  for _, k in ipairs(rec.keys) do SetBinding(k, rec.cmd) end
  save()
  say(T("Put back as it was."))
  K.paint()
end
function ST.keys()
  if InCombatLockdown() then hud.say(T("not in combat.")); return end
  if not E.on then E.start() end
  E.select(nil)
  local w = K.win
  if not w then
    w = G.ui.window("SetKeys", 420, 164, "Set keys")
    K.win = w
    K.shade = CreateFrame("Frame", nil, UIParent)
    K.shade:SetAllPoints(UIParent); K.shade:SetFrameStrata("HIGH"); K.shade:SetFrameLevel(250); K.shade:EnableMouse(true)
    local dark = K.shade:CreateTexture(nil, "BACKGROUND"); dark:SetAllPoints(); dark:SetColorTexture(0, 0, 0, 0.3)
    w.text = G.ui.text(w, "Point at a slot and press the key you want. Escape clears it.", 380); G.ui.put(w.text, w, 20, -36)
    w.line = G.ui.text(w, nil, 380); G.ui.put(w.line, w, 20, -72)
    w.done = G.ui.button(w, "Done", 100, function() w:Hide() end)
    w.done:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -16, 12)
    w.undo = G.ui.button(w, "Undo", 100, function() K.back() end)
    w.undo:SetPoint("RIGHT", w.done, "LEFT", -6, 0)
    local kb = CreateFrame("Frame", nil, w)
    kb:Hide()
    kb:SetScript("OnKeyDown", function(_, key) K.press(key) end)
    w.kb = kb
    local since = 0
    w:SetScript("OnUpdate", function(self, el)
      if not E.on then self:Hide(); return end
      since = since + el
      if since > 0.3 then since = 0; K.paint() end
    end)
    w:SetScript("OnHide", function() K.point(nil); wipe(K.undo); clear(false); B.keys() end)
  end
  K.said = nil
  w.line:SetText("")
  w:ClearAllPoints()
  if E.tool then w:SetPoint("TOP", E.tool, "TOP", 0, 0) else w:SetPoint("CENTER", UIParent, "CENTER", 0, 150) end
  w:Show()
  clear(true)
  K.paint()
end
hud.openKeys = function() ST.keys(); return true end   -- Keybinds... in a row's settings, and in a bar's
TU.openKeys = ST.keys

---------------------------------------------------------------------------------------------
-- The Edit window's line for it (the core makes room), and the end of it when a fight starts
---------------------------------------------------------------------------------------------
function ST.editRow(t, y)
  local function button(s, onClick)
    local b = CreateFrame("Button", nil, t, "UIPanelButtonTemplate")
    b:SetSize(188, 24)
    LOC.fix(b, s)
    b:SetScript("OnClick", onClick)
    return b
  end
  t.setKeys = button("Set keys...", function() ST.keys() end)
  t.setKeys:SetPoint("TOPLEFT", t, "TOPLEFT", 20, y)
  ST.paintRow()
end
function ST.paintRow()
  local t = E.tool
  if not (t and t.setKeys) then return end
  t.setKeys:SetEnabled(B.on() or TU.on())
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_REGEN_ENABLED" then
    if ST.wait then ST.wait = nil; late() end
  elseif K.win then K.win:Hide() end   -- his rule: a window not for combat closes when a fight starts
end)
