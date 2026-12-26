-- DevilHUD: UI Mode. Built by ClassHUD\dev\build.py from src\totalui.lua as DevilHUD_TotalUI.lua.
--
-- Overhaul E (2026-12-21 [B]). His, 02:3x: "Total ui takes over the action bars, gives hte option to hide the micro menu
-- and the bag bar. It essentially takes over for blizzards ui edit mode essentially. like elvui would." Proven possible in
-- his game the same night by a throwaway probe (dev\totalui_probe\); the mock-up (dev\takeover_mock\) APPROVED ~04:4x, his:
-- "This looks good, build it like this and we can see what needs adjustment". As drawn:
--   - Off by default (a HUD by default: his 12-18 rule). On or off asks, out of combat, and reloads. Off, disabled or
--     removed = the game's screen as it was: nothing here writes the game's Edit Mode layouts, settings or keybindings.
--   - The game's eight bars, as the HUD's: Action Bar 1 (the main bar) and 2-8, on the GAME'S OWN action slots, so
--     nothing is copied: spells, items and macros are where they were, and off gives Blizzard's bars back with the same
--     contents. Bar 1 pages as the main bar (the probe's state driver: forms, stances, stealth, possess, Shift+number).
--   - The first switch-on copies the game's layout (which bars show, where, rows, icons, size): nothing moves.
--   - Each bar takes its Blizzard twin's keys by override bindings (the saved bindings are never written). While the
--     HUD's own "Use my action bar keys" is on, Action Button 1-12 stay with the HUD's top row and Bar 1 has none.
--   - Placed in the HUD's Edit mode (hud.edit): every bar, the micro menu and the bag bar get the HUD's boxes, snapping and
--     guides; a bar's settings in the HUD's settings window, by Blizzard Edit Mode's own names (its own strings, so they
--     read in the player's language).
--   - Icons wear the HUD's slot (hud.makeSlot, as the consumables bag) in the theme; the game's own signs on them (blue
--     short of power, red key out of range, dark not usable, the cooldown spiral, counts, the proc glow). An empty slot
--     shows nothing in play, a dark socket in Edit mode and while an action is on the cursor (his 12-16 rows rule).
--   - What is always on screen besides (HIDES below: player frame, minimap, buffs, tracker, chat, XP, stance): a Hide box each.
--   - The micro menu and the bag bar: a Hide box each (his words), shown by default; moving the bag bar proven in his game.
--   - The game's frames (PARTS below, 2026-12-21 23:3x): a box each in the HUD's Edit mode; the bag bar and micro menu in the
--     bottom-right corner, the game's bottom stack (XP, rep, stance, pet and totem bars) above Action Bar 1. Reset = that home,
--     else the game's own anchor. The extra action button stays the game's.
-- In combat (the probe, 12-21): cooldown start and duration and the item count come back secret. SetCooldown refuses
-- secret numbers from an add-on, so a hidden cooldown goes through the game's duration object; FontString:SetText takes a
-- secret count as it is.
--
-- Saved: db.tui = { on = true, hideMicro =, hideBags =, micro = { x, y }, bags = { x, y } (moved, centre offsets),
-- place = { [part key] = { x, y } } (the other game frames, moved), size = { [part key] = % } (a game frame's Size, 50-200),
-- alpha = { [part key] = % } (its Opacity, 10-100; none = 100),
-- hide = { [HIDES key] = true },
-- game = { [n] = the game's bar n at the first switch-on }, bars = { [n] = { shown, x, y (centre offsets from the
-- screen's centre), rows, icons, vertical, size (%), alpha (%), pad, up, right, visible ("always" | "combat" | "nocombat"), grid,
-- keyText, names } },
-- stance, petbar = { vertical, pad, alpha (%), visible, keyText } (the HUD's own stance and pet bars; its spot and size in place / size, as a part) }

local hud = _G["DevilHUDFrame"]
if not hud then return end   -- Class HUD stepped aside (the class's own HUD is loaded), or no file for this class

local E, LOC = hud.edit, hud.LOC
local function T(s) return LOC.T(s) end
local secret = issecretvalue or function() return false end
local AB = C_ActionBar or {}
local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min

local TU = { bars = {}, boxes = {}, glowing = {}, parents = {}, orig = {}, layers = {}, dimmed = {},
  clears = {}, noRoom = {} }
hud.tui = TU

local STANCE = 30   -- Blizzard's stance and pet button
local TINY = 70     -- percent of it, while the player hasn't sized them (his, 2026-12-24: "Stance/pet bars never need to be very big mind you ...
                    -- they can be smaller than anything else"): 21, under the smallest action bar icon and low enough to pass under the chat's typing box
-- The HUD's own small bars, ten buttons each that press the game's hidden ones (newOwn): their settings in db.tui[db], the game's bar
-- and its buttons, its key bindings
local OWN = {
  tustance = { db = "stance", frame = "StanceBar", game = "StanceBar", btn = "StanceButton", bind = "SHAPESHIFTBUTTON", tip = "SetShapeshift" },
  tupetbar = { db = "petbar", frame = "PetBar", game = "PetActionBar", btn = "PetActionButton", bind = "BONUSACTIONBUTTON", tip = "SetPetAction" },
}
TU.own = {}   -- [part key] = our bar
local BASE, NUM = 45, 12   -- Blizzard's action button (45 at Icon Size 100%), and its twelve
-- Bar 1 pages as Blizzard's main bar: the probe's driver, matched in every form in and out of combat (12-21)
local PAGED = "[bar:2] 2; [bar:3] 3; [bar:4] 4; [bar:5] 5; [bar:6] 6; [bonusbar:5] 11; [bonusbar:4] 10; [bonusbar:3] 9; [bonusbar:2] 8; [bonusbar:1] 7; 1"
-- Blizzard's own numbering (its Edit Mode's "Action Bar n"), each bar's frame, its keys and its fixed page
-- (Forever 1.60.1 70124: MultiActionBars.lua, Bindings_Camelot.xml)
local BARS = {
  { blizz = "MainActionBar", bind = "ACTIONBUTTON", head = "BINDING_HEADER_ACTIONBAR" },
  { blizz = "MultiBarBottomLeft", bind = "MULTIACTIONBAR1BUTTON", page = 6, room = true },
  { blizz = "MultiBarBottomRight", bind = "MULTIACTIONBAR2BUTTON", page = 5 },
  { blizz = "MultiBarRight", bind = "MULTIACTIONBAR3BUTTON", page = 3, room = true },
  { blizz = "MultiBarLeft", bind = "MULTIACTIONBAR4BUTTON", page = 4, room = true },
  { blizz = "MultiBar5", bind = "MULTIACTIONBAR5BUTTON", page = 13 },
  { blizz = "MultiBar6", bind = "MULTIACTIONBAR6BUTTON", page = 14 },
  { blizz = "MultiBar7", bind = "MULTIACTIONBAR7BUTTON", page = 15 },
}
-- The game's frames UI Mode places, a box each in the HUD's Edit mode (2026-12-21 [B]). His fresh-layout report, ~23:00:
-- "the micromenu and bag bars are underneath the action bars. the bag bar should be in the bottom right of the screen, the micro
-- menu budged to the left of it. the xp bar and rep bars are attached to the micromenu and are not interactable with edit" / "i cant
-- move the minimap, or character frames as well" / "both my own and party frames, target frame etc" / "stance bar is not interactable
-- with edit mode either"; the mock-up approved ~23:3x: "perfect but the micro menu can be sandwiched against the bagbar". Every one
-- is an Edit Mode system in Forever (71427), so it moves by its own SetPointBase / ClearAllPointsBase, never SetPoint (that is
-- SetPointOverride: snap fields and EditModeManagerFrame's anchor callback, run from our code). Out of combat only.
--   hideKey: its Hide box is UI Mode's own (saved db.tui[hideKey]); hide: a HIDES entry's key; neither: no Show box.
--   saveKey: an older saved spot (db.tui[saveKey]); the others save in db.tui.place[key]. Spots are centre offsets.
--   home: "corner" (the bag bar in the bottom-right corner, the micro menu flush against it); stack: the game's bottom stack,
--   rebuilt on the HUD's Action Bar 1 (TU.stack). Neither: the game's own place until moved.
--   top: it changes height by itself (a quest tracker, a party), so it is held by its top left corner, not its centre.
--   always: boxed in Edit mode even while the game has it down (no target, no party, not casting).
local PARTS = {
  tumicro = { frame = "MicroMenuContainer", hideKey = "hideMicro", saveKey = "micro", home = "corner", always = true },
  tubags = { frame = "BagsBar", hideKey = "hideBags", saveKey = "bags", home = "corner", always = true },
  tuplayer = { frame = "PlayerFrame", hide = "player", always = true, name = "Player Frame" },
  tupet = { frame = "PetFrame", always = true, name = "Pet Frame" },   -- its own system in Forever (EditModePetFrameSystemTemplate)
  tutarget = { frame = "TargetFrame", always = true, name = "Target Frame" },   -- target of target is its child
  tufocus = { frame = "FocusFrame", always = true, name = "Focus Frame" },
  tuparty = { frame = "PartyFrame", always = true, top = true, name = "Party Frames" },
  tuminimap = { frame = "MinimapCluster", hide = "minimap", always = true, name = "Minimap" },
  turep = { frame = "SecondaryStatusTrackingBarContainer", hide = "xp", stack = true, name = "Reputation Bar" },
  tuxp = { frame = "MainStatusTrackingBarContainer", hide = "xp", stack = true, name = "Experience Bar" },
  tustance = { frame = "DevilHUDStanceBar", hide = "stance", stack = true, indent = 30, name = "Stance Bar", label = "HUD_EDIT_MODE_STANCE_BAR_LABEL" },
  tupetbar = { frame = "DevilHUDPetBar", stack = true, indent = 30, name = "Pet Bar", label = "HUD_EDIT_MODE_PET_ACTION_BAR_LABEL" },
  tutotem = { frame = "DevilHUDTotemBar", stack = true, indent = 30, name = "Totem Bar", label = "HUD_EDIT_MODE_TOTEM_ACTION_BAR_LABEL" },
  tuleave = { frame = "DevilHUDLeaveButton", stack = true, indent = 30, name = "Leave Vehicle Button" },   -- (TU.leave: ours)
  tucast = { frame = "PlayerCastingBarFrame", always = true, name = "Cast Bar" },
  tubuffs = { frame = "BuffFrame", hide = "buffs", always = true, name = "Buff Frame" },
  tudebuffs = { frame = "DebuffFrame", hide = "buffs", always = true, name = "Debuff Frame" },
  tutracker = { frame = "ObjectiveTrackerFrame", hide = "tracker", always = true, top = true, name = "Quest Tracker" },
  tuchat = { frame = "ChatFrame1", hide = "chat", always = true, name = "Chat Window" },   -- 2026-12-23, his: "chat window unlock would be the last thing"
}
-- placed in this order: the bag bar before the micro menu that leans on it
local ORDER = { "tubags", "tumicro", "tuplayer", "tupet", "tutarget", "tufocus", "tuparty", "tuminimap", "turep", "tuxp", "tustance",
  "tupetbar", "tutotem", "tuleave", "tucast", "tubuffs", "tudebuffs", "tutracker", "tuchat" }
-- The game's bottom stack (Camelot's EditModeUtil.GetBottomActionBars, 71427), in its order, less its action bars (the HUD's
-- now): all of it hangs off the main bar UI Mode hides, which hangs off the micro menu. The possess bar has no box; it stands in
-- the stack's next free row.
local STACK = { "turep", "tuxp", "tustance", "tupetbar", "PossessActionBar", "tuleave", "tutotem" }
local BOXEDHIDE = {}   -- a HIDES entry whose frames have a box: back, dimmed, in the HUD's Edit mode
for _, d in pairs(PARTS) do if d.hide then BOXEDHIDE[d.hide] = true end end
-- The rest of the game's UI that is always on screen, a Hide box each. His, 12-21: "we should have a hide options for every
-- element of the ui including blizzard elements", then "just the base ui elements that are always present"; the list and the
-- window as he saw them drawn ("yes build it this way"). Off by default, saved in db.tui.hide[<key>]. They have no box in
-- the HUD's Edit mode: the game's own Edit Mode places them, and shows them there while hidden (TU.gameEdit).
local HIDES = {
  { key = "player", label = "Player frame", frames = { "PlayerFrame" } },   -- the pet's frame is its child
  { key = "minimap", label = "Minimap", frames = { "MinimapCluster" } },
  { key = "buffs", label = "Buffs and debuffs", frames = { "BuffFrame", "DebuffFrame" } },
  { key = "tracker", label = "Quest tracker", frames = { "ObjectiveTrackerFrame", "Questie_BaseFrame" } },
  -- (Questie's tracker takes the game's place, so the box is for whichever is up. His, 12-21: "quest tracker doesnt see
  -- questies overtaking of the quest tracker". Its lines and buttons are all inside that one frame.)
  { key = "chat", label = "Chat windows", chat = true, frames = { "GeneralDockManager", "QuickJoinToastButton",
    "ChatFrameToggleVoiceDeafenButton", "ChatFrameToggleVoiceMuteButton", "TextToSpeechButtonFrame" } },
  { key = "xp", label = "XP and reputation bars", frames = { "StatusTrackingBarManager" } },
  -- (the frame that holds the two, never the bars: they ask their parent, by GetParent, to lay itself out when the one shown changes,
  -- StatusTrackingManager.lua:228, and under our hidden frame that call failed. 2026-12-22)
  { key = "stance", label = "Stance bar", frames = { "DevilHUDStanceBar" } },   -- the HUD's own (TU.stance); the game's is always hidden
}
TU.HIDES = HIDES

-- Blizzard Edit Mode's own words (Forever's EditModeSettingDisplayInfo.lua uses each), English if one is missing
local W = {
  orient = HUD_EDIT_MODE_SETTING_ACTION_BAR_ORIENTATION or "Orientation",
  horizontal = HUD_EDIT_MODE_SETTING_ACTION_BAR_ORIENTATION_HORIZONTAL or "Horizontal",
  vertical = HUD_EDIT_MODE_SETTING_ACTION_BAR_ORIENTATION_VERTICAL or "Vertical",
  rows = HUD_EDIT_MODE_SETTING_ACTION_BAR_NUM_ROWS or "# of Rows",
  icons = HUD_EDIT_MODE_SETTING_ACTION_BAR_NUM_ICONS or "# of Icons",
  size = HUD_EDIT_MODE_SETTING_ACTION_BAR_ICON_SIZE or "Icon Size",
  pad = HUD_EDIT_MODE_SETTING_ACTION_BAR_ICON_PADDING or "Icon Padding",
  visible = HUD_EDIT_MODE_SETTING_ACTION_BAR_VISIBLE_SETTING or "Bar Visible",
  always = HUD_EDIT_MODE_SETTING_ACTION_BAR_VISIBLE_SETTING_ALWAYS or "Always",
  combat = HUD_EDIT_MODE_SETTING_ACTION_BAR_VISIBLE_SETTING_IN_COMBAT or "In Combat",
  nocombat = HUD_EDIT_MODE_SETTING_ACTION_BAR_VISIBLE_SETTING_OUT_OF_COMBAT or "Out of Combat",
  grid = HUD_EDIT_MODE_SETTING_ACTION_BAR_ALWAYS_SHOW_BUTTONS or "Always Show Buttons",
  reset = HUD_EDIT_MODE_RESET_POSITION or "Reset To Default Position",
}
function TU.barName(n)
  local s = HUD_EDIT_MODE_ACTION_BAR_LABEL or "Action Bar %d"
  if s:find("%%d") then return s:format(n) end
  return s .. " " .. n
end
for n = 1, #BARS do E.NAMES["tu" .. n] = TU.barName(n) end
E.NAMES.tumicro = HUD_EDIT_MODE_MICRO_MENU_LABEL or "Micro Menu"
E.NAMES.tubags = HUD_EDIT_MODE_BAGS_LABEL or "Bags"
-- the others by the game's own name for them (its Edit Mode's, in the player's language), else ours
function TU.names()
  for key, d in pairs(PARTS) do
    if d.name then
      local f, s = _G[d.frame], nil
      if f and f.GetSystemName then local ok, v = pcall(f.GetSystemName, f); if ok and type(v) == "string" and v ~= "" then s = v end end
      local own = d.label and _G[d.label]   -- (a bar of ours has no GetSystemName: the game's word for the one it stands for)
      E.NAMES[key] = s or type(own) == "string" and own or T(d.name)
    end
  end
end
TU.names()

local function clamp(v, a, b) return max(a, min(b, v)) end
local function round(v) return floor(v + 0.5) end
local function call(fn, ...) if not fn then return end; local ok, a, b, c = pcall(fn, ...); if ok then return a, b, c end end
local function api(name) return AB[name] or _G[name] end
local function barOf(key) return tonumber(type(key) == "string" and key:match("^tu(%d)$") or nil) end
function TU.owns(key) return type(key) == "string" and (barOf(key) ~= nil or PARTS[key] ~= nil) end

---------------------------------------------------------------------------------------------
-- Saved settings
---------------------------------------------------------------------------------------------
local function saved()
  local db = hud.getDB and hud.getDB()
  if not db then return {} end
  db.tui = db.tui or {}
  return db.tui
end
TU.saved = saved
function TU.on() return saved().on and true or false end
local function barDB(n)
  local s = saved()
  s.bars = s.bars or {}
  s.bars[n] = s.bars[n] or {}
  return s.bars[n]
end
TU.barDB = barDB
local function hideSet() local h = saved().hide; return type(h) == "table" and h or {} end
local function ownDB(key)   -- a small bar's settings; nil for anything else
  local o, s = OWN[key], saved()
  if not o then return end
  s[o.db] = type(s[o.db]) == "table" and s[o.db] or {}
  return s[o.db]
end

-- a frame's rect in UIParent units, nil while the game hasn't placed it (or hands back hidden numbers)
local function uiRect(f)
  if not f then return end
  local ok, l, b, w, h = pcall(f.GetRect, f)
  if not ok or not l or secret(l) or secret(b) or secret(w) or secret(h) then return end
  local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
  return l * k, b * k, w * k, h * k
end

-- The first switch-on (and a load that finds none): the game's bars as they stand, before they are hidden. Bars not set
-- yet take them; Reset to the game's place reads them again.
function TU.copyGame()
  hud.settle()
  local s = saved()
  s.game = {}
  local uw, uh = UIParent:GetWidth(), UIParent:GetHeight()
  for n, d in ipairs(BARS) do
    local f, g = _G[d.blizz], {}
    if f then
      g.shown = (n == 1) or (f:IsShown() and true or false)
      local l, b, w, h = uiRect(f)
      if l and w > 0 and g.shown then g.x, g.y = round(l + w / 2 - uw / 2), round(b + h / 2 - uh / 2) end
      g.rows = tonumber(f.numRows) or 1
      g.icons = tonumber(f.numButtonsShowable) or NUM
      g.vertical = f.isHorizontal == false or nil
      g.up = f.addButtonsToTop and true or nil
      g.right = f.addButtonsToRight and true or nil
      g.pad = tonumber(f.buttonPadding)
      local btn = f.actionButtons and f.actionButtons[1]
      local _, _, bw = uiRect(btn)
      if bw and bw > 0 then g.size = clamp(round(bw / BASE * 20) * 5, 50, 200) end   -- the Size slider's steps of 5 (2026-12-22)
    end
    s.game[n] = g
  end
  for n = 1, #BARS do
    local c, g = barDB(n), s.game[n]
    if c.shown == nil then c.shown = g.shown or false end
    for _, k in ipairs({ "x", "y", "rows", "icons", "vertical", "size", "pad", "up", "right" }) do
      if c[k] == nil then c[k] = g[k] end
    end
  end
  for key, o in pairs(OWN) do
    local f = _G[o.game]
    if type(f) == "table" and type(f.actionButtons) == "table" then
      local c = ownDB(key)
      if c.vertical == nil and f.isHorizontal == false then c.vertical = true end
      local _, _, bw = uiRect(f.actionButtons[1])
      local pct = bw and bw > 0 and clamp(round(bw / STANCE * 20) * 5, 50, 200)
      s.size = type(s.size) == "table" and s.size or {}
      if pct and pct ~= 100 and s.size[key] == nil then s.size[key] = pct end
      if next(s.size) == nil then s.size = nil end
    end
  end
end

-- a bar the game never placed (hidden at the first switch-on): stacked above the bottom of the screen
local function homeOf(n)
  return 0, -UIParent:GetHeight() / 2 + 40 + (n - 1) * 52
end

---------------------------------------------------------------------------------------------
-- The bars: one secure header each (the probe's), twelve buttons on the game's action slots
---------------------------------------------------------------------------------------------
local function slotOf(b)
  local page = tonumber(b:GetParent():GetAttribute("actionpage")) or 1
  return (page - 1) * NUM + b:GetID()
end

local function edges(f, r, g, b, a)
  for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", 0, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0, 1 }, { "TOPLEFT", "BOTTOMLEFT", 1, 0 }, { "TOPRIGHT", "BOTTOMRIGHT", 1, 0 } }) do
    local x = f:CreateTexture(nil, "BORDER"); x:SetColorTexture(r, g, b, a)
    x:SetPoint(e[1]); x:SetPoint(e[2])
    if e[3] > 0 then x:SetWidth(e[3]) else x:SetHeight(e[4]) end
    f.sockEdges = f.sockEdges or {}; f.sockEdges[#f.sockEdges + 1] = x
  end
end

-- a slot's frame in every theme (Plain draws none on the HUD: the bars keep Smooth's, as the consumables bag)
-- 2026-12-21 [B], his: "can we get rid of the little black line around the icons? its there to give shade i think but its
-- making an artificial gap" / "if you look really closely theres a black outline for shadow"; of the frame's two dark
-- lines (edge_test.py's sheet) his pick was "1 is correct": Smooth's frame has a 2-texel black outline round its grey
-- ring, which split every seam between two icons. The bars wear TotalUI_IconBorder, Smooth's frame with that outline
-- cleared and nothing else changed (the inner shade stays). Forged's frame has no such line (its edge is the iron) and
-- stays its own. Only the bars: the HUD's icons and the bag keep Smooth's. The core sets db.theme before it re-dresses.
local function dress(s)
  hud.themeSlot(s)
  local db = hud.getDB and hud.getDB()
  if not (db and db.theme == "forged") then
    s.frame:SetTexture("Interface\\AddOns\\DevilHUD\\media\\TotalUI_IconBorder"); s.frame:Show()
  end
end

local function tip(b)
  local a = b.action
  if not a or b.empty or E.on then return end
  GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
  if pcall(GameTooltip.SetAction, GameTooltip, a) then GameTooltip:Show() else GameTooltip:Hide() end
end

-- the game's Lock Action Bars (Forever's own button reads it through Settings)
local function locked()
  if Settings and Settings.GetValue then
    local ok, v = pcall(Settings.GetValue, "lockActionBars")
    if ok and v ~= nil then return v and true or false end
  end
  return (GetCVar and GetCVar("lockActionBars")) == "1"
end

-- a button's face: the HUD's icon slot in the theme's frame, the light under the mouse, the light of an action in use
local function face(b, size)
  local s = hud.makeSlot(size, b)
  s:SetAllPoints(b)
  hud.dressSlot(s)
  dress(s)
  s.back = s:CreateTexture(nil, "BACKGROUND", nil, 1)
  s.back:SetAllPoints(); s.back:SetColorTexture(0, 0, 0)
  s:Show()
  b.slot = s
  b.hl = s.top:CreateTexture(nil, "OVERLAY"); b.hl:SetAllPoints(s); b.hl:SetColorTexture(1, 1, 1, 0.18); b.hl:Hide()
  -- 2026-12-21 [B], his: "one issue is maul not highlighting when its queued, which is visible on the blizzard ui / heroic
  -- strike would see the same error". Blizzard's button is checked while its action is current or repeating (Forever's
  -- ActionButton.lua: IsCurrentAction or IsAutoRepeatAction): a queued Maul or Heroic Strike, auto-attack, Auto Shot. The
  -- same light here, its CheckedTexture (the atlas, added on top); a client without the atlas gets the classic one.
  -- Its size, his, 12-21: "the little yellow outline on moves being used is a bit too small for the icons", then "this
  -- outline should just be identical to the silver outline" / "just same size". The art's bright line sits inside the art's
  -- own edge (and further in on the right, which is why Blizzard draws it 46 on a 45 button), so the art stands 1 outside the
  -- frame, 2 on the right: its line then lies on the silver ring.
  b.checked = s.top:CreateTexture(nil, "OVERLAY", nil, 2)
  b.checked:SetPoint("TOPLEFT", s.frame, "TOPLEFT", -1, 1); b.checked:SetPoint("BOTTOMRIGHT", s.frame, "BOTTOMRIGHT", 2, -1)
  if not (b.checked.SetAtlas and pcall(b.checked.SetAtlas, b.checked, "UI-HUD-ActionBar-IconFrame-Mouseover") and b.checked:GetAtlas()) then
    b.checked:SetTexture("Interface\\Buttons\\CheckButtonHilight")
  end
  b.checked:SetBlendMode("ADD")
  b.checked:Hide()
  return s
end
local function socket(b)   -- the empty slot's (Edit mode, an action on the cursor, Always Show Buttons)
  b.sock = CreateFrame("Frame", nil, b)
  b.sock:SetAllPoints()
  local bg = b.sock:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0, 0, 0, 0.55)
  edges(b.sock, 0.35, 0.35, 0.38, 0.9)
  b.sock:Hide()
end
local function newButton(h, n, i)
  local b = CreateFrame("Button", h:GetName() .. "Button" .. i, h, "SecureActionButtonTemplate")
  b:SetID(i)
  b:SetAttribute("type", "action")
  b:SetAttribute("useparent-actionpage", true)
  b:SetAttribute("checkselfcast", true)
  b:SetAttribute("checkfocuscast", true)
  -- both halves of both buttons, the game's own line (ActionButton.lua:467): the action runs on the half ActionButtonUseKeyDown picks,
  -- the press unless the player changed it. His, 2026-12-22: "right clicks are dead on the action bars when normally they function as a
  -- click": the right button's press wasn't asked for.
  b:RegisterForClicks("AnyUp", "LeftButtonDown", "RightButtonDown")
  b:RegisterForDrag("LeftButton", "RightButton")
  b:SetSize(BASE, BASE)
  socket(b)
  local s = face(b, BASE)
  b.name = s.top:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmallOutline")
  b.name:SetPoint("BOTTOMLEFT", s, "BOTTOMLEFT", 1, 2); b.name:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", -1, 2)
  b.name:SetWordWrap(false)
  b:SetScript("OnEnter", function(self) self.hl:SetShown(not self.empty); tip(self) end)
  b:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
  -- Moving actions, Blizzard's way. His, 12-21: "one more issue to note is not being able to drag icons with holding shift
  -- which is a native feature to the base ui". The first build picked up from add-on code, which a secure button doesn't
  -- carry through. Now the drag hands the slot to the game in the secure environment (SecureHandlers.lua's Wrapped_Drag ->
  -- PickupAction), as bar add-ons do, in and out of combat: a locked bar (the game's Lock Action Bars, "tulocked") takes
  -- Shift + drag, an unlocked one any drag. A drop puts what the cursor holds there and picks up what was there (the held
  -- icon, his 12-18 rule). On a locked bar the press of a Shift-click with the mouse on the button does nothing
  -- (ActionButton.lua's lockedBarDoNothing), so starting a drag casts nothing; a key press is never stopped.
  b:SetScript("OnDragStart", function() TU.soon = true end)
  -- An item off the cursor. His, 12-21: "dragging an item from the bag does not go onto the action bars, spellbook icons do
  -- work as well as macro icons". The secure drag only offers PickupAction, which left the item on the cursor; the game's own
  -- button drops with PlaceAction (ActionButton.lua's OnReceiveDrag). The snippet below lets an item through to here, out of
  -- combat only: add-on code can't change a bar in a fight, so there an item still takes the secure way. The game takes only
  -- items you can use or equip, on its own bars too (his check, 12-21).
  b:SetScript("OnReceiveDrag", function(self)
    TU.soon = true
    if InCombatLockdown() then return end
    if GetCursorInfo() ~= "item" then return end
    PlaceAction(slotOf(self))
  end)
  SecureHandlerWrapScript(b, "OnDragStart", h, [[
    if self:GetAttribute("tulocked") and not IsModifiedClick("PICKUPACTION") then return false end
    return "action", ((tonumber(self:GetParent():GetAttribute("actionpage")) or 1) - 1) * 12 + self:GetID()
  ]])
  SecureHandlerWrapScript(b, "OnReceiveDrag", h, [[
    if kind == "item" and not PlayerInCombat() then return end
    return "action", ((tonumber(self:GetParent():GetAttribute("actionpage")) or 1) - 1) * 12 + self:GetID()
  ]])
  SecureHandlerWrapScript(b, "OnClick", h, [[
    if button == "RightButton" and self:GetAttribute("tupet") then return false end
    if down and self:GetAttribute("tulocked") and IsModifiedClick("PICKUPACTION") and self:IsUnderMouse() then return false end
  ]])
  b:SetAttribute("tulocked", locked())
  -- a right click on a pet's ability with autocast switches that, and casts nothing, as the game's button (ActionButton.lua:1404);
  -- "tupet" is kept by draw. Out of a fight only.
  b:SetScript("PostClick", function(self, button, down)
    TU.soon = true
    if button == "RightButton" and not down and self.tupet and not InCombatLockdown() then
      call(api("ToggleAutoCastPetAction"), slotOf(self))
    end
  end)
  return b
end

local function newBar(n)
  local d = BARS[n]
  local h = CreateFrame("Frame", "DevilHUDTotalBar" .. n, UIParent, "SecureHandlerStateTemplate")
  h:SetFrameStrata("MEDIUM")
  h:SetClampedToScreen(true)
  h:SetSize(BASE, BASE)
  h.n = n
  if d.page then
    h:SetAttribute("actionpage", d.page)
  else
    h:SetAttribute("actionpage", 1)
    h:SetAttribute("_onstate-page", [[
      self:SetAttribute("actionpage", tonumber(newstate) or 1)
      self:CallMethod("Paged")
    ]])
    function h:Paged() TU.soon = true end
    RegisterStateDriver(h, "page", PAGED)
  end
  h.buttons = {}
  for i = 1, NUM do h.buttons[i] = newButton(h, n, i) end
  return h
end

-- A bar's measures from its settings
function TU.dims(c)
  local d = {}
  d.size = round(BASE * clamp(c.size or 100, 50, 200) / 100)
  d.icons = clamp(c.icons or NUM, 6, NUM)
  d.rows = clamp(c.rows or 1, 1, 4)
  d.per = ceil(d.icons / d.rows)
  -- 2026-12-21 [B], his: "the action bars spacing is a smidge under 0 currently. if it were buffered out 1 or 2 units that
  -- would probably resolve this visual bug". The theme's frame is drawn 3 outside each icon (themeSlot's iconOut), so at
  -- the game's padding of 2 each frame covered 1 px of the next icon. 2 more, his pick ("lets try 2", B on the
  -- spacing_test.py sheet): neighbouring frames now meet in one seam and none covers an icon, as the rows already stack.
  -- The Icon Padding slider still adds its own number on top.
  d.gap = clamp(c.pad or 2, 0, 10) + 2
  local step = d.size + d.gap
  d.w, d.h = d.per * step - d.gap, d.rows * step - d.gap
  if c.vertical then d.w, d.h = d.h, d.w end
  return d
end
-- laid out, out of combat (the game moves no secure frame in a fight)
function TU.layout(n)
  local h = TU.bars[n]
  if not h then return end
  if InCombatLockdown() then TU.wait = true; return end
  local c = barDB(n)
  local d = TU.dims(c)
  local size, icons, rows, per = d.size, d.icons, d.rows, d.per
  local step = size + d.gap
  for i, b in ipairs(h.buttons) do
    b:ClearAllPoints()
    if i <= icons then
      local line, at = floor((i - 1) / per), (i - 1) % per
      local x, y
      if c.vertical then
        x = (c.right and line or (rows - 1 - line)) * step; y = -at * step
        if not c.right and rows == 1 then x = 0 end
      else
        x = at * step; y = -(c.up and (rows - 1 - line) or line) * step
      end
      b:SetSize(size, size)
      b:SetPoint("TOPLEFT", h, "TOPLEFT", x, y)
      b.slot.size = size
      if hud.fitCountdown then hud.fitCountdown(b.slot.cd, size) end
      b:Show()
    else
      b:Hide()
    end
  end
  h:SetSize(d.w, d.h)
  local x, y
  if hud.setups then x, y = hud.setups.place(n) end   -- Centered UI: around the HUD's rows, wherever they are (src\setups.lua)
  if not x then x, y = hud.onScreen(c.x, c.y) end
  if x == nil or y == nil then x, y = homeOf(n) end
  h:ClearAllPoints()
  h:SetPoint("CENTER", UIParent, "CENTER", x, y)
  TU.visibility(n)
end

-- a bar's Opacity, 0.1 to 1 (barDB(n).alpha in percent, none = 100), its icons, counts and cooldowns with it (his, 2026-12-22: "when an
-- icon is in that container it inherits the containers properties"). A cooldown's closing flash ignores alpha, so it is off on a
-- bar under half, as the game's own faded buttons
local function opacityOf(c) return clamp(tonumber(c.alpha) or 100, 10, 100) / 100 end
local function fade(h, a, dim)
  h:SetAlpha(dim and a * 0.55 or a)
  for _, b in ipairs(h.buttons) do
    local cd = b.slot and b.slot.cd
    if cd and cd.SetDrawBling and b.bling ~= (a > 0.5) then b.bling = a > 0.5; cd:SetDrawBling(b.bling) end
  end
end
function TU.fadeBar(n)
  local h, c = TU.bars[n], barDB(n)
  if h then fade(h, opacityOf(c), E.on and not c.shown) end
end
-- shown, hidden, or shown only in or out of combat (a state driver, so it changes in a fight). In Edit mode every bar
-- that shows is up, and one unticked while selected stays up, dimmed.
function TU.visibility(n)
  local h = TU.bars[n]
  if not h then return end
  if InCombatLockdown() then TU.wait = true; return end
  local c = barDB(n)
  UnregisterStateDriver(h, "visibility")
  if E.on then
    local up = c.shown or E.sel == "tu" .. n
    TU.fadeBar(n)
    if up then h:Show() else h:Hide() end
    return
  end
  TU.fadeBar(n)
  if not c.shown then h:Hide()
  elseif c.visible == "combat" then RegisterStateDriver(h, "visibility", "[combat] show; hide")
  elseif c.visible == "nocombat" then RegisterStateDriver(h, "visibility", "[combat] hide; show")
  else h:Show() end
end

---------------------------------------------------------------------------------------------
-- Drawing: icon, the game's signs, cooldown, count, key, macro name
---------------------------------------------------------------------------------------------
local shortKey = function(k)
  k = k:gsub("SHIFT%-", "s"):gsub("CTRL%-", "c"):gsub("ALT%-", "a"):gsub("META%-", "m")
  return (k:gsub("MOUSEWHEELUP", "WU"):gsub("MOUSEWHEELDOWN", "WD"):gsub("BUTTON", "M"):gsub("NUMPAD", "N"))
end

local function drawCooldown(s, a)
  local info = call(api("GetActionCooldown"), a)
  if type(info) ~= "table" then
    -- the old form: start, duration, enabled
    local st, du = call(GetActionCooldown, a)
    if st and not secret(st) and not secret(du) and du and du > 1.5 then s.cd:SetCooldown(st, du) else s.cd:Clear() end
    return
  end
  if secret(info.isActive) or secret(info.startTime) or secret(info.duration) then
    local obj = call(AB.GetActionCooldownDuration, a, false)
    if obj and s.cd.SetCooldownFromDurationObject and pcall(s.cd.SetCooldownFromDurationObject, s.cd, obj) then return end
    s.cd:Clear()
  elseif info.isActive and (info.duration or 0) > 0 then
    s.cd:SetCooldown(info.startTime, info.duration, info.modRate or 1)
  else
    s.cd:Clear()
  end
end

local function draw(b, c)
  local a = slotOf(b)
  local pet = call(api("IsAutoCastPetAction"), a)
  pet = not secret(pet) and pet == true
  if pet ~= (b.tupet or false) and not InCombatLockdown() then b.tupet = pet; b:SetAttribute("tupet", pet) end
  b.action = a
  local s = b.slot
  local tex = call(api("GetActionTexture"), a)
  local grid = TU.grid or TU.cursorGrid or c.grid
  if not tex then
    b.empty = true
    s:SetAlpha(0)
    b.sock:SetShown(grid and true or false)
    s.cd:Clear()
    b.checked:Hide()
    return
  end
  b.empty = false
  b.sock:Hide()
  s:SetAlpha(1)
  s.icon:SetTexture(tex)
  local u, nm = call(api("IsUsableAction"), a)
  if u ~= nil and not secret(u) and not secret(nm) then
    if u then s.icon:SetVertexColor(1, 1, 1) elseif nm then s.icon:SetVertexColor(0.5, 0.5, 1) else s.icon:SetVertexColor(0.4, 0.4, 0.4) end
  else
    s.icon:SetVertexColor(1, 1, 1)
  end
  -- the count: hidden in combat (round 1c), and SetText takes it as it is
  local n = call(api("GetActionDisplayCount"), a)
  s.count:SetText(n or "")
  drawCooldown(s, a)
  local kind, id = call(GetActionInfo, a)
  b.name:SetText((c.names ~= false and kind == "macro" and call(api("GetActionText"), a)) or "")   -- C_ActionBar's in Forever
  -- queued or repeating: lit, as Blizzard's button is checked (hidden values: shown through the texture's own alpha)
  local cur = call(api("IsCurrentAction"), a)
  local rep = call(api("IsAutoRepeatAction"), a)
  if secret(cur) or secret(rep) then
    if b.checked.SetAlphaFromBoolean then
      b.checked:Show()
      if secret(cur) then pcall(b.checked.SetAlphaFromBoolean, b.checked, cur, 1, 0) else pcall(b.checked.SetAlphaFromBoolean, b.checked, rep, 1, 0) end
    end
  else
    b.checked:SetAlpha(1)
    b.checked:SetShown((cur or rep) and true or false)
  end
  local glow = kind == "spell" and id and not secret(id) and TU.glowing[id]
  if glow then s.glow:SetVertexColor(1, 0.85, 0.25); s.glow:Show() else s.glow:Hide() end
end

function TU.drawBar(n)
  local h = TU.bars[n]
  if not h then return end
  local c = barDB(n)
  for _, b in ipairs(h.buttons) do
    local ok = pcall(draw, b, c)
    if not ok then b.slot.cd:Clear() end
  end
end
function TU.drawAll()
  TU.soon = false
  for n in pairs(TU.bars) do TU.drawBar(n) end
  TU.drawStance()
  TU.drawPet()
end

-- out of range: the key turns red; a slot with no key shows Blizzard's dot instead (RANGE_INDICATOR)
local function reach(b, out)
  local k = b.slot.hotkey
  if b.keyText then
    k:SetText(b.keyText)
    if out then k:SetTextColor(1, 0.15, 0.15) else k:SetTextColor(0.85, 0.85, 0.85) end
    k:Show()
  elseif out then
    k:SetText(RANGE_INDICATOR or "\226\151\143"); k:SetTextColor(1, 0.15, 0.15); k:Show()
  else
    k:Hide()
  end
end
local function range(b)
  if b.empty or not b.action then return end
  local r = call(api("IsActionInRange"), b.action)
  if secret(r) then return end
  reach(b, r == false)
end
function TU.ranges()
  for _, h in pairs(TU.bars) do
    if h:IsVisible() then for _, b in ipairs(h.buttons) do pcall(range, b) end end
  end
  local h = TU.own.tupetbar
  if h and h:IsVisible() then
    for i, b in ipairs(h.buttons) do
      if not b.empty then
        local ok, _, _, _, _, _, _, _, checks, near = pcall(GetPetActionInfo, i)
        if ok and not secret(checks) and not secret(near) then reach(b, checks and not near and true or false) end
      end
    end
  end
end

---------------------------------------------------------------------------------------------
-- The keys: each bar its Blizzard twin's, lent (never written)
---------------------------------------------------------------------------------------------
function TU.keysText()
  for n, h in pairs(TU.bars) do
    local c = barDB(n)
    for i, b in ipairs(h.buttons) do
      local k = (c.keyText ~= false) and GetBindingKey and GetBindingKey(BARS[n].bind .. i)
      b.keyText = (type(k) == "string" and k ~= "") and shortKey(k) or nil
      local t = b.slot.hotkey
      t:SetText(b.keyText or ""); t:SetShown(b.keyText ~= nil); t:SetTextColor(0.85, 0.85, 0.85)
    end
  end
  for key, h in pairs(TU.own) do
    for i, b in ipairs(h.buttons) do
      local k = ownDB(key).keyText ~= false and GetBindingKey and GetBindingKey(OWN[key].bind .. i)
      b.keyText = type(k) == "string" and k ~= "" and shortKey(k) or nil
      local t = b.slot.hotkey
      t:SetText(b.keyText or ""); t:SetShown(b.keyText ~= nil); t:SetTextColor(0.85, 0.85, 0.85)
    end
  end
end

function TU.lend()
  if InCombatLockdown() then TU.wait = true; return end
  for n, h in pairs(TU.bars) do
    ClearOverrideBindings(h)
    local c = barDB(n)
    if c.shown then
      for i = 1, clamp(c.icons or NUM, 6, NUM) do
        for _, k in ipairs({ GetBindingKey(BARS[n].bind .. i) }) do
          if type(k) == "string" and k ~= "" then
            SetOverrideBindingClick(h, false, k, h.buttons[i]:GetName(), "LeftButton")
          end
        end
      end
    end
  end
  TU.keysText()
end

-- Keybinds... is Set keys (src\setups.lua, which gives TU.openKeys): every slot that can take a key there, { its button, the game's
-- binding for it, its name }
function TU.keyTargets(out)
  for n, h in pairs(TU.bars) do
    if h:IsShown() then
      for i, b in ipairs(h.buttons) do
        if b:IsShown() then out[#out + 1] = { b, BARS[n].bind .. i, T("%s, slot %d"):format(TU.barName(n), i) } end
      end
    end
  end
  for key, h in pairs(TU.own) do
    if h:IsShown() then
      for i, b in ipairs(h.buttons) do
        if b:IsShown() then out[#out + 1] = { b, OWN[key].bind .. i, T("%s, slot %d"):format(E.nameOf(key), i) } end
      end
    end
  end
end
-- the action slots of a bar with a page of its own (2-8)
function TU.slotsOf(n)
  local t = {}
  for i = 1, NUM do t[i] = (BARS[n].page - 1) * NUM + i end
  return t
end

---------------------------------------------------------------------------------------------
-- The stance bar and the pet bar: the HUD's own, the game's hidden. In a fight the game put its own back on their places at every form
-- change, and they are protected, so no add-on may move them back. His, 2026-12-22: "stance bar is just a fixed action bar with the
-- icons not being movable. you should just be able to make a bar for us like our action bars and hide it. Unless someone actually
-- bound keys to the stance bar"; the pet and totem bars after it, 12-23: "yes pet and totem bars next". The keys are safe: the game's
-- bindings call its bar (StanceBar:Select, PetActionBar:PetActionButtonDown), not its buttons, so they work with it hidden and nothing
-- is lent. A click here is handed to the game's own button by the secure template (type "click"), with the mouse button it was: a right
-- click on a pet's ability switches its autocast, Shift + click picks it up. Their spot, size and place in the stack are the parts'.
---------------------------------------------------------------------------------------------
-- who has a pet bar to place in Edit mode, pet out or not; and whoever the game gives one to for now
local PETS = { HUNTER = true, WARLOCK = true }
local function myClass() return (select(2, UnitClass("player"))) end
local function pets()
  if PETS[myClass()] then return true end
  local v = call(PetHasActionBar)
  return not secret(v) and v and true or false
end
-- a pet's button besides: an empty slot's socket, Blizzard's corner marks on an ability with autocast, and moving abilities on the bar
-- the game's way, out of a fight (PetActionBar.lua's OnDragStart / OnReceiveDrag)
local function petButton(b, i)
  socket(b)
  local ok, a = pcall(CreateFrame, "Frame", nil, b, "AutoCastOverlayTemplate")
  if ok and a then
    a:SetSize(STANCE + 1, STANCE + 1); a:SetPoint("CENTER", 0.5, -0.5); a:SetFrameLevel(b.slot:GetFrameLevel() + 3); a:Hide()
    b.auto = a
  end
  b:RegisterForDrag("LeftButton", "RightButton")
  b:SetScript("OnDragStart", function()
    if InCombatLockdown() or locked() and not IsModifiedClick("PICKUPACTION") then return end
    PickupPetAction(i); TU.petSoon = true
  end)
  b:SetScript("OnReceiveDrag", function()
    if InCombatLockdown() or GetCursorInfo() ~= "petaction" then return end
    PickupPetAction(i); TU.petSoon = true
  end)
end
local function newOwn(key)
  local o = OWN[key]
  local h = CreateFrame("Frame", "DevilHUD" .. o.frame, UIParent, "SecureHandlerStateTemplate")
  h:SetFrameStrata("MEDIUM")
  h:SetClampedToScreen(true)
  h:SetSize(STANCE, STANCE); h:SetPoint("CENTER")
  h.buttons, h.n = {}, 0
  local game = _G[o.game] and _G[o.game].actionButtons
  for i = 1, 10 do
    local b = CreateFrame("Button", h:GetName() .. "Button" .. i, h, "SecureActionButtonTemplate")
    b:SetID(i)
    b:SetAttribute("type", "click")
    b:SetAttribute("clickbutton", type(game) == "table" and game[i] or _G[o.btn .. i])
    b:SetAttribute("useOnKeyDown", false)   -- on the way up, as the game's
    b:RegisterForClicks("AnyUp")
    b:SetSize(STANCE, STANCE)
    face(b, STANCE).size = STANCE
    if hud.fitCountdown then hud.fitCountdown(b.slot.cd, STANCE) end
    if key == "tupetbar" then petButton(b, i) end
    b:SetScript("OnEnter", function(self)
      self.hl:SetShown(not self.empty)
      if E.on or self.empty then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if pcall(GameTooltip[o.tip], GameTooltip, i) then GameTooltip:Show() else GameTooltip:Hide() end
    end)
    b:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
    b:SetScript("PostClick", function() if key == "tupetbar" then TU.petSoon = true else TU.soon = true end end)
    b:Hide()
    h.buttons[i] = b
  end
  h:Hide()
  TU.own[key] = h
  return h
end
function TU.fadeOwn(key)
  local d = PARTS[key]
  if TU.own[key] then fade(TU.own[key], opacityOf(ownDB(key)), TU.editing and d.hide and hideSet()[d.hide]) end
end
-- up while the class has stances or forms (not on a possessed creature or an override bar), or while a pet is out (a possessed
-- creature is one: the game shows its abilities there too, PetActionBar.lua), as the game's; Bar Visible as the bars
function TU.showOwn(key)
  local h, c = TU.own[key], ownDB(key)
  if not h then return end
  if InCombatLockdown() then TU.wait = true; return end
  local pet = key == "tupetbar"
  local how = h.n == 0 and "none" or E.on and (not pet or pets()) and "edit" or c.visible or "always"
  if how == h.how then return end
  h.how = how
  UnregisterStateDriver(h, "visibility")
  if how == "none" then h:Hide(); return end
  if how == "edit" then h:Show(); return end
  if not pet then h:Show() end
  RegisterStateDriver(h, "visibility", (pet and "[nopet] hide; " or "[possessbar][overridebar] hide; ")
    .. (how == "combat" and "[combat] show; hide" or how == "nocombat" and "[combat] hide; show" or "show"))
end
function TU.layoutOwn(key)
  local h, c = TU.own[key], ownDB(key)
  if not h then return end
  if InCombatLockdown() then TU.wait = true; return end
  if key == "tupetbar" then h.n = #h.buttons   -- (always ten, an empty one drawn blank: a pet called in a fight fills them)
  else
    local n = call(GetNumShapeshiftForms)
    h.n = type(n) == "number" and not secret(n) and min(n, #h.buttons) or 0
  end
  local gap = clamp(c.pad or 2, 0, 10) + 2   -- as the bars' (TU.layout)
  if not (type(saved().size) == "table" and saved().size[key]) then gap = gap * 100 / (key == "tustance" and TU.stanceSize() or TINY) end   -- (the gap as the bars', at any size)
  for i, b in ipairs(h.buttons) do
    local at = (i - 1) * (STANCE + gap)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", h, "TOPLEFT", c.vertical and 0 or at, c.vertical and -at or 0)
    b:SetShown(i <= h.n)
  end
  local long = max(h.n, 1) * (STANCE + gap) - gap
  h:SetSize(c.vertical and STANCE or long, c.vertical and long or STANCE)
  TU.fadeOwn(key)
  TU.showOwn(key)
end
-- lit while it's on (a hidden value: shown through the texture's own alpha, as draw), dark while it can't be used, its cooldown
local function lit(b, on)
  if secret(on) then
    if b.checked.SetAlphaFromBoolean then b.checked:Show(); pcall(b.checked.SetAlphaFromBoolean, b.checked, on, 1, 0) end
  else
    b.checked:SetAlpha(1); b.checked:SetShown(on and true or false)
  end
end
local function usable(s, can)
  local v = not secret(can) and not can and 0.4 or 1
  s.icon:SetVertexColor(v, v, v)
end
local function cooling(s, id, st, du)
  if secret(st) or secret(du) then
    local obj = id and C_Spell and call(C_Spell.GetSpellCooldownDuration, id)
    if not (obj and s.cd.SetCooldownFromDurationObject and pcall(s.cd.SetCooldownFromDurationObject, s.cd, obj)) then s.cd:Clear() end
  elseif st and du and du > 0 then s.cd:SetCooldown(st, du)
  else s.cd:Clear() end
end
function TU.drawPet()
  local h = TU.own.tupetbar
  TU.petSoon = false
  if not h then return end
  local bar = call(PetHasActionBar)
  bar = secret(bar) or bar and true or false
  for i, b in ipairs(h.buttons) do
    local s = b.slot
    local ok, _, tex, token, active, auto, autoOn, id = pcall(GetPetActionInfo, i)
    if not (ok and bar and (secret(tex) or tex)) then
      b.empty = true
      s:SetAlpha(0); s.cd:Clear(); b.checked:Hide()
      if b.auto then b.auto:Hide() end
      b.sock:SetShown((TU.grid or TU.petGrid) and true or false)
    else
      b.empty = false
      b.sock:Hide(); s:SetAlpha(1)
      if secret(token) or not token then s.icon:SetTexture(tex)
      elseif not secret(tex) then s.icon:SetTexture(_G[tex] or tex) end   -- (Attack, Follow, Stay...: the name of the game's picture)
      lit(b, active)
      usable(s, call(GetPetActionSlotUsable, i))
      if b.auto and not secret(auto) then
        b.auto:SetShown(auto and true or false)
        if not secret(autoOn) and b.auto.ShowAutoCastEnabled then pcall(b.auto.ShowAutoCastEnabled, b.auto, autoOn and true or false) end
      end
      cooling(s, id, call(GetPetActionCooldown, i))
    end
  end
end
function TU.drawStance()
  local h = TU.stance
  for i = 1, h and h.n or 0 do
    local b = h.buttons[i]
    local s = b.slot
    local ok, tex, active, castable, id = pcall(GetShapeshiftFormInfo, i)
    if ok then
      if secret(tex) or tex then s.icon:SetTexture(tex) end
      lit(b, active)
      usable(s, castable)
      cooling(s, id, call(GetShapeshiftFormCooldown, i))
    end
  end
end
-- a form or stance learned: another button
function TU.stanceForms()
  local n = TU.stance and call(GetNumShapeshiftForms)
  if type(n) ~= "number" or secret(n) or min(n, 10) == TU.stance.n then return end
  TU.layoutOwn("tustance")
  TU.place()
  if E.on then E.fit() end
end

---------------------------------------------------------------------------------------------
-- The totem bar (shamans): the game's own buttons, in a frame of ours. All of it is the game's work, the calls, the pick of a totem for
-- each element and the pages, and every piece of it stands by its parent (MultiCastActionBarFrame.lua's SetPoints: GetParent()). So its
-- pieces get our frame for a parent, once, and the game moves its own, empty and hidden, all it likes in a fight. Nothing of the
-- game's is called or replaced. Moved over while both frames are hidden or both up, so the move itself runs none of its scripts.
---------------------------------------------------------------------------------------------
local TOTEM = { "MultiCastSummonSpellButton", "MultiCastSlotButton1", "MultiCastSlotButton2", "MultiCastSlotButton3", "MultiCastSlotButton4",
  "MultiCastActionPage1", "MultiCastActionPage2", "MultiCastActionPage3", "MultiCastRecallSpellButton", "MultiCastFlyoutFrame",
  "MultiCastFlyoutFrameOpenButton" }
local function newTotem()
  local g = _G.MultiCastActionBarFrame
  if myClass() ~= "SHAMAN" or type(g) ~= "table" or not g.GetPoint then return end
  local h = CreateFrame("Frame", "DevilHUDTotemBar", UIParent, "SecureHandlerStateTemplate")
  h:SetFrameStrata("MEDIUM"); h:SetClampedToScreen(true)
  h:SetSize(g:GetWidth(), g:GetHeight()); h:SetPoint("CENTER")
  h:SetShown(g:IsVisible() and true or false)
  local up = h:GetFrameLevel() - g:GetFrameLevel()
  for _, name in ipairs(TOTEM) do
    local f = _G[name]
    if type(f) == "table" and f.GetParent and f:GetParent() == g then
      local pts, level = {}, f:GetFrameLevel()
      for i = 1, f:GetNumPoints() do pts[i] = { f:GetPoint(i) } end
      f:SetParent(h)
      f:SetFrameLevel(max(1, level + up))
      f:ClearAllPoints()
      for _, p in ipairs(pts) do f:SetPoint(p[1], (p[2] == nil or p[2] == g) and h or p[2], p[3], p[4], p[5]) end
    end
  end
  return h
end
-- up while the shaman has totems for it (the game's own count), not on a possessed creature or an override bar
function TU.showTotem()
  local h, g = TU.totem, _G.MultiCastActionBarFrame
  if not h then return end
  if InCombatLockdown() then TU.wait = true; return end
  local n = g.numActiveSlots
  local how = type(n) == "number" and n > 0 and "[possessbar][overridebar] hide; show" or "hide"
  if how == h.how then return end
  h.how = how
  UnregisterStateDriver(h, "visibility")
  RegisterStateDriver(h, "visibility", how)
  TU.placeSoon()
end

---------------------------------------------------------------------------------------------
-- The leave-vehicle button (early landing on a flight too): the HUD's own, the game's left hidden with its main bar. His, 2026-12-24:
-- "Leave vehicle button is a dead click, no response from the icon. We should also make this moveable." The game's stood in the stack
-- with no box, over whatever the player had moved there (his stance bar). In the game's look; a click is handed to the game's own
-- button by the secure template, as the stance bar's. Up on a flight, and in a vehicle you can leave, in a fight too (the state driver).
---------------------------------------------------------------------------------------------
local function onTaxi() local v = call(UnitOnTaxi, "player"); return not secret(v) and v and true or false end
local function newLeave()
  local g = _G.MainMenuBarVehicleLeaveButton
  if type(g) ~= "table" or not g.GetPoint then return end
  local b = CreateFrame("Button", "DevilHUDLeaveButton", UIParent, "SecureActionButtonTemplate")
  b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(70)   -- the game's own level for it, over the bars
  b:SetClampedToScreen(true)
  b:SetSize(32, 32); b:SetPoint("CENTER")
  b:SetAttribute("type", "click")
  b:SetAttribute("clickbutton", g)
  b:SetAttribute("useOnKeyDown", false)
  b:RegisterForClicks("LeftButtonUp")
  b:SetNormalTexture("Interface\\Vehicles\\UI-Vehicles-Button-Exit-Up")
  b:SetPushedTexture("Interface\\Vehicles\\UI-Vehicles-Button-Exit-Down")
  for _, t in ipairs({ b:GetNormalTexture(), b:GetPushedTexture() }) do t:SetTexCoord(0.140625, 0.859375, 0.140625, 0.859375) end
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  b.GetSystemName = function() return g:GetSystemName() end   -- (its name in Edit mode, in the player's language)
  b:SetScript("OnEnter", function(self)
    if E.on then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local taxi = onTaxi()
    GameTooltip:SetText(taxi and TAXI_CANCEL or LEAVE_VEHICLE or "", 1, 1, 1)
    if taxi and type(TAXI_CANCEL_DESCRIPTION) == "string" then GameTooltip:AddLine(TAXI_CANCEL_DESCRIPTION, 1, 0.82, 0, true) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("PostClick", function() TU.drawLeave() end)
  b:Hide()
  if type(g.UpdateShownState) == "function" then
    hooksecurefunc(g, "UpdateShownState", function() C_Timer.After(0, TU.showLeave) end)
  end
  return b
end
-- asked to land (the game turns its button off until the flight ends): grey and lit, so the click is seen to have worked
function TU.drawLeave()
  local b = TU.leave
  local asked = onTaxi() and call(_G.MainMenuBarVehicleLeaveButton.IsEnabled, _G.MainMenuBarVehicleLeaveButton) == false
  if asked == b.asked then return end
  b.asked = asked
  b:GetNormalTexture():SetDesaturated(asked)
  b:SetHighlightTexture(asked and "Interface\\Buttons\\CheckButtonHilight" or "Interface\\Buttons\\ButtonHilight-Square", "ADD")
  if asked then b:LockHighlight() else b:UnlockHighlight() end
end
function TU.showLeave()
  local b = TU.leave
  if not b then return end
  TU.drawLeave()
  local can = call(CanExitVehicle)
  local how = E.on and "edit" or onTaxi() and not secret(can) and can and "taxi" or "auto"
  if how == b.how then return end
  if InCombatLockdown() then TU.wait = true; return end
  b.how = how
  UnregisterStateDriver(b, "visibility")
  if how == "auto" then RegisterStateDriver(b, "visibility", "[overridebar][vehicleui] hide; [canexitvehicle] show; hide")
  else b:Show() end
  TU.placeSoon()
end

---------------------------------------------------------------------------------------------
-- The game's bars hidden (the probe's way: reparented to a hidden frame, out of combat); the micro menu and the bag bar
-- too when their Hide box is ticked, and placed where they were moved to
---------------------------------------------------------------------------------------------
local function partHidden(key)
  local d = PARTS[key]
  if not d then return false end
  if d.hideKey then return saved()[d.hideKey] and true or false end
  if d.hide then return hideSet()[d.hide] and true or false end
  return false
end
-- Hidden on screen now? Not while it can be placed. His, 12-21: "when we hide the micro menu and bag bar they are not visible
-- in edit mode" / "also make sure the blizzard elements are still visible to its edit mode": both Edit modes bring the hidden
-- parts back for as long as they are open.
local function tucked(key) return partHidden(key) and not TU.editing and not TU.gameEdit end

-- A game frame's Opacity (his, 2026-12-22: "size scaling, positioning, Opacity, hide/show"; "yes"): the frame's own alpha, so all in it
-- goes with it. The game sets some of these itself: a SetAlpha of its own is scaled by ours as it comes (a hook, which leaves its
-- caller clean), and the fades it plays on a whole frame (the cast bar's end, the XP and rep bars) get their two ends scaled, or
-- the bar would flash to full first. A frame left at 100 is never touched. Alpha may change in a fight, protected frame or not.
local KEYOF = { Questie_BaseFrame = "tutracker" }   -- (Questie's tracker takes the game's place)
for key, d in pairs(PARTS) do KEYOF[d.frame] = key end
TU.want, TU.fades = {}, {}
local function partOpacity(key)
  local t = saved().alpha
  local p = type(t) == "table" and tonumber(t[key])
  return p and clamp(p, 10, 100) / 100 or 1
end
local function scaleFades(f, a)
  if not f.GetAnimationGroups then return end
  for _, g in ipairs({ f:GetAnimationGroups() }) do
    for _, an in ipairs({ g:GetAnimations() }) do
      if an.SetFromAlpha and an.GetFromAlpha and an.GetTarget and an:GetTarget() == f then
        local o = TU.fades[an] or { an:GetFromAlpha(), an:GetToAlpha() }
        TU.fades[an] = o
        an:SetFromAlpha(o[1] * a); an:SetToAlpha(o[2] * a)
      end
    end
  end
end
-- the chat window is the main one, the ones docked in it (each a frame of its own, laid over it) and their tabs; one the player has
-- pulled out is the game's to unlock and move, and keeps its own look
local function chatNames()
  local t = { "ChatFrame1", "GeneralDockManager" }
  KEYOF.GeneralDockManager = "tuchat"
  for _, name in ipairs(type(CHAT_FRAMES) == "table" and CHAT_FRAMES or {}) do
    if name ~= "ChatFrame1" then
      KEYOF[name] = type(_G[name]) == "table" and _G[name].isDocked and "tuchat" or nil
      t[#t + 1] = name
    end
  end
  return t
end
local function fadeFrame(name)
  local f, key = _G[name], KEYOF[name]
  if type(f) ~= "table" or not f.SetAlpha then return end
  if key and f == TU.own[key] then TU.fadeOwn(key); return end
  local a = key and partOpacity(key) or 1
  local want, was = a * (TU.dimmed[name] and 0.55 or 1), TU.want[f] or 1
  if want == was then return end
  if a < 1 and TU.fades[f] == nil then
    TU.fades[f] = true
    hooksecurefunc(f, "SetAlpha", function(self, v)
      local w = TU.want[self] or 1
      if TU.fading or w == 1 or secret(v) or type(v) ~= "number" then return end
      TU.fading = true; self:SetAlpha(v * w); TU.fading = nil
    end)
  end
  -- what the game has it at now, without ours (0: a bar faded out stays so)
  local now = f:GetAlpha()
  now = secret(now) and 1 or min(1, now / was)
  if now > 0.97 then now = 1 end
  TU.want[f] = want
  scaleFades(f, want)
  TU.fading = true; f:SetAlpha(now * want); TU.fading = nil
end
local function fadePart(key)
  if key == "tuchat" then for _, name in ipairs(chatNames()) do fadeFrame(name) end return end
  if PARTS[key] then fadeFrame(PARTS[key].frame) end
  if key == "tutracker" then fadeFrame("Questie_BaseFrame") end
end
function TU.fadeParts()
  local t = saved().alpha
  for key in pairs(type(t) == "table" and t or {}) do fadePart(key) end
end
function TU.setOpacity(key, v)
  local s = saved()
  s.alpha = type(s.alpha) == "table" and s.alpha or {}
  s.alpha[key] = v < 100 and v or nil
  if next(s.alpha) == nil then s.alpha = nil end
  fadePart(key)
end

-- the frames of a Hide box; the chat's windows are read each time (a whisper can open one), a loose one with its tab. The
-- typing boxes are UIParent's own and stay.
local function framesOf(e)
  if not e.chat then return e.frames end
  chatNames()   -- (who is docked now, for their Opacity)
  local t = { unpack(e.frames) }
  for _, name in ipairs(type(CHAT_FRAMES) == "table" and CHAT_FRAMES or {}) do
    t[#t + 1] = name
    local tab = _G[name .. "Tab"]
    if tab and (tab:GetParent() == UIParent or tab:GetParent() == TU.hider) then t[#t + 1] = name .. "Tab" end
  end
  return t
end

-- Under the hidden frame, or back on the parent it had. Changing a parent also changes the layer, so that is held for the
-- way there and let go again on the way back (as a boss add-on does with the quest tracker).
local function tuck(name, hide, hold)
  local f = _G[name]
  if not (f and f.SetParent) then return end
  local under = f:GetParent() == TU.hider
  if hide and not under then
    TU.parents[name] = f:GetParent() or UIParent
    if hold and TU.layers[name] == nil and f.HasFixedFrameStrata then
      TU.layers[name] = { f:HasFixedFrameStrata() and true or false, f:HasFixedFrameLevel() and true or false }
      pcall(f.SetFixedFrameStrata, f, true); pcall(f.SetFixedFrameLevel, f, true)
    end
    pcall(f.SetParent, f, TU.hider)
    TU.moved = true
  elseif not hide and under then
    TU.moved = true
    pcall(f.SetParent, f, TU.parents[name] or UIParent)
    local was = TU.layers[name]
    if was then
      pcall(f.SetFixedFrameStrata, f, was[1]); pcall(f.SetFixedFrameLevel, f, was[2])
      TU.layers[name] = nil
    end
  end
end

-- The room the game keeps for its own bars. His, 12-21: "it looks like the quest tracker is thrown off in position a bit. its
-- overlapping into bars 4 and 5" / "not by the setting just from our transition": the game stands its tracker (Questie copies
-- its place) and the open bags left of MultiBarRight and MultiBarLeft, and the cast bar above MultiBarBottomLeft, but counts
-- only bars that are visible (EditModeUtil's GetBarsLayoutSize), so hidden ones left no room. Those three (`room` in BARS)
-- stay visible to the game on a clear parent, with no mouse, while our own bar shows and the game's stands where it put it.
-- Settled once a load: a hidden bar brought back would run its own code under our name.
local function unclick(f, depth)
  if f.IsMouseEnabled and f:IsMouseEnabled() then pcall(f.EnableMouse, f, false) end
  if f.SetDrawBling then pcall(f.SetDrawBling, f, false) end   -- a cooldown's closing flash is drawn whatever the alpha
  if depth < 6 then for _, c in ipairs({ f:GetChildren() }) do unclick(c, depth + 1) end end
end
local function keepsRoom(n, d, f)
  if not d.room or TU.noRoom[d.blizz] then return false end
  local ok, home = false, nil
  if f.IsInDefaultPosition then ok, home = pcall(f.IsInDefaultPosition, f) else home, ok = false, true end
  if (ok and not home) or (not barDB(n).shown and not TU.clears[d.blizz]) then TU.noRoom[d.blizz] = true; return false end
  return true   -- (not placed yet, at login: kept until it is known)
end
local function tuckBar(n, d)
  local f = _G[d.blizz]
  if not (f and f.SetParent) then return end
  local to = keepsRoom(n, d, f) and TU.clear or TU.hider
  if f:GetParent() == to then return end
  pcall(f.SetParent, f, to)
  TU.moved = true
  if to == TU.clear and not TU.clears[d.blizz] then
    TU.clears[d.blizz] = true
    unclick(f, 0)
    if f.Selection then f.Selection:SetAlpha(0) end   -- the game's Edit Mode box for it, which ignores the parent's alpha
  end
end

function TU.hide()
  if InCombatLockdown() then TU.wait = true; return end
  TU.hider = TU.hider or CreateFrame("Frame", "DevilHUDTotalUIHider")
  TU.hider:Hide()
  if not TU.clear then
    TU.clear = CreateFrame("Frame", "DevilHUDTotalUIClear", UIParent)
    TU.clear:SetAllPoints(); TU.clear:SetAlpha(0)
  end
  for n, d in ipairs(BARS) do tuckBar(n, d) end
  for key in pairs(TU.own) do tuck(OWN[key].game, true) end
  if TU.totem then tuck("MultiCastActionBarFrame", true) end
  for key, d in pairs(PARTS) do
    if d.hideKey then   -- (the rest are hidden by their HIDES entry, below)
      local name = d.frame
      tuck(name, tucked(key))
      -- hidden, but up for the HUD's Edit mode: dimmed, as a bar whose Show box is unticked
      TU.dimmed[name] = TU.editing and partHidden(key) and true or nil
      fadeFrame(name)
    end
  end
  local set = hideSet()
  TU.late = {}
  for _, e in ipairs(HIDES) do
    -- a hidden one with a box comes back, dimmed, in the HUD's Edit mode too (2026-12-21 [B])
    local up = TU.gameEdit or (TU.editing and BOXEDHIDE[e.key])
    local hide = set[e.key] and not up and true or false
    local dim = set[e.key] and TU.editing and BOXEDHIDE[e.key] and not TU.gameEdit and true or nil
    for _, name in ipairs(framesOf(e)) do
      tuck(name, hide, true)
      TU.dimmed[name] = dim
      fadeFrame(name)
      if hide and not _G[name] then TU.late[name] = true end   -- made after login (Questie's): hidden as it appears, TU.watch
    end
  end
  TU.fadeParts()
  -- something went or came: the game lays its managed frames out again (its own function, which hands over to protected code)
  if TU.moved then TU.moved = nil; if ManageFramePositions then pcall(ManageFramePositions) end end
end

-- a Hide box in the UI Mode window
function TU.setHide(key, v)
  if InCombatLockdown() then hud.say(T("not in combat.")); TU.paintWindow(); return end
  local s = saved()
  s.hide = type(s.hide) == "table" and s.hide or {}
  s.hide[key] = v and true or nil
  TU.hide()
  TU.paintWindow()
end

-- The game's own Edit Mode, opened and closed. It puts some parts back on its own places as it closes, so they are hidden
-- again a moment after.
function TU.watchGameEdit()
  if not (EventRegistry and EventRegistry.RegisterCallback) then return end
  EventRegistry:RegisterCallback("EditMode.Enter", function() TU.lockAll(); TU.gameEdit = true; TU.hide() end, TU)
  EventRegistry:RegisterCallback("EditMode.Exit", function() TU.gameEdit = nil; C_Timer.After(0, function() TU.hide(); TU.place() end) end, TU)
end

-- Placing the game's frames (PARTS above). The frame's own C methods: SetPointBase / ClearAllPointsBase on an Edit Mode system
-- (kept there by EditModeSystemMixin:OnSystemLoad), the plain ones on anything else. Nothing moves unless it must.
local function scaleOf(f) return f:GetEffectiveScale() / UIParent:GetEffectiveScale() end
-- In a fight the game puts its bottom row back on its own places (every druid form change: the hidden main bar is shown again and
-- lays the row out; an XP bar fading in). His, 2026-12-22: "the bars are still snapping to the center for xp and reputation". A
-- frame that isn't protected (XP, rep, the minimap) goes straight back to ours, fight or not; a protected one (stance, pet, the
-- unit frames) can't be moved by an add-on until it ends (TU.wait).
local function stuck(f)
  if not InCombatLockdown() then return false end
  local ok, p = pcall(f.IsProtected, f)
  if ok and p == false then return false end
  TU.wait = true
  return true
end
local function anchor(f, p, rel, rp, x, y)
  if f:GetNumPoints() == 1 then
    local a, r, b, cx, cy = f:GetPoint(1)
    if a == p and r == rel and b == rp and cx and cy and math.abs(cx - x) < 0.01 and math.abs(cy - y) < 0.01 then return end
  end
  if stuck(f) then return end
  local clear, set = f.ClearAllPointsBase or f.ClearAllPoints, f.SetPointBase or f.SetPoint
  clear(f)
  set(f, p, rel, rp, x, y)
end
-- Questie's tracker takes the game's place: made at login, it copies the hidden game tracker's anchor (its GetWatchFramePoint), once.
-- Until the player drags or sizes it Questie's own way (Questie keeps that as its profile's TrackerLocation, and nothing else sets
-- it), it goes where the game's goes, at its size; after that it is Questie's alone. His, 2026-12-22: "when i close questies tracker
-- it likes to collapse to the middle of its box region": it had copied a centre.
local function questie(f)
  local q = _G.Questie_BaseFrame
  if f ~= _G.ObjectiveTrackerFrame or type(q) ~= "table" or not q.GetPoint or q.isMoving or q.isSizing then return end
  local Q = _G.Questie
  local pr = type(Q) == "table" and type(Q.db) == "table" and Q.db.profile
  if type(pr) == "table" then return pr.TrackerLocation == nil and q or nil end
  -- (no profile to read: only while the two stand on the same anchor)
  if q:GetNumPoints() ~= 1 or f:GetNumPoints() < 1 then return end
  local a, r, b, x, y = f:GetPoint(1)
  local qa, qr, qb, qx, qy = q:GetPoint(1)
  if a ~= qa or b ~= qb or (r or UIParent) ~= (qr or UIParent) or not (x and y and qx and qy) then return end
  if math.abs(x - qx) > 0.01 or math.abs(y - qy) > 0.01 then return end
  return q
end
local function follow(q, f)
  if not q or InCombatLockdown() and stuck(q) then return end   -- (its quest item buttons can lock it)
  local a, r, b, x, y = f:GetPoint(1)
  local qa, qr, qb, qx, qy = q:GetPoint(1)
  if q:GetNumPoints() ~= 1 or qa ~= a or qr ~= r or qb ~= b or qx ~= x or qy ~= y then q:ClearAllPoints(); q:SetPoint(a, r, b, x, y) end
  if math.abs(q:GetScale() - f:GetScale()) > 0.0005 then q:SetScale(f:GetScale()) end
end
-- the frame a part is seen as: Questie's tracker while it is up in the game tracker's place, else the part's own
local function seen(f)
  local q = questie(f)
  return q and q:IsShown() and q or f
end
-- a part to its spot: its centre x, y from the screen's centre; one that changes height, its top left corner from the screen's
-- (left, top: given, or as it stands round that centre). From the top as the game anchors its tracker: the game works out the
-- tracker's height from that offset (ObjectiveTrackerContainerMixin:UpdateHeight)
local function corners(f, x, y)
  local k = scaleOf(f)
  return UIParent:GetWidth() / 2 + x - (f:GetWidth() or 0) * k / 2, y + (f:GetHeight() or 0) * k / 2 - UIParent:GetHeight() / 2
end
local function putAt(key, f, x, y, left, top)
  local k = scaleOf(f)
  if not PARTS[key].top then anchor(f, "CENTER", UIParent, "CENTER", x / k, y / k); return end
  if not (left and top) then left, top = corners(seen(f), x, y) end
  local q = questie(f)
  anchor(f, "TOPLEFT", UIParent, "TOPLEFT", left / k, top / k)
  follow(q, f)
end
-- the game's own anchor, before our first move: Reset puts it back (a part with no home of ours)
local function remember(key, f)
  if TU.orig[key] then return end
  local pts = {}
  for i = 1, f:GetNumPoints() do pts[i] = { f:GetPoint(i) } end
  TU.orig[key] = pts
end
local function frameOf(key)   -- (a frame this client lacks: nothing)
  local d = PARTS[key]
  local f = d and _G[d.frame]
  return type(f) == "table" and f.GetPoint and f or nil
end
local function spotOf(key)
  local d, s = PARTS[key], saved()
  if d.saveKey then return s[d.saveKey] end
  local at = type(s.place) == "table" and s.place[key] or nil
  if at and d.top and not at.top then return nil end   -- (saved by its centre before 2026-12-22, unreleased: the game's place again)
  return at
end
local function setSpot(key, at)
  hud.settle()
  local d, s = PARTS[key], saved()
  if d.saveKey then s[d.saveKey] = at; return end
  s.place = type(s.place) == "table" and s.place or {}
  s.place[key] = at
  if next(s.place) == nil then s.place = nil end
end

-- Questie's tracker, never moved in Edit mode, hangs from the game's place by its right side. Closing it makes it narrower, so its title
-- slid to the right, and back on opening. His, 2026-12-24: "it shifts to the right a bit when you close it". Closed, it is moved left by
-- the width it lost. The open width is kept (tui.questW) for a login with it closed. One held by its left side needs nothing.
local function questHold()
  local q = questie(_G.ObjectiveTrackerFrame)
  local char = q and type(_G.Questie) == "table" and type(_G.Questie.db) == "table" and _G.Questie.db.char
  if type(char) ~= "table" or q:GetNumPoints() ~= 1 or InCombatLockdown() and stuck(q) then return end
  local s, w = saved(), q:GetWidth()
  local a, r, b, x, y = q:GetPoint(1)
  if not (a and x and y) then return end
  local dx = 0
  if char.isTrackerExpanded then s.questW = w
  elseif (tonumber(s.questW) or 0) > w then dx = (s.questW - w) * (a:find("RIGHT") and 1 or a:find("LEFT") and 0 or 0.5) end
  local set = TU.questAt   -- what we moved it by, while it still stands where we put it
  local was = set and set[1] == a and math.abs(set[2] - x) < 0.01 and set[3] or 0
  if math.abs(was - dx) < 0.01 then return end
  x = x + was - dx
  q:ClearAllPoints(); q:SetPoint(a, r, b, x, y)
  TU.questAt = { a, x, dx }
end
local function questWatch()   -- (made after login: looked for on every pass)
  local q = _G.Questie_BaseFrame
  if type(q) ~= "table" or not q.GetPoint then return end
  if TU.questSeen ~= q and type(q.SetWidth) == "function" then
    TU.questSeen = q
    hooksecurefunc(q, "SetWidth", questHold)   -- (at once, in Questie's own pass: nothing is seen to jump)
  end
  questHold()
end

-- Size (his, 2026-12-22: "we should add size sliders for every ui element"; the plan approved, "correct yes. no conflicts with
-- your statement"): a part's own scale in percent, 50-200, saved db.tui.size[key]; none = the game's own, untouched. Set by
-- the frame's own C method, SetScaleBase (kept by EditModeSystemMixin:OnSystemLoad), never SetScale: that is SetScaleOverride,
-- which re-anchors the frame through SetPointOverride (the move's taint, above). Out of combat only (the unit frames and the
-- stance and pet bars are protected). The game's own scale, as our first size found it, is put back by Reset.
TU.origScale = {}
local SIZE_LO, SIZE_HI = 50, 200
-- The stance bar's while the player hasn't picked one: small; on Action Bar 2 (Centered UI, no room beside the bars) no wider than that bar.
function TU.stanceSize()
  local h, c = TU.own.tustance, barDB(2)
  if h and (h.n or 0) > 0 and hud.setups and hud.setups.now() == "center" and c.beside and c.shown and not ownDB("tustance").vertical and not TU.stanceSpot() then
    local d = TU.dims(c)
    return min(TINY, max(20, floor((d.w - (h.n - 1) * d.gap) / h.n)) / STANCE * 100)
  end
  return TINY
end
-- The stance bar's place on Action Bar 1's row, left of the bars there (his, 2026-12-24: "Id probably just move it down personally",
-- "to the left of action bar 1"). Its left and bottom; nil where the screen ends, or the chat (at its own place), another bar or a part moved by
-- hand is in its way. Its right end stays 12 beside them, however many icons it has: it grows to the left.
local chatRoom
local ASIDE = 12
function TU.stanceSpot()
  local h, S = TU.own.tustance, hud.setups
  if not (h and (h.n or 0) > 0 and S and S.now() ~= "hud") or spotOf("tustance") then return end
  local l, b
  if S.now() == "center" then l, b = S.foot()
  elseif barDB(1).shown and TU.bars[1] then l, b = uiRect(TU.bars[1]) end   -- (UI Mode: the same, 2026-12-25)
  if not l then return end
  local own = saved().size
  own = type(own) == "table" and own.tustance
  return TU.stanceFits(l, b, STANCE * (own and clamp(own, SIZE_LO, SIZE_HI) or TINY) / 100, ownDB("tustance"), own, h.n)
end
function TU.stanceFits(l, b, size, c, own, count)
  local gap = (clamp(c.pad or 2, 0, 10) + 2) * (own and size / STANCE or 1)
  local w, t = count * (size + gap) - gap, size
  if c.vertical then w, t = t, w end
  local x = l - ASIDE - w
  if x < 4 then return end
  local function hits(rl, rb, rw, rh) return rl and x < rl + rw and x + w > rl and b < rb + rh and b + t > rb end
  if hits(chatRoom()) then return end
  for n = 1, #BARS do if barDB(n).shown and TU.bars[n] and not barDB(n).beside and hits(uiRect(TU.bars[n])) then return end end
  for key in pairs(PARTS) do
    local f = key ~= "tustance" and key ~= "tuchat" and spotOf(key) and frameOf(key)
    if f and f:IsShown() and not (f:GetParent() == TU.hider) and hits(uiRect(f)) then return end
  end
  return x, b, w, t
end
local function sizeOf(key)
  local s = saved().size
  return type(s) == "table" and s[key] or hud.setups and hud.setups.size(key, frameOf(key)) or key == "tustance" and TU.stanceSize() or key == "tupetbar" and TINY or nil
end
local function rawScale(f, k)
  local set = f.SetScaleBase or f.SetScale
  set(f, k)
end
-- The chat window's size is its width and height, as in the game's Edit Mode: scaled, only the main window's words would grow, not the
-- docked ones'. TU.chatWas: the game's own, for Reset; TU.chatSet: ours, so a size the game sets again is known for its own.
local CHAT_W, CHAT_H = { 250, 800 }, { 120, 800 }   -- the frame's own bounds (FloatingChatFrame.xml)
local function chatIs(f, t) return t and math.abs(f:GetWidth() - t[1]) < 0.5 and math.abs(f:GetHeight() - t[2]) < 0.5 end
local function chatSize(f, w, h)
  if not chatIs(f, TU.chatSet) then TU.chatWas = { f:GetWidth(), f:GetHeight() } end
  TU.chatSet = { w, h }
  if not chatIs(f, TU.chatSet) then f:SetSize(w, h) end
end
local function sized(key, f)
  if key == "tuchat" then
    local c = saved().chat
    if type(c) == "table" and c.w and c.h then chatSize(f, c.w, c.h)
    elseif TU.chatSet then
      TU.chatSet = nil
      if TU.chatWas then f:SetSize(TU.chatWas[1], TU.chatWas[2]); TU.chatWas = nil end
    end
    return
  end
  local pct = sizeOf(key)
  if pct then
    if not TU.origScale[key] then TU.origScale[key] = f:GetScale() end
    local k = clamp(pct, SIZE_LO, SIZE_HI) / 100
    if math.abs(f:GetScale() - k) > 0.0005 and not stuck(f) then
      rawScale(f, k)
      if OWN[key] then TU.layoutOwn(key) end   -- (its gaps are measured at its size)
    end
  elseif TU.origScale[key] and not stuck(f) then
    rawScale(f, TU.origScale[key])
    TU.origScale[key] = nil
  end
end
local function clearSize(key)
  if key == "tuchat" then saved().chat = nil end
  local s = saved()
  if type(s.size) ~= "table" then return end
  s.size[key] = nil
  if next(s.size) == nil then s.size = nil end
end
-- the slider's number: the saved size, else the frame's own scale now (the game's)
function TU.sizeNow(key)
  local pct = sizeOf(key)
  if pct then return pct end
  local f = frameOf(key)
  return f and round(f:GetScale() * 100) or 100
end

-- His, 12-21: "the bag bar should be in the bottom right of the screen, the micro menu budged to the left of it", then "the micro
-- menu can be sandwiched against the bagbar": the bag bar in the corner; the micro menu flush against the bag bar wherever it stands.
local function away(f)   -- hidden by its Hide box: under our hidden frame, or in one that is
  local p = f:GetParent()
  return p ~= nil and (p == TU.hider or p.GetParent and p:GetParent() == TU.hider)
end
-- Centered UI on a narrow screen: the micro menu on top of the bag bar where it would reach the bars around the HUD, and the two of them
-- over those where even the bag bar would.
local function corner(key, f)
  local k = scaleOf(f)
  local bags = _G.BagsBar
  local b = hud.setups and hud.setups.block()
  local edge = UIParent:GetWidth() - 4
  if key == "tumicro" and bags and bags ~= f then
    local left = edge - (bags:GetWidth() or 0) * scaleOf(bags) - (f:GetWidth() or 0) * k
    if b and not spotOf("tubags") and left < b.r + 8 then anchor(f, "BOTTOMRIGHT", bags, "TOPRIGHT", 0, 4 / k)
    else anchor(f, "BOTTOMRIGHT", bags, "BOTTOMLEFT", 0, 0) end
  else
    local y = b and edge - (f:GetWidth() or 0) * k < b.r + 8 and b.t + 4 or 4
    anchor(f, "BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -4 / k, y / k)
  end
end

-- how high and how far left the two of them reach, for the consumables bag that stands over them (consumables.lua)
function TU.cornerTop()
  local top, left = 0, UIParent:GetWidth()
  for _, key in ipairs({ "tumicro", "tubags" }) do
    local f = not spotOf(key) and frameOf(key)
    if f and f:IsShown() and not away(f) then
      local l, b, _, h = uiRect(f)
      if l then top, left = max(top, b + h), min(left, l) end
    end
  end
  return top, left
end

-- The game's bottom stack, rebuilt on the HUD's Action Bar 1 (mine, on the approved mock-up): in the game's order, each part in
-- the first free row above the bar, clear of the HUD's other bars, so nothing ends up under one. Only parts the game has up and
-- the player hasn't placed; a moved one leaves the stack. No Action Bar 1 shown: the game's own places.
-- The XP and reputation bars lie along the top of the screen in both setups (his, 2026-12-24 for Centered UI, 12-25 for UI Mode: "Its something
-- people dont always care about. Especially at 60"). Centered UI: the small bars over Action Bar 2 on the left, clear of the HUD.
local function topBars()   -- the reputation bar at the edge, the XP bar under it, or alone there
  local down = 0
  for _, key in ipairs({ "turep", "tuxp" }) do
    local f = frameOf(key)
    if f and f.GetRect and f:IsShown() and not spotOf(key) and not away(f) then
      local k = scaleOf(f)
      anchor(f, "TOP", UIParent, "TOP", 0, -down / k)
      down = (f:GetHeight() or 0) * k - 1
    end
  end
end
function TU.stack()
  topBars()
  local h1 = TU.bars[1]
  local with = hud.setups and hud.setups.block()
  if not (h1 and (with or barDB(1).shown)) then return end
  local l, b, w, h = uiRect(h1)
  if with then l, b, w, h = with.l, with.t, with.r - with.l, 0 end
  if not l then return end
  local blocks = {}
  if with then blocks[1] = { with.hl, with.low, with.hr - with.hl, with.htop - with.low } end
  for n = 2, #BARS do
    if barDB(n).shown and TU.bars[n] then
      local bl, bb, bw, bh = uiRect(TU.bars[n])
      if bl then blocks[#blocks + 1] = { bl, bb, bw, bh } end
    end
  end
  -- and what the player has moved by hand (2026-12-24: the leave-vehicle button stood on his stance bar)
  for _, key in ipairs(STACK) do
    local f = PARTS[key] and spotOf(key) and frameOf(key)
    if f and f:IsShown() and not away(f) then
      local pl, pb, pw, ph = uiRect(f)
      if pl and pw > 0 and ph > 0 then blocks[#blocks + 1] = { pl, pb, pw, ph } end
    end
  end
  local y = b + h + 4   -- the game's BOTTOM_ACTION_BARS_SPACER_Y
  local over = y
  local two = with and barDB(2)
  if two and two.beside and two.shown and TU.bars[2] then   -- (Centered UI: the small bars on Action Bar 2, which is lower than the HUD)
    local _, tb, _, th = uiRect(TU.bars[2])
    y = tb and tb + th + 4 or y
  end
  local sx, sy = nil, nil
  sx, sy = TU.stanceSpot()
  for _, key in ipairs(STACK) do
    local d = PARTS[key] or { frame = key, indent = 30 }
    local f = _G[d.frame]
    -- (a pet bar with no pet out gets its spot too, with no row kept: a pet called in a fight finds it there; the leave button the same)
    local waits = f and not f:IsShown() and (f == TU.own.tupetbar and pets() or f == TU.leave)
    local from = y
    if key ~= "tuxp" and key ~= "turep" and type(f) == "table" and f.GetRect and not (PARTS[key] and spotOf(key)) and (f:IsShown() or waits) and not away(f) then
      local k = scaleOf(f)
      local fw, fh = (f:GetWidth() or 0) * k, (f:GetHeight() or 0) * k
      if key == "tustance" and sx then
        anchor(f, "BOTTOMLEFT", UIParent, "BOTTOMLEFT", sx / k, sy / k)
      elseif fw > 0 and fh > 0 then
        local x = l + (d.indent or 0)
        if key == "tustance" then   -- flush with the bar it stands on (his, 2026-12-24: "flush it to the left wall")
          x = two and two.beside and two.shown and TU.bars[2] and uiRect(TU.bars[2]) or l
        end
        -- clear of the HUD (one that ends with the bar it stands on is: the stance bar of four on Action Bar 2)
        if with and x + fw > with.hl - (key == "tustance" and 3 or 8) then x = max(4, with.hl - 8 - fw) end
        for _ = 1, 12 do
          local hit
          for _, r in ipairs(blocks) do
            if x < r[1] + r[3] and x + fw > r[1] and y < r[2] + r[4] and y + fh > r[2] then hit = r; break end
          end
          if not hit then break end
          y = hit[2] + hit[4] + 4
        end
        anchor(f, "BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / k, y / k)
        y = waits and from or y + fh + 4
      end
    end
  end
  return with and max(y, over)
end

-- The chat's buttons stand on the side nearer the screen's edge. The game sees to it as a tab is dragged (FCF_UpdateButtonSide); moved by
-- us, it is done here the way FCF_SetButtonSide does, without its notes on the frames (written by us, they would taint them).
local function chatSide(f, again)
  local l, _, w = uiRect(f)
  if not l then return end
  local side = l <= UIParent:GetWidth() - l - w and "left" or "right"
  if not again and side == (TU.chatSide or f.buttonSide or "left") then return end
  TU.chatSide = side
  for _, name in ipairs(chatNames()) do
    local c = _G[name]
    local b, bg = c and KEYOF[name] and c.buttonFrame, c and c.Background
    if b and bg then
      b:ClearAllPoints()
      if side == "left" then
        b:SetPoint("TOPRIGHT", bg, "TOPLEFT", -3, -3); b:SetPoint("BOTTOMRIGHT", bg, "BOTTOMLEFT", -3, 6)
      else
        b:SetPoint("TOPLEFT", bg, "TOPRIGHT", 3, -3); b:SetPoint("BOTTOMLEFT", bg, "BOTTOMRIGHT", 3, 6)
      end
    end
  end
end

-- Centered UI, on a narrow screen: a chat window nobody has placed, whose foot would lie under the block, stands over it and the
-- small bars there (top), with room for its typing box. Where the game has it is read again whenever it isn't where we put it.
local function chatHome(f)   -- where the chat belongs, wherever it stands now
  local l, y, w, h = uiRect(f)
  local put, own = TU.chatPut, TU.chatHome
  if l and put and own and math.abs(l - put[1]) < 0.6 and math.abs(y - put[2]) < 0.6 then l, y = own[1], own[2] end
  return l, y, w, h
end
-- the chat with its typing box, for the stance bar; nothing while it is hidden, or moves up for the bars anyway (chatClear)
function chatRoom()
  local f = frameOf("tuchat")
  if not (f and f:IsShown()) or partHidden("tuchat") then return end
  local l, y, w, h = chatHome(f)
  if not l then return end
  local b = not spotOf("tuchat") and hud.setups.block()
  if b and l < b.r and l + w > b.l and y - 34 < b.t then return end
  return l, y - 34, w, h + 34
end
local function chatClear(top)
  local f = frameOf("tuchat")
  local b = top and hud.setups and hud.setups.block()
  if not (b and f) or spotOf("tuchat") or partHidden("tuchat") then return end
  local l, y, w, h = uiRect(f)
  if not l then return end
  local put, own = TU.chatPut, TU.chatHome
  if not (put and math.abs(l - put[1]) < 0.6 and math.abs(y - put[2]) < 0.6) then own = { l, y }; TU.chatHome, TU.chatPut = own, nil end
  local want = own[2]
  if own[1] < b.r and own[1] + w > b.l and own[2] - 34 < b.t then want = max(want, top + 34) end
  if own[1] < b.hr and own[1] + w > b.hl and want - 34 < b.htop then want = b.htop + 42 end   -- (so wide that it reaches the HUD itself)
  if want == own[2] and not TU.chatPut then return end
  remember("tuchat", f)
  TU.chatPut = { own[1], want }
  putAt("tuchat", f, own[1] + w / 2 - UIParent:GetWidth() / 2, want + h / 2 - UIParent:GetHeight() / 2)
end

-- Every part to its spot: placed by the player, else our home for it, else left where the game has it.
function TU.place()
  if not TU.built then return end   -- (in a fight: only what isn't protected, stuck)
  if TU.gameEdit then return end   -- not against the player's hand in the game's Edit Mode
  for _, key in ipairs(ORDER) do
    local d, f = PARTS[key], frameOf(key)
    if f and f.GetPoint then
      sized(key, f)   -- its size first: the spot below is its centre at that size
      local at = spotOf(key)
      if at then
        if not (d.home or d.stack) then remember(key, f) end
        local x, y, right = hud.onScreen(at[1], at[2], 1, d.top)
        putAt(key, f, x, y, at.left and at.left + right, at.top)
      elseif d.home == "corner" then
        corner(key, f)
      elseif key == "tucast" and not f.attachedToPlayerFrame then
        -- Centered UI: the game's cast bar stands over the bars it knows of, which is on the HUD's icons: over the HUD instead
        local b = hud.setups and hud.setups.over()
        if b then
          TU.castUp = true
          remember(key, f)
          local k = scaleOf(f)
          anchor(f, "BOTTOM", UIParent, "BOTTOMLEFT", (b.hl + b.hr) / 2 / k, (b.htop + 10) / k)
        elseif TU.castUp and hud.setups and hud.setups.now() == "total" then   -- (the player moved the HUD off the bars)
          TU.castUp = nil
          TU.unplace(key)
        end
      end
      if key == "tuchat" and (at or TU.chatSide) then chatSide(f) end
    end
  end
  chatClear(TU.stack())
  if hud.cons then hud.cons.follow() end
  questWatch()
  if hud.setups then hud.setups.heaped() end
end
-- the top of our bars and the parts standing on them, between l and r (for the HUD over them, UI Mode), screen units from the bottom left
function TU.heap(l, r)
  local top, low = 0, UIParent:GetHeight() * 0.3
  local function look(f, waits)
    if not (f and (f:IsShown() or waits)) or away(f) then return end
    local x, y, w, h = uiRect(f)
    if x and w > 0 and h > 0 and x < r and x + w > l and y < low then top = max(top, y + h) end
  end
  for n = 1, #BARS do if barDB(n).shown then look(TU.bars[n]) end end
  for _, key in ipairs(STACK) do
    local f = _G[(PARTS[key] or { frame = key }).frame]
    if type(f) == "table" and f.GetRect then look(f, f == TU.own.tupetbar and pets()) end   -- (a pet called in a fight finds its room)
  end
  return top
end
TU.placeParts = TU.place
-- the saved places, for the core (hud.settle), and everything to where it goes on a screen of another size
hud.walks[#hud.walks + 1] = function(each)
  local s = saved()
  for _, k in ipairs({ "bars", "game" }) do
    for _, c in pairs(type(s[k]) == "table" and s[k] or {}) do if c.x and c.y then each(c, "x", "y", 1) end end
  end
  for key, d in pairs(PARTS) do
    local at = spotOf(key)
    if at then each(at, 1, 2, 1, d.top) end
  end
end
function TU.screen()
  if not TU.built then return end
  for n = 1, #BARS do TU.layout(n) end   -- (in a fight: at its end)
  TU.place()
end
local function unplace(key)
  local f, pts = frameOf(key), TU.orig[key]
  if not (f and pts) then return end
  local q = questie(f)   -- (before the anchor changes: is Questie's standing on it?)
  local clear, set = f.ClearAllPointsBase or f.ClearAllPoints, f.SetPointBase or f.SetPoint
  clear(f)
  for _, p in ipairs(pts) do pcall(set, f, unpack(p)) end
  TU.orig[key] = nil
  if f:GetNumPoints() > 0 then follow(q, f) end
end
TU.unplace = unplace

-- The game lays its frames out again on its own (a layout, a bar shown, the pet bar on a summon): ours go back after it. A
-- secure hook runs after the game's function and leaves its caller clean; in a fight, only what isn't protected.
function TU.hookGame()
  if TU.hooked then return end
  TU.hooked = true
  local again = function() TU.place() end
  local m = EditModeManagerFrame
  if m then
    for _, fn in ipairs({ "UpdateBottomActionBarPositions", "UpdateRightActionBarPositions", "UpdateTopFramePositions" }) do
      if type(m[fn]) == "function" then hooksecurefunc(m, fn, again) end
    end
  end
  if type(ManageFramePositions) == "function" then hooksecurefunc("ManageFramePositions", again) end
  -- a chat window docked or pulled out (a whisper's comes on its own): our Opacity, and the buttons' side, with it
  for _, fn in ipairs({ "FCF_DockFrame", "FCF_UnDockFrame" }) do
    if type(_G[fn]) == "function" then
      hooksecurefunc(fn, function()
        if TU.chatSoon then return end
        TU.chatSoon = true
        C_Timer.After(0, function()
          TU.chatSoon = nil
          if type(saved().alpha) == "table" and saved().alpha.tuchat then fadePart("tuchat") end
          local f = frameOf("tuchat")
          if f and TU.chatSide then chatSide(f, true) end
        end)
      end)
    end
  end
  -- Size: the game sets a frame's own size again (a layout, its Edit Mode's slider, by SetScaleOverride): that becomes the
  -- game's size for Reset, and ours goes back on a frame later, outside the game's pass
  for key in pairs(PARTS) do
    local f = frameOf(key)
    if f and f.SetScaleBase and type(f.SetScale) == "function" then
      hooksecurefunc(f, "SetScale", function(self)
        if not sizeOf(key) then return end
        TU.origScale[key] = self:GetScale()
        TU.placeSoon()
      end)
    end
  end
end
function TU.placeSoon()
  if TU.placeSoonSet then return end
  TU.placeSoonSet = true
  C_Timer.After(0, function()
    TU.placeSoonSet = nil
    TU.place()
  end)
end

---------------------------------------------------------------------------------------------
-- Start: at login with UI Mode on (or after a fight, when the login was in one)
---------------------------------------------------------------------------------------------
function TU.start()
  if TU.built or not TU.on() then return end
  if InCombatLockdown() then TU.startWait = true; return end
  TU.startWait = nil
  if not saved().game then TU.copyGame() end
  for n = 1, #BARS do TU.bars[n] = newBar(n) end
  TU.stance = newOwn("tustance")
  newOwn("tupetbar")
  TU.totem = newTotem()
  TU.leave = newLeave()
  TU.built = true
  TU.hide()
  for n = 1, #BARS do TU.layout(n) end
  for key in pairs(TU.own) do TU.layoutOwn(key) end
  TU.showTotem()
  TU.showLeave()
  TU.lend()
  TU.names()
  TU.place()
  TU.hookGame()
  TU.drawAll()
  TU.watch()
  TU.watchGameEdit()
  TU.watchMenus()
end

-- after a fight: whatever waited for it
function TU.catchUp()
  if not TU.wait or InCombatLockdown() then return end
  TU.wait = nil
  TU.hide()
  for n = 1, #BARS do TU.layout(n) end
  for key in pairs(TU.own) do TU.layoutOwn(key) end
  TU.showTotem()
  TU.showLeave()
  TU.lend()
  TU.place()
end

---------------------------------------------------------------------------------------------
-- Edit mode (the core's hud.edit calls these, as it calls the consumables bag's)
---------------------------------------------------------------------------------------------
local function cursor()
  local x, y = GetCursorPosition()
  local k = UIParent:GetEffectiveScale()
  return x / k, y / k
end
-- a piece's centre, offsets from the screen's centre, UIParent units
local function centreOf(f)
  local l, b, w, h = uiRect(f)
  if not l then return end
  return l + w / 2 - UIParent:GetWidth() / 2, b + h / 2 - UIParent:GetHeight() / 2
end
local function targetOf(key)
  local n = barOf(key)
  if n then return TU.bars[n] end
  local f = frameOf(key)
  return f and seen(f)
end
-- put a piece's centre at x, y (and keep it: on let-go only). exact: a game frame snapped to something keeps the tenths, or
-- two bars of 8.5 would rest half a pixel apart or over each other
local function moveTo(key, x, y, keep, exact)
  if exact and not barOf(key) then x, y = floor(x * 10 + 0.5) / 10, floor(y * 10 + 0.5) / 10
  else x, y = round(x), round(y) end
  local n = barOf(key)
  if n then
    local h = TU.bars[n]
    h:ClearAllPoints(); h:SetPoint("CENTER", UIParent, "CENTER", x, y)
    if keep then hud.settle(); local c = barDB(n); c.x, c.y, c.beside = x, y, nil; TU.place() end   -- the stack stands on Action Bar 1
  else
    local f = frameOf(key)
    if not f then return end
    if keep then
      local at = { x, y }
      if PARTS[key].top then at.left, at.top = corners(seen(f), x, y) end
      setSpot(key, at); TU.place()
    else putAt(key, f, x, y) end
  end
end

local function grab(m)
  if InCombatLockdown() then return end
  local f = targetOf(m.key)
  local ox, oy = centreOf(f)
  if not ox then return end
  local d = PARTS[m.key]
  if d and f and not (d.home or d.stack) then remember(m.key, frameOf(m.key)) end   -- before the first move: the game's own anchor, for Reset
  local sx, sy = cursor()
  TU.held = { m = m, sx = sx, sy = sy, ox = ox, oy = oy }
  GameTooltip:Hide()
  m:SetScript("OnUpdate", function()
    local h = TU.held
    if not h or InCombatLockdown() then return end
    local cx, cy = cursor()
    if not h.moved and math.abs(cx - h.sx) + math.abs(cy - h.sy) <= 4 then return end
    h.moved = true
    moveTo(m.key, h.ox + cx - h.sx, h.oy + cy - h.sy)
    local _, _, ax, ay = E.magnet(m, m.key)
    E.lines(ax, ay)
  end)
end
local function release(m)
  local h = TU.held
  TU.held = nil
  m:SetScript("OnUpdate", nil)
  E.lines(nil, nil)
  if not h then return end
  if not h.moved then
    if E.on then E.hover(m, false); E.select(m.key) end   -- (a frame unlocked in play, TU.unlock: a plain click does nothing)
    return
  end
  if InCombatLockdown() then return end
  -- snapped on the drop, as the HUD's parts: E.magnet's move is in the HUD's units
  local dx, dy, ax, ay = E.magnet(m, m.key)
  local k = hud:GetEffectiveScale() / UIParent:GetEffectiveScale()
  local x, y = centreOf(targetOf(m.key))
  if x then
    -- the way it didn't snap still goes to a whole pixel
    x = ax and x + dx * k or round(x)
    y = ay and y + dy * k or round(y)
    moveTo(m.key, x, y, true, true)
  end
  if E.on then E.fit() else TU.fitLoose(m.key) end
end

local function newBox(key)
  local m = CreateFrame("Frame", nil, UIParent)
  m:SetFrameStrata("HIGH")
  m:SetFrameLevel(60)
  m.key = key
  m.label = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
  m.label:Hide()
  E.paintBox(m, false)
  if key == "tuchat" then TU.addGrip(m) end
  m:EnableMouse(true)
  m:SetScript("OnMouseDown", function(self, btn) if btn == "LeftButton" then grab(self) end end)
  m:SetScript("OnMouseUp", function(self) release(self) end)
  m:SetScript("OnEnter", function(self) E.hover(self, true) end)
  m:SetScript("OnLeave", function(self) E.hover(self, false) end)
  m:Hide()
  TU.boxes[key] = m
  return m
end

-- which pieces get a box: every bar that shows (and one unticked while it is selected); the game's frames, hidden or not
-- (TU.hide has them up, dimmed): the `always` ones even while the game has them down (no target, no party), the rest (the stack:
-- rep, stance, pet and totem bars) only while the game shows them, so a class never sees a box for a bar it has no use for
-- The chat window's size: by its corner, as a chat window the game unlocks has, in Edit mode and unlocked in play; and by Edit mode's
-- Width and Height. cx, cy: its middle from the screen's.
local function keepChat(f, w, h, cx, cy)
  remember("tuchat", f)
  chatSize(f, w, h)
  saved().chat = { w = w, h = h }
  setSpot("tuchat", { floor(cx * 10 + 0.5) / 10, floor(cy * 10 + 0.5) / 10 })
  TU.place()
  if E.on then E.fit() else TU.fitLoose("tuchat") end
end
function TU.setChat(w, h)
  if InCombatLockdown() then hud.say(T("not in combat.")); if E.on then E.paintSettings() end; return end
  local f = frameOf("tuchat")
  local l, b, ow, oh = uiRect(f)
  if not l then return end
  w, h = clamp(round(w or ow), CHAT_W[1], CHAT_W[2]), clamp(round(h or oh), CHAT_H[1], CHAT_H[2])
  local W, H = UIParent:GetWidth(), UIParent:GetHeight()
  -- away from its nearest screen edges, as the other frames grow
  local cx = (l + ow / 2 < W / 2) and l + w / 2 or l + ow - w / 2
  local cy = (b + oh / 2 < H / 2) and b + h / 2 or b + oh - h / 2
  keepChat(f, w, h, cx - W / 2, cy - H / 2)
end
function TU.addGrip(m)
  local g = CreateFrame("Button", nil, m)
  g:SetSize(20, 20); g:SetPoint("BOTTOMRIGHT", -2, 2); g:SetFrameLevel(m:GetFrameLevel() + 5)
  for set, art in pairs({ SetNormalTexture = "Up", SetHighlightTexture = "Highlight", SetPushedTexture = "Down" }) do
    g[set](g, "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-" .. art)
  end
  local from
  local function stop()
    local o = from
    from = nil
    g:SetScript("OnUpdate", nil)
    if o and o.nw then keepChat(o.f, o.nw, o.nh, o.l + o.nw / 2 - UIParent:GetWidth() / 2, o.t - o.nh / 2 - UIParent:GetHeight() / 2); if E.on then E.paintSettings() end end
  end
  g:SetScript("OnMouseDown", function(_, btn)
    if btn ~= "LeftButton" or InCombatLockdown() then return end
    if E.on then E.select("tuchat") end
    local f = frameOf("tuchat")
    local l, b, w, h = uiRect(f)
    if not l then return end
    remember("tuchat", f)
    local x, y = cursor()
    from = { f = f, l = l, t = b + h, w = w, h = h }
    GameTooltip:Hide()
    g:SetScript("OnUpdate", function()
      local cx, cy = cursor()
      local nw, nh = clamp(round(w + cx - x), CHAT_W[1], CHAT_W[2]), clamp(round(h + y - cy), CHAT_H[1], CHAT_H[2])
      if nw == (from.nw or round(w)) and nh == (from.nh or round(h)) then return end
      from.nw, from.nh = nw, nh
      local k = scaleOf(f)
      chatSize(f, nw, nh)
      anchor(f, "TOPLEFT", UIParent, "BOTTOMLEFT", l / k, from.t / k)   -- its top left corner stays
    end)
  end)
  g:SetScript("OnMouseUp", stop)
  g:SetScript("OnHide", stop)   -- (a fight, or locked, mid-drag: it keeps the size it has)
  m.grip = g
end
local function boxed(key)
  local n = barOf(key)
  if n then return TU.bars[n] and (barDB(n).shown or E.sel == key) end
  local d, f = PARTS[key], frameOf(key)
  if not (d and f) then return false end
  return (d.always or E.sel == key or f:IsShown()) and true or false
end
-- a game frame's box: pinned to the frame's own corners, so it is the frame's size whatever resizes it (2026-12-22, his: "the
-- edit bubbles around the xp bars, minimap etc do not shrink with the actual respective ui piece shrinking", "this makes
-- positioning fail with snapping": the snap lines up boxes). Exactly on the frame, as Blizzard's Edit Mode draws its own; 3 out
-- at first, his: "the blue outline is still much larger than the actual xp/rep bars so snapping forces a gap and they cant
-- natually rest correctly" (an XP bar at 50% is 8.5 tall). A thin one can be grabbed a little past its edges, by its hit area,
-- never far enough to cover a bar resting on it; a frame with no size yet (no party) gets a small box on its spot.
-- Questie's tracker up in the game tracker's place: the box is on Questie's, the one seen.
local GRIP_W, GRIP_H = 36, 22
local HIT_H = 12
local function fitBox(m, f)
  f = seen(f)
  local k = scaleOf(f)
  local w, h = (f:GetWidth() or 0) * k, (f:GetHeight() or 0) * k
  m:ClearAllPoints()
  if w >= 1 and h >= 1 then
    local o = (f == TU.own.tustance or f == TU.own.tupetbar) and 3 * k or 0   -- the small bars' as the bars': round their icons' frames
    local x1, x2, y1, y2 = o, o, o, o
    if m.key == "tuchat" then   -- round its tabs, buttons and typing box too, so none of them is off the screen's edge it rests on
      local l, b = uiRect(f)
      for _, p in ipairs(l and { f.Background or false, f.buttonFrame or false, _G.GeneralDockManager or false, f.editBox or false } or {}) do
        local pl, pb, pw, ph = uiRect(p or nil)
        if pl and pw > 0 and ph > 0 then
          x1, x2, y1, y2 = max(x1, l - pl), max(x2, pl + pw - l - w), max(y1, b - pb), max(y2, pb + ph - b - h)
        end
      end
      w, h = w + x1 + x2, h + y1 + y2
    end
    m:SetPoint("TOPLEFT", f, "TOPLEFT", -x1, y2); m:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", x2, -y1)
  else
    m:SetPoint("CENTER", f, "CENTER", 0, 0); m:SetSize(GRIP_W, GRIP_H)
    w, h = GRIP_W, GRIP_H
  end
  local gx, gy = max(0, (HIT_H - w) / 2), max(0, (HIT_H - h) / 2)
  m:SetHitRectInsets(-gx, -gx, -gy, -gy)
end

---------------------------------------------------------------------------------------------
-- Unlock Frame: a unit frame moved without Edit mode. His, 2026-12-21: "If you could just add an unlock button to the player
-- frames/target frames that would be handy it used to be a thing before blizzards edit mode" / "lock/unlock is just for sticky
-- placement outside of edit mode as a convenience should someone not want to edit the whole ui and just move that element
-- temporarily"; where it lives, 12-23: "Could we just redraw the menu to add that option so we pipe the functions of the menu without
-- taint". So it is a row of ours hung under the game's right-click menu, in its look, as Chat Hush's: nothing of ours goes into the
-- menu (Set Focus and the raid marks are protected in it). The game says which menu opened and on which frame ("Menu.OpenMenuTag",
-- Blizzard_Menu's Menu.lua). The same spot as Edit mode's (setSpot); a fight or Edit mode locks.
---------------------------------------------------------------------------------------------
-- The chat window (2026-12-23, his: "chat window unlock would be the last thing"): its tab's menu has the game's Edit Mode where the
-- other windows' have Unlock Window, so the row is there, in those words. That menu tells nobody whose it is: the tab the mouse is on.
local UNLOCK = { tuplayer = true, tupet = true, tutarget = true, tufocus = true, tuparty = true, tuchat = true }
TU.loose = {}
-- the part a right-clicked frame is, or stands in (a party member in the party)
local function partOf(f)
  for _ = 1, 6 do
    if type(f) ~= "table" or not f.GetParent or f.IsForbidden and f:IsForbidden() then return end
    for key in pairs(UNLOCK) do if f == frameOf(key) then return key end end
    f = f:GetParent()
  end
end
function TU.unlocked(key) local m = TU.loose[key]; return m and m:IsShown() or false end
function TU.lock(key)
  local m = TU.loose[key]
  if not m then return end
  if TU.held and TU.held.m == m then release(m) end   -- (mid-drag: it stays where it was let go)
  m:Hide()
  if GameTooltip:GetOwner() == m then GameTooltip:Hide() end
end
function TU.lockAll() for key in pairs(TU.loose) do TU.lock(key) end end
local function rowWord(key)   -- what the row says now: the game's own words, in its language
  local on = TU.unlocked(key)
  local s = on and _G.LOCK_FRAME or not on and _G.UNLOCK_FRAME
  if key == "tuchat" then s = on and _G.LOCK_WINDOW or not on and _G.UNLOCK_WINDOW or s end
  return type(s) == "string" and s or on and "Lock Frame" or "Unlock Frame"
end
function TU.unlock(key)
  local f = frameOf(key)
  if InCombatLockdown() or E.on or not (UNLOCK[key] and f) then return end
  local m = TU.loose[key]
  if not m then
    m = CreateFrame("Frame", nil, UIParent)
    m:SetFrameStrata("HIGH"); m:SetFrameLevel(60)
    m.key = key
    E.paintBox(m, true, true)   -- the selected box's gold outline, the frame clear inside it
    m:EnableMouse(true)
    m:SetScript("OnMouseDown", function(self, btn) if btn == "LeftButton" then grab(self) end end)
    -- A right-click goes through the outline to the frame under it, so its menu opens as ever, with Lock where Unlock was (his, 2026-12-23:
    -- "I like the right click lock feature but i think lock/unlock is better"). Out of combat only, as all of this. Should the game
    -- refuse it, the click stays here and locks.
    if m.SetPassThroughButtons then pcall(m.SetPassThroughButtons, m, "RightButton") end
    m:SetScript("OnMouseUp", function(self, btn) if btn == "RightButton" then TU.lock(key) else release(self) end end)
    m:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(E.NAMES[key] or "")
      GameTooltip:AddLine(T("Drag it to move it."), 1, 1, 1)
      if self.grip then GameTooltip:AddLine(T("Drag its corner to resize it."), 1, 1, 1) end
      GameTooltip:AddLine(T(key == "tuchat" and "To lock it, right-click its tab: %s." or "To lock it, right-click it: %s."):format(rowWord(key)), 1, 1, 1)
      GameTooltip:Show()
    end)
    m:SetScript("OnLeave", function() GameTooltip:Hide() end)
    if key == "tuchat" then TU.addGrip(m) end
    TU.loose[key] = m
  end
  fitBox(m, f)
  m:Show()
end
function TU.fitLoose(key) if TU.unlocked(key) then fitBox(TU.loose[key], frameOf(key)) end end
-- the row: one line of the game's menu, its background, inset and light (Forever's MenuStyle1Mixin and MenuVariants)
local ROW, TOP, BOTTOM, SIDE = 20, 8, 15, 18
local SHADE = 11   -- the background's shadow under its bottom edge: lapped, so the two frames' edges meet
local function menuRow()
  local r = TU.menuRow
  if r then return r end
  r = CreateFrame("Button", "DevilHUDUnlockRow", UIParent)
  r:SetHeight(TOP + ROW + BOTTOM)
  local bg = r:CreateTexture(nil, "BACKGROUND")
  bg:SetAtlas("common-dropdown-bg")
  bg:SetPoint("TOPLEFT", -10, 3); bg:SetPoint("BOTTOMRIGHT", 10, -3); bg:SetAlpha(0.925)
  r.hl = r:CreateTexture(nil, "ARTWORK")
  r.hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight"); r.hl:SetBlendMode("ADD")
  r.hl:SetPoint("TOPLEFT", SIDE, -TOP); r.hl:SetPoint("BOTTOMRIGHT", -SIDE, BOTTOM); r.hl:Hide()
  r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  r.text:SetPoint("LEFT", r, "TOPLEFT", SIDE, -TOP - ROW / 2)
  r:SetScript("OnEnter", function(self) self.hl:Show() end)
  r:SetScript("OnLeave", function(self) self.hl:Hide() end)
  -- the game shuts a menu on any press outside it unless the frame under the mouse claims the press (Menu.lua:56); without this the
  -- menu, and the row with it, is gone before the click
  r.HandlesGlobalMouseEvent = function(_, btn, event) return event == "GLOBAL_MOUSE_DOWN" and (btn == "LeftButton" or btn == "RightButton") end
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r:SetScript("OnClick", function(self)
    local key = self.key
    self:Hide()
    local man = Menu.GetManager and Menu.GetManager()
    if man and man.CloseMenus then pcall(man.CloseMenus, man) end
    if TU.unlocked(key) then TU.lock(key) else TU.unlock(key) end
  end)
  -- it goes with its menu, and on a press anywhere else (the game may hand the same menu frame to another menu at once)
  r:SetScript("OnUpdate", function(self) if not self.menu:IsShown() or InCombatLockdown() then self:Hide() end end)
  r:SetScript("OnEvent", function(self) if not self:IsMouseOver() and not self.menu:IsMouseOver() then self:Hide() end end)
  r:SetScript("OnShow", function(self) self:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
  r:SetScript("OnHide", function(self) self:UnregisterEvent("GLOBAL_MOUSE_DOWN"); self.hl:Hide() end)
  r:Hide()
  TU.menuRow = r
  return r
end
local function plain(v, other) if secret(v) or type(v) ~= "number" then return other end return v end
-- under whatever another add-on hung there already (Chat Hush's rows on another player's menu): the last of that chain
local function under(menu)
  local kids, last = { UIParent:GetChildren() }, menu
  for _ = 1, 8 do
    local more
    for _, c in ipairs(kids) do
      if c ~= TU.menuRow and c ~= last and not (c.IsForbidden and c:IsForbidden()) and c:IsShown() then
        local ok, p, rel, rp = pcall(c.GetPoint, c, 1)
        if ok and not secret(p) and not secret(rel) and not secret(rp) and rel == last and p == "TOPLEFT" and rp == "BOTTOMLEFT" then more = c; break end
      end
    end
    if not more then break end
    last = more
  end
  return last
end
local function hang(key)
  local man = Menu.GetManager and Menu.GetManager()
  local menu = man and man.GetOpenMenu and man:GetOpenMenu()
  if not (menu and menu:IsShown()) or InCombatLockdown() or E.on then return end
  local r = menuRow()
  r.key, r.menu = key, menu
  r.text:SetText(rowWord(key))
  if TU.unlocked(key) and GameTooltip:GetOwner() == TU.loose[key] then GameTooltip:Hide() end   -- (it would lie over the menu)
  local ui = plain(UIParent:GetEffectiveScale(), 1)
  r:SetScale(plain(menu:GetEffectiveScale(), ui) / ui)
  r:SetWidth(max(plain(menu:GetWidth(), 170), 120))
  r:SetFrameStrata(menu:GetFrameStrata())
  r:SetFrameLevel(plain(menu:GetFrameLevel(), 1) + 5)
  r:ClearAllPoints()
  local last = under(menu)
  if plain(last:GetBottom(), 999) < r:GetHeight() then r:SetPoint("BOTTOMLEFT", menu, "TOPLEFT", 0, -SHADE)   -- no room below
  else r:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, last == menu and SHADE or 0) end
  r:Show()
end
function TU.watchMenus()
  if not (EventRegistry and EventRegistry.RegisterCallback and Menu and Menu.GetManager) then return end
  EventRegistry:RegisterCallback("Menu.OpenMenuTag", function(_, tag, ctx)
    if TU.menuRow then TU.menuRow:Hide() end
    if secret(tag) or type(tag) ~= "string" or InCombatLockdown() or E.on then return end
    local ok, key
    if tag == "MENU_FCF_TAB" then
      local tab = _G.ChatFrame1Tab
      ok, key = type(tab) == "table" and tab.IsMouseOver and tab:IsMouseOver(), "tuchat"
    elseif tag:find("^MENU_UNIT_") and type(ctx) == "table" then ok, key = pcall(partOf, ctx.ownerFrame) end
    -- two frames later: the menu stands (the target's is moved after it opens), and another add-on's rows are up
    if ok and key then C_Timer.After(0, function() C_Timer.After(0, function() hang(key) end) end) end
  end, TU)
end

function TU.edit(on)
  if not TU.built then return end
  if on then TU.lockAll() end   -- (Edit mode has its own boxes)
  TU.grid = on or nil
  TU.editing = on or nil
  TU.hide()
  if on then TU.place() end
  for n = 1, #BARS do TU.visibility(n) end
  for key in pairs(TU.own) do TU.showOwn(key) end   -- (closing too: in play they go by their state drivers again)
  TU.showLeave()
  if on then
    for n = 1, #BARS do local m = TU.boxes["tu" .. n] or newBox("tu" .. n); m:ClearAllPoints(); m:SetPoint("TOPLEFT", TU.bars[n], "TOPLEFT", -3, 3); m:SetPoint("BOTTOMRIGHT", TU.bars[n], "BOTTOMRIGHT", 3, -3) end
    for key in pairs(PARTS) do
      local f = frameOf(key)
      if f then fitBox(TU.boxes[key] or newBox(key), f) end
    end
    TU.fit()
  else
    TU.held = nil
    for _, m in pairs(TU.boxes) do m:Hide(); m:SetScript("OnUpdate", nil) end
    TU.catchUp()
  end
  TU.drawAll()
end

function TU.fit()
  if not E.on then return end
  for key, m in pairs(TU.boxes) do
    if boxed(key) then
      if PARTS[key] then fitBox(m, frameOf(key)) end   -- (a party frame grows with the group)
      local sel = E.sel == key
      E.paintBox(m, sel, sel)
      E.labelBox(m)
      if barOf(key) then m:EnableMouse(not E.cursorSpell) end   -- something on the cursor: it goes to the slot under the box
      m:Show()
    else
      m:Hide()
    end
  end
  for n = 1, #BARS do TU.visibility(n) end
  for key in pairs(TU.own) do TU.showOwn(key) end
end

-- the boxes a dropped piece can line up with (the core's E.others)
function TU.others(out, skip)
  for key, m in pairs(TU.boxes) do
    if key ~= skip and m:IsShown() then out[#out + 1] = m end
  end
end

function TU.hidden(key)
  local n = barOf(key)
  if n then return not barDB(n).shown end
  if PARTS[key] then return partHidden(key) end
  return false
end
-- a game frame with no Hide box of ours (target, focus, party, pet frame, cast bar, pet and totem bars): no Show box either
function TU.noShow(key)
  local d = PARTS[key]
  return d ~= nil and not d.hideKey and not d.hide
end

-- a bar's or part's Show (the settings window, the UI Mode window)
function TU.show(key, v)
  if InCombatLockdown() then hud.say(T("not in combat.")); return end
  local n = barOf(key)
  if n then
    barDB(n).shown = v and true or false
    TU.visibility(n)
    TU.lend()
    TU.place()   -- (the small bars' row, and the stance bar's size)
  elseif PARTS[key] then
    local d, s = PARTS[key], saved()
    if d.hideKey then
      s[d.hideKey] = (not v) or nil
    elseif d.hide then   -- its HIDES box (the XP and reputation bars share one, as do buffs and debuffs)
      s.hide = type(s.hide) == "table" and s.hide or {}
      s.hide[d.hide] = (not v) or nil
    end
    TU.hide()
    TU.place()
  end
  if E.on then E.fit(); E.paintSettings() end
  TU.paintWindow()
end

-- Reset To Default Position (Blizzard's words): a bar back as the game had it at the first switch-on; a game frame back to its
-- default under UI Mode: our home for it (the corner, the stack), else the game's own anchor
function TU.reset(key)
  if InCombatLockdown() then return end
  local n = barOf(key)
  if n then
    local c, g = barDB(n), (saved().game or {})[n] or {}
    if not (hud.setups and hud.setups.reset(n)) then   -- (Centered UI: its place there)
      for _, k in ipairs({ "x", "y", "rows", "icons", "vertical", "size", "pad", "up", "right" }) do c[k] = g[k] end
    end
    c.alpha = nil   -- (the game has none for a bar)
    TU.layout(n)
    TU.lend()
    TU.drawBar(n)
    TU.place()   -- (the stance bar's size goes with it)
  elseif PARTS[key] then
    local d = PARTS[key]
    setSpot(key, nil)
    clearSize(key)   -- its size too: the game's own again (TU.place, sized)
    if not OWN[key] then TU.setOpacity(key, 100) end
    local f = frameOf(key)
    if f then sized(key, f) end   -- before the anchor below: the game's anchor is in its own size's units
    if d.home or d.stack then TU.orig[key] = nil else unplace(key) end
    if OWN[key] then local c = ownDB(key); c.vertical, c.pad, c.alpha = nil, nil, nil; TU.layoutOwn(key) end
    TU.place()
  end
  if E.on then E.fit(); E.paintSettings() end
end

-- A game frame's Size slider. It grows away from its nearest screen edges, so it stays where it stood and on the screen (as
-- the game's own slider keeps a corner): its spot moves to match. A part in our corner or the stack, never placed by hand,
-- stays on its anchor there instead (the bag bar's bottom right, the stack's bottom left).
function TU.setSize(key, v)
  if InCombatLockdown() then hud.say(T("not in combat.")); if E.on then E.paintSettings() end; return end
  local d, f = PARTS[key], frameOf(key)
  if not (d and f) then return end
  v = clamp(round(v / 5) * 5, SIZE_LO, SIZE_HI)
  local was = f:GetScale()
  local l, b, w, h = uiRect(seen(f))
  local s = saved()
  s.size = type(s.size) == "table" and s.size or {}
  s.size[key] = v
  if l and w > 0 and h > 0 and was > 0 and not ((d.home or d.stack) and not spotOf(key)) then
    if not (d.home or d.stack) then remember(key, f) end
    local r = (v / 100) / was
    local nw, nh = w * r, h * r
    local W, H = UIParent:GetWidth(), UIParent:GetHeight()
    local cx = (l + w / 2 < W / 2) and (l + nw / 2) or (l + w - nw / 2)
    local cy = (b + h / 2 < H / 2) and (b + nh / 2) or (b + h - nh / 2)
    if d.top then cx, cy = l + nw / 2, b + h - nh / 2 end   -- it keeps its top left corner
    local at = { floor((cx - W / 2) * 10 + 0.5) / 10, floor((cy - H / 2) * 10 + 0.5) / 10 }
    if d.top then at.left, at.top = l, b + h - H end
    setSpot(key, at)
  end
  TU.place()
  if E.on then E.fit() end
end

-- the settings window's rows for a bar (built once by the core's E.settings, placed by TU.paintSettings)
local function conf()   -- the selected bar's settings, a small bar's too
  local n = barOf(E.sel)
  return n and barDB(n) or ownDB(E.sel)
end
local function setBar(field, v)
  local n = barOf(E.sel)
  if OWN[E.sel] and not InCombatLockdown() then
    ownDB(E.sel)[field] = v
    TU.layoutOwn(E.sel); TU.keysText(); TU.place()
    E.fit()
    return
  end
  if not n or InCombatLockdown() then return end
  barDB(n)[field] = v
  if barDB(n).beside and field == "size" then barDB(n).ownSize = true end
  TU.layout(n)
  if hud.setups then hud.setups.follow() end   -- (Centered UI: around the rows at its new size)
  TU.lend()
  TU.drawBar(n)
  if field == "size" then TU.place() end   -- (the stance bar goes with it)
  E.fit()
end
function TU.settings(d, slideRow, button, check)
  local function drop(label, choices, field)
    local r = CreateFrame("Frame", nil, d)
    r:SetSize(340, 32)
    r.label = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.label:SetPoint("LEFT", 0, 0); r.label:SetWidth(126); r.label:SetJustifyH("LEFT")
    r.label:SetText(label)
    r.dd = CreateFrame("DropdownButton", nil, r, "WowStyle1DropdownTemplate")
    r.dd:SetWidth(170)
    r.dd:SetPoint("LEFT", r, "LEFT", 130, 0)
    r.dd:SetupMenu(function(_, root)
      for _, ch in ipairs(choices) do
        root:CreateRadio(ch[2], function(v)
          local c = conf()
          local cur = c and c[field]
          if cur == nil then cur = choices[1][1] end
          return cur == v
        end, function(v) setBar(field, v) end, ch[1])
      end
    end)
    function r.sync() if r.dd.GenerateMenu then r.dd:GenerateMenu() end end
    return r
  end
  d.tuOrient = drop(W.orient, { { false, W.horizontal }, { true, W.vertical } }, "vertical")
  d.tuRows = slideRow(W.rows, 1, 4, 1, "%d", function(v) setBar("rows", v) end)
  d.tuIcons = slideRow(W.icons, 6, NUM, 1, "%d", function(v) setBar("icons", v) end)
  -- a bar's icons, or a game frame's whole size (2026-12-22, steps of 5 for both as approved)
  d.tuSize = slideRow(W.size, 50, 200, 5, "%d%%", function(v)
    if barOf(E.sel) then setBar("size", v) elseif PARTS[E.sel] then TU.setSize(E.sel, v) end
  end)
  d.tuWide = slideRow("Width", CHAT_W[1], CHAT_W[2], 5, "%d", function(v) TU.setChat(v, nil) end)   -- the chat window's
  d.tuHigh = slideRow("Height", CHAT_H[1], CHAT_H[2], 5, "%d", function(v) TU.setChat(nil, v) end)
  d.tuAlpha = slideRow("Opacity", 10, 100, 5, "%d%%", function(v)
    local n = barOf(E.sel)
    if n then barDB(n).alpha = v < 100 and v or nil; TU.fadeBar(n)
    elseif OWN[E.sel] then ownDB(E.sel).alpha = v < 100 and v or nil; TU.fadeOwn(E.sel)
    elseif PARTS[E.sel] then TU.setOpacity(E.sel, v) end
  end)
  d.tuPad = slideRow(W.pad, 0, 10, 1, "%d", function(v) setBar("pad", v) end)
  d.tuVis = drop(W.visible, { { "always", W.always }, { "combat", W.combat }, { "nocombat", W.nocombat } }, "visible")
  d.tuGrid = check(W.grid, function(v) setBar("grid", v or nil) end)
  d.tuKeyText = check("Key text", function(v) setBar("keyText", v and nil or false) end)
  d.tuNames = check("Macro names", function(v) setBar("names", v and nil or false) end)
  d.tuNote = d:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  d.tuNote:SetWidth(330); d.tuNote:SetJustifyH("LEFT")
  d.tuKeys = button("Keybinds...", function() TU.openKeys() end)
  d.tu = { d.tuOrient, d.tuRows, d.tuIcons, d.tuSize, d.tuWide, d.tuHigh, d.tuAlpha, d.tuPad, d.tuVis, d.tuGrid, d.tuKeyText, d.tuNames, d.tuNote, d.tuKeys }
end
function TU.paintSettings(d, put, putMid)
  local n = barOf(E.sel)
  if not n then   -- a game frame: its Size (the core puts its Show box above, where it has one, and Reset below)
    if PARTS[E.sel] and frameOf(E.sel) then
      local c = ownDB(E.sel)   -- the HUD's own bar: the bars' rows that fit it
      if c then put(d.tuOrient, 34, 24); d.tuOrient.sync() end
      if E.sel == "tuchat" then
        local f = frameOf("tuchat")
        put(d.tuWide, 34, 24); d.tuWide.set(clamp(round(f:GetWidth()), CHAT_W[1], CHAT_W[2]))
        put(d.tuHigh, 34, 24); d.tuHigh.set(clamp(round(f:GetHeight()), CHAT_H[1], CHAT_H[2]))
      else
        put(d.tuSize, 34, 24); d.tuSize.set(clamp(TU.sizeNow(E.sel), SIZE_LO, SIZE_HI))
        d.tuSize.label:SetText(c and T(W.size) or T("Size"))   -- (no icons on an XP bar or a minimap)
        if d.tuSize.enable then d.tuSize.enable(not InCombatLockdown()) end
      end
      put(d.tuAlpha, 34, 24); d.tuAlpha.set(floor((c and opacityOf(c) or partOpacity(E.sel)) * 100 + 0.5))
      if c then
        put(d.tuPad, 34, 24); d.tuPad.set(clamp(c.pad or 2, 0, 10))
        put(d.tuVis, 36, 24); d.tuVis.sync()
        put(d.tuKeyText, 32); d.tuKeyText:SetChecked(c.keyText ~= false)
      end
    end
    return
  end
  local c = barDB(n)
  put(d.tuOrient, 34, 24); d.tuOrient.sync()
  put(d.tuRows, 34, 24); d.tuRows.set(clamp(c.rows or 1, 1, 4))
  put(d.tuIcons, 34, 24); d.tuIcons.set(clamp(c.icons or NUM, 6, NUM))
  put(d.tuSize, 34, 24); d.tuSize.set(clamp(c.size or 100, 50, 200))
  d.tuSize.label:SetText(T(W.size))
  if d.tuSize.enable then d.tuSize.enable(true) end
  put(d.tuAlpha, 34, 24); d.tuAlpha.set(floor(opacityOf(c) * 100 + 0.5))
  put(d.tuPad, 34, 24); d.tuPad.set(clamp(c.pad or 2, 0, 10))
  put(d.tuVis, 36, 24); d.tuVis.sync()
  put(d.tuGrid, 28); d.tuGrid:SetChecked(c.grid and true or false)
  put(d.tuKeyText, 0); d.tuKeyText:SetChecked(c.keyText ~= false)
  put(d.tuNames, 32, 190); d.tuNames:SetChecked(c.names ~= false)
  d.tuNote:SetText(T("Keys: the game's own for this bar, set in %s."):format(("%s > %s > %s"):format(GAMEMENU_OPTIONS or "Options",
    SETTINGS_KEYBINDINGS_LABEL or "Keybindings", BINDING_HEADER_ACTIONBAR or "Action Bar")))
  put(d.tuNote, 34, 26)
  putMid(d.tuKeys, 30)
end
TU.resetLabel = W.reset

---------------------------------------------------------------------------------------------
-- The switch: asks, copies the game's layout on the way in, reloads
---------------------------------------------------------------------------------------------
StaticPopupDialogs["DEVILHUD_TOTAL_UI"] = {
  text = "%s", button1 = ACCEPT or "Accept", button2 = CANCEL or "Cancel",
  OnAccept = function(_, data)
    local s = saved()
    if hud.setups then hud.setups.apply(data and "total" or "hud"); return end   -- the same switch as the setup window's
    if data then TU.copyGame() end
    s.on = data and true or nil
    ReloadUI()
  end,
  OnCancel = function() TU.paintWindow() end,
  OnShow = function(self) self:SetFrameStrata("FULLSCREEN_DIALOG") end,
  OnHide = function(self) self:SetFrameStrata("DIALOG") end,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}
function TU.ask(on)
  if InCombatLockdown() then hud.say(T("not in combat.")); TU.paintWindow(); return end
  if TU.on() == on then
    hud.say(T(on and "UI Mode is already on." or "UI Mode is already off."))
    TU.paintWindow()
    return
  end
  local text = on
    and T("Turn on UI Mode?\n\nThe HUD's own action bars take the place of the game's, on the same slots: your spells, macros, keys and stance pages stay as they are. Place them in Edit mode.\n\nYour UI reloads.")
    or hud.setups and hud.setups.leaving() and hud.setups.leaveText()
    or T("Turn off UI Mode?\n\nThe game's action bars, menu and bags come back as they were.\n\nYour UI reloads.")
  StaticPopup_Show("DEVILHUD_TOTAL_UI", text, nil, on)
end

---------------------------------------------------------------------------------------------
-- The UI Mode window (the menu's UI Mode..., /devilhud uimode): the mock-up's, approved 12-21
---------------------------------------------------------------------------------------------
local function wtext(p, s, x, y, w, font)
  local t = p:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
  t:SetPoint("TOPLEFT", p, "TOPLEFT", x, y)
  if w then t:SetWidth(w) end
  t:SetJustifyH("LEFT")
  LOC.fix(t, s)
  return t
end
local function wcheck(p, label, x, y, onClick, plainLabel)
  local c = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
  c:SetSize(26, 26); c:SetPoint("TOPLEFT", p, "TOPLEFT", x, y)
  c.label = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  c.label:SetPoint("LEFT", c, "RIGHT", 2, 0)
  if plainLabel then c.label:SetText(label) else LOC.fix(c.label, label) end
  c:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
  return c
end

local function buildWindow()
  local w = CreateFrame("Frame", "DevilHUDTotalUIWindow", UIParent, "BasicFrameTemplateWithInset")
  w:SetSize(420, 566)
  w:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
  w:SetFrameStrata("DIALOG")
  w:SetToplevel(true); w:SetMovable(true); w:EnableMouse(true); w:SetClampedToScreen(true)
  w:RegisterForDrag("LeftButton")
  w:SetScript("OnDragStart", function(self) self:StartMoving() end)
  w:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  w:Hide()
  if UISpecialFrames then table.insert(UISpecialFrames, "DevilHUDTotalUIWindow") end
  w.title = w:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  w.title:SetPoint("TOP", w, "TOP", 0, -5)
  LOC.fix(w.title, "UI Mode")
  w.on = wcheck(w, "Use UI Mode", 16, -32, function(v) TU.ask(v) end)
  w.on.label:SetFontObject("GameFontNormalLarge")
  wtext(w, "The HUD's own action bars take the place of the game's, on the same action slots: your spells, macros, keys and stance pages stay as they are. Turn it off and the game's bars come back as they were (your UI reloads).", 20, -62, 380, "GameFontHighlightSmall")
  local y = -124
  wtext(w, "Your bars", 20, y, 360, "GameFontNormal"); y = y - 20
  w.bars = {}
  for n = 1, #BARS do
    local col, row = (n - 1) % 2, floor((n - 1) / 2)
    w.bars[n] = wcheck(w, TU.barName(n), 16 + col * 196, y - row * 26, function(v) TU.show("tu" .. n, v) end, true)
  end
  y = y - 4 * 26 - 2
  w.note = wtext(w, "Ticked at first: the bars the game was showing, where it showed them.", 20, y, 380, "GameFontDisableSmall"); y = y - 24
  w.edit = CreateFrame("Button", nil, w, "UIPanelButtonTemplate")
  w.edit:SetSize(210, 24); w.edit:SetPoint("TOPLEFT", w, "TOPLEFT", 18, y)
  LOC.fix(w.edit, "Place them in Edit mode")
  w.edit:SetScript("OnClick", function() w:Hide(); if not hud.edit.on then hud.edit.start() end end)
  y = y - 40
  wtext(w, "Hide", 20, y, 360, "GameFontNormal"); y = y - 20
  w.micro = wcheck(w, "Micro menu", 16, y, function(v) TU.show("tumicro", not v) end)
  w.bags = wcheck(w, "Bag bar", 212, y, function(v) TU.show("tubags", not v) end); y = y - 26
  w.hides = {}
  for i, e in ipairs(HIDES) do
    w.hides[i] = wcheck(w, e.label, 16 + ((i - 1) % 2) * 196, y - floor((i - 1) / 2) * 26, function(v) TU.setHide(e.key, v) end)
  end
  y = y - ceil(#HIDES / 2) * 26 - 2
  wtext(w, "Your pet's frame goes with the player frame, and the cast bar if it's locked to it. The chat typing box stays, and every window still opens from its key. Hidden parts still show in both Edit modes (the chat in the game's only).", 20, y, 380, "GameFontDisableSmall")
  w.done = CreateFrame("Button", nil, w, "UIPanelButtonTemplate")
  w.done:SetSize(122, 22); w.done:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -18, 14)
  LOC.fix(w.done, "Done")
  w.done:SetScript("OnClick", function() w:Hide() end)
  TU.win = w
  return w
end

local function dim(c, on)
  c:SetEnabled(on)
  c.label:SetFontObject(on and "GameFontHighlight" or "GameFontDisable")
end
function TU.paintWindow()
  local w = TU.win
  if not (w and w:IsShown()) then return end
  local on = TU.on()
  w.on:SetChecked(on)
  for n, c in ipairs(w.bars) do
    -- off: what the first switch-on would tick (the game's bars as they show now), greyed
    local f = _G[BARS[n].blizz]
    c:SetChecked(on and (barDB(n).shown and true or false) or (not on and (n == 1 or (f and f:IsShown())) and true or false))
    dim(c, on)
  end
  local s = saved()
  w.micro:SetChecked(s.hideMicro and true or false); dim(w.micro, on)
  w.bags:SetChecked(s.hideBags and true or false); dim(w.bags, on)
  for i, e in ipairs(HIDES) do w.hides[i]:SetChecked(hideSet()[e.key] and true or false); dim(w.hides[i], on) end
  w.edit:SetEnabled(on)
end
function TU.window()
  if InCombatLockdown() then hud.say(T("not in combat.")); return end
  local w = TU.win or buildWindow()
  if w:IsShown() then w:Hide(); return end
  w:Show()
  TU.paintWindow()
end

function TU.status()
  if not TU.on() then return T("UI Mode: off (/devilhud uimode).") end
  local n = 0
  for i = 1, #BARS do if barDB(i).shown then n = n + 1 end end
  return T("UI Mode: on, %d bars (/devilhud uimode)."):format(n)
end

-- a theme change: the bars' icons wear the new frame (the core calls this with the consumables bag's)
function TU.dress()
  for _, h in pairs(TU.bars) do
    for _, b in ipairs(h.buttons) do dress(b.slot) end
  end
  for _, h in pairs(TU.own) do
    for _, b in ipairs(h.buttons) do dress(b.slot) end
  end
end

---------------------------------------------------------------------------------------------
-- Events and the clock (only while UI Mode is on)
---------------------------------------------------------------------------------------------
local ev = CreateFrame("Frame"); TU.ev = ev
local REDRAW = { "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_UPDATE_STATE", "ACTIONBAR_UPDATE_USABLE", "ACTIONBAR_UPDATE_COOLDOWN",
  "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_USABLE", "SPELL_UPDATE_CHARGES", "UPDATE_BONUS_ACTIONBAR", "ACTIONBAR_PAGE_CHANGED",
  "PLAYER_TARGET_CHANGED", "BAG_UPDATE_DELAYED", "UPDATE_SHAPESHIFT_FORM", "PLAYER_ENTERING_WORLD", "UPDATE_MACROS",
  "PLAYER_EQUIPMENT_CHANGED", "LEARNED_SPELL_IN_TAB",
  -- a queued swing, auto-attack and Auto Shot starting and stopping (Blizzard's button listens to the same)
  "CURRENT_SPELL_CAST_CHANGED", "PLAYER_ENTER_COMBAT", "PLAYER_LEAVE_COMBAT", "START_AUTOREPEAT_SPELL", "STOP_AUTOREPEAT_SPELL",
  -- the stance bar's
  "UPDATE_SHAPESHIFT_FORMS", "UPDATE_SHAPESHIFT_USABLE", "UPDATE_SHAPESHIFT_COOLDOWN" }
-- the pet bar's own, so a pet's fight never redraws the rest (UNIT_AURA and UNIT_FLAGS: the pet's only)
local PETDRAW = { PET_BAR_UPDATE = true, PET_BAR_UPDATE_COOLDOWN = true, PET_BAR_UPDATE_USABLE = true, PET_UI_UPDATE = true, UNIT_PET = true,
  PLAYER_CONTROL_LOST = true, PLAYER_CONTROL_GAINED = true, UNIT_AURA = true, UNIT_FLAGS = true, PET_BAR_SHOWGRID = true, PET_BAR_HIDEGRID = true }
local tick, slow = 0, 0
function TU.watch()
  for _, e in ipairs(REDRAW) do pcall(ev.RegisterEvent, ev, e) end
  for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "UPDATE_BINDINGS", "ACTIONBAR_SHOWGRID", "ACTIONBAR_HIDEGRID",
      "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", "EDIT_MODE_LAYOUTS_UPDATED" }) do
    pcall(ev.RegisterEvent, ev, e)
  end
  pcall(ev.RegisterUnitEvent, ev, "UNIT_POWER_FREQUENT", "player")
  for e in pairs(PETDRAW) do
    if e == "UNIT_AURA" or e == "UNIT_FLAGS" then pcall(ev.RegisterUnitEvent, ev, e, "pet")
    elseif e == "UNIT_PET" then pcall(ev.RegisterUnitEvent, ev, e, "player")
    else pcall(ev.RegisterEvent, ev, e) end
  end
  if TU.totem then pcall(ev.RegisterEvent, ev, "UPDATE_MULTI_CAST_ACTIONBAR") end
  -- a pet in or out: the stack closes up or makes room, out of a fight
  local pb = TU.own.tupetbar
  if pb then
    local moved = function() TU.petSoon = true; if not InCombatLockdown() then TU.placeSoon() end end
    pb:HookScript("OnShow", moved); pb:HookScript("OnHide", moved)
  end
  ev:SetScript("OnUpdate", function(_, el)
    if TU.soon then TU.drawAll() elseif TU.petSoon then TU.drawPet() end
    tick, slow = tick + el, slow + el
    if tick >= 0.2 then
      tick = 0; TU.ranges()
      for name in pairs(TU.late or {}) do if _G[name] then TU.hide(); break end end
    end
    if slow >= 2 then
      slow = 0
      if not InCombatLockdown() then
        local lk = locked()   -- the game's Lock Action Bars switched: the buttons' drag rule follows
        if lk ~= TU.lastLocked then
          TU.lastLocked = lk
          for _, h in pairs(TU.bars) do for _, b in ipairs(h.buttons) do b:SetAttribute("tulocked", lk) end end
        end
        TU.showLeave()
        TU.hide()          -- something put one of the game's bars back: hidden again
        TU.place()    -- the game re-anchored one of the frames we place
      end
    end
  end)
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:RegisterEvent("PLAYER_REGEN_ENABLED")
boot:RegisterEvent("PLAYER_REGEN_DISABLED")
boot:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_LOGIN" then
    TU.start()
  elseif e == "PLAYER_REGEN_DISABLED" then
    TU.lockAll()   -- (fired just before the game locks the frames: one held mid-drag keeps where it is)
    if TU.win and TU.win:IsShown() then TU.win:Hide() end   -- his rule: a window not for combat closes when a fight starts
  elseif e == "PLAYER_REGEN_ENABLED" then
    if TU.startWait then TU.start() end
  end
end)

ev:SetScript("OnEvent", function(_, e, a1)
  if e == "PLAYER_REGEN_ENABLED" then
    TU.catchUp()
    TU.soon = true
  elseif e == "UPDATE_BINDINGS" then
    TU.lend()
  elseif e == "ACTIONBAR_SHOWGRID" then
    TU.cursorGrid = true; TU.soon = true
  elseif e == "ACTIONBAR_HIDEGRID" then
    TU.cursorGrid = nil; TU.soon = true
  elseif e == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" then
    if a1 and not secret(a1) then TU.glowing[a1] = true end; TU.soon = true
  elseif e == "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE" then
    if a1 and not secret(a1) then TU.glowing[a1] = nil end; TU.soon = true
  elseif e == "EDIT_MODE_LAYOUTS_UPDATED" then
    -- a layout applied: the game puts the parts back where it has them, now or a moment later
    if not InCombatLockdown() then TU.hide(); TU.place(); C_Timer.After(0, function() TU.hide(); TU.place() end) end
  elseif e == "UPDATE_MULTI_CAST_ACTIONBAR" then
    C_Timer.After(0, TU.showTotem)   -- (a moment later: the game counts its totems on the same event)
  elseif PETDRAW[e] then
    if e == "PET_BAR_SHOWGRID" then TU.petGrid = true elseif e == "PET_BAR_HIDEGRID" then TU.petGrid = nil end
    TU.petSoon = true
  else
    if e == "UPDATE_SHAPESHIFT_FORMS" or e == "PLAYER_ENTERING_WORLD" then TU.stanceForms() end
    if e == "PLAYER_ENTERING_WORLD" and TU.totem then C_Timer.After(0, TU.showTotem) end
    TU.soon = true
  end
end)
