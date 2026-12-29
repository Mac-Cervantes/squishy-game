-- Squishy Carnival server. Step one of the plan: the opening two minutes.
--   join -> free capsule from the machine -> two more -> stock your tent's shelf -> shelf earns Coins.
-- The server decides every result. The client only shows it.
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local PolicyService = game:GetService("PolicyService")
local AnalyticsService = game:GetService("AnalyticsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Squishies = require(Shared.Squishies)
local Decor = require(Shared.Decor)
local Builder = require(Shared.SquishyBuilder)
local World = require(script.Parent.World)
local Data = require(script.Parent.Data)
local Away = require(script.Parent.Away)
local TentDecor = require(script.Parent.TentDecor)
local Rides = require(script.Parent.Rides)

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
local SetTentColour = remote("RemoteEvent", "SetTentColour") -- client: paint my tent (index into Config.TentColours, 0 = as it came)
local SetLook = remote("RemoteEvent", "SetLook") -- client: show this colour of this squishy (one I own)
local DevPull = remote("RemoteFunction", "DevPull") -- creator only: preview a reveal of a chosen rarity; nothing is saved
local Feed = remote("RemoteEvent", "Feed") -- server: someone just got this squishy (userId, id, rarity, look); drawn as a line in the top right
local PressSquishy = remote("RemoteFunction", "PressSquishy") -- client: press five extras of this squishy at these stars into one at the next
local Pressed = remote("RemoteEvent", "Pressed") -- server: the Squish Press just made this (userId, id, new rarity); every client plays the slam
local CollectJar = remote("RemoteEvent", "CollectJar") -- client: I tapped Collect on the welcome-back card
local CollectDaily = remote("RemoteEvent", "CollectDaily") -- client: I tapped Collect on the Daily Prizes card
local PrizeReveal = remote("RemoteEvent", "PrizeReveal") -- server: you just won this squishy outside a capsule; play its reveal card
local CollectGoal = remote("RemoteEvent", "CollectGoal") -- client: I tapped Collect on a goal's prize card
local PadBought = remote("RemoteEvent", "PadBought") -- server, to everyone: this player's pad just bought a tent piece (userId, id, name, stars or false, tent cf, tent colour)
local SpotBought = remote("RemoteEvent", "SpotBought") -- server: your step on the pad opened shelf spot N
local ShowOff = remote("RemoteEvent", "ShowOff") -- client: my reveal closed, hold my new squishy up for everyone

local world = World.build()
Rides.start(world, remote) -- the two free capsule rides (Capsule Drop and Capsule Spin)
remotes.Parent = ReplicatedStorage

local tentOf = {} -- [player] = tent

-- Every Coin earned or spent, reported to Roblox's Economy page (Creator Dashboard > Monetization > Economy):
-- top sources, top sinks and wallet balance. Called after data.coins has changed. Changes nothing in play.
local function economy(player, data, earned, amount, kind, sku)
	if amount <= 0 then
		return
	end
	local flow = earned and Enum.AnalyticsEconomyFlowType.Source or Enum.AnalyticsEconomyFlowType.Sink
	local balance = data.coins
	task.spawn(function()
		local ok, err = pcall(function()
			AnalyticsService:LogEconomyEvent(player, flow, "Coins", amount, balance, kind.Name, sku)
		end)
		if not ok then
			warn("economy event not sent:", err)
		end
	end)
end
-- The shelf pays every few seconds, so its Coins are added up and reported once a minute (and on leaving),
-- which keeps well inside Roblox's limit on events per minute.
local shelfEarned = {} -- [player] = Coins from the shelf not yet reported
local function reportShelf(player, data)
	local amount = shelfEarned[player]
	shelfEarned[player] = nil
	if amount and data then
		economy(player, data, true, amount, Enum.AnalyticsEconomyTransactionType.Gameplay, "Shelf")
	end
end
local lastOpen = {} -- [player] = time of the last capsule
-- The first visit as steps on Roblox's onboarding funnel chart (Creator Dashboard > Analytics > Funnels), so
-- Mac can see where new players leave. Each step is sent once per player, in order, and changes nothing in play.
local FUNNEL = { "Joined", "Capsule 1", "Capsule 2", "Capsule 3", "Shelf stocked", "Capsule 4", "Capsule 6", "Capsule 10" }
local CAPSULE_STEP = { [1] = 2, [2] = 3, [3] = 4, [4] = 6, [6] = 7, [10] = 8 }
local function funnel(player, data, step)
	if not step or (data.funnel or 0) >= step then
		return
	end
	data.funnel = step
	task.spawn(function()
		local ok, err = pcall(function()
			AnalyticsService:LogOnboardingFunnelStepEvent(player, step, FUNNEL[step])
		end)
		if not ok then
			warn("funnel step not sent:", err)
		end
	end)
end

local lastPull = {} -- [player] = { id, rarity, time } of the capsule they just opened
local passes = {} -- [player] = { [decor id] = true } for the game passes they own
local rng = Random.new()

-- How many capsules this player has bought with Coins. Saves from before 2026-12-25 have no count: they
-- are taken to have bought every capsule after the three free ones, so old players pay the full price.
local function boughtCount(data)
	return data.bought or math.max(0, (data.opened or 0) - 3)
end

local function state(player, full)
	local data = Data.get(player)
	if not data then
		return nil
	end
	local tent = tentOf[player]
	local s = {
		coins = data.coins,
		gold = data.gold or 0,
		paid = data.paid or 0,
		-- the Robux offer on the Coin machine waits until the player has bought a capsule with Coins, so a new
		-- player's first sight after the free capsules is never a Robux price (Mac, 2026-12-25)
		basicOn = Config.BasicProductId ~= 0 and player:GetAttribute("PaidRandomOk") == true and boughtCount(data) > 0,
		price = Config.basicPrice(boughtCount(data)),
		rode = data.rode == true,
		goldSoon = Config.GoldProductId == 0, -- the machine is built but not selling yet
		-- a Gold capsule already in hand can always be opened: the free one for coming back costs no Robux, so
		-- it is not a paid random item, and a player Roblox restricts still never sees the buy button
		goldOn = (Config.GoldProductId ~= 0 and player:GetAttribute("PaidRandomOk") == true) or (data.gold or 0) > 0,
		jar = data.jar or 0,
		gift = data.gift == true,
		giftGold = data.giftGold == true and (data.gold or 0) > 0,
		cal = Away.calReady(data, os.time()), -- the Daily Prize waiting to be collected (0 = none today)
		free = data.free,
		opened = data.opened,
		pityLeft = Config.PityEvery - data.pity,
		dex = Squishies.dexCount(data.inv),
		total = Squishies.Total,
		unstocked = data.unstocked,
		tut = data.tut,
		tent = tent and tent.index or 0,
		shelfCount = #data.shelf,
		spots = data.spots, -- shelf spots opened so far
		spotPrice = Config.spotPrice(data.spots), -- Coins for the next one (nil = all eight are open)
		goal = data.goal or 0, -- how many of Config.Goals have been collected
	}
	-- what the shelf pays each payout, for the small rate line under the Coin counter
	s.earn = 0
	if tent then
		for _, item in data.shelf do
			s.earn += Config.Rarities[item[2]].earn
		end
	end
	if full then
		s.inv = data.inv
	end
	s.buddy = data.buddy
	s.pressPaid = data.pressPaid or { 0, 0, 0, 0 }
	if full then
		s.colours = data.colours
		s.look = data.look
	end
	s.colour = data.colour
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
	player:SetAttribute("Buddy", best > 0 and (data.buddy .. "|" .. tostring(best) .. "|" .. tostring(Builder.lookFor(data.buddy, best, data.look[data.buddy]))) or "")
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

-- Every squishy the player has, rarest first, one of each kind and rarity.
local function ranked(data)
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
	return all
end

local function paint(tent, colour)
	for _, p in tent.tints do
		p.Color = colour
	end
	tent.paintRoom(colour) -- the room inside follows the tent's paint
end

local function showDecor(player)
	local tent = tentOf[player]
	if tent then
		local has = owned(player)
		local data = Data.get(player)
		local colour = data and Config.TentColours[data.colour] or tent.colour
		paint(tent, colour)
		TentDecor.show(tent, has, { colour = colour, display = data and ranked(data) or {}, looks = data and data.look or {}, lookFor = Builder.lookFor, ownerId = player.UserId, stars = data and Config.tentStars(data.decor) or 0 })
		tent.label.Text = (has.VIP and "VIP " or "") .. player.DisplayName .. "'s Shop"
	end
end

local function push(player, full)
	local s = state(player, full)
	if s then
		StateChanged:FireClient(player, s)
	end
end

-- Capsule Drop's grand prize slot (Mac: "Grand prize can be a capsule"): one free capsule, the same kind
-- the machine gives a new player. The ride costs nothing, so this is not a paid random item. Capped per
-- player so riding does not replace buying capsules with Coins.
-- the first ride ends the new player's "Free ride!" arrow
Rides.onRide = function(player)
	local data = Data.get(player)
	if data and not data.rode then
		data.rode = true
		push(player)
	end
end
Rides.onFun = function(player, text) -- a smiley slot's show-off effect: only tell the player
	Toast:FireClient(player, text)
end
Rides.onGrand = function(player)
	local data = Data.get(player)
	if not data then
		return false
	end
	local now = os.time()
	if now - (data.grandAt or 0) < Config.RideGrandMinutes * 60 then
		-- (Mac: "Chicken dinner prize doesn't work I won but I never got it") A win inside the wait used to
		-- give nothing and say nothing, which looked broken. It still gives nothing, but says when.
		local minutes = math.max(1, math.ceil((Config.RideGrandMinutes * 60 - (now - (data.grandAt or 0))) / 60))
		Toast:FireClient(player, "⭐ Grand prize again in " .. tostring(minutes) .. " min")
		return false
	end
	data.grandAt = now
	data.free += 1
	-- (Mac, 2026-12-26: "Chicken dinner should be a bucket of fried chicken", "Add them plz") the grand prize also
	-- gives the Chicken Dinner squishy, which no capsule holds: one Common, in its one colour.
	local id = Config.RidePrize
	local row = data.inv[id]
	if not row then
		row = { 0, 0, 0, 0, 0, 0 }
		data.inv[id] = row
	end
	local isNew = row[1] == 0
	row[1] += 1
	local cols = data.colours[id]
	if not cols then
		cols = {}
		data.colours[id] = cols
	end
	cols[1] = (cols[1] or 0) + 1
	data.unstocked += 1
	if data.buddy == "" then
		data.buddy = id
		showBuddy(player)
	end
	if isNew then
		showDecor(player) -- a new Dex entry can earn the Trophy Case
	end
	push(player, true)
	Toast:FireClient(player, "Winner winner, Chicken Dinner! You won the bucket and a free capsule!")
	-- (Mac: "it should just pop up") The bucket's reveal card opens by itself once the ride has set the
	-- player down, the same card a capsule ends on.
	local count = row[1]
	task.delay(2.6, function()
		if player.Parent and Data.get(player) == data then
			lastPull[player] = { id, 1, os.clock(), 1 }
			PrizeReveal:FireClient(player, {
				id = id, rarity = 1, isNew = isNew, look = 1, lookName = "Classic", newLook = false,
				count = count, setLeft = 0, wasFree = true, note = "⭐ Capsule Drop grand prize",
				state = state(player, true),
			})
		end
	end)
	return true
end

---------------------------------------------------------------- capsules

-- One roll on the ladder: the level, then one of that level's squishies (by weight). chances = percent per
-- level (nil = a Basic capsule's).
local function rollFrom(chances)
	local x = rng:NextNumber(0, 100)
	local level = 1
	for l, rar in Config.Rarities do
		local chance = chances and (chances[l] or 0) or rar.chance
		if chance > 0 then
			level = l -- so a rounding crumb at the very end lands on the last level that can come out
			x -= chance
			if x <= 0 then
				break
			end
		end
	end
	return Squishies.pick(level, rng:NextNumber()).id, level
end

local function rollGold()
	return rollFrom(Config.GoldChances)
end

local function roll(data)
	if data.opened == 0 then
		-- a new player's first capsule is free, so a fixed result is allowed: always one of the Rare starters
		local id = Config.StarterChoices[rng:NextInteger(1, #Config.StarterChoices)]
		return id, Squishies.ById[id].tier
	end
	-- the lucky streak gives exactly a Rare, never a free shot at Gold, Rainbow or Glow
	if data.pity >= Config.PityEvery - 1 then
		return Squishies.pick(Config.PityRarity, rng:NextNumber()).id, Config.PityRarity
	end
	return rollFrom(nil)
end

-- The colour that comes with a pull: Gold, Rainbow and Glow are their level's colour; below them it is one of
-- the squishy's everyday colours, equal chances (only how it looks, so it is not part of the odds).
local function pickLook(id, level)
	local looks = Builder.looks(id)
	if not looks or Squishies.ById[id].oneColour then
		return 1
	end
	if level > Config.TopPlain then
		return Builder.lookFor(id, level)
	end
	return rng:NextInteger(1, looks.gold - 1)
end

local function nearMachine(player)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return false
	end
	return (hrp.Position - world.machine.PrimaryPart.Position).Magnitude <= Config.MachineRange
end

OpenCapsule.OnServerInvoke = function(player, kind)
	local gold = kind == "gold"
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
	local wasFree = not gold and data.free > 0
	local id, rarity
	if gold then
		-- a Gold capsule already paid for with Robux (ProcessReceipt). It never touches Coins, free capsules
		-- or the lucky streak.
		if (data.gold or 0) < 1 then
			return { error = "Buy a Gold capsule first" }
		end
		lastOpen[player] = now
		id, rarity = rollGold()
		data.gold -= 1
		data.giftGold = false
		data.opened += 1
	else
		-- a Basic capsule already paid for with Robux is used before Coins, so it can never be left stranded
		local usePaid = not wasFree and (data.paid or 0) > 0
		local price = Config.basicPrice(boughtCount(data))
		if not wasFree and not usePaid and data.coins < price then
			return { error = "Not enough Coins" }
		end
		lastOpen[player] = now
		id, rarity = roll(data)
		if wasFree then
			data.free -= 1
		elseif usePaid then
			data.paid -= 1
		else
			data.bought = boughtCount(data) + 1
			data.coins -= price
			economy(player, data, false, price, Enum.AnalyticsEconomyTransactionType.Shop, "Basic capsule")
		end
		data.opened += 1
		data.pity = rarity >= Config.PityRarity and 0 or data.pity + 1
	end
	local row = data.inv[id]
	if not row then
		row = { 0, 0, 0, 0, 0, 0 }
		data.inv[id] = row
	end
	local isNew = (row[rarity] or 0) == 0
	row[rarity] = (row[rarity] or 0) + 1
	-- its colour
	local look = pickLook(id, rarity)
	local looks = Builder.looks(id)
	local cols = data.colours[id]
	if not cols then
		cols = {}
		data.colours[id] = cols
	end
	for i = 1, looks and #looks.names or 1 do
		cols[i] = cols[i] or 0
	end
	local newLook = (cols[look] or 0) == 0
	cols[look] = (cols[look] or 0) + 1
	-- a colour you did not have goes on show; so does Gold or Rainbow whenever you pull one
	if newLook or (looks and look >= looks.gold) then
		data.look[id] = look
	end
	data.unstocked += 1
	funnel(player, data, CAPSULE_STEP[data.opened])
	if data.tut == 0 and data.free == 0 then
		data.tut = 1
	end

	local setHave, setTotal = 0, 0
	local set = Squishies.ById[id].set
	for _, s in Squishies.List do
		if s.set == set then
			local r2 = data.inv[s.id]
			for _, level in Squishies.levels(s) do
				setTotal += 1
				if r2 and (r2[level] or 0) > 0 then
					setHave += 1
				end
			end
		end
	end

	-- your very first squishy starts following you straight away
	if data.buddy == "" then
		data.buddy = id
	end
	showBuddy(player)
	lastPull[player] = { id, rarity, os.clock(), look }
	if isNew then
		showDecor(player) -- a new Dex entry can earn the Trophy Case
	end

	if rarity == #Config.Rarities then
		Toast:FireAllClients(player.DisplayName .. " found a Glow " .. (string.gsub(id, "^Glow ", "")) .. "!", rarity)
	end

	local s = state(player, true)
	push(player, true)
	return {
		id = id,
		rarity = rarity,
		isNew = isNew,
		look = look,
		lookName = looks and looks.names[look] or "Classic",
		newLook = newLook and look > 1,
		count = row[rarity],
		setLeft = setTotal - setHave,
		wasFree = wasFree,
		gold = gold,
		-- "1 in N": how rare this exact pull is in the capsule it came from
		oneIn = math.floor(100 / Squishies.chanceOf(id, rarity, gold and Config.GoldChances or nil) + 0.5),
		state = s,
	}
end

-- Dev mode (Mac: "Give me a dev mode or something only I can do or see"). Only the account that owns the game:
-- the check is made here on the server, so nobody else can use it even by sending the request themselves.
-- A preview plays the whole reveal, show-off, crowd and feed line, but gives nothing: no squishy, no Coins, no save.
local function isDev(player)
	local ok, yes = pcall(function()
		return game.CreatorType == Enum.CreatorType.User and game.CreatorId > 0 and player.UserId == game.CreatorId
	end)
	return ok and yes == true
end
DevPull.OnServerInvoke = function(player, rarity, dragon)
	if not isDev(player) then
		return { error = "" }
	end
	if type(rarity) ~= "number" or not Config.Rarities[rarity] or rarity % 1 ~= 0 then
		return { error = "" }
	end
	local data = Data.get(player)
	if not data then
		return { error = "" }
	end
	local pool = Squishies.pool(rarity)
	local id = pool[rng:NextInteger(1, #pool)].id -- any squishy of that level, equal chances, so each can be seen
	if dragon then
		local dragons = {}
		for _, sq in Squishies.List do
			if sq.fire then
				table.insert(dragons, sq.id)
			end
		end
		id = dragons[rng:NextInteger(1, #dragons)]
		rarity = Squishies.ById[id].tier
	end
	local looks = Builder.looks(id)
	local look = pickLook(id, rarity)
	lastPull[player] = { id, rarity, os.clock(), look }
	return {
		id = id, rarity = rarity, isNew = true, look = look, lookName = looks and looks.names[look] or "Classic", newLook = look > 1,
		count = 1, setLeft = 0, wasFree = true, preview = true,
		oneIn = math.floor(100 / Squishies.chanceOf(id, rarity) + 0.5),
		state = state(player, true),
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

-- 4000 -> "4,000"
local function commas(n)
	local s = tostring(math.floor(n))
	local out = string.gsub(string.reverse(s), "(%d%d%d)", "%1,")
	out = string.reverse(out)
	return (string.gsub(out, "^,", ""))
end

local PAD_GREEN, PAD_RED = Color3.fromRGB(77, 255, 134), Color3.fromRGB(255, 70, 85)
-- The tags in the cubbies that are still to buy, and the green pad that sells the next one. Everyone can
-- see them in anyone's tent; only the owner's step buys.
local function showSpots(tent, data)
	local spots = data and data.spots or Config.ShelfSlots
	local price = data and Config.spotPrice(spots) or nil
	for n, tag in tent.spotTags do
		local closed = n > spots
		tag.gui.Enabled = closed
		if closed then
			local nextOne = n == spots + 1
			tag.lock.Visible = not nextOne
			tag.plus.Visible = nextOne
			tag.price.Text = tostring(Config.spotPrice(n - 1))
		end
	end
	local pad = tent.pad
	pad.Transparency = price and 0.15 or 1
	pad.CanTouch = price ~= nil
	tent.padGui.Enabled = price ~= nil
	if price then
		-- on the floor in front of the cubby it opens
		local x = -5.25 + (spots % 4) * 3.5 -- the cubbies are four to a row (World: tent)
		pad.CFrame = tent.cf * CFrame.new(x, 0.5, 2.6) * CFrame.Angles(0, 0, math.pi / 2)
		tent.padName.Text = "Shelf spot " .. tostring(spots + 1)
		tent.padPrice.Text = tostring(price)
	end
	-- the pad out the front: the tent's next piece (Config.TentPads), once every shelf spot is open
	local nextId = data and data.tut >= 2 and spots >= Config.ShelfSlots and Config.nextPad(data.decor) or nil
	local piece = nextId and Decor.ById[nextId]
	tent.tpad.Transparency = piece and 0.15 or 1
	tent.tpad.CanTouch = piece ~= nil
	tent.tpadGui.Enabled = piece ~= nil
	if piece then
		tent.tpadName.Text = piece.name
		tent.tpadPrice.Text = commas(piece.coins) .. " Coins"
	end
	-- Red while its owner cannot pay yet, green once they can, as in other tycoon games (Mac, 2026-12-28:
	-- "Other tycoon games have a red button when it's too expensive"). Kept up to date by the loop below.
	local coins = data and data.coins or 0
	local spotOk = price == nil or coins >= price
	local pieceOk = piece == nil or coins >= piece.coins
	tent.pad.Color = spotOk and PAD_GREEN or PAD_RED
	tent.padEdge.Color = spotOk and PAD_GREEN or PAD_RED
	tent.tpad.Color = pieceOk and PAD_GREEN or PAD_RED
	tent.tpadEdge.Color = pieceOk and PAD_GREEN or PAD_RED
end

local function showShelf(tent, player, data)
	showSpots(tent, data)
	for i, slot in tent.slots do
		local item = data and data.shelf[i]
		slot:SetAttribute("Owner", player and player.UserId or 0)
		slot:SetAttribute("Look", item and Builder.lookFor(item[1], item[2], data.look[item[1]]) or 1)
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
	local all = ranked(data)
	data.shelf = {}
	for i = 1, math.min(data.spots or Config.ShelfSlots, Config.ShelfSlots, #all) do
		data.shelf[i] = { all[i][1], all[i][2] }
	end
	data.unstocked = 0
	local first = data.tut < 2 and #data.shelf > 0
	if first then
		data.tut = 2
		funnel(player, data, 5)
	end
	showShelf(tent, player, data)
	showDecor(player) -- the trophy case and upstairs spots show the same ranking
	push(player)
	if first then
		ShowDex:FireClient(player)
		-- said once, a little after the first stocking, so a new player knows what tomorrow brings
		task.delay(25, function()
			if player.Parent and Data.get(player) == data and (data.cal or 0) == 1 then
				Toast:FireClient(player, "Come back tomorrow for a free Gold capsule!")
			end
		end)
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

CollectJar.OnServerEvent:Connect(function(player)
	local data = Data.get(player)
	if not data or ((data.jar or 0) <= 0 and not data.gift) then
		return
	end
	local jar = Away.collect(data)
	economy(player, data, true, jar, Enum.AnalyticsEconomyTransactionType.TimedReward, "Away jar")
	push(player)
end)

CollectDaily.OnServerEvent:Connect(function(player)
	local data = Data.get(player)
	local prize = data and Away.calCollect(data, os.time())
	if prize then
		if prize.coins then
			economy(player, data, true, prize.coins, Enum.AnalyticsEconomyTransactionType.TimedReward, "Daily prize")
		end
		if prize.decor then
			showDecor(player)
		end
		push(player, prize.decor ~= nil)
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

-- Stepping on the green pad in your own tent buys the next shelf spot (Mac, 2026-12-27). The top is still
-- Config.ShelfSlots spots, so the most a shelf can earn is what it always was.
local lastPad = {} -- [player] = time of the last step that did something
local function buySpot(player)
	local data, tent = Data.get(player), tentOf[player]
	local price = data and Config.spotPrice(data.spots)
	local now = os.clock()
	if not tent or not price or data.tut < 2 or (lastPad[player] and now - lastPad[player] < 1.5) then
		return
	end
	lastPad[player] = now
	if data.coins < price then
		Toast:FireClient(player, "Not enough Coins! You need " .. commas(price - data.coins) .. " more for shelf spot " .. tostring(data.spots + 1) .. ".", false, "no")
		return
	end
	data.coins -= price
	data.spots += 1
	economy(player, data, false, price, Enum.AnalyticsEconomyTransactionType.Shop, "Shelf spot")
	stock(player) -- the next best squishy moves into the new spot at once
	showSpots(tent, data)
	SpotBought:FireClient(player, data.spots)
end
-- Stepping on the green pad out the front of your own tent builds the tent's next piece (Config.TentPads).
-- For looks only: nothing here earns Coins.
local function buyPad(player)
	local data, tent = Data.get(player), tentOf[player]
	local id = data and (data.spots or Config.ShelfSlots) >= Config.ShelfSlots and Config.nextPad(data.decor) or nil
	local item = id and Decor.ById[id]
	local now = os.clock()
	if not tent or not item or data.tut < 2 or (lastPad[player] and now - lastPad[player] < 1.5) then
		return
	end
	lastPad[player] = now
	if data.coins < item.coins then
		-- (it used to say "Candy Pole Lights: 4000 Coins", which read to Mac as "you have the Candy Pole Lights")
		Toast:FireClient(player, "Not enough Coins! You need " .. commas(item.coins - data.coins) .. " more for the " .. item.name .. ".", false, "no")
		return
	end
	local before = Config.tentStars(data.decor)
	data.coins -= item.coins
	data.decor[id] = true
	economy(player, data, false, item.coins, Enum.AnalyticsEconomyTransactionType.Shop, "Tent pad: " .. id)
	showSpots(tent, data)
	local stars = Config.tentStars(data.decor)
	-- Everyone near sees the show: a present drops in front of the tent, wobbles and bursts, and the piece
	-- is built at the burst (Mac, 2026-12-29: a big buying moment with sounds of its own).
	PadBought:FireAllClients(player.UserId, id, item.name, stars > before and stars or false, tent.cf, Config.TentColours[data.colour] or tent.colour)
	push(player)
	task.delay(Config.PadShow, function()
		if tentOf[player] == tent then
			showDecor(player)
		end
	end)
end
for _, tent in world.tents do
	tent.tpad.Touched:Connect(function(hit)
		local player = hit and hit.Parent and Players:GetPlayerFromCharacter(hit.Parent)
		if player and tent.owner == player then
			buyPad(player)
		end
	end)
	tent.pad.Touched:Connect(function(hit)
		local player = hit and hit.Parent and Players:GetPlayerFromCharacter(hit.Parent)
		if player and tent.owner == player then
			buySpot(player)
		end
	end)
end

-- the pads turn green the moment their owner can pay, and red again when the Coins are spent elsewhere
task.spawn(function()
	while true do
		task.wait(1)
		for player, tent in tentOf do
			local data = Data.get(player)
			if data and tent.owner == player then
				showSpots(tent, data)
			end
		end
	end
end)

-- The next goal (Config.Goals): the prize is handed over when the player presses Collect on its card.
CollectGoal.OnServerEvent:Connect(function(player)
	local data = Data.get(player)
	local goal = data and Config.Goals[(data.goal or 0) + 1]
	if not goal or Squishies.dexCount(data.inv) < goal.need then
		return
	end
	data.goal = (data.goal or 0) + 1
	if goal.coins then
		data.coins += goal.coins
		economy(player, data, true, goal.coins, Enum.AnalyticsEconomyTransactionType.Gameplay, "Goal")
	end
	if goal.capsule then
		data.free += 1
	end
	if goal.decor and not Decor.ById[goal.decor].dex then
		data.decor[goal.decor] = true -- (the Trophy Case and Champion Statue come with the Dex count itself)
		showDecor(player)
	end
	push(player, goal.decor ~= nil)
end)

for _, tent in world.tents do
	tent.prompt.Triggered:Connect(function(player)
		if tent.owner == player then
			stock(player)
		end
	end)
end

task.spawn(function()
	local lastReport = os.clock()
	while true do
		task.wait(Config.PayoutSeconds)
		local report = os.clock() - lastReport >= 60
		if report then
			lastReport = os.clock()
		end
		for _, player in Players:GetPlayers() do
			local data = Data.get(player)
			if data and tentOf[player] and #data.shelf > 0 then
				local pay = 0
				for _, item in data.shelf do
					pay += Config.Rarities[item[2]].earn
				end
				data.coins += pay
				shelfEarned[player] = (shelfEarned[player] or 0) + pay
				CoinPop:FireClient(player, pay)
				push(player)
			end
			if report then
				reportShelf(player, data)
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
	if item.pad then
		return { error = "Step on the green pad by your tent." }
	end
	if data.decor[id] then
		return { error = "You already have it!" }
	end
	if data.coins < item.coins then
		return { error = "You need " .. tostring(item.coins - data.coins) .. " more Coins." }
	end
	data.coins -= item.coins
	economy(player, data, false, item.coins, Enum.AnalyticsEconomyTransactionType.Shop, "Decor: " .. id)
	data.decor[id] = true
	showDecor(player)
	return { ok = true, state = state(player) }
end

-- The Squish Press. You keep one; five extras of the same squishy at the same stars become one at the next
-- stars, for a Coin fee. The result is always the same (no chance), and it is never Gold, Rainbow or Glow:
-- it stops at Rare (Config.PressFee has no entry past that). Everyone sees the slam.
local pressBusy = 0
PressSquishy.OnServerInvoke = function(player, id, rarity)
	local data = Data.get(player)
	local sq = type(id) == "string" and Squishies.ById[id] or nil
	if not data or not sq or type(rarity) ~= "number" or rarity % 1 ~= 0 or not Config.PressFee[rarity] then
		return { error = "Try again in a moment." }
	end
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not hrp or (hrp.Position - world.press.Pad.Position).Magnitude > Config.PressRange then
		return { error = "Walk up to the Squish Press!" }
	end
	local row = data.inv[id]
	if not row or (row[rarity] or 0) < Config.PressNeed + 1 then
		return { error = "You need " .. tostring(Config.PressNeed) .. " extras." }
	end
	-- a fee already paid for with Robux (ProcessReceipt) is used before Coins, so it can never be left stranded
	local fee = Config.PressFee[rarity]
	data.pressPaid = data.pressPaid or { 0, 0, 0, 0 }
	local usePaid = (data.pressPaid[rarity] or 0) > 0
	if not usePaid and data.coins < fee then
		return { error = "You need " .. tostring(fee - data.coins) .. " more Coins." }
	end
	if os.clock() < pressBusy then
		return { error = "The press is busy!" }
	end
	pressBusy = os.clock() + Config.PressSeconds
	if usePaid then
		data.pressPaid[rarity] -= 1
	else
		data.coins -= fee
		economy(player, data, false, fee, Enum.AnalyticsEconomyTransactionType.Shop, "Squish Press " .. tostring(rarity) .. " star")
	end
	row[rarity] -= Config.PressNeed
	local isNew = (row[rarity + 1] or 0) == 0
	row[rarity + 1] = (row[rarity + 1] or 0) + 1
	data.unstocked += 1 -- the shelf's ranking may have changed; walking into the tent restocks it
	showBuddy(player)
	if isNew then
		showDecor(player) -- a new Dex entry can earn the Trophy Case
	end
	Pressed:FireAllClients(player.UserId, id, rarity + 1)
	task.delay(1.2, function()
		Feed:FireAllClients(player.UserId, id, rarity + 1, Builder.lookFor(id, rarity + 1, data.look[id]))
	end)
	return { ok = true, isNew = isNew, state = state(player, true) }
end

-- Tapping a colour dot in the Dex picks which colour of that squishy you show (one you have pulled).
SetLook.OnServerEvent:Connect(function(player, id, look)
	local data = Data.get(player)
	if not data or type(id) ~= "string" or type(look) ~= "number" or not Squishies.ById[id] then
		return
	end
	local cols = data.colours[id]
	local have = look == 1 and data.inv[id] ~= nil or (cols ~= nil and (cols[look] or 0) > 0)
	if not have or data.look[id] == look then
		return
	end
	data.look[id] = look
	local tent = tentOf[player]
	if tent then
		showShelf(tent, player, data)
	end
	showDecor(player)
	showBuddy(player)
	push(player, true)
end)

-- Painting your tent is free: it changes nothing but the look.
SetTentColour.OnServerEvent:Connect(function(player, index)
	local data = Data.get(player)
	if not data or type(index) ~= "number" or index ~= math.floor(index) or index < 0 or index > #Config.TentColours then
		return
	end
	if data.colour ~= index then
		data.colour = index
		showDecor(player)
		push(player)
	end
end)

-- After a reveal the player holds the new squishy up over their head for a few seconds. Every client reads the
-- "ShowOff" attribute ("id|rarity|count") and draws it.
local showCount = 0
ShowOff.OnServerEvent:Connect(function(player)
	local pull = lastPull[player]
	if not pull or os.clock() - pull[3] > 120 then
		return
	end
	lastPull[player] = nil
	showCount += 1
	local key = pull[1] .. "|" .. tostring(pull[2]) .. "|" .. tostring(pull[4] or 1) .. "|" .. tostring(showCount)
	player:SetAttribute("ShowOff", key)
	Feed:FireAllClients(player.UserId, pull[1], pull[2], pull[4] or 1)
	task.delay(3.5, function()
		if player:GetAttribute("ShowOff") == key then
			player:SetAttribute("ShowOff", "")
		end
	end)
end)

-- Robux decorations are game passes. Roblox tells us when one is bought, and we also ask on joining.
local function grantPass(player, item)
	passes[player] = passes[player] or {}
	if not passes[player][item.id] then
		passes[player][item.id] = true
		showDecor(player)
		push(player)
	end
end

-- Robux purchases. A Gold capsule is added to the player's save the moment Roblox says it is paid for; it is
-- opened afterwards at the machine. Returning NotProcessedYet makes Roblox ask again later, so nothing paid is lost.
MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local data = player and Data.get(player)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local field
	local pressLevel = receipt.ProductId ~= 0 and table.find(Config.PressProducts, receipt.ProductId) or nil
	if receipt.ProductId == Config.GoldProductId and Config.GoldProductId ~= 0 then
		field = "gold"
	elseif receipt.ProductId == Config.BasicProductId and Config.BasicProductId ~= 0 then
		field = "paid"
	elseif not pressLevel then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	data.receipts = data.receipts or {}
	if not table.find(data.receipts, receipt.PurchaseId) then
		if pressLevel then
			-- a Squish Press fee: kept until the player presses at that level
			data.pressPaid = data.pressPaid or { 0, 0, 0, 0 }
			data.pressPaid[pressLevel] = (data.pressPaid[pressLevel] or 0) + 1
		else
			data[field] = (data[field] or 0) + 1
		end
		table.insert(data.receipts, receipt.PurchaseId)
		while #data.receipts > 50 do
			table.remove(data.receipts, 1)
		end
		push(player, true)
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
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

-- Carries a save from the old five rarities (with Gold, Rainbow and Glow as a separate colour roll) over to
-- the one ladder. Nobody loses a squishy:
--   * a squishy below its new home tier is lifted to it (a Common Cow becomes an Uncommon Cow);
--   * one above its home tier stays there, as if pressed; Epic and Legendary become Rare;
--   * each Gold, Rainbow or Glow colour pulled becomes a squishy of that level;
--   * the dragons each move to their one tier.
-- The Trophy Case and Champion Statue are kept if the old Dex count had earned them.
local function migrate(data)
	if data.ladder == 2 then
		return
	end
	local oldDex = 0
	for _, row in data.inv do
		if type(row) == "table" then
			for r = 1, 5 do
				if (row[r] or 0) > 0 then
					oldDex += 1
				end
			end
		end
	end
	for _, item in Decor.List do
		if item.dex and oldDex >= item.dex then
			data.decor[item.id] = true
		end
	end
	for id, row in data.inv do
		local sq = Squishies.ById[id]
		if sq and type(row) == "table" then
			local new = { 0, 0, 0, 0, 0, 0 }
			for r = 1, 5 do
				local n = tonumber(row[r]) or 0
				if n > 0 then
					local level = sq.oneColour and not sq.prize and sq.tier or math.min(math.max(r, sq.tier), Config.TopPlain)
					new[level] += n
				end
			end
			local looks = not sq.oneColour and Builder.looks(id) or nil
			local cols = data.colours[id]
			if looks and type(cols) == "table" then
				for level = Config.TopPlain + 1, #Config.Rarities do
					new[level] += tonumber(cols[Builder.lookFor(id, level)]) or 0
				end
			end
			data.inv[id] = new
		end
	end
	data.ladder = 2
end

local function onJoin(player)
	local data = Data.load(player)
	if data.ladder ~= 2 then
		local stocked = #data.shelf
		migrate(data)
		-- the shelf lists levels, so put the same number of spots back from the new ranking
		local all = ranked(data)
		data.shelf = {}
		for i = 1, math.min(stocked, Config.ShelfSlots, #all) do
			data.shelf[i] = { all[i][1], all[i][2] }
		end
	end
	Away.arrive(data, os.time())
	if isDev(player) then
		player:SetAttribute("Dev", true)
	end
	-- Roblox forbids selling random items to some players (by country or age). Ask before showing the Gold
	-- machine's button; if the answer cannot be had, treat the player as restricted.
	task.spawn(function()
		local ok, info = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if player.Parent then
			player:SetAttribute("PaidRandomOk", ok and type(info) == "table" and info.ArePaidRandomItemsRestricted == false)
			push(player, true)
		end
	end)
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
	funnel(player, data, 1)
	task.spawn(checkPasses, player)
end

Players.PlayerAdded:Connect(onJoin)
for _, player in Players:GetPlayers() do
	task.spawn(onJoin, player)
end

Players.PlayerRemoving:Connect(function(player)
	reportShelf(player, Data.get(player))
	local tent = tentOf[player]
	if tent then
		tent.owner = nil
		tent.label.Text = "Open shop"
		tent.prompt.Enabled = false
		tent.model:SetAttribute("Owner", 0)
		showShelf(tent, nil, nil)
		TentDecor.show(tent, nil)
		paint(tent, tent.colour)
	end
	tentOf[player] = nil
	passes[player] = nil
	lastEmote[player] = nil
	lastPad[player] = nil
	lastOpen[player] = nil
	lastPull[player] = nil
	Data.release(player)
end)

Data.start()
print(Config.GameName .. " server ready")
