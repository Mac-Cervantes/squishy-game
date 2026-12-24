-- Builds a player's Gift Shop decorations inside their tent. Everything here is for show only.
-- cf is the tent's centre on the ground; -Z is the open front, +Z the back wall with the shelf.
local TentDecor = {}

local CollectionService = game:GetService("CollectionService")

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
local UPSTAIRS = 10.8 -- top of a second floor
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

local build = {}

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
	local at = cf * CFrame.new(0, 0.43, -1.6)
	column(f, 10, 0.08, at, rgb(240, 110, 160))
	column(f, 7.6, 0.1, at, CREAM)
	column(f, 5.2, 0.12, at, rgb(120, 190, 255))
	column(f, 2.4, 0.14, at, rgb(255, 205, 70))
end

function build.Balloons(f, cf, ctx)
	local at = cf * CFrame.new(8.2, 0.4, -5.8)
	for i, o in { { 0, 7.6, 0 }, { -0.9, 6.6, 0.3 }, { 0.8, 6.4, -0.3 } } do
		ball(f, 1.7, at * CFrame.new(o[1], o[2], o[3]), BRIGHT[(i * 2 - 1) % #BRIGHT + 1])
	end
	column(f, 0.12, 5.6, at * CFrame.new(0, 2.8, 0), CREAM)
	column(f, 0.9, 0.5, at * CFrame.new(0, 0.25, 0), rgb(120, 85, 55))
end

function build.Banner(f, cf, ctx)
	block(f, Vector3.new(18.4, 0.12, 0.12), cf * CFrame.new(0, 9.2, -7.7), CREAM)
	for i = 0, 10 do
		block(f, Vector3.new(1.05, 1.05, 0.1), cf * CFrame.new(-8.5 + i * 1.7, 8.55, -7.7) * CFrame.Angles(0, 0, math.pi / 4), BRIGHT[i % #BRIGHT + 1])
	end
end

function build.Lights(f, cf, ctx)
	for _, sx in { -1, 1 } do
		block(f, Vector3.new(0.1, 0.1, 13), cf * CFrame.new(sx * 9.45, 8.9, 0.4), rgb(60, 45, 70))
		for i = 0, 7 do
			ball(f, 0.55, cf * CFrame.new(sx * 9.4, 8.6, -5.6 + i * 1.7), BRIGHT[(i + (sx > 0 and 3 or 0)) % #BRIGHT + 1], Enum.Material.Neon)
		end
	end
end

function build.Lamp(f, cf, ctx)
	local at = cf * CFrame.new(-8.3, 0.4, 1.2)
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
	local board = block(f, Vector3.new(8, 1.7, 0.2), cf * CFrame.new(0, 9.0, 6.85), rgb(40, 30, 60))
	words(board, Enum.NormalId.Front, "SQUISHY!", rgb(255, 120, 200))
	for _, sx in { -1, 1 } do
		ball(f, 0.7, cf * CFrame.new(sx * 4.5, 9.0, 6.8), rgb(120, 220, 255), Enum.Material.Neon)
	end
	block(f, Vector3.new(8.4, 0.14, 0.14), cf * CFrame.new(0, 9.95, 6.8), rgb(255, 120, 200), Enum.Material.Neon)
	block(f, Vector3.new(8.4, 0.14, 0.14), cf * CFrame.new(0, 8.05, 6.8), rgb(255, 120, 200), Enum.Material.Neon)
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
		ball(f, 1.25, cf * CFrame.new(math.cos(t) * 9.2, 0.9 + math.sin(t) * 8.6, -8.7), BRIGHT[i % #BRIGHT + 1])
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
		ball(f, 1, cf * CFrame.new(sx * 9.4, 10.6, -6.9), GOLD, Enum.Material.Metal)
	end
	-- crown on the roof
	local top = cf * CFrame.new(0, 18.6 + ctx.lift, 0)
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
	local at = cf * CFrame.new(0, 13.6 + ctx.lift, -9.4)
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
	spot:SetAttribute("Look", item and ctx.looks[item[1]] or 1)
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
	local run = top - 0.4
	local z0 = -6.6
	solid(part(f, { Name = "Ramp", Size = Vector3.new(2.6, 0.4, run * math.sqrt(2)), Transparency = 1,
		CFrame = cf * CFrame.new(-8.2, 0.4 + run / 2 - 0.25, z0 + run / 2) * CFrame.Angles(-math.pi / 4, 0, 0) }))
	local steps = 13
	for i = 1, steps do
		block(f, Vector3.new(2.6, 0.3, run / steps + 0.1), cf * CFrame.new(-8.2, 0.4 + i * run / steps - 0.15, z0 + (i - 0.5) * run / steps), i % 2 == 0 and WOOD or PLANK, Enum.Material.WoodPlanks)
	end
	block(f, Vector3.new(0.25, 0.25, run * math.sqrt(2)), cf * CFrame.new(-6.85, 0.4 + run / 2 + 2.6, z0 + run / 2) * CFrame.Angles(-math.pi / 4, 0, 0), GOLD, Enum.Material.Metal)
	-- the floor, with a hole over the stairs
	local zTop = z0 + run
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
	if not owned then
		return
	end
	more = more or {}
	local ctx = { owned = owned, lift = lift, colour = more.colour or tent.colour, display = more.display or {}, looks = more.looks or {}, ownerId = more.ownerId or 0 }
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
	f.Parent = tent.model
end

TentDecor.kinds = build

return TentDecor
