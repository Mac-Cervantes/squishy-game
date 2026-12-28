-- Coming back: the jar of Coins a shelf fills while its owner is away, and the seven Daily Prizes (day 2 is a
-- free Gold capsule). Plain sums on the saved data, with the time passed in.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local Away = {}

function Away.day(now)
	return math.floor((now + Config.DayOffsetHours * 3600) / 86400)
end

-- Called once, when a player's save has loaded. data.seen is when the save was last written.
function Away.arrive(data, now)
	local seen = data.seen
	if type(seen) == "number" and seen > 0 and now > seen then
		local earn = 0
		for _, item in data.shelf do
			earn += Config.Rarities[item[2]].earn
		end
		local add = math.floor((now - seen) / Config.PayoutSeconds * earn * Config.AwayRate)
		data.jar = math.min(Config.JarMax, (data.jar or 0) + add)
	end
	if (data.day or 0) == 0 then
		data.day = Away.day(now) -- the first day we saw them
	end
	-- (the free Gold capsule for coming back on a later day is now day 2 of the Daily Prizes below; one that
	-- was already waiting on the welcome card, data.gift, can still be collected there)
	data.seen = now
end

-- The welcome card's Collect button. Returns the Coins and whether the Gold capsule was handed over.
function Away.collect(data)
	local coins = data.jar or 0
	local gift = data.gift == true
	data.jar = 0
	data.coins += coins
	if gift then
		data.gift = false
		data.gold = (data.gold or 0) + 1
		data.giftGold = true -- the arrow points at the Gold machine until a Gold capsule is opened
	end
	return coins, gift
end

-- Daily Prizes. data.cal is how many of the seven have been collected, data.calDay the day the last one was.
-- Returns the prize number waiting to be collected now, or 0: one a day, and a missed day loses nothing.
function Away.calReady(data, now)
	local n = data.cal or 0
	if n >= #Config.Calendar or Away.day(now) <= (data.calDay or 0) then
		return 0
	end
	return n + 1
end

-- The card's Collect button. Returns the prize row that was given, or nil.
function Away.calCollect(data, now)
	local n = Away.calReady(data, now)
	local prize = Config.Calendar[n]
	if not prize then
		return nil
	end
	data.cal = n
	data.calDay = Away.day(now)
	if prize.coins then
		data.coins += prize.coins
	end
	if prize.gold then
		data.gold = (data.gold or 0) + 1
		data.gifted = true
		data.giftGold = true -- the arrow points at the Gold machine until a Gold capsule is opened
	end
	if prize.decor then
		data.decor = data.decor or {}
		data.decor[prize.decor] = true
	end
	return prize
end

return Away
