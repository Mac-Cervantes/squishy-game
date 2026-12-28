-- Builds the night carnival from code: plaza, capsule machine, ring of tent shops, string lights,
-- and a Ferris wheel and big top in the distance. Nothing here needs a model from the store.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local TentDecor = require(script.Parent.TentDecor)

local World = {}
World.MachineScale = 1.3

local rgb = Color3.fromRGB
local BULBS = { rgb(255, 92, 110), rgb(255, 205, 70), rgb(110, 225, 130), rgb(100, 190, 255), rgb(205, 130, 255), rgb(255, 150, 60) }
local TENTS = { rgb(235, 72, 88), rgb(70, 150, 240), rgb(245, 170, 50), rgb(90, 200, 120), rgb(180, 110, 240), rgb(240, 110, 170), rgb(60, 195, 200), rgb(240, 120, 60) }
local CREAM = rgb(255, 246, 232)
local GOLD = rgb(255, 200, 70)
local SETCOLS = {} -- the capsules in the globe come in the seven set colours
do
	local names = {}
	for name in Config.SetColours do
		table.insert(names, name)
	end
	table.sort(names) -- a fixed order, so the globe looks the same on every server
	for _, name in names do
		table.insert(SETCOLS, Config.SetColours[name])
	end
end
local TENT_RADIUS = 68 -- far enough out that 16 tents, 22 studs wide, stand side by side
-- The tents leave a doorway on the west side, where the Capsule Drop gate stands (Mac, 2026-12-25: "move the
-- entrance between two tents"). The other gaps close up a little to make the room.
local GATE_GAP = math.rad(16)
local function tentAngle(i)
	local n = Config.TentCount
	local step = (math.pi * 2 - GATE_GAP) / n
	local last = math.floor(n * 3 / 4) -- the last tent before due west
	if i <= last then
		return math.pi * 1.5 - GATE_GAP / 2 - (last - i + 0.5) * step
	end
	return math.pi * 1.5 + GATE_GAP / 2 + (i - last - 0.5) * step
end
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- stands a Roblox cylinder on its end

local root

local function part(props, parent)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	p.CastShadow = false
	for k, v in props do
		p[k] = v
	end
	p.Parent = parent or root
	return p
end

local function block(size, cf, colour, parent, extra)
	local props = { Size = size, CFrame = cf, Color = colour }
	for k, v in extra or {} do
		props[k] = v
	end
	return part(props, parent)
end

-- a cylinder standing upright: d wide, h tall, centred at cf
local function column(d, h, cf, colour, parent, extra)
	local props = { Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, d, d), CFrame = cf * UPRIGHT, Color = colour }
	for k, v in extra or {} do
		props[k] = v
	end
	return part(props, parent)
end

local function ball(d, cf, colour, parent, extra)
	local props = { Shape = Enum.PartType.Ball, Size = Vector3.new(d, d, d), CFrame = cf, Color = colour }
	for k, v in extra or {} do
		props[k] = v
	end
	return part(props, parent)
end

local function bulb(cf, i, parent, d)
	return ball(d or 0.7, cf, BULBS[(i - 1) % #BULBS + 1], parent, { Material = Enum.Material.Neon, CanCollide = false, CanQuery = false, CanTouch = false, Name = "Bulb" })
end

local function light(parent, colour, range, brightness)
	local l = Instance.new("PointLight")
	l.Color = colour
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = parent
	return l
end

-- text painted on one face of a part
local function sign(target, face, text, colour, font)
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
	label.Font = font or Enum.Font.FredokaOne
	label.Parent = gui
	return label
end

local function lighting()
	Lighting.ClockTime = 0
	Lighting.GeographicLatitude = 20
	-- Kept dim on purpose. The first version was so bright that the plaza glared pure white on a phone.
	Lighting.Brightness = 0.8
	Lighting.Ambient = rgb(72, 72, 104)
	Lighting.OutdoorAmbient = rgb(58, 62, 96)
	Lighting.ColorShift_Top = rgb(140, 150, 255)
	Lighting.GlobalShadows = false
	Lighting.FogColor = rgb(24, 22, 60)
	Lighting.FogStart = 220
	Lighting.FogEnd = 900
	Lighting.ExposureCompensation = -0.15
	for _, c in Lighting:GetChildren() do
		if c:IsA("Sky") or c:IsA("PostEffect") or c:IsA("Atmosphere") then
			c:Destroy()
		end
	end
	local sky = Instance.new("Sky")
	sky.StarCount = 3000
	sky.CelestialBodiesShown = true
	sky.Parent = Lighting
	-- no bloom: it turned every lit surface into a white smear
end

local function ground()
	block(Vector3.new(700, 4, 700), CFrame.new(0, -2.2, 0), rgb(38, 92, 74), nil, { Material = Enum.Material.Grass, Name = "Grass" })
	column(172, 0.4, CFrame.new(0, -0.2, 0), rgb(112, 88, 84), nil, { Name = "Midway" })
	column(100, 0.4, CFrame.new(0, -0.1, 0), rgb(168, 132, 110), nil, { Name = "Plaza" })
	-- One round rug under both machines (Mac: "Underneath it like half red half purple and gold rim"): the
	-- front half, under the Coin machine, red; the back half, under the Gold machine, purple; a gold rim.
	-- Roblox has no half-disc, so each half is a fan of thin slabs from the middle; the rim is a wider gold disc.
	do
		local R, N = 22, 36
		local c = CFrame.new(0, 0, -12) -- half way between the two machines
		column(R * 2 + 2.4, 0.4, c * CFrame.new(0, -0.07, 0), GOLD, nil, { Name = "RugRim" })
		local w = 2 * R * math.tan(math.pi / N / 2)
		for half = 0, 1 do
			local colour = half == 0 and rgb(196, 84, 108) or rgb(128, 84, 196)
			local turn = c * CFrame.Angles(0, half * math.pi, 0) -- half 0 fans out toward +Z (the front)
			for i = 2, N - 1 do -- (the first and last slices are covered by the two flat slabs below)
				local a = (i - 0.5) / N * math.pi -- 0..180 degrees across the half, measured from +X
				-- each slab starts far enough out that its corners stop at the dividing line
				local r0 = (w / 2) / math.tan(math.min(a, math.pi - a))
				local slab = block(Vector3.new(R - r0, 0.4, w), turn * CFrame.Angles(0, -a, 0) * CFrame.new((R + r0) / 2, -0.03, 0), colour, nil, { Name = half == 0 and "MachineRug" or "GoldRug" })
				slab.CanCollide = false
			end
			-- the two slabs along the dividing line lie flat against it, so neither colour crosses into the other
			for _, sx in { -1, 1 } do
				block(Vector3.new(R, 0.4, w), turn * CFrame.new(sx * R / 2, -0.03, w / 2), colour, nil, { Name = half == 0 and "MachineRug" or "GoldRug", CanCollide = false })
			end
		end
	end
	-- You cannot walk off into the dark: a fence runs round the carnival just behind the tents, with
	-- an unseen wall above it. (The first wall was 180 studs out, in the middle of nowhere.)
	local n, r = 32, 92
	local len = 2 * r * math.tan(math.pi / n) + 0.6
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		local at = CFrame.new(math.sin(a) * r, 0, math.cos(a) * r) * CFrame.Angles(0, a, 0)
		block(Vector3.new(len, 60, 2), at * CFrame.new(0, 30, 1), CREAM, nil, { Transparency = 1, Name = "Edge" })
		block(Vector3.new(len, 0.6, 0.6), at * CFrame.new(0, 3.4, 0), TENTS[i % #TENTS + 1], nil, { Name = "FenceRail" })
		block(Vector3.new(len, 0.6, 0.6), at * CFrame.new(0, 1.6, 0), CREAM, nil, { Name = "FenceRail" })
		column(1, 4.6, at * CFrame.new(len / 2 - 0.3, 2.3, 0), CREAM, nil, { Name = "FencePost" })
		bulb(at * CFrame.new(len / 2 - 0.3, 5, 0), i + 1, nil, 0.9)
	end
end

-- opts (all optional) make the second, Gold machine: name, at, scale, body colour, the two signs, ball colours.
local function machine(opts)
	opts = opts or {}
	local m = Instance.new("Model")
	m.Name = opts.name or "CapsuleMachine"
	m.Parent = root
	local at = opts.at or CFrame.new(0, 0, -4) -- front of the machine faces +Z, toward where players spawn
	local S = opts.scale or World.MachineScale -- the machine is the star of the plaza, so it is built big
	m:SetAttribute("Scale", S)
	m:SetAttribute("Front", (at * CFrame.new(0, 0, 1)).Position - at.Position) -- you can only use it from its front half
	local function P(x, y, z)
		return at * CFrame.new(x * S, y * S, z * S)
	end
	local function V(x, y, z)
		return Vector3.new(x * S, y * S, z * S)
	end
	local RED = opts.body or rgb(240, 70, 90)

	local DARK = rgb(40, 30, 50)
	local METAL = { Material = Enum.Material.Metal }

	-- A classic gumball-machine shape: round red body, gold trim, glass globe, red cap, lit sign.
	column(10 * S, 0.5 * S, P(0, 0.25, 0), GOLD, m, { Name = "Step" })
	column(7.4 * S, 0.7 * S, P(0, 0.85, 0), RED:Lerp(Color3.new(0, 0, 0), 0.17), m, { Name = "Foot" })
	local base = column(6.6 * S, 5.6 * S, P(0, 3.9, 0), RED, m, { Name = "Base" })
	column(7 * S, 0.4 * S, P(0, 1.35, 0), GOLD, m, METAL)
	column(7 * S, 0.4 * S, P(0, 6.7, 0), GOLD, m, METAL)

	-- front panel: price on top, coin slot on the left, crank on the right
	block(V(4.2, 3.6, 1.2), P(0, 4.7, 2.85), GOLD, m, { Name = "Plate", Material = Enum.Material.Metal })
	local price = block(V(3.8, 0.7, 0.1), P(0, 6.0, 3.47), rgb(60, 36, 80), m, { Name = "Price" })
	sign(price, Enum.NormalId.Back, opts.price or (tostring(Config.BasicPrice) .. " Coins"), rgb(255, 232, 150))
	block(V(0.9, 1.7, 0.1), P(-1.2, 4.5, 3.47), rgb(250, 250, 255), m, METAL)
	block(V(0.35, 1.2, 0.15), P(-1.2, 4.5, 3.52), DARK, m, { Name = "Slot" }) -- the client flies the coin here

	-- the crank: the client turns this whole model around the hub
	local crank = Instance.new("Model")
	crank.Name = "Crank"
	crank.Parent = m
	local hubAt = P(0.75, 4.4, 3.65)
	local hub = part({ Shape = Enum.PartType.Cylinder, Size = V(0.4, 1.9, 1.9), CFrame = hubAt * CFrame.Angles(0, math.pi / 2, 0), Color = rgb(250, 250, 255), Material = Enum.Material.Metal, Name = "Hub" }, crank)
	block(V(0.45, 1.9, 0.35), hubAt * CFrame.new(0, 0, 0.35 * S), RED, crank)
	ball(0.7 * S, hubAt * CFrame.new(0, 0.85 * S, 0.5 * S), RED, crank)
	ball(0.7 * S, hubAt * CFrame.new(0, -0.85 * S, 0.5 * S), RED, crank)
	crank.PrimaryPart = hub

	-- where the capsule comes out, and the tray that catches it
	block(V(2.7, 1.8, 0.9), P(0, 2.2, 2.9), GOLD, m, METAL)
	block(V(2.2, 1.4, 0.9), P(0, 2.15, 2.97), DARK, m, { Name = "Chute" }) -- the capsule starts here
	block(V(2.7, 0.3, 1.7), P(0, 1.2, 4.1), GOLD, m, { Name = "Tray", Material = Enum.Material.Metal }) -- and lands here
	block(V(2.7, 0.7, 0.25), P(0, 1.4, 4.95), GOLD, m, METAL)
	for _, sx in { -1, 1 } do
		block(V(0.25, 0.7, 1.7), P(sx * 1.35, 1.4, 4.1), GOLD, m, METAL)
	end

	-- the globe of capsules. SmoothPlastic, because Glass was invisible on a phone.
	column(5.4 * S, 0.8 * S, P(0, 7.1, 0), GOLD, m, METAL)
	local dome = ball(9 * S, P(0, 11.5, 0), rgb(200, 235, 255), m, { Name = "Dome", Transparency = 0.6, CanCollide = false })
	light(dome, rgb(255, 230, 190), 36, 0.8)
	local balls = Instance.new("Folder")
	balls.Name = "Balls"
	balls.Parent = m
	local rng = Random.new(7)
	for i = 1, 30 do
		-- piled in the lower half of the globe
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, 3.4)
		local y = rng:NextNumber(-3.3, -0.2)
		r = math.min(r, math.sqrt(math.max(0, 13.7 - y * y)) * 0.95)
		local b = ball(1.4 * S, P(math.cos(a) * r, 11.5 + y, math.sin(a) * r), (opts.balls or SETCOLS)[i % #(opts.balls or SETCOLS) + 1], balls, { CanCollide = false, CanQuery = false, CanTouch = false })
		b.Name = "Ball"
	end
	column(4.2 * S, 0.9 * S, P(0, 15.9, 0), RED, m)
	column(4.6 * S, 0.3 * S, P(0, 15.5, 0), GOLD, m, METAL)
	ball(1.3 * S, P(0, 16.7, 0), GOLD, m)

	-- lit sign on top and chasing bulbs
	column(0.5 * S, 1.2 * S, P(0, 17.6, 0), GOLD, m)
	local board = block(V(8, 2, 0.5), P(0, 19.2, 0), rgb(60, 36, 80), m, { Name = "Sign" })
	sign(board, Enum.NormalId.Back, opts.sign or "CAPSULES", rgb(255, 232, 150))
	local bulbs = Instance.new("Folder")
	bulbs.Name = "Bulbs"
	bulbs.Parent = m
	local n = 0
	for i = 0, 7 do
		for _, y in { 18.0, 20.4 } do
			n += 1
			bulb(P(-3.85 + i * 1.1, y, 0.15), n, bulbs, 0.5 * S)
		end
	end
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		n += 1
		bulb(P(math.cos(a) * 3.55, 6.7, math.sin(a) * 3.55), n, bulbs, 0.5 * S)
	end
	m.PrimaryPart = base
	return m
end

local function lightPoles()
	local n = 12
	local tops = {}
	for i = 1, n do
		local a = (i - 0.5) / n * math.pi * 2
		-- The four poles beside the ride gate (west) and the Squish Press (east) stand further apart, so each has
		-- an open front (Mac, 2026-12-25: "give the machine and ride some space").
		-- The two on the west stand further aside again, clear of the paved walk to the gate.
		if i == 3 then
			a -= math.rad(10)
		elseif i == 4 then
			a += math.rad(10)
		elseif i == 9 then
			a -= math.rad(13)
		elseif i == 10 then
			a += math.rad(13)
		end
		local at = CFrame.new(math.sin(a) * 34, 0, math.cos(a) * 34)
		column(0.8, 14, at * CFrame.new(0, 7, 0), rgb(250, 240, 225), nil, { Name = "Pole" })
		local lamp = ball(1.8, at * CFrame.new(0, 14.6, 0), rgb(255, 236, 190), nil, { Material = Enum.Material.Neon, Name = "Lamp" })
		light(lamp, rgb(255, 226, 180), 30, 0.45)
		-- (no balloons on the poles: from the plaza they hid the shop signs)
		tops[i] = (at * CFrame.new(0, 14, 0)).Position
	end
	-- strings of bulbs sagging between the poles, and across the plaza to the machine
	local k = 0
	local function strand(a, b, count, sag, d)
		for j = 1, count do
			local t = j / (count + 1)
			local p = a:Lerp(b, t) - Vector3.new(0, math.sin(t * math.pi) * sag, 0)
			k += 1
			bulb(CFrame.new(p), k, nil, d)
		end
	end
	for i = 1, n do
		-- No string across the front of the ride gate (poles 9 to 10), and smaller bulbs on the strings either
		-- side of it, so the gate is the brightest thing on that side.
		if i ~= 9 then
			strand(tops[i], tops[i % n + 1], 6, 2.2, (i == 8 or i == 10) and 0.4 or nil)
		end
	end
	for i = 1, n, 2 do
		strand(tops[i], Vector3.new(0, 22.4 * World.MachineScale, -4), 9, 2.5)
	end
end

-- Shelf spots that are still to buy (Config.SpotPrices). Each cubby gets a small tag, drawn from plain shapes
-- (emoji have shown as empty boxes on iPhone): a padlock and its price, or a green plus on the next one to
-- buy. The server switches them (Main: showSpots). They show from close by only.
local GREEN = rgb(77, 255, 134)
local function guiFrame(parent, props)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in props do
		f[k] = v
	end
	f.Parent = parent
	return f
end
local function guiRound(o, scale)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale, 0)
	c.Parent = o
end
local function guiText(parent, props)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = Color3.new(1, 1, 1)
	for k, v in props do
		t[k] = v
	end
	t.Parent = parent
	local s = Instance.new("UIStroke")
	s.Color = rgb(40, 28, 60)
	s.Thickness = 2
	s.Parent = t
	return t
end
-- a gold coin and a number, side by side
local function priceRow(parent, y, h)
	local row = guiFrame(parent, { Name = "PriceRow", Size = UDim2.fromScale(1, h), Position = UDim2.fromScale(0, y), BackgroundTransparency = 1 })
	local coin = guiFrame(row, { Name = "Coin", Size = UDim2.fromScale(0.8, 0.8), SizeConstraint = Enum.SizeConstraint.RelativeYY, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.36, 0.5), BackgroundColor3 = GOLD })
	guiRound(coin, 0.5)
	return guiText(row, { Name = "Price", Size = UDim2.fromScale(0.6, 1), Position = UDim2.fromScale(0.4, 0), Text = "", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = rgb(255, 226, 122) })
end
local function spotTag(cf, parent)
	local holder = part({ Name = "SpotTag", Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CFrame = cf }, parent)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Tag"
	gui.Size = UDim2.fromScale(2.6, 3)
	gui.MaxDistance = 40
	gui.LightInfluence = 0
	gui.Enabled = false
	gui.Parent = holder
	-- the padlock: a hoop with a block over its lower half
	local lock = guiFrame(gui, { Name = "Lock", Size = UDim2.fromScale(1, 0.62), BackgroundTransparency = 1 })
	local hoop = guiFrame(lock, { Size = UDim2.fromScale(0.5, 0.5), SizeConstraint = Enum.SizeConstraint.RelativeYY, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.1), BackgroundTransparency = 1 })
	guiRound(hoop, 0.5)
	local ring = Instance.new("UIStroke")
	ring.Color = rgb(214, 217, 238)
	ring.Thickness = 4
	ring.Parent = hoop
	local body = guiFrame(lock, { Size = UDim2.fromScale(0.78, 0.52), SizeConstraint = Enum.SizeConstraint.RelativeYY, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.98), BackgroundColor3 = rgb(214, 217, 238) })
	guiRound(body, 0.2)
	local plus = guiText(gui, { Name = "Plus", Size = UDim2.fromScale(1, 0.62), Text = "+", TextColor3 = GREEN, Visible = false })
	local price = priceRow(gui, 0.66, 0.32)
	return { gui = gui, lock = lock, plus = plus, price = price }
end

local function tent(i)
	local a = tentAngle(i)
	local pos = Vector3.new(math.sin(a) * TENT_RADIUS, 0, math.cos(a) * TENT_RADIUS)
	local cf = CFrame.lookAt(pos, Vector3.new(0, 0, 0)) -- -Z is the open front, facing the plaza
	local colour = TENTS[(i - 1) % #TENTS + 1]
	local m = Instance.new("Model")
	m.Name = "Tent" .. i
	m.Parent = root
	-- tints: every part in the tent's own colour (the owner can repaint them). roof: every part that lifts when a
	-- second floor is added, with where it sits on a one-floor tent.
	local tints, roof = {}, {}
	local function tinted(p, yes)
		if yes then
			table.insert(tints, p)
		end
		return p
	end
	local function onRoof(p)
		table.insert(roof, { p, p.CFrame })
		return p
	end

	local R = Config.TentRaise -- taller walls: everything from the wall tops up sits this much higher
	block(Vector3.new(20, 0.4, 15), cf * CFrame.new(0, 0.2, 0), Config.RoomThemes[1].floor, m, { Name = "Floor", Material = Enum.Material.WoodPlanks })
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			column(0.7, 10 + R, cf * CFrame.new(sx * 9.4, 5.2 + R / 2, sz * 6.9), CREAM, m)
		end
	end
	-- striped roof, stepped up to a point
	local sizes = { { 22, 17 }, { 17, 13 }, { 12, 9 }, { 7, 5 }, { 2.5, 2 } }
	for j, s in sizes do
		onRoof(tinted(block(Vector3.new(s[1], 1.3, s[2]), cf * CFrame.new(0, 10.3 + R + j * 1.25, 0), j % 2 == 1 and colour or CREAM, m, { CanCollide = false }), j % 2 == 1))
	end
	onRoof(ball(1.2, cf * CFrame.new(0, 17.6 + R, 0), GOLD, m, { CanCollide = false }))
	-- scalloped edge along the front
	for j = 0, 10 do
		tinted(ball(2, cf * CFrame.new(-10 + j * 2, 10.4 + R, -8.3), j % 2 == 0 and CREAM or colour, m, { CanCollide = false }), j % 2 == 1)
	end
	-- striped back wall
	for j = 0, 9 do
		tinted(block(Vector3.new(2, 10 + R, 0.4), cf * CFrame.new(-9 + j * 2, 5.4 + R / 2, 7.2), j % 2 == 0 and colour or CREAM, m), j % 2 == 0)
	end
	-- striped side walls, so the only way in is the open front
	for _, sx in { -1, 1 } do
		for j = 0, 6 do
			tinted(block(Vector3.new(0.4, 10 + R, 2), cf * CFrame.new(sx * 9.8, 5.4 + R / 2, -5.6 + j * 2), j % 2 == 0 and CREAM or colour, m), j % 2 == 1)
		end
	end
	local lamp = ball(1.2, cf * CFrame.new(0, 9.6 + R, 0), rgb(255, 236, 190), m, { Material = Enum.Material.Neon, CanCollide = false })
	light(lamp, rgb(255, 228, 190), 22, 0.6)
	-- a soft fill light low in the room, toward the door: the lamp alone left the floor and the front half dark
	-- (Mac, 2026-12-27: "It's dark in the tent"). Kept gentle; a bright one glared white on a phone.
	local fill = Instance.new("Attachment")
	fill.Name = "Fill"
	fill.Position = Vector3.new(0, -(5 + R), -3)
	fill.Parent = lamp
	-- 0.7 at range 20 washed the white room out to pure white on Mac's phone (2026-12-27: "Tents are too bright
	-- now"); this sits between that and the old dark.
	light(fill, rgb(255, 236, 210), 16, 0.28)
	for j = 0, 8 do
		bulb(cf * CFrame.new(-9.2 + j * 2.3, 9.3 + R, -7.6), i + j, m, 0.6)
	end

	-- the inside is a cozy room: wallpaper, panelling, a window and a white cubby shelf with two boards, four
	-- spots each (the boards sit where the glass ones did, so the squishies and their stars are where they were)
	local room = TentDecor.room(m, cf, colour)
	local slots = {}
	for row = 0, 1 do
		local y = 2.9 + row * 4.3
		for col = 0, 3 do
			local slot = part({
				Name = "Slot",
				Size = Vector3.new(1, 0.2, 1),
				Transparency = 1,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				-- squishy faces look toward +Z of their spot, so turn the spot to face the plaza
				CFrame = cf * CFrame.new(-5.25 + col * 3.5, y + 0.2, 5.5) * CFrame.Angles(0, math.pi, 0),
			}, m)
			slot:SetAttribute("Squishy", "")
			slot:SetAttribute("Rarity", 0)
			slot:SetAttribute("Owner", 0)
			slot:SetAttribute("Cubby", 4) -- clear height: the client floats the squishy in the middle of it
			CollectionService:AddTag(slot, "SquishySlot")
			table.insert(slots, slot)
		end
	end
	-- one tag in each cubby, and one green pad on the floor in front of the shelf that sells the next spot
	local spotTags = {}
	for n, slot in slots do
		spotTags[n] = spotTag(slot.CFrame * CFrame.new(0, 1.9, 0.9), m)
	end
	local pad = part({ Name = "SpotPad", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 3.2, 3.2), Color = GREEN, Material = Enum.Material.Neon, Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CFrame = cf * CFrame.new(0, 0.5, 2.6) * UPRIGHT }, m)
	local padGui = Instance.new("BillboardGui")
	padGui.Name = "Tag"
	padGui.Size = UDim2.fromScale(5, 2.3)
	padGui.StudsOffsetWorldSpace = Vector3.new(3.1, 0, 0) -- the pad's X points up (see the tent pad below)
	padGui.MaxDistance = 40
	padGui.LightInfluence = 0
	padGui.Enabled = false
	padGui.Parent = pad
	local padBack = guiFrame(padGui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(28, 21, 53), BackgroundTransparency = 0.1 })
	guiRound(padBack, 0.25)
	local padEdge = Instance.new("UIStroke")
	padEdge.Color = GREEN
	padEdge.Thickness = 3
	padEdge.Parent = padBack
	local padName = guiText(padBack, { Name = "Name", Size = UDim2.fromScale(0.9, 0.42), Position = UDim2.fromScale(0.05, 0.08), Text = "" })
	local padPrice = priceRow(padBack, 0.52, 0.42)

	-- a second green pad out the front, right of the lane to the door, sells the tent's next piece once the
	-- shelf spots are all open (Config.TentPads). Off the straight way in, so nobody buys by walking home.
	local tpad = part({ Name = "TentPad", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 3.4, 3.4), Color = GREEN, Material = Enum.Material.Neon, Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CFrame = cf * CFrame.new(6, 0.2, -14.5) * UPRIGHT }, m)
	local tpadGui = Instance.new("BillboardGui")
	tpadGui.Name = "Tag"
	tpadGui.Size = UDim2.fromScale(6.4, 2.5)
	-- This offset follows the part's own turn, and the pad is a cylinder lying on its side: its X points up.
	-- (0, 3.4, 0) pushed the tag sideways along the ground instead (Mac: "The pad text box in in the ground").
	tpadGui.StudsOffsetWorldSpace = Vector3.new(4.2, 0, 0)
	tpadGui.MaxDistance = 45
	tpadGui.LightInfluence = 0
	tpadGui.Enabled = false
	tpadGui.Parent = tpad
	local tpadBack = guiFrame(tpadGui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(28, 21, 53), BackgroundTransparency = 0.1 })
	guiRound(tpadBack, 0.25)
	local tpadEdge = Instance.new("UIStroke")
	tpadEdge.Color = GREEN
	tpadEdge.Thickness = 3
	tpadEdge.Parent = tpadBack
	local tpadName = guiText(tpadBack, { Name = "Name", Size = UDim2.fromScale(0.9, 0.42), Position = UDim2.fromScale(0.05, 0.08), Text = "" })
	-- the price as plain words under the name (in Mac's first screenshot the tag was half in the ground and no
	-- price showed)
	local tpadPrice = guiText(tpadBack, { Name = "Price", Size = UDim2.fromScale(0.9, 0.4), Position = UDim2.fromScale(0.05, 0.52), Text = "", TextColor3 = rgb(255, 226, 122) })

	local till = part({ Name = "Shelf", Size = Vector3.new(15, 7, 3), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CFrame = cf * CFrame.new(0, 4, 5.4) }, m)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Stock shelf"
	prompt.ObjectText = "Your shop"
	prompt.MaxActivationDistance = 12
	prompt.UIOffset = Vector2.new(0, 110) -- below the shelf, not over the squishies
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.Enabled = false
	prompt.Parent = till

	local board = block(Vector3.new(13, 2.4, 0.5), cf * CFrame.new(0, 12.2 + R, -8.9), rgb(60, 36, 80), m, { Name = "Sign", CanCollide = false })
	local label = sign(board, Enum.NormalId.Front, "Open shop", rgb(255, 232, 150))
	-- Shop names show only from close by, so the ride sign is the one thing you can read from across the plaza
	-- (Mac: "the ride entrance gets lost in the background tents"). Each client keeps its own tent's name on.
	label.Parent.MaxDistance = 45
	onRoof(board) -- the name board goes up with the roof

	-- the owner's sign on the front right post: paint the tent and buy upgrades. Each client switches the prompt
	-- on for its own tent only, and the server checks who is asking.
	local plaque = block(Vector3.new(2.6, 2.6, 0.3), cf * CFrame.new(10.4, 4.6, -7.6), rgb(60, 36, 80), m, { Name = "UpgradeSign", CanCollide = false })
	sign(plaque, Enum.NormalId.Front, "🔨", rgb(255, 232, 150)).Parent.MaxDistance = 45
	local upgrade = Instance.new("ProximityPrompt")
	upgrade.ActionText = "My tent"
	upgrade.ObjectText = "Paint and upgrade"
	upgrade.MaxActivationDistance = 10
	upgrade.RequiresLineOfSight = false
	upgrade.HoldDuration = 0
	upgrade.Enabled = false
	upgrade.Parent = plaque

	return { index = i, model = m, cf = cf, slots = slots, spotTags = spotTags, pad = pad, padGui = padGui, padName = padName, padPrice = padPrice, tpad = tpad, tpadGui = tpadGui, tpadName = tpadName, tpadPrice = tpadPrice, padEdge = padEdge, tpadEdge = tpadEdge, shelf = till, ceiling = room.ceiling, paintRoom = room.paint, prompt = prompt, label = label, owner = nil, tints = tints, roof = roof, colour = colour, entry = (cf * CFrame.new(0, 3.5, -3)).Position }
end

local function ferrisWheel()
	local m = Instance.new("Model")
	m.Name = "FerrisWheel"
	m.Parent = root
	-- off to one side, so it does not sit right behind the capsule machine when you arrive
	local centre = CFrame.lookAt(Vector3.new(112, 58, -118), Vector3.new(0, 58, 30))
	local wheel = Instance.new("Model")
	wheel.Name = "Wheel"
	wheel.Parent = m
	local R = 44
	local hub = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(6, 9, 9), CFrame = centre * CFrame.Angles(0, math.pi / 2, 0), Color = GOLD, Material = Enum.Material.Neon, Name = "Hub" }, wheel)
	local quiet = { CanCollide = false, CanQuery = false, CanTouch = false }
	local n = 12
	for i = 1, n do
		local a = i / n * math.pi * 2
		local spin = centre * CFrame.Angles(0, 0, a)
		block(Vector3.new(1, R, 1), spin * CFrame.new(0, R / 2, 0), CREAM, wheel, quiet)
		-- the rim piece joining this spoke to the next
		local chord = 2 * R * math.sin(math.pi / n)
		block(Vector3.new(chord, 1.2, 1.2), centre * CFrame.Angles(0, 0, a + math.pi / n) * CFrame.new(0, R * math.cos(math.pi / n), 0), TENTS[(i - 1) % #TENTS + 1], wheel, { CanCollide = false, CanQuery = false, CanTouch = false, Material = Enum.Material.Neon })
		local cabin = ball(9, spin * CFrame.new(0, R, 0) * CFrame.new(0, -5, 0), TENTS[(i + 2) % #TENTS + 1], wheel, quiet)
		cabin.Name = "Cabin"
		for j = 1, 3 do
			bulb(spin * CFrame.new(0, R * j / 3.4, 1), i + j, wheel, 2.2)
		end
	end
	wheel.PrimaryPart = hub
	for _, sx in { -1, 1 } do
		block(Vector3.new(3, 66, 3), centre * CFrame.new(sx * 17, -29, 0) * CFrame.Angles(0, 0, sx * 0.3), CREAM, m, quiet)
	end
	return m
end

local function bigTop()
	local at = CFrame.new(-118, 0, -92)
	local RED = rgb(235, 72, 88)
	local quiet = { CanCollide = false, CanQuery = false, CanTouch = false }
	local n = 20
	for i = 1, n do
		local a = i / n * math.pi * 2
		block(Vector3.new(11.2, 22, 1), at * CFrame.Angles(0, a, 0) * CFrame.new(0, 11, 35), i % 2 == 0 and RED or CREAM, nil, quiet)
	end
	local layers = 9
	for j = 1, layers do
		local d = 76 * (1 - (j - 1) / layers)
		column(d, 3.4, at * CFrame.new(0, 22 + (j - 0.5) * 3.2, 0), j % 2 == 1 and RED or CREAM, nil, quiet)
	end
	column(0.8, 12, at * CFrame.new(0, 56, 0), GOLD, nil, quiet)
	block(Vector3.new(7, 4, 0.4), at * CFrame.new(3.6, 60, 0), rgb(255, 205, 70), nil, { CanCollide = false, CanQuery = false, CanTouch = false, Material = Enum.Material.Neon })
	for i = 1, n do
		local a = (i + 0.5) / n * math.pi * 2
		bulb(at * CFrame.Angles(0, a, 0) * CFrame.new(0, 22.6, 36.5), i, nil, 2)
	end
end

-- The Gift Shop: one booth for the whole carnival, behind the capsule machine. It sells tent
-- decorations. The client opens the shop window when you use the prompt at the counter.
-- What the gift shop girl wears: Roblox catalog items, by id (checked on the catalog; see the README).
-- Body: the "ROBLOX Girl" package (bundle 108). All made by Roblox. Looks were picked by name, not seen.
World.VendorLook = {
	Torso = 376547767, LeftArm = 376547633, RightArm = 376547341, LeftLeg = 376546668, RightLeg = 376547092,
	HairAccessory = "212971294", -- Blonde Pigtails with Pink Ties
	Shirt = 382537702, -- Teal Shirt
	Pants = 398634487, -- Beautiful You Jeans
}
-- Used if Roblox refuses the look above: free items only.
World.VendorLookFree = {
	HairAccessory = "376527350", -- Black Ponytail
	Shirt = 382537702,
	Pants = 398634487,
}

-- The showcase: a glass case on a round stage by the Gift Shop with one piece of Gift Shop furniture in it,
-- a different one each day, and its price (Mac, 2026-12-27: "a featured furniture should be in a showcase as a
-- incentive for players"). The piece is the real decoration, built by the same code that puts it in a tent.
-- The prompt opens the Gift Shop window (client). Which piece: Config.Featured, by the day.
local function showcase(shop)
	local Decor = require(game:GetService("ReplicatedStorage").Shared.Decor)
	local list = Config.Featured
	local item = Decor.ById[list[math.floor(os.time() / 86400) % #list + 1]]
	local at = CFrame.lookAt(Vector3.new(19, 0, -38), Vector3.new(0, 0, -10)) -- right of the Gift Shop, facing the middle
	local m = Instance.new("Model")
	m.Name = "Showcase"
	m:SetAttribute("Item", item.id)
	m.Parent = shop
	column(11, 0.5, at * CFrame.new(0, 0.25, 0), rgb(240, 110, 170), m)
	column(10.2, 0.3, at * CFrame.new(0, 0.6, 0), CREAM, m)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		ball(0.5, at * CFrame.new(math.cos(a) * 5.3, 0.6, math.sin(a) * 5.3), i % 2 == 0 and GOLD or rgb(255, 154, 213), m, { Material = Enum.Material.Neon, CanCollide = false })
	end
	-- the piece itself, moved from its place in a tent to the middle of the stage
	local piece = Instance.new("Folder")
	piece.Name = "Piece"
	piece.Parent = m
	TentDecor.kinds[item.id](piece, CFrame.new(), { owned = {}, lift = 0, colour = rgb(240, 110, 170), display = {}, looks = {}, ownerId = 0, stars = 0 })
	local lo, hi
	for _, p in piece:GetDescendants() do
		if p:IsA("BasePart") then
			local v = p.Position
			lo = lo and Vector3.new(math.min(lo.X, v.X), 0, math.min(lo.Z, v.Z)) or Vector3.new(v.X, 0, v.Z)
			hi = hi and Vector3.new(math.max(hi.X, v.X), 0, math.max(hi.Z, v.Z)) or Vector3.new(v.X, 0, v.Z)
		end
	end
	local centre = lo and (lo + hi) / 2 or Vector3.zero
	-- a tent's floor is 0.4 up, the stage top is 0.75; the daybed stands side-on in a tent, so it is turned to face out
	local move = at * CFrame.new(0, 0.75 - 0.4, 0) * CFrame.Angles(0, item.id == "Bed" and math.pi / 2 or 0, 0) * CFrame.new(-centre.X, 0, -centre.Z)
	for _, p in piece:GetDescendants() do
		if p:IsA("BasePart") then
			p.CFrame = move * p.CFrame
		end
	end
	-- the glass (plain see-through plastic: the Glass material did not show on Mac's phone)
	local glass = block(Vector3.new(8.6, 9, 8.6), at * CFrame.new(0, 5.25, 0), rgb(190, 230, 255), m, { Name = "Glass" })
	glass.Transparency = 0.8
	block(Vector3.new(9, 0.4, 9), at * CFrame.new(0, 9.95, 0), GOLD, m, { CanCollide = false })
	-- its name and price, from close by only
	local tag = Instance.new("BillboardGui")
	tag.Name = "Tag"
	tag.Size = UDim2.fromScale(8, 2.8)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 6.6, 0)
	tag.MaxDistance = 50
	tag.LightInfluence = 0
	tag.Parent = glass
	local back = guiFrame(tag, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(28, 21, 53), BackgroundTransparency = 0.1 })
	guiRound(back, 0.25)
	local edge = Instance.new("UIStroke")
	edge.Color = GOLD
	edge.Thickness = 3
	edge.Parent = back
	guiText(back, { Name = "Name", Size = UDim2.fromScale(0.9, 0.42), Position = UDim2.fromScale(0.05, 0.08), Text = item.name })
	priceRow(back, 0.52, 0.42).Text = tostring(item.coins)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Browse"
	prompt.ObjectText = "Gift Shop"
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.Parent = glass
	return m
end

local function giftShop()
	local m = Instance.new("Model")
	m.Name = "GiftShop"
	m.Parent = root
	local cf = CFrame.new(0, 0, -47) * CFrame.Angles(0, math.pi, 0) -- moved back from -41 to leave a walkway round the Gold machine (Mac: "We don't have room now")
	-- -- its -Z (the open front) faces the plaza
	local PINK, TEAL, WOOD = rgb(240, 110, 170), rgb(60, 195, 200), rgb(150, 100, 70)
	block(Vector3.new(18, 0.4, 11), cf * CFrame.new(0, 0.2, 0), rgb(196, 150, 110), m, { Name = "Floor", Material = Enum.Material.WoodPlanks })
	for j = 0, 8 do
		block(Vector3.new(2, 10, 0.4), cf * CFrame.new(-8 + j * 2, 5.4, 5.2), j % 2 == 0 and PINK or CREAM, m)
	end
	for _, sx in { -1, 1 } do
		for j = 0, 4 do
			block(Vector3.new(0.4, 10, 2), cf * CFrame.new(sx * 8.8, 5.4, -3.6 + j * 2), j % 2 == 0 and CREAM or PINK, m)
		end
		column(0.7, 10, cf * CFrame.new(sx * 8.6, 5.2, -5), CREAM, m)
	end
	-- counter across the front, with a gap at each end
	block(Vector3.new(13, 3, 1.6), cf * CFrame.new(0, 1.9, -4.4), TEAL, m, { Name = "Counter" })
	block(Vector3.new(13.6, 0.4, 2.2), cf * CFrame.new(0, 3.6, -4.4), CREAM, m)
	-- roof stepped up to a point, and a scalloped edge
	for j, sz in { { 20, 13 }, { 15, 10 }, { 10, 7 }, { 5, 4 } } do
		block(Vector3.new(sz[1], 1.3, sz[2]), cf * CFrame.new(0, 10.3 + j * 1.25, 0), j % 2 == 1 and TEAL or CREAM, m, { CanCollide = false })
	end
	for j = 0, 9 do
		ball(2, cf * CFrame.new(-9 + j * 2, 10.4, -6.3), j % 2 == 0 and CREAM or TEAL, m, { CanCollide = false })
	end
	-- shelves of gifts along the back
	for row = 0, 1 do
		block(Vector3.new(14, 0.4, 2), cf * CFrame.new(0, 3 + row * 3, 4), WOOD, m, { Material = Enum.Material.Wood })
		for k = 0, 5 do
			local c = BULBS[(k + row * 2) % #BULBS + 1]
			local at = cf * CFrame.new(-5.5 + k * 2.2, 3.2 + row * 3, 4)
			if (k + row) % 3 == 0 then
				ball(1.5, at * CFrame.new(0, 0.75, 0), c, m, { CanCollide = false })
			elseif (k + row) % 3 == 1 then
				block(Vector3.new(1.5, 1.5, 1.5), at * CFrame.new(0, 0.75, 0), c, m, { CanCollide = false })
				block(Vector3.new(1.56, 0.3, 1.56), at * CFrame.new(0, 0.75, 0), CREAM, m, { CanCollide = false })
			else
				column(1.3, 1.8, at * CFrame.new(0, 0.9, 0), c, m, { CanCollide = false })
			end
		end
	end
	local lamp = ball(1.2, cf * CFrame.new(0, 9.6, 0), rgb(255, 236, 190), m, { Material = Enum.Material.Neon, CanCollide = false })
	light(lamp, rgb(255, 228, 190), 22, 0.6)
	for j = 0, 7 do
		bulb(cf * CFrame.new(-8 + j * 2.3, 9.3, -5.7), j + 1, m, 0.6)
	end
	local board = block(Vector3.new(12, 2.4, 0.5), cf * CFrame.new(0, 12.2, -6.9), rgb(60, 36, 80), m, { Name = "Sign", CanCollide = false })
	sign(board, Enum.NormalId.Front, "GIFT SHOP", rgb(255, 232, 150))

	-- The vendor behind the counter: a real Roblox avatar (Mac found the first one, built from parts, creepy and asked
	-- for "a girl vendor from a Roblox model"). Roblox builds her from the look below, which takes a moment, so she
	-- arrives just after the booth. The client plays her wave and shows the Hello bubble when a player walks up.
	local v = Instance.new("Model")
	v.Name = "Vendor"
	v.Parent = m
	block(Vector3.new(2.8, 1, 2.2), cf * CFrame.new(0, 0.9, -2.3), WOOD, v, { Name = "Crate", Material = Enum.Material.Wood })
	local standAt = cf * CFrame.new(0, 1.4 + 3, -2.3)
	task.spawn(function()
		local function make(look)
			local d = Instance.new("HumanoidDescription")
			local skin = rgb(255, 214, 170)
			d.HeadColor, d.LeftArmColor, d.RightArmColor = skin, skin, skin
			d.TorsoColor = rgb(240, 110, 170)
			d.LeftLegColor, d.RightLegColor = rgb(60, 195, 200), rgb(60, 195, 200)
			for key, id in look do
				d[key] = id
			end
			return Players:CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R15)
		end
		local ok, rig = pcall(make, World.VendorLook)
		if not ok or not rig then
			warn("[World] vendor look failed, trying the free one:", rig)
			ok, rig = pcall(make, World.VendorLookFree)
		end
		if not ok or not rig then
			warn("[World] no vendor:", rig)
			return
		end
		rig.Name = "Rig"
		local humanoid = rig:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			if not humanoid:FindFirstChildOfClass("Animator") then
				Instance.new("Animator").Parent = humanoid
			end
		end
		local hrp = rig:FindFirstChild("HumanoidRootPart")
		if hrp then
			hrp.Anchored = true
		end
		for name, id in { Idle = 507766388, Wave = 507770239 } do -- Roblox's own R15 idle and wave
			local anim = Instance.new("Animation")
			anim.Name = name
			anim.AnimationId = "rbxassetid://" .. id
			anim.Parent = rig
		end
		rig:PivotTo(standAt)
		local head = rig:FindFirstChild("Head")
		if head then
			local hello = Instance.new("BillboardGui")
			hello.Name = "Hello"
			hello.Size = UDim2.fromScale(2.6, 2.6)
			hello.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
			hello.MaxDistance = 60
			hello.LightInfluence = 0
			hello.Enabled = false
			local wave = Instance.new("TextLabel")
			wave.Name = "Face"
			wave.Size = UDim2.fromScale(1, 1)
			wave.BackgroundTransparency = 1
			wave.TextScaled = true
			wave.Text = "👋"
			wave.Parent = hello
			hello.Parent = head
		end
		rig.Parent = v
	end)

	local till = part({ Name = "Till", Size = Vector3.new(2, 2, 2), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CFrame = cf * CFrame.new(0, 3, -5.6) }, m)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Browse"
	prompt.ObjectText = "Gift Shop"
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.Parent = till
	return m
end

-- The Squish Press (Mac: "a machine like a pressure stress machine that takes those five and reveals the new one
-- with lots of fanfare so everyone can see"). It stands on the east side of the plaza, opposite the ride gate,
-- facing the middle. The server only builds it; every client moves the "Ram" parts and the "Needle" and puts
-- the squishies on the "Bed" when the server says someone pressed.
local function press()
	local m = Instance.new("Model")
	m.Name = "SquishPress"
	m.Parent = root
	local cf = CFrame.new(42, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0) -- its front (+Z here) faces west, to the machines
	local STEEL, DARK, RED = rgb(170, 179, 196), rgb(74, 79, 99), rgb(240, 70, 90)
	-- base
	block(Vector3.new(16.4, 0.3, 9.4), cf * CFrame.new(0, 0.15, 0), GOLD, m, { Material = Enum.Material.Metal })
	block(Vector3.new(16, 0.9, 9), cf * CFrame.new(0, 0.75, 0), RED, m, { Name = "Base" })
	block(Vector3.new(15.4, 0.25, 8.4), cf * CFrame.new(0, 1.3, 0), GOLD, m, { Material = Enum.Material.Metal })
	block(Vector3.new(10.6, 0.5, 4.6), cf * CFrame.new(0, 1.65, 0), STEEL, m, { Name = "Bed", Material = Enum.Material.Metal })
	-- two columns and the beam across them
	for _, sx in { -1, 1 } do
		column(1.1, 9.4, cf * CFrame.new(sx * 6.1, 6.1, 0), GOLD, m, { Material = Enum.Material.Metal })
		column(1.6, 0.6, cf * CFrame.new(sx * 6.1, 1.7, 0), RED, m)
		column(1.6, 0.6, cf * CFrame.new(sx * 6.1, 10.5, 0), RED, m)
	end
	block(Vector3.new(14.2, 1.8, 3.4), cf * CFrame.new(0, 11.7, 0), RED, m, { Name = "Beam" })
	block(Vector3.new(14.6, 0.3, 3.8), cf * CFrame.new(0, 10.85, 0), GOLD, m, { Material = Enum.Material.Metal })
	block(Vector3.new(14.6, 0.3, 3.8), cf * CFrame.new(0, 12.6, 0), GOLD, m, { Material = Enum.Material.Metal })
	for i = 1, 9 do
		bulb(cf * CFrame.new(-7 + i * 1.4, 11.7, 1.8), i, m, 0.5)
	end
	-- the housing the ram slides up into, with the pressure gauge on its front
	block(Vector3.new(2.8, 5, 2.8), cf * CFrame.new(0, 15.2, 0), DARK, m, { Name = "Housing", Material = Enum.Material.Metal })
	local function disc(d, thick, at, colour, name)
		return part({ Name = name, Shape = Enum.PartType.Cylinder, Size = Vector3.new(thick, d, d), CFrame = at * CFrame.Angles(0, math.pi / 2, 0), Color = colour, CanCollide = false }, m)
	end
	local dial = cf * CFrame.new(0, 15.4, 1.5)
	disc(4, 0.3, dial, GOLD, "GaugeRim")
	disc(3.5, 0.3, dial * CFrame.new(0, 0, 0.06), CREAM, "GaugeFace")
	-- the red end of the dial, on the right
	for k = 0, 2 do
		local a = math.rad(-8 + k * 22)
		block(Vector3.new(0.5, 0.26, 0.06), dial * CFrame.Angles(0, 0, a) * CFrame.new(1.35, 0, 0.24), RED, m, { CanCollide = false })
	end
	local needle = block(Vector3.new(1.5, 0.14, 0.08), dial * CFrame.Angles(0, 0, math.rad(200)) * CFrame.new(0.6, 0, 0.3), rgb(40, 34, 51), m, { Name = "Needle", CanCollide = false })
	needle:SetAttribute("Pivot", dial * CFrame.new(0, 0, 0.3)) -- the client turns the needle about this point
	ball(0.4, dial * CFrame.new(0, 0, 0.3), rgb(40, 34, 51), m, { CanCollide = false })
	-- the ram: a rod and the striped plate. Up it sits at y 8.4; the client slams it down onto the bed.
	local ram = Instance.new("Model")
	ram.Name = "Ram"
	ram.Parent = m
	column(1.3, 8, cf * CFrame.new(0, 12.75, 0), STEEL, ram, { Name = "Rod", Material = Enum.Material.Metal, CanCollide = false })
	block(Vector3.new(10.2, 0.7, 4.2), cf * CFrame.new(0, 8.4, 0), DARK, ram, { Name = "Plate", Material = Enum.Material.Metal, CanCollide = false })
	for i = 1, 10 do
		block(Vector3.new(1.02, 0.3, 0.08), cf * CFrame.new(-5.61 + i * 1.02, 8.3, 2.12), i % 2 == 0 and rgb(40, 34, 51) or rgb(255, 210, 58), ram, { CanCollide = false })
	end
	m:SetAttribute("Bed", cf * CFrame.new(0, 1.9, 0.2)) -- where squishies stand, facing the plaza
	m:SetAttribute("Drop", 6.1) -- how far the ram comes down
	local lamp = ball(1, cf * CFrame.new(0, 9.9, 0), rgb(255, 236, 190), m, { Material = Enum.Material.Neon, CanCollide = false, Transparency = 1, CanQuery = false })
	light(lamp, rgb(255, 226, 180), 22, 0.6)
	-- Spotlights (Mac, 2026-12-25: "brighten up the machine give it spot lights"). Each is a narrow cone aimed at
	-- the press, so the machine is lit and the plaza around it is not washed out (the whole plaza once glared
	-- white on a phone). Two stage lamps on the ground in front, and two under the beam shining on the bed.
	local function spot(at, target, colour, angle, range, brightness, name)
		local can = part({ Name = name, Size = Vector3.new(1.3, 1.3, 1.6), CFrame = CFrame.lookAt(at.Position, target.Position), Color = rgb(40, 34, 51), CanCollide = false }, m)
		part({ Name = "Lens", Shape = Enum.PartType.Ball, Size = Vector3.new(1.1, 1.1, 1.1), CFrame = can.CFrame * CFrame.new(0, 0, -0.6), Color = colour, Material = Enum.Material.Neon, CanCollide = false, CanQuery = false, CanTouch = false }, m)
		local l = Instance.new("SpotLight")
		l.Face = Enum.NormalId.Front
		l.Color = colour
		l.Angle = angle
		l.Range = range
		l.Brightness = brightness
		l.Shadows = false
		l.Parent = can
		return can
	end
	for _, sx in { -1, 1 } do
		local foot = cf * CFrame.new(sx * 9.5, 0.9, 7.5)
		column(0.5, 1.2, cf * CFrame.new(sx * 9.5, 0.6, 7.5), rgb(40, 34, 51), m, { CanCollide = false })
		spot(foot * CFrame.new(0, 0.6, 0), cf * CFrame.new(0, 8, 0), rgb(255, 240, 210), 50, 26, 2.2, "StageSpot")
		spot(cf * CFrame.new(sx * 3.6, 10.4, 1.2), cf * CFrame.new(sx * 1.5, 1.9, 0.4), sx < 0 and rgb(255, 170, 210) or rgb(170, 220, 255), 55, 14, 2.4, "BedSpot")
	end
	local pad = part({ Name = "Pad", Size = Vector3.new(2, 2, 2), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CFrame = cf * CFrame.new(0, 3, 5.4) }, m)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Press"
	prompt.ObjectText = "Squish Press"
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.Parent = pad
	return m
end

-- The odds board (Mac, 2026-12-26, on the rarity ladder chart: "Put that as a double sided board by the
-- gumball machine"). It stands beside the two machines, where the red and purple halves of the rug meet. Each
-- side shows the ladder for the machine it faces: the Coin machine's capsule on the side toward the plaza, the
-- Gold machine's on the side toward the Gift Shop. Stars, a name and the chance; top tier first. The exact
-- chance of every squishy is on the Odds list. It can only be read from close by, like the other signs.
local function oddsFace(target, face, title, chances)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Odds"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.MaxDistance = 90
	gui.Parent = target
	local function label(parent, props)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.BorderSizePixel = 0
		l.TextScaled = true
		l.Font = Enum.Font.FredokaOne
		l.TextColor3 = Color3.new(1, 1, 1)
		for k, v in props do
			l[k] = v
		end
		l.Parent = parent
		return l
	end
	label(gui, { Name = "Title", Size = UDim2.fromScale(0.9, 0.12), Position = UDim2.fromScale(0.05, 0.02), Text = title, TextColor3 = rgb(58, 42, 84) })
	local rows = {}
	for level = #Config.Rarities, 1, -1 do
		local chance = chances and (chances[level] or 0) or Config.Rarities[level].chance
		if chance > 0 then
			table.insert(rows, { level = level, chance = chance })
		end
	end
	local ORDER = { 3, 2, 4, 1, 5 } -- the lit stars spread out from the middle, as everywhere else
	for i, r in rows do
		local rar = Config.Rarities[r.level]
		local special = rar.special and Config.Specials[rar.special] or nil
		local bar = Instance.new("Frame")
		bar.Name = "Tier_" .. tostring(r.level)
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = rar.color:Lerp(Color3.new(0, 0, 0), 0.15)
		bar.Size = UDim2.fromScale(0.94, 0.8 / #rows)
		bar.Position = UDim2.fromScale(0.03, 0.16 + (i - 1) * 0.82 / #rows)
		bar:SetAttribute("Chance", r.chance)
		bar.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.3, 0)
		corner.Parent = bar
		if rar.special == "Glow" then
			-- one big shining star with a small one each side. A plain "★" in white with a dark rim: the four-point
			-- glyph did not draw in Roblox and pale cyan on the cyan bar could not be seen (Mac, 2026-12-27:
			-- "I can't see the glows tier symbols").
			for pos = 1, 3 do
				local big = pos == 2
				local star = label(bar, {
					Name = big and "Star" or "SideStar", Size = UDim2.fromScale(big and 0.13 or 0.07, big and 1.1 or 0.6),
					Position = UDim2.fromScale(big and 0.135 or (pos == 1 and 0.06 or 0.27), big and -0.05 or 0.2), Text = "★", TextColor3 = Color3.new(1, 1, 1),
				})
				local rim = Instance.new("UIStroke")
				rim.Color = rgb(12, 70, 110)
				rim.Thickness = big and 4 or 3
				rim.Parent = star
			end
		else
			local lit = {}
			for n = 1, rar.lit do
				lit[ORDER[n]] = true
			end
			for pos = 1, 5 do
				label(bar, {
					Name = "Star", Size = UDim2.fromScale(0.075, 0.8), Position = UDim2.fromScale(0.015 + (pos - 1) * 0.075, 0.1), Text = "★",
					TextColor3 = lit[pos] and (special and special.stars[(pos - 1) % #special.stars + 1] or GOLD) or rgb(40, 34, 60), TextTransparency = lit[pos] and 0 or 0.55,
				})
			end
		end
		label(bar, { Name = "TierName", Size = UDim2.fromScale(0.3, 0.66), Position = UDim2.fromScale(0.41, 0.17), Text = rar.name, TextXAlignment = Enum.TextXAlignment.Left })
		-- "1 in N" only where it is exact
		local n = 100 / r.chance
		local text = tostring(r.chance) .. "%"
		if r.chance < 2 and math.abs(n - math.floor(n + 0.5)) < 1e-6 then
			text = "1 in " .. tostring(math.floor(n + 0.5))
		end
		label(bar, { Name = "TierChance", Size = UDim2.fromScale(0.26, 0.7), Position = UDim2.fromScale(0.72, 0.15), Text = text, TextXAlignment = Enum.TextXAlignment.Right })
	end
	return gui
end

local function oddsBoard()
	local model = Instance.new("Model")
	model.Name = "OddsBoard"
	model.Parent = root
	local at = CFrame.new(14, 0, -12)
	local WOOD = rgb(250, 240, 225)
	for _, sx in { -1, 1 } do
		column(0.7, 11.4, at * CFrame.new(sx * 5.2, 5.7, 0), WOOD, model, { Name = "Post" })
		ball(1.1, at * CFrame.new(sx * 5.2, 11.6, 0), GOLD, model, { Material = Enum.Material.Metal, Name = "Knob" })
	end
	block(Vector3.new(11.2, 8.6, 0.5), at * CFrame.new(0, 6.6, 0), GOLD, model, { Name = "Frame", Material = Enum.Material.Metal })
	local board = block(Vector3.new(10.4, 7.8, 0.7), at * CFrame.new(0, 6.6, 0), CREAM, model, { Name = "Board" })
	model.PrimaryPart = board
	-- a part's Back face looks toward +Z: the plaza, and the front of the Coin machine
	oddsFace(board, Enum.NormalId.Back, "Capsule odds", nil)
	oddsFace(board, Enum.NormalId.Front, "Gold capsule odds", Config.GoldChances)
	return model
end

function World.build()
	root = Instance.new("Folder")
	root.Name = "Carnival"
	root.Parent = workspace
	lighting()
	ground()
	local machineModel = machine()
	-- the Gold machine's pedestal (Mac: "Put it on a pedestal"): two round tiers, purple with gold rims
	do
		local PURPLE = rgb(70, 50, 120)
		local c = CFrame.new(0, 0, -20)
		-- narrow, so there is room to walk round it
		column(11, 1.5, c * CFrame.new(0, 0.75, 0), PURPLE, root, { Name = "GoldPedestal" })
		column(11.4, 0.3, c * CFrame.new(0, 1.5, 0), GOLD, root, { Material = Enum.Material.Metal })
		column(9.4, 1.5, c * CFrame.new(0, 2.25, 0), PURPLE, root, { Name = "GoldPedestal" })
		column(9.8, 0.3, c * CFrame.new(0, 3, 0), GOLD, root, { Material = Enum.Material.Metal })
	end
	-- the Gold machine stands behind it (Mac: "Put it behind the original one"), smaller, back to back with it
	-- so its front faces the Gift Shop
	local goldModel = machine({
		name = "GoldMachine", at = CFrame.new(0, 3, -20) * CFrame.Angles(0, math.pi, 0), scale = 0.85,
		body = rgb(70, 50, 120), sign = "GOLD", price = Config.GoldProductId == 0 and "SOON" or "ROBUX", -- no number here: the button shows the product's real price
		balls = { rgb(255, 205, 70), rgb(255, 232, 150), rgb(240, 170, 40) },
	})
	lightPoles()
	local tents = {}
	for i = 1, Config.TentCount do
		tents[i] = tent(i)
	end
	ferrisWheel()
	bigTop()
	local shop = giftShop()
	showcase(shop)
	local pressModel = press()
	oddsBoard()

	-- players arrive in the middle, facing the machine
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.CanQuery = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.CFrame = CFrame.new(0, 0.6, 15) -- front of a spawn is -Z, which is toward the machine
	spawn.Parent = root

	return { root = root, machine = machineModel, gold = goldModel, tents = tents, spawn = spawn, press = pressModel }
end

return World
