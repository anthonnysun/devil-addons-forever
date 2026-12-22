-- DevilHUD: vitals for a bug report.
-- (c) 2026 LimJahey1337, all rights reserved (see NOTICE.txt).
--
-- 2.4.0 (2026-10-09 [A]), his ask: a debug command that gives the vitals when a player has a complex error, and
-- one that still runs when the add-on itself is broken. So this file stands apart from DevilHUD.lua: it loads
-- FIRST (the TOC lists it first), owns its own command, and only reads what the main file left behind, every read
-- guarded. If DevilHUD.lua stops partway through loading, /dhuddebug still opens and says so.
--
--   /dhuddebug (or /devilhuddebug, or /devilhud debug while the main file runs)
--
-- It keeps the last few Lua errors that name DevilHUD, in memory only (never saved), by chaining onto the game's
-- error handler and passing every error on unchanged, so BugSack and the default error frame see them as before.
-- A full client freeze stops all add-on code, this one included; nothing inside the game can report that.

local ADDON = ...
local D = {}
DevilHUD_Debug = D
D.errors = {}

-- the last five errors that come from DevilHUD's files
do
  local prev = geterrorhandler and geterrorhandler()
  if prev and seterrorhandler then
    seterrorhandler(function(msg, ...)
      local ok = pcall(function()
        local m = tostring(msg)
        if m:find("DevilHUD", 1, true) then
          table.insert(D.errors, 1, (date and date("%H:%M:%S") or "") .. " " .. m:sub(1, 300))
          D.errors[6] = nil
        end
      end)
      return prev(msg, ...)
    end)
  end
end

local function plainv(v)
  if issecretvalue and issecretvalue(v) then return "secret" end
  return v
end

function D.report()
  local out = {}
  local function add(k, f)
    local ok, v = pcall(f)
    if not ok then v = "error: " .. tostring(v) end
    out[#out + 1] = k .. ": " .. tostring(v)
  end
  local db, hud = DevilHUDDB, DevilHUDFrame
  local facts
  if hud and hud.debugFacts then pcall(function() facts = hud.debugFacts() end) end
  local function onoff(v) return v == false and "off" or "on" end
  add("DevilHUD", function()
    local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    return tostring(meta(ADDON, "Version"))
  end)
  add("main file", function()
    if not hud then return "NOT LOADED (the HUD frame was never made)" end
    if not facts then return "loaded only in part (it stopped before its last section)" end
    return "loaded, " .. tostring(facts.version)
  end)
  add("client", function() local v, b, d, t = GetBuildInfo(); return ("%s (%s, %s) toc %s, %s"):format(v, b, d, t, GetLocale()) end)
  add("player", function()
    local _, class = UnitClass("player"); local _, race = UnitRace("player")
    return ("%s %s, level %s"):format(tostring(race), tostring(class), tostring(UnitLevel("player")))
  end)
  add("form", function() return ("%s, display %s"):format(tostring(plainv(GetShapeshiftFormID())), tostring(hud and hud.modeKey)) end)
  add("state", function()
    return ("combat %s, edit %s, test %s, shown %s, alpha %s"):format(tostring(InCombatLockdown()),
      tostring(hud and hud.edit and hud.edit.on), tostring(hud and hud.testing or false), tostring(db and db.shown),
      tostring(hud and hud:GetAlpha()))
  end)
  add("look", function()
    if not db then return "no saved settings yet" end
    -- 2026-11-26: each row's own spacing (unset: it follows gap)
    return ("theme %s, caster art %s, anim %s, scale %s, gap %s (top %s, bottom %s)"):format(tostring(db.theme),
      tostring(db.casterArt or "auto"), onoff(db.anim), tostring(db.scale), tostring(db.gap), tostring(db.gapTop),
      tostring(db.gapBottom))
  end)
  add("settings", function()
    if not db then return "no saved settings yet" end
    local hidden = {}
    for f, v in pairs(db.formShown or {}) do if v == false then hidden[#hidden + 1] = f end end
    table.sort(hidden)
    return ("always %s, locked %s, resto %s, balance %s, overlay %s, mirrors %s, hidden in %s"):format(
      onoff(db.showAlways), tostring(db.locked), tostring(db.healer), tostring(db.balance),
      onoff(db.overlay), onoff(db.mirrors), #hidden > 0 and table.concat(hidden, " ") or "none")
  end)
  add("mirrors", function()
    local M = hud and hud.mir
    if not M then return "unknown (main file)" end
    return ("%s (scanned %s, built %s, failed %s)"):format(facts and facts.mirrors or "?", tostring(M.scanned or false),
      tostring(M.built or false), tostring(M.failed or "no"))
  end)
  add("detection", function() return facts and facts.detection or "unknown (main file)" end)
  add("screen", function()
    local w, h = GetPhysicalScreenSize()
    return ("%sx%s, UI scale %.3f"):format(tostring(w), tostring(h), UIParent:GetEffectiveScale())
  end)
  add("layout", function()
    if not (facts and hud.share) then return "unavailable (the main file did not finish loading)" end
    local ok, code = pcall(hud.share.export)
    return ok and code or "unavailable (settings not loaded)"
  end)
  add("add-ons", function()
    local n = (C_AddOns and C_AddOns.GetNumAddOns or GetNumAddOns)()
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    local info = (C_AddOns and C_AddOns.GetAddOnInfo) or GetAddOnInfo
    local t = {}
    for i = 1, n do local name = info(i); if name and loaded(i) then t[#t + 1] = name end end
    table.sort(t)
    return #t .. ": " .. table.concat(t, ", ")
  end)
  out[#out + 1] = "errors: " .. (#D.errors == 0 and "none this session" or "")
  for i, e in ipairs(D.errors) do out[#out + 1] = "  " .. i .. ") " .. e end
  return table.concat(out, "\n")
end

-- A copy box of its own (the main file's share box may be the thing that broke).
function D.show()
  local f = D.frame
  if not f then
    f = CreateFrame("Frame", "DevilHUDDebugBox", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(460, 380)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:EnableMouse(true)
    f:SetMovable(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.title:SetPoint("TOP", f, "TOP", 0, -5)
    f.title:SetText("DevilHUD vitals")
    f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.hint:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -32)
    f.hint:SetWidth(428); f.hint:SetJustifyH("LEFT")
    f.hint:SetText("Having a problem? Copy this (Ctrl+C) and paste it with your report.")
    local well = CreateFrame("Frame", nil, f)
    well:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -52)
    well:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 12)
    local bg = well:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(); bg:SetColorTexture(0, 0, 0, 0.85)
    f.box = CreateFrame("EditBox", nil, well)
    f.box:SetMultiLine(true)
    f.box:SetFontObject("ChatFontSmall")
    f.box:SetPoint("TOPLEFT", well, "TOPLEFT", 6, -4)
    f.box:SetPoint("BOTTOMRIGHT", well, "BOTTOMRIGHT", -6, 4)
    f.box:SetAutoFocus(false)
    f.box:SetScript("OnEscapePressed", function() f:Hide() end)
    f.box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    -- read-only: any typing puts the report back
    f.box:SetScript("OnTextChanged", function(self, user) if user then self:SetText(f.text or ""); self:HighlightText() end end)
    if UISpecialFrames then table.insert(UISpecialFrames, "DevilHUDDebugBox") end
    D.frame = f
  end
  local ok, text = pcall(D.report)
  f.text = ok and text or ("the report itself failed: " .. tostring(text))
  f.box:SetText(f.text)
  f:Show()
  f.box:SetFocus()
  f.box:HighlightText()
end

SLASH_DEVILHUDDEBUG1 = "/dhuddebug"
SLASH_DEVILHUDDEBUG2 = "/devilhuddebug"
SlashCmdList.DEVILHUDDEBUG = function() D.show() end
