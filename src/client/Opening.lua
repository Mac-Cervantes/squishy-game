-- The full-screen capsule opening: the big moment of the game.
-- Capsule drops in front of a shiny background, you tap it three times, it pops with a party horn and
-- confetti, the squishy bounces out and a card tells you everything about it. Hold the squishy to squish.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Squishies = require(Shared.Squishies)
local Builder = require(Shared.SquishyBuilder)
local Audio = require(script.Parent.Audio)
local Ui = require(script.Parent.Ui)

local Opening = {}

local TAPS = 3
local CENTRE = Vector3.new(0, 2.3, 0)
local CAPSULE = 4.6
local CONFETTI = {
	Color3.fromRGB(255, 92, 110), Color3.fromRGB(255, 205, 70), Color3.fromRGB(110, 225, 130),
	Color3.fromRGB(100, 190, 255), Color3.fromRGB(205, 130, 255), Color3.fromRGB(255, 255, 255),
}
local SHELL = { Color3.fromRGB(255, 110, 150), Color3.fromRGB(90, 180, 255), Color3.fromRGB(255, 190, 60), Color3.fromRGB(120, 215, 130), Color3.fromRGB(190, 130, 255) }

local gui, bg, bgGradient, rays, glow, viewport, camera, tapButton, tapLabel, confettiLayer, flash, card, hint
local rayBars = {}
local busy = false

local function build(playerGui)
	gui = Ui.new("ScreenGui", { Name = "Opening", IgnoreGuiInset = true, DisplayOrder = 50, ResetOnSpawn = false, Enabled = false }, playerGui)
	bg = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1) }, gui)
	bgGradient = Ui.gradient(bg, Color3.fromRGB(120, 80, 220), Color3.fromRGB(255, 130, 190), 60)

	-- slow turning light rays
	rays = Ui.new("Frame", { Size = UDim2.fromScale(2.4, 2.4), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1 }, bg)
	Ui.new("UIAspectRatioConstraint", { AspectRatio = 1, AspectType = Enum.AspectType.ScaleWithParentSize, DominantAxis = Enum.DominantAxis.Width }, rays)
	for i = 1, 9 do
		local bar = Ui.new("Frame", {
			Size = UDim2.fromScale(0.07, 1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.82, Rotation = i * 20,
		}, rays)
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) })
		g.Parent = bar
		rayBars[i] = bar
	end

	glow = Ui.new("Frame", { Size = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.75 }, bg)
	Ui.new("UIAspectRatioConstraint", { AspectRatio = 1 }, glow)
	Ui.corner(glow, 0.5)

	viewport = Ui.new("ViewportFrame", {
		Size = UDim2.fromScale(0.62, 0.92), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(215, 210, 225), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(0.5, -1, -0.8),
	}, bg)
	Ui.new("UIAspectRatioConstraint", { AspectRatio = 1 }, viewport)
	camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 3.4, 15), CENTRE)
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	tapLabel = Ui.new("TextLabel", { Size = UDim2.fromScale(0.5, 0.12), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.88), Text = "TAP!", TextColor3 = Color3.new(1, 1, 1) }, bg)
	Ui.textStroke(tapLabel, Ui.Ink, 4)
	hint = Ui.new("TextLabel", { Size = UDim2.fromScale(0.4, 0.07), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.3, 0.97), Text = "Hold to squish!", TextColor3 = Color3.new(1, 1, 1), Visible = false }, bg)
	Ui.textStroke(hint, Ui.Ink, 3)

	confettiLayer = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)
	tapButton = Ui.new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, gui)
	flash = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Active = false }, gui)
	card = Ui.new("Frame", { BackgroundColor3 = Ui.Cream, Visible = false, AnchorPoint = Vector2.new(0.5, 0.5) }, gui)
	Ui.corner(card, 0.08)
	Ui.stroke(card, Ui.Ink, 4)
end

---------------------------------------------------------------- the capsule model

local function capsuleModel(colour)
	local parts = {}
	local function add(shape, size, cf, c, material, transparency, group)
		local p = Instance.new("Part")
		p.Anchored = true
		p.Shape = shape
		p.Size = size
		p.Color = c
		p.Material = material or Enum.Material.SmoothPlastic
		p.Transparency = transparency or 0
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = viewport
		local rec = { part = p, cf = cf, group = group }
		table.insert(parts, rec)
		return rec
	end
	local r = CAPSULE / 2
	local up = CFrame.Angles(0, 0, math.pi / 2)
	-- coloured bottom half: a stack of discs
	local slices = 18
	for i = 1, slices do
		local y0, y1 = -r * (i - 1) / slices, -r * i / slices
		local mid = (y0 + y1) / 2
		local d = 2 * math.sqrt(r * r - mid * mid)
		add(Enum.PartType.Cylinder, Vector3.new(r / slices + 0.02, d, d), CFrame.new(0, mid, 0) * up, colour, nil, 0, "bottom")
	end
	-- clear top half and the seam
	add(Enum.PartType.Ball, Vector3.new(CAPSULE * 0.985, CAPSULE * 0.985, CAPSULE * 0.985), CFrame.new(0, 0.02, 0), Color3.fromRGB(235, 246, 255), Enum.Material.SmoothPlastic, 0.62, "top")
	add(Enum.PartType.Ball, Vector3.new(0.7, 0.7, 0.7), CFrame.new(-0.9, 1.4, 1.35), Color3.new(1, 1, 1), Enum.Material.Neon, 0.25, "top")
	local seam = add(Enum.PartType.Cylinder, Vector3.new(0.3, CAPSULE * 1.03, CAPSULE * 1.03), CFrame.new(0, 0, 0) * up, Color3.new(1, 1, 1), Enum.Material.Neon, 0, "bottom")
	return parts, seam
end

local function placeCapsule(parts, cf, topLift, bottomDrop, fade)
	for _, rec in parts do
		local off = rec.group == "top" and CFrame.new(0, topLift, 0) or CFrame.new(0, -bottomDrop, 0)
		rec.part.CFrame = off * cf * rec.cf
		if fade then
			rec.part.Transparency = math.max(rec.part.Transparency, fade)
		end
	end
end

---------------------------------------------------------------- confetti

local bits = {}
local function burst(count, origin, power)
	local size = gui.AbsoluteSize
	for _ = 1, count do
		local s = math.random(8, 18) * math.max(0.7, size.Y / 700)
		local f = Ui.new("Frame", { Size = UDim2.fromOffset(s, s * (math.random() < 0.5 and 0.5 or 1)), BackgroundColor3 = CONFETTI[math.random(1, #CONFETTI)], Rotation = math.random(0, 360) }, confettiLayer)
		if math.random() < 0.4 then
			Ui.corner(f, 0.5)
		end
		local a = math.random() * math.pi * 2
		local v = (0.35 + math.random() * 0.75) * power * size.Y
		table.insert(bits, { f = f, x = origin.X, y = origin.Y, vx = math.cos(a) * v, vy = math.sin(a) * v - 0.55 * power * size.Y, spin = math.random(-500, 500), life = 2.6 + math.random() })
	end
end

local function stepConfetti(dt)
	local size = gui.AbsoluteSize
	for i = #bits, 1, -1 do
		local b = bits[i]
		b.life -= dt
		b.vy += size.Y * 1.5 * dt
		b.vx *= (1 - 1.2 * dt)
		b.x += b.vx * dt
		b.y += b.vy * dt
		if b.life <= 0 or b.y > size.Y + 40 then
			b.f:Destroy()
			table.remove(bits, i)
		else
			b.f.Position = UDim2.fromOffset(b.x, b.y)
			b.f.Rotation += b.spin * dt
		end
	end
end

---------------------------------------------------------------- the card

local function line(parent, text, order, height, colour)
	return Ui.new("TextLabel", { Text = text, LayoutOrder = order, Size = UDim2.fromScale(1, height), TextColor3 = colour or Ui.Ink }, parent)
end

-- info: the server's result. Returns the two buttons.
local function fillCard(info, opts)
	card:ClearAllChildren()
	Ui.corner(card, 0.08)
	Ui.stroke(card, Ui.Ink, 4)
	Ui.pad(card, 0.05)
	local rar = Config.Rarities[info.rarity]
	local sq = Squishies.ById[info.id]
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0.012, 0)
	list.Parent = card

	local stamp = line(card, info.isNew and "NEW!" or ("You have " .. tostring(info.count)), 1, 0.1, info.isNew and Ui.Pink or Ui.Ink)
	if info.isNew then
		stamp.Rotation = -6
		Ui.textStroke(stamp, Color3.new(1, 1, 1), 3)
	end
	-- the colour is part of its name: "Pink Bunny", "Gold Whale"
	local coloured = (info.look or 1) > 1 and info.lookName ~= nil
	-- Gold, Rainbow and Glow are levels of their own: they take the place of the normal rarity on the card
	local special = Config.Specials[rar.special or ""]
	local name = line(card, coloured and (info.lookName .. " " .. info.id) or info.id, 2, 0.14, sq.prize and Ui.Gold or special and special.color or rar.color)
	Ui.textStroke(name, Ui.Ink, 4)
	Ui.stars(card, info.rarity, { LayoutOrder = 3, Size = UDim2.fromScale(0.8, 0.1) }, special)
	-- a prize no capsule holds (the Chicken Dinner) is not "Common" and is a set of one: its chip says Grand Prize
	-- in gold and the "left in set" count is left off (Mac, 2026-12-27: "Any fix for the chicken dinner")
	local chip = line(card, sq.prize and "Grand Prize" or ((special and special.name or rar.name) .. "  ·  " .. sq.set), 3, 0.09, Color3.new(1, 1, 1))
	chip.BackgroundTransparency = 0
	chip.BackgroundColor3 = sq.prize and Color3.fromRGB(235, 165, 30) or special and special.color or rar.color
	chip.Size = UDim2.fromScale(0.9, 0.075)
	chip.LayoutOrder = 4
	Ui.corner(chip, 0.5)
	Ui.stroke(chip, Ui.Ink, 3)
	Ui.pad(chip, 0.12)
	line(card, "Dex: " .. tostring(info.state.dex) .. " of " .. tostring(info.state.total) .. (sq.prize and "" or ("   ·   " .. tostring(info.setLeft) .. " left in " .. sq.set)), 5, 0.055)
	line(card, "Earns " .. tostring(rar.earn) .. (rar.earn == 1 and " Coin every " or " Coins every ") .. tostring(Config.PayoutSeconds) .. " seconds on your shelf", 6, 0.055)
	-- the server's number counts both rolls: this squishy at these stars, in this colour
	if info.note then -- a prize that no capsule holds has no odds; say where it came from
		line(card, info.note, 7, 0.055)
	else
		line(card, "Odds 1:" .. string.reverse((string.gsub(string.reverse(tostring(info.oneIn)), "(%d%d%d)", "%1,"):gsub(",$", ""))), 7, 0.055)
	end
	if info.newLook then
		line(card, "🎨 New colour!", 7, 0.06, Ui.Pink)
	end
	if info.state.free > 0 then
		line(card, tostring(info.state.free) .. " more FREE " .. (info.state.free == 1 and "capsule!" or "capsules!"), 8, 0.07, Ui.Pink)
	end

	local row = Ui.new("Frame", { LayoutOrder = 9, Size = UDim2.fromScale(1, 0.16), BackgroundTransparency = 1 }, card)
	local again
	if opts.againText then
		again = Ui.button(opts.againText, Ui.Pink, row, { Size = UDim2.fromScale(0.6, 1) })
	end
	local done = Ui.button(opts.doneText or "Done", Ui.Green, row, { Size = UDim2.fromScale(again and 0.36 or 1, 1), Position = UDim2.fromScale(again and 0.64 or 0, 0) })
	-- keep the two buttons' lettering the same size
	local limit = math.max(12, math.floor(gui.AbsoluteSize.Y * 0.04))
	Ui.new("UITextSizeConstraint", { MaxTextSize = limit }, done)
	if again then
		Ui.new("UITextSizeConstraint", { MaxTextSize = limit }, again)
	end
	return again, done
end

---------------------------------------------------------------- the show

-- Plays the whole opening for one result and waits for the player to pick a button.
-- opts.againText: label for "open another" (nil hides it). opts.doneText: label for the other button.
-- Returns "again" or "done".
local function run(playerGui, info, opts)
	busy = true
	if not gui then
		build(playerGui)
	end
	opts = opts or {}
	local rar = Config.Rarities[info.rarity]
	local sq = Squishies.ById[info.id]
	local landscape = gui.AbsoluteSize.X >= gui.AbsoluteSize.Y

	-- reset the stage
	bgGradient.Color = ColorSequence.new(Color3.fromRGB(120, 80, 220), Color3.fromRGB(255, 130, 190))
	viewport.Position = UDim2.fromScale(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.BackgroundColor3 = Color3.new(1, 1, 1)
	glow.BackgroundTransparency = 0.8
	glow.Size = UDim2.fromScale(0.5, 0.5)
	card.Visible = false
	hint.Visible = false
	tapLabel.Visible = true
	tapLabel.Text = "TAP!"
	tapButton.Visible = true
	flash.BackgroundTransparency = 1
	for _, bar in rayBars do
		bar.BackgroundColor3 = Color3.new(1, 1, 1)
		bar.BackgroundTransparency = 0.82
	end
	gui.Enabled = true
	Audio.play("whoosh")

	-- the shell colour shows the set; rarity shows only in the glow from the seam
	local parts, seam = capsuleModel(Config.SetColours[Squishies.ById[info.id].set] or SHELL[1])
	local squishy = Builder.build(info.id, info.rarity, { plain = true, look = info.look })
	Builder.place(squishy, CFrame.new(0, -100, 0), 1)
	squishy.model.Parent = viewport

	local phase, phaseTime = "drop", 0
	local taps, wobble, wobbleTime = 0, 0, 0
	local total, spin, raySpeed = 0, 0, 12
	local squashY, squashV, pressed = 1, 0, false
	local appear = 0
	local choice

	local function pop()
		phase, phaseTime = "pop", 0
		-- a Common's confetti can be skipped with one more tap, so the whole screen stays tappable for it;
		-- anything rarer keeps its full moment (Mac, 2026-12-25)
		tapButton.Visible = info.rarity == 1
		tapLabel.Visible = false
		flash.BackgroundTransparency = 0
		Ui.tween(flash, 0.5, { BackgroundTransparency = 1 })
		Audio.play("pop")
		Audio.play("horn", 1)
		Audio.play("bell")
		Audio.squeak(sq)
		-- the stage takes the colour of the level on the card: Gold, Rainbow or Glow, else the rarity
		local tone = rar.color
		bgGradient.Color = ColorSequence.new(tone:Lerp(Color3.new(0, 0, 0), 0.25), tone:Lerp(Color3.new(1, 1, 1), 0.45))
		glow.BackgroundColor3 = tone:Lerp(Color3.new(1, 1, 1), 0.5)
		Ui.tween(glow, 0.4, { Size = UDim2.fromScale(0.95, 0.95), BackgroundTransparency = 0.55 })
		local size = gui.AbsoluteSize
		local origin = Vector2.new(size.X / 2, size.Y / 2)
		burst(60 + info.rarity * 25, origin, 1 + info.rarity * 0.12)
		if info.rarity >= 3 then
			-- prize bell, crowd and coloured spotlights for Rare or better
			raySpeed = 40
			Audio.play("cheer")
			Audio.play("fanfare")
			for i, bar in rayBars do
				bar.BackgroundColor3 = i % 2 == 0 and rar.color or Color3.new(1, 1, 1)
				bar.BackgroundTransparency = 0.6
			end
			task.delay(0.35, function()
				Audio.play("horn2", 1.1)
			end)
		end
		if info.rarity >= 5 then
			Audio.play("fireworks")
			for i = 1, 6 do
				task.delay(0.35 * i, function()
					if gui.Enabled then
						burst(50, Vector2.new(size.X * math.random(15, 85) / 100, size.Y * math.random(15, 55) / 100), 0.8)
						Audio.play("pop", 0.7 + math.random() * 0.5, 0.4)
					end
				end)
			end
		end
	end

	local tapConn = tapButton.MouseButton1Down:Connect(function()
		if phase == "pop" and info.rarity == 1 and phaseTime > 0.08 then
			-- skip: sweep the confetti away and go straight to the card
			for _, b in bits do
				b.f:Destroy()
			end
			table.clear(bits)
			appear = 1
			phaseTime = 1
			return
		end
		if phase ~= "shake" then
			return
		end
		taps += 1
		wobble = 0.25 + taps * 0.12
		wobbleTime = 0
		Audio.play("rattle", 0.9 + taps * 0.25)
		-- light in the rarity's colour leaks from the seam
		local k = taps / TAPS
		seam.part.Color = Color3.new(1, 1, 1):Lerp(rar.color, k)
		glow.BackgroundColor3 = Color3.new(1, 1, 1):Lerp(rar.color, k)
		Ui.tween(glow, 0.2, { Size = UDim2.fromScale(0.5 + k * 0.25, 0.5 + k * 0.25), BackgroundTransparency = 0.8 - k * 0.3 })
		if taps >= TAPS then
			if info.rarity >= 5 then
				phase, phaseTime = "drumroll", 0
				tapLabel.Text = "WOW..."
				Audio.play("drumroll")
			else
				pop()
			end
		end
	end)

	-- press and hold the squishy to squash it
	-- Drag across the squishy to spin it and see every side (Mac, 2026-12-25: "I should be able to spin the
	-- squishy"). A press that stays put is still the squish; once the finger slides it becomes a spin.
	local turn, dragging, lastX, slid = 0, false, 0, 0
	viewport:SetAttribute("Spin", 0)
	local dragConn = viewport.InputChanged:Connect(function(input)
		if not dragging or (input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseMovement) then
			return
		end
		local dx = input.Position.X - lastX
		lastX = input.Position.X
		slid += math.abs(dx)
		turn += dx * 0.012
		viewport:SetAttribute("Spin", turn)
		if slid > 12 then
			pressed = false -- it is a spin now, so let the squish go
		end
	end)
	local pressConn = viewport.InputBegan:Connect(function(input)
		if phase == "reveal" and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging, lastX, slid = true, input.Position and input.Position.X or 0, 0
			pressed = true
			Audio.squeak(sq, 0.85, info.rarity)
			Ui.burst(viewport, info.rarity)
			if sq.fire then
				Ui.flames(viewport)
				Audio.play("fire")
			elseif info.rarity >= 5 then
				Audio.play("zap")
			end
		end
	end)
	local releaseConn = viewport.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
		end
		if pressed and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			pressed = false
			Audio.squeak(sq, 1.2)
		end
	end)

	local stepConn = RunService.RenderStepped:Connect(function(dt)
		dt = math.min(dt, 0.05)
		total += dt
		phaseTime += dt
		spin += raySpeed * dt
		for i, bar in rayBars do
			bar.Rotation = i * 20 + spin
		end
		stepConfetti(dt)

		if phase == "drop" then
			-- falls in and bounces to a stop
			local t = math.min(phaseTime / 0.55, 1)
			local y = (1 - t) * (1 - t) * 9 + math.abs(math.sin(t * math.pi * 2)) * (1 - t) * 1.2
			placeCapsule(parts, CFrame.new(CENTRE + Vector3.new(0, y, 0)), 0, 0)
			if t >= 1 then
				phase, phaseTime = "shake", 0
				Audio.play("thunk")
			end
		elseif phase == "shake" or phase == "drumroll" then
			wobbleTime += dt
			local amp = wobble * math.exp(-wobbleTime * 4)
			local tilt = math.sin(wobbleTime * 28) * amp
			local idle = math.sin(total * 3) * 0.04
			if phase == "drumroll" then
				tilt = math.sin(total * 60) * 0.12
				glow.BackgroundColor3 = Color3.fromHSV((total * 0.8) % 1, 0.5, 1)
				if phaseTime > 1.7 then
					Audio.stop("drumroll")
					pop()
				end
			elseif phaseTime > 8 and taps == 0 then
				-- nobody tapped: nudge it so the screen is never stuck
				taps = TAPS
				pop()
			end
			if phase ~= "pop" then
				placeCapsule(parts, CFrame.new(CENTRE + Vector3.new(0, math.abs(tilt) * 0.6, 0)) * CFrame.Angles(0, 0, tilt + idle), 0, 0)
				local s = 1 + math.sin(total * 6) * 0.06
				tapLabel.Size = UDim2.fromScale(0.5 * s, 0.12 * s)
			end
		end
		if phase == "pop" or phase == "reveal" then
			-- the halves fly apart and fade, the squishy bounces out
			local t = phase == "pop" and phaseTime or 99
			if t < 1 then
				placeCapsule(parts, CFrame.new(CENTRE), t * 14, t * 14, math.min(1, t * 1.6))
			elseif parts[1].part.Parent then
				for _, rec in parts do
					rec.part:Destroy()
				end
			end
			appear = math.min(1, appear + dt / 0.5)
			-- overshoot then settle
			local k = 1 + 2.2 * (appear - 1) ^ 3 + 1.2 * (appear - 1) ^ 2
			-- squish spring
			local target = pressed and 0.5 or 1
			squashV += (target - squashY) * 260 * dt
			squashV *= math.max(0, 1 - 9 * dt)
			squashY = math.clamp(squashY + squashV * dt, 0.35, 1.5)
			local wide = 1 / math.sqrt(squashY)
			local yaw = (phase == "reveal" and math.sin(phaseTime * 0.8) * 0.55 or 0) + turn
			local hop = math.abs(math.sin(math.min(appear, 1) * math.pi)) * 0.8
			local feet = CENTRE.Y - squishy.height * squishy.baseScale * 0.5 + hop
			Builder.place(squishy, CFrame.new(0, feet, 0) * CFrame.Angles(0, yaw, 0), math.max(0.05, k), Vector3.new(wide, squashY, wide))
			Builder.animate(squishy, total)
			if info.rarity >= 5 then
				bgGradient.Color = ColorSequence.new(Color3.fromHSV((total * 0.15) % 1, 0.6, 0.9), Color3.fromHSV((total * 0.15 + 0.3) % 1, 0.5, 1))
			end
			if phase == "pop" and phaseTime > 0.9 then
				phase, phaseTime = "reveal", 0
				tapButton.Visible = false
				-- slide the squishy aside and bring in the card
				local spot = landscape and UDim2.fromScale(0.27, 0.5) or UDim2.fromScale(0.5, 0.27)
				Ui.tween(viewport, 0.35, { Position = spot })
				Ui.tween(glow, 0.35, { Position = spot })
				hint.Position = landscape and UDim2.fromScale(0.27, 0.97) or UDim2.fromScale(0.5, 0.52)
				hint.Visible = true
				local again, done = fillCard(info, opts)
				card.Position = landscape and UDim2.fromScale(0.74, 0.5) or UDim2.fromScale(0.5, 0.77)
				card.Visible = true
				Ui.popIn(card, landscape and UDim2.fromScale(0.46, 0.86) or UDim2.fromScale(0.92, 0.42), 0.35)
				if info.isNew then
					task.delay(0.3, function()
						Audio.play("stamp")
						Audio.play("chime")
					end)
				end
				if again then
					again.MouseButton1Click:Connect(function()
						choice = choice or "again"
					end)
				end
				done.MouseButton1Click:Connect(function()
					choice = choice or "done"
				end)
			end
		end
	end)

	while not choice do
		task.wait()
	end
	Audio.play("click")
	stepConn:Disconnect()
	tapConn:Disconnect()
	pressConn:Disconnect()
	releaseConn:Disconnect()
	dragConn:Disconnect()
	for _, b in bits do
		b.f:Destroy()
	end
	table.clear(bits)
	for _, rec in parts do
		rec.part:Destroy()
	end
	Builder.destroy(squishy)
	-- "Open another" keeps the stage up so the next capsule comes straight on (Mac, 2026-12-25: "have the screen
	-- go to the next capsule right away"). The caller closes it with Opening.close when the run of capsules ends.
	card.Visible = false
	gui.Enabled = choice == "again"
	busy = false
	return choice
end

function Opening.close()
	if gui and not busy then
		gui.Enabled = false
	end
end

function Opening.isOpen()
	return busy
end

-- The screen covers everything, so it must never be left up with no way out: if anything goes wrong while it
-- plays (Mac was once stuck on "TAP!" with no capsule), it closes itself and the game carries on.
function Opening.play(playerGui, info, opts)
	if busy then
		return "done"
	end
	if type(info) ~= "table" or not Squishies.ById[info.id] or not Config.Rarities[info.rarity] then
		warn("Opening.play: not a squishy", info and info.id, info and info.rarity)
		return "done"
	end
	local ok, choice = pcall(run, playerGui, info, opts)
	if not ok then
		warn("Opening.play failed:", choice)
		if gui then
			gui.Enabled = false
		end
		busy = false
		return "done"
	end
	return choice
end

return Opening
