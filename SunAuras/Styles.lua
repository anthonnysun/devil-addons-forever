-- MageProcs: the alert styles.
-- Modern styles are drawn with the addon's own textures (Media\Textures, white shapes tinted
-- in game). Classic styles show the game's own proc art from the client files, by file ID,
-- and are only offered when this client has the file.
--
-- A style builder receives its frame f (BASE_W x BASE_H, centred on the alert), the proc's
-- info P (icon, name, label) and the style object s to fill:
--   s.SetColor(r, g, b)                       required
--   s.pulse, s.pA, s.pB                       a frame whose alpha breathes (pA + pB * pulse)
--   s.timer or s.SetTime(text)                where the time left goes
--   s.timerY = { withIcon, withoutIcon }      timer height (generic layout)
--   s.Animate(now, rem, p, dur, stacks)       moving parts, every frame while shown
--   s.SetExpiry(exp, dur)                     cooldown swipes
--   s.SetStacks(n, from)                      styles that draw the stack count themselves (from
--                                             what count on: 2, or 1 for a tracker)
--   s.stackX, s.stackY                        otherwise, where the alert writes it
--   s.labelY                                  height of the alert's label under the style
--   s.ownLabel / s.SetLabelShown(on)          styles that write the name themselves
--   s.SetSpread(k)                            styles with two sides: how far apart (1 = as drawn)
-- Icons created with Icon() follow the "show icon" setting and the proc's icon by themselves.
-- Never ask a texture for "TRILINEAR" filtering: on the Forever client it crashes the game.
local _, ns = ...
local L = ns.L

local Styles = {}
ns.Styles = Styles

local TEX = ns.MEDIA .. "Textures\\"
local BASE_W, BASE_H = 240, 200
Styles.BASE_W, Styles.BASE_H = BASE_W, BASE_H

local sin, cos, abs, floor, min, max, pi = math.sin, math.cos, math.abs, math.floor, math.min, math.max, math.pi
local TWO_PI = pi * 2

local FONT = "Fonts\\FRIZQT__.TTF"
local function FontFile()
    if GameFontNormal and GameFontNormal.GetFont then
        local file = GameFontNormal:GetFont()
        if type(file) == "string" then return file end
    end
    return FONT
end
Styles.FontFile = FontFile

-- A color pushed towards white, for highlights
local function Light(r, g, b, k)
    k = k or 0.55
    return r + (1 - r) * k, g + (1 - g) * k, b + (1 - b) * k
end
Styles.Light = Light

----------------------------------------------------------------------
-- Building blocks
----------------------------------------------------------------------
local function Layers(f)
    local base = f:GetFrameLevel()
    local pulse = CreateFrame("Frame", nil, f); pulse:SetAllPoints(f); pulse:SetFrameLevel(base + 1)
    local over = CreateFrame("Frame", nil, f); over:SetAllPoints(f); over:SetFrameLevel(base + 3)
    local top = CreateFrame("Frame", nil, f); top:SetAllPoints(f); top:SetFrameLevel(base + 8)
    return pulse, over, top
end

local function Tex(parent, file, w, h, layer, blend, x, y)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetTexture(file)
    t:SetSize(w, h)
    t:SetPoint("CENTER", parent, "CENTER", x or 0, y or 0)
    if blend then t:SetBlendMode(blend) end
    return t
end

local function Solid(parent, layer, w, h, r, g, b, a)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetColorTexture(r or 1, g or 1, b or 1, a or 1)
    if w then t:SetSize(w, h) end
    return t
end

local function Font(parent, size, x, y, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    fs:SetFont(FontFile(), size, "OUTLINE")
    fs:SetTextColor(1, 1, 1)
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.8)
    fs:SetPoint("CENTER", parent, "CENTER", x or 0, y or 0)
    return fs
end
Styles.Font = Font

-- The spell icon. round: masked to a circle; otherwise a square with a thin dark border.
local function Icon(s, parent, size, x, y, round)
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(s.P.icon)
    icon:SetSize(size, size)
    icon:SetPoint("CENTER", parent, "CENTER", x or 0, y or 0)
    s.iconTex[#s.iconTex + 1] = icon
    s.icons[#s.icons + 1] = icon
    if round then
        local ok = pcall(function()
            local mask = parent:CreateMaskTexture()
            mask:SetTexture(TEX .. "mask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(icon)
            icon:AddMaskTexture(mask)
        end)
        if not ok then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    else
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local border = Solid(parent, "BORDER", size + 4, size + 4, 0, 0, 0, 0.9)
        border:SetPoint("CENTER", parent, "CENTER", x or 0, y or 0)
        s.icons[#s.icons + 1] = border
    end
    return icon
end

local function Cooldown(parent, size)
    local ok, cd = pcall(CreateFrame, "Cooldown", nil, parent, "CooldownFrameTemplate")
    if not ok or not cd then return nil end
    cd:SetSize(size, size)
    cd:SetPoint("CENTER")
    pcall(cd.SetHideCountdownNumbers, cd, true)
    pcall(cd.SetDrawEdge, cd, false)
    pcall(cd.SetDrawBling, cd, false)
    return cd
end

local function Tint(list, r, g, b)
    for i = 1, #list do list[i]:SetVertexColor(r, g, b) end
end

-- Motion the game plays itself (1.13.0). The whole alert the game draws in combat (GameAura.lua,
-- "full") is a copy of the style inside the game's frames, where nothing can be changed from Lua
-- in combat: s.Animate, run every frame, can't move it (reported on 1.12.0: "the diamonds stay
-- frozen"). Animation groups set up and started out of combat keep playing there, run by the
-- game. A style with moving parts has s.Loops(): it puts them at rest and returns its groups,
-- each with how far into its loop it starts (seconds), so parts that follow one another still do
local function Loop(region, looping)
    local ag = region:CreateAnimationGroup()
    ag:SetLooping(looping or "REPEAT")
    return ag
end
-- One turn in secs seconds (dir > 0: anticlockwise, as SetRotation turns), around the point x, y
-- away from the region's centre (its own centre when not given)
local function Spin(region, secs, dir, x, y)
    local ag = Loop(region)
    local r = ag:CreateAnimation("Rotation")
    r:SetDegrees(dir > 0 and 360 or -360)
    r:SetDuration(secs)
    if x then r:SetOrigin("CENTER", x, y) end
    return ag
end
-- From one size to another (BOUNCE: and back; REPEAT: then starts over), its opacity going from
-- fromA to toA along with it when given
local function Swell(region, from, to, secs, looping, fromA, toA)
    local ag = Loop(region, looping or "BOUNCE")
    local sc = ag:CreateAnimation("Scale")
    sc:SetScaleFrom(from, from)
    sc:SetScaleTo(to, to)
    sc:SetDuration(secs)
    if fromA then
        local a = ag:CreateAnimation("Alpha")
        a:SetFromAlpha(fromA)
        a:SetToAlpha(toA)
        a:SetDuration(secs)
    end
    return ag
end
-- Moved by x, y and back
local function Drift(region, x, y, secs)
    local ag = Loop(region, "BOUNCE")
    local t = ag:CreateAnimation("Translation")
    t:SetOffset(x, y)
    t:SetDuration(secs)
    return ag
end
-- From one opacity to another and back
local function Fade(region, from, to, secs)
    local ag = Loop(region, "BOUNCE")
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(from)
    a:SetToAlpha(to)
    a:SetDuration(secs)
    return ag
end
-- Parts placed round the centre (radius r, the first at angle a0, the others evenly after it),
-- turning together around it: one turn in secs seconds. list: the groups made before, if any
local function Circle(f, parts, r, a0, secs, dir, list)
    local n = #parts
    local made = list ~= nil
    list = list or {}
    for i = 1, n do
        local a = a0 + (i - 1) * TWO_PI / n
        local x, y = cos(a) * r, sin(a) * r
        parts[i]:SetPoint("CENTER", f, "CENTER", x, y)
        if not made then list[i] = { Spin(parts[i], secs, dir, -x, -y) } end
    end
    return list
end

-- Two sides, moved apart or together (1.11.0: "adjust the distance between them"): each part
-- keeps its height, its distance from the middle times k. A side made of several parts (gap: the
-- inner edge's distance) moves as one: each part by the same amount, so they keep their spacing
local function Sides(f, s, parts, gap)
    s.sideParts, s.sideGap = parts, gap
    -- The right side's parts: hidden while a proc with charges has one left (Styles.SetSides)
    s.right = {}
    for i = 1, #parts do
        if parts[i][2] > 0 then s.right[#s.right + 1] = parts[i][1] end
    end
    s.SetSpread = function(k)
        k = k or 1
        if k == s.spread then return end
        s.spread = k
        for i = 1, #parts do
            local p = parts[i]
            local x = gap and (p[2] + (p[2] < 0 and -1 or 1) * gap * (k - 1)) or p[2] * k
            p[1]:SetPoint("CENTER", f, "CENTER", x, p[3] or 0)
        end
    end
end
Styles.SideX = function(s, i, k)
    local p = s.sideParts[i]
    if s.sideGap then return p[2] + (p[2] < 0 and -1 or 1) * s.sideGap * (k - 1) end
    return p[2] * k
end

----------------------------------------------------------------------
-- Modern styles
----------------------------------------------------------------------
local B = {}

-- Two energy arcs on the sides of the icon
function B.arcs(f, s)
    local pulse, over, top = Layers(f)
    local l1 = Tex(pulse, TEX .. "arc", 76, 152, "ARTWORK", "ADD", -66, 0)
    local r1 = Tex(pulse, TEX .. "arc", 76, 152, "ARTWORK", "ADD", 66, 0)
    r1:SetTexCoord(1, 0, 0, 1)
    local l2 = Tex(pulse, TEX .. "arc", 90, 176, "BACKGROUND", "ADD", -70, 0)
    local r2 = Tex(pulse, TEX .. "arc", 90, 176, "BACKGROUND", "ADD", 70, 0)
    r2:SetTexCoord(1, 0, 0, 1)
    l2:SetAlpha(0.4); r2:SetAlpha(0.4)
    Sides(f, s, { { l1, -66 }, { r1, 66 }, { l2, -70 }, { r2, 70 } })
    Icon(s, over, 46)
    s.pulse = pulse
    s.timer = Font(top, 20)
    s.timerY = { -42, 0 }
    s.SetColor = function(r, g, b)
        l1:SetVertexColor(r, g, b); r1:SetVertexColor(r, g, b)
        local lr, lg, lb = Light(r, g, b)
        l2:SetVertexColor(lr, lg, lb); r2:SetVertexColor(lr, lg, lb)
    end
end

-- A crescent over the icon
function B.crescent(f, s)
    local pulse, over, top = Layers(f)
    local c1 = Tex(pulse, TEX .. "crescent", 210, 105, "ARTWORK", "ADD", 0, 40)
    local c2 = Tex(pulse, TEX .. "crescent", 230, 115, "BACKGROUND", "ADD", 0, 45)
    c2:SetAlpha(0.35)
    Icon(s, over, 44, 0, 0)
    s.pulse = pulse
    s.timer = Font(top, 20)
    s.timerY = { -38, 0 }
    s.labelY = -66
    s.SetColor = function(r, g, b) c1:SetVertexColor(r, g, b); c2:SetVertexColor(Light(r, g, b)) end
end

-- A ring around a round icon; the ring empties as the time runs out
function B.ring(f, s)
    local pulse, over, top = Layers(f)
    local glow = Tex(pulse, TEX .. "glow", 176, 176, "BACKGROUND", "ADD")
    glow:SetAlpha(0.7)
    local cd = Cooldown(f, 118)
    if cd then
        cd:SetFrameLevel(f:GetFrameLevel() + 5)
        if not (cd.SetSwipeTexture and pcall(cd.SetSwipeTexture, cd, TEX .. "ring")) then cd:Hide(); cd = nil end
    end
    local ring = Tex(cd and over or pulse, TEX .. "ring", 118, 118, "OVERLAY", "ADD")
    if cd then ring:SetAlpha(0.3) end
    Icon(s, over, 64, 0, 0, true)
    s.pulse = pulse
    s.timer = Font(top, 24)
    s.timerY = { 0, 0 }
    s.labelY = -76
    s.SetColor = function(r, g, b)
        glow:SetVertexColor(r, g, b); ring:SetVertexColor(r, g, b)
        if cd then pcall(cd.SetSwipeColor, cd, Light(r, g, b, 0.3)) end
    end
    if cd then
        s.SetExpiry = function(exp, dur)
            if exp and dur and dur > 0 then cd:Show(); cd:SetCooldown(exp - dur, dur) else cd:Hide() end
        end
    end
end

-- Waves leaving the icon
function B.shockwave(f, s)
    local pulse, over, top = Layers(f)
    local glow = Tex(pulse, TEX .. "glow", 130, 130, "BACKGROUND", "ADD")
    glow:SetAlpha(0.6)
    local waves = {}
    for i = 1, 3 do waves[i] = Tex(over, TEX .. "wave", 60, 60, "BORDER", "ADD") end
    Icon(s, over, 50, 0, 0, true)
    s.pulse = pulse
    s.timer = Font(top, 20)
    s.timerY = { -46, 0 }
    s.SetColor = function(r, g, b) glow:SetVertexColor(r, g, b); Tint(waves, Light(r, g, b, 0.2)) end
    s.Animate = function(now, rem)
        local speed = (rem and rem < 3) and 1.4 or 0.7
        for i = 1, 3 do
            local ph = (now * speed + (i - 1) / 3) % 1
            local size = 50 + 160 * ph
            waves[i]:SetSize(size, size)
            waves[i]:SetAlpha((1 - ph) ^ 1.6)
        end
    end
    local loops
    s.Loops = function()
        for i = 1, 3 do waves[i]:SetSize(50, 50) end
        if not loops then
            loops = {}
            local secs = 1 / 0.7
            for i = 1, 3 do loops[i] = { Swell(waves[i], 1, 210 / 50, secs, "REPEAT", 1, 0), (i - 1) / 3 * secs } end
        end
        return loops
    end
end

-- A turning arcane sigil
function B.sigil(f, s)
    local pulse, over, top = Layers(f)
    local glow = Tex(pulse, TEX .. "glow", 210, 210, "BACKGROUND", "ADD")
    glow:SetAlpha(0.4)
    local outer = Tex(pulse, TEX .. "sigil", 176, 176, "ARTWORK", "ADD")
    local inner = Tex(pulse, TEX .. "sigil", 104, 104, "ARTWORK", "ADD")
    inner:SetAlpha(0.45)
    Icon(s, over, 44, 0, 0, true)
    s.pulse = pulse
    s.timer = Font(top, 20)
    s.timerY = { -54, 0 }
    s.labelY = -96
    s.SetColor = function(r, g, b)
        glow:SetVertexColor(r, g, b); outer:SetVertexColor(r, g, b); inner:SetVertexColor(Light(r, g, b))
    end
    s.Animate = function(now)
        outer:SetRotation(now * 0.35 % TWO_PI)
        inner:SetRotation(-now * 0.6 % TWO_PI)
    end
    local loops
    s.Loops = function()
        outer:SetRotation(0); inner:SetRotation(0)
        loops = loops or { { Spin(outer, TWO_PI / 0.35, 1) }, { Spin(inner, TWO_PI / 0.6, -1) } }
        return loops
    end
end

-- Corner brackets breathing around the icon
function B.brackets(f, s)
    local pulse, over, top = Layers(f)
    local glow = Tex(pulse, TEX .. "glow", 140, 140, "BACKGROUND", "ADD")
    glow:SetAlpha(0.55)
    Icon(s, over, 48)
    local corners = {}
    local coords = { { 0, 1, 0, 1 }, { 1, 0, 0, 1 }, { 0, 1, 1, 0 }, { 1, 0, 1, 0 } }
    local signs = { { -1, 1 }, { 1, 1 }, { -1, -1 }, { 1, -1 } }
    for i = 1, 4 do
        local c = Tex(pulse, TEX .. "corner", 34, 34, "OVERLAY", "ADD")
        c:SetTexCoord(coords[i][1], coords[i][2], coords[i][3], coords[i][4])
        corners[i] = c
    end
    s.pulse = pulse
    s.timer = Font(top, 18)
    s.timerY = { -52, 0 }
    local lastD
    s.SetColor = function(r, g, b) glow:SetVertexColor(r, g, b); Tint(corners, Light(r, g, b, 0.4)) end
    s.Animate = function(_, _, p)
        local d = floor((28 + 7 * p) * 2 + 0.5) / 2
        if d == lastD then return end
        lastD = d
        for i = 1, 4 do corners[i]:SetPoint("CENTER", f, "CENTER", signs[i][1] * d, signs[i][2] * d) end
    end
    -- In and out with the breathing (Styles.Pulse: 0.6 to 1)
    local loops
    s.Loops = function()
        lastD = nil
        for i = 1, 4 do corners[i]:SetPoint("CENTER", f, "CENTER", signs[i][1] * 35, signs[i][2] * 35) end
        if not loops then
            loops = {}
            for i = 1, 4 do loops[i] = { Drift(corners[i], -signs[i][1] * 2.8, -signs[i][2] * 2.8, 0.9) } end
        end
        return loops
    end
end

-- The icon in a soft glow
function B.iconGlow(f, s)
    local pulse, over, top = Layers(f)
    local glow = Tex(pulse, TEX .. "glow", 160, 160, "BACKGROUND", "ADD")
    local frame = Tex(over, TEX .. "frame", 96, 96, "OVERLAY", "ADD")
    Icon(s, over, 60)
    s.pulse = pulse
    s.timer = Font(top, 22)
    s.timerY = { -56, 0 }
    s.labelY = -84
    s.SetColor = function(r, g, b) glow:SetVertexColor(r, g, b); frame:SetVertexColor(Light(r, g, b, 0.3)) end
end

-- A border that swells and fades around the icon
function B.pulseBorder(f, s)
    local pulse, over, top = Layers(f)
    local still = Tex(over, TEX .. "frame", 92, 92, "OVERLAY", "ADD")
    still:SetAlpha(0.45)
    local live = Tex(pulse, TEX .. "frame", 92, 92, "OVERLAY", "ADD")
    Icon(s, over, 60)
    s.pulse = pulse
    s.timer = Font(top, 22)
    s.timerY = { -58, 0 }
    s.labelY = -86
    local lastSize
    s.SetColor = function(r, g, b) still:SetVertexColor(r, g, b); live:SetVertexColor(Light(r, g, b, 0.3)) end
    s.Animate = function(now, rem)
        local speed = (rem and rem < 3) and 5 or 2.5
        local size = floor(92 + 20 * ((now * speed) % 1))
        if size ~= lastSize then
            lastSize = size
            live:SetSize(size, size)
            live:SetAlpha(1 - (size - 92) / 22)
        end
    end
    local loops
    s.Loops = function()
        lastSize = nil
        live:SetSize(92, 92)
        loops = loops or { { Swell(live, 1, 112 / 92, 0.4, "REPEAT", 1, 0.1) } }
        return loops
    end
end

-- A bar that empties with the time left
function B.bar(f, s)
    local _, over = Layers(f)
    local box = CreateFrame("Frame", nil, over)
    box:SetSize(236, 30)
    box:SetPoint("CENTER", f, "CENTER", 0, 0)
    local bg = Solid(box, "BACKGROUND", nil, nil, 0, 0, 0, 0.72)
    bg:SetAllPoints(box)
    local edges = {}
    for i = 1, 4 do edges[i] = Solid(box, "BORDER", nil, nil, 1, 1, 1, 0.9) end
    edges[1]:SetPoint("TOPLEFT"); edges[1]:SetPoint("TOPRIGHT"); edges[1]:SetHeight(1)
    edges[2]:SetPoint("BOTTOMLEFT"); edges[2]:SetPoint("BOTTOMRIGHT"); edges[2]:SetHeight(1)
    edges[3]:SetPoint("TOPLEFT"); edges[3]:SetPoint("BOTTOMLEFT"); edges[3]:SetWidth(1)
    edges[4]:SetPoint("TOPRIGHT"); edges[4]:SetPoint("BOTTOMRIGHT"); edges[4]:SetWidth(1)
    local icon = box:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(s.P.icon); icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetSize(24, 24); icon:SetPoint("LEFT", box, "LEFT", 3, 0)
    s.iconTex[#s.iconTex + 1] = icon
    s.icons[#s.icons + 1] = icon
    local bar = CreateFrame("StatusBar", nil, box)
    bar:SetHeight(24)
    bar:SetStatusBarTexture(TEX .. "bar")
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(1)
    local trough = Solid(bar, "BACKGROUND", nil, nil, 1, 1, 1, 0.25)
    trough:SetAllPoints(bar)
    local spark = bar:CreateTexture(nil, "OVERLAY")
    spark:SetTexture(TEX .. "spark"); spark:SetBlendMode("ADD"); spark:SetSize(16, 34); spark:SetAlpha(0.85)
    local fill = bar:GetStatusBarTexture()
    if fill then spark:SetPoint("CENTER", fill, "RIGHT", 0, 0) else spark:SetPoint("CENTER", bar, "RIGHT", 0, 0) end
    spark:Hide()
    local name = bar:CreateFontString(nil, "OVERLAY")
    name:SetFont(FontFile(), 12, "OUTLINE"); name:SetPoint("LEFT", bar, "LEFT", 6, 0)
    local timer = bar:CreateFontString(nil, "OVERLAY")
    timer:SetFont(FontFile(), 12, "OUTLINE"); timer:SetPoint("RIGHT", bar, "RIGHT", -6, 0)
    local stacks = ""
    local function writeName() name:SetText(s.P.name .. stacks) end
    s.timer = timer
    s.labelY = -34
    s.ownLabel = true
    s.SetLabelShown = function(on) name:SetShown(on) end
    s.Refresh = writeName
    s.SetStacks = function(n, from)
        stacks = (n and n >= (from or 2)) and (" x" .. n) or ""
        writeName()
    end
    s.Layout = function(showIcon)
        bar:ClearAllPoints()
        bar:SetPoint("RIGHT", box, "RIGHT", -3, 0)
        if showIcon then bar:SetPoint("LEFT", icon, "RIGHT", 3, 0) else bar:SetPoint("LEFT", box, "LEFT", 3, 0) end
    end
    local lastV, sparkOn
    s.SetColor = function(r, g, b)
        bar:SetStatusBarColor(r, g, b)
        trough:SetVertexColor(r * 0.3, g * 0.3, b * 0.3)
        Tint(edges, Light(r, g, b, 0.2))
        spark:SetVertexColor(Light(r, g, b))
    end
    s.Animate = function(_, rem, _, dur)
        local v = (rem and dur and dur > 0) and min(1, rem / dur) or 1
        if v ~= lastV then
            lastV = v
            bar:SetValue(v)
            local on = v > 0 and v < 1
            if on ~= sparkOn then sparkOn = on; spark:SetShown(on) end
        end
    end
    writeName()
end

-- The proc's name in large letters
function B.bigText(f, s)
    local pulse, over = Layers(f)
    local glow = Tex(pulse, TEX .. "beam", 330, 90, "BACKGROUND", "ADD", 0, 6)
    glow:SetAlpha(0.6)
    local title = Font(over, 30, 0, 12)
    local sub = Font(over, 14, 0, -16)
    local icon = over:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(s.P.icon); icon:SetTexCoord(0.08, 0.92, 0.08, 0.92); icon:SetSize(30, 30)
    icon:SetPoint("RIGHT", title, "LEFT", -8, 0)
    s.iconTex[#s.iconTex + 1] = icon
    s.icons[#s.icons + 1] = icon
    local time, stacks, labelOn = "", "", true
    local function writeSub()
        local line = labelOn and s.P.label or ""
        if stacks ~= "" then line = (line ~= "" and line .. "  " or "") .. stacks end
        if time ~= "" then line = (line ~= "" and line .. "  -  " or "") .. time end
        sub:SetText(line)
    end
    s.pulse = pulse
    s.pA, s.pB = 0.2, 0.8
    s.ownLabel = true
    s.labelY = -40
    s.Refresh = function() title:SetText(s.P.name:upper()); writeSub() end
    s.SetLabelShown = function(on) labelOn = on; writeSub() end
    s.SetTime = function(t) if t ~= time then time = t; writeSub() end end
    s.SetStacks = function(n, from)
        local v = (n and n >= (from or 2)) and ("x" .. n) or ""
        if v ~= stacks then stacks = v; writeSub() end
    end
    s.SetColor = function(r, g, b)
        glow:SetVertexColor(r, g, b)
        title:SetTextColor(Light(r, g, b, 0.45))
    end
    s.Refresh()
end

-- Sparks circling the icon
function B.orbit(f, s)
    local pulse, over, top = Layers(f)
    local glow = Tex(pulse, TEX .. "glow", 140, 140, "BACKGROUND", "ADD")
    glow:SetAlpha(0.55)
    local ring = Tex(pulse, TEX .. "ring", 116, 116, "BORDER", "ADD")
    ring:SetAlpha(0.35)
    local sparks = {}
    for i = 1, 3 do sparks[i] = Tex(over, TEX .. "spark", 36, 36, "OVERLAY", "ADD") end
    Icon(s, over, 52, 0, 0, true)
    s.pulse = pulse
    s.timer = Font(top, 20)
    s.timerY = { -72, 0 }
    s.labelY = -94
    s.SetColor = function(r, g, b)
        glow:SetVertexColor(r, g, b); ring:SetVertexColor(r, g, b); Tint(sparks, Light(r, g, b, 0.5))
    end
    s.Animate = function(now, rem)
        local speed = (rem and rem < 3) and 3.6 or 1.8
        for i = 1, 3 do
            local a = now * speed + (i - 1) * TWO_PI / 3
            sparks[i]:SetPoint("CENTER", f, "CENTER", cos(a) * 57, sin(a) * 57)
        end
    end
    local loops
    s.Loops = function()
        loops = Circle(f, sparks, 57, 0, TWO_PI / 1.8, 1, loops)
        return loops
    end
end

-- A slowly turning ring of runes
function B.runes(f, s)
    local pulse, over, top = Layers(f)
    local glow = Tex(pulse, TEX .. "glow", 200, 200, "BACKGROUND", "ADD")
    glow:SetAlpha(0.35)
    local runes = Tex(pulse, TEX .. "runes", 176, 176, "ARTWORK", "ADD")
    local ring = Tex(over, TEX .. "ring", 118, 118, "BORDER", "ADD")
    ring:SetAlpha(0.6)
    Icon(s, over, 56, 0, 0, true)
    s.pulse = pulse
    s.timer = Font(top, 22)
    s.timerY = { 0, 0 }
    s.labelY = -96
    s.SetColor = function(r, g, b)
        glow:SetVertexColor(r, g, b); runes:SetVertexColor(r, g, b); ring:SetVertexColor(Light(r, g, b, 0.3))
    end
    s.Animate = function(now) runes:SetRotation(-now * 0.25 % TWO_PI) end
    local loops
    s.Loops = function()
        runes:SetRotation(0)
        loops = loops or { { Spin(runes, TWO_PI / 0.25, -1) } }
        return loops
    end
end

-- Flames licking out around the icon
function B.flames(f, s)
    local pulse, over, top = Layers(f)
    local glow = Tex(pulse, TEX .. "glow", 170, 170, "BACKGROUND", "ADD")
    glow:SetAlpha(0.6)
    local flames = {}
    for i = 1, 8 do
        local t = Tex(pulse, TEX .. "flame", 150, 150, "ARTWORK", "ADD")
        t:SetRotation((i - 1) * pi / 4)
        flames[i] = t
    end
    Icon(s, over, 50)
    s.pulse = pulse
    s.timer = Font(top, 20)
    s.timerY = { -86, 0 }
    s.labelY = -110
    s.SetColor = function(r, g, b)
        glow:SetVertexColor(r, g, b)
        for i = 1, 8 do
            if i % 2 == 0 then flames[i]:SetVertexColor(Light(r, g, b, 0.35)) else flames[i]:SetVertexColor(r, g, b) end
        end
    end
    s.Animate = function(now, rem)
        local speed = (rem and rem < 3) and 14 or 7
        for i = 1, 8 do
            local k = 0.5 + 0.5 * sin(now * speed + i * 1.7)
            flames[i]:SetAlpha(0.55 + 0.45 * k)
            local size = 138 + 24 * k
            flames[i]:SetSize(size, size)
        end
    end
    local loops
    s.Loops = function()
        for i = 1, 8 do flames[i]:SetSize(150, 150) end
        if not loops then
            loops = {}
            local secs = pi / 7
            for i = 1, 8 do loops[i] = { Swell(flames[i], 138 / 150, 162 / 150, secs, "BOUNCE", 0.55, 1), (i * 1.7 / 7) % (2 * secs) } end
        end
        return loops
    end
end

-- A snowflake turning behind a crystal frame
function B.frost(f, s)
    local pulse, over, top = Layers(f)
    local glow = Tex(pulse, TEX .. "glow", 160, 160, "BACKGROUND", "ADD")
    glow:SetAlpha(0.4)
    local flake = Tex(pulse, TEX .. "snowflake", 180, 180, "ARTWORK", "ADD")
    flake:SetAlpha(0.6)
    local hex = Tex(over, TEX .. "hexframe", 98, 98, "OVERLAY", "ADD")
    Icon(s, over, 50)
    s.pulse = pulse
    s.timer = Font(top, 20)
    s.timerY = { -68, 0 }
    s.labelY = -98
    s.SetColor = function(r, g, b)
        glow:SetVertexColor(r, g, b); flake:SetVertexColor(r, g, b); hex:SetVertexColor(Light(r, g, b, 0.5))
    end
    s.Animate = function(now) flake:SetRotation(now * 0.15 % TWO_PI) end
    local loops
    s.Loops = function()
        flake:SetRotation(0)
        loops = loops or { { Spin(flake, TWO_PI / 0.15, 1) } }
        return loops
    end
end

-- Rays of light turning around the icon
function B.starburst(f, s)
    local pulse, over, top = Layers(f)
    local glow = Tex(pulse, TEX .. "glow", 150, 150, "BACKGROUND", "ADD")
    local big = Tex(pulse, TEX .. "spark", 220, 220, "ARTWORK", "ADD")
    local small = Tex(pulse, TEX .. "spark", 150, 150, "ARTWORK", "ADD")
    small:SetAlpha(0.7)
    Icon(s, over, 46, 0, 0, true)
    s.pulse = pulse
    s.timer = Font(top, 20)
    s.timerY = { -62, 0 }
    s.labelY = -90
    s.SetColor = function(r, g, b)
        glow:SetVertexColor(r, g, b); big:SetVertexColor(r, g, b); small:SetVertexColor(Light(r, g, b))
    end
    s.Animate = function(now)
        big:SetRotation(now * 0.3 % TWO_PI)
        small:SetRotation((pi / 4 - now * 0.5) % TWO_PI)
    end
    local loops
    s.Loops = function()
        big:SetRotation(0); small:SetRotation(pi / 4)
        loops = loops or { { Spin(big, TWO_PI / 0.3, 1) }, { Spin(small, TWO_PI / 0.5, -1) } }
        return loops
    end
end

-- A floating halo above the icon
function B.halo(f, s)
    local pulse, over, top = Layers(f)
    local haloGlow = Tex(pulse, TEX .. "glow", 210, 74, "BACKGROUND", "ADD", 0, 52)
    local halo = Tex(pulse, TEX .. "ring", 170, 52, "ARTWORK", "ADD", 0, 52)
    Icon(s, over, 48, 0, -8)
    s.pulse = pulse
    s.timer = Font(top, 20)
    s.timerY = { -50, -8 }
    s.SetColor = function(r, g, b) haloGlow:SetVertexColor(r, g, b); halo:SetVertexColor(Light(r, g, b, 0.3)) end
    local lastY
    s.Animate = function(now)
        local y = floor((52 + 4 * sin(now * 2.2)) * 2 + 0.5) / 2
        if y ~= lastY then
            lastY = y
            halo:SetPoint("CENTER", f, "CENTER", 0, y)
            haloGlow:SetPoint("CENTER", f, "CENTER", 0, y)
        end
    end
    local loops
    s.Loops = function()
        lastY = nil
        halo:SetPoint("CENTER", f, "CENTER", 0, 48)
        haloGlow:SetPoint("CENTER", f, "CENTER", 0, 48)
        loops = loops or { { Drift(halo, 0, 8, pi / 2.2) }, { Drift(haloGlow, 0, 8, pi / 2.2) } }
        return loops
    end
end

-- Two bars on the sides that drain with the time left
function B.sidebars(f, s)
    local pulse, over, top = Layers(f)
    local H = 150
    local troughs, caps, parts = {}, {}, {}
    for i, x in ipairs({ -74, 74 }) do
        local tr = Solid(over, "BACKGROUND", 8, H, 0, 0, 0, 0.55)
        tr:SetPoint("CENTER", f, "CENTER", x, 0)
        troughs[i] = tr
        parts[i] = { tr, x }
    end

    -- Left bar: real vertical StatusBar (can be driven natively by Blizzard SetDurationBar in combat!)
    local sbL = CreateFrame("StatusBar", nil, over)
    sbL:SetSize(6, H - 2)
    sbL:SetPoint("BOTTOM", troughs[1], "BOTTOM", 0, 1)
    sbL:SetOrientation("VERTICAL")
    sbL:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
    sbL:SetMinMaxValues(0, 1)
    sbL:SetValue(1)
    local flL = sbL:GetStatusBarTexture()

    -- Right bar: texture whose TOP anchors directly to flL's TOP, so BOTH bars drain in C++ lockstep even in combat!
    local flR = Solid(over, "ARTWORK", 6, H - 2, 1, 1, 1, 1)
    flR:SetPoint("BOTTOMLEFT", troughs[2], "BOTTOMLEFT", 1, 1)
    flR:SetPoint("BOTTOMRIGHT", troughs[2], "BOTTOMRIGHT", -1, 1)
    flR:SetPoint("TOP", flL, "TOP", 0, 0)

    caps[1] = Tex(pulse, TEX .. "glow", 34, 34, "OVERLAY", "ADD")
    caps[1]:SetPoint("CENTER", flL, "TOP", 0, 0)
    caps[2] = Tex(pulse, TEX .. "glow", 34, 34, "OVERLAY", "ADD")
    caps[2]:SetPoint("CENTER", flR, "TOP", 0, 0)

    Sides(f, s, parts)
    s.right[#s.right + 1] = flR
    s.right[#s.right + 1] = caps[2]
    s.sideBars = { sbL }
    local glow = Tex(pulse, TEX .. "glow", 130, 130, "BACKGROUND", "ADD")
    glow:SetAlpha(0.5)
    s.icons[#s.icons + 1] = glow
    Icon(s, over, 50)
    s.pulse = pulse
    s.timer = Font(top, 20)
    s.timerY = { -46, 0 }
    s.labelY = -92
    local lastV
    s.SetColor = function(r, g, b)
        sbL:SetStatusBarColor(r, g, b, 1)
        flR:SetVertexColor(r, g, b, 1)
        Tint(caps, Light(r, g, b))
        glow:SetVertexColor(r, g, b)
    end
    s.Animate = function(_, rem, _, dur)
        if s.gameDrivenBar then return end
        local v = (rem and dur and dur > 0) and max(0, min(1, rem / dur)) or 1
        if lastV == nil or abs(v - lastV) > 0.002 then
            lastV = v
            sbL:SetValue(v)
        end
    end
end

-- Chevrons marching in towards the icon
function B.chevrons(f, s)
    local pulse, over, top = Layers(f)
    local chev, parts = {}, {}
    for i = 1, 3 do
        local l = Tex(over, TEX .. "chevron", 30, 30, "ARTWORK", "ADD", -110 + i * 20, 0)
        local r = Tex(over, TEX .. "chevron", 30, 30, "ARTWORK", "ADD", 110 - i * 20, 0)
        r:SetTexCoord(1, 0, 0, 1)
        chev[i], chev[i + 3] = l, r
        parts[#parts + 1] = { l, -110 + i * 20 }
        parts[#parts + 1] = { r, 110 - i * 20 }
    end
    Sides(f, s, parts, 50)
    local glow = Tex(pulse, TEX .. "glow", 130, 130, "BACKGROUND", "ADD")
    glow:SetAlpha(0.55)
    s.icons[#s.icons + 1] = glow          -- goes with the icon, as Side bars' (1.14.0)
    Icon(s, over, 48)
    s.pulse = pulse
    s.timer = Font(top, 20)
    s.timerY = { -44, 0 }
    s.SetColor = function(r, g, b) Tint(chev, Light(r, g, b, 0.25)); glow:SetVertexColor(r, g, b) end
    s.Animate = function(now, rem)
        local speed = (rem and rem < 3) and 10 or 5
        for i = 1, 3 do
            local a = 0.2 + 0.8 * max(0, sin(now * speed - i * 0.9))
            chev[i]:SetAlpha(a); chev[i + 3]:SetAlpha(a)
        end
    end
    -- Lit one after the other, from the outside in
    local loops
    s.Loops = function()
        if not loops then
            loops = {}
            local secs = pi / 5
            for i = 1, 3 do
                local at = (2 * secs - i * 0.9 / 5) % (2 * secs)
                loops[#loops + 1] = { Fade(chev[i], 0.2, 1, secs), at }
                loops[#loops + 1] = { Fade(chev[i + 3], 0.2, 1, secs), at }
            end
        end
        return loops
    end
end

-- A diamond frame
function B.diamond(f, s)
    local pulse, over, top = Layers(f)
    local glow = Tex(pulse, TEX .. "glow", 160, 160, "BACKGROUND", "ADD")
    glow:SetAlpha(0.5)
    local outer = Tex(pulse, TEX .. "diamond", 150, 150, "BORDER", "ADD")
    local inner = Tex(over, TEX .. "diamond", 124, 124, "OVERLAY", "ADD")
    Icon(s, over, 44)
    s.pulse = pulse
    s.timer = Font(top, 20)
    s.timerY = { -86, 0 }
    s.labelY = -104
    s.SetColor = function(r, g, b)
        glow:SetVertexColor(r, g, b); outer:SetVertexColor(r, g, b); inner:SetVertexColor(Light(r, g, b, 0.4))
    end
    s.Animate = function(now)
        local k = 0.5 + 0.5 * sin(now * 3)
        outer:SetSize(146 + 12 * k, 146 + 12 * k)
    end
    local loops
    s.Loops = function()
        outer:SetSize(146, 146)
        loops = loops or { { Swell(outer, 1, 158 / 146, pi / 3) } }
        return loops
    end
end

-- A wide banner with the icon, the name and the time
function B.banner(f, s)
    local pulse, over = Layers(f)
    local beam = Tex(pulse, TEX .. "beam", 320, 72, "BACKGROUND", "ADD")
    local back = Solid(over, "BACKGROUND", 280, 40, 0, 0, 0, 0.45)
    back:SetPoint("CENTER", f, "CENTER", 0, 0)
    local icon = over:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(s.P.icon); icon:SetTexCoord(0.08, 0.92, 0.08, 0.92); icon:SetSize(34, 34)
    icon:SetPoint("LEFT", back, "LEFT", 4, 0)
    s.iconTex[#s.iconTex + 1] = icon
    s.icons[#s.icons + 1] = icon
    local name = over:CreateFontString(nil, "OVERLAY")
    name:SetFont(FontFile(), 17, "OUTLINE"); name:SetJustifyH("LEFT")
    local sub = over:CreateFontString(nil, "OVERLAY")
    sub:SetFont(FontFile(), 11, "OUTLINE"); sub:SetJustifyH("LEFT"); sub:SetTextColor(0.9, 0.9, 0.9)
    local timer = over:CreateFontString(nil, "OVERLAY")
    timer:SetFont(FontFile(), 20, "OUTLINE")
    timer:SetPoint("RIGHT", back, "RIGHT", -8, 0)
    local stacks = ""
    s.pulse = pulse
    s.timer = timer
    s.ownLabel = true
    s.labelY = -32
    s.Refresh = function() name:SetText(s.P.name .. stacks); sub:SetText(s.P.label) end
    s.SetStacks = function(n, from)
        local v = (n and n >= (from or 2)) and (" x" .. n) or ""
        if v ~= stacks then stacks = v; s.Refresh() end
    end
    s.SetLabelShown = function(on) sub:SetShown(on) end
    s.Layout = function(showIcon)
        name:ClearAllPoints(); sub:ClearAllPoints()
        local x = showIcon and 44 or 10
        name:SetPoint("TOPLEFT", back, "TOPLEFT", x, -4)
        sub:SetPoint("BOTTOMLEFT", back, "BOTTOMLEFT", x, 5)
    end
    s.SetColor = function(r, g, b) beam:SetVertexColor(r, g, b); name:SetTextColor(Light(r, g, b, 0.45)) end
    s.Refresh()
end

-- Just the icon, small, with the time on it
function B.minimal(f, s)
    local _, over, top = Layers(f)
    Icon(s, over, 40)
    local edge = Tex(over, TEX .. "frame", 60, 60, "OVERLAY", "ADD")
    s.timer = Font(top, 16)
    s.timerY = { 0, 0 }
    s.stackX, s.stackY = 16, -14
    s.labelY = -34
    s.SetColor = function(r, g, b) edge:SetVertexColor(r, g, b) end
end

-- The icon with one light per stack
function B.pips(f, s)
    local pulse, over, top = Layers(f)
    local glow = Tex(pulse, TEX .. "glow", 136, 136, "BACKGROUND", "ADD")
    glow:SetAlpha(0.6)
    Icon(s, over, 52)
    -- The glow goes with the icon, as Side bars' (asked for on CurseForge, 1.14.0: "stack pips but
    -- without the glow icon above"): "Show the icon" off leaves the lights alone
    s.icons[#s.icons + 1] = glow
    local count = s.P.maxStacks or 1
    local pips = {}
    for i = 1, count do
        pips[i] = Tex(over, TEX .. "dot", 16, 16, "OVERLAY", "ADD", (i - (count + 1) / 2) * 20, -44)
    end
    s.pips = pips                         -- each light on its own where the game draws them (GameAura.lua)
    s.pulse = pulse
    s.timer = Font(top, 20)
    s.timerY = { 44, 0 }
    s.labelY = -66
    local lit = count
    s.SetStacks = function(n)
        lit = n or count
        for i = 1, count do pips[i]:SetAlpha(i <= lit and 1 or 0.22) end
    end
    s.SetColor = function(r, g, b) glow:SetVertexColor(r, g, b); Tint(pips, Light(r, g, b, 0.3)) end
end

-- The icon inside a glassy orb
function B.orb(f, s)
    local pulse, over, top = Layers(f)
    local glow = Tex(pulse, TEX .. "glow", 180, 180, "BACKGROUND", "ADD")
    glow:SetAlpha(0.45)
    Icon(s, over, 70, 0, 0, true)
    local glass = Tex(over, TEX .. "orb", 120, 120, "OVERLAY", "ADD")
    glass:SetAlpha(0.5)
    local sparks = {}
    for i = 1, 2 do sparks[i] = Tex(pulse, TEX .. "spark", 30, 30, "OVERLAY", "ADD") end
    s.pulse = pulse
    s.timer = Font(top, 24)
    s.timerY = { 0, 0 }
    s.labelY = -78
    s.SetColor = function(r, g, b)
        glow:SetVertexColor(r, g, b); glass:SetVertexColor(Light(r, g, b, 0.2)); Tint(sparks, Light(r, g, b, 0.6))
    end
    s.Animate = function(now)
        for i = 1, 2 do
            local a = -now * 1.3 + (i - 1) * pi
            sparks[i]:SetPoint("CENTER", f, "CENTER", cos(a) * 60, sin(a) * 60)
        end
    end
    local loops
    s.Loops = function()
        loops = Circle(f, sparks, 60, 0, TWO_PI / 1.3, -1, loops)
        return loops
    end
end

-- Ice shards drifting around the icon
function B.crystals(f, s)
    local pulse, over, top = Layers(f)
    local glow = Tex(pulse, TEX .. "glow", 150, 150, "BACKGROUND", "ADD")
    glow:SetAlpha(0.5)
    local shards = {}
    for i = 1, 6 do shards[i] = Tex(over, TEX .. "diamond", 22, 30, "ARTWORK", "ADD") end
    Icon(s, over, 50)
    s.pulse = pulse
    s.timer = Font(top, 20)
    s.timerY = { -84, 0 }
    s.labelY = -104
    s.SetColor = function(r, g, b) glow:SetVertexColor(r, g, b); Tint(shards, Light(r, g, b, 0.35)) end
    s.Animate = function(now)
        local spin = now * 0.4
        local radius = 54 + 4 * sin(now * 2)
        for i = 1, 6 do
            local a = spin + (i - 1) * pi / 3
            shards[i]:SetPoint("CENTER", f, "CENTER", cos(a) * radius, sin(a) * radius)
        end
    end
    -- The shards turn with their places (each keeps pointing out from the centre)
    local loops
    s.Loops = function()
        loops = Circle(f, shards, 54, 0, TWO_PI / 0.4, 1, loops)
        return loops
    end
end

----------------------------------------------------------------------
-- Classic styles: the game's own proc art (spell activation overlays), by file ID
----------------------------------------------------------------------
local function Overlay(f, s, file, layout)
    local pulse, over, top = Layers(f)
    local tex = {}
    local W, H
    if layout == "top" then
        W, H = 230, 115
        tex[1] = Tex(pulse, file, W, H, "ARTWORK", "ADD", 0, 58)
    else
        W, H = 100, 200
        tex[1] = Tex(pulse, file, W, H, "ARTWORK", "ADD", -82, 0)
        tex[2] = Tex(pulse, file, W, H, "ARTWORK", "ADD", 82, 0)
        tex[2]:SetTexCoord(1, 0, 0, 1)
        Sides(f, s, { { tex[1], -82 }, { tex[2], 82 } })
    end
    s.art = tex
    Icon(s, over, 44)
    s.pulse, s.pA, s.pB = pulse, 0.6, 0.4
    s.timer = Font(top, 20)
    s.timerY = { -40, 0 }
    -- The art keeps its own colors, only lightly tinted
    s.SetColor = function(r, g, b) Tint(tex, Light(r, g, b, 0.65)) end
    -- A stacking proc: the art grows with each stack, full size at the most stacks. With the
    -- count unknown it stays at full size.
    local most = s.P.maxStacks
    if most and most > 1 then
        local scale, lastNow
        s.Animate = function(now, _, _, _, stacks)
            local goal = stacks and (0.6 + 0.4 * (min(stacks, most) - 1) / (most - 1)) or 1
            if not scale or now == 0 or not lastNow or now - lastNow > 0.5 then   -- a new alert starts at its size
                scale = goal
            elseif scale ~= goal then
                local step = (now - lastNow) * 2.5     -- a quick swell, not a jump
                scale = (scale < goal) and min(goal, scale + step) or max(goal, scale - step)
            end
            lastNow = now
            for i = 1, #tex do tex[i]:SetSize(W * scale, H * scale) end
        end
    end
end

----------------------------------------------------------------------
-- The catalog
----------------------------------------------------------------------
local MODERN = {
    "arcs", "crescent", "ring", "shockwave", "sigil", "runes", "brackets", "iconGlow", "pulseBorder",
    "orbit", "starburst", "halo", "flames", "frost", "crystals", "orb", "diamond", "chevrons",
    "sidebars", "pips", "bar", "banner", "bigText", "minimal",
}
-- Public client listfile IDs of the game's spell-alert art
local CLASSIC = {
    { 449490, "Hot Streak" },
    -- Mage art of later expansions (Shadowflare 0.15.0's list, public client listfile)
    { 449489, "Frozen Fingers" }, { 449486, "Arcane Missiles" },
    { 449488, "Brain Freeze", "top" }, { 457658, "Impact", "top" },
    { 450917, "1" }, { 450918, "2" }, { 450919, "3" }, { 450920, "4" }, { 450921, "5" }, { 450922, "6" },
    { 450923, "1", "top" }, { 450924, "2", "top" },
}

ns.CATALOG, ns.STYLE_BY = {}, {}
local function add(def)
    ns.CATALOG[#ns.CATALOG + 1] = def
    ns.STYLE_BY[def.key] = def
end
-- The modern styles with two sides (their distance can be changed)
local TWO_SIDES = { arcs = true, sidebars = true, chevrons = true }
for _, key in ipairs(MODERN) do
    add({ key = key, family = "modern", build = B[key], sides = TWO_SIDES[key] })
end

-- Whether the client has a file (the answer is kept per game build)
local probe
local function FileExists(file)
    if not probe then
        probe = CreateFrame("Frame")
        probe:Hide()
        probe.t = probe:CreateTexture()
    end
    local ok, res = pcall(probe.t.SetTexture, probe.t, file)
    probe.t:SetTexture(nil)
    return ok and res ~= false
end

for _, c in ipairs(CLASSIC) do
    local file, layout = c[1], c[3] or "sides"
    add({ key = "blz" .. file, family = "classic", file = file, label = c[2], layout = layout, sides = layout == "sides",
          build = function(f, s) Overlay(f, s, file, layout) end,
          available = function() return FileExists(file) end })
end
-- The art the game itself showed for this proc (learned from its spell alert)
add({ key = "game", family = "classic", perProc = true, sides = true,
      build = function(f, s) Overlay(f, s, ns.db.gameArt[s.P.key], "sides") end })

function Styles.Name(def)
    if def.key == "game" then return L.S_game end
    if def.family == "classic" then
        if def.layout == "top" then return L.S_gameTop:format(def.label) end
        if tonumber(def.label) then return L.S_gameArc:format(def.label) end
        return def.label
    end
    return L["S_" .. def.key] or def.key
end

-- Whether a style can be used here (for one proc, for the per-proc game art)
function Styles.Available(def, key)
    if def.perProc then
        return key ~= nil and ns.db and ns.db.gameArt[key] ~= nil
    end
    if not def.available then return true end
    if def.isAvail == nil then
        local db = ns.db
        local cache = db and db.artCache
        local build = ns.U.Build()
        if cache and cache.build == build and cache.ok[def.key] ~= nil then
            def.isAvail = cache.ok[def.key]
        else
            local ok, v = pcall(def.available)
            def.isAvail = (ok and v) and true or false
            if db then
                if not (cache and cache.build == build) then
                    cache = { build = build, ok = {} }
                    db.artCache = cache
                end
                cache.ok[def.key] = def.isAvail
            end
        end
    end
    return def.isAvail
end

-- A usable style key for a proc (its own choice, else its fallback, else Arcs)
function Styles.Resolve(styleKey, procKey)
    local def = ns.STYLE_BY[styleKey]
    if def and Styles.Available(def, procKey) then return def.key end
    local p = procKey and ns.PROC_BY[procKey]
    if p and p.styleFallback and ns.STYLE_BY[p.styleFallback] then return p.styleFallback end
    return "arcs"
end

-- Builds a style into a frame for one proc's info (the alert, or a preview in the options)
function Styles.Build(f, styleKey, P)
    local def = ns.STYLE_BY[Styles.Resolve(styleKey, P.key)]
    local s = { frame = f, key = def.key, P = P, icons = {}, iconTex = {}, pA = 0, pB = 1, labelY = -82 }
    def.build(f, s)
    local own = s.Refresh
    s.Refresh = function()
        for i = 1, #s.iconTex do s.iconTex[i]:SetTexture(s.P.icon) end
        if own then own() end
    end
    return s
end

-- The time left, wherever this style writes it
function Styles.SetTime(s, text)
    if s.SetTime then s.SetTime(text) elseif s.timer then s.timer:SetText(text) end
end

-- The time left in red (its last seconds, when asked) or white
function Styles.SetTimeColor(s, red)
    if s.timer then
        if red then s.timer:SetTextColor(1, 0.25, 0.2) else s.timer:SetTextColor(1, 1, 1) end
    end
end

-- How far apart a style's two sides are (nothing for a style without two)
function Styles.SetSpread(s, k)
    if s.SetSpread then s.SetSpread(k or 1) end
end
-- How many of a style's two sides show: 1, the left one only (a proc with charges that has one
-- left: asked for on CurseForge, 1.12.0, "one side disappears after the first charge is
-- consumed"), else both. Nothing for a style without two
function Styles.SetSides(s, n)
    if not s.right then return end
    local both = n ~= 1
    if s.bothSides == both then return end
    s.bothSides = both
    for i = 1, #s.right do s.right[i]:SetShown(both) end
end
-- Only some of a style's parts left to be seen (keep: a set of its textures), every other texture
-- and text hidden, and every frame with nothing left to show: a part the game draws in a frame of
-- its own (GameAura.lua, a light of Stack pips, a side), over the whole alert it draws
function Styles.Isolate(s, keep)
    local function walk(frame)
        local any = false
        for _, r in ipairs({ frame:GetRegions() }) do
            if keep[r] then any = true; r:Show() else r:Hide() end
        end
        for _, c in ipairs({ frame:GetChildren() }) do
            if walk(c) then any = true; c:Show() else c:Hide() end
        end
        return any
    end
    walk(s.frame)
end

-- Whether a style has two sides (the Appearance tab's slider)
function Styles.HasSides(styleKey, procKey)
    local def = ns.STYLE_BY[Styles.Resolve(styleKey, procKey)]
    return def ~= nil and def.sides == true
end

-- Shows or hides the icon (and moves the timer where the icon was)
function Styles.SetIconShown(s, on)
    for i = 1, #s.icons do s.icons[i]:SetShown(on) end
    if s.Layout then s.Layout(on) end
    if s.timer and s.timerY then
        s.timer:ClearAllPoints()
        s.timer:SetPoint("CENTER", s.frame, "CENTER", 0, on and s.timerY[1] or s.timerY[2])
    end
end

-- The breathing of an alert: slow and soft, quicker for the last 3 seconds
function Styles.Pulse(now, rem)
    if rem and rem < 3 then return 0.55 + 0.45 * abs(sin(now * 6)) end
    return 0.8 + 0.2 * sin(now * 3.5)
end

-- A style's motion played by the game itself (a copy the game draws: see Loop above). Its moving
-- parts are put at rest, then each group starts where it should in its loop (a client whose Play
-- takes no offset: from the start). Out of combat only: started then, they keep playing
function Styles.PlayLoops(s)
    if not s.Loops then return false end
    local list = s.Loops()
    for i = 1, #list do
        local ag, at = list[i][1], list[i][2] or 0
        if not ag:IsPlaying() then
            if not pcall(ag.Play, ag, false, at) then pcall(ag.Play, ag) end
        end
    end
    return true
end

-- A still or moving preview of a style (options page)
function Styles.Preview(s, now, animate, stacks)
    local p = animate and Styles.Pulse(now, nil) or 1
    if s.pulse then s.pulse:SetAlpha(s.pA + s.pB * p) end
    if s.Animate then s.Animate(animate and now or 0, 7, p, 10, stacks) end
end
