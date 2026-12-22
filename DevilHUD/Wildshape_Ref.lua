-- DevilHUD: Wildshape art drawn from the game's own textures at runtime (Lua 5.1).
-- Builds an element of a layout (DevilHUD_CatLayout.capL, .capR, .vine, .edge, .glow) as Texture
-- objects under a parent frame: Blizzard's files by number, cropped, turned and scaled with the
-- 8-number SetTexCoord, tinted with SetVertexColor, clipped by our generated masks.
--
--   local set = DevilHUD_WildshapeRef.Build(parent, layout.capL, { x = -66, y = mid - 64,
--                 media = "Interface\\AddOns\\DevilHUD\\media\\wildshape\\", light = layout.light })
--   Ref.Place(set, x, y)            re-anchor (the element rect's top-left, UI units, y down); a placed entry's
--                                   own dy (2.4.6, the health bar's tails) moves it that much lower, its dh
--                                   stretches it that much taller (a bend)
--   set.sharedMask, set.sharedFile  the element's shared mask (if any) and its file
--   set.placed[i].file, .mask        an entry's own file (ours, not Blizzard's numbers) and whether it is a mask,
--                                    for swapping to a variant (2.4.6: the health bar's bent caps)
--   Ref.SetAlpha(set, a)            the whole element (the form-shift fade); the light follows
--   Ref.Flow(set, illumA, c[, K])   the light: c = the cycle (S.t / FLOW_T); K the crest's sharpness (3 if nil)
--   Ref.ShowGroup(set, "eyes", on)  the blink; set.group[name] and set.phase[1..6] are the handles
--   Ref.Show(set, on)               all of it
-- opts: x, y; rects = { capL = { x, y }, capR = { x, y } } for pieces that name a rect (glow);
-- clipW = cut the element at this width (the last trim tile); media = our files' path prefix;
-- light = the layout's light table.
-- Piece fields beyond the cat's (2026-10-12, the moonkin; the cat's layout never sets them, so it builds as before):
--   lightOnly = true  the piece is ONLY its ADD light (no BLEND base): a twin with a mask of its own, lit by Flow
--   lightColor = { r, g, b }  that light's tint instead of light.color (an illum twin or a lightOnly piece)
local Ref = {}
DevilHUD_WildshapeRef = Ref

local cos, exp, pi, min = math.cos, math.exp, math.pi, math.min
local CLAMP = "CLAMPTOBLACKADDITIVE"

local function unsnap(t)
  if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
  if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
end

local function newMask(set, file, tc, def)
  local m = set.parent:CreateMaskTexture()
  m:SetTexture(set.media .. file, CLAMP, CLAMP)
  if tc then m:SetTexCoord(unpack(tc)) end
  set.placed[#set.placed + 1] = { r = m, x = def.x, y = def.y, w = def.w, h = def.h, rect = def.rect, file = file, mask = true }
  set.nMask = set.nMask + 1
  return m
end

local function newTex(set, p, x, w, tc, blend, sub)
  local t = set.parent:CreateTexture(nil, p.layer or "ARTWORK", nil, sub)
  local f = p.file
  t:SetTexture(type(f) == "number" and f or set.media .. f)
  t:SetTexCoord(unpack(tc))
  t:SetBlendMode(blend)
  if p.desat then t:SetDesaturated(true) end
  unsnap(t)
  set.placed[#set.placed + 1] = { r = t, x = x, y = p.y, w = w, h = p.h, rect = p.rect, file = type(f) == "string" and f or nil }
  set.all[#set.all + 1] = t
  return t
end

function Ref.Build(parent, el, opts)
  opts = opts or {}
  local set = { parent = parent, media = opts.media or "", rects = opts.rects, placed = {}, all = {}, base = {},
                group = {}, phase = {}, lit = {}, art = 1, nMask = 0 }
  local light = opts.light or {}
  local lc = light.color or { 1, 1, 1 }
  local shared
  if el.mask then shared = newMask(set, el.mask.file, el.mask.tc, el.mask); set.sharedMask, set.sharedFile = shared, el.mask.file end
  local clipW = opts.clipW
  for _, p in ipairs(el) do
    local x, w, tc = p.x, p.w, p.tc
    if clipW and x + w > clipW then                       -- cut the quad and its texcoords at clipW
      local f = (clipW - x) / w
      w = clipW - x
      tc = { tc[1], tc[2], tc[3], tc[4], tc[1] + (tc[5] - tc[1]) * f, tc[2] + (tc[6] - tc[2]) * f,
             tc[3] + (tc[7] - tc[3]) * f, tc[4] + (tc[8] - tc[4]) * f }
    end
    if w > 0 and p.lightOnly then                           -- only the light: ADD, alpha set by Flow
      local d = newTex(set, p, x, w, tc, "ADD", p.sub or 7)
      local c = p.lightColor or lc
      d:SetVertexColor(c[1], c[2], c[3], 1)
      d:SetAlpha(0)
      local m = p.mask and newMask(set, p.mask.file, p.mask.tc, p)
      if m then d:AddMaskTexture(m) end
      if p.clip and shared then d:AddMaskTexture(shared) end
      d.wsLight, d.wsPhase = p.light or light.base or 0, p.phase or 1
      set.lit[#set.lit + 1] = d
      local ph, g = d.wsPhase, p.group or "light"
      set.phase[ph] = set.phase[ph] or {}
      table.insert(set.phase[ph], d)
      set.group[g] = set.group[g] or {}
      table.insert(set.group[g], d)
    elseif w > 0 then
      local t = newTex(set, p, x, w, tc, p.blend or "BLEND", p.sub or 0)
      local c = p.color or { 1, 1, 1, 1 }
      -- The piece's own alpha rides on SetAlpha, never the vertex colour: in game (2026-10-12, the bear)
      -- pieces given vertex alpha 0 or 0.12 drew at full strength once the fade called SetAlpha, and the
      -- bear's light layers bleached the roots. Vertex colour carries the tint only.
      t:SetVertexColor(c[1], c[2], c[3], 1)
      t.wsA = c[4] or 1
      t:SetAlpha(t.wsA)
      set.base[#set.base + 1] = t
      local m = p.mask and newMask(set, p.mask.file, p.mask.tc, p)   -- laid on the piece's full quad
      if m then t:AddMaskTexture(m) end
      if p.clip and shared then t:AddMaskTexture(shared) end
      local g = p.group or "art"
      set.group[g] = set.group[g] or {}
      table.insert(set.group[g], t)
      if p.illum then                                     -- its light: an ADD duplicate, on top
        local d = newTex(set, p, x, w, tc, "ADD", 7)
        local c2 = p.lightColor or lc
        d:SetVertexColor(c2[1], c2[2], c2[3], 1)
        d:SetAlpha(0)
        if m then d:AddMaskTexture(m) end
        if p.clip and shared then d:AddMaskTexture(shared) end
        d.wsLight, d.wsPhase = p.light or light.base or 0, p.phase or 1
        set.lit[#set.lit + 1] = d
        local ph = d.wsPhase
        set.phase[ph] = set.phase[ph] or {}
        table.insert(set.phase[ph], d)
        table.insert(set.group[g], d)
      end
    end
  end
  Ref.Place(set, opts.x or 0, opts.y or 0)
  return set
end

function Ref.Place(set, x, y)
  set.x, set.y = x, y
  local P = set.parent
  for _, e in ipairs(set.placed) do
    local o = e.rect and set.rects and set.rects[e.rect]
    local ox, oy = o and o[1] or x, o and o[2] or y
    e.r:ClearAllPoints()
    e.r:SetPoint("TOPLEFT", P, "TOPLEFT", ox + e.x, -(oy + e.y + (e.dy or 0)))
    e.r:SetSize(e.w, e.h + (e.dh or 0))
  end
end

function Ref.SetAlpha(set, a)
  set.art = a
  for _, t in ipairs(set.base) do t:SetAlpha(a * t.wsA) end
end

-- The light travelling along the vines: duplicate alpha = art * (light + illumA * crest), the crest
-- the shipped flow layers' peaked curve, phase i lit at c = (i - 1) / 6. K: the curve's sharpness, 3 (the
-- vines' flow) unless given; the moonkin's life runs at 2 (LIFE_K).
function Ref.Flow(set, illumA, c, K)
  K = K or 3
  for _, d in ipairs(set.lit) do
    local k = exp(K * (cos(2 * pi * (c - (d.wsPhase - 1) / 6)) - 1))
    d:SetAlpha(min(1, set.art * (d.wsLight + illumA * k)))
  end
end

function Ref.ShowGroup(set, name, on)
  for _, t in ipairs(set.group[name] or {}) do if on then t:Show() else t:Hide() end end
end

function Ref.Show(set, on)
  for _, t in ipairs(set.all) do if on then t:Show() else t:Hide() end end
end

function Ref.Count(set) return #set.all, set.nMask end

return Ref
