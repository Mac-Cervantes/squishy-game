-- Two free pachinko rides where the player, sealed in a clear capsule, is the ball (Mac's idea).
--   Capsule Drop: a tall peg board on the west side. You appear at the top and pick one of seven lanes
--     to drop from; you fall through pegs and pinball bumpers, bumping other players' capsules, into seven slots.
--     The middle slot is the grand prize: one free capsule, at most once every Config.RideGrandMinutes. The slot on each side of it is a cannon
--     that fires you across the map to go splat on a target board, slide down, and land back at the
--     capsule machine.
--   Capsule Spin: a round board on the east side, laid out like an old pachinko machine: a rail launches
--     you up the edge and over the top, with peg arcs, two spinner wheels and nine catcher cups.
-- Both are free: no Coins or Robux to ride (Mac: "I want them to be free"), so the prize capsule is never paid for.
-- You get on at a gate in the plaza; nobody walks outside the fence.
-- NOT YET SEEN IN ROBLOX. How capsules bounce, and every number marked "tune", are first guesses.
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local Rides = {}

local rgb = Color3.fromRGB
local CREAM, RED, PURPLE, NIGHT, GOLD = rgb(255, 246, 232), rgb(200, 36, 63), rgb(90, 47, 176), rgb(43, 26, 94), rgb(255, 200, 70)
local BULBS = { rgb(255, 216, 74), rgb(255, 111, 174), rgb(99, 224, 255), rgb(157, 255, 122) }
local CANDY = { rgb(255, 127, 191), rgb(255, 224, 102), rgb(111, 227, 255), rgb(180, 140, 255) }
local CAPS = { rgb(255, 93, 158), rgb(74, 184, 255), rgb(255, 201, 61), rgb(123, 227, 106), rgb(180, 140, 255), rgb(255, 122, 69) }

local R = 4 -- capsule radius
local D = 9 -- depth of the channel a capsule falls in, between the back wall and the unseen front glass
local GRAVITY = 0.4 -- tune: the share of real gravity a falling capsule feels, so a drop lasts long enough to enjoy
-- (Mac: "The left and right movements for the capsule drop is very strong. I can move to far") Was 45, more
-- than half the pull of the fall itself; now a third of that, a nudge rather than a shove.
local LEAN = 15 -- tune: sideways push of the lean buttons, studs per second squared
-- (Mac: "I get stuck on the pegs then get blasted to the wall like I'm being glitched out. Make the pegs a
-- little bouncy just a little to keep the players moving") Ordinary and moving pegs: bounce 0.6 (a Neon
-- part's own is about 0.2) and slippery (friction 0.1), so a capsule does not settle on top of one.
local PEG_BOUNCE = PhysicalProperties.new(0.7, 0.1, 0.6, 1, 2) -- density, friction, bounce, friction weight, bounce weight; tune
local UNSTICK_SIDE, UNSTICK_UP = 14, 18 -- tune: the push a stuck capsule gets (was 35 and 30, which threw it across the board)
local KICK = 45 -- tune: speed a bumper throws a capsule away at
local MAX_SECONDS = 45 -- a ride that has not ended by now is ended for you
local SOUNDS = { -- from Roblox's free sound library, picked by name; not heard by Claude
	pop = 9113263649, -- the game's own capsule pop
	whoosh = 15675024286, -- the launch
	bumper = 16480574637, -- Roblox_Pinball_Bumper_Full_01 (Roblox)
	cheer = 9112766176, -- Crowd Cheer And Applause 1 (SFX), ProSoundEffects; only its first seconds are heard
	boom = 9114447104, -- the game's fireworks sound, as the cannon
	splat = 12222152, -- splat.wav (Roblox)
	oof = 79348298352567, -- Official OOF Sound Effect (Roblox)
	slide = 9119198150, -- Slide Whistle 6 (ProSoundEffects)
	fanfare = 1844584698, -- the game's fanfare, for the grand prize
}

local root, RideRemote
local riders = {} -- [player] = { ball, lean }
local QUIET = { CanCollide = false, CanQuery = false, CanTouch = false }

local function part(props, extra)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	p.CastShadow = false
	for k, v in props do
		p[k] = v
	end
	for k, v in extra or {} do
		p[k] = v
	end
	p.Parent = root
	return p
end
local function block(size, cf, colour, extra)
	return part({ Size = size, CFrame = cf, Color = colour }, extra)
end
local function ball(d, cf, colour, extra)
	return part({ Shape = Enum.PartType.Ball, Size = Vector3.new(d, d, d), CFrame = cf, Color = colour }, extra)
end
-- a cylinder d wide and len long whose axis is cf's Z (on a board: sticking out toward the viewer)
local function rod(d, len, cf, colour, extra)
	return part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(len, d, d), CFrame = cf * CFrame.Angles(0, math.pi / 2, 0), Color = colour }, extra)
end
-- a cylinder standing on its end
local function column(d, h, cf, colour, extra)
	return part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, d, d), CFrame = cf * CFrame.Angles(0, 0, math.pi / 2), Color = colour }, extra)
end
local function bulb(cf, i, d)
	return ball(d or 1.5, cf, BULBS[(i - 1) % #BULBS + 1], { Material = Enum.Material.Neon, CanCollide = false, CanQuery = false, CanTouch = false, Name = "Bulb" })
end
local function sign(target, text, colour)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back -- a board's front is its +Z side
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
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
	return label
end
local function glow(parent, colour)
	local l = Instance.new("PointLight")
	l.Color = colour
	l.Range = 50
	l.Brightness = 0.9 -- (0.4 left the board too dark for Mac; the plaza's own glare came from bloom, which is off)
	l.Shadows = false
	l.Parent = parent
end
local function play(parent, name, volume, pitch)
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. tostring(SOUNDS[name])
	s.Volume = volume or 0.6
	s.PlaybackSpeed = pitch or 1
	s.RollOffMinDistance = 50
	s.RollOffMaxDistance = 320
	s.Parent = parent
	s:Play()
	task.delay(6, function()
		s:Destroy()
	end)
end
local function confetti(at)
	local p = block(Vector3.new(1, 1, 1), at, GOLD, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Lifetime = NumberRange.new(1.2, 2)
	e.Speed = NumberRange.new(20, 34)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new(1.1)
	e.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, BULBS[1]), ColorSequenceKeypoint.new(0.5, BULBS[2]), ColorSequenceKeypoint.new(1, BULBS[3]) })
	e.LightEmission = 0.6
	e.Acceleration = Vector3.new(0, -30, 0)
	e.Parent = p
	e:Emit(60)
	task.delay(3, function()
		p:Destroy()
	end)
end

---------------------------------------------------------------- shared by both boards

-- the candy-striped frame bar: a red block with cream bands along it
local function striped(size, cf, along, bands)
	block(size, cf, RED)
	local len = along == "X" and size.X or size.Y
	for k = 1, bands do
		local at = -len / 2 + (k - 0.5) * len / bands
		if k % 2 == 0 then
			local s = along == "X" and Vector3.new(len / bands, size.Y + 0.2, size.Z + 0.2) or Vector3.new(size.X + 0.2, len / bands, size.Z + 0.2)
			block(s, cf * (along == "X" and CFrame.new(at, 0, 0) or CFrame.new(0, at, 0)), CREAM, QUIET)
		end
	end
end

local function bumper(b, u, y)
	local at = b.cf * CFrame.new(u, y, D / 2)
	rod(5, D, at, CREAM, { Name = "BumperPost" }) -- the solid post a capsule hits
	local cap = rod(6, 1.4, at * CFrame.new(0, 0, D / 2 - 1), rgb(255, 59, 87), { Material = Enum.Material.Neon, CanCollide = false, CanQuery = false, CanTouch = false, Name = "BumperCap" })
	rod(7.4, 1, at * CFrame.new(0, 0, D / 2 - 1.8), CREAM, QUIET)
	rod(2.6, 0.5, at * CFrame.new(0, 0, D / 2 - 0.1), GOLD, { Material = Enum.Material.Neon, CanCollide = false, CanQuery = false, CanTouch = false })
	table.insert(b.bumpers, { u = u, y = y, cap = cap, last = 0 })
end

local function spring(b, u, y)
	for k = 0, 3 do
		column(6.5, 0.9, b.cf * CFrame.new(u, y - 8.6 + k * 1.3, D / 2), k % 2 == 0 and rgb(200, 204, 214) or rgb(141, 146, 163), { Material = Enum.Material.Metal, CanCollide = false, CanQuery = false, CanTouch = false })
	end
	column(8.5, 1.2, b.cf * CFrame.new(u, y - 4.6, D / 2), rgb(255, 59, 87), QUIET)
end

-- The gate where you get on. It stands in a doorway between two tents on the plaza's edge, and is built to be
-- found from anywhere (Mac, 2026-12-25: "the ride entrance gets lost in the background tents"): pillars twice
-- the height of a tent, the name on a lit board above the roofs with bulbs chasing round it, two searchlight
-- beams sweeping the sky, and a paved walk leading to it from the middle of the plaza. Each client runs the
-- chase and the sweep itself (GateBulbs and Searchlight, in Main.client.lua).
local function gate(b, at, title)
	local cf = CFrame.lookAt(at, Vector3.new(0, at.Y, 0)) * CFrame.Angles(0, math.pi, 0) -- +Z faces the middle of the plaza
	local NEON = { Material = Enum.Material.Neon, CanCollide = false, CanQuery = false, CanTouch = false }
	local H, W, SIGN_Y = 32, 7, 27 -- pillar height, pillar offset to each side, middle of the name board (a tent's roof tops out at 18)
	local BW, BH, FRONT = 26, 8, 1.6 -- the name board: twice as wide and three times as tall as a tent's, standing just in front of the pillars
	for _, sx in { -1, 1 } do
		for k = 0, 7 do -- candy stripes
			column(2.2, 4, cf * CFrame.new(sx * W, 2 + k * 4, 0), k % 2 == 0 and RED or CREAM, k > 0 and QUIET or nil)
		end
		column(2.8, 1.4, cf * CFrame.new(sx * W, H + 0.7, 0), rgb(40, 34, 51), QUIET) -- the searchlight's drum
		-- The beam is a see-through glowing rod, not a real light: nothing it sweeps over gets brighter, so it
		-- cannot glare. tune: length, width, how see-through.
		local base = cf * CFrame.new(sx * W, H + 1.4, 0)
		local len = 110
		local beam = column(1.8, len, base * CFrame.Angles(0, 0, math.rad(-sx * 18)) * CFrame.new(0, len / 2, 0), rgb(255, 244, 200), { Material = Enum.Material.Neon, Transparency = 0.8, CanCollide = false, CanQuery = false, CanTouch = false, Name = "Searchlight" })
		beam:SetAttribute("Base", base)
		beam:SetAttribute("Side", sx)
	end
	local board = block(Vector3.new(BW, BH, 1.4), cf * CFrame.new(0, SIGN_Y, FRONT), rgb(255, 59, 87), { Name = "RideSign", Material = Enum.Material.Neon, CanCollide = false })
	sign(board, title, rgb(255, 255, 255))
	for _, sy in { -1, 1 } do
		block(Vector3.new(BW + 1, 0.7, 1.8), cf * CFrame.new(0, SIGN_Y + sy * (BH / 2 + 0.35), FRONT), GOLD, QUIET)
	end
	-- a soft glow on the board, kept weak and short: a strong light here would wash the plaza out on a phone
	local l = Instance.new("PointLight")
	l.Color = rgb(255, 214, 170)
	l.Range = 28
	l.Brightness = 0.8
	l.Shadows = false
	l.Parent = board
	-- a big capsule on top
	ball(4.6, cf * CFrame.new(0, SIGN_Y + BH / 2 + 3, FRONT), CAPS[1], NEON)
	column(4.8, 0.8, cf * CFrame.new(0, SIGN_Y + BH / 2 + 3, FRONT), CREAM, QUIET)
	-- bulbs round the board, numbered in order so the clients can run a chase round them
	local bulbs = Instance.new("Folder")
	bulbs.Name = "GateBulbs"
	bulbs.Parent = root
	local n = 0
	local function chaser(x, y)
		n += 1
		local p = bulb(cf * CFrame.new(x, SIGN_Y + y, FRONT + 1), n, 1.2)
		p:SetAttribute("Order", n)
		p.Parent = bulbs
	end
	local half, edge = BW / 2, BH / 2 + 0.35
	for k = 0, BW / 2 do
		chaser(-half + k * 2, edge)
	end
	chaser(half + 0.6, 1.4)
	chaser(half + 0.6, -1.4)
	for k = 0, BW / 2 do
		chaser(half - k * 2, -edge)
	end
	chaser(-half - 0.6, -1.4)
	chaser(-half - 0.6, 1.4)

	local pad = column(9, 0.5, cf * CFrame.new(0, 0.35, 3), rgb(255, 59, 87), { Name = "RidePad", CanCollide = false })
	column(6, 0.56, cf * CFrame.new(0, 0.35, 3), GOLD, { Material = Enum.Material.Neon, CanCollide = false, CanQuery = false, CanTouch = false })
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Ride"
	prompt.ObjectText = title
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = pad
	b.prompt = prompt
	b.exit = cf * CFrame.new(0, 3.6, 10) -- where a finished ride sets you down, facing back at the gate and the board behind it

	-- The paved walk (Mac: "Add a pavered walkway to the entrance"): grey stone pavers laid like bricks, from the
	-- edge of the machines' rug to a round apron under the pad. You walk through them, on the plaza floor, so
	-- there is no kerb to trip on.
	local STONE = { rgb(196, 190, 182), rgb(168, 162, 158), rgb(214, 206, 194) }
	local PAVE = { Material = Enum.Material.Pavement, CanCollide = false, CanQuery = false, CanTouch = false, Name = "Paver" }
	local Z0, Z1, WIDE = 8, 40, 12
	column(17, 0.3, cf * CFrame.new(0, 0.1, 3), STONE[2], PAVE)
	block(Vector3.new(WIDE + 0.4, 0.3, Z1 - Z0), cf * CFrame.new(0, 0.1, (Z0 + Z1) / 2), rgb(92, 86, 88), PAVE) -- the dark joints between the pavers
	for _, sx in { -1, 1 } do
		block(Vector3.new(0.7, 0.4, Z1 - Z0), cf * CFrame.new(sx * (WIDE / 2 + 0.5), 0.12, (Z0 + Z1) / 2), CREAM, PAVE)
	end
	local row = 0
	for z = Z0 + 1, Z1 - 1, 2 do
		row += 1
		local widths = row % 2 == 0 and { 1.5, 3, 3, 3, 1.5 } or { 3, 3, 3, 3 }
		local x = -WIDE / 2
		for col, w in widths do
			block(Vector3.new(w - 0.18, 0.3, 1.82), cf * CFrame.new(x + w / 2, 0.16, z), STONE[(row * 2 + col * 3) % 3 + 1], PAVE)
			x += w
		end
	end
end

---------------------------------------------------------------- Capsule Drop: the tall board

local drop = { name = "Drop", bumpers = {}, colour = RED }
do
	-- its front (+Z) faces the plaza; +X is the viewer's right. (Mac: "Forgo the spring and just teleport
	-- the player up top") The launch lane is gone and the peg field took its width, in the same footprint.
	drop.cf = CFrame.new(-116, 0, 7) * CFrame.Angles(0, math.pi / 2, 0)
	drop.HW, drop.Y0, drop.Y1 = 37, 16, 148 -- half width of the peg field, top of the slots, top of the pegs
	drop.GRAND, drop.CANNONS = 4, { [3] = true, [5] = true } -- (Mac: "Just two canons next to the grand prize")
	-- Seven prize slots with real walls between them. (Mac: "the grand prize should be just enough for a
	-- capsule to fall in") The grand slot is 9.2 from wall middle to wall middle, 8.6 clear, for a capsule
	-- 8 wide; the other six share the rest, 10.8 each.
	local GRAND_WIDTH = 9.2
	local other = (2 * drop.HW - GRAND_WIDTH) / 6
	drop.edges, drop.centres = { -drop.HW }, {}
	for i = 1, 7 do
		local w = i == drop.GRAND and GRAND_WIDTH or other
		drop.edges[i + 1] = drop.edges[i] + w
		drop.centres[i] = drop.edges[i] + w / 2
	end
	function drop.slotAt(u)
		for i = 1, 7 do
			if u < drop.edges[i + 1] then
				return i
			end
		end
		return 7
	end
	-- (Mac: "make the canon shoot the player to the opposite side of the plaza instead of just to the side
	-- I want players on the plaza see something fly across") The splat board stands straight across the
	-- plaza from the pachinko board, behind the east tents (18 high at most), facing the plaza.
	drop.target = CFrame.new(112, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0)
end

local function buildDrop()
	local b = drop
	local HW, Y0, Y1 = b.HW, b.Y0, b.Y1
	local function L(u, y, w)
		return b.cf * CFrame.new(u, y, w or D / 2)
	end
	local wide = 2 * HW + 8
	block(Vector3.new(wide, 6, D + 6), L(0, 3), rgb(122, 31, 61), { Name = "DropBase" })
	-- the back wall glows a little by itself (Neon), because Mac's first look at it was a near-black slab
	block(Vector3.new(wide - 3, Y1 + 6, 1), L(0, (Y1 + 6) / 2, -0.5), rgb(74, 58, 168), { Name = "DropBack", Material = Enum.Material.Neon })
	block(Vector3.new(wide - 3, Y1 + 10, 1), L(0, (Y1 + 10) / 2, D + 0.5), CREAM, { Transparency = 1, Name = "DropGlass" })
	for _, sg in { -1, 1 } do
		striped(Vector3.new(3, Y1 + 8, D + 3), L(sg * (HW + 1.5), (Y1 + 8) / 2), "Y", 16)
	end
	striped(Vector3.new(wide, 3, D + 3), L(0, Y1 + 9.5), "X", 16)
	for k = 0, 25 do
		for _, sg in { -1, 1 } do
			bulb(L(sg * (HW + 1.5), 5 + k * (Y1 + 2) / 25, D + 2), k + 1)
		end
		bulb(L(-wide / 2 + (k + 0.5) * wide / 26, Y1 + 9.5, D + 2), k + 2)
	end
	local name = block(Vector3.new(46, 13, 2), L(0, Y1 + 18, D / 2), PURPLE, { Name = "DropSign" })
	sign(name, "CAPSULE DROP", rgb(255, 224, 102))
	for k = 0, 9 do
		bulb(L(-23 + k * 46 / 9, Y1 + 25.2, D / 2), k + 1, 1.8)
	end
	-- pegs: 15% wider apart than the first version (Mac: "The pegs only needed to 15% wider"; at 19 apart
	-- "I'm not bumping into anything"). 15.5 across and rows 11.5 apart, every other row shifted half a step;
	-- a capsule is 8 wide. Four are bumpers, none in the top two rows.
	-- Mac got stuck "bumping forever" between a side wall, the edge peg under them and a bumper one place
	-- in from the edge: that gap was 7.7, narrower than a capsule. The rule since then, checked by the
	-- test: along a row every gap between pegs, bumpers and side walls is at least 8.8, or closed (the
	-- edge pegs of the five-peg rows, which a capsule rolls off toward the middle).
	-- (Mac: "The bumper pegs are too close together") The two pairs of bumpers stood diagonally next to each
	-- other, 8.9 apart edge to edge, so a capsule ping-ponged between them. Each pair is now split to
	-- opposite sides: the nearest two bumpers are 20.9 apart.
	local BUMPERS = { [1] = 2, [2] = 4, [6] = 2, [7] = 3 } -- row (0 is the lowest) = which peg of that row
	-- One row in the middle slides left and right (Mac: "There should be a row of pegs that move left and
	-- right"): three gold pegs, 6 studs each way, once every 4 seconds. No bumpers in the rows next to it,
	-- and it turns back before a capsule could be squeezed against a side wall.
	local MOVING_ROW = 4
	b.movers = {}
	local row = 0
	for y = Y0 + 14, Y1 - 14, 11.5 do
		local us = row % 2 == 0 and { -35, -15.5, 0, 15.5, 35 } or { -23.25, -7.75, 7.75, 23.25 }
		if row == MOVING_ROW then
			us = {}
			for _, u in { -13, 0, 13 } do
				local p = rod(2.6, D, L(u, y), GOLD, { Name = "MovingPeg", Material = Enum.Material.Neon, CustomPhysicalProperties = PEG_BOUNCE })
				table.insert(b.movers, { part = p, u = u, y = y })
			end
		end
		for i, u in us do
			if BUMPERS[row] == i then
				bumper(b, u, y)
			else
				rod(2.6, D, L(u, y), CANDY[row % 4 + 1], { Name = "Peg", Material = Enum.Material.Neon, CustomPhysicalProperties = PEG_BOUNCE })
			end
		end
		row += 1
	end
	-- seven slots: the middle one gold (grand prize), a cannon each side of it. The walls between them are
	-- solid. The same seven lanes are marked along the top, where you choose which one to drop from.
	local slotCols = { rgb(74, 163, 255), rgb(73, 209, 125), rgb(60, 60, 72), GOLD, rgb(60, 60, 72), rgb(73, 209, 125), rgb(74, 163, 255) }
	for i = 1, 7 do
		local u, w = b.centres[i], b.edges[i + 1] - b.edges[i]
		block(Vector3.new(w, 1, D), L(u, 6.5), slotCols[i], { Name = "SlotFloor", Material = i == b.GRAND and Enum.Material.Neon or Enum.Material.SmoothPlastic })
		block(Vector3.new(w - 0.6, Y0 - 7, 0.4), L(u, 7 + (Y0 - 7) / 2, 0.2), slotCols[i], QUIET)
		block(Vector3.new(w - 0.6, 4, 0.4), L(u, Y1 + 6, 0.2), slotCols[i], QUIET) -- the lane's colour at the top
		local tag = block(Vector3.new(w - 1, 4.4, 0.4), L(u, 3.2, D + 3.2), rgb(122, 31, 61), QUIET)
		sign(tag, i == b.GRAND and "⭐" or (b.CANNONS[i] and "💥" or "😀"), rgb(255, 255, 255))
		if i > 1 then
			block(Vector3.new(0.6, Y0 - 7, D), L(b.edges[i], 7 + (Y0 - 7) / 2), CREAM, { Name = "SlotWall" })
			block(Vector3.new(0.6, 6, D), L(b.edges[i], Y1 + 5), CREAM, QUIET) -- lane marks at the top, for show
		end
	end
	glow(block(Vector3.new(1, 1, 1), L(0, 12, D), GOLD, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false }), rgb(255, 220, 150))
	for y = 40, 130, 30 do
		glow(block(Vector3.new(1, 1, 1), L(0, y, D + 4), GOLD, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false }), rgb(255, 235, 210))
	end
	-- the two cannons, under their slots, aimed at the splat board
	local aim = (b.target * CFrame.new(0, 40, 0)).Position
	b.cannons = {}
	for i in b.CANNONS do
		local base = L(b.centres[i], 6, D + 6).Position
		local look = CFrame.lookAt(base, Vector3.new(aim.X, base.Y + 70, aim.Z)) -- tilted well up
		rod(8, 12, look * CFrame.new(0, 0, -4), rgb(40, 40, 52), QUIET)
		rod(9, 1.6, look * CFrame.new(0, 0, -9.6), GOLD, QUIET)
		rod(9, 1.6, look * CFrame.new(0, 0, 1.6), GOLD, QUIET)
		for _, sx in { -1, 1 } do
			rod(5, 1.2, L(b.centres[i] + sx * 4.4, 2.5, D + 6) * CFrame.Angles(0, math.pi / 2, 0), rgb(150, 90, 50), QUIET) -- wheels
		end
		b.cannons[i] = { breech = look * CFrame.new(0, 0, -3), mouth = (look * CFrame.new(0, 0, -11)).Position }
	end
	-- No launch: you appear at the top, over the middle lane. (Mac: "The player should pick a lane snapping
	-- to the next lane") Each press of an arrow moves the capsule one whole lane; the Drop button, or 10
	-- seconds, lets it go.
	b.pick = { y = Y1 + 2, start = b.GRAND, seconds = 10, again = 0.35 }
	b.start = L(b.centres[b.pick.start], b.pick.y)
	b.launchVelocity = Vector3.new(0, 0, 0)
	gate(b, Vector3.new(-64, 0, 0), "CAPSULE DROP") -- in the doorway World leaves between the two west tents

	-- (Mac said yes to "Fly through a hoop": "A big glowing ring hangs over the plaza, and passing through
	-- it sets off fireworks for everyone") Every cannon shot is bent to pass through its middle.
	b.hoop = Vector3.new(0, 70, 0) -- tune: over the middle of the plaza
	b.hoopPart = block(Vector3.new(1, 1, 1), CFrame.new(b.hoop), GOLD, { Name = "HoopMiddle", Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	glow(b.hoopPart, rgb(255, 235, 210))
	local HOOP_R, HOOP_N = 10, 24
	for k = 1, HOOP_N do
		local chord = 2 * HOOP_R * math.tan(math.pi / HOOP_N) + 0.3
		block(Vector3.new(1.4, 1.4, chord), CFrame.new(b.hoop) * CFrame.Angles(k * 2 * math.pi / HOOP_N, 0, 0) * CFrame.new(0, HOOP_R, 0), BULBS[(k - 1) % #BULBS + 1], { Name = "Hoop", Material = Enum.Material.Neon, CanCollide = false, CanQuery = false, CanTouch = false })
	end

	-- the splat board
	local t = b.target
	block(Vector3.new(50, 62, 2), t * CFrame.new(0, 35, 0), PURPLE, { Name = "SplatBoard" })
	for k, d in { 46, 36, 26, 16, 7 } do
		rod(d, 0.3, t * CFrame.new(0, 40, 1 + k * 0.06), k % 2 == 1 and RED or CREAM, QUIET)
	end
	for _, sx in { -1, 1 } do
		striped(Vector3.new(3, 68, 3), t * CFrame.new(sx * 26.5, 34, 0), "Y", 9)
	end
	striped(Vector3.new(56, 3, 3), t * CFrame.new(0, 67.5, 0), "X", 9)
	for k = 0, 12 do
		bulb(t * CFrame.new(-26 + k * 52 / 12, 67.5, 2), k + 1, 2)
	end
	local splat = block(Vector3.new(30, 9, 1), t * CFrame.new(0, 75, 0), RED, { Name = "SplatSign" })
	sign(splat, "SPLAT!", rgb(255, 255, 255))
	glow(block(Vector3.new(1, 1, 1), t * CFrame.new(0, 40, 8), GOLD, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false }), rgb(255, 220, 150))
end

function drop.check(lp)
	if lp.Y < drop.Y0 - 2 then
		return { slot = drop.slotAt(lp.X) }
	end
	return nil
end
function drop.giveUp(lp)
	return { slot = drop.slotAt(lp.X) }
end

---------------------------------------------------------------- Capsule Spin: the round board

local spin = { name = "Spin", bumpers = {}, colour = rgb(31, 143, 138) }
do
	spin.cf = CFrame.new(116, 0, 6) * CFrame.Angles(0, -math.pi / 2, 0) -- its front faces the plaza
	spin.C, spin.RO, spin.RI = 72, 60, 50 -- height of the middle, radius of the ring, radius of the launch rail
	spin.cups = { -- u, height above the middle, kind (3 = the grand cup)
		{ -31, -2, 1 }, { 31, -2, 1 }, { -17, -13, 2 }, { 17, -13, 2 }, { 0, -20, 3 },
		{ -37, -20, 1 }, { 37, -20, 1 }, { -19, -36, 2 }, { 19, -36, 2 },
	}
end

local function buildSpin()
	local b = spin
	local C, RO, RI = b.C, b.RO, b.RI
	local S = RO + 6
	local function L(u, y, w)
		return b.cf * CFrame.new(u, y, w or D / 2)
	end
	local function pol(deg, r)
		local a = math.rad(deg)
		return math.cos(a) * r, C + math.sin(a) * r
	end
	block(Vector3.new(2 * S + 6, 6, D + 6), L(0, 3), rgb(122, 31, 61), { Name = "SpinBase" })
	block(Vector3.new(2 * S, 2 * S, 1), L(0, C, -0.5), NIGHT, { Name = "SpinBack" })
	block(Vector3.new(2 * S, 2 * S, 1), L(0, C, D + 0.5), CREAM, { Transparency = 1, Name = "SpinGlass" })
	rod(2 * RO, 0.5, L(0, C, 0.25), b.colour, { Name = "SpinField", CanCollide = false })
	for _, sg in { -1, 1 } do
		striped(Vector3.new(3.4, 2 * S + 4, D + 3), L(sg * (S + 1.5), C), "Y", 13)
		striped(Vector3.new(2 * S + 6, 3.4, D + 3), L(0, C + sg * (S + 1.5)), "X", 13)
		for k = 0, 16 do
			bulb(L(sg * (S + 1.5), C - S + k * 2 * S / 16, D + 2), k + 1)
			bulb(L(-S + k * 2 * S / 16, C + sg * (S + 1.5), D + 2), k + 2)
		end
	end
	-- the candy ring is the wall of the field; the white rail inside it on the left is the launch lane
	for k = 0, 71 do
		local u, y = pol(k * 5, RO + 1.5)
		block(Vector3.new(5.6, 3, D + 2), L(u, y) * CFrame.Angles(0, 0, math.rad(k * 5 - 90)), k % 2 == 0 and RED or CREAM, { Name = "Ring" })
	end
	for a = 252, 96, -4 do
		local u, y = pol(a, RI)
		block(Vector3.new(3.8, 1.3, D), L(u, y) * CFrame.Angles(0, 0, math.rad(a - 90)), CREAM, { Name = "Rail" })
	end
	local name = block(Vector3.new(50, 13, 2), L(0, C + S + 10, D / 2), PURPLE, { Name = "SpinSign" })
	sign(name, "CAPSULE SPIN", rgb(255, 224, 102))
	for k = 0, 9 do
		bulb(L(-25 + k * 50 / 9, C + S + 17.2, D / 2), k + 1, 1.8)
	end
	-- squishy faces in the corners (the machine in Mac's photo had playing cards there; cards and other
	-- casino pictures stay out of the game)
	for i, c in { { -1, 1, rgb(255, 216, 74) }, { 1, 1, rgb(255, 127, 191) }, { 1, -1, rgb(157, 255, 122) }, { -1, -1, rgb(143, 208, 255) } } do
		local u, y = c[1] * (S - 10), C + c[2] * (S - 10)
		ball(13, L(u, y, 1), c[3], QUIET)
		for _, e in { -1, 1 } do
			ball(1.5, L(u + e * 2.2, y + 1, 7), rgb(26, 26, 26), QUIET)
			ball(1.9, L(u + e * 3.9, y - 1, 5.8), rgb(255, 143, 181), QUIET)
		end
	end
	-- pegs in arcs and fans. Arcs are domes or side walls, never bowls, so nothing can cradle a capsule.
	local function peg(u, y, i)
		rod(1.6, D, L(u, y), CANDY[i % 4 + 1], { Name = "Peg", Material = Enum.Material.Neon })
	end
	local function arc(cu, cy, r, a0, a1, n, i)
		for k = 0, n - 1 do
			local a = math.rad(a0 + (a1 - a0) * k / (n - 1))
			peg(cu + math.cos(a) * r, C + cy + math.sin(a) * r, i)
		end
	end
	for _, m in { -1, 1 } do
		arc(m * 15, 30, 13, m > 0 and 10 or 170, m > 0 and 120 or 60, 6, 0)
		arc(m * 34, 34, 9, m > 0 and 0 or 180, m > 0 and 80 or 100, 4, 2)
		arc(0, 0, 44, m > 0 and 6 or 174, m > 0 and -20 or 200, 5, 3)
		arc(m * 33, -26, 12, m > 0 and 70 or 110, m > 0 and -30 or 210, 5, 1)
		for i, p in { { 40, 22 }, { 42, -6 }, { 12, -2 }, { 26, -22 }, { 9, -34 }, { 30, -38 }, { 6, -44 }, { 20, -46 } } do
			peg(m * p[1], C + p[2], i)
		end
	end
	arc(0, 22, 11, 35, 145, 5, 1) -- a dome over the bunny
	bumper(b, 0, C + 40)
	bumper(b, -39, C + 8)
	bumper(b, 39, C + 8)
	-- two spinner wheels: real spinning paddles on a motor, which bat capsules about
	b.wheels = {}
	for _, m in { -1, 1 } do
		local at = L(m * 24, C + 17)
		local hub = rod(2, D, at, CREAM, QUIET)
		local wheel = rod(7, D - 2, at, rgb(255, 255, 255), { Anchored = false, Name = "Spinner" })
		for k = 0, 2 do
			local paddle = block(Vector3.new(11, 1.6, D - 2), at * CFrame.Angles(0, 0, k * math.pi / 3), CAPS[k * 2 + 1], { Anchored = false, Name = "Paddle" })
			local w = Instance.new("WeldConstraint")
			w.Part0 = wheel
			w.Part1 = paddle
			w.Parent = wheel
		end
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		-- the hinge turns about the board's own Z
		a0.Parent = hub
		a1.Parent = wheel
		a0.WorldCFrame = at * CFrame.Angles(0, -math.pi / 2, 0)
		a1.WorldCFrame = at * CFrame.Angles(0, -math.pi / 2, 0)
		local hinge = Instance.new("HingeConstraint")
		hinge.Attachment0 = a0
		hinge.Attachment1 = a1
		hinge.ActuatorType = Enum.ActuatorType.Motor
		hinge.AngularVelocity = m * 3 -- tune
		hinge.MotorMaxTorque = 1e8
		hinge.Parent = hub
		table.insert(b.wheels, wheel)
	end
	-- the big bunny in the middle is solid; a capsule rolls off it
	do
		local PINK, DEEP = rgb(255, 179, 209), rgb(255, 127, 168)
		local y = C + 8
		ball(17, L(0, y), PINK, { Name = "Bunny" })
		for _, e in { -1, 1 } do
			for j, s in { Vector3.new(4.6, 12, 4), Vector3.new(2.2, 7, 2) } do
				local ear = block(s, L(e * 5, y + 12.5, D / 2 + (j - 1) * 1.6) * CFrame.Angles(0, 0, -e * 0.25), j == 1 and PINK or DEEP, QUIET)
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Sphere
				mesh.Parent = ear
			end
			ball(1.9, L(e * 3.6, y + 1.5, D / 2 + 7.5), rgb(26, 26, 26), QUIET)
			ball(2.8, L(e * 6, y - 2, D / 2 + 5.6), DEEP, QUIET)
		end
		ball(1.2, L(0, y - 0.6, D / 2 + 8.4), rgb(255, 93, 138), QUIET)
	end
	-- nine catcher cups, for show; the server catches a capsule that drops into one
	local cupCols = { rgb(74, 184, 255), rgb(255, 177, 61), GOLD }
	for _, c in b.cups do
		local u, y = c[1], C + c[2]
		block(Vector3.new(9, 1.6, D - 1), L(u, y - 3), cupCols[c[3]], { CanCollide = false, CanQuery = false, CanTouch = false, Material = c[3] == 3 and Enum.Material.Neon or Enum.Material.SmoothPlastic, Name = "Cup" })
		for _, e in { -1, 1 } do
			block(Vector3.new(1.6, 8, D - 1), L(u + e * 5.4, y) * CFrame.Angles(0, 0, -e * 0.35), CREAM, QUIET)
		end
		if c[3] == 3 then
			local tag = block(Vector3.new(6, 4, 0.3), L(u, y - 3, D - 0.2), GOLD, QUIET)
			sign(tag, "⭐", rgb(255, 255, 255))
		end
	end
	-- the tray at the very bottom, where a capsule that misses every cup ends up
	block(Vector3.new(24, 2, D), L(0, C - RO + 5), GOLD, { CanCollide = false, CanQuery = false, CanTouch = false, Name = "Tray" })
	for _, y in { C + 30, C - 30 } do
		glow(block(Vector3.new(1, 1, 1), L(0, y, D), GOLD, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false }), rgb(190, 255, 240))
	end
	-- the launch: round the lane from the bottom left, up and over the top
	local lane = (RI + RO) / 2
	local su, sy = pol(250, lane)
	spring(b, su, sy)
	function b.path(s)
		local u, y = pol(250 - s * 165, lane)
		return L(u, y)
	end
	b.start = L(su, sy)
	b.pull = 0
	b.launchSeconds = 1.9
	b.launchVelocity = Vector3.new(22, -2, 0)
	gate(b, Vector3.new(44, 0, 0), "CAPSULE SPIN")
end

function spin.check(lp)
	for i, c in spin.cups do
		local du, dy = lp.X - c[1], lp.Y - (spin.C + c[2] + 1)
		if du * du + dy * dy < 4.5 * 4.5 then
			return { cup = i }
		end
	end
	if lp.Y < spin.C - spin.RO + 13 and math.abs(lp.X) < 18 then
		return { drain = true }
	end
	return nil
end
function spin.giveUp()
	return { drain = true }
end

---------------------------------------------------------------- riding

local function alive(player, char)
	local hum = char:FindFirstChildOfClass("Humanoid")
	return player.Parent ~= nil and char.Parent ~= nil and hum ~= nil and hum.Health > 0
end

-- seal the player in a capsule at cf. The capsule is the root of the pair, so the server moves both.
-- (Mac: "Have the player face forward") The rider stands upright in the capsule, facing out of the board
-- toward the camera, and stays that way: the capsule is kept from turning as it falls.
local FORWARD = CFrame.Angles(0, math.pi, 0) -- a character's front is its -Z; a board's front is its +Z

local function seat(player, char, b)
	local cf = b.start * FORWARD
	local n = 0
	for _ in riders do
		n += 1
	end
	local capsule = Instance.new("Part")
	capsule.Name = "RideCapsule"
	capsule.Shape = Enum.PartType.Ball
	capsule.Size = Vector3.new(2 * R, 2 * R, 2 * R)
	capsule.Material = Enum.Material.SmoothPlastic -- (Glass was invisible on a phone)
	capsule.Color = CAPS[(player.UserId + n) % #CAPS + 1]
	capsule.Transparency = 0.78 -- (0.6 looked like a murky grey ball at night)
	capsule.TopSurface = Enum.SurfaceType.Smooth
	capsule.BottomSurface = Enum.SurfaceType.Smooth
	capsule.CastShadow = false
	capsule.Anchored = true
	capsule.RootPriority = 127
	capsule.CFrame = cf
	capsule.Parent = root
	local lamp = Instance.new("PointLight") -- lights the rider, who was a dark shape in a dark ball
	lamp.Range = 14
	lamp.Brightness = 1.2
	lamp.Shadows = false
	lamp.Parent = capsule
	local hum = char:FindFirstChildOfClass("Humanoid")
	hum.PlatformStand = true
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") then
			d.Massless = true
			d.CollisionGroup = "Rider"
		end
	end
	char:PivotTo(cf)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = capsule
	weld.Part1 = char:FindFirstChild("HumanoidRootPart")
	weld.Parent = capsule
	local st = { ball = capsule, lean = 0, char = char, loose = {} }
	riders[player] = st
	-- (Mac: "maybe have the player ragdoll a little bit in the capsule", then "the small ragdoll effect")
	-- Only the shoulders and hips go loose: each joint is switched off (not removed) and a ball socket
	-- with a narrow swing holds the limb on, so arms and legs flop as the capsule is knocked about. The
	-- neck and waist stay rigid, so nothing can come apart. finish() switches the joints back on.
	if Config.RideRagdoll then
		for _, m in char:GetDescendants() do
			if m:IsA("Motor6D") and m.Part0 and m.Part1 and (string.find(m.Name, "Shoulder") or string.find(m.Name, "Hip")) then
				local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
				a0.Name, a1.Name = "RideLoose", "RideLoose"
				a0.CFrame, a1.CFrame = m.C0, m.C1
				a0.Parent, a1.Parent = m.Part0, m.Part1
				local socket = Instance.new("BallSocketConstraint")
				socket.Name = "RideLoose"
				socket.Attachment0, socket.Attachment1 = a0, a1
				socket.LimitsEnabled = true
				socket.UpperAngle = 45 -- tune: how far a limb swings from where it hangs
				socket.TwistLimitsEnabled = true
				socket.TwistLowerAngle, socket.TwistUpperAngle = -20, 20
				socket.Parent = m.Part1
				m.Enabled = false
				table.insert(st.loose, { motor = m, made = { socket, a0, a1 } })
			end
		end
	end
	-- the client holds its camera out in front of the board, looking at the capsule
	st.out = (b.cf * CFrame.new(0, 0, 1)).Position - b.cf.Position
	RideRemote:FireClient(player, true, capsule, st.out)
	return st
end

-- let the player out, standing at cf (nil when they left or died: just tidy up)
local function finish(player, st, cf)
	if riders[player] ~= st then
		return
	end
	riders[player] = nil
	st.ball:Destroy() -- takes the weld with it
	local char = st.char
	if char.Parent then
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.PlatformStand = false
		end
		for _, l in st.loose do -- limbs back on their joints before the body is handed back
			l.motor.Enabled = true
			for _, made in l.made do
				made:Destroy()
			end
		end
		for _, d in char:GetDescendants() do
			if d:IsA("BasePart") then
				d.Massless = false
				d.CollisionGroup = "Default"
				d.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
				d.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
			end
		end
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if hrp and player.Parent then
			pcall(function()
				hrp:SetNetworkOwner(player) -- hand the body back to its player
			end)
		end
		if cf then
			-- On Mac's first play the ride ended and left them standing inside the board: the server moved
			-- the body while the phone was taking it back, and the phone's own idea of where it stood won.
			-- So the phone is told to move itself too (below), and the server checks again a moment later.
			char:PivotTo(cf)
			for _, after in { 0.3, 1 } do
				task.delay(after, function()
					if char.Parent and not riders[player] and (char:GetPivot().Position - cf.Position).Magnitude > 25 then
						char:PivotTo(cf)
					end
				end)
			end
		end
	end
	if player.Parent then
		RideRemote:FireClient(player, false, cf)
	end
end

-- move an anchored capsule: at(t) gives its CFrame for t from 0 to 1. False if the rider is gone.
local function glide(player, st, seconds, at)
	local t = 0
	while t < seconds do
		t += task.wait()
		if not alive(player, st.char) then
			return false
		end
		st.ball.CFrame = at(math.min(t / seconds, 1))
	end
	return true
end

local function pop(st)
	play(st.char:FindFirstChild("HumanoidRootPart") or st.ball, "pop", 0.7)
	confetti(st.ball.CFrame)
end

-- the free fall through the pegs. Returns what the board's check found, or nil if the rider is gone.
local function fall(player, st, b)
	local capsule = st.ball
	local inverse = b.cf:Inverse()
	local right = (b.cf * CFrame.new(1, 0, 0)).Position - b.cf.Position
	local up = Vector3.new(0, 1, 0)
	capsule.Anchored = false
	pcall(function()
		capsule:SetNetworkOwner(nil) -- the server runs every capsule, so they bump each other the same for everyone
	end)
	local v = b.launchVelocity
	capsule.AssemblyLinearVelocity = right * v.X + up * v.Y
	local att = Instance.new("Attachment")
	att.Parent = capsule
	local force = Instance.new("VectorForce")
	force.Attachment0 = att
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Parent = capsule
	-- hold the capsule's facing, so the rider inside stays upright and looks out at the camera
	local upright = Instance.new("AlignOrientation")
	upright.Mode = Enum.OrientationAlignmentMode.OneAttachment
	upright.Attachment0 = att
	upright.CFrame = b.cf * FORWARD
	upright.RigidityEnabled = true
	upright.Parent = capsule
	local started, nudges = os.clock(), 0
	local lowest, lowestAt = math.huge, os.clock()
	local found
	while not found do
		local dt = task.wait()
		if not alive(player, st.char) then
			return nil
		end
		local lp = inverse * capsule.Position
		local m = capsule.AssemblyMass
		force.Force = up * (m * workspace.Gravity * (1 - GRAVITY)) + right * (st.lean * m * LEAN)
		for _, bump in b.bumpers do
			local du, dy = lp.X - bump.u, lp.Y - bump.y
			local dist = math.sqrt(du * du + dy * dy)
			if dist < 2.5 + R + 0.6 and os.clock() - bump.last > 0.3 then
				bump.last = os.clock()
				if dist < 0.01 then
					du, dy, dist = 0, 1, 1
				end
				capsule.AssemblyLinearVelocity = (right * du + up * dy) * (KICK / dist) -- thrown straight back off the bumper, like pinball
				play(capsule, "bumper", 0.5)
				bump.cap.Color = rgb(255, 255, 255)
				task.delay(0.15, function()
					bump.cap.Color = rgb(255, 59, 87)
				end)
			end
		end
		found = b.check(lp)
		if not found then
			-- A capsule that has not got any lower for 5 seconds is stuck, whether it lies still or keeps
			-- bouncing in one place (the old check only caught lying still, so "bumping forever" slipped
			-- past it). It is thrown up and toward the middle of the board; after three throws, or too
			-- long, the ride ends.
			if lp.Y < lowest - 3 then
				lowest, lowestAt = lp.Y, os.clock()
			end
			if os.clock() - lowestAt > 5 then
				lowest, lowestAt = lp.Y, os.clock()
				nudges += 1
				capsule.AssemblyLinearVelocity = right * (lp.X > 0 and -UNSTICK_SIDE or UNSTICK_SIDE) + up * UNSTICK_UP -- a small hop, about 2 studs high
			end
			if nudges >= 3 or os.clock() - started > MAX_SECONDS then
				found = b.giveUp(lp)
			end
		end
	end
	force:Destroy()
	upright:Destroy()
	capsule.Anchored = true
	return found
end

-- pull back on the spring, shoot round the launch path, then fall. Repeats if the capsule comes back down the lane.
local function launchAndFall(player, st, b)
	while true do
		if b.path then -- a board with a launch (Capsule Spin): shoot round its path first
			local from = b.start
			if b.pull > 0 and not glide(player, st, 0.5, function(t)
				return from * CFrame.new(0, -b.pull * t, 0)
			end) then
				return nil
			end
			play(st.ball, "whoosh", 0.7)
			play(st.ball, "bumper", 0.5, 0.7)
			if not glide(player, st, b.launchSeconds, function(t)
				local e = 1 - (1 - t) * (1 - t) -- fast off the spring, slowing toward the top
				return b.path(e) * CFrame.Angles(0, 0, -e * 14)
			end) then
				return nil
			end
		end
		if b.pick then
			-- wait at the top while the player picks a lane, one whole lane per press
			local pick = b.pick
			local lane, t, last, held = pick.start, 0, 0, 0
			st.dropNow = false
			RideRemote:FireClient(player, true, st.ball, st.out, true) -- show the Drop button
			while not st.dropNow and t < pick.seconds do
				local dt = task.wait()
				t += dt
				if not alive(player, st.char) then
					return nil
				end
				local dir = st.lean > 0 and 1 or (st.lean < 0 and -1 or 0)
				if dir ~= 0 and (dir ~= last or held >= pick.again) then
					lane = math.clamp(lane + dir, 1, #b.centres)
					held = 0
				end
				held = dir ~= 0 and held + dt or 0
				last = dir
				st.ball.CFrame = b.cf * CFrame.new(b.centres[lane], pick.y, D / 2) * FORWARD
			end
			RideRemote:FireClient(player, true, st.ball, st.out, false)
		end
		local found = fall(player, st, b)
		if not found or not found.relaunch then
			return found
		end
		st.ball.CFrame = b.start
	end
end

local flying = {} -- players in the air out of a cannon: [player] = { ball, ends, cheered = { [who] = true } }
local RideFly
local RAINBOW = { rgb(255, 59, 87), rgb(255, 160, 40), rgb(255, 225, 60), rgb(73, 209, 125), rgb(74, 163, 255), rgb(170, 100, 255) }

local function celebrate(player, st, at)
	play(st.ball, "fanfare", 0.7)
	confetti(at)
	return glide(player, st, 1.6, function(t)
		return at * CFrame.new(0, math.abs(math.sin(t * math.pi * 3)) * 3, 0) * CFrame.Angles(0, t * math.pi * 4, 0)
	end)
end

-- out of the cannon, across the map, splat on the board, slide down, and back to the capsule machine
local function cannonShot(player, st, cannon)
	local b = drop
	local from = st.ball.CFrame
	if not glide(player, st, 0.5, function(t)
		return from:Lerp(cannon.breech, t)
	end) then
		return false
	end
	st.ball.Transparency = 1 -- the capsule is gone; from here the unseen ball only carries the player
	RideRemote:FireClient(player, true, nil, nil) -- the camera goes back to following the player for the flight
	st.ball.CanCollide = false
	task.wait(0.6)
	if not alive(player, st.char) then
		return false
	end
	play(st.ball, "boom", 0.8)
	confetti(CFrame.new(cannon.mouth))
	local hit = (b.target * CFrame.new((math.random() - 0.5) * 24, 40 + (math.random() - 0.5) * 20, 1.9)).Position
	local a = cannon.mouth
	local bend = b.hoop - a:Lerp(hit, 0.5) -- the shot rises to the hoop and passes through its middle half way
	local function arc(t)
		return a:Lerp(hit, t) + bend * (4 * t * (1 - t))
	end
	-- (Mac said yes to "Sparkle trail and whoosh": "a rainbow trail and a loud wheee so the whole plaza
	-- looks up") The trail hangs in the air for a moment behind the flyer.
	local t0, t1 = Instance.new("Attachment"), Instance.new("Attachment")
	t0.Position, t1.Position = Vector3.new(0, 0, 2.5), Vector3.new(0, 0, -2.5)
	t0.Parent, t1.Parent = st.ball, st.ball
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = t0, t1
	local keys = {}
	for k, c in RAINBOW do
		keys[k] = ColorSequenceKeypoint.new((k - 1) / (#RAINBOW - 1), c)
	end
	trail.Color = ColorSequence.new(keys)
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	trail.Lifetime = 1.6
	trail.LightEmission = 0.8
	trail.FaceCamera = true
	trail.Parent = st.ball
	play(st.ball, "slide", 1, 1.5) -- the "wheee": a slide whistle, with the rush of air under it
	play(st.ball, "whoosh", 1)
	-- everyone else gets a cheer button while this player is in the air
	local FLIGHT = 3.8 -- tune: about 215 studs, the same speed as the old 155-stud shot
	flying[player] = { ball = st.ball, ends = os.clock() + FLIGHT, cheered = {} }
	RideFly:FireAllClients(player, FLIGHT)
	local through = false
	local ok = glide(player, st, FLIGHT, function(t)
		if t >= 0.5 and not through then
			through = true
			-- fireworks round the hoop
			play(b.hoopPart, "boom", 0.9, 1.3)
			for k = 1, 6 do
				task.delay((k - 1) * 0.12, function()
					confetti(CFrame.new(b.hoop + Vector3.new(0, (math.random() - 0.5) * 34, (math.random() - 0.5) * 44)))
				end)
			end
			task.delay(0.35, play, b.hoopPart, "boom", 0.7, 1.7)
		end
		local p = arc(t)
		return CFrame.lookAt(p, arc(t + 0.02)) * CFrame.Angles(-math.pi / 2, 0, t * 6) -- head first, spinning
	end)
	flying[player] = nil
	trail.Enabled = false
	if not ok then
		return false
	end
	local into = (b.target * CFrame.new(0, 0, -1)).Position - b.target.Position
	local flat = CFrame.lookAt(hit, hit + into) -- face and belly against the board
	st.ball.CFrame = flat
	play(st.ball, "splat", 0.9)
	play(st.ball, "oof", 0.9)
	task.wait(0.9)
	if not alive(player, st.char) then
		return false
	end
	play(st.ball, "slide", 0.6)
	return glide(player, st, 2.2, function(t)
		return CFrame.new(0, -(hit.Y - 4) * t * t, 0) * flat
	end)
end

-- (Mac: "the smile faces on the ride, those need to be prizes now"; picked "Fun effects, nothing to spend"
-- on a card) Each of the four smiley slots gives a show-off effect on the player for a while after the
-- ride. Nothing here is Coins, capsules or anything kept. Which slot gives which is my pick.
-- (Mac: "Make the effects random per smile face slot add more effects too") Any smiley slot gives one of
-- these at random, never the one the player got last time.
local FUN_SLOTS = { [1] = true, [2] = true, [6] = true, [7] = true }
local FUN = {
	{ label = "🌈 Rainbow Trail", text = "🌈 You won a Rainbow Trail!", kind = "trail" },
	{ label = "😀 Big Head", text = "😀 You won a Big Head!", kind = "head", scale = 1.8 },
	{ label = "🤏 Tiny Head", text = "🤏 You won a Tiny Head!", kind = "head", scale = 0.55 },
	{ label = "✨ Sparkles", text = "✨ You won Sparkles!", kind = "sparkles" },
	{ label = "💡 Golden Glow", text = "💡 You won a Golden Glow!", kind = "glow" },
	{ label = "🔥 Flames", text = "🔥 You won Flames!", kind = "fire" },
	{ label = "🫧 Bubbles", text = "🫧 You won Bubbles!", kind = "bubbles" },
	{ label = "🪩 Disco Lights", text = "🪩 You won Disco Lights!", kind = "disco" },
}
local RidePrize -- server to one player: you have this effect for this many seconds
local lastFun = {} -- [player] = index into FUN
local function funPrize(player, char)
	local n = math.random(#FUN)
	if n == lastFun[player] then
		n = n % #FUN + 1
	end
	lastFun[player] = n
	local prize = FUN[n]
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not prize or not hrp or not hum then
		return
	end
	for _, d in char:GetDescendants() do -- one effect at a time: a new prize replaces the last
		if d.Name == "RidePrize" then
			d:Destroy()
		end
	end
	local seconds = Config.RidePrizeSeconds
	local made = {}
	local function keep(inst, parent)
		inst.Name = "RidePrize"
		inst.Parent = parent
		table.insert(made, inst)
		return inst
	end
	local kind = prize.kind
	local headScale = hum:FindFirstChild("HeadScale")
	if kind == "head" and not (headScale and headScale:IsA("NumberValue")) then
		kind, prize = "sparkles", FUN[4] -- an old blocky avatar has no head size to change
	end
	if kind == "trail" then
		local t0, t1 = keep(Instance.new("Attachment"), hrp), keep(Instance.new("Attachment"), hrp)
		t0.Position, t1.Position = Vector3.new(0, 1.5, 0), Vector3.new(0, -1.5, 0)
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = t0, t1
		local keys = {}
		for k, c in RAINBOW do
			keys[k] = ColorSequenceKeypoint.new((k - 1) / (#RAINBOW - 1), c)
		end
		trail.Color = ColorSequence.new(keys)
		trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
		trail.Lifetime = 1.2
		trail.LightEmission = 0.7
		keep(trail, hrp)
	elseif kind == "head" then
		local was = headScale.Value
		headScale.Value = was * prize.scale -- tune
		local marker = keep(Instance.new("Folder"), char)
		marker.Destroying:Connect(function() -- runs when the time is up or another prize replaces this one
			if headScale.Parent then
				headScale.Value = was
			end
		end)
	elseif kind == "sparkles" then
		local e = Instance.new("ParticleEmitter")
		e.Rate = 14
		e.Lifetime = NumberRange.new(0.8, 1.4)
		e.Speed = NumberRange.new(2, 5)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
		e.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, BULBS[1]), ColorSequenceKeypoint.new(0.5, BULBS[2]), ColorSequenceKeypoint.new(1, BULBS[3]) })
		e.LightEmission = 0.8
		keep(e, hrp)
	elseif kind == "fire" then
		local fire = Instance.new("Fire")
		fire.Size = 6
		fire.Heat = 12
		keep(fire, hrp)
	elseif kind == "bubbles" then
		local e = Instance.new("ParticleEmitter")
		e.Rate = 8
		e.Lifetime = NumberRange.new(2, 3)
		e.Speed = NumberRange.new(1, 2)
		e.SpreadAngle = Vector2.new(60, 60)
		e.Acceleration = Vector3.new(0, 4, 0) -- they float up
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.8, 1.1), NumberSequenceKeypoint.new(1, 0) })
		e.Transparency = NumberSequence.new(0.35)
		e.Color = ColorSequence.new(rgb(170, 235, 255))
		e.LightEmission = 0.4
		keep(e, hrp)
	elseif kind == "disco" then
		local light = Instance.new("PointLight")
		light.Range = 22
		light.Brightness = 3
		light.Shadows = false
		keep(light, hrp)
		task.spawn(function()
			local k = 0
			while light.Parent do
				k += 1
				light.Color = RAINBOW[(k - 1) % #RAINBOW + 1]
				task.wait(0.3)
			end
		end)
	else
		local light = Instance.new("PointLight")
		light.Color = GOLD
		light.Range = 18
		light.Brightness = 2
		light.Shadows = false
		keep(light, hrp)
		local outline = Instance.new("Highlight")
		outline.FillColor = GOLD
		outline.FillTransparency = 0.75
		outline.OutlineColor = GOLD
		outline.DepthMode = Enum.HighlightDepthMode.Occluded
		keep(outline, char)
	end
	if Rides.onFun then
		Rides.onFun(player, prize.text)
	end
	-- (Mac: "The winning effects should be labeled with a timer to notify the player of the lasting
	-- effect") The player's own screen shows the effect's name and counts down the time left.
	RidePrize:FireClient(player, prize.label, seconds)
	task.delay(seconds, function()
		for _, inst in made do
			inst:Destroy()
		end
	end)
end

local function rideSteps(player, b, st)
	local char = st.char
	play(st.ball, "pop", 0.5, 1.3)
	local found = launchAndFall(player, st, b)
	if not found then
		return finish(player, st, nil)
	end
	local out = b.exit
	local ok = true
	if b == drop then
		local i = found.slot
		local at = b.cf * CFrame.new(b.centres[i], 11, D / 2) * FORWARD
		local from = st.ball.CFrame
		ok = glide(player, st, 0.3, function(t)
			return from:Lerp(at, t)
		end)
		if ok and i == b.GRAND then
			-- (Mac: "Grand prize can be a capsule") Main decides whether this player is due one
			if Rides.onGrand then
				Rides.onGrand(player)
			end
			ok = celebrate(player, st, at)
		elseif ok and b.CANNONS[i] then
			ok = cannonShot(player, st, b.cannons[i])
			out = Rides.machineSpot -- (Mac: "then transport to the gumball machine like the start of the game")
		elseif ok then
			task.wait(0.4)
		end
	else
		if found.cup then
			local c = b.cups[found.cup]
			local at = b.cf * CFrame.new(c[1], b.C + c[2] + 2, D / 2)
			local from = st.ball.CFrame
			ok = glide(player, st, 0.25, function(t)
				return from:Lerp(at, t)
			end)
			if ok and c[3] == 3 then
				ok = celebrate(player, st, at)
			elseif ok then
				task.wait(0.6)
			end
		else
			task.wait(0.3)
		end
	end
	if not ok or not alive(player, char) then
		return finish(player, st, nil)
	end
	if st.ball.Transparency < 1 then
		pop(st)
	end
	finish(player, st, out)
	if b == drop and FUN_SLOTS[found.slot] and alive(player, char) then
		funPrize(player, char)
	end
end

local function ride(player, b)
	local char = player.Character
	if riders[player] or not char or not char:FindFirstChild("HumanoidRootPart") or not alive(player, char) then
		return
	end
	local st = seat(player, char, b)
	-- whatever goes wrong inside, the rider is always let out by the gate
	local ok, err = pcall(rideSteps, player, b, st)
	if not ok then
		warn("ride failed:", err)
	end
	if riders[player] == st then
		finish(player, st, alive(player, char) and b.exit or nil)
	end
end

-- world: the table World.build returned. remote(class, name) makes a remote in the game's Remotes folder.
function Rides.start(world, remote)
	root = Instance.new("Folder")
	root.Name = "Rides"
	root.Parent = world.root
	Rides.machineSpot = world.spawn.CFrame * CFrame.new(0, 3, 0) -- where a new player first stands, facing the capsule machine
	RideRemote = remote("RemoteEvent", "Ride") -- server: you are on a ride (true) or off it (false)
	local RideLean = remote("RemoteEvent", "RideLean") -- client: lean left (-1), right (1) or neither (0)
	pcall(function()
		-- a rider's own body touches nothing; only the capsule round them bumps things
		PhysicsService:RegisterCollisionGroup("Rider")
		PhysicsService:CollisionGroupSetCollidable("Rider", "Default", false)
		PhysicsService:CollisionGroupSetCollidable("Rider", "Rider", false)
	end)
	local boards = { drop }
	buildDrop()
	if Config.RideSpin then -- switched off for now (Mac: "I need the other board removed because this one isn't functioning properly")
		buildSpin()
		for _, wheel in spin.wheels do
			pcall(function()
				wheel:SetNetworkOwner(nil)
			end)
		end
		table.insert(boards, spin)
	end
	-- slide the moving row. The pegs are told their speed as well as their place, so they push a capsule
	-- the way a moving thing should.
	task.spawn(function()
		local REACH, PERIOD = 6, 4 -- tune: studs each way, seconds for there and back
		local right = (drop.cf * CFrame.new(1, 0, 0)).Position - drop.cf.Position
		local turn = CFrame.Angles(0, math.pi / 2, 0)
		local t = 0
		while true do
			t += task.wait()
			local w = 2 * math.pi / PERIOD
			local off, speed = REACH * math.sin(t * w), REACH * w * math.cos(t * w)
			for _, m in drop.movers do
				m.part.CFrame = drop.cf * CFrame.new(m.u + off, m.y, D / 2) * turn
				m.part.AssemblyLinearVelocity = right * speed
			end
		end
	end)
	for _, b in boards do
		b.prompt.Triggered:Connect(function(player)
			if Rides.onRide then
				task.spawn(Rides.onRide, player)
			end
			task.spawn(ride, player, b)
		end)
	end
	-- (Mac said yes to "Crowd cheer": "Players on the plaza get a quick cheer button as someone flies over,
	-- and the flyer hears the crowd") One cheer per player per flight; the crowd sound plays from the flyer,
	-- so the flyer and everyone near the path hear it, and clapping hands pop up over the one who cheered.
	RideFly = remote("RemoteEvent", "RideFly") -- server to everyone: this player is in the air for this many seconds
	local RideCheer = remote("RemoteEvent", "RideCheer") -- client: cheer for whoever is flying
	RideCheer.OnServerEvent:Connect(function(player)
		for flyer, f in flying do
			if flyer ~= player and not f.cheered[player] and os.clock() < f.ends + 1 and f.ball.Parent then
				f.cheered[player] = true
				if not f.sound then
					f.sound = true
					play(f.ball, "cheer", 1)
				end
				local head = player.Character and player.Character:FindFirstChild("Head")
				if head then
					local gui = Instance.new("BillboardGui")
					gui.Name = "Cheer"
					gui.Size = UDim2.fromScale(3, 3)
					gui.StudsOffset = Vector3.new(0, 3.5, 0)
					local label = Instance.new("TextLabel")
					label.BackgroundTransparency = 1
					label.Size = UDim2.fromScale(1, 1)
					label.TextScaled = true
					label.Text = "👏"
					label.Parent = gui
					gui.Parent = head
					task.delay(2, function()
						gui:Destroy()
					end)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastFun[player] = nil
	end)
	RidePrize = remote("RemoteEvent", "RidePrize")
	local RideDrop = remote("RemoteEvent", "RideDrop") -- client: let go of my capsule now
	RideDrop.OnServerEvent:Connect(function(player)
		local st = riders[player]
		if st then
			st.dropNow = true
		end
	end)
	RideLean.OnServerEvent:Connect(function(player, dir)
		local st = riders[player]
		if st and type(dir) == "number" then
			st.lean = math.clamp(dir, -1, 1)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		local st = riders[player]
		if st then
			riders[player] = nil
			st.ball:Destroy()
		end
	end)
	Rides.boards = { Drop = drop, Spin = spin }
end

return Rides
