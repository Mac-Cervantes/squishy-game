-- Builds a player's Gift Shop decorations inside their tent. Everything here is for show only.
-- cf is the tent's centre on the ground; -Z is the open front, +Z the back wall with the shelf.
local TentDecor = {}

local CollectionService = game:GetService("CollectionService")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local rgb = Color3.fromRGB
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- stands a Roblox cylinder on its end
local CREAM, GOLD, RED = rgb(255, 244, 224), rgb(255, 200, 70), rgb(225, 60, 80)
local BRIGHT = { rgb(255, 92, 110), rgb(255, 205, 70), rgb(110, 225, 130), rgb(100, 190, 255), rgb(205, 130, 255), rgb(255, 150, 60) }

local function part(parent, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		p[k] = v
	end
	p.Parent = parent
	return p
end
local RAISE = Config.TentRaise -- tents are this much taller than the numbers below were first written for
local UPSTAIRS = 10.8 + RAISE -- top of a second floor
local LIFT = 9 -- how far the roof goes up for it
local function solid(p)
	p.CanCollide = true
	return p
end
local function block(parent, size, cf, colour, material)
	return part(parent, { Size = size, CFrame = cf, Color = colour, Material = material or Enum.Material.SmoothPlastic })
end
local function column(parent, d, h, cf, colour, material)
	return part(parent, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, d, d), CFrame = cf * UPRIGHT, Color = colour, Material = material or Enum.Material.SmoothPlastic })
end
local function ball(parent, d, cf, colour, material)
	return part(parent, { Shape = Enum.PartType.Ball, Size = Vector3.new(d, d, d), CFrame = cf, Color = colour, Material = material or Enum.Material.SmoothPlastic })
end
local function glow(p, colour, range, brightness)
	local l = Instance.new("PointLight")
	l.Color = colour
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = p
end
local function words(target, face, text, colour)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = target
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = colour
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.Parent = gui
end

-- an egg-shaped ball: Roblox balls are always round, so soft shapes are a ball mesh stretched over a block
local function soft(parent, size, cf, colour, material)
	local p = part(parent, { Size = size, CFrame = cf, Color = colour, Material = material or Enum.Material.SmoothPlastic })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end
local WOOD = rgb(233, 201, 164)
local LEAF = rgb(127, 194, 155)
local BASE = Config.RoomThemes[1]
local WHITE = rgb(255, 255, 255)
-- the room's colours for a tent painted `colour`
local function themeFor(colour)
	return {
		wall = colour:Lerp(WHITE, BASE.wallMix), back = colour:Lerp(WHITE, BASE.backMix), accent = colour:Lerp(WHITE, BASE.accentMix),
		panel = BASE.panel, trim = BASE.trim, soft = BASE.soft,
	}
end

-- The room every tent has inside, whoever owns it: pale floor (World colours it), wallpaper over panelling on
-- the three walls with the tent's stripes left showing on top, a window in the right wall, and the white cubby
-- shelf the eight shop squishies stand in. Returns { ceiling = the ceiling panel (hidden under a second floor),
-- paint = function(colour) that recolours the wallpaper, shelf back and curtains for a tent of that colour }.
function TentDecor.room(m, cf, colour)
	local T = themeFor(colour)
	local tinted = { wall = {}, back = {}, accent = {} }
	local function tint(kind, p)
		table.insert(tinted[kind], p)
		return p
	end
	local f = Instance.new("Folder")
	f.Name = "Room"
	f.Parent = m
	-- one wall: u runs along it, d is how far a piece stands out from it
	local function wall(side)
		local back = side == 0
		local len = back and 19.2 or 14.3
		local function put(u, y, w, h, d, colour)
			if back then
				return block(f, Vector3.new(w, h, d), cf * CFrame.new(u, y, 7 - d / 2), colour)
			end
			return block(f, Vector3.new(d, h, w), cf * CFrame.new(side * (9.6 - d / 2), y, u - 0.25), colour)
		end
		put(0, 1.9, len, 3, 0.1, T.panel)
		tint("wall", put(0, 6.1 + RAISE / 2, len, 5.4 + RAISE, 0.08, T.wall))
		put(0, 3.45, len, 0.22, 0.2, T.trim)
		put(0, 0.7, len, 0.5, 0.18, T.trim)
		put(0, 8.85 + RAISE, len, 0.2, 0.2, T.trim)
		-- little cream dots on the wallpaper (on the back wall only above the shelf, the rest is behind it)
		for r = 0, math.floor((RAISE + 3.4) / 1.5) do
			local y = 4.5 + r * 1.5
			if not back then
				for i = 0, 6 do
					local u = -6.2 + (r % 2) + i * 2
					column(f, 0.24, 0.06, cf * CFrame.new(side * 9.5, y, u - 0.25) * CFrame.Angles(0, 0, math.pi / 2), T.panel)
				end
			elseif y > 10 then
				for i = 0, 8 do
					column(f, 0.24, 0.06, cf * CFrame.new(-8.5 + (r % 2) + i * 2, y, 6.9) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), T.panel)
				end
			end
		end
	end
	wall(0)
	wall(-1)
	wall(1)
	local ceiling = block(f, Vector3.new(19.2, 0.1, 14.4), cf * CFrame.new(0, 10.33 + RAISE, -0.25), T.panel)
	ceiling.Name = "Ceiling"

	-- the cubby shelf
	-- each cubby is 4 studs clear, so a squishy floats in the middle with room over its head
	-- (they were 3.2 and 2.7, and heads poked into the board above: Mac "The heads are clipping")
	for _, y in { 2.95, 7.25 } do
		block(f, Vector3.new(14.3, 0.3, 2.5), cf * CFrame.new(0, y, 5.6), T.trim).Name = "Board"
	end
	block(f, Vector3.new(14.6, 0.3, 2.6), cf * CFrame.new(0, 11.55, 5.6), T.trim)
	solid(block(f, Vector3.new(14.3, 2.4, 2.3), cf * CFrame.new(0, 1.6, 5.65), T.trim))
	for _, x in { -7, -3.5, 0, 3.5, 7 } do
		block(f, Vector3.new(0.28, 11.3, 2.5), cf * CFrame.new(x, 6.05, 5.6), T.trim)
	end
	tint("back", block(f, Vector3.new(14.3, 8.3, 0.1), cf * CFrame.new(0, 7.25, 6.85), T.back))
	for i = 0, 3 do
		local x = -5.25 + i * 3.5
		block(f, Vector3.new(3, 1.6, 0.14), cf * CFrame.new(x, 1.75, 4.45), T.soft[i + 1])
		tint("accent", ball(f, 0.36, cf * CFrame.new(x, 1.75, 4.36), T.accent))
	end

	-- the window in the right wall: night sky, a moon, tied-back curtains and a flower box
	local w = cf * CFrame.new(9.5, 6.4, -1.6)
	block(f, Vector3.new(0.1, 3.6, 3.6), w, rgb(42, 47, 102))
	column(f, 0.8, 0.06, w * CFrame.new(-0.06, 0.7, -0.3) * CFrame.Angles(0, 0, math.pi / 2), rgb(255, 247, 214), Enum.Material.Neon)
	for _, o in { { 0.9, -0.9 }, { -0.4, 0.7 }, { 0.6, 0.5 }, { -0.8, -0.7 }, { -0.2, -1.2 } } do
		ball(f, 0.14, w * CFrame.new(-0.05, o[1], o[2]), rgb(255, 242, 176), Enum.Material.Neon)
	end
	block(f, Vector3.new(0.18, 3.9, 0.16), w * CFrame.new(-0.06, 0, 0), T.trim)
	block(f, Vector3.new(0.18, 0.16, 3.9), w * CFrame.new(-0.06, 0, 0), T.trim)
	for _, y in { -1.9, 1.9 } do
		block(f, Vector3.new(0.24, 0.25, 4.1), w * CFrame.new(-0.08, y, 0), T.trim)
	end
	for _, z in { -1.95, 1.95 } do
		block(f, Vector3.new(0.24, 4, 0.25), w * CFrame.new(-0.08, 0, z), T.trim)
	end
	block(f, Vector3.new(0.14, 0.14, 5.2), w * CFrame.new(-0.3, 2.25, 0), WOOD)
	for _, sz in { -1, 1 } do
		tint("accent", block(f, Vector3.new(0.2, 2.6, 1.1), w * CFrame.new(-0.35, 0.9, sz * 2.05), T.accent))
		tint("accent", block(f, Vector3.new(0.2, 1.5, 0.6), w * CFrame.new(-0.35, -1.05, sz * 2.3), T.accent))
		block(f, Vector3.new(0.26, 0.2, 0.75), w * CFrame.new(-0.38, -0.3, sz * 2.15), T.trim)
	end
	block(f, Vector3.new(0.7, 0.5, 3.6), w * CFrame.new(-0.4, -2.25, 0), T.trim)
	for i = 0, 5 do
		local z = -1.5 + i * 0.6
		ball(f, 0.5, w * CFrame.new(-0.45, -1.85, z), LEAF)
		ball(f, 0.3, w * CFrame.new(-0.5, -1.6, z), ({ rgb(242, 155, 181), T.soft[3], T.trim })[i % 3 + 1])
	end
	local function paint(to)
		local now = themeFor(to)
		for kind, list in tinted do
			for _, p in list do
				p.Color = now[kind]
			end
		end
	end
	return { ceiling = ceiling, paint = paint }
end

local build = {}

-- Furniture that stands by the left wall goes upstairs to the right wall once the stairs take that wall.
-- Returns the frame to build in (floor level, x = 0 at the wall's middle) and which way the wall is (-1 left, 1 right).
local function byWall(cf, ctx)
	if ctx.owned.Floor2 then
		return cf * CFrame.new(0, UPSTAIRS, 0), 1
	end
	return cf * CFrame.new(0, 0.4, 0), -1
end

function build.Bed(f, cf, ctx)
	local T = themeFor(ctx.colour)
	local at, s = byWall(cf, ctx)
	at = at * CFrame.new(0, 0, -0.1)
	block(f, Vector3.new(3.6, 0.5, 7.6), at * CFrame.new(s * 7.7, 0.75, 0), T.trim)
	for _, z in { -3.5, 3.5 } do
		for _, x in { 6.2, 9.2 } do
			column(f, 0.35, 0.5, at * CFrame.new(s * x, 0.25, z), WOOD)
		end
		block(f, Vector3.new(3.6, 1.7, 0.36), at * CFrame.new(s * 7.7, 1.75, z * 1.086), T.trim)
		ball(f, 0.55, at * CFrame.new(s * 5.95, 2.75, z * 1.086), T.trim)
	end
	block(f, Vector3.new(3.4, 1, 7.4), at * CFrame.new(s * 7.7, 1.45, 0), T.soft[2], Enum.Material.Fabric) -- mattress
	block(f, Vector3.new(0.45, 2.8, 7.6), at * CFrame.new(s * 9.3, 2.7, 0), T.trim) -- back rail
	local lean = CFrame.Angles(0, 0, -s * 0.25)
	for i, c in { T.trim, T.soft[1], T.soft[3], T.accent } do
		soft(f, Vector3.new(1.15, 1.85, 1.85), at * CFrame.new(s * 8.6, 2.75, -3.9 + i * 1.6) * lean, c, Enum.Material.Fabric)
	end
	soft(f, Vector3.new(1.5, 1.2, 1.5), at * CFrame.new(s * 7.3, 2.3, 0.4), T.accent, Enum.Material.Fabric)
	block(f, Vector3.new(2.2, 0.12, 2.3), at * CFrame.new(s * 6.7, 2, -2.2), T.back, Enum.Material.Fabric) -- a throw over the edge
	block(f, Vector3.new(0.12, 1.4, 2.3), at * CFrame.new(s * 5.94, 1.35, -2.2), T.back, Enum.Material.Fabric)
end

function build.Pictures(f, cf, ctx)
	local T = themeFor(ctx.colour)
	local at, s = byWall(cf, ctx)
	for i, c in { T.soft[4], T.soft[3], T.soft[1] } do
		local p = at * CFrame.new(s * 9.42, 6.8, -6.3 + i * 2.8)
		block(f, Vector3.new(0.14, 2.1, 2.1), p, T.trim)
		block(f, Vector3.new(0.1, 1.7, 1.7), p * CFrame.new(-s * 0.06, 0, 0), c)
		column(f, 0.95, 0.06, p * CFrame.new(-s * 0.11, 0, 0) * CFrame.Angles(0, 0, math.pi / 2), T.accent)
	end
end

function build.TeaSet(f, cf, ctx)
	local T = themeFor(ctx.colour)
	local at = cf * CFrame.new(5.6, 0.4, -2.6)
	column(f, 3.3, 0.22, at * CFrame.new(0, 1.9, 0), T.trim)
	column(f, 0.45, 1.8, at * CFrame.new(0, 1, 0), T.trim)
	column(f, 1.7, 0.16, at * CFrame.new(0, 0.1, 0), T.trim)
	column(f, 2.3, 0.05, at * CFrame.new(0, 2.03, 0), T.back)
	-- cake on a stand
	column(f, 1, 0.08, at * CFrame.new(-0.4, 2.15, 0.2), T.trim)
	column(f, 0.8, 0.5, at * CFrame.new(-0.4, 2.45, 0.2), rgb(255, 214, 226))
	column(f, 0.84, 0.1, at * CFrame.new(-0.4, 2.74, 0.2), T.panel)
	ball(f, 0.25, at * CFrame.new(-0.4, 2.9, 0.2), rgb(232, 80, 110))
	-- teapot and two cups
	soft(f, Vector3.new(0.75, 0.7, 0.75), at * CFrame.new(0.8, 2.45, -0.4), T.soft[1])
	column(f, 0.3, 0.1, at * CFrame.new(0.8, 2.82, -0.4), T.trim)
	ball(f, 0.14, at * CFrame.new(0.8, 2.92, -0.4), T.accent)
	block(f, Vector3.new(0.5, 0.12, 0.12), at * CFrame.new(1.25, 2.5, -0.4) * CFrame.Angles(0, 0, 0.55), T.soft[1])
	column(f, 0.42, 0.3, at * CFrame.new(0.6, 2.18, 0.7), T.trim)
	column(f, 0.42, 0.3, at * CFrame.new(-1, 2.18, -0.7), T.trim)
	-- two poufs
	for i, o in { { -2.3, -1 }, { -2.7, 4.5 } } do
		soft(f, Vector3.new(2.2, 1.5, 2.2), at * CFrame.new(o[1], 0.75, o[2]), T.soft[i * 2 - 1], Enum.Material.Fabric)
		soft(f, Vector3.new(0.3, 0.14, 0.3), at * CFrame.new(o[1], 1.47, o[2]), T.trim)
	end
end

function build.FloorLamp(f, cf, ctx)
	local T = themeFor(ctx.colour)
	local at = cf * CFrame.new(8.3, 0.4, 3.4)
	column(f, 1.2, 0.15, at * CFrame.new(0, 0.08, 0), T.trim)
	column(f, 0.14, 5, at * CFrame.new(0, 2.6, 0), T.trim)
	local shade = column(f, 2, 1.5, at * CFrame.new(0, 5.6, 0), rgb(255, 240, 201), Enum.Material.Neon)
	shade.Transparency = 0.15
	column(f, 1.4, 0.2, at * CFrame.new(0, 6.4, 0), rgb(255, 240, 201), Enum.Material.Neon)
	glow(shade, rgb(255, 226, 190), 12, 0.5)
end

function build.Lanterns(f, cf, ctx)
	for _, o in { { 0.6, -2.4, 1.6, rgb(255, 243, 214), 1.6 }, { -1.8, -3.4, 1.1, rgb(255, 219, 230), 2.6 }, { 2.8, -3, 1.2, rgb(223, 245, 234), 3.1 } } do
		local drop = o[5]
		local lantern = ball(f, o[3], cf * CFrame.new(o[1], 10.3 + RAISE - drop, o[2]), o[4], Enum.Material.Neon)
		lantern.Transparency = 0.1
		column(f, 0.06, drop, cf * CFrame.new(o[1], 10.3 + RAISE - drop / 2, o[2]), CREAM)
	end
end

function build.Plant(f, cf, ctx)
	local at = cf * CFrame.new(ctx.owned.Floor2 and -5 or -8, 0.4, -5.6) -- makes room for the stairs
	column(f, 1.8, 1.6, at * CFrame.new(0, 0.8, 0), rgb(200, 110, 70))
	column(f, 2.1, 0.3, at * CFrame.new(0, 1.6, 0), rgb(220, 130, 85))
	column(f, 0.3, 2, at * CFrame.new(0, 2.6, 0), rgb(120, 85, 55))
	for i, o in { { 0, 4.2, 0, 2.2 }, { -0.9, 3.6, 0.3, 1.7 }, { 0.9, 3.7, -0.2, 1.7 }, { 0.1, 3.5, -0.9, 1.5 } } do
		ball(f, o[4], at * CFrame.new(o[1], o[2], o[3]), i % 2 == 0 and rgb(80, 185, 100) or rgb(100, 205, 115))
	end
end

function build.Rug(f, cf, ctx)
	local T = themeFor(ctx.colour)
	local at = cf * CFrame.new(0, 0.43, -1.6)
	column(f, 10, 0.08, at, T.panel, Enum.Material.Fabric)
	column(f, 8.2, 0.1, at, ctx.colour:Lerp(WHITE, 0.7), Enum.Material.Fabric)
	column(f, 6.2, 0.12, at, T.panel, Enum.Material.Fabric)
	for i = 1, 26 do -- a bobble edge
		local a = i / 26 * math.pi * 2
		soft(f, Vector3.new(0.6, 0.24, 0.6), at * CFrame.new(math.cos(a) * 5, 0, math.sin(a) * 5), T.panel, Enum.Material.Fabric)
	end
end

function build.Balloons(f, cf, ctx)
	local at = cf * CFrame.new(8.2, 0.4, -5.8)
	for i, o in { { 0, 7.6, 0 }, { -0.9, 6.6, 0.3 }, { 0.8, 6.4, -0.3 } } do
		ball(f, 1.7, at * CFrame.new(o[1], o[2], o[3]), BRIGHT[(i * 2 - 1) % #BRIGHT + 1])
	end
	column(f, 0.12, 5.6, at * CFrame.new(0, 2.8, 0), CREAM)
	column(f, 0.9, 0.5, at * CFrame.new(0, 0.25, 0), rgb(120, 85, 55))
end

-- Daily Prizes, day 4: a puffy star balloon flying from the top of the front left post, where the whole plaza
-- can see it. Roblox has no star shape, so it is five stretched balls around a middle one.
function build.StarBalloon(f, cf, ctx)
	local PINK = rgb(255, 110, 150)
	local tie = (cf * CFrame.new(-9.4, 10.6 + RAISE, -7.5)).Position
	local star = cf * CFrame.new(-9, 14.4 + RAISE, -9.8)
	local foot = (star * CFrame.new(0, -1.9, 0)).Position
	block(f, Vector3.new(0.1, 0.1, (foot - tie).Magnitude), CFrame.lookAt((tie + foot) / 2, foot), CREAM) -- the string
	soft(f, Vector3.new(2, 2, 1.1), star, PINK)
	for i = 0, 4 do
		local spin = star * CFrame.Angles(0, 0, i / 5 * math.pi * 2)
		soft(f, Vector3.new(1.05, 2.1, 0.8), spin * CFrame.new(0, 1.05, 0), PINK)
	end
	soft(f, Vector3.new(0.5, 0.28, 0.2), star * CFrame.new(-0.45, 0.4, -0.52) * CFrame.Angles(0, 0, 0.5), WHITE) -- a shine
end

-- Daily Prizes, day 7: a giant teddy bear, as tall sitting down as a player standing up. It sits on the left
-- of the floor facing the door (the front is -Z).
function build.Teddy(f, cf, ctx)
	local at = cf * CFrame.new(-4.2, 0.4, 0.8)
	local FUR, PALE, DARK, BOW = rgb(201, 138, 85), rgb(243, 207, 165), rgb(58, 42, 84), rgb(255, 110, 150)
	local F = Enum.Material.Fabric
	soft(f, Vector3.new(3.5, 3.7, 3), at * CFrame.new(0, 2.05, 0), FUR, F) -- body
	soft(f, Vector3.new(2.2, 2.4, 0.8), at * CFrame.new(0, 2, -1.2), PALE, F) -- tummy
	ball(f, 3, at * CFrame.new(0, 4.9, -0.1), FUR, F) -- head
	for _, sx in { -1, 1 } do
		ball(f, 1.2, at * CFrame.new(sx * 1.15, 6.15, 0), FUR, F) -- ears
		soft(f, Vector3.new(0.7, 0.7, 0.3), at * CFrame.new(sx * 1.15, 6.15, -0.5), PALE, F)
		ball(f, 0.34, at * CFrame.new(sx * 0.6, 5.2, -1.48), DARK) -- eyes
		soft(f, Vector3.new(1.15, 2.3, 1.15), at * CFrame.new(sx * 1.95, 2.7, -0.5) * CFrame.Angles(0.5, 0, sx * 0.45), FUR, F) -- arms
		soft(f, Vector3.new(1.4, 1.4, 2.6), at * CFrame.new(sx * 1.25, 0.75, -1.9) * CFrame.Angles(0, -sx * 0.3, 0), FUR, F) -- legs, out in front
		soft(f, Vector3.new(1, 1, 0.3), at * CFrame.new(sx * 1.63, 0.75, -3.1) * CFrame.Angles(0, -sx * 0.3, 0), PALE, F) -- paw pads
	end
	soft(f, Vector3.new(1.4, 1.1, 0.9), at * CFrame.new(0, 4.5, -1.3), PALE, F) -- muzzle
	soft(f, Vector3.new(0.5, 0.36, 0.3), at * CFrame.new(0, 4.75, -1.72), DARK) -- nose
	for _, sx in { -1, 1 } do -- a bow under the chin
		soft(f, Vector3.new(0.9, 0.7, 0.4), at * CFrame.new(sx * 0.5, 3.5, -1.45) * CFrame.Angles(0, 0, sx * 0.3), BOW, F)
	end
	ball(f, 0.42, at * CFrame.new(0, 3.5, -1.55), BOW, F)
end

function build.Banner(f, cf, ctx)
	block(f, Vector3.new(18.4, 0.12, 0.12), cf * CFrame.new(0, 9.2 + RAISE, -7.7), CREAM)
	for i = 0, 10 do
		block(f, Vector3.new(1.05, 1.05, 0.1), cf * CFrame.new(-8.5 + i * 1.7, 8.55 + RAISE, -7.7) * CFrame.Angles(0, 0, math.pi / 4), BRIGHT[i % #BRIGHT + 1])
	end
end

function build.Lights(f, cf, ctx)
	for _, sx in { -1, 1 } do
		block(f, Vector3.new(0.1, 0.1, 13), cf * CFrame.new(sx * 9.45, 8.9 + RAISE, 0.4), rgb(60, 45, 70))
		for i = 0, 7 do
			ball(f, 0.55, cf * CFrame.new(sx * 9.4, 8.6 + RAISE, -5.6 + i * 1.7), BRIGHT[(i + (sx > 0 and 3 or 0)) % #BRIGHT + 1], Enum.Material.Neon)
		end
	end
end

function build.Lamp(f, cf, ctx)
	local at = cf * CFrame.new(-8.3, 0.4, 5.6) -- the back left corner, beside the shelf
	if ctx.owned.Floor2 then
		at = cf * CFrame.new(7.6, UPSTAIRS, -5) -- the stairs take its corner, so it goes upstairs
	end
	column(f, 1.6, 0.4, at * CFrame.new(0, 0.2, 0), GOLD)
	column(f, 1.2, 2.4, at * CFrame.new(0, 1.6, 0), RED)
	column(f, 1.5, 0.25, at * CFrame.new(0, 2.9, 0), GOLD)
	local globe = ball(f, 2.2, at * CFrame.new(0, 4.0, 0), rgb(255, 240, 200), Enum.Material.Neon)
	globe.Transparency = 0.25
	glow(globe, rgb(255, 225, 170), 12, 0.5)
	for i, o in { { -0.4, 3.6, 0.3 }, { 0.4, 3.7, -0.2 }, { 0, 3.5, 0.5 }, { 0.1, 4.0, 0.1 } } do
		ball(f, 0.6, at * CFrame.new(o[1], o[2], o[3]), BRIGHT[i])
	end
	column(f, 1, 0.3, at * CFrame.new(0, 5.2, 0), RED)
end

function build.Neon(f, cf, ctx)
	-- on the back wall, above the shelf
	local y = 12.9
	local board = block(f, Vector3.new(8, 1.7, 0.2), cf * CFrame.new(0, y, 6.8), rgb(40, 30, 60))
	words(board, Enum.NormalId.Front, "SQUISHY!", rgb(255, 120, 200))
	for _, sx in { -1, 1 } do
		ball(f, 0.7, cf * CFrame.new(sx * 4.5, y, 6.75), rgb(120, 220, 255), Enum.Material.Neon)
	end
	block(f, Vector3.new(8.4, 0.14, 0.14), cf * CFrame.new(0, y + 0.95, 6.75), rgb(255, 120, 200), Enum.Material.Neon)
	block(f, Vector3.new(8.4, 0.14, 0.14), cf * CFrame.new(0, y - 0.95, 6.75), rgb(255, 120, 200), Enum.Material.Neon)
end

function build.Trophy(f, cf, ctx)
	local at = cf * CFrame.new(8.3, 0.4, 1.4)
	column(f, 2, 0.4, at * CFrame.new(0, 0.2, 0), GOLD, Enum.Material.Metal)
	column(f, 1.2, 2.4, at * CFrame.new(0, 1.6, 0), GOLD, Enum.Material.Metal)
	column(f, 1.8, 0.3, at * CFrame.new(0, 2.95, 0), GOLD, Enum.Material.Metal)
	local star = at * CFrame.new(0, 4.3, 0)
	for i = 0, 1 do
		block(f, Vector3.new(1.5, 1.5, 0.35), star * CFrame.Angles(0, 0, i * math.pi / 4), rgb(255, 225, 110), Enum.Material.Neon)
	end
end

function build.Starter(f, cf, ctx)
	-- a balloon arch over the way in (the welcome mat is gone: Mac "Do we need the mat? Let's just remove it")
	for i = 0, 20 do
		local t = i / 20 * math.pi
		ball(f, 1.25, cf * CFrame.new(math.cos(t) * 9.2, 0.9 + math.sin(t) * (8.6 + RAISE), -8.7), BRIGHT[i % #BRIGHT + 1])
	end
end

function build.VIP(f, cf, ctx)
	-- a wide lane (Mac: "The rope should be wider"): posts 7.8 apart, were 5.4; the rope itself is thicker too
	block(f, Vector3.new(6.6, 0.1, 9), cf * CFrame.new(0, 0.08, -11.6), RED) -- red carpet out the front
	for _, sx in { -1, 1 } do
		for _, z in { -8.6, -15 } do
			column(f, 0.35, 2.6, cf * CFrame.new(sx * 3.9, 1.3, z), GOLD, Enum.Material.Metal)
			ball(f, 0.6, cf * CFrame.new(sx * 3.9, 2.75, z), GOLD, Enum.Material.Metal)
		end
		block(f, Vector3.new(0.3, 0.3, 6.4), cf * CFrame.new(sx * 3.9, 2.2, -11.8), RED)
		ball(f, 1, cf * CFrame.new(sx * 9.4, 10.6 + RAISE, -6.9), GOLD, Enum.Material.Metal)
	end
	-- crown on the roof
	local top = cf * CFrame.new(0, 18.6 + RAISE + ctx.lift + (ctx.owned.Carousel and 11.2 or 0), 0) -- on top of a carousel
	column(f, 2.6, 0.9, top, GOLD, Enum.Material.Metal)
	for i = 0, 4 do
		local a = i / 5 * math.pi * 2
		ball(f, 0.7, top * CFrame.new(math.cos(a) * 1.15, 0.85, math.sin(a) * 1.15), i % 2 == 0 and RED or rgb(120, 190, 255), Enum.Material.Neon)
	end
end

function build.Ribbon(f, cf, ctx)
	-- a prize rosette on the front left post
	local at = cf * CFrame.new(-9.4, 7.4, -7.5)
	local face = CFrame.Angles(math.pi / 2, 0, 0) -- turns an upright disc to face out of the tent
	column(f, 2.6, 0.2, at * face, rgb(70, 140, 255))
	column(f, 1.9, 0.26, at * face, CREAM)
	column(f, 1.2, 0.32, at * face, GOLD)
	for _, sx in { -1, 1 } do
		block(f, Vector3.new(0.7, 2.6, 0.12), at * CFrame.new(sx * 0.5, -2, 0) * CFrame.Angles(0, 0, sx * 0.22), rgb(70, 140, 255))
	end
end

-- The prize for finding 20 different squishies: a big gold medal on the front right post, across the door
-- from the Welcome Ribbon.
function build.Medal(f, cf, ctx)
	local at = cf * CFrame.new(9.4, 8.2, -7.5)
	local face = CFrame.Angles(math.pi / 2, 0, 0) -- turns an upright disc to face out of the tent
	for _, sx in { -1, 1 } do
		block(f, Vector3.new(0.8, 2.4, 0.12), at * CFrame.new(sx * 0.45, 1.7, 0.05) * CFrame.Angles(0, 0, sx * 0.3), RED)
		block(f, Vector3.new(0.26, 2.4, 0.14), at * CFrame.new(sx * 0.45, 1.7, 0.03) * CFrame.Angles(0, 0, sx * 0.3), CREAM)
	end
	column(f, 2.8, 0.24, at * face, rgb(214, 150, 30), Enum.Material.Metal)
	column(f, 2.3, 0.32, at * face, GOLD, Enum.Material.Metal)
	column(f, 1.1, 0.4, at * face, rgb(255, 236, 170), Enum.Material.Metal)
end

function build.Case(f, cf, ctx)
	local at = cf * CFrame.new(7.3, 0, -10.8) -- out front, right of the door (Mac asked for it outside the tent)
	block(f, Vector3.new(2.2, 1.6, 2.2), at * CFrame.new(0, 0.8, 0), rgb(120, 85, 55), Enum.Material.Wood)
	local glass = block(f, Vector3.new(2, 2.4, 2), at * CFrame.new(0, 2.8, 0), rgb(200, 235, 255))
	glass.Transparency = 0.65
	column(f, 0.5, 0.3, at * CFrame.new(0, 1.75, 0), GOLD, Enum.Material.Metal)
	column(f, 0.2, 0.5, at * CFrame.new(0, 2.1, 0), GOLD, Enum.Material.Metal)
	ball(f, 1.1, at * CFrame.new(0, 2.8, 0), GOLD, Enum.Material.Metal)
	block(f, Vector3.new(2.3, 0.2, 2.3), at * CFrame.new(0, 4.1, 0), rgb(120, 85, 55), Enum.Material.Wood)
end

function build.GoldCase(f, cf, ctx)
	-- a golden squishy statue on the roof's front edge, for everyone to see
	-- (it steps to the end of the name board once the tent has stars, so it does not hide them)
	local at = cf * CFrame.new((ctx.stars or 0) > 0 and 5.6 or 0, 13.6 + RAISE + ctx.lift, -9.4)
	column(f, 2.4, 0.5, at * CFrame.new(0, 0.25, 0), GOLD, Enum.Material.Metal)
	ball(f, 2.6, at * CFrame.new(0, 1.7, 0), GOLD, Enum.Material.Metal)
	ball(f, 1.7, at * CFrame.new(0, 3.4, 0), GOLD, Enum.Material.Metal)
	for _, sx in { -1, 1 } do
		ball(f, 0.7, at * CFrame.new(sx * 0.6, 4.4, 0), GOLD, Enum.Material.Metal)
		ball(f, 0.28, at * CFrame.new(sx * 0.35, 3.55, -0.75), rgb(40, 30, 50))
	end
	local star = at * CFrame.new(0, 5.6, 0)
	for i = 0, 1 do
		block(f, Vector3.new(1, 1, 0.3), star * CFrame.Angles(0, 0, i * math.pi / 4), rgb(255, 225, 110), Enum.Material.Neon)
	end
end

-- A spot that shows one squishy, like a shelf spot, but it never earns Coins: the server only pays for the
-- eight spots of the real shelf. Every client builds the model from the attributes.
local function displaySpot(f, at, ctx, n)
	local item = ctx.display[n]
	local spot = part(f, { Name = "Slot", Size = Vector3.new(1, 0.2, 1), Transparency = 1, CFrame = at * CFrame.Angles(0, math.pi, 0) })
	spot:SetAttribute("Squishy", item and item[1] or "")
	spot:SetAttribute("Look", item and (ctx.lookFor and ctx.lookFor(item[1], item[2], ctx.looks[item[1]]) or ctx.looks[item[1]]) or 1)
	spot:SetAttribute("Rarity", item and item[2] or 0)
	spot:SetAttribute("Owner", ctx.ownerId)
	CollectionService:AddTag(spot, "SquishySlot")
	return spot
end

-- The Grand Trophy Case: out front, left of the door, with the owner's three rarest squishies.
function build.BigCase(f, cf, ctx)
	local at = cf * CFrame.new(-7.3, 0, -10.8)
	local WOOD = rgb(120, 85, 55)
	solid(block(f, Vector3.new(5.6, 1.2, 2.4), at * CFrame.new(0, 0.6, 0), WOOD, Enum.Material.Wood))
	block(f, Vector3.new(5.8, 0.2, 2.6), at * CFrame.new(0, 1.3, 0), GOLD, Enum.Material.Metal)
	local glass = block(f, Vector3.new(5.4, 3.4, 2.2), at * CFrame.new(0, 3.1, 0), rgb(200, 235, 255))
	glass.Transparency = 0.75
	block(f, Vector3.new(5.8, 0.3, 2.6), at * CFrame.new(0, 4.95, 0), WOOD, Enum.Material.Wood)
	local star = at * CFrame.new(0, 5.8, 0)
	for i = 0, 1 do
		block(f, Vector3.new(0.9, 0.9, 0.3), star * CFrame.Angles(0, 0, i * math.pi / 4), rgb(255, 225, 110), Enum.Material.Neon)
	end
	for n = 1, 3 do
		local x = (n - 2) * 1.75
		column(f, 1.4, 0.2, at * CFrame.new(x, 1.5, 0), GOLD, Enum.Material.Metal)
		displaySpot(f, at * CFrame.new(x, 1.6, 0), ctx, n)
	end
end

-- The Second Floor: stairs up the left wall, a floor with a rail, striped walls, and a shelf that shows the
-- owner's next eight squishies (the ones that did not fit on the shop shelf). The roof is lifted by show().
function build.Floor2(f, cf, ctx)
	local WOOD, PLANK = rgb(150, 100, 70), rgb(196, 150, 110)
	local top = UPSTAIRS -- height of the upstairs floor
	-- stairs: a smooth ramp to walk on, with steps drawn over it
	local run = top - 0.4 -- how far up
	local long = 10.4 -- how far along the wall: the tent is only so deep, so a taller room has steeper stairs
	local z0 = -6.6
	local slope = math.atan2(run, long)
	local length = math.sqrt(run * run + long * long)
	solid(part(f, { Name = "Ramp", Size = Vector3.new(2.6, 0.4, length), Transparency = 1,
		CFrame = cf * CFrame.new(-8.2, 0.4 + run / 2 - 0.25, z0 + long / 2) * CFrame.Angles(-slope, 0, 0) }))
	local steps = 16
	for i = 1, steps do
		block(f, Vector3.new(2.6, 0.3, long / steps + 0.1), cf * CFrame.new(-8.2, 0.4 + i * run / steps - 0.15, z0 + (i - 0.5) * long / steps), i % 2 == 0 and WOOD or PLANK, Enum.Material.WoodPlanks)
	end
	block(f, Vector3.new(0.25, 0.25, length), cf * CFrame.new(-6.85, 0.4 + run / 2 + 2.6, z0 + long / 2) * CFrame.Angles(-slope, 0, 0), GOLD, Enum.Material.Metal)
	-- the floor, with a hole over the stairs
	local zTop = z0 + long
	solid(block(f, Vector3.new(16.8, 0.4, 15), cf * CFrame.new(1.6, top - 0.2, 0), PLANK, Enum.Material.WoodPlanks))
	solid(block(f, Vector3.new(3.2, 0.4, 7.5 - zTop), cf * CFrame.new(-8.4, top - 0.2, (7.5 + zTop) / 2), PLANK, Enum.Material.WoodPlanks))
	-- rails along the open front and round the stair hole
	for _, y in { 1.4, 2.6 } do
		solid(block(f, Vector3.new(16.8, 0.25, 0.25), cf * CFrame.new(1.6, top + y, -7.3), GOLD, Enum.Material.Metal))
		solid(block(f, Vector3.new(0.25, 0.25, zTop + 7.3), cf * CFrame.new(-6.7, top + y, (zTop - 7.3) / 2), GOLD, Enum.Material.Metal))
	end
	for j = 0, 6 do
		column(f, 0.3, 2.6, cf * CFrame.new(-6.7 + j * 2.75, top + 1.3, -7.3), GOLD, Enum.Material.Metal)
	end
	-- walls and corner posts, in the tent's colour
	local high = ctx.lift + 0.1 -- up to the lifted roof
	for j = 0, 9 do
		solid(block(f, Vector3.new(2, high, 0.4), cf * CFrame.new(-9 + j * 2, top + high / 2, 7.2), j % 2 == 0 and ctx.colour or CREAM))
	end
	for _, sx in { -1, 1 } do
		for j = 0, 6 do
			solid(block(f, Vector3.new(0.4, high, 2), cf * CFrame.new(sx * 9.8, top + high / 2, -5.6 + j * 2), j % 2 == 0 and CREAM or ctx.colour))
		end
		for _, sz in { -1, 1 } do
			column(f, 0.7, high, cf * CFrame.new(sx * 9.4, top + high / 2, sz * 6.9), CREAM)
		end
	end
	local lamp = ball(f, 1.2, cf * CFrame.new(0, top + high - 0.8, 0), rgb(255, 236, 190), Enum.Material.Neon)
	glow(lamp, rgb(255, 228, 190), 20, 0.6)
	-- the display shelf, glass like the one downstairs
	local GLASS = Color3.fromRGB(190, 230, 255)
	local n = 0
	for row = 0, 1 do
		local y = top + 2.2 + row * 3.2
		local board = block(f, Vector3.new(13.4, 0.3, 2.6), cf * CFrame.new(1.6, y + 0.05, 5.6), GLASS)
		board.Transparency, board.Reflectance = 0.6, 0.15
		for col = 0, 3 do
			n += 1
			displaySpot(f, cf * CFrame.new(-3.2 + col * 3.2, y + 0.2, 5.5), ctx, n + 8)
		end
	end
	for _, x in { -5.1, 8.3 } do
		local side = block(f, Vector3.new(0.3, 6.6, 2.6), cf * CFrame.new(x, top + 3.3, 5.6), GLASS)
		side.Transparency, side.Reflectance = 0.6, 0.15
	end
end

---------------------------------------------------------------- tent pads

-- The pieces the green pad out the front sells, one at a time (Config.TentPads; Mac said yes to the tycoon
-- mock-ups on 2026-12-27, without the Open sign and the checkout counter). For looks only: none earns Coins.
-- Things that move are moved by each client (Main.client: movers): the server builds them standing still in a
-- folder tagged "TentMover" with a part named Root, and says how they move in the folder's Kind.
local function mover(f, kind, cf, root, seed)
	local r = part(f, { Name = "Root", Size = Vector3.new(1, 1, 1), Transparency = 1, CFrame = root })
	f:SetAttribute("Kind", kind)
	f:SetAttribute("Home", cf)
	f:SetAttribute("Seed", seed or 0)
	CollectionService:AddTag(f, "TentMover")
	return r
end

function build.Flag(f, cf, ctx)
	-- a tall pole right of the door; the flag flies across the front of the tent, where the plaza can see it
	local at = cf * CFrame.new(11.6, 0, -9.6)
	column(f, 0.3, 16, at * CFrame.new(0, 8, 0), CREAM)
	column(f, 1.1, 0.4, at * CFrame.new(0, 0.2, 0), rgb(120, 85, 55))
	ball(f, 0.8, at * CFrame.new(0, 16.2, 0), GOLD, Enum.Material.Metal)
	for i = 0, 5 do
		local tall = 2.6 - i * 0.14
		block(f, Vector3.new(0.8, tall, 0.12), at * CFrame.new(-0.5 - i * 0.78, 14.4 + math.sin(i * 1.1) * 0.16, 0), i % 2 == 0 and ctx.colour or CREAM)
	end
end

function build.Mailbox(f, cf, ctx)
	local at = cf * CFrame.new(10.4, 0, -12)
	local BLUE = rgb(74, 163, 255)
	column(f, 0.35, 3, at * CFrame.new(0, 1.5, 0), CREAM)
	block(f, Vector3.new(1.3, 0.7, 2), at * CFrame.new(0, 3.35, 0), BLUE)
	part(f, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(2, 1.3, 1.3), CFrame = at * CFrame.new(0, 3.7, 0) * CFrame.Angles(0, math.pi / 2, 0), Color = BLUE })
	block(f, Vector3.new(0.9, 0.45, 0.06), at * CFrame.new(0, 3.5, -1.02), CREAM) -- the letter slot
	block(f, Vector3.new(0.1, 0.9, 0.12), at * CFrame.new(0.72, 4, -0.4), RED) -- the little flag, up
	block(f, Vector3.new(0.1, 0.4, 0.6), at * CFrame.new(0.72, 4.3, -0.15), RED)
end

function build.PoleLights(f, cf, ctx)
	-- two candy poles out the front, with bulbs strung up to the roof corners and across between the poles.
	-- The bulbs glow but cast no light of their own (lights glared white on a phone).
	local function bulbs(a, b, n, sag)
		for i = 1, n - 1 do
			local t = i / n
			local p = a:Lerp(b, t) - Vector3.new(0, math.sin(t * math.pi) * sag, 0)
			ball(f, 0.45, cf * CFrame.new(p), BRIGHT[i % #BRIGHT + 1], Enum.Material.Neon)
		end
	end
	for _, sx in { -1, 1 } do
		column(f, 0.5, 10, cf * CFrame.new(sx * 9, 5, -16.5), CREAM)
		for i = 0, 5 do
			column(f, 0.54, 0.6, cf * CFrame.new(sx * 9, 1 + i * 1.7, -16.5), RED)
		end
		ball(f, 1, cf * CFrame.new(sx * 9, 10.4, -16.5), GOLD, Enum.Material.Neon)
		bulbs(Vector3.new(sx * 9, 10.2, -16.5), Vector3.new(sx * 9.4, 10 + RAISE, -8.8), 10, 1.4)
	end
	bulbs(Vector3.new(-9, 10.2, -16.5), Vector3.new(9, 10.2, -16.5), 14, 1.8)
end

function build.FancyRoom(f, cf, ctx)
	-- a candy-striped floor and striped wallpaper over the plain room, in soft shades of the tent's paint
	local T = themeFor(ctx.colour)
	local tone = ctx.colour:Lerp(WHITE, 0.72)
	for i = 0, 5 do
		block(f, Vector3.new(3.2, 0.04, 14.3), cf * CFrame.new(-8 + i * 3.2, 0.42, -0.25), i % 2 == 0 and tone or CREAM, Enum.Material.Fabric)
	end
	local low, high = 3.5, 8.7 + RAISE -- from the top of the panelling to the tent's own stripes
	local tall, mid = high - low, (low + high) / 2
	for i = 0, 7 do -- back wall (the shelf covers the middle of it)
		block(f, Vector3.new(1.2, tall, 0.04), cf * CFrame.new(-8.4 + i * 2.4, mid, 6.93), tone)
	end
	for _, sx in { -1, 1 } do
		for i = 0, 5 do
			local z = -6.2 + i * 2.4
			if not (sx == 1 and z > -4.2 and z < 1) then -- the window is in the right wall
				block(f, Vector3.new(0.04, tall, 1.2), cf * CFrame.new(sx * 9.52, mid, z), tone)
			end
		end
		block(f, Vector3.new(0.14, 0.3, 14.3), cf * CFrame.new(sx * 9.44, high + 0.2, -0.25), GOLD, Enum.Material.Metal)
	end
	block(f, Vector3.new(19.2, 0.3, 0.14), cf * CFrame.new(0, high + 0.2, 6.84), GOLD, Enum.Material.Metal)
	-- (T is kept so a later theme can swap the cream)
	local _ = T
end

-- A round little helper in a red cap with a feather duster. It waddles round the tent floor (client).
function build.Helper(f, cf, ctx)
	local MINT, DARK, ROSE = rgb(191, 232, 214), rgb(43, 33, 64), rgb(242, 155, 181)
	local at = cf * CFrame.new(-5, 0.4, -4.5) * CFrame.Angles(0, math.pi, 0) -- its front is -Z; it starts facing the door
	mover(f, "helper", cf, at, 0)
	soft(f, Vector3.new(2.3, 1.9, 2.1), at * CFrame.new(0, 1.05, 0), MINT)
	for _, sx in { -1, 1 } do
		soft(f, Vector3.new(0.8, 0.4, 1), at * CFrame.new(sx * 0.6, 0.2, -0.3), rgb(159, 217, 192))
		soft(f, Vector3.new(0.3, 0.4, 0.2), at * CFrame.new(sx * 0.42, 1.3, -0.95), DARK)
		ball(f, 0.12, at * CFrame.new(sx * 0.42 + 0.06, 1.4, -1.03), WHITE)
		soft(f, Vector3.new(0.36, 0.22, 0.14), at * CFrame.new(sx * 0.75, 0.98, -0.85), ROSE)
	end
	soft(f, Vector3.new(0.3, 0.16, 0.1), at * CFrame.new(0, 1, -1.04), rgb(122, 59, 82))
	column(f, 1.5, 0.3, at * CFrame.new(0, 2.02, -0.05), RED)
	column(f, 1.15, 0.5, at * CFrame.new(0, 2.3, 0), RED)
	block(f, Vector3.new(1.1, 0.12, 0.8), at * CFrame.new(0, 1.93, -0.75), RED)
	ball(f, 0.3, at * CFrame.new(0, 2.6, 0), GOLD)
	ball(f, 0.6, at * CFrame.new(-1.15, 1, -0.35), MINT) -- its hand
	column(f, 0.14, 1.6, at * CFrame.new(-1.5, 1.7, -0.6) * CFrame.Angles(0, 0, 0.5), WOOD)
	for _, o in { { 0, 0, 0 }, { 0.25, 0.1, 0.1 }, { -0.2, 0.15, -0.1 }, { 0.05, 0.3, 0.15 } } do
		soft(f, Vector3.new(0.7, 0.8, 0.7), at * CFrame.new(-1.95 - o[1], 2.5 + o[2], -0.8 - o[3]), rgb(255, 230, 163))
	end
end

-- Two small visitors who walk in from the plaza, look at the shelf and walk out again (client). They buy
-- nothing and pay nothing: the shelf earns what it always did.
local VISITORS = {
	{ shirt = rgb(74, 163, 255), pants = rgb(47, 63, 122), skin = rgb(246, 210, 168), hair = rgb(90, 58, 34) },
	{ shirt = rgb(255, 143, 192), pants = rgb(122, 79, 192), skin = rgb(224, 172, 126), hair = rgb(43, 33, 64), long = true },
}
function build.Customers(f, cf, ctx)
	local DARK = rgb(43, 33, 64)
	for n, look in VISITORS do
		local g = Instance.new("Folder")
		g.Name = "Visitor" .. n
		g.Parent = f
		local S = 0.8 -- smaller than a player
		local at = cf * CFrame.new(n == 1 and -4 or 3, 0.4, 0.8) -- front is -Z; the client turns it to walk
		mover(g, "customer", cf, at, n)
		local function b(size, x, y, z, colour)
			return block(g, size * S, at * CFrame.new(x * S, y * S, z * S), colour)
		end
		for _, sx in { -1, 1 } do
			b(Vector3.new(0.96, 2, 1), sx * 0.52, 1, 0, look.pants)
			b(Vector3.new(0.95, 2, 0.95), sx * 1.5, 3, 0, look.skin)
			soft(g, Vector3.new(0.2, 0.28, 0.1) * S, at * CFrame.new(sx * 0.3 * S, 4.8 * S, -0.72 * S), DARK)
		end
		b(Vector3.new(2, 2, 1), 0, 3, 0, look.shirt)
		column(g, 1.5 * S, 1.3 * S, at * CFrame.new(0, 4.7 * S, 0), look.skin)
		soft(g, Vector3.new(0.5, 0.3, 0.1) * S, at * CFrame.new(0, 4.4 * S, -0.73 * S), rgb(200, 80, 105)) -- a happy open smile
		for _, sx in { -1, 1 } do
			soft(g, Vector3.new(0.3, 0.2, 0.08) * S, at * CFrame.new(sx * 0.52 * S, 4.5 * S, -0.7 * S), rgb(255, 160, 175)) -- rosy cheeks
		end
		soft(g, Vector3.new(1.6, 0.9, 1.6) * S, at * CFrame.new(0, 5.35 * S, 0.05 * S), look.hair)
		if look.long then
			b(Vector3.new(1.5, 1.6, 0.35), 0, 4.6, 0.7, look.hair)
		end
	end
end

-- The big showpiece: a squishy carousel on top of the roof. The part with the riders turns (client).
function build.Carousel(f, cf, ctx)
	local base = cf * CFrame.new(0, 17.6 + RAISE + ctx.lift, 0) -- just above the roof's point
	column(f, 11, 0.6, base * CFrame.new(0, 0.3, 0), RED)
	column(f, 10.4, 0.2, base * CFrame.new(0, 0.65, 0), GOLD, Enum.Material.Metal)
	local g = Instance.new("Folder")
	g.Name = "Turning"
	g.Parent = f
	mover(g, "spin", cf, base, 0)
	column(g, 1, 7, base * CFrame.new(0, 4, 0), GOLD, Enum.Material.Metal)
	for i = 0, 3 do
		column(g, 1.06, 0.4, base * CFrame.new(0, 1.6 + i * 1.5, 0), CREAM)
	end
	local riders = { rgb(242, 155, 181), rgb(255, 230, 163), rgb(191, 224, 247), rgb(191, 232, 214), rgb(217, 200, 245), rgb(255, 179, 122) }
	for i, colour in riders do
		local a = i / #riders * math.pi * 2
		local at = base * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -4.4) -- faces outward
		column(g, 0.16, 6.6, at * CFrame.new(0, 3.9, 0), GOLD, Enum.Material.Metal)
		local s = at * CFrame.new(0, 2.3 + (i % 2), 0)
		soft(g, Vector3.new(2.3, 2, 2.3), s, colour)
		for _, sx in { -1, 1 } do
			soft(g, Vector3.new(0.28, 0.38, 0.16), s * CFrame.new(sx * 0.42, 0.25, -1.02), rgb(43, 33, 64))
			soft(g, Vector3.new(0.6, 0.9, 0.5), s * CFrame.new(sx * 0.7, 1, 0), colour)
		end
	end
	column(g, 12, 0.5, base * CFrame.new(0, 7.3, 0), CREAM)
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		ball(g, 0.5, base * CFrame.new(math.cos(a) * 6, 7, math.sin(a) * 6), i % 2 == 0 and rgb(255, 241, 184) or rgb(255, 154, 213), Enum.Material.Neon)
	end
	-- the canopy: discs stepped up to a point, like the tent's own roof
	for i, d in { 12.4, 9.6, 6.8, 4, 1.6 } do
		column(g, d, 0.7, base * CFrame.new(0, 7.2 + i * 0.7, 0), i % 2 == 1 and ctx.colour or CREAM)
	end
	ball(g, 1.3, base * CFrame.new(0, 11.4, 0), GOLD, Enum.Material.Neon)
end

-- Tent stars (Config.TentStars): five stars over the name board, lit for how much of the tent is built, so the
-- whole plaza can see how far its owner has got. Drawn from parts (two crossed squares), not text, so they
-- show on every phone. No stars yet = no board.
local function starBoard(f, cf, ctx)
	local at = cf * CFrame.new(0, 14.7 + RAISE + ctx.lift, -9)
	block(f, Vector3.new(8.4, 2.1, 0.3), at, rgb(40, 30, 60))
	for i = 1, 5 do
		local lit = i <= ctx.stars
		for turn = 0, 1 do
			block(f, Vector3.new(1.05, 1.05, 0.16), at * CFrame.new(-3.2 + (i - 1) * 1.6, 0, -0.2) * CFrame.Angles(0, 0, turn * math.pi / 4),
				lit and rgb(255, 215, 80) or rgb(86, 76, 118), lit and Enum.Material.Neon or Enum.Material.SmoothPlastic)
		end
	end
end

-- owned = { [id] = true }. Rebuilds the tent's decorations from scratch.
-- more = { colour = the tent's colour now, display = ranked list of { id, rarity }, ownerId = UserId }
function TentDecor.show(tent, owned, more)
	local old = tent.model:FindFirstChild("Decor")
	if old then
		old:Destroy()
	end
	-- a second floor lifts the roof; an empty tent gets its roof back down
	local lift = owned and owned.Floor2 and LIFT or 0
	for _, r in tent.roof do
		r[1].CFrame = r[2] + Vector3.new(0, lift, 0)
	end
	if tent.ceiling then
		tent.ceiling.Transparency = lift > 0 and 1 or 0 -- the upstairs floor is the ceiling then, with the stair hole
	end
	if not owned then
		return
	end
	more = more or {}
	local ctx = { owned = owned, lift = lift, colour = more.colour or tent.colour, display = more.display or {}, looks = more.looks or {}, ownerId = more.ownerId or 0, stars = more.stars or 0 }
	local f = Instance.new("Folder")
	f.Name = "Decor"
	for id in owned do
		if build[id] then
			local g = Instance.new("Folder")
			g.Name = id
			g.Parent = f
			build[id](g, tent.cf, ctx)
		end
	end
	if ctx.stars > 0 then
		local g = Instance.new("Folder")
		g.Name = "Stars"
		g.Parent = f
		starBoard(g, tent.cf, ctx)
	end
	f.Parent = tent.model
end

TentDecor.kinds = build

return TentDecor
