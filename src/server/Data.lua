-- Saving. A player's data is only written back if it loaded properly, so a Roblox outage can never
-- wipe a collection.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local Data = {}
local store
local sessions = {} -- [player] = { data = ..., loaded = bool }

local function fresh()
	return {
		coins = 0,
		paid = 0, -- Basic capsules paid for with Robux and not opened yet
		gold = 0, -- Gold capsules paid for with Robux and not opened yet
		receipts = {}, -- the last Robux purchase ids already given, so none is given twice
		free = Config.FreeCapsules, -- free capsules left
		opened = 0,
		pity = 0, -- capsules since the last Rare or better
		inv = {}, -- inv[id][level] = how many (levels: Config.Rarities)
		shelf = {}, -- list of { id, level }
		unstocked = 0, -- squishies got since the shelf was last stocked
		tut = 0, -- 0 opening capsules, 1 go stock your shelf, 2 done
		buddy = "", -- the squishy that follows you around ("" = none)
		offered = false, -- true once the one-time Starter Decor Pack offer has been shown
		jobs = {}, -- jobs[name] = true for the four first-visit jobs: squish, buddy, emoji, peek
		colour = 0, -- the tent colour picked at the sign by the door (0 = the colour the tent came in)
		colours = {}, -- colours[id][look] = how many of that colour you have pulled (looks: SquishyLooks)
		look = {}, -- look[id] = the colour of that squishy you show on shelves, as a buddy and in the Dex
		funnel = 0, -- the last first-visit step sent to Roblox's onboarding funnel chart (Main: FUNNEL)
		pressPaid = { 0, 0, 0, 0 }, -- Squish Press fees paid for with Robux and not used yet, by the stars you put in
		jar = 0, -- Coins the shelf dropped in the jar while you were away, waiting to be collected (Away)
		seen = 0, -- when this save was last written (os.time)
		day = 0, -- the first day you played (Away.day); 0 = not set yet
		gifted = false, -- true once the one free Gold capsule for coming back has been given
		gift = false, -- true while that capsule waits on the welcome card
		giftGold = false, -- true from collecting it until a Gold capsule is opened
		cal = 0, -- Daily Prizes collected so far, 0 to 7 (Config.Calendar)
		calDay = 0, -- the day (Away.day) the last one was collected
		decor = {}, -- decor[id] = true for Gift Shop decorations bought with Coins (Robux ones are game passes)
		spots = Config.StartSpots, -- shelf spots opened so far (Config.SpotPrices); saves from before this have all eight
		goal = 0, -- how many of Config.Goals have been collected
		ladder = 2, -- which rarity ladder inv is in: 1 = the old five rarities plus a separate colour roll, 2 = the one ladder of six levels (Main: migrate)
	}
end

local function getStore()
	if store == nil then
		local ok, result = pcall(function()
			return DataStoreService:GetDataStore(Config.DataStore)
		end)
		store = ok and result or false
	end
	return store
end

function Data.load(player)
	local data, loaded = nil, false
	local s = getStore()
	if s then
		for attempt = 1, 3 do
			local ok, result = pcall(function()
				return s:GetAsync("p_" .. player.UserId)
			end)
			if ok then
				data, loaded = result, true
				break
			end
			warn("load failed for", player.Name, result)
			task.wait(attempt)
		end
	end
	if type(data) ~= "table" then
		data = fresh()
	elseif data.funnel == nil and (data.opened or 0) > 0 then
		data.funnel = 99 -- played before the funnel was counted: never count them half way through
	end
	if type(data) == "table" and data.spots == nil and (data.opened or 0) > 0 then
		data.spots = Config.ShelfSlots -- played before shelf spots were sold: nothing is taken away
	end
	if data.ladder == nil then
		data.ladder = 1 -- a save from before the one ladder: Main carries it over on joining
	end
	for k, v in fresh() do
		if data[k] == nil then
			data[k] = v
		end
	end
	sessions[player] = { data = data, loaded = loaded }
	return data
end

function Data.get(player)
	local s = sessions[player]
	return s and s.data
end

function Data.save(player)
	local session = sessions[player]
	local s = getStore()
	if not session or not session.loaded or not s then
		return
	end
	session.data.seen = os.time()
	local ok, err = pcall(function()
		s:SetAsync("p_" .. player.UserId, session.data)
	end)
	if not ok then
		warn("save failed for", player.Name, err)
	end
end

function Data.release(player)
	Data.save(player)
	sessions[player] = nil
end

function Data.start()
	task.spawn(function()
		while true do
			task.wait(60)
			for _, player in Players:GetPlayers() do
				task.spawn(Data.save, player)
			end
		end
	end)
	game:BindToClose(function()
		for _, player in Players:GetPlayers() do
			Data.save(player)
		end
	end)
end

return Data
