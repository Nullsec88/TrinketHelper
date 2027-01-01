-- The living themes. Each is built around one moving idea: its background lives,
-- and swapping or using a trinket plays through the whole panel. They share the
-- main file's layout and controls; this file holds only what they look like and
-- how they move.
--
-- Everything is painted fresh each frame on a small "canvas" that reuses its
-- textures. Places are measured from the panel's top left, downwards, and around
-- a worn trinket from its middle.

TrinketHelperThemes = { themes = {} }
local M = TrinketHelperThemes

-- key, for, name, art, spare shape, round buttons, fonts, how much bigger they run, ink, accent, bright, metal
M.rows = {
    { "lodestone", nil, "Lodestone", "lode", "ro", true, "Caslon", "Caslon", 0, "e6e6da", "e59a5b", "f0cfa8", "9a7550" },
    { "contour", nil, "Contour", "cont", "rd", false, "Spectral", "Spectral", 2, "e4e8e4", "f0a860", "efe9d6", "8f957f" },
    { "fathom", nil, "Fathom", "fath", "ro", true, "Forum", "Forum", 3, "dff0ee", "66e0d0", "d8f5ef", "5f9a96" },
    { "starchart", nil, "Starchart", "star", "sq", false, "CormorantG", "CormorantG", 4, "ebe8f4", "c8b8ff", "f7f2ff", "8f8ab0" },
    { "escapement", nil, "Escapement", "esca", "ro", false, "Jost", "Jost", 1, "ebe6e1", "f0b48e", "ffe6d6", "a67d68" },
    { "tumbler", nil, "Tumbler", "tumb", "sq", false, "Marcellus", "Marcellus", 2, "e8e4dc", "d9b65e", "f2e4bd", "8d7c58" },
    { "silk", nil, "Silk", "silk", "ro", true, "Bellefair", "Bellefair", 3, "ece8f0", "c9b6e6", "f6f2fb", "938aa4" },
    { "alembic", nil, "Alembic", "alem", "rd", false, "Alata", "Alata", 1, "e6ead8", "a8e04a", "eef5d2", "7f8a68" },
    { "gambit", nil, "Gambit", "gamb", "rd", false, "Philosopher", "Philosopher", 1, "f0e4d8", "eec06a", "fbe6b4", "a5814a" },
    { "obsidian", nil, "Obsidian", "obsi", "sq", false, "Belleza", "Belleza", 3, "eceef4", "9fd0ff", "f4f7ff", "8088a0" },
    { "resonance", nil, "Resonance", "reso", "ro", false, "Fanwood", "Fanwood", 3, "efe7d6", "f0cf8a", "fbeecb", "a08a5c" },
    { "departures", nil, "Departures", "depa", "sq", false, "Rajdhani", "Rajdhani", 3, "f0eee6", "ffc83a", "f5f1e4", "8f8a7c" },
    { "crease", nil, "Crease", "crea", "sq", false, "Josefin", "Josefin", 1, "eef0f6", "ff8f7a", "f6f4f0", "8d93ad" },
    { "loom", nil, "Loom", "loom", "rd", false, "CormorantSC", "CormorantSC", 1, "f0e9dc", "eab75c", "f8e6bd", "9c8658" },
    { "invocation", nil, "Invocation", "invo", "ro", true, "Almendra", "Almendra", 2, "e6eefa", "7cc0ff", "e6f3ff", "7890b4" },
    { "sandglass", nil, "Sandglass", "sand", "ro", true, "Bellefair", "Bellefair", 3, "f3e8dc", "f5bd72", "ffe7c2", "a88258" },
    { "phosphor", nil, "Phosphor", "phos", "rd", false, "Chakra", "Chakra", 0, "dff5ea", "6affb4", "dcfff0", "5f9480" },
    { "fuse", nil, "Fuse", "fuse", "rd", false, "Almendra", "Almendra", 2, "f2e6d6", "ff9a3d", "f3d8b0", "94754f" },
    { "lantern", nil, "Lantern", "lant", "rd", false, "Caslon", "Caslon", 0, "f2e4cc", "ffbe5c", "ffe2b0", "94754a" },
    { "maelstrom", nil, "Maelstrom", "mael", "ro", true, "Forum", "Forum", 3, "e8eff4", "ff9d7e", "eef7fa", "7f98a8" },
}
-- What each one does, for the theme button's help.
M.about = {
    lodestone = "A bed of compass needles. They swing to face whatever you change.",
    contour = "A living map. The hill under a trinket sinks, ripples out and rises again.",
    fathom = "A sounding dial from the deep. Each change sends out a ping.",
    starchart = "A trinket breaks into starlight, and the new one gathers from it.",
    escapement = "The inside of a fine watch. Steel blades close and open over the trinket.",
    tumbler = "A lock being picked. Three rings turn, catch, and the doors slide open.",
    silk = "A web across the panel. Threads wrap the trinket, then snap away.",
    alembic = "Venom in glass. It floods the slot and drains to show the new trinket.",
    gambit = "A card table after midnight. Trinkets are dealt and flipped.",
    obsidian = "Cut black glass. Every facet catches light as a trinket turns over.",
    resonance = "Fine sand on a singing plate. Every swap plays a new pattern.",
    departures = "The flip-board of an old station. Nine flaps rattle round to the new one.",
    crease = "Folded paper. The corners fold in, and it opens on the new trinket.",
    loom = "A shuttle flies back and forth and weaves the new trinket in.",
    invocation = "A summoning circle writes itself around the slot, rune by rune.",
    sandglass = "The trinket crumbles to sand, and the grains build the new one.",
    phosphor = "An old glass screen. The picture collapses to a line and snaps back.",
    fuse = "Black powder and a slow match. Use a trinket: bang.",
    lantern = "Secret marks on a cellar wall, seen only by lamplight.",
    maelstrom = "Open sea at night. A whirlpool drags the old trinket under.",
}

local ART = "Interface\\AddOns\\TrinketHelper\\art\\"
local pi, sin, cos, abs, min, max, floor, exp, sqrt, atan2, random = math.pi, math.sin, math.cos, math.abs, math.min, math.max, math.floor, math.exp, math.sqrt, math.atan2, math.random
local TAU = pi * 2
local CX, CY = { 64, 244 }, 88 -- the middles of the two worn trinkets

local function cl(v, a, b) a, b = a or 0, b or 1 return v < a and a or v > b and b or v end
local function mix(a, b, k) return a + (b - a) * k end
local function sm(k) k = cl(k) return k * k * (3 - 2 * k) end
local function out(k) return 1 - (1 - cl(k)) ^ 3 end
local function inq(k) return cl(k) ^ 3 end
local function back(k) k = cl(k) return 1 + 2.9 * (k - 1) ^ 3 + 1.9 * (k - 1) ^ 2 end
local function seg(p, a, b) return cl((p - a) / (b - a)) end
local function bump(p, a, b) if p <= a or p >= b then return 0 end return sin((p - a) / (b - a) * pi) end
local function rr(a, b) return a + random() * (b - a) end
local function H(h) return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 } end
local WHITE, BLACK = { 1, 1, 1 }, { 0, 0, 0 }

---------------------------------------------------------------- canvas

-- A brush is one picture, with how and where it's laid down. masked keeps it
-- inside the panel (or the slot); cut gives every copy a cut-out of its own.
local function B(art, sub, o)
    o = o or {}
    o.art, o.sub = art, sub
    return o
end
local GLOW, GLOWM = B("F_mote", 5, { add = true }), B("F_mote", 5, { add = true, masked = true })
local DOT, DOTM = B("L_dot", 4), B("L_dot", 4, { masked = true })
local RINGS = { { 64, .97, B("L_ra", 4), B("L_ra", 4, { masked = true }) }, { 130, .98, B("L_rb", 4), B("L_rb", 4, { masked = true }) }, { 1e9, .985, B("L_rc", 4), B("L_rc", 4, { masked = true }) } }
local LINE, LINEADD = B("white", 3, { line = true }), B("white", 5, { line = true, add = true })
local BOX, BOXM, BOXADD = B("white", 3), B("white", 3, { masked = true }), B("white", 5, { masked = true, add = true })
local SHADE = B("white", 2, { masked = true })
local ICON, ICONCUT, ICONFREE = B(nil, 1, { masked = true }), B(nil, 1, { masked = true, cut = true }), B(nil, 1, { cut = true })
local BAND = B("F_band", 4, { masked = true, add = true })
local STAR = B("L_star", 5, { add = true })

local Paint = {}
Paint.__index = Paint

local function Canvas(parent, at, point, layer, masks)
    return setmetatable({ parent = parent, at = at, point = point, layer = layer, masks = masks or {}, pools = {}, a = 1, unit = 1 }, Paint)
end

function Paint:take(brush)
    local pool = self.pools[brush]
    if not pool then
        pool = { n = 0 }
        self.pools[brush] = pool
    end
    pool.n = pool.n + 1
    local t = pool[pool.n]
    if not t then
        t = brush.line and self.parent:CreateLine(nil, self.layer, nil, brush.sub) or self.parent:CreateTexture(nil, self.layer, nil, brush.sub)
        if brush.art then t:SetTexture(ART .. brush.art) end
        if brush.add then t:SetBlendMode("ADD") end
        if brush.flip then t:SetTexCoord(0, 1, 1, 0) end
        if brush.masked then for _, mask in ipairs(self.masks) do t:AddMaskTexture(mask) end end
        if brush.cut then
            t.cut = self.parent:CreateMaskTexture()
            t:AddMaskTexture(t.cut)
        end
        pool[pool.n] = t
    end
    if not t.zOn then
        t.zOn = true
        t:Show()
    end
    return t
end

local function Dye(t, c, a)
    if t.zc ~= c then
        t.zc = c
        t:SetVertexColor(c[1], c[2], c[3])
    end
    if t.za ~= a then
        t.za = a
        t:SetAlpha(a)
    end
end

-- Lays a picture down with its middle at x, y.
function Paint:put(brush, x, y, w, h, turn, c, a)
    a = min(1, (a or 1) * self.a)
    if a < .004 or w < .1 or h < .1 then return end
    local t, k = self:take(brush), self.unit
    self:place(t, x, y, w, h, turn)
    Dye(t, c or WHITE, a)
    return t, k
end
function Paint:place(t, x, y, w, h, turn)
    local k, v = self.unit, self.tall or self.unit
    x, y, w, h = x * k, -y * v, w * k, h * v
    if t.zw ~= w or t.zh ~= h then
        t.zw, t.zh = w, h
        t:SetSize(w, h)
    end
    if t.zx ~= x or t.zy ~= y then
        t.zx, t.zy = x, y
        t:SetPoint("CENTER", self.at, self.point, x, y)
    end
    turn = -(turn or 0)
    if (t.zr or 0) ~= turn then
        t.zr = turn
        t:SetRotation(turn)
    end
end
-- The cut-out of a picture just laid down.
function Paint:cut(t, art, x, y, w, h, turn)
    if not t then return end
    if t.cut.zt ~= art then
        t.cut.zt = art
        t.cut:SetTexture(ART .. art, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    end
    self:place(t.cut, x, y, max(.1, w), max(.1, h), turn)
end
-- A trinket's picture, or a part of it. Shares of the picture: left, right, top, bottom.
function Paint:icon(brush, id, x, y, w, h, turn, a, l, r, top, low, c)
    a = min(1, (a or 1) * self.a)
    if not id or a < .004 or w < .1 or h < .1 then return end
    local t = self:take(brush)
    if t.zi ~= id then
        t.zi = id
        t:SetTexture(M.P.ItemIcon(id))
        t.zl = nil
    end
    l, r, top, low = l or 0, r or 1, top or 0, low or 1
    if t.zl ~= l or t.zR ~= r or t.zt ~= top or t.zb ~= low or t.zo ~= self.crop then
        t.zo = self.crop
        t.zl, t.zR, t.zt, t.zb = l, r, top, low
        local crop = self.crop or 0
        t:SetTexCoord(.07 + .86 * l, .07 + .86 * r, .07 + crop + (.86 - crop * 2) * top, .07 + crop + (.86 - crop * 2) * low)
    end
    self:place(t, x, y, w, h, turn)
    Dye(t, c or WHITE, a)
    return t
end
-- The whole picture at its usual size, or its rows from y1 to y2.
function Paint:whole(id, a) return self:icon(ICON, id, 0, 0, 78, 78, 0, a) end
function Paint:rows(id, y1, y2, a)
    y1, y2 = max(-39, y1), min(39, y2)
    if y2 <= y1 then return end
    return self:icon(ICON, id, 0, (y1 + y2) / 2, 78, y2 - y1, 0, a, 0, 1, (y1 + 39) / 78, (y2 + 39) / 78)
end
function Paint:line(brush, x1, y1, x2, y2, w, c, a)
    a = min(1, (a or 1) * self.a)
    if a < .004 then return end
    local t, k = self:take(brush), self.unit
    t:SetStartPoint(self.point, self.at, x1 * k, -y1 * k)
    t:SetEndPoint(self.point, self.at, x2 * k, -y2 * k)
    if t.zw ~= w then
        t.zw = w
        t:SetThickness(w * k)
    end
    Dye(t, c, a)
end
function Paint:halo(x, y, r, c, a) return self:put(self.keep and GLOWM or GLOW, x, y, r * 2, r * 2, 0, c, a) end
function Paint:dot(x, y, r, c, a) return self:put(self.keep and DOTM or DOT, x, y, r * 2.46, r * 2.46, 0, c, a) end
function Paint:ring(x, y, r, c, a)
    for _, kind in ipairs(RINGS) do
        if r <= kind[1] then return self:put(self.keep and kind[4] or kind[3], x, y, r * 2 / kind[2], r * 2 / kind[2], 0, c, a) end
    end
end
-- Part of a circle, in short straight pieces.
function Paint:arc(x, y, r, from, to, w, c, a, pieces)
    local n = pieces or max(2, floor(abs(to - from) * 5))
    local px, py = x + cos(from) * r, y + sin(from) * r
    for i = 1, n do
        local q = mix(from, to, i / n)
        local qx, qy = x + cos(q) * r, y + sin(q) * r
        self:line(LINE, px, py, qx, qy, w, c, a)
        px, py = qx, qy
    end
end
function Paint:begin() for _, pool in pairs(self.pools) do pool.n = 0 end end
function Paint:finish()
    for _, pool in pairs(self.pools) do
        for i = pool.n + 1, #pool do
            local t = pool[i]
            if not t.zOn then break end
            t.zOn = nil
            t:Hide()
        end
    end
end

---------------------------------------------------------------- shared moves

local DARK = { .027, .031, .043 }
local function Theme(key, t)
    t.dur, t.udur, t.idle = t.dur or 1.5, t.udur or 1.6, t.idle or 30
    t.pic, t.pic2 = B("F" .. key .. "_motif", -1, { masked = true }), B("F" .. key .. "_motif", -1, { masked = true, flip = true })
    M.themes[key] = t
end
-- The background picture, mirrored below itself when a tall bag of trinkets needs it.
local function Ground(g, st, t, a, x, y)
    g:put(t.pic, 154 + (x or 0), 138 + (y or 0), 308, 276, 0, WHITE, a)
    if st.y1 > 277 then g:put(t.pic2, 154 + (x or 0), 414 + (y or 0), 308, 276, 0, WHITE, a) end
end
-- A picture of the whole panel, seen only through a moving shape.
local function Through(g, st, one, two, art, x, y, size, c, a)
    local t = g:put(one, 154, 138, 308, 276, 0, c, a)
    g:cut(t, art, x, y, size, size)
    if st.y1 > 277 then
        t = g:put(two, 154, 414, 308, 276, 0, c, a)
        g:cut(t, art, x, y, size, size)
    end
end
local function Pair(art, sub, o)
    local one, two = { masked = true, cut = true }, { masked = true, cut = true, flip = true }
    for k, v in pairs(o or {}) do one[k], two[k] = v, v end
    return B(art, sub, one), B(art, sub, two)
end
local function Busy(st)
    local run = 0
    for i = 1, 2 do run = max(run, st.p[i] < 1 and bump(st.p[i], 0, 1.0001) or 0, st.u[i] < 1 and 1 - st.u[i] or 0) end
    return run
end
-- Cooling down: dark from the top, its lower edge rising as it recovers.
local function CoolFlat(c, f, color)
    c:put(SHADE, 0, -40 + 40 * f, 80, 80 * f, 0, DARK, .74)
    c:put(BOXM, 0, -40 + 80 * f, 80, 1.1, 0, color, .95)
end
local HOT, COPPER, TIP = {}, H"c98a55", H"ffc48a"

---------------------------------------------------------------- 1  Lodestone
do
    local NEEDLE, TICKS = B("L_lode_needle", 2, { masked = true }), B("L_lode_ticks", 2)
    local POINTER = B("L_lode_needle", 4)
    local N, GLARE, RINGC = {}, H"ffb070", H"ffcf9a"
    for j = 0, 27 do for i = 0, 17 do N[#N + 1] = { 4 + i * 17.6 + j % 2 * 8.8, 6 + j * 17.6, -1.25, 0 } end end
    Theme("lode", { dur = 1.5, idle = 20,
        live = function(g, st, now, step)
            for _, n in ipairs(N) do
                local x, y = n[1], n[2]
                if y > st.y0 and y < st.y1 and x > st.x0 and x < st.x1 then
                    local rest = -1.25 + .07 * sin(now * .5 + x * .02 + y * .03)
                    local tx, ty, hot = cos(rest), sin(rest), 0
                    for i = 1, 2 do
                        local p, u = st.p[i], st.u[i]
                        if p < 1 or u < 1 then
                            local dx, dy = x - CX[i], y - CY
                            local d = max(1, sqrt(dx * dx + dy * dy))
                            if p < 1 then
                                local w, a = exp(-(d / (40 + p * 190)) ^ 2) * bump(p, 0, 1.0001) * 3.2, atan2(dy, dx) + 1.57 + p * 5
                                tx, ty = tx + cos(a) * w, ty + sin(a) * w
                                hot = max(hot, exp(-((d - 36 - p * 210) / 22) ^ 2) * (1 - p))
                            end
                            if u < 1 then
                                local w = bump(u, 0, 1.0001) * 4 * exp(-d / 170)
                                tx, ty = tx - dx / d * w, ty - dy / d * w
                                hot = max(hot, exp(-((d - 250 * (1 - out(u * 1.3))) / 26) ^ 2) * .9, exp(-d / 60) * (1 - u))
                            end
                        end
                    end
                    local da = (atan2(ty, tx) - n[3] + pi) % TAU - pi
                    for _ = 1, step do
                        n[4] = (n[4] + da * .16) * .8
                        n[3], da = n[3] + n[4], da - n[4]
                    end
                    local long = 14.5 + hot * 4
                    g:put(NEEDLE, x, y, long, long, n[3], hot > .25 and TIP or COPPER, .22 + .78 * cl(hot))
                end
            end
        end,
        icon = function(c, p, a, b)
            local q, r = seg(p, 0, .45), seg(p, .38, .92)
            if q < 1 then
                local z = 1 - inq(q)
                c:cut(c:icon(ICONCUT, a, 0, 0, 78 * z, 78 * z, inq(q) * 3.4), "F_round", 0, 0, 75 * z, 75 * z)
            end
            if r > 0 then
                local z = max(.01, out(r))
                c:cut(c:icon(ICONCUT, b, 0, 0, 78 * z, 78 * z, (1 - back(r)) * -2.6), "F_round", 0, 0, 75 * z, 75 * z)
            end
        end,
        rim = function(c, p, u, i, now) c:put(TICKS, 0, 0, 102.96, 102.96, (p < 1 and out(p) * TAU * (i == 2 and -1 or 1) or 0) + .03 * sin(now * .8 + i)) end,
        ready = function(c, r, now)
            local pull = out(seg(r, 0, .5))
            for k = 0, 11 do -- the needles all point at it
                local a = k * TAU / 12
                local d = 66 - pull * 18 + seg(r, .55, 1) * 22
                c:put(POINTER, cos(a) * d, sin(a) * d, 20, 20, a + pi, TIP, bump(r, 0, 1))
            end
            c:put(TICKS, 0, 0, 102.96 + 10 * bump(r, .3, 1), 102.96 + 10 * bump(r, .3, 1), (1 - pull) * 3, TIP, bump(r, 0, 1))
            c:halo(0, 0, 56, GLARE, bump(r, .3, 1) * .7)
        end,
        over = function(c, p, u)
            if u >= 1 then return end
            c:halo(0, 0, 60, GLARE, bump(u, 0, .6) * .7)
            for k = 0, 2 do local q = seg(u, k * .14, k * .14 + .7) if q > 0 then c:ring(0, 0, 38 + out(q) * 46, RINGC, (1 - q) * .8) end end
        end })
end

---------------------------------------------------------------- 2  Contour
do
    local HILL = { B("L_cont_b1", 1, { masked = true }) }
    local FREE = B("L_cont_b1", 4)
    local FAR = B("L_cont_b3", 1, { masked = true })
    local ONE, TWO = Pair("Fcont_motif", 2, { add = true })
    local EDGE = B("L_cont_b1", 3, { masked = true })
    local LOW, TOP, SUN = H"b9c8bd", H"f0a860", H"ffbf7b"
    Theme("cont", { dur = 1.9, udur = 1.8, cool = function(c, f) CoolFlat(c, f, TOP) end,
        live = function(g, st, now)
            Ground(g, st, M.themes.cont)
            for i = 1, 2 do
                local p, u = st.p[i], st.u[i]
                -- the hill: rings that turn slowly, sink, and rise again
                local sink = p < 1 and bump(p, 0, .8) or 0
                local lift = u < 1 and bump(u, 0, 1.0001) * .22 or 0
                for k = 1, 5 do
                    local r = (46 + k * 11) * (1 - sink * .5 + lift * k * .25) * (1 + .02 * sin(now * .7 + k))
                    g:put(HILL[1], CX[i], CY, r * 2, r * 2, now * .05 + k * .07 + i, k % 3 == 1 and TOP or LOW, (.34 - k * .045) * (1 - sink * .7) + (1 - min(p, u)) * .3)
                end
                -- and what rolls out across the land
                for from = 1, 2 do
                    local q = from == 1 and p or u
                    if q < 1 then
                        for k = 0, 3 do
                            local w = seg(q, k * .09, k * .09 + .7)
                            if w > 0 and w < 1 then
                                local r = 30 + out(w) * 250
                                g:put(r > 75 and FAR or HILL[1], CX[i], CY, r * 2, r * 2, now * .05 + k * .1 + w * .6 + i, k % 2 == 0 and TOP or LOW, (1 - w) * .8)
                            end
                        end
                        Through(g, st, ONE, TWO, "L_band", CX[i], CY, (20 + out(q) * 260) * 2.56, WHITE, (1 - q) * 1)
                    end
                end
            end
        end,
        icon = function(c, p, a, b, i, now)
            c:whole(a, 1 - seg(p, .15, .5))
            local r = seg(p, .34, .95)
            if r > 0 then
                local size = sm(r) * 160
                c:cut(c:icon(ICONCUT, b, 0, 0, 78, 78), "L_cont_cut", 0, 0, size, size, now * .5)
                for k = 0, 2 do
                    local s = max(1, size - k * 16)
                    c:put(EDGE, 0, 0, s, s, now * .5, SUN, (1 - r) * (1 - k * .3))
                end
            end
        end,
        ready = function(c, r, now)
            for k = 0, 3 do
                local q = seg(r, k * .1, .62 + k * .12)
                local size = 84 + out(q) * 66
                if q > 0 then c:put(FREE, 0, 0, size, size, now * .3 + k * .12, k % 2 == 0 and TOP or LOW, 1 - q) end
            end
            c:halo(0, 0, 54, SUN, bump(r, 0, .8) * .6)
        end,
        over = function(c, p, u) if u < 1 then c:halo(0, 0, 64, SUN, bump(u, 0, .7) * .75) end end })
end

---------------------------------------------------------------- 3  Fathom
do
    local BEAM, SWEEP = B("L_fath_beam", 1, { masked = true }), B("L_fath_sweep", 3, { masked = true })
    local SEA, PALE, FOAM = H"66e0d0", H"8ff5e4", H"d8fff8"
    local S = {}
    for i = 1, 18 do S[i] = { rr(14, 294), rr(40, 268), -9 } end
    Theme("fath", { dur = 1.7, idle = 40,
        live = function(g, st, now)
            Ground(g, st, M.themes.fath)
            local a = now * .55
            g:put(BEAM, 154, 150, 540, 540, a, SEA, .62)
            for i = 1, 2 do
                for from = 1, 2 do
                    local q = from == 1 and st.p[i] or st.u[i]
                    if q < 1 then
                        for k = 0, from == 1 and 2 or 4 do
                            local r = seg(q, k * .09, k * .09 + .72)
                            if r > 0 and r < 1 then g:ring(CX[i], CY, 36 + out(r) * 230, PALE, (1 - r) * (.95 - k * .13)) end
                        end
                    end
                end
            end
            for _, b in ipairs(S) do
                if b[2] < st.y1 - 4 and b[2] > st.y0 then
                    local d = (a - atan2(b[2] - 150, b[1] - 154)) % TAU
                    if d < .08 then b[3] = now end
                    for i = 1, 2 do
                        local far = sqrt((b[1] - CX[i]) ^ 2 + (b[2] - CY) ^ 2)
                        for from = 1, 2 do
                            local q = from == 1 and st.p[i] or st.u[i]
                            if q < 1 and abs(far - 36 - out(q / .72) * 230) < 9 then b[3] = now end
                        end
                    end
                    local l = 1 - cl((now - b[3]) / 1.9)
                    g:dot(b[1], b[2], 1.5, FOAM, .1 + l * .9)
                    if l > 0 then g:halo(b[1], b[2], 9, SEA, l * .7) end
                end
            end
        end,
        icon = function(c, p, a, b)
            local r = sm(seg(p, .1, .8))
            local turn = r * TAU
            c:whole(a)
            -- the new picture, opened like a fan behind the beam
            if r > 0 then
                c:cut(c:icon(ICONCUT, b, 19.5, 0, 39, 78, 0, 1, .5, 1), "L_half", 0, 0, 160, 160, min(turn, pi))
                if turn > pi then c:cut(c:icon(ICONCUT, b, -19.5, 0, 39, 78, 0, 1, 0, .5), "L_half", 0, 0, 160, 160, turn) end
                if r < 1 then c:put(SWEEP, 0, 0, 116, 116, turn, PALE, .9) end
            end
        end,
        ready = function(c, r, now)
            for k = 0, 1 do local q = seg(r, k * .2, .7 + k * .3) if q > 0 then c:ring(0, 0, 38 + out(q) * 44, k == 0 and FOAM or SEA, 1 - q) end end
            for k = 0, 8 do
                local q = seg(r, k * .05, .6 + k * .05)
                if q > 0 then c:ring(-32 + k * 8 + sin(now * 5 + k) * 2, 34 - out(q) * 78, 1.6 + k % 3, FOAM, bump(q, 0, 1.0001)) end
            end
            c:halo(0, 0, 58, SEA, bump(r, 0, .7) * .7)
        end,
        over = function(c, p, u)
            if u >= 1 then return end
            c:halo(0, 0, 70, SEA, bump(u, 0, .5) * .9)
            for k = 0, 13 do
                local q, a = seg(u, k % 5 * .05, .7 + k % 5 * .05), k * 2.4
                if q > 0 then c:ring(cos(a) * (20 + k % 4 * 6) + sin(u * 9 + k) * 2, sin(a) * (20 + k % 3 * 7) - out(q) * 44, 1.4 + k % 3, FOAM, (1 - q) * .9) end
            end
        end })
end

---------------------------------------------------------------- 4  Starchart
do
    local Q, CHAINS = {}, { { 3, 12, 40, 7 }, { 22, 31, 9 }, { 50, 61, 70, 44 }, { 15, 28, 36 } }
    for i = 1, 74 do Q[i] = { rr(6, 302), rr(6, 270), rr(.45, 1.2), rr(0, 9) } end
    local LILAC, PALE, THREAD = H"c8b8ff", H"e4dcff", H"bdb4f0"
    local TAIL, near = B("F_blade", 5, { add = true, masked = true }), {}
    Theme("star", { dur = 1.9, udur = 1.7, idle = 15,
        live = function(g, st, now)
            Ground(g, st, M.themes.star)
            for _, q in ipairs(Q) do q[5], q[6] = q[1], q[2] end
            for i = 1, 2 do
                local p = st.p[i]
                if p < 1 then
                    if not near[i] or p < near[i].p then
                        -- the ten nearest stars, in order around the trinket
                        local all = {}
                        for n, q in ipairs(Q) do all[n] = { (q[1] - CX[i]) ^ 2 + (q[2] - CY) ^ 2, q } end
                        table.sort(all, function(a, b) return a[1] < b[1] end)
                        local picked = {}
                        for n = 1, 10 do picked[n] = all[n][2] end
                        table.sort(picked, function(a, b) return atan2(a[2] - CY, a[1] - CX[i]) < atan2(b[2] - CY, b[1] - CX[i]) end)
                        near[i] = picked
                    end
                    near[i].p = p
                    local near, pull, draw = near[i], sm(seg(p, 0, .3)) * (1 - sm(seg(p, .74, 1))), seg(p, .26, .62)
                    for j = 1, 10 do
                        local a, r = -1.571 + j * TAU / 10 + p * 1.1, j % 2 == 0 and 54 or 45
                        near[j][5], near[j][6] = mix(near[j][1], CX[i] + cos(a) * r, pull), mix(near[j][2], CY + sin(a) * r, pull)
                    end
                    for j = 1, 10 do
                        local s, a, b = seg(draw, (j - 1) / 10, j / 10), near[j], near[(j + 2) % 10 + 1]
                        if s > 0 then g:line(LINE, a[5], a[6], mix(a[5], b[5], s), mix(a[6], b[6], s), 1, PALE, .9 * (1 - seg(p, .74, .92))) end
                        g:halo(a[5], a[6], 8, LILAC, pull)
                    end
                end
            end
            for _, chain in ipairs(CHAINS) do
                for k = 1, #chain - 1 do
                    local a, b = Q[chain[k]], Q[chain[k + 1]]
                    if max(a[6], b[6]) < st.y1 and min(a[6], b[6]) > st.y0 then g:line(LINE, a[5], a[6], b[5], b[6], .7, THREAD, .22) end
                end
            end
            for _, q in ipairs(Q) do
                if q[6] > st.y0 and q[6] < st.y1 then g:dot(q[5], q[6], q[3], WHITE, .5 + .4 * sin(now * 1.3 + q[4])) end
            end
            for i = 1, 2 do
                local u = st.u[i]
                if u < .55 then
                    local s, way = u / .55, i == 2 and -1 or 1
                    local x, y = mix(i == 2 and -20 or 328, CX[i], inq(s) * .4 + s * .6), mix(-10, CY, s)
                    g:put(TAIL, x + way * 26, y - 10, 96, 9, atan2(-26, way * 70), WHITE, 1)
                    g:halo(x, y, 14, WHITE, 1)
                end
            end
        end,
        icon = function(c, p, a, b)
            local n = 6
            local z = 78 / n
            for side = 1, 2 do
                local id, q = side == 1 and a or b, side == 1 and seg(p, 0, .5) or seg(p, .4, .95)
                if side == 1 and p < .5 or side == 2 and p > .4 then
                    for j = 0, n - 1 do
                        for h = 0, n - 1 do
                            local x, y, d = (h - 2.5) * z, (j - 2.5) * z, (h * 7 + j * 13) % 17 / 17
                            local v = seg(q, d * .45, d * .45 + .55)
                            local e, turn = side == 1 and inq(v) or 1 - out(v), h * 2.3 + j * 1.7
                            if e < 1 then
                                local s = z * (1 - e) + .3
                                c:icon(ICON, id, x + cos(turn + e * 2) * e * 26 + x * e * .5, y + sin(turn + e * 2) * e * 26 + y * e * .5, s, s, 0, 1 - e * .7, h / n, (h + 1) / n, j / n, (j + 1) / n)
                            end
                        end
                    end
                end
            end
            c:put(GLOWM, 0, 0, 92, 92, 0, LILAC, bump(p, .3, .7) * .9)
        end,
        ready = function(c, r, now)
            local px, py
            for k = 0, 8 do -- a small constellation draws itself round the edge
                local a, d = -1.571 + k * TAU / 8, k % 2 == 0 and 46 or 52
                local x, y, q = cos(a) * d, sin(a) * d, seg(r, k * .06, k * .06 + .1)
                local fade = 1 - seg(r, .72, 1)
                if px and q > 0 then c:line(LINE, px, py, mix(px, x, q), mix(py, y, q), 1, PALE, fade) end
                if q > 0 and k < 8 then c:put(STAR, x, y, 26 + 16 * bump(r, k * .06, k * .06 + .3), 26 + 16 * bump(r, k * .06, k * .06 + .3), 0, WHITE, fade) end
                px, py = x, y
            end
            c:halo(0, 0, 54, LILAC, bump(r, .4, 1) * .8)
        end,
        over = function(c, p, u)
            local q = seg(u, .5, 1)
            if u >= 1 or q <= 0 then return end
            c:halo(0, 0, 30 + out(q) * 56, PALE, 1 - q)
            c:put(STAR, 0, 0, 90 + out(q) * 110, 90 + out(q) * 110, q * .3, WHITE, 1 - q)
        end })
end

---------------------------------------------------------------- 5  Escapement
do
    local W = {}
    for k, w in ipairs({ { 64, 88, 46, 1, 1 }, { 244, 88, 46, 1, 1 }, { 154, 40, 38, 2, -1 }, { 154, 178, 52, 1, -1 }, { 30, 222, 40, 2, 1 }, { 282, 226, 34, 2, 1 }, { 96, 262, 26, 3, -1 } }) do
        local base = ({ 46, 38, 26 })[w[4]]
        W[k] = { w[1], w[2], w[3], w[5], B("L_esca_g" .. w[4], 1, { masked = true }), (base + 6) / base }
    end
    local BLADE, ROSE, RUBY, GLINT, WARM = B("L_esca_blade", 3, { masked = true }), H"d8a88c", H"a33a4a", H"ffc9c9", H"ffc8a0"
    local boost, last = 0, 0
    Theme("esca", { dur = 1.5, udur = 1.5, idle = 30,
        live = function(g, st, now)
            Ground(g, st, M.themes.esca)
            local run = Busy(st)
            boost, last = boost + cl(now - last, 0, .1) * run * 5.2, now
            local s = floor(now)
            local turn = (s + back((now - s) * 5)) * .0873 + boost
            for _, w in ipairs(W) do
                if w[2] - w[3] < st.y1 then g:put(w[5], w[1], w[2], w[3] * 2 * w[6], w[3] * 2 * w[6], turn * w[4] * 46 / w[3], ROSE, .24 + .46 * run) end
            end
            for _, at in ipairs({ { 30, 60 }, { 278, 60 }, { 154, 139 }, { 30, 258 }, { 278, 258 } }) do
                if at[2] < st.y1 - 3 then
                    g:dot(at[1], at[2], 2.3, RUBY, .8)
                    g:dot(at[1] - .7, at[2] - .8, .7, GLINT, .8)
                end
            end
        end,
        icon = function(c, p, a, b)
            local k = p < .5 and sm(seg(p, 0, .4)) or 1 - sm(seg(p, .55, .95))
            c:whole(p < .5 and a or b)
            if k <= .002 then return end
            for n = 0, 8 do
                local q = n * TAU / 9 + k * 1.1
                c:put(BLADE, cos(q) * (1 - k) * 46, sin(q) * (1 - k) * 46, 152, 152, q)
            end
        end,
        ready = function(c, r, now)
            local hand = out(seg(r, 0, .75)) * 24
            for k = 0, 23 do -- one fast turn of the seconds
                local lit = hand > k and 1 or 0
                local a = -1.571 + k * TAU / 24
                c:line(LINE, cos(a) * 43, sin(a) * 43, cos(a) * (k % 6 == 0 and 53 or 49), sin(a) * (k % 6 == 0 and 53 or 49), k % 6 == 0 and 2 or 1.2, WARM, lit * (1 - seg(r, .7, 1)))
            end
            local a = -1.571 + hand * TAU / 24
            c:line(LINE, cos(a) * 30, sin(a) * 30, cos(a) * 55, sin(a) * 55, 1.6, WHITE, 1 - seg(r, .7, 1))
            c:halo(0, 0, 52, WARM, bump(r, .55, 1) * .8)
        end,
        over = function(c, p, u)
            if u >= 1 then return end
            c:halo(0, 0, 60, WARM, bump(u, 0, .5) * .8)
            for k = 0, 23 do
                local a, r = k * TAU / 24 + u * 2, 44 + out(u) * 22
                c:line(LINE, cos(a) * r, sin(a) * r, cos(a + .05) * (r + 6), sin(a + .05) * (r + 6), 1.1, GLINT, (1 - u) * .9)
            end
        end })
end

---------------------------------------------------------------- 6  Tumbler
do
    local RING = { B("L_tumb_r1", 2), B("L_tumb_r2", 2), B("L_tumb_r3", 2) }
    local PIN, COIL = B("L_tumb_pin", 2, { masked = true }), B("L_tumb_coil", 1, { masked = true })
    local DOOR, DOOR2 = B("L_tumb_door", 2, { masked = true }), B("L_tumb_door", 2, { masked = true })
    local HOLE, KEY = B("L_tumb_key", 3, { masked = true }), B("L_tumb_key", 5)
    local GOLD, GLEAM, CATCH = H"d9b65e", H"ffe7a6", { .34, .52, .7 }
    Theme("tumb", { dur = 1.9, udur = 1.5, idle = 12,
        live = function(g, st)
            Ground(g, st, M.themes.tumb)
            if st.y1 < 200 then return end
            for k = 0, 12 do
                local x, lift, hot = 20 + k * 22.3, 6 * sin(k * 1.9) + 3, 0
                for i = 1, 2 do
                    local p, u, d = st.p[i], st.u[i], abs(x - CX[i])
                    if p < 1 then
                        local s = seg(p, d / 420, d / 420 + .4)
                        lift = mix(lift, mix(26 * abs(sin(s * 9 + k)) * (1 - s), 0, s), bump(p, 0, 1.0001))
                        hot = max(hot, bump(p, .1, .9) * .6)
                    end
                    if u < 1 then
                        local w = exp(-((d - u * 260) / 26) ^ 2)
                        lift, hot = lift - 22 * w, max(hot, w)
                    end
                end
                local y = 222 + lift
                g:put(COIL, x, (268 + y + 15) / 2, 10, max(2, 268 - y - 15), 0, WHITE, .11 + .55 * hot)
                g:put(PIN, x, y - 2, 10, 40, 0, WHITE, .14 + .6 * hot)
            end
        end,
        icon = function(c, p, a, b)
            c:whole(p < .3 and a or b)
            local d = p < .3 and inq(seg(p, 0, .18)) or 1 - sm(seg(p, .72, .97))
            if d <= 0 then return end
            c:put(DOOR, 20 + (1 - d) * 36, 0, 40, 80)
            c:put(DOOR2, -20 - (1 - d) * 36, 0, 40, 80, pi)
            if d > .96 then
                c:put(HOLE, 0, 0, 40, 40, 0, { .03, .027, .04 })
                c:put(RINGS[1][4], 0, 0, 27, 27, 0, GOLD, .9)
            end
        end,
        rim = function(c, p, u)
            for k, way in ipairs({ 1, -1, 1 }) do
                local e = p < 1 and sm(seg(p, .04, CATCH[k])) or 1
                local hot = p < 1 and bump(p, CATCH[k] - .02, CATCH[k] + .22) or 0
                c:put(RING[k], 0, 0, 102.96, 102.96, (1 - e) * way * (3.9 + k * 1.3) + (u < 1 and (1 - out(u)) * (k - 2) * 1.2 or 0))
                if hot > 0 then c:ring(0, 0, 31.6 + k * 4, GLEAM, hot) end
            end
            c:put(BOX, 0, -40 - (p < 1 and 1 - seg(p, .7, .78) or 0) * 4, 2.8, 13, 0, GOLD)
        end,
        ready = function(c, r, now)
            for k = 0, 2 do -- click, click, click
                local q = seg(r, k * .2, k * .2 + .42)
                if q > 0 then c:ring(0, 0, 35.6 + k * 4, GLEAM, 1 - q) end
                c:halo(0, 0, 52, GOLD, bump(r, k * .2, k * .2 + .3) * .5)
            end
            c:put(KEY, 0, 0, 44, 44, sm(seg(r, .45, .7)) * 1.571, GLEAM, bump(r, .2, 1))
        end,
        over = function(c, p, u)
            for k = 1, 3 do if p < 1 then c:halo(0, 0, 58, GOLD, bump(p, CATCH[k] - .02, CATCH[k] + .2) * .35) end end
            if u >= 1 then return end
            c:halo(0, 0, 66, GOLD, bump(u, .1, 1) * .8)
            c:put(KEY, 0, 0, 66, 66, sm(seg(u, .05, .4)) * 1.571, GLEAM, 1 - seg(u, .55, 1))
        end })
end

---------------------------------------------------------------- 7  Silk
do
    local WEB, WEB2 = B("L_silk_web", 1, { masked = true }), B("L_silk_web", 1, { masked = true, flip = true })
    local WRAP = B("L_silk_wrap", 2, { masked = true, cut = true })
    local PALE, DEW, LILAC = H"f4edff", {}, H"e0d0ff"
    for k = 1, 22 do DEW[k] = { rr(14, 294), rr(20, 262), rr(0, 9) } end
    Theme("silk", { dur = 2, udur = 1.9, idle = 24,
        live = function(g, st, now)
            local sx, sy, a = sin(now * .8) * .4, cos(now * .7) * .4, 1
            for i = 1, 2 do
                local t = now - st.at[i] -- plucked: the web rings for a while
                if t > 0 and t < 3 then
                    sx, sy = sx + st.hard[i] * exp(-t * 1.9) * sin(t * 24), sy + st.hard[i] * exp(-t * 1.9) * cos(t * 21)
                end
            end
            local quake = min(1, abs(sx) + abs(sy))
            g:put(WEB, 154 + sx, 138 + sy, 308, 276, 0, WHITE, a)
            g:put(WEB, 154 - sx, 138 - sy, 308, 276, 0, WHITE, quake)
            if st.y1 > 277 then g:put(WEB2, 154 + sx, 414 + sy, 308, 276, 0, WHITE, a) end
            for _, d in ipairs(DEW) do
                if d[2] < st.y1 and d[2] > st.y0 then g:dot(d[1] + sx, d[2] + sy, .9, WHITE, .3 + .35 * sin(now * 1.1 + d[3])) end
            end
            for i = 1, 2 do
                local p, u = st.p[i], st.u[i]
                if p < 1 then
                    for k = 0, 11 do
                        local q, s, e = k * TAU / 12 + .3, out(seg(p, k * .01, .16 + k * .01)), seg(p, .66, .84)
                        local fx, fy = cl(CX[i] + cos(q) * 420, st.x0 + 8, st.x1 - 8), cl(CY + sin(q) * 420, st.y0 + 3, st.y1 - 3)
                        local ex, ey = CX[i] + cos(q + .9) * 37, CY + sin(q + .9) * 37
                        local x, y = mix(mix(fx, ex, s), fx, e), mix(mix(fy, ey, s), fy, e)
                        local mx, my = (fx + x) / 2 + sin(q) * e * 26, (fy + y) / 2 + cos(q) * e * 20 + e * 20
                        my = min(my, st.y1 - 4)
                        g:line(LINE, fx, fy, mx, my, 1, PALE, .75 * (1 - e))
                        g:line(LINE, mx, my, x, y, 1, PALE, .75 * (1 - e))
                    end
                end
                if u < .8 then
                    for k = 0, 7 do
                        local a2, q = k * TAU / 8, out(u / .8)
                        local x, y = CX[i] + cos(a2) * (38 + q * 170), CY + sin(a2) * (38 + q * 150)
                        if x > st.x0 and x < st.x1 and y > st.y0 and y < st.y1 then
                            g:halo(x, y, 11, LILAC, 1 - u)
                            g:dot(x, y, 1.3, WHITE, 1 - u)
                        end
                    end
                end
            end
        end,
        icon = function(c, p, a, b, i)
            local k, o = seg(p, .14, .5), seg(p, .6, .86)
            c:whole(p < .52 and a or b)
            if k <= 0 or o >= 1 then return end
            -- wound on from four sides, then pulled apart
            for n = 0, 3 do
                local s = sm(seg(k, n * .2, n * .2 + .4))
                if s > 0 then
                    local q = n * pi / 4 + i
                    local off = inq(o) * 50
                    local t = c:put(WRAP, cos(q) * off, sin(q) * off, 112, 112, q, WHITE, (1 - o) * .98)
                    c:cut(t, "F_band", cos(q) * off, sin(q) * off, 120, 120 * s + 30 * s, q)
                end
            end
        end,
        ready = function(c, r, now)
            for k = 0, 9 do -- threads plucked round the edge, each letting go a bead
                local a, q = k * TAU / 10, seg(r, k * .035, .6 + k * .04)
                local sway = sin(now * 40 + k) * 3 * (1 - q)
                c:line(LINE, cos(a) * 39, sin(a) * 39, cos(a) * 62 - sin(a) * sway, sin(a) * 62 + cos(a) * sway, .9, PALE, 1 - q)
                local d = 39 + out(q) * 24
                c:halo(cos(a) * d, sin(a) * d, 8, LILAC, 1 - q)
                c:dot(cos(a) * d, sin(a) * d, 1.3, WHITE, 1 - q)
            end
        end,
        over = function(c, p, u)
            if u < 1 then c:halo(0, 0, 64, LILAC, bump(u, 0, .5) * .8) end
            if p > .6 and p < 1 then
                local q = seg(p, .62, 1)
                for k = 0, 15 do
                    local a, r = k * .393 + .2, 38 + out(q) * 26
                    c:line(LINE, cos(a) * r, sin(a) * r + q * q * 14, cos(a + .22) * (r + 3), sin(a + .22) * (r + 3) + q * q * 22, .9, PALE, (1 - q) * .9)
                end
            end
        end })
end

---------------------------------------------------------------- 8  Alembic
do
    local LIQ = B("L_alem_liq", 2, { masked = true })
    local BUB, VENOM, PALE, FIZZ = {}, H"b8f04a", H"e4ffb0", H"efffbc"
    for k = 1, 16 do BUB[k] = { rr(-30, 30), rr(0, 1), rr(1, 2.8), rr(.5, 1.2) } end
    local function Liquid(c, level, now, i, a)
        if level <= .01 then return end
        local y = 39 - level * 80
        c:put(LIQ, (now * 22 + i * 20) % 80 - 40, y + 39, 160, 90, 0, WHITE, a)
        for _, b in ipairs(BUB) do
            local at = 40 - (now * b[4] * .5 + b[2]) % 1 * 80
            if at > y + 3 then c:put(RINGS[1][4], b[1] + sin(now * 3 + b[2] * 9) * 1.5, at, b[3] * 2, b[3] * 2, 0, FIZZ, .7 * a) end
        end
    end
    -- the pipe: down the left side, along the bottom, up the right
    local function Along(f, low)
        local P, far = { 64, 127, 64, 131.5, 10, 131.5, 10, low, 298, low, 298, 131.5, 244, 131.5, 244, 127 }, 0
        for k = 1, 13, 2 do far = far + abs(P[k + 2] - P[k]) + abs(P[k + 3] - P[k + 1]) end
        local d = f * far
        for k = 1, 13, 2 do
            local l = abs(P[k + 2] - P[k]) + abs(P[k + 3] - P[k + 1])
            if d <= l then return mix(P[k], P[k + 2], d / l), mix(P[k + 1], P[k + 3], d / l) end
            d = d - l
        end
        return 244, 127
    end
    local flow, last = 0, 0
    Theme("alem", { dur = 1.9, udur = 1.5, idle = 30,
        live = function(g, st, now)
            local run = Busy(st)
            flow, last = flow + cl(now - last, 0, .1) * (.02 + run * .28), now
            local low = st.y1 - 14
            if st.y1 < 200 then -- folded: a short pipe straight across
                for k = 0, 4 do
                    local f = (flow * 2 + k / 5) % 1
                    g:halo(mix(64, 244, f), 131, 9, VENOM, (.3 + .5 * run) * bump(f, 0, 1))
                end
                return
            end
            for k = 0, 11 do
                local x, y = Along((flow + k / 12) % 1, low)
                g:dot(x, y, 1.2, VENOM, .35 + .5 * run)
                if k % 2 == 0 then g:halo(x, y, 9, VENOM, .4 + .5 * run) end
            end
        end,
        icon = function(c, p, a, b, i, now)
            c:whole(p < .47 and a or b)
            Liquid(c, sm(seg(p, 0, .42)) * 1.08 * (1 - sm(seg(p, .5, .96))), now, i, .96)
        end,
        cool = function(c, f, now, i, u)
            c:put(SHADE, 0, 0, 80, 80, 0, DARK, .66)
            Liquid(c, (u < .45 and 1 - sm(u / .45) or 1 - f) * .98, now, i, .55)
        end,
        ready = function(c, r, now)
            for k = 0, 12 do -- it fizzes over
                local q = seg(r, k % 5 * .07, .55 + k % 5 * .1)
                if q > 0 then c:ring(-30 + k * 5 + sin(now * 6 + k) * 2, 30 - out(q) * 86, 1.8 + k % 4 * 1.1 + (q > .85 and 2 or 0), PALE, bump(q, 0, 1.0001)) end
            end
            c:halo(0, 0, 60, VENOM, bump(r, 0, 1) * .7)
        end,
        over = function(c, p, u)
            if u >= 1 then return end
            c:halo(0, 0, 70, VENOM, bump(u, 0, .5) * .9)
            for k = 0, 17 do
                local q, a = seg(u, k % 6 * .05, .6 + k % 6 * .07), -1.571 + (k - 9) * .12
                if q > 0 then c:ring(cos(a) * 34 + sin(k * 3 + u * 7) * 4, sin(a) * 34 - out(q) * (26 + k % 5 * 6), 1.4 + k % 4 * .9 + (q > .85 and 2 or 0), PALE, (1 - q) * .95) end
            end
            for k = 0, 4 do
                local q = seg(u, .1 + k * .06, 1)
                c:halo((k - 2) * 11 + sin(u * 5 + k) * 6, -34 - q * 36, 14 + q * 16, VENOM, bump(q, 0, 1.0001) * .3)
            end
        end })
end

---------------------------------------------------------------- 9  Gambit
do
    local BACK, FLYBACK = B("L_gamb_back", 2), B("L_gamb_back", 4)
    local FACE, EDGE, FLYFACE, FLYEDGE = B(nil, 2, { cut = true }), B("Fgamb_rim", 3), B(nil, 4, { cut = true }), B("Fgamb_rim", 5)
    local PIP, COLORS, CREAM = { [0] = B("L_pip0", 4), B("L_pip1", 4), B("L_pip2", 4) }, { [0] = H"e8596a", H"f6d58c" }, H"ffcf7a"
    Theme("gamb", { dur = 1.5, udur = 2, idle = 2, bare = true,
        live = function(g, st)
            Ground(g, st, M.themes.gamb)
            for i = 1, 2 do
                local p, u = st.p[i], st.u[i]
                if p < .5 and st.old[i] then -- the old card slides off the table
                    local q, way = out(p / .5), i == 2 and 1 or -1
                    local x, y, a = mix(CX[i], i == 2 and 320 or -12, q), mix(CY, CY - 40, q), (1 - q * .6) * (1 - seg(q, .8, 1))
                    g:cut(g:icon(FLYFACE, st.old[i], x, y, 78, 78, way * q * 2.2, a), "Fgamb_mask", x, y, 78, 78, way * q * 2.2)
                    g:put(FLYEDGE, x, y, 102.96, 102.96, way * q * 2.2, WHITE, a)
                end
                if u < 1 then -- a winning hand
                    local f = sm(seg(u, 0, .28)) * (1 - sm(seg(u, .68, 1)))
                    for k = -2, 2 do
                        local a = k * .42 * f
                        g:put(FLYBACK, CX[i] + sin(a) * (34 + f * 17), CY + 34 - cos(a) * (34 + f * 17), 78, 78, a)
                    end
                end
            end
        end,
        icon = function(c, p, a, b, i)
            local d, f = out(seg(p, .05, .5)), seg(p, .45, .85)
            local face, lift, x = cos(f * pi), 1 + sin(f * pi) * .12, mix(70, 0, d)
            local turn, w = (1 - d) * (i == 2 and -1.3 or 1.3), (abs(face) + .015) * lift
            if face > 0 then c:put(BACK, x, 0, 78 * w, 78 * lift, turn, WHITE, seg(p, .04, .2))
            else
                c:cut(c:icon(FACE, b, x, 0, 78 * w, 78 * lift, turn), "Fgamb_mask", x, 0, 78 * w, 78 * lift, turn)
                c:put(EDGE, x, 0, 102.96 * w, 102.96 * lift, turn)
            end
        end,
        rim = function(c, p, u, i, now, st)
            if p < 1 then return end
            local suit = (st.new[i] or 0) % 3
            for s = -1, 1, 2 do
                c:put(DOT, s * 23, s * 31, 14, 14, 0, { .04, .03, .035 }, .85)
                c:put(PIP[suit], s * 23, s * 31, 9, 9, s == 1 and pi or 0, COLORS[suit == 1 and 0 or 1])
            end
        end,
        ready = function(c, r, now)
            for k = 0, 3 do -- a suit turned up at each corner
                local q = seg(r, k * .1, .55 + k * .1)
                local x, y = (k % 2 == 0 and -1 or 1) * (36 + out(q) * 12), (k < 2 and -1 or 1) * (40 + out(q) * 10)
                local s = 17 * back(seg(q, 0, .5))
                c:halo(x, y, 14, CREAM, bump(q, 0, 1.0001) * .7)
                c:put(PIP[k % 3], x, y, s * max(.1, abs(cos(q * 7))), s, 0, COLORS[k % 2], bump(q, 0, 1.0001))
            end
            c:halo(0, 0, 58, CREAM, bump(r, .2, 1) * .5)
        end,
        over = function(c, p, u)
            if u >= 1 then return end
            c:halo(0, 0, 66, CREAM, bump(u, 0, .5) * .7)
            for k = 0, 15 do
                local q, a = seg(u, .12 + k % 4 * .05, 1), k * .393 + .1
                if q > 0 then c:put(PIP[k % 3], cos(a) * (40 + out(q) * 40), sin(a) * (40 + out(q) * 40) + q * q * 18, 9, 9, q * 5 + k, COLORS[k % 2], 1 - q) end
            end
        end })
end

---------------------------------------------------------------- 10  Obsidian
do
    local F, MESH, MESH2 = {}, Pair("L_obsi_mesh", 4, { add = true })
    for k = 0, 3 do F[k] = { Pair("L_obsi_f" .. k, 1, { add = k % 2 == 0 or nil }) } end
    local HUE = { [0] = H"5abeff", H"9678ff", H"ff78be", H"6ee6c8" }
    local V, TRI = { { -41, -41 }, { -9, -41 }, { 17, -41 }, { 41, -41 }, { -41, -6 }, { -15, 3 }, { 12, -5 }, { 41, 5 }, { -41, 41 }, { -5, 41 }, { 20, 41 }, { 41, 41 } }, {}
    for j = 0, 1 do
        for i = 0, 2 do
            local a = j * 4 + i + 1
            for _, f in ipairs((i + j) % 2 == 1 and { { a, a + 1, a + 5 }, { a, a + 5, a + 4 } } or { { a, a + 1, a + 4 }, { a + 1, a + 5, a + 4 } }) do
                TRI[#TRI + 1] = { (V[f[1]][1] + V[f[2]][1] + V[f[3]][1]) / 3, (V[f[1]][2] + V[f[2]][2] + V[f[3]][2]) / 3 }
            end
        end
    end
    local FLASH, CHIP, PALE = B("white", 2, { masked = true, cut = true }), B("L_crea_bit", 4), H"bfe0ff"
    Theme("obsi", { dur = 1.7, udur = 1.7, idle = 24,
        live = function(g, st, now)
            Ground(g, st, M.themes.obsi)
            -- a light that wanders over the glass
            local lx, ly = 154 + cos(now * .35) * 130, 100 + sin(now * .27) * 90
            for k = 0, 3 do
                Through(g, st, F[k][1], F[k][2], "L_soft", lx + cos(k * 1.6) * 30, ly + sin(k * 1.6) * 30, 300, PALE, .07 + .05 * sin(now * .9 + k * 1.6))
            end
            for i = 1, 2 do
                local p, u = st.p[i], st.u[i]
                if p < 1 then
                    for k = 0, 3 do Through(g, st, F[k][1], F[k][2], "L_band", CX[i], CY, max(8, p * 330 - k * 13) * 2.56, HUE[k], (1 - p * .7) * .85) end
                end
                if u < 1 then
                    for k = 0, 2 do Through(g, st, MESH, MESH2, "L_band", CX[i], CY, max(8, out(u) * 300 - k * 24) * 2.56, HUE[k], 1 - u) end
                end
            end
        end,
        icon = function(c, p, a, b)
            for k, t in ipairs(TRI) do
                local d = (t[1] + t[2] + 70) / 140 * .45
                local f = seg(p, .08 + d, .5 + d)
                local face = cos(f * pi)
                local s = max(.02, abs(face))
                local x = t[1] * (1 - s)
                c:cut(c:icon(ICONCUT, face > 0 and a or b, x, 0, 78 * s, 78), "L_tri" .. k, x, 0, 78 * s, 78)
                if f > 0 and f < 1 then c:cut(c:put(FLASH, x, 0, 78 * s, 78, 0, HUE[k % 4], (1 - s) * .95), "L_tri" .. k, x, 0, 78 * s, 78) end
            end
        end,
        ready = function(c, r, now)
            for k = 0, 5 do -- each edge flashes in its own color
                local a, q = -pi / 3 + k * TAU / 6, seg(r, k * .08, .4 + k * .1)
                local x1, y1, x2, y2 = cos(a - pi / 6) * 43, sin(a - pi / 6) * 43, cos(a + pi / 6) * 43, sin(a + pi / 6) * 43
                c:line(LINEADD, x1, y1, x2, y2, 3.4, HUE[k % 4], bump(q, 0, 1.0001))
                c:put(CHIP, cos(a) * (46 + out(q) * 16), sin(a) * (46 + out(q) * 16), 13, max(1, 13 * abs(cos(q * 8))), a + q * 3, HUE[(k + 1) % 4], bump(q, 0, 1.0001))
            end
            c:halo(0, 0, 54, PALE, bump(r, .3, 1) * .6)
        end,
        over = function(c, p, u)
            if u >= 1 then return end
            c:halo(0, 0, 64, PALE, bump(u, 0, .5) * .9)
            for k = 0, 11 do
                local q, a = seg(u, k % 3 * .04, .85), k * .524 + .2
                c:put(CHIP, cos(a) * (40 + out(q) * 34), sin(a) * (40 + out(q) * 34), 14, max(1, 14 * abs(cos(q * 9))), a + q * 4, HUE[k % 4], 1 - q)
            end
        end })
end

---------------------------------------------------------------- 11  Resonance
do
    local NOTE = { [0] = { 3, 5 }, { 4, 7 }, { 2, 5 }, { 5, 8 } }
    local SAND, FLIP, N = {}, {}, {}
    for k = 0, 3 do SAND[k], FLIP[k] = B("L_reso_s" .. k, 1, { masked = true }), B("L_reso_s" .. k, 1, { masked = true, flip = true }) end
    for k = 1, 190 do N[k] = { rr(0, 308), rr(0, 276), rr(.7, 1.3) } end
    local GRAIN, WOB, WARM, DUST = B("white", 3, { masked = true }), B("L_reso_w", 4), H"ffe2a6", H"f3dfae"
    local note, old, shake, last = 0, 0, 0, 0
    Theme("reso", { dur = 1.6, udur = 1.8, idle = 10,
        struck = function(st, i, used) old, note, shake, st.hit = note, (note + (used and 2 or 1)) % 4, used and 1.7 or 1, used and i or nil end,
        live = function(g, st, now)
            local dt = cl(now - last, 0, .05)
            last, shake = now, max(0, shake - dt * .9)
            local calm = 1 - cl(shake * 1.6)
            g:put(SAND[note], 154, 138, 308, 276, 0, WHITE, .2 + .8 * calm)
            if st.y1 > 277 then g:put(FLIP[note], 154, 414, 308, 276, 0, WHITE, .2 + .8 * calm) end
            if shake <= 0 then return end
            g:put(SAND[old], 154 + sin(now * 80) * 1.2, 138, 308, 276, 0, WHITE, cl(shake * 2 - 1.1))
            -- loose grains running from the old lines to the new ones
            local a, b = NOTE[note][1], NOTE[note][2]
            for _, n in ipairs(N) do
                local u, v = n[1] / 308 * pi, n[2] / 276 * pi
                local f = cos(a * u) * cos(b * v) - cos(b * u) * cos(a * v)
                local gx = (-a * sin(a * u) * cos(b * v) + b * sin(b * u) * cos(a * v)) * f
                local gy = (-b * cos(a * u) * sin(b * v) + a * cos(b * u) * sin(a * v)) * f
                n[1], n[2] = n[1] - gx * 90 * dt + rr(-1, 1) * abs(f) * (1 + shake * 5), n[2] - gy * 90 * dt + rr(-1, 1) * abs(f) * (1 + shake * 5)
                if st.hit and shake > 1 then
                    local dx, dy = n[1] - CX[st.hit], n[2] - CY
                    local d = max(1, sqrt(dx * dx + dy * dy))
                    n[1], n[2] = n[1] + dx / d * (shake - 1) * 7, n[2] + dy / d * (shake - 1) * 7
                end
                if n[1] < 0 or n[1] > 308 or n[2] < 0 or n[2] > 276 then n[1], n[2] = rr(0, 308), rr(0, 276) end
                g:put(GRAIN, n[1], n[2], n[3], n[3], 0, DUST, cl(shake * 2.2) * .9)
            end
        end,
        icon = function(c, p, a, b, _, now)
            local am, id, n = bump(p, 0, 1.0001), p < .5 and a or b, 20
            for j = 0, n - 1 do
                local off = sin(j * .95 + now * 46) * am * am * 17 * (j % 2 == 1 and 1 or -1) * (.4 + .6 * sin(j / n * pi))
                c:icon(ICON, id, off, -39 + (j + .5) * 78 / n, 78, 78 / n + .2, 0, 1 - am * .25, 0, 1, j / n, (j + 1) / n)
            end
            c:put(GLOWM, 0, 0, 88, 88, 0, WARM, bump(p, .32, .68) * .8)
        end,
        ready = function(c, r, now)
            for k = 0, 2 do -- it hums
                local q = seg(r, k * .14, .66 + k * .17)
                local size = 84 + out(q) * 44 + sin(now * 60 + k) * 2 * (1 - q)
                if q > 0 then c:put(WOB, 0, 0, size, size, k * .35, WARM, 1 - q) end
            end
            c:halo(0, 0, 56, WARM, bump(r, 0, .8) * (.5 + .2 * sin(now * 50)))
        end,
        over = function(c, p, u, i, now)
            local e = p < 1 and p or u
            if e >= 1 then return end
            for k = 0, 5 do
                local r = 41 + (e * 1.5 + k / 6) % 1 * 46
                c:put(WOB, 0, 0, r * 2.2, r * 2.2, sin(now * 20 + k) * .05 + k, WARM, (1 - e) * (1 - (r - 41) / 46) * .9)
            end
            if u < 1 then c:halo(0, 0, 70, WARM, (1 - u) ^ 2 * .9) end
        end })
end

---------------------------------------------------------------- 12  Departures
do
    local FLAP, AMBER, CREAM = B("white", 1, { masked = true }), H"ffc83a", H"fff3c4"
    local SHOW = B(nil, 1, { masked = true })
    Theme("depa", { dur = 1.7, udur = 1.6, idle = 2,
        cool = function(c, f)
            for k = 0, 11 do
                local v = seg(1 - f, k / 12, (k + 1) / 12)
                if v < 1 then c:put(SHADE, 0, -37 + (k + (1 - v) / 2) * 74 / 12, 76, 74 / 12 * (1 - v), 0, DARK, .78) end
            end
        end,
        live = function(g, st)
            Ground(g, st, M.themes.depa)
            if Busy(st) <= 0 then return end
            -- a wave of flaps, turning over as it passes
            for j = 0, floor(st.y1 / 23) do
                for i = 0, 13 do
                    local x, y, h = i * 22 + 11, j * 23 + 11, 0
                    for n = 1, 2 do
                        local d = sqrt((x - CX[n]) ^ 2 + (y - CY) ^ 2)
                        if st.p[n] < 1 then h = max(h, 1 - abs(d - st.p[n] * 300) / 42) end
                        if st.u[n] < 1 then h = max(h, 1 - abs(d - st.u[n] * 340) / 42) end
                    end
                    if h > .03 and y > st.y0 then
                        local k = abs(cos(h * pi))
                        g:put(FLAP, x, y, 20, 21, 0, BLACK, .6)
                        g:put(FLAP, x, y - 5 * k - .4, 20, 10 * k, 0, WHITE, .1 + h * .26)
                        g:put(FLAP, x, y + 5 * k + .6, 20, 10 * k, 0, WHITE, .07 + h * .2)
                        if h > .2 then g:put(FLAP, x, y - 10 * k - .4, 20, .9, 0, AMBER, h * .8) end
                    end
                end
            end
        end,
        icon = function(c, p, a, b, _, _, st)
            local n, z = 3, 74 / 3
            for j = 0, 2 do
                for h = 0, 2 do
                    local d, last = (h + j * .7) * .055, 4 + (h * 5 + j * 3) % 3
                    local q = seg(p, d, .62 + d) * last
                    local k = min(last - 1, floor(q))
                    local f = q >= last and 1 or q - k
                    local function At(v)
                        if v <= 0 then return a or b elseif v >= last then return b end
                        return st.bag[(v * 2 + h + j * 2) % #st.bag + 1] or b
                    end
                    local one, two = At(k), At(k + 1)
                    local x, y, l, t = -37 + (h + .5) * z, -37 + j * z, (2 + h * z) / 78, (2 + j * z) / 78
                    local half, s = z / 2, z / 78
                    c:icon(SHOW, two, x, y + half / 2, z, half, 0, 1, l, l + s, t, t + s / 2)
                    c:icon(SHOW, one, x, y + half * 1.5, z, half, 0, 1, l, l + s, t + s / 2, t + s)
                    if f < .5 then
                        local e = 1 - f * 2
                        c:icon(SHOW, one, x, y + half - half * e / 2, z, half * e, 0, 1, l, l + s, t, t + s / 2, { .4 + .6 * e, .4 + .6 * e, .4 + .6 * e })
                    else
                        local e = f * 2 - 1
                        c:icon(SHOW, two, x, y + half + half * e / 2, z, half * e, 0, 1, l, l + s, t + s / 2, t + s)
                    end
                end
            end
            for k = 1, 2 do
                c:put(BOXM, -37 + k * z, 0, 1.2, 76, 0, BLACK)
                c:put(BOXM, 0, -37 + k * z, 76, 1.2, 0, BLACK)
            end
        end,
        ready = function(c, r, now)
            for k = 0, 19 do -- the bulbs chase once round
                local s = k % 5 * 16 - 32
                local x, y = k < 5 and s or k < 10 and 43 or k < 15 and -s or -43, k < 5 and -43 or k < 10 and s or k < 15 and 43 or -s
                local near = exp(-((k / 20 * 1.1 - r * 1.3) / .12) ^ 2)
                c:dot(x, y, 1.8, AMBER, (.35 + near) * bump(r, 0, 1))
                c:halo(x, y, 10, AMBER, near)
            end
        end,
        over = function(c, p, u)
            if u >= 1 then return end
            local on = floor(u * 9) % 2 == 0
            for k = 0, 19 do
                local s = k % 5 * 16 - 32
                local x, y = k < 5 and s or k < 10 and 43 or k < 15 and -s or -43, k < 5 and -43 or k < 10 and s or k < 15 and 43 or -s
                local o = (k + floor(u * 30)) % 4 == 0
                c:dot(x, y, 1.8, o and CREAM or AMBER, (1 - u * .6) * ((o or on) and 1 or .35))
                if o then c:halo(x, y, 9, AMBER, 1 - u) end
            end
            c:halo(0, 0, 62, AMBER, (1 - u) * .5)
        end })
end

---------------------------------------------------------------- 13  Crease
do
    local LIGHT, LIGHT2 = Pair("L_crea_l", 1)
    local DEEP, DEEP2 = Pair("L_crea_d", 2)
    local DIA, CORNER, FLAP, SHADOW, BIT = B(nil, 1, { cut = true }), B(nil, 1, { cut = true }), B("L_crea_flap", 2), B("smoke", 0), B("L_crea_bit", 4)
    local CORAL = { [0] = H"d9604e", H"f09080", H"d9604e", H"f09080" }
    local BLUSH, PALE, ROSE = H"ffb8a8", H"ffe3dc", H"e8735f"
    Theme("crea", { dur = 1.8, udur = 1.6, idle = 2, bare = true,
        live = function(g, st)
            Ground(g, st, M.themes.crea)
            for i = 1, 2 do
                for from = 1, 2 do
                    local q = from == 1 and st.p[i] or st.u[i]
                    if q < 1 then
                        for k = 0, 2 do
                            local r = q * 350 - k * 52
                            if r > 4 then
                                Through(g, st, LIGHT, LIGHT2, "L_band", CX[i], CY, r * 2.56, WHITE, (1 - q) * .6)
                                Through(g, st, DEEP, DEEP2, "L_band", CX[i], CY, (r + 14) * 2.56, WHITE, (1 - q) * .9)
                            end
                        end
                    end
                end
            end
        end,
        icon = function(c, p, a, b, i)
            local f, id = p < .5 and sm(seg(p, 0, .4)) or 1 - sm(seg(p, .58, 1)), p < .5 and a or b
            local lift, way = bump(p, .05, .95), i == 2 and -1 or 1
            local turn = (sm(seg(p, .3, .7)) - (p >= .5 and 1 or 0)) * pi / 2 * way
            local s = 1 + lift * .1
            c:put(SHADOW, 0, 8 * lift, 96, 96, 0, BLACK, lift * .8)
            c:cut(c:icon(DIA, id, 0, 0, 78 * s, 78 * s, turn), "L_crea_dia", 0, 0, 78 * s, 78 * s, turn)
            for n = 0, 3 do
                local face = cos(cl(f * 1.36 - n * .12) * pi)
                if face > .02 then
                    c:cut(c:icon(CORNER, id, 0, 0, 78 * s, 78 * s, turn, 1, 0, 1, 0, 1, { .35 + .65 * face, .35 + .65 * face, .35 + .65 * face }), "L_crea_c" .. n, 0, 0, 78 * s, 78 * s, turn)
                elseif face < -.02 then -- folded over: the back of the paper, pointing at the middle
                    local q = turn + n * pi / 2
                    c:put(FLAP, cos(q - 2.356) * 26.2 * s, sin(q - 2.356) * 26.2 * s, 56 * s, 56 * s * -face, q - pi / 4, CORAL[n])
                end
            end
        end,
        ready = function(c, r, now)
            for k = 0, 3 do -- a paper crane's worth of folds, one from each side
                local a, q = k * pi / 2, seg(r, k * .07, .7 + k * .09)
                local d, flap = 46 + out(q) * 12, cos(q * 6)
                c:put(BIT, cos(a) * d, sin(a) * d, 30, max(1, 30 * abs(flap)), a + sin(q * 4) * .5, flap > 0 and PALE or ROSE, bump(q, 0, 1.0001))
                c:put(BIT, cos(a + pi / 4) * (d + 10), sin(a + pi / 4) * (d + 10), 20, max(1, 20 * abs(sin(q * 6))), a + pi / 4, ROSE, bump(q, 0, 1.0001) * .8)
            end
            c:halo(0, 0, 54, BLUSH, bump(r, 0, 1) * .5)
        end,
        over = function(c, p, u)
            if u >= 1 then return end
            c:halo(0, 0, 62, BLUSH, (1 - u) * .8)
            for k = 0, 11 do
                local q, a = out(seg(u, k % 3 * .05, 1)), k * .524 + .26
                local flap = cos(u * 13 + k)
                c:put(BIT, cos(a) * (42 + q * 48), sin(a) * (42 + q * 48) - q * 6, 22, max(1, 22 * abs(flap)), a + q * 3, flap > 0 and PALE or ROSE, 1 - q)
            end
        end })
end

---------------------------------------------------------------- 14  Loom
do
    local PAT, PAT2 = Pair("L_loom_pat", 1)
    local SHUTTLE, WEFT = B("L_loom_shut", 5), B("white", 2, { masked = true })
    local YARN, WARP, GOLD = { [0] = H"3fb6a8", H"e0a848", H"c8556a", H"5f7fd0" }, H"f6e3b4", H"ffd684"
    Theme("loom", { dur = 1.9, udur = 1.8, idle = 2,
        cool = function(c, f)
            local r = (1 - f) * 13
            for j = 0, 12 do
                local q = cl(r - j)
                if q < 1 then c:put(SHADE, (j % 2 == 1 and -1 or 1) * 38 * q, -37 + (j + .5) * 5.7, 76 * (1 - q), 5.8, 0, DARK, .75) end
            end
        end,
        live = function(g, st)
            Ground(g, st, M.themes.loom)
            for i = 1, 2 do
                for from = 1, 2 do
                    local q = from == 1 and st.p[i] or st.u[i]
                    if q < 1 then
                        for k = 0, 1 do
                            local r = q * (from == 1 and 430 or 520) - k * 60
                            if r > 6 then Through(g, st, PAT, PAT2, "L_dia", CX[i], CY, r * 2.56, WHITE, (1 - q * .6) * (1 - k * .4)) end
                        end
                    end
                end
                local p = st.p[i]
                if p < 1 then
                    local r = seg(p, .05, .95) * 13
                    local k = min(12, floor(r))
                    local way, y = k % 2 == 1 and -1 or 1, CY - 37 + k * 5.7 + 2.8
                    g:put(BOX, CX[i] + way * mix(-62, 62, sm(r - k)) / 2 - way * 31, y, abs(mix(-62, 62, sm(r - k)) + 62), 1.1, 0, YARN[k % 4], .85)
                end
            end
        end,
        icon = function(c, p, a, b)
            local r, z = seg(p, .05, .95) * 13, 5.7
            c:whole(a)
            for j = 0, 12 do
                local f = sm(cl(r - j))
                if f > 0 then
                    local right = j % 2 == 0
                    local w, y = 78 * f, -37 + (j + .5) * z
                    local x = right and -39 + w / 2 or 39 - w / 2
                    local l = (x - w / 2 + 39) / 78
                    c:icon(ICON, b, x, y, w, z + .2, 0, 1, l, l + f, (y - z / 2 + 39) / 78, (y + z / 2 + 39) / 78)
                    local fresh = cl(1 - (r - j - 1) / 1.6)
                    if fresh > 0 then
                        for k = 0, floor(w / 5) - 1 do
                            if (k + j) % 2 == 1 then c:put(WEFT, right and -36.5 + k * 5 or 36.5 - k * 5, y, 4.2, z - 1.4, 0, YARN[j % 4], fresh) end
                        end
                    end
                end
            end
            for k = 0, 14 do c:put(BOXM, -37 + k * 5.3, 0, .7, 80, 0, WARP, .55 * bump(p, 0, 1)) end
        end,
        ready = function(c, r, now)
            for k = 0, 31 do -- stitched round the edge in four colors
                local side, s = floor(k / 8), k % 8 * 10 - 35
                local x, y = side == 0 and s or side == 1 and 42 or side == 2 and -s or -42, side == 0 and -42 or side == 1 and s or side == 2 and 42 or -s
                local q = seg(r, k * .018, k * .018 + .08)
                if q > 0 then c:put(BOX, x, y, side % 2 == 0 and 7 * q or 3, side % 2 == 0 and 3 or 7 * q, 0, YARN[side], 1 - seg(r, .72, 1)) end
            end
            c:halo(0, 0, 54, GOLD, bump(r, .4, 1) * .6)
        end,
        over = function(c, p, u, _, now)
            if p < 1 then
                local r = seg(p, .05, .95) * 13
                local k = floor(r)
                if k < 13 then
                    local way = k % 2 == 1 and -1 or 1
                    c:put(SHUTTLE, way * mix(-62, 62, sm(r - k)), -37 + k * 5.7 + 2.8, 32, 16, way < 0 and pi or 0)
                end
            end
            if u >= 1 then return end
            c:halo(0, 0, 60, GOLD, (1 - u) * .8)
            for k = 0, 19 do
                local a, q = k * TAU / 20 + .1, out(seg(u, k % 4 * .04, .9))
                local r, bend = 40 + q * 34, a + .25 * sin(u * 9 + k)
                local x, y = cos(bend) * (r * .5 + 20), sin(bend) * (r * .5 + 20)
                c:line(LINE, cos(a) * 38, sin(a) * 38, x, y, 1.5, YARN[k % 4], 1 - q)
                c:line(LINE, x, y, cos(a) * r, sin(a) * r, 1.5, YARN[k % 4], 1 - q)
            end
        end })
end

---------------------------------------------------------------- 15  Invocation
do
    local OUTER, INNER = B("L_invo_b", 1, { masked = true }), B("L_invo_a", 1, { masked = true })
    local STARS, GLYPH, GLYPHFREE = B("L_invo_tri", 3, { masked = true }), {}, {}
    for k = 0, 15 do GLYPH[k], GLYPHFREE[k] = B("L_invo_gl", 4, { masked = true, glyph = k }), B("L_invo_gl", 5, { glyph = k }) end
    local BEAM = B("F_mote", 4, { masked = true, add = true })
    local SKY, PALE, BLUE = H"8cc4ff", H"e6f5ff", H"7cc0ff"
    local function Glyph(g, set, k, x, y, size, turn, c, a)
        k = k % 16
        local t = g:put(set[k], x, y, size, size, turn, c, a)
        if t and not t.zg then
            t.zg = true
            local l, top = k % 4 / 4, floor(k / 4) / 4
            t:SetTexCoord(l, l + .25, top, top + .25)
        end
    end
    local function Circle(g, x, y, f, turn, r, a)
        if a <= 0 then return end
        if f < .5 then
            g:arc(x, y, r, -1.571, -1.571 + TAU * seg(f, 0, .5), 1.3, SKY, a, 28)
        else g:ring(x, y, r, PALE, a) end
        g:ring(x, y, r * .8, SKY, a * seg(f, .1, .6))
        for k = 0, 15 do
            local q = seg(f, .2 + k / 32, .3 + k / 32)
            if q > 0 then
                local at = turn + k * TAU / 16
                Glyph(g, GLYPH, k, x + sin(at) * r * .9, y - cos(at) * r * .9, 9 + (1 - q) * 8, at, PALE, a * q)
            end
        end
        local q = seg(f, .35, .95)
        if q > 0 then g:put(STARS, x, y, r * 1.64 * (1.3 - .3 * out(q)), r * 1.64 * (1.3 - .3 * out(q)), -turn * 1.4, SKY, a * q) end
    end
    local turn, last = 0, 0
    Theme("invo", { dur = 2, udur = 1.8, idle = 20,
        live = function(g, st, now)
            local run = Busy(st)
            turn, last = turn + cl(now - last, 0, .1) * (.09 + run * 1.7), now
            g:put(INNER, 154, 138, 282, 282, turn, SKY, .24 + .08 * sin(now * .9) + run * .5)
            g:put(OUTER, 154, 138, 378, 378, -turn, SKY, .2 + .07 * sin(now * .7 + 2) + run * .5)
            for i = 1, 2 do
                local p, u = st.p[i], st.u[i]
                if p < 1 then
                    Circle(g, CX[i], CY, seg(p, 0, .6), now * 1.1, 60, 1 - seg(p, .78, 1))
                    local b = bump(p, .3, .82)
                    if b > 0 then
                        g:put(BEAM, CX[i], CY - 50, 74, 230, 0, PALE, b * .8)
                        for k = 0, 15 do
                            local q = (now * .9 + k * .37) % 1
                            g:dot(CX[i] + sin(k * 7.3) * 28, mix(CY + 36, 0, q), .9, WHITE, b * (1 - q))
                        end
                    end
                end
                if u < 1 then Circle(g, CX[i], CY, seg(u, 0, .3), now * 3, 52 + out(u) * 52, 1 - u) end
            end
        end,
        icon = function(c, p, a, b)
            local e = seg(p, .28, .56)
            local s = 39 - e * 82
            if p < .58 then
                c:rows(a, -39, s)
                if e > 0 then
                    for k = 0, 21 do c:put(DOTM, ((k * .618) % 1 - .5) * 74, s - (k * .37 + p * 6) % 1 * 22, 2.6, 2.6, 0, PALE, bump(e, 0, 1.0001)) end
                    c:put(BAND, 0, s, 80, 18, 0, WHITE, bump(e, 0, 1.0001))
                end
            end
            local d = seg(p, .58, .86)
            if d > 0 then
                local y = -40 + out(d) * 80
                c:rows(b, -39, y)
                c:put(BAND, 0, y, 80, 18, 0, WHITE, bump(d, 0, 1.0001))
            end
            c:put(GLOWM, 0, 0, 92, 92, 0, PALE, bump(p, .5, .72))
        end,
        ready = function(c, r, now)
            for k = 0, 7 do -- eight runes light in turn
                local a, q = k * TAU / 8 - .2 + r * .5, seg(r, k * .05, k * .05 + .14)
                local fade = 1 - seg(r, .7, 1)
                if q > 0 then
                    c:halo(sin(a) * 51, -cos(a) * 51, 12, BLUE, fade * .9)
                    Glyph(c, GLYPHFREE, k * 3 + 1, sin(a) * 51, -cos(a) * 51, 14 + (1 - q) * 14, a, PALE, fade * q)
                end
            end
            c:ring(0, 0, 41, PALE, bump(r, .3, 1))
        end,
        over = function(c, p, u, _, now)
            if u >= 1 then return end
            c:halo(0, 0, 76, BLUE, (1 - u) ^ 2)
            for k = 0, 9 do
                local q, a = seg(u, k * .03, .7 + k * .03), k * TAU / 10 + now * .6
                if q > 0 then
                    local x, y = cos(a) * (42 + out(q) * 36), sin(a) * (42 + out(q) * 36)
                    c:halo(x, y, 12, BLUE, (1 - q) * .8)
                    Glyph(c, GLYPHFREE, k * 5, x, y, 17, 0, PALE, 1 - q)
                end
            end
        end })
end

---------------------------------------------------------------- 16  Sandglass
do
    local WIND, GRAIN, WARM, SAND, PALE = B("white", 1, { masked = true }), B("white", 2, { masked = true }), H"ffc47a", H"ffdca4", H"ffe3b4"
    local HEAP, n, J = B("L_wave", 2, { masked = true }), 11, {}
    for k = 1, n * n do J[k] = { random(), rr(-1, 1) } end
    local DUNE = { [0] = 176, 206, 236 }
    local function Crumble(c, id, t, build)
        local z = 78 / n
        for j = 0, n - 1 do
            for i = 0, n - 1 do
                local h = J[j * n + i + 1]
                local q0 = (1 - j / n) * .42 + h[1] * .16
                local q = seg(build and 1 - t or t, q0, q0 + .42)
                if q < 1 then
                    local x, y, f = (i + .5 - n / 2) * z, (j + .5 - n / 2) * z, q * q
                    local s = q > 0 and z * (1 - q * .7) or z + .3
                    local k = f * .9
                    c:icon(ICON, id, x + h[2] * 7 * (1 - q) * q * 4 - x * .5 * f, y + f * (62 - y * .6), s, s, 0, 1, i / n, (i + 1) / n, j / n, (j + 1) / n)
                    if k > .05 then c:put(GRAIN, x + h[2] * 7 * (1 - q) * q * 4 - x * .5 * f, y + f * (62 - y * .6), s, s, 0, WARM, k) end
                end
            end
        end
    end
    Theme("sand", { dur = 2.1, udur = 1.9, idle = 30,
        cool = function(c, f, now)
            local y = 38 - (1 - f) * 78
            c:put(SHADE, 0, 0, 80, 80, 0, DARK, .7)
            c:put(HEAP, 10, y + 39, 190, 90, 0, WARM, .5)
            for k = 0, 8 do c:put(DOTM, sin(k * 5 + now * 9) * 1.2, mix(-38, y, (now * 1.6 + k / 9) % 1), 2, 2, 0, PALE, .9) end
        end,
        live = function(g, st, now)
            Ground(g, st, M.themes.sand)
            local gust = 0
            for i = 1, 2 do if st.u[i] < 1 then gust = max(gust, bump(st.u[i], 0, 1.0001)) end end
            if st.y1 > 200 then
                for k = 0, 50 + floor(gust * 130) do
                    local x, b = (k * 53.7 + now * (22 + k % 7 * 9 + gust * 420)) % 330 - 10, k % 3
                    local y = DUNE[b] + sin(x * .017 + b * 2.1 + .16) * 13 + sin(x * .041 + b) * 4 - k * 17 % 23 * (.3 + gust * 3.4) - sin(now * 2 + k) * 2
                    g:put(WIND, x, y, 2.4 + gust * 32, .9, 0, PALE, (.18 + .3 * (k * 7 % 10) / 10) * (1 + gust))
                end
            end
            for i = 1, 2 do
                local p = st.p[i]
                if p < 1 then
                    local f, far = bump(p, .12, .95), min(96, st.y1 - CY - 40)
                    for k = 0, 33 do
                        local q = (now * (1.3 + k % 5 * .14) + k * .137) % 1
                        if p > .52 then q = 1 - q end
                        g:dot(CX[i] + sin(k * 9.1) * (4 + q * 9), CY + 36 + q * far, .9, SAND, f * .85)
                    end
                    g:halo(CX[i], CY + 36 + far, 30, SAND, f * .5)
                end
            end
        end,
        icon = function(c, p, a, b)
            if p < .52 then Crumble(c, a, seg(p, 0, .52)) end
            if p > .5 then Crumble(c, b, seg(p, .5, 1), true) end
        end,
        ready = function(c, r, now)
            for k = 0, 43 do -- one turn of the wind
                local f = k / 44
                local a = -1.571 + (out(r) * 1.25 - f * .35) * TAU
                local d = 42 + sin(k * 9) * 4 + r * 8
                c:dot(cos(a) * d, sin(a) * d, .7 + k % 3 * .45, PALE, (1 - f) * bump(r, 0, 1))
            end
            c:halo(0, 0, 56, WARM, bump(r, .2, 1) * .6)
        end,
        over = function(c, p, u)
            if u >= 1 then return end
            c:halo(0, 0, 74, WARM, (1 - u) ^ 2)
            for k = 0, 47 do
                local q = out(seg(u, k % 6 * .03, 1))
                local a, r = k * 2.4 + q * 2.6, 38 + q * (20 + k % 9 * 5)
                c:dot(cos(a) * r, sin(a) * r, .7 + k % 3 * .45, PALE, 1 - q)
            end
        end })
end

---------------------------------------------------------------- 17  Phosphor
do
    local GREEN, MINT = H"6affb4", H"baffdc"
    local SCAN, TRACE, GRID = B(nil, 1, { masked = true, add = true }), B("white", 2, { line = true }), B("white", 1, { masked = true })
    local BOXFREE = B("white", 5, { add = true })
    local GUN, PULSE = { H"ff3060", H"30ff90", H"4080ff" }, B("Fphos_lit", 5)
    Theme("phos", { dur = 1.5, udur = 1.5, idle = 30, 
        cool = function(c, f)
            local y = -36 + 72 * (1 - f)
            c:put(SHADE, 0, y + 40, 80, 80, 0, DARK, .78)
            c:put(BOXM, 0, y, 80, 1.3, 0, GREEN, .9)
        end,
        live = function(g, st, now)
            for k = 1, 13 do g:put(GRID, k * 22, (st.y0 + st.y1) / 2, .6, st.y1 - st.y0, 0, GREEN, .09) end
            for k = 1, floor(st.y1 / 22) do if k * 22 > st.y0 then g:put(GRID, 154, k * 22, 308, .6, 0, GREEN, .09) end end
            local base = st.y1 > 200 and 214 or 125
            local size, px, py = st.y1 > 200 and 1 or .32
            for x = st.x0 + 2, st.x1 - 2, 3 do
                local y = sin(x * .05 + now * 3) * 3 + sin(x * .11 - now * 4.3) * 1.6
                for i = 1, 2 do
                    local p, u = st.p[i], st.u[i]
                    if p < 1 then y = y + sin(x * 1.1 + now * 60) * 20 * bump(p, 0, 1.0001) * exp(-((x - CX[i]) / 42) ^ 2) end
                    if u < 1 then
                        local d = x - CX[i] - (x > CX[i] and 1 or -1) * u * 330
                        y = y - 58 * (1 - u) * exp(-(d / 9) ^ 2) + 30 * (1 - u) * exp(-((d - 13) / 8) ^ 2)
                    end
                end
                local b = (x - now * 90) % 154
                if b < 18 then y = y - 17 * exp(-((b - 8) / 2.4) ^ 2) + 9 * exp(-((b - 13) / 2.2) ^ 2) end
                y = base + y * size
                if px then
                    g:line(TRACE, px, py, x, y, 4, GREEN, .16)
                    g:line(LINE, px, py, x, y, 1.3, GREEN, .9)
                end
                px, py = x, y
            end
        end,
        icon = function(c, p, a, b, i, now)
            local o, id = seg(p, .28, .44), p < .5 and a or b
            local sy = p < .5 and 1 - inq(o) * .985 or .015 + .985 * back(seg(p, .54, .72))
            local sx = p < .5 and 1 - inq(seg(p, .4, .5)) * .97 or .03 + .97 * out(seg(p, .5, .56))
            local g = p < .28 and seg(p, 0, .28) or p > .72 and 1 - seg(p, .72, .95) or 1
            local n, beat = 13, floor(now * 26)
            for k, color in ipairs(GUN) do
                for j = 0, n - 1 do
                    local r = sin(j * 12.9 + beat * 7.7 + i * 3)
                    local off = (abs(r) > .55 and r * 20 or r * 2) * g + (k - 2) * 5 * g
                    c:icon(SCAN, id, off * sx, (-39 + (j + .5) * 6) * sy, 78 * sx, max(.5, 6.1 * sy), 0, 1, 0, 1, j / n, (j + 1) / n, color)
                end
            end
            local br = bump(p, .3, .72)
            if br > 0 then
                c:put(BOXADD, 0, 0, 78 * sx, 78 * sy + 2, 0, MINT, br * .9 * (1 - min(1, sy)))
                c:put(GLOWM, 0, 0, 40 + 68 * sx, 40 + 68 * sx, 0, MINT, br * .8)
            end
        end,
        rim = function(c, p, u, _, now) c:put(BOXM, 0, now * 26 % 84 - 42, 72, 10, 0, MINT, .09) end,
        ready = function(c, r, now)
            for k = 0, 1 do
                local q = seg(r, k * .2, .6 + k * .3)
                if q > 0 then c:put(PULSE, 0, 0, 102.96 * (1.3 - out(q) * .3), 102.96 * (1.3 - out(q) * .3), 0, GREEN, bump(q, 0, 1.0001)) end
            end
            local y = mix(-44, 44, seg(r, .1, .8)) -- and the beam redraws it
            c:put(BOXFREE, 0, y, 84, 1.6, 0, MINT, bump(r, .1, .8))
            c:halo(0, y, 34, GREEN, bump(r, .1, .8) * .7)
        end,
        over = function(c, p, u)
            if u >= 1 then return end
            c:halo(0, 0, 70, GREEN, (1 - u) ^ 2)
            for k = 0, 3 do
                local q = seg(u, k * .1, .6 + k * .1)
                if q > 0 and q < 1 then c:put(PULSE, 0, 0, 102.96 * (1 + out(q) * .95), 102.96 * (1 + out(q) * .95), 0, MINT, (1 - q) * .55) end
            end
        end })
end

---------------------------------------------------------------- 18  Fuse
do
    local EMBER, GOLD, HOTW, ROPE, TWIST, SMOKE, FOG = H"ffb040", H"ffe09a", H"fff3d2", H"6d5638", H"b3956a", B("smoke", 4), { .42, .38, .35 }
    local BLAST = H"ffb24a"
    local CORD, CORD2 = B("white", 2, { line = true }), B("white", 3, { line = true })
    local function Spark(c, x, y, now, s)
        c:halo(x, y, 20 * s, EMBER, .95)
        c:halo(x, y, 7 * s, WHITE, 1)
        for k = 0, 8 do
            local a, l = sin(now * 31 + k * 4.7) * 4.1 + k, (5 + abs(sin(now * 47 + k * 9)) * 12) * s
            c:line(LINEADD, x + cos(a) * 3 * s, y + sin(a) * 3 * s, x + cos(a) * l, y + sin(a) * l, 1, GOLD, .9)
        end
    end
    -- once round the rope inside the panel's edge
    local function Loop(f, x0, y0, x1, y1)
        local w, h = x1 - x0, y1 - y0
        local d = f % 1 * 2 * (w + h)
        if d < w then return x0 + d, y0 elseif d < w + h then return x1, y0 + d - w elseif d < 2 * w + h then return x1 - (d - w - h), y1 end
        return x0, y1 - (d - 2 * w - h)
    end
    local function Boom(c, q, s)
        if q <= 0 or q >= 1 then return end
        c:halo(0, 0, (40 + out(q) * 80) * s, EMBER, min(1, (1 - q) ^ 2 * 1.3))
        c:ring(0, 0, (20 + out(q) * 78) * s, GOLD, (1 - q) ^ 1.5)
        for k = 0, 33 do
            local v, a = .5 + k * 37 % 50 / 50, k * 2.4
            local r = (14 + out(q) * 74 * v) * s
            local x, y = cos(a) * r, sin(a) * r + q * q * 34 * v
            c:line(LINEADD, x, y, cos(a) * (r - 8 * (1 - q) * v), y - sin(a) * 8 * (1 - q) * v - q * 3, 1.4, k % 3 == 0 and HOTW or BLAST, 1 - q)
        end
    end
    Theme("fuse", { dur = 1.9, udur = 1.5, idle = 30,
        shake = function(st, now)
            local d = 0
            for i = 1, 2 do
                local p, u = st.p[i], st.u[i]
                if u < .45 then d = max(d, (1 - u / .45) * 3.4) end
                if p > .5 and p < .68 then d = max(d, (1 - (p - .5) / .18) * 1.4) end
            end
            return sin(now * 71) * d, cos(now * 83) * d
        end,
        live = function(g, st, now)
            Ground(g, st, M.themes.fuse)
            if st.y1 > 200 then
                local f = now * .045
                for k = 1, 9 do
                    local x, y = Loop(f - k * .007, 12, 11.5, 296, st.y1 - 12)
                    g:halo(x, y, 4, EMBER, (1 - k / 10) * .5)
                end
                local x, y = Loop(f, 12, 11.5, 296, st.y1 - 12)
                Spark(g, x, y, now, .5)
            end
            for i = 1, 2 do
                local p = st.p[i]
                if p < .5 then
                    local s = inq(p / .5) * .3 + p / .5 * .7
                    local ax, ay = st.from[i][1], min(st.from[i][2], st.y1 - 6)
                    local bx, by, ex, ey = i == 2 and 296 or 12, (ay + CY + 40) / 2, CX[i] + (i == 2 and 28 or -28), CY + 26
                    local function At(t) local a = 1 - t return a * a * ax + 2 * a * t * bx + t * t * ex, a * a * ay + 2 * a * t * by + t * t * ey end
                    local px, py = At(s)
                    local fx, fy = px, py
                    for z = 1, 14 do
                        local x, y = At(mix(s, 1, z / 14))
                        g:line(CORD, px, py, x, y, 2.6, ROPE, 1)
                        g:line(CORD2, px, py, (px + x) / 2, (py + y) / 2, 1.5, TWIST, 1)
                        px, py = x, y
                    end
                    for z = 1, 9 do
                        local x, y = At(max(0, s - z * .035))
                        g:put(SMOKE, x + sin(z * 3 + now * 5) * 2, y - z * 1.2, 12 + z * 2, 12 + z * 2, z, FOG, .4 * (1 - z / 10))
                    end
                    Spark(g, fx, fy, now, 1)
                end
            end
        end,
        icon = function(c, p, a, b)
            c:whole(p < .56 and a or b)
            c:put(BOXM, 0, 0, 80, 80, 0, HOTW, bump(p, .48, .66))
        end,
        ready = function(c, r, now)
            local e = -1.571 + out(seg(r, 0, .7)) * TAU
            if r < .7 then
                for k = 1, 8 do c:halo(cos(e - k * .11) * 37.5, sin(e - k * .11) * 37.5, 7, EMBER, (1 - k / 9) * .7) end
                Spark(c, cos(e) * 37.5, sin(e) * 37.5, now, .75)
            end
            Boom(c, seg(r, .66, 1), .5)
        end,
        over = function(c, p, u, _, now, st, left)
            if left and left > 0 and p >= 1 then
                local e = -1.571 + TAU * (1 - left)
                Spark(c, cos(e) * 37.5, sin(e) * 37.5, now, .5)
            end
            Boom(c, seg(u, 0, .9), 1.1)
            Boom(c, seg(p, .5, .85), .62)
            local k = seg(p, .5, 1)
            if k > 0 and k < 1 then
                for n = 0, 12 do
                    local a, r = n * 2.4, 8 + out(k) * (18 + n % 5 * 8)
                    c:put(SMOKE, cos(a) * r, sin(a) * r - k * 26, 34 + k * 30, 34 + k * 30, n + k, FOG, .55 * (1 - k))
                end
            end
        end })
end

---------------------------------------------------------------- 19  Lantern
do
    local WALL, WALL2 = Pair("L_lant_wall", 1)
    local LAMP, WARM, PALE, FLAME, RAY = H"ffa846", H"ffcf7a", H"ffe3b0", B("L_lant_flame", 4, { masked = true }), B("L_ray", 5, { add = true })
    local FLAMEFREE = B("L_lant_flame", 5)
    local SMOKE, FOG, TINT = B("smoke", 3, { masked = true }), { .6, .56, .53 }, B("white", 2, { masked = true, cut = true })
    Theme("lant", { dur = 2, udur = 2, idle = 40,
        live = function(g, st, now)
            local lit, x, y = 1, 154 + sin(now * .9) * 86, 122 - abs(sin(now * .9)) * 16
            local function Light(lx, ly, r, a)
                if r < 2 or a <= .01 then return end
                Through(g, st, WALL, WALL2, "L_soft", lx, ly, r * 2, WHITE, a)
                g:halo(lx, ly, r * .9, LAMP, a * .3)
            end
            for i = 1, 2 do
                local p, u = st.p[i], st.u[i]
                if p < 1 then
                    lit = min(lit, 1 - sm(seg(p, 0, .2)) + sm(seg(p, .82, 1)))
                    Light(CX[i], CY, sm(seg(p, .42, .62)) * 118, 1 - sm(seg(p, .86, 1)))
                end
                if u < 1 then Light(CX[i], CY, 40 + out(u) * 330, 1 - sm(seg(u, .35, 1))) end
            end
            Light(x, y, 118 + sin(now * 13) * 1.6 + sin(now * 7.3) * 2.2, lit * .95)
            for k = 0, 19 do
                local q = (now * .07 + k * .113) % 1
                g:dot(x + sin(k * 7 + now * .4) * 70, y + 60 - q * 120, .8, PALE, bump(q, 0, 1.0001) * .5 * lit)
            end
        end,
        icon = function(c, p, a, b, _, now)
            local l = seg(p, .42, .72)
            if p < .42 then c:whole(a, 1 - sm(seg(p, 0, .2))) end
            if p > .16 and p < .5 then
                for k = 0, 6 do
                    local q = seg(p, .16 + k * .02, .5)
                    c:put(SMOKE, sin(q * 7 + k) * 5, 20 - q * 50, 20 + q * 22, 20 + q * 22, k, FOG, .4 * bump(q, 0, 1.0001))
                end
            end
            if l > 0 then
                local r = out(l) * 122
                c:cut(c:icon(ICONCUT, b, 0, 0, 78, 78), "F_round", 0, 0, r, r)
                c:cut(c:put(TINT, 0, 0, 78, 78, 0, LAMP, (1 - l) * .7), "F_round", 0, 0, r, r)
            end
            local q = bump(p, .34, .6)
            if q > 0 then
                c:put(GLOWM, 0, 0, 56, 56, 0, WARM, q)
                c:put(FLAME, sin(now * 30) * .8, -3 * q, 16 * q, 24 * q)
            end
        end,
        ready = function(c, r, now)
            local up = out(seg(r, 0, .35)) * (1 - seg(r, .7, 1))
            c:halo(0, 0, 76 + sin(now * 22) * 4, WARM, up * .8)
            for k = 0, 7 do c:put(RAY, 0, 0, 150 + 20 * sin(now * 9 + k), 150 + 20 * sin(now * 9 + k), k * TAU / 8 + now * .5, WARM, up * .8) end
            for k = -1, 1 do -- three small flames stand up on the frame
                local h = (30 - abs(k) * 8 + 4 * sin(now * 24 + k * 2)) * up
                c:put(FLAMEFREE, k * 17, -38 - h * .32, h * .62, h, sin(now * 13 + k) * .1, WHITE, up)
            end
        end,
        over = function(c, p, u, _, now)
            if u >= 1 then return end
            c:halo(0, 0, 92, WARM, min(1, (1 - u) ^ 1.5 * 1.1))
            for k = 0, 11 do
                local l = (46 + out(u) * 70) * 2
                c:put(RAY, 0, 0, l, l, k * TAU / 12 + now * .35, WARM, 1 - u)
            end
        end })
end

---------------------------------------------------------------- 20  Maelstrom
do
    local P, SEA, FOAM, CORAL = {}, H"7fb4d0", H"eefaff", H"ff9d7e"
    for k = 1, 230 do P[k] = { rr(0, 308), rr(0, 276), 0, 0, random() < .07 } end
    local SPIRAL, DROWN = B("L_mael_sp", 2, { masked = true }), B("L_wave", 2, { masked = true })
    local DEEP, last = { .016, .063, .11 }, 0
    Theme("mael", { dur = 2, udur = 1.8, idle = 30,
        cool = function(c, f, now)
            local y = 39 - (1 - f) * 78
            c:put(DROWN, (now * 20) % 40 - 20, y - 39, 120, 90, pi, DEEP, .78)
            c:put(BOXM, 0, y + 4, 80, 1.1, 0, FOAM, .5)
        end,
        live = function(g, st, now)
            local dt = cl(now - last, 0, .05)
            last = now
            local t, low = now * .35, max(276, st.y1)
            for _, q in ipairs(P) do
                local x, y = q[1], q[2]
                -- the curl of a slowly changing swell
                local A, C2, D = x * .021 + t * .31, y * .027 - t * .23, x * .043 - y * .031 + t * .41
                local vx = (-.027 * sin(A) * sin(C2) - .0155 * cos(D)) * 840 + 9
                local vy = -(.021 * cos(A) * cos(C2) + .0215 * cos(D)) * 840
                for i = 1, 2 do
                    local p, u = st.p[i], st.u[i]
                    if p < 1 or u < 1 then
                        local dx, dy = x - CX[i], y - CY
                        local d = max(1, sqrt(dx * dx + dy * dy))
                        if p < 1 then
                            local s, way = bump(p, 0, 1.0001), i == 2 and -1 or 1
                            local w, inward = s * exp(-d / 95) * 520, (p < .5 and -1 or 1) * s * exp(-d / 110) * 190
                            vx, vy = vx - dy / d * w * way + dx / d * inward, vy + dx / d * w * way + dy / d * inward
                            if d < 34 and p < .5 then
                                local a, r = rr(0, TAU), rr(110, 190)
                                x, y = CX[i] + cos(a) * r, CY + sin(a) * r
                                q[1], q[2], q[3], q[4] = x, y, 0, 0
                            end
                        end
                        if u < 1 then
                            local w = exp(-((d - out(u) * 300) / 40) ^ 2) * (1 - u) * 900
                            vx, vy = vx + dx / d * w, vy + dy / d * w
                        end
                    end
                end
                q[3], q[4] = mix(q[3], vx, .18), mix(q[4], vy, .18)
                q[1], q[2] = q[1] + q[3] * dt, q[2] + q[4] * dt
                if q[1] < -6 or q[1] > 314 or q[2] < -6 or q[2] > low + 6 then q[1], q[2] = rr(4, 304), rr(4, low) end
                local v = max(1, sqrt(q[3] ^ 2 + q[4] ^ 2))
                local long, hot = cl(v / 20, 1.6, 15), cl(v / 260)
                local x2, y2 = q[1] - q[3] / v * long, q[2] - q[4] / v * long
                local corner = 24 - min(q[1] - st.x0, st.x1 - q[1], x2 - st.x0, st.x1 - x2) - min(q[2] - st.y0, st.y1 - q[2], y2 - st.y0, st.y1 - y2)
                if min(q[1], x2) > st.x0 + 1 and max(q[1], x2) < st.x1 - 1 and min(q[2], y2) > st.y0 + 1 and max(q[2], y2) < st.y1 - 1 and corner < 0 then
                    local quiet = max(abs(q[1] - 154) / 42, abs(q[2] - 96) / 40) -- calmer water behind the words
                    g:line(LINE, q[1], q[2], x2, y2, .8 + hot * .9, hot > .45 and FOAM or q[5] and CORAL or SEA, (.26 + hot * .7) * mix(.22, 1, sm(seg(quiet, .75, 1.35))))
                end
            end
        end,
        icon = function(c, p, a, b, i)
            local id, t, way = p < .5 and a or b, p < .5 and inq(seg(p, .02, .5)) or 1 - out(seg(p, .5, .98)), i == 2 and -1 or 1
            local z = max(.02, 1 - t * .82)
            for j = 11, 1, -1 do
                local r = j / 11 * 112 * z
                c:cut(c:icon(ICONCUT, id, 0, 0, 78 * z, 78 * z, way * (p < .5 and 1 or -1) * t * (1.2 + (1 - j / 11) * 7.5)), "F_round", 0, 0, r, r)
            end
            c:put(SPIRAL, 0, 0, 84, 84, way * p * 13, FOAM, t * .8)
            c:put(DOTM, 0, 0, 24 * t, 24 * t, 0, { .01, .024, .04 }, t)
        end,
        ready = function(c, r, now)
            for k = 0, 2 do -- drawn in, then a splash
                local a, d = r * 9 + k * TAU / 3, 62 - out(seg(r, 0, .6)) * 22
                c:arc(0, 0, d, a, a + 1.5, 1.7, k == 1 and CORAL or FOAM, 1 - seg(r, .5, .8), 7)
            end
            local q = seg(r, .45, 1)
            for k = 0, 13 do
                local a = -1.571 + (k - 6.5) * .28
                if q > 0 then c:dot(cos(a) * (38 + out(q) * 22), sin(a) * (38 + out(q) * 30) + q * q * 30, 1 + k % 3 * .5, FOAM, 1 - q) end
            end
        end,
        over = function(c, p, u, i, now)
            if p < 1 then
                local s = bump(p, 0, 1.0001)
                for j = 0, 4 do
                    local a = now * (5 + j * .6) * (i == 2 and -1 or 1) + j * 1.3
                    c:arc(0, 0, 41 + j * 4.5, a, a + 1.5, 1.5, FOAM, s * (.8 - j * .13), 7)
                end
            end
            if u >= 1 then return end
            c:halo(0, 0, 70, SEA, (1 - u) ^ 2)
            for k = 0, 33 do
                local v, a, q = .5 + k * 31 % 40 / 40, -1.571 + (k - 17) * .15, seg(u, 0, .9)
                c:dot(cos(a) * (36 + out(q) * 40 * v), sin(a) * (36 + out(q) * 52 * v) + q * q * 56, .8 + k % 3 * .6, FOAM, (1 - q) * .95)
            end
            for k = 0, 2 do
                local q = seg(u, k * .12, .8 + k * .06)
                if q > 0 then c:ring(0, 0, 40 + out(q) * 56, FOAM, (1 - q) * .9) end
            end
        end })
end

---------------------------------------------------------------- the originals and the classes

-- These keep their looks. What moves on them was drawn again, with the same brushes.
local SMOKEY, SMOKEIN, BLADE, SLASH, DROP = B("smoke", 3), B("smoke", 3, { masked = true }), B("F_blade", 5, { add = true }), B("slash", 5), B("drop", 4)
local RAYS, RAYSIN, SHARD = B("L_ray", 4, { add = true }), B("L_ray", 1, { add = true, masked = true }), B("shard", 4)
local STARIN = B("L_star", 4, { add = true, masked = true })

-- A streak of steel: drawn from one end, gone as fast.
local function Cut(c, x, y, turn, long, thick, q, color, brush)
    if q <= 0 or q >= 1 then return end
    local grow = out(min(1, q * 2.4))
    local l = long * grow
    c:put(brush or BLADE, x + cos(turn) * (l - long) / 2, y + sin(turn) * (l - long) / 2, l, thick * (1 - q * .6), turn, color, min(1, (1 - q) * 1.8))
end
-- Sparks that fly and fall.
local function Sparks(c, q, count, reach, fall, a, b, seed)
    if q <= 0 or q >= 1 then return end
    for k = 0, count - 1 do
        local v, turn = .45 + (k * 37 + (seed or 0)) % 50 / 60, k * 2.4 + (seed or 0)
        local r = out(q) * reach * v
        local x, y = cos(turn) * (26 + r), sin(turn) * (26 + r) + q * q * fall * v
        local tail = (1 - q) * 9 * v
        c:line(LINEADD, x, y, x - cos(turn) * tail, y - sin(turn) * tail - q * tail * .8, 1.3, k % 3 == 0 and b or a, 1 - q)
    end
end
-- Lightning between two points; it jumps to a new shape twenty times a second.
local function Bolt(c, x1, y1, x2, y2, now, wild, color, a, seed)
    if a <= 0 then return end
    local beat, px, py, n = floor(now * 20) + (seed or 0), x1, y1, 8
    for k = 1, n do
        local f = k / n
        local x, y = mix(x1, x2, f), mix(y1, y2, f)
        if k < n then
            x, y = x + sin(beat * 12.9 + k * 78.2) * wild, y + sin(beat * 39.3 + k * 11.1) * wild
        end
        c:line(LINEADD, px, py, x, y, 3.6, color, a * .35)
        c:line(LINE, px, py, x, y, 1.2, WHITE, a)
        if k % 3 == 0 then c:line(LINEADD, x, y, x + sin(beat * 7.7 + k) * wild * 2.2, y + abs(cos(beat * 5.1 + k)) * wild * 2, 1, color, a * .7) end
        px, py = x, y
    end
end

-- Gunmetal: forged on the spot.
do
    local HEAT, EMBER, STEEL, CRACK = H"ffb27a", H"ff7a3c", H"e4e7ea", B("L_crack", 3, { add = true })
    local HEATBOX, E = B("white", 2, { masked = true }), {}
    for k = 1, 24 do E[k] = { rr(0, 1), rr(12, 296), rr(.5, 1.3), rr(.05, .12) } end
    Theme("w", { plus = true, dur = 1.35, udur = 1.5, idle = 24,
        shake = function(st, now)
            local d = 0
            for i = 1, 2 do
                if st.p[i] > .4 and st.p[i] < .6 then d = max(d, (1 - (st.p[i] - .4) / .2) * 3) end
                if st.u[i] < .3 then d = max(d, (1 - st.u[i] / .3) * 2.4) end
            end
            return sin(now * 74) * d, cos(now * 88) * d
        end,
        live = function(g, st, now)
            local run = Busy(st)
            g:put(GLOWM, 154, st.y1 + 6, 330, 70, 0, EMBER, .2 + .25 * run + .04 * sin(now * 2.3))
            for k, e in ipairs(E) do
                local q = (now * e[4] * (1 + run * 1.5) + e[1]) % 1
                local y = st.y1 - q * (st.y1 - st.y0)
                g:dot(e[2] + sin(now * .8 + k * 2) * 8, y, e[3], HEAT, bump(q, 0, 1.0001) * (.55 + .35 * sin(now * 7 + k)))
            end
            for i = 1, 2 do
                local q = seg(st.p[i], .42, 1)
                if st.p[i] < 1 and q > 0 then g:ring(st.cx[i], st.cy, 40 + out(q) * 190, HEAT, (1 - q) * .5) end
            end
        end,
        icon = function(c, p, a, b)
            local heat = seg(p, 0, .34)
            if p < .46 then
                c:icon(ICON, a, 0, 0, 78 - heat * 6, 78 - heat * 6, 0, 1, 0, 1, 0, 1, { 1, 1 - heat * .45, 1 - heat * .75 })
                c:put(HEATBOX, 0, 0, 80, 80, 0, EMBER, heat * .5)
            end
            if p > .28 then -- the hammer comes down
                local d = inq(seg(p, .28, .44))
                local z = p < .44 and 2.5 - 1.5 * d or 1 + .07 * sin(seg(p, .44, .62) * pi * 2) * (1 - seg(p, .44, .62))
                c:whole(nil)
                c:icon(ICON, b, 0, 0, 78 * z, 78 * z, 0, d)
                local glow = 1 - seg(p, .44, .95)
                c:put(HEATBOX, 0, 0, 80, 80, 0, glow > .6 and WHITE or HEAT, d * glow ^ 2 * .9)
            end
        end,
        ready = function(c, r, now)
            c:put(CRACK, 0, 0, 136, 136, .5, HEAT, bump(r, 0, .9)) -- struck once, and it glows
            c:halo(0, 0, 60, EMBER, bump(r, 0, .8))
            for k = 0, 11 do -- sparks off the anvil
                local a, v, q = -1.571 + (k - 5.5) * .2, .6 + k * 37 % 50 / 80, seg(r, .05, .9)
                c:line(LINEADD, cos(a) * (30 + out(q) * 44 * v), sin(a) * (30 + out(q) * 54 * v) + q * q * 40, cos(a) * (25 + out(q) * 44 * v), sin(a) * (25 + out(q) * 54 * v) + q * q * 36, 1.5, k % 3 == 0 and WHITE or HEAT, 1 - q)
            end
        end,
        over = function(c, p, u)
            local q = p < 1 and seg(p, .43, 1) or 0
            if q > 0 then
                c:halo(0, 0, 50 + out(q) * 30, EMBER, (1 - q) ^ 2)
                c:put(CRACK, 0, 0, 150, 150, 0, HEAT, (1 - q) ^ 1.5)
                c:ring(0, 0, 38 + out(q) * 44, STEEL, (1 - q) * .9)
                Sparks(c, q, 30, 62, 46, HEAT, WHITE)
            end
            if u < 1 then
                Cut(c, 0, 0, .785, 190, 20, seg(u, 0, .5), WHITE)
                Cut(c, 0, 0, 2.356, 190, 20, seg(u, .12, .62), WHITE)
                local w = seg(u, .16, 1)
                c:halo(0, 0, 70, EMBER, bump(u, .05, .8) * .9)
                if w > 0 then
                    c:put(CRACK, 0, 0, 170, 170, 1, HEAT, (1 - w) ^ 1.5)
                    for k = 0, 1 do c:ring(0, 0, 38 + out(w) * (50 + k * 24), k == 0 and STEEL or HEAT, 1 - w) end
                    Sparks(c, w, 34, 74, 40, HEAT, WHITE, 3)
                end
            end
        end })
end

-- Vigil: light through a high window.
do
    local GOLD, PALE, D = H"e6c880", H"fff3d2", {}
    for k = 1, 22 do D[k] = { rr(10, 298), rr(0, 1), rr(.03, .07), rr(.7, 1.5) } end
    local COLUMN, WASH = B("F_mote", 2, { add = true, masked = true }), B("white", 3, { masked = true, add = true })
    Theme("p", { plus = true, dur = 1.5, udur = 1.7, idle = 24,
        live = function(g, st, now)
            local run = Busy(st)
            for k = 0, 5 do
                local a = 1.571 + (k - 2.5) * .24 + sin(now * .16 + k * 1.3) * .09
                g:put(RAYSIN, 154, st.y0 - 30, 660, 900, a, GOLD, (.16 + .05 * sin(now * .5 + k * 2)) * (1 + run))
            end
            for k, d in ipairs(D) do
                local q = (now * d[3] + d[2]) % 1
                g:dot(d[1] + sin(now * .5 + k) * 9, st.y1 - q * (st.y1 - st.y0), d[4], PALE, bump(q, 0, 1.0001) * .6)
            end
            for i = 1, 2 do
                local p = st.p[i]
                if p < 1 then
                    local b = bump(p, 0, .9)
                    g:put(COLUMN, st.cx[i], st.cy - 40, 104, 330, 0, GOLD, b * .8)
                    g:put(COLUMN, st.cx[i], st.cy - 40, 56, 330, 0, PALE, b * .7)
                    for k = 0, 15 do
                        local q = (now * .7 + k * .37) % 1
                        g:dot(st.cx[i] + sin(k * 7.3) * 34, mix(st.y0, st.cy + 40, q), .9, WHITE, b * bump(q, 0, 1.0001))
                    end
                end
            end
        end,
        icon = function(c, p, a, b)
            local e = sm(seg(p, .1, .72))
            local y = -44 + e * 88
            c:whole(b)
            c:rows(a, y, 39)
            c:put(WASH, 0, (y - 39) / 2, 80, max(.2, y + 39), 0, PALE, (1 - seg(p, .45, .95)) * .75)
            c:put(BAND, 0, y, 80, 30, 0, WHITE, bump(p, .08, .78))
        end,
        ready = function(c, r, now)
            local b = bump(r, 0, 1)
            for k = 0, 6 do c:put(RAYS, 0, 20, 190 * out(r * 2), 190 * out(r * 2), -1.571 + (k - 3) * .3, k % 2 == 0 and PALE or GOLD, b) end
            c:put(STAR, 0, -40, 86 * b, 86 * b, 0, WHITE, b)
            c:halo(0, -20, 54, GOLD, b * .7)
        end,
        over = function(c, p, u, _, now)
            if p < 1 then
                local b = bump(p, .25, 1)
                for k = 0, 11 do c:put(RAYS, 0, 0, 150 + 26 * (k % 2), 150 + 26 * (k % 2), k * TAU / 12 + now * .5, GOLD, b * .8) end
                c:halo(0, 0, 60, GOLD, b * .6)
                local q = seg(p, .6, 1)
                if q > 0 then c:ring(0, 0, 39 + out(q) * 34, PALE, 1 - q) end
            end
            if u >= 1 then return end
            c:halo(0, 0, 86, PALE, (1 - u) ^ 2)
            for k = 0, 15 do
                local l = (60 + out(u) * 90) * 2 * (k % 2 == 0 and 1 or .72)
                c:put(RAYS, 0, 0, l, l, k * TAU / 16 + u * .5, k % 2 == 0 and PALE or GOLD, 1 - u)
            end
            for k = 0, 1 do local q = seg(u, k * .16, .8 + k * .2) if q > 0 then c:ring(0, 0, 39 + out(q) * 54, GOLD, 1 - q) end end
            c:put(STAR, 0, 0, 130 + u * 90, 130 + u * 90, 0, WHITE, (1 - u) ^ 2)
        end })
end

-- Bearing: it takes a sighting, closes the iris and locks on.
do
    local AMBER, BONE = H"d9a566", H"e8cfa4"
    local MARKS, TICKS, FINE, ARROW = B("F_marks", 2), B("F_ticks", 2), B("white", 1, { masked = true }), B("L_arrow", 5)
    local SCALE, SCALE2 = B("F_ticks2", 1, { masked = true }), B("F_ticks", 1, { masked = true })
    local aim = { 154, 150 }
    Theme("h", { plus = true, dur = 1.5, udur = 1.5, idle = 30,
        live = function(g, st, now, step)
            -- two hairlines take a slow look round, and snap to whatever changes
            local tx, ty, fast = 154 + sin(now * .23) * 96, (st.y0 + st.y1) / 2 + sin(now * .31 + 1) * (st.y1 - st.y0) * .3, .02
            local hot = 0
            for i = 1, 2 do
                local p, u = st.p[i], st.u[i]
                if p < 1 or u < 1 then tx, ty, fast, hot = st.cx[i], st.cy, .22, max(hot, 1 - min(p, u)) end
            end
            for _ = 1, min(step, 4) do aim[1], aim[2] = aim[1] + (tx - aim[1]) * fast, aim[2] + (ty - aim[2]) * fast end
            g:put(FINE, aim[1], (st.y0 + st.y1) / 2, .8, st.y1 - st.y0, 0, AMBER, .16 + hot * .6)
            g:put(FINE, 154, aim[2], 308, .8, 0, AMBER, .16 + hot * .6)
            g:put(SCALE, aim[1], aim[2], 44, 44, now * .2, BONE, .3 + hot * .4)
            g:ring(aim[1], aim[2], 15, AMBER, .28 + hot * .5)
            for i = 1, 2 do
                g:put(SCALE2, st.cx[i], st.cy, 132, 132, now * .07 * (i == 2 and -1 or 1), BONE, .2)
                for from = 1, 2 do
                    local q = from == 1 and st.p[i] or st.u[i]
                    if q < 1 then
                        for k = 0, 2 do
                            local r = seg(q, .42 * (2 - from) + k * .09, .8 + k * .09)
                            if r > 0 and r < 1 then g:ring(st.cx[i], st.cy, 40 + out(r) * 210, AMBER, (1 - r) * .6) end
                        end
                    end
                end
            end
        end,
        icon = function(c, p, a, b)
            local shut, open2 = sm(seg(p, .12, .42)), sm(seg(p, .48, .8))
            if shut < 1 then
                local r = 82 * (1 - shut)
                c:cut(c:icon(ICONCUT, a, 0, 0, 78 * (1 + shut * .25), 78 * (1 + shut * .25), shut * .7), "F_round", 0, 0, r, r)
            end
            if open2 > 0 then
                local r = 82 * open2
                c:cut(c:icon(ICONCUT, b, 0, 0, 78 * (1.25 - open2 * .25), 78 * (1.25 - open2 * .25), (1 - open2) * -.7), "F_round", 0, 0, r, r)
                c:put(RINGS[1][4], 0, 0, r * 1.02, r * 1.02, 0, BONE, 1 - seg(p, .7, .84))
            end
            c:put(GLOWM, 0, 0, 40, 40, 0, AMBER, bump(p, .36, .6) * .8)
        end,
        ready = function(c, r, now)
            local lock = out(seg(r, 0, .45)) -- a second sighting: in, click, gone
            local d = 64 - lock * 20 + seg(r, .7, 1) * 10
            for k = 0, 3 do
                local a = k * pi / 2 + (1 - lock) * 1.2
                c:arc(0, 0, d, a + .45, a + 1.12, 1.9, AMBER, bump(r, 0, 1), 4)
                c:line(LINE, cos(a) * (d - 7), sin(a) * (d - 7), cos(a) * (d + 9), sin(a) * (d + 9), 1.5, BONE, bump(r, 0, 1))
            end
            c:halo(0, 0, 54, AMBER, bump(r, .35, .8) * .8)
        end,
        over = function(c, p, u)
            if p < 1 then
                for k = 0, 2 do -- the range closes in
                    local q = seg(p, k * .08, .26 + k * .08)
                    if q > 0 and q < 1 then c:ring(0, 0, 92 - out(q) * 52, k == 1 and BONE or AMBER, q * .9) end
                end
                local lock = sm(seg(p, .06, .44))
                c:put(MARKS, 0, 0, 158 - lock * 46, 158 - lock * 46, (1 - lock) * 2.4, AMBER, min(1, p * 8) * (1 - seg(p, .8, 1)))
                c:put(TICKS, 0, 0, 120, 120, -(1 - lock) * 1.6, BONE, .7 * min(1, p * 6) * (1 - seg(p, .75, .95)))
                c:halo(0, 0, 58, AMBER, bump(p, .4, .62) * .8)
            end
            if u >= 1 then return end
            local fly = u / .16
            if fly < 1 then -- the shot
                local x = mix(-150, 0, fly)
                c:put(ARROW, x, x * .32, 84, 12, .31, WHITE, 1)
                c:line(LINEADD, x - 36, (x - 36) * .32, x - 120, (x - 120) * .32, 1.4, AMBER, .7)
            end
            local q = seg(u, .14, 1)
            if q <= 0 then return end
            c:halo(0, 0, 74, AMBER, (1 - q) ^ 2)
            for k = 0, 2 do local r = seg(q, k * .1, .7 + k * .15) if r > 0 then c:ring(0, 0, 39 + out(r) * 56, k == 1 and BONE or AMBER, 1 - r) end end
            c:put(MARKS, 0, 0, 112 + out(q) * 50, 112 + out(q) * 50, out(q) * 1.57, AMBER, 1 - q)
            Sparks(c, q, 22, 58, 22, AMBER, BONE)
        end })
end

-- Razor: three cuts, six pieces.
do
    local EDGE, ACID, SMOG = H"eef2e6", H"b5c67c", { .1, .115, .08 }
    local GLINT = B("F_blade", 2, { add = true, masked = true })
    Theme("d", { plus = true, dur = 1.25, udur = 1.3, idle = 24,
        live = function(g, st, now)
            for k = 0, 6 do
                local q = (now * .05 + k / 7) % 1
                local s = 90 + q * 60
                g:put(SMOKEIN, (k * 97 + now * 6) % 340 - 16, st.y1 - 6 - q * 60, s, s * .7, k + now * .05, SMOG, bump(q, 0, 1.0001) * .8)
            end
            -- a hidden blade catches the light now and then
            local t = now % 5.2
            if t < 1.3 then
                local f, way = t / 1.3, floor(now / 5.2) % 2 == 0
                g:put(GLINT, mix(-40, 348, f), way and mix(st.y0 + 10, st.y1 - 10, f) or mix(st.y1 - 10, st.y0 + 10, f), 190, 7, atan2((st.y1 - st.y0 - 20) * (way and 1 or -1), 388), EDGE, bump(f, 0, 1.0001) * .8)
            end
            for i = 1, 2 do
                for from = 1, 2 do
                    local q = from == 1 and st.p[i] or st.u[i]
                    if q < .5 then
                        for k = 0, from == 1 and 1 or 3 do
                            local f = seg(q, k * .06, k * .06 + .26)
                            Cut(g, st.cx[i], st.cy, k * .9 + .4, 420, 5, f, ACID, GLINT)
                        end
                    end
                end
            end
        end,
        icon = function(c, p, a, b)
            c:whole(b, .25 + .75 * seg(p, .2, .6))
            local q = seg(p, .24, .9)
            if q >= 1 then return end
            for k = 1, 6 do -- the wedges between the cuts
                local a2 = -1.571 + (k - .5) * TAU / 6
                local r = (p < .24 and 0 or 2.5) + inq(q) * 50
                local x, y, turn = cos(a2) * r, sin(a2) * r + q * q * 18, q * q * (k % 2 == 0 and .7 or -.7)
                c:cut(c:icon(ICONCUT, a, x, y, 78, 78, turn, 1 - q * q), "F_wedge" .. k, x, y, 132, 132, turn)
            end
        end,
        ready = function(c, r, now)
            Cut(c, 0, 0, -.785, 150, 11, seg(r, 0, .6), EDGE)
            local x = mix(-42, 42, out(seg(r, .1, .7))) -- the light slides along the edge
            c:put(STAR, x, x < 0 and -42 - x or x - 42, 54, 54, r * 2, WHITE, bump(r, .08, .85))
            c:halo(x, x < 0 and -42 - x or x - 42, 20, ACID, bump(r, .08, .85))
        end,
        over = function(c, p, u)
            if p < 1 then
                for k = 0, 2 do Cut(c, 0, 0, -1.571 + k * TAU / 6 + (k == 1 and pi or 0), 176, 15, seg(p, k * .07, k * .07 + .28), EDGE) end
                local q = seg(p, .22, .8)
                Sparks(c, q, 16, 40, 20, ACID, EDGE)
                c:halo(0, 0, 50, EDGE, bump(p, .16, .42) * .6)
            end
            if u >= 1 then return end
            for k = 0, 6 do
                local a = k * 2.05 + .5
                Cut(c, cos(a * 3) * 9, sin(a * 2) * 9, a, 200, 13, seg(u, k * .055, k * .055 + .3), k % 2 == 0 and EDGE or ACID)
            end
            local q = seg(u, .3, 1)
            c:halo(0, 0, 66, ACID, bump(u, .1, 1) * .8)
            if q > 0 then
                c:ring(0, 0, 38 + out(q) * 52, EDGE, 1 - q)
                Sparks(c, q, 26, 56, 34, ACID, EDGE, 2)
            end
        end })
end

-- Eclipse: the moon crosses, and the corona shows.
do
    local LILAC, PALE, CORONA, CORONAIN, S = H"c6b3ea", H"fbf6ec", B("L_corona", 1, { add = true }), B("L_corona", 1, { add = true, masked = true }), {}
    for k = 1, 46 do S[k] = { rr(8, 300), rr(0, 1), rr(.4, 1.1), rr(0, 9) } end
    local MOON, LIMB = B("F_disc", 3, { masked = true }), B("F_disc", 4, { masked = true })
    Theme("i", { plus = true, dur = 2, udur = 1.8, idle = 20,
        live = function(g, st, now)
            for _, s in ipairs(S) do g:dot(s[1], mix(st.y0 + 4, st.y1 - 4, s[2]), s[3], PALE, .3 + .3 * sin(now * 1.2 + s[4])) end
            for i = 1, 2 do
                local p, u = st.p[i], st.u[i]
                local full = p < 1 and bump(p, .18, .92) or 0
                local size = 172 + 6 * sin(now * .9 + i) + full * 46 + (u < 1 and out(u) * 130 or 0)
                g:put(CORONAIN, st.cx[i], st.cy, size, size, now * .06 * (i == 2 and -1 or 1), LILAC, (.34 + full * .66) * (u < 1 and 1 - u * .6 or 1))
                g:put(CORONAIN, st.cx[i], st.cy, size * .9, size * .9, -now * .1, PALE, .12 + full * .6)
                for from = 1, 2 do
                    local q = from == 1 and seg(p, .55, 1) or u
                    if q > 0 and q < 1 and (from == 2 or p < 1) then
                        for k = 0, 2 do local r = seg(q, k * .1, .75 + k * .12) if r > 0 then g:ring(st.cx[i], st.cy, 42 + out(r) * 200, k == 1 and PALE or LILAC, (1 - r) * .5) end end
                    end
                end
            end
        end,
        icon = function(c, p, a, b, i)
            local x = (p < .5 and -86 * (1 - sm(seg(p, 0, .42))) or 86 * sm(seg(p, .58, 1))) * (i == 2 and -1 or 1)
            c:whole(p < .5 and a or b)
            c:put(SHADE, 0, 0, 80, 80, 0, DARK, 1 - abs(x) / 86)
            c:put(MOON, x, 0, 82, 82)
        end,
        ready = function(c, r, now)
            local b = bump(r, 0, 1)
            c:put(CORONA, 0, 0, 164 + b * 22, 164 + b * 22, now * .4, PALE, b * .9)
            local a = mix(2.6, -.6, out(r)) -- first light travels round the limb
            c:halo(cos(a) * 39, -sin(a) * 39, 24, WHITE, b)
            c:put(STAR, cos(a) * 39, -sin(a) * 39, 74 * b, 74 * b, 0, WHITE, b)
        end,
        over = function(c, p, u, i, now)
            if p < 1 then
                local full = bump(p, .36, .68)
                c:put(CORONA, 0, 0, 172 + full * 30, 172 + full * 30, now * .3, PALE, full)
                -- the diamond ring, as the light comes back
                local q, way = bump(p, .5, .82), i == 2 and 1 or -1
                c:halo(way * 35, -12, 30, WHITE, q)
                c:put(STAR, way * 35, -12, 110 * q, 110 * q, .2, WHITE, q)
            end
            if u >= 1 then return end
            c:halo(0, 0, 80, LILAC, (1 - u) ^ 2)
            c:put(CORONA, 0, 0, 172 + out(u) * 120, 172 + out(u) * 120, u, PALE, 1 - u)
            for k = 0, 9 do
                local l = (54 + out(u) * 84) * 2
                c:put(RAYS, 0, 0, l, l, k * TAU / 10 - u * .6, LILAC, 1 - u)
            end
            for k = 0, 1 do local q = seg(u, k * .14, .8 + k * .2) if q > 0 then c:ring(0, 0, 39 + out(q) * 50, PALE, 1 - q) end end
        end })
end

-- Tidemark: storm water.
do
    local SEA, FOAM, DEEP, WATER, EDGEW = H"93c9da", H"e6f7fb", H"1f4a5c", B("L_wave", 1, { masked = true }), B("L_waveline", 2, { masked = true })
    local FLOOD, CREST = B("L_wave", 2, { masked = true }), B("L_waveline", 3, { masked = true })
    Theme("s", { plus = true, dur = 1.7, udur = 1.5, idle = 30,
        live = function(g, st, now)
            local run = Busy(st)
            for k = 0, 2 do
                local speed, high = 14 + k * 9, st.y1 - (k == 0 and 47 or k == 1 and 17 or 8) + sin(now * .7 + k * 2) * 2.5 - run * (14 + k * 4)
                local x = (now * speed * (1 + k * .2)) % 100 * (k == 1 and -1 or 1)
                -- one long strip, three times as wide as it repeats
                for n = -1, 1 do
                    g:put(WATER, 154 + x + n * 300 * .999, high + 39 * .8, 300, 90 * .8, 0, DEEP, .34)
                    g:put(EDGEW, 154 + x + n * 300 * .999, high, 300, 12, 0, SEA, .3 + .3 * run)
                end
            end
            for i = 1, 2 do
                local p, u = st.p[i], st.u[i]
                if p < .42 then
                    local a = 1 - seg(p, .26, .42)
                    Bolt(g, st.from[i][1], min(st.from[i][2], st.y1 - 6), st.cx[i], st.cy, now, 7, SEA, a)
                    g:halo(st.from[i][1], min(st.from[i][2], st.y1 - 6), 22, SEA, a * .8)
                end
                for from = 1, 2 do
                    local q = from == 1 and p or u
                    if q < 1 then
                        for k = 0, 3 do local r = seg(q, k * .1, .6 + k * .12) if r > 0 and r < 1 then g:ring(st.cx[i], st.cy, 40 + out(r) * 190, k % 2 == 0 and SEA or FOAM, (1 - r) * .5) end end
                    end
                end
            end
        end,
        icon = function(c, p, a, b, _, now)
            local up, down = sm(seg(p, .1, .45)), sm(seg(p, .54, .96))
            c:whole(p < .5 and a or b)
            local y = 44 - up * 92 * (1 - down)
            local x = (now * 44) % 40 - 20
            c:put(FLOOD, x, y + 39, 120, 90, 0, DEEP, .92)
            c:put(FLOOD, -x, y + 45, 120, 90, 0, SEA, .35)
            c:put(CREST, x, y, 120, 12, 0, FOAM, up * (1 - down * .7))
            for k = 0, 8 do
                local q = (now * .9 + k * .21) % 1
                local by = 40 - q * 80
                if by > y + 4 then c:put(RINGS[1][4], sin(k * 5) * 30 + sin(now * 4 + k) * 2, by, 3 + k % 3 * 1.6, 3 + k % 3 * 1.6, 0, FOAM, .8) end
            end
        end,
        ready = function(c, r, now)
            for k = 0, 4 do -- small lightning crawls round the edge
                local a = k * TAU / 5 + r * 2.2
                Bolt(c, cos(a) * 41, sin(a) * 41, cos(a + .8) * 45, sin(a + .8) * 45, now, 4.5, SEA, bump(r, 0, 1), k * 7)
            end
            local q = seg(r, .3, 1)
            for k = 0, 9 do
                local a = -1.571 + (k - 4.5) * .3
                if q > 0 then c:dot(cos(a) * (38 + out(q) * 20), sin(a) * (38 + out(q) * 28) + q * q * 34, 1 + k % 3 * .5, FOAM, 1 - q) end
            end
            c:halo(0, 0, 56, SEA, bump(r, 0, .7) * .7)
        end,
        over = function(c, p, u, _, now)
            if p < 1 then
                c:halo(0, 0, 54, SEA, bump(p, 0, .4) * .8)
                local q = seg(p, .5, 1)
                for k = 0, 13 do
                    local a = -1.571 + (k - 6.5) * .2
                    if q > 0 then c:dot(cos(a) * (36 + out(q) * 26), sin(a) * (36 + out(q) * 36) + q * q * 44, 1 + k % 3 * .5, FOAM, 1 - q) end
                end
            end
            if u >= 1 then return end
            local a = u < .5 and (floor(u * 26) % 3 == 1 and .35 or 1) * (1 - seg(u, .3, .5)) or 0
            Bolt(c, 26, -150, 0, -34, now, 11, SEA, a)
            Bolt(c, 26, -150, 10, -30, now, 15, SEA, a * .6, 5)
            c:halo(0, 0, 84, FOAM, (1 - seg(u, 0, .6)) ^ 1.5)
            for k = 0, 3 do Bolt(c, cos(k * 1.57 + now) * 38, sin(k * 1.57 + now) * 38, cos(k * 1.57 + now + .9) * 44, sin(k * 1.57 + now + .9) * 44, now, 4, SEA, (1 - u) * .9, k * 3) end
            for k = 0, 2 do local q = seg(u, .08 + k * .1, .75 + k * .12) if q > 0 then c:ring(0, 0, 39 + out(q) * 54, k == 1 and FOAM or SEA, 1 - q) end end
            for k = 0, 23 do
                local q, v, t = seg(u, .1, 1), .5 + k * 31 % 40 / 50, -1.571 + (k - 11.5) * .17
                if q > 0 then c:dot(cos(t) * (38 + out(q) * 40 * v), sin(t) * (38 + out(q) * 50 * v) + q * q * 52, .9 + k % 3 * .5, FOAM, 1 - q) end
            end
        end })
end

-- Orrery: the planets hurry, and the picture is carried round with them.
do
    local BLUE, PALE, PLANET, PLANETIN = H"9dc0f5", H"f0f5fb", B("L_planet", 4), B("L_planet", 3, { masked = true })
    local T1, T2, WORLD = B("F_ticks", 2), B("F_ticks2", 2), { H"9dc0f5", H"f0d9a8", H"d9a0b8", H"b8e0d0" }
    local OVAL = B("L_rb", 3)
    local spin, last = 0, 0
    Theme("m", { plus = true, dur = 1.75, udur = 1.7, idle = 30,
        live = function(g, st, now)
            local run = Busy(st)
            spin, last = spin + cl(now - last, 0, .1) * (.22 + run * 4), now
            local cy = (st.y0 + st.y1) / 2 + 12
            for k = 1, 4 do
                local r = 34 + k * 31
                local a = spin * (2.1 - k * .36) + k * 1.9
                g:ring(154, cy, r, BLUE, .16 + run * .25)
                for n = 1, 7 do g:dot(154 + cos(a - n * .07) * r, cy + sin(a - n * .07) * r, 1.6 - n * .15, WORLD[k], (.3 + run * .4) * (1 - n / 8)) end
                g:halo(154 + cos(a) * r, cy + sin(a) * r, 9 + k, WORLD[k], .6)
                g:put(PLANETIN, 154 + cos(a) * r, cy + sin(a) * r, 6 + k * 1.3, 6 + k * 1.3, 0, WORLD[k])
            end
            for i = 1, 2 do
                local a = spin * 3 * (i == 2 and -1 or 1)
                g:halo(st.cx[i] + cos(a) * 48, st.cy + sin(a) * 48, 7, PALE, .7)
                g:dot(st.cx[i] + cos(a) * 48, st.cy + sin(a) * 48, 1.5, WHITE, .9)
            end
        end,
        icon = function(c, p, a, b)
            local away, home = inq(seg(p, .06, .5)), 1 - out(seg(p, .46, .92))
            for side = 1, 2 do
                local id, e = side == 1 and a or b, side == 1 and away or home
                if side == 1 and p < .5 or side == 2 and p > .46 then
                    local turn = (side == 1 and 1 or -1) * e * 2.2
                    for k = 1, 6 do
                        local at = -1.571 + (k - .5) * TAU / 6 + turn
                        local x, y, z = cos(at) * e * 30, sin(at) * e * 30, 1 - e * .6
                        c:cut(c:icon(ICONCUT, id, x, y, 78 * z, 78 * z, turn, 1 - e * .8), "F_wedge" .. k, x, y, 132 * z, 132 * z, turn)
                    end
                end
            end
            c:put(GLOWM, 0, 0, 80, 80, 0, BLUE, bump(p, .3, .68) * .9)
            c:put(STARIN, 0, 0, 90, 90, p * 3, WHITE, bump(p, .36, .62))
        end,
        ready = function(c, r, now)
            for k = 0, 3 do -- four planets come into line
                local a = -1.571 + k * TAU / 4 * (1 - sm(seg(r, 0, .6))) + out(r) * 5
                local d = 44 + k * 5
                for n = 1, 5 do c:dot(cos(a - n * .1) * d, sin(a - n * .1) * d, 1.8 - n * .25, WORLD[k + 1], bump(r, 0, 1) * (1 - n / 6)) end
                c:halo(cos(a) * d, sin(a) * d, 10, WORLD[k + 1], bump(r, 0, 1))
                c:put(PLANET, cos(a) * d, sin(a) * d, 5 + k, 5 + k, 0, WORLD[k + 1], bump(r, 0, 1))
            end
            c:put(T1, 0, 0, 112, 112, r * 2, BLUE, bump(r, .2, 1) * .8)
        end,
        over = function(c, p, u, _, now)
            if p < 1 then
                local b = bump(p, 0, 1)
                c:put(T1, 0, 0, 118 + b * 12, 118 + b * 12, sm(p) * 4, BLUE, b)
                c:put(T2, 0, 0, 128 + b * 16, 128 + b * 16, -sm(p) * 3, PALE, b * .8)
                for k = 0, 5 do
                    local a, r = k * TAU / 6 + sm(p) * 8, 54 - 12 * b
                    c:halo(cos(a) * r, sin(a) * r, 9, WORLD[k % 4 + 1], b)
                    c:put(PLANET, cos(a) * r, sin(a) * r, 6, 6, 0, WORLD[k % 4 + 1], b)
                end
            end
            if u >= 1 then return end
            c:halo(0, 0, 76, BLUE, (1 - u) ^ 2)
            c:put(STAR, 0, 0, 150 + u * 60, 150 + u * 60, u * .5, WHITE, (1 - u) ^ 2)
            for k = 0, 3 do -- orbits seen from the side, opening like a gyroscope
                local r, turn = 84 + out(u) * 96, k * pi / 4 + u * 1.4
                c:put(OVAL, 0, 0, r, r * (.22 + .25 * abs(sin(u * 4 + k))), turn, k % 2 == 0 and PALE or BLUE, 1 - u)
                local a = u * 9 + k * 1.6
                local x, y = cos(a) * r * .48, sin(a) * r * .48 * (.22 + .25 * abs(sin(u * 4 + k)))
                c:halo(x * cos(turn) - y * sin(turn), x * sin(turn) + y * cos(turn), 10, WORLD[k + 1], 1 - u)
            end
        end })
end

-- Covenant: paid for in green fire.
do
    local FEL, PALE, VIOLET, MURK = H"8fd0ac", H"dcffe9", H"b48fd6", { .13, .08, .17 }
    local GLYPH, GLYPHOUT, FLAMES, FLAMEOUT = {}, {}, B("L_lant_flame", 4, { masked = true, add = true }), B("L_lant_flame", 4, { add = true })
    for k = 0, 15 do GLYPH[k], GLYPHOUT[k] = B("L_invo_gl", 2, { masked = true }), B("L_invo_gl", 5) end
    local PORTAL, VOID = B("L_mael_sp", 2, { masked = true, add = true }), B("white", 1, { masked = true })
    local function Rune(g, set, k, x, y, size, turn, c, a)
        k = k % 16
        local t = g:put(set[k], x, y, size, size, turn, c, a)
        if t and not t.zg then
            t.zg = true
            t:SetTexCoord(k % 4 / 4, k % 4 / 4 + .25, floor(k / 4) / 4, floor(k / 4) / 4 + .25)
        end
    end
    Theme("l", { plus = true, dur = 1.9, udur = 1.8, idle = 24,
        live = function(g, st, now)
            local run = Busy(st)
            for k = 0, 9 do
                local q = (now * (.045 + k % 3 * .012) + k * .137) % 1
                local s = 50 + q * 60
                g:put(SMOKEIN, 20 + k * 31 + sin(now * .5 + k * 2) * 14, st.y1 + 8 - q * (st.y1 - st.y0) * .7, s, s, k + now * .1, k % 3 == 0 and VIOLET or MURK, bump(q, 0, 1.0001) * (k % 3 == 0 and .12 or .7))
            end
            for k = 0, 9 do -- marks that come and go
                local t = now * .22 + k * .37
                local n = floor(t)
                local x, y = 22 + (n * 83 + k * 61) % 264, mix(st.y0 + 14, st.y1 - 14, ((n * 47 + k * 29) % 100) / 100)
                Rune(g, GLYPH, n * 5 + k, x, y, 15, sin(n + k) * .4, FEL, bump(t - n, 0, 1.0001) * (.3 + run * .5))
            end
            for k = 0, 11 do
                local q = (now * .1 + k * .29) % 1
                g:dot(14 + (k * 71) % 280 + sin(now + k) * 6, st.y1 - q * (st.y1 - st.y0), 1, FEL, bump(q, 0, 1.0001) * .7)
            end
        end,
        icon = function(c, p, a, b, _, now)
            local e = seg(p, .04, .42)
            local y = 42 - e * 86
            if p < .44 then
                c:rows(a, -39, y)
                for k = 0, 10 do
                    local h = 20 + 9 * sin(now * 17 + k * 2.3)
                    c:put(FLAMES, -38 + k * 7.6, y - h * .25, 13, h, sin(now * 9 + k) * .2, k % 2 == 0 and FEL or PALE, min(1, e * 8) * (1 - seg(p, .38, .46)))
                end
            end
            -- the way through
            local gate = bump(p, .2, .86)
            c:put(PORTAL, 0, 0, 92, 92, -now * 5, FEL, gate * .9)
            c:put(PORTAL, 0, 0, 70, 70, -now * 8, VIOLET, gate * .8)
            local r = out(seg(p, .48, .9))
            if p > .48 then
                local z = .25 + .75 * r
                c:cut(c:icon(ICONCUT, b, 0, (1 - r) * 12, 78 * z, 78 * z, (1 - r) * 1.3, min(1, r * 1.6)), "F_round", 0, (1 - r) * 12, 112 * z, 112 * z)
            end
            c:put(GLOWM, 0, 0, 78, 78, 0, FEL, bump(p, .36, .7) * .8)
        end,
        ready = function(c, r, now)
            for k = 0, 15 do -- green fire stands up round the edge
                local a = k * TAU / 16
                local h = (18 + 9 * sin(now * 19 + k * 2.1)) * bump(r, k % 4 * .05, 1)
                c:put(FLAMEOUT, sin(a) * 43, -cos(a) * 43, h * .6, h, a + sin(now * 11 + k) * .2, k % 3 == 0 and PALE or FEL, bump(r, 0, 1))
            end
            c:halo(0, 0, 58, VIOLET, bump(r, 0, 1) * .6)
        end,
        over = function(c, p, u, _, now)
            if p < 1 then
                local b = bump(p, 0, 1)
                c:ring(0, 0, 47, FEL, b * .8)
                c:ring(0, 0, 61, FEL, b * .6)
                for k = 0, 11 do
                    local q, a = seg(p, k * .03, k * .03 + .12), k * TAU / 12 + now * .7
                    Rune(c, GLYPHOUT, k, sin(a) * 54, -cos(a) * 54, 12 + (1 - q) * 8, a, PALE, q * (1 - seg(p, .8, 1)))
                end
                for k = 0, 7 do
                    local q = (now * .9 + k / 8) % 1
                    c:put(SMOKEY, sin(k * 3) * 26, 30 - q * 64, 26 + q * 26, 26 + q * 26, k, MURK, bump(q, 0, 1.0001) * b * .8)
                end
            end
            if u >= 1 then return end
            if u < .5 then -- souls drawn in
                for k = 0, 9 do
                    local a, r = k * TAU / 10 + u * 9, 40 + (1 - u / .5) * 62
                    for n = 0, 3 do c:halo(cos(a - n * .12) * (r + n * 4), sin(a - n * .12) * (r + n * 4), 10 - n * 1.6, n == 0 and PALE or FEL, min(1, u * 6) * (1 - n * .24)) end
                end
            end
            local q = seg(u, .42, 1)
            c:halo(0, 0, 80, FEL, q > 0 and (1 - q) ^ 1.5 or u)
            for k = 0, 15 do
                local a, h = k * TAU / 16 + now * .4, (26 + 12 * sin(now * 15 + k * 2)) * (1 - q * .4)
                c:put(FLAMEOUT, sin(a) * (43 + q * 30), -cos(a) * (43 + q * 30), 15, h, a, k % 2 == 0 and FEL or PALE, seg(u, .1, .4) * (1 - q))
            end
            if q > 0 then for k = 0, 1 do c:ring(0, 0, 40 + out(q) * (44 + k * 24), k == 0 and PALE or VIOLET, 1 - q) end end
        end })
end

-- Herbarium: it grows over, and opens.
do
    local LEAF, LEAFIN, PETAL = B("L_leaf", 4), B("L_leaf", 2, { masked = true }), B("L_petal", 4)
    local COVER, GREENS, ROSE, STEM, POLLEN = B("L_leaf", 2, { masked = true }), { [0] = H"8fa35a", H"6f8748", H"a8b56e", H"c9a55e" }, H"e7b48c", H"b9b07a", H"f2e6b0"
    local D = {}
    for k = 1, 11 do D[k] = { rr(0, 308), rr(0, 1), rr(.03, .055), rr(11, 18), rr(0, 6) } end
    Theme("u", { plus = true, dur = 1.75, udur = 1.8, idle = 24,
        live = function(g, st, now)
            local run = Busy(st)
            for k, d in ipairs(D) do
                local q = (now * d[3] + d[2]) % 1
                local x = (d[1] + sin(now * .6 + d[5]) * 22 + now * 4) % 330 - 10
                g:put(LEAFIN, x, mix(st.y0 - 12, st.y1 + 12, q), d[4], d[4] * (.45 + .55 * abs(sin(now * .8 + d[5]))), now * .5 + d[5], GREENS[k % 4], .5 + run * .3)
            end
            for k = 0, 15 do
                local q = (now * .05 + k * .233) % 1
                g:dot(10 + (k * 97) % 290 + sin(now * .7 + k) * 10, st.y1 - q * (st.y1 - st.y0), .9, POLLEN, bump(q, 0, 1.0001) * .7)
            end
            for i = 1, 2 do
                local p = st.p[i]
                if p < 1 then -- runners creep out from the slot
                    local grow, fade = out(seg(p, .05, .6)), 1 - seg(p, .8, 1)
                    for k = 0, 5 do
                        local a = k * TAU / 6 + .4
                        local px, py = st.cx[i] + cos(a) * 40, st.cy + sin(a) * 40
                        for n = 1, 6 do
                            local f = n / 6
                            if f > grow + .17 then break end
                            local b, r = a + sin(n * 1.1 + k) * .3, 40 + f * 62 * min(1, grow + .17)
                            local x, y = st.cx[i] + cos(b) * r, st.cy + sin(b) * r
                            if x < st.x0 + 6 or x > st.x1 - 6 or y < st.y0 + 6 or y > st.y1 - 6 then break end
                            g:line(LINE, px, py, x, y, 1.4 - f * .6, STEM, fade * .8)
                            if n % 2 == 0 then g:put(LEAFIN, x, y, 14 * grow, 14 * grow, b + (n % 4 == 0 and 1 or -1), GREENS[k % 3], fade) end
                            px, py = x, y
                        end
                    end
                end
            end
        end,
        icon = function(c, p, a, b, i)
            c:whole(p < .48 and a or b)
            for ring2 = 0, 1 do
                for k = 0, 9 - ring2 * 3 do
                    local n = 10 - ring2 * 3
                    local late = k / n * .1 + ring2 * .08
                    local grow, fall = back(seg(p, late, late + .3)), inq(seg(p, .52 + late, .86 + late))
                    if grow > 0 and fall < 1 then
                        local a2 = k * TAU / n + ring2 * .4 + i
                        local r = (ring2 == 0 and 24 or 9) + fall * 22
                        c:put(COVER, cos(a2) * r, sin(a2) * r + fall * 46, 44 * grow, 44 * grow, a2 + fall * (k % 2 == 0 and 3 or -3) + pi, GREENS[(k + ring2) % 3], 1 - fall)
                    end
                end
            end
        end,
        ready = function(c, r, now)
            for k = 0, 9 do -- new leaves open round the edge
                local a, q = -1.571 + k * TAU / 10, seg(r, k * .045, k * .045 + .25)
                local s = 20 * back(q)
                if q > 0 then c:put(LEAF, cos(a) * 47, sin(a) * 47, s, s, a + (k % 2 == 0 and .5 or -.5), GREENS[k % 4], 1 - seg(r, .75, 1)) end
            end
            for k = 0, 4 do
                local a, q = -1.571 + k * TAU / 5, seg(r, .3, 1)
                if q > 0 then c:put(PETAL, cos(a) * (44 + out(q) * 16), sin(a) * (44 + out(q) * 16) + q * q * 12, 12, 12 * abs(cos(q * 6)), a + q * 2, ROSE, 1 - q) end
            end
            c:halo(0, 0, 54, POLLEN, bump(r, .2, 1) * .5)
        end,
        over = function(c, p, u, i)
            if p < 1 then -- the stem round the edge, with its leaves
                local grow, fade = sm(seg(p, 0, .55)), 1 - seg(p, .82, 1)
                c:arc(0, 0, 42.5, -1.571, -1.571 + TAU * grow, 1.7, STEM, fade, max(3, floor(grow * 30)))
                for k = 0, 11 do
                    local f = k / 12
                    if grow > f then
                        local a, s = -1.571 + f * TAU, back(seg(grow, f, f + .16)) * 15
                        c:put(LEAF, cos(a) * (46 + k % 2 * 3), sin(a) * (46 + k % 2 * 3), s, s, a + (k % 2 == 0 and .9 or -.9), GREENS[k % 4], fade)
                    end
                end
                local q = seg(p, .5, 1)
                for k = 0, 9 do
                    if q > 0 then c:put(PETAL, sin(k * 2.7) * 34 + sin(q * 6 + k) * 8, -14 + q * (64 + k * 3), 10, 10 * (.4 + .6 * abs(cos(q * 8 + k))), q * 5 + k, ROSE, bump(q, 0, 1.0001)) end
                end
            end
            if u >= 1 then return end
            c:halo(0, 0, 72, POLLEN, (1 - u) ^ 2 * .9)
            for k = 0, 21 do
                local q = out(seg(u, k % 4 * .04, 1))
                local a, r = k * TAU / 22 + q * 2.4, 40 + q * (34 + k % 3 * 12)
                c:put(k % 2 == 0 and PETAL or LEAF, cos(a) * r, sin(a) * r + q * q * 10, 15, 15 * (.35 + .65 * abs(cos(q * 7 + k))), a + q * 4, k % 2 == 0 and ROSE or GREENS[k % 3], 1 - q * q)
            end
            for k = 0, 1 do local q = seg(u, k * .16, .8 + k * .2) if q > 0 then c:ring(0, 0, 40 + out(q) * 48, k == 0 and POLLEN or STEM, 1 - q) end end
        end })
end

-- Balance: no panel at all. Everything hangs from brass wire, and the whole thing
-- tips when a trinket comes off and settles when the next one is hooked on.
do
    local BRASS, LIGHT, DIM, RED, IVORY = H"d2a663", H"ffe9bd", H"120c07", H"d8563f", H"f3ead8"
    local WIREDARK, WIRE, SHINE = B("white", 1, { line = true }), B("white", 2, { line = true }), B("white", 3, { line = true })
    local VANE, DISC, EDGE, BACKING = B("L_petal", 4), B(nil, 2, { cut = true }), B("Ffloat_rim", 3), B("Ffloat_base", 1)
    local LEAVES = { RED, IVORY, BRASS }
    local tip, speed, last, sway, swing, spin = 0, 0, 0, { 0, 0 }, { 0, 0 }, 0
    local PX, PY = 154, -7 -- where it all hangs from
    local function Arm(x) -- the arm's height at x, before it tips
        local u = (x - PX) / 128
        return PY + 46 * u * u
    end
    local function Tipped(x, y)
        local dx, dy, c, s = x - PX, y - PY, cos(tip), sin(tip)
        return PX + dx * c - dy * s, PY + dx * s + dy * c
    end
    local function Wire(g, x1, y1, x2, y2, w, a)
        g:line(WIREDARK, x1, y1 + .6, x2, y2 + .6, w + 1.7, DIM, .6 * (a or 1))
        g:line(WIRE, x1, y1, x2, y2, w, BRASS, a)
        g:line(SHINE, x1, y1 - w * .22, x2, y2 - w * .22, w * .36, LIGHT, .8 * (a or 1))
    end
    -- Where the new one is while it swings in, from its place on the hook.
    local function Arriving(p)
        local t = seg(p, .26, 1)
        local wide = (1 - t) ^ 1.6 * cos(t * 13)
        return wide * 28, -74 * (1 - out(t * 1.9)) - abs(wide) * 5, wide * .55, min(1, t * 6)
    end
    Theme("float", { plus = true, loose = true, bare = true, dur = 1.9, udur = 1.8, idle = 40,
        struck = function(st, i, used)
            speed = speed + (i == 1 and 1 or -1) * (used and .22 or .1)
            swing[i] = swing[i] + (used and 2.4 or 0)
        end,
        pose = function(st, i) -- the trinkets ride on the arm
            local x, y = Tipped(CX[i], Arm(CX[i]))
            return x - CX[i] + sin(sway[i]) * 36, Arm(CX[i]) - y
        end,
        live = function(g, st, now)
            local dt = cl(now - last, 0, .05)
            last = now
            local goal = .012 * sin(now * .6) -- it's never quite still
            for i = 1, 2 do
                local p, way = st.p[i], i == 1 and 1 or -1
                -- one side empty: that side lifts
                if p < .34 then goal = goal + way * .06 elseif p < .55 then goal = goal - way * .025 end
                swing[i] = swing[i] + (-(sway[i] - .03 * sin(now * .9 + i * 2)) * 34 - swing[i] * 1.5) * dt
                sway[i] = sway[i] + swing[i] * dt
            end
            speed = speed + ((goal - tip) * 46 - speed * 2.6) * dt
            tip = tip + speed * dt
            spin = spin + dt * (.5 + abs(speed) * 7)

            -- down the sides, and the wire the others are strung on
            local lx, ly = Tipped(24, Arm(24))
            local rx, ry = Tipped(284, Arm(284))
            if st.y1 > 200 then
                local low = 207
                for side = 1, 2 do
                    local ax, ay, bx = side == 1 and lx or rx, side == 1 and ly or ry, side == 1 and 15 or 293
                    local px, py = ax, ay
                    for k = 1, 9 do
                        local f = k / 9
                        local x = mix(ax, bx, f) + (side == 1 and -1 or 1) * sin(f * pi) * (7 + tip * 30)
                        local y = mix(ay, low, f)
                        Wire(g, px, py, x, y, 1.1)
                        px, py = x, y
                    end
                end
                for row = 0, max(0, floor((st.y1 - 233) / 43 + .5) - 1) do
                    Wire(g, 15, low + row * 43, 293, low + row * 43, 1.1)
                    if row > 0 then
                        Wire(g, 15, low + (row - 1) * 43, 15, low + row * 43, 1.1)
                        Wire(g, 293, low + (row - 1) * 43, 293, low + row * 43, 1.1)
                    end
                end
            end
            -- the arm
            local px, py
            for k = 0, 26 do
                local x = 24 + k * 10
                local y = Arm(x)
                x, y = Tipped(x, y)
                if px then Wire(g, px, py, x, y, 2) end
                px, py = x, y
            end
            for side = 1, 2 do -- its ends curl, and each holds a turning vane
                local way, ex, ey = side == 1 and -1 or 1, side == 1 and lx or rx, side == 1 and ly or ry
                local qx, qy = ex, ey
                for k = 1, 7 do
                    local a = k * .72
                    local x, y = ex + way * sin(a) * (5.5 - k * .35), ey + 4.5 - cos(a) * (4.5 - k * .25)
                    if st.y1 < 200 then Wire(g, qx, qy, x, y, 1.6) end
                    qx, qy = x, y
                end
                for n = 1, 2 do
                    local turn = spin * (1 + n * .17) + n * 2 + side
                    local hx, hy = ex + way * (n - 1) * 3, ey + 5
                    local drop = 6 + n * 11
                    local x, y = hx + way * n * 4 + sin(now * .9 + n + side) * 1.6 - tip * 60, hy + drop
                    Wire(g, hx, hy, x, y, .8)
                    g:put(VANE, x, y + 7, 17 - n * 2, (11 - n) * max(.14, abs(cos(turn))), 1.571 + sin(now * .8 + n) * .2, LEAVES[(n + side) % 3 + 1])
                end
            end
            g:arc(PX, PY - 4.5, 4.4, 0, TAU, 1.4, BRASS, 1, 12)
            g:dot(PX, PY, 2.8, DIM, .8)
            g:dot(PX, PY, 2.1, LIGHT, 1)
            -- each trinket's own wire
            for i = 1, 2 do
                local p = st.p[i]
                local hx, hy = Tipped(CX[i], Arm(CX[i]))
                local tx, ty = hx + sin(sway[i]) * 36, CY - 42 + (hy - Arm(CX[i]))
                if p < 1 then
                    local x, y, _, a = Arriving(p)
                    if p < .08 then Wire(g, hx, hy, tx, ty, 1.2)
                    elseif p > .26 then Wire(g, hx, hy, tx + x, ty + y, 1.2, a)
                    else Wire(g, hx, hy, hx + sin(now * 9) * 5, hy + 15, 1.2) end -- the empty hook bobs
                else Wire(g, hx, hy, tx, ty, 1.2) end
                g:dot(hx, hy, 2, LIGHT, 1)
                -- light runs away along the arm when it's hooked on, or struck
                for from = 1, 2 do
                    local q = from == 1 and (p < 1 and seg(p, .42, .9) or 1) or seg(st.u[i], .04, .6)
                    if q > 0 and q < 1 then
                        for way = -1, 1, 2 do
                            for n = 0, 3 do
                                local x = CX[i] + way * (out(q) * 210 - n * 7)
                                if x > 24 and x < 284 then
                                    local ax, ay = Tipped(x, Arm(x))
                                    g:halo(ax, ay, 11 - n * 2, LIGHT, (1 - q) * (1 - n * .22))
                                end
                            end
                        end
                    end
                end
            end
        end,
        icon = function(c, p, a, b, i)
            local way = i == 1 and -1 or 1
            if p < .42 and a then -- unhooked, it tips off and drops away
                local q = seg(p, .05, .42)
                local y, x, turn, fade = q * q * 118, way * q * 14, way * q * q * 1.5, 1 - seg(q, .5, 1)
                c:put(BACKING, x, y, 102.96, 102.96, turn, WHITE, fade)
                c:cut(c:icon(DISC, a, x, y, 78, 78, turn, fade), "Ffloat_mask", x, y, 78, 78, turn)
                c:put(EDGE, x, y, 102.96, 102.96, turn, WHITE, fade)
            end
            if p > .26 then
                local x, y, turn, fade = Arriving(p)
                c:put(BACKING, x, y, 102.96, 102.96, -turn, WHITE, fade)
                c:cut(c:icon(DISC, b, x, y, 78, 78, -turn, fade), "Ffloat_mask", x, y, 78, 78, -turn)
                c:put(EDGE, x, y, 102.96, 102.96, -turn, WHITE, fade)
            end
        end,
        ready = function(c, r, now)
            local q = seg(r, 0, .4) -- a bead of light slides down the wire and rings it
            c:halo(0, mix(-74, -40, inq(q)), 13, LIGHT, q < 1 and 1 or 0)
            c:dot(0, mix(-74, -40, inq(q)), 2, WHITE, q < 1 and 1 or 0)
            local w = seg(r, .36, 1)
            if w > 0 then
                for k = 0, 2 do c:ring(0, 0, 38 + out(w) * (12 + k * 11), k == 1 and IVORY or BRASS, (1 - w) * (1 - k * .2)) end
                c:put(STAR, 0, -41, 62 * (1 - w), 62 * (1 - w), 0, WHITE, 1 - w)
            end
        end,
        over = function(c, p, u, _, now)
            if p < 1 then
                local q = seg(p, .4, .8)
                c:put(STAR, 0, -41, 56 * bump(q, 0, 1), 56 * bump(q, 0, 1), q, WHITE, bump(q, 0, 1)) -- the hook catches
            end
            if u >= 1 then return end
            -- struck like a chime
            local ringing = sin(now * 70) * 1.6 * (1 - u) ^ 2
            c:halo(0, 0, 66, LIGHT, (1 - u) ^ 2 * .9)
            for k = 0, 4 do
                local q = seg(u, k * .1, .52 + k * .12)
                if q > 0 and q < 1 then c:ring(ringing, 0, 38 + out(q) * 52, k % 2 == 0 and BRASS or IVORY, (1 - q) * .95) end
            end
            for k = 0, 23 do
                local a, q = k * TAU / 24, out(seg(u, 0, .7))
                local r1 = 42 + q * 24
                local l = (k % 3 == 0 and 11 or 5) * (1 - q)
                c:line(LINE, cos(a) * r1, sin(a) * r1, cos(a) * (r1 + l), sin(a) * (r1 + l), 1.3, k % 3 == 0 and LIGHT or BRASS, 1 - q)
            end
            for k = 0, 11 do -- and the vanes scatter
                local q = seg(u, k % 3 * .05, 1)
                local a, r = k * TAU / 12 + .2 + q * .9, 40 + out(q) * (34 + k % 3 * 11)
                c:put(VANE, cos(a) * r, sin(a) * r + q * q * 26, 16, 11 * max(.12, abs(cos(q * 9 + k))), a + q * 3, LEAVES[k % 3 + 1], 1 - q * q)
            end
        end })
end

-- Rogue's kit: everything in it is poisoned.
do
    local VENOM, DEEP, PALE, FUME = H"b8f53d", H"6ea317", H"ecffb0", { .15, .2, .09 }
    local POUR, LIP, BEAD = B("L_alem_liq", 3, { masked = true }), B("L_drips", 4, { masked = true }), B("L_dot", 2, { masked = true })
    local RIM = B("d_lit", 4)
    local TRAIL, COIN = B("F_mote", 1, { masked = true }), B(nil, 2, { masked = true })
    local function Splash(c, q, count, speed, seed)
        if q <= 0 or q >= 1 then return end
        for k = 0, count - 1 do
            local a, v = k * TAU / count + sin(k * 9 + seed) * .3, speed * (.55 + (k * 37 + seed * 11) % 45 / 100)
            local vx, vy = cos(a) * v, sin(a) * v - 62
            local t = q * .95
            local x, y, sy = vx * t, vy * t + 190 * t * t, vy + 380 * t
            local s = 5 + k % 3 * 1.5
            c:put(DROP, x, y, s * 3, s * 1.5, atan2(sy, vx), k % 3 == 0 and DEEP or VENOM, min(1, (1 - q) * 2))
        end
    end
    Theme("rogue", { plus = true, dur = 1.65, udur = 1.5, idle = 30,
        live = function(g, st, now)
            local run = Busy(st)
            -- drops that gather at the seam, let go and run down
            for k = 0, 5 do
                local t = now * (.13 + k % 3 * .025) + k * .31
                local n, f = floor(t), t % 1
                local x = 28 + (n * 89 + k * 53) % 252
                local y = st.y0 + 16 + (f < .35 and 0 or inq((f - .35) / .65) * (st.y1 - st.y0 - 32))
                local s = f < .35 and f / .35 or 1
                if f > .35 then g:put(TRAIL, x, y - 16, 3.5, 36, 0, DEEP, .5 * (1 - f)) end
                g:put(BEAD, x, y, 4.5 * s, 6 * s, 0, VENOM, .55 * (1 - seg(f, .9, 1)))
                g:halo(x, y, 8, VENOM, .3 * s * (1 - seg(f, .9, 1)))
            end
            for k = 0, 6 do
                local q = (now * .06 + k / 7) % 1
                local s = 60 + q * 50
                g:put(SMOKEIN, 24 + k * 43 + sin(now * .4 + k) * 12, st.y1 - 4 - q * 74, s, s * .7, k + now * .08, k % 2 == 0 and FUME or DEEP, bump(q, 0, 1.0001) * (k % 2 == 0 and .8 or .09) * (1 + run * .4))
            end
        end,
        icon = function(c, p, a, b, _, now)
            -- poured over from above, turned like a coin, and it runs off again
            local pour, run = sm(seg(p, 0, .34)), sm(seg(p, .6, .98))
            local turn = seg(p, .3, .66)
            local face = cos(turn * pi * 3)
            local w = max(.03, abs(face))
            local id = (turn < .5) and a or b
            c:icon(COIN, id, 0, 0, 78 * w, 78, 0, 1)
            local low = -44 + pour * 92
            local top = -46 + run * 96
            if p < .66 or run > 0 then
                if pour < 1 then
                    c:put(BOXM, 0, (low - 46) / 2, 80 * w, max(.2, low + 46), 0, VENOM, .88)
                    c:put(LIP, sin(now * 2) * 2, low + 11, 84 * w, 26, 0, VENOM, .95)
                elseif run < 1 then
                    c:put(POUR, (now * 24) % 80 - 40, top + 43, 160, 100, 0, WHITE, .9 * (1 - run * .3))
                end
            end
            c:put(BOXM, 0, 0, 80 * w, 80, 0, PALE, bump(p, .42, .6) * .6)
        end,
        ready = function(c, r, now)
            for k = 0, 6 do -- it beads, and drips off the lower edges
                local x = (k - 3) * 9.5
                local q, edge = seg(r, k * 3 % 7 * .05, .7 + k * 3 % 7 * .04), 40 - abs(x)
                local y, s = edge + inq(q) * 56, 7 * min(1, q * 4)
                if q > 0 then
                    c:put(DROP, x, y, s * 2.6, s * 1.5, 1.571, k % 3 == 0 and PALE or VENOM, 1 - seg(q, .75, 1))
                    c:halo(x, y, 9, VENOM, (1 - q) * .6)
                end
            end
            c:put(RIM, 0, 0, 102.96, 102.96, 0, VENOM, bump(r, 0, 1)) -- the edge runs green
            c:halo(0, 0, 54, VENOM, bump(r, 0, .8) * .5)
        end,
        over = function(c, p, u, _, now)
            if p < 1 then
                Splash(c, seg(p, .32, .86), 18, 120, 1)
                Splash(c, seg(p, .58, 1), 10, 80, 4)
                c:halo(0, 0, 58, VENOM, bump(p, .24, .8) * .6)
                local q = seg(p, .4, 1)
                if q > 0 then
                    c:put(RINGS[2][3], 0, 0, 78 + out(q) * 56, 78 + out(q) * 56, 0, VENOM, 1 - q)
                    for k = 0, 6 do
                        local a = k * .9
                        c:put(SMOKEY, cos(a) * (18 + q * 26), sin(a) * (14 + q * 16) - q * 26, 40 + q * 26, 40 + q * 26, k + q, FUME, bump(q, 0, 1.0001) * .7)
                    end
                end
            end
            if u >= 1 then return end
            Cut(c, 0, 0, .7, 190, 17, seg(u, 0, .4), PALE)
            Cut(c, 0, 0, 2.44, 190, 17, seg(u, .1, .5), VENOM)
            c:halo(0, 0, 76, VENOM, bump(u, 0, 1) * .8)
            Splash(c, seg(u, .12, .95), 26, 165, 7)
            for k = 0, 11 do
                local q, a = seg(u, .1 + k % 4 * .05, .8 + k % 4 * .05), -1.571 + (k - 5.5) * .25
                if q > 0 then c:ring(cos(a) * 36 + sin(k * 3 + u * 9) * 4, sin(a) * 36 - out(q) * 34, 2 + k % 3 * 1.3, PALE, 1 - q) end
            end
            for k = 0, 1 do local q = seg(u, .1 + k * .12, .85 + k * .15) if q > 0 then c:ring(0, 0, 36 + out(q) * 52, k == 0 and VENOM or DEEP, 1 - q) end end
        end })
end

-- Strike: hit first.
do
    local RED, PALE, FLASH = H"e82539", H"fff0f1", B("white", 3, { masked = true })
    local SLAT = B(nil, 2, { masked = true })
    Theme("strike", { plus = true, dur = .95, udur = 1.1, idle = 30,
        shake = function(st, now)
            local d = 0
            for i = 1, 2 do
                if st.p[i] > .3 and st.p[i] < .62 then d = max(d, (1 - (st.p[i] - .3) / .32) * 5) end
                if st.u[i] < .35 then d = max(d, (1 - st.u[i] / .35) * 5) end
            end
            return sin(now * 92) * d, cos(now * 71) * d * .5
        end,
        icon = function(c, p, a, b)
            local n = 6
            for j = 0, n - 1 do
                local way, late = j % 2 == 0 and 1 or -1, j * .018
                local away, home = inq(seg(p, .02 + late, .28 + late)), 1 - out(seg(p, .26 + late, .5 + late))
                local y, h = -39 + (j + .5) * 78 / n, 78 / n + .3
                if away < 1 then c:icon(SLAT, a, way * away * 92, y, 78, h, 0, 1, 0, 1, j / n, (j + 1) / n) end
                if home < 1 then c:icon(SLAT, b, -way * home * 92, y, 78, h, 0, 1, 0, 1, j / n, (j + 1) / n) end
            end
            c:put(FLASH, 0, 0, 84, 84, 0, WHITE, bump(p, .24, .54) ^ 2)
        end,
        ready = function(c, r, now)
            Cut(c, 0, -2, -.5, 190, 17, seg(r, 0, .5), WHITE, SLASH)
            Cut(c, 0, 5, -.5, 210, 8, seg(r, .1, .65), RED, SLASH)
            for k = 0, 7 do
                local q, a = seg(r, .1, .8), k * 2.4
                if q > 0 then c:put(SHARD, cos(a) * (26 + out(q) * 34), sin(a) * (20 + out(q) * 26), 9, 9, a + q * 5, k % 2 == 0 and RED or WHITE, 1 - q) end
            end
        end,
        over = function(c, p, u)
            if p < 1 then
                Cut(c, 0, 0, -.5, 250, 30, seg(p, .22, .62), WHITE, SLASH)
                Cut(c, 4, 8, -.42, 270, 14, seg(p, .28, .7), RED, SLASH)
                for k = 0, 9 do -- speed lines
                    local f = seg(p, k * .02, k * .02 + .3)
                    if f > 0 and f < 1 then c:put(SLASH, mix(-120, 120, f) * (k % 2 == 0 and 1 or -1), -42 + k * 9.4, 90, 3.5, 0, k % 3 == 0 and RED or WHITE, bump(f, 0, 1.0001) * .9) end
                end
                local q = seg(p, .36, 1)
                for k = 0, 17 do
                    if q > 0 then
                        local a, v = k * 2.4, 40 + k * 37 % 50
                        c:put(SHARD, cos(a) * (20 + out(q) * v), sin(a) * (14 + out(q) * v * .8), 8 + k % 4 * 3, 8 + k % 4 * 3, a + q * 6, k % 3 == 0 and RED or k % 3 == 1 and WHITE or { .08, .085, .1 }, min(1, (1 - q) * 2))
                    end
                end
            end
            if u >= 1 then return end
            c:halo(0, 0, 84, RED, (1 - u) ^ 2)
            for k = 0, 15 do -- impact spikes
                local l = (50 + out(u * 1.6) * (60 + k * 29 % 40)) * 2
                c:put(RAYS, 0, 0, l, l * 1.5, k * TAU / 16 + .1, k % 2 == 0 and WHITE or RED, (1 - u) * .95)
            end
            Cut(c, 0, 0, .62, 260, 34, seg(u, 0, .45), WHITE, SLASH)
            Cut(c, 0, 0, -.62, 260, 34, seg(u, .1, .55), WHITE, SLASH)
            Cut(c, 0, 6, .55, 280, 14, seg(u, .06, .6), RED, SLASH)
            Cut(c, 0, 6, -.55, 280, 14, seg(u, .16, .7), RED, SLASH)
            for k = 0, 21 do
                local q, a, v = seg(u, .08, 1), k * 2.4, 50 + k * 37 % 60
                if q > 0 then c:put(SHARD, cos(a) * (20 + out(q) * v), sin(a) * (14 + out(q) * v * .8) + q * q * 20, 9 + k % 4 * 4, 9 + k % 4 * 4, a + q * 7, k % 3 == 0 and RED or k % 3 == 1 and WHITE or { .08, .085, .1 }, min(1, (1 - q) * 2)) end
            end
        end })
end

---------------------------------------------------------------- running them

local st = { p = { 1, 1 }, u = { 1, 1 }, r = { 1, 1 }, rang = { -99, -99 }, cx = { 64, 244 }, cy = 88, used = { -99, -99 }, at = { -99, -99 }, hard = { 1, 1 }, old = {}, new = {}, from = { { 154, 140 }, { 154, 140 } }, bag = {}, x0 = 0, y0 = 0, x1 = 308, y1 = 276 }
M.state = st
local open, folded, air, slots, still, since, clear

-- P: what the main file lends. equipped, main, case, mini, behind, Theme(), Clock(),
-- Ground(), Folded(), Height(), Cool(b), Spares(), ItemIcon(id), SlotMask(b), Skin(f).
function M.Start(P)
    M.P = P
    local function Masks(frame)
        local top, low = frame:CreateMaskTexture(), frame:CreateMaskTexture()
        return { top, low }
    end
    open, folded = Canvas(P.case, P.main, "TOPLEFT", "BACKGROUND", Masks(P.case)), Canvas(P.mini, P.main, "TOPLEFT", "BACKGROUND", Masks(P.mini))
    open.keep, folded.keep = true, true
    air = Canvas(P.main, P.main, "TOPLEFT", "BACKGROUND") -- for a theme with no panel: nothing to stay inside of
    slots = {}
    for i, b in ipairs({ P.equipped[13], P.equipped[14] }) do
        slots[i] = { b = b, icon = Canvas(b.art, b.art, "CENTER", "ARTWORK", { P.SlotMask(b) }), rim = Canvas(b.art, b.art, "CENTER", "OVERLAY", { P.SlotMask(b) }), over = Canvas(P.behind, b.art, "CENTER", "ARTWORK") }
        b.liveEnd = function()
            st.p[i] = 1
            b.rim:SetAlpha(1)
            b.base:SetAlpha(1)
            b.liveShake = nil
        end
    end
    P.Skin(function()
        for i = 1, 2 do st.p[i], st.u[i], st.r[i], st.used[i], st.rang[i], st.at[i] = 1, 1, 1, -99, -99, -99 end
        local slot = P.Theme().slot
        st.cx[1], st.cx[2], st.cy = slot.x[1] + slot.w / 2, slot.x[2] + slot.w / 2, slot.h / 2 - slot.y
        for _, s in ipairs(slots) do s.icon.crop = slot.crop end
        still = nil
        local key = P.Theme().liveKey
        if not M.themes[key or ""] or not M.themes[key].live or M.themes[key].loose then return end
        for _, c in ipairs({ open, folded }) do
            c.masks[1]:SetTexture(ART .. "F" .. key .. "_mt", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            c.masks[2]:SetTexture(ART .. "F" .. key .. "_mb", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        end
    end)
end

local function Shape(c, x0, y0, x1, y1)
    if c.sx == x0 and c.sy == y1 then return end
    c.sx, c.sy = x0, y1
    -- 316 by 320, which is more than any panel needs; taller ones stretch it
    local w, h = (x1 - x0) * 316 / 308, max(320, y1 - y0 + 24)
    for k, mask in ipairs(c.masks) do
        mask:ClearAllPoints()
        mask:SetSize(w, h)
        if k == 1 then mask:SetPoint("TOP", c.at, "TOPLEFT", (x0 + x1) / 2, -y0 + 4)
        else mask:SetPoint("BOTTOM", c.at, "TOPLEFT", (x0 + x1) / 2, -y1 - 4) end
    end
end

-- A change of trinket: what the main file calls instead of its own moves.
function M.Changer(key)
    local t = M.themes[key]
    return { t.dur, function(b, old, new, into)
        local i = b.slot == 13 and 1 or 2
        st.p[i], st.old[i], st.new[i], st.at[i], st.hard[i] = 0, old, new, M.P.Clock(), 1.1
        st.bag = M.P.Spares()
        local x, y = nil, nil
        if into and into:IsVisible() then x, y = into:GetCenter() end
        local l, top = M.P.main:GetLeft(), M.P.main:GetTop()
        st.from[i][1], st.from[i][2] = x and l and x - l or 154, y and top and top - y or 138
        b.icon:SetAlpha(0)
        if t.bare then
            b.rim:SetAlpha(0)
            b.base:SetAlpha(0)
        end
        if t.struck then t.struck(st, i) end
    end, function(b, at) st.p[b.slot == 13 and 1 or 2] = min(.9999, at / t.dur) end }
end
function M.Used(b)
    if not b.slot then return end
    local i, t = b.slot == 13 and 1 or 2, M.themes[M.P.Theme().liveKey or ""]
    if not t then return end
    st.used[i], st.u[i], st.at[i], st.hard[i] = M.P.Clock(), 0, M.P.Clock(), 4.2
    if t.struck then t.struck(st, i, true) end
end

local rung = {} -- spare trinkets whose cooldown has just ended
function M.Ready(b)
    if b.slot then st.rang[b.slot == 13 and 1 or 2] = M.P.Clock() return end
    if not b:IsVisible() then return end
    b.ring = b.ring or Canvas(M.P.behind, b, "CENTER", "ARTWORK")
    b.ring.unit, rung[b] = (b.w or 36) / 84, M.P.Clock()
end

local function Empty()
    if clear then return end
    clear = true
    for _, c in ipairs({ open, folded, air, slots[1].icon, slots[1].rim, slots[1].over, slots[2].icon, slots[2].rim, slots[2].over }) do
        c:begin()
        c:finish()
    end
end

-- Every frame. moving is false when animations are off: then it's drawn once, at rest.
function M.Live(dt, moving)
    if not slots then return end
    local P = M.P
    local look = P.Theme()
    local t = M.themes[look.liveKey or ""]
    if not t then return Empty() end
    if not P.main:IsVisible() then return end
    clear = nil
    local mini, ground, now = P.Folded(), P.Ground(), P.Clock()
    local low = mini and 136 or P.Height() -- folded, the small panel's own edge
    for i = 1, 2 do
        st.u[i] = moving and cl((now - st.used[i]) / t.udur) or 1
        st.r[i] = moving and cl((now - st.rang[i]) / 1.1) or 1
        if not moving then st.p[i] = 1 end
    end
    local busy = st.p[1] < 1 or st.p[2] < 1 or st.u[1] < 1 or st.u[2] < 1 or st.r[1] < 1 or st.r[2] < 1
    local cooling = false
    for _, s in ipairs(slots) do
        s.left = P.Cool(s.b)
        cooling = cooling or s.left > 0
    end
    for b, at in pairs(rung) do
        local r = (now - at) / 1.1
        b.ring:begin()
        if moving and r < 1 and b:IsVisible() then t.ready(b.ring, max(0, r), now) else rung[b] = nil end
        b.ring:finish()
    end
    -- At rest it needs fewer pictures a second. Switched off, only when something changed.
    since = (since or 0) + dt
    local state = look.liveKey .. (mini and "m" or "") .. floor(low) .. "/" .. floor(ground * 50)
    if not moving then
        if still == state and not cooling then return end
    elseif not busy and still == state and since < 1 / (cooling and max(20, t.idle) or t.idle) then return end
    local step = cl(floor(since * 60 + .5), 1, 4)
    since, still = 0, state

    local g = t.loose and air or mini and folded or open
    st.x0, st.y0, st.x1, st.y1 = 0, mini and 40 or 0, 308, low
    if not t.loose then Shape(g, st.x0, st.y0, st.x1, st.y1) end
    for _, other in ipairs({ open, folded, air }) do
        if other ~= g then
            other:begin()
            other:finish()
        end
    end
    g:begin()
    g.a = t.loose and 1 or ground
    if g.a > .01 and t.live then t.live(g, st, now, moving and step or 60) end
    g:finish()

    local sx, sy = 0, 0
    if t.shake and busy then sx, sy = t.shake(st, now) end
    for i, s in ipairs(slots) do
        local b, p, u = s.b, st.p[i], st.u[i]
        local wide, tall = (b.art:GetWidth() or 78) / 78, (b.art:GetHeight() or 78) / 78
        s.icon.unit, s.rim.unit, s.icon.tall, s.rim.tall = wide, wide, tall, tall
        for _, c in ipairs({ s.icon, s.rim, s.over }) do c:begin() end
        if b:IsShown() then
            if p < 1 and t.icon then t.icon(s.icon, p, st.old[i], st.new[i], i, now, st)
            elseif t.cool and s.left > 0 then t.cool(s.icon, s.left, now, i, u) end
            if t.rim then t.rim(s.rim, p, u, i, now, st) end
            if t.over then t.over(s.over, p, u, i, now, st, s.left) end
            if st.r[i] < 1 then t.ready(s.over, st.r[i], now) end -- its cooldown has just ended
        end
        for _, c in ipairs({ s.icon, s.rim, s.over }) do c:finish() end
        if t.pose then
            b.dx, b.dy = t.pose(st, i)
            P.Pose(b)
        elseif t.shake and (busy or b.liveShake) then
            b.liveShake = busy or nil
            b.dx, b.dy = busy and sx or 0, busy and sy or 0
            P.Pose(b)
        end
    end
end
