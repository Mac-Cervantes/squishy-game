-- The Gift Shop catalogue: decorations for your tent. They are for show only: nothing here earns
-- Coins or gives capsules (Mac's rule, 2026-12-22). Coin items are bought with Coins. Robux items are
-- game passes, so they are bought once and kept for good.
-- pass = the game pass id on experience 5066113888 (0 = not on sale yet, the row is hidden).
-- Five passes were made on 2026-12-22 (the Disco Ball, pass 2129693110, was removed and taken off sale
-- the same night: Mac found it unnecessary); their icons are in art/pass-icons.
local Decor = {}

-- The four first-visit jobs, in the order the game points to them.
Decor.Jobs = { "squish", "buddy", "emoji", "peek" }

-- Coin prices were ten times lower at first; Mac found the shop "too cheap" (2026-12-23).
Decor.List = {
	{ id = "Plant", name = "Potted Palm", about = "A leafy friend by the door.", coins = 2500 },
	{ id = "Rug", name = "Cozy Rug", about = "A big soft rug for the floor.", coins = 4000 },
	{ id = "Balloons", name = "Balloon Bunch", about = "Three balloons tied to a post.", coins = 6000 },
	{ id = "Banner", name = "Pennant Banner", about = "Flags strung across the front.", coins = 8000 },
	{ id = "Lights", name = "String Lights", about = "Glowing bulbs along both walls.", coins = 12000 },
	{ id = "Lamp", name = "Gumball Lamp", about = "A lamp shaped like the capsule machine.", coins = 25000 },
	-- room furniture (2026-12-26, from the cozy room picture Mac approved). Prices are guesses.
	{ id = "Pictures", name = "Picture Frames", about = "Three pretty pictures for your wall.", coins = 3000 },
	{ id = "FloorLamp", name = "Floor Lamp", about = "A tall lamp with a warm glow.", coins = 5000 },
	{ id = "Lanterns", name = "Paper Lanterns", about = "Three round lanterns from the ceiling.", coins = 7000 },
	{ id = "TeaSet", name = "Tea Party Set", about = "A table with tea, cake and two soft seats.", coins = 10000 },
	{ id = "Bed", name = "Daybed", about = "A comfy daybed heaped with cushions.", coins = 20000 },
	-- the prize for the four first-visit jobs (quest = true): never bought
	-- Daily Prizes only (Config.Calendar): not for sale, listed in the shop once you have them
	{ id = "StarBalloon", name = "Star Balloon", about = "A shiny star balloon from your Daily Prizes.", calendar = 4 },
	{ id = "Teddy", name = "Giant Teddy", about = "A huge cuddly bear from your Daily Prizes.", calendar = 7 },
	-- the prize for finding 20 different squishies (Config.Goals): never bought
	{ id = "Medal", name = "Collector Medal", about = "A big gold medal on your tent. Find 20 different squishies!", goal = 20 },
	{ id = "Ribbon", name = "Welcome Ribbon", about = "A big blue ribbon by your door. Finish your four jobs!", quest = true },
	-- earned, never bought: dex = how many different squishies you need in your Squishy-dex
	{ id = "Case", name = "Trophy Case", about = "A glass case with a cup. Earn it!", dex = 10 },
	{ id = "GoldCase", name = "Champion Statue", about = "A golden squishy statue on the roof. Earn it!", dex = 30 },
	-- tent upgrades (upgrade = true): bought with Coins at the sign by your own tent door, not in the Gift Shop.
	-- Display only: the extra spots show squishies but earn no Coins (Mac: no runaway Coins). Prices are guesses.
	{ id = "BigCase", name = "Grand Trophy Case", about = "Shows your 3 rarest squishies out front.", coins = 30000, upgrade = true, icon = "🏆" },
	{ id = "Floor2", name = "Second Floor", about = "Stairs up to 8 more display spots.", coins = 50000, upgrade = true, icon = "🏠" },
	-- tent pads (pad = true): bought by stepping on the green pad out the front of your own tent, in the order
	-- of Config.TentPads; never in the Gift Shop. For looks only. Prices are guesses.
	{ id = "Flag", name = "Tent Flag", about = "A tall flag by your tent.", coins = 500, pad = true },
	{ id = "Mailbox", name = "Mailbox", about = "A little mailbox by the door.", coins = 1500, pad = true },
	{ id = "PoleLights", name = "Candy Pole Lights", about = "Two candy poles with strings of lights.", coins = 4000, pad = true },
	{ id = "FancyRoom", name = "Fancy Floor and Walls", about = "A striped floor and striped wallpaper.", coins = 8000, pad = true },
	{ id = "Helper", name = "Helper Squishy", about = "A little helper who tidies your tent.", coins = 15000, pad = true },
	{ id = "Customers", name = "Customers", about = "Visitors who come to look at your shelf.", coins = 30000, pad = true },
	{ id = "Carousel", name = "Rooftop Carousel", about = "A squishy carousel on your roof.", coins = 100000, pad = true },
	{ id = "Neon", name = "Neon Sign", about = "A glowing sign above your shelf.", robux = 59, pass = 2131687512 },
	{ id = "Trophy", name = "Golden Star Stand", about = "A golden stand with a shining star.", robux = 79, pass = 2132329588 },
	{ id = "Starter", name = "Starter Decor Pack", about = "A big balloon arch over your tent door.", robux = 99, pass = 2129995380 },
	{ id = "VIP", name = "VIP Tent", about = "Red carpet, golden ropes, a crown on the roof and a VIP sign.", robux = 149, pass = 2128716882 },
}

Decor.ById = {}
for i, item in Decor.List do
	item.index = i
	Decor.ById[item.id] = item
end

-- true if the row should be shown in the shop
function Decor.onSale(item)
	return (item.coins ~= nil and not item.pad) or item.dex ~= nil or item.goal ~= nil or item.quest or (item.pass or 0) > 0
end

return Decor
