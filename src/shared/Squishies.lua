-- The squishy catalogue. Each one has its own model in SquishyParts (made from the approved pictures).
-- min = the lowest rarity it comes in. Chase squishies (Mac, 2026-12-23: "Some in the set shouldn't be common at
-- all like the dragon. Make it a chase squishy") have min above 1. The Dragon is Legendary only (Mac: "Make the
-- dragon legendary and the reskins a variant"); Mushroom and Macaron from Uncommon are first picks.
-- oneColour = true: it has no colour roll (the dragons: each colour of dragon is its own squishy).
-- squeak = which squeak sound it uses and at what pitch, so each one sounds a little different.
local Config = require(script.Parent.Config)

local Squishies = {}

Squishies.List = {
	{ id = "Carrot", set = "Veggie Patch", squeak = 1, pitch = 1.15 },
	{ id = "Strawberry", set = "Fruit Bowl", squeak = 2, pitch = 1.25 },
	{ id = "Bunny", set = "Animal Pals", squeak = 3, pitch = 1.3 },
	{ id = "Dragon", set = "Mythical Beasts", squeak = 4, pitch = 0.85, min = 5, oneColour = true, fire = true },
	-- fire = true: it spits fire when squeezed (Mac: "I think the dragon should spit fire when squeezing").
	-- the recoloured dragons are squishies of their own, each as hard to get as the Dragon (Mac: "it's their own
	-- squishy", "A particular dragon skin is also tough to get"). They use the Dragon's model (SquishyBuilder).
	{ id = "Sky Dragon", set = "Mythical Beasts", squeak = 4, pitch = 0.95, min = 5, oneColour = true, fire = true },
	{ id = "Rose Dragon", set = "Mythical Beasts", squeak = 4, pitch = 1.05, min = 5, oneColour = true, fire = true },
	{ id = "Gold Dragon", set = "Mythical Beasts", squeak = 4, pitch = 0.75, min = 5, oneColour = true, fire = true },
	{ id = "Rainbow Dragon", set = "Mythical Beasts", squeak = 4, pitch = 1.15, min = 5, oneColour = true, fire = true },
	-- Mac, 2026-12-24: "add the glow dragon" (a sixth dragon, none dropped)
	{ id = "Glow Dragon", set = "Mythical Beasts", squeak = 4, pitch = 0.9, min = 5, oneColour = true, fire = true },
	{ id = "Octopus", set = "Sea Creatures", squeak = 5, pitch = 1.0 },
	{ id = "Whale", set = "Sea Creatures", squeak = 4, pitch = 0.7 },
	{ id = "Oak Tree", set = "Nature Nook", squeak = 1, pitch = 0.8 },
	{ id = "Pine Tree", set = "Nature Nook", squeak = 2, pitch = 0.9 },
	{ id = "Cactus", set = "Nature Nook", squeak = 3, pitch = 1.1 },
	{ id = "Leafy Pot", set = "Nature Nook", squeak = 5, pitch = 1.2 },
	{ id = "Sunflower", set = "Nature Nook", squeak = 1, pitch = 1.35 },
	{ id = "Mushroom", set = "Nature Nook", squeak = 2, pitch = 1.05, min = 2 },
	{ id = "Donut", set = "Dessert Cart", squeak = 3, pitch = 0.95 },
	{ id = "Cupcake", set = "Dessert Cart", squeak = 4, pitch = 1.2 },
	{ id = "Ice Cream", set = "Dessert Cart", squeak = 5, pitch = 1.3 },
	{ id = "Macaron", set = "Dessert Cart", squeak = 1, pitch = 1.0, min = 2 },
	{ id = "Pudding", set = "Dessert Cart", squeak = 2, pitch = 0.75 },
	{ id = "Lollipop", set = "Dessert Cart", squeak = 3, pitch = 1.4 },
	-- The Christmas set, approved by Mac from pictures on 2026-12-24 ("Great throw them in"). Santa is its chase
	-- squishy (Rare or better) and the Sleigh starts at Uncommon; those two limits are my picks.
	{ id = "Snowman", set = "Christmas", squeak = 1, pitch = 1.1 },
	{ id = "Gingerbread", set = "Christmas", squeak = 2, pitch = 1.25 },
	{ id = "Reindeer", set = "Christmas", squeak = 4, pitch = 1.0 },
	{ id = "Gift Box", set = "Christmas", squeak = 3, pitch = 0.85 },
	{ id = "Cocoa Mug", set = "Christmas", squeak = 5, pitch = 0.9 },
	{ id = "Candy Cane", set = "Christmas", squeak = 3, pitch = 1.3 },
	{ id = "Santa", set = "Christmas", squeak = 4, pitch = 0.8, min = 3 },
	{ id = "Elf", set = "Christmas", squeak = 2, pitch = 1.4 },
	{ id = "Sleigh", set = "Christmas", squeak = 1, pitch = 0.7, min = 2 },
	-- Farm Friends, approved by Mac from pictures on 2026-12-26 ("They look great", "Add them plz"). All eight come
	-- in every rarity (Mac chose "Capsules only" for the Chicken, so it is a normal capsule squishy).
	{ id = "Chicken", set = "Farm Friends", squeak = 2, pitch = 1.35 },
	{ id = "Cow", set = "Farm Friends", squeak = 4, pitch = 0.75 },
	{ id = "Pig", set = "Farm Friends", squeak = 5, pitch = 0.95 },
	{ id = "Sheep", set = "Farm Friends", squeak = 3, pitch = 1.15 },
	{ id = "Donkey", set = "Farm Friends", squeak = 4, pitch = 0.9 },
	{ id = "Horse", set = "Farm Friends", squeak = 1, pitch = 0.85 },
	{ id = "Duckling", set = "Farm Friends", squeak = 2, pitch = 1.45 },
	{ id = "Turkey", set = "Farm Friends", squeak = 5, pitch = 0.8 },
	-- prize = true: never in a capsule. The Chicken Dinner (Mac: "Chicken dinner should be a bucket of fried
	-- chicken") is won only as the Capsule Drop ride's grand prize, as a Common in its one colour. Higher levels
	-- of it can only be made at the Squish Press.
	{ id = "Chicken Dinner", set = "Ride Prize", squeak = 3, pitch = 1.0, prize = true, oneColour = true },
}

Squishies.ById = {}
for i, s in Squishies.List do
	s.index = i
	Squishies.ById[s.id] = s
end

-- The squishies that can come out at a rarity.
function Squishies.pool(rarity)
	local out = {}
	for _, s in Squishies.List do
		if (s.min or 1) <= rarity and not s.prize then
			table.insert(out, s)
		end
	end
	return out
end

Squishies.Total = 0
for r = 1, #Config.Rarities do
	Squishies.Total += #Squishies.pool(r)
end
for _, s in Squishies.List do
	if s.prize then
		Squishies.Total += #Config.Rarities -- a prize squishy has every level in the Dex too
	end
end

-- How many different squishies (shape + rarity) an inventory holds.
function Squishies.dexCount(inv)
	local n = 0
	for _, s in Squishies.List do
		local row = inv[s.id]
		if row then
			for r = 1, #Config.Rarities do
				if (row[r] or 0) > 0 and r >= (s.min or 1) then
					n += 1
				end
			end
		end
	end
	return n
end

-- The exact odds list for a Basic capsule: every outcome and its percent. Adds up to 100.
function Squishies.basicOdds(chances)
	local rows = {}
	for r, rar in Config.Rarities do
		if chances then
			rar = { name = rar.name, chance = chances[r] }
		end
		local pool = Squishies.pool(r)
		local missing = {}
		for _, s in Squishies.List do
			if (s.min or 1) > r and not s.prize then
				table.insert(missing, s.id)
			end
		end
		table.insert(rows, { rarity = r, name = rar.name, chance = rar.chance, each = rar.chance / #pool, count = #pool, missing = missing })
	end
	return rows
end

return Squishies
