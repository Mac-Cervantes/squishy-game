---------------------------------------------------------------- the play-through
local function check(ok, what)
	if ok then
		print("ok  ", what)
	else
		fail(what)
	end
end

-- the same tree default.project.json builds
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = new("Folder")
Shared.Name = "Shared"
Shared.Parent = ReplicatedStorage
local ServerScriptService = game:GetService("ServerScriptService")
local Server = new("Folder")
Server.Name = "Server"
Server.Parent = ServerScriptService
local Players = game:GetService("Players")
local mainServer, mainClient
local clientFolder = new("Folder")
clientFolder.Name = "Client"
for key in SOURCES do
	local kind, file = string.match(key, "^(%w+)/(.+)%.lua$")
	if kind == "shared" then
		addScript("ModuleScript", key, file, Shared)
	elseif kind == "server" then
		if string.find(file, "%.server$") then
			mainServer = addScript("Script", key, (string.gsub(file, "%.server$", "")), Server)
		else
			addScript("ModuleScript", key, file, Server)
		end
	elseif kind == "client" then
		if string.find(file, "%.client$") then
			mainClient = addScript("LocalScript", key, (string.gsub(file, "%.client$", "")), clientFolder)
		else
			addScript("ModuleScript", key, file, clientFolder)
		end
	end
end

print("== server starts")
-- the play-through runs in the Christmas season whatever day it is run (2026-12-20 18:00 UTC)
local SEASON_NOW = 1797789600
do
	local S0 = envFor(mainServer).require(Shared:FindFirstChild("Squishies"))
	local realClock = S0.clock
	check(type(realClock()) == "number" and realClock() > 1.7e9, "the season clock reads the server's time")
	S0.clock = function() return SEASON_NOW end
end
runScript(mainServer)
pump(0.5)
local carnival = workspace:FindFirstChild("Carnival")
check(carnival ~= nil, "the carnival is built")
check(ReplicatedStorage:FindFirstChild("Remotes") ~= nil, "remotes exist")

local function makePlayer(id, name)
	local p = new("Player")
	p._props.Name = name
	p._props.DisplayName = name
	p._props.UserId = id
	local char = new("Model")
	char._props.Name = name
	local hrp = new("Part")
	hrp._props.Name = "HumanoidRootPart"
	hrp._props.CFrame = CFrame.new(0, 3.6, 15)
	hrp.Parent = char
	local head = new("Part")
	head._props.Name = "Head"
	head.Parent = char
	local hum = new("Humanoid")
	hum._props.Name = "Humanoid"
	hum.Parent = char
	new("Animator", hum)
	char.Parent = workspace
	p._props.Character = char
	local gui = new("PlayerGui")
	gui._props.Name = "PlayerGui"
	gui.Parent = p
	local ps = new("PlayerScripts")
	ps._props.Name = "PlayerScripts"
	ps.Parent = p
	-- Roblox puts its own PlayerModule here; this one just counts the calls
	SOURCES["test/PlayerModule.lua"] = "return { GetControls = function() return { Enable = function() CONTROLS = true end, Disable = function() CONTROLS = false end } end }"
	addScript("ModuleScript", "test/PlayerModule.lua", "PlayerModule", ps)
	p.Parent = Players
	Players.PlayerAdded:Fire(p)
	return p, hrp
end

game._props.CreatorType = Enum.CreatorType.User
game._props.CreatorId = 101 -- the tester owns the game, so dev mode can be tried
print("== a new player joins")
local me, hrp = makePlayer(101, "Tester")
LOCAL = me
Players._props.LocalPlayer = me
clientFolder.Parent = me.PlayerScripts
pump(0.5)
runScript(mainClient)
pump(2)

local gui = me.PlayerGui
local hud = gui:FindFirstChild("Hud")
check(hud ~= nil, "the screen buttons are built")
local function find(root, pred)
	for _, d in root:GetDescendants() do
		if pred(d) then return d end
	end
	return nil
end
local function textOf(d) return d._props.Text end
local function button(root, pattern)
	return find(root, function(d) return d.ClassName == "TextButton" and type(textOf(d)) == "string" and string.find(textOf(d), pattern) ~= nil end)
end
local action = button(hud, "Drop your coin")
check(action ~= nil and action.Visible == true, "a new player sees the Drop your coin button at once")
GUISHOT("1-arrive", gui)
local tent = find(carnival, function(d) return d.ClassName == "Model" and d:GetAttribute("Owner") == 101 end)
check(tent ~= nil, "the player got a tent shop")

local GetState = ReplicatedStorage.Remotes.GetState
local function state()
	local out
	task.spawn(function() out = GetState:InvokeServer() end)
	return out
end

local seen = {}
local function openOne(label, pick)
	local before = PRE_STATE or state()
	PRE_STATE = nil
	local b = find(hud, function(d) return d.ClassName == "TextButton" and d.Visible and d.AnchorPoint and d.AnchorPoint.Y == 1 and d.AnchorPoint.X == 0.5 end)
	if not pick then
		check(b ~= nil, label .. ": the capsule button is showing (" .. tostring(b and textOf(b)) .. ")")
		b.MouseButton1Click:Fire()
	end
	pump(3.2)
	local opening = gui:FindFirstChild("Opening")
	check(opening ~= nil and opening.Enabled == true, label .. ": the full-screen opening is up within 3.2 s")
	local tap = find(opening, function(d) return d.ClassName == "TextButton" and textOf(d) == "" end)
	pump(0.8)
	for i = 1, 3 do
		tap.MouseButton1Down:Fire()
		pump(0.3)
		if i == 2 then GUISHOT("2-shake-" .. label, gui) end
	end
	pump(0.45)
	GUISHOT("3-pop-" .. label, gui)
	pump(3.05) -- long enough for a Legendary's drum roll
	local card = find(opening, function(d) return d.ClassName == "Frame" and d.Visible and #d:GetChildren() > 5 and d:FindFirstChildOfClass("UIListLayout") end)
	check(card ~= nil, label .. ": the reveal card is showing")
	local lines = {}
	for _, d in card:GetDescendants() do
		if (d.ClassName == "TextLabel" or d.ClassName == "TextButton") then table.insert(lines, textOf(d)) end
	end
	print("      card: " .. table.concat(lines, " | "))
	GUISHOT("4-card-" .. label, gui)
	local after = state()
	check(after.opened == before.opened + 1, label .. ": the server counted one capsule")
	-- squish it
	local view = find(opening, function(d) return d.ClassName == "ViewportFrame" end)
	view.InputBegan:Fire({ UserInputType = Enum.UserInputType.Touch })
	pump(0.4)
	view.InputEnded:Fire({ UserInputType = Enum.UserInputType.Touch })
	pump(0.6)
	return opening, card, after
end

print("== the three free capsules")
local opening, card, s = openOne("capsule 1")
check(s.free == 2 and s.coins == 0, "capsule 1 was free")
local firstId
for id, row in s.inv do firstId = id check(row[3] == 1, "the first squishy is a Rare (" .. id .. ")") end
check(firstId == "Bunny" or firstId == "Octopus" or firstId == "Whale", "the first squishy is one of the three starters")
button(card, "Open another").MouseButton1Click:Fire()
;(function() -- Mac, 2026-12-25: "have the screen go to the next capsule right away" (no coin and crank again)
	PRE_STATE = state()
	pump(0.6)
	local tapLabel = find(opening, function(d) return d.ClassName == "TextLabel" and d.Visible and textOf(d) == "TAP!" end)
	check(opening.Enabled == true and tapLabel ~= nil and state().opened == 2, "Open another puts the next capsule on screen within 0.6 s")
end)()
opening, card, s = openOne("capsule 2", true)
do -- shown while capsule 2 was opening, and put away again by now ("" and not nil means it was set)
	local k = me:GetAttribute("ShowOff")
	check(k == "" or (type(k) == "string" and string.sub(k, 1, #firstId + 1) == firstId .. "|"), "Open another held the squishy you just got over your head (" .. tostring(k) .. ")")
end
button(card, "Open another").MouseButton1Click:Fire()
opening, card, s = openOne("capsule 3", true)
check(s.free == 0 and s.tut == 1, "after three capsules the game sends you to your shop")
check(button(card, "Open another") == nil, "no Open another button with 0 Coins")
local done = button(card, "Go to my shop") or button(card, "Done")
done.MouseButton1Click:Fire()
pump(1)
check(opening.Enabled == false, "the opening closes")
local guide = find(workspace, function(d) return d.ClassName == "BillboardGui" and d.Enabled and d:FindFirstChildOfClass("TextLabel") and string.find(textOf(d:FindFirstChildOfClass("TextLabel")), "shop") ~= nil end)
check(guide ~= nil, "the guide arrow now points at your shop")

print("== stocking the shelf")
local shelf = tent:FindFirstChild("Shelf")
hrp._props.CFrame = CFrame.new(shelf.Position + Vector3.new(0, 0, 0))
pump(1)
local prompt = shelf:FindFirstChildOfClass("ProximityPrompt")
check(prompt.Enabled == false, "no button to press: walking into your tent stocks the shelf")
pump(0.5)
local filled = 0
for _, d in tent:GetDescendants() do
	if d._props.Name == "Slot" and d:GetAttribute("Squishy") ~= "" then
		filled += 1
		check(d:FindFirstChildOfClass("Model") ~= nil, "a squishy model stands on the shelf (" .. d:GetAttribute("Squishy") .. ")")
		local click = find(d, function(x) return x.ClassName == "ClickDetector" end)
		click.MouseClick:Fire(me)
	end
end
check(filled >= 1 and filled <= 3, "the shelf shows the squishies (" .. filled .. ")")
pump(2.5)
local panels = gui:FindFirstChild("Panels")
check(panels ~= nil and panels.Enabled == true, "the Dex opens by itself after the first stocking")
do
	local mine = {}
	for _, line in FUNNEL_LOG do
		if string.sub(line, 1, 4) == "101:" then table.insert(mine, line) end
	end
	local got = table.concat(mine, " ")
	check(got == "101:1:Joined 101:2:Capsule 1 101:3:Capsule 2 101:4:Capsule 3 101:5:Shelf stocked", "the first five funnel steps were sent once each, in order (" .. got .. ")")
end
local views = 0
for _, d in panels:GetDescendants() do if d.ClassName == "ViewportFrame" then views += 1 end end
check(views == 41, "the Dex shows all 41 squishies (" .. views .. ")")
GUISHOT("5-dex", gui)
button(panels, "^X$").MouseButton1Click:Fire()
pump(0.5)
check(panels.Enabled == false, "the Dex closes")

print("== daily prizes")
do
	local d = modules[Server:FindFirstChild("Data")].value.get(me)
	check(state().cal == 1 and (d.cal or 0) == 0, "a new player has day 1 of the Daily Prizes waiting")
	pump(4)
	local tiles = {}
	for i = 1, 7 do tiles[i] = find(panels, function(c) return c._props.Name == "Day_" .. i end) end
	local collect = find(panels, function(c) return c.ClassName == "TextButton" and c._props.Name == "Collect" end)
	check(panels.Enabled and #tiles == 7 and collect ~= nil, "the Daily Prizes card pops up by itself once the free capsules are done, with seven days")
	local head = tiles[1] and find(tiles[1], function(c) return c._props.Name == "Head" end)
	local head2 = tiles[2] and find(tiles[2], function(c) return c._props.Name == "Head" end)
	check(head and textOf(head) == "Today" and head2 and textOf(head2) == "Tomorrow", "day 1 says Today and day 2 says Tomorrow")
	check(tiles[1] and find(tiles[1], function(c) return c._props.Name == "Tick" end) ~= nil and tiles[3] and find(tiles[3], function(c) return c._props.Name == "Lock" end) ~= nil, "today has a tick, later days a padlock")
	GUISHOT("7-daily", gui)
	local before = d.coins
	collect.MouseButton1Click:Fire()
	pump(0.5)
	check(panels.Enabled == false and d.coins >= before + 50 and d.coins < before + 90 and d.cal == 1 and state().cal == 0, "Collect gives 50 Coins and nothing more today (" .. before .. " -> " .. d.coins .. ")")
	ReplicatedStorage.Remotes.CollectDaily.OnServerEvent:Fire(me)
	check(d.cal == 1, "asking again the same day gives nothing")
	pump(4)
	check(panels.Enabled == false, "the card shows once a visit")
end

print("== shelf spots and goals")
do -- Mac, 2026-12-27: a shelf starts with three spots and a green pad sells the rest; a next-goal line with prizes
	local C = modules[Shared:FindFirstChild("Config")].value
	local d = modules[Server:FindFirstChild("Data")].value.get(me)
	local pad = tent:FindFirstChild("SpotPad")
	local function tagsOn()
		local n = 0
		for _, x in tent:GetDescendants() do
			if x._props.Name == "SpotTag" and x:FindFirstChild("Tag").Enabled then n += 1 end
		end
		return n
	end
	check(C.spotPrice(3) == 40 and C.spotPrice(7) == 400 and C.spotPrice(8) == nil, "shelf spots 4 to 8 cost 40, 80, 150, 250 and 400 Coins")
	check(d.spots == 3 and state().spots == 3 and state().spotPrice == 40, "a new player's shelf has three spots and the next costs 40 Coins")
	check(tagsOn() == 5 and pad ~= nil and pad.Transparency < 1 and pad.CanTouch == true and pad:FindFirstChild("Tag").Enabled == true, "five cubbies show a price tag and the green pad is out (" .. tagsOn() .. ")")
	local padName = find(pad, function(x) return x._props.Name == "Name" end)
	check(padName ~= nil and textOf(padName) == "Shelf spot 4", "the pad's tag says Shelf spot 4")
	local keep = d.coins
	d.coins = 30
	pad.Touched:Fire(hrp)
	check(d.spots == 3 and d.coins == 30, "stepping on the pad with too few Coins buys nothing")
	NOW += 2
	d.coins = 45
	local other = find(carnival, function(x) return x.ClassName == "Model" and x ~= tent and x:FindFirstChild("SpotPad") ~= nil end)
	other:FindFirstChild("SpotPad").Touched:Fire(hrp)
	check(d.spots == 3 and d.coins == 45, "a pad in someone else's tent sells nothing")
	pad.Touched:Fire(hrp)
	check(d.spots == 4 and d.coins == 5 and state().spotPrice == 80, "stepping on the pad with 45 Coins opens spot 4 for 40")
	do local e = ECONOMY_LOG[#ECONOMY_LOG] check(e ~= nil and e.flow == "Sink" and e.amount == 40 and e.sku == "Shelf spot", "the shelf spot was reported as 40 Coins spent") end
	check(tagsOn() == 4 and textOf(padName) == "Shelf spot 5", "one tag fewer, and the pad now sells spot 5")
	pad.Touched:Fire(hrp)
	check(d.spots == 4, "a second step straight away buys nothing")
	d.spots = 8
	NOW += 2
	pad.Touched:Fire(hrp)
	check(d.spots == 8, "there is no ninth spot")
	d.spots = 4
	d.coins = keep
	-- goals
	local pill = find(hud, function(x) return x._props.Name == "Goal" end)
	ReplicatedStorage.Remotes.StateChanged:FireClient(me, state())
	pump(0.5)
	local pillText = find(pill, function(x) return x._props.Name == "Text" end)
	check(pill ~= nil and pill.Visible == true and textOf(pillText) == "Find 5 different" and textOf(find(pill, function(x) return x._props.Name == "Prize" end)) == "100 Coins", "the next goal line shows Find 5 different and its 100 Coin prize")
	GUISHOT("8-goal-line", gui)
	ReplicatedStorage.Remotes.CollectGoal.OnServerEvent:Fire(me)
	check((d.goal or 0) == 0, "a goal not reached gives nothing")
	local added = {}
	for _, id in { "Carrot", "Strawberry", "Donut", "Cupcake", "Lollipop" } do
		if not d.inv[id] then
			d.inv[id] = { 1, 0, 0, 0, 0, 0 }
			table.insert(added, id)
		end
	end
	ReplicatedStorage.Remotes.StateChanged:FireClient(me, state(), true)
	pump(5)
	local collect = find(panels, function(c) return c.ClassName == "TextButton" and c._props.Name == "Collect" end)
	local reached = find(panels, function(c) return c._props.Name == "Reached" end)
	check(panels.Enabled and collect ~= nil and reached ~= nil and textOf(reached) == "5 different squishies", "the prize card opens by itself when the goal is reached")
	GUISHOT("8-goal-card", gui)
	local before = d.coins
	collect.MouseButton1Click:Fire()
	pump(0.5)
	check(panels.Enabled == false and d.goal == 1 and d.coins >= before + 100 and d.coins < before + 140, "Collect gives 100 Coins and moves to the next goal (" .. before .. " -> " .. d.coins .. ")")
	check(textOf(pillText) == "Find 10 different", "the line now says Find 10 different")
	ReplicatedStorage.Remotes.CollectGoal.OnServerEvent:Fire(me)
	check(d.goal == 1, "the next goal cannot be collected early")
	-- the capsule and medal goals
	local free = d.free
	d.goal = 2
	local Sq = modules[Shared:FindFirstChild("Squishies")].value
	local real = Sq.dexCount
	Sq.dexCount = function() return 20 end
	ReplicatedStorage.Remotes.CollectGoal.OnServerEvent:Fire(me)
	check(d.goal == 3 and d.free == free + 1, "the 15 goal gives one free capsule")
	ReplicatedStorage.Remotes.CollectGoal.OnServerEvent:Fire(me)
	check(d.goal == 4 and d.decor.Medal == true and find(tent, function(x) return x._props.Name == "Medal" end) ~= nil, "the 20 goal puts the Collector Medal on the tent")
	Sq.dexCount = real
	d.free = free
	d.decor.Medal = nil
	for _, id in added do d.inv[id] = nil end
	-- the rest of the play-through was written for a full shelf and no goal cards
	d.goal = #C.Goals
	d.spots = 8
	ReplicatedStorage.Remotes.StateChanged:FireClient(me, state())
	pump(0.5)
	-- tent pads (Mac, 2026-12-27: the tycoon pieces as pads out the front; looks only)
	local D = modules[Shared:FindFirstChild("Decor")].value
	local tpad = tent:FindFirstChild("TentPad")
	local tname = find(tpad, function(x) return x._props.Name == "Name" end)
	check(#C.TentPads == 7 and D.ById.Flag.pad == true and D.onSale(D.ById.Flag) == false, "seven tent pad pieces, none of them in the Gift Shop")
	NOW += 2
	local keepCoins = d.coins
	d.spots = 7
	d.coins = 100000
	pad.Touched:Fire(hrp)
	check(d.spots == 8 and tpad.Transparency < 1 and tpad.CanTouch == true and tpad:FindFirstChild("Tag").Enabled == true and textOf(tname) == "Tent Flag", "with the last shelf spot open, the pad out front sells the Tent Flag")
	d.coins = 499
	NOW += 2
	tpad.Touched:Fire(hrp)
	check(d.decor.Flag == nil and d.coins == 499, "too few Coins buys no flag")
	d.coins = 300 -- the shelf pays out while the clock runs, so start well short
	pump(1.5)
	check(d.coins < 500 and tpad.Color.R > 0.9 and tpad.Color.G < 0.4, "the pad is red while the flag costs more than you have")
	d.coins = 500
	pump(1.5)
	check(tpad.Color.G > 0.9 and tpad.Color.R < 0.4, "and green once you have the 500 Coins")
	d.coins = 499
	NOW += 2
	other:FindFirstChild("TentPad").Touched:Fire(hrp)
	d.coins = 500
	other:FindFirstChild("TentPad").Touched:Fire(hrp)
	check(d.decor.Flag == nil, "someone else's pad sells nothing")
	check(ReplicatedStorage.Remotes.BuyDecor.OnServerInvoke(me, "Flag").error ~= nil and d.decor.Flag == nil, "the Gift Shop refuses a pad piece")
	local earnBefore = state().earn
	tpad.Touched:Fire(hrp)
	check(d.decor.Flag == true and d.coins == 0 and textOf(tname) == "Mailbox", "500 Coins buys the flag and the pad moves on to the Mailbox")
	pump(0.3)
	local present = workspace:FindFirstChild("PadPresent")
	check(present ~= nil and #present:GetChildren() >= 6 and find(tent, function(x) return x._props.Name == "Flag" end) == nil, "a present drops in front of the tent, and the flag is not up yet")
	pump(1.5)
	check(find(tent, function(x) return x._props.Name == "Flag" end) ~= nil and #present:GetChildren() == 1, "the present bursts and the flag is built")
	pump(3.5)
	check(workspace:FindFirstChild("PadPresent") == nil, "the present is cleared away")
	check(textOf(find(tpad, function(x) return x._props.Name == "Price" end)) == "1,500 Coins" and (tpad.CFrame.Rotation * tpad:FindFirstChild("Tag").StudsOffsetWorldSpace).Y > 4 and (pad.CFrame.Rotation * pad:FindFirstChild("Tag").StudsOffsetWorldSpace).Y > 3, "the pad's tag shows the price in words, 1,500 Coins, and both pads' tags stand up off the ground")
	do local e = ECONOMY_LOG[#ECONOMY_LOG] check(e ~= nil and e.flow == "Sink" and e.amount == 500 and e.sku == "Tent pad: Flag", "the flag was reported as 500 Coins spent") end
	check(C.tentStars(d.decor) == 1 and find(tent, function(x) return x._props.Name == "Stars" end) ~= nil, "one piece is one star, and the star board is up")
	d.coins = 1000000
	for _ = 1, 6 do
		NOW += 2
		tpad.Touched:Fire(hrp)
	end
	check(d.decor.Carousel == true and d.coins == 1000000 - 158500 and C.tentStars(d.decor) == 5, "the other six pieces cost 158,500 Coins in all and make five stars")
	check(tpad.Transparency == 1 and tpad.CanTouch == false and tpad:FindFirstChild("Tag").Enabled == false, "with everything built the pad is gone")
	check(state().earn == earnBefore, "the pieces earn no Coins (" .. tostring(earnBefore) .. " a payout before and after)")
	pump(2) -- the last present bursts
	local movers = 0
	for _, x in tent:GetDescendants() do
		if x.ClassName == "Folder" and x:GetAttribute("Kind") ~= nil then movers += 1 end
	end
	check(movers == 4, "a helper, two customers and the carousel are there to move (" .. movers .. ")")
	pump(3) -- the client carries them round
	local case = find(carnival, function(x) return x._props.Name == "Showcase" end)
	local feat = case and D.ById[case:GetAttribute("Item")]
	check(feat ~= nil and feat.coins ~= nil and not feat.pad and find(case, function(x) return x._props.Name == "Piece" end) ~= nil and textOf(find(case, function(x) return x._props.Name == "Name" end)) == feat.name, "the showcase by the Gift Shop shows today's furniture and its name (" .. tostring(feat and feat.name) .. ")")
	for _, id in C.TentPads do d.decor[id] = nil end
	d.coins = keepCoins
	NOW += 2
	ReplicatedStorage.Remotes.StateChanged:FireClient(me, state())
	pump(0.5)
	check(pill.Visible == false, "no goal line once every goal is collected")
end

print("== shelf earnings")
local c0 = state().coins
pump(21, 15)
local c1 = state().coins
check(c1 > c0, "the shelf paid Coins (" .. c0 .. " -> " .. c1 .. " in 21 s)")
local secondsTo100 = 100 / ((c1 - c0) / 20)
print(string.format("      a new player needs about %.0f s of shelf time for the next capsule", secondsTo100))

print("== paying for a capsule")
hrp._props.CFrame = CFrame.new(0, 3.6, 15)
pump(math.max(1, secondsTo100 + 6), 10)
local pay = button(hud, "Open capsule")
check(pay ~= nil and pay.Visible, "the button offers a capsule for Coins")
;(function()
	local rate = hud:FindFirstChild("CoinRate")
	check(rate ~= nil and rate.Visible and string.match(rate.Text, "^%+%d+ every 5 sec$") ~= nil and rate.Text ~= "+0 every 5 sec", "the Coin rate under the counter shows the shelf's payout (" .. tostring(rate and rate.Text) .. ")")
end)()
GUISHOT("7-hud-coins", gui)
local odds = button(hud, "^Odds$")
check(odds ~= nil and not odds.Visible, "the Odds button is hidden (Mac removed it; nothing random is sold for Robux)")
odds.MouseButton1Click:Fire()
pump(0.5)
GUISHOT("6-odds", gui)
local function oddsSums(root)
	-- tiers: the bars' chances. items: every squishy's own chance (a "+N" cell stands for N squishies at one chance)
	local tiers, items, bars, top = 0, 0, 0, nil
	for _, d in root:GetDescendants() do
		local c = d:GetAttribute("Chance")
		if c and string.find(d._props.Name, "^Tier_") then
			tiers += c bars += 1
			if not top or d.LayoutOrder < top.LayoutOrder then top = d end
		elseif c then
			items += c * (d:GetAttribute("Count") or 1)
		end
	end
	return tiers, items, bars, top
end
do
	local tiers, items, bars, top = oddsSums(panels)
	-- (the owner may buy Gold capsules, so the list has its two tabs and opens on the Coin machine's)
	check(bars == 6 and math.abs(tiers - 100) < 1e-6 and math.abs(items - 100) < 1e-6 and top._props.Name == "Tier_6", "the Odds list shows the six tiers of the ladder, Glow first, and both the tiers and every squishy's own chance add up to 100% (" .. tiers .. ", " .. items .. ")")
	local carrot = find(panels, function(d) return d._props.Name == "Item_Carrot" and d.Parent._props.Name == "Inside_1" end)
	check(carrot ~= nil and find(panels, function(d) return d._props.Name == "Item_Carrot" and (d.Parent._props.Name == "Inside_2" or d.Parent._props.Name == "Inside_3") end) == nil, "a Carrot is listed under Common and under no other plain tier")
end
button(panels, "^X$").MouseButton1Click:Fire()
pump(0.5)
opening, card, s = openOne("paid capsule")
button(card, "Done").MouseButton1Click:Fire()
pump(1)
do -- the show-off pose
	local key = me:GetAttribute("ShowOff")
	check(type(key) == "string" and string.match(key, "^.+|%d|%d+$") ~= nil, "after the reveal the server tells everyone to show the new squishy (" .. tostring(key) .. ")")
	local held = find(workspace, function(d) return d.ClassName == "Model" and d._props.Name == "ShowOff" end)
	local head = me.Character:FindFirstChild("Head")
	check(held ~= nil and held:GetPivot().Position.Y > head.Position.Y + 1.5, "the squishy floats over your head")
	check(WAVES.Animation == true, "and your character does an emote")
	local feed = hud:FindFirstChild("Feed")
	local line = feed and feed:FindFirstChild("Line")
	check(line ~= nil and feed.Visible and line:FindFirstChild("Face") ~= nil and line:FindFirstChild("Squishy") ~= nil and line:FindFirstChild("Stars") ~= nil, "the feed in the top right shows who got what: face, squishy, stars")
	GUISHOT("12-feed", gui)
	ReplicatedStorage.Remotes.Feed:FireAllClients(2, "Donut", 1, 1)
	ReplicatedStorage.Remotes.Feed:FireAllClients(3, "Whale", 3, 1)
	ReplicatedStorage.Remotes.Feed:FireAllClients(4, "Bunny", 2, 1)
	ReplicatedStorage.Remotes.Feed:FireAllClients(5, "Gold Dragon", 5, 1)
	ReplicatedStorage.Remotes.Feed:FireAllClients(6, "Cactus", 1, 1)
	pump(0.5)
	local n = 0
	for _, c in feed:GetChildren() do if c.Name == "Line" then n += 1 end end
	check(n == 4, "the feed keeps only its 4 newest lines (" .. n .. ")")
	GUISHOT("12-feed-full", gui)
	local ys = {}
	for _, c in feed:GetChildren() do if c.Name == "Line" then table.insert(ys, math.floor(c.Position.Y.Scale * 100 + 0.5)) end end
	table.sort(ys)
	check(table.concat(ys, ",") == "0,25,50,75", "the feed lines are stacked one under another (" .. table.concat(ys, ",") .. ")")
	pump(9)
	check(feed:FindFirstChild("Line") == nil, "feed lines fade away after a few seconds")
	do -- dev mode: the owner can preview any rarity and a dragon; nothing is kept
		local before = state()
		local devButton = hud:FindFirstChild("DevButton")
		check(devButton ~= nil and me:GetAttribute("Dev") == true, "the game's owner gets a dev button")
		devButton.MouseButton1Click:Fire()
		local row = hud:FindFirstChild("DevRow")
		check(row.Visible, "it opens a row of previews")
		local r = ReplicatedStorage.Remotes.DevPull.OnServerInvoke(me, 5, true)
		check(r.rarity >= 3 and string.find(r.id, "Dragon") ~= nil and r.preview == true, "the dragon preview is a dragon at its own tier (" .. tostring(r.id) .. ")")
		for rarity = 1, 6 do
			local q = ReplicatedStorage.Remotes.DevPull.OnServerInvoke(me, rarity, false)
			if q.rarity ~= rarity then fail("dev preview gave the wrong rarity") end
		end
		-- every preview button, played through the real screen to the end
		local opening = gui:FindFirstChild("Opening")
		for round = 1, 4 do
			for i = 1, 6 do
				if not row.Visible then devButton.MouseButton1Click:Fire() end
				row:FindFirstChild("Dev_" .. i).MouseButton1Click:Fire()
				pump(1.5)
				local tap = find(opening, function(d) return d.ClassName == "TextButton" and textOf(d) == "" end)
				if not (opening.Enabled and tap and tap.Visible) then fail("dev preview " .. i .. ": the capsule screen did not come up") break end
				for _ = 1, 3 do tap.MouseButton1Down:Fire() pump(0.3) end
				pump(4)
				local done = button(opening, "Done")
				if not done then fail("dev preview " .. i .. ": no reveal card with a Done button") break end
				done.MouseButton1Click:Fire()
				pump(1)
				if opening.Enabled then fail("dev preview " .. i .. ": the screen did not close") break end
			end
		end
		print("ok  	24 dev previews played through from button to Done")
		local other = makePlayer(202, "Visitor")
		pump(1)
		local no = ReplicatedStorage.Remotes.DevPull.OnServerInvoke(other, 5, true)
		check(no.error ~= nil and no.id == nil and other:GetAttribute("Dev") == nil, "another player cannot use dev mode, even by asking the server directly")
		local after = state()
		check(after.opened == before.opened and after.coins >= before.coins and after.dex == before.dex, "previews add no capsules or squishies to the owner's save")
	end
	WAVES.Animation = nil
	pump(4) -- the last dev preview was shown off too
	check(me:GetAttribute("ShowOff") == "" and find(workspace, function(d) return d.ClassName == "Model" and d._props.Name == "ShowOff" end) == nil, "it is put away after a few seconds")
end

print("== every squishy in every rarity, straight through the opening screen")
local Opening = modules[clientFolder:FindFirstChild("Opening")].value
local Squishies = modules[Shared:FindFirstChild("Squishies")].value
for i, sq in Squishies.List do
	local rarity = (i - 1) % 5 + 1
	local result
	task.spawn(function()
		result = Opening.play(gui, { id = sq.id, rarity = rarity, isNew = i % 2 == 0, count = 2, setLeft = 3, oneIn = 30, state = { dex = 5, total = 90, free = 0 } }, { againText = "Open another: 100 Coins" })
	end)
	pump(1)
	local tap = find(opening, function(d) return d.ClassName == "TextButton" and textOf(d) == "" end)
	for _ = 1, 3 do tap.MouseButton1Down:Fire() pump(0.2) end
	pump(4)
	if rarity >= 4 then GUISHOT("8-" .. sq.id .. "-rarity" .. rarity, gui) end
	local c = find(opening, function(d) return d.ClassName == "Frame" and d.Visible and d:FindFirstChildOfClass("UIListLayout") end)
	local b = c and button(c, "Done")
	if b then b.MouseButton1Click:Fire() end
	pump(0.5)
	if result ~= "done" then fail("opening " .. sq.id .. " rarity " .. rarity .. " did not finish") end
end
check(true, "18 openings played")
;(function() -- Mac, 2026-12-25: a fast tap skips the confetti for Commons only
	local function cardAfterFourthTap(rarity)
		local result
		task.spawn(function()
			result = Opening.play(gui, { id = "Carrot", rarity = rarity, isNew = false, count = 2, setLeft = 3, oneIn = 30, state = { dex = 5, total = 90, free = 0 } }, {})
		end)
		pump(1)
		local tap = find(opening, function(d) return d.ClassName == "TextButton" and textOf(d) == "" end)
		for _ = 1, 3 do tap.MouseButton1Down:Fire() pump(0.2) end
		if tap.Visible then tap.MouseButton1Down:Fire() end
		pump(0.2)
		local shown = find(opening, function(d) return d.ClassName == "Frame" and d.Visible and d:FindFirstChildOfClass("UIListLayout") and button(d, "Done") ~= nil end) ~= nil
		pump(4)
		local c = find(opening, function(d) return d.ClassName == "Frame" and d.Visible and d:FindFirstChildOfClass("UIListLayout") end)
		local blocked = tap.Visible
		local b = c and button(c, "Done")
		if b then b.MouseButton1Click:Fire() end
		pump(0.5)
		return shown, result == "done" and not blocked
	end
	local fast, ok1 = cardAfterFourthTap(1)
	local slow, ok2 = cardAfterFourthTap(3)
	check(fast and ok1, "a fourth tap on a Common skips the confetti straight to the card")
	check(not slow and ok2, "a Rare cannot be skipped, and nothing covers the card's buttons (" .. tostring(slow) .. " " .. tostring(ok2) .. ")")
end)()
pump(1)
local leftovers = 0
for _, d in opening:GetDescendants() do if d.ClassName == "Part" then leftovers += 1 end end
check(leftovers == 0, "no model parts left behind in the opening screen (" .. leftovers .. ")")

;(function() -- Mac, 2026-12-25: Gold, Rainbow and Glow are levels of their own on the card, not "Uncommon" with two stars
	local SB = modules[Shared:FindFirstChild("SquishyBuilder")].value
	local lk = SB.looks("Reindeer")
	local bad
	for _, case in { { lk.gold, "Gold", "Odds 1:36,750", 4, 4 }, { lk.rainbow, "Rainbow", "Odds 1:36,750", 5, 5 }, { lk.glow, "Glow", "Odds 1:36,750", 6, 0 }, { 1, nil, "Odds 1:36,750", 2, 2 } } do
		local result
		task.spawn(function()
			result = Opening.play(gui, { id = "Reindeer", rarity = case[4], look = case[1], lookName = lk.names[case[1]], isNew = false, count = 2, setLeft = 3, oneIn = 36750, state = { dex = 5, total = 90, free = 0 } }, {})
		end)
		pump(1)
		local tap = find(opening, function(d) return d.ClassName == "TextButton" and textOf(d) == "" end)
		for _ = 1, 3 do tap.MouseButton1Down:Fire() pump(0.2) end
		pump(4)
		local c = find(opening, function(d) return d.ClassName == "Frame" and d.Visible and d:FindFirstChildOfClass("UIListLayout") and button(d, "Done") ~= nil end)
		local stars = c and find(c, function(d) return d._props.Name == "Stars" end)
		local words = {}
		if c then for _, d in c:GetDescendants() do if d.ClassName == "TextLabel" then table.insert(words, textOf(d)) end end end
		local all = table.concat(words, " | ")
		if case[2] == "Rainbow" then GUISHOT("14-rainbow-card", gui) end
		if case[2] == "Gold" then -- Mac: "I should be able to spin the squishy"
			local view = find(opening, function(d) return d.ClassName == "ViewportFrame" end)
			view.InputBegan:Fire({ UserInputType = Enum.UserInputType.Touch, Position = Vector3.new(300, 300, 0) })
			pump(0.1)
			view.InputChanged:Fire({ UserInputType = Enum.UserInputType.Touch, Position = Vector3.new(420, 300, 0) })
			pump(0.1)
			view.InputEnded:Fire({ UserInputType = Enum.UserInputType.Touch })
			local turned = view:GetAttribute("Spin")
			view.InputChanged:Fire({ UserInputType = Enum.UserInputType.Touch, Position = Vector3.new(900, 300, 0) })
			check(type(turned) == "number" and turned > 1 and turned < 2 and view:GetAttribute("Spin") == turned, "dragging across the squishy spins it, and it stops when you let go (" .. tostring(turned) .. ")")
		end
		if not stars or stars:GetAttribute("Special") ~= case[2] or stars:GetAttribute("Lit") ~= case[5]
			or not string.find(all, case[3], 1, true) or (string.find(all, "Uncommon", 1, true) ~= nil) ~= (case[2] == nil)
			or (case[2] and not string.find(all, case[2] .. "  ·  Christmas", 1, true)) then
			bad = tostring(case[2]) .. ": " .. all
		end
		local b = c and button(c, "Done")
		if b then b.MouseButton1Click:Fire() end
		pump(0.5)
	end
	check(bad == nil, "a Gold, Rainbow or Glow squishy's card shows that level: 4 gold stars, 5 rainbow stars, or Glow's one shining star (" .. tostring(bad) .. ")")
end)()

print("== 3,000 capsules on the server: odds, lucky streak, saving")
local OpenCapsule = ReplicatedStorage.Remotes.OpenCapsule
local Data = modules[Server:FindFirstChild("Data")].value
local data = Data.get(me)
local counts, worst, streak = { 0, 0, 0, 0, 0, 0 }, 0, 0
local golds, rainbows, glows, badLook = 0, 0, 0, nil
local SBuilder = modules[Shared:FindFirstChild("SquishyBuilder")].value
for _ = 1, 3000 do
	data.coins = 1000
	NOW += 2
	local r
	task.spawn(function() r = OpenCapsule.OnServerInvoke(me) end)
	if not r or r.error then fail("server refused a capsule: " .. tostring(r and r.error)) break end
	counts[r.rarity] += 1
	do
		local lk = SBuilder.looks(r.id) or { names = { "Classic" } }
		if type(r.look) ~= "number" or not lk.names[r.look] or r.lookName ~= lk.names[r.look] or (string.find(r.id, "Dragon") and r.look ~= 1) then badLook = r.id end
		if r.look == lk.gold then golds += 1 elseif r.look == lk.rainbow then rainbows += 1 elseif r.look == lk.glow then glows += 1 end
		-- one roll: the level decides the colour (Gold, Rainbow, Glow), and a squishy only comes at its home tier or as one of those
		local S2 = modules[Shared:FindFirstChild("Squishies")].value
		local sq = S2.ById[r.id]
		local isSpecial = r.look == lk.gold or r.look == lk.rainbow or r.look == lk.glow
		if not sq.oneColour and (isSpecial ~= (r.rarity >= 4) or (r.rarity >= 4 and r.look ~= SBuilder.lookFor(r.id, r.rarity))) then badLook = r.id .. " level " .. r.rarity .. " look " .. r.look end
		if r.rarity <= 3 and r.rarity ~= sq.tier then BAD_TIER = r.id .. " at " .. r.rarity end
		if sq.oneColour and r.rarity ~= sq.tier then BAD_TIER = r.id .. " at " .. r.rarity end
		local want = math.floor(100 / S2.chanceOf(r.id, r.rarity) + 0.5)
		if r.oneIn ~= want then BAD_ODDS = r.id .. " " .. tostring(r.oneIn) .. " not " .. tostring(want) end
	end
	if r.rarity >= 3 then streak = 0 else streak += 1 worst = math.max(worst, streak) end
end
print(string.format("      Common %.1f%%  Uncommon %.1f%%  Rare %.1f%%  Gold %.2f%%  Rainbow %.2f%%  Glow %.2f%%   longest dry streak %d", counts[1] / 30, counts[2] / 30, counts[3] / 30, counts[4] / 30, counts[5] / 30, counts[6] / 30, worst))
check(BAD_TIER == nil, "every squishy came out at its one home tier, or as Gold, Rainbow or Glow (" .. tostring(BAD_TIER) .. ")")
do
	local S = modules[Shared:FindFirstChild("Squishies")].value
	local sum = 0
	local goldSum, tiers = 0, 0
	local C = modules[Shared:FindFirstChild("Config")].value
	for _, o in S.odds() do tiers += o.chance for _, item in o.items do sum += item.chance end end
	for _, o in S.odds(C.GoldChances) do for _, item in o.items do goldSum += item.chance end end
	local dragon = S.chanceOf("Dragon", 3)
	check(#S.pool(1) == 18 and #S.pool(2) == 10 and #S.pool(3) == 9 and #S.pool(4) == 35 and #S.pool(6) == 35 and S.Total == 37 + 34 * 3 + 3 + 1, "the tiers hold 18 Common, 10 Uncommon and 9 Rare squishies; Gold, Rainbow and Glow each hold all 34 and their dragon (" .. S.Total .. ")")
	check(math.abs(sum - 100) < 1e-9 and math.abs(tiers - 100) < 1e-9 and math.abs(goldSum - 100) < 1e-9 and S.odds(C.GoldChances)[1].chance == 0, "both capsules' odds add up to 100, squishy by squishy, and a Gold capsule has no Commons")
	check(100 / dragon > 15000 and 100 / dragon < 25000 and 100 / S.chanceOf("Gold Dragon", 4) > 15000 and 100 / S.chanceOf("Glow Dragon", 6) > 15000, "a dragon stays about 1 in 20,000 capsules (" .. math.floor(100 / dragon) .. ")")
end
check(BAD_ODDS == nil, "the card's Odds 1:N is that squishy's exact chance at that level (" .. tostring(BAD_ODDS) .. ")")
check(badLook == nil and counts[4] >= 10 and counts[4] <= 60 and counts[5] <= 30 and counts[6] <= 20 and golds + rainbows + glows <= counts[4] + counts[5] + counts[6], "Gold is about 1 in 100, Rainbow 1 in 250, Glow 1 in 500, and the colour always matches the level (" .. tostring(badLook) .. ")")
;(function()
	local C = modules[Shared:FindFirstChild("Config")].value
	check(C.Rarities[4].chance == 1 and C.Rarities[5].chance == 0.4 and C.Rarities[6].chance == 0.2 and C.Rarities[4].name == "Gold" and C.Rarities[6].name == "Glow" and #C.Rarities == 6, "the top of the ladder is Gold 1 in 100, Rainbow 1 in 250, Glow 1 in 500")
	local bad
	for _, sq in modules[Shared:FindFirstChild("Squishies")].value.List do
		local lk = SBuilder.looks(sq.id)
		if lk and not sq.oneColour then
			if lk.names[lk.glow] ~= "Glow" or lk.glow ~= #lk.names or lk.rainbow ~= lk.glow - 1 or lk.gold ~= lk.glow - 2 then bad = sq.id end
			local o = SBuilder.build(sq.id, 1, { look = lk.glow })
			local neon = 0
			for _, rec in o.parts do if rec.part.Material == Enum.Material.Neon then neon += 1 end end
			if neon < 3 or not o.root:FindFirstChild("GlowLight") then bad = sq.id end
			o.model:Destroy()
			local plain = SBuilder.build(sq.id, 1, { look = 1 })
			if plain.root:FindFirstChild("GlowLight") then bad = sq.id end
			plain.model:Destroy()
		end
	end
	check(bad == nil, "every squishy has a Glow look that lights up (" .. tostring(bad) .. ")")
end)()
do
	local total, shownOk = 0, true
	for id, cols in data.colours do
		for i, n in cols do total += n end
		if data.look[id] and (cols[data.look[id]] or 0) == 0 then shownOk = false end
	end
	check(total >= 3000 and shownOk, "every colour pulled is saved, and the colour on show is one you own")
	-- picking a colour: one you own works, one you do not own is refused
	local SetLook = ReplicatedStorage.Remotes.SetLook
	local idOwned, lookOwned, idMissing, lookMissing
	for id, cols in data.colours do
		for i, n in cols do
			if n > 0 and i ~= data.look[id] and not idOwned then idOwned, lookOwned = id, i end
			if n == 0 and not idMissing then idMissing, lookMissing = id, i end
		end
	end
	if idOwned then
		SetLook.OnServerEvent:Fire(me, idOwned, lookOwned)
		check(data.look[idOwned] == lookOwned, "tapping a colour you own puts it on show (" .. idOwned .. " " .. lookOwned .. ")")
	end
	if idMissing then
		local was = data.look[idMissing]
		SetLook.OnServerEvent:Fire(me, idMissing, lookMissing)
		check(data.look[idMissing] == was, "a colour you do not own cannot be picked")
	end
end
check(worst <= 299, "never more than 299 capsules in a row without a Rare or better")
do -- the 300th capsule of a dry run is a plain Rare, every time
	local rares = 0
	for _ = 1, 20 do
		data.coins = 1000
		data.pity = 299
		NOW += 2
		local r
		task.spawn(function() r = OpenCapsule.OnServerInvoke(me) end)
		if r and r.rarity == 3 then rares += 1 end
	end
	check(rares == 20 and data.pity == 0, "after 299 dry capsules the next one is exactly a Rare")
end
check(counts[1] > counts[2] and counts[2] > counts[3] and counts[3] >= counts[5] and counts[4] >= counts[6], "rarer squishies come up less often")
hrp._props.CFrame = CFrame.new(shelf.Position)
pump(3)
hrp._props.CFrame = CFrame.new(0, 3.6, 15)
pump(1)
if panels.Enabled then button(panels, "^X$").MouseButton1Click:Fire() end

data.coins = 1000
NOW += 2
local paid
task.spawn(function() paid = OpenCapsule.OnServerInvoke(me) end)
check(paid and data.coins == 1000 - 100, "a capsule costs exactly 100 Coins")
do local e = ECONOMY_LOG[#ECONOMY_LOG] check(e ~= nil and e.flow == "Sink" and e.amount == 100 and e.balance == 900 and e.kind == "Shop" and e.sku == "Basic capsule", "the capsule was reported as 100 Coins spent, 900 left") end
;(function() -- Mac, 2026-12-25 "Make the fixes": cheaper first buys, no Robux price for a new player, an arrow to the free ride
	local C = modules[Shared:FindFirstChild("Config")].value
	check(C.basicPrice(0) == 25 and C.basicPrice(1) == 50 and C.basicPrice(2) == 75 and C.basicPrice(3) == 100 and C.basicPrice(50) == 100, "the first three capsules bought with Coins cost 25, 50, 75, then 100")
	local d = Data.get(me)
	local keep = { d.bought, d.opened, d.coins, d.rode, d.tut, d.free, d.paid }
	d.bought, d.opened, d.coins, d.rode, d.tut, d.free, d.paid = 0, 3, -1000, nil, 2, 0, 0 -- far below the price, so the shelf's pay during the test cannot reach it
	ReplicatedStorage.Remotes.StateChanged:FireClient(me, state())
	pump(0.6)
	local st = state()
	check(st.price == 25 and st.basicOn == false, "a new player's next capsule is 25 Coins with no Robux offer")
	local label = find(workspace, function(x) return x.ClassName == "TextLabel" and textOf(x) == "Free ride!" end)
	check(label ~= nil and label.Parent.Enabled == true, "with the shelf stocked and too few Coins, the arrow says Free ride!")
	me:SetAttribute("Riding", true)
	pump(0.3)
	check(label ~= nil and label.Parent.Enabled == false, "no arrow or line of light while on a ride")
	me:SetAttribute("Riding", nil)
	d.rode = true
	ReplicatedStorage.Remotes.StateChanged:FireClient(me, state())
	pump(0.6)
	check(label ~= nil and (label.Parent.Enabled == false or textOf(label) ~= "Free ride!"), "the ride arrow goes after the first ride")
	d.coins = 60
	NOW += 2
	local r
	task.spawn(function() r = OpenCapsule.OnServerInvoke(me) end)
	st = state()
	check(r and not r.error and d.coins == 35 and st.price == 50 and st.basicOn == true, "it costs 25, the next is 50, and only now may the Robux offer show (" .. tostring(d.coins) .. ")")
	local old2 = Data.get(me)
	old2.bought, old2.opened, old2.coins, old2.rode, old2.tut, old2.free, old2.paid = keep[1], keep[2], keep[3], keep[4], keep[5], keep[6], keep[7]
	old2.bought = nil
	old2.opened = 40
	check(state().price == 100, "a player from before today keeps paying 100")
	old2.opened = keep[2]
	ReplicatedStorage.Remotes.StateChanged:FireClient(me, state())
	pump(0.3)
end)()

-- cheats the server must refuse
data.coins = 0
NOW += 2
local r
task.spawn(function() r = OpenCapsule.OnServerInvoke(me) end)
check(r and r.error ~= nil, "no Coins, no capsule (" .. tostring(r and r.error) .. ")")
data.coins = 1000
hrp._props.CFrame = CFrame.new(300, 3, 300)
NOW += 2
task.spawn(function() r = OpenCapsule.OnServerInvoke(me) end)
check(r and r.error ~= nil, "too far from the machine, no capsule (" .. tostring(r and r.error) .. ")")
hrp._props.CFrame = CFrame.new(0, 3.6, 15)
NOW += 2
task.spawn(function() r = OpenCapsule.OnServerInvoke(me) end)
task.spawn(function() r = OpenCapsule.OnServerInvoke(me) end)
check(r and r.error ~= nil, "two capsules in the same instant: the second is refused")

print("== stars")
local starTag = find(tent, function(d) return d._props.Name == "StarTag" end)
local starRow = starTag and find(starTag, function(d) return d._props.Name == "Stars" end)
local isGlow = starRow ~= nil and starRow:GetAttribute("Special") == "Glow" -- Glow shows one big shining star instead
check(starRow ~= nil and #starRow:GetChildren() == (isGlow and 4 or 6), "each shelf squishy has a banner of five stars, or Glow's shining star")
local lit = 0
for _, d in find(starTag, function(d) return d._props.Name == "Stars" end):GetChildren() do
	if d.ClassName == "TextLabel" and d._props.TextTransparency == 0 then lit += 1 end
end
check(isGlow or (lit == starRow:GetAttribute("Lit") and lit >= 1), "as many stars are lit as the level (" .. lit .. ")")
local clicker = find(tent, function(d) return d.ClassName == "ClickDetector" end)
clicker.MouseClick:Fire(me)
check(find(tent, function(d) return d._props.Name == "Bit" end) ~= nil, "squishing a shelf squishy throws out its rarity burst")
pump(2)
check(find(tent, function(d) return d._props.Name == "Bit" end) == nil, "the burst cleans itself up")

print("== buddy, emoji, earned decorations, the one-time offer")
local R = ReplicatedStorage.Remotes
local buddyKey = me:GetAttribute("Buddy")
check(type(buddyKey) == "string" and buddyKey ~= "" and data.buddy ~= "", "your first squishy became your buddy (" .. tostring(buddyKey) .. ")")
pump(0.5)
local buddyModel = find(workspace, function(d) return d.ClassName == "Model" and d._props.Name == "Buddy" end)
check(buddyModel ~= nil and (buddyModel:GetAttribute("Scale") or 0) >= 0.5 and buddyModel:GetAttribute("Scale") <= 1.3 and buddyModel:GetAttribute("Scale") > 0.6, "the buddy stands about hip high (scale " .. tostring(buddyModel and buddyModel:GetAttribute("Scale")) .. ")")
check(buddyModel ~= nil, "the buddy is built and follows you")
if buddyModel then
	local bp = buddyModel:GetPivot().Position
	check((Vector3.new(bp.X, 0, bp.Z) - Vector3.new(hrp._props.CFrame.Position.X, 0, hrp._props.CFrame.Position.Z)).Magnitude < 12, "the buddy stays close to you")
end
local hudGui = gui:FindFirstChild("Hud")
local emojiButton = find(hudGui, function(d) return d._props.Name == "EmojiButton" end)
check(emojiButton ~= nil and emojiButton._props.Visible == true, "the emoji button is showing")
emojiButton.MouseButton1Click:Fire()
local face = find(hudGui, function(d) return d._props.Name == "Face6" end)
check(find(hudGui, function(d) return d._props.Name == "EmojiRow" end)._props.Visible == true and face ~= nil, "tapping it opens six faces")
NOW += 2
face.MouseButton1Click:Fire()
pump(0.2)
local head = me.Character:FindFirstChild("Head")
check(head and head:FindFirstChild("Emote") ~= nil, "tapping a face shows it over your head")
pump(4)
check(head and head:FindFirstChild("Emote") == nil, "and it goes away after a few seconds")
R.Emote.OnServerEvent:Fire(me, 99)
R.Emote.OnServerEvent:Fire(me, "x")
check(head:FindFirstChild("Emote") == nil, "nonsense emoji requests are ignored")
local jobs = find(hudGui, function(d) return d._props.Name == "Jobs" end)
check(jobs ~= nil and jobs._props.Visible == true, "the four picture jobs are showing")
check(table.find(state().jobs, "emoji") ~= nil and find(jobs, function(d) return d._props.Name == "Job_emoji" end):FindFirstChild("Tick")._props.Visible == true, "popping an emoji ticks its job")
check(table.find(state().jobs, "squish") ~= nil, "squishing your own shelf squishy ticked its job earlier")
local coinsBeforeJobs, capsBeforeJobs = data.coins, data.opened
-- pick another buddy from the Dex
button(hudGui, "^Dex").MouseButton1Click:Fire()
pump(1)
local pick = find(panels, function(d) return d._props.Name == "Pick" end)
check(panels.Enabled and pick ~= nil and find(panels, function(d) return d._props.Name == "BuddyMark" end) ~= nil, "the Dex marks your buddy and lets you tap one you own")
pick.MouseButton1Click:Fire()
pump(1)
check(panels.Enabled == false, "picking a buddy closes the Dex")
R.SetBuddy.OnServerEvent:Fire(me, "NotASquishy")
R.SetBuddy.OnServerEvent:Fire(me, 5)
check(data.buddy == "" or data.inv[data.buddy] ~= nil, "you can only have a buddy you own")
check(table.find(state().jobs, "buddy") ~= nil and not data.decor.Ribbon, "picking a buddy ticks its job; no prize yet with one job left")
local nextTent = carnival:FindFirstChild("Tent" .. tostring(state().tent % 16 + 1))
hrp._props.CFrame = CFrame.new(nextTent:FindFirstChild("Shelf").Position)
pump(1)
check(data.decor.Ribbon == true and table.find(state().decor, "Ribbon") ~= nil, "peeking next door finishes the list and wins the Welcome Ribbon")
check(tent:FindFirstChild("Decor") and tent:FindFirstChild("Decor"):FindFirstChild("Ribbon") ~= nil, "the ribbon hangs on your tent")
check(data.opened == capsBeforeJobs and data.free == 0, "the jobs give no capsules")
check(jobs._props.Visible == false, "the job list goes away when it is finished")
R.JobDone.OnServerEvent:Fire(me, "free coins please")
hrp._props.CFrame = CFrame.new(0, 3.6, 15)
pump(1)
-- Trophy Case at 10 different squishies
local had = state().dex
check((had >= 10) == (table.find(state().decor, "Case") ~= nil), "the Trophy Case is earned at 10 in the Dex, not before (Dex " .. had .. ")")
check(table.find(state().decor, "GoldCase") == nil or had >= 30, "the Champion Statue needs 30")
-- the one-time offer
check(data.offered == false, "no offer before the player has played a while")
data.coins = 1000
NOW += 2
hrp._props.CFrame = CFrame.new(0, 3.6, 15)
pump(1)
local oOpening, oCard = openOne("capsule before the offer")
button(oCard, "Done").MouseButton1Click:Fire()
pump(3)
local offerBuy = panels.Enabled and find(panels, function(d) return d._props.Name == "Buy" end)
check(offerBuy and textOf(offerBuy) == "99 Robux" and data.offered == true, "after 5 capsules the Starter Decor Pack is offered once, with its Robux price")
GUISHOT("10-offer", gui)
if panels.Enabled then button(panels, "^X$").MouseButton1Click:Fire() end
pump(1)
data.coins = 1000
NOW += 2
oOpening, oCard = openOne("capsule after the offer")
button(oCard, "Done").MouseButton1Click:Fire()
pump(3)
check(panels.Enabled == false, "the offer never comes back")
pump(1)

print("== the gift shop")
local BuyDecor = ReplicatedStorage.Remotes:FindFirstChild("BuyDecor")
local Market = game:GetService("MarketplaceService")
local giftShop = carnival:FindFirstChild("GiftShop")
local shopPrompt = giftShop and find(giftShop, function(d) return d.ClassName == "ProximityPrompt" end)
check(BuyDecor ~= nil and shopPrompt ~= nil, "the gift shop is built, with its prompt")
local vendor = giftShop:FindFirstChild("Vendor")
local rig = vendor and vendor:FindFirstChild("Rig")
local hello = rig and find(rig, function(d) return d.ClassName == "BillboardGui" end)
check(rig ~= nil and hello ~= nil and rig:FindFirstChild("Wave") ~= nil, "a Roblox avatar vendor stands in the gift shop")
check((rig:GetPivot().Position - Vector3.new(0, 4.4, -44.7)).Magnitude < 0.1, "she stands behind the counter")
do
	local hrp = me.Character:FindFirstChild("HumanoidRootPart")
	local was = hrp.Position
	hrp.Position = Vector3.new(0, 3, 60)
	pump(1)
	check(hello.Enabled == false and not WAVES.Wave, "the vendor's hello bubble is hidden when nobody is near")
	hrp.Position = Vector3.new(0, 3, -30)
	pump(1)
	check(hello.Enabled == true, "the vendor says hello when a player walks up")
	check(WAVES.Wave == true and WAVES.Idle == true, "the vendor waves")
	hrp.Position = was
end
shopPrompt.Triggered:Fire(me)
pump(1)
check(panels.Enabled and find(panels, function(d) return d._props.Name == "Item_Rug" end) ~= nil, "the gift shop window lists the decorations")
local vipRow = find(panels, function(d) return d._props.Name == "Item_VIP" end)
check(vipRow ~= nil and textOf(vipRow:FindFirstChild("Buy")) == "149 Robux", "Robux decorations show their Robux price")
GUISHOT("9-giftshop", gui)
data.coins = 5000
local capsBefore = data.opened
local rugRow = find(panels, function(d) return d._props.Name == "Item_Rug" end)
rugRow:FindFirstChild("Buy").MouseButton1Click:Fire()
pump(1)
check(data.coins >= 1000 and data.coins <= 1000 + 400 and data.decor.Rug == true, "buying the Cozy Rug costs 4,000 Coins (shelf pay may land in between)")
check(tent:FindFirstChild("Decor") and tent:FindFirstChild("Decor"):FindFirstChild("Rug") and #tent:FindFirstChild("Decor"):FindFirstChild("Rug"):GetChildren() > 0, "the rug is built in your tent")
local again
local coinsNow = data.coins
task.spawn(function() again = BuyDecor.OnServerInvoke(me, "Rug") end)
check(again and again.error ~= nil and data.coins == coinsNow, "you cannot buy the same decoration twice")
data.coins = 10
task.spawn(function() again = BuyDecor.OnServerInvoke(me, "Lamp") end)
check(again and again.error ~= nil and data.coins == 10 and not data.decor.Lamp, "not enough Coins, no decoration")
task.spawn(function() again = BuyDecor.OnServerInvoke(me, "VIP") end)
check(again and again.error ~= nil, "Robux decorations cannot be had for Coins")
task.spawn(function() again = BuyDecor.OnServerInvoke(me, { 1 }) end)
check(again and again.error ~= nil, "a nonsense request is refused")
-- every decoration builds, and a game pass purchase puts its decoration up
local Decor
for m, rec in modules do if m._props.Name == "Decor" then Decor = rec.value end end
Market.PromptGamePassPurchaseFinished:Fire(me, Decor.ById.VIP.pass, true)
pump(1)
check(tent:FindFirstChild("Decor"):FindFirstChild("VIP") ~= nil and string.find(textOf(find(tent, function(d) return d.ClassName == "TextLabel" and string.find(d._props.Text, "Shop") ~= nil end)), "VIP") ~= nil, "buying the VIP Tent pass builds it and marks the sign")
for _, item in Decor.List do data.decor[item.id] = true end
Market.PromptGamePassPurchaseFinished:Fire(me, Decor.ById.Neon.pass, true)
pump(1)
check(#tent:FindFirstChild("Decor"):GetChildren() == #Decor.List + 1 and tent:FindFirstChild("Decor"):FindFirstChild("Stars") ~= nil, "all " .. #Decor.List .. " decorations build without error, and the star board with them")
for _, item in Decor.List do if item.id ~= "Rug" then data.decor[item.id] = nil end end
check(data.opened == capsBefore and data.free == 0, "nothing in the gift shop gives capsules")
if panels.Enabled then button(panels, "^X$").MouseButton1Click:Fire() end
data.coins = 1000
pump(0.5)

print("== my tent: paint, upgrades, dancing")
check(find(tent, function(d) return d._props.Name == "Item_Floor2" end) == nil and Decor.ById.Floor2.upgrade == true, "upgrades are not sold in the gift shop")
local plaque = tent:FindFirstChild("UpgradeSign")
local upPrompt = plaque and plaque:FindFirstChildOfClass("ProximityPrompt")
check(upPrompt ~= nil and upPrompt.Enabled == true, "the sign by your own tent door is switched on")
do
	local otherTent = carnival:FindFirstChild("Tent" .. tostring(state().tent % 16 + 1))
	check(otherTent.UpgradeSign:FindFirstChildOfClass("ProximityPrompt").Enabled == false, "and it is off on a tent that is not yours")
	otherTent.UpgradeSign:FindFirstChildOfClass("ProximityPrompt").Triggered:Fire(me)
	pump(0.5)
	check(panels.Enabled == false, "someone else's sign opens nothing")
end
upPrompt.Triggered:Fire(me)
pump(1)
check(panels.Enabled and find(panels, function(d) return d._props.Name == "Item_Floor2" end) ~= nil and find(panels, function(d) return d._props.Name == "Item_Rug" end) == nil, "your sign opens My Tent with the upgrades and no gift shop rows")
local pot = find(panels, function(d) return d._props.Name == "Colour_6" end)
check(pot ~= nil, "it shows paint pots")
GUISHOT("11-mytent", gui)
local Config = modules[Shared:FindFirstChild("Config")].value
local wall = find(tent, function(d) return d.ClassName == "Part" and d._props.Size == Vector3.new(2, 10 + Config.TentRaise, 0.4) end)
local coinsBefore = data.coins
pot.MouseButton1Click:Fire()
pump(1)
check(data.colour == 6 and wall._props.Color == Config.TentColours[6], "tapping a pot paints the tent")
check(data.coins >= coinsBefore, "painting is free")
data.coins = 30000
find(panels, function(d) return d._props.Name == "Item_BigCase" end):FindFirstChild("Buy").MouseButton1Click:Fire()
pump(1)
local decorNow = tent:FindFirstChild("Decor")
check(data.decor.BigCase == true and data.coins < 1000 and decorNow:FindFirstChild("BigCase") ~= nil, "the Grand Trophy Case costs 30,000 Coins and is built")
local spots = 0
for _, d in decorNow:FindFirstChild("BigCase"):GetChildren() do if d._props.Name == "Slot" then spots += 1 end end
check(spots == 3, "it has three display spots")
local signY = tent:FindFirstChild("Sign").CFrame.Position.Y
data.coins = 50000
find(panels, function(d) return d._props.Name == "Item_Floor2" end):FindFirstChild("Buy").MouseButton1Click:Fire()
pump(1)
decorNow = tent:FindFirstChild("Decor")
check(data.decor.Floor2 == true and decorNow:FindFirstChild("Floor2") ~= nil and decorNow:FindFirstChild("Floor2"):FindFirstChild("Ramp") ~= nil, "the Second Floor costs 50,000 Coins and is built with stairs")
check(math.abs(tent:FindFirstChild("Sign").CFrame.Position.Y - signY - 9) < 0.01, "the roof and name board go up for it")
check(find(decorNow:FindFirstChild("Floor2"), function(d) return d.ClassName == "Part" and d._props.Size.Z == 0.4 and d._props.Color == Config.TentColours[6] end) ~= nil, "the upstairs walls are in the painted colour")
do -- the cozy room (2026-12-26)
	local room = tent:FindFirstChild("Room")
	local ceiling = room and room:FindFirstChild("Ceiling")
	local paper = room and find(room, function(d) return d.ClassName == "Part" and d._props.Size == Vector3.new(19.2, 5.4 + Config.TentRaise, 0.08) end)
	local curtain = room and find(room, function(d) return d.ClassName == "Part" and d._props.Size == Vector3.new(0.2, 2.6, 1.1) end)
	local function same(a, b) return a ~= nil and math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.001 end
	check(room ~= nil and paper ~= nil and same(paper._props.Color, Color3.new(1, 1, 1)), "every tent has a room inside, with white walls to start")
	check(curtain ~= nil and same(curtain._props.Color, Config.TentColours[6]:Lerp(Color3.new(1, 1, 1), Config.RoomThemes[1].accentMix)), "the curtains follow the tent's paint")
	check(ceiling ~= nil and ceiling._props.Transparency == 1, "the ceiling panel hides under a second floor")
	local n = 0
	for _, d in tent:GetDescendants() do if d._props.Name == "Slot" and d.Parent == tent then n += 1 end end
	check(n == 8 and #data.shelf <= 8, "the shelf still has eight earning spots")
	for _, id in { "Pictures", "FloorLamp", "Lanterns", "TeaSet", "Bed" } do
		check(Decor.ById[id] ~= nil and Decor.ById[id].coins ~= nil and Decor.ById[id].coins > 0 and not Decor.ById[id].upgrade, id .. " is sold for Coins in the Gift Shop")
	end
	data.decor.Bed = true
	find(panels, function(d) return d._props.Name == "Colour_5" end).MouseButton1Click:Fire() -- repainting builds the tent again
	pump(1)
	find(panels, function(d) return d._props.Name == "Colour_6" end).MouseButton1Click:Fire()
	pump(1)
	local bed = tent:FindFirstChild("Decor"):FindFirstChild("Bed")
	local mattress = bed and find(bed, function(d) return d.ClassName == "Part" and d._props.Size == Vector3.new(3.4, 1, 7.4) end)
	check(mattress ~= nil and (tent:FindFirstChild("Floor").CFrame:ToObjectSpace(mattress._props.CFrame)).Position.Y > 10, "with a second floor the Daybed stands upstairs, clear of the stairs")
	data.decor.Bed = nil
end
do -- display spots never pay: the shelf record is still the eight real spots
	local c0 = data.coins
	NOW += 5
	pump(5.2)
	local perTick = 0
	for _, item in data.shelf do perTick += Config.Rarities[item[2]].earn end
	check(#data.shelf <= 8 and data.coins - c0 <= perTick * 2, "upstairs and trophy case spots earn no Coins (" .. tostring(data.coins - c0) .. " in 5 s, shelf pays " .. tostring(perTick) .. ")")
end
if panels.Enabled then button(panels, "^X$").MouseButton1Click:Fire() end
pump(0.5)
emojiButton.MouseButton1Click:Fire()
local danceButton = find(hudGui, function(d) return d._props.Name == "Dance" end)
check(danceButton ~= nil, "the emoji row has a dance button")
danceButton.MouseButton1Click:Fire()
pump(0.3)
check(WAVES.Animation == true, "tapping it starts a dance")
data.coins = 1000

print("== a second player, then leaving and coming back")
local other = makePlayer(202, "Friend")
pump(1)
local tent2 = find(carnival, function(d) return d.ClassName == "Model" and d:GetAttribute("Owner") == 202 end)
check(tent2 ~= nil and tent2 ~= tent, "the second player gets a different tent")
local savedCoins, savedDex = data.coins, state().dex
Players.PlayerRemoving:Fire(me)
me.Parent = nil
pump(1)
check(SAVES >= 1, "leaving saves the player")
check(tent:GetAttribute("Owner") == 0, "the tent is free again")
local empty = true
for _, d in tent:GetDescendants() do if d._props.Name == "Slot" and d:FindFirstChildOfClass("Model") then empty = false end end
check(empty, "the shelf is cleared when its owner leaves")
me.Parent = Players
Players.PlayerAdded:Fire(me)
pump(1)
local back = state()
check(back.coins >= savedCoins and back.coins - savedCoins <= 400 and back.dex == savedDex and back.free == 0, "coming back loads the same Coins and collection")
pump(70, 5)
check(SAVES >= 3, "autosave runs")

-- for the picture only: put every decoration up in the first player's tent
if SCENE_ROOM == "" then for i, item in Decor.List do item.pass = 900 + i Market.PromptGamePassPurchaseFinished:Fire(me, 900 + i, true) end end -- (changes the ids only inside this test)
pump(1)
-- and show Gold and Rainbow on the shelves
do
	local n = 0
	for _, sq in Squishies.List do
		n += 1
		local lk = SBuilder.looks(sq.id) or { gold = 1, rainbow = 1 }
		local want = n % 2 == 0 and lk.gold or lk.rainbow
		data.colours[sq.id] = data.colours[sq.id] or {}
		data.colours[sq.id][want] = 1
		ReplicatedStorage.Remotes.SetLook.OnServerEvent:Fire(me, sq.id, want)
	end
	pump(1)
end
do -- dragons spit fire when squeezed
	local d = SBuilder.build("Sky Dragon", 5, {})
	SBuilder.place(d, CFrame.new(0, 50, 0), 1)
	SBuilder.fire(d)
	SBuilder.fire(d)
	pump(1)
	local m = d.root:FindFirstChild("Mouth")
	check(m ~= nil and m:FindFirstChild("Fire") ~= nil and m.Position.Z > 0, "a squeezed dragon breathes fire forward out of its mouth")
	local n = 0
	for _, sq in Squishies.List do if sq.fire then n += 1 end end
	check(n == 6, "all six dragons breathe fire, nothing else does")
	SBuilder.destroy(d)
end
print("== the Gold machine (Robux)")
;(function()
	local Cfg = modules[Shared:FindFirstChild("Config")].value
	local Mkt = game:GetService("MarketplaceService")
	local gm = find(workspace, function(d) return d.ClassName == "Model" and d._props.Name == "GoldMachine" end)
	check(gm ~= nil and gm:FindFirstChild("Base") ~= nil, "a second, Gold machine stands in the plaza")
	local sum = 0
	for _, c in Cfg.GoldChances do sum += c end
	check(math.abs(sum - 100) < 1e-9 and Cfg.GoldChances[1] == 0, "Gold odds add up to 100% with no Commons")
	hrp._props.CFrame = CFrame.new(gm.Base.Position.X, 3.6, gm.Base.Position.Z - 8) -- in front of it: it faces the Gift Shop
	pump(1)
	local pay = find(hud, function(d) return d.ClassName == "TextButton" and d.Visible and d.AnchorPoint and d.AnchorPoint.Y == 1 and d.AnchorPoint.X == 0.5 end)
	check(Cfg.GoldProductId == 3751187488, "the Gold machine is set to Mac's Gold Capsule product")
	hrp._props.CFrame = CFrame.new(gm.Base.Position.X, 3.6, gm.Base.Position.Z + 8)
	pump(1)
	check(not pay.Visible, "behind the Gold machine (between the two) there is no button at all")
	hrp._props.CFrame = CFrame.new(0, 3.6, -4 - 9)
	pump(1)
	check(not pay.Visible, "nor right behind the Coin machine")
	hrp._props.CFrame = CFrame.new(9, 3.6, 6)
	pump(1)
	check(pay.Visible and string.find(textOf(pay), "Coins") ~= nil, "anywhere in the Coin machine's front half its button shows (" .. textOf(pay) .. ")")
	hrp._props.CFrame = CFrame.new(gm.Base.Position.X, 3.6, gm.Base.Position.Z - 8)
	pump(1)
	Cfg.GoldProductId = 777 -- (a stand-in id for the rest of this test)
	check(Mkt.ProcessReceipt({ PlayerId = 101, ProductId = 5, PurchaseId = "x1" }) == Enum.ProductPurchaseDecision.NotProcessedYet, "an unknown product is not granted")
	local before = state()
	check(before.goldOn == true and before.gold == 0, "the owner may buy (not restricted), and starts with no Gold capsules")
	ReplicatedStorage.Remotes.StateChanged:FireClient(me, before) -- (in the real game the id never changes mid-play)
	pump(0.5)
	check(string.find(textOf(pay), "25 Robux") ~= nil and button(hud, "^Odds$").Visible, "at the Gold machine the button shows the Robux price with a labelled Odds button beside it (" .. textOf(pay) .. ")")
	button(hud, "^Odds$").MouseButton1Click:Fire()
	pump(0.5)
	local lines = {}
	for _, d in gui:FindFirstChild("Panels"):GetDescendants() do if d.ClassName == "TextLabel" then table.insert(lines, textOf(d)) end end
	local all = table.concat(lines, " | ")
	do
		local P = gui:FindFirstChild("Panels")
		local tiers, items, bars = oddsSums(P)
		local t6, t2 = find(P, function(d) return d._props.Name == "Tier_6" end), find(P, function(d) return d._props.Name == "Tier_2" end)
		check(string.find(all, "Gold capsule: Robux") ~= nil and bars == 5 and t6 and t6:GetAttribute("Chance") == 0.3 and t2:GetAttribute("Chance") == 80 and math.abs(tiers - 100) < 1e-6 and math.abs(items - 100) < 1e-6 and string.find(all, "0.3%", 1, true) ~= nil, "at the Gold machine the Odds list opens on the Gold capsule's exact chances, squishy by squishy, before you buy (" .. bars .. ", " .. items .. ")")
	end
	GUISHOT("13-gold-odds", gui)
	button(gui:FindFirstChild("Panels"), "^X$").MouseButton1Click:Fire()
	pump(0.5)
	pay.MouseButton1Click:Fire()
	check(PROMPTED == 777, "tapping it asks Roblox to sell the product")
	check(Mkt.ProcessReceipt({ PlayerId = 101, ProductId = 777, PurchaseId = "p1" }) == Enum.ProductPurchaseDecision.PurchaseGranted, "a paid receipt is granted")
	Mkt.ProcessReceipt({ PlayerId = 101, ProductId = 777, PurchaseId = "p1" })
	check(state().gold == 1, "the same receipt twice gives one Gold capsule, not two")
	pump(0.5)
	check(string.find(textOf(pay), "Open Gold capsule %(1%)") ~= nil, "the button now opens it (" .. textOf(pay) .. ")")
	GUISHOT("13-gold-button", gui)
	local coins = state().coins
	pay.MouseButton1Click:Fire()
	pump(1.5)
	local opening = gui:FindFirstChild("Opening")
	local tap = find(opening, function(d) return d.ClassName == "TextButton" and textOf(d) == "" end)
	for _ = 1, 3 do tap.MouseButton1Down:Fire() pump(0.3) end
	pump(5)
	local done = button(opening, "Done")
	check(done ~= nil and button(opening, "Open another") == nil, "the Gold capsule opens; no buying from inside the reveal")
	done.MouseButton1Click:Fire()
	pump(1)
	local after = state()
	check(after.gold == 0 and after.coins >= coins and after.opened == before.opened + 1, "it used the Gold capsule and no Coins")
	check(ReplicatedStorage.Remotes.OpenCapsule.OnServerInvoke(me, "gold").error ~= nil, "no Gold capsule without paying")
	-- the Coin machine takes Robux too, but only from a player short of Coins
	hrp._props.CFrame = CFrame.new(0, 3.6, 12)
	pump(1)
	check(Cfg.BasicProductId == 3751188436, "the Coin machine's Robux option is set to Mac's second product")
	Cfg.BasicProductId = 778 -- (a stand-in id for the rest of this test)
	local st = state()
	ReplicatedStorage.Remotes.StateChanged:FireClient(me, st)
	pump(0.5)
	if st.coins >= Cfg.BasicPrice then
		check(string.find(textOf(pay), "Robux") == nil and not button(hud, "^Odds$").Visible, "with enough Coins there is no Robux offer (" .. textOf(pay) .. ")")
	end
	Data.get(me).coins = 40
	ReplicatedStorage.Remotes.StateChanged:FireClient(me, state())
	pump(0.5)
	check(string.find(textOf(pay), " / 100") ~= nil and string.find(textOf(pay), "or %d+ Robux") ~= nil and button(hud, "^Odds$").Visible, "short of Coins, the button offers Robux with the Odds button beside it (" .. textOf(pay) .. ")")
	PROMPTED = nil
	pay.MouseButton1Click:Fire()
	check(PROMPTED == 778, "tapping it asks Roblox to sell the Basic capsule")
	check(Mkt.ProcessReceipt({ PlayerId = 101, ProductId = 778, PurchaseId = "b1" }) == Enum.ProductPurchaseDecision.PurchaseGranted and state().paid == 1, "the paid Basic capsule is saved")
	pump(0.5)
	check(string.find(textOf(pay), "Open capsule %(1%)") ~= nil, "the button opens it (" .. textOf(pay) .. ")")
	local r = ReplicatedStorage.Remotes.OpenCapsule.OnServerInvoke(me)
	local st2 = state()
	check(r.id ~= nil and st2.paid == 0 and st2.coins >= 40, "it opens a normal capsule and leaves the Coins alone")
	Cfg.BasicProductId = 3751188436
	-- the server's Gold rolls: never a Common
	local Server = ReplicatedStorage.Remotes.OpenCapsule.OnServerInvoke
	POLICY_RESTRICTED = true
	local kid = makePlayer(303, "Restricted")
	pump(1)
	check(kid:GetAttribute("PaidRandomOk") == false, "a player Roblox restricts from paid random items never gets the Gold button")
	POLICY_RESTRICTED = false
	Cfg.GoldProductId = 3751187488
	hrp._props.CFrame = CFrame.new(0, 3.6, 15)
	pump(1)
end)()
print("== the two capsule rides")
;(function() -- a function, not a do block: the main chunk has no locals to spare
	local rides = carnival:FindFirstChild("Rides")
	check(rides ~= nil, "the rides are built")
	local prompts = {}
	for _, d in rides:GetDescendants() do
		if d.ClassName == "ProximityPrompt" then prompts[d.ObjectText] = d end
	end
	check(prompts["CAPSULE DROP"] ~= nil, "Capsule Drop has a gate with a prompt in the plaza")
	-- the gate stands in the doorway between the two west tents, and its name is above the tent roofs
	check(math.abs(prompts["CAPSULE DROP"].Parent.Position.X + 61) < 0.5 and math.abs(prompts["CAPSULE DROP"].Parent.Position.Z) < 0.5, "the gate's pad is on the west edge of the plaza")
	check(rides:FindFirstChild("RideSign").Position.Y > 22, "the ride's name board is above the tent roofs")
	check(#rides:FindFirstChild("GateBulbs"):GetChildren() == 32, "32 chasing bulbs round the name board")
	for _, name in { "Tent12", "Tent13" } do
		local clear = true
		for _, d in carnival:FindFirstChild(name):GetDescendants() do
			if d.ClassName == "Part" and d.Position.X < -50 and math.abs(d.Position.Z) < 8.5 then clear = false end
		end
		check(clear, name .. " leaves the gate's doorway clear")
	end
	local hrp = me.Character:FindFirstChild("HumanoidRootPart")
	local hum = me.Character:FindFirstChildOfClass("Humanoid")
	local function capsule() return rides:FindFirstChild("RideCapsule") end
	local function lean() return find(hud, function(d) return d._props.Name == "Leanleft" end) end
	local function near(v, d) return (me.Character:GetPivot().Position - v).Magnitude < (d or 1) end
	-- Capsule Drop, into a plain slot: the stand-in world has no physics, so the test puts the capsule there
	prompts["CAPSULE DROP"].Triggered:Fire(me)
	pump(0.2)
	check(capsule() ~= nil and hum.PlatformStand == true and lean().Visible == true, "using the gate seals you in a capsule and shows the lean buttons")
	prompts["CAPSULE DROP"].Triggered:Fire(me)
	pump(0.1)
	local n = 0
	for _, d in rides:GetChildren() do if d._props.Name == "RideCapsule" then n += 1 end end
	check(n == 1, "you cannot get on twice")
	pump(3)
	local dropButton = find(hud, function(d) return d._props.Name == "LeanDrop" end)
	check(capsule().Anchored == true and capsule().Position.Y > 140 and math.abs(capsule().Position.Z - 7) < 0.01 and dropButton.Visible == true, "you start at the top over the middle lane, with a Drop button and no launch")
	local rightButton = find(hud, function(d) return d._props.Name == "Leanright" end)
	rightButton.MouseButton1Down:Fire()
	pump(0.1)
	rightButton.MouseButton1Up:Fire()
	pump(0.1)
	check(math.abs(capsule().Position.Z - (7 - 10)) < 0.01 and capsule().Anchored == true, "one press of an arrow snaps the capsule one lane over, to the middle of the next prize slot (" .. tostring(capsule().Position.Z) .. ")")
	for _ = 1, 6 do
		rightButton.MouseButton1Down:Fire()
		pump(0.1)
		rightButton.MouseButton1Up:Fire()
		pump(0.1)
	end
	check(math.abs(capsule().Position.Z - (7 - 31.6)) < 0.01, "it stops at the last lane (" .. tostring(capsule().Position.Z) .. ")")
	;(function()
		local look = me.Character:GetPivot() * CFrame.new(0, 0, -1)
		check(look.Position.X - me.Character:GetPivot().Position.X > 0.99, "the rider faces out of the board, toward the plaza and the camera")
	end)()
	dropButton.MouseButton1Click:Fire()
	pump(0.2)
	check(capsule().Anchored == false and dropButton.Visible == false, "the Drop button lets it go")
	check(find(capsule(), function(d) return d.ClassName == "AlignOrientation" and d.RigidityEnabled end) ~= nil, "and the capsule is held from turning, so the rider stays upright")
	lean().MouseButton1Down:Fire()
	pump(0.1)
	local force = find(capsule(), function(d) return d.ClassName == "VectorForce" end)
	check(force ~= nil, "leaning pushes the capsule")
	lean().MouseButton1Up:Fire()
	capsule().CFrame = CFrame.new(-111.5, 10, 38.6) -- slot 1
	pump(2)
	check(capsule() == nil and hum.PlatformStand == false and lean().Visible == false and near(Vector3.new(-54, 3.6, 0), 1), "a plain slot pops the capsule and sets you down by the gate (" .. tostring(me.Character:GetPivot().Position) .. ")")
	check(find(me.Character, function(d) return d._props.Name == "RidePrize" end) ~= nil, "a smiley slot gives a random show-off effect")
	do
		local label = find(hud, function(d) return d._props.Name == "RidePrize" and d.ClassName == "TextLabel" end)
		check(label ~= nil and label.Visible == true and string.find(label.Text, "%d:%d%d") ~= nil, "and a small label names the effect with the time left (" .. tostring(label and label.Text) .. ")")
	end
	-- a cannon slot
	local shoulder = Instance.new("Motor6D")
	shoulder.Name = "RightShoulder"
	shoulder.Part0 = me.Character:FindFirstChild("HumanoidRootPart")
	shoulder.Part1 = me.Character:FindFirstChild("Head")
	shoulder.Parent = shoulder.Part1
	prompts["CAPSULE DROP"].Triggered:Fire(me)
	pump(3)
	check(shoulder.Enabled == false and find(me.Character, function(d) return d.ClassName == "BallSocketConstraint" and d.LimitsEnabled end) ~= nil, "in the capsule the shoulders and hips go loose on a ball socket")
	dropButton.MouseButton1Click:Fire()
	pump(0.2)
	capsule().CFrame = CFrame.new(-111.5, 10, 17) -- slot 3, a cannon
	pump(1.6)
	check(capsule() ~= nil and capsule().Transparency == 1, "a cannon slot loads you into the cannon")
	;(function()
		local cheerButton = find(hud, function(d) return d._props.Name == "RideCheer" and d.ClassName == "TextButton" end)
		check(cheerButton ~= nil and cheerButton.Visible == false, "the flyer gets no cheer button for their own flight")
		check(find(capsule(), function(d) return d.ClassName == "Trail" end) ~= nil, "the flyer leaves a rainbow trail")
		local nearest = math.huge
		for _ = 1, 28 do
			pump(0.05)
			nearest = math.min(nearest, (capsule().Position - Vector3.new(0, 70, 0)).Magnitude)
		end
		check(nearest < 4, "half way, the shot passes through the hoop over the plaza (nearest " .. nearest .. ")")
		local before = PLAYED.Sound or 0
		R.RideCheer.OnServerEvent:Fire(me)
		check((PLAYED.Sound or 0) == before, "you cannot cheer for yourself")
		R.RideCheer.OnServerEvent:Fire(other)
		check((PLAYED.Sound or 0) == before + 1 and find(other.Character, function(d) return d._props.Name == "Cheer" end) ~= nil, "another player's cheer plays the crowd and shows clapping hands over them")
		R.RideCheer.OnServerEvent:Fire(other)
		check((PLAYED.Sound or 0) == before + 1, "one cheer per flight")
		local n = 0
		for _, d in rides:GetChildren() do if d._props.Name == "Hoop" then n += 1 end end
		check(n == 24, "the hoop is built")
	end)()
	pump(2.6)
	check(capsule() ~= nil and math.abs(capsule().Position.X - 110.1) < 0.2 and capsule().Position.Y > 25, "the cannon fires you across the plaza onto the splat board (" .. tostring(capsule() and capsule().Position) .. ")")
	check((PLAYED.Sound or 0) > 0, "with sounds")
	pump(4.5)
	check(capsule() == nil and near(Vector3.new(0, 3.6, 15), 1) and hum.PlatformStand == false, "you slide down and land back at the capsule machine (" .. tostring(me.Character:GetPivot().Position) .. ")")
	check(shoulder.Enabled == true and find(me.Character, function(d) return d._props.Name == "RideLoose" end) == nil, "and your joints are back as they were")
	-- the grand prize slot
	prompts["CAPSULE DROP"].Triggered:Fire(me)
	pump(3)
	dropButton.MouseButton1Click:Fire()
	pump(0.2)
	local freeBefore = state().free
	capsule().CFrame = CFrame.new(-111.5, 10, 7)
	pump(3.5)
	check(capsule() == nil and near(Vector3.new(-54, 3.6, 0), 1), "the middle slot celebrates and sets you down by the gate")
	check(state().free == freeBefore + 1, "the grand prize is one free capsule (" .. tostring(state().free) .. ")")
	check((state().inv["Chicken Dinner"] or {})[1] == 1, "and one Chicken Dinner squishy, which no capsule holds")
	do
		pump(1)
		local opening = gui:FindFirstChild("Opening")
		check(opening ~= nil and opening.Enabled == true, "the Chicken Dinner's reveal opens by itself after the ride")
		local tap = find(opening, function(d) return d.ClassName == "TextButton" and textOf(d) == "" end)
		for _ = 1, 3 do tap.MouseButton1Down:Fire() pump(0.3) end
		pump(5)
		local card = find(opening, function(d) return d.ClassName == "Frame" and d.Visible and d:FindFirstChildOfClass("UIListLayout") and button(d, "Done") ~= nil end)
		local lines = {}
		if card then for _, d in card:GetDescendants() do if d.ClassName == "TextLabel" then table.insert(lines, textOf(d)) end end end
		local text = table.concat(lines, " | ")
		check(card ~= nil and string.find(text, "Chicken Dinner", 1, true) ~= nil and string.find(text, "grand prize", 1, true) ~= nil and string.find(text, "Odds", 1, true) == nil, "its card names the prize and where it came from, with no odds line (" .. text .. ")")
		if card then button(card, "Done").MouseButton1Click:Fire() end
		pump(1)
		check(opening.Enabled == false, "and Done closes it")
	end
	R.Toast.OnClientEvent:Connect(function(text) LAST_TOAST = text end)
	do
		local inPool = false
		for r = 1, 6 do for _, sq in Squishies.pool(r) do if sq.id == "Chicken Dinner" then inPool = true end end end
		check(not inPool, "the Chicken Dinner is in no capsule pool")
	end
	prompts["CAPSULE DROP"].Triggered:Fire(me)
	pump(3)
	dropButton.MouseButton1Click:Fire()
	pump(0.2)
	capsule().CFrame = CFrame.new(-111.5, 10, 7)
	pump(3.5)
	check(state().free == freeBefore + 1, "a second grand prize within 30 minutes gives no capsule")
	check((state().inv["Chicken Dinner"] or {})[1] == 1, "and no second Chicken Dinner")
	check(string.find(tostring(LAST_TOAST), "Grand prize again in", 1, true) ~= nil, "and it says how long until the next one (" .. tostring(LAST_TOAST) .. ")")
	Data.get(me).free = freeBefore
	;(function()
		local movers = {}
		for _, d in rides:GetChildren() do if d._props.Name == "MovingPeg" then table.insert(movers, d) end end
		local z0 = movers[1] and movers[1].Position.Z
		local moved = 0
		for _ = 1, 30 do pump(0.1) moved = math.max(moved, math.abs(movers[1].Position.Z - z0)) end -- 3 s, so a turnaround cannot hide the slide
		check(#movers == 3 and moved > 2, "one row of three pegs slides left and right")
		local low, high = math.huge, -math.huge
		for _ = 1, 50 do pump(0.1) for _, m in movers do low = math.min(low, m.Position.Z) high = math.max(high, m.Position.Z) end end
		check(low > 7 - 19.5 and high < 7 + 19.5, "and never comes closer to a side wall than a capsule is wide (" .. low .. " to " .. high .. ")")
	end)()
	;(function()
		-- no gap a capsule (8 wide) could wedge in: along every row, each gap between neighbours and to the
		-- side walls (37 each way) is either at least 8.8 wide or closed (under 4)
		local rows, worst = {}, math.huge
		for _, d in rides:GetChildren() do
			local n = d._props.Name
			if n == "Peg" or n == "BumperPost" then
				local y = math.floor(d.Position.Y * 10 + 0.5)
				rows[y] = rows[y] or {}
				table.insert(rows[y], { u = 7 - d.Position.Z, r = n == "Peg" and 1.3 or 2.5 })
			end
		end
		local count = 0
		for _, row in rows do
			count += 1
			table.sort(row, function(a, b) return a.u < b.u end)
			local edge = -37
			for _, p in row do
				local gap = p.u - p.r - edge
				if gap >= 4 then worst = math.min(worst, gap) end
				edge = p.u + p.r
			end
			if 37 - edge >= 4 then worst = math.min(worst, 37 - edge) end
		end
		check(count == 9 and worst >= 8.8, "no gap beside a peg, bumper or wall is narrow enough to trap a capsule (narrowest " .. worst .. ")")
	end)()
	;(function()
		local walls = {}
		for _, d in rides:GetChildren() do if d._props.Name == "SlotWall" and d.CanCollide then table.insert(walls, 7 - d.Position.Z) end end
		table.sort(walls)
		check(#walls == 6 and math.abs((walls[4] - walls[3]) - 0.6 - 8.6) < 0.01 and math.abs((walls[2] - walls[1]) - 0.6 - 10.2) < 0.01, "the slot walls are solid; the grand prize slot is 8.6 clear for a capsule 8 wide, the others 10.2")
		check(find(rides, function(d) return d.ClassName == "Part" and d.Position.Z > 48 and d.Position.X < -100 and d.Position.Y < 60 and d._props.Name ~= "SplatBoard" end) == nil, "the spring and launch lane are gone")
	end)()
	;(function()
		local posts, nearest = {}, math.huge
		for _, d in rides:GetChildren() do if d._props.Name == "BumperPost" then table.insert(posts, d.Position) end end
		for i = 1, #posts do for j = i + 1, #posts do nearest = math.min(nearest, (posts[i] - posts[j]).Magnitude - 5) end end
		check(#posts == 4 and nearest > 20, "the four bumpers stand well apart (nearest two " .. nearest .. " apart)")
	end)()
	;(function()
		local n, bouncy = 0, 0
		for _, d in rides:GetChildren() do
			if d._props.Name == "Peg" or d._props.Name == "MovingPeg" then
				n += 1
				local pp = d.CustomPhysicalProperties
				if pp and math.abs(pp.Elasticity - 0.6) < 0.01 then bouncy += 1 end
			end
		end
		check(n > 30 and bouncy == n, "every ordinary and moving peg is a little bouncy (" .. bouncy .. " of " .. n .. ")")
	end)()
	-- a capsule that never lands is ended for you
	prompts["CAPSULE DROP"].Triggered:Fire(me)
	pump(14)
	check(capsule() ~= nil and capsule().Anchored == false, "a capsule nobody drops lets go by itself after 10 seconds")
	pump(50)
	check(capsule() == nil and hum.PlatformStand == false, "a ride that goes on too long ends by itself")
	if prompts["CAPSULE SPIN"] then
	-- Capsule Spin
	prompts["CAPSULE SPIN"].Triggered:Fire(me)
	pump(3)
	check(capsule() ~= nil and capsule().Anchored == false and capsule().Position.Y > 110, "Capsule Spin launches you round the rail and over the top (" .. tostring(capsule() and capsule().Position) .. ")")
	capsule().CFrame = CFrame.new(111.5, 53, 6) -- over the middle cup
	pump(3.5)
	check(capsule() == nil and near(Vector3.new(35, 3.6, 0), 1), "a cup catches you, and you are set down by that ride's gate (" .. tostring(me.Character:GetPivot().Position) .. ")")
	prompts["CAPSULE SPIN"].Triggered:Fire(me)
	pump(3)
	capsule().CFrame = CFrame.new(111.5, 18, 6) -- the tray at the bottom
	pump(1.5)
	check(capsule() == nil, "missing every cup ends the ride at the tray")
	else
		check(rides:FindFirstChild("SpinBack") == nil, "Capsule Spin is switched off and not built")
	end
	hrp._props.CFrame = CFrame.new(0, 3.6, 15)
end)()
print("== the Squish Press")
;(function()
	local hrp = me.Character:FindFirstChild("HumanoidRootPart")
	local gui = me:FindFirstChild("PlayerGui")
	local press = carnival:FindFirstChild("SquishPress")
	check(press ~= nil and press:FindFirstChild("Ram") ~= nil and press:FindFirstChild("Bed") ~= nil, "the Squish Press is built")
	do
		local spots = 0
		for _, d in press:GetDescendants() do if d.ClassName == "SpotLight" and d.Range <= 30 then spots += 1 end end
		check(spots == 4, "four spotlights are aimed at the press, none reaching far across the plaza (" .. spots .. ")")
	end
	local Press = ReplicatedStorage.Remotes.PressSquishy
	local d = Data.get(me)
	local C = modules[Shared:FindFirstChild("Config")].value
	local function ask(id, rarity)
		local r
		task.spawn(function() r = Press.OnServerInvoke(me, id, rarity) end)
		pump(0.1)
		return r
	end
	-- nothing stands where the press is
	do
		-- half of a part's real width along the world's X and Z, however it is turned
		local function halfX(p) return (math.abs(p.CFrame.RightVector.X) * p.Size.X + math.abs(p.CFrame.UpVector.X) * p.Size.Y + math.abs(p.CFrame.LookVector.X) * p.Size.Z) / 2 end
		local function halfZ(p) return (math.abs(p.CFrame.RightVector.Z) * p.Size.X + math.abs(p.CFrame.UpVector.Z) * p.Size.Y + math.abs(p.CFrame.LookVector.Z) * p.Size.Z) / 2 end
		local bad
		for _, p in carnival:GetDescendants() do
			if isA(p.ClassName, "BasePart") and p.Transparency < 1 and not p:IsDescendantOf(press) and p.Position.Y > 0.5 and p.Position.Y < 16
				and math.abs(p.Position.X - 42) < 10 + halfX(p) and math.abs(p.Position.Z) < 11 + halfZ(p) and p.Size.X < 60 then
				bad = p.Name .. " at " .. tostring(p.Position)
			end
		end
		check(bad == nil, "nothing else stands within the press's space (" .. tostring(bad) .. ")")
	end
	d.inv = { Carrot = { 6, 5, 0, 0, 0 }, Bunny = { 3, 0, 0, 6, 0 } }
	d.colours.Carrot = { 9, 1, 1 }
	d.coins = 1000
	hrp._props.CFrame = CFrame.new(0, 3.6, 15)
	check(ask("Carrot", 1).error ~= nil and d.inv.Carrot[1] == 6, "the press refuses you from across the plaza")
	hrp._props.CFrame = CFrame.new(press.Pad.Position)
	do -- the player's screen learns the new collection
		local full
		task.spawn(function() full = ReplicatedStorage.Remotes.GetState.OnServerInvoke(me) end)
		ReplicatedStorage.Remotes.StateChanged:FireClient(me, full)
	end
	pump(0.2)
	-- the screen
	press.Pad:FindFirstChildOfClass("ProximityPrompt").Triggered:Fire(me)
	pump(0.5)
	local panels = gui:FindFirstChild("Panels")
	local cells, go = 0, nil
	for _, c in panels:GetDescendants() do
		if c.ClassName == "Frame" and string.sub(c._props.Name or "", 1, 6) == "Press_" then cells += 1 end
		if c.ClassName == "TextButton" and c._props.Name == "Go" then go = c end
	end
	GUISHOT("20-press", gui)
	check(panels.Enabled and cells == 3, "the press screen lists every squishy with extras, per star level up to Uncommon; Gold extras are not offered (" .. cells .. ")")
	check(go ~= nil and go.Parent._props.Name == "Press_Carrot_1" and textOf(go) == "100 Coins", "only the full one (5 extras) has a fee button: " .. tostring(go and textOf(go)))
	check(ask("Carrot", 2).error ~= nil, "4 extras are not enough")
	check(ask("Carrot", 5).error ~= nil and ask("Carrot", 1.5).error ~= nil and ask("Nope", 1).error ~= nil, "bad requests are refused")
	d.coins = 99
	check(ask("Carrot", 1).error ~= nil and d.inv.Carrot[1] == 6, "not enough Coins: refused and nothing taken")
	d.coins = 1000
	local seen
	ReplicatedStorage.Remotes.Pressed.OnClientEvent:Connect(function(...) seen = { ... } end)
	go.MouseButton1Click:Fire()
	pump(0.2)
	check(d.inv.Carrot[1] == 1 and d.inv.Carrot[2] == 6 and d.coins == 900, "five extras and 100 Coins went in, one 2-star came out, and you kept one (" .. d.inv.Carrot[1] .. ", " .. d.inv.Carrot[2] .. ", " .. d.coins .. ")")
	do local e = ECONOMY_LOG[#ECONOMY_LOG] check(e ~= nil and e.flow == "Sink" and e.amount == 100 and e.balance == 900 and e.sku == "Squish Press 1 star", "the press fee was reported as Coins spent") end
	check(d.colours.Carrot[1] == 9 and d.colours.Carrot[2] == 1, "pressing never touches colours")
	check(seen ~= nil and seen[2] == "Carrot" and seen[3] == 2, "everyone is told to play the slam")
	check(panels.Enabled == false, "the screen closes so you can watch")
	pump(0.5)
	local plate = press.Ram:FindFirstChild("Plate")
	check(plate.Position.Y < 3, "the plate is down on the bed half a second in (" .. tostring(plate.Position.Y) .. ")")
	check(ask("Carrot", 2).error ~= nil and d.inv.Carrot[2] == 6, "the press is busy during a slam")
	pump(0.5)
	local shown = 0
	for _, m in press:GetChildren() do if m.ClassName == "Model" and m._props.Name ~= "Ram" then shown += 1 end end
	check(shown == 1 and press:FindFirstChild("PressStars") ~= nil, "one second in, the new squishy stands on the bed under its stars (" .. shown .. ")")
	pump(3)
	shown = 0
	for _, m in press:GetChildren() do if m.ClassName == "Model" and m._props.Name ~= "Ram" then shown += 1 end end
	check(shown == 0 and math.abs(plate.Position.Y - 8.4) < 0.01 and press:FindFirstChild("PressStars") == nil, "afterwards the bed is clear and the plate is back up")
	-- up the ladder to Rare, where the press stops
	NOW += 5
	d.coins = 900
	local r = ask("Carrot", 2)
	check(r.ok and d.inv.Carrot[2] == 1 and d.inv.Carrot[3] == 1 and d.coins >= 400 and d.coins < 460, "2 stars to 3 costs 500 (" .. tostring(r.error) .. ", " .. tostring(d.coins) .. ")")
	NOW += 5
	d.coins = 100000
	d.inv.Carrot[3], d.inv.Bunny[4] = 9, 9
	check(ask("Carrot", 3).error ~= nil and d.inv.Carrot[3] == 9 and ask("Bunny", 4).error ~= nil and d.inv.Bunny[4] == 9 and d.coins >= 100000, "Rare cannot be pressed into Gold, nor Gold into Rainbow: those only come from capsules")
	d.inv.Carrot[3] = 1
	pump(4)
	do
		local left = {}
		for _, m in press:GetChildren() do if m.ClassName == "Model" and m._props.Name ~= "Ram" then table.insert(left, tostring(m._props.Name)) end end
		check(#left == 0, "two presses close together leave nothing on the bed (" .. table.concat(left, ",") .. ")")
	end
	d.inv.Bunny[5] = 9
	check(ask("Bunny", 5).error ~= nil, "Rainbow cannot be pressed further")
	-- paying the fee with Robux: only when short of Coins, and it pays the fee only
	do
		local Mkt = game:GetService("MarketplaceService")
		NOW += 5
		d.inv.Carrot = { 12, 3, 1, 0, 0 }
		d.pressPaid = { 0, 0, 0, 0 }
		d.coins = 0
		local function show()
			local full
			task.spawn(function() full = ReplicatedStorage.Remotes.GetState.OnServerInvoke(me) end)
			ReplicatedStorage.Remotes.StateChanged:FireClient(me, full)
			pump(0.2)
			if not panels.Enabled then
				press.Pad:FindFirstChildOfClass("ProximityPrompt").Triggered:Fire(me)
				pump(0.5)
			end
			return find(panels, function(c) return c.ClassName == "TextButton" and c._props.Name == "Go" and c.Parent._props.Name == "Press_Carrot_1" end)
		end
		local b = show()
		check(b ~= nil and string.find(textOf(b), "100 Coins", 1, true) ~= nil and string.find(textOf(b), "or 25 Robux", 1, true) ~= nil, "short of Coins, the fee button also shows the product's Robux price (" .. tostring(b and textOf(b)) .. ")")
		PROMPTED = nil
		b.MouseButton1Click:Fire()
		pump(0.2)
		check(PROMPTED == C.PressProducts[1] and d.inv.Carrot[1] == 12, "tapping it opens Roblox's buy window for that level's fee and presses nothing yet (" .. tostring(PROMPTED) .. ")")
		check(Mkt.ProcessReceipt({ PlayerId = 101, ProductId = C.PressProducts[1], PurchaseId = "sp1" }) == Enum.ProductPurchaseDecision.PurchaseGranted and d.pressPaid[1] == 1, "a paid press fee is kept")
		Mkt.ProcessReceipt({ PlayerId = 101, ProductId = C.PressProducts[1], PurchaseId = "sp1" })
		check(d.pressPaid[1] == 1, "the same receipt is never given twice")
		pump(0.3)
		b = find(panels, function(c) return c.ClassName == "TextButton" and c._props.Name == "Go" and c.Parent._props.Name == "Press_Carrot_1" end)
		check(panels.Enabled and b ~= nil and textOf(b) == "Press!", "the open press screen now reads Press! (" .. tostring(b and textOf(b)) .. ")")
		check(ask("Carrot", 2).error ~= nil, "a paid 1-star fee does not pay for another level, and extras are still needed")
		b.MouseButton1Click:Fire()
		pump(0.3)
		check(d.inv.Carrot[1] == 7 and d.inv.Carrot[2] == 4 and d.pressPaid[1] == 0 and d.coins < 60, "the paid fee is used: five extras in, one out, no Coins taken (" .. d.inv.Carrot[1] .. ", " .. d.coins .. ")")
		pump(4)
		NOW += 5
		d.coins = 5000
		b = show()
		check(b ~= nil and string.find(textOf(b), "Robux", 1, true) == nil, "with enough Coins no Robux price is shown (" .. tostring(b and textOf(b)) .. ")")
		check(#C.PressProducts == 4 and C.PressProducts[1] == 3752394529 and C.PressProducts[4] == 3752408388, "the four press products are Mac's")
		local close = find(panels, function(c) return c.ClassName == "TextButton" and textOf(c) == "X" end)
		close.MouseButton1Click:Fire()
		pump(0.2)
	end
	check(C.PressNeed == 5 and #C.PressFee == 2, "the press takes 5 and has two fees: into Uncommon and into Rare")
	hrp._props.CFrame = CFrame.new(0, 3.6, 15)
end)()
print("== coming back")
;(function()
	local C = modules[Shared:FindFirstChild("Config")].value
	local Away = modules[Server:FindFirstChild("Away")].value
	local T = 1800000000
	local fake = { coins = 0, gold = 0, shelf = {}, seen = 0, day = 0, jar = 0 }
	for i = 1, 8 do fake.shelf[i] = { "Carrot", 1 } end
	Away.arrive(fake, T)
	check(fake.jar == 0 and fake.day == Away.day(T) and not fake.gift and fake.seen == T, "a first visit fills no jar and gives no Gold capsule")
	Away.arrive(fake, T + 600)
	check(fake.jar == 96, "ten minutes away with 8 Commons saves 96 Coins, a tenth of the playing speed (" .. fake.jar .. ")")
	Away.arrive(fake, T + 600 + 7 * 86400)
	check(fake.jar == C.JarMax and C.JarMax == 300, "a week away fills the jar to 300 and no further (" .. fake.jar .. ")")
	check(not fake.gift and not fake.gifted and fake.gold == 0, "coming back on a later day no longer gives a Gold capsule by itself (it is day 2 of the Daily Prizes)")
	local coins = Away.collect(fake)
	check(coins == 300 and fake.coins == 300 and fake.gold == 0 and fake.jar == 0, "Collect gives the jar once")
	Away.collect(fake)
	check(fake.coins == 300, "a second Collect gives nothing")
	local old = { coins = 0, gold = 0, jar = 0, gift = true, gifted = true }
	Away.collect(old)
	check(old.gold == 1 and old.gift == false, "a Gold capsule that was already waiting on the welcome card can still be collected")
	local rich = { coins = 0, gold = 0, shelf = {}, seen = T, day = Away.day(T), jar = 0 }
	for i = 1, 8 do rich.shelf[i] = { "Carrot", 5 } end
	Away.arrive(rich, T + 3600)
	check(rich.jar == 300 and not rich.gift, "an hour away with the best shelf still stops at 300, and the same day gives no capsule")
	-- the seven Daily Prizes, one a day
	local cal = { coins = 0, gold = 0, decor = {} }
	local midnight = (Away.day(T) + 1) * 86400 - C.DayOffsetHours * 3600 -- the next midnight US Central
	check(Away.calReady(cal, T) == 1, "day 1 is ready at once")
	local p1 = Away.calCollect(cal, T)
	check(p1 and p1.coins == 50 and cal.coins == 50 and Away.calReady(cal, T + 60) == 0 and Away.calCollect(cal, T + 60) == nil, "day 1 gives 50 Coins, and nothing more that day")
	check(Away.calReady(cal, midnight - 60) == 0 and Away.calReady(cal, midnight + 60) == 2, "the day turns over at midnight US Central")
	Away.calCollect(cal, midnight + 60)
	check(cal.gold == 1 and cal.giftGold == true and cal.gifted == true and cal.coins == 50, "day 2 gives one Gold capsule and no Coins")
	check(Away.calReady(cal, midnight + 20 * 86400) == 3, "missing days loses nothing: the next visit gives day 3")
	local when = midnight + 20 * 86400
	for i = 3, 7 do
		Away.calCollect(cal, when)
		when += 86400
	end
	check(cal.coins == 375 and cal.gold == 1 and cal.decor.StarBalloon == true and cal.decor.Teddy == true and cal.cal == 7, "the whole week gives 375 Coins, one Gold capsule, the Star Balloon and the Giant Teddy (" .. cal.coins .. ")")
	check(Away.calReady(cal, when + 86400) == 0 and Away.calCollect(cal, when + 86400) == nil, "after day 7 there is nothing more")
	check(#C.Calendar == 7 and Decor.ById.StarBalloon ~= nil and Decor.ById.Teddy ~= nil and Decor.ById.Teddy.coins == nil and Decor.ById.Teddy.robux == nil and Decor.ById.StarBalloon.coins == nil and Decor.ById.StarBalloon.robux == nil, "the two calendar decorations exist and have no price")

	-- the card, the button and the arrow
	local d = Data.get(me)
	local keep = { d.coins, d.gold, d.free, d.tut, me:GetAttribute("PaidRandomOk") }
	local close = find(panels, function(c) return c.ClassName == "TextButton" and textOf(c) == "X" end)
	if panels.Enabled then close.MouseButton1Click:Fire() pump(0.2) end
	d.coins, d.gold, d.free, d.tut, d.jar, d.gift, d.giftGold = 1000, 0, 0, 2, 5, false, false
	me:SetAttribute("PaidRandomOk", false) -- a player Roblox restricts from paid random items
	ReplicatedStorage.Remotes.StateChanged:FireClient(me, state())
	pump(0.5)
	check(panels.Enabled == false and state().goldOn == false, "a jar with under 10 Coins stays quiet")
	d.jar, d.gift = 120, true
	ReplicatedStorage.Remotes.StateChanged:FireClient(me, state())
	pump(0.5)
	local collect = find(panels, function(c) return c.ClassName == "TextButton" and c._props.Name == "Collect" end)
	local n = find(panels, function(c) return c._props.Name == "Coins" end)
	check(panels.Enabled and collect ~= nil and n ~= nil and textOf(n) == "+120 Coins" and find(panels, function(c) return c._props.Name == "Gift" end) ~= nil, "the welcome-back card shows the jar, its Coins and the free Gold capsule")
	GUISHOT("6-welcome", gui)
	collect.MouseButton1Click:Fire()
	pump(0.5)
	check(panels.Enabled == false and d.coins >= 1120 and d.coins < 1400 and d.gold == 1 and d.jar == 0, "Collect adds the Coins and one Gold capsule (" .. d.coins .. ")")
	local st = state()
	check(st.goldOn == true and st.giftGold == true, "the free Gold capsule can be opened even by a player who may not buy one")
	local label = find(workspace, function(x) return x.ClassName == "TextLabel" and textOf(x) == "Free Gold capsule!" end)
	check(label ~= nil and label.Parent.Enabled == true, "the arrow points at the Gold machine")
	d.jar = 200
	ReplicatedStorage.Remotes.StateChanged:FireClient(me, state())
	pump(0.5)
	check(panels.Enabled == false, "the card shows once a visit")
	d.jar = 0
	hrp._props.CFrame = CFrame.new(0, 3.6, -30)
	pump(0.5)
	local b = button(hud, "Open Gold capsule")
	check(b ~= nil and b.Visible and textOf(b) == "Open Gold capsule (1)", "at the Gold machine the button opens it, with no price (" .. tostring(b and textOf(b)) .. ")")
	NOW += 2
	local r
	task.spawn(function() r = OpenCapsule.OnServerInvoke(me, "gold") end)
	st = state()
	check(r and not r.error and r.rarity >= 2 and d.gold == 0 and st.goldOn == false and st.giftGold == false, "it opens as a Gold capsule, and the buy button stays hidden from that player afterwards")
	d.coins, d.gold, d.free, d.tut = keep[1], keep[2], keep[3], keep[4]
	me:SetAttribute("PaidRandomOk", keep[5])
	hrp._props.CFrame = CFrame.new(0, 3.6, 15)
	ReplicatedStorage.Remotes.StateChanged:FireClient(me, state())
	pump(0.3)
end)()
if SCENE_ROOM ~= "" then -- the first tent as asked for: base = bare room, full = all Coin furniture, tycoon = every tent pad piece, floor2 = everything
	local data = Data.get(me) -- (the player left and came back, so this is a new record)
	for _, item in Decor.List do
		data.decor[item.id] = (SCENE_ROOM == "floor2" or (SCENE_ROOM == "tycoon" and item.pad == true) or (SCENE_ROOM == "full" and item.coins ~= nil and not item.upgrade and not item.pad and item.id ~= "Banner" and item.id ~= "Balloons")) or nil
	end
	data.colour = SCENE_PAINT
	Market.PromptGamePassPurchaseFinished:Fire(me, Decor.ById.Neon.pass, true)
	pump(1)
end
print("== scene for the preview picture")
DUMP(workspace)

do
	local seen, bad = {}, 0
	for _, e in ECONOMY_LOG do
		seen[(e.flow == "Source" and "+" or "-") .. string.match(e.sku, "^[^:]+")] = true
		if e.amount % 1 ~= 0 then bad += 1 end
	end
	local names = {}
	for k in seen do table.insert(names, k) end
	table.sort(names)
	print("economy events: " .. #ECONOMY_LOG .. " (" .. table.concat(names, ", ") .. ")")
	check(bad == 0 and seen["-Basic capsule"] and seen["-Decor"] and seen["-Squish Press 1 star"] and seen["+Shelf"], "Coins spent on capsules, decorations and the press, and Coins earned on the shelf, were all reported")
end
print("== a save from before the one ladder")
;(function()
	local SB = modules[Shared:FindFirstChild("SquishyBuilder")].value
	local C = modules[Shared:FindFirstChild("Config")].value
	local DataM = modules[Server:FindFirstChild("Data")].value
	local lk = SB.looks("Reindeer")
	local cols = {}
	for i = 1, #lk.names do cols[i] = 0 end
	cols[1], cols[lk.rainbow] = 1, 1
	local store = game:GetService("DataStoreService"):GetDataStore(C.DataStore)
	store:SetAsync("p_404", {
		coins = 50, opened = 14, free = 0, pity = 3, tut = 2, buddy = "Dragon", unstocked = 0,
		inv = { Carrot = { 3, 2, 0, 1, 0 }, Cow = { 4, 0, 0, 0, 0 }, Reindeer = { 0, 2, 0, 0, 0 }, Dragon = { 0, 0, 0, 0, 2 }, ["Gold Dragon"] = { 0, 0, 0, 0, 1 }, Santa = { 0, 0, 1, 0, 1 } },
		colours = { Reindeer = cols }, look = { Reindeer = lk.rainbow },
		shelf = { { "Dragon", 5 }, { "Santa", 5 }, { "Carrot", 4 } },
	})
	local vet = makePlayer(404, "Veteran")
	pump(1)
	local d = DataM.get(vet)
	local function row(id) return table.concat(d.inv[id], ",") end
	check(d.ladder == 2 and row("Carrot") == "3,2,1,0,0,0" and row("Cow") == "0,4,0,0,0,0", "an old save is carried over: an Epic becomes a Rare, and a squishy below its new home tier is lifted to it (" .. row("Carrot") .. " / " .. row("Cow") .. ")")
	check(row("Reindeer") == "0,2,0,0,1,0", "a Rainbow colour pulled before becomes a Rainbow squishy (" .. row("Reindeer") .. ")")
	check(row("Dragon") == "0,0,2,0,0,0" and row("Gold Dragon") == "0,0,0,1,0,0" and row("Santa") == "0,0,2,0,0,0", "the dragons move to their own tiers and nothing is lost (" .. row("Dragon") .. " / " .. row("Gold Dragon") .. ")")
	local okShelf = #d.shelf == 3
	for _, item in d.shelf do
		if not C.Rarities[item[2]] or (d.inv[item[1]][item[2]] or 0) < 1 then okShelf = false end
	end
	check(okShelf and d.shelf[1][1] == "Reindeer" and d.shelf[1][2] == 5, "the shelf keeps its three spots, restocked from the new ladder, best first")
	check(vet:GetAttribute("Buddy") == "Dragon|3|1", "the buddy follows at its new level (" .. tostring(vet:GetAttribute("Buddy")) .. ")")
	local board = find(carnival, function(x) return x.ClassName == "Model" and x._props.Name == "OddsBoard" end)
	local faces, sums = 0, {}
	if board then
		for _, g in board:GetDescendants() do
			if g.ClassName == "SurfaceGui" then
				faces += 1
				local sum = 0
				for _, bar in g:GetChildren() do sum += bar:GetAttribute("Chance") or 0 end
				table.insert(sums, sum)
			end
		end
	end
	check(board ~= nil and faces == 2 and math.abs(sums[1] - 100) < 1e-6 and math.abs(sums[2] - 100) < 1e-6, "the odds board by the machines has two sides, each a ladder adding up to 100%")
	local clash
	for _, p in carnival:GetDescendants() do
		if board and isA(p.ClassName, "BasePart") and p.Transparency < 1 and not p:IsDescendantOf(board) and p.Position.Y > 1 and p.Position.Y < 12
			and math.abs(p.Position.X - 14) < 6 + p.Size.X / 2 and math.abs(p.Position.Z + 12) < 1.5 + p.Size.Z / 2 and p.Size.X < 30 then
			clash = p.Name .. " at " .. tostring(p.Position)
		end
	end
	check(clash == nil, "nothing else stands where the odds board is (" .. tostring(clash) .. ")")
end)()
;(function() -- Mac, 2026-12-29: "Christmas stuff end on the new year"
	local function xmasIn(S)
		local n, chance = 0, 0
		for _, row in S.odds(nil) do
			for _, item in row.items do
				if S.ById[item.id].set == "Christmas" then n += 1 chance += item.chance end
			end
		end
		return n, chance
	end
	local function total(S)
		local sum = 0
		for _, row in S.odds(nil) do for _, item in row.items do sum += item.chance end end
		return sum
	end
	local MIDNIGHT = 1798783200 -- 2027-01-01 00:00 Central = 06:00 UTC
	SEASON_NOW = MIDNIGHT - 1
	local before = xmasIn(Squishies)
	check(before == 9 + 9 * 3 and not Squishies.away(Squishies.ById.Santa), "one second before midnight on January 1 (Central) all nine Christmas squishies are in capsules (" .. before .. ")")
	SEASON_NOW = MIDNIGHT
	local after, chance = xmasIn(Squishies)
	local picked
	for level = 1, 6 do
		for i = 0, 199 do
			if Squishies.pick(level, i / 200).set == "Christmas" then picked = level end
		end
	end
	check(after == 0 and chance == 0 and picked == nil and Squishies.away(Squishies.ById.Santa) and not Squishies.away(Squishies.ById.Carrot), "at midnight they leave the capsules and the Odds list, and nothing else does (" .. after .. ")")
	check(math.abs(total(Squishies) - 100) < 1e-6, "the odds still add up to 100% without them (" .. total(Squishies) .. ")")
	check(Squishies.Total == 143 and Squishies.dexCount({ Santa = { 0, 0, 1, 0, 0, 0 }, Snowman = { 1, 0, 0, 1, 0, 0 } }) == 3, "the Dex keeps them: same total, and the ones a player has still count")
	SEASON_NOW = 1827640800 - 1 -- 2027-12-01 00:00 Central, less a second
	check(xmasIn(Squishies) == 0, "they stay away all year")
	SEASON_NOW = 1827640800
	check(xmasIn(Squishies) == before, "and come back on December 1")
	SEASON_NOW = 1797789600
end)()
print(string.format("== done: %d failures, %d warnings", FAILS, WARNED))
