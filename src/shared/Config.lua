-- Every number a playtest might change lives here. All of them are first guesses.
local Config = {}

Config.GameName = "Squishy Carnival"
Config.DataStore = "SquishyData_v1"

-- ONE LADDER (Mac, 2026-12-26: "I need a rarity tier chart. This isn't making sense. I'm used to Pokemon
-- cards", "Gold is the above rare category"; yes to the switch 2026-12-26 evening). A capsule makes one roll
-- on this ladder: Common, Uncommon, Rare, Gold, Rainbow, Glow. Epic and Legendary are gone. Each squishy has
-- one home tier among the first three (Squishies: tier) and never comes out of a capsule below or above it,
-- except as its Gold, Rainbow or Glow version. The level's number is what is saved (inv[id][level]).
-- chance = percent in a Basic capsule (adds up to 100). Mac asked for stingier three times (60/25/10/4/1, then
-- 72/21/6/0.9/0.1, then 80/17/2.7/0.27/0.03); Gold 1 in 100, Rainbow 1 in 250 and Glow 1 in 500 are Mac's.
-- earn = Coins a shelf squishy pays every 5 s: one per star (Mac, 2026-12-24: "12345"); Glow's 6 is my pick.
-- special = the colour the squishy itself comes in at that level (SquishyLooks: gold / rainbow / glow).
-- lit = how many of the five stars are lit; Glow shows one big shining star in their place.
Config.Rarities = {
	{ name = "Common", chance = 80, earn = 1, lit = 1, color = Color3.fromRGB(170, 180, 196) },
	{ name = "Uncommon", chance = 17, earn = 2, lit = 2, color = Color3.fromRGB(94, 214, 122) },
	{ name = "Rare", chance = 1.4, earn = 3, lit = 3, color = Color3.fromRGB(84, 160, 255) },
	{ name = "Gold", chance = 1, earn = 4, lit = 4, special = "Gold", color = Color3.fromRGB(255, 190, 40) },
	{ name = "Rainbow", chance = 0.4, earn = 5, lit = 5, special = "Rainbow", color = Color3.fromRGB(255, 110, 170) },
	{ name = "Glow", chance = 0.2, earn = 6, lit = 0, special = "Glow", color = Color3.fromRGB(60, 215, 245) },
}
Config.TopPlain = 3 -- the last level that is not a special colour (Rare)

-- A capsule's shell colour tells you which set is inside (Mac's idea, 2026-12-22).
Config.SetColours = {
	["Veggie Patch"] = Color3.fromRGB(255, 150, 60), -- orange
	["Fruit Bowl"] = Color3.fromRGB(240, 70, 80), -- red
	["Animal Pals"] = Color3.fromRGB(255, 205, 70), -- yellow
	["Mythical Beasts"] = Color3.fromRGB(175, 110, 245), -- purple
	["Sea Creatures"] = Color3.fromRGB(80, 170, 255), -- blue
	["Nature Nook"] = Color3.fromRGB(100, 205, 115), -- green
	["Dessert Cart"] = Color3.fromRGB(255, 120, 175), -- pink
	["Christmas"] = Color3.fromRGB(235, 245, 255), -- snow white (my pick)
	["Farm Friends"] = Color3.fromRGB(190, 125, 75), -- barn brown (my pick)
}

-- Seasonal sets (Mac, 2026-12-29: "Christmas stuff end on the new year"). A set listed here only comes out of
-- capsules during its month, by the Central-time calendar, so it leaves at midnight on the 1st of the next month
-- and is back the next year with no publish needed. Players keep the ones they have. The exact hour, the time
-- zone and the automatic return are my reading; Mac was told.
Config.Seasons = {
	["Christmas"] = { month = 12 },
}
Config.SeasonZone = -6 -- hours from UTC: Central standard time (December and January have no daylight saving)

Config.BasicPrice = 100 -- Coins for a Basic capsule
-- The first capsules a player buys with Coins cost less, so the wait after the free ones is short. (Mac,
-- 2026-12-25, "Make the fixes": the funnel chart showed 21 players stocking a shelf and only 7 reaching
-- capsule 4, which then cost 100 Coins, about 100 seconds of waiting.) The steps are my pick.
Config.BasicSteps = { 25, 50, 75 }
function Config.basicPrice(bought)
	return Config.BasicSteps[(bought or 0) + 1] or Config.BasicPrice
end

-- The Gold machine: a second capsule machine that takes Robux (Mac: "We need another gumball machine for the
-- Robux"). A Robux capsule is a paid random item, so: its odds are on the labelled Odds button before you buy,
-- and it is hidden from players where Roblox restricts paid random items (PolicyService).
-- GoldProductId is the Developer Product made in Creator Dashboard; 0 = the machine is closed.
Config.GoldProductId = 3751187488 -- "Gold Capsule", made by Mac 2026-12-24
Config.GoldPrice = 25 -- Robux; shown only until the game has read the product's real price from Roblox
-- Chance per level, in percent, adding up to 100. No Commons (Mac chose "Better odds, no Commons"); Gold,
-- Rainbow and Glow about twice as likely as in a Basic capsule (my numbers, told to Mac 2026-12-26).
Config.GoldChances = { 0, 80, 17, 2, 0.7, 0.3 }
Config.GoldRange = 14
-- The Coin machine also takes Robux, but only from a player who is short of Coins (Mac: "The regular gumball
-- machine should take Robux too", "But only when they don't have coins"). Same capsule, same odds as for Coins.
-- A second Developer Product; 0 = not offered.
Config.BasicProductId = 3751188436 -- sent by Mac 2026-12-24 with no name; taken to be "Basic Capsule" (the key cannot look products up)
Config.BasicRobux = 10 -- Robux; only what the button says, the real price is the product's -- studs from the Gold machine at which its button replaces the Coin one
Config.FreeCapsules = 3 -- free openings for a new player
Config.StarterChoices = { "Bunny", "Octopus", "Whale" } -- (the Dragon is a chase squishy now, so it is not handed out)
-- -- the first capsule is always a Rare one of these
Config.StarterRarity = 3
Config.PityEvery = 300 -- after 299 capsules with no Rare or better, the 300th is a plain Rare (Mac asked for "like 1:300"; 30 before; 10, with a shot at Epic and Legendary, was "too generous")
Config.PityRarity = 3

Config.ShelfSlots = 8
-- Shelf spots are bought one at a time (Mac, 2026-12-27, "Yes build", on the first-ten-minutes mock-up: capsules
-- were the only thing a new player could afford). A new player's shelf starts with StartSpots; a green pad on the
-- tent floor opens the next one. SpotPrices[n] = Coins for spot StartSpots + n. The top is still ShelfSlots, so the
-- most a shelf can earn has not changed (no runaway Coins). Players from before this keep all eight.
Config.StartSpots = 3
Config.SpotPrices = { 40, 80, 150, 250, 400 }
function Config.spotPrice(spots)
	return Config.SpotPrices[(spots or Config.ShelfSlots) - Config.StartSpots + 1]
end

-- Tent pads (Mac, 2026-12-27, "Yes go ahead", on the tycoon mock-ups, without the Open sign and the checkout
-- counter): once every shelf spot is open, a green pad out the front of your tent sells the next piece of the
-- tent, one at a time, in this order. They are for looks only and earn no Coins. Prices are in Decor.List.
Config.TentPads = { "Flag", "Mailbox", "PoleLights", "FancyRoom", "Helper", "Customers", "Carousel" }
-- Tent stars, shown over the name board for the whole plaza: TentStars[n] = pads bought for n stars.
Config.PadShow = 1.5 -- seconds from stepping on the pad to the present bursting and the piece being built
Config.TentStars = { 1, 2, 4, 6, 7 }
-- the next pad piece for a player who owns `decor` (nil = all bought)
function Config.nextPad(decor)
	for _, id in Config.TentPads do
		if not decor[id] then
			return id
		end
	end
	return nil
end
function Config.tentStars(decor)
	local n, stars = 0, 0
	for _, id in Config.TentPads do
		if decor[id] then
			n += 1
		end
	end
	for s, need in Config.TentStars do
		if n >= need then
			stars = s
		end
	end
	return stars
end
-- The Gift Shop's showcase shows one of these each day (Mac: "a featured furniture should be in a showcase as a
-- incentive for players"). Floor-standing furniture only: it stands on a stage, with no wall to hang on.
Config.Featured = { "Bed", "TeaSet", "Lamp", "FloorLamp", "Plant" }

-- The next goal line (same ask): one small line under the Coin counter that always says what to aim for next.
-- need = different squishies in the Dex; the prize is handed over on a card with one Collect button.
-- coins = Coins, capsule = one free Basic capsule, decor = a decoration (Decor.List). The Trophy Case and the
-- Champion Statue were already earned at 10 and 30, so those two goals only announce them.
Config.Goals = {
	{ need = 5, coins = 100 },
	{ need = 10, decor = "Case" },
	{ need = 15, capsule = true },
	{ need = 20, decor = "Medal" },
	{ need = 30, decor = "GoldCase" },
}
Config.PayoutSeconds = 5 -- shelves pay every 5 seconds
Config.MachineRange = 30 -- studs: how close you must be to use the machine

-- Coming back (Mac, 2026-12-26: "make the coins add up while the player is away too", "a free purple coin for
-- the premium gumball machine"). While you are away your shelf drops Coins into a jar, slowly, and the jar is
-- small, so Coins cannot run away: AwayRate is the share of the playing speed, JarMax the most the jar holds.
-- The numbers are first picks.
Config.AwayRate = 0.1 -- one tenth of what the shelf pays while you play
Config.JarMax = 300 -- Coins: three full-price capsules
Config.JarShow = 10 -- a jar with fewer Coins than this waits quietly for a later visit
-- One free Gold capsule, once ever, the first time a player comes back on a later day than their first. It
-- costs no Robux, so it is not a paid random item. Days turn over at midnight US Central (UTC-6).
Config.DayOffsetHours = -6

-- Daily Prizes (Mac, 2026-12-26: "We need a daily login that pops around the time people start leaving").
-- A seven-day card. It first shows right after the last free capsule, with day 1 handed over on the spot, and
-- after that once a day on joining. A missed day loses nothing: the next visit just gives the next prize.
-- Day 2 is the free Gold capsule that coming back on a later day used to give by itself. Kept stingy: 375
-- Coins in the whole week, and the two decorations can be had no other way. The prizes are first picks.
Config.Calendar = {
	{ coins = 50 },
	{ gold = true },
	{ coins = 75 },
	{ decor = "StarBalloon" },
	{ coins = 100 },
	{ coins = 150 },
	{ decor = "Teddy" },
}

Config.TentCount = 16 -- (Mac asked for twice the first 8) one tent shop per player; also the most players a server should hold

-- How Gold, Rainbow and Glow are drawn: the level's colour and the colours of its stars. The chance is the
-- level's own (Config.Rarities).
Config.Specials = {
	Gold = { name = "Gold", chance = 1, color = Color3.fromRGB(255, 190, 40), stars = { Color3.fromRGB(255, 214, 64) } },
	Rainbow = { name = "Rainbow", chance = 0.4, color = Color3.fromRGB(255, 110, 170), stars = { Color3.fromRGB(255, 110, 130), Color3.fromRGB(255, 196, 70), Color3.fromRGB(120, 225, 130), Color3.fromRGB(100, 190, 255), Color3.fromRGB(200, 130, 255) } },
	Glow = { name = "Glow", chance = 0.2, color = Color3.fromRGB(60, 215, 245), stars = { Color3.fromRGB(190, 252, 255) } },
}
Config.SpecialOrder = { "Gold", "Rainbow", "Glow" }

-- Colours a tent's owner can paint it, free (0 = the colour the tent came in).
Config.TentColours = {
	Color3.fromRGB(235, 72, 88), Color3.fromRGB(240, 120, 60), Color3.fromRGB(245, 190, 50), Color3.fromRGB(90, 200, 120),
	Color3.fromRGB(60, 195, 200), Color3.fromRGB(70, 150, 240), Color3.fromRGB(150, 110, 240), Color3.fromRGB(240, 110, 170),
	Color3.fromRGB(60, 60, 90), Color3.fromRGB(150, 100, 70),
}

-- The inside of every tent is a cozy room (Mac approved the sample picture, 2026-12-26). It is not pink for
-- everyone (Mac: "let's not lean too heavily on women preferences"): the wallpaper, curtains and cushions are
-- white walls to start (Mac: "Make it white walls to start"), with the curtains, cushions and shelf back in soft
-- shades of the tent's own paint colour.
-- wallMix, backMix, accentMix = how far the tent's colour is faded toward white for each. Mac's idea is that a vendor
-- sells other themes later; a theme would be another entry here.
-- How much taller tents are than they were at first (walls were 10 studs). Mac, on the room pictures:
-- "Can you make the room taller" (2026-12-26). 4 is my number.
Config.TentRaise = 4

Config.RoomThemes = {
	{
		id = "Cozy",
		wallMix = 1, -- wallpaper: 1 = plain white
		backMix = 0.86, -- the back of the shelf, the tablecloth, the throw on the bed
		accentMix = 0.42, -- curtains, knobs, a cushion
		panel = Color3.fromRGB(255, 246, 234), -- panelling under the wallpaper, the ceiling
		trim = Color3.fromRGB(255, 255, 255), -- rails, shelf, window frame, furniture frames
		floor = Color3.fromRGB(241, 220, 194),
		soft = { Color3.fromRGB(191, 232, 214), Color3.fromRGB(217, 200, 245), Color3.fromRGB(255, 230, 163), Color3.fromRGB(191, 224, 247) },
	},
}

-- Capsule Drop's middle slot gives one free capsule, at most once per player in this many minutes
-- (30 is the coordinator's number, told to Mac).
Config.RideGrandMinutes = 30
-- The squishy the grand prize gives with that capsule (Squishies: prize = true, never in a capsule).
Config.RidePrize = "Chicken Dinner"

-- The second, round board (Capsule Spin). Off until the tall board plays well (Mac, 2026-12-24).
Config.RideSpin = false
-- The Squish Press (Mac, 2026-12-25): keep one, and five extras of the same squishy at the same stars press
-- into one at the next stars. Always the same result, never a chance. Gold, Rainbow and Glow cannot be made
-- this way (Mac: "not the special colors like glow or rainbow"), so on the one ladder the press stops at Rare:
-- Common to Uncommon, Uncommon to Rare. It is the only way a squishy gets above its home tier.
-- PressFee[stars you put in] = Coins (the amounts are first picks). The 4 and 5 Star products are unused now.
Config.PressNeed = 5
Config.PressFee = { 100, 500 }
-- The fee can also be paid with Robux (Mac: "It costs coins but how much? And Robux too"): one Developer Product
-- per level, made by Mac 2026-12-25 ("Squish Press 2 Star" to "5 Star"; index = stars you put in). It pays the fee
-- only: the five extras are still needed, and the result is the same guaranteed one, so this is not a paid random
-- item. Offered only when the player is short of Coins. 0 = not offered.
Config.PressProducts = { 3752394529, 3752407475, 3752407958, 3752408388 }
Config.PressRobux = { 10, 25, 75, 200 } -- shown only until the game has read the product's real price from Roblox
Config.PressRange = 26 -- studs from the press at which the server lets you use it
Config.PressSeconds = 3 -- the press is busy this long after a slam, so two shows never overlap
-- (The press stands at x 42, where Capsule Spin's gate would go: move one of them before turning RideSpin on.)

Config.RidePrizeSeconds = 60 -- how long a smiley slot's show-off effect lasts
Config.RideRagdoll = true -- loose arms and legs inside a ride capsule (Mac: "the small ragdoll effect")

return Config
