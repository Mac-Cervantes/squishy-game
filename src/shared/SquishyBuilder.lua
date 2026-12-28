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
local SPECIAL_KEY = { [4] = "gold", [5] = "rainbow", [6] = "glow" } -- level = the key of that colour in SquishyLooks

-- Squishies that are another squishy's model in one fixed colour: id = { model, look }.
local ALIAS = {
	["Sky Dragon"] = { "Dragon", 2 }, ["Rose Dragon"] = { "Dragon", 3 }, ["Gold Dragon"] = { "Dragon", 4 }, ["Rainbow Dragon"] = { "Dragon", 5 }, ["Glow Dragon"] = { "Dragon", 6 },
}

function Builder.has(id)
	return Parts[id] ~= nil or ALIAS[id] ~= nil
end

-- The colours a squishy comes in: { names, gold, rainbow, swatch, parts }. nil if it has only one.
function Builder.looks(id)
	return not ALIAS[id] and Looks[id] or nil
end

-- "Gold", "Rainbow" or "Glow" when that look of that squishy is one of the special levels, else nil.
-- (The dragons are squishies of their own, so a Gold Dragon is a plain Legendary here.)
function Builder.special(id, look)
	local looks = Builder.looks(id)
	if not looks or type(look) ~= "number" then
		return nil
	end
	return look == looks.gold and "Gold" or look == looks.rainbow and "Rainbow" or look == looks.glow and "Glow" or nil
end

-- The colour a squishy is drawn in at a level: Gold, Rainbow and Glow are levels of their own, so their colour
-- comes with the level; below them it is the everyday colour the player chose to show (chosen, 1 = Classic).
function Builder.lookFor(id, level, chosen)
	local looks = Builder.looks(id)
	if not looks then
		return 1
	end
	local special = SPECIAL_KEY[level]
	if special then
		return looks[special] or 1
	end
	chosen = tonumber(chosen) or 1
	return chosen >= 1 and chosen < looks.gold and chosen or 1
end

-- by level: nothing, green, blue, then Gold, Rainbow (pink) and Glow (cyan)
local GLOW = { nil, Color3.fromRGB(143, 240, 184), Color3.fromRGB(88, 180, 255), Color3.fromRGB(255, 216, 74), Color3.fromRGB(255, 150, 200), Color3.fromRGB(120, 235, 255) }
local ORBIT = { [4] = { 7, Color3.fromRGB(255, 236, 170), 0.2 }, [5] = { 14, Color3.fromRGB(255, 253, 240), 0.26 }, [6] = { 14, Color3.fromRGB(190, 252, 255), 0.26 } }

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
	local glowing = looks ~= nil and look == looks.glow and not opts.shadow

	local model = Instance.new("Model")
	model.Name = name
	local obj = { id = name, rarity = rarity, look = look, model = model, parts = {}, mainParts = {}, height = top, width = wide }
	obj.baseScale = rarity >= 5 and 1.25 or 1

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
		local rec = add(kind, colour, size, cf, (p[12] == true or (glowing and recolour[n] ~= nil)) and not opts.shadow, isMain and not opts.shadow)
		if shiny and recolour[n] and not opts.shadow then
			rec.part.Reflectance = 0.25 -- Gold is shiny
		end
	end

	if glowing then
		-- Glow: lit stars and dots on the head or body (Mac approved the sample 2026-12-24)
		for _, p in looks.stars or {} do
			add(1, hex(p[2]), Vector3.new(p[3], p[4], p[5]), CFrame.new(p[6], p[7], p[8]) * CFrame.Angles(p[9] * RAD, p[10] * RAD, p[11] * RAD), true, false)
		end
		obj.glow = hex(looks.swatch[look])
	end

	if not opts.shadow and ORBIT[rarity] then
		-- sparkles that float round the squishy: a loose handful at Gold, a full ring at Rainbow and Glow
		local count, colour, d = ORBIT[rarity][1], ORBIT[rarity][2], ORBIT[rarity][3]
		local radius = math.max(1.2, wide * 0.55)
		for i = 1, count do
			local a = i / count * math.pi * 2
			local y = rarity >= 5 and top * 0.42 + math.cos(a) * 0.35 or top * (0.3 + ((i * 37) % 10) * 0.06)
			local rec = add(1, colour, Vector3.new(d, d, d), CFrame.new(math.cos(a) * radius, y, math.sin(a) * radius), true, false)
			rec.halo = a
			rec.haloRadius = radius
			rec.haloY = y
		end
	end
	if not opts.shadow and rarity == 5 then
		-- gold rays fanned out behind it: Rainbow only (Mac, 2026-12-27: "Remove the rays from the glow tier")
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
	if obj.glow then
		-- a Glow squishy lights the shelf around it
		local light = Instance.new("PointLight")
		light.Name = "GlowLight"
		light.Color = obj.glow
		light.Range = 8
		light.Brightness = 0.8 -- was 1.6; halved with the Gold lights, since these stack on a shelf too
		light.Parent = root
	end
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
		e.Color = ColorSequence.new(rarity >= 5 and Color3.fromRGB(255, 220, 110) or WHITE)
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
			-- kept faint: every Gold on a shelf carries one, and six of them at 0.5 turned a white tent room to
			-- glare (Mac, 2026-12-27: "My tent is still super bright maybe it's the gold")
			light.Range = rarity >= 5 and 9 or 6
			light.Brightness = rarity >= 5 and 0.25 or 0.12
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

-- Call every frame for Gold and up: the sparkles drift round it, Rainbow's rays turn, Glow's orbs wander like fireflies.
function Builder.animate(obj, t)
	if obj.rarity >= 4 and obj.cf then
		local s = (obj.scale or 1) * obj.baseScale
		for _, rec in obj.parts do
			if rec.halo and obj.rarity == 6 then
				-- Glow: fireflies (Mac, 2026-12-27: "Make the orbs move like fireflies for the glow tier"). Each orb
				-- wanders on its own slow, uneven path near its place round the squishy and blinks on and off.
				local k = rec.halo
				local a = k + math.sin(t * 0.31 + k * 2.7) * 0.9 + math.sin(t * 0.83 + k * 5.1) * 0.35
				local r = rec.haloRadius * (0.85 + 0.3 * math.sin(t * 0.47 + k * 3.3))
				local y = obj.height * (0.5 + 0.38 * math.sin(t * 0.39 + k * 4.1)) + math.sin(t * 1.3 + k * 7) * 0.15
				rec.part.CFrame = obj.cf * CFrame.new(math.cos(a) * r * s, y * s, math.sin(a) * r * s)
				local blink = math.sin(t * (1.1 + (k * 1.7) % 0.9) + k * 9)
				rec.part.Transparency = math.clamp(0.45 - blink * 0.75, 0, 0.9)
			elseif rec.halo then
				local a = rec.halo + t * (obj.rarity >= 5 and 1.5 or 0.6)
				rec.part.CFrame = obj.cf * CFrame.new(math.cos(a) * rec.haloRadius * s, rec.haloY * s + math.sin(t * 3 + rec.halo) * 0.08, math.sin(a) * rec.haloRadius * s)
			elseif rec.ray then
				rec.part.CFrame = obj.cf * CFrame.new(0, obj.height * 0.5 * s, -obj.width * 0.3 * s) * CFrame.Angles(0, 0, rec.ray + t * 0.5) * CFrame.new(0, rec.rayLong * s / 2, 0)
			end
		end
	end
end

-- A jet of fire out of the mouth (dragons, when squeezed). The model faces +Z; the mouth is about half way up.
function Builder.fire(obj)
	local root = obj.root
	local at = root:FindFirstChild("Mouth")
	if not at then
		at = Instance.new("Attachment")
		at.Name = "Mouth"
		at.Parent = root
		local function jet(name, texture, colour, size, speed, life)
			local e = Instance.new("ParticleEmitter")
			e.Name = name
			e.Texture = texture
			e.Color = colour
			e.LightEmission = 1
			e.LightInfluence = 0
			e.Enabled = false
			e.EmissionDirection = Enum.NormalId.Back -- +Z, the way the squishy looks
			e.SpreadAngle = Vector2.new(14, 14)
			e.Rotation = NumberRange.new(0, 360)
			e.RotSpeed = NumberRange.new(-90, 90)
			e.Lifetime = life
			e.Speed = speed
			e.Size = size
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.7, 0.4), NumberSequenceKeypoint.new(1, 1) })
			e.Parent = at
		end
		local h = root.Size.Y
		jet("Fire", "rbxasset://textures/particles/fire_main.dds", ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 150)), ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 150, 40)), ColorSequenceKeypoint.new(1, Color3.fromRGB(230, 60, 20)),
		}), NumberSequence.new({ NumberSequenceKeypoint.new(0, h * 0.08), NumberSequenceKeypoint.new(1, h * 0.32) }), NumberRange.new(h * 1.6, h * 2.4), NumberRange.new(0.35, 0.55))
		jet("Embers", "rbxasset://textures/particles/sparkles_main.dds", ColorSequence.new(Color3.fromRGB(255, 200, 80)),
			NumberSequence.new({ NumberSequenceKeypoint.new(0, h * 0.06), NumberSequenceKeypoint.new(1, 0) }), NumberRange.new(h * 1.2, h * 2.8), NumberRange.new(0.5, 0.8))
		local light = Instance.new("PointLight")
		light.Name = "FireLight"
		light.Color = Color3.fromRGB(255, 150, 50)
		light.Range = 10
		light.Brightness = 0
		light.Parent = at
	end
	at.Position = Vector3.new(0, -root.Size.Y * 0.02, root.Size.Z * 0.27)
	-- three quick puffs make one breath
	for i = 0, 2 do
		task.delay(i * 0.09, function()
			if at.Parent then
				at.Fire:Emit(10)
				at.Embers:Emit(5)
			end
		end)
	end
	at.FireLight.Brightness = 1.2
	task.delay(0.5, function()
		if at.Parent then
			at.FireLight.Brightness = 0
		end
	end)
end

function Builder.destroy(obj)
	obj.model:Destroy()
end

return Builder
