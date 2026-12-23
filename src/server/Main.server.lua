-- Squishy Carnival server. Step one of the plan: the opening two minutes.
--   join -> free capsule from the machine -> two more -> stock your tent's shelf -> shelf earns Coins.
-- The server decides every result. The client only shows it.
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Squishies = require(Shared.Squishies)
local Decor = require(Shared.Decor)
local World = require(script.Parent.World)
local Data = require(script.Parent.Data)
local TentDecor = require(script.Parent.TentDecor)

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local function remote(class, name)
	local r = Instance.new(class)
	r.Name = name
	r.Parent = remotes
	return r
end
local OpenCapsule = remote("RemoteFunction", "OpenCapsule") -- client asks to open one; returns the result
local GetState = remote("RemoteFunction", "GetState")
local StateChanged = remote("RemoteEvent", "StateChanged")
local Toast = remote("RemoteEvent", "Toast")
local CoinPop = remote("RemoteEvent", "CoinPop")
local ShowDex = remote("RemoteEvent", "ShowDex")
local StockShelf = remote("RemoteEvent", "StockShelf") -- client: I walked into my tent with new squishies
local Emote = remote("RemoteEvent", "Emote") -- client: show this emoji over my head
local SetBuddy = remote("RemoteEvent", "SetBuddy") -- client: this squishy follows me ("" puts it away)
local JobDone = remote("RemoteEvent", "JobDone") -- client: I did one of the four first-visit jobs
local SeenOffer = remote("RemoteEvent", "SeenOffer") -- client: the one-time pack offer was shown
local BuyDecor = remote("RemoteFunction", "BuyDecor") -- buy a Gift Shop decoration with Coins

local world = World.build()
remotes.Parent = ReplicatedStorage

local tentOf = {} -- [player] = tent
local lastOpen = {} -- [player] = time of the last capsule
local passes = {} -- [player] = { [decor id] = true } for the game passes they own
local rng = Random.new()

local function state(player, full)
	local data = Data.get(player)
	if not data then
		return nil
	end
	local tent = tentOf[player]
	local s = {
		coins = data.coins,
		free = data.free,
		opened = data.opened,
		pityLeft = Config.PityEvery - data.pity,
		dex = Squishies.dexCount(data.inv),
		total = Squishies.Total,
		unstocked = data.unstocked,
		tut = data.tut,
		tent = tent and tent.index or 0,
		shelfCount = #data.shelf,
	}
	if full then
		s.inv = data.inv
	end
	s.buddy = data.buddy
	s.jobs = {}
	for _, name in Decor.Jobs do
		if data.jobs[name] then
			table.insert(s.jobs, name)
		end
	end
	s.offered = data.offered
	-- every decoration this player has, as a list of ids
	s.decor = {}
	for _, item in Decor.List do
		if data.decor[item.id] or (passes[player] and passes[player][item.id]) or (item.dex and s.dex >= item.dex) then
			table.insert(s.decor, item.id)
		end
	end
	return s
end

-- Your buddy is the best one you own of the squishy you picked. Everyone's client reads this
-- attribute and builds the little follower.
local function showBuddy(player)
	local data = Data.get(player)
	local best = 0
	local row = data and data.buddy ~= "" and data.inv[data.buddy] or nil
	if row then
		for r = 1, #Config.Rarities do
			if (row[r] or 0) > 0 then
				best = r
			end
		end
	end
	player:SetAttribute("Buddy", best > 0 and (data.buddy .. "|" .. tostring(best)) or "")
end

---------------------------------------------------------------- gift shop decorations

local function owned(player)
	local data = Data.get(player)
	local dex = data and Squishies.dexCount(data.inv) or 0
	local out = {}
	for _, item in Decor.List do
		if (data and data.decor[item.id]) or (passes[player] and passes[player][item.id]) or (item.dex and dex >= item.dex) then
			out[item.id] = true
		end
	end
	return out
end

local function showDecor(player)
	local tent = tentOf[player]
	if tent then
		local has = owned(player)
		TentDecor.show(tent, has)
		tent.label.Text = (has.VIP and "VIP " or "") .. player.DisplayName .. "'s Shop"
	end
end

local function push(player, full)
	local s = state(player, full)
	if s then
		StateChanged:FireClient(player, s)
	end
end

---------------------------------------------------------------- capsules

local function pickRarity(minRarity)
	local total = 0
	for r = minRarity, #Config.Rarities do
		total += Config.Rarities[r].chance
	end
	local x = rng:NextNumber(0, total)
	for r = minRarity, #Config.Rarities do
		x -= Config.Rarities[r].chance
		if x <= 0 then
			return r
		end
	end
	return #Config.Rarities
end

local function roll(data)
	if data.opened == 0 then
		-- a new player's first capsule is free, so a fixed result is allowed: always a Rare starter
		local id = Config.StarterChoices[rng:NextInteger(1, #Config.StarterChoices)]
		return id, Config.StarterRarity
	end
	-- the lucky streak gives exactly a Rare, never a free shot at Epic or Legendary
	local rarity = data.pity >= Config.PityEvery - 1 and Config.PityRarity or pickRarity(1)
	local id = Squishies.List[rng:NextInteger(1, #Squishies.List)].id
	return id, rarity
end

local function nearMachine(player)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return false
	end
	return (hrp.Position - world.machine.PrimaryPart.Position).Magnitude <= Config.MachineRange
end

OpenCapsule.OnServerInvoke = function(player)
	local data = Data.get(player)
	if not data then
		return { error = "Loading..." }
	end
	local now = os.clock()
	if lastOpen[player] and now - lastOpen[player] < 1 then
		return { error = "Slow down!" }
	end
	if not nearMachine(player) then
		return { error = "Get closer!" }
	end
	local wasFree = data.free > 0
	if not wasFree and data.coins < Config.BasicPrice then
		return { error = "Not enough Coins" }
	end
	lastOpen[player] = now

	local id, rarity = roll(data)
	if wasFree then
		data.free -= 1
	else
		data.coins -= Config.BasicPrice
	end
	data.opened += 1
	data.pity = rarity >= Config.PityRarity and 0 or data.pity + 1
	local row = data.inv[id]
	if not row then
		row = { 0, 0, 0, 0, 0 }
		data.inv[id] = row
	end
	local isNew = row[rarity] == 0
	row[rarity] += 1
	data.unstocked += 1
	if data.tut == 0 and data.free == 0 then
		data.tut = 1
	end

	local setHave, setTotal = 0, 0
	local set = Squishies.ById[id].set
	for _, s in Squishies.List do
		if s.set == set then
			setTotal += #Config.Rarities
			local r2 = data.inv[s.id]
			if r2 then
				for r = 1, #Config.Rarities do
					if (r2[r] or 0) > 0 then
						setHave += 1
					end
				end
			end
		end
	end

	-- your very first squishy starts following you straight away
	if data.buddy == "" then
		data.buddy = id
	end
	showBuddy(player)
	if isNew then
		showDecor(player) -- a new Dex entry can earn the Trophy Case
	end

	if rarity == #Config.Rarities then
		Toast:FireAllClients(player.DisplayName .. " found a Legendary " .. id .. "!", rarity)
	end

	local s = state(player, true)
	push(player, true)
	return {
		id = id,
		rarity = rarity,
		isNew = isNew,
		count = row[rarity],
		setLeft = setTotal - setHave,
		wasFree = wasFree,
		-- "1 in N": how rare this exact pull is in a Basic capsule
		oneIn = math.floor(100 / (Config.Rarities[rarity].chance / #Squishies.List) + 0.5),
		state = s,
	}
end

GetState.OnServerInvoke = function(player)
	for _ = 1, 100 do
		if Data.get(player) then
			break
		end
		task.wait(0.1)
	end
	return state(player, true)
end

---------------------------------------------------------------- tent shops

local function showShelf(tent, player, data)
	for i, slot in tent.slots do
		local item = data and data.shelf[i]
		slot:SetAttribute("Owner", player and player.UserId or 0)
		slot:SetAttribute("Rarity", item and item[2] or 0)
		slot:SetAttribute("Squishy", item and item[1] or "")
	end
end

-- The shelf shows your best squishies: rarest first, one of each kind.
local function stock(player)
	local data, tent = Data.get(player), tentOf[player]
	if not data or not tent then
		return
	end
	local all = {}
	for _, s in Squishies.List do
		local row = data.inv[s.id]
		if row then
			for r = 1, #Config.Rarities do
				if (row[r] or 0) > 0 then
					table.insert(all, { s.id, r, s.index })
				end
			end
		end
	end
	table.sort(all, function(a, b)
		if a[2] ~= b[2] then
			return a[2] > b[2]
		end
		return a[3] < b[3]
	end)
	data.shelf = {}
	for i = 1, math.min(Config.ShelfSlots, #all) do
		data.shelf[i] = { all[i][1], all[i][2] }
	end
	data.unstocked = 0
	local first = data.tut < 2 and #data.shelf > 0
	if first then
		data.tut = 2
	end
	showShelf(tent, player, data)
	push(player)
	if first then
		ShowDex:FireClient(player)
	end
end

-- Walking into your tent with new squishies stocks the shelf. No button to find or read.
StockShelf.OnServerEvent:Connect(function(player)
	local data, tent = Data.get(player), tentOf[player]
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if data and tent and hrp and data.unstocked > 0 and (hrp.Position - tent.shelf.Position).Magnitude <= 24 then
		stock(player)
	end
end)

---------------------------------------------------------------- emoji and buddies

local EMOJI = { "❤️", "😀", "👍", "😢", "😂", "💩" }
local lastEmote = {}
Emote.OnServerEvent:Connect(function(player, index)
	local now = os.clock()
	if type(index) ~= "number" or not EMOJI[index] or (lastEmote[player] and now - lastEmote[player] < 1) then
		return
	end
	lastEmote[player] = now
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	if not head then
		return
	end
	local old = head:FindFirstChild("Emote")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "Emote"
	gui.Size = UDim2.fromScale(3.2, 3.2)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0)
	gui.MaxDistance = 90
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Text = EMOJI[index]
	label.Parent = gui
	gui.Parent = head
	task.delay(3, function()
		gui:Destroy()
	end)
end)

SetBuddy.OnServerEvent:Connect(function(player, id)
	local data = Data.get(player)
	if not data or type(id) ~= "string" then
		return
	end
	if id ~= "" and not (Squishies.ById[id] and data.inv[id]) then
		return
	end
	data.buddy = id
	showBuddy(player)
	push(player)
end)

-- The four first-visit jobs fill the wait before the fourth capsule. The prize is a decoration,
-- never Coins or capsules (Mac's rule).
JobDone.OnServerEvent:Connect(function(player, name)
	local data = Data.get(player)
	if not data or type(name) ~= "string" or not table.find(Decor.Jobs, name) or data.jobs[name] or data.tut < 2 then
		return
	end
	data.jobs[name] = true
	local all = true
	for _, job in Decor.Jobs do
		all = all and data.jobs[job] == true
	end
	if all and not data.decor.Ribbon then
		data.decor.Ribbon = true
		showDecor(player)
		Toast:FireClient(player, "You won the Welcome Ribbon!")
	end
	push(player)
end)

SeenOffer.OnServerEvent:Connect(function(player)
	local data = Data.get(player)
	if data then
		data.offered = true
	end
end)

local function giveTent(player)
	for _, tent in world.tents do
		if not tent.owner then
			tent.owner = player
			tentOf[player] = tent
			tent.model:SetAttribute("Owner", player.UserId)
			return tent
		end
	end
	return nil
end

for _, tent in world.tents do
	tent.prompt.Triggered:Connect(function(player)
		if tent.owner == player then
			stock(player)
		end
	end)
end

task.spawn(function()
	while true do
		task.wait(Config.PayoutSeconds)
		for _, player in Players:GetPlayers() do
			local data = Data.get(player)
			if data and tentOf[player] and #data.shelf > 0 then
				local pay = 0
				for _, item in data.shelf do
					pay += Config.Rarities[item[2]].earn
				end
				data.coins += pay
				CoinPop:FireClient(player, pay)
				push(player)
			end
		end
	end
end)

---------------------------------------------------------------- gift shop buying

BuyDecor.OnServerInvoke = function(player, id)
	local data = Data.get(player)
	local item = type(id) == "string" and Decor.ById[id] or nil
	if not data or not item then
		return { error = "Try again in a moment." }
	end
	if not item.coins then
		return { error = "That one is bought with Robux." }
	end
	if data.decor[id] then
		return { error = "You already have it!" }
	end
	if data.coins < item.coins then
		return { error = "You need " .. tostring(item.coins - data.coins) .. " more Coins." }
	end
	data.coins -= item.coins
	data.decor[id] = true
	showDecor(player)
	return { ok = true, state = state(player) }
end

-- Robux decorations are game passes. Roblox tells us when one is bought, and we also ask on joining.
local function grantPass(player, item)
	passes[player] = passes[player] or {}
	if not passes[player][item.id] then
		passes[player][item.id] = true
		showDecor(player)
		push(player)
	end
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, bought)
	if not bought then
		return
	end
	for _, item in Decor.List do
		if item.pass == passId and passId > 0 then
			grantPass(player, item)
			Toast:FireClient(player, item.name .. " is in your tent!")
		end
	end
end)

local function checkPasses(player)
	for _, item in Decor.List do
		if (item.pass or 0) > 0 then
			local ok, has = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, item.pass)
			end)
			if ok and has and player.Parent then
				grantPass(player, item)
			end
		end
	end
end

---------------------------------------------------------------- players

local function onJoin(player)
	local data = Data.load(player)
	if not player.Parent then
		Data.release(player)
		return
	end
	local tent = giveTent(player)
	if tent then
		showShelf(tent, player, data)
	end
	showDecor(player)
	showBuddy(player)
	push(player, true)
	task.spawn(checkPasses, player)
end

Players.PlayerAdded:Connect(onJoin)
for _, player in Players:GetPlayers() do
	task.spawn(onJoin, player)
end

Players.PlayerRemoving:Connect(function(player)
	local tent = tentOf[player]
	if tent then
		tent.owner = nil
		tent.label.Text = "Open shop"
		tent.prompt.Enabled = false
		tent.model:SetAttribute("Owner", 0)
		showShelf(tent, nil, nil)
		TentDecor.show(tent, nil)
	end
	tentOf[player] = nil
	passes[player] = nil
	lastEmote[player] = nil
	lastOpen[player] = nil
	Data.release(player)
end)

Data.start()
print(Config.GameName .. " server ready")
