-- Squishy Carnival client: the buttons on screen, the capsule machine's moving parts, the guide arrow,
-- the squishies on shelves, and Coins popping out of your shop.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Squishies = require(Shared.Squishies)
local Builder = require(Shared.SquishyBuilder)
local Audio = require(script.Parent.Audio)
local Ui = require(script.Parent.Ui)
local Opening = require(script.Parent.Opening)
local Panels = require(script.Parent.Panels)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local OpenCapsule = Remotes:WaitForChild("OpenCapsule")
local GetState = Remotes:WaitForChild("GetState")
local BuyDecor = Remotes:WaitForChild("BuyDecor")
local StockShelf = Remotes:WaitForChild("StockShelf")
local Emote = Remotes:WaitForChild("Emote")
local SetBuddy = Remotes:WaitForChild("SetBuddy")
local ShowOff = Remotes:WaitForChild("ShowOff")
local SetLook = Remotes:WaitForChild("SetLook")
local SeenOffer = Remotes:WaitForChild("SeenOffer")
local JobDone = Remotes:WaitForChild("JobDone")
local Decor = require(Shared.Decor)
local MarketplaceService = game:GetService("MarketplaceService")

local carnival = workspace:WaitForChild("Carnival")
local machine = carnival:WaitForChild("CapsuleMachine")
local machineBase = machine:WaitForChild("Base")
local goldMachine = carnival:WaitForChild("GoldMachine")
local goldBase = goldMachine:WaitForChild("Base")
-- A machine is used from its front half only (Mac: "i should only be in 180 degree from the front to use the
-- machine"), so the two machines, back to back, never offer their buttons in the same place.
local function inFront(model, base, pos)
	local front = model:GetAttribute("Front")
	if typeof(front) ~= "Vector3" then
		return true
	end
	local d = pos - base.Position
	return d.X * front.X + d.Z * front.Z >= 0
end

local state = { coins = 0, free = 0, opened = 0, pityLeft = Config.PityEvery, dex = 0, total = Squishies.Total, unstocked = 0, tut = 2, tent = 0, shelfCount = 0, inv = {}, buddy = "", offered = true, decor = {}, jobs = { "squish", "buddy", "emoji", "peek" }, spots = Config.ShelfSlots, goal = #Config.Goals }
local opening = false -- true from pressing the button until the reveal is closed

---------------------------------------------------------------- screen buttons

local hud = Ui.new("ScreenGui", { Name = "Hud", ResetOnSpawn = false, DisplayOrder = 5 }, playerGui)

local coinPill = Ui.new("Frame", { Size = UDim2.fromScale(0.2, 0.085), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.985, 0.015), BackgroundColor3 = Ui.Ink }, hud) -- top right, so it never covers the machine
Ui.corner(coinPill, 0.5)
Ui.stroke(coinPill, Ui.Gold, 3)
local coinDot = Ui.new("Frame", { Size = UDim2.fromScale(0.7, 0.7), SizeConstraint = Enum.SizeConstraint.RelativeYY, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.05, 0.5), BackgroundColor3 = Ui.Gold }, coinPill)
Ui.corner(coinDot, 0.5)
Ui.stroke(coinDot, Color3.fromRGB(200, 130, 20), 2)
local coinText = Ui.new("TextLabel", { Size = UDim2.fromScale(0.68, 0.7), Position = UDim2.fromScale(0.27, 0.15), Text = "0", TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Left }, coinPill)

-- the Coin rate, small, under the counter (Mac, 2026-12-24: "a coin per seconds icon... underneath it's +2 per second").
-- It shows the shelf's real payout, which lands every few seconds, so the number matches what pops up.
local coinRate = Ui.new("TextLabel", { Name = "CoinRate", Size = UDim2.fromScale(0.2, 0.036), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.985, 0.133), Text = "", TextColor3 = Ui.Gold, Visible = false }, hud)
Ui.textStroke(coinRate, Ui.Ink, 2)

local dexButton = Ui.button("Dex", Color3.fromRGB(120, 150, 255), hud, { Size = UDim2.fromScale(0.13, 0.1), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.012, 0.42), Visible = false })

local doJob, refresh -- filled in further down

-- emoji bar: one tap opens six faces, one more tap shows it over your head for everyone
local EMOJI = { "❤️", "😀", "👍", "😢", "😂", "💩" }
local emojiButton = Ui.button("😀", Color3.fromRGB(255, 205, 70), hud, { Name = "EmojiButton", Size = UDim2.fromScale(0.1, 0.1), SizeConstraint = Enum.SizeConstraint.RelativeYY, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.012, 0.56), Visible = false })
local emojiRow = Ui.new("Frame", { Name = "EmojiRow", Size = UDim2.fromScale(0.77, 0.11), SizeConstraint = Enum.SizeConstraint.RelativeYY, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.085, 0.56), BackgroundColor3 = Ui.Ink, Visible = false }, hud)
Ui.corner(emojiRow, 0.4)
-- Dancing: the seventh button. Each tap starts the next of Roblox's three dances on your own character (everyone
-- sees it); walking away stops it.
local DANCES = {
	[Enum.HumanoidRigType.R15] = { 507771019, 507776043, 507777268 },
	[Enum.HumanoidRigType.R6] = { 182435998, 182436842, 182436935 },
}
-- Show-off emotes: one is picked at random each time, never the same twice running (Mac: "it should be a variety of
-- emotes otherwise it will get old quick"). Roblox's own cheer, wave, point, laugh and the three dances.
local SHOW_EMOTES = {
	[Enum.HumanoidRigType.R15] = { 507770677, 507770239, 507770453, 507770818, 507771019, 507776043, 507777268 },
	[Enum.HumanoidRigType.R6] = { 129423030, 128777973, 128853357, 129423131, 182435998, 182436842, 182436935 },
}
local lastEmote = 0
local danceTrack, danceIndex = nil, 0
local function playOnMe(id, looped)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator or not id then
		return nil
	end
	local track
	pcall(function()
		local anim = Instance.new("Animation")
		anim.AnimationId = "rbxassetid://" .. tostring(id)
		track = animator:LoadAnimation(anim)
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = looped
		track:Play(0.2)
	end)
	return track
end
local function stopDance()
	if danceTrack then
		danceTrack:Stop(0.3)
		danceTrack = nil
	end
end
local function dance()
	stopDance()
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local list = hum and DANCES[hum.RigType]
	if list then
		danceIndex = danceIndex % #list + 1
		danceTrack = playOnMe(list[danceIndex], true)
	end
end
local danceButton = Ui.new("TextButton", { Name = "Dance", Size = UDim2.fromScale(1 / 7, 1), Position = UDim2.fromScale(6 / 7, 0), BackgroundTransparency = 1, Text = "💃", TextColor3 = Color3.new(1, 1, 1) }, emojiRow)
danceButton.MouseButton1Click:Connect(function()
	emojiRow.Visible = false
	dance()
end)
for i, face in EMOJI do
	local b = Ui.new("TextButton", { Name = "Face" .. tostring(i), Size = UDim2.fromScale(1 / 7, 1), Position = UDim2.fromScale((i - 1) / 7, 0), BackgroundTransparency = 1, Text = face, TextColor3 = Color3.new(1, 1, 1) }, emojiRow)
	b.MouseButton1Click:Connect(function()
		emojiRow.Visible = false
		Emote:FireServer(i)
		doJob("emoji")
		refresh()
	end)
end
emojiButton.MouseButton1Click:Connect(function()
	emojiRow.Visible = not emojiRow.Visible
end)

-- A bar under the Coin counter that fills toward the next capsule.
local coinBar = Ui.new("Frame", { Name = "CoinBar", Size = UDim2.fromScale(0.2, 0.022), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.985, 0.108), BackgroundColor3 = Ui.Ink, Visible = false }, hud)
Ui.corner(coinBar, 0.5)
local coinFill = Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Ui.Gold }, coinBar)
Ui.corner(coinFill, 0.5)

-- The four first-visit jobs as pictures: no reading needed. A tick covers each one when done,
-- and the present at the end is the prize.
local JOB_ICON = { squish = "👆", buddy = "🐾", emoji = "😀", peek = "⛺" }
local jobRow = Ui.new("Frame", { Name = "Jobs", Size = UDim2.fromScale(0.3, 0.085), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.985, 0.175), BackgroundColor3 = Ui.Ink, BackgroundTransparency = 0.25, Visible = false }, hud)
Ui.corner(jobRow, 0.4)
local jobTile = {}
for i, name in Decor.Jobs do
	local tile = Ui.new("TextButton", { Name = "Job_" .. name, AutoButtonColor = true, TextColor3 = Ui.Ink, Size = UDim2.fromScale(0.17, 0.84), Position = UDim2.fromScale(0.03 + (i - 1) * 0.19, 0.08), Text = JOB_ICON[name], BackgroundTransparency = 0, BackgroundColor3 = Ui.Cream }, jobRow)
	Ui.corner(tile, 0.3)
	local tick = Ui.new("TextLabel", { Name = "Tick", Size = UDim2.fromScale(1, 1), Text = "✔", TextColor3 = Ui.Green, Visible = false, ZIndex = 3 }, tile)
	Ui.textStroke(tick, Ui.Ink, 2)
	jobTile[name] = { tile = tile, tick = tick }
end
local prizeTile = Ui.new("TextButton", { Name = "Prize", Size = UDim2.fromScale(0.18, 0.84), Position = UDim2.fromScale(0.8, 0.08), Text = "🎁", BackgroundTransparency = 1 }, jobRow)
local focusJob = nil -- the job whose picture was tapped last: the arrow goes there first
local showDex -- filled in further down

local function jobLeft()
	if state.tut < 2 then
		return nil
	end
	if focusJob and not table.find(state.jobs or {}, focusJob) then
		return focusJob
	end
	for _, name in Decor.Jobs do
		if not table.find(state.jobs or {}, name) then
			return name
		end
	end
	return nil
end
function doJob(name)
	if state.tut >= 2 and not table.find(state.jobs or {}, name) then
		table.insert(state.jobs, name)
		JobDone:FireServer(name)
		Audio.play("chime")
	end
end

-- Tapping a job picture takes you to it: the Dex or the emoji faces open, or the arrow points the way.
for name, t in jobTile do
	t.tile.MouseButton1Click:Connect(function()
		Audio.play("click")
		if table.find(state.jobs or {}, name) then
			Ui.popIn(t.tile, t.tile.Size, 0.25) -- already done: a happy little bounce
			return
		end
		focusJob = name
		if name == "buddy" then
			showDex()
		elseif name == "emoji" then
			emojiRow.Visible = true
		end
		Ui.popIn(t.tile, t.tile.Size, 0.25)
		refresh()
	end)
end
prizeTile.MouseButton1Click:Connect(function()
	Audio.play("click")
	Ui.popIn(prizeTile, prizeTile.Size, 0.3)
	for name, t in jobTile do
		if not table.find(state.jobs or {}, name) then
			Ui.popIn(t.tile, t.tile.Size, 0.3) -- these are what is left to do
		end
	end
end)

-- The next goal: one small line under the Coin counter that always says what to aim for next (Mac, 2026-12-27).
-- It sits where the four job pictures are, or just under them while they still show. When the goal is reached
-- the line turns green and its prize card opens; tapping the line opens the card again.
local goalPill = Ui.new("TextButton", { Name = "Goal", Size = UDim2.fromScale(0.3, 0.12), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.985, 0.175), BackgroundColor3 = Ui.Ink, BackgroundTransparency = 0.1, Text = "", AutoButtonColor = false, Visible = false }, hud)
Ui.corner(goalPill, 0.25)
local goalEdge = Ui.stroke(goalPill, Color3.fromRGB(125, 211, 255), 2)
local goalStar = Ui.new("TextLabel", { Size = UDim2.fromScale(0.1, 0.52), Position = UDim2.fromScale(0.03, 0.06), Text = "★", TextColor3 = Ui.Gold }, goalPill)
local goalText = Ui.new("TextLabel", { Name = "Text", Size = UDim2.fromScale(0.64, 0.46), Position = UDim2.fromScale(0.14, 0.09), Text = "", TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Left }, goalPill)
local goalCount = Ui.new("TextLabel", { Name = "Count", Size = UDim2.fromScale(0.18, 0.46), Position = UDim2.fromScale(0.79, 0.09), Text = "", TextColor3 = Color3.fromRGB(184, 255, 210), TextXAlignment = Enum.TextXAlignment.Right }, goalPill)
local goalBar = Ui.new("Frame", { Name = "Bar", Size = UDim2.fromScale(0.5, 0.16), Position = UDim2.fromScale(0.04, 0.7), BackgroundColor3 = Color3.fromRGB(58, 52, 96) }, goalPill)
Ui.corner(goalBar, 0.5)
local goalFill = Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Ui.Green }, goalBar)
Ui.corner(goalFill, 0.5)
local goalPrize = Ui.new("TextLabel", { Name = "Prize", Size = UDim2.fromScale(0.4, 0.3), Position = UDim2.fromScale(0.57, 0.62), Text = "", TextColor3 = Color3.fromRGB(255, 226, 122), TextXAlignment = Enum.TextXAlignment.Right }, goalPill)
local function goalPrizeName(goal)
	if goal.coins then
		return tostring(goal.coins) .. " Coins"
	elseif goal.capsule then
		return "Free capsule"
	end
	return Decor.ById[goal.decor].name
end
local function goalNow()
	return Config.Goals[(state.goal or 0) + 1]
end

local action = Ui.button("", Ui.Pink, hud, { Size = UDim2.fromScale(0.34, 0.13), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.955), Visible = false })
local oddsButton = Ui.button("Odds", Color3.fromRGB(120, 150, 255), hud, { Size = UDim2.fromScale(0.1, 0.085), AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0.685, 0.955), Visible = false })
local pityText = Ui.new("TextLabel", { Size = UDim2.fromScale(0.5, 0.045), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.815), TextColor3 = Color3.new(1, 1, 1), Visible = false, Text = "" }, hud)
Ui.textStroke(pityText, Ui.Ink, 2)

local toastText = Ui.new("TextLabel", { Size = UDim2.fromScale(0.7, 0.07), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.12), TextColor3 = Color3.new(1, 1, 1), Visible = false, Text = "" }, hud)
Ui.textStroke(toastText, Ui.Ink, 3)
local toastId = 0
local function toast(text, colour)
	toastId += 1
	local id = toastId
	toastText.Text = text
	toastText.TextColor3 = colour or Color3.new(1, 1, 1)
	toastText.Visible = true
	task.delay(3.5, function()
		if toastId == id then
			toastText.Visible = false
		end
	end)
end

local function commas(n)
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return out
end

local nearMachine = false
-- The real Robux prices, read from Roblox so the button can never show a different number from the purchase window.
local robuxPrice = { gold = Config.GoldPrice, basic = Config.BasicRobux }
local nearGold = false -- standing at the Gold (Robux) machine, where its button replaces the Coin one
function refresh()
	coinText.Text = commas(state.coins)
	coinRate.Visible = (state.earn or 0) > 0
	coinRate.Text = "+" .. commas(state.earn or 0) .. " every " .. tostring(Config.PayoutSeconds) .. " sec"
	dexButton.Text = "Dex " .. tostring(state.dex) .. "/" .. tostring(state.total)
	dexButton.Visible = state.tut >= 2 and not opening
	emojiButton.Visible = state.opened >= 1 and not opening
	local short = state.free == 0 and state.coins < (state.price or Config.BasicPrice)
	coinBar.Visible = short and not opening
	coinFill.Size = UDim2.fromScale(math.clamp(state.coins / (state.price or Config.BasicPrice), 0, 1), 1)
	jobRow.Visible = jobLeft() ~= nil and not opening and not Panels.isOpen()
	local goal = goalNow()
	goalPill.Visible = goal ~= nil and state.tut >= 2 and not opening and not Panels.isOpen()
	if goal then
		local reached = state.dex >= goal.need
		goalPill.Position = UDim2.fromScale(0.985, jobRow.Visible and 0.27 or 0.175)
		goalText.Text = reached and "Goal done! Tap" or ("Find " .. tostring(goal.need) .. " different")
		goalCount.Text = tostring(math.min(state.dex, goal.need)) .. "/" .. tostring(goal.need)
		goalFill.Size = UDim2.fromScale(math.clamp(state.dex / goal.need, 0, 1), 1)
		goalPrize.Text = goalPrizeName(goal)
		goalEdge.Color = reached and Ui.Green or Color3.fromRGB(125, 211, 255)
	end
	local feedFrame = hud:FindFirstChild("Feed") -- sits under whatever is showing in this corner
	if feedFrame then
		feedFrame.Visible = not opening and not Panels.isOpen()
		local y = jobRow.Visible and 0.245 or coinBar.Visible and 0.145 or 0.115
		if goalPill.Visible then
			y = goalPill.Position.Y.Scale + 0.13
		end
		feedFrame.Position = UDim2.fromScale(0.985, y)
	end
	for name, t in jobTile do
		local done = table.find(state.jobs or {}, name) ~= nil
		t.tick.Visible = done
		t.tile.BackgroundColor3 = done and Color3.fromRGB(200, 240, 205) or Ui.Cream
	end
	if not emojiButton.Visible then
		emojiRow.Visible = false
	end
	local show = (nearMachine or nearGold) and not opening and not Panels.isOpen()
	-- The "Stock shelf" prompt shows only on your own shop, and only while you have something new
	-- to put out. Left on all the time it covered the shelf (Mac, 2026-12-22).
	for i = 1, Config.TentCount do
		local t = carnival:FindFirstChild("Tent" .. tostring(i))
		local shelfPart = t and t:FindFirstChild("Shelf")
		local p = shelfPart and shelfPart:FindFirstChildOfClass("ProximityPrompt")
		if p then
			p.Enabled = false -- walking into your tent stocks the shelf now, so no button is needed
		end
		-- the paint-and-upgrade sign works on your own tent only
		local plaque = t and t:FindFirstChild("UpgradeSign")
		local up = plaque and plaque:FindFirstChildOfClass("ProximityPrompt")
		-- shop names show from close by only; your own shop's name shows from anywhere, so you can find it
		local board = t and t:FindFirstChild("Sign")
		local name = board and board:FindFirstChildOfClass("SurfaceGui")
		if name then
			name.MaxDistance = i == state.tent and 1000 or 45
		end
		if up then
			up.Enabled = i == state.tent and state.tut >= 2 and not opening and not Panels.isOpen()
		end
	end
	-- at the Gold machine the button is the Gold one, or a grey "soon" while it is not selling yet; a player
	-- Roblox restricts from paid random items gets no button there at all
	local goldSoon = nearGold and state.goldSoon == true and state.free == 0
	action.Visible = show and (nearMachine or goldSoon or (nearGold and state.goldOn == true and state.free == 0))
	-- Mac: "Remove the odds button". Allowed while nothing random can be bought with Robux (capsules cost Coins,
	-- Coins cannot be bought, passes are decorations). Roblox requires a labelled odds control the moment a
	-- Robux path to capsules or Coins exists: set SHOW_ODDS_BUTTON back to true then. The list itself is kept.
	-- So the Odds button shows only with the Gold machine's button, the one place Robux buys something random.
	local goldShow = show and nearGold and state.goldOn == true and state.free == 0
	-- at the Coin machine: Robux is offered only to a player who cannot afford a capsule with Coins
	local short = nearMachine and state.free == 0 and state.coins < (state.price or Config.BasicPrice)
	local robuxShow = show and short and (state.paid or 0) == 0 and state.basicOn == true
	oddsButton.Visible = goldShow or robuxShow
	pityText.Visible = false -- the lucky-streak count lives on the Odds list; on the main screen it was one more thing to read
	if state.free > 0 then
		action.Text = state.opened == 0 and "Drop your coin!" or ("Free capsule! (" .. tostring(state.free) .. " left)")
		action.BackgroundColor3 = Ui.Pink
	elseif state.coins >= (state.price or Config.BasicPrice) then
		action.Text = "Open capsule: " .. tostring((state.price or Config.BasicPrice)) .. " Coins"
		action.BackgroundColor3 = Ui.Pink
	else
		-- how close the next capsule is. In words: the coin emoji drew as an empty box on Mac's iPhone in Swarm Garden.
		action.Text = tostring(state.coins) .. " / " .. tostring((state.price or Config.BasicPrice)) .. " Coins"
		action.BackgroundColor3 = Color3.fromRGB(150, 140, 165)
	end
	if nearMachine and state.free == 0 and (state.paid or 0) > 0 then
		action.Text = "Open capsule (" .. tostring(state.paid) .. ")" -- paid for with Robux, waiting to be opened
		action.BackgroundColor3 = Ui.Pink
	elseif robuxShow then
		action.Text = tostring(state.coins) .. " / " .. tostring((state.price or Config.BasicPrice)) .. " Coins   or " .. tostring(robuxPrice.basic) .. " Robux"
		action.BackgroundColor3 = Ui.Pink
	end
	if goldSoon and not nearMachine then
		action.Text = "Gold capsules: opening soon"
		action.BackgroundColor3 = Color3.fromRGB(150, 140, 165)
	end
	if goldShow then
		action.Text = (state.gold or 0) > 0 and ("Open Gold capsule (" .. tostring(state.gold) .. ")") or ("Gold capsule: " .. tostring(robuxPrice.gold) .. " Robux")
		action.BackgroundColor3 = Ui.Gold
	end
	pityText.Text = "Rare or better within " .. tostring(state.pityLeft) .. (state.pityLeft == 1 and " capsule" or " capsules")
end

local pressRedraw -- filled in by the Squish Press section further down
local function setState(s)
	if not s then
		return
	end
	local inv = s.inv or state.inv
	local colours, look = s.colours or state.colours, s.look or state.look
	local before = state.coins
	local paidBefore = table.concat(state.pressPaid or {}, ",")
	state = s
	state.inv = inv
	state.colours, state.look = colours, look
	if s.coins > before then
		Ui.tween(coinPill, 0.08, { Size = UDim2.fromScale(0.22, 0.095) }).Completed:Connect(function()
			Ui.tween(coinPill, 0.15, { Size = UDim2.fromScale(0.2, 0.085) })
		end)
	end
	refresh()
	if pressRedraw and table.concat(state.pressPaid or {}, ",") ~= paidBefore then
		pressRedraw()
	end
end

---------------------------------------------------------------- the capsule machine

-- Moves a whole model by setting every part from its saved place. (Turning a model a little at a
-- time with PivotTo lets tiny maths errors pile up until the parts drift apart.)
local function rig(model)
	local home = model:GetPivot()
	local offsets = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			offsets[d] = home:ToObjectSpace(d.CFrame)
		end
	end
	return function(cf)
		for p, off in offsets do
			p.CFrame = cf * off
		end
	end, home
end

local S = machine:GetAttribute("Scale") or 1 -- how much bigger than life the machine is built
local turnCrank, crankHome = rig(machine:WaitForChild("Crank"))
local ballHome = {}
for _, b in machine:WaitForChild("Balls"):GetChildren() do
	ballHome[b] = b.CFrame
end
local bulbs = machine:WaitForChild("Bulbs"):GetChildren()
local bulbColour = {}
for _, b in bulbs do
	bulbColour[b] = b.Color
end
local chaseSpeed = 4
local rattleUntil = 0

local function setControls(on)
	pcall(function()
		local controls = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")):GetControls()
		if on then
			controls:Enable()
		else
			controls:Disable()
		end
	end)
end

-- Coin in, crank round, capsules rattle, one drops into the tray. About 2.5 seconds.
local function machineShow(capColour)
	chaseSpeed = 16
	-- the coin flies from you into the slot
	local coin = Instance.new("Part")
	coin.Shape = Enum.PartType.Cylinder
	coin.Size = Vector3.new(0.2, 1.1, 1.1)
	coin.Color = Ui.Gold
	coin.Material = Enum.Material.Neon
	coin.Anchored = true
	coin.CanCollide = false
	coin.CanQuery = false
	local slot = machine:WaitForChild("Slot").Position
	local char = player.Character
	local from = char and char:FindFirstChild("HumanoidRootPart") and char.HumanoidRootPart.Position or slot + Vector3.new(0, 0, 8)
	coin.CFrame = CFrame.new(from) * CFrame.Angles(0, math.pi / 2, 0)
	coin.Parent = workspace
	Ui.tween(coin, 0.35, { CFrame = CFrame.new(slot) * CFrame.Angles(0, math.pi / 2, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.wait(0.35)
	coin:Destroy()
	Audio.play("coin")
	task.wait(0.3)
	-- two turns of the crank, with a click each half turn
	Audio.play("crank")
	rattleUntil = os.clock() + 1.5
	Audio.play("rattle", 1, 0.6)
	local t0 = os.clock()
	while os.clock() - t0 < 1.1 do
		local k = (os.clock() - t0) / 1.1
		turnCrank(crankHome * CFrame.Angles(k * math.pi * 4, 0, 0))
		task.wait()
	end
	turnCrank(crankHome)
	Audio.play("rattle", 1.3, 0.6)
	-- a capsule rolls out of the chute into the tray
	local cap = Instance.new("Part")
	cap.Shape = Enum.PartType.Ball
	cap.Size = Vector3.new(1.3, 1.3, 1.3) * S
	cap.Color = capColour or Ui.Pink
	cap.Material = Enum.Material.SmoothPlastic
	cap.Anchored = true
	cap.CanCollide = false
	cap.CFrame = CFrame.new(machine:WaitForChild("Chute").Position)
	cap.Parent = workspace
	Ui.tween(cap, 0.45, { CFrame = CFrame.new(machine:WaitForChild("Tray").Position + Vector3.new(0, 0.8 * S, 0)) }, Enum.EasingStyle.Bounce)
	task.wait(0.4)
	Audio.play("thunk")
	task.wait(0.3)
	cap:Destroy()
	chaseSpeed = 4
end

local maybeOffer
local function openCapsule(kind)
	if opening or Panels.isOpen() then
		return
	end
	local gold = kind == "gold"
	opening = true
	refresh()
	Audio.play("click")
	local again = true
	local first = true
	while again do
		again = false
		local ok, result = pcall(function()
			return OpenCapsule:InvokeServer(gold and "gold" or nil)
		end)
		if not ok or type(result) ~= "table" then
			toast("Something went wrong. Try again!")
			break
		end
		if result.error then
			toast(result.error)
			break
		end
		setState(result.state)
		local sq = Squishies.ById[result.id]
		if first then
			setControls(false)
			first = false
			-- the coin and crank play for the first capsule only; "Open another" goes straight to the next one
			if not gold then
				machineShow(sq and Config.SetColours[sq.set])
			end
		end
		local s = result.state
		local againText
		if gold then
			-- only ones already paid for; buying happens at the machine, never from inside the reveal
			againText = (s.gold or 0) > 0 and ("Open another Gold (" .. tostring(s.gold) .. ")") or nil
		elseif s.free > 0 then
			againText = "Open another (FREE)"
		elseif (s.paid or 0) > 0 then
			againText = "Open another (" .. tostring(s.paid) .. ")"
		elseif s.coins >= (s.price or Config.BasicPrice) then
			againText = "Open another: " .. tostring(s.price or Config.BasicPrice) .. " Coins"
		end
		local doneText = "Done"
		if s.free == 0 and s.tut == 1 then
			doneText = againText and "Done" or "Go to my shop!"
		end
		local choice = Opening.play(playerGui, result, { againText = againText, doneText = doneText })
		again = choice == "again"
		if again then
			-- Mac: "When someone uses the buy squishy again button the previous squishy should show up over their
			-- head". Sent before the next capsule is asked for, so the server still knows which one it was.
			ShowOff:FireServer()
		end
	end
	Opening.close() -- the stage stays up between capsules; this takes it down however the run ended
	setControls(true)
	opening = false
	refresh()
	if not first then
		ShowOff:FireServer() -- hold the new squishy up for everyone to see
	end
	maybeOffer()
end

task.spawn(function()
	local products = { gold = Config.GoldProductId, basic = Config.BasicProductId }
	for level, id in Config.PressProducts do
		products["press" .. tostring(level)] = id
	end
	for key, id in products do
		if id ~= 0 then
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfo(id, Enum.InfoType.Product)
			end)
			if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
				robuxPrice[key] = info.PriceInRobux
			end
		end
	end
	refresh()
end)
action.MouseButton1Click:Connect(function()
	if nearGold and not nearMachine and state.goldSoon == true then
		toast("Opening soon!")
	elseif nearGold and state.goldOn == true and state.free == 0 then
		if (state.gold or 0) > 0 then
			openCapsule("gold")
		elseif Config.GoldProductId ~= 0 then
			Audio.play("click")
			MarketplaceService:PromptProductPurchase(player, Config.GoldProductId)
		end
	elseif nearMachine and state.free == 0 and (state.paid or 0) == 0 and state.coins < (state.price or Config.BasicPrice) then
		if state.basicOn == true and Config.BasicProductId ~= 0 then
			Audio.play("click")
			MarketplaceService:PromptProductPurchase(player, Config.BasicProductId)
		else
			openCapsule() -- says "Not enough Coins"
		end
	else
		openCapsule()
	end
end)
oddsButton.MouseButton1Click:Connect(function()
	Audio.play("click")
	Panels.showOdds(playerGui, state, nearGold and "gold" or "basic") -- opens on the machine you are standing at
	refresh()
end)
---------------------------------------------------------------- the gift shop

local SetTentColour = Remotes:WaitForChild("SetTentColour")
local showShop
function showShop(upgrades)
	Panels.showShop(playerGui, state, function(item)
		Audio.play("click")
		if item.coins then
			local ok, result = pcall(function()
				return BuyDecor:InvokeServer(item.id)
			end)
			if ok and type(result) == "table" and result.ok then
				Audio.play("register")
				setState(result.state)
				toast(item.name .. " is in your tent!")
				showShop(upgrades) -- draw the list again so the row reads Owned
			elseif ok and type(result) == "table" and result.error then
				toast(result.error)
			else
				toast("Something went wrong. Try again!")
			end
		elseif (item.pass or 0) > 0 then
			-- Roblox shows its own buy window; the server puts the decoration up when it is paid for
			pcall(function()
				MarketplaceService:PromptGamePassPurchase(player, item.pass)
			end)
		end
	end, upgrades and {
		upgrades = true,
		onColour = function(index)
			Audio.play("spray")
			state.colour = index
			SetTentColour:FireServer(index)
			showShop(true) -- move the tick
		end,
	} or nil)
	refresh()
end
for i = 1, Config.TentCount do
	local t = carnival:WaitForChild("Tent" .. tostring(i))
	t:WaitForChild("UpgradeSign"):WaitForChild("ProximityPrompt").Triggered:Connect(function()
		if i == state.tent and not opening and not Panels.isOpen() then
			showShop(true)
		end
	end)
end
carnival:WaitForChild("GiftShop"):WaitForChild("Till"):WaitForChild("ProximityPrompt").Triggered:Connect(function()
	if not opening and not Panels.isOpen() then
		showShop()
	end
end)
-- the showcase beside it (today's featured furniture) opens the same window
task.spawn(function()
	local case = carnival.GiftShop:WaitForChild("Showcase", 60)
	local glass = case and case:WaitForChild("Glass", 60)
	local prompt = glass and glass:WaitForChild("ProximityPrompt", 60)
	if prompt then
		prompt.Triggered:Connect(function()
			if not opening and not Panels.isOpen() then
				showShop()
			end
		end)
	end
end)

-- The gift shop girl waves and shows a hello bubble while you are close, with a chime as you walk up.
task.spawn(function()
	local rig = carnival.GiftShop:WaitForChild("Vendor"):WaitForChild("Rig", 60)
	local head = rig and rig:WaitForChild("Head", 10)
	local hello = head and head:WaitForChild("Hello", 10)
	local humanoid = rig and rig:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:WaitForChild("Animator", 10)
	if not hello or not animator then
		return
	end
	local face = hello:WaitForChild("Face")
	local idle, wave
	pcall(function()
		idle = animator:LoadAnimation(rig:WaitForChild("Idle"))
		idle.Looped = true
		idle:Play()
		wave = animator:LoadAnimation(rig:WaitForChild("Wave"))
		wave.Looped = true
		wave.Priority = Enum.AnimationPriority.Action
	end)
	local near, lastChime = false, -100
	RunService.Heartbeat:Connect(function()
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local close = hrp ~= nil and (hrp.Position - head.Position).Magnitude < 26
		local now = os.clock()
		if close then
			face.Text = now % 3 < 1.8 and "👋" or "🎁"
		end
		if close == near then
			return
		end
		near = close
		hello.Enabled = close
		if wave then
			if close then wave:Play(0.2) else wave:Stop(0.3) end
		end
		if close and now - lastChime > 20 and not opening then
			lastChime = now
			Audio.play("chime")
		end
	end)
end)

local function pickBuddy(id)
	local putAway = state.buddy == id
	SetBuddy:FireServer(putAway and "" or id)
	doJob("buddy")
	Audio.squeak(Squishies.ById[id])
	toast(putAway and (id .. " takes a rest.") or (id .. " is your buddy!"))
	Panels.close()
	refresh()
end
function showDex()
	Panels.showDex(playerGui, state, pickBuddy, function(id, look)
		Audio.play("sparkle") -- was the capsule's balloon pop (Mac: "sounds wrong")
		state.look = state.look or {}
		state.look[id] = look
		SetLook:FireServer(id, look)
		showDex() -- draw it again in the new colour
	end)
end
dexButton.MouseButton1Click:Connect(function()
	Audio.play("click")
	showDex()
	refresh()
end)

-- The Starter Decor Pack is offered once, after a few capsules, and never again.
function maybeOffer()
	local item = Decor.ById.Starter
	if state.offered or state.tut < 2 or state.opened < 5 or (item.pass or 0) == 0 or table.find(state.decor or {}, "Starter") then
		return
	end
	state.offered = true
	SeenOffer:FireServer()
	task.delay(1.5, function()
		if opening or Panels.isOpen() then
			return
		end
		Audio.play("chime")
		Panels.showOffer(playerGui, item, function()
			pcall(function()
				MarketplaceService:PromptGamePassPurchase(player, item.pass)
			end)
		end)
		refresh()
	end)
end
-- Coming back: the jar of Coins the shelf saved while you were away and, once ever, a free Gold capsule.
-- Shown once per visit, when nothing else is on screen. Closing it without Collect keeps both for next time.
local CollectJar = Remotes:WaitForChild("CollectJar")
local welcomed = false
local function maybeWelcome()
	local coins = (state.jar or 0) >= Config.JarShow and state.jar or 0
	if welcomed or state.tut < 2 or opening or Panels.isOpen() or player:GetAttribute("Riding") or (coins == 0 and not state.gift) then
		return
	end
	welcomed = true
	Audio.play("chime")
	Panels.showWelcome(playerGui, coins, state.gift == true, function()
		CollectJar:FireServer()
		Audio.play("bell")
	end)
	refresh()
end
-- Daily Prizes: the seven-day card. For a new player it pops right after the last free capsule (where the
-- funnel shows them drifting away); after that once a day, a little after joining. Shown once per visit;
-- closing it without Collect keeps the prize for next time.
local CollectDaily = Remotes:WaitForChild("CollectDaily")
local dailyShown = false
local quietSince = os.clock()
local function maybeDaily()
	if opening or Panels.isOpen() or player:GetAttribute("Riding") then
		quietSince = os.clock() -- wait for a calm moment: the new squishy is held up first
		return
	end
	if dailyShown or (state.cal or 0) == 0 or state.free > 0 or os.clock() - quietSince < 2.5 then
		return
	end
	dailyShown = true
	Audio.play("chime")
	Panels.showCalendar(playerGui, state.cal, function()
		CollectDaily:FireServer()
		Audio.play("bell")
	end)
	refresh()
end
-- A reached goal: its prize card opens by itself at a calm moment, once per goal; the line under the Coin
-- counter opens it again if it was closed without Collect.
local CollectGoal = Remotes:WaitForChild("CollectGoal")
local goalShown = -1
local function showGoal()
	local goal = goalNow()
	if not goal or state.dex < goal.need or opening or Panels.isOpen() then
		return
	end
	goalShown = state.goal or 0
	Audio.play("chime")
	Panels.showGoal(playerGui, goal, Config.Goals[(state.goal or 0) + 2], goalPrizeName(goal), function()
		CollectGoal:FireServer()
		Audio.play("bell")
	end)
	refresh()
end
local function maybeGoal()
	local goal = goalNow()
	if goal and state.tut >= 2 and state.dex >= goal.need and goalShown ~= (state.goal or 0) and state.free == 0 and not player:GetAttribute("Riding") and os.clock() - quietSince >= 2.5 then
		showGoal()
	end
end
goalPill.MouseButton1Click:Connect(function()
	Audio.play("click")
	local goal = goalNow()
	if goal and state.dex >= goal.need then
		showGoal()
	else
		Ui.popIn(goalPill, goalPill.Size, 0.25)
	end
end)
-- Someone's pad out the front just bought a tent piece. A striped present whistles down in front of the
-- tent, lands, rattles and bursts into confetti as the server builds the piece (Config.PadShow later).
-- Everyone near sees it; only the buyer gets the words. Its three sounds are used nowhere else (Mac).
local function presentPart(folder, size, colour, material)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.Color = colour
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = folder
	return p
end
local function padShow(cf, colour, mine)
	local spot = cf * CFrame.new(-5, 0, -13) -- left of the lane, across from the pad
	local folder = Instance.new("Folder")
	folder.Name = "PadPresent"
	folder.Parent = workspace
	local W = 5
	local parts = { -- { part, offset from the middle of the box's base }
		{ presentPart(folder, Vector3.new(W, W, W), colour), CFrame.new(0, W / 2, 0) },
		{ presentPart(folder, Vector3.new(W + 0.5, 1.1, W + 0.5), Color3.new(1, 1, 1)), CFrame.new(0, W + 0.3, 0) },
		{ presentPart(folder, Vector3.new(1, W + 0.2, W + 0.2), Ui.Gold), CFrame.new(0, W / 2, 0) },
		{ presentPart(folder, Vector3.new(W + 0.2, W + 0.2, 1), Ui.Gold), CFrame.new(0, W / 2, 0) },
		{ presentPart(folder, Vector3.new(2.6, 1.3, 0.8), Ui.Gold), CFrame.new(-1.1, W + 1.3, 0) * CFrame.Angles(0, 0, math.rad(-25)) },
		{ presentPart(folder, Vector3.new(2.6, 1.3, 0.8), Ui.Gold), CFrame.new(1.1, W + 1.3, 0) * CFrame.Angles(0, 0, math.rad(25)) },
	}
	local function place(base, squash)
		for _, rec in parts do
			local o = rec[2]
			rec[1].CFrame = base * CFrame.new(o.Position.X, o.Position.Y * squash, o.Position.Z) * o.Rotation
		end
	end
	local puff = presentPart(folder, Vector3.new(1, 1, 1), colour)
	puff.Transparency = 1
	puff.CFrame = spot * CFrame.new(0, W / 2, 0)
	local function emitter(props)
		local e = Instance.new("ParticleEmitter")
		e.Enabled = false
		for k, v in props do
			e[k] = v
		end
		e.Parent = puff
		return e
	end
	local dust = emitter({
		Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(7, 12), SpreadAngle = Vector2.new(180, 180),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 3) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) }),
		Color = ColorSequence.new(Color3.fromRGB(245, 235, 215)),
	})
	local confetti = emitter({
		Lifetime = NumberRange.new(1.4, 2.4), Speed = NumberRange.new(22, 38), SpreadAngle = Vector2.new(70, 70), Size = NumberSequence.new(0.8),
		Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, colour), ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(1, Ui.Gold) }),
		LightEmission = 0.4, Acceleration = Vector3.new(0, -34, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-260, 260),
		EmissionDirection = Enum.NormalId.Top,
	})
	local vol = mine and 1 or 0.45 -- quieter when it is somebody else's
	local FALL, HIGH = 0.6, 46
	local start = os.clock()
	local landed = false
	Audio.play("slide", 1, 0.5 * vol)
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - start
		if t < FALL then
			local k = t / FALL
			place(spot * CFrame.new(0, HIGH * (1 - k * k), 0) * CFrame.Angles(0, (1 - k) * 2, 0), 1)
		elseif t < Config.PadShow then
			if not landed then
				landed = true
				Audio.play("knock", 1, 0.5 * vol)
				dust:Emit(18)
			end
			-- a squash on landing, then a rattle that grows until it bursts
			local u = t - FALL
			local squash = 1 - 0.3 * math.exp(-u * 9) * math.cos(u * 22)
			local shake = math.min(u / (Config.PadShow - FALL), 1) * 0.12
			place(spot * CFrame.Angles(math.sin(t * 41) * shake, 0, math.cos(t * 37) * shake), squash)
		else
			conn:Disconnect()
			for _, rec in parts do
				rec[1]:Destroy()
			end
			Audio.play("glock", 1, 0.55 * vol)
			confetti:Emit(mine and 90 or 50)
			dust:Emit(10)
			task.delay(3, function()
				folder:Destroy()
			end)
		end
	end)
end
Remotes:WaitForChild("PadBought").OnClientEvent:Connect(function(userId, _id, name, stars, cf, colour)
	local mine = userId == player.UserId
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if typeof(cf) == "CFrame" and (mine or (root and (root.Position - cf.Position).Magnitude < 110)) then
		pcall(function()
			padShow(cf, typeof(colour) == "Color3" and colour or Ui.Pink, mine)
		end)
	end
	if mine then
		task.delay(Config.PadShow, function()
			toast(name .. " is yours!" .. (stars and (" Your tent has " .. tostring(stars) .. (stars == 1 and " star!" or " stars!")) or ""), Ui.Green)
		end)
	end
end)
-- the pad in your tent just opened a shelf spot
Remotes:WaitForChild("SpotBought").OnClientEvent:Connect(function(n)
	Audio.play("bell")
	toast("Shelf spot " .. tostring(n) .. " is open!", Ui.Green)
end)
---------------------------------------------------------------- the Squish Press

-- Five extras go under the plate, it slams, and the new one pops up with confetti. The server says when
-- (remote "Pressed"); every client near enough plays the same show, so everyone sees it (Mac's ask).
local PressSquishy = Remotes:WaitForChild("PressSquishy")
local pressModel = carnival:WaitForChild("SquishPress")
local moveRam, ramHome = rig(pressModel:WaitForChild("Ram"))
local pressNeedle = pressModel:WaitForChild("Needle")
local pressBed, pressDrop = pressModel:GetAttribute("Bed"), pressModel:GetAttribute("Drop")
local needlePivot = pressNeedle:GetAttribute("Pivot")
local NEEDLE_REST, NEEDLE_RED = 200, 12
local function setNeedle(deg)
	pressNeedle.CFrame = needlePivot * CFrame.Angles(0, 0, math.rad(deg)) * CFrame.new(0.6, 0, 0)
end
local function pressEmitter(cf, props)
	local p = Instance.new("Part")
	p.Name = "PressPuff"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.CFrame = cf
	p.Parent = pressModel
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	for k, v in props do
		e[k] = v
	end
	e.Parent = p
	return e
end
local pressConfetti = pressEmitter(pressBed * CFrame.new(0, 3, 0), {
	Lifetime = NumberRange.new(1.2, 2), Speed = NumberRange.new(18, 30), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.9),
	Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Ui.Pink), ColorSequenceKeypoint.new(0.5, Ui.Gold), ColorSequenceKeypoint.new(1, Color3.fromRGB(95, 208, 255)) }),
	LightEmission = 0.6, Acceleration = Vector3.new(0, -30, 0),
})
local pressSteam = {}
for _, sx in { -1, 1 } do
	-- a puff out of each side, level with the bed
	table.insert(pressSteam, pressEmitter(pressBed * CFrame.new(sx * 5.4, 0.3, 0) * CFrame.Angles(0, 0, -sx * math.pi / 2), {
		Lifetime = NumberRange.new(0.7, 1.2), Speed = NumberRange.new(8, 14), SpreadAngle = Vector2.new(22, 22),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 3.4) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }),
		Color = ColorSequence.new(Color3.new(1, 1, 1)), LightEmission = 0.3,
	}))
end
local pressProps = {} -- the squishies on the bed right now
local pressRun = 0
local function pressClear()
	for _, obj in pressProps do
		Builder.destroy(obj)
	end
	table.clear(pressProps)
end
-- sizes a squishy to stand `tall` studs high and no wider than `wide`
local function pressScale(obj, tall, wide)
	local b = obj.baseScale or 1
	return math.min(tall / (obj.height * b), wide / (obj.width * b))
end
Remotes:WaitForChild("Pressed").OnClientEvent:Connect(function(userId, id, rarity)
	if type(userId) ~= "number" or type(id) ~= "string" or not Builder.has(id) or type(rarity) ~= "number" or not Config.Rarities[rarity] or not Config.Rarities[rarity - 1] then
		return
	end
	local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not myRoot or (myRoot.Position - pressBed.Position).Magnitude > 130 then
		return -- too far off to see it
	end
	pressRun += 1
	local run = pressRun
	pressClear()
	local need = Config.PressNeed
	-- five small ones in a row under the plate
	local five, scales = {}, {}
	for i = 1, need do
		local obj = Builder.build(id, rarity - 1, { plain = true })
		scales[i] = pressScale(obj, 1.9, 1.8)
		Builder.place(obj, pressBed * CFrame.new((i - (need + 1) / 2) * 2, 0, 0), scales[i])
		obj.model.Parent = pressModel
		five[i] = obj
		table.insert(pressProps, obj)
	end
	Audio.play("whoosh")
	task.wait(0.3)
	if run ~= pressRun then
		return
	end
	-- the slam: fast (Mac: "It needs to be fast")
	local gapUp = pressDrop + 0.05 -- from the top of the bed to the plate while it is up
	local function ram(k)
		moveRam(CFrame.new(0, -pressDrop * k, 0) * ramHome)
		local squash = math.clamp((gapUp - pressDrop * k) / 1.9, 0.06, 1)
		local fat = 1 + (1 - squash) * 0.45
		for i, obj in five do
			Builder.place(obj, pressBed * CFrame.new((i - (need + 1) / 2) * 2, 0, 0), scales[i], Vector3.new(fat, squash, fat))
		end
	end
	local t0 = os.clock()
	while os.clock() - t0 < 0.16 do
		local k = (os.clock() - t0) / 0.16
		ram(k * k)
		task.wait()
	end
	ram(1)
	setNeedle(NEEDLE_RED)
	Audio.play("stamp", 0.8)
	Audio.play("thunk", 0.7)
	for _, e in pressSteam do
		e:Emit(14)
	end
	task.wait(0.25)
	if run ~= pressRun then
		return
	end
	-- the plate lifts and the new one springs up
	pressClear()
	local obj = Builder.build(id, rarity, { look = 1 })
	local big = pressScale(obj, 4.4, 5)
	obj.model.Parent = pressModel
	table.insert(pressProps, obj)
	local function spring(k)
		local back = 1 + 2.70158 * (k - 1) ^ 3 + 1.70158 * (k - 1) ^ 2 -- overshoots, then settles
		local sy = 0.08 + (1 - 0.08) * back
		local fat = 1 + (1 - math.min(sy, 1)) * 0.4
		Builder.place(obj, pressBed, big, Vector3.new(fat, sy, fat))
	end
	spring(0)
	pressConfetti:Emit(70)
	Audio.play("pop")
	Audio.play("horn")
	if rarity >= 3 then
		Audio.play("fanfare")
	end
	Audio.crowd(rarity, false)
	Audio.squeak(Squishies.ById[id], nil, rarity)
	local tag = Instance.new("BillboardGui")
	tag.Name = "PressStars"
	tag.Size = UDim2.fromScale(7, 1.6)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 5.6, 0)
	tag.LightInfluence = 0
	tag.AlwaysOnTop = true
	tag.MaxDistance = 130
	tag.Adornee = pressModel:WaitForChild("Bed")
	tag.Parent = pressModel
	local plate = Ui.new("Frame", { Name = "Plate", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.Ink, BackgroundTransparency = 0.15 }, tag)
	Ui.corner(plate, 0.5)
	Ui.stroke(plate, Config.Rarities[rarity].color, 3)
	Ui.stars(plate, rarity, { Size = UDim2.fromScale(0.9, 0.84), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	local puff = Instance.new("BillboardGui")
	puff.Name = "Burst"
	puff.Size = UDim2.fromScale(12, 12)
	puff.StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0)
	puff.LightInfluence = 0
	puff.Adornee = pressModel.Bed
	puff.Parent = pressModel
	Ui.burst(puff, rarity, 0.2)
	t0 = os.clock()
	while os.clock() - t0 < 0.35 and run == pressRun do
		local k = (os.clock() - t0) / 0.35
		moveRam(CFrame.new(0, -pressDrop * (1 - k), 0) * ramHome)
		spring(k)
		task.wait()
	end
	if run == pressRun then
		moveRam(ramHome)
		spring(1)
		task.wait(1.8)
	end
	tag:Destroy()
	puff:Destroy()
	if run == pressRun then
		pressClear()
		setNeedle(NEEDLE_REST)
	end
end)

local showPress
function showPress()
	local robux = {}
	for level, id in Config.PressProducts do
		if id ~= 0 then
			robux[level] = robuxPrice["press" .. tostring(level)] or Config.PressRobux[level]
		end
	end
	Panels.showPress(playerGui, state, function(id, rarity)
		Audio.play("click")
		-- short of Coins with no fee paid yet: Roblox's own buy window for that level's fee. The server keeps the
		-- paid fee, and the button then reads "Press!".
		local fee = Config.PressFee[rarity]
		if fee and (state.coins or 0) < fee and ((state.pressPaid or {})[rarity] or 0) == 0 and robux[rarity] then
			pcall(function()
				MarketplaceService:PromptProductPurchase(player, Config.PressProducts[rarity])
			end)
			return
		end
		local ok, result = pcall(function()
			return PressSquishy:InvokeServer(id, rarity)
		end)
		if ok and type(result) == "table" and result.ok then
			Panels.close() -- out of the way: the show is at the machine
			setState(result.state)
		elseif ok and type(result) == "table" and result.error then
			toast(result.error)
		else
			toast("Something went wrong. Try again!")
		end
	end, robux)
	refresh()
end
-- a fee just paid for with Robux: draw the open press screen again so its button reads "Press!"
pressRedraw = function()
	if Panels.current() == "press" then
		showPress()
	end
end
pressModel:WaitForChild("Pad"):WaitForChild("ProximityPrompt").Triggered:Connect(function()
	if not opening and not Panels.isOpen() then
		showPress()
	end
end)

---------------------------------------------------------------- squishies on shelves

local SHELF_SCALE = 0.72 -- was 0.62 (Mac: "Maybe make the squishies a little bigger too")
local shelf = {} -- [slot part] = { obj, squash, vel }

-- Where a squishy goes on its spot and how big. In a shop cubby (the spot has a Cubby height) it floats in the
-- middle (Mac: "center them kinda like floating in the middle") and a very tall one is shrunk to fit, so no
-- head pokes into the board above. Other spots (trophy cases, the upstairs shelf) stand it on the spot.
local function shelfSpot(slot, obj)
	local cubby = slot:GetAttribute("Cubby")
	local tall = obj.height * (obj.baseScale or 1)
	if type(cubby) ~= "number" or tall <= 0 then
		return slot.CFrame, SHELF_SCALE
	end
	local scale = math.min(SHELF_SCALE, (cubby - 0.5) / tall)
	return slot.CFrame * CFrame.new(0, (cubby - tall * scale) / 2, 0), scale
end

local function fillSlot(slot)
	local old = shelf[slot]
	if old then
		Builder.destroy(old.obj)
		shelf[slot] = nil
	end
	local id, rarity = slot:GetAttribute("Squishy"), slot:GetAttribute("Rarity")
	if type(id) ~= "string" or id == "" or not Builder.has(id) or type(rarity) ~= "number" or rarity < 1 then
		return
	end
	local obj = Builder.build(id, rarity, { look = slot:GetAttribute("Look") })
	local rec = { obj = obj, squash = 0.3, vel = 0, slot = slot, moving = true }
	local at, size = shelfSpot(slot, obj)
	rec.at, rec.size = at, size
	Builder.place(obj, at, size, Vector3.new(1, 0.3, 1))
	obj.model.Parent = slot
	local click = Instance.new("ClickDetector")
	click.MaxActivationDistance = 40
	click.Parent = obj.root
	-- stars above it, seen only from close by
	local tag = Instance.new("BillboardGui")
	tag.Name = "StarTag"
	-- A label at its feet, on the front edge of the glass, like a price tag. (They used to float far above, tiny,
	-- behind the board and the neon sign: Mac "I can't see the star rating".)
	-- Small, and tucked under its feet (Mac said yes to that): at 3 studs wide and pulled toward the camera
	-- they covered the squishies.
	tag.Size = UDim2.fromScale(1.9, 0.44)
	-- measured from its full standing height: when this runs it has just been placed squashed flat, and
	-- going by that size put the label over its face
	tag.StudsOffsetWorldSpace = Vector3.new(0, -obj.height * size * (obj.baseScale or 1) / 2 - 0.24, 0)
	tag.StudsOffset = Vector3.new(0, 0, 0.3)
	tag.MaxDistance = 30
	tag.LightInfluence = 0
	tag.Adornee = obj.root
	tag.Parent = obj.root
	local plate = Ui.new("Frame", { Name = "Plate", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.Ink, BackgroundTransparency = 0.15 }, tag)
	Ui.corner(plate, 0.5)
	Ui.stroke(plate, (Config.Rarities[rarity] or Config.Rarities[1]).color, 2)
	Ui.stars(plate, rarity, { Size = UDim2.fromScale(0.9, 0.84), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	click.MouseClick:Connect(function()
		-- squish! with a burst that shows the rarity
		rec.vel = -9
		rec.moving = true
		Audio.squeak(Squishies.ById[id], nil, rarity)
		if slot:GetAttribute("Owner") == player.UserId then
			doJob("squish")
			refresh()
		end
		local puff = Instance.new("BillboardGui")
		puff.Name = "Burst"
		puff.Size = UDim2.fromScale(7, 7)
		puff.LightInfluence = 0
		puff.Adornee = obj.root
		puff.Parent = obj.root
		Ui.burst(puff, rarity, 0.2)
		if Squishies.ById[id].fire then
			Builder.fire(obj)
			Audio.play("fire")
		elseif rarity >= 5 then
			Audio.play("zap")
		end
		task.delay(0.7, function()
			puff:Destroy()
		end)
	end)
	shelf[slot] = rec
	if slot:GetAttribute("Owner") == player.UserId then
		Audio.squeak(Squishies.ById[id])
	end
end

local function watchSlot(slot)
	fillSlot(slot)
	slot:GetAttributeChangedSignal("Squishy"):Connect(function()
		fillSlot(slot)
	end)
	slot:GetAttributeChangedSignal("Rarity"):Connect(function()
		fillSlot(slot)
	end)
	slot:GetAttributeChangedSignal("Look"):Connect(function()
		fillSlot(slot)
	end)
end
for _, slot in CollectionService:GetTagged("SquishySlot") do
	watchSlot(slot)
end
CollectionService:GetInstanceAddedSignal("SquishySlot"):Connect(watchSlot)

---------------------------------------------------------------- guide arrow

local guidePart = Instance.new("Part")
guidePart.Anchored = true
guidePart.CanCollide = false
guidePart.CanQuery = false
guidePart.Transparency = 1
guidePart.Size = Vector3.new(1, 1, 1)
guidePart.Parent = workspace
local guideGui = Ui.new("BillboardGui", { Size = UDim2.fromScale(11, 5.5), AlwaysOnTop = true, Enabled = false, LightInfluence = 0 }, guidePart)
local guideText = Ui.new("TextLabel", { Size = UDim2.fromScale(1, 0.5), Text = "", TextColor3 = Color3.new(1, 1, 1) }, guideGui)
Ui.textStroke(guideText, Ui.Ink, 3)
local guideArrow = Ui.new("TextLabel", { Size = UDim2.fromScale(1, 0.5), Position = UDim2.fromScale(0, 0.5), Text = "▼", TextColor3 = Ui.Gold }, guideGui)
Ui.textStroke(guideArrow, Ui.Ink, 3)
local guideA0 = Instance.new("Attachment")
guideA0.Parent = guidePart
local guideA1 = Instance.new("Attachment")
local beam = Instance.new("Beam")
beam.Attachment0 = guideA1
beam.Attachment1 = guideA0
beam.FaceCamera = true
beam.Width0, beam.Width1 = 1.2, 1.2
beam.Color = ColorSequence.new(Ui.Gold)
beam.Transparency = NumberSequence.new(0.35)
beam.LightEmission = 1
beam.Enabled = false
beam.Parent = guidePart

local function myTent()
	return state.tent > 0 and carnival:FindFirstChild("Tent" .. tostring(state.tent)) or nil
end

-- the pad you step on to ride Capsule Drop (found once, by the title on its prompt)
local ridePadPart
local function ridePad()
	if ridePadPart and ridePadPart.Parent then
		return ridePadPart
	end
	for _, d in workspace:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.ObjectText == "CAPSULE DROP" and d.Parent and d.Parent:IsA("BasePart") then
			ridePadPart = d.Parent
			return ridePadPart
		end
	end
	return nil
end

-- One instruction at a time, four words at most.
local function guideTarget()
	if opening or Panels.isOpen() or player:GetAttribute("Riding") then
		return nil -- no arrow or line of light while you are on a ride
	end
	if state.giftGold and state.free == 0 then -- the free Gold capsule for coming back, until it is opened
		return goldBase.Position + Vector3.new(0, 19.5 * S + 3, 0), "Free Gold capsule!", Vector3.new(goldBase.Position.X, 1, goldBase.Position.Z) + (goldMachine:GetAttribute("Front") or Vector3.new(0, 0, -1)) * (5 * S + 6)
	end
	if state.free > 0 then
		return machineBase.Position + Vector3.new(0, 19.5 * S, 0), state.opened == 0 and "Drop your coin!" or "Open another!", machineBase.Position + Vector3.new(0, 1 - 3.6 * S, 5 * S + 2)
	end
	local tent = myTent()
	if state.tut == 1 and tent and tent:FindFirstChild("Shelf") then
		local p = tent.Shelf.Position
		return p + Vector3.new(0, 7, 0), "Go to your shop!", Vector3.new(p.X, 1, p.Z)
	end
	-- Something to do while the first Coins come in: the free Capsule Drop ride (Mac, 2026-12-25, "Make the
	-- fixes"). Shown once the shelf is stocked, until the first ride or until a capsule can be bought.
	if state.tut >= 2 and not state.rode and state.opened < 8 and state.coins < (state.price or Config.BasicPrice) then
		local pad = ridePad()
		if pad then
			return pad.Position + Vector3.new(0, 9, 0), "Free ride!", Vector3.new(pad.Position.X, 1, pad.Position.Z)
		end
	end
	-- the first shelf spot to buy: shown once there are Coins for it and a squishy waiting for the spot
	if state.tut >= 2 and state.spots == Config.StartSpots and state.spotPrice and state.coins >= state.spotPrice and (state.dex or 0) > state.spots and tent then
		local pad = tent:FindFirstChild("SpotPad")
		if pad then
			return pad.Position + Vector3.new(0, 7, 0), "Buy a shelf spot!", Vector3.new(pad.Position.X, 1, pad.Position.Z)
		end
	end
	-- the first-visit jobs that happen out in the world get an arrow too
	local job = jobLeft()
	local canBuy = state.coins >= (state.price or Config.BasicPrice) and job ~= focusJob
	if job == "squish" and not canBuy and tent and tent:FindFirstChild("Shelf") then
		local p = tent.Shelf.Position
		return p + Vector3.new(0, 7, 0), "Squish one!", Vector3.new(p.X, 1, p.Z)
	end
	local nextDoor = job == "peek" and not canBuy and carnival:FindFirstChild("Tent" .. tostring(state.tent % Config.TentCount + 1)) or nil
	if nextDoor and nextDoor:FindFirstChild("Shelf") then
		local p = nextDoor.Shelf.Position
		return p + Vector3.new(0, 7, 0), "Peek next door!", Vector3.new(p.X, 1, p.Z)
	end
	-- while the loop is still new: show the way back to the machine once you can afford a capsule
	if state.tut >= 2 and state.opened < 8 and state.coins >= (state.price or Config.BasicPrice) and not nearMachine then
		return machineBase.Position + Vector3.new(0, 19.5 * S, 0), "Open a capsule!", machineBase.Position + Vector3.new(0, 1 - 3.6 * S, 5 * S + 2)
	end
	return nil
end

---------------------------------------------------------------- buddies

-- Every player's buddy squishy hops along behind them. The server sets the "Buddy" attribute
-- ("id|rarity"); each client builds and moves the little models itself.
-- A buddy stands about hip high, whatever its model's size (Mac, 2026-12-25: "make them bigger like hip level
-- like a big dog irl for now"). It was half size before.
local BUDDY_HEIGHT = 2.9
local buddies = {} -- [player] = { obj, key, pos, face }
local function stepBuddy(who, dt, now)
	local key = who:GetAttribute("Buddy")
	local rec = buddies[who]
	if rec and rec.key ~= key then
		if rec.track then
			rec.track:Stop(0.3)
		end
		Builder.destroy(rec.obj)
		buddies[who] = nil
		rec = nil
	end
	local char = who.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if type(key) ~= "string" or key == "" or not root or not hum then
		if rec then
			Builder.destroy(rec.obj)
			buddies[who] = nil
		end
		return
	end
	local feet = root.Position.Y - (hum.HipHeight + root.Size.Y / 2)
	local want = (root.CFrame * CFrame.new(3.4, 0, 3.8)).Position -- a little further out now that it is bigger
	want = Vector3.new(want.X, feet, want.Z)
	if not rec then
		local id, rarity, look = string.match(key, "^(.-)|(%d)|(%d+)$")
		if not id or not Builder.has(id) then
			return
		end
		rec = { obj = Builder.build(id, tonumber(rarity), { look = tonumber(look) }), key = key, pos = want, face = root.CFrame.LookVector }
		rec.scale = math.clamp(BUDDY_HEIGHT / (rec.obj.height * (rec.obj.baseScale or 1)), 0.5, 1.3)
		rec.obj.model:SetAttribute("Scale", rec.scale)
		rec.obj.model.Name = "Buddy"
		rec.obj.model.Parent = workspace
		buddies[who] = rec
	end
	local gap = want - rec.pos
	local flat = Vector3.new(gap.X, 0, gap.Z)
	local moving = flat.Magnitude > 0.6
	if flat.Magnitude > 60 then
		rec.pos = want -- teleported or respawned
	else
		rec.pos += gap * math.min(1, dt * 5)
	end
	if moving then
		rec.face = rec.face:Lerp(flat.Unit, math.min(1, dt * 8))
	end
	local hop = moving and math.abs(math.sin(now * 9)) * 0.9 or 0
	local squash = moving and (1 + math.sin(now * 18) * 0.12) or (1 + math.sin(now * 2.2) * 0.03)
	local wide = 1 / math.sqrt(squash)
	local at = CFrame.lookAt(rec.pos + Vector3.new(0, hop, 0), rec.pos + Vector3.new(0, hop, 0) + Vector3.new(rec.face.X, 0, rec.face.Z))
	-- squishy faces look toward +Z, so turn it round to look where it is going
	Builder.place(rec.obj, at * CFrame.Angles(0, math.pi, 0), rec.scale, Vector3.new(wide, squash, wide))
end
-- The show-off pose: after a reveal the squishy floats over its owner's head for a few seconds, turning slowly,
-- while they cheer with their arms up. The server sets "ShowOff" ("id|rarity|count"); "" ends it.
local SHOW_SCALE = 0.75
local shows = {} -- [player] = { obj, key, born }
local function stepShow(who, now)
	local key = who:GetAttribute("ShowOff")
	local rec = shows[who]
	if rec and rec.key ~= key then
		if rec.track then
			rec.track:Stop(0.3)
		end
		Builder.destroy(rec.obj)
		shows[who] = nil
		rec = nil
	end
	local head = who.Character and who.Character:FindFirstChild("Head")
	if type(key) ~= "string" or key == "" or not head then
		return
	end
	if not rec then
		local id, rarity, look = string.match(key, "^(.-)|(%d)|(%d+)|")
		if not id or not Builder.has(id) then
			return
		end
		rec = { obj = Builder.build(id, tonumber(rarity), { look = tonumber(look) }), key = key, born = now }
		rec.obj.model.Name = "ShowOff"
		rec.obj.model.Parent = workspace
		shows[who] = rec
		if who == player then
			stopDance()
			local hum = who.Character:FindFirstChildOfClass("Humanoid")
			local list = hum and SHOW_EMOTES[hum.RigType]
			if list then
				local pick = math.random(1, #list - 1)
				if pick >= lastEmote then
					pick += 1 -- skip the one used last time
				end
				lastEmote = pick
				rec.track = playOnMe(list[pick], true)
			end
			-- no sound here, for anyone (Mac: "Show off silent to everyone")
		end
	end
	local age = now - rec.born
	local grow = math.clamp(age * 4, 0.15, 1)
	local at = CFrame.new(head.Position + Vector3.new(0, 2.6 + math.sin(age * 3) * 0.25, 0)) * CFrame.Angles(0, age * 1.6, 0)
	Builder.place(rec.obj, at, SHOW_SCALE * grow, Vector3.new(1, 1, 1))
end
Players.PlayerRemoving:Connect(function(who)
	if shows[who] then
		Builder.destroy(shows[who].obj)
		shows[who] = nil
	end
	if buddies[who] then
		Builder.destroy(buddies[who].obj)
		buddies[who] = nil
	end
end)
-- The feed: a short list in the top right of what everyone on the server is getting, newest on top, like a chat
-- board (Mac: "Show a list of what people are getting on the top right like a chat board"). No words: the
-- player's face, the squishy, and its stars on the rarity's colour. A line fades after a few seconds.
local FEED_ROWS, FEED_SECONDS = 4, 8
local feed = Ui.new("Frame", { Name = "Feed", Size = UDim2.fromScale(0.2, 0.36), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.985, 0.27), BackgroundTransparency = 1 }, hud)
local feedLines = {} -- newest first: { frame, obj }
local function feedLayout()
	for i, line in feedLines do
		if line.tween then
			line.tween:Cancel() -- several lines can arrive at once
		end
		line.tween = Ui.tween(line.frame, 0.2, { Position = UDim2.fromScale(0, (i - 1) * 0.25) })
	end
end
local function feedDrop(line)
	local i = table.find(feedLines, line)
	if i then
		table.remove(feedLines, i)
		Builder.destroy(line.obj)
		line.frame:Destroy()
	end
end
Remotes:WaitForChild("Feed").OnClientEvent:Connect(function(userId, id, rarity, look)
	if type(userId) ~= "number" or type(id) ~= "string" or not Builder.has(id) or type(rarity) ~= "number" or not Config.Rarities[rarity] then
		return
	end
	-- the crowd reacts: nearby players hear it, and a dragon is heard by the whole server
	local sq = Squishies.ById[id]
	local who = Players:GetPlayerByUserId(userId)
	local theirRoot = who and who.Character and who.Character:FindFirstChild("HumanoidRootPart")
	local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local near = who == player or (theirRoot and myRoot and (theirRoot.Position - myRoot.Position).Magnitude < 70)
	if sq and sq.fire then
		Audio.crowd(rarity, true)
	elseif near and not opening then
		Audio.crowd(rarity, false)
	end
	local colour = Config.Rarities[rarity].color
	local frame = Ui.new("Frame", { Name = "Line", Size = UDim2.fromScale(1, 0.22), Position = UDim2.fromScale(1.2, 0), BackgroundColor3 = Ui.Ink, BackgroundTransparency = 0.2 }, feed)
	Ui.corner(frame, 0.4)
	Ui.stroke(frame, colour, rarity >= 3 and 3 or 2)
	local face = Ui.new("ImageLabel", {
		Name = "Face", Size = UDim2.fromScale(0.84, 0.84), SizeConstraint = Enum.SizeConstraint.RelativeYY, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.03, 0.5),
		BackgroundColor3 = Color3.fromRGB(230, 225, 240), Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(userId) .. "&w=150&h=150",
	}, frame)
	Ui.corner(face, 0.5)
	local view = Ui.new("ViewportFrame", {
		Name = "Squishy", Size = UDim2.fromScale(1.05, 1.05), SizeConstraint = Enum.SizeConstraint.RelativeYY, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.27, 0.5), BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(215, 210, 225), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(0.5, -1, -0.8),
	}, frame)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(Vector3.new(1.5, 3.6, 13.5), Vector3.new(0, 2, 0))
	cam.Parent = view
	view.CurrentCamera = cam
	local obj = Builder.build(id, rarity, { plain = true, look = tonumber(look) or 1 })
	Builder.place(obj, CFrame.new(0, 0, 0), 1 / obj.baseScale)
	obj.model.Parent = view
	Ui.stars(frame, rarity, { Size = UDim2.fromScale(0.44, 0.5), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.97, 0.5) })
	local line = { frame = frame, obj = obj }
	table.insert(feedLines, 1, line)
	while #feedLines > FEED_ROWS do
		feedDrop(feedLines[#feedLines])
	end
	feedLayout()
	task.delay(FEED_SECONDS, function()
		if frame.Parent then
			Ui.tween(frame, 0.4, { Position = UDim2.new(1.2, 0, frame.Position.Y.Scale, 0) })
			task.wait(0.45)
			feedDrop(line)
			feedLayout()
		end
	end)
end)
-- A squishy won outside a capsule (the Capsule Drop grand prize): its reveal card opens by itself, once the
-- ride is over and no other card is up. (Mac: "it should just pop up")
Remotes:WaitForChild("PrizeReveal").OnClientEvent:Connect(function(info)
	if type(info) ~= "table" then
		return
	end
	for _ = 1, 100 do
		if not opening and not Panels.isOpen() and player:GetAttribute("Riding") ~= true then
			break
		end
		task.wait(0.2)
	end
	if opening then
		return
	end
	opening = true
	refresh()
	setControls(false)
	Opening.play(playerGui, info, { doneText = "Done" })
	setControls(true)
	opening = false
	refresh()
	ShowOff:FireServer()
end)
-- Dev mode: a spanner button only the game's owner gets (the server sets the "Dev" attribute and checks every
-- request). It opens a row of previews: one per star count and a dragon.
local devRow
local function devPreview(rarity, dragon)
	if opening or Panels.isOpen() then
		return
	end
	local ok, result = pcall(function()
		return Remotes:WaitForChild("DevPull"):InvokeServer(rarity, dragon)
	end)
	if not ok or type(result) ~= "table" or result.error then
		return
	end
	opening = true
	devRow.Visible = false
	refresh()
	setControls(false)
	Opening.play(playerGui, result, { doneText = "Done" })
	setControls(true)
	opening = false
	refresh()
	ShowOff:FireServer()
end
local function devSetup()
	if devRow or player:GetAttribute("Dev") ~= true then
		return
	end
	local devButton = Ui.button("TEST", Color3.fromRGB(90, 96, 120), hud, { Name = "DevButton", Size = UDim2.fromScale(0.1, 0.085), AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(0.315, 0.955) }) -- left of the capsule button; the Odds button is on its right
	devRow = Ui.new("Frame", { Name = "DevRow", Size = UDim2.fromScale(0.72, 0.1), SizeConstraint = Enum.SizeConstraint.RelativeYY, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.79), BackgroundColor3 = Ui.Ink, BackgroundTransparency = 0.2, Visible = false }, hud)
	Ui.corner(devRow, 0.4)
	-- says what it is: Mac took the bare spanner for a settings menu
	Ui.new("TextLabel", { Name = "DevTitle", Size = UDim2.fromScale(1, 0.5), Position = UDim2.fromScale(0, -0.58), Text = "Only you see this. Tap to test a reveal. Nothing is saved.", TextColor3 = Color3.new(1, 1, 1) }, devRow)
	-- one button per level of the ladder (1 to 5 stars, then Glow's shining star), and the dragons
	local levels = #Config.Rarities
	for i = 1, levels + 1 do
		local b = Ui.new("TextButton", {
			Name = "Dev_" .. tostring(i), Size = UDim2.fromScale(0.125, 0.8), Position = UDim2.fromScale(0.015 + (i - 1) * 0.14, 0.1),
			Text = i > levels and "🐉" or i == levels and "★" or tostring(i) .. "★", TextColor3 = Ui.Ink, BackgroundColor3 = i > levels and Color3.fromRGB(255, 140, 90) or Config.Rarities[i].color,
		}, devRow)
		Ui.corner(b, 0.3)
		b.MouseButton1Click:Connect(function()
			devPreview(math.min(i, levels), i > levels)
		end)
	end
	devButton.MouseButton1Click:Connect(function()
		devRow.Visible = not devRow.Visible
	end)
end
player:GetAttributeChangedSignal("Dev"):Connect(devSetup)
devSetup()
local lastStock = 0

---------------------------------------------------------------- every frame

local wheel = carnival:FindFirstChild("FerrisWheel") and carnival.FerrisWheel:FindFirstChild("Wheel")
local turnWheel, wheelHome
if wheel then
	turnWheel, wheelHome = rig(wheel)
end
local slow = 0
local clock = 0

---------------------------------------------------------------- things that move in tents

-- The helper squishy, the customers and the rooftop carousel (TentDecor: tent pads). The server builds each
-- one standing still in a folder tagged "TentMover"; here every part is carried along with the folder's Root.
-- Only the ones near you move, so a full plaza stays cheap on a phone.
local movers = {} -- [folder] = { root, home, kind, seed, start, parts = { { part, offset from the root } } }
local function addMover(folder)
	task.delay(1, function() -- its parts arrive just after the tag does
		local root = folder:FindFirstChild("Root")
		local home = folder:GetAttribute("Home")
		if not root or typeof(home) ~= "CFrame" or movers[folder] then
			return
		end
		local rec = { root = root, home = home, kind = folder:GetAttribute("Kind"), seed = folder:GetAttribute("Seed") or 0, start = root.CFrame, parts = {} }
		for _, p in folder:GetChildren() do
			if p:IsA("BasePart") and p ~= root then
				table.insert(rec.parts, { p, root.CFrame:ToObjectSpace(p.CFrame) })
			end
		end
		movers[folder] = rec
	end)
end
for _, folder in CollectionService:GetTagged("TentMover") do
	addMover(folder)
end
CollectionService:GetInstanceAddedSignal("TentMover"):Connect(addMover)

local HELPER_PATH = { Vector3.new(-5, 0.4, -4.5), Vector3.new(5, 0.4, -4.5), Vector3.new(5, 0.4, -0.5), Vector3.new(-5, 0.4, -0.5) }
-- where a mover's Root is at time t, or nil while it is out of sight
local function moverAt(rec, t)
	if rec.kind == "spin" then
		return rec.start * CFrame.Angles(0, t * 0.35, 0)
	elseif rec.kind == "helper" then
		-- round and round the floor at a waddle
		local lap = 0
		for i, p in HELPER_PATH do
			lap += (HELPER_PATH[i % #HELPER_PATH + 1] - p).Magnitude
		end
		local s = (t * 2.2) % lap
		for i, p in HELPER_PATH do
			local q = HELPER_PATH[i % #HELPER_PATH + 1]
			local long = (q - p).Magnitude
			if s <= long then
				local at = p:Lerp(q, s / long) + Vector3.new(0, math.abs(math.sin(t * 7)) * 0.12, 0)
				return rec.home * CFrame.lookAt(at, at + (q - p)) * CFrame.Angles(0, 0, math.sin(t * 7) * 0.1)
			end
			s -= long
		end
		return nil
	elseif rec.kind == "customer" then
		-- in from the plaza, a look at the shelf, and out again
		local u = (t + rec.seed * 11) % 26
		local door = Vector3.new(rec.seed == 1 and -2 or 2, 0, -19)
		local stand = Vector3.new(rec.seed == 1 and -4 or 3, 0.4, 0.8)
		local step = Vector3.new(0, math.abs(math.sin(t * 9)) * 0.14, 0)
		if u < 8 then
			local at = door:Lerp(stand, u / 8) + step
			return rec.home * CFrame.lookAt(at, at + (stand - door) * Vector3.new(1, 0, 1))
		elseif u < 14 then
			local at = stand + Vector3.new(0, math.abs(math.sin(t * 3)) * 0.08, 0)
			return rec.home * CFrame.lookAt(at, at + Vector3.new(0, 0, 1))
		elseif u < 22 then
			local at = stand:Lerp(door, (u - 14) / 8) + step
			return rec.home * CFrame.lookAt(at, at + (door - stand) * Vector3.new(1, 0, 1))
		end
		return rec.home * CFrame.new(0, -60, 0) -- away for a moment
	end
	return nil
end
local function stepMovers(t)
	local cam = workspace.CurrentCamera
	local eye = cam and cam.CFrame.Position
	for folder, rec in movers do
		if rec.root.Parent == nil or folder.Parent == nil then
			movers[folder] = nil
		elseif eye and (rec.home.Position - eye).Magnitude < 110 then
			local cf = moverAt(rec, t)
			if cf then
				for _, row in rec.parts do
					row[1].CFrame = cf * row[2]
				end
			end
		end
	end
end

RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 0.1)
	clock += dt

	if danceTrack then
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not hum or hum.MoveDirection.Magnitude > 0.1 then
			stopDance()
		end
	end
	for _, who in Players:GetPlayers() do
		stepBuddy(who, dt, clock)
		stepShow(who, clock)
	end
	stepMovers(clock)

	-- squishies settle and bounce on their shelves
	for slot, rec in shelf do
		local animated = rec.obj.rarity >= 4
		if rec.moving then
			rec.vel += (1 - rec.squash) * 220 * dt
			rec.vel *= math.max(0, 1 - 8 * dt)
			rec.squash = math.clamp(rec.squash + rec.vel * dt, 0.3, 1.5)
			local wide = 1 / math.sqrt(rec.squash)
			Builder.place(rec.obj, rec.at, rec.size, Vector3.new(wide, rec.squash, wide))
			if math.abs(rec.vel) < 0.02 and math.abs(1 - rec.squash) < 0.005 then
				rec.moving = false
				Builder.place(rec.obj, rec.at, rec.size)
			end
		end
		if animated then
			Builder.animate(rec.obj, clock)
		end
	end

	-- capsules jump around in the dome while the crank turns
	if os.clock() < rattleUntil then
		for b, home in ballHome do
			b.CFrame = home + Vector3.new(math.random() - 0.5, math.random() * 0.9, math.random() - 0.5) * (0.7 * S)
		end
	elseif rattleUntil ~= 0 then
		rattleUntil = 0
		for b, home in ballHome do
			b.CFrame = home
		end
	end

	-- bulbs chase around the machine
	local step = math.floor(clock * chaseSpeed)
	for i, b in bulbs do
		local on = (i + step) % 3 ~= 0
		b.Color = on and bulbColour[b] or bulbColour[b]:Lerp(Color3.new(0, 0, 0), 0.6)
	end

	-- guide arrow bobs over the next thing to do, with a line of light leading there
	local at, text, ground = guideTarget()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if at then
		guidePart.Position = at + Vector3.new(0, math.sin(clock * 4) * 0.8, 0)
		guideText.Text = text
		guideGui.Enabled = true
		if hrp and ground then
			if guideA1.Parent ~= hrp then
				-- a respawn destroys the old attachment along with the old character
				guideA1 = Instance.new("Attachment")
				guideA1.Parent = hrp
				beam.Attachment0 = guideA1
			end
			guideA0.WorldPosition = ground
			beam.Enabled = (hrp.Position - ground).Magnitude > 14
		else
			beam.Enabled = false
		end
	else
		guideGui.Enabled = false
		beam.Enabled = false
	end

	-- a few slower jobs, ten times a second
	slow += dt
	if slow >= 0.1 then
		slow = 0
		if turnWheel then
			turnWheel(wheelHome * CFrame.Angles(clock * 0.06, 0, 0))
		end
		-- job: peek into the tent next door
		if hrp and jobLeft() == "peek" then
			local nextDoor = carnival:FindFirstChild("Tent" .. tostring(state.tent % Config.TentCount + 1))
			local theirShelf = nextDoor and nextDoor:FindFirstChild("Shelf")
			if theirShelf and (hrp.Position - theirShelf.Position).Magnitude <= 15 then
				doJob("peek")
				refresh()
			end
		end
		-- the button for the job in hand gently pulses
		local pulse = 1 + math.sin(clock * 7) * 0.08
		local job = jobLeft()
		dexButton.Size = UDim2.fromScale(0.13 * (job == "buddy" and pulse or 1), 0.1 * (job == "buddy" and pulse or 1))
		emojiButton.Size = UDim2.fromScale(0.1 * (job == "emoji" and pulse or 1), 0.1 * (job == "emoji" and pulse or 1))
		-- walking into your tent with new squishies puts them on the shelf
		local mine = myTent()
		local shelfPart = mine and mine:FindFirstChild("Shelf")
		if hrp and shelfPart and state.unstocked > 0 and not opening and (hrp.Position - shelfPart.Position).Magnitude <= 16 and os.clock() - lastStock > 1.5 then
			lastStock = os.clock()
			StockShelf:FireServer()
		end
		if clock > 3 then
			maybeWelcome()
			maybeDaily()
			maybeGoal()
		end
		local near = hrp ~= nil and (hrp.Position - machineBase.Position).Magnitude <= Config.MachineRange - 2 and inFront(machine, machineBase, hrp.Position)
		local atGold = hrp ~= nil and (hrp.Position - goldBase.Position).Magnitude <= Config.GoldRange and inFront(goldMachine, goldBase, hrp.Position)
		if near ~= nearMachine or atGold ~= nearGold then
			nearMachine = near
			nearGold = atGold
			refresh()
		end
		if action.Visible and state.free > 0 then
			local s = 1 + math.sin(clock * 6) * 0.04
			action.Size = UDim2.fromScale(0.34 * s, 0.13 * s)
		end
	end
end)

---------------------------------------------------------------- messages from the server

Remotes:WaitForChild("StateChanged").OnClientEvent:Connect(setState)

Remotes:WaitForChild("Toast").OnClientEvent:Connect(function(text, rarity, kind)
	if kind == "no" then
		-- a "you can't" message: red words and a dull thunk, never the happy bell a purchase rings (Mac: "The
		-- bell dings like when I was able to buy it")
		toast(text, Color3.fromRGB(255, 110, 120))
		Audio.play("thunk")
		return
	end
	toast(text, rarity and Config.Rarities[rarity] and Config.Rarities[rarity].color or nil)
	Audio.play("bell")
end)

-- Coins pop out of your shelf
Remotes:WaitForChild("CoinPop").OnClientEvent:Connect(function(amount)
	local tent = myTent()
	local shelfPart = tent and tent:FindFirstChild("Shelf")
	if not shelfPart then
		return
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp or (hrp.Position - shelfPart.Position).Magnitude > 70 then
		return
	end
	Audio.play("jingle")
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.Position = shelfPart.Position + Vector3.new(0, 3, 0)
	anchor.Parent = workspace
	local bb = Ui.new("BillboardGui", { Size = UDim2.fromScale(7, 2.4), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 80 }, anchor)
	local label = Ui.new("TextLabel", { Size = UDim2.fromScale(1, 1), Text = "+" .. commas(amount) .. " Coins", TextColor3 = Ui.Gold }, bb)
	Ui.textStroke(label, Ui.Ink, 3)
	Ui.tween(anchor, 1.3, { Position = anchor.Position + Vector3.new(0, 5, 0) })
	task.delay(1.4, function()
		anchor:Destroy()
	end)
end)

-- After the first shelf is stocked the Dex opens by itself, once.
Remotes:WaitForChild("ShowDex").OnClientEvent:Connect(function()
	task.wait(1.2)
	while opening do
		task.wait(0.2)
	end
	Audio.play("chime")
	showDex()
	refresh()
end)

---------------------------------------------------------------- capsule rides: lean buttons
-- While you are the ball on Capsule Drop or Capsule Spin, two arrow buttons (or A/D and the arrow keys)
-- lean your capsule left or right. The server does the pushing.
do
	local UserInputService = game:GetService("UserInputService")
	local Ride = Remotes:WaitForChild("Ride")
	local RideLean = Remotes:WaitForChild("RideLean")
	local held = { left = false, right = false }
	local riding = false
	local buttons = {}
	local function send()
		RideLean:FireServer((held.right and 1 or 0) - (held.left and 1 or 0))
	end
	for side, x in { left = 0.39, right = 0.61 } do
		local b = Ui.button(side == "left" and "◀" or "▶", Ui.Gold, hud, { Name = "Lean" .. side, Size = UDim2.fromScale(0.17, 0.17), SizeConstraint = Enum.SizeConstraint.RelativeYY, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(x, 0.8), Visible = false })
		buttons[side] = b
		local function set(on)
			if held[side] ~= on then
				held[side] = on
				send()
			end
		end
		b.MouseButton1Down:Connect(function()
			set(true)
		end)
		b.MouseButton1Up:Connect(function()
			set(false)
		end)
		b.MouseLeave:Connect(function()
			set(false)
		end)
	end
	-- the Drop button, shown while your capsule waits along the top of Capsule Drop
	local RideDrop = Remotes:WaitForChild("RideDrop")
	local dropButton = Ui.button("▼", Ui.Pink, hud, { Name = "LeanDrop", Size = UDim2.fromScale(0.17, 0.17), SizeConstraint = Enum.SizeConstraint.RelativeYY, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.8), Visible = false })
	dropButton.MouseButton1Click:Connect(function()
		dropButton.Visible = false
		RideDrop:FireServer()
	end)
	-- the cheer button: shown to everyone else while a player flies out of a cannon across the plaza
	local RideCheer = Remotes:WaitForChild("RideCheer")
	local cheerButton = Ui.button("👏", Ui.Pink, hud, { Name = "RideCheer", Size = UDim2.fromScale(0.17, 0.17), SizeConstraint = Enum.SizeConstraint.RelativeYY, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.8), Visible = false })
	local cheerShown = 0
	cheerButton.MouseButton1Click:Connect(function()
		cheerButton.Visible = false
		RideCheer:FireServer()
	end)
	Remotes:WaitForChild("RideFly").OnClientEvent:Connect(function(flyer, seconds)
		if flyer == Players.LocalPlayer or riding then
			return
		end
		cheerShown += 1
		local mine = cheerShown
		cheerButton.Visible = true
		task.delay(seconds + 0.8, function()
			if cheerShown == mine then
				cheerButton.Visible = false
			end
		end)
	end)
	-- a won ride effect: a small label at the top with its name and the time left (Mac: "labeled with a
	-- timer to notify the player of the lasting effect"). Kept small; gone when the time is up.
	local prizeLabel = Ui.new("TextLabel", { Name = "RidePrize", Size = UDim2.fromScale(0.26, 0.04), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.108), Text = "", TextColor3 = Color3.new(1, 1, 1), Visible = false }, hud)
	Ui.textStroke(prizeLabel, Ui.Ink, 2)
	local prizeRun = 0
	Remotes:WaitForChild("RidePrize").OnClientEvent:Connect(function(label, seconds)
		prizeRun += 1
		local mine = prizeRun
		local char = player.Character
		local ends = os.clock() + seconds
		prizeLabel.Visible = true
		while prizeRun == mine and os.clock() < ends and player.Character == char do
			local left = math.ceil(ends - os.clock())
			prizeLabel.Text = string.format("%s  %d:%02d", label, left // 60, left % 60)
			task.wait(0.25)
		end
		if prizeRun == mine then
			prizeLabel.Visible = false
		end
	end)
	local KEYS = { [Enum.KeyCode.A] = "left", [Enum.KeyCode.Left] = "left", [Enum.KeyCode.D] = "right", [Enum.KeyCode.Right] = "right" }
	local function key(input, on)
		local side = KEYS[input.KeyCode]
		if side and riding and held[side] ~= on then
			held[side] = on
			send()
		end
	end
	UserInputService.InputBegan:Connect(function(input)
		key(input, true)
	end)
	UserInputService.InputEnded:Connect(function(input)
		key(input, false)
	end)
	-- While you fall through the pegs the camera stands out in front of the board and looks at your capsule,
	-- so you can see the pegs and the other players. (Left alone, Roblox's camera sat close and tilted.)
	local RunService = game:GetService("RunService")
	local watch, normal
	RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		if riding and watch and watch.Parent and normal then
			local p = watch.Position
			cam.CameraType = Enum.CameraType.Scriptable
			-- (Mac: "zoom out a little bit more") 30 back near the ground, which is as far as the tents behind the
			-- camera allow, and up to 42 once the capsule is high enough to see over them. It was 24.
			local back = 30 + 12 * math.clamp((p.Y - 40) / 20, 0, 1)
			cam.CFrame = CFrame.lookAt(p + normal * back + Vector3.new(0, 3, 0), p)
		elseif cam.CameraType == Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Custom
		end
	end)
	Ride.OnClientEvent:Connect(function(on, capsule, out, picking)
		riding = on == true
		player:SetAttribute("Riding", riding)
		dropButton.Visible = riding and picking == true
		watch, normal = nil, nil
		if riding and typeof(capsule) == "Instance" and typeof(out) == "Vector3" then
			watch, normal = capsule, out
		end
		if not riding then
			held.left, held.right = false, false
		end
		for _, b in buttons do
			b.Visible = riding
		end
		-- the ride is over: stand where the server says (the phone moves its own player most reliably)
		if not riding and typeof(capsule) == "CFrame" then
			local char = Players.LocalPlayer.Character
			if char then
				char:PivotTo(capsule)
			end
		end
	end)
end

---------------------------------------------------------------- start

Audio.preload()
Audio.startMusic()
setState(GetState:InvokeServer())
-- the Dex and Odds windows change which buttons show; keep them in step
task.spawn(function()
	local was = false
	while true do
		task.wait(0.25)
		local now = Panels.isOpen()
		if now ~= was then
			was = now
			refresh()
		end
	end
end)

-- The Capsule Drop gate: its bulbs chase round the name board and its two searchlight beams sweep the sky, so
-- the ride is easy to find from anywhere in the plaza. Run here, on each phone, so the server sends nothing.
task.spawn(function()
	local rides = workspace:WaitForChild("Carnival"):WaitForChild("Rides", 30)
	local folder = rides and rides:WaitForChild("GateBulbs", 30)
	if not folder then
		return
	end
	local list = folder:GetChildren()
	table.sort(list, function(a, b)
		return (a:GetAttribute("Order") or 0) < (b:GetAttribute("Order") or 0)
	end)
	local lit = {}
	for _, b in list do
		lit[b] = b.Color
	end
	local beams = {}
	for _, d in rides:GetChildren() do
		if d.Name == "Searchlight" and typeof(d:GetAttribute("Base")) == "CFrame" then
			table.insert(beams, d)
		end
	end
	local step = -1
	game:GetService("RunService").Heartbeat:Connect(function()
		local t = os.clock()
		local s = math.floor(t * 6)
		if s ~= step then -- every third bulb lit, moving one place six times a second
			step = s
			for i, b in list do
				local on = (i - s) % 3 == 0
				b.Material = on and Enum.Material.Neon or Enum.Material.SmoothPlastic
				b.Color = on and lit[b] or lit[b]:Lerp(Color3.new(0, 0, 0), 0.4)
			end
		end
		for _, beam in beams do
			local side = beam:GetAttribute("Side") or 1
			local swing = math.rad(-side * 16 + 26 * math.sin(t * 0.6 + side)) -- left and right, across the sky
			local nod = math.rad(10 * math.sin(t * 0.43 + side * 2)) -- a little toward and away from the plaza
			beam.CFrame = beam:GetAttribute("Base") * CFrame.Angles(nod, 0, swing) * CFrame.new(0, beam.Size.X / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
		end
	end)
end)
