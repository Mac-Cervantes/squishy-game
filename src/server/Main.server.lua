-- Squishy Carnival server. Step one of the plan: the opening two minutes.
--   join -> free capsule from the machine -> two more -> stock your tent's shelf -> shelf earns Coins.
-- The server decides every result. The client only shows it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Squishies = require(Shared.Squishies)
local World = require(script.Parent.World)
local Data = require(script.Parent.Data)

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

local world = World.build()
remotes.Parent = ReplicatedStorage

local tentOf = {} -- [player] = tent
local lastOpen = {} -- [player] = time of the last capsule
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
	return s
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

local function giveTent(player)
	for _, tent in world.tents do
		if not tent.owner then
			tent.owner = player
			tentOf[player] = tent
			tent.label.Text = player.DisplayName .. "'s Shop"
			tent.prompt.Enabled = true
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
	push(player, true)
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
	end
	tentOf[player] = nil
	lastOpen[player] = nil
	Data.release(player)
end)

Data.start()
print(Config.GameName .. " server ready")
