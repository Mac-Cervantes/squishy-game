-- Builds a squishy model from its part list. Every squishy has its own parts (SquishyParts), so no two
-- share a body. Two things change how the same shape looks, and they never mix (the sample Mac approved on
-- 2026-12-23, project files squishy-game/samples/sample-squishy-colours.png):
--   colour ("look", SquishyLooks) is ON the squishy: Classic, everyday colours, Gold, Rainbow.
--   rarity flair is AROUND it: Common none, Uncommon a faint green glow, Rare a blue glow and twinkles,
--   Epic a purple glow and floating sparkles, Legendary gold rays and a ring of sparkles (and it is bigger).
-- The object it returns can be moved and squashed with Builder.place, which is how squishing works.
local Config = require(script.Parent.Config)
local Parts = require(script.Parent.SquishyParts)
local Looks = require(script.Parent.SquishyLooks)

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

Builder.hex = hex -- 0xrrggbb to a Color3

-- Squishies that are another squishy's model in one fixed colour: id = { model, look }.
local ALIAS = {
	["Sky Dragon"] = { "Dragon", 2 }, ["Rose Dragon"] = { "Dragon", 3 }, ["Gold Dragon"] = { "Dragon", 4 }, ["Rainbow Dragon"] = { "Dragon", 5 },
}

function Builder.has(id)
	return Parts[id] ~= nil or ALIAS[id] ~= nil
end

-- The colours a squishy comes in: { names, gold, rainbow, swatch, parts }. nil if it has only one.
function Builder.looks(id)
	return not ALIAS[id] and Looks[id] or nil
end

local GLOW = { nil, Color3.fromRGB(143, 240, 184), Color3.fromRGB(88, 180, 255), Color3.fromRGB(176, 108, 255), Color3.fromRGB(255, 216, 74) }
local ORBIT = { [4] = { 7, Color3.fromRGB(233, 212, 255), 0.2 }, [5] = { 14, Color3.fromRGB(255, 253, 240), 0.26 } }

-- opts.shadow = true builds a dark outline (for squishies not collected yet).
-- opts.plain = true skips lights and particles (for pictures inside the interface).
-- opts.look = which colour (1 or nil = Classic).
function Builder.build(id, rarity, opts)
	opts = opts or {}
	local name = id
	local forced = nil
	if ALIAS[id] then
		id, forced = ALIAS[id][1], ALIAS[id][2]
	end
	local list = Parts[id]
	assert(list, "no squishy model called " .. tostring(id))
	rarity = rarity or 1
	local main = mainColour(list)
	local top, wide = bounds(list)
		local looks = Looks[id]
	local look = forced or (looks and opts.look and looks.parts[opts.look] and opts.look) or 1
	local recolour = looks and looks.parts[look] or {}
	local shiny = looks ~= nil and look == looks.gold

	local model = Instance.new("Model")
	model.Name = name
	local obj = { id = name, rarity = rarity, look = look, model = model, parts = {}, mainParts = {}, height = top, width = wide }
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

	for n, p in list do
		local kind, c = p[1], p[2]
		local colour = hex(recolour[n] or c)
		local isMain = c == main
		if opts.shadow then
			colour = Color3.fromRGB(34, 30, 52)
		end
		local cf = CFrame.new(p[6], p[7], p[8]) * CFrame.Angles(p[9] * RAD, p[10] * RAD, p[11] * RAD)
		local size = Vector3.new(p[3], p[4], p[5])
		if kind == 2 then
			-- the design's cylinders stand along Y, Roblox's lie along X
			cf = cf * CFrame.Angles(0, 0, math.pi / 2)
			size = Vector3.new(p[4], p[3], p[5])
		end
		local rec = add(kind, colour, size, cf, p[12] == true and not opts.shadow, isMain and not opts.shadow)
		if shiny and recolour[n] and not opts.shadow then
			rec.part.Reflectance = 0.25 -- Gold is shiny
		end
	end

	if not opts.shadow and ORBIT[rarity] then
		-- sparkles that float round the squishy: a loose handful at Epic, a full ring at Legendary
		local count, colour, d = ORBIT[rarity][1], ORBIT[rarity][2], ORBIT[rarity][3]
		local radius = math.max(1.2, wide * 0.55)
		for i = 1, count do
			local a = i / count * math.pi * 2
			local y = rarity == 5 and top * 0.42 + math.cos(a) * 0.35 or top * (0.3 + ((i * 37) % 10) * 0.06)
			local rec = add(1, colour, Vector3.new(d, d, d), CFrame.new(math.cos(a) * radius, y, math.sin(a) * radius), true, false)
			rec.halo = a
			rec.haloRadius = radius
			rec.haloY = y
		end
	end
	if not opts.shadow and rarity == 5 then
		-- gold rays fanned out behind it
		for i = 1, 12 do
			local long = (i % 2 == 0 and 1.15 or 0.8) * math.max(top, wide)
			local rec = add(3, Color3.fromRGB(255, 200, 60), Vector3.new(0.16, long, 0.05), CFrame.new(0, top * 0.5, -wide * 0.3) * CFrame.Angles(0, 0, i / 12 * math.pi * 2) * CFrame.new(0, long / 2, 0), true, false)
			rec.part.Transparency = 0.55
			rec.ray = i / 12 * math.pi * 2
			rec.rayLong = long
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

	if not opts.plain and not opts.shadow and rarity >= 2 then
		-- a soft glow behind it in the rarity's colour
		local g = Instance.new("ParticleEmitter")
		g.Name = "Glow"
		g.Texture = "rbxasset://textures/particles/smoke_main.dds"
		g.Color = ColorSequence.new(GLOW[rarity])
		g.LightEmission = 1
		g.LightInfluence = 0
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, rarity == 2 and 0.8 or 0.62), NumberSequenceKeypoint.new(1, 1) })
		g.Size = NumberSequence.new(math.max(top, wide) * (rarity == 2 and 0.85 or 1.05))
		g.Lifetime = NumberRange.new(1.6, 2)
		g.Rate = 3
		g.Speed = NumberRange.new(0)
		g.Rotation = NumberRange.new(0, 360)
		g.RotSpeed = NumberRange.new(-20, 20)
		g.LockedToPart = true
		g.ZOffset = -2 -- behind the squishy
		g.Parent = root
	end
	if not opts.plain and not opts.shadow and rarity >= 3 then
		-- twinkles
		local e = Instance.new("ParticleEmitter")
		e.Name = "Twinkle"
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(rarity == 5 and Color3.fromRGB(255, 220, 110) or WHITE)
		e.LightEmission = 0.8
		e.LightInfluence = 0
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 0) })
		e.Lifetime = NumberRange.new(0.8, 1.4)
		e.Rate = rarity == 3 and 3 or rarity == 4 and 8 or 14
		e.Speed = NumberRange.new(0.4, 1.2)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Parent = root
		if rarity >= 4 then
			local light = Instance.new("PointLight")
			light.Color = GLOW[rarity]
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

-- Call every frame for Epic and Legendary: the sparkles drift round it and the rays turn.
function Builder.animate(obj, t)
	if obj.rarity >= 4 and obj.cf then
		local s = (obj.scale or 1) * obj.baseScale
		for _, rec in obj.parts do
			if rec.halo then
				local a = rec.halo + t * (obj.rarity == 5 and 1.5 or 0.6)
				rec.part.CFrame = obj.cf * CFrame.new(math.cos(a) * rec.haloRadius * s, rec.haloY * s + math.sin(t * 3 + rec.halo) * 0.08, math.sin(a) * rec.haloRadius * s)
			elseif rec.ray then
				rec.part.CFrame = obj.cf * CFrame.new(0, obj.height * 0.5 * s, -obj.width * 0.3 * s) * CFrame.Angles(0, 0, rec.ray + t * 0.5) * CFrame.new(0, rec.rayLong * s / 2, 0)
			end
		end
	end
end

function Builder.destroy(obj)
	obj.model:Destroy()
end

return Builder
