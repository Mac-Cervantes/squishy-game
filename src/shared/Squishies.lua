-- The squishy catalogue. Each one has its own model in SquishyParts (made from the approved pictures).
-- tier = its one home tier on the ladder (Config.Rarities): 1 Common, 2 Uncommon, 3 Rare. A capsule only ever
-- gives it at that tier, or as its Gold, Rainbow or Glow version (levels 4 to 6). Like a Pokemon card, which has
-- one fixed rarity (Mac, 2026-12-26). Which squishy sits in which tier is my pick; Mac was sent the list.
-- The dragons are the chase squishies (Mac: "Some in the set shouldn't be common at all like the dragon",
-- "A particular dragon skin is also tough to get"): each colour of dragon is its own squishy with one level
-- only (oneColour), the plain three in Rare and the Gold, Rainbow and Glow Dragon in those tiers.
-- weight = its share inside its tier next to the others' 1, so a dragon stays about as hard to find as it was
-- (1 in 20,000 capsules each; the weights are mine).
-- squeak = which squeak sound it uses and at what pitch, so each one sounds a little different.
local Config = require(script.Parent.Config)

local Squishies = {}

Squishies.List = {
	{ id = "Carrot", tier = 1, set = "Veggie Patch", squeak = 1, pitch = 1.15 },
	{ id = "Strawberry", tier = 1, set = "Fruit Bowl", squeak = 2, pitch = 1.25 },
	{ id = "Bunny", tier = 3, set = "Animal Pals", squeak = 3, pitch = 1.3 },
	{ id = "Dragon", tier = 3, weight = 0.02, set = "Mythical Beasts", squeak = 4, pitch = 0.85, oneColour = true, fire = true },
	-- fire = true: it spits fire when squeezed (Mac: "I think the dragon should spit fire when squeezing").
	-- the recoloured dragons are squishies of their own, each as hard to get as the Dragon (Mac: "it's their own
	-- squishy", "A particular dragon skin is also tough to get"). They use the Dragon's model (SquishyBuilder).
	{ id = "Sky Dragon", tier = 3, weight = 0.02, set = "Mythical Beasts", squeak = 4, pitch = 0.95, oneColour = true, fire = true },
	{ id = "Rose Dragon", tier = 3, weight = 0.02, set = "Mythical Beasts", squeak = 4, pitch = 1.05, oneColour = true, fire = true },
	{ id = "Gold Dragon", tier = 4, weight = 0.2, set = "Mythical Beasts", squeak = 4, pitch = 0.75, oneColour = true, fire = true },
	{ id = "Rainbow Dragon", tier = 5, weight = 0.5, set = "Mythical Beasts", squeak = 4, pitch = 1.15, oneColour = true, fire = true },
	-- Mac, 2026-12-24: "add the glow dragon" (a sixth dragon, none dropped)
	{ id = "Glow Dragon", tier = 6, set = "Mythical Beasts", squeak = 4, pitch = 0.9, oneColour = true, fire = true },
	{ id = "Octopus", tier = 3, set = "Sea Creatures", squeak = 5, pitch = 1.0 },
	{ id = "Whale", tier = 3, set = "Sea Creatures", squeak = 4, pitch = 0.7 },
	{ id = "Oak Tree", tier = 1, set = "Nature Nook", squeak = 1, pitch = 0.8 },
	{ id = "Pine Tree", tier = 1, set = "Nature Nook", squeak = 2, pitch = 0.9 },
	{ id = "Cactus", tier = 1, set = "Nature Nook", squeak = 3, pitch = 1.1 },
	{ id = "Leafy Pot", tier = 1, set = "Nature Nook", squeak = 5, pitch = 1.2 },
	{ id = "Sunflower", tier = 1, set = "Nature Nook", squeak = 1, pitch = 1.35 },
	{ id = "Mushroom", tier = 2, set = "Nature Nook", squeak = 2, pitch = 1.05 },
	{ id = "Donut", tier = 1, set = "Dessert Cart", squeak = 3, pitch = 0.95 },
	{ id = "Cupcake", tier = 1, set = "Dessert Cart", squeak = 4, pitch = 1.2 },
	{ id = "Ice Cream", tier = 2, set = "Dessert Cart", squeak = 5, pitch = 1.3 },
	{ id = "Macaron", tier = 2, set = "Dessert Cart", squeak = 1, pitch = 1.0 },
	{ id = "Pudding", tier = 2, set = "Dessert Cart", squeak = 2, pitch = 0.75 },
	{ id = "Lollipop", tier = 1, set = "Dessert Cart", squeak = 3, pitch = 1.4 },
	-- The Christmas set, approved by Mac from pictures on 2026-12-24 ("Great throw them in"). Santa is its chase
	-- squishy (Rare or better) and the Sleigh starts at Uncommon; those two limits are my picks.
	{ id = "Snowman", tier = 1, set = "Christmas", squeak = 1, pitch = 1.1 },
	{ id = "Gingerbread", tier = 1, set = "Christmas", squeak = 2, pitch = 1.25 },
	{ id = "Reindeer", tier = 2, set = "Christmas", squeak = 4, pitch = 1.0 },
	{ id = "Gift Box", tier = 1, set = "Christmas", squeak = 3, pitch = 0.85 },
	{ id = "Cocoa Mug", tier = 1, set = "Christmas", squeak = 5, pitch = 0.9 },
	{ id = "Candy Cane", tier = 1, set = "Christmas", squeak = 3, pitch = 1.3 },
	{ id = "Santa", tier = 3, set = "Christmas", squeak = 4, pitch = 0.8 },
	{ id = "Elf", tier = 2, set = "Christmas", squeak = 2, pitch = 1.4 },
	{ id = "Sleigh", tier = 2, set = "Christmas", squeak = 1, pitch = 0.7 },
	-- Farm Friends, approved by Mac from pictures on 2026-12-26 ("They look great", "Add them plz"). All eight come
	-- in every rarity (Mac chose "Capsules only" for the Chicken, so it is a normal capsule squishy).
	{ id = "Chicken", tier = 1, set = "Farm Friends", squeak = 2, pitch = 1.35 },
	{ id = "Cow", tier = 2, set = "Farm Friends", squeak = 4, pitch = 0.75 },
	{ id = "Pig", tier = 1, set = "Farm Friends", squeak = 5, pitch = 0.95 },
	{ id = "Sheep", tier = 2, set = "Farm Friends", squeak = 3, pitch = 1.15 },
	{ id = "Donkey", tier = 3, set = "Farm Friends", squeak = 4, pitch = 0.9 },
	{ id = "Horse", tier = 3, set = "Farm Friends", squeak = 1, pitch = 0.85 },
	{ id = "Duckling", tier = 1, set = "Farm Friends", squeak = 2, pitch = 1.45 },
	{ id = "Turkey", tier = 2, set = "Farm Friends", squeak = 5, pitch = 0.8 },
	-- prize = true: never in a capsule. The Chicken Dinner (Mac: "Chicken dinner should be a bucket of fried
	-- chicken") is won only as the Capsule Drop ride's grand prize, as a Common in its one colour. Higher levels
	-- of it can only be made at the Squish Press.
	{ id = "Chicken Dinner", tier = 1, set = "Ride Prize", squeak = 3, pitch = 1.0, prize = true, oneColour = true },
}

Squishies.ById = {}
for i, s in Squishies.List do
	s.index = i
	Squishies.ById[s.id] = s
end

-- The time, the same on the server and on every phone (a phone's own clock can be wrong or changed).
function Squishies.clock()
	local ok, t = pcall(function()
		return workspace:GetServerTimeNow()
	end)
	return (ok and type(t) == "number" and t > 0) and t or os.time()
end

-- True while a squishy's set is out of season (Config.Seasons): it does not come out of capsules. It stays in
-- the Dex and in everyone's collection.
function Squishies.away(s)
	local season = Config.Seasons[s.set]
	if not season then
		return false
	end
	return tonumber(os.date("!%m", math.floor(Squishies.clock()) + Config.SeasonZone * 3600)) ~= season.month
end

-- The levels of a squishy that count in the Dex: what a capsule (or, for the prize squishy, the ride) can give.
-- Levels above the home tier made at the Squish Press are extras and do not count.
function Squishies.levels(s)
	if not s.levels then
		s.levels = { s.tier }
		if not (s.prize or s.oneColour) then
			for level = Config.TopPlain + 1, #Config.Rarities do
				table.insert(s.levels, level)
			end
		end
	end
	return s.levels
end

-- The squishies that can come out of a capsule at a level.
function Squishies.pool(level)
	local out = {}
	for _, s in Squishies.List do
		if not s.prize and not Squishies.away(s) and (s.tier == level or (level > Config.TopPlain and not s.oneColour)) then
			table.insert(out, s)
		end
	end
	return out
end

-- Every outcome of a capsule and its exact percent, top tier first inside each row list. chances = percent per
-- level (nil = a Basic capsule's). Adds up to 100. rows[n] = { level, name, chance, items = { { id, chance } } }.
local oddsCache = {}
function Squishies.odds(chances)
	local key = chances and table.concat(chances, "/") or "basic"
	for set in Config.Seasons do -- the odds change when a seasonal set leaves or comes back
		if Squishies.away({ set = set }) then
			key ..= "-" .. set
		end
	end
	if oddsCache[key] then
		return oddsCache[key]
	end
	local rows = {}
	oddsCache[key] = rows
	for level, rar in Config.Rarities do
		local chance = chances and chances[level] or (not chances and rar.chance) or 0
		local pool = Squishies.pool(level)
		local total = 0
		for _, s in pool do
			total += s.weight or 1
		end
		local items = {}
		for _, s in pool do
			table.insert(items, { id = s.id, chance = chance * (s.weight or 1) / total })
		end
		table.insert(rows, { level = level, name = rar.name, chance = chance, items = items })
	end
	return rows
end

-- The percent chance of one squishy at one level in a capsule with those chances.
function Squishies.chanceOf(id, level, chances)
	local row = Squishies.odds(chances)[level]
	if not row.byId then
		row.byId = {}
		for _, item in row.items do
			row.byId[item.id] = item.chance
		end
	end
	return row.byId[id] or 0
end

-- One squishy picked from a level's pool by weight. x = a random number from 0 up to 1.
function Squishies.pick(level, x)
	local pool = Squishies.pool(level)
	local total = 0
	for _, s in pool do
		total += s.weight or 1
	end
	x *= total
	for _, s in pool do
		x -= s.weight or 1
		if x <= 0 then
			return s
		end
	end
	return pool[#pool]
end

Squishies.Total = 0
for _, s in Squishies.List do
	Squishies.Total += #Squishies.levels(s)
end

-- How many different squishies (shape + level) an inventory holds, of the ones the Dex counts.
function Squishies.dexCount(inv)
	local n = 0
	for _, s in Squishies.List do
		local row = inv[s.id]
		if row then
			for _, level in Squishies.levels(s) do
				if (row[level] or 0) > 0 then
					n += 1
				end
			end
		end
	end
	return n
end

return Squishies
