-- The two pop-up windows: the Squishy-dex and the capsule Odds list.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Squishies = require(Shared.Squishies)
local Builder = require(Shared.SquishyBuilder)
local Audio = require(script.Parent.Audio)
local Ui = require(script.Parent.Ui)

local Panels = {}

local gui, shade, window, title, body
local current
local built = {}

local function ensure(playerGui)
	if gui then
		return
	end
	gui = Ui.new("ScreenGui", { Name = "Panels", IgnoreGuiInset = true, DisplayOrder = 20, ResetOnSpawn = false, Enabled = false }, playerGui)
	shade = Ui.new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, Text = "", AutoButtonColor = false }, gui)
	window = Ui.new("Frame", { Size = UDim2.fromScale(0.86, 0.78), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), BackgroundColor3 = Ui.Cream }, gui)
	Ui.corner(window, 0.06)
	Ui.stroke(window, Ui.Ink, 4)
	title = Ui.new("TextLabel", { Size = UDim2.fromScale(0.7, 0.12), Position = UDim2.fromScale(0.04, 0.025), TextXAlignment = Enum.TextXAlignment.Left, Text = "" }, window)
	local close = Ui.button("X", Ui.Pink, window, { Size = UDim2.fromScale(0.1, 0.12), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.975, 0.025) })
	Ui.new("UIAspectRatioConstraint", { AspectRatio = 1 }, close)
	body = Ui.new("ScrollingFrame", {
		Size = UDim2.fromScale(0.94, 0.8), Position = UDim2.fromScale(0.03, 0.17), BackgroundTransparency = 1,
		ScrollBarThickness = 8, CanvasSize = UDim2.fromScale(0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
	}, window)
	close.MouseButton1Click:Connect(Panels.close)
	shade.MouseButton1Click:Connect(Panels.close)
end

local function clear()
	for _, obj in built do
		Builder.destroy(obj)
	end
	table.clear(built)
	body:ClearAllChildren()
	body.CanvasPosition = Vector2.new(0, 0)
end

function Panels.close()
	if gui and gui.Enabled then
		Audio.play("click")
		clear()
		gui.Enabled = false
		current = nil
	end
end

function Panels.isOpen()
	return current ~= nil
end

local function open(playerGui, name, heading)
	ensure(playerGui)
	clear()
	current = name
	title.Text = heading
	gui.Enabled = true
	Audio.play("whoosh")
	Ui.popIn(window, UDim2.fromScale(0.86, 0.78), 0.25) -- sits low enough to clear Roblox's own top-left buttons
end

-- inv[id][rarity] = how many. Squishies you have not found yet show as dark shadows.
-- onLook(id, look) is called when a colour dot is tapped.
function Panels.showDex(playerGui, state, onPick, onLook)
	local inv = state.inv or {}
	open(playerGui, "dex", "Squishy-dex   " .. tostring(state.dex) .. " of " .. tostring(state.total))
	local columns = gui.AbsoluteSize.X >= gui.AbsoluteSize.Y and 6 or 3
	local width = math.max(60, math.floor((gui.AbsoluteSize.X * 0.86 * 0.94 - 8) / columns) - 10)
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(width, math.floor(width * 1.25))
	grid.CellPadding = UDim2.fromOffset(10, 10)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Center -- the cards sat left of centre before
	grid.Parent = body
	-- room for the card outlines, which the scrolling area cut off along the top row
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.Parent = body
	for i, sq in Squishies.List do
		local row = inv[sq.id] or {}
		local best = 0
		for r = 1, #Config.Rarities do
			if (row[r] or 0) > 0 then
				best = r
			end
		end
		local cell = Ui.new("Frame", { LayoutOrder = i, BackgroundColor3 = best > 0 and Color3.fromRGB(255, 232, 240) or Color3.fromRGB(78, 62, 110) }, body)
		Ui.corner(cell, 0.12)
		Ui.stroke(cell, Ui.Ink, 3)
		local view = Ui.new("ViewportFrame", {
			Size = UDim2.fromScale(1, 0.66), BackgroundTransparency = 1,
			Ambient = Color3.fromRGB(215, 210, 225), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(0.5, -1, -0.8),
		}, cell)
		local cam = Instance.new("Camera")
		cam.FieldOfView = 30
		cam.CFrame = CFrame.lookAt(Vector3.new(1.5, 3.6, 13.5), Vector3.new(0, 2, 0))
		cam.Parent = view
		view.CurrentCamera = cam
		local shown = state.look and state.look[sq.id] or 1
		local obj = Builder.build(sq.id, math.max(best, 1), { plain = true, shadow = best == 0, look = shown })
		Builder.place(obj, CFrame.new(0, 0, 0), 1 / obj.baseScale)
		obj.model.Parent = view
		table.insert(built, obj)
		Ui.new("TextLabel", { Size = UDim2.fromScale(0.92, 0.17), Position = UDim2.fromScale(0.04, 0.65), Text = best > 0 and sq.id or "???", TextColor3 = best > 0 and Ui.Ink or Color3.fromRGB(190, 180, 215) }, cell)
		if (sq.min or 1) > 1 then
			Ui.new("TextLabel", { Name = "ChaseMark", Size = UDim2.fromScale(0.26, 0.2), Position = UDim2.fromScale(0.02, 0.02), Text = "✨" }, cell)
		end
		-- tap one you own to make it your buddy; your buddy has a gold frame and a heart
		if best > 0 then
			if state.buddy == sq.id then
				Ui.stroke(cell, Ui.Gold, 6)
				Ui.new("TextLabel", { Name = "BuddyMark", Size = UDim2.fromScale(0.26, 0.2), Position = UDim2.fromScale(0.72, 0.02), Text = "💛" }, cell)
			end
			if onPick then
				local tap = Ui.new("TextButton", { Name = "Pick", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 3 }, cell)
				tap.MouseButton1Click:Connect(function()
					onPick(sq.id)
				end)
			end
		end
		-- colour dots down the right side: filled for the colours you have, ringed for the one on show
		local looks = Builder.looks(sq.id)
		if looks and best > 0 and not sq.oneColour then
			local have = state.colours and state.colours[sq.id] or {}
			for i, lookName in looks.names do
				local got = (have[i] or 0) > 0 or (i == 1 and (have[1] == nil))
				local dot = Ui.new("TextButton", {
					Name = "Look_" .. tostring(i), Size = UDim2.fromScale(0.11, 0.088), Position = UDim2.fromScale(0.87, 0.24 + (i - 1) * 0.1), ZIndex = 4,
					BackgroundColor3 = got and Builder.hex(looks.swatch[i]) or Color3.fromRGB(225, 220, 235),
					BackgroundTransparency = got and 0 or 0.4, Text = got and (i == looks.rainbow and "🌈" or i == looks.glow and "✨") or "", TextColor3 = Color3.new(1, 1, 1),
				}, cell)
				Ui.corner(dot, 0.5)
				Ui.stroke(dot, i == shown and Ui.Ink or Color3.fromRGB(170, 160, 190), i == shown and 3 or 1)
				if got and onLook and i ~= shown then
					dot.MouseButton1Click:Connect(function()
						onLook(sq.id, i)
					end)
				end
			end
		end
		-- five stars: how good your best one is. All dark until you find it.
		-- showing its Gold, Rainbow or Glow colour: that level's five stars instead
		Ui.stars(cell, best, { Size = UDim2.fromScale(0.9, 0.15), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.91) }, best > 0 and Config.Specials[Builder.special(sq.id, shown) or ""] or nil)
		-- extras toward the Squish Press: "3/5", for the star level closest to a press. Green at 5/5.
		local most = 0
		for r = 1, #Config.PressFee do
			most = math.max(most, math.min((row[r] or 0) - 1, Config.PressNeed))
		end
		if most > 0 then
			local pill = Ui.new("TextLabel", {
				Name = "Extras", Size = UDim2.fromScale(0.32, 0.12), Position = UDim2.fromScale(0.03, 0.24), ZIndex = 4, BackgroundTransparency = 0,
				BackgroundColor3 = most >= Config.PressNeed and Ui.Green or Ui.Ink, Text = tostring(most) .. "/" .. tostring(Config.PressNeed), TextColor3 = Color3.new(1, 1, 1),
			}, cell)
			Ui.corner(pill, 0.5)
		end
	end
end

-- The Squish Press: every squishy you have extras of, at each star level, with a counter up to five. A full
-- counter turns into a button with the Coin fee. Shown with pictures, stars and numbers, not words.
-- onPress(id, rarity) is called when a fee button is tapped.
-- robux[rarity] = the Robux price of that level's fee, where it can be paid with Robux.
function Panels.showPress(playerGui, state, onPress, robux)
	local inv = state.inv or {}
	local paid = state.pressPaid or {}
	robux = robux or {}
	open(playerGui, "press", "Squish Press")
	local need = Config.PressNeed
	local list = {}
	for _, sq in Squishies.List do
		local row = inv[sq.id]
		for r = 1, #Config.PressFee do
			local extras = row and (row[r] or 0) - 1 or 0
			if extras >= 1 then
				table.insert(list, { sq = sq, rarity = r, extras = extras })
			end
		end
	end
	table.sort(list, function(a, b)
		local ra, rb = a.extras >= need, b.extras >= need
		if ra ~= rb then
			return ra
		elseif math.min(a.extras, need) ~= math.min(b.extras, need) then
			return a.extras > b.extras
		elseif a.rarity ~= b.rarity then
			return a.rarity > b.rarity
		end
		return a.sq.index < b.sq.index
	end)
	if #list == 0 then
		local none = Ui.new("TextLabel", { Name = "None", Size = UDim2.fromScale(0.9, 0.3), Position = UDim2.fromScale(0.05, 0.2), Text = "No extras yet! Find " .. tostring(need + 1) .. " of the same squishy with the same stars.", TextColor3 = Ui.Ink }, body)
		none.TextWrapped = true
		return
	end
	local columns = gui.AbsoluteSize.X >= gui.AbsoluteSize.Y and 6 or 3
	local width = math.max(60, math.floor((gui.AbsoluteSize.X * 0.86 * 0.94 - 8) / columns) - 10)
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(width, math.floor(width * 1.35))
	grid.CellPadding = UDim2.fromOffset(10, 10)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	grid.Parent = body
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.Parent = body
	for i, item in list do
		local sq, r = item.sq, item.rarity
		local ready = item.extras >= need
		local fee = Config.PressFee[r]
		local cell = Ui.new("Frame", { Name = "Press_" .. sq.id .. "_" .. tostring(r), LayoutOrder = i, BackgroundColor3 = Color3.fromRGB(255, 232, 240) }, body)
		Ui.corner(cell, 0.12)
		Ui.stroke(cell, ready and Ui.Green or Ui.Ink, ready and 5 or 3)
		local view = Ui.new("ViewportFrame", {
			Size = UDim2.fromScale(1, 0.56), BackgroundTransparency = 1,
			Ambient = Color3.fromRGB(215, 210, 225), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(0.5, -1, -0.8),
		}, cell)
		local cam = Instance.new("Camera")
		cam.FieldOfView = 30
		cam.CFrame = CFrame.lookAt(Vector3.new(1.5, 3.6, 13.5), Vector3.new(0, 2, 0))
		cam.Parent = view
		view.CurrentCamera = cam
		local obj = Builder.build(sq.id, r, { plain = true, look = 1 })
		Builder.place(obj, CFrame.new(0, 0, 0), 1 / obj.baseScale)
		obj.model.Parent = view
		table.insert(built, obj)
		Ui.stars(cell, r, { Size = UDim2.fromScale(0.9, 0.13), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.63) })
		if ready then
			local can = (state.coins or 0) >= fee
			local text = (tostring(fee):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")) .. " Coins"
			local colour = can and Ui.Green or Color3.fromRGB(150, 160, 175)
			if (paid[r] or 0) > 0 then
				text, colour = "Press!", Ui.Green -- the fee is already paid for with Robux
			elseif not can and robux[r] then
				text, colour = text .. "\nor " .. tostring(robux[r]) .. " Robux", Ui.Pink -- only when short of Coins
			end
			local go = Ui.button(text, colour, cell, { Name = "Go", Size = UDim2.fromScale(0.9, 0.24), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.97), ZIndex = 3 })
			go.MouseButton1Click:Connect(function()
				onPress(sq.id, r)
			end)
		else
			-- a bar that fills as the extras come in
			local bar = Ui.new("Frame", { Name = "Bar", Size = UDim2.fromScale(0.9, 0.2), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.96), BackgroundColor3 = Color3.fromRGB(225, 215, 235) }, cell)
			Ui.corner(bar, 0.5)
			local fill = Ui.new("Frame", { Size = UDim2.fromScale(item.extras / need, 1), BackgroundColor3 = Ui.Gold }, bar)
			Ui.corner(fill, 0.5)
			Ui.new("TextLabel", { Name = "Count", Size = UDim2.fromScale(1, 1), ZIndex = 2, Text = tostring(item.extras) .. "/" .. tostring(need), TextColor3 = Ui.Ink }, bar)
		end
	end
end

-- Every outcome of a Basic capsule with its exact chance.
function Panels.showOdds(playerGui, state)
	open(playerGui, "odds", "Capsule odds")
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 8)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center -- rows sat left of centre before
	list.Parent = body
	local h = math.max(26, math.floor(gui.AbsoluteSize.Y * 0.07))
	local order = 0
	local function row(text, colour, tall)
		order += 1
		local l = Ui.new("TextLabel", { LayoutOrder = order, Size = UDim2.new(1, -24, 0, math.floor(h * (tall or 1))), Text = text, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = colour or Ui.Ink, TextWrapped = true }, body)
		return l
	end
	local names = {}
	for _, sq in Squishies.List do
		if not sq.prize then -- a prize squishy is never in a capsule
			table.insert(names, sq.id)
		end
	end
	local function oddsRows(chances)
		for _, o in Squishies.basicOdds(chances) do
			if o.chance > 0 then
				local l = row(string.format("%s   %s%%", o.name, tostring(o.chance)), Color3.new(1, 1, 1), 1.1)
				l.TextXAlignment = Enum.TextXAlignment.Left
				Ui.stars(l, o.rarity, { Size = UDim2.fromScale(0.3, 0.9), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5) })
				l.BackgroundTransparency = 0
				l.BackgroundColor3 = Config.Rarities[o.rarity].color
				Ui.corner(l, 0.3)
				Ui.stroke(l, Ui.Ink, 2)
				Ui.pad(l, 0.12)
				if #o.missing > 0 then
					row(string.format("Each of %d squishies: %.4f%%  (no %s)", o.count, o.each, table.concat(o.missing, ", ")), nil, 0.8)
				else
					row(string.format("Each of the %d squishies below: %.4f%%", o.count, o.each), nil, 0.8)
				end
			end
		end
	end
	if state and state.goldOn then
		row("Gold capsule, bought with Robux at the Gold machine. What can come out:")
		oddsRows(Config.GoldChances)
		row("A Gold capsule has no lucky streak and never gives a Common.", nil, 1.2)
	end
	row("Basic capsule: " .. tostring(Config.BasicPrice) .. " Coins (the first three you buy cost " .. table.concat(Config.BasicSteps, ", ") .. ")" .. (state and state.basicOn and (", or " .. tostring(Config.BasicRobux) .. " Robux when you are short of Coins. Same odds either way") or "") .. ". What can come out:", nil, state and state.basicOn and 1.8 or 1)
	oddsRows(nil)
	row("The squishies: " .. table.concat(names, ", ") .. ". Chase squishies ✨ never come in the lowest rarities.", nil, 4.2)
	row("The Chicken Dinner is never in a capsule. It is the Capsule Drop ride's grand prize.", nil, 1.6)
	-- colour is a second roll, separate from the stars
	local everyday = 100 - Config.GlowChance - Config.RainbowChance - Config.GoldChance
	row("Special levels. Every capsule but a dragon's can also come out as one of these, whatever its stars would have been:", nil, 2)
	for _, key in Config.SpecialOrder do
		local sp = Config.Specials[key]
		local l = row(string.format("%s   %s%%   (1 in %d)", sp.name, tostring(sp.chance), math.floor(100 / sp.chance + 0.5)), Color3.new(1, 1, 1), 1.1)
		l.Name = "Special_" .. key
		l.TextXAlignment = Enum.TextXAlignment.Left
		Ui.stars(l, 5, { Size = UDim2.fromScale(0.3, 0.9), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5) }, sp)
		l.BackgroundTransparency = 0
		l.BackgroundColor3 = sp.color:Lerp(Color3.new(0, 0, 0), 0.25)
		Ui.corner(l, 0.3)
		Ui.stroke(l, Ui.Ink, 2)
		Ui.pad(l, 0.12)
	end
	row(string.format("Colour: every squishy but the dragons also rolls a colour. Gold %s%%. Rainbow %s%%. Glow %s%%. Otherwise one of its everyday colours, equal chances: %s%% if it has one, %.4f%% each if it has three (Bunny, Octopus, Whale and six of the Christmas set).",
		tostring(Config.GoldChance), tostring(Config.RainbowChance), tostring(Config.GlowChance), tostring(everyday), everyday / 3), nil, 4.6)
	local pityName = Config.Rarities[Config.PityRarity].name
	row(string.format("Lucky streak: if %d capsules in a row have no %s or better, the next one is a %s (100%%).", Config.PityEvery - 1, pityName, pityName), nil, 2.4)
	if state and state.pityLeft then
		row("Your next sure " .. pityName .. ": within " .. tostring(state.pityLeft) .. (state.pityLeft == 1 and " capsule." or " capsules."), Ui.Pink)
	end
	row("A new player's first free capsule is always a Rare Bunny, Octopus or Whale.", nil, 2.2)
end

-- The Gift Shop: decorations for your tent. onBuy(item) is called when a price button is pressed.
-- opts.upgrades = true shows the owner's tent sign instead: colour buttons (opts.onColour(index)) and the upgrades.
function Panels.showShop(playerGui, state, onBuy, opts)
	local Decor = require(Shared.Decor)
	local upgrades = opts ~= nil and opts.upgrades == true
	open(playerGui, upgrades and "tent" or "shop", upgrades and "My Tent" or "Gift Shop")
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 8)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center -- rows sat left of centre before
	list.Parent = body
	local h = math.max(44, math.floor(gui.AbsoluteSize.Y * 0.15))
	local has = {}
	for _, id in state.decor or {} do
		has[id] = true
	end
	if upgrades then
		-- a row of paint pots: tap one to paint your tent (free). No words needed.
		local pots = Ui.new("Frame", { Name = "Colours", LayoutOrder = 0, Size = UDim2.new(1, -24, 0, math.floor(h * 0.8)), BackgroundTransparency = 1 }, body)
		local row = Instance.new("UIListLayout")
		row.FillDirection = Enum.FillDirection.Horizontal
		row.HorizontalAlignment = Enum.HorizontalAlignment.Center
		row.VerticalAlignment = Enum.VerticalAlignment.Center
		row.SortOrder = Enum.SortOrder.LayoutOrder
		row.Padding = UDim.new(0, 8)
		row.Parent = pots
		local px = math.min(math.floor(h * 0.62), math.floor((gui.AbsoluteSize.X * 0.86 * 0.9) / (#Config.TentColours + 1)) - 8)
		Ui.new("TextLabel", { LayoutOrder = 0, Size = UDim2.fromOffset(px, px), Text = "🎨", BackgroundTransparency = 1 }, pots)
		for i, colour in Config.TentColours do
			local pot = Ui.new("TextButton", { Name = "Colour_" .. tostring(i), LayoutOrder = i, Size = UDim2.fromOffset(px, px), BackgroundColor3 = colour, Text = (state.colour or 0) == i and "✓" or "", TextColor3 = Color3.new(1, 1, 1) }, pots)
			Ui.corner(pot, 0.5)
			Ui.stroke(pot, Ui.Ink, (state.colour or 0) == i and 4 or 2)
			pot.MouseButton1Click:Connect(function()
				opts.onColour(i)
			end)
		end
	else
		local note = Ui.new("TextLabel", { LayoutOrder = 0, Size = UDim2.new(1, -24, 0, math.floor(h * 0.45)), Text = "Decorations for your tent. Just for show!", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Ui.Ink }, body)
		note.TextWrapped = true
	end
	for _, item in Decor.List do
		if (item.upgrade == true) == upgrades and (Decor.onSale(item) or has[item.id]) then
			local row = Ui.new("Frame", { LayoutOrder = item.index, Size = UDim2.new(1, -24, 0, h), BackgroundColor3 = Color3.new(1, 1, 1) }, body)
			row.Name = "Item_" .. item.id
			Ui.corner(row, 0.2)
			Ui.stroke(row, Ui.Ink, 2)
			Ui.new("TextLabel", { Size = UDim2.fromScale(0.6, 0.48), Position = UDim2.fromScale(0.03, 0.06), Text = (item.icon and item.icon .. "  " or "") .. item.name, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Ui.Ink }, row)
			local about = Ui.new("TextLabel", { Size = UDim2.fromScale(0.6, 0.36), Position = UDim2.fromScale(0.03, 0.56), Text = item.about, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(110, 100, 130) }, row)
			about.TextWrapped = true
			local text, colour
			if has[item.id] then
				text, colour = "Owned", Color3.fromRGB(150, 160, 175)
			elseif item.quest then
				text, colour = "🎁 " .. tostring(#(state.jobs or {})) .. "/4", Color3.fromRGB(120, 150, 255)
			elseif item.dex then
				text, colour = "Dex " .. tostring(math.min(state.dex or 0, item.dex)) .. "/" .. tostring(item.dex), Color3.fromRGB(120, 150, 255)
			elseif item.coins then
				text, colour = (tostring(item.coins):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")) .. " Coins", (state.coins or 0) >= item.coins and Color3.fromRGB(90, 200, 120) or Color3.fromRGB(150, 160, 175)
			else
				text, colour = tostring(item.robux) .. " Robux", Ui.Pink
			end
			local buy = Ui.button(text, colour, row, { Size = UDim2.fromScale(0.3, 0.7), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.975, 0.5) })
			buy.Name = "Buy"
			if not has[item.id] then
				buy.MouseButton1Click:Connect(function()
					onBuy(item)
				end)
			end
		end
	end
end

-- The one-time offer of the Starter Decor Pack. No timer, no pressure: X closes it for good.
function Panels.showOffer(playerGui, item, onBuy)
	open(playerGui, "offer", item.name)
	local about = Ui.new("TextLabel", { Size = UDim2.fromScale(0.9, 0.3), Position = UDim2.fromScale(0.05, 0.05), Text = "🎈  " .. item.about .. "  🎈", TextColor3 = Ui.Ink }, body)
	about.TextWrapped = true
	Ui.new("TextLabel", { Size = UDim2.fromScale(0.9, 0.12), Position = UDim2.fromScale(0.05, 0.38), Text = "A decoration for your tent. You can also find it in the Gift Shop.", TextColor3 = Color3.fromRGB(110, 100, 130) }, body)
	local buy = Ui.button(tostring(item.robux) .. " Robux", Ui.Pink, body, { Name = "Buy", Size = UDim2.fromScale(0.5, 0.3), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.56) })
	buy.MouseButton1Click:Connect(function()
		onBuy(item)
	end)
end

-- The welcome-back card: a jar with the Coins the shelf saved while you were away, and, once ever, a free
-- Gold capsule. Drawn from plain shapes (emoji have shown as empty boxes on iPhone). One button.
function Panels.showWelcome(playerGui, coins, gift, onCollect)
	open(playerGui, "welcome", "Welcome back!")
	local both = coins > 0 and gift
	local function tile(x)
		local t = Ui.new("Frame", { Size = UDim2.fromScale(0.3, 0.6), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(x, 0.02), BackgroundTransparency = 1 }, body)
		Ui.new("UIAspectRatioConstraint", { AspectRatio = 0.85 }, t)
		return t
	end
	if coins > 0 then
		local t = tile(both and 0.3 or 0.5)
		t.Name = "Jar"
		local lid = Ui.new("Frame", { Size = UDim2.fromScale(0.56, 0.09), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), BackgroundColor3 = Color3.fromRGB(205, 70, 80) }, t)
		Ui.corner(lid, 0.4)
		Ui.stroke(lid, Ui.Ink, 3)
		local glass = Ui.new("Frame", { Size = UDim2.fromScale(0.78, 0.6), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.1), BackgroundColor3 = Color3.fromRGB(205, 235, 250), ClipsDescendants = true }, t)
		Ui.corner(glass, 0.22)
		Ui.stroke(glass, Ui.Ink, 3)
		-- the jar is as full as its Coins
		local fill = math.clamp(coins / Config.JarMax, 0.15, 1)
		local spots = { { 0.2, 0.86 }, { 0.5, 0.9 }, { 0.8, 0.86 }, { 0.34, 0.7 }, { 0.66, 0.72 }, { 0.2, 0.56 }, { 0.52, 0.54 }, { 0.82, 0.58 }, { 0.36, 0.4 }, { 0.68, 0.4 }, { 0.2, 0.26 }, { 0.5, 0.24 }, { 0.8, 0.28 } }
		for i = 1, math.max(2, math.floor(#spots * fill + 0.5)) do
			local c = Ui.new("Frame", { Size = UDim2.fromScale(0.3, 0.3), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(spots[i][1], spots[i][2]), BackgroundColor3 = Ui.Gold }, glass)
			Ui.new("UIAspectRatioConstraint", { AspectRatio = 1 }, c)
			Ui.corner(c, 0.5)
			Ui.stroke(c, Color3.fromRGB(190, 120, 20), 2)
		end
		local n = Ui.new("TextLabel", { Name = "Coins", Size = UDim2.fromScale(1.3, 0.26), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Text = "+" .. tostring(coins) .. " Coins", TextColor3 = Color3.fromRGB(215, 140, 20) }, t)
		Ui.textStroke(n, Ui.Ink, 2)
	end
	if gift then
		local t = tile(both and 0.7 or 0.5)
		t.Name = "Gift"
		local ball = Ui.new("Frame", { Size = UDim2.fromScale(0.7, 0.7), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), BackgroundColor3 = Color3.new(1, 1, 1) }, t)
		Ui.new("UIAspectRatioConstraint", { AspectRatio = 1 }, ball)
		Ui.corner(ball, 0.5)
		Ui.stroke(ball, Ui.Ink, 3)
		-- purple top fading to a gold bottom (a square half would poke out of the round shape)
		Ui.gradient(ball, Color3.fromRGB(150, 90, 235), Ui.Gold)
		Ui.new("Frame", { Size = UDim2.fromScale(1, 0.06), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), BackgroundColor3 = Ui.Ink }, ball)
		local n = Ui.new("TextLabel", { Name = "Free", Size = UDim2.fromScale(1.3, 0.26), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Text = "Free Gold capsule!", TextColor3 = Color3.fromRGB(150, 90, 235) }, t)
		Ui.textStroke(n, Ui.Ink, 2)
	end
	local go = Ui.button("Collect", Ui.Green, body, { Name = "Collect", Size = UDim2.fromScale(0.42, 0.24), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.7) })
	go.MouseButton1Click:Connect(function()
		onCollect()
		Panels.close()
	end)
end

-- Daily Prizes: seven tiles in a row, today's lit green, the ones still to come with a small padlock. All
-- pictures and numbers, drawn from plain shapes (emoji have shown as empty boxes on iPhone). One button.
-- day = the prize that Collect hands over now (1 to 7).
function Panels.showCalendar(playerGui, day, onCollect)
	open(playerGui, "calendar", "Daily Prizes")
	local PURPLE, BROWN, PALE, COIN = Color3.fromRGB(150, 90, 235), Color3.fromRGB(201, 138, 85), Color3.fromRGB(243, 207, 165), Color3.fromRGB(215, 140, 20)
	local function dot(parent, x, y, size, colour, outline)
		local c = Ui.new("Frame", { Size = UDim2.fromScale(size, size), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), BackgroundColor3 = colour }, parent)
		Ui.corner(c, 0.5)
		if outline then
			Ui.stroke(c, outline == true and Ui.Ink or outline, 2)
		end
		return c
	end
	local COINS = { [50] = { { 0.5, 0.5 } }, [75] = { { 0.36, 0.56 }, { 0.64, 0.46 } }, [100] = { { 0.3, 0.64 }, { 0.7, 0.64 }, { 0.5, 0.38 } }, [150] = { { 0.26, 0.7 }, { 0.74, 0.7 }, { 0.5, 0.62 }, { 0.36, 0.36 }, { 0.66, 0.32 } } }
	local count = #Config.Calendar
	local width = 0.128
	local gap = (1 - 0.02 - count * width) / (count - 1)
	for i, prize in Config.Calendar do
		local today, done = i == day, i < day
		local tile = Ui.new("Frame", {
			Name = "Day_" .. tostring(i), Size = UDim2.fromScale(width, 0.6), Position = UDim2.fromScale(0.01 + (i - 1) * (width + gap), 0.035),
			BackgroundColor3 = today and Color3.fromRGB(226, 248, 232) or i == count and Color3.fromRGB(255, 243, 207) or Color3.fromRGB(243, 233, 247),
		}, body)
		Ui.corner(tile, 0.12)
		Ui.stroke(tile, today and Ui.Green or i == count and Ui.Gold or Ui.Ink, (today or i == count) and 5 or 3)
		local head = Ui.new("TextLabel", {
			Name = "Head", Size = UDim2.fromScale(0.9, 0.15), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.03), BackgroundTransparency = 0,
			BackgroundColor3 = today and Ui.Green or i == day + 1 and PURPLE or i == count and Ui.Gold or Color3.fromRGB(217, 201, 234),
			Text = today and "Today" or i == day + 1 and "Tomorrow" or "Day " .. tostring(i), TextColor3 = (today or i == day + 1) and Color3.new(1, 1, 1) or Ui.Ink,
		}, tile)
		Ui.corner(head, 0.4)
		Ui.pad(head, 0.12)
		local pic = Ui.new("Frame", { Name = "Picture", Size = UDim2.fromScale(0.8, 0.5), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.2), BackgroundTransparency = 1 }, tile)
		Ui.new("UIAspectRatioConstraint", { AspectRatio = 1 }, pic)
		local big, small, colour
		if prize.coins then
			for _, at in COINS[prize.coins] or COINS[50] do
				local c = dot(pic, at[1], at[2], 0.4, Ui.Gold, Color3.fromRGB(190, 120, 20))
				dot(c, 0.5, 0.5, 0.55, Color3.fromRGB(255, 218, 120))
			end
			big, colour = "+" .. tostring(prize.coins), COIN
		elseif prize.gold then
			local cap = dot(pic, 0.5, 0.5, 0.8, Color3.new(1, 1, 1), true)
			Ui.gradient(cap, PURPLE, Ui.Gold) -- the Gold capsule: purple top fading to a gold bottom
			Ui.new("Frame", { Size = UDim2.fromScale(1, 0.07), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), BackgroundColor3 = Ui.Ink }, cap)
			big, small, colour = "Gold", "capsule", PURPLE
		elseif prize.decor == "StarBalloon" then
			Ui.new("Frame", { Size = UDim2.fromScale(0.03, 0.34), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.68), BackgroundColor3 = Ui.Ink }, pic)
			local star = Ui.new("TextLabel", { Size = UDim2.fromScale(0.9, 0.8), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Text = "★", TextColor3 = Ui.Pink }, pic)
			Ui.textStroke(star, Ui.Ink, 2)
			big, small = "Star", "balloon"
		else -- the giant teddy, from circles
			dot(pic, 0.24, 0.2, 0.28, BROWN, true)
			dot(pic, 0.76, 0.2, 0.28, BROWN, true)
			dot(pic, 0.2, 0.72, 0.26, BROWN, true)
			dot(pic, 0.8, 0.72, 0.26, BROWN, true)
			dot(pic, 0.5, 0.76, 0.5, BROWN, true)
			dot(pic, 0.5, 0.78, 0.28, PALE)
			dot(pic, 0.5, 0.38, 0.58, BROWN, true)
			dot(pic, 0.5, 0.47, 0.24, PALE)
			dot(pic, 0.39, 0.34, 0.07, Ui.Ink)
			dot(pic, 0.61, 0.34, 0.07, Ui.Ink)
			dot(pic, 0.5, 0.43, 0.08, Ui.Ink)
			dot(pic, 0.5, 0.66, 0.12, Ui.Pink, true)
			big, small = "Giant", "teddy"
		end
		local name = Ui.new("TextLabel", { Name = "Prize", Size = UDim2.fromScale(0.9, small and 0.13 or 0.16), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, small and 0.71 or 0.76), Text = big, TextColor3 = colour or Ui.Ink }, tile)
		if prize.coins then
			Ui.textStroke(name, Ui.Ink, 1.5)
		end
		if small then
			Ui.new("TextLabel", { Size = UDim2.fromScale(0.9, 0.1), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.85), Text = small, TextColor3 = colour or Ui.Ink }, tile)
		end
		if today or done then -- a green tick on what you have (or are being handed now)
			local tick = Ui.new("TextLabel", { Name = "Tick", Size = UDim2.fromScale(0.26, 0.26), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.96, 0.2), BackgroundTransparency = 0, BackgroundColor3 = Ui.Green, Text = "✓", TextColor3 = Color3.new(1, 1, 1) }, tile)
			Ui.new("UIAspectRatioConstraint", { AspectRatio = 1 }, tick)
			Ui.corner(tick, 0.5)
			Ui.stroke(tick, Ui.Ink, 2)
		else -- a small padlock on what is still to come
			local lock = Ui.new("Frame", { Name = "Lock", Size = UDim2.fromScale(0.2, 0.2), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.95, 0.2), BackgroundTransparency = 1 }, tile)
			Ui.new("UIAspectRatioConstraint", { AspectRatio = 1 }, lock)
			local ring = Ui.new("Frame", { Size = UDim2.fromScale(0.5, 0.6), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.06), BackgroundTransparency = 1 }, lock)
			Ui.corner(ring, 0.5)
			Ui.stroke(ring, Ui.Ink, 3)
			local box = Ui.new("Frame", { Size = UDim2.fromScale(0.8, 0.5), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), BackgroundColor3 = Color3.fromRGB(143, 130, 166) }, lock)
			Ui.corner(box, 0.25)
			Ui.stroke(box, Ui.Ink, 2)
		end
	end
	local go = Ui.button("Collect", Ui.Green, body, { Name = "Collect", Size = UDim2.fromScale(0.42, 0.24), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.7) })
	go.MouseButton1Click:Connect(function()
		onCollect()
		Panels.close()
	end)
end

function Panels.current()
	return current
end

return Panels
