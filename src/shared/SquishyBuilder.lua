-- Builds a squishy model from its part list. Every squishy has its own parts (SquishyParts), so no two
-- share a body. Rarity changes the look of the same shape:
--   Common plain, Uncommon pastel two-tone, Rare sparkles, Epic glowing halo, Legendary rainbow + bigger.
-- The object it returns can be moved and squashed with Builder.place, which is how squishing works.
local Config = require(script.Parent.Config)
local Parts = require(script.Parent.SquishyParts)

local Builder = {}

local FACE = { [0x2a2233] = true, [0xffffff] = true }
local WHITE = Color3.new(1, 1, 1)
local RAD = math.pi / 180

local function hex(c)
	return Color3.fromRGB(bit32.rshift(c, 16), bit32.band(bit32.rshift(c, 8), 255), bit32.band(c, 255))
end

-- The colour that covers most of the body (never the eyes).
local function mainColour(list)
	local vol, best, bestV = {}, nil, 0
	for _, p in list do
		if not FACE[p[2]] then
			vol[p[2]] = (vol[p[2]] or 0) + p[3] * p[4] * p[5]
			if vol[p[2]] > bestV then
				best, bestV = p[2], vol[p[2]]
			end
		end
	end
	return best
end

local function bounds(list)
	local top, wide = 0, 0
	for _, p in list do
		top = math.max(top, p[7] + p[4] / 2)
		wide = math.max(wide, math.abs(p[6]) + p[3] / 2, math.abs(p[8]) + p[5] / 2)
	end
	return top, wide * 2
end

function Builder.has(id)
	return Parts[id] ~= nil
end

-- opts.shadow = true builds a dark outline (for squishies not collected yet).
-- opts.plain = true skips lights and particles (for pictures inside the interface).
function Builder.build(id, rarity, opts)
	opts = opts or {}
	local list = Parts[id]
	assert(list, "no squishy model called " .. tostring(id))
	rarity = rarity or 1
	local main = mainColour(list)
	local top, wide = bounds(list)
	local rarColour = Config.Rarities[rarity].color

	local model = Instance.new("Model")
	model.Name = id
	local obj = { id = id, rarity = rarity, model = model, parts = {}, mainParts = {}, height = top, width = wide }
	obj.baseScale = rarity == 5 and 1.25 or 1

	local function add(kind, colour, size, cf, neon, isMain)
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Massless = true
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Material = neon and Enum.Material.Neon or Enum.Material.SmoothPlastic
		part.Color = colour
		part.Size = size
		if kind ~= 3 then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = kind == 1 and Enum.MeshType.Sphere or Enum.MeshType.Cylinder
			mesh.Parent = part
		end
		part.Parent = model
		local rec = { part = part, cf = cf, size = size, base = colour }
		table.insert(obj.parts, rec)
		if isMain then
			table.insert(obj.mainParts, rec)
		end
		return rec
	end

	for _, p in list do
		local kind, c = p[1], p[2]
		local colour = hex(c)
		local isMain = c == main
		if opts.shadow then
			colour = Color3.fromRGB(34, 30, 52)
		elseif rarity == 2 and isMain then
			-- pastel two-tone: light on top, a deeper shade underneath
			colour = colour:Lerp(WHITE, p[7] > top * 0.5 and 0.55 or 0.2)
		end
		local cf = CFrame.new(p[6], p[7], p[8]) * CFrame.Angles(p[9] * RAD, p[10] * RAD, p[11] * RAD)
		local size = Vector3.new(p[3], p[4], p[5])
		if kind == 2 then
			-- the design's cylinders stand along Y, Roblox's lie along X
			cf = cf * CFrame.Angles(0, 0, math.pi / 2)
			size = Vector3.new(p[4], p[3], p[5])
		end
		add(kind, colour, size, cf, p[12] == true and not opts.shadow, isMain and not opts.shadow)
	end

	if not opts.shadow and rarity >= 4 then
		-- a halo of little glowing balls over the head
		local count = rarity == 5 and 10 or 6
		local radius = math.max(0.9, wide * 0.32)
		for i = 1, count do
			local a = i / count * math.pi * 2
			local cf = CFrame.new(math.cos(a) * radius, top + 0.55, math.sin(a) * radius)
			local rec = add(1, rarColour, Vector3.new(0.26, 0.26, 0.26), cf, true, false)
			rec.halo = a
			rec.haloRadius = radius
			rec.haloY = top + 0.55
		end
	end

	-- one invisible box around the whole thing: the part you tap, and where effects attach
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = not opts.plain
	root.Transparency = 1
	root.Size = Vector3.new(wide, top, wide)
	root.Parent = model
	model.PrimaryPart = root
	obj.root = root

	if not opts.plain and not opts.shadow and rarity >= 3 then
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(rarColour)
		e.LightEmission = 0.8
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 0) })
		e.Lifetime = NumberRange.new(0.8, 1.4)
		e.Rate = rarity == 3 and 5 or rarity == 4 and 9 or 14
		e.Speed = NumberRange.new(0.4, 1.2)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Parent = root
		if rarity >= 4 then
			local light = Instance.new("PointLight")
			light.Color = rarColour
			light.Range = rarity == 5 and 12 or 8
			light.Brightness = 0.5
			light.Parent = root
		end
	end

	return obj
end

-- Puts the squishy at a spot. cf = where its feet are and which way it faces.
-- scale = overall size. squash = Vector3 stretch (1,1,1 is normal; 1.3,0.5,1.3 is squished flat).
function Builder.place(obj, cf, scale, squash)
	scale = (scale or 1) * obj.baseScale
	squash = squash or Vector3.one
	local sx, sy, sz = squash.X * scale, squash.Y * scale, squash.Z * scale
	for _, rec in obj.parts do
		local l = rec.cf
		local pos = Vector3.new(l.X * sx, l.Y * sy, l.Z * sz)
		-- stretch each side of the part by how much the squash stretches that direction
		local rx, ry, rz = l.RightVector, l.UpVector, l.LookVector
		local fx = Vector3.new(rx.X * sx, rx.Y * sy, rx.Z * sz).Magnitude
		local fy = Vector3.new(ry.X * sx, ry.Y * sy, ry.Z * sz).Magnitude
		local fz = Vector3.new(rz.X * sx, rz.Y * sy, rz.Z * sz).Magnitude
		rec.part.Size = Vector3.new(rec.size.X * fx, rec.size.Y * fy, rec.size.Z * fz)
		rec.part.CFrame = cf * (l.Rotation + pos)
	end
	obj.root.Size = Vector3.new(obj.width * sx, obj.height * sy, obj.width * sz)
	obj.root.CFrame = cf * CFrame.new(0, obj.height * sy / 2, 0)
	obj.cf, obj.scale = cf, scale / obj.baseScale
end

-- Call every frame for Legendary (rainbow body) and Epic or better (turning halo).
function Builder.animate(obj, t)
	if obj.rarity == 5 then
		for i, rec in obj.mainParts do
			rec.part.Color = Color3.fromHSV((t * 0.25 + rec.cf.Y * 0.06) % 1, 0.55, 1)
		end
	end
	if obj.rarity >= 4 and obj.cf then
		local s = (obj.scale or 1) * obj.baseScale
		for _, rec in obj.parts do
			if rec.halo then
				local a = rec.halo + t * 1.5
				rec.part.CFrame = obj.cf * CFrame.new(math.cos(a) * rec.haloRadius * s, rec.haloY * s + math.sin(t * 3 + rec.halo) * 0.08, math.sin(a) * rec.haloRadius * s)
			end
		end
	end
end

function Builder.destroy(obj)
	obj.model:Destroy()
end

return Builder
