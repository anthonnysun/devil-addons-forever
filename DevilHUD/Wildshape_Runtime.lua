-- DevilHUD: the Wildshape art drawn from the game's own files, form by form (cat 2026-10-12, then bear, resto,
-- balance).
-- (c) 2026 LimJahey1337, all rights reserved (see NOTICE.txt).
--
-- His aim, 2026-10-12: "im not trying to break their rules or rip them off. but i dont really want the
-- visuals to change on the addon", and on fitting the pieces: "definitely need to do some mishmashing to
-- them to make it fit but good looking". So a form with a layout here ships no Blizzard-based pictures:
-- its Wildshape_<Form>Layout.lua says where to draw Blizzard's own textures from the player's client, by
-- file number, cropped, turned and tinted into the shapes the baked art had; Wildshape_Ref.lua builds them.
-- Everything else (masks, bark, smoke, flecks, light, glow) is our own generated art in
-- media\wildshape\<form>\. Each layout comes from a Claude cloud session (CatCloud, BearCloud, RestoCloud,
-- MoonkinCloud), as its build script writes it; Wildshape_Ref.lua is the cat's, with one local change (a piece's
-- own alpha rides on SetAlpha, not vertex alpha: the bear's light layers bleached in game otherwise) and the
-- moonkin's extension (light-only pieces, their own tint, the crest's sharpness).
--   cat   510823 the Clearcasting vine and leaves, 510822 the eyes, 774420 the rakes
--   bear  460831 the green strands in the wisps, 510823's gold leaves (A). His pick in game over our own
--         painted leaves (B), 2026-10-12: "A looks better. it blends in more". B is kept, unshipped, in
--         dev\bear-leaves-B-variant-2026-10-12\ (its layout and its four leaf files)
--   resto 450929 natures_grace (the vine, its curls, the green leaves, desaturated and tinted), 510823's
--         leaves as the autumn ones; the branches, mist, strands, light pools and glow are ours
--   balance 450914 the moon, 450915 the sun, 947347 the Eclipse bar (its lunar and solar light strips, its small
--         moon); the cosmos, stars, orbits, rays, flare loops, threads, the moon's dark-side patch, the life of
--         our own features and the glows are ours. The sun and moon's life is six light-only twins of each body
--         plus six of our own layers per cap, lit by Wildshape_Anim.lua's stepLife (sets.life)
-- Forever drew nothing for masks turned into place by 8-number texcoords (his first looks at the cat), and
-- every piece once its mask lay straight. So each piece has a mask of its own, made in its final shape and
-- laid straight (no texcoords); the bear was built that way from the start.
--
-- DevilHUD.lua's wildshapeArt asks hud.wsRuntime for every form; Wildshape_Anim.lua drives the light, life,
-- blink and fades through hud.wsRefSets. Since 2.4.3 the baked pictures these replaced no longer ship (his
-- principle, 2026-10-12: no Blizzard-based art in the zip), so there is nothing to fall back to: a form whose
-- build the client refuses keeps its trim hidden. Only the race trims (nightelf, tauren, skyborne; our own art)
-- are still files.

local ADDON = ...
local hud = DevilHUDFrame
local Ref = DevilHUD_WildshapeRef
if not (hud and hud.wsArt and Ref) then return end

local WS = "Interface\\AddOns\\" .. (ADDON or "DevilHUD") .. "\\media\\wildshape\\"
local TILE, RUN = 96, 300                                   -- the trim: 96-wide tiles along a 300 run
local ONE_RUN = { balance = true }                         -- its trim is one 300 run as drawn, no tiles (as baked)

-- Each form's layout.
local FORMS = { cat = DevilHUD_CatLayout, bear = DevilHUD_BearLayout, resto = DevilHUD_RestoLayout,
                balance = DevilHUD_BalanceLayout }

local built = {}     -- by form: the sets, or false once a build failed (that trim stays hidden)
local up             -- the sets on screen now

local function each(sets, fn)
  fn(sets.glow); fn(sets.capL); fn(sets.capR); fn(sets.vine)
  for _, e in ipairs(sets.edge) do fn(e) end
end

local function hideAll(sets)   -- also a part-built one
  for _, k in ipairs({ "glow", "capL", "capR", "vine" }) do if sets[k] then Ref.Show(sets[k], false) end end
  for _, e in ipairs(sets.edge) do Ref.Show(e, false) end
end

-- Built the first time the form shows (cat: 138 textures and 94 masks; resto: 138 and 130; bear: 82 and 25; balance: 66
-- and 46), then only re-placed. Filled in as it goes, so a build that fails part way can hide what it made.
local function build(sets, L, media, oneRun)
  local o = { media = media, light = L.light }
  sets.glow = Ref.Build(hud, L.glow, { media = media, light = L.light, rects = { capL = { 0, 0 }, capR = { 0, 0 } } })
  sets.capL = Ref.Build(hud, L.capL, o)
  sets.capR = Ref.Build(hud, L.capR, o)
  sets.vine = Ref.Build(hud.wsArt.vine:GetParent(), L.vine, o)   -- over the bars, as the baked vine
  for i = 1, oneRun and 1 or math.ceil(RUN / TILE) do
    local left = RUN - (i - 1) * TILE
    sets.edge[i] = Ref.Build(hud, L.edge, { media = media, light = L.light,
                                            clipW = not oneRun and left < TILE and left or nil })
  end
  sets.life = sets.capL.group.life ~= nil   -- the moonkin: its lit pieces are the sun and moon's life (stepLife)
end

-- The same rectangles as the baked art had: caps 128 at x -66 and 298, the top vine 300 x 38 at x 30, trim
-- tiles from x 30 at edgeY. Returns true when the form is drawn here, false when its build failed (its trim stays
-- hidden), nil for a form without a layout (the race trims, or no form: whatever was up is hidden).
-- 2.4.6, the health bar: the stack is `drop` taller, so each cap's tail pieces (the ones that run into the bottom
-- trim) are drawn that much lower, and the cap's shared mask swaps to a variant whose cut-outs (off the bars, off the
-- icons) moved down with them (dev\make_tail_masks.py, made for a drop of 14). His plan, 2026-10-17: "resnap the tails
-- to the bottom bars on each form". Pieces are named by their layout x, y (piece, its mask and its light twin share
-- them), each { x, y, dy, dh }: dy its drop, dh its stretch, so a chain bends rather than breaks (his look at the
-- straight drop, 2026-10-18: "on the left though the top of the tail has a gap"). Balance needs none (his look:
-- "balance works for wildshape, no edits needed there").
-- swap: a pattern for our own files on the caps that have a bent _hp variant (dev\make_tail_masks.py). The cat's is
-- only its shared masks; the bear's branches are our own paintings, so every layer of its caps (art, light, mask) is
-- bent, and its Blizzard leaves follow the bend at their centres.
local TAIL_DROP = 14
local TAILS = {
  cat = { swap = "^cat_mask_cap",
          capL = { { 73.271, 50.593, 0, 7 }, { 77.278, 65.82, 7, 7 }, { 73.543, 67.641, 7, 0 },   -- the bend
                   { 78.765, 72.186, 14, 0 }, { 88.086, 80.26, 14, 0 } },                         -- the tail
          capR = { { -9.836, 81.2, 14, 0 }, { 33.032, 81.349, 14, 0 } } },
  bear = { swap = "^bear_%a+_cap",
           capL = { { 53.664, 61.157, 1.1, 0 }, { 69.913, 92.938, 11.1, 0 }, { 81.557, 55.454, 3.5, 0 } },
           capR = { { 46.341, 83.166, 10.4, 0 }, { 50.317, 96.901, 10.3, 0 }, { 41.442, 60.142, 6.2, 0 } } },
  -- resto: only the vine's inner shoot bends (trunk, hook and spiral stay); its Blizzard pieces drop by the bend at
  -- their top and stretch by the difference to their bottom
  resto = { swap = "^resto_%a+_cap",
            capL = { { 63.385, 63.898, 0.2, 4.0 }, { 92.932, 73.794, 11.6, 2.4 }, { 83.573, 75.408, 12.9, 1.0 },
                     { 77.865, 78.329, 6.3, 0 }, { 76.331, 86.282, 1.5, 0 }, { 79.164, 75.848, 9.6, 0.5 },
                     { 77.625, 51.354, 0, 3.5 }, { 76.591, 62.556, 0, 3.0 }, { 70.998, 89.491, 5.5, 0 },
                     { 81.677, 69.449, 5.1, 6.3 } },
            capR = { { 23.354, 73.226, 11.0, 3.0 }, { 30.12, 75.135, 12.4, 1.1 }, { 39.409, 77.624, 6.8, 0 },
                     { 44.82, 81.106, 1.3, 0 }, { 41.103, 53.274, 0, 1.9 }, { 45.642, 62.402, 0, 0.9 },
                     { 36.346, 69.449, 4.0, 4.9 } } },
}
local function setTails(sets, form, drop)
  local tails = TAILS[form]
  drop = (tails and drop == TAIL_DROP) and drop or 0
  if (sets.drop or 0) == drop then return end
  sets.drop = drop
  for _, k in ipairs({ "capL", "capR" }) do
    local list, set = tails and tails[k], sets[k]
    if list then
      for _, e in ipairs(set.placed) do
        e.dy, e.dh = nil, nil
        for _, xy in ipairs(list) do
          if drop > 0 and math.abs(e.x - xy[1]) < 0.001 and math.abs(e.y - xy[2]) < 0.001 then e.dy, e.dh = xy[3], xy[4] end
        end
        if e.file and e.file:find(tails.swap) then
          local path = set.media .. e.file .. (drop > 0 and "_hp" or "")
          if e.mask then e.r:SetTexture(path, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") else e.r:SetTexture(path) end
        end
      end
    end
  end
end

function hud.wsRuntime(form, mid, vineY, edgeY, drop)
  local L = form and FORMS[form]
  local sets = L and built[form]
  if up and up ~= sets then hideAll(up) end
  up, hud.wsRefSets = nil, nil
  if not L then return nil end
  if sets == false then return false end
  if not sets then
    sets = { edge = {}, form = form }
    -- If the client refuses a call, report it once and leave this form's trim hidden for the rest of the
    -- session, rather than break every HUD update in it.
    local ok, err = pcall(build, sets, L, WS .. form .. "\\", ONE_RUN[form])
    if not ok then
      hideAll(sets)
      built[form] = false
      geterrorhandler()(err)
      return false
    end
    built[form] = sets
  end
  setTails(sets, form, drop or 0)
  local y = mid - 64
  sets.glow.rects = { capL = { -66, y }, capR = { 298, y } }
  Ref.Place(sets.glow, 0, 0)
  Ref.Place(sets.capL, -66, y)
  Ref.Place(sets.capR, 298, y)
  Ref.Place(sets.vine, 30, vineY)
  for i, e in ipairs(sets.edge) do Ref.Place(e, 30 + (i - 1) * TILE, edgeY) end
  each(sets, function(s) Ref.Show(s, true) end)
  sets.lightOn = nil   -- shown again: the animation re-applies the light group's on/off (hud.wsRefLight)
  -- the steady part of the vines' light; the animation adds the travelling crest on top
  Ref.Flow(sets.capL, 0, 0); Ref.Flow(sets.capR, 0, 0); Ref.Flow(sets.vine, 0, 0)
  up, hud.wsRefSets = sets, sets
  return true
end

-- The vines' light, from the animation: ia = the crest's strength, c = the flow cycle, lit = illum on.
-- A layout's "light" group (the bear's steady light and its phase images) is a layer of its own, as the
-- baked bear's _illum and _flow were, so it goes with illum; the cat has none (its light is painted-in).
function hud.wsRefLight(ia, c, lit)
  local sets = hud.wsRefSets
  if not sets then return end
  if sets.lightOn ~= lit then
    sets.lightOn = lit
    Ref.ShowGroup(sets.capL, "light", lit); Ref.ShowGroup(sets.capR, "light", lit); Ref.ShowGroup(sets.vine, "light", lit)
    for _, e in ipairs(sets.edge) do Ref.ShowGroup(e, "light", lit) end
  end
  Ref.Flow(sets.capL, ia, c); Ref.Flow(sets.capR, ia, c); Ref.Flow(sets.vine, ia, c)
end
