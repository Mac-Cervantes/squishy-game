-- Every number a playtest might change lives here. All of them are first guesses.
local Config = {}

Config.GameName = "Squishy Carnival"
Config.DataStore = "SquishyData_v1"

-- Mac found 60/25/10/4/1 "too generous" (2026-12-22): top rarities must take a long time to get.
-- Rarities in order. chance = percent in a Basic capsule (must add up to 100). Mac, 2026-12-23: "Make them harder to get too" (were 72 / 21 / 6 / 0.9 / 0.1).
-- earn = Coins per payout while on a shelf. sell = fixed value (selling comes in a later step).
-- earn = Coins a shelf squishy pays every 5 s: 1 2 3 4 5 (Mac, 2026-12-24: "fifty coins is crazy for one
-- squishy every 5 seconds", then "12345"). It was 1 2 5 15 50.
Config.Rarities = {
	{ name = "Common", chance = 80, earn = 1, sell = 10, color = Color3.fromRGB(170, 180, 196) },
	{ name = "Uncommon", chance = 17, earn = 2, sell = 40, color = Color3.fromRGB(94, 214, 122) },
	{ name = "Rare", chance = 2.7, earn = 3, sell = 200, color = Color3.fromRGB(84, 160, 255) },
	{ name = "Epic", chance = 0.27, earn = 4, sell = 1000, color = Color3.fromRGB(190, 110, 255) },
	{ name = "Legendary", chance = 0.03, earn = 5, sell = 10000, color = Color3.fromRGB(255, 196, 46) },
}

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
-- Chance per rarity, in percent, adding up to 100. No Commons; everything else one step easier than Basic.
Config.GoldChances = { 0, 80, 17, 2.7, 0.3 }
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

-- Squishy colours. Every capsule also rolls a colour, apart from rarity: Rainbow, else Gold, else one of the
-- squishy's everyday colours with equal chances. Percent. Mac wants Gold and Rainbow at different rarities
-- (2026-12-23); which is rarer and these numbers are first picks.
Config.GoldChance = 1 -- 1 in 100
Config.RainbowChance = 0.4 -- 1 in 250 (Mac, 2026-12-24: "Rainbow will be 1 in 250")
Config.GlowChance = 0.2 -- 1 in 500 (Mac: "I think the glow should take place of the rainbow odds")
-- One ladder (Mac, 2026-12-25: "I thought rainbow was it own rarity ... I don't know why the stars are separated
-- from the rarity"): a Gold, Rainbow or Glow squishy shows this level in place of its normal rarity, with five
-- stars in the level's colours. Only what is shown changes: the chances and the Coins it earns stay as they were.
Config.Specials = {
	Gold = { name = "Gold", chance = Config.GoldChance, color = Color3.fromRGB(255, 190, 40), stars = { Color3.fromRGB(255, 214, 64) } },
	Rainbow = { name = "Rainbow", chance = Config.RainbowChance, color = Color3.fromRGB(255, 110, 170), stars = { Color3.fromRGB(255, 110, 130), Color3.fromRGB(255, 196, 70), Color3.fromRGB(120, 225, 130), Color3.fromRGB(100, 190, 255), Color3.fromRGB(200, 130, 255) } },
	Glow = { name = "Glow", chance = Config.GlowChance, color = Color3.fromRGB(60, 215, 245), stars = { Color3.fromRGB(190, 252, 255) } },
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
-- into one at the next stars. Always the same result, never a chance. It goes up to 5 stars; Gold, Rainbow and
-- Glow cannot be made this way. PressFee[stars you put in] = Coins (the amounts are first picks).
Config.PressNeed = 5
Config.PressFee = { 100, 500, 2500, 10000 }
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
