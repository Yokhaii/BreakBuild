local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ItemData = require(ReplicatedStorage.Shared.Data.Items)

local ShopData = {}

ShopData.Prices = {
	-- Blocks
	Dirt = { buyPrice = 10 },
	Grass = { buyPrice = 10 },
	Stone = { buyPrice = 20 },
	Sand = { buyPrice = 10 },
	Log = { buyPrice = 16 },
	SprucePlank = { buyPrice = 24 },
	HalfStone = { buyPrice = 12 },
	Concrete = { buyPrice = 100 },
	HalfConcrete = { buyPrice = 25 },
	DiamondHalfBlock = { buyPrice = 6000 },

	-- Ores
	StoneShard = { buyPrice = 30 },
	IronOre = { buyPrice = 60 },
	Coal = { buyPrice = 40 },
	Charcoal = { buyPrice = 36 },
	IronIngot = { buyPrice = 100 },
	SteelIngot = { buyPrice = 250 },
	GoldIngot = { buyPrice = 400 },
	RawGold = { buyPrice = 160 },
	RawDiamond = { buyPrice = 300 },
	Diamond = { buyPrice = 1400 },
	CarbonFiber = { buyPrice = 300 },
	CarbonFiberStick = { buyPrice = 700 },
	UraniumOre = { buyPrice = 500 },
	UraniumIngot = { buyPrice = 2400 },

	-- Tools
	WoodenPickaxe = { buyPrice = 80 },
	StonePickaxe = { buyPrice = 160 },
	IronPickaxe = { buyPrice = 320 },
	SteelPickaxe = { buyPrice = 600 },
	DiamondPickaxe = { buyPrice = 8000 },
	WoodenAxe = { buyPrice = 80 },
	StoneAxe = { buyPrice = 160 },
	IronAxe = { buyPrice = 320 },
	SteelAxe = { buyPrice = 600 },
	DiamondAxe = { buyPrice = 8000 },
	WoodenShovel = { buyPrice = 80 },
	StoneShovel = { buyPrice = 160 },
	IronShovel = { buyPrice = 320 },
	SteelShovel = { buyPrice = 600 },
	DiamondShovel = { buyPrice = 8000 },
	WoodenSword = { buyPrice = 100 },
	StoneSword = { buyPrice = 200 },
	IronSword = { buyPrice = 400 },
	SteelSword = { buyPrice = 800 },
	DiamondSword = { buyPrice = 9000 },

	-- Mob drops (sellPrice set: not buy / 10)
	Steak = { buyPrice = 600, sellPrice = 30 },
	CowSkin = { buyPrice = 800, sellPrice = 40 },
	Wool = { buyPrice = 500, sellPrice = 25 },
	SheepMeat = { buyPrice = 500, sellPrice = 25 },
	Feather = { buyPrice = 300, sellPrice = 15 },
	RawChicken = { buyPrice = 400, sellPrice = 20 },

	-- Crops (sellPrice set like the mob drops, by grow time)
	Wheat = { buyPrice = 400, sellPrice = 20 },
	Carrot = { buyPrice = 1000, sellPrice = 50 },
	Melon = { buyPrice = 2000, sellPrice = 100 },

	-- Food (pricey: cooked meat 4x the raw meat, Bread 2x its 3 Wheat, 4 Melon Slices 2x the Melon)
	CookedSteak = { buyPrice = 2400, sellPrice = 120 },
	CookedMutton = { buyPrice = 2000, sellPrice = 100 },
	CookedChicken = { buyPrice = 1600, sellPrice = 80 },
	Bread = { buyPrice = 2400, sellPrice = 120 },
	MelonSlice = { buyPrice = 1000, sellPrice = 50 },

	-- Gold coated food (food + 1 Gold Ingot): twice the food
	GoldenCookedSteak = { buyPrice = 4800, sellPrice = 240 },
	GoldenCookedMutton = { buyPrice = 4000, sellPrice = 200 },
	GoldenCookedChicken = { buyPrice = 3200, sellPrice = 160 },
	GoldenBread = { buyPrice = 4800, sellPrice = 240 },
	GoldenMelonSlice = { buyPrice = 2000, sellPrice = 100 },
	GoldenCarrot = { buyPrice = 2000, sellPrice = 100 },
}

-- Blueprints and structures (completed or not) are never bought or sold
local NEVER_IN_SHOP = { Blueprint = true, Structure = true }

local function getEntry(itemName: string)
	local itemConfig = ItemData.GetItem(itemName)
	if itemConfig and NEVER_IN_SHOP[itemConfig.type] then
		return nil
	end
	return ShopData.Prices[itemName]
end

function ShopData.GetBuyPrice(itemName: string): number?
	local entry = getEntry(itemName)
	if entry then
		return entry.buyPrice
	end
	return nil
end

-- sellPrice when the entry sets one, else a tenth of the buy price
function ShopData.GetSellPrice(itemName: string): number?
	local entry = getEntry(itemName)
	if entry then
		return entry.sellPrice or math.max(1, math.floor(entry.buyPrice / 10))
	end
	return nil
end

function ShopData.GetShopItems(): { any }
	local items = {}
	for itemName, _ in pairs(ShopData.Prices) do
		local itemConfig = ItemData.GetItem(itemName)
		if itemConfig and getEntry(itemName) then
			table.insert(items, itemConfig)
		end
	end
	table.sort(items, function(a, b)
		if a.type ~= b.type then
			return a.type < b.type
		end
		return a.displayName < b.displayName
	end)
	return items
end

function ShopData.GetItemsByCategory(category: string?): { any }
	if not category then
		return ShopData.GetShopItems()
	end

	local items = {}
	for itemName, _ in pairs(ShopData.Prices) do
		local itemConfig = ItemData.GetItem(itemName)
		if itemConfig and itemConfig.type == category then
			table.insert(items, itemConfig)
		end
	end
	table.sort(items, function(a, b)
		return a.displayName < b.displayName
	end)
	return items
end

return ShopData
