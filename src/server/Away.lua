-- Coming back: the jar of Coins a shelf fills while its owner is away, and the one free Gold capsule on a
-- player's first return on a later day. Plain sums on the saved data, with the time passed in.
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
	local today = Away.day(now)
	if (data.day or 0) == 0 then
		data.day = today -- the first day we saw them (players from before this was built: the day they next join)
	elseif today > data.day and not data.gifted then
		data.gifted = true
		data.gift = true -- still to be handed over on the welcome card
	end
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

return Away
