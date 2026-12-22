-- The squishy catalogue. Each one has its own model in SquishyParts (made from the approved pictures).
-- squeak = which squeak sound it uses and at what pitch, so each one sounds a little different.
local Config = require(script.Parent.Config)

local Squishies = {}

Squishies.List = {
	{ id = "Carrot", set = "Veggie Patch", squeak = 1, pitch = 1.15 },
	{ id = "Strawberry", set = "Fruit Bowl", squeak = 2, pitch = 1.25 },
	{ id = "Bunny", set = "Animal Pals", squeak = 3, pitch = 1.3 },
	{ id = "Dragon", set = "Mythical Beasts", squeak = 4, pitch = 0.85 },
	{ id = "Octopus", set = "Sea Creatures", squeak = 5, pitch = 1.0 },
	{ id = "Whale", set = "Sea Creatures", squeak = 4, pitch = 0.7 },
	{ id = "Oak Tree", set = "Nature Nook", squeak = 1, pitch = 0.8 },
	{ id = "Pine Tree", set = "Nature Nook", squeak = 2, pitch = 0.9 },
	{ id = "Cactus", set = "Nature Nook", squeak = 3, pitch = 1.1 },
	{ id = "Leafy Pot", set = "Nature Nook", squeak = 5, pitch = 1.2 },
	{ id = "Sunflower", set = "Nature Nook", squeak = 1, pitch = 1.35 },
	{ id = "Mushroom", set = "Nature Nook", squeak = 2, pitch = 1.05 },
	{ id = "Donut", set = "Dessert Cart", squeak = 3, pitch = 0.95 },
	{ id = "Cupcake", set = "Dessert Cart", squeak = 4, pitch = 1.2 },
	{ id = "Ice Cream", set = "Dessert Cart", squeak = 5, pitch = 1.3 },
	{ id = "Macaron", set = "Dessert Cart", squeak = 1, pitch = 1.0 },
	{ id = "Pudding", set = "Dessert Cart", squeak = 2, pitch = 0.75 },
	{ id = "Lollipop", set = "Dessert Cart", squeak = 3, pitch = 1.4 },
}

Squishies.ById = {}
for i, s in Squishies.List do
	s.index = i
	Squishies.ById[s.id] = s
end

Squishies.Total = #Squishies.List * #Config.Rarities

-- How many different squishies (shape + rarity) an inventory holds.
function Squishies.dexCount(inv)
	local n = 0
	for _, s in Squishies.List do
		local row = inv[s.id]
		if row then
			for r = 1, #Config.Rarities do
				if (row[r] or 0) > 0 then
					n += 1
				end
			end
		end
	end
	return n
end

-- The exact odds list for a Basic capsule: every outcome and its percent. Adds up to 100.
function Squishies.basicOdds()
	local rows = {}
	for r, rar in Config.Rarities do
		table.insert(rows, { rarity = r, name = rar.name, chance = rar.chance, each = rar.chance / #Squishies.List })
	end
	return rows
end

return Squishies
