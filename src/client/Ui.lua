-- Small helpers for building the interface from code.
local TweenService = game:GetService("TweenService")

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

-- pops a thing up from small, with a bounce
function Ui.popIn(o, size, seconds)
	o.Size = UDim2.fromScale(0, 0)
	return Ui.tween(o, seconds or 0.35, { Size = size }, Enum.EasingStyle.Back)
end

return Ui
