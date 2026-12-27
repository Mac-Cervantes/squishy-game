-- Small helpers for building the interface from code.
local TweenService = game:GetService("TweenService")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))

local Ui = {}

Ui.Font = Enum.Font.FredokaOne
Ui.Ink = Color3.fromRGB(58, 42, 84)
Ui.Cream = Color3.fromRGB(255, 248, 236)
Ui.Pink = Color3.fromRGB(255, 110, 150)
Ui.Gold = Color3.fromRGB(255, 200, 70)
Ui.Green = Color3.fromRGB(80, 205, 120)

function Ui.new(class, props, parent)
	local o = Instance.new(class)
	if o:IsA("GuiObject") then
		o.BorderSizePixel = 0
	end
	if class == "TextLabel" or class == "TextButton" then
		o.Font = Ui.Font
		o.TextColor3 = Ui.Ink
		o.TextScaled = true
		o.BackgroundTransparency = class == "TextLabel" and 1 or 0
	end
	if class == "TextButton" or class == "ImageButton" then
		o.AutoButtonColor = true
	end
	for k, v in props or {} do
		o[k] = v
	end
	o.Parent = parent
	return o
end

function Ui.corner(o, scale)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale or 0.3, 0)
	c.Parent = o
	return c
end

function Ui.stroke(o, colour, thickness)
	local s = Instance.new("UIStroke")
	s.Color = colour or Ui.Ink
	s.Thickness = thickness or 3
	s.ApplyStrokeMode = (o:IsA("TextLabel") or o:IsA("TextButton")) and Enum.ApplyStrokeMode.Border or Enum.ApplyStrokeMode.Contextual
	s.Parent = o
	return s
end

-- an outline around the letters themselves
function Ui.textStroke(o, colour, thickness)
	local s = Instance.new("UIStroke")
	s.Color = colour or Ui.Ink
	s.Thickness = thickness or 3
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = o
	return s
end

function Ui.gradient(o, a, b, rotation)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(a, b)
	g.Rotation = rotation or 90
	g.Parent = o
	return g
end

function Ui.pad(o, scale)
	local p = Instance.new("UIPadding")
	local u = UDim.new(scale, 0)
	p.PaddingLeft, p.PaddingRight, p.PaddingTop, p.PaddingBottom = u, u, u, u
	p.Parent = o
	return p
end

function Ui.tween(o, seconds, goal, style, direction)
	local t = TweenService:Create(o, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

-- a chunky rounded button with a label
function Ui.button(text, colour, parent, props)
	local b = Ui.new("TextButton", { Text = text, BackgroundColor3 = colour, TextColor3 = Color3.new(1, 1, 1) }, parent)
	for k, v in props or {} do
		b[k] = v
	end
	Ui.corner(b, 0.35)
	Ui.stroke(b, Ui.Ink, 3)
	Ui.pad(b, 0.14)
	return b
end

-- The star banner: where a squishy stands on the ladder, with no reading (Mac: "kids can't read"). All five
-- are always drawn; the lit ones spread out from the middle: 1 star is the middle one alone. Common, Uncommon
-- and Rare light 1, 2 and 3 in plain gold; Gold lights 4 in shiny gold; Rainbow lights all 5, one of each
-- colour; Glow, the top of the ladder, shows one big shining star in their place.
local STAR_ORDER = { 3, 2, 4, 1, 5 }
-- rarity = the level (0 = none lit). special = a Config.Specials row to draw whatever the level (optional).
function Ui.stars(parent, rarity, props, special)
	local row = Ui.new("Frame", { BackgroundTransparency = 1, Name = "Stars" }, parent)
	for k, v in props or {} do
		row[k] = v
	end
	local rar = Config.Rarities[rarity]
	if special then
		for level, r in Config.Rarities do
			if r.special == special.name then
				rarity, rar = level, r
			end
		end
	elseif rar and rar.special then
		special = Config.Specials[rar.special]
	end
	if special then
		row:SetAttribute("Special", special.name)
	end
	local count = rar and rar.lit or math.clamp(rarity, 0, 5)
	row:SetAttribute("Lit", count)
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = row
	if special and special.name == "Glow" then
		for pos = 1, 3 do
			local star = Ui.new("TextLabel", { LayoutOrder = pos, Size = UDim2.fromScale(pos == 2 and 0.3 or 0.14, pos == 2 and 1.35 or 0.6), Text = "★", TextColor3 = Color3.new(1, 1, 1) }, row)
			-- a plain star in white with a deep blue rim: the four-point glyph did not draw in Roblox, and pale cyan
			-- on a cyan bar could not be seen (Mac, 2026-12-27: "I can't see the glows tier symbols")
			Ui.textStroke(star, Color3.fromRGB(12, 100, 150), pos == 2 and 3 or 2)
		end
		return row
	end
	local lit = {}
	for i = 1, count do
		lit[STAR_ORDER[i]] = true
	end
	for pos = 1, 5 do
		local star = Ui.new("TextLabel", {
			LayoutOrder = pos, Size = UDim2.fromScale(0.19, 1), Text = "★",
			TextColor3 = lit[pos] and (special and special.stars[(pos - 1) % #special.stars + 1] or Ui.Gold) or Color3.fromRGB(120, 110, 140), TextTransparency = lit[pos] and 0 or 0.6,
		}, row)
		if lit[pos] then
			Ui.textStroke(star, special and special.name == "Gold" and Color3.fromRGB(150, 90, 10) or Ui.Ink, 2)
		end
	end
	return row
end

-- What flies out when you squish a squishy: different for every rarity.
Ui.Burst = {
	{ count = 4, bits = { "💨" } },
	{ count = 6, bits = { "🍃" } },
	{ count = 8, bits = { "✨" } },
	{ count = 10, bits = { "💛", "⭐" } },
	{ count = 14, bits = { "⚡", "🌈", "⚡" } },
	{ count = 14, bits = { "✨", "💎", "⭐" } },
}
-- Flames out of the mouth of a squishy drawn in the middle of `layer` and looking at you (the reveal card,
-- where real particles cannot be drawn): they fan out downward and grow.
function Ui.flames(layer)
	for i = 1, 9 do
		local a = math.pi / 2 + (i - 5) * 0.16 + (math.random() - 0.5) * 0.1
		local reach = 0.26 + math.random() * 0.14
		local bit = Ui.new("TextLabel", {
			Name = "Flame", Text = "🔥", Size = UDim2.fromScale(0.07, 0.07), SizeConstraint = Enum.SizeConstraint.RelativeYY,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Rotation = 180 + (i - 5) * 9, ZIndex = 5,
		}, layer)
		Ui.tween(bit, 0.5 + math.random() * 0.15, { Position = UDim2.fromScale(0.5 + math.cos(a) * reach, 0.52 + math.sin(a) * reach), Size = UDim2.fromScale(0.2, 0.2), TextTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		task.delay(0.7, function()
			bit:Destroy()
		end)
	end
end

-- layer: any GuiObject or BillboardGui; the bits fly out from its middle and fade.
function Ui.burst(layer, rarity, size)
	local kind = Ui.Burst[math.clamp(rarity, 1, #Ui.Burst)]
	size = size or 0.16
	for i = 1, kind.count do
		local a = (i + math.random()) / kind.count * math.pi * 2
		local reach = 0.3 + math.random() * 0.16
		local bit = Ui.new("TextLabel", {
			Name = "Bit", Text = kind.bits[(i - 1) % #kind.bits + 1], Size = UDim2.fromScale(size, size), SizeConstraint = Enum.SizeConstraint.RelativeYY,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = math.random(-30, 30), ZIndex = 5,
		}, layer)
		Ui.tween(bit, 0.55, { Position = UDim2.fromScale(0.5 + math.cos(a) * reach, 0.5 + math.sin(a) * reach), TextTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		task.delay(0.6, function()
			bit:Destroy()
		end)
	end
end

-- pops a thing up from small, with a bounce
function Ui.popIn(o, size, seconds)
	o.Size = UDim2.fromScale(0, 0)
	return Ui.tween(o, seconds or 0.35, { Size = size }, Enum.EasingStyle.Back)
end

return Ui
